import assert from "node:assert/strict";
import { test } from "node:test";
import {
  buildScanPrompt,
  filterByLoaiAnh,
  mergeParsedImages,
  parseNumLoose,
} from "./gemini-scanner.mjs";

test("parseNumLoose handles Vietnamese/English thousands separators, percents, and unicode minus", () => {
  assert.equal(parseNumLoose("8,163"), 8163);
  assert.equal(parseNumLoose("1,089.00"), 1089);
  assert.equal(parseNumLoose("140.3%"), 140.3);
  assert.equal(parseNumLoose("+4.9%"), 4.9);
  assert.equal(parseNumLoose("−0.94"), -0.94);
  assert.equal(parseNumLoose("-15,8%"), -15.8);
  assert.equal(parseNumLoose("—"), 0);
});

test("buildScanPrompt includes all 4 App iOS competition formats, DT thuc, and 27-point health sheet", () => {
  const prompt = buildScanPrompt("luy_ke");
  assert.match(prompt, /ĐỊNH DẠNG A — BẢNG NGANG LŨY KẾ/);
  assert.match(prompt, /ĐỊNH DẠNG B — BẢNG DỌC LŨY KẾ/);
  assert.match(prompt, /ĐỊNH DẠNG C — LƯỚI THẺ LŨY KẾ/);
  assert.match(prompt, /ĐỊNH DẠNG D — BẢNG THI ĐUA THEO NGÀY/);
  assert.match(prompt, /DT thực/);
  assert.match(prompt, /PHIẾU SỨC KHỎE & THI ĐUA CÁ NHÂN NHÂN VIÊN 27 ĐIỂM/);
  assert.match(prompt, /BẢNG GIỜ CÔNG NHÂN VIÊN 3 CỘT/);
});

test("filterByLoaiAnh & mergeParsedImages preserve comma-formatted revenue, negative realtime subjects, and deduplicate overlapping screenshots without dropping values", () => {
  const merged = mergeParsedImages(
    [
      {
        cheDoAnh: "luy_ke",
        loaiAnh: "doanh_thu",
        capNhatLuc: "14:20 20/12/2026",
        doanhThu: {
          doanhThuQuyDoi: "8,163",
          targetQuyDoi: "11,481",
          duKienQuyDoi: "16,106",
          phanTramHTQuyDoi: "140.3%",
          tangGiamCungKy: "+4.9%",
          tb3Thang: "7,784",
          soBill: "1,354",
          luotKhach: "12,497",
          phanTramPVTC: "10.8%",
        },
      },
      {
        cheDoAnh: "realtime",
        loaiAnh: "thi_dua",
        nganhHang: [
          { ten: "+ ⭐ T12 - Điện thoại OPPO (DT)", loai: "DT", thucHien: "9.06", target: "4.90", phanTramHT: 0 },
          { ten: "T12 - Điện tử", loai: "DT", thucHien: "0.94", target: "5.93", phanTramHT: "-15.8%" },
        ],
      },
      {
        cheDoAnh: "realtime",
        loaiAnh: "thi_dua",
        nganhHang: [
          // Overlapping partial row with thucHien=0 must NOT wipe out 9.06 from previous image
          { ten: "T12 - Điện thoại OPPO", loai: "DT", thucHien: 0, target: 4.9, phanTramHT: 0 },
          { ten: "T12 - VPBANK EVO", loai: "DT", thucHien: 2, target: 5, phanTramHT: 40 },
        ],
      },
    ],
    "realtime"
  );

  assert.equal(merged.luyKe.doanhThu.doanhThuQuyDoi, 8163);
  assert.equal(merged.luyKe.doanhThu.targetQuyDoi, 11481);
  assert.equal(merged.luyKe.doanhThu.duKienQuyDoi, 16106);
  assert.equal(merged.luyKe.doanhThu.phanTramHTQuyDoi, 140.3);
  assert.equal(merged.luyKe.doanhThu.tangGiamCungKy, 4.9);
  assert.equal(merged.luyKe.doanhThu.coTangGiam, true);
  assert.equal(merged.luyKe.doanhThu.luotKhach, 12497);

  assert.equal(merged.realtime.nganhHang.length, 3);
  const oppo = merged.realtime.nganhHang.find((x) => x.ten.includes("OPPO"));
  assert.equal(oppo.thucHien, 9.06);
  assert.equal(oppo.phanTramHT, 184.9);
  const dt = merged.realtime.nganhHang.find((x) => x.ten.includes("Điện tử"));
  assert.equal(dt.thucHien, -0.94);
  assert.equal(dt.phanTramHT, -15.8);
  const evo = merged.realtime.nganhHang.find((x) => x.ten.includes("VPBANK EVO"));
  assert.equal(evo.loai, "SL");
});

test("filterByLoaiAnh keeps revenue when screenshot is hon_hop with both KPI revenue and competition rows", () => {
  const item = filterByLoaiAnh(
    {
      cheDoAnh: "realtime",
      loaiAnh: "hon_hop",
      doanhThu: { doanhThuThuc: "420", targetThuc: "500" },
      nganhHang: [{ ten: "T12 - Tivi TCL", loai: "DT", thucHien: 12, target: 10, phanTramHT: 120 }],
    },
    "realtime"
  );
  assert.equal(item.doanhThu.doanhThuThuc, 420);
  assert.equal(item.nganhHang.length, 1);
});
