package com.thanhduong.dmxhub.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.ContentPaste
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.Edit
import androidx.compose.material.icons.rounded.Key
import androidx.compose.material.icons.rounded.Star
import androidx.compose.material.icons.rounded.StarBorder
import androidx.compose.material.icons.rounded.Visibility
import androidx.compose.material.icons.rounded.VisibilityOff
import androidx.compose.material3.AlertDialog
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
import androidx.compose.material3.Slider
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.thanhduong.dmxhub.data.model.NhanVienQuanLy
import com.thanhduong.dmxhub.data.model.NhomMonThiDua
import com.thanhduong.dmxhub.data.model.ThongTinTaiKhoanDMX
import com.thanhduong.dmxhub.domain.CompetitionRowUi
import com.thanhduong.dmxhub.domain.DmxCalculator
import com.thanhduong.dmxhub.ui.components.StatusPill
import com.thanhduong.dmxhub.ui.state.DmxUiState
import com.thanhduong.dmxhub.ui.theme.LocalDmxColors
import java.util.UUID
import kotlin.math.roundToInt

private val GROUP_COLOR_OPTIONS: List<Pair<String, Color>> = listOf(
    "xanh_duong" to Color(0xFF1659E8),
    "vang_cam" to Color(0xFFD97706),
    "xanh_la" to Color(0xFF15803D),
    "tim" to Color(0xFF7C3AED),
    "do" to Color(0xFFDC2626),
    "ngoc" to Color(0xFF0F766E),
    "xam" to Color(0xFF475569),
)

// ==================== 1. STAFF ROSTER MANAGER ====================

@Composable
fun StaffRosterDialog(
    initialRoster: List<NhanVienQuanLy>,
    onDismiss: () -> Unit,
    onSave: (List<NhanVienQuanLy>) -> Unit,
) {
    val c = LocalDmxColors.current
    var roster by remember { mutableStateOf(initialRoster.sortedBy { it.hoTen.lowercase() }) }
    var editingIndex by remember { mutableStateOf<Int?>(null) }
    var showEditForm by remember { mutableStateOf(false) }
    var showQuickPaste by remember { mutableStateOf(false) }

    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false),
    ) {
        Surface(
            shape = RoundedCornerShape(16.dp),
            color = c.surface,
            border = BorderStroke(1.dp, c.border),
            modifier = Modifier.fillMaxWidth(0.95f).heightIn(max = 680.dp),
        ) {
            Column(modifier = Modifier.fillMaxWidth()) {
                Row(
                    modifier = Modifier.fillMaxWidth().background(c.primary).padding(horizontal = 14.dp, vertical = 11.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text("👥 Quản lý Nhân viên (${roster.size})", color = Color.White, fontSize = 15.sp, fontWeight = FontWeight.Black)
                        Text("Thêm/sửa mã NV, họ tên & LINE ID để Bot VPS trả 1-1 chính xác", color = Color.White.copy(alpha = 0.88f), fontSize = 11.sp)
                    }
                    IconButton(onClick = onDismiss) {
                        Icon(Icons.Rounded.Close, contentDescription = "Đóng", tint = Color.White)
                    }
                }
                Box(modifier = Modifier.fillMaxWidth().height(3.dp).background(c.accentYellow))

                Row(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 8.dp),
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    Button(
                        onClick = { editingIndex = null; showEditForm = true },
                        shape = RoundedCornerShape(9.dp),
                        colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                        modifier = Modifier.weight(1f).height(38.dp),
                    ) {
                        Icon(Icons.Rounded.Add, contentDescription = null, modifier = Modifier.size(16.dp))
                        Spacer(Modifier.width(4.dp))
                        Text("Thêm NV", fontSize = 12.sp, fontWeight = FontWeight.Bold)
                    }
                    OutlinedButton(
                        onClick = { showQuickPaste = true },
                        shape = RoundedCornerShape(9.dp),
                        modifier = Modifier.weight(1f).height(38.dp),
                    ) {
                        Icon(Icons.Rounded.ContentPaste, contentDescription = null, tint = c.primary, modifier = Modifier.size(16.dp))
                        Spacer(Modifier.width(4.dp))
                        Text("Dán nhanh", color = c.primaryDark, fontSize = 12.sp, fontWeight = FontWeight.Bold)
                    }
                }

                LazyColumn(
                    modifier = Modifier.fillMaxWidth().weight(1f, fill = false),
                    contentPadding = PaddingValues(horizontal = 10.dp, vertical = 4.dp),
                    verticalArrangement = Arrangement.spacedBy(5.dp),
                ) {
                    if (roster.isEmpty()) {
                        item {
                            Text(
                                text = "Chưa có nhân viên nào. Bấm '+ Thêm NV' hoặc 'Dán nhanh'.",
                                color = c.muted,
                                fontSize = 12.5.sp,
                                modifier = Modifier.fillMaxWidth().padding(18.dp),
                            )
                        }
                    } else {
                        itemsIndexed(roster, key = { idx, nv -> "${nv.maNV}-$idx" }) { idx, nv ->
                            Surface(
                                shape = RoundedCornerShape(10.dp),
                                color = c.surfaceSubtle,
                                border = BorderStroke(0.8.dp, c.border),
                                modifier = Modifier.fillMaxWidth(),
                            ) {
                                Row(
                                    modifier = Modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 8.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text("${idx + 1}. ${nv.hoTen}", color = c.title, fontSize = 13.sp, fontWeight = FontWeight.ExtraBold)
                                        val lineTxt = nv.taiKhoanLine.trim().ifEmpty { "Chưa gắn LINE" }
                                        Text(
                                            text = "Mã: ${nv.maNV} • LINE: $lineTxt",
                                            color = if (nv.taiKhoanLine.isNotBlank()) c.primaryDark else c.muted,
                                            fontSize = 11.sp,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis,
                                        )
                                    }
                                    IconButton(onClick = { editingIndex = idx; showEditForm = true }) {
                                        Icon(Icons.Rounded.Edit, contentDescription = "Sửa", tint = c.primary, modifier = Modifier.size(18.dp))
                                    }
                                    IconButton(onClick = { roster = roster.toMutableList().also { it.removeAt(idx) } }) {
                                        Icon(Icons.Rounded.DeleteOutline, contentDescription = "Xóa", tint = c.danger, modifier = Modifier.size(18.dp))
                                    }
                                }
                            }
                        }
                    }
                }

                Row(
                    modifier = Modifier.fillMaxWidth().background(c.surfaceSubtle).padding(10.dp),
                    horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.End),
                ) {
                    OutlinedButton(onClick = onDismiss, shape = RoundedCornerShape(10.dp)) { Text("Hủy") }
                    Button(
                        onClick = { onSave(roster) },
                        shape = RoundedCornerShape(10.dp),
                        colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                    ) { Text("Lưu & đồng bộ (${roster.size} NV)", fontWeight = FontWeight.ExtraBold) }
                }
            }
        }
    }

    if (showEditForm) {
        val cur = editingIndex?.let { roster.getOrNull(it) }
        var ma by remember(cur) { mutableStateOf(cur?.maNV.orEmpty()) }
        var ten by remember(cur) { mutableStateOf(cur?.hoTen.orEmpty()) }
        var lineId by remember(cur) { mutableStateOf(cur?.taiKhoanLine.orEmpty()) }
        AlertDialog(
            onDismissRequest = { showEditForm = false },
            title = { Text(if (cur == null) "Thêm nhân viên" else "Sửa nhân viên", fontWeight = FontWeight.ExtraBold) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(value = ma, onValueChange = { ma = it }, label = { Text("Mã nhân viên (VD: 24939)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                    OutlinedTextField(value = ten, onValueChange = { ten = it }, label = { Text("Họ và tên") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                    OutlinedTextField(value = lineId, onValueChange = { lineId = it }, label = { Text("ID LINE (u...) hoặc Tên LINE") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                }
            },
            confirmButton = {
                Button(
                    onClick = {
                        val cleanMa = ma.trim()
                        val cleanTen = ten.trim()
                        if (cleanMa.isNotEmpty() && cleanTen.isNotEmpty()) {
                            val item = NhanVienQuanLy(cleanMa, cleanTen, lineId.trim())
                            val next = roster.toMutableList()
                            val idx = editingIndex
                            if (idx != null && idx in next.indices) next[idx] = item else next.add(item)
                            roster = next.sortedBy { it.hoTen.lowercase() }
                            showEditForm = false
                        }
                    },
                    colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                ) { Text("Lưu", fontWeight = FontWeight.Bold) }
            },
            dismissButton = { TextButton(onClick = { showEditForm = false }) { Text("Hủy") } },
        )
    }

    if (showQuickPaste) {
        var raw by remember { mutableStateOf("") }
        AlertDialog(
            onDismissRequest = { showQuickPaste = false },
            title = { Text("📋 Dán nhanh nhiều nhân viên", fontWeight = FontWeight.ExtraBold) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Text("Mỗi dòng 1 nhân viên theo mẫu: MãNV - HọTên (hoặc MãNV, HọTên, LINE_ID)", fontSize = 11.5.sp, color = c.muted)
                    OutlinedTextField(
                        value = raw,
                        onValueChange = { raw = it },
                        placeholder = { Text("24939 - Phan Hoàng Sơn\n65257 - Phan Thương Vĩnh") },
                        minLines = 5,
                        maxLines = 8,
                        modifier = Modifier.fillMaxWidth(),
                    )
                }
            },
            confirmButton = {
                Button(
                    onClick = {
                        val map = roster.associateBy { DmxCalculator.normalizeMaNV(it.maNV) }.toMutableMap()
                        raw.lines().forEach { line ->
                            val clean = line.trim()
                            if (clean.isEmpty()) return@forEach
                            val parts = clean.split(Regex("\\s*[-–|,\t]\\s*")).map { it.trim() }.filter { it.isNotEmpty() }
                            if (parts.size >= 2) {
                                val ma = parts[0]
                                val ten = parts[1]
                                val lineId = parts.getOrNull(2).orEmpty()
                                val k = DmxCalculator.normalizeMaNV(ma)
                                if (k.isNotEmpty()) {
                                    map[k] = NhanVienQuanLy(ma, ten, lineId.ifEmpty { map[k]?.taiKhoanLine.orEmpty() })
                                }
                            }
                        }
                        roster = map.values.sortedBy { it.hoTen.lowercase() }
                        showQuickPaste = false
                    },
                    colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                ) { Text("Nạp vào danh sách", fontWeight = FontWeight.Bold) }
            },
            dismissButton = { TextButton(onClick = { showQuickPaste = false }) { Text("Hủy") } },
        )
    }
}

// ==================== 2. COMPETITION GROUP / STAR / TRACK / TARGET DIALOG ====================

@Composable
fun CompetitionConfigDialog(
    state: DmxUiState,
    subjects: List<CompetitionRowUi>,
    isRealtime: Boolean,
    onDismiss: () -> Unit,
    onSave: (
        showGrouped: Boolean,
        groups: List<NhomMonThiDua>,
        subjectToGroup: Map<String, String>,
        starredKeys: List<String>,
        trackedKeys: List<String>,
        targetPctLk: Double,
        targetPctRt: Double,
    ) -> Unit,
) {
    val c = LocalDmxColors.current
    val cd = state.settings

    var showGrouped by remember { mutableStateOf(cd.batHienThiTheoNhomThiDua) }
    var groups by remember { mutableStateOf(cd.nhomMonThiDua.ifEmpty { NhomMonThiDua.DEFAULT_GROUPS }) }
    var mapping by remember { mutableStateOf(cd.phanNhomMonThiDua.toMutableMap()) }
    var starred by remember { mutableStateOf(cd.monThiDuaDanhDauSao.toSet()) }
    var tracked by remember {
        mutableStateOf((if (isRealtime) cd.monThiDuaTheoDoiRealtime else cd.monThiDuaTheoDoiLuyKe).toSet())
    }
    var targetLk by remember { mutableFloatStateOf(cd.phanTramTargetLuyKe.toFloat().coerceIn(50f, 200f)) }
    var targetRt by remember { mutableFloatStateOf(cd.phanTramTargetRealtime.toFloat().coerceIn(50f, 200f)) }
    var newGroupName by remember { mutableStateOf("") }

    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false),
    ) {
        Surface(
            shape = RoundedCornerShape(16.dp),
            color = c.surface,
            border = BorderStroke(1.dp, c.border),
            modifier = Modifier.fillMaxWidth(0.95f).heightIn(max = 700.dp),
        ) {
            Column(modifier = Modifier.fillMaxWidth()) {
                Row(
                    modifier = Modifier.fillMaxWidth().background(c.primary).padding(horizontal = 14.dp, vertical = 11.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text("📂 Chia nhóm, ★ & Điều chỉnh Target", color = c.accentYellow, fontSize = 14.5.sp, fontWeight = FontWeight.Black)
                        Text("Đồng bộ trực tiếp với iOS & Web qua Cloudflare", color = Color.White.copy(alpha = 0.88f), fontSize = 11.sp)
                    }
                    IconButton(onClick = onDismiss) {
                        Icon(Icons.Rounded.Close, contentDescription = "Đóng", tint = Color.White)
                    }
                }
                Box(modifier = Modifier.fillMaxWidth().height(3.dp).background(c.accentYellow))

                LazyColumn(
                    modifier = Modifier.fillMaxWidth().weight(1f, fill = false),
                    contentPadding = PaddingValues(10.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    // Target % Sliders
                    item {
                        Surface(shape = RoundedCornerShape(10.dp), color = c.surfaceSubtle, border = BorderStroke(1.dp, c.border), modifier = Modifier.fillMaxWidth()) {
                            Column(modifier = Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                Text("🎯 Điều chỉnh % Target toàn siêu thị (50% – 200%)", color = c.title, fontSize = 12.sp, fontWeight = FontWeight.ExtraBold)
                                Text("Lũy kế: ${targetLk.roundToInt()}%", color = c.primaryDark, fontSize = 11.5.sp, fontWeight = FontWeight.Bold)
                                Slider(value = targetLk, onValueChange = { targetLk = it }, valueRange = 50f..200f)
                                Text("Realtime: ${targetRt.roundToInt()}%", color = c.primaryDark, fontSize = 11.5.sp, fontWeight = FontWeight.Bold)
                                Slider(value = targetRt, onValueChange = { targetRt = it }, valueRange = 50f..200f)
                            }
                        }
                    }

                    // Toggle grouped & groups list
                    item {
                        Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween) {
                            Text("Hiển thị bảng theo nhóm ngành hàng", color = c.title, fontSize = 12.5.sp, fontWeight = FontWeight.Bold)
                            Switch(checked = showGrouped, onCheckedChange = { showGrouped = it })
                        }
                    }

                    item {
                        Surface(shape = RoundedCornerShape(10.dp), color = c.surfaceSubtle, border = BorderStroke(1.dp, c.border), modifier = Modifier.fillMaxWidth()) {
                            Column(modifier = Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                                Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween) {
                                    Text("1. Nhóm ngành (${groups.size})", color = c.title, fontSize = 12.sp, fontWeight = FontWeight.ExtraBold)
                                    TextButton(
                                        onClick = {
                                            val auto = mapping.toMutableMap()
                                            subjects.forEach { s ->
                                                val suggested = DmxCalculator.suggestDefaultGroupId(s.tenNganhHang.ifBlank { s.tenNganhHangGoc })
                                                if (suggested.isNotEmpty() && groups.any { it.id == suggested }) {
                                                    auto[s.tenNganhHangGoc] = suggested
                                                }
                                            }
                                            mapping = auto
                                        },
                                        contentPadding = PaddingValues(horizontal = 8.dp, vertical = 2.dp),
                                    ) {
                                        Icon(Icons.Rounded.AutoAwesome, contentDescription = null, modifier = Modifier.size(14.dp))
                                        Spacer(Modifier.width(3.dp))
                                        Text("Tự chia", fontSize = 11.5.sp, fontWeight = FontWeight.Bold)
                                    }
                                }

                                groups.forEachIndexed { idx, g ->
                                    Row(
                                        modifier = Modifier.fillMaxWidth(),
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.spacedBy(6.dp),
                                    ) {
                                        OutlinedTextField(
                                            value = g.ten,
                                            onValueChange = { txt ->
                                                groups = groups.toMutableList().also { it[idx] = g.copy(ten = txt) }
                                            },
                                            singleLine = true,
                                            modifier = Modifier.weight(1f),
                                        )
                                        if (groups.size > 1) {
                                            IconButton(onClick = { groups = groups.filterNot { it.id == g.id } }) {
                                                Icon(Icons.Rounded.DeleteOutline, contentDescription = "Xóa nhóm", tint = c.danger, modifier = Modifier.size(18.dp))
                                            }
                                        }
                                    }
                                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                        GROUP_COLOR_OPTIONS.forEach { (code, col) ->
                                            val selected = g.maMau == code
                                            Box(
                                                modifier = Modifier
                                                    .size(22.dp)
                                                    .clip(CircleShape)
                                                    .background(col)
                                                    .border(if (selected) 2.5.dp else 0.dp, if (selected) c.title else Color.Transparent, CircleShape)
                                                    .clickable {
                                                        groups = groups.toMutableList().also { it[idx] = g.copy(maMau = code) }
                                                    }
                                            )
                                        }
                                    }
                                }

                                Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                    OutlinedTextField(
                                        value = newGroupName,
                                        onValueChange = { newGroupName = it },
                                        placeholder = { Text("Thêm nhóm mới...", fontSize = 12.sp) },
                                        singleLine = true,
                                        modifier = Modifier.weight(1f),
                                    )
                                    Button(
                                        onClick = {
                                            val nm = newGroupName.trim()
                                            if (nm.isNotEmpty()) {
                                                groups = groups + NhomMonThiDua("nhom_${UUID.randomUUID().toString().take(6)}", nm, "xanh_duong")
                                                newGroupName = ""
                                            }
                                        },
                                        shape = RoundedCornerShape(9.dp),
                                        colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                                    ) { Text("+ Thêm", fontSize = 12.sp, fontWeight = FontWeight.Bold) }
                                }
                            }
                        }
                    }

                    item {
                        Text("2. Phân nhóm, gắn sao ★ & theo dõi (${subjects.size} môn)", color = c.title, fontSize = 12.sp, fontWeight = FontWeight.ExtraBold)
                    }

                    items(subjects, key = { "cfg-${it.id}-${it.tenNganhHangGoc}" }) { sub ->
                        val isStar = sub.isStarred || starred.any { DmxCalculator.normalizeKey(it) == sub.key || it == sub.tenNganhHangGoc }
                        val isTrk = tracked.any { DmxCalculator.normalizeKey(it) == sub.key || it == sub.tenNganhHangGoc }
                        val curGid = mapping[sub.tenNganhHangGoc] ?: sub.groupId
                        val curGroupName = groups.firstOrNull { it.id == curGid }?.ten ?: "Chưa gán"
                        var expandDrop by remember { mutableStateOf(false) }

                        Surface(
                            shape = RoundedCornerShape(9.dp),
                            color = c.surfaceSubtle,
                            border = BorderStroke(0.8.dp, c.border),
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Row(
                                modifier = Modifier.fillMaxWidth().padding(horizontal = 6.dp, vertical = 5.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                IconButton(
                                    onClick = {
                                        val next = starred.toMutableSet()
                                        if (isStar) next.removeAll { DmxCalculator.normalizeKey(it) == sub.key || it == sub.tenNganhHangGoc }
                                        else next.add(sub.tenNganhHangGoc)
                                        starred = next
                                    },
                                    modifier = Modifier.size(32.dp),
                                ) {
                                    Icon(
                                        imageVector = if (isStar) Icons.Rounded.Star else Icons.Rounded.StarBorder,
                                        contentDescription = "Đánh dấu sao",
                                        tint = if (isStar) Color(0xFFF59E0B) else c.muted,
                                        modifier = Modifier.size(19.dp),
                                    )
                                }
                                IconButton(
                                    onClick = {
                                        val next = tracked.toMutableSet()
                                        if (isTrk) next.removeAll { DmxCalculator.normalizeKey(it) == sub.key || it == sub.tenNganhHangGoc }
                                        else next.add(sub.tenNganhHangGoc)
                                        tracked = next
                                    },
                                    modifier = Modifier.size(32.dp),
                                ) {
                                    Icon(
                                        imageVector = if (isTrk) Icons.Rounded.Visibility else Icons.Rounded.VisibilityOff,
                                        contentDescription = "Theo dõi",
                                        tint = if (isTrk) c.primary else c.muted,
                                        modifier = Modifier.size(17.dp),
                                    )
                                }
                                Text(
                                    text = sub.tenNganhHang,
                                    color = c.title,
                                    fontSize = 11.5.sp,
                                    fontWeight = FontWeight.Bold,
                                    maxLines = 2,
                                    overflow = TextOverflow.Ellipsis,
                                    modifier = Modifier.weight(1f).padding(horizontal = 4.dp),
                                )
                                Box {
                                    Surface(
                                        shape = RoundedCornerShape(7.dp),
                                        color = c.surface,
                                        border = BorderStroke(1.dp, c.borderStrong),
                                        modifier = Modifier.clip(RoundedCornerShape(7.dp)).clickable { expandDrop = true },
                                    ) {
                                        Text(
                                            text = curGroupName.take(14),
                                            color = c.primaryDark,
                                            fontSize = 10.5.sp,
                                            fontWeight = FontWeight.Bold,
                                            maxLines = 1,
                                            modifier = Modifier.padding(horizontal = 7.dp, vertical = 5.dp),
                                        )
                                    }
                                    DropdownMenu(expanded = expandDrop, onDismissRequest = { expandDrop = false }) {
                                        DropdownMenuItem(
                                            text = { Text("Chưa gán") },
                                            onClick = {
                                                expandDrop = false
                                                mapping = mapping.toMutableMap().also { it.remove(sub.tenNganhHangGoc) }
                                            },
                                        )
                                        groups.forEach { g ->
                                            DropdownMenuItem(
                                                text = { Text(g.ten) },
                                                onClick = {
                                                    expandDrop = false
                                                    mapping = mapping.toMutableMap().also { it[sub.tenNganhHangGoc] = g.id }
                                                },
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Row(
                    modifier = Modifier.fillMaxWidth().background(c.surfaceSubtle).padding(10.dp),
                    horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.End),
                ) {
                    OutlinedButton(onClick = onDismiss, shape = RoundedCornerShape(10.dp)) { Text("Hủy") }
                    Button(
                        onClick = {
                            onSave(
                                showGrouped,
                                groups,
                                mapping,
                                starred.toList(),
                                tracked.toList(),
                                targetLk.roundToInt().toDouble(),
                                targetRt.roundToInt().toDouble(),
                            )
                        },
                        shape = RoundedCornerShape(10.dp),
                        colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                    ) { Text("Lưu cài đặt", fontWeight = FontWeight.ExtraBold) }
                }
            }
        }
    }
}

// ==================== 3. CHANGE PASSWORD DIALOG ====================

@Composable
fun ChangePasswordDialog(
    onDismiss: () -> Unit,
    onConfirm: (String) -> Unit,
) {
    val c = LocalDmxColors.current
    var pw1 by remember { mutableStateOf("") }
    var pw2 by remember { mutableStateOf("") }
    var err by remember { mutableStateOf<String?>(null) }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("🔑 Đổi mật khẩu tài khoản", fontWeight = FontWeight.ExtraBold) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedTextField(
                    value = pw1,
                    onValueChange = { pw1 = it },
                    label = { Text("Mật khẩu mới (≥ 6 ký tự)") },
                    visualTransformation = PasswordVisualTransformation(),
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                OutlinedTextField(
                    value = pw2,
                    onValueChange = { pw2 = it },
                    label = { Text("Nhập lại mật khẩu mới") },
                    visualTransformation = PasswordVisualTransformation(),
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                err?.let { Text(it, color = c.danger, fontSize = 11.5.sp, fontWeight = FontWeight.Bold) }
            }
        },
        confirmButton = {
            Button(
                onClick = {
                    when {
                        pw1.length < 6 -> err = "Mật khẩu mới cần có ít nhất 6 ký tự."
                        pw1 != pw2 -> err = "Hai mật khẩu chưa khớp."
                        else -> onConfirm(pw1)
                    }
                },
                colors = ButtonDefaults.buttonColors(containerColor = c.primary),
            ) { Text("Cập nhật mật khẩu", fontWeight = FontWeight.Bold) }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text("Hủy") } },
    )
}

// ==================== 4. ADMIN USERS & PERMISSIONS DIALOG ====================

@Composable
fun AdminUsersDialog(
    users: List<ThongTinTaiKhoanDMX>,
    isLoading: Boolean,
    onLoad: () -> Unit,
    onCreateUser: (username: String, password: String, isAdmin: Boolean) -> Unit,
    onTogglePermission: (user: ThongTinTaiKhoanDMX, field: String, value: Boolean) -> Unit,
    onResetPassword: (user: ThongTinTaiKhoanDMX, newPass: String) -> Unit,
    onDeleteUser: (user: ThongTinTaiKhoanDMX) -> Unit,
    onDismiss: () -> Unit,
) {
    val c = LocalDmxColors.current
    var showCreate by remember { mutableStateOf(false) }
    var resetTarget by remember { mutableStateOf<ThongTinTaiKhoanDMX?>(null) }
    var deleteTarget by remember { mutableStateOf<ThongTinTaiKhoanDMX?>(null) }

    LaunchedEffect(Unit) { onLoad() }

    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false),
    ) {
        Surface(
            shape = RoundedCornerShape(16.dp),
            color = c.surface,
            border = BorderStroke(1.dp, c.border),
            modifier = Modifier.fillMaxWidth(0.95f).heightIn(max = 700.dp),
        ) {
            Column(modifier = Modifier.fillMaxWidth()) {
                Row(
                    modifier = Modifier.fillMaxWidth().background(c.primary).padding(horizontal = 14.dp, vertical = 11.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text("🛡️ Quản trị Tài khoản & Quyền (${users.size})", color = Color.White, fontSize = 15.sp, fontWeight = FontWeight.Black)
                        Text("Cấp quyền Admin, Bot LINE, Thi đua Tỉnh, Đơn Xã & Web", color = Color.White.copy(alpha = 0.88f), fontSize = 11.sp)
                    }
                    IconButton(onClick = onDismiss) {
                        Icon(Icons.Rounded.Close, contentDescription = "Đóng", tint = Color.White)
                    }
                }
                Box(modifier = Modifier.fillMaxWidth().height(3.dp).background(c.accentYellow))

                Row(
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Button(
                        onClick = { showCreate = true },
                        shape = RoundedCornerShape(9.dp),
                        colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                        modifier = Modifier.weight(1f),
                    ) {
                        Icon(Icons.Rounded.Add, contentDescription = null, modifier = Modifier.size(16.dp))
                        Spacer(Modifier.width(4.dp))
                        Text("Tạo tài khoản mới", fontWeight = FontWeight.Bold, fontSize = 12.sp)
                    }
                    if (isLoading) {
                        CircularProgressIndicator(modifier = Modifier.size(20.dp), strokeWidth = 2.dp, color = c.primary)
                    }
                }

                LazyColumn(
                    modifier = Modifier.fillMaxWidth().weight(1f, fill = false),
                    contentPadding = PaddingValues(horizontal = 10.dp, vertical = 4.dp),
                    verticalArrangement = Arrangement.spacedBy(7.dp),
                ) {
                    items(users, key = { it.id.ifBlank { it.tenDangNhap } }) { u ->
                        Surface(
                            shape = RoundedCornerShape(11.dp),
                            color = c.surfaceSubtle,
                            border = BorderStroke(1.dp, c.border),
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Column(modifier = Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text(u.tenDangNhap, color = c.title, fontSize = 14.sp, fontWeight = FontWeight.Black)
                                        Text(
                                            text = "Dữ liệu gần nhất: ${u.duLieuGanNhat ?: "Chưa phát sinh"}",
                                            color = c.muted,
                                            fontSize = 10.5.sp,
                                        )
                                    }
                                    IconButton(onClick = { resetTarget = u }, modifier = Modifier.size(34.dp)) {
                                        Icon(Icons.Rounded.Key, contentDescription = "Đặt lại MK", tint = c.primary, modifier = Modifier.size(18.dp))
                                    }
                                    IconButton(onClick = { deleteTarget = u }, modifier = Modifier.size(34.dp)) {
                                        Icon(Icons.Rounded.DeleteOutline, contentDescription = "Xóa TK", tint = c.danger, modifier = Modifier.size(18.dp))
                                    }
                                }
                                HorizontalDivider(color = c.border)
                                Row(horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                                    PermToggleChip("Admin", u.laAdmin, Modifier.weight(1f)) { onTogglePermission(u, "la_admin", !u.laAdmin) }
                                    PermToggleChip("Bot LINE", u.duocDungBotLine, Modifier.weight(1f)) { onTogglePermission(u, "cho_dung_bot", !u.duocDungBotLine) }
                                    PermToggleChip("Web", u.duocDungWeb, Modifier.weight(1f)) { onTogglePermission(u, "cho_dung_web", !u.duocDungWeb) }
                                }
                                Row(horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                                    PermToggleChip("Thi đua Tỉnh", u.duocXemThiDuaTinh, Modifier.weight(1f)) { onTogglePermission(u, "cho_xem_thi_dua_tinh", !u.duocXemThiDuaTinh) }
                                    PermToggleChip("Đơn hàng Xã", u.duocXemDonHangXa, Modifier.weight(1f)) { onTogglePermission(u, "cho_xem_don_hang_xa", !u.duocXemDonHangXa) }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    if (showCreate) {
        var user by remember { mutableStateOf("") }
        var pass by remember { mutableStateOf("") }
        var isAdmin by remember { mutableStateOf(false) }
        AlertDialog(
            onDismissRequest = { showCreate = false },
            title = { Text("Tạo tài khoản mới", fontWeight = FontWeight.ExtraBold) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(value = user, onValueChange = { user = it }, label = { Text("Tên đăng nhập (vd: dmx275)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                    OutlinedTextField(value = pass, onValueChange = { pass = it }, label = { Text("Mật khẩu (≥ 6 ký tự)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween, modifier = Modifier.fillMaxWidth()) {
                        Text("Cấp quyền Admin", fontWeight = FontWeight.Bold)
                        Switch(checked = isAdmin, onCheckedChange = { isAdmin = it })
                    }
                }
            },
            confirmButton = {
                Button(
                    onClick = {
                        if (user.trim().length >= 3 && pass.length >= 6) {
                            onCreateUser(user.trim(), pass, isAdmin)
                            showCreate = false
                        }
                    },
                    colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                ) { Text("Tạo ngay", fontWeight = FontWeight.Bold) }
            },
            dismissButton = { TextButton(onClick = { showCreate = false }) { Text("Hủy") } },
        )
    }

    resetTarget?.let { u ->
        var newPass by remember { mutableStateOf("") }
        AlertDialog(
            onDismissRequest = { resetTarget = null },
            title = { Text("Đặt lại mật khẩu: ${u.tenDangNhap}", fontWeight = FontWeight.ExtraBold) },
            text = {
                OutlinedTextField(value = newPass, onValueChange = { newPass = it }, label = { Text("Mật khẩu mới (≥ 6 ký tự)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
            },
            confirmButton = {
                Button(
                    onClick = {
                        if (newPass.length >= 6) {
                            onResetPassword(u, newPass)
                            resetTarget = null
                        }
                    },
                    colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                ) { Text("Lưu", fontWeight = FontWeight.Bold) }
            },
            dismissButton = { TextButton(onClick = { resetTarget = null }) { Text("Hủy") } },
        )
    }

    deleteTarget?.let { u ->
        AlertDialog(
            onDismissRequest = { deleteTarget = null },
            title = { Text("Xóa tài khoản?", fontWeight = FontWeight.ExtraBold) },
            text = { Text("Xóa vĩnh viễn tài khoản '${u.tenDangNhap}' khỏi hệ thống?") },
            confirmButton = {
                Button(
                    onClick = { onDeleteUser(u); deleteTarget = null },
                    colors = ButtonDefaults.buttonColors(containerColor = c.danger),
                ) { Text("Xóa", fontWeight = FontWeight.Bold) }
            },
            dismissButton = { TextButton(onClick = { deleteTarget = null }) { Text("Hủy") } },
        )
    }
}

@Composable
private fun PermToggleChip(
    label: String,
    active: Boolean,
    modifier: Modifier = Modifier,
    onClick: () -> Unit,
) {
    val c = LocalDmxColors.current
    Surface(
        shape = RoundedCornerShape(7.dp),
        color = if (active) c.successBg else c.surface,
        border = BorderStroke(1.dp, if (active) c.successBar.copy(alpha = 0.55f) else c.borderStrong),
        modifier = modifier.clip(RoundedCornerShape(7.dp)).clickable(onClick = onClick),
    ) {
        Box(modifier = Modifier.padding(vertical = 6.dp, horizontal = 4.dp), contentAlignment = Alignment.Center) {
            Text(
                text = (if (active) "✓ " else "") + label,
                color = if (active) c.success else c.muted,
                fontSize = 10.5.sp,
                fontWeight = FontWeight.ExtraBold,
                maxLines = 1,
            )
        }
    }
}
