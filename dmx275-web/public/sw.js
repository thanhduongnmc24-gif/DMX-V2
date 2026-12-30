const CACHE_NAME = 'dmx275-pwa-v150-tasks-compact';
const APP_SHELL = [
  '/',
  '/index.html',
  '/styles.css',
  '/login-fx.css',
  '/vendor/leaflet.css',
  '/vendor/leaflet.js',
  '/vendor/JsBarcode.code128.min.js',
  '/vendor/xlsx.full.min.js',
  '/vendor/jsQR.min.js',
  '/dmx-hub-core.js',
  '/app.js',
  '/province-vtb.js',
  '/dmx-hub-ui.js',
  '/portal-ops.js',
  '/area-map.js',
  '/order-processing.js',
  '/sticker-mwg-frames.js',
  '/sticker-service-tab.js',
  '/sticker-tet-tab.js',
  '/sticker-studio.js',
  '/assets/mwg-stickers/decor-tet-1.png',
  '/assets/mwg-stickers/decor-tet-a8-phukien.jpg',
  '/quotation.js',
  '/contract-data.js',
  '/contract.js',
  '/display-check.js',
  '/tet-media.js',
  '/tasks.js',
  '/login-fx.js',
  '/assets/logo-dmx.png',
  '/assets/logo-tgdd.jpg',
  '/manifest.json',
  '/favicon.ico',
  '/favicon-32x32.png',
  '/favicon-16x16.png',
  '/apple-touch-icon.png',
  '/icon-192.png',
  '/icon-512.png',
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME).then((cache) => cache.addAll(APP_SHELL)).catch(() => {})
  );
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys().then((keys) =>
      Promise.all(keys.filter((k) => k !== CACHE_NAME).map((k) => caches.delete(k)))
    )
  );
  self.clients.claim();
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  const url = new URL(req.url);

  if (req.method !== 'GET' || url.origin !== self.location.origin || url.pathname.startsWith('/api/')) {
    return;
  }

  event.respondWith(
    fetch(req)
      .then((res) => {
        if (res && res.status === 200 && res.type === 'basic') {
          const clone = res.clone();
          caches.open(CACHE_NAME).then((cache) => cache.put(req, clone));
        }
        return res;
      })
      .catch(() => caches.match(req).then((cached) => cached || caches.match('/index.html')))
  );
});

// Nhận thông báo đẩy Web Push và hiển thị lên màn hình khóa điện thoại
self.addEventListener('push', (event) => {
  let data = {
    title: 'Thông báo mới trên DMX275',
    body: 'Bấm để xem chi tiết.',
    url: '/',
  };

  if (event.data) {
    try {
      const parsed = event.data.json();
      data = { ...data, ...parsed };
    } catch {
      data.body = event.data.text() || data.body;
    }
  }

  event.waitUntil(
    self.registration.showNotification(data.title, {
      body: data.body,
      icon: '/icon-192.png',
      badge: '/icon-192.png',
      tag: data.tag || (data.postId ? `post-${data.postId}` : 'dmx275-post'),
      renotify: true,
      data: { url: data.url || '/' },
    })
  );
});

// Bấm vào thông báo -> mở thẳng đúng màn hình trong app PWA
self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const targetUrl = (event.notification.data && event.notification.data.url) || '/';

  event.waitUntil(
    self.clients.matchAll({ type: 'window', includeUncontrolled: true }).then((clientsArr) => {
      for (const client of clientsArr) {
        if (client.url.startsWith(self.location.origin) && 'focus' in client) {
          client.navigate(targetUrl).catch(() => {});
          return client.focus();
        }
      }
      if (self.clients.openWindow) {
        return self.clients.openWindow(targetUrl);
      }
    })
  );
});
