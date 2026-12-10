import { jsonResponse, requireAdmin } from '../../_lib/auth.js';
import {
  getOrderHandlerIds,
  listEligibleStaffUsers,
  saveOrderHandlerIds,
} from '../../_lib/orders.js';
import { getUserTenantId } from '../../_lib/tenant.js';

export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireAdmin(request, env);
  if (auth.error) return auth.error;

  const tenantId = getUserTenantId(auth.user);
  const [staff, handlerIds] = await Promise.all([
    listEligibleStaffUsers(env, tenantId),
    getOrderHandlerIds(env, tenantId),
  ]);

  return jsonResponse({
    staff,
    handler_ids: handlerIds,
  });
}

export async function onRequestPut(context) {
  const { request, env } = context;
  const auth = await requireAdmin(request, env);
  if (auth.error) return auth.error;

  const tenantId = getUserTenantId(auth.user);
  const body = await request.json().catch(() => null);
  if (!body || !Array.isArray(body.handler_ids)) {
    return jsonResponse({ error: 'Danh sách người xử lý không hợp lệ.' }, 400);
  }

  const saved = await saveOrderHandlerIds(env, body.handler_ids, tenantId);
  return jsonResponse({
    ok: true,
    ...saved,
  });
}
