package com.thanhduong.dmxhub.ui.screens

import android.net.Uri
import android.provider.OpenableColumns
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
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
import androidx.compose.material.icons.rounded.CloudDownload
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.FolderOpen
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.KeyboardArrowUp
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.UploadFile
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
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
import com.thanhduong.dmxhub.data.model.DongSieuThiTinh
import com.thanhduong.dmxhub.data.model.DongVTBKenh
import com.thanhduong.dmxhub.data.model.DongVTBTinh
import com.thanhduong.dmxhub.domain.DmxCalculator
import com.thanhduong.dmxhub.domain.ProvinceVtbParser
import com.thanhduong.dmxhub.ui.components.IosSegmentedControl
import com.thanhduong.dmxhub.ui.components.StatusPill
import com.thanhduong.dmxhub.ui.state.DmxUiState
import com.thanhduong.dmxhub.ui.theme.LocalDmxColors

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun ProvinceVtbScreen(
    state: DmxUiState,
    onSetMode: (String) -> Unit,
    onSelectProvince: (String) -> Unit,
    onImportExcelBytes: (mode: String, fileName: String, bytes: ByteArray) -> Unit,
    onImportGoogleSheet: (mode: String, url: String) -> Unit,
    onExportPng: () -> Unit,
) {
    val c = LocalDmxColors.current
    val context = LocalContext.current

    if (state.session?.canViewProvinceVtb != true) {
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
                        text = "Tài khoản chưa được cấp quyền Thi đua Tỉnh (VTB)",
                        color = c.danger,
                        fontSize = 14.5.sp,
                        fontWeight = FontWeight.ExtraBold,
                        textAlign = TextAlign.Center,
                    )
                    Text(
                        text = "Vui lòng liên hệ Admin bật quyền xem Thi đua Tỉnh trong mục Quản trị.",
                        color = c.text,
                        fontSize = 12.5.sp,
                        textAlign = TextAlign.Center,
                    )
                }
            }
        }
        return
    }

    val mode = state.vtbMode // "luy_ke" | "realtime"
    val activeData = state.activeVtbData
    var activeSubTab by remember { mutableIntStateOf(0) } // 0 = VTB, 1 = XH 7 Tỉnh, 2 = Thi đua
    var showSourcePanel by remember(activeData == null) { mutableStateOf(activeData == null) }
    var showProvinceMenu by remember { mutableStateOf(false) }
    var searchQuery by remember { mutableStateOf("") }
    var sheetUrlInput by remember(mode, state.vtbSheetUrlLk, state.vtbSheetUrlRt) {
        mutableStateOf(if (mode == "realtime") state.vtbSheetUrlRt else state.vtbSheetUrlLk)
    }

    val filePicker = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.OpenDocument()
    ) { uri: Uri? ->
        if (uri != null) {
            runCatching {
                var displayName = "ThiDuaTinh.xlsx"
                context.contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                    val nameIdx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (nameIdx >= 0 && cursor.moveToFirst()) {
                        displayName = cursor.getString(nameIdx) ?: displayName
                    }
                }
                val bytes = context.contentResolver.openInputStream(uri)?.use { it.readBytes() }
                if (bytes != null && bytes.isNotEmpty()) {
                    onImportExcelBytes(mode, displayName, bytes)
                    showSourcePanel = false
                }
            }
        }
    }

    val provinceOptions = remember(activeData) {
        val detected = activeData?.vtbTinh?.map { it.tinh }?.filter { it.isNotBlank() }.orEmpty()
        val defaults = listOf("Quảng Ngãi", "Đà Nẵng", "Quảng Nam", "Bình Định", "Phú Yên", "Khánh Hòa", "Quảng Trị")
        listOf("Toàn Vùng") + (detected.ifEmpty { defaults }).distinct()
    }

    val selectedProvince = state.vtbSelectedProvince.ifBlank { "Quảng Ngãi" }
    val isAllProvinces = selectedProvince == "Toàn Vùng"

    LazyColumn(
        modifier = Modifier.fillMaxSize().background(c.bg),
        contentPadding = PaddingValues(10.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        // 1. Top Control Card (Province dropdown + Nguồn dữ liệu button + Export + Lũy kế/Realtime)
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
                        horizontalArrangement = Arrangement.spacedBy(6.dp),
                    ) {
                        // Province selector
                        Box(modifier = Modifier.weight(1f)) {
                            Surface(
                                shape = RoundedCornerShape(9.dp),
                                color = c.headerSubtle,
                                border = BorderStroke(1.dp, c.borderBlueLight),
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .height(36.dp)
                                    .clip(RoundedCornerShape(9.dp))
                                    .clickable { showProvinceMenu = true },
                            ) {
                                Row(
                                    modifier = Modifier.padding(horizontal = 10.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Text(
                                        text = selectedProvince,
                                        color = c.primaryDark,
                                        fontSize = 12.5.sp,
                                        fontWeight = FontWeight.ExtraBold,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                        modifier = Modifier.weight(1f),
                                    )
                                    Icon(Icons.Rounded.KeyboardArrowDown, contentDescription = null, tint = c.primary, modifier = Modifier.size(18.dp))
                                }
                            }
                            DropdownMenu(expanded = showProvinceMenu, onDismissRequest = { showProvinceMenu = false }) {
                                provinceOptions.forEach { p ->
                                    DropdownMenuItem(
                                        text = {
                                            Text(
                                                text = p,
                                                fontWeight = if (p == selectedProvince) FontWeight.Bold else FontWeight.Normal,
                                                color = if (p == selectedProvince) c.primary else c.title,
                                            )
                                        },
                                        onClick = {
                                            showProvinceMenu = false
                                            onSelectProvince(p)
                                        },
                                    )
                                }
                            }
                        }

                        // Collapsible Nguồn dữ liệu button
                        Surface(
                            shape = RoundedCornerShape(9.dp),
                            color = if (showSourcePanel) c.primary else c.surfaceSubtle,
                            border = BorderStroke(1.dp, if (showSourcePanel) c.primary else c.borderStrong),
                            modifier = Modifier
                                .height(36.dp)
                                .clip(RoundedCornerShape(9.dp))
                                .clickable { showSourcePanel = !showSourcePanel },
                        ) {
                            Row(
                                modifier = Modifier.padding(horizontal = 9.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Icon(
                                    imageVector = Icons.Rounded.FolderOpen,
                                    contentDescription = null,
                                    tint = if (showSourcePanel) Color.White else c.primary,
                                    modifier = Modifier.size(15.dp),
                                )
                                Spacer(Modifier.width(4.dp))
                                Text(
                                    text = "Nguồn",
                                    color = if (showSourcePanel) Color.White else c.title,
                                    fontSize = 12.sp,
                                    fontWeight = FontWeight.Bold,
                                )
                                Icon(
                                    imageVector = if (showSourcePanel) Icons.Rounded.KeyboardArrowUp else Icons.Rounded.KeyboardArrowDown,
                                    contentDescription = null,
                                    tint = if (showSourcePanel) Color.White else c.muted,
                                    modifier = Modifier.size(16.dp),
                                )
                            }
                        }

                        if (activeData != null) {
                            Surface(
                                shape = RoundedCornerShape(9.dp),
                                color = c.accentYellow,
                                border = BorderStroke(1.dp, c.accentYellowDark),
                                modifier = Modifier
                                    .size(36.dp)
                                    .clip(RoundedCornerShape(9.dp))
                                    .clickable(onClick = onExportPng),
                            ) {
                                Box(contentAlignment = Alignment.Center) {
                                    Icon(Icons.Rounded.Download, contentDescription = "Xuất ảnh VTB", tint = c.onYellow, modifier = Modifier.size(17.dp))
                                }
                            }
                        }
                    }

                    // Mode toggle: Lũy kế | Realtime
                    IosSegmentedControl(
                        labels = listOf("📊 Lũy kế", "⚡ Realtime"),
                        selectedIndex = if (mode == "realtime") 1 else 0,
                        onSelect = { idx -> onSetMode(if (idx == 1) "realtime" else "luy_ke") },
                    )

                    // Collapsible Source Import Panel
                    AnimatedVisibility(visible = showSourcePanel) {
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(10.dp))
                                .background(c.surfaceSubtle)
                                .padding(10.dp),
                            verticalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            Text(
                                text = if (mode == "realtime") "⚡ Nguồn dữ liệu VTB Realtime (tự động lưu offline)"
                                else "📊 Nguồn dữ liệu VTB Lũy kế (tự động lưu offline)",
                                color = c.title,
                                fontSize = 12.sp,
                                fontWeight = FontWeight.ExtraBold,
                            )

                            OutlinedButton(
                                onClick = {
                                    filePicker.launch(
                                        arrayOf(
                                            "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                                            "application/octet-stream",
                                            "*/*",
                                        )
                                    )
                                },
                                shape = RoundedCornerShape(9.dp),
                                modifier = Modifier.fillMaxWidth().height(40.dp),
                                enabled = !state.isLoadingVtb,
                            ) {
                                Icon(Icons.Rounded.UploadFile, contentDescription = null, tint = c.primary, modifier = Modifier.size(17.dp))
                                Spacer(Modifier.width(6.dp))
                                Text(
                                    text = if (mode == "realtime") "Chọn file Excel Realtime (.xlsx)" else "Chọn file Excel Lũy kế (.xlsx)",
                                    color = c.primaryDark,
                                    fontSize = 12.5.sp,
                                    fontWeight = FontWeight.Bold,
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
                                    placeholder = { Text("Dán link Google Sheet...", fontSize = 12.sp) },
                                    singleLine = true,
                                    modifier = Modifier.weight(1f),
                                )
                                Button(
                                    onClick = {
                                        if (sheetUrlInput.isNotBlank()) {
                                            onImportGoogleSheet(mode, sheetUrlInput.trim())
                                        }
                                    },
                                    enabled = !state.isLoadingVtb && sheetUrlInput.isNotBlank(),
                                    shape = RoundedCornerShape(9.dp),
                                    colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                                    contentPadding = PaddingValues(horizontal = 12.dp, vertical = 10.dp),
                                ) {
                                    if (state.isLoadingVtb) {
                                        CircularProgressIndicator(modifier = Modifier.size(16.dp), strokeWidth = 2.dp, color = Color.White)
                                    } else {
                                        Icon(Icons.Rounded.CloudDownload, contentDescription = null, modifier = Modifier.size(16.dp))
                                        Spacer(Modifier.width(4.dp))
                                        Text("Tải", fontWeight = FontWeight.Bold, fontSize = 12.sp)
                                    }
                                }
                            }

                            activeData?.let { d ->
                                Text(
                                    text = "✅ Đã lưu: ${d.tenFile}" + if (d.thoiGianBaoCao.isNotBlank()) " • ${d.thoiGianBaoCao}" else "",
                                    color = c.success,
                                    fontSize = 11.sp,
                                    fontWeight = FontWeight.Bold,
                                )
                            }
                        }
                    }
                }
            }
        }

        // 2. Sub-tab Switcher (1. VTB | 2. XH 7 Tỉnh | 3. Thi đua)
        item {
            IosSegmentedControl(
                labels = listOf("1. VTB", "2. XH 7 Tỉnh", "3. Thi đua"),
                selectedIndex = activeSubTab,
                onSelect = { activeSubTab = it },
            )
        }

        if (activeData == null) {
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
                        verticalArrangement = Arrangement.spacedBy(6.dp),
                    ) {
                        Text(
                            text = "Chưa nạp file Excel Thi đua Tỉnh (${if (mode == "realtime") "Realtime" else "Lũy kế"})",
                            color = c.title,
                            fontSize = 14.sp,
                            fontWeight = FontWeight.ExtraBold,
                            textAlign = TextAlign.Center,
                        )
                        Text(
                            text = "Chọn file .xlsx từ máy hoặc dán link Google Sheet ở khung Nguồn dữ liệu bên trên. File sau khi nạp sẽ tự động lưu lại trên máy.",
                            color = c.muted,
                            fontSize = 12.sp,
                            textAlign = TextAlign.Center,
                        )
                    }
                }
            }
        } else {
            when (activeSubTab) {
                // ==================== TAB 1: VTB ====================
                0 -> {
                    item {
                        Surface(
                            shape = RoundedCornerShape(topStart = 10.dp, topEnd = 10.dp),
                            color = c.accentYellow,
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Row(
                                modifier = Modifier.fillMaxWidth().padding(horizontal = 8.dp, vertical = 8.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Text("TỈNH / TP", color = c.onYellow, fontSize = 11.sp, fontWeight = FontWeight.Black, modifier = Modifier.weight(1f))
                                Text("DT THỰC", color = c.onYellow, fontSize = 11.sp, fontWeight = FontWeight.Black, modifier = Modifier.width(82.dp), textAlign = TextAlign.End)
                                Text("DK THỰC", color = c.onYellow, fontSize = 11.sp, fontWeight = FontWeight.Black, modifier = Modifier.width(64.dp), textAlign = TextAlign.End)
                                if (activeData.coCotQD) {
                                    Text("DK QĐ", color = c.onYellow, fontSize = 11.sp, fontWeight = FontWeight.Black, modifier = Modifier.width(64.dp), textAlign = TextAlign.End)
                                }
                            }
                        }
                    }

                    items(activeData.vtbTinh, key = { "p-${it.tinh}" }) { row ->
                        val highlighted = !isAllProvinces && ProvinceVtbParser.matchProvince(row.tinh, selectedProvince)
                        VtbProvinceRowCard(row = row, hasQd = activeData.coCotQD, highlighted = highlighted)
                    }

                    val filteredChannels = activeData.vtbKenh.filter {
                        isAllProvinces || ProvinceVtbParser.matchProvince(it.tinh, selectedProvince)
                    }
                    if (filteredChannels.isNotEmpty()) {
                        item {
                            Surface(
                                shape = RoundedCornerShape(topStart = 10.dp, topEnd = 10.dp),
                                color = c.primary,
                                modifier = Modifier.fillMaxWidth().padding(top = 6.dp),
                            ) {
                                Text(
                                    text = "CHI TIẾT KÊNH — $selectedProvince (${filteredChannels.size} dòng)",
                                    color = Color.White,
                                    fontSize = 11.5.sp,
                                    fontWeight = FontWeight.Black,
                                    modifier = Modifier.padding(horizontal = 10.dp, vertical = 8.dp),
                                )
                            }
                        }
                        items(filteredChannels, key = { "k-${it.tinh}-${it.kenh}" }) { k ->
                            VtbChannelRowCard(row = k, hasQd = activeData.coCotQD)
                        }
                    }
                }

                // ==================== TAB 2: XH 7 TỈNH ====================
                1 -> {
                    item {
                        OutlinedTextField(
                            value = searchQuery,
                            onValueChange = { searchQuery = it },
                            placeholder = { Text("Tìm siêu thị / Boss / mã / kênh...", fontSize = 12.5.sp) },
                            leadingIcon = { Icon(Icons.Rounded.Search, contentDescription = null, modifier = Modifier.size(18.dp)) },
                            singleLine = true,
                            shape = RoundedCornerShape(10.dp),
                            modifier = Modifier.fillMaxWidth(),
                        )
                    }

                    val qNorm = ProvinceVtbParser.normalizeSearch(searchQuery)
                    val filteredStores = activeData.sieuThi.filter { st ->
                        val okProv = isAllProvinces || ProvinceVtbParser.matchProvince(st.tinh, selectedProvince)
                        val okQ = qNorm.isEmpty() ||
                            ProvinceVtbParser.normalizeSearch(st.tenST).contains(qNorm) ||
                            ProvinceVtbParser.normalizeSearch(st.boss).contains(qNorm) ||
                            ProvinceVtbParser.normalizeSearch(st.maChiNhanh).contains(qNorm) ||
                            ProvinceVtbParser.normalizeSearch(st.kenh).contains(qNorm)
                        okProv && okQ
                    }

                    item {
                        val topCnt = filteredStores.count { it.loaiXepHang == "top" }
                        val botCnt = filteredStores.count { it.loaiXepHang == "bot" }
                        Surface(
                            shape = RoundedCornerShape(9.dp),
                            color = c.headerSubtle,
                            border = BorderStroke(1.dp, c.borderBlueLight),
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Text(
                                text = "Hiển thị ${filteredStores.size} siêu thị • 🟢 Top: $topCnt • 🔴 Bottom: $botCnt",
                                color = c.primaryDark,
                                fontSize = 11.5.sp,
                                fontWeight = FontWeight.Bold,
                                modifier = Modifier.padding(horizontal = 10.dp, vertical = 7.dp),
                            )
                        }
                    }

                    items(filteredStores.take(250), key = { "st-${it.maChiNhanh}-${it.tenST}-${it.tinh}" }) { st ->
                        VtbStoreRowCard(st = st, hasDk111 = activeData.coCotDK111)
                    }
                }

                // ==================== TAB 3: THI ĐUA ====================
                else -> {
                    if (activeData.nhomThiDua.isEmpty()) {
                        item {
                            Surface(
                                shape = RoundedCornerShape(10.dp),
                                color = c.surface,
                                border = BorderStroke(1.dp, c.border),
                                modifier = Modifier.fillMaxWidth(),
                            ) {
                                Text(
                                    text = "File Excel hiện tại không có sheet Thidua.",
                                    color = c.muted,
                                    fontSize = 13.sp,
                                    textAlign = TextAlign.Center,
                                    modifier = Modifier.fillMaxWidth().padding(22.dp),
                                )
                            }
                        }
                    } else {
                        activeData.nhomThiDua.forEach { grp ->
                            item(key = "grp-${grp.tenNhom}") {
                                Surface(
                                    shape = RoundedCornerShape(topStart = 10.dp, topEnd = 10.dp),
                                    color = c.primary,
                                    modifier = Modifier.fillMaxWidth(),
                                ) {
                                    Text(
                                        text = "${grp.tenNhom} (${grp.cacDong.size} tỉnh)",
                                        color = Color.White,
                                        fontSize = 12.sp,
                                        fontWeight = FontWeight.Black,
                                        modifier = Modifier.padding(horizontal = 10.dp, vertical = 8.dp),
                                    )
                                }
                            }
                            val rows = grp.cacDong.filter {
                                isAllProvinces || ProvinceVtbParser.matchProvince(it.tinh, selectedProvince)
                            }.ifEmpty { grp.cacDong }
                            items(rows, key = { "td-${grp.tenNhom}-${it.tinh}" }) { row ->
                                Surface(
                                    shape = RoundedCornerShape(10.dp),
                                    color = c.surface,
                                    border = BorderStroke(1.dp, c.border),
                                    modifier = Modifier.fillMaxWidth(),
                                ) {
                                    Column(modifier = Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                                        Row(
                                            modifier = Modifier.fillMaxWidth(),
                                            verticalAlignment = Alignment.CenterVertically,
                                            horizontalArrangement = Arrangement.SpaceBetween,
                                        ) {
                                            Text(row.tinh, color = c.title, fontSize = 13.5.sp, fontWeight = FontWeight.ExtraBold)
                                            StatusPill(text = "Đạt ${row.nhDat}", bg = c.headerSubtle, fg = c.primaryDark)
                                        }
                                        FlowRow(
                                            horizontalArrangement = Arrangement.spacedBy(5.dp),
                                            verticalArrangement = Arrangement.spacedBy(5.dp),
                                        ) {
                                            row.giaTriTheoMon.entries.forEach { (mon, v) ->
                                                val pct = v * 100.0
                                                val (bg, fg) = when {
                                                    pct >= 100.0 -> c.successBg to c.success
                                                    pct >= 80.0 -> c.warningPill to c.warning
                                                    else -> c.dangerPill to c.danger
                                                }
                                                StatusPill(text = "$mon: ${DmxCalculator.fmtPct(pct, 0)}", bg = bg, fg = fg)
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
}

@Composable
private fun VtbProvinceRowCard(row: DongVTBTinh, hasQd: Boolean, highlighted: Boolean) {
    val c = LocalDmxColors.current
    val pctThuc = row.dkHTThuc * 100.0
    val pctQd = row.dkHTQD * 100.0
    Surface(
        shape = RoundedCornerShape(9.dp),
        color = if (highlighted) c.headerSubtle else c.surface,
        border = BorderStroke(if (highlighted) 1.5.dp else 0.8.dp, if (highlighted) c.primary else c.border),
        modifier = Modifier.fillMaxWidth(),
    ) {
        Row(
            modifier = Modifier.fillMaxWidth().padding(horizontal = 8.dp, vertical = 9.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text(row.tinh, color = if (highlighted) c.primaryDark else c.title, fontSize = 13.sp, fontWeight = FontWeight.ExtraBold)
                Text("${row.slShop} shop • TG: ${DmxCalculator.fmtNum(row.targetThuc, 0)}", color = c.muted, fontSize = 10.5.sp)
            }
            Text(DmxCalculator.fmtNum(row.dtThuc, 0), color = c.title, fontSize = 12.5.sp, fontWeight = FontWeight.Bold, modifier = Modifier.width(82.dp), textAlign = TextAlign.End)
            Text(
                text = DmxCalculator.fmtPct(pctThuc, 1),
                color = if (pctThuc >= 100.0) c.success else c.danger,
                fontSize = 12.sp,
                fontWeight = FontWeight.ExtraBold,
                modifier = Modifier.width(64.dp),
                textAlign = TextAlign.End,
            )
            if (hasQd) {
                Text(
                    text = DmxCalculator.fmtPct(pctQd, 1),
                    color = if (pctQd >= 100.0) c.success else c.danger,
                    fontSize = 12.sp,
                    fontWeight = FontWeight.ExtraBold,
                    modifier = Modifier.width(64.dp),
                    textAlign = TextAlign.End,
                )
            }
        }
    }
}

@Composable
private fun VtbChannelRowCard(row: DongVTBKenh, hasQd: Boolean) {
    val c = LocalDmxColors.current
    val pctThuc = row.dkHTThuc * 100.0
    val pctQd = row.dkHTQD * 100.0
    Surface(
        shape = RoundedCornerShape(9.dp),
        color = c.surface,
        border = BorderStroke(0.8.dp, c.border),
        modifier = Modifier.fillMaxWidth(),
    ) {
        Row(
            modifier = Modifier.fillMaxWidth().padding(horizontal = 8.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Column(modifier = Modifier.weight(1f)) {
                Text("${row.kenh} (${row.tinh})", color = c.title, fontSize = 12.5.sp, fontWeight = FontWeight.ExtraBold)
                Text("TG: ${DmxCalculator.fmtNum(row.targetThuc, 0)}", color = c.muted, fontSize = 10.5.sp)
            }
            Text(DmxCalculator.fmtNum(row.dtThuc, 0), color = c.title, fontSize = 12.sp, fontWeight = FontWeight.Bold, modifier = Modifier.width(82.dp), textAlign = TextAlign.End)
            Text(
                text = DmxCalculator.fmtPct(pctThuc, 1),
                color = if (pctThuc >= 100.0) c.success else c.danger,
                fontSize = 12.sp,
                fontWeight = FontWeight.ExtraBold,
                modifier = Modifier.width(64.dp),
                textAlign = TextAlign.End,
            )
            if (hasQd && (row.targetQD > 0 || row.dkHTQD > 0)) {
                Text(
                    text = DmxCalculator.fmtPct(pctQd, 1),
                    color = if (pctQd >= 100.0) c.success else c.danger,
                    fontSize = 12.sp,
                    fontWeight = FontWeight.ExtraBold,
                    modifier = Modifier.width(64.dp),
                    textAlign = TextAlign.End,
                )
            }
        }
    }
}

@Composable
private fun VtbStoreRowCard(st: DongSieuThiTinh, hasDk111: Boolean) {
    val c = LocalDmxColors.current
    val (bg, pillBg, pillFg) = when (st.loaiXepHang) {
        "top" -> Triple(c.successBg.copy(alpha = 0.4f), c.successBg, c.success)
        "bot" -> Triple(c.dangerBg, c.dangerPill, c.danger)
        else -> Triple(c.surface, c.headerSubtle, c.primaryDark)
    }
    val pctMain = st.dkHTChinh * 100.0
    Surface(
        shape = RoundedCornerShape(9.dp),
        color = bg,
        border = BorderStroke(0.8.dp, c.border),
        modifier = Modifier.fillMaxWidth(),
    ) {
        Row(
            modifier = Modifier.fillMaxWidth().padding(horizontal = 9.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Column(modifier = Modifier.weight(1f).padding(end = 6.dp)) {
                Text(st.tenST, color = c.title, fontSize = 13.sp, fontWeight = FontWeight.ExtraBold)
                Text(
                    text = listOfNotNull(
                        st.kenhXepHang.takeIf { it.isNotBlank() },
                        st.boss.takeIf { it.isNotBlank() },
                        st.maChiNhanh.takeIf { it.isNotBlank() }?.let { "Mã $it" },
                    ).joinToString(" • "),
                    color = c.muted,
                    fontSize = 10.5.sp,
                )
            }
            Column(horizontalAlignment = Alignment.End) {
                Text(
                    text = DmxCalculator.fmtPct(pctMain, 1),
                    color = if (pctMain >= 100.0) c.success else c.danger,
                    fontSize = 13.sp,
                    fontWeight = FontWeight.Black,
                )
                if (hasDk111 && st.dkHTPhu != null) {
                    Text("111%: ${DmxCalculator.fmtPct(st.dkHTPhu * 100.0, 0)}", color = c.muted, fontSize = 10.sp)
                }
                val badgeTxt = st.xepHangText.ifBlank {
                    if (st.xepHangSo > 0) "#${st.xepHangSo}/${st.slSTTrongKenh}" else st.tinh
                }
                Spacer(Modifier.height(2.dp))
                StatusPill(text = badgeTxt, bg = pillBg, fg = pillFg)
            }
        }
    }
}
