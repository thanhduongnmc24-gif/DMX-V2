import { jsonResponse, requireStaff } from '../../_lib/auth.js';
import {
  classifyDisplayCategory,
  ensureDisplayCheckSchema,
  getItemImeis,
  matchScannedCode,
  safeParseItemsJson,
} from '../../_lib/display-check.js';
import { getUserTenantId } from '../../_lib/tenant.js';

/**
 * POST /api/display-check/scan
 * Body: {
 *   batch_id,
 *   raw_qr,
 *   action: 'scan' | 'confirm_extra' | 'manual_check' | 'decrement' | 'uncheck',
 *   note
 * }
 * Multi-unit tracking & anti-double-scan audit warning:
 * - Item with qty > 1 tracks `scanned_qty` (0/2 -> 1/2 partial -> 2/2 displayed -> duplicate).
 * - Plain camera scan increments directly (no extra confirmation button required).
 * - History records `⚡ Sát giờ (Xs sau lần trước)` if unit #2+ is scanned within < 5 seconds.
 */
export async function onRequestPost(context) {
  const { request, env } = context;
  const auth = await requireStaff(request, env);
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
  if (!batchId) return jsonResponse({ error: 'Chưa chọn đợt kiểm tra hàng trưng bày.' }, 400);

  const rawQr = String(body?.raw_qr || body?.code || '').trim().slice(0, 250);
  if (!rawQr) return jsonResponse({ error: 'Chưa có mã QR hoặc mã sản phẩm.' }, 400);

  const action = String(body?.action || 'scan').trim();
  const note = String(body?.note || '').trim().slice(0, 200);
  const actorName = auth.user.display_name || auth.user.username;
  const now = Date.now();

  const batch = await env.DB.prepare(
    'SELECT id, items_json FROM display_check_batches WHERE tenant_id = ? AND id = ?'
  )
    .bind(tenantId, batchId)
    .first();

  if (!batch) return jsonResponse({ error: 'Không tìm thấy đợt kiểm tra này.' }, 404);

  const rawItems = safeParseItemsJson(batch.items_json);
  const itemsByCode = new Map();
  for (const it of rawItems) {
    itemsByCode.set(String(it.code), it);
  }

  const match = matchScannedCode(rawQr, itemsByCode);
  const itemImeis = match.item ? getItemImeis(match.item) : [];
  const primaryImei = match.matchedImei || itemImeis[0] || '';
  const buildItemPayload = (extra) => ({
    code: match.code,
    name: match.item.name || match.code,
    category: String(match.item.cat || match.item.category || '').trim() || classifyDisplayCategory(match.code, match.item.name || match.code, match.item.nhom_hang || '', match.item.nganh_hang || ''),
    imei: primaryImei,
    imeis: itemImeis,
    matched_imei: match.matchedImei || '',
    matched_by: match.matchedBy || 'code',
    ...extra,
  });

  if (action === 'uncheck') {
    const codeToRemove = match.matched ? match.code : rawQr;
    await env.DB.prepare(
      'DELETE FROM display_check_records WHERE tenant_id = ? AND batch_id = ? AND product_code = ?'
    )
      .bind(tenantId, batchId, codeToRemove)
      .run();

    await env.DB.prepare(
      `INSERT INTO display_check_history
        (tenant_id, batch_id, product_code, product_name, raw_qr, status, actor_id, actor_name, note, created_at)
       VALUES (?, ?, ?, ?, ?, 'unchecked', ?, ?, ?, ?)`
    )
      .bind(tenantId, batchId, codeToRemove, match.item?.name || '', rawQr, auth.user.id, actorName, note, now)
      .run();

    return jsonResponse({
      ok: true,
      status: 'unchecked',
      product_code: codeToRemove,
      product_name: match.item?.name || '',
      scanned_qty: 0,
    });
  }

  if (!match.matched) {
    await env.DB.prepare(
      `INSERT INTO display_check_history
        (tenant_id, batch_id, product_code, product_name, raw_qr, status, actor_id, actor_name, note, created_at)
       VALUES (?, ?, ?, '', ?, 'not_in_file', ?, ?, ?, ?)`
    )
      .bind(tenantId, batchId, match.code, rawQr, auth.user.id, actorName, note, now)
      .run();

    return jsonResponse({
      ok: true,
      matched: false,
      status: 'not_in_file',
      product_code: match.code,
      raw_qr: rawQr,
      message: `Mã "${match.code}" không có trong file tồn kho hiện tại.`,
    });
  }

  const targetQty = Math.max(1, Number(match.item.qty || 1));
  const existing = await env.DB.prepare(
    `SELECT product_code, COALESCE(scanned_qty, 1) AS scanned_qty, scanned_by_name, scanned_at
     FROM display_check_records
     WHERE tenant_id = ? AND batch_id = ? AND product_code = ?`
  )
    .bind(tenantId, batchId, match.code)
    .first();

  const currentQty = existing ? Math.min(targetQty, Math.max(1, Number(existing.scanned_qty || 1))) : 0;

  if (action === 'decrement') {
    const nextQty = Math.max(0, currentQty - 1);
    if (nextQty === 0) {
      await env.DB.prepare(
        'DELETE FROM display_check_records WHERE tenant_id = ? AND batch_id = ? AND product_code = ?'
      )
        .bind(tenantId, batchId, match.code)
        .run();
    } else {
      await env.DB.prepare(
        `UPDATE display_check_records
         SET scanned_qty = ?, scanned_by = ?, scanned_by_name = ?, scanned_at = ?
         WHERE tenant_id = ? AND batch_id = ? AND product_code = ?`
      )
        .bind(nextQty, auth.user.id, actorName, now, tenantId, batchId, match.code)
        .run();
    }

    await env.DB.prepare(
      `INSERT INTO display_check_history
        (tenant_id, batch_id, product_code, product_name, raw_qr, status, actor_id, actor_name, note, created_at)
       VALUES (?, ?, ?, ?, ?, 'unchecked', ?, ?, ?, ?)`
    )
      .bind(tenantId, batchId, match.code, match.item.name || match.code, rawQr, auth.user.id, actorName, note || `Giảm còn ${nextQty}/${targetQty}`, now)
      .run();

    return jsonResponse({
      ok: true,
      matched: true,
      status: nextQty === 0 ? 'unchecked' : 'partial',
      item: buildItemPayload({
        qty: targetQty,
        scanned_qty: nextQty,
        remaining_qty: Math.max(0, targetQty - nextQty),
        displayed: nextQty >= targetQty,
        partial: nextQty > 0 && nextQty < targetQty,
        scanned_by_name: nextQty > 0 ? actorName : '',
        scanned_at: nextQty > 0 ? now : null,
      }),
    });
  }

  // Case 1: Already reached FULL target quantity -> true duplicate!
  if (currentQty >= targetQty) {
    const dupNote = [
      note || `Đã đủ ${currentQty}/${targetQty}`,
      match.matchedImei && (match.matchedBy === 'imei' || itemImeis.length > 1) ? `IMEI: ${match.matchedImei}` : '',
    ]
      .filter(Boolean)
      .join(' • ');
    await env.DB.prepare(
      `INSERT INTO display_check_history
        (tenant_id, batch_id, product_code, product_name, raw_qr, status, actor_id, actor_name, note, created_at)
       VALUES (?, ?, ?, ?, ?, 'duplicate', ?, ?, ?, ?)`
    )
      .bind(tenantId, batchId, match.code, match.item.name || match.code, rawQr, auth.user.id, actorName, dupNote, now)
      .run();

    return jsonResponse({
      ok: true,
      matched: true,
      status: 'duplicate',
      already_displayed: true,
      item: buildItemPayload({
        qty: targetQty,
        scanned_qty: currentQty,
        remaining_qty: 0,
        displayed: true,
        partial: false,
        scanned_by_name: existing?.scanned_by_name || actorName,
        scanned_at: existing?.scanned_at || now,
        note: dupNote,
      }),
      message: `Mã đã quét đủ ${currentQty}/${targetQty} (bởi ${existing?.scanned_by_name || 'NV khác'}).`,
    });
  }

  // Case 2: First scan (0 -> 1) OR next unit scan (1 -> 2...) directly; flag if < 5s apart
  const nextQty = Math.min(targetQty, currentQty + 1);
  const isFull = nextQty >= targetQty;
  const elapsedSec = existing?.scanned_at ? Math.round((now - Number(existing.scanned_at)) / 1000) : null;
  const fastWarning = currentQty >= 1 && elapsedSec !== null && elapsedSec < 5;
  const finalNote = [
    note,
    targetQty > 1 ? `Cái ${nextQty}/${targetQty}` : '',
    match.matchedImei && (match.matchedBy === 'imei' || itemImeis.length > 1) ? `IMEI: ${match.matchedImei}` : '',
    fastWarning ? `⚡ Sát giờ (${elapsedSec}s sau lần trước)` : '',
  ]
    .filter(Boolean)
    .join(' • ');

  if (!existing) {
    await env.DB.prepare(
      `INSERT OR IGNORE INTO display_check_records
        (tenant_id, batch_id, product_code, product_name, raw_qr, scanned_qty, scanned_by, scanned_by_name, scanned_at, note)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`
    )
      .bind(tenantId, batchId, match.code, match.item.name || match.code, rawQr, nextQty, auth.user.id, actorName, now, finalNote)
      .run();
  } else {
    await env.DB.prepare(
      `UPDATE display_check_records
       SET scanned_qty = ?, raw_qr = ?, scanned_by = ?, scanned_by_name = ?, scanned_at = ?, note = ?
       WHERE tenant_id = ? AND batch_id = ? AND product_code = ?`
    )
      .bind(nextQty, rawQr, auth.user.id, actorName, now, finalNote, tenantId, batchId, match.code)
      .run();
  }

  const histStatus = isFull ? 'displayed' : 'partial';
  await env.DB.prepare(
    `INSERT INTO display_check_history
      (tenant_id, batch_id, product_code, product_name, raw_qr, status, actor_id, actor_name, note, created_at)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`
  )
    .bind(tenantId, batchId, match.code, match.item.name || match.code, rawQr, histStatus, auth.user.id, actorName, finalNote, now)
    .run();

  return jsonResponse({
    ok: true,
    matched: true,
    status: histStatus,
    fast_warning: fastWarning,
    item: buildItemPayload({
      qty: targetQty,
      scanned_qty: nextQty,
      remaining_qty: Math.max(0, targetQty - nextQty),
      displayed: isFull,
      partial: !isFull,
      scanned_by_name: actorName,
      scanned_at: now,
      note: finalNote,
    }),
    message: isFull
      ? `Đã xác nhận đủ trưng bày (${nextQty}/${targetQty}): ${match.item.name || match.code}`
      : `Đã quét ${nextQty}/${targetQty} — còn thiếu ${targetQty - nextQty} cái!`,
  });
}
