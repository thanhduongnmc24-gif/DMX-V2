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
    // Tuyệt đối KHÔNG gửi ảnh hay bất kỳ số liệu/MSNV/xếp hạng cá nhân nào ra nhóm công khai c-store275 (chỉ được phép gửi teaser hài hước không lộ số)
    assert.equal(res.sentImages.some((m) => m.to === "c-store275"), false);
    const groupTeasers = res.sentTexts.filter((m) => m.to === "c-store275");
    assert.ok(groupTeasers.length >= 1, "nhóm nhận được teaser hài hước xác nhận đã gửi mật thư riêng");
    for (const gt of groupTeasers) {
      assert.doesNotMatch(gt.text, /185,5|499,9|12,4|24939|116719|Quỳnh Nga/);
    }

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

test("parseMemberNameAndMsnv and formatPasteReadyStaffIdsMessage extract ONLY MSNV | LINE_ID from QNG-275QT-Vĩ-293044 and QNG/275/Sơn/24939", async () => {
  const { parseMemberNameAndMsnv, formatPasteReadyStaffIdsMessage } = await import("./staff-commands.mjs");
  assert.equal(parseMemberNameAndMsnv("QNG-275QT-Vĩ-293044")?.maNV, "293044");
  assert.equal(parseMemberNameAndMsnv("QNG/275/Loan /201962")?.maNV, "201962");
  assert.equal(parseMemberNameAndMsnv("QNG/275/Sơn/24939")?.maNV, "24939");
  assert.equal(parseMemberNameAndMsnv("QNG/275/Nga/116719")?.maNV, "116719");
  assert.equal(parseMemberNameAndMsnv("QNG/275/THẢO/65255")?.maNV, "65255");
  assert.equal(parseMemberNameAndMsnv("Khách Không Có Mã"), null);

  const msg = formatPasteReadyStaffIdsMessage({
    groupName: "275QT",
    members: [
      { mid: "ub0000000000000000000000000000002", displayName: "QNG/275/Sơn/24939" },
      { mid: "uc0000000000000000000000000000003", displayName: "QNG-275QT-Vĩ-293044" },
      { mid: "ud0000000000000000000000000000004", displayName: "Quản Lý" },
    ],
  });
  assert.match(msg, /^24939 \| ub0000000000000000000000000000002$/m);
  assert.match(msg, /^293044 \| uc0000000000000000000000000000003$/m);
  assert.doesNotMatch(msg, /24939 \| .*Sơn/);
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

    // 1. /layid đã đẩy danh sách CHỈ gồm MSNV | LINE_ID sang Bot OA gửi riêng cho Admin
    assert.equal(oaPushes.length, 1);
    assert.match(oaPushes[0].text, /^24939 \| ub0000000000000000000000000000002$/m);
    assert.match(oaPushes[0].text, /^116719 \| uc0000000000000000000000000000003$/m);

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

test("Gemini rank cheer classifies Top / Middle / Bottom accurately, enforces middle warning+climb prompt, and generates distinct messages on consecutive calls", async () => {
  const {
    classifyRankTier,
    evaluateEmployeeStoreRank,
    generateStaffRankCheerMessage,
  } = await import("./staff-commands.mjs");

  // Siêu thị ít nhân sự (VD 5 NV): chỉ lấy 1 Top & 1 Bottom (hạng 2..4 là nhóm giữa)
  assert.equal(classifyRankTier(1, 5).tier, "top");
  assert.equal(classifyRankTier(2, 5).tier, "middle");
  assert.equal(classifyRankTier(3, 5).tier, "middle");
  assert.equal(classifyRankTier(4, 5).tier, "middle");
  assert.equal(classifyRankTier(5, 5).tier, "bottom");

  // 6..7 nhân viên: 2 Top & 2 Bottom
  assert.equal(classifyRankTier(2, 6).tier, "top");
  assert.equal(classifyRankTier(3, 6).tier, "middle");
  assert.equal(classifyRankTier(4, 6).tier, "middle");
  assert.equal(classifyRankTier(5, 6).tier, "bottom");
  assert.equal(classifyRankTier(2, 7).tier, "top");
  assert.equal(classifyRankTier(3, 7).tier, "middle");
  assert.equal(classifyRankTier(5, 7).tier, "middle");
  assert.equal(classifyRankTier(6, 7).tier, "bottom");

  // >= 8 nhân viên chuẩn ĐMX (8 NV & 16 NV): 3 Top & 3 Bottom
  assert.equal(classifyRankTier(3, 8).tier, "top");
  assert.equal(classifyRankTier(4, 8).tier, "middle");
  assert.equal(classifyRankTier(5, 8).tier, "middle");
  assert.equal(classifyRankTier(6, 8).tier, "bottom");
  assert.equal(classifyRankTier(1, 16).tier, "top");
  assert.equal(classifyRankTier(3, 16).tier, "top");
  assert.equal(classifyRankTier(4, 16).tier, "middle");
  assert.equal(classifyRankTier(9, 16).tier, "middle");
  assert.equal(classifyRankTier(13, 16).tier, "middle");
  assert.equal(classifyRankTier(14, 16).tier, "bottom");
  assert.equal(classifyRankTier(16, 16).tier, "bottom");

  const dsNV = Array.from({ length: 8 }, (_, idx) => ({
    maNV: String(1001 + idx),
    hoTen: `Nhân Viên ${idx + 1}`,
  }));
  const dataset = {
    ngay: "2026-12-17",
    tenSieuThi: "ĐMX 275 Quang Trung",
    caiDat: { danhSachNhanVien: dsNV },
    duLieu: {
      doanhThuNhanVien: dsNV.map((nv, idx) => ({
        maNV: nv.maNV,
        hoTen: nv.hoTen,
        doanhThuQD: (8 - idx) * 30, // 240, 210, 180, 150, 120, 90, 60, 30
        soLuong: (8 - idx) * 3,
      })),
    },
  };

  // Top đầu (1001 - Hạng 1/8), Top giữa (1005 - Hạng 5/8: cách Top 3 = 2 bậc, cách Bottom = 1 bậc), Top cuối (1008 - Hạng 8/8)
  const evTop = evaluateEmployeeStoreRank(dataset, dsNV[0]);
  const evMid = evaluateEmployeeStoreRank(dataset, dsNV[4]);
  const evBot = evaluateEmployeeStoreRank(dataset, dsNV[7]);

  assert.equal(evTop.rankLK, 1);
  assert.equal(evTop.tierLK, "top");
  assert.equal(evMid.rankLK, 5);
  assert.equal(evMid.tierLK, "middle");
  assert.equal(evMid.ranksToTopLK, 2);
  assert.equal(evMid.ranksAboveBottomLK, 1);
  assert.equal(evBot.rankLK, 8);
  assert.equal(evBot.tierLK, "bottom");

  // Kiểm tra gọi Gemini API thật với mock fetch
  const capturedPrompts = [];
  let callCounter = 0;
  const mockFetch = async (_url, init) => {
    callCounter += 1;
    const body = JSON.parse(init.body);
    const userPrompt = body.contents[0].parts[0].text;
    const sysPrompt = body.systemInstruction.parts[0].text;
    capturedPrompts.push({ sysPrompt, userPrompt });
    return {
      ok: true,
      status: 200,
      json: async () => ({
        candidates: [
          {
            content: {
              parts: [
                {
                  text: `Câu Gemini hài hước lần #${callCounter} cực kỳ mới mẻ dành riêng cho bạn trên sàn Điện Máy Xanh! 🚀😂`,
                },
              ],
            },
          },
        ],
      }),
    };
  };

  const fakeKey = "AIzaSyTestGeminiKeyForStaffCheer123456";
  const replyMid1 = await generateStaffRankCheerMessage({
    employee: dsNV[4],
    storeEvaluations: [evMid],
    commandKey: "sk",
    geminiKeys: [fakeKey],
    fetchImpl: mockFetch,
  });
  const replyMid2 = await generateStaffRankCheerMessage({
    employee: dsNV[4],
    storeEvaluations: [evMid],
    commandKey: "sk",
    geminiKeys: [fakeKey],
    fetchImpl: mockFetch,
  });

  assert.notEqual(replyMid1, replyMid2);
  assert.match(capturedPrompts[0].userPrompt, /TOP Ở GIỮA/);
  assert.match(capturedPrompts[0].userPrompt, /cách nhóm Top đầu 2 bậc/);
  assert.match(capturedPrompts[0].userPrompt, /chỉ còn cách nhóm Bottom đúng 1 bậc/);
  // Lần gọi thứ 2 phải đính kèm câu lần 1 vào danh sách cấm lặp lại
  assert.match(capturedPrompts[1].userPrompt, /CÁC CÂU ĐÃ GỬI TRƯỚC ĐÓ/);
  assert.match(capturedPrompts[1].userPrompt, /Câu Gemini hài hước lần #1/);

  // Kiểm tra fallback offline cũng tạo ra các câu khác nhau giữa các lần gọi liên tiếp
  const fb1 = await generateStaffRankCheerMessage({
    employee: dsNV[0],
    storeEvaluations: [evTop],
    commandKey: "dt",
    geminiKeys: [],
  });
  const fb2 = await generateStaffRankCheerMessage({
    employee: dsNV[0],
    storeEvaluations: [evTop],
    commandKey: "dt",
    geminiKeys: [],
  });
  assert.notEqual(fb1, fb2);
});

test("end-to-end multi-supermarket lookup on Bot VPS returns ALL stores data & health images for an employee assigned in multiple stores/groups", async () => {
  const folder = await mkdtemp(join(tmpdir(), "dmx-multistore-cmd-"));
  try {
    for (const file of ["scheduler.mjs", "mentions.mjs", "state-store.mjs", "staff-commands.mjs"]) {
      const content = await readFile(join(srcDir, file), "utf8");
      await writeFile(join(folder, file), content);
    }

    await writeFile(
      join(folder, "renderer.mjs"),
      `
      export const CORE_REPORT_TYPES = ["luyke_du_kien"];
      export function listEmployeeHealthTypes() { return []; }
      export function normalizeReportType(t) { return String(t || "").toLowerCase(); }
      export function mergeMonthDataset(days, store) {
        return {
          empty: false,
          ngay: days[0]?.ngay || "2026-12-17",
          tenSieuThi: store?.ten_sieu_thi || "",
          maSieuThi: store?.ma_sieu_thi || "",
          caiDat: store?.cai_dat || {},
          duLieu: days[0]?.du_lieu || {},
        };
      }
      export async function renderReportJpeg(type, dataset) {
        return {
          reportType: type,
          date: "2026-12-17",
          buffer: Buffer.from("JPG_" + type + "_" + dataset.maSieuThi),
          text: type + " - " + dataset.tenSieuThi,
        };
      }
    `
    );

    const now = Date.now();
    const stateFile = join(folder, "state.json");
    await writeFile(
      stateFile,
      JSON.stringify({
        groupBinders: {
          "c-store275": { binderMid: "ua0000000000000000000000000000001", binderName: "QL 275", groupName: "ĐMX 275" },
          "c-store512": { binderMid: "ua0000000000000000000000000000009", binderName: "QL 512", groupName: "ĐMX 512" },
        },
        groupLastSeen: {},
        groupCommandLastSeen: {
          "c-store275": { createdTime: now - 60_000, messageId: "m0" },
          "c-store512": { createdTime: now - 60_000, messageId: "m0" },
        },
        dmCommandLastSeen: {},
        trackedMentions: [],
      })
    );

    await writeFile(
      join(folder, "api.mjs"),
      `
      export function isVpsR2UploadConfigured() { return false; }
      export async function uploadRenderedImageToR2() { return { ok: false, skipped: true }; }
      export async function vpsFetchSchedulesAndReminders() {
        return {
          schedules: [],
          reminders: [],
          groups: [
            { line_group_id: "c-store275", nguoi_dung_id: "uid-275", sieu_thi_id: "sid-275", ten_nhom: "Nhóm ĐMX 275" },
            { line_group_id: "c-store512", nguoi_dung_id: "uid-512", sieu_thi_id: "sid-512", ten_nhom: "Nhóm ĐMX 512" },
          ],
          stores: [
            { nguoi_dung_id: "uid-275", sieu_thi_id: "sid-275", ma_sieu_thi: "275QT", ten_sieu_thi: "ĐMX 275 Quang Trung" },
            { nguoi_dung_id: "uid-512", sieu_thi_id: "sid-512", ma_sieu_thi: "512ST", ten_sieu_thi: "ĐMX 512 Sơn Tịnh" },
          ],
        };
      }
      export async function vpsCheckScheduleActive() { return false; }
      export async function vpsMarkScheduleSent() {}
      export async function vpsBindGroup() { throw new Error("Unexpected"); }
      export async function vpsCheckSentImage() { return null; }
      export async function vpsMarkSentImage() {}
      export async function vpsFetchSyncCandidates() { return []; }
      export async function vpsLoadStoreDataset(uid, sid) {
        if (sid === "sid-275") {
          return {
            store: {
              id: "sid-275",
              ma_sieu_thi: "275QT",
              ten_sieu_thi: "ĐMX 275 Quang Trung",
              cai_dat: {
                danhSachNhanVien: [
                  { maNV: "24939", hoTen: "Phan Hoàng Sơn", taiKhoanLine: "ub0000000000000000000000000000002" },
                  { maNV: "116719", hoTen: "Đinh Thị Quỳnh Nga", taiKhoanLine: "" },
                ],
              },
            },
            days: [{
              ngay: "2026-12-17",
              du_lieu: {
                doanhThuNhanVien: [
                  { maNV: "24939", hoTen: "Phan Hoàng Sơn", doanhThuQD: 210.5, target: 200, soLuong: 25 },
                  { maNV: "116719", hoTen: "Đinh Thị Quỳnh Nga", doanhThuQD: 140.0, target: 200, soLuong: 16 },
                ],
                doanhThuNhanVienRealtime: [
                  { maNV: "24939", hoTen: "Phan Hoàng Sơn", doanhThuQD: 18.2, target: 15, soLuong: 3 },
                ],
              },
            }],
          };
        }
        return {
          store: {
            id: "sid-512",
            ma_sieu_thi: "512ST",
            ten_sieu_thi: "ĐMX 512 Sơn Tịnh",
            cai_dat: {
              danhSachNhanVien: [
                { maNV: "24939", hoTen: "Phan Hoàng Sơn", taiKhoanLine: "ub0000000000000000000000000000002" },
                { maNV: "88801", hoTen: "Trần Văn A", taiKhoanLine: "" },
                { maNV: "88802", hoTen: "Lê Thị B", taiKhoanLine: "" },
              ],
            },
          },
          days: [{
            ngay: "2026-12-17",
            du_lieu: {
              doanhThuNhanVien: [
                { maNV: "88801", hoTen: "Trần Văn A", doanhThuQD: 310.0, target: 250, soLuong: 30 },
                { maNV: "24939", hoTen: "Phan Hoàng Sơn", doanhThuQD: 95.5, target: 150, soLuong: 11 },
                { maNV: "88802", hoTen: "Lê Thị B", doanhThuQD: 40.0, target: 150, soLuong: 5 },
              ],
              doanhThuNhanVienRealtime: [
                { maNV: "24939", hoTen: "Phan Hoàng Sơn", doanhThuQD: 7.3, target: 10, soLuong: 2 },
              ],
            },
          }],
        };
      }
    `
    );

    await writeFile(
      join(folder, "client.mjs"),
      `
      import { appendFileSync } from "node:fs";
      const sentTexts = [];
      const sentImages = [];
      process.on("exit", () => appendFileSync(process.env.DMX_TEST_OUT, JSON.stringify({ sentTexts, sentImages }) + "\\n"));
      const now = ${now};
      export async function createLineClient() {
        const chat275 = {
          mid: "c-store275",
          name: "Nhóm ĐMX 275",
          raw: { extra: { groupExtra: { memberMids: { u_bot: 1, ub0000000000000000000000000000002: 1 } } } },
          fetchMessages: async () => [],
        };
        const chat512 = {
          mid: "c-store512",
          name: "Nhóm ĐMX 512",
          raw: { extra: { groupExtra: { memberMids: { u_bot: 1, ub0000000000000000000000000000002: 1 } } } },
          fetchMessages: async () => [],
        };
        return {
          base: {
            profile: { mid: "u_bot" },
            talk: {
              getAllChatMids: async () => ({ invitedChatMids: [] }),
              getContacts: async () => [
                { mid: "ub0000000000000000000000000000002", displayName: "QNG/275/Sơn/24939" },
              ],
              getRecentMessagesV2: async ({ messageBoxId }) => {
                if (messageBoxId === "ub0000000000000000000000000000002") {
                  return [
                    { id: "dm1", text: "dt", from: "ub0000000000000000000000000000002", createdTime: now - 30_000 },
                    { id: "dm2", text: "sk", from: "ub0000000000000000000000000000002", createdTime: now - 20_000 },
                    { id: "dm3", text: "myid", from: "ub0000000000000000000000000000002", createdTime: now - 10_000 },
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
          client: { fetchJoinedChats: async () => [chat275, chat512] },
        };
      }
    `
    );

    const output = join(folder, "result.jsonl");
    const run = spawnSync(process.execPath, [join(folder, "scheduler.mjs"), "--once"], {
      encoding: "utf8",
      env: { ...process.env, DMX_TEST_OUT: output, DMX_STATE_PATH: stateFile },
      timeout: 10_000,
    });
    assert.equal(run.status, 0, run.stderr);

    const res = JSON.parse((await readFile(output, "utf8")).trim());
    const sonTexts = res.sentTexts.filter((m) => m.to === "ub0000000000000000000000000000002");
    assert.equal(sonTexts.length, 3);

    // 1. Lệnh dt trả về ĐẦY ĐỦ cả 2 siêu thị + Tổng đóng góp (210,5 + 95,5 = 306) + Lời nhắn AI Truyền Lửa
    assert.match(sonTexts[0].text, /ĐA SIÊU THỊ \(2 siêu thị\)/);
    assert.match(sonTexts[0].text, /306/); // Tổng DT QĐ 2 siêu thị
    assert.match(sonTexts[0].text, /ĐMX 275 Quang Trung/);
    assert.match(sonTexts[0].text, /210,5/);
    assert.match(sonTexts[0].text, /ĐMX 512 Sơn Tịnh/);
    assert.match(sonTexts[0].text, /95,5/);
    assert.match(sonTexts[0].text, /Góc AI Truyền Lửa/);
    // Không lộ số liệu của đồng nghiệp
    assert.doesNotMatch(sonTexts[0].text, /Trần Văn A|Lê Thị B|Quỳnh Nga|310/);

    // 2. Lệnh sk gửi ĐỦ 2 ảnh sức khỏe của cả 2 siêu thị + tin nhắn tổng hợp
    assert.equal(res.sentImages.length, 2);
    assert.match(sonTexts[1].text, /HỒ SƠ SỨC KHỎE ĐA SIÊU THỊ \(2 siêu thị\)/);
    assert.match(sonTexts[1].text, /ĐMX 275 Quang Trung/);
    assert.match(sonTexts[1].text, /ĐMX 512 Sơn Tịnh/);
    assert.match(sonTexts[1].text, /Góc AI Truyền Lửa/);

    // 3. Lệnh myid liệt kê rõ cả 2 siêu thị đang gắn
    assert.match(sonTexts[2].text, /Đang gắn tại 2 siêu thị/);
    assert.match(sonTexts[2].text, /ĐMX 275 Quang Trung/);
    assert.match(sonTexts[2].text, /ĐMX 512 Sơn Tịnh/);
  } finally {
    if (dirname(folder) === tmpdir()) await rm(folder, { recursive: true, force: true });
  }
});

test("VPS AI Truyền Lửa persists JSON anti-repeat history to disk, detects rank/subject deltas, and passes subject tiers to prompt", async () => {
  const { mkdtempSync, readFileSync, rmSync } = await import("node:fs");
  const { tmpdir } = await import("node:os");
  const { join } = await import("node:path");
  const {
    generateStaffRankCheerMessage,
    evaluateEmployeeStoreRank,
    resetCheerHistoryCacheForTest,
  } = await import("./staff-commands.mjs");

  const tmpDir = mkdtempSync(join(tmpdir(), "dmx-cheer-test-"));
  const histFile = join(tmpDir, "staff-cheer-history.json");
  const prevEnv = process.env.DMX_CHEER_HISTORY_PATH;
  process.env.DMX_CHEER_HISTORY_PATH = histFile;
  resetCheerHistoryCacheForTest();

  try {
    const makeDataset = (dtTarget, ngay, giaDungTH) => ({
      ngay,
      tenSieuThi: "ĐMX 275 Quảng Ngãi",
      caiDat: {
        danhSachNhanVien: [
          { maNV: "101", hoTen: "Trần A" },
          { maNV: "102", hoTen: "Trần B" },
          { maNV: "103", hoTen: "Trần C" },
          { maNV: "104", hoTen: "Trần D" },
          { maNV: "105", hoTen: "Trần E" },
          { maNV: "106", hoTen: "Trần F" },
          { maNV: "107", hoTen: "Trần G" },
          { maNV: "108", hoTen: "Nguyễn Văn Minh" },
        ],
      },
      duLieu: {
        doanhThuNhanVien: [
          { maNV: "101", hoTen: "Trần A", doanhThuQD: 200, soLuong: 20 },
          { maNV: "102", hoTen: "Trần B", doanhThuQD: 180, soLuong: 18 },
          { maNV: "103", hoTen: "Trần C", doanhThuQD: 160, soLuong: 16 },
          { maNV: "104", hoTen: "Trần D", doanhThuQD: 140, soLuong: 14 },
          { maNV: "105", hoTen: "Trần E", doanhThuQD: 120, soLuong: 12 },
          { maNV: "106", hoTen: "Trần F", doanhThuQD: 100, soLuong: 10 },
          { maNV: "107", hoTen: "Trần G", doanhThuQD: 80, soLuong: 8 },
          { maNV: "108", hoTen: "Nguyễn Văn Minh", doanhThuQD: dtTarget, soLuong: 15 },
        ],
        danhSachThiDua: [
          { tenNganhHang: "Máy lạnh", target: 80, loaiChiTieu: "DT" },
          { tenNganhHang: "Gia dụng", target: 80, loaiChiTieu: "DT" },
          { tenNganhHang: "Máy lọc nước", target: 80, loaiChiTieu: "DT" },
        ],
        thiDuaNhanVien: {
          "Máy lạnh": { "108": 14 },
          "Gia dụng": { "108": giaDungTH },
          "Máy lọc nước": { "108": 2 },
        },
      },
    });

    const emp = { maNV: "108", hoTen: "Nguyễn Văn Minh" };
    // Lần 1: đang ở Bottom (hạng 8/8, DT 50tr, Gia dụng 8.8/10 = 88% sắp cán đích)
    const ds1 = makeDataset(50, "2026-12-20", 8.8);
    const ev1 = evaluateEmployeeStoreRank(ds1, emp);
    assert.equal(ev1.monManhNhat[0]?.ten, "Máy lạnh");
    assert.equal(ev1.monGanDat[0]?.ten, "Gia dụng");
    assert.equal(ev1.monYeuChiTiet[0]?.ten, "Máy lọc nước");

    const capturedPrompts = [];
    const mockFetch = async (_url, opts) => {
      const body = JSON.parse(opts.body);
      capturedPrompts.push(body.contents[0].parts[0].text);
      return {
        ok: true,
        status: 200,
        json: async () => ({
          candidates: [
            {
              content: {
                parts: [{ text: `Câu truyền lửa độc bản lần ${capturedPrompts.length} dành cho Minh cực hài hước! 🔥🚀` }],
              },
            },
          ],
        }),
      };
    };

    const msg1 = await generateStaffRankCheerMessage({
      employee: emp,
      storeEntries: [{ dataset: ds1, employee: emp }],
      geminiKeys: ["AIzaSyTestKey12345678901234567890"],
      fetchImpl: mockFetch,
    });
    assert.match(msg1, /lần 1/);
    assert.match(capturedPrompts[0], /Môn tủ \/ Sở trường.*Máy lạnh \(140%\)/);
    assert.match(capturedPrompts[0], /Môn SẮP CÁN ĐÍCH.*Gia dụng \(88%/);
    assert.match(capturedPrompts[0], /Môn đang ngủ quên.*Máy lọc nước \(20%\)/);

    // Giả lập restart VPS: xóa cache RAM -> nạp lại từ file JSON trên đĩa
    resetCheerHistoryCacheForTest();
    const rawSaved = JSON.parse(readFileSync(histFile, "utf8"));
    assert.ok(rawSaved.employees["108"], "Phải lưu lịch sử nhân viên 108 ra đĩa JSON");

    // Lần 2: Minh nhảy vọt từ hạng 8 -> hạng 4 (thoát Bottom +4 bậc, Gia dụng đạt 100%)
    const ds2 = makeDataset(150, "2026-12-21", 10.5);
    const msg2 = await generateStaffRankCheerMessage({
      employee: emp,
      storeEntries: [{ dataset: ds2, employee: emp }],
      geminiKeys: ["AIzaSyTestKey12345678901234567890"],
      fetchImpl: mockFetch,
    });
    assert.match(msg2, /lần 2/);
    assert.match(capturedPrompts[1], /VỪA THOÁT KHỎI NHÓM BOTTOM/);
    assert.match(capturedPrompts[1], /\+4 bậc/);
    assert.match(capturedPrompts[1], /CÁC CÂU ĐÃ GỬI TRƯỚC ĐÓ/);
  } finally {
    if (prevEnv === undefined) delete process.env.DMX_CHEER_HISTORY_PATH;
    else process.env.DMX_CHEER_HISTORY_PATH = prevEnv;
    resetCheerHistoryCacheForTest();
    rmSync(tmpDir, { recursive: true, force: true });
  }
});

test("VPS AI Truyền Lửa cycles all 18 personas with ZERO repeats in 18 turns AND serves pre-warmed cheers instantly (0 fetch calls)", async () => {
  const { mkdtempSync, readFileSync, rmSync } = await import("node:fs");
  const { tmpdir } = await import("node:os");
  const { join } = await import("node:path");
  const {
    generateStaffRankCheerMessage,
    prewarmStoreStaffCheers,
    resetCheerHistoryCacheForTest,
  } = await import("./staff-commands.mjs");

  const tmpDir = mkdtempSync(join(tmpdir(), "dmx-cheer-18-"));
  const histFile = join(tmpDir, "staff-cheer-history.json");
  const prevEnv = process.env.DMX_CHEER_HISTORY_PATH;
  process.env.DMX_CHEER_HISTORY_PATH = histFile;
  resetCheerHistoryCacheForTest();

  try {
    const ds = {
      ngay: "2026-12-22",
      tenSieuThi: "ĐMX 275 Quảng Ngãi",
      caiDat: {
        geminiApiKey: "AIzaSyTestKey12345678901234567890",
        danhSachNhanVien: [
          { maNV: "201", hoTen: "Lê Quốc Bảo" },
          { maNV: "202", hoTen: "Phạm Thị Lan" },
        ],
      },
      duLieu: {
        doanhThuNhanVien: [
          { maNV: "201", hoTen: "Lê Quốc Bảo", doanhThuQD: 210, soLuong: 18 },
          { maNV: "202", hoTen: "Phạm Thị Lan", doanhThuQD: 120, soLuong: 11 },
        ],
      },
    };
    const emp = { maNV: "201", hoTen: "Lê Quốc Bảo" };

    // 1. Test 18 lần gọi liên tiếp -> đủ 18 nhân vật khác nhau 100%, không lặp dù chỉ 1 lần
    const seenStyles = [];
    let callCount = 0;
    const mockFetch = async (_url, opts) => {
      callCount++;
      const prompt = JSON.parse(opts.body).contents[0].parts[0].text;
      const m = prompt.match(/Hóa thân theo phong cách hài hước:\s*(.+)/);
      if (m) seenStyles.push(m[1].trim());
      return {
        ok: true,
        status: 200,
        json: async () => ({
          candidates: [{ content: { parts: [{ text: `Lời truyền lửa số ${callCount} siêu mặn cho Bảo! 🔥🚀` }] } }],
        }),
      };
    };

    for (let i = 0; i < 18; i++) {
      await generateStaffRankCheerMessage({
        employee: emp,
        storeEntries: [{ dataset: ds, employee: emp }],
        geminiKeys: ["AIzaSyTestKey12345678901234567890"],
        fetchImpl: mockFetch,
        usePreparedCache: false,
        backgroundRefill: false,
      });
    }
    assert.equal(seenStyles.length, 18);
    assert.equal(new Set(seenStyles).size, 18, "18 lần liên tiếp phải ra đủ 18 phong cách nhân vật khác nhau");

    // Lần 19: sang vòng mới, không được lặp ngay phong cách của lần 18
    await generateStaffRankCheerMessage({
      employee: emp,
      storeEntries: [{ dataset: ds, employee: emp }],
      geminiKeys: ["AIzaSyTestKey12345678901234567890"],
      fetchImpl: mockFetch,
      usePreparedCache: false,
      backgroundRefill: false,
    });
    assert.notEqual(seenStyles[18], seenStyles[17], "Lần 19 không được lặp phong cách lần 18");

    // 2. Test tiền sinh (prewarmStoreStaffCheers) -> khi NV gõ lệnh trả NGAY lập tức (0 lần gọi fetch)
    const syncedBatches = [];
    const preRes = await prewarmStoreStaffCheers({
      dataset: ds,
      delayMs: 0,
      fetchImpl: mockFetch,
      onBatchReady: async (b) => syncedBatches.push(...b),
    });
    assert.equal(preRes.preparedCount, 2, "Phải tiền sinh sẵn cho cả 2 NV");
    assert.equal(syncedBatches.length, 2, "Phải xuất batch đồng bộ sang D1");

    let liveFetchCalled = 0;
    const guardFetch = async () => {
      liveFetchCalled++;
      throw new Error("Không được gọi live fetch khi đã có cache tiền sinh!");
    };
    const instantReply = await generateStaffRankCheerMessage({
      employee: { maNV: "202", hoTen: "Phạm Thị Lan" },
      storeEntries: [{ dataset: ds, employee: { maNV: "202", hoTen: "Phạm Thị Lan" } }],
      geminiKeys: ["AIzaSyTestKey12345678901234567890"],
      fetchImpl: guardFetch,
      backgroundRefill: false,
    });
    assert.equal(liveFetchCalled, 0, "Phải trả ngay từ cache tiền sinh mà không gọi Gemini");
    assert.match(instantReply, /Lời truyền lửa số/);

    // Kiểm tra file JSON lưu đầy đủ styleIndices
    const saved = JSON.parse(readFileSync(histFile, "utf8"));
    assert.ok(saved.employees["202"]?.texts?.length >= 1);
  } finally {
    if (prevEnv === undefined) delete process.env.DMX_CHEER_HISTORY_PATH;
    else process.env.DMX_CHEER_HISTORY_PATH = prevEnv;
    resetCheerHistoryCacheForTest();
    rmSync(tmpDir, { recursive: true, force: true });
  }
});

test("Turn 6: parseFunGroupCommand, colleague targeting (Tuấn -> Ánh), promo cooldown, and privacy-safe group buzz/shift fortune", async () => {
  const {
    parseFunGroupCommand,
    resolveColleagueDisplayName,
    generateFunGroupReply,
    buildGroupPrivateSentTeaser,
    maybeAppendFunCommandHint,
    resetFunPromoCooldownForTest,
    buildStoreShiftOpeningFortune,
    detectAnonymousGroupBuzz,
  } = await import("./staff-commands.mjs");

  // 1. Parse commands (self + colleague + accented + unaccented + with/without slash)
  assert.deepEqual(parseFunGroupCommand("boique"), { kind: "boique", targetRaw: "" });
  assert.deepEqual(parseFunGroupCommand("/boique cho Ánh"), { kind: "boique", targetRaw: "Ánh" });
  assert.deepEqual(parseFunGroupCommand("bói quẻ giúp @Ánh"), { kind: "boique", targetRaw: "Ánh" });
  assert.deepEqual(parseFunGroupCommand("nhavia Ánh"), { kind: "nhavia", targetRaw: "Ánh" });
  assert.deepEqual(parseFunGroupCommand("nhả vía cho Tuấn"), { kind: "nhavia", targetRaw: "Tuấn" });
  assert.deepEqual(parseFunGroupCommand("quesieuthi"), { kind: "quesieuthi", targetRaw: "" });
  assert.equal(parseFunGroupCommand("xin chào cả nhà"), null);

  // 2. Resolve colleague name against store roster
  const mockDataset = {
    empty: false,
    ngay: "2026-12-21",
    tenSieuThi: "ĐMX 275",
    caiDat: {
      danhSachNhanVien: [
        { maNV: "1001", hoTen: "Lê Minh Tuấn" },
        { maNV: "1002", hoTen: "Nguyễn Ngọc Ánh" },
      ],
    },
    duLieu: {
      doanhThuRealtime: { doanhThuQuyDoi: 85, targetQuyDoi: 100 },
      danhSachThiDua: [
        { tenNganhHang: "Tivi", thucHien: 88, target: 100 },
        { tenNganhHang: "Máy lạnh", thucHien: 72, target: 100 },
        { tenNganhHang: "Tủ lạnh", thucHien: 105, target: 100 },
      ],
    },
  };
  assert.equal(resolveColleagueDisplayName("Ánh", mockDataset), "Ánh");
  assert.equal(resolveColleagueDisplayName("ngoc anh", mockDataset), "ngoc anh");
  assert.equal(resolveColleagueDisplayName("Nguyễn Ngọc Ánh", mockDataset), "Ánh");

  // 3. Colleague fortune & blessing fallback mentions BOTH sender and target without leaking KPI
  const boiReply = await generateFunGroupReply({
    kind: "boique",
    senderName: "Lê Minh Tuấn",
    targetName: "Ánh",
    storeLabel: "ĐMX 275",
    geminiKeys: [],
  });
  assert.match(boiReply, /Tuấn/);
  assert.match(boiReply, /Ánh/);
  assert.doesNotMatch(boiReply, /1001|1002|Bottom|Top đầu/);

  const viaReply = await generateFunGroupReply({
    kind: "nhavia",
    senderName: "Lê Minh Tuấn",
    targetName: "Ánh",
    storeLabel: "ĐMX 275",
    geminiKeys: [],
  });
  assert.match(viaReply, /Tuấn/);
  assert.match(viaReply, /Ánh/);
  assert.doesNotMatch(viaReply, /1001|1002/);

  // 4. Promo hint respects cooldown (never spams back-to-back)
  resetFunPromoCooldownForTest();
  const firstPromo = maybeAppendFunCommandHint("Tin 1", "grp-test-cooldown", { probability: 1, cooldownMs: 60_000 });
  const secondPromo = maybeAppendFunCommandHint("Tin 2", "grp-test-cooldown", { probability: 1, cooldownMs: 60_000 });
  assert.ok(firstPromo.includes("boique") || firstPromo.includes("nhavia"), "first message gets promo hint");
  assert.equal(secondPromo, "Tin 2", "second message within cooldown MUST NOT include promo hint");

  // 5. Group teaser hides all numbers
  const teaser = buildGroupPrivateSentTeaser("Nguyễn Ngọc Ánh", { scopeKey: "grp-teaser" });
  assert.match(teaser, /Ánh/);
  assert.doesNotMatch(teaser, /1002|\d+,\d+tr/);

  // 6. Daily store fortune has ZERO store data/percentages, returns same fortune within same day, and rotates 18 unique styles over 18 days
  const seenFortunes = new Set();
  const baseDay = new Date("2026-12-01T02:00:00Z");
  const day1a = buildStoreShiftOpeningFortune({ dataset: mockDataset, storeLabel: "ĐMX 275", scopeKey: "grp-18cycle", now: baseDay });
  const day1b = buildStoreShiftOpeningFortune({ dataset: mockDataset, storeLabel: "ĐMX 275", scopeKey: "grp-18cycle", now: new Date("2026-12-01T08:00:00Z") });
  assert.equal(day1a, day1b, "same day must return the exact same 1 daily fortune");
  assert.doesNotMatch(day1a, /88%|72%|Tivi \(|Máy lạnh \(|Tuấn|Ánh|1001|1002/, "must NOT contain any store competition numbers or staff names");
  seenFortunes.add(day1a.split("\n")[1]);
  for (let d = 1; d < 18; d++) {
    const dt = new Date(baseDay.getTime() + d * 86400 * 1000);
    const f = buildStoreShiftOpeningFortune({ dataset: mockDataset, storeLabel: "ĐMX 275", scopeKey: "grp-18cycle", now: dt });
    assert.doesNotMatch(f, /88%|72%|Tivi \(|Máy lạnh \(/);
    seenFortunes.add(f.split("\n")[1]);
  }
  assert.equal(seenFortunes.size, 18, "all 18 consecutive days must have 18 distinct comedy fortune styles");

  // 7. Anonymous buzz NEVER fires target milestones (removed) and stays silent before 08:00 VN
  const buzzState = {};
  const earlyMorning = new Date("2026-12-22T00:07:00Z"); // 07:07 giờ VN
  const openHours = new Date("2026-12-22T03:00:00Z"); // 10:00 giờ VN
  const buzzEarly = detectAnonymousGroupBuzz({ dataset: mockDataset, storeKey: "u1:s1", storeLabel: "ĐMX 275", buzzState, now: earlyMorning });
  assert.equal(buzzEarly.length, 0, "must not fire before 08:00 VN");
  const buzzNoTarget = detectAnonymousGroupBuzz({ dataset: mockDataset, storeKey: "u1:s1", storeLabel: "ĐMX 275", buzzState, now: openHours });
  assert.equal(buzzNoTarget.length, 0, "target milestones removed — must not fire 50%/80%/100% target messages");
});

test("Bot VPS scheduler respects choPhepBaoSucKhoeTrongNhom: true sends /sk directly to group without DM/teaser; false sends via DM + teaser", async () => {
  const { mkdtemp, cp, writeFile, readFile, rm } = await import("node:fs/promises");
  const { tmpdir } = await import("node:os");
  const { join, dirname } = await import("node:path");
  const { fileURLToPath } = await import("node:url");
  const { spawnSync } = await import("node:child_process");

  const srcDir = dirname(fileURLToPath(import.meta.url));
  const runScenario = async (allowGroupSk) => {
    const folder = await mkdtemp(join(tmpdir(), "dmx-vps-group-sk-"));
    try {
      for (const file of ["scheduler.mjs", "mentions.mjs", "state-store.mjs", "staff-commands.mjs", "ai-reports.mjs", "gemini-scanner.mjs"]) {
        await cp(join(srcDir, file), join(folder, file));
      }

      const now = Date.now();
      const stateFile = join(folder, "state.json");
      await writeFile(
        stateFile,
        JSON.stringify({
          groupBinders: {
            "c-grp-sk": { binderMid: "ua0000000000000000000000000000001", binderName: "QL 275", groupName: "ĐMX 275" },
          },
          groupLastSeen: {},
          groupCommandLastSeen: {
            "c-grp-sk": { createdTime: now - 60_000, messageId: "m0" },
          },
          dmCommandLastSeen: {},
          trackedMentions: [],
        })
      );

      await writeFile(
        join(folder, "renderer.mjs"),
        `
        export const CORE_REPORT_TYPES = ["luyke_du_kien"];
        export function listEmployeeHealthTypes() { return []; }
        export function normalizeReportType(v) { return String(v || "").trim().toLowerCase(); }
        export function mergeMonthDataset(days, store) {
          return {
            empty: false,
            ngay: days[0]?.ngay || "2026-12-17",
            tenSieuThi: store?.ten_sieu_thi || "",
            maSieuThi: store?.ma_sieu_thi || "",
            caiDat: store?.cai_dat || {},
            duLieu: days[0]?.du_lieu || {},
          };
        }
        export async function renderReportJpeg(type) {
          return { reportType: type, date: "2026-12-17", buffer: Buffer.from("fake-jpg-" + type), text: type };
        }
      `
      );

      await writeFile(
        join(folder, "api.mjs"),
        `
        export function isVpsR2UploadConfigured() { return false; }
        export async function uploadRenderedImageToR2() { return { ok: false, skipped: true }; }
        export async function vpsFetchSchedulesAndReminders() {
          return {
            schedules: [],
            reminders: [],
            groups: [
              { line_group_id: "c-grp-sk", nguoi_dung_id: "uid-275", sieu_thi_id: "sid-275", ten_nhom: "Nhóm ĐMX 275" },
            ],
            stores: [
              { nguoi_dung_id: "uid-275", sieu_thi_id: "sid-275", ma_sieu_thi: "275QT", ten_sieu_thi: "ĐMX 275 Quang Trung" },
            ],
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
              id: "sid-275",
              ma_sieu_thi: "275QT",
              ten_sieu_thi: "ĐMX 275 Quang Trung",
              cai_dat: {
                choPhepBaoSucKhoeTrongNhom: ${allowGroupSk ? "true" : "false"},
                lenhBotNhanVienDuocDung: ["sk", "dt", "rt", "myid"],
                danhSachNhanVien: [
                  { maNV: "24939", hoTen: "Phan Hoàng Sơn", taiKhoanLine: "ub0000000000000000000000000000099" },
                ],
              },
            },
            days: [{
              ngay: "2026-12-17",
              du_lieu: {
                doanhThuNhanVien: [
                  { maNV: "24939", hoTen: "Phan Hoàng Sơn", doanhThuQD: 210.5, target: 200, soLuong: 25 },
                ],
              },
            }],
          };
        }
      `
      );

      await writeFile(
        join(folder, "client.mjs"),
        `
        import { appendFileSync } from "node:fs";
        const sentTexts = [];
        const sentImages = [];
        process.on("exit", () => appendFileSync(process.env.DMX_TEST_OUT, JSON.stringify({ sentTexts, sentImages }) + "\\n"));
        const now = ${now};
        export async function createLineClient() {
          const chat = {
            mid: "c-grp-sk",
            name: "Nhóm ĐMX 275",
            raw: { extra: { groupExtra: { memberMids: { u_bot: 1, ub0000000000000000000000000000099: 1 } } } },
            fetchMessages: async () => [
              {
                id: "m-sk-1",
                text: "/sk",
                from: { id: "ub0000000000000000000000000000099" },
                raw: { id: "m-sk-1", from: "ub0000000000000000000000000000099", createdTime: now - 10_000 },
                createdTime: now - 10_000,
              },
            ],
            send: async (input) => {
              sentTexts.push({ to: "c-grp-sk", text: typeof input === "string" ? input : input?.text || "" });
              return {};
            },
          };
          return {
            base: {
              profile: { mid: "u_bot" },
              talk: {
                getAllChatMids: async () => ({ invitedChatMids: [] }),
                getAllContactIds: async () => ["ub0000000000000000000000000000099"],
                getContacts: async () => [
                  { mid: "ub0000000000000000000000000000099", displayName: "QNG/275/Sơn/24939" },
                ],
                getRecentMessagesV2: async () => [],
                sendMessage: async (input) => { sentTexts.push(input); return {}; },
              },
              obs: {
                uploadMediaByE2EE: async (input) => { sentImages.push({ to: input.to, filename: input.filename }); return {}; },
              },
            },
            client: { fetchJoinedChats: async () => [chat] },
          };
        }
      `
      );

      const output = join(folder, "result.jsonl");
      const run = spawnSync(process.execPath, [join(folder, "scheduler.mjs"), "--once"], {
        encoding: "utf8",
        env: { ...process.env, DMX_TEST_OUT: output, DMX_STATE_PATH: stateFile },
        timeout: 10_000,
      });
      assert.equal(run.status, 0, run.stderr);
      return JSON.parse((await readFile(output, "utf8")).trim());
    } finally {
      if (dirname(folder) === tmpdir()) await rm(folder, { recursive: true, force: true });
    }
  };

  // 1. Khi bật choPhepBaoSucKhoeTrongNhom = true -> gửi ảnh + caption thẳng vào nhóm c-grp-sk, KHÔNG gửi DM
  const resPublic = await runScenario(true);
  assert.equal(resPublic.sentImages.length, 1);
  assert.equal(resPublic.sentImages[0].to, "c-grp-sk");
  assert.equal(resPublic.sentTexts.filter((m) => m.to === "ub0000000000000000000000000000099").length, 0);
  const grpPublicTexts = resPublic.sentTexts.filter((m) => m.to === "c-grp-sk");
  assert.equal(grpPublicTexts.length, 1);
  assert.match(grpPublicTexts[0].text, /Hồ sơ sức khỏe cá nhân: Phan Hoàng Sơn/);

  // 2. Khi tắt choPhepBaoSucKhoeTrongNhom = false -> gửi ảnh + caption qua DM, nhóm chỉ nhận teaser
  const resPrivate = await runScenario(false);
  assert.equal(resPrivate.sentImages.length, 1);
  assert.equal(resPrivate.sentImages[0].to, "ub0000000000000000000000000000099");
  assert.equal(resPrivate.sentTexts.filter((m) => m.to === "ub0000000000000000000000000000099").length, 1);
  const grpPrivateTexts = resPrivate.sentTexts.filter((m) => m.to === "c-grp-sk");
  assert.equal(grpPrivateTexts.length, 1);
  assert.doesNotMatch(grpPrivateTexts[0].text, /Hồ sơ sức khỏe cá nhân/);
});


