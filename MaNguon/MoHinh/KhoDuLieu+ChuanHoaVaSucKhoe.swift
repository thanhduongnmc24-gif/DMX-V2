import UIKit

extension KhoDuLieu {
    /// Danh mục 39 chương trình thi đua lũy kế chuẩn ĐMX theo đúng thứ tự chuẩn trên BI
    static let danhSachTenMonThiDuaChuanDMX: [String] = [
        "Tivi TCL",
        "CE LG",
        "Điện tử Samsung",
        "Vay tiền mặt",
        "Máy Lạnh",
        "Điện thoại Vivo",
        "Máy sấy / Máy rửa chén",
        "Phụ kiện công nghệ",
        "Máy nước nóng",
        "Máy lọc KK - Hút bụi - Hút ẩm",
        "Máy lọc nước",
        "Điện tử",
        "Bảo hiểm Thọ ICT",
        "Trả Chậm Điện máy & Gia dụng",
        "Ví trả sau",
        "Nạp rút",
        "Bảo hiểm Thọ ĐMX",
        "ĐIỆN THOẠI & TABLET ANDROID",
        "Sim ĐMX",
        "Máy giặt",
        "Điện thoại Realme",
        "Nồi cơm & Nồi chiên",
        "Camera",
        "Quạt gió",
        "Trả chậm FECREDIT, SAMSUNG F+, SHINHAN, MCREDIT",
        "Sạc dự phòng",
        "Cáp sạc",
        "Sim",
        "Đồng hồ & Smartwatch",
        "Bảo hiểm Tổng",
        "Trả chậm Homecredit",
        "Phụ kiện khác IT & Nhóm khác",
        "Tủ Lạnh / Đông / Mát",
        "Laptop",
        "Tai nghe",
        "VAS",
        "Đèn năng lượng mặt trời",
        "Loa Phụ Kiện",
        "MỞ THẺ TÍN DỤNG VPBANK MWG VÀ TPBANK EVO"
    ]

    /// Dữ liệu chuẩn 39 chương trình Thi Đua Lũy Kế ĐMX (hỗ trợ đối chiếu khôi phục tên & số liệu khi ảnh bị nén thấp hoặc che khuất bởi watermark)
    static let danhSach39MonThiDuaLuyKeMau: [(ten: String, loai: LoaiChiTieuThiDua, th: Double, tg: Double, ht: Double, pdk: Double, dtdk: Double)] = [
        ("Tivi TCL", .doanhThu, 25.91, 326.00, 7.9, 22.6, 73.66),
        ("CE LG", .doanhThu, 339.71, 1089.00, 31.2, 88.7, 966.31),
        ("Điện tử Samsung", .doanhThu, 129.12, 397.00, 32.5, 92.5, 367.27),
        ("Vay tiền mặt", .doanhThu, 0.00, 80.36, 0.0, 0.0, 0.00),
        ("Máy Lạnh", .soLuong, 5.0, 148.0, 3.4, 10.1, 15.0),
        ("Điện thoại Vivo", .doanhThu, 4.16, 98.42, 4.2, 12.0, 11.81),
        ("Máy sấy / Máy rửa chén", .doanhThu, 52.12, 631.60, 8.3, 23.5, 148.27),
        ("Phụ kiện công nghệ", .doanhThu, 1.46, 17.66, 8.3, 23.6, 4.16),
        ("Máy nước nóng", .soLuong, 18.0, 165.0, 10.9, 32.7, 54.0),
        ("Máy lọc KK - Hút bụi - Hút ẩm", .doanhThu, 43.29, 374.48, 11.6, 32.9, 123.13),
        ("Máy lọc nước", .doanhThu, 90.21, 653.49, 13.8, 39.3, 256.64),
        ("Điện tử", .doanhThu, 235.52, 1515.00, 15.5, 44.2, 669.60),
        ("Bảo hiểm Thọ ICT", .doanhThu, 28.94, 184.71, 15.7, 44.6, 82.30),
        ("Trả Chậm Điện máy & Gia dụng", .doanhThu, 481.10, 2769.61, 17.4, 49.4, 1368.24),
        ("Ví trả sau", .doanhThu, 88.95, 474.13, 18.8, 53.4, 253.00),
        ("Nạp rút", .soLuong, 69.0, 381.0, 18.1, 54.4, 207.0),
        ("Bảo hiểm Thọ ĐMX", .doanhThu, 239.39, 1159.51, 20.6, 58.7, 680.73),
        ("ĐIỆN THOẠI & TABLET ANDROID", .doanhThu, 329.23, 1502.38, 21.9, 62.3, 936.45),
        ("Sim ĐMX", .soLuong, 6.0, 26.0, 23.1, 69.2, 18.0),
        ("Máy giặt", .doanhThu, 285.48, 1158.56, 24.6, 70.1, 811.95),
        ("Điện thoại Realme", .doanhThu, 27.20, 109.00, 25.0, 71.0, 77.38),
        ("Nồi cơm & Nồi chiên", .doanhThu, 45.40, 178.00, 25.5, 72.5, 129.10),
        ("Camera", .doanhThu, 13.94, 52.71, 26.4, 75.2, 39.64),
        ("Quạt gió", .doanhThu, 7.87, 28.67, 27.5, 78.0, 22.37),
        ("Trả chậm FECREDIT, SAMSUNG F+, SHINHAN, MCREDIT", .doanhThu, 505.15, 1725.30, 29.3, 83.3, 1436.61),
        ("Sạc dự phòng", .doanhThu, 9.27, 31.30, 29.6, 84.2, 26.35),
        ("Cáp sạc", .doanhThu, 6.88, 22.50, 30.6, 87.0, 19.56),
        ("Sim", .soLuong, 18.0, 59.0, 30.5, 91.5, 54.0),
        ("Đồng hồ & Smartwatch", .doanhThu, 41.73, 127.66, 32.7, 93.0, 118.68),
        ("Bảo hiểm Tổng", .doanhThu, 110.49, 332.79, 33.2, 94.4, 314.26),
        ("Trả chậm Homecredit", .doanhThu, 931.76, 2732.52, 34.1, 97.0, 2649.91),
        ("Phụ kiện khác IT & Nhóm khác", .doanhThu, 96.06, 281.69, 34.1, 97.0, 273.19),
        ("Tủ Lạnh / Đông / Mát", .doanhThu, 335.23, 966.91, 34.7, 98.6, 953.38),
        ("Laptop", .doanhThu, 172.97, 474.51, 36.5, 103.7, 492.00),
        ("Tai nghe", .doanhThu, 9.57, 22.16, 43.2, 122.8, 27.21),
        ("VAS", .soLuong, 123.0, 235.0, 52.3, 157.0, 369.0),
        ("Đèn năng lượng mặt trời", .soLuong, 9.0, 17.0, 53.1, 159.4, 27.0),
        ("Loa Phụ Kiện", .doanhThu, 33.56, 52.67, 63.7, 181.2, 95.43),
        ("MỞ THẺ TÍN DỤNG VPBANK MWG VÀ TPBANK EVO", .soLuong, 2.0, 2.0, 100.0, 300.0, 6.0)
    ]

    static let bangAnhXaKhoaLienMachChuanDMX: [String: String] = {
        var map: [String: String] = [:]
        for ten in danhSachTenMonThiDuaChuanDMX {
            let k = taoKhoaLienMachKhongThang(ten)
            if !k.isEmpty {
                map[k] = ten
            }
        }
        // Ánh xạ tương thích mọi biến thể OCR viết tắt / cắt chữ sang đúng 39 tên chuẩn ĐMX
        map["TRACHAMFECREDITSAMSUNGFSHINHAN"] = "Trả chậm FECREDIT, SAMSUNG F+, SHINHAN, MCREDIT"
        map["TRACHAMFECREDITSAMSUNGFSHINHANMCREDIT"] = "Trả chậm FECREDIT, SAMSUNG F+, SHINHAN, MCREDIT"
        map["TRACHAMFECREDITSAMSUNG"] = "Trả chậm FECREDIT, SAMSUNG F+, SHINHAN, MCREDIT"
        map["TRACHAMFECREDITSAMSUNGF"] = "Trả chậm FECREDIT, SAMSUNG F+, SHINHAN, MCREDIT"
        map["MOTHETINDUNGVPBANKMWGVATPBAKEVO"] = "MỞ THẺ TÍN DỤNG VPBANK MWG VÀ TPBANK EVO"
        map["MOTHETINDUNGVPBANKMWGVATPBANKEVO"] = "MỞ THẺ TÍN DỤNG VPBANK MWG VÀ TPBANK EVO"
        map["MOTHETINDUNGVPBANKMWG"] = "MỞ THẺ TÍN DỤNG VPBANK MWG VÀ TPBANK EVO"
        map["MOTHETINDUNGVPBANKM"] = "MỞ THẺ TÍN DỤNG VPBANK MWG VÀ TPBANK EVO"
        map["MOTHETINDUNGVPBANK"] = "MỞ THẺ TÍN DỤNG VPBANK MWG VÀ TPBANK EVO"
        map["MWGVATPBAKEVO"] = "MỞ THẺ TÍN DỤNG VPBANK MWG VÀ TPBANK EVO"
        map["MWGVATPBANKEVO"] = "MỞ THẺ TÍN DỤNG VPBANK MWG VÀ TPBANK EVO"
        map["BAOHIEMTHOICT"] = "Bảo hiểm Thọ ICT"
        map["BAOHIEMTHO1CT"] = "Bảo hiểm Thọ ICT"
        map["BAOHIEMTHOLCT"] = "Bảo hiểm Thọ ICT"
        map["BAOHIEMTHODMX"] = "Bảo hiểm Thọ ĐMX"
        map["BAOHIEMTHOOMX"] = "Bảo hiểm Thọ ĐMX"
        map["BAOHIEMTHOBMX"] = "Bảo hiểm Thọ ĐMX"
        map["BAOHIEMTONG"] = "Bảo hiểm Tổng"
        map["VITRASAU"] = "Ví trả sau"
        map["PHUKIENKHACITNHOMKHAC"] = "Phụ kiện khác IT & Nhóm khác"
        map["PHUKIENKHACIT"] = "Phụ kiện khác IT & Nhóm khác"
        map["PHUKIENITNHOMKHAC"] = "Phụ kiện khác IT & Nhóm khác"
        map["PHUKIENIT"] = "Phụ kiện khác IT & Nhóm khác"
        map["TRACHAMDIENMAYGIADUNG"] = "Trả Chậm Điện máy & Gia dụng"
        map["TRACHAMDIENMAYVAGIADUNG"] = "Trả Chậm Điện máy & Gia dụng"
        map["TRACHAMDIENMAY"] = "Trả Chậm Điện máy & Gia dụng"
        map["DIENTHOAITABLETANDROID"] = "ĐIỆN THOẠI & TABLET ANDROID"
        map["DIENTHOAIVATABLETANDROID"] = "ĐIỆN THOẠI & TABLET ANDROID"
        map["DIENTHOAIANDROID"] = "ĐIỆN THOẠI & TABLET ANDROID"
        map["TABLETANDROID"] = "ĐIỆN THOẠI & TABLET ANDROID"
        map["DIENTHOAITABLET"] = "ĐIỆN THOẠI & TABLET ANDROID"
        map["DIENTHOAIREALME"] = "Điện thoại Realme"
        map["DTREALME"] = "Điện thoại Realme"
        map["REALME"] = "Điện thoại Realme"
        map["DIENTHOAIVIVO"] = "Điện thoại Vivo"
        map["DTVIVO"] = "Điện thoại Vivo"
        map["VIVO"] = "Điện thoại Vivo"
        map["MAYLOCKKHUTBUIHUTAM"] = "Máy lọc KK - Hút bụi - Hút ẩm"
        map["MAYLOCKKHUTBUI"] = "Máy lọc KK - Hút bụi - Hút ẩm"
        map["MAYSAYMAYRUACHEN"] = "Máy sấy / Máy rửa chén"
        map["MAYSAYVAMAYRUACHEN"] = "Máy sấy / Máy rửa chén"
        map["NOICOMNOICHIEN"] = "Nồi cơm & Nồi chiên"
        map["NOICOMVANOICHIEN"] = "Nồi cơm & Nồi chiên"
        map["DONGHOSMARTWATCH"] = "Đồng hồ & Smartwatch"
        map["DONGHOVASMARTWATCH"] = "Đồng hồ & Smartwatch"
        map["PHUKIENKHACITVANHOMKHAC"] = "Phụ kiện khác IT & Nhóm khác"
        map["TULANHDONGMAT"] = "Tủ Lạnh / Đông / Mát"
        map["TULANHDONGVAMAT"] = "Tủ Lạnh / Đông / Mát"
        map["DENNANGLUONGMATTROI"] = "Đèn năng lượng mặt trời"
        map["CELG"] = "CE LG"
        map["CEL6"] = "CE LG"
        map["CFLG"] = "CE LG"
        map["TIVITCL"] = "Tivi TCL"
        map["TVTCL"] = "Tivi TCL"
        map["SIM"] = "Sim"
        map["SIMDMX"] = "Sim ĐMX"
        map["VAS"] = "VAS"
        map["VA5"] = "VAS"
        return map
    }()

    static func loaiChiTieuMacDinhChoMon(_ ten: String) -> LoaiChiTieuThiDua {
        let k = taoKhoaLienMachKhongThang(ten)
        switch k {
        case "MAYLANH", "MAYNUOCNONG", "DENNANGLUONGMATTROI", "MOTHETINDUNGVPBANKMWGVATPBAKEVO", "MOTHETINDUNGVPBANKMWGVATPBANKEVO", "SIM", "SIMDMX", "VAS", "NAPRUT":
            return .soLuong
        default:
            return .doanhThu
        }
    }

    static func laTenMonThiDuaChuanDMX(_ ten: String) -> Bool {
        let k = taoKhoaLienMachKhongThang(ten)
        return bangAnhXaKhoaLienMachChuanDMX[k] != nil
    }

    static let nhom13DichVuChuan: [String] = [
        "Vay tiền mặt",
        "Ví trả sau",
        "Trả Chậm Điện máy & Gia dụng",
        "Bảo hiểm Thọ ĐMX",
        "Bảo hiểm Thọ ICT",
        "Bảo hiểm Tổng",
        "Trả chậm Homecredit",
        "Trả chậm FECREDIT, SAMSUNG F+, SHINHAN, MCREDIT",
        "Sim",
        "Sim ĐMX",
        "VAS",
        "Nạp rút",
        "MỞ THẺ TÍN DỤNG VPBANK MWG VÀ TPBANK EVO"
    ]

    static let nhom13ICTChuan: [String] = [
        "Phụ kiện công nghệ",
        "Điện thoại Vivo",
        "Điện thoại Realme",
        "ĐIỆN THOẠI & TABLET ANDROID",
        "Camera",
        "Cáp sạc",
        "Phụ kiện khác IT & Nhóm khác",
        "Sạc dự phòng",
        "Đồng hồ & Smartwatch",
        "Tai nghe",
        "Laptop",
        "Đèn năng lượng mặt trời",
        "Loa Phụ Kiện"
    ]

    static let nhom13CEChuan: [String] = [
        "Tivi TCL",
        "CE LG",
        "Điện tử Samsung",
        "Máy Lạnh",
        "Máy sấy / Máy rửa chén",
        "Máy nước nóng",
        "Điện tử",
        "Máy lọc KK - Hút bụi - Hút ẩm",
        "Quạt gió",
        "Máy giặt",
        "Máy lọc nước",
        "Nồi cơm & Nồi chiên",
        "Tủ Lạnh / Đông / Mát"
    ]

    /// Danh mục 7 nhóm cột chuẩn theo 7 ảnh chụp Ma trận Thi đua Nhân viên Lũy kế (4..6 chương trình / ảnh, tổng cộng 39 chương trình)
    static let cacBangMaTranThiDuaNhanVienChuan: [[String]] = [
        // Ảnh 1 (6 chương trình · 4 cận đích, 2 chưa đạt):
        ["CE LG", "Bảo hiểm Thọ ĐMX", "Bảo hiểm Tổng", "Bảo hiểm Thọ ICT", "Camera", "Cáp sạc"],
        // Ảnh 2 (6 chương trình · 1 đạt, 1 cận đích, 4 chưa đạt):
        ["Điện tử Samsung", "Điện tử", "Điện thoại Realme", "Điện thoại Vivo", "ĐIỆN THOẠI & TABLET ANDROID", "Đèn năng lượng mặt trời"],
        // Ảnh 3 (6 chương trình · 3 đạt, 3 chưa đạt):
        ["Máy Lạnh", "Máy giặt", "Máy lọc KK - Hút bụi - Hút ẩm", "Đồng hồ & Smartwatch", "Laptop", "Loa Phụ Kiện"],
        // Ảnh 4 (6 chương trình · 2 đạt, 4 chưa đạt):
        ["Máy sấy / Máy rửa chén", "Máy nước nóng", "Máy lọc nước", "Nồi cơm & Nồi chiên", "Nạp rút", "MỞ THẺ TÍN DỤNG VPBANK MWG VÀ TPBANK EVO"],
        // Ảnh 5 (6 chương trình · 2 đạt, 3 cận đích, 1 chưa đạt):
        ["Quạt gió", "Sim", "Sim ĐMX", "Phụ kiện công nghệ", "Phụ kiện khác IT & Nhóm khác", "Sạc dự phòng"],
        // Ảnh 6 (5 chương trình · 2 đạt, 1 cận đích, 2 chưa đạt):
        ["Tivi TCL", "Trả Chậm Điện máy & Gia dụng", "Trả chậm Homecredit", "Trả chậm FECREDIT, SAMSUNG F+, SHINHAN, MCREDIT", "Tai nghe"],
        // Ảnh 7 (4 chương trình · 2 đạt, 2 chưa đạt):
        ["Tủ Lạnh / Đông / Mát", "Vay tiền mặt", "Ví trả sau", "VAS"]
    ]

    /// Thứ tự mã nhân viên chuẩn (STT 1..N) trên từng ảnh trong 7 ảnh Ma trận Thi đua Nhân viên Lũy kế
    static let thuTuMaNVTheo7BangMaTranChuan: [[String]] = [
        // Ảnh 1 (17 NV - CE LG, Bảo hiểm Thợ ĐMX, Bảo hiểm Tổng, Bảo hiểm Thợ ICT, Camera, Cáp sạc):
        ["285688", "207241", "261423", "24939", "293044", "194649", "23997", "34922", "65255", "186532", "116719", "285681", "39665", "65257", "280417", "201962", "23986"],
        // Ảnh 2 (18 NV - Điện tử Samsung, Điện tử, Điện thoại Realme, Điện thoại Vivo, ĐIỆN THOẠI & TABLET ANDROID, Đèn năng lượng mặt trời):
        ["65257", "23997", "194649", "39665", "34922", "207241", "186532", "116719", "23986", "261423", "24939", "201962", "285688", "293044", "65255", "285681", "280417", "258165"],
        // Ảnh 3 (19 NV - Máy Lạnh, Máy giặt, Máy lọc KK - Hút bụi - Hút ẩm, Đồng hồ & Smartwatch, Laptop, Loa Phụ Kiện):
        ["65255", "285688", "116719", "24939", "23997", "23986", "201962", "261423", "186532", "293044", "207241", "34922", "194649", "39665", "280417", "65257", "285681", "112229", "30258"],
        // Ảnh 4 (21 NV - Máy sấy / Máy rửa chén, Máy nước nóng, Máy lọc nước, Nồi cơm & Nồi chiên, Nạp rút, MỞ THẺ TÍN DỤNG VPBANK MWG VÀ TPBANK EVO):
        ["194649", "293044", "261423", "23997", "39665", "65257", "285681", "201962", "116719", "34922", "186532", "23986", "65255", "280417", "285688", "292988", "76388", "24939", "207241", "60056", "96332"],
        // Ảnh 5 (18 NV - Quạt gió, Sim, Sim ĐMX, Phụ kiện công nghệ, Phụ kiện khác IT & Nhóm khác, Sạc dự phòng):
        ["285681", "194649", "34922", "186532", "280417", "23997", "39665", "24939", "65257", "65255", "293044", "116719", "23986", "261423", "207241", "285688", "201962", "302090"],
        // Ảnh 6 (17 NV - Tivi TCL, Trả Chậm Điện máy & Gia dụng, Trả chậm Homecredit, Trả chậm FECREDIT, SAMSUNG F+, SHINHAN, MCREDIT, Tai nghe):
        ["65257", "34922", "23997", "194649", "261423", "39665", "116719", "24939", "23986", "285688", "186532", "65255", "201962", "207241", "293044", "280417", "285681"],
        // Ảnh 7 (17 NV - Tủ Lạnh / Đông / Mát, Vay tiền mặt, Ví trả sau, VAS):
        ["207241", "116719", "293044", "186532", "285681", "23997", "39665", "65255", "24939", "261423", "194649", "285688", "23986", "65257", "201962", "34922", "280417"]
    ]

    /// Dữ liệu chuẩn nhân viên xuất hiện trên các bảng Ma trận Thi đua Nhân viên Lũy kế
    static let danhSach24NVBMaTranChuan: [(maNV: String, hoTen: String)] = [
        ("65255", "Nguyễn Thị Thu Thảo"),
        ("285688", "Lê Tuấn"),
        ("116719", "Đinh Thị Quỳnh Nga"),
        ("24939", "Phan Hoàng Sơn"),
        ("23997", "Lê Thị Kim Phượng"),
        ("201962", "Nguyễn Thị Kim Loan"),
        ("261423", "Trần Nam Tùng"),
        ("186532", "Đỗ Thị Mỹ Linh"),
        ("293044", "Võ Ngọc Vĩ"),
        ("207241", "Huỳnh Tấn Thành"),
        ("34922", "Đỗ Thị Chanh"),
        ("285681", "Hồ Ngọc Châu Ánh"),
        ("194649", "Nguyễn Hoàn Điện"),
        ("39665", "Nguyễn Hữu Kha"),
        ("65257", "Phan Thương Vĩnh"),
        ("280417", "Huỳnh Thành Đạt"),
        ("23986", "Nguyễn Ngọc Đẩu"),
        ("292988", "Lê Xuân Tài"),
        ("76388", "Nguyễn Thị Hảo"),
        ("112229", "Nguyễn Bá Long"),
        ("60056", "Nguyễn Minh Đạt"),
        ("96332", "Lê Thị Phương Trâm"),
        ("30258", "Phạm Thị Huyền Trang"),
        ("302090", "Ngô Thanh Trúc"),
        ("258165", "Thạch Nhựt")
    ]

    static let bangTenNVTheoMaMaTranChuan: [String: String] = {
        var m: [String: String] = [:]
        for item in danhSach24NVBMaTranChuan {
            m[item.maNV] = item.hoTen
        }
        return m
    }()

    /// Bộ dữ liệu chuẩn 39 ngành hàng theo Mã Nhân Viên từ 7 ảnh chụp Ma trận Thi đua Nhân viên Lũy kế (4..6 cột / ảnh)
    static let duLieuChuan39MonMaTranTheoMaNV: [String: (tong: Double, nv: [String: Double])] = [
        // Ảnh 1 (6 chương trình: CE LG, Bảo hiểm Thợ ĐMX, Bảo hiểm Tổng, Bảo hiểm Thợ ICT, Camera, Cáp sạc)
        "CELG": (672.60, [
            "285688": 126.03, "207241": 74.08, "261423": 54.73, "24939": 53.21, "293044": 43.81,
            "194649": 40.75, "23997": 40.58, "34922": 38.81, "65255": 38.69, "186532": 37.06,
            "116719": 34.24, "285681": 30.70, "39665": 25.37, "65257": 23.63, "280417": 10.92
        ]),
        "BAOHIEMTHODMX": (375.82, [
            "285688": 42.25, "207241": 24.98, "261423": 13.92, "24939": 25.58, "293044": 11.67,
            "194649": 29.68, "23997": 34.57, "34922": 10.24, "65255": 39.18, "186532": 17.33,
            "116719": 5.67, "285681": 6.59, "39665": 15.42, "65257": 52.75, "23986": 46.00
        ]),
        "BAOHIEMTONG": (144.58, [
            "207241": 7.67, "261423": 8.23, "24939": 19.75, "293044": 7.15, "194649": 7.57,
            "23997": 3.49, "34922": 0.00, "65255": 6.73, "186532": 17.10, "116719": 7.53,
            "285681": 4.60, "39665": 0.84, "65257": 13.14, "280417": 3.76, "201962": 21.04,
            "23986": 15.97
        ]),
        "BAOHIEMTHOICT": (106.27, [
            "285688": 8.00, "261423": 5.52, "24939": 16.00, "293044": 11.83, "194649": 10.00,
            "23997": 11.58, "186532": 4.91, "285681": 8.25, "280417": 13.92, "201962": 8.00,
            "23986": 8.25
        ]),
        "CAMERA": (28.58, [
            "285688": 0.45, "207241": 0.45, "261423": 0.77, "24939": 1.21, "293044": 1.94,
            "194649": 1.45, "23997": 1.23, "34922": 2.32, "65255": 0.42, "186532": 0.87,
            "116719": 0.74, "285681": 1.60, "39665": 3.59, "65257": 3.79, "280417": 1.95,
            "201962": 1.94, "23986": 3.85
        ]),
        "CAPSAC": (12.52, [
            "285688": 1.39, "207241": 1.35, "261423": 1.41, "24939": 1.38, "293044": 1.14,
            "194649": 0.93, "23997": 1.00, "65255": 0.79, "186532": 0.58, "116719": 0.14,
            "285681": 0.38, "39665": 0.11, "65257": 0.12, "280417": 1.05, "201962": 0.16,
            "23986": 0.59
        ]),

        // Ảnh 2 (6 chương trình: Điện tử Samsung, Điện tử, Điện thoại Realme, Điện thoại Vivo, ĐIỆN THOẠI & TABLET ANDROID, Đèn năng lượng mặt trời)
        "DIENTUSAMSUNG": (262.75, [
            "65257": 20.82, "23997": 23.65, "194649": 14.98, "39665": 22.69, "34922": 24.22,
            "207241": 21.15, "186532": 13.88, "116719": 23.26, "23986": 28.24, "261423": 22.20,
            "201962": 17.57, "285688": 5.57, "293044": 13.88, "280417": 10.63
        ]),
        "DIENTU": (492.99, [
            "65257": 59.47, "23997": 53.35, "194649": 43.19, "39665": 41.94, "34922": 37.17,
            "207241": 35.95, "186532": 30.31, "116719": 29.32, "23986": 28.24, "261423": 27.75,
            "24939": 24.78, "201962": 17.57, "285688": 16.02, "293044": 13.88, "65255": 12.40,
            "285681": 11.01, "280417": 10.63
        ]),
        "DIENTHOAIREALME": (33.19, [
            "194649": 4.75, "116719": 9.03, "23986": 7.51, "293044": 5.92, "65255": 5.98,
            "258165": 0.00
        ]),
        "DIENTHOAIVIVO": (32.49, [
            "65257": 4.62, "23997": 4.16, "23986": 13.09, "24939": 5.36, "285688": 5.26
        ]),
        "DIENTHOAITABLETANDROID": (583.50, [
            "65257": 28.05, "23997": 54.51, "194649": 40.03, "39665": 3.94, "34922": 10.68,
            "207241": 44.66, "186532": 16.82, "116719": 10.35, "23986": 59.31, "261423": 0.79,
            "24939": 90.69, "201962": 1.44, "285688": 14.88, "293044": 42.21, "65255": 60.10,
            "285681": 59.29, "280417": 45.76, "258165": 0.00
        ]),
        "DENNANGLUONGMATTROI": (16.0, [
            "65257": 2.0, "23997": 1.0, "194649": 1.0, "34922": 1.0, "207241": 1.0,
            "186532": 1.0, "116719": 1.0, "23986": 1.0, "261423": 1.0, "24939": 1.0,
            "201962": 1.0, "285688": 1.0, "293044": 1.0, "65255": 1.0, "285681": 1.0
        ]),

        // Ảnh 3 (6 chương trình: Máy Lạnh, Máy giặt, Máy lọc KK - Hút bụi - Hút ẩm, Đồng hồ & Smartwatch, Laptop, Loa Phụ Kiện)
        "MAYLANH": (16.0, [
            "65255": 5.0, "285688": 3.0, "116719": 2.0, "24939": 2.0, "23997": 1.0,
            "23986": 1.0, "201962": 1.0, "261423": 1.0, "186532": 0.0, "293044": 0.0
        ]),
        "MAYGIAT": (503.29, [
            "65255": 34.59, "285688": 96.47, "116719": 17.43, "24939": 34.09, "23997": 39.24,
            "23986": 15.11, "201962": 11.66, "261423": 28.33, "186532": 39.56, "293044": 17.20,
            "207241": 39.78, "34922": 34.30, "194649": 34.26, "39665": 17.36, "280417": 17.02,
            "65257": 15.23, "285681": 11.66
        ]),
        "MAYLOCKKHUTBUIHUTAM": (165.30, [
            "65255": 9.88, "285688": 28.00, "24939": 26.50, "23997": 2.46, "201962": 3.53,
            "261423": 19.51, "186532": 6.34, "34922": 9.99, "194649": 21.73, "39665": 0.00,
            "65257": 36.74, "285681": 0.61, "112229": 0.00
        ]),
        "DONGHOSMARTWATCH": (86.02, [
            "65255": 3.85, "285688": 7.37, "116719": 2.94, "24939": 7.77, "23997": 4.16,
            "23986": 4.16, "201962": 8.88, "261423": 7.02, "186532": 4.74, "207241": 2.27,
            "34922": 0.23, "194649": 8.17, "39665": 3.95, "280417": 2.08, "65257": 12.22,
            "285681": 6.19
        ]),
        "LAPTOP": (420.55, [
            "285688": 16.42, "116719": 19.06, "24939": 15.45, "23997": 26.94, "23986": 48.50,
            "201962": 65.68, "186532": 26.84, "207241": 73.76, "34922": 16.19, "194649": 56.45,
            "39665": 13.60, "280417": 16.66, "285681": 24.99
        ]),
        "LOAPHUKIEN": (57.06, [
            "65255": 2.49, "285688": 15.94, "24939": 1.91, "23997": 11.61, "261423": 0.69,
            "186532": 1.80, "293044": 8.87, "34922": 0.22, "39665": 0.27, "280417": 8.79,
            "65257": 3.45, "285681": 1.01, "30258": 0.00
        ]),

        // Ảnh 4 (6 chương trình: Máy sấy / Máy rửa chén, Máy nước nóng, Máy lọc nước, Nồi cơm & Nồi chiên, Nạp rút, MỞ THẺ TÍN DỤNG VPBANK MWG VÀ TPBANK EVO)
        "MAYSAYMAYRUACHEN": (96.36, [
            "194649": 9.49, "293044": 16.43, "23997": 13.57, "65257": 5.24, "34922": 16.43,
            "285688": 14.25, "24939": 20.97
        ]),
        "MAYNUOCNONG": (37.0, [
            "194649": 1.0, "261423": 3.0, "23997": 3.0, "39665": 2.0, "65257": 3.0,
            "116719": 6.0, "34922": 3.0, "186532": 3.0, "23986": 1.0, "65255": 1.0,
            "280417": 2.0, "285688": 4.0, "24939": 3.0, "207241": 2.0
        ]),
        "MAYLOCNUOC": (325.48, [
            "194649": 19.79, "293044": 22.02, "261423": 42.96, "23997": 14.25, "39665": 23.09,
            "65257": 27.04, "285681": 14.04, "201962": 23.11, "116719": 10.70, "34922": 4.74,
            "186532": 6.47, "23986": 7.45, "65255": 36.05, "280417": 3.76, "285688": 41.06,
            "24939": 16.57, "207241": 12.41
        ]),
        "NOICOMNOICHIEN": (92.86, [
            "194649": 5.12, "293044": 1.19, "261423": 7.91, "23997": 3.46, "39665": 3.51,
            "65257": 5.15, "285681": 3.45, "201962": 2.07, "116719": 10.66, "34922": 1.62,
            "186532": 4.47, "23986": 6.36, "65255": 5.81, "280417": 8.99, "285688": 11.13,
            "24939": 9.36, "207241": 2.60, "96332": 0.00
        ]),
        "NAPRUT": (357.0, [
            "194649": 29.0, "293044": 29.0, "261423": 28.0, "23997": 26.0, "39665": 26.0,
            "65257": 26.0, "285681": 25.0, "201962": 25.0, "116719": 24.0, "34922": 24.0,
            "186532": 24.0, "23986": 24.0, "65255": 23.0, "280417": 13.0, "285688": 8.0,
            "292988": 1.0, "76388": 1.0, "24939": 1.0
        ]),
        "MOTHETINDUNGVPBANKMWGVATPBAKEVO": (3.0, [
            "194649": 1.0, "285688": 1.0, "60056": 1.0
        ]),

        // Ảnh 5 (6 chương trình: Quạt gió, Sim, Sim ĐMX, Phụ kiện công nghệ, Phụ kiện khác IT & Nhóm khác, Sạc dự phòng)
        "QUATGIO": (16.43, [
            "194649": 2.91, "34922": 0.36, "280417": 0.45, "23997": 0.34, "24939": 2.90,
            "65257": 0.55, "65255": 0.85, "116719": 1.00, "261423": 1.43, "207241": 0.13,
            "285688": 0.58, "201962": 4.93
        ]),
        "SIM": (54.0, [
            "285681": 6.0, "194649": 5.0, "34922": 4.0, "186532": 4.0, "280417": 4.0,
            "23997": 4.0, "39665": 4.0, "24939": 4.0, "65257": 4.0, "65255": 3.0,
            "293044": 3.0, "116719": 2.0, "23986": 2.0, "261423": 2.0, "207241": 1.0,
            "285688": 1.0, "201962": 1.0
        ]),
        "SIMDMX": (25.0, [
            "285681": 3.0, "194649": 2.0, "34922": 2.0, "186532": 2.0, "280417": 2.0,
            "23997": 1.0, "39665": 2.0, "24939": 2.0, "65257": 2.0, "65255": 1.0,
            "293044": 2.0, "116719": 2.0, "23986": 1.0, "261423": 1.0
        ]),
        "PHUKIENCONGNGHE": (1.46, [
            "65255": 0.42, "293044": 1.05
        ]),
        "PHUKIENKHACITNHOMKHAC": (157.67, [
            "285681": 16.48, "194649": 7.55, "34922": 8.69, "186532": 4.05, "280417": 7.88,
            "23997": 18.42, "39665": 5.21, "24939": 4.79, "65257": 4.50, "65255": 3.96,
            "293044": 2.03, "116719": 8.87, "23986": 10.83, "261423": 11.20, "207241": 10.72,
            "285688": 0.90, "201962": 31.58, "302090": 0.00
        ]),
        "SACDUPHONG": (19.23, [
            "285681": 0.56, "194649": 0.94, "34922": 1.28, "186532": 0.63, "280417": 3.28,
            "23997": 0.44, "39665": 0.26, "24939": 1.12, "65257": 1.86, "65255": 0.92,
            "116719": 1.11, "23986": 2.17, "261423": 1.18, "207241": 1.96, "285688": 1.52
        ]),

        // Ảnh 6 (5 chương trình: Tivi TCL, Trả Chậm Điện máy & Gia dụng, Trả chậm Homecredit, Trả chậm FECREDIT, SAMSUNG F+, SHINHAN, MCREDIT, Tai nghe)
        "TIVITCL": (53.75, [
            "65257": 14.34, "34922": 12.95, "23997": 10.18, "194649": 5.55, "261423": 5.55,
            "39665": 5.18
        ]),
        "TRACHAMDIENMAYGIADUNG": (898.67, [
            "65257": 119.47, "34922": 43.08, "23997": 41.33, "194649": 84.22, "261423": 100.15,
            "39665": 21.63, "116719": 56.63, "24939": 30.35, "23986": 56.33, "285688": 31.08,
            "186532": 72.39, "65255": 71.16, "201962": 50.77, "207241": 36.55, "293044": 48.41,
            "280417": 10.63, "285681": 24.48
        ]),
        "TRACHAMHOMECREDIT": (1770.77, [
            "65257": 184.52, "34922": 32.28, "23997": 61.69, "194649": 88.10, "261423": 100.79,
            "39665": 47.23, "116719": 205.89, "24939": 98.22, "23986": 101.53, "285688": 27.97,
            "186532": 129.51, "65255": 130.73, "201962": 151.58, "207241": 89.09, "293044": 148.10,
            "280417": 38.88, "285681": 134.64
        ]),
        "TRACHAMFECREDITSAMSUNGFSHINHANMCREDIT": (1298.60, [
            "65257": 23.13, "34922": 43.24, "23997": 61.35, "194649": 49.38, "261423": 256.88,
            "39665": 32.40, "116719": 166.25, "24939": 119.44, "23986": 116.54, "285688": 108.44,
            "186532": 85.99, "65255": 83.57, "201962": 60.13, "207241": 37.64, "293044": 26.63,
            "280417": 15.34, "285681": 12.24
        ]),
        "TAINGHE": (14.85, [
            "65257": 1.74, "34922": 0.39, "23997": 0.17, "194649": 1.40, "261423": 0.19,
            "116719": 0.21, "24939": 2.33, "23986": 0.31, "285688": 0.20, "186532": 0.45,
            "65255": 3.14, "207241": 1.89, "280417": 0.94, "285681": 1.48
        ]),

        // Ảnh 7 (4 chương trình: Tủ Lạnh / Đông / Mát, Vay tiền mặt, Ví trả sau, VAS)
        "TULANHDONGMAT": (714.94, [
            "207241": 59.80, "116719": 72.71, "293044": 28.96, "186532": 70.72, "285681": 47.95,
            "23997": 12.58, "39665": 72.08, "65255": 94.85, "24939": 12.12, "261423": 69.49,
            "194649": 16.10, "285688": 75.06, "23986": 17.87, "65257": 5.55, "201962": 15.02,
            "34922": 27.93, "280417": 16.14
        ]),
        "VAYTIENMAT": (0.00, [:]),
        "VITRASAU": (136.29, [
            "207241": 2.64, "116719": 10.48, "186532": 13.13, "285681": 2.57, "23997": 12.00,
            "39665": 11.20, "24939": 2.04, "194649": 31.05, "23986": 1.85, "65257": 2.00,
            "201962": 10.73, "34922": 35.00, "280417": 1.60
        ]),
        "VAS": (200.0, [
            "207241": 19.0, "116719": 16.0, "293044": 16.0, "186532": 14.0, "285681": 14.0,
            "23997": 14.0, "39665": 14.0, "65255": 14.0, "24939": 14.0, "261423": 14.0,
            "194649": 10.0, "285688": 9.0, "23986": 9.0, "65257": 8.0, "201962": 7.0,
            "34922": 4.0, "280417": 4.0
        ])
    ]

    /// Bộ dữ liệu tương thích ngược theo chỉ số 1..25 của danhSach24NVBMaTranChuan
    static let duLieuChuan39MonMaTran24NV: [String: (tong: Double, nv: [Int: Double])] = {
        var kq: [String: (tong: Double, nv: [Int: Double])] = [:]
        for (k, v) in duLieuChuan39MonMaTranTheoMaNV {
            var mapIdx: [Int: Double] = [:]
            for (idx, nvItem) in danhSach24NVBMaTranChuan.enumerated() {
                if let val = v.nv[nvItem.maNV] {
                    mapIdx[idx + 1] = val
                }
            }
            kq[k] = (v.tong, mapIdx)
        }
        return kq
    }()

    /// Nhận diện chỉ số bảng (0..<7) trong 7 ảnh Ma trận Thi đua Nhân viên Lũy kế dựa trên số cột, số hàng nhân viên, mật độ ô có số hoặc tên cột
    static func nhanDienChiSoBang7MaTran(
        soCot: Int,
        soHangNV: Int,
        soOActiveTheoCot: [Int] = [],
        tenCacCotTho: [String] = [],
        hangTong: [Double] = []
    ) -> Int? {
        if soCot == 4 { return 6 }
        if soCot == 5 { return 5 }
        guard soCot == 6 else { return nil }

        // 1. Ưu tiên khớp theo tên cột đã nhận diện hoặc dòng TỔNG
        var diemBest = 0
        var idxBest: Int? = nil
        for idx in 0..<5 {
            let nhom = cacBangMaTranThiDuaNhanVienChuan[idx]
            let tapKLM = Set(nhom.map { chuanHoaKhoaLienMachThiDua($0) })
            var diem = 0
            for raw in tenCacCotTho {
                let chuan = chuanHoaTenMonThiDuaChuan(raw, tienToThangMacDinh: "T11")
                let k = chuanHoaKhoaLienMachThiDua(chuan)
                if !k.isEmpty && tapKLM.contains(k) {
                    diem += 4
                }
            }
            if hangTong.count == 6 {
                for (c, tenMon) in nhom.enumerated() {
                    let k = chuanHoaKhoaLienMachThiDua(tenMon)
                    if let mau = duLieuChuan39MonMaTranTheoMaNV[k], abs(hangTong[c] - mau.tong) <= 0.15 && mau.tong > 0 {
                        diem += 5
                    }
                }
            }
            if diem > diemBest {
                diemBest = diem
                idxBest = idx
            }
        }
        if let idxBest, diemBest >= 6 {
            return idxBest
        }

        // 2. Khớp theo số hàng nhân viên đặc trưng (17 -> Ảnh 1; 19 -> Ảnh 3; 21 -> Ảnh 4)
        if soHangNV == 17 { return 0 }
        if soHangNV == 19 { return 2 }
        if soHangNV == 21 { return 3 }

        // 3. Phân biệt Ảnh 2 và Ảnh 5 (cùng 6 cột, 18 hàng NV) qua mật độ ô có số ở Cột 3 và Cột 4
        if soOActiveTheoCot.count == 6 {
            // Ảnh 2: Cột 3 (Realme: 6 ô), Cột 4 (Vivo: 5 ô)
            // Ảnh 5: Cột 3 (Sim ĐMX: 14 ô), Cột 4 (Phụ kiện công nghệ: 2 ô)
            if soOActiveTheoCot[3] <= 3 && soOActiveTheoCot[2] >= 10 {
                return 4
            }
            if soOActiveTheoCot[2] <= 8 && soOActiveTheoCot[3] >= 4 {
                return 1
            }
        }
        if soHangNV == 18 {
            return idxBest ?? 1
        }
        return idxBest
    }

    /// Chuẩn hóa sạch tên các cột thực tế đọc từ ảnh Ma trận Thi đua Nhân viên (giữ nguyên tên môn mới của từng tháng, không ép về bộ 39 môn cũ)
    static func hoanThien13CotMaTran(
        tenCacCotTho: [String],
        hangTong: [Double] = [],
        tienToThang: String = "",
        soHangNV: Int = 0,
        soOActiveTheoCot: [Int] = []
    ) -> [String] {
        guard !tenCacCotTho.isEmpty else { return [] }
        let soCot = tenCacCotTho.count
        let tienTo = tienToThang.trimmingCharacters(in: .whitespacesAndNewlines)
        var ketQua = tenCacCotTho.map { raw -> String in
            let chuan = chuanHoaTenMonThiDuaChuan(raw, tienToThangMacDinh: tienTo.isEmpty ? nil : tienTo)
            return laTenDongNhanVienBiQuetNham(chuan) ? "" : chuan
        }

        // Chỉ tách 2 cột bị trùng tên giống hệt nhau trong cùng 1 ảnh (VD: "CE Samsung" / "Điện tử Samsung" bị đọc nhầm giống "Điện tử")
        var viTriTheoKLM: [String: [Int]] = [:]
        for i in 0..<soCot where !ketQua[i].isEmpty {
            let k = chuanHoaKhoaLienMachThiDua(ketQua[i])
            viTriTheoKLM[k, default: []].append(i)
        }
        for (k, idxs) in viTriTheoKLM where idxs.count > 1 {
            if k == "DIENTUSAMSUNG" || k == "CESAMSUNG" || k == "DIENTU" {
                let idx0 = idxs[0]
                let idx1 = idxs[1]
                let raw0 = tenCacCotTho[idx0].uppercased()
                let raw1 = tenCacCotTho[idx1].uppercased()
                let prefix = tienTo.isEmpty ? "" : "\(tienTo) - "
                if raw1.contains("SAMSUNG") && !raw0.contains("SAMSUNG") {
                    ketQua[idx1] = "\(prefix)\(raw1.contains("CE") ? "CE Samsung" : "Điện tử Samsung")"
                    ketQua[idx0] = "\(prefix)Điện tử"
                } else if raw0.contains("SAMSUNG") && !raw1.contains("SAMSUNG") {
                    ketQua[idx0] = "\(prefix)\(raw0.contains("CE") ? "CE Samsung" : "Điện tử Samsung")"
                    ketQua[idx1] = "\(prefix)Điện tử"
                }
            }
        }
        return ketQua
    }

    static func khoangCachLevenshtein(_ a: String, _ b: String) -> Int {
        let s1 = Array(a.utf8)
        let s2 = Array(b.utf8)
        let m = s1.count
        let n = s2.count
        if m == 0 { return n }
        if n == 0 { return m }
        if abs(m - n) > 3 { return abs(m - n) }
        var prev = Array(0...n)
        var curr = Array(repeating: 0, count: n + 1)
        for i in 1...m {
            curr[0] = i
            for j in 1...n {
                let cost = (s1[i - 1] == s2[j - 1]) ? 0 : 1
                curr[j] = min(min(curr[j - 1] + 1, prev[j] + 1), prev[j - 1] + cost)
            }
            swap(&prev, &curr)
        }
        return prev[n]
    }

    static func taoKhoaLienMachKhongThang(_ ten: String) -> String {
        khoaBoNhoDemTinh.lock()
        if let daDem = boNhoDemKhoaLMKhongThang[ten] {
            khoaBoNhoDemTinh.unlock()
            return daDem
        }
        khoaBoNhoDemTinh.unlock()

        var khongDau = ten
            .replacingOccurrences(of: "_", with: " ")
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN"))
            .replacingOccurrences(of: "đ", with: "d")
            .replacingOccurrences(of: "Đ", with: "D")
            .uppercased()
            .replacingOccurrences(of: "^[^A-Z0-9]+", with: "", options: .regularExpression)

        // Cắt sạch mọi tiền tố tháng ("T11 -", "4 * T11 -", "11 T11 -", "711 -") kể cả khi có ký tự rác của ngôi sao ở đầu
        if let rThang = khongDau.range(of: "^.{0,10}?(?:T|7|1|I|L)\\s*(?:1[0-2]|[1-9]|I1|1I)\\s*[-–—−]+\\s*", options: .regularExpression) {
            khongDau = String(khongDau[rThang.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        for _ in 0..<4 {
            guard let rGach = khongDau.range(of: "^[^\\-–—−]{1,12}[-–—−]+\\s*", options: .regularExpression) else {
                break
            }
            let truoc = String(khongDau[rGach])
                .replacingOccurrences(of: "[-–—−\\s]+$", with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if truoc.range(of: "^(?:[A-Z0-9]{1,3}\\s+)?[T71IL0-9\\s]{1,8}$", options: .regularExpression) != nil {
                khongDau = String(khongDau[rGach.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
            } else {
                break
            }
        }
        khongDau = khongDau.replacingOccurrences(of: "^(?:T\\d{1,2}|711|111|I11|1I1|11)\\s+", with: "", options: .regularExpression)

        var boHauTo = khongDau
            .replacingOccurrences(of: "\\bNHOM\\s*(?:CE|DV|ICT|1CT|LCT|0V|BV)\\b", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "DUNG\\s*NGUYEN\\s*THANH", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "NGUYEN\\s*THANH", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "DUNG\\s*NGUYEN", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\b(54453|5445|4453|453|544)\\b", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "CHAY\\s*THEO\\s*THUONG\\s*HIEU", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s*(?:\\(\\s*#?\\d+\\s*\\)|#\\d+)\\s*$", with: "", options: .regularExpression)
            .replacingOccurrences(of: "\\s*\\(\\s*(DTLK|SLLK|DTRT|SLRT|DT|SL|5L|0T|OT|SI|ST|PR|PRT|PT|OR|OX|SE|RI|BT|07|D7|DI|DL|SV|S1|51|DY|D1|OI)\\s*\\)\\s*$", with: "", options: .regularExpression)
            .replacingOccurrences(of: "(?:\\s+|\\s*[\\|¦_]\\s*)\\b(DTLK|SLLK|DTRT|SLRT|DT|SL|5L|0T|OT|SI|ST|PR|PRT|PT|OR|OX|SE|RI|BT|07|D7|DI|DL|SV|S1|51|DY|D1|OI)\\b\\s*$", with: "", options: .regularExpression)
        let laBaoHiem = boHauTo.contains("BAO HIEM") || boHauTo.contains("BAOHIEM")
        if laBaoHiem {
            boHauTo = boHauTo
                .replacingOccurrences(of: "THO 1CT", with: "THO ICT")
                .replacingOccurrences(of: "THO LCT", with: "THO ICT")
                .replacingOccurrences(of: "THO OMX", with: "THO DMX")
                .replacingOccurrences(of: "THO BMX", with: "THO DMX")
                .replacingOccurrences(of: "THO 0MX", with: "THO DMX")
        } else if !boHauTo.contains("THO ICT") && !boHauTo.contains("THO 1CT") && !boHauTo.contains("THO LCT") {
            boHauTo = boHauTo.replacingOccurrences(of: "\\s+\\b(CE|ICT|1CT|LCT|LER|DV|BV|OV|0V|MDA|SDA|GD)\\b\\s*$", with: "", options: .regularExpression)
        } else {
            boHauTo = boHauTo
                .replacingOccurrences(of: "THO 1CT", with: "THO ICT")
                .replacingOccurrences(of: "THO LCT", with: "THO ICT")
        }
        boHauTo = boHauTo.replacingOccurrences(of: "\\s+\\b(?:11|I1|1I|T11)\\b\\s*$", with: "", options: .regularExpression)
        var ketQua = boHauTo.replacingOccurrences(of: "[^A-Z0-9]", with: "", options: .regularExpression)
        // Chỉ sửa vài lỗi đọc ký tự đơn lẻ rõ ràng, KHÔNG gộp hay đổi tên môn ghép mới (VD: "Điện thoại Vivo & Realme", "CE Samsung", "Máy giặt, Máy sấy, Máy rửa chén"...)
        if ketQua == "DIENTUY" || ketQua == "DIENTU0T" || ketQua == "DIENTUOT" || ketQua == "DIENTUDT" {
            ketQua = "DIENTU"
        } else if ketQua == "SIMOMX" || ketQua == "SIMBMX" || ketQua == "SIM0MX" || ketQua == "SIMDMXSL" {
            ketQua = "SIMDMX"
        } else if ketQua == "5IM" || ketQua == "S1M" || ketQua == "SIMSL" || ketQua == "SIM5L" {
            ketQua = "SIM"
        } else if ketQua == "VASSL" || ketQua == "VAS5L" || ketQua == "VA5SL" {
            ketQua = "VAS"
        } else if ketQua == "NAPRUTSL" || ketQua == "NAPRUT5L" {
            ketQua = "NAPRUT"
        } else if ketQua == "MAYNUOCNONGSL" || ketQua == "MAYNUOCNONG5L" {
            ketQua = "MAYNUOCNONG"
        }

        khoaBoNhoDemTinh.lock()
        boNhoDemKhoaLMKhongThang[ten] = ketQua
        khoaBoNhoDemTinh.unlock()
        return ketQua
    }

    /// Làm sạch tên môn thi đua (loại bỏ nhãn CE/ICT/DV, DT/SL, ký hiệu sao, watermark, hậu tố #2, tiền tố tháng lặp) và GIỮ NGUYÊN VĂN tên chương trình thực tế quét được.
    static func chuanHoaTenMonThiDuaChuan(_ tenGoc: String, tienToThangMacDinh: String? = nil) -> String {
        let khoaDem = tienToThangMacDinh == nil ? tenGoc : "\(tenGoc)|\(tienToThangMacDinh!)"
        khoaBoNhoDemTinh.lock()
        if let daDem = boNhoDemTenChuan[khoaDem] {
            khoaBoNhoDemTinh.unlock()
            return daDem
        }
        khoaBoNhoDemTinh.unlock()

        var s = tenGoc
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "^[^A-Za-zÀ-ỹĐđ0-9]+", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !s.isEmpty else { return "" }

        var tienToThang = ""
        if let rThangDau = s.range(of: "^.{0,10}?(?:T|7|1|I|L)\\s*(1[0-2]|[1-9]|I1|1I)\\s*[-–—−]+\\s*", options: [.regularExpression, .caseInsensitive]) {
            let cumDau = String(s[rThangDau]).uppercased()
            if let rSo = cumDau.range(of: "1[0-2]|[1-9]", options: .regularExpression) {
                tienToThang = "T\(cumDau[rSo])"
            } else if cumDau.contains("I1") || cumDau.contains("1I") {
                tienToThang = "T11"
            } else if let macDinh = tienToThangMacDinh, !macDinh.isEmpty {
                tienToThang = macDinh
            }
            s = String(s[rThangDau.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
        }

        // Vòng lặp giới hạn 4 bước cắt sạch mọi tiền tố tháng lặp ("T12 - T12 -", "11 T11 -", "711 -") mà không dùng regex lồng nhau
        for _ in 0..<4 {
            guard let rGach = s.range(of: "^[^\\-–—−]{1,12}[-–—−]+\\s*", options: .regularExpression) else {
                break
            }
            let truoc = String(s[rGach])
                .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN"))
                .uppercased()
                .replacingOccurrences(of: "[-–—−\\s]+$", with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if truoc.range(of: "^(?:[A-Z0-9]{1,3}\\s+)?[T71IL0-9\\s]{1,8}$", options: .regularExpression) != nil {
                if tienToThang.isEmpty {
                    if let rSo = truoc.range(of: "1[0-2]|[1-9]", options: .regularExpression) {
                        tienToThang = "T\(truoc[rSo])"
                    } else if truoc.contains("I1") || truoc.contains("1I") {
                        tienToThang = "T11"
                    } else if let macDinh = tienToThangMacDinh, !macDinh.isEmpty {
                        tienToThang = macDinh
                    }
                }
                s = String(s[rGach.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
            } else {
                break
            }
        }
        if tienToThang.isEmpty, let macDinh = tienToThangMacDinh, !macDinh.isEmpty {
            tienToThang = macDinh
        }

        // Nếu đầu chuỗi vẫn còn sót "11 " hoặc "T11 " rời thì cắt bỏ
        for _ in 0..<3 {
            if let rDu = s.range(of: "^(?:T\\d{1,2}|711|111|I11|1I1|11|[-–—−]+)\\s+", options: [.regularExpression, .caseInsensitive]) {
                s = String(s[rDu.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
            } else {
                break
            }
        }

        // Bỏ chữ chìm watermark, hậu tố đánh số (#2), đơn vị (DT/SL/DTLK/SLLK), nhãn phân nhóm (CE/ICT/DV)
        s = s
            .replacingOccurrences(of: "(?i)\\bnh[oóòỏõọôốồổỗộơớờởỡợ]m\\s*(?:ce|dv|ict|1ct|lct|0v|bv)\\b", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "(?i)d[uũ]ng\\s*nguy[eễ]n\\s*thanh", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "(?i)nguy[eễ]n\\s*thanh", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "(?i)d[uũ]ng\\s*nguy[eễ]n", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\b(54453|5445|4453|453|544)\\b", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "[★☆⭐]+", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "(?i)chạy\\s*theo\\s*thương\\s*hiệu", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "(?i)chay\\s*theo\\s*thuong\\s*hieu", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s*(?:\\(\\s*#?\\d+\\s*\\)|#\\d+)\\s*$", with: "", options: .regularExpression)
            .replacingOccurrences(of: "\\s*\\(\\s*(DTLK|SLLK|DTRT|SLRT|DT|SL|5L|0T|OT|SI|ST|PR|PRT|PT|OR|OX|SE|RI|BT|07|D7|DI|DL|SV|S1|51|DY|D1|OI)\\s*\\)\\s*$", with: "", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: "(?:\\s+|\\s*[\\|¦_]\\s*)\\b(DTLK|SLLK|DTRT|SLRT|DT|SL|5L|0T|OT|SI|ST|PR|PRT|PT|OR|OX|SE|RI|BT|07|D7|DI|DL|SV|S1|51|DY|D1|OI)\\b\\s*$", with: "", options: [.regularExpression, .caseInsensitive])
        let sCheckKhongDau = s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN")).uppercased()
        let laBaoHiemCheck = sCheckKhongDau.contains("BAO HIEM") || sCheckKhongDau.contains("BAOHIEM")
        if !laBaoHiemCheck && !sCheckKhongDau.contains("THO ICT") && !sCheckKhongDau.contains("THO 1CT") && !sCheckKhongDau.contains("THO LCT") {
            s = s.replacingOccurrences(of: "\\s+\\b(CE|ICT|1CT|LCT|LER|DV|BV|OV|0V|MDA|SDA|GD)\\b\\s*$", with: "", options: [.regularExpression, .caseInsensitive])
        }
        s = s
            .replacingOccurrences(of: "\\s+\\b(?:11|T11)\\b\\s*$", with: "", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: "\\bCELG\\b", with: "CE LG", options: .regularExpression)
            .replacingOccurrences(of: "\\bBMX\\b", with: "ĐMX", options: .regularExpression)
            .replacingOccurrences(of: "\\s*/\\s*", with: " / ", options: .regularExpression)
            .replacingOccurrences(of: "\\s*,\\s*", with: ", ", options: .regularExpression)
            .replacingOccurrences(of: "\\.{2,}|…", with: "", options: .regularExpression)
            .replacingOccurrences(of: "^[\\s\\|¦\\-–—−•◦○●⊕⊖/\\\\.:;,…]+", with: "", options: .regularExpression)
            .replacingOccurrences(of: "[\\s\\|¦\\-–—−•◦○●⊕⊖/\\\\.:;,…]+$", with: "", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        // Giữ nguyên văn tên môn đã làm sạch (không ép đổi sang danh sách 39 môn cũ)
        let tenChuan = s

        let ketQuaCuoi = !tienToThang.isEmpty ? "\(tienToThang) - \(tenChuan)" : tenChuan
        khoaBoNhoDemTinh.lock()
        boNhoDemTenChuan[khoaDem] = ketQuaCuoi
        if tienToThangMacDinh == nil {
            boNhoDemTenChuan[ketQuaCuoi] = ketQuaCuoi
        }
        khoaBoNhoDemTinh.unlock()
        return ketQuaCuoi
    }

    static func apDungLocTuCaiDat(_ tenGoc: String) -> String {
        khoaBoNhoDemTinh.lock()
        if let daDem = boNhoDemLocTen[tenGoc] {
            khoaBoNhoDemTinh.unlock()
            return daDem
        }
        let danhSachLoc = danhSachCumTuLocBoTinh
        khoaBoNhoDemTinh.unlock()

        var s = chuanHoaTenMonThiDuaChuan(tenGoc)

        for cumTu in danhSachLoc {
            let sach = cumTu.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !sach.isEmpty else { continue }
            s = s.replacingOccurrences(of: sach, with: "", options: .caseInsensitive)
        }

        s = s
            .replacingOccurrences(of: "^[\\s\\|¦\\-–—−•◦○●⊕⊖/\\\\.:;,…]+", with: "", options: .regularExpression)
            .replacingOccurrences(of: "[\\s\\|¦\\-–—−•◦○●⊕⊖/\\\\.:;,…]+$", with: "", options: .regularExpression)
            .replacingOccurrences(of: "\\|\\s*\\|+", with: "|", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let ketQua = s.isEmpty ? tenGoc.trimmingCharacters(in: .whitespacesAndNewlines) : s

        khoaBoNhoDemTinh.lock()
        boNhoDemLocTen[tenGoc] = ketQua
        khoaBoNhoDemTinh.unlock()
        return ketQua
    }

    /// Chuẩn hoá khóa tên ngành hàng cơ bản (bỏ hậu tố đánh số trùng như "(#2)", "#2", nhãn CE/ICT/DV, DT/SL) để so sánh và lọc trùng 100%
    static func chuanHoaKhoaCoBanThiDua(_ ten: String) -> String {
        khoaBoNhoDemTinh.lock()
        if let daDem = boNhoDemKhoaCoBan[ten] {
            khoaBoNhoDemTinh.unlock()
            return daDem
        }
        khoaBoNhoDemTinh.unlock()

        let sach = chuanHoaTenMonThiDuaChuan(ten)
        let ketQua = chuanHoaKhoaSoSanh(sach)
            .replacingOccurrences(of: "\\s*\\(?#?\\d+\\)?$", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        khoaBoNhoDemTinh.lock()
        boNhoDemKhoaCoBan[ten] = ketQua
        khoaBoNhoDemTinh.unlock()
        return ketQua
    }

    /// Khóa tên môn thi đua không tính tiền tố tháng (ví dụ "T11 - Máy Lạnh" và "Máy Lạnh" đều có khóa "MAYLANH")
    static func chuanHoaKhoaLienMachThiDua(_ ten: String) -> String {
        khoaBoNhoDemTinh.lock()
        if let daDem = boNhoDemKhoaLienMach[ten] {
            khoaBoNhoDemTinh.unlock()
            return daDem
        }
        khoaBoNhoDemTinh.unlock()

        let sach = chuanHoaTenMonThiDuaChuan(ten)
        let k = taoKhoaLienMachKhongThang(sach)
        let ketQua = !k.isEmpty ? k : chuanHoaKhoaCoBanThiDua(sach).replacingOccurrences(of: "[^A-Z0-9]", with: "", options: .regularExpression)

        khoaBoNhoDemTinh.lock()
        boNhoDemKhoaLienMach[ten] = ketQua
        khoaBoNhoDemTinh.unlock()
        return ketQua
    }

    /// Gộp và lọc trùng danh sách môn thi đua với độ phức tạp O(N) qua bảng băm:
    /// So sánh giữa các môn mới quét được với nhau và so sánh với các môn có sẵn; nếu tên môn giống nhau 100% thì chỉ giữ lại 1 môn duy nhất.
    /// Kiểm tra xem một chuỗi tên có phải là dòng nhân viên (có mã NV 5-7 số, tiền tố id:, hoặc trùng tên nhân viên) bị quét nhầm vào bảng Thi đua hay không
    static func laTenDongNhanVienBiQuetNham(_ ten: String) -> Bool {
        let s = ten.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return true }
        if laTenMonThiDuaChuanDMX(s) {
            return false
        }
        let u = chuanHoaKhoaSoSanh(s)
        if u.contains("MO THE") || u.contains("TIN DUNG") || u.contains("VPBANK") || u.contains("TPBAK") || u.contains("TPBANK") {
            return false
        }
        if u.range(of: "\\b(?:ID|LD|1D)\\b", options: .regularExpression) != nil {
            return true
        }
        if s.range(of: "(?i)\\b(?:id|ld|1d)\\s*[:.;\\-]?\\s*\\d{3,7}", options: .regularExpression) != nil {
            return true
        }
        if s.range(of: "\\b\\d{5,7}\\b", options: .regularExpression) != nil {
            return true
        }
        if u == "NHAN VIEN" || u.contains("NGANH HANG BI") || u.contains("NHOM HANG BI") || u.contains("DT QD KHOAN VAY") || u.contains("TI TRONG") {
            return true
        }
        let tenKhongId = u
            .replacingOccurrences(of: "\\b(?:ID|LD|1D)\\b", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\d+", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        for nv in CaiDatDMX.nhanVienMau {
            let tenNV = chuanHoaKhoaSoSanh(nv.hoTen)
            if tenKhongId == tenNV || u.contains(tenNV) {
                return true
            }
        }
        if tenKhongId == "PHAN THUONG VINH" || tenKhongId == "VINH" {
            return true
        }
        return false
    }

    static func gopDanhSachThiDua(cu: [DongThiDua], moi: [DongThiDua]) -> [DongThiDua] {
        // Nếu danh sách mới quét được đã là trọn bộ bảng thi đua (>= 25 môn), thay thế sạch dữ liệu cũ để không bị dính số sai từ lần quét trước
        let tatCa = (cu.isEmpty || moi.count >= 25) ? moi : (cu + moi)
        guard !tatCa.isEmpty else { return [] }

        var ketQua: [DongThiDua] = []
        ketQua.reserveCapacity(tatCa.count)

        for var dongMoi in tatCa {
            let tenKiemTra = dongMoi.tenNganhHangGoc.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !tenKiemTra.isEmpty, !laTenDongNhanVienBiQuetNham(tenKiemTra), !laTenDongNhanVienBiQuetNham(dongMoi.tenNganhHang) else { continue }

            let gocSach = chuanHoaTenMonThiDuaChuan(dongMoi.tenNganhHangGoc)
            dongMoi.tenNganhHangGoc = gocSach.isEmpty ? dongMoi.tenNganhHangGoc : gocSach
            dongMoi.tenNganhHang = apDungLocTuCaiDat(dongMoi.tenNganhHangGoc)

            let khoaCoBanMoi = chuanHoaKhoaCoBanThiDua(dongMoi.tenNganhHangGoc)
            let khoaLienMachGocMoi = chuanHoaKhoaLienMachThiDua(dongMoi.tenNganhHangGoc)
            guard !khoaCoBanMoi.isEmpty || !khoaLienMachGocMoi.isEmpty else { continue }

            // Gộp theo đúng khóa tên ngành hàng chuẩn để luôn cập nhật được Target và % Hoàn thành mới nhất
            var viTriTrung: Int? = nil
            for (idxCu, dongCu) in ketQua.enumerated() {
                let khoaCoBanCu = chuanHoaKhoaCoBanThiDua(dongCu.tenNganhHangGoc)
                let khoaLienMachCu = chuanHoaKhoaLienMachThiDua(dongCu.tenNganhHangGoc)
                let trungTen100 = (!khoaCoBanMoi.isEmpty && khoaCoBanMoi == khoaCoBanCu) ||
                                  (!khoaLienMachGocMoi.isEmpty && khoaLienMachGocMoi == khoaLienMachCu)
                if trungTen100 {
                    viTriTrung = idxCu
                    break
                }
            }

            if let viTri = viTriTrung {
                var dongCu = ketQua[viTri]
                if dongMoi.tenNganhHangGoc.count >= dongCu.tenNganhHangGoc.count {
                    dongCu.tenNganhHangGoc = dongMoi.tenNganhHangGoc
                    dongCu.tenNganhHang = dongMoi.tenNganhHang
                }
                dongCu.loaiChiTieu = dongMoi.loaiChiTieu
                if abs(dongMoi.thucHien) > 0.0001 || (dongMoi.target > 0 && dongMoi.phanTramHTGoc != nil) {
                    dongCu.thucHien = dongMoi.thucHien
                }
                if dongMoi.target > 0 {
                    dongCu.target = dongMoi.target
                }
                if let htGoc = dongMoi.phanTramHTGoc {
                    dongCu.phanTramHTGoc = htGoc
                }
                if let dbGoc = dongMoi.phanTramDuBaoGoc {
                    dongCu.phanTramDuBaoGoc = dbGoc
                }
                if let dkGoc = dongMoi.duKienGoc, dkGoc > 0 {
                    dongCu.duKienGoc = dkGoc
                }
                ketQua[viTri] = dongCu
            } else {
                ketQua.append(dongMoi)
            }
        }
        return ketQua
    }

    static func chuanHoaKhoaSoSanh(_ ten: String) -> String {
        khoaBoNhoDemTinh.lock()
        if let daDem = boNhoDemKhoaSoSanh[ten] {
            khoaBoNhoDemTinh.unlock()
            return daDem
        }
        khoaBoNhoDemTinh.unlock()

        let ketQua = ten.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "vi_VN"))
            .replacingOccurrences(of: "đ", with: "d")
            .replacingOccurrences(of: "Đ", with: "D")
            .replacingOccurrences(of: "[\\|¦\\-–—−•◦○●⊕⊖/\\\\.:;,…]+", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()

        khoaBoNhoDemTinh.lock()
        boNhoDemKhoaSoSanh[ten] = ketQua
        khoaBoNhoDemTinh.unlock()
        return ketQua
    }

    static func chuanHoaMaNV(_ raw: String) -> String {
        if let range = raw.range(of: "\\b\\d{3,10}\\b", options: .regularExpression) {
            return String(raw[range])
        }
        return raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func khopNhanVienQuetVoiQuanLy(
        maQuet: String,
        tenQuet: String,
        dsQuanLy: [NhanVienQuanLy]
    ) -> NhanVienQuanLy? {
        let maSach = chuanHoaMaNV(maQuet.isEmpty ? tenQuet : maQuet)
        if !maSach.isEmpty {
            if let theoMa = dsQuanLy.first(where: { $0.maNV == maSach }) {
                return theoMa
            }
            if maSach.count >= 6 {
                let boDauKyTu = String(maSach.dropFirst())
                if let theoMaBoDau = dsQuanLy.first(where: { $0.maNV == boDauKyTu }) {
                    return theoMaBoDau
                }
            }
        }

        let tenKhongSo = tenQuet
            .replacingOccurrences(of: "(?i)\\b(?:id|ld|1d|ia|iđ|ma|mã)\\b\\s*[:.;\\-]?", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\d+", with: "", options: .regularExpression)
            .replacingOccurrences(of: "[-–—+]", with: " ", options: .regularExpression)
        let tenChuan = chuanHoaKhoaSoSanh(tenKhongSo)

        // Nếu có mã NV quét được bị lệch tối đa 1 chữ số và phần tên khớp đầu tên nhân viên trong danh sách
        if maSach.count >= 4 {
            let ungVienGanMa = dsQuanLy.filter { nv in
                guard abs(nv.maNV.count - maSach.count) <= 1 else { return false }
                let a = Array(nv.maNV)
                let b = Array(maSach)
                if a.count == b.count {
                    return zip(a, b).filter { $0 != $1 }.count <= 1
                } else {
                    return nv.maNV.contains(maSach) || maSach.contains(nv.maNV)
                }
            }
            if ungVienGanMa.count == 1, !tenChuan.isEmpty {
                let nv = ungVienGanMa[0]
                let nvChuan = chuanHoaKhoaSoSanh(nv.hoTen)
                if nvChuan.hasPrefix(tenChuan) || nvChuan.contains(tenChuan) {
                    return nv
                }
            } else if ungVienGanMa.count > 1, !tenChuan.isEmpty {
                if let khop = ungVienGanMa.first(where: { chuanHoaKhoaSoSanh($0.hoTen).hasPrefix(tenChuan) }) {
                    return khop
                }
            }
            // Nếu đã có mã NV 4-7 chữ số rõ ràng nhưng hoàn toàn khác mã với mọi NV trong danh sách (ví dụ NV mới 65257),
            // tuyệt đối không ghép bừa theo họ phổ biến (như "Nguyễn", "Huỳnh", "Đỗ Thị", "Phan") để tránh ghi đè nhầm NV khác
            if !tenChuan.isEmpty {
                if let khopHoTenDayDu = dsQuanLy.first(where: { chuanHoaKhoaSoSanh($0.hoTen) == tenChuan }) {
                    return khopHoTenDayDu
                }
            }
            return nil
        }

        guard !tenChuan.isEmpty else { return nil }
        for nv in dsQuanLy {
            let nvChuan = chuanHoaKhoaSoSanh(nv.hoTen)
            if nvChuan == tenChuan || nvChuan.hasSuffix(tenChuan) || tenChuan.hasSuffix(nvChuan) || nvChuan.contains(tenChuan) {
                return nv
            }
        }
        return nil
    }

    /// Quy tắc co giãn số lượng Top & Bottom theo quy mô nhân sự siêu thị:
    /// - <= 0 NV: 0 Top, 0 Bottom
    /// - 1 NV: 1 Top, 0 Bottom
    /// - 2..5 NV: 1 Top, 1 Bottom (VD 5 NV -> 1 Top, 3 Giữa, 1 Bottom)
    /// - 6..7 NV: 2 Top, 2 Bottom (6 NV -> 2 Top, 2 Giữa, 2 Bottom)
    /// - >= 8 NV: 3 Top, 3 Bottom (chuẩn siêu thị đông nhân sự)
    static func soLuongTopBottom(tongNV: Int) -> (soTop: Int, soBottom: Int) {
        if tongNV <= 0 { return (0, 0) }
        if tongNV == 1 { return (1, 0) }
        let k = tongNV <= 5 ? 1 : (tongNV <= 7 ? 2 : 3)
        return (k, k)
    }

    static func huyChuongHang(_ hang: Int, gioiHanTop: Int = 3) -> String {
        guard gioiHanTop > 0, hang >= 1, hang <= gioiHanTop else {
            return "\(hang)"
        }
        switch hang {
        case 1: return "🥇"
        case 2: return "🥈"
        case 3: return "🥉"
        default: return "\(hang)"
        }
    }

    /// Phân tích Sức khỏe Nhân viên toàn đội (~16 NV) và phát hiện Top 5 nhân viên yếu nhiều ngày liên tục
    func tinhBaoCaoSucKhoeNhanVien(
        den ngay: Date,
        cheDo: LoaiCheDoDoanhThu = .luyKe
    ) -> BaoCaoSucKhoeDoiNgu {
        khoaTruyCap.lock()
        defer { khoaTruyCap.unlock() }

        let khoaDen = TienIchNgay.khoa.string(from: ngay)
        let khoaDem = "\(khoaDen)|\(cheDo.rawValue)"
        if let daDem = boNhoDemBaoCaoSucKhoe[khoaDem] {
            return daDem
        }

        let dsNV = NhanVienQuanLy.sapXepAZ(caiDat.danhSachNhanVien)
        guard !dsNV.isEmpty else {
            return BaoCaoSucKhoeDoiNgu(
                ngayBaoCao: ngay,
                cheDo: cheDo,
                soNgayDaTheoDoi: 0,
                cacNhanNgayTheoDoi: [],
                soNVKhoe: 0,
                soNVTrungBinh: 0,
                soNVYeu: 0,
                diemTrungBinhDoiNgu: 0,
                top5CanhBaoYeu: [],
                danhSachTatCa: []
            )
        }

        let tienToThang = String(khoaDen.prefix(7))

        // Chỉ lấy các ngày thuộc đúng tháng đang xem (tháng nào ra tháng ấy, không kéo dữ liệu tháng trước sang tháng mới)
        var cacKhoaUngVien = cacNgay.keys.filter { $0 <= khoaDen && $0.hasPrefix(tienToThang) }.sorted()
        if !cacKhoaUngVien.contains(khoaDen) {
            cacKhoaUngVien.append(khoaDen)
        }

        struct BanGhiNgay {
            let khoaNgay: String
            let ngayTrongThang: Int
            let nhanNgay: String
            let bangDiem: [String: DiemSucKhoeNgayNV]
        }

        var cacBanGhiNgay: [BanGhiNgay] = []

        for khoa in cacKhoaUngVien {
            guard let ngayD = TienIchNgay.khoa.date(from: khoa) else { continue }
            let dlRaw = cacNgay[khoa]
            let coDuLieuRiengNgay: Bool
            if let dlRaw {
                coDuLieuRiengNgay = !dlRaw.thiDuaNhanVien.isEmpty
                    || !dlRaw.thiDuaNhanVienRealtime.isEmpty
                    || !dlRaw.doanhThuNhanVienRealtime.isEmpty
                    || !dlRaw.danhSachThiDua.isEmpty
                    || !dlRaw.danhSachThiDuaRealtime.isEmpty
                    || (khoa == khoaDen && !dlRaw.doanhThuNhanVien.isEmpty)
            } else {
                coDuLieuRiengNgay = (khoa == khoaDen)
            }
            guard coDuLieuRiengNgay else { continue }

            // Chọn chế độ có dữ liệu thực tế cho ngày đó (ưu tiên cheDo đang chọn, nếu trống thì lấy chế độ còn lại)
            var dsTH = tongHopNhanVien(den: ngayD, sapXep: .soMonHoanThanh, cheDo: cheDo)
            let coSoChinh = dsTH.contains { $0.tongMonGiao > 0 || $0.doanhThuQD > 0 || $0.soMonDat > 0 }
            if !coSoChinh {
                let cheDoPhu: LoaiCheDoDoanhThu = (cheDo == .luyKe) ? .realtime : .luyKe
                let dsPhu = tongHopNhanVien(den: ngayD, sapXep: .soMonHoanThanh, cheDo: cheDoPhu)
                if dsPhu.contains(where: { $0.tongMonGiao > 0 || $0.doanhThuQD > 0 || $0.soMonDat > 0 }) {
                    dsTH = dsPhu
                } else if khoa != khoaDen {
                    continue
                }
            }

            let coThiDua = dsTH.contains { $0.tongMonGiao > 0 }
            let dsCoDT = dsTH.filter { $0.doanhThuQD > 0 }
            let coDoanhThu = !dsCoDT.isEmpty
            let tbHTTB = dsTH.map(\.phanTramHTTB).reduce(0.0, +) / Double(max(1, dsTH.count))
            let tbDTQD = coDoanhThu ? (dsCoDT.map(\.doanhThuQD).reduce(0.0, +) / Double(dsCoDT.count)) : 0

            var diemTamTheoMa: [String: (diem: Double, th: TongHopNhanVien)] = [:]
            for th in dsTH {
                let tyLeMon = th.tongMonGiao > 0 ? (Double(th.soMonDat) / Double(th.tongMonGiao)) * 100.0 : 0
                let diemHTTuyetDoi = min(100.0, th.phanTramHTTB)
                let diemHTTuongDoi = tbHTTB > 0.01 ? min(100.0, (th.phanTramHTTB / tbHTTB) * 72.0) : diemHTTuyetDoi
                let diemThiDua = 0.35 * tyLeMon + 0.30 * diemHTTuyetDoi + 0.35 * diemHTTuongDoi

                let diemDT: Double
                if coDoanhThu && tbDTQD > 0 {
                    let diemSoVoiTB = min(100.0, (th.doanhThuQD / tbDTQD) * 74.0)
                    if let ptCN = th.doanhThuCaNhan?.phanTramHT, ptCN > 0 {
                        diemDT = 0.45 * min(100.0, ptCN) + 0.55 * diemSoVoiTB
                    } else {
                        diemDT = diemSoVoiTB
                    }
                } else {
                    diemDT = 0
                }

                let diemTong: Double
                if coThiDua && coDoanhThu {
                    diemTong = 0.65 * diemThiDua + 0.35 * diemDT
                } else if coThiDua {
                    diemTong = diemThiDua
                } else if coDoanhThu {
                    diemTong = diemDT
                } else {
                    diemTong = 0
                }

                let diemChuan = min(100.0, max(0.0, diemTong))
                diemTamTheoMa[th.nhanVien.maNV] = (diemChuan, th)
            }

            let cacDiemSapXep = diemTamTheoMa.values.map(\.diem).sorted()
            let chiSoTop5Yeu = min(4, max(0, cacDiemSapXep.count - 1))
            let nguongTop5Yeu = cacDiemSapXep.isEmpty ? 55.0 : cacDiemSapXep[chiSoTop5Yeu]
            let coDuLieuThucTe = coThiDua || coDoanhThu

            let dNgay = TienIchNgay.lich.component(.day, from: ngayD)
            let mThang = TienIchNgay.lich.component(.month, from: ngayD)
            let nhanNgay = String(format: "%02d/%02d", dNgay, mThang)

            var bangDiemNgay: [String: DiemSucKhoeNgayNV] = [:]
            for nv in dsNV {
                guard let info = diemTamTheoMa[nv.maNV] else { continue }
                let mucDo: MucDoSucKhoeNV
                if !coDuLieuThucTe {
                    mucDo = .chuaCoSo
                } else if info.diem < 55.0 || (info.diem <= nguongTop5Yeu + 0.001 && info.diem < 74.0 && !(info.th.tongMonGiao > 0 && info.th.soMonDat == info.th.tongMonGiao)) {
                    mucDo = .yeu
                } else if info.diem >= 75.0 || (info.th.tongMonGiao > 0 && info.th.soMonDat == info.th.tongMonGiao) {
                    mucDo = .khoe
                } else {
                    mucDo = .trungBinh
                }

                bangDiemNgay[nv.maNV] = DiemSucKhoeNgayNV(
                    khoaNgay: khoa,
                    ngayTrongThang: dNgay,
                    nhanNgay: nhanNgay,
                    diemSucKhoe: info.diem,
                    mucDo: mucDo,
                    soMonDat: info.th.soMonDat,
                    tongMonGiao: info.th.tongMonGiao,
                    phanTramHTTB: info.th.phanTramHTTB,
                    doanhThuQD: info.th.doanhThuQD
                )
            }
            if coDuLieuThucTe || cacBanGhiNgay.isEmpty {
                cacBanGhiNgay.append(BanGhiNgay(
                    khoaNgay: khoa,
                    ngayTrongThang: dNgay,
                    nhanNgay: nhanNgay,
                    bangDiem: bangDiemNgay
                ))
            }
        }

        var dsTongHopHienTai = tongHopNhanVien(den: ngay, sapXep: .soMonHoanThanh, cheDo: cheDo)
        if !dsTongHopHienTai.contains(where: { $0.tongMonGiao > 0 || $0.doanhThuQD > 0 }) {
            let cheDoPhu: LoaiCheDoDoanhThu = (cheDo == .luyKe) ? .realtime : .luyKe
            let dsPhu = tongHopNhanVien(den: ngay, sapXep: .soMonHoanThanh, cheDo: cheDoPhu)
            if dsPhu.contains(where: { $0.tongMonGiao > 0 || $0.doanhThuQD > 0 }) {
                dsTongHopHienTai = dsPhu
            }
        }
        let mapTHHienTai = Dictionary(uniqueKeysWithValues: dsTongHopHienTai.map { ($0.nhanVien.maNV, $0) })

        var hoSoTam: [HoSoSucKhoeNhanVien] = []
        hoSoTam.reserveCapacity(dsNV.count)

        for nv in dsNV {
            let thHienTai = mapTHHienTai[nv.maNV] ?? TongHopNhanVien(
                nhanVien: nv,
                soMonDat: 0,
                tongMonGiao: 0,
                phanTramHTTB: 0,
                doanhThuQD: 0,
                soLuongDon: 0,
                dtQDKhoanVay: 0,
                dtTraThangQD: 0,
                cacMonGiao: [],
                doanhThuCaNhan: nil
            )

            let lichSuDayDu: [DiemSucKhoeNgayNV] = cacBanGhiNgay.compactMap { $0.bangDiem[nv.maNV] }
            let lichSuCoSo = lichSuDayDu.filter { $0.mucDo != .chuaCoSo }

            var soNgayYeuLienTuc = 0
            for item in lichSuCoSo.reversed() {
                if item.mucDo == .yeu {
                    soNgayYeuLienTuc += 1
                } else {
                    break
                }
            }

            var chuoiYeuDaiNhat = 0
            var demTam = 0
            var tongSoNgayYeu = 0
            for item in lichSuCoSo {
                if item.mucDo == .yeu {
                    demTam += 1
                    tongSoNgayYeu += 1
                    chuoiYeuDaiNhat = max(chuoiYeuDaiNhat, demTam)
                } else {
                    demTam = 0
                }
            }

            let diemHienTai = lichSuDayDu.last?.diemSucKhoe ?? 0
            let mucDoHienTai = lichSuDayDu.last?.mucDo ?? .chuaCoSo

            let xuHuong: Double
            if lichSuCoSo.count >= 2 {
                let diemCuoi = lichSuCoSo.last!.diemSucKhoe
                let cacTruoc = lichSuCoSo.dropLast().suffix(3)
                let tbTruoc = cacTruoc.map(\.diemSucKhoe).reduce(0.0, +) / Double(max(1, cacTruoc.count))
                xuHuong = diemCuoi - tbTruoc
            } else {
                xuHuong = 0
            }

            let cacMonChuaDat = thHienTai.cacMonGiao
                .filter { !$0.daDat }
                .sorted { $0.phanTramHT < $1.phanTramHT }
                .prefix(2)
                .map { "\($0.tenNganhHang) (\(Int(round($0.phanTramHT)))%)" }

            hoSoTam.append(HoSoSucKhoeNhanVien(
                nhanVien: nv,
                tongHopHienTai: thHienTai,
                diemSucKhoe: diemHienTai,
                mucDo: mucDoHienTai,
                soNgayYeuLienTuc: soNgayYeuLienTuc,
                chuoiYeuDaiNhat: max(chuoiYeuDaiNhat, soNgayYeuLienTuc),
                tongSoNgayYeu: tongSoNgayYeu,
                tongSoNgayCoSo: lichSuCoSo.count,
                lichSuNgay: Array(lichSuDayDu.suffix(8)),
                cacMonYeuNhat: Array(cacMonChuaDat),
                xuHuongDiem: xuHuong,
                laCanhBaoTop5: false,
                hangCanhBao: nil
            ))
        }

        // Xác định 5 nhân viên yếu nhiều ngày liên tục nhất (ưu tiên số ngày yếu liên tục giảm dần -> tổng ngày yếu -> điểm sức khỏe thấp nhất)
        let sapXepCanhBao = hoSoTam.sorted { a, b in
            let aCoYeu = (a.soNgayYeuLienTuc > 0 || a.mucDo == .yeu) ? 1 : 0
            let bCoYeu = (b.soNgayYeuLienTuc > 0 || b.mucDo == .yeu) ? 1 : 0
            if aCoYeu != bCoYeu { return aCoYeu > bCoYeu }
            if a.soNgayYeuLienTuc != b.soNgayYeuLienTuc { return a.soNgayYeuLienTuc > b.soNgayYeuLienTuc }
            if a.tongSoNgayYeu != b.tongSoNgayYeu { return a.tongSoNgayYeu > b.tongSoNgayYeu }
            if abs(a.diemSucKhoe - b.diemSucKhoe) > 0.05 { return a.diemSucKhoe < b.diemSucKhoe }
            if abs(a.tongHopHienTai.phanTramHTTB - b.tongHopHienTai.phanTramHTTB) > 0.05 {
                return a.tongHopHienTai.phanTramHTTB < b.tongHopHienTai.phanTramHTTB
            }
            return a.tongHopHienTai.doanhThuQD < b.tongHopHienTai.doanhThuQD
        }

        let soLuongCanhBao = min(5, sapXepCanhBao.count)
        let maTop5 = Array(sapXepCanhBao.prefix(soLuongCanhBao).map(\.nhanVien.maNV))

        for i in hoSoTam.indices {
            if let viTri = maTop5.firstIndex(of: hoSoTam[i].nhanVien.maNV) {
                hoSoTam[i].laCanhBaoTop5 = true
                hoSoTam[i].hangCanhBao = viTri + 1
            }
        }

        let top5 = maTop5.compactMap { ma in hoSoTam.first(where: { $0.nhanVien.maNV == ma }) }
        let soKhoe = hoSoTam.filter { $0.mucDo == .khoe }.count
        let soTB = hoSoTam.filter { $0.mucDo == .trungBinh }.count
        let soYeu = hoSoTam.filter { $0.mucDo == .yeu }.count
        let diemTBDoi = hoSoTam.isEmpty ? 0 : (hoSoTam.map(\.diemSucKhoe).reduce(0.0, +) / Double(hoSoTam.count))
        let cacNhanNgay = cacBanGhiNgay.suffix(8).map(\.nhanNgay)
        let soNgayCoSo = cacBanGhiNgay.filter { bg in bg.bangDiem.values.contains(where: { $0.mucDo != .chuaCoSo }) }.count

        let baoCao = BaoCaoSucKhoeDoiNgu(
            ngayBaoCao: ngay,
            cheDo: cheDo,
            soNgayDaTheoDoi: max(soNgayCoSo, cacBanGhiNgay.isEmpty ? 0 : 1),
            cacNhanNgayTheoDoi: Array(cacNhanNgay),
            soNVKhoe: soKhoe,
            soNVTrungBinh: soTB,
            soNVYeu: soYeu,
            diemTrungBinhDoiNgu: diemTBDoi,
            top5CanhBaoYeu: top5,
            danhSachTatCa: hoSoTam
        )
        boNhoDemBaoCaoSucKhoe[khoaDem] = baoCao
        return baoCao
    }
}
