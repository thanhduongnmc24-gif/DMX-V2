import { jsonResponse, requireAuth } from '../../_lib/auth.js';
import { scanSingleImageWithGemini } from '../../_lib/dmx-hub.js';

export async function onRequestPost(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  const body = await request.json().catch(() => null);
  if (!body || typeof body !== 'object') {
    return jsonResponse({ error: 'Yêu cầu quét ảnh không hợp lệ.' }, 400);
  }

  const res = await scanSingleImageWithGemini(env, auth.user, body);
  if (res.error) return res.error;
  return jsonResponse(res.data, 200);
}
