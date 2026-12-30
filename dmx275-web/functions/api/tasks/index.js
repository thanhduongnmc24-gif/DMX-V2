import { jsonResponse, requireAuth, SUPER_ADMIN_USERNAME } from '../../_lib/auth.js';
import { ensureTasksSchema, normalizePeriodKey, normalizeScope, notifyTaskUsers, resolveTasksAccess } from '../../_lib/tasks.js';
import { getUserTenantId } from '../../_lib/tenant.js';

export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  const access = await resolveTasksAccess(env, auth.user);
  if (!access.canAccess) {
    return jsonResponse({ error: 'Tài khoản chưa được cấp quyền sử dụng mục Giao việc.' }, 403);
  }

  await ensureTasksSchema(env);
  const tenantId = getUserTenantId(auth.user).toLowerCase();
  const url = new URL(request.url);
  const scope = normalizeScope(url.searchParams.get('scope'));
  const periodKey = normalizePeriodKey(scope, url.searchParams.get('period'));
  const uname = String(auth.user.username || '').trim().toLowerCase();

  const [{ results: itemRows }, { results: assignRows }, { results: staffRows }] = await Promise.all([
    env.DB.prepare(
      `SELECT id, tenant_id, title, note, scope, period_key, priority, created_by, created_by_name, created_at, updated_at
       FROM task_items
       WHERE LOWER(tenant_id) = ? AND scope = ? AND period_key = ?
       ORDER BY
         CASE priority WHEN 'urgent' THEN 0 WHEN 'high' THEN 1 ELSE 2 END ASC,
         created_at DESC`
    )
      .bind(tenantId, scope, periodKey)
      .all(),
    env.DB.prepare(
      `SELECT a.task_id, a.assignee_username, a.assignee_name, a.progress, a.progress_note, a.updated_at
       FROM task_assignments a
       INNER JOIN task_items t ON t.id = a.task_id
       WHERE LOWER(t.tenant_id) = ? AND t.scope = ? AND t.period_key = ?
       ORDER BY a.assignee_name ASC`
    )
      .bind(tenantId, scope, periodKey)
      .all(),
    env.DB.prepare(
      `SELECT id, username, display_name, role
       FROM users
       WHERE LOWER(tenant_id) = ?
         AND LOWER(username) != ?
         AND is_active = 1
         AND role NOT IN ('guest', 'pg_manager')
       ORDER BY display_name ASC, username ASC`
    )
      .bind(tenantId, SUPER_ADMIN_USERNAME)
      .all(),
  ]);

  const byTask = new Map();
  for (const a of assignRows || []) {
    const list = byTask.get(a.task_id) || [];
    list.push({
      username: String(a.assignee_username || '').toLowerCase(),
      display_name: a.assignee_name || a.assignee_username,
      progress: Math.max(0, Math.min(100, Number(a.progress || 0))),
      progress_note: String(a.progress_note || ''),
      updated_at: Number(a.updated_at || 0),
    });
    byTask.set(a.task_id, list);
  }

  let tasks = (itemRows || []).map((t) => {
    const assignees = byTask.get(t.id) || [];
    const avgProgress = assignees.length
      ? Math.round(assignees.reduce((sum, a) => sum + a.progress, 0) / assignees.length)
      : 0;
    const status = avgProgress >= 100 ? 'done' : avgProgress > 0 ? 'in_progress' : 'todo';
    return {
      id: t.id,
      title: t.title,
      note: t.note || '',
      scope: t.scope,
      period_key: t.period_key,
      priority: t.priority || 'normal',
      created_by: t.created_by,
      created_by_name: t.created_by_name || t.created_by,
      created_at: Number(t.created_at || 0),
      updated_at: Number(t.updated_at || 0),
      assignees,
      avg_progress: avgProgress,
      status,
    };
  });

  // Nhân viên thường chỉ thấy các công việc được giao cho chính mình
  if (!access.canManageTasks) {
    tasks = tasks.filter((t) => t.assignees.some((a) => a.username === uname));
  }

  const total = tasks.length;
  const doneCount = tasks.filter((t) => t.status === 'done').length;
  const inProgressCount = tasks.filter((t) => t.status === 'in_progress').length;
  const todoCount = tasks.filter((t) => t.status === 'todo').length;
  const avgAll = total ? Math.round(tasks.reduce((s, t) => s + t.avg_progress, 0) / total) : 0;

  return jsonResponse({
    ok: true,
    tenant_id: tenantId,
    scope,
    period_key: periodKey,
    summary: {
      total,
      done: doneCount,
      in_progress: inProgressCount,
      todo: todoCount,
      avg_progress: avgAll,
    },
    tasks,
    staff: (staffRows || []).map((s) => ({
      username: String(s.username || '').toLowerCase(),
      display_name: s.display_name || s.username,
      role: s.role,
    })),
    access: {
      can_manage_tasks: access.canManageTasks,
      can_manage_permissions: access.canManagePermissions,
      can_toggle_tenant: access.canToggleTenant,
      tenant_enabled: access.tenantEnabled,
    },
    current_username: uname,
  });
}

export async function onRequestPost(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  const access = await resolveTasksAccess(env, auth.user);
  if (!access.canManageTasks) {
    return jsonResponse({ error: 'Chỉ Admin hoặc Quản trị viên được cấp quyền mới được tạo giao việc.' }, 403);
  }

  const body = await request.json().catch(() => null);
  if (!body || typeof body !== 'object') {
    return jsonResponse({ error: 'Dữ liệu công việc không hợp lệ.' }, 400);
  }

  const title = String(body.title || '').trim().slice(0, 200);
  const note = String(body.note || '').trim().slice(0, 2000);
  const scope = normalizeScope(body.scope);
  const periodKey = normalizePeriodKey(scope, body.period_key);
  const rawPri = String(body.priority || 'normal').trim().toLowerCase();
  const priority = rawPri === 'urgent' || rawPri === 'high' ? rawPri : 'normal';
  const rawAssignees = Array.isArray(body.assignees) ? body.assignees : [];

  if (!title) {
    return jsonResponse({ error: 'Vui lòng nhập nội dung công việc.' }, 400);
  }

  const tenantId = getUserTenantId(auth.user).toLowerCase();
  await ensureTasksSchema(env);

  // Chỉ cho phép giao cho nhân viên hợp lệ thuộc cùng cụm
  const { results: validStaff } = await env.DB.prepare(
    `SELECT LOWER(username) AS username, display_name
     FROM users
     WHERE LOWER(tenant_id) = ? AND is_active = 1 AND role NOT IN ('guest', 'pg_manager')`
  )
    .bind(tenantId)
    .all();

  const staffMap = new Map();
  for (const s of validStaff || []) {
    staffMap.set(String(s.username || '').toLowerCase(), s.display_name || s.username);
  }

  const assignees = [];
  const seen = new Set();
  for (const a of rawAssignees) {
    const uname = String(typeof a === 'string' ? a : a?.username || '').trim().toLowerCase();
    if (!uname || seen.has(uname) || !staffMap.has(uname)) continue;
    seen.add(uname);
    assignees.push({ username: uname, display_name: staffMap.get(uname) });
  }
  if (!assignees.length) {
    return jsonResponse({ error: 'Vui lòng chỉ định ít nhất 1 nhân viên thực hiện.' }, 400);
  }

  const id = crypto.randomUUID();
  const now = Date.now();
  const stmts = [
    env.DB.prepare(
      `INSERT INTO task_items (id, tenant_id, title, note, scope, period_key, priority, created_by, created_by_name, created_at, updated_at)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`
    ).bind(
      id,
      tenantId,
      title,
      note,
      scope,
      periodKey,
      priority,
      String(auth.user.username || '').toLowerCase(),
      String(auth.user.display_name || auth.user.username || ''),
      now,
      now
    ),
  ];

  for (const a of assignees) {
    stmts.push(
      env.DB.prepare(
        `INSERT INTO task_assignments (task_id, tenant_id, assignee_username, assignee_name, progress, progress_note, updated_at)
         VALUES (?, ?, ?, ?, 0, '', ?)`
      ).bind(id, tenantId, a.username, a.display_name, now)
    );
  }

  await env.DB.batch(stmts);

  // Gửi thông báo Web Push ngay về máy các nhân viên được chỉ định
  const creatorUname = String(auth.user.username || '').trim().toLowerCase();
  const creatorName = String(auth.user.display_name || auth.user.username || 'Quản lý');
  const notifyTargets = assignees.map((a) => a.username).filter((u) => u && u !== creatorUname);
  if (notifyTargets.length) {
    const priPrefix = priority === 'urgent' ? '🔥 [KHẨN] ' : priority === 'high' ? '⚡ ' : '📋 ';
    const scopeLabel = scope === 'week' ? `Tuần ${periodKey}` : `Ngày ${periodKey}`;
    const pushPromise = notifyTaskUsers(env, tenantId, notifyTargets, {
      title: `${priPrefix}Bạn có việc mới được giao`,
      body: `${title} (${scopeLabel}) — Giao bởi ${creatorName}`,
      url: '/#tasks',
      tag: `task-new-${id}`,
    });
    if (typeof context.waitUntil === 'function') context.waitUntil(pushPromise);
    else await pushPromise;
  }

  return jsonResponse({ ok: true, id }, 201);
}
