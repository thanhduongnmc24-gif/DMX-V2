import { jsonResponse } from '../../_lib/auth.js';
import {
  buildWeekMetaFromMonday,
  ensureStaffSchedulesTable,
  getMondayDateVN,
  getVNNowDate,
  parseStaffScheduleTSV,
} from '../../_lib/staff-schedule.js';
import { requireSyncAuth } from '../../_lib/sync-bridge.js';
import { getSyncTenantId } from '../../_lib/tenant.js';

function normNameKey(raw) {
  return String(raw || '')
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/[đĐ]/g, 'd')
    .toLowerCase()
    .replace(/\s+/g, ' ')
    .trim();
}

function buildDefaultFullWeekDays() {
  const days = [];
  for (let i = 0; i < 7; i++) {
    days.push({
      slots: [1, 2, 3, 4, 5],
      raw: [1.5, 3, 3, 3, 3, 0],
      hours: 13.5,
      ca_label: 'Ca 1-5',
      gio: '7h30-21h',
      kind: 'full',
      has_sang: true,
      has_chieu: true,
    });
  }
  return days;
}

function buildSimpleStaffRow(hoTen, boPhan = '', userCode = '') {
  return {
    bo_phan: String(boPhan || '').trim().slice(0, 80) || 'Nhân viên',
    user_code: String(userCode || '').trim().slice(0, 40),
    ho_ten: String(hoTen || '').trim().slice(0, 80),
    tong_gio: 94.5,
    days: buildDefaultFullWeekDays(),
  };
}

function mapRowsToSimpleList(rows) {
  return (Array.isArray(rows) ? rows : [])
    .filter((r) => r && String(r.ho_ten || '').trim())
    .map((r) => ({
      ho_ten: String(r.ho_ten || '').trim(),
      bo_phan: String(r.bo_phan || '').trim(),
      user_code: String(r.user_code || '').trim(),
    }));
}

async function loadTenantStaffState(env, tenantId) {
  const { results } = await env.DB.prepare(
    `SELECT week_key, week_label, has_dates, day_headers_json, rows_json, updated_by_name, updated_at
     FROM staff_schedules
     WHERE tenant_id = ?
     ORDER BY CASE WHEN week_key = 'nodate' THEN '0000-00-00' ELSE week_key END DESC, updated_at DESC
     LIMIT 8`
  )
    .bind(tenantId)
    .all();

  const rows = results || [];
  const weeks = rows.map((r) => {
    let parsedRows = [];
    try {
      parsedRows = JSON.parse(r.rows_json || '[]');
    } catch {
      parsedRows = [];
    }
    return {
      week_key: r.week_key,
      week_label: r.week_label,
      has_dates: r.has_dates === 1,
      staff_count: Array.isArray(parsedRows) ? parsedRows.length : 0,
      updated_at: Number(r.updated_at || 0),
    };
  });

  let active = null;
  if (rows[0]) {
    let parsedRows = [];
    try {
      parsedRows = JSON.parse(rows[0].rows_json || '[]');
    } catch {
      parsedRows = [];
    }
    active = {
      week_key: rows[0].week_key,
      week_label: rows[0].week_label,
      has_dates: rows[0].has_dates === 1,
      staff: mapRowsToSimpleList(parsedRows),
      updated_at: Number(rows[0].updated_at || 0),
    };
  }

  return {
    weeks,
    active,
    week_key: active?.week_key || '',
    week_label: active?.week_label || '',
    staff: active?.staff || [],
  };
}

function parseSimpleStaffText(rawText) {
  const cleaned = String(rawText || '').replace(/\r\n/g, '\n').replace(/\r/g, '\n').trim();
  if (!cleaned) return [];
  const rawLines = cleaned.includes('\n')
    ? cleaned.split('\n')
    : cleaned.split(',');
  const items = [];
  for (const rawLine of rawLines) {
    const line = rawLine.trim();
    if (!line) continue;
    let hoTen = '';
    let boPhan = '';
    let userCode = '';
    if (line.includes('\t')) {
      const parts = line.split('\t').map((p) => p.trim()).filter(Boolean);
      hoTen = parts[0] || '';
      boPhan = parts[1] || '';
      userCode = parts[2] || '';
    } else if (line.includes(' - ')) {
      const idx = line.indexOf(' - ');
      hoTen = line.slice(0, idx).trim();
      boPhan = line.slice(idx + 3).trim();
    } else {
      hoTen = line;
    }
    if (hoTen && hoTen.length <= 80) {
      items.push({
        ho_ten: hoTen,
        bo_phan: boPhan.slice(0, 80),
        user_code: userCode.slice(0, 40),
      });
    }
  }
  return items;
}

function looksLikeShiftTSV(rawText) {
  const lines = String(rawText || '').replace(/\r\n/g, '\n').split('\n').filter((l) => l.trim());
  return lines.some((l) => l.split('\t').length >= 10);
}

/**
 * GET /api/sync/staff-schedule?tenant=<username>
 * Lấy danh sách & lịch Nhân viên riêng của cụm `tenant` cho App iOS DMX-V2.
 */
export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = requireSyncAuth(request, env);
  if (auth.error) return auth.error;

  const tenantId = getSyncTenantId(request);
  await ensureStaffSchedulesTable(env);
  const state = await loadTenantStaffState(env, tenantId);
  return jsonResponse({
    ok: true,
    tenantId,
    ...state,
  });
}

/**
 * POST /api/sync/staff-schedule?tenant=<username>
 * Hỗ trợ 3 chế độ cho cụm `tenant`:
 *  1) raw_text (hoặc bulk_text dạng bảng Excel 6 ca TSV) -> phân tích lịch ca chuẩn MWG/ĐMX.
 *  2) name + department (thêm 1 NV nhanh) hoặc bulk_text (danh sách tên) hoặc items ([{ ho_ten, bo_phan, user_code }]).
 */
export async function onRequestPost(context) {
  const { request, env } = context;
  const auth = requireSyncAuth(request, env);
  if (auth.error) return auth.error;

  const tenantId = getSyncTenantId(request);
  await ensureStaffSchedulesTable(env);

  const body = await request.json().catch(() => null);
  const rawText = String(body?.raw_text || '').trim();
  const bulkText = String(body?.bulk_text || '').trim();
  const fallbackWeek = String(body?.fallback_week || 'current').trim();
  const now = Date.now();
  const updaterName = `App DMX (${tenantId})`;

  // Chế độ 1: Dán bảng lịch làm việc Excel 6 ca (TSV)
  const candidateTsv = rawText || (looksLikeShiftTSV(bulkText) ? bulkText : '');
  if (candidateTsv && looksLikeShiftTSV(candidateTsv)) {
    let parsed;
    try {
      parsed = parseStaffScheduleTSV(candidateTsv, { fallbackWeek });
    } catch (err) {
      return jsonResponse({ error: err.message || 'Không phân tích được bảng lịch nhân viên.' }, 400);
    }
    await env.DB.prepare(
      `INSERT INTO staff_schedules (
         tenant_id, week_key, week_label, has_dates, day_headers_json, rows_json, raw_tsv, updated_by, updated_by_name, updated_at
       ) VALUES (?, ?, ?, ?, ?, ?, ?, NULL, ?, ?)
       ON CONFLICT(tenant_id, week_key) DO UPDATE SET
         week_label = excluded.week_label,
         has_dates = excluded.has_dates,
         day_headers_json = excluded.day_headers_json,
         rows_json = excluded.rows_json,
         raw_tsv = excluded.raw_tsv,
         updated_by_name = excluded.updated_by_name,
         updated_at = excluded.updated_at`
    )
      .bind(
        tenantId,
        parsed.week_key,
        parsed.week_label,
        parsed.has_dates ? 1 : 0,
        JSON.stringify(parsed.day_headers),
        JSON.stringify(parsed.rows),
        candidateTsv.slice(0, 250000),
        updaterName,
        now
      )
      .run();

    const state = await loadTenantStaffState(env, tenantId);
    return jsonResponse(
      {
        ok: true,
        tenantId,
        mode: 'tsv',
        added_count: parsed.rows.length,
        ...state,
      },
      201
    );
  }

  // Chế độ 2: Thêm 1 NV, dán danh sách tên NV hoặc nhập từ danh sách NV trên App
  let incoming = [];
  if (Array.isArray(body?.items)) {
    for (const raw of body.items) {
      const hoTen = String(raw?.ho_ten || raw?.name || raw?.ten || '').trim().slice(0, 80);
      const boPhan = String(raw?.bo_phan || raw?.department || raw?.boPhan || '').trim().slice(0, 80);
      const userCode = String(raw?.user_code || raw?.maNV || raw?.ma_nv || '').trim().slice(0, 40);
      if (hoTen) incoming.push({ ho_ten: hoTen, bo_phan: boPhan, user_code: userCode });
    }
  } else if (bulkText || rawText) {
    incoming = parseSimpleStaffText(bulkText || rawText);
  } else {
    const hoTen = String(body?.ho_ten || body?.name || body?.ten || '').trim().slice(0, 80);
    const boPhan = String(body?.bo_phan || body?.department || body?.boPhan || '').trim().slice(0, 80);
    const userCode = String(body?.user_code || body?.maNV || '').trim().slice(0, 40);
    if (hoTen) incoming.push({ ho_ten: hoTen, bo_phan: boPhan, user_code: userCode });
  }

  if (incoming.length === 0) {
    return jsonResponse({ error: 'Vui lòng nhập ít nhất 1 nhân viên hoặc dán bảng lịch phân ca hợp lệ.' }, 400);
  }

  // Nạp tuần mục tiêu của riêng cụm tenant (nếu chọn rõ tuần tiếp theo thì dùng đúng tuần sau; ngược lại ghép vào tuần mới nhất hoặc tuần hiện tại)
  const targetMeta = buildWeekMetaFromMonday(
    getMondayDateVN(getVNNowDate(), fallbackWeek === 'next' ? 1 : 0)
  );
  const existingRow =
    fallbackWeek === 'next'
      ? await env.DB.prepare(
          `SELECT week_key, week_label, has_dates, day_headers_json, rows_json
           FROM staff_schedules
           WHERE tenant_id = ? AND week_key = ?
           LIMIT 1`
        )
          .bind(tenantId, targetMeta.week_key)
          .first()
      : await env.DB.prepare(
          `SELECT week_key, week_label, has_dates, day_headers_json, rows_json
           FROM staff_schedules
           WHERE tenant_id = ?
           ORDER BY CASE WHEN week_key = 'nodate' THEN '0000-00-00' ELSE week_key END DESC, updated_at DESC
           LIMIT 1`
        )
          .bind(tenantId)
          .first();

  const weekKey = existingRow?.week_key || targetMeta.week_key;
  const weekLabel = existingRow?.week_label || targetMeta.week_label;
  const hasDates = existingRow ? existingRow.has_dates : 1;
  const dayHeadersJson = existingRow?.day_headers_json || JSON.stringify(targetMeta.day_headers);

  let mergedRows = [];
  if (existingRow?.rows_json) {
    try {
      const parsed = JSON.parse(existingRow.rows_json);
      if (Array.isArray(parsed)) mergedRows = parsed;
    } catch {
      mergedRows = [];
    }
  }

  const indexByName = new Map();
  mergedRows.forEach((r, idx) => {
    const k = normNameKey(r?.ho_ten);
    if (k) indexByName.set(k, idx);
  });

  let addedCount = 0;
  for (const item of incoming) {
    const key = normNameKey(item.ho_ten);
    if (!key) continue;
    if (indexByName.has(key)) {
      const idx = indexByName.get(key);
      if (item.bo_phan) mergedRows[idx].bo_phan = item.bo_phan;
      if (item.user_code) mergedRows[idx].user_code = item.user_code;
    } else {
      mergedRows.push(buildSimpleStaffRow(item.ho_ten, item.bo_phan, item.user_code));
      indexByName.set(key, mergedRows.length - 1);
      addedCount++;
    }
  }

  await env.DB.prepare(
    `INSERT INTO staff_schedules (
       tenant_id, week_key, week_label, has_dates, day_headers_json, rows_json, raw_tsv, updated_by, updated_by_name, updated_at
     ) VALUES (?, ?, ?, ?, ?, ?, '', NULL, ?, ?)
     ON CONFLICT(tenant_id, week_key) DO UPDATE SET
       week_label = excluded.week_label,
       has_dates = excluded.has_dates,
       day_headers_json = excluded.day_headers_json,
       rows_json = excluded.rows_json,
       updated_by_name = excluded.updated_by_name,
       updated_at = excluded.updated_at`
  )
    .bind(
      tenantId,
      weekKey,
      weekLabel,
      hasDates,
      dayHeadersJson,
      JSON.stringify(mergedRows),
      updaterName,
      now
    )
    .run();

  const state = await loadTenantStaffState(env, tenantId);
  return jsonResponse(
    {
      ok: true,
      tenantId,
      mode: 'list',
      added_count: addedCount || incoming.length,
      ...state,
    },
    201
  );
}

/**
 * DELETE /api/sync/staff-schedule?tenant=<username>&name=<ho_ten>&week=<week_key>
 * - Nếu có `name`: xóa 1 nhân viên khỏi tuần đang chọn (hoặc tuần mới nhất) của riêng cụm `tenant`.
 * - Nếu chỉ có `week` (không có `name`): xóa toàn bộ lịch tuần đó của cụm `tenant`.
 */
export async function onRequestDelete(context) {
  const { request, env } = context;
  const auth = requireSyncAuth(request, env);
  if (auth.error) return auth.error;

  const tenantId = getSyncTenantId(request);
  await ensureStaffSchedulesTable(env);

  const url = new URL(request.url);
  const weekParam = (url.searchParams.get('week') || '').trim();
  const nameParam = (url.searchParams.get('name') || '').trim();

  if (!nameParam && weekParam) {
    await env.DB.prepare('DELETE FROM staff_schedules WHERE tenant_id = ? AND week_key = ?')
      .bind(tenantId, weekParam)
      .run();
    const state = await loadTenantStaffState(env, tenantId);
    return jsonResponse({ ok: true, tenantId, ...state });
  }

  if (nameParam) {
    const targetRow = weekParam
      ? await env.DB.prepare(
          'SELECT week_key, rows_json FROM staff_schedules WHERE tenant_id = ? AND week_key = ? LIMIT 1'
        )
          .bind(tenantId, weekParam)
          .first()
      : await env.DB.prepare(
          `SELECT week_key, rows_json FROM staff_schedules
           WHERE tenant_id = ?
           ORDER BY CASE WHEN week_key = 'nodate' THEN '0000-00-00' ELSE week_key END DESC, updated_at DESC
           LIMIT 1`
        )
          .bind(tenantId)
          .first();

    if (targetRow?.week_key) {
      let rows = [];
      try {
        rows = JSON.parse(targetRow.rows_json || '[]');
      } catch {
        rows = [];
      }
      const targetKey = normNameKey(nameParam);
      const nextRows = (Array.isArray(rows) ? rows : []).filter((r) => normNameKey(r?.ho_ten) !== targetKey);
      if (nextRows.length === 0) {
        await env.DB.prepare('DELETE FROM staff_schedules WHERE tenant_id = ? AND week_key = ?')
          .bind(tenantId, targetRow.week_key)
          .run();
      } else {
        await env.DB.prepare(
          'UPDATE staff_schedules SET rows_json = ?, updated_at = ? WHERE tenant_id = ? AND week_key = ?'
        )
          .bind(JSON.stringify(nextRows), Date.now(), tenantId, targetRow.week_key)
          .run();
      }
    }
    const state = await loadTenantStaffState(env, tenantId);
    return jsonResponse({ ok: true, tenantId, ...state });
  }

  return jsonResponse({ error: 'Thiếu tên nhân viên hoặc mã tuần cần xóa.' }, 400);
}
