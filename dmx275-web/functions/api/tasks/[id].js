import { jsonResponse, requireAuth } from '../../_lib/auth.js';
import {
  ensureTasksSchema,
  normalizeIsoDate,
  normalizeScope,
  resolveTaskDateRange,
  resolveTasksAccess,
} from '../../_lib/tasks.js';
import { getUserTenantId } from '../../_lib/tenant.js';

export async function onRequestPatch(context) {
  const { request, env, params } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  const access = await resolveTasksAccess(env, auth.user);
  if (!access.canManageTasks) {
    return jsonResponse({ error: 'Chỉ Admin hoặc Quản trị viên được cấp quyền mới được sửa công việc.' }, 403);
  }

  const taskId = String(params?.id || '').trim();
  if (!taskId) return jsonResponse({ error: 'Thiếu mã công việc.' }, 400);

  await ensureTasksSchema(env);
  const tenantId = getUserTenantId(auth.user).toLowerCase();
  const existing = await env.DB.prepare(
    'SELECT id, scope, period_key, start_date, end_date, title, note, priority FROM task_items WHERE id = ? AND LOWER(tenant_id) = ? LIMIT 1'
  )
    .bind(taskId, tenantId)
    .first();

  if (!existing) {
    return jsonResponse({ error: 'Không tìm thấy công việc.' }, 404);
  }

  const body = await request.json().catch(() => null);
  if (!body || typeof body !== 'object') {
    return jsonResponse({ error: 'Dữ liệu không hợp lệ.' }, 400);
  }

  const prevRange = resolveTaskDateRange(existing);
  const nextTitle = typeof body.title === 'string' ? body.title.trim().slice(0, 200) : existing.title;
  const nextNote = typeof body.note === 'string' ? body.note.trim().slice(0, 2000) : existing.note;
  const rawScope = body.scope ? normalizeScope(body.scope) : existing.scope;
  const nextStart = normalizeIsoDate(body.start_date || body.period_key, prevRange.start_date);
  const nextEnd = rawScope === 'range' ? normalizeIsoDate(body.end_date, prevRange.end_date || nextStart) : nextStart;
  if (nextEnd < nextStart) {
    return jsonResponse({ error: 'Ngày kết thúc phải lớn hơn hoặc bằng ngày bắt đầu.' }, 400);
  }
  const nextScope = nextEnd > nextStart ? 'range' : 'day';
  const nextPeriod = nextStart;
  const rawPri = typeof body.priority === 'string' ? body.priority.trim().toLowerCase() : existing.priority;
  const nextPriority = rawPri === 'urgent' || rawPri === 'high' ? rawPri : 'normal';
  if (!nextTitle) return jsonResponse({ error: 'Tiêu đề công việc không được để trống.' }, 400);

  const now = Date.now();
  const stmts = [
    env.DB.prepare(
      `UPDATE task_items
       SET title = ?, note = ?, scope = ?, period_key = ?, start_date = ?, end_date = ?, priority = ?, updated_at = ?
       WHERE id = ? AND LOWER(tenant_id) = ?`
    ).bind(nextTitle, nextNote, nextScope, nextPeriod, nextStart, nextEnd, nextPriority, now, taskId, tenantId),
  ];

  if (Array.isArray(body.assignees)) {
    const { results: validStaff } = await env.DB.prepare(
      `SELECT LOWER(username) AS username, display_name
       FROM users
       WHERE LOWER(tenant_id) = ? AND is_active = 1 AND role NOT IN ('guest', 'pg_manager')`
    )
      .bind(tenantId)
      .all();
    const staffMap = new Map();
    for (const s of validStaff || []) staffMap.set(String(s.username || '').toLowerCase(), s.display_name || s.username);

    const { results: oldAssigns } = await env.DB.prepare(
      'SELECT assignee_username, progress, progress_note FROM task_assignments WHERE task_id = ?'
    )
      .bind(taskId)
      .all();
    const oldMap = new Map();
    for (const o of oldAssigns || []) oldMap.set(String(o.assignee_username || '').toLowerCase(), o);

    const nextAssignees = [];
    const seen = new Set();
    for (const a of body.assignees) {
      const uname = String(typeof a === 'string' ? a : a?.username || '').trim().toLowerCase();
      if (!uname || seen.has(uname) || !staffMap.has(uname)) continue;
      seen.add(uname);
      nextAssignees.push({ username: uname, display_name: staffMap.get(uname) });
    }
    if (!nextAssignees.length) {
      return jsonResponse({ error: 'Cần chỉ định ít nhất 1 nhân viên.' }, 400);
    }

    stmts.push(env.DB.prepare('DELETE FROM task_assignments WHERE task_id = ?').bind(taskId));
    for (const a of nextAssignees) {
      const prev = oldMap.get(a.username);
      stmts.push(
        env.DB.prepare(
          `INSERT INTO task_assignments (task_id, tenant_id, assignee_username, assignee_name, progress, progress_note, updated_at)
           VALUES (?, ?, ?, ?, ?, ?, ?)`
        ).bind(taskId, tenantId, a.username, a.display_name, Number(prev?.progress || 0), String(prev?.progress_note || ''), now)
      );
    }
  }

  await env.DB.batch(stmts);
  return jsonResponse({ ok: true });
}

export async function onRequestDelete(context) {
  const { request, env, params } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  const access = await resolveTasksAccess(env, auth.user);
  if (!access.canManageTasks) {
    return jsonResponse({ error: 'Chỉ Admin hoặc Quản trị viên được cấp quyền mới được xóa công việc.' }, 403);
  }

  const taskId = String(params?.id || '').trim();
  if (!taskId) return jsonResponse({ error: 'Thiếu mã công việc.' }, 400);

  await ensureTasksSchema(env);
  const tenantId = getUserTenantId(auth.user).toLowerCase();

  await env.DB.batch([
    env.DB.prepare('DELETE FROM task_assignments WHERE task_id = ? AND LOWER(tenant_id) = ?').bind(taskId, tenantId),
    env.DB.prepare('DELETE FROM task_items WHERE id = ? AND LOWER(tenant_id) = ?').bind(taskId, tenantId),
  ]);

  return jsonResponse({ ok: true });
}
