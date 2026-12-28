import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { test } from "node:test";
import { DatabaseSync } from "node:sqlite";

const source = await readFile(new URL("./dmx-line-bot.js", import.meta.url), "utf8");
const schemaSql = await readFile(new URL("./d1-schema.sql", import.meta.url), "utf8");
const { default: worker } = await import(`data:text/javascript;base64,${Buffer.from(source).toString("base64")}`);

const JWT_SECRET = "test-jwt-secret-key-at-least-32-chars-long-2026";
const VPS_SECRET = "vps-super-secret-token-123456";
const LINE_SECRET = "line-channel-secret-test";

function createTestD1() {
  const sqlite = new DatabaseSync(":memory:");
  sqlite.exec(schemaSql);

  let queryCount = 0;

  function wrapStmt(sql, bound = []) {
    return {
      bind(...args) {
        return wrapStmt(sql, args);
      },
      async first() {
        queryCount += 1;
        const stmt = sqlite.prepare(sql);
        return stmt.get(...bound) ?? null;
      },
      async all() {
        queryCount += 1;
        const stmt = sqlite.prepare(sql);
        return { results: stmt.all(...bound) };
      },
      async run() {
        queryCount += 1;
        const stmt = sqlite.prepare(sql);
        const info = stmt.run(...bound);
        return { success: true, meta: { changes: Number(info.changes || 0) } };
      },
    };
  }

  return {
    sqlite,
    getQueryCount() {
      return queryCount;
    },
    resetQueryCount() {
      queryCount = 0;
    },
    prepare(sql) {
      return wrapStmt(sql);
    },
    async batch(stmts) {
      const results = [];
      for (const s of stmts) {
        results.push(await s.run());
      }
      return results;
    },
  };
}

function createMemoryR2() {
  const store = new Map();
  return {
    store,
    async put(key, value) {
      const buf = value instanceof ArrayBuffer
        ? new Uint8Array(value)
        : ArrayBuffer.isView(value)
          ? new Uint8Array(value.buffer, value.byteOffset, value.byteLength)
          : new TextEncoder().encode(String(value));
      store.set(key, buf);
    },
    async get(key) {
      const buf = store.get(key);
      if (!buf) return null;
      return {
        body: buf,
        httpEtag: `"etag-${key}"`,
        writeHttpMetadata: h => h.set("Content-Type", key.endsWith(".json") ? "application/json" : "image/jpeg"),
        async json() {
          return JSON.parse(new TextDecoder().decode(buf));
        },
      };
    },
    async delete(key) {
      store.delete(key);
    },
    async list({ prefix = "" } = {}) {
      const objects = [...store.keys()].filter(k => k.startsWith(prefix)).map(key => ({ key }));
      return { objects, truncated: false };
    },
  };
}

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

async function loginAs(env, username, password) {
  const res = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/auth/login", {
      method: "POST",
      headers: { "Content-Type": "application/json", "CF-Connecting-IP": "1.2.3.4" },
      body: JSON.stringify({ ten_dang_nhap: username, mat_khau: password }),
    }),
    env,
    {}
  );
  return { status: res.status, data: await res.json() };
}

test("no hardcoded Supabase URLs or keys remain in Worker source", () => {
  assert.equal(source.includes("supabase.co"), false);
  assert.equal(source.includes("sb_publishable_"), false);
  assert.equal(source.includes("sb_secret_"), false);
  assert.equal(source.includes("eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9"), false);
});

test("D1 bootstrap admin login, JWT refresh, password change revokes old tokens, and rate-limit blocks brute force", async () => {
  const DB = createTestD1();
  const env = { DB, JWT_SECRET, DMX_ADMIN_INIT_PASS: "InitAdmin#2026" };

  // 1. Bootstrap root admin duongnt on first login
  const first = await loginAs(env, "duongnt", "InitAdmin#2026");
  assert.equal(first.status, 200);
  assert.equal(first.data.ten_dang_nhap, "duongnt");
  assert.equal(first.data.la_admin, true);
  assert.ok(first.data.access_token);
  assert.ok(first.data.refresh_token);

  // 2. /api/dmx/auth/me works with access token
  const meRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/auth/me", {
      headers: { Authorization: `Bearer ${first.data.access_token}` },
    }),
    env,
    {}
  );
  assert.equal(meRes.status, 200);
  const me = await meRes.json();
  assert.equal(me.ten_dang_nhap, "duongnt");
  assert.equal(me.la_admin, true);

  // 3. Refresh token works
  const refRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/auth/refresh", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ refresh_token: first.data.refresh_token }),
    }),
    env,
    {}
  );
  assert.equal(refRes.status, 200);
  const refData = await refRes.json();
  assert.ok(refData.access_token);

  // 4. Changing password requires current password & bumps token_version -> old tokens become invalid
  const pwMissingOld = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/auth/password", {
      method: "POST",
      headers: { Authorization: `Bearer ${first.data.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ mat_khau_moi: "NewAdmin#2026" }),
    }),
    env,
    {}
  );
  assert.equal(pwMissingOld.status, 400);

  const pwWrongOld = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/auth/password", {
      method: "POST",
      headers: { Authorization: `Bearer ${first.data.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ mat_khau_cu: "WrongPass#999", mat_khau_moi: "NewAdmin#2026" }),
    }),
    env,
    {}
  );
  assert.equal(pwWrongOld.status, 403);

  const pwRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/auth/password", {
      method: "POST",
      headers: { Authorization: `Bearer ${first.data.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ mat_khau_cu: "InitAdmin#2026", mat_khau_moi: "NewAdmin#2026" }),
    }),
    env,
    {}
  );
  assert.equal(pwRes.status, 200);
  const pwData = await pwRes.json();
  assert.ok(pwData.access_token);

  const oldTokenMe = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/auth/me", {
      headers: { Authorization: `Bearer ${first.data.access_token}` },
    }),
    env,
    {}
  );
  assert.equal(oldTokenMe.status, 401);

  const newTokenMe = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/auth/me", {
      headers: { Authorization: `Bearer ${pwData.access_token}` },
    }),
    env,
    {}
  );
  assert.equal(newTokenMe.status, 200);

  // 5. Rate limit locks after 5 consecutive failures
  for (let i = 0; i < 5; i++) {
    const bad = await loginAs(env, "duongnt", "wrong-pass");
    assert.equal(bad.status, 401);
  }
  const locked = await loginAs(env, "duongnt", "NewAdmin#2026");
  assert.equal(locked.status, 429);
});

test("Admin RBAC: admin can create/list/patch/delete DMX users; non-admin gets 403", async () => {
  const DB = createTestD1();
  const R2_IMAGES = createMemoryR2();
  const env = { DB, R2_IMAGES, JWT_SECRET, DMX_ADMIN_INIT_PASS: "Admin#2026" };
  const admin = (await loginAs(env, "duongnt", "Admin#2026")).data;

  // Create regular staff user
  const createRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/admin/users", {
      method: "POST",
      headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ ten_dang_nhap: "nhanvien", mat_khau: "Staff#123", la_admin: false }),
    }),
    env,
    {}
  );
  assert.equal(createRes.status, 201);
  const created = await createRes.json();
  assert.equal(created.user.tenDangNhap, "nhanvien");
  assert.equal(created.user.laAdmin, false);

  // Staff login works, but /api/dmx/admin/users returns 403
  const staff = (await loginAs(env, "nhanvien", "Staff#123")).data;
  const forbidden = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/admin/users", {
      headers: { Authorization: `Bearer ${staff.access_token}` },
    }),
    env,
    {}
  );
  assert.equal(forbidden.status, 403);

  // Admin can list both users and delete staff
  const listRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/admin/users", {
      headers: { Authorization: `Bearer ${admin.access_token}` },
    }),
    env,
    {}
  );
  assert.equal(listRes.status, 200);
  const listData = await listRes.json();
  assert.equal(listData.users.length, 1);
  assert.equal(listData.users.some(u => u.tenDangNhap === "duongnt"), false);

  const delRes = await worker.fetch(
    new Request(`https://dmx-line-bot.example/api/dmx/admin/users?user_id=${created.user.id}`, {
      method: "DELETE",
      headers: { Authorization: `Bearer ${admin.access_token}` },
    }),
    env,
    {}
  );
  assert.equal(delRes.status, 200);
});

test("D1 Store CRUD + Daily Data Sync + VPS sync-candidates & store-dataset end-to-end", async () => {
  const DB = createTestD1();
  const R2_IMAGES = createMemoryR2();
  const env = { DB, R2_IMAGES, JWT_SECRET, VPS_R2_UPLOAD_SECRET: VPS_SECRET, DMX_ADMIN_INIT_PASS: "Admin#2026" };
  const admin = (await loginAs(env, "duongnt", "Admin#2026")).data;

  // 1. GET /api/dmx/stores returns default store
  const s1Res = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/stores", {
      headers: { Authorization: `Bearer ${admin.access_token}` },
    }),
    env,
    {}
  );
  assert.equal(s1Res.status, 200);
  const s1 = await s1Res.json();
  assert.equal(s1.sieuThi.length, 1);
  const storeId = s1.sieuThiDangChon;

  // 2. POST /api/dmx/stores adds second store and switches to it
  const addRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/stores", {
      method: "POST",
      headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ hanhDong: "them", maSieuThi: "275QT", tenSieuThi: "275 Quang Trung" }),
    }),
    env,
    {}
  );
  assert.equal(addRes.status, 201);
  const s2 = await addRes.json();
  assert.equal(s2.sieuThi.length, 2);
  const store2Id = s2.sieuThiDangChon;
  assert.notEqual(store2Id, storeId);

  // 3. POST /api/dmx/data saves settings + daily record
  const pushRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/data", {
      method: "POST",
      headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        sieu_thi_id: store2Id,
        cai_dat: { phanTramTargetLuyKe: 110, danhSachNhanVien: [{ maNV: "65255", hoTen: "Thảo" }] },
        cac_ngay: {
          "2026-12-06": {
            khoaNgay: "2026-12-06",
            doanhThu: { doanhThuQuyDoi: 500, targetQuyDoi: 1000 },
            doanhThuNhanVien: [{ maNV: "65255", hoTen: "Thảo", doanhThuQD: 138 }],
          },
        },
      }),
    }),
    env,
    {}
  );
  assert.equal(pushRes.status, 200);

  // 4. GET /api/dmx/data returns exact synced payload
  const pullRes = await worker.fetch(
    new Request(`https://dmx-line-bot.example/api/dmx/data?sid=${store2Id}`, {
      headers: { Authorization: `Bearer ${admin.access_token}` },
    }),
    env,
    {}
  );
  assert.equal(pullRes.status, 200);
  const pulled = await pullRes.json();
  assert.equal(pulled.caiDat.phanTramTargetLuyKe, 110);
  assert.equal(pulled.cacNgay["2026-12-06"].doanhThu.doanhThuQuyDoi, 500);

  // 5. VPS API rejects wrong secret (401) and serves sync-candidates & store-dataset with valid secret
  const vpsUnauth = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/vps/sync-candidates", {
      headers: { Authorization: "Bearer wrong" },
    }),
    env,
    {}
  );
  assert.equal(vpsUnauth.status, 401);

  const candRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/vps/sync-candidates", {
      headers: { Authorization: `Bearer ${VPS_SECRET}` },
    }),
    env,
    {}
  );
  assert.equal(candRes.status, 200);
  const candData = await candRes.json();
  const c2 = candData.candidates.find(c => c.id === store2Id);
  assert.ok(c2);
  assert.equal(c2.latest_ngay, "2026-12-06");

  const dsRes = await worker.fetch(
    new Request(`https://dmx-line-bot.example/api/vps/store-dataset?uid=${admin.user_id}&sid=${store2Id}`, {
      headers: { Authorization: `Bearer ${VPS_SECRET}` },
    }),
    env,
    {}
  );
  assert.equal(dsRes.status, 200);
  const ds = await dsRes.json();
  assert.equal(ds.store.ma_sieu_thi, "275QT");
  assert.equal(ds.days.length, 1);
  assert.equal(ds.days[0].du_lieu.doanhThu.doanhThuQuyDoi, 500);
});

test("/r2/img blocks JSON metadata files and serves valid JPEG with nosniff; /r2/upload rejects SVG", async () => {
  const DB = createTestD1();
  const R2_IMAGES = createMemoryR2();
  const env = { DB, R2_IMAGES, JWT_SECRET, VPS_R2_UPLOAD_SECRET: VPS_SECRET, DMX_ADMIN_INIT_PASS: "Admin#2026" };
  const admin = (await loginAs(env, "duongnt", "Admin#2026")).data;
  const stores = await (await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/stores", { headers: { Authorization: `Bearer ${admin.access_token}` } }),
    env,
    {}
  )).json();
  const storeId = stores.sieuThiDangChon;

  // Reject SVG upload
  const svgRes = await worker.fetch(
    new Request(`https://dmx-line-bot.example/r2/upload?loai=luyke_du_kien&ngay=2026-12-06&sid=${storeId}`, {
      method: "POST",
      headers: { Authorization: `Bearer ${admin.access_token}` },
      body: "<svg onload=alert(1)></svg>",
    }),
    env,
    {}
  );
  assert.equal(svgRes.status, 400);

  // Accept valid JPEG upload via VPS endpoint
  const jpegBytes = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10]);
  const upRes = await worker.fetch(
    new Request(`https://dmx-line-bot.example/api/vps/r2-upload?uid=${admin.user_id}&sid=${storeId}&loai=luyke_du_kien&ngay=2026-12-06`, {
      method: "POST",
      headers: { Authorization: `Bearer ${VPS_SECRET}` },
      body: jpegBytes,
    }),
    env,
    {}
  );
  assert.equal(upRes.status, 200);
  const upBody = await upRes.json();
  assert.equal(upBody.ok, true);

  // Serve JPEG with nosniff (both GET and HEAD); block .json metadata paths
  const imgRes = await worker.fetch(new Request(upBody.url), env, {});
  assert.equal(imgRes.status, 200);
  assert.equal(imgRes.headers.get("X-Content-Type-Options"), "nosniff");

  const headRes = await worker.fetch(new Request(upBody.url, { method: "HEAD" }), env, {});
  assert.equal(headRes.status, 200);
  assert.equal(headRes.headers.get("Content-Type"), "image/jpeg");
  assert.equal(await headRes.text(), "");

  const jsonRes = await worker.fetch(
    new Request(`https://dmx-line-bot.example/r2/img/bot-anh/${admin.user_id}/${storeId}/meta-sk_116719.json`),
    env,
    {}
  );
  assert.equal(jsonRes.status, 400);
});

test("/api/dmx/line/config hides OA C... groups and schedule/reminder APIs reject OA C... groups", async () => {
  const DB = createTestD1();
  const env = { DB, JWT_SECRET, DMX_ADMIN_INIT_PASS: "Admin#2026" };
  const admin = (await loginAs(env, "duongnt", "Admin#2026")).data;
  const stores = await (await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/stores", { headers: { Authorization: `Bearer ${admin.access_token}` } }),
    env,
    {}
  )).json();
  const storeId = stores.sieuThiDangChon;
  const now = new Date().toISOString();

  await DB.batch([
    DB.prepare("INSERT INTO dmx_line_nhom VALUES (?, ?, ?, 1, ?, ?)").bind("Cb38e46aef1a5d6ea3022ec2d327fafd2", admin.user_id, "OA Group", now, now),
    DB.prepare("INSERT INTO dmx_line_nhom VALUES (?, ?, ?, 1, ?, ?)").bind("c13c9aba029c5142d0f414b0c22a888d9", admin.user_id, "VPS Group", now, now),
    DB.prepare("INSERT INTO dmx_line_cau_hinh_nhac VALUES (?, 1, 15, ?)").bind("c13c9aba029c5142d0f414b0c22a888d9", now),
  ]);

  // Saving schedule for VPS c... group succeeds
  const okSched = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/line/schedule", {
      method: "POST",
      headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        line_group_id: "c13c9aba029c5142d0f414b0c22a888d9",
        sieu_thi_id: storeId,
        gio: "09:30",
        cac_thu: [1, 2],
        cac_noi_dung: ["dmx_text_v1:@all hi"],
        kieu_gui: "text",
      }),
    }),
    env,
    {}
  );
  assert.equal(okSched.status, 200);

  // Config returns only VPS c... group
  const cfgRes = await worker.fetch(
    new Request(`https://dmx-line-bot.example/api/dmx/line/config?sid=${storeId}`, {
      headers: { Authorization: `Bearer ${admin.access_token}` },
    }),
    env,
    {}
  );
  const cfg = await cfgRes.json();
  assert.equal(cfg.nhom.length, 1);
  assert.equal(cfg.nhom[0].line_group_id, "c13c9aba029c5142d0f414b0c22a888d9");
  assert.equal(cfg.nhom[0].bat_nhac_phan_hoi, true);
  assert.equal(cfg.lich.length, 1);

  // Rejects OA C... group for schedule and reminder
  const badSched = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/line/schedule", {
      method: "POST",
      headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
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
  assert.equal(badSched.status, 400);

  const badRem = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/line/reminder", {
      method: "POST",
      headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ line_group_id: "Cb38e46aef1a5d6ea3022ec2d327fafd2", bat_nhac_phan_hoi: true, so_phut_cho: 15 }),
    }),
    env,
    {}
  );
  assert.equal(badRem.status, 400);
});

test("OA Bot webhook msnv/sk reads verbatim names from D1 and appends stale-image notice when needed", async () => {
  const DB = createTestD1();
  const R2_IMAGES = createMemoryR2();
  const env = {
    DB,
    R2_IMAGES,
    JWT_SECRET,
    LINE_CHANNEL_SECRET: LINE_SECRET,
    LINE_CHANNEL_ACCESS_TOKEN: "line-tok",
    DMX_ADMIN_INIT_PASS: "Admin#2026",
  };
  const admin = (await loginAs(env, "duongnt", "Admin#2026")).data;
  const stores = await (await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/stores", { headers: { Authorization: `Bearer ${admin.access_token}` } }),
    env,
    {}
  )).json();
  const storeId = stores.sieuThiDangChon;
  const todayVN = new Date(Date.now() + 7 * 3600_000).toISOString().slice(0, 10);
  const nowIso = new Date().toISOString();
  const staleIso = new Date(Date.now() - 120_000).toISOString();

  await DB.batch([
    DB.prepare("INSERT INTO dmx_line_lien_ket VALUES (?, ?, ?, ?)").bind("U_TEST_LINE", admin.user_id, nowIso, nowIso),
    DB.prepare("UPDATE dmx_sieu_thi SET cai_dat = ?, ngay_cap_nhat = ? WHERE id = ?").bind(
      JSON.stringify({
        danhSachCumTuLocBo: [],
        danhSachNhanVien: [
          { maNV: "285688", hoTen: "Lê Tuấn" },
          { maNV: "54453", hoTen: "Nguyễn Thanh Dũng" },
        ],
      }),
      staleIso,
      storeId
    ),
    DB.prepare("INSERT INTO dmx_du_lieu_ngay VALUES (?, ?, ?, ?, ?, ?, ?)").bind(
      crypto.randomUUID(),
      admin.user_id,
      storeId,
      todayVN,
      JSON.stringify({
        thongTinDonVi: "275 QUANG TRUNG",
        doanhThu: { doanhThuQuyDoi: 500, targetQuyDoi: 1000 },
        danhSachThiDua: [
          { tenNganhHang: "Loa", tenNganhHangGoc: "T12 - Loa", thucHien: 12.58, target: 40 },
          { tenNganhHang: "Trả chậm (Không tính HC) & Ví", tenNganhHangGoc: "T12 - Trả chậm (Không tính HC) & Ví", thucHien: 100, target: 200 },
        ],
        doanhThuNhanVien: [{ maNV: "285688", hoTen: "Lê Tuấn", doanhThuQD: 82, soLuong: 7, phanTramQuyDoi: 8.3 }],
        thiDuaNhanVien: {
          "T12 LOA": { "285688": 25, "54453": 0 },
          "TRA CHAM (KHONG TINH HC) & VI TRA SAU": { "285688": 50, "54453": 20 },
        },
      }),
      nowIso,
      nowIso
    ),
    DB.prepare("INSERT INTO dmx_line_anh_bao_cao VALUES (?, ?, ?, ?, 'r2', NULL, ?, ?, NULL)").bind(
      admin.user_id,
      storeId,
      "xep_hang_nv_luyke",
      todayVN,
      `https://dmx-line-bot.example/r2/img/bot-anh/${admin.user_id}/${storeId}/xep_hang_nv_luyke-1.jpg`,
      staleIso
    ),
  ]);

  const replies = [];
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async (input, options = {}) => {
    const u = new URL(input);
    if (u.hostname === "api.line.me" && u.pathname.endsWith("/reply")) {
      replies.push(JSON.parse(options.body));
      return Response.json({});
    }
    throw new Error(`Unexpected fetch: ${u.toString()}`);
  };
  try {
    const body = JSON.stringify({
      events: [
        { type: "message", replyToken: "rt-1", source: { type: "user", userId: "U_TEST_LINE" }, message: { type: "text", text: "msnv 285688" } },
        { type: "message", replyToken: "rt-2", source: { type: "user", userId: "U_TEST_LINE" }, message: { type: "text", text: "nhanvien" } },
        { type: "message", replyToken: "rt-3", source: { type: "group", groupId: "Cb38e46aef1a5d6ea3022ec2d327fafd2", userId: "U_TEST_LINE" }, message: { type: "text", text: "/gannhom 123456" } },
      ],
    });
    const tasks = [];
    const res = await worker.fetch(
      new Request("https://dmx-line-bot.example/webhook", {
        method: "POST",
        headers: { "x-line-signature": await signLineBody(body, LINE_SECRET) },
        body,
      }),
      env,
      { waitUntil: p => tasks.push(p) }
    );
    assert.equal(res.status, 200);
    await Promise.all(tasks);
    assert.equal(replies.length, 2); // /gannhom ignored by OA
    const rMsnv = replies.find(r => r.replyToken === "rt-1");
    const rNv = replies.find(r => r.replyToken === "rt-2");
    assert.ok(rMsnv && rNv);
    assert.match(rMsnv.messages[0].text, /Lê Tuấn \(285688\)/);
    assert.match(rMsnv.messages[0].text, /T12 - Loa: 125%/);
    assert.equal(rNv.messages[0].type, "image");
    assert.match(rNv.messages[1].text, /VPS đang dựng ảnh mới/);
  } finally {
    globalThis.fetch = oldFetch;
  }
});

test("OA Bot scheduled() cleans expired D1 temp rows and NEVER calls LINE API", async () => {
  const DB = createTestD1();
  const pastIso = new Date(Date.now() - 3600_000).toISOString();
  await DB.prepare("INSERT INTO dmx_line_ma_lien_ket VALUES ('h1', 'U1', ?, ?)").bind(pastIso, pastIso).run();
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async (input) => {
    throw new Error(`scheduled() should not call network: ${input}`);
  };
  try {
    const tasks = [];
    await worker.scheduled({}, { DB, LINE_CHANNEL_ACCESS_TOKEN: "tok" }, { waitUntil: p => tasks.push(p) });
    await Promise.all(tasks);
    const left = await DB.prepare("SELECT COUNT(*) AS c FROM dmx_line_ma_lien_ket").first();
    assert.equal(left.c, 0);
  } finally {
    globalThis.fetch = oldFetch;
  }
});

test("/api/vps/poll reads only 1 D1 meta row when idle and flips versions immediately on data/schedule/reminder writes (never on R2 upload)", async () => {
  const DB = createTestD1();
  const R2_IMAGES = createMemoryR2();
  const env = { DB, R2_IMAGES, JWT_SECRET, VPS_R2_UPLOAD_SECRET: VPS_SECRET, DMX_ADMIN_INIT_PASS: "Admin#2026" };
  const admin = (await loginAs(env, "duongnt", "Admin#2026")).data;
  const stores = await (await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/stores", { headers: { Authorization: `Bearer ${admin.access_token}` } }),
    env,
    {}
  )).json();
  const storeId = stores.sieuThiDangChon;
  const now = new Date().toISOString();
  await DB.prepare("INSERT INTO dmx_line_nhom VALUES (?, ?, ?, 1, ?, ?)").bind("c13c9aba029c5142d0f414b0c22a888d9", admin.user_id, "VPS Group", now, now).run();

  const poll = async (dv = 0, sv = 0, extra = "") => {
    const res = await worker.fetch(
      new Request(`https://dmx-line-bot.example/api/vps/poll?data_ver=${dv}&sched_ver=${sv}${extra}`, {
        headers: { Authorization: `Bearer ${VPS_SECRET}` },
      }),
      env,
      {}
    );
    assert.equal(res.status, 200);
    return await res.json();
  };

  // 1. Initial poll returns both datasets + positive versions
  const p0 = await poll(0, 0);
  assert.equal(p0.data_changed, true);
  assert.equal(p0.sched_changed, true);
  assert.ok(p0.data_ver >= 1);
  assert.ok(p0.sched_ver >= 1);
  assert.equal(p0.candidates.length, 1);

  // 2. Idle poll executes EXACTLY 1 D1 query (SELECT data_ver, sched_ver FROM dmx_sync_meta WHERE id = 1)
  DB.resetQueryCount();
  const pIdle = await poll(p0.data_ver, p0.sched_ver);
  assert.equal(DB.getQueryCount(), 1, "Idle /api/vps/poll must execute exactly 1 D1 query");
  assert.equal(pIdle.data_changed, false);
  assert.equal(pIdle.sched_changed, false);
  assert.equal("candidates" in pIdle, false);
  assert.equal("schedules" in pIdle, false);

  // Legacy endpoints with matching ?ver= also short-circuit to 1 query
  DB.resetQueryCount();
  const legCand = await (await worker.fetch(
    new Request(`https://dmx-line-bot.example/api/vps/sync-candidates?ver=${p0.data_ver}`, {
      headers: { Authorization: `Bearer ${VPS_SECRET}` },
    }),
    env,
    {}
  )).json();
  assert.equal(legCand.unchanged, true);
  assert.equal(DB.getQueryCount(), 1);

  DB.resetQueryCount();
  const legSched = await (await worker.fetch(
    new Request(`https://dmx-line-bot.example/api/vps/schedules-and-reminders?ver=${p0.sched_ver}`, {
      headers: { Authorization: `Bearer ${VPS_SECRET}` },
    }),
    env,
    {}
  )).json();
  assert.equal(legSched.unchanged, true);
  assert.equal(DB.getQueryCount(), 1);

  // 3. POST /api/dmx/data bumps ONLY data_ver
  const dataRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/data", {
      method: "POST",
      headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        sieu_thi_id: storeId,
        cac_ngay: { "2026-12-07": { doanhThu: { doanhThuQuyDoi: 321 } } },
      }),
    }),
    env,
    {}
  );
  assert.equal(dataRes.status, 200);

  const pAfterData = await poll(p0.data_ver, p0.sched_ver);
  assert.equal(pAfterData.data_changed, true);
  assert.equal(pAfterData.sched_changed, false);
  assert.ok(pAfterData.data_ver > p0.data_ver);
  assert.equal(pAfterData.candidates[0].latest_ngay, "2026-12-07");

  // 4. POST /api/vps/r2-upload MUST NOT bump data_ver (prevents render loops)
  const jpegBytes = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10]);
  const r2Res = await worker.fetch(
    new Request(`https://dmx-line-bot.example/api/vps/r2-upload?uid=${admin.user_id}&sid=${storeId}&loai=luyke_du_kien&ngay=2026-12-07`, {
      method: "POST",
      headers: { Authorization: `Bearer ${VPS_SECRET}` },
      body: jpegBytes,
    }),
    env,
    {}
  );
  assert.equal(r2Res.status, 200);
  const pAfterR2 = await poll(pAfterData.data_ver, pAfterData.sched_ver);
  assert.equal(pAfterR2.data_changed, false);
  assert.equal(pAfterR2.sched_changed, false);

  // 5. Schedule creation, reminder toggle, and schedule mark bump ONLY sched_ver
  const schedRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/line/schedule", {
      method: "POST",
      headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        line_group_id: "c13c9aba029c5142d0f414b0c22a888d9",
        sieu_thi_id: storeId,
        gio: "10:00",
        cac_thu: [1, 2, 3],
        cac_noi_dung: ["luyke_du_kien"],
        kieu_gui: "anh",
      }),
    }),
    env,
    {}
  );
  assert.equal(schedRes.status, 200);
  const schedId = (await schedRes.json()).lich.id;

  const pAfterSched = await poll(pAfterData.data_ver, pAfterData.sched_ver);
  assert.equal(pAfterSched.data_changed, false);
  assert.equal(pAfterSched.sched_changed, true);
  assert.equal(pAfterSched.schedules.length, 1);

  const remRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/line/reminder", {
      method: "POST",
      headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ line_group_id: "c13c9aba029c5142d0f414b0c22a888d9", bat_nhac_phan_hoi: true, so_phut_cho: 20 }),
    }),
    env,
    {}
  );
  assert.equal(remRes.status, 200);

  const pAfterRem = await poll(pAfterSched.data_ver, pAfterSched.sched_ver);
  assert.equal(pAfterRem.sched_changed, true);
  assert.equal(pAfterRem.reminders.length, 1);
  assert.equal(pAfterRem.reminders[0].so_phut_cho, 20);

  const markRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/vps/schedule-mark", {
      method: "POST",
      headers: { Authorization: `Bearer ${VPS_SECRET}`, "Content-Type": "application/json" },
      body: JSON.stringify({ id: schedId }),
    }),
    env,
    {}
  );
  assert.equal(markRes.status, 200);

  const pAfterMark = await poll(pAfterRem.data_ver, pAfterRem.sched_ver);
  assert.equal(pAfterMark.sched_changed, true);
  assert.ok(pAfterMark.schedules[0].lan_gui_cuoi);

  const delSched = await worker.fetch(
    new Request(`https://dmx-line-bot.example/api/dmx/line/schedule?id=${schedId}`, {
      method: "DELETE",
      headers: { Authorization: `Bearer ${admin.access_token}` },
    }),
    env,
    {}
  );
  assert.equal(delSched.status, 200);

  const pAfterDel = await poll(pAfterMark.data_ver, pAfterMark.sched_ver);
  assert.equal(pAfterDel.sched_changed, true);
  assert.equal(pAfterDel.schedules.length, 0);
});

test("Admin cho_dung_bot permission defaults OFF for regular users and enforces both Bot OA & Bot VPS end-to-end", async () => {
  const DB = createTestD1();
  const R2_IMAGES = createMemoryR2();
  const env = {
    DB,
    R2_IMAGES,
    JWT_SECRET,
    VPS_R2_UPLOAD_SECRET: VPS_SECRET,
    LINE_CHANNEL_SECRET: LINE_SECRET,
    LINE_CHANNEL_ACCESS_TOKEN: "line-tok",
    DMX_ADMIN_INIT_PASS: "Admin#2026",
  };
  const admin = (await loginAs(env, "duongnt", "Admin#2026")).data;
  assert.equal(admin.cho_dung_bot, true);

  // Root admin cannot have cho_dung_bot turned off
  const rootOffRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/admin/users", {
      method: "PATCH",
      headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ user_id: admin.user_id, cho_dung_bot: false }),
    }),
    env,
    {}
  );
  assert.equal(rootOffRes.status, 400);

  // 1. Create regular staff user -> defaults to choDungBot = false
  const createRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/admin/users", {
      method: "POST",
      headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ ten_dang_nhap: "staffbot", mat_khau: "Staff#123", la_admin: false }),
    }),
    env,
    {}
  );
  assert.equal(createRes.status, 201);
  const created = await createRes.json();
  assert.equal(created.user.choDungBot, false);

  const staff = (await loginAs(env, "staffbot", "Staff#123")).data;
  assert.equal(staff.cho_dung_bot, false);
  const staffStores = await (await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/stores", { headers: { Authorization: `Bearer ${staff.access_token}` } }),
    env,
    {}
  )).json();
  const staffStoreId = staffStores.sieuThiDangChon;

  // Baseline VPS poll before staff syncs data
  const poll0 = await (await worker.fetch(
    new Request("https://dmx-line-bot.example/api/vps/poll?data_ver=0&sched_ver=0", {
      headers: { Authorization: `Bearer ${VPS_SECRET}` },
    }),
    env,
    {}
  )).json();
  assert.equal(poll0.candidates.some(c => c.nguoi_dung_id === staff.user_id), false, "Locked user must be excluded from VPS R2 sync candidates");

  // 2. Locked staff CAN still sync app data normally, and does NOT wake VPS poll
  const pushData = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/data", {
      method: "POST",
      headers: { Authorization: `Bearer ${staff.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        sieu_thi_id: staffStoreId,
        cac_ngay: { "2026-12-07": { doanhThu: { doanhThuQuyDoi: 120, targetQuyDoi: 200 } } },
      }),
    }),
    env,
    {}
  );
  assert.equal(pushData.status, 200);
  const pollIdle = await (await worker.fetch(
    new Request(`https://dmx-line-bot.example/api/vps/poll?data_ver=${poll0.data_ver}&sched_ver=${poll0.sched_ver}`, {
      headers: { Authorization: `Bearer ${VPS_SECRET}` },
    }),
    env,
    {}
  )).json();
  assert.equal(pollIdle.data_changed, false);

  // 3. Locked staff is blocked (403) from all Bot LINE actions, while GET /api/dmx/line/config returns cho_dung_bot: false
  const cfgLocked = await (await worker.fetch(
    new Request(`https://dmx-line-bot.example/api/dmx/line/config?sid=${staffStoreId}`, {
      headers: { Authorization: `Bearer ${staff.access_token}` },
    }),
    env,
    {}
  )).json();
  assert.equal(cfgLocked.cho_dung_bot, false);

  const codeLocked = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/line/group-code", {
      method: "POST",
      headers: { Authorization: `Bearer ${staff.access_token}` },
    }),
    env,
    {}
  );
  assert.equal(codeLocked.status, 403);

  const linkLocked = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/line/link", {
      method: "POST",
      headers: { Authorization: `Bearer ${staff.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ ma: "123456" }),
    }),
    env,
    {}
  );
  assert.equal(linkLocked.status, 403);

  // 4. Admin enables cho_dung_bot = true for staff -> bumps data_ver & sched_ver immediately
  const enableRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/admin/users", {
      method: "PATCH",
      headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ user_id: staff.user_id, cho_dung_bot: true }),
    }),
    env,
    {}
  );
  assert.equal(enableRes.status, 200);

  const pollEnabled = await (await worker.fetch(
    new Request(`https://dmx-line-bot.example/api/vps/poll?data_ver=${poll0.data_ver}&sched_ver=${poll0.sched_ver}`, {
      headers: { Authorization: `Bearer ${VPS_SECRET}` },
    }),
    env,
    {}
  )).json();
  assert.equal(pollEnabled.data_changed, true);
  assert.equal(pollEnabled.sched_changed, true);
  assert.equal(pollEnabled.candidates.some(c => c.nguoi_dung_id === staff.user_id), true);

  // Staff can now generate group code, bind VPS group, create schedule & reminder
  const codeOk = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/line/group-code", {
      method: "POST",
      headers: { Authorization: `Bearer ${staff.access_token}` },
    }),
    env,
    {}
  );
  assert.equal(codeOk.status, 200);
  const { ma } = await codeOk.json();
  const maHashBuf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(ma));
  const maHash = Array.from(new Uint8Array(maHashBuf), b => b.toString(16).padStart(2, "0")).join("");

  const bindRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/vps/group-bind", {
      method: "POST",
      headers: { Authorization: `Bearer ${VPS_SECRET}`, "Content-Type": "application/json" },
      body: JSON.stringify({ ma_hash: maHash, line_group_id: "c_staff_group_1", ten_nhom: "Nhóm Staff" }),
    }),
    env,
    {}
  );
  assert.equal(bindRes.status, 200);

  const schedRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/line/schedule", {
      method: "POST",
      headers: { Authorization: `Bearer ${staff.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        line_group_id: "c_staff_group_1",
        sieu_thi_id: staffStoreId,
        gio: "08:30",
        cac_thu: [1, 2, 3, 4, 5],
        cac_noi_dung: ["luyke_du_kien"],
        kieu_gui: "anh",
      }),
    }),
    env,
    {}
  );
  assert.equal(schedRes.status, 200);
  const schedId = (await schedRes.json()).lich.id;

  const remRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/line/reminder", {
      method: "POST",
      headers: { Authorization: `Bearer ${staff.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ line_group_id: "c_staff_group_1", bat_nhac_phan_hoi: true, so_phut_cho: 15 }),
    }),
    env,
    {}
  );
  assert.equal(remRes.status, 200);

  // Link personal LINE account for OA testing
  const nowIso = new Date().toISOString();
  await DB.prepare("INSERT INTO dmx_line_lien_ket VALUES (?, ?, ?, ?)").bind("U_STAFF_LINE", staff.user_id, nowIso, nowIso).run();

  // Verify VPS sees active schedule + reminder
  const activeBefore = await (await worker.fetch(
    new Request(`https://dmx-line-bot.example/api/vps/schedule-active?id=${schedId}`, {
      headers: { Authorization: `Bearer ${VPS_SECRET}` },
    }),
    env,
    {}
  )).json();
  assert.equal(activeBefore.active, true);

  // 5. Admin revokes cho_dung_bot = false -> Bot VPS schedules/reminders/candidates AND Bot OA webhook block IMMEDIATELY
  const disableRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/admin/users", {
      method: "PATCH",
      headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ user_id: staff.user_id, cho_dung_bot: false }),
    }),
    env,
    {}
  );
  assert.equal(disableRes.status, 200);

  const pollRevoked = await (await worker.fetch(
    new Request("https://dmx-line-bot.example/api/vps/poll?data_ver=0&sched_ver=0", {
      headers: { Authorization: `Bearer ${VPS_SECRET}` },
    }),
    env,
    {}
  )).json();
  assert.equal(pollRevoked.candidates.some(c => c.nguoi_dung_id === staff.user_id), false);
  assert.equal(pollRevoked.schedules.some(s => s.id === schedId), false);
  assert.equal(pollRevoked.reminders.some(r => r.line_group_id === "c_staff_group_1"), false);

  const activeAfter = await (await worker.fetch(
    new Request(`https://dmx-line-bot.example/api/vps/schedule-active?id=${schedId}`, {
      headers: { Authorization: `Bearer ${VPS_SECRET}` },
    }),
    env,
    {}
  )).json();
  assert.equal(activeAfter.active, false);

  // Bot OA webhook must reply with permission-denied message
  const replies = [];
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async (input, options = {}) => {
    const u = new URL(input);
    if (u.hostname === "api.line.me" && u.pathname.endsWith("/reply")) {
      replies.push(JSON.parse(options.body));
      return Response.json({});
    }
    throw new Error(`Unexpected fetch: ${u.toString()}`);
  };
  try {
    const body = JSON.stringify({
      events: [
        { type: "message", replyToken: "rt-deny", source: { type: "user", userId: "U_STAFF_LINE" }, message: { type: "text", text: "doanhthu" } },
        { type: "message", replyToken: "rt-acc", source: { type: "user", userId: "U_STAFF_LINE" }, message: { type: "text", text: "taikhoan" } },
      ],
    });
    const tasks = [];
    const res = await worker.fetch(
      new Request("https://dmx-line-bot.example/webhook", {
        method: "POST",
        headers: { "x-line-signature": await signLineBody(body, LINE_SECRET) },
        body,
      }),
      env,
      { waitUntil: p => tasks.push(p) }
    );
    assert.equal(res.status, 200);
    await Promise.all(tasks);
    const rDeny = replies.find(r => r.replyToken === "rt-deny");
    const rAcc = replies.find(r => r.replyToken === "rt-acc");
    assert.match(rDeny.messages[0].text, /chưa được Admin cấp quyền sử dụng Bot LINE/);
    assert.match(rAcc.messages[0].text, /Đang khóa/);
  } finally {
    globalThis.fetch = oldFetch;
  }
});

test("Admin cho_xem_thi_dua_tinh and cho_xem_don_hang_xa tab permissions default by role and update via PATCH", async () => {
  const DB = createTestD1();
  const env = { DB, JWT_SECRET, DMX_ADMIN_INIT_PASS: "Admin#2026" };
  const admin = (await loginAs(env, "duongnt", "Admin#2026")).data;
  assert.equal(admin.cho_xem_thi_dua_tinh, true);
  assert.equal(admin.cho_xem_don_hang_xa, true);

  // Root admin tabs cannot be turned off
  const rootOffTd = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/admin/users", {
      method: "PATCH",
      headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ user_id: admin.user_id, cho_xem_thi_dua_tinh: false }),
    }),
    env,
    {}
  );
  assert.equal(rootOffTd.status, 400);

  const rootOffDh = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/admin/users", {
      method: "PATCH",
      headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ user_id: admin.user_id, cho_xem_don_hang_xa: false }),
    }),
    env,
    {}
  );
  assert.equal(rootOffDh.status, 400);

  // Create regular user -> both tabs default OFF
  const createRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/admin/users", {
      method: "POST",
      headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ ten_dang_nhap: "tabuser", mat_khau: "Staff#123", la_admin: false }),
    }),
    env,
    {}
  );
  assert.equal(createRes.status, 201);
  const created = await createRes.json();
  assert.equal(created.user.choXemThiDuaTinh, false);
  assert.equal(created.user.choXemDonHangXa, false);

  const uLogin = (await loginAs(env, "tabuser", "Staff#123")).data;
  assert.equal(uLogin.cho_xem_thi_dua_tinh, false);
  assert.equal(uLogin.cho_xem_don_hang_xa, false);

  // Enable only Thi dua Tinh -> reflected in /api/dmx/auth/me and /api/dmx/admin/users
  const patchTd = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/admin/users", {
      method: "PATCH",
      headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ user_id: uLogin.user_id, cho_xem_thi_dua_tinh: true }),
    }),
    env,
    {}
  );
  assert.equal(patchTd.status, 200);

  const me1 = await (await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/auth/me", {
      headers: { Authorization: `Bearer ${uLogin.access_token}` },
    }),
    env,
    {}
  )).json();
  assert.equal(me1.cho_xem_thi_dua_tinh, true);
  assert.equal(me1.cho_xem_don_hang_xa, false);

  // Enable Don hang theo Xa -> reflected on /api/dmx/auth/refresh too
  const patchDh = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/admin/users", {
      method: "PATCH",
      headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ user_id: uLogin.user_id, cho_xem_don_hang_xa: true }),
    }),
    env,
    {}
  );
  assert.equal(patchDh.status, 200);

  const refreshed = await (await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/auth/refresh", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ refresh_token: uLogin.refresh_token }),
    }),
    env,
    {}
  )).json();
  assert.equal(refreshed.cho_xem_thi_dua_tinh, true);
  assert.equal(refreshed.cho_xem_don_hang_xa, true);
});

async function signFacebookBody(body, appSecret) {
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(appSecret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"]
  );
  const sig = await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(body));
  const hex = Array.from(new Uint8Array(sig), b => b.toString(16).padStart(2, "0")).join("");
  return `sha256=${hex}`;
}

test("Facebook Messenger AI: encrypted token storage, webhook HMAC, Gemini reply, dedup, human takeover, and LINE lead alert", async () => {
  const DB = createTestD1();
  const env = {
    DB,
    JWT_SECRET,
    DMX_ADMIN_INIT_PASS: "Admin#2026",
    LINE_CHANNEL_ACCESS_TOKEN: "line-access-token-test",
  };
  const admin = (await loginAs(env, "duongnt", "Admin#2026")).data;

  // Store Gemini API Key in user's D1 store settings + link personal LINE for lead alert
  const stores = await (await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/stores", {
      headers: { Authorization: `Bearer ${admin.access_token}` },
    }),
    env,
    {}
  )).json();
  const storeId = stores.sieuThi[0].id;
  await DB.prepare("UPDATE dmx_sieu_thi SET cai_dat = ? WHERE id = ?")
    .bind(JSON.stringify({ geminiApiKey: "AQ.TestKeyForMessengerAI1234567890" }), storeId)
    .run();
  const nowIso = new Date().toISOString();
  await DB.prepare("INSERT INTO dmx_line_lien_ket VALUES (?, ?, ?, ?)").bind("U_OWNER_LINE", admin.user_id, nowIso, nowIso).run();

  // 1. Privacy & Terms pages return 200 HTML for Meta App Review
  const privacyRes = await worker.fetch(new Request("https://dmx-line-bot.example/fb/privacy"), env, {});
  assert.equal(privacyRes.status, 200);
  assert.match(await privacyRes.text(), /Chính sách Quyền riêng tư/);

  // 2. Save Fanpage AI config via authenticated API
  const pageId = "102938475612345";
  const rawPageToken = "EAA_SECRET_PAGE_TOKEN_9876543210_XY99";
  const rawAppSecret = "fb_app_secret_super_private_12345";
  const saveRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/fb-messenger/pages", {
      method: "POST",
      headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        page_id: pageId,
        ten_fanpage: "Điện Máy Xanh 275 Quang Trung",
        page_access_token: rawPageToken,
        app_secret: rawAppSecret,
        bat_ai: true,
        ten_sieu_thi: "ĐMX 275 Quang Trung",
        dia_chi: "275 Quang Trung",
        hotline: "0901234567",
        kien_thuc: "Tivi Samsung 55 inch trả góp 0% trong 6 tháng.",
        phut_tam_dung_khi_nv_tra_loi: 60,
        bao_tin_line_khi_co_sdt: true,
      }),
    }),
    env,
    {}
  );
  assert.equal(saveRes.status, 200);
  const savedJson = await saveRes.json();
  assert.equal(savedJson.page.co_token, true);
  assert.equal(savedJson.page.token_cuoi, "XY99");
  assert.equal(savedJson.page.co_app_secret, true);
  assert.equal(savedJson.page.bat_ai, true);
  assert.equal(JSON.stringify(savedJson).includes(rawPageToken), false);
  assert.equal(JSON.stringify(savedJson).includes(rawAppSecret), false);
  const verifyToken = savedJson.page.verify_token;
  assert.match(verifyToken, /^dmx_fb_[0-9a-f]{24}$/);

  // Verify encrypted at rest in D1 (no plaintext stored)
  const rawRow = await DB.prepare("SELECT page_access_token_enc, app_secret_enc FROM dmx_fb_messenger_pages WHERE page_id = ?").bind(pageId).first();
  assert.equal(rawRow.page_access_token_enc.startsWith("v1:"), true);
  assert.equal(rawRow.page_access_token_enc.includes(rawPageToken), false);
  assert.equal(rawRow.app_secret_enc.startsWith("v1:"), true);
  assert.equal(rawRow.app_secret_enc.includes(rawAppSecret), false);

  // 3. GET /fb/webhook verifies challenge correctly and rejects bad verify_token
  const verifyOk = await worker.fetch(
    new Request(`https://dmx-line-bot.example/fb/webhook?hub.mode=subscribe&hub.verify_token=${verifyToken}&hub.challenge=CHALLENGE_OK_99`),
    env,
    {}
  );
  assert.equal(verifyOk.status, 200);
  assert.equal(await verifyOk.text(), "CHALLENGE_OK_99");

  const verifyBad = await worker.fetch(
    new Request("https://dmx-line-bot.example/fb/webhook?hub.mode=subscribe&hub.verify_token=wrong&hub.challenge=123"),
    env,
    {}
  );
  assert.equal(verifyBad.status, 403);

  // 4. POST /fb/webhook rejects invalid HMAC signature (401)
  const msgPayload = JSON.stringify({
    object: "page",
    entry: [
      {
        id: pageId,
        messaging: [
          {
            sender: { id: "PSID_KHACH_1" },
            recipient: { id: pageId },
            timestamp: Date.now(),
            message: { mid: "mid_in_001", text: "Tivi 55 inch có trả góp 0% không? Gọi mình 0912 345 678 nhé" },
          },
        ],
      },
    ],
  });
  const badSigRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/fb/webhook", {
      method: "POST",
      headers: { "x-hub-signature-256": "sha256=0000000000000000000000000000000000000000000000000000000000000000" },
      body: msgPayload,
    }),
    env,
    { waitUntil: () => {} }
  );
  assert.equal(badSigRes.status, 401);

  // 5. Valid signed webhook triggers Gemini reply, Meta send with bot metadata, and LINE phone alert
  const fbSentMessages = [];
  const linePushes = [];
  let geminiCalls = 0;
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async (input, options = {}) => {
    const u = new URL(input);
    if (u.hostname === "generativelanguage.googleapis.com") {
      geminiCalls++;
      return Response.json({
        candidates: [{ content: { parts: [{ text: "Dạ chào anh/chị! Tivi Samsung 55 inch bên em có trả góp 0% trong 6 tháng ạ. Em đã ghi nhận SĐT và nhân viên sẽ gọi hỗ trợ ngay!" }] } }],
      });
    }
    if (u.hostname === "graph.facebook.com" && u.pathname.endsWith("/me/messages")) {
      const body = JSON.parse(options.body);
      if (body.message) {
        fbSentMessages.push(body);
        return Response.json({ recipient_id: body.recipient.id, message_id: `mid_bot_${fbSentMessages.length}` });
      }
      return Response.json({ recipient_id: body.recipient.id });
    }
    if (u.hostname === "graph.facebook.com" && u.pathname.includes("PSID_KHACH_1")) {
      return Response.json({ first_name: "Nam", last_name: "Nguyễn" });
    }
    if (u.hostname === "api.line.me" && u.pathname.endsWith("/push")) {
      linePushes.push(JSON.parse(options.body));
      return Response.json({});
    }
    throw new Error(`Unexpected fetch: ${u.toString()}`);
  };

  try {
    const tasks = [];
    const okRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/fb/webhook", {
        method: "POST",
        headers: { "x-hub-signature-256": await signFacebookBody(msgPayload, rawAppSecret) },
        body: msgPayload,
      }),
      env,
      { waitUntil: p => tasks.push(p) }
    );
    assert.equal(okRes.status, 200);
    await Promise.all(tasks);

    assert.equal(geminiCalls, 1);
    assert.equal(fbSentMessages.length, 1);
    assert.equal(fbSentMessages[0].recipient.id, "PSID_KHACH_1");
    assert.equal(fbSentMessages[0].message.metadata, "dmx_ai_bot");
    assert.match(fbSentMessages[0].message.text, /trả góp 0%/);
    assert.equal(linePushes.length, 1);
    assert.equal(linePushes[0].to, "U_OWNER_LINE");
    assert.match(linePushes[0].messages[0].text, /0912345678/);

    // 6. Deduplication: re-sending exact same mid_in_001 does NOT double-reply
    const dupTasks = [];
    await worker.fetch(
      new Request("https://dmx-line-bot.example/fb/webhook", {
        method: "POST",
        headers: { "x-hub-signature-256": await signFacebookBody(msgPayload, rawAppSecret) },
        body: msgPayload,
      }),
      env,
      { waitUntil: p => dupTasks.push(p) }
    );
    await Promise.all(dupTasks);
    assert.equal(geminiCalls, 1);
    assert.equal(fbSentMessages.length, 1);

    // 7. Echo from our own bot (metadata=dmx_ai_bot) must NOT pause AI
    const botEchoPayload = JSON.stringify({
      object: "page",
      entry: [{
        id: pageId,
        messaging: [{
          sender: { id: pageId },
          recipient: { id: "PSID_KHACH_1" },
          message: { is_echo: true, mid: "mid_bot_1", text: "Bot reply", metadata: "dmx_ai_bot" },
        }],
      }],
    });
    const echoBotTasks = [];
    await worker.fetch(
      new Request("https://dmx-line-bot.example/fb/webhook", {
        method: "POST",
        headers: { "x-hub-signature-256": await signFacebookBody(botEchoPayload, rawAppSecret) },
        body: botEchoPayload,
      }),
      env,
      { waitUntil: p => echoBotTasks.push(p) }
    );
    await Promise.all(echoBotTasks);
    const threadAfterBotEcho = await DB.prepare("SELECT tam_dung_den FROM dmx_fb_messenger_threads WHERE page_id = ? AND sender_psid = ?").bind(pageId, "PSID_KHACH_1").first();
    assert.equal(Number(threadAfterBotEcho.tam_dung_den), 0);

    // 8. Echo from human staff pauses AI -> subsequent customer message must NOT trigger Gemini
    const staffEchoPayload = JSON.stringify({
      object: "page",
      entry: [{
        id: pageId,
        messaging: [{
          sender: { id: pageId },
          recipient: { id: "PSID_KHACH_1" },
          message: { is_echo: true, mid: "mid_staff_1", text: "Em là nhân viên Tuấn, để em kiểm tra kho ạ" },
        }],
      }],
    });
    const staffTasks = [];
    await worker.fetch(
      new Request("https://dmx-line-bot.example/fb/webhook", {
        method: "POST",
        headers: { "x-hub-signature-256": await signFacebookBody(staffEchoPayload, rawAppSecret) },
        body: staffEchoPayload,
      }),
      env,
      { waitUntil: p => staffTasks.push(p) }
    );
    await Promise.all(staffTasks);

    const followUpPayload = JSON.stringify({
      object: "page",
      entry: [{
        id: pageId,
        messaging: [{
          sender: { id: "PSID_KHACH_1" },
          recipient: { id: pageId },
          message: { mid: "mid_in_002", text: "Ok cảm ơn Tuấn nhé" },
        }],
      }],
    });
    const followTasks = [];
    await worker.fetch(
      new Request("https://dmx-line-bot.example/fb/webhook", {
        method: "POST",
        headers: { "x-hub-signature-256": await signFacebookBody(followUpPayload, rawAppSecret) },
        body: followUpPayload,
      }),
      env,
      { waitUntil: p => followTasks.push(p) }
    );
    await Promise.all(followTasks);
    assert.equal(geminiCalls, 1); // Still 1: AI respected human takeover!

    // 9. Resume AI via thread-control API and test /api/dmx/fb-messenger/test endpoint
    const resumeRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/fb-messenger/thread-control", {
        method: "POST",
        headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
        body: JSON.stringify({ page_id: pageId, sender_psid: "PSID_KHACH_1", hanh_dong: "resume" }),
      }),
      env,
      {}
    );
    assert.equal(resumeRes.status, 200);

    const testRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/fb-messenger/test", {
        method: "POST",
        headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
        body: JSON.stringify({ page_id: pageId, cau_hoi: "Siêu thị mở cửa đến mấy giờ?" }),
      }),
      env,
      {}
    );
    assert.equal(testRes.status, 200);
    const testJson = await testRes.json();
    assert.equal(testJson.ok, true);
    assert.equal(geminiCalls, 2);
  } finally {
    globalThis.fetch = oldFetch;
  }
});

test("Facebook Ads auto-greeting echo does not pause AI + 3-step DMX web catalog funnel (Tivi -> price -> 5-card Carousel)", async () => {
  const DB = createTestD1();
  const env = { DB, JWT_SECRET, DMX_ADMIN_INIT_PASS: "Admin#2026" };
  const admin = (await loginAs(env, "duongnt", "Admin#2026")).data;

  const stores = await (await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/stores", {
      headers: { Authorization: `Bearer ${admin.access_token}` },
    }),
    env,
    {}
  )).json();
  await DB.prepare("UPDATE dmx_sieu_thi SET cai_dat = ? WHERE id = ?")
    .bind(JSON.stringify({ geminiApiKey: "AQ.TestKeyForCatalogFunnel1234567890" }), stores.sieuThi[0].id)
    .run();

  const pageId = "203948576123456";
  const rawAppSecret = "fb_ads_funnel_secret_998877";
  await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/fb-messenger/pages", {
      method: "POST",
      headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        page_id: pageId,
        ten_fanpage: "ĐMX Quảng Ngãi",
        page_access_token: "EAA_ADS_TEST_TOKEN_1234567890",
        app_secret: rawAppSecret,
        bat_ai: true,
        ten_sieu_thi: "Điện Máy Xanh 275 Quang Trung",
        phut_tam_dung_khi_nv_tra_loi: 60,
      }),
    }),
    env,
    {}
  );

  // Build realistic dienmayxanh.com SSR HTML with 7 TV cards (1 outside range + 6 inside 7-12M range)
  const makeCard = (slug, name, priceText, oldPrice, img) =>
    `<a class="-m-10px relative" href="/tivi/${slug}"><img aria-label="${name}" src="https://cdn.tgdd.vn/2026/11/${img}.jpg"/></a><div><div>Trả chậm 0%</div><div class="bg-gray-0 px-5px py-4px">55 inch</div><div class="bg-gray-0 px-5px py-4px">4K</div><a class="font-700 text-red-7 text-16" href="/tivi/${slug}"><span>${priceText}</span></a><del>${oldPrice}</del></div>`;
  const mockDmxHtml = [
    "<html><body>",
    makeCard("tv-expensive-1", "Samsung Neo QLED 65", "25.990.000đ", "29.990.000đ", "tv0"),
    makeCard("tv-toshiba-55", "Toshiba Smart TV 55C350RP", "10.990.000đ", "11.990.000đ", "tv1"),
    makeCard("tv-tcl-55", "TCL Google TV 55P635", "8.990.000đ", "12.990.000đ", "tv2"),
    makeCard("tv-sony-43", "Sony Google TV BRAVIA 2 K-43S25VM2", "11.990.000đ", "14.590.000đ", "tv3"),
    makeCard("tv-hisense-58", "Hisense Smart TV 58A6Q", "9.990.000đ", "10.490.000đ", "tv4"),
    makeCard("tv-samsung-43", "Samsung Smart TV UA43U8550F", "8.490.000đ", "9.600.000đ", "tv5"),
    makeCard("tv-lg-50", "LG Smart TV 50UT8050PSB", "10.490.000đ", "12.990.000đ", "tv6"),
    "</body></html>",
  ].join("");

  const sentPayloads = [];
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async (input, options = {}) => {
    const u = new URL(input);
    if (u.hostname === "www.dienmayxanh.com") {
      return new Response(mockDmxHtml, { status: 200, headers: { "Content-Type": "text/html" } });
    }
    if (u.hostname === "graph.facebook.com" && u.pathname.endsWith("/me/messages")) {
      const body = JSON.parse(options.body);
      if (body.message) {
        sentPayloads.push(body.message);
        return Response.json({ recipient_id: body.recipient.id, message_id: `mid_b_${sentPayloads.length}` });
      }
      return Response.json({ recipient_id: body.recipient.id });
    }
    if (u.hostname === "graph.facebook.com" && u.pathname.includes("PSID_ADS_1")) {
      return Response.json({ first_name: "Lan", last_name: "Trần" });
    }
    if (u.hostname === "generativelanguage.googleapis.com") {
      const reqBody = JSON.parse(options.body);
      const lastTxt = reqBody.contents[reqBody.contents.length - 1].parts[0].text;
      assert.match(lastTxt, /TCL Google TV 55P635/);
      return Response.json({
        candidates: [{ content: { parts: [{ text: "Dạ mẫu TCL Google TV 55P635 giá 8.990.000đ màn 55 inch 4K rất đáng mua ạ! Anh/chị để lại SĐT để nhân viên giữ giá tốt nhé." }] } }],
      });
    }
    throw new Error(`Unexpected fetch: ${u.toString()}`);
  };

  const sendWebhook = async messagingObj => {
    const body = JSON.stringify({ object: "page", entry: [{ id: pageId, messaging: [messagingObj] }] });
    const tasks = [];
    const res = await worker.fetch(
      new Request("https://dmx-line-bot.example/fb/webhook", {
        method: "POST",
        headers: { "x-hub-signature-256": await signFacebookBody(body, rawAppSecret) },
        body,
      }),
      env,
      { waitUntil: p => tasks.push(p) }
    );
    assert.equal(res.status, 200);
    await Promise.all(tasks);
  };

  try {
    // 1. Facebook Ads auto-greeting echo arrives BEFORE customer ever messages -> MUST NOT pause AI!
    await sendWebhook({
      sender: { id: pageId },
      recipient: { id: "PSID_ADS_1" },
      message: { is_echo: true, mid: "mid_ads_greet_1", text: "Chào bạn! ĐMX 275 Quang Trung có thể giúp gì cho bạn ạ?" },
    });
    const t0 = await DB.prepare("SELECT tam_dung_den FROM dmx_fb_messenger_threads WHERE page_id = ? AND sender_psid = ?").bind(pageId, "PSID_ADS_1").first();
    assert.equal(Number(t0.tam_dung_den), 0);

    // 2. Customer replies "tivi" -> Bot immediately asks for budget range + 4 Quick Reply tiers
    await sendWebhook({
      sender: { id: "PSID_ADS_1" },
      recipient: { id: pageId },
      message: { mid: "mid_c_1", text: "tivi" },
    });
    assert.equal(sentPayloads.length, 1);
    assert.match(sentPayloads[0].text, /tầm giá/);
    assert.equal(sentPayloads[0].quick_replies.some(q => q.title === "7 - 12 triệu"), true);

    // 3. Customer replies "tầm 7 đến 12 triệu" -> Bot sends intro + 5-card Carousel strictly filtered 7-12M (excluding 25.99M)
    await sendWebhook({
      sender: { id: "PSID_ADS_1" },
      recipient: { id: pageId },
      message: { mid: "mid_c_2", text: "tầm 7 đến 12 triệu" },
    });
    assert.equal(sentPayloads.length, 3); // intro text + carousel template
    const carouselMsg = sentPayloads[2];
    assert.equal(carouselMsg.attachment.payload.template_type, "generic");
    assert.equal(carouselMsg.attachment.payload.elements.length, 5);
    assert.equal(carouselMsg.attachment.payload.elements.some(e => e.title.includes("25.990")), false);
    assert.equal(carouselMsg.attachment.payload.elements[0].title, "Toshiba Smart TV 55C350RP");
    assert.equal(carouselMsg.attachment.payload.elements[1].title, "TCL Google TV 55P635");
    assert.equal(carouselMsg.quick_replies.some(q => q.title.includes("Xem 5 mẫu khác")), true);

    // 4. Customer taps "Tư vấn mẫu này" on Card #2 (DMX_ITEM:1) -> Gemini consults on exact TCL 55P635
    await sendWebhook({
      sender: { id: "PSID_ADS_1" },
      recipient: { id: pageId },
      timestamp: Date.now(),
      postback: { title: "Tư vấn mẫu này", payload: "DMX_ITEM:1" },
    });
    assert.equal(sentPayloads.length, 4);
    assert.match(sentPayloads[3].text, /TCL Google TV 55P635/);

    // 5. NOW a real human staff replies via Meta Business Suite AFTER customer chatted -> MUST pause AI!
    await sendWebhook({
      sender: { id: pageId },
      recipient: { id: "PSID_ADS_1" },
      message: { is_echo: true, mid: "mid_human_real_1", text: "Em là Dũng, để em chốt đơn mẫu TCL này cho chị nhé" },
    });
    const tAfterHuman = await DB.prepare("SELECT tam_dung_den FROM dmx_fb_messenger_threads WHERE page_id = ? AND sender_psid = ?").bind(pageId, "PSID_ADS_1").first();
    assert.equal(Number(tAfterHuman.tam_dung_den) > Date.now(), true);
  } finally {
    globalThis.fetch = oldFetch;
  }
});

test("POST /api/dmx/fb-messenger/test remembers multi-turn context (ti vi -> 5 tr đến 15 tr), blocks cross-category leaks, and handles price-first flow", async () => {
  const DB = createTestD1();
  const R2_IMAGES = createMemoryR2();
  const env = { DB, R2_IMAGES, JWT_SECRET, DMX_ADMIN_INIT_PASS: "Admin#2026" };
  const admin = (await loginAs(env, "duongnt", "Admin#2026")).data;
  const pageId = "99887766554433";

  // Save page
  const saveRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/fb-messenger/pages", {
      method: "POST",
      headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        page_id: pageId,
        ten_fanpage: "ĐMX Test Sim",
        page_access_token: "EAAG_SIM_TOKEN_1234",
        bat_ai: true,
        ten_sieu_thi: "ĐMX 275 Quang Trung",
      }),
    }),
    env,
    {}
  );
  assert.equal(saveRes.status, 200);

  const mkCard = (href, name, priceText) =>
    `<a class="-m-10px relative" href="${href}" aria-label="${name}"><div class="text-red-7"><span>${priceText}</span></div></a>`;
  const fakeTivi5to7 = [
    mkCard("/tivi/tcl-43p635", "TCL Google TV 43P635", "5.990.000đ"),
    mkCard("/tivi/casper-43fgk610", "Casper Android TV 43FGK610", "6.490.000đ"),
    // Cố tình chèn 1 card tủ lạnh & máy giặt để kiểm chứng bộ lọc cứng theo ngành hàng
    mkCard("/tu-lanh/samsung-rt22", "Tủ lạnh Samsung Inverter 236L", "6.290.000đ"),
    mkCard("/may-giat/aqua-9kg", "Máy giặt Aqua 9kg", "6.590.000đ"),
  ].join("\n");
  const fakeTivi7to10 = [
    mkCard("/tivi/samsung-50du7000", "Samsung Smart TV 4K 50DU7000", "8.990.000đ"),
    mkCard("/tivi/lg-50ut8050", "LG Smart TV 4K 50UT8050", "9.490.000đ"),
  ].join("\n");
  const fakeTivi10to15 = [
    mkCard("/tivi/sony-55x75k", "Sony Google TV 4K 55X75K", "12.990.000đ"),
    mkCard("/tivi/samsung-55q60d", "Samsung QLED 4K 55Q60D", "13.990.000đ"),
  ].join("\n");

  const fetchedPaths = [];
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async url => {
    const u = new URL(typeof url === "string" ? url : url.url);
    if (u.hostname === "www.dienmayxanh.com") {
      const fullPath = `${u.pathname}${u.search}`;
      fetchedPaths.push(fullPath);
      if (fullPath === "/tivi?p=tu-5tr-7tr") return new Response(fakeTivi5to7, { status: 200 });
      if (fullPath === "/tivi?p=tu-7tr-10tr") return new Response(fakeTivi7to10, { status: 200 });
      if (fullPath === "/tivi?p=tu-10tr-15tr") return new Response(fakeTivi10to15, { status: 200 });
      return new Response("", { status: 200 });
    }
    throw new Error(`Unexpected fetch (Gemini should NOT be called): ${u.toString()}`);
  };

  const callTestApi = async bodyObj => {
    const r = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/fb-messenger/test", {
        method: "POST",
        headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
        body: JSON.stringify({ page_id: pageId, ...bodyObj }),
      }),
      env,
      {}
    );
    assert.equal(r.status, 200);
    return r.json();
  };

  try {
    // Lượt 1: khách chọn "ti vi"
    const t1 = await callTestApi({ cau_hoi: "ti vi" });
    assert.equal(t1.model, "dmx-flow");
    assert.match(t1.tra_loi, /Tivi/);
    assert.match(t1.tra_loi, /tầm giá/);
    assert.equal(Array.isArray(t1.nut_nhanh_chi_tiet), true);
    assert.equal(t1.nut_nhanh_chi_tiet.length >= 4, true);

    // Lượt 2: khách nhắn "5 tr đến 15 tr" -> PHẢI nhớ Tivi, CHỈ trả về 5 Tivi (0 Tủ lạnh/Máy giặt), trải đều 5-15tr
    const t2 = await callTestApi({ cau_hoi: "5 tr đến 15 tr" });
    assert.equal(t2.model, "dmx-web-catalog");
    assert.equal(t2.san_pham.length, 5);
    assert.equal(fetchedPaths.includes("/tivi?p=duoi-5-trieu"), false);
    assert.equal(fetchedPaths.includes("/tivi?p=tu-5tr-7tr"), true);
    assert.equal(fetchedPaths.includes("/tivi?p=tu-7tr-10tr"), true);
    assert.equal(fetchedPaths.includes("/tivi?p=tu-10tr-15tr"), true);
    for (const p of t2.san_pham) {
      assert.equal(p.url.startsWith("https://www.dienmayxanh.com/tivi/"), true);
      assert.equal(p.price >= 5_000_000 && p.price <= 15_000_000, true);
    }
    assert.equal(t2.tra_loi.includes("Tủ lạnh"), false);
    assert.equal(t2.tra_loi.includes("Máy giặt"), false);

    // Kiểm tra phiên giả lập __test_sim__ KHÔNG lọt vào danh sách khách hàng thật
    const listRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/fb-messenger/pages", {
        headers: { Authorization: `Bearer ${admin.access_token}` },
      }),
      env,
      {}
    );
    const listData = await listRes.json();
    assert.equal(listData.pages[0].hoi_thoai_gan_day.length, 0);

    // Lượt 3: Reset và thử báo giá TRƯỚC ("5 tr đến 15 tr") -> hỏi ngành hàng, KHÔNG đoán bừa
    const t3 = await callTestApi({ reset: true, cau_hoi: "5 tr đến 15 tr" });
    assert.equal(t3.model, "dmx-flow");
    assert.match(t3.tra_loi, /5 triệu – 15 triệu/);
    assert.equal(t3.san_pham.length, 0);

    // Lượt 4: Khách chọn "tivi" sau khi đã báo giá 5-15tr -> trả ngay 5 Tivi 5-15tr!
    const t4 = await callTestApi({ cau_hoi: "tivi" });
    assert.equal(t4.model, "dmx-web-catalog");
    assert.equal(t4.san_pham.length, 5);
    for (const p of t4.san_pham) {
      assert.equal(p.url.startsWith("https://www.dienmayxanh.com/tivi/"), true);
    }
  } finally {
    globalThis.fetch = oldFetch;
  }
});

test("POST /api/dmx/fb-messenger/publish posts text/photo drafts & public posts using encrypted Messenger token and translates pages_manage_posts error", async () => {
  const DB = createTestD1();
  const R2_IMAGES = createMemoryR2();
  const env = { DB, R2_IMAGES, JWT_SECRET, DMX_ADMIN_INIT_PASS: "Admin#2026" };
  const admin = (await loginAs(env, "duongnt", "Admin#2026")).data;
  const pageId = "1449566091582159";
  const secretToken = "EAAG_MESSENGER_SHARED_TOKEN_ZDZD";

  // 1. Lưu cấu hình AI Messenger với Page Access Token
  const saveRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/fb-messenger/pages", {
      method: "POST",
      headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        page_id: pageId,
        ten_fanpage: "Anh Hai Coder",
        page_access_token: secretToken,
        bat_ai: true,
      }),
    }),
    env,
    {}
  );
  assert.equal(saveRes.status, 200);

  const calls = [];
  let forcePermError = false;
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async (url, init = {}) => {
    const u = new URL(typeof url === "string" ? url : url.url);
    assert.equal(u.hostname, "graph.facebook.com");
    if (forcePermError) {
      return Response.json(
        { error: { code: 200, message: "(#200) Requires pages_manage_posts permission to manage the object" } },
        { status: 403 }
      );
    }
    if (u.pathname.endsWith(`/${pageId}/photos`)) {
      assert.ok(init.body instanceof FormData);
      const tokenSent = init.body.get("access_token");
      assert.equal(tokenSent, secretToken);
      const published = init.body.get("published");
      const temporary = init.body.get("temporary");
      const caption = init.body.get("caption");
      const source = init.body.get("source");
      assert.ok(source && source.size > 0);
      calls.push({ endpoint: "photos", published, temporary, caption });
      return Response.json({ id: "MEDIA_FBID_999", post_id: `${pageId}_88888` });
    }
    if (u.pathname.endsWith(`/${pageId}/feed`)) {
      const params = new URLSearchParams(String(init.body || ""));
      assert.equal(params.get("access_token"), secretToken);
      calls.push({
        endpoint: "feed",
        message: params.get("message"),
        published: params.get("published"),
        unpublished_content_type: params.get("unpublished_content_type"),
        attached_media: params.get("attached_media[0]"),
      });
      return Response.json({ id: `${pageId}_77777` });
    }
    throw new Error(`Unexpected Graph call: ${u.toString()}`);
  };

  // Minimal valid JPEG header bytes -> base64
  const fakeJpegB64 = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10, 0x4a, 0x46, 0x49, 0x46]).toString("base64");

  const publish = async payload =>
    worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/fb-messenger/publish", {
        method: "POST",
        headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
        body: JSON.stringify({ page_id: pageId, ...payload }),
      }),
      env,
      {}
    );

  try {
    // 2. Đăng ảnh + caption chế độ Bản nháp (2 bước: /photos temporary -> /feed DRAFT)
    const rDraft = await publish({
      message: "Sale lớn Tivi 4K cuối tuần!",
      image_base64: fakeJpegB64,
      che_do: "draft",
    });
    assert.equal(rDraft.status, 200);
    const dDraft = await rDraft.json();
    assert.equal(dDraft.ok, true);
    assert.equal(dDraft.la_ban_nhap, true);
    assert.equal(dDraft.post_id, `${pageId}_77777`);
    assert.match(dDraft.post_url, /draft_posts/);
    assert.equal(calls.length, 2);
    assert.equal(calls[0].endpoint, "photos");
    assert.equal(calls[0].published, "false");
    assert.equal(calls[0].temporary, "true");
    assert.equal(calls[1].endpoint, "feed");
    assert.equal(calls[1].unpublished_content_type, "DRAFT");
    assert.equal(calls[1].attached_media, JSON.stringify({ media_fbid: "MEDIA_FBID_999" }));

    // 3. Đăng ảnh + caption Công khai (/photos trực tiếp)
    calls.length = 0;
    const rPub = await publish({
      message: "Bài công khai siêu hot",
      image_base64: `data:image/jpeg;base64,${fakeJpegB64}`,
      che_do: "public",
    });
    assert.equal(rPub.status, 200);
    const dPub = await rPub.json();
    assert.equal(dPub.ok, true);
    assert.equal(dPub.la_ban_nhap, false);
    assert.equal(dPub.post_id, `${pageId}_88888`);
    assert.equal(calls.length, 1);
    assert.equal(calls[0].endpoint, "photos");
    assert.equal(calls[0].caption, "Bài công khai siêu hot");

    // 4. Lỗi thiếu quyền pages_manage_posts -> dịch rõ tiếng Việt
    forcePermError = true;
    const rErr = await publish({ message: "Test quyền", che_do: "public" });
    assert.equal(rErr.status, 400);
    const dErr = await rErr.json();
    assert.match(dErr.loi, /pages_manage_posts/);
    assert.match(dErr.loi, /AI Mess/);
  } finally {
    globalThis.fetch = oldFetch;
  }
});

test("Per-account Web Satellite cho_dung_web permission & isolated tenant proxy (ops/sync, flyer-plan, pg-staff, web-users)", async () => {
  const DB = createTestD1();
  const env = { DB, JWT_SECRET, DMX_ADMIN_INIT_PASS: "Admin#2026", DMX_SYNC_SECRET: "sync-secret-test-32-chars-minimum!!" };
  const admin1 = (await loginAs(env, "duongnt", "Admin#2026")).data;
  assert.equal(admin1.cho_dung_web, true);

  // Create regular store user -> defaults to cho_dung_web = false
  const createRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/admin/users", {
      method: "POST",
      headers: { Authorization: `Bearer ${admin1.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ ten_dang_nhap: "sieuthi222", mat_khau: "Store#2026", la_admin: false }),
    }),
    env,
    {}
  );
  assert.equal(createRes.status, 201);
  const created = await createRes.json();
  assert.equal(created.user.choDungWeb, false);

  const st222 = (await loginAs(env, "sieuthi222", "Store#2026")).data;
  assert.equal(st222.cho_dung_web, false);

  const samplePlan = {
    tuan: "Tuần 12/2026",
    cacTuyen: [
      { id: "t1", soThuTu: 1, ten: "Tuyến 1", cacDiemMucTieu: [] },
      { id: "t2", soThuTu: 2, ten: "Tuyến 2", cacDiemMucTieu: [] },
    ],
    cacPhanCong: [{ id: "o1", thuIndex: 0, buoi: "Sáng", tuyenId: "t1", tenTuyen: "Tuyến 1", danhSachPG: ["Lan"], danhSachNV: [], daPhat: false }],
  };

  // Before permission granted -> ALL Web satellite endpoints return 403 WEB_ACCESS_DISABLED
  for (const [m, p, b] of [
    ["GET", "/api/dmx/ops/sync", null],
    ["POST", "/api/dmx/ops/flyer-plan", samplePlan],
    ["GET", "/api/dmx/ops/pg-staff", null],
    ["GET", "/api/dmx/ops/web-users", null],
  ]) {
    const deny = await worker.fetch(
      new Request(`https://dmx-line-bot.example${p}`, {
        method: m,
        headers: { Authorization: `Bearer ${st222.access_token}`, ...(b ? { "Content-Type": "application/json" } : {}) },
        ...(b ? { body: JSON.stringify(b) } : {}),
      }),
      env,
      {}
    );
    assert.equal(deny.status, 403);
    assert.equal((await deny.json()).code, "WEB_ACCESS_DISABLED");
  }

  // Admin enables cho_dung_web = true for sieuthi222 -> auto-provisions owner account on Web!
  const provCalls = [];
  const oldFetchProv = globalThis.fetch;
  globalThis.fetch = async (input, options = {}) => {
    const u = new URL(input);
    if (u.pathname === "/api/sync/provision-owner") {
      provCalls.push({ tenant: u.searchParams.get("tenant"), body: JSON.parse(options.body) });
      return Response.json({ ok: true, action: "created" }, { status: 201 });
    }
    throw new Error(`Unexpected fetch during enable: ${u.toString()}`);
  };
  let enableRes;
  try {
    enableRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/admin/users", {
        method: "PATCH",
        headers: { Authorization: `Bearer ${admin1.access_token}`, "Content-Type": "application/json" },
        body: JSON.stringify({ user_id: st222.user_id, cho_dung_web: true }),
      }),
      env,
      {}
    );
  } finally {
    globalThis.fetch = oldFetchProv;
  }
  assert.equal(enableRes.status, 200);
  assert.equal(provCalls.length, 1);
  assert.equal(provCalls[0].tenant, "sieuthi222");
  assert.equal(provCalls[0].body.username, "sieuthi222");
  assert.equal(provCalls[0].body.is_active, true);
  assert.match(provCalls[0].body.password_hash, /^[0-9a-f]{64}$/);
  assert.match(provCalls[0].body.salt, /^[0-9a-f]{32}$/);

  // Verify /api/dmx/auth/me reflects cho_dung_web = true immediately
  const meSt = await (await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/auth/me", { headers: { Authorization: `Bearer ${st222.access_token}` } }),
    env,
    {}
  )).json();
  assert.equal(meSt.cho_dung_web, true);

  // Verify upstream calls carry strictly tenant=sieuthi222 for st222 and tenant=duongnt for admin1
  const upstreamCalls = [];
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async (input, options = {}) => {
    const u = new URL(input);
    upstreamCalls.push({ method: options.method || "GET", pathname: u.pathname, tenant: u.searchParams.get("tenant"), body: options.body || null });
    if (u.pathname === "/api/sync/ops") {
      return Response.json({ ok: true, tenantId: u.searchParams.get("tenant"), webUserCount: 1, pg: { staff: [], weeks: [] }, staff: { weeks: [] }, checkins: [] });
    }
    if (u.pathname === "/api/sync/provision-owner") {
      return Response.json({ ok: true, tenantId: u.searchParams.get("tenant"), action: "created" }, { status: 201 });
    }
    if (u.pathname === "/api/sync/flyer-plan") {
      return Response.json({ ok: true, tenantId: u.searchParams.get("tenant"), capNhatLuc: "2026-12-10T01:00:00Z" });
    }
    if (u.pathname === "/api/sync/pg-staff") {
      return Response.json({ ok: true, tenantId: u.searchParams.get("tenant"), staff: [{ id: 1, ten: "PG 222", boPhan: "ICT" }] }, { status: options.method === "POST" ? 201 : 200 });
    }
    if (u.pathname === "/api/sync/staff-schedule") {
      return Response.json({ ok: true, tenantId: u.searchParams.get("tenant"), week_key: "2026-12-07", week_label: "Tuần 07/12 – 13/12/2026", staff: [{ ho_ten: "NV 222", bo_phan: "Tư vấn" }] }, { status: options.method === "POST" ? 201 : 200 });
    }
    if (u.pathname === "/api/sync/web-users") {
      return Response.json({ ok: true, tenantId: u.searchParams.get("tenant"), users: [{ id: 9, username: "pg222", role: "guest" }] }, { status: options.method === "POST" ? 201 : 200 });
    }
    throw new Error(`Unexpected fetch: ${u.toString()}`);
  };
  try {
    const syncSt = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/ops/sync", { headers: { Authorization: `Bearer ${st222.access_token}` } }),
      env,
      {}
    );
    assert.equal(syncSt.status, 200);
    const syncStJson = await syncSt.json();
    assert.equal(syncStJson.webTenant, "sieuthi222");
    assert.match(syncStJson.webUrl, /\?w=sieuthi222$/);

    const addPgSt = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/ops/pg-staff", {
        method: "POST",
        headers: { Authorization: `Bearer ${st222.access_token}`, "Content-Type": "application/json" },
        body: JSON.stringify({ name: "PG 222", department: "ICT" }),
      }),
      env,
      {}
    );
    assert.equal(addPgSt.status, 201);

    const addNvSt = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/ops/staff-schedule", {
        method: "POST",
        headers: { Authorization: `Bearer ${st222.access_token}`, "Content-Type": "application/json" },
        body: JSON.stringify({ ho_ten: "NV 222", bo_phan: "Tư vấn" }),
      }),
      env,
      {}
    );
    assert.equal(addNvSt.status, 201);

    const addWebUserSt = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/ops/web-users", {
        method: "POST",
        headers: { Authorization: `Bearer ${st222.access_token}`, "Content-Type": "application/json" },
        body: JSON.stringify({ username: "pg222", password: "Password123", role: "guest" }),
      }),
      env,
      {}
    );
    assert.equal(addWebUserSt.status, 201);

    const pubSt = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/ops/flyer-plan", {
        method: "POST",
        headers: { Authorization: `Bearer ${st222.access_token}`, "Content-Type": "application/json" },
        body: JSON.stringify(samplePlan),
      }),
      env,
      {}
    );
    assert.equal(pubSt.status, 200);

    const syncAdmin = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/ops/sync", { headers: { Authorization: `Bearer ${admin1.access_token}` } }),
      env,
      {}
    );
    assert.equal(syncAdmin.status, 200);
    assert.equal((await syncAdmin.json()).webTenant, "duongnt");

    assert.deepEqual(
      upstreamCalls.map((c) => `${c.method} ${c.pathname}?tenant=${c.tenant}`),
      [
        "GET /api/sync/ops?tenant=sieuthi222",
        "POST /api/sync/pg-staff?tenant=sieuthi222",
        "POST /api/sync/staff-schedule?tenant=sieuthi222",
        "POST /api/sync/web-users?tenant=sieuthi222",
        "POST /api/sync/flyer-plan?tenant=sieuthi222",
        "GET /api/sync/ops?tenant=duongnt",
      ]
    );
  } finally {
    globalThis.fetch = oldFetch;
  }

  // Root admin duongnt cannot disable their own cho_dung_web
  const badRootOff = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/admin/users", {
      method: "PATCH",
      headers: { Authorization: `Bearer ${admin1.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ user_id: admin1.user_id, cho_dung_web: false }),
    }),
    env,
    {}
  );
  assert.equal(badRootOff.status, 400);
});

test("Admin /api/dmx/admin/users reports latest user data-activity date accurately in VN timezone", async () => {
  const DB = createTestD1();
  const env = { DB, JWT_SECRET, DMX_ADMIN_INIT_PASS: "Admin#2026" };
  const admin = (await loginAs(env, "duongnt", "Admin#2026")).data;

  // Create fresh user with no data yet
  const createRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/admin/users", {
      method: "POST",
      headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ ten_dang_nhap: "nvmoi", mat_khau: "Staff#123", la_admin: false }),
    }),
    env,
    {}
  );
  assert.equal(createRes.status, 201);
  const created = await createRes.json();
  assert.equal(created.user.duLieuGanNhat, "--");
  assert.equal(created.user.soNgayDuLieu, 0);

  // Even if background image row exists in dmx_line_anh_bao_cao, duLieuGanNhat must remain "--"
  const staff = (await loginAs(env, "nvmoi", "Staff#123")).data;
  const stores = await (await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/stores", { headers: { Authorization: `Bearer ${staff.access_token}` } }),
    env,
    {}
  )).json();
  const sid = stores.sieuThiDangChon;
  await DB.prepare(
    "INSERT INTO dmx_line_anh_bao_cao (nguoi_dung_id, sieu_thi_id, loai, ngay, nha_cung_cap, ngay_cap_nhat) VALUES (?, ?, 'luyke', '2026-12-04', 'r2', '2026-12-04T10:15:00.000Z')"
  ).bind(staff.user_id, sid).run();

  let listData = await (await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/admin/users", { headers: { Authorization: `Bearer ${admin.access_token}` } }),
    env,
    {}
  )).json();
  let nv = listData.users.find(u => u.tenDangNhap === "nvmoi");
  assert.equal(nv.duLieuGanNhat, "--");
  assert.equal(nv.soNgayDuLieu, 0);

  // Push real daily data from app via POST /api/dmx/data -> duLieuGanNhat updates immediately
  const pushRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/data", {
      method: "POST",
      headers: { Authorization: `Bearer ${staff.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        sieu_thi_id: sid,
        cac_ngay: {
          "2026-12-09": { khoaNgay: "2026-12-09", doanhThu: { doanhThuQuyDoi: 320 } },
        },
      }),
    }),
    env,
    {}
  );
  assert.equal(pushRes.status, 200);

  // Override timestamp to UTC 18:30 on Dec 9 (= 01:30 Dec 10 VN time) to verify Asia/Ho_Chi_Minh conversion
  await DB.prepare("UPDATE dmx_du_lieu_ngay SET ngay_cap_nhat = ? WHERE nguoi_dung_id = ?")
    .bind("2026-12-09T18:30:00.000Z", staff.user_id)
    .run();

  listData = await (await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/admin/users", { headers: { Authorization: `Bearer ${admin.access_token}` } }),
    env,
    {}
  )).json();
  nv = listData.users.find(u => u.tenDangNhap === "nvmoi");
  assert.equal(nv.duLieuGanNhat, "10/12/2026");
  assert.equal(nv.duLieuGanNhatIso, "2026-12-09T18:30:00.000Z");
  assert.equal(nv.soNgayDuLieu, 1);
});

test("Super Account duongnt: invisible in all user lists, protected from other admins, and reads/switches all other accounts data", async () => {
  const DB = createTestD1();
  const R2_IMAGES = createMemoryR2();
  const env = {
    DB,
    R2_IMAGES,
    JWT_SECRET,
    DMX_SYNC_SECRET: "super-sync-secret-2026",
    DMX_ADMIN_INIT_PASS: "Admin#2026",
  };
  const superSession = (await loginAs(env, "duongnt", "Admin#2026")).data;

  // Create another admin account 'quanly_a' and a regular account 'sieuthi_b'
  const createA = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/admin/users", {
      method: "POST",
      headers: { Authorization: `Bearer ${superSession.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ ten_dang_nhap: "quanly_a", mat_khau: "PassA#123", la_admin: true, cho_dung_web: true }),
    }),
    env,
    {}
  );
  assert.equal(createA.status, 201);

  const createB = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/admin/users", {
      method: "POST",
      headers: { Authorization: `Bearer ${superSession.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ ten_dang_nhap: "sieuthi_b", mat_khau: "PassB#123", la_admin: false, cho_dung_web: true }),
    }),
    env,
    {}
  );
  assert.equal(createB.status, 201);

  const adminA = (await loginAs(env, "quanly_a", "PassA#123")).data;
  const userB = (await loginAs(env, "sieuthi_b", "PassB#123")).data;

  // 1. Stealth: Neither adminA nor superSession sees 'duongnt' in GET /api/dmx/admin/users
  for (const tok of [adminA.access_token, superSession.access_token]) {
    const r = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/admin/users", {
        headers: { Authorization: `Bearer ${tok}` },
      }),
      env,
      {}
    );
    assert.equal(r.status, 200);
    const d = await r.json();
    assert.equal(d.users.some(u => u.tenDangNhap === "duongnt"), false);
    assert.deepEqual(d.users.map(u => u.tenDangNhap).sort(), ["quanly_a", "sieuthi_b"]);
  }

  // Other admin cannot PATCH or DELETE duongnt even if guessing UUID (returns stealth 404)
  const patchAttempt = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/admin/users", {
      method: "PATCH",
      headers: { Authorization: `Bearer ${adminA.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ user_id: superSession.user_id, mat_khau_moi: "Hack#123" }),
    }),
    env,
    {}
  );
  assert.equal(patchAttempt.status, 404);

  const delAttempt = await worker.fetch(
    new Request(`https://dmx-line-bot.example/api/dmx/admin/users?user_id=${superSession.user_id}`, {
      method: "DELETE",
      headers: { Authorization: `Bearer ${adminA.access_token}` },
    }),
    env,
    {}
  );
  assert.equal(delAttempt.status, 404);

  // 2. User B adds real revenue data into User B's store
  const bStores = await (await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/stores", { headers: { Authorization: `Bearer ${userB.access_token}` } }),
    env,
    {}
  )).json();
  const bStoreId = bStores.sieuThiDangChon;
  await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/data", {
      method: "POST",
      headers: { Authorization: `Bearer ${userB.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        sieu_thi_id: bStoreId,
        cai_dat: { tenDonVi: "ĐMX BÌNH SƠN" },
        cac_ngay: { "2026-12-17": { doanhThu: { doanhThuQuyDoi: 888 } } },
      }),
    }),
    env,
    {}
  );

  // Admin A CANNOT access User B's store (403)
  const adminABlocked = await worker.fetch(
    new Request(`https://dmx-line-bot.example/api/dmx/data?sid=${bStoreId}`, {
      headers: { Authorization: `Bearer ${adminA.access_token}` },
    }),
    env,
    {}
  );
  assert.equal(adminABlocked.status, 403);

  // 3. Super account 'duongnt' sees ALL accounts' stores in /api/dmx/stores, switches to User B's store, and reads User B's data + Web 275 ops!
  const superStores = await (await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/stores", { headers: { Authorization: `Bearer ${superSession.access_token}` } }),
    env,
    {}
  )).json();
  assert.equal(superStores.sieuThi.length, 3);
  const bEntry = superStores.sieuThi.find(s => s.id === bStoreId);
  assert.ok(bEntry);
  assert.equal(bEntry.chu_tai_khoan, "sieuthi_b");
  assert.equal(bEntry.la_cua_minh, false);

  const chonRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/stores", {
      method: "POST",
      headers: { Authorization: `Bearer ${superSession.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ hanhDong: "chon", sieuThiId: bStoreId }),
    }),
    env,
    {}
  );
  assert.equal(chonRes.status, 200);

  const superReadB = await (await worker.fetch(
    new Request(`https://dmx-line-bot.example/api/dmx/data?sid=${bStoreId}`, {
      headers: { Authorization: `Bearer ${superSession.access_token}` },
    }),
    env,
    {}
  )).json();
  assert.equal(superReadB.caiDat.tenDonVi, "ĐMX BÌNH SƠN");
  assert.equal(superReadB.cacNgay["2026-12-17"].doanhThu.doanhThuQuyDoi, 888);

  // /api/dmx/ops/sync automatically targets 'sieuthi_b' tenant and provides signed #sso= URL for duongnt
  const oldFetch = globalThis.fetch;
  let capturedOpsUrl = "";
  globalThis.fetch = async (input) => {
    capturedOpsUrl = String(input);
    return Response.json({ ok: true, webUserCount: 2, pg: { staff: [], weeks: [] }, staff: { weeks: [] }, checkins: [] });
  };
  try {
    const opsRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/ops/sync", {
        headers: { Authorization: `Bearer ${superSession.access_token}` },
      }),
      env,
      {}
    );
    assert.equal(opsRes.status, 200);
    const opsData = await opsRes.json();
    assert.match(capturedOpsUrl, /tenant=sieuthi_b/);
    assert.equal(opsData.webTenant, "sieuthi_b");
    assert.equal(opsData.webUrl, "https://dmx275.pages.dev/?w=sieuthi_b");
    assert.match(opsData.webSsoUrl, /^https:\/\/dmx275\.pages\.dev\/\?w=sieuthi_b#sso=/);
  } finally {
    globalThis.fetch = oldFetch;
  }
});

test("Unified Web Hub Bridge on Worker: dmx_du_lieu_ngay_ver tracking, regular owner webSsoUrl, verify-owner & import-portal-db", async () => {
  const DB = createTestD1();
  const R2_IMAGES = createMemoryR2();
  const SYNC_SECRET = "worker-web275-unified-sync-secret-2026";
  const env = {
    DB,
    R2_IMAGES,
    JWT_SECRET,
    DMX_SYNC_SECRET: SYNC_SECRET,
    DMX_ADMIN_INIT_PASS: "Admin#2026",
    DMX275_URL: "https://dmx275.pages.dev",
  };

  const admin = (await loginAs(env, "duongnt", "Admin#2026")).data;
  const createOwner = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/admin/users", {
      method: "POST",
      headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ ten_dang_nhap: "chu_st_275", mat_khau: "Owner275#123", la_admin: false, cho_dung_web: true }),
    }),
    env,
    {}
  );
  assert.equal(createOwner.status, 201);
  const owner = (await loginAs(env, "chu_st_275", "Owner275#123")).data;

  // 1. POST /api/dmx/data tăng phienBanNgay (dmx_du_lieu_ngay_ver) qua mỗi lần lưu
  const storesRes = await (await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/stores", {
      headers: { Authorization: `Bearer ${owner.access_token}` },
    }),
    env,
    {}
  )).json();
  const sid = storesRes.sieuThiDangChon;

  for (const [idx, dtVal] of [[1, 520], [2, 680]]) {
    const saveRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/data", {
        method: "POST",
        headers: { Authorization: `Bearer ${owner.access_token}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          sieu_thi_id: sid,
          cai_dat: { tenDonVi: "ĐMX 275" },
          cac_ngay: { "2026-12-17": { doanhThu: { doanhThuQuyDoi: dtVal } } },
        }),
      }),
      env,
      {}
    );
    assert.equal(saveRes.status, 200);

    const readJson = await (await worker.fetch(
      new Request(`https://dmx-line-bot.example/api/dmx/data?sid=${sid}`, {
        headers: { Authorization: `Bearer ${owner.access_token}` },
      }),
      env,
      {}
    )).json();
    assert.equal(readJson.phienBanNgay["2026-12-17"].version, idx);
  }

  // 2. Chủ siêu thị thường (chu_st_275) cũng nhận được webSsoUrl 1 chạm trong /api/dmx/ops/sync
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async () => Response.json({ ok: true, webUserCount: 1, pg: { staff: [], weeks: [] }, staff: { weeks: [] }, checkins: [] });
  try {
    const opsJson = await (await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/ops/sync", {
        headers: { Authorization: `Bearer ${owner.access_token}` },
      }),
      env,
      {}
    )).json();
    assert.equal(opsJson.webTenant, "chu_st_275");
    assert.match(opsJson.webSsoUrl, /^https:\/\/dmx275\.pages\.dev\/\?w=chu_st_275#sso=/);
  } finally {
    globalThis.fetch = oldFetch;
  }

  // 3. /api/dmx/web-hub/* bắt buộc Bearer DMX_SYNC_SECRET, xác thực đúng chủ siêu thị và nhập bảng portal-db sang dmx-v2-db
  const unauthRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/web-hub/status"),
    env,
    {}
  );
  assert.equal(unauthRes.status, 401);

  const verifyOk = await (await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/web-hub/verify-owner", {
      method: "POST",
      headers: { Authorization: `Bearer ${SYNC_SECRET}`, "Content-Type": "application/json" },
      body: JSON.stringify({ username: "chu_st_275", password: "Owner275#123", tenant_id: "chu_st_275" }),
    }),
    env,
    {}
  )).json();
  assert.equal(verifyOk.ok, true);
  assert.equal(verifyOk.owner.username, "chu_st_275");

  const importRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/web-hub/import-portal-db", {
      method: "POST",
      headers: { Authorization: `Bearer ${SYNC_SECRET}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        tables: {
          users: [
            {
              id: 101,
              tenant_id: "chu_st_275",
              username: "nv_24939",
              display_name: "Nguyễn Văn Hùng",
              password_hash: "deadbeef",
              salt: "cafebabe",
              role: "user",
              account_type: "user",
              ma_nv: "24939",
              can_post: 1,
              is_active: 1,
              token_version: 1,
              created_at: 1734400000,
            },
          ],
          posts: [
            {
              id: 501,
              tenant_id: "chu_st_275",
              title: "Thông báo ca sáng",
              category: "Thông báo",
              content: "Họp đầu ca 7h30",
              author_id: 101,
              created_at: 1734400100,
              updated_at: 1734400100,
            },
          ],
        },
      }),
    }),
    env,
    {}
  );
  assert.equal(importRes.status, 200);
  const importJson = await importRes.json();
  assert.equal(importJson.ok, true);
  assert.equal(importJson.r2_merged, false);
  assert.equal(importJson.imported.users, 1);
  assert.equal(importJson.imported.posts, 1);

  const importedUser = await env.DB.prepare("SELECT username, ma_nv FROM users WHERE id = 101").first();
  assert.equal(importedUser.username, "nv_24939");
  assert.equal(importedUser.ma_nv, "24939");
});

test("VPS AI Reports Queue: 07:30 Morning Briefing + Executive Secretary enqueue, VPS claim/complete, Web Push, App iOS latest-unread & ack", async () => {
  const DB = createTestD1();
  const SYNC_SECRET = "test-sync-secret-morning-briefing-2026";
  const VPS_SECRET = "test-vps-secret-ai-reports-2026";
  const env = {
    DB,
    JWT_SECRET,
    DMX_ADMIN_INIT_PASS: "Admin#2026",
    DMX_SYNC_SECRET: SYNC_SECRET,
    VPS_R2_UPLOAD_SECRET: VPS_SECRET,
    DMX275_URL: "https://dmx275.example",
    GEMINI_API_KEY: "AIzaSyTestMorningBriefingKey1234567890",
  };
  const admin = (await loginAs(env, "duongnt", "Admin#2026")).data;

  // Tạo sẵn 1 siêu thị cho admin
  const storesRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/stores", {
      method: "GET",
      headers: { Authorization: `Bearer ${admin.access_token}` },
    }),
    env,
    {}
  );
  const storeId = (await storesRes.json()).sieuThi[0].id;

  const pushCalls = [];
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async (url, init = {}) => {
    const u = String(typeof url === "string" ? url : url.url);
    if (u === "https://dmx275.example/api/sync/morning-briefing-notify") {
      pushCalls.push({
        auth: init.headers?.Authorization || init.headers?.authorization || "",
        body: JSON.parse(String(init.body || "{}")),
      });
      return new Response(JSON.stringify({ ok: true, sent: 5 }), { status: 200 });
    }
    throw new Error(`Unexpected external fetch: ${u}`);
  };

  try {
    // 1. 07:30 VN cron enqueues morning_briefing onto VPS queue (ZERO external fetch inside Worker!)
    const waitTasks = [];
    await worker.scheduled({ cron: "30 0 * * *" }, env, { waitUntil: (p) => waitTasks.push(p) });
    await Promise.all(waitTasks);

    // 2. VPS claims morning_briefing job
    const claimMorningRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/vps/ai-jobs/claim", {
        method: "POST",
        headers: { Authorization: `Bearer ${VPS_SECRET}`, "Content-Type": "application/json" },
        body: "{}",
      }),
      env,
      {}
    );
    assert.equal(claimMorningRes.status, 200);
    const morningJob = (await claimMorningRes.json()).job;
    assert.ok(morningJob?.id);
    assert.equal(morningJob.loai, "morning_briefing");
    assert.equal(morningJob.api_keys.includes("AIzaSyTestMorningBriefingKey1234567890"), true);

    // 3. VPS completes morning_briefing -> saves to dmx_ban_tin_sang + fires global Web Push
    const completeMorningRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/vps/ai-jobs/complete", {
        method: "POST",
        headers: { Authorization: `Bearer ${VPS_SECRET}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          id: morningJob.id,
          status: "done",
          tieu_de: "☀️ Bản tin Sáng 07:30 — 19/12/2026",
          noi_dung: "📱 1. CÔNG NGHỆ, GIA DỤNG & ĐIỆN MÁY\n• TV AI mới ra mắt\n🔥 3. TOP TRENDING\n• Hot Search VN",
          tom_tat: "TV AI mới ra mắt • Hot Search VN",
          nguon: "VPS Gemini (gemini-3.6-flash)",
          so_tin: 42,
        }),
      }),
      env,
      {}
    );
    assert.equal(completeMorningRes.status, 200);
    assert.equal(pushCalls.length, 1);
    assert.equal(pushCalls[0].auth, `Bearer ${SYNC_SECRET}`);
    assert.equal(pushCalls[0].body.scope, "all");
    assert.equal(pushCalls[0].body.url, "/#hub-morning");
    assert.equal(Array.isArray(pushCalls[0].body.exclude_usernames), true);
    assert.equal(pushCalls[0].body.exclude_usernames.includes("duongnt"), true);

    // 4. App iOS GET /api/dmx/morning-briefing & Web Hub bridge morning_briefing_get return saved briefing
    const appRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/morning-briefing", {
        method: "GET",
        headers: { Authorization: `Bearer ${admin.access_token}` },
      }),
      env,
      {}
    );
    const appData = await appRes.json();
    assert.equal(appData.ok, true);
    assert.equal(appData.la_hom_nay, true);
    assert.match(appData.briefing.noi_dung, /CÔNG NGHỆ, GIA DỤNG/);

    const bridgeRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/web-hub/bridge", {
        method: "POST",
        headers: { Authorization: `Bearer ${SYNC_SECRET}`, "Content-Type": "application/json" },
        body: JSON.stringify({ action: "morning_briefing_get" }),
      }),
      env,
      {}
    );
    const bridgeData = await bridgeRes.json();
    assert.equal(bridgeData.ok, true);
    assert.equal(bridgeData.briefing.ngay, appData.briefing.ngay);

    // 5. App iOS enqueues Executive Secretary AI report onto VPS (<100ms, non-blocking, NO Web Push spam!)
    const enqSecRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/ai-reports/enqueue", {
        method: "POST",
        headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          loai: "secretary",
          sieu_thi_id: storeId,
          ten_sieu_thi: "ĐMX 275 Quang Trung",
          ngay: "2026-12-19",
          fingerprint: "fp-test-1",
          summary: { dtQD: 8163, targetQD: 11481, soMonDat: 9, tongMon: 21 },
          force: true,
        }),
      }),
      env,
      {}
    );
    assert.equal(enqSecRes.status, 200);
    const enqSecData = await enqSecRes.json();
    assert.equal(enqSecData.queued, true);
    assert.ok(enqSecData.job?.id);

    // 6. VPS claims & completes Executive Secretary job from iOS App -> does NOT spam Web Push (pushCalls stays 1!)
    const claimSecRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/vps/ai-jobs/claim", {
        method: "POST",
        headers: { Authorization: `Bearer ${VPS_SECRET}`, "Content-Type": "application/json" },
        body: "{}",
      }),
      env,
      {}
    );
    const secJob = (await claimSecRes.json()).job;
    assert.equal(secJob.id, enqSecData.job.id);
    assert.equal(secJob.loai, "secretary");

    const compSecRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/vps/ai-jobs/complete", {
        method: "POST",
        headers: { Authorization: `Bearer ${VPS_SECRET}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          id: secJob.id,
          status: "done",
          tieu_de: "🤖 Trợ lý AI đã phân tích xong — ĐMX 275 Quang Trung",
          noi_dung: "📊 1. ĐÁNH GIÁ DOANH THU\n• Lũy kế đạt 8.163/11.481 tr\n🎯 4. VIỆC CẦN LÀM NGAY\n• Chốt các ngành sát đích.",
          tom_tat: "Lũy kế đạt 8.163/11.481 tr • Chốt các ngành sát đích.",
          nguon: "VPS Gemini (gemini-3.6-flash)",
        }),
      }),
      env,
      {}
    );
    assert.equal(compSecRes.status, 200);
    // Job gửi từ App iOS tuyệt đối KHÔNG bắn Web Push trùng sang Web 275!
    assert.equal(pushCalls.length, 1);

    // 7. App iOS GET /api/dmx/ai-reports/status?job_id=... returns completed report immediately
    const stRes = await worker.fetch(
      new Request(`https://dmx-line-bot.example/api/dmx/ai-reports/status?job_id=${encodeURIComponent(secJob.id)}`, {
        method: "GET",
        headers: { Authorization: `Bearer ${admin.access_token}` },
      }),
      env,
      {}
    );
    assert.equal(stRes.status, 200);
    const stData = await stRes.json();
    assert.equal(stData.job?.status, "done");
    assert.match(stData.job?.noi_dung, /ĐÁNH GIÁ DOANH THU/);

    // 8. Auto-enqueue (!force) with a different fingerprint format does NOT re-create spam job (returns cached: true)
    const dupEnqRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/ai-reports/enqueue", {
        method: "POST",
        headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          loai: "secretary",
          sieu_thi_id: storeId,
          ngay: "2026-12-19",
          fingerprint: "different-format-fp",
          force: false,
        }),
      }),
      env,
      {}
    );
    const dupEnqData = await dupEnqRes.json();
    assert.equal(dupEnqData.cached, true);
    assert.equal(dupEnqData.queued, false);

    // 9. App iOS latest-unread returns the finished report & ack clears it
    const unreadRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/ai-reports/latest-unread", {
        method: "GET",
        headers: { Authorization: `Bearer ${admin.access_token}` },
      }),
      env,
      {}
    );
    const unreadData = await unreadRes.json();
    assert.equal(unreadData.job?.id, secJob.id);
    assert.match(unreadData.job?.noi_dung, /ĐÁNH GIÁ DOANH THU/);

    const ackRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/ai-reports/ack", {
        method: "POST",
        headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
        body: JSON.stringify({ job_id: secJob.id }),
      }),
      env,
      {}
    );
    assert.equal(ackRes.status, 200);
    const unreadAfter = await (
      await worker.fetch(
        new Request("https://dmx-line-bot.example/api/dmx/ai-reports/latest-unread", {
          method: "GET",
          headers: { Authorization: `Bearer ${admin.access_token}` },
        }),
        env,
        {}
      )
    ).json();
    assert.equal(unreadAfter.job, null);
  } finally {
    globalThis.fetch = oldFetch;
  }
});

test("Unified 1-command /gannhom binds both Bot OA & Bot VPS, auto-pairs existing groups without disruption, and enforces group sk DM vs Admin reply-in-group", async () => {
  const DB = createTestD1();
  const LINE_SECRET = "line-secret-unified-pair-2026";
  const VPS_SECRET = "vps-secret-unified-pair-2026";
  const env = {
    DB,
    JWT_SECRET,
    DMX_ADMIN_INIT_PASS: "Admin#2026",
    LINE_CHANNEL_SECRET: LINE_SECRET,
    LINE_CHANNEL_ACCESS_TOKEN: "line-token-unified-pair",
    VPS_R2_UPLOAD_SECRET: VPS_SECRET,
  };
  const admin = (await loginAs(env, "duongnt", "Admin#2026")).data;
  const storesRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/stores", {
      method: "GET",
      headers: { Authorization: `Bearer ${admin.access_token}` },
    }),
    env,
    {}
  );
  const storeId = (await storesRes.json()).sieuThi[0].id;
  const todayVN = new Date(Date.now() + 7 * 3600_000).toISOString().slice(0, 10);
  const nowIso = new Date().toISOString();

  await DB.batch([
    DB.prepare("UPDATE dmx_sieu_thi SET cai_dat = ?, ngay_cap_nhat = ? WHERE id = ?").bind(
      JSON.stringify({
        danhSachNhanVien: [
          { maNV: "285688", hoTen: "Lê Tuấn", lineUserId: "U_EMP_TUAN" },
          { maNV: "54453", hoTen: "Nguyễn An", lineUserId: "U_EMP_AN" },
        ],
      }),
      nowIso,
      storeId
    ),
    DB.prepare("INSERT INTO dmx_line_lien_ket VALUES ('U_ADMIN_LINE', ?, ?, ?)").bind(admin.user_id, nowIso, nowIso),
    DB.prepare("INSERT INTO dmx_du_lieu_ngay (nguoi_dung_id, sieu_thi_id, ngay, du_lieu, ngay_tao, ngay_cap_nhat) VALUES (?, ?, ?, ?, ?, ?)").bind(
      admin.user_id,
      storeId,
      todayVN,
      JSON.stringify({
        capNhatLuc: "14:00 20/12",
        doanhThu: { doanhThuQuyDoi: 500, targetQuyDoi: 1000 },
        danhSachThiDua: [{ tenNganhHang: "Tivi", thucHien: 100, target: 100 }],
        doanhThuNhanVien: [
          { maNV: "285688", hoTen: "Lê Tuấn", doanhThuQD: 82, soLuong: 7, phanTramQuyDoi: 12 },
          { maNV: "54453", hoTen: "Nguyễn An", doanhThuQD: 65, soLuong: 5, phanTramQuyDoi: 10 },
        ],
        thiDuaNhanVien: {
          "TIVI": { "285688": 110, "54453": 90 },
        },
      }),
      nowIso,
      nowIso
    ),
    // Ảnh sk_285688 đã dựng sẵn trên R2 cho Lê Tuấn
    DB.prepare("INSERT INTO dmx_line_anh_bao_cao VALUES (?, ?, ?, ?, 'r2', NULL, ?, ?, NULL)").bind(
      admin.user_id,
      storeId,
      "sk_285688",
      todayVN,
      `https://dmx-line-bot.example/r2/img/bot-anh/${admin.user_id}/${storeId}/sk_285688-1.jpg`,
      nowIso
    ),
    // Nhóm cũ #1: Đã gắn Bot VPS trước đó (chưa gắn Bot OA)
    DB.prepare("INSERT INTO dmx_line_nhom (line_group_id, nguoi_dung_id, ten_nhom, dang_hoat_dong, ngay_tao, ngay_cap_nhat) VALUES (?, ?, ?, 1, ?, ?)").bind(
      "c22222222222222222222222222222222",
      admin.user_id,
      "Nhóm ĐMX 275 Cũ VPS",
      nowIso,
      nowIso
    ),
    // Nhóm cũ #2: Đã gắn Bot OA trước đó (chưa gắn Bot VPS)
    DB.prepare("INSERT INTO dmx_line_nhom (line_group_id, nguoi_dung_id, ten_nhom, dang_hoat_dong, ngay_tao, ngay_cap_nhat) VALUES (?, ?, ?, 1, ?, ?)").bind(
      "C33333333333333333333333333333333",
      admin.user_id,
      "Nhóm ĐMX 275 Cũ OA",
      nowIso,
      nowIso
    ),
  ]);

  const replies = [];
  const pushes = [];
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async (input, options = {}) => {
    const u = new URL(typeof input === "string" ? input : input.url);
    if (u.hostname === "api.line.me" && u.pathname.endsWith("/reply")) {
      replies.push(JSON.parse(options.body));
      return Response.json({});
    }
    if (u.hostname === "api.line.me" && u.pathname.endsWith("/push")) {
      pushes.push(JSON.parse(options.body));
      return Response.json({});
    }
    if (u.hostname === "api.line.me" && u.pathname === "/v2/bot/group/C11111111111111111111111111111111/summary") {
      return Response.json({ groupId: "C11111111111111111111111111111111", groupName: "Nhóm ĐMX Mới 1 Lần" });
    }
    if (u.hostname === "api.line.me" && u.pathname === "/v2/bot/group/C22222222222222222222222222222222/summary") {
      return Response.json({ groupId: "C22222222222222222222222222222222", groupName: "Nhóm ĐMX 275 Cũ VPS" });
    }
    if (u.hostname === "api.line.me" && u.pathname === "/v2/bot/profile/U_EMP_TUAN") {
      return Response.json({ userId: "U_EMP_TUAN", displayName: "Lê Tuấn - 285688" });
    }
    if (u.hostname === "api.line.me" && u.pathname === "/v2/bot/profile/U_EMP_AN") {
      // Chưa kết bạn với Bot OA -> /v2/bot/profile/{userId} trả 404!
      return new Response("Not Found", { status: 404 });
    }
    if (u.hostname === "api.line.me" && u.pathname.includes("/member/U_EMP_TUAN")) {
      return Response.json({ userId: "U_EMP_TUAN", displayName: "Lê Tuấn - 285688" });
    }
    if (u.hostname === "api.line.me" && u.pathname.includes("/member/U_EMP_AN")) {
      return Response.json({ userId: "U_EMP_AN", displayName: "QNG_ĐT_An_54453" });
    }
    throw new Error(`Unexpected external fetch: ${u.toString()}`);
  };

  try {
    // 1. Tạo 1 mã OTP từ App
    const codeRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/line/group-code", {
        method: "POST",
        headers: { Authorization: `Bearer ${admin.access_token}` },
      }),
      env,
      {}
    );
    assert.equal(codeRes.status, 200);
    const { ma } = await codeRes.json();
    assert.match(ma, /^\d{6}$/);

    // 2. Bot OA nhận /gannhom <ma> -> gắn C111... im lặng (giữ OTP cho Bot VPS)
    const bindOaBody = JSON.stringify({
      events: [
        {
          type: "message",
          replyToken: "rt-bind-oa",
          source: { type: "group", groupId: "C11111111111111111111111111111111", userId: "U_ADMIN_LINE" },
          message: { type: "text", text: `/gannhom ${ma}` },
        },
      ],
    });
    const tasks1 = [];
    const wh1 = await worker.fetch(
      new Request("https://dmx-line-bot.example/webhook", {
        method: "POST",
        headers: { "x-line-signature": await signLineBody(bindOaBody, LINE_SECRET) },
        body: bindOaBody,
      }),
      env,
      { waitUntil: (p) => tasks1.push(p) }
    );
    assert.equal(wh1.status, 200);
    await Promise.all(tasks1);
    assert.equal(replies.length, 0); // Nhường Bot VPS gửi 1 tin xác nhận gộp duy nhất

    // 3. Bot VPS gọi /api/vps/group-bind bằng cùng OTP -> trả oa_bound: true & xóa OTP
    const hashBuf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(ma));
    const maHash = Array.from(new Uint8Array(hashBuf)).map((b) => b.toString(16).padStart(2, "0")).join("");
    const vpsBindRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/vps/group-bind", {
        method: "POST",
        headers: { Authorization: `Bearer ${VPS_SECRET}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          ma_hash: maHash,
          line_group_id: "c11111111111111111111111111111111",
          ten_nhom: "Nhóm ĐMX Mới 1 Lần",
        }),
      }),
      env,
      {}
    );
    assert.equal(vpsBindRes.status, 200);
    const vpsBindJson = await vpsBindRes.json();
    assert.equal(vpsBindJson.ok, true);
    assert.equal(vpsBindJson.oa_bound, true);

    const otpRemain = await DB.prepare("SELECT ma_hash FROM dmx_line_ma_gan_nhom WHERE ma_hash = ?").bind(maHash).first();
    assert.equal(otpRemain, null);

    // 4. Tự động ghép nhóm CŨ #1 (VPS đã gắn -> OA mới join / nhận sự kiện)
    const joinOaBody = JSON.stringify({
      events: [
        {
          type: "join",
          source: { type: "group", groupId: "C22222222222222222222222222222222" },
        },
      ],
    });
    const tasks2 = [];
    await worker.fetch(
      new Request("https://dmx-line-bot.example/webhook", {
        method: "POST",
        headers: { "x-line-signature": await signLineBody(joinOaBody, LINE_SECRET) },
        body: joinOaBody,
      }),
      env,
      { waitUntil: (p) => tasks2.push(p) }
    );
    await Promise.all(tasks2);
    const autoPairedOaRow = await DB.prepare("SELECT line_group_id, nguoi_dung_id, pair_hash FROM dmx_line_nhom WHERE line_group_id = ?")
      .bind("C22222222222222222222222222222222")
      .first();
    assert.equal(autoPairedOaRow?.nguoi_dung_id, admin.user_id);
    assert.ok(autoPairedOaRow?.pair_hash);

    // 5. Tự động ghép nhóm CŨ #2 (OA đã gắn -> VPS gọi /api/vps/auto-pair-group)
    const vpsAutoRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/vps/auto-pair-group", {
        method: "POST",
        headers: { Authorization: `Bearer ${VPS_SECRET}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          line_group_id: "c33333333333333333333333333333333",
          ten_nhom: "Nhóm ĐMX 275 Cũ OA",
        }),
      }),
      env,
      {}
    );
    assert.equal(vpsAutoRes.status, 200);
    const vpsAutoJson = await vpsAutoRes.json();
    assert.equal(vpsAutoJson.paired, true);
    assert.equal(vpsAutoJson.nguoi_dung_id, admin.user_id);

    // 6. Kiểm tra /api/vps/poll & /api/dmx/line/config đều phản ánh cả 3 nhóm đã ghép song song (oa_linked / da_gan_oa = true)
    const pollRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/vps/poll?data_ver=0&sched_ver=0", {
        method: "GET",
        headers: { Authorization: `Bearer ${VPS_SECRET}` },
      }),
      env,
      {}
    );
    const pollJson = await pollRes.json();
    for (const vpsGid of ["c11111111111111111111111111111111", "c22222222222222222222222222222222", "c33333333333333333333333333333333"]) {
      const grp = pollJson.groups.find((g) => g.line_group_id === vpsGid);
      assert.ok(grp, `Expected ${vpsGid} in /api/vps/poll`);
      assert.equal(grp.oa_linked, true, `Expected oa_linked=true for ${vpsGid}`);
    }

    const cfgRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/line/config", {
        method: "GET",
        headers: { Authorization: `Bearer ${admin.access_token}` },
      }),
      env,
      {}
    );
    const cfgJson = await cfgRes.json();
    assert.equal(cfgJson.nhom.length, 3);
    assert.ok(cfgJson.nhom.every((g) => g.da_gan_oa === true));

    // 7. Trong nhóm: Nhân viên gõ sk 285688 -> đẩy kết quả qua DM (/push) + thông báo 1 dòng trong nhóm; gõ sk 54453 -> bị chặn bảo mật; Admin gõ sk 54453 -> trả thẳng trong nhóm!
    const groupCmdBody = JSON.stringify({
      events: [
        {
          type: "message",
          replyToken: "rt-emp-self",
          source: { type: "group", groupId: "C11111111111111111111111111111111", userId: "U_EMP_TUAN" },
          message: { type: "text", text: "sk 285688" },
        },
        {
          type: "message",
          replyToken: "rt-emp-other",
          source: { type: "group", groupId: "C11111111111111111111111111111111", userId: "U_EMP_TUAN" },
          message: { type: "text", text: "sk 54453" },
        },
        {
          type: "message",
          replyToken: "rt-emp-nofriend",
          source: { type: "group", groupId: "C11111111111111111111111111111111", userId: "U_EMP_AN" },
          message: { type: "text", text: "sk 54453" },
        },
        {
          type: "message",
          replyToken: "rt-emp-nofriend-peek",
          source: { type: "group", groupId: "C11111111111111111111111111111111", userId: "U_EMP_AN" },
          message: { type: "text", text: "sk 285688" },
        },
        {
          type: "message",
          replyToken: "rt-admin-grp",
          source: { type: "group", groupId: "C11111111111111111111111111111111", userId: "U_ADMIN_LINE" },
          message: { type: "text", text: "sk 54453" },
        },
      ],
    });
    const tasks3 = [];
    await worker.fetch(
      new Request("https://dmx-line-bot.example/webhook", {
        method: "POST",
        headers: { "x-line-signature": await signLineBody(groupCmdBody, LINE_SECRET) },
        body: groupCmdBody,
      }),
      env,
      { waitUntil: (p) => tasks3.push(p) }
    );
    await Promise.all(tasks3);

    // Nhân viên tự gõ sk 285688: push riêng (ảnh + Góc AI Truyền Lửa) tới U_EMP_TUAN, trong nhóm chỉ hiện 1 dòng thông báo
    assert.equal(pushes.length, 1);
    assert.equal(pushes[0].to, "U_EMP_TUAN");
    assert.equal(pushes[0].messages[0].type, "image");
    assert.match(pushes[0].messages[0].originalContentUrl, /sk_285688-1\.jpg/);
    assert.equal(pushes[0].messages[1].type, "text");
    assert.match(pushes[0].messages[1].text, /Hồ sơ sức khỏe cá nhân: Lê Tuấn \(285688\)/);
    assert.match(pushes[0].messages[1].text, /Góc AI Truyền Lửa:/);

    const rEmpSelf = replies.find((r) => r.replyToken === "rt-emp-self");
    assert.ok(rEmpSelf);
    assert.match(rEmpSelf.messages[0].text, /Đã gửi ảnh Hồ sơ sức khỏe \+ Góc AI Truyền Lửa của Lê Tuấn \(285688\) qua tin nhắn riêng/);
    assert.doesNotMatch(rEmpSelf.messages[0].text, /DT QĐ/);

    // Nhân viên gõ mã người khác -> chặn
    const rEmpOther = replies.find((r) => r.replyToken === "rt-emp-other");
    assert.ok(rEmpOther);
    assert.match(rEmpOther.messages[0].text, /bảo mật số liệu cá nhân/i);

    // Nhân viên chưa kết bạn Bot OA (QNG_ĐT_An_54453) gõ sk 54453 -> KHÔNG push ảo & báo rõ hướng dẫn kết bạn Bot OA
    const rEmpNoFriend = replies.find((r) => r.replyToken === "rt-emp-nofriend");
    assert.ok(rEmpNoFriend);
    assert.match(rEmpNoFriend.messages[0].text, /chưa kết bạn \(hoặc đang chặn\) với Bot OA/i);

    // Nhân viên dùng tên có dấu gạch dưới (QNG_ĐT_An_54453) thử xem mã người khác -> bị chặn
    const rEmpPeek = replies.find((r) => r.replyToken === "rt-emp-nofriend-peek");
    assert.ok(rEmpPeek);
    assert.match(rEmpPeek.messages[0].text, /bảo mật số liệu cá nhân/i);

    // Admin gõ sk 54453 trong nhóm -> trả thẳng kết quả trong nhóm
    const rAdminGrp = replies.find((r) => r.replyToken === "rt-admin-grp");
    assert.ok(rAdminGrp);
    assert.match(rAdminGrp.messages[0].text, /SỨC KHỎE NHÂN VIÊN Nguyễn An \(54453\)/);

    // 8. Khi bật tùy chọn choPhepBaoSucKhoeTrongNhom = true trong Cài đặt:
    // Nhân viên (kể cả chưa kết bạn Bot OA như U_EMP_AN) gõ sk 54453 trong nhóm -> trả thẳng kết quả trong nhóm (không push DM),
    // nhưng vẫn giữ nguyên bảo mật chặn xem mã nhân viên khác (sk 285688).
    const stRow = await DB.prepare("SELECT id, cai_dat FROM dmx_sieu_thi LIMIT 1").first();
    const curCd = JSON.parse(stRow.cai_dat || "{}");
    curCd.choPhepBaoSucKhoeTrongNhom = true;
    await DB.prepare("UPDATE dmx_sieu_thi SET cai_dat = ? WHERE id = ?").bind(JSON.stringify(curCd), stRow.id).run();

    const pushesBeforePublic = pushes.length;
    const publicSkBody = JSON.stringify({
      events: [
        {
          type: "message",
          replyToken: "rt-emp-public-self",
          source: { type: "group", groupId: "C11111111111111111111111111111111", userId: "U_EMP_AN" },
          message: { type: "text", text: "sk 54453" },
        },
        {
          type: "message",
          replyToken: "rt-emp-public-peek",
          source: { type: "group", groupId: "C11111111111111111111111111111111", userId: "U_EMP_AN" },
          message: { type: "text", text: "sk 285688" },
        },
      ],
    });
    const tasks4 = [];
    await worker.fetch(
      new Request("https://dmx-line-bot.example/webhook", {
        method: "POST",
        headers: { "x-line-signature": await signLineBody(publicSkBody, LINE_SECRET) },
        body: publicSkBody,
      }),
      env,
      { waitUntil: (p) => tasks4.push(p) }
    );
    await Promise.all(tasks4);

    assert.equal(pushes.length, pushesBeforePublic);
    const rPublicSelf = replies.find((r) => r.replyToken === "rt-emp-public-self");
    assert.ok(rPublicSelf);
    assert.match(rPublicSelf.messages[0].text, /SỨC KHỎE NHÂN VIÊN Nguyễn An \(54453\)/);
    const rPublicPeek = replies.find((r) => r.replyToken === "rt-emp-public-peek");
    assert.ok(rPublicPeek);
    assert.match(rPublicPeek.messages[0].text, /bảo mật số liệu cá nhân|khóa chính chủ/i);
  } finally {
    globalThis.fetch = oldFetch;
  }
});

test("Bot OA Admin broadcast (/thongbao, /thongbaoadmin, /api/dmx/admin/notify-line, and D1 pending queue) enforces duongnt-only access and sends exactly once", async () => {
  const DB = createTestD1();
  const LINE_SECRET = "line-secret-admin-broadcast-2026";
  const VPS_SECRET = "vps-secret-admin-broadcast-2026";
  const env = {
    DB,
    JWT_SECRET,
    DMX_ADMIN_INIT_PASS: "Admin#2026",
    LINE_CHANNEL_SECRET: LINE_SECRET,
    LINE_CHANNEL_ACCESS_TOKEN: "line-token-broadcast-2026",
    VPS_R2_UPLOAD_SECRET: VPS_SECRET,
  };
  const root = (await loginAs(env, "duongnt", "Admin#2026")).data;
  const nowIso = new Date().toISOString();

  // Tạo thêm 1 admin phụ (dung, la_admin=1) và 1 chủ ST thường (lambello, la_admin=0)
  const createUser = async (username, laAdmin) => {
    const res = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/admin/users", {
        method: "POST",
        headers: { Authorization: `Bearer ${root.access_token}`, "Content-Type": "application/json" },
        body: JSON.stringify({ ten_dang_nhap: username, mat_khau: "Pass#2026", la_admin: laAdmin, cho_dung_bot: true }),
      }),
      env,
      {}
    );
    assert.equal(res.status, 201);
    return (await res.json()).user;
  };
  const dungUser = await createUser("dung", true);
  const lamUser = await createUser("lambello", false);
  const dungLogin = (await loginAs(env, "dung", "Pass#2026")).data;

  await DB.batch([
    DB.prepare("INSERT INTO dmx_line_lien_ket VALUES ('U_DUONGNT', ?, ?, ?)").bind(root.user_id, nowIso, nowIso),
    DB.prepare("INSERT INTO dmx_line_lien_ket VALUES ('U_DUNG', ?, ?, ?)").bind(dungUser.id, nowIso, nowIso),
    DB.prepare("INSERT INTO dmx_line_lien_ket VALUES ('U_LAM', ?, ?, ?)").bind(lamUser.id, nowIso, nowIso),
  ]);

  const replies = [];
  const pushes = [];
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async (input, options = {}) => {
    const u = new URL(typeof input === "string" ? input : input.url);
    if (u.hostname === "api.line.me" && u.pathname.endsWith("/reply")) {
      replies.push(JSON.parse(options.body));
      return Response.json({});
    }
    if (u.hostname === "api.line.me" && u.pathname.endsWith("/push")) {
      pushes.push(JSON.parse(options.body));
      return Response.json({});
    }
    throw new Error(`Unexpected external fetch: ${u.toString()}`);
  };

  try {
    // 1. Admin phụ (dung) bị chặn 403 trên API /api/dmx/admin/notify-line
    const forbiddenRes = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/admin/notify-line", {
        method: "POST",
        headers: { Authorization: `Bearer ${dungLogin.access_token}`, "Content-Type": "application/json" },
        body: JSON.stringify({ noi_dung: "Thử gửi trái phép" }),
      }),
      env,
      {}
    );
    assert.equal(forbiddenRes.status, 403);

    // 2. Admin phụ gõ /thongbao qua LINE DM -> bị chặn
    const whBlockBody = JSON.stringify({
      events: [
        { type: "message", replyToken: "rt-block", source: { type: "user", userId: "U_DUNG" }, message: { type: "text", text: "/thongbao Xin chào" } },
      ],
    });
    const tasksBlock = [];
    await worker.fetch(
      new Request("https://dmx-line-bot.example/webhook", {
        method: "POST",
        headers: { "x-line-signature": await signLineBody(whBlockBody, LINE_SECRET) },
        body: whBlockBody,
      }),
      env,
      { waitUntil: (p) => tasksBlock.push(p) }
    );
    await Promise.all(tasksBlock);
    assert.equal(pushes.length, 0);
    assert.match(replies.find((r) => r.replyToken === "rt-block").messages[0].text, /Chỉ tài khoản quản trị hệ thống/);

    // 3. duongnt gõ /thongbao <msg> qua LINE DM -> gửi tới cả 3 người đã liên kết
    const whAllBody = JSON.stringify({
      events: [
        { type: "message", replyToken: "rt-all", source: { type: "user", userId: "U_DUONGNT" }, message: { type: "text", text: "/thongbao Đã gộp Bot OA & Bot 275" } },
      ],
    });
    const tasksAll = [];
    await worker.fetch(
      new Request("https://dmx-line-bot.example/webhook", {
        method: "POST",
        headers: { "x-line-signature": await signLineBody(whAllBody, LINE_SECRET) },
        body: whAllBody,
      }),
      env,
      { waitUntil: (p) => tasksAll.push(p) }
    );
    await Promise.all(tasksAll);
    assert.deepEqual(pushes.map((p) => p.to).sort(), ["U_DUNG", "U_DUONGNT", "U_LAM"]);
    assert.match(replies.find((r) => r.replyToken === "rt-all").messages[0].text, /3\/3 thành công/);

    // 4. duongnt gõ /thongbaoadmin <msg> -> chỉ gửi tới 2 tài khoản la_admin=1 (dung, duongnt)
    pushes.length = 0;
    const whAdmBody = JSON.stringify({
      events: [
        { type: "message", replyToken: "rt-adm", source: { type: "user", userId: "U_DUONGNT" }, message: { type: "text", text: "/thongbaoadmin Tin nội bộ admin" } },
      ],
    });
    const tasksAdm = [];
    await worker.fetch(
      new Request("https://dmx-line-bot.example/webhook", {
        method: "POST",
        headers: { "x-line-signature": await signLineBody(whAdmBody, LINE_SECRET) },
        body: whAdmBody,
      }),
      env,
      { waitUntil: (p) => tasksAdm.push(p) }
    );
    await Promise.all(tasksAdm);
    assert.deepEqual(pushes.map((p) => p.to).sort(), ["U_DUNG", "U_DUONGNT"]);

    // 5. Bản ghi pending trong dmx_line_broadcast_queue được xử lý đúng 1 lần duy nhất khi /api/vps/ai-jobs/claim chạy
    pushes.length = 0;
    await DB.prepare(
      `INSERT INTO dmx_line_broadcast_queue (id, noi_dung, pham_vi, target_usernames, nguoi_gui, trang_thai, so_da_gui, so_that_bai, ket_qua_json, ngay_tao)
       VALUES ('bc-test-1', 'Thông báo hàng đợi', 'all_linked', '', 'duongnt', 'pending', 0, 0, '', ?)`
    )
      .bind(nowIso)
      .run();

    const claim1 = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/vps/ai-jobs/claim", {
        method: "POST",
        headers: { Authorization: `Bearer ${VPS_SECRET}`, "Content-Type": "application/json" },
        body: "{}",
      }),
      env,
      {}
    );
    assert.equal(claim1.status, 200);
    assert.equal(pushes.length, 3);

    // Gọi lần 2 -> không gửi trùng!
    const claim2 = await worker.fetch(
      new Request("https://dmx-line-bot.example/api/vps/ai-jobs/claim", {
        method: "POST",
        headers: { Authorization: `Bearer ${VPS_SECRET}`, "Content-Type": "application/json" },
        body: "{}",
      }),
      env,
      {}
    );
    assert.equal(claim2.status, 200);
    assert.equal(pushes.length, 3);

    const rowAfter = await DB.prepare("SELECT trang_thai, so_da_gui, so_that_bai FROM dmx_line_broadcast_queue WHERE id = 'bc-test-1'").first();
    assert.equal(rowAfter.trang_thai, "sent");
    assert.equal(rowAfter.so_da_gui, 3);
    assert.equal(rowAfter.so_that_bai, 0);
  } finally {
    globalThis.fetch = oldFetch;
  }
});

test("Multi-store account (lambello-like): group name matching + cross-store sk fallback + 1:1 DM MSNV match + duongnt in another owner group + bare sk hint", async () => {
  const DB = createTestD1();
  const LINE_SECRET = "line-secret-multistore-2026";
  const env = {
    DB,
    JWT_SECRET,
    DMX_ADMIN_INIT_PASS: "Admin#2026",
    LINE_CHANNEL_SECRET: LINE_SECRET,
    LINE_CHANNEL_ACCESS_TOKEN: "line-token-multistore-2026",
  };
  const root = (await loginAs(env, "duongnt", "Admin#2026")).data;
  const nowIso = new Date().toISOString();
  const todayVN = new Date(Date.now() + 7 * 3600_000).toISOString().slice(0, 10);

  // Tạo tài khoản lambello có 2 siêu thị: ĐMX MỘ ĐỨC (đang chọn trong App) & ĐỨC THẠNH (nhóm đang hỏi sk)
  const createLam = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/admin/users", {
      method: "POST",
      headers: { Authorization: `Bearer ${root.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ ten_dang_nhap: "lambello", mat_khau: "Lam#2026", la_admin: false, cho_dung_bot: true }),
    }),
    env,
    {}
  );
  assert.equal(createLam.status, 201);
  const lamUser = (await createLam.json()).user;
  const sidMoDuc = "11111111-1111-4111-8111-111111111111";
  const sidDucThanh = "22222222-2222-4222-8222-222222222222";

  await DB.batch([
    DB.prepare("INSERT INTO dmx_sieu_thi (id, nguoi_dung_id, ma_sieu_thi, ten_sieu_thi, cai_dat, ngay_tao, ngay_cap_nhat) VALUES (?, ?, 'MD', 'ĐMX MỘ ĐỨC', ?, ?, ?)").bind(
      sidMoDuc,
      lamUser.id,
      JSON.stringify({ danhSachNhanVien: [{ maNV: "260699", hoTen: "Nguyễn Thị Thuỳ Trang" }] }),
      nowIso,
      nowIso
    ),
    DB.prepare("INSERT INTO dmx_sieu_thi (id, nguoi_dung_id, ma_sieu_thi, ten_sieu_thi, cai_dat, ngay_tao, ngay_cap_nhat) VALUES (?, ?, 'DT', 'ĐỨC THẠNH', ?, ?, ?)").bind(
      sidDucThanh,
      lamUser.id,
      JSON.stringify({ danhSachNhanVien: [{ maNV: "281232", hoTen: "Phạm Cao Nhật Dương", taiKhoanLine: "u73b0e1d6cc0955440ead546a0cd9deb9" }] }),
      nowIso,
      nowIso
    ),
    // Admin đang chọn nhầm ĐMX MỘ ĐỨC trên App!
    DB.prepare("INSERT OR REPLACE INTO dmx_ho_so (nguoi_dung_id, ten_dang_nhap, sieu_thi_dang_chon, ngay_tao, ngay_cap_nhat) VALUES (?, 'lambello', ?, ?, ?)").bind(
      lamUser.id,
      sidMoDuc,
      nowIso,
      nowIso
    ),
    DB.prepare("INSERT INTO dmx_du_lieu_ngay (nguoi_dung_id, sieu_thi_id, ngay, du_lieu, ngay_tao, ngay_cap_nhat) VALUES (?, ?, ?, ?, ?, ?)").bind(
      lamUser.id,
      sidMoDuc,
      todayVN,
      JSON.stringify({
        capNhatLuc: "09:40 20/12",
        doanhThu: { doanhThuQuyDoi: 400, targetQuyDoi: 800 },
        doanhThuNhanVien: [{ maNV: "260699", hoTen: "Nguyễn Thị Thuỳ Trang", doanhThuQD: 333, soLuong: 132 }],
      }),
      nowIso,
      nowIso
    ),
    DB.prepare("INSERT INTO dmx_du_lieu_ngay (nguoi_dung_id, sieu_thi_id, ngay, du_lieu, ngay_tao, ngay_cap_nhat) VALUES (?, ?, ?, ?, ?, ?)").bind(
      lamUser.id,
      sidDucThanh,
      todayVN,
      JSON.stringify({
        capNhatLuc: "09:40 20/12",
        doanhThu: { doanhThuQuyDoi: 600, targetQuyDoi: 1000 },
        doanhThuNhanVien: [{ maNV: "281232", hoTen: "Phạm Cao Nhật Dương", doanhThuQD: 427, soLuong: 107 }],
      }),
      nowIso,
      nowIso
    ),
    DB.prepare("INSERT INTO dmx_line_anh_bao_cao VALUES (?, ?, 'sk_281232', ?, 'r2', NULL, ?, ?, NULL)").bind(
      lamUser.id,
      sidDucThanh,
      todayVN,
      `https://dmx-line-bot.example/r2/img/bot-anh/${lamUser.id}/${sidDucThanh}/sk_281232-1.jpg`,
      nowIso
    ),
    DB.prepare("INSERT INTO dmx_line_lien_ket VALUES ('U_ROOT_DUONG', ?, ?, ?)").bind(root.user_id, nowIso, nowIso),
    DB.prepare("INSERT INTO dmx_line_nhom (line_group_id, nguoi_dung_id, ten_nhom, dang_hoat_dong, ngay_tao, ngay_cap_nhat) VALUES ('C74c0c09951422446625dd884794a4c8b', ?, 'ĐỨC THẠNH -  VẬN HÀNH', 1, ?, ?)").bind(
      lamUser.id,
      nowIso,
      nowIso
    ),
  ]);

  const replies = [];
  const pushes = [];
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async (input, options = {}) => {
    const u = new URL(typeof input === "string" ? input : input.url);
    if (u.hostname === "api.line.me" && u.pathname.endsWith("/reply")) {
      replies.push(JSON.parse(options.body));
      return Response.json({});
    }
    if (u.hostname === "api.line.me" && u.pathname.endsWith("/push")) {
      pushes.push(JSON.parse(options.body));
      return Response.json({});
    }
    if (u.hostname === "api.line.me" && u.pathname === "/v2/bot/profile/Ua948e0c5d762497cb84bebfae1086e16") {
      return Response.json({ userId: "Ua948e0c5d762497cb84bebfae1086e16", displayName: "QNG_ĐT_Dương_281232" });
    }
    throw new Error(`Unexpected external fetch: ${u.toString()}`);
  };

  try {
    const body = JSON.stringify({
      events: [
        // 1. Nhân viên gõ sk 281232 trong nhóm ĐỨC THẠNH dù lambello đang chọn ĐMX MỘ ĐỨC
        {
          type: "message",
          replyToken: "rt-ms-group",
          source: { type: "group", groupId: "C74c0c09951422446625dd884794a4c8b", userId: "Ua948e0c5d762497cb84bebfae1086e16" },
          message: { type: "text", text: "sk 281232" },
        },
        // 2. Nhân viên nhắn riêng 1:1 `sk` cho Bot OA (chỉ có VPS u... trong App, nhưng tên LINE có 281232)
        {
          type: "message",
          replyToken: "rt-ms-dm",
          source: { type: "user", userId: "Ua948e0c5d762497cb84bebfae1086e16" },
          message: { type: "text", text: "sk" },
        },
        // 3. Super Admin duongnt gõ sk 281232 trong nhóm của lambello -> lấy đúng nhóm lambello (không nhảy về ĐMX111)
        {
          type: "message",
          replyToken: "rt-ms-root",
          source: { type: "group", groupId: "C74c0c09951422446625dd884794a4c8b", userId: "U_ROOT_DUONG" },
          message: { type: "text", text: "sk 281232" },
        },
        // 4. Admin gõ `sk` không có MSNV -> nhắc cú pháp thay vì im lặng
        {
          type: "message",
          replyToken: "rt-ms-bare",
          source: { type: "group", groupId: "C74c0c09951422446625dd884794a4c8b", userId: "U_ROOT_DUONG" },
          message: { type: "text", text: "sk" },
        },
      ],
    });
    const tasks = [];
    const res = await worker.fetch(
      new Request("https://dmx-line-bot.example/webhook", {
        method: "POST",
        headers: { "x-line-signature": await signLineBody(body, LINE_SECRET) },
        body,
      }),
      env,
      { waitUntil: (p) => tasks.push(p) }
    );
    assert.equal(res.status, 200);
    await Promise.all(tasks);

    // 1. Group sk -> push ảnh + Góc AI Truyền Lửa tới Dương, nhóm hiện thông báo xác nhận
    assert.equal(pushes.length, 1);
    assert.equal(pushes[0].to, "Ua948e0c5d762497cb84bebfae1086e16");
    assert.equal(pushes[0].messages[0].type, "image");
    assert.match(pushes[0].messages[0].originalContentUrl, /sk_281232-1\.jpg/);
    assert.match(pushes[0].messages[1].text, /Góc AI Truyền Lửa:/);
    assert.match(replies.find((r) => r.replyToken === "rt-ms-group").messages[0].text, /Đã gửi ảnh Hồ sơ sức khỏe \+ Góc AI Truyền Lửa của Phạm Cao Nhật Dương \(281232\)/);

    // 2. 1:1 DM sk -> nhận diện được 281232 qua tên LINE, trả ảnh + Góc AI Truyền Lửa
    const rDm = replies.find((r) => r.replyToken === "rt-ms-dm");
    assert.ok(rDm);
    assert.equal(rDm.messages[0].type, "image");
    assert.match(rDm.messages[1].text, /Phạm Cao Nhật Dương \(281232\)/);
    assert.match(rDm.messages[1].text, /Góc AI Truyền Lửa:/);

    // 3. duongnt gõ sk 281232 trong nhóm lambello -> trả đúng ảnh + tên của Phạm Cao Nhật Dương
    const rRoot = replies.find((r) => r.replyToken === "rt-ms-root");
    assert.ok(rRoot);
    assert.equal(rRoot.messages[0].type, "image");
    assert.match(rRoot.messages[1].text, /PHẠM CAO NHẬT DƯƠNG \(281232\)/);

    // 4. Admin gõ `sk` trống -> trả gợi ý cú pháp
    const rBare = replies.find((r) => r.replyToken === "rt-ms-bare");
    assert.ok(rBare);
    assert.match(rBare.messages[0].text, /sk <MSNV>/);
  } finally {
    globalThis.fetch = oldFetch;
  }
});

test("Airtight staff privacy Auto-Lock (U... <-> MSNV): blocks unnamed snooping, rename spoofing, impersonation, and supports Admin /dskhoanv & /mokhoanv", async () => {
  const DB = createTestD1();
  const LINE_SECRET = "line-secret-autolock-2026";
  const env = {
    DB,
    JWT_SECRET,
    DMX_ADMIN_INIT_PASS: "Admin#2026",
    LINE_CHANNEL_SECRET: LINE_SECRET,
    LINE_CHANNEL_ACCESS_TOKEN: "line-token-autolock-2026",
  };
  const admin = (await loginAs(env, "duongnt", "Admin#2026")).data;
  const storesRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/stores", {
      method: "GET",
      headers: { Authorization: `Bearer ${admin.access_token}` },
    }),
    env,
    {}
  );
  const storeId = (await storesRes.json()).sieuThi[0].id;
  const todayVN = new Date(Date.now() + 7 * 3600_000).toISOString().slice(0, 10);
  const nowIso = new Date().toISOString();

  await DB.batch([
    DB.prepare("UPDATE dmx_sieu_thi SET cai_dat = ?, ngay_cap_nhat = ? WHERE id = ?").bind(
      JSON.stringify({
        // Lưu ý: KHÔNG gán sẵn taiKhoanLine cho ai cả để kiểm chứng khóa tự động 100%!
        danhSachNhanVien: [
          { maNV: "285688", hoTen: "Lê Tuấn" },
          { maNV: "54453", hoTen: "Nguyễn An" },
        ],
      }),
      nowIso,
      storeId
    ),
    DB.prepare("INSERT INTO dmx_line_lien_ket VALUES ('U_ADMIN_LOCK', ?, ?, ?)").bind(admin.user_id, nowIso, nowIso),
    DB.prepare("INSERT INTO dmx_line_nhom (line_group_id, nguoi_dung_id, ten_nhom, dang_hoat_dong, ngay_tao, ngay_cap_nhat) VALUES ('C99999999999999999999999999999999', ?, 'Nhóm Bảo Mật', 1, ?, ?)").bind(
      admin.user_id,
      nowIso,
      nowIso
    ),
    DB.prepare("INSERT INTO dmx_du_lieu_ngay (nguoi_dung_id, sieu_thi_id, ngay, du_lieu, ngay_tao, ngay_cap_nhat) VALUES (?, ?, ?, ?, ?, ?)").bind(
      admin.user_id,
      storeId,
      todayVN,
      JSON.stringify({
        capNhatLuc: "10:15 20/12",
        doanhThu: { doanhThuQuyDoi: 500, targetQuyDoi: 1000 },
        doanhThuNhanVien: [
          { maNV: "285688", hoTen: "Lê Tuấn", doanhThuQD: 82, soLuong: 7, phanTramQuyDoi: 12 },
          { maNV: "54453", hoTen: "Nguyễn An", doanhThuQD: 65, soLuong: 5, phanTramQuyDoi: 10 },
        ],
      }),
      nowIso,
      nowIso
    ),
  ]);

  // Biến tên hiển thị động để mô phỏng nhân viên đổi tên LINE giả mạo
  const profiles = {
    U_NONAME: "Hằng",
    U_TUAN: "QNG_ĐT_Tuấn_285688",
    U_SPOOF: "QNG_ĐT_Tuấn_285688",
    U_NEW_TUAN: "QNG_ĐT_Tuấn_285688",
  };
  const replies = [];
  const pushes = [];
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async (input, options = {}) => {
    const u = new URL(typeof input === "string" ? input : input.url);
    if (u.hostname === "api.line.me" && u.pathname.endsWith("/reply")) {
      replies.push(JSON.parse(options.body));
      return Response.json({});
    }
    if (u.hostname === "api.line.me" && u.pathname.endsWith("/push")) {
      pushes.push(JSON.parse(options.body));
      return Response.json({});
    }
    const mProf = /^\/v2\/bot\/profile\/([^/]+)$/.exec(u.pathname);
    if (u.hostname === "api.line.me" && mProf && profiles[mProf[1]]) {
      return Response.json({ userId: mProf[1], displayName: profiles[mProf[1]] });
    }
    throw new Error(`Unexpected external fetch: ${u.toString()}`);
  };

  const sendWebhook = async (events) => {
    const body = JSON.stringify({ events });
    const tasks = [];
    const res = await worker.fetch(
      new Request("https://dmx-line-bot.example/webhook", {
        method: "POST",
        headers: { "x-line-signature": await signLineBody(body, LINE_SECRET) },
        body,
      }),
      env,
      { waitUntil: (p) => tasks.push(p) }
    );
    assert.equal(res.status, 200);
    await Promise.all(tasks);
  };

  try {
    // 1. Khe hở 1 bị đóng: U_NONAME (tên "Hằng" không có MSNV) gõ sk 285688 trong nhóm -> CHẶN, 0 push!
    await sendWebhook([
      {
        type: "message",
        replyToken: "rt-noname",
        source: { type: "group", groupId: "C99999999999999999999999999999999", userId: "U_NONAME" },
        message: { type: "text", text: "sk 285688" },
      },
    ]);
    assert.equal(pushes.length, 0);
    assert.match(replies.find((r) => r.replyToken === "rt-noname").messages[0].text, /xác minh chính chủ/);

    // 2. Chính chủ U_TUAN gõ sk 285688 lần đầu -> thành công & tự động khóa U_TUAN <-> 285688!
    await sendWebhook([
      {
        type: "message",
        replyToken: "rt-tuan-ok",
        source: { type: "group", groupId: "C99999999999999999999999999999999", userId: "U_TUAN" },
        message: { type: "text", text: "sk 285688" },
      },
    ]);
    assert.equal(pushes.length, 1);
    assert.equal(pushes[0].to, "U_TUAN");

    // 3. Khe hở 2a bị đóng: U_TUAN đổi tên LINE sang "QNG_ĐT_An_54453" rồi thử xem số của An (54453) ở cả nhóm lẫn 1:1 DM!
    profiles.U_TUAN = "QNG_ĐT_An_54453";
    pushes.length = 0;
    await sendWebhook([
      {
        type: "message",
        replyToken: "rt-tuan-rename-grp",
        source: { type: "group", groupId: "C99999999999999999999999999999999", userId: "U_TUAN" },
        message: { type: "text", text: "sk 54453" },
      },
      {
        type: "message",
        replyToken: "rt-tuan-rename-dm",
        source: { type: "user", userId: "U_TUAN" },
        message: { type: "text", text: "sk" },
      },
    ]);
    assert.equal(pushes.length, 0);
    assert.match(replies.find((r) => r.replyToken === "rt-tuan-rename-grp").messages[0].text, /khóa chính chủ với MSNV 285688/);
    // Trong 1:1 DM, dù đã đổi tên sang 54453 vẫn chỉ trả về dữ liệu của 285688 (Lê Tuấn), tuyệt đối KHÔNG trả 54453!
    const rTuanDm = replies.find((r) => r.replyToken === "rt-tuan-rename-dm").messages[0].text;
    assert.match(rTuanDm, /Lê Tuấn \(285688\)/);
    assert.doesNotMatch(rTuanDm, /Nguyễn An|54453/);

    // 4. Khe hở 2b bị đóng: Kẻ giả mạo U_SPOOF đặt tên giống hệt "QNG_ĐT_Tuấn_285688" -> bị CHẶN ở cả nhóm lẫn 1:1 DM!
    await sendWebhook([
      {
        type: "message",
        replyToken: "rt-spoof-grp",
        source: { type: "group", groupId: "C99999999999999999999999999999999", userId: "U_SPOOF" },
        message: { type: "text", text: "sk 285688" },
      },
      {
        type: "message",
        replyToken: "rt-spoof-dm",
        source: { type: "user", userId: "U_SPOOF" },
        message: { type: "text", text: "sk" },
      },
      {
        type: "message",
        replyToken: "rt-spoof-unlock-dm",
        source: { type: "user", userId: "U_SPOOF" },
        message: { type: "text", text: "/mokhoanv 285688" },
      },
    ]);
    assert.equal(pushes.length, 0);
    assert.match(replies.find((r) => r.replyToken === "rt-spoof-grp").messages[0].text, /khóa chính chủ cho một tài khoản LINE khác/);
    assert.match(replies.find((r) => r.replyToken === "rt-spoof-dm").messages[0].text, /khóa chính chủ cho một tài khoản LINE khác/);
    assert.match(replies.find((r) => r.replyToken === "rt-spoof-unlock-dm").messages[0].text, /không có quyền/i);

    // 5. Admin xem /dskhoanv & mở khóa /mokhoanv 285688 -> U_NEW_TUAN tra được & tự khóa mới
    await sendWebhook([
      {
        type: "message",
        replyToken: "rt-adm-list",
        source: { type: "group", groupId: "C99999999999999999999999999999999", userId: "U_ADMIN_LOCK" },
        message: { type: "text", text: "/dskhoanv" },
      },
      {
        type: "message",
        replyToken: "rt-adm-unlock",
        source: { type: "group", groupId: "C99999999999999999999999999999999", userId: "U_ADMIN_LOCK" },
        message: { type: "text", text: "/mokhoanv 285688" },
      },
    ]);
    assert.match(replies.find((r) => r.replyToken === "rt-adm-list").messages[0].text, /285688/);
    assert.match(replies.find((r) => r.replyToken === "rt-adm-unlock").messages[0].text, /Đã mở khóa chính chủ cho MSNV 285688/);

    await sendWebhook([
      {
        type: "message",
        replyToken: "rt-new-tuan",
        source: { type: "group", groupId: "C99999999999999999999999999999999", userId: "U_NEW_TUAN" },
        message: { type: "text", text: "sk 285688" },
      },
    ]);
    assert.equal(pushes.length, 1);
    assert.equal(pushes[0].to, "U_NEW_TUAN");
  } finally {
    globalThis.fetch = oldFetch;
  }
});

test("Bot OA text reports prioritize dmx_sieu_thi.ten_sieu_thi over scraped thongTinDonVi breadcrumb", async () => {
  const DB = createTestD1();
  const LINE_SECRET = "line-secret-store-name-2026";
  const env = {
    DB,
    JWT_SECRET,
    DMX_ADMIN_INIT_PASS: "Admin#2026",
    LINE_CHANNEL_SECRET: LINE_SECRET,
    LINE_CHANNEL_ACCESS_TOKEN: "line-token-store-name-2026",
  };
  const admin = (await loginAs(env, "duongnt", "Admin#2026")).data;
  const storesRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/stores", {
      method: "GET",
      headers: { Authorization: `Bearer ${admin.access_token}` },
    }),
    env,
    {}
  );
  const storeId = (await storesRes.json()).sieuThi[0].id;
  const todayVN = new Date(Date.now() + 7 * 3600_000).toISOString().slice(0, 10);
  const nowIso = new Date().toISOString();

  await DB.batch([
    DB.prepare("UPDATE dmx_sieu_thi SET ten_sieu_thi = ?, ngay_cap_nhat = ? WHERE id = ?").bind(
      "ĐỨC THẠNH",
      nowIso,
      storeId
    ),
    DB.prepare("INSERT INTO dmx_line_lien_ket VALUES ('U_ADMIN_STORE', ?, ?, ?)").bind(admin.user_id, nowIso, nowIso),
    DB.prepare("INSERT INTO dmx_du_lieu_ngay (nguoi_dung_id, sieu_thi_id, ngay, du_lieu, ngay_tao, ngay_cap_nhat) VALUES (?, ?, ?, ?, ?, ?)").bind(
      admin.user_id,
      storeId,
      todayVN,
      JSON.stringify({
        capNhatLuc: "09:23 20/12/2026",
        thongTinDonVi: "VÙNG TRUNG BỘ > CỤM 2390 > 2390 - DMM_QNG_MCA - ĐỨC THẠNH",
        doanhThu: { doanhThuQuyDoi: 3532, targetQuyDoi: 3816 },
        doanhThuRealtime: { doanhThuQuyDoi: 120, targetQuyDoi: 200 },
        danhSachThiDua: [{ tenNganhHang: "T12 - Đèn NLMT", thucHien: 17, target: 5 }],
      }),
      nowIso,
      nowIso
    ),
  ]);

  const replies = [];
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async (input, options = {}) => {
    const u = new URL(typeof input === "string" ? input : input.url);
    if (u.hostname === "api.line.me" && u.pathname.endsWith("/reply")) {
      replies.push(JSON.parse(options.body));
      return Response.json({});
    }
    throw new Error(`Unexpected external fetch: ${u.toString()}`);
  };

  try {
    const body = JSON.stringify({
      events: [
        {
          type: "message",
          replyToken: "rt-dt-store-name",
          source: { type: "user", userId: "U_ADMIN_STORE" },
          message: { type: "text", text: "doanhthu" },
        },
        {
          type: "message",
          replyToken: "rt-td-store-name",
          source: { type: "user", userId: "U_ADMIN_STORE" },
          message: { type: "text", text: "thidua" },
        },
      ],
    });
    const tasks = [];
    const res = await worker.fetch(
      new Request("https://dmx-line-bot.example/webhook", {
        method: "POST",
        headers: { "x-line-signature": await signLineBody(body, LINE_SECRET) },
        body,
      }),
      env,
      { waitUntil: (p) => tasks.push(p) }
    );
    assert.equal(res.status, 200);
    await Promise.all(tasks);

    const dtText = replies.find((r) => r.replyToken === "rt-dt-store-name")?.messages?.[0]?.text || "";
    const tdText = replies.find((r) => r.replyToken === "rt-td-store-name")?.messages?.[0]?.text || "";
    assert.match(dtText, /\nĐỨC THẠNH\n/);
    assert.doesNotMatch(dtText, /VÙNG TRUNG BỘ/);
    assert.match(tdText, /\nĐỨC THẠNH\n/);
    assert.doesNotMatch(tdText, /VÙNG TRUNG BỘ/);
  } finally {
    globalThis.fetch = oldFetch;
  }
});

test("Morning briefing resolves Area Map location (with default Phường Cẩm Thành, Tỉnh Quảng Ngãi) and customizes 7-day weather per store", async () => {
  const DB = createTestD1();
  const SYNC_SECRET = "sync-secret-morning-weather-2026";
  const env = {
    DB,
    JWT_SECRET,
    VPS_R2_UPLOAD_SECRET: VPS_SECRET,
    DMX_SYNC_SECRET: SYNC_SECRET,
    DMX_ADMIN_INIT_PASS: "Admin#2026",
  };

  DB.sqlite.exec(`
    CREATE TABLE IF NOT EXISTS map_workspace_state (
      tenant_id TEXT PRIMARY KEY,
      payload_json TEXT NOT NULL DEFAULT '{}',
      updated_by INTEGER,
      updated_by_name TEXT NOT NULL DEFAULT '',
      updated_at TEXT NOT NULL DEFAULT ''
    );
  `);

  const admin = (await loginAs(env, "duongnt", "Admin#2026")).data;
  const createKiet = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/admin/users", {
      method: "POST",
      headers: { Authorization: `Bearer ${admin.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ ten_dang_nhap: "kiet", mat_khau: "Kiet#2026", la_admin: false }),
    }),
    env,
    {}
  );
  assert.equal(createKiet.status, 201);
  const kiet = (await loginAs(env, "kiet", "Kiet#2026")).data;

  // Lưu tọa độ Bản đồ khu vực cho tài khoản kiet (Di Lăng, Sơn Hà, Quảng Ngãi); duongnt không có bản đồ -> mặc định Phường Cẩm Thành
  await DB.prepare("INSERT INTO map_workspace_state (tenant_id, payload_json, updated_at) VALUES (?, ?, ?)")
    .bind(
      "kiet",
      JSON.stringify({
        center: { lat: 15.045677, lng: 108.470959, ten: "Điểm quét (15.0457, 108.4710)" },
        saved_stores: [{ id: "st-dl", ten: "ĐMX Di Lăng, Sơn Hà, Quảng Ngãi", lat: 15.045677, lng: 108.470959 }],
        selected_store_ids: ["st-dl"],
        places: [
          { ten: "FPT Shop Di Lăng", category: "doi_thu", lat: 15.046, lng: 108.471 },
          { ten: "Chợ Di Lăng", category: "cho", lat: 15.045, lng: 108.47 },
        ],
      }),
      new Date().toISOString()
    )
    .run();

  // 1. duongnt (chưa cấu hình Bản đồ khu vực) tạo bản tin -> payload.map_location mặc định Phường Cẩm Thành, Tỉnh Quảng Ngãi
  const genAdminRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/morning-briefing/generate", {
      method: "POST",
      headers: { Authorization: `Bearer ${admin.access_token}` },
    }),
    env,
    {}
  );
  assert.equal(genAdminRes.status, 200);

  const claim1Res = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/vps/ai-jobs/claim", {
      method: "POST",
      headers: { Authorization: `Bearer ${VPS_SECRET}` },
    }),
    env,
    {}
  );
  const claim1 = await claim1Res.json();
  assert.equal(claim1.job.loai, "morning_briefing");
  assert.equal(claim1.job.payload.map_location.label, "Phường Cẩm Thành, Tỉnh Quảng Ngãi");
  assert.equal(claim1.job.payload.map_location.isDefault, true);

  // VPS hoàn tất bản tin sáng chuẩn (khu vực mặc định Phường Cẩm Thành)
  const complete1Res = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/vps/ai-jobs/complete", {
      method: "POST",
      headers: { Authorization: `Bearer ${VPS_SECRET}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        id: claim1.job.id,
        status: "done",
        tieu_de: "☀️ Bản tin Sáng 07:30 — 20/12/2026",
        noi_dung: [
          "📅 Tổng hợp theo giờ thực tế: 07:30 20/12/2026",
          "",
          "🌦️ 1. DỰ BÁO THỜI TIẾT 7 NGÀY TỚI — PHƯỜNG CẨM THÀNH, TỈNH QUẢNG NGÃI",
          "• CN 20/12 (Hôm nay): 🌧️ Mưa to · 20–24°C · Mưa 95% (20.1mm)",
          "",
          "⚔️ 2. ĐIỂM NÓNG ĐỐI THỦ CẠNH TRANH (QUẢNG NGÃI & TOÀN QUỐC)",
          "• [Quảng Ngãi] FPT Shop Quảng Ngãi xả kho gia dụng cuối năm.",
        ].join("\n"),
        tom_tat: "Thời tiết Cẩm Thành & Đối thủ Quảng Ngãi",
        nguon: "VPS Gemini",
        so_tin: 10,
      }),
    }),
    env,
    {}
  );
  assert.equal(complete1Res.status, 200);

  // 2. kiet yêu cầu tạo bản tin -> payload.map_location lấy đúng tọa độ & đối thủ từ Bản đồ khu vực của kiet
  const genKietRes = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/dmx/morning-briefing/generate", {
      method: "POST",
      headers: { Authorization: `Bearer ${kiet.access_token}` },
    }),
    env,
    {}
  );
  assert.equal(genKietRes.status, 200);

  const claim2 = await (
    await worker.fetch(
      new Request("https://dmx-line-bot.example/api/vps/ai-jobs/claim", {
        method: "POST",
        headers: { Authorization: `Bearer ${VPS_SECRET}` },
      }),
      env,
      {}
    )
  ).json();
  assert.equal(claim2.job.payload.map_location.label, "ĐMX Di Lăng, Sơn Hà, Quảng Ngãi");
  assert.equal(claim2.job.payload.map_location.isDefault, false);
  assert.deepEqual(claim2.job.payload.map_location.nearbyCompetitors, ["FPT Shop Di Lăng"]);

  // 3. Khi đọc Bản tin sáng: duongnt khớp sẵn Cẩm Thành (0 gọi Open-Meteo), còn kiet tự động đổi Mục 1 sang thời tiết 7 ngày của Di Lăng!
  let openMeteoCalls = 0;
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async (input) => {
    const u = new URL(typeof input === "string" ? input : input.url);
    if (u.hostname === "api.open-meteo.com") {
      openMeteoCalls += 1;
      return Response.json({
        daily: {
          time: ["2026-12-20", "2026-12-21", "2026-12-22", "2026-12-23", "2026-12-24", "2026-12-25", "2026-12-26"],
          weather_code: [65, 61, 3, 2, 1, 80, 63],
          temperature_2m_min: [18, 17, 18, 19, 19, 18, 17],
          temperature_2m_max: [22, 23, 25, 26, 27, 24, 22],
          precipitation_probability_max: [90, 70, 20, 15, 10, 65, 85],
          precipitation_sum: [24.2, 6.5, 0, 0, 0, 4.1, 16.0],
          wind_speed_10m_max: [18, 15, 12, 11, 10, 14, 19],
        },
      });
    }
    throw new Error(`Unexpected external fetch: ${u.toString()}`);
  };

  try {
    const getAdmin = await (
      await worker.fetch(
        new Request("https://dmx-line-bot.example/api/dmx/morning-briefing", {
          headers: { Authorization: `Bearer ${admin.access_token}` },
        }),
        env,
        {}
      )
    ).json();
    assert.equal(openMeteoCalls, 0, "Matching default location must not call Open-Meteo");
    assert.match(getAdmin.briefing.noi_dung, /DỰ BÁO THỜI TIẾT 7 NGÀY TỚI — PHƯỜNG CẨM THÀNH, TỈNH QUẢNG NGÃI/);

    const getKiet = await (
      await worker.fetch(
        new Request("https://dmx-line-bot.example/api/dmx/morning-briefing", {
          headers: { Authorization: `Bearer ${kiet.access_token}` },
        }),
        env,
        {}
      )
    ).json();
    assert.equal(openMeteoCalls, 1, "Custom Area Map location must fetch 7-day weather once");
    assert.match(getKiet.briefing.noi_dung, /DỰ BÁO THỜI TIẾT 7 NGÀY TỚI — ĐMX DI LĂNG, SƠN HÀ, QUẢNG NGÃI/);
    assert.match(getKiet.briefing.noi_dung, /18–22°C/);
    assert.match(getKiet.briefing.noi_dung, /⚔️ 2\. ĐIỂM NÓNG ĐỐI THỦ CẠNH TRANH/);

    // Web Hub bridge cũng truyền tenant_id="kiet" -> dùng cache Open-Meteo (không gọi lại lần 2)
    const bridgeKiet = await (
      await worker.fetch(
        new Request("https://dmx-line-bot.example/api/dmx/web-hub/bridge", {
          method: "POST",
          headers: { Authorization: `Bearer ${SYNC_SECRET}`, "Content-Type": "application/json" },
          body: JSON.stringify({ action: "morning_briefing_get", tenant_id: "kiet" }),
        }),
        env,
        {}
      )
    ).json();
    assert.equal(openMeteoCalls, 1, "Second request for same Area Map location must use 2h cache");
    assert.match(bridgeKiet.briefing.noi_dung, /DỰ BÁO THỜI TIẾT 7 NGÀY TỚI — ĐMX DI LĂNG, SƠN HÀ, QUẢNG NGÃI/);
  } finally {
    globalThis.fetch = oldFetch;
  }
});

test("VPS scan merge preserves comma-formatted revenue/negative subjects AND Web Hub Bridge supports full LINE Bot linking & schedules", async () => {
  const DB = createTestD1();
  const SYNC_SECRET = "sync-secret-scan-line-2026";
  const env = {
    DB,
    JWT_SECRET,
    VPS_R2_UPLOAD_SECRET: VPS_SECRET,
    DMX_SYNC_SECRET: SYNC_SECRET,
    DMX_ADMIN_INIT_PASS: "Admin#2026",
  };
  const admin = (await loginAs(env, "duongnt", "Admin#2026")).data;
  const storesRes = await (
    await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/stores", {
        headers: { Authorization: `Bearer ${admin.access_token}` },
      }),
      env,
      {}
    )
  ).json();
  const storeId = storesRes.sieuThi[0].id;
  const todayVN = new Date(Date.now() + 7 * 3600_000).toISOString().slice(0, 10);

  // 1. Tạo phiên quét VPS & hoàn tất với số liệu có dấu phẩy hàng nghìn, %, số âm
  const createScan = await (
    await worker.fetch(
      new Request("https://dmx-line-bot.example/api/dmx/web-hub/bridge", {
        method: "POST",
        headers: { Authorization: `Bearer ${SYNC_SECRET}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          action: "vps_scan_create",
          tenant_id: "duongnt",
          is_super_admin: true,
          store_id: storeId,
          ngay: todayVN,
          che_do: "realtime",
          fallback_api_keys: ["AIzaSyTestKeyLongEnough1234567890"],
        }),
      }),
      env,
      {}
    )
  ).json();
  assert.equal(createScan.ok, true);

  const completeScan = await worker.fetch(
    new Request("https://dmx-line-bot.example/api/vps/scan-jobs/complete", {
      method: "POST",
      headers: { Authorization: `Bearer ${VPS_SECRET}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        id: createScan.job_id,
        status: "done",
        tom_tat: "OK",
        ket_qua: {
          luyKe: {
            doanhThu: {
              doanhThuThuc: "5,420",
              duKienQuyDoi: "16,106",
              phanTramHTQuyDoi: "140.3%",
              tangGiamCungKy: "+4.9%",
              tb3Thang: "7,784",
            },
            nganhHang: [
              { ten: "+ ⭐ T12 - Điện thoại OPPO (DT)", loai: "DT", thucHien: "136.55", target: "246.86", phanTramDuKien: "93.5%" },
            ],
          },
          realtime: {
            doanhThu: { doanhThuQuyDoi: "1,250", targetQuyDoi: "944" },
            nganhHang: [
              { ten: "T12 - Điện tử", loai: "DT", thucHien: "0.94", target: "5.93", phanTramHT: "-15.8%" },
            ],
          },
        },
      }),
    }),
    env,
    {}
  );
  assert.equal(completeScan.status, 200);

  const dayRow = await DB.prepare("SELECT du_lieu FROM dmx_du_lieu_ngay WHERE sieu_thi_id = ? AND ngay = ? LIMIT 1")
    .bind(storeId, todayVN)
    .first();
  const dl = JSON.parse(dayRow.du_lieu);
  assert.equal(dl.doanhThu.doanhThuThuc, 5420);
  assert.equal(dl.doanhThu.duKienQuyDoi, 16106);
  assert.equal(dl.doanhThu.phanTramHTQuyDoi, 140.3);
  assert.equal(dl.doanhThu.tangGiamCungKy, 4.9);
  assert.equal(dl.doanhThu.tb3Thang, 7784);
  assert.equal(dl.doanhThuRealtime.doanhThuQuyDoi, 1250);
  assert.equal(dl.danhSachThiDua[0].tenNganhHang, "T12 - Điện thoại OPPO");
  assert.equal(dl.danhSachThiDua[0].phanTramDuBaoGoc, 93.5);
  assert.equal(dl.danhSachThiDuaRealtime[0].thucHien, -0.94);
  assert.equal(dl.danhSachThiDuaRealtime[0].phanTramHTGoc, -15.8);

  // 2. Web Hub Bridge LINE Bot: link_account (/lienket 6 số), group_code (/gannhom 6 số), save_schedule (anh & text), reminder, unlink
  const bridge = async (payload) =>
    (
      await worker.fetch(
        new Request("https://dmx-line-bot.example/api/dmx/web-hub/bridge", {
          method: "POST",
          headers: { Authorization: `Bearer ${SYNC_SECRET}`, "Content-Type": "application/json" },
          body: JSON.stringify({ tenant_id: "duongnt", is_super_admin: true, store_id: storeId, ...payload }),
        }),
        env,
        {}
      )
    ).json();

  const cfg0 = await bridge({ action: "line_config" });
  assert.equal(cfg0.ok, true);
  assert.equal(cfg0.da_lien_ket_line, false);

  // Giả lập Bot OA vừa cấp mã /lienket = "654321" cho tài khoản LINE U_WEB_ADMIN_123456
  const hashBuf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode("654321"));
  const hashHex = Array.from(new Uint8Array(hashBuf), (b) => b.toString(16).padStart(2, "0")).join("");
  const expIso = new Date(Date.now() + 10 * 60_000).toISOString();
  const nowIso = new Date().toISOString();
  await DB.prepare("INSERT INTO dmx_line_ma_lien_ket (ma_hash, line_user_id, het_han, ngay_tao) VALUES (?, ?, ?, ?)")
    .bind(hashHex, "U_WEB_ADMIN_123456", expIso, nowIso)
    .run();

  const linked = await bridge({ action: "line_link", ma: "654321" });
  assert.equal(linked.ok, true);

  const otpRes = await bridge({ action: "line_group_code" });
  assert.equal(otpRes.ok, true);
  assert.match(otpRes.otp, /^\d{6}$/);

  // Giả lập đã có nhóm VPS gắn xong
  await DB.prepare("INSERT INTO dmx_line_nhom (line_group_id, nguoi_dung_id, ten_nhom, dang_hoat_dong, ngay_tao, ngay_cap_nhat) VALUES (?, ?, ?, 1, ?, ?)")
    .bind("c_web_vps_group_1", admin.user_id, "Nhóm ĐMX Web Test", nowIso, nowIso)
    .run();

  const saveSched = await bridge({
    action: "line_save_schedule",
    line_group_id: "c_web_vps_group_1",
    gio: "08:30",
    cac_thu: [1, 2, 3, 4, 5, 6, 7],
    cac_noi_dung: ["luyke_du_kien", "doanhthu_thidua_realtime"],
    kieu_gui: "anh",
  });
  assert.equal(saveSched.ok, true);

  const cfg1 = await bridge({ action: "line_config" });
  assert.equal(cfg1.da_lien_ket_line, true);
  assert.equal(cfg1.groups.length, 1);
  assert.equal(cfg1.schedules.length, 1);

  const unlinked = await bridge({ action: "line_unlink" });
  assert.equal(unlinked.ok, true);
  const cfg2 = await bridge({ action: "line_config" });
  assert.equal(cfg2.da_lien_ket_line, false);
});

test("Feedback API (/api/dmx/feedback & web-hub bridge): any user can submit text+image; strictly only duongnt can view/read/delete; public /r2/img/feedback is blocked", async () => {
  const DB = createTestD1();
  const r2Store = new Map();
  const R2_IMAGES = {
    async put(key, bytes, opts) {
      r2Store.set(key, { bytes: new Uint8Array(bytes), contentType: opts?.httpMetadata?.contentType || "image/png" });
    },
    async get(key) {
      const it = r2Store.get(key);
      if (!it) return null;
      return {
        body: it.bytes,
        size: it.bytes.byteLength,
        httpEtag: `"${key}"`,
        writeHttpMetadata(h) {
          h.set("Content-Type", it.contentType);
        },
      };
    },
    async delete(key) {
      r2Store.delete(key);
    },
  };
  const env = {
    DB,
    R2_IMAGES,
    JWT_SECRET,
    VPS_R2_UPLOAD_SECRET: VPS_SECRET,
    DMX_SYNC_SECRET: "sync-secret-feedback-2026",
    DMX_ADMIN_INIT_PASS: "Admin#2026",
  };
  const callWorker = (req) => worker.fetch(req, env, {});
  const root = (await loginAs(env, "duongnt", "Admin#2026")).data;

  // Create a regular admin user (not duongnt) to ensure even other admins are blocked from viewing feedback
  const createRes = await callWorker(
    new Request("https://worker.test/api/dmx/admin/users", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${root.access_token}`,
      },
      body: JSON.stringify({
        ten_dang_nhap: "sieuthi_fb",
        mat_khau: "Pass#2026",
        la_admin: true,
        cho_dung_bot: true,
        cho_dung_web: true,
      }),
    })
  );
  assert.equal(createRes.status, 201);
  const otherUser = (await loginAs(env, "sieuthi_fb", "Pass#2026")).data;

  // Valid minimal PNG (20 bytes)
  const pngBytes = new Uint8Array([
    0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a,
    0x00, 0x00, 0x00, 0x0d, 0x49, 0x48, 0x44, 0x52,
    0x00, 0x00, 0x00, 0x01,
  ]);
  const pngBase64 = Buffer.from(pngBytes).toString("base64");

  // 1. Non-duongnt user submits feedback with text + PNG image
  const submitRes = await callWorker(
    new Request("https://worker.test/api/dmx/feedback", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${otherUser.access_token}`,
      },
      body: JSON.stringify({
        noi_dung: "Đề xuất thêm nút xuất nhanh",
        anh_base64: `data:image/png;base64,${pngBase64}`,
        sieu_thi_ten: "ĐMX 275",
      }),
    })
  );
  assert.equal(submitRes.status, 201);
  const submitData = await submitRes.json();
  assert.equal(submitData.ok, true);
  assert.equal(submitData.has_image, true);
  assert.ok(r2Store.has(`feedback/${submitData.id}.png`));

  // 2. Public /r2/img/feedback/... MUST be blocked (400)
  const publicImgRes = await callWorker(
    new Request(`https://worker.test/r2/img/feedback/${submitData.id}.png`, { method: "GET" })
  );
  assert.equal(publicImgRes.status, 400);

  // 3. Non-duongnt user (even la_admin=true) CANNOT list, view image, mark read, or delete feedback (403)
  for (const [m, p] of [
    ["GET", "/api/dmx/feedback"],
    ["GET", `/api/dmx/feedback/image?id=${submitData.id}`],
    ["PATCH", "/api/dmx/feedback"],
    ["DELETE", `/api/dmx/feedback?id=${submitData.id}`],
  ]) {
    const r = await callWorker(
      new Request(`https://worker.test${p}`, {
        method: m,
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${otherUser.access_token}`,
        },
        body: m === "PATCH" ? JSON.stringify({ id: submitData.id }) : undefined,
      })
    );
    assert.equal(r.status, 403, `${m} ${p} should be 403 for non-duongnt`);
  }

  // 4. duongnt CAN list, view image, mark read, and delete feedback
  const listRes = await callWorker(
    new Request("https://worker.test/api/dmx/feedback", {
      method: "GET",
      headers: { Authorization: `Bearer ${root.access_token}` },
    })
  );
  assert.equal(listRes.status, 200);
  const listData = await listRes.json();
  assert.equal(listData.items.length, 1);
  assert.equal(listData.unread_count, 1);
  assert.equal(listData.items[0].username, "sieuthi_fb");
  assert.equal(listData.items[0].noi_dung, "Đề xuất thêm nút xuất nhanh");
  assert.equal(listData.items[0].has_image, true);

  const imgRes = await callWorker(
    new Request(`https://worker.test/api/dmx/feedback/image?id=${submitData.id}`, {
      method: "GET",
      headers: { Authorization: `Bearer ${root.access_token}` },
    })
  );
  assert.equal(imgRes.status, 200);
  assert.equal(imgRes.headers.get("Content-Type"), "image/png");

  const patchRes = await callWorker(
    new Request("https://worker.test/api/dmx/feedback", {
      method: "PATCH",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${root.access_token}`,
      },
      body: JSON.stringify({ id: submitData.id }),
    })
  );
  assert.equal(patchRes.status, 200);

  const delRes = await callWorker(
    new Request(`https://worker.test/api/dmx/feedback?id=${submitData.id}`, {
      method: "DELETE",
      headers: { Authorization: `Bearer ${root.access_token}` },
    })
  );
  assert.equal(delRes.status, 200);
  assert.equal(r2Store.has(`feedback/${submitData.id}.png`), false);
});

test("App Release R2 auto-upload (/api/dmx/app-release/*): uploads IPA to R2, auto-deletes old IPA on R2, returns signed download URL", async () => {
  const DB = createTestD1();
  const r2Store = new Map();
  const R2_IMAGES = {
    async put(key, bytes, opts) {
      r2Store.set(key, { bytes: new Uint8Array(bytes), opts });
    },
    async get(key) {
      const it = r2Store.get(key);
      if (!it) return null;
      return {
        body: it.bytes,
        size: it.bytes.byteLength,
        writeHttpMetadata() {},
      };
    },
    async list({ prefix }) {
      const objects = [];
      for (const key of r2Store.keys()) {
        if (!prefix || key.startsWith(prefix)) objects.push({ key });
      }
      return { objects, truncated: false };
    },
    async delete(key) {
      r2Store.delete(key);
    },
  };
  const SYNC_SECRET = "sync-secret-release-2026";
  const env = {
    DB,
    R2_IMAGES,
    JWT_SECRET,
    VPS_R2_UPLOAD_SECRET: VPS_SECRET,
    DMX_SYNC_SECRET: SYNC_SECRET,
    DMX_ADMIN_INIT_PASS: "Admin#2026",
  };
  const callWorker = (req) => worker.fetch(req, env, {});
  const root = (await loginAs(env, "duongnt", "Admin#2026")).data;

  // Fake valid ZIP/IPA header (PK\x03\x04 + 120 bytes)
  const makeIpa = (tagByte) => {
    const buf = new Uint8Array(128);
    buf[0] = 0x50;
    buf[1] = 0x4b;
    buf[2] = 0x03;
    buf[3] = 0x04;
    buf[4] = tagByte;
    return buf;
  };

  // Unauthorized upload rejected (401)
  const badAuth = await callWorker(
    new Request("https://worker.test/api/dmx/app-release/upload", {
      method: "POST",
      headers: {
        "X-DMX-Sync-Secret": "wrong",
        "X-DMX-App-Version": "2.2.70",
        "X-DMX-Build-Number": "400",
      },
      body: makeIpa(1),
    })
  );
  assert.equal(badAuth.status, 401);

  // Upload build 400
  const up1 = await callWorker(
    new Request("https://worker.test/api/dmx/app-release/upload", {
      method: "POST",
      headers: {
        "X-DMX-Sync-Secret": SYNC_SECRET,
        "Content-Type": "application/octet-stream",
        "X-DMX-Platform": "ios",
        "X-DMX-App-Version": "2.2.70",
        "X-DMX-Build-Number": "400",
        "X-DMX-Tag-Name": "v2.2.70",
        "X-DMX-Filename": "TongHopDMX-v2.2.70.ipa",
      },
      body: makeIpa(1),
    })
  );
  assert.equal(up1.status, 201);
  const up1Json = await up1.json();
  assert.equal(up1Json.ipa_r2_key, "app-releases/ios/b400-TongHopDMX-v2.2.70.ipa");
  assert.equal(r2Store.size, 1);

  // Upload build 401 -> MUST automatically delete build 400 from R2!
  const up2 = await callWorker(
    new Request("https://worker.test/api/dmx/app-release/upload", {
      method: "POST",
      headers: {
        "X-DMX-Sync-Secret": SYNC_SECRET,
        "Content-Type": "application/octet-stream",
        "X-DMX-Platform": "ios",
        "X-DMX-App-Version": "2.2.71",
        "X-DMX-Build-Number": "401",
        "X-DMX-Tag-Name": "v2.2.71",
        "X-DMX-Filename": "TongHopDMX-v2.2.71.ipa",
        "X-DMX-Release-Notes": encodeURIComponent("Sửa lỗi và tối ưu"),
      },
      body: makeIpa(2),
    })
  );
  assert.equal(up2.status, 201);
  const up2Json = await up2.json();
  assert.equal(up2Json.ipa_r2_key, "app-releases/ios/b401-TongHopDMX-v2.2.71.ipa");
  assert.deepEqual(up2Json.deleted_old_keys, ["app-releases/ios/b400-TongHopDMX-v2.2.70.ipa"]);
  assert.equal(r2Store.has("app-releases/ios/b400-TongHopDMX-v2.2.70.ipa"), false);
  assert.equal(r2Store.has("app-releases/ios/b401-TongHopDMX-v2.2.71.ipa"), true);
  assert.equal(r2Store.size, 1);

  // Authenticated App checks latest release -> gets signed download URL
  const latestRes = await callWorker(
    new Request("https://worker.test/api/dmx/app-release/latest?platform=ios", {
      method: "GET",
      headers: { Authorization: `Bearer ${root.access_token}` },
    })
  );
  assert.equal(latestRes.status, 200);
  const latestJson = await latestRes.json();
  assert.equal(latestJson.release.app_version, "2.2.71");
  assert.equal(latestJson.release.build_number, 401);
  assert.equal(latestJson.release.release_notes, "Sửa lỗi và tối ưu");
  assert.ok(latestJson.release.download_url.includes("/api/dmx/app-release/download?"));

  // Tampered signature rejected (403)
  const badSigRes = await callWorker(
    new Request(latestJson.release.download_url.replace(/sig=[0-9a-f]+/, "sig=0000"), { method: "GET" })
  );
  assert.equal(badSigRes.status, 403);

  // Valid signed URL streams exact IPA bytes from R2
  const dlRes = await callWorker(new Request(latestJson.release.download_url, { method: "GET" }));
  assert.equal(dlRes.status, 200);
  assert.equal(dlRes.headers.get("Content-Disposition"), 'attachment; filename="TongHopDMX-v2.2.71.ipa"');
  const dlBytes = new Uint8Array(await dlRes.arrayBuffer());
  assert.equal(dlBytes.byteLength, 128);
  assert.equal(dlBytes[4], 2);
});

test("Security regression: FB webhook isolates page secrets per entry, scan-jobs rejects non-images/oversized, collectSystemGeminiKeys excludes non-admin keys, and cho_dung_web revocation sets is_active=false", async () => {
  const DB = createTestD1();
  const r2Store = new Map();
  const R2_IMAGES = {
    async put(key, bytes, opts) { r2Store.set(key, { bytes: new Uint8Array(bytes), opts }); },
    async get(key) {
      const it = r2Store.get(key);
      return it ? { body: it.bytes, size: it.bytes.byteLength, writeHttpMetadata() {} } : null;
    },
    async list({ prefix }) {
      const objects = [];
      for (const key of r2Store.keys()) if (!prefix || key.startsWith(prefix)) objects.push({ key });
      return { objects, truncated: false };
    },
    async delete(key) { r2Store.delete(key); },
  };
  const env = {
    DB,
    R2_IMAGES,
    JWT_SECRET,
    VPS_R2_UPLOAD_SECRET: VPS_SECRET,
    DMX_SYNC_SECRET: "sync-secret-security-reg-2026",
    DMX_ADMIN_INIT_PASS: "Admin#2026",
  };
  const callWorker = (req) => worker.fetch(req, env, {});

  // 1. Seed root admin + tenant A (non-admin) + tenant B (non-admin)
  const root = (await loginAs(env, "duongnt", "Admin#2026")).data;
  const createUser = async (username, password) => {
    const res = await callWorker(
      new Request("https://worker.test/api/dmx/admin/users", {
        method: "POST",
        headers: { Authorization: `Bearer ${root.access_token}`, "Content-Type": "application/json" },
        body: JSON.stringify({ ten_dang_nhap: username, mat_khau: password, la_admin: false, cho_dung_web: true }),
      })
    );
    assert.equal(res.status, 201);
    return (await loginAs(env, username, password)).data;
  };

  const userA = await createUser("tenant_sec_a", "PassA#2026");
  const userB = await createUser("tenant_sec_b", "PassB#2026");

  // 2. Cross-tenant FB webhook signature confusion: Page A signed with Secret A + forged Page B entry -> Page B MUST NOT be processed
  const savePage = async (token, pageId, appSecret, pageToken) => {
    const r = await callWorker(
      new Request("https://worker.test/api/dmx/fb-messenger/pages", {
        method: "POST",
        headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          page_id: pageId,
          ten_fanpage: `Page ${pageId}`,
          page_access_token: pageToken,
          app_secret: appSecret,
          bat_ai: true,
        }),
      })
    );
    assert.equal(r.status, 200);
  };
  await savePage(userA.access_token, "111111111", "secret_page_A_only", "EAAPAGEA_TOKEN");
  await savePage(userB.access_token, "222222222", "secret_page_B_only", "EAAPAGEB_TOKEN");

  const mixedPayload = JSON.stringify({
    object: "page",
    entry: [
      {
        id: "111111111",
        messaging: [{ sender: { id: "PSID_A" }, recipient: { id: "111111111" }, timestamp: Date.now(), message: { mid: "m_a", text: "Hi A" } }],
      },
      {
        id: "222222222",
        messaging: [{ sender: { id: "PSID_B_FORGED" }, recipient: { id: "222222222" }, timestamp: Date.now(), message: { mid: "m_b", text: "Forged B" } }],
      },
    ],
  });
  const sigKey = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode("secret_page_A_only"),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"]
  );
  const sigBuf = await crypto.subtle.sign("HMAC", sigKey, new TextEncoder().encode(mixedPayload));
  const sigHex = "sha256=" + Array.from(new Uint8Array(sigBuf)).map((b) => b.toString(16).padStart(2, "0")).join("");

  const sentToPages = [];
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async (input, init = {}) => {
    const u = String(input);
    if (u.includes("graph.facebook.com")) {
      sentToPages.push({ url: u, body: String(init.body || "") });
      return Response.json({ message_id: "ok" });
    }
    if (u.includes("generativelanguage.googleapis.com")) {
      return Response.json({ candidates: [{ content: { parts: [{ text: "Chào anh/chị!" }] } }] });
    }
    return Response.json({ ok: true });
  };
  try {
    const waitPromises = [];
    const whRes = await worker.fetch(
      new Request("https://worker.test/fb/webhook", {
        method: "POST",
        headers: { "x-hub-signature-256": sigHex, "Content-Type": "application/json" },
        body: mixedPayload,
      }),
      env,
      { waitUntil: (p) => waitPromises.push(p) }
    );
    assert.equal(whRes.status, 200);
    await Promise.all(waitPromises);
    // Page B must NEVER have a thread created or a reply sent
    const threadB = await DB.prepare("SELECT * FROM dmx_fb_messenger_threads WHERE page_id = '222222222'").first();
    assert.equal(threadB, null, "Forged cross-tenant FB entry for Page B must be dropped");
    assert.equal(sentToPages.some((x) => x.body.includes("PSID_B_FORGED")), false);
  } finally {
    globalThis.fetch = oldFetch;
  }

  // Malformed signature rejected immediately (401)
  const badFmtRes = await callWorker(
    new Request("https://worker.test/fb/webhook", {
      method: "POST",
      headers: { "x-hub-signature-256": "not-a-sha256" },
      body: mixedPayload,
    })
  );
  assert.equal(badFmtRes.status, 401);

  // 3. Scan-job upload rejects non-image payload (415) & idx >= 25 (400) & cross-tenant store_id (403)
  const storeA = await DB.prepare("SELECT id FROM dmx_sieu_thi WHERE nguoi_dung_id = ? LIMIT 1").bind(userA.user_id).first();
  const storeB = await DB.prepare("SELECT id FROM dmx_sieu_thi WHERE nguoi_dung_id = ? LIMIT 1").bind(userB.user_id).first();

  const crossStoreJob = await callWorker(
    new Request("https://worker.test/api/dmx/scan-jobs", {
      method: "POST",
      headers: { Authorization: `Bearer ${userA.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ sieu_thi_id: storeB.id, ngay: "2026-12-27", api_keys: ["AIzaSyUserATestKey1234567890"] }),
    })
  );
  assert.equal(crossStoreJob.status, 403);

  const okJobRes = await callWorker(
    new Request("https://worker.test/api/dmx/scan-jobs", {
      method: "POST",
      headers: { Authorization: `Bearer ${userA.access_token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ sieu_thi_id: storeA.id, ngay: "2026-12-27", api_keys: ["AIzaSyUserATestKey1234567890"] }),
    })
  );
  assert.equal(okJobRes.status, 200);
  const { id: scanJobId } = await okJobRes.json();

  const nonImgRes = await callWorker(
    new Request(`https://worker.test/api/dmx/scan-jobs/upload-image?job_id=${scanJobId}&idx=0`, {
      method: "POST",
      headers: { Authorization: `Bearer ${userA.access_token}`, "Content-Type": "image/jpeg" },
      body: "<svg onload=alert(1)></svg>",
    })
  );
  assert.equal(nonImgRes.status, 415);

  const tooManyRes = await callWorker(
    new Request(`https://worker.test/api/dmx/scan-jobs/upload-image?job_id=${scanJobId}&idx=25`, {
      method: "POST",
      headers: { Authorization: `Bearer ${userA.access_token}`, "Content-Type": "image/jpeg" },
      body: new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10]),
    })
  );
  assert.equal(tooManyRes.status, 400);

  // 4. collectSystemGeminiKeys must NOT harvest non-admin tenant A's personal Gemini API key into morning_briefing
  await DB.prepare("UPDATE dmx_sieu_thi SET cai_dat = ? WHERE id = ?")
    .bind(JSON.stringify({ geminiApiKey: "AIzaSyTenantAPrivatePersonalKey9999" }), storeA.id)
    .run();
  await callWorker(
    new Request("https://worker.test/api/dmx/morning-briefing/generate", {
      method: "POST",
      headers: { Authorization: `Bearer ${root.access_token}` },
    })
  );
  const mbJob = await DB.prepare("SELECT api_keys_json FROM dmx_ai_report_jobs WHERE loai = 'morning_briefing' ORDER BY ngay_tao DESC LIMIT 1").first();
  assert.equal(String(mbJob?.api_keys_json || "").includes("AIzaSyTenantAPrivatePersonalKey9999"), false);

  // 5. Bridge admin_users update_permissions disabling cho_dung_web sends is_active: false to provision-owner
  let provisionPayload = null;
  globalThis.fetch = async (input, init = {}) => {
    if (String(input).includes("/api/sync/provision-owner")) {
      provisionPayload = JSON.parse(String(init.body || "{}"));
      return Response.json({ ok: true });
    }
    return Response.json({ ok: true });
  };
  try {
    const revRes = await callWorker(
      new Request("https://worker.test/api/dmx/web-hub/bridge", {
        method: "POST",
        headers: { Authorization: `Bearer ${env.DMX_SYNC_SECRET}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          action: "admin_users",
          tenant_id: "duongnt",
          is_super_admin: true,
          sub_action: "update_permissions",
          user_id: userA.user_id,
          cho_dung_web: false,
        }),
      })
    );
    assert.equal(revRes.status, 200);
    assert.equal(provisionPayload?.is_active, false, "Revoking cho_dung_web must deactivate Web 275 owner account");
  } finally {
    globalThis.fetch = oldFetch;
  }
});




