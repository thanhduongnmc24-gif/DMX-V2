import { requireManagerOrAdmin } from '../../_lib/auth.js';

const ALLOWED_IMAGE_HOSTS = new Set([
  'lh3.googleusercontent.com',
  'lh4.googleusercontent.com',
  'lh5.googleusercontent.com',
  'lh6.googleusercontent.com',
  'streetviewpixels-pa.googleapis.com',
  'geo0.ggpht.com',
  'geo1.ggpht.com',
  'geo2.ggpht.com',
  'geo3.ggpht.com',
  'upload.wikimedia.org',
  'th.bing.com',
  'tse1.mm.bing.net',
  'tse2.mm.bing.net',
  'tse3.mm.bing.net',
  'tse4.mm.bing.net',
]);

const ALLOWED_RASTER_MIMES = new Set([
  'image/jpeg',
  'image/jpg',
  'image/png',
  'image/webp',
  'image/gif',
  'image/avif',
]);

async function fetchAllowedImageWithRedirects(initialUrl, signal) {
  let currentUrl = initialUrl;
  for (let hop = 0; hop < 4; hop++) {
    const res = await fetch(currentUrl, {
      redirect: 'manual',
      headers: {
        'User-Agent': 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1',
        Accept: 'image/avif,image/webp,image/png,image/jpeg,image/gif',
      },
      signal,
    });
    if (res.status >= 300 && res.status < 400) {
      const loc = res.headers.get('Location');
      if (!loc) return null;
      let next;
      try {
        next = new URL(loc, currentUrl);
      } catch {
        return null;
      }
      if (next.protocol !== 'https:' || !ALLOWED_IMAGE_HOSTS.has(next.hostname.toLowerCase())) {
        return null;
      }
      currentUrl = next.toString();
      continue;
    }
    return res;
  }
  return null;
}

/**
 * GET /api/map/img-proxy?u=<encoded_url>
 * - Proxy ảnh địa điểm thực tế từ danh sách tên miền cho phép (chống SSRF, SVG XSS & chống chặn hotlink trên iOS Safari).
 */
export async function onRequestGet(context) {
  const { request, env } = context;
  const auth = await requireManagerOrAdmin(request, env);
  if (auth.error) return auth.error;

  const reqUrl = new URL(request.url);
  const raw = (reqUrl.searchParams.get('u') || '').trim();
  if (!raw || raw.length > 1000) {
    return new Response('Invalid URL', { status: 400 });
  }

  let parsed;
  try {
    parsed = new URL(raw);
  } catch {
    return new Response('Invalid URL', { status: 400 });
  }

  if (parsed.protocol !== 'https:' || !ALLOWED_IMAGE_HOSTS.has(parsed.hostname.toLowerCase())) {
    return new Response('Host not allowed', { status: 403 });
  }

  try {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 6000);
    const upstream = await fetchAllowedImageWithRedirects(parsed.toString(), controller.signal);
    clearTimeout(timer);

    if (!upstream) {
      return new Response('Redirect host not allowed', { status: 403 });
    }
    if (!upstream.ok) {
      return new Response('Image unavailable', { status: upstream.status });
    }
    const rawCt = String(upstream.headers.get('Content-Type') || '').split(';')[0].trim().toLowerCase();
    if (!ALLOWED_RASTER_MIMES.has(rawCt)) {
      return new Response('Not an allowed raster image', { status: 415 });
    }

    const buf = await upstream.arrayBuffer();
    if (!buf || buf.byteLength < 1000 || buf.byteLength > 8 * 1024 * 1024) {
      return new Response('Invalid image size', { status: 404 });
    }

    const headers = new Headers();
    headers.set('Content-Type', rawCt === 'image/jpg' ? 'image/jpeg' : rawCt);
    headers.set('X-Content-Type-Options', 'nosniff');
    headers.set('Content-Security-Policy', "default-src 'none'; sandbox");
    headers.set('Cache-Control', 'private, max-age=86400');
    return new Response(buf, { status: 200, headers });
  } catch {
    return new Response('Image fetch failed', { status: 502 });
  }
}
