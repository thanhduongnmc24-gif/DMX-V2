package com.thanhduong.dmxhub.ui.screens

import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.util.Base64
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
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
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Send
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.AddPhotoAlternate
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.OpenInBrowser
import androidx.compose.material.icons.rounded.PauseCircle
import androidx.compose.material.icons.rounded.PlayCircle
import androidx.compose.material.icons.rounded.Refresh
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
import androidx.compose.material3.TextButton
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
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.thanhduong.dmxhub.data.model.CauHinhAIMessengerPage
import com.thanhduong.dmxhub.ui.components.IosSegmentedControl
import com.thanhduong.dmxhub.ui.components.StatusPill
import com.thanhduong.dmxhub.ui.state.DmxUiState
import com.thanhduong.dmxhub.ui.theme.LocalDmxColors
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import java.io.ByteArrayOutputStream
import kotlin.math.max

/**
 * Exact replica of iOS ManHinhTruyenThong.swift:
 * 4 tabs: [ 📝 Tạo bài | 🌊 Flow | 📘 Đăng bài | 🤖 AI Mess ]
 */
@Composable
fun MarketingScreen(
    state: DmxUiState,
    onGeneratePosts: (
        productName: String,
        listPrice: String,
        promoPrice: String,
        offers: String,
        highlights: String,
        contact: String,
        style: String,
        aspectRatio: String,
    ) -> Unit,
    onCopyText: (String, String) -> Unit,
    onLoadMessengerPages: () -> Unit,
    onSaveMessengerPage: (payloadJson: String) -> Unit,
    onDeleteMessengerPage: (pageId: String) -> Unit,
    onTestMessengerReply: (pageId: String, question: String) -> Unit,
    onControlThread: (pageId: String, senderPsid: String, action: String) -> Unit,
    onPublishFacebook: (pageId: String, message: String, mode: String, imageBase64: String?) -> Unit,
) {
    val c = LocalDmxColors.current
    val context = LocalContext.current
    var subTab by remember { mutableIntStateOf(0) } // 0=Tạo bài, 1=Flow, 2=Đăng bài, 3=AI Mess

    // Tạo bài state
    var productName by remember { mutableStateOf("") }
    var listPrice by remember { mutableStateOf("") }
    var promoPrice by remember { mutableStateOf("") }
    var offers by remember { mutableStateOf("Trả góp 0%, giao lắp miễn phí tận nhà") }
    var highlights by remember { mutableStateOf("") }
    var contact by remember(state.activeStore) { mutableStateOf(state.activeStore?.shortTitle ?: "Điện Máy Xanh") }
    var ratio by remember { mutableStateOf("1:1") }
    var designStyle by remember { mutableStateOf("Năng động ĐMX") }
    var postStyleIdx by remember { mutableIntStateOf(0) } // 0=Hài hước, 1=Chuyên nghiệp, 2=Chốt sale

    // Đăng bài state
    var selectedFbPageId by remember(state.messengerPages) {
        mutableStateOf(state.messengerPages.firstOrNull()?.pageId.orEmpty())
    }
    var fbPostText by remember { mutableStateOf("") }
    var fbModeIdx by remember { mutableIntStateOf(0) } // 0=Nháp, 1=Công khai
    var fbImageBase64 by remember { mutableStateOf<String?>(null) }
    var fbImageLabel by remember { mutableStateOf("") }

    // AI Mess state
    var editingPage by remember { mutableStateOf<CauHinhAIMessengerPage?>(null) }
    var showCreatePage by remember { mutableStateOf(false) }
    var testQuestion by remember { mutableStateOf("Shop còn máy lạnh Inverter 1HP giá tốt không?") }

    LaunchedEffect(subTab) {
        if (subTab == 2 || subTab == 3) onLoadMessengerPages()
    }

    LaunchedEffect(state.marketingResult) {
        state.marketingResult?.let { res ->
            fbPostText = when (postStyleIdx) {
                1 -> res.chuyenNghiep
                2 -> res.chotSale
                else -> res.haiHuoc
            }
        }
    }

    val imagePicker = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.PickVisualMedia()
    ) { uri: Uri? ->
        if (uri != null) {
            runCatching {
                val bytes = context.contentResolver.openInputStream(uri)?.use { it.readBytes() }
                if (bytes != null && bytes.isNotEmpty()) {
                    val bmp = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
                    if (bmp != null) {
                        val maxDim = 1280f
                        val scale = max(1f, max(bmp.width, bmp.height) / maxDim)
                        val scaled = if (scale > 1.01f) {
                            Bitmap.createScaledBitmap(bmp, (bmp.width / scale).toInt(), (bmp.height / scale).toInt(), true)
                        } else bmp
                        val out = ByteArrayOutputStream()
                        scaled.compress(Bitmap.CompressFormat.JPEG, 86, out)
                        fbImageBase64 = Base64.encodeToString(out.toByteArray(), Base64.NO_WRAP)
                        fbImageLabel = "Đã chọn ảnh (${out.size() / 1024} KB)"
                        if (scaled !== bmp) scaled.recycle()
                        bmp.recycle()
                    }
                }
            }
        }
    }

    Column(modifier = Modifier.fillMaxSize().background(c.bg)) {
        Box(modifier = Modifier.padding(horizontal = 10.dp, vertical = 8.dp)) {
            IosSegmentedControl(
                labels = listOf("📝 Tạo bài", "🌊 Flow", "📘 Đăng bài", "🤖 AI Mess"),
                selectedIndex = subTab,
                onSelect = { subTab = it },
            )
        }

        when (subTab) {
            // ==================== TAB 0: TẠO BÀI (GEMINI AI) ====================
            0 -> LazyColumn(
                modifier = Modifier.fillMaxSize(),
                contentPadding = PaddingValues(horizontal = 10.dp, vertical = 4.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                item {
                    Surface(
                        shape = RoundedCornerShape(12.dp),
                        color = c.surface,
                        border = BorderStroke(1.dp, c.border),
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Column(modifier = Modifier.padding(11.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            Text("Thông tin sản phẩm & khuyến mãi", color = c.title, fontSize = 13.5.sp, fontWeight = FontWeight.ExtraBold)
                            OutlinedTextField(value = productName, onValueChange = { productName = it }, label = { Text("Tên sản phẩm (VD: Máy lạnh Daikin 1HP)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                OutlinedTextField(value = listPrice, onValueChange = { listPrice = it }, label = { Text("Giá niêm yết") }, singleLine = true, modifier = Modifier.weight(1f))
                                OutlinedTextField(value = promoPrice, onValueChange = { promoPrice = it }, label = { Text("Giá khuyến mãi") }, singleLine = true, modifier = Modifier.weight(1f))
                            }
                            OutlinedTextField(value = offers, onValueChange = { offers = it }, label = { Text("Ưu đãi kèm theo") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                            OutlinedTextField(value = highlights, onValueChange = { highlights = it }, label = { Text("Điểm nổi bật (tính năng, bảo hành...)") }, minLines = 2, maxLines = 4, modifier = Modifier.fillMaxWidth())
                            OutlinedTextField(value = contact, onValueChange = { contact = it }, label = { Text("Liên hệ / Siêu thị") }, singleLine = true, modifier = Modifier.fillMaxWidth())

                            Text("Tỉ lệ poster", color = c.muted, fontSize = 11.sp, fontWeight = FontWeight.Bold)
                            Row(modifier = Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                listOf("1:1", "3:4", "4:3", "9:16", "16:9").forEach { r ->
                                    val active = ratio == r
                                    Surface(
                                        shape = RoundedCornerShape(8.dp),
                                        color = if (active) c.primary else c.surfaceSubtle,
                                        border = BorderStroke(1.dp, if (active) c.primary else c.borderStrong),
                                        modifier = Modifier.clip(RoundedCornerShape(8.dp)).clickable { ratio = r },
                                    ) {
                                        Text(r, color = if (active) Color.White else c.text, fontSize = 11.5.sp, fontWeight = FontWeight.Bold, modifier = Modifier.padding(horizontal = 11.dp, vertical = 6.dp))
                                    }
                                }
                            }

                            Text("Phong cách thiết kế", color = c.muted, fontSize = 11.sp, fontWeight = FontWeight.Bold)
                            Row(modifier = Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                listOf("Đơn giản", "Năng động ĐMX", "Cao cấp", "Siêu sale bùng nổ").forEach { st ->
                                    val active = designStyle == st
                                    Surface(
                                        shape = RoundedCornerShape(8.dp),
                                        color = if (active) c.accentYellow else c.surfaceSubtle,
                                        border = BorderStroke(1.dp, if (active) c.accentYellowDark else c.borderStrong),
                                        modifier = Modifier.clip(RoundedCornerShape(8.dp)).clickable { designStyle = st },
                                    ) {
                                        Text(st, color = if (active) c.onYellow else c.text, fontSize = 11.5.sp, fontWeight = FontWeight.Bold, modifier = Modifier.padding(horizontal = 10.dp, vertical = 6.dp))
                                    }
                                }
                            }

                            Button(
                                onClick = {
                                    onGeneratePosts(productName.trim(), listPrice.trim(), promoPrice.trim(), offers.trim(), highlights.trim(), contact.trim(), designStyle, ratio)
                                },
                                enabled = productName.trim().isNotEmpty() && !state.isGeneratingMarketing,
                                shape = RoundedCornerShape(10.dp),
                                colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                                modifier = Modifier.fillMaxWidth().height(44.dp),
                            ) {
                                if (state.isGeneratingMarketing) {
                                    CircularProgressIndicator(modifier = Modifier.size(18.dp), strokeWidth = 2.dp, color = Color.White)
                                    Spacer(Modifier.width(8.dp))
                                    Text("AI đang viết 3 bài + Prompt...", fontWeight = FontWeight.Bold)
                                } else {
                                    Icon(Icons.Rounded.AutoAwesome, contentDescription = null, modifier = Modifier.size(18.dp))
                                    Spacer(Modifier.width(6.dp))
                                    Text("Tạo 3 bài Facebook + Prompt Flow", fontWeight = FontWeight.ExtraBold)
                                }
                            }
                        }
                    }
                }

                state.marketingResult?.let { res ->
                    item {
                        Surface(
                            shape = RoundedCornerShape(12.dp),
                            color = c.surface,
                            border = BorderStroke(1.dp, c.border),
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Column(modifier = Modifier.padding(11.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                                Text("✨ Kết quả 3 phong cách Facebook", color = c.title, fontSize = 13.5.sp, fontWeight = FontWeight.ExtraBold)
                                IosSegmentedControl(
                                    labels = listOf("😄 Hài hước", "💼 Chuyên nghiệp", "🔥 Chốt sale"),
                                    selectedIndex = postStyleIdx,
                                    onSelect = { postStyleIdx = it },
                                )
                                val activePost = when (postStyleIdx) {
                                    1 -> res.chuyenNghiep
                                    2 -> res.chotSale
                                    else -> res.haiHuoc
                                }
                                Surface(shape = RoundedCornerShape(9.dp), color = c.surfaceSubtle, modifier = Modifier.fillMaxWidth()) {
                                    Text(activePost, color = c.text, fontSize = 12.5.sp, lineHeight = 18.sp, modifier = Modifier.padding(10.dp))
                                }
                                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                    OutlinedButton(
                                        onClick = { onCopyText("bài đăng FB", activePost) },
                                        shape = RoundedCornerShape(9.dp),
                                        modifier = Modifier.weight(1f),
                                    ) {
                                        Icon(Icons.Rounded.ContentCopy, contentDescription = null, modifier = Modifier.size(16.dp))
                                        Spacer(Modifier.width(4.dp))
                                        Text("Sao chép", fontSize = 12.sp, fontWeight = FontWeight.Bold)
                                    }
                                    Button(
                                        onClick = {
                                            fbPostText = activePost
                                            subTab = 2
                                        },
                                        shape = RoundedCornerShape(9.dp),
                                        colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                                        modifier = Modifier.weight(1f),
                                    ) {
                                        Icon(Icons.AutoMirrored.Rounded.Send, contentDescription = null, modifier = Modifier.size(16.dp))
                                        Spacer(Modifier.width(4.dp))
                                        Text("Đưa sang Đăng FB", fontSize = 12.sp, fontWeight = FontWeight.Bold)
                                    }
                                }
                                if (res.promptFlow.isNotBlank()) {
                                    HorizontalDivider(color = c.border)
                                    Text("🌊 Prompt Google Flow", color = c.primaryDark, fontSize = 12.sp, fontWeight = FontWeight.ExtraBold)
                                    Surface(shape = RoundedCornerShape(9.dp), color = c.headerSubtle, modifier = Modifier.fillMaxWidth()) {
                                        Text(res.promptFlow, color = c.text, fontSize = 11.5.sp, modifier = Modifier.padding(9.dp))
                                    }
                                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                        OutlinedButton(
                                            onClick = { onCopyText("Prompt Flow", res.promptFlow) },
                                            shape = RoundedCornerShape(9.dp),
                                            modifier = Modifier.weight(1f),
                                        ) { Text("Copy Prompt", fontSize = 12.sp, fontWeight = FontWeight.Bold) }
                                        Button(
                                            onClick = { subTab = 1 },
                                            shape = RoundedCornerShape(9.dp),
                                            colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                                            modifier = Modifier.weight(1f),
                                        ) { Text("Mở Flow →", fontSize = 12.sp, fontWeight = FontWeight.Bold) }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ==================== TAB 1: GOOGLE FLOW WEBVIEW ====================
            1 -> Column(modifier = Modifier.fillMaxSize()) {
                Surface(color = c.surface, border = BorderStroke(0.8.dp, c.border), modifier = Modifier.fillMaxWidth()) {
                    Row(
                        modifier = Modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 7.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(6.dp),
                    ) {
                        Button(
                            onClick = {
                                val p = state.marketingResult?.promptFlow.orEmpty()
                                if (p.isNotBlank()) onCopyText("Prompt Flow", p)
                            },
                            enabled = !state.marketingResult?.promptFlow.isNullOrBlank(),
                            shape = RoundedCornerShape(8.dp),
                            colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                            contentPadding = PaddingValues(horizontal = 10.dp, vertical = 6.dp),
                            modifier = Modifier.height(34.dp),
                        ) {
                            Icon(Icons.Rounded.ContentCopy, contentDescription = null, modifier = Modifier.size(14.dp))
                            Spacer(Modifier.width(4.dp))
                            Text("Copy Prompt", fontSize = 11.5.sp, fontWeight = FontWeight.Bold)
                        }
                        Spacer(Modifier.weight(1f))
                        OutlinedButton(
                            onClick = {
                                val intent = Intent(Intent.ACTION_VIEW, Uri.parse("https://labs.google/fx/tools/flow"))
                                context.startActivity(intent)
                            },
                            shape = RoundedCornerShape(8.dp),
                            contentPadding = PaddingValues(horizontal = 10.dp, vertical = 6.dp),
                            modifier = Modifier.height(34.dp),
                        ) {
                            Icon(Icons.Rounded.OpenInBrowser, contentDescription = null, modifier = Modifier.size(15.dp))
                            Spacer(Modifier.width(4.dp))
                            Text("Mở Chrome", fontSize = 11.5.sp, fontWeight = FontWeight.Bold)
                        }
                    }
                }
                AndroidView(
                    factory = { ctx ->
                        WebView(ctx).apply {
                            settings.javaScriptEnabled = true
                            settings.domStorageEnabled = true
                            webViewClient = WebViewClient()
                            loadUrl("https://labs.google/fx/tools/flow")
                        }
                    },
                    modifier = Modifier.fillMaxSize().weight(1f),
                )
            }

            // ==================== TAB 2: ĐĂNG BÀI FANPAGE FACEBOOK ====================
            2 -> LazyColumn(
                modifier = Modifier.fillMaxSize(),
                contentPadding = PaddingValues(10.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                item {
                    val activePage = state.messengerPages.firstOrNull { it.pageId == selectedFbPageId } ?: state.messengerPages.firstOrNull()
                    var showPageMenu by remember { mutableStateOf(false) }

                    Surface(
                        shape = RoundedCornerShape(12.dp),
                        color = c.surface,
                        border = BorderStroke(1.dp, c.border),
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Column(modifier = Modifier.padding(11.dp), verticalArrangement = Arrangement.spacedBy(9.dp)) {
                            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween, modifier = Modifier.fillMaxWidth()) {
                                Text("📘 Đăng bài lên Fanpage Facebook", color = c.title, fontSize = 13.5.sp, fontWeight = FontWeight.ExtraBold)
                                IconButton(onClick = onLoadMessengerPages, modifier = Modifier.size(30.dp)) {
                                    Icon(Icons.Rounded.Refresh, contentDescription = "Tải lại Page", tint = c.primary, modifier = Modifier.size(18.dp))
                                }
                            }

                            if (state.messengerPages.isEmpty()) {
                                Surface(shape = RoundedCornerShape(9.dp), color = c.warningBg, modifier = Modifier.fillMaxWidth()) {
                                    Column(modifier = Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                                        Text(
                                            text = "Chưa có Fanpage nào lưu Token trên Cloudflare. Vui lòng thêm Page trong tab 🤖 AI Mess.",
                                            color = c.warning,
                                            fontSize = 12.sp,
                                            fontWeight = FontWeight.Bold,
                                        )
                                        OutlinedButton(onClick = { subTab = 3 }, shape = RoundedCornerShape(8.dp)) {
                                            Text("Mở tab AI Mess", fontWeight = FontWeight.Bold, fontSize = 12.sp)
                                        }
                                    }
                                }
                            } else {
                                Box {
                                    Surface(
                                        shape = RoundedCornerShape(9.dp),
                                        color = c.headerSubtle,
                                        border = BorderStroke(1.dp, c.borderBlueLight),
                                        modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(9.dp)).clickable { showPageMenu = true },
                                    ) {
                                        Row(modifier = Modifier.padding(horizontal = 11.dp, vertical = 10.dp), verticalAlignment = Alignment.CenterVertically) {
                                            Column(modifier = Modifier.weight(1f)) {
                                                Text(activePage?.tenFanpage?.ifBlank { activePage.pageId } ?: "Chọn Fanpage", color = c.primaryDark, fontSize = 13.sp, fontWeight = FontWeight.ExtraBold)
                                                Text("ID: ${activePage?.pageId} • Token: ••••${activePage?.tokenCuoi.orEmpty()}", color = c.muted, fontSize = 10.5.sp)
                                            }
                                            StatusPill(if (activePage?.coToken == true) "Sẵn sàng" else "Thiếu token", if (activePage?.coToken == true) c.successBg else c.dangerPill, if (activePage?.coToken == true) c.success else c.danger)
                                        }
                                    }
                                    DropdownMenu(expanded = showPageMenu, onDismissRequest = { showPageMenu = false }) {
                                        state.messengerPages.forEach { pg ->
                                            DropdownMenuItem(
                                                text = { Text("${pg.tenFanpage.ifBlank { pg.pageId }} (${pg.pageId})") },
                                                onClick = { showPageMenu = false; selectedFbPageId = pg.pageId },
                                            )
                                        }
                                    }
                                }
                            }

                            IosSegmentedControl(
                                labels = listOf("🔒 Bản nháp (Test)", "🌍 Công khai ngay"),
                                selectedIndex = fbModeIdx,
                                onSelect = { fbModeIdx = it },
                            )

                            OutlinedButton(
                                onClick = { imagePicker.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly)) },
                                shape = RoundedCornerShape(9.dp),
                                modifier = Modifier.fillMaxWidth(),
                            ) {
                                Icon(Icons.Rounded.AddPhotoAlternate, contentDescription = null, tint = c.primary, modifier = Modifier.size(18.dp))
                                Spacer(Modifier.width(6.dp))
                                Text(fbImageLabel.ifBlank { "Đính kèm ảnh poster (tùy chọn)" }, color = c.primaryDark, fontSize = 12.sp, fontWeight = FontWeight.Bold)
                            }
                            if (fbImageBase64 != null) {
                                TextButton(onClick = { fbImageBase64 = null; fbImageLabel = "" }) {
                                    Text("Gỡ ảnh đính kèm", color = c.danger, fontSize = 11.5.sp)
                                }
                            }

                            OutlinedTextField(
                                value = fbPostText,
                                onValueChange = { fbPostText = it },
                                label = { Text("Nội dung bài đăng Facebook") },
                                minLines = 5,
                                maxLines = 10,
                                modifier = Modifier.fillMaxWidth(),
                            )

                            Button(
                                onClick = {
                                    val pid = activePage?.pageId ?: return@Button
                                    onPublishFacebook(pid, fbPostText.trim(), if (fbModeIdx == 1) "public" else "draft", fbImageBase64)
                                },
                                enabled = activePage != null && activePage.coToken && fbPostText.trim().isNotEmpty() && !state.isPublishingFb,
                                shape = RoundedCornerShape(10.dp),
                                colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                                modifier = Modifier.fillMaxWidth().height(44.dp),
                            ) {
                                if (state.isPublishingFb) {
                                    CircularProgressIndicator(modifier = Modifier.size(18.dp), strokeWidth = 2.dp, color = Color.White)
                                } else {
                                    Icon(Icons.AutoMirrored.Rounded.Send, contentDescription = null, modifier = Modifier.size(17.dp))
                                    Spacer(Modifier.width(6.dp))
                                    Text(if (fbModeIdx == 1) "Đăng Công Khai lên Fanpage" else "Lưu Nháp lên Fanpage", fontWeight = FontWeight.ExtraBold)
                                }
                            }

                            if (state.fbPublishStatus.isNotBlank()) {
                                Surface(shape = RoundedCornerShape(9.dp), color = c.headerSubtle, modifier = Modifier.fillMaxWidth()) {
                                    Text(state.fbPublishStatus, color = c.primaryDark, fontSize = 12.sp, fontWeight = FontWeight.Bold, modifier = Modifier.padding(10.dp))
                                }
                            }
                        }
                    }
                }
            }

            // ==================== TAB 3: AI MESSENGER FANPAGE ====================
            else -> LazyColumn(
                modifier = Modifier.fillMaxSize(),
                contentPadding = PaddingValues(10.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                item {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        Button(
                            onClick = { showCreatePage = true },
                            shape = RoundedCornerShape(9.dp),
                            colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                            modifier = Modifier.weight(1f),
                        ) {
                            Icon(Icons.Rounded.Add, contentDescription = null, modifier = Modifier.size(16.dp))
                            Spacer(Modifier.width(4.dp))
                            Text("Thêm Fanpage AI Messenger", fontSize = 12.sp, fontWeight = FontWeight.Bold)
                        }
                        OutlinedButton(onClick = onLoadMessengerPages, shape = RoundedCornerShape(9.dp)) {
                            Icon(Icons.Rounded.Refresh, contentDescription = "Làm mới", modifier = Modifier.size(17.dp))
                        }
                    }
                }

                if (state.messengerWebhookUrl.isNotBlank()) {
                    item {
                        Surface(
                            shape = RoundedCornerShape(10.dp),
                            color = c.headerSubtle,
                            border = BorderStroke(1.dp, c.borderBlueLight),
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Row(
                                modifier = Modifier.padding(horizontal = 10.dp, vertical = 8.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Column(modifier = Modifier.weight(1f)) {
                                    Text("Webhook URL (Meta App):", color = c.muted, fontSize = 10.5.sp, fontWeight = FontWeight.Bold)
                                    Text(state.messengerWebhookUrl, color = c.primaryDark, fontSize = 11.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                }
                                IconButton(onClick = { onCopyText("Webhook URL", state.messengerWebhookUrl) }) {
                                    Icon(Icons.Rounded.ContentCopy, contentDescription = "Copy", tint = c.primary, modifier = Modifier.size(17.dp))
                                }
                            }
                        }
                    }
                }

                if (state.messengerPages.isEmpty()) {
                    item {
                        Surface(shape = RoundedCornerShape(12.dp), color = c.surface, border = BorderStroke(1.dp, c.border), modifier = Modifier.fillMaxWidth()) {
                            Text(
                                text = "Chưa có Fanpage nào được cấu hình AI Messenger. Bấm '+ Thêm Fanpage AI Messenger' để kết nối.",
                                color = c.muted,
                                fontSize = 12.5.sp,
                                modifier = Modifier.padding(20.dp),
                            )
                        }
                    }
                } else {
                    items(state.messengerPages, key = { it.pageId }) { pg ->
                        Surface(
                            shape = RoundedCornerShape(12.dp),
                            color = c.surface,
                            border = BorderStroke(1.dp, c.border),
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Column(modifier = Modifier.padding(11.dp), verticalArrangement = Arrangement.spacedBy(7.dp)) {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text(pg.tenFanpage.ifBlank { "Fanpage ${pg.pageId}" }, color = c.title, fontSize = 14.sp, fontWeight = FontWeight.Black)
                                        Text("ID: ${pg.pageId} • Đã trả lời: ${pg.tongTinDaTraLoi} tin", color = c.muted, fontSize = 11.sp)
                                    }
                                    StatusPill(
                                        text = if (pg.batAi) "AI BẬT" else "AI TẮT",
                                        bg = if (pg.batAi) c.successBg else c.dangerPill,
                                        fg = if (pg.batAi) c.success else c.danger,
                                    )
                                }
                                Text("Siêu thị: ${pg.tenSieuThi.ifBlank { "--" }} • Hotline: ${pg.hotline.ifBlank { "--" }}", color = c.subtext, fontSize = 11.5.sp)

                                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                    OutlinedButton(onClick = { editingPage = pg }, shape = RoundedCornerShape(8.dp), modifier = Modifier.weight(1f)) {
                                        Text("Cấu hình AI", fontSize = 12.sp, fontWeight = FontWeight.Bold)
                                    }
                                    OutlinedButton(
                                        onClick = { onDeleteMessengerPage(pg.pageId) },
                                        shape = RoundedCornerShape(8.dp),
                                        border = BorderStroke(1.dp, c.dangerBar.copy(alpha = 0.45f)),
                                    ) {
                                        Icon(Icons.Rounded.DeleteOutline, contentDescription = "Xóa", tint = c.danger, modifier = Modifier.size(17.dp))
                                    }
                                }

                                // Quick Test AI reply
                                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                    OutlinedTextField(
                                        value = testQuestion,
                                        onValueChange = { testQuestion = it },
                                        placeholder = { Text("Hỏi thử AI Messenger...", fontSize = 11.5.sp) },
                                        singleLine = true,
                                        modifier = Modifier.weight(1f),
                                    )
                                    Button(
                                        onClick = { onTestMessengerReply(pg.pageId, testQuestion.trim()) },
                                        enabled = testQuestion.isNotBlank() && !state.isLoadingMessenger,
                                        shape = RoundedCornerShape(8.dp),
                                        colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                                    ) { Text("Thử", fontSize = 12.sp, fontWeight = FontWeight.Bold) }
                                }

                                if (state.messengerTestReply.isNotBlank()) {
                                    Surface(shape = RoundedCornerShape(8.dp), color = c.surfaceSubtle, modifier = Modifier.fillMaxWidth()) {
                                        Text("🤖 ${state.messengerTestReply}", color = c.text, fontSize = 11.5.sp, modifier = Modifier.padding(8.dp))
                                    }
                                }

                                // Recent conversations + pause/resume
                                if (pg.hoiThoaiGanDay.isNotEmpty()) {
                                    HorizontalDivider(color = c.border)
                                    Text("Hội thoại gần đây (${pg.hoiThoaiGanDay.size})", color = c.muted, fontSize = 11.sp, fontWeight = FontWeight.Bold)
                                    pg.hoiThoaiGanDay.take(5).forEach { ht ->
                                        Row(
                                            modifier = Modifier.fillMaxWidth().clip(RoundedCornerShape(7.dp)).background(c.surfaceSubtle).padding(horizontal = 8.dp, vertical = 6.dp),
                                            verticalAlignment = Alignment.CenterVertically,
                                        ) {
                                            Column(modifier = Modifier.weight(1f)) {
                                                Text(ht.tenKhach.ifBlank { ht.senderPsid }, color = c.title, fontSize = 12.sp, fontWeight = FontWeight.Bold)
                                                Text(ht.tinCuoi, color = c.muted, fontSize = 10.5.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                            }
                                            IconButton(
                                                onClick = {
                                                    val act = if (ht.dangTamDung) "resume" else "pause"
                                                    onControlThread(pg.pageId, ht.senderPsid, act)
                                                },
                                                modifier = Modifier.size(30.dp),
                                            ) {
                                                Icon(
                                                    imageVector = if (ht.dangTamDung) Icons.Rounded.PlayCircle else Icons.Rounded.PauseCircle,
                                                    contentDescription = if (ht.dangTamDung) "Bật lại AI" else "Tạm dừng AI",
                                                    tint = if (ht.dangTamDung) c.success else c.warning,
                                                    modifier = Modifier.size(20.dp),
                                                )
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    if (showCreatePage || editingPage != null) {
        MessengerPageEditorDialog(
            initial = editingPage,
            defaultStoreName = state.activeStore?.shortTitle.orEmpty(),
            onDismiss = { showCreatePage = false; editingPage = null },
            onSave = { json ->
                showCreatePage = false
                editingPage = null
                onSaveMessengerPage(json)
            },
        )
    }
}

@Composable
private fun MessengerPageEditorDialog(
    initial: CauHinhAIMessengerPage?,
    defaultStoreName: String,
    onDismiss: () -> Unit,
    onSave: (String) -> Unit,
) {
    val c = LocalDmxColors.current
    var pageId by remember { mutableStateOf(initial?.pageId.orEmpty()) }
    var tenPage by remember { mutableStateOf(initial?.tenFanpage.orEmpty()) }
    var token by remember { mutableStateOf("") }
    var batAi by remember { mutableStateOf(initial?.batAi ?: true) }
    var tenST by remember { mutableStateOf(initial?.tenSieuThi?.ifBlank { defaultStoreName } ?: defaultStoreName) }
    var hotline by remember { mutableStateOf(initial?.hotline.orEmpty()) }
    var gioMoCua by remember { mutableStateOf(initial?.gioMoCua ?: "08:00 - 22:00 hàng ngày") }
    var kienThuc by remember { mutableStateOf(initial?.kienThuc.orEmpty()) }
    var giongDieu by remember { mutableStateOf(initial?.giongDieu ?: "thân thiện, lịch sự, xưng em gọi anh/chị") }

    Dialog(onDismissRequest = onDismiss, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        Surface(shape = RoundedCornerShape(16.dp), color = c.surface, border = BorderStroke(1.dp, c.border), modifier = Modifier.fillMaxWidth(0.94f).heightIn(max = 680.dp)) {
            Column {
                Row(modifier = Modifier.fillMaxWidth().background(c.primary).padding(horizontal = 14.dp, vertical = 11.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text(if (initial == null) "Thêm Fanpage AI Messenger" else "Cấu hình AI Messenger", color = Color.White, fontSize = 15.sp, fontWeight = FontWeight.Black, modifier = Modifier.weight(1f))
                    IconButton(onClick = onDismiss) { Icon(Icons.Rounded.Close, contentDescription = "Đóng", tint = Color.White) }
                }
                Box(modifier = Modifier.fillMaxWidth().height(3.dp).background(c.accentYellow))
                LazyColumn(modifier = Modifier.weight(1f, fill = false), contentPadding = PaddingValues(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    item {
                        OutlinedTextField(value = pageId, onValueChange = { pageId = it }, label = { Text("Page ID Facebook") }, enabled = initial == null, singleLine = true, modifier = Modifier.fillMaxWidth())
                    }
                    item {
                        OutlinedTextField(value = tenPage, onValueChange = { tenPage = it }, label = { Text("Tên Fanpage") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                    }
                    item {
                        OutlinedTextField(value = token, onValueChange = { token = it }, label = { Text(if (initial?.coToken == true) "Page Access Token (để trống nếu giữ nguyên)" else "Page Access Token") }, singleLine = true, modifier = Modifier.fillMaxWidth())
                    }
                    item {
                        Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.SpaceBetween) {
                            Text("Bật AI tự động trả lời Messenger", fontWeight = FontWeight.Bold, color = c.title)
                            Switch(checked = batAi, onCheckedChange = { batAi = it })
                        }
                    }
                    item { OutlinedTextField(value = tenST, onValueChange = { tenST = it }, label = { Text("Tên siêu thị") }, singleLine = true, modifier = Modifier.fillMaxWidth()) }
                    item {
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            OutlinedTextField(value = hotline, onValueChange = { hotline = it }, label = { Text("Hotline") }, singleLine = true, modifier = Modifier.weight(1f))
                            OutlinedTextField(value = gioMoCua, onValueChange = { gioMoCua = it }, label = { Text("Giờ mở cửa") }, singleLine = true, modifier = Modifier.weight(1f))
                        }
                    }
                    item { OutlinedTextField(value = giongDieu, onValueChange = { giongDieu = it }, label = { Text("Giọng điệu AI") }, singleLine = true, modifier = Modifier.fillMaxWidth()) }
                    item { OutlinedTextField(value = kienThuc, onValueChange = { kienThuc = it }, label = { Text("Kiến thức cửa hàng / Khuyến mãi") }, minLines = 3, maxLines = 6, modifier = Modifier.fillMaxWidth()) }
                }
                Row(modifier = Modifier.fillMaxWidth().background(c.surfaceSubtle).padding(10.dp), horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.End)) {
                    OutlinedButton(onClick = onDismiss, shape = RoundedCornerShape(10.dp)) { Text("Hủy") }
                    Button(
                        onClick = {
                            if (pageId.trim().isNotEmpty()) {
                                val payload = buildJsonObject {
                                    put("page_id", pageId.trim())
                                    put("ten_fanpage", tenPage.trim())
                                    put("bat_ai", batAi)
                                    put("ten_sieu_thi", tenST.trim())
                                    put("hotline", hotline.trim())
                                    put("gio_mo_cua", gioMoCua.trim())
                                    put("giong_dieu", giongDieu.trim())
                                    put("kien_thuc", kienThuc.trim())
                                    put("phut_tam_dung_khi_nv_tra_loi", 60)
                                    put("bao_tin_line_khi_co_sdt", true)
                                    if (token.trim().isNotEmpty()) put("page_access_token", token.trim())
                                }.toString()
                                onSave(payload)
                            }
                        },
                        enabled = pageId.trim().isNotEmpty(),
                        shape = RoundedCornerShape(10.dp),
                        colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                    ) { Text("Lưu Cloudflare D1", fontWeight = FontWeight.ExtraBold) }
                }
            }
        }
    }
}
