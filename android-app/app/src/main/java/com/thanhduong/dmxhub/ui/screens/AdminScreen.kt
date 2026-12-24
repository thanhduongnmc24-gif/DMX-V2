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
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Send
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.Key
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.NotificationsActive
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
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
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.thanhduong.dmxhub.data.model.ThongTinTaiKhoanDMX
import com.thanhduong.dmxhub.ui.state.DmxUiState
import com.thanhduong.dmxhub.ui.theme.LocalDmxColors

/**
 * Top-level iOS Quản trị screen (ManHinhQuanLyTaiKhoan):
 * - KPI overview (Tổng TK, Admin, Bot LINE, Web DMX275)
 * - Send Web Push Broadcast to DMX275 portal
 * - Full user & permissions management (Admin, Bot LINE, Web, Thi đua Tỉnh, Đơn hàng Xã)
 */
@Composable
fun AdminScreen(
    state: DmxUiState,
    onLoadUsers: () -> Unit,
    onCreateUser: (username: String, password: String, isAdmin: Boolean) -> Unit,
    onTogglePermission: (user: ThongTinTaiKhoanDMX, field: String, value: Boolean) -> Unit,
    onResetPassword: (user: ThongTinTaiKhoanDMX, newPass: String) -> Unit,
    onDeleteUser: (user: ThongTinTaiKhoanDMX) -> Unit,
    onSendPushBroadcast: (title: String, message: String) -> Unit,
) {
    val c = LocalDmxColors.current

    if (state.session?.isAdminEffective != true) {
        Box(modifier = Modifier.fillMaxSize().background(c.bg).padding(16.dp), contentAlignment = Alignment.Center) {
            Surface(shape = RoundedCornerShape(14.dp), color = c.dangerBg, border = BorderStroke(1.dp, c.dangerBar.copy(alpha = 0.45f))) {
                Column(modifier = Modifier.padding(18.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Icon(Icons.Rounded.Lock, contentDescription = null, tint = c.danger, modifier = Modifier.size(32.dp))
                    Text("Chỉ tài khoản Admin mới có quyền mở Quản trị", color = c.danger, fontSize = 14.5.sp, fontWeight = FontWeight.ExtraBold, textAlign = TextAlign.Center)
                }
            }
        }
        return
    }

    LaunchedEffect(Unit) { onLoadUsers() }

    var searchQuery by remember { mutableStateOf("") }
    var showCreate by remember { mutableStateOf(false) }
    var resetTarget by remember { mutableStateOf<ThongTinTaiKhoanDMX?>(null) }
    var deleteTarget by remember { mutableStateOf<ThongTinTaiKhoanDMX?>(null) }
    var pushTitle by remember { mutableStateOf("Thông báo hệ thống ĐMX") }
    var pushBody by remember { mutableStateOf("") }

    val users = state.adminUsers
    val filteredUsers = remember(users, searchQuery) {
        val q = searchQuery.trim().lowercase()
        if (q.isEmpty()) users else users.filter { it.tenDangNhap.lowercase().contains(q) }
    }

    LazyColumn(
        modifier = Modifier.fillMaxSize().background(c.bg),
        contentPadding = PaddingValues(10.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        // 1. Summary KPI Row
        item {
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                AdminKpiBox("TỔNG TK", "${users.size}", c.primary, Modifier.weight(1f))
                AdminKpiBox("ADMIN", "${users.count { it.laAdmin }}", c.indigo, Modifier.weight(1f))
                AdminKpiBox("BOT LINE", "${users.count { it.duocDungBotLine }}", c.success, Modifier.weight(1f))
                AdminKpiBox("WEB 275", "${users.count { it.duocDungWeb }}", c.warning, Modifier.weight(1f))
            }
        }

        // 2. Push Broadcast to DMX275 Web Portal
        item {
            Surface(shape = RoundedCornerShape(12.dp), color = c.surface, border = BorderStroke(1.dp, c.border), modifier = Modifier.fillMaxWidth()) {
                Column(modifier = Modifier.padding(11.dp), verticalArrangement = Arrangement.spacedBy(7.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Rounded.NotificationsActive, contentDescription = null, tint = c.primary, modifier = Modifier.size(18.dp))
                        Spacer(Modifier.width(6.dp))
                        Text("Gửi thông báo Push tới Web DMX275", color = c.title, fontSize = 13.sp, fontWeight = FontWeight.ExtraBold)
                    }
                    OutlinedTextField(value = pushTitle, onValueChange = { pushTitle = it }, label = { Text("Tiêu đề thông báo") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                    OutlinedTextField(value = pushBody, onValueChange = { pushBody = it }, label = { Text("Nội dung thông báo...") }, minLines = 2, maxLines = 4, modifier = Modifier.fillMaxWidth())
                    Button(
                        onClick = {
                            if (pushTitle.isNotBlank() && pushBody.isNotBlank()) {
                                onSendPushBroadcast(pushTitle.trim(), pushBody.trim())
                                pushBody = ""
                            }
                        },
                        enabled = pushTitle.isNotBlank() && pushBody.isNotBlank(),
                        shape = RoundedCornerShape(9.dp),
                        colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Icon(Icons.AutoMirrored.Rounded.Send, contentDescription = null, modifier = Modifier.size(16.dp))
                        Spacer(Modifier.width(6.dp))
                        Text("Gửi thông báo ngay", fontWeight = FontWeight.Bold)
                    }
                }
            }
        }

        // 3. Account Actions & Search
        item {
            Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Button(
                    onClick = { showCreate = true },
                    shape = RoundedCornerShape(9.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                    modifier = Modifier.weight(1f),
                ) {
                    Icon(Icons.Rounded.Add, contentDescription = null, modifier = Modifier.size(16.dp))
                    Spacer(Modifier.width(4.dp))
                    Text("Tạo tài khoản mới", fontSize = 12.sp, fontWeight = FontWeight.Bold)
                }
                OutlinedButton(onClick = onLoadUsers, shape = RoundedCornerShape(9.dp)) {
                    if (state.isLoadingAdminUsers) {
                        CircularProgressIndicator(modifier = Modifier.size(16.dp), strokeWidth = 2.dp, color = c.primary)
                    } else {
                        Icon(Icons.Rounded.Refresh, contentDescription = "Tải lại", modifier = Modifier.size(18.dp))
                    }
                }
            }
        }

        item {
            OutlinedTextField(
                value = searchQuery,
                onValueChange = { searchQuery = it },
                placeholder = { Text("Tìm tài khoản...", fontSize = 12.5.sp) },
                leadingIcon = { Icon(Icons.Rounded.Search, contentDescription = null, modifier = Modifier.size(18.dp)) },
                singleLine = true,
                shape = RoundedCornerShape(10.dp),
                modifier = Modifier.fillMaxWidth(),
            )
        }

        // 4. User Cards
        items(filteredUsers, key = { it.id.ifBlank { it.tenDangNhap } }) { u ->
            Surface(shape = RoundedCornerShape(12.dp), color = c.surface, border = BorderStroke(1.dp, c.border), modifier = Modifier.fillMaxWidth()) {
                Column(modifier = Modifier.padding(11.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Column(modifier = Modifier.weight(1f)) {
                            Text(u.tenDangNhap, color = c.title, fontSize = 14.5.sp, fontWeight = FontWeight.Black)
                            Text("Dữ liệu gần nhất: ${u.duLieuGanNhat ?: "Chưa phát sinh"}", color = c.muted, fontSize = 11.sp)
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
                        AdminPermChip("Admin", u.laAdmin, Modifier.weight(1f)) { onTogglePermission(u, "la_admin", !u.laAdmin) }
                        AdminPermChip("Bot LINE", u.duocDungBotLine, Modifier.weight(1f)) { onTogglePermission(u, "cho_dung_bot", !u.duocDungBotLine) }
                        AdminPermChip("Web", u.duocDungWeb, Modifier.weight(1f)) { onTogglePermission(u, "cho_dung_web", !u.duocDungWeb) }
                    }
                    Row(horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                        AdminPermChip("Thi đua Tỉnh", u.duocXemThiDuaTinh, Modifier.weight(1f)) { onTogglePermission(u, "cho_xem_thi_dua_tinh", !u.duocXemThiDuaTinh) }
                        AdminPermChip("Đơn hàng Xã", u.duocXemDonHangXa, Modifier.weight(1f)) { onTogglePermission(u, "cho_xem_don_hang_xa", !u.duocXemDonHangXa) }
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
            title = { Text("Đặt lại MK: ${u.tenDangNhap}", fontWeight = FontWeight.ExtraBold) },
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
            text = { Text("Xóa vĩnh viễn tài khoản '${u.tenDangNhap}'?") },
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
private fun AdminKpiBox(label: String, value: String, color: Color, modifier: Modifier = Modifier) {
    val c = LocalDmxColors.current
    Surface(shape = RoundedCornerShape(10.dp), color = c.surface, border = BorderStroke(1.dp, c.border), modifier = modifier) {
        Column(modifier = Modifier.padding(vertical = 8.dp, horizontal = 4.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Text(label, color = c.muted, fontSize = 9.sp, fontWeight = FontWeight.Bold, maxLines = 1)
            Spacer(Modifier.height(2.dp))
            Text(value, color = color, fontSize = 17.sp, fontWeight = FontWeight.Black)
        }
    }
}

@Composable
private fun AdminPermChip(label: String, active: Boolean, modifier: Modifier = Modifier, onClick: () -> Unit) {
    val c = LocalDmxColors.current
    Surface(
        shape = RoundedCornerShape(7.dp),
        color = if (active) c.successBg else c.surfaceSubtle,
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
