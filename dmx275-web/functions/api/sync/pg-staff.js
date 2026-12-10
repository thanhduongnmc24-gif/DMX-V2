import { jsonResponse } from '../../_lib/auth.js';
import { ensurePGAndCheckinTables, getPGTwoWeeksData } from '../../_lib/pg-schedule.js';
import { requireSyncAuth } from '../../_lib/sync-bridge.js';
import { getSyncTenantId } from '../../_lib/tenant.js';

/**
 * GET /api/sync/pg-staff?tenant=<username>
 * Lấy bộ danh sách PG riêng của cụm `tenant` cho App iOS DMX-V2.
 */
export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = requireSyncAuth(request, env);
  if (auth.error) return auth.error;

  const tenantId = getSyncTenantId(request);
  await ensurePGAndCheckinTables(env);
  const data = await getPGTwoWeeksData(env, tenantId);
  return jsonResponse({
    ok: true,
    tenantId,
    staff: data.staff,
  });
}

/**
 * POST /api/sync/pg-staff?tenant=<username>
 * Thêm 1 PG ({ name, department }) hoặc dán hàng loạt ({ bulk_text }) từ App iOS DMX-V2 -> đồng bộ thẳng vào Web vệ tinh.
 */
export async function onRequestPost(context) {
  const { request, env } = context;
  const auth = requireSyncAuth(request, env);
  if (auth.error) return auth.error;

  const tenantId = getSyncTenantId(request);
  await ensurePGAndCheckinTables(env);

  const body = await request.json().catch(() => null);
  const bulkText = String(body?.bulk_text || '').trim();
  const now = Date.now();

  const items = [];
  if (bulkText) {
    const lines = bulkText.split(/\r?\n/).map((l) => l.trim()).filter(Boolean);
    for (const line of lines) {
      let name = '';
      let dept = '';
      if (line.includes('\t')) {
        const parts = line.split('\t').map((p) => p.trim()).filter(Boolean);
        name = parts[0] || '';
        dept = parts[1] || '';
      } else if (line.includes(' - ')) {
        const idx = line.indexOf(' - ');
        name = line.slice(0, idx).trim();
        dept = line.slice(idx + 3).trim();
      } else {
        name = line;
      }
      if (name && name.length <= 80) {
        items.push({ name, department: dept.slice(0, 80) });
      }
    }
  } else if (Array.isArray(body?.items)) {
    for (const raw of body.items) {
      const name = String(raw?.name || raw?.ten || '').trim().slice(0, 80);
      const dept = String(raw?.department || raw?.boPhan || '').trim().slice(0, 80);
      if (name) items.push({ name, department: dept });
    }
  } else {
    const name = String(body?.name || body?.ten || '').trim().slice(0, 80);
    const department = String(body?.department || body?.boPhan || '').trim().slice(0, 80);
    if (name) items.push({ name, department });
  }

  if (items.length === 0) {
    return jsonResponse({ error: 'Vui lòng nhập ít nhất 1 tên PG hợp lệ.' }, 400);
  }

  const maxOrderRow = await env.DB.prepare(
    'SELECT COALESCE(MAX(sort_order), 0) AS mx FROM pg_staff WHERE tenant_id = ?'
  )
    .bind(tenantId)
    .first();
  let nextOrder = Number(maxOrderRow?.mx || 0);

  const stmts = items.map((item) => {
    nextOrder += 1;
    return env.DB.prepare(
      `INSERT INTO pg_staff (tenant_id, name, department, sort_order, is_active, updated_at)
       VALUES (?, ?, ?, ?, 1, ?)
       ON CONFLICT(tenant_id, name) DO UPDATE SET
         department = CASE WHEN excluded.department != '' THEN excluded.department ELSE pg_staff.department END,
         is_active = 1,
         updated_at = excluded.updated_at`
    ).bind(tenantId, item.name, item.department, nextOrder, now);
  });

  for (let i = 0; i < stmts.length; i += 40) {
    await env.DB.batch(stmts.slice(i, i + 40));
  }

  const updated = await getPGTwoWeeksData(env, tenantId);
  return jsonResponse({ ok: true, tenantId, added_count: items.length, staff: updated.staff }, 201);
}

/**
 * DELETE /api/sync/pg-staff?tenant=<username>&id=<id>
 * Xóa (ẩn) 1 PG khỏi cụm `tenant` từ App iOS DMX-V2.
 */
export async function onRequestDelete(context) {
  const { request, env } = context;
  const auth = requireSyncAuth(request, env);
  if (auth.error) return auth.error;

  const tenantId = getSyncTenantId(request);
  await ensurePGAndCheckinTables(env);

  const url = new URL(request.url);
  const id = Number(url.searchParams.get('id'));
  if (!Number.isInteger(id) || id <= 0) {
    return jsonResponse({ error: 'ID PG không hợp lệ.' }, 400);
  }

  await env.DB.prepare('UPDATE pg_staff SET is_active = 0, updated_at = ? WHERE id = ? AND tenant_id = ?')
    .bind(Date.now(), id, tenantId)
    .run();

  const updated = await getPGTwoWeeksData(env, tenantId);
  return jsonResponse({ ok: true, tenantId, staff: updated.staff });
}
