package com.thanhduong.dmxhub.domain

import org.xml.sax.Attributes
import org.xml.sax.helpers.DefaultHandler
import java.io.ByteArrayInputStream
import java.text.Normalizer
import java.util.Locale
import java.util.zip.ZipInputStream
import javax.xml.parsers.SAXParserFactory

data class XlsxSheet(
    val name: String,
    val rows: List<List<String>>,
)

/**
 * Zero-dependency streaming XLSX workbook reader using ZipInputStream + SAXParser.
 * Works identically on Android devices and JVM unit tests.
 */
object XlsxReader {

    fun normalizeSheetName(raw: String): String {
        val noAccent = Normalizer.normalize(raw, Normalizer.Form.NFD)
            .replace(Regex("\\p{InCombiningDiacriticalMarks}+"), "")
            .replace("đ", "d")
            .replace("Đ", "d")
            .lowercase(Locale.ROOT)
        return noAccent.replace(Regex("\\s+"), "")
    }

    fun readSheets(
        xlsxBytes: ByteArray,
        onlyNormalizedNames: Set<String>? = null,
    ): List<XlsxSheet> {
        val zipEntries = mutableMapOf<String, ByteArray>()
        ZipInputStream(ByteArrayInputStream(xlsxBytes)).use { zis ->
            var entry = zis.nextEntry
            while (entry != null) {
                if (!entry.isDirectory) {
                    val key = entry.name.replace("\\", "/").trimStart('/')
                    if (
                        key == "xl/sharedStrings.xml" ||
                        key == "xl/workbook.xml" ||
                        key == "xl/_rels/workbook.xml.rels" ||
                        key.startsWith("xl/worksheets/")
                    ) {
                        zipEntries[key] = zis.readBytes()
                    }
                }
                zis.closeEntry()
                entry = zis.nextEntry
            }
        }

        val workbookXml = zipEntries["xl/workbook.xml"]
            ?: throw IllegalArgumentException("File không đúng định dạng Excel .xlsx (thiếu xl/workbook.xml).")

        val sharedStrings = zipEntries["xl/sharedStrings.xml"]?.let { parseSharedStrings(it) }.orEmpty()
        val relsMap = zipEntries["xl/_rels/workbook.xml.rels"]?.let { parseWorkbookRels(it) }.orEmpty()
        val sheetDefs = parseWorkbookSheets(workbookXml)

        val out = mutableListOf<XlsxSheet>()
        for ((index, def) in sheetDefs.withIndex()) {
            val (name, rId) = def
            if (onlyNormalizedNames != null) {
                val norm = normalizeSheetName(name)
                if (norm !in onlyNormalizedNames) continue
            }
            val rawTarget = relsMap[rId] ?: "worksheets/sheet${index + 1}.xml"
            val entryPath = resolveWorksheetPath(rawTarget)
            val sheetXml = zipEntries[entryPath] ?: continue
            val rows = parseWorksheet(sheetXml, sharedStrings)
            out += XlsxSheet(name = name, rows = rows)
        }
        return out
    }

    private fun resolveWorksheetPath(rawTarget: String): String {
        val cleaned = rawTarget.replace("\\", "/").trimStart('/')
        return if (cleaned.startsWith("xl/")) cleaned else "xl/$cleaned"
    }

    private fun newSaxParser() = SAXParserFactory.newInstance().apply {
        isNamespaceAware = false
    }.newSAXParser()

    private fun parseSharedStrings(xmlBytes: ByteArray): List<String> {
        val result = mutableListOf<String>()
        val sb = StringBuilder()
        var inSi = false
        var inT = false

        val handler = object : DefaultHandler() {
            override fun startElement(uri: String?, localName: String?, qName: String, attributes: Attributes?) {
                val tag = qName.substringAfter(':')
                when (tag) {
                    "si" -> {
                        inSi = true
                        sb.setLength(0)
                    }
                    "t" -> if (inSi) inT = true
                }
            }

            override fun characters(ch: CharArray, start: Int, length: Int) {
                if (inSi && inT) sb.append(ch, start, length)
            }

            override fun endElement(uri: String?, localName: String?, qName: String) {
                val tag = qName.substringAfter(':')
                when (tag) {
                    "t" -> inT = false
                    "si" -> {
                        result += sb.toString()
                        inSi = false
                    }
                }
            }
        }
        newSaxParser().parse(ByteArrayInputStream(xmlBytes), handler)
        return result
    }

    private fun parseWorkbookRels(xmlBytes: ByteArray): Map<String, String> {
        val map = mutableMapOf<String, String>()
        val handler = object : DefaultHandler() {
            override fun startElement(uri: String?, localName: String?, qName: String, attributes: Attributes?) {
                val tag = qName.substringAfter(':')
                if (tag == "Relationship" && attributes != null) {
                    val id = attributes.getValue("Id")
                    val target = attributes.getValue("Target")
                    if (!id.isNullOrBlank() && !target.isNullOrBlank()) {
                        map[id] = target
                    }
                }
            }
        }
        newSaxParser().parse(ByteArrayInputStream(xmlBytes), handler)
        return map
    }

    private fun parseWorkbookSheets(xmlBytes: ByteArray): List<Pair<String, String>> {
        val list = mutableListOf<Pair<String, String>>()
        val handler = object : DefaultHandler() {
            override fun startElement(uri: String?, localName: String?, qName: String, attributes: Attributes?) {
                val tag = qName.substringAfter(':')
                if (tag == "sheet" && attributes != null) {
                    val name = attributes.getValue("name").orEmpty()
                    val rId = attributes.getValue("r:id") ?: attributes.getValue("id") ?: ""
                    if (name.isNotBlank()) list += (name to rId)
                }
            }
        }
        newSaxParser().parse(ByteArrayInputStream(xmlBytes), handler)
        return list
    }

    private fun parseWorksheet(xmlBytes: ByteArray, sharedStrings: List<String>): List<List<String>> {
        val rows = mutableListOf<List<String>>()
        var currentRow = mutableListOf<String>()
        var inRow = false
        var cellType = ""
        var currentCol = -1
        var inV = false
        var inInlineT = false
        val valueBuf = StringBuilder()

        val handler = object : DefaultHandler() {
            override fun startElement(uri: String?, localName: String?, qName: String, attributes: Attributes?) {
                val tag = qName.substringAfter(':')
                when (tag) {
                    "row" -> {
                        inRow = true
                        currentRow = mutableListOf()
                        currentCol = -1
                    }
                    "c" -> if (inRow) {
                        cellType = attributes?.getValue("t").orEmpty()
                        val ref = attributes?.getValue("r").orEmpty()
                        val parsedCol = columnIndexFromCellRef(ref)
                        currentCol = if (parsedCol >= 0) parsedCol else currentCol + 1
                        valueBuf.setLength(0)
                    }
                    "v" -> if (inRow) inV = true
                    "t" -> if (inRow && cellType == "inlineStr") inInlineT = true
                }
            }

            override fun characters(ch: CharArray, start: Int, length: Int) {
                if (inV || inInlineT) {
                    valueBuf.append(ch, start, length)
                }
            }

            override fun endElement(uri: String?, localName: String?, qName: String) {
                val tag = qName.substringAfter(':')
                when (tag) {
                    "v" -> inV = false
                    "t" -> inInlineT = false
                    "c" -> if (inRow && currentCol >= 0) {
                        val raw = valueBuf.toString()
                        val text = when (cellType) {
                            "s" -> {
                                val idx = raw.trim().toIntOrNull()
                                if (idx != null && idx in sharedStrings.indices) sharedStrings[idx] else ""
                            }
                            "b" -> if (raw.trim() == "1") "TRUE" else "FALSE"
                            else -> raw
                        }
                        while (currentRow.size <= currentCol) currentRow.add("")
                        currentRow[currentCol] = text
                    }
                    "row" -> {
                        if (currentRow.any { it.isNotBlank() }) {
                            rows += currentRow
                        }
                        inRow = false
                    }
                }
            }
        }
        newSaxParser().parse(ByteArrayInputStream(xmlBytes), handler)
        return rows
    }

    internal fun columnIndexFromCellRef(ref: String): Int {
        if (ref.isEmpty()) return -1
        var col = 0
        var hasLetter = false
        for (ch in ref) {
            if (ch in 'A'..'Z') {
                col = col * 26 + (ch - 'A' + 1)
                hasLetter = true
            } else if (ch in 'a'..'z') {
                col = col * 26 + (ch - 'a' + 1)
                hasLetter = true
            } else {
                break
            }
        }
        return if (hasLetter) col - 1 else -1
    }
}
