package com.thanhduong.dmxhub.ui.screens

import android.net.Uri
import android.provider.OpenableColumns
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AddPhotoAlternate
import androidx.compose.material.icons.rounded.CameraAlt
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.CloudUpload
import androidx.compose.material.icons.rounded.Key
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.thanhduong.dmxhub.ui.components.IosSegmentedControl
import com.thanhduong.dmxhub.ui.state.DmxUiState
import com.thanhduong.dmxhub.ui.theme.LocalDmxColors

data class SelectedOriginalImage(
    val uri: Uri,
    val name: String,
    val sizeBytes: Long,
    val mimeType: String,
)

/**
 * Original-resolution multi-image VPS AI scan modal.
 * Picks images with Android Photo Picker and uploads untouched original bytes directly to Worker -> VPS.
 */
@Composable
fun ScanVpsDialog(
    state: DmxUiState,
    onDismiss: () -> Unit,
    onStartUploadAndScan: (uris: List<Uri>, realtime: Boolean, extraApiKey: String) -> Unit,
    onCheckResultNow: () -> Unit,
) {
    val c = LocalDmxColors.current
    val context = LocalContext.current
    var realtime by remember { mutableStateOf(state.effectiveRealtime) }
    var selectedImages by remember { mutableStateOf<List<SelectedOriginalImage>>(emptyList()) }
    var quickApiKey by remember { mutableStateOf("") }

    val availableKeys = state.effectiveGeminiKeys

    val photoPicker = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.PickMultipleVisualMedia(20)
    ) { uris ->
        if (uris.isNotEmpty()) {
            val mapped = uris.mapIndexed { idx, uri ->
                var name = "Anh_${idx + 1}.jpg"
                var size = 0L
                runCatching {
                    context.contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                        val nIdx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                        val sIdx = cursor.getColumnIndex(OpenableColumns.SIZE)
                        if (cursor.moveToFirst()) {
                            if (nIdx >= 0) name = cursor.getString(nIdx) ?: name
                            if (sIdx >= 0) size = cursor.getLong(sIdx)
                        }
                    }
                }
                val mime = context.contentResolver.getType(uri) ?: "image/jpeg"
                SelectedOriginalImage(uri, name, size, mime)
            }
            selectedImages = mapped
        }
    }

    Dialog(
        onDismissRequest = { if (!state.isUploadingScan) onDismiss() },
        properties = DialogProperties(usePlatformDefaultWidth = false),
    ) {
        Surface(
            shape = RoundedCornerShape(16.dp),
            color = c.surface,
            border = BorderStroke(1.dp, c.border),
            modifier = Modifier.fillMaxWidth(0.94f),
        ) {
            Column(modifier = Modifier.fillMaxWidth()) {
                // Header
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .background(c.primary)
                        .padding(horizontal = 14.dp, vertical = 12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(Icons.Rounded.CameraAlt, contentDescription = null, tint = c.accentYellow, modifier = Modifier.size(22.dp))
                    Spacer(Modifier.width(8.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text("Quét Ảnh AI trên VPS (Nguyên gốc)", color = Color.White, fontSize = 15.sp, fontWeight = FontWeight.Black)
                        Text(
                            text = "${state.activeStore?.shortTitle ?: "Siêu thị ĐMX"} • Ngày ${state.selectedDate}",
                            color = Color.White.copy(alpha = 0.88f),
                            fontSize = 11.5.sp,
                        )
                    }
                    IconButton(onClick = onDismiss, enabled = !state.isUploadingScan) {
                        Icon(Icons.Rounded.Close, contentDescription = "Đóng", tint = Color.White)
                    }
                }
                Box(modifier = Modifier.fillMaxWidth().height(3.dp).background(c.accentYellow))

                Column(
                    modifier = Modifier.padding(14.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    // Mode selector
                    IosSegmentedControl(
                        labels = listOf("📊 Lũy kế", "⚡ Realtime"),
                        selectedIndex = if (realtime) 1 else 0,
                        onSelect = { realtime = (it == 1) },
                    )

                    // API key readiness
                    if (availableKeys.isNotEmpty()) {
                        Surface(
                            shape = RoundedCornerShape(9.dp),
                            color = c.successBg,
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Row(
                                modifier = Modifier.padding(horizontal = 10.dp, vertical = 7.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Icon(Icons.Rounded.CheckCircle, contentDescription = null, tint = c.success, modifier = Modifier.size(16.dp))
                                Spacer(Modifier.width(6.dp))
                                Text(
                                    text = "Đã có ${availableKeys.size} Gemini API Key (giữ nguyên độ phân giải gốc, không nén ảnh).",
                                    color = c.success,
                                    fontSize = 11.5.sp,
                                    fontWeight = FontWeight.Bold,
                                )
                            }
                        }
                    } else {
                        Surface(
                            shape = RoundedCornerShape(9.dp),
                            color = c.warningBg,
                            border = BorderStroke(1.dp, c.warningBar.copy(alpha = 0.45f)),
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Column(modifier = Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    Icon(Icons.Rounded.Key, contentDescription = null, tint = c.warning, modifier = Modifier.size(16.dp))
                                    Spacer(Modifier.width(6.dp))
                                    Text(
                                        text = "Chưa có Gemini API Key (có thể dán nhanh bên dưới hoặc cài trong Cài đặt):",
                                        color = c.warning,
                                        fontSize = 11.5.sp,
                                        fontWeight = FontWeight.Bold,
                                    )
                                }
                                OutlinedTextField(
                                    value = quickApiKey,
                                    onValueChange = { quickApiKey = it },
                                    placeholder = { Text("AIzaSy...", fontSize = 12.sp) },
                                    singleLine = true,
                                    modifier = Modifier.fillMaxWidth(),
                                )
                            }
                        }
                    }

                    // Pick multiple photos button
                    OutlinedButton(
                        onClick = {
                            photoPicker.launch(
                                PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)
                            )
                        },
                        enabled = !state.isUploadingScan,
                        shape = RoundedCornerShape(10.dp),
                        modifier = Modifier.fillMaxWidth().height(44.dp),
                    ) {
                        Icon(Icons.Rounded.AddPhotoAlternate, contentDescription = null, tint = c.primary, modifier = Modifier.size(19.dp))
                        Spacer(Modifier.width(6.dp))
                        Text(
                            text = if (selectedImages.isEmpty()) "Chọn ảnh chụp số liệu từ Thư viện (tối đa 20 ảnh)"
                            else "Đã chọn ${selectedImages.size} ảnh gốc • Bấm để chọn lại",
                            color = c.primaryDark,
                            fontSize = 12.5.sp,
                            fontWeight = FontWeight.ExtraBold,
                        )
                    }

                    if (selectedImages.isNotEmpty()) {
                        val totalMb = selectedImages.sumOf { it.sizeBytes } / (1024.0 * 1024.0)
                        Surface(
                            shape = RoundedCornerShape(9.dp),
                            color = c.surfaceSubtle,
                            border = BorderStroke(1.dp, c.border),
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Column(modifier = Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                                Text(
                                    text = "Danh sách ảnh gốc (${selectedImages.size} ảnh • ~${String.format("%.1f", totalMb)} MB):",
                                    color = c.title,
                                    fontSize = 12.sp,
                                    fontWeight = FontWeight.Bold,
                                )
                                selectedImages.take(5).forEachIndexed { idx, img ->
                                    Text(
                                        text = "${idx + 1}. ${img.name} (${img.mimeType.substringAfter('/')})",
                                        color = c.muted,
                                        fontSize = 11.sp,
                                    )
                                }
                                if (selectedImages.size > 5) {
                                    Text("... và ${selectedImages.size - 5} ảnh khác", color = c.muted, fontSize = 11.sp)
                                }
                            }
                        }
                    }

                    // Upload & VPS progress status
                    if (state.isUploadingScan || state.vpsScanStatusText.isNotBlank()) {
                        Surface(
                            shape = RoundedCornerShape(10.dp),
                            color = c.headerSubtle,
                            border = BorderStroke(1.dp, c.borderBlueLight),
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Column(modifier = Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                                Text(
                                    text = state.vpsScanStatusText.ifBlank { "Đang xử lý ảnh gốc..." },
                                    color = c.primaryDark,
                                    fontSize = 12.sp,
                                    fontWeight = FontWeight.Bold,
                                )
                                if (state.isUploadingScan) {
                                    LinearProgressIndicator(
                                        progress = { state.vpsUploadProgress.coerceIn(0f, 1f) },
                                        modifier = Modifier.fillMaxWidth(),
                                        color = c.primary,
                                    )
                                }
                            }
                        }
                    }

                    // Action buttons
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        Button(
                            onClick = {
                                onStartUploadAndScan(
                                    selectedImages.map { it.uri },
                                    realtime,
                                    quickApiKey.trim(),
                                )
                            },
                            enabled = !state.isUploadingScan && selectedImages.isNotEmpty() &&
                                (availableKeys.isNotEmpty() || quickApiKey.trim().isNotEmpty()),
                            shape = RoundedCornerShape(10.dp),
                            colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                            modifier = Modifier.weight(1f).height(44.dp),
                        ) {
                            if (state.isUploadingScan) {
                                CircularProgressIndicator(modifier = Modifier.size(18.dp), strokeWidth = 2.dp, color = Color.White)
                                Spacer(Modifier.width(6.dp))
                                Text("Đang gửi...", fontWeight = FontWeight.Bold)
                            } else {
                                Icon(Icons.Rounded.CloudUpload, contentDescription = null, modifier = Modifier.size(18.dp))
                                Spacer(Modifier.width(6.dp))
                                Text("Gửi VPS quét ngay", fontWeight = FontWeight.ExtraBold)
                            }
                        }

                        OutlinedButton(
                            onClick = onCheckResultNow,
                            enabled = !state.isUploadingScan,
                            shape = RoundedCornerShape(10.dp),
                            modifier = Modifier.height(44.dp),
                        ) {
                            Icon(Icons.Rounded.Refresh, contentDescription = "Kiểm tra kết quả", modifier = Modifier.size(17.dp))
                        }
                    }
                }
            }
        }
    }
}
