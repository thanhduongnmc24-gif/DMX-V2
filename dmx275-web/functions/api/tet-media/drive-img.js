import { requireAuth } from '../../_lib/auth.js';
import { isValidDriveId, resolveTetMediaAccess } from '../../_lib/tet-media.js';

const ALLOWED_SIZES = new Set(['w400', 'w600', 'w800', 'w1200', 'w1600']);
const ALLOWED_RASTER_MIMES = new Set([
  'image/jpeg',
  'image/jpg',
  'image/png',
  'image/webp',
  'image/gif',
  'image/avif',
]);

function isAllowedGoogleDriveImageHost(host) {
  const h = String(host || '').toLowerCase();
  return (
    h === 'drive.google.com' ||
    h.endsWith('.googleusercontent.com') ||
    h.endsWith('.ggpht.com') ||
    h.endsWith('.google.com')
  );
}

export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireAuth(request, env);
  if (auth.error) return auth.error;

  const access = await resolveTetMediaAccess(env, auth.user);
  if (!access.canAccess) {
    return new Response('Forbidden', { status: 403 });
  }

  const url = new URL(request.url);
  const fileId = String(url.searchParams.get('id') || '').trim();
  const rawSz = String(url.searchParams.get('sz') || 'w800').trim().toLowerCase();
  const sz = ALLOWED_SIZES.has(rawSz) ? rawSz : 'w800';

  if (!isValidDriveId(fileId)) {
    return new Response('Invalid file ID', { status: 400 });
  }

  let currentUrl = `https://drive.google.com/thumbnail?id=${encodeURIComponent(fileId)}&sz=${encodeURIComponent(sz)}`;
  try {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 10000);
    let upstream = null;

    for (let hop = 0; hop < 5; hop++) {
      const res = await fetch(currentUrl, {
        redirect: 'manual',
        headers: {
          'User-Agent': 'Mozilla/5.0 (compatible; DMX275-Hub/1.0)',
          Accept: 'image/avif,image/webp,image/png,image/jpeg,image/gif',
        },
        signal: controller.signal,
      });
      if (res.status >= 300 && res.status < 400) {
        const loc = res.headers.get('Location');
        if (!loc) break;
        const next = new URL(loc, currentUrl);
        if (next.protocol !== 'https:' || !isAllowedGoogleDriveImageHost(next.hostname)) {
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
      return new Response('Image unavailable', { status: upstream?.status || 502 });
    }

    const rawCt = String(upstream.headers.get('Content-Type') || '').split(';')[0].trim().toLowerCase();
    if (!ALLOWED_RASTER_MIMES.has(rawCt)) {
      return new Response('Not an allowed raster image', { status: 415 });
    }

    const headers = new Headers();
    headers.set('Content-Type', rawCt === 'image/jpg' ? 'image/jpeg' : rawCt);
    headers.set('X-Content-Type-Options', 'nosniff');
    headers.set('Content-Security-Policy', "default-src 'none'; sandbox");
    headers.set('Cache-Control', 'private, max-age=1800');
    return new Response(upstream.body, { status: 200, headers });
  } catch {
    return new Response('Image fetch failed', { status: 502 });
  }
}
