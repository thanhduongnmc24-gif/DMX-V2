package com.thanhduong.dmxhub.domain

import com.thanhduong.dmxhub.data.model.CaiDatDMX
import com.thanhduong.dmxhub.data.model.DongThiDua
import com.thanhduong.dmxhub.data.model.DotEventNhanVien
import com.thanhduong.dmxhub.data.model.DuLieuNgayDMX
import com.thanhduong.dmxhub.data.model.NhomMonThiDua
import com.thanhduong.dmxhub.data.model.ThongTinDoanhThu
import com.thanhduong.dmxhub.data.model.extractDoubleValue
import java.text.DecimalFormat
import java.text.DecimalFormatSymbols
import java.text.Normalizer
import java.util.Calendar
import java.util.Locale
import kotlin.math.abs
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min

enum class CompSortMode(val label: String) {
    PCT_DESC("% HT Cao ↓"),
    PCT_ASC("% HT Thấp ↑"),
    GAP_DESC("Thiếu nhiều ↓"),
    NAME_AZ("Tên A → Z"),
}

enum class CompFilterMode(val label: String) {
    ALL("Tất cả"),
    PASSED("Đạt"),
    FAILED("Chưa đạt"),
}

enum class StaffSortMode(val label: String) {
    DT_DESC("DT QĐ Cao ↓"),
    PTTB_DESC("% Thi đua TB ↓"),
    MON_DESC("Số môn đạt ↓"),
    HEALTH_DESC("Điểm SK ↓"),
    NAME_AZ("Tên A → Z"),
}

data class TopBottomQuota(val topCount: Int, val bottomCount: Int)
data class RankBadge(val text: String, val isTop: Boolean)

data class RevenueOverview(
    val dtQD: Double,
    val targetQDGoc: Double,
    val targetQD: Double,
    val duKienQD: Double,
    val ptHTQD: Double,
    val ptDuKienQD: Double,
    val conThieuQD: Double,
    val vuotQD: Double,
    val dtThuc: Double,
    val targetThuc: Double,
    val duKienThuc: Double,
    val ptHTThuc: Double,
    val phanTramQuyDoi: Double,
    val phanTramTraGop: Double,
    val doanhThuTraGop: Double,
    val luotKhach: Double,
    val soBill: Double,
    val phanTramPVTC: Double,
    val tangGiamCungKy: Double,
    val coTangGiam: Boolean,
    val tb3Thang: Double,
    val soNgayDaQua: Int,
    val tongSoNgay: Int,
    val ptAdj: Double,
)

data class CompetitionRowUi(
    val idx: Int,
    val id: String,
    val key: String,
    val subjectKey: String,
    val tenNganhHangGoc: String,
    val tenNganhHang: String,
    val isQuantity: Boolean,
    val thucHien: Double,
    val target: Double,
    val phanTramHT: Double,
    val duKien: Double,
    val phanTramDuBao: Double,
    val chenhLech: Double,
    val conThieu: Double,
    val lkChenhLechGoc: Double?,
    val lkThuaThieuSauRT: Double?,
    val daDat: Boolean,
    val daDatDuBao: Boolean,
    val isStarred: Boolean,
    val isTracked: Boolean,
    val groupId: String,
) {
    val unitCode: String get() = if (isQuantity) "SL" else "DT"
}

data class CompetitionGroupSummary(
    val id: String,
    val ten: String,
    val maMau: String,
    val members: List<CompetitionRowUi>,
    val soDat: Int,
    val tongMon: Int,
    val avgPct: Double,
)

data class CompetitionBoardResult(
    val rows: List<CompetitionRowUi>,
    val rawCount: Int,
    val tongMonCoTarget: Int,
    val soMonDat: Int,
    val soMonChuaDat: Int,
    val tbPhanTram: Double,
    val groups: List<CompetitionGroupSummary>,
)

data class EmployeeSubjectDetail(
    val khoaMon: String,
    val tenMon: String,
    val isQuantity: Boolean,
    val thucHienMonST: Double,
    val thucHien: Double,
    val targetCaNhan: Double,
    val phanTramHT: Double,
    val daDat: Boolean,
    val duocGiao: Boolean,
)

data class EmployeeRankRow(
    val rank: Int,
    val medalText: String,
    val maKey: String,
    val maNV: String,
    val hoTen: String,
    val dtQD: Double,
    val soLuong: Double,
    val dtVay: Double,
    val gioCongTaiST: Double,
    val gioCongHoTro: Double,
    val soMonDat: Int,
    val tongMonGiao: Int,
    val phanTramHTTB: Double,
    val phanTramHTDT: Double?,
    val phanTramTiTrong: Double,
    val diemSucKhoe: Double,
    val isTop: Boolean,
    val isBottom: Boolean,
    val badgeDT: RankBadge?,
    val badgeTB: RankBadge?,
    val chiTietMon: List<EmployeeSubjectDetail>,
)

data class EmployeeRankingResult(
    val rows: List<EmployeeRankRow>,
    val totalStaff: Int,
    val tongDTQD: Double,
    val tongSL: Double,
    val tongGioST: Double,
    val tongGioHT: Double,
    val targetMoiNV: Double,
    val tbHT: Double,
    val tbSucKhoe: Double,
    val soNVKhoe: Int,
    val soNVTrungBinh: Int,
    val soNVYeu: Int,
    val quota: TopBottomQuota,
)

data class SubjectStaffRow(
    val rank: Int,
    val medalText: String,
    val maNV: String,
    val hoTen: String,
    val thucHien: Double,
    val targetCaNhan: Double,
    val chenhLech: Double,
    val conThieu: Double,
    val phanTramHT: Double,
    val tyTrongDongGop: Double,
    val daDat: Boolean,
    val duocGiao: Boolean,
    val isTop: Boolean,
    val isBottom: Boolean,
)

data class SubjectStaffBreakdown(
    val subject: CompetitionRowUi,
    val totalStaff: Int,
    val soNguoiChia: Int,
    val soNVDat: Int,
    val targetMoiNV: Double,
    val tongThucHienNV: Double,
    val rows: List<SubjectStaffRow>,
)

data class EventDayMeta(
    val ymd: String,
    val shortLabel: String,
    val weekdayLabel: String,
)

data class EventStaffRow(
    val rank: Int,
    val medalText: String,
    val maKey: String,
    val maNV: String,
    val hoTen: String,
    val doanhThuTheoNgay: Map<String, Double>,
    val tongDoanhThu: Double,
    val soNgayCoSo: Int,
    val targetEvent: Double,
    val phanTramHT: Double,
    val conThieu: Double,
    val daDat: Boolean,
    val trungBinhCanMoiNgay: Double,
    val isTop: Boolean,
    val isBottom: Boolean,
)

data class EventReportResult(
    val event: DotEventNhanVien,
    val cacNgayCoSo: List<EventDayMeta>,
    val tongSoNgayEvent: Int,
    val soNgayConLai: Int,
    val daKetThuc: Boolean,
    val tongDoanhThuSieuThi: Double,
    val tongTargetSieuThi: Double,
    val phanTramHTTong: Double,
    val soNVDat: Int,
    val rows: List<EventStaffRow>,
)

/**
 * Pure Kotlin domain calculation engine synced 100% with iOS KhoDuLieu & Web dmx-hub-core.js.
 * No Android framework dependencies -> fully unit-testable on JVM.
 */
object DmxCalculator {

    private val vnSymbols = DecimalFormatSymbols(Locale.forLanguageTag("vi-VN")).apply {
        groupingSeparator = '.'
        decimalSeparator = ','
    }

    fun fmtNum(value: Double, maxDecimals: Int = 2): String {
        val safe = if (value.isFinite()) value else 0.0
        val pattern = if (maxDecimals <= 0) {
            "#,##0"
        } else {
            "#,##0." + "#".repeat(maxDecimals)
        }
        val df = DecimalFormat(pattern, vnSymbols)
        return df.format(safe)
    }

    fun fmtPct(value: Double, maxDecimals: Int = 2): String = "${fmtNum(value, maxDecimals)}%"

    fun normalizeMaNV(raw: String?): String =
        (raw ?: "")
            .trim()
            .uppercase(Locale.ROOT)
            .replace(Regex("^ID\\s*:\\s*", RegexOption.IGNORE_CASE), "")
            .replace(Regex("[^A-Z0-9._-]"), "")

    fun normalizeKey(raw: String?): String {
        val s = Normalizer.normalize(raw ?: "", Normalizer.Form.NFD)
            .replace(Regex("\\p{InCombiningDiacriticalMarks}+"), "")
            .replace("đ", "d")
            .replace("Đ", "D")
            .lowercase(Locale.ROOT)
        return s.replace(Regex("[^a-z0-9]"), "")
    }

    fun normalizeSubjectKey(raw: String?): String {
        var s = Normalizer.normalize(raw ?: "", Normalizer.Form.NFD)
            .replace(Regex("\\p{InCombiningDiacriticalMarks}+"), "")
            .replace("đ", "d")
            .replace("Đ", "D")
            .lowercase(Locale.ROOT)
            .trim()
        s = s.replace(
            Regex("^\\s*\\[?\\s*(?:thang|thg|t)\\s*0?(?:1[0-2]|[1-9])(?:\\s*/\\s*\\d{2,4})?\\s*\\]?\\s*[-–—:|./]?\\s*", RegexOption.IGNORE_CASE),
            ""
        )
        s = s.replace(Regex("\\b(?:thang|thg|t)\\s*0?(?:1[0-2]|[1-9])\\b", RegexOption.IGNORE_CASE), " ")
        return s.replace(Regex("[^a-z0-9]"), "")
    }

    fun stripMonthPrefix(raw: String?): String =
        (raw ?: "")
            .replace(Regex("^[★⭐+\\s]+"), "")
            .replace(Regex("^t\\d{1,2}\\s*[-–—:.\\s]+", RegexOption.IGNORE_CASE), "")
            .replace(Regex("\\s*\\((?:DT|SL)\\)\\s*$", RegexOption.IGNORE_CASE), "")
            .trim()

    fun stripFilterPhrases(name: String?, filterWords: List<String>): String {
        var out = (name ?: "").trim()
        if (filterWords.isEmpty()) return out
        for (w in filterWords) {
            val cleanW = w.trim()
            if (cleanW.isEmpty()) continue
            out = out.replace(Regex(Regex.escape(cleanW), RegexOption.IGNORE_CASE), " ")
        }
        return out
            .replace(Regex("\\s{2,}"), " ")
            .replace(Regex("^[\\s\\-–•:]+|[\\s\\-–•:]+$"), "")
            .trim()
            .ifEmpty { (name ?: "").trim() }
    }

    fun suggestDefaultGroupId(ten: String?): String {
        val s = Normalizer.normalize(ten ?: "", Normalizer.Form.NFD)
            .replace(Regex("\\p{InCombiningDiacriticalMarks}+"), "")
            .replace("đ", "d")
            .replace("Đ", "D")
            .lowercase(Locale.ROOT)

        val dv = listOf(
            "bao hiem", "sim", "vas", "vay tien", "mo the", "tra cham", "tra gop",
            "vi tra sau", "home credit", "fe credit", "hd saison", "thu ho",
            "dich vu", "tai chinh", "bao hanh",
        )
        if (dv.any { s.contains(it) }) return "nhom_dv"

        val ict = listOf(
            "laptop", "dien thoai", "smartphone", "vivo", "realme", "iphone",
            "oppo", "xiaomi", "redmi", "dong ho", "smartwatch", "tablet",
            "may tinh bang", "loa", "phu kien", "tai nghe", "sac ", "cap ",
            "chuot", "ban phim", "may in", "man hinh may tinh", "ict",
        )
        if (ict.any { s.contains(it) }) return "nhom_ict"

        val ce = listOf(
            "den nlmt", "nang luong mat troi", "hut bui", "loc kk", "loc khong khi",
            "hut am", "tao am", "tu lanh", "tu dong", "tu mat", "may loc nuoc",
            "loc nuoc", "ce samsung", "dien tu", "tivi", "tv ", "may lanh",
            "dieu hoa", "may giat", "may say", "may rua chen", "gia dung",
            "noi ", "bep ", "quat", "ban ui", "may nuoc nong", "lo vi song",
            "dien may", "ce ",
        )
        if (ce.any { s.contains(it) }) return "nhom_ce"
        return ""
    }

    fun getTopBottomQuota(totalCount: Int): TopBottomQuota {
        val n = max(0, totalCount)
        if (n <= 0) return TopBottomQuota(0, 0)
        if (n == 1) return TopBottomQuota(1, 0)
        val k = when {
            n <= 5 -> 1
            n <= 7 -> 2
            else -> 3
        }
        return TopBottomQuota(k, k)
    }

    fun getMedalOrRank(rank: Int, topCount: Int = 3): String {
        if (topCount > 0 && rank in 1..topCount) {
            return when (rank) {
                1 -> "🥇"
                2 -> "🥈"
                3 -> "🥉"
                else -> rank.toString()
            }
        }
        return rank.toString()
    }

    fun getColumnBadge(rankNum: Int, totalCount: Int): RankBadge? {
        if (rankNum < 1 || totalCount <= 0) return null
        val quota = getTopBottomQuota(totalCount)
        if (quota.topCount > 0 && rankNum <= quota.topCount) {
            return RankBadge("TOP $rankNum", true)
        }
        if (quota.bottomCount > 0 && rankNum > totalCount - quota.bottomCount) {
            return RankBadge("BOTTOM", false)
        }
        return null
    }

    fun monthForecastFactor(dateYmd: String, rev: ThongTinDoanhThu?): Double {
        val daQua = rev?.soNgayDaQua ?: 0
        val tongNgay = rev?.tongSoNgay ?: 0
        if (daQua > 0 && tongNgay >= daQua) {
            return tongNgay.toDouble() / daQua.toDouble()
        }
        val m = Regex("^(\\d{4})-(\\d{2})-(\\d{2})$").find(dateYmd)
        if (m != null) {
            val y = m.groupValues[1].toInt()
            val mo = m.groupValues[2].toInt()
            val d = max(1, m.groupValues[3].toInt())
            val cal = Calendar.getInstance().apply {
                set(Calendar.YEAR, y)
                set(Calendar.MONTH, mo - 1)
                set(Calendar.DAY_OF_MONTH, 1)
            }
            val daysInMonth = cal.getActualMaximum(Calendar.DAY_OF_MONTH)
            return daysInMonth.toDouble() / d.toDouble()
        }
        return 1.0
    }

    fun computeRevenueOverview(
        day: DuLieuNgayDMX?,
        settings: CaiDatDMX?,
        dateYmd: String,
        realtime: Boolean = false,
    ): RevenueOverview {
        val rev = (if (realtime) day?.doanhThuRealtime else day?.doanhThu) ?: ThongTinDoanhThu()
        val rawAdj = if (realtime) settings?.phanTramTargetRealtime else settings?.phanTramTargetLuyKe
        val ptAdj = if (rawAdj != null && rawAdj > 0) rawAdj.coerceIn(50.0, 200.0) else 100.0
        val factor = monthForecastFactor(dateYmd, day?.doanhThu)

        val dtQD = rev.doanhThuQuyDoi
        val targetQDGoc = rev.targetQuyDoi
        val targetQD = targetQDGoc * (ptAdj / 100.0)
        val duKienQD = when {
            rev.duKienQuyDoi > 0 -> rev.duKienQuyDoi
            realtime -> dtQD
            else -> dtQD * factor
        }
        val ptHTQD = if (targetQD > 0.0001) (dtQD / targetQD) * 100.0 else rev.phanTramHTQuyDoi
        val ptDuKienQD = when {
            !realtime && abs(ptAdj - 100.0) < 0.001 && rev.phanTramHTQuyDoi > 0 -> rev.phanTramHTQuyDoi
            targetQD > 0.0001 -> (duKienQD / targetQD) * 100.0
            else -> ptHTQD
        }

        val dtThuc = rev.doanhThuThuc
        val targetThuc = rev.targetThuc * (ptAdj / 100.0)
        val duKienThuc = when {
            rev.duKienThuc > 0 -> rev.duKienThuc
            realtime -> dtThuc
            else -> dtThuc * factor
        }
        val ptHTThuc = if (targetThuc > 0.0001) (dtThuc / targetThuc) * 100.0 else rev.phanTramHTThuc
        val phanTramQuyDoi = if (dtThuc > 0.0001 && dtQD > 0.0001) {
            ((dtQD - dtThuc) / dtThuc) * 100.0
        } else 0.0

        return RevenueOverview(
            dtQD = dtQD,
            targetQDGoc = targetQDGoc,
            targetQD = targetQD,
            duKienQD = duKienQD,
            ptHTQD = ptHTQD,
            ptDuKienQD = ptDuKienQD,
            conThieuQD = max(0.0, targetQD - dtQD),
            vuotQD = max(0.0, dtQD - targetQD),
            dtThuc = dtThuc,
            targetThuc = targetThuc,
            duKienThuc = duKienThuc,
            ptHTThuc = ptHTThuc,
            phanTramQuyDoi = phanTramQuyDoi,
            phanTramTraGop = rev.phanTramTraGop,
            doanhThuTraGop = rev.doanhThuTraGop,
            luotKhach = rev.luotKhach,
            soBill = rev.soBill,
            phanTramPVTC = rev.phanTramPVTC,
            tangGiamCungKy = rev.tangGiamCungKy,
            coTangGiam = rev.coTangGiam || abs(rev.tangGiamCungKy) > 0.0001,
            tb3Thang = rev.tb3Thang,
            soNgayDaQua = rev.soNgayDaQua,
            tongSoNgay = rev.tongSoNgay,
            ptAdj = ptAdj,
        )
    }

    fun computeCompetitionBoard(
        day: DuLieuNgayDMX?,
        settings: CaiDatDMX?,
        dateYmd: String,
        realtime: Boolean = false,
        sortMode: CompSortMode = CompSortMode.PCT_DESC,
        onlyTracked: Boolean = false,
    ): CompetitionBoardResult {
        val rawList = if (realtime) day?.danhSachThiDuaRealtime.orEmpty() else day?.danhSachThiDua.orEmpty()
        val filterWords = settings?.danhSachCumTuLocBo.orEmpty()

        val starSet = buildSet {
            settings?.monThiDuaDanhDauSao.orEmpty().forEach { s ->
                normalizeKey(s).takeIf { it.isNotEmpty() }?.let(::add)
                normalizeSubjectKey(s).takeIf { it.isNotEmpty() }?.let(::add)
            }
        }

        val trackedRaw = if (realtime) {
            settings?.monThiDuaTheoDoiRealtime.orEmpty()
        } else {
            settings?.monThiDuaTheoDoiLuyKe.orEmpty()
        }
        val trackedSet = buildSet {
            trackedRaw.forEach { t ->
                normalizeKey(t).takeIf { it.isNotEmpty() }?.let(::add)
                normalizeSubjectKey(t).takeIf { it.isNotEmpty() }?.let(::add)
            }
        }

        val groupLookup = buildMap {
            settings?.phanNhomMonThiDua.orEmpty().forEach { (gk, gv) ->
                val gid = gv.trim()
                if (gid.isNotEmpty()) {
                    normalizeKey(gk).takeIf { it.isNotEmpty() }?.let { put(it, gid) }
                    normalizeSubjectKey(gk).takeIf { it.isNotEmpty() }?.let { put(it, gid) }
                }
            }
        }

        val groupsDef = settings?.nhomMonThiDua?.takeIf { it.isNotEmpty() } ?: NhomMonThiDua.DEFAULT_GROUPS
        val validGroupIds = groupsDef.map { it.id }.toSet()
        val factor = monthForecastFactor(dateYmd, day?.doanhThu)

        // When viewing Realtime, map LuyKe chenhLech so we compute: lkThuaThieuSauRT = lkChenhLech + rtThucHien
        val lkByKey = mutableMapOf<String, Double>()
        if (realtime) {
            day?.danhSachThiDua.orEmpty().forEach { lk ->
                val lkGoc = lk.tenNganhHangGoc.ifBlank { lk.tenNganhHang }.trim()
                val lkTargetGoc = lk.targetGoc?.takeIf { it > 0 } ?: lk.target
                val lkPtDC = lk.phanTramDieuChinhTarget?.takeIf { it in 50.0..200.0 } ?: 100.0
                val lkTarget = if (lk.target > 0) lk.target else lkTargetGoc * (lkPtDC / 100.0)
                val diff = lk.thucHien - lkTarget
                normalizeSubjectKey(lkGoc).takeIf { it.isNotEmpty() }?.let { lkByKey[it] = diff }
                normalizeKey(lkGoc).takeIf { it.isNotEmpty() }?.let { lkByKey[it] = diff }
            }
        }

        val allRows = rawList.mapIndexed { idx, item ->
            val goc = item.tenNganhHangGoc.ifBlank { item.tenNganhHang }.trim()
            val tenHienThi = stripFilterPhrases(goc.ifBlank { item.tenNganhHang }, filterWords)
            val key = normalizeKey(goc.ifBlank { tenHienThi })
            val subjectKey = normalizeSubjectKey(goc.ifBlank { tenHienThi }).ifEmpty { key }
            val dispKey = normalizeSubjectKey(tenHienThi).ifEmpty { normalizeKey(tenHienThi) }

            val targetGoc = item.targetGoc?.takeIf { it > 0 } ?: item.target
            val ptDC = item.phanTramDieuChinhTarget?.takeIf { it in 50.0..200.0 } ?: 100.0
            val target = if (item.target > 0) item.target else targetGoc * (ptDC / 100.0)
            val thucHien = item.thucHien
            val phanTramHT = if (target > 0.0001) {
                (thucHien / target) * 100.0
            } else {
                item.phanTramHTGoc ?: 0.0
            }
            val phanTramDuBao = when {
                realtime -> phanTramHT
                (item.phanTramDuBaoGoc ?: 0.0) > 0.0001 -> item.phanTramDuBaoGoc!!
                else -> phanTramHT * factor
            }
            val duKien = when {
                realtime -> thucHien
                (item.duKienGoc ?: 0.0) > 0.0001 -> item.duKienGoc!!
                target > 0.0001 -> (target * phanTramDuBao) / 100.0
                else -> thucHien * factor
            }

            var groupId = groupLookup[subjectKey]
                ?: groupLookup[key]
                ?: groupLookup[dispKey]
                ?: settings?.phanNhomMonThiDua?.get(goc)
                ?: ""
            if (groupId.isEmpty() || groupId !in validGroupIds) {
                val suggested = suggestDefaultGroupId(tenHienThi.ifBlank { goc })
                groupId = if (suggested in validGroupIds) suggested else ""
            }

            val isStarred = subjectKey in starSet || key in starSet || dispKey in starSet || normalizeKey(tenHienThi) in starSet
            val isTracked = trackedSet.isEmpty() || subjectKey in trackedSet || key in trackedSet || dispKey in trackedSet
            val lkDiff = if (realtime) lkByKey[subjectKey] ?: lkByKey[key] ?: lkByKey[dispKey] else null
            val lkSauRT = lkDiff?.let { it + thucHien }

            CompetitionRowUi(
                idx = idx,
                id = item.id.ifBlank { "mon-$idx" },
                key = key,
                subjectKey = subjectKey,
                tenNganhHangGoc = goc.ifBlank { tenHienThi },
                tenNganhHang = tenHienThi,
                isQuantity = item.isQuantity,
                thucHien = thucHien,
                target = target,
                phanTramHT = phanTramHT,
                duKien = duKien,
                phanTramDuBao = phanTramDuBao,
                chenhLech = thucHien - target,
                conThieu = max(0.0, target - thucHien),
                lkChenhLechGoc = lkDiff,
                lkThuaThieuSauRT = lkSauRT,
                daDat = phanTramHT >= 99.995,
                daDatDuBao = phanTramDuBao >= 99.995,
                isStarred = isStarred,
                isTracked = isTracked,
                groupId = groupId,
            )
        }

        val rows = if (onlyTracked && trackedSet.isNotEmpty()) allRows.filter { it.isTracked } else allRows

        val sorted = rows.sortedWith { a, b ->
            if (a.isStarred != b.isStarred) return@sortedWith if (a.isStarred) -1 else 1
            val mA = if (realtime) a.phanTramHT else a.phanTramDuBao
            val mB = if (realtime) b.phanTramHT else b.phanTramDuBao
            when (sortMode) {
                CompSortMode.PCT_ASC -> mA.compareTo(mB)
                CompSortMode.NAME_AZ -> a.tenNganhHang.lowercase().compareTo(b.tenNganhHang.lowercase())
                CompSortMode.GAP_DESC -> b.conThieu.compareTo(a.conThieu)
                CompSortMode.PCT_DESC -> mB.compareTo(mA)
            }
        }

        val withTarget = rows.filter { it.target > 0.0001 }
        val soDat = withTarget.count { if (realtime) it.daDat else it.daDatDuBao }
        val tbHT = if (withTarget.isNotEmpty()) {
            withTarget.sumOf { min(200.0, if (realtime) it.phanTramHT else it.phanTramDuBao) } / withTarget.size
        } else 0.0

        val groupSummaries = groupsDef.map { g ->
            val members = sorted.filter { it.groupId == g.id }
            val memWithTg = members.filter { it.target > 0.0001 }
            val datCnt = memWithTg.count { if (realtime) it.daDat else it.daDatDuBao }
            val avgPct = if (memWithTg.isNotEmpty()) {
                memWithTg.sumOf { if (realtime) it.phanTramHT else it.phanTramDuBao } / memWithTg.size
            } else 0.0
            CompetitionGroupSummary(
                id = g.id,
                ten = g.ten.ifBlank { g.id },
                maMau = g.maMau.ifBlank { "xanh_duong" },
                members = members,
                soDat = datCnt,
                tongMon = memWithTg.size,
                avgPct = avgPct,
            )
        }

        return CompetitionBoardResult(
            rows = sorted,
            rawCount = allRows.size,
            tongMonCoTarget = withTarget.size,
            soMonDat = soDat,
            soMonChuaDat = max(0, withTarget.size - soDat),
            tbPhanTram = tbHT,
            groups = groupSummaries,
        )
    }

    private data class MutableStaff(
        val maKey: String,
        val maNV: String,
        var hoTen: String,
        var dtQD: Double = 0.0,
        var soLuong: Double = 0.0,
        var dtVay: Double = 0.0,
        var phanTramTiTrongGoc: Double = 0.0,
        var gioCongTaiST: Double = 0.0,
        var gioCongHoTro: Double = 0.0,
        var bestScore: Double = -1.0,
    )

    fun computeEmployeeRanking(
        day: DuLieuNgayDMX?,
        settings: CaiDatDMX?,
        realtime: Boolean = false,
        sortBy: StaffSortMode = StaffSortMode.DT_DESC,
    ): EmployeeRankingResult {
        val roster = settings?.danhSachNhanVien.orEmpty()
        val dtRaw = if (realtime) day?.doanhThuNhanVienRealtime.orEmpty() else day?.doanhThuNhanVien.orEmpty()
        val cacMon = (if (realtime) day?.danhSachThiDuaRealtime.orEmpty() else day?.danhSachThiDua.orEmpty())
            .filter { it.target > 0.0001 }
        val bangTDNV = if (realtime) day?.thiDuaNhanVienRealtime.orEmpty() else day?.thiDuaNhanVien.orEmpty()

        val hasOfficialRoster = roster.isNotEmpty()
        val nvMap = linkedMapOf<String, MutableStaff>()
        val nvByNormName = mutableMapOf<String, String>()

        for (q in roster) {
            val k = normalizeMaNV(q.maNV)
            if (k.isEmpty()) continue
            val entry = MutableStaff(maKey = k, maNV = q.maNV.trim().ifEmpty { k }, hoTen = q.hoTen.trim().ifEmpty { k })
            nvMap[k] = entry
            val nk = normalizeKey(entry.hoTen)
            if (nk.isNotEmpty()) nvByNormName[nk] = k
        }

        for (item in dtRaw) {
            val rawK = normalizeMaNV(item.maNV)
            var targetKey = if (rawK.isNotEmpty() && nvMap.containsKey(rawK)) rawK else ""
            if (targetKey.isEmpty() && hasOfficialRoster) {
                val nk = normalizeKey(item.hoTen)
                if (nk.isNotEmpty() && nvByNormName.containsKey(nk)) {
                    targetKey = nvByNormName[nk]!!
                }
            }
            if (hasOfficialRoster && targetKey.isEmpty()) continue
            val k = targetKey.ifEmpty { rawK }
            if (k.isEmpty()) continue

            val cur = nvMap.getOrPut(k) {
                MutableStaff(maKey = k, maNV = item.maNV.trim().ifEmpty { k }, hoTen = item.hoTen.trim().ifEmpty { k })
            }
            if (cur.hoTen.isBlank() || cur.hoTen == k) {
                cur.hoTen = item.hoTen.trim().ifEmpty { k }
            }

            val itemDT = item.doanhThuQD
            val itemSL = item.soLuong
            val itemVay = item.dtQDKhoanVay
            val itemTT = item.phanTramTiTrong ?: item.phanTramQuyDoi
            val itemGC = item.gioCongTaiST ?: item.gioCong
            val itemGCHT = item.gioCongHoTro
            val score = abs(itemDT) * 1000.0 + abs(itemSL) * 10.0 + abs(itemTT)

            if (score >= cur.bestScore) {
                cur.bestScore = score
                if (abs(itemDT) > 0.0001 || abs(cur.dtQD) < 0.0001) cur.dtQD = itemDT
                if (abs(itemSL) > 0.0001 || abs(cur.soLuong) < 0.0001) cur.soLuong = itemSL
                if (abs(itemVay) > 0.0001 || abs(cur.dtVay) < 0.0001) cur.dtVay = itemVay
                if (abs(itemTT) > 0.0001 || abs(cur.phanTramTiTrongGoc) < 0.0001) cur.phanTramTiTrongGoc = itemTT
            } else {
                if (abs(cur.dtQD) < 0.0001 && abs(itemDT) > 0.0001) cur.dtQD = itemDT
                if (abs(cur.soLuong) < 0.0001 && abs(itemSL) > 0.0001) cur.soLuong = itemSL
                if (abs(cur.dtVay) < 0.0001 && abs(itemVay) > 0.0001) cur.dtVay = itemVay
                if (abs(cur.phanTramTiTrongGoc) < 0.0001 && abs(itemTT) > 0.0001) cur.phanTramTiTrongGoc = itemTT
            }
            cur.gioCongTaiST = max(cur.gioCongTaiST, itemGC)
            cur.gioCongHoTro = max(cur.gioCongHoTro, itemGCHT)
        }

        val baseList = nvMap.values.toList()
        val totalStaff = baseList.size
        val tongDTDuong = baseList.sumOf { if (it.dtQD > 0) it.dtQD else 0.0 }
        val tongDTQD = baseList.sumOf { it.dtQD }

        val revST = (if (realtime) day?.doanhThuRealtime else day?.doanhThu) ?: ThongTinDoanhThu()
        val rawAdj = if (realtime) settings?.phanTramTargetRealtime else settings?.phanTramTargetLuyKe
        val ptAdj = if (rawAdj != null && rawAdj > 0) rawAdj.coerceIn(50.0, 200.0) else 100.0
        val targetST = (if (revST.targetQuyDoi > 0) revST.targetQuyDoi else revST.targetThuc) * (ptAdj / 100.0)
        val targetMoiNV = if (totalStaff > 0 && targetST > 0) targetST / totalStaff else 0.0

        val filterWords = settings?.danhSachCumTuLocBo.orEmpty()
        val bangEntries = bangTDNV.entries.map { (rawK, valueMap) ->
            Triple(
                normalizeKey(rawK),
                normalizeKey(stripMonthPrefix(rawK)),
                Pair(normalizeKey(stripFilterPhrases(rawK, filterWords)), valueMap)
            )
        }

        fun findMapForMon(mon: DongThiDua): Map<String, kotlinx.serialization.json.JsonElement>? {
            val goc = mon.tenNganhHangGoc.ifBlank { mon.tenNganhHang }.trim()
            val ten = mon.tenNganhHang.ifBlank { goc }.trim()
            val cands = setOf(
                normalizeKey(goc),
                normalizeKey(ten),
                normalizeKey(stripMonthPrefix(goc)),
                normalizeKey(stripMonthPrefix(ten)),
                normalizeKey(stripFilterPhrases(goc, filterWords)),
                normalizeKey(stripMonthPrefix(stripFilterPhrases(goc, filterWords))),
            ).filter { it.isNotEmpty() }.toSet()

            for ((kFull, kClean, pair) in bangEntries) {
                val (kLoc, mapVal) = pair
                if (kFull in cands || kClean in cands || kLoc in cands) return mapVal
            }
            for ((kFull, kClean, pair) in bangEntries) {
                val ek = kClean.ifEmpty { kFull }
                if (ek.length < 6) continue
                for (ck in cands) {
                    if (ck.length >= 6 && (ek.contains(ck) || ck.contains(ek))) return pair.second
                }
            }
            return null
        }

        fun readVal(mapMon: Map<String, kotlinx.serialization.json.JsonElement>?, nv: MutableStaff): Double {
            if (mapMon.isNullOrEmpty()) return 0.0
            val direct = mapMon[nv.maNV] ?: mapMon[nv.maKey] ?: mapMon[nv.maKey.lowercase(Locale.ROOT)]
            if (direct != null) return direct.extractDoubleValue()
            val found = mapMon.entries.firstOrNull { !it.key.startsWith("__") && normalizeMaNV(it.key) == nv.maKey }
            return found?.value.extractDoubleValue()
        }

        val chiaEntries = settings?.chiaTargetNganhHang.orEmpty().entries.map { (k, list) ->
            Triple(
                normalizeKey(k),
                normalizeKey(stripMonthPrefix(k)),
                list.map { normalizeMaNV(it) }.filter { it.isNotEmpty() }.toSet()
            )
        }

        fun findAssignedSet(mon: DongThiDua): Set<String>? {
            val goc = mon.tenNganhHangGoc.ifBlank { mon.tenNganhHang }.trim()
            val k1 = normalizeKey(goc)
            val k2 = normalizeKey(stripMonthPrefix(goc))
            return chiaEntries.firstOrNull { (e1, e2, set) ->
                set.isNotEmpty() && (e1 == k1 || e2 == k2 || e1 == k2)
            }?.third
        }

        data class Enriched(
            val staff: MutableStaff,
            val soMonDat: Int,
            val tongMonGiao: Int,
            val phanTramHTTB: Double,
            val phanTramHTDT: Double?,
            val phanTramTiTrong: Double,
            val diemSucKhoe: Double,
            val chiTietMon: List<EmployeeSubjectDetail>,
        )

        val enriched = baseList.map { nv ->
            var soMonDat = 0
            var tongPTMon = 0.0
            var tongMonDuocGiao = 0
            val chiTiet = mutableListOf<EmployeeSubjectDetail>()

            for (mon in cacMon) {
                val goc = mon.tenNganhHangGoc.ifBlank { mon.tenNganhHang }.trim()
                val keyNorm = normalizeKey(goc)
                val mapMon = findMapForMon(mon)
                val assignedSet = findAssignedSet(mon)
                val duocGiao = assignedSet == null || nv.maKey in assignedSet
                val soNguoiChia = assignedSet?.size ?: totalStaff
                val tgCaNhan = if (duocGiao && soNguoiChia > 0) mon.target / soNguoiChia else 0.0
                val thCaNhan = readVal(mapMon, nv)
                val ptMon = if (tgCaNhan > 0.0001) (thCaNhan / tgCaNhan) * 100.0 else 0.0
                if (duocGiao) {
                    tongMonDuocGiao++
                    if (ptMon >= 99.995) soMonDat++
                    tongPTMon += min(200.0, max(0.0, ptMon))
                }
                chiTiet += EmployeeSubjectDetail(
                    khoaMon = keyNorm,
                    tenMon = stripFilterPhrases(goc, filterWords),
                    isQuantity = mon.isQuantity,
                    thucHienMonST = mon.thucHien,
                    thucHien = thCaNhan,
                    targetCaNhan = tgCaNhan,
                    phanTramHT = ptMon,
                    daDat = duocGiao && ptMon >= 99.995,
                    duocGiao = duocGiao,
                )
            }

            val ptHTTB = if (tongMonDuocGiao > 0) tongPTMon / tongMonDuocGiao else 0.0
            val ptHTDT = if (targetMoiNV > 0.0001) (nv.dtQD / targetMoiNV) * 100.0 else null
            val ptTT = when {
                abs(nv.phanTramTiTrongGoc) > 0.001 -> nv.phanTramTiTrongGoc
                tongDTDuong > 0.0001 -> (nv.dtQD / tongDTDuong) * 100.0
                else -> 0.0
            }
            val diemSK = when {
                tongMonDuocGiao > 0 && ptHTDT != null -> ptHTDT * 0.55 + ptHTTB * 0.45
                ptHTDT != null -> ptHTDT
                else -> ptHTTB
            }

            Enriched(
                staff = nv,
                soMonDat = soMonDat,
                tongMonGiao = if (tongMonDuocGiao > 0) tongMonDuocGiao else cacMon.size,
                phanTramHTTB = ptHTTB,
                phanTramHTDT = ptHTDT,
                phanTramTiTrong = ptTT,
                diemSucKhoe = diemSK,
                chiTietMon = chiTiet.sortedByDescending { it.phanTramHT },
            )
        }

        val dtRankMap = enriched
            .sortedWith(compareByDescending<Enriched> { it.staff.dtQD }.thenBy { it.staff.hoTen })
            .mapIndexed { idx, e -> e.staff.maKey to (idx + 1) }
            .toMap()

        val tbRankMap = enriched
            .sortedWith(compareByDescending<Enriched> { it.phanTramHTTB }.thenByDescending { it.soMonDat })
            .mapIndexed { idx, e -> e.staff.maKey to (idx + 1) }
            .toMap()

        val sorted = when (sortBy) {
            StaffSortMode.PTTB_DESC -> enriched.sortedWith(compareByDescending<Enriched> { it.phanTramHTTB }.thenByDescending { it.staff.dtQD })
            StaffSortMode.MON_DESC -> enriched.sortedWith(compareByDescending<Enriched> { it.soMonDat }.thenByDescending { it.phanTramHTTB })
            StaffSortMode.HEALTH_DESC -> enriched.sortedWith(compareByDescending<Enriched> { it.diemSucKhoe }.thenByDescending { it.staff.dtQD })
            StaffSortMode.NAME_AZ -> enriched.sortedBy { it.staff.hoTen.lowercase() }
            StaffSortMode.DT_DESC -> enriched.sortedWith(compareByDescending<Enriched> { it.staff.dtQD }.thenByDescending { it.phanTramHTTB })
        }

        val quota = getTopBottomQuota(totalStaff)
        val rows = sorted.mapIndexed { idx, e ->
            val rank = idx + 1
            val isTop = quota.topCount > 0 && rank <= quota.topCount
            val isBottom = quota.bottomCount > 0 && rank > totalStaff - quota.bottomCount
            EmployeeRankRow(
                rank = rank,
                medalText = getMedalOrRank(rank, quota.topCount),
                maKey = e.staff.maKey,
                maNV = e.staff.maNV,
                hoTen = e.staff.hoTen,
                dtQD = e.staff.dtQD,
                soLuong = e.staff.soLuong,
                dtVay = e.staff.dtVay,
                gioCongTaiST = e.staff.gioCongTaiST,
                gioCongHoTro = e.staff.gioCongHoTro,
                soMonDat = e.soMonDat,
                tongMonGiao = e.tongMonGiao,
                phanTramHTTB = e.phanTramHTTB,
                phanTramHTDT = e.phanTramHTDT,
                phanTramTiTrong = e.phanTramTiTrong,
                diemSucKhoe = e.diemSucKhoe,
                isTop = isTop,
                isBottom = isBottom,
                badgeDT = getColumnBadge(dtRankMap[e.staff.maKey] ?: 0, totalStaff),
                badgeTB = getColumnBadge(tbRankMap[e.staff.maKey] ?: 0, totalStaff),
                chiTietMon = e.chiTietMon,
            )
        }

        val soKhoe = rows.count { it.diemSucKhoe >= 95.0 }
        val soTB = rows.count { it.diemSucKhoe >= 75.0 && it.diemSucKhoe < 95.0 }
        val soYeu = rows.count { it.diemSucKhoe < 75.0 }
        val tbHT = if (rows.isNotEmpty()) rows.sumOf { it.phanTramHTTB } / rows.size else 0.0
        val tbSK = if (rows.isNotEmpty()) rows.sumOf { it.diemSucKhoe } / rows.size else 0.0

        return EmployeeRankingResult(
            rows = rows,
            totalStaff = totalStaff,
            tongDTQD = tongDTQD,
            tongSL = baseList.sumOf { it.soLuong },
            tongGioST = baseList.sumOf { it.gioCongTaiST },
            tongGioHT = baseList.sumOf { it.gioCongHoTro },
            targetMoiNV = targetMoiNV,
            tbHT = tbHT,
            tbSucKhoe = tbSK,
            soNVKhoe = soKhoe,
            soNVTrungBinh = soTB,
            soNVYeu = soYeu,
            quota = quota,
        )
    }

    fun computeSubjectStaffBreakdown(
        subject: CompetitionRowUi,
        ranking: EmployeeRankingResult,
    ): SubjectStaffBreakdown {
        val rawRows = ranking.rows.map { nv ->
            val found = nv.chiTietMon.firstOrNull {
                it.khoaMon == subject.key ||
                    normalizeSubjectKey(it.tenMon) == subject.subjectKey ||
                    normalizeKey(it.tenMon) == subject.key
            }
            val th = found?.thucHien ?: 0.0
            val tg = found?.targetCaNhan ?: (if (ranking.totalStaff > 0) subject.target / ranking.totalStaff else 0.0)
            val duocGiao = found?.duocGiao ?: true
            val pt = if (tg > 0.0001) (th / tg) * 100.0 else 0.0
            Triple(nv, Pair(th, tg), Pair(pt, duocGiao))
        }

        val tongNV = rawRows.sumOf { it.second.first }
        val soNguoiChia = max(1, rawRows.count { it.third.second })
        val sorted = rawRows.sortedWith(
            compareByDescending<Triple<EmployeeRankRow, Pair<Double, Double>, Pair<Double, Boolean>>> { it.third.first }
                .thenByDescending { it.second.first }
                .thenBy { it.first.hoTen }
        )
        val quota = getTopBottomQuota(sorted.size)
        val rows = sorted.mapIndexed { idx, (nv, vals, meta) ->
            val rank = idx + 1
            val (th, tg) = vals
            val (pt, duocGiao) = meta
            SubjectStaffRow(
                rank = rank,
                medalText = getMedalOrRank(rank, quota.topCount),
                maNV = nv.maNV,
                hoTen = nv.hoTen,
                thucHien = th,
                targetCaNhan = tg,
                chenhLech = th - tg,
                conThieu = max(0.0, tg - th),
                phanTramHT = pt,
                tyTrongDongGop = if (tongNV > 0.0001) (th / tongNV) * 100.0 else 0.0,
                daDat = duocGiao && pt >= 99.995,
                duocGiao = duocGiao,
                isTop = quota.topCount > 0 && rank <= quota.topCount,
                isBottom = quota.bottomCount > 0 && rank > sorted.size - quota.bottomCount,
            )
        }

        return SubjectStaffBreakdown(
            subject = subject,
            totalStaff = ranking.totalStaff,
            soNguoiChia = soNguoiChia,
            soNVDat = rows.count { it.daDat },
            targetMoiNV = if (soNguoiChia > 0) subject.target / soNguoiChia else 0.0,
            tongThucHienNV = tongNV,
            rows = rows,
        )
    }

    private fun parseYmdToCalendar(ymd: String): Calendar? {
        val m = Regex("^(\\d{4})-(\\d{2})-(\\d{2})$").find(ymd.trim()) ?: return null
        val y = m.groupValues[1].toIntOrNull() ?: return null
        val mo = m.groupValues[2].toIntOrNull() ?: return null
        val d = m.groupValues[3].toIntOrNull() ?: return null
        return Calendar.getInstance().apply {
            set(Calendar.YEAR, y)
            set(Calendar.MONTH, mo - 1)
            set(Calendar.DAY_OF_MONTH, d)
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
    }

    fun listDatesInRange(startYmd: String, endYmd: String): List<EventDayMeta> {
        val c1 = parseYmdToCalendar(startYmd) ?: return emptyList()
        val c2 = parseYmdToCalendar(endYmd) ?: c1
        val start = if (c1.timeInMillis <= c2.timeInMillis) c1.clone() as Calendar else c2.clone() as Calendar
        val end = if (c1.timeInMillis <= c2.timeInMillis) c2 else c1

        val out = mutableListOf<EventDayMeta>()
        var guard = 0
        while (start.timeInMillis <= end.timeInMillis && guard < 366) {
            val y = start.get(Calendar.YEAR)
            val m = start.get(Calendar.MONTH) + 1
            val d = start.get(Calendar.DAY_OF_MONTH)
            val wd = start.get(Calendar.DAY_OF_WEEK)
            val thu = if (wd == Calendar.SUNDAY) "CN" else "T$wd"
            out += EventDayMeta(
                ymd = "%04d-%02d-%02d".format(Locale.US, y, m, d),
                shortLabel = "%02d/%02d".format(Locale.US, d, m),
                weekdayLabel = thu,
            )
            start.add(Calendar.DAY_OF_MONTH, 1)
            guard++
        }
        return out
    }

    /**
     * Exact Kotlin mirror of iOS KhoDuLieu.tongHopXepHangEvent(_:).
     * Sums Realtime staff DT QĐ across all dates in [ngayBatDau..ngayKetThuc].
     */
    fun computeEventRanking(
        event: DotEventNhanVien,
        allDays: Map<String, DuLieuNgayDMX>,
        settings: CaiDatDMX?,
        referenceYmd: String,
    ): EventReportResult {
        val allEventDates = listDatesInRange(event.ngayBatDau, event.ngayKetThuc)
        val roster = settings?.danhSachNhanVien.orEmpty()
            .sortedBy { it.hoTen.lowercase(Locale.ROOT) }

        val officialMap = linkedMapOf<String, Pair<String, String>>() // maKey -> (maNV, hoTen)
        val normNameToKey = mutableMapOf<String, String>()
        for (nv in roster) {
            val k = normalizeMaNV(nv.maNV)
            if (k.isEmpty()) continue
            val ma = nv.maNV.trim().ifEmpty { k }
            val name = nv.hoTen.trim().ifEmpty { ma }
            officialMap[k] = ma to name
            val nk = normalizeKey(name)
            if (nk.isNotEmpty()) normNameToKey[nk] = k
        }

        val extraStaff = linkedMapOf<String, Pair<String, String>>()
        val revenueByStaffDay = mutableMapOf<String, MutableMap<String, Double>>()
        val datesWithData = mutableSetOf<String>()

        for (dayMeta in allEventDates) {
            val dayData = allDays[dayMeta.ymd] ?: continue
            val rtList = dayData.doanhThuNhanVienRealtime
            if (rtList.isEmpty()) continue

            val dayMap = mutableMapOf<String, Double>()
            for (item in rtList) {
                val rawKey = normalizeMaNV(item.maNV)
                val targetKey = when {
                    rawKey.isNotEmpty() && officialMap.containsKey(rawKey) -> rawKey
                    else -> {
                        val nk = normalizeKey(item.hoTen)
                        if (nk.isNotEmpty() && normNameToKey.containsKey(nk)) {
                            normNameToKey[nk]!!
                        } else if (rawKey.isNotEmpty() && officialMap.isEmpty()) {
                            if (!extraStaff.containsKey(rawKey)) {
                                extraStaff[rawKey] = item.maNV.trim().ifEmpty { rawKey } to item.hoTen.trim().ifEmpty { rawKey }
                            }
                            rawKey
                        } else if (rawKey.isNotEmpty()) {
                            if (!extraStaff.containsKey(rawKey)) {
                                extraStaff[rawKey] = item.maNV.trim().ifEmpty { rawKey } to item.hoTen.trim().ifEmpty { rawKey }
                            }
                            rawKey
                        } else ""
                    }
                }
                if (targetKey.isEmpty()) continue
                val valDt = item.doanhThuQD
                val prev = dayMap[targetKey]
                if (prev == null || abs(valDt) > abs(prev)) {
                    dayMap[targetKey] = valDt
                }
            }

            var hasPositive = false
            for ((k, v) in dayMap) {
                revenueByStaffDay.getOrPut(k) { mutableMapOf() }[dayMeta.ymd] = v
                if (abs(v) > 0.0001) hasPositive = true
            }
            if (hasPositive) datesWithData += dayMeta.ymd
        }

        val cacNgayCoSo = allEventDates.filter { it.ymd in datesWithData }
        val tongSoNgay = max(1, allEventDates.size)

        val refCal = parseYmdToCalendar(referenceYmd)
        val startCal = parseYmdToCalendar(event.ngayBatDau)
        val endCal = parseYmdToCalendar(event.ngayKetThuc)
        val (soNgayConLai, daKetThuc) = if (refCal != null && startCal != null && endCal != null) {
            val bdMs = min(startCal.timeInMillis, endCal.timeInMillis)
            val ktMs = max(startCal.timeInMillis, endCal.timeInMillis)
            val nowMs = refCal.timeInMillis
            when {
                nowMs < bdMs -> tongSoNgay to false
                nowMs > ktMs -> 0 to true
                else -> {
                    val diffDays = max(1, (((ktMs - nowMs) / 86_400_000L).toInt() + 1))
                    val rem = if (referenceYmd in datesWithData && diffDays > 1) diffDays - 1 else diffDays
                    rem to false
                }
            }
        } else {
            max(0, tongSoNgay - cacNgayCoSo.size) to false
        }

        val allStaff = linkedMapOf<String, Pair<String, String>>().apply {
            putAll(officialMap)
            extraStaff.entries
                .sortedBy { it.value.second.lowercase(Locale.ROOT) }
                .forEach { if (!containsKey(it.key)) put(it.key, it.value) }
        }

        val staffCount = max(1, allStaff.size)
        val customTargetsNorm = event.targetTheoNhanVien.entries.associate { (k, v) -> normalizeMaNV(k) to v }

        fun targetFor(maKey: String, maNV: String): Double {
            val custom = event.targetTheoNhanVien[maNV] ?: customTargetsNorm[maKey]
            if (custom != null && custom > 0.0001) return custom
            if (event.targetDoanhThuNV > 0.0001) return event.targetDoanhThuNV
            if (event.targetTongEvent > 0.0001) return event.targetTongEvent / staffCount
            return 0.0
        }

        data class RawEventRow(
            val maKey: String,
            val maNV: String,
            val hoTen: String,
            val theoNgay: Map<String, Double>,
            val tongDT: Double,
            val soNgayCoSo: Int,
            val targetNV: Double,
        )

        var tongDTST = 0.0
        var sumTargetNV = 0.0
        val rawRows = allStaff.entries.map { (maKey, pair) ->
            val theoNgay = revenueByStaffDay[maKey].orEmpty()
            var tongNV = 0.0
            var soNgay = 0
            for (d in cacNgayCoSo) {
                val v = theoNgay[d.ymd]
                if (v != null) {
                    tongNV += v
                    if (abs(v) > 0.0001) soNgay++
                }
            }
            val tg = targetFor(maKey, pair.first)
            tongDTST += tongNV
            sumTargetNV += tg
            RawEventRow(maKey, pair.first, pair.second, theoNgay, tongNV, soNgay, tg)
        }.sortedWith(
            compareByDescending<RawEventRow> { it.tongDT }
                .thenBy { it.hoTen.lowercase(Locale.ROOT) }
        )

        val quota = getTopBottomQuota(rawRows.size)
        val rows = rawRows.mapIndexed { idx, r ->
            val rank = idx + 1
            val pt = if (r.targetNV > 0.0001) (r.tongDT / r.targetNV) * 100.0 else 0.0
            val thieu = max(0.0, r.targetNV - r.tongDT)
            val tbCan = if (soNgayConLai > 0 && thieu > 0) thieu / soNgayConLai else 0.0
            EventStaffRow(
                rank = rank,
                medalText = getMedalOrRank(rank, quota.topCount),
                maKey = r.maKey,
                maNV = r.maNV,
                hoTen = r.hoTen,
                doanhThuTheoNgay = r.theoNgay,
                tongDoanhThu = r.tongDT,
                soNgayCoSo = r.soNgayCoSo,
                targetEvent = r.targetNV,
                phanTramHT = pt,
                conThieu = thieu,
                daDat = r.targetNV > 0.0001 && pt >= 99.995,
                trungBinhCanMoiNgay = tbCan,
                isTop = quota.topCount > 0 && rank <= quota.topCount,
                isBottom = quota.bottomCount > 0 && rank > rawRows.size - quota.bottomCount,
            )
        }

        val tongTargetFinal = if (event.targetTongEvent > 0.0001) event.targetTongEvent else sumTargetNV
        val ptTong = if (tongTargetFinal > 0.0001) (tongDTST / tongTargetFinal) * 100.0 else 0.0

        return EventReportResult(
            event = event,
            cacNgayCoSo = cacNgayCoSo,
            tongSoNgayEvent = tongSoNgay,
            soNgayConLai = soNgayConLai,
            daKetThuc = daKetThuc,
            tongDoanhThuSieuThi = tongDTST,
            tongTargetSieuThi = tongTargetFinal,
            phanTramHTTong = ptTong,
            soNVDat = rows.count { it.daDat },
            rows = rows,
        )
    }
}
