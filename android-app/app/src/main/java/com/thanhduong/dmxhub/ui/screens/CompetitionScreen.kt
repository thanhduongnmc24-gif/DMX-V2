package com.thanhduong.dmxhub.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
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
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.FolderCopy
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.SwapVert
import androidx.compose.material.icons.rounded.Tune
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.thanhduong.dmxhub.data.model.NhomMonThiDua
import com.thanhduong.dmxhub.domain.CompFilterMode
import com.thanhduong.dmxhub.domain.CompSortMode
import com.thanhduong.dmxhub.domain.CompetitionRowUi
import com.thanhduong.dmxhub.domain.DmxCalculator
import com.thanhduong.dmxhub.domain.SubjectStaffBreakdown
import com.thanhduong.dmxhub.domain.SubjectStaffRow
import com.thanhduong.dmxhub.ui.components.IosCumChiSoChinhGrid
import com.thanhduong.dmxhub.ui.components.IosSegmentedControl
import com.thanhduong.dmxhub.ui.components.StatusPill
import com.thanhduong.dmxhub.ui.state.DmxUiState
import com.thanhduong.dmxhub.ui.state.ViewNumbersSubTab
import com.thanhduong.dmxhub.ui.theme.LocalDmxColors
import com.thanhduong.dmxhub.ui.theme.groupPalette
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Exact replica of iOS "Đổ số - Xem số" (khungXemSo):
 * 4-tab bar [ 📊 Lũy kế | ⚡ Realtime | 🎯 Theo dõi | 📈 Biểu đồ ]
 * + Exact 7-card CumChiSoChinhGrid
 * + Exact iOS BangThiDuaView progress-bar rows & group colors!
 */
@Composable
fun CompetitionScreen(
    state: DmxUiState,
    onSelectSubTab: (ViewNumbersSubTab) -> Unit,
    onSetFilter: (CompFilterMode) -> Unit,
    onSetSort: (CompSortMode) -> Unit,
    onToggleGrouped: () -> Unit,
    onSelectDate: (String) -> Unit,
    computeBreakdown: (CompetitionRowUi) -> SubjectStaffBreakdown,
    onExportSubjectPng: (SubjectStaffBreakdown) -> Unit,
    onSaveCompetitionConfig: (
        showGrouped: Boolean,
        groups: List<NhomMonThiDua>,
        subjectToGroup: Map<String, String>,
        starredKeys: List<String>,
        trackedKeys: List<String>,
        targetPctLk: Double,
        targetPctRt: Double,
    ) -> Unit,
    onClearDayData: (clearMode: String) -> Unit,
) {
    val c = LocalDmxColors.current
    val board = state.competitionBoard
    val isRt = state.effectiveRealtime
    var showSortMenu by remember { mutableStateOf(false) }
    var activeSubject by remember { mutableStateOf<CompetitionRowUi?>(null) }
    var showConfigDialog by remember { mutableStateOf(false) }
    var showClearDialog by remember { mutableStateOf(false) }

    val filteredRows = remember(board.rows, state.compFilter, isRt, state.viewNumbersTab) {
        val base = if (state.viewNumbersTab == ViewNumbersSubTab.THEO_DOI) {
            board.rows.filter { it.isStarred || it.isTracked }
        } else board.rows
        when (state.compFilter) {
            CompFilterMode.ALL -> base
            CompFilterMode.PASSED -> base.filter { if (isRt) it.daDat else it.daDatDuBao }
            CompFilterMode.FAILED -> base.filter { if (isRt) !it.daDat else !it.daDatDuBao }
        }
    }

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .background(c.bg),
        contentPadding = PaddingValues(10.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        // 1. Exact iOS 4-tab bar: 📊 Lũy kế | ⚡ Realtime | 🎯 Theo dõi | 📈 Biểu đồ
        item {
            IosSegmentedControl(
                labels = ViewNumbersSubTab.entries.map { it.label },
                selectedIndex = state.viewNumbersTab.ordinal,
                onSelect = { onSelectSubTab(ViewNumbersSubTab.entries[it]) },
            )
        }

        if (state.viewNumbersTab == ViewNumbersSubTab.BIEU_DO) {
            // Native Monthly Realtime Bar Chart (matching BangTongHopRealtimeThangView)
            item {
                IosMonthlyRealtimeChartCard(
                    state = state,
                    onSelectDate = onSelectDate,
                )
            }
        } else {
            // 2. Exact iOS 7-card Revenue KPI Grid inside clean bordered card
            item {
                Surface(
                    shape = RoundedCornerShape(12.dp),
                    color = c.surface,
                    border = BorderStroke(1.dp, c.border),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Box(modifier = Modifier.padding(6.dp)) {
                        IosCumChiSoChinhGrid(
                            overview = state.revenueOverview,
                            board = board,
                            isRealtime = isRt,
                        )
                    }
                }
            }

            // 3. Filter strip: Tất cả / Đạt / Chưa đạt
            item {
                IosSegmentedControl(
                    labels = listOf(
                        "Tất cả (${board.rows.size})",
                        "Đạt (${board.soMonDat})",
                        "Chưa đạt (${board.soMonChuaDat})",
                    ),
                    selectedIndex = state.compFilter.ordinal,
                    onSelect = { onSetFilter(CompFilterMode.entries[it]) },
                )
            }

            // 4. Compact Group & Sort row
            item {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Surface(
                        shape = RoundedCornerShape(8.dp),
                        color = if (state.showGrouped) c.primary else c.surface,
                        border = BorderStroke(1.dp, if (state.showGrouped) c.primary else c.borderStrong),
                        modifier = Modifier
                            .clip(RoundedCornerShape(8.dp))
                            .clickable(onClick = onToggleGrouped),
                    ) {
                        Row(
                            modifier = Modifier.padding(horizontal = 9.dp, vertical = 6.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Icon(
                                imageVector = Icons.Rounded.FolderCopy,
                                contentDescription = null,
                                tint = if (state.showGrouped) Color.White else c.text,
                                modifier = Modifier.size(14.dp),
                            )
                            Spacer(Modifier.width(4.dp))
                            Text(
                                text = if (state.showGrouped) "Theo nhóm" else "Phẳng",
                                color = if (state.showGrouped) Color.White else c.text,
                                fontSize = 11.5.sp,
                                fontWeight = FontWeight.Bold,
                            )
                        }
                    }

                    Box {
                        Surface(
                            shape = RoundedCornerShape(8.dp),
                            color = c.headerSubtle,
                            border = BorderStroke(1.dp, c.borderBlueLight),
                            modifier = Modifier
                                .clip(RoundedCornerShape(8.dp))
                                .clickable { showSortMenu = true },
                        ) {
                            Row(
                                modifier = Modifier.padding(horizontal = 9.dp, vertical = 6.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Icon(Icons.Rounded.SwapVert, contentDescription = null, tint = c.primaryDark, modifier = Modifier.size(14.dp))
                                Spacer(Modifier.width(4.dp))
                                Text(state.compSort.label, color = c.primaryDark, fontSize = 11.5.sp, fontWeight = FontWeight.Bold)
                            }
                        }
                        DropdownMenu(expanded = showSortMenu, onDismissRequest = { showSortMenu = false }) {
                            CompSortMode.entries.forEach { m ->
                                DropdownMenuItem(
                                    text = { Text(m.label, fontWeight = if (m == state.compSort) FontWeight.Bold else FontWeight.Normal) },
                                    onClick = {
                                        showSortMenu = false
                                        onSetSort(m)
                                    }
                                )
                            }
                        }
                    }

                    Spacer(Modifier.weight(1f))

                    Surface(
                        shape = RoundedCornerShape(8.dp),
                        color = c.surface,
                        border = BorderStroke(1.dp, c.borderStrong),
                        modifier = Modifier
                            .clip(RoundedCornerShape(8.dp))
                            .clickable { showConfigDialog = true },
                    ) {
                        Row(
                            modifier = Modifier.padding(horizontal = 8.dp, vertical = 6.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Icon(Icons.Rounded.Tune, contentDescription = "Cài đặt thi đua", tint = c.primary, modifier = Modifier.size(14.dp))
                            Spacer(Modifier.width(3.dp))
                            Text("Nhóm / ★", color = c.primaryDark, fontSize = 11.sp, fontWeight = FontWeight.Bold)
                        }
                    }

                    Surface(
                        shape = RoundedCornerShape(8.dp),
                        color = c.dangerBg,
                        border = BorderStroke(1.dp, c.dangerBar.copy(alpha = 0.45f)),
                        modifier = Modifier
                            .size(30.dp)
                            .clip(RoundedCornerShape(8.dp))
                            .clickable { showClearDialog = true },
                    ) {
                        Box(contentAlignment = Alignment.Center) {
                            Icon(Icons.Rounded.DeleteOutline, contentDescription = "Xóa dữ liệu ngày", tint = c.danger, modifier = Modifier.size(15.dp))
                        }
                    }
                }
            }

            // 5. Exact iOS Yellow Table Header (taoDongTieuDeBangTienDo)
            item {
                Surface(
                    shape = RoundedCornerShape(topStart = 10.dp, topEnd = 10.dp),
                    color = c.accentYellow,
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 6.dp, vertical = 8.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Text("STT", color = c.onYellow, fontSize = 10.5.sp, fontWeight = FontWeight.Black, modifier = Modifier.width(26.dp), textAlign = TextAlign.Center)
                        Text("Môn thi đua", color = c.onYellow, fontSize = 10.5.sp, fontWeight = FontWeight.Black, modifier = Modifier.weight(1f))
                        Text("TH / Target", color = c.onYellow, fontSize = 10.5.sp, fontWeight = FontWeight.Black, modifier = Modifier.width(78.dp), textAlign = TextAlign.End)
                        Text("HT", color = c.onYellow, fontSize = 10.5.sp, fontWeight = FontWeight.Black, modifier = Modifier.width(50.dp), textAlign = TextAlign.Center)
                        Text(
                            text = if (isRt) "Thừa/Thiếu LK" else "DK tháng",
                            color = c.onYellow,
                            fontSize = 10.5.sp,
                            fontWeight = FontWeight.Black,
                            modifier = Modifier.width(64.dp),
                            textAlign = TextAlign.End,
                        )
                    }
                }
            }

            if (filteredRows.isEmpty()) {
                item {
                    Surface(
                        shape = RoundedCornerShape(10.dp),
                        color = c.surface,
                        border = BorderStroke(1.dp, c.border),
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Text(
                            text = "Chưa có dữ liệu thi đua cho ngày ${state.selectedDate}.",
                            color = c.muted,
                            fontSize = 13.sp,
                            textAlign = TextAlign.Center,
                            modifier = Modifier.fillMaxWidth().padding(22.dp),
                        )
                    }
                }
            } else if (state.showGrouped && board.groups.any { it.members.isNotEmpty() }) {
                val shownIds = mutableSetOf<String>()
                board.groups.forEach { grp ->
                    val members = grp.members.filter { it in filteredRows }
                    if (members.isNotEmpty()) {
                        shownIds.addAll(members.map { it.id })
                        val pal = groupPalette(grp.maMau)
                        item(key = "grp-${grp.id}") {
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(7.dp))
                                    .background(pal.header)
                                    .padding(horizontal = 10.dp, vertical = 6.dp),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Text(
                                    text = "${grp.ten} (${members.size} môn)",
                                    color = Color.White,
                                    fontSize = 11.5.sp,
                                    fontWeight = FontWeight.Black,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                    modifier = Modifier.weight(1f),
                                )
                                Text(
                                    text = "${if (isRt) "Đạt" else "DK đạt"}: ${grp.soDat}/${grp.tongMon} môn",
                                    color = Color.White.copy(alpha = 0.94f),
                                    fontSize = 11.sp,
                                    fontWeight = FontWeight.Bold,
                                )
                            }
                        }
                        itemsIndexed(members, key = { _, r -> "g-${grp.id}-${r.id}" }) { idx, row ->
                            IosCompetitionProgressRow(
                                stt = idx + 1,
                                row = row,
                                maMauNhom = grp.maMau,
                                isRealtime = isRt,
                                onClick = { activeSubject = row },
                            )
                        }
                    }
                }
                val others = filteredRows.filter { it.id !in shownIds }
                if (others.isNotEmpty()) {
                    item(key = "grp-other") {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(7.dp))
                                .background(Color(0xFF475569))
                                .padding(horizontal = 10.dp, vertical = 6.dp),
                        ) {
                            Text("NHÓM KHÁC (${others.size} môn)", color = Color.White, fontSize = 11.5.sp, fontWeight = FontWeight.Black)
                        }
                    }
                    itemsIndexed(others, key = { _, r -> "o-${r.id}" }) { idx, row ->
                        IosCompetitionProgressRow(
                            stt = idx + 1,
                            row = row,
                            maMauNhom = "xam",
                            isRealtime = isRt,
                            onClick = { activeSubject = row },
                        )
                    }
                }
            } else {
                itemsIndexed(filteredRows, key = { _, r -> "f-${r.id}" }) { idx, row ->
                    IosCompetitionProgressRow(
                        stt = idx + 1,
                        row = row,
                        maMauNhom = "xanh_duong",
                        isRealtime = isRt,
                        onClick = { activeSubject = row },
                    )
                }
            }
        }
    }

    activeSubject?.let { subj ->
        val breakdown = remember(subj, state.employeeRanking) { computeBreakdown(subj) }
        SubjectStaffModal(
            breakdown = breakdown,
            dateYmd = state.selectedDate,
            isRealtime = isRt,
            onDismiss = { activeSubject = null },
            onExportPng = { onExportSubjectPng(breakdown) },
        )
    }

    if (showConfigDialog) {
        CompetitionConfigDialog(
            state = state,
            subjects = board.rows,
            isRealtime = isRt,
            onDismiss = { showConfigDialog = false },
            onSave = { grpOn, grps, map, stars, tracks, tgLk, tgRt ->
                showConfigDialog = false
                onSaveCompetitionConfig(grpOn, grps, map, stars, tracks, tgLk, tgRt)
            },
        )
    }

    if (showClearDialog) {
        val modeLabel = if (isRt) "Realtime" else "Lũy kế"
        AlertDialog(
            onDismissRequest = { showClearDialog = false },
            title = { Text("🗑️ Xóa dữ liệu ngày ${state.selectedDate}?", fontWeight = FontWeight.ExtraBold) },
            text = { Text("Chọn phạm vi xóa dữ liệu để đồng bộ lên Cloudflare:") },
            confirmButton = {
                Button(
                    onClick = {
                        showClearDialog = false
                        onClearDayData(if (isRt) "realtime" else "luy_ke")
                    },
                    colors = ButtonDefaults.buttonColors(containerColor = c.danger),
                ) { Text("Xóa $modeLabel", fontWeight = FontWeight.Bold) }
            },
            dismissButton = {
                Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                    TextButton(onClick = {
                        showClearDialog = false
                        onClearDayData("all")
                    }) { Text("Xóa cả ngày", color = c.danger, fontWeight = FontWeight.Bold) }
                    TextButton(onClick = { showClearDialog = false }) { Text("Hủy") }
                }
            },
        )
    }
}

/**
 * Exact replica of iOS BangThiDuaView.taoViewDongBangTienDo:
 * Group-tinted soft row background, progress fill across left 65% with right rounded corners,
 * ★ red starred subject title, TH/Target + Đã đạt/Thiếu, bold centered % HT, and right-aligned pill!
 */
@Composable
private fun IosCompetitionProgressRow(
    stt: Int,
    row: CompetitionRowUi,
    maMauNhom: String,
    isRealtime: Boolean,
    onClick: () -> Unit,
) {
    val c = LocalDmxColors.current
    val pal = groupPalette(maMauNhom)
    val rowBg = if (c.isDark) pal.rowBgDark else pal.rowBgLight
    val barBg = if (c.isDark) pal.barFillDark else pal.barFillLight
    val titleColor = if (row.isStarred) c.danger else if (c.isDark) c.title else pal.titleLight
    // Progress bar spans left columns (0..2 = ~66% of row width) just like iOS rongVungTienDo
    val fillFraction = ((min(100.0, max(0.0, row.phanTramHT)) / 100.0) * 0.66).toFloat()

    Surface(
        shape = RoundedCornerShape(8.dp),
        color = rowBg,
        border = BorderStroke(0.8.dp, c.border),
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(8.dp))
            .clickable(onClick = onClick),
    ) {
        Box(modifier = Modifier.fillMaxWidth()) {
            if (fillFraction > 0.005f) {
                Box(modifier = Modifier.matchParentSize()) {
                    Box(
                        modifier = Modifier
                            .fillMaxHeight()
                            .fillMaxWidth(fillFraction)
                            .padding(vertical = 1.dp)
                            .clip(RoundedCornerShape(topEnd = 6.dp, bottomEnd = 6.dp))
                            .background(barBg)
                    )
                }
            }

            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 6.dp, vertical = 8.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    text = "$stt",
                    color = titleColor.copy(alpha = 0.78f),
                    fontSize = 11.sp,
                    fontWeight = FontWeight.SemiBold,
                    modifier = Modifier.width(24.dp),
                    textAlign = TextAlign.Center,
                )

                Text(
                    text = if (row.isStarred) "★ ${row.tenNganhHang}" else row.tenNganhHang,
                    color = titleColor,
                    fontSize = 12.sp,
                    fontWeight = FontWeight.Bold,
                    lineHeight = 15.5.sp,
                    modifier = Modifier
                        .weight(1f)
                        .padding(horizontal = 4.dp),
                )

                Column(
                    modifier = Modifier.width(78.dp),
                    horizontalAlignment = Alignment.End,
                ) {
                    Text(
                        text = "${DmxCalculator.fmtNum(row.thucHien)} / ${DmxCalculator.fmtNum(row.target)}",
                        color = if (row.thucHien < 0) c.danger else c.title,
                        fontSize = 10.5.sp,
                        fontWeight = FontWeight.Bold,
                        maxLines = 1,
                    )
                    Text(
                        text = if (row.conThieu <= 0.005) "Đã đạt" else "Thiếu ${DmxCalculator.fmtNum(row.conThieu)}",
                        color = if (row.conThieu <= 0.005) c.success else c.danger,
                        fontSize = 9.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        maxLines = 1,
                    )
                }

                val htColor = when {
                    row.phanTramHT >= 99.995 -> c.success
                    row.phanTramHT >= 80.0 -> c.warning
                    else -> c.danger
                }
                Text(
                    text = DmxCalculator.fmtPct(row.phanTramHT, 1),
                    color = htColor,
                    fontSize = 11.sp,
                    fontWeight = FontWeight.Black,
                    textAlign = TextAlign.Center,
                    modifier = Modifier.width(50.dp),
                )

                Box(
                    modifier = Modifier.width(64.dp),
                    contentAlignment = Alignment.CenterEnd,
                ) {
                    if (isRealtime) {
                        val tt = row.lkThuaThieuSauRT
                        if (tt != null) {
                            val ok = tt >= -0.005
                            StatusPill(
                                text = if (ok) "+${DmxCalculator.fmtNum(max(0.0, tt), 1)}✓" else "-${DmxCalculator.fmtNum(abs(tt), 1)}",
                                bg = if (ok) c.successBg else c.dangerPill,
                                fg = if (ok) c.success else c.danger,
                            )
                        } else {
                            Text("—", color = c.muted, fontSize = 11.5.sp)
                        }
                    } else {
                        val dkRound = row.phanTramDuBao.roundToInt()
                        val dkColor = when {
                            row.phanTramDuBao >= 99.995 -> c.success
                            row.phanTramDuBao >= 80.0 -> c.warning
                            else -> c.danger
                        }
                        StatusPill(
                            text = if (row.daDatDuBao) "$dkRound% ✓" else "$dkRound%",
                            bg = barBg.copy(alpha = 0.72f),
                            fg = dkColor,
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun IosMonthlyRealtimeChartCard(
    state: DmxUiState,
    onSelectDate: (String) -> Unit,
) {
    val c = LocalDmxColors.current
    val points = state.monthlyRealtimePoints
    val active = points.filter { it.hasData }
    val totalDt = active.sumOf { it.dtQD }
    val avgDt = if (active.isNotEmpty()) totalDt / active.size else 0.0
    val passDays = active.count { it.target > 0 && it.dtQD >= it.target }
    val maxVal = max(1.0, points.maxOfOrNull { max(it.dtQD, it.target) } ?: 1.0)

    Surface(
        shape = RoundedCornerShape(14.dp),
        color = c.surface,
        border = BorderStroke(1.dp, c.border),
        modifier = Modifier.fillMaxWidth(),
    ) {
        Column(
            modifier = Modifier.padding(12.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Text(
                text = "📈 Biểu đồ Doanh thu QĐ Realtime theo ngày",
                color = c.title,
                fontSize = 14.sp,
                fontWeight = FontWeight.Black,
            )
            Surface(
                shape = RoundedCornerShape(9.dp),
                color = c.headerSubtle,
                border = BorderStroke(1.dp, c.borderBlueLight),
                modifier = Modifier.fillMaxWidth(),
            ) {
                Text(
                    text = "Có số: ${active.size} ngày  •  Đạt target: $passDays ngày  •  TB/ngày: ${DmxCalculator.fmtNum(avgDt)} tr  •  Tổng: ${DmxCalculator.fmtNum(totalDt)} tr",
                    color = c.primaryDark,
                    fontSize = 11.5.sp,
                    fontWeight = FontWeight.Bold,
                    modifier = Modifier.padding(9.dp),
                )
            }

            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .horizontalScroll(rememberScrollState())
                    .padding(vertical = 6.dp),
                horizontalArrangement = Arrangement.spacedBy(6.dp),
                verticalAlignment = Alignment.Bottom,
            ) {
                points.forEach { pt ->
                    val hRatio = (pt.dtQD / maxVal).coerceIn(0.0, 1.0).toFloat()
                    val passed = pt.target > 0 && pt.dtQD >= pt.target
                    val barColor = when {
                        !pt.hasData -> c.border
                        pt.isSelected -> c.accentYellowDark
                        passed -> c.successBar
                        else -> c.primary
                    }
                    Column(
                        horizontalAlignment = Alignment.CenterHorizontally,
                        modifier = Modifier
                            .width(30.dp)
                            .clip(RoundedCornerShape(6.dp))
                            .clickable { onSelectDate(pt.ymd) }
                            .padding(vertical = 2.dp),
                    ) {
                        Text(
                            text = if (pt.hasData) DmxCalculator.fmtNum(pt.dtQD, 0) else "",
                            color = c.muted,
                            fontSize = 8.5.sp,
                            fontWeight = FontWeight.Bold,
                            maxLines = 1,
                        )
                        Spacer(Modifier.height(2.dp))
                        Box(
                            modifier = Modifier
                                .height(130.dp)
                                .width(18.dp),
                            contentAlignment = Alignment.BottomCenter,
                        ) {
                            Box(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .height(max(4f, 130f * hRatio).dp)
                                    .clip(RoundedCornerShape(topStart = 5.dp, topEnd = 5.dp))
                                    .background(barColor)
                            )
                        }
                        Spacer(Modifier.height(4.dp))
                        Text(
                            text = "${pt.dayNumber}",
                            color = if (pt.isSelected) c.primary else c.subtext,
                            fontSize = 10.sp,
                            fontWeight = if (pt.isSelected) FontWeight.Black else FontWeight.SemiBold,
                        )
                    }
                }
            }
            Text(
                text = "Chạm vào cột ngày để xem chi tiết số liệu của ngày đó.",
                color = c.muted,
                fontSize = 11.sp,
            )
        }
    }
}

@Composable
private fun SubjectStaffModal(
    breakdown: SubjectStaffBreakdown,
    dateYmd: String,
    isRealtime: Boolean,
    onDismiss: () -> Unit,
    onExportPng: () -> Unit,
) {
    val c = LocalDmxColors.current
    var search by remember { mutableStateOf("") }
    val filtered = remember(breakdown.rows, search) {
        val q = DmxCalculator.normalizeKey(search)
        if (q.isEmpty()) breakdown.rows
        else breakdown.rows.filter {
            DmxCalculator.normalizeKey(it.hoTen).contains(q) || DmxCalculator.normalizeKey(it.maNV).contains(q)
        }
    }

    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false),
    ) {
        Surface(
            shape = RoundedCornerShape(16.dp),
            color = c.surface,
            border = BorderStroke(1.dp, c.border),
            modifier = Modifier
                .fillMaxWidth(0.95f)
                .heightIn(max = 680.dp),
        ) {
            Column(modifier = Modifier.fillMaxWidth()) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .background(c.primary)
                        .padding(horizontal = 14.dp, vertical = 11.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text("★ ${breakdown.subject.tenNganhHang}", color = Color.White, fontSize = 15.sp, fontWeight = FontWeight.Black)
                        Text(
                            text = "Thi đua NV (${if (isRealtime) "Realtime" else "Lũy kế"}) • ${breakdown.subject.unitCode} • $dateYmd",
                            color = Color.White.copy(alpha = 0.88f),
                            fontSize = 11.5.sp,
                        )
                    }
                    IconButton(onClick = onDismiss) {
                        Icon(Icons.Rounded.Close, contentDescription = "Đóng", tint = Color.White)
                    }
                }
                Box(modifier = Modifier.fillMaxWidth().height(3.dp).background(c.accentYellow))

                Column(
                    modifier = Modifier.fillMaxWidth().padding(10.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        Surface(
                            shape = RoundedCornerShape(9.dp),
                            color = c.surfaceSubtle,
                            border = BorderStroke(1.dp, c.border),
                            modifier = Modifier.weight(1f),
                        ) {
                            Column(modifier = Modifier.padding(8.dp)) {
                                Text("ST: TH / TARGET", color = c.muted, fontSize = 9.5.sp, fontWeight = FontWeight.Bold)
                                Text("${DmxCalculator.fmtNum(breakdown.subject.thucHien)} / ${DmxCalculator.fmtNum(breakdown.subject.target)}", color = c.title, fontSize = 13.sp, fontWeight = FontWeight.ExtraBold)
                                Text("HT: ${DmxCalculator.fmtPct(breakdown.subject.phanTramHT, 1)}", color = c.muted, fontSize = 10.sp)
                            }
                        }
                        Surface(
                            shape = RoundedCornerShape(9.dp),
                            color = c.surfaceSubtle,
                            border = BorderStroke(1.dp, c.border),
                            modifier = Modifier.weight(1f),
                        ) {
                            Column(modifier = Modifier.padding(8.dp)) {
                                Text("NV ĐẠT • TARGET/NV", color = c.muted, fontSize = 9.5.sp, fontWeight = FontWeight.Bold)
                                Text("${breakdown.soNVDat}/${breakdown.totalStaff} NV", color = c.success, fontSize = 13.sp, fontWeight = FontWeight.ExtraBold)
                                Text("Target/NV: ${DmxCalculator.fmtNum(breakdown.targetMoiNV)}", color = c.muted, fontSize = 10.sp)
                            }
                        }
                    }

                    OutlinedTextField(
                        value = search,
                        onValueChange = { search = it },
                        placeholder = { Text("Tìm nhanh nhân viên hoặc mã NV...", fontSize = 12.5.sp) },
                        leadingIcon = { Icon(Icons.Rounded.Search, contentDescription = null, modifier = Modifier.size(18.dp)) },
                        singleLine = true,
                        shape = RoundedCornerShape(10.dp),
                        modifier = Modifier.fillMaxWidth(),
                    )
                }

                LazyColumn(
                    modifier = Modifier.fillMaxWidth().weight(1f, fill = false),
                    contentPadding = PaddingValues(horizontal = 10.dp, vertical = 4.dp),
                    verticalArrangement = Arrangement.spacedBy(5.dp),
                ) {
                    itemsIndexed(filtered, key = { _, r -> r.maNV }) { _, r ->
                        SubjectStaffRowItem(r)
                    }
                }

                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .background(c.surfaceSubtle)
                        .padding(10.dp),
                    horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.End),
                ) {
                    Button(
                        onClick = onExportPng,
                        shape = RoundedCornerShape(10.dp),
                        colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                    ) {
                        Icon(Icons.Rounded.Download, contentDescription = null, modifier = Modifier.size(16.dp))
                        Spacer(Modifier.width(5.dp))
                        Text("Tải ảnh bảng môn", fontSize = 12.5.sp, fontWeight = FontWeight.Bold)
                    }
                    OutlinedButton(onClick = onDismiss, shape = RoundedCornerShape(10.dp)) {
                        Text("Đóng", fontSize = 12.5.sp)
                    }
                }
            }
        }
    }
}

@Composable
private fun SubjectStaffRowItem(r: SubjectStaffRow) {
    val c = LocalDmxColors.current
    val fillRatio = (min(100.0, max(0.0, r.phanTramHT)) / 100.0).toFloat()
    val tint = when {
        r.daDat -> Color(0xFF22C55E).copy(alpha = 0.18f)
        r.phanTramHT >= 70.0 -> Color(0xFFF59E0B).copy(alpha = 0.16f)
        else -> Color(0xFF3B82F6).copy(alpha = 0.12f)
    }
    Surface(
        shape = RoundedCornerShape(9.dp),
        color = c.surface,
        border = BorderStroke(1.dp, c.border),
        modifier = Modifier.fillMaxWidth(),
    ) {
        Box(modifier = Modifier.fillMaxWidth()) {
            if (fillRatio > 0.01f) {
                Box(modifier = Modifier.matchParentSize()) {
                    Box(modifier = Modifier.fillMaxHeight().fillMaxWidth(fillRatio).background(tint))
                }
            }
            Row(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 8.dp, vertical = 8.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(r.medalText, color = c.title, fontSize = 12.5.sp, fontWeight = FontWeight.ExtraBold, modifier = Modifier.width(28.dp), textAlign = TextAlign.Center)
                Column(modifier = Modifier.weight(1f).padding(end = 6.dp)) {
                    Text(r.hoTen, color = c.title, fontSize = 13.sp, fontWeight = FontWeight.Bold, lineHeight = 17.sp)
                    Text("ID: ${r.maNV}${if (!r.duocGiao) " · Ko giao" else ""}", color = c.muted, fontSize = 10.5.sp)
                }
                Column(modifier = Modifier.width(68.dp), horizontalAlignment = Alignment.End) {
                    Text(DmxCalculator.fmtNum(r.thucHien), color = c.title, fontSize = 12.5.sp, fontWeight = FontWeight.ExtraBold)
                    Text("/ ${DmxCalculator.fmtNum(r.targetCaNhan)}", color = c.muted, fontSize = 10.sp)
                }
                Spacer(Modifier.width(6.dp))
                StatusPill(
                    text = "${DmxCalculator.fmtPct(r.phanTramHT, 1)}${if (r.daDat) " ✓" else ""}",
                    bg = if (r.daDat) c.successBg else if (r.phanTramHT >= 70) c.warningPill else c.dangerPill,
                    fg = if (r.daDat) c.success else if (r.phanTramHT >= 70) c.warning else c.danger,
                )
            }
        }
    }
}
