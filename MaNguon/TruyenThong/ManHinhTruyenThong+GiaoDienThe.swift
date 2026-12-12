import UIKit
import Photos
import PhotosUI
import WebKit
import SafariServices
import AVFoundation
import AVKit
import UserNotifications

extension ManHinhTruyenThong {
    // MARK: - Các thẻ giao diện

    func taoKhungThe(tieuDe: String) -> (the: UIView, noiDung: UIStackView) {
        let the = UIView()
        the.backgroundColor = BangMauBCTD.nenThePhu
        the.layer.cornerRadius = 14
        the.layer.borderWidth = 1
        the.layer.borderColor = BangMauBCTD.vienThe.cgColor

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(stack)

        let lb = UILabel()
        lb.text = tieuDe
        lb.font = .systemFont(ofSize: 15, weight: .bold)
        lb.textColor = BangMauBCTD.chuChinh
        lb.numberOfLines = 0
        stack.addArrangedSubview(lb)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: the.topAnchor, constant: 14),
            stack.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -14)
        ])
        return (the, stack)
    }

    func taoOChiTiet(_ tf: UITextField, goiY: String, banPhim: UIKeyboardType = .default) -> UITextField {
        tf.placeholder = goiY
        tf.keyboardType = banPhim
        tf.font = .systemFont(ofSize: 14.5)
        tf.textColor = BangMauBCTD.chuChinh
        tf.backgroundColor = BangMauBCTD.nenTrang
        tf.layer.cornerRadius = 10
        tf.layer.borderWidth = 1
        tf.layer.borderColor = BangMauBCTD.vienDam.cgColor
        tf.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 1))
        tf.leftViewMode = .always
        tf.rightView = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 1))
        tf.rightViewMode = .always
        tf.heightAnchor.constraint(equalToConstant: 42).isActive = true
        return tf
    }

    func taoNhanNho(_ text: String) -> UILabel {
        let lb = UILabel()
        lb.text = text
        lb.font = .systemFont(ofSize: 12.5, weight: .semibold)
        lb.textColor = BangMauBCTD.chuPhu
        return lb
    }

    func taoThanhTabSanPham() -> UIView {
        let khung = UIView()
        khung.backgroundColor = BangMauBCTD.nenTrang
        khung.layer.cornerRadius = 12
        khung.layer.borderWidth = 1
        khung.layer.borderColor = BangMauBCTD.vienDam.cgColor

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        khung.addSubview(stack)

        let lbHuongDan = UILabel()
        lbHuongDan.text = "📦 Sản phẩm gộp vào 1 Poster:"
        lbHuongDan.font = .systemFont(ofSize: 13, weight: .bold)
        lbHuongDan.textColor = BangMauBCTD.chuChinh
        lbHuongDan.numberOfLines = 0

        nutPhienMoi.setTitle("🧹 Phiên mới", for: .normal)
        nutPhienMoi.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        nutPhienMoi.backgroundColor = UIColor.systemOrange.withAlphaComponent(0.12)
        nutPhienMoi.setTitleColor(.systemOrange, for: .normal)
        nutPhienMoi.layer.cornerRadius = 8
        nutPhienMoi.contentEdgeInsets = UIEdgeInsets(top: 4, left: 9, bottom: 4, right: 9)
        nutPhienMoi.setContentHuggingPriority(.required, for: .horizontal)
        nutPhienMoi.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutPhienMoi.addTarget(self, action: #selector(bamPhienMoi), for: .touchUpInside)

        let hangTieuDeSP = UIStackView(arrangedSubviews: [lbHuongDan, nutPhienMoi])
        hangTieuDeSP.axis = .horizontal
        hangTieuDeSP.spacing = 8
        hangTieuDeSP.alignment = .center
        stack.addArrangedSubview(hangTieuDeSP)

        cuonTabSanPham.showsHorizontalScrollIndicator = false
        cuonTabSanPham.translatesAutoresizingMaskIntoConstraints = false
        cuonTabSanPham.heightAnchor.constraint(equalToConstant: 38).isActive = true

        nganTabSanPham.axis = .horizontal
        nganTabSanPham.spacing = 8
        nganTabSanPham.alignment = .center
        nganTabSanPham.translatesAutoresizingMaskIntoConstraints = false
        cuonTabSanPham.addSubview(nganTabSanPham)

        NSLayoutConstraint.activate([
            nganTabSanPham.topAnchor.constraint(equalTo: cuonTabSanPham.contentLayoutGuide.topAnchor),
            nganTabSanPham.leadingAnchor.constraint(equalTo: cuonTabSanPham.contentLayoutGuide.leadingAnchor),
            nganTabSanPham.trailingAnchor.constraint(equalTo: cuonTabSanPham.contentLayoutGuide.trailingAnchor),
            nganTabSanPham.bottomAnchor.constraint(equalTo: cuonTabSanPham.contentLayoutGuide.bottomAnchor),
            nganTabSanPham.heightAnchor.constraint(equalTo: cuonTabSanPham.frameLayoutGuide.heightAnchor)
        ])
        stack.addArrangedSubview(cuonTabSanPham)



        nhanTomTatNhieuSP.font = .systemFont(ofSize: 12, weight: .medium)
        nhanTomTatNhieuSP.textColor = BangMauBCTD.xanhChuDao
        nhanTomTatNhieuSP.numberOfLines = 0
        stack.addArrangedSubview(nhanTomTatNhieuSP)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: khung.topAnchor, constant: 10),
            stack.leadingAnchor.constraint(equalTo: khung.leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: khung.trailingAnchor, constant: -10),
            stack.bottomAnchor.constraint(equalTo: khung.bottomAnchor, constant: -10)
        ])

        capNhatGiaoDienThanhTabSanPham()
        return khung
    }

    func capNhatGiaoDienThanhTabSanPham() {
        for v in nganTabSanPham.arrangedSubviews {
            nganTabSanPham.removeArrangedSubview(v)
            v.removeFromSuperview()
        }

        for (idx, sp) in danhSachSanPham.enumerated() {
            let nut = UIButton(type: .system)
            nut.tag = idx
            let dangChon = (idx == chiSoSanPhamHienTai)
            let tenRutGon: String
            let tenClean = sp.tenSanPham.trimmingCharacters(in: .whitespacesAndNewlines)
            if !tenClean.isEmpty {
                let cat = tenClean.count > 14 ? String(tenClean.prefix(14)) + "…" : tenClean
                tenRutGon = "SP \(idx + 1): \(cat)"
            } else {
                tenRutGon = "Sản phẩm \(idx + 1)"
            }
            let kyHieuAnh = (sp.anhMau != nil) ? " 📷" : ""
            nut.setTitle(tenRutGon + kyHieuAnh, for: .normal)
            nut.titleLabel?.font = .systemFont(ofSize: 12.5, weight: dangChon ? .bold : .semibold)
            nut.backgroundColor = dangChon ? BangMauBCTD.xanhChuDao : BangMauBCTD.nenThePhu
            nut.setTitleColor(dangChon ? .white : BangMauBCTD.chuChinh, for: .normal)
            nut.layer.cornerRadius = 9
            nut.layer.borderWidth = 1
            nut.layer.borderColor = (dangChon ? BangMauBCTD.xanhChuDao : BangMauBCTD.vienDam).cgColor
            nut.contentEdgeInsets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
            nut.heightAnchor.constraint(equalToConstant: 34).isActive = true
            nut.addTarget(self, action: #selector(bamChonTabSanPham(_:)), for: .touchUpInside)
            nganTabSanPham.addArrangedSubview(nut)
        }

        // Duy nhất 1 nút "+ Thêm SP" nằm ngay cạnh tab sản phẩm cuối cùng trên thanh cuộn ngang
        let nutCongNhanh = UIButton(type: .system)
        nutCongNhanh.setTitle("＋ Thêm SP", for: .normal)
        nutCongNhanh.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        nutCongNhanh.backgroundColor = BangMauBCTD.xanhLaDam.withAlphaComponent(0.12)
        nutCongNhanh.setTitleColor(BangMauBCTD.xanhLaDam, for: .normal)
        nutCongNhanh.layer.cornerRadius = 9
        nutCongNhanh.layer.borderWidth = 1.2
        nutCongNhanh.layer.borderColor = BangMauBCTD.xanhLaDam.cgColor
        nutCongNhanh.contentEdgeInsets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
        nutCongNhanh.heightAnchor.constraint(equalToConstant: 34).isActive = true
        nutCongNhanh.addTarget(self, action: #selector(bamThemTabSanPham), for: .touchUpInside)
        nganTabSanPham.addArrangedSubview(nutCongNhanh)

        if danhSachSanPham.count > 1 {
            let nutXoaNhanh = UIButton(type: .system)
            nutXoaNhanh.setTitle("🗑 Xoá tab này", for: .normal)
            nutXoaNhanh.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
            nutXoaNhanh.backgroundColor = UIColor.systemRed.withAlphaComponent(0.08)
            nutXoaNhanh.setTitleColor(.systemRed, for: .normal)
            nutXoaNhanh.layer.cornerRadius = 9
            nutXoaNhanh.layer.borderWidth = 1
            nutXoaNhanh.layer.borderColor = UIColor.systemRed.withAlphaComponent(0.35).cgColor
            nutXoaNhanh.contentEdgeInsets = UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 10)
            nutXoaNhanh.heightAnchor.constraint(equalToConstant: 34).isActive = true
            nutXoaNhanh.addTarget(self, action: #selector(bamXoaTabSanPhamHienTai), for: .touchUpInside)
            nganTabSanPham.addArrangedSubview(nutXoaNhanh)
        }

        let soAnh = danhSachSanPham.filter { $0.anhMau != nil }.count
        if danhSachSanPham.count == 1 {
            nhanTomTatNhieuSP.text = "Bấm ＋ Thêm SP trên thanh tab nếu muốn gộp thêm sản phẩm & ảnh vào chung 1 Poster."
        } else {
            nhanTomTatNhieuSP.text = "✨ Đang chọn tab \(chiSoSanPhamHienTai + 1)/\(danhSachSanPham.count) (đã có \(soAnh) ảnh mẫu) — toàn bộ sẽ tự gộp chung vào 1 Poster."
        }
        capNhatThanhThuNhoAnhMau()
    }

    func capNhatThanhThuNhoAnhMau() {
        for v in nganThuNhoAnh.arrangedSubviews {
            nganThuNhoAnh.removeArrangedSubview(v)
            v.removeFromSuperview()
        }
        let cacSPCoAnh = danhSachSanPham.enumerated().filter { $0.element.anhMau != nil }
        cuonThuNhoAnh.isHidden = (cacSPCoAnh.count <= 1)
        guard cacSPCoAnh.count > 1 else { return }

        for (idx, sp) in cacSPCoAnh {
            let khung = UIView()
            khung.translatesAutoresizingMaskIntoConstraints = false
            khung.widthAnchor.constraint(equalToConstant: 64).isActive = true
            khung.heightAnchor.constraint(equalToConstant: 64).isActive = true
            khung.layer.cornerRadius = 8
            khung.clipsToBounds = true
            khung.layer.borderWidth = (idx == chiSoSanPhamHienTai) ? 2.5 : 1.0
            khung.layer.borderColor = ((idx == chiSoSanPhamHienTai) ? BangMauBCTD.xanhChuDao : BangMauBCTD.vienDam).cgColor

            let iv = UIImageView(image: sp.anhMau)
            iv.contentMode = .scaleAspectFill
            iv.translatesAutoresizingMaskIntoConstraints = false
            khung.addSubview(iv)

            let lb = UILabel()
            let tenNgan = sp.tenSanPham.trimmingCharacters(in: .whitespacesAndNewlines)
            lb.text = tenNgan.isEmpty ? "#\(idx + 1)" : String(tenNgan.prefix(8))
            lb.font = .systemFont(ofSize: 9.5, weight: .bold)
            lb.textColor = .white
            lb.backgroundColor = UIColor.black.withAlphaComponent(0.65)
            lb.textAlignment = .center
            lb.translatesAutoresizingMaskIntoConstraints = false
            khung.addSubview(lb)

            let nutChon = UIButton(type: .custom)
            nutChon.tag = idx
            nutChon.translatesAutoresizingMaskIntoConstraints = false
            nutChon.addTarget(self, action: #selector(bamChonTabSanPham(_:)), for: .touchUpInside)
            khung.addSubview(nutChon)

            NSLayoutConstraint.activate([
                iv.topAnchor.constraint(equalTo: khung.topAnchor),
                iv.leadingAnchor.constraint(equalTo: khung.leadingAnchor),
                iv.trailingAnchor.constraint(equalTo: khung.trailingAnchor),
                iv.bottomAnchor.constraint(equalTo: khung.bottomAnchor),
                lb.leadingAnchor.constraint(equalTo: khung.leadingAnchor),
                lb.trailingAnchor.constraint(equalTo: khung.trailingAnchor),
                lb.bottomAnchor.constraint(equalTo: khung.bottomAnchor),
                lb.heightAnchor.constraint(equalToConstant: 16),
                nutChon.topAnchor.constraint(equalTo: khung.topAnchor),
                nutChon.leadingAnchor.constraint(equalTo: khung.leadingAnchor),
                nutChon.trailingAnchor.constraint(equalTo: khung.trailingAnchor),
                nutChon.bottomAnchor.constraint(equalTo: khung.bottomAnchor)
            ])
            nganThuNhoAnh.addArrangedSubview(khung)
        }
    }

    func luuDuLieuTabHienTai() {
        guard chiSoSanPhamHienTai >= 0, chiSoSanPhamHienTai < danhSachSanPham.count else { return }
        danhSachSanPham[chiSoSanPhamHienTai].anhMau = anhMau
        danhSachSanPham[chiSoSanPhamHienTai].tenSanPham = (oTenSanPham.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        danhSachSanPham[chiSoSanPhamHienTai].giaNiemYet = (oGiaNiemYet.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        danhSachSanPham[chiSoSanPhamHienTai].giaKhuyenMai = (oGiaKhuyenMai.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        danhSachSanPham[chiSoSanPhamHienTai].uuDai = (oUuDai.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        danhSachSanPham[chiSoSanPhamHienTai].diemNoiBat = (oDiemNoiBat.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func napDuLieuTabHienTaiLenGiaoDien() {
        guard chiSoSanPhamHienTai >= 0, chiSoSanPhamHienTai < danhSachSanPham.count else { return }
        let sp = danhSachSanPham[chiSoSanPhamHienTai]
        anhMau = sp.anhMau
        anhMauView.image = sp.anhMau
        nhanChuaCoAnhMau.isHidden = (sp.anhMau != nil)
        nutXoaAnhMau.isHidden = (sp.anhMau == nil)
        nhanChuaCoAnhMau.text = "Chưa chọn ảnh mẫu cho Sản phẩm \(chiSoSanPhamHienTai + 1)\nBấm nút bên dưới để chọn ảnh từ thư viện"

        oTenSanPham.text = sp.tenSanPham
        oGiaNiemYet.text = sp.giaNiemYet
        oGiaKhuyenMai.text = sp.giaKhuyenMai
        oUuDai.text = sp.uuDai
        oDiemNoiBat.text = sp.diemNoiBat
        capNhatGiaoDienThanhTabSanPham()
        dongBoPromptTuDongNeuChuaSuaTay()
    }

    func dongBoPromptTuDongNeuChuaSuaTay() {
        let cur = oPromptFlow.text.trimmingCharacters(in: .whitespacesAndNewlines)
        if cur.isEmpty || cur == promptFlowTuTaoGanNhat {
            let tt = thuThapThongTin()
            let coAnh = danhSachSanPham.contains { $0.anhMau != nil }
            if coAnh || danhSachSanPham.contains(where: { $0.coDuLieu }) {
                let pMoi = DichVuTruyenThongGemini.dungChung.taoPromptChoGoogleFlow(thongTin: tt, coAnhMau: coAnh)
                promptFlowTuTaoGanNhat = pMoi
                oPromptFlow.text = pMoi
            }
        }
    }

    @objc func khiThayDoiThongTinSanPham() {
        luuDuLieuTabHienTai()
        capNhatGiaoDienThanhTabSanPham()
        dongBoPromptTuDongNeuChuaSuaTay()
        lenLichLuuPhien()
    }

    @objc func khiThayDoiCaiDatPoster() {
        lenLichLuuPhien()
    }

    @objc func bamChonTabSanPham(_ sender: UIButton) {
        view.endEditing(true)
        luuDuLieuTabHienTai()
        let idx = sender.tag
        guard idx >= 0, idx < danhSachSanPham.count else { return }
        chiSoSanPhamHienTai = idx
        napDuLieuTabHienTaiLenGiaoDien()
        lenLichLuuPhien()
    }

    @objc func bamThemTabSanPham() {
        view.endEditing(true)
        luuDuLieuTabHienTai()
        danhSachSanPham.append(MucSanPhamPoster())
        chiSoSanPhamHienTai = danhSachSanPham.count - 1
        napDuLieuTabHienTaiLenGiaoDien()
        lenLichLuuPhien()
    }

    @objc func bamXoaTabSanPhamHienTai() {
        view.endEditing(true)
        guard danhSachSanPham.count > 1 else { return }
        danhSachSanPham.remove(at: chiSoSanPhamHienTai)
        chiSoSanPhamHienTai = max(0, min(chiSoSanPhamHienTai, danhSachSanPham.count - 1))
        napDuLieuTabHienTaiLenGiaoDien()
        lenLichLuuPhien()
    }

    func taoTheAnhMau() -> UIView {
        let (the, stack) = taoKhungThe(tieuDe: "1. Ảnh mẫu & Tab sản phẩm (Gộp chung 1 Poster)")

        stack.addArrangedSubview(taoThanhTabSanPham())

        let khungAnh = UIView()
        khungAnh.backgroundColor = BangMauBCTD.nenTrang
        khungAnh.layer.cornerRadius = 12
        khungAnh.layer.borderWidth = 1
        khungAnh.layer.borderColor = BangMauBCTD.vienDam.cgColor
        khungAnh.clipsToBounds = true
        khungAnh.heightAnchor.constraint(equalToConstant: 200).isActive = true

        anhMauView.contentMode = .scaleAspectFit
        anhMauView.translatesAutoresizingMaskIntoConstraints = false
        khungAnh.addSubview(anhMauView)

        nhanChuaCoAnhMau.text = "Chưa chọn ảnh mẫu cho Sản phẩm 1\nBấm nút bên dưới để chọn ảnh sản phẩm từ thư viện"
        nhanChuaCoAnhMau.font = .systemFont(ofSize: 13)
        nhanChuaCoAnhMau.textColor = BangMauBCTD.chuPhu
        nhanChuaCoAnhMau.textAlignment = .center
        nhanChuaCoAnhMau.numberOfLines = 0
        nhanChuaCoAnhMau.translatesAutoresizingMaskIntoConstraints = false
        khungAnh.addSubview(nhanChuaCoAnhMau)

        NSLayoutConstraint.activate([
            anhMauView.topAnchor.constraint(equalTo: khungAnh.topAnchor),
            anhMauView.leadingAnchor.constraint(equalTo: khungAnh.leadingAnchor),
            anhMauView.trailingAnchor.constraint(equalTo: khungAnh.trailingAnchor),
            anhMauView.bottomAnchor.constraint(equalTo: khungAnh.bottomAnchor),
            nhanChuaCoAnhMau.centerXAnchor.constraint(equalTo: khungAnh.centerXAnchor),
            nhanChuaCoAnhMau.centerYAnchor.constraint(equalTo: khungAnh.centerYAnchor),
            nhanChuaCoAnhMau.leadingAnchor.constraint(equalTo: khungAnh.leadingAnchor, constant: 16),
            nhanChuaCoAnhMau.trailingAnchor.constraint(equalTo: khungAnh.trailingAnchor, constant: -16)
        ])
        stack.addArrangedSubview(khungAnh)

        cuonThuNhoAnh.showsHorizontalScrollIndicator = false
        cuonThuNhoAnh.translatesAutoresizingMaskIntoConstraints = false
        cuonThuNhoAnh.heightAnchor.constraint(equalToConstant: 66).isActive = true
        cuonThuNhoAnh.isHidden = true

        nganThuNhoAnh.axis = .horizontal
        nganThuNhoAnh.spacing = 8
        nganThuNhoAnh.alignment = .center
        nganThuNhoAnh.translatesAutoresizingMaskIntoConstraints = false
        cuonThuNhoAnh.addSubview(nganThuNhoAnh)

        NSLayoutConstraint.activate([
            nganThuNhoAnh.topAnchor.constraint(equalTo: cuonThuNhoAnh.contentLayoutGuide.topAnchor),
            nganThuNhoAnh.leadingAnchor.constraint(equalTo: cuonThuNhoAnh.contentLayoutGuide.leadingAnchor),
            nganThuNhoAnh.trailingAnchor.constraint(equalTo: cuonThuNhoAnh.contentLayoutGuide.trailingAnchor),
            nganThuNhoAnh.bottomAnchor.constraint(equalTo: cuonThuNhoAnh.contentLayoutGuide.bottomAnchor),
            nganThuNhoAnh.heightAnchor.constraint(equalTo: cuonThuNhoAnh.frameLayoutGuide.heightAnchor)
        ])
        stack.addArrangedSubview(cuonThuNhoAnh)

        nutNhapAnhMau.setTitle("📷 Chọn ảnh cho SP này", for: .normal)
        nutNhapAnhMau.titleLabel?.font = .systemFont(ofSize: 14.5, weight: .bold)
        nutNhapAnhMau.backgroundColor = BangMauBCTD.xanhChuDao
        nutNhapAnhMau.setTitleColor(.white, for: .normal)
        nutNhapAnhMau.layer.cornerRadius = 10
        nutNhapAnhMau.heightAnchor.constraint(equalToConstant: 42).isActive = true
        nutNhapAnhMau.addTarget(self, action: #selector(bamNhapAnhMau), for: .touchUpInside)

        nutXoaAnhMau.setTitle("Xoá ảnh", for: .normal)
        nutXoaAnhMau.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        nutXoaAnhMau.backgroundColor = BangMauBCTD.nenTrang
        nutXoaAnhMau.setTitleColor(.systemRed, for: .normal)
        nutXoaAnhMau.layer.cornerRadius = 10
        nutXoaAnhMau.layer.borderWidth = 1
        nutXoaAnhMau.layer.borderColor = BangMauBCTD.vienDam.cgColor
        nutXoaAnhMau.heightAnchor.constraint(equalToConstant: 42).isActive = true
        nutXoaAnhMau.widthAnchor.constraint(equalToConstant: 96).isActive = true
        nutXoaAnhMau.isHidden = true
        nutXoaAnhMau.addTarget(self, action: #selector(bamXoaAnhMau), for: .touchUpInside)

        let hangNut = UIStackView(arrangedSubviews: [nutNhapAnhMau, nutXoaAnhMau])
        hangNut.axis = .horizontal
        hangNut.spacing = 10
        stack.addArrangedSubview(hangNut)

        return the
    }

    func taoTheThongTinSanPham() -> UIView {
        let (the, stack) = taoKhungThe(tieuDe: "2. Thông tin sản phẩm đang chọn & Cài đặt Poster")

        for tf in [oTenSanPham, oGiaNiemYet, oGiaKhuyenMai, oUuDai, oLienHe, oToneMauChuDe] {
            tf.addTarget(self, action: #selector(khiThayDoiThongTinSanPham), for: .editingChanged)
        }

        stack.addArrangedSubview(taoNhanNho("Tên sản phẩm (của tab đang chọn)"))
        stack.addArrangedSubview(taoOChiTiet(oTenSanPham, goiY: "VD: Máy lạnh Daikin Inverter 1 HP"))

        let cotGiaGoc = UIStackView(arrangedSubviews: [
            taoNhanNho("Giá niêm yết"),
            taoOChiTiet(oGiaNiemYet, goiY: "VD: 11.990.000đ")
        ])
        cotGiaGoc.axis = .vertical
        cotGiaGoc.spacing = 6

        let cotGiaKM = UIStackView(arrangedSubviews: [
            taoNhanNho("Giá khuyến mãi"),
            taoOChiTiet(oGiaKhuyenMai, goiY: "VD: 8.990.000đ")
        ])
        cotGiaKM.axis = .vertical
        cotGiaKM.spacing = 6

        let hangGia = UIStackView(arrangedSubviews: [cotGiaGoc, cotGiaKM])
        hangGia.axis = .horizontal
        hangGia.spacing = 10
        hangGia.distribution = .fillEqually
        stack.addArrangedSubview(hangGia)

        stack.addArrangedSubview(taoNhanNho("Ưu đãi / Quà tặng / Trả chậm (của SP đang chọn)"))
        stack.addArrangedSubview(taoOChiTiet(oUuDai, goiY: "VD: Trả chậm 0%, miễn phí lắp đặt, tặng ống đồng"))

        stack.addArrangedSubview(taoNhanNho("Điểm nổi bật / Ghi chú thêm (của SP đang chọn)"))
        oDiemNoiBat.font = .systemFont(ofSize: 14.5)
        oDiemNoiBat.textColor = BangMauBCTD.chuChinh
        oDiemNoiBat.backgroundColor = BangMauBCTD.nenTrang
        oDiemNoiBat.layer.cornerRadius = 10
        oDiemNoiBat.layer.borderWidth = 1
        oDiemNoiBat.layer.borderColor = BangMauBCTD.vienDam.cgColor
        oDiemNoiBat.textContainerInset = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        oDiemNoiBat.heightAnchor.constraint(equalToConstant: 76).isActive = true
        oDiemNoiBat.delegate = self
        stack.addArrangedSubview(oDiemNoiBat)



        stack.addArrangedSubview(taoNhanNho("Siêu thị / Hotline / Địa chỉ (chung cho Poster)"))
        stack.addArrangedSubview(taoOChiTiet(oLienHe, goiY: "VD: ĐMX Siêu thị 76 · Hotline 09xx.xxx.xxx"))

        func taoStyleCombobox(_ btn: UIButton) {
            btn.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .semibold)
            btn.backgroundColor = BangMauBCTD.nenTrang
            btn.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
            btn.tintColor = BangMauBCTD.xanhChuDao
            btn.layer.cornerRadius = 10
            btn.layer.borderWidth = 1
            btn.layer.borderColor = BangMauBCTD.vienDam.cgColor
            btn.contentHorizontalAlignment = .left
            btn.contentEdgeInsets = UIEdgeInsets(top: 0, left: 10, bottom: 0, right: 10)
            btn.heightAnchor.constraint(equalToConstant: 42).isActive = true
            btn.showsMenuAsPrimaryAction = true
        }
        taoStyleCombobox(nutChonTyLe)
        taoStyleCombobox(nutChonModelFlow)
        capNhatComboboxTyLeVaModel()

        let cotTyLe = UIStackView(arrangedSubviews: [
            taoNhanNho("Tỷ lệ ảnh"),
            nutChonTyLe
        ])
        cotTyLe.axis = .vertical
        cotTyLe.spacing = 6
        cotTyLe.widthAnchor.constraint(equalToConstant: 112).isActive = true

        let cotModel = UIStackView(arrangedSubviews: [
            taoNhanNho("Model Google Flow"),
            nutChonModelFlow
        ])
        cotModel.axis = .vertical
        cotModel.spacing = 6

        let hangTyLeVaModel = UIStackView(arrangedSubviews: [cotTyLe, cotModel])
        hangTyLeVaModel.axis = .horizontal
        hangTyLeVaModel.spacing = 10
        hangTyLeVaModel.alignment = .fill
        stack.addArrangedSubview(hangTyLeVaModel)

        stack.addArrangedSubview(taoNhanNho("Phong cách thiết kế ảnh (Combobox + Thêm từ ảnh)"))
        nutChonPhongCach.titleLabel?.font = .systemFont(ofSize: 14, weight: .semibold)
        nutChonPhongCach.backgroundColor = BangMauBCTD.nenTrang
        nutChonPhongCach.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
        nutChonPhongCach.tintColor = BangMauBCTD.xanhChuDao
        nutChonPhongCach.layer.cornerRadius = 10
        nutChonPhongCach.layer.borderWidth = 1
        nutChonPhongCach.layer.borderColor = BangMauBCTD.vienDam.cgColor
        nutChonPhongCach.contentHorizontalAlignment = .left
        nutChonPhongCach.contentEdgeInsets = UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12)
        nutChonPhongCach.heightAnchor.constraint(equalToConstant: 42).isActive = true
        nutChonPhongCach.showsMenuAsPrimaryAction = true

        nutThemPhongCachTuAnh.setTitle("＋ Từ ảnh", for: .normal)
        nutThemPhongCachTuAnh.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        nutThemPhongCachTuAnh.backgroundColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.12)
        nutThemPhongCachTuAnh.setTitleColor(BangMauBCTD.xanhChuDao, for: .normal)
        nutThemPhongCachTuAnh.layer.cornerRadius = 10
        nutThemPhongCachTuAnh.layer.borderWidth = 1
        nutThemPhongCachTuAnh.layer.borderColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.4).cgColor
        nutThemPhongCachTuAnh.contentEdgeInsets = UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12)
        nutThemPhongCachTuAnh.heightAnchor.constraint(equalToConstant: 42).isActive = true
        nutThemPhongCachTuAnh.setContentHuggingPriority(.required, for: .horizontal)
        nutThemPhongCachTuAnh.setContentCompressionResistancePriority(.required, for: .horizontal)
        nutThemPhongCachTuAnh.addTarget(self, action: #selector(bamThemPhongCachTuAnh), for: .touchUpInside)

        nutXoaPhongCachTuyChinh.setImage(UIImage(systemName: "trash"), for: .normal)
        nutXoaPhongCachTuyChinh.tintColor = .systemRed
        nutXoaPhongCachTuyChinh.backgroundColor = UIColor.systemRed.withAlphaComponent(0.08)
        nutXoaPhongCachTuyChinh.layer.cornerRadius = 10
        nutXoaPhongCachTuyChinh.layer.borderWidth = 1
        nutXoaPhongCachTuyChinh.layer.borderColor = UIColor.systemRed.withAlphaComponent(0.35).cgColor
        nutXoaPhongCachTuyChinh.widthAnchor.constraint(equalToConstant: 42).isActive = true
        nutXoaPhongCachTuyChinh.heightAnchor.constraint(equalToConstant: 42).isActive = true
        nutXoaPhongCachTuyChinh.isHidden = true
        nutXoaPhongCachTuyChinh.addTarget(self, action: #selector(bamXoaPhongCachDangChon), for: .touchUpInside)

        let hangPhongCach = UIStackView(arrangedSubviews: [nutChonPhongCach, nutThemPhongCachTuAnh, nutXoaPhongCachTuyChinh])
        hangPhongCach.axis = .horizontal
        hangPhongCach.spacing = 8
        hangPhongCach.alignment = .fill
        stack.addArrangedSubview(hangPhongCach)
        capNhatComboboxPhongCach()

        stack.addArrangedSubview(taoNhanNho("Tone màu & Chủ đề thiết kế (tuỳ chọn)"))
        stack.addArrangedSubview(taoOChiTiet(oToneMauChuDe, goiY: "VD: Black Friday nền đen vàng neon, Tết Dương lịch đỏ vàng..."))

        return the
    }

    func taoTheHanhDong() -> UIView {
        let (the, stack) = taoKhungThe(tieuDe: "3. Prompt & Tạo ảnh Google Flow / 3 bài đăng Facebook")

        stack.addArrangedSubview(taoNhanNho("Prompt tạo ảnh (tự cập nhật theo sản phẩm, chạm để xem & sửa trực tiếp):"))
        oPromptFlow.font = .systemFont(ofSize: 14)
        oPromptFlow.textColor = BangMauBCTD.chuChinh
        oPromptFlow.backgroundColor = BangMauBCTD.nenTrang
        oPromptFlow.layer.cornerRadius = 12
        oPromptFlow.layer.borderWidth = 1
        oPromptFlow.layer.borderColor = BangMauBCTD.vienDam.cgColor
        oPromptFlow.textContainerInset = UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        oPromptFlow.isScrollEnabled = true
        oPromptFlow.heightAnchor.constraint(equalToConstant: 220).isActive = true
        oPromptFlow.delegate = self
        oPromptFlow.text = ""
        stack.addArrangedSubview(oPromptFlow)

        nutMoGoogleFlow.setTitle("🌊 Tạo ảnh Google Flow (chạy nền) + 3 bài", for: .normal)
        nutMoGoogleFlow.titleLabel?.font = .systemFont(ofSize: 15, weight: .heavy)
        nutMoGoogleFlow.backgroundColor = BangMauBCTD.xanhLaDam
        nutMoGoogleFlow.setTitleColor(.white, for: .normal)
        nutMoGoogleFlow.layer.cornerRadius = 12
        nutMoGoogleFlow.heightAnchor.constraint(equalToConstant: 48).isActive = true
        nutMoGoogleFlow.addTarget(self, action: #selector(bamMoGoogleFlow), for: .touchUpInside)
        stack.addArrangedSubview(nutMoGoogleFlow)

        nutTaoVideoFlow.setTitle("🎬 Tạo Video Google Flow (chạy nền)", for: .normal)
        nutTaoVideoFlow.titleLabel?.font = .systemFont(ofSize: 15, weight: .heavy)
        nutTaoVideoFlow.backgroundColor = .systemIndigo
        nutTaoVideoFlow.setTitleColor(.white, for: .normal)
        nutTaoVideoFlow.layer.cornerRadius = 12
        nutTaoVideoFlow.heightAnchor.constraint(equalToConstant: 46).isActive = true
        nutTaoVideoFlow.addTarget(self, action: #selector(bamTaoVideoGoogleFlow), for: .touchUpInside)
        stack.addArrangedSubview(nutTaoVideoFlow)

        nutHuyChayNen.setTitle("⏹ Dừng chạy nền Google Flow", for: .normal)
        nutHuyChayNen.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .bold)
        nutHuyChayNen.backgroundColor = UIColor.systemRed.withAlphaComponent(0.1)
        nutHuyChayNen.setTitleColor(.systemRed, for: .normal)
        nutHuyChayNen.layer.cornerRadius = 10
        nutHuyChayNen.layer.borderWidth = 1
        nutHuyChayNen.layer.borderColor = UIColor.systemRed.withAlphaComponent(0.4).cgColor
        nutHuyChayNen.heightAnchor.constraint(equalToConstant: 38).isActive = true
        nutHuyChayNen.isHidden = true
        nutHuyChayNen.addTarget(self, action: #selector(bamHuyChayNenFlow), for: .touchUpInside)
        stack.addArrangedSubview(nutHuyChayNen)

        nutCopyPromptFlow.setTitle("📋 Copy Prompt Flow", for: .normal)
        nutCopyPromptFlow.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        nutCopyPromptFlow.backgroundColor = BangMauBCTD.nenTrang
        nutCopyPromptFlow.setTitleColor(BangMauBCTD.xanhLaDam, for: .normal)
        nutCopyPromptFlow.layer.cornerRadius = 10
        nutCopyPromptFlow.layer.borderWidth = 1
        nutCopyPromptFlow.layer.borderColor = BangMauBCTD.vienDam.cgColor
        nutCopyPromptFlow.heightAnchor.constraint(equalToConstant: 38).isActive = true
        nutCopyPromptFlow.addTarget(self, action: #selector(bamCopyPromptFlow), for: .touchUpInside)

        nutHuongDanFlow.setTitle("🔒 Safari trong app", for: .normal)
        nutHuongDanFlow.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        nutHuongDanFlow.backgroundColor = BangMauBCTD.nenTrang
        nutHuongDanFlow.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
        nutHuongDanFlow.layer.cornerRadius = 10
        nutHuongDanFlow.layer.borderWidth = 1
        nutHuongDanFlow.layer.borderColor = BangMauBCTD.vienDam.cgColor
        nutHuongDanFlow.heightAnchor.constraint(equalToConstant: 38).isActive = true
        nutHuongDanFlow.addTarget(self, action: #selector(bamHuongDanFlow), for: .touchUpInside)

        let hangFlowPhu = UIStackView(arrangedSubviews: [nutCopyPromptFlow, nutHuongDanFlow])
        hangFlowPhu.axis = .horizontal
        hangFlowPhu.spacing = 10
        hangFlowPhu.distribution = .fillEqually
        stack.addArrangedSubview(hangFlowPhu)

        nutChiVietBai.setTitle("✍️ Viết 3 bài đăng Facebook (Gemini Free)", for: .normal)
        nutChiVietBai.titleLabel?.font = .systemFont(ofSize: 14.5, weight: .heavy)
        nutChiVietBai.backgroundColor = BangMauBCTD.xanhChuDao
        nutChiVietBai.setTitleColor(.white, for: .normal)
        nutChiVietBai.layer.cornerRadius = 12
        nutChiVietBai.heightAnchor.constraint(equalToConstant: 44).isActive = true
        nutChiVietBai.addTarget(self, action: #selector(bamChiVietBai), for: .touchUpInside)
        stack.addArrangedSubview(nutChiVietBai)

        nutTaoTatCa.setTitle("✨ Tạo ảnh API + 3 bài", for: .normal)
        nutTaoTatCa.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        nutTaoTatCa.backgroundColor = BangMauBCTD.nenTrang
        nutTaoTatCa.setTitleColor(BangMauBCTD.xanhChuDao, for: .normal)
        nutTaoTatCa.layer.cornerRadius = 10
        nutTaoTatCa.layer.borderWidth = 1
        nutTaoTatCa.layer.borderColor = BangMauBCTD.vienDam.cgColor
        nutTaoTatCa.heightAnchor.constraint(equalToConstant: 38).isActive = true
        nutTaoTatCa.addTarget(self, action: #selector(bamTaoTatCa), for: .touchUpInside)

        nutChiTaoAnh.setTitle("🎨 Tạo ảnh qua API", for: .normal)
        nutChiTaoAnh.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        nutChiTaoAnh.backgroundColor = BangMauBCTD.nenTrang
        nutChiTaoAnh.setTitleColor(BangMauBCTD.xanhChuDao, for: .normal)
        nutChiTaoAnh.layer.cornerRadius = 10
        nutChiTaoAnh.layer.borderWidth = 1
        nutChiTaoAnh.layer.borderColor = BangMauBCTD.vienDam.cgColor
        nutChiTaoAnh.heightAnchor.constraint(equalToConstant: 38).isActive = true
        nutChiTaoAnh.addTarget(self, action: #selector(bamChiTaoAnh), for: .touchUpInside)

        let hangPhu = UIStackView(arrangedSubviews: [nutTaoTatCa, nutChiTaoAnh])
        hangPhu.axis = .horizontal
        hangPhu.spacing = 10
        hangPhu.distribution = .fillEqually
        stack.addArrangedSubview(hangPhu)

        vongQuay.hidesWhenStopped = true
        nhanTrangThai.text = "Nhập sản phẩm rồi bấm nút Google Flow chạy nền — không cần mở trang Flow, có thể tắt màn hình chờ ảnh về app."
        nhanTrangThai.font = .systemFont(ofSize: 13)
        nhanTrangThai.textColor = BangMauBCTD.chuPhu
        nhanTrangThai.numberOfLines = 0

        let hangTT = UIStackView(arrangedSubviews: [vongQuay, nhanTrangThai])
        hangTT.axis = .horizontal
        hangTT.spacing = 8
        hangTT.alignment = .center
        stack.addArrangedSubview(hangTT)

        return the
    }

    func taoTheAnhKetQua() -> UIView {
        let (the, stack) = taoKhungThe(tieuDe: "4. Ảnh truyền thông đã tạo")
        theAnhKetQua.isHidden = true
        theAnhKetQua.translatesAutoresizingMaskIntoConstraints = false
        the.translatesAutoresizingMaskIntoConstraints = false
        theAnhKetQua.addSubview(the)
        NSLayoutConstraint.activate([
            the.topAnchor.constraint(equalTo: theAnhKetQua.topAnchor),
            the.leadingAnchor.constraint(equalTo: theAnhKetQua.leadingAnchor),
            the.trailingAnchor.constraint(equalTo: theAnhKetQua.trailingAnchor),
            the.bottomAnchor.constraint(equalTo: theAnhKetQua.bottomAnchor)
        ])

        anhKetQuaView.contentMode = .scaleAspectFit
        anhKetQuaView.backgroundColor = BangMauBCTD.nenTrang
        anhKetQuaView.layer.cornerRadius = 12
        anhKetQuaView.layer.borderWidth = 1
        anhKetQuaView.layer.borderColor = BangMauBCTD.vienDam.cgColor
        anhKetQuaView.clipsToBounds = true
        anhKetQuaView.heightAnchor.constraint(equalToConstant: 320).isActive = true
        stack.addArrangedSubview(anhKetQuaView)

        nutLuuAnh.setTitle("💾 Lưu vào ảnh", for: .normal)
        nutLuuAnh.titleLabel?.font = .systemFont(ofSize: 14, weight: .bold)
        nutLuuAnh.backgroundColor = BangMauBCTD.xanhLaDam
        nutLuuAnh.setTitleColor(.white, for: .normal)
        nutLuuAnh.layer.cornerRadius = 10
        nutLuuAnh.heightAnchor.constraint(equalToConstant: 42).isActive = true
        nutLuuAnh.addTarget(self, action: #selector(bamLuuAnh), for: .touchUpInside)

        nutChiaSeAnh.setTitle("📤 Chia sẻ / Đăng FB", for: .normal)
        nutChiaSeAnh.titleLabel?.font = .systemFont(ofSize: 14, weight: .bold)
        nutChiaSeAnh.backgroundColor = BangMauBCTD.xanhChuDao
        nutChiaSeAnh.setTitleColor(.white, for: .normal)
        nutChiaSeAnh.layer.cornerRadius = 10
        nutChiaSeAnh.heightAnchor.constraint(equalToConstant: 42).isActive = true
        nutChiaSeAnh.addTarget(self, action: #selector(bamChiaSeAnh), for: .touchUpInside)

        let hangNut = UIStackView(arrangedSubviews: [nutLuuAnh, nutChiaSeAnh])
        hangNut.axis = .horizontal
        hangNut.spacing = 10
        hangNut.distribution = .fillEqually
        stack.addArrangedSubview(hangNut)

        return theAnhKetQua
    }

    func taoTheVideoKetQua() -> UIView {
        let (the, stack) = taoKhungThe(tieuDe: "4B. Video truyền thông đã tạo (Google Flow)")
        theVideoKetQua.isHidden = true
        theVideoKetQua.translatesAutoresizingMaskIntoConstraints = false
        the.translatesAutoresizingMaskIntoConstraints = false
        theVideoKetQua.addSubview(the)
        NSLayoutConstraint.activate([
            the.topAnchor.constraint(equalTo: theVideoKetQua.topAnchor),
            the.leadingAnchor.constraint(equalTo: theVideoKetQua.leadingAnchor),
            the.trailingAnchor.constraint(equalTo: theVideoKetQua.trailingAnchor),
            the.bottomAnchor.constraint(equalTo: theVideoKetQua.bottomAnchor)
        ])

        let khungPreview = UIView()
        khungPreview.backgroundColor = .black
        khungPreview.layer.cornerRadius = 12
        khungPreview.clipsToBounds = true
        khungPreview.heightAnchor.constraint(equalToConstant: 240).isActive = true

        anhThuNhoVideoView.contentMode = .scaleAspectFit
        anhThuNhoVideoView.translatesAutoresizingMaskIntoConstraints = false
        khungPreview.addSubview(anhThuNhoVideoView)

        nutXemVideo.setTitle("▶ Xem Video", for: .normal)
        nutXemVideo.titleLabel?.font = .systemFont(ofSize: 15, weight: .bold)
        nutXemVideo.backgroundColor = UIColor.black.withAlphaComponent(0.68)
        nutXemVideo.setTitleColor(.white, for: .normal)
        nutXemVideo.layer.cornerRadius = 22
        nutXemVideo.contentEdgeInsets = UIEdgeInsets(top: 10, left: 20, bottom: 10, right: 20)
        nutXemVideo.translatesAutoresizingMaskIntoConstraints = false
        nutXemVideo.addTarget(self, action: #selector(bamXemVideo), for: .touchUpInside)
        khungPreview.addSubview(nutXemVideo)

        NSLayoutConstraint.activate([
            anhThuNhoVideoView.topAnchor.constraint(equalTo: khungPreview.topAnchor),
            anhThuNhoVideoView.leadingAnchor.constraint(equalTo: khungPreview.leadingAnchor),
            anhThuNhoVideoView.trailingAnchor.constraint(equalTo: khungPreview.trailingAnchor),
            anhThuNhoVideoView.bottomAnchor.constraint(equalTo: khungPreview.bottomAnchor),
            nutXemVideo.centerXAnchor.constraint(equalTo: khungPreview.centerXAnchor),
            nutXemVideo.centerYAnchor.constraint(equalTo: khungPreview.centerYAnchor)
        ])
        stack.addArrangedSubview(khungPreview)

        nutLuuVideo.setTitle("💾 Lưu video vào ảnh", for: .normal)
        nutLuuVideo.titleLabel?.font = .systemFont(ofSize: 14, weight: .bold)
        nutLuuVideo.backgroundColor = BangMauBCTD.xanhLaDam
        nutLuuVideo.setTitleColor(.white, for: .normal)
        nutLuuVideo.layer.cornerRadius = 10
        nutLuuVideo.heightAnchor.constraint(equalToConstant: 42).isActive = true
        nutLuuVideo.addTarget(self, action: #selector(bamLuuVideo), for: .touchUpInside)

        nutChiaSeVideo.setTitle("📤 Chia sẻ Video", for: .normal)
        nutChiaSeVideo.titleLabel?.font = .systemFont(ofSize: 14, weight: .bold)
        nutChiaSeVideo.backgroundColor = .systemIndigo
        nutChiaSeVideo.setTitleColor(.white, for: .normal)
        nutChiaSeVideo.layer.cornerRadius = 10
        nutChiaSeVideo.heightAnchor.constraint(equalToConstant: 42).isActive = true
        nutChiaSeVideo.addTarget(self, action: #selector(bamChiaSeVideo), for: .touchUpInside)

        let hangNutVideo = UIStackView(arrangedSubviews: [nutLuuVideo, nutChiaSeVideo])
        hangNutVideo.axis = .horizontal
        hangNutVideo.spacing = 10
        hangNutVideo.distribution = .fillEqually
        stack.addArrangedSubview(hangNutVideo)

        return theVideoKetQua
    }

    func taoTheBaiDangFacebook() -> UIView {
        let (the, stack) = taoKhungThe(tieuDe: "5. Kết quả bài đăng Facebook (3 phong cách)")

        chonPhongCachBai.selectedSegmentIndex = 0
        chonPhongCachBai.apportionsSegmentWidthsByContent = true
        chonPhongCachBai.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 12, weight: .semibold)], for: .normal)
        chonPhongCachBai.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 12, weight: .bold)], for: .selected)
        chonPhongCachBai.addTarget(self, action: #selector(doiPhongCachBai), for: .valueChanged)
        stack.addArrangedSubview(chonPhongCachBai)

        oBaiDangFB.font = .systemFont(ofSize: 14.5)
        oBaiDangFB.textColor = BangMauBCTD.chuChinh
        oBaiDangFB.backgroundColor = BangMauBCTD.nenTrang
        oBaiDangFB.layer.cornerRadius = 12
        oBaiDangFB.layer.borderWidth = 1
        oBaiDangFB.layer.borderColor = BangMauBCTD.vienDam.cgColor
        oBaiDangFB.textContainerInset = UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        oBaiDangFB.heightAnchor.constraint(equalToConstant: 240).isActive = true
        oBaiDangFB.delegate = self
        oBaiDangFB.text = "Nội dung bài đăng Facebook theo 3 phong cách (Hài hước, Chuyên nghiệp, Chốt sale) sẽ hiển thị ở đây sau khi tạo."
        stack.addArrangedSubview(oBaiDangFB)

        nutCopyBaiDang.setTitle("📋 Sao chép bài đăng đang chọn", for: .normal)
        nutCopyBaiDang.titleLabel?.font = .systemFont(ofSize: 14.5, weight: .bold)
        nutCopyBaiDang.backgroundColor = BangMauBCTD.nenTrang
        nutCopyBaiDang.setTitleColor(BangMauBCTD.xanhChuDao, for: .normal)
        nutCopyBaiDang.layer.cornerRadius = 10
        nutCopyBaiDang.layer.borderWidth = 1.2
        nutCopyBaiDang.layer.borderColor = BangMauBCTD.xanhChuDao.cgColor
        nutCopyBaiDang.heightAnchor.constraint(equalToConstant: 42).isActive = true
        nutCopyBaiDang.addTarget(self, action: #selector(bamCopyBaiDang), for: .touchUpInside)
        stack.addArrangedSubview(nutCopyBaiDang)

        let nutSangTabDangBai = UIButton(type: .system)
        nutSangTabDangBai.setTitle("📘 Sang tab Đăng bài Fanpage →", for: .normal)
        nutSangTabDangBai.titleLabel?.font = .systemFont(ofSize: 14.5, weight: .bold)
        nutSangTabDangBai.backgroundColor = BangMauBCTD.xanhChuDao
        nutSangTabDangBai.setTitleColor(.white, for: .normal)
        nutSangTabDangBai.layer.cornerRadius = 10
        nutSangTabDangBai.heightAnchor.constraint(equalToConstant: 42).isActive = true
        nutSangTabDangBai.addTarget(self, action: #selector(bamMoTabDangBaiFB), for: .touchUpInside)
        stack.addArrangedSubview(nutSangTabDangBai)

        return the
    }

    func taoTheXemTruocNoiDungDangFB() -> UIView {
        let (the, stack) = taoKhungThe(tieuDe: "1. Nội dung & Ảnh/Video sắp đăng")

        anhXemTruocDangFB.contentMode = .scaleAspectFit
        anhXemTruocDangFB.backgroundColor = BangMauBCTD.nenThePhu
        anhXemTruocDangFB.layer.cornerRadius = 10
        anhXemTruocDangFB.layer.borderWidth = 1
        anhXemTruocDangFB.layer.borderColor = BangMauBCTD.vienThe.cgColor
        anhXemTruocDangFB.clipsToBounds = true
        anhXemTruocDangFB.heightAnchor.constraint(equalToConstant: 170).isActive = true
        anhXemTruocDangFB.isHidden = true
        stack.addArrangedSubview(anhXemTruocDangFB)

        nhanTomTatMediaDangFB.font = .systemFont(ofSize: 12.5, weight: .semibold)
        nhanTomTatMediaDangFB.textColor = BangMauBCTD.chuPhu
        nhanTomTatMediaDangFB.numberOfLines = 0
        stack.addArrangedSubview(nhanTomTatMediaDangFB)

        nutChonAnhDangFB.setTitle("🖼️ Chọn ảnh từ máy", for: .normal)
        nutChonAnhDangFB.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        nutChonAnhDangFB.setTitleColor(BangMauBCTD.xanhChuDao, for: .normal)
        nutChonAnhDangFB.backgroundColor = BangMauBCTD.nenTrang
        nutChonAnhDangFB.layer.cornerRadius = 9
        nutChonAnhDangFB.layer.borderWidth = 1.1
        nutChonAnhDangFB.layer.borderColor = BangMauBCTD.xanhChuDao.cgColor
        nutChonAnhDangFB.contentEdgeInsets = UIEdgeInsets(top: 9, left: 10, bottom: 9, right: 10)
        nutChonAnhDangFB.addTarget(self, action: #selector(bamChonAnhDangFBTuMay), for: .touchUpInside)

        let nutVeTaoBai = UIButton(type: .system)
        nutVeTaoBai.setTitle("📝 Tạo ảnh/bài bằng AI", for: .normal)
        nutVeTaoBai.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        nutVeTaoBai.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutVeTaoBai.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutVeTaoBai.layer.cornerRadius = 9
        nutVeTaoBai.layer.borderWidth = 1
        nutVeTaoBai.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutVeTaoBai.contentEdgeInsets = UIEdgeInsets(top: 9, left: 10, bottom: 9, right: 10)
        nutVeTaoBai.addTarget(self, action: #selector(bamMoTabTaoBai), for: .touchUpInside)

        let hangNutMedia = UIStackView(arrangedSubviews: [nutChonAnhDangFB, nutVeTaoBai])
        hangNutMedia.axis = .horizontal
        hangNutMedia.spacing = 8
        hangNutMedia.distribution = .fillEqually
        stack.addArrangedSubview(hangNutMedia)

        stack.addArrangedSubview(taoNhanNho("Nội dung bài đăng (tự đồng bộ từ tab 📝 Tạo bài, có thể sửa trực tiếp):"))
        oNoiDungDangFB.font = .systemFont(ofSize: 14)
        oNoiDungDangFB.textColor = BangMauBCTD.chuChinh
        oNoiDungDangFB.backgroundColor = BangMauBCTD.nenThePhu
        oNoiDungDangFB.layer.cornerRadius = 10
        oNoiDungDangFB.layer.borderWidth = 1
        oNoiDungDangFB.layer.borderColor = BangMauBCTD.vienDam.cgColor
        oNoiDungDangFB.textContainerInset = UIEdgeInsets(top: 9, left: 9, bottom: 9, right: 9)
        oNoiDungDangFB.heightAnchor.constraint(equalToConstant: 150).isActive = true
        oNoiDungDangFB.delegate = self
        stack.addArrangedSubview(oNoiDungDangFB)

        return the
    }

    func dongBoXemTruocDangBaiFB() {
        let coAnh = (anhKetQua != nil)
        let coVideo = (videoKetQuaURL != nil && FileManager.default.fileExists(atPath: videoKetQuaURL!.path))
        anhXemTruocDangFB.image = anhKetQua
        anhXemTruocDangFB.isHidden = !coAnh

        if coAnh && coVideo {
            nhanTomTatMediaDangFB.text = "✅ Đã sẵn sàng cả Ảnh poster và Video Google Flow để đăng."
            nhanTomTatMediaDangFB.textColor = BangMauBCTD.xanhLaDam
        } else if coAnh {
            nhanTomTatMediaDangFB.text = "🖼️ Đang đính kèm ảnh poster ở trên (hoặc bấm Chọn ảnh từ máy để đổi)."
            nhanTomTatMediaDangFB.textColor = BangMauBCTD.xanhLaDam
        } else if coVideo {
            nhanTomTatMediaDangFB.text = "🎬 Đã có Video Google Flow — chọn “🎬 Video + Bài” bên dưới để đăng."
            nhanTomTatMediaDangFB.textColor = BangMauBCTD.xanhChuDaoDam
        } else {
            nhanTomTatMediaDangFB.text = "ℹ️ Chưa có ảnh/video. Bạn có thể chọn ảnh từ máy, tạo ở tab 📝 Tạo bài hoặc chọn “📝 Chỉ chữ”."
            nhanTomTatMediaDangFB.textColor = BangMauBCTD.chuPhu
        }

        let noiDung = layNoiDungBaiDangThucTe()
        if !dangDongBoTextFB && oNoiDungDangFB.text != noiDung {
            dangDongBoTextFB = true
            oNoiDungDangFB.text = noiDung
            dangDongBoTextFB = false
        }
    }

    @objc func bamChonAnhDangFBTuMay() {
        view.endEditing(true)
        dangChonAnhChoPhongCach = false
        dangChonAnhDangFB = true
        var config = PHPickerConfiguration(photoLibrary: .shared())
        config.selectionLimit = 1
        config.filter = .images
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = self
        present(picker, animated: true)
    }

    @objc func bamMoTabTaoBai() {
        thanhChuyenCheDo.selectedSegmentIndex = 0
        doiCheDoTab()
    }

    @objc func bamMoTabDangBaiFB() {
        thanhChuyenCheDo.selectedSegmentIndex = 2
        doiCheDoTab()
    }

    @objc func bamMoTabAIMessenger() {
        thanhChuyenCheDo.selectedSegmentIndex = 3
        doiCheDoTab()
    }

    func taoTheDangFanpageFacebook() -> UIView {
        let (the, stack) = taoKhungThe(tieuDe: "2. Chọn Fanpage & Đăng bài (dùng luôn Token Messenger)")

        nhanTaiKhoanFB.font = .systemFont(ofSize: 12, weight: .semibold)
        nhanTaiKhoanFB.textColor = BangMauBCTD.xanhChuDaoDam
        nhanTaiKhoanFB.numberOfLines = 0
        nhanTaiKhoanFB.lineBreakMode = .byWordWrapping
        nhanTaiKhoanFB.adjustsFontSizeToFitWidth = false
        stack.addArrangedSubview(nhanTaiKhoanFB)

        nutChonFanpageFB.contentHorizontalAlignment = .left
        nutChonFanpageFB.titleLabel?.font = .systemFont(ofSize: 13.5, weight: .semibold)
        nutChonFanpageFB.titleLabel?.numberOfLines = 0
        nutChonFanpageFB.titleLabel?.lineBreakMode = .byWordWrapping
        nutChonFanpageFB.titleLabel?.adjustsFontSizeToFitWidth = false
        nutChonFanpageFB.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
        nutChonFanpageFB.backgroundColor = BangMauBCTD.nenThePhu
        nutChonFanpageFB.layer.cornerRadius = 10
        nutChonFanpageFB.layer.borderWidth = 1
        nutChonFanpageFB.layer.borderColor = BangMauBCTD.vienDam.cgColor
        nutChonFanpageFB.contentEdgeInsets = UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        nutChonFanpageFB.addTarget(self, action: #selector(bamNutChonFanpageKhiChuaCo), for: .touchUpInside)
        stack.addArrangedSubview(nutChonFanpageFB)

        nutMoTabAIMessengerTuDangBai.setTitle("🤖 Quản lý Token ở tab AI Mess", for: .normal)
        nutMoTabAIMessengerTuDangBai.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        nutMoTabAIMessengerTuDangBai.titleLabel?.numberOfLines = 0
        nutMoTabAIMessengerTuDangBai.backgroundColor = BangMauBCTD.nenHeaderPhu
        nutMoTabAIMessengerTuDangBai.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutMoTabAIMessengerTuDangBai.layer.cornerRadius = 10
        nutMoTabAIMessengerTuDangBai.layer.borderWidth = 1.1
        nutMoTabAIMessengerTuDangBai.layer.borderColor = BangMauBCTD.vienXanhNhat.cgColor
        nutMoTabAIMessengerTuDangBai.contentEdgeInsets = UIEdgeInsets(top: 9, left: 8, bottom: 9, right: 8)
        nutMoTabAIMessengerTuDangBai.addTarget(self, action: #selector(bamMoTabAIMessenger), for: .touchUpInside)

        nutQuanLyKhoaFB.setTitle("🔐 Keychain dự phòng", for: .normal)
        nutQuanLyKhoaFB.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        nutQuanLyKhoaFB.titleLabel?.numberOfLines = 0
        nutQuanLyKhoaFB.titleLabel?.lineBreakMode = .byWordWrapping
        nutQuanLyKhoaFB.titleLabel?.adjustsFontSizeToFitWidth = false
        nutQuanLyKhoaFB.backgroundColor = BangMauBCTD.nenTrang
        nutQuanLyKhoaFB.setTitleColor(BangMauBCTD.xanhChuDao, for: .normal)
        nutQuanLyKhoaFB.layer.cornerRadius = 10
        nutQuanLyKhoaFB.layer.borderWidth = 1.1
        nutQuanLyKhoaFB.layer.borderColor = BangMauBCTD.xanhChuDao.cgColor
        nutQuanLyKhoaFB.contentEdgeInsets = UIEdgeInsets(top: 9, left: 8, bottom: 9, right: 8)
        nutQuanLyKhoaFB.addTarget(self, action: #selector(bamMoQuanLyKhoaFB), for: .touchUpInside)

        let hangQuanLyToken = UIStackView(arrangedSubviews: [nutMoTabAIMessengerTuDangBai, nutQuanLyKhoaFB])
        hangQuanLyToken.axis = .horizontal
        hangQuanLyToken.spacing = 8
        hangQuanLyToken.distribution = .fillEqually
        stack.addArrangedSubview(hangQuanLyToken)

        stack.addArrangedSubview(taoNhanNho("Nội dung đính kèm khi đăng:"))
        chonLoaiDinhKemFB.selectedSegmentIndex = 0
        chonLoaiDinhKemFB.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
        chonLoaiDinhKemFB.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 12, weight: .semibold), .foregroundColor: BangMauBCTD.chuChinh], for: .normal)
        chonLoaiDinhKemFB.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 12, weight: .bold), .foregroundColor: UIColor.white], for: .selected)
        stack.addArrangedSubview(chonLoaiDinhKemFB)

        stack.addArrangedSubview(taoNhanNho("Chế độ hiển thị khi đăng:"))
        chonCheDoDangFB.selectedSegmentIndex = 0
        chonCheDoDangFB.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
        chonCheDoDangFB.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 12, weight: .semibold), .foregroundColor: BangMauBCTD.chuChinh], for: .normal)
        chonCheDoDangFB.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 12, weight: .bold), .foregroundColor: UIColor.white], for: .selected)
        chonCheDoDangFB.addTarget(self, action: #selector(doiCheDoDangFB), for: .valueChanged)
        stack.addArrangedSubview(chonCheDoDangFB)

        nhanMoTaCheDoDangFB.font = .systemFont(ofSize: 12, weight: .medium)
        nhanMoTaCheDoDangFB.textColor = BangMauBCTD.camPhanTich
        nhanMoTaCheDoDangFB.numberOfLines = 0
        nhanMoTaCheDoDangFB.lineBreakMode = .byWordWrapping
        nhanMoTaCheDoDangFB.adjustsFontSizeToFitWidth = false
        stack.addArrangedSubview(nhanMoTaCheDoDangFB)

        nganHenGioFB.axis = .vertical
        nganHenGioFB.spacing = 6
        nganHenGioFB.isHidden = true
        chonThoiGianHenGioFB.datePickerMode = .dateAndTime
        chonThoiGianHenGioFB.locale = Locale(identifier: "vi_VN")
        chonThoiGianHenGioFB.preferredDatePickerStyle = .compact
        chonThoiGianHenGioFB.date = Date().addingTimeInterval(30 * 60)
        chonThoiGianHenGioFB.minimumDate = Date().addingTimeInterval(12 * 60)
        chonThoiGianHenGioFB.maximumDate = Date().addingTimeInterval(29 * 24 * 3600)
        let hangChonGioFB = UIStackView(arrangedSubviews: [taoNhanNho("Thời điểm đăng:"), chonThoiGianHenGioFB])
        hangChonGioFB.axis = .horizontal
        hangChonGioFB.alignment = .center
        hangChonGioFB.distribution = .equalSpacing
        nganHenGioFB.addArrangedSubview(hangChonGioFB)
        stack.addArrangedSubview(nganHenGioFB)

        nutDangLenFanpageFB.titleLabel?.font = .systemFont(ofSize: 15, weight: .bold)
        nutDangLenFanpageFB.titleLabel?.numberOfLines = 0
        nutDangLenFanpageFB.titleLabel?.lineBreakMode = .byWordWrapping
        nutDangLenFanpageFB.titleLabel?.adjustsFontSizeToFitWidth = false
        nutDangLenFanpageFB.setTitleColor(.white, for: .normal)
        nutDangLenFanpageFB.layer.cornerRadius = 11
        nutDangLenFanpageFB.contentEdgeInsets = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        nutDangLenFanpageFB.addTarget(self, action: #selector(bamDangLenFanpageFB), for: .touchUpInside)
        stack.addArrangedSubview(nutDangLenFanpageFB)

        vongQuayDangFB.hidesWhenStopped = true
        nhanTrangThaiDangFB.font = .systemFont(ofSize: 12.5, weight: .medium)
        nhanTrangThaiDangFB.textColor = BangMauBCTD.chuPhu
        nhanTrangThaiDangFB.numberOfLines = 0
        nhanTrangThaiDangFB.lineBreakMode = .byWordWrapping
        nhanTrangThaiDangFB.adjustsFontSizeToFitWidth = false
        nhanTrangThaiDangFB.text = "Tự động dùng Page Access Token đã lưu ở tab 🤖 AI Mess (Cloudflare) để đăng ảnh & bài viết mà không cần nhập lại."
        let hangTrangThaiFB = UIStackView(arrangedSubviews: [vongQuayDangFB, nhanTrangThaiDangFB])
        hangTrangThaiFB.axis = .horizontal
        hangTrangThaiFB.spacing = 8
        hangTrangThaiFB.alignment = .center
        stack.addArrangedSubview(hangTrangThaiFB)

        doiCheDoDangFB()
        return the
    }

    @objc func bamMoCaiDatAIMessenger() {
        bamMoTabAIMessenger()
    }

    @objc func napLaiDanhSachFanpageFB() {
        danhSachFanpageFB = KhoKeychainFacebookFanpage.dungChung.layDanhSachFanpage()
        xayDungDanhSachFanpageHopNhat()

        guard !dangTaiFanpageMessengerCloud else { return }
        dangTaiFanpageMessengerCloud = true
        DichVuDongBo.dungChung.taiCauHinhAIMessenger { [weak self] kq in
            DispatchQueue.main.async {
                guard let self else { return }
                self.dangTaiFanpageMessengerCloud = false
                if case .success(let res) = kq {
                    self.danhSachPageMessengerCloud = res.pages
                }
                self.xayDungDanhSachFanpageHopNhat()
            }
        }
    }

    func xayDungDanhSachFanpageHopNhat() {
        var ketQua: [MucFanpageDangBai] = []
        var daCoIds = Set<String>()

        for mp in danhSachPageMessengerCloud where mp.coToken {
            let ten = mp.tenFanpage.trimmingCharacters(in: .whitespacesAndNewlines)
            let coKC = danhSachFanpageFB.contains(where: { $0.pageId == mp.pageId })
            ketQua.append(MucFanpageDangBai(
                pageId: mp.pageId,
                tenFanpage: ten.isEmpty ? "Fanpage \(mp.pageId)" : ten,
                tokenCuoi: mp.tokenCuoi,
                dungTokenMessengerCloud: true,
                coTrongKeychain: coKC,
                batAiMessenger: mp.batAi
            ))
            daCoIds.insert(mp.pageId)
        }

        for kc in danhSachFanpageFB where !daCoIds.contains(kc.pageId) {
            let duoi = kc.moTaTokenAn.replacingOccurrences(of: "••••", with: "")
            ketQua.append(MucFanpageDangBai(
                pageId: kc.pageId,
                tenFanpage: kc.tenFanpage,
                tokenCuoi: duoi,
                dungTokenMessengerCloud: false,
                coTrongKeychain: true,
                batAiMessenger: false
            ))
            daCoIds.insert(kc.pageId)
        }

        danhSachFanpageHopNhat = ketQua
        if !danhSachFanpageHopNhat.contains(where: { $0.pageId == pageIdFBDangChon }) {
            let luuGanNhat = KhoKeychainFacebookFanpage.dungChung.layPageIdDangChon() ?? ""
            if danhSachFanpageHopNhat.contains(where: { $0.pageId == luuGanNhat }) {
                pageIdFBDangChon = luuGanNhat
            } else {
                pageIdFBDangChon = danhSachFanpageHopNhat.first?.pageId ?? ""
            }
        }

        let soMessenger = danhSachFanpageHopNhat.filter { $0.dungTokenMessengerCloud }.count
        if soMessenger > 0 {
            nhanTaiKhoanFB.text = "🤖 Tự dùng chung Token từ tab AI Mess (\(soMessenger) Fanpage đồng bộ Cloudflare — không cần nhập lại)"
            nhanTaiKhoanFB.textColor = BangMauBCTD.xanhLaDam
        } else if !danhSachFanpageHopNhat.isEmpty {
            let tenTK = KhoKeychainFacebookFanpage.dungChung.tenHienThiTaiKhoanHienTai
            nhanTaiKhoanFB.text = "🛡️ Đang dùng khóa cục bộ Keychain • Tài khoản: \(tenTK)"
            nhanTaiKhoanFB.textColor = BangMauBCTD.xanhChuDaoDam
        } else {
            nhanTaiKhoanFB.text = "⚠️ Chưa có Fanpage kết nối. Hãy thêm Page ID & Token ở tab 🤖 AI Mess để dùng chung cho cả AI & Đăng bài."
            nhanTaiKhoanFB.textColor = BangMauBCTD.camPhanTich
        }

        capNhatMenuFanpageFB()
    }

    func capNhatMenuFanpageFB() {
        if danhSachFanpageHopNhat.isEmpty {
            nutChonFanpageFB.menu = nil
            nutChonFanpageFB.showsMenuAsPrimaryAction = false
            nutChonFanpageFB.setTitle("🤖 Chưa có Fanpage — Chạm để sang tab AI Mess cài Token", for: .normal)
            return
        }
        let actions = danhSachFanpageHopNhat.map { page in
            let icon = page.dungTokenMessengerCloud ? "🤖" : "🔐"
            return UIAction(
                title: "\(icon) \(page.tenFanpage) (\(page.moTaNguon))",
                state: page.pageId == pageIdFBDangChon ? .on : .off
            ) { [weak self] _ in
                guard let self else { return }
                self.pageIdFBDangChon = page.pageId
                KhoKeychainFacebookFanpage.dungChung.luuPageIdDangChon(page.pageId)
                self.capNhatMenuFanpageFB()
            }
        }
        nutChonFanpageFB.menu = UIMenu(title: "Chọn Fanpage đăng bài", children: actions)
        nutChonFanpageFB.showsMenuAsPrimaryAction = true
        if let dangChon = danhSachFanpageHopNhat.first(where: { $0.pageId == pageIdFBDangChon }) {
            let icon = dangChon.dungTokenMessengerCloud ? "🤖" : "🔐"
            nutChonFanpageFB.setTitle("\(icon) \(dangChon.tenFanpage) • \(dangChon.moTaNguon) ▾", for: .normal)
        }
    }

    @objc func bamNutChonFanpageKhiChuaCo() {
        if danhSachFanpageHopNhat.isEmpty {
            bamMoTabAIMessenger()
        }
    }

    @objc func doiCheDoDangFB() {
        let idx = chonCheDoDangFB.selectedSegmentIndex
        nganHenGioFB.isHidden = (idx != 2)
        if idx == 0 {
            nhanMoTaCheDoDangFB.text = "🔒 Chỉ mình tôi / Quản trị viên thấy: Lưu bài vào mục Bản nháp trên Meta Business Suite để test, khách hàng hoàn toàn KHÔNG thấy."
            nhanMoTaCheDoDangFB.textColor = BangMauBCTD.camPhanTich
            nutDangLenFanpageFB.setTitle("🔒 Đăng thử Bản nháp (Chỉ mình tôi)", for: .normal)
            nutDangLenFanpageFB.backgroundColor = BangMauBCTD.camPhanTich
        } else if idx == 1 {
            nhanMoTaCheDoDangFB.text = "🌍 Công khai ngay: Bài sẽ xuất hiện trực tiếp trên bảng tin Fanpage cho mọi khách hàng xem."
            nhanMoTaCheDoDangFB.textColor = BangMauBCTD.xanhChuDaoDam
            nutDangLenFanpageFB.setTitle("🚀 Đăng công khai lên Fanpage", for: .normal)
            nutDangLenFanpageFB.backgroundColor = BangMauBCTD.xanhChuDao
        } else {
            let mocToiThieu = Date().addingTimeInterval(12 * 60)
            chonThoiGianHenGioFB.minimumDate = mocToiThieu
            chonThoiGianHenGioFB.maximumDate = Date().addingTimeInterval(29 * 24 * 3600)
            if chonThoiGianHenGioFB.date < mocToiThieu {
                chonThoiGianHenGioFB.date = Date().addingTimeInterval(30 * 60)
            }
            nhanMoTaCheDoDangFB.text = "⏰ Hẹn giờ đăng: Facebook giữ kín bài và tự động đăng công khai đúng thời điểm đã chọn (11 phút – 29 ngày)."
            nhanMoTaCheDoDangFB.textColor = BangMauBCTD.xanhLaDam
            nutDangLenFanpageFB.setTitle("⏰ Hẹn giờ đăng lên Fanpage", for: .normal)
            nutDangLenFanpageFB.backgroundColor = BangMauBCTD.xanhLaDam
        }
    }

    @objc func bamMoQuanLyKhoaFB() {
        view.endEditing(true)
        KhoKeychainFacebookFanpage.dungChung.xacThucChuThietBi { [weak self] kq in
            guard let self else { return }
            switch kq {
            case .success:
                let manHinh = ManHinhQuanLyFacebookFanpage()
                manHinh.khiThayDoiDanhSach = { [weak self] in
                    self?.napLaiDanhSachFanpageFB()
                }
                let nav = UINavigationController(rootViewController: manHinh)
                nav.modalPresentationStyle = .pageSheet
                self.present(nav, animated: true)
            case .failure(let loi):
                self.nhanTrangThaiDangFB.text = "🔒 \(loi.localizedDescription)"
                self.nhanTrangThaiDangFB.textColor = .systemOrange
            }
        }
    }

    func layNoiDungBaiDangThucTe() -> String {
        let raw = (oBaiDangFB.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if raw == Self.goiYMacDinhBaiDangFB
            || raw.hasPrefix("✍️ Đang tự động viết")
            || raw.hasPrefix("✍️ Đang viết lại") {
            return ""
        }
        return raw
    }

    @objc func bamDangLenFanpageFB() {
        view.endEditing(true)
        guard !dangDangBaiFB else { return }
        guard let fanpage = danhSachFanpageHopNhat.first(where: { $0.pageId == pageIdFBDangChon }) else {
            let tb = UIAlertController(
                title: "Chưa có Fanpage Facebook",
                message: "Bạn chưa cấu hình Page ID & Token nào. Hãy mở tab 🤖 AI Mess để lưu Token một lần duy nhất — dùng chung cho cả AI trả lời Messenger lẫn Đăng bài!",
                preferredStyle: .alert
            )
            tb.addAction(UIAlertAction(title: "Để sau", style: .cancel))
            tb.addAction(UIAlertAction(title: "Mở tab 🤖 AI Mess", style: .default) { [weak self] _ in
                self?.bamMoTabAIMessenger()
            })
            present(tb, animated: true)
            return
        }

        let noiDung = layNoiDungBaiDangThucTe()
        let loai = chonLoaiDinhKemFB.selectedSegmentIndex
        var anhGui: UIImage? = nil
        var videoGui: URL? = nil
        let tenCheDo: String

        if loai == 0 {
            guard let img = anhKetQua else {
                hienThongBao(tieuDe: "Chưa có ảnh để đăng", noiDung: "Hãy bấm “🖼️ Chọn ảnh từ máy” ở mục 1, tạo ảnh ở tab 📝 Tạo bài, hoặc chuyển sang “📝 Chỉ chữ”.")
                return
            }
            anhGui = img
            tenCheDo = "🖼️ Ảnh poster + Bài viết"
        } else if loai == 1 {
            guard let vUrl = videoKetQuaURL, FileManager.default.fileExists(atPath: vUrl.path) else {
                hienThongBao(tieuDe: "Chưa có video", noiDung: "Hãy tạo video Google Flow trước hoặc chuyển sang “🖼️ Ảnh + Bài” / “📝 Chỉ chữ”.")
                return
            }
            if !fanpage.coTrongKeychain {
                let tb = UIAlertController(
                    title: "Cần đồng bộ Token về máy để đăng Video",
                    message: "Ảnh và bài viết chữ dùng trực tiếp Token AI Messenger trên Cloudflare. Riêng Video dung lượng lớn cần tải thẳng từ iPhone, bạn chỉ cần sang tab 🤖 AI Mess dán lại Token rồi bấm Lưu 1 lần là máy sẽ tự lưu vào Keychain.",
                    preferredStyle: .alert
                )
                tb.addAction(UIAlertAction(title: "Đóng", style: .cancel))
                tb.addAction(UIAlertAction(title: "Mở tab 🤖 AI Mess", style: .default) { [weak self] _ in
                    self?.bamMoTabAIMessenger()
                })
                present(tb, animated: true)
                return
            }
            videoGui = vUrl
            tenCheDo = "🎬 Video + Bài viết"
        } else {
            guard !noiDung.isEmpty else {
                hienThongBao(tieuDe: "Chưa có nội dung bài viết", noiDung: "Hãy nhập nội dung vào ô bài đăng ở mục 1 hoặc tạo bài ở tab 📝 Tạo bài trước khi đăng.")
                return
            }
            tenCheDo = "📝 Chỉ bài viết"
        }

        let dinhDangGio = DateFormatter()
        dinhDangGio.locale = Locale(identifier: "vi_VN")
        dinhDangGio.dateFormat = "HH:mm dd/MM/yyyy"

        let cheDoDang: CheDoDangFacebook
        let tieuDeXacNhan: String
        let nutXacNhan: String
        let dongThoiGian: String

        switch chonCheDoDangFB.selectedSegmentIndex {
        case 0:
            cheDoDang = .banNhapChiMinhToi
            tieuDeXacNhan = "Xác nhận đăng thử Bản nháp?"
            nutXacNhan = "Đăng thử (Chỉ mình tôi)"
            dongThoiGian = "🔒 Bản nháp (Chỉ quản trị viên thấy trong Business Suite, khách hàng KHÔNG thấy)"
        case 2:
            let moc = chonThoiGianHenGioFB.date
            if moc.timeIntervalSinceNow < 11 * 60 {
                hienThongBao(tieuDe: "Thời gian hẹn giờ quá gần", noiDung: "Facebook yêu cầu thời điểm hẹn giờ phải cách hiện tại ít nhất 11 phút.")
                return
            }
            if moc.timeIntervalSinceNow > 29 * 24 * 3600 {
                hienThongBao(tieuDe: "Thời gian hẹn giờ quá xa", noiDung: "Facebook chỉ hỗ trợ hẹn giờ tối đa trong vòng 29 ngày tới.")
                return
            }
            cheDoDang = .henGio(moc)
            tieuDeXacNhan = "Xác nhận hẹn giờ đăng bài?"
            nutXacNhan = "Hẹn giờ đăng"
            dongThoiGian = "⏰ Hẹn giờ: \(dinhDangGio.string(from: moc))"
        default:
            cheDoDang = .congKhaiNgay
            tieuDeXacNhan = "Xác nhận đăng CÔNG KHAI lên Fanpage?"
            nutXacNhan = "Đăng công khai ngay"
            dongThoiGian = "🌍 Đăng công khai ngay trên bảng tin Fanpage"
        }

        let tomTatNoiDung = noiDung.isEmpty
            ? "(Không kèm chữ)"
            : String(noiDung.prefix(160)) + (noiDung.count > 160 ? "…" : "")

        let nguonToken = fanpage.dungTokenMessengerCloud && videoGui == nil
            ? "Token AI Messenger (Cloudflare)"
            : "Keychain cục bộ"

        let hopXacNhan = UIAlertController(
            title: tieuDeXacNhan,
            message: "Fanpage: \(fanpage.tenFanpage)\nNguồn khóa: \(nguonToken)\nHình thức: \(tenCheDo)\n\(dongThoiGian)\n\nNội dung:\n\(tomTatNoiDung)",
            preferredStyle: .alert
        )
        hopXacNhan.addAction(UIAlertAction(title: "Huỷ", style: .cancel))
        hopXacNhan.addAction(UIAlertAction(title: nutXacNhan, style: .default) { [weak self] _ in
            self?.thucThiDangLenFanpageFB(
                fanpage: fanpage,
                noiDung: noiDung,
                anh: anhGui,
                videoURL: videoGui,
                cheDo: cheDoDang
            )
        })
        present(hopXacNhan, animated: true)
    }

    func nenAnhThanhBase64ChoMessengerPublish(_ anh: UIImage) -> String? {
        return autoreleasepool {
            let maxSide: CGFloat = 1800
            let w = anh.size.width * anh.scale
            let h = anh.size.height * anh.scale
            let kichThuoc: CGSize
            if max(w, h) > maxSide, w > 10, h > 10 {
                let scale = maxSide / max(w, h)
                kichThuoc = CGSize(width: (w * scale).rounded(), height: (h * scale).rounded())
            } else {
                kichThuoc = CGSize(width: max(1, w.rounded()), height: max(1, h.rounded()))
            }
            let fmt = UIGraphicsImageRendererFormat()
            fmt.scale = 1.0
            fmt.opaque = true
            let anhVe = UIGraphicsImageRenderer(size: kichThuoc, format: fmt).image { ctx in
                UIColor.white.setFill()
                ctx.fill(CGRect(origin: .zero, size: kichThuoc))
                anh.draw(in: CGRect(origin: .zero, size: kichThuoc))
            }
            for q in [CGFloat(0.86), 0.72, 0.58] {
                if let data = anhVe.jpegData(compressionQuality: q), data.count <= 6_500_000 {
                    return data.base64EncodedString()
                }
            }
            return anhVe.jpegData(compressionQuality: 0.45)?.base64EncodedString()
        }
    }

    func thucThiDangLenFanpageFB(
        fanpage: MucFanpageDangBai,
        noiDung: String,
        anh: UIImage?,
        videoURL: URL?,
        cheDo: CheDoDangFacebook
    ) {
        dangDangBaiFB = true
        nutDangLenFanpageFB.isEnabled = false
        nutQuanLyKhoaFB.isEnabled = false
        nutMoTabAIMessengerTuDangBai.isEnabled = false
        vongQuayDangFB.startAnimating()
        nhanTrangThaiDangFB.textColor = BangMauBCTD.xanhChuDao
        let hanhDongText: String
        switch cheDo {
        case .banNhapChiMinhToi:
            hanhDongText = "⏳ Đang lưu bản nháp thử nghiệm lên Fanpage \(fanpage.tenFanpage)…"
        case .henGio:
            hanhDongText = "⏳ Đang gửi lịch hẹn giờ lên Fanpage \(fanpage.tenFanpage)…"
        case .congKhaiNgay:
            hanhDongText = videoURL != nil
                ? "⏳ Đang tải video lên Fanpage \(fanpage.tenFanpage)…"
                : (anh != nil ? "⏳ Đang tải ảnh poster lên Fanpage \(fanpage.tenFanpage)…" : "⏳ Đang gửi bài viết lên Fanpage \(fanpage.tenFanpage)…")
        }
        nhanTrangThaiDangFB.text = hanhDongText

        let xuLyKetQuaDang: (Result<(postId: String, duongDanBai: URL?, laBanNhap: Bool, laHenGio: Bool, mocHenGio: Date?), Error>) -> Void = { [weak self] ketQua in
            DispatchQueue.main.async {
                guard let self else { return }
                self.dangDangBaiFB = false
                self.nutDangLenFanpageFB.isEnabled = true
                self.nutQuanLyKhoaFB.isEnabled = true
                self.nutMoTabAIMessengerTuDangBai.isEnabled = true
                self.vongQuayDangFB.stopAnimating()

                switch ketQua {
                case .success(let kq):
                    let dinhDang = DateFormatter()
                    dinhDang.locale = Locale(identifier: "vi_VN")
                    dinhDang.dateFormat = "HH:mm dd/MM/yyyy"
                    let tieuDeTB: String
                    let thongDiep: String
                    let tenNutMo: String
                    if kq.laBanNhap {
                        tieuDeTB = "🔒 Đã lưu Bản nháp thử nghiệm"
                        thongDiep = "✅ Bài thử đã lưu vào mục Bản nháp của Fanpage \"\(fanpage.tenFanpage)\" (Mã: \(kq.postId)). Chỉ quản trị viên mới thấy trong Meta Business Suite → Nội dung → Bản nháp, khách hàng hoàn toàn không thấy."
                        tenNutMo = "🌐 Mở mục Bản nháp (Business Suite)"
                    } else if kq.laHenGio, let moc = kq.mocHenGio {
                        tieuDeTB = "⏰ Đã hẹn giờ đăng bài"
                        thongDiep = "✅ Đã hẹn giờ đăng lên Fanpage \"\(fanpage.tenFanpage)\" lúc \(dinhDang.string(from: moc))."
                        tenNutMo = "🌐 Mở mục Bài đã lên lịch"
                    } else {
                        tieuDeTB = "✅ Đã đăng công khai lên Facebook"
                        thongDiep = "✅ Đã đăng thành công lên Fanpage \"\(fanpage.tenFanpage)\"!"
                        tenNutMo = "🌐 Mở bài trên Facebook"
                    }
                    self.nhanTrangThaiDangFB.textColor = BangMauBCTD.xanhLaDam
                    self.nhanTrangThaiDangFB.text = thongDiep

                    let tb = UIAlertController(title: tieuDeTB, message: thongDiep, preferredStyle: .alert)
                    if let urlBai = kq.duongDanBai {
                        tb.addAction(UIAlertAction(title: tenNutMo, style: .default) { _ in
                            UIApplication.shared.open(urlBai)
                        })
                    }
                    tb.addAction(UIAlertAction(title: "Đóng", style: .cancel))
                    self.present(tb, animated: true)

                case .failure(let loi):
                    self.nhanTrangThaiDangFB.textColor = .systemRed
                    self.nhanTrangThaiDangFB.text = "⚠️ \(loi.localizedDescription)"
                    self.hienThongBao(tieuDe: "Chưa đăng được lên Facebook", noiDung: loi.localizedDescription)
                }
            }
        }

        // Ưu tiên đăng qua Cloudflare Worker bằng chính Page Access Token đã lưu ở tab AI Messenger (không cần Keychain trên máy)
        if videoURL == nil, fanpage.dungTokenMessengerCloud {
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                guard let self else { return }
                var payload: [String: Any] = [
                    "page_id": fanpage.pageId,
                    "message": noiDung
                ]
                let mocHenGio: Date?
                switch cheDo {
                case .banNhapChiMinhToi:
                    payload["che_do"] = "draft"
                    mocHenGio = nil
                case .congKhaiNgay:
                    payload["che_do"] = "public"
                    mocHenGio = nil
                case .henGio(let moc):
                    payload["che_do"] = "schedule"
                    payload["scheduled_publish_time"] = Int(moc.timeIntervalSince1970)
                    mocHenGio = moc
                }
                if let anh {
                    guard let b64 = self.nenAnhThanhBase64ChoMessengerPublish(anh), !b64.isEmpty else {
                        xuLyKetQuaDang(.failure(NSError.dmx("Không nén được ảnh poster để gửi lên Fanpage.")))
                        return
                    }
                    payload["image_base64"] = b64
                }

                DichVuDongBo.dungChung.dangBaiFacebookQuaMessengerToken(payload: payload) { kq in
                    switch kq {
                    case .success(let res):
                        xuLyKetQuaDang(.success((
                            postId: res.postId,
                            duongDanBai: URL(string: res.postUrl),
                            laBanNhap: res.laBanNhap,
                            laHenGio: res.laHenGio,
                            mocHenGio: mocHenGio
                        )))
                    case .failure(let loi):
                        xuLyKetQuaDang(.failure(loi))
                    }
                }
            }
            return
        }

        // Dự phòng (hoặc đăng Video): gửi trực tiếp bằng Token lưu trong iOS Keychain
        DichVuFacebookFanpage.dungChung.dangBaiLenFanpage(
            pageId: fanpage.pageId,
            noiDung: noiDung,
            anh: anh,
            videoURL: videoURL,
            cheDo: cheDo
        ) { ketQua in
            switch ketQua {
            case .success(let kq):
                xuLyKetQuaDang(.success((
                    postId: kq.postId,
                    duongDanBai: kq.duongDanBai,
                    laBanNhap: kq.laBanNhap,
                    laHenGio: kq.laHenGio,
                    mocHenGio: kq.thoiGianHenGio
                )))
            case .failure(let loi):
                xuLyKetQuaDang(.failure(loi))
            }
        }
    }
}
