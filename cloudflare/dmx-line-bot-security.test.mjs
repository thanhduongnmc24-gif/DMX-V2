import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { test } from "node:test";

const source = await readFile(new URL("./dmx-line-bot.js", import.meta.url), "utf8");
const { default: worker } = await import(`data:text/javascript;base64,${Buffer.from(source).toString("base64")}`);

const userId = "11111111-1111-4111-8111-111111111111";
const storeId = "22222222-2222-4222-8222-222222222222";

test("sb_secret_ key sends apikey header ONLY (omits Authorization: Bearer)", async () => {
  const seenHeaders = [];
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async (input, options = {}) => {
    const url = new URL(input);
    seenHeaders.push({ path: url.pathname, headers: options.headers || {} });
    if (url.pathname === "/auth/v1/user") {
      return Response.json({
        id: userId,
        email: "duongnt@dmx.internal.duongnt.io.vn",
        user_metadata: { ung_dung: "dmx", ten_dang_nhap: "duongnt", la_admin: "true" },
      });
    }
    if (url.pathname === "/auth/v1/admin/users") {
      return Response.json({ users: [] });
    }
    throw new Error(`Unexpected fetch: ${url.pathname}`);
  };
  try {
    const req = new Request("https://dmx-line-bot.example/api/dmx/admin/users", {
      method: "GET",
      headers: { Authorization: "Bearer user-session-jwt" },
    });
    const res = await worker.fetch(req, { SUPABASE_SECRET_KEY: "sb_secret_test_1234567890" }, {});
    assert.equal(res.status, 200);
    const adminCall = seenHeaders.find((x) => x.path === "/auth/v1/admin/users");
    assert.ok(adminCall);
    assert.equal(adminCall.headers.apikey, "sb_secret_test_1234567890");
    assert.equal(adminCall.headers.Authorization, undefined);
    const verifyCall = seenHeaders.find((x) => x.path === "/auth/v1/user");
    assert.ok(verifyCall.headers.apikey.startsWith("sb_publishable_"));
    assert.equal(verifyCall.headers.Authorization, "Bearer user-session-jwt");
  } finally {
    globalThis.fetch = oldFetch;
  }
});

test("non-admin DMX user is blocked from /api/dmx/admin/users with HTTP 403", async () => {
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async (input) => {
    const url = new URL(input);
    if (url.pathname === "/auth/v1/user") {
      return Response.json({
        id: userId,
        email: "nhanvien@dmx.internal.duongnt.io.vn",
        user_metadata: { ung_dung: "dmx", ten_dang_nhap: "nhanvien", la_admin: "false", vai_tro: "user" },
      });
    }
    throw new Error(`Should not call admin API: ${url.pathname}`);
  };
  try {
    const req = new Request("https://dmx-line-bot.example/api/dmx/admin/users", {
      method: "GET",
      headers: { Authorization: "Bearer staff-jwt" },
    });
    const res = await worker.fetch(req, { SUPABASE_SECRET_KEY: "sb_secret_test_1234567890" }, {});
    assert.equal(res.status, 403);
  } finally {
    globalThis.fetch = oldFetch;
  }
});

test("/r2/img blocks JSON metadata files and serves valid JPEG with nosniff", async () => {
  const env = {
    R2_IMAGES: {
      get: async () => ({
        body: new Uint8Array([0xff, 0xd8, 0xff, 0xe0]),
        httpEtag: '"etag-1"',
        writeHttpMetadata: (h) => h.set("Content-Type", "image/jpeg"),
      }),
    },
  };
  const jsonRes = await worker.fetch(
    new Request(`https://dmx-line-bot.example/r2/img/bot-anh/${userId}/${storeId}/meta-sk_116719.json`),
    env,
    {}
  );
  assert.equal(jsonRes.status, 400);

  const imgRes = await worker.fetch(
    new Request(`https://dmx-line-bot.example/r2/img/bot-anh/${userId}/${storeId}/luyke-123.jpg`),
    env,
    {}
  );
  assert.equal(imgRes.status, 200);
  assert.equal(imgRes.headers.get("X-Content-Type-Options"), "nosniff");
});

test("/r2/upload rejects SVG/HTML payloads and checks store ownership", async () => {
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async (input) => {
    const url = new URL(input);
    if (url.pathname === "/auth/v1/user") {
      return Response.json({ id: userId, email: "duongnt@dmx.internal.duongnt.io.vn" });
    }
    if (url.pathname.endsWith("/dmx_sieu_thi")) {
      return Response.json({ id: storeId });
    }
    throw new Error(`Unexpected fetch: ${url.pathname}`);
  };
  try {
    const svgReq = new Request(
      `https://dmx-line-bot.example/r2/upload?loai=luyke_du_kien&ngay=2026-12-01&sid=${storeId}`,
      {
        method: "POST",
        headers: { Authorization: "Bearer tok" },
        body: "<svg onload=alert(1)></svg>",
      }
    );
    const res = await worker.fetch(
      svgReq,
      { SUPABASE_SECRET_KEY: "sb_secret_test", R2_IMAGES: { put: async () => {} } },
      {}
    );
    assert.equal(res.status, 400);
  } finally {
    globalThis.fetch = oldFetch;
  }
});

test("no hardcoded legacy service_role JWT remains in Worker source", () => {
  assert.equal(source.includes("eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9"), false);
  assert.equal(/DEFAULT_SUPABASE_SERVICE_KEY/.test(source), false);
});

test("/api/dmx/ops/sync and /api/dmx/ops/flyer-plan require auth and proxy DMX275 Cloudflare D1+R2", async () => {
  // 1. Unauthenticated request is rejected (401)
  const unauthRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/ops/sync", { method: "GET" }),
    { SUPABASE_SECRET_KEY: "sb_secret_test_1234567890", DMX_SYNC_SECRET: "dmx-sync-secret-1234567890" },
    {}
  );
  assert.equal(unauthRes.status, 401);

  // 2. Authenticated DMX user proxies straight to DMX275 (Cloudflare D1 + R2) without touching Supabase Storage
  const proxiedCalls = [];
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async (input, options = {}) => {
    const url = new URL(input);
    if (url.pathname === "/auth/v1/user") {
      return Response.json({
        id: userId,
        email: "duongnt@dmx.internal.duongnt.io.vn",
        user_metadata: { ung_dung: "dmx", ten_dang_nhap: "duongnt", la_admin: "true" },
      });
    }
    if (url.origin === "https://dmx275.pages.dev" && url.pathname === "/api/sync/ops" && options.method === "GET") {
      proxiedCalls.push({ path: url.pathname, auth: options.headers?.Authorization });
      return Response.json({
        ok: true,
        storage: "cloudflare-d1-r2",
        pg: { staff: [{ ten: "PG 01", boPhan: "LG" }], weeks: [] },
        staff: { weeks: [{ week_key: "2026-11-30", rows: [] }] },
        checkins: [{ stt: 1, hoTen: "PG 01", nhom: "PG", tuyen: "Tuyến 1", linkAnh: "https://dmx275.pages.dev/api/images/checkins/2026-12/a.jpg?exp=9999999999&sig=abc" }],
      });
    }
    if (url.origin === "https://dmx275.pages.dev" && url.pathname === "/api/sync/flyer-plan" && options.method === "POST") {
      proxiedCalls.push({ path: url.pathname, auth: options.headers?.Authorization, body: JSON.parse(options.body) });
      return Response.json({ ok: true, storage: "cloudflare-d1", capNhatLuc: "2026-12-01T06:00:00.000Z" });
    }
    throw new Error(`Unexpected fetch: ${options.method} ${url.toString()}`);
  };

  try {
    const env = {
      SUPABASE_SECRET_KEY: "sb_secret_test_1234567890",
      DMX_SYNC_SECRET: "dmx-sync-secret-1234567890",
    };

    const syncRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/ops/sync", {
        method: "GET",
        headers: { Authorization: "Bearer valid-jwt" },
      }),
      env,
      {}
    );
    assert.equal(syncRes.status, 200);
    const syncData = await syncRes.json();
    assert.equal(syncData.storage, "cloudflare-d1-r2");
    assert.equal(syncData.pg.staff.length, 1);
    assert.equal(syncData.checkins.length, 1);
    assert.ok(syncData.checkins[0].linkAnh.includes("dmx275.pages.dev/api/images/checkins/"));

    const planRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/ops/flyer-plan", {
        method: "POST",
        headers: { Authorization: "Bearer valid-jwt", "Content-Type": "application/json" },
        body: JSON.stringify({ tuan: "30/11 - 06/12", cacTuyen: [], cacPhanCong: [{ tuyenId: "1" }] }),
      }),
      env,
      {}
    );
    assert.equal(planRes.status, 200);
    assert.equal(proxiedCalls.length, 2);
    assert.equal(proxiedCalls[0].auth, "Bearer dmx-sync-secret-1234567890");
    assert.equal(proxiedCalls[1].body.updatedBy, "duongnt");
  } finally {
    globalThis.fetch = oldFetch;
  }
});

async function signLineBody(body, secret) {
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"]
  );
  const sig = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(body));
  return Buffer.from(sig).toString("base64");
}

test("OA Bot scheduled() NEVER sends scheduled LINE reports or mention reminders", async () => {
  const seenUrls = [];
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async (input) => {
    const url = new URL(input);
    seenUrls.push(url.toString());
    if (url.pathname.endsWith("/dmx_line_anh_bao_cao")) {
      return Response.json([]);
    }
    throw new Error(`OA scheduled() should not call ${url.toString()}`);
  };
  try {
    const waited = [];
    await worker.scheduled(
      {},
      { SUPABASE_SECRET_KEY: "sb_secret_test", LINE_CHANNEL_ACCESS_TOKEN: "line-token" },
      { waitUntil: (p) => waited.push(p) }
    );
    await Promise.all(waited);
    assert.equal(seenUrls.some((u) => u.includes("api.line.me")), false);
    assert.equal(seenUrls.some((u) => u.includes("dmx_line_lich_gui")), false);
    assert.equal(seenUrls.some((u) => u.includes("dmx_line_tin_nhac")), false);
  } finally {
    globalThis.fetch = oldFetch;
  }
});

test("OA Bot webhook ignores /gannhom (reserved for VPS) and mention tracking, but replies to menu/ping", async () => {
  const secret = "test-line-secret";
  const lineReplies = [];
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async (input, options = {}) => {
    const url = new URL(input);
    if (url.toString() === "https://api.line.me/v2/bot/message/reply") {
      lineReplies.push(JSON.parse(options.body));
      return Response.json({});
    }
    throw new Error(`OA webhook should not touch ${url.toString()} for /gannhom or ping/menu`);
  };
  try {
    const env = {
      SUPABASE_SECRET_KEY: "sb_secret_test",
      LINE_CHANNEL_SECRET: secret,
      LINE_CHANNEL_ACCESS_TOKEN: "line-token",
    };

    // 1. /gannhom 123456 + mention event -> OA must NOT consume code or reply or track mentions
    const body1 = JSON.stringify({
      events: [
        {
          type: "message",
          replyToken: "rt-1",
          source: { type: "group", groupId: "Cb38e46aef1a5d6ea3022ec2d327fafd2", userId: "U11111111111111111111111111111111" },
          message: { id: "m1", type: "text", text: "/gannhom 123456" },
        },
        {
          type: "message",
          replyToken: "rt-2",
          source: { type: "group", groupId: "Cb38e46aef1a5d6ea3022ec2d327fafd2", userId: "U11111111111111111111111111111111" },
          message: {
            id: "m2",
            type: "text",
            text: "@An kiểm tra",
            mention: { mentionees: [{ type: "user", userId: "U22222222222222222222222222222222" }] },
          },
        },
      ],
    });
    const waited1 = [];
    const res1 = await worker.fetch(
      new Request("https://dmx-line-bot.example/webhook", {
        method: "POST",
        headers: { "x-line-signature": await signLineBody(body1, secret) },
        body: body1,
      }),
      env,
      { waitUntil: (p) => waited1.push(p) }
    );
    assert.equal(res1.status, 200);
    await Promise.all(waited1);
    assert.equal(lineReplies.length, 0);

    // 2. menu & ping -> OA replies interactively
    const body2 = JSON.stringify({
      events: [
        {
          type: "message",
          replyToken: "rt-menu",
          source: { type: "group", groupId: "Cb38e46aef1a5d6ea3022ec2d327fafd2", userId: "U11111111111111111111111111111111" },
          message: { id: "m3", type: "text", text: "menu" },
        },
        {
          type: "message",
          replyToken: "rt-ping",
          source: { type: "group", groupId: "Cb38e46aef1a5d6ea3022ec2d327fafd2", userId: "U11111111111111111111111111111111" },
          message: { id: "m4", type: "text", text: "ping" },
        },
      ],
    });
    const waited2 = [];
    const res2 = await worker.fetch(
      new Request("https://dmx-line-bot.example/webhook", {
        method: "POST",
        headers: { "x-line-signature": await signLineBody(body2, secret) },
        body: body2,
      }),
      env,
      { waitUntil: (p) => waited2.push(p) }
    );
    assert.equal(res2.status, 200);
    await Promise.all(waited2);
    assert.equal(lineReplies.length, 2);
    assert.match(lineReplies[0].messages[0].text, /DANH SÁCH LỆNH DMX BOT OA/);
    assert.match(lineReplies[1].messages[0].text, /Bot VPS/);
  } finally {
    globalThis.fetch = oldFetch;
  }
});

test("/api/dmx/line/config hides OA C... groups and schedule/reminder APIs reject OA C... groups", async () => {
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async (input) => {
    const url = new URL(input);
    if (url.pathname === "/auth/v1/user") {
      return Response.json({ id: userId, email: "duongnt@dmx.internal.duongnt.io.vn" });
    }
    if (url.pathname.endsWith("/dmx_sieu_thi")) {
      return Response.json({ id: storeId });
    }
    if (url.pathname.endsWith("/dmx_line_nhom")) {
      return Response.json([
        { line_group_id: "Cb38e46aef1a5d6ea3022ec2d327fafd2", ten_nhom: "Test bot (OA)", dang_hoat_dong: true },
        { line_group_id: "c13c9aba029c5142d0f414b0c22a888d9", ten_nhom: "Test bot", dang_hoat_dong: true },
      ]);
    }
    if (url.pathname.endsWith("/dmx_line_lich_gui")) {
      return Response.json([
        { id: "1", line_group_id: "Cb38e46aef1a5d6ea3022ec2d327fafd2", gio: "09:00:00", cac_thu: [1], cac_noi_dung: ["dmx_text_v1:OA"], kieu_gui: "text", dang_hoat_dong: true },
        { id: "2", line_group_id: "c13c9aba029c5142d0f414b0c22a888d9", gio: "09:30:00", cac_thu: [1], cac_noi_dung: ["dmx_text_v1:@all hi"], kieu_gui: "text", dang_hoat_dong: true },
      ]);
    }
    if (url.pathname.endsWith("/dmx_line_cau_hinh_nhac")) {
      return Response.json([{ line_group_id: "c13c9aba029c5142d0f414b0c22a888d9", bat_nhac_phan_hoi: true, so_phut_cho: 15 }]);
    }
    throw new Error(`Unexpected fetch: ${url.toString()}`);
  };
  try {
    const env = { SUPABASE_SECRET_KEY: "sb_secret_test" };
    const cfgRes = await worker.fetch(
      new Request(`https://dmx-line-bot.example/api/dmx/line/config?sid=${storeId}`, {
        method: "GET",
        headers: { Authorization: "Bearer tok" },
      }),
      env,
      {}
    );
    assert.equal(cfgRes.status, 200);
    const cfg = await cfgRes.json();
    assert.equal(cfg.nhom.length, 1);
    assert.equal(cfg.nhom[0].line_group_id, "c13c9aba029c5142d0f414b0c22a888d9");
    assert.equal(cfg.nhom[0].bat_nhac_phan_hoi, true);
    assert.equal(cfg.lich.length, 1);
    assert.equal(cfg.lich[0].line_group_id, "c13c9aba029c5142d0f414b0c22a888d9");

    const schedRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/line/schedule", {
        method: "POST",
        headers: { Authorization: "Bearer tok", "Content-Type": "application/json" },
        body: JSON.stringify({
          line_group_id: "Cb38e46aef1a5d6ea3022ec2d327fafd2",
          sieu_thi_id: storeId,
          gio: "09:00",
          cac_thu: [1],
          cac_noi_dung: ["dmx_text_v1:test"],
          kieu_gui: "text",
        }),
      }),
      env,
      {}
    );
    assert.equal(schedRes.status, 400);

    const remRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/line/reminder", {
        method: "POST",
        headers: { Authorization: "Bearer tok", "Content-Type": "application/json" },
        body: JSON.stringify({
          line_group_id: "Cb38e46aef1a5d6ea3022ec2d327fafd2",
          bat_nhac_phan_hoi: true,
          so_phut_cho: 15,
        }),
      }),
      env,
      {}
    );
    assert.equal(remRes.status, 400);
  } finally {
    globalThis.fetch = oldFetch;
  }
});

test("/api/vps/r2-upload enforces VPS_R2_UPLOAD_SECRET, validates JPEG bytes and stores in R2", async () => {
  const puts = [];
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async (input, options = {}) => {
    const url = new URL(input);
    if (url.pathname.endsWith("/dmx_sieu_thi")) {
      return Response.json({ id: storeId });
    }
    if (url.pathname.endsWith("/dmx_line_anh_bao_cao") && (!options.method || options.method === "GET")) {
      return Response.json(null, { status: 406 });
    }
    if (url.pathname.endsWith("/dmx_line_anh_bao_cao") && options.method === "POST") {
      return Response.json({});
    }
    throw new Error(`Unexpected fetch: ${options.method || "GET"} ${url.toString()}`);
  };
  try {
    const env = {
      SUPABASE_SECRET_KEY: "sb_secret_test",
      VPS_R2_UPLOAD_SECRET: "vps-super-secret-token-123456",
      R2_IMAGES: {
        put: async (key, bytes) => puts.push({ key, len: bytes.byteLength }),
        delete: async () => {},
        get: async () => null,
      },
    };
    const jpegBytes = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10]);

    // 1. Missing/wrong secret -> 401
    const unauth = await worker.fetch(
      new Request(`https://dmx-line-bot.example/api/vps/r2-upload?uid=${userId}&sid=${storeId}&loai=luyke_du_kien&ngay=2026-12-03`, {
        method: "POST",
        headers: { Authorization: "Bearer wrong-secret" },
        body: jpegBytes,
      }),
      env,
      {}
    );
    assert.equal(unauth.status, 401);

    // 2. Valid secret + valid JPEG -> 200 & uploaded to R2
    const okRes = await worker.fetch(
      new Request(`https://dmx-line-bot.example/api/vps/r2-upload?uid=${userId}&sid=${storeId}&loai=luyke_du_kien&ngay=2026-12-03`, {
        method: "POST",
        headers: { Authorization: "Bearer vps-super-secret-token-123456" },
        body: jpegBytes,
      }),
      env,
      {}
    );
    assert.equal(okRes.status, 200);
    const body = await okRes.json();
    assert.equal(body.ok, true);
    assert.equal(puts.length, 1);
    assert.match(puts[0].key, /^bot-anh\/.*\/luyke_du_kien-.*\.jpg$/);
  } finally {
    globalThis.fetch = oldFetch;
  }
});

test("OA Bot msnv/sk commands compute non-zero employee health for T12 space-prefixed and truncated category keys", async () => {
  const replies = [];
  const oldFetch = globalThis.fetch;
  const secret = "line-channel-secret-test";
  const todayVN = new Intl.DateTimeFormat("en-CA", {
    timeZone: "Asia/Ho_Chi_Minh",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).format(new Date());

  globalThis.fetch = async (input, options = {}) => {
    const url = new URL(input);
    if (url.hostname === "api.line.me" && url.pathname.endsWith("/reply")) {
      replies.push(JSON.parse(options.body));
      return Response.json({});
    }
    if (url.pathname.endsWith("/dmx_line_lien_ket")) {
      return Response.json({ nguoi_dung_id: userId });
    }
    if (url.pathname.endsWith("/dmx_ho_so")) {
      return Response.json({ sieu_thi_dang_chon: storeId });
    }
    if (url.pathname.endsWith("/dmx_sieu_thi")) {
      return Response.json({
        id: storeId,
        cai_dat: {
          danhSachCumTuLocBo: [],
          danhSachNhanVien: [
            { maNV: "285688", hoTen: "Lê Tuấn" },
            { maNV: "54453", hoTen: "Nguyễn Thanh Dũng" },
          ],
        },
      });
    }
    if (url.pathname.endsWith("/dmx_du_lieu_ngay")) {
      return Response.json([
        {
          ngay: todayVN,
          ngay_cap_nhat: new Date().toISOString(),
          du_lieu: {
            thongTinDonVi: "275 QUANG TRUNG",
            danhSachThiDua: [
              { tenNganhHang: "Loa", tenNganhHangGoc: "T12 - Loa", thucHien: 12.58, target: 40 },
              { tenNganhHang: "Trả chậm (Không tính HC) & Ví", tenNganhHangGoc: "T12 - Trả chậm (Không tính HC) & Ví", thucHien: 100, target: 200 },
            ],
            doanhThuNhanVien: [
              { maNV: "285688", hoTen: "Lê Tuấn", doanhThuQD: 82, soLuong: 7, phanTramQuyDoi: 8.3 },
            ],
            thiDuaNhanVien: {
              "T12 LOA": { "285688": 25, "54453": 0 },
              "TRA CHAM (KHONG TINH HC) & VI TRA SAU": { "285688": 50, "54453": 20 },
            },
          },
        },
      ]);
    }
    if (url.pathname.endsWith("/dmx_line_anh_bao_cao")) {
      return url.searchParams.has("order") ? Response.json([]) : Response.json(null, { status: 406 });
    }
    if (url.pathname.includes("/storage/v1/object/")) {
      return new Response("Not found", { status: 404 });
    }
    throw new Error(`Unexpected fetch: ${url.toString()}`);
  };

  async function signBody(body) {
    const key = await crypto.subtle.importKey(
      "raw",
      new TextEncoder().encode(secret),
      { name: "HMAC", hash: "SHA-256" },
      false,
      ["sign"],
    );
    const sig = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(body));
    return Buffer.from(sig).toString("base64");
  }

  try {
    const env = {
      LINE_CHANNEL_SECRET: secret,
      LINE_CHANNEL_ACCESS_TOKEN: "tok",
      SUPABASE_SECRET_KEY: "sb_secret_test",
    };
    const payload = JSON.stringify({
      events: [
        {
          type: "message",
          replyToken: "reply-1",
          source: { type: "user", userId: "U_DUNG_TEST" },
          message: { type: "text", text: "msnv 285688" },
        },
      ],
    });
    const tasks = [];
    const res = await worker.fetch(
      new Request("https://dmx-line-bot.example/webhook", {
        method: "POST",
        headers: { "x-line-signature": await signBody(payload) },
        body: payload,
      }),
      env,
      { waitUntil: p => tasks.push(p) },
    );
    assert.equal(res.status, 200);
    await Promise.all(tasks);
    assert.equal(replies.length, 1);
    const text = replies[0].messages[0].text;
    assert.match(text, /Lê Tuấn \(285688\)/);
    assert.match(text, /Thi đua: 1\/2 môn đạt/);
    assert.match(text, /T12 - Loa: 125%/);
    assert.match(text, /T12 - Trả chậm \(Không tính HC\) & Ví: 50%/);
  } finally {
    globalThis.fetch = oldFetch;
  }
});

test("OA Bot appends pending-render notice when R2 image is older than latest Supabase sync", async () => {
  const replies = [];
  const oldFetch = globalThis.fetch;
  const secret = "line-channel-secret-test";
  const todayVN = new Intl.DateTimeFormat("en-CA", {
    timeZone: "Asia/Ho_Chi_Minh",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).format(new Date());
  const dataTs = new Date().toISOString();
  const staleImgTs = new Date(Date.now() - 120_000).toISOString();
  const freshImgTs = new Date(Date.now() + 5_000).toISOString();
  let currentImgTs = staleImgTs;

  globalThis.fetch = async (input, options = {}) => {
    const url = new URL(input);
    if (url.hostname === "api.line.me" && url.pathname.endsWith("/reply")) {
      replies.push(JSON.parse(options.body));
      return Response.json({});
    }
    if (url.pathname.endsWith("/dmx_line_lien_ket")) return Response.json({ nguoi_dung_id: userId });
    if (url.pathname.endsWith("/dmx_ho_so")) return Response.json({ sieu_thi_dang_chon: storeId });
    if (url.pathname.endsWith("/dmx_sieu_thi")) {
      return Response.json({ id: storeId, ngay_cap_nhat: staleImgTs, cai_dat: { danhSachNhanVien: [{ maNV: "65255", hoTen: "Thảo" }] } });
    }
    if (url.pathname.endsWith("/dmx_du_lieu_ngay")) {
      return Response.json([
        {
          ngay: todayVN,
          ngay_cap_nhat: dataTs,
          du_lieu: { doanhThu: { targetQuyDoi: 2000 }, doanhThuNhanVien: [{ maNV: "65255", hoTen: "Thảo", doanhThuQD: 138 }] },
        },
      ]);
    }
    if (url.pathname.endsWith("/dmx_line_anh_bao_cao")) {
      return Response.json({
        ngay: todayVN,
        nha_cung_cap: "google_drive",
        url_ben_ngoai: `https://dmx-line-bot.example/r2/img/bot-anh/${userId}/${storeId}/xep_hang_nv_luyke-1.jpg`,
        ngay_cap_nhat: currentImgTs,
      });
    }
    throw new Error(`Unexpected fetch: ${url.toString()}`);
  };

  async function sendCmd(replyToken) {
    const payload = JSON.stringify({
      events: [{ type: "message", replyToken, source: { type: "user", userId: "U_DUONG" }, message: { type: "text", text: "nhanvien" } }],
    });
    const tasks = [];
    const res = await worker.fetch(
      new Request("https://dmx-line-bot.example/webhook", {
        method: "POST",
        headers: { "x-line-signature": await signLineBody(payload, secret) },
        body: payload,
      }),
      { LINE_CHANNEL_SECRET: secret, LINE_CHANNEL_ACCESS_TOKEN: "tok", SUPABASE_SECRET_KEY: "sb_secret_test" },
      { waitUntil: p => tasks.push(p) },
    );
    assert.equal(res.status, 200);
    await Promise.all(tasks);
  }

  try {
    await sendCmd("reply-stale");
    assert.equal(replies.length, 1);
    assert.equal(replies[0].messages[0].type, "image");
    assert.match(replies[0].messages[1].text, /VPS đang dựng ảnh mới/);

    currentImgTs = freshImgTs;
    await sendCmd("reply-fresh");
    assert.equal(replies.length, 2);
    assert.doesNotMatch(replies[1].messages[1].text, /VPS đang dựng ảnh mới/);
  } finally {
    globalThis.fetch = oldFetch;
  }
});
