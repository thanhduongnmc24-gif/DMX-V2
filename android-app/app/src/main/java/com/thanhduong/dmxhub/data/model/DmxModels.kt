package com.thanhduong.dmxhub.data.model

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.doubleOrNull

@Serializable
data class PhienDangNhapDMX(
    @SerialName("access_token") val accessToken: String = "",
    @SerialName("refresh_token") val refreshToken: String = "",
    @SerialName("expires_at") val expiresAt: Long = 0L,
    @SerialName("user_id") val userId: String? = null,
    @SerialName("ten_dang_nhap") val tenDangNhap: String = "",
    @SerialName("la_admin") val laAdmin: Boolean? = null,
    @SerialName("cho_dung_bot") val choDungBot: Boolean? = null,
    @SerialName("cho_xem_thi_dua_tinh") val choXemThiDuaTinh: Boolean? = null,
    @SerialName("cho_xem_don_hang_xa") val choXemDonHangXa: Boolean? = null,
    @SerialName("cho_chot_tuyen_to_roi") val choChotTuyenToRoi: Boolean? = null,
    @SerialName("cho_dung_web") val choDungWeb: Boolean? = null,
) {
    val isSuperAdmin: Boolean
        get() = tenDangNhap.trim().lowercase() == "duongnt"

    val isAdminEffective: Boolean
        get() = isSuperAdmin || laAdmin == true

    val canUseBotLine: Boolean
        get() = isSuperAdmin || choDungBot == true || (choDungBot == null && isAdminEffective)

    val canViewProvinceVtb: Boolean
        get() = isSuperAdmin || choXemThiDuaTinh == true || (choXemThiDuaTinh == null && isAdminEffective)

    val canViewOrdersByArea: Boolean
        get() = isSuperAdmin || choXemDonHangXa == true || (choXemDonHangXa == null && isAdminEffective)

    val canApproveFlyerRoutes: Boolean
        get() = isSuperAdmin || choChotTuyenToRoi == true || (choChotTuyenToRoi == null && isAdminEffective)
}

@Serializable
data class ThongTinMeDMX(
    val id: String = "",
    @SerialName("ten_dang_nhap") val tenDangNhap: String? = null,
    val email: String? = null,
    @SerialName("la_admin") val laAdmin: Boolean? = null,
    @SerialName("cho_dung_bot") val choDungBot: Boolean? = null,
    @SerialName("cho_xem_thi_dua_tinh") val choXemThiDuaTinh: Boolean? = null,
    @SerialName("cho_xem_don_hang_xa") val choXemDonHangXa: Boolean? = null,
    @SerialName("cho_chot_tuyen_to_roi") val choChotTuyenToRoi: Boolean? = null,
    @SerialName("cho_dung_web") val choDungWeb: Boolean? = null,
)

@Serializable
data class SieuThiDMX(
    val id: String = "",
    @SerialName("ma_sieu_thi") val maSieuThi: String = "",
    @SerialName("ten_sieu_thi") val tenSieuThi: String = "",
    @SerialName("chu_tai_khoan") val chuTaiKhoan: String? = null,
    @SerialName("la_cua_minh") val laCuaMinh: Boolean? = null,
) {
    val displayLabel: String
        get() {
            val base = listOf(maSieuThi.trim(), tenSieuThi.trim())
                .filter { it.isNotEmpty() }
                .joinToString(" — ")
                .ifEmpty { id }
            val owner = chuTaiKhoan?.trim().orEmpty()
            return if (laCuaMinh == false && owner.isNotEmpty()) {
                "[$owner] $base"
            } else {
                base
            }
        }

    val shortTitle: String
        get() = tenSieuThi.trim().ifEmpty { maSieuThi.trim().ifEmpty { "Siêu thị ĐMX" } }
}

@Serializable
data class PhanHoiDanhSachSieuThi(
    val sieuThi: List<SieuThiDMX> = emptyList(),
    val sieuThiDangChon: String? = null,
)

@Serializable
data class NhanVienQuanLy(
    val maNV: String = "",
    val hoTen: String = "",
    val taiKhoanLine: String = "",
)

@Serializable
data class NhomMonThiDua(
    val id: String = "",
    val ten: String = "",
    val maMau: String = "xanh_duong",
) {
    companion object {
        val DEFAULT_GROUPS = listOf(
            NhomMonThiDua("nhom_ce", "NHÓM CE – ĐIỆN MÁY", "xanh_duong"),
            NhomMonThiDua("nhom_ict", "NHÓM ICT – ĐIỆN THOẠI, PHỤ KIỆN", "vang_cam"),
            NhomMonThiDua("nhom_dv", "NHÓM DỊCH VỤ", "xanh_la"),
        )
    }
}

@Serializable
data class DotEventNhanVien(
    val id: String = "",
    val tenEvent: String = "",
    val ngayBatDau: String = "",
    val ngayKetThuc: String = "",
    val targetDoanhThuNV: Double = 0.0,
    val targetTongEvent: Double = 0.0,
    val targetTheoNhanVien: Map<String, Double> = emptyMap(),
    val ngayTao: JsonElement? = null,
)

@Serializable
data class ThongTinDoanhThu(
    val doanhThuThuc: Double = 0.0,
    val targetThuc: Double = 0.0,
    val duKienThuc: Double = 0.0,
    val phanTramHTThuc: Double = 0.0,
    val doanhThuQuyDoi: Double = 0.0,
    val targetQuyDoi: Double = 0.0,
    val duKienQuyDoi: Double = 0.0,
    val phanTramHTQuyDoi: Double = 0.0,
    val phanTramTraGop: Double = 0.0,
    val doanhThuTraGop: Double = 0.0,
    val luotKhach: Double = 0.0,
    val soBill: Double = 0.0,
    val phanTramPVTC: Double = 0.0,
    val tangGiamCungKy: Double = 0.0,
    val coTangGiam: Boolean = false,
    val tb3Thang: Double = 0.0,
    val soNgayDaQua: Int = 0,
    val tongSoNgay: Int = 0,
    val phanTramTienDoThang: Double = 0.0,
) {
    val hasData: Boolean
        get() = doanhThuThuc > 0 || targetThuc > 0 || doanhThuQuyDoi > 0 || targetQuyDoi > 0 || luotKhach > 0
}

@Serializable
data class DongThiDua(
    val id: String = "",
    val tenNganhHangGoc: String = "",
    val tenNganhHang: String = "",
    val loaiChiTieu: String = "DT",
    val thucHien: Double = 0.0,
    val target: Double = 0.0,
    val targetGoc: Double? = null,
    val phanTramDieuChinhTarget: Double? = null,
    val phanTramHTGoc: Double? = null,
    val phanTramDuBaoGoc: Double? = null,
    val duKienGoc: Double? = null,
) {
    val isQuantity: Boolean
        get() = loaiChiTieu.uppercase().contains("SL")
}

@Serializable
data class DoanhThuNhanVienItem(
    val maNV: String = "",
    val hoTen: String = "",
    val soLuong: Double = 0.0,
    val doanhThuThuc: Double = 0.0,
    val doanhThuQD: Double = 0.0,
    val target: Double = 0.0,
    val dtQDKhoanVay: Double = 0.0,
    val dtTraThangQD: Double = 0.0,
    val dtTraGop: Double = 0.0,
    val phanTramHT: Double = 0.0,
    val phanTramQuyDoi: Double = 0.0,
    val phanTramTraGop: Double = 0.0,
    val phanTramTiTrong: Double? = null,
    val gioCong: Double = 0.0,
    val gioCongTaiST: Double? = null,
    val gioCongHoTro: Double = 0.0,
    val soNgayNghi: Double = 0.0,
    val nangSuat: Double = 0.0,
)

@Serializable
data class DuLieuNgayDMX(
    val khoaNgay: String = "",
    val capNhatLuc: String = "",
    val thongTinDonVi: String = "",
    val doanhThu: ThongTinDoanhThu = ThongTinDoanhThu(),
    val doanhThuRealtime: ThongTinDoanhThu = ThongTinDoanhThu(),
    val danhSachThiDua: List<DongThiDua> = emptyList(),
    val danhSachThiDuaRealtime: List<DongThiDua> = emptyList(),
    val thiDuaNhanVien: Map<String, Map<String, JsonElement>> = emptyMap(),
    val thiDuaNhanVienRealtime: Map<String, Map<String, JsonElement>> = emptyMap(),
    val doanhThuNhanVien: List<DoanhThuNhanVienItem> = emptyList(),
    val doanhThuNhanVienRealtime: List<DoanhThuNhanVienItem> = emptyList(),
    val sucKhoeBoSungNhanVien: Map<String, JsonElement> = emptyMap(),
)

@Serializable
data class CaiDatDMX(
    val kieuHienThi: JsonElement? = null,
    val phuongPhapQuetThiDua: JsonElement? = null,
    val danhSachCumTuLocBo: List<String> = emptyList(),
    val soCotXuatAnh: Int = 3,
    val danhSachNhanVien: List<NhanVienQuanLy> = emptyList(),
    val lenhBotNhanVienDuocDung: List<String> = emptyList(),
    val choPhepBaoSucKhoeTrongNhom: Boolean = false,
    val chiaTargetNganhHang: Map<String, List<String>> = emptyMap(),
    val mucTieuDoanhThuQDThang: Map<String, Double> = emptyMap(),
    val phanTramTargetLuyKe: Double = 100.0,
    val phanTramTargetRealtime: Double = 100.0,
    val monThiDuaTheoDoiLuyKe: List<String> = emptyList(),
    val monThiDuaTheoDoiRealtime: List<String> = emptyList(),
    val nhomMonThiDua: List<NhomMonThiDua> = NhomMonThiDua.DEFAULT_GROUPS,
    val phanNhomMonThiDua: Map<String, String> = emptyMap(),
    val batHienThiTheoNhomThiDua: Boolean = true,
    val monThiDuaDanhDauSao: List<String> = emptyList(),
    val geminiApiKey: String = "",
    val geminiApiKey2: String = "",
    val geminiApiKey3: String = "",
    val geminiModel: String = "auto",
    val quetAnhQuaVPS: Boolean = false,
    val dungGeminiQuetAnh: Boolean = false,
    val hienThiNangSuatNhanVien: Boolean = true,
    val kieuSapXepThiDua: Int = 0,
    val giaoDienHienThi: String = "sang",
    val danhSachEventNhanVien: List<DotEventNhanVien> = emptyList(),
    val idEventNhanVienDangChon: String? = null,
    val danhSachDotThiDua: JsonElement? = null,
    val idDotThiDuaDangChon: String? = null,
) {
    fun effectiveApiKeys(localOverrides: List<String> = emptyList()): List<String> {
        val merged = (localOverrides + listOf(geminiApiKey, geminiApiKey2, geminiApiKey3))
            .map { it.trim() }
            .filter { it.isNotEmpty() }
            .distinct()
        return merged
    }
}

@Serializable
data class DuLieuDamMay(
    val caiDat: CaiDatDMX? = null,
    val cacNgay: Map<String, DuLieuNgayDMX>? = null,
)

@Serializable
data class GoiDayDuLieuDMX(
    @SerialName("sieu_thi_id") val sieuThiId: String,
    @SerialName("cai_dat") val caiDat: CaiDatDMX? = null,
    @SerialName("cac_ngay") val cacNgay: Map<String, DuLieuNgayDMX>? = null,
)

@Serializable
data class BanTinSangDMX(
    val ngay: String = "",
    @SerialName("tieu_de") val tieuDe: String = "",
    @SerialName("noi_dung") val noiDung: String = "",
    @SerialName("tom_tat") val tomTat: String? = null,
    val nguon: String? = null,
    @SerialName("so_tin") val soTin: Int? = null,
    @SerialName("tao_luc") val taoLuc: String? = null,
    @SerialName("ngay_cap_nhat") val ngayCapNhat: String? = null,
)

@Serializable
data class BaoCaoAIVPSDMX(
    val id: String = "",
    val loai: String = "",
    @SerialName("nguoi_dung_id") val nguoiDungId: String? = null,
    @SerialName("sieu_thi_id") val sieuThiId: String? = null,
    @SerialName("ten_sieu_thi") val tenSieuThi: String? = null,
    val ngay: String = "",
    val fingerprint: String? = null,
    val status: String = "",
    @SerialName("tieu_de") val tieuDe: String? = null,
    @SerialName("noi_dung") val noiDung: String? = null,
    @SerialName("tom_tat") val tomTat: String? = null,
    val nguon: String? = null,
    @SerialName("so_tin") val soTin: Int? = null,
    val loi: String? = null,
    @SerialName("da_xem") val daXem: Int? = null,
    @SerialName("ngay_tao") val ngayTao: String? = null,
    @SerialName("ngay_cap_nhat") val ngayCapNhat: String? = null,
)

@Serializable
data class PhanHoiBanTinSang(
    val ok: Boolean? = null,
    val briefing: BanTinSangDMX? = null,
    @SerialName("active_job") val activeJob: BaoCaoAIVPSDMX? = null,
    @SerialName("la_hom_nay") val laHomNay: Boolean? = null,
)

@Serializable
data class PhanHoiBaoCaoAIMoiNhat(
    val ok: Boolean? = null,
    @SerialName("latest_done") val latestDone: BaoCaoAIVPSDMX? = null,
    @SerialName("active_job") val activeJob: BaoCaoAIVPSDMX? = null,
)

@Serializable
data class PhanHoiGuiBaoCaoAI(
    val ok: Boolean? = null,
    val queued: Boolean? = null,
    val cached: Boolean? = null,
    val job: BaoCaoAIVPSDMX? = null,
)

// ==================== VPS IMAGE SCAN MODELS ====================

@Serializable
data class PhanHoiTaoScanJob(
    val ok: Boolean? = null,
    val id: String? = null,
    val loi: String? = null,
)

@Serializable
data class KetQuaPhienQuetVPS(
    val id: String = "",
    @SerialName("sieu_thi_id") val sieuThiId: String = "",
    val ngay: String = "",
    @SerialName("che_do") val cheDo: String = "",
    @SerialName("so_anh") val soAnh: Int = 0,
    val status: String = "",
    @SerialName("tom_tat") val tomTat: String = "",
    @SerialName("ket_qua_json") val ketQuaJson: String = "",
    val loi: String = "",
    @SerialName("ngay_tao") val ngayTao: String = "",
    @SerialName("ngay_cap_nhat") val ngayCapNhat: String = "",
)

@Serializable
data class PhanHoiScanJobChuaXem(
    val job: KetQuaPhienQuetVPS? = null,
    @SerialName("pending_count") val pendingCount: Int? = null,
)

// ==================== LINE BOT & SCHEDULE MODELS ====================

@Serializable
data class NhomLineDMX(
    @SerialName("line_group_id") val lineGroupId: String = "",
    @SerialName("ten_nhom") val tenNhom: String = "",
    @SerialName("dang_hoat_dong") val dangHoatDong: Boolean = true,
    @SerialName("bat_nhac_phan_hoi") val batNhacPhanHoi: Boolean? = null,
    @SerialName("so_phut_cho") val soPhutCho: Int? = null,
)

@Serializable
data class LichGuiBaoCaoDMX(
    val id: String = "",
    @SerialName("line_group_id") val lineGroupId: String = "",
    val gio: String = "08:00",
    @SerialName("cac_thu") val cacThu: List<Int> = listOf(1, 2, 3, 4, 5, 6, 7),
    @SerialName("cac_noi_dung") val cacNoiDung: List<String> = emptyList(),
    @SerialName("kieu_gui") val kieuGui: String? = "anh",
    @SerialName("dang_hoat_dong") val dangHoatDong: Boolean = true,
    @SerialName("sieu_thi_id") val sieuThiId: String? = null,
) {
    val isTextMode: Boolean get() = kieuGui == "text"
}

@Serializable
data class PhanHoiDanhSachNhom(
    val nhom: List<NhomLineDMX> = emptyList(),
    val lich: List<LichGuiBaoCaoDMX> = emptyList(),
    @SerialName("cho_dung_bot") val choDungBot: Boolean? = null,
)

@Serializable
data class PhanHoiMaGanNhom(
    val ok: Boolean? = null,
    val ma: String = "",
    val soPhut: Int = 15,
)

@Serializable
data class PhanHoiLienKetLine(
    val ok: Boolean? = null,
    val tenDangNhap: String? = null,
    val thongBao: String? = null,
)

@Serializable
data class PhanHoiLuuLich(
    val ok: Boolean? = null,
    val lich: LichGuiBaoCaoDMX? = null,
)

// ==================== PROVINCE VTB EXCEL MODELS ====================

@Serializable
data class DongVTBTinh(
    val tinh: String = "",
    val slShop: Int = 0,
    val targetThuc: Double = 0.0,
    val dtThuc: Double = 0.0,
    val dkHTThuc: Double = 0.0,
    val targetQD: Double = 0.0,
    val dtQD: Double = 0.0,
    val dkHTQD: Double = 0.0,
)

@Serializable
data class DongVTBKenh(
    val tinh: String = "",
    val kenh: String = "",
    val targetThuc: Double = 0.0,
    val dtThuc: Double = 0.0,
    val dkHTThuc: Double = 0.0,
    val targetQD: Double = 0.0,
    val dtQD: Double = 0.0,
    val dkHTQD: Double = 0.0,
)

@Serializable
data class DongSieuThiTinh(
    val tinh: String = "",
    val boss: String = "",
    val kenhXepHang: String = "",
    val kenh: String = "",
    val maChiNhanh: String = "",
    val tenST: String = "",
    val dkHTChinh: Double = 0.0,
    val dkHTPhu: Double? = null,
    val slSTTrongKenh: Int = 0,
    val xepHangSo: Int = 0,
    val xepHangText: String = "",
    val loaiXepHang: String = "giua", // "top", "bot", "giua"
)

@Serializable
data class DongThiDuaTinhRow(
    val tinh: String = "",
    val nhDat: String = "",
    val giaTriTheoMon: Map<String, Double> = emptyMap(),
)

@Serializable
data class NhomThiDuaTinh(
    val tenNhom: String = "",
    val danhSachMon: List<String> = emptyList(),
    val cacDong: List<DongThiDuaTinhRow> = emptyList(),
)

@Serializable
data class DuLieuFileThiDuaTinh(
    val cheDo: String = "luy_ke", // "luy_ke" | "realtime"
    val tenFile: String = "",
    val thoiGianBaoCao: String = "",
    val vtbTinh: List<DongVTBTinh> = emptyList(),
    val vtbKenh: List<DongVTBKenh> = emptyList(),
    val sieuThi: List<DongSieuThiTinh> = emptyList(),
    val nhomThiDua: List<NhomThiDuaTinh> = emptyList(),
    val coCotDK111: Boolean = false,
    val coCotQD: Boolean = true,
)

@Serializable
data class LoiMayChu(
    val loi: String? = null,
    val error: String? = null,
)

// ==================== PHASE 3: INVENTORY & ORDERS BY AREA ====================

@Serializable
data class DongTonKhoChuan(
    val tenSieuThi: String = "",
    val hangSX: String = "",
    val maSP: String = "",
    val tenSP: String = "",
    val nganhHang: String = "",
    val nhomHang: String = "",
    val trangThai: String = "",
    val soLuong: String = "",
)

@Serializable
data class DuLieuTonKhoCache(
    val nguon: String = "excel", // "excel" | "sheet"
    val tenNguon: String = "",
    val cacDong: List<DongTonKhoChuan> = emptyList(),
)

@Serializable
data class DongDonHangChiTiet(
    val maVanDon: String = "",
    val maDonHang: String = "",
    val ngayGiao: String = "",
    val xaPhuong: String = "",
    val tinhTP: String = "",
    val loaiYCVC: String = "",
    val nganhHang: String = "",
    val nhomHang: String = "",
    val tenSanPham: String = "",
    val soLuong: Int = 1,
    val donGia: Double? = null,
    val thanhTien: Double? = null,
    val daHuy: Boolean = false,
)

@Serializable
data class ThongKeSanPhamTheoXa(
    val tenSanPham: String = "",
    val nganhHang: String = "",
    val nhomHang: String = "",
    val soDon: Int = 0,
    val tongSoLuong: Int = 0,
    val donGiaTB: Double? = null,
    val donGiaMin: Double? = null,
    val donGiaMax: Double? = null,
    val tongDoanhThu: Double? = null,
    val xaNhieuNhat: String = "",
)

@Serializable
data class ThongKeXaPhuong(
    val xaPhuong: String = "",
    val soDon: Int = 0,
    val tongSoLuong: Int = 0,
    val tongDoanhThu: Double? = null,
    val donGiaTB: Double? = null,
    val donGiaMin: Double? = null,
    val donGiaMax: Double? = null,
    val topNganhHang: List<Pair<String, Int>> = emptyList(),
    val cacSanPham: List<ThongKeSanPhamTheoXa> = emptyList(),
)

@Serializable
data class DuLieuDonHangDiaChi(
    val tenFile: String = "",
    val tieuDeBaoCao: String = "",
    val coCotDonGia: Boolean = false,
    val cacDonHang: List<DongDonHangChiTiet> = emptyList(),
    val danhSachNganhHang: List<String> = emptyList(),
)

// ==================== PHASE 4: ADMIN USERS & PASSWORD ====================

@Serializable
data class ThongTinTaiKhoanDMX(
    val id: String = "",
    val tenDangNhap: String = "",
    val email: String = "",
    val laAdmin: Boolean = false,
    val choDungBot: Boolean? = null,
    val choXemThiDuaTinh: Boolean? = null,
    val choXemDonHangXa: Boolean? = null,
    val choChotTuyenToRoi: Boolean? = null,
    val choDungWeb: Boolean? = null,
    val ngayTao: String = "",
    val dangNhapCuoi: String = "",
    val duLieuGanNhat: String? = null,
    val soNgayDuLieu: Int? = null,
) {
    val laAdminGoc: Boolean
        get() = tenDangNhap.trim().lowercase() == "duongnt"
    val duocDungBotLine: Boolean
        get() = laAdminGoc || (choDungBot ?: laAdmin)
    val duocXemThiDuaTinh: Boolean
        get() = laAdminGoc || (choXemThiDuaTinh ?: laAdmin)
    val duocXemDonHangXa: Boolean
        get() = laAdminGoc || (choXemDonHangXa ?: laAdmin)
    val duocDungWeb: Boolean
        get() = laAdminGoc || (choDungWeb == true)
}

@Serializable
data class PhanHoiDanhSachTaiKhoan(
    val users: List<ThongTinTaiKhoanDMX> = emptyList(),
)

@Serializable
data class PhanHoiTaoTaiKhoan(
    val user: ThongTinTaiKhoanDMX? = null,
)

@Serializable
data class PhanHoiDoiMatKhauDMX(
    val ok: Boolean? = null,
    @SerialName("access_token") val accessToken: String? = null,
    @SerialName("refresh_token") val refreshToken: String? = null,
    @SerialName("expires_at") val expiresAt: Long? = null,
    @SerialName("user_id") val userId: String? = null,
    @SerialName("ten_dang_nhap") val tenDangNhap: String? = null,
    @SerialName("la_admin") val laAdmin: Boolean? = null,
    @SerialName("cho_dung_bot") val choDungBot: Boolean? = null,
    @SerialName("cho_xem_thi_dua_tinh") val choXemThiDuaTinh: Boolean? = null,
    @SerialName("cho_xem_don_hang_xa") val choXemDonHangXa: Boolean? = null,
    @SerialName("cho_chot_tuyen_to_roi") val choChotTuyenToRoi: Boolean? = null,
    @SerialName("cho_dung_web") val choDungWeb: Boolean? = null,
)

// ==================== PHASE 5: TRUYỀN THÔNG (FB POST + AI MESSENGER) ====================

@Serializable
data class HoiThoaiMessengerTomTat(
    @SerialName("sender_psid") val senderPsid: String = "",
    @SerialName("ten_khach") val tenKhach: String = "",
    @SerialName("tin_cuoi") val tinCuoi: String = "",
    @SerialName("tam_dung_den") val tamDungDen: Double = 0.0,
    @SerialName("dang_tam_dung") val dangTamDung: Boolean = false,
    @SerialName("da_bao_sdt") val daBaoSdt: Boolean = false,
    @SerialName("ngay_cap_nhat") val ngayCapNhat: String = "",
)

@Serializable
data class CauHinhAIMessengerPage(
    @SerialName("page_id") val pageId: String = "",
    @SerialName("ten_fanpage") val tenFanpage: String = "",
    @SerialName("co_token") val coToken: Boolean = false,
    @SerialName("token_cuoi") val tokenCuoi: String = "",
    @SerialName("co_app_secret") val coAppSecret: Boolean = false,
    @SerialName("verify_token") val verifyToken: String = "",
    @SerialName("bat_ai") val batAi: Boolean = false,
    @SerialName("ten_sieu_thi") val tenSieuThi: String = "",
    @SerialName("dia_chi") val diaChi: String = "",
    @SerialName("gio_mo_cua") val gioMoCua: String = "08:00 - 22:00 hàng ngày",
    val hotline: String = "",
    @SerialName("kien_thuc") val kienThuc: String = "",
    @SerialName("giong_dieu") val giongDieu: String = "thân thiện, lịch sự, xưng em gọi anh/chị",
    @SerialName("phut_tam_dung_khi_nv_tra_loi") val phutTamDungKhiNvTraLoi: Int = 60,
    @SerialName("bao_tin_line_khi_co_sdt") val baoTinLineKhiCoSdt: Boolean = true,
    @SerialName("tong_tin_da_tra_loi") val tongTinDaTraLoi: Int = 0,
    @SerialName("lan_tra_loi_cuoi") val lanTraLoiCuoi: String = "",
    @SerialName("ngay_cap_nhat") val ngayCapNhat: String = "",
    @SerialName("hoi_thoai_gan_day") val hoiThoaiGanDay: List<HoiThoaiMessengerTomTat> = emptyList(),
)

@Serializable
data class PhanHoiDanhSachAIMessenger(
    val pages: List<CauHinhAIMessengerPage> = emptyList(),
    @SerialName("webhook_url") val webhookUrl: String = "",
    @SerialName("privacy_url") val privacyUrl: String = "",
    @SerialName("terms_url") val termsUrl: String = "",
    @SerialName("global_app_secret_set") val globalAppSecretSet: Boolean = false,
)

@Serializable
data class PhanHoiThuAIMessenger(
    val ok: Boolean = false,
    @SerialName("tra_loi") val traLoi: String = "",
    @SerialName("can_bao_sdt") val canBaoSdt: Boolean? = null,
)

@Serializable
data class PhanHoiDangBaiMessengerFB(
    val ok: Boolean? = null,
    @SerialName("post_id") val postId: String = "",
    @SerialName("post_url") val postUrl: String = "",
    @SerialName("la_ban_nhap") val laBanNhap: Boolean = false,
    @SerialName("la_hen_gio") val laHenGio: Boolean = false,
)

data class MarketingPostResult(
    val haiHuoc: String = "",
    val chuyenNghiep: String = "",
    val chotSale: String = "",
    val promptFlow: String = "",
)

// ==================== PHASE 5: BẢN ĐỒ KHU VỰC (DMX275 OPS SYNC) ====================

@Serializable
data class BanGhiCheckInDMX(
    val stt: String = "",
    val thoiGian: String = "",
    val ngay: String = "",
    val nhom: String = "",
    val hoTen: String = "",
    val boPhan: String = "",
    val tuyen: String = "",
    val diaDiem: String = "",
    val toaDo: String = "",
    val lat: Double? = null,
    val lng: Double? = null,
    val linkMaps: String = "",
    val linkAnh: String = "",
    val ghiChu: String = "",
) {
    val stableId: String get() = "${stt}_${thoiGian}_$hoTen"
}

@Serializable
data class NgayLichPG(val ca: String = "", val gio: String = "")

@Serializable
data class DongLichPG(
    val ten: String = "",
    val nganh: String = "",
    val days: List<NgayLichPG> = emptyList(),
)

@Serializable
data class TuanLichPG(
    val kind: String = "",
    val badge: String = "",
    val weekKey: String = "",
    val label: String = "",
    val khoangNgay: String = "",
    val rows: List<DongLichPG> = emptyList(),
)

@Serializable
data class DuLieuPGDMX(
    val updatedAt: Double? = null,
    val weeks: List<TuanLichPG> = emptyList(),
)

@Serializable
data class NgayLichNV(
    @SerialName("ca_label") val caLabel: String = "",
    val gio: String = "",
    val kind: String = "",
)

@Serializable
data class DongLichNV(
    @SerialName("bo_phan") val boPhan: String = "",
    @SerialName("user_code") val userCode: String = "",
    @SerialName("ho_ten") val hoTen: String = "",
    val days: List<NgayLichNV> = emptyList(),
)

@Serializable
data class TuanLichNV(
    @SerialName("week_key") val weekKey: String = "",
    @SerialName("week_label") val weekLabel: String = "",
    val rows: List<DongLichNV> = emptyList(),
)

@Serializable
data class DuLieuNVDMX(
    val updatedAt: Double? = null,
    val weeks: List<TuanLichNV> = emptyList(),
)

@Serializable
data class PhanHoiDongBoVanHanhDMX275(
    val ok: Boolean? = null,
    val syncedAt: Double? = null,
    val pg: DuLieuPGDMX? = null,
    val staff: DuLieuNVDMX? = null,
    val checkins: List<BanGhiCheckInDMX> = emptyList(),
    val choDungWeb: Boolean? = null,
    val webTenant: String? = null,
    val webUrl: String? = null,
    val webSsoUrl: String? = null,
    val choChotTuyenToRoi: Boolean? = null,
    val nguoiChotTuyen: String? = null,
    val soBanNhapChoDuyet: Int? = null,
)

@Serializable
data class BanNhapTuyenToRoiDMX(
    val id: String = "",
    val tieuDe: String = "",
    val ghiChu: String = "",
    val nguoiGuiTen: String = "",
    val ngayTao: String = "",
    val soTuyen: Int? = null,
    val soBuoi: Int? = null,
)

@Serializable
data class PhanHoiDanhSachBanNhapToRoi(
    val drafts: List<BanNhapTuyenToRoiDMX> = emptyList(),
)

@Serializable
data class PhanHoiGuiPushBroadcast(
    val ok: Boolean? = null,
    @SerialName("sent_devices") val sentDevices: Int? = null,
    @SerialName("total_devices") val totalDevices: Int? = null,
    @SerialName("sent_users") val sentUsers: Int? = null,
)

// ==================== AREA MAP CENTER & COMPETITOR SCAN MODELS (1:1 iOS) ====================

@Serializable
enum class LoaiDiaDiemQuet(
    val ma: String,
    val tieuDe: String,
    val tieuDeNgan: String,
    val mauHex: String,
    val mauNenHex: String,
) {
    @SerialName("doi_thu") DOI_THU("doi_thu", "Đối thủ", "Đối thủ", "#DC2626", "#FEF2F2"),
    @SerialName("he_thong_mwg") HE_THONG_MWG("he_thong_mwg", "ĐMX/TGDĐ", "ĐMX/TGDĐ", "#0D9488", "#F0FDFA"),
    @SerialName("truong_hoc") TRUONG_HOC("truong_hoc", "Trường học", "Trường", "#2563EB", "#EFF6FF"),
    @SerialName("cho") CHO("cho", "Chợ", "Chợ", "#D97706", "#FFFBEB"),
    @SerialName("khac") KHAC("khac", "Khác", "Khác", "#7C3AED", "#F5F3FF"),
}

@Serializable
data class DiaDiemSieuThiLuu(
    val id: String = "",
    val ten: String = "",
    val viDo: Double = 15.1214,
    val kinhDo: Double = 108.8044,
    val dangChon: Boolean = true,
)

@Serializable
data class DiaDiemQuet(
    val id: String = "",
    val ten: String = "",
    val diaChi: String = "",
    val loai: LoaiDiaDiemQuet = LoaiDiaDiemQuet.KHAC,
    val viDo: Double = 0.0,
    val kinhDo: Double = 0.0,
    val khoangCachMet: Double = 0.0,
    val nguon: String = "OpenStreetMap",
    val soThuTuTuyen: Int? = null,
)

@Serializable
data class DoiThuBiLoaiTru(
    val id: String = "",
    val ten: String = "",
    val diaChi: String = "",
    val viDo: Double = 0.0,
    val kinhDo: Double = 0.0,
    val khoangCachMet: Double = 0.0,
    val nguon: String = "",
    val ngayLoaiTru: String = "",
)

@Serializable
data class KetQuaTimDiaChi(
    val ten: String = "",
    val diaChi: String = "",
    val viDo: Double = 0.0,
    val kinhDo: Double = 0.0,
)

@Serializable
data class AreaMapCacheData(
    val centerLat: Double = 15.1214,
    val centerLng: Double = 108.8044,
    val centerName: String = "Quảng Ngãi (Tâm mặc định)",
    val radiusMeters: Double = 2000.0,
    val scannedPois: List<DiaDiemQuet> = emptyList(),
    val lastScanTime: String = "",
    val sources: List<String> = emptyList(),
)

fun JsonElement?.extractDoubleValue(): Double {
    if (this == null) return 0.0
    if (this is JsonPrimitive) {
        return this.doubleOrNull ?: this.content.replace(",", ".").toDoubleOrNull() ?: 0.0
    }
    if (this is JsonObject) {
        val candidate = this["thucHien"] ?: this["value"] ?: this["val"]
        return candidate.extractDoubleValue()
    }
    if (this is JsonArray && this.isNotEmpty()) {
        return this.first().extractDoubleValue()
    }
    return 0.0
}
