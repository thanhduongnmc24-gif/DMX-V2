package com.thanhduong.dmxhub.ui.screens

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.CheckBox
import androidx.compose.material.icons.rounded.CheckBoxOutlineBlank
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.KeyboardArrowUp
import androidx.compose.material.icons.rounded.Link
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Schedule
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.thanhduong.dmxhub.data.model.LichGuiBaoCaoDMX
import com.thanhduong.dmxhub.ui.components.IosSegmentedControl
import com.thanhduong.dmxhub.ui.components.StatusPill
import com.thanhduong.dmxhub.ui.state.DmxUiState
import com.thanhduong.dmxhub.ui.theme.LocalDmxColors

private val LINE_IMAGE_CONTENTS: List<Pair<String, String>> = listOf(
    "luyke_du_kien" to "Lũy kế — % dự kiến cuối tháng",
    "doanhthu_thidua_luyke" to "Doanh thu & thi đua lũy kế",
    "doanhthu_thidua_realtime" to "Doanh thu & thi đua realtime",
    "xep_hang_nv_realtime" to "Bảng xếp hạng nhân viên realtime",
    "xep_hang_nv_luyke" to "Bảng xếp hạng nhân viên lũy kế",
    "bieu_do_realtime_thang" to "Biểu đồ realtime tháng",
    "bieu_do_suc_khoe_nv" to "Biểu đồ sức khỏe nhân viên",
    "cac_event_dang_chay" to "🏆 Các Event (đang diễn ra hôm nay)",
    "cac_nhom_theo_doi" to "🎯 Các nhóm theo dõi (đang diễn ra hôm nay)",
)

private val WEEKDAY_LABELS = listOf("T2", "T3", "T4", "T5", "T6", "T7", "CN")

private const val PREFIX_TEXT_V1 = "dmx_text_v1:"
private const val TOKEN_TONG_QUAN = "dmx_text_v1:__TONG_QUAN_DAU_CA__"

/**
 * Exact replica of iOS ManHinhGuiBaoCao.swift:
 * - Permission lock banner if !canUseBotLine
 * - Collapsible "Kết nối Bot LINE & Gắn nhóm" (hidden by default!)
 * - Automatic LINE Bot Schedule builder + saved schedule manager synced with Worker
 */
@Composable
fun LineReportScreen(
    state: DmxUiState,
    onRefreshConfig: () -> Unit,
    onGenerateGroupCode: () -> Unit,
    onLinkPersonalCode: (String) -> Unit,
    onCopyText: (String, String) -> Unit,
    onSaveSchedule: (groupId: String, gio: String, cacThu: List<Int>, cacNoiDung: List<String>, kieuGui: String) -> Unit,
    onToggleSchedule: (LichGuiBaoCaoDMX, Boolean) -> Unit,
    onDeleteSchedule: (String) -> Unit,
) {
    val c = LocalDmxColors.current
    val canUseBot = state.session?.canUseBotLine == true && (state.lineAllowedByServer ?: true)

    LaunchedEffect(state.selectedStoreId) {
        onRefreshConfig()
    }

    var showConnectPanel by remember { mutableStateOf(false) }
    var personalCodeInput by remember { mutableStateOf("") }

    var selectedGroupId by remember(state.lineGroups) {
        mutableStateOf(state.lineGroups.firstOrNull()?.lineGroupId.orEmpty())
    }
    var showGroupDropdown by remember { mutableStateOf(false) }
    var timeInput by remember { mutableStateOf("08:00") }
    var sendTypeIdx by remember { mutableIntStateOf(0) } // 0 = Ảnh báo cáo, 1 = Văn bản
    var textSubModeIdx by remember { mutableIntStateOf(0) } // 0 = Tự nhập, 1 = Tổng quan Đầu ca
    var customTextInput by remember { mutableStateOf("") }
    var selectedDays by remember { mutableStateOf(setOf(1, 2, 3, 4, 5, 6, 7)) }
    var selectedContents by remember { mutableStateOf(setOf("luyke_du_kien")) }

    val selectedGroup = state.lineGroups.firstOrNull { it.lineGroupId == selectedGroupId } ?: state.lineGroups.firstOrNull()

    LazyColumn(
        modifier = Modifier.fillMaxSize().background(c.bg),
        contentPadding = PaddingValues(10.dp),
        verticalArrangement = Arrangement.spacedBy(9.dp),
    ) {
        // 0. Permission Lock Banner
        if (!canUseBot) {
            item {
                Surface(
                    shape = RoundedCornerShape(12.dp),
                    color = c.dangerBg,
                    border = BorderStroke(1.dp, c.dangerBar.copy(alpha = 0.45f)),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Row(
                        modifier = Modifier.padding(12.dp),
                        verticalAlignment = Alignment.Top,
                    ) {
                        Icon(Icons.Rounded.Lock, contentDescription = null, tint = c.danger, modifier = Modifier.size(20.dp))
                        Spacer(Modifier.width(8.dp))
                        Text(
                            text = "Tài khoản của bạn chưa được Admin cấp quyền dùng Bot LINE (Bot OA & Bot VPS). Vui lòng liên hệ Admin bật quyền trong mục Quản trị.",
                            color = c.danger,
                            fontSize = 12.5.sp,
                            fontWeight = FontWeight.Bold,
                        )
                    }
                }
            }
        }

        // 1. Collapsible "Kết nối Bot LINE & Gắn nhóm" (exact iOS khungKetNoiNhom)
        item {
            Surface(
                shape = RoundedCornerShape(12.dp),
                color = c.surface,
                border = BorderStroke(1.dp, c.border),
                modifier = Modifier.fillMaxWidth(),
            ) {
                Column(modifier = Modifier.fillMaxWidth()) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clickable { showConnectPanel = !showConnectPanel }
                            .padding(horizontal = 12.dp, vertical = 11.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Icon(Icons.Rounded.Link, contentDescription = null, tint = c.primary, modifier = Modifier.size(19.dp))
                        Spacer(Modifier.width(8.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = "Kết nối Bot LINE & Gắn nhóm (OA + VPS)",
                                color = c.title,
                                fontSize = 13.sp,
                                fontWeight = FontWeight.ExtraBold,
                            )
                            Text(
                                text = "Đã gắn ${state.lineGroups.size} nhóm LINE • ${state.activeStore?.shortTitle ?: "Siêu thị ĐMX"}",
                                color = c.muted,
                                fontSize = 11.sp,
                            )
                        }
                        Icon(
                            imageVector = if (showConnectPanel) Icons.Rounded.KeyboardArrowUp else Icons.Rounded.KeyboardArrowDown,
                            contentDescription = null,
                            tint = c.primary,
                        )
                    }

                    AnimatedVisibility(visible = showConnectPanel) {
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .background(c.surfaceSubtle)
                                .padding(12.dp),
                            verticalArrangement = Arrangement.spacedBy(10.dp),
                        ) {
                            // Unified Group Code (1 code binds both OA & VPS)
                            Text(
                                text = "1. Gắn nhóm LINE hợp nhất (1 mã gắn cả Bot OA & Bot VPS)",
                                color = c.title,
                                fontSize = 12.sp,
                                fontWeight = FontWeight.ExtraBold,
                            )
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                Button(
                                    onClick = onGenerateGroupCode,
                                    enabled = canUseBot && !state.isLoadingLine,
                                    shape = RoundedCornerShape(9.dp),
                                    colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                                    modifier = Modifier.weight(1f),
                                ) {
                                    Text("Tạo mã gắn nhóm 6 số", fontSize = 12.sp, fontWeight = FontWeight.Bold)
                                }
                                OutlinedButton(
                                    onClick = onRefreshConfig,
                                    enabled = !state.isLoadingLine,
                                    shape = RoundedCornerShape(9.dp),
                                ) {
                                    Icon(Icons.Rounded.Refresh, contentDescription = "Làm mới", modifier = Modifier.size(17.dp))
                                }
                            }

                            if (state.lineGroupCode.isNotBlank()) {
                                val cmd = "@dmx gan ${state.lineGroupCode}"
                                Surface(
                                    shape = RoundedCornerShape(9.dp),
                                    color = c.headerSubtle,
                                    border = BorderStroke(1.dp, c.borderBlueLight),
                                    modifier = Modifier.fillMaxWidth(),
                                ) {
                                    Row(
                                        modifier = Modifier.padding(horizontal = 10.dp, vertical = 9.dp),
                                        verticalAlignment = Alignment.CenterVertically,
                                    ) {
                                        Column(modifier = Modifier.weight(1f)) {
                                            Text(cmd, color = c.primaryDark, fontSize = 15.sp, fontWeight = FontWeight.Black)
                                            Text("Gửi lệnh này vào nhóm LINE trong 15 phút để gắn nhóm.", color = c.muted, fontSize = 10.5.sp)
                                        }
                                        IconButton(onClick = { onCopyText("lệnh gắn nhóm", cmd) }) {
                                            Icon(Icons.Rounded.ContentCopy, contentDescription = "Sao chép", tint = c.primary)
                                        }
                                    }
                                }
                            }

                            HorizontalDivider(color = c.border)

                            // Personal 6-digit LINE linking
                            Text(
                                text = "2. Liên kết tài khoản LINE cá nhân (nhận tin nhắn 1-1)",
                                color = c.title,
                                fontSize = 12.sp,
                                fontWeight = FontWeight.ExtraBold,
                            )
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(8.dp),
                            ) {
                                OutlinedTextField(
                                    value = personalCodeInput,
                                    onValueChange = { personalCodeInput = it.filter { ch -> ch.isDigit() }.take(6) },
                                    placeholder = { Text("Nhập mã 6 số từ Bot LINE...", fontSize = 12.sp) },
                                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                                    singleLine = true,
                                    modifier = Modifier.weight(1f),
                                )
                                Button(
                                    onClick = {
                                        if (personalCodeInput.length == 6) {
                                            onLinkPersonalCode(personalCodeInput)
                                            personalCodeInput = ""
                                        }
                                    },
                                    enabled = canUseBot && personalCodeInput.length == 6 && !state.isLoadingLine,
                                    shape = RoundedCornerShape(9.dp),
                                    colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                                ) {
                                    Text("Liên kết", fontSize = 12.sp, fontWeight = FontWeight.Bold)
                                }
                            }
                        }
                    }
                }
            }
        }

        // 2. Schedule Builder Card (LỊCH GỬI TỰ ĐỘNG)
        item {
            Surface(
                shape = RoundedCornerShape(12.dp),
                color = c.surface,
                border = BorderStroke(1.dp, c.border),
                modifier = Modifier.fillMaxWidth(),
            ) {
                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(9.dp)) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Icon(Icons.Rounded.Schedule, contentDescription = null, tint = c.primary, modifier = Modifier.size(18.dp))
                        Spacer(Modifier.width(6.dp))
                        Text("LỊCH GỬI TỰ ĐỘNG", color = c.title, fontSize = 13.sp, fontWeight = FontWeight.Black, modifier = Modifier.weight(1f))
                        StatusPill("Bot VPS", c.headerSubtle, c.primaryDark)
                    }

                    // Group picker + HH:mm time
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        Box(modifier = Modifier.weight(1f)) {
                            Surface(
                                shape = RoundedCornerShape(9.dp),
                                color = c.surfaceSubtle,
                                border = BorderStroke(1.dp, c.borderStrong),
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .height(48.dp)
                                    .clip(RoundedCornerShape(9.dp))
                                    .clickable(enabled = state.lineGroups.isNotEmpty()) { showGroupDropdown = true },
                            ) {
                                Row(
                                    modifier = Modifier.padding(horizontal = 10.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Text(
                                        text = selectedGroup?.tenNhom?.ifBlank { selectedGroup.lineGroupId } ?: "Chưa có nhóm LINE",
                                        color = if (selectedGroup != null) c.title else c.muted,
                                        fontSize = 12.5.sp,
                                        fontWeight = FontWeight.Bold,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                        modifier = Modifier.weight(1f),
                                    )
                                    Icon(Icons.Rounded.KeyboardArrowDown, contentDescription = null, tint = c.primary)
                                }
                            }
                            DropdownMenu(expanded = showGroupDropdown, onDismissRequest = { showGroupDropdown = false }) {
                                state.lineGroups.forEach { g ->
                                    DropdownMenuItem(
                                        text = { Text(g.tenNhom.ifBlank { g.lineGroupId }) },
                                        onClick = {
                                            showGroupDropdown = false
                                            selectedGroupId = g.lineGroupId
                                        },
                                    )
                                }
                            }
                        }

                        OutlinedTextField(
                            value = timeInput,
                            onValueChange = { raw ->
                                val filtered = raw.filter { it.isDigit() || it == ':' }.take(5)
                                timeInput = filtered
                            },
                            label = { Text("Giờ (HH:mm)", fontSize = 10.sp) },
                            singleLine = true,
                            modifier = Modifier.width(108.dp),
                        )
                    }

                    // Send type: Image | Text
                    IosSegmentedControl(
                        labels = listOf("🖼️ Ảnh báo cáo", "📝 Văn bản"),
                        selectedIndex = sendTypeIdx,
                        onSelect = { sendTypeIdx = it },
                    )

                    // Weekdays T2..CN
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(4.dp),
                    ) {
                        WEEKDAY_LABELS.forEachIndexed { idx, label ->
                            val dayCode = idx + 1
                            val active = dayCode in selectedDays
                            Surface(
                                shape = RoundedCornerShape(8.dp),
                                color = if (active) c.primary else c.surfaceSubtle,
                                border = BorderStroke(1.dp, if (active) c.primary else c.borderStrong),
                                modifier = Modifier
                                    .weight(1f)
                                    .clip(RoundedCornerShape(8.dp))
                                    .clickable {
                                        selectedDays = if (active && selectedDays.size > 1) {
                                            selectedDays - dayCode
                                        } else {
                                            selectedDays + dayCode
                                        }
                                    },
                            ) {
                                Box(modifier = Modifier.padding(vertical = 7.dp), contentAlignment = Alignment.Center) {
                                    Text(
                                        text = label,
                                        color = if (active) Color.White else c.text,
                                        fontSize = 11.5.sp,
                                        fontWeight = FontWeight.ExtraBold,
                                    )
                                }
                            }
                        }
                    }

                    // Content options
                    if (sendTypeIdx == 0) {
                        Text("CHỌN BÁO CÁO ẢNH (CHỌN NHIỀU)", color = c.muted, fontSize = 10.5.sp, fontWeight = FontWeight.Bold)
                        Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                            LINE_IMAGE_CONTENTS.forEach { (id, title) ->
                                val checked = id in selectedContents
                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clip(RoundedCornerShape(8.dp))
                                        .background(if (checked) c.headerSubtle else c.surfaceSubtle)
                                        .clickable {
                                            selectedContents = if (checked) selectedContents - id else selectedContents + id
                                        }
                                        .padding(horizontal = 9.dp, vertical = 7.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Icon(
                                        imageVector = if (checked) Icons.Rounded.CheckBox else Icons.Rounded.CheckBoxOutlineBlank,
                                        contentDescription = null,
                                        tint = if (checked) c.primary else c.muted,
                                        modifier = Modifier.size(18.dp),
                                    )
                                    Spacer(Modifier.width(8.dp))
                                    Text(
                                        text = title,
                                        color = if (checked) c.primaryDark else c.text,
                                        fontSize = 12.sp,
                                        fontWeight = if (checked) FontWeight.Bold else FontWeight.Medium,
                                    )
                                }
                            }
                        }
                    } else {
                        IosSegmentedControl(
                            labels = listOf("✍️ Văn bản tự nhập", "📊 Tổng quan (Đầu ca)"),
                            selectedIndex = textSubModeIdx,
                            onSelect = { textSubModeIdx = it },
                        )
                        if (textSubModeIdx == 0) {
                            OutlinedTextField(
                                value = customTextInput,
                                onValueChange = { customTextInput = it.take(1000) },
                                placeholder = { Text("Nhập nội dung văn bản cần bot gửi tự động vào nhóm LINE...", fontSize = 12.sp) },
                                minLines = 3,
                                maxLines = 5,
                                modifier = Modifier.fillMaxWidth(),
                            )
                        } else {
                            Surface(
                                shape = RoundedCornerShape(9.dp),
                                color = c.headerSubtle,
                                modifier = Modifier.fillMaxWidth(),
                            ) {
                                Text(
                                    text = "Tự động tổng hợp và gửi Báo cáo kinh doanh Đầu ca (Doanh thu lũy kế, Top 5 nhóm hàng tốt/kém, Top 5 nhân viên) theo số liệu mới nhất.",
                                    color = c.primaryDark,
                                    fontSize = 12.sp,
                                    modifier = Modifier.padding(10.dp),
                                )
                            }
                        }
                    }

                    // Save Schedule button
                    val validTime = timeInput.matches(Regex("^([01]?\\d|2[0-3]):[0-5]\\d$"))
                    val normalizedTime = if (timeInput.length == 4 && timeInput[1] == ':') "0$timeInput" else timeInput
                    val canSave = canUseBot && selectedGroup != null && validTime && selectedDays.isNotEmpty() &&
                        (if (sendTypeIdx == 0) selectedContents.isNotEmpty() else (textSubModeIdx == 1 || customTextInput.trim().isNotEmpty()))

                    Button(
                        onClick = {
                            val groupId = selectedGroup?.lineGroupId ?: return@Button
                            val contents = if (sendTypeIdx == 0) {
                                selectedContents.toList()
                            } else if (textSubModeIdx == 1) {
                                listOf(TOKEN_TONG_QUAN)
                            } else {
                                listOf("$PREFIX_TEXT_V1${customTextInput.trim()}")
                            }
                            onSaveSchedule(
                                groupId,
                                normalizedTime,
                                selectedDays.sorted(),
                                contents,
                                if (sendTypeIdx == 1) "text" else "anh",
                            )
                        },
                        enabled = canSave && !state.isLoadingLine,
                        shape = RoundedCornerShape(10.dp),
                        colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                        modifier = Modifier.fillMaxWidth().height(42.dp),
                    ) {
                        if (state.isLoadingLine) {
                            CircularProgressIndicator(modifier = Modifier.size(18.dp), strokeWidth = 2.dp, color = Color.White)
                        } else {
                            Icon(Icons.Rounded.CheckCircle, contentDescription = null, modifier = Modifier.size(17.dp))
                            Spacer(Modifier.width(6.dp))
                            Text("Lưu lịch gửi tự động", fontWeight = FontWeight.ExtraBold)
                        }
                    }
                }
            }
        }

        // 3. Existing Schedules Section
        item {
            Row(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 4.dp, vertical = 2.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween,
            ) {
                Text(
                    text = "LỊCH ĐÃ CÀI (${state.lineSchedules.size})",
                    color = c.subtext,
                    fontSize = 11.5.sp,
                    fontWeight = FontWeight.Black,
                )
                if (state.isLoadingLine) {
                    CircularProgressIndicator(modifier = Modifier.size(14.dp), strokeWidth = 2.dp, color = c.primary)
                }
            }
        }

        if (state.lineSchedules.isEmpty()) {
            item {
                Surface(
                    shape = RoundedCornerShape(10.dp),
                    color = c.surface,
                    border = BorderStroke(1.dp, c.border),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Text(
                        text = "Chưa có lịch gửi tự động nào cho siêu thị này.",
                        color = c.muted,
                        fontSize = 12.5.sp,
                        modifier = Modifier.padding(18.dp),
                    )
                }
            }
        } else {
            items(state.lineSchedules, key = { it.id }) { lich ->
                val groupName = state.lineGroups.firstOrNull { it.lineGroupId == lich.lineGroupId }?.tenNhom
                    ?.ifBlank { lich.lineGroupId } ?: lich.lineGroupId
                val daysTxt = if (lich.cacThu.size >= 7) "Hàng ngày" else lich.cacThu.sorted().mapNotNull { WEEKDAY_LABELS.getOrNull(it - 1) }.joinToString(", ")
                val contentDesc = lich.cacNoiDung.joinToString(" • ") { raw ->
                    when {
                        raw == TOKEN_TONG_QUAN -> "Báo cáo Đầu ca tự động"
                        raw.startsWith(PREFIX_TEXT_V1) -> raw.removePrefix(PREFIX_TEXT_V1).take(55)
                        else -> LINE_IMAGE_CONTENTS.firstOrNull { it.first == raw }?.second ?: raw
                    }
                }

                Surface(
                    shape = RoundedCornerShape(11.dp),
                    color = c.surface,
                    border = BorderStroke(1.dp, c.border),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth().padding(horizontal = 11.dp, vertical = 10.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Column(modifier = Modifier.weight(1f).padding(end = 8.dp), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                Text("⏰ ${lich.gio}", color = c.primary, fontSize = 15.sp, fontWeight = FontWeight.Black)
                                StatusPill(
                                    text = if (lich.isTextMode) "Văn bản" else "Ảnh",
                                    bg = if (lich.isTextMode) c.warningPill else c.headerSubtle,
                                    fg = if (lich.isTextMode) c.warning else c.primaryDark,
                                )
                                Text(daysTxt, color = c.muted, fontSize = 11.sp, fontWeight = FontWeight.SemiBold)
                            }
                            Text(groupName, color = c.title, fontSize = 12.5.sp, fontWeight = FontWeight.Bold)
                            Text(contentDesc.ifBlank { "Báo cáo tổng hợp" }, color = c.subtext, fontSize = 11.5.sp, maxLines = 2, overflow = TextOverflow.Ellipsis)
                        }
                        Switch(
                            checked = lich.dangHoatDong,
                            enabled = canUseBot,
                            onCheckedChange = { checked -> onToggleSchedule(lich, checked) },
                        )
                        IconButton(onClick = { onDeleteSchedule(lich.id) }, enabled = canUseBot) {
                            Icon(Icons.Rounded.DeleteOutline, contentDescription = "Xóa lịch", tint = c.danger, modifier = Modifier.size(20.dp))
                        }
                    }
                }
            }
        }
    }
}
