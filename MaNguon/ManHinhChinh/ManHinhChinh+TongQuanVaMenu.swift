import UIKit
import PhotosUI
import UniformTypeIdentifiers
import ImageIO
import UserNotifications
import CoreText

extension ManHinhChinh {
    // MARK: - Khung nội dung Tổng quan, Báo cáo AI, Cài đặt, Quản trị và các mục mở rộng

    func taoKhungTongQuan() {
        khungTongQuan.backgroundColor = BangMauBCTD.nenTrang
        khungTongQuan.isHidden = true
        khungTongQuan.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(khungTongQuan)

        let cuon = UIScrollView()
        cuon.alwaysBounceVertical = true
        cuon.translatesAutoresizingMaskIntoConstraints = false
        khungTongQuan.addSubview(cuon)

        let ngan = UIStackView()
        ngan.axis = .vertical
        ngan.spacing = 10
        ngan.translatesAutoresizingMaskIntoConstraints = false
        cuon.addSubview(ngan)

        segTabTongQuan.selectedSegmentIndex = tabTongQuanDangChon.rawValue
        segTabTongQuan.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
        segTabTongQuan.backgroundColor = BangMauBCTD.nenHeaderPhu
        segTabTongQuan.setTitleTextAttributes([
            .foregroundColor: BangMauBCTD.chuChinh,
            .font: UIFont.systemFont(ofSize: 13.0, weight: .bold)
        ], for: .normal)
        segTabTongQuan.setTitleTextAttributes([
            .foregroundColor: UIColor.white,
            .font: UIFont.systemFont(ofSize: 13.0, weight: .heavy)
        ], for: .selected)
        segTabTongQuan.addTarget(self, action: #selector(doiTabTongQuan(_:)), for: .valueChanged)
        segTabTongQuan.translatesAutoresizingMaskIntoConstraints = false
        segTabTongQuan.heightAnchor.constraint(equalToConstant: 36).isActive = true

        let theChao = theChaoTongQuan
        theChao.backgroundColor = BangMauBCTD.nenMenuToi
        theChao.layer.cornerRadius = 12
        theChao.layer.borderWidth = 1
        theChao.layer.borderColor = BangMauBCTD.vienDam.cgColor
        theChao.clipsToBounds = true

        let vachVangChao = UIView()
        vachVangChao.backgroundColor = BangMauBCTD.vangSang
        vachVangChao.translatesAutoresizingMaskIntoConstraints = false
        theChao.addSubview(vachVangChao)

        let lbKickerChao = UILabel()
        lbKickerChao.text = "BÁO CÁO THI ĐUA · TỔNG QUAN SIÊU THỊ"
        lbKickerChao.font = .systemFont(ofSize: 11.5, weight: .heavy)
        lbKickerChao.textColor = BangMauBCTD.vangSang
        lbKickerChao.numberOfLines = 0
        lbKickerChao.lineBreakMode = .byWordWrapping
        lbKickerChao.adjustsFontSizeToFitWidth = false
        lbKickerChao.translatesAutoresizingMaskIntoConstraints = false
        theChao.addSubview(lbKickerChao)

        nutChonCaTongQuan.titleLabel?.font = .systemFont(ofSize: 12.0, weight: .bold)
        nutChonCaTongQuan.titleLabel?.numberOfLines = 0
        nutChonCaTongQuan.titleLabel?.lineBreakMode = .byWordWrapping
        nutChonCaTongQuan.titleLabel?.adjustsFontSizeToFitWidth = false
        nutChonCaTongQuan.backgroundColor = BangMauBCTD.vangSang
        nutChonCaTongQuan.tintColor = BangMauBCTD.chuTrenNenVang
        nutChonCaTongQuan.setTitleColor(BangMauBCTD.chuTrenNenVang, for: .normal)
        nutChonCaTongQuan.setTitleColor(BangMauBCTD.chuTrenNenVang, for: .highlighted)
        nutChonCaTongQuan.layer.cornerRadius = 8
        nutChonCaTongQuan.layer.borderWidth = 1
        nutChonCaTongQuan.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        nutChonCaTongQuan.contentEdgeInsets = UIEdgeInsets(top: 6, left: 9, bottom: 6, right: 9)
        nutChonCaTongQuan.setContentHuggingPriority(.required, for: .horizontal)
        nutChonCaTongQuan.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutChonCaTongQuan.showsMenuAsPrimaryAction = true

        nutChonNVTongQuan.titleLabel?.font = .systemFont(ofSize: 12.0, weight: .bold)
        nutChonNVTongQuan.titleLabel?.numberOfLines = 0
        nutChonNVTongQuan.titleLabel?.lineBreakMode = .byWordWrapping
        nutChonNVTongQuan.titleLabel?.adjustsFontSizeToFitWidth = false
        nutChonNVTongQuan.backgroundColor = BangMauBCTD.nenThe
        nutChonNVTongQuan.tintColor = BangMauBCTD.xanhChuDaoDam
        nutChonNVTongQuan.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutChonNVTongQuan.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .highlighted)
        nutChonNVTongQuan.layer.cornerRadius = 8
        nutChonNVTongQuan.layer.borderWidth = 1
        nutChonNVTongQuan.layer.borderColor = BangMauBCTD.vangSang.cgColor
        nutChonNVTongQuan.contentEdgeInsets = UIEdgeInsets(top: 6, left: 9, bottom: 6, right: 9)
        nutChonNVTongQuan.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        nutChonNVTongQuan.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        nutChonNVTongQuan.addTarget(self, action: #selector(moBangChonNhanVienTrongCaTongQuan), for: .touchUpInside)

        let hangCbbTongQuan = UIStackView(arrangedSubviews: [nutChonCaTongQuan, nutChonNVTongQuan])
        hangCbbTongQuan.axis = .horizontal
        hangCbbTongQuan.spacing = 8
        hangCbbTongQuan.alignment = .center
        hangCbbTongQuan.distribution = .fill
        hangCbbTongQuan.translatesAutoresizingMaskIntoConstraints = false
        theChao.addSubview(hangCbbTongQuan)
        capNhatMenuCaTongQuan()
        capNhatMenuNVTongQuan()

        nhanTomTatTongQuan.font = .systemFont(ofSize: 14, weight: .medium)
        nhanTomTatTongQuan.textColor = BangMauBCTD.chuChinh
        nhanTomTatTongQuan.backgroundColor = BangMauBCTD.nenThe
        nhanTomTatTongQuan.layer.cornerRadius = 10
        nhanTomTatTongQuan.isEditable = false
        nhanTomTatTongQuan.isScrollEnabled = true
        nhanTomTatTongQuan.showsVerticalScrollIndicator = true
        nhanTomTatTongQuan.textContainerInset = UIEdgeInsets(top: 8, left: 4, bottom: 8, right: 4)
        nhanTomTatTongQuan.translatesAutoresizingMaskIntoConstraints = false
        theChao.addSubview(nhanTomTatTongQuan)

        let nhanHuongDan = UILabel()
        nhanHuongDan.text = "TRUY CẬP NHANH BÁO CÁO AI · XEM SỐ · NHẬP SỐ · XUẤT ẢNH & CÀI ĐẶT"
        nhanHuongDan.font = .systemFont(ofSize: 11.5, weight: .bold)
        nhanHuongDan.textColor = BangMauBCTD.chuPhu
        nhanHuongDan.numberOfLines = 0
        nhanHuongDan.lineBreakMode = .byWordWrapping
        nhanHuongDan.adjustsFontSizeToFitWidth = false

        let nutMoBaoCao = taoNutLoiTatTongQuan(
            tieuDe: "📰 Báo cáo",
            moTa: "Chọn nội dung, nhóm hàng và nhân viên cần nhắc; xuất ảnh và tự động copy nội dung",
            mau: BangMauBCTD.vangChuDao,
            tag: 100
        )
        let nutMoXemSo = taoNutLoiTatTongQuan(
            tieuDe: "👁️ 1. Xem số (Lũy kế · Realtime · Biểu đồ · Nhân viên)",
            moTa: "Xem bảng thi đua Lũy kế, Realtime, Biểu đồ sức khỏe 16 NV & Bảng xếp hạng NV",
            mau: BangMauBCTD.xanhChuDao,
            tag: 101
        )
        let nutMoNhapSo = taoNutLoiTatTongQuan(
            tieuDe: "📥 2. Nhập số (Nhập tất cả Lũy kế & Nhập tất cả Realtime)",
            moTa: "Mở bảng nhập dữ liệu nhanh: quét tất cả ảnh Lũy kế, tất cả ảnh Realtime hoặc nhập tay",
            mau: BangMauBCTD.xanhDatVach,
            tag: 102
        )
        let nutMoXuatAnh = taoNutLoiTatTongQuan(
            tieuDe: "🖼️ 3. Xuất ảnh & Copy JSON tạo file",
            moTa: "Chọn loại ảnh cần xuất, xem/sửa ô Text báo cáo, tự động Copy nội dung kèm ảnh gửi LINE",
            mau: BangMauBCTD.xanhBienChuDao,
            tag: 103
        )
        let nutMoCaiDat = taoNutLoiTatTongQuan(
            tieuDe: "⚙️ Cài đặt",
            moTa: "Chia target mặt hàng, quản lý danh sách nhân viên và chọn kiểu hiển thị",
            mau: BangMauBCTD.indigoDam,
            tag: 105
        )

        // Tab 1 (Mặc định khi mở App): Doanh thu tương ứng + Ngành hàng trọng tâm + Nhân viên Top đầu & cuối
        theTienDoTongQuan.backgroundColor = .clear
        theTienDoTongQuan.isHidden = (tabTongQuanDangChon != .tienDoNoiBat)

        let nganTrongTienDo = UIStackView()
        nganTrongTienDo.axis = .vertical
        nganTrongTienDo.spacing = 10
        nganTrongTienDo.translatesAutoresizingMaskIntoConstraints = false
        theTienDoTongQuan.addSubview(nganTrongTienDo)

        segCheDoTienDoTongQuan.selectedSegmentIndex = cheDoTienDoTongQuan == .realtime ? 1 : 0
        segCheDoTienDoTongQuan.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
        segCheDoTienDoTongQuan.backgroundColor = BangMauBCTD.nenThe
        segCheDoTienDoTongQuan.setTitleTextAttributes([
            .foregroundColor: BangMauBCTD.chuPhu,
            .font: UIFont.systemFont(ofSize: 13.0, weight: .bold)
        ], for: .normal)
        segCheDoTienDoTongQuan.setTitleTextAttributes([
            .foregroundColor: UIColor.white,
            .font: UIFont.systemFont(ofSize: 13.0, weight: .heavy)
        ], for: .selected)
        segCheDoTienDoTongQuan.addTarget(self, action: #selector(doiCheDoTienDoTongQuan(_:)), for: .valueChanged)
        segCheDoTienDoTongQuan.heightAnchor.constraint(equalToConstant: 34).isActive = true

        cumDoanhThuTongQuan.translatesAutoresizingMaskIntoConstraints = false
        cumDoanhThuTongQuan.heightAnchor.constraint(equalToConstant: 196).isActive = true

        let khungBangNoiBatTQ = UIView()
        khungBangNoiBatTQ.backgroundColor = BangMauBCTD.nenThe
        khungBangNoiBatTQ.layer.cornerRadius = 14
        khungBangNoiBatTQ.layer.borderWidth = 1
        khungBangNoiBatTQ.layer.borderColor = BangMauBCTD.vienThe.cgColor
        khungBangNoiBatTQ.clipsToBounds = true

        lbTieuDeNganhHangTQ.text = "NGÀNH HÀNG TRỌNG TÂM"
        lbTieuDeNganhHangTQ.font = .systemFont(ofSize: 12.0, weight: .heavy)
        lbTieuDeNganhHangTQ.textColor = BangMauBCTD.chuPhu
        lbTieuDeNganhHangTQ.numberOfLines = 0

        nganDanhSachNganhHangTQ.axis = .vertical
        nganDanhSachNganhHangTQ.spacing = 6

        nutMoRongNganhHangTQ.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        nutMoRongNganhHangTQ.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutMoRongNganhHangTQ.contentHorizontalAlignment = .center
        nutMoRongNganhHangTQ.addTarget(self, action: #selector(bamMoRongNganhHangTongQuan), for: .touchUpInside)
        nutMoRongNganhHangTQ.isHidden = true

        let cotNganhHang = UIStackView(arrangedSubviews: [lbTieuDeNganhHangTQ, nganDanhSachNganhHangTQ, nutMoRongNganhHangTQ])
        cotNganhHang.axis = .vertical
        cotNganhHang.spacing = 8

        lbTieuDeNhanVienTQ.text = "NHÂN VIÊN DẪN ĐẦU & CẦN THÚC ĐẨY"
        lbTieuDeNhanVienTQ.font = .systemFont(ofSize: 12.0, weight: .heavy)
        lbTieuDeNhanVienTQ.textColor = BangMauBCTD.chuPhu
        lbTieuDeNhanVienTQ.numberOfLines = 0

        nganDanhSachNhanVienTQ.axis = .vertical
        nganDanhSachNhanVienTQ.spacing = 6

        nutMoRongNhanVienTQ.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        nutMoRongNhanVienTQ.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutMoRongNhanVienTQ.contentHorizontalAlignment = .center
        nutMoRongNhanVienTQ.addTarget(self, action: #selector(bamMoRongNhanVienTongQuan), for: .touchUpInside)
        nutMoRongNhanVienTQ.isHidden = true

        let cotNhanVien = UIStackView(arrangedSubviews: [lbTieuDeNhanVienTQ, nganDanhSachNhanVienTQ, nutMoRongNhanVienTQ])
        cotNhanVien.axis = .vertical
        cotNhanVien.spacing = 8

        nganHaiCotTienDoTongQuan.axis = .vertical
        nganHaiCotTienDoTongQuan.spacing = 16
        nganHaiCotTienDoTongQuan.alignment = .fill
        nganHaiCotTienDoTongQuan.distribution = .fill
        nganHaiCotTienDoTongQuan.translatesAutoresizingMaskIntoConstraints = false
        nganHaiCotTienDoTongQuan.addArrangedSubview(cotNganhHang)
        nganHaiCotTienDoTongQuan.addArrangedSubview(cotNhanVien)
        khungBangNoiBatTQ.addSubview(nganHaiCotTienDoTongQuan)

        nganTrongTienDo.addArrangedSubview(segCheDoTienDoTongQuan)
        nganTrongTienDo.addArrangedSubview(cumDoanhThuTongQuan)
        nganTrongTienDo.addArrangedSubview(khungBangNoiBatTQ)

        // Tab 3: Trợ lý AI — Thư ký Điều hành tự động phân tích & đề xuất kế hoạch hành động
        theTroLyAITongQuan.backgroundColor = BangMauBCTD.nenThe
        theTroLyAITongQuan.layer.cornerRadius = 14
        theTroLyAITongQuan.layer.borderWidth = 1
        theTroLyAITongQuan.layer.borderColor = BangMauBCTD.vienThe.cgColor
        theTroLyAITongQuan.clipsToBounds = true
        theTroLyAITongQuan.isHidden = (tabTongQuanDangChon != .troLyAI)

        let nganTrongAI = UIStackView()
        nganTrongAI.axis = .vertical
        nganTrongAI.spacing = 10
        nganTrongAI.translatesAutoresizingMaskIntoConstraints = false
        theTroLyAITongQuan.addSubview(nganTrongAI)

        segCheDoTroLyAI.selectedSegmentIndex = dangXemBanTinSangAI ? 1 : 0
        segCheDoTroLyAI.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
        segCheDoTroLyAI.backgroundColor = BangMauBCTD.nenThePhu
        segCheDoTroLyAI.setTitleTextAttributes([
            .foregroundColor: BangMauBCTD.chuPhu,
            .font: UIFont.systemFont(ofSize: 12.5, weight: .bold)
        ], for: .normal)
        segCheDoTroLyAI.setTitleTextAttributes([
            .foregroundColor: UIColor.white,
            .font: UIFont.systemFont(ofSize: 12.5, weight: .bold)
        ], for: .selected)
        segCheDoTroLyAI.addTarget(self, action: #selector(doiCheDoTroLyAI), for: .valueChanged)

        lbTieuDeTroLyAI.text = "🤖 Trợ lý AI · Báo cáo Thư ký Điều hành"
        lbTieuDeTroLyAI.font = .systemFont(ofSize: 15.5, weight: .heavy)
        lbTieuDeTroLyAI.textColor = BangMauBCTD.chuTieuDe
        lbTieuDeTroLyAI.numberOfLines = 0

        vongQuayTroLyAI.hidesWhenStopped = true
        vongQuayTroLyAI.color = BangMauBCTD.xanhChuDao

        let hangTieuDeAI = UIStackView(arrangedSubviews: [lbTieuDeTroLyAI, vongQuayTroLyAI])
        hangTieuDeAI.axis = .horizontal
        hangTieuDeAI.spacing = 8
        hangTieuDeAI.alignment = .center

        lbTrangThaiTroLyAI.text = "Tự động phân tích toàn diện Doanh thu, Thi đua, Nhân sự & Kế hoạch phát triển ngay khi có số liệu siêu thị."
        lbTrangThaiTroLyAI.font = .systemFont(ofSize: 12.0, weight: .semibold)
        lbTrangThaiTroLyAI.textColor = BangMauBCTD.chuMo
        lbTrangThaiTroLyAI.numberOfLines = 0

        nutPhanTichLaiAI.setTitle("🔄 Phân tích lại", for: .normal)
        nutPhanTichLaiAI.titleLabel?.font = .systemFont(ofSize: 13.0, weight: .bold)
        nutPhanTichLaiAI.backgroundColor = BangMauBCTD.xanhChuDao
        nutPhanTichLaiAI.setTitleColor(.white, for: .normal)
        nutPhanTichLaiAI.layer.cornerRadius = 9
        nutPhanTichLaiAI.contentEdgeInsets = UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
        nutPhanTichLaiAI.addTarget(self, action: #selector(bamPhanTichLaiThuKyAI), for: .touchUpInside)

        nutCopyTroLyAI.setTitle("📋 Copy báo cáo", for: .normal)
        nutCopyTroLyAI.titleLabel?.font = .systemFont(ofSize: 13.0, weight: .bold)
        nutCopyTroLyAI.backgroundColor = BangMauBCTD.nenThePhu
        nutCopyTroLyAI.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutCopyTroLyAI.layer.cornerRadius = 9
        nutCopyTroLyAI.layer.borderWidth = 1
        nutCopyTroLyAI.layer.borderColor = BangMauBCTD.vienDam.cgColor
        nutCopyTroLyAI.contentEdgeInsets = UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
        nutCopyTroLyAI.addTarget(self, action: #selector(saoChepTongQuan), for: .touchUpInside)

        let hangNutAI = UIStackView(arrangedSubviews: [nutPhanTichLaiAI, nutCopyTroLyAI])
        hangNutAI.axis = .horizontal
        hangNutAI.spacing = 8
        hangNutAI.distribution = .fillEqually

        tvNoiDungTroLyAI.font = .systemFont(ofSize: 14.0, weight: .regular)
        tvNoiDungTroLyAI.textColor = BangMauBCTD.chuChinh
        tvNoiDungTroLyAI.backgroundColor = BangMauBCTD.nenThePhu
        tvNoiDungTroLyAI.layer.cornerRadius = 11
        tvNoiDungTroLyAI.layer.borderWidth = 1
        tvNoiDungTroLyAI.layer.borderColor = BangMauBCTD.vienThe.cgColor
        tvNoiDungTroLyAI.isEditable = false
        tvNoiDungTroLyAI.isScrollEnabled = false
        tvNoiDungTroLyAI.textContainerInset = UIEdgeInsets(top: 12, left: 10, bottom: 14, right: 10)
        tvNoiDungTroLyAI.text = "Chưa có báo cáo phân tích AI cho ngày này. Hãy quét hoặc đồng bộ số liệu siêu thị — Trợ lý AI sẽ tự động tổng hợp báo cáo chi tiết và thông báo ngay cho bạn."

        nganTrongAI.addArrangedSubview(segCheDoTroLyAI)
        nganTrongAI.addArrangedSubview(hangTieuDeAI)
        nganTrongAI.addArrangedSubview(lbTrangThaiTroLyAI)
        nganTrongAI.addArrangedSubview(hangNutAI)
        nganTrongAI.addArrangedSubview(tvNoiDungTroLyAI)

        theChao.isHidden = (tabTongQuanDangChon != .baoCaoVanBan)

        // Thanh thông báo 1 dòng gọn gàng ở đầu Tổng quan (thay cho popup Thư ký Điều hành & Bản tin Sáng)
        thanhThongBao1DongTongQuan.backgroundColor = BangMauBCTD.tagNen
        thanhThongBao1DongTongQuan.layer.cornerRadius = 9
        thanhThongBao1DongTongQuan.layer.borderWidth = 1
        thanhThongBao1DongTongQuan.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        thanhThongBao1DongTongQuan.clipsToBounds = true
        thanhThongBao1DongTongQuan.isHidden = true
        thanhThongBao1DongTongQuan.translatesAutoresizingMaskIntoConstraints = false
        thanhThongBao1DongTongQuan.heightAnchor.constraint(equalToConstant: 34).isActive = true

        nutMoThongBao1DongTongQuan.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        nutMoThongBao1DongTongQuan.titleLabel?.numberOfLines = 1
        nutMoThongBao1DongTongQuan.titleLabel?.lineBreakMode = .byTruncatingTail
        nutMoThongBao1DongTongQuan.contentHorizontalAlignment = .leading
        nutMoThongBao1DongTongQuan.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutMoThongBao1DongTongQuan.addTarget(self, action: #selector(bamMoThongBao1DongTongQuan), for: .touchUpInside)
        nutMoThongBao1DongTongQuan.translatesAutoresizingMaskIntoConstraints = false

        nutDongThongBao1DongTongQuan.setTitle("✕", for: .normal)
        nutDongThongBao1DongTongQuan.titleLabel?.font = .systemFont(ofSize: 13.0, weight: .heavy)
        nutDongThongBao1DongTongQuan.setTitleColor(BangMauBCTD.chuPhu, for: .normal)
        nutDongThongBao1DongTongQuan.addTarget(self, action: #selector(bamDongThongBao1DongTongQuan), for: .touchUpInside)
        nutDongThongBao1DongTongQuan.translatesAutoresizingMaskIntoConstraints = false

        thanhThongBao1DongTongQuan.addSubview(nutMoThongBao1DongTongQuan)
        thanhThongBao1DongTongQuan.addSubview(nutDongThongBao1DongTongQuan)
        NSLayoutConstraint.activate([
            nutMoThongBao1DongTongQuan.leadingAnchor.constraint(equalTo: thanhThongBao1DongTongQuan.leadingAnchor, constant: 10),
            nutMoThongBao1DongTongQuan.centerYAnchor.constraint(equalTo: thanhThongBao1DongTongQuan.centerYAnchor),
            nutMoThongBao1DongTongQuan.trailingAnchor.constraint(equalTo: nutDongThongBao1DongTongQuan.leadingAnchor, constant: -4),

            nutDongThongBao1DongTongQuan.trailingAnchor.constraint(equalTo: thanhThongBao1DongTongQuan.trailingAnchor, constant: -4),
            nutDongThongBao1DongTongQuan.centerYAnchor.constraint(equalTo: thanhThongBao1DongTongQuan.centerYAnchor),
            nutDongThongBao1DongTongQuan.widthAnchor.constraint(equalToConstant: 28),
            nutDongThongBao1DongTongQuan.heightAnchor.constraint(equalToConstant: 28)
        ])

        ngan.addArrangedSubview(thanhThongBao1DongTongQuan)
        ngan.addArrangedSubview(segTabTongQuan)
        ngan.addArrangedSubview(theTienDoTongQuan)
        ngan.addArrangedSubview(theChao)
        ngan.addArrangedSubview(theTroLyAITongQuan)

        let caoTomTatConstraint = nhanTomTatTongQuan.heightAnchor.constraint(equalToConstant: max(420, UIScreen.main.bounds.height * 0.75))
        caoTomTatConstraint.priority = UILayoutPriority(999)
        let dayTienDoConstraint = nganTrongTienDo.bottomAnchor.constraint(equalTo: theTienDoTongQuan.bottomAnchor)
        dayTienDoConstraint.priority = UILayoutPriority(999)
        let dayBangNoiBatConstraint = nganHaiCotTienDoTongQuan.bottomAnchor.constraint(equalTo: khungBangNoiBatTQ.bottomAnchor, constant: -14)
        dayBangNoiBatConstraint.priority = UILayoutPriority(999)
        let dayTroLyAIConstraint = nganTrongAI.bottomAnchor.constraint(equalTo: theTroLyAITongQuan.bottomAnchor, constant: -14)
        dayTroLyAIConstraint.priority = UILayoutPriority(999)

        NSLayoutConstraint.activate([
            nganTrongTienDo.topAnchor.constraint(equalTo: theTienDoTongQuan.topAnchor),
            nganTrongTienDo.leadingAnchor.constraint(equalTo: theTienDoTongQuan.leadingAnchor),
            nganTrongTienDo.trailingAnchor.constraint(equalTo: theTienDoTongQuan.trailingAnchor),
            dayTienDoConstraint,

            nganHaiCotTienDoTongQuan.topAnchor.constraint(equalTo: khungBangNoiBatTQ.topAnchor, constant: 14),
            nganHaiCotTienDoTongQuan.leadingAnchor.constraint(equalTo: khungBangNoiBatTQ.leadingAnchor, constant: 12),
            nganHaiCotTienDoTongQuan.trailingAnchor.constraint(equalTo: khungBangNoiBatTQ.trailingAnchor, constant: -12),
            dayBangNoiBatConstraint,

            nganTrongAI.topAnchor.constraint(equalTo: theTroLyAITongQuan.topAnchor, constant: 14),
            nganTrongAI.leadingAnchor.constraint(equalTo: theTroLyAITongQuan.leadingAnchor, constant: 12),
            nganTrongAI.trailingAnchor.constraint(equalTo: theTroLyAITongQuan.trailingAnchor, constant: -12),
            dayTroLyAIConstraint,

            khungTongQuan.topAnchor.constraint(equalTo: khungThanhDieuHuong.bottomAnchor),
            khungTongQuan.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            khungTongQuan.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            khungTongQuan.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),

            cuon.topAnchor.constraint(equalTo: khungTongQuan.topAnchor),
            cuon.leadingAnchor.constraint(equalTo: khungTongQuan.leadingAnchor),
            cuon.trailingAnchor.constraint(equalTo: khungTongQuan.trailingAnchor),
            cuon.bottomAnchor.constraint(equalTo: khungTongQuan.bottomAnchor),

            ngan.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor, constant: 12),
            ngan.leadingAnchor.constraint(equalTo: cuon.contentLayoutGuide.leadingAnchor, constant: 12),
            ngan.trailingAnchor.constraint(equalTo: cuon.contentLayoutGuide.trailingAnchor, constant: -12),
            ngan.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor, constant: -16),
            ngan.widthAnchor.constraint(equalTo: cuon.frameLayoutGuide.widthAnchor, constant: -24),

            vachVangChao.topAnchor.constraint(equalTo: theChao.topAnchor),
            vachVangChao.bottomAnchor.constraint(equalTo: theChao.bottomAnchor),
            vachVangChao.leadingAnchor.constraint(equalTo: theChao.leadingAnchor),
            vachVangChao.widthAnchor.constraint(equalToConstant: 5),

            lbKickerChao.topAnchor.constraint(equalTo: theChao.topAnchor, constant: 10),
            lbKickerChao.leadingAnchor.constraint(equalTo: vachVangChao.trailingAnchor, constant: 12),
            lbKickerChao.trailingAnchor.constraint(equalTo: theChao.trailingAnchor, constant: -14),

            hangCbbTongQuan.topAnchor.constraint(equalTo: lbKickerChao.bottomAnchor, constant: 8),
            hangCbbTongQuan.leadingAnchor.constraint(equalTo: vachVangChao.trailingAnchor, constant: 12),
            hangCbbTongQuan.trailingAnchor.constraint(lessThanOrEqualTo: theChao.trailingAnchor, constant: -14),

            nhanTomTatTongQuan.topAnchor.constraint(equalTo: hangCbbTongQuan.bottomAnchor, constant: 8),
            nhanTomTatTongQuan.leadingAnchor.constraint(equalTo: vachVangChao.trailingAnchor, constant: 12),
            nhanTomTatTongQuan.trailingAnchor.constraint(equalTo: theChao.trailingAnchor, constant: -14),
            nhanTomTatTongQuan.bottomAnchor.constraint(equalTo: theChao.bottomAnchor, constant: -14),
            caoTomTatConstraint
        ])
    }

    func taoNutLoiTatTongQuan(tieuDe: String, moTa: String, mau: UIColor, tag: Int) -> UIControl {
        let the = UIControl()
        the.tag = tag
        the.backgroundColor = BangMauBCTD.nenThe
        the.layer.cornerRadius = 11
        the.layer.borderWidth = 1
        the.layer.borderColor = BangMauBCTD.vienThe.cgColor
        the.clipsToBounds = true
        the.addTarget(self, action: #selector(bamLoiTatTongQuan(_:)), for: .touchUpInside)

        let vachTrai = UIView()
        vachTrai.backgroundColor = mau
        vachTrai.isUserInteractionEnabled = false
        vachTrai.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(vachTrai)

        let lbChinh = UILabel()
        lbChinh.text = tieuDe
        lbChinh.font = .systemFont(ofSize: 14.5, weight: .bold)
        lbChinh.textColor = BangMauBCTD.chuChinh
        lbChinh.numberOfLines = 0
        lbChinh.lineBreakMode = .byWordWrapping
        lbChinh.adjustsFontSizeToFitWidth = false
        lbChinh.isUserInteractionEnabled = false
        lbChinh.translatesAutoresizingMaskIntoConstraints = false

        let lbPhu = UILabel()
        lbPhu.text = moTa
        lbPhu.font = .systemFont(ofSize: 12.5, weight: .medium)
        lbPhu.textColor = BangMauBCTD.chuMo
        lbPhu.numberOfLines = 0
        lbPhu.lineBreakMode = .byWordWrapping
        lbPhu.adjustsFontSizeToFitWidth = false
        lbPhu.isUserInteractionEnabled = false
        lbPhu.translatesAutoresizingMaskIntoConstraints = false

        the.addSubview(lbChinh)
        the.addSubview(lbPhu)

        NSLayoutConstraint.activate([
            vachTrai.topAnchor.constraint(equalTo: the.topAnchor),
            vachTrai.bottomAnchor.constraint(equalTo: the.bottomAnchor),
            vachTrai.leadingAnchor.constraint(equalTo: the.leadingAnchor),
            vachTrai.widthAnchor.constraint(equalToConstant: 4.5),

            lbChinh.topAnchor.constraint(equalTo: the.topAnchor, constant: 12),
            lbChinh.leadingAnchor.constraint(equalTo: vachTrai.trailingAnchor, constant: 12),
            lbChinh.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -14),

            lbPhu.topAnchor.constraint(equalTo: lbChinh.bottomAnchor, constant: 4),
            lbPhu.leadingAnchor.constraint(equalTo: vachTrai.trailingAnchor, constant: 12),
            lbPhu.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -14),
            lbPhu.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -12)
        ])
        return the
    }

    @objc func bamLoiTatTongQuan(_ sender: UIControl) {
        switch sender.tag {
        case 100:
            mucMenuChinh = .baoCao
        case 101:
            mucMenuChinh = .doSoXemSo
            mucConDoSo = .xemSo
        case 102:
            mucMenuChinh = .doSoXemSo
            mucConDoSo = .nhapSo
        case 103:
            mucMenuChinh = .doSoXemSo
            mucConDoSo = .xuatAnh
        case 105:
            mucMenuChinh = .caiDat
        default:
            break
        }
        napDuLieu()
    }

    func capNhatMenuCaTongQuan() {
        nutChonCaTongQuan.setTitle("Ca: \(caTongQuanDangChon.tieuDe) ▾", for: .normal)
        let cacMuc = CaBaoCaoTongQuan.allCases.map { ca in
            UIAction(title: ca.tieuDe, state: ca == caTongQuanDangChon ? .on : .off) { [weak self] _ in
                guard let self else { return }
                self.caTongQuanDangChon = ca
                self.capNhatMenuCaTongQuan()
                self.napDuLieu()
            }
        }
        nutChonCaTongQuan.menu = UIMenu(title: "Chọn ca báo cáo", children: cacMuc)
    }

    func layTapMaNVChonTongQuan() -> Set<String> {
        let tatCaMa = Set(KhoDuLieu.dungChung.caiDat.danhSachNhanVien.map(\.maNV))
        guard let daLuu = maNVChonTongQuan else { return tatCaMa }
        return daLuu.intersection(tatCaMa)
    }

    func luuMaNVChonTongQuan(_ tap: Set<String>?) {
        maNVChonTongQuan = tap
        if let tap = tap {
            UserDefaults.standard.set(Array(tap), forKey: "dmx_ma_nv_chon_tong_quan_v1")
        } else {
            UserDefaults.standard.removeObject(forKey: "dmx_ma_nv_chon_tong_quan_v1")
        }
    }

    func capNhatMenuNVTongQuan() {
        let dsNV = NhanVienQuanLy.sapXepAZ(KhoDuLieu.dungChung.caiDat.danhSachNhanVien)
        let tapDangChon = layTapMaNVChonTongQuan()
        let tongNV = dsNV.count
        let soChon = tapDangChon.count

        if tongNV == 0 {
            nutChonNVTongQuan.setTitle("👥 NV trong ca: 0 NV ▾", for: .normal)
        } else if soChon >= tongNV {
            nutChonNVTongQuan.setTitle("👥 NV trong ca: Tất cả (\(tongNV)) ▾", for: .normal)
        } else {
            nutChonNVTongQuan.setTitle("👥 NV trong ca: \(soChon)/\(tongNV) NV ▾", for: .normal)
        }
    }

    @objc func moBangChonNhanVienTrongCaTongQuan() {
        let dsNV = NhanVienQuanLy.sapXepAZ(KhoDuLieu.dungChung.caiDat.danhSachNhanVien)
        guard !dsNV.isEmpty else { return }

        let hop = UIViewController()
        hop.view.backgroundColor = UIColor.black.withAlphaComponent(0.12)

        // Khung thẻ chính mang phong cách thương hiệu Điện Máy Xanh (Nền Xanh chủ đạo + Viền Vàng đậm + Vạch Vàng trái)
        let khungDMX = UIView()
        khungDMX.backgroundColor = BangMauBCTD.xanhChuDao
        khungDMX.layer.cornerRadius = 18
        khungDMX.layer.borderWidth = 2.5
        khungDMX.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        khungDMX.clipsToBounds = true
        khungDMX.translatesAutoresizingMaskIntoConstraints = false
        hop.view.addSubview(khungDMX)

        let vachVangTrai = UIView()
        vachVangTrai.backgroundColor = BangMauBCTD.vangSang
        vachVangTrai.translatesAutoresizingMaskIntoConstraints = false
        khungDMX.addSubview(vachVangTrai)

        let lbTieuDe = UILabel()
        lbTieuDe.text = "👥 CHỌN NHÂN VIÊN TRONG CA"
        lbTieuDe.font = .systemFont(ofSize: 15.0, weight: .heavy)
        lbTieuDe.textColor = BangMauBCTD.vangSang
        lbTieuDe.numberOfLines = 0
        lbTieuDe.lineBreakMode = .byWordWrapping
        lbTieuDe.adjustsFontSizeToFitWidth = false

        let nutXong = UIButton(type: .system, primaryAction: UIAction { [weak hop] _ in
            hop?.dismiss(animated: true)
        })
        nutXong.setTitle("Xong", for: .normal)
        nutXong.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .heavy)
        nutXong.titleLabel?.numberOfLines = 0
        nutXong.titleLabel?.lineBreakMode = .byWordWrapping
        nutXong.titleLabel?.adjustsFontSizeToFitWidth = false
        nutXong.backgroundColor = BangMauBCTD.vangSang
        nutXong.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
        nutXong.layer.cornerRadius = 9
        nutXong.layer.borderWidth = 1.2
        nutXong.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        nutXong.contentEdgeInsets = UIEdgeInsets(top: 6, left: 14, bottom: 6, right: 14)
        nutXong.setContentHuggingPriority(.required, for: .horizontal)
        nutXong.setContentCompressionResistancePriority(.required, for: .horizontal)

        let hangDau = UIStackView(arrangedSubviews: [lbTieuDe, nutXong])
        hangDau.axis = .horizontal
        hangDau.spacing = 8
        hangDau.alignment = .center

        let nhanMoTa = UILabel()
        nhanMoTa.font = .systemFont(ofSize: 12.5, weight: .semibold)
        nhanMoTa.textColor = .white
        nhanMoTa.numberOfLines = 0
        nhanMoTa.lineBreakMode = .byWordWrapping
        nhanMoTa.adjustsFontSizeToFitWidth = false

        let nutAll = UIButton(type: .system)
        nutAll.setTitle("✅ Chọn tất cả (\(dsNV.count))", for: .normal)
        nutAll.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .heavy)
        nutAll.titleLabel?.numberOfLines = 0
        nutAll.titleLabel?.lineBreakMode = .byWordWrapping
        nutAll.titleLabel?.adjustsFontSizeToFitWidth = false
        nutAll.backgroundColor = BangMauBCTD.vangSang
        nutAll.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
        nutAll.layer.cornerRadius = 9
        nutAll.layer.borderWidth = 1.5
        nutAll.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
        nutAll.contentEdgeInsets = UIEdgeInsets(top: 8, left: 10, bottom: 8, right: 10)

        let nutNone = UIButton(type: .system)
        nutNone.setTitle("⬜ Bỏ chọn tất cả", for: .normal)
        nutNone.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        nutNone.titleLabel?.numberOfLines = 0
        nutNone.titleLabel?.lineBreakMode = .byWordWrapping
        nutNone.titleLabel?.adjustsFontSizeToFitWidth = false
        nutNone.backgroundColor = BangMauBCTD.nenThePhu
        nutNone.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutNone.layer.cornerRadius = 9
        nutNone.layer.borderWidth = 1.5
        nutNone.layer.borderColor = BangMauBCTD.vangSang.cgColor
        nutNone.contentEdgeInsets = UIEdgeInsets(top: 8, left: 10, bottom: 8, right: 10)

        let hangNut = UIStackView(arrangedSubviews: [nutAll, nutNone])
        hangNut.axis = .horizontal
        hangNut.spacing = 8
        hangNut.distribution = .fillEqually

        // Khung trắng bên trong viền vàng chứa danh sách nhân viên
        let khungDanhSach = UIView()
        khungDanhSach.backgroundColor = BangMauBCTD.nenThe
        khungDanhSach.layer.cornerRadius = 12
        khungDanhSach.layer.borderWidth = 1.8
        khungDanhSach.layer.borderColor = BangMauBCTD.vangSang.cgColor
        khungDanhSach.clipsToBounds = true

        let cuon = UIScrollView()
        cuon.alwaysBounceVertical = true
        cuon.translatesAutoresizingMaskIntoConstraints = false
        khungDanhSach.addSubview(cuon)

        let nganDS = UIStackView()
        nganDS.axis = .vertical
        nganDS.spacing = 7
        nganDS.translatesAutoresizingMaskIntoConstraints = false
        cuon.addSubview(nganDS)

        var cacNutHang: [(nv: NhanVienQuanLy, nut: UIButton, vachVang: UIView)] = []

        func capNhatTrangThaiBang() {
            let tap = self.layTapMaNVChonTongQuan()
            nhanMoTa.text = "Đang chọn \(tap.count)/\(dsNV.count) nhân viên làm trong ca • Báo cáo Tổng quan chỉ phân tích các nhân viên được tích chọn:"
            for (nv, nut, vachVang) in cacNutHang {
                let chon = tap.contains(nv.maNV)
                let icon = chon ? "☑️" : "⬜"
                nut.setTitle("\(icon)  \(nv.hoTen) — Mã NV: \(nv.maNV)", for: .normal)
                if chon {
                    nut.backgroundColor = BangMauBCTD.vangNhatNen
                    nut.layer.borderWidth = 1.8
                    nut.layer.borderColor = BangMauBCTD.xanhChuDao.cgColor
                    nut.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
                    vachVang.backgroundColor = BangMauBCTD.vangChuDao
                    vachVang.isHidden = false
                } else {
                    nut.backgroundColor = BangMauBCTD.nenThe
                    nut.layer.borderWidth = 1.0
                    nut.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
                    nut.setTitleColor(BangMauBCTD.chuPhu, for: .normal)
                    vachVang.isHidden = true
                }
            }
        }

        for nv in dsNV {
            let nut = UIButton(type: .system, primaryAction: UIAction { [weak self] _ in
                guard let self else { return }
                var tap = self.layTapMaNVChonTongQuan()
                if tap.contains(nv.maNV) {
                    tap.remove(nv.maNV)
                } else {
                    tap.insert(nv.maNV)
                }
                let tatCa = Set(dsNV.map(\.maNV))
                self.luuMaNVChonTongQuan(tap == tatCa ? nil : tap)
                capNhatTrangThaiBang()
                self.capNhatMenuNVTongQuan()
                self.napDuLieu()
            })
            nut.titleLabel?.font = .systemFont(ofSize: 14.0, weight: .bold)
            nut.titleLabel?.numberOfLines = 0
            nut.titleLabel?.lineBreakMode = .byWordWrapping
            nut.titleLabel?.adjustsFontSizeToFitWidth = false
            nut.contentHorizontalAlignment = .left
            nut.contentEdgeInsets = UIEdgeInsets(top: 11, left: 14, bottom: 11, right: 12)
            nut.layer.cornerRadius = 10
            nut.clipsToBounds = true

            let vachVang = UIView()
            vachVang.backgroundColor = BangMauBCTD.vangChuDao
            vachVang.isUserInteractionEnabled = false
            vachVang.translatesAutoresizingMaskIntoConstraints = false
            nut.addSubview(vachVang)
            NSLayoutConstraint.activate([
                vachVang.topAnchor.constraint(equalTo: nut.topAnchor),
                vachVang.bottomAnchor.constraint(equalTo: nut.bottomAnchor),
                vachVang.leadingAnchor.constraint(equalTo: nut.leadingAnchor),
                vachVang.widthAnchor.constraint(equalToConstant: 5)
            ])

            cacNutHang.append((nv, nut, vachVang))
            nganDS.addArrangedSubview(nut)
        }

        nutAll.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.luuMaNVChonTongQuan(nil)
            capNhatTrangThaiBang()
            self.capNhatMenuNVTongQuan()
            self.napDuLieu()
        }, for: .touchUpInside)

        nutNone.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.luuMaNVChonTongQuan([])
            capNhatTrangThaiBang()
            self.capNhatMenuNVTongQuan()
            self.napDuLieu()
        }, for: .touchUpInside)

        capNhatTrangThaiBang()

        [hangDau, nhanMoTa, hangNut, khungDanhSach].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            khungDMX.addSubview($0)
        }

        NSLayoutConstraint.activate([
            khungDMX.topAnchor.constraint(equalTo: hop.view.safeAreaLayoutGuide.topAnchor, constant: 8),
            khungDMX.leadingAnchor.constraint(equalTo: hop.view.leadingAnchor, constant: 8),
            khungDMX.trailingAnchor.constraint(equalTo: hop.view.trailingAnchor, constant: -8),
            khungDMX.bottomAnchor.constraint(equalTo: hop.view.safeAreaLayoutGuide.bottomAnchor, constant: -8),

            vachVangTrai.topAnchor.constraint(equalTo: khungDMX.topAnchor),
            vachVangTrai.bottomAnchor.constraint(equalTo: khungDMX.bottomAnchor),
            vachVangTrai.leadingAnchor.constraint(equalTo: khungDMX.leadingAnchor),
            vachVangTrai.widthAnchor.constraint(equalToConstant: 5),

            hangDau.topAnchor.constraint(equalTo: khungDMX.topAnchor, constant: 12),
            hangDau.leadingAnchor.constraint(equalTo: vachVangTrai.trailingAnchor, constant: 12),
            hangDau.trailingAnchor.constraint(equalTo: khungDMX.trailingAnchor, constant: -12),

            nhanMoTa.topAnchor.constraint(equalTo: hangDau.bottomAnchor, constant: 6),
            nhanMoTa.leadingAnchor.constraint(equalTo: vachVangTrai.trailingAnchor, constant: 12),
            nhanMoTa.trailingAnchor.constraint(equalTo: khungDMX.trailingAnchor, constant: -12),

            hangNut.topAnchor.constraint(equalTo: nhanMoTa.bottomAnchor, constant: 10),
            hangNut.leadingAnchor.constraint(equalTo: vachVangTrai.trailingAnchor, constant: 12),
            hangNut.trailingAnchor.constraint(equalTo: khungDMX.trailingAnchor, constant: -12),

            khungDanhSach.topAnchor.constraint(equalTo: hangNut.bottomAnchor, constant: 10),
            khungDanhSach.leadingAnchor.constraint(equalTo: vachVangTrai.trailingAnchor, constant: 10),
            khungDanhSach.trailingAnchor.constraint(equalTo: khungDMX.trailingAnchor, constant: -10),
            khungDanhSach.bottomAnchor.constraint(equalTo: khungDMX.bottomAnchor, constant: -10),

            cuon.topAnchor.constraint(equalTo: khungDanhSach.topAnchor),
            cuon.leadingAnchor.constraint(equalTo: khungDanhSach.leadingAnchor),
            cuon.trailingAnchor.constraint(equalTo: khungDanhSach.trailingAnchor),
            cuon.bottomAnchor.constraint(equalTo: khungDanhSach.bottomAnchor),

            nganDS.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor, constant: 10),
            nganDS.leadingAnchor.constraint(equalTo: cuon.frameLayoutGuide.leadingAnchor, constant: 10),
            nganDS.trailingAnchor.constraint(equalTo: cuon.frameLayoutGuide.trailingAnchor, constant: -10),
            nganDS.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor, constant: -14)
        ])

        hop.modalPresentationStyle = .pageSheet
        if let sheet = hop.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
        }
        present(hop, animated: true)
    }

    @objc func doiTabTongQuan(_ sender: UISegmentedControl) {
        tabTongQuanDangChon = TabTongQuan(rawValue: sender.selectedSegmentIndex) ?? .tienDoNoiBat
        capNhatHienThiTabTongQuan()
        napDuLieu()
    }

    @objc func doiCheDoTienDoTongQuan(_ sender: UISegmentedControl) {
        cheDoTienDoTongQuan = (sender.selectedSegmentIndex == 1) ? .realtime : .luyKe
        napDuLieu()
    }

    @objc func bamMoRongNganhHangTongQuan() {
        moRongNganhHangTongQuan.toggle()
        napDuLieu()
    }

    @objc func bamMoRongNhanVienTongQuan() {
        moRongNhanVienTongQuan.toggle()
        napDuLieu()
    }

    @objc func doiCheDoTroLyAI() {
        dangXemBanTinSangAI = (segCheDoTroLyAI.selectedSegmentIndex == 1)
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngayHienTai)
        if dangXemBanTinSangAI {
            danhDauDaXemBanTinSangHienTai()
            if banTinSangHienTai == nil && !dangTaiBanTinSang {
                kiemTraBanTinSangMoi(hienPopupNeuMoi: false, tuTaoNeuThieu: true)
            }
        } else {
            danhDauDaXemThuKyAIHienTai()
        }
        capNhatGiaoDienTabTroLyAI(dl: dl)
    }

    @objc func bamPhanTichLaiThuKyAI() {
        if dangXemBanTinSangAI {
            taiLaiBanTinSangThuCong()
            return
        }
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngayHienTai)
        chayPhanTichThuKyAI(dl: dl, epChayLai: true)
    }

    @objc func xuLyMoBanTinSangTuThongBao() {
        mucMenuChinh = .tongQuan
        tabTongQuanDangChon = .troLyAI
        dangXemBanTinSangAI = true
        segCheDoTroLyAI.selectedSegmentIndex = 1
        danhDauDaXemBanTinSangHienTai()
        capNhatTrangThaiMuc()
        capNhatHienThiTabTongQuan()
        napDuLieu()
        kiemTraBanTinSangMoi(hienPopupNeuMoi: false, tuTaoNeuThieu: true)
    }

    @objc func xuLyMoBaoCaoThuKyAITuThongBao() {
        mucMenuChinh = .tongQuan
        tabTongQuanDangChon = .troLyAI
        dangXemBanTinSangAI = false
        segCheDoTroLyAI.selectedSegmentIndex = 0
        danhDauDaXemThuKyAIHienTai()
        capNhatTrangThaiMuc()
        capNhatHienThiTabTongQuan()
        napDuLieu()
        kiemTraKetQuaBaoCaoAIVPSChuaXem()
    }

    @objc func bamMoThongBao1DongTongQuan() {
        if coBaoCaoThuKyAIMoiChuaXem {
            mucMenuChinh = .tongQuan
            tabTongQuanDangChon = .troLyAI
            dangXemBanTinSangAI = false
            segCheDoTroLyAI.selectedSegmentIndex = 0
            danhDauDaXemThuKyAIHienTai()
            capNhatTrangThaiMuc()
            capNhatHienThiTabTongQuan()
            napDuLieu()
            return
        }
        if coBanTinSangMoiChuaXem {
            mucMenuChinh = .tongQuan
            tabTongQuanDangChon = .troLyAI
            dangXemBanTinSangAI = true
            segCheDoTroLyAI.selectedSegmentIndex = 1
            danhDauDaXemBanTinSangHienTai()
            capNhatTrangThaiMuc()
            capNhatHienThiTabTongQuan()
            napDuLieu()
        }
    }

    @objc func bamDongThongBao1DongTongQuan() {
        if coBaoCaoThuKyAIMoiChuaXem {
            danhDauDaXemThuKyAIHienTai()
        }
        if coBanTinSangMoiChuaXem {
            danhDauDaXemBanTinSangHienTai()
        }
        capNhatThanhThongBao1DongTongQuan()
    }

    func capNhatHienThiTabTongQuan() {
        segTabTongQuan.selectedSegmentIndex = tabTongQuanDangChon.rawValue
        theTienDoTongQuan.isHidden = (tabTongQuanDangChon != .tienDoNoiBat)
        theChaoTongQuan.isHidden = (tabTongQuanDangChon != .baoCaoVanBan)
        theTroLyAITongQuan.isHidden = (tabTongQuanDangChon != .troLyAI)
        if mucMenuChinh == .tongQuan && tabTongQuanDangChon == .troLyAI {
            if dangXemBanTinSangAI {
                danhDauDaXemBanTinSangHienTai()
            } else {
                danhDauDaXemThuKyAIHienTai()
            }
        }
        capNhatThanhThongBao1DongTongQuan()
        capNhatBoCucHaiCotTienDoTongQuan()
    }

    func capNhatBoCucHaiCotTienDoTongQuan() {
        let rong = khungTongQuan.bounds.width > 0 ? khungTongQuan.bounds.width : view.bounds.width
        let haiCot = rong >= 660
        let targetAxis: NSLayoutConstraint.Axis = haiCot ? .horizontal : .vertical
        if nganHaiCotTienDoTongQuan.axis != targetAxis {
            nganHaiCotTienDoTongQuan.axis = targetAxis
            nganHaiCotTienDoTongQuan.distribution = haiCot ? .fillEqually : .fill
            nganHaiCotTienDoTongQuan.alignment = haiCot ? .top : .fill
            nganHaiCotTienDoTongQuan.spacing = haiCot ? 14 : 16
        }
    }

    func dinhDangPhanTramGonVN(_ value: Double, soLeToiDa: Int = 1) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "vi_VN")
        f.numberStyle = .decimal
        f.minimumFractionDigits = 0
        f.maximumFractionDigits = soLeToiDa
        let s = f.string(from: NSNumber(value: value)) ?? String(format: "%.\(soLeToiDa)f", value)
        return "\(s)%"
    }

    func taoBadgePhanTramTongQuan(chu: String, nen: UIColor, mauChu: UIColor) -> UIView {
        let khung = UIView()
        khung.backgroundColor = nen
        khung.layer.cornerRadius = 11
        khung.clipsToBounds = true
        khung.translatesAutoresizingMaskIntoConstraints = false

        let lb = UILabel()
        lb.text = chu
        lb.font = UIFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .heavy)
        lb.textColor = mauChu
        lb.textAlignment = .center
        lb.setContentHuggingPriority(.required, for: .horizontal)
        lb.setContentCompressionResistancePriority(.required, for: .horizontal)
        lb.translatesAutoresizingMaskIntoConstraints = false
        khung.addSubview(lb)

        NSLayoutConstraint.activate([
            khung.widthAnchor.constraint(greaterThanOrEqualToConstant: 66),
            lb.topAnchor.constraint(equalTo: khung.topAnchor, constant: 4),
            lb.bottomAnchor.constraint(equalTo: khung.bottomAnchor, constant: -4),
            lb.leadingAnchor.constraint(equalTo: khung.leadingAnchor, constant: 8),
            lb.trailingAnchor.constraint(equalTo: khung.trailingAnchor, constant: -8)
        ])
        return khung
    }

    func taoDongNganhHangNoiBatTQ(dong: DongThiDua, coSao: Bool, laRealtime: Bool) -> UIView {
        let row = UIView()
        row.backgroundColor = BangMauBCTD.nenThe
        row.layer.cornerRadius = 10
        row.layer.borderWidth = 1
        row.layer.borderColor = BangMauBCTD.vienThe.cgColor

        let tenLoc = KhoDuLieu.apDungLocTuCaiDat(dong.tenNganhHang)
        let lbTen = UILabel()
        lbTen.text = coSao ? "⭐ \(tenLoc)" : tenLoc
        lbTen.font = .systemFont(ofSize: 13.5, weight: .semibold)
        lbTen.textColor = BangMauBCTD.chuChinh
        lbTen.numberOfLines = 1
        lbTen.lineBreakMode = .byTruncatingTail
        lbTen.setContentHuggingPriority(.defaultLow, for: .horizontal)
        lbTen.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let lbSo = UILabel()
        lbSo.text = "\(dong.thucHien.chuoiSoGonVN)/\(dong.target.chuoiSoGonVN)"
        lbSo.font = UIFont.monospacedDigitSystemFont(ofSize: 13.0, weight: .bold)
        lbSo.textColor = BangMauBCTD.chuTieuDe
        lbSo.textAlignment = .right
        lbSo.setContentHuggingPriority(.required, for: .horizontal)
        lbSo.setContentCompressionResistancePriority(.required, for: .horizontal)

        let pt = laRealtime ? dong.phanTramHT : dong.phanTramDuBao
        let mau = BangMauBCTD.mauTrangThai(phanTram: pt)
        let badge = taoBadgePhanTramTongQuan(
            chu: dinhDangPhanTramGonVN(pt, soLeToiDa: 1),
            nen: mau.pill,
            mauChu: mau.chu
        )

        let hang = UIStackView(arrangedSubviews: [lbTen, lbSo, badge])
        hang.axis = .horizontal
        hang.spacing = 8
        hang.alignment = .center
        hang.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(hang)

        NSLayoutConstraint.activate([
            hang.topAnchor.constraint(equalTo: row.topAnchor, constant: 8),
            hang.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -8),
            hang.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 10),
            hang.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -10)
        ])
        return row
    }

    func taoDongNhanVienNoiBatTQ(
        item: TongHopNhanVien,
        hangThu: Int,
        soTop: Int,
        soBottom: Int,
        tongNV: Int,
        targetMoiNV: Double
    ) -> UIView {
        let laTop = soTop > 0 && hangThu <= soTop && abs(item.doanhThuQD) > 0.0001
        let laBottom = !laTop && soBottom > 0 && (tongNV - hangThu) < soBottom && tongNV > soTop

        let row = UIView()
        row.layer.cornerRadius = 10
        row.layer.borderWidth = 1
        if laTop {
            row.backgroundColor = BangMauBCTD.vangKhaNenDong
            row.layer.borderColor = BangMauBCTD.vangKhaPill.cgColor
        } else if laBottom {
            row.backgroundColor = BangMauBCTD.doYeuNenDong
            row.layer.borderColor = BangMauBCTD.doYeuPill.cgColor
        } else {
            row.backgroundColor = BangMauBCTD.nenThe
            row.layer.borderColor = BangMauBCTD.vienThe.cgColor
        }

        let huyHieu = KhoDuLieu.huyChuongHang(hangThu, gioiHanTop: soTop)
        let tenAttr = NSMutableAttributedString(
            string: "\(huyHieu) ",
            attributes: [
                .font: UIFont.systemFont(ofSize: 13.5, weight: .heavy),
                .foregroundColor: BangMauBCTD.chuTieuDe
            ]
        )
        tenAttr.append(NSAttributedString(
            string: item.nhanVien.hoTen,
            attributes: [
                .font: UIFont.systemFont(ofSize: 13.5, weight: .semibold),
                .foregroundColor: BangMauBCTD.chuChinh
            ]
        ))
        if !item.nhanVien.maNV.isEmpty {
            tenAttr.append(NSAttributedString(
                string: " (\(item.nhanVien.maNV))",
                attributes: [
                    .font: UIFont.systemFont(ofSize: 12.0, weight: .medium),
                    .foregroundColor: BangMauBCTD.chuMo
                ]
            ))
        }

        let lbTen = UILabel()
        lbTen.attributedText = tenAttr
        lbTen.numberOfLines = 1
        lbTen.lineBreakMode = .byTruncatingTail
        lbTen.setContentHuggingPriority(.defaultLow, for: .horizontal)
        lbTen.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let lbDT = UILabel()
        lbDT.text = "\(item.doanhThuQD.chuoiSoGonVN) tr"
        lbDT.font = UIFont.monospacedDigitSystemFont(ofSize: 13.0, weight: .bold)
        lbDT.textColor = BangMauBCTD.chuTieuDe
        lbDT.textAlignment = .right
        lbDT.setContentHuggingPriority(.required, for: .horizontal)
        lbDT.setContentCompressionResistancePriority(.required, for: .horizontal)

        let badgeView: UIView
        if targetMoiNV > 0.0001 {
            let ptHTDT = (item.doanhThuQD / targetMoiNV) * 100.0
            let mauBadge: (chu: UIColor, pill: UIColor)
            if ptHTDT >= 99.995 {
                mauBadge = (BangMauBCTD.xanhDatChu, BangMauBCTD.xanhDatPill)
            } else if ptHTDT >= 70.0 {
                mauBadge = (BangMauBCTD.vangKhaChu, BangMauBCTD.vangKhaPill)
            } else {
                mauBadge = (BangMauBCTD.doYeuChu, BangMauBCTD.doYeuPill)
            }
            badgeView = taoBadgePhanTramTongQuan(
                chu: dinhDangPhanTramGonVN(ptHTDT, soLeToiDa: 2),
                nen: mauBadge.pill,
                mauChu: mauBadge.chu
            )
        } else {
            badgeView = taoBadgePhanTramTongQuan(
                chu: "—",
                nen: BangMauBCTD.nenThePhu,
                mauChu: BangMauBCTD.chuMo
            )
        }

        let hang = UIStackView(arrangedSubviews: [lbTen, lbDT, badgeView])
        hang.axis = .horizontal
        hang.spacing = 8
        hang.alignment = .center
        hang.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(hang)

        NSLayoutConstraint.activate([
            hang.topAnchor.constraint(equalTo: row.topAnchor, constant: 8),
            hang.bottomAnchor.constraint(equalTo: row.bottomAnchor, constant: -8),
            hang.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 10),
            hang.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -10)
        ])
        return row
    }

    func capNhatTabTienDoNoiBatTongQuan(duLieu: DuLieuNgayDMX) {
        let kho = KhoDuLieu.dungChung
        let caiDat = kho.caiDat
        let cheDo = cheDoTienDoTongQuan
        let laRT = (cheDo == .realtime)
        segCheDoTienDoTongQuan.selectedSegmentIndex = laRT ? 1 : 0

        // 1. Lấy danh sách thi đua theo chế độ (Lũy kế fallback sang ngày gần nhất cùng tháng nếu ngày đang chọn chưa quét)
        var dsGoc: [DongThiDua]
        if laRT {
            dsGoc = duLieu.danhSachThiDuaRealtime
        } else if !duLieu.danhSachThiDua.isEmpty {
            dsGoc = duLieu.danhSachThiDua
        } else {
            let khoaNgay = duLieu.khoaNgay
            let thang = String(khoaNgay.prefix(7))
            let lichSu = kho.layBanSaoAnToan().cacNgay
            let khoaGanNhat = lichSu.keys.filter { k in
                k.hasPrefix(thang) && k <= khoaNgay && lichSu[k]?.danhSachThiDua.isEmpty == false
            }.max()
            let ngayLK = khoaGanNhat.flatMap { TienIchNgay.khoa.date(from: $0) }
            dsGoc = ngayLK.map { kho.duLieu(cho: $0).danhSachThiDua } ?? []
        }

        // Lọc theo danh sách môn đang theo dõi (nếu người dùng có chọn)
        let tapTheoDoi = Set(caiDat.khoaMonTheoDoi(cho: cheDo))
        if !tapTheoDoi.isEmpty {
            dsGoc = dsGoc.filter { dong in
                let k = KhoDuLieu.chuanHoaKhoaLienMachThiDua(dong.tenNganhHangGoc.isEmpty ? dong.tenNganhHang : dong.tenNganhHangGoc)
                return tapTheoDoi.contains(k)
            }
        }

        let dsCoTarget = dsGoc.filter { $0.target > 0.0001 }
        let soMonDat = dsCoTarget.filter { laRT ? $0.daDat : $0.daHoanThanhDuBao }.count
        lbTieuDeNganhHangTQ.text = "NGÀNH HÀNG TRỌNG TÂM (\(soMonDat)/\(dsCoTarget.count) ĐẠT)"

        // Cập nhật cụm Doanh thu tương ứng (Lũy kế / Realtime) thay cho tiêu đề cũ
        let dtGoc = laRT ? duLieu.doanhThuRealtime : duLieu.doanhThu
        let dtHienThiTQ = doanhThuHienThi(dtGoc, cheDo: cheDo)
        cumDoanhThuTongQuan.capNhat(
            doanhThu: dtHienThiTQ,
            soNganhDat: soMonDat,
            tongSoNganh: dsCoTarget.count,
            ngay: ngayHienTai,
            cheDo: cheDo,
            dangXemBieuDo: false
        )

        let khoaMon: (DongThiDua) -> String = { dong in
            KhoDuLieu.chuanHoaKhoaLienMachThiDua(dong.tenNganhHangGoc.isEmpty ? dong.tenNganhHang : dong.tenNganhHangGoc)
        }
        let dsSapXep = dsGoc.sorted { a, b in
            let saoA = caiDat.coDanhDauSao(khoa: khoaMon(a))
            let saoB = caiDat.coDanhDauSao(khoa: khoaMon(b))
            if saoA != saoB { return saoA }
            let ptA = laRT ? a.phanTramHT : a.phanTramDuBao
            let ptB = laRT ? b.phanTramHT : b.phanTramDuBao
            if abs(ptA - ptB) > 0.001 { return ptA > ptB }
            return a.tenNganhHang.localizedCaseInsensitiveCompare(b.tenNganhHang) == .orderedAscending
        }

        nganDanhSachNganhHangTQ.arrangedSubviews.forEach { v in
            nganDanhSachNganhHangTQ.removeArrangedSubview(v)
            v.removeFromSuperview()
        }

        if dsSapXep.isEmpty {
            let lbTrong = UILabel()
            lbTrong.text = "Chưa có dữ liệu thi đua \(cheDo.tieuDe.lowercased()) cho ngày này."
            lbTrong.font = .systemFont(ofSize: 13.0, weight: .medium)
            lbTrong.textColor = BangMauBCTD.chuMo
            lbTrong.numberOfLines = 0
            nganDanhSachNganhHangTQ.addArrangedSubview(lbTrong)
            nutMoRongNganhHangTQ.isHidden = true
        } else {
            let gioiHan = 8
            let dsHien = moRongNganhHangTongQuan ? dsSapXep : Array(dsSapXep.prefix(gioiHan))
            for dong in dsHien {
                let coSao = caiDat.coDanhDauSao(khoa: khoaMon(dong))
                nganDanhSachNganhHangTQ.addArrangedSubview(
                    taoDongNganhHangNoiBatTQ(dong: dong, coSao: coSao, laRealtime: laRT)
                )
            }
            if dsSapXep.count > gioiHan {
                nutMoRongNganhHangTQ.isHidden = false
                nutMoRongNganhHangTQ.setTitle(
                    moRongNganhHangTongQuan ? "Thu gọn ▴" : "Xem tất cả (\(dsSapXep.count) ngành hàng) ▾",
                    for: .normal
                )
            } else {
                nutMoRongNganhHangTQ.isHidden = true
            }
        }

        // 2. Nhân viên Top đầu & Top cuối (VD: 1, 2, 3 và 15, 16, 17)
        let dsNV = kho.tongHopNhanVien(den: ngayHienTai, sapXep: .doanhThuQD, cheDo: cheDo)
        let (soTop, soBottom) = KhoDuLieu.soLuongTopBottom(tongNV: dsNV.count)
        let tgInfo = kho.targetDoanhThuMoiNhanVien(
            cho: ngayHienTai,
            cheDo: cheDo,
            soNhanVien: dsNV.isEmpty ? nil : dsNV.count
        )

        nganDanhSachNhanVienTQ.arrangedSubviews.forEach { v in
            nganDanhSachNhanVienTQ.removeArrangedSubview(v)
            v.removeFromSuperview()
        }

        if dsNV.isEmpty {
            let lbTrongNV = UILabel()
            lbTrongNV.text = "Chưa có dữ liệu doanh thu nhân viên \(cheDo.tieuDe.lowercased())."
            lbTrongNV.font = .systemFont(ofSize: 13.0, weight: .medium)
            lbTrongNV.textColor = BangMauBCTD.chuMo
            lbTrongNV.numberOfLines = 0
            nganDanhSachNhanVienTQ.addArrangedSubview(lbTrongNV)
            nutMoRongNhanVienTQ.isHidden = true
        } else if moRongNhanVienTongQuan || dsNV.count <= (soTop + soBottom) {
            for (idx, nv) in dsNV.enumerated() {
                nganDanhSachNhanVienTQ.addArrangedSubview(
                    taoDongNhanVienNoiBatTQ(
                        item: nv,
                        hangThu: idx + 1,
                        soTop: soTop,
                        soBottom: soBottom,
                        tongNV: dsNV.count,
                        targetMoiNV: tgInfo.targetMoiNV
                    )
                )
            }
            if dsNV.count > (soTop + soBottom) {
                nutMoRongNhanVienTQ.isHidden = false
                nutMoRongNhanVienTQ.setTitle("Thu gọn ▴", for: .normal)
            } else {
                nutMoRongNhanVienTQ.isHidden = true
            }
        } else {
            // Hiện Top đầu (1, 2, 3) + vạch phân tách + Top cuối (VD: 15, 16, 17)
            for idx in 0..<min(soTop, dsNV.count) {
                nganDanhSachNhanVienTQ.addArrangedSubview(
                    taoDongNhanVienNoiBatTQ(
                        item: dsNV[idx],
                        hangThu: idx + 1,
                        soTop: soTop,
                        soBottom: soBottom,
                        tongNV: dsNV.count,
                        targetMoiNV: tgInfo.targetMoiNV
                    )
                )
            }

            if soBottom > 0 && dsNV.count > soTop {
                let lbPhanCach = UILabel()
                lbPhanCach.text = "··· Nhóm cuối cần thúc đẩy ···"
                lbPhanCach.font = .systemFont(ofSize: 11.5, weight: .bold)
                lbPhanCach.textColor = BangMauBCTD.chuMo
                lbPhanCach.textAlignment = .center
                nganDanhSachNhanVienTQ.addArrangedSubview(lbPhanCach)

                let batDauCuoi = max(soTop, dsNV.count - soBottom)
                for idx in batDauCuoi..<dsNV.count {
                    nganDanhSachNhanVienTQ.addArrangedSubview(
                        taoDongNhanVienNoiBatTQ(
                            item: dsNV[idx],
                            hangThu: idx + 1,
                            soTop: soTop,
                            soBottom: soBottom,
                            tongNV: dsNV.count,
                            targetMoiNV: tgInfo.targetMoiNV
                        )
                    )
                }
            }

            nutMoRongNhanVienTQ.isHidden = false
            nutMoRongNhanVienTQ.setTitle("Xem tất cả (\(dsNV.count) NV) ▾", for: .normal)
        }
        capNhatBoCucHaiCotTienDoTongQuan()
    }

    // MARK: - Thư ký AI Điều hành (Tự động tổng hợp khi có dữ liệu & Hiện popup thông báo báo cáo mới)

    private func khoaCacheThuKyAI(ngayStr: String) -> String {
        let sid = BoNhoSieuThiDMX.idDangChon.isEmpty ? "default" : BoNhoSieuThiDMX.idDangChon
        return "dmx.thuKyAI.baoCao.v1.\(sid).\(ngayStr)"
    }

    func duLieuCoSoDePhanTichAI(_ dl: DuLieuNgayDMX) -> Bool {
        if dl.doanhThu.coDuLieu || dl.doanhThuRealtime.coDuLieu { return true }
        if !dl.danhSachThiDua.isEmpty || !dl.danhSachThiDuaRealtime.isEmpty { return true }
        if !dl.doanhThuNhanVien.isEmpty || !dl.doanhThuNhanVienRealtime.isEmpty { return true }
        return false
    }

    func taoDauVanTayDuLieuThuKyAI(dl: DuLieuNgayDMX) -> String {
        let sid = BoNhoSieuThiDMX.idDangChon.isEmpty ? "default" : BoNhoSieuThiDMX.idDangChon
        let dtLK = dl.doanhThu
        let dtRT = dl.doanhThuRealtime
        let tongThucHienTD = dl.danhSachThiDua.reduce(0.0) { $0 + $1.thucHien }
        let tongDTNV = dl.doanhThuNhanVien.reduce(0.0) { $0 + $1.doanhThuQD }
        return [
            sid,
            dl.khoaNgay,
            String(format: "%.2f", dtLK.doanhThuQuyDoi),
            String(format: "%.2f", dtLK.targetQuyDoi),
            String(format: "%.2f", dtRT.doanhThuQuyDoi),
            "\(dl.danhSachThiDua.count)",
            String(format: "%.2f", tongThucHienTD),
            "\(dl.doanhThuNhanVien.count)",
            String(format: "%.2f", tongDTNV)
        ].joined(separator: "|")
    }

    func docCacheThuKyAI(ngayStr: String) -> [String: String]? {
        UserDefaults.standard.dictionary(forKey: khoaCacheThuKyAI(ngayStr: ngayStr)) as? [String: String]
    }

    private var khoaDaXemBanTinSangV2: String { "dmx.banTinSang.daXemNgay.v2" }

    func daXemBanTinSang(ngay: String) -> Bool {
        guard !ngay.isEmpty else { return true }
        let daXem = UserDefaults.standard.string(forKey: khoaDaXemBanTinSangV2)
            ?? UserDefaults.standard.string(forKey: "dmx.banTinSang.daPopupNgay.v1")
            ?? ""
        return daXem == ngay
    }

    func danhDauDaXemBanTinSangHienTai() {
        if let ngay = banTinSangHienTai?.ngay, !ngay.isEmpty {
            UserDefaults.standard.set(ngay, forKey: khoaDaXemBanTinSangV2)
            UserDefaults.standard.set(ngay, forKey: "dmx.banTinSang.daPopupNgay.v1")
        }
        coBanTinSangMoiChuaXem = false
        capNhatThanhThongBao1DongTongQuan()
    }

    func danhDauDaXemThuKyAIHienTai() {
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngayHienTai)
        let ngayStr = dl.khoaNgay.isEmpty ? TienIchNgay.khoa.string(from: ngayHienTai) : dl.khoaNgay
        if var cache = docCacheThuKyAI(ngayStr: ngayStr) {
            cache["daXem"] = "1"
            cache["daPopup"] = "1"
            UserDefaults.standard.set(cache, forKey: khoaCacheThuKyAI(ngayStr: ngayStr))
        }
        coBaoCaoThuKyAIMoiChuaXem = false
        capNhatThanhThongBao1DongTongQuan()
    }

    func dongBoTrangThaiChuaXemBaoCaoAI(dl: DuLieuNgayDMX) {
        let ngayStr = dl.khoaNgay.isEmpty ? TienIchNgay.khoa.string(from: ngayHienTai) : dl.khoaNgay
        let dangMoTroLyAI = (mucMenuChinh == .tongQuan && tabTongQuanDangChon == .troLyAI)

        if let cache = docCacheThuKyAI(ngayStr: ngayStr), !(cache["noiDung"] ?? "").isEmpty {
            if dangMoTroLyAI && !dangXemBanTinSangAI {
                if cache["daXem"] == "0" {
                    var capNhat = cache
                    capNhat["daXem"] = "1"
                    UserDefaults.standard.set(capNhat, forKey: khoaCacheThuKyAI(ngayStr: ngayStr))
                }
                coBaoCaoThuKyAIMoiChuaXem = false
            } else {
                coBaoCaoThuKyAIMoiChuaXem = (cache["daXem"] == "0")
            }
        } else {
            coBaoCaoThuKyAIMoiChuaXem = false
        }

        if let bt = banTinSangHienTai, !bt.noiDung.isEmpty, !bt.ngay.isEmpty {
            if dangMoTroLyAI && dangXemBanTinSangAI {
                UserDefaults.standard.set(bt.ngay, forKey: khoaDaXemBanTinSangV2)
                UserDefaults.standard.set(bt.ngay, forKey: "dmx.banTinSang.daPopupNgay.v1")
                coBanTinSangMoiChuaXem = false
            } else {
                coBanTinSangMoiChuaXem = !daXemBanTinSang(ngay: bt.ngay)
            }
        } else {
            coBanTinSangMoiChuaXem = false
        }

        capNhatThanhThongBao1DongTongQuan()
    }

    func capNhatThanhThongBao1DongTongQuan() {
        guard coBaoCaoThuKyAIMoiChuaXem || coBanTinSangMoiChuaXem else {
            thanhThongBao1DongTongQuan.isHidden = true
            return
        }
        thanhThongBao1DongTongQuan.isHidden = false

        if coBaoCaoThuKyAIMoiChuaXem && coBanTinSangMoiChuaXem {
            thanhThongBao1DongTongQuan.backgroundColor = BangMauBCTD.tagNen
            thanhThongBao1DongTongQuan.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
            nutMoThongBao1DongTongQuan.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
            nutMoThongBao1DongTongQuan.setTitle("🔔 Mới: Báo cáo Thư ký Điều hành & Bản tin Sáng 7h30 — Xem ngay", for: .normal)
        } else if coBaoCaoThuKyAIMoiChuaXem {
            thanhThongBao1DongTongQuan.backgroundColor = BangMauBCTD.tagNen
            thanhThongBao1DongTongQuan.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
            nutMoThongBao1DongTongQuan.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
            nutMoThongBao1DongTongQuan.setTitle("🤖 Đã có Báo cáo Thư ký Điều hành mới — Chạm để xem ngay", for: .normal)
        } else {
            thanhThongBao1DongTongQuan.backgroundColor = BangMauBCTD.vangNhatNen
            thanhThongBao1DongTongQuan.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
            nutMoThongBao1DongTongQuan.setTitleColor(BangMauBCTD.camPhanTich, for: .normal)
            nutMoThongBao1DongTongQuan.setTitle("☀️ Đã có Bản tin Sáng 07:30 mới — Chạm để xem ngay", for: .normal)
        }
    }

    func luuCacheThuKyAI(ngayStr: String, fingerprint: String, noiDung: String, nguon: String, capNhatLuc: String, daPopup: Bool, daXem: Bool = true) {
        let obj: [String: String] = [
            "fingerprint": fingerprint,
            "noiDung": noiDung,
            "nguon": nguon,
            "capNhatLuc": capNhatLuc,
            "daPopup": daPopup ? "1" : "0",
            "daXem": daXem ? "1" : "0"
        ]
        UserDefaults.standard.set(obj, forKey: khoaCacheThuKyAI(ngayStr: ngayStr))
    }

    func dinhDangVanBanThuKyAI(_ raw: String) -> NSAttributedString {
        let sach = raw.replacingOccurrences(of: "**", with: "")
        let attr = NSMutableAttributedString()
        let pStyle = NSMutableParagraphStyle()
        pStyle.lineSpacing = 4
        pStyle.paragraphSpacing = 5

        let cacDong = sach.components(separatedBy: "\n")
        for (idx, dong) in cacDong.enumerated() {
            let trimmed = dong.trimmingCharacters(in: .whitespaces)
            let laTieuDe = trimmed.hasPrefix("📊") || trimmed.hasPrefix("🏆") || trimmed.hasPrefix("👥") || trimmed.hasPrefix("🎯") || trimmed.hasPrefix("🚀") || trimmed.hasPrefix("🤖") || trimmed.hasPrefix("☀️") || trimmed.hasPrefix("📱") || trimmed.hasPrefix("🌍") || trimmed.hasPrefix("🔥") || trimmed.hasPrefix("💡") || trimmed.hasPrefix("#")
            let hienDong = trimmed.replacingOccurrences(of: "^#+\\s*", with: "", options: .regularExpression)
            let font: UIFont = laTieuDe
                ? .systemFont(ofSize: 14.5, weight: .heavy)
                : .systemFont(ofSize: 13.8, weight: .regular)
            let color: UIColor = laTieuDe ? BangMauBCTD.xanhChuDaoDam : BangMauBCTD.chuChinh
            let text = idx < cacDong.count - 1 ? "\(hienDong)\n" : hienDong
            attr.append(NSAttributedString(string: text, attributes: [
                .font: font,
                .foregroundColor: color,
                .paragraphStyle: pStyle
            ]))
        }
        return attr
    }

    func capNhatGiaoDienTabTroLyAI(dl: DuLieuNgayDMX) {
        segCheDoTroLyAI.selectedSegmentIndex = dangXemBanTinSangAI ? 1 : 0

        if dangXemBanTinSangAI {
            lbTieuDeTroLyAI.text = "☀️ Bản tin Sáng 07:30 · Đối thủ & Thị trường"
            nutPhanTichLaiAI.setTitle("🔄 Cập nhật bản tin", for: .normal)
            nutCopyTroLyAI.setTitle("📋 Copy bản tin", for: .normal)
            if dangTaiBanTinSang {
                vongQuayTroLyAI.startAnimating()
                nutPhanTichLaiAI.isEnabled = false
                lbTrangThaiTroLyAI.text = "⏳ Đang tổng hợp tin Đối thủ (FPT Shop, ĐM Chợ Lớn, CellphoneS, MediaMart...), Công nghệ & Hot Trend..."
                if banTinSangHienTai == nil {
                    tvNoiDungTroLyAI.text = "Đang tải Bản tin Sáng 07:30 từ máy chủ..."
                    tvNoiDungTroLyAI.textColor = BangMauBCTD.chuMo
                }
                return
            }
            vongQuayTroLyAI.stopAnimating()
            nutPhanTichLaiAI.isEnabled = true
            if let bt = banTinSangHienTai, !bt.noiDung.isEmpty {
                let soTinTxt = (bt.soTin ?? 0) > 0 ? " · \(bt.soTin ?? 0) nguồn thực" : ""
                let nhanNgay = banTinSangLaHomNay ? "Hôm nay" : "Bản mới nhất"
                lbTrangThaiTroLyAI.text = "✅ \(bt.tieuDe)\(soTinTxt) · \(nhanNgay)"
                tvNoiDungTroLyAI.attributedText = dinhDangVanBanThuKyAI(bt.noiDung)
            } else {
                lbTrangThaiTroLyAI.text = "Tự động tổng hợp lúc 07:30 mỗi sáng: Đối thủ (FPT Shop, ĐM Chợ Lớn, CellphoneS, MediaMart...), Công nghệ ĐMX, Thời sự & Hot Trend."
                tvNoiDungTroLyAI.text = "Chưa có Bản tin Sáng hôm nay. Bấm \"Cập nhật bản tin\" để tổng hợp ngay."
                tvNoiDungTroLyAI.textColor = BangMauBCTD.chuMo
            }
            return
        }

        lbTieuDeTroLyAI.text = "🤖 Trợ lý AI · Báo cáo Thư ký Điều hành"
        nutPhanTichLaiAI.setTitle("🔄 Phân tích lại", for: .normal)
        nutCopyTroLyAI.setTitle("📋 Copy báo cáo", for: .normal)
        let ngayStr = dl.khoaNgay.isEmpty ? TienIchNgay.khoa.string(from: ngayHienTai) : dl.khoaNgay
        if dangChayThuKyAI {
            vongQuayTroLyAI.startAnimating()
            nutPhanTichLaiAI.isEnabled = false
            lbTrangThaiTroLyAI.text = "⏳ Thư ký AI đang tổng hợp Doanh thu, Thi đua & Nhân sự..."
            return
        }
        vongQuayTroLyAI.stopAnimating()
        nutPhanTichLaiAI.isEnabled = true

        if let cache = docCacheThuKyAI(ngayStr: ngayStr),
           let noiDung = cache["noiDung"], !noiDung.isEmpty {
            let luc = cache["capNhatLuc"] ?? ""
            let nguon = cache["nguon"] ?? "Trợ lý AI"
            lbTrangThaiTroLyAI.text = "✅ Cập nhật lúc \(luc.isEmpty ? "mới nhất" : luc) · \(nguon)"
            tvNoiDungTroLyAI.attributedText = dinhDangVanBanThuKyAI(noiDung)
        } else if duLieuCoSoDePhanTichAI(dl) {
            lbTrangThaiTroLyAI.text = "✨ Đã có số liệu siêu thị — bấm \"Phân tích lại\" hoặc chờ vài giây để Thư ký AI hoàn tất báo cáo."
            tvNoiDungTroLyAI.text = "Đang chuẩn bị tổng hợp báo cáo chi tiết cho ngày \(TienIchNgay.hienThiNgay.string(from: ngayHienTai))..."
            tvNoiDungTroLyAI.textColor = BangMauBCTD.chuMo
        } else {
            lbTrangThaiTroLyAI.text = "Chưa có số liệu siêu thị cho ngày \(TienIchNgay.hienThiNgay.string(from: ngayHienTai))."
            tvNoiDungTroLyAI.text = "Khi bạn quét ảnh hoặc đồng bộ dữ liệu siêu thị, Trợ lý AI sẽ tự động phân tích điểm mạnh, điểm yếu, đánh giá nhân viên và lập kế hoạch hành động rồi thông báo ngay cho bạn."
            tvNoiDungTroLyAI.textColor = BangMauBCTD.chuMo
        }
    }

    func lenLichThongBaoBanTinSang7h30() {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            let id = "dmx.banTinSang.hangNgay.0730"
            let content = UNMutableNotificationContent()
            content.title = "☀️ Bản tin Sáng 07:30 đã sẵn sàng"
            content.body = "Xem ngay điểm tin Công nghệ - Gia dụng ĐMX, Thời sự Thế giới - Xã hội hôm qua & Top Hot Search Việt Nam!"
            content.sound = .default

            var dateComps = DateComponents()
            dateComps.timeZone = TimeZone(identifier: "Asia/Ho_Chi_Minh")
            dateComps.hour = 7
            dateComps.minute = 30
            let trigger = UNCalendarNotificationTrigger(dateMatching: dateComps, repeats: true)
            let req = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
            center.removePendingNotificationRequests(withIdentifiers: [id])
            center.add(req, withCompletionHandler: nil)
        }
    }

    func kiemTraBanTinSangMoi(hienPopupNeuMoi: Bool = false, tuTaoNeuThieu: Bool = false) {
        guard DichVuDongBo.dungChung.daDangNhap else { return }
        if dangTaiBanTinSang && !tuTaoNeuThieu { return }
        dangTaiBanTinSang = true
        if dangXemBanTinSangAI {
            capNhatGiaoDienTabTroLyAI(dl: KhoDuLieu.dungChung.duLieu(cho: ngayHienTai))
        }
        DichVuDongBo.dungChung.taiBanTinSang(tuTaoNeuThieu: tuTaoNeuThieu) { [weak self] kq in
            guard let self else { return }
            switch kq {
            case .success(let (bt, laHomNay, activeJob)):
                if let bt, !bt.noiDung.isEmpty {
                    self.banTinSangHienTai = bt
                    self.banTinSangLaHomNay = laHomNay
                    let dangXemSan = (self.mucMenuChinh == .tongQuan && self.tabTongQuanDangChon == .troLyAI && self.dangXemBanTinSangAI)
                    if dangXemSan {
                        self.danhDauDaXemBanTinSangHienTai()
                    } else if !self.daXemBanTinSang(ngay: bt.ngay) {
                        self.coBanTinSangMoiChuaXem = true
                        self.capNhatThanhThongBao1DongTongQuan()
                    }
                }
                if let activeJob, activeJob.status == "pending" || activeJob.status == "processing" {
                    self.idJobBanTinSangDangCho = activeJob.id
                    self.dangTaiBanTinSang = true
                    self.batDauThamDoBaoCaoAIVPS()
                } else {
                    self.idJobBanTinSangDangCho = nil
                    self.dangTaiBanTinSang = false
                }
            case .failure:
                self.dangTaiBanTinSang = false
            }
            if self.dangXemBanTinSangAI {
                self.capNhatGiaoDienTabTroLyAI(dl: KhoDuLieu.dungChung.duLieu(cho: self.ngayHienTai))
            }
        }
    }

    func taiLaiBanTinSangThuCong() {
        guard DichVuDongBo.dungChung.daDangNhap else { return }
        dangTaiBanTinSang = true
        capNhatGiaoDienTabTroLyAI(dl: KhoDuLieu.dungChung.duLieu(cho: ngayHienTai))
        lbTrangThaiTroLyAI.text = "🖥️ Đang gửi yêu cầu sang VPS tổng hợp Bản tin Sáng..."
        DichVuDongBo.dungChung.guiYeuCauBaoCaoAILenVPS(loai: "morning_briefing", force: true) { [weak self] kq in
            guard let self else { return }
            switch kq {
            case .success(let (job, queued, _)):
                if queued, let jobId = job?.id, !jobId.isEmpty {
                    self.idJobBanTinSangDangCho = jobId
                    self.lbTrangThaiTroLyAI.text = "🖥️ VPS đang tổng hợp Bản tin Sáng — bạn cứ dùng bình thường, khi xong sẽ thông báo ngay!"
                    self.batDauThamDoBaoCaoAIVPS()
                } else if let job, let noiDung = job.noiDung, !noiDung.isEmpty {
                    self.dangTaiBanTinSang = false
                    self.banTinSangHienTai = BanTinSangDMX(
                        ngay: job.ngay,
                        tieuDe: job.tieuDe ?? "☀️ Bản tin Sáng 07:30",
                        noiDung: noiDung,
                        tomTat: job.tomTat,
                        nguon: job.nguon,
                        soTin: job.soTin,
                        taoLuc: job.ngayTao,
                        ngayCapNhat: job.ngayCapNhat
                    )
                    self.banTinSangLaHomNay = true
                    self.danhDauDaXemBanTinSangHienTai()
                    self.capNhatGiaoDienTabTroLyAI(dl: KhoDuLieu.dungChung.duLieu(cho: self.ngayHienTai))
                } else {
                    self.dangTaiBanTinSang = false
                    self.capNhatGiaoDienTabTroLyAI(dl: KhoDuLieu.dungChung.duLieu(cho: self.ngayHienTai))
                }
            case .failure(let loi):
                self.dangTaiBanTinSang = false
                self.vongQuayTroLyAI.stopAnimating()
                self.nutPhanTichLaiAI.isEnabled = true
                self.lbTrangThaiTroLyAI.text = "⚠️ Không gửi được yêu cầu lên VPS: \(loi.localizedDescription)"
            }
        }
    }

    func guiThongBaoCucBoBaoCaoAI(id: String, tieuDe: String, noiDung: String) {
        guard UIApplication.shared.applicationState != .active else { return }
        let content = UNMutableNotificationContent()
        content.title = tieuDe
        content.body = noiDung
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.4, repeats: false)
        let req = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(req, withCompletionHandler: nil)
    }

    func dungThamDoBaoCaoAIVPS() {
        boDemChoBaoCaoAIVPS?.invalidate()
        boDemChoBaoCaoAIVPS = nil
        soLanThamDoBaoCaoAIVPS = 0
    }

    func batDauThamDoBaoCaoAIVPS() {
        dungThamDoBaoCaoAIVPS()
        soLanThamDoBaoCaoAIVPS = 0
        boDemChoBaoCaoAIVPS = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.soLanThamDoBaoCaoAIVPS += 1
            if self.soLanThamDoBaoCaoAIVPS > 35 {
                // Tối đa ~105 giây thăm dò trực tiếp — tuyệt đối KHÔNG bao giờ quay vòng vòng mãi!
                self.dungThamDoBaoCaoAIVPS()
                self.idJobThuKyAIDangCho = nil
                self.idJobBanTinSangDangCho = nil
                self.dangChayThuKyAI = false
                self.dangTaiBanTinSang = false
                let dl = KhoDuLieu.dungChung.duLieu(cho: self.ngayHienTai)
                self.capNhatGiaoDienTabTroLyAI(dl: dl)
                self.lbTrangThaiTroLyAI.text = "🖥️ VPS vẫn đang chạy ngầm — bạn cứ thao tác bình thường, khi xong sẽ có thông báo."
                return
            }

            if self.dangChayThuKyAI {
                if let jobId = self.idJobThuKyAIDangCho, !jobId.isEmpty {
                    DichVuDongBo.dungChung.kiemTraTrangThaiBaoCaoAIVPS(jobId: jobId) { [weak self] job in
                        guard let self, let job else { return }
                        if job.status == "done", let noiDung = job.noiDung, !noiDung.isEmpty {
                            self.apDungKetQuaThuKyAITuVPS(job, noiDung: noiDung)
                        } else if job.status == "error" {
                            self.idJobThuKyAIDangCho = nil
                            self.dangChayThuKyAI = false
                            if !self.dangTaiBanTinSang { self.dungThamDoBaoCaoAIVPS() }
                            DichVuDongBo.dungChung.xacNhanDaXemBaoCaoAIVPS(jobId: job.id)
                            self.vongQuayTroLyAI.stopAnimating()
                            self.nutPhanTichLaiAI.isEnabled = true
                            self.lbTrangThaiTroLyAI.text = "⚠️ VPS phân tích lỗi: \(job.loi ?? "Vui lòng thử lại")"
                        }
                    }
                } else {
                    self.kiemTraKetQuaBaoCaoAIVPSChuaXem(tuThamDo: true)
                }
            }

            if self.dangTaiBanTinSang {
                if let jobId = self.idJobBanTinSangDangCho, !jobId.isEmpty {
                    DichVuDongBo.dungChung.kiemTraTrangThaiBaoCaoAIVPS(jobId: jobId) { [weak self] job in
                        guard let self, let job else { return }
                        if job.status == "done", let noiDung = job.noiDung, !noiDung.isEmpty {
                            let bt = BanTinSangDMX(
                                ngay: job.ngay,
                                tieuDe: job.tieuDe ?? "☀️ Bản tin Sáng 07:30",
                                noiDung: noiDung,
                                tomTat: job.tomTat,
                                nguon: job.nguon,
                                soTin: job.soTin,
                                taoLuc: job.ngayTao,
                                ngayCapNhat: job.ngayCapNhat
                            )
                            self.idJobBanTinSangDangCho = nil
                            self.banTinSangHienTai = bt
                            self.banTinSangLaHomNay = true
                            self.dangTaiBanTinSang = false
                            if !self.dangChayThuKyAI { self.dungThamDoBaoCaoAIVPS() }
                            let dangXemSan = (self.mucMenuChinh == .tongQuan && self.tabTongQuanDangChon == .troLyAI && self.dangXemBanTinSangAI)
                            if dangXemSan {
                                self.danhDauDaXemBanTinSangHienTai()
                            } else {
                                self.coBanTinSangMoiChuaXem = true
                                self.capNhatThanhThongBao1DongTongQuan()
                                self.guiThongBaoCucBoBaoCaoAI(
                                    id: "dmx.banTinSang.xong.\(bt.ngay)",
                                    tieuDe: bt.tieuDe.isEmpty ? "☀️ Bản tin Sáng 07:30 mới" : bt.tieuDe,
                                    noiDung: bt.tomTat ?? "VPS vừa tổng hợp xong Bản tin Sáng. Chạm để xem!"
                                )
                            }
                            self.capNhatGiaoDienTabTroLyAI(dl: KhoDuLieu.dungChung.duLieu(cho: self.ngayHienTai))
                        } else if job.status == "error" {
                            self.idJobBanTinSangDangCho = nil
                            self.dangTaiBanTinSang = false
                            if !self.dangChayThuKyAI { self.dungThamDoBaoCaoAIVPS() }
                            self.vongQuayTroLyAI.stopAnimating()
                            self.nutPhanTichLaiAI.isEnabled = true
                            self.lbTrangThaiTroLyAI.text = "⚠️ VPS tổng hợp Bản tin Sáng lỗi: \(job.loi ?? "Vui lòng thử lại")"
                        }
                    }
                } else {
                    DichVuDongBo.dungChung.taiBanTinSang(tuTaoNeuThieu: false) { [weak self] kq in
                        guard let self else { return }
                        if case .success(let (bt, laHomNay, activeJob)) = kq {
                            let conChay = (activeJob?.status == "pending" || activeJob?.status == "processing")
                            if let bt, !bt.noiDung.isEmpty, !conChay {
                                self.banTinSangHienTai = bt
                                self.banTinSangLaHomNay = laHomNay
                                self.dangTaiBanTinSang = false
                                if !self.dangChayThuKyAI { self.dungThamDoBaoCaoAIVPS() }
                                self.capNhatGiaoDienTabTroLyAI(dl: KhoDuLieu.dungChung.duLieu(cho: self.ngayHienTai))
                            }
                        }
                    }
                }
            }
        }
    }

    func apDungKetQuaThuKyAITuVPS(_ job: BaoCaoAIVPSDMX, noiDung: String) {
        let dlHienTai = KhoDuLieu.dungChung.duLieu(cho: ngayHienTai)
        let ngayStr = job.ngay.isEmpty ? TienIchNgay.khoa.string(from: ngayHienTai) : job.ngay
        let fpHienTai = taoDauVanTayDuLieuThuKyAI(dl: dlHienTai)
        idJobThuKyAIDangCho = nil
        dangChayThuKyAI = false
        if !dangTaiBanTinSang { dungThamDoBaoCaoAIVPS() }

        let dfGio = DateFormatter()
        dfGio.locale = Locale(identifier: "vi_VN")
        dfGio.dateFormat = "HH:mm dd/MM"
        let luc = dfGio.string(from: Date())
        let nguon = (job.nguon?.isEmpty == false) ? job.nguon! : "VPS AI"
        let dangXemTabAI = (mucMenuChinh == .xuatFileBaoCao) || (mucMenuChinh == .tongQuan && tabTongQuanDangChon == .troLyAI && !dangXemBanTinSangAI)

        luuCacheThuKyAI(
            ngayStr: ngayStr,
            fingerprint: fpHienTai,
            noiDung: noiDung,
            nguon: nguon,
            capNhatLuc: luc,
            daPopup: true,
            daXem: dangXemTabAI
        )
        DichVuDongBo.dungChung.xacNhanDaXemBaoCaoAIVPS(jobId: job.id)
        coBaoCaoThuKyAIMoiChuaXem = !dangXemTabAI
        capNhatThanhThongBao1DongTongQuan()
        capNhatGiaoDienTabTroLyAI(dl: dlHienTai)
        capNhatGiaoDienTabTongKet()
        if !dangXemTabAI {
            let tenST = (job.tenSieuThi?.isEmpty == false) ? job.tenSieuThi! : (DichVuDongBo.dungChung.sieuThiDangChon?.tenSieuThi ?? "Siêu thị")
            guiThongBaoCucBoBaoCaoAI(
                id: "dmx.baoCaoAI.\(job.id)",
                tieuDe: "📊 Báo cáo Tổng kết mới đã sẵn sàng",
                noiDung: "VPS vừa viết xong báo cáo tổng kết kinh doanh cho \(tenST). Mở mục Tổng kết để xem!"
            )
        }
    }

    func kiemTraKetQuaBaoCaoAIVPSChuaXem(tuThamDo: Bool = false) {
        guard DichVuDongBo.dungChung.daDangNhap else { return }
        DichVuDongBo.dungChung.kiemTraBaoCaoAIVPSChuaXem { [weak self] job, pendingCount in
            guard let self else { return }
            if let job {
                if job.status == "done", let noiDung = job.noiDung, !noiDung.isEmpty {
                    self.apDungKetQuaThuKyAITuVPS(job, noiDung: noiDung)
                    return
                }
                if job.status == "error" {
                    self.idJobThuKyAIDangCho = nil
                    self.dangChayThuKyAI = false
                    if !self.dangTaiBanTinSang { self.dungThamDoBaoCaoAIVPS() }
                    DichVuDongBo.dungChung.xacNhanDaXemBaoCaoAIVPS(jobId: job.id)
                    self.vongQuayTroLyAI.stopAnimating()
                    self.nutPhanTichLaiAI.isEnabled = true
                    self.lbTrangThaiTroLyAI.text = "⚠️ VPS phân tích lỗi: \(job.loi ?? "Vui lòng thử lại")"
                    return
                }
            }
            if pendingCount > 0 && !tuThamDo {
                self.dangChayThuKyAI = true
                self.batDauThamDoBaoCaoAIVPS()
                self.capNhatGiaoDienTabTroLyAI(dl: KhoDuLieu.dungChung.duLieu(cho: self.ngayHienTai))
            }
        }
    }

    func taoGoiTomTatGuiVpsThuKyAI(dl: DuLieuNgayDMX, ngay: Date) -> [String: Any] {
        let kho = KhoDuLieu.dungChung
        let caiDat = kho.caiDat
        let dtLK = dl.doanhThu.apDungPhanTramTarget(caiDat.phanTramTarget(cho: .luyKe), cheDo: .luyKe)
        let dtRT = dl.doanhThuRealtime.apDungPhanTramTarget(caiDat.phanTramTarget(cho: .realtime), cheDo: .realtime)
        let s = kho.taoSoLieuBanTin(cho: ngay, khung: KhungBanTin.theoGio())
        let ngayCon = max(1, s.soNgayConLai)

        var dsLK = dl.danhSachThiDua
        let tapTheoDoi = Set(caiDat.khoaMonTheoDoi(cho: .luyKe))
        if !tapTheoDoi.isEmpty {
            dsLK = dsLK.filter { dong in
                let k = KhoDuLieu.chuanHoaKhoaLienMachThiDua(dong.tenNganhHangGoc.isEmpty ? dong.tenNganhHang : dong.tenNganhHangGoc)
                return tapTheoDoi.contains(k)
            }
        }
        let dsCoTarget = dsLK.filter { $0.target > 0.0001 }
        let monManh = dsCoTarget.filter { $0.phanTramDuBao >= 100 }.sorted { $0.phanTramDuBao > $1.phanTramDuBao }
        let monSat = dsCoTarget.filter { $0.phanTramDuBao >= 85 && $0.phanTramDuBao < 100 }.sorted { $0.phanTramDuBao > $1.phanTramDuBao }
        let monYeu = dsCoTarget.filter { $0.phanTramDuBao < 85 }.sorted { $0.phanTramDuBao < $1.phanTramDuBao }
        let monSao = dsCoTarget.filter { dong in
            let k = KhoDuLieu.chuanHoaKhoaLienMachThiDua(dong.tenNganhHangGoc.isEmpty ? dong.tenNganhHang : dong.tenNganhHangGoc)
            return caiDat.coDanhDauSao(khoa: k)
        }

        let dsNV = kho.tongHopNhanVien(den: ngay, sapXep: .doanhThuQD, cheDo: .luyKe)
        let (soTop, soBot) = KhoDuLieu.soLuongTopBottom(tongNV: dsNV.count)
        let tgNV = kho.targetDoanhThuMoiNhanVien(cho: ngay, cheDo: .luyKe, soNhanVien: dsNV.isEmpty ? nil : dsNV.count).targetMoiNV
        let bcSK = kho.tinhBaoCaoSucKhoeNhanVien(den: ngay, cheDo: .luyKe)
        let topNV = Array(dsNV.prefix(max(1, soTop)))
        let botNV = dsNV.count > soTop ? Array(dsNV.suffix(min(soBot, dsNV.count - soTop))) : []

        return [
            "dtQD": dtLK.doanhThuQuyDoi,
            "targetQD": dtLK.targetQuyDoi,
            "duKienQD": dtLK.duKienQuyDoi,
            "ptDuKien": dtLK.phanTramHTQDDuKienHienThi,
            "dtThuc": dtLK.doanhThuThuc,
            "phanTramQuyDoi": dtLK.phanTramQuyDoi,
            "phanTramTraGop": dtLK.phanTramTraGop,
            "soBill": dtLK.soBill,
            "luotKhach": dtLK.luotKhach,
            "phanTramPVTC": dtLK.phanTramPVTC,
            "tangGiamCungKy": dtLK.tangGiamCungKy,
            "tb3Thang": dtLK.tb3Thang,
            "dtRT": dtRT.doanhThuQuyDoi,
            "targetRT": dtRT.targetQuyDoi,
            "ptRT": dtRT.phanTramHTQuyDoiHienThi(cheDo: .realtime),
            "soMonDat": monManh.count,
            "tongMon": dsCoTarget.count,
            "soNgayConLai": ngayCon,
            "monManh": monManh.prefix(6).map { "\(KhoDuLieu.apDungLocTuCaiDat($0.tenNganhHang)): \($0.thucHien.chuoiSoGonVN)/\($0.target.chuoiSoGonVN) (\($0.phanTramDuBao.chuoiPhanTram))" },
            "monSatDich": monSat.prefix(6).map { "\(KhoDuLieu.apDungLocTuCaiDat($0.tenNganhHang)): \($0.thucHien.chuoiSoGonVN)/\($0.target.chuoiSoGonVN) (\($0.phanTramDuBao.chuoiPhanTram), thiếu \(max(0, $0.target - $0.thucHien).chuoiSoGonVN))" },
            "monYeu": monYeu.prefix(8).map { "\(KhoDuLieu.apDungLocTuCaiDat($0.tenNganhHang)): \($0.thucHien.chuoiSoGonVN)/\($0.target.chuoiSoGonVN) (\($0.phanTramDuBao.chuoiPhanTram), cần \((max(0, $0.target - $0.thucHien) / Double(ngayCon)).chuoiSoGonVN)/ngày)" },
            "monSao": monSao.prefix(6).map { "\(KhoDuLieu.apDungLocTuCaiDat($0.tenNganhHang)) (\($0.phanTramDuBao.chuoiPhanTram))" },
            "tongNV": dsNV.count,
            "nvTop": topNV.enumerated().map { idx, nv in
                let pt = tgNV > 0.0001 ? String(format: "%.1f%%", (nv.doanhThuQD / tgNV) * 100.0) : "--"
                return "#\(idx + 1) \(nv.nhanVien.hoTen) (\(nv.nhanVien.maNV)): \(nv.doanhThuQD.chuoiSoGonVN) tr (\(pt))"
            },
            "nvBottom": botNV.enumerated().map { idx, nv in
                let hang = dsNV.count - botNV.count + idx + 1
                let pt = tgNV > 0.0001 ? String(format: "%.1f%%", (nv.doanhThuQD / tgNV) * 100.0) : "--"
                return "#\(hang) \(nv.nhanVien.hoTen) (\(nv.nhanVien.maNV)): \(nv.doanhThuQD.chuoiSoGonVN) tr (\(pt))"
            },
            "nvCanKem": bcSK.top5CanhBaoYeu.prefix(5).map { "\($0.nhanVien.hoTen) (\($0.chuoiCanhBaoYeu), SK \(String(format: "%.0f%%", $0.diemSucKhoe)))" }
        ]
    }

    func hienPopupBanTinSangMoi(_ bt: BanTinSangDMX) {
        // Đã bỏ popup theo yêu cầu: chỉ hiển thị 1 dòng thông báo gọn trong mục Tổng quan
        if !daXemBanTinSang(ngay: bt.ngay) {
            coBanTinSangMoiChuaXem = true
            capNhatThanhThongBao1DongTongQuan()
        }
    }

    func lenLichTuDongPhanTichThuKyAI(dl: DuLieuNgayDMX) {
        guard duLieuCoSoDePhanTichAI(dl) else { return }
        let ngayStr = dl.khoaNgay.isEmpty ? TienIchNgay.khoa.string(from: ngayHienTai) : dl.khoaNgay
        let fp = taoDauVanTayDuLieuThuKyAI(dl: dl)
        if let cache = docCacheThuKyAI(ngayStr: ngayStr), cache["fingerprint"] == fp, !(cache["noiDung"] ?? "").isEmpty {
            return
        }
        if dangChayThuKyAI && dauVanTayDangChayAI == fp {
            return
        }
        congViecThuKyAI?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let sid = BoNhoSieuThiDMX.idDangChon
            // Trước tiên kiểm tra xem VPS đã có sẵn báo cáo mới nhất cho ngày này chưa
            DichVuDongBo.dungChung.layBaoCaoAIMoiNhatTuVPS(sieuThiId: sid, ngay: ngayStr) { [weak self] done, active in
                guard let self else { return }
                if let done, let noiDung = done.noiDung, !noiDung.isEmpty {
                    let dfGio = DateFormatter()
                    dfGio.locale = Locale(identifier: "vi_VN")
                    dfGio.dateFormat = "HH:mm dd/MM"
                    let cacheCu = self.docCacheThuKyAI(ngayStr: ngayStr)
                    let daXemTruoc = (cacheCu?["fingerprint"] == fp && cacheCu?["daXem"] != "0")
                    let dangXemTabAI = (self.mucMenuChinh == .tongQuan && self.tabTongQuanDangChon == .troLyAI && !self.dangXemBanTinSangAI)
                    let daXem = daXemTruoc || dangXemTabAI
                    self.luuCacheThuKyAI(
                        ngayStr: ngayStr,
                        fingerprint: fp,
                        noiDung: noiDung,
                        nguon: done.nguon ?? "VPS AI",
                        capNhatLuc: dfGio.string(from: Date()),
                        daPopup: true,
                        daXem: daXem
                    )
                    self.coBaoCaoThuKyAIMoiChuaXem = !daXem
                    self.capNhatThanhThongBao1DongTongQuan()
                    self.idJobThuKyAIDangCho = nil
                    self.dangChayThuKyAI = false
                    self.capNhatGiaoDienTabTroLyAI(dl: KhoDuLieu.dungChung.duLieu(cho: self.ngayHienTai))
                    if active == nil {
                        return
                    }
                }
                if let active {
                    self.idJobThuKyAIDangCho = active.id
                    self.dangChayThuKyAI = true
                    self.dauVanTayDangChayAI = fp
                    self.batDauThamDoBaoCaoAIVPS()
                    self.capNhatGiaoDienTabTroLyAI(dl: KhoDuLieu.dungChung.duLieu(cho: self.ngayHienTai))
                    return
                }
                let dlMoi = KhoDuLieu.dungChung.duLieu(cho: self.ngayHienTai)
                self.chayPhanTichThuKyAI(dl: dlMoi, epChayLai: false)
            }
        }
        congViecThuKyAI = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8, execute: work)
    }

    func chayPhanTichThuKyAI(dl: DuLieuNgayDMX, epChayLai: Bool) {
        guard duLieuCoSoDePhanTichAI(dl) else {
            if epChayLai {
                let tb = UIAlertController(title: "Chưa có dữ liệu", message: "Vui lòng quét ảnh hoặc đồng bộ số liệu siêu thị trước khi tạo báo cáo Trợ lý AI.", preferredStyle: .alert)
                tb.addAction(UIAlertAction(title: "Đóng", style: .default))
                present(tb, animated: true)
            }
            return
        }
        let ngayMucTieu = ngayHienTai
        let ngayStr = dl.khoaNgay.isEmpty ? TienIchNgay.khoa.string(from: ngayMucTieu) : dl.khoaNgay
        let fp = taoDauVanTayDuLieuThuKyAI(dl: dl)
        if !epChayLai, let cache = docCacheThuKyAI(ngayStr: ngayStr), cache["fingerprint"] == fp, !(cache["noiDung"] ?? "").isEmpty {
            return
        }
        if dangChayThuKyAI && !epChayLai { return }

        let sid = BoNhoSieuThiDMX.idDangChon
        let tenST = KhoDuLieu.dungChung.tenDonViHienThi(cho: dl)

        dangChayThuKyAI = true
        dauVanTayDangChayAI = fp
        capNhatGiaoDienTabTroLyAI(dl: dl)
        capNhatGiaoDienTabTongKet()
        lbTrangThaiTroLyAI.text = "🖥️ Đang gửi yêu cầu phân tích lên máy chủ VPS..."
        lbTrangThaiBaoCaoTongKet.text = "🖥️ Đang gửi yêu cầu lên máy chủ VPS viết báo cáo tổng kết..."

        let summaryDict = taoGoiTomTatGuiVpsThuKyAI(dl: dl, ngay: ngayMucTieu)
        DichVuDongBo.dungChung.guiYeuCauBaoCaoAILenVPS(
            loai: "secretary",
            sieuThiId: sid,
            tenSieuThi: tenST,
            ngay: ngayStr,
            fingerprint: fp,
            summary: summaryDict,
            force: epChayLai
        ) { [weak self] kq in
            guard let self else { return }
            switch kq {
            case .success(let (job, queued, _)):
                if queued, let jobId = job?.id, !jobId.isEmpty {
                    self.idJobThuKyAIDangCho = jobId
                    self.lbTrangThaiTroLyAI.text = "🖥️ VPS đang phân tích báo cáo — bạn cứ dùng bình thường, khi xong app sẽ báo ngay!"
                    self.lbTrangThaiBaoCaoTongKet.text = "🖥️ VPS đang viết báo cáo tổng kết từ đầu tháng đến hiện tại — khi xong sẽ hiện số 1 bên cạnh mục Tổng kết!"
                    self.batDauThamDoBaoCaoAIVPS()
                } else if let job, let noiDung = job.noiDung, !noiDung.isEmpty {
                    self.dangChayThuKyAI = false
                    let dfGio = DateFormatter()
                    dfGio.locale = Locale(identifier: "vi_VN")
                    dfGio.dateFormat = "HH:mm dd/MM"
                    let luc = dfGio.string(from: Date())
                    let nguon = (job.nguon?.isEmpty == false) ? job.nguon! : "VPS AI"
                    let dangXemTabAI = epChayLai || (self.mucMenuChinh == .xuatFileBaoCao) || (self.mucMenuChinh == .tongQuan && self.tabTongQuanDangChon == .troLyAI && !self.dangXemBanTinSangAI)
                    self.luuCacheThuKyAI(
                        ngayStr: ngayStr,
                        fingerprint: fp,
                        noiDung: noiDung,
                        nguon: nguon,
                        capNhatLuc: luc,
                        daPopup: true,
                        daXem: dangXemTabAI
                    )
                    self.coBaoCaoThuKyAIMoiChuaXem = !dangXemTabAI
                    self.capNhatThanhThongBao1DongTongQuan()
                    self.capNhatGiaoDienTabTroLyAI(dl: KhoDuLieu.dungChung.duLieu(cho: self.ngayHienTai))
                    self.capNhatGiaoDienTabTongKet()
                } else {
                    self.dangChayThuKyAI = false
                    self.capNhatGiaoDienTabTroLyAI(dl: KhoDuLieu.dungChung.duLieu(cho: self.ngayHienTai))
                    self.capNhatGiaoDienTabTongKet()
                }
            case .failure(let loi):
                self.dangChayThuKyAI = false
                self.vongQuayTroLyAI.stopAnimating()
                self.nutPhanTichLaiAI.isEnabled = true
                self.lbTrangThaiTroLyAI.text = "⚠️ Không gửi được lên VPS: \(loi.localizedDescription)"
                self.capNhatGiaoDienTabTongKet()
                self.lbTrangThaiBaoCaoTongKet.text = "⚠️ Không gửi được lên VPS: \(loi.localizedDescription)"
            }
        }
    }

    func hienPopupBaoCaoThuKyAIMoi(ngayStrHienThi: String, nguon: String) {
        // Đã bỏ popup theo yêu cầu: chỉ hiển thị 1 dòng thông báo gọn trong mục Tổng quan
        coBaoCaoThuKyAIMoiChuaXem = true
        capNhatThanhThongBao1DongTongQuan()
    }

    @objc func saoChepTongQuan() {
        if tabTongQuanDangChon == .troLyAI {
            let textAI = tvNoiDungTroLyAI.text ?? ""
            UIPasteboard.general.string = textAI
        } else if tabTongQuanDangChon == .tienDoNoiBat {
            let kho = KhoDuLieu.dungChung
            let caiDat = kho.caiDat
            let cheDo = cheDoTienDoTongQuan
            let laRT = (cheDo == .realtime)
            let dl = kho.duLieu(cho: ngayHienTai)
            var dsGoc = laRT ? dl.danhSachThiDuaRealtime : dl.danhSachThiDua
            let tapTheoDoi = Set(caiDat.khoaMonTheoDoi(cho: cheDo))
            if !tapTheoDoi.isEmpty {
                dsGoc = dsGoc.filter { dong in
                    let k = KhoDuLieu.chuanHoaKhoaLienMachThiDua(dong.tenNganhHangGoc.isEmpty ? dong.tenNganhHang : dong.tenNganhHangGoc)
                    return tapTheoDoi.contains(k)
                }
            }
            let dsSapXep = dsGoc.sorted { a, b in
                let kA = KhoDuLieu.chuanHoaKhoaLienMachThiDua(a.tenNganhHangGoc.isEmpty ? a.tenNganhHang : a.tenNganhHangGoc)
                let kB = KhoDuLieu.chuanHoaKhoaLienMachThiDua(b.tenNganhHangGoc.isEmpty ? b.tenNganhHang : b.tenNganhHangGoc)
                let saoA = caiDat.coDanhDauSao(khoa: kA)
                let saoB = caiDat.coDanhDauSao(khoa: kB)
                if saoA != saoB { return saoA }
                return (laRT ? a.phanTramHT : a.phanTramDuBao) > (laRT ? b.phanTramHT : b.phanTramDuBao)
            }
            let dsNV = kho.tongHopNhanVien(den: ngayHienTai, sapXep: .doanhThuQD, cheDo: cheDo)
            let (soTop, soBottom) = KhoDuLieu.soLuongTopBottom(tongNV: dsNV.count)
            let tgMoiNV = kho.targetDoanhThuMoiNhanVien(cho: ngayHienTai, cheDo: cheDo, soNhanVien: dsNV.isEmpty ? nil : dsNV.count).targetMoiNV
            var lines: [String] = [
                "📊 TỔNG QUAN TIẾN ĐỘ (\(cheDo.tieuDe.uppercased()))",
                "",
                "📌 \(lbTieuDeNganhHangTQ.text ?? "NGÀNH HÀNG TRỌNG TÂM"):"
            ]
            for dong in dsSapXep.prefix(8) {
                let pt = laRT ? dong.phanTramHT : dong.phanTramDuBao
                let k = KhoDuLieu.chuanHoaKhoaLienMachThiDua(dong.tenNganhHangGoc.isEmpty ? dong.tenNganhHang : dong.tenNganhHangGoc)
                let sao = caiDat.coDanhDauSao(khoa: k) ? "⭐ " : ""
                lines.append("• \(sao)\(KhoDuLieu.apDungLocTuCaiDat(dong.tenNganhHang)): \(dong.thucHien.chuoiSoGonVN)/\(dong.target.chuoiSoGonVN) (\(dinhDangPhanTramGonVN(pt, soLeToiDa: 1)))")
            }
            lines.append("")
            lines.append("🏆 NHÂN VIÊN TOP ĐẦU & CUỐI BẢNG:")
            for idx in 0..<min(soTop, dsNV.count) {
                let nv = dsNV[idx]
                let ptStr = tgMoiNV > 0.0001 ? " (\(dinhDangPhanTramGonVN((nv.doanhThuQD / tgMoiNV) * 100.0, soLeToiDa: 2)))" : ""
                lines.append("\(KhoDuLieu.huyChuongHang(idx + 1, gioiHanTop: soTop)) \(nv.nhanVien.hoTen): \(nv.doanhThuQD.chuoiSoGonVN) tr\(ptStr)")
            }
            if soBottom > 0 && dsNV.count > soTop {
                let batDauCuoi = max(soTop, dsNV.count - soBottom)
                lines.append("··· Nhóm cuối cần thúc đẩy ···")
                for idx in batDauCuoi..<dsNV.count {
                    let nv = dsNV[idx]
                    let ptStr = tgMoiNV > 0.0001 ? " (\(dinhDangPhanTramGonVN((nv.doanhThuQD / tgMoiNV) * 100.0, soLeToiDa: 2)))" : ""
                    lines.append("\(idx + 1). \(nv.nhanVien.hoTen): \(nv.doanhThuQD.chuoiSoGonVN) tr\(ptStr)")
                }
            }
            UIPasteboard.general.string = lines.joined(separator: "\n")
        } else {
            UIPasteboard.general.string = nhanTomTatTongQuan.text
        }
        let tb = UIAlertController(title: "Đã sao chép", message: "Thông tin tổng quan đã được lưu vào clipboard.", preferredStyle: .alert)
        tb.addAction(UIAlertAction(title: "Đóng", style: .default))
        present(tb, animated: true)
    }

    func dongNhomHangTongQuan(
        _ ds: [DongThiDua],
        rong: String,
        doiChieu: [DongThiDua] = [],
        nhanDoiChieu: String = ""
    ) -> [String] {
        guard !ds.isEmpty else { return ["• \(rong)"] }
        return ds.prefix(5).enumerated().map { viTri, dong in
            let thucHien = dong.thucHien.chuoiSoGonVN
            let target = dong.target.chuoiSoGonVN
            let tyLe = dong.phanTramHT.chuoiPhanTram
            let khoa = KhoDuLieu.chuanHoaKhoaSoSanh(dong.tenNganhHang)
            let cungNganh = doiChieu.first {
                $0.loaiChiTieu == dong.loaiChiTieu && KhoDuLieu.chuanHoaKhoaSoSanh($0.tenNganhHang) == khoa
            }
            let soSanh = cungNganh.map { " · \(nhanDoiChieu) \($0.phanTramHT.chuoiPhanTram)" } ?? ""
            return "\(viTri + 1). \(dong.tenNganhHang): \(thucHien)/\(target) (\(tyLe))\(soSanh)"
        }
    }

    func ganKhungChuaCoBan(_ khung: UIView) {
        khung.backgroundColor = BangMauBCTD.nenTrang
        khung.isHidden = true
        khung.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(khung)
        NSLayoutConstraint.activate([
            khung.topAnchor.constraint(equalTo: khungThanhDieuHuong.bottomAnchor),
            khung.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            khung.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            khung.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        ])
    }

    func nhungManHinhCon(_ vc: UIViewController, vao khung: UIView) {
        addChild(vc)
        vc.view.translatesAutoresizingMaskIntoConstraints = false
        khung.addSubview(vc.view)
        vc.didMove(toParent: self)
        NSLayoutConstraint.activate([
            vc.view.topAnchor.constraint(equalTo: khung.topAnchor),
            vc.view.leadingAnchor.constraint(equalTo: khung.leadingAnchor),
            vc.view.trailingAnchor.constraint(equalTo: khung.trailingAnchor),
            vc.view.bottomAnchor.constraint(equalTo: khung.bottomAnchor)
        ])
    }

    /// Chỉ khởi tạo các màn hình nặng (WKWebView, MKMapView, Cài đặt, Quản trị...) đúng lúc người dùng mở mục đó
    /// thay vì tạo toàn bộ trong viewDidLoad, giúp tốc độ mở app giảm từ ~5 giây xuống gần như tức thời.
    func damBaoDaNhungManHinhCon(cho muc: MucMenuChinh) {
        switch muc {
        case .baoCao:
            guard !daNhungBaoCao else { return }
            daNhungBaoCao = true
            nhungManHinhCon(manHinhBanTinNhung, vao: khungBaoCao)
        case .caiDat, .taiKhoanHopThu:
            guard !daNhungCaiDat else { return }
            daNhungCaiDat = true
            nhungManHinhCon(manHinhCaiDatNhung, vao: khungTaiKhoanHopThu)
            manHinhCaiDatNhung.khiThayDoiCaiDat = { [weak self] in
                self?.dsThiDuaDaNapUI = nil
                self?.napDuLieu()
            }
        case .quanTri:
            guard !daNhungQuanTri else { return }
            daNhungQuanTri = true
            nhungManHinhCon(manHinhQuanTriNhung, vao: khungQuanTri)
        case .trinhDuyet:
            guard !daNhungTrinhDuyet else { return }
            daNhungTrinhDuyet = true
            nhungManHinhCon(manHinhTrinhDuyetNhung, vao: khungTrinhDuyet)
        case .truyenThong:
            guard !daNhungTruyenThong else { return }
            daNhungTruyenThong = true
            nhungManHinhCon(manHinhTruyenThongNhung, vao: khungTruyenThong)
        case .banDoKhuVuc:
            guard !daNhungBanDoKhuVuc else { return }
            daNhungBanDoKhuVuc = true
            nhungManHinhCon(manHinhBanDoKhuVucNhung, vao: khungBanDoKhuVuc)
        case .thiDuaTinh:
            guard DichVuDongBo.dungChung.choXemThiDuaTinh, !daNhungThiDuaTinh else { return }
            daNhungThiDuaTinh = true
            nhungManHinhCon(manHinhThiDuaTinhNhung, vao: khungThiDuaTinh)
        case .donHangDiaChi:
            guard DichVuDongBo.dungChung.choXemDonHangXa, !daNhungDonHangDiaChi else { return }
            daNhungDonHangDiaChi = true
            nhungManHinhCon(manHinhDonHangDiaChiNhung, vao: khungDonHangDiaChi)
        default:
            break
        }
    }

    func taoKhungBaoCao() {
        ganKhungChuaCoBan(khungBaoCao)
    }

    func taoKhungTaiKhoanHopThu() {
        ganKhungChuaCoBan(khungTaiKhoanHopThu)
    }

    func taoKhungQuanTri() {
        ganKhungChuaCoBan(khungQuanTri)
    }

    func taoKhungTrinhDuyet() {
        ganKhungChuaCoBan(khungTrinhDuyet)
    }

    func taoKhungTruyenThong() {
        ganKhungChuaCoBan(khungTruyenThong)
    }

    func taoKhungBanDoKhuVuc() {
        ganKhungChuaCoBan(khungBanDoKhuVuc)
    }

    func taoKhungThiDuaTinh() {
        ganKhungChuaCoBan(khungThiDuaTinh)
    }

    func taoKhungDonHangDiaChi() {
        ganKhungChuaCoBan(khungDonHangDiaChi)
    }

    func taoKhungMucMoRong() {
        khungMucMoRong.backgroundColor = BangMauBCTD.nenTrang
        khungMucMoRong.isHidden = true
        khungMucMoRong.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(khungMucMoRong)

        let cuon = cuonMucMoRong
        cuon.keyboardDismissMode = .interactive
        cuon.alwaysBounceVertical = true
        cuon.translatesAutoresizingMaskIntoConstraints = false
        khungMucMoRong.addSubview(cuon)

        let the = UIView()
        the.backgroundColor = BangMauBCTD.nenThe
        the.layer.cornerRadius = 14
        the.layer.borderWidth = 1
        the.layer.borderColor = BangMauBCTD.vienThe.cgColor
        the.translatesAutoresizingMaskIntoConstraints = false
        cuon.addSubview(the)

        bieuTuongMucMoRong.tintColor = BangMauBCTD.xanhChuDao
        bieuTuongMucMoRong.contentMode = .scaleAspectFit
        bieuTuongMucMoRong.translatesAutoresizingMaskIntoConstraints = false

        nhanTieuDeMucMoRong.font = .systemFont(ofSize: 18, weight: .heavy)
        nhanTieuDeMucMoRong.textColor = BangMauBCTD.chuChinh
        nhanTieuDeMucMoRong.textAlignment = .center
        nhanTieuDeMucMoRong.numberOfLines = 0
        nhanTieuDeMucMoRong.lineBreakMode = .byWordWrapping
        nhanTieuDeMucMoRong.adjustsFontSizeToFitWidth = false

        nhanMoTaMucMoRong.font = .systemFont(ofSize: 14, weight: .medium)
        nhanMoTaMucMoRong.textColor = BangMauBCTD.chuPhu
        nhanMoTaMucMoRong.textAlignment = .center
        nhanMoTaMucMoRong.numberOfLines = 0
        nhanMoTaMucMoRong.lineBreakMode = .byWordWrapping
        nhanMoTaMucMoRong.adjustsFontSizeToFitWidth = false

        nganHanhDongMucMoRong.axis = .vertical
        nganHanhDongMucMoRong.spacing = 10

        let ngan = UIStackView(arrangedSubviews: [bieuTuongMucMoRong, nhanTieuDeMucMoRong, nhanMoTaMucMoRong, nganHanhDongMucMoRong])
        ngan.axis = .vertical
        ngan.spacing = 12
        ngan.alignment = .fill
        ngan.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(ngan)

        NSLayoutConstraint.activate([
            khungMucMoRong.topAnchor.constraint(equalTo: khungThanhDieuHuong.bottomAnchor),
            khungMucMoRong.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            khungMucMoRong.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            khungMucMoRong.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),

            cuon.topAnchor.constraint(equalTo: khungMucMoRong.topAnchor),
            cuon.leadingAnchor.constraint(equalTo: khungMucMoRong.leadingAnchor),
            cuon.trailingAnchor.constraint(equalTo: khungMucMoRong.trailingAnchor),
            cuon.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),

            the.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor, constant: 10),
            the.leadingAnchor.constraint(equalTo: cuon.contentLayoutGuide.leadingAnchor, constant: 10),
            the.trailingAnchor.constraint(equalTo: cuon.contentLayoutGuide.trailingAnchor, constant: -10),
            the.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor, constant: -18),
            the.widthAnchor.constraint(equalTo: cuon.frameLayoutGuide.widthAnchor, constant: -20),

            ngan.topAnchor.constraint(equalTo: the.topAnchor, constant: 14),
            ngan.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 12),
            ngan.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -12),
            ngan.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -14)
        ])
    }

    @objc func anBanPhimXuatFile() {
        view.endEditing(true)
    }

    func taoMenuTruotBenTrai() {
        lopNenMoMenu.backgroundColor = UIColor.black.withAlphaComponent(0.35)
        lopNenMoMenu.alpha = 0
        lopNenMoMenu.isHidden = true
        lopNenMoMenu.translatesAutoresizingMaskIntoConstraints = false
        lopNenMoMenu.addTarget(self, action: #selector(anMenu), for: .touchUpInside)
        view.addSubview(lopNenMoMenu)

        menuBenTrai.isHidden = true
        menuBenTrai.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(menuBenTrai)

        let rgTrai = menuBenTrai.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: -chieuRongMenu)
        rangBuocTraiMenu = rgTrai

        NSLayoutConstraint.activate([
            lopNenMoMenu.topAnchor.constraint(equalTo: view.topAnchor),
            lopNenMoMenu.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            lopNenMoMenu.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            lopNenMoMenu.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            menuBenTrai.topAnchor.constraint(equalTo: view.topAnchor),
            menuBenTrai.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            menuBenTrai.widthAnchor.constraint(equalToConstant: chieuRongMenu),
            rgTrai
        ])

        menuBenTrai.khiChonMucChinh = { [weak self] muc in
            guard let self = self else { return }
            guard DichVuDongBo.dungChung.coQuyenMoMuc(muc) else {
                self.anMenu(animated: true)
                return
            }
            self.mucMenuChinh = muc
            if muc == .doSoXemSo {
                self.mucConDoSo = .xemSo
                self.tabXemSo = .luyKe
                self.cheDoDoanhThu = .luyKe
            }
            if muc == .nhanVien { self.mucConDoSo = .xemSo; self.tabXemSo = .nhanVien }
            if muc == .tonKho { self.mucConDoSo = .xemSo; self.tabXemSo = .tonKho }
            self.anMenu(animated: true)
            self.napDuLieu()
        }

        menuBenTrai.khiChonMucConDoSo = { [weak self] mucCon in
            guard let self = self else { return }
            self.mucMenuChinh = .doSoXemSo
            self.mucConDoSo = mucCon
            self.anMenu(animated: true)
            self.napDuLieu()
        }

        menuBenTrai.khiBamGopY = { [weak self] in
            guard let self = self else { return }
            self.anMenu(animated: true)
            let nav = UINavigationController(rootViewController: ManHinhGopY())
            nav.modalPresentationStyle = .pageSheet
            self.present(nav, animated: true)
        }

        menuBenTrai.khiBamTaiBanMoi = { [weak self] in
            guard let self = self else { return }
            self.anMenu(animated: true)
            self.kiemTraVaThongBaoBanCapNhatApp(chuDong: true)
        }

        menuBenTrai.khiBamDangXuat = { [weak self] in
            guard let self = self else { return }
            self.anMenu(animated: true)
            self.xacNhanDangXuatTuMenu()
        }

        let vuotMoMenu = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(xuLyVuotMepTrai(_:)))
        vuotMoMenu.edges = .left
        view.addGestureRecognizer(vuotMoMenu)
    }

    @objc func xuLyVuotMepTrai(_ gesture: UIScreenEdgePanGestureRecognizer) {
        if gesture.state == .began && !dangMoMenu {
            hienMenu(animated: true)
        }
    }

    func xacNhanDangXuatTuMenu() {
        let tenTK = DichVuDongBo.dungChung.tenDangNhap.trimmingCharacters(in: .whitespacesAndNewlines)
        let tieuDe = tenTK.isEmpty ? "🚪 Đăng xuất tài khoản DMX?" : "🚪 Đăng xuất \"\(tenTK)\"?"
        if KhoKeychainFacebookFanpage.dungChung.coKhoaDaLuuCuaTaiKhoanHienTai() {
            hienHopThoaiDMX(
                tieuDe: tieuDe,
                noiDung: "Tài khoản này đang lưu khóa Fanpage Facebook trong Keychain trên máy (tài khoản khác đăng nhập sẽ không thấy). Bạn muốn giữ lại hay xóa luôn khóa trên máy này?",
                cacNut: [
                    NutHopThoaiDMX(tieuDe: "Đăng xuất (giữ khóa trên máy)", kieu: .chinh, khiBam: { _ in
                        DichVuDongBo.dungChung.dangXuat()
                        (UIApplication.shared.delegate as? UyQuyenUngDung)?.hienThiDangNhap()
                    }),
                    NutHopThoaiDMX(tieuDe: "Đăng xuất & Xóa khóa FB máy này", kieu: .nguyHiem, khiBam: { _ in
                        KhoKeychainFacebookFanpage.dungChung.xoaTatCaCuaTaiKhoanHienTai()
                        DichVuDongBo.dungChung.dangXuat()
                        (UIApplication.shared.delegate as? UyQuyenUngDung)?.hienThiDangNhap()
                    }),
                    NutHopThoaiDMX(tieuDe: "Huỷ", kieu: .huy)
                ]
            )
            return
        }
        hienHopXacNhanDMX(
            tieuDe: tieuDe,
            noiDung: "Bạn có chắc chắn muốn đăng xuất khỏi tài khoản hiện tại không?",
            nutXacNhan: "Đăng xuất",
            nguyHiem: true
        ) {
            DichVuDongBo.dungChung.dangXuat()
            (UIApplication.shared.delegate as? UyQuyenUngDung)?.hienThiDangNhap()
        }
    }

    func taoLopPhuTienTrinh() {
        lopPhuTai.backgroundColor = UIColor.black.withAlphaComponent(0.35)
        lopPhuTai.isHidden = true
        lopPhuTai.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(lopPhuTai)

        let hop = UIView()
        hop.backgroundColor = BangMauBCTD.nenThe
        hop.layer.cornerRadius = 16
        hop.translatesAutoresizingMaskIntoConstraints = false
        lopPhuTai.addSubview(hop)

        vongQuay.color = BangMauBCTD.xanhChuDao
        vongQuay.translatesAutoresizingMaskIntoConstraints = false

        nhanTienTrinh.font = .systemFont(ofSize: 14, weight: .semibold)
        nhanTienTrinh.textColor = BangMauBCTD.chuChinh
        nhanTienTrinh.textAlignment = .center
        nhanTienTrinh.numberOfLines = 0
        nhanTienTrinh.lineBreakMode = .byWordWrapping
        nhanTienTrinh.adjustsFontSizeToFitWidth = false
        nhanTienTrinh.translatesAutoresizingMaskIntoConstraints = false

        hop.addSubview(vongQuay)
        hop.addSubview(nhanTienTrinh)

        NSLayoutConstraint.activate([
            lopPhuTai.topAnchor.constraint(equalTo: view.topAnchor),
            lopPhuTai.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            lopPhuTai.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            lopPhuTai.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            hop.centerXAnchor.constraint(equalTo: lopPhuTai.centerXAnchor),
            hop.centerYAnchor.constraint(equalTo: lopPhuTai.centerYAnchor),
            hop.widthAnchor.constraint(equalToConstant: 250),

            vongQuay.topAnchor.constraint(equalTo: hop.topAnchor, constant: 18),
            vongQuay.centerXAnchor.constraint(equalTo: hop.centerXAnchor),

            nhanTienTrinh.topAnchor.constraint(equalTo: vongQuay.bottomAnchor, constant: 12),
            nhanTienTrinh.leadingAnchor.constraint(equalTo: hop.leadingAnchor, constant: 14),
            nhanTienTrinh.trailingAnchor.constraint(equalTo: hop.trailingAnchor, constant: -14),
            nhanTienTrinh.bottomAnchor.constraint(equalTo: hop.bottomAnchor, constant: -18)
        ])
    }

    // MARK: - Nạp dữ liệu & Chuyển đổi mượt mà giữa các mục trong Menu

    func doanhThuHienThi(_ doanhThu: ThongTinDoanhThu, cheDo: LoaiCheDoDoanhThu) -> ThongTinDoanhThu {
        doanhThu.apDungPhanTramTarget(
            KhoDuLieu.dungChung.caiDat.phanTramTarget(cho: cheDo),
            cheDo: cheDo
        )
    }

    func napDuLieu() {
        // Notification và callback mạng có thể đến từ luồng nền. Mọi thay đổi UIKit
        // phải được gom về main thread để tránh crash ngẫu nhiên khi đổi mục nhanh.
        guard Thread.isMainThread else {
            DispatchQueue.main.async { [weak self] in self?.napDuLieu() }
            return
        }
        // Chống nạp lồng nhau (reload bảng có thể kích hoạt callback đồng bộ).
        // Nếu có yêu cầu mới, chỉ chạy thêm đúng một lượt ở nhịp giao diện kế tiếp.
        guard !dangNapDuLieu else {
            canNapDuLieuLai = true
            return
        }
        dangNapDuLieu = true
        defer {
            dangNapDuLieu = false
            if canNapDuLieuLai {
                canNapDuLieuLai = false
                DispatchQueue.main.async { [weak self] in self?.napDuLieu() }
            }
        }

        let laThangHienTai = KhoDuLieu.laThangHienTai(ngayHienTai)
        let chuoiNgay = "\(laThangHienTai ? "📅" : "📂") \(TienIchNgay.hienThiNgay.string(from: ngayHienTai)) ▾"
        if nutNgay.title(for: .normal) != chuoiNgay {
            nutNgay.setTitle(chuoiNgay, for: .normal)
            nutNgay.invalidateIntrinsicContentSize()
        }
        if laThangHienTai {
            nutNgay.backgroundColor = BangMauBCTD.nenThe
            nutNgay.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
            nutNgay.layer.borderColor = BangMauBCTD.vienDam.cgColor
        } else {
            nutNgay.backgroundColor = UIColor(red: 1.0, green: 0.95, blue: 0.82, alpha: 1.0)
            nutNgay.setTitleColor(UIColor(red: 0.57, green: 0.31, blue: 0.03, alpha: 1.0), for: .normal)
            nutNgay.layer.borderColor = BangMauBCTD.vangKhaVach.cgColor
        }

        let kho = KhoDuLieu.dungChung
        let dl = kho.duLieu(cho: ngayHienTai)
        let dsThiDuaDangChon = dl.danhSachThiDua(theo: cheDoDoanhThu)

        // Chỉ cập nhật cụm 8 thẻ doanh thu khi đang ở tab Lũy kế hoặc Realtime của mục Xem số (tránh tính toán thừa khi ẩn)
        let canHienCumDoanhThu = (mucMenuChinh == .doSoXemSo && mucConDoSo == .xemSo && (tabXemSo == .luyKe || tabXemSo == .realtime))
        if canHienCumDoanhThu {
            let xemDK = (cheDoDoanhThu == .luyKe && bangThiDua.dangXemDuKien)
            let khoaCum = "\(dl.khoaNgay)|\(kho.phienBanDuLieu)|\(cheDoDoanhThu.rawValue)|\(xemDK)"
            if khoaCumChiSoDaNapUI != khoaCum {
                khoaCumChiSoDaNapUI = khoaCum
                let soDatThucTe = dsThiDuaDangChon.filter { $0.daDat }.count
                let soDatDuKien = dsThiDuaDangChon.filter { $0.daHoanThanhDuBao }.count
                let dtGoc = (cheDoDoanhThu == .luyKe) ? dl.doanhThu : dl.doanhThuRealtime
                let dtDangChon = doanhThuHienThi(dtGoc, cheDo: cheDoDoanhThu)
                cumChiSoChinh.capNhat(
                    doanhThu: dtDangChon,
                    soNganhDat: soDatThucTe,
                    tongSoNganh: dsThiDuaDangChon.count,
                    ngay: ngayHienTai,
                    cheDo: cheDoDoanhThu,
                    dangXemBieuDo: false,
                    soNganhDatDuKien: cheDoDoanhThu == .luyKe ? soDatDuKien : nil
                )
            }
        }

        capNhatTrangThaiMuc()
        capNhatNoiDungTheoMucDangChon(dl: dl, dsThiDuaDangChon: dsThiDuaDangChon)
        lenLichTuDongPhanTichThuKyAI(dl: dl)
    }

    /// Ảnh báo cáo cho Bot LINE hiện được dựng tự động trực tiếp trên VPS từ dữ liệu đã đồng bộ trên Supabase,
    /// không còn dựng và tải hàng loạt ảnh từ điện thoại nữa để tiết kiệm RAM, pin và tốc độ đồng bộ.
    func lenLichCapNhatAnhBaoCaoBot(dl: DuLieuNgayDMX, ngay: Date) {
        congViecTaoAnhBot?.cancel()
        congViecTaoAnhBot = nil
        return
    }

    func taoVaTaiAnhBaoCaoBot(
        cacLoai: Set<String>,
        dl: DuLieuNgayDMX,
        ngayBaoCao: Date,
        maLanTao: UUID,
        hoanTat: @escaping (Bool) -> Void
    ) {
        let ngay = dl.khoaNgay
        let tenDonVi = KhoDuLieu.dungChung.tenDonViHienThi(cho: dl)
        let doanhThuLuyKeHienThi = doanhThuHienThi(dl.doanhThu, cheDo: .luyKe)
        let doanhThuRealtimeHienThi = doanhThuHienThi(dl.doanhThuRealtime, cheDo: .realtime)
        // Dùng các view riêng để dựng ảnh. Không thay đổi bảng đang hiển thị khi
        // người dùng chuyển mục trong lúc ảnh báo cáo được tạo ngầm.
        let bangThiDuaXuat = BangThiDuaView()
        let bangNhanVienXuat = BangNhanVienView()
        let bangRealtimeXuat = BangTongHopRealtimeThangView()
        let anhLuyKeThuong: () -> UIImage? = {
            return bangThiDuaXuat.taoAnhBaoCao(
                ngay: ngayBaoCao, doanhThu: doanhThuLuyKeHienThi, danhSach: dl.danhSachThiDua,
                cheDoDoanhThu: .luyKe, xemDuKien: false,
                thongTinDonVi: tenDonVi, capNhatLuc: dl.capNhatLuc
            )
        }
        let anhLuyKeDuKien: () -> UIImage? = {
            return bangThiDuaXuat.taoAnhBaoCao(
                ngay: ngayBaoCao, doanhThu: doanhThuLuyKeHienThi, danhSach: dl.danhSachThiDua,
                cheDoDoanhThu: .luyKe, xemDuKien: true,
                thongTinDonVi: tenDonVi, capNhatLuc: dl.capNhatLuc
            )
        }

        let danhSachLoai = Array(cacLoai).sorted()
        func taoAnh(_ loai: String) -> UIImage? {
            switch loai {
            case "luyke_du_kien":
                return anhLuyKeDuKien()
            case "doanhthu_thidua_luyke":
                return anhLuyKeThuong()
            case "doanhthu_thidua_realtime":
                return bangThiDuaXuat.taoAnhBaoCao(
                    ngay: ngayBaoCao, doanhThu: doanhThuRealtimeHienThi, danhSach: dl.danhSachThiDuaRealtime,
                    cheDoDoanhThu: .realtime, xemDuKien: false,
                    thongTinDonVi: tenDonVi, capNhatLuc: dl.capNhatLuc
                )
            case "xep_hang_nv_luyke":
                bangNhanVienXuat.capNhat(cho: ngayBaoCao, cheDo: .luyKe)
                return bangNhanVienXuat.taoAnhBaoCaoNhanVien(
                    ngay: ngayBaoCao, cheDo: .luyKe,
                    thongTinDonVi: tenDonVi, capNhatLuc: dl.capNhatLuc
                )
            case "xep_hang_nv_realtime":
                bangNhanVienXuat.capNhat(cho: ngayBaoCao, cheDo: .realtime)
                return bangNhanVienXuat.taoAnhBaoCaoNhanVien(
                    ngay: ngayBaoCao, cheDo: .realtime,
                    thongTinDonVi: tenDonVi, capNhatLuc: dl.capNhatLuc
                )
            case "bieu_do_suc_khoe_nv":
                bangRealtimeXuat.capNhat(cho: ngayBaoCao)
                return bangRealtimeXuat.taoAnhBaoCaoSucKhoeNhanVien(
                    ngay: ngayBaoCao, thongTinDonVi: tenDonVi, capNhatLuc: dl.capNhatLuc
                )
            case "bieu_do_realtime_thang":
                bangRealtimeXuat.capNhat(cho: ngayBaoCao)
                return bangRealtimeXuat.taoAnhBaoCaoRealtimeThang(
                    ngay: ngayBaoCao, thongTinDonVi: tenDonVi, capNhatLuc: dl.capNhatLuc
                )
            case "chi_tiet_nhan_vien":
                return ManHinhChiTietNhanVien.taoAnhGopTatCaSucKhoe(cho: ngayBaoCao, cheDo: .luyKe)
            default:
                if loai.hasPrefix("sk_") {
                    let maNV = String(loai.dropFirst(3)).lowercased()
                    let dsNV = KhoDuLieu.dungChung.tongHopNhanVien(den: ngayBaoCao, sapXep: .tenAZ, cheDo: .luyKe)
                    if let chon = dsNV.first(where: { $0.nhanVien.maNV.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == maNV }) {
                        return BangThongSoSucKhoeNhanVienView.taoAnhBaoCao(cho: chon, ngay: ngayBaoCao, cheDo: .luyKe)
                    }
                }
                return nil
            }
        }

        // Chỉ giữ một ảnh lớn trong RAM: vẽ -> nén/tải -> giải phóng -> ảnh kế tiếp.
        // Cách cũ gom đủ 8 UIImage rồi mới tải, rất dễ bị iOS đóng app do áp lực bộ nhớ
        // đúng lúc người dùng chuyển nhanh giữa các bảng và biểu đồ.
        func taoTiep(_ viTri: Int) {
            guard self.maLanTaoAnhBot == maLanTao else { return }
            guard viTri < danhSachLoai.count else { hoanTat(true); return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) { [weak self] in
                guard let self, self.maLanTaoAnhBot == maLanTao else { return }
                let loai = danhSachLoai[viTri]
                let anh = autoreleasepool { taoAnh(loai) }
                guard let anh else {
                    taoTiep(viTri + 1)
                    return
                }
                DichVuAnhBaoCaoBot.dungChung.taiAnh(anh, loai: loai, ngay: ngay) { [weak self] ketQua in
                    guard let self, self.maLanTaoAnhBot == maLanTao else { return }
                    guard case .success = ketQua else { hoanTat(false); return }
                    taoTiep(viTri + 1)
                }
            }
        }
        taoTiep(0)
    }

    @objc func bamXuatTatCaAnhLenServerSupabase() {
        xuatTatCaAnhLenServerSupabase()
    }

    @objc func bamTaiRiengAnhNhanVienLenServer() {
        xuatTatCaAnhLenServerSupabase(chiAnhNhanVien: true)
    }

    /// Tách ảnh báo cáo chung và ảnh từng nhân viên thành hai đợt tải độc lập.
    func xuatTatCaAnhLenServerSupabase(chiAnhNhanVien: Bool = false) {
        guard DichVuDongBo.dungChung.daDangNhap else {
            let tb = UIAlertController(
                title: "Chưa đăng nhập Server",
                message: "Vui lòng đăng nhập tài khoản đồng bộ trước khi xuất tất cả ảnh lên Server (Supabase).",
                preferredStyle: .alert
            )
            tb.addAction(UIAlertAction(title: "Đóng", style: .default))
            present(tb, animated: true)
            return
        }

        congViecTaoAnhBot?.cancel()
        maLanTaoAnhBot = UUID()
        let maLanXuat = maLanTaoAnhBot

        let dl = KhoDuLieu.dungChung.duLieu(cho: ngayHienTai)
        let tenDonVi = KhoDuLieu.dungChung.tenDonViHienThi(cho: dl)
        let ngayBaoCao = ngayHienTai
        let ngay = dl.khoaNgay
        let doanhThuLuyKeHienThi = doanhThuHienThi(dl.doanhThu, cheDo: .luyKe)
        let doanhThuRealtimeHienThi = doanhThuHienThi(dl.doanhThuRealtime, cheDo: .realtime)

        let bangThiDuaXuat = BangThiDuaView()
        let bangNhanVienXuat = BangNhanVienView()
        let bangRealtimeXuat = BangTongHopRealtimeThangView()

        var danhSachMuc: [(ma: String, ten: String)] = []
        if chiAnhNhanVien {
            let dsNVQuanLy = KhoDuLieu.dungChung
                .tongHopNhanVien(den: ngayBaoCao, sapXep: .tenAZ, cheDo: .luyKe)
                .prefix(50)
            for itemNV in dsNVQuanLy {
                let maSach = itemNV.nhanVien.maNV.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                if !maSach.isEmpty {
                    danhSachMuc.append(("sk_\(maSach)", "Sức khỏe NV \(itemNV.nhanVien.hoTen) (\(itemNV.nhanVien.maNV))"))
                }
            }
        } else {
            danhSachMuc = [
                ("doanhthu_thidua_luyke", "Bảng Thi đua Lũy kế"),
                ("luyke_du_kien", "Bảng Thi đua Lũy kế (% Dự kiến)"),
                ("doanhthu_thidua_realtime", "Bảng Thi đua Realtime"),
                ("xep_hang_nv_luyke", "Bảng Xếp hạng NV Lũy kế"),
                ("xep_hang_nv_realtime", "Bảng Xếp hạng NV Realtime"),
                ("bieu_do_suc_khoe_nv", "Biểu đồ Sức khỏe NV"),
                ("bieu_do_realtime_thang", "Biểu đồ Realtime Tháng")
            ]
        }

        guard !danhSachMuc.isEmpty else {
            let tb = UIAlertController(
                title: "Không có ảnh để tải",
                message: chiAnhNhanVien ? "Chưa có nhân viên hợp lệ để tạo ảnh." : "Chưa có dữ liệu báo cáo để tạo ảnh.",
                preferredStyle: .alert
            )
            tb.addAction(UIAlertAction(title: "Đóng", style: .default))
            present(tb, animated: true)
            return
        }

        func taoAnh(_ loai: String) -> UIImage? {
            switch loai {
            case "doanhthu_thidua_luyke":
                return bangThiDuaXuat.taoAnhBaoCao(
                    ngay: ngayBaoCao, doanhThu: doanhThuLuyKeHienThi, danhSach: dl.danhSachThiDua,
                    cheDoDoanhThu: .luyKe, xemDuKien: false,
                    thongTinDonVi: tenDonVi, capNhatLuc: dl.capNhatLuc
                )
            case "luyke_du_kien":
                return bangThiDuaXuat.taoAnhBaoCao(
                    ngay: ngayBaoCao, doanhThu: doanhThuLuyKeHienThi, danhSach: dl.danhSachThiDua,
                    cheDoDoanhThu: .luyKe, xemDuKien: true,
                    thongTinDonVi: tenDonVi, capNhatLuc: dl.capNhatLuc
                )
            case "doanhthu_thidua_realtime":
                return bangThiDuaXuat.taoAnhBaoCao(
                    ngay: ngayBaoCao, doanhThu: doanhThuRealtimeHienThi, danhSach: dl.danhSachThiDuaRealtime,
                    cheDoDoanhThu: .realtime, xemDuKien: false,
                    thongTinDonVi: tenDonVi, capNhatLuc: dl.capNhatLuc
                )
            case "xep_hang_nv_luyke":
                bangNhanVienXuat.capNhat(cho: ngayBaoCao, cheDo: .luyKe)
                return bangNhanVienXuat.taoAnhBaoCaoNhanVien(
                    ngay: ngayBaoCao, cheDo: .luyKe,
                    thongTinDonVi: tenDonVi, capNhatLuc: dl.capNhatLuc
                )
            case "xep_hang_nv_realtime":
                bangNhanVienXuat.capNhat(cho: ngayBaoCao, cheDo: .realtime)
                return bangNhanVienXuat.taoAnhBaoCaoNhanVien(
                    ngay: ngayBaoCao, cheDo: .realtime,
                    thongTinDonVi: tenDonVi, capNhatLuc: dl.capNhatLuc
                )
            case "bieu_do_suc_khoe_nv":
                bangRealtimeXuat.capNhat(cho: ngayBaoCao)
                return bangRealtimeXuat.taoAnhBaoCaoSucKhoeNhanVien(
                    ngay: ngayBaoCao, thongTinDonVi: tenDonVi, capNhatLuc: dl.capNhatLuc
                )
            case "bieu_do_realtime_thang":
                bangRealtimeXuat.capNhat(cho: ngayBaoCao)
                return bangRealtimeXuat.taoAnhBaoCaoRealtimeThang(
                    ngay: ngayBaoCao, thongTinDonVi: tenDonVi, capNhatLuc: dl.capNhatLuc
                )
            case "chi_tiet_nhan_vien":
                return ManHinhChiTietNhanVien.taoAnhGopTatCaSucKhoe(cho: ngayBaoCao, cheDo: .luyKe)
            default:
                if loai.hasPrefix("sk_") {
                    let maNV = String(loai.dropFirst(3)).lowercased()
                    let dsNV = KhoDuLieu.dungChung.tongHopNhanVien(den: ngayBaoCao, sapXep: .tenAZ, cheDo: .luyKe)
                    if let chon = dsNV.first(where: { $0.nhanVien.maNV.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == maNV }) {
                        return BangThongSoSucKhoeNhanVienView.taoAnhBaoCao(cho: chon, ngay: ngayBaoCao, cheDo: .luyKe)
                    }
                }
                return nil
            }
        }

        let cauHinhKho = DichVuAnhBaoCaoBot.dungChung.cauHinh
        let tenKhoUuTien = cauHinhKho.tenKhoHieuLuc

        lopPhuTai.isHidden = false
        vongQuay.startAnimating()
        let tenNhomAnh = chiAnhNhanVien ? "ảnh từng nhân viên" : "ảnh báo cáo chung"
        nhanTienTrinh.text = "Đang chuẩn bị tải \(danhSachMuc.count) \(tenNhomAnh) lên \(tenKhoUuTien)..."

        var soThanhCong = 0
        var soLoi = 0
        var soDangTai = 0
        var soDaXuLy = 0
        var viTriTiepTheo = 0
        var thongBaoLoiCuoi: String?
        var soAnhTheoKho: [String: Int] = [:]
        let soLuongTaiDongThoi = 3

        func ketThucNeuDaXong() -> Bool {
            guard soDaXuLy >= danhSachMuc.count else { return false }
            guard self.maLanTaoAnhBot == maLanXuat else { return true }
            self.vongQuay.stopAnimating()
            self.lopPhuTai.isHidden = true
            let tieuDe: String
            let thongDiep: String
            let moTaKho = soAnhTheoKho
                .sorted { $0.key < $1.key }
                .map { "\($0.value) ảnh \($0.key)" }
                .joined(separator: ", ")
            if soThanhCong > 0 && soLoi == 0 {
                tieuDe = "Đã tải ảnh lên Server"
                thongDiep = "Đã tải và cập nhật thành công \(soThanhCong) \(tenNhomAnh) (\(moTaKho)); ảnh mới đã thay thế ảnh cũ."
            } else if soThanhCong > 0 {
                let chiTietLoi = thongBaoLoiCuoi ?? ""
                tieuDe = "Đã tải \(soThanhCong) ảnh lên Server"
                thongDiep = "Đã cập nhật \(soThanhCong) ảnh (\(moTaKho)); \(soLoi) ảnh lỗi: \(chiTietLoi)."
            } else {
                tieuDe = "Chưa tải được ảnh lên Server"
                thongDiep = thongBaoLoiCuoi ?? "Chưa có dữ liệu báo cáo để tạo ảnh hoặc kết nối máy chủ gặp sự cố."
            }
            let tb = UIAlertController(title: tieuDe, message: thongDiep, preferredStyle: .alert)
            tb.addAction(UIAlertAction(title: "Đóng", style: .default))
            self.present(tb, animated: true)
            return true
        }

        func capNhatTienTrinh() {
            self.nhanTienTrinh.text = "Đang tải \(tenNhomAnh) lên \(tenKhoUuTien): \(soDaXuLy)/\(danhSachMuc.count) hoàn tất, \(soDangTai) đang tải..."
        }

        func batDauThemAnhNeuCan() {
            guard self.maLanTaoAnhBot == maLanXuat else { return }
            if ketThucNeuDaXong() { return }

            while soDangTai < soLuongTaiDongThoi && viTriTiepTheo < danhSachMuc.count {
                let viTri = viTriTiepTheo
                let muc = danhSachMuc[viTri]
                viTriTiepTheo += 1
                soDangTai += 1
                capNhatTienTrinh()

                // Tạo ảnh vẫn thực hiện tuần tự trên main thread để UIKit ổn định,
                // nhưng upload mạng chạy đồng thời tối đa 3 ảnh.
                DispatchQueue.main.async { [weak self] in
                    guard let self, self.maLanTaoAnhBot == maLanXuat else { return }
                    let anh = autoreleasepool { taoAnh(muc.ma) }
                    guard let anh else {
                        soDangTai -= 1
                        soDaXuLy += 1
                        soLoi += 1
                        thongBaoLoiCuoi = "Không tạo được ảnh \(muc.ten)."
                        capNhatTienTrinh()
                        batDauThemAnhNeuCan()
                        return
                    }
                    DichVuAnhBaoCaoBot.dungChung.taiAnh(
                        anh, loai: muc.ma, ngay: ngay
                    ) { [weak self] ketQua in
                        guard let self, self.maLanTaoAnhBot == maLanXuat else { return }
                        soDangTai -= 1
                        soDaXuLy += 1
                        switch ketQua {
                        case .success(let khoDaDung):
                            soThanhCong += 1
                            soAnhTheoKho[khoDaDung, default: 0] += 1
                        case .failure(let err):
                            soLoi += 1
                            thongBaoLoiCuoi = "\(muc.ten): \(err.localizedDescription)"
                        }
                        capNhatTienTrinh()
                        batDauThemAnhNeuCan()
                    }
                }
            }
        }

        batDauThemAnhNeuCan()
    }

    func capNhatNoiDungTheoMucDangChon(dl: DuLieuNgayDMX? = nil, dsThiDuaDangChon: [DongThiDua]? = nil) {
        var duLieu = dl ?? KhoDuLieu.dungChung.duLieu(cho: ngayHienTai)
        duLieu.doanhThu = doanhThuHienThi(duLieu.doanhThu, cheDo: .luyKe)
        duLieu.doanhThuRealtime = doanhThuHienThi(duLieu.doanhThuRealtime, cheDo: .realtime)

        switch mucMenuChinh {
        case .tongQuan:
            dongBoTrangThaiChuaXemBaoCaoAI(dl: duLieu)
            capNhatHienThiTabTongQuan()
            capNhatTabTienDoNoiBatTongQuan(duLieu: duLieu)
            capNhatGiaoDienTabTroLyAI(dl: duLieu)
            capNhatMenuCaTongQuan()
            capNhatMenuNVTongQuan()
            let tapMaNVChon = layTapMaNVChonTongQuan()
            let ngayStr = TienIchNgay.hienThiNgay.string(from: ngayHienTai)
            let kho = KhoDuLieu.dungChung
            let khoaNgay = duLieu.khoaNgay
            let thang = String(khoaNgay.prefix(7))
            let lichSu = kho.layBanSaoAnToan().cacNgay
            let khoaLuyKe = lichSu.keys.filter { khoa in
                khoa.hasPrefix(thang) && khoa <= khoaNgay && lichSu[khoa]?.danhSachThiDua.isEmpty == false
            }.max()
            let ngayLuyKe = khoaLuyKe.flatMap { TienIchNgay.khoa.date(from: $0) }
            let danhSachLuyKe = ngayLuyKe.map { kho.duLieu(cho: $0).danhSachThiDua } ?? []
            let nganhLuyKe = danhSachLuyKe.filter { $0.target > 0 }
            let nganhRealtime = duLieu.danhSachThiDuaRealtime.filter { $0.target > 0 }
            let nhomTotLuyKe = nganhLuyKe.filter { $0.thucHien > 0 }.sorted { $0.phanTramHT > $1.phanTramHT }
            let nhomTotRealtime = nganhRealtime.filter { $0.thucHien > 0 }.sorted { $0.phanTramHT > $1.phanTramHT }
            let nhomKemLuyKe = nganhLuyKe.filter { $0.phanTramHT < 100 }.sorted { $0.phanTramHT < $1.phanTramHT }
            let khongCoNhomKem = nganhLuyKe.isEmpty ? "Chưa có target lũy kế" : "Tất cả nhóm có target đều đã đạt"

            var cacDongTongQuan: [String] = []
            if caTongQuanDangChon == .dauCa {
                let tatCaNV = KhoDuLieu.dungChung.tongHopNhanVien(den: ngayHienTai, sapXep: .doanhThuQD, cheDo: .luyKe)
                    .filter { tapMaNVChon.contains($0.nhanVien.maNV) }
                let huyHieuTop = ["🥇 TOP 1", "🥈 TOP 2", "🥉 TOP 3", "🏅 TOP 4", "🏅 TOP 5"]
                let topNV = tatCaNV.prefix(5).enumerated().map { viTri, item in
                    let nhanTop = viTri < huyHieuTop.count ? huyHieuTop[viTri] : "🏅 TOP \(viTri + 1)"
                    return "\(nhanTop): \(item.nhanVien.hoTen) – \(item.doanhThuQD.chuoiSoGonVN) QĐ · \(item.soLuongDon.chuoiSoGonVN) SL"
                }

                cacDongTongQuan = [
                    "📊 BÁO CÁO KINH DOANH NGÀY \(ngayStr)",
                    "━━━━━━━━━━━━━━━━━━",
                    "1. 💰 TÌNH HÌNH DOANH THU",
                    "",
                    "🔹 A. LŨY KẾ",
                    "• DT quy đổi: \(duLieu.doanhThu.doanhThuQuyDoi.chuoiSoGonVN) / Target: \(duLieu.doanhThu.targetQuyDoi.chuoiSoGonVN)",
                    "• Dự kiến cuối tháng: \(duLieu.doanhThu.duKienQuyDoi.chuoiSoGonVN) (\(duLieu.doanhThu.phanTramHTQDDuKienHienThi.chuoiPhanTram) Target)",
                    "",
                    "📌 Chỉ số chung:",
                    "• Trả góp: \(duLieu.doanhThu.phanTramTraGop.chuoiPhanTram)",
                    "• Khách hàng: \(duLieu.doanhThu.luotKhach.chuoiSoGonVN)",
                    "• Tổng Bill: \(duLieu.doanhThu.soBill.chuoiSoGonVN)",
                    "━━━━━━━━━━━━━━━━━━",
                    "2. 🔥 NHÓM HÀNG BÁN TỐT",
                    "(Xếp hạng theo % Target)",
                    "",
                    "📍 LŨY KẾ:",
                    ""
                ]
                cacDongTongQuan.append(contentsOf: dongNhomHangTongQuan(
                    nhomTotLuyKe, rong: "Chưa có nhóm hàng có số bán và target",
                    doiChieu: nganhRealtime, nhanDoiChieu: "Realtime"
                ))
                cacDongTongQuan.append(contentsOf: [
                    "━━━━━━━━━━━━━━━━━━",
                    "3. ⚠️ NHÓM HÀNG BÁN KÉM",
                    "(Lũy kế dưới Target)",
                    ""
                ])
                cacDongTongQuan.append(contentsOf: dongNhomHangTongQuan(nhomKemLuyKe, rong: khongCoNhomKem))
                cacDongTongQuan.append(contentsOf: [
                    "━━━━━━━━━━━━━━━━━━",
                    "4. 🏆 TOP 5 NHÂN VIÊN BÁN TỐT",
                    ""
                ])
                cacDongTongQuan.append(contentsOf: topNV.isEmpty ? ["• Chưa có dữ liệu"] : topNV)
                cacDongTongQuan.append(contentsOf: [
                    "",
                    "━━━━━━━━━━━━━━━━━━",
                    "🔥 MỤC TIÊU: TĂNG TỐC DOANH THU – ĐẨY MẠNH NHÓM HÀNG – HOÀN THÀNH 100% TARGET!"
                ])
            } else {
                let dsNVRT = KhoDuLieu.dungChung.tongHopNhanVien(den: ngayHienTai, sapXep: .doanhThuQD, cheDo: .realtime)
                    .filter { tapMaNVChon.contains($0.nhanVien.maNV) }
                let coDuLieuNVRT = dsNVRT.contains { $0.doanhThuQD != 0 || $0.soLuongDon != 0 || $0.soMonDat > 0 }
                let nguonNV = coDuLieuNVRT
                    ? dsNVRT
                    : KhoDuLieu.dungChung.tongHopNhanVien(den: ngayHienTai, sapXep: .doanhThuQD, cheDo: .luyKe)
                        .filter { tapMaNVChon.contains($0.nhanVien.maNV) }
                let kemNV = nguonNV.suffix(5).reversed().enumerated().map { viTri, item in
                    "✖️ TOP \(viTri + 1): \(item.nhanVien.hoTen) – \(item.doanhThuQD.chuoiSoGonVN) QĐ · \(item.soLuongDon.chuoiSoGonVN) SL"
                }
                let traGopRT = duLieu.doanhThuRealtime.phanTramTraGop > 0
                    ? duLieu.doanhThuRealtime.phanTramTraGop.chuoiPhanTram
                    : "0"

                cacDongTongQuan = [
                    "📊 BÁO CÁO KINH DOANH NGÀY \(ngayStr)",
                    "━━━━━━━━━━━━━━━━━━",
                    "",
                    "1. 💰 TÌNH HÌNH DOANH THU",
                    "",
                    "🔹  REALTIME",
                    "• DT quy đổi: \(duLieu.doanhThuRealtime.doanhThuQuyDoi.chuoiSoGonVN)",
                    "• Trả góp: \(traGopRT)",
                    "• Khách hàng: \(duLieu.doanhThuRealtime.luotKhach.chuoiSoGonVN)",
                    "• Tổng Bill: \(duLieu.doanhThuRealtime.soBill.chuoiSoGonVN)",
                    "📌 Chỉ số chung:",
                    "• Trả góp: \(duLieu.doanhThu.phanTramTraGop.chuoiPhanTram)",
                    "• Khách hàng: \(duLieu.doanhThu.luotKhach.chuoiSoGonVN)",
                    "• Tổng Bill: \(duLieu.doanhThu.soBill.chuoiSoGonVN)",
                    "━━━━━━━━━━━━━━━━━━",
                    "2. 🔥 NHÓM HÀNG BÁN TỐT",
                    "(Xếp hạng theo % Target)",
                    "",
                    "📍 REALTIME:"
                ]
                cacDongTongQuan.append(contentsOf: dongNhomHangTongQuan(
                    nhomTotRealtime, rong: "Chưa có nhóm hàng có số bán và target",
                    doiChieu: nganhLuyKe, nhanDoiChieu: "Lũy kế"
                ))
                cacDongTongQuan.append(contentsOf: [
                    "━━━━━━━━━━━━━━━━━━",
                    "3. ⚠️ NHÓM HÀNG BÁN KÉM",
                    "(Lũy kế dưới Target)",
                    ""
                ])
                cacDongTongQuan.append(contentsOf: dongNhomHangTongQuan(nhomKemLuyKe, rong: khongCoNhomKem))
                cacDongTongQuan.append(contentsOf: [
                    "━━━━━━━━━━━━━━━━━━",
                    "4. 🆘 TOP 5 NHÂN VIÊN YẾU",
                    ""
                ])
                cacDongTongQuan.append(contentsOf: kemNV.isEmpty ? ["• Chưa có dữ liệu"] : kemNV)
                cacDongTongQuan.append(contentsOf: [
                    "",
                    "━━━━━━━━━━━━━━━━━━",
                    "🔥 MỤC TIÊU: TĂNG TỐC DOANH THU – ĐẨY MẠNH NHÓM HÀNG – HOÀN THÀNH min 120% TARGET!"
                ])
            }
            nhanTomTatTongQuan.text = cacDongTongQuan.joined(separator: "\n")

        case .baoCao:
            manHinhBanTinNhung.capNhatNgay(ngayHienTai)

        case .doSoXemSo:
            switch mucConDoSo {
            case .xemSo:
                switch tabXemSo {
                case .luyKe, .realtime:
                    let ds = dsThiDuaDangChon ?? duLieu.danhSachThiDua(theo: cheDoDoanhThu)
                    let kho = KhoDuLieu.dungChung
                    let kieuHienTai = kho.caiDat.kieuHienThi
                    if phienBanThiDuaDaNapUI != kho.phienBanDuLieu ||
                       khoaNgayThiDuaDaNapUI != duLieu.khoaNgay ||
                       cheDoThiDuaDaNapUI != cheDoDoanhThu ||
                       kieuHienThiDaNapUI != kieuHienTai {
                        phienBanThiDuaDaNapUI = kho.phienBanDuLieu
                        khoaNgayThiDuaDaNapUI = duLieu.khoaNgay
                        dsThiDuaDaNapUI = ds
                        cheDoThiDuaDaNapUI = cheDoDoanhThu
                        kieuHienThiDaNapUI = kieuHienTai
                        bangThiDua.ganDanhSach(ds, cheDo: cheDoDoanhThu, danhSachLuyKe: duLieu.danhSachThiDua)
                    }
                case .nhanVien:
                    bangNhanVien.capNhat(cho: ngayHienTai, cheDo: cheDoDoanhThu)
                case .bieuDo:
                    bangRealtimeThang.hienThiBieuDoRealtime()
                    bangRealtimeThang.capNhat(cho: ngayHienTai)
                case .theoDoiDot:
                    bangThiDuaKhoangNgay.napDuLieu(ngay: ngayHienTai)
                case .tonKho:
                    khungTonKho.kichHoatNeuCan()
                }

            case .nhapSo:
                let ngayStr = TienIchNgay.hienThiNgay.string(from: ngayHienTai)
                let ttLK = duLieu.doanhThu.coDuLieu ? "Đã có (\(duLieu.doanhThu.doanhThuQuyDoi.chuoiSoGonVN) tr QĐ)" : "Chưa nhập"
                let ttRT = duLieu.doanhThuRealtime.coDuLieu ? "Đã có (\(duLieu.doanhThuRealtime.doanhThuQuyDoi.chuoiSoGonVN) tr QĐ)" : "Chưa nhập"
                nhanTrangThaiNhapSo.text = [
                    "📅 TRẠNG THÁI DỮ LIỆU NGÀY \(ngayStr):",
                    "• Lũy kế: Doanh thu [\(ttLK)] · Thi đua [\(duLieu.danhSachThiDua.count) ngành] · Doanh thu NV [\(duLieu.doanhThuNhanVien.count) NV]",
                    "• Realtime: Doanh thu [\(ttRT)] · Thi đua [\(duLieu.danhSachThiDuaRealtime.count) ngành] · Doanh thu NV [\(duLieu.doanhThuNhanVienRealtime.count) NV]"
                ].joined(separator: "\n")

            case .xuatAnh:
                capNhatGiaoDienKhungXuatAnh(taoMoiVanBan: false)
            }

        case .caiDat, .taiKhoanHopThu:
            manHinhCaiDatNhung.capNhatNgay(ngayHienTai)

        case .quanTri:
            break

        case .nhanVien:
            if tabXemSo == .bieuDo {
                bangRealtimeThang.hienThiRieng(.sucKhoeNhanVien)
                bangRealtimeThang.datCheDoSucKhoe(cheDoDoanhThu)
                bangRealtimeThang.capNhat(cho: ngayHienTai)
            } else {
                tabXemSo = .nhanVien
                if dangXemEventNV {
                    bangEventNhanVien.capNhat()
                } else {
                    bangNhanVien.capNhat(cho: ngayHienTai, cheDo: cheDoDoanhThu)
                }
            }

        case .tonKho:
            tabXemSo = .tonKho
            khungTonKho.kichHoatNeuCan()

        case .trinhDuyet:
            manHinhTrinhDuyetNhung.capNhatNgay(ngayHienTai)

        case .truyenThong:
            break

        case .banDoKhuVuc:
            break

        case .thiDuaTinh:
            break

        case .donHangDiaChi:
            break

        default:
            capNhatNoiDungMucMoRong(mucMenuChinh)
        }
    }

    func capNhatTrangThaiMuc() {
        if !DichVuDongBo.dungChung.coQuyenMoMuc(mucMenuChinh) {
            mucMenuChinh = .doSoXemSo
            mucConDoSo = .xemSo
        }
        if mucMenuChinh == .doSoXemSo || mucMenuChinh == .nhanVien || mucMenuChinh == .tonKho { mucConDoSo = .xemSo }
        damBaoDaNhungManHinhCon(cho: mucMenuChinh)
        menuBenTrai.capNhatTrangThai(mucChinh: mucMenuChinh, mucCon: mucConDoSo)

        let tieuDeNutMenu: String
        tieuDeNutMenu = " \(mucMenuChinh.tieuDe)"
        nutMoMenu.setTitle(tieuDeNutMenu, for: .normal)

        let hienNutTrenNav = (mucMenuChinh == .doSoXemSo || mucMenuChinh == .tongQuan || mucMenuChinh == .nhanVien || mucMenuChinh == .baoCao || mucMenuChinh == .lichDoSo)
        nutNgay.isHidden = !hienNutTrenNav
        nutNhapTatCa.isHidden = (mucMenuChinh != .doSoXemSo && mucMenuChinh != .nhanVien)
        nutXuatNav.isHidden = (mucMenuChinh != .doSoXemSo && mucMenuChinh != .nhanVien && mucMenuChinh != .thiDuaTinh && mucMenuChinh != .donHangDiaChi)
        nutNguonDonHangXaNav.isHidden = (mucMenuChinh != .donHangDiaChi)
        // Tab Nhân viên đã có nút xoá riêng theo đúng ngữ cảnh dữ liệu,
        // không hiện thêm nút xoá tổng trên thanh điều hướng.
        nutXoaNav.isHidden = (mucMenuChinh != .doSoXemSo)
        nutCopyTongQuanNav.isHidden = (mucMenuChinh != .tongQuan)
        nutQuanLyNhanVienNav.isHidden = (mucMenuChinh != .nhanVien)
        nutXuatAnhTonKhoNav.isHidden = (mucMenuChinh != .tonKho)

        let laCaiDat = (mucMenuChinh == .caiDat || mucMenuChinh == .taiKhoanHopThu)
        let laManHinhNhanVien = (mucMenuChinh == .nhanVien)
        let laManHinhTonKho = (mucMenuChinh == .tonKho)
        khungDoSoXemSo.isHidden = (mucMenuChinh != .doSoXemSo && !laManHinhNhanVien && !laManHinhTonKho)
        khungTongQuan.isHidden = (mucMenuChinh != .tongQuan)
        khungBaoCao.isHidden = (mucMenuChinh != .baoCao)
        khungTaiKhoanHopThu.isHidden = !laCaiDat
        khungQuanTri.isHidden = (mucMenuChinh != .quanTri)
        khungTrinhDuyet.isHidden = (mucMenuChinh != .trinhDuyet)
        khungTruyenThong.isHidden = (mucMenuChinh != .truyenThong)
        khungBanDoKhuVuc.isHidden = (mucMenuChinh != .banDoKhuVuc)
        khungThiDuaTinh.isHidden = (mucMenuChinh != .thiDuaTinh)
        khungDonHangDiaChi.isHidden = (mucMenuChinh != .donHangDiaChi)
        khungMucMoRong.isHidden = (mucMenuChinh == .doSoXemSo || laManHinhNhanVien || laManHinhTonKho || mucMenuChinh == .tongQuan || mucMenuChinh == .baoCao || laCaiDat || mucMenuChinh == .quanTri || mucMenuChinh == .trinhDuyet || mucMenuChinh == .truyenThong || mucMenuChinh == .banDoKhuVuc || mucMenuChinh == .thiDuaTinh || mucMenuChinh == .donHangDiaChi)

        guard mucMenuChinh == .doSoXemSo || laManHinhNhanVien || laManHinhTonKho else { return }

        capNhatNutTabXemSo(choNhanVien: laManHinhNhanVien)

        // Highlight 3 nút mục con: 1. Xem số | 2. Nhập số | 3. Xuất ảnh
        for nut in cacNutMucConDoSo {
            let dangChon = (nut.tag == mucConDoSo.rawValue)
            if dangChon {
                nut.backgroundColor = BangMauBCTD.vangSang
                nut.setTitleColor(BangMauBCTD.chuTrenNenVang, for: .normal)
                nut.layer.borderWidth = 1.2
                nut.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
            } else {
                nut.backgroundColor = .clear
                nut.setTitleColor(BangMauBCTD.chuPhu, for: .normal)
                nut.layer.borderWidth = 0
                nut.layer.borderColor = UIColor.clear.cgColor
            }
        }

        khungXemSo.isHidden = (mucConDoSo != .xemSo)
        khungNhapSo.isHidden = (mucConDoSo != .nhapSo)
        khungXuatAnh.isHidden = (mucConDoSo != .xuatAnh)

        guard mucConDoSo == .xemSo else { return }

        // Highlight 4 tab bên trong "1. Xem số": Lũy kế | Realtime | Biểu đồ | Nhân viên
        for nut in cacNutTabXemSo {
            let dangChon = (nut.tag == tabXemSo.rawValue)
            if dangChon {
                nut.backgroundColor = BangMauBCTD.xanhChuDao
                nut.setTitleColor(.white, for: .normal)
                nut.layer.shadowColor = BangMauBCTD.xanhChuDaoDam.cgColor
                nut.layer.shadowOpacity = 0.28
                nut.layer.shadowRadius = 4
                nut.layer.shadowOffset = CGSize(width: 0, height: 2)
            } else {
                nut.backgroundColor = .clear
                nut.setTitleColor(BangMauBCTD.chuPhu, for: .normal)
                nut.layer.shadowOpacity = 0
            }
        }

        nhanTieuDeCumDoanhThu.text = (cheDoDoanhThu == .luyKe)
            ? "CHỈ SỐ KINH DOANH · LŨY KẾ THÁNG"
            : "CHỈ SỐ KINH DOANH · REALTIME HÔM NAY"

        let laThiDua = (tabXemSo == .luyKe || tabXemSo == .realtime)
        let laTheoDoiDot = (tabXemSo == .theoDoiDot)
        let laNhanVien = (tabXemSo == .nhanVien)
        let laBieuDo = (tabXemSo == .bieuDo)
        let laTonKho = (tabXemSo == .tonKho)
        let anCumDoanhThu = laBieuDo || laNhanVien || laTonKho || laTheoDoiDot
        let hienEventNV = (mucMenuChinh == .nhanVien && laNhanVien && dangXemEventNV)

        khungThanhTabXemSo.isHidden = laTonKho || hienEventNV
        khungCumDoanhThu.isHidden = anCumDoanhThu
        vachNganHaiCum.isHidden = true
        rangBuocTopKhungDuoiTheoVach?.isActive = !anCumDoanhThu
        rangBuocTopKhungDuoiTheoDinh?.isActive = (anCumDoanhThu && !laTonKho && !hienEventNV)
        rangBuocTopKhungDuoiTheoDinhXemSo?.isActive = laTonKho
        rangBuocTopKhungDuoiTheoHangNV?.isActive = hienEventNV

        let hienThanhNV = (mucMenuChinh == .nhanVien)
        hangNutQuet.isHidden = !hienThanhNV
        vachNganDieuKhienNV.isHidden = true
        rangBuocTopTabXemSoTheoDinh?.isActive = !hienThanhNV
        rangBuocTopTabXemSoTheoHangNV?.isActive = hienThanhNV

        let cacNutCheDoNV: [(UIButton, Bool)] = [
            (nutNVLuyKe, !dangXemEventNV && cheDoDoanhThu == .luyKe),
            (nutNVRealtime, !dangXemEventNV && cheDoDoanhThu == .realtime),
            (nutNVEvent, dangXemEventNV)
        ]
        for (nut, dangChon) in cacNutCheDoNV {
            if dangChon {
                nut.backgroundColor = BangMauBCTD.laToiNeon ? BangMauBCTD.xanhChuDao : .white
                nut.setTitleColor(BangMauBCTD.laToiNeon ? .white : BangMauBCTD.xanhChuDaoDam, for: .normal)
                nut.layer.shadowColor = UIColor.black.cgColor
                nut.layer.shadowOpacity = BangMauBCTD.laToiNeon ? 0.25 : 0.10
                nut.layer.shadowRadius = 2.5
                nut.layer.shadowOffset = CGSize(width: 0, height: 1)
            } else {
                nut.backgroundColor = .clear
                nut.setTitleColor(BangMauBCTD.chuPhu, for: .normal)
                nut.layer.shadowOpacity = 0
            }
        }

        let nhanCheDo = cheDoDoanhThu.tieuDe
        if hienThanhNV {
            // Ở Nhân viên Lũy kế dùng duy nhất icon quét ảnh trên thanh điều hướng cạnh nút xuất ảnh;
            // Realtime/Event tạm giữ nguyên nút quét ảnh riêng.
            let hienNutQuetNV = (cheDoDoanhThu == .realtime || dangXemEventNV)
            nutThemAnhMoi.isHidden = !hienNutQuetNV
            nutThemAnhMoi.setTitle(nil, for: .normal)
            nutThemAnhMoi.accessibilityLabel = dangXemEventNV
                ? "Nhập dữ liệu Nhân viên (Realtime)"
                : "Nhập dữ liệu Nhân viên (\(nhanCheDo))"
        } else {
            nutThemAnhMoi.isHidden = (cheDoDoanhThu == .luyKe)
            nutThemAnhMoi.setTitle(" Thêm ảnh Thi đua (\(nhanCheDo))", for: .normal)
        }

        bangThiDua.isHidden = !laThiDua
        bangThiDuaKhoangNgay.isHidden = !laTheoDoiDot
        bangNhanVien.isHidden = !laNhanVien || hienEventNV
        bangEventNhanVien.isHidden = !hienEventNV
        bangRealtimeThang.isHidden = !laBieuDo
        khungTonKho.isHidden = !laTonKho

        nutThemThuCong.isHidden = !laThiDua
        nutThemThuCong.setTitle(" Nhập/Mẫu", for: .normal)
    }

    func capNhatNoiDungMucMoRong(_ muc: MucMenuChinh) {
        let laTongKet = (muc == .xuatFileBaoCao)
        let laGuiBaoCao = (muc == .guiBaoCao)
        bieuTuongMucMoRong.isHidden = laTongKet || laGuiBaoCao
        nhanTieuDeMucMoRong.isHidden = laTongKet || laGuiBaoCao
        nhanMoTaMucMoRong.isHidden = laTongKet || laGuiBaoCao
        // Giữ nội dung đang sửa, trạng thái mở/ẩn và vị trí cuộn khi dữ liệu nền vừa đồng bộ.
        if laTongKet, theBaoCaoTongKet.superview === nganHanhDongMucMoRong {
            danhDauDaXemBaoCaoTongKet()
            capNhatGiaoDienTabTongKet()
            taiBaoCaoTongKetMoiNhatTuVPS()
            return
        }
        if laGuiBaoCao, bangGuiBaoCao.superview === nganHanhDongMucMoRong {
            bangGuiBaoCao.napDuLieu()
            return
        }
        let cfg = UIImage.SymbolConfiguration(pointSize: 34, weight: .bold)
        bieuTuongMucMoRong.image = UIImage(systemName: muc.bieuTuongSF, withConfiguration: cfg)
        nhanTieuDeMucMoRong.text = muc.tieuDe.uppercased()

        nganHanhDongMucMoRong.arrangedSubviews.forEach {
            nganHanhDongMucMoRong.removeArrangedSubview($0)
            $0.removeFromSuperview()
        }

        switch muc {
        case .guiBaoCao:
            nhanMoTaMucMoRong.text = nil
            nganHanhDongMucMoRong.addArrangedSubview(bangGuiBaoCao)
            bangGuiBaoCao.napDuLieu()

        case .lichDoSo:
            let ngayStr = TienIchNgay.hienThiNgay.string(from: ngayHienTai)
            nhanMoTaMucMoRong.text = "Quản lý lịch sử ngày đổ số và theo dõi tiến độ dữ liệu theo từng ngày trong tháng.\nNgày đang chọn: \(ngayStr)."
            nganHanhDongMucMoRong.addArrangedSubview(taoNutHanhDongMoRong("📅 Chọn ngày xem / đổ số báo cáo", action: #selector(moLichSuNgay)))
            nganHanhDongMucMoRong.addArrangedSubview(taoNutHanhDongMoRong("📈 Mở Biểu đồ & Tổng hợp Realtime tháng", action: #selector(moNhanhBieuDoTuMucMoRong)))

        case .xuatFileBaoCao:
            nhanMoTaMucMoRong.text = nil
            cauHinhTheBaoCaoTongKet()
            nganHanhDongMucMoRong.addArrangedSubview(theBaoCaoTongKet)
            danhDauDaXemBaoCaoTongKet()
            capNhatGiaoDienTabTongKet()
            taiBaoCaoTongKetMoiNhatTuVPS()

            let lbPhanXuatFile = UILabel()
            lbPhanXuatFile.text = "📎 XUẤT ẢNH & CÂU LỆNH TẠO FILE EXCEL / POWERPOINT"
            lbPhanXuatFile.font = .systemFont(ofSize: 12, weight: .heavy)
            lbPhanXuatFile.textColor = BangMauBCTD.chuPhu
            lbPhanXuatFile.numberOfLines = 0
            nganHanhDongMucMoRong.addArrangedSubview(lbPhanXuatFile)

            cauHinhKhuVucXuatFileBaoCao()
            nganHanhDongMucMoRong.addArrangedSubview(nutChonNoiDungXuatFile)
            nganHanhDongMucMoRong.addArrangedSubview(nutChonDinhDangFile)
            nganHanhDongMucMoRong.addArrangedSubview(oCauLenhXuatFile)
            nganHanhDongMucMoRong.addArrangedSubview(taoNutHanhDongMoRong("📋 Copy câu lệnh & Xuất ảnh dữ liệu", action: #selector(bamCopyVaXuatAnhTaoFile)))

        case .nhanVien:
            break

        case .ketNoi:
            let tk = DichVuDongBo.dungChung.tenDangNhap.isEmpty ? "Chưa đăng nhập" : DichVuDongBo.dungChung.tenDangNhap
            nhanMoTaMucMoRong.text = "Trạng thái kết nối đồng bộ đám mây trực tiếp qua Supabase & Cloudflare Bot.\nTài khoản hiện tại: \(tk)."
            nganHanhDongMucMoRong.addArrangedSubview(taoNutHanhDongMoRong("🔄 Đồng bộ dữ liệu đám mây ngay", action: #selector(dongBoDamMayTuMucMoRong)))

        default:
            nhanMoTaMucMoRong.text = "Mục \"\(muc.tieuDe)\" đã sẵn sàng phục vụ quản lý siêu thị."
            nganHanhDongMucMoRong.addArrangedSubview(taoNutHanhDongMoRong("📊 Quay lại Đổ số - Xem số", action: #selector(quayLaiDoSoXemSo)))
        }
    }

    func cauHinhTheBaoCaoTongKet() {
        guard !daKhoiTaoGiaoDienTongKet else { return }
        daKhoiTaoGiaoDienTongKet = true

        theBaoCaoTongKet.backgroundColor = BangMauBCTD.nenThe
        theBaoCaoTongKet.layer.cornerRadius = 14
        theBaoCaoTongKet.layer.borderWidth = 1.2
        theBaoCaoTongKet.layer.borderColor = BangMauBCTD.vienThe.cgColor
        theBaoCaoTongKet.clipsToBounds = true

        let khungHeader = UIView()
        khungHeader.backgroundColor = BangMauBCTD.nenMenuToi
        khungHeader.translatesAutoresizingMaskIntoConstraints = false
        theBaoCaoTongKet.addSubview(khungHeader)

        let vachVang = UIView()
        vachVang.backgroundColor = BangMauBCTD.vangChuDao
        vachVang.translatesAutoresizingMaskIntoConstraints = false
        khungHeader.addSubview(vachVang)

        lbTieuDeBaoCaoTongKet.text = "📊 BÁO CÁO TỔNG KẾT KINH DOANH THÁNG"
        lbTieuDeBaoCaoTongKet.font = .systemFont(ofSize: 14, weight: .heavy)
        lbTieuDeBaoCaoTongKet.textColor = BangMauBCTD.vangSang
        lbTieuDeBaoCaoTongKet.numberOfLines = 0
        lbTieuDeBaoCaoTongKet.translatesAutoresizingMaskIntoConstraints = false
        khungHeader.addSubview(lbTieuDeBaoCaoTongKet)

        let lbPhuDe = UILabel()
        lbPhuDe.text = "AI trên VPS tự động phân tích tổng quan tình hình kinh doanh từ đầu tháng đến hiện tại mỗi khi có dữ liệu mới."
        lbPhuDe.font = .systemFont(ofSize: 11.5, weight: .medium)
        lbPhuDe.textColor = BangMauBCTD.chuTrenNenToi.withAlphaComponent(0.92)
        lbPhuDe.numberOfLines = 0
        lbPhuDe.translatesAutoresizingMaskIntoConstraints = false
        khungHeader.addSubview(lbPhuDe)

        lbTrangThaiBaoCaoTongKet.font = .systemFont(ofSize: 12, weight: .semibold)
        lbTrangThaiBaoCaoTongKet.textColor = BangMauBCTD.xanhChuDaoDam
        lbTrangThaiBaoCaoTongKet.numberOfLines = 0

        vongQuayBaoCaoTongKet.hidesWhenStopped = true
        vongQuayBaoCaoTongKet.color = BangMauBCTD.xanhChuDao

        let hangTrangThai = UIStackView(arrangedSubviews: [vongQuayBaoCaoTongKet, lbTrangThaiBaoCaoTongKet])
        hangTrangThai.axis = .horizontal
        hangTrangThai.spacing = 6
        hangTrangThai.alignment = .center

        nutTaoBaoCaoTongKetNgay.setTitle("✨ Tạo báo cáo ngay", for: .normal)
        nutTaoBaoCaoTongKetNgay.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        nutTaoBaoCaoTongKetNgay.backgroundColor = BangMauBCTD.xanhChuDao
        nutTaoBaoCaoTongKetNgay.setTitleColor(.white, for: .normal)
        nutTaoBaoCaoTongKetNgay.layer.cornerRadius = 9
        nutTaoBaoCaoTongKetNgay.contentEdgeInsets = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
        nutTaoBaoCaoTongKetNgay.addTarget(self, action: #selector(bamTaoBaoCaoTongKetNgay), for: .touchUpInside)

        nutTaiBaoCaoTongKet.setTitle("⬇️ Tải về (PDF)", for: .normal)
        nutTaiBaoCaoTongKet.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        nutTaiBaoCaoTongKet.backgroundColor = BangMauBCTD.vangChuDao
        nutTaiBaoCaoTongKet.setTitleColor(UIColor(red: 0.07, green: 0.09, blue: 0.15, alpha: 1), for: .normal)
        nutTaiBaoCaoTongKet.layer.cornerRadius = 9
        nutTaiBaoCaoTongKet.contentEdgeInsets = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
        nutTaiBaoCaoTongKet.addTarget(self, action: #selector(bamTaiBaoCaoTongKet), for: .touchUpInside)

        nutSaoChepBaoCaoTongKet.setTitle("📋 Sao chép", for: .normal)
        nutSaoChepBaoCaoTongKet.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        nutSaoChepBaoCaoTongKet.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutSaoChepBaoCaoTongKet.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutSaoChepBaoCaoTongKet.layer.cornerRadius = 9
        nutSaoChepBaoCaoTongKet.layer.borderWidth = 1
        nutSaoChepBaoCaoTongKet.layer.borderColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.35).cgColor
        nutSaoChepBaoCaoTongKet.contentEdgeInsets = UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        nutSaoChepBaoCaoTongKet.addTarget(self, action: #selector(bamSaoChepBaoCaoTongKet), for: .touchUpInside)

        let hangNutPhu = UIStackView(arrangedSubviews: [nutTaiBaoCaoTongKet, nutSaoChepBaoCaoTongKet])
        hangNutPhu.axis = .horizontal
        hangNutPhu.spacing = 8
        hangNutPhu.distribution = .fillEqually

        tvNoiDungBaoCaoTongKet.isEditable = false
        tvNoiDungBaoCaoTongKet.isSelectable = true
        tvNoiDungBaoCaoTongKet.isScrollEnabled = false
        tvNoiDungBaoCaoTongKet.backgroundColor = BangMauBCTD.nenThePhu
        tvNoiDungBaoCaoTongKet.layer.cornerRadius = 10
        tvNoiDungBaoCaoTongKet.layer.borderWidth = 1
        tvNoiDungBaoCaoTongKet.layer.borderColor = BangMauBCTD.vienThe.cgColor
        tvNoiDungBaoCaoTongKet.textContainerInset = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        tvNoiDungBaoCaoTongKet.font = .systemFont(ofSize: 13.5, weight: .regular)
        tvNoiDungBaoCaoTongKet.textColor = BangMauBCTD.chuChinh

        let nganNoiDung = UIStackView(arrangedSubviews: [
            hangTrangThai,
            nutTaoBaoCaoTongKetNgay,
            hangNutPhu,
            tvNoiDungBaoCaoTongKet
        ])
        nganNoiDung.axis = .vertical
        nganNoiDung.spacing = 10
        nganNoiDung.translatesAutoresizingMaskIntoConstraints = false
        theBaoCaoTongKet.addSubview(nganNoiDung)

        NSLayoutConstraint.activate([
            khungHeader.topAnchor.constraint(equalTo: theBaoCaoTongKet.topAnchor),
            khungHeader.leadingAnchor.constraint(equalTo: theBaoCaoTongKet.leadingAnchor),
            khungHeader.trailingAnchor.constraint(equalTo: theBaoCaoTongKet.trailingAnchor),

            lbTieuDeBaoCaoTongKet.topAnchor.constraint(equalTo: khungHeader.topAnchor, constant: 12),
            lbTieuDeBaoCaoTongKet.leadingAnchor.constraint(equalTo: khungHeader.leadingAnchor, constant: 14),
            lbTieuDeBaoCaoTongKet.trailingAnchor.constraint(equalTo: khungHeader.trailingAnchor, constant: -14),

            lbPhuDe.topAnchor.constraint(equalTo: lbTieuDeBaoCaoTongKet.bottomAnchor, constant: 4),
            lbPhuDe.leadingAnchor.constraint(equalTo: khungHeader.leadingAnchor, constant: 14),
            lbPhuDe.trailingAnchor.constraint(equalTo: khungHeader.trailingAnchor, constant: -14),
            lbPhuDe.bottomAnchor.constraint(equalTo: khungHeader.bottomAnchor, constant: -12),

            vachVang.leadingAnchor.constraint(equalTo: khungHeader.leadingAnchor),
            vachVang.trailingAnchor.constraint(equalTo: khungHeader.trailingAnchor),
            vachVang.bottomAnchor.constraint(equalTo: khungHeader.bottomAnchor),
            vachVang.heightAnchor.constraint(equalToConstant: 3),

            nganNoiDung.topAnchor.constraint(equalTo: khungHeader.bottomAnchor, constant: 12),
            nganNoiDung.leadingAnchor.constraint(equalTo: theBaoCaoTongKet.leadingAnchor, constant: 12),
            nganNoiDung.trailingAnchor.constraint(equalTo: theBaoCaoTongKet.trailingAnchor, constant: -12),
            nganNoiDung.bottomAnchor.constraint(equalTo: theBaoCaoTongKet.bottomAnchor, constant: -14),

            tvNoiDungBaoCaoTongKet.heightAnchor.constraint(greaterThanOrEqualToConstant: 180)
        ])
    }

    func danhDauDaXemBaoCaoTongKet() {
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngayHienTai)
        let ngayStr = dl.khoaNgay.isEmpty ? TienIchNgay.khoa.string(from: ngayHienTai) : dl.khoaNgay
        if let cache = docCacheThuKyAI(ngayStr: ngayStr), cache["daXem"] != "1" {
            luuCacheThuKyAI(
                ngayStr: ngayStr,
                fingerprint: cache["fingerprint"] ?? "",
                noiDung: cache["noiDung"] ?? "",
                nguon: cache["nguon"] ?? "VPS AI",
                capNhatLuc: cache["capNhatLuc"] ?? "",
                daPopup: true,
                daXem: true
            )
        }
        if coBaoCaoThuKyAIMoiChuaXem {
            coBaoCaoThuKyAIMoiChuaXem = false
            capNhatThanhThongBao1DongTongQuan()
        }
    }

    func capNhatGiaoDienTabTongKet() {
        guard daKhoiTaoGiaoDienTongKet else { return }
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngayHienTai)
        let ngayStr = dl.khoaNgay.isEmpty ? TienIchNgay.khoa.string(from: ngayHienTai) : dl.khoaNgay
        let dfThang = DateFormatter()
        dfThang.locale = Locale(identifier: "vi_VN")
        dfThang.dateFormat = "MM/yyyy"
        let tenST = KhoDuLieu.dungChung.tenDonViHienThi(cho: dl)
        lbTieuDeBaoCaoTongKet.text = "📊 TỔNG KẾT KINH DOANH T\(dfThang.string(from: ngayHienTai))\(tenST.isEmpty ? "" : " · \(tenST.uppercased())")"

        if dangChayThuKyAI {
            vongQuayBaoCaoTongKet.startAnimating()
            nutTaoBaoCaoTongKetNgay.isEnabled = false
            nutTaoBaoCaoTongKetNgay.alpha = 0.65
            lbTrangThaiBaoCaoTongKet.text = "🖥️ VPS đang dùng AI viết báo cáo tổng kết từ đầu tháng đến hiện tại..."
        } else {
            vongQuayBaoCaoTongKet.stopAnimating()
            nutTaoBaoCaoTongKetNgay.isEnabled = true
            nutTaoBaoCaoTongKetNgay.alpha = 1.0
        }

        if let cache = docCacheThuKyAI(ngayStr: ngayStr),
           let noiDung = cache["noiDung"], !noiDung.isEmpty {
            let luc = cache["capNhatLuc"] ?? ""
            let nguon = cache["nguon"] ?? "VPS AI"
            if !dangChayThuKyAI {
                lbTrangThaiBaoCaoTongKet.text = "✅ Báo cáo mới nhất\(luc.isEmpty ? "" : " lúc \(luc)") · Nguồn: \(nguon)"
                lbTrangThaiBaoCaoTongKet.textColor = BangMauBCTD.xanhLaDam
            }
            tvNoiDungBaoCaoTongKet.attributedText = dinhDangVanBanBaoCaoTongKet(noiDung)
            nutTaiBaoCaoTongKet.isEnabled = true
            nutTaiBaoCaoTongKet.alpha = 1.0
            nutSaoChepBaoCaoTongKet.isEnabled = true
            nutSaoChepBaoCaoTongKet.alpha = 1.0
        } else {
            if !dangChayThuKyAI {
                lbTrangThaiBaoCaoTongKet.text = "Chưa có bài báo cáo tổng kết cho ngày này. Bấm \"Tạo báo cáo ngay\" để VPS AI viết báo cáo."
                lbTrangThaiBaoCaoTongKet.textColor = BangMauBCTD.chuPhu
            }
            tvNoiDungBaoCaoTongKet.attributedText = nil
            tvNoiDungBaoCaoTongKet.text = "📌 Khi có dữ liệu mới đổ lên hệ thống, VPS sẽ tự động dùng AI tổng hợp báo cáo kinh doanh từ đầu tháng đến hiện tại và báo số 1 bên cạnh mục Tổng kết.\n\nBạn cũng có thể bấm nút \"✨ Tạo báo cáo ngay\" ở trên để tạo bài tổng kết mới bất cứ lúc nào."
            tvNoiDungBaoCaoTongKet.textColor = BangMauBCTD.chuPhu
            nutTaiBaoCaoTongKet.isEnabled = false
            nutTaiBaoCaoTongKet.alpha = 0.5
            nutSaoChepBaoCaoTongKet.isEnabled = false
            nutSaoChepBaoCaoTongKet.alpha = 0.5
        }
    }

    func taiBaoCaoTongKetMoiNhatTuVPS() {
        guard DichVuDongBo.dungChung.daDangNhap else { return }
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngayHienTai)
        let ngayStr = dl.khoaNgay.isEmpty ? TienIchNgay.khoa.string(from: ngayHienTai) : dl.khoaNgay
        let sid = BoNhoSieuThiDMX.idDangChon
        DichVuDongBo.dungChung.layBaoCaoAIMoiNhatTuVPS(sieuThiId: sid, ngay: ngayStr) { [weak self] latestDone, activeJob in
            guard let self else { return }
            if let active = activeJob, active.status == "pending" || active.status == "processing" {
                self.dangChayThuKyAI = true
                self.idJobThuKyAIDangCho = active.id
                self.batDauThamDoBaoCaoAIVPS()
                self.capNhatGiaoDienTabTongKet()
                return
            }
            if let done = latestDone, let noiDung = done.noiDung, !noiDung.isEmpty {
                let fp = self.taoDauVanTayDuLieuThuKyAI(dl: dl)
                let dfGio = DateFormatter()
                dfGio.locale = Locale(identifier: "vi_VN")
                dfGio.dateFormat = "HH:mm dd/MM"
                let luc = dfGio.string(from: Date())
                let nguon = (done.nguon?.isEmpty == false) ? done.nguon! : "VPS AI"
                let daXem = (self.mucMenuChinh == .xuatFileBaoCao)
                self.luuCacheThuKyAI(
                    ngayStr: ngayStr,
                    fingerprint: fp,
                    noiDung: noiDung,
                    nguon: nguon,
                    capNhatLuc: luc,
                    daPopup: true,
                    daXem: daXem
                )
                self.capNhatGiaoDienTabTongKet()
            }
        }
    }

    private func dinhDangVanBanBaoCaoTongKet(_ text: String) -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 4.5
        paragraph.paragraphSpacing = 6
        let baseAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 13.5, weight: .regular),
            .foregroundColor: BangMauBCTD.chuChinh,
            .paragraphStyle: paragraph
        ]
        let headingAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 14.5, weight: .heavy),
            .foregroundColor: BangMauBCTD.xanhChuDaoDam,
            .paragraphStyle: paragraph
        ]
        let result = NSMutableAttributedString()
        let lines = text.components(separatedBy: "\n")
        for (idx, raw) in lines.enumerated() {
            let line = raw.replacingOccurrences(of: "**", with: "")
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            let isHeading = trimmed.hasPrefix("#") || trimmed.hasPrefix("1.") || trimmed.hasPrefix("2.") || trimmed.hasPrefix("3.") || trimmed.hasPrefix("4.") || trimmed.hasPrefix("5.") || trimmed.hasPrefix("📊") || trimmed.hasPrefix("🏆") || trimmed.hasPrefix("🎯") || trimmed.hasPrefix("⚠️") || trimmed.hasPrefix("🔥")
            let cleanLine = trimmed.hasPrefix("#") ? trimmed.drop(while: { $0 == "#" || $0 == " " }).description : line
            result.append(NSAttributedString(string: cleanLine + (idx < lines.count - 1 ? "\n" : ""), attributes: isHeading ? headingAttrs : baseAttrs))
        }
        return result
    }

    @objc func bamTaoBaoCaoTongKetNgay() {
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngayHienTai)
        chayPhanTichThuKyAI(dl: dl, epChayLai: true)
    }

    @objc func bamSaoChepBaoCaoTongKet() {
        let noiDung = (tvNoiDungBaoCaoTongKet.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !noiDung.isEmpty else { return }
        UIPasteboard.general.string = noiDung
        hienHopThongBaoDMX(tieuDe: "✅ Đã sao chép", noiDung: "Đã sao chép toàn bộ báo cáo Tổng kết vào clipboard.", nutDong: "Đóng")
    }

    @objc func bamTaiBaoCaoTongKet() {
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngayHienTai)
        let ngayStr = dl.khoaNgay.isEmpty ? TienIchNgay.khoa.string(from: ngayHienTai) : dl.khoaNgay
        let noiDung = (docCacheThuKyAI(ngayStr: ngayStr)?["noiDung"] ?? tvNoiDungBaoCaoTongKet.text ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !noiDung.isEmpty else {
            hienHopThongBaoDMX(tieuDe: "Chưa có báo cáo", noiDung: "Hãy bấm \"Tạo báo cáo ngay\" trước khi tải về.", nutDong: "Đóng")
            return
        }

        let tenST = KhoDuLieu.dungChung.tenDonViHienThi(cho: dl)
        let ngayHienThi = TienIchNgay.hienThiNgay.string(from: ngayHienTai)
        let pageRect = CGRect(x: 0, y: 0, width: 595.2, height: 841.8) // A4
        let margin: CGFloat = 36
        let contentWidth = pageRect.width - margin * 2
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)

        let cleanText = noiDung.replacingOccurrences(of: "**", with: "")
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 4.5
        paragraph.paragraphSpacing = 6
        let bodyAttr = NSAttributedString(
            string: cleanText,
            attributes: [
                .font: UIFont.systemFont(ofSize: 11.5, weight: .regular),
                .foregroundColor: UIColor(red: 0.08, green: 0.12, blue: 0.20, alpha: 1),
                .paragraphStyle: paragraph
            ]
        )

        let pdfData = renderer.pdfData { ctx in
            let framesetter = CTFramesetterCreateWithAttributedString(bodyAttr)
            var currentRange = CFRange(location: 0, length: 0)
            var pageIndex = 0
            while currentRange.location < bodyAttr.length {
                ctx.beginPage()
                var topY = margin
                if pageIndex == 0 {
                    let headerRect = CGRect(x: margin, y: margin, width: contentWidth, height: 58)
                    UIColor(red: 0.05, green: 0.23, blue: 0.48, alpha: 1).setFill()
                    UIBezierPath(roundedRect: headerRect, cornerRadius: 8).fill()
                    UIColor(red: 1.0, green: 0.84, blue: 0.10, alpha: 1).setFill()
                    UIBezierPath(rect: CGRect(x: margin, y: headerRect.maxY - 3, width: contentWidth, height: 3)).fill()

                    let titleStr = "BÁO CÁO TỔNG KẾT KINH DOANH THÁNG" as NSString
                    titleStr.draw(
                        in: CGRect(x: margin + 14, y: margin + 10, width: contentWidth - 28, height: 22),
                        withAttributes: [
                            .font: UIFont.systemFont(ofSize: 15, weight: .heavy),
                            .foregroundColor: UIColor(red: 1.0, green: 0.88, blue: 0.22, alpha: 1)
                        ]
                    )
                    let subStr = "\(tenST.isEmpty ? "Siêu thị ĐMX" : tenST)  •  Tính đến ngày \(ngayHienThi)" as NSString
                    subStr.draw(
                        in: CGRect(x: margin + 14, y: margin + 34, width: contentWidth - 28, height: 18),
                        withAttributes: [
                            .font: UIFont.systemFont(ofSize: 10.5, weight: .semibold),
                            .foregroundColor: UIColor.white
                        ]
                    )
                    topY = headerRect.maxY + 18
                }

                let textBox = CGRect(x: margin, y: topY, width: contentWidth, height: pageRect.height - topY - margin)
                let cgCtx = ctx.cgContext
                cgCtx.saveGState()
                cgCtx.textMatrix = .identity
                cgCtx.translateBy(x: 0, y: pageRect.height)
                cgCtx.scaleBy(x: 1.0, y: -1.0)
                let flippedRect = CGRect(
                    x: textBox.minX,
                    y: pageRect.height - textBox.maxY,
                    width: textBox.width,
                    height: textBox.height
                )
                let path = CGPath(rect: flippedRect, transform: nil)
                let frame = CTFramesetterCreateFrame(framesetter, currentRange, path, nil)
                CTFrameDraw(frame, cgCtx)
                cgCtx.restoreGState()

                let visibleRange = CTFrameGetVisibleStringRange(frame)
                if visibleRange.length <= 0 { break }
                currentRange = CFRange(location: visibleRange.location + visibleRange.length, length: 0)
                pageIndex += 1
            }
        }

        let tenFile = "TongKet_KinhDoanh_\(ngayStr).pdf"
        let urlTam = FileManager.default.temporaryDirectory.appendingPathComponent(tenFile)
        do {
            try pdfData.write(to: urlTam, options: .atomic)
            chiaSe([urlTam])
        } catch {
            hienHopThongBaoDMX(tieuDe: "Lỗi tạo file", noiDung: error.localizedDescription, nutDong: "Đóng")
        }
    }

    func taoNutHanhDongMoRong(_ tieuDe: String, action: Selector) -> UIButton {
        let nut = UIButton(type: .system)
        nut.setTitle(tieuDe, for: .normal)
        nut.titleLabel?.font = .systemFont(ofSize: 14, weight: .bold)
        nut.titleLabel?.numberOfLines = 0
        nut.titleLabel?.lineBreakMode = .byWordWrapping
        nut.titleLabel?.textAlignment = .center
        nut.titleLabel?.adjustsFontSizeToFitWidth = false
        nut.backgroundColor = BangMauBCTD.xanhChuDao
        nut.tintColor = .white
        nut.setTitleColor(.white, for: .normal)
        nut.layer.cornerRadius = 10
        nut.contentEdgeInsets = UIEdgeInsets(top: 11, left: 14, bottom: 11, right: 14)
        nut.addTarget(self, action: action, for: .touchUpInside)
        return nut
    }

    func cauHinhKhuVucXuatFileBaoCao() {
        func cauHinhCombo(_ nut: UIButton) {
            nut.titleLabel?.font = .systemFont(ofSize: 14, weight: .bold)
            nut.titleLabel?.numberOfLines = 0
            nut.contentHorizontalAlignment = .left
            nut.backgroundColor = BangMauBCTD.nenThePhu
            nut.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
            nut.layer.cornerRadius = 10
            nut.layer.borderWidth = 1
            nut.layer.borderColor = BangMauBCTD.vienDam.cgColor
            nut.contentEdgeInsets = UIEdgeInsets(top: 11, left: 12, bottom: 11, right: 12)
            nut.showsMenuAsPrimaryAction = true
        }
        cauHinhCombo(nutChonNoiDungXuatFile)
        cauHinhCombo(nutChonDinhDangFile)

        let cacNoiDung = LoaiBaoCaoXuatAnh.allCases.map { loai in
            UIAction(title: loai.tieuDeNgan, state: loai == noiDungXuatFileDangChon ? .on : .off) { [weak self] _ in
                self?.noiDungXuatFileDangChon = loai
                self?.cauHinhKhuVucXuatFileBaoCao()
            }
        }
        nutChonNoiDungXuatFile.menu = UIMenu(title: "Nội dung xuất báo cáo", children: cacNoiDung)
        nutChonNoiDungXuatFile.setTitle("Nội dung: \(noiDungXuatFileDangChon.tieuDeNgan) ▾", for: .normal)

        let cacDinhDang = DinhDangFileBaoCao.allCases.map { dinhDang in
            UIAction(title: dinhDang.rawValue, state: dinhDang == dinhDangFileDangChon ? .on : .off) { [weak self] _ in
                self?.dinhDangFileDangChon = dinhDang
                self?.cauHinhKhuVucXuatFileBaoCao()
            }
        }
        nutChonDinhDangFile.menu = UIMenu(title: "Loại file cần tạo", children: cacDinhDang)
        nutChonDinhDangFile.setTitle("Loại file: \(dinhDangFileDangChon.rawValue) ▾", for: .normal)

        oCauLenhXuatFile.font = .systemFont(ofSize: 13.5)
        oCauLenhXuatFile.textColor = BangMauBCTD.chuChinh
        oCauLenhXuatFile.backgroundColor = BangMauBCTD.nenThePhu
        oCauLenhXuatFile.layer.cornerRadius = 10
        oCauLenhXuatFile.layer.borderWidth = 1
        oCauLenhXuatFile.layer.borderColor = BangMauBCTD.vienDam.cgColor
        oCauLenhXuatFile.isScrollEnabled = false
        oCauLenhXuatFile.delegate = self
        if oCauLenhXuatFile.inputAccessoryView == nil {
            let thanh = UIToolbar()
            thanh.sizeToFit()
            thanh.items = [
                UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil),
                UIBarButtonItem(title: "Xong", style: .done, target: self, action: #selector(anBanPhimXuatFile))
            ]
            oCauLenhXuatFile.inputAccessoryView = thanh
        }
        if rangBuocCaoOCauLenhXuatFile == nil {
            let rangBuoc = oCauLenhXuatFile.heightAnchor.constraint(greaterThanOrEqualToConstant: 150)
            rangBuoc.isActive = true
            rangBuocCaoOCauLenhXuatFile = rangBuoc
        }
        oCauLenhXuatFile.text = taoCauLenhXuatFile()
    }

    func taoCauLenhXuatFile() -> String {
        let yeuCauDinhDang: String
        switch dinhDangFileDangChon {
        case .excel:
            yeuCauDinhDang = "Hãy tạo file Excel (.xlsx) có bảng dữ liệu rõ ràng, định dạng số/phần trăm đúng, bộ lọc, tổng hợp và biểu đồ phù hợp."
        case .powerPoint:
            yeuCauDinhDang = "Hãy tạo file PowerPoint (.pptx) trình bày chuyên nghiệp, chữ dễ đọc, có bảng hoặc biểu đồ phù hợp và trang kết luận hành động."
        }
        return """
        Tôi gửi kèm một ảnh báo cáo: \(noiDungXuatFileDangChon.tieuDeNgan).
        \(yeuCauDinhDang)
        Hãy đọc toàn bộ số liệu trực tiếp từ ảnh, giữ nguyên tên ngành hàng/nhân viên, số âm, số 0, số thập phân và phần trăm. Không tự bịa hoặc thay đổi số liệu. Nếu ô nào không đọc rõ, hãy đánh dấu cần kiểm tra thay vì suy đoán. Khi hoàn tất, cung cấp file \(dinhDangFileDangChon.rawValue) để tải xuống.
        """
    }

    @objc func bamCopyVaXuatAnhTaoFile() {
        anBanPhimXuatFile()
        let cauLenh = oCauLenhXuatFile.text.trimmingCharacters(in: .whitespacesAndNewlines)
        UIPasteboard.general.string = cauLenh.isEmpty ? taoCauLenhXuatFile() : cauLenh
        guard let anh = taoAnhTheoLoaiBaoCao(noiDungXuatFileDangChon) else {
            let tb = UIAlertController(title: "Chưa xuất được ảnh", message: "Không có đủ dữ liệu để tạo ảnh đã chọn. Câu lệnh vẫn được copy vào clipboard.", preferredStyle: .alert)
            tb.addAction(UIAlertAction(title: "Đóng", style: .default))
            present(tb, animated: true)
            return
        }
        chiaSe([anh])
    }

    @objc func moNhanhBieuDoTuMucMoRong() {
        mucMenuChinh = .doSoXemSo
        mucConDoSo = .xemSo
        tabXemSo = .bieuDo
        napDuLieu()
    }

    @objc func moNhanVienTuMenu() {
        mucMenuChinh = .doSoXemSo
        mucConDoSo = .xemSo
        tabXemSo = .nhanVien
        napDuLieu()
    }

    @objc func moSucKhoeNhanVienTuMenu() {
        mucMenuChinh = .doSoXemSo
        mucConDoSo = .xemSo
        tabXemSo = .bieuDo
        napDuLieu()
        bangRealtimeThang.hienThiRieng(.sucKhoeNhanVien)
    }

    /// Mở mục Báo cáo & Phân tích AI Gemini
    @objc func moBanTin() {
        mucMenuChinh = .baoCao
        napDuLieu()
    }

    func taoAnhBangChoBanTin(khung: KhungBanTin, soLieu: SoLieuBanTin) -> [UIImage] {
        let anh: UIImage?
        switch khung {
        case .dauCa:
            guard soLieu.coSoLieuLuyKe else { return [] }
            anh = bangThiDua.taoAnhBaoCao(
                ngay: soLieu.ngay,
                doanhThu: doanhThuHienThi(soLieu.luyKe, cheDo: .luyKe),
                danhSach: soLieu.dsLuyKe,
                cheDoDoanhThu: .luyKe,
                xemDuKien: true,
                thongTinDonVi: soLieu.tenDonVi,
                capNhatLuc: soLieu.capNhatLuc
            )
        case .hienTai, .ketCa:
            if soLieu.coSoLieuHomNay {
                anh = bangThiDua.taoAnhBaoCao(
                    ngay: soLieu.ngay,
                    doanhThu: doanhThuHienThi(soLieu.homNay, cheDo: .realtime),
                    danhSach: soLieu.dsHomNay,
                    cheDoDoanhThu: .realtime,
                    xemDuKien: false,
                    thongTinDonVi: soLieu.tenDonVi,
                    capNhatLuc: soLieu.capNhatLuc
                )
            } else if soLieu.coSoLieuLuyKe {
                anh = bangThiDua.taoAnhBaoCao(
                    ngay: soLieu.ngay,
                    doanhThu: doanhThuHienThi(soLieu.luyKe, cheDo: .luyKe),
                    danhSach: soLieu.dsLuyKe,
                    cheDoDoanhThu: .luyKe,
                    xemDuKien: false,
                    thongTinDonVi: soLieu.tenDonVi,
                    capNhatLuc: soLieu.capNhatLuc
                )
            } else {
                anh = nil
            }
        }
        if let anh = anh { return [anh] }
        return []
    }

    @objc func moNhanhChiaTarget() {
        navigationController?.pushViewController(ManHinhChiaTarget(ngay: ngayHienTai), animated: true)
    }

    @objc func moNhanhQuanLyNV() {
        navigationController?.pushViewController(ManHinhQuanLyNhanVien(), animated: true)
    }

    @objc func dongBoDamMayTuMucMoRong() {
        DichVuDongBo.dungChung.taiDuLieu()
    }

    @objc func quayLaiDoSoXemSo() {
        mucMenuChinh = .doSoXemSo
        mucConDoSo = .xemSo
        napDuLieu()
    }
}
