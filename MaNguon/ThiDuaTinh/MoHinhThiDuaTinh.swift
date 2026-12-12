import UIKit
import UniformTypeIdentifiers
import Photos

// MARK: - Mô Hình Dữ Liệu Thi Đua Tỉnh (VTB - Siêu Thị - Thi Đua)

enum CheDoDuLieuVTB: Int {
    case luyKe = 0
    case realtime = 1

    var tenHienThi: String {
        switch self {
        case .luyKe: return "Lũy kế"
        case .realtime: return "Realtime"
        }
    }
}

struct NhanCotVTB {
    let targetThuc: String
    let dtThuc: String
    let dkHTThuc: String
    let targetQD: String
    let dtQD: String
    let dkHTQD: String

    static let macDinhLuyKe = NhanCotVTB(
        targetThuc: "Target 111% T12",
        dtThuc: "DT thực LK",
        dkHTThuc: "Dự kiến HT",
        targetQD: "Target 111% T12 QĐ",
        dtQD: "DTQĐ LK",
        dkHTQD: "DK HT"
    )

    static let macDinhRealtime = NhanCotVTB(
        targetThuc: "Target Ngày (DT Thực)",
        dtThuc: "RT DT Thực",
        dkHTThuc: "Dự kiến % DT Thực",
        targetQD: "Target Ngày QĐ",
        dtQD: "RT DT QĐ",
        dkHTQD: "Dự kiến % DT QĐ"
    )
}

struct DongVTBTinh {
    let tinh: String
    let slShop: Int
    let targetThuc: Double
    let dtThuc: Double
    let dkHTThuc: Double
    let targetQD: Double
    let dtQD: Double
    let dkHTQD: Double
}

struct DongVTBKenh {
    let tinh: String
    let kenh: String
    let targetThuc: Double
    let dtThuc: Double
    let dkHTThuc: Double
    let targetQD: Double
    let dtQD: Double
    let dkHTQD: Double
}

enum LoaiXepHangST: Int {
    case top = 0
    case giua = 1
    case bottom = 2

    var nhanHienThi: String {
        switch self {
        case .top: return "Top 35%"
        case .giua: return "Trung bình"
        case .bottom: return "Bot 35%"
        }
    }
}

struct DongSieuThiTinh {
    let tinh: String
    let boss: String
    let kenhXepHang: String
    let kenh: String
    let maChiNhanh: String
    let tenST: String
    let dkHTChinh: Double
    let dkHTPhu: Double?
    let slSTTrongKenh: Int
    let xepHangSo: Int
    let xepHangText: String
    let loaiXepHang: LoaiXepHangST
}

struct MonThiDuaTinh {
    let tenMon: String
    let phanTram: Double // Dạng thập phân: 0.75 = 75%, 1.2 = 120%
}

struct DongThiDuaTinh {
    let tinh: String
    let tenNhom: String
    let nhDatText: String
    let soMonDat: Int
    let tongSoMon: Int
    let cacMon: [MonThiDuaTinh]

    var trungBinhPhanTram: Double {
        guard !cacMon.isEmpty else { return 0 }
        let tong = cacMon.reduce(0.0) { $0 + $1.phanTram }
        return tong / Double(cacMon.count)
    }
}

struct NhomThiDuaTinh {
    let tenNhom: String
    let cacTinh: [DongThiDuaTinh]
}

struct DongThiDuaSieuThi {
    let tinh: String
    let boss: String
    let kenh: String
    let maST: String
    let tenST: String
    let soNHDat: Int
    let tongNH: Int
    let tyLeDat: Double
    let slST: Int
    let xhST: Int
    let xepHangThiDua: String
    let cacMon: [MonThiDuaTinh]
}

struct DongXHSieuThiRT {
    let tinh: String
    let kenh: String
    let maKho: String
    let tenST: String
    let soMonRT: Int
    let soMonDK: Int
}

struct DongDataThiDuaMon {
    let tinh: String
    let kenh: String
    let boss: String
    let maKho: String
    let tenST: String
    let tenMon: String
    let target: Double?
    let thucHien: Double?
    let phanTramHT: Double
    let phanTramDK: Double?
    let xepHangGoc: String
}

struct DuLieuFileThiDuaTinh {
    let cheDo: CheDoDuLieuVTB
    let tenFile: String
    let thoiGianBaoCao: String
    let nhanCotVTB: NhanCotVTB
    let vtbTinh: [DongVTBTinh]
    let vtbKenh: [DongVTBKenh]
    let sieuThi: [DongSieuThiTinh]
    let nhomThiDua: [NhomThiDuaTinh]
    let thiDuaSieuThi: [DongThiDuaSieuThi]
    let xhSieuThiRT: [DongXHSieuThiRT]
    let dataThiDuaMon: [DongDataThiDuaMon]
    let coCotDK111: Bool
    let coCotQD: Bool

    var danhSachTinh: [String] {
        var ketQua: [String] = []
        var daCo = Set<String>()
        for d in vtbTinh {
            let khoa = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(d.tinh)
            if !khoa.isEmpty && !daCo.contains(khoa) {
                daCo.insert(khoa)
                ketQua.append(d.tinh)
            }
        }
        if ketQua.isEmpty {
            for n in nhomThiDua {
                for d in n.cacTinh {
                    let khoa = BoPhanTichExcelThiDuaTinh.chuanHoaTimKiem(d.tinh)
                    if !khoa.isEmpty && !daCo.contains(khoa) {
                        daCo.insert(khoa)
                        ketQua.append(d.tinh)
                    }
                }
            }
        }
        return ketQua
    }
}

// MARK: - Bộ Phân Tích File Excel Lũy Kế & Realtime (Sheet VTB, Sieuthi/RT_DTHU, Thidua/THIDUA)
