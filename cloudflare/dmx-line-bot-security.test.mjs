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
