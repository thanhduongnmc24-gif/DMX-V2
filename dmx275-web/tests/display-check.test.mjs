import test from 'node:test';
import assert from 'node:assert/strict';

import {
  normalizeHeaderVi,
  normalizeInventoryItems,
  normalizeProductCode,
  matchScannedCode,
} from '../functions/_lib/display-check.js';
import { signJwt } from '../functions/_lib/auth.js';
import * as dcIndex from '../functions/api/display-check/index.js';
import * as dcScan from '../functions/api/display-check/scan.js';

const SECRET = 'test-secret-display-check-12345';

function createMockDb(users = []) {
  const tables = {
    users: [...users],
    display_check_batches: [],
    display_check_records: [],
    display_check_history: [],
  };
  let nextBatchId = 1;
  let nextRecId = 1;
  let nextHistId = 1;

  return {
    tables,
    prepare(sql) {
      const s = sql.replace(/\s+/g, ' ').trim();
      const bindFn = (...args) => ({
        async run() {
          if (s.startsWith('CREATE TABLE') || s.startsWith('CREATE INDEX') || s.startsWith('ALTER TABLE')) {
            return { success: true, meta: { changes: 0 } };
          }
          if (s.startsWith('UPDATE display_check_batches SET is_active = 0')) {
            tables.display_check_batches.forEach((b) => {
              if (b.tenant_id === args[0]) b.is_active = 0;
            });
            return { success: true };
          }
          if (s.startsWith('UPDATE display_check_batches SET is_active = 1')) {
            const b = tables.display_check_batches.find((x) => x.tenant_id === args[1] && x.id === args[2]);
            if (b) { b.is_active = 1; b.updated_at = args[0]; }
            return { success: true };
          }
          if (s.startsWith('UPDATE display_check_batches SET updated_at =')) {
            const b = tables.display_check_batches.find((x) => x.tenant_id === args[1] && x.id === args[2]);
            if (b) b.updated_at = args[0];
            return { success: true };
          }
          if (s.startsWith('INSERT INTO display_check_batches')) {
            const row = {
              id: nextBatchId++,
              tenant_id: args[0],
              title: args[1],
              source_filename: args[2],
              total_items: args[3],
              total_qty: args[4],
              items_json: args[5],
              is_active: 1,
              uploaded_by: args[6],
              uploaded_by_name: args[7],
              created_at: args[8],
              updated_at: args[9],
            };
            tables.display_check_batches.push(row);
            return { success: true, meta: { last_row_id: row.id } };
          }
          if (s.startsWith('INSERT OR IGNORE INTO display_check_records')) {
            const exists = tables.display_check_records.some(
              (r) => r.tenant_id === args[0] && r.batch_id === args[1] && r.product_code === args[2]
            );
            if (!exists) {
              tables.display_check_records.push({
                id: nextRecId++,
                tenant_id: args[0],
                batch_id: args[1],
                product_code: args[2],
                product_name: args[3],
                raw_qr: args[4],
                scanned_qty: args[5],
                scanned_by: args[6],
                scanned_by_name: args[7],
                scanned_at: args[8],
                note: args[9],
              });
            }
            return { success: true };
          }
          if (s.startsWith('UPDATE display_check_records SET scanned_qty =')) {
            const r = tables.display_check_records.find(
              (x) => x.tenant_id === args[6] && x.batch_id === args[7] && x.product_code === args[8]
            );
            if (r) {
              r.scanned_qty = args[0];
              r.raw_qr = args[1];
              r.scanned_by = args[2];
              r.scanned_by_name = args[3];
              r.scanned_at = args[4];
              r.note = args[5];
            }
            return { success: true };
          }
          if (s.startsWith('INSERT INTO display_check_history')) {
            tables.display_check_history.push({
              id: nextHistId++,
              tenant_id: args[0],
              batch_id: args[1],
              product_code: args[2],
              product_name: args[3],
              raw_qr: args[4],
              status: s.includes("'unchecked'") ? 'unchecked' : s.includes("'not_in_file'") ? 'not_in_file' : args[5],
              actor_id: s.includes("'unchecked'") || s.includes("'not_in_file'") ? args[5] : args[6],
              actor_name: s.includes("'unchecked'") || s.includes("'not_in_file'") ? args[6] : args[7],
              note: s.includes("'unchecked'") || s.includes("'not_in_file'") ? args[7] : args[8],
              created_at: s.includes("'unchecked'") || s.includes("'not_in_file'") ? args[8] : args[9],
            });
            return { success: true };
          }
          if (s.startsWith('DELETE FROM display_check_records WHERE tenant_id = ? AND batch_id = ? AND product_code = ?')) {
            tables.display_check_records = tables.display_check_records.filter(
              (r) => !(r.tenant_id === args[0] && r.batch_id === args[1] && r.product_code === args[2])
            );
            return { success: true };
          }
          if (s.startsWith('DELETE FROM display_check_records WHERE tenant_id = ? AND batch_id = ?')) {
            tables.display_check_records = tables.display_check_records.filter(
              (r) => !(r.tenant_id === args[0] && r.batch_id === args[1])
            );
            return { success: true };
          }
          if (s.startsWith('DELETE FROM display_check_history WHERE tenant_id = ? AND batch_id = ?')) {
            tables.display_check_history = tables.display_check_history.filter(
              (r) => !(r.tenant_id === args[0] && r.batch_id === args[1])
            );
            return { success: true };
          }
          if (s.startsWith('DELETE FROM display_check_batches WHERE tenant_id = ? AND id = ?')) {
            tables.display_check_batches = tables.display_check_batches.filter(
              (b) => !(b.tenant_id === args[0] && b.id === args[1])
            );
            return { success: true };
          }
          return { success: true };
        },
        async first() {
          if (s.includes('FROM users WHERE id = ?')) {
            return tables.users.find((u) => u.id === args[0]) || null;
          }
          if (s.includes('FROM sqlite_master')) {
            return { sql: "CREATE TABLE users (role TEXT CHECK (role IN ('admin', 'manager', 'user', 'guest')))" };
          }
          if (s.includes('FROM display_check_batches WHERE tenant_id = ? AND id = ?')) {
            return tables.display_check_batches.find((b) => b.tenant_id === args[0] && b.id === args[1]) || null;
          }
          if (s.includes('FROM display_check_records WHERE tenant_id = ? AND batch_id = ? AND product_code = ?')) {
            return tables.display_check_records.find(
              (r) => r.tenant_id === args[0] && r.batch_id === args[1] && r.product_code === args[2]
            ) || null;
          }
          return null;
        },
        async all() {
          if (s.startsWith('PRAGMA table_info(users)')) {
            return {
              results: [
                { name: 'id' }, { name: 'tenant_id' }, { name: 'username' }, { name: 'display_name' },
                { name: 'ma_nv' }, { name: 'role' }, { name: 'account_type' }, { name: 'can_post' },
                { name: 'is_active' }, { name: 'token_version' },
              ],
            };
          }
          if (s.includes('FROM display_check_batches b')) {
            const list = tables.display_check_batches
              .filter((b) => b.tenant_id === args[0])
              .sort((a, b) => (b.is_active - a.is_active) || (b.created_at - a.created_at))
              .map((b) => ({
                ...b,
                displayed_count: tables.display_check_records.filter((r) => r.tenant_id === b.tenant_id && r.batch_id === b.id).length,
              }));
            return { results: list };
          }
          if (s.includes('FROM display_check_records')) {
            return { results: tables.display_check_records.filter((r) => r.tenant_id === args[0] && r.batch_id === args[1]) };
          }
          if (s.includes('FROM display_check_history')) {
            return {
              results: tables.display_check_history
                .filter((h) => h.tenant_id === args[0] && h.batch_id === args[1])
                .sort((a, b) => b.created_at - a.created_at || b.id - a.id),
            };
          }
          return { results: [] };
        },
      });
      return {
        bind: bindFn,
        run: () => bindFn().run(),
        first: () => bindFn().first(),
        all: () => bindFn().all(),
      };
    },
  };
}

async function makeReq(url, method, token, body) {
  const headers = { 'Content-Type': 'application/json' };
  if (token) headers.Cookie = `cf_portal_session=${encodeURIComponent(token)}`;
  return new Request(url, {
    method,
    headers,
    body: body ? JSON.stringify(body) : undefined,
  });
}

test('display-check helpers normalize inventory and match ĐMX yellow tag QR codes', () => {
  assert.equal(normalizeHeaderVi('Mã sản phẩm'), 'ma san pham');
  assert.equal(normalizeProductCode('4844153000240.0'), '4844153000240');

  const items = normalizeInventoryItems([
    { code: '4844153000240 ', name: 'Máy xay sinh tố Sunhouse SHD5114 (Imei)', qty: 1 },
    { code: '4844153000240', name: '', qty: 2 },
    { code: '4840967000030', name: 'Máy sấy tóc SUNHOUSE SHD2317', qty: '1' },
  ]);
  assert.equal(items.length, 2);
  assert.equal(items[0].qty, 3);

  const byCode = new Map(items.map((x) => [x.code, x]));
  assert.equal(matchScannedCode('4844153000240', byCode).matched, true);
  assert.equal(matchScannedCode('https://dienmayxanh.com/sp?code=4844153000240&st=275', byCode).code, '4844153000240');
  assert.equal(matchScannedCode('9999999999999', byCode).matched, false);
});

test('display-check API enforces roles and tracks full scan lifecycle', async () => {
  const users = [
    { id: 1, tenant_id: 'dung', username: 'admin', display_name: 'Admin ST', role: 'admin', account_type: 'admin', can_post: 1, is_active: 1, token_version: 1 },
    { id: 2, tenant_id: 'dung', username: 'nv01', display_name: 'Nguyễn Văn A', role: 'user', account_type: 'user', can_post: 0, is_active: 1, token_version: 1 },
    { id: 3, tenant_id: 'dung', username: 'pg01', display_name: 'PG Hoa', role: 'guest', account_type: 'guest', can_post: 0, is_active: 1, token_version: 1 },
  ];
  const env = { DB: createMockDb(users), JWT_SECRET: SECRET };
  const adminTok = await signJwt({ sub: 1, tv: 1 }, SECRET);
  const staffTok = await signJwt({ sub: 2, tv: 1 }, SECRET);
  const guestTok = await signJwt({ sub: 3, tv: 1 }, SECRET);

  // Guest blocked completely
  const guestRes = await dcIndex.onRequestGet({ request: await makeReq('https://x.test/api/display-check', 'GET', guestTok), env });
  assert.equal(guestRes.status, 403);

  // Staff blocked from uploading inventory file
  const staffUpload = await dcIndex.onRequestPost({
    request: await makeReq('https://x.test/api/display-check', 'POST', staffTok, {
      items: [{ code: '4844153000240', name: 'SHD5114', qty: 1 }],
    }),
    env,
  });
  assert.equal(staffUpload.status, 403);

  // Admin uploads inventory batch
  const adminUpload = await dcIndex.onRequestPost({
    request: await makeReq('https://x.test/api/display-check', 'POST', adminTok, {
      title: 'Tồn gia dụng 24/12',
      source_filename: 'ton.xlsx',
      items: [
        { code: '4844153000240', name: 'Máy xay sinh tố Sunhouse SHD5114 (Imei)', qty: 1 },
        { code: '4840967000030', name: 'Máy sấy tóc SUNHOUSE SHD2317', qty: 1 },
      ],
    }),
    env,
  });
  assert.equal(adminUpload.status, 200);
  const upData = await adminUpload.json();
  assert.equal(upData.total_items, 2);

  // Staff scans matching QR -> displayed
  const s1 = await dcScan.onRequestPost({
    request: await makeReq('https://x.test/api/display-check/scan', 'POST', staffTok, {
      batch_id: upData.batch_id,
      raw_qr: '4844153000240',
    }),
    env,
  });
  assert.equal((await s1.json()).status, 'displayed');

  // Staff scans same QR again -> duplicate
  const s2 = await dcScan.onRequestPost({
    request: await makeReq('https://x.test/api/display-check/scan', 'POST', staffTok, {
      batch_id: upData.batch_id,
      raw_qr: '4844153000240',
    }),
    env,
  });
  assert.equal((await s2.json()).status, 'duplicate');

  // Staff scans unknown QR -> not_in_file
  const s3 = await dcScan.onRequestPost({
    request: await makeReq('https://x.test/api/display-check/scan', 'POST', staffTok, {
      batch_id: upData.batch_id,
      raw_qr: '8888888888888',
    }),
    env,
  });
  assert.equal((await s3.json()).status, 'not_in_file');

  // GET summary matches counts & history
  const listRes = await dcIndex.onRequestGet({
    request: await makeReq(`https://x.test/api/display-check?batch_id=${upData.batch_id}`, 'GET', staffTok),
    env,
  });
  const listData = await listRes.json();
  assert.equal(listData.counts.total, 2);
  assert.equal(listData.counts.displayed, 1);
  assert.equal(listData.counts.missing, 1);
  assert.equal(listData.counts.extra_scans, 1);
  assert.equal(listData.history.length, 3);
  assert.equal(listData.can_manage, false);
});

test('display-check tracks multi-unit qty (1/2 -> confirm guard -> 2/2 -> duplicate)', async () => {
  const users = [
    { id: 1, tenant_id: 'dung', username: 'admin', display_name: 'Admin ST', role: 'admin', account_type: 'admin', can_post: 1, is_active: 1, token_version: 1 },
    { id: 2, tenant_id: 'dung', username: 'nv01', display_name: 'NV A', role: 'user', account_type: 'user', can_post: 0, is_active: 1, token_version: 1 },
  ];
  const env = { DB: createMockDb(users), JWT_SECRET: SECRET };
  const adminTok = await signJwt({ sub: 1, tv: 1 }, SECRET);
  const staffTok = await signJwt({ sub: 2, tv: 1 }, SECRET);

  const up = await dcIndex.onRequestPost({
    request: await makeReq('https://x.test/api/display-check', 'POST', adminTok, {
      title: 'Test SL=2',
      items: [{ code: '1033191000001', name: 'Đèn sạc Comet CRL3103S', qty: 2 }],
    }),
    env,
  });
  const { batch_id: bid } = await up.json();

  // Scan 1 -> partial (1/2, missing 1)
  const r1 = await (await dcScan.onRequestPost({
    request: await makeReq('https://x.test/api/display-check/scan', 'POST', staffTok, { batch_id: bid, raw_qr: '1033191000001' }),
    env,
  })).json();
  assert.equal(r1.status, 'partial');
  assert.equal(r1.item.scanned_qty, 1);
  assert.equal(r1.item.remaining_qty, 1);

  // Plain camera scan 2 -> blocked behind needs_confirm_extra guard!
  const r2 = await (await dcScan.onRequestPost({
    request: await makeReq('https://x.test/api/display-check/scan', 'POST', staffTok, { batch_id: bid, raw_qr: '1033191000001' }),
    env,
  })).json();
  assert.equal(r2.status, 'needs_confirm_extra');
  assert.equal(r2.needs_confirm, true);

  // Explicit confirm_extra -> 2/2 FULL displayed (flags fast_warning since < 15s!)
  const r3 = await (await dcScan.onRequestPost({
    request: await makeReq('https://x.test/api/display-check/scan', 'POST', staffTok, { batch_id: bid, raw_qr: '1033191000001', action: 'confirm_extra' }),
    env,
  })).json();
  assert.equal(r3.status, 'displayed');
  assert.equal(r3.item.scanned_qty, 2);
  assert.equal(r3.item.remaining_qty, 0);
  assert.equal(r3.fast_warning, true);

  // Scan 3 -> true duplicate!
  const r4 = await (await dcScan.onRequestPost({
    request: await makeReq('https://x.test/api/display-check/scan', 'POST', staffTok, { batch_id: bid, raw_qr: '1033191000001' }),
    env,
  })).json();
  assert.equal(r4.status, 'duplicate');
});
