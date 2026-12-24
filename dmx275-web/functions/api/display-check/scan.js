import { jsonResponse, requireStaff } from '../../_lib/auth.js';
import {
  ensureDisplayCheckSchema,
  matchScannedCode,
  safeParseItemsJson,
} from '../../_lib/display-check.js';
import { getUserTenantId } from '../../_lib/tenant.js';

/**
 * POST /api/display-check/scan
 * Body: { batch_id, raw_qr, action: 'scan' | 'manual_check' | 'uncheck', note }
 * Allowed: Staff (user), Manager (manager), Admin (admin). Blocked: Guest/PG.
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

  const existing = await env.DB.prepare(
    `SELECT product_code, scanned_by_name, scanned_at
     FROM display_check_records
     WHERE tenant_id = ? AND batch_id = ? AND product_code = ?`
  )
    .bind(tenantId, batchId, match.code)
    .first();

  const status = existing ? 'duplicate' : 'displayed';

  if (!existing) {
    await env.DB.prepare(
      `INSERT OR IGNORE INTO display_check_records
        (tenant_id, batch_id, product_code, product_name, raw_qr, scanned_by, scanned_by_name, scanned_at, note)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`
    )
      .bind(tenantId, batchId, match.code, match.item.name || match.code, rawQr, auth.user.id, actorName, now, note)
      .run();
  }

  await env.DB.prepare(
    `INSERT INTO display_check_history
      (tenant_id, batch_id, product_code, product_name, raw_qr, status, actor_id, actor_name, note, created_at)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`
  )
    .bind(tenantId, batchId, match.code, match.item.name || match.code, rawQr, status, auth.user.id, actorName, note, now)
    .run();

  return jsonResponse({
    ok: true,
    matched: true,
    status,
    already_displayed: Boolean(existing),
    item: {
      code: match.code,
      name: match.item.name || match.code,
      qty: Number(match.item.qty || 1),
      displayed: true,
      scanned_by_name: existing?.scanned_by_name || actorName,
      scanned_at: existing?.scanned_at || now,
    },
    message: existing
      ? `Mã đã được quét trước đó bởi ${existing.scanned_by_name || 'nhân viên khác'}.`
      : `Đã xác nhận trưng bày: ${match.item.name || match.code}`,
  });
}
