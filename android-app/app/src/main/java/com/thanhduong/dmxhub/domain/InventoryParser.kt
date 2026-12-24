package com.thanhduong.dmxhub.domain

import com.thanhduong.dmxhub.data.model.DongTonKhoChuan
import java.text.Normalizer
import java.util.Locale

/**
 * Exact Kotlin port of iOS KhungLocTonKhoView Excel/CSV normalization:
 * Supports both 9-column format (MA SIEU THI | SIEU THI | MA SAN PHAM | TEN SAN PHAM | TINH TRANG | SO LUONG TON | NGANH | NHOM | HANG)
 * and 19-column Google Sheet export format (A..S).
 */
object InventoryParser {

    fun normalizeSearch(s: String?): String {
        val raw = s.orEmpty()
        return Normalizer.normalize(raw, Normalizer.Form.NFD)
            .replace(Regex("\\p{InCombiningDiacriticalMarks}+"), "")
            .replace("đ", "d")
            .replace("Đ", "d")
            .lowercase(Locale.ROOT)
            .replace(Regex("\\s+"), " ")
            .trim()
    }

    private fun cleanCell(raw: String?): String =
        raw.orEmpty()
            .replace("\r", " ")
            .replace("\n", " ")
            .replace(Regex("\\s+"), " ")
            .trim()

    fun parseXlsx(bytes: ByteArray): List<DongTonKhoChuan> {
        val sheets = XlsxReader.readSheets(bytes)
        val out = mutableListOf<DongTonKhoChuan>()
        for (sh in sheets) {
            out += normalizeRows(sh.rows)
        }
        return out
    }

    fun parseCsv(csvBytes: ByteArray): List<DongTonKhoChuan> {
        val text = csvBytes.toString(Charsets.UTF_8).removePrefix("\uFEFF")
        val rows = mutableListOf<List<String>>()
        val currentRow = mutableListOf<String>()
        val field = StringBuilder()
        var inQuotes = false
        var i = 0
        while (i < text.length) {
            val ch = text[i]
            when {
                inQuotes -> {
                    if (ch == '"') {
                        if (i + 1 < text.length && text[i + 1] == '"') {
                            field.append('"')
                            i++
                        } else {
                            inQuotes = false
                        }
                    } else {
                        field.append(ch)
                    }
                }
                ch == '"' -> inQuotes = true
                ch == ',' -> {
                    currentRow += field.toString()
                    field.setLength(0)
                }
                ch == '\n' -> {
                    currentRow += field.toString()
                    field.setLength(0)
                    if (currentRow.any { it.isNotBlank() }) rows += currentRow.toList()
                    currentRow.clear()
                }
                ch == '\r' -> Unit
                else -> field.append(ch)
            }
            i++
        }
        if (field.isNotEmpty() || currentRow.isNotEmpty()) {
            currentRow += field.toString()
            if (currentRow.any { it.isNotBlank() }) rows += currentRow.toList()
        }
        return normalizeRows(rows)
    }

    fun normalizeRows(rawRows: List<List<String>>): List<DongTonKhoChuan> {
        if (rawRows.isEmpty()) return emptyList()

        var idxHeader = -1
        var is9Col = false
        var cMaST = 0; var cTenST = 1; var cMaSP = 2; var cTenSP = 3
        var cTinhTrang = 4; var cSoLuong = 5; var cNganh = 6; var cNhom = 7; var cHang = 8

        for ((i, row) in rawRows.take(5).withIndex()) {
            val keys = row.map { normalizeSearch(cleanCell(it)) }
            if (keys.any { it == "ma sieu thi" || it == "ten tinh trang sp" || it == "so luong ton" }) {
                idxHeader = i
                is9Col = true
                keys.indexOf("ma sieu thi").takeIf { it >= 0 }?.let { cMaST = it }
                keys.indexOfFirst { it == "sieu thi" || it == "ten sieu thi" }.takeIf { it >= 0 }?.let { cTenST = it }
                keys.indexOfFirst { it.contains("ma san pham") }.takeIf { it >= 0 }?.let { cMaSP = it }
                keys.indexOfFirst { it.contains("ten san pham") }.takeIf { it >= 0 }?.let { cTenSP = it }
                keys.indexOfFirst { it.contains("tinh trang") || it.contains("trang thai") }.takeIf { it >= 0 }?.let { cTinhTrang = it }
                keys.indexOfFirst { it.contains("so luong") }.takeIf { it >= 0 }?.let { cSoLuong = it }
                keys.indexOfFirst { it.contains("nganh hang") }.takeIf { it >= 0 }?.let { cNganh = it }
                keys.indexOfFirst { it.contains("nhom hang") }.takeIf { it >= 0 }?.let { cNhom = it }
                keys.indexOfFirst { it.contains("hang san xuat") }.takeIf { it >= 0 }?.let { cHang = it }
                break
            } else if (keys.firstOrNull() == "ten sieu thi" || (keys.size > 1 && keys[1] == "ma model")) {
                idxHeader = i
                is9Col = false
                break
            }
        }

        val startIdx = if (idxHeader >= 0) idxHeader + 1 else 0
        val result = ArrayList<DongTonKhoChuan>(maxOf(0, rawRows.size - startIdx))

        for (r in startIdx until rawRows.size) {
            val row = rawRows[r]
            if (row.all { cleanCell(it).isEmpty() }) continue

            fun at(col: Int): String = if (col in row.indices) cleanCell(row[col]) else ""

            if (is9Col) {
                val maST = at(cMaST)
                val tenST = at(cTenST)
                val combinedST = when {
                    maST.isNotEmpty() && tenST.isNotEmpty() -> "$maST - $tenST"
                    maST.isNotEmpty() -> maST
                    else -> tenST
                }
                val qty = at(cSoLuong).replace(Regex("\\.0+$"), "")
                result += DongTonKhoChuan(
                    tenSieuThi = combinedST,
                    hangSX = at(cHang),
                    maSP = at(cMaSP),
                    tenSP = at(cTenSP),
                    nganhHang = at(cNganh),
                    nhomHang = at(cNhom),
                    trangThai = at(cTinhTrang),
                    soLuong = qty,
                )
            } else {
                val qty = at(8).replace(Regex("\\.0+$"), "")
                result += DongTonKhoChuan(
                    tenSieuThi = at(0),
                    hangSX = at(1),
                    maSP = at(2),
                    tenSP = at(3),
                    nganhHang = at(5),
                    nhomHang = at(6),
                    trangThai = at(7),
                    soLuong = qty,
                )
            }
        }
        return result
    }

    fun matchStore(storeName: String, filterQuery: String): Boolean {
        val q = normalizeSearch(filterQuery)
        if (q.isEmpty()) return true
        val s = normalizeSearch(storeName)
        return s.startsWith(q) || s.contains(q)
    }

    fun parseQty(raw: String): Int =
        raw.replace(",", "").replace(".", "").trim().toIntOrNull()
            ?: raw.replace(",", ".").toDoubleOrNull()?.toInt()
            ?: 0
}
