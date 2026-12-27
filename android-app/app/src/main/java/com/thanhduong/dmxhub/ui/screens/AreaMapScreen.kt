package com.thanhduong.dmxhub.ui.screens

import android.annotation.SuppressLint
import android.content.Intent
import android.net.Uri
import android.view.ViewGroup
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.compose.animation.AnimatedVisibility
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
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Block
import androidx.compose.material.icons.rounded.BookmarkAdd
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.Directions
import androidx.compose.material.icons.rounded.ExpandLess
import androidx.compose.material.icons.rounded.ExpandMore
import androidx.compose.material.icons.rounded.LocationOn
import androidx.compose.material.icons.rounded.MyLocation
import androidx.compose.material.icons.rounded.OpenInBrowser
import androidx.compose.material.icons.rounded.Radar
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Restore
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.Tune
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
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import com.thanhduong.dmxhub.data.model.BanGhiCheckInDMX
import com.thanhduong.dmxhub.data.model.DiaDiemQuet
import com.thanhduong.dmxhub.data.model.DiaDiemSieuThiLuu
import com.thanhduong.dmxhub.data.model.DoiThuBiLoaiTru
import com.thanhduong.dmxhub.data.model.LoaiDiaDiemQuet
import com.thanhduong.dmxhub.domain.AreaScanService
import com.thanhduong.dmxhub.ui.components.IosSegmentedControl
import com.thanhduong.dmxhub.ui.components.StatusPill
import com.thanhduong.dmxhub.ui.state.DmxUiState
import com.thanhduong.dmxhub.ui.theme.LocalDmxColors
import org.json.JSONArray
import org.json.JSONObject

/**
 * Exact 1:1 Android parity of iOS ManHinhBanDoKhuVuc.swift:
 * 3 tabs: [ 🗺️ Bản đồ | 📅 Lịch phát | 🛡️ Kiểm soát ]
 * Includes:
 * - Store center search (Nominatim OSM + direct lat, lng)
 * - Saved stores chips with multi-center scan toggle
 * - Radius selector (500m / 1km / 2km / 3km / 5km)
 * - Free Overpass OSM competitor & POI scanner (Đối thủ, ĐMX/TGDĐ, Trường học, Chợ, Khác)
 * - Persistent keyword exclusion (default "điện cơ") & individual competitor exclusion
 * - Zero-CDN Google Maps Tiếng Việt / Esri Satellite slippy map with radius circle + color pins
 */
@SuppressLint("SetJavaScriptEnabled")
@Composable
fun AreaMapScreen(
    state: DmxUiState,
    onRefreshOps: () -> Unit,
    onApproveDraft: (String) -> Unit,
    onDeleteDraft: (String) -> Unit,
    onSearchAddress: (String) -> Unit,
    onClearAddressResults: () -> Unit,
    onSetCenter: (Double, Double, String) -> Unit,
    onSaveCurrentStore: (String?) -> Unit,
    onRemoveSavedStore: (String) -> Unit,
    onToggleSavedStore: (String) -> Unit,
    onSetRadius: (Double) -> Unit,
    onScanArea: () -> Unit,
    onAddExcludeKeyword: (String) -> Unit,
    onRemoveExcludeKeyword: (String) -> Unit,
    onResetExcludeKeywords: () -> Unit,
    onExcludeCompetitor: (DiaDiemQuet) -> Unit,
    onRestoreExcludedCompetitor: (DoiThuBiLoaiTru) -> Unit,
    onSaveGooglePlacesKey: (String) -> Unit,
) {
    val c = LocalDmxColors.current
    val context = LocalContext.current
    var subTab by remember { mutableIntStateOf(0) } // 0=Bản đồ, 1=Lịch phát, 2=Kiểm soát
    var mapStyleIdx by remember { mutableIntStateOf(0) } // 0=Google Bản đồ, 1=Vệ tinh
    var checkinFilterIdx by remember { mutableIntStateOf(0) }

    // Collapsible store center & scan control panel (default open if no scan yet so user immediately sees it!)
    var showScanPanel by remember { mutableStateOf(state.areaScannedPois.isEmpty()) }
    var showExcludeDialog by remember { mutableStateOf(false) }
    var showPoiListExpanded by remember { mutableStateOf(true) }
    var addressQuery by remember { mutableStateOf("") }
    var poiCategoryFilter by remember { mutableStateOf<LoaiDiaDiemQuet?>(null) } // null = Tất cả
    var focusPoi by remember { mutableStateOf<Pair<Double, Double>?>(null) }

    LaunchedEffect(Unit) {
        onRefreshOps()
    }

    val ops = state.opsSyncData
    val checkins = ops?.checkins.orEmpty()
    val validCoords = remember(checkins) {
        checkins.mapNotNull { extractLatLng(it)?.let { pair -> it to pair } }
    }
    val flaggedCheckins = remember(checkins) { checkins.filter { isFlaggedCheckin(it) } }
    val okCheckins = remember(checkins, flaggedCheckins) { checkins.size - flaggedCheckins.size }

    val activeCenters = remember(state.areaSavedStores, state.areaCenterLat, state.areaCenterLng, state.areaCenterName) {
        val selected = state.areaSavedStores.filter { it.dangChon }
        if (selected.isNotEmpty()) selected
        else listOf(
            DiaDiemSieuThiLuu(
                id = "active",
                ten = state.areaCenterName,
                viDo = state.areaCenterLat,
                kinhDo = state.areaCenterLng,
                dangChon = true,
            )
        )
    }

    val filteredPois = remember(state.areaScannedPois, poiCategoryFilter) {
        if (poiCategoryFilter == null) state.areaScannedPois
        else state.areaScannedPois.filter { it.loai == poiCategoryFilter }
    }

    val competitorCount = remember(state.areaScannedPois) { state.areaScannedPois.count { it.loai == LoaiDiaDiemQuet.DOI_THU } }
    val mwgCount = remember(state.areaScannedPois) { state.areaScannedPois.count { it.loai == LoaiDiaDiemQuet.HE_THONG_MWG } }
    val schoolCount = remember(state.areaScannedPois) { state.areaScannedPois.count { it.loai == LoaiDiaDiemQuet.TRUONG_HOC } }
    val marketCount = remember(state.areaScannedPois) { state.areaScannedPois.count { it.loai == LoaiDiaDiemQuet.CHO } }
    val otherCount = remember(state.areaScannedPois) { state.areaScannedPois.count { it.loai == LoaiDiaDiemQuet.KHAC } }

    Column(modifier = Modifier.fillMaxSize().background(c.bg)) {
        // Store summary + quick actions header bar (matches iOS khungThanhTomTatBanDo)
        Surface(
            color = c.surface,
            border = BorderStroke(0.8.dp, c.border),
            modifier = Modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 5.dp),
            shape = RoundedCornerShape(10.dp),
        ) {
            Row(
                modifier = Modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 7.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Icon(Icons.Rounded.LocationOn, contentDescription = null, tint = c.primary, modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(6.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = state.areaCenterName.ifBlank { state.activeStore?.shortTitle ?: "Khu vực siêu thị ĐMX" },
                        color = c.title,
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.ExtraBold,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                    Text(
                        text = "BK ${AreaScanService.formatDistance(state.areaRadiusMeters)} • Đối thủ: $competitorCount • ĐMX: $mwgCount • CI: ${checkins.size}",
                        color = c.muted,
                        fontSize = 10.5.sp,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
                if (subTab == 0) {
                    Surface(
                        shape = RoundedCornerShape(7.dp),
                        color = if (showScanPanel) c.primary else c.sidebarActiveBg,
                        border = BorderStroke(1.dp, if (showScanPanel) c.primary else c.borderStrong),
                        modifier = Modifier
                            .clip(RoundedCornerShape(7.dp))
                            .clickable { showScanPanel = !showScanPanel },
                    ) {
                        Row(
                            modifier = Modifier.padding(horizontal = 7.dp, vertical = 5.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Icon(
                                Icons.Rounded.Tune,
                                contentDescription = "Thiết lập quét",
                                tint = if (showScanPanel) Color.White else c.primaryDark,
                                modifier = Modifier.size(13.dp),
                            )
                            Spacer(Modifier.width(3.dp))
                            Text(
                                text = "Quét",
                                color = if (showScanPanel) Color.White else c.primaryDark,
                                fontSize = 11.sp,
                                fontWeight = FontWeight.Bold,
                            )
                        }
                    }
                    Spacer(Modifier.width(4.dp))
                }
                val ssoUrl = ops?.webSsoUrl?.takeIf { it.isNotBlank() } ?: ops?.webUrl
                if (!ssoUrl.isNullOrBlank()) {
                    OutlinedButton(
                        onClick = { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(ssoUrl))) },
                        shape = RoundedCornerShape(7.dp),
                        contentPadding = PaddingValues(horizontal = 7.dp, vertical = 3.dp),
                        modifier = Modifier.height(29.dp),
                    ) {
                        Icon(Icons.Rounded.OpenInBrowser, contentDescription = null, modifier = Modifier.size(13.dp))
                        Spacer(Modifier.width(2.dp))
                        Text("Web", fontSize = 10.5.sp, fontWeight = FontWeight.Bold)
                    }
                    Spacer(Modifier.width(2.dp))
                }
                IconButton(onClick = onRefreshOps, enabled = !state.isLoadingOps, modifier = Modifier.size(29.dp)) {
                    if (state.isLoadingOps) {
                        CircularProgressIndicator(modifier = Modifier.size(15.dp), strokeWidth = 2.dp, color = c.primary)
                    } else {
                        Icon(Icons.Rounded.Refresh, contentDescription = "Đồng bộ", tint = c.primary, modifier = Modifier.size(18.dp))
                    }
                }
            }
        }

        // Exact iOS 3-tab bar: 🗺️ Bản đồ | 📅 Lịch phát | 🛡️ Kiểm soát
        Box(modifier = Modifier.padding(horizontal = 10.dp, vertical = 2.dp)) {
            IosSegmentedControl(
                labels = listOf("🗺️ Bản đồ", "📅 Lịch phát", "🛡️ Kiểm soát"),
                selectedIndex = subTab,
                onSelect = { subTab = it },
            )
        }

        Spacer(Modifier.height(5.dp))

        when (subTab) {
            // ==================== TAB 0: BẢN ĐỒ + QUÉT TÂM & ĐỐI THỦ ====================
            0 -> Column(modifier = Modifier.fillMaxSize().padding(horizontal = 10.dp)) {
                if (flaggedCheckins.isNotEmpty()) {
                    Surface(
                        shape = RoundedCornerShape(8.dp),
                        color = c.dangerBg,
                        border = BorderStroke(1.dp, c.dangerBar.copy(alpha = 0.45f)),
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(bottom = 5.dp)
                            .clip(RoundedCornerShape(8.dp))
                            .clickable { subTab = 2 },
                    ) {
                        Text(
                            text = "🚨 ${flaggedCheckins.size} check-in cần kiểm tra — Chạm để mở tab Kiểm soát →",
                            color = c.danger,
                            fontSize = 11.sp,
                            fontWeight = FontWeight.ExtraBold,
                            modifier = Modifier.padding(horizontal = 9.dp, vertical = 6.dp),
                        )
                    }
                }

                // Collapsible Store Center & Competitor Scan Panel (matches iOS khungDieuKhienQuet)
                AnimatedVisibility(visible = showScanPanel) {
                    Surface(
                        shape = RoundedCornerShape(10.dp),
                        color = c.surface,
                        border = BorderStroke(1.dp, c.border),
                        modifier = Modifier.fillMaxWidth().padding(bottom = 5.dp),
                    ) {
                        Column(
                            modifier = Modifier.padding(9.dp),
                            verticalArrangement = Arrangement.spacedBy(6.dp),
                        ) {
                            // Address / GPS search row
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(6.dp),
                            ) {
                                OutlinedTextField(
                                    value = addressQuery,
                                    onValueChange = { addressQuery = it },
                                    placeholder = { Text("Địa chỉ ST hoặc lat, lng...", fontSize = 11.5.sp) },
                                    singleLine = true,
                                    modifier = Modifier.weight(1f).heightIn(min = 42.dp),
                                )
                                Button(
                                    onClick = { onSearchAddress(addressQuery) },
                                    enabled = !state.isSearchingAreaAddress && addressQuery.isNotBlank(),
                                    shape = RoundedCornerShape(8.dp),
                                    contentPadding = PaddingValues(horizontal = 10.dp, vertical = 8.dp),
                                    colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                                ) {
                                    if (state.isSearchingAreaAddress) {
                                        CircularProgressIndicator(modifier = Modifier.size(14.dp), strokeWidth = 2.dp, color = Color.White)
                                    } else {
                                        Icon(Icons.Rounded.Search, contentDescription = "Tìm", modifier = Modifier.size(16.dp))
                                    }
                                }
                                OutlinedButton(
                                    onClick = { onSaveCurrentStore(addressQuery.takeIf { it.isNotBlank() }) },
                                    shape = RoundedCornerShape(8.dp),
                                    contentPadding = PaddingValues(horizontal = 8.dp, vertical = 8.dp),
                                ) {
                                    Icon(Icons.Rounded.BookmarkAdd, contentDescription = "Lưu ST", modifier = Modifier.size(16.dp), tint = c.primary)
                                }
                            }

                            // Address search results dropdown
                            if (state.areaAddressResults.isNotEmpty()) {
                                Surface(
                                    shape = RoundedCornerShape(8.dp),
                                    color = c.headerSubtle,
                                    border = BorderStroke(0.8.dp, c.borderStrong),
                                    modifier = Modifier.fillMaxWidth(),
                                ) {
                                    Column(modifier = Modifier.padding(4.dp)) {
                                        Row(
                                            modifier = Modifier.fillMaxWidth().padding(horizontal = 6.dp, vertical = 2.dp),
                                            verticalAlignment = Alignment.CenterVertically,
                                        ) {
                                            Text("Kết quả tìm tâm siêu thị:", fontSize = 10.5.sp, fontWeight = FontWeight.Bold, color = c.subtext, modifier = Modifier.weight(1f))
                                            Icon(
                                                Icons.Rounded.Close,
                                                contentDescription = "Đóng",
                                                tint = c.muted,
                                                modifier = Modifier.size(16.dp).clickable { onClearAddressResults() },
                                            )
                                        }
                                        state.areaAddressResults.take(4).forEach { r ->
                                            HorizontalDivider(color = c.border.copy(alpha = 0.5f))
                                            Column(
                                                modifier = Modifier
                                                    .fillMaxWidth()
                                                    .clickable {
                                                        onSetCenter(r.viDo, r.kinhDo, r.ten)
                                                        focusPoi = r.viDo to r.kinhDo
                                                        addressQuery = r.ten
                                                    }
                                                    .padding(horizontal = 6.dp, vertical = 5.dp)
                                            ) {
                                                Text(r.ten, fontSize = 11.5.sp, fontWeight = FontWeight.Bold, color = c.title, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                                Text(r.diaChi, fontSize = 10.sp, color = c.muted, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                            }
                                        }
                                    }
                                }
                            }

                            // Saved stores chips (multi-center scan support!)
                            if (state.areaSavedStores.isNotEmpty()) {
                                Row(
                                    modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
                                    horizontalArrangement = Arrangement.spacedBy(5.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Text("ST lưu:", fontSize = 10.sp, fontWeight = FontWeight.Bold, color = c.muted)
                                    state.areaSavedStores.forEach { st ->
                                        Surface(
                                            shape = RoundedCornerShape(14.dp),
                                            color = if (st.dangChon) c.primary.copy(alpha = 0.14f) else c.headerSubtle,
                                            border = BorderStroke(1.dp, if (st.dangChon) c.primary else c.border),
                                        ) {
                                            Row(
                                                modifier = Modifier.padding(horizontal = 8.dp, vertical = 4.dp),
                                                verticalAlignment = Alignment.CenterVertically,
                                                horizontalArrangement = Arrangement.spacedBy(4.dp),
                                            ) {
                                                Icon(
                                                    if (st.dangChon) Icons.Rounded.CheckCircle else Icons.Rounded.MyLocation,
                                                    contentDescription = null,
                                                    tint = if (st.dangChon) c.primary else c.muted,
                                                    modifier = Modifier.size(13.dp).clickable { onToggleSavedStore(st.id) },
                                                )
                                                Text(
                                                    text = st.ten,
                                                    fontSize = 10.5.sp,
                                                    fontWeight = if (st.dangChon) FontWeight.Bold else FontWeight.Medium,
                                                    color = if (st.dangChon) c.primaryDark else c.text,
                                                    maxLines = 1,
                                                    modifier = Modifier.clickable {
                                                        onSetCenter(st.viDo, st.kinhDo, st.ten)
                                                        focusPoi = st.viDo to st.kinhDo
                                                    },
                                                )
                                                Icon(
                                                    Icons.Rounded.Close,
                                                    contentDescription = "Xóa",
                                                    tint = c.muted,
                                                    modifier = Modifier.size(12.dp).clickable { onRemoveSavedStore(st.id) },
                                                )
                                            }
                                        }
                                    }
                                }
                            }

                            // Radius quick selector chips
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(4.dp),
                            ) {
                                Text("Bán kính:", fontSize = 10.5.sp, fontWeight = FontWeight.Bold, color = c.subtext)
                                listOf(500.0 to "500m", 1000.0 to "1km", 2000.0 to "2km", 3000.0 to "3km", 5000.0 to "5km").forEach { (m, label) ->
                                    val sel = kotlin.math.abs(state.areaRadiusMeters - m) < 10.0
                                    Surface(
                                        shape = RoundedCornerShape(7.dp),
                                        color = if (sel) c.primary else c.headerSubtle,
                                        border = BorderStroke(0.8.dp, if (sel) c.primary else c.border),
                                        modifier = Modifier
                                            .weight(1f)
                                            .clip(RoundedCornerShape(7.dp))
                                            .clickable { onSetRadius(m) },
                                    ) {
                                        Text(
                                            text = label,
                                            color = if (sel) Color.White else c.text,
                                            fontSize = 10.5.sp,
                                            fontWeight = FontWeight.Bold,
                                            textAlign = TextAlign.Center,
                                            modifier = Modifier.padding(vertical = 5.dp),
                                        )
                                    }
                                }
                            }

                            // Scan CTA + Exclude Filter button
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.spacedBy(6.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Button(
                                    onClick = {
                                        focusPoi = state.areaCenterLat to state.areaCenterLng
                                        onScanArea()
                                    },
                                    enabled = !state.isScanningArea,
                                    shape = RoundedCornerShape(9.dp),
                                    colors = ButtonDefaults.buttonColors(containerColor = c.primary),
                                    contentPadding = PaddingValues(vertical = 8.dp, horizontal = 10.dp),
                                    modifier = Modifier.weight(1f).height(38.dp),
                                ) {
                                    if (state.isScanningArea) {
                                        CircularProgressIndicator(modifier = Modifier.size(15.dp), strokeWidth = 2.dp, color = Color.White)
                                        Spacer(Modifier.width(6.dp))
                                        Text("Đang quét đối thủ...", fontSize = 12.sp, fontWeight = FontWeight.Bold)
                                    } else {
                                        Icon(Icons.Rounded.Radar, contentDescription = null, modifier = Modifier.size(17.dp))
                                        Spacer(Modifier.width(5.dp))
                                        Text("Quét khu vực & Đối thủ", fontSize = 12.sp, fontWeight = FontWeight.ExtraBold)
                                    }
                                }
                                OutlinedButton(
                                    onClick = { showExcludeDialog = true },
                                    shape = RoundedCornerShape(9.dp),
                                    border = BorderStroke(1.dp, c.dangerBar.copy(alpha = 0.45f)),
                                    contentPadding = PaddingValues(horizontal = 9.dp, vertical = 6.dp),
                                    modifier = Modifier.height(38.dp),
                                ) {
                                    Icon(Icons.Rounded.Block, contentDescription = null, tint = c.danger, modifier = Modifier.size(15.dp))
                                    Spacer(Modifier.width(3.dp))
                                    Text(
                                        "Lọc (${state.areaExcludedKeywords.size + state.areaExcludedItems.size})",
                                        color = c.danger,
                                        fontSize = 11.sp,
                                        fontWeight = FontWeight.Bold,
                                    )
                                }
                            }

                            if (state.areaScanStatus.isNotBlank()) {
                                Text(
                                    text = state.areaScanStatus,
                                    color = c.primaryDark,
                                    fontSize = 10.5.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    maxLines = 2,
                                )
                            }
                        }
                    }
                }

                // Map Style switcher
                Box(modifier = Modifier.fillMaxWidth().padding(bottom = 5.dp)) {
                    IosSegmentedControl(
                        labels = listOf("🗺️ Google Bản đồ", "🛰️ Vệ tinh"),
                        selectedIndex = mapStyleIdx,
                        onSelect = { mapStyleIdx = it },
                    )
                }

                // Zero-CDN HTML5/JS Google Maps / Esri Satellite slippy map with Center + Radius Circle + POI pins!
                val html = remember(activeCenters, state.areaRadiusMeters, filteredPois, validCoords, mapStyleIdx, focusPoi) {
                    buildAreaSlippyMapHtml(
                        centers = activeCenters,
                        radiusMeters = state.areaRadiusMeters,
                        pois = filteredPois,
                        checkins = validCoords,
                        satellite = mapStyleIdx == 1,
                        focusLat = focusPoi?.first ?: state.areaCenterLat,
                        focusLng = focusPoi?.second ?: state.areaCenterLng,
                    )
                }

                Surface(
                    shape = RoundedCornerShape(12.dp),
                    border = BorderStroke(1.dp, c.border),
                    modifier = Modifier
                        .fillMaxWidth()
                        .weight(if (showPoiListExpanded && state.areaScannedPois.isNotEmpty()) 0.56f else 1f),
                ) {
                    AndroidView(
                        factory = { ctx ->
                            WebView(ctx).apply {
                                layoutParams = ViewGroup.LayoutParams(
                                    ViewGroup.LayoutParams.MATCH_PARENT,
                                    ViewGroup.LayoutParams.MATCH_PARENT,
                                )
                                setBackgroundColor(0xFFE8EEF5.toInt())
                                settings.javaScriptEnabled = true
                                settings.domStorageEnabled = true
                                settings.cacheMode = WebSettings.LOAD_DEFAULT
                                settings.mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW
                                settings.userAgentString = "Mozilla/5.0 (Linux; Android 15; Pixel 9 Pro) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36"
                                webViewClient = WebViewClient()
                            }
                        },
                        update = { webView ->
                            if (webView.tag != html) {
                                webView.tag = html
                                webView.loadDataWithBaseURL(
                                    "https://maps.google.com/",
                                    html,
                                    "text/html",
                                    "UTF-8",
                                    null,
                                )
                            }
                        },
                        modifier = Modifier.fillMaxSize(),
                    )
                }

                // Category Summary Chips + Scanned Competitors/POI List
                if (state.areaScannedPois.isNotEmpty()) {
                    Spacer(Modifier.height(5.dp))
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Row(
                            modifier = Modifier.weight(1f).horizontalScroll(rememberScrollState()),
                            horizontalArrangement = Arrangement.spacedBy(5.dp),
                        ) {
                            PoiFilterChip("Tất cả (${state.areaScannedPois.size})", Color(0xFF1E3A8A), poiCategoryFilter == null) { poiCategoryFilter = null }
                            PoiFilterChip("Đối thủ ($competitorCount)", Color(0xFFDC2626), poiCategoryFilter == LoaiDiaDiemQuet.DOI_THU) { poiCategoryFilter = LoaiDiaDiemQuet.DOI_THU }
                            PoiFilterChip("ĐMX/TGDĐ ($mwgCount)", Color(0xFF0D9488), poiCategoryFilter == LoaiDiaDiemQuet.HE_THONG_MWG) { poiCategoryFilter = LoaiDiaDiemQuet.HE_THONG_MWG }
                            PoiFilterChip("Trường ($schoolCount)", Color(0xFF2563EB), poiCategoryFilter == LoaiDiaDiemQuet.TRUONG_HOC) { poiCategoryFilter = LoaiDiaDiemQuet.TRUONG_HOC }
                            PoiFilterChip("Chợ ($marketCount)", Color(0xFFD97706), poiCategoryFilter == LoaiDiaDiemQuet.CHO) { poiCategoryFilter = LoaiDiaDiemQuet.CHO }
                            PoiFilterChip("Khác ($otherCount)", Color(0xFF7C3AED), poiCategoryFilter == LoaiDiaDiemQuet.KHAC) { poiCategoryFilter = LoaiDiaDiemQuet.KHAC }
                        }
                        IconButton(
                            onClick = { showPoiListExpanded = !showPoiListExpanded },
                            modifier = Modifier.size(28.dp),
                        ) {
                            Icon(
                                if (showPoiListExpanded) Icons.Rounded.ExpandMore else Icons.Rounded.ExpandLess,
                                contentDescription = "Ẩn/Hiện danh sách",
                                tint = c.subtext,
                            )
                        }
                    }

                    if (showPoiListExpanded) {
                        LazyColumn(
                            modifier = Modifier.fillMaxWidth().weight(0.44f).padding(bottom = 6.dp),
                            verticalArrangement = Arrangement.spacedBy(5.dp),
                            contentPadding = PaddingValues(top = 4.dp, bottom = 8.dp),
                        ) {
                            items(filteredPois.take(120), key = { it.id }) { poi ->
                                val badgeColor = parseHexColor(poi.loai.mauHex)
                                val badgeBg = parseHexColor(poi.loai.mauNenHex)
                                Surface(
                                    shape = RoundedCornerShape(9.dp),
                                    color = c.surface,
                                    border = BorderStroke(0.8.dp, badgeColor.copy(alpha = 0.3f)),
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clickable { focusPoi = poi.viDo to poi.kinhDo },
                                ) {
                                    Row(
                                        modifier = Modifier.fillMaxWidth().padding(horizontal = 9.dp, vertical = 7.dp),
                                        verticalAlignment = Alignment.CenterVertically,
                                    ) {
                                        Box(
                                            modifier = Modifier
                                                .size(9.dp)
                                                .clip(CircleShape)
                                                .background(badgeColor)
                                        )
                                        Spacer(Modifier.width(7.dp))
                                        Column(modifier = Modifier.weight(1f)) {
                                            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                                                Text(
                                                    text = poi.ten,
                                                    color = c.title,
                                                    fontSize = 12.sp,
                                                    fontWeight = FontWeight.ExtraBold,
                                                    maxLines = 1,
                                                    overflow = TextOverflow.Ellipsis,
                                                    modifier = Modifier.weight(1f, fill = false),
                                                )
                                                Surface(shape = RoundedCornerShape(5.dp), color = badgeBg) {
                                                    Text(
                                                        text = poi.loai.tieuDeNgan,
                                                        color = badgeColor,
                                                        fontSize = 9.sp,
                                                        fontWeight = FontWeight.Bold,
                                                        modifier = Modifier.padding(horizontal = 5.dp, vertical = 1.dp),
                                                    )
                                                }
                                            }
                                            Text(
                                                text = "${AreaScanService.formatDistance(poi.khoangCachMet)} • ${poi.diaChi.ifBlank { poi.nguon }}",
                                                color = c.muted,
                                                fontSize = 10.5.sp,
                                                maxLines = 1,
                                                overflow = TextOverflow.Ellipsis,
                                            )
                                        }
                                        IconButton(
                                            onClick = {
                                                val uri = Uri.parse("https://www.google.com/maps/dir/?api=1&destination=${poi.viDo},${poi.kinhDo}")
                                                context.startActivity(Intent(Intent.ACTION_VIEW, uri))
                                            },
                                            modifier = Modifier.size(28.dp),
                                        ) {
                                            Icon(Icons.Rounded.Directions, contentDescription = "Chỉ đường", tint = c.primary, modifier = Modifier.size(16.dp))
                                        }
                                        if (poi.loai == LoaiDiaDiemQuet.DOI_THU) {
                                            IconButton(
                                                onClick = { onExcludeCompetitor(poi) },
                                                modifier = Modifier.size(28.dp),
                                            ) {
                                                Icon(Icons.Rounded.Block, contentDescription = "Loại trừ", tint = c.danger, modifier = Modifier.size(15.dp))
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                } else {
                    Spacer(Modifier.height(8.dp))
                }
            }

            // ==================== TAB 1: LỊCH PHÁT ====================
            1 -> LazyColumn(
                modifier = Modifier.fillMaxSize(),
                contentPadding = PaddingValues(10.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                item {
                    Text(
                        text = "BẢN NHÁP PHÂN TUYẾN CHỜ DUYỆT (${state.flyerDrafts.size})",
                        color = c.subtext,
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.Black,
                    )
                }
                if (state.flyerDrafts.isEmpty()) {
                    item {
                        Surface(shape = RoundedCornerShape(10.dp), color = c.surface, border = BorderStroke(1.dp, c.border), modifier = Modifier.fillMaxWidth()) {
                            Text("Không có bản nháp phân tuyến nào đang chờ duyệt.", color = c.muted, fontSize = 12.sp, modifier = Modifier.padding(14.dp))
                        }
                    }
                } else {
                    items(state.flyerDrafts, key = { it.id }) { d ->
                        Surface(shape = RoundedCornerShape(11.dp), color = c.surface, border = BorderStroke(1.dp, c.border), modifier = Modifier.fillMaxWidth()) {
                            Column(modifier = Modifier.padding(11.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text(d.tieuDe.ifBlank { "Bản nháp tuyến tờ rơi" }, color = c.title, fontSize = 13.5.sp, fontWeight = FontWeight.ExtraBold)
                                        Text("Gửi bởi: ${d.nguoiGuiTen.ifBlank { "Nhân viên" }} • ${d.soTuyen ?: 0} tuyến • ${d.soBuoi ?: 0} buổi", color = c.muted, fontSize = 11.sp)
                                    }
                                    StatusPill("Chờ duyệt", c.warningPill, c.warning)
                                }
                                if (d.ghiChu.isNotBlank()) Text(d.ghiChu, color = c.text, fontSize = 12.sp)
                                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                    Button(
                                        onClick = { onApproveDraft(d.id) },
                                        shape = RoundedCornerShape(8.dp),
                                        colors = ButtonDefaults.buttonColors(containerColor = c.successBar),
                                        modifier = Modifier.weight(1f),
                                    ) {
                                        Icon(Icons.Rounded.CheckCircle, contentDescription = null, modifier = Modifier.size(16.dp))
                                        Spacer(Modifier.width(4.dp))
                                        Text("Duyệt phát hành", fontSize = 12.sp, fontWeight = FontWeight.Bold)
                                    }
                                    OutlinedButton(
                                        onClick = { onDeleteDraft(d.id) },
                                        shape = RoundedCornerShape(8.dp),
                                        border = BorderStroke(1.dp, c.dangerBar.copy(alpha = 0.45f)),
                                    ) {
                                        Icon(Icons.Rounded.DeleteOutline, contentDescription = "Xóa", tint = c.danger, modifier = Modifier.size(17.dp))
                                    }
                                }
                            }
                        }
                    }
                }

                val pgWeeks = ops?.pg?.weeks.orEmpty()
                item {
                    Spacer(Modifier.height(4.dp))
                    Text("LỊCH PG TỪ DMX275 (${pgWeeks.size} tuần)", color = c.subtext, fontSize = 11.5.sp, fontWeight = FontWeight.Black)
                }
                if (pgWeeks.isEmpty()) {
                    item {
                        Surface(shape = RoundedCornerShape(10.dp), color = c.surface, border = BorderStroke(1.dp, c.border), modifier = Modifier.fillMaxWidth()) {
                            Text("Chưa có dữ liệu lịch PG trên Cloudflare D1.", color = c.muted, fontSize = 12.sp, modifier = Modifier.padding(14.dp))
                        }
                    }
                } else {
                    pgWeeks.forEach { wk ->
                        item(key = "pg-wk-${wk.weekKey}-${wk.label}") {
                            Surface(shape = RoundedCornerShape(11.dp), color = c.surface, border = BorderStroke(1.dp, c.border), modifier = Modifier.fillMaxWidth()) {
                                Column(modifier = Modifier.padding(11.dp), verticalArrangement = Arrangement.spacedBy(5.dp)) {
                                    Text("📍 ${wk.label.ifBlank { wk.weekKey }} ${if (wk.khoangNgay.isNotBlank()) "(${wk.khoangNgay})" else ""}", color = c.primaryDark, fontSize = 13.sp, fontWeight = FontWeight.ExtraBold)
                                    wk.rows.take(15).forEach { row ->
                                        HorizontalDivider(color = c.border.copy(alpha = 0.6f))
                                        Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                                            Column(modifier = Modifier.width(120.dp)) {
                                                Text(row.ten, color = c.title, fontSize = 12.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                                if (row.nganh.isNotBlank()) Text(row.nganh, color = c.muted, fontSize = 10.sp)
                                            }
                                            Text(
                                                text = row.days.take(7).joinToString(" | ") { it.ca.ifBlank { "-" } },
                                                color = c.text,
                                                fontSize = 10.5.sp,
                                                modifier = Modifier.weight(1f),
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                val stWeeks = ops?.staff?.weeks.orEmpty()
                item {
                    Spacer(Modifier.height(4.dp))
                    Text("LỊCH NHÂN VIÊN CA 1–6 (${stWeeks.size} tuần)", color = c.subtext, fontSize = 11.5.sp, fontWeight = FontWeight.Black)
                }
                stWeeks.take(2).forEach { wk ->
                    item(key = "nv-wk-${wk.weekKey}") {
                        Surface(shape = RoundedCornerShape(11.dp), color = c.surface, border = BorderStroke(1.dp, c.border), modifier = Modifier.fillMaxWidth()) {
                            Column(modifier = Modifier.padding(11.dp), verticalArrangement = Arrangement.spacedBy(5.dp)) {
                                Text("📅 ${wk.weekLabel.ifBlank { wk.weekKey }}", color = c.primaryDark, fontSize = 13.sp, fontWeight = FontWeight.ExtraBold)
                                wk.rows.take(20).forEach { row ->
                                    HorizontalDivider(color = c.border.copy(alpha = 0.6f))
                                    Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                                        Text(row.hoTen, color = c.title, fontSize = 11.5.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis, modifier = Modifier.width(126.dp))
                                        Text(
                                            text = row.days.take(7).joinToString(" · ") { it.caLabel.ifBlank { "-" } },
                                            color = c.text,
                                            fontSize = 10.sp,
                                            modifier = Modifier.weight(1f),
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ==================== TAB 2: KIỂM SOÁT CHECK-IN ====================
            else -> LazyColumn(
                modifier = Modifier.fillMaxSize(),
                contentPadding = PaddingValues(10.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                item {
                    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        MapKpiBox("TỔNG CHECK-IN", "${checkins.size}", c.primary, Modifier.weight(1f))
                        MapKpiBox("ĐÚNG TUYẾN", "$okCheckins", c.success, Modifier.weight(1f))
                        MapKpiBox("CẦN KIỂM TRA", "${flaggedCheckins.size}", c.danger, Modifier.weight(1f))
                    }
                }

                item {
                    IosSegmentedControl(
                        labels = listOf("📸 Tất cả", "🚨 Cần kiểm tra", "📍 Có GPS"),
                        selectedIndex = checkinFilterIdx,
                        onSelect = { checkinFilterIdx = it },
                    )
                }

                val filteredCheckins = when (checkinFilterIdx) {
                    1 -> flaggedCheckins
                    2 -> validCoords.map { it.first }
                    else -> checkins
                }

                if (filteredCheckins.isEmpty()) {
                    item {
                        Surface(shape = RoundedCornerShape(10.dp), color = c.surface, border = BorderStroke(1.dp, c.border), modifier = Modifier.fillMaxWidth()) {
                            Text(
                                text = "Chưa có bản ghi check-in nào trong bộ lọc này.",
                                color = c.muted,
                                fontSize = 12.5.sp,
                                textAlign = TextAlign.Center,
                                modifier = Modifier.fillMaxWidth().padding(20.dp),
                            )
                        }
                    }
                } else {
                    items(filteredCheckins.take(150), key = { it.stableId }) { ci ->
                        val flagged = isFlaggedCheckin(ci)
                        val coords = extractLatLng(ci)
                        Surface(
                            shape = RoundedCornerShape(10.dp),
                            color = if (flagged) c.dangerBg else c.surface,
                            border = BorderStroke(0.9.dp, if (flagged) c.dangerBar.copy(alpha = 0.45f) else c.border),
                            modifier = Modifier.fillMaxWidth(),
                        ) {
                            Column(modifier = Modifier.padding(10.dp), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    Text(ci.hoTen.ifBlank { "Nhân viên" }, color = c.title, fontSize = 13.sp, fontWeight = FontWeight.ExtraBold, modifier = Modifier.weight(1f))
                                    StatusPill(
                                        text = if (flagged) "Kiểm tra" else "Hợp lệ",
                                        bg = if (flagged) c.dangerPill else c.successBg,
                                        fg = if (flagged) c.danger else c.success,
                                    )
                                }
                                Text("${ci.ngay} ${ci.thoiGian} • ${ci.tuyen.ifBlank { ci.boPhan }}", color = c.primaryDark, fontSize = 11.5.sp, fontWeight = FontWeight.Bold)
                                if (ci.diaDiem.isNotBlank()) Text("📍 ${ci.diaDiem}", color = c.text, fontSize = 11.5.sp)
                                if (ci.ghiChu.isNotBlank()) Text("Ghi chú: ${ci.ghiChu}", color = c.muted, fontSize = 11.sp)
                                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                    if (coords != null) {
                                        Text(
                                            text = "Mở Google Maps",
                                            color = c.primary,
                                            fontSize = 11.5.sp,
                                            fontWeight = FontWeight.ExtraBold,
                                            modifier = Modifier.clickable {
                                                val uri = Uri.parse("https://www.google.com/maps?q=${coords.first},${coords.second}")
                                                context.startActivity(Intent(Intent.ACTION_VIEW, uri))
                                            },
                                        )
                                    }
                                    if (ci.linkAnh.isNotBlank()) {
                                        Text(
                                            text = "Xem ảnh check-in",
                                            color = c.success,
                                            fontSize = 11.5.sp,
                                            fontWeight = FontWeight.ExtraBold,
                                            modifier = Modifier.clickable {
                                                context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(ci.linkAnh)))
                                            },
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

    if (showExcludeDialog) {
        CompetitorExcludeDialog(
            keywords = state.areaExcludedKeywords,
            excludedItems = state.areaExcludedItems,
            googlePlacesKey = state.areaGooglePlacesKey,
            onSaveGooglePlacesKey = onSaveGooglePlacesKey,
            onAddKeyword = onAddExcludeKeyword,
            onRemoveKeyword = onRemoveExcludeKeyword,
            onResetKeywords = onResetExcludeKeywords,
            onRestoreItem = onRestoreExcludedCompetitor,
            onDismiss = { showExcludeDialog = false },
        )
    }
}

@Composable
private fun PoiFilterChip(label: String, color: Color, selected: Boolean, onClick: () -> Unit) {
    Surface(
        shape = RoundedCornerShape(14.dp),
        color = if (selected) color else color.copy(alpha = 0.08f),
        border = BorderStroke(1.dp, if (selected) color else color.copy(alpha = 0.35f)),
        modifier = Modifier.clip(RoundedCornerShape(14.dp)).clickable(onClick = onClick),
    ) {
        Text(
            text = label,
            color = if (selected) Color.White else color,
            fontSize = 10.5.sp,
            fontWeight = FontWeight.Bold,
            maxLines = 1,
            modifier = Modifier.padding(horizontal = 9.dp, vertical = 5.dp),
        )
    }
}

@Composable
private fun CompetitorExcludeDialog(
    keywords: List<String>,
    excludedItems: List<DoiThuBiLoaiTru>,
    googlePlacesKey: String,
    onSaveGooglePlacesKey: (String) -> Unit,
    onAddKeyword: (String) -> Unit,
    onRemoveKeyword: (String) -> Unit,
    onResetKeywords: () -> Unit,
    onRestoreItem: (DoiThuBiLoaiTru) -> Unit,
    onDismiss: () -> Unit,
) {
    val c = LocalDmxColors.current
    var newKw by remember { mutableStateOf("") }
    var ggKey by remember(googlePlacesKey) { mutableStateOf(googlePlacesKey) }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("🚫 Bộ lọc đối thủ & Google Key", fontSize = 15.5.sp, fontWeight = FontWeight.ExtraBold) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text("Google Places API Key (tùy chọn — quét đầy đủ 100% đối thủ điện máy như iOS):", fontSize = 11.5.sp, fontWeight = FontWeight.Bold, color = c.subtext)
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                    OutlinedTextField(
                        value = ggKey,
                        onValueChange = { ggKey = it },
                        placeholder = { Text("AIzaSy...", fontSize = 11.5.sp) },
                        singleLine = true,
                        modifier = Modifier.weight(1f),
                    )
                    OutlinedButton(
                        onClick = { onSaveGooglePlacesKey(ggKey) },
                        shape = RoundedCornerShape(8.dp),
                        contentPadding = PaddingValues(horizontal = 9.dp, vertical = 9.dp),
                    ) {
                        Text("Lưu", fontSize = 11.5.sp, fontWeight = FontWeight.Bold)
                    }
                }
                HorizontalDivider()
                Text("Từ khóa tự động loại trừ (mặc định: điện cơ):", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = c.subtext)
                Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                    OutlinedTextField(
                        value = newKw,
                        onValueChange = { newKw = it },
                        placeholder = { Text("Ví dụ: sửa chữa, điện cơ", fontSize = 12.sp) },
                        singleLine = true,
                        modifier = Modifier.weight(1f),
                    )
                    Button(
                        onClick = {
                            onAddKeyword(newKw)
                            newKw = ""
                        },
                        shape = RoundedCornerShape(8.dp),
                        contentPadding = PaddingValues(horizontal = 10.dp, vertical = 10.dp),
                    ) {
                        Icon(Icons.Rounded.Add, contentDescription = "Thêm", modifier = Modifier.size(16.dp))
                    }
                }
                Row(
                    modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(5.dp),
                ) {
                    keywords.forEach { kw ->
                        Surface(shape = RoundedCornerShape(12.dp), color = c.dangerBg, border = BorderStroke(0.8.dp, c.dangerBar.copy(alpha = 0.4f))) {
                            Row(modifier = Modifier.padding(horizontal = 8.dp, vertical = 4.dp), verticalAlignment = Alignment.CenterVertically) {
                                Text(kw, color = c.danger, fontSize = 11.5.sp, fontWeight = FontWeight.Bold)
                                Spacer(Modifier.width(4.dp))
                                Icon(Icons.Rounded.Close, contentDescription = "Xóa", tint = c.danger, modifier = Modifier.size(13.dp).clickable { onRemoveKeyword(kw) })
                            }
                        }
                    }
                }
                TextButton(onClick = onResetKeywords, contentPadding = PaddingValues(0.dp)) {
                    Text("Khôi phục mặc định (\"điện cơ\")", fontSize = 11.5.sp)
                }

                if (excludedItems.isNotEmpty()) {
                    HorizontalDivider()
                    Text("Đối thủ đã loại trừ riêng (${excludedItems.size}):", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = c.subtext)
                    excludedItems.take(8).forEach { item ->
                        Row(modifier = Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                            Column(modifier = Modifier.weight(1f)) {
                                Text(item.ten, fontSize = 11.5.sp, fontWeight = FontWeight.Bold, color = c.title, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                Text(item.diaChi, fontSize = 10.sp, color = c.muted, maxLines = 1, overflow = TextOverflow.Ellipsis)
                            }
                            IconButton(onClick = { onRestoreItem(item) }, modifier = Modifier.size(28.dp)) {
                                Icon(Icons.Rounded.Restore, contentDescription = "Khôi phục", tint = c.primary, modifier = Modifier.size(16.dp))
                            }
                        }
                    }
                }
            }
        },
        confirmButton = {
            Button(onClick = onDismiss) { Text("Xong") }
        },
    )
}

@Composable
private fun MapKpiBox(label: String, value: String, color: Color, modifier: Modifier = Modifier) {
    val c = LocalDmxColors.current
    Surface(shape = RoundedCornerShape(10.dp), color = c.surface, border = BorderStroke(1.dp, c.border), modifier = modifier) {
        Column(modifier = Modifier.padding(vertical = 8.dp, horizontal = 6.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Text(label, color = c.muted, fontSize = 9.5.sp, fontWeight = FontWeight.Bold, maxLines = 1)
            Spacer(Modifier.height(2.dp))
            Text(value, color = color, fontSize = 18.sp, fontWeight = FontWeight.Black)
        }
    }
}

private fun parseHexColor(hex: String): Color {
    return runCatching { Color(android.graphics.Color.parseColor(hex)) }.getOrDefault(Color(0xFF2563EB))
}

private fun isFlaggedCheckin(ci: BanGhiCheckInDMX): Boolean {
    val note = (ci.ghiChu + " " + ci.diaDiem).lowercase()
    return note.contains("sai") || note.contains("ngoài") || note.contains("ngoai") || note.contains("lỗi") || note.contains("loi")
}

private fun extractLatLng(ci: BanGhiCheckInDMX): Pair<Double, Double>? {
    val la = ci.lat; val lo = ci.lng
    if (la != null && lo != null && la in 8.0..24.0 && lo in 102.0..110.5) return la to lo
    val rx = Regex("(-?\\d{1,2}\\.\\d+)\\s*,\\s*(-?\\d{2,3}\\.\\d+)")
    rx.find(ci.toaDo)?.let { m ->
        val a = m.groupValues[1].toDoubleOrNull()
        val b = m.groupValues[2].toDoubleOrNull()
        if (a != null && b != null && a in 8.0..24.0 && b in 102.0..110.5) return a to b
    }
    rx.find(ci.linkMaps)?.let { m ->
        val a = m.groupValues[1].toDoubleOrNull()
        val b = m.groupValues[2].toDoubleOrNull()
        if (a != null && b != null && a in 8.0..24.0 && b in 102.0..110.5) return a to b
    }
    return null
}

private fun buildAreaSlippyMapHtml(
    centers: List<DiaDiemSieuThiLuu>,
    radiusMeters: Double,
    pois: List<DiaDiemQuet>,
    checkins: List<Pair<BanGhiCheckInDMX, Pair<Double, Double>>>,
    satellite: Boolean,
    focusLat: Double,
    focusLng: Double,
): String {
    val centersArr = JSONArray()
    centers.forEach { st ->
        centersArr.put(
            JSONObject()
                .put("lat", st.viDo)
                .put("lng", st.kinhDo)
                .put("title", "📍 ${st.ten}")
                .put("sub", "Tâm siêu thị • BK ${AreaScanService.formatDistance(radiusMeters)}")
        )
    }

    val poisArr = JSONArray()
    pois.take(180).forEach { p ->
        val badge = when (p.loai) {
            LoaiDiaDiemQuet.DOI_THU -> "ĐT"
            LoaiDiaDiemQuet.HE_THONG_MWG -> "ĐMX"
            LoaiDiaDiemQuet.TRUONG_HOC -> "TH"
            LoaiDiaDiemQuet.CHO -> "C"
            LoaiDiaDiemQuet.KHAC -> "K"
        }
        poisArr.put(
            JSONObject()
                .put("lat", p.viDo)
                .put("lng", p.kinhDo)
                .put("title", p.ten)
                .put("sub", "${p.loai.tieuDe} • ${AreaScanService.formatDistance(p.khoangCachMet)} • ${p.diaChi}")
                .put("color", p.loai.mauHex)
                .put("badge", badge)
                .put("kind", p.loai.ma)
        )
    }

    val ciArr = JSONArray()
    checkins.take(120).forEach { (ci, coord) ->
        ciArr.put(
            JSONObject()
                .put("lat", coord.first)
                .put("lng", coord.second)
                .put("title", ci.hoTen)
                .put("sub", "Check-in ${ci.ngay} ${ci.thoiGian} • ${ci.tuyen.ifBlank { ci.diaDiem }}")
                .put("bad", isFlaggedCheckin(ci))
        )
    }

    val tileUrlTemplate = if (satellite) {
        "https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}"
    } else {
        "https://mt1.google.com/vt/lyrs=m&hl=vi&x={x}&y={y}&z={z}"
    }

    return """
        <!DOCTYPE html>
        <html>
        <head>
          <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no" />
          <style>
            * { box-sizing: border-box; -webkit-tap-highlight-color: transparent; }
            html, body { margin: 0; padding: 0; width: 100%; height: 100%; overflow: hidden; background: #E8EEF5; font-family: sans-serif; }
            #map { position: fixed; top: 0; left: 0; right: 0; bottom: 0; touch-action: none; overflow: hidden; background: #E8EEF5; }
            .tile { position: absolute; width: 256px; height: 256px; pointer-events: none; user-select: none; }
            .radius-circle { position: absolute; transform: translate(-50%, -50%); border-radius: 50%; border: 2px dashed rgba(22,89,232,0.85); background: rgba(22,89,232,0.12); pointer-events: none; z-index: 4; }
            .pin-center { position: absolute; transform: translate(-50%, -50%); width: 28px; height: 28px; border-radius: 50%; background: #1659E8; color: #fff; font-size: 10px; font-weight: 900; display: flex; align-items: center; justify-content: center; border: 3px solid #FFDD00; box-shadow: 0 3px 10px rgba(0,0,0,0.4); z-index: 20; cursor: pointer; }
            .pin-poi { position: absolute; transform: translate(-50%, -50%); min-width: 20px; height: 20px; padding: 0 4px; border-radius: 10px; color: #fff; font-size: 8.5px; font-weight: 900; display: flex; align-items: center; justify-content: center; border: 2px solid #fff; box-shadow: 0 2px 5px rgba(0,0,0,0.35); z-index: 12; cursor: pointer; }
            .pin-ci { position: absolute; transform: translate(-50%, -50%); width: 12px; height: 12px; border-radius: 50%; border: 2px solid #fff; box-shadow: 0 1px 4px rgba(0,0,0,0.35); z-index: 15; cursor: pointer; }
            .ctrl { position: fixed; right: 10px; bottom: 12px; display: flex; flex-direction: column; gap: 6px; z-index: 30; }
            .ctrl button { width: 36px; height: 36px; border-radius: 9px; border: 1px solid #CBD5E1; background: rgba(255,255,255,0.95); color: #0F172A; font-size: 18px; font-weight: bold; box-shadow: 0 2px 6px rgba(0,0,0,0.18); }
            #popup { position: fixed; left: 10px; right: 56px; bottom: 12px; background: rgba(255,255,255,0.96); border: 1px solid #CBD5E1; border-left: 4px solid #1659E8; border-radius: 9px; padding: 7px 10px; box-shadow: 0 3px 12px rgba(0,0,0,0.18); z-index: 25; font-size: 11px; color: #0F172A; }
            #popup b { font-size: 12px; color: #1E3A8A; display: block; margin-bottom: 1px; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
            .legend { position: fixed; top: 8px; left: 8px; background: rgba(255,255,255,0.92); border-radius: 8px; padding: 4px 7px; font-size: 9.5px; font-weight: 700; display: flex; gap: 6px; z-index: 25; box-shadow: 0 2px 6px rgba(0,0,0,0.12); color: #1E293B; }
            .dot { display: inline-block; width: 7px; height: 7px; border-radius: 50%; margin-right: 2px; vertical-align: middle; }
          </style>
        </head>
        <body>
          <div id="map"></div>
          <div class="legend">
            <span><i class="dot" style="background:#1659E8"></i>Tâm</span>
            <span><i class="dot" style="background:#DC2626"></i>Đối thủ</span>
            <span><i class="dot" style="background:#0D9488"></i>ĐMX</span>
            <span><i class="dot" style="background:#2563EB"></i>Trường</span>
            <span><i class="dot" style="background:#D97706"></i>Chợ</span>
          </div>
          <div class="ctrl">
            <button onclick="zoomBy(1)">+</button>
            <button onclick="zoomBy(-1)">−</button>
            <button onclick="recenter()" style="font-size:15px">⌖</button>
          </div>
          <div id="popup"><b>Khu vực siêu thị ĐMX</b>Bấm Quét để tìm đối thủ, ĐMX, trường &amp; chợ quanh tâm</div>
          <script>
            var tileTpl = '$tileUrlTemplate';
            var centerLat = $focusLat;
            var centerLng = $focusLng;
            var radiusMeters = $radiusMeters;
            var zoom = radiusMeters <= 1000 ? 15 : (radiusMeters <= 2500 ? 14 : 13);
            var centers = ${centersArr.toString().replace("</", "<\\/")};
            var pois = ${poisArr.toString().replace("</", "<\\/")};
            var cis = ${ciArr.toString().replace("</", "<\\/")};
            var mapEl = document.getElementById('map');
            var popup = document.getElementById('popup');

            function latLngToWorld(lat, lng, z) {
              var s = Math.pow(2, z) * 256;
              var x = (lng + 180) / 360 * s;
              var sinLat = Math.sin(lat * Math.PI / 180);
              var y = (0.5 - Math.log((1 + sinLat) / (1 - sinLat)) / (4 * Math.PI)) * s;
              return { x: x, y: y };
            }
            function worldToLatLng(x, y, z) {
              var s = Math.pow(2, z) * 256;
              var lng = x / s * 360 - 180;
              var n = Math.PI - 2 * Math.PI * y / s;
              var lat = 180 / Math.PI * Math.atan(0.5 * (Math.exp(n) - Math.exp(-n)));
              return { lat: lat, lng: lng };
            }
            function metersToPx(m, lat, z) {
              var mpp = 156543.03392 * Math.cos(lat * Math.PI / 180) / Math.pow(2, z);
              return m / mpp;
            }
            function showInfo(title, sub, borderColor) {
              popup.style.borderLeftColor = borderColor || '#1659E8';
              popup.textContent = '';
              var b = document.createElement('b');
              b.textContent = String(title || '');
              popup.appendChild(b);
              popup.appendChild(document.createTextNode(String(sub || '')));
            }
            function render() {
              var w = mapEl.clientWidth || window.innerWidth;
              var h = mapEl.clientHeight || window.innerHeight;
              var c = latLngToWorld(centerLat, centerLng, zoom);
              var startX = Math.floor((c.x - w / 2) / 256);
              var endX = Math.floor((c.x + w / 2) / 256);
              var startY = Math.floor((c.y - h / 2) / 256);
              var endY = Math.floor((c.y + h / 2) / 256);
              var maxT = Math.pow(2, zoom);
              mapEl.innerHTML = '';

              for (var tx = startX; tx <= endX; tx++) {
                for (var ty = startY; ty <= endY; ty++) {
                  if (ty < 0 || ty >= maxT) continue;
                  var wx = ((tx % maxT) + maxT) % maxT;
                  var img = document.createElement('img');
                  img.className = 'tile';
                  img.src = tileTpl.replace('{x}', wx).replace('{y}', ty).replace('{z}', zoom);
                  img.style.left = Math.round(tx * 256 - c.x + w / 2) + 'px';
                  img.style.top = Math.round(ty * 256 - c.y + h / 2) + 'px';
                  mapEl.appendChild(img);
                }
              }

              // Draw radius circles + store centers
              centers.forEach(function(st) {
                var pw = latLngToWorld(st.lat, st.lng, zoom);
                var sx = pw.x - c.x + w / 2;
                var sy = pw.y - c.y + h / 2;
                var rPx = metersToPx(radiusMeters, st.lat, zoom);
                if (rPx > 8 && rPx < 2500) {
                  var circ = document.createElement('div');
                  circ.className = 'radius-circle';
                  circ.style.left = sx + 'px';
                  circ.style.top = sy + 'px';
                  circ.style.width = (rPx * 2) + 'px';
                  circ.style.height = (rPx * 2) + 'px';
                  mapEl.appendChild(circ);
                }
                var el = document.createElement('div');
                el.className = 'pin-center';
                el.textContent = 'ST';
                el.style.left = sx + 'px';
                el.style.top = sy + 'px';
                el.onclick = function(e) { e.stopPropagation(); showInfo(st.title, st.sub, '#1659E8'); };
                mapEl.appendChild(el);
              });

              // Draw scanned POIs (Competitors, MWG, Schools, Markets, Others)
              pois.forEach(function(p) {
                var pw = latLngToWorld(p.lat, p.lng, zoom);
                var sx = pw.x - c.x + w / 2;
                var sy = pw.y - c.y + h / 2;
                if (sx < -40 || sx > w + 40 || sy < -40 || sy > h + 40) return;
                var el = document.createElement('div');
                el.className = 'pin-poi';
                el.style.background = p.color;
                el.textContent = p.badge;
                el.style.left = sx + 'px';
                el.style.top = sy + 'px';
                if (p.kind === 'doi_thu') { el.style.zIndex = 16; el.style.height = '22px'; }
                el.onclick = function(e) { e.stopPropagation(); showInfo(p.title, p.sub, p.color); };
                mapEl.appendChild(el);
              });

              // Draw check-ins
              cis.forEach(function(ci) {
                var pw = latLngToWorld(ci.lat, ci.lng, zoom);
                var sx = pw.x - c.x + w / 2;
                var sy = pw.y - c.y + h / 2;
                if (sx < -30 || sx > w + 30 || sy < -30 || sy > h + 30) return;
                var el = document.createElement('div');
                el.className = 'pin-ci';
                el.style.background = ci.bad ? '#991B1B' : '#16A34A';
                el.style.left = sx + 'px';
                el.style.top = sy + 'px';
                el.onclick = function(e) { e.stopPropagation(); showInfo(ci.title, ci.sub, ci.bad ? '#991B1B' : '#16A34A'); };
                mapEl.appendChild(el);
              });
            }
            function zoomBy(d) { zoom = Math.max(5, Math.min(19, zoom + d)); render(); }
            function recenter() { centerLat = $focusLat; centerLng = $focusLng; zoom = radiusMeters <= 1000 ? 15 : 14; render(); }

            var dragging = false, lx = 0, ly = 0;
            mapEl.addEventListener('touchstart', function(e) {
              if (e.touches.length === 1) { dragging = true; lx = e.touches[0].clientX; ly = e.touches[0].clientY; }
            }, { passive: true });
            mapEl.addEventListener('touchmove', function(e) {
              if (!dragging || e.touches.length !== 1) return;
              var dx = e.touches[0].clientX - lx;
              var dy = e.touches[0].clientY - ly;
              lx = e.touches[0].clientX; ly = e.touches[0].clientY;
              var c = latLngToWorld(centerLat, centerLng, zoom);
              var nc = worldToLatLng(c.x - dx, c.y - dy, zoom);
              centerLat = nc.lat; centerLng = nc.lng;
              render();
            }, { passive: true });
            mapEl.addEventListener('touchend', function() { dragging = false; });
            window.addEventListener('resize', render);
            if (pois.length > 0) {
              var dtCount = pois.filter(function(p){return p.kind==='doi_thu';}).length;
              showInfo('Đã quét ' + pois.length + ' địa điểm quanh tâm', 'Đối thủ: ' + dtCount + ' • Chạm ghim màu để xem chi tiết', '#DC2626');
            }
            render();
          </script>
        </body>
        </html>
    """.trimIndent()
}
