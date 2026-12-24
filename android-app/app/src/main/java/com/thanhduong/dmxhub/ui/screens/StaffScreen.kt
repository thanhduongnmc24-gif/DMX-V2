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
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.EmojiEvents
import androidx.compose.material.icons.rounded.Groups
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.SwapVert
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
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
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.thanhduong.dmxhub.data.model.DotEventNhanVien
import com.thanhduong.dmxhub.domain.DmxCalculator
import com.thanhduong.dmxhub.domain.EmployeeRankRow
import com.thanhduong.dmxhub.domain.EventDayMeta
import com.thanhduong.dmxhub.domain.EventReportResult
import com.thanhduong.dmxhub.domain.EventStaffRow
import com.thanhduong.dmxhub.domain.StaffSortMode
import com.thanhduong.dmxhub.ui.components.IosSegmentedControl
import com.thanhduong.dmxhub.ui.components.StatusPill
import com.thanhduong.dmxhub.ui.state.DmxUiState
import com.thanhduong.dmxhub.ui.theme.LocalDmxColors
import kotlin.math.max
import kotlin.math.min

/**
 * Exact replica of iOS "Nhân viên" screen (khungChonCheDoNV + BangNhanVienView + BangEventNhanVienView):
 * [ Lũy kế | Realtime | Event | Sức khỏe ]
 */
@Composable
fun StaffScreen(
    state: DmxUiState,
    onSetModeTab: (Int) -> Unit,
    onSetSort: (StaffSortMode) -> Unit,
    onExportEmployeePng: (EmployeeRankRow) -> Unit,
    onSelectEvent: (String) -> Unit,
    onCreateEvent: (ten: String, startYmd: String, endYmd: String, targetPerStaff: Double, targetTotal: Double) -> Unit,
    onDeleteEvent: (String) -> Unit,
    onExportEventPng: (EventReportResult) -> Unit,
    onOpenRosterManager: () -> Unit,
) {
    val c = LocalDmxColors.current
    val rk = state.employeeRanking
    val isRt = state.staffModeTab == 1
    var showSortMenu by remember { mutableStateOf(false) }
    var inspectedEmployee by remember { mutableStateOf<EmployeeRankRow?>(null) }
    var showCreateEventDialog by remember { mutableStateOf(false) }
    var pendingDeleteEvent by remember { mutableStateOf<DotEventNhanVien?>(null) }
    var inspectedEventRow by remember { mutableStateOf<Pair<EventStaffRow, List<EventDayMeta>>?>(null) }

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .background(c.bg),
        contentPadding = PaddingValues(10.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        // 1. Exact iOS 4-segment Staff Mode Bar: [ Lũy kế | Realtime | Event | Sức khỏe ]
        item {
            IosSegmentedControl(
                labels = listOf("Lũy kế", "Realtime", "Event", "Sức khỏe"),
                selectedIndex = state.staffModeTab.coerceIn(0, 3),
                onSelect = onSetModeTab,
            )
        }

        when (state.staffModeTab) {
            // ==================== LŨY KẾ / REALTIME ====================
            0, 1 -> {
                item {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.SpaceBetween,
                    ) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Icon(Icons.Rounded.Groups, contentDescription = null, tint = c.primary, modifier = Modifier.size(16.dp))
                                Spacer(Modifier.width(5.dp))
                                Text("${rk.totalStaff} NV", color = c.text, fontSize = 13.sp, fontWeight = FontWeight.Bold)
                            }
                            Surface(
                                shape = RoundedCornerShape(7.dp),
                                color = c.surface,
                                border = BorderStroke(1.dp, c.borderStrong),
                                modifier = Modifier.clip(RoundedCornerShape(7.dp)).clickable(onClick = onOpenRosterManager),
                            ) {
                                Text("⚙️ QL NV", color = c.primaryDark, fontSize = 11.sp, fontWeight = FontWeight.Bold, modifier = Modifier.padding(horizontal = 7.dp, vertical = 4.dp))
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
                                    modifier = Modifier.padding(horizontal = 9.dp, vertical = 5.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Icon(Icons.Rounded.SwapVert, contentDescription = null, tint = c.primaryDark, modifier = Modifier.size(14.dp))
                                    Spacer(Modifier.width(4.dp))
                                    Text(state.staffSort.label, color = c.primaryDark, fontSize = 11.5.sp, fontWeight = FontWeight.Bold)
                                }
                            }
                            DropdownMenu(expanded = showSortMenu, onDismissRequest = { showSortMenu = false }) {
                                StaffSortMode.entries.forEach { m ->
                                    DropdownMenuItem(
                                        text = { Text(m.label, fontWeight = if (m == state.staffSort) FontWeight.Bold else FontWeight.Normal) },
                                        onClick = {
                                            showSortMenu = false
                                            onSetSort(m)
                                        }
                                    )
                                }
                            }
                        }
                    }
                }

                item {
                    Surface(
                        shape = RoundedCornerShape(8.dp),
                        color = c.headerSubtle,
                        border = BorderStroke(1.dp, c.borderBlueLight),
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Text(
                            text = "🎯 Target DT/NV: ${if (rk.targetMoiNV > 0) "${DmxCalculator.fmtNum(rk.targetMoiNV)} tr" else "--"}  •  Tổng DT QĐ: ${DmxCalculator.fmtNum(rk.tongDTQD)} tr",
                            color = c.primaryDark,
                            fontSize = 11.5.sp,
                            fontWeight = FontWeight.Bold,
                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 7.dp),
                        )
                    }
                }

                item {
                    Surface(
                        shape = RoundedCornerShape(topStart = 10.dp, topEnd = 10.dp),
                        color = c.accentYellow,
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 8.dp, vertical = 8.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text("#", color = c.onYellow, fontSize = 11.sp, fontWeight = FontWeight.Black, modifier = Modifier.width(26.dp), textAlign = TextAlign.Center)
                            Text("NHÂN VIÊN", color = c.onYellow, fontSize = 11.sp, fontWeight = FontWeight.Black, modifier = Modifier.weight(1f))
                            Text("DT QĐ", color = c.onYellow, fontSize = 11.sp, fontWeight = FontWeight.Black, modifier = Modifier.width(84.dp), textAlign = TextAlign.End)
                            Text(
                                text = if (isRt) "SL / %HT" else "THI ĐUA TB",
                                color = c.onYellow,
                                fontSize = 11.sp,
                                fontWeight = FontWeight.Black,
                                modifier = Modifier.width(82.dp),
                                textAlign = TextAlign.End,
                            )
                        }
                    }
                }

                if (rk.rows.isEmpty()) {
                    item {
                        Surface(
                            shape = RoundedCornerShape(10.dp),
                            color = c.surface,
                            border = BorderStroke(1.dp, c.border),
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Text(
                                text = "Chưa có dữ liệu nhân viên cho ngày ${state.selectedDate}.",
                                color = c.muted,
                                fontSize = 13.sp,
                                textAlign = TextAlign.Center,
                                modifier = Modifier.fillMaxWidth().padding(22.dp),
                            )
                        }
                    }
                } else {
                    items(rk.rows, key = { it.maKey }) { nv ->
                        IosStaffRankRow(
                            nv = nv,
                            isRealtime = isRt,
                            onOpenDetail = { inspectedEmployee = nv },
                            onDownloadSk = { onExportEmployeePng(nv) },
                        )
                    }
                }
            }

            // ==================== EVENT NHÂN VIÊN ====================
            2 -> {
                val events = state.sortedEvents
                val activeReport = state.activeEventReport

                item {
                    EventControlCard(
                        events = events,
                        activeEvent = activeReport?.event,
                        onSelectEvent = onSelectEvent,
                        onOpenCreate = { showCreateEventDialog = true },
                        onRequestDelete = { ev -> pendingDeleteEvent = ev },
                        onExportPng = { activeReport?.let(onExportEventPng) },
                    )
                }

                if (activeReport == null) {
                    item {
                        Surface(
                            shape = RoundedCornerShape(12.dp),
                            color = c.surface,
                            border = BorderStroke(1.dp, c.border),
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Column(
                                modifier = Modifier.fillMaxWidth().padding(24.dp),
                                horizontalAlignment = Alignment.CenterHorizontally,
                                verticalArrangement = Arrangement.spacedBy(8.dp),
                            ) {
                                Icon(Icons.Rounded.EmojiEvents, contentDescription = null, tint = c.primary, modifier = Modifier.size(34.dp))
                                Text(
                                    text = "Chưa có đợt Event nhân viên nào",
                                    color = c.title,
                                    fontSize = 14.5.sp,
                                    fontWeight = FontWeight.ExtraBold,
                                )
                                Text(
                                    text = "Tạo đợt Event mới để cộng dồn doanh thu QĐ Realtime của từng nhân viên theo khoảng ngày và tự đồng bộ lên Cloudflare.",
                                    color = c.muted,
                                    fontSize = 12.sp,
                                    textAlign = TextAlign.Center,
                                )
                                Button(
                                    onClick = { showCreateEventDialog = true },
                                    shape = RoundedCornerShape(10.dp),
                                    colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                                ) {
                                    Icon(Icons.Rounded.Add, contentDescription = null, modifier = Modifier.size(16.dp))
                                    Spacer(Modifier.width(4.dp))
                                    Text("Tạo đợt Event đầu tiên", fontWeight = FontWeight.Bold)
                                }
                            }
                        }
                    }
                } else {
                    item {
                        val statusStr = if (activeReport.daKetThuc) "Đã kết thúc" else "Còn ${activeReport.soNgayConLai} ngày"
                        Surface(
                            shape = RoundedCornerShape(10.dp),
                            color = c.headerSubtle,
                            border = BorderStroke(1.dp, c.borderBlueLight),
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Column(modifier = Modifier.padding(horizontal = 11.dp, vertical = 9.dp), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                                Text(
                                    text = "Target tổng: ${DmxCalculator.fmtNum(activeReport.tongTargetSieuThi)} tr • Tổng DT Event: ${DmxCalculator.fmtNum(activeReport.tongDoanhThuSieuThi)} tr (${DmxCalculator.fmtPct(activeReport.phanTramHTTong, 1)})",
                                    color = c.primaryDark,
                                    fontSize = 12.sp,
                                    fontWeight = FontWeight.ExtraBold,
                                )
                                Text(
                                    text = "Đạt: ${activeReport.soNVDat}/${activeReport.rows.size} NV • Có số ${activeReport.cacNgayCoSo.size}/${activeReport.tongSoNgayEvent} ngày • $statusStr",
                                    color = c.subtext,
                                    fontSize = 11.sp,
                                    fontWeight = FontWeight.SemiBold,
                                )
                            }
                        }
                    }

                    // Fixed-width Event Ranking Table Header
                    item {
                        Surface(
                            shape = RoundedCornerShape(topStart = 10.dp, topEnd = 10.dp),
                            color = c.accentYellow,
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(horizontal = 8.dp, vertical = 8.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Text("#", color = c.onYellow, fontSize = 11.sp, fontWeight = FontWeight.Black, modifier = Modifier.width(26.dp), textAlign = TextAlign.Center)
                                Text("NHÂN VIÊN", color = c.onYellow, fontSize = 11.sp, fontWeight = FontWeight.Black, modifier = Modifier.weight(1f))
                                Text("DT EVENT", color = c.onYellow, fontSize = 11.sp, fontWeight = FontWeight.Black, modifier = Modifier.width(86.dp), textAlign = TextAlign.End)
                                Text("% HT", color = c.onYellow, fontSize = 11.sp, fontWeight = FontWeight.Black, modifier = Modifier.width(66.dp), textAlign = TextAlign.End)
                            }
                        }
                    }

                    items(activeReport.rows, key = { "ev-${activeReport.event.id}-${it.maKey}" }) { row ->
                        IosEventRankRow(
                            row = row,
                            onClick = { inspectedEventRow = row to activeReport.cacNgayCoSo },
                        )
                    }
                }
            }

            // ==================== SỨC KHỎE ĐỘI NGŨ ====================
            else -> {
                item {
                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            HealthStatBox("KHỎE MẠNH (≥95%)", "${rk.soNVKhoe} NV", c.success, Modifier.weight(1f))
                            HealthStatBox("TRUNG BÌNH (75–94%)", "${rk.soNVTrungBinh} NV", c.warning, Modifier.weight(1f))
                        }
                        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            HealthStatBox("CẦN BỨT TỐC (<75%)", "${rk.soNVYeu} NV", c.danger, Modifier.weight(1f))
                            HealthStatBox("ĐIỂM TB TOÀN ĐỘI", DmxCalculator.fmtPct(rk.tbSucKhoe, 2), c.primary, Modifier.weight(1f))
                        }
                    }
                }

                val weakList = rk.rows.filter { it.diemSucKhoe < 75.0 }.sortedBy { it.diemSucKhoe }
                if (weakList.isNotEmpty()) {
                    item {
                        Surface(
                            shape = RoundedCornerShape(12.dp),
                            color = c.warningBg,
                            border = BorderStroke(1.dp, c.warningBar.copy(alpha = 0.45f)),
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Column(
                                modifier = Modifier.padding(11.dp),
                                verticalArrangement = Arrangement.spacedBy(6.dp),
                            ) {
                                Text(
                                    text = "⚠️ Nhân sự cần kèm cặp (${weakList.size} NV dưới 75%):",
                                    color = c.warning,
                                    fontSize = 12.5.sp,
                                    fontWeight = FontWeight.Black,
                                )
                                weakList.forEach { nv ->
                                    Row(
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .clip(RoundedCornerShape(8.dp))
                                            .background(c.surface)
                                            .clickable { inspectedEmployee = nv }
                                            .padding(horizontal = 10.dp, vertical = 7.dp),
                                        horizontalArrangement = Arrangement.SpaceBetween,
                                    ) {
                                        Text("${nv.hoTen} (${nv.maNV})", color = c.title, fontSize = 12.5.sp, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f))
                                        Text(DmxCalculator.fmtPct(nv.diemSucKhoe, 1), color = c.danger, fontSize = 12.5.sp, fontWeight = FontWeight.Black)
                                    }
                                }
                            }
                        }
                    }
                }

                items(rk.rows.sortedByDescending { it.diemSucKhoe }, key = { "sk-${it.maKey}" }) { nv ->
                    val (bg, fg) = when {
                        nv.diemSucKhoe >= 95.0 -> c.successBg to c.success
                        nv.diemSucKhoe >= 75.0 -> c.warningPill to c.warning
                        else -> c.dangerPill to c.danger
                    }
                    Surface(
                        shape = RoundedCornerShape(10.dp),
                        color = c.surface,
                        border = BorderStroke(1.dp, c.border),
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(10.dp))
                            .clickable { inspectedEmployee = nv },
                    ) {
                        Row(
                            modifier = Modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 9.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Column(modifier = Modifier.weight(1f).padding(end = 8.dp)) {
                                Text(nv.hoTen, color = c.title, fontSize = 13.sp, fontWeight = FontWeight.Bold)
                                Text("ID: ${nv.maNV} • DT QĐ: ${DmxCalculator.fmtNum(nv.dtQD)} tr • Đạt ${nv.soMonDat}/${nv.tongMonGiao} môn", color = c.muted, fontSize = 11.sp)
                            }
                            StatusPill(DmxCalculator.fmtPct(nv.diemSucKhoe, 1), bg, fg)
                        }
                    }
                }
            }
        }
    }

    inspectedEmployee?.let { nv ->
        EmployeeHealthModal(
            nv = nv,
            totalStaff = rk.totalStaff,
            dateYmd = state.selectedDate,
            isRealtime = isRt,
            onDismiss = { inspectedEmployee = null },
            onExportPng = { onExportEmployeePng(nv) },
        )
    }

    inspectedEventRow?.let { (row, days) ->
        EventStaffDailyDialog(
            row = row,
            days = days,
            onDismiss = { inspectedEventRow = null },
        )
    }

    if (showCreateEventDialog) {
        CreateEventDialog(
            defaultDateYmd = state.selectedDate,
            onDismiss = { showCreateEventDialog = false },
            onConfirm = { ten, start, end, tgNv, tgTong ->
                showCreateEventDialog = false
                onCreateEvent(ten, start, end, tgNv, tgTong)
            },
        )
    }

    pendingDeleteEvent?.let { ev ->
        AlertDialog(
            onDismissRequest = { pendingDeleteEvent = null },
            title = { Text("Xóa đợt Event?", fontWeight = FontWeight.ExtraBold) },
            text = { Text("Xóa đợt '${ev.tenEvent}' (${ev.ngayBatDau} → ${ev.ngayKetThuc}) và đồng bộ lên Cloudflare?") },
            confirmButton = {
                Button(
                    onClick = {
                        pendingDeleteEvent = null
                        onDeleteEvent(ev.id)
                    },
                    colors = ButtonDefaults.buttonColors(containerColor = c.danger),
                ) { Text("Xóa Event", fontWeight = FontWeight.Bold) }
            },
            dismissButton = {
                TextButton(onClick = { pendingDeleteEvent = null }) { Text("Hủy") }
            },
        )
    }
}

@Composable
private fun EventControlCard(
    events: List<DotEventNhanVien>,
    activeEvent: DotEventNhanVien?,
    onSelectEvent: (String) -> Unit,
    onOpenCreate: () -> Unit,
    onRequestDelete: (DotEventNhanVien) -> Unit,
    onExportPng: () -> Unit,
) {
    val c = LocalDmxColors.current
    var showMenu by remember { mutableStateOf(false) }

    Surface(
        shape = RoundedCornerShape(12.dp),
        color = c.surface,
        border = BorderStroke(1.dp, c.border),
        modifier = Modifier.fillMaxWidth(),
    ) {
        Column(modifier = Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
            if (events.isNotEmpty() && activeEvent != null) {
                Box {
                    Surface(
                        shape = RoundedCornerShape(9.dp),
                        color = c.surfaceSubtle,
                        border = BorderStroke(1.dp, c.borderStrong),
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(9.dp))
                            .clickable { showMenu = true },
                    ) {
                        Row(
                            modifier = Modifier.padding(horizontal = 10.dp, vertical = 9.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text(
                                text = "🎯 ${activeEvent.tenEvent} (${activeEvent.ngayBatDau} → ${activeEvent.ngayKetThuc})",
                                color = c.title,
                                fontSize = 12.5.sp,
                                fontWeight = FontWeight.ExtraBold,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                                modifier = Modifier.weight(1f),
                            )
                            Icon(Icons.Rounded.KeyboardArrowDown, contentDescription = null, tint = c.primary, modifier = Modifier.size(18.dp))
                        }
                    }
                    DropdownMenu(expanded = showMenu, onDismissRequest = { showMenu = false }) {
                        events.forEach { ev ->
                            DropdownMenuItem(
                                text = {
                                    Text(
                                        text = "${ev.tenEvent} (${ev.ngayBatDau} → ${ev.ngayKetThuc})",
                                        fontWeight = if (ev.id == activeEvent.id) FontWeight.Bold else FontWeight.Normal,
                                        color = if (ev.id == activeEvent.id) c.primary else c.title,
                                    )
                                },
                                onClick = {
                                    showMenu = false
                                    onSelectEvent(ev.id)
                                },
                            )
                        }
                    }
                }
            }

            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                Button(
                    onClick = onOpenCreate,
                    shape = RoundedCornerShape(9.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                    contentPadding = PaddingValues(horizontal = 10.dp, vertical = 6.dp),
                    modifier = Modifier.weight(1f).height(36.dp),
                ) {
                    Icon(Icons.Rounded.Add, contentDescription = null, modifier = Modifier.size(15.dp))
                    Spacer(Modifier.width(3.dp))
                    Text("Tạo Event", fontSize = 12.sp, fontWeight = FontWeight.Bold, maxLines = 1)
                }

                if (activeEvent != null) {
                    OutlinedButton(
                        onClick = onExportPng,
                        shape = RoundedCornerShape(9.dp),
                        contentPadding = PaddingValues(horizontal = 10.dp, vertical = 6.dp),
                        modifier = Modifier.height(36.dp),
                    ) {
                        Icon(Icons.Rounded.Download, contentDescription = null, tint = c.primary, modifier = Modifier.size(15.dp))
                        Spacer(Modifier.width(3.dp))
                        Text("Ảnh PNG", color = c.primaryDark, fontSize = 12.sp, fontWeight = FontWeight.Bold)
                    }
                    OutlinedButton(
                        onClick = { onRequestDelete(activeEvent) },
                        shape = RoundedCornerShape(9.dp),
                        border = BorderStroke(1.dp, c.dangerBar.copy(alpha = 0.5f)),
                        contentPadding = PaddingValues(horizontal = 10.dp, vertical = 6.dp),
                        modifier = Modifier.height(36.dp),
                    ) {
                        Icon(Icons.Rounded.DeleteOutline, contentDescription = "Xóa Event", tint = c.danger, modifier = Modifier.size(16.dp))
                    }
                }
            }
        }
    }
}

@Composable
private fun IosEventRankRow(
    row: EventStaffRow,
    onClick: () -> Unit,
) {
    val c = LocalDmxColors.current
    val rowBg = when {
        row.isTop -> c.warningBg
        row.isBottom -> c.dangerBg
        else -> c.surface
    }
    val (pillBg, pillFg) = when {
        row.daDat -> c.successBg to c.success
        row.phanTramHT >= 70.0 -> c.warningPill to c.warning
        else -> c.dangerPill to c.danger
    }

    Surface(
        shape = RoundedCornerShape(9.dp),
        color = rowBg,
        border = BorderStroke(0.8.dp, c.border),
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(9.dp))
            .clickable(onClick = onClick),
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 8.dp, vertical = 9.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(row.medalText, color = c.title, fontSize = 14.sp, fontWeight = FontWeight.Black, modifier = Modifier.width(26.dp), textAlign = TextAlign.Center)
            Column(modifier = Modifier.weight(1f).padding(horizontal = 4.dp)) {
                Text(row.hoTen, color = c.title, fontSize = 13.sp, fontWeight = FontWeight.ExtraBold, lineHeight = 17.sp)
                Text("id: ${row.maNV} · ${row.soNgayCoSo} ngày có số", color = c.muted, fontSize = 10.5.sp)
            }
            Column(modifier = Modifier.width(86.dp), horizontalAlignment = Alignment.End) {
                Text(DmxCalculator.fmtNum(row.tongDoanhThu), color = c.success, fontSize = 13.5.sp, fontWeight = FontWeight.Black)
                if (row.targetEvent > 0) {
                    Text("/ ${DmxCalculator.fmtNum(row.targetEvent)}", color = c.muted, fontSize = 10.5.sp)
                }
            }
            Box(modifier = Modifier.width(66.dp), contentAlignment = Alignment.CenterEnd) {
                StatusPill(
                    text = if (row.targetEvent > 0) "${DmxCalculator.fmtPct(row.phanTramHT, 0)}${if (row.daDat) " ✓" else ""}" else "--",
                    bg = pillBg,
                    fg = pillFg,
                )
            }
        }
    }
}

@Composable
private fun EventStaffDailyDialog(
    row: EventStaffRow,
    days: List<EventDayMeta>,
    onDismiss: () -> Unit,
) {
    val c = LocalDmxColors.current
    Dialog(onDismissRequest = onDismiss) {
        Surface(
            shape = RoundedCornerShape(16.dp),
            color = c.surface,
            border = BorderStroke(1.dp, c.border),
            modifier = Modifier.fillMaxWidth(),
        ) {
            Column(modifier = Modifier.fillMaxWidth()) {
                Row(
                    modifier = Modifier.fillMaxWidth().background(c.primary).padding(horizontal = 14.dp, vertical = 11.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text("${row.medalText} ${row.hoTen}", color = Color.White, fontSize = 15.sp, fontWeight = FontWeight.Black)
                        Text("ID: ${row.maNV} • Tổng DT Event: ${DmxCalculator.fmtNum(row.tongDoanhThu)} tr", color = Color.White.copy(alpha = 0.88f), fontSize = 11.5.sp)
                    }
                    IconButton(onClick = onDismiss) {
                        Icon(Icons.Rounded.Close, contentDescription = "Đóng", tint = Color.White)
                    }
                }
                Box(modifier = Modifier.fillMaxWidth().height(3.dp).background(c.accentYellow))
                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    if (row.targetEvent > 0) {
                        Text(
                            text = "Target: ${DmxCalculator.fmtNum(row.targetEvent)} tr (${DmxCalculator.fmtPct(row.phanTramHT, 1)})" +
                                if (row.conThieu > 0 && row.trungBinhCanMoiNgay > 0) " • Cần TB ${DmxCalculator.fmtNum(row.trungBinhCanMoiNgay)} tr/ngày" else "",
                            color = c.primaryDark,
                            fontSize = 12.sp,
                            fontWeight = FontWeight.Bold,
                        )
                        HorizontalDivider(color = c.border)
                    }
                    if (days.isEmpty()) {
                        Text("Chưa có dữ liệu Realtime trong khoảng ngày Event.", color = c.muted, fontSize = 12.5.sp)
                    } else {
                        days.forEach { d ->
                            val dt = row.doanhThuTheoNgay[d.ymd] ?: 0.0
                            Row(
                                modifier = Modifier.fillMaxWidth().padding(vertical = 3.dp),
                                horizontalArrangement = Arrangement.SpaceBetween,
                            ) {
                                Text("${d.shortLabel} (${d.weekdayLabel})", color = c.text, fontSize = 12.5.sp, fontWeight = FontWeight.SemiBold)
                                Text(
                                    text = "${DmxCalculator.fmtNum(dt)} tr",
                                    color = if (dt > 0) c.success else c.muted,
                                    fontSize = 12.5.sp,
                                    fontWeight = FontWeight.Bold,
                                )
                            }
                        }
                    }
                }
                Row(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 8.dp),
                    horizontalArrangement = Arrangement.End,
                ) {
                    TextButton(onClick = onDismiss) { Text("Đóng", fontWeight = FontWeight.Bold) }
                }
            }
        }
    }
}

@Composable
private fun CreateEventDialog(
    defaultDateYmd: String,
    onDismiss: () -> Unit,
    onConfirm: (ten: String, startYmd: String, endYmd: String, targetPerStaff: Double, targetTotal: Double) -> Unit,
) {
    val c = LocalDmxColors.current
    var tenEvent by remember { mutableStateOf("EVENT BỨT PHÁ") }
    var ngayBatDau by remember { mutableStateOf(defaultDateYmd) }
    var ngayKetThuc by remember { mutableStateOf(defaultDateYmd) }
    var targetTongStr by remember { mutableStateOf("") }
    var targetNvStr by remember { mutableStateOf("") }
    var errorMsg by remember { mutableStateOf<String?>(null) }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("🎯 Tạo đợt Event Nhân viên", fontWeight = FontWeight.ExtraBold, fontSize = 16.sp) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedTextField(
                    value = tenEvent,
                    onValueChange = { tenEvent = it },
                    label = { Text("Tên đợt Event") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(
                        value = ngayBatDau,
                        onValueChange = { ngayBatDau = it },
                        label = { Text("Từ (YYYY-MM-DD)") },
                        singleLine = true,
                        modifier = Modifier.weight(1f),
                    )
                    OutlinedTextField(
                        value = ngayKetThuc,
                        onValueChange = { ngayKetThuc = it },
                        label = { Text("Đến (YYYY-MM-DD)") },
                        singleLine = true,
                        modifier = Modifier.weight(1f),
                    )
                }
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(
                        value = targetTongStr,
                        onValueChange = { targetTongStr = it },
                        label = { Text("Target tổng (tr)") },
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                        singleLine = true,
                        modifier = Modifier.weight(1f),
                    )
                    OutlinedTextField(
                        value = targetNvStr,
                        onValueChange = { targetNvStr = it },
                        label = { Text("Target/NV (tr)") },
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                        singleLine = true,
                        modifier = Modifier.weight(1f),
                    )
                }
                errorMsg?.let { err ->
                    Text(err, color = c.danger, fontSize = 11.5.sp, fontWeight = FontWeight.Bold)
                }
            }
        },
        confirmButton = {
            Button(
                onClick = {
                    val dateRx = Regex("^\\d{4}-\\d{2}-\\d{2}$")
                    if (tenEvent.trim().isEmpty()) {
                        errorMsg = "Vui lòng nhập tên đợt Event."
                        return@Button
                    }
                    if (!ngayBatDau.trim().matches(dateRx) || !ngayKetThuc.trim().matches(dateRx)) {
                        errorMsg = "Ngày cần đúng định dạng YYYY-MM-DD (VD: 2026-12-20)."
                        return@Button
                    }
                    val tgTong = targetTongStr.trim().replace(",", ".").toDoubleOrNull() ?: 0.0
                    val tgNv = targetNvStr.trim().replace(",", ".").toDoubleOrNull() ?: 0.0
                    onConfirm(tenEvent.trim(), ngayBatDau.trim(), ngayKetThuc.trim(), tgNv, tgTong)
                },
                colors = ButtonDefaults.buttonColors(containerColor = c.primary),
            ) {
                Text("Lưu Event", fontWeight = FontWeight.Bold)
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) { Text("Hủy") }
        },
    )
}

@Composable
private fun HealthStatBox(label: String, value: String, color: Color, modifier: Modifier = Modifier) {
    val c = LocalDmxColors.current
    Surface(
        shape = RoundedCornerShape(10.dp),
        color = c.surface,
        border = BorderStroke(1.dp, c.border),
        modifier = modifier,
    ) {
        Column(modifier = Modifier.padding(horizontal = 10.dp, vertical = 9.dp)) {
            Text(label, color = c.muted, fontSize = 9.5.sp, fontWeight = FontWeight.Bold)
            Spacer(Modifier.height(2.dp))
            Text(value, color = color, fontSize = 17.sp, fontWeight = FontWeight.Black)
        }
    }
}

@Composable
private fun IosStaffRankRow(
    nv: EmployeeRankRow,
    isRealtime: Boolean,
    onOpenDetail: () -> Unit,
    onDownloadSk: () -> Unit,
) {
    val c = LocalDmxColors.current
    val rowBg = when {
        nv.isTop -> c.warningBg
        nv.isBottom -> c.dangerBg
        else -> c.surface
    }
    val htDt = nv.phanTramHTDT ?: 0.0
    val htDtColor = when {
        htDt >= 100.0 -> c.success
        htDt >= 80.0 -> c.warning
        else -> c.danger
    }

    Surface(
        shape = RoundedCornerShape(9.dp),
        color = rowBg,
        border = BorderStroke(0.8.dp, c.border),
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(9.dp))
            .clickable(onClick = onOpenDetail),
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 8.dp, vertical = 9.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(nv.medalText, color = c.title, fontSize = 14.sp, fontWeight = FontWeight.Black, modifier = Modifier.width(26.dp), textAlign = TextAlign.Center)
            Column(modifier = Modifier.weight(1f).padding(horizontal = 4.dp)) {
                Text(nv.hoTen, color = c.title, fontSize = 13.sp, fontWeight = FontWeight.ExtraBold, lineHeight = 17.sp)
                Text("id: ${nv.maNV} · ${DmxCalculator.fmtPct(nv.phanTramTiTrong, 1)}", color = c.muted, fontSize = 10.5.sp)
            }
            Column(modifier = Modifier.width(84.dp), horizontalAlignment = Alignment.End) {
                nv.badgeDT?.let { b ->
                    Surface(shape = RoundedCornerShape(5.dp), color = if (b.isTop) c.successBar else c.dangerBar) {
                        Text(b.text, color = Color.White, fontSize = 9.sp, fontWeight = FontWeight.ExtraBold, modifier = Modifier.padding(horizontal = 5.dp, vertical = 1.dp))
                    }
                    Spacer(Modifier.height(2.dp))
                }
                Text(DmxCalculator.fmtNum(nv.dtQD), color = c.title, fontSize = 13.sp, fontWeight = FontWeight.ExtraBold)
                Text(nv.phanTramHTDT?.let { DmxCalculator.fmtPct(it, 1) } ?: "--", color = htDtColor, fontSize = 10.5.sp, fontWeight = FontWeight.Bold)
            }
            Column(modifier = Modifier.width(82.dp), horizontalAlignment = Alignment.End) {
                if (isRealtime) {
                    Text("${DmxCalculator.fmtNum(nv.soLuong, 0)} đơn", color = c.title, fontSize = 12.sp, fontWeight = FontWeight.Bold)
                } else {
                    Text(DmxCalculator.fmtPct(nv.phanTramHTTB, 1), color = c.title, fontSize = 12.5.sp, fontWeight = FontWeight.ExtraBold)
                    Text("${nv.soMonDat}/${nv.tongMonGiao} môn", color = c.muted, fontSize = 10.5.sp)
                }
                Spacer(Modifier.height(3.dp))
                Surface(
                    shape = RoundedCornerShape(6.dp),
                    color = c.surface,
                    border = BorderStroke(1.dp, c.borderStrong),
                    modifier = Modifier.clip(RoundedCornerShape(6.dp)).clickable(onClick = onDownloadSk),
                ) {
                    Text("Ảnh SK", color = c.primaryDark, fontSize = 10.sp, fontWeight = FontWeight.ExtraBold, modifier = Modifier.padding(horizontal = 7.dp, vertical = 2.dp))
                }
            }
        }
    }
}

@Composable
private fun EmployeeHealthModal(
    nv: EmployeeRankRow,
    totalStaff: Int,
    dateYmd: String,
    isRealtime: Boolean,
    onDismiss: () -> Unit,
    onExportPng: () -> Unit,
) {
    val c = LocalDmxColors.current
    val skColor = when {
        nv.diemSucKhoe >= 95.0 -> c.success
        nv.diemSucKhoe >= 75.0 -> c.warning
        else -> c.danger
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
                .heightIn(max = 690.dp),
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
                        Text("${nv.medalText} ${nv.hoTen} (id: ${nv.maNV})", color = Color.White, fontSize = 15.sp, fontWeight = FontWeight.Black)
                        Text("Hạng #${nv.rank}/$totalStaff • ${if (isRealtime) "Realtime" else "Lũy kế"} • $dateYmd", color = Color.White.copy(alpha = 0.88f), fontSize = 11.5.sp)
                    }
                    IconButton(onClick = onDismiss) {
                        Icon(Icons.Rounded.Close, contentDescription = "Đóng", tint = Color.White)
                    }
                }
                Box(modifier = Modifier.fillMaxWidth().height(3.dp).background(c.accentYellow))

                Column(modifier = Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        HealthStatBox("DT QUY ĐỔI", "${DmxCalculator.fmtNum(nv.dtQD)} tr", c.success, Modifier.weight(1f))
                        HealthStatBox("ĐIỂM SỨC KHỎE", DmxCalculator.fmtPct(nv.diemSucKhoe, 2), skColor, Modifier.weight(1f))
                    }
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        HealthStatBox("MÔN ĐẠT", "${nv.soMonDat}/${nv.tongMonGiao} môn", c.primary, Modifier.weight(1f))
                        HealthStatBox("ĐƠN & GIỜ CÔNG", "${DmxCalculator.fmtNum(nv.soLuong, 0)} đơn · ${DmxCalculator.fmtNum(nv.gioCongTaiST, 0)}h", c.title, Modifier.weight(1f))
                    }
                }

                LazyColumn(
                    modifier = Modifier.fillMaxWidth().weight(1f, fill = false),
                    contentPadding = PaddingValues(horizontal = 10.dp, vertical = 4.dp),
                    verticalArrangement = Arrangement.spacedBy(5.dp),
                ) {
                    items(nv.chiTietMon, key = { it.khoaMon + it.tenMon }) { m ->
                        val ratio = (min(100.0, max(0.0, m.phanTramHT)) / 100.0).toFloat()
                        val tint = when {
                            m.daDat -> Color(0xFF22C55E).copy(alpha = 0.2f)
                            m.phanTramHT >= 70 -> Color(0xFFF59E0B).copy(alpha = 0.18f)
                            else -> Color(0xFF3B82F6).copy(alpha = 0.12f)
                        }
                        Surface(
                            shape = RoundedCornerShape(9.dp),
                            color = c.surface,
                            border = BorderStroke(1.dp, c.border),
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Box(modifier = Modifier.fillMaxWidth()) {
                                if (ratio > 0.01f) {
                                    Box(modifier = Modifier.matchParentSize()) {
                                        Box(modifier = Modifier.fillMaxHeight().fillMaxWidth(ratio).background(tint))
                                    }
                                }
                                Row(
                                    modifier = Modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 9.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Text(m.tenMon, color = c.title, fontSize = 12.5.sp, fontWeight = FontWeight.Bold, modifier = Modifier.weight(1f).padding(end = 6.dp))
                                    Text("${DmxCalculator.fmtNum(m.thucHien)} / ${DmxCalculator.fmtNum(m.targetCaNhan)}", color = c.text, fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold, modifier = Modifier.padding(end = 6.dp))
                                    StatusPill(
                                        text = DmxCalculator.fmtPct(m.phanTramHT, 1),
                                        bg = if (m.daDat) c.successBg else if (m.phanTramHT >= 70) c.warningPill else c.dangerPill,
                                        fg = if (m.daDat) c.success else if (m.phanTramHT >= 70) c.warning else c.danger,
                                    )
                                }
                            }
                        }
                    }
                }

                Row(
                    modifier = Modifier.fillMaxWidth().background(c.surfaceSubtle).padding(10.dp),
                    horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.End),
                ) {
                    Button(
                        onClick = onExportPng,
                        shape = RoundedCornerShape(10.dp),
                        colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                    ) {
                        Icon(Icons.Rounded.Download, contentDescription = null, modifier = Modifier.size(16.dp))
                        Spacer(Modifier.width(5.dp))
                        Text("Tải ảnh Sức khỏe PNG", fontSize = 12.5.sp, fontWeight = FontWeight.Bold)
                    }
                    OutlinedButton(onClick = onDismiss, shape = RoundedCornerShape(10.dp)) {
                        Text("Đóng", fontSize = 12.5.sp)
                    }
                }
            }
        }
    }
}
