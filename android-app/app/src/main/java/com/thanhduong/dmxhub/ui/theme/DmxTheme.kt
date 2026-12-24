package com.thanhduong.dmxhub.ui.theme

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color

/**
 * Color tokens synced 1:1 with iOS ChuDeGiaoDien.swift (BangMauBCTD).
 * Supports both Giao diện Sáng (Light) and Giao diện Tối Neon (Deep Indigo #0c0f3a).
 */
@Immutable
data class DmxExtendedColors(
    val isDark: Boolean,
    val bg: Color,             // nenTrang
    val surface: Color,        // nenThe
    val surfaceSubtle: Color,  // nenThePhu
    val headerSubtle: Color,   // nenHeaderPhu
    val border: Color,         // vienThe
    val borderStrong: Color,   // vienDam
    val borderBlueLight: Color,// vienXanhNhat
    val primary: Color,        // xanhChuDao
    val primaryDark: Color,    // xanhChuDaoDam
    val menuBlue: Color,       // nenMenuToi
    val sidebarBg: Color,      // nenSidebarSang
    val sidebarActiveBg: Color,// nenSidebarChon
    val topBarBg: Color,       // White in Light, Deep Indigo gradient in Neon
    val accentYellow: Color,   // vangSang
    val accentYellowDark: Color,// vangChuDao
    val onYellow: Color,       // chuTrenNenVang
    val title: Color,          // chuTieuDe
    val text: Color,           // chuChinh
    val subtext: Color,        // chuPhu
    val muted: Color,          // chuMo
    val success: Color,        // xanhDatChu
    val successBar: Color,     // xanhDatVach
    val successBg: Color,      // xanhDatPill
    val warning: Color,        // vangKhaChu
    val warningBar: Color,     // vangKhaVach
    val warningBg: Color,      // vangKhaNenDong
    val warningPill: Color,    // vangKhaPill
    val danger: Color,         // doYeuChu
    val dangerBar: Color,      // doYeuVach
    val dangerBg: Color,       // doYeuNenDong
    val dangerPill: Color,     // doYeuPill
    val indigo: Color,         // indigoChuDao
    val indigoDark: Color,     // indigoDam
    val cyanBlue: Color,       // xanhBienChuDao
)

private val LightIosDmxColors = DmxExtendedColors(
    isDark = false,
    bg = Color(0xFFF5F7FC),
    surface = Color(0xFFFFFFFF),
    surfaceSubtle = Color(0xFFF7FAFF),
    headerSubtle = Color(0xFFEDF4FF),
    border = Color(0xFFDBE5F2),
    borderStrong = Color(0xFFC7D4E6),
    borderBlueLight = Color(0xFFBFD7FE),
    primary = Color(0xFF1D63EB),
    primaryDark = Color(0xFF1549B8),
    menuBlue = Color(0xFF2463EB),
    sidebarBg = Color(0xFFFFFFFF),
    sidebarActiveBg = Color(0xFFEAF2FF),
    topBarBg = Color(0xFFFFFFFF),
    accentYellow = Color(0xFFFFD914),
    accentYellowDark = Color(0xFFE5B400),
    onYellow = Color(0xFF111827),
    title = Color(0xFF0F172A),
    text = Color(0xFF1E293B),
    subtext = Color(0xFF475569),
    muted = Color(0xFF64748B),
    success = Color(0xFF15803D),
    successBar = Color(0xFF16A34A),
    successBg = Color(0xFFDCFCE7),
    warning = Color(0xFFB45309),
    warningBar = Color(0xFFF59E0B),
    warningBg = Color(0xFFFFFBEB),
    warningPill = Color(0xFFFEF3C7),
    danger = Color(0xFFDC2626),
    dangerBar = Color(0xFFEF4444),
    dangerBg = Color(0xFFFEF2F2),
    dangerPill = Color(0xFFFEE2E2),
    indigo = Color(0xFF4F46E5),
    indigoDark = Color(0xFF3730A3),
    cyanBlue = Color(0xFF0284C7),
)

private val DarkNeonIosDmxColors = DmxExtendedColors(
    isDark = true,
    bg = Color(0xFF0C0F3A),
    surface = Color(0xFF12164C),
    surfaceSubtle = Color(0xFF191E5E),
    headerSubtle = Color(0xFF1F256F),
    border = Color(0xFF2A317A),
    borderStrong = Color(0xFF333C8F),
    borderBlueLight = Color(0xFF3B46A3),
    primary = Color(0xFF7C3AED),
    primaryDark = Color(0xFF38BDF8),
    menuBlue = Color(0xFF2B206D),
    sidebarBg = Color(0xFF101444),
    sidebarActiveBg = Color(0xFF2B206D),
    topBarBg = Color(0xFF2B206D),
    accentYellow = Color(0xFFFFD914),
    accentYellowDark = Color(0xFFFACC15),
    onYellow = Color(0xFF0F172A),
    title = Color(0xFFF8FAFC),
    text = Color(0xFFE2E8F0),
    subtext = Color(0xFFCBD5E1),
    muted = Color(0xFF94A3B8),
    success = Color(0xFF4ADE80),
    successBar = Color(0xFF22C55E),
    successBg = Color(0xFF14352A),
    warning = Color(0xFFFBBF24),
    warningBar = Color(0xFFF59E0B),
    warningBg = Color(0xFF332614),
    warningPill = Color(0xFF423015),
    danger = Color(0xFFF87171),
    dangerBar = Color(0xFFEF4444),
    dangerBg = Color(0xFF3A1826),
    dangerPill = Color(0xFF4B1D2F),
    indigo = Color(0xFF7C3AED),
    indigoDark = Color(0xFF5B21B6),
    cyanBlue = Color(0xFF38BDF8),
)

val LocalDmxColors = staticCompositionLocalOf { LightIosDmxColors }

@Composable
fun DmxTheme(
    darkNeon: Boolean = false,
    content: @Composable () -> Unit,
) {
    val ext = if (darkNeon) DarkNeonIosDmxColors else LightIosDmxColors
    val m3Scheme = if (darkNeon) {
        darkColorScheme(
            primary = ext.primary,
            onPrimary = Color.White,
            secondary = ext.cyanBlue,
            background = ext.bg,
            surface = ext.surface,
            surfaceVariant = ext.surfaceSubtle,
            onBackground = ext.text,
            onSurface = ext.text,
            outline = ext.border,
        )
    } else {
        lightColorScheme(
            primary = ext.primary,
            onPrimary = Color.White,
            secondary = ext.accentYellow,
            background = ext.bg,
            surface = ext.surface,
            surfaceVariant = ext.surfaceSubtle,
            onBackground = ext.text,
            onSurface = ext.text,
            outline = ext.border,
        )
    }

    CompositionLocalProvider(LocalDmxColors provides ext) {
        MaterialTheme(
            colorScheme = m3Scheme,
            content = content,
        )
    }
}

data class GroupPalette(
    val header: Color,
    val rowBgLight: Color,
    val barFillLight: Color,
    val titleLight: Color,
    val rowBgDark: Color,
    val barFillDark: Color,
)

fun groupPalette(maMau: String): GroupPalette = when (maMau) {
    "vang_cam" -> GroupPalette(
        header = Color(0xFFC2590A),
        rowBgLight = Color(0xFFFFF8EE),
        barFillLight = Color(0xFFFDE2BA),
        titleLight = Color(0xFF7C2D12),
        rowBgDark = Color(0xFF201A3E),
        barFillDark = Color(0xFF5C3414),
    )
    "xanh_la" -> GroupPalette(
        header = Color(0xFF157347),
        rowBgLight = Color(0xFFF0FDF4),
        barFillLight = Color(0xFFBBF7D0),
        titleLight = Color(0xFF14532D),
        rowBgDark = Color(0xFF122645),
        barFillDark = Color(0xFF164E35),
    )
    "tim" -> GroupPalette(
        header = Color(0xFF6D28D9),
        rowBgLight = Color(0xFFF5F3FF),
        barFillLight = Color(0xFFDDD6FE),
        titleLight = Color(0xFF4C1D95),
        rowBgDark = Color(0xFF1D174D),
        barFillDark = Color(0xFF422380),
    )
    "do_san_ho" -> GroupPalette(
        header = Color(0xFFBE123C),
        rowBgLight = Color(0xFFFFF1F2),
        barFillLight = Color(0xFFFECDD3),
        titleLight = Color(0xFF881337),
        rowBgDark = Color(0xFF281542),
        barFillDark = Color(0xFF6B1A34),
    )
    "xanh_ngoc" -> GroupPalette(
        header = Color(0xFF0F766E),
        rowBgLight = Color(0xFFF0FDFA),
        barFillLight = Color(0xFF99F6E4),
        titleLight = Color(0xFF134E4A),
        rowBgDark = Color(0xFF112648),
        barFillDark = Color(0xFF14524E),
    )
    "xam" -> GroupPalette(
        header = Color(0xFF475569),
        rowBgLight = Color(0xFFF8FAFC),
        barFillLight = Color(0xFFE2E8F0),
        titleLight = Color(0xFF1E293B),
        rowBgDark = Color(0xFF171B4B),
        barFillDark = Color(0xFF2E366E),
    )
    else -> GroupPalette(
        header = Color(0xFF1D4ED8),
        rowBgLight = Color(0xFFF0F6FF),
        barFillLight = Color(0xFFBFDBFE),
        titleLight = Color(0xFF1E3A8A),
        rowBgDark = Color(0xFF131B4F),
        barFillDark = Color(0xFF1E3A8A),
    )
}

fun groupHeaderColor(maMau: String): Color = groupPalette(maMau).header
