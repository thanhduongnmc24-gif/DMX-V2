package com.thanhduong.dmxhub.domain

import com.thanhduong.dmxhub.data.model.DongSieuThiTinh
import com.thanhduong.dmxhub.data.model.DongThiDuaTinhRow
import com.thanhduong.dmxhub.data.model.DongVTBKenh
import com.thanhduong.dmxhub.data.model.DongVTBTinh
import com.thanhduong.dmxhub.data.model.DuLieuFileThiDuaTinh
import com.thanhduong.dmxhub.data.model.NhomThiDuaTinh
import java.text.Normalizer
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale
import kotlin.math.max
import kotlin.math.roundToInt

/**
 * Exact Kotlin port of iOS BoPhanTichExcelThiDuaTinh.swift:
 * Parses VTB (Table 1 Province + Table 2 Channel / auto-aggregate fallback),
 * Sieuthi / RT_DTHU / RTST (Store rankings), and Thidua (Subject groups per province).
 */
object ProvinceVtbParser {

    fun normalizeSearch(s: String?): String {
        val raw = s.orEmpty()
        val noAccent = Normalizer.normalize(raw, Normalizer.Form.NFD)
            .replace(Regex("\\p{InCombiningDiacriticalMarks}+"), "")
            .replace("đ", "d")
            .replace("Đ", "d")
            .lowercase(Locale.ROOT)
        return noAccent
            .replace("\n", " ")
            .replace("\r", " ")
            .trim()
            .replace(Regex("\\s+"), " ")
    }

    fun matchProvince(fileProvince: String, keyword: String): Boolean {
        val a = normalizeSearch(fileProvince)
        val b = normalizeSearch(keyword)
        if (a.isEmpty() || b.isEmpty()) return false
        return a == b || a.contains(b) || b.contains(a)
    }

    private fun parseNum(rawCell: String?): Double? {
        var raw = rawCell?.trim().orEmpty()
        if (raw.isEmpty() || raw.startsWith("#")) return null
        val isPct = raw.endsWith("%")
        if (isPct) raw = raw.dropLast(1).trim()
        raw = if (isPct && !raw.contains(".") && raw.contains(",")) {
            raw.replace(",", ".")
        } else {
            raw.replace(",", "")
        }
        val v = raw.toDoubleOrNull() ?: return null
        return if (isPct) v / 100.0 else v
    }

    private fun cellAt(row: List<String>, col: Int): String =
        if (col in row.indices) row[col].trim() else ""

    private fun formatExcelDate(raw: String): String {
        val clean = raw.trim()
        if (clean.isEmpty()) return ""
        if (clean.contains("/") || clean.contains("-")) return clean
        val serial = clean.toDoubleOrNull()
        if (serial != null && serial > 30000.0 && serial < 70000.0) {
            val cal = Calendar.getInstance().apply {
                set(1899, Calendar.DECEMBER, 30, 0, 0, 0)
                set(Calendar.MILLISECOND, 0)
                add(Calendar.DAY_OF_YEAR, serial.toInt())
            }
            return SimpleDateFormat("dd/MM/yyyy", Locale.US).format(cal.time)
        }
        return clean
    }

    fun parseXlsx(bytes: ByteArray, fileName: String, cheDo: String): DuLieuFileThiDuaTinh {
        val wanted = setOf(
            "vtb", "sieuthi", "rt_dthu", "rtst",
            "thidua", "boss", "rt_thidua",
            "data_thidua", "datathidua", "datathiduart",
        )
        val sheets = XlsxReader.readSheets(bytes, onlyNormalizedNames = wanted)
        if (sheets.isEmpty()) {
            throw IllegalArgumentException("Không tìm thấy sheet VTB / Sieuthi / Thidua trong file Excel.")
        }

        var sheetVtb: XlsxSheet? = null
        var sheetSt: XlsxSheet? = null
        var sheetTd: XlsxSheet? = null

        for (sh in sheets) {
            val norm = XlsxReader.normalizeSheetName(sh.name)
            when {
                norm == "vtb" -> sheetVtb = sh
                norm == "sieuthi" || norm == "rt_dthu" || norm == "rtst" -> sheetSt = sh
                norm == "thidua" -> sheetTd = sh
            }
        }

        val vtbRes = parseVtbSheet(sheetVtb)
        val stRes = parseStoreSheet(sheetSt)
        val tdRes = parseCompetitionSheet(sheetTd)

        val reportTime = vtbRes.reportTime.ifBlank { stRes.reportTime.ifBlank { tdRes.reportTime } }
        val vtbKenh = if (vtbRes.channels.isNotEmpty()) {
            vtbRes.channels
        } else if (sheetSt != null) {
            synthesizeChannelsFromStoreSheet(sheetSt, vtbRes.hourProgress, vtbRes.provinces)
        } else {
            emptyList()
        }

        return DuLieuFileThiDuaTinh(
            cheDo = if (cheDo == "realtime") "realtime" else "luy_ke",
            tenFile = fileName,
            thoiGianBaoCao = reportTime,
            vtbTinh = vtbRes.provinces,
            vtbKenh = vtbKenh,
            sieuThi = stRes.stores,
            nhomThiDua = tdRes.groups,
            coCotDK111 = stRes.hasDk111,
            coCotQD = vtbRes.hasQdCols,
        )
    }

    private data class VtbParseResult(
        val provinces: List<DongVTBTinh>,
        val channels: List<DongVTBKenh>,
        val reportTime: String,
        val hasQdCols: Boolean,
        val hourProgress: Double?,
    )

    private fun parseVtbSheet(sheet: XlsxSheet?): VtbParseResult {
        val rows = sheet?.rows.orEmpty()
        if (rows.isEmpty()) return VtbParseResult(emptyList(), emptyList(), "", true, null)

        var reportTime = ""
        var hourProgress: Double? = null
        var hasQd = true
        var headerRow1 = -1
        var colTinh1 = -1
        var colShop1 = -1

        for ((idx, row) in rows.withIndex()) {
            var cTinh = -1
            var cShop = -1
            for ((c, v) in row.withIndex()) {
                val n = normalizeSearch(v)
                if (n.contains("tinh/tp") || n == "tinh") cTinh = c
                if (n.contains("sl shop")) cShop = c
            }
            if (cTinh >= 0 && cShop >= 0) {
                headerRow1 = idx
                colTinh1 = cTinh
                colShop1 = cShop

                for (rBefore in 0 until idx) {
                    val prev = rows[rBefore]
                    for ((c, v) in prev.withIndex()) {
                        val s = v.trim()
                        if (s.isEmpty()) continue
                        val n = normalizeSearch(s)
                        if (n.contains("tien do gio")) {
                            val td = parseNum(cellAt(prev, c + 1))
                            if (td != null && td > 0) hourProgress = td
                        }
                        if (reportTime.isEmpty()) {
                            val d = formatExcelDate(s)
                            if (d.contains("/")) reportTime = d
                        }
                    }
                }
                hasQd = cellAt(row, cShop + 4).isNotEmpty() ||
                    cellAt(row, cShop + 5).isNotEmpty() ||
                    cellAt(row, cShop + 6).isNotEmpty()
                break
            }
        }

        val provinces = mutableListOf<DongVTBTinh>()
        var endRow1 = headerRow1
        if (headerRow1 >= 0) {
            for (r in (headerRow1 + 1) until rows.size) {
                val row = rows[r]
                val tenTinh = cellAt(row, colTinh1)
                val n = normalizeSearch(tenTinh)
                if (n.isEmpty()) continue
                if (n == "total" || n.contains("vung trung bo") || n == "tong") {
                    endRow1 = r
                    break
                }
                if (n.contains("tinh/tp") || n == "kenh") {
                    endRow1 = r - 1
                    break
                }
                val slShop = parseNum(cellAt(row, colShop1)) ?: continue
                val tgThuc = parseNum(cellAt(row, colShop1 + 1)) ?: continue
                provinces += DongVTBTinh(
                    tinh = tenTinh,
                    slShop = slShop.roundToInt(),
                    targetThuc = tgThuc,
                    dtThuc = parseNum(cellAt(row, colShop1 + 2)) ?: 0.0,
                    dkHTThuc = parseNum(cellAt(row, colShop1 + 3)) ?: 0.0,
                    targetQD = parseNum(cellAt(row, colShop1 + 4)) ?: 0.0,
                    dtQD = parseNum(cellAt(row, colShop1 + 5)) ?: 0.0,
                    dkHTQD = parseNum(cellAt(row, colShop1 + 6)) ?: 0.0,
                )
                endRow1 = r
            }
        }

        // Table 2 (Kênh)
        val channels = mutableListOf<DongVTBKenh>()
        var headerRow2 = -1
        var colKenh2 = -1
        var colTinh2 = -1
        for (r in max(0, endRow1 + 1) until rows.size) {
            val row = rows[r]
            for ((c, v) in row.withIndex()) {
                if (normalizeSearch(v) == "kenh") {
                    headerRow2 = r
                    colKenh2 = c
                    colTinh2 = max(0, c - 1)
                    break
                }
            }
            if (headerRow2 >= 0) break
        }
        if (headerRow2 >= 0 && colKenh2 > 0) {
            for (r in (headerRow2 + 1) until rows.size) {
                val row = rows[r]
                val tenTinh = cellAt(row, colTinh2)
                val tenKenh = cellAt(row, colKenh2)
                val nTinh = normalizeSearch(tenTinh)
                val nKenh = normalizeSearch(tenKenh)
                if (nTinh.isEmpty() && nKenh.isEmpty()) continue
                if (nTinh == "total" || nTinh.contains("vung trung bo") || nTinh == "tong") break
                if (nKenh.isEmpty()) continue
                val tgThuc = parseNum(cellAt(row, colKenh2 + 1)) ?: continue
                channels += DongVTBKenh(
                    tinh = tenTinh,
                    kenh = tenKenh,
                    targetThuc = tgThuc,
                    dtThuc = parseNum(cellAt(row, colKenh2 + 2)) ?: 0.0,
                    dkHTThuc = parseNum(cellAt(row, colKenh2 + 3)) ?: 0.0,
                    targetQD = parseNum(cellAt(row, colKenh2 + 4)) ?: 0.0,
                    dtQD = parseNum(cellAt(row, colKenh2 + 5)) ?: 0.0,
                    dkHTQD = parseNum(cellAt(row, colKenh2 + 6)) ?: 0.0,
                )
            }
        }

        return VtbParseResult(provinces, channels, reportTime, hasQd, hourProgress)
    }

    private fun synthesizeChannelsFromStoreSheet(
        sheet: XlsxSheet,
        hourProgress: Double?,
        vtbTinh: List<DongVTBTinh>,
    ): List<DongVTBKenh> {
        val rows = sheet.rows
        if (rows.size <= 2) return emptyList()
        var headerRow = -1
        var colTinh = -1
        var colKenh = -1
        var colTg = -1
        var colDt = -1
        for ((idx, row) in rows.take(10).withIndex()) {
            var cT = -1; var cK = -1; var cTg = -1; var cDt = -1
            for ((c, v) in row.withIndex()) {
                val n = normalizeSearch(v)
                when {
                    n == "tinh" -> cT = c
                    n == "kenh" -> cK = c
                    n.contains("target") && !n.contains("qd") -> if (cTg < 0) cTg = c
                    n.contains("rt dt") || n.contains("dt thuc") -> if (cDt < 0) cDt = c
                }
            }
            if (cT >= 0 && cK >= 0 && cTg >= 0 && cDt >= 0) {
                headerRow = idx; colTinh = cT; colKenh = cK; colTg = cTg; colDt = cDt
                break
            }
        }
        if (headerRow < 0) return emptyList()

        val progress = hourProgress ?: vtbTinh.firstOrNull { it.targetThuc > 0 && it.dtThuc > 0 && it.dkHTThuc > 0 }
            ?.let { (it.dtThuc / it.targetThuc) / it.dkHTThuc }

        fun groupChannel(raw: String): String {
            val up = raw.trim().uppercase(Locale.ROOT)
            return when (up) {
                "ĐML", "DML", "ĐMM", "DMM" -> "ĐMX"
                "DMS" -> "ĐMS"
                else -> up
            }
        }

        data class Acc(val tinh: String, val kenh: String, var tg: Double = 0.0, var dt: Double = 0.0)
        val map = linkedMapOf<String, Acc>()
        for (r in (headerRow + 1) until rows.size) {
            val row = rows[r]
            val tinh = cellAt(row, colTinh)
            val kenhRaw = cellAt(row, colKenh)
            if (tinh.isEmpty() || kenhRaw.isEmpty()) continue
            val kenh = groupChannel(kenhRaw)
            val key = "${normalizeSearch(tinh)}|$kenh"
            val acc = map.getOrPut(key) { Acc(tinh, kenh) }
            acc.tg += parseNum(cellAt(row, colTg)) ?: 0.0
            acc.dt += parseNum(cellAt(row, colDt)) ?: 0.0
        }

        return map.values.filter { it.tg > 0 || it.dt != 0.0 }.map { a ->
            val dk = when {
                a.tg > 0 && progress != null && progress > 0 -> (a.dt / a.tg) / progress
                a.tg > 0 -> a.dt / a.tg
                else -> 0.0
            }
            DongVTBKenh(
                tinh = a.tinh,
                kenh = a.kenh,
                targetThuc = a.tg,
                dtThuc = a.dt,
                dkHTThuc = dk,
            )
        }
    }

    private data class StoreParseResult(
        val stores: List<DongSieuThiTinh>,
        val reportTime: String,
        val hasDk111: Boolean,
    )

    private fun parseStoreSheet(sheet: XlsxSheet?): StoreParseResult {
        val rows = sheet?.rows.orEmpty()
        if (rows.isEmpty()) return StoreParseResult(emptyList(), "", false)

        var reportTime = ""
        var headerRow = -1
        var colTinh = -1; var colBoss = -1; var colKenhXH = -1; var colKenh = -1
        var colMaCN = -1; var colTenST = -1; var colDK1 = -1; var colDK2 = -1
        var colSLST = -1; var colXH = -1; var colXepHang = -1

        for ((idx, row) in rows.take(10).withIndex()) {
            var cT = -1; var cSt = -1
            for ((c, v) in row.withIndex()) {
                val n = normalizeSearch(v)
                if (n == "tinh") cT = c
                if (n.contains("ten st") || n == "sieu thi") cSt = c
            }
            if (cT >= 0 && cSt >= 0) {
                headerRow = idx; colTinh = cT; colTenST = cSt
                for ((c, v) in row.withIndex()) {
                    val n = normalizeSearch(v)
                    when {
                        n.contains("boss") -> colBoss = c
                        n.contains("kenh xep hang") -> colKenhXH = c
                        n == "kenh" -> colKenh = c
                        n.contains("ma chi nhanh") || n.contains("ma kho") || n.contains("ma st") -> colMaCN = c
                        n.contains("111%") -> colDK2 = c
                        n.contains("dk ht") || n.contains("dk % ht") -> if (colDK1 < 0) colDK1 = c
                        n.contains("sl st") -> colSLST = c
                        n == "xh" -> colXH = c
                        n.contains("dk xh") || n == "xep hang" -> colXepHang = c
                    }
                }
                if (idx > 0) {
                    for (v in rows[idx - 1]) {
                        val s = v.trim()
                        if (s.contains("/")) { reportTime = s; break }
                    }
                }
                break
            }
        }
        if (headerRow < 0) return StoreParseResult(emptyList(), reportTime, false)
        if (colKenhXH < 0) colKenhXH = colKenh

        val out = mutableListOf<DongSieuThiTinh>()
        for (r in (headerRow + 1) until rows.size) {
            val row = rows[r]
            val tinh = cellAt(row, colTinh)
            val tenST = cellAt(row, colTenST)
            if (tinh.isEmpty() || tenST.isEmpty()) continue
            val kenhXH = if (colKenhXH >= 0) cellAt(row, colKenhXH) else ""
            val kenh = if (colKenh >= 0) cellAt(row, colKenh) else kenhXH
            val xhText = if (colXepHang >= 0) cellAt(row, colXepHang) else ""
            val nXH = normalizeSearch(xhText)
            val loai = when {
                nXH.contains("top") -> "top"
                nXH.contains("bot") -> "bot"
                else -> "giua"
            }
            out += DongSieuThiTinh(
                tinh = tinh,
                boss = if (colBoss >= 0) cellAt(row, colBoss) else "",
                kenhXepHang = kenhXH.ifEmpty { kenh },
                kenh = kenh,
                maChiNhanh = if (colMaCN >= 0) cellAt(row, colMaCN) else "",
                tenST = tenST,
                dkHTChinh = if (colDK1 >= 0) parseNum(cellAt(row, colDK1)) ?: 0.0 else 0.0,
                dkHTPhu = if (colDK2 >= 0) parseNum(cellAt(row, colDK2)) else null,
                slSTTrongKenh = if (colSLST >= 0) (parseNum(cellAt(row, colSLST)) ?: 0.0).roundToInt() else 0,
                xepHangSo = if (colXH >= 0) (parseNum(cellAt(row, colXH)) ?: 0.0).roundToInt() else 0,
                xepHangText = xhText,
                loaiXepHang = loai,
            )
        }
        return StoreParseResult(out, reportTime, colDK2 >= 0)
    }

    private data class CompetitionSheetResult(
        val groups: List<NhomThiDuaTinh>,
        val reportTime: String,
    )

    private fun parseCompetitionSheet(sheet: XlsxSheet?): CompetitionSheetResult {
        val rows = sheet?.rows.orEmpty()
        if (rows.isEmpty()) return CompetitionSheetResult(emptyList(), "")

        var reportTime = ""
        var headerRow = -1
        var colTinh = -1
        var colNHDat = -1
        val subjectCols = mutableListOf<Pair<Int, String>>()

        for ((idx, row) in rows.take(10).withIndex()) {
            var cT = -1; var cDat = -1
            for ((c, v) in row.withIndex()) {
                val n = normalizeSearch(v)
                if (n == "tinh") cT = c
                if (n.contains("nh") && n.contains("dat")) cDat = c
            }
            if (cT >= 0 && cDat >= 0) {
                headerRow = idx; colTinh = cT; colNHDat = cDat
                for (c in (cDat + 1) until row.size) {
                    val ten = row[c].trim()
                    if (ten.isNotEmpty() && ten != "0" && !ten.startsWith("#")) {
                        subjectCols += (c to ten)
                    }
                }
                for (rBefore in 0 until idx) {
                    for (v in rows[rBefore]) {
                        val s = v.trim()
                        if (s.contains("/")) { reportTime = s; break }
                    }
                    if (reportTime.isNotEmpty()) break
                }
                break
            }
        }
        if (headerRow < 0) return CompetitionSheetResult(emptyList(), reportTime)

        val groups = mutableListOf<NhomThiDuaTinh>()
        var currentGroupName = "NHÓM CHUNG"
        var currentRows = mutableListOf<DongThiDuaTinhRow>()
        val subjectNames = subjectCols.map { it.second }

        fun flushGroup() {
            if (currentRows.isNotEmpty()) {
                groups += NhomThiDuaTinh(
                    tenNhom = currentGroupName,
                    danhSachMon = subjectNames,
                    cacDong = currentRows.toList(),
                )
                currentRows = mutableListOf()
            }
        }

        for (r in (headerRow + 1) until rows.size) {
            val row = rows[r]
            val ten = cellAt(row, colTinh)
            val n = normalizeSearch(ten)
            if (n.isEmpty()) continue
            if (n.contains("vung trung bo") || n == "total" || n == "tong") break
            if (n.startsWith("nhom ") || n == "nhom1" || n == "nhom2" || n == "nhom3") {
                flushGroup()
                currentGroupName = ten.uppercase(Locale.ROOT)
                continue
            }

            val nhDatRaw = cellAt(row, colNHDat)
            val valMap = linkedMapOf<String, Double>()
            for ((c, monTen) in subjectCols) {
                val v = parseNum(cellAt(row, c)) ?: continue
                valMap[monTen] = v
            }
            if (valMap.isNotEmpty() || nhDatRaw.isNotEmpty()) {
                currentRows += DongThiDuaTinhRow(
                    tinh = ten,
                    nhDat = nhDatRaw.ifEmpty { "${valMap.count { it.value >= 1.0 }}/${valMap.size}" },
                    giaTriTheoMon = valMap,
                )
            }
        }
        flushGroup()
        return CompetitionSheetResult(groups, reportTime)
    }
}
