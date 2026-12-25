package com.thanhduong.dmxhub.export

import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.content.FileProvider
import com.thanhduong.dmxhub.data.model.DongTonKhoChuan
import com.thanhduong.dmxhub.data.model.DuLieuFileThiDuaTinh
import com.thanhduong.dmxhub.data.model.ThongKeXaPhuong
import com.thanhduong.dmxhub.domain.CompetitionBoardResult
import com.thanhduong.dmxhub.domain.DmxCalculator
import com.thanhduong.dmxhub.domain.EmployeeRankRow
import com.thanhduong.dmxhub.domain.EventReportResult
import com.thanhduong.dmxhub.domain.OrdersByAreaParser
import com.thanhduong.dmxhub.domain.RevenueOverview
import com.thanhduong.dmxhub.domain.SubjectStaffBreakdown
import java.io.File
import java.io.FileOutputStream
import kotlin.math.max
import kotlin.math.min

/**
 * Native Android high-resolution Canvas PNG renderer matching iOS UIGraphicsImageRenderer reports.
 * Saves straight to MediaStore (Pictures/DMXHub) AND shares via Android Share Sheet (Zalo/LINE).
 */
object DmxImageExporter {

    private fun saveAndGetShareUri(context: Context, bitmap: Bitmap, fileName: String): Uri? {
        // 1. Save to device Gallery (Pictures/DMXHub)
        runCatching {
            val values = ContentValues().apply {
                put(MediaStore.Images.Media.DISPLAY_NAME, fileName)
                put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    put(MediaStore.Images.Media.RELATIVE_PATH, "${Environment.DIRECTORY_PICTURES}/DMXHub")
                    put(MediaStore.Images.Media.IS_PENDING, 1)
                }
            }
            val resolver = context.contentResolver
            val uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
            if (uri != null) {
                resolver.openOutputStream(uri)?.use { out ->
                    bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
                }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    values.clear()
                    values.put(MediaStore.Images.Media.IS_PENDING, 0)
                    resolver.update(uri, values, null, null)
                }
            }
        }

        // 2. Also write to cache FileProvider for guaranteed instant Share Sheet (Zalo/LINE)
        return runCatching {
            val dir = File(context.cacheDir, "exports").apply { mkdirs() }
            val file = File(dir, fileName)
            FileOutputStream(file).use { out ->
                bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
            }
            FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", file)
        }.getOrNull()
    }

    fun sharePng(context: Context, uri: Uri, title: String) {
        val intent = Intent(Intent.ACTION_SEND).apply {
            type = "image/png"
            putExtra(Intent.EXTRA_STREAM, uri)
            putExtra(Intent.EXTRA_SUBJECT, title)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        val chooser = Intent.createChooser(intent, "Chia sẻ ảnh báo cáo").apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        context.startActivity(chooser)
    }

    fun exportCompetitionBoard(
        context: Context,
        storeName: String,
        dateYmd: String,
        realtime: Boolean,
        overview: RevenueOverview,
        board: CompetitionBoardResult,
        employees: List<EmployeeRankRow> = emptyList(),
    ): Uri? {
        val sortedEmployees = employees.sortedWith(
            compareByDescending<EmployeeRankRow> { it.dtQD }
                .thenByDescending { it.soMonDat }
                .thenBy { it.hoTen.lowercase() }
        )
        val hasStaffHero = sortedEmployees.isNotEmpty()
        val nvSplitTwo = sortedEmployees.size > 9
        val width = when {
            !hasStaffHero -> 1080
            nvSplitTwo -> 1560
            else -> 1360
        }
        val pad = 32f
        val contentW = width - pad * 2f
        val heroGap = if (hasStaffHero) 18f else 0f
        val staffPanelW = when {
            !hasStaffHero -> 0f
            nvSplitTwo -> 740f
            else -> 510f
        }
        val kpiW = contentW - staffPanelW - heroGap
        val headerH = 148f
        val tableHeadH = 56f
        val rowH = 74f
        val footerH = 58f
        val rows = board.rows
        val nvMaxRows = if (nvSplitTwo) (sortedEmployees.size + 1) / 2 else sortedEmployees.size
        val nvHeadH = if (nvSplitTwo) 64f else 72f
        val nvRowH = if (nvSplitTwo) 44f else 48f
        val nvNaturalH = if (hasStaffHero) nvHeadH + nvMaxRows * nvRowH + 14f else 0f
        val heroH = if (hasStaffHero) max(268f, nvNaturalH) else 112f
        val heroSectionH = heroH + 34f
        val totalH = (headerH + heroSectionH + tableHeadH + max(1, rows.size) * (rowH + 6f) + footerH + 40f).toInt()

        val bmp = Bitmap.createBitmap(width, totalH, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        c.drawColor(Color.parseColor("#F3F5F9"))

        val pFill = Paint(Paint.ANTI_ALIAS_FLAG)
        val pText = Paint(Paint.ANTI_ALIAS_FLAG)

        // Header banner
        pFill.color = Color.parseColor("#1659E8")
        c.drawRect(0f, 0f, width.toFloat(), headerH, pFill)
        pFill.color = Color.parseColor("#FFD914")
        c.drawRect(0f, headerH - 6f, width.toFloat(), headerH, pFill)

        pText.color = Color.WHITE
        pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        pText.textSize = 36f
        val modeTxt = if (realtime) "THI ĐUA REALTIME" else "THI ĐUA LŨY KẾ"
        c.drawText("$modeTxt • $dateYmd", pad, 62f, pText)

        pText.textSize = 24f
        pText.color = Color.parseColor("#E2E8F0")
        pText.typeface = Typeface.DEFAULT
        c.drawText(storeName, pad, 104f, pText)

        // Hero section: Left = KPI cards, Right = DOANH THU NHÂN VIÊN (1 or 2 cards)
        val kpiTop = headerH + 18f
        val kpiItemsRow1 = listOf(
            Triple("DT QUY ĐỔI", "${DmxCalculator.fmtNum(overview.dtQD)} tr", "Target: ${DmxCalculator.fmtNum(overview.targetQD)} tr"),
            Triple(if (realtime) "% HT NGÀY" else "% HT DỰ KIẾN", DmxCalculator.fmtPct(if (realtime) overview.ptHTQD else overview.ptDuKienQD), "DK: ${DmxCalculator.fmtNum(overview.duKienQD)} tr"),
            Triple("MÔN ĐẠT", "${board.soMonDat}/${board.tongMonCoTarget} môn", "TB: ${DmxCalculator.fmtPct(board.tbPhanTram, 1)}"),
        )
        if (!hasStaffHero) {
            val cardW = (kpiW - 24f) / 3f
            kpiItemsRow1.forEachIndexed { i, (label, big, sub) ->
                val left = pad + i * (cardW + 12f)
                val rect = RectF(left, kpiTop, left + cardW, kpiTop + heroH)
                pFill.color = Color.WHITE
                c.drawRoundRect(rect, 18f, 18f, pFill)
                pText.textSize = 19f
                pText.color = Color.parseColor("#64748B")
                pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                c.drawText(label, left + 18f, kpiTop + 32f, pText)
                pText.textSize = 32f
                pText.color = Color.parseColor("#1659E8")
                c.drawText(big, left + 18f, kpiTop + 72f, pText)
                pText.textSize = 19f
                pText.color = Color.parseColor("#475569")
                pText.typeface = Typeface.DEFAULT
                c.drawText(sub, left + 18f, kpiTop + 100f, pText)
            }
        } else {
            val kpiRowGap = 12f
            val kpiRowH = (heroH - kpiRowGap) / 2f
            val cardW = (kpiW - 24f) / 3f
            val kpiItemsRow2 = listOf(
                Triple("% TRẢ GÓP", DmxCalculator.fmtPct(overview.phanTramTraGop, 1), "DT: ${DmxCalculator.fmtNum(overview.doanhThuTraGop)} tr"),
                Triple("KHÁCH / BILL", "${overview.luotKhach.toInt()} / ${overview.soBill.toInt()}", "PVTC: ${DmxCalculator.fmtPct(overview.phanTramPVTC, 1)}"),
                Triple("% QUY ĐỔI", DmxCalculator.fmtPct(overview.phanTramQuyDoi, 1), "Mục tiêu: 50%"),
            )
            listOf(kpiItemsRow1, kpiItemsRow2).forEachIndexed { rIdx, rowItems ->
                val top = kpiTop + rIdx * (kpiRowH + kpiRowGap)
                rowItems.forEachIndexed { i, (label, big, sub) ->
                    val left = pad + i * (cardW + 12f)
                    val rect = RectF(left, top, left + cardW, top + kpiRowH)
                    pFill.color = Color.WHITE
                    c.drawRoundRect(rect, 16f, 16f, pFill)
                    pText.textAlign = Paint.Align.LEFT
                    pText.textSize = 17.5f
                    pText.color = Color.parseColor("#64748B")
                    pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                    c.drawText(label, left + 16f, top + 30f, pText)
                    pText.textSize = 29f
                    pText.color = if (rIdx == 0) Color.parseColor("#1659E8") else Color.parseColor("#0F172A")
                    c.drawText(big, left + 16f, top + kpiRowH * 0.56f, pText)
                    pText.textSize = 17f
                    pText.color = Color.parseColor("#475569")
                    pText.typeface = Typeface.DEFAULT
                    c.drawText(sub, left + 16f, top + kpiRowH - 18f, pText)
                }
            }

            // Right side: DOANH THU NHÂN VIÊN (1 card <=9 NV, 2 side-by-side cards >9 NV)
            val staffX = pad + kpiW + heroGap
            val cardGap = 12f
            val staffCardW = if (nvSplitTwo) (staffPanelW - cardGap) / 2f else staffPanelW
            val tongDTDuong = sortedEmployees.sumOf { max(0.0, it.dtQD) }
            val maxDT = sortedEmployees.maxOfOrNull { it.dtQD } ?: 0.0
            val cardSpecs = if (nvSplitTwo) {
                val mid = (sortedEmployees.size + 1) / 2
                listOf(
                    Triple("DOANH THU NHÂN VIÊN (1–$mid)", 1, sortedEmployees.take(mid)),
                    Triple("DOANH THU NHÂN VIÊN (${mid + 1}–${sortedEmployees.size})", mid + 1, sortedEmployees.drop(mid)),
                )
            } else {
                listOf(Triple("DOANH THU NHÂN VIÊN", 1, sortedEmployees))
            }
            val pStroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = 2f
                color = Color.parseColor("#D8E1EE")
            }
            val cardPadX = if (nvSplitTwo) 14f else 18f
            val innerW = staffCardW - cardPadX * 2f

            cardSpecs.forEachIndexed { cIdx, (cardTitle, startRank, list) ->
                val cx = staffX + cIdx * (staffCardW + cardGap)
                val rect = RectF(cx, kpiTop, cx + staffCardW, kpiTop + heroH)
                pFill.color = Color.WHITE
                c.drawRoundRect(rect, 16f, 16f, pFill)
                c.drawRoundRect(rect, 16f, 16f, pStroke)

                pText.textAlign = Paint.Align.LEFT
                pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                pText.textSize = if (nvSplitTwo) 18.5f else 23f
                pText.color = Color.parseColor("#12357B")
                c.drawText(cardTitle, cx + cardPadX, kpiTop + (if (nvSplitTwo) 30f else 34f), pText)

                pText.typeface = Typeface.DEFAULT
                pText.textSize = if (nvSplitTwo) 14.5f else 16f
                pText.color = Color.parseColor("#64748B")
                c.drawText("DT QĐ (triệu) · % tỉ trọng · SL", cx + cardPadX, kpiTop + (if (nvSplitTwo) 50f else 56f), pText)

                list.forEachIndexed { idx, emp ->
                    val rank = startRank + idx
                    val ry = kpiTop + nvHeadH + idx * nvRowH
                    val sharePct = if (tongDTDuong > 0.0001) (max(0.0, emp.dtQD) / tongDTDuong) * 100.0 else 0.0
                    val barRatio = if (maxDT > 0.0001) min(1.0, max(0.0, emp.dtQD / maxDT)).toFloat() else 0f
                    val shareStr = String.format(java.util.Locale.US, "%.1f%%", sharePct).replace('.', ',')
                    val valTxt = "${DmxCalculator.fmtNum(emp.dtQD)} · $shareStr · SL ${DmxCalculator.fmtNum(emp.soLuong)}"

                    pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                    pText.textSize = if (nvSplitTwo) 14.5f else 17f
                    val valW = pText.measureText(valTxt)
                    pText.textAlign = Paint.Align.RIGHT
                    pText.color = Color.parseColor("#16479C")
                    c.drawText(valTxt, cx + staffCardW - cardPadX, ry + 18f, pText)

                    pText.textAlign = Paint.Align.LEFT
                    pText.color = Color.parseColor("#0F172A")
                    pText.textSize = if (nvSplitTwo) 15f else 17.5f
                    val maxNameW = max(70f, innerW - valW - 10f)
                    var leftTxt = "$rank. ${emp.hoTen.ifBlank { emp.maNV }}"
                    while (leftTxt.length > 6 && pText.measureText(leftTxt) > maxNameW) {
                        leftTxt = leftTxt.dropLast(2) + "…"
                    }
                    c.drawText(leftTxt, cx + cardPadX, ry + 18f, pText)

                    val barTop = ry + 27f
                    val barH = 8.5f
                    pFill.color = Color.parseColor("#E2E8F0")
                    c.drawRoundRect(RectF(cx + cardPadX, barTop, cx + cardPadX + innerW, barTop + barH), 4.25f, 4.25f, pFill)
                    if (barRatio > 0.0001f) {
                        val fillW = max(9f, innerW * barRatio)
                        pFill.color = Color.parseColor("#2563EB")
                        c.drawRoundRect(RectF(cx + cardPadX, barTop, cx + cardPadX + fillW, barTop + barH), 4.25f, 4.25f, pFill)
                    }
                }
            }
        }

        // Yellow table header
        var y = kpiTop + heroH + 16f
        pFill.color = Color.parseColor("#FFD914")
        c.drawRoundRect(RectF(pad, y, width - pad, y + tableHeadH), 14f, 14f, pFill)
        pText.color = Color.parseColor("#0F172A")
        pText.textSize = 22f
        pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        c.drawText("#", pad + 18f, y + 36f, pText)
        c.drawText("MÔN THI ĐUA", pad + 68f, y + 36f, pText)
        pText.textAlign = Paint.Align.RIGHT
        c.drawText("TH / TARGET", width - pad - 280f, y + 36f, pText)
        c.drawText("% HT", width - pad - 155f, y + 36f, pText)
        c.drawText(if (realtime) "THỪA/THIẾU LK" else "DK THÁNG", width - pad - 16f, y + 36f, pText)
        pText.textAlign = Paint.Align.LEFT
        y += tableHeadH + 8f

        // Rows
        rows.forEachIndexed { idx, row ->
            val rect = RectF(pad, y, width - pad, y + rowH)
            pFill.color = Color.WHITE
            c.drawRoundRect(rect, 12f, 12f, pFill)

            val mainPct = if (realtime) row.phanTramHT else row.phanTramDuBao
            val fillRatio = (min(100.0, max(0.0, row.phanTramHT)) / 100.0).toFloat()
            val barColor = when {
                mainPct >= 99.995 -> Color.argb(46, 22, 163, 74)
                mainPct >= 80.0 -> Color.argb(44, 245, 158, 11)
                else -> Color.argb(32, 239, 68, 68)
            }
            if (fillRatio > 0.01f) {
                pFill.color = barColor
                c.drawRoundRect(
                    RectF(pad, y, pad + (width - pad * 2) * fillRatio, y + rowH),
                    12f,
                    12f,
                    pFill
                )
            }

            pText.textAlign = Paint.Align.LEFT
            pText.textSize = 23f
            pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            pText.color = Color.parseColor("#334155")
            c.drawText("${idx + 1}", pad + 16f, y + 44f, pText)

            val starPrefix = if (row.isStarred) "★ " else ""
            pText.color = Color.parseColor("#0F172A")
            val nameTrim = "$starPrefix${row.tenNganhHang}".take(34)
            c.drawText(nameTrim, pad + 64f, y + 36f, pText)
            pText.textSize = 18f
            pText.typeface = Typeface.DEFAULT
            pText.color = Color.parseColor("#64748B")
            val subText = if (row.conThieu > 0.005) {
                "Thiếu ${DmxCalculator.fmtNum(row.conThieu)} (${row.unitCode})"
            } else {
                "Đạt target (${row.unitCode})"
            }
            c.drawText(subText, pad + 64f, y + 61f, pText)

            pText.textAlign = Paint.Align.RIGHT
            pText.textSize = 22f
            pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            pText.color = Color.parseColor("#0F172A")
            c.drawText("${DmxCalculator.fmtNum(row.thucHien)} / ${DmxCalculator.fmtNum(row.target)}", width - pad - 280f, y + 44f, pText)

            pText.color = if (row.daDat) Color.parseColor("#15803D") else Color.parseColor("#DC2626")
            c.drawText(DmxCalculator.fmtPct(row.phanTramHT, 1), width - pad - 155f, y + 44f, pText)

            val rightText = if (realtime) {
                val tt = row.lkThuaThieuSauRT
                if (tt != null) {
                    if (tt >= -0.005) "+${DmxCalculator.fmtNum(max(0.0, tt))} ✓" else "-${DmxCalculator.fmtNum(kotlin.math.abs(tt))}"
                } else "—"
            } else {
                "${DmxCalculator.fmtPct(row.phanTramDuBao, 1)}${if (row.daDatDuBao) " ✓" else ""}"
            }
            val rightOk = if (realtime) (row.lkThuaThieuSauRT ?: -1.0) >= -0.005 else row.daDatDuBao
            pText.color = if (rightOk) Color.parseColor("#15803D") else Color.parseColor("#DC2626")
            c.drawText(rightText, width - pad - 16f, y + 44f, pText)

            pText.textAlign = Paint.Align.LEFT
            y += rowH + 6f
        }

        // Footer with Store Name
        pText.textAlign = Paint.Align.CENTER
        pText.textSize = 20f
        pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        pText.color = Color.parseColor("#475569")
        c.drawText("$storeName • ĐMX Hub Android", width / 2f, totalH - 22f, pText)

        val safeDate = dateYmd.replace("-", "")
        val tag = if (realtime) "RT" else "LK"
        return saveAndGetShareUri(context, bmp, "ThiDua_${tag}_$safeDate.png")
    }

    fun exportEmployeeHealth(
        context: Context,
        storeName: String,
        dateYmd: String,
        realtime: Boolean,
        nv: EmployeeRankRow,
        totalStaff: Int,
    ): Uri? {
        val width = 1040
        val pad = 32f
        val headerH = 152f
        val kpiH = 126f
        val rowH = 66f
        val subjects = nv.chiTietMon
        val totalH = (headerH + kpiH + 74f + max(1, subjects.size) * (rowH + 6f) + 64f).toInt()

        val bmp = Bitmap.createBitmap(width, totalH, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        c.drawColor(Color.parseColor("#F3F5F9"))

        val pFill = Paint(Paint.ANTI_ALIAS_FLAG)
        val pText = Paint(Paint.ANTI_ALIAS_FLAG)

        pFill.color = Color.parseColor("#1659E8")
        c.drawRect(0f, 0f, width.toFloat(), headerH, pFill)
        pFill.color = Color.parseColor("#FFD914")
        c.drawRect(0f, headerH - 6f, width.toFloat(), headerH, pFill)

        pText.color = Color.WHITE
        pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        pText.textSize = 35f
        c.drawText("${nv.medalText} ${nv.hoTen} (ID: ${nv.maNV})", pad, 64f, pText)
        pText.textSize = 23f
        pText.typeface = Typeface.DEFAULT
        pText.color = Color.parseColor("#E2E8F0")
        val mode = if (realtime) "Realtime" else "Lũy kế"
        c.drawText("Hạng #${nv.rank}/$totalStaff • $mode • $dateYmd • $storeName", pad, 108f, pText)

        val kpiTop = headerH + 16f
        val cardW = (width - pad * 2 - 24f) / 3f
        val kpis = listOf(
            Triple("DT QUY ĐỔI", "${DmxCalculator.fmtNum(nv.dtQD)} tr", nv.phanTramHTDT?.let { "HT: ${DmxCalculator.fmtPct(it, 1)}" } ?: "Tỉ trọng ${DmxCalculator.fmtPct(nv.phanTramTiTrong, 1)}"),
            Triple("ĐIỂM SỨC KHỎE", DmxCalculator.fmtPct(nv.diemSucKhoe, 2), if (nv.diemSucKhoe >= 95) "Khỏe mạnh" else if (nv.diemSucKhoe >= 75) "Trung bình" else "Cần bứt tốc"),
            Triple("THI ĐUA ĐẠT", "${nv.soMonDat}/${nv.tongMonGiao} môn", "TB: ${DmxCalculator.fmtPct(nv.phanTramHTTB, 1)}"),
        )
        kpis.forEachIndexed { i, (l, v, s) ->
            val left = pad + i * (cardW + 12f)
            pFill.color = Color.WHITE
            c.drawRoundRect(RectF(left, kpiTop, left + cardW, kpiTop + 106f), 16f, 16f, pFill)
            pText.textSize = 18f
            pText.color = Color.parseColor("#64748B")
            pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            c.drawText(l, left + 16f, kpiTop + 30f, pText)
            pText.textSize = 31f
            pText.color = Color.parseColor("#1659E8")
            c.drawText(v, left + 16f, kpiTop + 68f, pText)
            pText.textSize = 18f
            pText.color = Color.parseColor("#475569")
            pText.typeface = Typeface.DEFAULT
            c.drawText(s, left + 16f, kpiTop + 96f, pText)
        }

        var y = kpiTop + 124f
        pFill.color = Color.parseColor("#FFD914")
        c.drawRoundRect(RectF(pad, y, width - pad, y + 48f), 12f, 12f, pFill)
        pText.color = Color.parseColor("#0F172A")
        pText.textSize = 21f
        pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        c.drawText("MÔN THI ĐUA", pad + 18f, y + 32f, pText)
        pText.textAlign = Paint.Align.RIGHT
        c.drawText("TH / TARGET NV", width - pad - 160f, y + 32f, pText)
        c.drawText("% HT", width - pad - 18f, y + 32f, pText)
        pText.textAlign = Paint.Align.LEFT
        y += 56f

        subjects.forEach { m ->
            pFill.color = Color.WHITE
            c.drawRoundRect(RectF(pad, y, width - pad, y + rowH), 10f, 10f, pFill)
            val ratio = (min(100.0, max(0.0, m.phanTramHT)) / 100.0).toFloat()
            pFill.color = when {
                m.daDat -> Color.argb(46, 22, 163, 74)
                m.phanTramHT >= 70 -> Color.argb(44, 245, 158, 11)
                else -> Color.argb(30, 59, 130, 246)
            }
            if (ratio > 0.01f) {
                c.drawRoundRect(RectF(pad, y, pad + (width - pad * 2) * ratio, y + rowH), 10f, 10f, pFill)
            }
            pText.textSize = 22f
            pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            pText.color = Color.parseColor("#0F172A")
            c.drawText(m.tenMon.take(36), pad + 18f, y + 41f, pText)

            pText.textAlign = Paint.Align.RIGHT
            pText.textSize = 21f
            pText.color = Color.parseColor("#334155")
            c.drawText("${DmxCalculator.fmtNum(m.thucHien)} / ${DmxCalculator.fmtNum(m.targetCaNhan)}", width - pad - 160f, y + 41f, pText)
            pText.color = if (m.daDat) Color.parseColor("#15803D") else Color.parseColor("#DC2626")
            c.drawText("${DmxCalculator.fmtPct(m.phanTramHT, 1)}${if (m.daDat) " ✓" else ""}", width - pad - 18f, y + 41f, pText)
            pText.textAlign = Paint.Align.LEFT
            y += rowH + 6f
        }

        pText.textAlign = Paint.Align.CENTER
        pText.textSize = 19f
        pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        pText.color = Color.parseColor("#475569")
        c.drawText("$storeName • Hồ sơ Sức khỏe Nhân viên", width / 2f, totalH - 22f, pText)

        return saveAndGetShareUri(context, bmp, "SK_${nv.maNV}_${dateYmd.replace("-", "")}.png")
    }

    fun exportSubjectStaff(
        context: Context,
        storeName: String,
        dateYmd: String,
        realtime: Boolean,
        breakdown: SubjectStaffBreakdown,
    ): Uri? {
        val width = 1040
        val pad = 32f
        val headerH = 148f
        val rowH = 66f
        val rows = breakdown.rows
        val totalH = (headerH + 74f + max(1, rows.size) * (rowH + 6f) + 64f).toInt()

        val bmp = Bitmap.createBitmap(width, totalH, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        c.drawColor(Color.parseColor("#F3F5F9"))

        val pFill = Paint(Paint.ANTI_ALIAS_FLAG)
        val pText = Paint(Paint.ANTI_ALIAS_FLAG)

        pFill.color = Color.parseColor("#1659E8")
        c.drawRect(0f, 0f, width.toFloat(), headerH, pFill)
        pFill.color = Color.parseColor("#FFD914")
        c.drawRect(0f, headerH - 6f, width.toFloat(), headerH, pFill)

        pText.color = Color.WHITE
        pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        pText.textSize = 34f
        c.drawText("★ ${breakdown.subject.tenNganhHang}", pad, 62f, pText)
        pText.textSize = 22f
        pText.typeface = Typeface.DEFAULT
        pText.color = Color.parseColor("#E2E8F0")
        val mode = if (realtime) "Realtime" else "Lũy kế"
        c.drawText(
            "$mode • $dateYmd • Đạt ${breakdown.soNVDat}/${breakdown.totalStaff} NV • Target/NV: ${DmxCalculator.fmtNum(breakdown.targetMoiNV)}",
            pad,
            106f,
            pText
        )

        var y = headerH + 18f
        pFill.color = Color.parseColor("#FFD914")
        c.drawRoundRect(RectF(pad, y, width - pad, y + 48f), 12f, 12f, pFill)
        pText.color = Color.parseColor("#0F172A")
        pText.textSize = 21f
        pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        c.drawText("#", pad + 18f, y + 32f, pText)
        c.drawText("NHÂN VIÊN", pad + 72f, y + 32f, pText)
        pText.textAlign = Paint.Align.RIGHT
        c.drawText("TH / TARGET NV", width - pad - 160f, y + 32f, pText)
        c.drawText("% HT", width - pad - 18f, y + 32f, pText)
        pText.textAlign = Paint.Align.LEFT
        y += 56f

        rows.forEach { r ->
            pFill.color = Color.WHITE
            c.drawRoundRect(RectF(pad, y, width - pad, y + rowH), 10f, 10f, pFill)
            val ratio = (min(100.0, max(0.0, r.phanTramHT)) / 100.0).toFloat()
            pFill.color = when {
                r.daDat -> Color.argb(46, 22, 163, 74)
                r.phanTramHT >= 70 -> Color.argb(44, 245, 158, 11)
                else -> Color.argb(30, 59, 130, 246)
            }
            if (ratio > 0.01f) {
                c.drawRoundRect(RectF(pad, y, pad + (width - pad * 2) * ratio, y + rowH), 10f, 10f, pFill)
            }
            pText.textSize = 22f
            pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            pText.color = Color.parseColor("#334155")
            c.drawText(r.medalText, pad + 16f, y + 41f, pText)
            pText.color = Color.parseColor("#0F172A")
            c.drawText("${r.hoTen} (${r.maNV})", pad + 72f, y + 41f, pText)

            pText.textAlign = Paint.Align.RIGHT
            pText.textSize = 21f
            pText.color = Color.parseColor("#334155")
            c.drawText("${DmxCalculator.fmtNum(r.thucHien)} / ${DmxCalculator.fmtNum(r.targetCaNhan)}", width - pad - 160f, y + 41f, pText)
            pText.color = if (r.daDat) Color.parseColor("#15803D") else Color.parseColor("#DC2626")
            c.drawText("${DmxCalculator.fmtPct(r.phanTramHT, 1)}${if (r.daDat) " ✓" else ""}", width - pad - 18f, y + 41f, pText)
            pText.textAlign = Paint.Align.LEFT
            y += rowH + 6f
        }

        pText.textAlign = Paint.Align.CENTER
        pText.textSize = 19f
        pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        pText.color = Color.parseColor("#475569")
        c.drawText("$storeName • Chi tiết thi đua theo môn", width / 2f, totalH - 22f, pText)

        return saveAndGetShareUri(context, bmp, "Mon_${breakdown.subject.subjectKey.take(18)}_${dateYmd.replace("-", "")}.png")
    }

    fun exportEventRanking(
        context: Context,
        storeName: String,
        report: EventReportResult,
    ): Uri? {
        val width = 1080
        val pad = 32f
        val headerH = 152f
        val kpiH = 114f
        val rowH = 68f
        val rows = report.rows
        val totalH = (headerH + kpiH + 92f + max(1, rows.size) * (rowH + 6f) + 64f).toInt()

        val bmp = Bitmap.createBitmap(width, totalH, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        c.drawColor(Color.parseColor("#F3F5F9"))

        val pFill = Paint(Paint.ANTI_ALIAS_FLAG)
        val pText = Paint(Paint.ANTI_ALIAS_FLAG)

        pFill.color = Color.parseColor("#1659E8")
        c.drawRect(0f, 0f, width.toFloat(), headerH, pFill)
        pFill.color = Color.parseColor("#FFD914")
        c.drawRect(0f, headerH - 6f, width.toFloat(), headerH, pFill)

        pText.color = Color.WHITE
        pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        pText.textSize = 33f
        c.drawText("🎯 ${report.event.tenEvent.ifBlank { "EVENT NHÂN VIÊN" }}", pad, 62f, pText)
        pText.textSize = 22f
        pText.typeface = Typeface.DEFAULT
        pText.color = Color.parseColor("#E2E8F0")
        val statusStr = if (report.daKetThuc) "Đã kết thúc" else "Còn ${report.soNgayConLai} ngày"
        c.drawText(
            "${report.event.ngayBatDau} → ${report.event.ngayKetThuc} • $statusStr • $storeName",
            pad,
            106f,
            pText
        )

        val kpiTop = headerH + 16f
        val cardW = (width - pad * 2 - 24f) / 3f
        val kpis = listOf(
            Triple("TỔNG DT EVENT", "${DmxCalculator.fmtNum(report.tongDoanhThuSieuThi)} tr", "Target: ${DmxCalculator.fmtNum(report.tongTargetSieuThi)} tr"),
            Triple("% HT EVENT", DmxCalculator.fmtPct(report.phanTramHTTong, 1), "${report.cacNgayCoSo.size}/${report.tongSoNgayEvent} ngày có số"),
            Triple("NV ĐẠT TARGET", "${report.soNVDat}/${report.rows.size} NV", statusStr),
        )
        kpis.forEachIndexed { i, (l, v, s) ->
            val left = pad + i * (cardW + 12f)
            pFill.color = Color.WHITE
            c.drawRoundRect(RectF(left, kpiTop, left + cardW, kpiTop + 102f), 16f, 16f, pFill)
            pText.textSize = 18f
            pText.color = Color.parseColor("#64748B")
            pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            c.drawText(l, left + 16f, kpiTop + 30f, pText)
            pText.textSize = 30f
            pText.color = Color.parseColor("#1659E8")
            c.drawText(v, left + 16f, kpiTop + 66f, pText)
            pText.textSize = 18f
            pText.color = Color.parseColor("#475569")
            pText.typeface = Typeface.DEFAULT
            c.drawText(s, left + 16f, kpiTop + 92f, pText)
        }

        var y = kpiTop + 118f
        pFill.color = Color.parseColor("#FFD914")
        c.drawRoundRect(RectF(pad, y, width - pad, y + 48f), 12f, 12f, pFill)
        pText.color = Color.parseColor("#0F172A")
        pText.textSize = 21f
        pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        c.drawText("#", pad + 18f, y + 32f, pText)
        c.drawText("NHÂN VIÊN", pad + 72f, y + 32f, pText)
        pText.textAlign = Paint.Align.RIGHT
        c.drawText("DT EVENT / TARGET", width - pad - 165f, y + 32f, pText)
        c.drawText("% HT", width - pad - 18f, y + 32f, pText)
        pText.textAlign = Paint.Align.LEFT
        y += 56f

        rows.forEach { r ->
            pFill.color = when {
                r.isTop -> Color.parseColor("#FFFBEB")
                r.isBottom -> Color.parseColor("#FEF2F2")
                else -> Color.WHITE
            }
            c.drawRoundRect(RectF(pad, y, width - pad, y + rowH), 10f, 10f, pFill)

            pText.textSize = 22f
            pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            pText.color = Color.parseColor("#334155")
            c.drawText(r.medalText, pad + 16f, y + 42f, pText)
            pText.color = Color.parseColor("#0F172A")
            c.drawText(r.hoTen, pad + 72f, y + 32f, pText)
            pText.textSize = 17f
            pText.typeface = Typeface.DEFAULT
            pText.color = Color.parseColor("#64748B")
            c.drawText("ID: ${r.maNV} • ${r.soNgayCoSo} ngày có số", pad + 72f, y + 56f, pText)

            pText.textAlign = Paint.Align.RIGHT
            pText.textSize = 21f
            pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            pText.color = Color.parseColor("#0F172A")
            val tgStr = if (r.targetEvent > 0) " / ${DmxCalculator.fmtNum(r.targetEvent)}" else ""
            c.drawText("${DmxCalculator.fmtNum(r.tongDoanhThu)}$tgStr", width - pad - 165f, y + 42f, pText)
            pText.color = when {
                r.daDat -> Color.parseColor("#15803D")
                r.phanTramHT >= 70 -> Color.parseColor("#B45309")
                else -> Color.parseColor("#DC2626")
            }
            c.drawText("${DmxCalculator.fmtPct(r.phanTramHT, 1)}${if (r.daDat) " ✓" else ""}", width - pad - 18f, y + 42f, pText)
            pText.textAlign = Paint.Align.LEFT
            y += rowH + 6f
        }

        pText.textAlign = Paint.Align.CENTER
        pText.textSize = 19f
        pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        pText.color = Color.parseColor("#475569")
        c.drawText("$storeName • Bảng Xếp Hạng Event Nhân Viên", width / 2f, totalH - 22f, pText)

        val safeName = report.event.tenEvent.replace(Regex("[^a-zA-Z0-9_-]"), "_").take(20).ifBlank { "Event" }
        return saveAndGetShareUri(context, bmp, "Event_${safeName}_${report.event.ngayBatDau.replace("-", "")}.png")
    }

    fun exportProvinceVtb(
        context: Context,
        data: DuLieuFileThiDuaTinh,
        selectedProvince: String,
    ): Uri? {
        val width = 1080
        val pad = 32f
        val headerH = 148f
        val rowH = 62f
        val provinces = data.vtbTinh
        val channels = data.vtbKenh.filter {
            selectedProvince.isBlank() || it.tinh.equals(selectedProvince, ignoreCase = true) ||
                DmxCalculator.normalizeKey(it.tinh).contains(DmxCalculator.normalizeKey(selectedProvince))
        }
        val totalRows = max(1, provinces.size) + (if (channels.isNotEmpty()) channels.size + 2 else 0)
        val totalH = (headerH + 92f + totalRows * (rowH + 5f) + 64f).toInt()

        val bmp = Bitmap.createBitmap(width, totalH, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        c.drawColor(Color.parseColor("#F3F5F9"))

        val pFill = Paint(Paint.ANTI_ALIAS_FLAG)
        val pText = Paint(Paint.ANTI_ALIAS_FLAG)

        pFill.color = Color.parseColor("#1659E8")
        c.drawRect(0f, 0f, width.toFloat(), headerH, pFill)
        pFill.color = Color.parseColor("#FFD914")
        c.drawRect(0f, headerH - 6f, width.toFloat(), headerH, pFill)

        pText.color = Color.WHITE
        pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        pText.textSize = 33f
        val modeLabel = if (data.cheDo == "realtime") "VTB REALTIME" else "VTB LŨY KẾ"
        c.drawText("📊 THI ĐUA TỈNH — $modeLabel", pad, 62f, pText)
        pText.textSize = 21f
        pText.typeface = Typeface.DEFAULT
        pText.color = Color.parseColor("#E2E8F0")
        c.drawText(
            "Tỉnh lọc: ${selectedProvince.ifBlank { "Toàn Vùng" }} • ${data.thoiGianBaoCao.ifBlank { data.tenFile }}",
            pad,
            106f,
            pText
        )

        var y = headerH + 18f
        pFill.color = Color.parseColor("#FFD914")
        c.drawRoundRect(RectF(pad, y, width - pad, y + 48f), 12f, 12f, pFill)
        pText.color = Color.parseColor("#0F172A")
        pText.textSize = 20f
        pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        c.drawText("TỈNH / TP (SHOP)", pad + 18f, y + 32f, pText)
        pText.textAlign = Paint.Align.RIGHT
        c.drawText("DT THỰC / TG", width - pad - 340f, y + 32f, pText)
        c.drawText("DK THỰC", width - pad - 180f, y + 32f, pText)
        c.drawText(if (data.coCotQD) "DK QĐ" else "SHOP", width - pad - 18f, y + 32f, pText)
        pText.textAlign = Paint.Align.LEFT
        y += 56f

        provinces.forEach { row ->
            val isSelected = selectedProvince.isNotBlank() &&
                DmxCalculator.normalizeKey(row.tinh).contains(DmxCalculator.normalizeKey(selectedProvince))
            pFill.color = if (isSelected) Color.parseColor("#EFF6FF") else Color.WHITE
            c.drawRoundRect(RectF(pad, y, width - pad, y + rowH), 10f, 10f, pFill)
            pText.textSize = 21f
            pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            pText.color = if (isSelected) Color.parseColor("#1659E8") else Color.parseColor("#0F172A")
            c.drawText("${row.tinh} (${row.slShop})", pad + 18f, y + 39f, pText)

            pText.textAlign = Paint.Align.RIGHT
            pText.color = Color.parseColor("#334155")
            c.drawText("${DmxCalculator.fmtNum(row.dtThuc, 0)} / ${DmxCalculator.fmtNum(row.targetThuc, 0)}", width - pad - 340f, y + 39f, pText)
            val pctThuc = row.dkHTThuc * 100.0
            pText.color = if (pctThuc >= 100.0) Color.parseColor("#15803D") else Color.parseColor("#DC2626")
            c.drawText(DmxCalculator.fmtPct(pctThuc, 1), width - pad - 180f, y + 39f, pText)
            if (data.coCotQD) {
                val pctQD = row.dkHTQD * 100.0
                pText.color = if (pctQD >= 100.0) Color.parseColor("#15803D") else Color.parseColor("#DC2626")
                c.drawText(DmxCalculator.fmtPct(pctQD, 1), width - pad - 18f, y + 39f, pText)
            } else {
                pText.color = Color.parseColor("#475569")
                c.drawText("${row.slShop}", width - pad - 18f, y + 39f, pText)
            }
            pText.textAlign = Paint.Align.LEFT
            y += rowH + 5f
        }

        if (channels.isNotEmpty()) {
            y += 16f
            pFill.color = Color.parseColor("#1659E8")
            c.drawRoundRect(RectF(pad, y, width - pad, y + 46f), 10f, 10f, pFill)
            pText.color = Color.WHITE
            pText.textSize = 20f
            pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            c.drawText("CHI TIẾT KÊNH (${selectedProvince.ifBlank { "Vùng" }})", pad + 18f, y + 31f, pText)
            y += 54f

            channels.forEach { k ->
                pFill.color = Color.WHITE
                c.drawRoundRect(RectF(pad, y, width - pad, y + rowH), 10f, 10f, pFill)
                pText.textSize = 21f
                pText.color = Color.parseColor("#0F172A")
                c.drawText("${k.tinh} • ${k.kenh}", pad + 18f, y + 39f, pText)
                pText.textAlign = Paint.Align.RIGHT
                pText.color = Color.parseColor("#334155")
                c.drawText("${DmxCalculator.fmtNum(k.dtThuc, 0)} / ${DmxCalculator.fmtNum(k.targetThuc, 0)}", width - pad - 340f, y + 39f, pText)
                val pct = k.dkHTThuc * 100.0
                pText.color = if (pct >= 100.0) Color.parseColor("#15803D") else Color.parseColor("#DC2626")
                c.drawText(DmxCalculator.fmtPct(pct, 1), width - pad - 180f, y + 39f, pText)
                if (data.coCotQD) {
                    val pq = k.dkHTQD * 100.0
                    pText.color = if (pq >= 100.0) Color.parseColor("#15803D") else Color.parseColor("#DC2626")
                    c.drawText(DmxCalculator.fmtPct(pq, 1), width - pad - 18f, y + 39f, pText)
                }
                pText.textAlign = Paint.Align.LEFT
                y += rowH + 5f
            }
        }

        pText.textAlign = Paint.Align.CENTER
        pText.textSize = 19f
        pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        pText.color = Color.parseColor("#475569")
        c.drawText("Thi Đua Tỉnh VTB • ĐMX Hub Android", width / 2f, totalH - 22f, pText)

        return saveAndGetShareUri(context, bmp, "VTB_${data.cheDo}_${System.currentTimeMillis() % 100000}.png")
    }

    fun exportInventoryTable(
        context: Context,
        storeName: String,
        rows: List<DongTonKhoChuan>,
        groupLabel: String,
        statusLabel: String,
        storeQuery: String,
    ): Uri? {
        val width = 1140
        val pad = 28f
        val headerH = 140f
        val rowH = 60f
        val displayRows = rows.take(60)
        val totalH = (headerH + 74f + max(1, displayRows.size) * (rowH + 4f) + 60f).toInt()

        val bmp = Bitmap.createBitmap(width, totalH, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        c.drawColor(Color.parseColor("#F3F5F9"))

        val pFill = Paint(Paint.ANTI_ALIAS_FLAG)
        val pText = Paint(Paint.ANTI_ALIAS_FLAG)

        pFill.color = Color.parseColor("#1659E8")
        c.drawRect(0f, 0f, width.toFloat(), headerH, pFill)
        pFill.color = Color.parseColor("#FFD914")
        c.drawRect(0f, headerH - 6f, width.toFloat(), headerH, pFill)

        pText.color = Color.WHITE
        pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        pText.textSize = 33f
        c.drawText("📦 BÁO CÁO TỒN KHO — $groupLabel", pad, 58f, pText)
        pText.textSize = 21f
        pText.typeface = Typeface.DEFAULT
        pText.color = Color.parseColor("#E2E8F0")
        val stTxt = storeQuery.ifBlank { "Tất cả siêu thị" }
        c.drawText("ST: $stTxt • Trạng thái: $statusLabel • ${displayRows.size} dòng", pad, 102f, pText)

        var y = headerH + 16f
        pFill.color = Color.parseColor("#FFD914")
        c.drawRoundRect(RectF(pad, y, width - pad, y + 48f), 10f, 10f, pFill)
        pText.color = Color.parseColor("#0F172A")
        pText.textSize = 19f
        pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        c.drawText("MÃ SP", pad + 14f, y + 32f, pText)
        c.drawText("TÊN SẢN PHẨM", pad + 170f, y + 32f, pText)
        c.drawText("TRẠNG THÁI", width - pad - 240f, y + 32f, pText)
        pText.textAlign = Paint.Align.RIGHT
        c.drawText("SL TỒN", width - pad - 14f, y + 32f, pText)
        pText.textAlign = Paint.Align.LEFT
        y += 54f

        displayRows.forEachIndexed { idx, r ->
            pFill.color = if (idx % 2 == 0) Color.WHITE else Color.parseColor("#F8FAFC")
            c.drawRoundRect(RectF(pad, y, width - pad, y + rowH), 8f, 8f, pFill)
            pText.textSize = 19f
            pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            pText.color = Color.parseColor("#1E3A8A")
            c.drawText(r.maSP.take(15), pad + 14f, y + 37f, pText)
            pText.color = Color.parseColor("#0F172A")
            c.drawText(r.tenSP.take(44), pad + 170f, y + 37f, pText)
            pText.color = Color.parseColor("#475569")
            pText.typeface = Typeface.DEFAULT
            c.drawText(r.trangThai.take(14), width - pad - 240f, y + 37f, pText)
            pText.textAlign = Paint.Align.RIGHT
            pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            pText.color = Color.parseColor("#1659E8")
            c.drawText(r.soLuong, width - pad - 14f, y + 37f, pText)
            pText.textAlign = Paint.Align.LEFT
            y += rowH + 4f
        }

        pText.textAlign = Paint.Align.CENTER
        pText.textSize = 19f
        pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        pText.color = Color.parseColor("#475569")
        c.drawText("$storeName • ĐMX Hub Android", width / 2f, totalH - 20f, pText)

        return saveAndGetShareUri(context, bmp, "TonKho_${System.currentTimeMillis() % 100000}.png")
    }

    fun exportOrdersByArea(
        context: Context,
        storeName: String,
        title: String,
        industryFilter: String,
        communes: List<ThongKeXaPhuong>,
        hasPrice: Boolean,
    ): Uri? {
        val width = 1040
        val pad = 30f
        val headerH = 148f
        val rowH = 62f
        val list = communes.take(40)
        val totalH = (headerH + 74f + max(1, list.size) * (rowH + 5f) + 60f).toInt()

        val bmp = Bitmap.createBitmap(width, totalH, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        c.drawColor(Color.parseColor("#F3F5F9"))

        val pFill = Paint(Paint.ANTI_ALIAS_FLAG)
        val pText = Paint(Paint.ANTI_ALIAS_FLAG)

        pFill.color = Color.parseColor("#1659E8")
        c.drawRect(0f, 0f, width.toFloat(), headerH, pFill)
        pFill.color = Color.parseColor("#FFD914")
        c.drawRect(0f, headerH - 6f, width.toFloat(), headerH, pFill)

        pText.color = Color.WHITE
        pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        pText.textSize = 32f
        c.drawText("📍 XẾP HẠNG ĐƠN HÀNG THEO XÃ / PHƯỜNG", pad, 58f, pText)
        pText.textSize = 21f
        pText.typeface = Typeface.DEFAULT
        pText.color = Color.parseColor("#E2E8F0")
        c.drawText("Ngành hàng: $industryFilter • ${title.take(36)}", pad, 104f, pText)

        var y = headerH + 16f
        pFill.color = Color.parseColor("#FFD914")
        c.drawRoundRect(RectF(pad, y, width - pad, y + 48f), 10f, 10f, pFill)
        pText.color = Color.parseColor("#0F172A")
        pText.textSize = 20f
        pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        c.drawText("#", pad + 16f, y + 32f, pText)
        c.drawText("XÃ / PHƯỜNG", pad + 68f, y + 32f, pText)
        pText.textAlign = Paint.Align.RIGHT
        c.drawText("SỐ ĐƠN / SL", width - pad - (if (hasPrice) 210f else 18f), y + 32f, pText)
        if (hasPrice) c.drawText("DOANH THU", width - pad - 18f, y + 32f, pText)
        pText.textAlign = Paint.Align.LEFT
        y += 54f

        val k = if (list.size >= 4) max(1, min(5, list.size / 4)) else 0
        list.forEachIndexed { idx, xa ->
            val isTop = k > 0 && idx < k
            val isBot = k > 0 && idx >= list.size - k
            pFill.color = when {
                isTop -> Color.parseColor("#ECFDF5")
                isBot -> Color.parseColor("#FEF2F2")
                else -> Color.WHITE
            }
            c.drawRoundRect(RectF(pad, y, width - pad, y + rowH), 10f, 10f, pFill)
            pText.textSize = 21f
            pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            pText.color = Color.parseColor("#334155")
            c.drawText("${idx + 1}", pad + 16f, y + 39f, pText)
            pText.color = Color.parseColor("#0F172A")
            c.drawText(xa.xaPhuong.take(34), pad + 68f, y + 39f, pText)
            pText.textAlign = Paint.Align.RIGHT
            pText.color = if (isTop) Color.parseColor("#15803D") else if (isBot) Color.parseColor("#DC2626") else Color.parseColor("#1E3A8A")
            c.drawText("${xa.soDon} đơn (${xa.tongSoLuong} SP)", width - pad - (if (hasPrice) 210f else 18f), y + 39f, pText)
            if (hasPrice) {
                pText.color = Color.parseColor("#0F172A")
                c.drawText(xa.tongDoanhThu?.let { OrdersByAreaParser.formatCurrencyVnd(it) } ?: "--", width - pad - 18f, y + 39f, pText)
            }
            pText.textAlign = Paint.Align.LEFT
            y += rowH + 5f
        }

        pText.textAlign = Paint.Align.CENTER
        pText.textSize = 19f
        pText.typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        pText.color = Color.parseColor("#475569")
        c.drawText("$storeName • Đơn hàng theo Xã / Phường", width / 2f, totalH - 20f, pText)

        return saveAndGetShareUri(context, bmp, "DonHangXa_${System.currentTimeMillis() % 100000}.png")
    }
}
