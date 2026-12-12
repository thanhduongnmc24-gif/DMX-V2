import UIKit
import PhotosUI
import UniformTypeIdentifiers
import ImageIO

extension ManHinhChinh {
    // MARK: - Mục con 2: Giao diện "2. Nhập số" (Nhập tất cả Lũy kế & Nhập tất cả Realtime + Nhập từng phần)

    func taoKhungNhapSo() {
        khungNhapSo.backgroundColor = BangMauBCTD.nenTrang
        khungNhapSo.isHidden = true

        let cuon = UIScrollView()
        cuon.alwaysBounceVertical = true
        cuon.translatesAutoresizingMaskIntoConstraints = false
        khungNhapSo.addSubview(cuon)

        let ngan = UIStackView()
        ngan.axis = .vertical
        ngan.spacing = 12
        ngan.translatesAutoresizingMaskIntoConstraints = false
        cuon.addSubview(ngan)

        NSLayoutConstraint.activate([
            cuon.topAnchor.constraint(equalTo: khungNhapSo.topAnchor),
            cuon.leadingAnchor.constraint(equalTo: khungNhapSo.leadingAnchor),
            cuon.trailingAnchor.constraint(equalTo: khungNhapSo.trailingAnchor),
            cuon.bottomAnchor.constraint(equalTo: khungNhapSo.bottomAnchor),

            ngan.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor, constant: 8),
            ngan.leadingAnchor.constraint(equalTo: cuon.frameLayoutGuide.leadingAnchor, constant: 10),
            ngan.trailingAnchor.constraint(equalTo: cuon.frameLayoutGuide.trailingAnchor, constant: -10),
            ngan.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor, constant: -24)
        ])

        // Thẻ trạng thái dữ liệu đã nhập
        let theTrangThai = UIView()
        theTrangThai.backgroundColor = BangMauBCTD.nenThe
        theTrangThai.layer.cornerRadius = 12
        theTrangThai.layer.borderWidth = 1
        theTrangThai.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor

        nhanTrangThaiNhapSo.font = .systemFont(ofSize: 13.0, weight: .semibold)
        nhanTrangThaiNhapSo.textColor = BangMauBCTD.chuChinh
        nhanTrangThaiNhapSo.numberOfLines = 0
        nhanTrangThaiNhapSo.lineBreakMode = .byWordWrapping
        nhanTrangThaiNhapSo.adjustsFontSizeToFitWidth = false
        nhanTrangThaiNhapSo.translatesAutoresizingMaskIntoConstraints = false
        theTrangThai.addSubview(nhanTrangThaiNhapSo)

        NSLayoutConstraint.activate([
            nhanTrangThaiNhapSo.topAnchor.constraint(equalTo: theTrangThai.topAnchor, constant: 12),
            nhanTrangThaiNhapSo.leadingAnchor.constraint(equalTo: theTrangThai.leadingAnchor, constant: 12),
            nhanTrangThaiNhapSo.trailingAnchor.constraint(equalTo: theTrangThai.trailingAnchor, constant: -12),
            nhanTrangThaiNhapSo.bottomAnchor.constraint(equalTo: theTrangThai.bottomAnchor, constant: -12)
        ])
        ngan.addArrangedSubview(theTrangThai)

        // 2 Nút lớn: NHẬP TẤT CẢ LŨY KẾ & NHẬP TẤT CẢ REALTIME
        let nutNhapAllLK = taoNutLonNhapSo(
            tieuDe: "📥 NHẬP TẤT CẢ LŨY KẾ (Chọn nhiều ảnh 1 lần)",
            moTa: "Tự động đọc & phân loại: Doanh thu Lũy kế + Thi đua ngành hàng Lũy kế + 3 ảnh Ma trận Thi đua Nhân viên Lũy kế (+ Sức khỏe NV)",
            mauNen: BangMauBCTD.xanhChuDao,
            mauChu: .white,
            action: #selector(bamNhapTatCaLuyKe)
        )
        let nutNhapAllRT = taoNutLonNhapSo(
            tieuDe: "⚡ NHẬP TẤT CẢ REALTIME (Chọn nhiều ảnh 1 lần)",
            moTa: "Tự động đọc & phân loại: Doanh thu Realtime + Thi đua ngành hàng Realtime + Bảng Doanh thu NV Realtime",
            mauNen: BangMauBCTD.xanhDatVach,
            mauChu: .white,
            action: #selector(bamNhapTatCaRealtime)
        )
        ngan.addArrangedSubview(nutNhapAllLK)
        ngan.addArrangedSubview(nutNhapAllRT)

        // Khung nhập từng phần Lũy kế
        let theLK = taoKhungNhapTungPhan(
            tieuDe: "📊 NHẬP / SỬA TỪNG PHẦN — LŨY KẾ THÁNG",
            cacNut: [
                ("📷 Quét ảnh Doanh thu Lũy kế (Quy đổi)", #selector(bamQuetDoanhThuLK)),
                ("✏️ Nhập / Sửa tay số liệu Doanh thu Lũy kế", #selector(bamSuaTayDoanhThuLK)),
                ("📋 Quét ảnh Bảng Thi đua Ngành hàng Lũy kế", #selector(bamQuetThiDuaLK)),
                ("📁 Nhập ảnh Thi đua Lũy kế từ Tệp (Files)", #selector(bamNhapTepThiDuaLK)),
                ("💰 Quét ảnh Bảng Doanh thu Nhân viên Lũy kế", #selector(bamQuetDoanhThuNVLK)),
                ("⏱️ Quét ảnh Bảng Giờ công Nhân viên Lũy kế", #selector(bamQuetGioCongNVLK)),
                ("👥 Quét ảnh Bảng Thi đua Nhân viên Lũy kế", #selector(bamQuetThiDuaNVLK)),
                ("📁 Nhập ảnh Thi đua Nhân viên Lũy kế từ Tệp (Files)", #selector(bamNhapTepThiDuaNVLK))
            ]
        )
        ngan.addArrangedSubview(theLK)

        // Khung nhập từng phần Realtime (Realtime nhân viên chỉ có Doanh thu, không có Thi đua)
        let theRT = taoKhungNhapTungPhan(
            tieuDe: "⚡ NHẬP / SỬA TỪNG PHẦN — REALTIME HÔM NAY",
            cacNut: [
                ("📷 Quét ảnh Doanh thu Realtime (Quy đổi)", #selector(bamQuetDoanhThuRT)),
                ("✏️ Nhập / Sửa tay số liệu Doanh thu Realtime", #selector(bamSuaTayDoanhThuRT)),
                ("📋 Quét ảnh Bảng Thi đua Ngành hàng Realtime", #selector(bamQuetThiDuaRT)),
                ("👥 Quét ảnh Bảng Doanh thu Nhân viên Realtime", #selector(bamQuetDoanhThuNVRT))
            ]
        )
        ngan.addArrangedSubview(theRT)
    }

    func taoNutLonNhapSo(
        tieuDe: String,
        moTa: String,
        mauNen: UIColor,
        mauChu: UIColor,
        action: Selector
    ) -> UIControl {
        let the = UIControl()
        the.backgroundColor = mauNen
        the.layer.cornerRadius = 14
        the.addTarget(self, action: action, for: .touchUpInside)

        let lbTieuDe = UILabel()
        lbTieuDe.text = tieuDe
        lbTieuDe.font = .systemFont(ofSize: 15.5, weight: .heavy)
        lbTieuDe.textColor = mauChu
        lbTieuDe.numberOfLines = 0
        lbTieuDe.lineBreakMode = .byWordWrapping
        lbTieuDe.adjustsFontSizeToFitWidth = false
        lbTieuDe.isUserInteractionEnabled = false

        let lbMoTa = UILabel()
        lbMoTa.text = moTa
        lbMoTa.font = .systemFont(ofSize: 12.5, weight: .medium)
        lbMoTa.textColor = mauChu.withAlphaComponent(0.92)
        lbMoTa.numberOfLines = 0
        lbMoTa.lineBreakMode = .byWordWrapping
        lbMoTa.adjustsFontSizeToFitWidth = false
        lbMoTa.isUserInteractionEnabled = false

        let ngan = UIStackView(arrangedSubviews: [lbTieuDe, lbMoTa])
        ngan.axis = .vertical
        ngan.spacing = 4
        ngan.isUserInteractionEnabled = false
        ngan.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(ngan)

        NSLayoutConstraint.activate([
            ngan.topAnchor.constraint(equalTo: the.topAnchor, constant: 14),
            ngan.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 14),
            ngan.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -14),
            ngan.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -14)
        ])
        return the
    }

    func taoKhungNhapTungPhan(tieuDe: String, cacNut: [(String, Selector)]) -> UIView {
        let khung = UIView()
        khung.backgroundColor = BangMauBCTD.nenThe
        khung.layer.cornerRadius = 12
        khung.layer.borderWidth = 1
        khung.layer.borderColor = BangMauBCTD.vienThe.cgColor

        let lb = UILabel()
        lb.text = tieuDe
        lb.font = .systemFont(ofSize: 12.5, weight: .heavy)
        lb.textColor = BangMauBCTD.xanhChuDaoDam
        lb.numberOfLines = 0
        lb.lineBreakMode = .byWordWrapping
        lb.adjustsFontSizeToFitWidth = false

        let ngan = UIStackView(arrangedSubviews: [lb])
        ngan.axis = .vertical
        ngan.spacing = 8
        ngan.translatesAutoresizingMaskIntoConstraints = false
        khung.addSubview(ngan)

        for (ten, sel) in cacNut {
            let nut = UIButton(type: .system)
            nut.setTitle(ten + " ▸", for: .normal)
            nut.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .bold)
            nut.titleLabel?.numberOfLines = 1
            nut.titleLabel?.lineBreakMode = .byTruncatingTail
            nut.titleLabel?.textAlignment = .left
            nut.titleLabel?.adjustsFontSizeToFitWidth = true
            nut.titleLabel?.minimumScaleFactor = 0.75
            nut.contentHorizontalAlignment = .left
            nut.backgroundColor = BangMauBCTD.nenHeaderPhu
            nut.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
            nut.layer.cornerRadius = 9
            nut.layer.borderWidth = 1
            nut.layer.borderColor = BangMauBCTD.vienThe.cgColor
            nut.contentEdgeInsets = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
            nut.addTarget(self, action: sel, for: .touchUpInside)
            ngan.addArrangedSubview(nut)
        }

        NSLayoutConstraint.activate([
            ngan.topAnchor.constraint(equalTo: khung.topAnchor, constant: 12),
            ngan.leadingAnchor.constraint(equalTo: khung.leadingAnchor, constant: 12),
            ngan.trailingAnchor.constraint(equalTo: khung.trailingAnchor, constant: -12),
            ngan.bottomAnchor.constraint(equalTo: khung.bottomAnchor, constant: -12)
        ])
        return khung
    }

    @objc func bamNhapTatCaLuyKe() {
        cheDoDoanhThu = .luyKe
        moChonAnh(cheDo: .tatCaAnhTheoTab(.luyKe), gioiHan: 0)
    }

    @objc func bamNhapTatCaRealtime() {
        cheDoDoanhThu = .realtime
        moChonAnh(cheDo: .tatCaAnhTheoTab(.realtime), gioiHan: 0)
    }

    @objc func bamQuetDoanhThuLK() {
        cheDoDoanhThu = .luyKe
        moChonAnh(cheDo: .doanhThu(.luyKe), gioiHan: 2)
    }

    @objc func bamSuaTayDoanhThuLK() {
        cheDoDoanhThu = .luyKe
        moHopThoaiNhapDoanhThu()
    }

    @objc func bamQuetThiDuaLK() {
        cheDoDoanhThu = .luyKe
        moHuongDanQuetAnhThiDua(cheDo: .luyKe)
    }

    @objc func bamNhapTepThiDuaLK() {
        cheDoDoanhThu = .luyKe
        thayTheBangThiDuaKhiQuet = true
        moChonTepAnh(cheDo: .thiDua(.luyKe), gioiHan: 0)
    }

    @objc func bamQuetDoanhThuNVLK() {
        cheDoDoanhThu = .luyKe
        moChonAnh(cheDo: .doanhThuNhanVien(.luyKe), gioiHan: 0)
    }

    @objc func bamQuetGioCongNVLK() {
        cheDoDoanhThu = .luyKe
        moChonAnh(cheDo: .gioCongNhanVien(.luyKe), gioiHan: 0)
    }

    @objc func bamQuetThiDuaNVLK() {
        cheDoDoanhThu = .luyKe
        moChonAnh(cheDo: .thiDuaNhanVien(.luyKe), gioiHan: 0)
    }

    @objc func bamNhapTepThiDuaNVLK() {
        cheDoDoanhThu = .luyKe
        moChonTepAnh(cheDo: .thiDuaNhanVien(.luyKe), gioiHan: 0)
    }

    @objc func bamQuetDoanhThuRT() {
        cheDoDoanhThu = .realtime
        moChonAnh(cheDo: .doanhThu(.realtime), gioiHan: 2)
    }

    @objc func bamSuaTayDoanhThuRT() {
        cheDoDoanhThu = .realtime
        moHopThoaiNhapDoanhThu()
    }

    @objc func bamQuetThiDuaRT() {
        cheDoDoanhThu = .realtime
        moHuongDanQuetAnhThiDua(cheDo: .realtime)
    }

    @objc func bamQuetDoanhThuNVRT() {
        cheDoDoanhThu = .realtime
        moChonAnh(cheDo: .doanhThuNhanVien(.realtime), gioiHan: 0)
    }

    @objc func bamQuetThiDuaNVRT() {
        cheDoDoanhThu = .realtime
        moChonAnh(cheDo: .thiDuaNhanVien(.realtime), gioiHan: 0)
    }

    // MARK: - Mục con 3: Giao diện "3. Xuất ảnh" (Chọn loại ảnh -> Ô Text báo cáo -> Nút Xuất ảnh thật & Copy gửi LINE + Excel/PowerPoint)

    func taoKhungXuatAnh() {
        khungXuatAnh.backgroundColor = BangMauBCTD.nenTrang
        khungXuatAnh.isHidden = true

        let cuon = UIScrollView()
        cuon.alwaysBounceVertical = true
        cuon.keyboardDismissMode = .interactive
        cuon.translatesAutoresizingMaskIntoConstraints = false
        khungXuatAnh.addSubview(cuon)

        let ngan = UIStackView()
        ngan.axis = .vertical
        ngan.spacing = 12
        ngan.translatesAutoresizingMaskIntoConstraints = false
        cuon.addSubview(ngan)

        NSLayoutConstraint.activate([
            cuon.topAnchor.constraint(equalTo: khungXuatAnh.topAnchor),
            cuon.leadingAnchor.constraint(equalTo: khungXuatAnh.leadingAnchor),
            cuon.trailingAnchor.constraint(equalTo: khungXuatAnh.trailingAnchor),
            cuon.bottomAnchor.constraint(equalTo: khungXuatAnh.bottomAnchor),

            ngan.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor, constant: 8),
            ngan.leadingAnchor.constraint(equalTo: cuon.frameLayoutGuide.leadingAnchor, constant: 10),
            ngan.trailingAnchor.constraint(equalTo: cuon.frameLayoutGuide.trailingAnchor, constant: -10),
            ngan.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor, constant: -28)
        ])

        // BƯỚC 1: Chọn tùy chọn xuất ảnh gì
        let theChonLoai = UIView()
        theChonLoai.backgroundColor = BangMauBCTD.nenThe
        theChonLoai.layer.cornerRadius = 14
        theChonLoai.layer.borderWidth = 1
        theChonLoai.layer.borderColor = BangMauBCTD.vienThe.cgColor

        let lbBuoc1 = UILabel()
        lbBuoc1.text = "BƯỚC 1 · CHỌN LOẠI BÁO CÁO MUỐN XUẤT ẢNH (Ấn chọn để tạo nội dung chữ bên dưới)"
        lbBuoc1.font = .systemFont(ofSize: 12.5, weight: .heavy)
        lbBuoc1.textColor = BangMauBCTD.mauChuTieuDePhanTich
        lbBuoc1.numberOfLines = 0
        lbBuoc1.lineBreakMode = .byWordWrapping
        lbBuoc1.adjustsFontSizeToFitWidth = false

        let nganLuoiLoai = UIStackView()
        nganLuoiLoai.axis = .vertical
        nganLuoiLoai.spacing = 8
        nganLuoiLoai.translatesAutoresizingMaskIntoConstraints = false
        theChonLoai.addSubview(nganLuoiLoai)

        cacNutLoaiXuatAnh.removeAll()
        let tatCaLoai = LoaiBaoCaoXuatAnh.allCases
        for loai in tatCaLoai {
            let nut = UIButton(type: .custom)
            nut.tag = loai.rawValue
            nut.setTitle(loai.tieuDeNgan, for: .normal)
            nut.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .bold)
            nut.titleLabel?.numberOfLines = 1
            nut.titleLabel?.lineBreakMode = .byTruncatingTail
            nut.titleLabel?.textAlignment = .left
            nut.titleLabel?.adjustsFontSizeToFitWidth = true
            nut.titleLabel?.minimumScaleFactor = 0.75
            nut.contentHorizontalAlignment = .left
            nut.layer.cornerRadius = 10
            nut.layer.borderWidth = 1.2
            nut.contentEdgeInsets = UIEdgeInsets(top: 11, left: 12, bottom: 11, right: 12)
            nut.addTarget(self, action: #selector(bamChonLoaiBaoCaoXuatAnh(_:)), for: .touchUpInside)
            cacNutLoaiXuatAnh.append(nut)
            nganLuoiLoai.addArrangedSubview(nut)
        }

        NSLayoutConstraint.activate([
            nganLuoiLoai.topAnchor.constraint(equalTo: theChonLoai.topAnchor, constant: 12),
            nganLuoiLoai.leadingAnchor.constraint(equalTo: theChonLoai.leadingAnchor, constant: 12),
            nganLuoiLoai.trailingAnchor.constraint(equalTo: theChonLoai.trailingAnchor, constant: -12),
            nganLuoiLoai.bottomAnchor.constraint(equalTo: theChonLoai.bottomAnchor, constant: -12)
        ])
        ngan.addArrangedSubview(theChonLoai)

        // BƯỚC 2: Ô Text chứa nội dung báo cáo về phần đó (sửa được + có AI Gemini)
        let theVanBan = UIView()
        theVanBan.backgroundColor = BangMauBCTD.nenThe
        theVanBan.layer.cornerRadius = 14
        theVanBan.layer.borderWidth = 1
        theVanBan.layer.borderColor = BangMauBCTD.vienThe.cgColor

        let lbBuoc2 = UILabel()
        lbBuoc2.text = "BƯỚC 2 · NỘI DUNG BÁO CÁO (Tự động Copy khi bấm Xuất ảnh thật)"
        lbBuoc2.font = .systemFont(ofSize: 12.5, weight: .heavy)
        lbBuoc2.textColor = BangMauBCTD.mauChuTieuDePhanTich
        lbBuoc2.numberOfLines = 0
        lbBuoc2.lineBreakMode = .byWordWrapping
        lbBuoc2.adjustsFontSizeToFitWidth = false

        nutAIGeminiXuatAnh.setTitle("✨ AI Gemini viết", for: .normal)
        nutAIGeminiXuatAnh.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        nutAIGeminiXuatAnh.titleLabel?.numberOfLines = 0
        nutAIGeminiXuatAnh.titleLabel?.lineBreakMode = .byWordWrapping
        nutAIGeminiXuatAnh.titleLabel?.adjustsFontSizeToFitWidth = false
        nutAIGeminiXuatAnh.backgroundColor = BangMauBCTD.nenHeaderBang
        nutAIGeminiXuatAnh.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutAIGeminiXuatAnh.layer.cornerRadius = 8
        nutAIGeminiXuatAnh.layer.borderWidth = 1
        nutAIGeminiXuatAnh.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutAIGeminiXuatAnh.contentEdgeInsets = UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 10)
        nutAIGeminiXuatAnh.setContentHuggingPriority(.required, for: .horizontal)
        nutAIGeminiXuatAnh.addTarget(self, action: #selector(bamAIGeminiTrongXuatAnh), for: .touchUpInside)

        let nutTaoLaiMau = UIButton(type: .system)
        nutTaoLaiMau.setTitle("🔄 Tạo lại", for: .normal)
        nutTaoLaiMau.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .semibold)
        nutTaoLaiMau.titleLabel?.numberOfLines = 0
        nutTaoLaiMau.titleLabel?.lineBreakMode = .byWordWrapping
        nutTaoLaiMau.titleLabel?.adjustsFontSizeToFitWidth = false
        nutTaoLaiMau.backgroundColor = BangMauBCTD.nenThePhu
        nutTaoLaiMau.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
        nutTaoLaiMau.layer.cornerRadius = 8
        nutTaoLaiMau.layer.borderWidth = 1
        nutTaoLaiMau.layer.borderColor = BangMauBCTD.vienDam.cgColor
        nutTaoLaiMau.contentEdgeInsets = UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 10)
        nutTaoLaiMau.setContentHuggingPriority(.required, for: .horizontal)
        nutTaoLaiMau.addTarget(self, action: #selector(bamTaoLaiMauXuatAnh), for: .touchUpInside)

        let hangTrenVB = UIStackView(arrangedSubviews: [lbBuoc2, nutAIGeminiXuatAnh, nutTaoLaiMau])
        hangTrenVB.axis = .horizontal
        hangTrenVB.spacing = 6
        hangTrenVB.alignment = .center

        // Hàng chọn giọng văn trong Xuất ảnh
        let hangGiongXA = UIStackView()
        hangGiongXA.axis = .horizontal
        hangGiongXA.spacing = 6
        hangGiongXA.distribution = .fillEqually
        cacNutGiongXuatAnh.removeAll()
        for giong in GiongVanBanTin.allCases {
            let nut = UIButton(type: .custom)
            nut.tag = giong.rawValue
            nut.setTitle("Giọng: \(giong.tieuDe)", for: .normal)
            nut.titleLabel?.font = .systemFont(ofSize: 12.0, weight: .bold)
            nut.titleLabel?.numberOfLines = 0
            nut.titleLabel?.lineBreakMode = .byWordWrapping
            nut.titleLabel?.textAlignment = .center
            nut.titleLabel?.adjustsFontSizeToFitWidth = false
            nut.layer.cornerRadius = 8
            nut.layer.borderWidth = 1
            nut.contentEdgeInsets = UIEdgeInsets(top: 6, left: 6, bottom: 6, right: 6)
            nut.addTarget(self, action: #selector(bamDoiGiongTrongXuatAnh(_:)), for: .touchUpInside)
            cacNutGiongXuatAnh.append(nut)
            hangGiongXA.addArrangedSubview(nut)
        }

        oVanBanXuatAnh.font = .systemFont(ofSize: 14.5, weight: .regular)
        oVanBanXuatAnh.textColor = BangMauBCTD.chuChinh
        oVanBanXuatAnh.backgroundColor = BangMauBCTD.nenThePhu
        oVanBanXuatAnh.layer.cornerRadius = 10
        oVanBanXuatAnh.layer.borderWidth = 1
        oVanBanXuatAnh.layer.borderColor = BangMauBCTD.vienDam.cgColor
        oVanBanXuatAnh.textContainerInset = UIEdgeInsets(top: 10, left: 8, bottom: 10, right: 8)
        oVanBanXuatAnh.isScrollEnabled = false
        oVanBanXuatAnh.delegate = self
        oVanBanXuatAnh.translatesAutoresizingMaskIntoConstraints = false
        oVanBanXuatAnh.heightAnchor.constraint(greaterThanOrEqualToConstant: 210).isActive = true

        nhanTrangThaiXuatAnh.text = "💡 Khi ấn nút \"XUẤT ẢNH THẬT & COPY NỘI DUNG GỬI LINE\" bên dưới, ứng dụng sẽ tự động Copy nội dung ô chữ này và mở hộp thoại chia sẻ ảnh qua LINE."
        nhanTrangThaiXuatAnh.font = .systemFont(ofSize: 12.5, weight: .medium)
        nhanTrangThaiXuatAnh.textColor = BangMauBCTD.chuPhu
        nhanTrangThaiXuatAnh.numberOfLines = 0
        nhanTrangThaiXuatAnh.lineBreakMode = .byWordWrapping
        nhanTrangThaiXuatAnh.adjustsFontSizeToFitWidth = false

        // BƯỚC 3: Nút Xuất ảnh thật + Copy gửi LINE & Nút xuất Excel (.xlsx) / PowerPoint (.pptx)
        let nutXuatAnhThat = UIButton(type: .system)
        nutXuatAnhThat.setTitle("📤 XUẤT ẢNH THẬT & COPY NỘI DUNG GỬI LINE", for: .normal)
        nutXuatAnhThat.titleLabel?.font = .systemFont(ofSize: 15.0, weight: .heavy)
        nutXuatAnhThat.titleLabel?.numberOfLines = 0
        nutXuatAnhThat.titleLabel?.lineBreakMode = .byWordWrapping
        nutXuatAnhThat.titleLabel?.textAlignment = .center
        nutXuatAnhThat.titleLabel?.adjustsFontSizeToFitWidth = false
        nutXuatAnhThat.backgroundColor = BangMauBCTD.xanhDatVach
        nutXuatAnhThat.setTitleColor(.white, for: .normal)
        nutXuatAnhThat.layer.cornerRadius = 12
        nutXuatAnhThat.contentEdgeInsets = UIEdgeInsets(top: 14, left: 14, bottom: 14, right: 14)
        nutXuatAnhThat.addTarget(self, action: #selector(bamXuatAnhThatVaCopyLine), for: .touchUpInside)

        let nutCopyRieng = UIButton(type: .system)
        nutCopyRieng.setTitle("📋 Chỉ Copy nội dung trong ô Text", for: .normal)
        nutCopyRieng.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .bold)
        nutCopyRieng.titleLabel?.numberOfLines = 0
        nutCopyRieng.titleLabel?.lineBreakMode = .byWordWrapping
        nutCopyRieng.titleLabel?.textAlignment = .center
        nutCopyRieng.titleLabel?.adjustsFontSizeToFitWidth = false
        nutCopyRieng.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutCopyRieng.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutCopyRieng.layer.cornerRadius = 10
        nutCopyRieng.layer.borderWidth = 1
        nutCopyRieng.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutCopyRieng.contentEdgeInsets = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
        nutCopyRieng.addTarget(self, action: #selector(bamChiCopyNoiDungXuatAnh), for: .touchUpInside)

        nutCopyJSONXuatAnh.setTitle("📋 Copy JSON + câu lệnh tạo Excel / PowerPoint bằng AI khác", for: .normal)
        nutCopyJSONXuatAnh.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .bold)
        nutCopyJSONXuatAnh.titleLabel?.numberOfLines = 0
        nutCopyJSONXuatAnh.titleLabel?.lineBreakMode = .byWordWrapping
        nutCopyJSONXuatAnh.titleLabel?.textAlignment = .center
        nutCopyJSONXuatAnh.backgroundColor = BangMauBCTD.xanhLaDam
        nutCopyJSONXuatAnh.setTitleColor(.white, for: .normal)
        nutCopyJSONXuatAnh.layer.cornerRadius = 10
        nutCopyJSONXuatAnh.contentEdgeInsets = UIEdgeInsets(top: 12, left: 10, bottom: 12, right: 10)
        nutCopyJSONXuatAnh.addTarget(self, action: #selector(bamCopyJSONTuMucXuatAnh), for: .touchUpInside)

        let nhanTuDongVPS = UILabel()
        nhanTuDongVPS.text = "🖥️ Ảnh báo cáo Bot LINE được dựng tự động trực tiếp trên VPS ngay sau khi đồng bộ dữ liệu — không cần tải ảnh từ ứng dụng."
        nhanTuDongVPS.font = .systemFont(ofSize: 12.5, weight: .semibold)
        nhanTuDongVPS.textColor = BangMauBCTD.xanhLaDam
        nhanTuDongVPS.numberOfLines = 0
        nhanTuDongVPS.lineBreakMode = .byWordWrapping
        nhanTuDongVPS.textAlignment = .center

        let hopTuDongVPS = UIView()
        hopTuDongVPS.backgroundColor = BangMauBCTD.xanhLaDam.withAlphaComponent(0.08)
        hopTuDongVPS.layer.cornerRadius = 10
        hopTuDongVPS.layer.borderWidth = 1
        hopTuDongVPS.layer.borderColor = BangMauBCTD.xanhLaDam.withAlphaComponent(0.28).cgColor
        nhanTuDongVPS.translatesAutoresizingMaskIntoConstraints = false
        hopTuDongVPS.addSubview(nhanTuDongVPS)
        NSLayoutConstraint.activate([
            nhanTuDongVPS.topAnchor.constraint(equalTo: hopTuDongVPS.topAnchor, constant: 10),
            nhanTuDongVPS.leadingAnchor.constraint(equalTo: hopTuDongVPS.leadingAnchor, constant: 12),
            nhanTuDongVPS.trailingAnchor.constraint(equalTo: hopTuDongVPS.trailingAnchor, constant: -12),
            nhanTuDongVPS.bottomAnchor.constraint(equalTo: hopTuDongVPS.bottomAnchor, constant: -10)
        ])

        let nganVB = UIStackView(arrangedSubviews: [nutXuatAnhThat, hopTuDongVPS])
        nganVB.axis = .vertical
        nganVB.spacing = 10
        nganVB.translatesAutoresizingMaskIntoConstraints = false
        theVanBan.addSubview(nganVB)

        NSLayoutConstraint.activate([
            nganVB.topAnchor.constraint(equalTo: theVanBan.topAnchor, constant: 12),
            nganVB.leadingAnchor.constraint(equalTo: theVanBan.leadingAnchor, constant: 12),
            nganVB.trailingAnchor.constraint(equalTo: theVanBan.trailingAnchor, constant: -12),
            nganVB.bottomAnchor.constraint(equalTo: theVanBan.bottomAnchor, constant: -12)
        ])
        ngan.addArrangedSubview(theVanBan)
    }

    func capNhatGiaoDienKhungXuatAnh(taoMoiVanBan: Bool) {
        for nut in cacNutLoaiXuatAnh {
            let dangChon = (nut.tag == loaiXuatAnhDangChon.rawValue)
            if dangChon {
                nut.backgroundColor = BangMauBCTD.vangSang
                nut.setTitleColor(BangMauBCTD.chuTrenNenVang, for: .normal)
                nut.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
            } else {
                nut.backgroundColor = BangMauBCTD.nenHeaderPhu
                nut.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
                nut.layer.borderColor = BangMauBCTD.vienThe.cgColor
            }
        }

        for nut in cacNutGiongXuatAnh {
            let dangChon = (nut.tag == giongXuatAnhDangChon.rawValue)
            if dangChon {
                nut.backgroundColor = BangMauBCTD.vangSang
                nut.setTitleColor(BangMauBCTD.chuTrenNenVang, for: .normal)
                nut.layer.borderColor = BangMauBCTD.vangChuDao.cgColor
            } else {
                nut.backgroundColor = BangMauBCTD.nenThePhu
                nut.setTitleColor(BangMauBCTD.chuPhu, for: .normal)
                nut.layer.borderColor = BangMauBCTD.vienDam.cgColor
            }
        }

        let ycLuu = DichVuGeminiAI.dungChung.yeuCauTuyChinhHienTai
        if (oYeuCauRiengXuatAnh.text ?? "") != ycLuu {
            oYeuCauRiengXuatAnh.text = ycLuu
            capNhatPlaceholderYeuCauXuatAnh()
        }

        if taoMoiVanBan || (oVanBanXuatAnh.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let noiDung = BoVietBanTin.taoNoiDungBaoCao(
                loai: loaiXuatAnhDangChon,
                ngay: ngayHienTai,
                giong: giongXuatAnhDangChon
            )
            oVanBanXuatAnh.attributedText = ManHinhBanTin.dinhDangVanBanCoInDam(noiDung)
            oVanBanXuatAnh.invalidateIntrinsicContentSize()
        }
    }

    func taoKhungYeuCauTrongXuatAnh() -> UIView {
        let hop = UIView()
        hop.backgroundColor = BangMauBCTD.nenHeaderBang
        hop.layer.cornerRadius = 12
        hop.layer.borderWidth = 1.2
        hop.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor

        let lbTieuDe = UILabel()
        lbTieuDe.text = "💬 YÊU CẦU RIÊNG CỦA NGƯỜI DÙNG KHI XUẤT BÁO CÁO / EXCEL / POWERPOINT"
        lbTieuDe.font = .systemFont(ofSize: 12.0, weight: .heavy)
        lbTieuDe.textColor = BangMauBCTD.xanhChuDaoDam
        lbTieuDe.numberOfLines = 0
        lbTieuDe.lineBreakMode = .byWordWrapping
        lbTieuDe.adjustsFontSizeToFitWidth = false

        let nutXoaYC = UIButton(type: .system)
        nutXoaYC.setTitle("Xoá", for: .normal)
        nutXoaYC.titleLabel?.font = .systemFont(ofSize: 12.0, weight: .bold)
        nutXoaYC.titleLabel?.numberOfLines = 0
        nutXoaYC.titleLabel?.lineBreakMode = .byWordWrapping
        nutXoaYC.titleLabel?.adjustsFontSizeToFitWidth = false
        nutXoaYC.setTitleColor(BangMauBCTD.doYeuChu, for: .normal)
        nutXoaYC.setContentHuggingPriority(.required, for: .horizontal)
        nutXoaYC.addTarget(self, action: #selector(bamXoaYeuCauTrongXuatAnh), for: .touchUpInside)

        let hangTren = UIStackView(arrangedSubviews: [lbTieuDe, nutXoaYC])
        hangTren.axis = .horizontal
        hangTren.spacing = 6
        hangTren.alignment = .center

        oYeuCauRiengXuatAnh.font = .systemFont(ofSize: 13.5, weight: .medium)
        oYeuCauRiengXuatAnh.textColor = BangMauBCTD.chuChinh
        oYeuCauRiengXuatAnh.backgroundColor = BangMauBCTD.nenThe
        oYeuCauRiengXuatAnh.layer.cornerRadius = 9
        oYeuCauRiengXuatAnh.layer.borderWidth = 1
        oYeuCauRiengXuatAnh.layer.borderColor = BangMauBCTD.vienDam.cgColor
        oYeuCauRiengXuatAnh.textContainerInset = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        oYeuCauRiengXuatAnh.isScrollEnabled = false
        oYeuCauRiengXuatAnh.delegate = self
        oYeuCauRiengXuatAnh.text = DichVuGeminiAI.dungChung.yeuCauTuyChinhHienTai
        oYeuCauRiengXuatAnh.translatesAutoresizingMaskIntoConstraints = false
        oYeuCauRiengXuatAnh.heightAnchor.constraint(greaterThanOrEqualToConstant: 62).isActive = true

        nhanGoiYYeuCauXuatAnh.text = "Nhập yêu cầu riêng (VD: Soi sâu các ngành dưới 80%, chia chỉ tiêu ngày còn lại và giao từng NV kèm cặp Top 5 yếu...)"
        nhanGoiYYeuCauXuatAnh.font = .italicSystemFont(ofSize: 12.5)
        nhanGoiYYeuCauXuatAnh.textColor = BangMauBCTD.chuPhu
        nhanGoiYYeuCauXuatAnh.numberOfLines = 0
        nhanGoiYYeuCauXuatAnh.lineBreakMode = .byWordWrapping
        nhanGoiYYeuCauXuatAnh.adjustsFontSizeToFitWidth = false
        nhanGoiYYeuCauXuatAnh.translatesAutoresizingMaskIntoConstraints = false
        oYeuCauRiengXuatAnh.addSubview(nhanGoiYYeuCauXuatAnh)

        NSLayoutConstraint.activate([
            nhanGoiYYeuCauXuatAnh.topAnchor.constraint(equalTo: oYeuCauRiengXuatAnh.topAnchor, constant: 8),
            nhanGoiYYeuCauXuatAnh.leadingAnchor.constraint(equalTo: oYeuCauRiengXuatAnh.leadingAnchor, constant: 12),
            nhanGoiYYeuCauXuatAnh.trailingAnchor.constraint(equalTo: oYeuCauRiengXuatAnh.frameLayoutGuide.trailingAnchor, constant: -12)
        ])
        capNhatPlaceholderYeuCauXuatAnh()

        let nganGoiY = UIStackView()
        nganGoiY.axis = .vertical
        nganGoiY.spacing = 6
        let dsGoiY = DichVuGeminiAI.cacGoiYYeuCauNhanh
        var hangGY: UIStackView?
        for (idx, item) in dsGoiY.enumerated() {
            if idx % 2 == 0 {
                let h = UIStackView()
                h.axis = .horizontal
                h.spacing = 6
                h.distribution = .fillEqually
                nganGoiY.addArrangedSubview(h)
                hangGY = h
            }
            let nut = UIButton(type: .system)
            nut.tag = idx
            nut.setTitle(item.nhan, for: .normal)
            nut.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .semibold)
            nut.titleLabel?.numberOfLines = 0
            nut.titleLabel?.lineBreakMode = .byWordWrapping
            nut.titleLabel?.textAlignment = .center
            nut.titleLabel?.adjustsFontSizeToFitWidth = false
            nut.backgroundColor = BangMauBCTD.nenThe
            nut.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
            nut.layer.cornerRadius = 8
            nut.layer.borderWidth = 1
            nut.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
            nut.contentEdgeInsets = UIEdgeInsets(top: 6, left: 6, bottom: 6, right: 6)
            nut.addTarget(self, action: #selector(bamChonGoiYTrongXuatAnh(_:)), for: .touchUpInside)
            hangGY?.addArrangedSubview(nut)
        }

        let nganHop = UIStackView(arrangedSubviews: [hangTren, oYeuCauRiengXuatAnh, nganGoiY])
        nganHop.axis = .vertical
        nganHop.spacing = 6
        nganHop.translatesAutoresizingMaskIntoConstraints = false
        hop.addSubview(nganHop)

        NSLayoutConstraint.activate([
            nganHop.topAnchor.constraint(equalTo: hop.topAnchor, constant: 10),
            nganHop.leadingAnchor.constraint(equalTo: hop.leadingAnchor, constant: 10),
            nganHop.trailingAnchor.constraint(equalTo: hop.trailingAnchor, constant: -10),
            nganHop.bottomAnchor.constraint(equalTo: hop.bottomAnchor, constant: -10)
        ])
        return hop
    }

    func capNhatPlaceholderYeuCauXuatAnh() {
        let trong = (oYeuCauRiengXuatAnh.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        nhanGoiYYeuCauXuatAnh.isHidden = !trong
    }

    @objc func bamXoaYeuCauTrongXuatAnh() {
        oYeuCauRiengXuatAnh.text = ""
        DichVuGeminiAI.dungChung.yeuCauTuyChinhHienTai = ""
        capNhatPlaceholderYeuCauXuatAnh()
        oYeuCauRiengXuatAnh.invalidateIntrinsicContentSize()
    }

    @objc func bamChonGoiYTrongXuatAnh(_ sender: UIButton) {
        let ds = DichVuGeminiAI.cacGoiYYeuCauNhanh
        guard sender.tag >= 0 && sender.tag < ds.count else { return }
        let noiDung = ds[sender.tag].noiDung
        oYeuCauRiengXuatAnh.text = noiDung
        DichVuGeminiAI.dungChung.yeuCauTuyChinhHienTai = noiDung
        capNhatPlaceholderYeuCauXuatAnh()
        oYeuCauRiengXuatAnh.invalidateIntrinsicContentSize()
        nhanTrangThaiXuatAnh.text = "💬 Đã chọn yêu cầu: \"\(ds[sender.tag].nhan)\" · Có thể dùng Gemini viết báo cáo hoặc copy gói JSON bên dưới!"
        nhanTrangThaiXuatAnh.textColor = BangMauBCTD.xanhChuDaoDam
    }

    func textViewDidChange(_ textView: UITextView) {
        if textView === oYeuCauRiengXuatAnh {
            capNhatPlaceholderYeuCauXuatAnh()
            DichVuGeminiAI.dungChung.yeuCauTuyChinhHienTai = textView.text ?? ""
            oYeuCauRiengXuatAnh.invalidateIntrinsicContentSize()
        }
    }

    func textViewDidChangeSelection(_ textView: UITextView) {
        guard textView === oCauLenhXuatFile, textView.isFirstResponder,
              let viTri = textView.selectedTextRange?.end else { return }
        let khungConTro = textView.caretRect(for: viTri).insetBy(dx: 0, dy: -12)
        cuonMucMoRong.scrollRectToVisible(textView.convert(khungConTro, to: cuonMucMoRong), animated: false)
    }

    @objc func bamChonLoaiBaoCaoXuatAnh(_ sender: UIButton) {
        guard let loai = LoaiBaoCaoXuatAnh(rawValue: sender.tag) else { return }
        loaiXuatAnhDangChon = loai
        capNhatGiaoDienKhungXuatAnh(taoMoiVanBan: true)
        nhanTrangThaiXuatAnh.text = "✅ Đã nạp nội dung báo cáo cho phần \"\(loai.tieuDeNgan)\". Bạn có thể sửa chữ rồi bấm nút XUẤT ẢNH THẬT bên dưới."
        nhanTrangThaiXuatAnh.textColor = BangMauBCTD.xanhChuDaoDam
    }

    @objc func bamDoiGiongTrongXuatAnh(_ sender: UIButton) {
        guard let giong = GiongVanBanTin(rawValue: sender.tag) else { return }
        giongXuatAnhDangChon = giong
        capNhatGiaoDienKhungXuatAnh(taoMoiVanBan: true)
    }

    @objc func bamTaoLaiMauXuatAnh() {
        view.endEditing(true)
        capNhatGiaoDienKhungXuatAnh(taoMoiVanBan: true)
    }

    @objc func bamAIGeminiTrongXuatAnh() {
        view.endEditing(true)
        let s = KhoDuLieu.dungChung.taoSoLieuBanTin(cho: ngayHienTai, khung: KhungBanTin.theoGio())
        let yc = (oYeuCauRiengXuatAnh.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        DichVuGeminiAI.dungChung.yeuCauTuyChinhHienTai = yc

        nutAIGeminiXuatAnh.isEnabled = false
        nutAIGeminiXuatAnh.setTitle("⏳ Đang viết...", for: .normal)
        nhanTrangThaiXuatAnh.text = "🤖 Đang kết nối Google Gemini (\(DichVuGeminiAI.dungChung.modelHienTai)) để phân tích phần \"\(loaiXuatAnhDangChon.tieuDeNgan)\"\(yc.isEmpty ? "" : " theo yêu cầu riêng")..."
        nhanTrangThaiXuatAnh.textColor = BangMauBCTD.xanhChuDao

        DichVuGeminiAI.dungChung.phanTichBaoCao(
            soLieu: s,
            giong: giongXuatAnhDangChon,
            loaiBaoCao: loaiXuatAnhDangChon,
            yeuCauRieng: yc
        ) { [weak self] kq in
            guard let self = self else { return }
            self.nutAIGeminiXuatAnh.isEnabled = true
            self.nutAIGeminiXuatAnh.setTitle("✨ AI Gemini viết", for: .normal)
            switch kq {
            case .success(let baiAI):
                self.oVanBanXuatAnh.attributedText = ManHinhBanTin.dinhDangVanBanCoInDam(baiAI)
                self.oVanBanXuatAnh.invalidateIntrinsicContentSize()
                self.nhanTrangThaiXuatAnh.text = "✨ Đã tạo nội dung bằng Google Gemini AI (\(DichVuGeminiAI.dungChung.modelHienTai))! Ấn nút XUẤT ẢNH THẬT bên dưới để lưu/chia sẻ."
                self.nhanTrangThaiXuatAnh.textColor = BangMauBCTD.xanhLaDam
            case .failure(let loi):
                let mau = BoVietBanTin.taoNoiDungBaoCao(loai: self.loaiXuatAnhDangChon, ngay: self.ngayHienTai, giong: self.giongXuatAnhDangChon)
                self.oVanBanXuatAnh.attributedText = ManHinhBanTin.dinhDangVanBanCoInDam(mau)
                self.oVanBanXuatAnh.invalidateIntrinsicContentSize()
                self.nhanTrangThaiXuatAnh.text = "ℹ️ Đã tạo nội dung theo mẫu chuẩn (Gemini phản hồi: \(loi.localizedDescription))"
                self.nhanTrangThaiXuatAnh.textColor = BangMauBCTD.vangKhaChu
            }
        }
    }

    @objc func bamChiCopyNoiDungXuatAnh() {
        view.endEditing(true)
        let text = oVanBanXuatAnh.text ?? ""
        UIPasteboard.general.string = text
        nhanTrangThaiXuatAnh.text = "✅ Đã sao chép nội dung trong ô văn bản vào bộ nhớ tạm!"
        nhanTrangThaiXuatAnh.textColor = BangMauBCTD.xanhLaDam
    }

    @objc func bamXuatAnhThatVaCopyLine() {
        view.endEditing(true)
        let noiDungText = oVanBanXuatAnh.text ?? ""
        UIPasteboard.general.string = noiDungText

        guard let anh = taoAnhTheoLoaiBaoCao(loaiXuatAnhDangChon) else {
            nhanTrangThaiXuatAnh.text = "⚠️ Chưa có dữ liệu bảng của phần \"\(loaiXuatAnhDangChon.tieuDeNgan)\" để vẽ ảnh (Đã copy sẵn nội dung chữ)."
            nhanTrangThaiXuatAnh.textColor = BangMauBCTD.doYeuChu
            return
        }

        nhanTrangThaiXuatAnh.text = "✅ ĐÃ COPY NỘI DUNG Ô TEXT! Hãy chọn LINE (hoặc Lưu hình ảnh) trên hộp thoại rồi Dán (Paste) nội dung kèm ảnh."
        nhanTrangThaiXuatAnh.textColor = BangMauBCTD.xanhLaDam
        chiaSe([anh])
    }

    func taoAnhTheoLoaiBaoCao(_ loai: LoaiBaoCaoXuatAnh) -> UIImage? {
        let dl = KhoDuLieu.dungChung.duLieu(cho: ngayHienTai)
        switch loai {
        case .doanhThuThiDuaLuyKe:
            return bangThiDua.taoAnhBaoCao(
                ngay: ngayHienTai,
                doanhThu: doanhThuHienThi(dl.doanhThu, cheDo: .luyKe),
                danhSach: dl.danhSachThiDua,
                cheDoDoanhThu: .luyKe,
                xemDuKien: false,
                thongTinDonVi: dl.thongTinDonVi,
                capNhatLuc: dl.capNhatLuc
            )
        case .luyKeDuKien:
            return bangThiDua.taoAnhBaoCao(
                ngay: ngayHienTai,
                doanhThu: doanhThuHienThi(dl.doanhThu, cheDo: .luyKe),
                danhSach: dl.danhSachThiDua,
                cheDoDoanhThu: .luyKe,
                xemDuKien: true,
                thongTinDonVi: dl.thongTinDonVi,
                capNhatLuc: dl.capNhatLuc
            )
        case .doanhThuThiDuaRealtime:
            return bangThiDua.taoAnhBaoCao(
                ngay: ngayHienTai,
                doanhThu: doanhThuHienThi(dl.doanhThuRealtime, cheDo: .realtime),
                danhSach: dl.danhSachThiDuaRealtime,
                cheDoDoanhThu: .realtime,
                xemDuKien: false,
                thongTinDonVi: dl.thongTinDonVi,
                capNhatLuc: dl.capNhatLuc
            )
        case .xepHangNVLuyKe:
            return bangNhanVien.taoAnhBaoCaoNhanVien(
                ngay: ngayHienTai,
                cheDo: .luyKe,
                thongTinDonVi: dl.thongTinDonVi,
                capNhatLuc: dl.capNhatLuc
            )
        case .xepHangNVRealtime:
            return bangNhanVien.taoAnhBaoCaoNhanVien(
                ngay: ngayHienTai,
                cheDo: .realtime,
                thongTinDonVi: dl.thongTinDonVi,
                capNhatLuc: dl.capNhatLuc
            )
        case .bieuDoSucKhoeNV:
            return bangRealtimeThang.taoAnhBaoCaoSucKhoeNhanVien(
                ngay: ngayHienTai,
                thongTinDonVi: dl.thongTinDonVi,
                capNhatLuc: dl.capNhatLuc
            )
        case .bieuDoRealtimeThang:
            return bangRealtimeThang.taoAnhBaoCaoRealtimeThang(
                ngay: ngayHienTai,
                thongTinDonVi: dl.thongTinDonVi,
                capNhatLuc: dl.capNhatLuc
            )
        case .chiTiet16NV:
            return ManHinhChiTietNhanVien.taoAnhGopTatCaSucKhoe(cho: ngayHienTai, cheDo: .luyKe)
        }
    }

    @objc func bamCopyJSONTuMucXuatAnh() {
        view.endEditing(true)
        let noiDung = oVanBanXuatAnh.text ?? ""
        let yc = (oYeuCauRiengXuatAnh.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        DichVuGeminiAI.dungChung.yeuCauTuyChinhHienTai = yc
        let s = KhoDuLieu.dungChung.taoSoLieuBanTin(cho: ngayHienTai, khung: KhungBanTin.theoGio())
        UIPasteboard.general.string = GoiDuLieuXuatAI.tao(soLieu: s, noiDungBaoCao: noiDung, yeuCau: yc)
        nhanTrangThaiXuatAnh.text = "✅ Đã copy JSON kèm câu lệnh. Hãy dán vào Copilot hoặc ứng dụng AI khác để tạo Excel/PowerPoint."
        nhanTrangThaiXuatAnh.textColor = BangMauBCTD.xanhLaDam
    }

    @objc func bamChonMucConTrenThanh(_ sender: UIButton) {
        guard let mucCon = MucConDoSo(rawValue: sender.tag) else { return }
        mucMenuChinh = .doSoXemSo
        mucConDoSo = mucCon
        napDuLieu()
    }

    @objc func bamChonTabXemSo(_ sender: UIButton) {
        guard let tab = TabXemSo(rawValue: sender.tag) else { return }
        let dangTrongMucNhanVien = (mucMenuChinh == .nhanVien)
        if !dangTrongMucNhanVien { mucMenuChinh = .doSoXemSo }
        mucConDoSo = .xemSo
        if tabXemSo == tab && ((dangTrongMucNhanVien && mucMenuChinh == .nhanVien) || (!dangTrongMucNhanVien && mucMenuChinh == .doSoXemSo)) {
            return
        }
        tabXemSo = tab
        if tab == .luyKe {
            cheDoDoanhThu = .luyKe
        } else if tab == .realtime {
            cheDoDoanhThu = .realtime
        }
        napDuLieu()
    }

    func capNhatNutTabXemSo(choNhanVien: Bool) {
        guard cacNutTabXemSo.count >= 3 else { return }
        if choNhanVien {
            cacNutTabXemSo[0].tag = TabXemSo.nhanVien.rawValue
            cacNutTabXemSo[0].setTitle("👥 Xếp hạng", for: .normal)
            cacNutTabXemSo[1].tag = TabXemSo.bieuDo.rawValue
            cacNutTabXemSo[1].setTitle("❤️‍🩹 Sức khỏe", for: .normal)
            for idx in 2..<cacNutTabXemSo.count {
                cacNutTabXemSo[idx].isHidden = true
            }
        } else {
            for (nut, tab) in zip(cacNutTabXemSo, TabXemSo.allCases) {
                nut.tag = tab.rawValue
                nut.setTitle("\(tab.bieuTuong) \(tab.tieuDe)", for: .normal)
                nut.isHidden = false
            }
        }
    }

    func cauHinhNutCheDoNV(_ nut: UIButton, tieuDe: String, tag: Int) {
        nut.tag = tag
        nut.setTitle(tieuDe, for: .normal)
        nut.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        nut.titleLabel?.numberOfLines = 1
        nut.titleLabel?.lineBreakMode = .byTruncatingTail
        nut.titleLabel?.textAlignment = .center
        nut.titleLabel?.adjustsFontSizeToFitWidth = true
        nut.titleLabel?.minimumScaleFactor = 0.85
        nut.contentEdgeInsets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
        nut.layer.cornerRadius = 7
        nut.layer.borderWidth = 0
        nut.addTarget(self, action: #selector(bamChonCheDoNV(_:)), for: .touchUpInside)
    }

    @objc func bamChonCheDoNV(_ sender: UIButton) {
        if sender.tag == 2 {
            if !dangXemEventNV || tabXemSo != .nhanVien {
                dangXemEventNV = true
                tabXemSo = .nhanVien
                napDuLieu()
            }
            return
        }
        guard let moi = LoaiCheDoDoanhThu(rawValue: sender.tag) else { return }
        if !dangXemEventNV && moi == cheDoDoanhThu { return }
        dangXemEventNV = false
        cheDoDoanhThu = moi
        bangRealtimeThang.datCheDoSucKhoe(moi)
        napDuLieu()
    }
}
