import UIKit
import UniformTypeIdentifiers
import Photos

extension ManHinhThiDuaTinh {
    // MARK: - XẾP HẠNG DOANH THU SIÊU THỊ (THEO KÊNH — NẰM TRONG TAB THI ĐUA)
    func laKenhDienMay(_ kenh: String) -> Bool {
        let up = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(kenh)
        return up.contains("dml") || up.contains("dmm") || up.contains("dms") || up.contains("dmx") || up.contains("dien may")
    }

    func khopBoLocKenhST(_ kenh: String) -> Bool {
        if kenhSieuThiDangChon == "ALL" { return true }
        if kenhSieuThiDangChon == "DIEN_MAY" { return laKenhDienMay(kenh) }
        return chuanTenKenhMon(kenh) == kenhSieuThiDangChon
    }

    func nhanKenhSieuThiHienTai(cacKenhThucTe: [String]) -> String {
        if kenhSieuThiDangChon == "ALL" {
            if cacKenhThucTe.count == 1, let k = cacKenhThucTe.first {
                return "Kênh \(k)"
            }
            return "Tất cả kênh"
        }
        if kenhSieuThiDangChon == "DIEN_MAY" {
            return "Kênh Điện máy"
        }
        return "Kênh \(kenhSieuThiDangChon)"
    }

    func taoNutComboKenhSieuThi(cacKenh: [String]) -> UIButton {
        let nut = UIButton(type: .system)
        nut.backgroundColor = BangMauBCTD.nenThe
        nut.layer.cornerRadius = 10
        nut.layer.borderWidth = 1.2
        nut.layer.borderColor = BangMauBCTD.vienThe.cgColor
        nut.contentHorizontalAlignment = .fill
        nut.contentEdgeInsets = UIEdgeInsets(top: 9, left: 12, bottom: 9, right: 12)
        nut.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        nut.setTitleColor(BangMauBCTD.chuChinh, for: .normal)

        let nhan: String
        if kenhSieuThiDangChon == "ALL" {
            nhan = "🏷️  Kênh: Tất cả kênh   ⌄"
        } else if kenhSieuThiDangChon == "DIEN_MAY" {
            nhan = "⚡  Kênh: Điện máy (ĐML • ĐMM • ĐMS)   ⌄"
        } else {
            nhan = "🏷️  Kênh: \(kenhSieuThiDangChon)   ⌄"
        }
        nut.setTitle(nhan, for: .normal)

        var actions: [UIAction] = [
            UIAction(title: "Tất cả kênh", state: kenhSieuThiDangChon == "ALL" ? .on : .off) { [weak self] _ in
                self?.kenhSieuThiDangChon = "ALL"
                self?.veNoiDungHienTai()
            },
            UIAction(title: "⚡ Kênh Điện máy (ĐML, ĐMM, ĐMS)", state: kenhSieuThiDangChon == "DIEN_MAY" ? .on : .off) { [weak self] _ in
                self?.kenhSieuThiDangChon = "DIEN_MAY"
                self?.veNoiDungHienTai()
            }
        ]
        for k in cacKenh {
            actions.append(UIAction(title: "Kênh \(k)", state: kenhSieuThiDangChon == k ? .on : .off) { [weak self] _ in
                self?.kenhSieuThiDangChon = k
                self?.veNoiDungHienTai()
            })
        }
        nut.menu = UIMenu(title: "Chọn kênh siêu thị", children: actions)
        nut.showsMenuAsPrimaryAction = true
        return nut
    }

    func veTabXepHangDoanhThu(_ dl: DuLieuFileThiDuaTinh) {
        let tuKhoa = tuKhoaTinhHienTai

        let dsTheoTinh = dangChonTatCaTinh
            ? dl.sieuThi
            : dl.sieuThi.filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoa) }

        guard !dsTheoTinh.isEmpty else {
            nganNoiDung.addArrangedSubview(taoTheThongBao(
                tieuDe: "Không có dữ liệu siêu thị cho “\(tuKhoa)”",
                noiDung: "Kiểm tra lại tên tỉnh hoặc file Excel có chứa sheet Sieuthi / RT_DTHU."
            ))
            return
        }

        let cacKenhCo = BoVeAnhThiDuaTinh.sapXepTenKenh(Array(Set(dsTheoTinh.map { chuanTenKenhMon($0.kenhXepHang) })))
        if kenhSieuThiDangChon != "ALL" && kenhSieuThiDangChon != "DIEN_MAY" && !cacKenhCo.contains(kenhSieuThiDangChon) {
            kenhSieuThiDangChon = "ALL"
        }
        nganNoiDung.addArrangedSubview(taoNutComboKenhSieuThi(cacKenh: cacKenhCo))

        let dsFull = dsTheoTinh.filter { khopBoLocKenhST($0.kenhXepHang) }
        let tenTinhChuan = dangChonTatCaTinh ? "Tất cả tỉnh" : (dsFull.first?.tinh ?? tuKhoa)
        let dsLoc: [DongSieuThiTinh]
        switch boLocSTHienTai {
        case .tatCa: dsLoc = dsFull
        case .top35: dsLoc = dsFull.filter { $0.loaiXepHang == .top }
        case .bot35: dsLoc = dsFull.filter { $0.loaiXepHang == .bottom }
        }

        let soTop = dsFull.filter { $0.loaiXepHang == .top }.count
        let soBot = dsFull.filter { $0.loaiXepHang == .bottom }.count
        let soGiua = dsFull.count - soTop - soBot

        // Bộ lọc nhanh Tất cả / Top 35% / Bot 35%
        let segLoc = UISegmentedControl(items: ["Full (\(dsFull.count))", "Top 35% (\(soTop))", "Bot 35% (\(soBot))"])
        segLoc.selectedSegmentIndex = boLocSTHienTai.rawValue
        segLoc.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
        segLoc.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 12.5, weight: .bold)], for: .selected)
        segLoc.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuChinh, .font: UIFont.systemFont(ofSize: 12.5, weight: .semibold)], for: .normal)
        segLoc.addTarget(self, action: #selector(doiBoLocST(_:)), for: .valueChanged)
        nganNoiDung.addArrangedSubview(segLoc)

        // Thanh tóm tắt Top / Giữa / Bot
        let lbTomTat = UILabel()
        lbTomTat.text = "📍 \(tenTinhChuan) (\(dl.cheDo.tenHienThi)): \(dsFull.count) ST  •  Top 35%: \(soTop)  •  Giữa: \(soGiua)  •  Bot 35%: \(soBot)"
        lbTomTat.font = .systemFont(ofSize: 12.5, weight: .bold)
        lbTomTat.textColor = BangMauBCTD.xanhChuDaoDam
        lbTomTat.numberOfLines = 0
        nganNoiDung.addArrangedSubview(lbTomTat)

        // Hiển thị BẢNG siêu thị theo từng kênh (thay thế ảnh xem trước, chạm từng dòng để xem chi tiết)
        let dsHien = dsLoc
        danhSachSTDangHien = []
        if dsHien.isEmpty {
            nganNoiDung.addArrangedSubview(taoTheThongBao(
                tieuDe: "Không có siêu thị phù hợp bộ lọc",
                noiDung: "Thử chọn lại bộ lọc Full / Top 35% / Bot 35% ở phía trên."
            ))
            return
        }

        let nhomTheoKenh = Dictionary(grouping: dsHien, by: { $0.kenhXepHang })
        let cacKenh = BoVeAnhThiDuaTinh.sapXepTenKenh(Array(nhomTheoKenh.keys))

        for kenh in cacKenh {
            let dsKenh = (nhomTheoKenh[kenh] ?? []).sorted { a, b in
                if a.xepHangSo != b.xepHangSo { return a.xepHangSo < b.xepHangSo }
                return a.dkHTChinh > b.dkHTChinh
            }
            let topKenh = dsKenh.filter { $0.loaiXepHang == .top }.count
            let botKenh = dsKenh.filter { $0.loaiXepHang == .bottom }.count

            let the = UIView()
            the.backgroundColor = BangMauBCTD.nenThe
            the.layer.cornerRadius = 14
            the.layer.borderWidth = 1.2
            the.layer.borderColor = BangMauBCTD.vienThe.cgColor
            the.clipsToBounds = true

            let st = UIStackView()
            st.axis = .vertical
            st.spacing = 0
            st.translatesAutoresizingMaskIntoConstraints = false
            the.addSubview(st)
            NSLayoutConstraint.activate([
                st.topAnchor.constraint(equalTo: the.topAnchor),
                st.leadingAnchor.constraint(equalTo: the.leadingAnchor),
                st.trailingAnchor.constraint(equalTo: the.trailingAnchor),
                st.bottomAnchor.constraint(equalTo: the.bottomAnchor)
            ])

            // Header Kênh
            let hKenh = UIView()
            hKenh.backgroundColor = BangMauBCTD.xanhChuDao
            let lbKenh = UILabel()
            lbKenh.text = "KÊNH \(kenh.uppercased()) — \(dsKenh.count) ST"
            lbKenh.font = .systemFont(ofSize: 13.5, weight: .heavy)
            lbKenh.textColor = BangMauBCTD.vangSang

            let lbTopBot = UILabel()
            lbTopBot.text = "Top: \(topKenh) • Bot: \(botKenh)"
            lbTopBot.font = .systemFont(ofSize: 12, weight: .bold)
            lbTopBot.textColor = .white
            lbTopBot.setContentHuggingPriority(.required, for: .horizontal)

            let hangHKenh = UIStackView(arrangedSubviews: [lbKenh, lbTopBot])
            hangHKenh.axis = .horizontal
            hangHKenh.spacing = 8
            hangHKenh.alignment = .center
            hangHKenh.translatesAutoresizingMaskIntoConstraints = false
            hKenh.addSubview(hangHKenh)
            NSLayoutConstraint.activate([
                hangHKenh.topAnchor.constraint(equalTo: hKenh.topAnchor, constant: 9),
                hangHKenh.leadingAnchor.constraint(equalTo: hKenh.leadingAnchor, constant: 12),
                hangHKenh.trailingAnchor.constraint(equalTo: hKenh.trailingAnchor, constant: -12),
                hangHKenh.bottomAnchor.constraint(equalTo: hKenh.bottomAnchor, constant: -9)
            ])
            st.addArrangedSubview(hKenh)

            // Header cột bảng
            let hCot = UIView()
            hCot.backgroundColor = BangMauBCTD.nenThePhu
            let c1 = UILabel(); c1.text = "XH"; c1.font = .systemFont(ofSize: 11, weight: .heavy); c1.textColor = BangMauBCTD.chuPhu; c1.textAlignment = .center; c1.widthAnchor.constraint(equalToConstant: 44).isActive = true
            let c2 = UILabel(); c2.text = "SIÊU THỊ / BOSS"; c2.font = .systemFont(ofSize: 11, weight: .heavy); c2.textColor = BangMauBCTD.chuPhu
            let c3 = UILabel(); c3.text = dl.coCotDK111 ? "DK T12" : "DK %"; c3.font = .systemFont(ofSize: 11, weight: .heavy); c3.textColor = BangMauBCTD.chuPhu; c3.textAlignment = .right; c3.widthAnchor.constraint(equalToConstant: 58).isActive = true
            let c4 = UILabel(); c4.text = "HẠNG"; c4.font = .systemFont(ofSize: 11, weight: .heavy); c4.textColor = BangMauBCTD.chuPhu; c4.textAlignment = .center; c4.widthAnchor.constraint(equalToConstant: 56).isActive = true

            let hangHCot = UIStackView(arrangedSubviews: [c1, c2, c3, c4])
            hangHCot.axis = .horizontal
            hangHCot.spacing = 6
            hangHCot.alignment = .center
            hangHCot.translatesAutoresizingMaskIntoConstraints = false
            hCot.addSubview(hangHCot)
            NSLayoutConstraint.activate([
                hangHCot.topAnchor.constraint(equalTo: hCot.topAnchor, constant: 6),
                hangHCot.leadingAnchor.constraint(equalTo: hCot.leadingAnchor, constant: 8),
                hangHCot.trailingAnchor.constraint(equalTo: hCot.trailingAnchor, constant: -8),
                hangHCot.bottomAnchor.constraint(equalTo: hCot.bottomAnchor, constant: -6)
            ])
            st.addArrangedSubview(hCot)

            // Các dòng siêu thị
            for (rIdx, item) in dsKenh.enumerated() {
                let globalIdx = danhSachSTDangHien.count
                danhSachSTDangHien.append(item)

                let dong = UIControl()
                dong.tag = globalIdx
                dong.addTarget(self, action: #selector(bamDongSieuThi(_:)), for: .touchUpInside)

                let mauNen: UIColor
                let mauChuXH: UIColor
                switch item.loaiXepHang {
                case .top:
                    mauNen = BangMauBCTD.xanhDatNenDong
                    mauChuXH = BangMauBCTD.xanhDatChu
                case .bottom:
                    mauNen = BangMauBCTD.doYeuNenDong
                    mauChuXH = BangMauBCTD.doYeuChu
                case .giua:
                    mauNen = (rIdx % 2 == 0) ? BangMauBCTD.nenThe : BangMauBCTD.nenThePhu
                    mauChuXH = BangMauBCTD.chuChinh
                }
                dong.backgroundColor = mauNen

                if item.loaiXepHang != .giua {
                    let vach = UIView()
                    vach.backgroundColor = mauChuXH
                    vach.isUserInteractionEnabled = false
                    vach.translatesAutoresizingMaskIntoConstraints = false
                    dong.addSubview(vach)
                    NSLayoutConstraint.activate([
                        vach.topAnchor.constraint(equalTo: dong.topAnchor),
                        vach.bottomAnchor.constraint(equalTo: dong.bottomAnchor),
                        vach.leadingAnchor.constraint(equalTo: dong.leadingAnchor),
                        vach.widthAnchor.constraint(equalToConstant: 4)
                    ])
                }

                let lbXH = UILabel()
                lbXH.text = item.slSTTrongKenh > 0 ? "\(item.xepHangSo)/\(item.slSTTrongKenh)" : "\(item.xepHangSo)"
                lbXH.font = .systemFont(ofSize: 12, weight: .heavy)
                lbXH.textColor = mauChuXH
                lbXH.textAlignment = .center
                lbXH.widthAnchor.constraint(equalToConstant: 44).isActive = true

                let lbTen = UILabel()
                lbTen.text = item.tenST
                lbTen.font = .systemFont(ofSize: 12.5, weight: .bold)
                lbTen.textColor = BangMauBCTD.chuChinh
                lbTen.numberOfLines = 2

                let bossNgan = item.boss.replacingOccurrences(of: "BOSS_", with: "")
                let tdST = dl.thiDuaSieuThi.first { td in
                    (!item.maChiNhanh.isEmpty && td.maST == item.maChiNhanh) ||
                    BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(td.tenST) == BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(item.tenST)
                }
                let chuoiTD: String
                if let td = tdST {
                    let xhTDStr = (td.xhST > 0 && td.slST > 0) ? " • XH TD: \(td.xhST)/\(td.slST)" : ""
                    chuoiTD = " • Đạt \(td.soNHDat)/\(td.tongNH) môn\(xhTDStr)"
                } else {
                    chuoiTD = ""
                }
                let lbBoss = UILabel()
                lbBoss.text = bossNgan + chuoiTD
                lbBoss.font = .systemFont(ofSize: 11, weight: .semibold)
                lbBoss.textColor = BangMauBCTD.chuPhu
                lbBoss.numberOfLines = 2

                let cotTen = UIStackView(arrangedSubviews: [lbTen, lbBoss])
                cotTen.axis = .vertical
                cotTen.spacing = 2

                let lbDK = UILabel()
                lbDK.text = BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(item.dkHTChinh)
                lbDK.font = .systemFont(ofSize: 12.5, weight: .heavy)
                lbDK.textColor = mauChuXH
                lbDK.textAlignment = .right

                let cotDK = UIStackView(arrangedSubviews: [lbDK])
                cotDK.axis = .vertical
                cotDK.spacing = 1
                cotDK.widthAnchor.constraint(equalToConstant: 58).isActive = true
                if let dk2 = item.dkHTPhu {
                    let lbDK2 = UILabel()
                    lbDK2.text = BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(dk2)
                    lbDK2.font = .systemFont(ofSize: 10.5, weight: .semibold)
                    lbDK2.textColor = BangMauBCTD.chuPhu
                    lbDK2.textAlignment = .right
                    cotDK.addArrangedSubview(lbDK2)
                }

                let lbBadge = UILabel()
                lbBadge.font = .systemFont(ofSize: 10.5, weight: .heavy)
                lbBadge.textAlignment = .center
                lbBadge.layer.cornerRadius = 6
                lbBadge.clipsToBounds = true
                lbBadge.widthAnchor.constraint(equalToConstant: 56).isActive = true
                lbBadge.heightAnchor.constraint(equalToConstant: 22).isActive = true
                switch item.loaiXepHang {
                case .top:
                    lbBadge.text = "TOP 35%"
                    lbBadge.backgroundColor = BangMauBCTD.xanhDatChu
                    lbBadge.textColor = .white
                case .bottom:
                    lbBadge.text = "BOT 35%"
                    lbBadge.backgroundColor = BangMauBCTD.doYeuChu
                    lbBadge.textColor = .white
                case .giua:
                    lbBadge.text = "—"
                    lbBadge.backgroundColor = .clear
                    lbBadge.textColor = BangMauBCTD.chuPhu
                }

                let hangDong = UIStackView(arrangedSubviews: [lbXH, cotTen, cotDK, lbBadge])
                hangDong.axis = .horizontal
                hangDong.spacing = 6
                hangDong.alignment = .center
                hangDong.isUserInteractionEnabled = false
                hangDong.translatesAutoresizingMaskIntoConstraints = false
                dong.addSubview(hangDong)

                let ke = UIView()
                ke.backgroundColor = BangMauBCTD.vienThe
                ke.isUserInteractionEnabled = false
                ke.translatesAutoresizingMaskIntoConstraints = false
                dong.addSubview(ke)

                NSLayoutConstraint.activate([
                    hangDong.topAnchor.constraint(equalTo: dong.topAnchor, constant: 8),
                    hangDong.leadingAnchor.constraint(equalTo: dong.leadingAnchor, constant: 8),
                    hangDong.trailingAnchor.constraint(equalTo: dong.trailingAnchor, constant: -8),
                    hangDong.bottomAnchor.constraint(equalTo: dong.bottomAnchor, constant: -8),

                    ke.leadingAnchor.constraint(equalTo: dong.leadingAnchor),
                    ke.trailingAnchor.constraint(equalTo: dong.trailingAnchor),
                    ke.bottomAnchor.constraint(equalTo: dong.bottomAnchor),
                    ke.heightAnchor.constraint(equalToConstant: 0.7)
                ])

                st.addArrangedSubview(dong)
            }

            nganNoiDung.addArrangedSubview(the)
        }
    }

    func taoAnhSieuThiHienTai() -> UIImage? {
        guard let dl = duLieuDangXem else { return nil }
        let dsTheoTinh = dangChonTatCaTinh ? dl.sieuThi : dl.sieuThi.filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoaTinhHienTai) }
        let dsFull = dsTheoTinh.filter { khopBoLocKenhST($0.kenhXepHang) }
        guard !dsFull.isEmpty else { return nil }
        let dsLoc: [DongSieuThiTinh]
        switch boLocSTHienTai {
        case .tatCa: dsLoc = dsFull
        case .top35: dsLoc = dsFull.filter { $0.loaiXepHang == .top }
        case .bot35: dsLoc = dsFull.filter { $0.loaiXepHang == .bottom }
        }
        let tenTinhChuan = dangChonTatCaTinh ? "Tất cả tỉnh" : (dsFull.first?.tinh ?? tuKhoaTinhHienTai)
        let dsVe = dsLoc.isEmpty ? dsFull : dsLoc
        let cacKenhVe = BoVeAnhThiDuaTinh.sapXepTenKenh(Array(Set(dsVe.map { $0.kenhXepHang })))
        let tenKenh = nhanKenhSieuThiHienTai(cacKenhThucTe: cacKenhVe)
        let anh = BoVeAnhThiDuaTinh.veAnhSieuThiTheoKenh(
            tinh: tenTinhChuan,
            cheDo: dl.cheDo,
            thoiGian: dl.thoiGianBaoCao,
            sieuThi: dsVe,
            coCotDK111: dl.coCotDK111,
            tenKenhLoc: tenKenh
        )
        anhSieuThiHienTai = anh
        return anh
    }

    @objc func bamDongSieuThi(_ sender: UIControl) {
        let idx = sender.tag
        guard idx >= 0 && idx < danhSachSTDangHien.count else { return }
        let st = danhSachSTDangHien[idx]
        moManHinhTimSieuThi(chonTruocTenST: st.tenST)
    }

    @objc func bamMoTimSieuThi() {
        moManHinhTimSieuThi(chonTruocTenST: nil)
    }

    func moManHinhTimSieuThi(chonTruocTenST: String?) {
        guard duLieuLK != nil || duLieuRT != nil else {
            hienToast("⚠️ Anh hai nhập file Excel Lũy kế hoặc Realtime trước nhé!")
            return
        }
        let vc = ManHinhTimSieuThiVTB(
            duLieuLK: duLieuLK,
            duLieuRT: duLieuRT,
            cheDoUuTien: cheDoHienTai,
            chonTruocTenST: chonTruocTenST
        )
        present(vc, animated: true)
    }

    @objc func doiBoLocST(_ sender: UISegmentedControl) {
        boLocSTHienTai = BoLocSieuThi(rawValue: sender.selectedSegmentIndex) ?? .tatCa
        veNoiDungHienTai()
    }

    @objc func bamLuuAnhSieuThi() {
        guard let anh = taoAnhSieuThiHienTai() else { return }
        UIImageWriteToSavedPhotosAlbum(anh, self, #selector(ketQuaLuuAnh(_:didFinishSavingWithError:contextInfo:)), nil)
    }

    @objc func ketQuaLuuAnh(_ image: UIImage, didFinishSavingWithError error: Error?, contextInfo: UnsafeRawPointer) {
        if let err = error {
            hienToast("⚠️ Lỗi lưu ảnh: \(err.localizedDescription)")
        } else {
            hienToast("✅ Đã lưu ảnh Siêu thị vào Thư viện ảnh!")
        }
    }

    @objc func bamChiaSeAnhSieuThi() {
        guard let anh = taoAnhSieuThiHienTai() else { return }
        chiaSeAnh(anh)
    }

    // MARK: - TAB 3: SHEET THI ĐUA (XẾP HẠNG NHÓM + CẢNH BÁO ≥70% / <50% / 0% + BẢNG % HT)
    func timThongTinThiDua(_ dl: DuLieuFileThiDuaTinh) -> (tinh: DongThiDuaTinh, nhomSorted: [DongThiDuaTinh], hang: Int)? {
        let tuKhoa = tuKhoaTinhHienTai
        for nhom in dl.nhomThiDua {
            if let tinh = nhom.cacTinh.first(where: { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoa) }) {
                let sorted = nhom.cacTinh.sorted { a, b in
                    if a.soMonDat != b.soMonDat { return a.soMonDat > b.soMonDat }
                    return a.trungBinhPhanTram > b.trungBinhPhanTram
                }
                let hang = (sorted.firstIndex(where: { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tinh.tinh) }) ?? 0) + 1
                return (tinh, sorted, hang)
            }
        }
        return nil
    }

    func veTabThiDua(_ dl: DuLieuFileThiDuaTinh) {
        // Thanh chuyển nhanh: Thi đua Tỉnh | Xếp hạng thi đua | Xếp hạng doanh thu | Lọc theo môn
        let segTDMode = UISegmentedControl(items: ["Thi đua Tỉnh", "XH Thi đua", "XH Doanh thu", "Lọc theo môn"])
        segTDMode.apportionsSegmentWidthsByContent = true
        segTDMode.selectedSegmentIndex = cheDoTabThiDua.rawValue
        segTDMode.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
        segTDMode.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 11.0, weight: .bold)], for: .selected)
        segTDMode.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuChinh, .font: UIFont.systemFont(ofSize: 11.0, weight: .semibold)], for: .normal)
        segTDMode.addTarget(self, action: #selector(doiCheDoTabThiDua(_:)), for: .valueChanged)
        nganNoiDung.addArrangedSubview(segTDMode)

        switch cheDoTabThiDua {
        case .xepHangThiDua:
            veBangXHSieuThiTinh(dl)
            return
        case .xepHangDoanhThu:
            veTabXepHangDoanhThu(dl)
            return
        case .locTheoMon:
            veTabLocMonThiDua(dl)
            return
        case .thiDuaTinh:
            break
        }

        guard let info = timThongTinThiDua(dl) else {
            nganNoiDung.addArrangedSubview(taoTheThongBao(
                tieuDe: "Không tìm thấy tỉnh “\(tuKhoaTinhHienTai)” trong Sheet Thi đua",
                noiDung: "Kiểm tra lại tên tỉnh hoặc file Excel có chứa sheet Thidua / THIDUA."
            ))
            return
        }

        let tinh = info.tinh
        let nhomSorted = info.nhomSorted
        let hang = info.hang
        let tongNhom = nhomSorted.count

        // Nút Copy cảnh báo Thi đua (Xuất ảnh đã gộp vào nút icon góc phải trên cùng)
        let nutCopy = taoNutChinh(tieuDe: "📋 Copy Cảnh Báo Thi Đua", nen: BangMauBCTD.xanhChuDao, chu: .white)
        nutCopy.addTarget(self, action: #selector(bamCopyThiDua), for: .touchUpInside)
        nganNoiDung.addArrangedSubview(nutCopy)

        // 1. Thẻ cảnh báo xếp hạng trong Nhóm
        let mauHang: UIColor
        let iconHang: String
        if hang == 1 {
            mauHang = BangMauBCTD.xanhDatChu
            iconHang = "🏆"
        } else if hang == tongNhom {
            mauHang = BangMauBCTD.doYeuChu
            iconHang = "🚨"
        } else {
            mauHang = BangMauBCTD.vangKhaChu
            iconHang = "⚠️"
        }

        let theHang = UIView()
        theHang.backgroundColor = mauHang.withAlphaComponent(0.10)
        theHang.layer.cornerRadius = 14
        theHang.layer.borderWidth = 1.8
        theHang.layer.borderColor = mauHang.cgColor

        let stHang = UIStackView()
        stHang.axis = .vertical
        stHang.spacing = 6
        stHang.translatesAutoresizingMaskIntoConstraints = false
        theHang.addSubview(stHang)
        NSLayoutConstraint.activate([
            stHang.topAnchor.constraint(equalTo: theHang.topAnchor, constant: 12),
            stHang.leadingAnchor.constraint(equalTo: theHang.leadingAnchor, constant: 12),
            stHang.trailingAnchor.constraint(equalTo: theHang.trailingAnchor, constant: -12),
            stHang.bottomAnchor.constraint(equalTo: theHang.bottomAnchor, constant: -12)
        ])

        let lbHangTitle = UILabel()
        lbHangTitle.text = "\(iconHang) \(tinh.tenNhom): \(tinh.tinh.uppercased()) ĐANG XẾP HẠNG \(hang)/\(tongNhom) TỈNH"
        lbHangTitle.font = .systemFont(ofSize: 15, weight: .heavy)
        lbHangTitle.textColor = mauHang
        lbHangTitle.numberOfLines = 0
        stHang.addArrangedSubview(lbHangTitle)

        let lbHangSub = UILabel()
        lbHangSub.text = "Đạt \(tinh.nhDatText) môn thi đua (\(dl.cheDo.tenHienThi))"
        lbHangSub.font = .systemFont(ofSize: 13, weight: .bold)
        lbHangSub.textColor = BangMauBCTD.chuChinh
        stHang.addArrangedSubview(lbHangSub)

        for (idx, item) in nhomSorted.enumerated() {
            let laMinh = BoPhanTichExcelThiDuaTinh.khopTinh(item.tinh, tuKhoa: tinh.tinh)
            let lb = UILabel()
            lb.text = "  #\(idx + 1)  \(item.tinh) — Đạt \(item.nhDatText) môn\(laMinh ? "  👈" : "")"
            lb.font = .systemFont(ofSize: 13, weight: laMinh ? .heavy : .semibold)
            lb.textColor = laMinh ? mauHang : BangMauBCTD.chuPhu
            stHang.addArrangedSubview(lb)
        }
        nganNoiDung.addArrangedSubview(theHang)

        // Phân loại các môn
        let monDat = tinh.cacMon.filter { $0.phanTram >= 1.0 }.sorted { $0.phanTram > $1.phanTram }
        let monKeo = tinh.cacMon.filter { $0.phanTram >= 0.70 && $0.phanTram < 1.0 }.sorted { $0.phanTram > $1.phanTram }
        let mon0 = tinh.cacMon.filter { $0.phanTram <= 0.00001 }
        let monDuoi50 = tinh.cacMon.filter { $0.phanTram > 0.00001 && $0.phanTram < 0.50 }.sorted { $0.phanTram < $1.phanTram }

        // 2. Cảnh báo môn từ 70% trở lên cần tập trung kéo môn
        nganNoiDung.addArrangedSubview(taoTheCanhBaoMon(
            tieuDe: "🔥 Cần tập trung kéo môn (70% – <100%): \(monKeo.count) môn",
            phuDe: "Đã đạt ≥100%: \(monDat.count) môn (\(monDat.map { $0.tenMon }.joined(separator: ", ")))",
            cacMon: monKeo,
            mauChu: BangMauBCTD.vangKhaChu,
            mauNen: BangMauBCTD.vangKhaNenDong
        ))

        // 3. Cảnh báo môn 0%
        nganNoiDung.addArrangedSubview(taoTheCanhBaoMon(
            tieuDe: "🚨 Cảnh báo môn 0% (Chưa có số): \(mon0.count) môn",
            phuDe: mon0.isEmpty ? "Tốt! Không có môn nào 0%." : "Cần kiểm tra và đẩy số ngay lập tức.",
            cacMon: mon0,
            mauChu: BangMauBCTD.doYeuChu,
            mauNen: BangMauBCTD.doYeuNenDong
        ))

        // 4. Cảnh báo môn dưới 50% (>0% - <50%)
        nganNoiDung.addArrangedSubview(taoTheCanhBaoMon(
            tieuDe: "⚠️ Cảnh báo môn dưới 50% (>0% – <50%): \(monDuoi50.count) môn",
            phuDe: monDuoi50.isEmpty ? "Không có môn nào dưới 50%." : "Các môn đang chậm tiến độ mạnh:",
            cacMon: monDuoi50,
            mauChu: UIColor(red: 0.78, green: 0.16, blue: 0.12, alpha: 1.0),
            mauNen: UIColor(red: 1.0, green: 0.94, blue: 0.93, alpha: 1.0)
        ))

        // 5. Bảng hiển thị % hoàn thành theo môn thi đua (Chỉ tỉnh đang chọn)
        nganNoiDung.addArrangedSubview(taoBangMonThiDua(tinh: tinh))
    }

    func taoTheCanhBaoMon(
        tieuDe: String,
        phuDe: String,
        cacMon: [MonThiDuaTinh],
        mauChu: UIColor,
        mauNen: UIColor
    ) -> UIView {
        let the = UIView()
        the.backgroundColor = mauNen
        the.layer.cornerRadius = 12
        the.layer.borderWidth = 1.2
        the.layer.borderColor = mauChu.withAlphaComponent(0.45).cgColor

        let st = UIStackView()
        st.axis = .vertical
        st.spacing = 6
        st.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: the.topAnchor, constant: 10),
            st.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 12),
            st.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -12),
            st.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -10)
        ])

        let lb1 = UILabel()
        lb1.text = tieuDe
        lb1.font = .systemFont(ofSize: 13.5, weight: .heavy)
        lb1.textColor = mauChu
        lb1.numberOfLines = 0
        st.addArrangedSubview(lb1)

        if !phuDe.isEmpty {
            let lb2 = UILabel()
            lb2.text = phuDe
            lb2.font = .systemFont(ofSize: 12, weight: .semibold)
            lb2.textColor = BangMauBCTD.chuPhu
            lb2.numberOfLines = 0
            st.addArrangedSubview(lb2)
        }

        if !cacMon.isEmpty {
            let chuoi = cacMon.map { "• \($0.tenMon): \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So($0.phanTram))" }.joined(separator: "\n")
            let lbList = UILabel()
            lbList.text = chuoi
            lbList.font = .systemFont(ofSize: 13, weight: .bold)
            lbList.textColor = BangMauBCTD.chuChinh
            lbList.numberOfLines = 0
            st.addArrangedSubview(lbList)
        }

        return the
    }

    func taoBangMonThiDua(tinh: DongThiDuaTinh) -> UIView {
        let the = UIView()
        the.backgroundColor = BangMauBCTD.nenThe
        the.layer.cornerRadius = 14
        the.layer.borderWidth = 1.2
        the.layer.borderColor = BangMauBCTD.vienThe.cgColor
        the.clipsToBounds = true

        let st = UIStackView()
        st.axis = .vertical
        st.spacing = 0
        st.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: the.topAnchor),
            st.leadingAnchor.constraint(equalTo: the.leadingAnchor),
            st.trailingAnchor.constraint(equalTo: the.trailingAnchor),
            st.bottomAnchor.constraint(equalTo: the.bottomAnchor)
        ])

        // Header bảng
        let header = UIView()
        header.backgroundColor = BangMauBCTD.xanhChuDao
        let lbH = UILabel()
        lbH.text = "📊 % HOÀN THÀNH THEO MÔN THI ĐUA — \(tinh.tinh.uppercased())"
        lbH.font = .systemFont(ofSize: 13.5, weight: .heavy)
        lbH.textColor = BangMauBCTD.vangSang
        lbH.numberOfLines = 0
        lbH.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(lbH)
        NSLayoutConstraint.activate([
            lbH.topAnchor.constraint(equalTo: header.topAnchor, constant: 10),
            lbH.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 12),
            lbH.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -12),
            lbH.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -10)
        ])
        st.addArrangedSubview(header)

        let dsMon = tinh.cacMon.sorted { $0.phanTram > $1.phanTram }
        for (idx, mon) in dsMon.enumerated() {
            let dong = UIView()
            let pct = mon.phanTram

            let mauChinh: UIColor
            let nhanTrangThai: String
            let nenDong: UIColor
            if pct >= 1.0 {
                mauChinh = BangMauBCTD.xanhDatChu
                nhanTrangThai = "Đạt"
                nenDong = BangMauBCTD.xanhDatNenDong
            } else if pct >= 0.70 {
                mauChinh = BangMauBCTD.vangKhaChu
                nhanTrangThai = "Kéo môn"
                nenDong = BangMauBCTD.vangKhaNenDong
            } else if pct <= 0.00001 {
                mauChinh = BangMauBCTD.doYeuChu
                nhanTrangThai = "0%"
                nenDong = BangMauBCTD.doYeuNenDong
            } else if pct < 0.50 {
                mauChinh = BangMauBCTD.doYeuChu
                nhanTrangThai = "<50%"
                nenDong = UIColor(red: 1.0, green: 0.94, blue: 0.94, alpha: 1.0)
            } else {
                mauChinh = BangMauBCTD.xanhChuDaoDam
                nhanTrangThai = "50-69%"
                nenDong = (idx % 2 == 0) ? BangMauBCTD.nenThe : BangMauBCTD.nenThePhu
            }
            dong.backgroundColor = nenDong

            let lbTen = UILabel()
            lbTen.text = mon.tenMon
            lbTen.font = .systemFont(ofSize: 13.5, weight: .bold)
            lbTen.textColor = BangMauBCTD.chuChinh
            lbTen.numberOfLines = 1

            let lbPct = UILabel()
            lbPct.text = BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(pct)
            lbPct.font = .systemFont(ofSize: 14, weight: .heavy)
            lbPct.textColor = mauChinh
            lbPct.textAlignment = .right
            lbPct.setContentHuggingPriority(.required, for: .horizontal)

            let pill = UILabel()
            pill.text = " \(nhanTrangThai) "
            pill.font = .systemFont(ofSize: 11, weight: .heavy)
            pill.textColor = .white
            pill.backgroundColor = mauChinh
            pill.layer.cornerRadius = 6
            pill.clipsToBounds = true
            pill.textAlignment = .center
            pill.setContentHuggingPriority(.required, for: .horizontal)

            let hangTren = UIStackView(arrangedSubviews: [lbTen, lbPct, pill])
            hangTren.axis = .horizontal
            hangTren.spacing = 8
            hangTren.alignment = .center

            let thanhNen = UIView()
            thanhNen.backgroundColor = UIColor.black.withAlphaComponent(0.08)
            thanhNen.layer.cornerRadius = 3
            thanhNen.heightAnchor.constraint(equalToConstant: 6).isActive = true

            let thanhDay = UIView()
            thanhDay.backgroundColor = mauChinh
            thanhDay.layer.cornerRadius = 3
            thanhDay.translatesAutoresizingMaskIntoConstraints = false
            thanhNen.addSubview(thanhDay)
            let ratio = CGFloat(min(1.0, max(0.0, pct)))
            NSLayoutConstraint.activate([
                thanhDay.topAnchor.constraint(equalTo: thanhNen.topAnchor),
                thanhDay.bottomAnchor.constraint(equalTo: thanhNen.bottomAnchor),
                thanhDay.leadingAnchor.constraint(equalTo: thanhNen.leadingAnchor),
                thanhDay.widthAnchor.constraint(equalTo: thanhNen.widthAnchor, multiplier: max(0.001, ratio))
            ])
            thanhDay.isHidden = (ratio <= 0.0001)

            let cot = UIStackView(arrangedSubviews: [hangTren, thanhNen])
            cot.axis = .vertical
            cot.spacing = 5
            cot.translatesAutoresizingMaskIntoConstraints = false
            dong.addSubview(cot)

            let ke = UIView()
            ke.backgroundColor = BangMauBCTD.vienThe
            ke.translatesAutoresizingMaskIntoConstraints = false
            dong.addSubview(ke)

            NSLayoutConstraint.activate([
                pill.widthAnchor.constraint(greaterThanOrEqualToConstant: 56),
                pill.heightAnchor.constraint(equalToConstant: 20),

                cot.topAnchor.constraint(equalTo: dong.topAnchor, constant: 8),
                cot.leadingAnchor.constraint(equalTo: dong.leadingAnchor, constant: 12),
                cot.trailingAnchor.constraint(equalTo: dong.trailingAnchor, constant: -12),
                cot.bottomAnchor.constraint(equalTo: dong.bottomAnchor, constant: -8),

                ke.leadingAnchor.constraint(equalTo: dong.leadingAnchor),
                ke.trailingAnchor.constraint(equalTo: dong.trailingAnchor),
                ke.bottomAnchor.constraint(equalTo: dong.bottomAnchor),
                ke.heightAnchor.constraint(equalToConstant: 0.7)
            ])

            st.addArrangedSubview(dong)
        }

        return the
    }

    @objc func bamCopyThiDua() {
        guard let dl = duLieuDangXem, let info = timThongTinThiDua(dl) else { return }
        let tinh = info.tinh
        let monKeo = tinh.cacMon.filter { $0.phanTram >= 0.70 && $0.phanTram < 1.0 }.sorted { $0.phanTram > $1.phanTram }
        let mon0 = tinh.cacMon.filter { $0.phanTram <= 0.00001 }
        let monDuoi50 = tinh.cacMon.filter { $0.phanTram > 0.00001 && $0.phanTram < 0.50 }.sorted { $0.phanTram < $1.phanTram }

        var lines: [String] = [
            "⚠️ CẢNH BÁO THI ĐUA \(tinh.tinh.uppercased()) (\(dl.cheDo.tenHienThi))",
            "• \(tinh.tenNhom): Xếp hạng \(info.hang)/\(info.nhomSorted.count) tỉnh (Đạt \(tinh.nhDatText) môn)",
            "• Bảng xếp hạng nhóm: " + info.nhomSorted.enumerated().map { "#\($0.offset + 1) \($0.element.tinh) (\($0.element.nhDatText))" }.joined(separator: " | "),
            "",
            "🔥 CẦN TẬP TRUNG KÉO MÔN (70% - <100%) [\(monKeo.count) môn]:"
        ]
        if monKeo.isEmpty {
            lines.append("  (Không có)")
        } else {
            for m in monKeo {
                lines.append("  - \(m.tenMon): \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(m.phanTram))")
            }
        }
        lines.append("")
        lines.append("🚨 CẢNH BÁO MÔN 0% [\(mon0.count) môn]:")
        if mon0.isEmpty {
            lines.append("  (Không có)")
        } else {
            for m in mon0 { lines.append("  - \(m.tenMon): 0%") }
        }
        lines.append("")
        lines.append("⚠️ CẢNH BÁO MÔN DƯỚI 50% [\(monDuoi50.count) môn]:")
        if monDuoi50.isEmpty {
            lines.append("  (Không có)")
        } else {
            for m in monDuoi50 {
                lines.append("  - \(m.tenMon): \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(m.phanTram))")
            }
        }

        UIPasteboard.general.string = lines.joined(separator: "\n")
        hienToast("✅ Đã copy cảnh báo Thi đua \(tinh.tinh)!")
    }

    @objc func bamXuatAnhThiDua() {
        guard let dl = duLieuDangXem, let info = timThongTinThiDua(dl) else { return }
        let img = BoVeAnhThiDuaTinh.veAnhThiDuaTinh(
            tinh: info.tinh,
            nhomXepHang: info.nhomSorted,
            hangTrongNhom: info.hang,
            cheDo: dl.cheDo,
            thoiGian: dl.thoiGianBaoCao
        )
        chiaSeAnh(img)
    }

    @objc func doiCheDoTabThiDua(_ sender: UISegmentedControl) {
        cheDoTabThiDua = CheDoTabThiDua(rawValue: sender.selectedSegmentIndex) ?? .thiDuaTinh
        veNoiDungHienTai()
    }

    // MARK: - Lọc Môn Thi Đua Theo Môn (Sheet DATA THIDUA / DATA_THIDUA) — Xếp Hạng Top & Bottom
    func nguonDataThiDuaMon(_ dl: DuLieuFileThiDuaTinh) -> [DongDataThiDuaMon] {
        if !dl.dataThiDuaMon.isEmpty {
            return dl.dataThiDuaMon
        }
        // Fallback nếu file không có sheet DATA_THIDUA nhưng có sheet BOSS / RT_THIDUA chứa danh sách môn từng siêu thị
        var fallback: [DongDataThiDuaMon] = []
        for st in dl.thiDuaSieuThi {
            for mon in st.cacMon {
                fallback.append(DongDataThiDuaMon(
                    tinh: st.tinh,
                    kenh: st.kenh,
                    boss: st.boss,
                    maKho: st.maST,
                    tenST: st.tenST,
                    tenMon: mon.tenMon,
                    target: nil,
                    thucHien: nil,
                    phanTramHT: mon.phanTram,
                    phanTramDK: nil,
                    xepHangGoc: st.xepHangThiDua
                ))
            }
        }
        return fallback
    }

    func xepHangTopBotChoMon(_ ds: [DongDataThiDuaMon]) -> [(hang: Int, item: DongDataThiDuaMon, loai: LoaiXepHangST)] {
        let sorted = ds.sorted { a, b in
            if abs(a.phanTramHT - b.phanTramHT) > 0.00001 { return a.phanTramHT > b.phanTramHT }
            let dkA = a.phanTramDK ?? -1
            let dkB = b.phanTramDK ?? -1
            if abs(dkA - dkB) > 0.00001 { return dkA > dkB }
            return a.tenST.localizedCaseInsensitiveCompare(b.tenST) == .orderedAscending
        }
        let n = sorted.count
        let soTop = n >= 3 ? max(1, Int(round(Double(n) * 0.35))) : (n > 0 ? 1 : 0)
        let soBot = n >= 3 ? max(1, Int(round(Double(n) * 0.35))) : (n >= 2 ? 1 : 0)

        return sorted.enumerated().map { idx, item in
            let loai: LoaiXepHangST
            if idx < soTop && item.phanTramHT > 0.00001 {
                loai = .top
            } else if idx >= n - soBot {
                loai = .bottom
            } else {
                loai = .giua
            }
            return (hang: idx + 1, item: item, loai: loai)
        }
    }

    func chuanTenKenhMon(_ raw: String) -> String {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return s.isEmpty ? "KHÁC" : s
    }

    func nhomVaXepHangTheoKenh(
        _ dsCuaMon: [DongDataThiDuaMon]
    ) -> [(kenh: String, dsXepHang: [(hang: Int, item: DongDataThiDuaMon, loai: LoaiXepHangST)])] {
        let grouped = Dictionary(grouping: dsCuaMon, by: { chuanTenKenhMon($0.kenh) })
        let cacKenh = BoVeAnhThiDuaTinh.sapXepTenKenh(Array(grouped.keys))
        return cacKenh.map { kenh in
            let ds = grouped[kenh] ?? []
            return (kenh: kenh, dsXepHang: xepHangTopBotChoMon(ds))
        }
    }

    func veTabLocMonThiDua(_ dl: DuLieuFileThiDuaTinh) {
        let tatCaBanGhi = nguonDataThiDuaMon(dl)
        guard !tatCaBanGhi.isEmpty else {
            nganNoiDung.addArrangedSubview(taoTheThongBao(
                tieuDe: "Chưa có dữ liệu sheet DATA THIDUA",
                noiDung: "Hãy nạp file Excel có chứa sheet DATA_THIDUA (hoặc DATA THIDUA) để lọc môn thi đua theo từng siêu thị."
            ))
            return
        }

        let cacTinhCo = Set(tatCaBanGhi.map { BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem($0.tinh) }.filter { !$0.isEmpty })
        let coNhieuTinh = cacTinhCo.count > 1

        let duLieuTheoPhamVi: [DongDataThiDuaMon]
        if coNhieuTinh && !dangChonTatCaTinh {
            let locTinh = tatCaBanGhi.filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoaTinhHienTai) }
            duLieuTheoPhamVi = locTinh.isEmpty ? tatCaBanGhi : locTinh
        } else {
            duLieuTheoPhamVi = tatCaBanGhi
        }

        var dsMon: [String] = []
        var daCoMon = Set<String>()
        for r in duLieuTheoPhamVi {
            let key = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(r.tenMon)
            if !key.isEmpty && !daCoMon.contains(key) {
                daCoMon.insert(key)
                dsMon.append(r.tenMon)
            }
        }

        guard !dsMon.isEmpty else {
            nganNoiDung.addArrangedSubview(taoTheThongBao(
                tieuDe: "Không tìm thấy cột môn thi đua",
                noiDung: "Không nhận diện được danh sách môn thi đua trong sheet DATA THIDUA."
            ))
            return
        }

        if monThiDuaDangChon.isEmpty || !dsMon.contains(where: { BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem($0) == BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(monThiDuaDangChon) }) {
            monThiDuaDangChon = dsMon[0]
        }

        let khoaMon = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(monThiDuaDangChon)
        let dsCuaMon = duLieuTheoPhamVi.filter { BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem($0.tenMon) == khoaMon }
        let tatCaNhomKenh = nhomVaXepHangTheoKenh(dsCuaMon)
        let dsTenKenh = tatCaNhomKenh.map { $0.kenh }

        if kenhLocMonDangChon != "ALL" && !dsTenKenh.contains(kenhLocMonDangChon) {
            kenhLocMonDangChon = "ALL"
        }

        let nhomKenhDangXem = kenhLocMonDangChon == "ALL"
            ? tatCaNhomKenh
            : tatCaNhomKenh.filter { $0.kenh == kenhLocMonDangChon }

        let tongST = nhomKenhDangXem.reduce(0) { $0 + $1.dsXepHang.count }
        let tongTop = nhomKenhDangXem.reduce(0) { $0 + $1.dsXepHang.filter { $0.loai == .top }.count }
        let tongGiua = nhomKenhDangXem.reduce(0) { $0 + $1.dsXepHang.filter { $0.loai == .giua }.count }
        let tongBot = nhomKenhDangXem.reduce(0) { $0 + $1.dsXepHang.filter { $0.loai == .bottom }.count }
        let tongDat = nhomKenhDangXem.reduce(0) { $0 + $1.dsXepHang.filter { $0.item.phanTramHT >= 1.0 }.count }

        // 1. Thẻ điều khiển: Combobox chọn môn + Combobox chọn kênh + Top/Bottom
        let theDieuKhien = UIView()
        theDieuKhien.backgroundColor = BangMauBCTD.nenThe
        theDieuKhien.layer.cornerRadius = 14
        theDieuKhien.layer.borderWidth = 1
        theDieuKhien.layer.borderColor = BangMauBCTD.vienThe.cgColor

        let stDK = UIStackView()
        stDK.axis = .vertical
        stDK.spacing = 10
        stDK.translatesAutoresizingMaskIntoConstraints = false
        theDieuKhien.addSubview(stDK)
        NSLayoutConstraint.activate([
            stDK.topAnchor.constraint(equalTo: theDieuKhien.topAnchor, constant: 12),
            stDK.leadingAnchor.constraint(equalTo: theDieuKhien.leadingAnchor, constant: 12),
            stDK.trailingAnchor.constraint(equalTo: theDieuKhien.trailingAnchor, constant: -12),
            stDK.bottomAnchor.constraint(equalTo: theDieuKhien.bottomAnchor, constant: -12)
        ])

        let lbChonMon = UILabel()
        lbChonMon.text = "🎯 Chọn môn thi đua (\(dsMon.count) môn • chia theo kênh ST)"
        lbChonMon.font = .systemFont(ofSize: 12.5, weight: .bold)
        lbChonMon.textColor = BangMauBCTD.chuPhu
        stDK.addArrangedSubview(lbChonMon)

        let nutComboMon = UIButton(type: .system)
        nutComboMon.backgroundColor = BangMauBCTD.nenThePhu
        nutComboMon.layer.cornerRadius = 10
        nutComboMon.layer.borderWidth = 1.4
        nutComboMon.layer.borderColor = BangMauBCTD.xanhChuDao.withAlphaComponent(0.55).cgColor
        nutComboMon.contentHorizontalAlignment = .fill
        nutComboMon.contentEdgeInsets = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
        nutComboMon.titleLabel?.font = .systemFont(ofSize: 14, weight: .heavy)
        nutComboMon.titleLabel?.lineBreakMode = .byTruncatingTail
        nutComboMon.setTitleColor(BangMauBCTD.xanhChuDaoDam, for: .normal)
        nutComboMon.setTitle("📌  \(monThiDuaDangChon)   ⌄", for: .normal)

        let menuActions = dsMon.map { tenMon in
            UIAction(
                title: tenMon,
                state: BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(tenMon) == BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(monThiDuaDangChon) ? .on : .off
            ) { [weak self] _ in
                self?.monThiDuaDangChon = tenMon
                self?.veNoiDungHienTai()
            }
        }
        nutComboMon.menu = UIMenu(title: "Chọn môn thi đua", children: menuActions)
        nutComboMon.showsMenuAsPrimaryAction = true
        stDK.addArrangedSubview(nutComboMon)

        // Đồng bộ nút ghim chọn môn cố định khi cuộn xuống
        nutComboMonTrongNoiDung = nutComboMon
        nutComboMonGhim.setTitle("📌  \(monThiDuaDangChon)   ⌄", for: .normal)
        nutComboMonGhim.menu = UIMenu(title: "Chọn môn thi đua", children: menuActions)
        DispatchQueue.main.async { [weak self] in
            self?.capNhatTrangThaiGhimMon()
        }

        // Combobox lọc nhanh theo Kênh (Tất cả kênh / ĐML / ĐMM / ĐMS / TGD...)
        if dsTenKenh.count > 1 {
            let nutComboKenh = UIButton(type: .system)
            nutComboKenh.backgroundColor = BangMauBCTD.nenThePhu
            nutComboKenh.layer.cornerRadius = 10
            nutComboKenh.layer.borderWidth = 1.2
            nutComboKenh.layer.borderColor = BangMauBCTD.vienThe.cgColor
            nutComboKenh.contentHorizontalAlignment = .fill
            nutComboKenh.contentEdgeInsets = UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
            nutComboKenh.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
            nutComboKenh.setTitleColor(BangMauBCTD.chuChinh, for: .normal)
            let nhanKenh = kenhLocMonDangChon == "ALL"
                ? "🏷️  Kênh: Tất cả (\(dsTenKenh.joined(separator: ", ")))   ⌄"
                : "🏷️  Kênh: \(kenhLocMonDangChon)   ⌄"
            nutComboKenh.setTitle(nhanKenh, for: .normal)

            var kenhActions: [UIAction] = [
                UIAction(title: "Tất cả kênh (\(dsTenKenh.count) kênh)", state: kenhLocMonDangChon == "ALL" ? .on : .off) { [weak self] _ in
                    self?.kenhLocMonDangChon = "ALL"
                    self?.veNoiDungHienTai()
                }
            ]
            for nk in tatCaNhomKenh {
                kenhActions.append(UIAction(
                    title: "Kênh \(nk.kenh) (\(nk.dsXepHang.count) ST)",
                    state: kenhLocMonDangChon == nk.kenh ? .on : .off
                ) { [weak self] _ in
                    self?.kenhLocMonDangChon = nk.kenh
                    self?.veNoiDungHienTai()
                })
            }
            nutComboKenh.menu = UIMenu(title: "Lọc theo kênh siêu thị", children: kenhActions)
            nutComboKenh.showsMenuAsPrimaryAction = true
            stDK.addArrangedSubview(nutComboKenh)
        }

        let segTopBot = UISegmentedControl(items: [
            "Tất cả (\(tongST))",
            "🏆 Top (\(tongTop))",
            "🔻 Bottom (\(tongBot))"
        ])
        segTopBot.selectedSegmentIndex = boLocTopBotMon
        segTopBot.selectedSegmentTintColor = BangMauBCTD.xanhChuDao
        segTopBot.setTitleTextAttributes([.foregroundColor: UIColor.white, .font: UIFont.systemFont(ofSize: 12, weight: .bold)], for: .selected)
        segTopBot.setTitleTextAttributes([.foregroundColor: BangMauBCTD.chuChinh, .font: UIFont.systemFont(ofSize: 12, weight: .semibold)], for: .normal)
        segTopBot.addTarget(self, action: #selector(doiBoLocTopBotMon(_:)), for: .valueChanged)
        stDK.addArrangedSubview(segTopBot)

        let lbTomTat = UILabel()
        lbTomTat.text = "📊 Đạt ≥100%: \(tongDat)/\(tongST) ST  •  Top: \(tongTop)  •  Giữa: \(tongGiua)  •  Bottom: \(tongBot)"
        lbTomTat.font = .systemFont(ofSize: 12, weight: .semibold)
        lbTomTat.textColor = BangMauBCTD.chuPhu
        lbTomTat.numberOfLines = 0
        stDK.addArrangedSubview(lbTomTat)

        let nutCopyMon = taoNutChinh(tieuDe: "📋 Copy Xếp Hạng Top/Bottom Theo Kênh", nen: BangMauBCTD.vangSang, chu: BangMauBCTD.chuTrenNenVang)
        nutCopyMon.addTarget(self, action: #selector(bamCopyXepHangMonThiDua), for: .touchUpInside)
        stDK.addArrangedSubview(nutCopyMon)

        nganNoiDung.addArrangedSubview(theDieuKhien)

        // 2. Render từng bảng xếp hạng riêng cho mỗi kênh siêu thị (ĐML, ĐMM, ĐMS, TGD...)
        let tieuDeLoc = boLocTopBotMon == 1 ? "TOP" : (boLocTopBotMon == 2 ? "BOTTOM" : "TOP & BOTTOM")

        for nhom in nhomKenhDangXem {
            let dsHienThi: [(hang: Int, item: DongDataThiDuaMon, loai: LoaiXepHangST)]
            if boLocTopBotMon == 1 {
                dsHienThi = nhom.dsXepHang.filter { $0.loai == .top }
            } else if boLocTopBotMon == 2 {
                dsHienThi = nhom.dsXepHang.filter { $0.loai == .bottom }.reversed()
            } else {
                dsHienThi = nhom.dsXepHang
            }
            if dsHienThi.isEmpty { continue }

            let kTop = nhom.dsXepHang.filter { $0.loai == .top }.count
            let kBot = nhom.dsXepHang.filter { $0.loai == .bottom }.count

            let theBang = UIView()
            theBang.backgroundColor = BangMauBCTD.nenThe
            theBang.layer.cornerRadius = 14
            theBang.layer.borderWidth = 1
            theBang.layer.borderColor = BangMauBCTD.vienThe.cgColor
            theBang.clipsToBounds = true

            let stBang = UIStackView()
            stBang.axis = .vertical
            stBang.spacing = 0
            stBang.translatesAutoresizingMaskIntoConstraints = false
            theBang.addSubview(stBang)
            NSLayoutConstraint.activate([
                stBang.topAnchor.constraint(equalTo: theBang.topAnchor),
                stBang.leadingAnchor.constraint(equalTo: theBang.leadingAnchor),
                stBang.trailingAnchor.constraint(equalTo: theBang.trailingAnchor),
                stBang.bottomAnchor.constraint(equalTo: theBang.bottomAnchor)
            ])

            let header = UIView()
            header.backgroundColor = BangMauBCTD.xanhChuDao
            let lbH = UILabel()
            lbH.text = "🏷️ KÊNH \(nhom.kenh.uppercased()) • \(tieuDeLoc) (\(dsHienThi.count)/\(nhom.dsXepHang.count) ST • Top \(kTop) • Bot \(kBot))"
            lbH.font = .systemFont(ofSize: 12.5, weight: .heavy)
            lbH.textColor = BangMauBCTD.vangSang
            lbH.numberOfLines = 0
            lbH.translatesAutoresizingMaskIntoConstraints = false
            header.addSubview(lbH)
            NSLayoutConstraint.activate([
                lbH.topAnchor.constraint(equalTo: header.topAnchor, constant: 9),
                lbH.leadingAnchor.constraint(equalTo: header.leadingAnchor, constant: 12),
                lbH.trailingAnchor.constraint(equalTo: header.trailingAnchor, constant: -12),
                lbH.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -9)
            ])
            stBang.addArrangedSubview(header)

            for (idx, row) in dsHienThi.enumerated() {
                let item = row.item
                let dong = UIView()
                let mauNhan: UIColor
                let tenBadge: String
                let nenDong: UIColor
                switch row.loai {
                case .top:
                    mauNhan = BangMauBCTD.xanhDatChu
                    tenBadge = "TOP"
                    nenDong = BangMauBCTD.xanhDatNenDong
                case .bottom:
                    mauNhan = BangMauBCTD.doYeuChu
                    tenBadge = "BOT"
                    nenDong = BangMauBCTD.doYeuNenDong
                case .giua:
                    mauNhan = BangMauBCTD.vangKhaChu
                    tenBadge = "GIỮA"
                    nenDong = (idx % 2 == 0) ? BangMauBCTD.nenThe : BangMauBCTD.nenThePhu
                }
                dong.backgroundColor = nenDong

                let lbXH = UILabel()
                lbXH.text = "#\(row.hang)"
                lbXH.font = .monospacedDigitSystemFont(ofSize: 13, weight: .heavy)
                lbXH.textColor = mauNhan
                lbXH.textAlignment = .center
                lbXH.widthAnchor.constraint(equalToConstant: 34).isActive = true

                let lbTen = UILabel()
                lbTen.text = item.tenST
                lbTen.font = .systemFont(ofSize: 13, weight: .bold)
                lbTen.textColor = BangMauBCTD.chuChinh
                lbTen.numberOfLines = 2

                var phuParts: [String] = []
                if !item.maKho.isEmpty { phuParts.append("Mã \(item.maKho)") }
                if !item.boss.isEmpty { phuParts.append(item.boss) }
                if dangChonTatCaTinh && !item.tinh.isEmpty { phuParts.append(item.tinh) }
                if let dk = item.phanTramDK {
                    phuParts.append("DK \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(dk))")
                }

                let lbPhu = UILabel()
                lbPhu.text = phuParts.joined(separator: " • ")
                lbPhu.font = .systemFont(ofSize: 11, weight: .medium)
                lbPhu.textColor = BangMauBCTD.chuPhu
                lbPhu.numberOfLines = 1

                let cotTen = UIStackView(arrangedSubviews: phuParts.isEmpty ? [lbTen] : [lbTen, lbPhu])
                cotTen.axis = .vertical
                cotTen.spacing = 2

                let lbPct = UILabel()
                lbPct.text = BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(item.phanTramHT)
                lbPct.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .heavy)
                lbPct.textColor = mauNhan
                lbPct.textAlignment = .right
                lbPct.setContentHuggingPriority(.required, for: .horizontal)

                let badge = UILabel()
                badge.text = " \(tenBadge) "
                badge.font = .systemFont(ofSize: 10.5, weight: .heavy)
                badge.textColor = .white
                badge.backgroundColor = mauNhan
                badge.layer.cornerRadius = 5
                badge.clipsToBounds = true
                badge.textAlignment = .center
                badge.widthAnchor.constraint(greaterThanOrEqualToConstant: 40).isActive = true

                let cotPhai = UIStackView(arrangedSubviews: [lbPct, badge])
                cotPhai.axis = .vertical
                cotPhai.spacing = 3
                cotPhai.alignment = .trailing
                cotPhai.setContentHuggingPriority(.required, for: .horizontal)

                let hang = UIStackView(arrangedSubviews: [lbXH, cotTen, cotPhai])
                hang.axis = .horizontal
                hang.spacing = 8
                hang.alignment = .center
                hang.translatesAutoresizingMaskIntoConstraints = false
                dong.addSubview(hang)
                NSLayoutConstraint.activate([
                    hang.topAnchor.constraint(equalTo: dong.topAnchor, constant: 8),
                    hang.leadingAnchor.constraint(equalTo: dong.leadingAnchor, constant: 8),
                    hang.trailingAnchor.constraint(equalTo: dong.trailingAnchor, constant: -10),
                    hang.bottomAnchor.constraint(equalTo: dong.bottomAnchor, constant: -8)
                ])

                stBang.addArrangedSubview(dong)
                if idx < dsHienThi.count - 1 {
                    let line = UIView()
                    line.backgroundColor = BangMauBCTD.vienThe
                    line.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
                    stBang.addArrangedSubview(line)
                }
            }

            nganNoiDung.addArrangedSubview(theBang)
        }
    }

    @objc func doiBoLocTopBotMon(_ sender: UISegmentedControl) {
        boLocTopBotMon = sender.selectedSegmentIndex
        veNoiDungHienTai()
    }

    @objc func bamCopyXepHangMonThiDua() {
        guard let dl = duLieuDangXem else { return }
        let tatCa = nguonDataThiDuaMon(dl)
        let cacTinhCo = Set(tatCa.map { BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem($0.tinh) }.filter { !$0.isEmpty })
        let theoPhamVi = (cacTinhCo.count > 1 && !dangChonTatCaTinh)
            ? tatCa.filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoaTinhHienTai) }
            : tatCa
        let khoaMon = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(monThiDuaDangChon)
        let dsCuaMon = theoPhamVi.filter { BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem($0.tenMon) == khoaMon }
        let tatCaNhomKenh = nhomVaXepHangTheoKenh(dsCuaMon)
        let nhomCanCopy = kenhLocMonDangChon == "ALL"
            ? tatCaNhomKenh
            : tatCaNhomKenh.filter { $0.kenh == kenhLocMonDangChon }
        guard !nhomCanCopy.isEmpty else { return }

        let phamViText = (cacTinhCo.count > 1 && !dangChonTatCaTinh) ? tuKhoaTinhHienTai : "Tất cả ST"
        var lines: [String] = [
            "🎯 XẾP HẠNG MÔN: \(monThiDuaDangChon.uppercased()) (\(phamViText) • \(dl.cheDo.tenHienThi))"
        ]
        for nhom in nhomCanCopy {
            let topList = nhom.dsXepHang.filter { $0.loai == .top }
            let botList = nhom.dsXepHang.filter { $0.loai == .bottom }.reversed()
            lines.append("")
            lines.append("🏷️ KÊNH \(nhom.kenh.uppercased()) (\(nhom.dsXepHang.count) ST):")
            lines.append("  🏆 TOP (\(topList.count) ST):")
            for r in topList {
                lines.append("    #\(r.hang) \(r.item.tenST): \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(r.item.phanTramHT))")
            }
            lines.append("  🔻 BOTTOM (\(botList.count) ST):")
            for r in botList {
                lines.append("    #\(r.hang) \(r.item.tenST): \(BoPhanTichExcelThiDuaTinh.dinhDangPhanTram1So(r.item.phanTramHT))")
            }
        }
        UIPasteboard.general.string = lines.joined(separator: "\n")
        hienToast("✅ Đã copy Top/Bottom theo kênh môn \(monThiDuaDangChon)!")
    }

    @objc func bamXuatAnhLocMonThiDua() {
        guard let dl = duLieuDangXem else { return }
        let tatCa = nguonDataThiDuaMon(dl)
        let cacTinhCo = Set(tatCa.map { BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem($0.tinh) }.filter { !$0.isEmpty })
        let theoPhamVi = (cacTinhCo.count > 1 && !dangChonTatCaTinh)
            ? tatCa.filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoaTinhHienTai) }
            : tatCa
        let khoaMon = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(monThiDuaDangChon)
        let dsCuaMon = theoPhamVi.filter { BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem($0.tenMon) == khoaMon }
        let tatCaNhomKenh = nhomVaXepHangTheoKenh(dsCuaMon)
        let nhomDangXem = kenhLocMonDangChon == "ALL"
            ? tatCaNhomKenh
            : tatCaNhomKenh.filter { $0.kenh == kenhLocMonDangChon }

        let tieuDeLoc = boLocTopBotMon == 1 ? "TOP" : (boLocTopBotMon == 2 ? "BOTTOM" : "TOP & BOTTOM")
        let phamViText = (cacTinhCo.count > 1 && !dangChonTatCaTinh) ? "Tỉnh \(tuKhoaTinhHienTai)" : "Tất cả siêu thị"

        let duLieuAnh = nhomDangXem.map { nhom -> (kenh: String, tongST: Int, soTop: Int, soBot: Int, dsHienThi: [(hang: Int, item: DongDataThiDuaMon, loai: LoaiXepHangST)]) in
            let dsHien: [(hang: Int, item: DongDataThiDuaMon, loai: LoaiXepHangST)]
            if boLocTopBotMon == 1 {
                dsHien = nhom.dsXepHang.filter { $0.loai == .top }
            } else if boLocTopBotMon == 2 {
                dsHien = nhom.dsXepHang.filter { $0.loai == .bottom }.reversed()
            } else {
                dsHien = nhom.dsXepHang
            }
            return (
                kenh: nhom.kenh,
                tongST: nhom.dsXepHang.count,
                soTop: nhom.dsXepHang.filter { $0.loai == .top }.count,
                soBot: nhom.dsXepHang.filter { $0.loai == .bottom }.count,
                dsHienThi: dsHien
            )
        }.filter { !$0.dsHienThi.isEmpty }

        guard !duLieuAnh.isEmpty else {
            hienToast("⚠️ Không có dữ liệu để xuất ảnh.")
            return
        }

        let img = BoVeAnhThiDuaTinh.veAnhLocMonThiDua(
            tenMon: monThiDuaDangChon,
            phamVi: phamViText,
            cheDo: dl.cheDo,
            thoiGian: dl.thoiGianBaoCao,
            tieuDeLoc: tieuDeLoc,
            cacNhomKenh: duLieuAnh
        )
        chiaSeAnh(img)
    }

    func layDuLieuBangXHSTTinh(_ dl: DuLieuFileThiDuaTinh) -> (
        tinh: String,
        cot3Header: String,
        cot4Header: String,
        cacDong: [(maKho: String, tenST: String, kenh: String, cot3: String, cot4: String, cot3Bang0: Bool, cot4Bang0: Bool, cot4Bang1: Bool)]
    ) {
        let tuKhoa = tuKhoaTinhHienTai

        // Ưu tiên dùng DATA_THIDUA (Realtime: đúng 4 cột Mã Kho | Tên Siêu Thị | % Hoàn thành Realtime | DK % HT)
        let dsRT = dangChonTatCaTinh ? dl.xhSieuThiRT : dl.xhSieuThiRT.filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoa) }
        if !dsRT.isEmpty {
            let tenTinh = dangChonTatCaTinh ? "Tất cả tỉnh" : (dsRT.first?.tinh ?? tuKhoa)
            let sorted = dsRT.sorted { a, b in
                let na = BoVeAnhThiDuaTinh.nhomKenhBangXH(a.kenh)
                let nb = BoVeAnhThiDuaTinh.nhomKenhBangXH(b.kenh)
                if na != nb { return na < nb }
                if a.soMonDK != b.soMonDK { return a.soMonDK > b.soMonDK }
                if a.soMonRT != b.soMonRT { return a.soMonRT > b.soMonRT }
                return a.tenST < b.tenST
            }
            let rows = sorted.map { item in
                (
                    maKho: item.maKho,
                    tenST: item.tenST,
                    kenh: item.kenh,
                    cot3: "\(item.soMonRT)",
                    cot4: "\(item.soMonDK)",
                    cot3Bang0: item.soMonRT == 0,
                    cot4Bang0: item.soMonDK == 0,
                    cot4Bang1: item.soMonDK == 1
                )
            }
            return (tenTinh, "% Hoàn thành\nRealtime", "DK % HT", rows)
        }

        // Nếu đang xem file Lũy kế -> dùng sheet BOSS (Mã ST | Tên Siêu Thị | Số NH Đạt | Tỷ lệ Đạt)
        let dsBoss = dangChonTatCaTinh ? dl.thiDuaSieuThi : dl.thiDuaSieuThi.filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoa) }
        let tenTinh = dangChonTatCaTinh ? "Tất cả tỉnh" : (dsBoss.first?.tinh ?? tuKhoa)
        let sorted = dsBoss.sorted { a, b in
            let na = BoVeAnhThiDuaTinh.nhomKenhBangXH(a.kenh)
            let nb = BoVeAnhThiDuaTinh.nhomKenhBangXH(b.kenh)
            if na != nb { return na < nb }
            if a.soNHDat != b.soNHDat { return a.soNHDat > b.soNHDat }
            return a.tyLeDat > b.tyLeDat
        }
        let rows = sorted.map { item in
            (
                maKho: item.maST,
                tenST: item.tenST,
                kenh: item.kenh,
                cot3: "\(item.soNHDat)/\(item.tongNH)",
                cot4: BoPhanTichExcelThiDuaTinh.dinhDangPhanTramTron(item.tyLeDat),
                cot3Bang0: item.soNHDat == 0,
                cot4Bang0: item.soNHDat == 0,
                cot4Bang1: item.soNHDat == 1
            )
        }
        return (tenTinh, "Số NH\nĐạt (LK)", "Tỷ lệ\nĐạt", rows)
    }

    func veBangXHSieuThiTinh(_ dl: DuLieuFileThiDuaTinh) {
        let data = layDuLieuBangXHSTTinh(dl)
        guard !data.cacDong.isEmpty else {
            nganNoiDung.addArrangedSubview(taoTheThongBao(
                tieuDe: "Chưa có dữ liệu bảng xếp hạng thi đua cho “\(tuKhoaTinhHienTai)”",
                noiDung: "Nhập file Excel Realtime (có sheet Data thidua RT / DATA_THIDUA) hoặc file Lũy kế (có sheet BOSS) để xem bảng này."
            ))
            return
        }

        let cacKenhCo = BoVeAnhThiDuaTinh.sapXepTenKenh(Array(Set(data.cacDong.map { chuanTenKenhMon($0.kenh) })))
        if kenhSieuThiDangChon != "ALL" && kenhSieuThiDangChon != "DIEN_MAY" && !cacKenhCo.contains(kenhSieuThiDangChon) {
            kenhSieuThiDangChon = "ALL"
        }
        if !cacKenhCo.isEmpty {
            nganNoiDung.addArrangedSubview(taoNutComboKenhSieuThi(cacKenh: cacKenhCo))
        }

        let dongLocKenh = data.cacDong.filter { khopBoLocKenhST($0.kenh) }
        guard !dongLocKenh.isEmpty else {
            nganNoiDung.addArrangedSubview(taoTheThongBao(
                tieuDe: "Không có siêu thị thuộc kênh đang chọn",
                noiDung: "Thử chọn lại bộ lọc kênh ở phía trên."
            ))
            return
        }

        // Phân theo từng kênh siêu thị (y hệt giao diện thẻ KÊNH TGD: top đầu xanh lá + vạch trái, giữa trắng, top cuối đỏ nhạt + vạch trái, không ghi Top/Bottom)
        let nhomTheoKenh = Dictionary(grouping: dongLocKenh, by: { $0.kenh.isEmpty ? "KHÁC" : $0.kenh })
        let cacKenh = BoVeAnhThiDuaTinh.sapXepTenKenh(Array(nhomTheoKenh.keys))

        for kenh in cacKenh {
            let dsKenh = nhomTheoKenh[kenh] ?? []
            guard !dsKenh.isEmpty else { continue }

            let the = UIView()
            the.backgroundColor = BangMauBCTD.nenThe
            the.layer.cornerRadius = 14
            the.layer.borderWidth = 1.2
            the.layer.borderColor = BangMauBCTD.vienThe.cgColor
            the.clipsToBounds = true

            let st = UIStackView()
            st.axis = .vertical
            st.spacing = 0
            st.translatesAutoresizingMaskIntoConstraints = false
            the.addSubview(st)
            NSLayoutConstraint.activate([
                st.topAnchor.constraint(equalTo: the.topAnchor),
                st.leadingAnchor.constraint(equalTo: the.leadingAnchor),
                st.trailingAnchor.constraint(equalTo: the.trailingAnchor),
                st.bottomAnchor.constraint(equalTo: the.bottomAnchor)
            ])

            // Header Kênh màu xanh ĐMX + chữ vàng
            let hKenh = UIView()
            hKenh.backgroundColor = BangMauBCTD.xanhChuDao
            let lbKenh = UILabel()
            lbKenh.text = "KÊNH \(kenh.uppercased()) — \(dsKenh.count) ST"
            lbKenh.font = .systemFont(ofSize: 13.5, weight: .heavy)
            lbKenh.textColor = BangMauBCTD.vangSang

            let lbTinh = UILabel()
            lbTinh.text = "\(data.tinh) • \(dl.cheDo.tenHienThi)"
            lbTinh.font = .systemFont(ofSize: 12, weight: .bold)
            lbTinh.textColor = .white
            lbTinh.setContentHuggingPriority(.required, for: .horizontal)

            let hangHKenh = UIStackView(arrangedSubviews: [lbKenh, lbTinh])
            hangHKenh.axis = .horizontal
            hangHKenh.spacing = 8
            hangHKenh.alignment = .center
            hangHKenh.translatesAutoresizingMaskIntoConstraints = false
            hKenh.addSubview(hangHKenh)
            NSLayoutConstraint.activate([
                hangHKenh.topAnchor.constraint(equalTo: hKenh.topAnchor, constant: 9),
                hangHKenh.leadingAnchor.constraint(equalTo: hKenh.leadingAnchor, constant: 12),
                hangHKenh.trailingAnchor.constraint(equalTo: hKenh.trailingAnchor, constant: -12),
                hangHKenh.bottomAnchor.constraint(equalTo: hKenh.bottomAnchor, constant: -9)
            ])
            st.addArrangedSubview(hKenh)

            // Header cột nền xám nhạt
            let hCot = UIView()
            hCot.backgroundColor = BangMauBCTD.nenThePhu
            let h1 = UILabel(); h1.text = "MÃ KHO"; h1.font = .systemFont(ofSize: 11, weight: .heavy); h1.textColor = BangMauBCTD.chuPhu; h1.textAlignment = .center; h1.widthAnchor.constraint(equalToConstant: 48).isActive = true
            let h2 = UILabel(); h2.text = "TÊN SIÊU THỊ"; h2.font = .systemFont(ofSize: 11, weight: .heavy); h2.textColor = BangMauBCTD.chuPhu
            let h3 = UILabel(); h3.text = data.cot3Header.replacingOccurrences(of: "\n", with: " "); h3.font = .systemFont(ofSize: 10.5, weight: .heavy); h3.textColor = BangMauBCTD.chuPhu; h3.textAlignment = .center; h3.numberOfLines = 2; h3.widthAnchor.constraint(equalToConstant: 58).isActive = true
            let h4 = UILabel(); h4.text = data.cot4Header.replacingOccurrences(of: "\n", with: " "); h4.font = .systemFont(ofSize: 10.5, weight: .heavy); h4.textColor = BangMauBCTD.chuPhu; h4.textAlignment = .center; h4.numberOfLines = 2; h4.widthAnchor.constraint(equalToConstant: 52).isActive = true

            let hangHCot = UIStackView(arrangedSubviews: [h1, h2, h3, h4])
            hangHCot.axis = .horizontal
            hangHCot.spacing = 6
            hangHCot.alignment = .center
            hangHCot.translatesAutoresizingMaskIntoConstraints = false
            hCot.addSubview(hangHCot)
            NSLayoutConstraint.activate([
                hangHCot.topAnchor.constraint(equalTo: hCot.topAnchor, constant: 6),
                hangHCot.leadingAnchor.constraint(equalTo: hCot.leadingAnchor, constant: 8),
                hangHCot.trailingAnchor.constraint(equalTo: hCot.trailingAnchor, constant: -8),
                hangHCot.bottomAnchor.constraint(equalTo: hCot.bottomAnchor, constant: -6)
            ])
            st.addArrangedSubview(hCot)

            let soTop = max(1, Int((Double(dsKenh.count) * 0.35).rounded(.down)))
            let soBot = max(1, Int((Double(dsKenh.count) * 0.35).rounded(.down)))

            for (rIdx, d) in dsKenh.enumerated() {
                let laBot = d.cot4Bang0 || (dsKenh.count >= 2 && rIdx >= dsKenh.count - soBot)
                let laTop = !laBot && (rIdx < soTop)

                let mauNen: UIColor
                let mauNhan: UIColor
                if laTop {
                    mauNen = BangMauBCTD.xanhDatNenDong
                    mauNhan = BangMauBCTD.xanhDatChu
                } else if laBot {
                    mauNen = BangMauBCTD.doYeuNenDong
                    mauNhan = BangMauBCTD.doYeuChu
                } else {
                    mauNen = (rIdx % 2 == 0) ? BangMauBCTD.nenThe : BangMauBCTD.nenThePhu
                    mauNhan = BangMauBCTD.chuChinh
                }

                let dong = UIControl()
                dong.backgroundColor = mauNen
                dong.accessibilityLabel = d.tenST
                dong.addTarget(self, action: #selector(bamDongBangXHST(_:)), for: .touchUpInside)

                // Vạch màu bên trái 4pt cho top đầu (xanh lá) & top cuối (đỏ)
                if laTop || laBot {
                    let vach = UIView()
                    vach.backgroundColor = mauNhan
                    vach.isUserInteractionEnabled = false
                    vach.translatesAutoresizingMaskIntoConstraints = false
                    dong.addSubview(vach)
                    NSLayoutConstraint.activate([
                        vach.topAnchor.constraint(equalTo: dong.topAnchor),
                        vach.bottomAnchor.constraint(equalTo: dong.bottomAnchor),
                        vach.leadingAnchor.constraint(equalTo: dong.leadingAnchor),
                        vach.widthAnchor.constraint(equalToConstant: 4)
                    ])
                }

                let c1 = UILabel()
                c1.text = d.maKho
                c1.font = .systemFont(ofSize: 12, weight: .heavy)
                c1.textColor = mauNhan
                c1.textAlignment = .center
                c1.widthAnchor.constraint(equalToConstant: 48).isActive = true

                let c2 = UILabel()
                c2.text = d.tenST
                c2.font = .systemFont(ofSize: 12.5, weight: .bold)
                c2.textColor = BangMauBCTD.chuChinh
                c2.numberOfLines = 2

                let c3 = UILabel()
                c3.text = d.cot3
                c3.font = .systemFont(ofSize: 13.5, weight: .heavy)
                c3.textColor = d.cot3Bang0 ? BangMauBCTD.doYeuChu : mauNhan
                c3.textAlignment = .center
                c3.widthAnchor.constraint(equalToConstant: 58).isActive = true

                let c4 = UILabel()
                c4.text = d.cot4
                c4.font = .systemFont(ofSize: 14, weight: .heavy)
                c4.textColor = mauNhan
                c4.textAlignment = .center
                c4.widthAnchor.constraint(equalToConstant: 52).isActive = true

                let hang = UIStackView(arrangedSubviews: [c1, c2, c3, c4])
                hang.axis = .horizontal
                hang.spacing = 6
                hang.alignment = .center
                hang.isUserInteractionEnabled = false
                hang.translatesAutoresizingMaskIntoConstraints = false
                dong.addSubview(hang)

                let ke = UIView()
                ke.backgroundColor = BangMauBCTD.vienThe
                ke.isUserInteractionEnabled = false
                ke.translatesAutoresizingMaskIntoConstraints = false
                dong.addSubview(ke)

                NSLayoutConstraint.activate([
                    hang.topAnchor.constraint(equalTo: dong.topAnchor, constant: 9),
                    hang.leadingAnchor.constraint(equalTo: dong.leadingAnchor, constant: 8),
                    hang.trailingAnchor.constraint(equalTo: dong.trailingAnchor, constant: -8),
                    hang.bottomAnchor.constraint(equalTo: dong.bottomAnchor, constant: -9),

                    ke.leadingAnchor.constraint(equalTo: dong.leadingAnchor),
                    ke.trailingAnchor.constraint(equalTo: dong.trailingAnchor),
                    ke.bottomAnchor.constraint(equalTo: dong.bottomAnchor),
                    ke.heightAnchor.constraint(equalToConstant: 0.7)
                ])
                st.addArrangedSubview(dong)
            }

            nganNoiDung.addArrangedSubview(the)
        }
    }

    @objc func bamDongBangXHST(_ sender: UIControl) {
        guard let tenST = sender.accessibilityLabel, !tenST.isEmpty else { return }
        moManHinhTimSieuThi(chonTruocTenST: tenST)
    }

    func taoAnhBangXHSTHienTai() -> UIImage? {
        guard let dl = duLieuDangXem else { return nil }
        let data = layDuLieuBangXHSTTinh(dl)
        let loc = data.cacDong.filter { khopBoLocKenhST($0.kenh) }
        guard !loc.isEmpty else { return nil }
        let cacKenhVe = BoVeAnhThiDuaTinh.sapXepTenKenh(Array(Set(loc.map { $0.kenh.isEmpty ? "KHÁC" : $0.kenh })))
        let tenKenh = nhanKenhSieuThiHienTai(cacKenhThucTe: cacKenhVe)
        return BoVeAnhThiDuaTinh.veAnhBangXHSieuThiTinh(
            tinh: dangChonTatCaTinh ? "Tất cả tỉnh" : data.tinh,
            cot3Header: data.cot3Header,
            cot4Header: data.cot4Header,
            cacDong: loc,
            tenKenhLoc: tenKenh,
            cheDo: dl.cheDo,
            thoiGian: dl.thoiGianBaoCao
        )
    }

    @objc func bamLuuAnhBangXHST() {
        guard let img = taoAnhBangXHSTHienTai() else { return }
        UIImageWriteToSavedPhotosAlbum(img, self, #selector(ketQuaLuuAnh(_:didFinishSavingWithError:contextInfo:)), nil)
    }

    @objc func bamChiaSeAnhBangXHST() {
        guard let img = taoAnhBangXHSTHienTai() else { return }
        chiaSeAnh(img)
    }

    // MARK: - Tiện Ích UI
    func taoTheThongBao(tieuDe: String, noiDung: String) -> UIView {
        let the = UIView()
        the.backgroundColor = BangMauBCTD.nenThe
        the.layer.cornerRadius = 14
        the.layer.borderWidth = 1.2
        the.layer.borderColor = BangMauBCTD.vienThe.cgColor

        let l1 = UILabel()
        l1.text = tieuDe
        l1.font = .systemFont(ofSize: 15, weight: .heavy)
        l1.textColor = BangMauBCTD.xanhChuDaoDam
        l1.numberOfLines = 0
        l1.textAlignment = .center

        let l2 = UILabel()
        l2.text = noiDung
        l2.font = .systemFont(ofSize: 13, weight: .medium)
        l2.textColor = BangMauBCTD.chuPhu
        l2.numberOfLines = 0
        l2.textAlignment = .center

        let st = UIStackView(arrangedSubviews: [l1, l2])
        st.axis = .vertical
        st.spacing = 6
        st.translatesAutoresizingMaskIntoConstraints = false
        the.addSubview(st)
        NSLayoutConstraint.activate([
            st.topAnchor.constraint(equalTo: the.topAnchor, constant: 22),
            st.leadingAnchor.constraint(equalTo: the.leadingAnchor, constant: 16),
            st.trailingAnchor.constraint(equalTo: the.trailingAnchor, constant: -16),
            st.bottomAnchor.constraint(equalTo: the.bottomAnchor, constant: -22)
        ])
        return the
    }

    // MARK: - Nút Icon Xuất / Chia Sẻ Ảnh Chung Trên Thanh Tiêu Đề Đầu Tab
    func moMenuXuatAnhTrenThanhTieuDe(tu nut: UIView) {
        guard let img = taoAnhChoTabHienTai() else {
            hienToast("⚠️ Chưa có dữ liệu ở tab hiện tại để xuất ảnh.")
            return
        }
        let alert = UIAlertController(title: "Xuất ảnh báo cáo", message: nil, preferredStyle: .actionSheet)
        alert.addAction(UIAlertAction(title: "📤 Chia sẻ ảnh", style: .default) { [weak self] _ in
            self?.chiaSeAnh(img)
        })
        alert.addAction(UIAlertAction(title: "💾 Lưu ảnh vào máy", style: .default) { [weak self] _ in
            UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil)
            self?.hienToast("✅ Đã lưu ảnh báo cáo vào Thư viện ảnh!")
        })
        alert.addAction(UIAlertAction(title: "Hủy", style: .cancel))
        if let pop = alert.popoverPresentationController {
            pop.sourceView = nut
            pop.sourceRect = nut.bounds
        }
        present(alert, animated: true)
    }

    func taoAnhChoTabHienTai() -> UIImage? {
        guard let dl = duLieuDangXem else { return nil }
        switch tabConHienTai {
        case .vtb:
            let d = dangChonTatCaTinh
                ? dl.vtbTinh.first
                : dl.vtbTinh.first(where: { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoaTinhHienTai) })
            guard let row = d else { return nil }
            let kenh = dl.vtbKenh.filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: row.tinh) }
            return BoVeAnhThiDuaTinh.veAnhVTBTinh(
                dongTinh: row,
                cacKenh: kenh,
                nhanCot: dl.nhanCotVTB,
                cheDo: dl.cheDo,
                thoiGian: dl.thoiGianBaoCao,
                coCotQD: dl.coCotQD
            )
        case .xepHangTinh:
            let ds = danhSach7TinhSapXep(dl)
            guard !ds.isEmpty else { return nil }
            return BoVeAnhThiDuaTinh.veAnhXepHang7Tinh(
                dsTinh: ds,
                tinhDangChon: tuKhoaTinhHienTai,
                nhanCot: dl.nhanCotVTB,
                cheDo: dl.cheDo,
                thoiGian: dl.thoiGianBaoCao,
                xepTheoQD: dl.coCotQD && xepHang7TinhTheoQD,
                coCotQD: dl.coCotQD
            )
        case .thiDua:
            switch cheDoTabThiDua {
            case .thiDuaTinh:
                guard let info = timThongTinThiDua(dl) else { return nil }
                return BoVeAnhThiDuaTinh.veAnhThiDuaTinh(
                    tinh: info.tinh,
                    nhomXepHang: info.nhomSorted,
                    hangTrongNhom: info.hang,
                    cheDo: dl.cheDo,
                    thoiGian: dl.thoiGianBaoCao
                )
            case .xepHangThiDua:
                return taoAnhBangXHSTHienTai()
            case .xepHangDoanhThu:
                return taoAnhSieuThiHienTai()
            case .locTheoMon:
                return taoAnhLocMonThiDuaHienTai(dl)
            }
        }
    }

    func taoAnhLocMonThiDuaHienTai(_ dl: DuLieuFileThiDuaTinh) -> UIImage? {
        let tatCa = nguonDataThiDuaMon(dl)
        let cacTinhCo = Set(tatCa.map { BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem($0.tinh) }.filter { !$0.isEmpty })
        let theoPhamVi = (cacTinhCo.count > 1 && !dangChonTatCaTinh)
            ? tatCa.filter { BoPhanTichExcelThiDuaTinh.khopTinh($0.tinh, tuKhoa: tuKhoaTinhHienTai) }
            : tatCa
        let khoaMon = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(monThiDuaDangChon)
        let dsCuaMon = theoPhamVi.filter { BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem($0.tenMon) == khoaMon }
        let tatCaNhomKenh = nhomVaXepHangTheoKenh(dsCuaMon)
        let nhomDangXem = kenhLocMonDangChon == "ALL"
            ? tatCaNhomKenh
            : tatCaNhomKenh.filter { $0.kenh == kenhLocMonDangChon }

        let tieuDeLoc = boLocTopBotMon == 1 ? "TOP" : (boLocTopBotMon == 2 ? "BOTTOM" : "TOP & BOTTOM")
        let phamViText = (cacTinhCo.count > 1 && !dangChonTatCaTinh) ? "Tỉnh \(tuKhoaTinhHienTai)" : "Tất cả siêu thị"

        let duLieuAnh = nhomDangXem.map { nhom -> (kenh: String, tongST: Int, soTop: Int, soBot: Int, dsHienThi: [(hang: Int, item: DongDataThiDuaMon, loai: LoaiXepHangST)]) in
            let dsHien: [(hang: Int, item: DongDataThiDuaMon, loai: LoaiXepHangST)]
            if boLocTopBotMon == 1 {
                dsHien = nhom.dsXepHang.filter { $0.loai == .top }
            } else if boLocTopBotMon == 2 {
                dsHien = nhom.dsXepHang.filter { $0.loai == .bottom }.reversed()
            } else {
                dsHien = nhom.dsXepHang
            }
            return (
                kenh: nhom.kenh,
                tongST: nhom.dsXepHang.count,
                soTop: nhom.dsXepHang.filter { $0.loai == .top }.count,
                soBot: nhom.dsXepHang.filter { $0.loai == .bottom }.count,
                dsHienThi: dsHien
            )
        }.filter { !$0.dsHienThi.isEmpty }

        guard !duLieuAnh.isEmpty else { return nil }
        return BoVeAnhThiDuaTinh.veAnhLocMonThiDua(
            tenMon: monThiDuaDangChon,
            phamVi: phamViText,
            cheDo: dl.cheDo,
            thoiGian: dl.thoiGianBaoCao,
            tieuDeLoc: tieuDeLoc,
            cacNhomKenh: duLieuAnh
        )
    }

    func chiaSeAnh(_ image: UIImage) {
        let vc = UIActivityViewController(activityItems: [image], applicationActivities: nil)
        if let pop = vc.popoverPresentationController {
            pop.sourceView = view
            pop.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        }
        present(vc, animated: true)
    }

    func hienToast(_ message: String) {
        let lb = UILabel()
        lb.text = "  \(message)  "
        lb.font = .systemFont(ofSize: 13, weight: .bold)
        lb.textColor = .white
        lb.backgroundColor = UIColor.black.withAlphaComponent(0.84)
        lb.layer.cornerRadius = 10
        lb.clipsToBounds = true
        lb.textAlignment = .center
        lb.numberOfLines = 2
        lb.alpha = 0
        lb.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(lb)
        NSLayoutConstraint.activate([
            lb.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            lb.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -24),
            lb.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 20),
            lb.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -20),
            lb.heightAnchor.constraint(greaterThanOrEqualToConstant: 36)
        ])
        UIView.animate(withDuration: 0.2, animations: { lb.alpha = 1 }) { _ in
            UIView.animate(withDuration: 0.3, delay: 1.8, options: [], animations: { lb.alpha = 0 }) { _ in
                lb.removeFromSuperview()
            }
        }
    }
}
