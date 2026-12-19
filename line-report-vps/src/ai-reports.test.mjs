import test from "node:test";
import assert from "node:assert/strict";
import { processNextVpsAiReportJob, buildSecretarySummaryFromJob } from "./ai-reports.mjs";

test("VPS ai-reports processes both Executive Secretary and Morning Briefing jobs with Gemini and fallback", async () => {
  const jobs = [
    {
      id: "job-sec-1",
      loai: "secretary",
      ten_sieu_thi: "ĐMX 275 Quang Trung",
      ngay: "2026-12-19",
      api_keys: ["AIzaSyTestVpsAiReportKey1234567890"],
      preferred_model: "auto",
      payload: {},
      store_cai_dat: { phanTramTargetLuyKe: 100 },
      day_du_lieu: {
        doanhThu: { doanhThuQuyDoi: 8163, targetQuyDoi: 11481, duKienQuyDoi: 13200, doanhThuThuc: 5500, phanTramTraGop: 28, soBill: 1354, luotKhach: 12497, phanTramPVTC: 10.8 },
        danhSachThiDua: [
          { tenNganhHang: "Điện tử", thucHien: 850, target: 1284, phanTramDuBao: 112 },
          { tenNganhHang: "Máy giặt", thucHien: 818, target: 1596, phanTramDuBao: 86.6 },
        ],
        doanhThuNhanVien: [
          { maNV: "1001", hoTen: "Nguyễn Ngọc A", doanhThuQD: 767 },
          { maNV: "1002", hoTen: "Trần Văn B", doanhThuQD: 210 },
        ],
      },
      recent_days: [],
    },
    {
      id: "job-morning-1",
      loai: "morning_briefing",
      ngay: "2026-12-19",
      api_keys: ["AIzaSyTestVpsAiReportKey1234567890"],
      preferred_model: "auto",
      payload: {},
    },
  ];

  const completed = [];
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async (url) => {
    const u = String(url);
    if (u.includes("generativelanguage.googleapis.com")) {
      if (u.includes("gemini-3.6-flash")) {
        return new Response("not found", { status: 404 });
      }
      const txt = [
        "📊 1. ĐÁNH GIÁ DOANH THU & CHỈ SỐ VẬN HÀNH",
        "• Siêu thị bám sát kế hoạch doanh thu quy đổi với tỷ trọng trả chậm ổn định và lượng khách đều đặn.",
        "🏆 2. ĐÁNH GIÁ THI ĐUA & HÀNH ĐỘNG",
        "• Duy trì nhóm dẫn đầu Điện tử và chốt dứt điểm Máy giặt để nâng tổng số môn đạt trên toàn siêu thị.",
      ].join("\n");
      return new Response(JSON.stringify({ candidates: [{ content: { parts: [{ text: txt }] } }] }), {
        status: 200,
        headers: { "Content-Type": "application/json" },
      });
    }
    return new Response(
      `<?xml version="1.0"?><rss version="2.0"><channel><item><title>Samsung ra mắt TV AI mới</title><ht:approx_traffic>20K+</ht:approx_traffic></item></channel></rss>`,
      { status: 200, headers: { "Content-Type": "application/rss+xml" } }
    );
  };

  try {
    const summary = buildSecretarySummaryFromJob(jobs[0]);
    assert.equal(summary.dtQD, 8163);
    assert.equal(summary.tongMon, 2);
    assert.equal(summary.soMonDat, 1);

    const res = await processNextVpsAiReportJob({
      claimFn: async () => jobs.shift() || null,
      completeFn: async (payload) => completed.push(payload),
    });
    assert.equal(res.processed, 2);
    assert.equal(completed.length, 2);

    assert.equal(completed[0].id, "job-sec-1");
    assert.equal(completed[0].status, "done");
    assert.match(completed[0].nguon, /gemini-3\.5-flash-lite/);
    assert.match(completed[0].noiDung, /ĐÁNH GIÁ DOANH THU/);

    assert.equal(completed[1].id, "job-morning-1");
    assert.equal(completed[1].status, "done");
    assert.ok(completed[1].soTin >= 1);
    assert.match(completed[1].tieuDe, /Bản tin Sáng 07:30/);
  } finally {
    globalThis.fetch = oldFetch;
  }
});
