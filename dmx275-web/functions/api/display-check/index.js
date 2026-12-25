import { jsonResponse, requireManagerOrAdmin, requireStaff } from '../../_lib/auth.js';
import {
  classifyDisplayCategory,
  ensureDisplayCheckSchema,
  getItemImeis,
  isManagerOrAdminUser,
  normalizeInventoryItems,
  safeParseItemsJson,
} from '../../_lib/display-check.js';
import { getUserTenantId } from '../../_lib/tenant.js';

/**
 * GET /api/display-check?batch_id=...
 * Allowed: Staff (user), Manager (manager), Admin (admin). Blocked: Guest/PG.
 */
export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireStaff(request, env);
  if (auth.error) return auth.error;

  const tenantId = getUserTenantId(auth.user);
  await ensureDisplayCheckSchema(env);

  const url = new URL(request.url);
  const requestedBatchId = Number(url.searchParams.get('batch_id') || 0);

  const { results: batchRows } = await env.DB.prepare(
    `SELECT b.id, b.title, b.source_filename, b.total_items, b.total_qty,
            b.is_active, b.uploaded_by_name, b.created_at, b.updated_at,
            (SELECT COUNT(*) FROM display_check_records r WHERE r.tenant_id = b.tenant_id AND r.batch_id = b.id) AS displayed_count
     FROM display_check_batches b
     WHERE b.tenant_id = ?
     ORDER BY b.is_active DESC, b.created_at DESC, b.id DESC
     LIMIT 30`
  )
    .bind(tenantId)
    .all();

  const batches = (batchRows || []).map((b) => ({
    id: b.id,
    title: b.title,
    source_filename: b.source_filename,
    total_items: Number(b.total_items || 0),
    total_qty: Number(b.total_qty || 0),
    displayed_count: Number(b.displayed_count || 0),
    is_active: Number(b.is_active || 0) === 1,
    uploaded_by_name: b.uploaded_by_name || '',
    created_at: b.created_at,
    updated_at: b.updated_at,
  }));

  const canManage = isManagerOrAdminUser(auth.user);

  if (!batches.length) {
    return jsonResponse({
      batches: [],
      active_batch: null,
      items: [],
      history: [],
      counts: { total: 0, displayed: 0, missing: 0, total_qty: 0, displayed_qty: 0, missing_qty: 0, extra_scans: 0 },
      can_manage: canManage,
    });
  }

  const targetId = requestedBatchId > 0 && batches.some((b) => b.id === requestedBatchId)
    ? requestedBatchId
    : batches[0].id;

  const batchDetail = await env.DB.prepare(
    `SELECT id, title, source_filename, total_items, total_qty, items_json, is_active, uploaded_by_name, created_at, updated_at
     FROM display_check_batches
     WHERE tenant_id = ? AND id = ?`
  )
    .bind(tenantId, targetId)
    .first();

  const { results: recordRows } = await env.DB.prepare(
    `SELECT product_code, product_name, raw_qr, COALESCE(scanned_qty, 1) AS scanned_qty, scanned_by, scanned_by_name, scanned_at, note
     FROM display_check_records
     WHERE tenant_id = ? AND batch_id = ?`
  )
    .bind(tenantId, targetId)
    .all();

  const { results: historyRows } = await env.DB.prepare(
    `SELECT id, product_code, product_name, raw_qr, status, actor_name, note, created_at
     FROM display_check_history
     WHERE tenant_id = ? AND batch_id = ?
     ORDER BY created_at DESC, id DESC
     LIMIT 300`
  )
    .bind(tenantId, targetId)
    .all();

  const recordsMap = new Map();
  for (const r of recordRows || []) {
    recordsMap.set(String(r.product_code), r);
  }

  const rawItems = safeParseItemsJson(batchDetail?.items_json);
  let displayed = 0;
  let partial = 0;
  let totalQty = 0;
  let displayedQty = 0;

  const catMap = new Map();
  const items = rawItems.map((it) => {
    const qty = Math.max(1, Number(it.qty || 1));
    totalQty += qty;
    const rec = recordsMap.get(String(it.code));
    const scannedQty = rec ? Math.min(qty, Math.max(1, Number(rec.scanned_qty || 1))) : 0;
    const isFull = scannedQty >= qty;
    const isPartial = scannedQty > 0 && scannedQty < qty;
    if (isFull) displayed += 1;
    else if (isPartial) partial += 1;
    displayedQty += scannedQty;
    const imeis = getItemImeis(it);
    const category = String(it.cat || it.category || '').trim() || classifyDisplayCategory(it.code, it.name || it.code, it.nhom_hang || '', it.nganh_hang || '');
    if (!catMap.has(category)) {
      catMap.set(category, { name: category, total: 0, displayed: 0, partial: 0, missing: 0, total_qty: 0, displayed_qty: 0 });
    }
    const cs = catMap.get(category);
    cs.total += 1;
    cs.total_qty += qty;
    cs.displayed_qty += scannedQty;
    if (isFull) cs.displayed += 1;
    else {
      cs.missing += 1;
      if (isPartial) cs.partial += 1;
    }
    return {
      code: String(it.code),
      name: String(it.name || it.code),
      category,
      imei: imeis[0] || '',
      imeis,
      qty,
      scanned_qty: scannedQty,
      remaining_qty: Math.max(0, qty - scannedQty),
      displayed: isFull,
      partial: isPartial,
      scanned_by_name: rec?.scanned_by_name || '',
      scanned_at: rec?.scanned_at || null,
      raw_qr: rec?.raw_qr || '',
      note: rec?.note || '',
    };
  });

  const categories = Array.from(catMap.values()).sort((a, b) => b.total - a.total || a.name.localeCompare(b.name, 'vi'));

  const extraScans = (historyRows || []).filter((h) => h.status === 'not_in_file').length;

  return jsonResponse({
    batches,
    active_batch: batchDetail
      ? {
          id: batchDetail.id,
          title: batchDetail.title,
          source_filename: batchDetail.source_filename,
          total_items: items.length,
          total_qty: totalQty,
          is_active: Number(batchDetail.is_active || 0) === 1,
          uploaded_by_name: batchDetail.uploaded_by_name || '',
          created_at: batchDetail.created_at,
          updated_at: batchDetail.updated_at,
        }
      : null,
    items,
    categories,
    history: (historyRows || []).map((h) => ({
      id: h.id,
      product_code: h.product_code,
      product_name: h.product_name || '',
      raw_qr: h.raw_qr || '',
      status: h.status,
      actor_name: h.actor_name || '',
      note: h.note || '',
      created_at: h.created_at,
    })),
    counts: {
      total: items.length,
      displayed,
      partial,
      missing: Math.max(0, items.length - displayed),
      total_qty: totalQty,
      displayed_qty: displayedQty,
      missing_qty: Math.max(0, totalQty - displayedQty),
      extra_scans: extraScans,
    },
    can_manage: canManage,
  });
}

/**
 * POST /api/display-check
 * Upload a new inventory batch (Admin or Manager only).
 */
export async function onRequestPost(context) {
  const { request, env } = context;
  const auth = await requireManagerOrAdmin(request, env);
  if (auth.error) return auth.error;

  const tenantId = getUserTenantId(auth.user);
  await ensureDisplayCheckSchema(env);

  let body;
  try {
    body = await request.json();
  } catch {
    return jsonResponse({ error: 'Dữ liệu JSON không hợp lệ.' }, 400);
  }

  const items = normalizeInventoryItems(body?.items);
  if (!items.length) {
    return jsonResponse({ error: 'File tồn kho chưa có dòng sản phẩm hợp lệ (cần cột Mã sản phẩm & Tên sản phẩm).' }, 400);
  }
  if (items.length > 5000) {
    return jsonResponse({ error: 'Tối đa 5.000 mã sản phẩm mỗi đợt kiểm tra.' }, 400);
  }

  const totalQty = items.reduce((acc, it) => acc + Number(it.qty || 1), 0);
  const now = Date.now();
  const vnDate = new Date(now + 7 * 3600 * 1000);
  const dateLabel = `${String(vnDate.getUTCDate()).padStart(2, '0')}/${String(vnDate.getUTCMonth() + 1).padStart(2, '0')}/${vnDate.getUTCFullYear()}`;
  const sourceFilename = String(body?.source_filename || '').trim().slice(0, 120);
  const title = String(body?.title || '').trim().slice(0, 120) ||
    sourceFilename.replace(/\.(xlsx?|csv)$/i, '') ||
    `Kiểm tra trưng bày ${dateLabel}`;

  const actorName = auth.user.display_name || auth.user.username;

  // Set older batches inactive so this newly uploaded file becomes the default active batch
  await env.DB.prepare('UPDATE display_check_batches SET is_active = 0 WHERE tenant_id = ?')
    .bind(tenantId)
    .run();

  const itemsJson = JSON.stringify(items);
  if (itemsJson.length > 950_000) {
    return jsonResponse({ error: 'Dữ liệu file tồn kho quá lớn (>950 KB). Vui lòng tách nhỏ theo ngành hàng.' }, 400);
  }

  const res = await env.DB.prepare(
    `INSERT INTO display_check_batches
      (tenant_id, title, source_filename, total_items, total_qty, items_json, is_active, uploaded_by, uploaded_by_name, created_at, updated_at)
     VALUES (?, ?, ?, ?, ?, ?, 1, ?, ?, ?, ?)`
  )
    .bind(tenantId, title, sourceFilename, items.length, totalQty, itemsJson, auth.user.id, actorName, now, now)
    .run();

  return jsonResponse({
    ok: true,
    batch_id: res?.meta?.last_row_id,
    title,
    total_items: items.length,
    total_qty: totalQty,
  });
}

/**
 * PATCH /api/display-check
 * Actions: { action: 'activate', batch_id } | { action: 'reset_scans', batch_id }
 */
export async function onRequestPatch(context) {
  const { request, env } = context;
  const auth = await requireManagerOrAdmin(request, env);
  if (auth.error) return auth.error;

  const tenantId = getUserTenantId(auth.user);
  await ensureDisplayCheckSchema(env);

  let body;
  try {
    body = await request.json();
  } catch {
    return jsonResponse({ error: 'Dữ liệu JSON không hợp lệ.' }, 400);
  }

  const batchId = Number(body?.batch_id || 0);
  if (!batchId) return jsonResponse({ error: 'Thiếu mã đợt kiểm tra.' }, 400);

  const action = String(body?.action || '').trim();
  const now = Date.now();

  if (action === 'activate') {
    await env.DB.prepare('UPDATE display_check_batches SET is_active = 0 WHERE tenant_id = ?').bind(tenantId).run();
    await env.DB.prepare('UPDATE display_check_batches SET is_active = 1, updated_at = ? WHERE tenant_id = ? AND id = ?')
      .bind(now, tenantId, batchId)
      .run();
    return jsonResponse({ ok: true });
  }

  if (action === 'reset_scans') {
    await env.DB.prepare('DELETE FROM display_check_records WHERE tenant_id = ? AND batch_id = ?').bind(tenantId, batchId).run();
    await env.DB.prepare('DELETE FROM display_check_history WHERE tenant_id = ? AND batch_id = ?').bind(tenantId, batchId).run();
    await env.DB.prepare('UPDATE display_check_batches SET updated_at = ? WHERE tenant_id = ? AND id = ?').bind(now, tenantId, batchId).run();
    return jsonResponse({ ok: true });
  }

  return jsonResponse({ error: 'Hành động không hợp lệ.' }, 400);
}

/**
 * DELETE /api/display-check?id=...
 * Delete an inventory batch & all its scan records/history (Admin or Manager only).
 */
export async function onRequestDelete(context) {
  const { request, env } = context;
  const auth = await requireManagerOrAdmin(request, env);
  if (auth.error) return auth.error;

  const tenantId = getUserTenantId(auth.user);
  await ensureDisplayCheckSchema(env);

  const url = new URL(request.url);
  const batchId = Number(url.searchParams.get('id') || 0);
  if (!batchId) return jsonResponse({ error: 'Thiếu mã đợt cần xóa.' }, 400);

  await env.DB.prepare('DELETE FROM display_check_records WHERE tenant_id = ? AND batch_id = ?').bind(tenantId, batchId).run();
  await env.DB.prepare('DELETE FROM display_check_history WHERE tenant_id = ? AND batch_id = ?').bind(tenantId, batchId).run();
  await env.DB.prepare('DELETE FROM display_check_batches WHERE tenant_id = ? AND id = ?').bind(tenantId, batchId).run();

  return jsonResponse({ ok: true });
}
