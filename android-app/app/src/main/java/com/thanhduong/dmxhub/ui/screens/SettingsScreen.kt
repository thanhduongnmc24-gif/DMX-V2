package com.thanhduong.dmxhub.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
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
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AccountCircle
import androidx.compose.material.icons.rounded.AdminPanelSettings
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.CloudSync
import androidx.compose.material.icons.rounded.DarkMode
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.Groups
import androidx.compose.material.icons.rounded.Key
import androidx.compose.material.icons.rounded.Password
import androidx.compose.material.icons.automirrored.rounded.Logout
import androidx.compose.material.icons.rounded.Storefront
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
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
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.thanhduong.dmxhub.BuildConfig
import com.thanhduong.dmxhub.ui.components.StatusPill
import com.thanhduong.dmxhub.ui.state.DmxUiState
import com.thanhduong.dmxhub.ui.theme.LocalDmxColors

@Composable
fun SettingsScreen(
    state: DmxUiState,
    onSelectStore: (String) -> Unit,
    onToggleDarkNeon: (Boolean) -> Unit,
    onToggleAllowGroupSk: (Boolean) -> Unit,
    onSaveGeminiKeys: (String, String, String) -> Unit,
    onOpenStaffRoster: () -> Unit,
    onOpenChangePassword: () -> Unit,
    onOpenAdminUsers: () -> Unit,
    onSyncNow: () -> Unit,
    onClearCache: () -> Unit,
    onLogout: () -> Unit,
) {
    val c = LocalDmxColors.current
    val session = state.session
    var key1 by remember(state.settings.geminiApiKey, state.localGeminiKeys) {
        mutableStateOf(state.settings.geminiApiKey.ifBlank { state.localGeminiKeys.getOrNull(0).orEmpty() })
    }
    var key2 by remember(state.settings.geminiApiKey2, state.localGeminiKeys) {
        mutableStateOf(state.settings.geminiApiKey2.ifBlank { state.localGeminiKeys.getOrNull(1).orEmpty() })
    }
    var key3 by remember(state.settings.geminiApiKey3, state.localGeminiKeys) {
        mutableStateOf(state.settings.geminiApiKey3.ifBlank { state.localGeminiKeys.getOrNull(2).orEmpty() })
    }

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .background(c.bg),
        contentPadding = PaddingValues(12.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        // Account card
        item {
            Surface(
                shape = RoundedCornerShape(14.dp),
                color = c.surface,
                border = BorderStroke(1.dp, c.border),
                modifier = Modifier.fillMaxWidth(),
            ) {
                Column(
                    modifier = Modifier.padding(14.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(
                            imageVector = Icons.Rounded.AccountCircle,
                            contentDescription = null,
                            tint = c.primary,
                            modifier = Modifier.size(42.dp),
                        )
                        Spacer(Modifier.width(10.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = session?.tenDangNhap ?: "Chưa đăng nhập",
                                color = c.title,
                                fontSize = 16.sp,
                                fontWeight = FontWeight.ExtraBold,
                            )
                            Text(
                                text = if (session?.isSuperAdmin == true) "Siêu quản trị hệ thống ĐMX"
                                else if (session?.isAdminEffective == true) "Quản trị siêu thị"
                                else "Tài khoản vận hành",
                                color = c.muted,
                                fontSize = 12.sp,
                            )
                        }
                        StatusPill(
                            text = if (session?.isAdminEffective == true) "ADMIN" else "USER",
                            bg = c.headerSubtle,
                            fg = c.primaryDark,
                        )
                    }
                    Text(
                        text = "Trạng thái đồng bộ: ${state.lastSyncLabel.ifBlank { "Sẵn sàng" }}",
                        color = c.muted,
                        fontSize = 11.5.sp,
                    )
                }
            }
        }

        // Appearance card
        item {
            Surface(
                shape = RoundedCornerShape(14.dp),
                color = c.surface,
                border = BorderStroke(1.dp, c.border),
                modifier = Modifier.fillMaxWidth(),
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 14.dp, vertical = 12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(Icons.Rounded.DarkMode, contentDescription = null, tint = c.primary)
                    Spacer(Modifier.width(10.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = "Giao diện Tối Neon (DMX275)",
                            color = c.title,
                            fontSize = 14.sp,
                            fontWeight = FontWeight.Bold,
                        )
                        Text(
                            text = "Deep Indigo dịu mắt giống bản App iOS",
                            color = c.muted,
                            fontSize = 11.5.sp,
                        )
                    }
                    Switch(
                        checked = state.darkNeon,
                        onCheckedChange = onToggleDarkNeon,
                    )
                }
            }
        }

        // Group SK report toggle card
        item {
            Surface(
                shape = RoundedCornerShape(14.dp),
                color = c.surface,
                border = BorderStroke(1.dp, c.border),
                modifier = Modifier.fillMaxWidth(),
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 14.dp, vertical = 12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(Icons.Rounded.Groups, contentDescription = null, tint = c.primary)
                    Spacer(Modifier.width(10.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = "Báo sức khỏe NV trực tiếp trong nhóm",
                            color = c.title,
                            fontSize = 14.sp,
                            fontWeight = FontWeight.Bold,
                        )
                        Text(
                            text = "Bật = Bot trả kết quả sk thẳng vào nhóm LINE. Tắt = chỉ gửi tin nhắn riêng (DM).",
                            color = c.muted,
                            fontSize = 11.5.sp,
                        )
                    }
                    Switch(
                        checked = state.settings.choPhepBaoSucKhoeTrongNhom,
                        onCheckedChange = onToggleAllowGroupSk,
                    )
                }
            }
        }

        // Gemini API Keys card (synced with Cloudflare for VPS Original Image Scan)
        item {
            Surface(
                shape = RoundedCornerShape(14.dp),
                color = c.surface,
                border = BorderStroke(1.dp, c.border),
                modifier = Modifier.fillMaxWidth(),
            ) {
                Column(
                    modifier = Modifier.padding(14.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Rounded.Key, contentDescription = null, tint = c.primary, modifier = Modifier.size(18.dp))
                        Spacer(Modifier.width(6.dp))
                        Text(
                            text = "Gemini API Key (Quét ảnh AI VPS)",
                            color = c.title,
                            fontSize = 14.sp,
                            fontWeight = FontWeight.ExtraBold,
                        )
                    }
                    Text(
                        text = "Nhập 1–3 Gemini API Key để quét ảnh nguyên gốc trên VPS (tự xoay vòng khi hết quota & đồng bộ với iOS).",
                        color = c.muted,
                        fontSize = 11.5.sp,
                    )
                    OutlinedTextField(
                        value = key1,
                        onValueChange = { key1 = it },
                        label = { Text("Gemini Key chính (Key 1)") },
                        singleLine = true,
                        modifier = Modifier.fillMaxWidth(),
                    )
                    OutlinedTextField(
                        value = key2,
                        onValueChange = { key2 = it },
                        label = { Text("Gemini Key dự phòng 2 (tùy chọn)") },
                        singleLine = true,
                        modifier = Modifier.fillMaxWidth(),
                    )
                    OutlinedTextField(
                        value = key3,
                        onValueChange = { key3 = it },
                        label = { Text("Gemini Key dự phòng 3 (tùy chọn)") },
                        singleLine = true,
                        modifier = Modifier.fillMaxWidth(),
                    )
                    Button(
                        onClick = { onSaveGeminiKeys(key1.trim(), key2.trim(), key3.trim()) },
                        shape = RoundedCornerShape(10.dp),
                        colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Text("Lưu & đồng bộ Gemini Keys", fontWeight = FontWeight.Bold)
                    }
                }
            }
        }

        // Store switcher card
        if (state.stores.isNotEmpty()) {
            item {
                Surface(
                    shape = RoundedCornerShape(14.dp),
                    color = c.surface,
                    border = BorderStroke(1.dp, c.border),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Column(modifier = Modifier.padding(14.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Icon(Icons.Rounded.Storefront, contentDescription = null, tint = c.primary, modifier = Modifier.size(18.dp))
                            Spacer(Modifier.width(6.dp))
                            Text(
                                text = "Danh sách Siêu thị (${state.stores.size})",
                                color = c.title,
                                fontSize = 14.sp,
                                fontWeight = FontWeight.ExtraBold,
                            )
                        }
                        Spacer(Modifier.height(8.dp))
                        state.stores.forEachIndexed { idx, st ->
                            val selected = st.id == state.selectedStoreId
                            if (idx > 0) HorizontalDivider(color = c.border)
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(8.dp))
                                    .clickable { onSelectStore(st.id) }
                                    .padding(vertical = 10.dp, horizontal = 4.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Text(
                                    text = st.displayLabel,
                                    color = if (selected) c.primary else c.text,
                                    fontSize = 13.sp,
                                    fontWeight = if (selected) FontWeight.ExtraBold else FontWeight.Medium,
                                    modifier = Modifier.weight(1f),
                                )
                                if (selected) {
                                    Icon(
                                        imageVector = Icons.Rounded.CheckCircle,
                                        contentDescription = null,
                                        tint = c.success,
                                        modifier = Modifier.size(18.dp),
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }

        // Sync & Maintenance card
        item {
            Surface(
                shape = RoundedCornerShape(14.dp),
                color = c.surface,
                border = BorderStroke(1.dp, c.border),
                modifier = Modifier.fillMaxWidth(),
            ) {
                Column(
                    modifier = Modifier.padding(14.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Text(
                        text = "Dữ liệu & Ứng dụng",
                        color = c.title,
                        fontSize = 14.sp,
                        fontWeight = FontWeight.ExtraBold,
                    )
                    Button(
                        onClick = onSyncNow,
                        shape = RoundedCornerShape(10.dp),
                        colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Icon(Icons.Rounded.CloudSync, contentDescription = null, modifier = Modifier.size(18.dp))
                        Spacer(Modifier.width(6.dp))
                        Text("Đồng bộ dữ liệu ngay từ Cloudflare", fontWeight = FontWeight.Bold)
                    }
                    OutlinedButton(
                        onClick = onClearCache,
                        shape = RoundedCornerShape(10.dp),
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Icon(Icons.Rounded.DeleteOutline, contentDescription = null, modifier = Modifier.size(18.dp))
                        Spacer(Modifier.width(6.dp))
                        Text("Xóa cache offline & tải lại")
                    }
                    Text(
                        text = "Phiên bản: v${BuildConfig.VERSION_NAME} (Native Kotlin + Jetpack Compose • Full Features)",
                        color = c.muted,
                        fontSize = 11.5.sp,
                    )
                }
            }
        }

        // Staff Roster, Password & Admin Tools Card
        item {
            Surface(
                shape = RoundedCornerShape(14.dp),
                color = c.surface,
                border = BorderStroke(1.dp, c.border),
                modifier = Modifier.fillMaxWidth(),
            ) {
                Column(
                    modifier = Modifier.padding(14.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Text(
                        text = "Quản trị & Tài khoản",
                        color = c.title,
                        fontSize = 14.sp,
                        fontWeight = FontWeight.ExtraBold,
                    )
                    OutlinedButton(
                        onClick = onOpenStaffRoster,
                        shape = RoundedCornerShape(10.dp),
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Icon(Icons.Rounded.Groups, contentDescription = null, tint = c.primary, modifier = Modifier.size(18.dp))
                        Spacer(Modifier.width(6.dp))
                        Text("Quản lý Nhân viên & LINE ID (${state.settings.danhSachNhanVien.size} NV)", color = c.primaryDark, fontWeight = FontWeight.Bold)
                    }
                    OutlinedButton(
                        onClick = onOpenChangePassword,
                        shape = RoundedCornerShape(10.dp),
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Icon(Icons.Rounded.Password, contentDescription = null, tint = c.primary, modifier = Modifier.size(18.dp))
                        Spacer(Modifier.width(6.dp))
                        Text("Đổi mật khẩu tài khoản", color = c.primaryDark, fontWeight = FontWeight.Bold)
                    }
                    if (session?.isAdminEffective == true) {
                        Button(
                            onClick = onOpenAdminUsers,
                            shape = RoundedCornerShape(10.dp),
                            colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Icon(Icons.Rounded.AdminPanelSettings, contentDescription = null, modifier = Modifier.size(18.dp))
                            Spacer(Modifier.width(6.dp))
                            Text("Quản trị Tài khoản & Phân quyền (Admin)", fontWeight = FontWeight.ExtraBold)
                        }
                    }
                }
            }
        }

        // Logout button
        item {
            Button(
                onClick = onLogout,
                shape = RoundedCornerShape(12.dp),
                colors = ButtonDefaults.buttonColors(
                    containerColor = c.dangerBg,
                    contentColor = c.danger,
                ),
                modifier = Modifier
                    .fillMaxWidth()
                    .height(46.dp),
            ) {
                Icon(Icons.AutoMirrored.Rounded.Logout, contentDescription = null, modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(6.dp))
                Text("Đăng xuất tài khoản", fontWeight = FontWeight.ExtraBold)
            }
        }
    }
}
