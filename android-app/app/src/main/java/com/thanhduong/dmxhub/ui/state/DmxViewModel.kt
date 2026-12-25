package com.thanhduong.dmxhub.ui.state

import android.app.Application
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.thanhduong.dmxhub.data.local.DmxLocalStore
import com.thanhduong.dmxhub.data.model.AreaMapCacheData
import com.thanhduong.dmxhub.data.model.BanNhapTuyenToRoiDMX
import com.thanhduong.dmxhub.data.model.BanTinSangDMX
import com.thanhduong.dmxhub.data.model.BaoCaoAIVPSDMX
import com.thanhduong.dmxhub.data.model.CaiDatDMX
import com.thanhduong.dmxhub.data.model.CauHinhAIMessengerPage
import com.thanhduong.dmxhub.data.model.DiaDiemQuet
import com.thanhduong.dmxhub.data.model.DiaDiemSieuThiLuu
import com.thanhduong.dmxhub.data.model.DoiThuBiLoaiTru
import com.thanhduong.dmxhub.data.model.DongTonKhoChuan
import com.thanhduong.dmxhub.data.model.DotEventNhanVien
import com.thanhduong.dmxhub.data.model.DuLieuDamMay
import com.thanhduong.dmxhub.data.model.DuLieuDonHangDiaChi
import com.thanhduong.dmxhub.data.model.DuLieuFileThiDuaTinh
import com.thanhduong.dmxhub.data.model.DuLieuNgayDMX
import com.thanhduong.dmxhub.data.model.DuLieuTonKhoCache
import com.thanhduong.dmxhub.data.model.KetQuaTimDiaChi
import com.thanhduong.dmxhub.data.model.LichGuiBaoCaoDMX
import com.thanhduong.dmxhub.data.model.LoaiDiaDiemQuet
import com.thanhduong.dmxhub.data.model.MarketingPostResult
import com.thanhduong.dmxhub.data.model.NhanVienQuanLy
import com.thanhduong.dmxhub.data.model.NhomLineDMX
import com.thanhduong.dmxhub.data.model.NhomMonThiDua
import com.thanhduong.dmxhub.data.model.PhanHoiDongBoVanHanhDMX275
import com.thanhduong.dmxhub.data.model.PhienDangNhapDMX
import com.thanhduong.dmxhub.data.model.SieuThiDMX
import com.thanhduong.dmxhub.data.model.ThongKeXaPhuong
import com.thanhduong.dmxhub.data.model.ThongTinTaiKhoanDMX
import com.thanhduong.dmxhub.data.remote.DmxApiClient
import com.thanhduong.dmxhub.data.remote.DmxApiException
import com.thanhduong.dmxhub.domain.AreaScanService
import com.thanhduong.dmxhub.domain.CompFilterMode
import com.thanhduong.dmxhub.domain.CompSortMode
import com.thanhduong.dmxhub.domain.CompetitionBoardResult
import com.thanhduong.dmxhub.domain.CompetitionRowUi
import com.thanhduong.dmxhub.domain.DmxCalculator
import com.thanhduong.dmxhub.domain.EmployeeRankRow
import com.thanhduong.dmxhub.domain.EmployeeRankingResult
import com.thanhduong.dmxhub.domain.EventReportResult
import com.thanhduong.dmxhub.domain.InventoryParser
import com.thanhduong.dmxhub.domain.OrdersByAreaParser
import com.thanhduong.dmxhub.domain.ProvinceVtbParser
import com.thanhduong.dmxhub.domain.RevenueOverview
import com.thanhduong.dmxhub.domain.StaffSortMode
import com.thanhduong.dmxhub.domain.SubjectStaffBreakdown
import com.thanhduong.dmxhub.export.DmxImageExporter
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharedFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asSharedFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import java.io.ByteArrayOutputStream
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.UUID

/** Mirrors iOS MucMenuChinh in Left Sidebar Drawer */
enum class IosMenuDestination(val title: String, val phaseReady: Boolean = true) {
    TONG_QUAN("Tổng quan", true),
    DO_SO_XEM_SO("Đổ số - Xem số", true),
    NHAN_VIEN("Nhân viên", true),
    TON_KHO("Lọc dữ liệu tồn kho", true),
    THI_DUA_TINH("Thi đua Tỉnh (VTB)", true),
    DON_HANG_XA("Đơn hàng theo Xã", true),
    GUI_BAO_CAO("Gởi báo cáo", true),
    TRUYEN_THONG("Truyền thông", true),
    BAN_DO_KHU_VUC("Bản đồ khu vực", true),
    CAI_DAT("Cài đặt", true),
    QUAN_TRI("Quản trị", true),
}

/**
 * Enforces exact account permissions across the Android Drawer Menu & navigation:
 * - THI_DUA_TINH -> canViewProvinceVtb
 * - DON_HANG_XA  -> canViewOrdersByArea
 * - GUI_BAO_CAO  -> canUseBotLine
 * - QUAN_TRI     -> isAdminEffective
 */
fun canAccessMenu(session: PhienDangNhapDMX?, dest: IosMenuDestination): Boolean {
    if (session == null) return false
    return when (dest) {
        IosMenuDestination.THI_DUA_TINH -> session.canViewProvinceVtb
        IosMenuDestination.DON_HANG_XA -> session.canViewOrdersByArea
        IosMenuDestination.GUI_BAO_CAO -> session.canUseBotLine
        IosMenuDestination.QUAN_TRI -> session.isAdminEffective
        else -> true
    }
}

/** Mirrors iOS TabTongQuan (🔥 Tiến độ | 📋 Báo cáo | 🤖 Trợ lý AI) */
enum class OverviewSubTab(val label: String) {
    TIEN_DO("🔥 Tiến độ"),
    BAO_CAO("📋 Báo cáo"),
    TRO_LY_AI("🤖 Trợ lý AI"),
}

/** Mirrors iOS CaBaoCaoTongQuan */
enum class ShiftSlot(val label: String) {
    DAU_CA("Đầu ca"),
    GIUA_CA("Giữa ca"),
    CUOI_CA("Cuối ca"),
}

/** Mirrors iOS TabXemSo (📊 Lũy kế | ⚡ Realtime | 🎯 Theo dõi | 📈 Biểu đồ) */
enum class ViewNumbersSubTab(val label: String) {
    LUY_KE("📊 Lũy kế"),
    REALTIME("⚡ Realtime"),
    THEO_DOI("🎯 Theo dõi"),
    BIEU_DO("📈 Biểu đồ"),
}

data class DailyRealtimePoint(
    val dayNumber: Int,
    val ymd: String,
    val dtQD: Double,
    val target: Double,
    val hasData: Boolean,
    val isSelected: Boolean,
)

data class DmxUiState(
    val session: PhienDangNhapDMX? = null,
    val isLoggingIn: Boolean = false,
    val loginError: String? = null,
    val darkNeon: Boolean = false,

    val activeMenu: IosMenuDestination = IosMenuDestination.TONG_QUAN,
    val overviewTab: OverviewSubTab = OverviewSubTab.TIEN_DO,
    val shiftSlot: ShiftSlot = ShiftSlot.DAU_CA,
    val viewNumbersTab: ViewNumbersSubTab = ViewNumbersSubTab.LUY_KE,
    val aiSubTab: Int = 0, // 0 = Thư ký Điều hành, 1 = Bản tin Sáng 7h30

    val stores: List<SieuThiDMX> = emptyList(),
    val selectedStoreId: String = "",
    val snapshot: DuLieuDamMay? = null,
    val availableDates: List<String> = emptyList(),
    val selectedDate: String = "",
    val isRealtime: Boolean = false,

    val isSyncing: Boolean = false,
    val lastSyncLabel: String = "",
    val syncError: String? = null,

    val compFilter: CompFilterMode = CompFilterMode.ALL,
    val compSort: CompSortMode = CompSortMode.PCT_DESC,
    val showGrouped: Boolean = true,

    val staffModeTab: Int = 0, // 0 = Lũy kế, 1 = Realtime, 2 = Event, 3 = Sức khỏe
    val staffSort: StaffSortMode = StaffSortMode.DT_DESC,
    val selectedEventId: String = "",

    // AI Reports
    val aiReport: BaoCaoAIVPSDMX? = null,
    val aiActiveJob: BaoCaoAIVPSDMX? = null,
    val isLoadingAi: Boolean = false,
    val morningBriefing: BanTinSangDMX? = null,
    val isLoadingBriefing: Boolean = false,

    // Phase 2: VPS Original Image Scan
    val localGeminiKeys: List<String> = emptyList(),
    val isUploadingScan: Boolean = false,
    val vpsUploadProgress: Float = 0f,
    val vpsScanStatusText: String = "",

    // Phase 2: Province VTB Excel
    val vtbMode: String = "luy_ke",
    val vtbSelectedProvince: String = "Quảng Ngãi",
    val vtbDataLk: DuLieuFileThiDuaTinh? = null,
    val vtbDataRt: DuLieuFileThiDuaTinh? = null,
    val vtbSheetUrlLk: String = "",
    val vtbSheetUrlRt: String = "",
    val isLoadingVtb: Boolean = false,

    // Phase 2: LINE Bot & Auto Schedules
    val lineGroups: List<NhomLineDMX> = emptyList(),
    val lineSchedules: List<LichGuiBaoCaoDMX> = emptyList(),
    val lineAllowedByServer: Boolean? = null,
    val lineGroupCode: String = "",
    val isLoadingLine: Boolean = false,

    // Phase 3: Inventory & Orders by Area
    val inventorySource: String = "excel",
    val inventoryExcelCache: DuLieuTonKhoCache? = null,
    val inventorySheetCache: DuLieuTonKhoCache? = null,
    val inventorySheetUrl: String = "",
    val inventoryStoreFilter: String = "",
    val isLoadingInventory: Boolean = false,

    val ordersData: DuLieuDonHangDiaChi? = null,
    val ordersSheetUrl: String = "",
    val isLoadingOrders: Boolean = false,

    // Phase 4: Admin Users Management
    val adminUsers: List<ThongTinTaiKhoanDMX> = emptyList(),
    val isLoadingAdminUsers: Boolean = false,

    // Phase 5: Truyền thông (Marketing + FB Post + AI Messenger)
    val marketingResult: MarketingPostResult? = null,
    val isGeneratingMarketing: Boolean = false,
    val messengerPages: List<CauHinhAIMessengerPage> = emptyList(),
    val messengerWebhookUrl: String = "",
    val messengerTestReply: String = "",
    val isLoadingMessenger: Boolean = false,
    val isPublishingFb: Boolean = false,
    val fbPublishStatus: String = "",

    // Phase 5: Bản đồ khu vực (DMX275 Ops Sync + Store Center & Competitor Scan)
    val opsSyncData: PhanHoiDongBoVanHanhDMX275? = null,
    val flyerDrafts: List<BanNhapTuyenToRoiDMX> = emptyList(),
    val isLoadingOps: Boolean = false,
    val areaSavedStores: List<DiaDiemSieuThiLuu> = emptyList(),
    val areaCenterLat: Double = 15.1214,
    val areaCenterLng: Double = 108.8044,
    val areaCenterName: String = "Quảng Ngãi (Tâm mặc định)",
    val areaRadiusMeters: Double = 2000.0,
    val areaScannedPois: List<DiaDiemQuet> = emptyList(),
    val areaExcludedKeywords: List<String> = listOf("điện cơ"),
    val areaExcludedItems: List<DoiThuBiLoaiTru> = emptyList(),
    val areaAddressResults: List<KetQuaTimDiaChi> = emptyList(),
    val isSearchingAreaAddress: Boolean = false,
    val isScanningArea: Boolean = false,
    val areaScanStatus: String = "",
    val areaLastScanTime: String = "",
    val areaSources: List<String> = emptyList(),
    val areaGooglePlacesKey: String = "",
) {
    val activeStore: SieuThiDMX?
        get() = stores.firstOrNull { it.id == selectedStoreId } ?: stores.firstOrNull()

    val activeDay: DuLieuNgayDMX?
        get() = snapshot?.cacNgay?.get(selectedDate)

    val settings: CaiDatDMX
        get() = snapshot?.caiDat ?: CaiDatDMX()

    val effectiveGeminiKeys: List<String>
        get() = settings.effectiveApiKeys(localGeminiKeys)

    val effectiveRealtime: Boolean
        get() = when (activeMenu) {
            IosMenuDestination.DO_SO_XEM_SO -> viewNumbersTab == ViewNumbersSubTab.REALTIME
            IosMenuDestination.NHAN_VIEN -> staffModeTab == 1
            else -> isRealtime
        }

    val revenueOverview: RevenueOverview
        get() = DmxCalculator.computeRevenueOverview(activeDay, settings, selectedDate, effectiveRealtime)

    val competitionBoard: CompetitionBoardResult
        get() = DmxCalculator.computeCompetitionBoard(
            day = activeDay,
            settings = settings,
            dateYmd = selectedDate,
            realtime = effectiveRealtime,
            sortMode = compSort,
            onlyTracked = false,
        )

    val employeeRanking: EmployeeRankingResult
        get() = DmxCalculator.computeEmployeeRanking(
            day = activeDay,
            settings = settings,
            realtime = effectiveRealtime,
            sortBy = staffSort,
        )

    val sortedEvents: List<DotEventNhanVien>
        get() = settings.danhSachEventNhanVien.sortedByDescending { it.ngayBatDau }

    val activeEventReport: EventReportResult?
        get() {
            val list = sortedEvents
            if (list.isEmpty()) return null
            val target = list.firstOrNull { it.id == selectedEventId }
                ?: list.firstOrNull { it.id == settings.idEventNhanVienDangChon }
                ?: list.first()
            return DmxCalculator.computeEventRanking(
                event = target,
                allDays = snapshot?.cacNgay.orEmpty(),
                settings = settings,
                referenceYmd = selectedDate,
            )
        }

    val activeVtbData: DuLieuFileThiDuaTinh?
        get() = if (vtbMode == "realtime") vtbDataRt else vtbDataLk

    val monthlyRealtimePoints: List<DailyRealtimePoint>
        get() {
            val prefix = if (selectedDate.length >= 7) selectedDate.substring(0, 7) else return emptyList()
            val parts = prefix.split("-")
            if (parts.size != 2) return emptyList()
            val y = parts[0].toIntOrNull() ?: return emptyList()
            val m = parts[1].toIntOrNull() ?: return emptyList()
            val cal = java.util.Calendar.getInstance().apply {
                set(java.util.Calendar.YEAR, y)
                set(java.util.Calendar.MONTH, m - 1)
                set(java.util.Calendar.DAY_OF_MONTH, 1)
            }
            val daysInMonth = cal.getActualMaximum(java.util.Calendar.DAY_OF_MONTH)
            val lkOv = DmxCalculator.computeRevenueOverview(activeDay, settings, selectedDate, realtime = false)
            val avgTarget = if (lkOv.targetQD > 0) lkOv.targetQD / daysInMonth else 0.0
            val map = snapshot?.cacNgay.orEmpty()
            return (1..daysInMonth).map { d ->
                val ymd = "%04d-%02d-%02d".format(y, m, d)
                val day = map[ymd]
                val rt = day?.doanhThuRealtime
                val dt = rt?.doanhThuQuyDoi ?: 0.0
                val tg = if ((rt?.targetQuyDoi ?: 0.0) > 0) rt!!.targetQuyDoi else avgTarget
                val has = dt > 0.0001 || (day?.danhSachThiDuaRealtime?.isNotEmpty() == true)
                DailyRealtimePoint(d, ymd, dt, tg, has, ymd == selectedDate)
            }
        }

    fun buildShiftTextReport(): String {
        val storeTitle = activeStore?.shortTitle ?: "Siêu thị ĐMX"
        val ov = revenueOverview
        val board = competitionBoard
        val rk = employeeRanking
        val modeTxt = if (effectiveRealtime) "REALTIME" else "LŨY KẾ"
        val sb = StringBuilder()
        sb.appendLine("📢 BÁO CÁO ${shiftSlot.label.uppercase()} ($modeTxt) — $storeTitle")
        sb.appendLine("📅 Ngày: $selectedDate")
        sb.appendLine("━━━━━━━━━━━━━━━━━━━━")
        sb.appendLine("🎯 DT Quy đổi: ${DmxCalculator.fmtNum(ov.dtQD)} / ${DmxCalculator.fmtNum(ov.targetQD)} tr (${DmxCalculator.fmtPct(if (effectiveRealtime) ov.ptHTQD else ov.ptDuKienQD, 1)})")
        if (!effectiveRealtime) {
            sb.appendLine("📈 DT Dự kiến tháng: ${DmxCalculator.fmtNum(ov.duKienQD)} tr")
        }
        sb.appendLine("🏆 Thi đua: Đạt ${board.soMonDat}/${board.tongMonCoTarget} môn (TB ${DmxCalculator.fmtPct(board.tbPhanTram, 1)})")
        sb.appendLine("👥 Lượt khách: ${DmxCalculator.fmtNum(ov.luotKhach, 0)} | Bill: ${DmxCalculator.fmtNum(ov.soBill, 0)} | Trả góp: ${DmxCalculator.fmtPct(ov.phanTramTraGop, 1)}")

        val weakSubjects = board.rows.filter { !(if (effectiveRealtime) it.daDat else it.daDatDuBao) }.takeLast(5).reversed()
        if (weakSubjects.isNotEmpty()) {
            sb.appendLine()
            sb.appendLine("⚠️ MÔN CẦN TẬP TRUNG ĐẨY:")
            weakSubjects.forEach { m ->
                val pct = if (effectiveRealtime) m.phanTramHT else m.phanTramDuBao
                sb.appendLine("• ${m.tenNganhHang}: ${DmxCalculator.fmtNum(m.thucHien)}/${DmxCalculator.fmtNum(m.target)} (${DmxCalculator.fmtPct(pct, 1)})")
            }
        }

        if (rk.rows.isNotEmpty()) {
            sb.appendLine()
            sb.appendLine("🏅 TOP DẪN ĐẦU:")
            rk.rows.take(3).forEach { nv ->
                sb.appendLine("${nv.medalText} ${nv.hoTen}: ${DmxCalculator.fmtNum(nv.dtQD)} tr (${nv.soMonDat}/${nv.tongMonGiao} môn)")
            }
            if (rk.rows.size > 3) {
                sb.appendLine()
                sb.appendLine("🔥 CẦN BỨT TỐC:")
                rk.rows.takeLast(3).forEach { nv ->
                    sb.appendLine("#${nv.rank} ${nv.hoTen}: ${DmxCalculator.fmtNum(nv.dtQD)} tr (SK ${DmxCalculator.fmtPct(nv.diemSucKhoe, 1)})")
                }
            }
        }
        return sb.toString().trim()
    }
}

class DmxViewModel(application: Application) : AndroidViewModel(application) {
    private val localStore = DmxLocalStore(application)
    private val api = DmxApiClient(localStore)
    private val ymdFmt = SimpleDateFormat("yyyy-MM-dd", Locale.US)
    private val timeFmt = SimpleDateFormat("HH:mm:ss", Locale.US)
    private var vpsPollingJob: Job? = null

    private val _uiState = MutableStateFlow(run {
        val areaCache = localStore.loadAreaMapCache()
        DmxUiState(
            session = localStore.loadSession(),
            darkNeon = localStore.isDarkNeon(),
            stores = localStore.loadStores(),
            selectedStoreId = localStore.getSelectedStoreId(),
            selectedDate = ymdFmt.format(Date()),
            localGeminiKeys = localStore.getLocalGeminiKeys(),
            vtbDataLk = localStore.loadVtbData("luy_ke"),
            vtbDataRt = localStore.loadVtbData("realtime"),
            vtbSheetUrlLk = localStore.getVtbSheetUrl("luy_ke"),
            vtbSheetUrlRt = localStore.getVtbSheetUrl("realtime"),
            inventoryExcelCache = localStore.loadInventoryCache("excel"),
            inventorySheetCache = localStore.loadInventoryCache("sheet"),
            inventorySheetUrl = localStore.getInventorySheetUrl(),
            inventoryStoreFilter = localStore.getInventoryStoreFilter(),
            ordersData = localStore.loadOrdersCache(),
            ordersSheetUrl = localStore.getOrdersSheetUrl(),
            areaSavedStores = localStore.loadAreaSavedStores(),
            areaCenterLat = areaCache?.centerLat ?: 15.1214,
            areaCenterLng = areaCache?.centerLng ?: 108.8044,
            areaCenterName = areaCache?.centerName ?: "Quảng Ngãi (Tâm mặc định)",
            areaRadiusMeters = areaCache?.radiusMeters ?: 2000.0,
            areaScannedPois = areaCache?.scannedPois.orEmpty(),
            areaExcludedKeywords = localStore.loadAreaExcludedKeywords(),
            areaExcludedItems = localStore.loadAreaExcludedCompetitors(),
            areaLastScanTime = areaCache?.lastScanTime.orEmpty(),
            areaSources = areaCache?.sources.orEmpty(),
            areaGooglePlacesKey = localStore.getAreaGooglePlacesKey(),
        )
    })
    val uiState: StateFlow<DmxUiState> = _uiState.asStateFlow()

    private val _messages = MutableSharedFlow<String>(extraBufferCapacity = 12)
    val messages: SharedFlow<String> = _messages.asSharedFlow()

    init {
        if (_uiState.value.session != null) {
            bootstrapAfterAuth()
        }
    }

    fun login(username: String, password: String) {
        val clean = username.trim().lowercase(Locale.ROOT)
        if (!clean.matches(Regex("^[a-z0-9][a-z0-9._-]{2,39}$"))) {
            _uiState.update { it.copy(loginError = "Tên đăng nhập gồm 3–40 ký tự: chữ thường, số, dấu chấm, gạch ngang hoặc gạch dưới.") }
            return
        }
        if (password.length < 6) {
            _uiState.update { it.copy(loginError = "Mật khẩu cần có ít nhất 6 ký tự.") }
            return
        }
        viewModelScope.launch {
            _uiState.update { it.copy(isLoggingIn = true, loginError = null) }
            runCatching { api.login(clean, password) }
                .onSuccess { phien ->
                    _uiState.update {
                        it.copy(
                            session = phien,
                            isLoggingIn = false,
                            loginError = null,
                            activeMenu = IosMenuDestination.TONG_QUAN,
                            overviewTab = OverviewSubTab.TIEN_DO,
                        )
                    }
                    bootstrapAfterAuth()
                }
                .onFailure { err ->
                    _uiState.update {
                        it.copy(
                            isLoggingIn = false,
                            loginError = err.message ?: "Không thể kết nối máy chủ DMX.",
                        )
                    }
                }
        }
    }

    fun logout() {
        vpsPollingJob?.cancel()
        localStore.clearSession()
        _uiState.update {
            DmxUiState(
                session = null,
                darkNeon = it.darkNeon,
                selectedDate = ymdFmt.format(Date()),
                localGeminiKeys = it.localGeminiKeys,
                vtbDataLk = it.vtbDataLk,
                vtbDataRt = it.vtbDataRt,
                vtbSheetUrlLk = it.vtbSheetUrlLk,
                vtbSheetUrlRt = it.vtbSheetUrlRt,
            )
        }
        _messages.tryEmit("Đã đăng xuất tài khoản.")
    }

    fun selectMenu(dest: IosMenuDestination) {
        if (!dest.phaseReady) {
            _messages.tryEmit("${dest.title} sẽ được bổ sung ở Phase 3.")
            return
        }
        if (!canAccessMenu(_uiState.value.session, dest)) {
            _messages.tryEmit("Tài khoản chưa được cấp quyền mở mục ${dest.title}.")
            return
        }
        _uiState.update { it.copy(activeMenu = dest) }
        if (dest == IosMenuDestination.GUI_BAO_CAO) {
            refreshLineConfig()
        }
    }

    fun setOverviewTab(tab: OverviewSubTab) {
        _uiState.update { it.copy(overviewTab = tab) }
        if (tab == OverviewSubTab.TRO_LY_AI) {
            refreshAiReportsForCurrentContext()
        }
    }

    fun setShiftSlot(slot: ShiftSlot) {
        _uiState.update { it.copy(shiftSlot = slot) }
    }

    fun setViewNumbersTab(tab: ViewNumbersSubTab) {
        _uiState.update {
            it.copy(
                viewNumbersTab = tab,
                isRealtime = if (tab == ViewNumbersSubTab.REALTIME) true else if (tab == ViewNumbersSubTab.LUY_KE) false else it.isRealtime,
            )
        }
    }

    fun setAiSubTab(idx: Int) {
        _uiState.update { it.copy(aiSubTab = idx) }
    }

    fun setRealtime(realtime: Boolean) {
        _uiState.update {
            it.copy(
                isRealtime = realtime,
                viewNumbersTab = if (it.activeMenu == IosMenuDestination.DO_SO_XEM_SO) {
                    if (realtime) ViewNumbersSubTab.REALTIME else ViewNumbersSubTab.LUY_KE
                } else it.viewNumbersTab,
            )
        }
    }

    fun setSelectedDate(dateYmd: String) {
        _uiState.update { it.copy(selectedDate = dateYmd) }
        refreshAiReportsForCurrentContext()
    }

    fun setCompFilter(filter: CompFilterMode) {
        _uiState.update { it.copy(compFilter = filter) }
    }

    fun setCompSort(sort: CompSortMode) {
        _uiState.update { it.copy(compSort = sort) }
    }

    fun toggleGrouped() {
        _uiState.update { it.copy(showGrouped = !it.showGrouped) }
    }

    fun setStaffModeTab(index: Int) {
        _uiState.update { it.copy(staffModeTab = index) }
    }

    fun setStaffSort(sort: StaffSortMode) {
        _uiState.update { it.copy(staffSort = sort) }
    }

    fun setDarkNeon(enabled: Boolean) {
        localStore.setDarkNeon(enabled)
        _uiState.update { it.copy(darkNeon = enabled) }
    }

    fun clearLocalCache() {
        localStore.clearAllCaches()
        _uiState.update {
            it.copy(
                vtbDataLk = null,
                vtbDataRt = null,
                inventoryExcelCache = null,
                inventorySheetCache = null,
                ordersData = null,
            )
        }
        _messages.tryEmit("Đã xóa bộ nhớ đệm cục bộ. Đang đồng bộ lại...")
        syncNow()
    }

    fun copyToClipboard(label: String, text: String) {
        val cm = getApplication<Application>().getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        cm.setPrimaryClip(ClipData.newPlainText(label, text))
        _messages.tryEmit("Đã sao chép $label!")
    }

    fun selectStore(storeId: String) {
        if (storeId.isBlank() || storeId == _uiState.value.selectedStoreId) return
        localStore.setSelectedStoreId(storeId)
        val cached = localStore.loadStoreSnapshot(storeId)
        applySnapshot(storeId, cached, isFromCache = true)
        viewModelScope.launch {
            runCatching { api.selectStore(storeId) }.onSuccess { res ->
                if (res.sieuThi.isNotEmpty()) {
                    localStore.saveStores(res.sieuThi)
                    _uiState.update { it.copy(stores = res.sieuThi) }
                }
            }
            syncStoreData(storeId)
        }
    }

    fun syncNow() {
        val sid = _uiState.value.selectedStoreId
        viewModelScope.launch { refreshPermissionsFromServer() }
        if (sid.isBlank()) {
            bootstrapAfterAuth()
        } else {
            viewModelScope.launch { syncStoreData(sid) }
        }
    }

    private suspend fun refreshPermissionsFromServer() {
        runCatching { api.fetchCurrentSessionMe() }
            .onSuccess { fresh ->
                if (fresh != null) {
                    _uiState.update { st ->
                        val nextMenu = if (canAccessMenu(fresh, st.activeMenu)) st.activeMenu else IosMenuDestination.TONG_QUAN
                        st.copy(session = fresh, activeMenu = nextMenu)
                    }
                }
            }
    }

    private fun bootstrapAfterAuth() {
        val cachedSid = localStore.getSelectedStoreId()
        if (cachedSid.isNotBlank()) {
            localStore.loadStoreSnapshot(cachedSid)?.let {
                applySnapshot(cachedSid, it, isFromCache = true)
            }
        }
        viewModelScope.launch {
            _uiState.update { it.copy(isSyncing = true, syncError = null) }
            refreshPermissionsFromServer()
            runCatching { api.fetchStores() }
                .onSuccess { res ->
                    val list = res.sieuThi
                    localStore.saveStores(list)
                    val targetSid = res.sieuThiDangChon?.takeIf { it.isNotBlank() }
                        ?: localStore.getSelectedStoreId().takeIf { sid -> list.any { it.id == sid } }
                        ?: list.firstOrNull()?.id.orEmpty()
                    if (targetSid.isNotBlank()) localStore.setSelectedStoreId(targetSid)
                    _uiState.update { it.copy(stores = list, selectedStoreId = targetSid) }
                    if (targetSid.isNotBlank()) {
                        val cached = localStore.loadStoreSnapshot(targetSid)
                        if (cached != null && _uiState.value.snapshot == null) {
                            applySnapshot(targetSid, cached, isFromCache = true)
                        }
                        syncStoreData(targetSid)
                    } else {
                        _uiState.update { it.copy(isSyncing = false) }
                    }
                }
                .onFailure { handleNetworkError(it) }
        }
    }

    private suspend fun syncStoreData(storeId: String) {
        _uiState.update { it.copy(isSyncing = true, syncError = null) }
        runCatching { api.fetchStoreData(storeId) }
            .onSuccess { cloud ->
                localStore.saveStoreSnapshot(storeId, cloud)
                applySnapshot(storeId, cloud, isFromCache = false)
                refreshAiReportsForCurrentContext()
            }
            .onFailure { handleNetworkError(it) }
    }

    private fun applySnapshot(storeId: String, snapshot: DuLieuDamMay?, isFromCache: Boolean) {
        val dates = snapshot?.cacNgay?.keys
            ?.filter { it.matches(Regex("^\\d{4}-\\d{2}-\\d{2}$")) }
            ?.sortedDescending()
            .orEmpty()
        val today = ymdFmt.format(Date())
        val currentSel = _uiState.value.selectedDate
        val nextDate = when {
            currentSel in dates -> currentSel
            dates.isNotEmpty() -> dates.first()
            else -> today
        }
        val showGroup = snapshot?.caiDat?.batHienThiTheoNhomThiDua ?: _uiState.value.showGrouped
        val nextEventId = snapshot?.caiDat?.idEventNhanVienDangChon
            ?.takeIf { id -> snapshot.caiDat.danhSachEventNhanVien.any { it.id == id } }
            ?: _uiState.value.selectedEventId.takeIf { id -> snapshot?.caiDat?.danhSachEventNhanVien?.any { it.id == id } == true }
            ?: snapshot?.caiDat?.danhSachEventNhanVien?.maxByOrNull { it.ngayBatDau }?.id.orEmpty()

        _uiState.update {
            it.copy(
                selectedStoreId = storeId,
                snapshot = snapshot,
                availableDates = dates,
                selectedDate = nextDate,
                showGrouped = showGroup,
                selectedEventId = nextEventId,
                isSyncing = if (isFromCache) it.isSyncing else false,
                syncError = null,
                lastSyncLabel = if (isFromCache) "Dữ liệu offline" else "Đồng bộ ${timeFmt.format(Date())}",
            )
        }
    }

    // ==================== PHASE 2: EVENT NHÂN VIÊN CRUD ====================

    fun selectEvent(eventId: String) {
        _uiState.update { it.copy(selectedEventId = eventId) }
        val sid = _uiState.value.selectedStoreId
        val snap = _uiState.value.snapshot ?: return
        val updatedSettings = (snap.caiDat ?: CaiDatDMX()).copy(idEventNhanVienDangChon = eventId)
        persistAndPushSettings(sid, snap, updatedSettings, silentSuccess = true)
    }

    fun createEvent(
        tenEvent: String,
        startYmd: String,
        endYmd: String,
        targetPerStaff: Double,
        targetTotal: Double,
    ) {
        val sid = _uiState.value.selectedStoreId
        if (sid.isBlank()) return
        val snap = _uiState.value.snapshot ?: DuLieuDamMay()
        val curSettings = snap.caiDat ?: CaiDatDMX()
        val newEvent = DotEventNhanVien(
            id = "ev_${UUID.randomUUID().toString().take(8)}",
            tenEvent = tenEvent,
            ngayBatDau = if (startYmd <= endYmd) startYmd else endYmd,
            ngayKetThuc = if (startYmd <= endYmd) endYmd else startYmd,
            targetDoanhThuNV = targetPerStaff,
            targetTongEvent = targetTotal,
            ngayTao = JsonPrimitive(System.currentTimeMillis() / 1000.0),
        )
        val updatedList = curSettings.danhSachEventNhanVien + newEvent
        val updatedSettings = curSettings.copy(
            danhSachEventNhanVien = updatedList,
            idEventNhanVienDangChon = newEvent.id,
        )
        _uiState.update { it.copy(selectedEventId = newEvent.id) }
        persistAndPushSettings(sid, snap, updatedSettings, successMessage = "Đã tạo Event '$tenEvent' và đồng bộ lên Cloudflare!")
    }

    fun deleteEvent(eventId: String) {
        val sid = _uiState.value.selectedStoreId
        val snap = _uiState.value.snapshot ?: return
        val curSettings = snap.caiDat ?: CaiDatDMX()
        val nextList = curSettings.danhSachEventNhanVien.filterNot { it.id == eventId }
        val nextSel = nextList.maxByOrNull { it.ngayBatDau }?.id
        val updatedSettings = curSettings.copy(
            danhSachEventNhanVien = nextList,
            idEventNhanVienDangChon = nextSel,
        )
        _uiState.update { it.copy(selectedEventId = nextSel.orEmpty()) }
        persistAndPushSettings(sid, snap, updatedSettings, successMessage = "Đã xóa đợt Event và đồng bộ Cloudflare!")
    }

    fun saveGeminiApiKeys(k1: String, k2: String, k3: String) {
        val cleanList = listOf(k1, k2, k3).map { it.trim() }.filter { it.isNotEmpty() }.distinct()
        localStore.saveLocalGeminiKeys(cleanList)
        _uiState.update { it.copy(localGeminiKeys = cleanList) }

        val sid = _uiState.value.selectedStoreId
        val snap = _uiState.value.snapshot
        if (sid.isNotBlank() && snap != null) {
            val cur = snap.caiDat ?: CaiDatDMX()
            val updated = cur.copy(
                geminiApiKey = k1.trim(),
                geminiApiKey2 = k2.trim(),
                geminiApiKey3 = k3.trim(),
            )
            persistAndPushSettings(sid, snap, updated, successMessage = "Đã lưu & đồng bộ ${cleanList.size} Gemini API Key!")
        } else {
            _messages.tryEmit("Đã lưu ${cleanList.size} Gemini API Key trên máy!")
        }
    }

    fun setAllowGroupSkReport(enabled: Boolean) {
        val sid = _uiState.value.selectedStoreId
        val snap = _uiState.value.snapshot ?: return
        if (sid.isBlank()) return
        val cur = snap.caiDat ?: CaiDatDMX()
        val updated = cur.copy(choPhepBaoSucKhoeTrongNhom = enabled)
        val msg = if (enabled) {
            "Đã bật: Bot sẽ báo kết quả sức khỏe (sk) trực tiếp trong nhóm LINE."
        } else {
            "Đã tắt: Bot chỉ gửi kết quả sức khỏe (sk) qua tin nhắn riêng (DM)."
        }
        persistAndPushSettings(sid, snap, updated, successMessage = msg)
    }

    private fun persistAndPushSettings(
        storeId: String,
        currentSnap: DuLieuDamMay,
        newSettings: CaiDatDMX,
        successMessage: String? = null,
        silentSuccess: Boolean = false,
    ) {
        val nextSnap = currentSnap.copy(caiDat = newSettings)
        localStore.saveStoreSnapshot(storeId, nextSnap)
        _uiState.update { it.copy(snapshot = nextSnap) }
        viewModelScope.launch {
            runCatching { api.pushStoreData(storeId = storeId, caiDat = newSettings) }
                .onSuccess {
                    if (!silentSuccess && !successMessage.isNullOrBlank()) {
                        _messages.tryEmit(successMessage)
                    }
                }
                .onFailure { err ->
                    _messages.tryEmit("Đã lưu cục bộ, nhưng lỗi đồng bộ Cloudflare: ${err.message}")
                }
        }
    }

    // ==================== PHASE 2: VPS ORIGINAL IMAGE SCAN ====================

    fun startVpsOriginalScan(uris: List<Uri>, realtime: Boolean, extraApiKey: String) {
        val st = _uiState.value
        val sid = st.selectedStoreId
        if (sid.isBlank() || uris.isEmpty()) return

        if (extraApiKey.isNotBlank()) {
            val merged = (st.localGeminiKeys + extraApiKey.trim()).distinct()
            localStore.saveLocalGeminiKeys(merged)
            _uiState.update { it.copy(localGeminiKeys = merged) }
        }
        val keys = (if (extraApiKey.isNotBlank()) listOf(extraApiKey.trim()) else emptyList()) + st.effectiveGeminiKeys
        val distinctKeys = keys.map { it.trim() }.filter { it.isNotEmpty() }.distinct()
        if (distinctKeys.isEmpty()) {
            _messages.tryEmit("Vui lòng nhập ít nhất 1 Gemini API Key để quét ảnh trên VPS.")
            return
        }

        viewModelScope.launch {
            _uiState.update {
                it.copy(
                    isUploadingScan = true,
                    vpsUploadProgress = 0.05f,
                    vpsScanStatusText = "Đang khởi tạo phiên quét VPS (${uris.size} ảnh gốc)...",
                )
            }
            runCatching {
                val jobId = api.createVpsScanJob(
                    storeId = sid,
                    dateYmd = st.selectedDate,
                    realtime = realtime,
                    apiKeys = distinctKeys,
                    preferredModel = st.settings.geminiModel.ifBlank { "auto" },
                )

                val resolver = getApplication<Application>().contentResolver
                uris.forEachIndexed { idx, uri ->
                    _uiState.update {
                        it.copy(
                            vpsUploadProgress = (idx.toFloat() + 0.3f) / (uris.size + 1),
                            vpsScanStatusText = "Đang gửi ảnh nguyên gốc ${idx + 1}/${uris.size} lên VPS (không nén)...",
                        )
                    }
                    val (bytes, mime) = withContext(Dispatchers.IO) {
                        val rawMime = resolver.getType(uri) ?: "image/jpeg"
                        val rawBytes = resolver.openInputStream(uri)?.use { it.readBytes() }
                            ?: throw IllegalStateException("Không đọc được ảnh thứ ${idx + 1}")
                        val directSupported = rawMime == "image/png" || rawMime == "image/jpeg" || rawMime == "image/webp"
                        if (directSupported && rawBytes.size <= 8 * 1024 * 1024) {
                            rawBytes to rawMime
                        } else {
                            // Full-resolution lossless-priority fallback for HEIC or giant >8MB files
                            val bmp = BitmapFactory.decodeByteArray(rawBytes, 0, rawBytes.size)
                                ?: return@withContext rawBytes to "image/jpeg"
                            val out = ByteArrayOutputStream()
                            bmp.compress(Bitmap.CompressFormat.JPEG, 96, out)
                            bmp.recycle()
                            out.toByteArray() to "image/jpeg"
                        }
                    }
                    api.uploadOriginalImageForScanJob(jobId, idx, bytes, mime)
                }

                _uiState.update {
                    it.copy(
                        vpsUploadProgress = 0.95f,
                        vpsScanStatusText = "Đang kích hoạt VPS xử lý AI...",
                    )
                }
                api.submitVpsScanJob(jobId)
                jobId
            }.onSuccess {
                _uiState.update {
                    it.copy(
                        isUploadingScan = false,
                        vpsUploadProgress = 1f,
                        vpsScanStatusText = "✅ Đã gửi ${uris.size} ảnh gốc! VPS đang quét AI (thường xong trong 15–45 giây)...",
                    )
                }
                _messages.tryEmit("Đã gửi ${uris.size} ảnh gốc lên VPS! App sẽ tự đồng bộ khi có kết quả.")
                startPollingVpsScanResult()
            }.onFailure { err ->
                _uiState.update {
                    it.copy(
                        isUploadingScan = false,
                        vpsUploadProgress = 0f,
                        vpsScanStatusText = "❌ Lỗi gửi ảnh VPS: ${err.message}",
                    )
                }
                _messages.tryEmit(err.message ?: "Gửi ảnh lên VPS thất bại.")
            }
        }
    }

    private fun startPollingVpsScanResult() {
        vpsPollingJob?.cancel()
        vpsPollingJob = viewModelScope.launch {
            repeat(36) { // ~144 seconds max
                delay(4000L)
                val finished = checkUnreadVpsScanInternal(silent = true)
                if (finished) return@launch
            }
        }
    }

    fun checkUnreadVpsScanNow() {
        viewModelScope.launch {
            checkUnreadVpsScanInternal(silent = false)
        }
    }

    private suspend fun checkUnreadVpsScanInternal(silent: Boolean): Boolean {
        return runCatching { api.fetchLatestUnreadScanJob() }
            .mapCatching { res ->
                val job = res.job
                if (job != null && job.status.equals("done", ignoreCase = true)) {
                    runCatching { api.ackScanJob(job.id) }
                    val summary = job.tomTat.ifBlank { "VPS đã quét xong ${job.soAnh} ảnh!" }
                    _uiState.update { it.copy(vpsScanStatusText = "🎉 Hoàn tất: $summary") }
                    _messages.tryEmit("🎉 $summary Đang đồng bộ số liệu mới...")
                    val sid = job.sieuThiId.ifBlank { _uiState.value.selectedStoreId }
                    if (sid.isNotBlank()) syncStoreData(sid)
                    true
                } else if (job != null && job.status.equals("error", ignoreCase = true)) {
                    runCatching { api.ackScanJob(job.id) }
                    val errTxt = job.loi.ifBlank { "VPS gặp lỗi khi phân tích ảnh." }
                    _uiState.update { it.copy(vpsScanStatusText = "❌ $errTxt") }
                    _messages.tryEmit("❌ $errTxt")
                    true
                } else {
                    if (!silent) {
                        val pending = res.pendingCount ?: 0
                        val msg = if (pending > 0) "VPS đang xử lý $pending phiên quét, vui lòng đợi thêm giây lát..."
                        else "Chưa có phiên quét mới hoàn tất."
                        _uiState.update { it.copy(vpsScanStatusText = msg) }
                        _messages.tryEmit(msg)
                    }
                    false
                }
            }
            .getOrDefault(false)
    }

    // ==================== PHASE 2: PROVINCE VTB EXCEL ====================

    fun setVtbMode(mode: String) {
        _uiState.update { it.copy(vtbMode = if (mode == "realtime") "realtime" else "luy_ke") }
    }

    fun selectVtbProvince(province: String) {
        _uiState.update { it.copy(vtbSelectedProvince = province) }
    }

    fun importVtbExcelBytes(mode: String, fileName: String, bytes: ByteArray) {
        val normMode = if (mode == "realtime") "realtime" else "luy_ke"
        viewModelScope.launch {
            _uiState.update { it.copy(isLoadingVtb = true) }
            runCatching {
                withContext(Dispatchers.Default) {
                    ProvinceVtbParser.parseXlsx(bytes, fileName, normMode)
                }
            }.onSuccess { parsed ->
                localStore.saveVtbData(normMode, parsed)
                _uiState.update {
                    if (normMode == "realtime") it.copy(vtbDataRt = parsed, isLoadingVtb = false)
                    else it.copy(vtbDataLk = parsed, isLoadingVtb = false)
                }
                _messages.tryEmit("✅ Đã nạp & tự động lưu $fileName (${parsed.vtbTinh.size} tỉnh, ${parsed.sieuThi.size} siêu thị)!")
            }.onFailure { err ->
                _uiState.update { it.copy(isLoadingVtb = false) }
                _messages.tryEmit("❌ Lỗi đọc Excel: ${err.message}")
            }
        }
    }

    fun importVtbGoogleSheet(mode: String, url: String) {
        val normMode = if (mode == "realtime") "realtime" else "luy_ke"
        localStore.saveVtbSheetUrl(normMode, url)
        _uiState.update {
            if (normMode == "realtime") it.copy(vtbSheetUrlRt = url, isLoadingVtb = true)
            else it.copy(vtbSheetUrlLk = url, isLoadingVtb = true)
        }
        viewModelScope.launch {
            runCatching {
                val bytes = api.downloadGoogleSheetAsXlsx(url)
                withContext(Dispatchers.Default) {
                    ProvinceVtbParser.parseXlsx(bytes, "GoogleSheet_${normMode}.xlsx", normMode)
                }
            }.onSuccess { parsed ->
                localStore.saveVtbData(normMode, parsed)
                _uiState.update {
                    if (normMode == "realtime") it.copy(vtbDataRt = parsed, isLoadingVtb = false)
                    else it.copy(vtbDataLk = parsed, isLoadingVtb = false)
                }
                _messages.tryEmit("✅ Đã tải & lưu Google Sheet (${parsed.vtbTinh.size} tỉnh, ${parsed.sieuThi.size} ST)!")
            }.onFailure { err ->
                _uiState.update { it.copy(isLoadingVtb = false) }
                _messages.tryEmit("❌ ${err.message}")
            }
        }
    }

    // ==================== PHASE 2: LINE BOT & SCHEDULES ====================

    fun refreshLineConfig() {
        val sid = _uiState.value.selectedStoreId
        if (sid.isBlank()) return
        viewModelScope.launch {
            _uiState.update { it.copy(isLoadingLine = true) }
            runCatching { api.fetchLineConfig(sid) }
                .onSuccess { res ->
                    _uiState.update {
                        it.copy(
                            lineGroups = res.nhom,
                            lineSchedules = res.lich,
                            lineAllowedByServer = res.choDungBot,
                            isLoadingLine = false,
                        )
                    }
                }
                .onFailure { err ->
                    _uiState.update { it.copy(isLoadingLine = false) }
                    _messages.tryEmit(err.message ?: "Không tải được cấu hình Bot LINE.")
                }
        }
    }

    fun generateLineGroupCode() {
        viewModelScope.launch {
            _uiState.update { it.copy(isLoadingLine = true) }
            runCatching { api.createLineGroupCode() }
                .onSuccess { res ->
                    _uiState.update { it.copy(lineGroupCode = res.ma, isLoadingLine = false) }
                    _messages.tryEmit("Đã tạo mã gắn nhóm hợp nhất: @dmx gan ${res.ma} (hiệu lực ${res.soPhut} phút)")
                }
                .onFailure { err ->
                    _uiState.update { it.copy(isLoadingLine = false) }
                    _messages.tryEmit(err.message ?: "Không tạo được mã gắn nhóm.")
                }
        }
    }

    fun linkPersonalLine(code6: String) {
        viewModelScope.launch {
            _uiState.update { it.copy(isLoadingLine = true) }
            runCatching { api.linkPersonalLine(code6) }
                .onSuccess { res ->
                    _uiState.update { it.copy(isLoadingLine = false) }
                    _messages.tryEmit(res.thongBao?.ifBlank { null } ?: "✅ Đã liên kết tài khoản LINE cá nhân!")
                    refreshLineConfig()
                }
                .onFailure { err ->
                    _uiState.update { it.copy(isLoadingLine = false) }
                    _messages.tryEmit(err.message ?: "Mã liên kết không đúng hoặc đã hết hạn.")
                }
        }
    }

    fun saveLineSchedule(
        groupId: String,
        gio: String,
        cacThu: List<Int>,
        cacNoiDung: List<String>,
        kieuGui: String,
    ) {
        val sid = _uiState.value.selectedStoreId
        if (sid.isBlank()) return
        viewModelScope.launch {
            _uiState.update { it.copy(isLoadingLine = true) }
            runCatching {
                api.saveLineSchedule(
                    storeId = sid,
                    groupId = groupId,
                    gio = gio,
                    cacThu = cacThu,
                    cacNoiDung = cacNoiDung,
                    kieuGui = kieuGui,
                    dangHoatDong = true,
                )
            }.onSuccess {
                _messages.tryEmit("✅ Đã lưu lịch gửi tự động lúc $gio!")
                refreshLineConfig()
            }.onFailure { err ->
                _uiState.update { it.copy(isLoadingLine = false) }
                _messages.tryEmit(err.message ?: "Lưu lịch gửi thất bại.")
            }
        }
    }

    fun toggleLineSchedule(lich: LichGuiBaoCaoDMX, enabled: Boolean) {
        val sid = lich.sieuThiId?.ifBlank { null } ?: _uiState.value.selectedStoreId
        viewModelScope.launch {
            runCatching {
                api.saveLineSchedule(
                    storeId = sid,
                    id = lich.id,
                    groupId = lich.lineGroupId,
                    gio = lich.gio,
                    cacThu = lich.cacThu,
                    cacNoiDung = lich.cacNoiDung,
                    kieuGui = lich.kieuGui ?: "anh",
                    dangHoatDong = enabled,
                )
            }.onSuccess {
                refreshLineConfig()
            }.onFailure { err ->
                _messages.tryEmit(err.message ?: "Không cập nhật được trạng thái lịch.")
            }
        }
    }

    fun deleteLineSchedule(scheduleId: String) {
        viewModelScope.launch {
            _uiState.update { it.copy(isLoadingLine = true) }
            runCatching { api.deleteLineSchedule(scheduleId) }
                .onSuccess {
                    _messages.tryEmit("Đã xóa lịch gửi tự động.")
                    refreshLineConfig()
                }
                .onFailure { err ->
                    _uiState.update { it.copy(isLoadingLine = false) }
                    _messages.tryEmit(err.message ?: "Không xóa được lịch gửi.")
                }
        }
    }

    // ==================== AI REPORTS ====================

    fun refreshAiReportsForCurrentContext() {
        val st = _uiState.value
        val sid = st.selectedStoreId
        val date = st.selectedDate
        if (st.session == null || sid.isBlank() || date.isBlank()) return

        viewModelScope.launch {
            _uiState.update { it.copy(isLoadingAi = true) }
            runCatching { api.fetchLatestAiReport(sid, date) }
                .onSuccess { res ->
                    _uiState.update { it.copy(aiReport = res.latestDone, aiActiveJob = res.activeJob, isLoadingAi = false) }
                }
                .onFailure { _uiState.update { it.copy(isLoadingAi = false) } }
        }

        viewModelScope.launch {
            _uiState.update { it.copy(isLoadingBriefing = true) }
            runCatching { api.fetchMorningBriefing(date) }
                .onSuccess { res ->
                    _uiState.update { it.copy(morningBriefing = res.briefing, isLoadingBriefing = false) }
                }
                .onFailure { _uiState.update { it.copy(isLoadingBriefing = false) } }
        }
    }

    fun requestNewAiAnalysis() {
        val st = _uiState.value
        val sid = st.selectedStoreId
        if (sid.isBlank()) return
        val ov = st.revenueOverview
        val board = st.competitionBoard
        val rk = st.employeeRanking

        val summary = buildJsonObject {
            put("ngay", st.selectedDate)
            put("dt_qd", ov.dtQD)
            put("target_qd", ov.targetQD)
            put("pt_dk_qd", ov.ptDuKienQD)
            put("mon_dat", board.soMonDat)
            put("tong_mon", board.tongMonCoTarget)
            put("so_nv", rk.totalStaff)
            put("diem_sk_tb", rk.tbSucKhoe)
        }

        viewModelScope.launch {
            _uiState.update { it.copy(isLoadingAi = true) }
            runCatching {
                api.enqueueAiSecretaryReport(
                    storeId = sid,
                    storeName = st.activeStore?.shortTitle ?: "Siêu thị ĐMX",
                    dateYmd = st.selectedDate,
                    summary = summary,
                    force = true,
                )
            }.onSuccess { res ->
                _uiState.update { it.copy(aiActiveJob = res.job ?: it.aiActiveJob, isLoadingAi = false) }
                _messages.tryEmit("Đã gửi yêu cầu Trợ lý AI phân tích trên VPS!")
            }.onFailure { err ->
                _uiState.update { it.copy(isLoadingAi = false) }
                _messages.tryEmit(err.message ?: "Không gửi được yêu cầu phân tích AI.")
            }
        }
    }

    fun computeBreakdownFor(subject: CompetitionRowUi): SubjectStaffBreakdown {
        return DmxCalculator.computeSubjectStaffBreakdown(subject, _uiState.value.employeeRanking)
    }

    // ==================== PNG EXPORTS ====================

    fun exportCompetitionPng() {
        val st = _uiState.value
        val storeName = st.activeStore?.shortTitle ?: "Siêu thị ĐMX"
        viewModelScope.launch {
            val uri = withContext(Dispatchers.IO) {
                DmxImageExporter.exportCompetitionBoard(
                    context = getApplication(),
                    storeName = storeName,
                    dateYmd = st.selectedDate,
                    realtime = st.effectiveRealtime,
                    overview = st.revenueOverview,
                    board = st.competitionBoard,
                    employees = st.employeeRanking.rows,
                )
            }
            if (uri != null) {
                _messages.tryEmit("Đã lưu ảnh PNG vào Thư viện (Pictures/DMXHub)")
                DmxImageExporter.sharePng(getApplication(), uri, "Bảng Thi Đua - $storeName")
            } else {
                _messages.tryEmit("Không thể xuất ảnh bảng thi đua.")
            }
        }
    }

    fun exportEmployeeHealthPng(nv: EmployeeRankRow) {
        val st = _uiState.value
        val storeName = st.activeStore?.shortTitle ?: "Siêu thị ĐMX"
        viewModelScope.launch {
            val uri = withContext(Dispatchers.IO) {
                DmxImageExporter.exportEmployeeHealth(
                    context = getApplication(),
                    storeName = storeName,
                    dateYmd = st.selectedDate,
                    realtime = st.effectiveRealtime,
                    nv = nv,
                    totalStaff = st.employeeRanking.totalStaff,
                )
            }
            if (uri != null) {
                _messages.tryEmit("Đã lưu ảnh SK của ${nv.hoTen} vào Thư viện")
                DmxImageExporter.sharePng(getApplication(), uri, "Hồ sơ SK - ${nv.hoTen}")
            } else {
                _messages.tryEmit("Không thể xuất ảnh sức khỏe.")
            }
        }
    }

    fun exportSubjectStaffPng(breakdown: SubjectStaffBreakdown) {
        val st = _uiState.value
        val storeName = st.activeStore?.shortTitle ?: "Siêu thị ĐMX"
        viewModelScope.launch {
            val uri = withContext(Dispatchers.IO) {
                DmxImageExporter.exportSubjectStaff(
                    context = getApplication(),
                    storeName = storeName,
                    dateYmd = st.selectedDate,
                    realtime = st.effectiveRealtime,
                    breakdown = breakdown,
                )
            }
            if (uri != null) {
                _messages.tryEmit("Đã lưu ảnh môn ${breakdown.subject.tenNganhHang} vào Thư viện")
                DmxImageExporter.sharePng(getApplication(), uri, breakdown.subject.tenNganhHang)
            } else {
                _messages.tryEmit("Không thể xuất ảnh chi tiết môn.")
            }
        }
    }

    fun exportEventPng(report: EventReportResult) {
        val storeName = _uiState.value.activeStore?.shortTitle ?: "Siêu thị ĐMX"
        viewModelScope.launch {
            val uri = withContext(Dispatchers.IO) {
                DmxImageExporter.exportEventRanking(
                    context = getApplication(),
                    storeName = storeName,
                    report = report,
                )
            }
            if (uri != null) {
                _messages.tryEmit("Đã lưu ảnh Event '${report.event.tenEvent}' vào Thư viện")
                DmxImageExporter.sharePng(getApplication(), uri, "Event - ${report.event.tenEvent}")
            } else {
                _messages.tryEmit("Không thể xuất ảnh Event.")
            }
        }
    }

    fun exportVtbPng() {
        val st = _uiState.value
        val data = st.activeVtbData
        if (data == null) {
            _messages.tryEmit("Chưa có dữ liệu Thi đua Tỉnh để xuất ảnh.")
            return
        }
        viewModelScope.launch {
            val uri = withContext(Dispatchers.IO) {
                DmxImageExporter.exportProvinceVtb(
                    context = getApplication(),
                    data = data,
                    selectedProvince = if (st.vtbSelectedProvince == "Toàn Vùng") "" else st.vtbSelectedProvince,
                )
            }
            if (uri != null) {
                _messages.tryEmit("Đã lưu ảnh Thi đua Tỉnh VTB vào Thư viện")
                DmxImageExporter.sharePng(getApplication(), uri, "Thi đua Tỉnh VTB")
            } else {
                _messages.tryEmit("Không thể xuất ảnh Thi đua Tỉnh.")
            }
        }
    }

    // ==================== PHASE 3: INVENTORY ====================

    fun setInventorySource(source: String) {
        _uiState.update { it.copy(inventorySource = if (source == "sheet") "sheet" else "excel") }
    }

    fun saveInventoryStoreFilter(code: String) {
        localStore.saveInventoryStoreFilter(code)
        _uiState.update { it.copy(inventoryStoreFilter = code) }
        _messages.tryEmit(if (code.isBlank()) "Hiển thị tất cả siêu thị" else "Đã lọc theo siêu thị '$code'")
    }

    fun importInventoryExcelBytes(fileName: String, bytes: ByteArray) {
        viewModelScope.launch {
            _uiState.update { it.copy(isLoadingInventory = true) }
            runCatching {
                withContext(Dispatchers.Default) { InventoryParser.parseXlsx(bytes) }
            }.onSuccess { rows ->
                val cache = DuLieuTonKhoCache("excel", fileName, rows)
                localStore.saveInventoryCache(cache)
                _uiState.update { it.copy(inventoryExcelCache = cache, isLoadingInventory = false) }
                _messages.tryEmit("✅ Đã nạp & lưu tồn kho '$fileName' (${rows.size} dòng)!")
            }.onFailure { err ->
                _uiState.update { it.copy(isLoadingInventory = false) }
                _messages.tryEmit("❌ Lỗi đọc Excel tồn kho: ${err.message}")
            }
        }
    }

    fun importInventoryGoogleSheet(url: String) {
        localStore.saveInventorySheetUrl(url)
        _uiState.update { it.copy(inventorySheetUrl = url, isLoadingInventory = true) }
        viewModelScope.launch {
            runCatching {
                val csvBytes = api.downloadGoogleSheetAsCsv(url)
                withContext(Dispatchers.Default) { InventoryParser.parseCsv(csvBytes) }
            }.onSuccess { rows ->
                val cache = DuLieuTonKhoCache("sheet", "Google Sheet Tồn Kho", rows)
                localStore.saveInventoryCache(cache)
                _uiState.update { it.copy(inventorySheetCache = cache, isLoadingInventory = false) }
                _messages.tryEmit("✅ Đã quét & lưu Google Sheet tồn kho (${rows.size} dòng)!")
            }.onFailure { err ->
                _uiState.update { it.copy(isLoadingInventory = false) }
                _messages.tryEmit("❌ ${err.message}")
            }
        }
    }

    fun exportInventoryPng(
        rows: List<DongTonKhoChuan>,
        groupLabel: String,
        statusLabel: String,
        storeQuery: String,
    ) {
        val storeName = _uiState.value.activeStore?.shortTitle ?: "Siêu thị ĐMX"
        viewModelScope.launch {
            val uri = withContext(Dispatchers.IO) {
                DmxImageExporter.exportInventoryTable(getApplication(), storeName, rows, groupLabel, statusLabel, storeQuery)
            }
            if (uri != null) {
                _messages.tryEmit("Đã lưu ảnh tồn kho PNG vào Thư viện")
                DmxImageExporter.sharePng(getApplication(), uri, "Tồn kho - $groupLabel")
            } else {
                _messages.tryEmit("Không thể xuất ảnh tồn kho.")
            }
        }
    }

    // ==================== PHASE 3: ORDERS BY AREA ====================

    fun importOrdersExcelBytes(fileName: String, bytes: ByteArray) {
        viewModelScope.launch {
            _uiState.update { it.copy(isLoadingOrders = true) }
            runCatching {
                withContext(Dispatchers.Default) { OrdersByAreaParser.parseXlsx(bytes, fileName) }
            }.onSuccess { parsed ->
                localStore.saveOrdersCache(parsed)
                _uiState.update { it.copy(ordersData = parsed, isLoadingOrders = false) }
                _messages.tryEmit("✅ Đã nạp & lưu '$fileName' (${parsed.cacDonHang.size} đơn hàng)!")
            }.onFailure { err ->
                _uiState.update { it.copy(isLoadingOrders = false) }
                _messages.tryEmit("❌ Lỗi đọc Excel đơn hàng: ${err.message}")
            }
        }
    }

    fun importOrdersGoogleSheet(url: String) {
        localStore.saveOrdersSheetUrl(url)
        _uiState.update { it.copy(ordersSheetUrl = url, isLoadingOrders = true) }
        viewModelScope.launch {
            runCatching {
                val bytes = api.downloadGoogleSheetAsXlsx(url)
                withContext(Dispatchers.Default) { OrdersByAreaParser.parseXlsx(bytes, "GoogleSheet_DonHangXa.xlsx") }
            }.onSuccess { parsed ->
                localStore.saveOrdersCache(parsed)
                _uiState.update { it.copy(ordersData = parsed, isLoadingOrders = false) }
                _messages.tryEmit("✅ Đã tải & lưu Google Sheet (${parsed.cacDonHang.size} đơn hàng)!")
            }.onFailure { err ->
                _uiState.update { it.copy(isLoadingOrders = false) }
                _messages.tryEmit("❌ ${err.message}")
            }
        }
    }

    fun exportOrdersPng(
        title: String,
        industryFilter: String,
        communes: List<ThongKeXaPhuong>,
        hasPrice: Boolean,
    ) {
        val storeName = _uiState.value.activeStore?.shortTitle ?: "Siêu thị ĐMX"
        viewModelScope.launch {
            val uri = withContext(Dispatchers.IO) {
                DmxImageExporter.exportOrdersByArea(getApplication(), storeName, title, industryFilter, communes, hasPrice)
            }
            if (uri != null) {
                _messages.tryEmit("Đã lưu ảnh Đơn hàng theo Xã PNG vào Thư viện")
                DmxImageExporter.sharePng(getApplication(), uri, "Đơn hàng theo Xã")
            } else {
                _messages.tryEmit("Không thể xuất ảnh Đơn hàng theo Xã.")
            }
        }
    }

    // ==================== PHASE 4: ROSTER, COMP CONFIG, CLEAR DAY, PASSWORD & ADMIN ====================

    fun saveStaffRoster(newRoster: List<NhanVienQuanLy>) {
        val sid = _uiState.value.selectedStoreId
        val snap = _uiState.value.snapshot ?: return
        val updated = (snap.caiDat ?: CaiDatDMX()).copy(danhSachNhanVien = newRoster)
        persistAndPushSettings(sid, snap, updated, successMessage = "✅ Đã lưu & đồng bộ ${newRoster.size} nhân viên lên Cloudflare!")
    }

    fun saveCompetitionConfig(
        showGrouped: Boolean,
        groups: List<NhomMonThiDua>,
        subjectToGroup: Map<String, String>,
        starredKeys: List<String>,
        trackedKeys: List<String>,
        targetPctLk: Double,
        targetPctRt: Double,
    ) {
        val sid = _uiState.value.selectedStoreId
        val snap = _uiState.value.snapshot ?: return
        val cur = snap.caiDat ?: CaiDatDMX()
        val isRt = _uiState.value.effectiveRealtime
        val updated = cur.copy(
            batHienThiTheoNhomThiDua = showGrouped,
            nhomMonThiDua = groups,
            phanNhomMonThiDua = subjectToGroup,
            monThiDuaDanhDauSao = starredKeys,
            monThiDuaTheoDoiLuyKe = if (isRt) cur.monThiDuaTheoDoiLuyKe else trackedKeys,
            monThiDuaTheoDoiRealtime = if (isRt) trackedKeys else cur.monThiDuaTheoDoiRealtime,
            phanTramTargetLuyKe = targetPctLk,
            phanTramTargetRealtime = targetPctRt,
        )
        _uiState.update { it.copy(showGrouped = showGrouped) }
        persistAndPushSettings(sid, snap, updated, successMessage = "✅ Đã lưu cài đặt nhóm / ★ / % Target & đồng bộ Cloudflare!")
    }

    fun clearDayData(clearMode: String) {
        val st = _uiState.value
        val sid = st.selectedStoreId
        val date = st.selectedDate
        val snap = st.snapshot ?: return
        val curDay = snap.cacNgay?.get(date) ?: return

        val nextDays = (snap.cacNgay.orEmpty()).toMutableMap()
        when (clearMode) {
            "all" -> nextDays.remove(date)
            "realtime" -> nextDays[date] = curDay.copy(
                doanhThuRealtime = com.thanhduong.dmxhub.data.model.ThongTinDoanhThu(),
                danhSachThiDuaRealtime = emptyList(),
                doanhThuNhanVienRealtime = emptyList(),
                thiDuaNhanVienRealtime = emptyMap(),
            )
            else -> nextDays[date] = curDay.copy(
                doanhThu = com.thanhduong.dmxhub.data.model.ThongTinDoanhThu(),
                danhSachThiDua = emptyList(),
                doanhThuNhanVien = emptyList(),
                thiDuaNhanVien = emptyMap(),
            )
        }
        val nextSnap = snap.copy(cacNgay = nextDays)
        localStore.saveStoreSnapshot(sid, nextSnap)
        applySnapshot(sid, nextSnap, isFromCache = true)
        viewModelScope.launch {
            runCatching {
                api.pushStoreData(
                    storeId = sid,
                    cacNgay = mapOf(date to (nextDays[date] ?: DuLieuNgayDMX(khoaNgay = date))),
                )
            }.onSuccess {
                _messages.tryEmit("✅ Đã xóa dữ liệu ngày $date ($clearMode) và đồng bộ Cloudflare!")
            }.onFailure { err ->
                _messages.tryEmit("Đã xóa cục bộ, nhưng lỗi đồng bộ Cloudflare: ${err.message}")
            }
        }
    }

    fun changeMyPassword(newPassword: String) {
        viewModelScope.launch {
            runCatching { api.changeMyPassword(newPassword) }
                .onSuccess { updated ->
                    _uiState.update { it.copy(session = updated) }
                    _messages.tryEmit("✅ Đổi mật khẩu thành công!")
                }
                .onFailure { err ->
                    _messages.tryEmit("❌ ${err.message ?: "Không đổi được mật khẩu."}")
                }
        }
    }

    fun loadAdminUsers() {
        viewModelScope.launch {
            _uiState.update { it.copy(isLoadingAdminUsers = true) }
            runCatching { api.adminFetchUsers() }
                .onSuccess { list ->
                    _uiState.update { it.copy(adminUsers = list, isLoadingAdminUsers = false) }
                }
                .onFailure { err ->
                    _uiState.update { it.copy(isLoadingAdminUsers = false) }
                    _messages.tryEmit("❌ ${err.message ?: "Không tải được danh sách tài khoản."}")
                }
        }
    }

    fun adminCreateUser(username: String, password: String, isAdmin: Boolean) {
        viewModelScope.launch {
            _uiState.update { it.copy(isLoadingAdminUsers = true) }
            runCatching { api.adminCreateUser(username, password, isAdmin) }
                .onSuccess {
                    _messages.tryEmit("✅ Đã tạo tài khoản '$username'!")
                    loadAdminUsers()
                }
                .onFailure { err ->
                    _uiState.update { it.copy(isLoadingAdminUsers = false) }
                    _messages.tryEmit("❌ ${err.message}")
                }
        }
    }

    fun adminTogglePermission(user: ThongTinTaiKhoanDMX, field: String, value: Boolean) {
        viewModelScope.launch {
            runCatching { api.adminUpdateUserField(user.id, field, value) }
                .onSuccess {
                    _messages.tryEmit("✅ Đã cập nhật quyền cho '${user.tenDangNhap}'")
                    loadAdminUsers()
                }
                .onFailure { err ->
                    _messages.tryEmit("❌ ${err.message}")
                }
        }
    }

    fun adminResetUserPassword(user: ThongTinTaiKhoanDMX, newPass: String) {
        viewModelScope.launch {
            runCatching { api.adminResetUserPassword(user.id, user.tenDangNhap, newPass) }
                .onSuccess { _messages.tryEmit("✅ Đã đặt lại mật khẩu cho '${user.tenDangNhap}'") }
                .onFailure { err -> _messages.tryEmit("❌ ${err.message}") }
        }
    }

    fun adminDeleteUser(user: ThongTinTaiKhoanDMX) {
        viewModelScope.launch {
            runCatching { api.adminDeleteUser(user.id) }
                .onSuccess {
                    _messages.tryEmit("✅ Đã xóa tài khoản '${user.tenDangNhap}'")
                    loadAdminUsers()
                }
                .onFailure { err -> _messages.tryEmit("❌ ${err.message}") }
        }
    }

    fun sendPushBroadcast(title: String, message: String) {
        viewModelScope.launch {
            runCatching { api.sendPushBroadcastDmx275(title, message, includeSelf = true) }
                .onSuccess { res ->
                    val sent = res.sentDevices ?: 0
                    val total = res.totalDevices ?: 0
                    _messages.tryEmit("✅ Đã gửi Push tới $sent/$total thiết bị Web DMX275!")
                }
                .onFailure { err -> _messages.tryEmit("❌ ${err.message}") }
        }
    }

    // ==================== PHASE 5: TRUYỀN THÔNG ====================

    fun generateMarketingPosts(
        productName: String,
        listPrice: String,
        promoPrice: String,
        offers: String,
        highlights: String,
        contact: String,
        style: String,
        aspectRatio: String,
    ) {
        val keys = _uiState.value.effectiveGeminiKeys
        viewModelScope.launch {
            _uiState.update { it.copy(isGeneratingMarketing = true) }
            runCatching {
                api.generateMarketingPostsWithGemini(keys, productName, listPrice, promoPrice, offers, highlights, contact, style, aspectRatio)
            }.onSuccess { res ->
                _uiState.update { it.copy(marketingResult = res, isGeneratingMarketing = false) }
                _messages.tryEmit("✅ AI đã tạo xong 3 bài đăng Facebook + Prompt Flow!")
            }.onFailure { err ->
                _uiState.update { it.copy(isGeneratingMarketing = false) }
                _messages.tryEmit("❌ ${err.message}")
            }
        }
    }

    fun loadMessengerPages() {
        viewModelScope.launch {
            _uiState.update { it.copy(isLoadingMessenger = true) }
            runCatching { api.fetchAiMessengerPages() }
                .onSuccess { res ->
                    _uiState.update {
                        it.copy(
                            messengerPages = res.pages,
                            messengerWebhookUrl = res.webhookUrl,
                            isLoadingMessenger = false,
                        )
                    }
                }
                .onFailure { err ->
                    _uiState.update { it.copy(isLoadingMessenger = false) }
                    _messages.tryEmit("❌ ${err.message ?: "Không tải được danh sách Fanpage."}")
                }
        }
    }

    fun saveMessengerPage(payloadJson: String) {
        viewModelScope.launch {
            _uiState.update { it.copy(isLoadingMessenger = true) }
            runCatching { api.saveAiMessengerPage(payloadJson) }
                .onSuccess {
                    _messages.tryEmit("✅ Đã lưu cấu hình AI Messenger lên Cloudflare D1!")
                    loadMessengerPages()
                }
                .onFailure { err ->
                    _uiState.update { it.copy(isLoadingMessenger = false) }
                    _messages.tryEmit("❌ ${err.message}")
                }
        }
    }

    fun deleteMessengerPage(pageId: String) {
        viewModelScope.launch {
            runCatching { api.deleteAiMessengerPage(pageId) }
                .onSuccess {
                    _messages.tryEmit("Đã xóa cấu hình Fanpage $pageId.")
                    loadMessengerPages()
                }
                .onFailure { err -> _messages.tryEmit("❌ ${err.message}") }
        }
    }

    fun testMessengerReply(pageId: String, question: String) {
        viewModelScope.launch {
            _uiState.update { it.copy(isLoadingMessenger = true, messengerTestReply = "") }
            runCatching { api.testAiMessengerReply(pageId, question) }
                .onSuccess { res ->
                    _uiState.update { it.copy(messengerTestReply = res.traLoi, isLoadingMessenger = false) }
                }
                .onFailure { err ->
                    _uiState.update { it.copy(isLoadingMessenger = false) }
                    _messages.tryEmit("❌ ${err.message}")
                }
        }
    }

    fun controlMessengerThread(pageId: String, senderPsid: String, action: String) {
        viewModelScope.launch {
            runCatching { api.controlMessengerThread(pageId, senderPsid, action) }
                .onSuccess {
                    _messages.tryEmit(if (action == "resume") "Đã bật lại AI cho khách hàng." else "Đã tạm dừng AI 60 phút.")
                    loadMessengerPages()
                }
                .onFailure { err -> _messages.tryEmit("❌ ${err.message}") }
        }
    }

    fun publishFacebookPost(pageId: String, message: String, mode: String, imageBase64: String?) {
        viewModelScope.launch {
            _uiState.update { it.copy(isPublishingFb = true, fbPublishStatus = "Đang gửi bài lên Facebook...") }
            runCatching { api.publishFacebookPostViaCloud(pageId, message, mode, imageBase64) }
                .onSuccess { res ->
                    val status = if (res.laBanNhap) "✅ Đã lưu bản nháp lên Fanpage! (${res.postId})"
                    else "✅ Đã đăng công khai lên Fanpage! (${res.postId})"
                    _uiState.update { it.copy(isPublishingFb = false, fbPublishStatus = status) }
                    _messages.tryEmit(status)
                }
                .onFailure { err ->
                    val msg = "❌ Lỗi đăng Facebook: ${err.message}"
                    _uiState.update { it.copy(isPublishingFb = false, fbPublishStatus = msg) }
                    _messages.tryEmit(msg)
                }
        }
    }

    // ==================== PHASE 5: BẢN ĐỒ KHU VỰC (DMX275 OPS SYNC) ====================

    fun refreshOpsSync() {
        viewModelScope.launch {
            _uiState.update { it.copy(isLoadingOps = true) }
            runCatching { api.fetchOpsSyncDmx275() }
                .onSuccess { ops ->
                    _uiState.update { it.copy(opsSyncData = ops, isLoadingOps = false) }
                }
                .onFailure { err ->
                    _uiState.update { it.copy(isLoadingOps = false) }
                    _messages.tryEmit("❌ ${err.message ?: "Không đồng bộ được Bản đồ khu vực."}")
                }
        }
        viewModelScope.launch {
            runCatching { api.fetchFlyerDrafts() }
                .onSuccess { res -> _uiState.update { it.copy(flyerDrafts = res.drafts) } }
        }
    }

    fun approveFlyerDraft(draftId: String) {
        viewModelScope.launch {
            runCatching { api.approveFlyerDraft(draftId) }
                .onSuccess {
                    _messages.tryEmit("✅ Đã duyệt & phát hành bản nháp tuyến tờ rơi!")
                    refreshOpsSync()
                }
                .onFailure { err -> _messages.tryEmit("❌ ${err.message}") }
        }
    }

    fun deleteFlyerDraft(draftId: String) {
        viewModelScope.launch {
            runCatching { api.deleteFlyerDraft(draftId) }
                .onSuccess {
                    _messages.tryEmit("Đã xóa bản nháp tuyến tờ rơi.")
                    refreshOpsSync()
                }
                .onFailure { err -> _messages.tryEmit("❌ ${err.message}") }
        }
    }

    // ==================== AREA MAP CENTER & COMPETITOR SCAN (1:1 iOS) ====================

    private fun persistAreaCache() {
        val st = _uiState.value
        localStore.saveAreaMapCache(
            AreaMapCacheData(
                centerLat = st.areaCenterLat,
                centerLng = st.areaCenterLng,
                centerName = st.areaCenterName,
                radiusMeters = st.areaRadiusMeters,
                scannedPois = st.areaScannedPois,
                lastScanTime = st.areaLastScanTime,
                sources = st.areaSources,
            )
        )
    }

    fun searchAreaAddress(query: String) {
        val clean = query.trim()
        if (clean.isEmpty()) {
            _uiState.update { it.copy(areaAddressResults = emptyList()) }
            return
        }
        viewModelScope.launch {
            _uiState.update { it.copy(isSearchingAreaAddress = true, areaScanStatus = "Đang tìm địa chỉ...") }
            val results = AreaScanService.searchAddress(clean)
            _uiState.update {
                it.copy(
                    areaAddressResults = results,
                    isSearchingAreaAddress = false,
                    areaScanStatus = if (results.isEmpty()) "Không tìm thấy địa chỉ phù hợp. Thử gõ tên đường, phường hoặc tọa độ lat, lng." else "Tìm thấy ${results.size} vị trí — chạm để đặt làm tâm quét.",
                )
            }
        }
    }

    fun clearAreaAddressResults() {
        _uiState.update { it.copy(areaAddressResults = emptyList()) }
    }

    fun setAreaCenter(lat: Double, lng: Double, name: String) {
        _uiState.update {
            it.copy(
                areaCenterLat = lat,
                areaCenterLng = lng,
                areaCenterName = name.ifBlank { "Tâm quét (Siêu thị)" },
                areaAddressResults = emptyList(),
                areaScanStatus = "Đã đặt tâm quét: ${name.ifBlank { "%.4f, %.4f".format(lat, lng) }}",
            )
        }
        persistAreaCache()
    }

    fun saveCurrentAreaStore(customName: String? = null) {
        val st = _uiState.value
        val name = customName?.trim().takeIf { !it.isNullOrBlank() } ?: st.areaCenterName
        val existingIdx = st.areaSavedStores.indexOfFirst {
            AreaScanService.haversineMeters(it.viDo, it.kinhDo, st.areaCenterLat, st.areaCenterLng) < 40.0
        }
        val nextList = if (existingIdx >= 0) {
            st.areaSavedStores.toMutableList().apply {
                this[existingIdx] = this[existingIdx].copy(ten = name, dangChon = true)
            }
        } else {
            st.areaSavedStores + DiaDiemSieuThiLuu(
                id = UUID.randomUUID().toString(),
                ten = name,
                viDo = st.areaCenterLat,
                kinhDo = st.areaCenterLng,
                dangChon = true,
            )
        }
        localStore.saveAreaSavedStores(nextList)
        _uiState.update { it.copy(areaSavedStores = nextList) }
        _messages.tryEmit("✅ Đã lưu siêu thị tâm: $name")
    }

    fun removeAreaSavedStore(id: String) {
        val next = _uiState.value.areaSavedStores.filterNot { it.id == id }
        localStore.saveAreaSavedStores(next)
        _uiState.update { it.copy(areaSavedStores = next) }
    }

    fun toggleSavedStoreSelected(id: String) {
        val next = _uiState.value.areaSavedStores.map {
            if (it.id == id) it.copy(dangChon = !it.dangChon) else it
        }
        localStore.saveAreaSavedStores(next)
        _uiState.update { it.copy(areaSavedStores = next) }
    }

    fun setAreaRadius(radiusMeters: Double) {
        val clamped = radiusMeters.coerceIn(300.0, 10000.0)
        _uiState.update { it.copy(areaRadiusMeters = clamped) }
        persistAreaCache()
    }

    fun scanAreaNow() {
        val st = _uiState.value
        if (st.isScanningArea) return
        val selectedStores = st.areaSavedStores.filter { it.dangChon }
        val centers = if (selectedStores.isNotEmpty()) {
            selectedStores.map { it.viDo to it.kinhDo }
        } else {
            listOf(st.areaCenterLat to st.areaCenterLng)
        }
        viewModelScope.launch {
            _uiState.update {
                it.copy(
                    isScanningArea = true,
                    areaScanStatus = if (centers.size > 1) "Đang quét ${centers.size} tâm siêu thị..." else "Đang quét đối thủ, ĐMX/TGDĐ, trường học & chợ...",
                )
            }
            val result = AreaScanService.scanAroundCenters(
                centers = centers,
                radiusMeters = st.areaRadiusMeters,
                excludeKeywords = st.areaExcludedKeywords,
                excludedItems = st.areaExcludedItems,
                googlePlacesApiKey = st.areaGooglePlacesKey,
            )
            val nowLabel = timeFmt.format(Date())
            val competitorCount = result.pois.count { it.loai == LoaiDiaDiemQuet.DOI_THU }
            val mwgCount = result.pois.count { it.loai == LoaiDiaDiemQuet.HE_THONG_MWG }
            val schoolCount = result.pois.count { it.loai == LoaiDiaDiemQuet.TRUONG_HOC }
            val marketCount = result.pois.count { it.loai == LoaiDiaDiemQuet.CHO }
            val srcNote = if (result.sources.isNotEmpty()) " [${result.sources.joinToString("+")}]" else ""
            val filterNote = if (result.excludedByFilterCount > 0) " • Lọc ${result.excludedByFilterCount}" else ""
            val statusMsg = if (result.pois.isEmpty()) {
                "Không quét được điểm nào (kiểm tra mạng hoặc nhập Google Places Key)."
            } else {
                "Xong $nowLabel: ${result.pois.size} điểm (ĐT $competitorCount • ĐMX $mwgCount • Trường $schoolCount • Chợ $marketCount$filterNote)$srcNote"
            }
            _uiState.update {
                it.copy(
                    isScanningArea = false,
                    areaScannedPois = result.pois,
                    areaSources = result.sources,
                    areaLastScanTime = nowLabel,
                    areaScanStatus = statusMsg,
                )
            }
            persistAreaCache()
            _messages.tryEmit(statusMsg)
        }
    }

    fun addExcludeKeyword(rawText: String) {
        val parts = rawText.split(",", ";", "\n").map { it.trim() }.filter { it.isNotEmpty() }
        if (parts.isEmpty()) return
        val cur = _uiState.value.areaExcludedKeywords.toMutableList()
        val seen = cur.map { AreaScanService.normalizeVi(it) }.toMutableSet()
        parts.forEach { p ->
            val norm = AreaScanService.normalizeVi(p)
            if (seen.add(norm)) cur.add(p)
        }
        localStore.saveAreaExcludedKeywords(cur)
        val filteredPois = _uiState.value.areaScannedPois.filterNot { poi ->
            poi.loai == LoaiDiaDiemQuet.DOI_THU && AreaScanService.isCompetitorExcluded(
                poi.ten, poi.diaChi, poi.id, poi.viDo, poi.kinhDo, cur, _uiState.value.areaExcludedItems
            )
        }
        _uiState.update { it.copy(areaExcludedKeywords = cur, areaScannedPois = filteredPois) }
        persistAreaCache()
    }

    fun removeExcludeKeyword(keyword: String) {
        val next = _uiState.value.areaExcludedKeywords.filterNot { it == keyword }
        localStore.saveAreaExcludedKeywords(next)
        _uiState.update { it.copy(areaExcludedKeywords = next) }
    }

    fun resetExcludeKeywords() {
        val defaults = listOf("điện cơ")
        localStore.saveAreaExcludedKeywords(defaults)
        _uiState.update { it.copy(areaExcludedKeywords = defaults) }
    }

    fun excludeCompetitor(poi: DiaDiemQuet) {
        val item = DoiThuBiLoaiTru(
            id = poi.id,
            ten = poi.ten,
            diaChi = poi.diaChi,
            viDo = poi.viDo,
            kinhDo = poi.kinhDo,
            khoangCachMet = poi.khoangCachMet,
            nguon = poi.nguon,
            ngayLoaiTru = ymdFmt.format(Date()),
        )
        val cur = _uiState.value.areaExcludedItems
        if (cur.any { it.id == item.id }) return
        val nextEx = cur + item
        localStore.saveAreaExcludedCompetitors(nextEx)
        val nextPois = _uiState.value.areaScannedPois.filterNot { it.id == poi.id }
        _uiState.update { it.copy(areaExcludedItems = nextEx, areaScannedPois = nextPois) }
        persistAreaCache()
        _messages.tryEmit("Đã loại trừ \"${poi.ten}\" khỏi danh sách đối thủ.")
    }

    fun saveAreaGooglePlacesKey(key: String) {
        val clean = key.trim()
        localStore.saveAreaGooglePlacesKey(clean)
        _uiState.update { it.copy(areaGooglePlacesKey = clean) }
        _messages.tryEmit(if (clean.isNotEmpty()) "✅ Đã lưu Google Places API Key." else "Đã xóa Google Places API Key.")
    }

    fun restoreExcludedCompetitor(item: DoiThuBiLoaiTru) {
        val nextEx = _uiState.value.areaExcludedItems.filterNot { it.id == item.id }
        localStore.saveAreaExcludedCompetitors(nextEx)
        val restored = DiaDiemQuet(
            id = item.id,
            ten = item.ten,
            diaChi = item.diaChi,
            loai = LoaiDiaDiemQuet.DOI_THU,
            viDo = item.viDo,
            kinhDo = item.kinhDo,
            khoangCachMet = item.khoangCachMet,
            nguon = item.nguon,
        )
        val nextPois = (_uiState.value.areaScannedPois + restored).sortedBy { it.khoangCachMet }
        _uiState.update { it.copy(areaExcludedItems = nextEx, areaScannedPois = nextPois) }
        persistAreaCache()
        _messages.tryEmit("Đã khôi phục \"${item.ten}\".")
    }

    private fun handleNetworkError(err: Throwable) {
        if (err is DmxApiException && err.httpStatus == 401) {
            localStore.clearSession()
            _uiState.update { it.copy(session = null, isSyncing = false, loginError = err.message) }
            return
        }
        val msg = err.message ?: "Mất kết nối máy chủ DMX (đang dùng dữ liệu offline)."
        _uiState.update { it.copy(isSyncing = false, syncError = msg) }
        _messages.tryEmit(msg)
    }
}
