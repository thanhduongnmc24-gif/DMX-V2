package com.thanhduong.dmxhub.ui.components

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Logout
import androidx.compose.material.icons.automirrored.rounded.Send
import androidx.compose.material.icons.rounded.AdminPanelSettings
import androidx.compose.material.icons.rounded.Assessment
import androidx.compose.material.icons.rounded.CalendarToday
import androidx.compose.material.icons.rounded.CameraAlt
import androidx.compose.material.icons.rounded.Campaign
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.Groups
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.Inventory2
import androidx.compose.material.icons.rounded.IosShare
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.LocationOn
import androidx.compose.material.icons.rounded.Map
import androidx.compose.material.icons.rounded.Menu
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material.icons.rounded.Sync
import androidx.compose.material.icons.rounded.TableChart
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.text.PlatformTextStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.thanhduong.dmxhub.BuildConfig
import com.thanhduong.dmxhub.data.model.PhienDangNhapDMX
import com.thanhduong.dmxhub.data.model.SieuThiDMX
import com.thanhduong.dmxhub.domain.CompetitionBoardResult
import com.thanhduong.dmxhub.domain.DmxCalculator
import com.thanhduong.dmxhub.domain.RevenueOverview
import com.thanhduong.dmxhub.ui.state.IosMenuDestination
import com.thanhduong.dmxhub.ui.state.canAccessMenu
import com.thanhduong.dmxhub.ui.theme.LocalDmxColors

/**
 * Exact replica of iOS ManHinhChinh top navigation bar (khungThanhDieuHuong):
 * [ ☰ Menu ] [ 📅 20/12/2026 ] [Copy]   <spacer>   [Sync] [⬆ Export]
 */
@Composable
fun IosTopNavBar(
    activeMenu: IosMenuDestination,
    availableDates: List<String>,
    selectedDate: String,
    isSyncing: Boolean,
    onOpenDrawer: () -> Unit,
    onSelectDate: (String) -> Unit,
    onOpenScanVps: () -> Unit,
    onSync: () -> Unit,
    onCopyReport: () -> Unit,
    onExportPng: () -> Unit,
) {
    val c = LocalDmxColors.current
    var showDateMenu by remember { mutableStateOf(false) }

    val topBgModifier = if (c.isDark) {
        Modifier.background(
            Brush.horizontalGradient(
                listOf(Color(0xFF5D1B6A), Color(0xFF2B206D), Color(0xFF162166))
            )
        )
    } else {
        Modifier.background(c.topBarBg)
    }

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .then(topBgModifier)
            .statusBarsPadding()
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 8.dp, vertical = 6.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            // [☰ Menu] Royal Blue pill with Yellow hamburger icon (exact iOS nutMoMenu)
            Surface(
                shape = RoundedCornerShape(9.dp),
                color = c.primary,
                modifier = Modifier
                    .height(32.dp)
                    .clip(RoundedCornerShape(9.dp))
                    .clickable(onClick = onOpenDrawer),
            ) {
                Row(
                    modifier = Modifier.padding(horizontal = 10.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(
                        imageVector = Icons.Rounded.Menu,
                        contentDescription = "Menu",
                        tint = c.accentYellow,
                        modifier = Modifier.size(16.dp),
                    )
                    Spacer(Modifier.width(4.dp))
                    Text(
                        text = "Menu",
                        color = Color.White,
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.Bold,
                    )
                }
            }

            // [📅 20/12/2026] White bordered date button (exact iOS nutNgay)
            Box {
                Surface(
                    shape = RoundedCornerShape(8.dp),
                    color = c.surface,
                    border = BorderStroke(1.dp, c.borderStrong),
                    modifier = Modifier
                        .height(32.dp)
                        .clip(RoundedCornerShape(8.dp))
                        .clickable(enabled = availableDates.isNotEmpty()) { showDateMenu = true },
                ) {
                    Row(
                        modifier = Modifier.padding(horizontal = 9.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.CalendarToday,
                            contentDescription = null,
                            tint = c.primary,
                            modifier = Modifier.size(13.dp),
                        )
                        Spacer(Modifier.width(5.dp))
                        Text(
                            text = formatVnDate(selectedDate),
                            color = c.text,
                            fontSize = 12.sp,
                            fontWeight = FontWeight.Bold,
                        )
                    }
                }
                DropdownMenu(
                    expanded = showDateMenu,
                    onDismissRequest = { showDateMenu = false },
                ) {
                    availableDates.take(31).forEach { ymd ->
                        DropdownMenuItem(
                            text = {
                                Text(
                                    text = "Ngày ${formatVnDate(ymd)}",
                                    fontWeight = if (ymd == selectedDate) FontWeight.Bold else FontWeight.Normal,
                                    color = if (ymd == selectedDate) c.primary else c.title,
                                )
                            },
                            onClick = {
                                showDateMenu = false
                                onSelectDate(ymd)
                            }
                        )
                    }
                }
            }

            // Copy button on Tổng quan (exact iOS nutCopyTongQuanNav)
            if (activeMenu == IosMenuDestination.TONG_QUAN) {
                Surface(
                    shape = RoundedCornerShape(8.dp),
                    color = c.surface,
                    border = BorderStroke(1.dp, c.borderStrong),
                    modifier = Modifier
                        .size(32.dp)
                        .clip(RoundedCornerShape(8.dp))
                        .clickable(onClick = onCopyReport),
                ) {
                    Box(contentAlignment = Alignment.Center) {
                        Icon(
                            imageVector = Icons.Rounded.ContentCopy,
                            contentDescription = "Sao chép",
                            tint = c.primaryDark,
                            modifier = Modifier.size(16.dp),
                        )
                    }
                }
            }

            Spacer(Modifier.weight(1f))

            // Right: Blue VPS Original Scan Camera button (exact iOS nutNhapTatCa)
            Surface(
                shape = RoundedCornerShape(8.dp),
                color = c.primary,
                border = BorderStroke(1.dp, c.primaryDark),
                modifier = Modifier
                    .size(32.dp)
                    .clip(RoundedCornerShape(8.dp))
                    .clickable(onClick = onOpenScanVps),
            ) {
                Box(contentAlignment = Alignment.Center) {
                    Icon(
                        imageVector = Icons.Rounded.CameraAlt,
                        contentDescription = "Quét ảnh AI VPS",
                        tint = Color.White,
                        modifier = Modifier.size(17.dp),
                    )
                }
            }

            // Right: Sync button (white bordered 32dp)
            Surface(
                shape = RoundedCornerShape(8.dp),
                color = c.surface,
                border = BorderStroke(1.dp, c.borderStrong),
                modifier = Modifier
                    .size(32.dp)
                    .clip(RoundedCornerShape(8.dp))
                    .clickable(onClick = onSync),
            ) {
                Box(contentAlignment = Alignment.Center) {
                    if (isSyncing) {
                        CircularProgressIndicator(
                            modifier = Modifier.size(15.dp),
                            strokeWidth = 2.dp,
                            color = c.primary,
                        )
                    } else {
                        Icon(
                            imageVector = Icons.Rounded.Sync,
                            contentDescription = "Đồng bộ",
                            tint = c.primaryDark,
                            modifier = Modifier.size(17.dp),
                        )
                    }
                }
            }

            // Right: Yellow Export/Share button (exact iOS nutXuatNav)
            Surface(
                shape = RoundedCornerShape(8.dp),
                color = c.accentYellow,
                border = BorderStroke(1.dp, c.accentYellowDark),
                modifier = Modifier
                    .size(32.dp)
                    .clip(RoundedCornerShape(8.dp))
                    .clickable(onClick = onExportPng),
            ) {
                Box(contentAlignment = Alignment.Center) {
                    Icon(
                        imageVector = Icons.Rounded.IosShare,
                        contentDescription = "Xuất ảnh",
                        tint = c.onYellow,
                        modifier = Modifier.size(16.dp),
                    )
                }
            }
        }

        // Bottom hairline (yellow accent in dark neon, crisp border in light mode)
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(if (c.isDark) 2.dp else 1.dp)
                .background(if (c.isDark) c.accentYellow else c.border)
        )
    }
}

/**
 * Exact replica of iOS MenuDieuHuongBenTraiView (286dp slide-out drawer).
 */
@Composable
fun IosSidebarDrawerContent(
    session: PhienDangNhapDMX?,
    stores: List<SieuThiDMX>,
    activeStore: SieuThiDMX?,
    activeMenu: IosMenuDestination,
    onSelectStore: (String) -> Unit,
    onSelectMenu: (IosMenuDestination) -> Unit,
    onLogout: () -> Unit,
) {
    val c = LocalDmxColors.current
    var showStoreDropdown by remember { mutableStateOf(false) }

    Column(
        modifier = Modifier
            .width(286.dp)
            .fillMaxHeight()
            .background(c.sidebarBg)
    ) {
        // Blue Drawer Header (exact khungDau + 4dp yellow accent bottom strip)
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .background(c.primary)
                .statusBarsPadding()
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(start = 18.dp, end = 16.dp, top = 14.dp, bottom = 14.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Text(
                    text = (session?.tenDangNhap ?: "DMX").uppercase(),
                    color = Color.White,
                    fontSize = 18.sp,
                    fontWeight = FontWeight.Black,
                )

                // Store quick switcher inside blue header (exact nutChonSieuThiNhanh)
                if (stores.isNotEmpty()) {
                    Box {
                        Surface(
                            shape = RoundedCornerShape(8.dp),
                            color = Color.White.copy(alpha = 0.18f),
                            border = BorderStroke(1.dp, Color.White.copy(alpha = 0.34f)),
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(8.dp))
                                .clickable { showStoreDropdown = true },
                        ) {
                            Row(
                                modifier = Modifier.padding(horizontal = 10.dp, vertical = 8.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Text(
                                    text = "🏬 ${activeStore?.displayLabel ?: "Chọn siêu thị"}",
                                    color = Color.White,
                                    fontSize = 12.sp,
                                    fontWeight = FontWeight.Bold,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                    modifier = Modifier.weight(1f),
                                )
                                Icon(
                                    imageVector = Icons.Rounded.KeyboardArrowDown,
                                    contentDescription = null,
                                    tint = Color.White,
                                    modifier = Modifier.size(16.dp),
                                )
                            }
                        }
                        DropdownMenu(
                            expanded = showStoreDropdown,
                            onDismissRequest = { showStoreDropdown = false },
                        ) {
                            stores.forEach { st ->
                                DropdownMenuItem(
                                    text = {
                                        Text(
                                            text = st.displayLabel,
                                            fontWeight = if (st.id == activeStore?.id) FontWeight.Bold else FontWeight.Normal,
                                            color = if (st.id == activeStore?.id) c.primary else c.title,
                                        )
                                    },
                                    onClick = {
                                        showStoreDropdown = false
                                        onSelectStore(st.id)
                                    }
                                )
                            }
                        }
                    }
                }
            }
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(4.dp)
                    .background(c.accentYellow)
            )
        }

        // Scrollable Menu List (exact MucMenuChinh order)
        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(2.dp),
        ) {
            IosMenuDestination.entries.forEach { item ->
                if (!canAccessMenu(session, item)) return@forEach
                val selected = item == activeMenu
                val icon: ImageVector = when (item) {
                    IosMenuDestination.TONG_QUAN -> Icons.Rounded.Home
                    IosMenuDestination.DO_SO_XEM_SO -> Icons.Rounded.TableChart
                    IosMenuDestination.NHAN_VIEN -> Icons.Rounded.Groups
                    IosMenuDestination.TON_KHO -> Icons.Rounded.Inventory2
                    IosMenuDestination.THI_DUA_TINH -> Icons.Rounded.Assessment
                    IosMenuDestination.DON_HANG_XA -> Icons.Rounded.LocationOn
                    IosMenuDestination.GUI_BAO_CAO -> Icons.AutoMirrored.Rounded.Send
                    IosMenuDestination.TRUYEN_THONG -> Icons.Rounded.Campaign
                    IosMenuDestination.BAN_DO_KHU_VUC -> Icons.Rounded.Map
                    IosMenuDestination.CAI_DAT -> Icons.Rounded.Settings
                    IosMenuDestination.QUAN_TRI -> Icons.Rounded.AdminPanelSettings
                }
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 8.dp)
                        .clip(RoundedCornerShape(10.dp))
                        .background(if (selected) c.sidebarActiveBg else Color.Transparent)
                        .clickable { onSelectMenu(item) }
                        .padding(horizontal = 12.dp, vertical = 12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    if (selected) {
                        Box(
                            modifier = Modifier
                                .width(4.dp)
                                .height(20.dp)
                                .clip(RoundedCornerShape(2.dp))
                                .background(c.primary)
                        )
                        Spacer(Modifier.width(10.dp))
                    }
                    Icon(
                        imageVector = icon,
                        contentDescription = null,
                        tint = if (selected) c.primary else if (item.phaseReady) c.subtext else c.muted.copy(alpha = 0.6f),
                        modifier = Modifier.size(20.dp),
                    )
                    Spacer(Modifier.width(12.dp))
                    Text(
                        text = item.title,
                        color = if (selected) c.primary else if (item.phaseReady) c.text else c.muted,
                        fontSize = 14.5.sp,
                        fontWeight = if (selected) FontWeight.ExtraBold else FontWeight.SemiBold,
                        modifier = Modifier.weight(1f),
                    )
                    if (!item.phaseReady) {
                        Text(
                            text = "P3",
                            color = c.muted,
                            fontSize = 10.sp,
                            fontWeight = FontWeight.Bold,
                        )
                    }
                }
            }
        }

        // Pinned Drawer Footer (Version + soft-red Đăng xuất button)
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
                .padding(horizontal = 14.dp, vertical = 10.dp),
            verticalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            HorizontalDivider(color = c.border)
            Text(
                text = "Phiên bản ${BuildConfig.VERSION_NAME} (Native Android)",
                color = c.muted,
                fontSize = 11.5.sp,
                fontWeight = FontWeight.SemiBold,
                modifier = Modifier.padding(horizontal = 4.dp),
            )
            Surface(
                shape = RoundedCornerShape(10.dp),
                color = c.dangerBg,
                border = BorderStroke(1.dp, c.dangerBar.copy(alpha = 0.35f)),
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(10.dp))
                    .clickable(onClick = onLogout),
            ) {
                Row(
                    modifier = Modifier.padding(vertical = 11.dp, horizontal = 14.dp),
                    horizontalArrangement = Arrangement.Center,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(
                        imageVector = Icons.AutoMirrored.Rounded.Logout,
                        contentDescription = null,
                        tint = c.danger,
                        modifier = Modifier.size(17.dp),
                    )
                    Spacer(Modifier.width(8.dp))
                    Text(
                        text = "Đăng xuất",
                        color = c.danger,
                        fontSize = 14.5.sp,
                        fontWeight = FontWeight.Bold,
                    )
                }
            }
        }
    }
}

/**
 * Exact replica of iOS CumChiSoChinhView (7 cards in 2 rows: 3 top cards + 4 bottom cards).
 * Card 1 (DT QUY ĐỔI) = Green Gradient, Card 2 (% HT QĐ DỰ KIẾN) = Indigo Gradient,
 * Cards 3..7 = Crisp white cards with 3.5dp left color bar + soft top title strip + horizontal divider!
 */
@Composable
fun IosCumChiSoChinhGrid(
    overview: RevenueOverview,
    board: CompetitionBoardResult,
    isRealtime: Boolean,
    modifier: Modifier = Modifier,
) {
    val c = LocalDmxColors.current
    val mainPct = if (isRealtime) overview.ptHTQD else overview.ptDuKienQD
    val compRatio = if (board.tongMonCoTarget > 0) (board.soMonDat * 100.0 / board.tongMonCoTarget) else 0.0

    Column(
        modifier = modifier.fillMaxWidth(),
        verticalArrangement = Arrangement.spacedBy(5.dp),
    ) {
        // Row 1: 3 Cards
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(5.dp),
        ) {
            IosMetricCard(
                title = "🎯 DT QUY ĐỔI",
                value = DmxCalculator.fmtNum(overview.dtQD),
                subtext = "TARGET: ${DmxCalculator.fmtNum(overview.targetQD)}",
                startColor = Color(0xFF16A34A),
                endColor = Color(0xFF056E47),
                isGradientHero = !c.isDark,
                modifier = Modifier.weight(1f),
            )
            IosMetricCard(
                title = if (isRealtime) "📈 % HT NGÀY" else "📈 % HT QĐ DỰ KIẾN",
                value = DmxCalculator.fmtPct(mainPct, 2),
                subtext = if (isRealtime) "DT THỰC: ${DmxCalculator.fmtNum(overview.dtThuc)}" else "DTQĐ DK: ${DmxCalculator.fmtNum(overview.duKienQD)}",
                startColor = Color(0xFF4F46E5),
                endColor = Color(0xFF312E81),
                isGradientHero = !c.isDark,
                modifier = Modifier.weight(1f),
            )
            IosMetricCard(
                title = "🏆 THI ĐUA HOÀN THÀNH",
                value = "${board.soMonDat}/${board.tongMonCoTarget}",
                subtext = "TỶ LỆ: ${DmxCalculator.fmtPct(compRatio, 0)}",
                startColor = c.successBar,
                endColor = c.success,
                isGradientHero = false,
                forceValueColor = c.success,
                modifier = Modifier.weight(1f),
            )
        }

        // Row 2: 4 Cards
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(5.dp),
        ) {
            IosMetricCard(
                title = "💳 % TRẢ GÓP",
                value = DmxCalculator.fmtPct(overview.phanTramTraGop, 1),
                subtext = "DT: ${DmxCalculator.fmtNum(overview.doanhThuTraGop)}",
                startColor = c.warningBar,
                endColor = c.warning,
                isGradientHero = false,
                modifier = Modifier.weight(1f),
            )
            IosMetricCard(
                title = "👥 LƯỢT KHÁCH",
                value = DmxCalculator.fmtNum(overview.luotKhach, 0),
                subtext = "BILL: ${DmxCalculator.fmtNum(overview.soBill, 0)}",
                startColor = c.cyanBlue,
                endColor = c.text,
                isGradientHero = false,
                modifier = Modifier.weight(1f),
            )
            IosMetricCard(
                title = "🔄 % QUY ĐỔI",
                value = DmxCalculator.fmtPct(overview.phanTramQuyDoi, 1),
                subtext = "THỰC: ${DmxCalculator.fmtNum(overview.dtThuc)}",
                startColor = c.accentYellowDark,
                endColor = c.warning,
                isGradientHero = false,
                modifier = Modifier.weight(1f),
            )
            val tg = overview.tangGiamCungKy
            val tgTxt = if (overview.coTangGiam) "${if (tg >= 0) "+" else ""}${DmxCalculator.fmtPct(tg, 1)}" else "--"
            IosMetricCard(
                title = "📈 TĂNG/GIẢM",
                value = tgTxt,
                subtext = "TB3T: ${DmxCalculator.fmtNum(overview.tb3Thang)}",
                startColor = c.indigo,
                endColor = c.text,
                isGradientHero = false,
                forceValueColor = if (!overview.coTangGiam) c.muted else if (tg >= 0) c.success else c.danger,
                modifier = Modifier.weight(1f),
            )
        }
    }
}

@Composable
private fun IosMetricCard(
    title: String,
    value: String,
    subtext: String,
    startColor: Color,
    endColor: Color,
    isGradientHero: Boolean,
    forceValueColor: Color? = null,
    modifier: Modifier = Modifier,
) {
    val c = LocalDmxColors.current
    val shape = RoundedCornerShape(10.dp)
    val borderColor = if (isGradientHero) startColor.copy(alpha = 0.55f) else c.border

    Surface(
        shape = shape,
        color = if (isGradientHero) Color.Transparent else c.surface,
        border = BorderStroke(1.dp, borderColor),
        modifier = modifier.height(86.dp),
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .then(
                    if (isGradientHero) {
                        Modifier.background(Brush.linearGradient(listOf(startColor, endColor)))
                    } else Modifier
                )
        ) {
            // Left 3.5dp accent vertical stripe (exact iOS vachTrai)
            Box(
                modifier = Modifier
                    .width(3.5.dp)
                    .fillMaxHeight()
                    .background(if (isGradientHero) Color.White.copy(alpha = 0.72f) else startColor)
            )

            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(start = 3.5.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                // Top title tint band (exact iOS nenDauThe)
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .background(
                            if (isGradientHero) Color.White.copy(alpha = 0.14f)
                            else startColor.copy(alpha = if (c.isDark) 0.16f else 0.14f)
                        )
                        .padding(horizontal = 3.dp, vertical = 5.dp),
                    contentAlignment = Alignment.Center,
                ) {
                    Text(
                        text = title,
                        color = if (isGradientHero) Color.White.copy(alpha = 0.95f) else c.subtext,
                        style = TextStyle(
                            fontSize = 8.5.sp,
                            lineHeight = 10.sp,
                            fontWeight = FontWeight.Bold,
                            platformStyle = PlatformTextStyle(includeFontPadding = false),
                        ),
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        textAlign = TextAlign.Center,
                    )
                }

                // Centered heavy main value
                Box(
                    modifier = Modifier
                        .weight(1f)
                        .fillMaxWidth()
                        .padding(horizontal = 3.dp),
                    contentAlignment = Alignment.Center,
                ) {
                    Text(
                        text = value,
                        color = when {
                            isGradientHero -> Color.White
                            forceValueColor != null -> forceValueColor
                            else -> c.title
                        },
                        style = TextStyle(
                            fontSize = 14.sp,
                            lineHeight = 16.sp,
                            fontWeight = FontWeight.Black,
                            platformStyle = PlatformTextStyle(includeFontPadding = false),
                        ),
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        textAlign = TextAlign.Center,
                    )
                }

                // Exact iOS thin divider line (vachKe)
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 6.dp)
                        .height(1.dp)
                        .background(if (isGradientHero) Color.White.copy(alpha = 0.28f) else c.border)
                )

                // Bottom subtext (TARGET / BILL / DT)
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 3.dp, vertical = 5.dp),
                    contentAlignment = Alignment.Center,
                ) {
                    Text(
                        text = subtext,
                        color = if (isGradientHero) Color.White.copy(alpha = 0.88f) else c.muted,
                        style = TextStyle(
                            fontSize = 8.sp,
                            lineHeight = 10.sp,
                            fontWeight = FontWeight.Bold,
                            platformStyle = PlatformTextStyle(includeFontPadding = false),
                        ),
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        textAlign = TextAlign.Center,
                    )
                }
            }
        }
    }
}

/** Exact iOS UISegmentedControl look (blue active pill, soft headerSubtle container) */
@Composable
fun IosSegmentedControl(
    labels: List<String>,
    selectedIndex: Int,
    onSelect: (Int) -> Unit,
    modifier: Modifier = Modifier,
) {
    val c = LocalDmxColors.current
    Surface(
        shape = RoundedCornerShape(9.dp),
        color = c.headerSubtle,
        border = BorderStroke(1.dp, c.border),
        modifier = modifier.fillMaxWidth(),
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(3.dp),
            horizontalArrangement = Arrangement.spacedBy(3.dp),
        ) {
            labels.forEachIndexed { idx, label ->
                val selected = idx == selectedIndex
                Surface(
                    shape = RoundedCornerShape(7.dp),
                    color = if (selected) c.primary else Color.Transparent,
                    modifier = Modifier
                        .weight(1f)
                        .clip(RoundedCornerShape(7.dp))
                        .clickable { onSelect(idx) },
                ) {
                    Box(
                        modifier = Modifier.padding(vertical = 7.dp, horizontal = 4.dp),
                        contentAlignment = Alignment.Center,
                    ) {
                        Text(
                            text = label,
                            color = if (selected) Color.White else c.text,
                            fontSize = 12.sp,
                            fontWeight = if (selected) FontWeight.ExtraBold else FontWeight.Bold,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                    }
                }
            }
        }
    }
}

@Composable
fun StatusPill(
    text: String,
    bg: Color,
    fg: Color,
    modifier: Modifier = Modifier,
) {
    Surface(
        shape = RoundedCornerShape(8.dp),
        color = bg,
        modifier = modifier,
    ) {
        Text(
            text = text,
            color = fg,
            fontSize = 11.5.sp,
            fontWeight = FontWeight.ExtraBold,
            maxLines = 1,
            modifier = Modifier.padding(horizontal = 7.dp, vertical = 3.dp),
        )
    }
}

fun formatVnDate(ymd: String): String {
    val p = ymd.split("-")
    return if (p.size == 3) "${p[2]}/${p[1]}/${p[0]}" else ymd
}
