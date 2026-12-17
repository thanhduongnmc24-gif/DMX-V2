import {
  buildClearSessionCookie,
  bumpTokenVersion,
  getSessionUser,
  isSuperAdminUser,
  jsonResponse,
} from '../../_lib/auth.js';

export async function onRequestPost(context) {
  const { request, env } = context;
  try {
    const user = await getSessionUser(request, env);
    // Thu hồi ngay JWT trên mọi thiết bị cho Admin / Nhân viên; với Khách (PG) hoặc Super Admin thì chỉ xóa phiên trên trình duyệt này
    if (user?.id && user.role !== 'guest' && user.role !== 'pg_manager' && !isSuperAdminUser(user)) {
      await bumpTokenVersion(env, user.id);
    }
  } catch {
    // Vẫn luôn xóa cookie phía trình duyệt
  }

  return jsonResponse(
    { ok: true },
    200,
    { 'Set-Cookie': buildClearSessionCookie(request) }
  );
}
