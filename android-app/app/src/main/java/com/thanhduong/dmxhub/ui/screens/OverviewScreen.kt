package com.thanhduong.dmxhub.ui.screens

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
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.OutlinedButton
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.thanhduong.dmxhub.domain.CompetitionRowUi
import com.thanhduong.dmxhub.domain.DmxCalculator
import com.thanhduong.dmxhub.domain.EmployeeRankRow
import com.thanhduong.dmxhub.ui.components.IosCumChiSoChinhGrid
import com.thanhduong.dmxhub.ui.components.IosSegmentedControl
import com.thanhduong.dmxhub.ui.components.StatusPill
import com.thanhduong.dmxhub.ui.state.DmxUiState
import com.thanhduong.dmxhub.ui.state.OverviewSubTab
import com.thanhduong.dmxhub.ui.state.ShiftSlot
import com.thanhduong.dmxhub.ui.theme.LocalDmxColors

/**
 * Exact replica of iOS ManHinhChinh+TongQuanVaMenu.swift:
 * Top 3-tab segmented control: [ 🔥 Tiến độ | 📋 Báo cáo | 🤖 Trợ lý AI ]
 */
@Composable
fun OverviewScreen(
    state: DmxUiState,
    onSelectOverviewTab: (OverviewSubTab) -> Unit,
    onToggleRealtime: (Boolean) -> Unit,
    onSelectShiftSlot: (ShiftSlot) -> Unit,
    onSelectAiSubTab: (Int) -> Unit,
    onRequestAiAnalysis: () -> Unit,
    onCopyText: (String, String) -> Unit,
    onOpenCompetition: () -> Unit,
    onOpenStaff: () -> Unit,
) {
    val c = LocalDmxColors.current
    var expandSubjects by remember { mutableStateOf(false) }
    var expandStaff by remember { mutableStateOf(false) }
    var showShiftMenu by remember { mutableStateOf(false) }

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .background(c.bg),
        contentPadding = PaddingValues(12.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        // 1. iOS Top 3-tab Segmented Control: 🔥 Tiến độ | 📋 Báo cáo | 🤖 Trợ lý AI
        item {
            IosSegmentedControl(
                labels = OverviewSubTab.entries.map { it.label },
                selectedIndex = state.overviewTab.ordinal,
                onSelect = { onSelectOverviewTab(OverviewSubTab.entries[it]) },
            )
        }

        when (state.overviewTab) {
            OverviewSubTab.TIEN_DO -> {
                // Sub-segmented: 📊 Lũy kế | ⚡ Realtime
                item {
                    IosSegmentedControl(
                        labels = listOf("📊 Lũy kế", "⚡ Realtime"),
                        selectedIndex = if (state.isRealtime) 1 else 0,
                        onSelect = { onToggleRealtime(it == 1) },
                    )
                }

                // Exact iOS 7-card Revenue Grid (CumChiSoChinhView)
                item {
                    IosCumChiSoChinhGrid(
                        overview = state.revenueOverview,
                        board = state.competitionBoard,
                        isRealtime = state.isRealtime,
                    )
                }

                // White Rounded Card: NGÀNH HÀNG TRỌNG TÂM + NHÂN VIÊN DẪN ĐẦU & CẦN THÚC ĐẨY
                item {
                    val board = state.competitionBoard
                    val rk = state.employeeRanking
                    val visibleSubjects = remember(board.rows, expandSubjects) {
                        if (expandSubjects || board.rows.size <= 6) board.rows
                        else board.rows.take(3) + board.rows.takeLast(3)
                    }
                    val visibleStaff = remember(rk.rows, expandStaff) {
                        if (expandStaff || rk.rows.size <= 6) rk.rows
                        else rk.rows.take(3) + rk.rows.takeLast(3)
                    }

                    Surface(
                        shape = RoundedCornerShape(14.dp),
                        color = c.surface,
                        border = BorderStroke(1.dp, c.border),
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Column(
                            modifier = Modifier.padding(12.dp),
                            verticalArrangement = Arrangement.spacedBy(14.dp),
                        ) {
                            // Section A: NGÀNH HÀNG TRỌNG TÂM
                            Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Text(
                                        text = "NGÀNH HÀNG TRỌNG TÂM",
                                        color = c.subtext,
                                        fontSize = 12.sp,
                                        fontWeight = FontWeight.Black,
                                    )
                                    Text(
                                        text = "Xem tất cả →",
                                        color = c.primaryDark,
                                        fontSize = 11.5.sp,
                                        fontWeight = FontWeight.Bold,
                                        modifier = Modifier.clickable(onClick = onOpenCompetition),
                                    )
                                }

                                if (visibleSubjects.isEmpty()) {
                                    Text(
                                        text = "Chưa có dữ liệu ngành hàng ngày ${state.selectedDate}.",
                                        color = c.muted,
                                        fontSize = 12.5.sp,
                                    )
                                } else {
                                    visibleSubjects.forEachIndexed { idx, row ->
                                        if (!expandSubjects && board.rows.size > 6 && idx == 3) {
                                            HorizontalDivider(color = c.border, modifier = Modifier.padding(vertical = 2.dp))
                                        }
                                        IosSubjectSpotlightRow(row = row, isRealtime = state.isRealtime)
                                    }
                                    if (board.rows.size > 6) {
                                        Text(
                                            text = if (expandSubjects) "▲ Thu gọn ngành hàng" else "▼ Xem đủ ${board.rows.size} ngành hàng",
                                            color = c.primaryDark,
                                            fontSize = 12.5.sp,
                                            fontWeight = FontWeight.Bold,
                                            textAlign = TextAlign.Center,
                                            modifier = Modifier
                                                .fillMaxWidth()
                                                .clickable { expandSubjects = !expandSubjects }
                                                .padding(vertical = 4.dp),
                                        )
                                    }
                                }
                            }

                            HorizontalDivider(color = c.border)

                            // Section B: NHÂN VIÊN DẪN ĐẦU & CẦN THÚC ĐẨY (1, 2, 3 ... 15, 16, 17)
                            Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Text(
                                        text = "NHÂN VIÊN DẪN ĐẦU & CẦN THÚC ĐẨY",
                                        color = c.subtext,
                                        fontSize = 12.sp,
                                        fontWeight = FontWeight.Black,
                                    )
                                    Text(
                                        text = "Bảng NV →",
                                        color = c.primaryDark,
                                        fontSize = 11.5.sp,
                                        fontWeight = FontWeight.Bold,
                                        modifier = Modifier.clickable(onClick = onOpenStaff),
                                    )
                                }

                                if (visibleStaff.isEmpty()) {
                                    Text(
                                        text = "Chưa có dữ liệu doanh thu nhân viên.",
                                        color = c.muted,
                                        fontSize = 12.5.sp,
                                    )
                                } else {
                                    visibleStaff.forEachIndexed { idx, nv ->
                                        if (!expandStaff && rk.rows.size > 6 && idx == 3) {
                                            HorizontalDivider(color = c.border, modifier = Modifier.padding(vertical = 2.dp))
                                        }
                                        IosStaffSpotlightRow(nv = nv)
                                    }
                                    if (rk.rows.size > 6) {
                                        Text(
                                            text = if (expandStaff) "▲ Thu gọn nhân viên" else "▼ Xem đủ ${rk.rows.size} nhân viên",
                                            color = c.primaryDark,
                                            fontSize = 12.5.sp,
                                            fontWeight = FontWeight.Bold,
                                            textAlign = TextAlign.Center,
                                            modifier = Modifier
                                                .fillMaxWidth()
                                                .clickable { expandStaff = !expandStaff }
                                                .padding(vertical = 4.dp),
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }

            OverviewSubTab.BAO_CAO -> {
                // Exact replica of iOS theChaoTongQuan (Royal Blue card + 5dp yellow left stripe + white report text box)
                item {
                    val reportText = remember(state.selectedDate, state.shiftSlot, state.isRealtime, state.snapshot) {
                        state.buildShiftTextReport()
                    }
                    Surface(
                        shape = RoundedCornerShape(12.dp),
                        color = c.menuBlue,
                        border = BorderStroke(1.dp, c.borderStrong),
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Box(modifier = Modifier.fillMaxWidth()) {
                            Box(
                                modifier = Modifier
                                    .width(5.dp)
                                    .matchParentSize()
                                    .background(c.accentYellow)
                            )
                            Column(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(start = 15.dp, end = 12.dp, top = 11.dp, bottom = 12.dp),
                                verticalArrangement = Arrangement.spacedBy(9.dp),
                            ) {
                                Text(
                                    text = "BÁO CÁO THI ĐUA · TỔNG QUAN SIÊU THỊ",
                                    color = c.accentYellow,
                                    fontSize = 11.5.sp,
                                    fontWeight = FontWeight.Black,
                                )

                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Box {
                                        Surface(
                                            shape = RoundedCornerShape(8.dp),
                                            color = c.accentYellow,
                                            border = BorderStroke(1.dp, c.accentYellowDark),
                                            modifier = Modifier
                                                .clip(RoundedCornerShape(8.dp))
                                                .clickable { showShiftMenu = true },
                                        ) {
                                            Text(
                                                text = "🕒 ${state.shiftSlot.label} ▾",
                                                color = c.onYellow,
                                                fontSize = 12.sp,
                                                fontWeight = FontWeight.Bold,
                                                modifier = Modifier.padding(horizontal = 10.dp, vertical = 7.dp),
                                            )
                                        }
                                        DropdownMenu(expanded = showShiftMenu, onDismissRequest = { showShiftMenu = false }) {
                                            ShiftSlot.entries.forEach { slot ->
                                                DropdownMenuItem(
                                                    text = { Text(slot.label, fontWeight = if (slot == state.shiftSlot) FontWeight.Bold else FontWeight.Normal) },
                                                    onClick = {
                                                        showShiftMenu = false
                                                        onSelectShiftSlot(slot)
                                                    }
                                                )
                                            }
                                        }
                                    }

                                    Surface(
                                        shape = RoundedCornerShape(8.dp),
                                        color = c.surface,
                                        border = BorderStroke(1.dp, c.accentYellow),
                                        modifier = Modifier
                                            .clip(RoundedCornerShape(8.dp))
                                            .clickable { onCopyText("báo cáo ca", reportText) },
                                    ) {
                                        Text(
                                            text = "📋 Sao chép gửi LINE",
                                            color = c.primaryDark,
                                            fontSize = 12.sp,
                                            fontWeight = FontWeight.Bold,
                                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 7.dp),
                                        )
                                    }
                                }

                                Surface(
                                    shape = RoundedCornerShape(10.dp),
                                    color = c.surface,
                                    modifier = Modifier.fillMaxWidth(),
                                ) {
                                    Text(
                                        text = reportText,
                                        color = c.text,
                                        fontSize = 13.5.sp,
                                        lineHeight = 20.sp,
                                        modifier = Modifier.padding(12.dp),
                                    )
                                }
                            }
                        }
                    }
                }
            }

            OverviewSubTab.TRO_LY_AI -> {
                // Exact replica of iOS theTroLyAITongQuan
                item {
                    val showingBriefing = state.aiSubTab == 1
                    val contentText = if (showingBriefing) {
                        state.morningBriefing?.noiDung?.ifBlank { "Chưa có bản tin sáng 7h30 cho ngày ${state.selectedDate}." }
                            ?: "Chưa có bản tin sáng 7h30 cho ngày ${state.selectedDate}."
                    } else {
                        state.aiReport?.noiDung?.ifBlank {
                            "Chưa có báo cáo phân tích AI cho ngày ${state.selectedDate}. Nhấn \"🔄 Phân tích lại\" để Trợ lý AI tổng hợp trên VPS."
                        } ?: "Chưa có báo cáo phân tích AI cho ngày ${state.selectedDate}. Nhấn \"🔄 Phân tích lại\" để Trợ lý AI tổng hợp trên VPS."
                    }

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
                            IosSegmentedControl(
                                labels = listOf("📊 Thư ký Điều hành", "☀️ Bản tin Sáng 7h30"),
                                selectedIndex = state.aiSubTab,
                                onSelect = onSelectAiSubTab,
                            )

                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.SpaceBetween,
                            ) {
                                Text(
                                    text = if (showingBriefing) "☀️ Bản tin Sáng 7h30" else "🤖 Trợ lý AI · Báo cáo Thư ký Điều hành",
                                    color = c.title,
                                    fontSize = 15.sp,
                                    fontWeight = FontWeight.Black,
                                    modifier = Modifier.weight(1f),
                                )
                                if (state.isLoadingAi || state.isLoadingBriefing) {
                                    CircularProgressIndicator(modifier = Modifier.size(18.dp), strokeWidth = 2.dp, color = c.primary)
                                }
                            }

                            Text(
                                text = if (showingBriefing) {
                                    state.morningBriefing?.tieuDe?.ifBlank { "Tin thị trường điện máy, đối thủ cạnh tranh & thời tiết 7 ngày." }
                                        ?: "Tin thị trường điện máy, đối thủ cạnh tranh & thời tiết 7 ngày."
                                } else {
                                    "Tự động phân tích toàn diện Doanh thu, Thi đua, Nhân sự & Kế hoạch phát triển trên VPS."
                                },
                                color = c.muted,
                                fontSize = 12.sp,
                                fontWeight = FontWeight.SemiBold,
                            )

                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.spacedBy(8.dp),
                            ) {
                                Button(
                                    onClick = onRequestAiAnalysis,
                                    enabled = !state.isLoadingAi,
                                    shape = RoundedCornerShape(9.dp),
                                    colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                                    modifier = Modifier.weight(1f),
                                ) {
                                    Text("🔄 Phân tích lại", fontSize = 12.5.sp, fontWeight = FontWeight.Bold)
                                }
                                OutlinedButton(
                                    onClick = { onCopyText(if (showingBriefing) "bản tin sáng" else "báo cáo AI", contentText) },
                                    shape = RoundedCornerShape(9.dp),
                                    modifier = Modifier.weight(1f),
                                ) {
                                    Text("📋 Copy báo cáo", fontSize = 12.5.sp, fontWeight = FontWeight.Bold, color = c.primaryDark)
                                }
                            }

                            Surface(
                                shape = RoundedCornerShape(11.dp),
                                color = c.surfaceSubtle,
                                border = BorderStroke(1.dp, c.border),
                                modifier = Modifier.fillMaxWidth(),
                            ) {
                                Text(
                                    text = contentText,
                                    color = c.text,
                                    fontSize = 13.5.sp,
                                    lineHeight = 20.sp,
                                    modifier = Modifier.padding(12.dp),
                                )
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun IosSubjectSpotlightRow(row: CompetitionRowUi, isRealtime: Boolean) {
    val c = LocalDmxColors.current
    val pct = if (isRealtime) row.phanTramHT else row.phanTramDuBao
    val (pillBg, pillFg) = when {
        pct >= 99.995 -> c.successBg to c.success
        pct >= 80.0 -> c.warningPill to c.warning
        else -> c.dangerPill to c.danger
    }

    Surface(
        shape = RoundedCornerShape(10.dp),
        color = c.surface,
        border = BorderStroke(1.dp, c.border),
        modifier = Modifier.fillMaxWidth(),
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 10.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Text(
                text = if (row.isStarred) "⭐ ${row.tenNganhHang}" else row.tenNganhHang,
                color = c.text,
                fontSize = 13.sp,
                fontWeight = FontWeight.SemiBold,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.weight(1f),
            )
            Text(
                text = "${DmxCalculator.fmtNum(row.thucHien)}/${DmxCalculator.fmtNum(row.target)}",
                color = c.title,
                fontSize = 12.5.sp,
                fontWeight = FontWeight.Bold,
            )
            StatusPill(
                text = DmxCalculator.fmtPct(pct, 1),
                bg = pillBg,
                fg = pillFg,
            )
        }
    }
}

@Composable
private fun IosStaffSpotlightRow(nv: EmployeeRankRow) {
    val c = LocalDmxColors.current
    val bg = when {
        nv.isTop -> c.warningBg
        nv.isBottom -> c.dangerBg
        else -> c.surface
    }
    val borderColor = when {
        nv.isTop -> c.warningPill
        nv.isBottom -> c.dangerPill
        else -> c.border
    }
    val pct = nv.phanTramHTDT ?: nv.phanTramHTTB
    val (pillBg, pillFg) = when {
        pct >= 99.995 -> c.successBg to c.success
        pct >= 80.0 -> c.warningPill to c.warning
        else -> c.dangerPill to c.danger
    }

    Surface(
        shape = RoundedCornerShape(10.dp),
        color = bg,
        border = BorderStroke(1.dp, borderColor),
        modifier = Modifier.fillMaxWidth(),
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 10.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Text(
                text = "${nv.medalText} ${nv.hoTen}",
                color = c.title,
                fontSize = 13.sp,
                fontWeight = FontWeight.Bold,
                modifier = Modifier.weight(1f),
            )
            Text(
                text = "${DmxCalculator.fmtNum(nv.dtQD)} tr",
                color = c.title,
                fontSize = 12.5.sp,
                fontWeight = FontWeight.ExtraBold,
            )
            StatusPill(
                text = DmxCalculator.fmtPct(pct, 1),
                bg = pillBg,
                fg = pillFg,
            )
        }
    }
}
