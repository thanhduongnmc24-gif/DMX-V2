import test from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtemp, readFile, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

import {
  buildMentionPayload,
  extractIncomingMentions,
  formatUnrepliedPrivateReport,
} from "./mentions.mjs";
import {
  computeEmployeeHealth,
  formatShortEmployeeNames,
  mergeMonthDataset,
  renderReportSvg,
  resolveStoreDisplayName,
  splitIntoThreeBalancedColumns,
} from "./renderer.mjs";

const srcDir = dirname(fileURLToPath(import.meta.url));
const rendererReExport = `export * from ${JSON.stringify(pathToFileURL(join(srcDir, "renderer.mjs")).href)};\n`;

test("buildMentionPayload builds LINE MENTION metadata for @all and individual members (including diacritic-insensitive & longest-first)", () => {
  const members = [
    { mid: "u_an", displayName: "Nguyễn Văn An" },
    { mid: "u_anh", displayName: "Nguyễn Văn Anh" },
    { mid: "u_linh", displayName: "Đỗ Mỹ Linh", overrideName: "Linh ĐMX" },
  ];

  // 1. @all + exact member + diacritic-insensitive member + email must NOT trigger mention
  const text = "@all Nhờ @Nguyễn Văn Anh và @Do My Linh kiểm tra email test@all.com nhé!";
  const res = buildMentionPayload(text, members);
  assert.equal(res.mentionees.length, 3);
  assert.deepEqual(res.mentionees[0], { S: "0", E: "4", A: "1" });
  assert.equal(text.substring(Number(res.mentionees[1].S), Number(res.mentionees[1].E)), "@Nguyễn Văn Anh");
  assert.equal(res.mentionees[1].M, "u_anh");
  assert.equal(text.substring(Number(res.mentionees[2].S), Number(res.mentionees[2].E)), "@Do My Linh");
  assert.equal(res.mentionees[2].M, "u_linh");

  const metaParsed = JSON.parse(res.contentMetadata.MENTION);
  assert.equal(metaParsed.MENTIONEES.length, 3);

  // 2. Plain text without mentions returns contentMetadata = undefined
  const plain = buildMentionPayload("Báo cáo doanh thu sáng nay", members);
  assert.equal(plain.contentMetadata, undefined);
  assert.deepEqual(plain.mentionees, []);
});

test("extractIncomingMentions handles individual tags and @all (excluding sender and bot)", () => {
  const allMsg = {
    from: { id: "u_mgr" },
    text: "@all báo cáo gấp",
    raw: {
      id: "m1",
      from: "u_mgr",
      createdTime: 1_700_000_000_000,
      contentMetadata: { MENTION: JSON.stringify({ MENTIONEES: [{ S: "0", E: "4", A: "1" }] }) },
    },
  };
  const exAll = extractIncomingMentions(allMsg, ["u_mgr", "u_bot", "u_nv1", "u_nv2"], "u_bot");
  assert.equal(exAll.isAll, true);
  assert.deepEqual(exAll.targetMids, ["u_nv1", "u_nv2"]);

  const dm = formatUnrepliedPrivateReport(
    {
      groupName: "DMX 275",
      senderName: "Quản Lý",
      text: "@all báo cáo gấp",
      isAll: true,
      targetMids: ["u_nv1", "u_nv2"],
      createdAt: 1_700_000_000_000,
      waitMinutes: 15,
    },
    { groupName: "DMX 275", senderName: "Quản Lý", missingNames: ["Nhân Viên 02"] }
  );
  assert.match(dm, /BÁO CÁO CHƯA TRẢ LỜI \(sau 15 phút\)/);
  assert.match(dm, /@all báo cáo gấp/);
  assert.match(dm, /• Nhân Viên 02/);
  assert.match(dm, /Đã phản hồi: 1\/2 người/);
});

test("scheduled custom text with @all and @member sends MENTION metadata without loading report data", async () => {
  const folder = await mkdtemp(join(tmpdir(), "dmx-text-schedule-"));
  try {
    for (const file of ["scheduler.mjs", "mentions.mjs", "state-store.mjs", "staff-commands.mjs"]) {
      const content = await readFile(join(srcDir, file), "utf8");
      await writeFile(join(folder, file), content);
    }
    await writeFile(join(folder, "renderer.mjs"), rendererReExport);
    await writeFile(join(folder, "api.mjs"), `
      import { appendFileSync } from "node:fs";
      let marked = 0;
      process.on("exit", () => appendFileSync(process.env.DMX_TEST_OUT, JSON.stringify({ marked }) + "\\n"));
      export function isVpsR2UploadConfigured() { return false; }
      export async function uploadRenderedImageToR2() { return { ok: false, skipped: true }; }
      export async function vpsFetchSchedulesAndReminders() {
        return {
          reminders: [],
          schedules: [{
            id: "schedule-1", line_group_id: "c-test", nguoi_dung_id: "user-1", sieu_thi_id: "store-1",
            gio: "00:00", cac_thu: [1,2,3,4,5,6,7], lan_gui_cuoi: null, kieu_gui: "text",
            cac_noi_dung: ["dmx_text_v1:" + process.env.DMX_TEST_TEXT],
            dmx_line_nhom: { ten_nhom: "Test" }
          }]
        };
      }
      export async function vpsCheckScheduleActive() { return true; }
      export async function vpsMarkScheduleSent() { marked++; }
      export async function vpsBindGroup() { throw new Error("Unexpected"); }
      export async function vpsCheckSentImage() { throw new Error("Unexpected"); }
      export async function vpsMarkSentImage() { throw new Error("Unexpected"); }
      export async function vpsLoadStoreDataset() { throw new Error("Unexpected report data request"); }
      export async function vpsFetchSyncCandidates() { return []; }
    `);
    await writeFile(join(folder, "client.mjs"), `
      import { appendFileSync } from "node:fs";
      const sent = [];
      process.on("exit", () => appendFileSync(process.env.DMX_TEST_OUT, JSON.stringify({ sent }) + "\\n"));
      export async function createLineClient() {
        const chat = {
          mid: "c-test",
          name: "Test",
          raw: { extra: { groupExtra: { memberMids: { u_nv1: 1, u_bot: 1 } } } },
          fetchMessages: async () => []
        };
        return {
          base: {
            profile: { mid: "u_bot" },
            talk: {
              getAllChatMids: async () => ({ invitedChatMids: [] }),
              getContacts: async () => [{ mid: "u_nv1", displayName: "Trần Nam" }],
              sendMessage: async input => { sent.push(input); return {}; }
            }
          },
          client: { fetchJoinedChats: async () => [chat] }
        };
      }
    `);

    const output = join(folder, "result.jsonl");
    const stateFile = join(folder, "state.json");
    const message = "@all Nhờ @Trần Nam gửi báo cáo sáng 09:30 🟢";
    const run = spawnSync(process.execPath, [join(folder, "scheduler.mjs"), "--once"], {
      encoding: "utf8",
      env: { ...process.env, DMX_TEST_TEXT: message, DMX_TEST_OUT: output, DMX_STATE_PATH: stateFile },
      timeout: 10_000,
    });
    assert.equal(run.status, 0, run.stderr);
    assert.match(run.stdout, /SENT_SCHEDULE=schedule-1/);
    const events = (await readFile(output, "utf8")).trim().split("\n").map(JSON.parse);
    const sent = events.find((event) => event.sent)?.sent;
    assert.equal(sent.length, 1);
    assert.equal(sent[0].to, "c-test");
    assert.equal(sent[0].text, message);
    const meta = JSON.parse(sent[0].contentMetadata.MENTION);
    assert.deepEqual(meta.MENTIONEES, [
      { S: "0", E: "4", A: "1" },
      { S: "9", E: "18", M: "u_nv1" },
    ]);
    assert.equal(events.find((event) => "marked" in event)?.marked, 1);
  } finally {
    if (dirname(folder) === tmpdir()) await rm(folder, { recursive: true, force: true });
  }
});

test("overdue mention reminder is sent ONLY via private DM to the account that bound the group (never to the group)", async () => {
  const folder = await mkdtemp(join(tmpdir(), "dmx-mention-dm-"));
  try {
    for (const file of ["scheduler.mjs", "mentions.mjs", "state-store.mjs", "staff-commands.mjs"]) {
      const content = await readFile(join(srcDir, file), "utf8");
      await writeFile(join(folder, file), content);
    }
    await writeFile(join(folder, "renderer.mjs"), rendererReExport);

    const stateFile = join(folder, "state.json");
    const past = Date.now() - 40 * 60_000;
    await writeFile(
      stateFile,
      JSON.stringify({
        groupBinders: {
          "c-grp": { binderMid: "u_binder", binderName: "Chủ Nhóm", groupName: "Siêu Thị 275", boundAt: past },
        },
        groupLastSeen: {
          "c-grp": { createdTime: past - 5000, messageId: "m0" },
        },
        trackedMentions: [],
      })
    );

    await writeFile(join(folder, "api.mjs"), `
      export function isVpsR2UploadConfigured() { return false; }
      export async function uploadRenderedImageToR2() { return { ok: false, skipped: true }; }
      export async function vpsFetchSchedulesAndReminders() {
        return {
          reminders: [{ line_group_id: "c-grp", bat_nhac_phan_hoi: true, so_phut_cho: 10 }],
          schedules: [],
        };
      }
      export async function vpsCheckScheduleActive() { return false; }
      export async function vpsMarkScheduleSent() {}
      export async function vpsBindGroup() { throw new Error("Unexpected"); }
      export async function vpsCheckSentImage() { return null; }
      export async function vpsMarkSentImage() {}
      export async function vpsLoadStoreDataset() { return { store: null, days: [] }; }
      export async function vpsFetchSyncCandidates() { return []; }
    `);

    await writeFile(join(folder, "client.mjs"), `
      import { appendFileSync } from "node:fs";
      const sent = [];
      process.on("exit", () => appendFileSync(process.env.DMX_TEST_OUT, JSON.stringify({ sent }) + "\\n"));
      export async function createLineClient() {
        const tTag = Number(process.env.DMX_TAG_TIME);
        const chat = {
          mid: "c-grp",
          name: "Siêu Thị 275",
          raw: { extra: { groupExtra: { memberMids: { u_binder: 1, u_nv1: 1, u_nv2: 1, u_bot: 1 } } } },
          fetchMessages: async () => [
            {
              isMyMessage: false,
              from: { id: "u_binder" },
              text: "@NV Một @NV Hai kiểm tra tồn kho giúp anh",
              raw: {
                id: "m1",
                from: "u_binder",
                createdTime: tTag,
                contentMetadata: {
                  MENTION: JSON.stringify({
                    MENTIONEES: [
                      { S: "0", E: "7", M: "u_nv1" },
                      { S: "8", E: "15", M: "u_nv2" }
                    ]
                  })
                }
              }
            },
            {
              isMyMessage: false,
              from: { id: "u_nv1" },
              text: "Dạ em đã kiểm tra xong ạ",
              raw: { id: "m2", from: "u_nv1", createdTime: tTag + 60_000, contentMetadata: {} }
            }
          ]
        };
        return {
          base: {
            profile: { mid: "u_bot" },
            talk: {
              getAllChatMids: async () => ({ invitedChatMids: [] }),
              getContacts: async () => [
                { mid: "u_binder", displayName: "Chủ Nhóm" },
                { mid: "u_nv1", displayName: "NV Một" },
                { mid: "u_nv2", displayName: "NV Hai" }
              ],
              sendMessage: async input => { sent.push(input); return {}; }
            }
          },
          client: { fetchJoinedChats: async () => [chat] }
        };
      }
    `);

    const output = join(folder, "result.jsonl");
    const run = spawnSync(process.execPath, [join(folder, "scheduler.mjs"), "--once"], {
      encoding: "utf8",
      env: { ...process.env, DMX_TEST_OUT: output, DMX_STATE_PATH: stateFile, DMX_TAG_TIME: String(past) },
      timeout: 10_000,
    });
    assert.equal(run.status, 0, run.stderr);
    const events = (await readFile(output, "utf8")).trim().split("\n").map(JSON.parse);
    const sent = events.find((e) => e.sent)?.sent || [];

    // Đảm bảo CHỈ gửi 1 tin nhắn RIÊNG tới u_binder (tuyệt đối không gửi vào nhóm c-grp!)
    assert.equal(sent.length, 1);
    assert.equal(sent[0].to, "u_binder");
    assert.match(sent[0].text, /Siêu Thị 275/);
    assert.match(sent[0].text, /kiểm tra tồn kho giúp anh/);
    assert.match(sent[0].text, /• NV Hai/);
    assert.doesNotMatch(sent[0].text, /• NV Một/);
    assert.match(sent[0].text, /Đã phản hồi: 1\/2 người/);
  } finally {
    if (dirname(folder) === tmpdir()) await rm(folder, { recursive: true, force: true });
  }
});

test("VPS scheduler ignores legacy OA C... schedules and excludes botMid when resolving same-name @mentions", async () => {
  const folder = await mkdtemp(join(tmpdir(), "dmx-vps-filter-"));
  try {
    for (const file of ["scheduler.mjs", "mentions.mjs", "state-store.mjs", "staff-commands.mjs"]) {
      const content = await readFile(join(srcDir, file), "utf8");
      await writeFile(join(folder, file), content);
    }
    await writeFile(join(folder, "renderer.mjs"), rendererReExport);
    await writeFile(join(folder, "api.mjs"), `
      export function isVpsR2UploadConfigured() { return false; }
      export async function uploadRenderedImageToR2() { return { ok: false, skipped: true }; }
      export async function vpsFetchSchedulesAndReminders() {
        return {
          reminders: [],
          schedules: [
            {
              id: "oa-legacy", line_group_id: "Cb38e46aef1a5d6ea3022ec2d327fafd2", nguoi_dung_id: "u1", sieu_thi_id: "s1",
              gio: "00:00", cac_thu: [1,2,3,4,5,6,7], lan_gui_cuoi: null, kieu_gui: "text",
              cac_noi_dung: ["dmx_text_v1:Should be ignored by VPS"],
              dmx_line_nhom: { ten_nhom: "Test bot OA" }
            },
            {
              id: "vps-1", line_group_id: "c13c9aba029c5142d0f414b0c22a888d9", nguoi_dung_id: "u1", sieu_thi_id: "s1",
              gio: "00:00", cac_thu: [1,2,3,4,5,6,7], lan_gui_cuoi: null, kieu_gui: "text",
              cac_noi_dung: ["dmx_text_v1:Test tag @BOT nhé"],
              dmx_line_nhom: { ten_nhom: "Test bot" }
            }
          ]
        };
      }
      export async function vpsCheckScheduleActive() { return true; }
      export async function vpsMarkScheduleSent() {}
      export async function vpsBindGroup() { throw new Error("Unexpected"); }
      export async function vpsCheckSentImage() { return null; }
      export async function vpsMarkSentImage() {}
      export async function vpsLoadStoreDataset() { return { store: null, days: [] }; }
      export async function vpsFetchSyncCandidates() { return []; }
    `);
    await writeFile(join(folder, "client.mjs"), `
      import { appendFileSync } from "node:fs";
      const sent = [];
      process.on("exit", () => appendFileSync(process.env.DMX_TEST_OUT, JSON.stringify({ sent }) + "\\n"));
      export async function createLineClient() {
        const chat = {
          mid: "c13c9aba029c5142d0f414b0c22a888d9",
          name: "Test bot",
          raw: { extra: { groupExtra: { memberMids: { u_self_bot: 1, u_other_bot: 1 } } } },
          fetchMessages: async () => []
        };
        return {
          base: {
            profile: { mid: "u_self_bot" },
            talk: {
              getAllChatMids: async () => ({ invitedChatMids: [] }),
              getContacts: async () => [
                { mid: "u_self_bot", displayName: "BOT" },
                { mid: "u_other_bot", displayName: "BOT" }
              ],
              sendMessage: async input => { sent.push(input); return {}; }
            }
          },
          client: { fetchJoinedChats: async () => [chat] }
        };
      }
    `);

    const output = join(folder, "result.jsonl");
    const stateFile = join(folder, "state.json");
    const run = spawnSync(process.execPath, [join(folder, "scheduler.mjs"), "--once"], {
      encoding: "utf8",
      env: { ...process.env, DMX_TEST_OUT: output, DMX_STATE_PATH: stateFile },
      timeout: 10_000,
    });
    assert.equal(run.status, 0, run.stderr);
    assert.equal(run.stderr, "");
    assert.match(run.stdout, /SENT_SCHEDULE=vps-1/);
    assert.doesNotMatch(run.stdout, /oa-legacy/);
    const events = (await readFile(output, "utf8")).trim().split("\n").map(JSON.parse);
    const sent = events.find((e) => e.sent)?.sent || [];
    assert.equal(sent.length, 1);
    assert.equal(sent[0].to, "c13c9aba029c5142d0f414b0c22a888d9");
    const meta = JSON.parse(sent[0].contentMetadata.MENTION);
    assert.deepEqual(meta.MENTIONEES, [{ S: "9", E: "13", M: "u_other_bot" }]);
  } finally {
    if (dirname(folder) === tmpdir()) await rm(folder, { recursive: true, force: true });
  }
});

test("VPS LINE account itself can bind a group with /gannhom and receive overdue mention reports in /kenhbaorieng", async () => {
  const folder = await mkdtemp(join(tmpdir(), "dmx-self-bind-"));
  try {
    for (const file of ["scheduler.mjs", "mentions.mjs", "state-store.mjs", "staff-commands.mjs"]) {
      const content = await readFile(join(srcDir, file), "utf8");
      await writeFile(join(folder, file), content);
    }
    await writeFile(join(folder, "renderer.mjs"), rendererReExport);

    const stateFile = join(folder, "state.json");
    const past = Date.now() - 35 * 60_000;
    await writeFile(
      stateFile,
      JSON.stringify({
        groupBinders: {},
        groupLastSeen: {
          "c-work": { createdTime: past - 5000, messageId: "m0" },
        },
        trackedMentions: [],
        selfReportChannel: null,
      })
    );

    await writeFile(join(folder, "api.mjs"), `
      import { createHash } from "node:crypto";
      const validHash = createHash("sha256").update("654321").digest("hex");
      let codeUsed = false;
      export function isVpsR2UploadConfigured() { return false; }
      export async function uploadRenderedImageToR2() { return { ok: false, skipped: true }; }
      export async function vpsFetchSchedulesAndReminders() {
        return {
          reminders: [{ line_group_id: "c-work", bat_nhac_phan_hoi: true, so_phut_cho: 10 }],
          schedules: [],
        };
      }
      export async function vpsBindGroup({ maHash }) {
        if (!codeUsed && maHash === validHash) {
          codeUsed = true;
          return { nguoiDungId: "user-1" };
        }
        throw new Error("Mã gắn nhóm không đúng hoặc đã hết hạn.");
      }
      export async function vpsCheckScheduleActive() { return false; }
      export async function vpsMarkScheduleSent() {}
      export async function vpsCheckSentImage() { return null; }
      export async function vpsMarkSentImage() {}
      export async function vpsLoadStoreDataset() { return { store: null, days: [] }; }
      export async function vpsFetchSyncCandidates() { return []; }
    `);

    await writeFile(join(folder, "client.mjs"), `
      import { appendFileSync } from "node:fs";
      const sent = [];
      process.on("exit", () => appendFileSync(process.env.DMX_TEST_OUT, JSON.stringify({ sent }) + "\\n"));
      export async function createLineClient() {
        const tTag = Number(process.env.DMX_TAG_TIME);
        const privateChat = {
          mid: "c-private-memo",
          name: "Báo cáo riêng DMX",
          raw: { extra: { groupExtra: { memberMids: { u_bot: 1 } } } },
          fetchMessages: async () => [
            { isMyMessage: true, from: { id: "u_bot" }, text: "/kenhbaorieng", raw: { id: "pm1", from: "u_bot", createdTime: tTag - 10_000 } }
          ]
        };
        const workChat = {
          mid: "c-work",
          name: "Test bot",
          raw: { extra: { groupExtra: { memberMids: { u_bot: 1, u_nv1: 1 } } } },
          fetchMessages: async () => [
            { isMyMessage: true, from: { id: "u_bot" }, text: "/gannhom 654321", raw: { id: "w0", from: "u_bot", createdTime: tTag - 6000 } },
            {
              isMyMessage: true,
              from: { id: "u_bot" },
              text: "@NV Một phản hồi giúp nhé",
              raw: {
                id: "w1",
                from: "u_bot",
                createdTime: tTag,
                contentMetadata: { MENTION: JSON.stringify({ MENTIONEES: [{ S: "0", E: "7", M: "u_nv1" }] }) }
              }
            }
          ]
        };
        return {
          base: {
            profile: { mid: "u_bot" },
            talk: {
              getAllChatMids: async () => ({ invitedChatMids: [] }),
              getContacts: async () => [{ mid: "u_bot", displayName: "BOT" }, { mid: "u_nv1", displayName: "NV Một" }],
              sendMessage: async input => { sent.push(input); return {}; }
            }
          },
          client: { fetchJoinedChats: async () => [privateChat, workChat] }
        };
      }
    `);

    const output = join(folder, "result.jsonl");
    const run = spawnSync(process.execPath, [join(folder, "scheduler.mjs"), "--once"], {
      encoding: "utf8",
      env: { ...process.env, DMX_TEST_OUT: output, DMX_STATE_PATH: stateFile, DMX_TAG_TIME: String(past) },
      timeout: 10_000,
    });
    assert.equal(run.status, 0, run.stderr);
    const events = (await readFile(output, "utf8")).trim().split("\n").map(JSON.parse);
    const sent = events.find((e) => e.sent)?.sent || [];

    // 1. Kênh báo riêng nhận xác nhận + báo cáo gắn nhóm + báo cáo chưa trả lời
    const reportMsg = sent.find((m) => m.to === "c-private-memo" && /BÁO CÁO CHƯA TRẢ LỜI/.test(m.text));
    assert.ok(reportMsg, "Expected overdue mention report in private channel c-private-memo");
    assert.match(reportMsg.text, /• NV Một/);

    // 2. Nhóm công việc c-work CHỈ nhận thông báo ngắn gọn "Gắn nhóm thành công", TUYỆT ĐỐI không nhận báo cáo chưa trả lời!
    assert.equal(
      sent.some((m) => m.to === "c-work" && m.text === "Gắn nhóm thành công"),
      true
    );
    assert.equal(
      sent.some((m) => m.to === "c-work" && /BÁO CÁO CHƯA TRẢ LỜI/.test(m.text)),
      false
    );
  } finally {
    if (dirname(folder) === tmpdir()) await rm(folder, { recursive: true, force: true });
  }
});

test("VPS scheduler renders JPEG report images natively on VPS (without any pre-uploaded image URL from iOS app)", async () => {
  const folder = await mkdtemp(join(tmpdir(), "dmx-vps-render-"));
  const todayVN = new Intl.DateTimeFormat("en-CA", {
    timeZone: "Asia/Ho_Chi_Minh",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).format(new Date());
  const [tY, tM, tD] = todayVN.split("-");
  const todayVNLabel = `${tD}/${tM}/${tY}`;
  try {
    for (const file of ["scheduler.mjs", "mentions.mjs", "state-store.mjs", "staff-commands.mjs"]) {
      const content = await readFile(join(srcDir, file), "utf8");
      await writeFile(join(folder, file), content);
    }
    await writeFile(join(folder, "renderer.mjs"), rendererReExport);
    await writeFile(join(folder, "api.mjs"), `
      export function isVpsR2UploadConfigured() { return false; }
      export async function uploadRenderedImageToR2() { return { ok: false, skipped: true }; }
      export async function vpsFetchSchedulesAndReminders() {
        return {
          reminders: [],
          schedules: [{
            id: "img-sched-1", line_group_id: "c-render", nguoi_dung_id: "u1", sieu_thi_id: "s1",
            gio: "00:00", cac_thu: [1,2,3,4,5,6,7], lan_gui_cuoi: null, kieu_gui: "anh",
            cac_noi_dung: ["luyke_du_kien"],
            dmx_line_nhom: { ten_nhom: "Test Render" }
          }]
        };
      }
      export async function vpsCheckScheduleActive() { return true; }
      export async function vpsMarkScheduleSent() {}
      export async function vpsBindGroup() { throw new Error("Unexpected"); }
      export async function vpsCheckSentImage() { return null; }
      export async function vpsMarkSentImage() {}
      export async function vpsLoadStoreDataset() {
        return {
          store: { id: "s1", nguoi_dung_id: "u1", ma_sieu_thi: "275", ten_sieu_thi: "275 Quang Trung", cai_dat: { soCotXuatAnh: 3 } },
          days: [{
            ngay: "${todayVN}",
            ngay_cap_nhat: "${todayVN}T00:10:00Z",
            du_lieu: {
              thongTinDonVi: "ĐMX 275 QUANG TRUNG",
              doanhThu: { doanhThuThuc: 420, doanhThuQuyDoi: 510, targetThuc: 400, targetQuyDoi: 500, duKienQuyDoi: 5200, phanTramTraGop: 35 },
              danhSachThiDua: [{ tenNganhHang: "Tivi", thucHien: 10, target: 8, phanTramDuBaoGoc: 125, duKienGoc: 10 }]
            }
          }]
        };
      }
      export async function vpsFetchSyncCandidates() { return []; }
    `);
    await writeFile(join(folder, "client.mjs"), `
      import { appendFileSync } from "node:fs";
      const uploaded = [];
      const sent = [];
      process.on("exit", () => appendFileSync(process.env.DMX_TEST_OUT, JSON.stringify({ uploaded, sent }) + "\\n"));
      export async function createLineClient() {
        const chat = {
          mid: "c-render",
          name: "Test Render",
          raw: { extra: { groupExtra: { memberMids: { u_bot: 1 } } } },
          fetchMessages: async () => []
        };
        return {
          base: {
            profile: { mid: "u_bot" },
            obs: {
              uploadMediaByE2EE: async ({ data, oType, to, filename }) => {
                const buf = Buffer.from(await data.arrayBuffer());
                uploaded.push({ to, oType, filename, bytes: buf.length, isJpeg: buf[0] === 0xff && buf[1] === 0xd8 && buf[2] === 0xff });
              }
            },
            talk: {
              getAllChatMids: async () => ({ invitedChatMids: [] }),
              getContacts: async () => [],
              sendMessage: async input => { sent.push(input); return {}; }
            }
          },
          client: { fetchJoinedChats: async () => [chat] }
        };
      }
    `);

    const output = join(folder, "result.jsonl");
    const stateFile = join(folder, "state.json");
    const run = spawnSync(process.execPath, [join(folder, "scheduler.mjs"), "--once"], {
      encoding: "utf8",
      env: {
        ...process.env,
        NODE_PATH: join(srcDir, "..", "node_modules"),
        DMX_TEST_OUT: output,
        DMX_STATE_PATH: stateFile,
      },
      timeout: 15_000,
    });
    assert.equal(run.status, 0, run.stderr);
    assert.match(run.stdout, /VPS_RENDERED_AND_SENT=img-sched-1/);
    const events = (await readFile(output, "utf8")).trim().split("\n").map(JSON.parse);
    const ev = events.find((e) => e.uploaded);
    assert.equal(ev.uploaded.length, 1);
    assert.equal(ev.uploaded[0].to, "c-render");
    assert.equal(ev.uploaded[0].isJpeg, true);
    assert.ok(ev.uploaded[0].bytes > 10_000, "Rendered JPEG should be >10KB");
    assert.equal(ev.sent.length, 1);
    assert.ok(ev.sent[0].text.includes(todayVNLabel), `Expected ${todayVNLabel} in ${ev.sent[0].text}`);
  } finally {
    if (dirname(folder) === tmpdir()) await rm(folder, { recursive: true, force: true });
  }
});

test("mergeMonthDataset isolates months strictly on day 1 rollover and computeEmployeeHealth parses category->maNV matrix without DT Thực", () => {
  const storeRow = {
    ma_sieu_thi: "DMX275",
    ten_sieu_thi: "ĐMX 275",
    cai_dat: {
      danhSachNhanVien: [
        { maNV: "285688", hoTen: "Lê Tuấn" },
        { maNV: "280417", hoTen: "Huỳnh Thành Đạt" },
      ],
    },
  };
  const dayRows = [
    {
      ngay: "2026-11-30",
      ngay_cap_nhat: "2026-11-30T14:00:00Z",
      du_lieu: {
        doanhThu: { doanhThuThuc: 11000, doanhThuQuyDoi: 14930, targetQuyDoi: 14000 },
        danhSachThiDua: [{ tenNganhHang: "Tivi", tenNganhHangGoc: "T11 - Tivi", thucHien: 120, target: 100 }],
        doanhThuNhanVien: [{ maNV: "285688", hoTen: "Lê Tuấn", doanhThuQD: 1850, soLuong: 42 }],
        thiDuaNhanVien: { tivi: { "285688": 60, "280417": 60, __target_ca_nhan__: 50 } },
      },
    },
  ];

  // 1. On Dec 1 (no Dec rows yet), targetMonth "2026-12" resets cumulative data cleanly to 0 (no Nov bleed)
  const decReset = mergeMonthDataset(dayRows, storeRow, { targetMonth: "2026-12", fallbackDate: "2026-12-01" });
  assert.equal(decReset.empty, false);
  assert.equal(decReset.ngay, "2026-12-01");
  assert.deepEqual(decReset.duLieu, {});
  assert.deepEqual(decReset.monthDays, []);

  // 2. Previous month "2026-11" stays preserved intact
  const novSaved = mergeMonthDataset(dayRows, storeRow, { targetMonth: "2026-11" });
  assert.equal(novSaved.ngay, "2026-11-30");
  assert.equal(novSaved.duLieu.doanhThu.doanhThuQuyDoi, 14930);
  assert.equal(novSaved.duLieu.doanhThuNhanVien.length, 1);

  // 3. computeEmployeeHealth must NOT treat category key "tivi" as an employee ID
  const health = computeEmployeeHealth(novSaved.duLieu, novSaved.caiDat);
  assert.deepEqual(
    health.map((h) => h.maNV).sort(),
    ["280417", "285688"]
  );
  const tuan = health.find((h) => h.maNV === "285688");
  assert.equal(tuan.mon.length, 1);
  assert.equal(tuan.mon[0].thucHien, 60);
  assert.equal(tuan.mon[0].target, 50);

  // 4. Rendered SVGs for Đổ số/Xem số & rankings must omit DOANH THU THỰC / DT THỰC
  for (const type of ["luyke_du_kien", "doanhthu_thidua_luyke", "doanhthu_thidua_realtime", "xep_hang_nv_luyke", "bieu_do_realtime_thang"]) {
    const built = renderReportSvg(type, novSaved);
    assert.ok(built?.svg, `Expected SVG for ${type}`);
    assert.doesNotMatch(built.svg, /DOANH THU THỰC|DT THỰC/i, `${type} should not render DT Thực`);
  }

  // 5. Employee competition items MUST strictly match Lũy kế danhSachThiDua (0 when deleted, no extra items from phanTramThiDuaCaNhan)
  const deletedLuyKeHealth = computeEmployeeHealth(
    {
      danhSachThiDua: [],
      thiDuaNhanVien: { tivi: { "285688": 60, __target_ca_nhan__: 50 } },
      sucKhoeBoSungNhanVien: { "285688": { phanTramThiDuaCaNhan: { TIVI: 120, TULANH: 80 } } },
    },
    storeRow.cai_dat
  );
  for (const nv of deletedLuyKeHealth) {
    assert.equal(nv.tongMon, 0, "Employee competition count must drop to 0 when Lũy kế list is empty");
    assert.equal(nv.soMonDat, 0);
  }

  const twoItemHealth = computeEmployeeHealth(
    {
      danhSachThiDua: [
        { tenNganhHang: "Tivi", tenNganhHangGoc: "T12 - Tivi", thucHien: 60, target: 100 },
        { tenNganhHang: "Máy lạnh", tenNganhHangGoc: "T12 - Máy lạnh", thucHien: 20, target: 40 },
      ],
      sucKhoeBoSungNhanVien: { "285688": { phanTramThiDuaCaNhan: { TIVI: 120, EXTRA_OLD_ITEM: 99 } } },
    },
    storeRow.cai_dat
  );
  const tuan2 = twoItemHealth.find((h) => h.maNV === "285688");
  assert.equal(tuan2.tongMon, 2, "Employee must only have the exact 2 items present in Lũy kế");
  assert.deepEqual(tuan2.mon.map((m) => m.ten).sort(), ["T12 - Máy lạnh", "T12 - Tivi"]);
});

test("computeEmployeeHealth & SVG preserve verbatim prefixes when danhSachCumTuLocBo is empty and subtract only user filter words", () => {
  const duLieu = {
    danhSachThiDua: [
      { tenNganhHang: "Loa", tenNganhHangGoc: "T12 - Loa", thucHien: 12.58, target: 40 },
      { tenNganhHang: "Tivi TCL", tenNganhHangGoc: "Q4 - Tivi TCL", thucHien: 16, target: 40 },
      { tenNganhHang: "Điện tử", tenNganhHangGoc: "T12 - Điện tử", thucHien: 50, target: 100 },
      { tenNganhHang: "CE Samsung", tenNganhHangGoc: "T12 - CE Samsung", thucHien: 30, target: 60 },
      { tenNganhHang: "Trả chậm (Không tính HC) & Ví", tenNganhHangGoc: "T12 - Trả chậm (Không tính HC) & Ví", thucHien: 100, target: 200 },
      { tenNganhHang: "Hút bụi / Máy Lọc KK / Hút ẩm", tenNganhHangGoc: "T12 - Hút bụi / Máy Lọc KK / Hút ẩm", thucHien: 40, target: 80 },
    ],
    doanhThuNhanVien: [
      { maNV: "285688", hoTen: "Lê Tuấn", doanhThuQD: 82, soLuong: 7, phanTramQuyDoi: 8.3 },
    ],
    thiDuaNhanVien: {
      "T12 LOA": { "285688": 25, "54453": 0 },
      "Q4 TIVI TCL": { "285688": 20, "54453": 0 },
      "T12 DIEN TU SAMSUNG": { "285688": 99 },
      "T12 CE SAMSUNG": { "285688": 30 },
      "TRA CHAM (KHONG TINH HC) & VI TRA SAU": { "285688": 50, "54453": 20 },
      "HUT BUI MAY LOC KK HUT AM TAO AM": { "285688": 40 },
    },
  };

  // Case 1: Empty danhSachCumTuLocBo -> KEEP user prefixes verbatim in display & still match exact raw keys
  const caiDatGiuNguyen = {
    danhSachCumTuLocBo: [],
    danhSachNhanVien: [
      { maNV: "285688", hoTen: "Lê Tuấn" },
      { maNV: "54453", hoTen: "Nguyễn Thanh Dũng" },
    ],
  };
  const healthRaw = computeEmployeeHealth(duLieu, caiDatGiuNguyen);
  const tuanRaw = healthRaw.find((h) => h.maNV === "285688");
  const dungRaw = healthRaw.find((h) => h.maNV === "54453");
  assert.ok(tuanRaw && dungRaw);
  const byName = (nv, name) => nv.mon.find((m) => m.ten === name);
  assert.equal(byName(tuanRaw, "T12 - Loa").thucHien, 25);
  assert.equal(byName(tuanRaw, "Q4 - Tivi TCL").thucHien, 20);
  assert.equal(byName(tuanRaw, "T12 - CE Samsung").thucHien, 30);
  assert.equal(byName(tuanRaw, "T12 - Trả chậm (Không tính HC) & Ví").thucHien, 50);
  assert.equal(byName(tuanRaw, "T12 - Hút bụi / Máy Lọc KK / Hút ẩm").thucHien, 40);
  // Short key "T12 - Điện tử" must NOT falsely match "T12 DIEN TU SAMSUNG"
  assert.equal(byName(tuanRaw, "T12 - Điện tử").thucHien, 0);
  assert.equal(byName(dungRaw, "T12 - Trả chậm (Không tính HC) & Ví").thucHien, 20);

  const svgRaw = renderReportSvg("sk_285688", {
    empty: false,
    ngay: "2026-12-03",
    updatedAt: "",
    capNhatLuc: "",
    donVi: "DMX 275",
    caiDat: caiDatGiuNguyen,
    duLieu,
    monthDays: [],
  });
  assert.match(svgRaw.svg, /T12 - Loa/);
  assert.match(svgRaw.svg, /Q4 - Tivi TCL/);

  // Case 2: User configures danhSachCumTuLocBo = ["T12"] -> strips ONLY "T12", keeps "Q4 - Tivi TCL" intact
  const caiDatLocT12 = { ...caiDatGiuNguyen, danhSachCumTuLocBo: ["T12"] };
  const healthFiltered = computeEmployeeHealth(duLieu, caiDatLocT12);
  const tuanLoc = healthFiltered.find((h) => h.maNV === "285688");
  assert.equal(byName(tuanLoc, "Loa").thucHien, 25);
  assert.equal(byName(tuanLoc, "Q4 - Tivi TCL").thucHien, 20);
  assert.equal(byName(tuanLoc, "CE Samsung").thucHien, 30);
  assert.equal(byName(tuanLoc, "Trả chậm (Không tính HC) & Ví").thucHien, 50);
  assert.equal(byName(tuanLoc, "Hút bụi / Máy Lọc KK / Hút ẩm").thucHien, 40);
  assert.equal(byName(tuanLoc, "Điện tử").thucHien, 0);
});

test("renderEmployeeRankingReport (Lũy kế & Realtime) mirrors iOS Staff tab: Target DT, % HT Target DT pills, all columns, TOP 3 & BOTTOM 3 marks", () => {
  const dsNV = [
    { maNV: "1001", hoTen: "Nguyễn Thị Thu Thảo" },
    { maNV: "1002", hoTen: "Nguyễn Ngọc Đầu" },
    { maNV: "1003", hoTen: "Huỳnh Tấn Thành" },
    { maNV: "1004", hoTen: "Lê Tuấn" },
    { maNV: "1005", hoTen: "Nguyễn Hoàn Điện" },
    { maNV: "1006", hoTen: "Phan Thương Vĩnh" },
    { maNV: "1007", hoTen: "Hồ Ngọc Châu Ánh" },
    { maNV: "1008", hoTen: "Võ Ngọc Vĩ" },
  ];
  const dataset = {
    empty: false,
    ngay: "2026-12-04",
    updatedAt: "2026-12-04T09:00:00Z",
    capNhatLuc: "16:00 04/12",
    donVi: "ĐMX 275 QUANG TRUNG",
    caiDat: {
      phanTramTargetLuyKe: 100,
      phanTramTargetRealtime: 120,
      danhSachNhanVien: dsNV,
      danhSachCumTuLocBo: [],
    },
    duLieu: {
      doanhThu: { doanhThuQuyDoi: 640, targetQuyDoi: 800 }, // 800 / 8 NV = 100 tr/NV
      doanhThuRealtime: { doanhThuQuyDoi: 80, targetQuyDoi: 100 }, // 100 * 1.2 / 8 = 15 tr/NV
      danhSachThiDua: [
        { tenNganhHang: "Tivi", tenNganhHangGoc: "Tivi", thucHien: 100, target: 80 },
        { tenNganhHang: "Tủ lạnh", tenNganhHangGoc: "Tủ lạnh", thucHien: 80, target: 80 },
      ],
      thiDuaNhanVien: {
        tivi: { "1001": 15, "1002": 12, "1003": 10, "1004": 8, "1005": 6, "1006": 4, "1007": 2, "1008": 0 },
        tulanh: { "1001": 14, "1002": 12, "1003": 11, "1004": 9, "1005": 7, "1006": 3, "1007": 1, "1008": 0 },
      },
      doanhThuNhanVien: [
        { maNV: "1001", hoTen: "Nguyễn Thị Thu Thảo", doanhThuQD: 138, soLuong: 12, gioCong: 48, gioCongHoTro: 4, dtQDKhoanVay: 22 },
        { maNV: "1002", hoTen: "Nguyễn Ngọc Đầu", doanhThuQD: 105, soLuong: 10, gioCong: 44, gioCongHoTro: 0, dtQDKhoanVay: 15 },
        { maNV: "1003", hoTen: "Huỳnh Tấn Thành", doanhThuQD: 89, soLuong: 11, gioCong: 40, gioCongHoTro: 2, dtQDKhoanVay: 0 },
        { maNV: "1004", hoTen: "Lê Tuấn", doanhThuQD: 82, soLuong: 7, gioCong: 38, gioCongHoTro: 0, dtQDKhoanVay: 10 },
        { maNV: "1005", hoTen: "Nguyễn Hoàn Điện", doanhThuQD: 74, soLuong: 6, gioCong: 36, gioCongHoTro: 0, dtQDKhoanVay: 0 },
        { maNV: "1006", hoTen: "Phan Thương Vĩnh", doanhThuQD: 54, soLuong: 5, gioCong: 32, gioCongHoTro: 0, dtQDKhoanVay: 0 },
        { maNV: "1007", hoTen: "Hồ Ngọc Châu Ánh", doanhThuQD: 28, soLuong: 3, gioCong: 24, gioCongHoTro: 0, dtQDKhoanVay: 0 },
        // 1008 chưa có dòng DT -> vẫn phải xuất hiện ở cuối bảng (0 DT, BOTTOM 3)
      ],
      doanhThuNhanVienRealtime: [
        { maNV: "1001", hoTen: "Nguyễn Thị Thu Thảo", doanhThuQD: 18, soLuong: 3, dtQDKhoanVay: 5 },
        { maNV: "1002", hoTen: "Nguyễn Ngọc Đầu", doanhThuQD: 13.5, soLuong: 2, dtQDKhoanVay: 0 },
        { maNV: "1003", hoTen: "Huỳnh Tấn Thành", doanhThuQD: 11, soLuong: 2, dtQDKhoanVay: 0 },
        { maNV: "1004", hoTen: "Lê Tuấn", doanhThuQD: 9, soLuong: 1, dtQDKhoanVay: 0 },
        { maNV: "1005", hoTen: "Nguyễn Hoàn Điện", doanhThuQD: 6, soLuong: 1, dtQDKhoanVay: 0 },
        { maNV: "1006", hoTen: "Phan Thương Vĩnh", doanhThuQD: 4, soLuong: 1, dtQDKhoanVay: 0 },
        { maNV: "1007", hoTen: "Hồ Ngọc Châu Ánh", doanhThuQD: 2, soLuong: 1, dtQDKhoanVay: 0 },
      ],
    },
    monthDays: [],
  };

  // 1. Lũy kế
  const lk = renderReportSvg("xep_hang_nv_luyke", dataset);
  assert.ok(lk?.svg);
  assert.match(lk.svg, /Target doanh thu: 100 tr/);
  assert.match(lk.svg, /% HOÀN THÀNH/);
  assert.match(lk.svg, /SỐ MÔN ĐẠT/);
  assert.match(lk.svg, /GIỜ CÔNG/);
  assert.match(lk.svg, /TẠI SIÊU THỊ/);
  assert.match(lk.svg, /HỖ TRỢ/);
  assert.match(lk.svg, /KHOẢN VAY/);
  assert.match(lk.svg, /138%/); // 138 / 100 = 138%
  assert.match(lk.svg, /89%/);  // 89 / 100 = 89% (amber)
  assert.match(lk.svg, /TOP 1/);
  assert.match(lk.svg, /TOP 2/);
  assert.match(lk.svg, /TOP 3/);
  assert.match(lk.svg, /BOTTOM/);
  assert.match(lk.svg, /#FCF9CE/); // Top 1 row bg
  assert.match(lk.svg, /#F1F8F6/); // Top 2 row bg
  assert.match(lk.svg, /#FCEFDC/); // Top 3 row bg
  assert.match(lk.svg, /#FDF3F2/); // Bottom N-2 row bg
  assert.match(lk.svg, /#FAE6E7/); // Bottom N-1 row bg
  assert.match(lk.svg, /#F9D3D2/); // Bottom N row bg
  assert.match(lk.svg, /Võ Ngọc Vĩ/); // NV có 0 DT vẫn nằm cuối bảng

  // 2. Realtime (100 * 120% / 8 NV = 15 tr/NV; 18 / 15 = 120%)
  const rt = renderReportSvg("xep_hang_nv_realtime", dataset);
  assert.ok(rt?.svg);
  assert.match(rt.svg, /Target doanh thu: 15 tr/);
  assert.match(rt.svg, /120%/);
  assert.match(rt.svg, /TOP 1/);
  assert.match(rt.svg, /BOTTOM/);
  assert.match(rt.svg, /#F9D3D2/);
});

test("renderEmployeeRankingReport & renderTeamHealthReport adapt to small stores (5 NV -> 1 TOP & 1 BOTTOM, not 3 TOP)", async () => {
  const { getTopBottomQuota } = await import("./renderer.mjs");
  assert.deepEqual(getTopBottomQuota(0), { topCount: 0, bottomCount: 0 });
  assert.deepEqual(getTopBottomQuota(1), { topCount: 1, bottomCount: 0 });
  assert.deepEqual(getTopBottomQuota(5), { topCount: 1, bottomCount: 1 });
  assert.deepEqual(getTopBottomQuota(6), { topCount: 2, bottomCount: 2 });
  assert.deepEqual(getTopBottomQuota(7), { topCount: 2, bottomCount: 2 });
  assert.deepEqual(getTopBottomQuota(8), { topCount: 3, bottomCount: 3 });

  const dsNV5 = [
    { maNV: "2001", hoTen: "Nhân Viên Một" },
    { maNV: "2002", hoTen: "Nhân Viên Hai" },
    { maNV: "2003", hoTen: "Nhân Viên Ba" },
    { maNV: "2004", hoTen: "Nhân Viên Bốn" },
    { maNV: "2005", hoTen: "Nhân Viên Năm" },
  ];
  const dataset5 = {
    empty: false,
    ngay: "2026-12-04",
    updatedAt: "2026-12-04T09:00:00Z",
    capNhatLuc: "16:00 04/12",
    donVi: "ĐMX MINI 5 NV",
    caiDat: {
      phanTramTargetLuyKe: 100,
      phanTramTargetRealtime: 100,
      danhSachNhanVien: dsNV5,
      danhSachCumTuLocBo: [],
    },
    duLieu: {
      doanhThu: { doanhThuQuyDoi: 300, targetQuyDoi: 500 },
      doanhThuRealtime: { doanhThuQuyDoi: 50, targetQuyDoi: 50 },
      danhSachThiDua: [
        { tenNganhHang: "Tivi", tenNganhHangGoc: "Tivi", thucHien: 50, target: 50 },
      ],
      thiDuaNhanVien: {
        tivi: { "2001": 20, "2002": 14, "2003": 10, "2004": 5, "2005": 1 },
      },
      doanhThuNhanVien: [
        { maNV: "2001", hoTen: "Nhân Viên Một", doanhThuQD: 120, soLuong: 10, gioCong: 40 },
        { maNV: "2002", hoTen: "Nhân Viên Hai", doanhThuQD: 85, soLuong: 8, gioCong: 40 },
        { maNV: "2003", hoTen: "Nhân Viên Ba", doanhThuQD: 50, soLuong: 5, gioCong: 40 },
        { maNV: "2004", hoTen: "Nhân Viên Bốn", doanhThuQD: 30, soLuong: 3, gioCong: 40 },
        { maNV: "2005", hoTen: "Nhân Viên Năm", doanhThuQD: 15, soLuong: 2, gioCong: 40 },
      ],
      doanhThuNhanVienRealtime: [
        { maNV: "2001", hoTen: "Nhân Viên Một", doanhThuQD: 20, soLuong: 2 },
        { maNV: "2002", hoTen: "Nhân Viên Hai", doanhThuQD: 13, soLuong: 1 },
        { maNV: "2003", hoTen: "Nhân Viên Ba", doanhThuQD: 9, soLuong: 1 },
        { maNV: "2004", hoTen: "Nhân Viên Bốn", doanhThuQD: 5, soLuong: 1 },
        { maNV: "2005", hoTen: "Nhân Viên Năm", doanhThuQD: 3, soLuong: 1 },
      ],
    },
    monthDays: [],
  };

  const lk5 = renderReportSvg("xep_hang_nv_luyke", dataset5);
  assert.ok(lk5?.svg);
  assert.doesNotMatch(lk5.svg, /Đánh dấu nổi bật TOP/);
  assert.match(lk5.svg, /TOP 1/);
  assert.doesNotMatch(lk5.svg, /TOP 2/);
  assert.doesNotMatch(lk5.svg, /TOP 3/);
  assert.match(lk5.svg, /#FCF9CE/);      // Hạng 1: Top 1 bg
  assert.doesNotMatch(lk5.svg, /#F1F8F6/); // Không tô màu Top 2
  assert.doesNotMatch(lk5.svg, /#FCEFDC/); // Không tô màu Top 3
  assert.match(lk5.svg, /#F9D3D2/);      // Hạng 5: Bottom 1 bg
  assert.doesNotMatch(lk5.svg, /#FAE6E7/); // Không tô màu Bottom áp chót
  assert.doesNotMatch(lk5.svg, /#FDF3F2/); // Không tô màu Bottom thứ 3 từ dưới

  const sk5 = renderReportSvg("bieu_do_suc_khoe_nv", dataset5);
  assert.ok(sk5?.svg);
  assert.match(sk5.svg, /TOP 1/);
  assert.doesNotMatch(sk5.svg, /TOP 2/);
  assert.doesNotMatch(sk5.svg, /TOP 3/);
});

test("renderSingleEmployeeHealth (sk_<maNV>) mirrors compact iOS app detail layout with 8-column competition table", () => {
  const dataset = {
    empty: false,
    ngay: "2026-12-04",
    updatedAt: "2026-12-04T09:30:00Z",
    capNhatLuc: "16:30 04/12",
    donVi: "ĐMX SIÊU THỊ MẶC ĐỊNH",
    caiDat: {
      phanTramTargetLuyKe: 120,
      hienThiNangSuatNhanVien: false,
      danhSachNhanVien: [
        { maNV: "65255", hoTen: "Nguyễn Thị Thu Thảo" },
        { maNV: "23986", hoTen: "Nguyễn Ngọc Đẩu" },
      ],
      danhSachCumTuLocBo: [],
    },
    duLieu: {
      doanhThu: { targetQuyDoi: 2000, doanhThuQuyDoi: 934, soNgayDaQua: 4, tongSoNgay: 31 },
      danhSachThiDua: [
        { tenNganhHang: "Hút bụi / Máy Lọc KK / Hút Ẩm", tenNganhHangGoc: "Hút bụi / Máy Lọc KK / Hút Ẩm", loaiChiTieu: "DT", thucHien: 81.84, target: 414.51 },
        { tenNganhHang: "Đèn NLMT", tenNganhHangGoc: "Đèn NLMT", loaiChiTieu: "SL", thucHien: 2, target: 27.5 },
        { tenNganhHang: "CE Samsung", tenNganhHangGoc: "CE Samsung", loaiChiTieu: "DT", thucHien: 87.97, target: 865 },
      ],
      thiDuaNhanVien: {
        "Hút bụi / Máy Lọc KK / Hút Ẩm": { __target_ca_nhan__: 24.38, "65255": 41.72, "23986": 10 },
        "Đèn NLMT": { __target_ca_nhan__: 1.62, "65255": 1.0, "23986": 0 },
        "CE Samsung": { __target_ca_nhan__: 50.88, "65255": 31.2, "23986": 15 },
      },
      doanhThuNhanVien: [
        { maNV: "65255", hoTen: "Nguyễn Thị Thu Thảo", doanhThuQD: 138, soLuong: 6, phanTramQuyDoi: 14, gioCong: 14, gioCongHoTro: 2 },
        { maNV: "23986", hoTen: "Nguyễn Ngọc Đẩu", doanhThuQD: 97, soLuong: 10, phanTramQuyDoi: 9.8, gioCong: 20, gioCongHoTro: 0 },
      ],
    },
    monthDays: [],
  };

  const sk = renderReportSvg("sk_65255", dataset);
  assert.ok(sk?.svg);
  assert.match(sk.svg, /HỒ SƠ SỨC KHỎE: NGUYỄN THỊ THU THẢO/);
  assert.match(sk.svg, /MSNV: 65255/);
  assert.match(sk.svg, /DT QĐ &amp; TARGET/);
  assert.match(sk.svg, /ĐIỂM SỨC KHỎE/);
  assert.match(sk.svg, /MÔN THI ĐUA ĐẠT/);
  assert.match(sk.svg, /SỐ LƯỢT BILL/);
  assert.match(sk.svg, /% TỈ TRỌNG \/ QĐ/);
  assert.match(sk.svg, /GIỜ CÔNG TẠI ST/);
  assert.match(sk.svg, /Môn thi đua cá nhân/);
  assert.match(sk.svg, /Thực hiện \/ Target NV/);
  assert.match(sk.svg, /% Hoàn thành/);
  assert.match(sk.svg, /Đã đạt target/);
  assert.match(sk.svg, /Số lượng \(SL\)/);
  assert.match(sk.svg, /Doanh thu \(DT\)/);
});

test("daemon mode uses single /api/vps/poll per tick, caches unchanged schedules/data, and syncs R2 immediately when dataVer increments", async () => {
  const folder = await mkdtemp(join(tmpdir(), "dmx-vps-poll-"));
  try {
    for (const file of ["scheduler.mjs", "mentions.mjs", "state-store.mjs", "staff-commands.mjs"]) {
      const content = await readFile(join(srcDir, file), "utf8");
      await writeFile(join(folder, file), content);
    }
    await writeFile(join(folder, "renderer.mjs"), `
      export const CORE_REPORT_TYPES = ["luyke_du_kien"];
      export function normalizeReportType(v) { return String(v || ""); }
      export function listEmployeeHealthTypes() { return []; }
      export function mergeMonthDataset(days) {
        return { empty: false, ngay: days[0]?.ngay || "2026-12-07", updatedAt: days[0]?.ngay_cap_nhat || "", duLieu: {}, caiDat: {}, monthDays: days };
      }
      export async function renderReportJpeg(type, dataset) {
        return { reportType: type, date: dataset.ngay, buffer: Buffer.from([0xff, 0xd8, 0xff, 0xe0]), text: "" };
      }
      export async function renderMultiReportJpegs() { return []; }
    `);
    await writeFile(join(folder, "api.mjs"), `
      import { appendFileSync } from "node:fs";
      const pollCalls = [];
      let datasetLoads = 0;
      let r2Uploads = 0;
      let tick = 0;
      process.on("exit", () => appendFileSync(process.env.DMX_TEST_OUT, JSON.stringify({ pollCalls, datasetLoads, r2Uploads }) + "\\n"));
      export function isVpsR2UploadConfigured() { return true; }
      export async function uploadRenderedImageToR2() { r2Uploads += 1; return { ok: true }; }
      export async function vpsPollState({ dataVer, schedVer, includeData }) {
        tick += 1;
        pollCalls.push({ tick, dataVer, schedVer, includeData });
        if (tick === 1) {
          return {
            dataVer: 5,
            schedVer: 3,
            dataChanged: true,
            schedChanged: true,
            candidates: [{ id: "s1", nguoi_dung_id: "u1", latest_ngay: "2026-12-07", day_updated_at: "2026-12-07T01:00:00Z", store_updated_at: "2026-12-07T01:00:00Z" }],
            schedules: [],
            reminders: [],
          };
        }
        if (tick === 2) {
          // Idle tick: versions match -> no candidates/schedules loaded
          return { dataVer: 5, schedVer: 3, dataChanged: false, schedChanged: false, candidates: null, schedules: null, reminders: null };
        }
        // Tick 3: app pushed new data -> dataVer bumped to 6
        return {
          dataVer: 6,
          schedVer: 3,
          dataChanged: true,
          schedChanged: false,
          candidates: [{ id: "s1", nguoi_dung_id: "u1", latest_ngay: "2026-12-07", day_updated_at: "2026-12-07T02:00:00Z", store_updated_at: "2026-12-07T01:00:00Z" }],
          schedules: null,
          reminders: null,
        };
      }
      export async function vpsFetchSchedulesAndReminders() { throw new Error("Should use vpsPollState, not legacy vpsFetchSchedulesAndReminders"); }
      export async function vpsFetchSyncCandidates() { throw new Error("Should use vpsPollState, not legacy vpsFetchSyncCandidates"); }
      export async function vpsCheckScheduleActive() { return false; }
      export async function vpsMarkScheduleSent() {}
      export async function vpsBindGroup() { throw new Error("Unexpected"); }
      export async function vpsCheckSentImage() { return null; }
      export async function vpsMarkSentImage() {}
      export async function vpsLoadStoreDataset() {
        datasetLoads += 1;
        return { store: { id: "s1", ngay_cap_nhat: "2026-12-07T01:00:00Z" }, days: [{ ngay: "2026-12-07", ngay_cap_nhat: "2026-12-07T02:00:00Z", du_lieu: {} }] };
      }
    `);
    await writeFile(join(folder, "client.mjs"), `
      export async function createLineClient() {
        return {
          base: { profile: { mid: "u_bot" }, talk: { getAllChatMids: async () => ({ invitedChatMids: [] }) } },
          client: { fetchJoinedChats: async () => [] }
        };
      }
    `);

    const output = join(folder, "result.jsonl");
    const stateFile = join(folder, "state.json");
    const run = spawnSync(process.execPath, [join(folder, "scheduler.mjs"), "--daemon"], {
      encoding: "utf8",
      env: {
        ...process.env,
        DMX_TEST_OUT: output,
        DMX_STATE_PATH: stateFile,
        DMX_MAX_TICKS: "3",
        DMX_POLL_INTERVAL_MS: "60",
      },
      timeout: 10_000,
    });
    assert.equal(run.status, 0, run.stderr);
    const events = (await readFile(output, "utf8")).trim().split("\n").map(JSON.parse);
    const ev = events.find((e) => e.pollCalls);
    assert.equal(ev.pollCalls.length, 3);
    assert.deepEqual(ev.pollCalls[0], { tick: 1, dataVer: 0, schedVer: 0, includeData: true });
    assert.deepEqual(ev.pollCalls[1], { tick: 2, dataVer: 5, schedVer: 3, includeData: true });
    assert.deepEqual(ev.pollCalls[2], { tick: 3, dataVer: 5, schedVer: 3, includeData: true });
    // Tick 1 synced (1 load) + Tick 2 idle (0 loads) + Tick 3 dataVer=6 synced (1 load)
    assert.equal(ev.datasetLoads, 2);
    assert.equal(ev.r2Uploads, 2);
  } finally {
    if (dirname(folder) === tmpdir()) await rm(folder, { recursive: true, force: true });
  }
});

test("renderThiDuaReport follows caiDat.kieuHienThi (bangChiTiet / theGon / bangTienDoNhom), groups, stars, columns, and sort order like iOS export", () => {
  const baseDuLieu = {
    doanhThu: {
      doanhThuThuc: 900,
      doanhThuQuyDoi: 1500,
      targetQuyDoi: 2400,
      phanTramHTQuyDoi: 62.5,
      duKienQuyDoi: 2700,
      phanTramTraGop: 34.5,
      doanhThuTraGop: 310,
      luotKhach: 410,
      soBill: 320,
      phanTramPVTC: 78.0,
      phanTramQuyDoi: 55.0,
      tangGiamCungKy: 12.5,
      tb3Thang: 2100,
      soNgayDaQua: 17,
      tongSoNgay: 30,
    },
    danhSachThiDua: [
      { tenNganhHang: "Điện thoại Vivo", tenNganhHangGoc: "T12 - Điện thoại Vivo", loaiChiTieu: "SL", thucHien: 18, target: 20, phanTramHTGoc: 90, phanTramDuBaoGoc: 159, duKienGoc: 32 },
      { tenNganhHang: "Tivi TCL", tenNganhHangGoc: "T12 - Tivi TCL", loaiChiTieu: "DT", thucHien: 220, target: 260, phanTramHTGoc: 84.6, phanTramDuBaoGoc: 149.3, duKienGoc: 388.2 },
      { tenNganhHang: "Bảo hiểm tổng", tenNganhHangGoc: "T12 - Bảo hiểm tổng", loaiChiTieu: "DT", thucHien: 65, target: 60, phanTramHTGoc: 108.3, phanTramDuBaoGoc: 191.2, duKienGoc: 114.7 },
    ],
  };

  const baseCaiDat = {
    soCotXuatAnh: 2,
    batHienThiTheoNhomThiDua: true,
    nhomMonThiDua: [
      { id: "nhom_ict", ten: "NHÓM ICT", maMau: "do_san_ho" },
      { id: "nhom_ce", ten: "NHÓM CE", maMau: "xanh_duong" },
      { id: "nhom_dv", ten: "NHÓM DỊCH VỤ", maMau: "xanh_la" },
    ],
    phanNhomMonThiDua: {
      DIENTHOAIVIVO: "nhom_ict",
      TIVITCL: "nhom_ce",
      BAOHIEMTONG: "nhom_dv",
    },
    monThiDuaDanhDauSao: ["DIENTHOAIVIVO", "BAOHIEMTONG"],
    danhSachCumTuLocBo: ["T12"],
  };

  const makeDataset = (caiDatExtra) => ({
    empty: false,
    ngay: "2026-12-09",
    updatedAt: "2026-12-09T08:00:00Z",
    capNhatLuc: "15:00 09/12",
    donVi: "ĐMX 275 QUANG TRUNG",
    caiDat: { ...baseCaiDat, ...caiDatExtra },
    duLieu: baseDuLieu,
    monthDays: [],
  });

  // 1. Mode bangTienDoNhom: Lũy kế 6 cột (bỏ Cần bán: STT | Môn thi đua | Thực hiện / Target | Thừa thiếu | Hoàn thành | DK cuối tháng)
  const tdNhom = renderReportSvg("luyke_du_kien", makeDataset({ kieuHienThi: "bangTienDoNhom" }));
  assert.match(tdNhom.svg, /#FFD914/);
  assert.match(tdNhom.svg, /Thừa thiếu/);
  assert.match(tdNhom.svg, /DK cuối tháng/);
  assert.doesNotMatch(tdNhom.svg, />Cần bán</);
  assert.match(tdNhom.svg, />\+5</);
  assert.match(tdNhom.svg, />-2</);
  assert.match(tdNhom.svg, />-40</);
  assert.match(tdNhom.svg, /NHÓM ICT \(1 môn\)/);
  assert.match(tdNhom.svg, /NHÓM CE \(1 môn\)/);
  assert.match(tdNhom.svg, /NHÓM DỊCH VỤ \(1 môn\)/);
  assert.match(tdNhom.svg, /#B91C1C/); // do_san_ho header
  assert.match(tdNhom.svg, /#0D2B6B/); // xanh_duong header
  assert.match(tdNhom.svg, /#17784D/); // xanh_la header
  assert.match(tdNhom.svg, /THI ĐUA HOÀN THÀNH/);
  assert.match(tdNhom.svg, /TĂNG\/GIẢM CÙNG KỲ/);
  assert.match(tdNhom.svg, /<polygon points=/); // SVG star for monThiDuaDanhDauSao
  assert.doesNotMatch(tdNhom.svg, /DOANH THU THỰC|DT THỰC/i);

  // 2. Mode bangChiTiet (Bảng chi tiết 9 cột ở luyke_du_kien): navy header, có đủ THỪA/THIẾU (+5, -2, -40), ĐVT, DT/SL DỰ KIẾN, % DỰ KIẾN
  const bang8 = renderReportSvg("luyke_du_kien", makeDataset({ kieuHienThi: "bangChiTiet" }));
  assert.match(bang8.svg, /ĐVT/);
  assert.match(bang8.svg, /THỪA\/THIẾU/);
  assert.match(bang8.svg, />\+5</);
  assert.match(bang8.svg, />-2</);
  assert.match(bang8.svg, />-40</);
  assert.match(bang8.svg, /DT\/SL DỰ KIẾN/);
  assert.match(bang8.svg, /% DỰ KIẾN/);
  assert.match(bang8.svg, /NHÓM ICT \(1 môn\)/);
  assert.doesNotMatch(bang8.svg, /DK cuối tháng/);

  // 2b. Realtime mode computes Thừa/Thiếu ngày & Thừa/Thiếu LK (lkChenhLech + rt.thucHien) identically to App & Web
  const rtDataset = {
    ...makeDataset({ kieuHienThi: "bangChiTiet" }),
    duLieu: {
      ...baseDuLieu,
      doanhThuRealtime: { doanhThuQuyDoi: 95, targetQuyDoi: 100 },
      danhSachThiDuaRealtime: [
        // Vivo: LK đang -2 (18/20), Realtime bán 3 (target ngày 2 -> +1 ngày) => Thừa/Thiếu LK = -2 + 3 = +1
        { tenNganhHang: "Điện thoại Vivo", tenNganhHangGoc: "T12 - Điện thoại Vivo", loaiChiTieu: "SL", thucHien: 3, target: 2 },
        // Tivi TCL: LK đang -40 (220/260), Realtime bán 15 (target ngày 20 -> -5 ngày) => Thừa/Thiếu LK = -40 + 15 = -25
        { tenNganhHang: "Tivi TCL", tenNganhHangGoc: "T12 - Tivi TCL", loaiChiTieu: "DT", thucHien: 15, target: 20 },
      ],
    },
  };
  const rtBang = renderReportSvg("doanhthu_thidua_realtime", rtDataset);
  assert.match(rtBang.svg, /THỪA\/THIẾU/);
  assert.match(rtBang.svg, /THỪA\/THIẾU LK/);
  assert.match(rtBang.svg, />\+1</);
  assert.match(rtBang.svg, />-5</);
  assert.match(rtBang.svg, />-25</);

  const rtNhom = renderReportSvg("doanhthu_thidua_realtime", {
    ...rtDataset,
    caiDat: { ...rtDataset.caiDat, kieuHienThi: "bangTienDoNhom" },
  });
  assert.match(rtNhom.svg, /Thừa thiếu/);
  assert.match(rtNhom.svg, /DK cuối ngày/);
  assert.match(rtNhom.svg, /Thừa thiếu lũy kế/);
  assert.match(rtNhom.svg, />-25 tr</);

  // 3. Mode theGon (Thẻ tiến độ): Dự kiến card layout with THỪA/THIẾU & compact actual card layout
  const theDK = renderReportSvg("luyke_du_kien", makeDataset({ kieuHienThi: "theGon", soCotXuatAnh: 2 }));
  assert.match(theDK.svg, /DỰ KIẾN/);
  assert.match(theDK.svg, /HOÀN THÀNH/);
  assert.match(theDK.svg, /THỪA\/THIẾU/);
  assert.match(theDK.svg, />\+5</);
  assert.match(theDK.svg, />-2</);
  assert.match(theDK.svg, /SL DỰ KIẾN/);
  assert.match(theDK.svg, /DT DỰ KIẾN/);
  assert.match(theDK.svg, /width="908"/); // 2 columns = 18*2 + 2*430 + 12

  const theLK = renderReportSvg("doanhthu_thidua_luyke", makeDataset({ kieuHienThi: "theGon", soCotXuatAnh: 3 }));
  assert.match(theLK.svg, /SLLK/);
  assert.match(theLK.svg, /DTLK/);
  assert.match(theLK.svg, /Vượt: 5/);
  assert.match(theLK.svg, /Còn: 2/);

  // 4. Ungrouped mode (batHienThiTheoNhomThiDua: false) + Neon banner theme (giaoDienHienThi: "toi_neon")
  const noGroup = renderReportSvg("doanhthu_thidua_luyke", makeDataset({
    kieuHienThi: "bangTienDoNhom",
    batHienThiTheoNhomThiDua: false,
    giaoDienHienThi: "toi_neon",
  }));
  assert.doesNotMatch(noGroup.svg, /NHÓM ICT \(1 môn\)/);
  assert.match(noGroup.svg, /url\(#appBannerNeon\)/);
});

test("VPS scheduler supports unified /gannhom confirmation, auto-pairs existing OA groups, and yields interactive queries to Bot OA (Part C)", async () => {
  const folder = await mkdtemp(join(tmpdir(), "dmx-vps-partc-"));
  try {
    for (const file of ["scheduler.mjs", "mentions.mjs", "state-store.mjs", "staff-commands.mjs"]) {
      const content = await readFile(join(srcDir, file), "utf8");
      await writeFile(join(folder, file), content);
    }
    await writeFile(join(folder, "renderer.mjs"), `
      export const CORE_REPORT_TYPES = ["luyke_du_kien"];
      export function normalizeReportType(v) { return String(v || ""); }
      export function listEmployeeHealthTypes() { return []; }
      export function mergeMonthDataset(days) {
        return { empty: false, ngay: "2026-12-20", updatedAt: "", duLieu: {}, caiDat: {}, monthDays: days };
      }
      export async function renderReportJpeg() { throw new Error("Should not render when Bot OA handles query"); }
      export async function renderMultiReportJpegs() { return []; }
    `);
    await writeFile(join(folder, "api.mjs"), `
      import { appendFileSync } from "node:fs";
      const autoPairCalls = [];
      process.on("exit", () => appendFileSync(process.env.DMX_TEST_OUT, JSON.stringify({ kind: "meta", autoPairCalls }) + "\\n"));
      export function isVpsR2UploadConfigured() { return false; }
      export async function uploadRenderedImageToR2() { return { ok: true }; }
      export async function vpsFetchSchedulesAndReminders() {
        return {
          schedules: [],
          reminders: [],
          groups: [
            { line_group_id: "c-paired-oa", nguoi_dung_id: "u1", sieu_thi_id: "s1", ten_nhom: "Nhóm Song Song", oa_linked: true },
          ],
          stores: [{ sieu_thi_id: "s1", nguoi_dung_id: "u1", ma_sieu_thi: "275", ten_sieu_thi: "ĐMX 275" }],
        };
      }
      export async function vpsFetchSyncCandidates() { return []; }
      export async function vpsCheckScheduleActive() { return false; }
      export async function vpsMarkScheduleSent() {}
      export async function vpsBindGroup({ lineGroupId }) {
        return { nguoiDungId: "u1", oaBound: lineGroupId === "c-new-unified" };
      }
      export async function vpsAutoPairGroup({ lineGroupId, tenNhom }) {
        autoPairCalls.push({ lineGroupId, tenNhom });
        return { paired: lineGroupId === "c-legacy-oa", already: false, nguoiDungId: "u1" };
      }
      export async function vpsCheckSentImage() { return null; }
      export async function vpsMarkSentImage() {}
      export async function vpsLoadStoreDataset() {
        return { store: { id: "s1", cai_dat: { danhSachNhanVien: [{ maNV: "285688", hoTen: "Lê Tuấn", lineUserId: "u_emp" }] } }, days: [] };
      }
    `);
    await writeFile(join(folder, "client.mjs"), `
      import { appendFileSync } from "node:fs";
      export async function createLineClient() {
        return {
          base: {
            profile: { mid: "u_bot" },
            talk: {
              getAllChatMids: async () => ({ invitedChatMids: [] }),
              getAllContactIds: async () => [],
              getContacts: async () => [],
              getChats: async () => ({ chats: [] }),
              sendMessage: async (payload) => {
                appendFileSync(process.env.DMX_TEST_OUT, JSON.stringify({ kind: "send", to: payload.to, text: payload.text || "" }) + "\\n");
              },
            },
          },
          client: {
            fetchJoinedChats: async () => [
              {
                mid: "c-new-unified",
                name: "Nhóm Mới 1 Lần",
                fetchMessages: async () => [
                  { id: "m1", text: "/gannhom 654321", isMyMessage: false, from: { id: "u_admin" }, raw: { id: "m1", from: "u_admin", createdTime: 2000 } },
                ],
                fetchMembers: async () => [],
              },
              {
                mid: "c-paired-oa",
                name: "Nhóm Song Song",
                fetchMessages: async () => [
                  { id: "m2", text: "sk 285688", isMyMessage: false, from: { id: "u_emp" }, raw: { id: "m2", from: "u_emp", createdTime: 5000 } },
                  { id: "m3", text: "dt", isMyMessage: false, from: { id: "u_emp" }, raw: { id: "m3", from: "u_emp", createdTime: 5001 } },
                ],
                fetchMembers: async () => [],
              },
              {
                mid: "c-legacy-oa",
                name: "Nhóm Cũ OA",
                fetchMessages: async () => [],
                fetchMembers: async () => [],
              },
            ],
          },
        };
      }
    `);

    const output = join(folder, "result.jsonl");
    const stateFile = join(folder, "state.json");
    // Khởi tạo groupCommandLastSeen trước thời điểm m2 để xác nhận nếu không có Part C thì VPS đã xử lý sk/dt rồi
    await writeFile(
      stateFile,
      JSON.stringify({
        groupCommandLastSeen: {
          "c-paired-oa": { createdTime: 1000, messageId: "m0" },
        },
        groupLastSeen: {},
        trackedMentions: [],
      })
    );

    const run = spawnSync(process.execPath, [join(folder, "scheduler.mjs")], {
      encoding: "utf8",
      env: {
        ...process.env,
        DMX_TEST_OUT: output,
        VPS_STATE_FILE: stateFile,
        VPS_SYNC_R2_ON_TICK: "0",
        VPS_DAEMON_MODE: "0",
      },
    });
    assert.equal(run.status, 0, run.stderr || run.stdout);
    const records = (await readFile(output, "utf8")).trim().split("\n").filter(Boolean).map((l) => JSON.parse(l));
    const sent = records.filter((r) => r.kind === "send");
    const meta = records.find((r) => r.kind === "meta");

    // 1. Nhóm mới gắn gộp 2 bot -> gửi tin xác nhận gộp cho cả Bot VPS và Bot OA
    assert.ok(
      sent.some((m) => m.to === "c-new-unified" && /cho cả Bot VPS.*và Bot OA/.test(m.text)),
      `Expected unified confirmation message, got: ${JSON.stringify(sent)}`
    );
    // 2. Nhóm đã có oa_linked=true -> Bot VPS KHÔNG gửi bất kỳ phản hồi nào cho lệnh sk / dt (không trùng với Bot OA!)
    assert.equal(
      sent.filter((m) => m.to === "c-paired-oa" || m.to === "u_emp").length,
      0,
      `Expected VPS to skip sk/dt when oa_linked=true, got: ${JSON.stringify(sent)}`
    );
    // 3. Nhóm cũ chưa gắn VPS ("c-legacy-oa") -> tự động gọi vpsAutoPairGroup
    assert.ok(
      meta?.autoPairCalls?.some((c) => c.lineGroupId === "c-legacy-oa" && c.tenNhom === "Nhóm Cũ OA"),
      `Expected auto-pair call for c-legacy-oa, got: ${JSON.stringify(meta)}`
    );
  } finally {
    await rm(folder, { recursive: true, force: true });
  }
});

test("mergeMonthDataset & renderReportSvg prioritize store ten_sieu_thi over scraped thongTinDonVi for bottom footer", () => {
  const scrapedBreadcrumb = "VÙNG TRUNG BỘ > CỤM 2390 > 2390 - DMM_QNG_MCA - ĐỨC THẠNH";
  const dayRows = [
    {
      ngay: "2026-12-20",
      ngay_cap_nhat: "2026-12-20T09:23:00Z",
      du_lieu: {
        capNhatLuc: "09:23 20/12/2026",
        thongTinDonVi: scrapedBreadcrumb,
        doanhThu: { doanhThuQuyDoi: 3532, targetQuyDoi: 3816, phanTramHTQuyDoi: 92.5, phanTramQuyDoi: 75.1 },
        danhSachThiDua: [{ tenNganhHang: "T12 - Đèn NLMT", loaiChiTieu: "SL", thucHien: 17, target: 5 }],
      },
    },
  ];

  // 1. Siêu thị đã đặt tên "ĐỨC THẠNH" -> chân ảnh phải hiện "ĐỨC THẠNH", KHÔNG hiện chuỗi breadcrumb dài
  const dsNamed = mergeMonthDataset(
    dayRows,
    { id: "st-dt", ma_sieu_thi: "2390", ten_sieu_thi: "ĐỨC THẠNH", cai_dat: { kieuHienThi: "bangTienDoNhom" } },
    { targetMonth: "2026-12", fallbackDate: "2026-12-20" }
  );
  assert.equal(dsNamed.donVi, "ĐỨC THẠNH");
  assert.equal(dsNamed.tenSieuThi, "ĐỨC THẠNH");
  const { svg } = renderReportSvg("doanhthu_thidua_luyke", dsNamed);
  assert.match(svg, />ĐỨC THẠNH<\/text>/);
  assert.doesNotMatch(svg, /VÙNG TRUNG BỘ/);

  for (const kieu of ["bangChiTiet", "theGon"]) {
    const dsStyle = mergeMonthDataset(
      dayRows,
      { id: "st-dt", ma_sieu_thi: "2390", ten_sieu_thi: "ĐỨC THẠNH", cai_dat: { kieuHienThi: kieu } },
      { targetMonth: "2026-12", fallbackDate: "2026-12-20" }
    );
    const resStyle = renderReportSvg("doanhthu_thidua_luyke", dsStyle);
    assert.match(resStyle.svg, />ĐỨC THẠNH<\/text>/);
    assert.doesNotMatch(resStyle.svg, /VÙNG TRUNG BỘ/);
  }

  // 2. Siêu thị vẫn là "Siêu thị mặc định" -> mới fallback sang thongTinDonVi quét từ ảnh
  const dsGeneric = mergeMonthDataset(
    dayRows,
    { id: "st-def", ma_sieu_thi: "default", ten_sieu_thi: "Siêu thị mặc định", cai_dat: {} },
    { targetMonth: "2026-12", fallbackDate: "2026-12-20" }
  );
  assert.equal(dsGeneric.donVi, scrapedBreadcrumb);
  assert.equal(resolveStoreDisplayName({ ten_sieu_thi: "Siêu thị mặc định", ma_sieu_thi: "default" }, ""), "ĐIỆN MÁY XANH");
});

test("formatShortEmployeeNames, splitIntoThreeBalancedColumns & new ĐMX dashboard top/footer render accurately for both Lũy kế & Realtime", () => {
  const names = formatShortEmployeeNames([
    { hoTen: "Đỗ Thành Đạt" },
    { hoTen: "Lê Văn Tài" },
    { hoTen: "Nguyễn Văn Tuấn" },
    { hoTen: "Lê Thanh Tuấn" },
    { hoTen: "Trần Văn Tuấn" },
  ]);
  assert.deepEqual(names, ["Đạt", "Tài", "N. Văn Tuấn", "Thanh Tuấn", "T. Văn Tuấn"]);

  const c15 = splitIntoThreeBalancedColumns(Array.from({ length: 15 }, (_, i) => i + 1));
  assert.deepEqual(c15.map((c) => c.length), [5, 5, 5]);
  const c13 = splitIntoThreeBalancedColumns(Array.from({ length: 13 }, (_, i) => i + 1));
  assert.deepEqual(c13.map((c) => c.length), [5, 4, 4]);
  const c16 = splitIntoThreeBalancedColumns(Array.from({ length: 16 }, (_, i) => i + 1));
  assert.deepEqual(c16.map((c) => c.length), [6, 5, 5]);

  const ds = {
    ngay: "2026-12-26",
    capNhatLuc: "21:19 26/12/2026",
    donVi: "737_DML_QNG_CTH – 661 Quang Trung",
    tenSieuThi: "737_DML_QNG_CTH – 661 Quang Trung",
    caiDat: { kieuHienThi: "bangTienDoNhom" },
    duLieu: {
      doanhThu: { doanhThuQuyDoi: 658, targetQuyDoi: 330, duKienQuyDoi: 704, luotKhach: 680, soBill: 102, phanTramPVTC: 15.0, soNgayDaQua: 26, tongSoNgay: 31 },
      doanhThuRealtime: { doanhThuQuyDoi: 658, targetQuyDoi: 330, duKienQuyDoi: 704, luotKhach: 680, soBill: 102, phanTramPVTC: 15.0, phanTramTienDoThang: 99 },
      danhSachThiDua: [
        { tenNganhHang: "Điện thoại OPPO", loaiChiTieu: "DT", thucHien: 0, target: 10, phanTramDuBao: 0 },
        { tenNganhHang: "Tivi TCL", loaiChiTieu: "DT", thucHien: 9, target: 10, phanTramDuBao: 92 },
        { tenNganhHang: "Máy lạnh", loaiChiTieu: "SL", thucHien: 12, target: 10, phanTramDuBao: 120 },
      ],
      danhSachThiDuaRealtime: [
        { tenNganhHang: "Điện thoại OPPO", loaiChiTieu: "DT", thucHien: 0, target: 10 },
        { tenNganhHang: "Tivi TCL", loaiChiTieu: "DT", thucHien: 9, target: 10 },
        { tenNganhHang: "Máy lạnh", loaiChiTieu: "SL", thucHien: 12, target: 10 },
      ],
      doanhThuNhanVien: [
        { maNV: "1", hoTen: "Đỗ Thành Đạt", doanhThuQD: 113 },
        { maNV: "2", hoTen: "Nguyễn Văn Tuấn", doanhThuQD: 50 },
        { maNV: "3", hoTen: "Trần Văn Tuấn", doanhThuQD: 22 },
      ],
      doanhThuNhanVienRealtime: [
        { maNV: "1", hoTen: "Đỗ Thành Đạt", doanhThuQD: 113 },
        { maNV: "2", hoTen: "Nguyễn Văn Tuấn", doanhThuQD: 50 },
        { maNV: "3", hoTen: "Trần Văn Tuấn", doanhThuQD: 22 },
      ],
    },
  };

  const rt = renderReportSvg("doanhthu_thidua_realtime", ds);
  assert.match(rt.svg, /BÁO CÁO THI ĐUA – REALTIME/);
  assert.match(rt.svg, /QUỸ GIỜ BÁN HÀNG TRONG NGÀY/);
  assert.match(rt.svg, /DOANH THU NHÂN VIÊN TRONG NGÀY 26\/12/);
  assert.match(rt.svg, /KẾT QUẢ THI ĐUA THEO MÔN/);
  assert.match(rt.svg, /N\. Văn Tuấn/);
  assert.match(rt.svg, /T\. Văn Tuấn/);
  assert.match(rt.svg, /737_DML_QNG_CTH – 661 Quang Trung/);

  const lk = renderReportSvg("doanhthu_thidua_luyke", ds);
  assert.match(lk.svg, /BÁO CÁO THI ĐUA – LŨY KẾ/);
  assert.match(lk.svg, /QUỸ THỜI GIAN TRONG THÁNG/);
  assert.match(lk.svg, /DOANH THU NHÂN VIÊN LŨY KẾ THÁNG 12\/2026/);
  assert.match(lk.svg, /KẾT QUẢ THI ĐUA THEO MÔN/);
  assert.doesNotMatch(lk.svg, /#0B4EA2/);
});
