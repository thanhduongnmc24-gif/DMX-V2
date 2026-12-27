import { DEFAULT_DMX_WORKER_URL, SUPER_ADMIN_USERNAME, isSuperAdminUser, jsonResponse, requireAdmin } from '../../_lib/auth.js';
import { ensureUnifiedHubSchema } from '../../_lib/dmx-hub.js';

const WEB275_TABLES = [
  'users',
  'app_settings',
  'posts',
  'post_images',
  'staff_schedules',
  'pg_staff',
  'pg_week_shifts',
  'checkins',
  'flyer_assignments',
  'map_workspace_state',
  'coupons',
  'order_requests',
  'push_subscriptions',
];

async function countSafe(db, sql, ...binds) {
  try {
    const r = await db.prepare(sql).bind(...binds).first();
    return Number(r?.cnt || 0);
  } catch {
    return 0;
  }
}

export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireAdmin(request, env);
  if (auth.error) return auth.error;
  if (!isSuperAdminUser(auth.user)) {
    return jsonResponse({ error: 'Chỉ Quản trị tối cao mới có quyền xem trạng thái hợp nhất D1.' }, 403);
  }

  await ensureUnifiedHubSchema(env);
  const [dmxOwners, dmxStores, dmxDays, webUsers, webPosts, webCheckins] = await Promise.all([
    countSafe(env.DB, 'SELECT COUNT(*) AS cnt FROM dmx_users WHERE lower(username) <> ?', SUPER_ADMIN_USERNAME),
    countSafe(env.DB, 'SELECT COUNT(*) AS cnt FROM dmx_sieu_thi'),
    countSafe(env.DB, 'SELECT COUNT(*) AS cnt FROM dmx_du_lieu_ngay'),
    countSafe(env.DB, 'SELECT COUNT(*) AS cnt FROM users WHERE lower(username) <> ?', SUPER_ADMIN_USERNAME),
    countSafe(env.DB, 'SELECT COUNT(*) AS cnt FROM posts'),
    countSafe(env.DB, 'SELECT COUNT(*) AS cnt FROM checkins'),
  ]);

  return jsonResponse({
    ok: true,
    architecture: {
      d1_unified_ready: true,
      r2_merged: false,
      r2_web_bucket_bound: Boolean(env.BUCKET),
      r2_bot_bucket_isolated_on_worker: true,
    },
    counts: {
      dmx_owners: dmxOwners,
      dmx_stores: dmxStores,
      dmx_daily_rows: dmxDays,
      web_users: webUsers,
      web_posts: webPosts,
      web_checkins: webCheckins,
    },
  });
}

export async function onRequestPost(context) {
  const { request, env } = context;
  const auth = await requireAdmin(request, env);
  if (auth.error) return auth.error;
  if (!isSuperAdminUser(auth.user)) {
    return jsonResponse({ error: 'Chỉ Quản trị tối cao mới có quyền xuất/hợp nhất dữ liệu D1.' }, 403);
  }

  const body = await request.json().catch(() => ({}));
  const mode = String(body?.mode || 'push_to_worker').trim();

  const exported = {};
  const counts = {};
  for (const tbl of WEB275_TABLES) {
    try {
      const { results } = await env.DB.prepare(`SELECT * FROM ${tbl}`).all();
      exported[tbl] = results || [];
      counts[tbl] = exported[tbl].length;
    } catch {
      exported[tbl] = [];
      counts[tbl] = 0;
    }
  }

  if (mode === 'export_backup') {
    return jsonResponse({
      ok: true,
      exported_at: new Date().toISOString(),
      r2_merged: false,
      counts,
      tables: exported,
    });
  }

  // Đẩy toàn bộ bảng Web 275 sang D1 trung tâm dmx-v2-db thông qua Worker (giữ nguyên 2 R2 riêng biệt)
  const syncSecret = String(env.DMX_SYNC_SECRET || '').trim();
  if (syncSecret.length < 12) {
    return jsonResponse(
      { error: 'Cần cấu hình khóa DMX_SYNC_SECRET để đẩy dữ liệu trực tiếp sang dmx-v2-db trên Worker.' },
      400
    );
  }

  const workerBase = String(env.DMX_WORKER_URL || DEFAULT_DMX_WORKER_URL).trim().replace(/\/+$/, '');
  const res = await fetch(`${workerBase}/api/dmx/web-hub/import-portal-db`, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${syncSecret}`,
      'Content-Type': 'application/json',
      Accept: 'application/json',
    },
    body: JSON.stringify({ tables: exported }),
  });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    return jsonResponse({ error: data?.loi || data?.error || `Gộp sang dmx-v2-db thất bại (HTTP ${res.status}).` }, 502);
  }

  return jsonResponse({
    ok: true,
    target_db: 'dmx-v2-db',
    r2_merged: false,
    source_counts: counts,
    imported: data.imported || counts,
  });
}
