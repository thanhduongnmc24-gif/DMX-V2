import {
  SUPER_ADMIN_USERNAME,
  buildSessionCookie,
  ensureSuperAdminRow,
  ensureWorkspaceOwnerRow,
  formatPublicUser,
  isSuperAdminUsername,
  jsonResponse,
  signJwt,
  verifyJwt,
} from '../../_lib/auth.js';
import { DEFAULT_TENANT_ID, normalizeTenantId, parseOptionalTenantId } from '../../_lib/tenant.js';

/**
 * POST /api/auth/sso
 * Cho phép tài khoản siêu cấp `duongnt` mở thẳng Web 275 từ App DMX-V2 vào ngay mà không cần gõ lại mật khẩu.
 */
export async function onRequestPost(context) {
  const { request, env } = context;
  const syncSecret = String(env.DMX_SYNC_SECRET || '').trim();
  if (!syncSecret || syncSecret.length < 12) {
    return jsonResponse({ error: 'Cổng Web chưa cấu hình khóa đồng bộ SSO.' }, 503);
  }

  const body = await request.json().catch(() => null);
  const ssoToken = String(body?.token || '').trim();
  const requestedTenant = parseOptionalTenantId(body?.tenant_id ?? body?.workspace ?? '');
  if (!ssoToken) {
    return jsonResponse({ error: 'Thiếu mã phiên truy cập nhanh.' }, 400);
  }

  let payload = null;
  try {
    payload = await verifyJwt(ssoToken, syncSecret);
  } catch {
    payload = null;
  }

  const subUser = parseOptionalTenantId(payload?.sub);
  if (!payload || payload.typ !== 'dmx275_sso' || !subUser) {
    return jsonResponse({ error: 'Phiên truy cập nhanh không hợp lệ hoặc đã hết hạn.' }, 401);
  }

  if (isSuperAdminUsername(subUser)) {
    const superRow = await ensureSuperAdminRow(env, { updatePassword: false });
    const targetTenant = requestedTenant || parseOptionalTenantId(payload.tid) || DEFAULT_TENANT_ID;
    const publicUser = formatPublicUser(superRow, normalizeTenantId(targetTenant, DEFAULT_TENANT_ID));
    const sessionToken = await signJwt(
      {
        sub: publicUser.id,
        tid: publicUser.tenant_id,
        role: 'admin',
        sa: 1,
        tv: Number(superRow?.token_version ?? 1),
      },
      env.JWT_SECRET
    );
    return jsonResponse(
      { ok: true, user: publicUser, username: SUPER_ADMIN_USERNAME },
      200,
      { 'Set-Cookie': buildSessionCookie(sessionToken, request) }
    );
  }

  const ownerTenant = normalizeTenantId(parseOptionalTenantId(payload.tid) || subUser, DEFAULT_TENANT_ID);
  if (requestedTenant && requestedTenant !== ownerTenant) {
    return jsonResponse({ error: 'Mã SSO không khớp với cụm Web yêu cầu.' }, 403);
  }
  const ownerRow = await ensureWorkspaceOwnerRow(env, {
    tenantId: ownerTenant,
    username: subUser,
    updatePassword: false,
  });
  const publicUser = formatPublicUser(ownerRow);
  const sessionToken = await signJwt(
    {
      sub: publicUser.id,
      tid: publicUser.tenant_id,
      role: 'admin',
      tv: Number(ownerRow?.token_version ?? 1),
    },
    env.JWT_SECRET
  );
  return jsonResponse(
    { ok: true, user: publicUser, username: subUser },
    200,
    { 'Set-Cookie': buildSessionCookie(sessionToken, request) }
  );
}
