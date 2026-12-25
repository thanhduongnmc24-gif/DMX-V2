package com.thanhduong.dmxhub

import android.graphics.Color as AndroidColor
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.DrawerValue
import androidx.compose.material3.ModalNavigationDrawer
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.rememberDrawerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.lifecycle.viewmodel.compose.viewModel
import com.thanhduong.dmxhub.domain.OrdersByAreaParser
import com.thanhduong.dmxhub.ui.components.IosSidebarDrawerContent
import com.thanhduong.dmxhub.ui.components.IosTopNavBar
import com.thanhduong.dmxhub.ui.screens.AdminScreen
import com.thanhduong.dmxhub.ui.screens.AdminUsersDialog
import com.thanhduong.dmxhub.ui.screens.AreaMapScreen
import com.thanhduong.dmxhub.ui.screens.ChangePasswordDialog
import com.thanhduong.dmxhub.ui.screens.CompetitionScreen
import com.thanhduong.dmxhub.ui.screens.InventoryScreen
import com.thanhduong.dmxhub.ui.screens.LineReportScreen
import com.thanhduong.dmxhub.ui.screens.LoginScreen
import com.thanhduong.dmxhub.ui.screens.MarketingScreen
import com.thanhduong.dmxhub.ui.screens.OrdersByAreaScreen
import com.thanhduong.dmxhub.ui.screens.OverviewScreen
import com.thanhduong.dmxhub.ui.screens.ProvinceVtbScreen
import com.thanhduong.dmxhub.ui.screens.ScanVpsDialog
import com.thanhduong.dmxhub.ui.screens.SettingsScreen
import com.thanhduong.dmxhub.ui.screens.StaffRosterDialog
import com.thanhduong.dmxhub.ui.screens.StaffScreen
import com.thanhduong.dmxhub.ui.state.DmxViewModel
import com.thanhduong.dmxhub.ui.state.IosMenuDestination
import com.thanhduong.dmxhub.ui.theme.DmxTheme
import com.thanhduong.dmxhub.ui.theme.LocalDmxColors
import kotlinx.coroutines.launch

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge(
            statusBarStyle = SystemBarStyle.light(AndroidColor.TRANSPARENT, AndroidColor.TRANSPARENT),
        )
        setContent {
            TongHopDmxRoot(
                onUpdateSystemBars = { darkNeon ->
                    enableEdgeToEdge(
                        statusBarStyle = if (darkNeon) {
                            SystemBarStyle.dark(AndroidColor.TRANSPARENT)
                        } else {
                            SystemBarStyle.light(AndroidColor.TRANSPARENT, AndroidColor.TRANSPARENT)
                        }
                    )
                }
            )
        }
    }
}

@Composable
private fun TongHopDmxRoot(
    onUpdateSystemBars: (Boolean) -> Unit,
    vm: DmxViewModel = viewModel(),
) {
    val state by vm.uiState.collectAsState()
    val snackbarHostState = remember { SnackbarHostState() }
    val drawerState = rememberDrawerState(DrawerValue.Closed)
    val scope = rememberCoroutineScope()

    var showScanVpsDialog by remember { mutableStateOf(false) }
    var showStaffRosterDialog by remember { mutableStateOf(false) }
    var showChangePasswordDialog by remember { mutableStateOf(false) }
    var showAdminUsersDialog by remember { mutableStateOf(false) }

    LaunchedEffect(state.darkNeon) {
        onUpdateSystemBars(state.darkNeon)
    }

    LaunchedEffect(Unit) {
        vm.messages.collect { msg ->
            snackbarHostState.showSnackbar(msg)
        }
    }

    DmxTheme(darkNeon = state.darkNeon) {
        val c = LocalDmxColors.current
        if (state.session == null) {
            LoginScreen(
                isLoading = state.isLoggingIn,
                errorMessage = state.loginError,
                onLogin = vm::login,
            )
        } else {
            ModalNavigationDrawer(
                drawerState = drawerState,
                drawerContent = {
                    IosSidebarDrawerContent(
                        session = state.session,
                        stores = state.stores,
                        activeStore = state.activeStore,
                        activeMenu = state.activeMenu,
                        onSelectStore = { sid ->
                            vm.selectStore(sid)
                            scope.launch { drawerState.close() }
                        },
                        onSelectMenu = { dest ->
                            vm.selectMenu(dest)
                            scope.launch { drawerState.close() }
                        },
                        onLogout = {
                            scope.launch { drawerState.close() }
                            vm.logout()
                        },
                    )
                },
            ) {
                Scaffold(
                    containerColor = c.bg,
                    snackbarHost = { SnackbarHost(snackbarHostState) },
                    topBar = {
                        IosTopNavBar(
                            activeMenu = state.activeMenu,
                            availableDates = state.availableDates,
                            selectedDate = state.selectedDate,
                            isSyncing = state.isSyncing,
                            onOpenDrawer = { scope.launch { drawerState.open() } },
                            onSelectDate = vm::setSelectedDate,
                            onOpenScanVps = { showScanVpsDialog = true },
                            onSync = vm::syncNow,
                            onCopyReport = { vm.copyToClipboard("tổng quan", state.buildShiftTextReport()) },
                            onExportPng = {
                                when {
                                    state.activeMenu == IosMenuDestination.THI_DUA_TINH -> vm.exportVtbPng()
                                    state.activeMenu == IosMenuDestination.NHAN_VIEN && state.staffModeTab == 2 -> {
                                        state.activeEventReport?.let(vm::exportEventPng) ?: vm.exportCompetitionPng()
                                    }
                                    state.activeMenu == IosMenuDestination.TON_KHO -> {
                                        val cache = if (state.inventorySource == "sheet") state.inventorySheetCache else state.inventoryExcelCache
                                        val rows = cache?.cacDong.orEmpty()
                                        if (rows.isNotEmpty()) {
                                            vm.exportInventoryPng(rows.take(60), "Tất cả nhóm", "Tất cả TT", state.inventoryStoreFilter)
                                        } else {
                                            vm.exportCompetitionPng()
                                        }
                                    }
                                    state.activeMenu == IosMenuDestination.DON_HANG_XA -> {
                                        val data = state.ordersData
                                        if (data != null && data.cacDonHang.isNotEmpty()) {
                                            val communes = OrdersByAreaParser.aggregateByCommune(data.cacDonHang.filterNot { it.daHuy })
                                            vm.exportOrdersPng(data.tieuDeBaoCao.ifBlank { "Đơn hàng theo Xã" }, "Tất cả ngành hàng", communes, data.coCotDonGia)
                                        } else {
                                            vm.exportCompetitionPng()
                                        }
                                    }
                                    else -> vm.exportCompetitionPng()
                                }
                            },
                        )
                    },
                ) { innerPadding ->
                    Box(
                        modifier = Modifier
                            .fillMaxSize()
                            .padding(innerPadding),
                    ) {
                        when (state.activeMenu) {
                            IosMenuDestination.TONG_QUAN -> OverviewScreen(
                                state = state,
                                onSelectOverviewTab = vm::setOverviewTab,
                                onToggleRealtime = vm::setRealtime,
                                onSelectShiftSlot = vm::setShiftSlot,
                                onSelectAiSubTab = vm::setAiSubTab,
                                onRequestAiAnalysis = vm::requestNewAiAnalysis,
                                onCopyText = vm::copyToClipboard,
                                onOpenCompetition = { vm.selectMenu(IosMenuDestination.DO_SO_XEM_SO) },
                                onOpenStaff = { vm.selectMenu(IosMenuDestination.NHAN_VIEN) },
                            )
                            IosMenuDestination.DO_SO_XEM_SO -> CompetitionScreen(
                                state = state,
                                onSelectSubTab = vm::setViewNumbersTab,
                                onSetFilter = vm::setCompFilter,
                                onSetSort = vm::setCompSort,
                                onToggleGrouped = vm::toggleGrouped,
                                onSelectDate = vm::setSelectedDate,
                                computeBreakdown = vm::computeBreakdownFor,
                                onExportSubjectPng = vm::exportSubjectStaffPng,
                                onSaveCompetitionConfig = vm::saveCompetitionConfig,
                                onClearDayData = vm::clearDayData,
                            )
                            IosMenuDestination.NHAN_VIEN -> StaffScreen(
                                state = state,
                                onSetModeTab = vm::setStaffModeTab,
                                onSetSort = vm::setStaffSort,
                                onExportEmployeePng = vm::exportEmployeeHealthPng,
                                onSelectEvent = vm::selectEvent,
                                onCreateEvent = vm::createEvent,
                                onDeleteEvent = vm::deleteEvent,
                                onExportEventPng = vm::exportEventPng,
                                onOpenRosterManager = { showStaffRosterDialog = true },
                            )
                            IosMenuDestination.TON_KHO -> InventoryScreen(
                                state = state,
                                onSetSource = vm::setInventorySource,
                                onSaveStoreFilter = vm::saveInventoryStoreFilter,
                                onImportExcelBytes = vm::importInventoryExcelBytes,
                                onImportGoogleSheet = vm::importInventoryGoogleSheet,
                                onExportPng = vm::exportInventoryPng,
                            )
                            IosMenuDestination.THI_DUA_TINH -> ProvinceVtbScreen(
                                state = state,
                                onSetMode = vm::setVtbMode,
                                onSelectProvince = vm::selectVtbProvince,
                                onImportExcelBytes = vm::importVtbExcelBytes,
                                onImportGoogleSheet = vm::importVtbGoogleSheet,
                                onExportPng = vm::exportVtbPng,
                            )
                            IosMenuDestination.DON_HANG_XA -> OrdersByAreaScreen(
                                state = state,
                                onImportExcelBytes = vm::importOrdersExcelBytes,
                                onImportGoogleSheet = vm::importOrdersGoogleSheet,
                                onExportPng = vm::exportOrdersPng,
                            )
                            IosMenuDestination.GUI_BAO_CAO -> LineReportScreen(
                                state = state,
                                onRefreshConfig = vm::refreshLineConfig,
                                onGenerateGroupCode = vm::generateLineGroupCode,
                                onLinkPersonalCode = vm::linkPersonalLine,
                                onCopyText = vm::copyToClipboard,
                                onSaveSchedule = vm::saveLineSchedule,
                                onToggleSchedule = vm::toggleLineSchedule,
                                onDeleteSchedule = vm::deleteLineSchedule,
                            )
                            IosMenuDestination.TRUYEN_THONG -> MarketingScreen(
                                state = state,
                                onGeneratePosts = vm::generateMarketingPosts,
                                onCopyText = vm::copyToClipboard,
                                onLoadMessengerPages = vm::loadMessengerPages,
                                onSaveMessengerPage = vm::saveMessengerPage,
                                onDeleteMessengerPage = vm::deleteMessengerPage,
                                onTestMessengerReply = vm::testMessengerReply,
                                onControlThread = vm::controlMessengerThread,
                                onPublishFacebook = vm::publishFacebookPost,
                            )
                            IosMenuDestination.BAN_DO_KHU_VUC -> AreaMapScreen(
                                state = state,
                                onRefreshOps = vm::refreshOpsSync,
                                onApproveDraft = vm::approveFlyerDraft,
                                onDeleteDraft = vm::deleteFlyerDraft,
                                onSearchAddress = vm::searchAreaAddress,
                                onClearAddressResults = vm::clearAreaAddressResults,
                                onSetCenter = vm::setAreaCenter,
                                onSaveCurrentStore = vm::saveCurrentAreaStore,
                                onRemoveSavedStore = vm::removeAreaSavedStore,
                                onToggleSavedStore = vm::toggleSavedStoreSelected,
                                onSetRadius = vm::setAreaRadius,
                                onScanArea = vm::scanAreaNow,
                                onAddExcludeKeyword = vm::addExcludeKeyword,
                                onRemoveExcludeKeyword = vm::removeExcludeKeyword,
                                onResetExcludeKeywords = vm::resetExcludeKeywords,
                                onExcludeCompetitor = vm::excludeCompetitor,
                                onRestoreExcludedCompetitor = vm::restoreExcludedCompetitor,
                                onSaveGooglePlacesKey = vm::saveAreaGooglePlacesKey,
                            )
                            IosMenuDestination.CAI_DAT -> SettingsScreen(
                                state = state,
                                onSelectStore = vm::selectStore,
                                onToggleDarkNeon = vm::setDarkNeon,
                                onToggleAllowGroupSk = vm::setAllowGroupSkReport,
                                onSaveGeminiKeys = vm::saveGeminiApiKeys,
                                onOpenStaffRoster = { showStaffRosterDialog = true },
                                onOpenChangePassword = { showChangePasswordDialog = true },
                                onOpenAdminUsers = { vm.selectMenu(IosMenuDestination.QUAN_TRI) },
                                onSyncNow = vm::syncNow,
                                onClearCache = vm::clearLocalCache,
                                onLogout = vm::logout,
                            )
                            IosMenuDestination.QUAN_TRI -> AdminScreen(
                                state = state,
                                onLoadUsers = vm::loadAdminUsers,
                                onCreateUser = vm::adminCreateUser,
                                onTogglePermission = vm::adminTogglePermission,
                                onResetPassword = vm::adminResetUserPassword,
                                onDeleteUser = vm::adminDeleteUser,
                                onSendPushBroadcast = vm::sendPushBroadcast,
                            )
                        }
                    }
                }
            }

            if (showScanVpsDialog) {
                ScanVpsDialog(
                    state = state,
                    onDismiss = { showScanVpsDialog = false },
                    onStartUploadAndScan = vm::startVpsOriginalScan,
                    onCheckResultNow = vm::checkUnreadVpsScanNow,
                )
            }

            if (showStaffRosterDialog) {
                StaffRosterDialog(
                    initialRoster = state.settings.danhSachNhanVien,
                    onDismiss = { showStaffRosterDialog = false },
                    onSave = { newList ->
                        showStaffRosterDialog = false
                        vm.saveStaffRoster(newList)
                    },
                )
            }

            if (showChangePasswordDialog) {
                ChangePasswordDialog(
                    onDismiss = { showChangePasswordDialog = false },
                    onConfirm = { newPw ->
                        showChangePasswordDialog = false
                        vm.changeMyPassword(newPw)
                    },
                )
            }

            if (showAdminUsersDialog) {
                AdminUsersDialog(
                    users = state.adminUsers,
                    isLoading = state.isLoadingAdminUsers,
                    onLoad = vm::loadAdminUsers,
                    onCreateUser = vm::adminCreateUser,
                    onTogglePermission = vm::adminTogglePermission,
                    onResetPassword = vm::adminResetUserPassword,
                    onDeleteUser = vm::adminDeleteUser,
                    onDismiss = { showAdminUsersDialog = false },
                )
            }
        }
    }
}
