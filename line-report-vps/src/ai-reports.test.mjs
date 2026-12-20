import test from "node:test";
import assert from "node:assert/strict";
import {
  processNextVpsAiReportJob,
  buildSecretarySummaryFromJob,
  fetchLiveMorningDigestOnVps,
  fetchWeather7DaysOnVps,
  formatWeather7DaysSection,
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
    if (u.includes("api.open-meteo.com")) {
      return new Response(
        JSON.stringify({
          daily: {
            time: ["2026-12-19", "2026-12-20", "2026-12-21", "2026-12-22", "2026-12-23", "2026-12-24", "2026-12-25"],
            weather_code: [81, 80, 51, 2, 1, 80, 81],
            temperature_2m_min: [20.1, 19.8, 20.5, 21.2, 22.0, 21.5, 20.0],
            temperature_2m_max: [23.8, 22.9, 26.0, 28.4, 29.1, 27.0, 23.5],
            precipitation_probability_max: [100, 95, 80, 20, 15, 85, 95],
            precipitation_sum: [18.5, 12.2, 1.4, 0, 0, 6.8, 22.1],
            wind_speed_10m_max: [20, 18, 14, 12, 11, 16, 22],
          },
        }),
        { status: 200, headers: { "Content-Type": "application/json" } }
      );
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
    assert.match(completed[1].noiDung, /DỰ BÁO THỜI TIẾT 7 NGÀY TỚI — PHƯỜNG CẨM THÀNH, TỈNH QUẢNG NGÃI/);
    assert.match(completed[1].noiDung, /Máy sấy quần áo/);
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
    if (u.includes("api.open-meteo.com")) {
      return new Response(
        JSON.stringify({
          daily: {
            time: ["2026-12-19", "2026-12-20", "2026-12-21", "2026-12-22", "2026-12-23", "2026-12-24", "2026-12-25"],
            weather_code: [81, 80, 51, 2, 1, 80, 81],
            temperature_2m_min: [20.1, 19.8, 20.5, 21.2, 22.0, 21.5, 20.0],
            temperature_2m_max: [23.8, 22.9, 26.0, 28.4, 29.1, 27.0, 23.5],
            precipitation_probability_max: [100, 95, 80, 20, 15, 85, 95],
            precipitation_sum: [18.5, 12.2, 1.4, 0, 0, 6.8, 22.1],
            wind_speed_10m_max: [20, 18, 14, 12, 11, 16, 22],
          },
        }),
        { status: 200, headers: { "Content-Type": "application/json" } }
      );
    }
    if (u.includes("Qu%E1%BA%A3ng%20Ng%C3%A3i") || u.includes("mi%E1%BB%81n%20Trung")) {
      return new Response(
        `<?xml version="1.0"?><rss version="2.0"><channel>
          <item><title>BIDV trao tặng trường Tiểu học Nguyễn Kim Vang 1.36 tỷ đồng</title><pubDate>Thu, 17 Dec 2026 08:00:00 +0700</pubDate></item>
          <item><title>Khai trương cũ tháng 5 Quảng Ngãi bị loại</title><pubDate>Thu, 28 May 2026 07:00:00 +0700</pubDate></item>
          <item><title>FPT Shop Quảng Ngãi xả kho đón Tết giảm 40% tivi tủ lạnh</title><pubDate>Thu, 17 Dec 2026 09:00:00 +0700</pubDate></item>
        </channel></rss>`,
        {
          status: 200,
          headers: { "Content-Type": "application/rss+xml", Date: "Sat, 19 Dec 2026 13:00:00 GMT" },
        }
      );
    }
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
    assert.equal(digest.weather.ok, true);
    assert.equal(digest.weather.days.length, 7);
    assert.equal(digest.weather.label, "Phường Cẩm Thành, Tỉnh Quảng Ngãi");
    const weatherText = formatWeather7DaysSection(digest.weather);
    assert.match(weatherText, /PHƯỜNG CẨM THÀNH, TỈNH QUẢNG NGÃI/);
    assert.match(weatherText, /T7 19\/12 \(Hôm nay\)/);
    const localTitles = digest.localCompetitors.map((x) => x.title);
    assert.equal(localTitles.includes("FPT Shop Quảng Ngãi xả kho đón Tết giảm 40% tivi tủ lạnh"), true);
    assert.equal(localTitles.includes("BIDV trao tặng trường Tiểu học Nguyễn Kim Vang 1.36 tỷ đồng"), false);
    assert.equal(localTitles.includes("Khai trương cũ tháng 5 Quảng Ngãi bị loại"), false);
    const compTitles = digest.competitors.map((x) => x.title);
    assert.equal(compTitles.includes("Điện Máy Chợ Lớn ưu đãi quà tặng Philips"), true);
    assert.equal(compTitles.includes("FPT Shop giảm đến 45% tivi tủ lạnh đón Tết"), true);
    assert.equal(compTitles.includes("CTKM cũ tháng 8 bị loại"), false);
    assert.equal(compTitles.includes("Đăng nhập - MediaMart"), false);
    const allTitles = [...digest.tech, ...digest.world, ...digest.trends].map((x) => x.title);
    assert.equal(allTitles.includes("Tin cũ 3 tháng trước phải bị loại"), false);
    assert.equal(digest.tech[0]?.title, "Tin nóng mới đăng hôm nay");
    assert.equal(digest.tech[1]?.title, "Tin hôm qua hợp lệ");

    // Kiểm tra vị trí siêu thị tùy chỉnh (VD: ĐMX Di Lăng, Sơn Hà)
    const customWeather = await fetchWeather7DaysOnVps({ lat: 15.0457, lng: 108.471, label: "ĐMX Di Lăng, Sơn Hà, Quảng Ngãi" });
    assert.equal(customWeather.ok, true);
    assert.equal(customWeather.label, "ĐMX Di Lăng, Sơn Hà, Quảng Ngãi");
    assert.equal(customWeather.days.length, 7);
  } finally {
    globalThis.fetch = oldFetch;
  }
});
