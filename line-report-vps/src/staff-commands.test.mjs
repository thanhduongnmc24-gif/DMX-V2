import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtemp, readFile, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

import {
  DEFAULT_ALLOWED_STAFF_COMMANDS,
  formatInvalidCommandMessage,
  formatNoPermissionMessage,
  formatPersonalRevenueText,
  getAllowedStaffCommands,
  isArgForbiddenForEmployee,
  matchEmployeeForSender,
  parseStaffCommand,
} from "./staff-commands.mjs";

const srcDir = dirname(fileURLToPath(import.meta.url));

test("matchEmployeeForSender matches by exact LINE MID first, then display/override name, and rejects unlinked or duplicate configs", () => {
  const staff = [
    { maNV: "24939", hoTen: "Phan Hoàng Sơn", taiKhoanLine: "u11111111111111111111111111111111" },
    { maNV: "116719", hoTen: "Đinh Thị Quỳnh Nga", taiKhoanLine: "Quỳnh Nga ĐMX" },
    { maNV: "30001", hoTen: "Trùng A", taiKhoanLine: "Nam DMX" },
    { maNV: "30002", hoTen: "Trùng B", taiKhoanLine: "nam dmx" },
    { maNV: "40001", hoTen: "Chưa Gắn", taiKhoanLine: "" },
  ];

  // 1. Exact LINE MID match
  const r1 = matchEmployeeForSender({
    senderMid: "u11111111111111111111111111111111",
    senderNames: ["Tên Bất Kỳ"],
    danhSachNhanVien: staff,
  });
  assert.equal(r1.status, "matched");
  assert.equal(r1.matchedBy, "mid");
  assert.equal(r1.employee.maNV, "24939");

  // 2. Display name match (diacritic-insensitive)
  const r2 = matchEmployeeForSender({
    senderMid: "u22222222222222222222222222222222",
    senderNames: ["Quynh Nga DMX"],
    danhSachNhanVien: staff,
  });
  assert.equal(r2.status, "matched");
  assert.equal(r2.matchedBy, "name");
  assert.equal(r2.employee.maNV, "116719");

  // 3. Ambiguous duplicate config -> rejected
  const r3 = matchEmployeeForSender({
    senderMid: "u33333333333333333333333333333333",
    senderNames: ["Nam DMX"],
    danhSachNhanVien: staff,
  });
  assert.equal(r3.status, "ambiguous");

  // 4. Unlinked user (even if displayName equals hoTen!) -> MUST stay unlinked
  const r4 = matchEmployeeForSender({
    senderMid: "u44444444444444444444444444444444",
    senderNames: ["Chưa Gắn"],
    danhSachNhanVien: staff,
  });
  assert.equal(r4.status, "unlinked");
});

test("parseStaffCommand, getAllowedStaffCommands, and isArgForbiddenForEmployee enforce command permissions and block cross-staff lookup", () => {
  const emp = { maNV: "24939", hoTen: "Phan Hoàng Sơn" };

  // Group mode ignores plain chat, DM mode classifies plain chat as invalid
  assert.equal(parseStaffCommand("xin chào mọi người"), null);
  assert.deepEqual(parseStaffCommand("xin chào mọi người", { allowNoSlash: true }), {
    kind: "invalid",
    cmd: "xin",
    arg: "xin chào mọi người",
  });
  assert.deepEqual(parseStaffCommand("/lenhkhongtontai"), {
    kind: "invalid",
    cmd: "lenhkhongtontai",
    arg: "/lenhkhongtontai",
  });

  // Known staff commands
  assert.deepEqual(parseStaffCommand("/sk"), {
    kind: "command",
    permKey: "sk",
    scope: "personal",
    reportType: "",
    cmd: "sk",
    arg: "",
  });
  assert.deepEqual(parseStaffCommand("/sk 116719"), {
    kind: "command",
    permKey: "sk",
    scope: "personal",
    reportType: "",
    cmd: "sk",
    arg: "116719",
  });
  assert.deepEqual(parseStaffCommand("/dt"), {
    kind: "command",
    permKey: "dt",
    scope: "personal",
    reportType: "",
    cmd: "dt",
    arg: "",
  });
  assert.deepEqual(parseStaffCommand("/rt"), {
    kind: "command",
    permKey: "rt",
    scope: "personal",
    reportType: "",
    cmd: "rt",
    arg: "",
  });
  assert.deepEqual(parseStaffCommand("/myid"), {
    kind: "command",
    permKey: "myid",
    scope: "personal",
    reportType: "",
    cmd: "myid",
    arg: "",
  });
  assert.deepEqual(parseStaffCommand("tongquan", { allowNoSlash: true }), {
    kind: "command",
    permKey: "tongquan",
    scope: "store",
    reportType: "luyke_du_kien",
    cmd: "tongquan",
    arg: "",
  });
  assert.deepEqual(parseStaffCommand("/gannhom"), {
    kind: "admin_only",
    cmd: "gannhom",
    arg: "",
  });

  // Allowed commands resolution (default vs custom vs empty [])
  assert.deepEqual([...getAllowedStaffCommands(null)], DEFAULT_ALLOWED_STAFF_COMMANDS);
  assert.deepEqual([...getAllowedStaffCommands({ lenhBotNhanVienDuocDung: ["sk", "tongquan", "bogus"] })], ["sk", "tongquan"]);
  assert.deepEqual([...getAllowedStaffCommands({ lenhBotNhanVienDuocDung: [] })], []);

  // Permission & invalid text messages
  const onlySk = new Set(["sk"]);
  assert.match(formatNoPermissionMessage(onlySk), /không có quyền/i);
  assert.match(formatNoPermissionMessage(onlySk), /• sk \(Hồ sơ sức khỏe cá nhân\)/);
  assert.doesNotMatch(formatNoPermissionMessage(onlySk), /• dt \(/);

  assert.match(formatInvalidCommandMessage(onlySk), /Câu lệnh sai/i);
  assert.match(formatInvalidCommandMessage(onlySk), /• sk \(Hồ sơ sức khỏe cá nhân\)/);
  assert.doesNotMatch(formatInvalidCommandMessage(onlySk), /• tongquan \(/);

  assert.equal(isArgForbiddenForEmployee("", emp), false);
  assert.equal(isArgForbiddenForEmployee("24939", emp), false);
  assert.equal(isArgForbiddenForEmployee("Phan Hoang Son", emp), false);
  assert.equal(isArgForbiddenForEmployee("116719", emp), true);
  assert.equal(isArgForbiddenForEmployee("Đinh Thị Quỳnh Nga", emp), true);
});

test("formatPersonalRevenueText includes ONLY the matched employee's stats and never leaks other staff", () => {
  const dataset = {
    ngay: "2026-12-14",
    tenSieuThi: "ĐMX 275",
    duLieu: {
      doanhThuNhanVien: [
        { maNV: "24939", hoTen: "Phan Hoàng Sơn", doanhThuQD: 185.5, target: 200, soLuong: 22, phanTramTraGop: 34.5 },
        { maNV: "116719", hoTen: "Đinh Thị Quỳnh Nga", doanhThuQD: 499.9, target: 300, soLuong: 55, phanTramTraGop: 41.2 },
      ],
      doanhThuNhanVienRealtime: [
        { maNV: "24939", hoTen: "Phan Hoàng Sơn", doanhThuQD: 12.4, target: 15, soLuong: 3 },
        { maNV: "116719", hoTen: "Đinh Thị Quỳnh Nga", doanhThuQD: 88.8, target: 20, soLuong: 9 },
      ],
    },
  };

  const out = formatPersonalRevenueText(dataset, { maNV: "24939", hoTen: "Phan Hoàng Sơn" });
  assert.match(out, /Phan Hoàng Sơn \(24939\)/);
  assert.match(out, /185,5/);
  assert.match(out, /12,4/);
  assert.doesNotMatch(out, /116719/);
  assert.doesNotMatch(out, /Quỳnh Nga/);
  assert.doesNotMatch(out, /499,9/);
  assert.doesNotMatch(out, /88,8/);
});

test("end-to-end scheduler.mjs isolates personal commands per sender via private DM and blocks cross-staff lookup", async () => {
  const folder = await mkdtemp(join(tmpdir(), "dmx-staff-cmd-"));
  try {
    for (const file of ["scheduler.mjs", "mentions.mjs", "state-store.mjs", "staff-commands.mjs"]) {
      const content = await readFile(join(srcDir, file), "utf8");
      await writeFile(join(folder, file), content);
    }

    // Mock renderer.mjs (không cần @resvg/resvg-js trong môi trường test nhẹ)
    await writeFile(join(folder, "renderer.mjs"), `
      export const CORE_REPORT_TYPES = ["luyke_du_kien"];
      export function listEmployeeHealthTypes() { return []; }
      export function normalizeReportType(t) { return String(t || "").toLowerCase(); }
      export function mergeMonthDataset(days, store) {
        return {
          empty: false,
          ngay: days[0]?.ngay || "2026-12-14",
          tenSieuThi: store?.ten_sieu_thi || "ĐMX 275",
          caiDat: store?.cai_dat || {},
          duLieu: days[0]?.du_lieu || {},
        };
      }
      export async function renderReportJpeg(type) {
        return { reportType: type, date: "2026-12-14", buffer: Buffer.from("FAKE_JPG_" + type), text: type };
      }
    `);

    const now = Date.now();
    const stateFile = join(folder, "state.json");
    await writeFile(
      stateFile,
      JSON.stringify({
        groupBinders: {
          "c-store275": { binderMid: "ua0000000000000000000000000000001", binderName: "Quản Lý", groupName: "ĐMX 275" },
        },
        groupLastSeen: {},
        groupCommandLastSeen: {
          "c-store275": { createdTime: now - 60_000, messageId: "m0" },
        },
        trackedMentions: [],
      })
    );

    await writeFile(join(folder, "api.mjs"), `
      export function isVpsR2UploadConfigured() { return false; }
      export async function uploadRenderedImageToR2() { return { ok: false, skipped: true }; }
      export async function vpsFetchSchedulesAndReminders() {
        return {
          schedules: [],
          reminders: [],
          groups: [{ line_group_id: "c-store275", nguoi_dung_id: "uid-1", sieu_thi_id: "sid-1", ten_nhom: "ĐMX 275" }],
        };
      }
      export async function vpsCheckScheduleActive() { return false; }
      export async function vpsMarkScheduleSent() {}
      export async function vpsBindGroup() { throw new Error("Unexpected"); }
      export async function vpsCheckSentImage() { return null; }
      export async function vpsMarkSentImage() {}
      export async function vpsFetchSyncCandidates() { return []; }
      export async function vpsLoadStoreDataset() {
        return {
          store: {
            id: "sid-1",
            ten_sieu_thi: "ĐMX 275",
            cai_dat: {
              danhSachNhanVien: [
                { maNV: "24939", hoTen: "Phan Hoàng Sơn", taiKhoanLine: "ub0000000000000000000000000000002" },
                { maNV: "116719", hoTen: "Đinh Thị Quỳnh Nga", taiKhoanLine: "Quỳnh Nga ĐMX" },
              ],
            },
          },
          days: [{
            ngay: "2026-12-14",
            du_lieu: {
              doanhThuNhanVien: [
                { maNV: "24939", hoTen: "Phan Hoàng Sơn", doanhThuQD: 185.5, target: 200, soLuong: 22 },
                { maNV: "116719", hoTen: "Đinh Thị Quỳnh Nga", doanhThuQD: 499.9, target: 300, soLuong: 55 },
              ],
              doanhThuNhanVienRealtime: [
                { maNV: "24939", hoTen: "Phan Hoàng Sơn", doanhThuQD: 12.4, target: 15, soLuong: 3 },
              ],
            },
          }],
        };
      }
    `);

    await writeFile(join(folder, "client.mjs"), `
      import { appendFileSync } from "node:fs";
      const sentTexts = [];
      const sentImages = [];
      process.on("exit", () => appendFileSync(process.env.DMX_TEST_OUT, JSON.stringify({ sentTexts, sentImages }) + "\\n"));
      const now = ${now};
      export async function createLineClient() {
        const chat = {
          mid: "c-store275",
          name: "ĐMX 275",
          raw: {
            extra: {
              groupExtra: {
                memberMids: {
                  u_bot: 1,
                  ua0000000000000000000000000000001: 1,
                  ub0000000000000000000000000000002: 1,
                  uc0000000000000000000000000000003: 1,
                },
              },
            },
          },
          fetchMessages: async () => [
            // 1. Sơn gõ /dt -> nhận riêng số liệu của Sơn
            { id: "m1", text: "/dt", from: { id: "ub0000000000000000000000000000002" }, raw: { id: "m1", from: "ub0000000000000000000000000000002", createdTime: now - 40_000 } },
            // 2. Sơn cố tình gõ /sk 116719 (mã của Nga) -> BỊ CHẶN!
            { id: "m2", text: "/sk 116719", from: { id: "ub0000000000000000000000000000002" }, raw: { id: "m2", from: "ub0000000000000000000000000000002", createdTime: now - 30_000 } },
            // 3. Sơn gõ /sk -> nhận riêng ảnh sk_24939.jpg
            { id: "m3", text: "/sk", from: { id: "ub0000000000000000000000000000002" }, raw: { id: "m3", from: "ub0000000000000000000000000000002", createdTime: now - 20_000 } },
            // 4. Người chưa gắn ID LINE gõ /dt -> bị từ chối và báo LINE ID để gửi quản lý
            { id: "m4", text: "/dt", from: { id: "uc0000000000000000000000000000003" }, raw: { id: "m4", from: "uc0000000000000000000000000000003", createdTime: now - 10_000 } },
          ],
        };
        return {
          base: {
            profile: { mid: "u_bot" },
            talk: {
              getAllChatMids: async () => ({ invitedChatMids: [] }),
              getContacts: async () => [
                { mid: "ua0000000000000000000000000000001", displayName: "Quản Lý" },
                { mid: "ub0000000000000000000000000000002", displayName: "Sơn LINE" },
                { mid: "uc0000000000000000000000000000003", displayName: "Người Lạ" },
              ],
              sendMessage: async (input) => { sentTexts.push(input); return {}; },
            },
            obs: {
              uploadMediaByE2EE: async (input) => { sentImages.push({ to: input.to, filename: input.filename }); return {}; },
            },
          },
          client: { fetchJoinedChats: async () => [chat] },
        };
      }
    `);

    const output = join(folder, "result.jsonl");
    const run = spawnSync(process.execPath, [join(folder, "scheduler.mjs"), "--once"], {
      encoding: "utf8",
      env: { ...process.env, DMX_TEST_OUT: output, DMX_STATE_PATH: stateFile },
      timeout: 10_000,
    });
    assert.equal(run.status, 0, run.stderr);

    const res = JSON.parse((await readFile(output, "utf8")).trim());
    // Không gửi bất kỳ số liệu nào ra nhóm công khai c-store275
    assert.equal(res.sentTexts.some((m) => m.to === "c-store275"), false);
    assert.equal(res.sentImages.some((m) => m.to === "c-store275"), false);

    // 1. Sơn nhận kết quả /dt của riêng mình
    const sonMsgs = res.sentTexts.filter((m) => m.to === "ub0000000000000000000000000000002");
    assert.equal(sonMsgs.length, 3);
    assert.match(sonMsgs[0].text, /Phan Hoàng Sơn \(24939\)/);
    assert.match(sonMsgs[0].text, /185,5/);
    assert.doesNotMatch(sonMsgs[0].text, /Quỳnh Nga/);

    // 2. Sơn cố tra cứu 116719 bị chặn
    assert.match(sonMsgs[1].text, /chỉ được xem kết quả của chính mình/i);

    // 3. Sơn nhận đúng ảnh sk_24939.jpg
    assert.equal(res.sentImages.length, 1);
    assert.equal(res.sentImages[0].to, "ub0000000000000000000000000000002");
    assert.equal(res.sentImages[0].filename, "sk_24939.jpg");

    // 4. Người chưa gắn bị từ chối và nhận mã LINE ID
    const strangerMsgs = res.sentTexts.filter((m) => m.to === "uc0000000000000000000000000000003");
    assert.equal(strangerMsgs.length, 1);
    assert.match(strangerMsgs[0].text, /chưa được gắn với nhân viên nào/i);
    assert.match(strangerMsgs[0].text, /uc0000000000000000000000000000003/);
    assert.doesNotMatch(strangerMsgs[0].text, /185,5|499,9/);
  } finally {
    if (dirname(folder) === tmpdir()) await rm(folder, { recursive: true, force: true });
  }
});

test("parseMemberNameAndMsnv and formatPasteReadyStaffIdsMessage parse xxxxx-MSNV and xxxxx/MSNV into paste-ready lines", async () => {
  const { parseMemberNameAndMsnv, formatPasteReadyStaffIdsMessage } = await import("./staff-commands.mjs");
  assert.deepEqual(parseMemberNameAndMsnv("Phan Hoàng Sơn-24939"), {
    maNV: "24939",
    namePart: "Phan Hoàng Sơn",
    displayName: "Phan Hoàng Sơn-24939",
  });
  assert.deepEqual(parseMemberNameAndMsnv("Ngọc Anh / 116719"), {
    maNV: "116719",
    namePart: "Ngọc Anh",
    displayName: "Ngọc Anh / 116719",
  });
  assert.equal(parseMemberNameAndMsnv("Khách Không Có Mã"), null);

  const msg = formatPasteReadyStaffIdsMessage({
    groupName: "ĐMX 275",
    members: [
      { mid: "ub0000000000000000000000000000002", displayName: "Sơn ĐMX-24939" },
      { mid: "uc0000000000000000000000000000003", displayName: "Quỳnh Nga/116719" },
      { mid: "ud0000000000000000000000000000004", displayName: "Quản Lý" },
    ],
    danhSachNhanVien: [
      { maNV: "24939", hoTen: "Phan Hoàng Sơn" },
    ],
  });
  assert.match(msg, /24939 \| Phan Hoàng Sơn \| ub0000000000000000000000000000002, Sơn ĐMX-24939/);
  assert.match(msg, /116719 \| Quỳnh Nga \| uc0000000000000000000000000000003, Quỳnh Nga\/116719/);
  assert.match(msg, /Quản Lý: ud0000000000000000000000000000004/);
});

test("end-to-end /layid pushes paste-ready list via Bot OA AND 1:1 DM directly to Bot VPS works with strict isolation", async () => {
  const folder = await mkdtemp(join(tmpdir(), "dmx-layid-dm-"));
  try {
    for (const file of ["scheduler.mjs", "mentions.mjs", "state-store.mjs", "staff-commands.mjs"]) {
      const content = await readFile(join(srcDir, file), "utf8");
      await writeFile(join(folder, file), content);
    }
    await writeFile(join(folder, "renderer.mjs"), `
      export const CORE_REPORT_TYPES = ["luyke_du_kien"];
      export function listEmployeeHealthTypes() { return []; }
      export function normalizeReportType(t) { return String(t || "").toLowerCase(); }
      export function mergeMonthDataset(days, store) {
        return {
          empty: false,
          ngay: days[0]?.ngay || "2026-12-14",
          tenSieuThi: store?.ten_sieu_thi || "ĐMX 275",
          caiDat: store?.cai_dat || {},
          duLieu: days[0]?.du_lieu || {},
        };
      }
      export async function renderReportJpeg(type) {
        return { reportType: type, date: "2026-12-14", buffer: Buffer.from("FAKE_JPG_" + type), text: type };
      }
    `);

    const now = Date.now();
    const stateFile = join(folder, "state.json");
    await writeFile(
      stateFile,
      JSON.stringify({
        groupBinders: {
          "c-store275": { binderMid: "ua0000000000000000000000000000001", binderName: "Admin", groupName: "ĐMX 275" },
        },
        groupLastSeen: {},
        groupCommandLastSeen: {
          "c-store275": { createdTime: now - 60_000, messageId: "m0" },
        },
        dmCommandLastSeen: {},
        trackedMentions: [],
      })
    );

    await writeFile(join(folder, "api.mjs"), `
      import { appendFileSync } from "node:fs";
      const oaPushes = [];
      process.on("exit", () => appendFileSync(process.env.DMX_TEST_OUT, JSON.stringify({ oaPushes }) + "\\n"));
      export function isVpsR2UploadConfigured() { return false; }
      export async function uploadRenderedImageToR2() { return { ok: false, skipped: true }; }
      export async function vpsFetchSchedulesAndReminders() {
        return {
          schedules: [],
          reminders: [],
          groups: [{ line_group_id: "c-store275", nguoi_dung_id: "uid-1", sieu_thi_id: "sid-1", ten_nhom: "ĐMX 275" }],
        };
      }
      export async function vpsPushStaffIdsToAdminOA(payload) {
        oaPushes.push(payload);
        return { pushed: true, reason: "ok" };
      }
      export async function vpsCheckScheduleActive() { return false; }
      export async function vpsMarkScheduleSent() {}
      export async function vpsBindGroup() { throw new Error("Unexpected"); }
      export async function vpsCheckSentImage() { return null; }
      export async function vpsMarkSentImage() {}
      export async function vpsFetchSyncCandidates() { return []; }
      export async function vpsLoadStoreDataset() {
        return {
          store: {
            id: "sid-1",
            ten_sieu_thi: "ĐMX 275",
            cai_dat: {
              danhSachNhanVien: [
                { maNV: "24939", hoTen: "Phan Hoàng Sơn", taiKhoanLine: "ub0000000000000000000000000000002, Sơn ĐMX-24939" },
                { maNV: "116719", hoTen: "Đinh Thị Quỳnh Nga", taiKhoanLine: "uc0000000000000000000000000000003, Quỳnh Nga/116719" },
              ],
            },
          },
          days: [{
            ngay: "2026-12-14",
            du_lieu: {
              doanhThuNhanVien: [
                { maNV: "24939", hoTen: "Phan Hoàng Sơn", doanhThuQD: 185.5, target: 200, soLuong: 22 },
                { maNV: "116719", hoTen: "Đinh Thị Quỳnh Nga", doanhThuQD: 499.9, target: 300, soLuong: 55 },
              ],
            },
          }],
        };
      }
    `);

    await writeFile(join(folder, "client.mjs"), `
      import { appendFileSync } from "node:fs";
      const sentTexts = [];
      process.on("exit", () => appendFileSync(process.env.DMX_TEST_OUT, JSON.stringify({ sentTexts }) + "\\n"));
      const now = ${now};
      export async function createLineClient() {
        const chat = {
          mid: "c-store275",
          name: "ĐMX 275",
          raw: {
            extra: {
              groupExtra: {
                memberMids: {
                  u_bot: 1,
                  ua0000000000000000000000000000001: 1,
                  ub0000000000000000000000000000002: 1,
                  uc0000000000000000000000000000003: 1,
                },
              },
            },
          },
          fetchMessages: async () => [
            // Admin gõ /layid trong nhóm
            { id: "m1", text: "/layid", from: { id: "ua0000000000000000000000000000001" }, raw: { id: "m1", from: "ua0000000000000000000000000000001", createdTime: now - 15_000 } },
          ],
        };
        return {
          base: {
            profile: { mid: "u_bot" },
            talk: {
              getAllChatMids: async () => ({ invitedChatMids: [] }),
              getContacts: async () => [
                { mid: "ua0000000000000000000000000000001", displayName: "Admin" },
                { mid: "ub0000000000000000000000000000002", displayName: "Sơn ĐMX-24939" },
                { mid: "uc0000000000000000000000000000003", displayName: "Quỳnh Nga/116719" },
              ],
              getRecentMessagesV2: async ({ messageBoxId }) => {
                if (messageBoxId === "ub0000000000000000000000000000002") {
                  return [
                    { id: "dm1", text: "dt", from: "ub0000000000000000000000000000002", createdTime: now - 10_000 },
                    { id: "dm2", text: "sk 116719", from: "ub0000000000000000000000000000002", createdTime: now - 5_000 },
                  ];
                }
                return [];
              },
              sendMessage: async (input) => { sentTexts.push(input); return {}; },
            },
          },
          client: { fetchJoinedChats: async () => [chat] },
        };
      }
    `);

    const output = join(folder, "result.jsonl");
    const run = spawnSync(process.execPath, [join(folder, "scheduler.mjs"), "--once"], {
      encoding: "utf8",
      env: { ...process.env, DMX_TEST_OUT: output, DMX_STATE_PATH: stateFile },
      timeout: 10_000,
    });
    assert.equal(run.status, 0, run.stderr);

    const lines = (await readFile(output, "utf8")).trim().split("\n").map(JSON.parse);
    const oaPushes = lines.find((x) => x.oaPushes)?.oaPushes || [];
    const sentTexts = lines.find((x) => x.sentTexts)?.sentTexts || [];

    // 1. /layid đã đẩy danh sách paste-ready sang Bot OA gửi riêng cho Admin
    assert.equal(oaPushes.length, 1);
    assert.match(oaPushes[0].text, /24939 \| Phan Hoàng Sơn \| ub0000000000000000000000000000002, Sơn ĐMX-24939/);
    assert.match(oaPushes[0].text, /116719 \| Đinh Thị Quỳnh Nga \| uc0000000000000000000000000000003, Quỳnh Nga\/116719/);

    // 2. Sơn nhắn riêng trực tiếp cho Bot VPS ("dt" và "sk 116719")
    const sonDMs = sentTexts.filter((m) => m.to === "ub0000000000000000000000000000002");
    assert.equal(sonDMs.length, 2);
    assert.match(sonDMs[0].text, /Phan Hoàng Sơn \(24939\)/);
    assert.match(sonDMs[0].text, /185,5/);
    assert.doesNotMatch(sonDMs[0].text, /499,9|Quỳnh Nga/);
    assert.match(sonDMs[1].text, /chỉ được xem kết quả của chính mình/i);
  } finally {
    if (dirname(folder) === tmpdir()) await rm(folder, { recursive: true, force: true });
  }
});

test("end-to-end scheduler.mjs enforces ticked lenhBotNhanVienDuocDung, rejects unticked/admin commands with no-permission, and replies invalid text with suggestions", async () => {
  const folder = await mkdtemp(join(tmpdir(), "dmx-perm-cmd-"));
  try {
    for (const file of ["scheduler.mjs", "mentions.mjs", "state-store.mjs", "staff-commands.mjs"]) {
      const content = await readFile(join(srcDir, file), "utf8");
      await writeFile(join(folder, file), content);
    }
    await writeFile(join(folder, "renderer.mjs"), `
      export const CORE_REPORT_TYPES = ["luyke_du_kien"];
      export function listEmployeeHealthTypes() { return []; }
      export function normalizeReportType(t) { return String(t || "").toLowerCase(); }
      export function mergeMonthDataset(days, store) {
        return {
          empty: false,
          ngay: days[0]?.ngay || "2026-12-14",
          tenSieuThi: store?.ten_sieu_thi || "ĐMX 275",
          caiDat: store?.cai_dat || {},
          duLieu: days[0]?.du_lieu || {},
        };
      }
      export async function renderReportJpeg(type) {
        return { reportType: type, date: "2026-12-14", buffer: Buffer.from("FAKE_JPG_" + type), text: type };
      }
    `);

    const now = Date.now();
    const stateFile = join(folder, "state.json");
    await writeFile(
      stateFile,
      JSON.stringify({
        groupBinders: {
          "c-store275": { binderMid: "ua0000000000000000000000000000001", binderName: "Admin", groupName: "ĐMX 275" },
        },
        groupLastSeen: {},
        groupCommandLastSeen: {
          "c-store275": { createdTime: now - 60_000, messageId: "m0" },
        },
        dmCommandLastSeen: {},
        trackedMentions: [],
      })
    );

    await writeFile(join(folder, "api.mjs"), `
      export function isVpsR2UploadConfigured() { return false; }
      export async function uploadRenderedImageToR2() { return { ok: false, skipped: true }; }
      export async function vpsFetchSchedulesAndReminders() {
        return {
          schedules: [],
          reminders: [],
          groups: [{ line_group_id: "c-store275", nguoi_dung_id: "uid-1", sieu_thi_id: "sid-1", ten_nhom: "ĐMX 275" }],
        };
      }
      export async function vpsCheckScheduleActive() { return false; }
      export async function vpsMarkScheduleSent() {}
      export async function vpsBindGroup() { throw new Error("Unexpected"); }
      export async function vpsCheckSentImage() { return null; }
      export async function vpsMarkSentImage() {}
      export async function vpsFetchSyncCandidates() { return []; }
      export async function vpsLoadStoreDataset() {
        return {
          store: {
            id: "sid-1",
            ten_sieu_thi: "ĐMX 275",
            cai_dat: {
              // Chỉ tick 2 lệnh: sk và tongquan (KHÔNG tick dt, thidua)
              lenhBotNhanVienDuocDung: ["sk", "tongquan"],
              danhSachNhanVien: [
                { maNV: "24939", hoTen: "Phan Hoàng Sơn", taiKhoanLine: "ub0000000000000000000000000000002" },
              ],
            },
          },
          days: [{
            ngay: "2026-12-14",
            du_lieu: {
              doanhThuNhanVien: [
                { maNV: "24939", hoTen: "Phan Hoàng Sơn", doanhThuQD: 185.5, target: 200, soLuong: 22 },
              ],
            },
          }],
        };
      }
    `);

    await writeFile(join(folder, "client.mjs"), `
      import { appendFileSync } from "node:fs";
      const sentTexts = [];
      const sentImages = [];
      process.on("exit", () => appendFileSync(process.env.DMX_TEST_OUT, JSON.stringify({ sentTexts, sentImages }) + "\\n"));
      const now = ${now};
      export async function createLineClient() {
        const chat = {
          mid: "c-store275",
          name: "ĐMX 275",
          raw: {
            extra: {
              groupExtra: {
                memberMids: {
                  u_bot: 1,
                  ua0000000000000000000000000000001: 1,
                  ub0000000000000000000000000000002: 1,
                },
              },
            },
          },
          fetchMessages: async () => [],
        };
        return {
          base: {
            profile: { mid: "u_bot" },
            talk: {
              getAllChatMids: async () => ({ invitedChatMids: [] }),
              getContacts: async () => [
                { mid: "ua0000000000000000000000000000001", displayName: "Admin" },
                { mid: "ub0000000000000000000000000000002", displayName: "Sơn ĐMX-24939" },
              ],
              getRecentMessagesV2: async ({ messageBoxId }) => {
                if (messageBoxId === "ub0000000000000000000000000000002") {
                  return [
                    // 1. Lệnh dt không được tick -> báo không có quyền
                    { id: "dm1", text: "dt", from: "ub0000000000000000000000000000002", createdTime: now - 40_000 },
                    // 2. Lệnh admin (/layid) trong DM -> báo không có quyền
                    { id: "dm2", text: "layid", from: "ub0000000000000000000000000000002", createdTime: now - 30_000 },
                    // 3. Nhắn text thường -> báo câu lệnh sai + gợi ý chỉ gồm sk và tongquan
                    { id: "dm3", text: "alo anh ơi cho em xem số", from: "ub0000000000000000000000000000002", createdTime: now - 20_000 },
                    // 4. Lệnh tongquan ĐÃ được tick -> gửi ảnh luyke_du_kien.jpg
                    { id: "dm4", text: "tongquan", from: "ub0000000000000000000000000000002", createdTime: now - 10_000 },
                  ];
                }
                return [];
              },
              sendMessage: async (input) => { sentTexts.push(input); return {}; },
            },
            obs: {
              uploadMediaByE2EE: async (input) => { sentImages.push({ to: input.to, filename: input.filename }); return {}; },
            },
          },
          client: { fetchJoinedChats: async () => [chat] },
        };
      }
    `);

    const output = join(folder, "result.jsonl");
    const run = spawnSync(process.execPath, [join(folder, "scheduler.mjs"), "--once"], {
      encoding: "utf8",
      env: { ...process.env, DMX_TEST_OUT: output, DMX_STATE_PATH: stateFile },
      timeout: 10_000,
    });
    assert.equal(run.status, 0, run.stderr);

    const res = JSON.parse((await readFile(output, "utf8")).trim());
    const sonTexts = res.sentTexts.filter((m) => m.to === "ub0000000000000000000000000000002");

    // 1. dt (unticked) -> không có quyền + gợi ý sk & tongquan
    assert.match(sonTexts[0].text, /không có quyền/i);
    assert.match(sonTexts[0].text, /• sk \(/);
    assert.match(sonTexts[0].text, /• tongquan \(/);
    assert.doesNotMatch(sonTexts[0].text, /• dt \(/);

    // 2. layid (admin-only in DM) -> không có quyền
    assert.match(sonTexts[1].text, /không có quyền/i);

    // 3. text thường -> câu lệnh sai + gợi ý chỉ sk & tongquan
    assert.match(sonTexts[2].text, /Câu lệnh sai/i);
    assert.match(sonTexts[2].text, /• sk \(/);
    assert.match(sonTexts[2].text, /• tongquan \(/);
    assert.doesNotMatch(sonTexts[2].text, /• dt \(/);

    // 4. tongquan (ticked) -> gửi ảnh luyke_du_kien.jpg
    assert.equal(res.sentImages.length, 1);
    assert.equal(res.sentImages[0].to, "ub0000000000000000000000000000002");
    assert.equal(res.sentImages[0].filename, "luyke_du_kien.jpg");
  } finally {
    if (dirname(folder) === tmpdir()) await rm(folder, { recursive: true, force: true });
  }
});
