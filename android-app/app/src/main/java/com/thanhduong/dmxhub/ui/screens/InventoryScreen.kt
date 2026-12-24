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
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.CloudDownload
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.UploadFile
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
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.thanhduong.dmxhub.data.model.DongTonKhoChuan
import com.thanhduong.dmxhub.domain.DmxCalculator
import com.thanhduong.dmxhub.domain.InventoryParser
import com.thanhduong.dmxhub.ui.components.IosSegmentedControl
import com.thanhduong.dmxhub.ui.components.StatusPill
import com.thanhduong.dmxhub.ui.state.DmxUiState
import com.thanhduong.dmxhub.ui.theme.LocalDmxColors

/**
 * Exact replica of iOS ManHinhTonKho.swift:
 * - Dual source: File Excel (.xlsx) | Google Sheet (auto-saved offline)
 * - Store filter code + Searchable DMX-branded Group Picker (Cột G) + Status Picker (Cột H)
 * - Exact 6 columns (Siêu thị, Mã SP, Tên SP, Nhóm hàng, Trạng thái, SL) with smooth horizontal scroll
 */
@Composable
fun InventoryScreen(
    state: DmxUiState,
    onSetSource: (String) -> Unit,
    onSaveStoreFilter: (String) -> Unit,
    onImportExcelBytes: (fileName: String, bytes: ByteArray) -> Unit,
    onImportGoogleSheet: (url: String) -> Unit,
    onExportPng: (rows: List<DongTonKhoChuan>, groupLabel: String, statusLabel: String, storeQuery: String) -> Unit,
) {
    val c = LocalDmxColors.current
    val context = LocalContext.current

    val source = state.inventorySource // "excel" | "sheet"
    val cache = if (source == "sheet") state.inventorySheetCache else state.inventoryExcelCache
    val allRows = cache?.cacDong.orEmpty()

    var storeInput by remember(state.inventoryStoreFilter) { mutableStateOf(state.inventoryStoreFilter) }
    var sheetUrlInput by remember(state.inventorySheetUrl) { mutableStateOf(state.inventorySheetUrl) }
    var selectedGroup by remember(source, cache?.tenNguon) { mutableStateOf("__ALL__") }
    var selectedStatus by remember(source, cache?.tenNguon) { mutableStateOf("__ALL__") }
    var productSearch by remember { mutableStateOf("") }

    var showGroupDialog by remember { mutableStateOf(false) }
    var showStatusMenu by remember { mutableStateOf(false) }

    val filePicker = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.OpenDocument()
    ) { uri: Uri? ->
        if (uri != null) {
            runCatching {
                var displayName = "TonKho.xlsx"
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

    val storeFiltered = remember(allRows, state.inventoryStoreFilter) {
        if (state.inventoryStoreFilter.isBlank()) allRows
        else allRows.filter { InventoryParser.matchStore(it.tenSieuThi, state.inventoryStoreFilter) }
    }

    val groupOptions = remember(storeFiltered) {
        storeFiltered.map { it.nhomHang.trim() }.filter { it.isNotEmpty() }.distinct().sorted()
    }
    val statusOptions = remember(storeFiltered) {
        storeFiltered.map { it.trangThai.trim() }.filter { it.isNotEmpty() }.distinct().sorted()
            .ifEmpty { listOf("Mới", "Trưng bày") }
    }

    val finalRows = remember(storeFiltered, selectedGroup, selectedStatus, productSearch) {
        val qNorm = InventoryParser.normalizeSearch(productSearch)
        storeFiltered.filter { row ->
            val okGroup = selectedGroup == "__ALL__" || row.nhomHang.equals(selectedGroup, ignoreCase = true)
            val okStatus = selectedStatus == "__ALL__" || row.trangThai.equals(selectedStatus, ignoreCase = true)
            val okQ = qNorm.isEmpty() ||
                InventoryParser.normalizeSearch(row.tenSP).contains(qNorm) ||
                InventoryParser.normalizeSearch(row.maSP).contains(qNorm) ||
                InventoryParser.normalizeSearch(row.nhomHang).contains(qNorm)
            okGroup && okStatus && okQ
        }
    }
    val totalQty = remember(finalRows) { finalRows.sumOf { InventoryParser.parseQty(it.soLuong) } }

    val hScroll = rememberScrollState()
    val wStore = 152.dp
    val wCode = 112.dp
    val wName = 220.dp
    val wGroup = 136.dp
    val wStatus = 104.dp
    val wQty = 68.dp

    LazyColumn(
        modifier = Modifier.fillMaxSize().background(c.bg),
        contentPadding = PaddingValues(10.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        // 1. Filter & Import Card
        item {
            Surface(
                shape = RoundedCornerShape(12.dp),
                color = c.surface,
                border = BorderStroke(1.dp, c.border),
                modifier = Modifier.fillMaxWidth(),
            ) {
                Column(modifier = Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    IosSegmentedControl(
                        labels = listOf("📊 File Excel (.xlsx)", "🔗 Google Sheet"),
                        selectedIndex = if (source == "sheet") 1 else 0,
                        onSelect = { onSetSource(if (it == 1) "sheet" else "excel") },
                    )

                    if (source == "excel") {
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
                                enabled = !state.isLoadingInventory,
                                shape = RoundedCornerShape(9.dp),
                                colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                                contentPadding = PaddingValues(horizontal = 12.dp, vertical = 8.dp),
                            ) {
                                Icon(Icons.Rounded.UploadFile, contentDescription = null, tint = c.accentYellow, modifier = Modifier.size(16.dp))
                                Spacer(Modifier.width(5.dp))
                                Text("Chọn Excel (.xlsx)", color = c.accentYellow, fontSize = 12.sp, fontWeight = FontWeight.ExtraBold)
                            }
                            Text(
                                text = cache?.tenNguon?.takeIf { it.isNotBlank() }?.let { "📄 $it" } ?: "Chưa chọn file (.xlsx)",
                                color = if (cache != null) c.primaryDark else c.muted,
                                fontSize = 11.5.sp,
                                fontWeight = FontWeight.SemiBold,
                                maxLines = 2,
                                overflow = TextOverflow.Ellipsis,
                                modifier = Modifier.weight(1f),
                            )
                        }
                    } else {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(6.dp),
                        ) {
                            OutlinedTextField(
                                value = sheetUrlInput,
                                onValueChange = { sheetUrlInput = it },
                                placeholder = { Text("Dán link Google Sheet tồn kho...", fontSize = 12.sp) },
                                singleLine = true,
                                modifier = Modifier.weight(1f),
                            )
                            Button(
                                onClick = { if (sheetUrlInput.isNotBlank()) onImportGoogleSheet(sheetUrlInput.trim()) },
                                enabled = !state.isLoadingInventory && sheetUrlInput.isNotBlank(),
                                shape = RoundedCornerShape(9.dp),
                                colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                                contentPadding = PaddingValues(horizontal = 11.dp, vertical = 10.dp),
                            ) {
                                if (state.isLoadingInventory) {
                                    CircularProgressIndicator(modifier = Modifier.size(16.dp), strokeWidth = 2.dp, color = Color.White)
                                } else {
                                    Icon(Icons.Rounded.CloudDownload, contentDescription = null, modifier = Modifier.size(16.dp))
                                    Spacer(Modifier.width(4.dp))
                                    Text("Quét", fontWeight = FontWeight.Bold, fontSize = 12.sp)
                                }
                            }
                        }
                    }

                    // Store code filter row
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(6.dp),
                    ) {
                        OutlinedTextField(
                            value = storeInput,
                            onValueChange = { storeInput = it },
                            label = { Text("Mã / Tên siêu thị (để trống = tất cả)", fontSize = 11.sp) },
                            singleLine = true,
                            modifier = Modifier.weight(1f),
                        )
                        Button(
                            onClick = { onSaveStoreFilter(storeInput.trim()) },
                            shape = RoundedCornerShape(9.dp),
                            colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                            modifier = Modifier.height(50.dp),
                        ) {
                            Text("🔍 Lọc", fontWeight = FontWeight.ExtraBold, fontSize = 12.sp)
                        }
                    }

                    // Group Picker (DMX Blue/Yellow) & Status Picker
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(6.dp),
                    ) {
                        Surface(
                            shape = RoundedCornerShape(9.dp),
                            color = c.primary,
                            border = BorderStroke(1.5.dp, c.accentYellowDark),
                            modifier = Modifier
                                .weight(1.25f)
                                .height(40.dp)
                                .clip(RoundedCornerShape(9.dp))
                                .clickable(enabled = allRows.isNotEmpty()) { showGroupDialog = true },
                        ) {
                            Row(
                                modifier = Modifier.padding(horizontal = 9.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Text(
                                    text = if (selectedGroup == "__ALL__") "📂 Nhóm: Tất cả (${groupOptions.size})" else "📂 $selectedGroup",
                                    color = c.accentYellow,
                                    fontSize = 11.5.sp,
                                    fontWeight = FontWeight.ExtraBold,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                    modifier = Modifier.weight(1f),
                                )
                                Icon(Icons.Rounded.KeyboardArrowDown, contentDescription = null, tint = c.accentYellow, modifier = Modifier.size(17.dp))
                            }
                        }

                        Box(modifier = Modifier.weight(0.95f)) {
                            Surface(
                                shape = RoundedCornerShape(9.dp),
                                color = c.headerSubtle,
                                border = BorderStroke(1.2.dp, c.primary),
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .height(40.dp)
                                    .clip(RoundedCornerShape(9.dp))
                                    .clickable(enabled = allRows.isNotEmpty()) { showStatusMenu = true },
                            ) {
                                Row(
                                    modifier = Modifier.padding(horizontal = 9.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Text(
                                        text = if (selectedStatus == "__ALL__") "🏷️ TT: Tất cả" else "🏷️ $selectedStatus",
                                        color = c.primaryDark,
                                        fontSize = 11.5.sp,
                                        fontWeight = FontWeight.ExtraBold,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                        modifier = Modifier.weight(1f),
                                    )
                                    Icon(Icons.Rounded.KeyboardArrowDown, contentDescription = null, tint = c.primary, modifier = Modifier.size(17.dp))
                                }
                            }
                            DropdownMenu(expanded = showStatusMenu, onDismissRequest = { showStatusMenu = false }) {
                                DropdownMenuItem(
                                    text = { Text("Tất cả trạng thái", fontWeight = if (selectedStatus == "__ALL__") FontWeight.Bold else FontWeight.Normal) },
                                    onClick = { showStatusMenu = false; selectedStatus = "__ALL__" },
                                )
                                statusOptions.forEach { st ->
                                    DropdownMenuItem(
                                        text = { Text(st, fontWeight = if (selectedStatus == st) FontWeight.Bold else FontWeight.Normal) },
                                        onClick = { showStatusMenu = false; selectedStatus = st },
                                    )
                                }
                            }
                        }
                    }

                    if (allRows.isNotEmpty()) {
                        OutlinedTextField(
                            value = productSearch,
                            onValueChange = { productSearch = it },
                            placeholder = { Text("Tìm nhanh mã SP / tên sản phẩm...", fontSize = 12.sp) },
                            leadingIcon = { Icon(Icons.Rounded.Search, contentDescription = null, modifier = Modifier.size(18.dp)) },
                            singleLine = true,
                            shape = RoundedCornerShape(9.dp),
                            modifier = Modifier.fillMaxWidth(),
                        )
                    }

                    // Summary bar + Export PNG
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.SpaceBetween,
                    ) {
                        Text(
                            text = if (state.isLoadingInventory) "⏳ Đang đọc dữ liệu tồn kho..."
                            else if (allRows.isEmpty()) "Chưa nạp dữ liệu tồn kho (tự động lưu offline sau khi nạp)."
                            else "✅ ${DmxCalculator.fmtNum(finalRows.size.toDouble(), 0)} dòng • Tổng SL tồn: ${DmxCalculator.fmtNum(totalQty.toDouble(), 0)}",
                            color = if (allRows.isEmpty()) c.muted else c.success,
                            fontSize = 11.5.sp,
                            fontWeight = FontWeight.Bold,
                            modifier = Modifier.weight(1f),
                        )
                        if (finalRows.isNotEmpty()) {
                            Spacer(Modifier.width(6.dp))
                            OutlinedButton(
                                onClick = {
                                    onExportPng(
                                        finalRows.take(60),
                                        if (selectedGroup == "__ALL__") "Tất cả nhóm" else selectedGroup,
                                        if (selectedStatus == "__ALL__") "Tất cả TT" else selectedStatus,
                                        state.inventoryStoreFilter,
                                    )
                                },
                                shape = RoundedCornerShape(8.dp),
                                contentPadding = PaddingValues(horizontal = 9.dp, vertical = 4.dp),
                                modifier = Modifier.height(30.dp),
                            ) {
                                Icon(Icons.Rounded.Download, contentDescription = null, tint = c.primary, modifier = Modifier.size(14.dp))
                                Spacer(Modifier.width(3.dp))
                                Text("PNG", color = c.primaryDark, fontSize = 11.sp, fontWeight = FontWeight.ExtraBold)
                            }
                        }
                    }
                }
            }
        }

        // 2. Empty or 6-column Horizontal-Scrollable Table (matching iOS columns A, C, D, G, H, I)
        if (allRows.isEmpty()) {
            item {
                Surface(
                    shape = RoundedCornerShape(12.dp),
                    color = c.surface,
                    border = BorderStroke(1.dp, c.border),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Text(
                        text = "📦 Hãy chọn File Excel (.xlsx) hoặc dán link Google Sheet rồi bấm “Quét” để lọc tồn kho theo Siêu thị, Nhóm hàng (Cột G) và Trạng thái (Cột H).",
                        color = c.muted,
                        fontSize = 13.sp,
                        textAlign = TextAlign.Center,
                        modifier = Modifier.fillMaxWidth().padding(24.dp),
                    )
                }
            }
        } else if (finalRows.isEmpty()) {
            item {
                Surface(
                    shape = RoundedCornerShape(12.dp),
                    color = c.surface,
                    border = BorderStroke(1.dp, c.border),
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Text(
                        text = "Không có sản phẩm nào khớp bộ lọc hiện tại. Hãy thử đổi mã siêu thị hoặc nhóm hàng.",
                        color = c.muted,
                        fontSize = 13.sp,
                        textAlign = TextAlign.Center,
                        modifier = Modifier.fillMaxWidth().padding(22.dp),
                    )
                }
            }
        } else {
            // Sticky Yellow Header (scrolls horizontally together with rows via shared hScroll)
            item {
                Surface(
                    shape = RoundedCornerShape(topStart = 10.dp, topEnd = 10.dp),
                    color = c.accentYellow,
                    modifier = Modifier.fillMaxWidth().horizontalScroll(hScroll),
                ) {
                    Row(modifier = Modifier.padding(horizontal = 8.dp, vertical = 9.dp), verticalAlignment = Alignment.CenterVertically) {
                        Text("SIÊU THỊ", color = c.onYellow, fontSize = 11.sp, fontWeight = FontWeight.Black, modifier = Modifier.width(wStore))
                        Text("MÃ SP", color = c.onYellow, fontSize = 11.sp, fontWeight = FontWeight.Black, modifier = Modifier.width(wCode))
                        Text("TÊN SẢN PHẨM", color = c.onYellow, fontSize = 11.sp, fontWeight = FontWeight.Black, modifier = Modifier.width(wName))
                        Text("NHÓM HÀNG", color = c.onYellow, fontSize = 11.sp, fontWeight = FontWeight.Black, modifier = Modifier.width(wGroup))
                        Text("TRẠNG THÁI", color = c.onYellow, fontSize = 11.sp, fontWeight = FontWeight.Black, modifier = Modifier.width(wStatus))
                        Text("SL", color = c.onYellow, fontSize = 11.sp, fontWeight = FontWeight.Black, modifier = Modifier.width(wQty), textAlign = TextAlign.End)
                    }
                }
            }

            itemsIndexed(finalRows.take(300), key = { i, r -> "$i-${r.maSP}-${r.tenSieuThi}-${r.trangThai}" }) { idx, row ->
                val bg = if (idx % 2 == 0) c.surface else c.surfaceSubtle
                val qtyInt = InventoryParser.parseQty(row.soLuong)
                val isDisplay = InventoryParser.normalizeSearch(row.trangThai).contains("trung bay")
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .background(bg)
                        .horizontalScroll(hScroll)
                        .padding(horizontal = 8.dp, vertical = 8.dp),
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(row.tenSieuThi, color = c.text, fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold, maxLines = 2, overflow = TextOverflow.Ellipsis, modifier = Modifier.width(wStore).padding(end = 6.dp))
                        Text(row.maSP, color = c.primaryDark, fontSize = 11.5.sp, fontWeight = FontWeight.Bold, maxLines = 1, modifier = Modifier.width(wCode).padding(end = 6.dp))
                        Text(row.tenSP, color = c.title, fontSize = 12.sp, fontWeight = FontWeight.Bold, maxLines = 2, overflow = TextOverflow.Ellipsis, modifier = Modifier.width(wName).padding(end = 6.dp))
                        Text(row.nhomHang, color = c.subtext, fontSize = 11.sp, maxLines = 2, overflow = TextOverflow.Ellipsis, modifier = Modifier.width(wGroup).padding(end = 6.dp))
                        Box(modifier = Modifier.width(wStatus)) {
                            StatusPill(
                                text = row.trangThai.ifBlank { "--" },
                                bg = if (isDisplay) c.warningPill else c.successBg,
                                fg = if (isDisplay) c.warning else c.success,
                            )
                        }
                        Text(
                            text = DmxCalculator.fmtNum(qtyInt.toDouble(), 0),
                            color = if (qtyInt > 0) c.primary else c.danger,
                            fontSize = 13.sp,
                            fontWeight = FontWeight.Black,
                            textAlign = TextAlign.End,
                            modifier = Modifier.width(wQty),
                        )
                    }
                }
                HorizontalDivider(color = c.border.copy(alpha = 0.6f))
            }

            if (finalRows.size > 300) {
                item {
                    Text(
                        text = "Hiển thị 300/${finalRows.size} dòng đầu tiên. Hãy lọc thêm theo Nhóm hàng hoặc từ khóa để xem chi tiết.",
                        color = c.muted,
                        fontSize = 11.5.sp,
                        textAlign = TextAlign.Center,
                        modifier = Modifier.fillMaxWidth().padding(10.dp),
                    )
                }
            }
        }
    }

    if (showGroupDialog) {
        SearchableGroupPickerDialog(
            groups = groupOptions,
            selectedGroup = selectedGroup,
            storeLabel = state.inventoryStoreFilter.ifBlank { "Tất cả siêu thị" },
            onSelect = {
                selectedGroup = it
                showGroupDialog = false
            },
            onDismiss = { showGroupDialog = false },
        )
    }
}

/** Exact replica of iOS HopThoaiChonNhomHangDMX (Royal Blue + Bright Yellow + Vietnamese Search) */
@Composable
private fun SearchableGroupPickerDialog(
    groups: List<String>,
    selectedGroup: String,
    storeLabel: String,
    onSelect: (String) -> Unit,
    onDismiss: () -> Unit,
) {
    val c = LocalDmxColors.current
    var query by remember { mutableStateOf("") }
    val filtered = remember(groups, query) {
        val q = InventoryParser.normalizeSearch(query)
        val allItems = listOf("__ALL__" to "Tất cả nhóm hàng (${groups.size} nhóm)") + groups.map { it to it }
        if (q.isEmpty()) allItems else allItems.filter { InventoryParser.normalizeSearch(it.second).contains(q) }
    }

    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false),
    ) {
        Surface(
            shape = RoundedCornerShape(18.dp),
            color = c.primary,
            border = BorderStroke(2.dp, c.accentYellow),
            modifier = Modifier.fillMaxWidth(0.94f).heightIn(max = 650.dp),
        ) {
            Column(modifier = Modifier.fillMaxWidth().padding(12.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text("📂 CHỌN NHÓM HÀNG (CỘT G)", color = c.accentYellow, fontSize = 15.sp, fontWeight = FontWeight.Black)
                        Text("Đang lọc: $storeLabel • ${groups.size} nhóm", color = Color.White.copy(alpha = 0.9f), fontSize = 11.5.sp)
                    }
                    IconButton(onClick = onDismiss) {
                        Icon(Icons.Rounded.Close, contentDescription = "Đóng", tint = c.accentYellow)
                    }
                }

                Surface(shape = RoundedCornerShape(10.dp), color = Color.White, border = BorderStroke(1.5.dp, c.accentYellowDark)) {
                    OutlinedTextField(
                        value = query,
                        onValueChange = { query = it },
                        placeholder = { Text("Tìm mã hoặc tên nhóm (VD: Tivi, Tủ lạnh...)", fontSize = 13.sp) },
                        leadingIcon = { Icon(Icons.Rounded.Search, contentDescription = null, tint = c.primaryDark) },
                        singleLine = true,
                        modifier = Modifier.fillMaxWidth(),
                    )
                }

                Surface(shape = RoundedCornerShape(12.dp), color = Color.White, modifier = Modifier.fillMaxWidth().weight(1f, fill = false)) {
                    LazyColumn(
                        contentPadding = PaddingValues(6.dp),
                        verticalArrangement = Arrangement.spacedBy(4.dp),
                    ) {
                        itemsIndexed(filtered, key = { _, it -> it.first }) { _, (value, label) ->
                            val isSel = value == selectedGroup
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(8.dp))
                                    .background(if (isSel) Color(0xFFDBEAFE) else Color(0xFFF8FAFC))
                                    .clickable { onSelect(value) }
                                    .padding(horizontal = 11.dp, vertical = 11.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Text(
                                    text = label,
                                    color = if (isSel) Color(0xFF1E3A8A) else Color(0xFF0F172A),
                                    fontSize = 13.sp,
                                    fontWeight = if (isSel) FontWeight.ExtraBold else FontWeight.SemiBold,
                                    modifier = Modifier.weight(1f),
                                )
                                if (isSel) {
                                    Icon(Icons.Rounded.Check, contentDescription = null, tint = Color(0xFF1659E8), modifier = Modifier.size(18.dp))
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
