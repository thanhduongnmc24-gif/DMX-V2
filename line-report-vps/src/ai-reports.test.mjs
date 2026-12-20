import test from "node:test";
import assert from "node:assert/strict";
import {
  processNextVpsAiReportJob,
  buildSecretarySummaryFromJob,
  fetchLiveMorningDigestOnVps,
  parseRssPubDateMs,
} from "./ai-reports.mjs";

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
    assert.match(completed[1].noiDung, /Tổng hợp theo giờ thực tế:/);
  } finally {
    globalThis.fetch = oldFetch;
  }
});

test("fetchLiveMorningDigestOnVps syncs real date from HTTP Date header, drops stale (>36h) articles, and sorts newest-first", async () => {
  assert.equal(Number.isFinite(parseRssPubDateMs("Sat, 19 Dec 26 16:30:00 +0700")), true);
  assert.equal(Number.isFinite(parseRssPubDateMs("12/19/2026 5:34:00 PM")), true);

  const oldFetch = globalThis.fetch;
  globalThis.fetch = async (url) => {
    const u = String(url);
    if (/FPT|fptshop|dienmaycholon|MediaMart|CellphoneS|MWG/i.test(u)) {
      return new Response(
        `<?xml version="1.0"?><rss version="2.0"><channel>
          <item><title>Đăng nhập - MediaMart</title><pubDate>Sat, 19 Dec 2026 08:00:00 +0700</pubDate></item>
          <item><title>CTKM cũ tháng 8 bị loại</title><pubDate>Mon, 15 Aug 2026 08:00:00 +0700</pubDate></item>
          <item><title>FPT Shop giảm đến 45% tivi tủ lạnh đón Tết</title><pubDate>Thu, 17 Dec 2026 10:00:00 +0700</pubDate></item>
          <item><title>Điện Máy Chợ Lớn ưu đãi quà tặng Philips</title><pubDate>Sat, 19 Dec 2026 09:00:00 +0700</pubDate></item>
        </channel></rss>`,
        {
          status: 200,
          headers: {
            "Content-Type": "application/rss+xml",
            Date: "Sat, 19 Dec 2026 13:00:00 GMT",
          },
        }
      );
    }
    return new Response(
      `<?xml version="1.0"?><rss version="2.0"><channel>
        <item><title>Tin cũ 3 tháng trước phải bị loại</title><pubDate>Mon, 15 Sep 2026 08:00:00 +0700</pubDate></item>
        <item><title>Tin hôm qua hợp lệ</title><pubDate>Fri, 18 Dec 2026 20:00:00 +0700</pubDate></item>
        <item><title>Tin nóng mới đăng hôm nay</title><pubDate>Sat, 19 Dec 2026 17:30:00 +0700</pubDate></item>
      </channel></rss>`,
      {
        status: 200,
        headers: {
          "Content-Type": "application/rss+xml",
          Date: "Sat, 19 Dec 2026 13:00:00 GMT",
        },
      }
    );
  };

  try {
    const digest = await fetchLiveMorningDigestOnVps();
    assert.equal(digest.dateMeta.todayVN, "19/12/2026");
    assert.equal(digest.dateMeta.yesterdayVN, "18/12/2026");
    const compTitles = digest.competitors.map((x) => x.title);
    assert.equal(compTitles.includes("Điện Máy Chợ Lớn ưu đãi quà tặng Philips"), true);
    assert.equal(compTitles.includes("FPT Shop giảm đến 45% tivi tủ lạnh đón Tết"), true);
    assert.equal(compTitles.includes("CTKM cũ tháng 8 bị loại"), false);
    assert.equal(compTitles.includes("Đăng nhập - MediaMart"), false);
    const allTitles = [...digest.tech, ...digest.world, ...digest.trends].map((x) => x.title);
    assert.equal(allTitles.includes("Tin cũ 3 tháng trước phải bị loại"), false);
    assert.equal(digest.tech[0]?.title, "Tin nóng mới đăng hôm nay");
    assert.equal(digest.tech[1]?.title, "Tin hôm qua hợp lệ");
  } finally {
    globalThis.fetch = oldFetch;
  }
});
