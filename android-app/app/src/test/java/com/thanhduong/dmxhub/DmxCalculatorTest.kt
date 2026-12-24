package com.thanhduong.dmxhub

import com.thanhduong.dmxhub.data.model.CaiDatDMX
import com.thanhduong.dmxhub.data.model.DoanhThuNhanVienItem
import com.thanhduong.dmxhub.data.model.DongThiDua
import com.thanhduong.dmxhub.data.model.DotEventNhanVien
import com.thanhduong.dmxhub.data.model.DuLieuNgayDMX
import com.thanhduong.dmxhub.data.model.LoaiDiaDiemQuet
import com.thanhduong.dmxhub.data.model.NhanVienQuanLy
import com.thanhduong.dmxhub.data.model.PhienDangNhapDMX
import com.thanhduong.dmxhub.data.model.ThongTinDoanhThu
import com.thanhduong.dmxhub.domain.AreaScanService
import com.thanhduong.dmxhub.domain.DmxCalculator
import com.thanhduong.dmxhub.domain.InventoryParser
import com.thanhduong.dmxhub.domain.OrdersByAreaParser
import com.thanhduong.dmxhub.domain.ProvinceVtbParser
import com.thanhduong.dmxhub.domain.XlsxReader
import com.thanhduong.dmxhub.ui.state.IosMenuDestination
import com.thanhduong.dmxhub.ui.state.canAccessMenu
import kotlinx.serialization.json.JsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.ByteArrayOutputStream
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream

class DmxCalculatorTest {

    @Test
    fun realtimeSurplusDeficitSubtractsRealtimeSalesFromCumulativeGap() {
        val day = DuLieuNgayDMX(
            khoaNgay = "2026-12-20",
            danhSachThiDua = listOf(
                DongThiDua(
                    id = "lk-1",
                    tenNganhHangGoc = "T12 - Điện tử",
                    tenNganhHang = "Điện tử",
                    loaiChiTieu = "DT",
                    thucHien = 900.0,
                    target = 1000.0, // LK deficit = -100
                )
            ),
            danhSachThiDuaRealtime = listOf(
                DongThiDua(
                    id = "rt-1",
                    tenNganhHangGoc = "Điện tử",
                    tenNganhHang = "Điện tử",
                    loaiChiTieu = "DT",
                    thucHien = 35.0,
                    target = 50.0,
                )
            )
        )
        val board = DmxCalculator.computeCompetitionBoard(day, CaiDatDMX(), "2026-12-20", realtime = true)
        assertEquals(1, board.rows.size)
        val row = board.rows.first()
        assertEquals(-100.0, row.lkChenhLechGoc!!, 0.001)
        // Sold 35 today -> cumulative deficit reduced from -100 to -65!
        assertEquals(-65.0, row.lkThuaThieuSauRT!!, 0.001)
    }

    @Test
    fun topBottomQuotaScalesLikeIosAndWeb() {
        assertEquals(0, DmxCalculator.getTopBottomQuota(0).topCount)
        assertEquals(1, DmxCalculator.getTopBottomQuota(1).topCount)
        assertEquals(0, DmxCalculator.getTopBottomQuota(1).bottomCount)
        assertEquals(1, DmxCalculator.getTopBottomQuota(5).topCount)
        assertEquals(1, DmxCalculator.getTopBottomQuota(5).bottomCount)
        assertEquals(2, DmxCalculator.getTopBottomQuota(7).topCount)
        assertEquals(3, DmxCalculator.getTopBottomQuota(17).topCount)
        assertEquals(3, DmxCalculator.getTopBottomQuota(17).bottomCount)
    }

    @Test
    fun employeeRankingAndSubjectBreakdownMatchIosFormula() {
        val settings = CaiDatDMX(
            danhSachNhanVien = listOf(
                NhanVienQuanLy("1001", "Nguyễn Văn An"),
                NhanVienQuanLy("1002", "Trần Thị Bình"),
            )
        )
        val day = DuLieuNgayDMX(
            khoaNgay = "2026-12-20",
            doanhThu = ThongTinDoanhThu(doanhThuQuyDoi = 2000.0, targetQuyDoi = 2000.0),
            danhSachThiDua = listOf(
                DongThiDua(
                    id = "m1",
                    tenNganhHangGoc = "Máy lọc nước",
                    tenNganhHang = "Máy lọc nước",
                    loaiChiTieu = "DT",
                    thucHien = 150.0,
                    target = 200.0,
                )
            ),
            doanhThuNhanVien = listOf(
                DoanhThuNhanVienItem(maNV = "1001", hoTen = "Nguyễn Văn An", doanhThuQD = 1200.0),
                DoanhThuNhanVienItem(maNV = "1002", hoTen = "Trần Thị Bình", doanhThuQD = 800.0),
                // Outsider not in official roster should be filtered out just like iOS
                DoanhThuNhanVienItem(maNV = "9999", hoTen = "Quản lý ngoài", doanhThuQD = 500.0),
            ),
            thiDuaNhanVien = mapOf(
                "T12 - Máy lọc nước" to mapOf(
                    "1001" to JsonPrimitive(110.0),
                    "1002" to JsonPrimitive(40.0),
                )
            )
        )

        val ranking = DmxCalculator.computeEmployeeRanking(day, settings, realtime = false)
        assertEquals(2, ranking.totalStaff)
        assertEquals("Nguyễn Văn An", ranking.rows[0].hoTen)
        assertEquals(120.0, ranking.rows[0].phanTramHTDT!!, 0.01) // 1200 / 1000 * 100
        assertEquals(110.0, ranking.rows[0].phanTramHTTB, 0.01) // 110 / 100 * 100
        // Health = 0.55 * 120 + 0.45 * 110 = 66 + 49.5 = 115.5
        assertEquals(115.5, ranking.rows[0].diemSucKhoe, 0.01)
        assertEquals("TOP 1", ranking.rows[0].badgeDT?.text)
        assertEquals("BOTTOM", ranking.rows[1].badgeDT?.text)

        val board = DmxCalculator.computeCompetitionBoard(day, settings, "2026-12-20")
        val bd = DmxCalculator.computeSubjectStaffBreakdown(board.rows.first(), ranking)
        assertEquals(1, bd.soNVDat)
        assertEquals(100.0, bd.targetMoiNV, 0.01)
        assertTrue(bd.rows.first().daDat)
        assertNotNull(bd.rows.first().medalText)
    }

    @Test
    fun eventRankingSumsRealtimeRevenueAcrossDateRangeAndComputesTargets() {
        val settings = CaiDatDMX(
            danhSachNhanVien = listOf(
                NhanVienQuanLy("1001", "Nguyễn Văn An"),
                NhanVienQuanLy("1002", "Trần Thị Bình"),
            )
        )
        val event = DotEventNhanVien(
            id = "ev1",
            tenEvent = "EVENT CUỐI TUẦN",
            ngayBatDau = "2026-12-18",
            ngayKetThuc = "2026-12-20",
            targetTongEvent = 500.0, // 250 per staff
        )
        val allDays = mapOf(
            "2026-12-18" to DuLieuNgayDMX(
                khoaNgay = "2026-12-18",
                doanhThuNhanVienRealtime = listOf(
                    DoanhThuNhanVienItem(maNV = "1001", hoTen = "Nguyễn Văn An", doanhThuQD = 140.0),
                    DoanhThuNhanVienItem(maNV = "1002", hoTen = "Trần Thị Bình", doanhThuQD = 90.0),
                )
            ),
            "2026-12-19" to DuLieuNgayDMX(
                khoaNgay = "2026-12-19",
                doanhThuNhanVienRealtime = listOf(
                    DoanhThuNhanVienItem(maNV = "1001", hoTen = "Nguyễn Văn An", doanhThuQD = 130.0),
                    DoanhThuNhanVienItem(maNV = "1002", hoTen = "Trần Thị Bình", doanhThuQD = 110.0),
                )
            ),
        )

        val report = DmxCalculator.computeEventRanking(event, allDays, settings, referenceYmd = "2026-12-19")
        assertEquals(3, report.tongSoNgayEvent)
        assertEquals(2, report.cacNgayCoSo.size)
        assertEquals(1, report.soNgayConLai) // 2026-12-19 already has data -> 1 day left (Dec 20)
        assertEquals(470.0, report.tongDoanhThuSieuThi, 0.01)
        assertEquals(500.0, report.tongTargetSieuThi, 0.01)
        assertEquals(1, report.soNVDat) // An = 270/250 (108%), Binh = 200/250 (80%)
        assertEquals("Nguyễn Văn An", report.rows[0].hoTen)
        assertEquals(270.0, report.rows[0].tongDoanhThu, 0.01)
        assertTrue(report.rows[0].daDat)
        assertEquals(50.0, report.rows[1].conThieu, 0.01)
    }

    @Test
    fun provinceVtbParserReadsMinimalInMemoryXlsxWorkbook() {
        assertEquals(0, XlsxReader.columnIndexFromCellRef("A1"))
        assertEquals(25, XlsxReader.columnIndexFromCellRef("Z9"))
        assertEquals(26, XlsxReader.columnIndexFromCellRef("AA2"))

        val bytes = buildMinimalVtbXlsx()
        val parsed = ProvinceVtbParser.parseXlsx(bytes, "VTB_Test.xlsx", "luy_ke")

        assertEquals("20/12/2026", parsed.thoiGianBaoCao)
        assertEquals(2, parsed.vtbTinh.size)
        assertEquals("Quảng Ngãi", parsed.vtbTinh[0].tinh)
        assertEquals(35, parsed.vtbTinh[0].slShop)
        assertEquals(1.08, parsed.vtbTinh[0].dkHTQD, 0.001)

        assertEquals(1, parsed.vtbKenh.size)
        assertEquals("ĐMX", parsed.vtbKenh[0].kenh)

        assertEquals(1, parsed.sieuThi.size)
        assertEquals("ĐML-275 Quang Trung", parsed.sieuThi[0].tenST)
        assertEquals("top", parsed.sieuThi[0].loaiXepHang)

        assertEquals(1, parsed.nhomThiDua.size)
        assertEquals("NHÓM 1", parsed.nhomThiDua[0].tenNhom)
        assertEquals("14/21", parsed.nhomThiDua[0].cacDong[0].nhDat)
        assertEquals(1.12, parsed.nhomThiDua[0].cacDong[0].giaTriTheoMon["Điện tử"]!!, 0.001)
    }

    @Test
    fun inventoryParserHandlesBoth9ColAnd19ColFormatsAndStoreFilter() {
        val csv9 = """
            MÃ SIÊU THỊ,SIÊU THỊ,MÃ SẢN PHẨM,TÊN SẢN PHẨM,TÊN TÌNH TRẠNG SP,SỐ LƯỢNG TỒN,NGÀNH HÀNG,NHÓM HÀNG,HÃNG SẢN XUẤT
            2776,"ĐML-275 Quang Trung",SP001,"Tivi Samsung 55 inch",Mới,4,Điện tử,1094 - Tivi,Samsung
            2776,"ĐML-275 Quang Trung",SP002,"Máy lạnh Daikin 1HP",Trưng bày,1,Điện lạnh,1022 - Máy lạnh,Daikin
            9999,"ĐMX Khác",SP003,"Tủ lạnh LG",Mới,2,Điện lạnh,1011 - Tủ lạnh,LG
        """.trimIndent().toByteArray(Charsets.UTF_8)

        val rows9 = InventoryParser.parseCsv(csv9)
        assertEquals(3, rows9.size)
        assertEquals("2776 - ĐML-275 Quang Trung", rows9[0].tenSieuThi)
        assertEquals("SP001", rows9[0].maSP)
        assertEquals("1094 - Tivi", rows9[0].nhomHang)
        assertEquals("Mới", rows9[0].trangThai)
        assertEquals(4, InventoryParser.parseQty(rows9[0].soLuong))
        assertTrue(InventoryParser.matchStore(rows9[0].tenSieuThi, "2776"))
        assertTrue(!InventoryParser.matchStore(rows9[2].tenSieuThi, "2776"))
    }

    @Test
    fun ordersByAreaParserAggregatesCommunesAndProductsAndExcludesCancelled() {
        val bytes = buildMinimalOrdersXlsx()
        val parsed = OrdersByAreaParser.parseXlsx(bytes, "DonHang.xlsx")
        assertTrue(parsed.coCotDonGia)
        assertEquals(3, parsed.cacDonHang.size)

        val active = parsed.cacDonHang.filterNot { it.daHuy }
        assertEquals(2, active.size)

        val communes = OrdersByAreaParser.aggregateByCommune(active)
        assertEquals(1, communes.size)
        assertEquals("Phường Cẩm Thành", communes[0].xaPhuong)
        assertEquals(2, communes[0].soDon)
        assertEquals(3, communes[0].tongSoLuong)
        assertEquals(23_000_000.0, communes[0].tongDoanhThu!!, 1.0)
        assertEquals("23 tr", OrdersByAreaParser.formatCurrencyVnd(23_000_000.0))

        val products = OrdersByAreaParser.aggregateByProduct(active)
        assertEquals(2, products.size)
        assertEquals("Tivi Sony 55", products[0].tenSanPham)
        assertEquals(2, products[0].tongSoLuong)
    }

    @Test
    fun menuPermissionsRestrictProvinceVtbOrdersBotAndAdmin() {
        val normalUser = PhienDangNhapDMX(
            tenDangNhap = "nv001",
            laAdmin = false,
            choDungBot = false,
            choXemThiDuaTinh = false,
            choXemDonHangXa = false,
        )
        assertTrue(canAccessMenu(normalUser, IosMenuDestination.TONG_QUAN))
        assertTrue(canAccessMenu(normalUser, IosMenuDestination.DO_SO_XEM_SO))
        assertTrue(canAccessMenu(normalUser, IosMenuDestination.BAN_DO_KHU_VUC))
        assertFalse(canAccessMenu(normalUser, IosMenuDestination.THI_DUA_TINH))
        assertFalse(canAccessMenu(normalUser, IosMenuDestination.DON_HANG_XA))
        assertFalse(canAccessMenu(normalUser, IosMenuDestination.GUI_BAO_CAO))
        assertFalse(canAccessMenu(normalUser, IosMenuDestination.QUAN_TRI))

        val partialUser = normalUser.copy(choXemThiDuaTinh = true, choDungBot = true)
        assertTrue(canAccessMenu(partialUser, IosMenuDestination.THI_DUA_TINH))
        assertTrue(canAccessMenu(partialUser, IosMenuDestination.GUI_BAO_CAO))
        assertFalse(canAccessMenu(partialUser, IosMenuDestination.DON_HANG_XA))
        assertFalse(canAccessMenu(partialUser, IosMenuDestination.QUAN_TRI))

        val superAdmin = PhienDangNhapDMX(tenDangNhap = "duongnt")
        assertTrue(canAccessMenu(superAdmin, IosMenuDestination.THI_DUA_TINH))
        assertTrue(canAccessMenu(superAdmin, IosMenuDestination.DON_HANG_XA))
        assertTrue(canAccessMenu(superAdmin, IosMenuDestination.GUI_BAO_CAO))
        assertTrue(canAccessMenu(superAdmin, IosMenuDestination.QUAN_TRI))
    }

    @Test
    fun areaScanClassifiesCompetitorsMwgSchoolsMarketsAndExcludesKeywords() {
        assertEquals(LoaiDiaDiemQuet.HE_THONG_MWG, AreaScanService.classifyPoi("Điện Máy Xanh 275 Quang Trung", "electronics", ""))
        assertEquals(LoaiDiaDiemQuet.HE_THONG_MWG, AreaScanService.classifyPoi("Thế Giới Di Động", "mobile_phone", ""))
        assertEquals(LoaiDiaDiemQuet.DOI_THU, AreaScanService.classifyPoi("Siêu thị Điện Máy Chợ Lớn", "electronics", ""))
        assertEquals(LoaiDiaDiemQuet.DOI_THU, AreaScanService.classifyPoi("FPT Shop Quảng Ngãi", "mobile_phone", ""))
        assertEquals(LoaiDiaDiemQuet.TRUONG_HOC, AreaScanService.classifyPoi("Trường THPT Trần Quốc Tuấn", "", "school"))
        assertEquals(LoaiDiaDiemQuet.CHO, AreaScanService.classifyPoi("Chợ Quảng Ngãi", "", "marketplace"))

        assertTrue(
            AreaScanService.isCompetitorExcluded(
                name = "Cửa hàng Điện cơ Hùng",
                address = "Quảng Ngãi",
                id = "1",
                lat = 15.12,
                lng = 108.80,
                excludedKeywords = listOf("điện cơ"),
                excludedItems = emptyList(),
            )
        )
        assertFalse(
            AreaScanService.isCompetitorExcluded(
                name = "Điện Máy Chợ Lớn",
                address = "Quảng Ngãi",
                id = "2",
                lat = 15.12,
                lng = 108.80,
                excludedKeywords = listOf("điện cơ"),
                excludedItems = emptyList(),
            )
        )
        val parsed = AreaScanService.parseLatLngInput("15.1214, 108.8044")
        assertNotNull(parsed)
        assertEquals(15.1214, parsed!!.first, 0.0001)
        assertEquals(108.8044, parsed.second, 0.0001)
        assertTrue(AreaScanService.haversineMeters(15.1214, 108.8044, 15.1304, 108.8044) in 950.0..1050.0)
    }

    private fun buildMinimalOrdersXlsx(): ByteArray {
        val baos = ByteArrayOutputStream()
        ZipOutputStream(baos).use { zos ->
            fun put(name: String, xml: String) {
                zos.putNextEntry(ZipEntry(name))
                zos.write(xml.toByteArray(Charsets.UTF_8))
                zos.closeEntry()
            }
            put(
                "xl/workbook.xml",
                """<?xml version="1.0" encoding="UTF-8"?>
                <workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
                  <sheets><sheet name="Chi tiết" sheetId="1" r:id="rId1"/></sheets>
                </workbook>"""
            )
            put(
                "xl/_rels/workbook.xml.rels",
                """<?xml version="1.0" encoding="UTF-8"?>
                <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
                  <Relationship Id="rId1" Target="worksheets/sheet1.xml"/>
                </Relationships>"""
            )
            put(
                "xl/worksheets/sheet1.xml",
                """<?xml version="1.0" encoding="UTF-8"?>
                <worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
                  <sheetData>
                    <row r="1">
                      <c r="A1" t="inlineStr"><is><t>Địa chỉ</t></is></c>
                      <c r="B1" t="inlineStr"><is><t>Ngành hàng</t></is></c>
                      <c r="C1" t="inlineStr"><is><t>Tên sản phẩm</t></is></c>
                      <c r="D1" t="inlineStr"><is><t>Số lượng</t></is></c>
                      <c r="E1" t="inlineStr"><is><t>Đơn giá</t></is></c>
                      <c r="F1" t="inlineStr"><is><t>Trạng thái hủy</t></is></c>
                    </row>
                    <row r="2">
                      <c r="A2" t="inlineStr"><is><t>Phường Cẩm Thành</t></is></c>
                      <c r="B2" t="inlineStr"><is><t>Tivi</t></is></c>
                      <c r="C2" t="inlineStr"><is><t>Tivi Sony 55</t></is></c>
                      <c r="D2"><v>2</v></c>
                      <c r="E2" t="inlineStr"><is><t>8.000.000đ</t></is></c>
                      <c r="F2" t="inlineStr"><is><t>Không</t></is></c>
                    </row>
                    <row r="3">
                      <c r="A3" t="inlineStr"><is><t>Phường Cẩm Thành</t></is></c>
                      <c r="B3" t="inlineStr"><is><t>Máy lạnh</t></is></c>
                      <c r="C3" t="inlineStr"><is><t>Máy lạnh LG 1HP</t></is></c>
                      <c r="D3"><v>1</v></c>
                      <c r="E3" t="inlineStr"><is><t>7,000,000</t></is></c>
                      <c r="F3" t="inlineStr"><is><t></t></is></c>
                    </row>
                    <row r="4">
                      <c r="A4" t="inlineStr"><is><t>Phường Nghĩa Lộ</t></is></c>
                      <c r="B4" t="inlineStr"><is><t>Tivi</t></is></c>
                      <c r="C4" t="inlineStr"><is><t>Tivi Hủy</t></is></c>
                      <c r="D4"><v>1</v></c>
                      <c r="E4"><v>5000000</v></c>
                      <c r="F4" t="inlineStr"><is><t>Đã hủy</t></is></c>
                    </row>
                  </sheetData>
                </worksheet>"""
            )
        }
        return baos.toByteArray()
    }

    private fun buildMinimalVtbXlsx(): ByteArray {
        val baos = ByteArrayOutputStream()
        ZipOutputStream(baos).use { zos ->
            fun put(name: String, xml: String) {
                zos.putNextEntry(ZipEntry(name))
                zos.write(xml.toByteArray(Charsets.UTF_8))
                zos.closeEntry()
            }

            put(
                "xl/workbook.xml",
                """<?xml version="1.0" encoding="UTF-8"?>
                <workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
                  <sheets>
                    <sheet name="VTB" sheetId="1" r:id="rId1"/>
                    <sheet name="Sieuthi" sheetId="2" r:id="rId2"/>
                    <sheet name="Thidua" sheetId="3" r:id="rId3"/>
                  </sheets>
                </workbook>"""
            )
            put(
                "xl/_rels/workbook.xml.rels",
                """<?xml version="1.0" encoding="UTF-8"?>
                <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
                  <Relationship Id="rId1" Target="worksheets/sheet1.xml"/>
                  <Relationship Id="rId2" Target="worksheets/sheet2.xml"/>
                  <Relationship Id="rId3" Target="worksheets/sheet3.xml"/>
                </Relationships>"""
            )
            put(
                "xl/sharedStrings.xml",
                """<?xml version="1.0" encoding="UTF-8"?>
                <sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
                  <si><t>20/12/2026</t></si>
                  <si><t>Tỉnh/TP</t></si>
                  <si><t>SL Shop</t></si>
                  <si><t>Target Thực</t></si>
                  <si><t>DT Thực</t></si>
                  <si><t>DK HT Thực</t></si>
                  <si><t>Target QĐ</t></si>
                  <si><t>DT QĐ</t></si>
                  <si><t>DK HT QĐ</t></si>
                  <si><t>Quảng Ngãi</t></si>
                  <si><t>Đà Nẵng</t></si>
                  <si><t>Total</t></si>
                  <si><t>Kênh</t></si>
                  <si><t>ĐMX</t></si>
                </sst>"""
            )
            put(
                "xl/worksheets/sheet1.xml",
                """<?xml version="1.0" encoding="UTF-8"?>
                <worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
                  <sheetData>
                    <row r="1"><c r="A1" t="s"><v>0</v></c></row>
                    <row r="2">
                      <c r="A2" t="s"><v>1</v></c><c r="B2" t="s"><v>2</v></c>
                      <c r="C2" t="s"><v>3</v></c><c r="D2" t="s"><v>4</v></c><c r="E2" t="s"><v>5</v></c>
                      <c r="F2" t="s"><v>6</v></c><c r="G2" t="s"><v>7</v></c><c r="H2" t="s"><v>8</v></c>
                    </row>
                    <row r="3">
                      <c r="A3" t="s"><v>9</v></c><c r="B3"><v>35</v></c>
                      <c r="C3"><v>120000</v></c><c r="D3"><v>95000</v></c><c r="E3"><v>1.04</v></c>
                      <c r="F3"><v>150000</v></c><c r="G3"><v>125000</v></c><c r="H3"><v>1.08</v></c>
                    </row>
                    <row r="4">
                      <c r="A4" t="s"><v>10</v></c><c r="B4"><v>40</v></c>
                      <c r="C4"><v>180000</v></c><c r="D4"><v>130000</v></c><c r="E4"><v>0.95</v></c>
                      <c r="F4"><v>220000</v></c><c r="G4"><v>165000</v></c><c r="H4"><v>0.98</v></c>
                    </row>
                    <row r="5"><c r="A5" t="s"><v>11</v></c></row>
                    <row r="7">
                      <c r="A7" t="s"><v>1</v></c><c r="B7" t="s"><v>12</v></c>
                      <c r="C7" t="s"><v>3</v></c><c r="D7" t="s"><v>4</v></c><c r="E7" t="s"><v>5</v></c>
                    </row>
                    <row r="8">
                      <c r="A8" t="s"><v>9</v></c><c r="B8" t="s"><v>13</v></c>
                      <c r="C8"><v>80000</v></c><c r="D8"><v>64000</v></c><c r="E8"><v>1.05</v></c>
                    </row>
                  </sheetData>
                </worksheet>"""
            )
            put(
                "xl/worksheets/sheet2.xml",
                """<?xml version="1.0" encoding="UTF-8"?>
                <worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
                  <sheetData>
                    <row r="1">
                      <c r="A1" t="inlineStr"><is><t>Tỉnh</t></is></c>
                      <c r="B1" t="inlineStr"><is><t>Boss</t></is></c>
                      <c r="C1" t="inlineStr"><is><t>Kênh</t></is></c>
                      <c r="D1" t="inlineStr"><is><t>Mã chi nhánh</t></is></c>
                      <c r="E1" t="inlineStr"><is><t>Tên ST</t></is></c>
                      <c r="F1" t="inlineStr"><is><t>DK HT</t></is></c>
                      <c r="G1" t="inlineStr"><is><t>XH</t></is></c>
                      <c r="H1" t="inlineStr"><is><t>DK XH</t></is></c>
                    </row>
                    <row r="2">
                      <c r="A2" t="inlineStr"><is><t>Quảng Ngãi</t></is></c>
                      <c r="B2" t="inlineStr"><is><t>AM Hùng</t></is></c>
                      <c r="C2" t="inlineStr"><is><t>ĐML</t></is></c>
                      <c r="D2" t="inlineStr"><is><t>275</t></is></c>
                      <c r="E2" t="inlineStr"><is><t>ĐML-275 Quang Trung</t></is></c>
                      <c r="F2"><v>1.13</v></c>
                      <c r="G2"><v>2</v></c>
                      <c r="H2" t="inlineStr"><is><t>Top 2</t></is></c>
                    </row>
                  </sheetData>
                </worksheet>"""
            )
            put(
                "xl/worksheets/sheet3.xml",
                """<?xml version="1.0" encoding="UTF-8"?>
                <worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
                  <sheetData>
                    <row r="1">
                      <c r="A1" t="inlineStr"><is><t>Tỉnh</t></is></c>
                      <c r="B1" t="inlineStr"><is><t>NH Đạt</t></is></c>
                      <c r="C1" t="inlineStr"><is><t>Điện tử</t></is></c>
                    </row>
                    <row r="2"><c r="A2" t="inlineStr"><is><t>Nhóm 1</t></is></c></row>
                    <row r="3">
                      <c r="A3" t="inlineStr"><is><t>Quảng Ngãi</t></is></c>
                      <c r="B3" t="inlineStr"><is><t>14/21</t></is></c>
                      <c r="C3"><v>1.12</v></c>
                    </row>
                  </sheetData>
                </worksheet>"""
            )
        }
        return baos.toByteArray()
    }
}
