import { requireManagerOrAdmin } from '../../_lib/auth.js';
import { getGooglePlacesApiKey } from '../../_lib/area-map.js';
import { getUserTenantId } from '../../_lib/tenant.js';

/**
 * GET /api/map/place-photo?ref=<google_photo_reference>
 * - Proxy bảo mật ảnh Google Places để không lộ API Key ra trình duyệt.
 */
export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireManagerOrAdmin(request, env);
  if (auth.error) return auth.error;

  const url = new URL(request.url);
  const ref = (url.searchParams.get('ref') || '').trim().slice(0, 500);
  if (!ref) {
    return new Response('Missing photo reference', { status: 400 });
  }

  const tenantId = getUserTenantId(auth.user);
  const googleKey = await getGooglePlacesApiKey(env, tenantId).catch(() => '');
  if (!googleKey) {
    return new Response('Google API key not configured', { status: 404 });
  }

  const ALLOWED_MIMES = new Set(['image/jpeg', 'image/jpg', 'image/png', 'image/webp', 'image/gif', 'image/avif']);
  const isGooglePhotoHost = (host) => {
    const h = String(host || '').toLowerCase();
    return h === 'maps.googleapis.com' || h.endsWith('.googleusercontent.com') || h.endsWith('.ggpht.com') || h === 'streetviewpixels-pa.googleapis.com';
  };

  const targetUrl = `https://maps.googleapis.com/maps/api/place/photo?maxwidth=480&photo_reference=${encodeURIComponent(ref)}&key=${encodeURIComponent(googleKey)}`;
  try {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 8000);
    let currentUrl = targetUrl;
    let upstream = null;
    for (let hop = 0; hop < 4; hop++) {
      const res = await fetch(currentUrl, { redirect: 'manual', signal: controller.signal });
      if (res.status >= 300 && res.status < 400) {
        const loc = res.headers.get('Location');
        if (!loc) break;
        const next = new URL(loc, currentUrl);
        if (next.protocol !== 'https:' || !isGooglePhotoHost(next.hostname)) {
          clearTimeout(timer);
          return new Response('Redirect host not allowed', { status: 403 });
        }
        currentUrl = next.toString();
        continue;
      }
      upstream = res;
      break;
    }
    clearTimeout(timer);
    if (!upstream || !upstream.ok) {
      return new Response('Photo unavailable', { status: upstream?.status || 502 });
    }
    const rawCt = String(upstream.headers.get('Content-Type') || 'image/jpeg').split(';')[0].trim().toLowerCase();
    if (!ALLOWED_MIMES.has(rawCt)) {
      return new Response('Not an allowed raster image', { status: 415 });
    }
    const headers = new Headers();
    headers.set('Content-Type', rawCt === 'image/jpg' ? 'image/jpeg' : rawCt);
    headers.set('X-Content-Type-Options', 'nosniff');
    headers.set('Content-Security-Policy', "default-src 'none'; sandbox");
    headers.set('Cache-Control', 'private, max-age=86400');
    return new Response(upstream.body, { status: 200, headers });
  } catch {
    return new Response('Photo fetch failed', { status: 502 });
  }
}
