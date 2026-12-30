import { jsonResponse, requireAuth } from '../../_lib/auth.js';
import { ensureTasksSchema, notifyTaskUsers, resolveTasksAccess } from '../../_lib/tasks.js';
import { getUserTenantId } from '../../_lib/tenant.js';

export async function onRequestPost(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  const access = await resolveTasksAccess(env, auth.user);
  if (!access.canAccess) {
    return jsonResponse({ error: 'Bạn chưa được cấp quyền cập nhật tiến độ công việc.' }, 403);
  }

  const body = await request.json().catch(() => null);
  const taskId = String(body?.task_id || '').trim();
  if (!taskId) return jsonResponse({ error: 'Thiếu mã công việc.' }, 400);

  const progress = Math.max(0, Math.min(100, Math.round(Number(body?.progress ?? 0))));
  const progressNote = String(body?.progress_note || '').trim().slice(0, 500);

  await ensureTasksSchema(env);
  const tenantId = getUserTenantId(auth.user).toLowerCase();
  const currentUname = String(auth.user.username || '').trim().toLowerCase();
  const targetAssignee = access.canManageTasks && body?.assignee_username
    ? String(body.assignee_username).trim().toLowerCase()
    : currentUname;

  const row = await env.DB.prepare(
    `SELECT a.task_id, a.assignee_username, a.assignee_name, a.progress AS prev_progress,
            t.title AS task_title, t.created_by AS task_creator
     FROM task_assignments a
     INNER JOIN task_items t ON t.id = a.task_id
     WHERE a.task_id = ? AND LOWER(a.tenant_id) = ? AND LOWER(a.assignee_username) = ?
     LIMIT 1`
  )
    .bind(taskId, tenantId, targetAssignee)
    .first();

  if (!row) {
    return jsonResponse({ error: 'Bạn không được chỉ định thực hiện công việc này.' }, 403);
  }

  const now = Date.now();
  await env.DB.batch([
    env.DB.prepare(
      `UPDATE task_assignments
       SET progress = ?, progress_note = ?, updated_at = ?
       WHERE task_id = ? AND LOWER(tenant_id) = ? AND LOWER(assignee_username) = ?`
    ).bind(progress, progressNote, now, taskId, tenantId, targetAssignee),
    env.DB.prepare('UPDATE task_items SET updated_at = ? WHERE id = ? AND LOWER(tenant_id) = ?').bind(now, taskId, tenantId),
  ]);

  // Khi nhân viên xác nhận hoàn thành 100% -> gửi thông báo ngay về máy người giao việc
  const prevProgress = Number(row.prev_progress || 0);
  const creatorUname = String(row.task_creator || '').trim().toLowerCase();
  if (progress >= 100 && prevProgress < 100 && creatorUname && creatorUname !== currentUname) {
    const actorName = String(row.assignee_name || auth.user.display_name || targetAssignee);
    const pushPromise = notifyTaskUsers(env, tenantId, [creatorUname], {
      title: '✅ Công việc đã hoàn thành 100%',
      body: `${actorName} đã hoàn thành: "${row.task_title || ''}"${progressNote ? ` — ${progressNote}` : ''}`,
      url: '/#tasks',
      tag: `task-done-${taskId}-${targetAssignee}`,
    });
    if (typeof context.waitUntil === 'function') context.waitUntil(pushPromise);
    else await pushPromise;
  }

  return jsonResponse({
    ok: true,
    task_id: taskId,
    assignee_username: targetAssignee,
    progress,
    progress_note: progressNote,
    updated_at: now,
  });
}
