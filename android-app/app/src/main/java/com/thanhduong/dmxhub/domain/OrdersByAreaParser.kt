package com.thanhduong.dmxhub.domain

import com.thanhduong.dmxhub.data.model.DongDonHangChiTiet
import com.thanhduong.dmxhub.data.model.DuLieuDonHangDiaChi
import com.thanhduong.dmxhub.data.model.ThongKeSanPhamTheoXa
import com.thanhduong.dmxhub.data.model.ThongKeXaPhuong
import java.text.DecimalFormat
import java.text.DecimalFormatSymbols
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.roundToInt
import kotlin.math.roundToLong

/**
 * Exact Kotlin port of iOS BoPhanTichDonHangDiaChi.swift.
 * Parses Excel orders by commune/ward (Detail sheet + Summary fallback) and aggregates stats.
 */
object OrdersByAreaParser {

    private fun norm(s: String?): String = ProvinceVtbParser.normalizeSearch(s)

    private fun cellAt(row: List<String>, col: Int): String =
        if (col in row.indices) row[col].trim() else ""

    private fun parseMoney(raw: String?): Double? {
        var s = raw?.trim().orEmpty()
        if (s.isEmpty() || s.startsWith("#")) return null
        s = s.replace("đ", "", ignoreCase = true)
            .replace("vnd", "", ignoreCase = true)
            .replace(" ", "")
        when {
            s.contains(",") && s.contains(".") -> s = s.replace(",", "")
            s.count { it == '.' } > 1 -> s = s.replace(".", "")
            s.count { it == ',' } > 1 -> s = s.replace(",", "")
            s.contains(",") -> {
                val parts = s.split(",")
                s = if (parts.size == 2 && parts[1].length == 3) {
                    s.replace(",", "")
                } else {
                    s.replace(",", ".")
                }
            }
        }
        return s.toDoubleOrNull()
    }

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

    fun formatCurrencyVnd(value: Double): String {
        if (value >= 1_000_000.0) {
            val trieu = value / 1_000_000.0
            return if (abs(trieu - trieu.roundToInt()) < 0.05) {
                "${trieu.roundToInt()} tr"
            } else {
                String.format(Locale.US, "%.1f tr", trieu)
            }
        }
        val syms = DecimalFormatSymbols(Locale.forLanguageTag("vi-VN")).apply {
            groupingSeparator = '.'
            decimalSeparator = ','
        }
        return "${DecimalFormat("#,##0", syms).format(value.roundToLong())}đ"
    }

    fun parseXlsx(bytes: ByteArray, fileName: String): DuLieuDonHangDiaChi {
        val sheets = XlsxReader.readSheets(bytes)
        if (sheets.isEmpty()) {
            throw IllegalArgumentException("File Excel không có sheet dữ liệu hợp lệ.")
        }

        var detailSheet: XlsxSheet? = null
        var summarySheet: XlsxSheet? = null
        var title = ""

        for (sh in sheets) {
            val n = norm(sh.name).replace(" ", "")
            when {
                n.contains("chitiet") || n.contains("detail") || n.contains("data") -> detailSheet = sh
                n.contains("tonghop") || n.contains("summary") -> {
                    summarySheet = sh
                    val firstNonBlank = sh.rows.firstOrNull()?.firstOrNull { it.isNotBlank() }?.trim()
                    if (!firstNonBlank.isNullOrEmpty()) title = firstNonBlank
                }
            }
        }
        if (detailSheet == null) {
            detailSheet = sheets.firstOrNull { sh ->
                sh.rows.take(5).any { row ->
                    row.any { cell ->
                        val nc = norm(cell)
                        nc.contains("ten san pham") || nc.contains("dia chi")
                    }
                }
            } ?: sheets.last()
        }

        var orders = emptyList<DongDonHangChiTiet>()
        var hasPrice = false
        val activeDetail = detailSheet
        if (activeDetail != null) {
            val res = parseDetailSheet(activeDetail)
            orders = res.first
            hasPrice = res.second
        }
        if (orders.isEmpty() && summarySheet != null) {
            orders = parseSummaryFallback(summarySheet)
        }

        val industries = orders.map { it.nganhHang.trim() }
            .filter { it.isNotEmpty() }
            .distinctBy { norm(it) }
            .sorted()

        return DuLieuDonHangDiaChi(
            tenFile = fileName,
            tieuDeBaoCao = title.ifBlank { fileName },
            coCotDonGia = hasPrice,
            cacDonHang = orders,
            danhSachNganhHang = industries,
        )
    }

    private fun parseDetailSheet(sheet: XlsxSheet): Pair<List<DongDonHangChiTiet>, Boolean> {
        val rows = sheet.rows
        if (rows.size <= 1) return emptyList<DongDonHangChiTiet>() to false

        var headerRow = -1
        var colMaVD = -1; var colMaDH = -1; var colNgay = -1
        var colDiaChi = -1; var colTinh = -1; var colYCVC = -1
        var colNganh = -1; var colNhom = -1; var colTenSP = -1
        var colSL = -1; var colHuy = -1; var colDonGia = -1; var colThanhTien = -1

        for ((idx, row) in rows.take(10).withIndex()) {
            var cDC = -1; var cSP = -1
            for ((c, v) in row.withIndex()) {
                val n = norm(v)
                if (n.contains("dia chi") || n == "xa" || n == "phuong" || n.contains("xa/phuong") || n.contains("phuong/xa")) cDC = c
                if (n.contains("ten san pham") || n == "san pham" || n.contains("ten sp")) cSP = c
            }
            if (cDC >= 0 || cSP >= 0) {
                headerRow = idx; colDiaChi = cDC; colTenSP = cSP
                for ((c, v) in row.withIndex()) {
                    val n = norm(v)
                    when {
                        n.contains("ma van don") -> colMaVD = c
                        n.contains("ma don hang") || n == "ma don" -> colMaDH = c
                        n.contains("ngay giao") || n.contains("ngay tao") || n == "ngay" -> colNgay = c
                        n.contains("tinh/tp") || n == "tinh" -> colTinh = c
                        n.contains("loai ycvc") || n.contains("ycvc") -> colYCVC = c
                        n.contains("nganh hang") -> colNganh = c
                        n.contains("nhom hang") -> colNhom = c
                        n.contains("so luong") || n == "sl" -> colSL = c
                        n.contains("huy") || n.contains("trang thai") -> colHuy = c
                        n.contains("don gia") || n.contains("gia ban") || n == "gia" -> colDonGia = c
                        n.contains("thanh tien") || n.contains("tong tien") || n.contains("doanh thu") -> colThanhTien = c
                    }
                }
                break
            }
        }
        if (headerRow < 0 || colDiaChi < 0) return emptyList<DongDonHangChiTiet>() to false
        val hasPrice = colDonGia >= 0 || colThanhTien >= 0

        val out = ArrayList<DongDonHangChiTiet>()
        for (r in (headerRow + 1) until rows.size) {
            val row = rows[r]
            val xa = cellAt(row, colDiaChi)
            val tenSP = if (colTenSP >= 0) cellAt(row, colTenSP) else ""
            if (xa.isEmpty() && tenSP.isEmpty()) continue

            val sl = max(1, (if (colSL >= 0) parseMoney(cellAt(row, colSL)) ?: 1.0 else 1.0).roundToInt())
            val rawGia = if (colDonGia >= 0) parseMoney(cellAt(row, colDonGia)) else null
            val rawTT = if (colThanhTien >= 0) parseMoney(cellAt(row, colThanhTien)) else null

            val donGia: Double?
            val thanhTien: Double?
            when {
                rawGia != null -> {
                    donGia = rawGia
                    thanhTien = rawTT ?: (rawGia * sl)
                }
                rawTT != null -> {
                    thanhTien = rawTT
                    donGia = rawTT / sl
                }
                else -> {
                    donGia = null
                    thanhTien = null
                }
            }
            val huyStr = if (colHuy >= 0) norm(cellAt(row, colHuy)) else ""
            val daHuy = huyStr.contains("huy") || huyStr == "co" || huyStr == "yes" || huyStr == "true"

            out += DongDonHangChiTiet(
                maVanDon = if (colMaVD >= 0) cellAt(row, colMaVD) else "",
                maDonHang = if (colMaDH >= 0) cellAt(row, colMaDH) else "",
                ngayGiao = if (colNgay >= 0) formatExcelDate(cellAt(row, colNgay)) else "",
                xaPhuong = xa.ifEmpty { "Chưa rõ địa chỉ" },
                tinhTP = if (colTinh >= 0) cellAt(row, colTinh) else "",
                loaiYCVC = if (colYCVC >= 0) cellAt(row, colYCVC) else "",
                nganhHang = if (colNganh >= 0) cellAt(row, colNganh) else "",
                nhomHang = if (colNhom >= 0) cellAt(row, colNhom) else "",
                tenSanPham = tenSP.ifEmpty { if (colNganh >= 0) cellAt(row, colNganh) else "Sản phẩm" },
                soLuong = sl,
                donGia = donGia,
                thanhTien = thanhTien,
                daHuy = daHuy,
            )
        }
        return out to hasPrice
    }

    private fun parseSummaryFallback(sheet: XlsxSheet): List<DongDonHangChiTiet> {
        val rows = sheet.rows
        var headerRow = -1
        var colDC = -1
        val indCols = mutableListOf<Pair<Int, String>>()

        for ((idx, row) in rows.take(10).withIndex()) {
            for ((c, v) in row.withIndex()) {
                if (norm(v).contains("dia chi")) {
                    headerRow = idx
                    colDC = c
                    for (c2 in (c + 1) until row.size) {
                        val ten = row[c2].trim()
                        val n = norm(ten)
                        if (ten.isNotEmpty() && n != "tong" && n != "total") {
                            indCols += (c2 to ten)
                        }
                    }
                    break
                }
            }
            if (headerRow >= 0) break
        }
        if (headerRow < 0 || colDC < 0) return emptyList()

        val out = mutableListOf<DongDonHangChiTiet>()
        for (r in (headerRow + 1) until rows.size) {
            val row = rows[r]
            val xa = cellAt(row, colDC)
            val nXa = norm(xa)
            if (nXa.isEmpty() || nXa == "tong" || nXa == "total" || nXa.startsWith("2.")) break
            for ((c, tenNganh) in indCols) {
                val so = (parseMoney(cellAt(row, c)) ?: 0.0).roundToInt()
                if (so > 0) {
                    repeat(so) {
                        out += DongDonHangChiTiet(
                            xaPhuong = xa,
                            nganhHang = tenNganh,
                            tenSanPham = tenNganh,
                            soLuong = 1,
                        )
                    }
                }
            }
        }
        return out
    }

    fun aggregateByCommune(orders: List<DongDonHangChiTiet>): List<ThongKeXaPhuong> {
        return orders.groupBy { it.xaPhuong }
            .map { (xa, list) ->
                val prices = list.mapNotNull { it.donGia }
                val revenues = list.mapNotNull { it.thanhTien }
                val topInd = list.filter { it.nganhHang.isNotBlank() }
                    .groupBy { it.nganhHang }
                    .map { (ng, items) -> ng to items.size }
                    .sortedWith(compareByDescending<Pair<String, Int>> { it.second }.thenBy { it.first })
                ThongKeXaPhuong(
                    xaPhuong = xa,
                    soDon = list.size,
                    tongSoLuong = list.sumOf { it.soLuong },
                    tongDoanhThu = if (revenues.isEmpty()) null else revenues.sum(),
                    donGiaTB = if (prices.isEmpty()) null else prices.average(),
                    donGiaMin = prices.minOrNull(),
                    donGiaMax = prices.maxOrNull(),
                    topNganhHang = topInd,
                    cacSanPham = aggregateByProduct(list),
                )
            }
            .sortedWith(
                compareByDescending<ThongKeXaPhuong> { it.soDon }
                    .thenByDescending { it.tongSoLuong }
                    .thenBy { it.xaPhuong }
            )
    }

    fun aggregateByProduct(orders: List<DongDonHangChiTiet>): List<ThongKeSanPhamTheoXa> {
        return orders.groupBy { it.tenSanPham }
            .map { (tenSP, list) ->
                val first = list.first()
                val prices = list.mapNotNull { it.donGia }
                val revenues = list.mapNotNull { it.thanhTien }
                val topXa = list.groupBy { it.xaPhuong }.maxByOrNull { it.value.size }?.key.orEmpty()
                ThongKeSanPhamTheoXa(
                    tenSanPham = tenSP,
                    nganhHang = first.nganhHang,
                    nhomHang = first.nhomHang,
                    soDon = list.size,
                    tongSoLuong = list.sumOf { it.soLuong },
                    donGiaTB = if (prices.isEmpty()) null else prices.average(),
                    donGiaMin = prices.minOrNull(),
                    donGiaMax = prices.maxOrNull(),
                    tongDoanhThu = if (revenues.isEmpty()) null else revenues.sum(),
                    xaNhieuNhat = topXa,
                )
            }
            .sortedWith(
                compareByDescending<ThongKeSanPhamTheoXa> { it.tongSoLuong }
                    .thenByDescending { it.soDon }
                    .thenBy { it.tenSanPham }
            )
    }
}
