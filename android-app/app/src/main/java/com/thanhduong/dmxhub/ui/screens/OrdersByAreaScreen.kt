package com.thanhduong.dmxhub.ui.screens

import android.net.Uri
import android.provider.OpenableColumns
import androidx.activity.compose.rememberLauncherForActivityResult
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
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.CloudDownload
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.UploadFile
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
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
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.thanhduong.dmxhub.data.model.ThongKeXaPhuong
import com.thanhduong.dmxhub.domain.DmxCalculator
import com.thanhduong.dmxhub.domain.OrdersByAreaParser
import com.thanhduong.dmxhub.domain.ProvinceVtbParser
import com.thanhduong.dmxhub.ui.components.IosSegmentedControl
import com.thanhduong.dmxhub.ui.components.StatusPill
import com.thanhduong.dmxhub.ui.state.DmxUiState
import com.thanhduong.dmxhub.ui.theme.LocalDmxColors
import kotlin.math.max
import kotlin.math.min

/**
 * Exact replica of iOS ManHinhDonHangDiaChi.swift:
 * - Permission lock banner if !canViewOrdersByArea
 * - Excel (.xlsx) & Google Sheet auto-saved import
 * - Industry chips + Hide cancelled orders switch + Search
 * - Two views: Xã / Phường ranking (tap for product breakdown!) | Sản phẩm ranking
 * - Export PNG ranking card
 */
@Composable
fun OrdersByAreaScreen(
    state: DmxUiState,
    onImportExcelBytes: (fileName: String, bytes: ByteArray) -> Unit,
    onImportGoogleSheet: (url: String) -> Unit,
    onExportPng: (title: String, industryFilter: String, communes: List<ThongKeXaPhuong>, hasPrice: Boolean) -> Unit,
) {
    val c = LocalDmxColors.current
    val context = LocalContext.current

    if (state.session?.canViewOrdersByArea != true) {
        Box(
            modifier = Modifier.fillMaxSize().background(c.bg).padding(16.dp),
            contentAlignment = Alignment.Center,
        ) {
            Surface(
                shape = RoundedCornerShape(14.dp),
                color = c.dangerBg,
                border = BorderStroke(1.dp, c.dangerBar.copy(alpha = 0.45f)),
                modifier = Modifier.fillMaxWidth(),
            ) {
                Column(
                    modifier = Modifier.padding(18.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Icon(Icons.Rounded.Lock, contentDescription = null, tint = c.danger, modifier = Modifier.size(32.dp))
                    Text(
                        text = "Tài khoản chưa được cấp quyền Đơn hàng theo Xã",
                        color = c.danger,
                        fontSize = 14.5.sp,
                        fontWeight = FontWeight.ExtraBold,
                        textAlign = TextAlign.Center,
                    )
                    Text(
                        text = "Vui lòng liên hệ Admin bật quyền xem Đơn hàng theo Xã trong mục Quản trị.",
                        color = c.text,
                        fontSize = 12.5.sp,
                        textAlign = TextAlign.Center,
                    )
                }
            }
        }
        return
    }

    val data = state.ordersData
    var activeTab by remember { mutableIntStateOf(0) } // 0 = Xã/Phường, 1 = Sản phẩm
    var sheetUrlInput by remember(state.ordersSheetUrl) { mutableStateOf(state.ordersSheetUrl) }
    var selectedIndustry by remember(data?.tenFile) { mutableStateOf("__ALL__") }
    var excludeCancelled by remember { mutableStateOf(true) }
    var searchQuery by remember { mutableStateOf("") }
    var inspectedCommune by remember { mutableStateOf<ThongKeXaPhuong?>(null) }

    val filePicker = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.OpenDocument()
    ) { uri: Uri? ->
        if (uri != null) {
            runCatching {
                var displayName = "DonHangXa.xlsx"
                context.contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                    val nameIdx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (nameIdx >= 0 && cursor.moveToFirst()) {
                        displayName = cursor.getString(nameIdx) ?: displayName
                    }
                }
                val bytes = context.contentResolver.openInputStream(uri)?.use { it.readBytes() }
                if (bytes != null && bytes.isNotEmpty()) {
                    onImportExcelBytes(displayName, bytes)
                }
            }
        }
    }

    val filteredOrders = remember(data, selectedIndustry, excludeCancelled) {
        data?.cacDonHang.orEmpty().filter { d ->
            val okHuy = !excludeCancelled || !d.daHuy
            val okInd = selectedIndustry == "__ALL__" ||
                ProvinceVtbParser.normalizeSearch(d.nganhHang) == ProvinceVtbParser.normalizeSearch(selectedIndustry)
            okHuy && okInd
        }
    }
    val communes = remember(filteredOrders, searchQuery) {
        val base = OrdersByAreaParser.aggregateByCommune(filteredOrders)
        val q = ProvinceVtbParser.normalizeSearch(searchQuery)
        if (q.isEmpty()) base else base.filter { ProvinceVtbParser.normalizeSearch(it.xaPhuong).contains(q) }
    }
    val products = remember(filteredOrders, searchQuery) {
        val base = OrdersByAreaParser.aggregateByProduct(filteredOrders)
        val q = ProvinceVtbParser.normalizeSearch(searchQuery)
        if (q.isEmpty()) base else base.filter {
            ProvinceVtbParser.normalizeSearch(it.tenSanPham).contains(q) ||
                ProvinceVtbParser.normalizeSearch(it.nganhHang).contains(q)
        }
    }
    val totalRev = remember(filteredOrders) {
        val list = filteredOrders.mapNotNull { it.thanhTien }
        if (list.isEmpty()) null else list.sum()
    }
    val topBotCount = if (communes.size >= 4) max(1, min(5, communes.size / 4)) else 0

    LazyColumn(
        modifier = Modifier.fillMaxSize().background(c.bg),
        contentPadding = PaddingValues(10.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        // 1. Source import card
        item {
            Surface(
                shape = RoundedCornerShape(12.dp),
                color = c.surface,
                border = BorderStroke(1.dp, c.border),
                modifier = Modifier.fillMaxWidth(),
            ) {
                Column(modifier = Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        Button(
                            onClick = {
                                filePicker.launch(
                                    arrayOf(
                                        "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                                        "application/octet-stream",
                                        "*/*",
                                    )
                                )
                            },
                            enabled = !state.isLoadingOrders,
                            shape = RoundedCornerShape(9.dp),
                            colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                            contentPadding = PaddingValues(horizontal = 12.dp, vertical = 8.dp),
                        ) {
                            Icon(Icons.Rounded.UploadFile, contentDescription = null, tint = c.accentYellow, modifier = Modifier.size(16.dp))
                            Spacer(Modifier.width(5.dp))
                            Text("Chọn Excel (.xlsx)", color = c.accentYellow, fontSize = 12.sp, fontWeight = FontWeight.ExtraBold)
                        }
                        Text(
                            text = data?.tenFile?.takeIf { it.isNotBlank() }?.let { "📄 $it" } ?: "Chưa chọn file đơn hàng",
                            color = if (data != null) c.primaryDark else c.muted,
                            fontSize = 11.5.sp,
                            fontWeight = FontWeight.SemiBold,
                            maxLines = 2,
                            overflow = TextOverflow.Ellipsis,
                            modifier = Modifier.weight(1f),
                        )
                    }

                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(6.dp),
                    ) {
                        OutlinedTextField(
                            value = sheetUrlInput,
                            onValueChange = { sheetUrlInput = it },
                            placeholder = { Text("Hoặc dán link Google Sheet...", fontSize = 12.sp) },
                            singleLine = true,
                            modifier = Modifier.weight(1f),
                        )
                        Button(
                            onClick = { if (sheetUrlInput.isNotBlank()) onImportGoogleSheet(sheetUrlInput.trim()) },
                            enabled = !state.isLoadingOrders && sheetUrlInput.isNotBlank(),
                            shape = RoundedCornerShape(9.dp),
                            colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                            contentPadding = PaddingValues(horizontal = 12.dp, vertical = 10.dp),
                        ) {
                            if (state.isLoadingOrders) {
                                CircularProgressIndicator(modifier = Modifier.size(16.dp), strokeWidth = 2.dp, color = Color.White)
                            } else {
                                Icon(Icons.Rounded.CloudDownload, contentDescription = null, modifier = Modifier.size(16.dp))
                                Spacer(Modifier.width(4.dp))
                                Text("Tải", fontWeight = FontWeight.Bold, fontSize = 12.sp)
                            }
                        }
                    }

                    if (data != null) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.SpaceBetween,
                        ) {
                            Text(
                                text = "Loại bỏ đơn đã hủy",
                                color = c.text,
                                fontSize = 12.sp,
                                fontWeight = FontWeight.SemiBold,
                            )
                            Switch(checked = excludeCancelled, onCheckedChange = { excludeCancelled = it })
                        }

                        if (data.danhSachNganhHang.isNotEmpty()) {
                            Row(
                                modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
                                horizontalArrangement = Arrangement.spacedBy(6.dp),
                            ) {
                                val chips = listOf("__ALL__" to "Tất cả") + data.danhSachNganhHang.map { it to it }
                                chips.forEach { (id, label) ->
                                    val active = selectedIndustry == id
                                    Surface(
                                        shape = RoundedCornerShape(16.dp),
                                        color = if (active) c.primary else c.surfaceSubtle,
                                        border = BorderStroke(1.dp, if (active) c.primary else c.borderStrong),
                                        modifier = Modifier
                                            .clip(RoundedCornerShape(16.dp))
                                            .clickable { selectedIndustry = id },
                                    ) {
                                        Text(
                                            text = label,
                                            color = if (active) Color.White else c.text,
                                            fontSize = 11.5.sp,
                                            fontWeight = FontWeight.Bold,
                                            modifier = Modifier.padding(horizontal = 11.dp, vertical = 6.dp),
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        if (data == null) {
            item {
                Surface(
                    shape = RoundedCornerShape(12.dp),
                    color = c.surface,
                    border = BorderStroke(1.dp, c.border),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Text(
                        text = "📍 Nạp file Excel Đơn hàng theo Xã / Phường (.xlsx) để tự động xếp hạng khu vực bán mạnh/yếu, thống kê sản phẩm bán chạy và xuất ảnh báo cáo.",
                        color = c.muted,
                        fontSize = 13.sp,
                        textAlign = TextAlign.Center,
                        modifier = Modifier.fillMaxWidth().padding(24.dp),
                    )
                }
            }
        } else {
            // 2. Summary KPI Strip
            item {
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                    AreaKpiBox("TỔNG ĐƠN", DmxCalculator.fmtNum(filteredOrders.size.toDouble(), 0), c.primary, Modifier.weight(1f))
                    AreaKpiBox("XÃ / PHƯỜNG", DmxCalculator.fmtNum(communes.size.toDouble(), 0), c.indigo, Modifier.weight(1f))
                    AreaKpiBox(
                        label = if (totalRev != null) "DOANH THU" else "TỔNG SL",
                        value = if (totalRev != null) OrdersByAreaParser.formatCurrencyVnd(totalRev)
                        else DmxCalculator.fmtNum(filteredOrders.sumOf { it.soLuong }.toDouble(), 0),
                        color = c.success,
                        modifier = Modifier.weight(1f),
                    )
                }
            }

            // 3. View Switcher + Search + Export PNG
            item {
                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    IosSegmentedControl(
                        labels = listOf("📍 Xã / Phường (${communes.size})", "📦 Sản phẩm (${products.size})"),
                        selectedIndex = activeTab,
                        onSelect = { activeTab = it },
                    )
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        OutlinedTextField(
                            value = searchQuery,
                            onValueChange = { searchQuery = it },
                            placeholder = { Text(if (activeTab == 0) "Tìm tên xã/phường..." else "Tìm sản phẩm...", fontSize = 12.sp) },
                            leadingIcon = { Icon(Icons.Rounded.Search, contentDescription = null, modifier = Modifier.size(18.dp)) },
                            singleLine = true,
                            shape = RoundedCornerShape(10.dp),
                            modifier = Modifier.weight(1f),
                        )
                        OutlinedButton(
                            onClick = {
                                onExportPng(
                                    data.tieuDeBaoCao.ifBlank { "Đơn hàng theo Xã / Phường" },
                                    if (selectedIndustry == "__ALL__") "Tất cả ngành hàng" else selectedIndustry,
                                    communes.take(40),
                                    data.coCotDonGia,
                                )
                            },
                            shape = RoundedCornerShape(10.dp),
                            modifier = Modifier.height(50.dp),
                        ) {
                            Icon(Icons.Rounded.Download, contentDescription = "Xuất PNG", tint = c.primary, modifier = Modifier.size(18.dp))
                        }
                    }
                }
            }

            if (activeTab == 0) {
                item {
                    Surface(
                        shape = RoundedCornerShape(topStart = 10.dp, topEnd = 10.dp),
                        color = c.accentYellow,
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Row(modifier = Modifier.fillMaxWidth().padding(horizontal = 8.dp, vertical = 8.dp)) {
                            Text("#", color = c.onYellow, fontSize = 11.sp, fontWeight = FontWeight.Black, modifier = Modifier.width(26.dp), textAlign = TextAlign.Center)
                            Text("XÃ / PHƯỜNG", color = c.onYellow, fontSize = 11.sp, fontWeight = FontWeight.Black, modifier = Modifier.weight(1f))
                            Text("ĐƠN / SL", color = c.onYellow, fontSize = 11.sp, fontWeight = FontWeight.Black, modifier = Modifier.width(74.dp), textAlign = TextAlign.End)
                            if (data.coCotDonGia) {
                                Text("DOANH THU", color = c.onYellow, fontSize = 11.sp, fontWeight = FontWeight.Black, modifier = Modifier.width(78.dp), textAlign = TextAlign.End)
                            }
                        }
                    }
                }

                itemsIndexed(communes, key = { _, x -> x.xaPhuong }) { idx, xa ->
                    val isTop = topBotCount > 0 && idx < topBotCount
                    val isBot = topBotCount > 0 && idx >= communes.size - topBotCount
                    val bg = when {
                        isTop -> c.successBg.copy(alpha = 0.45f)
                        isBot -> c.dangerBg
                        else -> c.surface
                    }
                    Surface(
                        shape = RoundedCornerShape(9.dp),
                        color = bg,
                        border = BorderStroke(0.8.dp, c.border),
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(9.dp))
                            .clickable { inspectedCommune = xa },
                    ) {
                        Row(
                            modifier = Modifier.fillMaxWidth().padding(horizontal = 8.dp, vertical = 9.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text("${idx + 1}", color = c.title, fontSize = 13.sp, fontWeight = FontWeight.Black, modifier = Modifier.width(26.dp), textAlign = TextAlign.Center)
                            Column(modifier = Modifier.weight(1f).padding(end = 6.dp)) {
                                Text(xa.xaPhuong, color = c.title, fontSize = 13.sp, fontWeight = FontWeight.ExtraBold)
                                val topText = xa.topNganhHang.take(2).joinToString(" • ") { "${it.first} (${it.second})" }
                                if (topText.isNotEmpty()) {
                                    Text(topText, color = c.muted, fontSize = 10.5.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                }
                            }
                            Column(modifier = Modifier.width(74.dp), horizontalAlignment = Alignment.End) {
                                Text("${xa.soDon} đơn", color = if (isTop) c.success else if (isBot) c.danger else c.primaryDark, fontSize = 12.5.sp, fontWeight = FontWeight.Black)
                                Text("${xa.tongSoLuong} SP", color = c.muted, fontSize = 10.5.sp)
                            }
                            if (data.coCotDonGia) {
                                Text(
                                    text = xa.tongDoanhThu?.let { OrdersByAreaParser.formatCurrencyVnd(it) } ?: "--",
                                    color = c.title,
                                    fontSize = 12.sp,
                                    fontWeight = FontWeight.Bold,
                                    textAlign = TextAlign.End,
                                    modifier = Modifier.width(78.dp),
                                )
                            }
                        }
                    }
                }
            } else {
                itemsIndexed(products.take(250), key = { i, p -> "$i-${p.tenSanPham}" }) { idx, sp ->
                    Surface(
                        shape = RoundedCornerShape(9.dp),
                        color = c.surface,
                        border = BorderStroke(0.8.dp, c.border),
                        modifier = Modifier.fillMaxWidth(),
                    ) {
                        Row(
                            modifier = Modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 9.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Column(modifier = Modifier.weight(1f).padding(end = 8.dp)) {
                                Text("${idx + 1}. ${sp.tenSanPham}", color = c.title, fontSize = 12.5.sp, fontWeight = FontWeight.ExtraBold)
                                val meta = listOfNotNull(
                                    sp.nganhHang.takeIf { it.isNotBlank() },
                                    sp.xaNhieuNhat.takeIf { it.isNotBlank() }?.let { "Mạnh nhất: $it" },
                                ).joinToString(" • ")
                                if (meta.isNotEmpty()) Text(meta, color = c.muted, fontSize = 10.5.sp)
                            }
                            Column(horizontalAlignment = Alignment.End) {
                                StatusPill("${sp.tongSoLuong} SP • ${sp.soDon} đơn", c.headerSubtle, c.primaryDark)
                                sp.tongDoanhThu?.let {
                                    Spacer(Modifier.height(2.dp))
                                    Text(OrdersByAreaParser.formatCurrencyVnd(it), color = c.success, fontSize = 11.5.sp, fontWeight = FontWeight.Bold)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    inspectedCommune?.let { xa ->
        CommuneDetailDialog(xa = xa, onDismiss = { inspectedCommune = null })
    }
}

@Composable
private fun AreaKpiBox(label: String, value: String, color: Color, modifier: Modifier = Modifier) {
    val c = LocalDmxColors.current
    Surface(
        shape = RoundedCornerShape(10.dp),
        color = c.surface,
        border = BorderStroke(1.dp, c.border),
        modifier = modifier,
    ) {
        Column(modifier = Modifier.padding(horizontal = 9.dp, vertical = 8.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Text(label, color = c.muted, fontSize = 9.5.sp, fontWeight = FontWeight.Bold)
            Spacer(Modifier.height(2.dp))
            Text(value, color = color, fontSize = 16.sp, fontWeight = FontWeight.Black, maxLines = 1)
        }
    }
}

@Composable
private fun CommuneDetailDialog(xa: ThongKeXaPhuong, onDismiss: () -> Unit) {
    val c = LocalDmxColors.current
    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false),
    ) {
        Surface(
            shape = RoundedCornerShape(16.dp),
            color = c.surface,
            border = BorderStroke(1.dp, c.border),
            modifier = Modifier.fillMaxWidth(0.94f).heightIn(max = 640.dp),
        ) {
            Column(modifier = Modifier.fillMaxWidth()) {
                Row(
                    modifier = Modifier.fillMaxWidth().background(c.primary).padding(horizontal = 14.dp, vertical = 11.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text("📍 ${xa.xaPhuong}", color = Color.White, fontSize = 15.sp, fontWeight = FontWeight.Black)
                        Text(
                            text = "${xa.soDon} đơn • ${xa.tongSoLuong} SP" + (xa.tongDoanhThu?.let { " • ${OrdersByAreaParser.formatCurrencyVnd(it)}" } ?: ""),
                            color = Color.White.copy(alpha = 0.88f),
                            fontSize = 11.5.sp,
                        )
                    }
                    IconButton(onClick = onDismiss) {
                        Icon(Icons.Rounded.Close, contentDescription = "Đóng", tint = Color.White)
                    }
                }
                Box(modifier = Modifier.fillMaxWidth().height(3.dp).background(c.accentYellow))
                LazyColumn(
                    modifier = Modifier.fillMaxWidth().weight(1f, fill = false),
                    contentPadding = PaddingValues(10.dp),
                    verticalArrangement = Arrangement.spacedBy(5.dp),
                ) {
                    itemsIndexed(xa.cacSanPham, key = { i, sp -> "$i-${sp.tenSanPham}" }) { _, sp ->
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(9.dp))
                                .background(c.surfaceSubtle)
                                .padding(horizontal = 10.dp, vertical = 8.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Column(modifier = Modifier.weight(1f).padding(end = 6.dp)) {
                                Text(sp.tenSanPham, color = c.title, fontSize = 12.sp, fontWeight = FontWeight.Bold)
                                if (sp.nganhHang.isNotBlank()) Text(sp.nganhHang, color = c.muted, fontSize = 10.5.sp)
                            }
                            Column(horizontalAlignment = Alignment.End) {
                                Text("${sp.tongSoLuong} SP (${sp.soDon} đơn)", color = c.primaryDark, fontSize = 11.5.sp, fontWeight = FontWeight.ExtraBold)
                                sp.tongDoanhThu?.let {
                                    Text(OrdersByAreaParser.formatCurrencyVnd(it), color = c.success, fontSize = 11.sp, fontWeight = FontWeight.Bold)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
