// Bump this with each web release so an old shell cannot serve new Dart assets.
const cacheName = 'tentbook-app-shell-v2';
const shell = [
  './',
  './index.html',
  './flutter_bootstrap.js',
  './flutter.js',
  './main.dart.js',
  './sqlite3.wasm',
  './drift_worker.dart.js',
  './canvaskit/canvaskit.js',
  './canvaskit/canvaskit.wasm',
  './assets/AssetManifest.bin',
  './assets/FontManifest.json',
  './assets/assets/fonts/NotoSansDevanagari.ttf',
  './assets/assets/fonts/Inter-Regular.ttf',
  './assets/assets/fonts/Inter-Medium.ttf',
  './assets/assets/fonts/Inter-SemiBold.ttf',
  './assets/assets/fonts/Inter-Bold.ttf',
  './assets/assets/fonts/Inter-ExtraBold.ttf',
  './assets/fonts/MaterialIcons-Regular.otf',
];

self.addEventListener('install', (event) => {
  event.waitUntil((async () => {
    const cache = await caches.open(cacheName);
    // Keep the previous worker and cache if any required release asset is absent.
    await cache.addAll(shell.map((path) => new Request(path, { cache: 'reload' })));
    await self.skipWaiting();
  })());
});

self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    const names = await caches.keys();
    await Promise.all(names.filter((name) =>
      name.startsWith('tentbook-app-shell-') && name !== cacheName,
    ).map((name) => caches.delete(name)));
    await self.clients.claim();
  })());
});

self.addEventListener('fetch', (event) => {
  const request = event.request;
  const url = new URL(request.url);
  const scopePath = new URL(self.registration.scope).pathname;
  const relativePath = url.pathname.startsWith(scopePath)
    ? url.pathname.slice(scopePath.length) : null;
  const isAppAsset = relativePath === '' || relativePath === 'index.html' ||
    relativePath === 'flutter_bootstrap.js' || relativePath === 'flutter.js' ||
    relativePath === 'main.dart.js' || relativePath === 'sqlite3.wasm' ||
    relativePath === 'drift_worker.dart.js' || relativePath === 'manifest.json' ||
    relativePath === 'favicon.png' || relativePath?.startsWith('assets/') ||
    relativePath?.startsWith('canvaskit/') || relativePath?.startsWith('icons/');
  if (request.method !== 'GET' || url.origin !== self.location.origin ||
      !isAppAsset || request.headers.has('authorization')) return;
  event.respondWith((async () => {
    const cache = await caches.open(cacheName);
    try {
      const response = await fetch(request);
      if (response.ok) {
        event.waitUntil(cache.put(request, response.clone()));
      }
      return response;
    } catch (_) {
      const cached = await cache.match(request, { ignoreSearch: true });
      if (cached) return cached;
      if (request.mode === 'navigate') {
        const page = await cache.match('./index.html');
        if (page) return page;
      }
      return Response.error();
    }
  })());
});
