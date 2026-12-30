import test from 'node:test';
import assert from 'node:assert/strict';

import { parseStaffScheduleTSV, summarizeDayShifts } from '../functions/_lib/staff-schedule.js';
import {
  formatPublicUser,
  parseCookies,
  resolveEffectiveRole,
  signJwt,
  verifyJwt,
} from '../functions/_lib/auth.js';
import { detectSafeImageMime, validateImageFile } from '../functions/_lib/r2.js';
import { isAllowedPushEndpoint } from '../functions/_lib/webpush.js';
import { normalizePGShiftValue } from '../functions/_lib/pg-schedule.js';
import { signCheckinImageUrl, verifyCheckinImageSignature } from '../functions/_lib/sync-bridge.js';
import * as syncOpsApi from '../functions/api/sync/ops.js';
import * as syncFlyerApi from '../functions/api/sync/flyer-plan.js';
import * as syncPgStaffApi from '../functions/api/sync/pg-staff.js';
import * as syncStaffScheduleApi from '../functions/api/sync/staff-schedule.js';
import * as syncWebUsersApi from '../functions/api/sync/web-users.js';
import * as syncProvisionOwnerApi from '../functions/api/sync/provision-owner.js';
import * as loginApi from '../functions/api/auth/login.js';

import * as postsApi from '../functions/api/posts/index.js';
import * as couponsApi from '../functions/api/coupons/index.js';
import * as staffScheduleApi from '../functions/api/schedules/staff.js';
import * as pushSubApi from '../functions/api/push/subscribe.js';
import * as imagesApi from '../functions/api/images/[[key]].js';
import * as settingsApi from '../functions/api/settings.js';
import * as pgScheduleApi from '../functions/api/pg/schedule.js';
import * as pgStaffApi from '../functions/api/pg/staff.js';
import * as checkinsApi from '../functions/api/checkins/index.js';
import * as adminUsersApi from '../functions/api/admin/users/index.js';
import * as adminUserDetailApi from '../functions/api/admin/users/[id].js';
import * as couponsHistoryApi from '../functions/api/coupons/history.js';
import * as couponsReturnApi from '../functions/api/coupons/return.js';
import * as mapStateApi from '../functions/api/map/state.js';
import * as mapGeocodeApi from '../functions/api/map/geocode.js';
import * as mapScanApi from '../functions/api/map/scan.js';
import * as mapRouteApi from '../functions/api/map/route.js';
import * as stickerConfigApi from '../functions/api/sticker/config.js';
import * as stickerEventSheetApi from '../functions/api/sticker/event-sheet.js';
import {
  extractTabsFromHtmlView,
  parseEventSheetTab,
  parseGoogleSheetUrl,
} from '../functions/_lib/sticker-sheet.js';
import {
  buildFallbackRoute,
  classifyPlace,
  formatOsrmInstructions,
  mergeAndDedupePlaces,
  extractPlaceNameFromMapUrl,
  parseDirectCoords,
  queryArcGisPlaces,
  queryPhotonOsm,
  resolveMapLink,
  sanitizeZones,
  selectOptimalFlyerStops,
} from '../functions/_lib/area-map.js';

const SAMPLE_TSV_WITH_DATES = [
  '\t\t\t\tT2 (30/11)\t\t\t\t\t\tT3 (01/12)\t\t\t\t\t\tT4 (02/12)\t\t\t\t\t\tT5 (03/12)\t\t\t\t\t\tT6 (04/12)\t\t\t\t\t\tT7 (05/12)\t\t\t\t\t\tCN (06/12)\t\t\t\t\t',
  'Bộ phận\tUser\tHọ tên\tTổng\tCa 1\tCa 2\tCa 3\tCa 4\tCa 5\tCa 6\tCa 1\tCa 2\tCa 3\tCa 4\tCa 5\tCa 6\tCa 1\tCa 2\tCa 3\tCa 4\tCa 5\tCa 6\tCa 1\tCa 2\tCa 3\tCa 4\tCa 5\tCa 6\tCa 1\tCa 2\tCa 3\tCa 4\tCa 5\tCa 6\tCa 1\tCa 2\tCa 3\tCa 4\tCa 5\tCa 6\tCa 1\tCa 2\tCa 3\tCa 4\tCa 5\tCa 6',
  'BP All In One - ĐMX\t100001\tNhân Viên 01\t85.5\t\t3\t3\t3\t3\t0.5\t1.5\t3\t\t3\t3\t0.5\t\t3\t3\t3\t3\t0.5\t1.5\t3\t3\t3\t3\t0.5\t1.5\t3\t3\t3\t3\t0.5\t1.5\t3\t3\t3\t3\t0.5\t1.5\t3\t3\t\t\t',
  '\t100002\tNhân Viên 02\t63.5\t1.5\t3\t3\t\t\t\t\t\t\t3\t3\t0.5\t\t3\t3\t3\t3\t0.5\t1.5\t3\t3\t\t\t\t\t\t\t3\t3\t0.5\t1.5\t3\t3\t3\t3\t\t\t3\t\t3\t3\t0.5',
  '\t100003\tNhân Viên 03\t63\t\t\t\t3\t3\t0.5\t1.5\t3\t3\t\t\t\t1.5\t3\t\t3\t3\t0.5\t\t\t\t3\t3\t0.5\t1.5\t3\t\t3\t3\t0.5\t\t3\t\t3\t3\t0.5\t1.5\t3\t\t3\t3\t0.5',
  '\t100004\tNhân Viên 04\t64\t\t\t\t3\t3\t0.5\t1.5\t3\t3\t\t\t\t\t\t\t3\t3\t0.5\t\t3\t3\t3\t3\t0.5\t1.5\t3\t3\t\t\t\t1.5\t3\t\t3\t3\t0.5\t\t3\t3\t3\t3\t0.5',
  '\t100005\tNhân Viên 05\t65.5\t1.5\t3\t3\t\t\t\t\t3\t3\t3\t3\t0.5\t\t\t\t3\t3\t0.5\t1.5\t3\t3\t\t\t\t1.5\t3\t\t3\t3\t0.5\t\t3\t\t3\t3\t0.5\t1.5\t3\t\t3\t3\t0.5',
  '\t100006\tNhân Viên 06\t61.5\t1.5\t3\t3\t\t\t\t\t3\t3\t3\t3\t0.5\t1.5\t3\t3\t\t\t\t\t\t\t\t\t\t1.5\t3\t3\t3\t3\t\t\t3\t\t3\t3\t0.5\t1.5\t3\t\t3\t3\t0.5',
  '\t100007\tNhân Viên 07\t58.5\t1.5\t3\t3\t\t\t\t\t\t\t\t\t\t1.5\t3\t3\t\t\t\t\t\t\t3\t3\t0.5\t1.5\t3\t\t3\t3\t0.5\t1.5\t3\t3\t3\t3\t\t\t3\t3\t3\t3\t0.5',
  '\t100008\tNhân Viên 08\t63.5\t\t\t\t\t\t\t1.5\t3\t\t3\t3\t0.5\t1.5\t3\t3\t\t\t\t\t\t\t3\t3\t0.5\t\t3\t3\t3\t3\t0.5\t1.5\t3\t3\t3\t3\t\t\t3\t3\t3\t3\t0.5',
  '\t100009\tNhân Viên 09\t66\t1.5\t3\t\t3\t3\t0.5\t\t\t\t3\t3\t0.5\t1.5\t3\t3\t\t\t\t1.5\t3\t\t3\t3\t0.5\t\t\t\t3\t3\t0.5\t1.5\t3\t\t3\t3\t0.5\t\t3\t3\t3\t3\t0.5',
  '\t100010\tNhân Viên 10\t65.5\t\t\t\t3\t3\t0.5\t1.5\t3\t3\t\t\t\t\t\t\t3\t3\t0.5\t\t3\t3\t3\t3\t0.5\t1.5\t3\t3\t\t\t\t\t3\t3\t3\t3\t0.5\t\t3\t3\t3\t3\t0.5',
  '\t100011\tNhân Viên 11\t65\t1.5\t3\t3\t\t\t\t\t\t\t3\t3\t0.5\t1.5\t3\t3\t\t\t\t1.5\t3\t\t3\t3\t0.5\t\t\t\t3\t3\t0.5\t1.5\t3\t3\t3\t3\t\t\t3\t3\t3\t3\t0.5',
  '\t100012\tNhân Viên 12\t64\t1.5\t3\t\t3\t3\t0.5\t\t\t\t3\t3\t0.5\t1.5\t3\t3\t\t\t\t1.5\t3\t3\t\t\t\t1.5\t3\t\t3\t3\t0.5\t\t3\t\t3\t3\t0.5\t1.5\t3\t\t3\t3\t0.5',
  '\t100013\tNhân Viên 13\t63.5\t1.5\t3\t3\t\t\t\t\t\t\t3\t3\t0.5\t\t3\t3\t3\t3\t\t1.5\t3\t3\t\t\t\t\t\t\t3\t3\t0.5\t1.5\t3\t\t3\t3\t0.5\t\t3\t3\t3\t3\t0.5',
  '\t100014\tNhân Viên 14\t56\t\t\t\t3\t3\t0.5\t\t\t\t\t\t\t\t\t\t3\t3\t0.5\t1.5\t3\t3\t\t\t\t\t3\t3\t3\t3\t0.5\t\t3\t3\t3\t3\t\t1.5\t3\t\t3\t3\t0.5',
  '\t100015\tNhân Viên 15\t69.5\t1.5\t3\t3\t\t\t\t1.5\t3\t\t3\t3\t0.5\t\t\t\t3\t3\t0.5\t1.5\t3\t3\t\t\t\t\t3\t3\t3\t3\t0.5\t1.5\t3\t\t3\t3\t0.5\t1.5\t3\t3\t3\t3\t',
  '\t100016\tNhân Viên 16\t57.5\t\t\t\t3\t3\t0.5\t1.5\t3\t3\t\t\t\t\t\t\t3\t3\t0.5\t\t\t\t3\t3\t0.5\t1.5\t3\t3\t\t\t\t\t3\t3\t3\t3\t\t1.5\t3\t\t3\t3\t0.5',
  '\t100017\tNhân Viên 17\t61\t\t\t\t3\t3\t0.5\t1.5\t3\t3\t\t\t\t1.5\t3\t\t3\t3\t0.5\t\t\t\t3\t3\t0.5\t1.5\t3\t3\t\t\t\t1.5\t3\t\t3\t3\t0.5\t1.5\t3\t\t3\t3\t0.5',
  'BP Tiếp Đón Khách Hàng - ĐMX\t100018\tNhân Viên 18\t49.5\t1.5\t3\t3\t\t\t\t\t\t\t3\t3\t0.5\t1.5\t3\t3\t\t\t\t\t\t\t3\t3\t0.5\t1.5\t3\t3\t\t\t\t\t\t\t3\t3\t0.5\t1.5\t3\t3\t\t\t',
  '\t100019\tNhân Viên 19\t48.5\t\t\t\t3\t3\t0.5\t1.5\t3\t3\t\t\t\t\t\t\t3\t3\t0.5\t1.5\t3\t3\t\t\t\t\t\t\t3\t3\t0.5\t1.5\t3\t3\t\t\t\t\t\t\t3\t3\t0.5',
  'BP Quản Lý Siêu Thị - ĐMX\t100020\tNhân Viên 20\t57\t\t\t\t3\t3\t0.5\t1.5\t3\t\t\t\t\t\t\t\t\t3\t0.5\t1.5\t3\t3\t\t\t\t\t3\t3\t3\t3\t\t1.5\t3\t\t3\t3\t0.5\t\t3\t3\t3\t3\t',
  'BP Trưởng Ca - ĐMX\t100021\tNhân Viên 21\t68\t1.5\t3\t3\t\t\t\t\t\t3\t3\t3\t0.5\t1.5\t3\t3\t3\t\t\t\t\t\t3\t3\t0.5\t1.5\t3\t\t3\t3\t0.5\t\t3\t3\t3\t3\t\t1.5\t3\t\t3\t3\t0.5',
].join('\n');

const SAMPLE_TSV_WITHOUT_DATES = SAMPLE_TSV_WITH_DATES.split('\n').slice(1).join('\n');
const SAMPLE_TSV_DATA_ONLY = SAMPLE_TSV_WITH_DATES.split('\n').slice(2).join('\n');

test('parseStaffScheduleTSV parses all 21 employees with dates header & carry-forward departments', () => {
  const nowVN = new Date(Date.UTC(2026, 11, 1, 5, 0, 0)); // 01/12/2026
  const parsed = parseStaffScheduleTSV(SAMPLE_TSV_WITH_DATES, { nowVN });

  assert.equal(parsed.has_dates, true);
  assert.equal(parsed.week_key, '2026-11-30');
  assert.equal(parsed.day_headers[0].label, 'T2 (30/11)');
  assert.equal(parsed.day_headers[6].label, 'CN (06/12)');
  assert.equal(parsed.rows.length, 21);

  // Kiểm tra nhân viên đầu tiên
  const nv01 = parsed.rows[0];
  assert.equal(nv01.bo_phan, 'BP All In One - ĐMX');
  assert.equal(nv01.user_code, '100001');
  assert.equal(nv01.ho_ten, 'Nhân Viên 01');
  assert.equal(nv01.tong_gio, 85.5);
  assert.equal(nv01.days[0].ca_label, 'Ca 2-6');
  assert.equal(nv01.days[0].gio, '9h-21h30');
  assert.equal(nv01.days[1].ca_label, 'Ca 1-2, 4-6');
  assert.equal(nv01.days[1].gio, '7h30-12h, 15h-21h30');
  assert.equal(nv01.days[1].kind, 'gay');
  assert.equal(nv01.days[6].ca_label, 'Ca 1-3');
  assert.equal(nv01.days[6].gio, '7h30-15h');

  // Kiểm tra carry-forward bộ phận & ngày OFF
  const nv07 = parsed.rows.find((r) => r.user_code === '100007');
  assert.equal(nv07.bo_phan, 'BP All In One - ĐMX');
  assert.equal(nv07.days[1].ca_label, 'OFF');
  assert.equal(nv07.days[1].kind, 'off');

  const nv19 = parsed.rows.find((r) => r.user_code === '100019');
  assert.equal(nv19.bo_phan, 'BP Tiếp Đón Khách Hàng - ĐMX');
  assert.equal(nv19.days[0].ca_label, 'Ca 4-6');
  assert.equal(nv19.days[0].gio, '15h-21h30');

  const nv20 = parsed.rows.find((r) => r.user_code === '100020');
  assert.equal(nv20.bo_phan, 'BP Quản Lý Siêu Thị - ĐMX');

  const nv21 = parsed.rows.find((r) => r.user_code === '100021');
  assert.equal(nv21.bo_phan, 'BP Trưởng Ca - ĐMX');
  assert.equal(nv21.tong_gio, 68);
});

test('parseStaffScheduleTSV works cleanly WITHOUT date row on first line (and data-only paste)', () => {
  const nowVN = new Date(Date.UTC(2026, 11, 1, 5, 0, 0));

  const parsedNoDateRow = parseStaffScheduleTSV(SAMPLE_TSV_WITHOUT_DATES, {
    fallbackWeek: 'current',
    nowVN,
  });
  assert.equal(parsedNoDateRow.has_dates, false);
  assert.equal(parsedNoDateRow.week_key, '2026-11-30');
  assert.equal(parsedNoDateRow.rows.length, 21);

  const parsedUnscheduled = parseStaffScheduleTSV(SAMPLE_TSV_WITHOUT_DATES, {
    fallbackWeek: 'nodate',
    nowVN,
  });
  assert.equal(parsedUnscheduled.week_key, 'nodate');
  assert.equal(parsedUnscheduled.day_headers[0].label, 'T2');
  assert.equal(parsedUnscheduled.rows.length, 21);

  const parsedDataOnly = parseStaffScheduleTSV(SAMPLE_TSV_DATA_ONLY, {
    fallbackWeek: 'next',
    nowVN,
  });
  assert.equal(parsedDataOnly.week_key, '2026-12-07');
  assert.equal(parsedDataOnly.rows.length, 21);
});

test('Security: SVG XSS & disguised HTML rejected by magic-byte image validator', async () => {
  const svgFile = {
    name: 'evil.svg',
    type: 'image/svg+xml',
    async arrayBuffer() {
      return new TextEncoder().encode('<svg onload="alert(1)"></svg>').buffer;
    },
  };
  await assert.rejects(() => validateImageFile(svgFile), /SVG/i);

  const disguisedHtml = {
    name: 'fake.jpg',
    type: 'image/jpeg',
    async arrayBuffer() {
      return new TextEncoder().encode('<html><script>alert(1)</script></html>').buffer;
    },
  };
  await assert.rejects(() => validateImageFile(disguisedHtml), /Định dạng ảnh/);

  // JPEG magic bytes hợp lệ
  const jpegBytes = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 0, 16, 0x4a, 0x46, 0x49, 0x46, 0, 1, 1, 0]);
  assert.equal(detectSafeImageMime(jpegBytes.buffer), 'image/jpeg');

  // WebP magic bytes hợp lệ
  const webpBytes = new Uint8Array([0x52, 0x49, 0x46, 0x46, 0x24, 0, 0, 0, 0x57, 0x45, 0x42, 0x50, 0x56, 0x50]);
  assert.equal(detectSafeImageMime(webpBytes.buffer), 'image/webp');
});

test('Security: Push endpoint whitelist blocks SSRF URLs and allows official push providers', () => {
  assert.equal(isAllowedPushEndpoint('https://fcm.googleapis.com/fcm/send/abc'), true);
  assert.equal(isAllowedPushEndpoint('https://web.push.apple.com/Q12345'), true);
  assert.equal(isAllowedPushEndpoint('https://updates.push.services.mozilla.com/wpush/v2/xyz'), true);
  assert.equal(isAllowedPushEndpoint('https://wns2-sg2p.notify.windows.com/w/?token=1'), true);

  assert.equal(isAllowedPushEndpoint('http://fcm.googleapis.com/fcm/send/abc'), false);
  assert.equal(isAllowedPushEndpoint('https://evil.example.com/steal'), false);
  assert.equal(isAllowedPushEndpoint('https://169.254.169.254/latest/meta-data/'), false);
  assert.equal(isAllowedPushEndpoint('javascript:alert(1)'), false);
});

test('Security: parseCookies handles malformed percent-encoding safely & role mapping supports legacy DB', () => {
  const req = new Request('https://dmx275.pages.dev/', {
    headers: { Cookie: 'bad=%E0%A4%A; cf_portal_session=abc123' },
  });
  const cookies = parseCookies(req);
  assert.equal(cookies.cf_portal_session, 'abc123');
  assert.equal(cookies.bad, '%E0%A4%A');

  // Legacy D1 row: role='user', account_type='guest' -> effective role='guest', can_post=0
  const guestRow = { id: 9, username: 'pg_01', display_name: 'PG 01', role: 'user', account_type: 'guest', can_post: 1, is_active: 1 };
  assert.equal(resolveEffectiveRole(guestRow), 'guest');
  const pubGuest = formatPublicUser(guestRow);
  assert.equal(pubGuest.role, 'guest');
  assert.equal(pubGuest.can_post, 0);

  assert.deepEqual(normalizePGShiftValue('gay'), { ca: 'GÃY ( SÁNG VS CHIỀU)', gio: '8h-20h' });
  assert.deepEqual(summarizeDayShifts(['1.5', '3', '3', '', '', '']).gio, '7h30-15h');
});

test('RBAC & Token Version: Guest (PG) is blocked (403) from Posts, Coupons, Staff Schedule, Push, Post Images; allowed PG Schedule & PG-only Check-in', async () => {
  const JWT_SECRET = 'super-secret-jwt-key-for-testing-123456';
  const usersById = {
    1: { id: 1, username: 'admin', display_name: 'Admin', role: 'admin', account_type: 'admin', can_post: 1, is_active: 1, token_version: 2, created_at: 1 },
    2: { id: 2, username: 'nv_view', display_name: 'NV Xem', role: 'user', account_type: 'user', can_post: 0, is_active: 1, token_version: 1, created_at: 1 },
    3: { id: 3, username: 'nv_post', display_name: 'NV Đăng', role: 'user', account_type: 'user', can_post: 1, is_active: 1, token_version: 1, created_at: 1 },
    4: { id: 4, username: 'pg_guest', display_name: 'PG Khách', role: 'user', account_type: 'guest', can_post: 0, is_active: 1, token_version: 1, created_at: 1 },
  };

  function makeMockEnv() {
    const db = {
      prepare(sql) {
        return {
          _binds: [],
          bind(...args) {
            this._binds = args;
            return this;
          },
          async first() {
            if (sql.includes('FROM sqlite_master')) return { sql: "CREATE TABLE users (role TEXT CHECK (role IN ('admin','user')))" };
            if (sql.includes('FROM users WHERE id = ?')) return usersById[this._binds[0]] || null;
            if (sql.includes('COUNT(*) AS cnt FROM pg_staff')) return { cnt: 1 };
            if (sql.includes('FROM flyer_assignments')) return null;
            if (sql.includes('FROM staff_schedules')) return null;
            if (sql.includes('FROM checkins WHERE r2_key')) return { nhom: 'NV', user_id: 2 };
            return null;
          },
          async all() {
            if (sql.includes('PRAGMA table_info(users)')) {
              return { results: [{ name: 'id' }, { name: 'account_type' }, { name: 'token_version' }] };
            }
            if (sql.includes('FROM pg_staff')) {
              return { results: [{ id: 1, name: 'Linh PG', department: 'Samsung', sort_order: 1 }] };
            }
            if (sql.includes('FROM pg_week_shifts')) return { results: [] };
            if (sql.includes('FROM checkins')) return { results: [] };
            if (sql.includes('FROM staff_schedules')) return { results: [] };
            return { results: [] };
          },
          async run() {
            return { meta: { last_row_id: 1, changes: 1 } };
          },
        };
      },
      async batch(stmts) {
        const out = [];
        for (const s of stmts) out.push(await s.run());
        return out;
      },
    };
    const bucket = {
      async get() { return null; },
      async put() {},
      async delete() {},
    };
    return { DB: db, BUCKET: bucket, JWT_SECRET };
  }

  async function reqAs(userId, url, init = {}, tvOverride = undefined) {
    const u = usersById[userId];
    const token = await signJwt(
      { sub: u.id, role: resolveEffectiveRole(u), tv: tvOverride ?? u.token_version },
      JWT_SECRET
    );
    const headers = new Headers(init.headers || {});
    headers.set('Cookie', `cf_portal_session=${encodeURIComponent(token)}`);
    return new Request(url, { ...init, headers });
  }

  const env = makeMockEnv();

  // 1. Token version cũ bị từ chối ngay lập tức (401)
  const staleAdminReq = await reqAs(1, 'https://dmx275.pages.dev/api/posts', {}, 1);
  const staleRes = await postsApi.onRequestGet({ request: staleAdminReq, env });
  assert.equal(staleRes.status, 401);

  // 2. Tài khoản Khách (PG) bị chặn 403 ở TẤT CẢ mục nội bộ
  const guestPostsRes = await postsApi.onRequestGet({
    request: await reqAs(4, 'https://dmx275.pages.dev/api/posts'),
    env,
  });
  assert.equal(guestPostsRes.status, 403);

  const guestCouponsRes = await couponsApi.onRequestGet({
    request: await reqAs(4, 'https://dmx275.pages.dev/api/coupons'),
    env,
  });
  assert.equal(guestCouponsRes.status, 403);

  const guestStaffSchedRes = await staffScheduleApi.onRequestGet({
    request: await reqAs(4, 'https://dmx275.pages.dev/api/schedules/staff'),
    env,
  });
  assert.equal(guestStaffSchedRes.status, 403);

  const guestPushRes = await pushSubApi.onRequestGet({
    request: await reqAs(4, 'https://dmx275.pages.dev/api/push/subscribe'),
    env,
  });
  assert.equal(guestPushRes.status, 403);

  const guestPostImgRes = await imagesApi.onRequestGet({
    request: await reqAs(4, 'https://dmx275.pages.dev/api/images/posts/1/abc.jpg'),
    env,
    params: { key: ['posts', '1', 'abc.jpg'] },
  });
  assert.equal(guestPostImgRes.status, 403);

  // Khách (PG) không đọc được ảnh check-in của Nhân viên (nhom = 'NV')
  const guestNvCheckinImgRes = await imagesApi.onRequestGet({
    request: await reqAs(4, 'https://dmx275.pages.dev/api/images/checkins/2026-12/nv.jpg'),
    env,
    params: { key: ['checkins', '2026-12', 'nv.jpg'] },
  });
  assert.equal(guestNvCheckinImgRes.status, 403);

  // 3. Tài khoản Khách (PG) ĐƯỢC PHÉP vào Lịch PG, Check-in (chỉ trả PG) và Settings (chỉ marquee PG)
  const guestPgRes = await pgScheduleApi.onRequestGet({
    request: await reqAs(4, 'https://dmx275.pages.dev/api/pg/schedule'),
    env,
  });
  assert.equal(guestPgRes.status, 200);
  const pgJson = await guestPgRes.json();
  assert.equal(pgJson.can_manage_staff, false);
  assert.equal(pgJson.weeks.length, 2);

  const guestCiRes = await checkinsApi.onRequestGet({
    request: await reqAs(4, 'https://dmx275.pages.dev/api/checkins'),
    env,
  });
  assert.equal(guestCiRes.status, 200);
  const ciJson = await guestCiRes.json();
  assert.equal(ciJson.guest_only_pg, true);
  assert.deepEqual(ciJson.staff.nv, []);

  const guestSettingsRes = await settingsApi.onRequestGet({
    request: await reqAs(4, 'https://dmx275.pages.dev/api/settings'),
    env,
  });
  assert.equal(guestSettingsRes.status, 200);

  // 4. Nhân viên thường (can_post = 0) xem được lịch NV nhưng KHÔNG được dán lịch (403)
  const nvViewGetRes = await staffScheduleApi.onRequestGet({
    request: await reqAs(2, 'https://dmx275.pages.dev/api/schedules/staff'),
    env,
  });
  assert.equal(nvViewGetRes.status, 200);

  const nvViewPostRes = await staffScheduleApi.onRequestPost({
    request: await reqAs(2, 'https://dmx275.pages.dev/api/schedules/staff', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ raw_text: SAMPLE_TSV_WITHOUT_DATES, fallback_week: 'current' }),
    }),
    env,
  });
  assert.equal(nvViewPostRes.status, 403);

  // 5. Nhân viên thường có chức năng đăng bài (can_post = 1) DÁN được lịch NV (201)
  const nvPostRes = await staffScheduleApi.onRequestPost({
    request: await reqAs(3, 'https://dmx275.pages.dev/api/schedules/staff', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ raw_text: SAMPLE_TSV_WITHOUT_DATES, fallback_week: 'current' }),
    }),
    env,
  });
  assert.equal(nvPostRes.status, 201);
  const savedJson = await nvPostRes.json();
  assert.equal(savedJson.schedule.staff_count, 21);

  // Verify JWT round-trip
  const tok = await signJwt({ sub: 3, role: 'user', tv: 1 }, JWT_SECRET);
  const decoded = await verifyJwt(tok, JWT_SECRET);
  assert.equal(decoded.sub, 3);
  assert.equal(decoded.tv, 1);
});

test('Cloudflare D1+R2 Sync Bridge: enforces DMX_SYNC_SECRET, returns signed R2 check-in URLs, blocks posts/ signed URLs', async () => {
  const SYNC_SECRET = 'dmx-sync-bridge-secret-unit-test-123456';
  const JWT_SECRET = 'jwt-secret-for-image-signing-test-123456';
  let savedFlyer = null;

  const mockDb = {
    prepare(sql) {
      return {
        _binds: [],
        bind(...args) {
          this._binds = args;
          return this;
        },
        async first() {
          if (sql.includes('FROM flyer_assignments')) return savedFlyer ? { payload_json: savedFlyer } : null;
          return null;
        },
        async all() {
          if (sql.includes('FROM pg_staff')) {
            return { results: [{ id: 1, name: 'PG Test 01', department: 'Samsung', sort_order: 1 }] };
          }
          if (sql.includes('FROM checkins')) {
            return {
              results: [
                {
                  id: 10,
                  nhom: 'PG',
                  ho_ten: 'PG Test 01',
                  bo_phan: 'Samsung',
                  tuyen: 'Tuyến 1',
                  dia_diem: 'Chợ trung tâm',
                  ghi_chu: '',
                  lat: 10.77,
                  lng: 106.7,
                  accuracy: 10,
                  link_maps: 'https://www.google.com/maps?q=10.77,106.7',
                  r2_key: 'checkins/2026-12/sample.jpg',
                  created_at: 1796100000000,
                },
              ],
            };
          }
          return { results: [] };
        },
        async run() {
          if (sql.includes('INSERT INTO flyer_assignments')) {
            savedFlyer = this._binds[1];
          }
          return { meta: { last_row_id: 1, changes: 1 } };
        },
      };
    },
    async batch(stmts) {
      return Promise.all(stmts.map((s) => s.run()));
    },
  };

  const jpegBytes = new Uint8Array([0xff, 0xd8, 0xff, 0xe0]);
  const mockBucket = {
    async get(key) {
      if (key === 'checkins/2026-12/sample.jpg') {
        return {
          body: jpegBytes,
          httpEtag: '"etag-ci-1"',
          writeHttpMetadata(h) {
            h.set('Content-Type', 'image/jpeg');
          },
        };
      }
      return null;
    },
  };

  const env = { DB: mockDb, BUCKET: mockBucket, JWT_SECRET, DMX_SYNC_SECRET: SYNC_SECRET };

  // 1. Rejects missing or wrong DMX_SYNC_SECRET (401)
  const unauthRes = await syncOpsApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/sync/ops'),
    env,
  });
  assert.equal(unauthRes.status, 401);

  // 2. Authorized POST /api/sync/flyer-plan saves into D1
  const postRes = await syncFlyerApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/sync/flyer-plan', {
      method: 'POST',
      headers: { Authorization: `Bearer ${SYNC_SECRET}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({ tuan: '30/11 - 06/12', cacTuyen: [], cacPhanCong: [{ tuyenId: '1' }] }),
    }),
    env,
  });
  assert.equal(postRes.status, 200);
  assert.ok(savedFlyer);

  // 3. Authorized GET /api/sync/ops returns PG, NV, flyerPlan & signed Cloudflare R2 image URL
  const getRes = await syncOpsApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/sync/ops', {
      headers: { Authorization: `Bearer ${SYNC_SECRET}` },
    }),
    env,
  });
  assert.equal(getRes.status, 200);
  const data = await getRes.json();
  assert.equal(data.storage, 'cloudflare-d1-r2');
  assert.equal(data.pg.staff.length, 1);
  assert.equal(data.checkins.length, 1);
  assert.ok(data.checkins[0].linkAnh.startsWith('https://dmx275.pages.dev/api/images/checkins/2026-12/sample.jpg?exp='));

  // 4. Signed URL serves check-in image straight from R2 without cookie
  const imgRes = await imagesApi.onRequestGet({
    request: new Request(data.checkins[0].linkAnh),
    env,
    params: { key: ['checkins', '2026-12', 'sample.jpg'] },
  });
  assert.equal(imgRes.status, 200);
  assert.equal(imgRes.headers.get('X-Content-Type-Options'), 'nosniff');

  // 5. Signed URL helper refuses posts/ keys and tampered signatures fail verification
  assert.equal(await signCheckinImageUrl('https://dmx275.pages.dev', 'posts/1/secret.jpg', env), '');
  assert.equal(await verifyCheckinImageSignature('posts/1/secret.jpg', '9999999999', 'a'.repeat(64), env), false);
});

test('4-Tier RBAC: Manager (Quản trị viên) accesses Area Map but is blocked (403) from deleting staff/users & adding/deleting others coupons; User & Guest blocked from Area Map', async () => {
  const JWT_SECRET = 'super-secret-jwt-key-4-tier-rbac-testing';
  const usersById = {
    1: { id: 1, username: 'admin', display_name: 'Admin', role: 'admin', account_type: 'admin', can_post: 1, is_active: 1, token_version: 1, created_at: 1 },
    2: { id: 2, username: 'qtv_01', display_name: 'Quản trị viên 01', role: 'user', account_type: 'manager', can_post: 1, is_active: 1, token_version: 1, created_at: 1 },
    3: { id: 3, username: 'nv_post', display_name: 'NV Đăng bài', role: 'user', account_type: 'user', can_post: 1, is_active: 1, token_version: 1, created_at: 1 },
    4: { id: 4, username: 'pg_guest', display_name: 'PG Khách', role: 'user', account_type: 'guest', can_post: 0, is_active: 1, token_version: 1, created_at: 1 },
  };

  // Kiểm tra tương thích ngược D1 cũ cho tài khoản manager
  assert.equal(resolveEffectiveRole(usersById[2]), 'manager');
  assert.equal(formatPublicUser(usersById[2]).role, 'manager');
  assert.equal(formatPublicUser(usersById[2]).can_post, 1);

  const couponsById = {
    10: { id: 10, code: 'DMXOWN01', status: 'claimed', claimed_by: 2 },
    11: { id: 11, code: 'DMXOTHER02', status: 'claimed', claimed_by: 3 },
  };
  let savedMapPayload = null;
  let savedGoogleKey = '';

  const env = {
    JWT_SECRET,
    BUCKET: { async delete() {}, async get() { return null; } },
    DB: {
      prepare(sql) {
        return {
          _binds: [],
          bind(...args) {
            this._binds = args;
            return this;
          },
          async first() {
            if (sql.includes('FROM sqlite_master')) return { sql: "CREATE TABLE users (role TEXT CHECK (role IN ('admin','user')))" };
            if (sql.includes('FROM users WHERE id = ?')) return usersById[this._binds[0]] || null;
            if (sql.includes('FROM map_workspace_state')) {
              return savedMapPayload ? { payload_json: savedMapPayload, updated_by_name: 'QTV', updated_at: 1000 } : null;
            }
            if (sql.includes("key = 'google_places_api_key'")) {
              return savedGoogleKey ? { value: savedGoogleKey } : null;
            }
            if (sql.includes('FROM coupons WHERE id = ?')) return couponsById[this._binds[0]] || null;
            if (sql.includes('COUNT(*) AS cnt FROM pg_staff')) return { cnt: 1 };
            return null;
          },
          async all() {
            if (sql.includes('PRAGMA table_info(users)')) {
              return { results: [{ name: 'id' }, { name: 'account_type' }, { name: 'token_version' }] };
            }
            if (sql.includes('FROM users u')) return { results: Object.values(usersById).map((u) => ({ ...u, post_count: 0 })) };
            if (sql.includes('FROM pg_staff')) return { results: [{ id: 1, name: 'PG A', department: 'LG', sort_order: 1 }] };
            return { results: [] };
          },
          async run() {
            if (sql.includes('INSERT INTO map_workspace_state')) savedMapPayload = this._binds[0];
            if (sql.includes("VALUES ('google_places_api_key'")) savedGoogleKey = this._binds[0];
            if (sql.includes("DELETE FROM app_settings WHERE key = 'google_places_api_key'")) savedGoogleKey = '';
            return { meta: { last_row_id: 1, changes: 1 } };
          },
        };
      },
      async batch(stmts) {
        return Promise.all(stmts.map((s) => s.run()));
      },
    },
  };

  async function reqAs(userId, url, init = {}) {
    const u = usersById[userId];
    const token = await signJwt({ sub: u.id, role: resolveEffectiveRole(u), tv: u.token_version }, JWT_SECRET);
    const headers = new Headers(init.headers || {});
    headers.set('Cookie', `cf_portal_session=${encodeURIComponent(token)}`);
    return new Request(url, { ...init, headers });
  }

  // 1. Nhân viên (user) & Khách (guest) BỊ CHẶN 403 ở TẤT CẢ API Bản đồ khu vực
  for (const blockedUserId of [3, 4]) {
    assert.equal(
      (await mapStateApi.onRequestGet({ request: await reqAs(blockedUserId, 'https://dmx275.pages.dev/api/map/state'), env })).status,
      403
    );
    assert.equal(
      (await mapStateApi.onRequestPut({
        request: await reqAs(blockedUserId, 'https://dmx275.pages.dev/api/map/state', {
          method: 'PUT',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ radius: 3000 }),
        }),
        env,
      })).status,
      403
    );
    assert.equal(
      (await mapGeocodeApi.onRequestGet({ request: await reqAs(blockedUserId, 'https://dmx275.pages.dev/api/map/geocode?q=15.12,108.79'), env })).status,
      403
    );
    assert.equal(
      (await mapScanApi.onRequestPost({
        request: await reqAs(blockedUserId, 'https://dmx275.pages.dev/api/map/scan', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ radius: 1000 }),
        }),
        env,
      })).status,
      403
    );
    assert.equal(
      (await mapRouteApi.onRequestPost({
        request: await reqAs(blockedUserId, 'https://dmx275.pages.dev/api/map/route', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ radius: 1000 }),
        }),
        env,
      })).status,
      403
    );
  }

  // 2. Quản trị viên (manager) ĐƯỢC XEM & CẬP NHẬT Bản đồ khu vực + Geocode
  const mgrMapGet = await mapStateApi.onRequestGet({
    request: await reqAs(2, 'https://dmx275.pages.dev/api/map/state'),
    env,
  });
  assert.equal(mgrMapGet.status, 200);
  const mgrMapPut = await mapStateApi.onRequestPut({
    request: await reqAs(2, 'https://dmx275.pages.dev/api/map/state', {
      method: 'PUT',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ radius: 3000, exclude_keywords: ['điện cơ', 'sửa xe'], google_places_api_key: 'AIzaSecretKey123' }),
    }),
    env,
  });
  assert.equal(mgrMapPut.status, 200);
  const putBody = await mgrMapPut.json();
  assert.equal(putBody.workspace.radius, 3000);
  assert.equal(putBody.has_google_key, true);
  // Google API key KHÔNG BAO GIỜ bị rò rỉ dạng plaintext trong response
  assert.equal(JSON.stringify(putBody).includes('AIzaSecretKey123'), false);

  const mgrGeo = await mapGeocodeApi.onRequestGet({
    request: await reqAs(2, 'https://dmx275.pages.dev/api/map/geocode?q=15.1214,108.7922'),
    env,
  });
  assert.equal(mgrGeo.status, 200);
  const geoBody = await mgrGeo.json();
  assert.equal(geoBody.results.length, 1);
  assert.equal(geoBody.results[0].lat, 15.1214);

  // 3. Quản trị viên (manager) BỊ CHẶN 403 ở tất cả thao tác nhạy cảm:
  // - Không được truy cập trang Admin / xóa tài khoản nhân viên
  assert.equal(
    (await adminUsersApi.onRequestGet({ request: await reqAs(2, 'https://dmx275.pages.dev/api/admin/users'), env })).status,
    403
  );
  assert.equal(
    (await adminUserDetailApi.onRequestDelete({
      request: await reqAs(2, 'https://dmx275.pages.dev/api/admin/users/3', { method: 'DELETE' }),
      env,
      params: { id: '3' },
    })).status,
    403
  );
  // - Không được xóa tên PG hoặc xóa lịch nhân viên
  assert.equal(
    (await pgStaffApi.onRequestDelete({
      request: await reqAs(2, 'https://dmx275.pages.dev/api/pg/staff?id=1', { method: 'DELETE' }),
      env,
    })).status,
    403
  );
  assert.equal(
    (await staffScheduleApi.onRequestDelete({
      request: await reqAs(2, 'https://dmx275.pages.dev/api/schedules/staff?week=2026-11-30', { method: 'DELETE' }),
      env,
    })).status,
    403
  );
  // - Không được thêm mã Coupon, xem kho/lịch sử Admin, hay xóa mã Coupon
  assert.equal(
    (await couponsApi.onRequestPost({
      request: await reqAs(2, 'https://dmx275.pages.dev/api/coupons', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ raw_text: 'Ngày 03/12/2026 : Mã Coupon 1 - dùng cho Tivi 55: DMX123456' }),
      }),
      env,
    })).status,
    403
  );
  assert.equal(
    (await couponsHistoryApi.onRequestGet({ request: await reqAs(2, 'https://dmx275.pages.dev/api/coupons/history'), env })).status,
    403
  );
  assert.equal(
    (await couponsApi.onRequestDelete({
      request: await reqAs(2, 'https://dmx275.pages.dev/api/coupons?clear_all=1', { method: 'DELETE' }),
      env,
    })).status,
    403
  );
  // - Không được hoàn tác/xóa mã Coupon của người khác (403), nhưng ĐƯỢC hoàn tác mã của chính mình (200)
  assert.equal(
    (await couponsReturnApi.onRequestPost({
      request: await reqAs(2, 'https://dmx275.pages.dev/api/coupons/return', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ id: 11 }),
      }),
      env,
    })).status,
    403
  );
  assert.equal(
    (await couponsReturnApi.onRequestPost({
      request: await reqAs(2, 'https://dmx275.pages.dev/api/coupons/return', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ id: 10 }),
      }),
      env,
    })).status,
    200
  );
  // - Không được xóa check-in hay đổi cài đặt hệ thống
  assert.equal(
    (await checkinsApi.onRequestDelete({
      request: await reqAs(2, 'https://dmx275.pages.dev/api/checkins?id=1', { method: 'DELETE' }),
      env,
    })).status,
    403
  );
  assert.equal(
    (await settingsApi.onRequestPut({
      request: await reqAs(2, 'https://dmx275.pages.dev/api/settings', {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ marquee_text: 'Hack' }),
      }),
      env,
    })).status,
    403
  );

  // 4. PG Schedule & Staff Schedule trả can_delete = false cho Quản trị viên, true cho Admin
  const mgrPgSched = await (await pgScheduleApi.onRequestGet({
    request: await reqAs(2, 'https://dmx275.pages.dev/api/pg/schedule'),
    env,
  })).json();
  assert.equal(mgrPgSched.can_manage_staff, true);
  assert.equal(mgrPgSched.can_delete_staff, false);

  const adminPgSched = await (await pgScheduleApi.onRequestGet({
    request: await reqAs(1, 'https://dmx275.pages.dev/api/pg/schedule'),
    env,
  })).json();
  assert.equal(adminPgSched.can_delete_staff, true);

  // 5. Admin có toàn quyền (vào Map + xóa PG + quản lý users)
  assert.equal(
    (await mapStateApi.onRequestGet({ request: await reqAs(1, 'https://dmx275.pages.dev/api/map/state'), env })).status,
    200
  );
  assert.equal(
    (await pgStaffApi.onRequestDelete({
      request: await reqAs(1, 'https://dmx275.pages.dev/api/pg/staff?id=1', { method: 'DELETE' }),
      env,
    })).status,
    200
  );
  assert.equal(
    (await adminUsersApi.onRequestGet({ request: await reqAs(1, 'https://dmx275.pages.dev/api/admin/users'), env })).status,
    200
  );
});

test('Area Map Engine: Vietnam POI classification, deduplication, competitor exclusions & TSP route optimizer', () => {
  // 1. Phân loại chuẩn Việt Nam (khớp logic DMX-V2)
  assert.equal(classifyPlace('Siêu thị Điện Máy Xanh 275 Quang Trung'), 'he_thong_mwg');
  assert.equal(classifyPlace('Thế Giới Di Động Quang Trung'), 'he_thong_mwg');
  assert.equal(classifyPlace('TopZone Quảng Ngãi'), 'he_thong_mwg');
  assert.equal(classifyPlace('Siêu thị Điện Máy Chợ Lớn'), 'doi_thu');
  assert.equal(classifyPlace('FPT Shop 120 Quang Trung'), 'doi_thu');
  assert.equal(classifyPlace('Cửa hàng Điện lạnh Minh Hoàng'), 'doi_thu');
  assert.equal(classifyPlace('Cửa hàng Điện cơ Hùng Phát', '', 'doi_thu', true), null); // Bị loại bởi từ khóa mặc định "điện cơ"
  assert.equal(classifyPlace('Cửa hàng Điện cơ Hùng Phát', '', 'doi_thu', true, []), 'doi_thu'); // Khi bỏ từ khóa -> hiện lại
  assert.equal(classifyPlace('Điện máy Điện cơ Minh Phát'), null); // Khớp "điện máy" nhưng vẫn bị loại bởi "điện cơ"
  assert.equal(classifyPlace('Điện máy Điện cơ Minh Phát', '', null, false, []), 'doi_thu');
  assert.equal(classifyPlace('Quán Thịt Chó Bắc Giang'), 'khac'); // KHÔNG nhầm sang Chợ
  assert.equal(classifyPlace('Quán Ốc Nóng Cô Lan'), 'khac');
  assert.equal(classifyPlace('Chợ Quảng Ngãi'), 'cho');
  assert.equal(classifyPlace('Trường Tiểu học Chánh Lộ'), 'truong_hoc');
  assert.equal(classifyPlace('Trường Đại học Phạm Văn Đồng'), 'truong_hoc');
  assert.equal(classifyPlace('Trường THPT Trần Quốc Tuấn'), 'truong_hoc');
  assert.equal(classifyPlace('Trương Mầm Non 2/9'), 'truong_hoc');
  assert.equal(classifyPlace('Trương Quang Trọng'), null); // Tên đường/nhân vật KHÔNG nhầm thành Trường học!
  assert.equal(classifyPlace('UBND Phường Chánh Lộ'), null);
  assert.equal(classifyPlace('ATM Vietcombank'), null);

  // 2. Hợp nhất & loại trùng ưu tiên Google > OSM + loại trừ đối thủ riêng lẻ
  const center = { lat: 15.1214, lng: 108.7922, ten: 'ĐMX 275' };
  const rawPlaces = [
    { id: 'osm_1', ten: 'FPT Shop', dia_chi: 'Quang Trung', loai: 'doi_thu', lat: 15.1220, lng: 108.7925, nguon: 'OSM' },
    { id: 'gg_1', ten: 'FPT Shop 275', dia_chi: 'Quang Trung', loai: 'doi_thu', lat: 15.1221, lng: 108.7926, nguon: 'Google' },
    { id: 'osm_2', ten: 'Điện Máy Chợ Lớn', dia_chi: 'Lê Lợi', loai: 'doi_thu', lat: 15.1250, lng: 108.7950, nguon: 'OSM' },
    { id: 'osm_3', ten: 'Chợ Quảng Ngãi', dia_chi: 'Nguyễn Nghiêm', loai: 'cho', lat: 15.1265, lng: 108.7980, nguon: 'OSM' },
    { id: 'osm_4', ten: 'Trường THPT Trần Quốc Tuấn', dia_chi: 'Quang Trung', loai: 'truong_hoc', lat: 15.1170, lng: 108.7880, nguon: 'OSM' },
    { id: 'osm_far', ten: 'Chợ Rất Xa', dia_chi: 'Xa', loai: 'cho', lat: 15.2500, lng: 108.9500, nguon: 'OSM' },
  ];

  const merged = mergeAndDedupePlaces(rawPlaces, [center], 2000, ['điện cơ'], [{ id: 'osm_2', ten: 'Điện Máy Chợ Lớn' }]);
  assert.equal(merged.length, 3); // gg_1 (thắng osm_1), osm_3 (Chợ), osm_4 (Trường); osm_2 bị loại trừ, osm_far ngoài 2km
  assert.equal(merged.find((x) => x.loai === 'doi_thu')?.nguon, 'Google');

  // 3. Parse direct coords & Google Maps URLs
  assert.deepEqual(parseDirectCoords('15.1214, 108.7922'), { lat: 15.1214, lng: 108.7922 });
  assert.deepEqual(parseDirectCoords('https://www.google.com/maps/@15.1214,108.7922,17z'), { lat: 15.1214, lng: 108.7922 });

  // 4. Tối ưu tuyến phát tờ rơi TSP & format chỉ dẫn tiếng Việt OSRM
  const stops = selectOptimalFlyerStops(center, merged, 2000);
  assert.equal(stops.length, 3);
  assert.equal(stops[0].stt_tuyen, 1);

  const fallbackRoute = buildFallbackRoute(center, 'ĐMX 275', stops);
  assert.ok(fallbackRoute.tong_quang_duong_m > 0);
  assert.ok(fallbackRoute.thoi_gian_xe_may_phut >= 2);
  assert.ok(fallbackRoute.thoi_gian_di_bo_phut >= 3);
  assert.equal(fallbackRoute.la_duong_thuc_te, false);

  const instructions = formatOsrmInstructions(
    [
      {
        distance: 450,
        steps: [
          { maneuver: { type: 'depart', modifier: 'right' }, name: 'Quang Trung', distance: 220 },
          { maneuver: { type: 'turn', modifier: 'left' }, name: 'Lê Lợi', distance: 230 },
          { maneuver: { type: 'arrive' }, name: '', distance: 0 },
        ],
      },
    ],
    'ĐMX 275',
    [stops[0]]
  );
  assert.equal(instructions[0].hanh_dong, '🚩 Xuất phát');
  assert.ok(instructions.some((s) => s.hanh_dong === '⬅️ Rẽ trái' && s.noi_dung.includes('Lê Lợi')));
  assert.ok(instructions.some((s) => s.la_diem_dung && s.hanh_dong === '📍 Điểm #1'));
});

test('Area Map Multi-Source: ArcGIS World Places & Photon OSM parse Vietnamese POIs cleanly', async () => {
  const center = { lat: 15.126256, lng: 108.80275 };
  const fakeFetch = async (url) => {
    if (String(url).includes('geocode.arcgis.com')) {
      const cat = new URL(url).searchParams.get('category') || '';
      if (cat.includes('Consumer Electronics')) {
        return new Response(
          JSON.stringify({
            candidates: [
              { attributes: { PlaceName: 'Tiệm Điện Tử Trọng Dân', Place_addr: 'Quang Trung' }, location: { x: 108.8032, y: 15.1268 } },
              { attributes: { PlaceName: 'Tiệm Điện Cơ Minh', Place_addr: 'Quang Trung' }, location: { x: 108.8035, y: 15.1270 } },
            ],
          }),
          { status: 200 }
        );
      }
      if (cat.includes('Market')) {
        return new Response(
          JSON.stringify({
            candidates: [
              { attributes: { PlaceName: 'Chợ Nghĩa Lộ', Place_addr: 'Quảng Ngãi' }, location: { x: 108.801, y: 15.124 } },
              { attributes: { PlaceName: 'Đại Lý Gạo Hồng Liên', Place_addr: 'Quảng Ngãi' }, location: { x: 108.802, y: 15.125 } },
            ],
          }),
          { status: 200 }
        );
      }
      return new Response(JSON.stringify({ candidates: [] }), { status: 200 });
    }
    if (String(url).includes('photon.komoot.io')) {
      return new Response(
        JSON.stringify({
          features: [
            {
              properties: { name: 'Chợ Quảng Ngãi', osm_id: 101, osm_key: 'amenity', osm_value: 'marketplace', street: 'Nguyễn Nghiêm' },
              geometry: { coordinates: [108.805, 15.128] },
            },
            {
              properties: { name: 'Trương Quang Trọng', osm_id: 102, osm_key: 'highway', osm_value: 'residential' },
              geometry: { coordinates: [108.804, 15.127] },
            },
          ],
        }),
        { status: 200 }
      );
    }
    return new Response('', { status: 502 });
  };

  const arc = await queryArcGisPlaces(center, 2000, ['điện cơ'], fakeFetch);
  assert.equal(arc.ok, true);
  assert.ok(arc.items.some((x) => x.ten === 'Tiệm Điện Tử Trọng Dân' && x.loai === 'doi_thu'));
  assert.equal(arc.items.some((x) => x.ten.includes('Điện Cơ')), false);
  assert.ok(arc.items.some((x) => x.ten === 'Chợ Nghĩa Lộ' && x.loai === 'cho'));
  assert.equal(arc.items.some((x) => x.ten.includes('Đại Lý Gạo')), false);

  const photon = await queryPhotonOsm(center, 2000, ['điện cơ'], fakeFetch);
  assert.equal(photon.ok, true);
  assert.ok(photon.items.some((x) => x.ten === 'Chợ Quảng Ngãi' && x.loai === 'cho'));
  assert.equal(photon.items.some((x) => x.ten === 'Trương Quang Trọng'), false);
});


test('Area Map Upgrades: Short Google Maps link resolution, DMS coords & non-overlapping Zone sanitization', async () => {
  // 1. DMS coords & !2d!3d & Apple Maps
  const dms = parseDirectCoords(`15°07'34.5"N 108°48'09.9"E`);
  assert.ok(dms && Math.abs(dms.lat - 15.12625) < 0.001 && Math.abs(dms.lng - 108.80275) < 0.001);
  assert.deepEqual(parseDirectCoords('https://maps.apple.com/?ll=15.126256,108.80275'), { lat: 15.126256, lng: 108.80275 });
  assert.equal(
    extractPlaceNameFromMapUrl('https://www.google.com/maps/place/Si%C3%AAu+th%E1%BB%8B+%C4%90i%E1%BB%87n+M%C3%A1y+Xanh/@15.126256,108.80275,17z'),
    'Siêu thị Điện Máy Xanh'
  );

  // 2. Giải mã link rút gọn maps.app.goo.gl qua redirect
  const fakeRedirectFetch = async (url) => {
    if (String(url).includes('maps.app.goo.gl')) {
      return new Response('', {
        status: 302,
        headers: {
          location: 'https://www.google.com/maps/place/%C4%90MX+275+Quang+Trung/@15.126256,108.80275,17z/data=!3d15.126256!4d108.80275',
        },
      });
    }
    return new Response('', { status: 404 });
  };
  const resolved = await resolveMapLink('Siêu thị\nhttps://maps.app.goo.gl/TestDMX275', fakeRedirectFetch);
  assert.ok(resolved);
  assert.equal(resolved.lat, 15.126256);
  assert.equal(resolved.lng, 108.80275);
  assert.equal(resolved.name, 'ĐMX 275 Quang Trung');

  // 3. Sanitize zones: đảm bảo không có ô lưới nào chồng lấn giữa 2 khối
  const cleanZones = sanitizeZones([
    {
      id: 'z1',
      ten: 'Khu Nghĩa Lộ',
      mau: '#EF4444',
      uu_tien: 'A',
      phu_trach: 'NV Lệ',
      trang_thai: 'dang_trien_khai',
      cells: [[0, 0], [0, 1], [1, 0]],
    },
    {
      id: 'z2',
      ten: 'Khu Cẩm Thành',
      mau: '#3B82F6',
      uu_tien: 'B',
      phu_trach: 'PG Chi',
      trang_thai: 'hoan_thanh',
      cells: [[0, 1], [2, 2]], // [0,1] bị trùng với z1 -> phải tự động loại khỏi z2
    },
  ]);
  assert.equal(cleanZones.length, 2);
  assert.equal(cleanZones[0].cells.length, 3);
  assert.deepEqual(cleanZones[1].cells, [[2, 2]]);
  assert.equal(cleanZones[1].so, 2);
});

test('Multi-Tenant Satellite Isolation: separate PG staff, Web users, login & flyer plans per App tenant', async () => {
  const SYNC_SECRET = 'multi-tenant-sync-secret-test-987654';
  const JWT_SECRET = 'multi-tenant-jwt-secret-test-987654';

  const state = {
    nextUserId: 1,
    nextPgId: 1,
    users: [],
    pgStaff: [],
    flyerByTenant: new Map(),
  };

  const mockDb = {
    prepare(sql) {
      return {
        _binds: [],
        bind(...args) {
          this._binds = args;
          return this;
        },
        async first() {
          if (sql.includes('FROM sqlite_master')) return { sql: "CREATE TABLE users (role TEXT CHECK (role IN ('admin','manager','user','guest')))" };
          if (sql.includes('FROM login_attempts')) return null;
          if (sql.includes("FROM users WHERE tenant_id = ? AND role = 'admin'")) {
            return state.users.find((u) => u.tenant_id === this._binds[0] && u.role === 'admin') || null;
          }
          if (sql.includes('FROM users WHERE tenant_id = ? AND username = ?')) {
            return state.users.find((u) => u.tenant_id === this._binds[0] && u.username.toLowerCase() === String(this._binds[1]).toLowerCase()) || null;
          }
          if (sql.includes('FROM users WHERE id = ? AND tenant_id = ?')) {
            return state.users.find((u) => u.id === this._binds[0] && u.tenant_id === this._binds[1]) || null;
          }
          if (sql.includes('FROM users WHERE id = ?')) {
            return state.users.find((u) => u.id === this._binds[0]) || null;
          }
          if (sql.includes('MAX(sort_order)')) {
            const list = state.pgStaff.filter((p) => p.tenant_id === this._binds[0]);
            return { mx: list.reduce((m, p) => Math.max(m, p.sort_order), 0) };
          }
          if (sql.includes('FROM flyer_assignments WHERE tenant_id = ?')) {
            const v = state.flyerByTenant.get(this._binds[0]);
            return v ? { payload_json: v } : null;
          }
          if (sql.includes('COUNT(*) AS cnt FROM users WHERE tenant_id = ?')) {
            return { cnt: state.users.filter((u) => u.tenant_id === this._binds[0] && u.is_active === 1).length };
          }
          return null;
        },
        async all() {
          if (sql.includes('PRAGMA table_info(users)')) {
            return { results: [{ name: 'id' }, { name: 'tenant_id' }, { name: 'account_type' }, { name: 'token_version' }] };
          }
          if (sql.includes('FROM users WHERE tenant_id = ?')) {
            return { results: state.users.filter((u) => u.tenant_id === this._binds[0]) };
          }
          if (sql.includes('FROM users WHERE username = ?')) {
            return { results: state.users.filter((u) => u.username.toLowerCase() === String(this._binds[0]).toLowerCase()) };
          }
          if (sql.includes('FROM pg_staff') && sql.includes('tenant_id = ?')) {
            return {
              results: state.pgStaff
                .filter((p) => p.tenant_id === this._binds[0] && p.is_active === 1)
                .sort((a, b) => a.sort_order - b.sort_order),
            };
          }
          return { results: [] };
        },
        async run() {
          if (sql.includes('INSERT INTO pg_staff')) {
            const [tenant_id, name, department, sort_order, updated_at] = this._binds;
            const ex = state.pgStaff.find((p) => p.tenant_id === tenant_id && p.name.toLowerCase() === name.toLowerCase());
            if (ex) {
              ex.department = department || ex.department;
              ex.is_active = 1;
              ex.updated_at = updated_at;
            } else {
              state.pgStaff.push({ id: state.nextPgId++, tenant_id, name, department, sort_order, is_active: 1, updated_at });
            }
            return { meta: { last_row_id: state.nextPgId - 1, changes: 1 } };
          }
          if (sql.includes('UPDATE pg_staff SET is_active = 0')) {
            const [, id, tenant_id] = this._binds;
            const ex = state.pgStaff.find((p) => p.id === id && p.tenant_id === tenant_id);
            if (ex) ex.is_active = 0;
            return { meta: { changes: ex ? 1 : 0 } };
          }
          if (sql.includes('INSERT INTO users')) {
            const id = state.nextUserId++;
            if (this._binds.length === 6) {
              const [tenant_id, username, display_name, password_hash, salt, created_at] = this._binds;
              state.users.push({ id, tenant_id, username, display_name, password_hash, salt, role: 'admin', account_type: 'admin', can_post: 1, is_active: 1, token_version: 1, created_at });
            } else {
              const [tenant_id, username, display_name, password_hash, salt, role, account_type, can_post, created_at] = this._binds;
              state.users.push({ id, tenant_id, username, display_name, password_hash, salt, role, account_type, can_post, is_active: 1, token_version: 1, created_at });
            }
            return { meta: { last_row_id: id, changes: 1 } };
          }
          if (sql.includes('INSERT INTO flyer_assignments')) {
            state.flyerByTenant.set(this._binds[0], this._binds[1]);
            return { meta: { changes: 1 } };
          }
          return { meta: { last_row_id: 1, changes: 1 } };
        },
      };
    },
    async batch(stmts) {
      const out = [];
      for (const s of stmts) out.push(await s.run());
      return out;
    },
  };

  const env = { DB: mockDb, BUCKET: { async delete() {} }, DMX_SYNC_SECRET: SYNC_SECRET, JWT_SECRET };
  const syncHdr = { Authorization: `Bearer ${SYNC_SECRET}`, 'Content-Type': 'application/json' };

  // 1. Tenant 'dung' adds 2 PGs, tenant 'duongnt' adds 1 different PG
  const rPgDung = await syncPgStaffApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/sync/pg-staff?tenant=dung', {
      method: 'POST',
      headers: syncHdr,
      body: JSON.stringify({ bulk_text: 'LỆ SH - GIA DỤNG\nTÀI - ICT' }),
    }),
    env,
  });
  assert.equal(rPgDung.status, 201);
  assert.equal((await rPgDung.json()).staff.length, 2);

  const rPgDuong = await syncPgStaffApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/sync/pg-staff?tenant=duongnt', {
      method: 'POST',
      headers: syncHdr,
      body: JSON.stringify({ name: 'MAI SAMSUNG', department: 'ĐIỆN TỬ' }),
    }),
    env,
  });
  assert.equal(rPgDuong.status, 201);
  const pgDuongJson = await rPgDuong.json();
  assert.equal(pgDuongJson.staff.length, 1);
  assert.equal(pgDuongJson.staff[0].ten, 'MAI SAMSUNG');

  // 2. Both tenants create Web account with SAME username 'pg' (different passwords)
  const rUserDung = await syncWebUsersApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/sync/web-users?tenant=dung', {
      method: 'POST',
      headers: syncHdr,
      body: JSON.stringify({ username: 'pg', display_name: 'PG Cụm Dũng', password: 'dungpass123', role: 'guest' }),
    }),
    env,
  });
  assert.equal(rUserDung.status, 201);

  const rUserDuong = await syncWebUsersApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/sync/web-users?tenant=duongnt', {
      method: 'POST',
      headers: syncHdr,
      body: JSON.stringify({ username: 'pg', display_name: 'PG Cụm Dương', password: 'duongpass123', role: 'guest' }),
    }),
    env,
  });
  assert.equal(rUserDuong.status, 201);

  // 3. Login into ?w=duongnt as 'pg' binds strictly to tenant 'duongnt'
  const loginRes = await loginApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/auth/login', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ tenant_id: 'duongnt', username: 'pg', password: 'duongpass123' }),
    }),
    env,
  });
  assert.equal(loginRes.status, 200);
  const loginData = await loginRes.json();
  assert.equal(loginData.user.tenant_id, 'duongnt');
  const setCookie = loginRes.headers.get('Set-Cookie');

  // 4. Push 2 routes for 'dung' and 4 routes for 'duongnt' -> each Check-in only sees its OWN routes & PG list!
  await syncFlyerApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/sync/flyer-plan?tenant=dung', {
      method: 'POST',
      headers: syncHdr,
      body: JSON.stringify({ cacTuyen: [{ soThuTu: 1, ten: 'Tuyến 1' }, { soThuTu: 2, ten: 'Tuyến 2' }], cacPhanCong: [] }),
    }),
    env,
  });
  await syncFlyerApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/sync/flyer-plan?tenant=duongnt', {
      method: 'POST',
      headers: syncHdr,
      body: JSON.stringify({
        cacTuyen: [{ soThuTu: 1, ten: 'T1' }, { soThuTu: 2, ten: 'T2' }, { soThuTu: 3, ten: 'T3' }, { soThuTu: 4, ten: 'T4' }],
        cacPhanCong: [],
      }),
    }),
    env,
  });

  const ciDuongRes = await checkinsApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/checkins', { headers: { Cookie: setCookie } }),
    env,
  });
  assert.equal(ciDuongRes.status, 200);
  const ciDuongData = await ciDuongRes.json();
  assert.equal(ciDuongData.staff.pg.length, 1);
  assert.equal(ciDuongData.staff.pg[0].ten, 'MAI SAMSUNG');
  assert.equal(ciDuongData.schedule.cacTuyen.length, 4);

  // 5. /api/sync/ops?tenant=dung returns ONLY dung's 2 PGs & 2 routes
  const opsDungRes = await syncOpsApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/sync/ops?tenant=dung', { headers: { Authorization: `Bearer ${SYNC_SECRET}` } }),
    env,
  });
  assert.equal(opsDungRes.status, 200);
  const opsDungData = await opsDungRes.json();
  assert.equal(opsDungData.tenantId, 'dung');
  assert.equal(opsDungData.pg.staff.length, 2);
  assert.equal(opsDungData.flyerPlan.cacTuyen.length, 2);

  // 6. Auto-provision owner account for new tenant 'sieuthi_x' using App PBKDF2 hash/salt -> login works immediately!
  const { generateSaltHex, hashPassword } = await import('../functions/_lib/auth.js');
  const appSalt = generateSaltHex();
  const appHash = await hashPassword('AppPass#2026', appSalt);
  const provRes = await syncProvisionOwnerApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/sync/provision-owner?tenant=sieuthi_x', {
      method: 'POST',
      headers: syncHdr,
      body: JSON.stringify({
        username: 'sieuthi_x',
        display_name: 'SIEUTHI_X',
        password_hash: appHash,
        salt: appSalt,
        is_active: true,
        sync_password: true,
      }),
    }),
    env,
  });
  assert.equal(provRes.status, 201);

  const ownerLogin = await loginApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/auth/login', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ tenant_id: 'sieuthi_x', username: 'sieuthi_x', password: 'AppPass#2026' }),
    }),
    env,
  });
  assert.equal(ownerLogin.status, 200);
  const ownerJson = await ownerLogin.json();
  assert.equal(ownerJson.user.role, 'admin');
  assert.equal(ownerJson.user.tenant_id, 'sieuthi_x');
});

test('Multi-tenant /api/sync/staff-schedule isolates Nhân viên strictly per tenant (dung vs duongnt)', async () => {
  const { DatabaseSync } = await import('node:sqlite');
  const sqlite = new DatabaseSync(':memory:');
  const wrapStmt = (sql, bound = []) => ({
    bind(...args) {
      return wrapStmt(sql, args);
    },
    async first() {
      return sqlite.prepare(sql).get(...bound) ?? null;
    },
    async all() {
      return { results: sqlite.prepare(sql).all(...bound) };
    },
    async run() {
      const info = sqlite.prepare(sql).run(...bound);
      return { success: true, meta: { changes: Number(info.changes || 0) } };
    },
  });
  const DB = {
    prepare: (sql) => wrapStmt(sql),
    async batch(stmts) {
      const out = [];
      for (const s of stmts) out.push(await s.run());
      return out;
    },
  };
  const SYNC_SECRET = 'staff-sync-secret-2026';
  const env = { DB, DMX_SYNC_SECRET: SYNC_SECRET };
  const hdr = { Authorization: `Bearer ${SYNC_SECRET}`, 'Content-Type': 'application/json' };

  // 1. Seed legacy staff into tenant 'dung'
  const rDungAdd = await syncStaffScheduleApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/sync/staff-schedule?tenant=dung', {
      method: 'POST',
      headers: hdr,
      body: JSON.stringify({
        items: [
          { ho_ten: 'Nguyễn Văn Dũng', bo_phan: 'Quản lý', user_code: '10001' },
          { ho_ten: 'Trần Thị Thu', bo_phan: 'Thu ngân', user_code: '10002' },
        ],
      }),
    }),
    env,
  });
  assert.equal(rDungAdd.status, 201);
  const dungData = await rDungAdd.json();
  assert.equal(dungData.staff.length, 2);

  // 2. New tenant 'duongnt' starts completely empty (ZERO leak from 'dung')
  const rDuongInit = await syncStaffScheduleApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/sync/staff-schedule?tenant=duongnt', {
      headers: { Authorization: `Bearer ${SYNC_SECRET}` },
    }),
    env,
  });
  assert.equal(rDuongInit.status, 200);
  const duongInit = await rDuongInit.json();
  assert.equal(duongInit.staff.length, 0);

  // 3. Add 1 employee + bulk list into 'duongnt'
  const rDuongOne = await syncStaffScheduleApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/sync/staff-schedule?tenant=duongnt', {
      method: 'POST',
      headers: hdr,
      body: JSON.stringify({ ho_ten: 'Lê Minh Dương', bo_phan: 'Tư vấn', user_code: '65255' }),
    }),
    env,
  });
  assert.equal(rDuongOne.status, 201);
  assert.equal((await rDuongOne.json()).staff.length, 1);

  const rDuongBulk = await syncStaffScheduleApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/sync/staff-schedule?tenant=duongnt', {
      method: 'POST',
      headers: hdr,
      body: JSON.stringify({ bulk_text: 'Phạm Thảo - Kho, Võ An - Giao lắp' }),
    }),
    env,
  });
  assert.equal(rDuongBulk.status, 201);
  const duongAfterBulk = await rDuongBulk.json();
  assert.equal(duongAfterBulk.staff.length, 3);

  // 4. Delete 1 employee from 'duongnt' -> 'dung' stays 100% untouched
  const rDel = await syncStaffScheduleApi.onRequestDelete({
    request: new Request('https://dmx275.pages.dev/api/sync/staff-schedule?tenant=duongnt&name=' + encodeURIComponent('Phạm Thảo'), {
      method: 'DELETE',
      headers: { Authorization: `Bearer ${SYNC_SECRET}` },
    }),
    env,
  });
  assert.equal(rDel.status, 200);
  assert.equal((await rDel.json()).staff.length, 2);

  const rDungCheck = await syncStaffScheduleApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/sync/staff-schedule?tenant=dung', {
      headers: { Authorization: `Bearer ${SYNC_SECRET}` },
    }),
    env,
  });
  const dungCheck = await rDungCheck.json();
  assert.equal(dungCheck.staff.length, 2);
  assert.equal(dungCheck.staff[0].ho_ten, 'Nguyễn Văn Dũng');
});

test('Sticker Event Google Sheet Parser: SSRF-safe URL validation & multi-layout MWG sheet parsing', () => {
  const ok = parseGoogleSheetUrl(
    'https://docs.google.com/spreadsheets/d/1qH833SDcgxvmz_m914WXxyPp-KZgtjsk2LCM6nl4aWs/edit?gid=54561999#gid=54561999'
  );
  assert.equal(ok.valid, true);
  assert.equal(ok.spreadsheetId, '1qH833SDcgxvmz_m914WXxyPp-KZgtjsk2LCM6nl4aWs');
  assert.equal(ok.gid, '54561999');

  assert.equal(parseGoogleSheetUrl('http://127.0.0.1/spreadsheets/d/abc123456789012345').valid, false);
  assert.equal(parseGoogleSheetUrl('https://evil.example/spreadsheets/d/abc123456789012345').valid, false);

  const tabs = extractTabsFromHtmlView(
    'items.push({name: "S\\u1ea3n ph\\u1ea9m gi\\u00e1 s\\u1ed1c", pageUrl: "", gid: "54561999"}); items.push({name: "Gia dụng", gid: "53538492"});'
  );
  assert.equal(tabs.length, 2);
  assert.equal(tabs[0].gid, '54561999');
  assert.equal(tabs[1].name, 'Gia dụng');

  // Bảng mô tả giá sốc có 2 giá gộp trong 1 ô (Nồi lẩu 550.000đ & Nồi áp suất 1,190,000đ) + miễn phí
  const trafficCsv = [
    'Loại sản phẩm,,Mã sản phẩm,Tên sản phẩm,Hướng xử lý,Lưu ý',
    'SẢN PHẨM KÉO TRAFFIC,"Bộ dao 3 món giá sốc 10.000đ/bộ\n10 suất/ngày",1033241000544,Bộ dao Delites 3 món,,',
    'SẢN PHẨM GIÁ SỐC,"Nồi lẩu giá sốc 550.000đ hoặc Nồi áp suất 1,190,000đ",4844151000220,Nồi lẩu đa năng Kangaroo 4 lít,,',
    ',,4844151000343,Nồi áp suất Kangaroo 5L,,',
    'Lucky Draw 0đ,"Nồi cơm điện tử – Miễn phí",4844158000253,Nồi cơm điện tử 1.5L Sunhouse,,',
  ].join('\n');
  const parsedTraffic = parseEventSheetTab(trafficCsv, { gid: '54561999', name: 'Giá sốc' });
  assert.equal(parsedTraffic.items.length, 4);
  assert.equal(parsedTraffic.items[0].loaiKM, 'SẢN PHẨM KÉO TRAFFIC');
  assert.equal(parsedTraffic.items[0].giaEvent, 10000);
  assert.equal(parsedTraffic.items[1].giaEvent, 550000);
  assert.equal(parsedTraffic.items[2].giaEvent, 1190000);
  assert.equal(parsedTraffic.items[3].isFree, true);

  // Bảng Gia dụng có bảng Loại trừ bên trái cắt ngang ở dòng 3 -> không làm đứt bảng giá bên phải
  const giaDungCsv = [
    'Ngành hàng,Ontop,Thời gian,NOTE,Loại trừ,,Loại KM,NHÓM HÀNG,Mã sản phẩm,Tên sản phẩm,Giá bán gốc,Giá KM,Giá bán Event',
    '484,10%,11/12,Note,Excl,,Ụ giá sốc,Áp suất,4844151000343,Nồi áp suất Kangaroo,2.260.000,1.850.000,1.520.000',
    ',,DANH SÁCH SẢN PHẨM LOẠI TRỪ,,,,Ụ giá sốc,Quạt đứng,4844159000201,Quạt đứng Lifan,790.000,490.000,490.000',
    ',,NHÓM HÀNG,Mã sản phẩm,Tên sản phẩm,,Ụ giá sốc,Bàn ủi khô,2727122812200,Bàn ủi khô Electrolux,360.000,340.000,290.000',
    ',,Bàn ủi khô,2727122812200,Bàn ủi khô Electrolux,,Ụ giá sốc,Bàn ủi khô,2702009000100,Bàn ủi khô Philips,450.000,430.000,360.000',
  ].join('\n');
  const parsedGD = parseEventSheetTab(giaDungCsv, { gid: '53538492', name: 'Gia dụng' });
  assert.equal(parsedGD.items.length, 4);
  assert.equal(parsedGD.priced_count, 4);
  assert.equal(parsedGD.items[3].maSP, '2702009000100');
  assert.equal(parsedGD.items[3].giaEvent, 360000);
});

test('Sticker RBAC & Multi-Tenant Isolation: Admin/Manager edit link, Staff views/prints, Guest/PG Manager blocked (403)', async () => {
  const { DatabaseSync } = await import('node:sqlite');
  const sqlite = new DatabaseSync(':memory:');
  sqlite.exec(`
    CREATE TABLE users (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      tenant_id TEXT NOT NULL DEFAULT 'dung',
      username TEXT NOT NULL,
      display_name TEXT NOT NULL DEFAULT '',
      password_hash TEXT NOT NULL DEFAULT 'x',
      salt TEXT NOT NULL DEFAULT 'x',
      role TEXT NOT NULL,
      account_type TEXT NOT NULL DEFAULT '',
      can_post INTEGER NOT NULL DEFAULT 0,
      is_active INTEGER NOT NULL DEFAULT 1,
      token_version INTEGER NOT NULL DEFAULT 1,
      created_at INTEGER NOT NULL DEFAULT 1
    );
  `);
  const insertUser = (tenantId, username, role, accountType) => {
    const info = sqlite
      .prepare('INSERT INTO users (tenant_id, username, display_name, role, account_type) VALUES (?, ?, ?, ?, ?)')
      .run(tenantId, username, username, role, accountType);
    return Number(info.lastInsertRowid);
  };
  const adminDungId = insertUser('dung', 'admin_dung', 'admin', 'admin');
  const mgrDungId = insertUser('dung', 'qtv_dung', 'manager', 'manager');
  const staffDungId = insertUser('dung', 'nv_dung', 'user', 'user');
  const guestDungId = insertUser('dung', 'pg_dung', 'guest', 'guest');
  const pgMgrDungId = insertUser('dung', 'qlpg_dung', 'guest', 'pg_manager');
  const staffOtherId = insertUser('duongnt', 'nv_duong', 'user', 'user');

  const wrapStmt = (sql, bound = []) => ({
    bind(...args) {
      return wrapStmt(sql, args);
    },
    async first() {
      return sqlite.prepare(sql).get(...bound) ?? null;
    },
    async all() {
      return { results: sqlite.prepare(sql).all(...bound) };
    },
    async run() {
      const info = sqlite.prepare(sql).run(...bound);
      return { success: true, meta: { changes: Number(info.changes || 0) } };
    },
  });
  const env = { DB: { prepare: (sql) => wrapStmt(sql) }, JWT_SECRET: 'sticker-rbac-jwt-secret-2026' };
  const makeCookie = async (uid) => `cf_portal_session=${await signJwt({ sub: uid, tv: 1 }, env.JWT_SECRET)}`;

  const sheetUrl =
    'https://docs.google.com/spreadsheets/d/1qH833SDcgxvmz_m914WXxyPp-KZgtjsk2LCM6nl4aWs/edit?gid=54561999#gid=54561999';

  // 1. Guest & PG Manager bị chặn hoàn toàn (403)
  for (const blockedUid of [guestDungId, pgMgrDungId]) {
    const cookie = await makeCookie(blockedUid);
    const rGet = await stickerConfigApi.onRequestGet({
      request: new Request('https://dmx275.pages.dev/api/sticker/config', { headers: { Cookie: cookie } }),
      env,
    });
    assert.equal(rGet.status, 403);
    const rPut = await stickerConfigApi.onRequestPut({
      request: new Request('https://dmx275.pages.dev/api/sticker/config', {
        method: 'PUT',
        headers: { Cookie: cookie, 'Content-Type': 'application/json' },
        body: JSON.stringify({ sheet_url: sheetUrl }),
      }),
      env,
    });
    assert.equal(rPut.status, 403);
    const rSheet = await stickerEventSheetApi.onRequestGet({
      request: new Request('https://dmx275.pages.dev/api/sticker/event-sheet', { headers: { Cookie: cookie } }),
      env,
    });
    assert.equal(rSheet.status, 403);
  }

  // 2. Nhân viên (user) KHÔNG được PUT link (403), nhưng ĐƯỢC GET config (can_edit_link: false)
  const staffCookie = await makeCookie(staffDungId);
  const rStaffPut = await stickerConfigApi.onRequestPut({
    request: new Request('https://dmx275.pages.dev/api/sticker/config', {
      method: 'PUT',
      headers: { Cookie: staffCookie, 'Content-Type': 'application/json' },
      body: JSON.stringify({ sheet_url: sheetUrl }),
    }),
    env,
  });
  assert.equal(rStaffPut.status, 403);

  // 3. Quản trị viên (manager) ĐƯỢC PUT link Google Sheet
  const mgrCookie = await makeCookie(mgrDungId);
  const rMgrPut = await stickerConfigApi.onRequestPut({
    request: new Request('https://dmx275.pages.dev/api/sticker/config', {
      method: 'PUT',
      headers: { Cookie: mgrCookie, 'Content-Type': 'application/json' },
      body: JSON.stringify({ sheet_url: sheetUrl, sheet_title: 'EVENT THÁNG 12' }),
    }),
    env,
  });
  assert.equal(rMgrPut.status, 200);
  const mgrSaved = await rMgrPut.json();
  assert.equal(mgrSaved.can_edit_link, true);
  assert.equal(mgrSaved.sheet_title, 'EVENT THÁNG 12');

  // 4. Admin ĐƯỢC GET & PUT link
  const adminCookie = await makeCookie(adminDungId);
  const rAdminGet = await stickerConfigApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/sticker/config', { headers: { Cookie: adminCookie } }),
    env,
  });
  assert.equal(rAdminGet.status, 200);
  const adminCfg = await rAdminGet.json();
  assert.equal(adminCfg.can_edit_link, true);
  assert.equal(adminCfg.sheet_url, sheetUrl);

  // 5. Nhân viên cụm 'dung' đọc được config (can_edit_link: false) & tải được bảng giá qua mock fetchFn
  const rStaffGet = await stickerConfigApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/sticker/config', { headers: { Cookie: staffCookie } }),
    env,
  });
  assert.equal(rStaffGet.status, 200);
  const staffCfg = await rStaffGet.json();
  assert.equal(staffCfg.can_edit_link, false);
  assert.equal(staffCfg.sheet_url, sheetUrl);

  const mockFetch = async (url) => {
    if (String(url).includes('/htmlview')) {
      return new Response('items.push({name: "Gia dụng", gid: "53538492"});', { status: 200 });
    }
    return new Response('NHÓM HÀNG,Mã sản phẩm,Tên sản phẩm,Giá bán gốc,Giá bán Event\nChảo,1033263000919,Chảo Elmich 26cm,840.000,390.000', {
      status: 200,
    });
  };
  const rStaffSheet = await stickerEventSheetApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/sticker/event-sheet', { headers: { Cookie: staffCookie } }),
    env,
    fetchFn: mockFetch,
  });
  assert.equal(rStaffSheet.status, 200);
  const sheetData = await rStaffSheet.json();
  assert.equal(sheetData.configured, true);
  assert.equal(sheetData.items.length, 1);
  assert.equal(sheetData.items[0].giaEvent, 390000);

  // 6. Tách biệt đa cụm: Nhân viên cụm 'duongnt' KHÔNG thấy link của cụm 'dung'
  const otherCookie = await makeCookie(staffOtherId);
  const rOtherCfg = await stickerConfigApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/sticker/config', { headers: { Cookie: otherCookie } }),
    env,
  });
  const otherCfg = await rOtherCfg.json();
  assert.equal(otherCfg.sheet_url, '');
});

test('Super Account duongnt on Web 275: default universal login across any workspace, SSO auto-entry, cross-tenant switching, and 100% stealth in all user lists', async () => {
  const { DatabaseSync } = await import('node:sqlite');
  const ssoApi = await import('../functions/api/auth/sso.js');
  const tenantsApi = await import('../functions/api/auth/tenants.js');
  const storageApi = await import('../functions/api/admin/storage.js');
  const { listEligibleStaffUsers } = await import('../functions/_lib/orders.js');

  const sqlite = new DatabaseSync(':memory:');
  sqlite.exec(`
    CREATE TABLE users (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      tenant_id TEXT NOT NULL DEFAULT 'dung',
      username TEXT NOT NULL,
      display_name TEXT NOT NULL DEFAULT '',
      password_hash TEXT NOT NULL DEFAULT '',
      salt TEXT NOT NULL DEFAULT '',
      role TEXT NOT NULL DEFAULT 'user',
      account_type TEXT NOT NULL DEFAULT 'user',
      can_post INTEGER NOT NULL DEFAULT 1,
      is_active INTEGER NOT NULL DEFAULT 1,
      token_version INTEGER NOT NULL DEFAULT 1,
      created_at INTEGER NOT NULL DEFAULT 1
    );
    CREATE TABLE posts (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      tenant_id TEXT NOT NULL DEFAULT 'dung',
      title TEXT NOT NULL,
      category TEXT NOT NULL DEFAULT 'Thông báo',
      content TEXT NOT NULL DEFAULT '',
      author_id INTEGER NOT NULL,
      created_at INTEGER NOT NULL DEFAULT 1,
      updated_at INTEGER NOT NULL DEFAULT 1
    );
    CREATE TABLE post_images (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      tenant_id TEXT NOT NULL DEFAULT 'dung',
      post_id INTEGER NOT NULL,
      r2_key TEXT NOT NULL,
      filename TEXT NOT NULL DEFAULT '',
      content_type TEXT NOT NULL DEFAULT 'image/webp',
      size_bytes INTEGER NOT NULL DEFAULT 0,
      sort_order INTEGER NOT NULL DEFAULT 0,
      created_at INTEGER NOT NULL DEFAULT 1
    );
  `);

  const wrapStmt = (sql, bound = []) => ({
    bind(...args) {
      return wrapStmt(sql, args);
    },
    async first() {
      return sqlite.prepare(sql).get(...bound) ?? null;
    },
    async all() {
      return { results: sqlite.prepare(sql).all(...bound) };
    },
    async run() {
      const info = sqlite.prepare(sql).run(...bound);
      return {
        success: true,
        meta: {
          changes: Number(info.changes || 0),
          last_row_id: Number(info.lastInsertRowid || 0),
        },
      };
    },
  });
  const DB = {
    prepare: (sql) => wrapStmt(sql),
    async batch(stmts) {
      const out = [];
      for (const s of stmts) out.push(await s.run());
      return out;
    },
  };

  const env = {
    DB,
    JWT_SECRET: 'web275-super-admin-jwt-secret-key-2026',
    DMX_SYNC_SECRET: 'super-sync-secret-2026',
    SUPER_ADMIN_PASS: 'DuongSuper#2026',
    ADMIN_USER: 'admin_dung',
    ADMIN_PASS: 'DungAdmin#123',
  };

  // Seed a post in tenant 'dung' and a user + post in tenant 'sieuthi_x'
  await syncWebUsersApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/sync/web-users?tenant=sieuthi_x', {
      method: 'POST',
      headers: { Authorization: `Bearer ${env.DMX_SYNC_SECRET}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({ username: 'quanly_x', display_name: 'Quản lý X', password: 'PassX#123', role: 'admin' }),
    }),
    env,
  });
  sqlite.prepare("INSERT INTO posts (tenant_id, title, content, author_id) VALUES ('dung', 'Bài nội bộ cụm Dũng', 'ND1', 1)").run();
  sqlite.prepare("INSERT INTO posts (tenant_id, title, content, author_id) VALUES ('sieuthi_x', 'Bài mật cụm Siêu thị X', 'ND2', 1)").run();

  // 1. Default login as duongnt directly into '?w=sieuthi_x' even though duongnt was NEVER created in 'sieuthi_x'!
  const loginRes = await loginApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/auth/login', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ username: 'duongnt', password: 'DuongSuper#2026', tenant_id: 'sieuthi_x' }),
    }),
    env,
  });
  assert.equal(loginRes.status, 200);
  const loginData = await loginRes.json();
  assert.equal(loginData.user.username, 'duongnt');
  assert.equal(loginData.user.role, 'admin');
  assert.equal(loginData.user.is_super_admin, true);
  assert.equal(loginData.user.tenant_id, 'sieuthi_x');
  const superCookie = loginRes.headers.get('Set-Cookie').split(';')[0];

  // duongnt immediately reads posts of 'sieuthi_x'
  const postsXRes = await postsApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/posts', { headers: { Cookie: superCookie } }),
    env,
  });
  assert.equal(postsXRes.status, 200);
  const postsX = await postsXRes.json();
  assert.equal(postsX.posts.length, 1);
  assert.equal(postsX.posts[0].title, 'Bài mật cụm Siêu thị X');

  // 2. duongnt lists all tenants via GET /api/auth/tenants and switches to 'dung'
  const tenantsRes = await tenantsApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/auth/tenants', { headers: { Cookie: superCookie } }),
    env,
  });
  assert.equal(tenantsRes.status, 200);
  const tenantsData = await tenantsRes.json();
  const tenantIds = tenantsData.tenants.map((t) => t.tenant_id);
  assert.ok(tenantIds.includes('dung'));
  assert.ok(tenantIds.includes('sieuthi_x'));

  const switchRes = await tenantsApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/auth/tenants', {
      method: 'POST',
      headers: { Cookie: superCookie, 'Content-Type': 'application/json' },
      body: JSON.stringify({ tenant_id: 'dung' }),
    }),
    env,
  });
  assert.equal(switchRes.status, 200);
  const switchedCookie = switchRes.headers.get('Set-Cookie').split(';')[0];

  const postsDungRes = await postsApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/posts', { headers: { Cookie: switchedCookie } }),
    env,
  });
  const postsDung = await postsDungRes.json();
  assert.equal(postsDung.posts.length, 1);
  assert.equal(postsDung.posts[0].title, 'Bài nội bộ cụm Dũng');

  // 3. 1-Click SSO auto-entry (/api/auth/sso) works without password prompt
  const ssoToken = await signJwt({ typ: 'dmx275_sso', sub: 'duongnt', tid: 'sieuthi_x' }, env.DMX_SYNC_SECRET);
  const ssoRes = await ssoApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/auth/sso', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ token: ssoToken, tenant_id: 'sieuthi_x' }),
    }),
    env,
  });
  assert.equal(ssoRes.status, 200);
  const ssoUser = (await ssoRes.json()).user;
  assert.equal(ssoUser.is_super_admin, true);
  assert.equal(ssoUser.tenant_id, 'sieuthi_x');

  // 4. Stealth check: 'duongnt' NEVER appears in ANY account list or count across all tenants (including tenant 'duongnt'!)
  for (const tid of ['dung', 'sieuthi_x', 'duongnt']) {
    const syncUsersRes = await syncWebUsersApi.onRequestGet({
      request: new Request(`https://dmx275.pages.dev/api/sync/web-users?tenant=${tid}`, {
        headers: { Authorization: `Bearer ${env.DMX_SYNC_SECRET}` },
      }),
      env,
    });
    const syncUsers = await syncUsersRes.json();
    assert.equal(syncUsers.users.some((u) => u.username.toLowerCase() === 'duongnt'), false);

    const eligible = await listEligibleStaffUsers(env, tid);
    assert.equal(eligible.some((u) => u.username.toLowerCase() === 'duongnt'), false);
  }

  // Even inside tenant 'duongnt', admin/users and admin/storage report 0 visible accounts (duongnt is completely hidden)
  const swSelf = await tenantsApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/auth/tenants', {
      method: 'POST',
      headers: { Cookie: superCookie, 'Content-Type': 'application/json' },
      body: JSON.stringify({ tenant_id: 'duongnt' }),
    }),
    env,
  });
  const selfCookie = swSelf.headers.get('Set-Cookie').split(';')[0];
  const adminListSelf = await (await adminUsersApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/admin/users', { headers: { Cookie: selfCookie } }),
    env,
  })).json();
  assert.equal(adminListSelf.users.length, 0);

  const storageSelf = await (await storageApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/admin/storage', { headers: { Cookie: selfCookie } }),
    env,
  })).json();
  assert.equal(storageSelf.user_count, 0);

  const opsSelf = await (await syncOpsApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/sync/ops?tenant=duongnt', {
      headers: { Authorization: `Bearer ${env.DMX_SYNC_SECRET}` },
    }),
    env,
  })).json();
  assert.equal(opsSelf.webUserCount, 0);

  // Regular Admin ('quanly_x') gets 403 on /api/auth/tenants and 409 if trying to create 'duongnt'
  const loginX = await loginApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/auth/login', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ username: 'quanly_x', password: 'PassX#123', tenant_id: 'sieuthi_x' }),
    }),
    env,
  });
  const xCookie = loginX.headers.get('Set-Cookie').split(';')[0];
  const xTenantsAttempt = await tenantsApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/auth/tenants', { headers: { Cookie: xCookie } }),
    env,
  });
  assert.equal(xTenantsAttempt.status, 403);

  const shadowAttempt = await adminUsersApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/admin/users', {
      method: 'POST',
      headers: { Cookie: xCookie, 'Content-Type': 'application/json' },
      body: JSON.stringify({ username: 'duongnt', password: 'Password123', role: 'admin' }),
    }),
    env,
  });
  assert.equal(shadowAttempt.status, 409);
});

test('Unified Web 275 + App DMX Hub: 1-D1 schema, App owner login/SSO, 5-tier RBAC, multi-store MSNV isolation, partitioned sync & 409 lock, D1 merge & DMXHubCore', async () => {
  const fs = await import('node:fs');
  const path = await import('node:path');
  const { fileURLToPath } = await import('node:url');
  const { DatabaseSync } = await import('node:sqlite');

  const { hashPassword, generateSaltHex } = await import('../functions/_lib/auth.js');
  const ssoApi = await import('../functions/api/auth/sso.js');
  const hubBootstrapApi = await import('../functions/api/hub/bootstrap.js');
  const hubStoresApi = await import('../functions/api/hub/stores.js');
  const hubDayApi = await import('../functions/api/hub/day.js');
  const hubMyPerfApi = await import('../functions/api/hub/my-performance.js');
  const hubOcrApi = await import('../functions/api/hub/ocr-scan.js');
  const hubAiBriefingApi = await import('../functions/api/hub/ai-briefing.js');
  const hubLineApi = await import('../functions/api/hub/line.js');
  const hubFbApi = await import('../functions/api/hub/fb-messenger.js');
  const d1MergeApi = await import('../functions/api/admin/d1-merge.js');
  await import('../public/dmx-hub-core.js');

  // 0. Kiểm tra lõi tính toán dùng chung DMXHubCore (PC + PWA + App parity)
  const Core = globalThis.DMXHubCore;
  assert.ok(Core, 'DMXHubCore must attach to globalThis');
  assert.deepEqual(Core.getTopBottomQuota(5), { topCount: 1, bottomCount: 1 });
  assert.deepEqual(Core.getTopBottomQuota(6), { topCount: 2, bottomCount: 2 });
  assert.deepEqual(Core.getTopBottomQuota(8), { topCount: 3, bottomCount: 3 });
  assert.deepEqual(Core.getColumnBadge(1, 5), { text: 'TOP 1', isTop: true });
  assert.equal(Core.getColumnBadge(3, 5), null);
  assert.deepEqual(Core.getColumnBadge(5, 5), { text: 'BOTTOM', isTop: false });
  const revCalc = Core.computeRevenueOverview(
    { doanhThu: { doanhThuThuc: 500, doanhThuQuyDoi: 600, targetQuyDoi: 1000, soNgayDaQua: 15, tongSoNgay: 30 } },
    { phanTramTargetLuyKe: 110 },
    '2026-12-15',
    { realtime: false }
  );
  assert.equal(Math.round(revCalc.targetQD), 1100);
  assert.equal(Math.round(revCalc.duKienQD), 1200);

  // 1. Khởi tạo D1 hợp nhất trực tiếp từ dmx275-web/schema.sql
  const __dirname = path.dirname(fileURLToPath(import.meta.url));
  const schemaSql = fs.readFileSync(path.join(__dirname, '..', 'schema.sql'), 'utf8');
  const sqlite = new DatabaseSync(':memory:');
  sqlite.exec(schemaSql);

  const wrapStmt = (sql, bound = []) => ({
    bind(...args) {
      return wrapStmt(sql, args);
    },
    async first() {
      return sqlite.prepare(sql).get(...bound) ?? null;
    },
    async all() {
      return { results: sqlite.prepare(sql).all(...bound) };
    },
    async run() {
      const info = sqlite.prepare(sql).run(...bound);
      return {
        success: true,
        meta: {
          changes: Number(info.changes || 0),
          last_row_id: Number(info.lastInsertRowid || 0),
        },
      };
    },
  });
  const DB = {
    prepare: (sql) => wrapStmt(sql),
    async batch(stmts) {
      const out = [];
      for (const s of stmts) out.push(await s.run());
      return out;
    },
  };

  const env = {
    DB,
    BUCKET: { async get() { return null; }, async put() {}, async delete() {} },
    JWT_SECRET: 'unified-hub-jwt-secret-key-2026-abcdef',
    DMX_SYNC_SECRET: 'unified-hub-sync-secret-2026-abcdef',
    SUPER_ADMIN_PASS: 'DuongSuper#2026',
  };

  // 2. Seed Chủ siêu thị từ bảng App iOS (dmx_users + 2 siêu thị trong dmx_sieu_thi)
  const ownerId = 'owner-dung-uuid-001';
  const ownerSalt = generateSaltHex();
  const ownerHash = await hashPassword('DungOwner#2026', ownerSalt);
  const nowIso = '2026-12-17T08:00:00.000Z';
  sqlite.prepare(
    `INSERT INTO dmx_users (id, username, email, password_hash, salt, la_admin, cho_dung_bot, cho_xem_thi_dua_tinh, cho_xem_don_hang_xa, cho_chot_tuyen_to_roi, cho_dung_web, is_active, token_version, created_at)
     VALUES (?, 'dung_st', 'dung@dmx.vn', ?, ?, 0, 1, 1, 1, 1, 1, 1, 1, ?)`
  ).run(ownerId, ownerHash, ownerSalt, nowIso);

  sqlite.prepare(
    `INSERT INTO dmx_sieu_thi (id, nguoi_dung_id, ma_sieu_thi, ten_sieu_thi, cai_dat, ngay_tao, ngay_cap_nhat)
     VALUES ('st-275qt', ?, '275QT', 'ĐMX 275 QUANG TRUNG', '{}', ?, ?)`
  ).run(ownerId, nowIso, nowIso);

  // Đăng nhập Web 275 trực tiếp bằng tài khoản App iOS (chưa từng có dòng trong bảng users)
  const ownerLoginRes = await loginApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/auth/login', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ username: 'dung_st', password: 'DungOwner#2026', tenant_id: 'dung_st' }),
    }),
    env,
  });
  assert.equal(ownerLoginRes.status, 200);
  const ownerLoginJson = await ownerLoginRes.json();
  assert.equal(ownerLoginJson.user.role, 'admin');
  assert.equal(ownerLoginJson.user.tenant_id, 'dung_st');
  const adminCookie = ownerLoginRes.headers.get('Set-Cookie').split(';')[0];

  // SSO 1 chạm từ App iOS sang Web 275 cho Chủ siêu thị thường (không chỉ duongnt)
  const ownerSsoTok = await signJwt({ typ: 'dmx275_sso', sub: 'dung_st', tid: 'dung_st' }, env.DMX_SYNC_SECRET);
  const ownerSsoRes = await ssoApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/auth/sso', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ token: ownerSsoTok, tenant_id: 'dung_st' }),
    }),
    env,
  });
  assert.equal(ownerSsoRes.status, 200);
  assert.equal((await ownerSsoRes.json()).user.role, 'admin');

  // 3. Admin thêm siêu thị thứ 2 (512BS) và tạo 4 tài khoản phân quyền (manager, user có ma_nv=24939, guest PG, pg_manager)
  const createStore2Res = await hubStoresApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/hub/stores', {
      method: 'POST',
      headers: { Cookie: adminCookie, 'Content-Type': 'application/json' },
      body: JSON.stringify({ action: 'create', ma_sieu_thi: '512BS', ten_sieu_thi: 'ĐMX 512 BÌNH SƠN' }),
    }),
    env,
  });
  assert.equal(createStore2Res.status, 201);
  const createStore2Json = await createStore2Res.json();
  const store2Id = createStore2Json.store_id;
  assert.equal(createStore2Json.stores.length, 2);

  async function createAndLoginRole(username, password, role, ma_nv = '') {
    const cRes = await adminUsersApi.onRequestPost({
      request: new Request('https://dmx275.pages.dev/api/admin/users', {
        method: 'POST',
        headers: { Cookie: adminCookie, 'Content-Type': 'application/json' },
        body: JSON.stringify({ username, display_name: username.toUpperCase(), password, role, ma_nv }),
      }),
      env,
    });
    assert.equal(cRes.status, 201);
    const createdUser = (await cRes.json()).user;
    if (ma_nv) assert.equal(createdUser.ma_nv, ma_nv);

    const lRes = await loginApi.onRequestPost({
      request: new Request('https://dmx275.pages.dev/api/auth/login', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ username, password, tenant_id: 'dung_st' }),
      }),
      env,
    });
    assert.equal(lRes.status, 200);
    return lRes.headers.get('Set-Cookie').split(';')[0];
  }

  const managerCookie = await createAndLoginRole('truongca01', 'Manager#2026', 'manager');
  const staffCookie = await createAndLoginRole('nv_hung', 'Staff#2026', 'user', '24939');
  const guestPgCookie = await createAndLoginRole('pg_samsung', 'GuestPG#2026', 'guest');
  const pgMgrCookie = await createAndLoginRole('ql_pg01', 'PgMgr#2026', 'pg_manager');

  // 4. Đồng bộ phân vùng (Partitioned Sync) + Khóa lạc quan (409 Conflict) + Che khóa Gemini
  const patchAdminRes = await hubDayApi.onRequestPatch({
    request: new Request('https://dmx275.pages.dev/api/hub/day', {
      method: 'PATCH',
      headers: { Cookie: adminCookie, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        store_id: 'st-275qt',
        ngay: '2026-12-17',
        cai_dat_patch: {
          phanTramTargetLuyKe: 110,
          geminiApiKey: 'AIzaSyDummySecretKeyForUnitTest9876',
          danhSachNhanVien: [
            { maNV: '10001', hoTen: 'Trần Top Một' },
            { maNV: '10002', hoTen: 'Lê Hạng Hai' },
            { maNV: '24939', hoTen: 'Nguyễn Văn Hùng' },
            { maNV: '10004', hoTen: 'Phạm Hạng Bốn' },
            { maNV: '10005', hoTen: 'Hoàng Cuối Bảng' },
          ],
        },
        sections: {
          doanhThu: { doanhThuThuc: 900, doanhThuQuyDoi: 1100, targetQuyDoi: 1000 },
          danhSachThiDua: [{ tenNganhHang: 'Tivi', tenNganhHangGoc: 'Tivi', loaiChiTieu: 'SL', target: 50, thucHien: 45 }],
          doanhThuNhanVien: [
            { maNV: '10001', hoTen: 'Trần Top Một', doanhThuQD: 350, soLuong: 18, gioCong: 120 },
            { maNV: '10002', hoTen: 'Lê Hạng Hai', doanhThuQD: 260, soLuong: 14, gioCong: 118 },
            { maNV: '24939', hoTen: 'Nguyễn Văn Hùng', doanhThuQD: 220, soLuong: 12, gioCong: 115 },
            { maNV: '10004', hoTen: 'Phạm Hạng Bốn', doanhThuQD: 160, soLuong: 9, gioCong: 110 },
            { maNV: '10005', hoTen: 'Hoàng Cuối Bảng', doanhThuQD: 110, soLuong: 5, gioCong: 100 },
          ],
          thiDuaNhanVien: { tivi: { '24939': 12, '10001': 16 } },
        },
      }),
    }),
    env,
  });
  assert.equal(patchAdminRes.status, 200);
  const patchAdminJson = await patchAdminRes.json();
  assert.equal(patchAdminJson.data_version, 1);
  assert.equal(patchAdminJson.cai_dat.geminiApiKey, undefined);
  assert.equal(patchAdminJson.cai_dat.geminiApiKeyMask, '••••9876');

  // Manager cập nhật phân vùng Realtime song song -> giữ nguyên 100% dữ liệu Lũy kế của Admin, tăng data_version lên 2
  const patchMgrRes = await hubDayApi.onRequestPatch({
    request: new Request('https://dmx275.pages.dev/api/hub/day', {
      method: 'PATCH',
      headers: { Cookie: managerCookie, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        store_id: 'st-275qt',
        ngay: '2026-12-17',
        sections: {
          doanhThuRealtime: { doanhThuThuc: 85, doanhThuQuyDoi: 102, targetQuyDoi: 95 },
          doanhThuNhanVienRealtime: [
            { maNV: '24939', hoTen: 'Nguyễn Văn Hùng', doanhThuQD: 32, soLuong: 3 },
            { maNV: '10001', hoTen: 'Trần Top Một', doanhThuQD: 28, soLuong: 2 },
          ],
        },
      }),
    }),
    env,
  });
  assert.equal(patchMgrRes.status, 200);
  const patchMgrJson = await patchMgrRes.json();
  assert.equal(patchMgrJson.data_version, 2);
  assert.equal(patchMgrJson.du_lieu.doanhThu.doanhThuQuyDoi, 1100);
  assert.equal(patchMgrJson.du_lieu.doanhThuRealtime.doanhThuQuyDoi, 102);

  // Thiết bị gửi expected_version cũ (1) với strict_version: true -> nhận cảnh báo xung đột 409
  const stalePatchRes = await hubDayApi.onRequestPatch({
    request: new Request('https://dmx275.pages.dev/api/hub/day', {
      method: 'PATCH',
      headers: { Cookie: adminCookie, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        store_id: 'st-275qt',
        ngay: '2026-12-17',
        expected_version: 1,
        strict_version: true,
        sections: { doanhThu: { doanhThuQuyDoi: 999 } },
      }),
    }),
    env,
  });
  assert.equal(stalePatchRes.status, 409);
  const staleJson = await stalePatchRes.json();
  assert.equal(staleJson.conflict, true);
  assert.equal(staleJson.current_version, 2);

  // Admin nhập thêm dữ liệu siêu thị 2 (512BS) nơi nhân viên 24939 cũng đóng góp doanh thu (đứng Top 1/4)
  const patchStore2Res = await hubDayApi.onRequestPatch({
    request: new Request('https://dmx275.pages.dev/api/hub/day', {
      method: 'PATCH',
      headers: { Cookie: adminCookie, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        store_id: store2Id,
        ngay: '2026-12-17',
        sections: {
          doanhThu: { doanhThuQuyDoi: 600, targetQuyDoi: 600 },
          doanhThuNhanVien: [
            { maNV: '24939', hoTen: 'Nguyễn Văn Hùng', doanhThuQD: 210, soLuong: 11, gioCongHoTro: 36 },
            { maNV: '20002', hoTen: 'Đặng Văn B', doanhThuQD: 150, soLuong: 8 },
            { maNV: '20003', hoTen: 'Võ Thị C', doanhThuQD: 130, soLuong: 7 },
            { maNV: '20004', hoTen: 'Ngô Văn D', doanhThuQD: 110, soLuong: 6 },
          ],
          doanhThuNhanVienRealtime: [
            { maNV: '24939', hoTen: 'Nguyễn Văn Hùng', doanhThuQD: 18, soLuong: 2 },
          ],
        },
      }),
    }),
    env,
  });
  assert.equal(patchStore2Res.status, 200);

  // 5. Kiểm tra giới hạn quyền của Quản trị viên (Manager)
  const mgrBootstrap = await (await hubBootstrapApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/hub/bootstrap?store_id=st-275qt&ngay=2026-12-17', {
      headers: { Cookie: managerCookie },
    }),
    env,
  })).json();
  assert.equal(mgrBootstrap.mode, 'management_full');
  assert.equal(mgrBootstrap.cai_dat.geminiApiKey, undefined);
  assert.equal(mgrBootstrap.cai_dat.geminiApiKeyMask, undefined);

  const mgrEditGeminiAttempt = await hubDayApi.onRequestPatch({
    request: new Request('https://dmx275.pages.dev/api/hub/day', {
      method: 'PATCH',
      headers: { Cookie: managerCookie, 'Content-Type': 'application/json' },
      body: JSON.stringify({ store_id: 'st-275qt', cai_dat_patch: { geminiApiKey: 'stolen-key' } }),
    }),
    env,
  });
  assert.equal(mgrEditGeminiAttempt.status, 403);

  const mgrDeleteStoreAttempt = await hubStoresApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/hub/stores', {
      method: 'POST',
      headers: { Cookie: managerCookie, 'Content-Type': 'application/json' },
      body: JSON.stringify({ action: 'delete', store_id: store2Id }),
    }),
    env,
  });
  assert.equal(mgrDeleteStoreAttempt.status, 403);

  const mgrLineOtpAttempt = await hubLineApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/hub/line', {
      method: 'POST',
      headers: { Cookie: managerCookie, 'Content-Type': 'application/json' },
      body: JSON.stringify({ action: 'group_code' }),
    }),
    env,
  });
  assert.equal(mgrLineOtpAttempt.status, 403);

  const mgrMergeAttempt = await d1MergeApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/admin/d1-merge', {
      method: 'POST',
      headers: { Cookie: managerCookie, 'Content-Type': 'application/json' },
      body: JSON.stringify({ mode: 'export_backup' }),
    }),
    env,
  });
  assert.equal(mgrMergeAttempt.status, 403);

  // 6. Kiểm tra Nhân viên (user gắn ma_nv=24939): tổng hợp ĐA SIÊU THỊ, quota 1 Top/1 Bottom cho siêu thị <=5 NV, cô lập dữ liệu đồng nghiệp
  const oldFetch = globalThis.fetch;
  globalThis.fetch = async (input) => {
    const u = String(input);
    if (u.includes('generativelanguage.googleapis.com')) {
      return Response.json({
        candidates: [{ content: { parts: [{ text: '🔥 Hùng ơi đang ở giữa bảng 275QT và dẫn đầu 512BS, bứt tốc lên Top 1 cả 2 siêu thị luôn nhé!' }] } }],
      });
    }
    throw new Error(`Unexpected external fetch: ${u}`);
  };
  try {
    const staffBootRes = await hubBootstrapApi.onRequestGet({
      request: new Request('https://dmx275.pages.dev/api/hub/bootstrap?ngay=2026-12-17', {
        headers: { Cookie: staffCookie },
      }),
      env,
    });
    assert.equal(staffBootRes.status, 200);
    const staffBoot = await staffBootRes.json();
    assert.equal(staffBoot.mode, 'staff_personal');
    assert.equal(staffBoot.readonly_board, null);
    assert.equal(staffBoot.personal.linked, true);
    assert.equal(staffBoot.personal.ma_nv, '24939');
    assert.equal(staffBoot.personal.store_count, 2);
    assert.equal(staffBoot.personal.tong_doanh_thu_luy_ke, 430); // 220 + 210
    assert.equal(staffBoot.personal.tong_doanh_thu_realtime, 50); // 32 + 18

    const card275 = staffBoot.personal.stores.find((s) => s.ma_sieu_thi === '275QT');
    const card512 = staffBoot.personal.stores.find((s) => s.ma_sieu_thi === '512BS');
    assert.ok(card275 && card512);
    // 275QT có 5 nhân viên -> quota 1 Top & 1 Bottom -> Hạng 3/5 là Middle
    assert.deepEqual(card275.quota, { topCount: 1, bottomCount: 1 });
    assert.equal(card275.luy_ke.rank, 3);
    assert.equal(card275.luy_ke.tier, 'middle');
    assert.equal(card275.suc_khoe.so_mon_dat, 1); // 12 / (50/5 = 10) -> 120% Đạt!
    assert.match(card275.ai_cheer, /Hùng/);
    // Không rò rỉ bất kỳ danh sách đồng nghiệp nào trong thẻ cá nhân
    assert.equal('doanhThuNhanVien' in card275, false);

    // 512BS có 4 nhân viên -> quota 1 Top & 1 Bottom -> Hạng 1/4 là Top
    assert.deepEqual(card512.quota, { topCount: 1, bottomCount: 1 });
    assert.equal(card512.luy_ke.rank, 1);
    assert.equal(card512.luy_ke.tier, 'top');

    const staffPerfRes = await hubMyPerfApi.onRequestGet({
      request: new Request('https://dmx275.pages.dev/api/hub/my-performance?ngay=2026-12-17', {
        headers: { Cookie: staffCookie },
      }),
      env,
    });
    assert.equal(staffPerfRes.status, 200);
  } finally {
    globalThis.fetch = oldFetch;
  }

  // Nhân viên bị chặn 403 xem bảng tổng hợp khi Admin chưa mở allow_staff_board_view, và chặn 403 mọi thao tác sửa/OCR
  const staffDayLocked = await hubDayApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/hub/day?store_id=st-275qt&ngay=2026-12-17', {
      headers: { Cookie: staffCookie },
    }),
    env,
  });
  assert.equal(staffDayLocked.status, 403);

  const staffPatchBlocked = await hubDayApi.onRequestPatch({
    request: new Request('https://dmx275.pages.dev/api/hub/day', {
      method: 'PATCH',
      headers: { Cookie: staffCookie, 'Content-Type': 'application/json' },
      body: JSON.stringify({ store_id: 'st-275qt', ngay: '2026-12-17', sections: { doanhThu: { doanhThuQuyDoi: 1 } } }),
    }),
    env,
  });
  assert.equal(staffPatchBlocked.status, 403);

  const staffOcrBlocked = await hubOcrApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/hub/ocr-scan', {
      method: 'POST',
      headers: { Cookie: staffCookie, 'Content-Type': 'application/json' },
      body: JSON.stringify({ images: [{ data_base64: 'AAAA', mime_type: 'image/jpeg' }] }),
    }),
    env,
  });
  assert.equal(staffOcrBlocked.status, 403);

  // Admin bật allow_staff_board_view = true -> Nhân viên xem được bảng chỉ đọc (không lộ Gemini Key), nhưng vẫn bị chặn 403 nếu sửa
  const policyOnRes = await hubStoresApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/hub/stores', {
      method: 'POST',
      headers: { Cookie: adminCookie, 'Content-Type': 'application/json' },
      body: JSON.stringify({ action: 'set_policy', allow_staff_board_view: true }),
    }),
    env,
  });
  assert.equal(policyOnRes.status, 200);

  const staffDayReadonly = await hubDayApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/hub/day?store_id=st-275qt&ngay=2026-12-17', {
      headers: { Cookie: staffCookie },
    }),
    env,
  });
  assert.equal(staffDayReadonly.status, 200);
  const staffDayJson = await staffDayReadonly.json();
  assert.equal(staffDayJson.cai_dat.geminiApiKey, undefined);
  assert.equal(staffDayJson.dataset.du_lieu.doanhThu.doanhThuQuyDoi, 1100);

  // 7. Kiểm tra PG (guest & pg_manager): CHẶN 403 TUYỆT ĐỐI ở 100% API kinh doanh /api/hub/*
  for (const pgCookie of [guestPgCookie, pgMgrCookie]) {
    const rBoot = await hubBootstrapApi.onRequestGet({
      request: new Request('https://dmx275.pages.dev/api/hub/bootstrap', { headers: { Cookie: pgCookie } }),
      env,
    });
    assert.equal(rBoot.status, 403);

    const rDayGet = await hubDayApi.onRequestGet({
      request: new Request('https://dmx275.pages.dev/api/hub/day?store_id=st-275qt', { headers: { Cookie: pgCookie } }),
      env,
    });
    assert.equal(rDayGet.status, 403);

    const rDayPatch = await hubDayApi.onRequestPatch({
      request: new Request('https://dmx275.pages.dev/api/hub/day', {
        method: 'PATCH',
        headers: { Cookie: pgCookie, 'Content-Type': 'application/json' },
        body: JSON.stringify({ store_id: 'st-275qt', ngay: '2026-12-17', sections: {} }),
      }),
      env,
    });
    assert.equal(rDayPatch.status, 403);

    const rPerf = await hubMyPerfApi.onRequestGet({
      request: new Request('https://dmx275.pages.dev/api/hub/my-performance', { headers: { Cookie: pgCookie } }),
      env,
    });
    assert.equal(rPerf.status, 403);

    const rStores = await hubStoresApi.onRequestGet({
      request: new Request('https://dmx275.pages.dev/api/hub/stores', { headers: { Cookie: pgCookie } }),
      env,
    });
    assert.equal(rStores.status, 403);

    const rBrief = await hubAiBriefingApi.onRequestPost({
      request: new Request('https://dmx275.pages.dev/api/hub/ai-briefing', {
        method: 'POST',
        headers: { Cookie: pgCookie, 'Content-Type': 'application/json' },
        body: JSON.stringify({ store_id: 'st-275qt' }),
      }),
      env,
    });
    assert.equal(rBrief.status, 403);

    const rFb = await hubFbApi.onRequestGet({
      request: new Request('https://dmx275.pages.dev/api/hub/fb-messenger', { headers: { Cookie: pgCookie } }),
      env,
    });
    assert.equal(rFb.status, 403);
  }

  // 8. Kiểm tra API Trạng thái & Gộp D1 1 chạm: chặn admin cụm con (403), chỉ cho phép Super-Admin duongnt (200)
  const blockedMergeGet = await d1MergeApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/admin/d1-merge', { headers: { Cookie: adminCookie } }),
    env,
  });
  assert.equal(blockedMergeGet.status, 403);
  const blockedMergePost = await d1MergeApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/admin/d1-merge', {
      method: 'POST',
      headers: { Cookie: adminCookie, 'Content-Type': 'application/json' },
      body: JSON.stringify({ mode: 'export_backup' }),
    }),
    env,
  });
  assert.equal(blockedMergePost.status, 403);

  env.SUPER_ADMIN_PASS = 'SuperRoot#2026';
  const superLoginRes = await loginApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/auth/login', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ username: 'duongnt', password: 'SuperRoot#2026', tenant_id: 'dung_st' }),
    }),
    env,
  });
  assert.equal(superLoginRes.status, 200);
  const superCookie = superLoginRes.headers.get('Set-Cookie').split(';')[0];

  const mergeStatusRes = await d1MergeApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/admin/d1-merge', { headers: { Cookie: superCookie } }),
    env,
  });
  assert.equal(mergeStatusRes.status, 200);
  const mergeStatus = await mergeStatusRes.json();
  assert.equal(mergeStatus.architecture.d1_unified_ready, true);
  assert.equal(mergeStatus.architecture.r2_merged, false);
  assert.equal(mergeStatus.counts.dmx_stores, 2);

  let pushedImportPayload = null;
  globalThis.fetch = async (input, init = {}) => {
    const u = String(input);
    if (u.endsWith('/api/dmx/web-hub/import-portal-db')) {
      assert.equal(init.headers.Authorization, `Bearer ${env.DMX_SYNC_SECRET}`);
      pushedImportPayload = JSON.parse(init.body);
      return Response.json({ ok: true, imported: { users: pushedImportPayload.tables.users.length } });
    }
    throw new Error(`Unexpected fetch in d1-merge: ${u}`);
  };
  try {
    const mergePushRes = await d1MergeApi.onRequestPost({
      request: new Request('https://dmx275.pages.dev/api/admin/d1-merge', {
        method: 'POST',
        headers: { Cookie: superCookie, 'Content-Type': 'application/json' },
        body: JSON.stringify({ mode: 'push_to_worker' }),
      }),
      env,
    });
    assert.equal(mergePushRes.status, 200);
    const mergePushJson = await mergePushRes.json();
    assert.equal(mergePushJson.target_db, 'dmx-v2-db');
    assert.equal(mergePushJson.r2_merged, false);
    assert.ok(pushedImportPayload.tables.users.length >= 5);
  } finally {
    globalThis.fetch = oldFetch;
  }
});

test('Zero-Console Auto-Schema Bootstrap: brand-new EMPTY D1 (without running schema.sql) auto-creates 100% tables & indexes on first request', async () => {
  const { DatabaseSync } = await import('node:sqlite');
  const storageApi = await import('../functions/api/admin/storage.js');
  const hubBootstrapApi = await import('../functions/api/hub/bootstrap.js');
  const hubDayApi = await import('../functions/api/hub/day.js');
  const d1MergeApi = await import('../functions/api/admin/d1-merge.js');

  // Khởi tạo SQLite trống hoàn toàn — KHÔNG chạy schema.sql!
  const sqlite = new DatabaseSync(':memory:');
  const wrapStmt = (sql, bound = []) => ({
    bind(...args) {
      return wrapStmt(sql, args);
    },
    async first() {
      return sqlite.prepare(sql).get(...bound) ?? null;
    },
    async all() {
      return { results: sqlite.prepare(sql).all(...bound) };
    },
    async run() {
      const info = sqlite.prepare(sql).run(...bound);
      return {
        success: true,
        meta: {
          changes: Number(info.changes || 0),
          last_row_id: Number(info.lastInsertRowid || 0),
        },
      };
    },
  });
  const DB = {
    prepare: (sql) => wrapStmt(sql),
    async batch(stmts) {
      const out = [];
      for (const s of stmts) out.push(await s.run());
      return out;
    },
  };

  const env = {
    DB,
    BUCKET: { async get() { return null; }, async put() {}, async delete() {} },
    JWT_SECRET: 'zero-console-auto-schema-jwt-secret-2026',
    ADMIN_USER: 'admin_auto',
    ADMIN_PASS: 'AutoSchema#2026',
  };

  // 1. Đăng nhập lần đầu trên DB trắng -> tự dựng users, login_attempts, app_settings, posts, post_images & tạo Admin gốc
  const loginRes = await loginApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/auth/login', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ username: 'admin_auto', password: 'AutoSchema#2026', tenant_id: 'dung' }),
    }),
    env,
  });
  assert.equal(loginRes.status, 200);
  const cookie = loginRes.headers.get('Set-Cookie').split(';')[0];

  // 2. Truy vấn Bài viết & Dung lượng lưu trữ hoạt động ngay lập tức trên DB vừa tự dựng
  const postsRes = await postsApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/posts', { headers: { Cookie: cookie } }),
    env,
  });
  assert.equal(postsRes.status, 200);
  assert.deepEqual((await postsRes.json()).posts, []);

  const storageRes = await storageApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/admin/storage', { headers: { Cookie: cookie } }),
    env,
  });
  assert.equal(storageRes.status, 200);
  assert.equal((await storageRes.json()).user_count, 1);

  // 3. Mở ĐMX Hub lần đầu -> tự dựng toàn bộ bảng dmx_* + bảng Web còn lại + lưu số liệu ngày thành công
  const bootRes = await hubBootstrapApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/hub/bootstrap?ngay=2026-12-18', { headers: { Cookie: cookie } }),
    env,
  });
  assert.equal(bootRes.status, 200);
  const bootJson = await bootRes.json();
  assert.equal(bootJson.mode, 'management_full');
  assert.equal(bootJson.stores.length, 1);

  const patchRes = await hubDayApi.onRequestPatch({
    request: new Request('https://dmx275.pages.dev/api/hub/day', {
      method: 'PATCH',
      headers: { Cookie: cookie, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        store_id: bootJson.active_store.id,
        ngay: '2026-12-18',
        sections: { doanhThu: { doanhThuQuyDoi: 750, targetQuyDoi: 1000 } },
      }),
    }),
    env,
  });
  assert.equal(patchRes.status, 200);
  assert.equal((await patchRes.json()).data_version, 1);

  // 4. Kiểm tra đủ toàn bộ 31 bảng trong sqlite_master mà không hề chạy schema.sql
  const blockedAutoMerge = await d1MergeApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/admin/d1-merge', { headers: { Cookie: cookie } }),
    env,
  });
  assert.equal(blockedAutoMerge.status, 403);

  env.SUPER_ADMIN_PASS = 'SuperAuto#2026';
  const superAutoLogin = await loginApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/auth/login', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ username: 'duongnt', password: 'SuperAuto#2026', tenant_id: 'dung' }),
    }),
    env,
  });
  assert.equal(superAutoLogin.status, 200);
  const superAutoCookie = superAutoLogin.headers.get('Set-Cookie').split(';')[0];

  const mergeStatus = await (await d1MergeApi.onRequestGet({
    request: new Request('https://dmx275.pages.dev/api/admin/d1-merge', { headers: { Cookie: superAutoCookie } }),
    env,
  })).json();
  assert.equal(mergeStatus.ok, true);

  const createdTables = new Set(
    sqlite.prepare("SELECT name FROM sqlite_master WHERE type = 'table'").all().map((r) => r.name)
  );
  for (const expectedTbl of [
    'dmx_users', 'dmx_login_attempts', 'dmx_ho_so', 'dmx_sieu_thi', 'dmx_du_lieu_ngay', 'dmx_du_lieu_ngay_ver',
    'dmx_line_lien_ket', 'dmx_line_ma_lien_ket', 'dmx_line_ma_gan_nhom', 'dmx_line_nhom', 'dmx_line_lich_gui',
    'dmx_line_anh_bao_cao', 'dmx_line_anh_da_gui', 'dmx_line_cau_hinh_nhac', 'dmx_sync_meta',
    'dmx_fb_messenger_pages', 'dmx_fb_messenger_threads', 'dmx_flyer_drafts', 'dmx_scan_jobs',
    'users', 'login_attempts', 'app_settings', 'posts', 'post_images', 'staff_schedules',
    'pg_staff', 'pg_week_shifts', 'checkins', 'flyer_assignments', 'map_workspace_state',
    'coupons', 'order_requests', 'push_subscriptions', 'dmx_product_catalog', 'dmx_catalog_sync_state',
  ]) {
    assert.ok(createdTables.has(expectedTbl), `Expected auto-created table: ${expectedTbl}`);
  }
});

test('Admin-only Staff Roster, LINE ID (/layid quick-paste & duplicate guard), and 9 Bot Command Permissions parity with iOS App', async () => {
  await import('../public/dmx-hub-core.js');
  const C = globalThis.DMXHubCore;
  assert.ok(C, 'DMXHubCore loaded');
  assert.equal(C.STAFF_BOT_COMMANDS.length, 9);
  assert.deepEqual(C.DEFAULT_STAFF_BOT_COMMANDS, ['sk', 'dt', 'rt', 'myid']);

  // 1. normalizeLineAccount & duplicate LINE ID detection
  assert.equal(C.normalizeLineAccount('  @uddf2b0ff4552969a1453f5209f264a0f ; @SonDMX  '), 'uddf2b0ff4552969a1453f5209f264a0f, SonDMX');
  const baseRoster = C.normalizeAndSortStaffRoster([
    { maNV: '24939', hoTen: 'Phan Hoàng Sơn', taiKhoanLine: 'uddf2b0ff4552969a1453f5209f264a0f' },
    { maNV: '65255', hoTen: 'Nguyễn Thị Thu Thảo', taiKhoanLine: '' },
  ]);
  assert.equal(baseRoster[0].maNV, '65255'); // Sorted A-Z Vietnamese (Nguyễn before Phan)
  assert.ok(C.findDuplicateLineAccount(baseRoster, 'UDDF2B0FF4552969A1453F5209F264A0F', '65255'));
  assert.equal(C.findDuplicateLineAccount(baseRoster, 'UDDF2B0FF4552969A1453F5209F264A0F', '24939'), null);

  // 2. Quick-paste (/layid MSNV | LINE_ID, numbered lines, 3-column, and MSNV - Họ tên)
  const pasted = C.parseQuickPasteStaffAndLineIds(
    [
      '1. 65255 | u11223344556677889900aabbccddeeff',
      '293044 | Võ Ngọc Vĩ | u99887766554433221100ffeeddccbbaa',
      '99999 | uabcdef1234567890abcdef1234567890',
    ].join('\n'),
    baseRoster
  );
  assert.equal(pasted.soDaDienId, 1);
  assert.equal(pasted.soThemHoacCapNhat, 1);
  assert.deepEqual(pasted.maKhongKhop, ['99999']);
  assert.equal(
    pasted.roster.find((x) => x.maNV === '65255')?.taiKhoanLine,
    'u11223344556677889900aabbccddeeff'
  );
  assert.equal(
    pasted.roster.find((x) => x.maNV === '293044')?.taiKhoanLine,
    'u99887766554433221100ffeeddccbbaa'
  );

  // 3. Server-side RBAC: Only Admin can modify danhSachNhanVien & lenhBotNhanVienDuocDung; Manager gets 403 & sanitized LINE IDs
  const { patchStoreDayAndSettings, sanitizeCaiDatForClient } = await import('../functions/_lib/dmx-hub.js');
  const storeRows = new Map([
    [
      'st-1',
      {
        id: 'st-1',
        nguoi_dung_id: 'owner-1',
        ma_sieu_thi: 'DMX275',
        ten_sieu_thi: 'ĐMX 275',
        cai_dat: JSON.stringify({
          chiaTargetNganhHang: { TIVI: ['24939', '00001'] },
        }),
      },
    ],
  ]);
  const mockEnv = {
    DISABLE_REMOTE_HUB_BRIDGE: '1',
    DB: {
      prepare(sql) {
        return {
          _args: [],
          bind(...args) {
            this._args = args;
            return this;
          },
          async first() {
            if (sql.includes('FROM dmx_users')) return { id: 'owner-1', ten_dang_nhap: 'dung', cho_dung_bot: 1, la_admin: 1 };
            if (sql.includes('FROM dmx_ho_so')) return { sieu_thi_dang_chon: 'st-1' };
            if (sql.includes('SELECT cai_dat FROM dmx_sieu_thi')) return { cai_dat: storeRows.get('st-1').cai_dat };
            return null;
          },
          async all() {
            if (sql.includes('FROM dmx_sieu_thi')) return { results: [storeRows.get('st-1')] };
            return { results: [] };
          },
          async run() {
            if (sql.startsWith('UPDATE dmx_sieu_thi SET cai_dat')) {
              storeRows.get('st-1').cai_dat = this._args[0];
            }
            return { success: true };
          },
        };
      },
    },
  };

  // Manager blocked (403)
  const mgrRes = await patchStoreDayAndSettings(mockEnv, { username: 'ql1', role: 'manager', tenant_id: 'dung' }, {
    store_id: 'st-1',
    cai_dat_patch: { danhSachNhanVien: pasted.roster },
  });
  assert.equal(mgrRes.error.status, 403);

  const mgrGroupSkRes = await patchStoreDayAndSettings(mockEnv, { username: 'ql1', role: 'manager', tenant_id: 'dung' }, {
    store_id: 'st-1',
    cai_dat_patch: { choPhepBaoSucKhoeTrongNhom: true },
  });
  assert.equal(mgrGroupSkRes.error.status, 403);

  // Admin succeeds, cleans orphan chiaTargetNganhHang ('00001' removed), filters bot commands & toggles choPhepBaoSucKhoeTrongNhom
  const admRes = await patchStoreDayAndSettings(mockEnv, { username: 'dung', role: 'admin', tenant_id: 'dung' }, {
    store_id: 'st-1',
    cai_dat_patch: {
      danhSachNhanVien: pasted.roster,
      lenhBotNhanVienDuocDung: ['sk', 'dt', 'rt', 'myid', 'nhanvien', 'nvrealtime', 'invalid_cmd'],
      choPhepBaoSucKhoeTrongNhom: true,
    },
  });
  assert.ok(!admRes.error);
  assert.deepEqual(admRes.data.cai_dat.lenhBotNhanVienDuocDung, ['sk', 'dt', 'rt', 'myid', 'nhanvien', 'nvrealtime']);
  assert.equal(admRes.data.cai_dat.choPhepBaoSucKhoeTrongNhom, true);
  assert.deepEqual(admRes.data.cai_dat.chiaTargetNganhHang.TIVI, ['24939']);

  const admOffRes = await patchStoreDayAndSettings(mockEnv, { username: 'dung', role: 'admin', tenant_id: 'dung' }, {
    store_id: 'st-1',
    cai_dat_patch: { choPhepBaoSucKhoeTrongNhom: false },
  });
  assert.ok(!admOffRes.error);
  assert.equal(admOffRes.data.cai_dat.choPhepBaoSucKhoeTrongNhom, false);

  // Duplicate LINE ID across 2 staff rejected with 400
  const dupRes = await patchStoreDayAndSettings(mockEnv, { username: 'dung', role: 'admin', tenant_id: 'dung' }, {
    store_id: 'st-1',
    cai_dat_patch: {
      danhSachNhanVien: [
        { maNV: '24939', hoTen: 'Phan Hoàng Sơn', taiKhoanLine: 'uddf2b0ff4552969a1453f5209f264a0f' },
        { maNV: '65255', hoTen: 'Nguyễn Thị Thu Thảo', taiKhoanLine: 'uddf2b0ff4552969a1453f5209f264a0f' },
      ],
    },
  });
  assert.equal(dupRes.error.status, 400);

  // Manager & User do not see raw LINE IDs or lenhBotNhanVienDuocDung
  const sanitizedMgr = sanitizeCaiDatForClient(JSON.parse(storeRows.get('st-1').cai_dat), { role: 'manager' });
  assert.equal(sanitizedMgr.lenhBotNhanVienDuocDung, undefined);
  assert.equal(sanitizedMgr.danhSachNhanVien[0].taiKhoanLine, undefined);
});

test('Overview 1-Line Notice: global Thư ký Điều hành & Bản tin Sáng popups removed, replaced by compact 1-line Overview notice strip', async () => {
  const { readFile } = await import('node:fs/promises');
  const uiCode = await readFile(new URL('../public/dmx-hub-ui.js', import.meta.url), 'utf8');
  const cssCode = await readFile(new URL('../public/styles.css', import.meta.url), 'utf8');

  // Old intrusive popups across tabs are completely removed
  assert.equal(uiCode.includes('id="hub-morning-new-popup"'), false);
  assert.equal(uiCode.includes('id="hub-ai-new-popup"'), false);
  assert.equal(uiCode.includes('hub-ai-popup-toast'), false);
  assert.equal(cssCode.includes('.hub-ai-popup-toast'), false);

  // Replaced by strictly 1-line notice strip inside Overview with open & close (✕) actions
  assert.equal(uiCode.includes('id="hub-ov-oneline-notice"'), true);
  assert.equal(uiCode.includes('data-open-ov-notice="secretary"'), true);
  assert.equal(uiCode.includes('data-open-ov-notice="morning"'), true);
  assert.equal(uiCode.includes('id="btn-hub-ov-notice-close"'), true);
  assert.equal(cssCode.includes('.hub-ov-oneline-notice'), true);
  assert.equal(cssCode.includes('white-space: nowrap;'), true);
});

test('Side Drawer: expands role-specific default group on open and flattens Thành tích Cá nhân for staff', async () => {
  const { readFile } = await import('node:fs/promises');
  const vm = await import('node:vm');
  const appCode = await readFile(new URL('../public/app.js', import.meta.url), 'utf8');
  const cssCode = await readFile(new URL('../public/styles.css', import.meta.url), 'utf8');

  // CSS generalizes top-level drawer card styles beyond #nav-home
  assert.equal(cssCode.includes('.drawer-nav > .drawer-item {'), true);
  assert.equal(cssCode.includes('.drawer-nav > .drawer-item.active {'), true);
  assert.equal(cssCode.includes('.drawer-nav > #nav-home'), false);

  // Extract drawer helpers from app.js and run against a lightweight mock DOM
  const startIdx = appCode.indexOf('function getDefaultDrawerGroupForRole(');
  const endIdx = appCode.indexOf('document.querySelectorAll(\'.drawer-group-toggle\')');
  assert.ok(startIdx > 0 && endIdx > startIdx, 'Drawer helper block should exist in app.js');
  const snippet = appCode.slice(startIdx, endIdx);

  function createEl(id, { classes = [], dataset = {} } = {}) {
    const cls = new Set(classes);
    const attrs = {};
    const el = {
      id,
      dataset,
      children: [],
      parentElement: null,
      attrs,
      classList: {
        add: (...names) => names.forEach((n) => cls.add(n)),
        remove: (...names) => names.forEach((n) => cls.delete(n)),
        contains: (n) => cls.has(n),
        toggle: (n, force) => {
          const next = force === undefined ? !cls.has(n) : Boolean(force);
          if (next) cls.add(n);
          else cls.delete(n);
          return next;
        },
      },
      setAttribute: (k, v) => {
        attrs[k] = String(v);
      },
      getAttribute: (k) => attrs[k],
      get previousElementSibling() {
        if (!this.parentElement) return null;
        const idx = this.parentElement.children.indexOf(this);
        return idx > 0 ? this.parentElement.children[idx - 1] : null;
      },
      appendChild(child) {
        if (child.parentElement) {
          const oldIdx = child.parentElement.children.indexOf(child);
          if (oldIdx >= 0) child.parentElement.children.splice(oldIdx, 1);
        }
        child.parentElement = this;
        this.children.push(child);
        return child;
      },
      insertBefore(child, refNode) {
        if (child.parentElement) {
          const oldIdx = child.parentElement.children.indexOf(child);
          if (oldIdx >= 0) child.parentElement.children.splice(oldIdx, 1);
        }
        const idx = this.children.indexOf(refNode);
        child.parentElement = this;
        if (idx >= 0) this.children.splice(idx, 0, child);
        else this.children.push(child);
        return child;
      },
      insertAdjacentElement(pos, child) {
        if (pos !== 'afterend' || !this.parentElement) return null;
        if (child.parentElement) {
          const oldIdx = child.parentElement.children.indexOf(child);
          if (oldIdx >= 0) child.parentElement.children.splice(oldIdx, 1);
        }
        const idx = this.parentElement.children.indexOf(this);
        child.parentElement = this.parentElement;
        this.parentElement.children.splice(idx + 1, 0, child);
        return child;
      },
      querySelectorAll(sel) {
        const out = [];
        const walk = (node) => {
          for (const c of node.children) {
            if (sel === '.drawer-item' && c.classList.contains('drawer-item')) out.push(c);
            walk(c);
          }
        };
        walk(this);
        return out;
      },
      querySelector(sel) {
        if (sel === '.drawer-group-toggle') return this.children.find((c) => c.classList.contains('drawer-group-toggle')) || null;
        return null;
      },
    };
    return el;
  }

  const drawerNav = createEl('drawer-nav', { classes: ['drawer-nav'] });
  const navHome = createEl('nav-home', { classes: ['drawer-item'] });
  drawerNav.appendChild(navHome);

  function buildGroup(name, itemIds) {
    const grp = createEl(`grp-${name}`, { classes: ['drawer-group', 'collapsed'], dataset: { group: name } });
    const toggle = createEl(`toggle-${name}`, { classes: ['drawer-group-toggle'] });
    const itemsWrap = createEl(`items-${name}`, { classes: ['drawer-group-items'] });
    grp.appendChild(toggle);
    grp.appendChild(itemsWrap);
    for (const id of itemIds) {
      itemsWrap.appendChild(createEl(id, { classes: ['drawer-item', 'drawer-subitem'] }));
    }
    drawerNav.appendChild(grp);
    return { grp, toggle, itemsWrap };
  }

  const hubGroup = buildGroup('dmxhub', ['nav-hub-overview', 'nav-hub-ocr', 'nav-hub-competition', 'nav-hub-staff', 'nav-hub-my-card', 'nav-hub-automation']);
  const salesGroup = buildGroup('sales', ['nav-coupons', 'nav-orders']);
  const opsGroup = buildGroup('ops', ['nav-staff-schedule', 'nav-pg-schedule', 'nav-checkin']);
  const sideDrawer = createEl('side-drawer', { classes: ['side-drawer'] });
  const backdrop = createEl('drawer-backdrop', { classes: ['hidden'] });

  const byId = new Map();
  const register = (el) => {
    byId.set(el.id, el);
    for (const c of el.children) register(c);
  };
  register(drawerNav);
  register(sideDrawer);
  register(backdrop);

  const ctx = {
    state: { user: null },
    $: (id) => byId.get(id) || null,
    isDesktopSidebarPinned: () => false,
    syncDrawerAriaState: () => {},
    localStorage: { getItem: () => null, setItem: () => {} },
    document: {
      querySelectorAll: (sel) => (sel === '.drawer-group' ? [hubGroup.grp, salesGroup.grp, opsGroup.grp] : []),
      querySelector: (sel) => (sel === '.drawer-group[data-group="dmxhub"] .drawer-group-items' ? hubGroup.itemsWrap : null),
    },
  };

  vm.runInNewContext(snippet, ctx);

  // 1) Admin -> dmxhub expanded, Thành tích Cá nhân stays inside dmxhub
  ctx.state.user = { role: 'admin' };
  for (const id of ['nav-hub-overview', 'nav-hub-ocr', 'nav-hub-competition', 'nav-hub-staff', 'nav-hub-my-card', 'nav-hub-automation', 'nav-coupons', 'nav-orders', 'nav-staff-schedule', 'nav-pg-schedule', 'nav-checkin']) {
    byId.get(id).classList.remove('hidden');
  }
  ctx.syncDrawerHubMyCardPlacement(false);
  ctx.syncDrawerGroups();
  assert.equal(hubGroup.grp.classList.contains('hidden'), false);
  assert.equal(hubGroup.grp.classList.contains('collapsed'), false);
  assert.equal(hubGroup.toggle.getAttribute('aria-expanded'), 'true');
  assert.equal(salesGroup.grp.classList.contains('collapsed'), true);
  assert.equal(opsGroup.grp.classList.contains('collapsed'), true);
  assert.equal(byId.get('nav-hub-my-card').parentElement, hubGroup.itemsWrap);
  assert.equal(byId.get('nav-hub-my-card').classList.contains('drawer-subitem'), true);

  // Pressing openDrawer() preserves user's accordion state (no forced auto-expand)
  hubGroup.grp.classList.add('collapsed');
  salesGroup.grp.classList.add('collapsed');
  ctx.openDrawer();
  assert.equal(hubGroup.grp.classList.contains('collapsed'), true);
  assert.equal(salesGroup.grp.classList.contains('collapsed'), true);

  // 2) Staff ('user') -> Thành tích Cá nhân promoted right after Trang chủ, dmxhub hidden, sales expanded
  ctx.state.user = { role: 'user' };
  for (const id of ['nav-hub-overview', 'nav-hub-ocr', 'nav-hub-competition', 'nav-hub-staff', 'nav-hub-automation']) {
    byId.get(id).classList.add('hidden');
  }
  byId.get('nav-hub-my-card').classList.remove('hidden');
  ctx.syncDrawerHubMyCardPlacement(true);
  ctx.syncDrawerGroups();
  assert.equal(byId.get('nav-hub-my-card').parentElement, drawerNav);
  assert.equal(byId.get('nav-hub-my-card').previousElementSibling, navHome);
  assert.equal(byId.get('nav-hub-my-card').classList.contains('drawer-subitem'), false);
  assert.equal(hubGroup.grp.classList.contains('hidden'), true);
  assert.equal(salesGroup.grp.classList.contains('collapsed'), false);
  assert.equal(salesGroup.toggle.getAttribute('aria-expanded'), 'true');
  assert.equal(opsGroup.grp.classList.contains('collapsed'), true);

  // Re-opening menu for Staff preserves collapsed state (no forced auto-expand)
  salesGroup.grp.classList.add('collapsed');
  opsGroup.grp.classList.add('collapsed');
  ctx.openDrawer();
  assert.equal(salesGroup.grp.classList.contains('collapsed'), true);
  assert.equal(opsGroup.grp.classList.contains('collapsed'), true);

  // 3) PG ('guest' & 'pg_manager') -> ops expanded, dmxhub & sales hidden, my-card restored into dmxhub
  for (const pgRole of ['guest', 'pg_manager']) {
    ctx.state.user = { role: pgRole };
    for (const id of ['nav-hub-my-card', 'nav-coupons', 'nav-orders', 'nav-staff-schedule']) {
      byId.get(id).classList.add('hidden');
    }
    ctx.syncDrawerHubMyCardPlacement(false);
    ctx.syncDrawerGroups();
    assert.equal(byId.get('nav-hub-my-card').parentElement, hubGroup.itemsWrap);
    assert.equal(hubGroup.grp.classList.contains('hidden'), true);
    assert.equal(salesGroup.grp.classList.contains('hidden'), true);
    assert.equal(opsGroup.grp.classList.contains('hidden'), false);
    assert.equal(opsGroup.grp.classList.contains('collapsed'), false);
    assert.equal(opsGroup.toggle.getAttribute('aria-expanded'), 'true');
  }

  // 4) Switching back to Admin restores my-card inside dmxhub right before nav-hub-automation
  ctx.state.user = { role: 'admin' };
  for (const id of ['nav-hub-overview', 'nav-hub-my-card', 'nav-hub-automation', 'nav-coupons']) {
    byId.get(id).classList.remove('hidden');
  }
  ctx.syncDrawerHubMyCardPlacement(false);
  ctx.syncDrawerGroups();
  assert.equal(byId.get('nav-hub-my-card').parentElement, hubGroup.itemsWrap);
  assert.equal(
    hubGroup.itemsWrap.children.indexOf(byId.get('nav-hub-my-card')) + 1,
    hubGroup.itemsWrap.children.indexOf(byId.get('nav-hub-automation'))
  );
  assert.equal(hubGroup.grp.classList.contains('hidden'), false);
  assert.equal(hubGroup.grp.classList.contains('collapsed'), false);
});

test('Web 275 Feedback (/api/feedback & /api/feedback/image): all roles can submit text+image; strictly only duongnt can view/read/delete', async () => {
  const { DatabaseSync } = await import('node:sqlite');
  const { readFile } = await import('node:fs/promises');
  const feedbackApi = await import('../functions/api/feedback/index.js');
  const feedbackImgApi = await import('../functions/api/feedback/image.js');

  const htmlCode = await readFile(new URL('../public/index.html', import.meta.url), 'utf8');
  assert.equal(htmlCode.includes('id="nav-feedback"'), true);
  assert.equal(htmlCode.includes('id="feedback-modal"'), true);

  const sqlite = new DatabaseSync(':memory:');
  sqlite.exec(`
    CREATE TABLE users (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      tenant_id TEXT NOT NULL DEFAULT 'dung',
      username TEXT NOT NULL,
      display_name TEXT NOT NULL,
      ma_nv TEXT NOT NULL DEFAULT '',
      password_hash TEXT NOT NULL DEFAULT 'h',
      salt TEXT NOT NULL DEFAULT 's',
      role TEXT NOT NULL DEFAULT 'user',
      account_type TEXT NOT NULL DEFAULT 'staff',
      can_post INTEGER NOT NULL DEFAULT 0,
      is_active INTEGER NOT NULL DEFAULT 1,
      token_version INTEGER NOT NULL DEFAULT 1,
      created_at INTEGER NOT NULL DEFAULT 0
    );
    INSERT INTO users (id, tenant_id, username, display_name, role, is_active, token_version) VALUES
      (1, 'dung', 'duongnt', 'Super Admin', 'admin', 1, 1),
      (2, 'dung', 'dung', 'Admin Siêu thị', 'admin', 1, 1),
      (3, 'dung', 'nv01', 'Nhân Viên 01', 'user', 1, 1),
      (4, 'dung', 'pg01', 'PG 01', 'guest', 1, 1);
  `);

  const db = {
    prepare(sql) {
      return {
        _args: [],
        bind(...args) {
          this._args = args;
          return this;
        },
        async first() {
          return sqlite.prepare(sql).get(...this._args) ?? null;
        },
        async all() {
          return { results: sqlite.prepare(sql).all(...this._args) };
        },
        async run() {
          sqlite.prepare(sql).run(...this._args);
          return { success: true };
        },
      };
    },
    async batch(stmts) {
      const out = [];
      for (const s of stmts) out.push(await s.run());
      return out;
    },
  };

  const r2Map = new Map();
  const env = {
    JWT_SECRET: 'test-feedback-secret-2026',
    DB: db,
    BUCKET: {
      async put(key, bytes, opts) {
        r2Map.set(key, { bytes: new Uint8Array(bytes), contentType: opts?.httpMetadata?.contentType || 'image/png' });
      },
      async get(key) {
        const it = r2Map.get(key);
        if (!it) return null;
        return {
          body: it.bytes,
          writeHttpMetadata(h) {
            h.set('Content-Type', it.contentType);
          },
        };
      },
      async delete(key) {
        r2Map.delete(key);
      },
    },
  };

  const mkCookie = async (userRow) => {
    const token = await signJwt(
      {
        sub: userRow.id,
        u: userRow.username,
        r: userRow.role,
        t: userRow.tenant_id,
        tv: 1,
        sa: userRow.username === 'duongnt' ? 1 : 0,
      },
      env.JWT_SECRET,
      3600
    );
    return `cf_portal_session=${token}`;
  };

  const duongntCookie = await mkCookie({ id: 1, username: 'duongnt', role: 'admin', tenant_id: 'dung' });
  const adminCookie = await mkCookie({ id: 2, username: 'dung', role: 'admin', tenant_id: 'dung' });
  const staffCookie = await mkCookie({ id: 3, username: 'nv01', role: 'user', tenant_id: 'dung' });
  const pgCookie = await mkCookie({ id: 4, username: 'pg01', role: 'guest', tenant_id: 'dung' });

  const pngBytes = new Uint8Array([
    0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a,
    0x00, 0x00, 0x00, 0x0d, 0x49, 0x48, 0x44, 0x52,
    0x00, 0x00, 0x00, 0x01,
  ]);
  const pngB64 = Buffer.from(pngBytes).toString('base64');

  // Staff & PG can both submit feedback with image
  const staffPost = await feedbackApi.onRequestPost({
    request: new Request('https://web.test/api/feedback', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Cookie: staffCookie },
      body: JSON.stringify({ noi_dung: 'Góp ý từ nhân viên web', anh_base64: `data:image/png;base64,${pngB64}` }),
    }),
    env,
  });
  assert.equal(staffPost.status, 201);
  const staffData = await staffPost.json();
  assert.equal(staffData.has_image, true);

  const pgPost = await feedbackApi.onRequestPost({
    request: new Request('https://web.test/api/feedback', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Cookie: pgCookie },
      body: JSON.stringify({ noi_dung: 'Góp ý từ PG' }),
    }),
    env,
  });
  assert.equal(pgPost.status, 201);

  // Store admin, staff, and PG are ALL blocked (403) from viewing list, viewing image, marking read, or deleting
  for (const ck of [adminCookie, staffCookie, pgCookie]) {
    const rList = await feedbackApi.onRequestGet({
      request: new Request('https://web.test/api/feedback', { method: 'GET', headers: { Cookie: ck } }),
      env,
    });
    assert.equal(rList.status, 403);

    const rImg = await feedbackImgApi.onRequestGet({
      request: new Request(`https://web.test/api/feedback/image?id=${staffData.id}`, { method: 'GET', headers: { Cookie: ck } }),
      env,
    });
    assert.equal(rImg.status, 403);

    const rDel = await feedbackApi.onRequestDelete({
      request: new Request(`https://web.test/api/feedback?id=${staffData.id}`, { method: 'DELETE', headers: { Cookie: ck } }),
      env,
    });
    assert.equal(rDel.status, 403);
  }

  // duongnt sees both feedbacks, can load the image, mark read, and delete
  const rootList = await feedbackApi.onRequestGet({
    request: new Request('https://web.test/api/feedback', { method: 'GET', headers: { Cookie: duongntCookie } }),
    env,
  });
  assert.equal(rootList.status, 200);
  const listJson = await rootList.json();
  assert.equal(listJson.items.length, 2);
  assert.equal(listJson.unread_count, 2);

  const rootImg = await feedbackImgApi.onRequestGet({
    request: new Request(`https://web.test/api/feedback/image?id=${staffData.id}`, { method: 'GET', headers: { Cookie: duongntCookie } }),
    env,
  });
  assert.equal(rootImg.status, 200);
  assert.equal(rootImg.headers.get('Content-Type'), 'image/png');

  const rootDel = await feedbackApi.onRequestDelete({
    request: new Request(`https://web.test/api/feedback?id=${staffData.id}`, { method: 'DELETE', headers: { Cookie: duongntCookie } }),
    env,
  });
  assert.equal(rootDel.status, 200);
  assert.equal(r2Map.has(`feedback/${staffData.id}.png`), false);
});

test('Web 275 Critical Security Regressions: app-users escalation guard, img-proxy SVG/SSRF guard, ocr-scan 429 key non-disclosure, and catalog super-admin guard', async () => {
  const { DatabaseSync } = await import('node:sqlite');
  const appUsersApi = await import('../functions/api/hub/app-users.js');
  const imgProxyApi = await import('../functions/api/map/img-proxy.js');
  const catalogApi = await import('../functions/api/quotation/catalog.js');
  const ocrScanApi = await import('../functions/api/hub/ocr-scan.js');

  const sqlite = new DatabaseSync(':memory:');
  const wrapStmt = (sql, bound = []) => ({
    bind(...args) { return wrapStmt(sql, args); },
    async first() { return sqlite.prepare(sql).get(...bound) ?? null; },
    async all() { return { results: sqlite.prepare(sql).all(...bound) }; },
    async run() {
      const info = sqlite.prepare(sql).run(...bound);
      return { success: true, meta: { changes: Number(info.changes || 0), last_row_id: Number(info.lastInsertRowid || 0) } };
    },
  });
  const DB = {
    prepare: (sql) => wrapStmt(sql),
    async batch(stmts) { const out = []; for (const s of stmts) out.push(await s.run()); return out; },
  };
  const env = {
    DB,
    JWT_SECRET: 'portal-security-regression-jwt-2026',
    DMX_SYNC_SECRET: 'portal-security-sync-secret-2026',
    DMX_WORKER_URL: 'https://worker.test',
    ADMIN_USER: 'tenant_admin_x',
    ADMIN_PASS: 'TenantAdmin#2026',
    GEMINI_API_KEY: 'AIzaSyServerSecretGeminiKey123456789',
  };

  const loginRes = await loginApi.onRequestPost({
    request: new Request('https://dmx275.pages.dev/api/auth/login', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ username: 'tenant_admin_x', password: 'TenantAdmin#2026', tenant_id: 'dung' }),
    }),
    env,
  });
  assert.equal(loginRes.status, 200);
  const tenantAdminCookie = loginRes.headers.get('Set-Cookie').split(';')[0];

  const oldFetch = globalThis.fetch;
  try {
    // 1. POST /api/hub/app-users MUST NOT allow overriding is_super_admin, tenant_id, or action
    let capturedBridgeBody = null;
    globalThis.fetch = async (input, init = {}) => {
      if (String(input).includes('/api/dmx/web-hub/bridge')) {
        capturedBridgeBody = JSON.parse(String(init.body || '{}'));
        return Response.json({ ok: true, users: [] });
      }
      throw new Error('Unexpected fetch ' + input);
    };
    const escRes = await appUsersApi.onRequestPost({
      request: new Request('https://dmx275.pages.dev/api/hub/app-users', {
        method: 'POST',
        headers: { Cookie: tenantAdminCookie, 'Content-Type': 'application/json' },
        body: JSON.stringify({
          sub_action: 'list',
          action: 'store_mutation',
          tenant_id: 'duongnt',
          is_super_admin: true,
        }),
      }),
      env,
    });
    assert.equal(escRes.status, 200);
    assert.equal(capturedBridgeBody.action, 'admin_users');
    assert.equal(capturedBridgeBody.tenant_id, 'dung');
    assert.equal(capturedBridgeBody.is_super_admin, false);

    // 2. GET /api/map/img-proxy MUST reject SVG (415), reject disallowed redirect (403), and attach CSP sandbox + nosniff on raster image
    globalThis.fetch = async (input) => {
      const u = String(input);
      if (u.includes('evil.svg')) {
        return new Response('<svg onload=alert(1)></svg>', { status: 200, headers: { 'Content-Type': 'image/svg+xml' } });
      }
      if (u.includes('redirect-out')) {
        return new Response('', { status: 302, headers: { Location: 'https://evil.attacker.example/secret' } });
      }
      return new Response(new Uint8Array(1500).fill(0xaa), { status: 200, headers: { 'Content-Type': 'image/jpeg' } });
    };
    const svgRes = await imgProxyApi.onRequestGet({
      request: new Request('https://dmx275.pages.dev/api/map/img-proxy?u=' + encodeURIComponent('https://upload.wikimedia.org/evil.svg'), {
        headers: { Cookie: tenantAdminCookie },
      }),
      env,
    });
    assert.equal(svgRes.status, 415);

    const redirRes = await imgProxyApi.onRequestGet({
      request: new Request('https://dmx275.pages.dev/api/map/img-proxy?u=' + encodeURIComponent('https://upload.wikimedia.org/redirect-out'), {
        headers: { Cookie: tenantAdminCookie },
      }),
      env,
    });
    assert.equal(redirRes.status, 403);

    const okImgRes = await imgProxyApi.onRequestGet({
      request: new Request('https://dmx275.pages.dev/api/map/img-proxy?u=' + encodeURIComponent('https://lh3.googleusercontent.com/photo.jpg'), {
        headers: { Cookie: tenantAdminCookie },
      }),
      env,
    });
    assert.equal(okImgRes.status, 200);
    assert.equal(okImgRes.headers.get('X-Content-Type-Options'), 'nosniff');
    assert.equal(okImgRes.headers.get('Content-Security-Policy'), "default-src 'none'; sandbox");

    // 3. POST /api/quotation/catalog upsert_batch MUST reject non-super-admin (403)
    const catRes = await catalogApi.onRequestPost({
      request: new Request('https://dmx275.pages.dev/api/quotation/catalog', {
        method: 'POST',
        headers: { Cookie: tenantAdminCookie, 'Content-Type': 'application/json' },
        body: JSON.stringify({ action: 'upsert_batch', categoryId: 'tivi', products: [{ name: 'Fake', price: 1 }] }),
      }),
      env,
    });
    assert.equal(catRes.status, 403);

    // 4. POST /api/hub/ocr-scan on Gemini 429 MUST NOT leak server/tenant keys in response body
    globalThis.fetch = async () => Response.json({ error: { message: 'Quota exceeded' } }, { status: 429 });
    const ocrRes = await ocrScanApi.onRequestPost({
      request: new Request('https://dmx275.pages.dev/api/hub/ocr-scan', {
        method: 'POST',
        headers: { Cookie: tenantAdminCookie, 'Content-Type': 'application/json' },
        body: JSON.stringify({ image_base64: 'AAAA', mime_type: 'image/jpeg', che_do: 'luy_ke' }),
      }),
      env,
    });
    assert.equal(ocrRes.status, 429);
    const ocrText = await ocrRes.text();
    assert.equal(ocrText.includes('AIzaSyServerSecretGeminiKey123456789'), false);
    assert.equal(ocrText.includes('fallback_direct'), false);
  } finally {
    globalThis.fetch = oldFetch;
  }
});



