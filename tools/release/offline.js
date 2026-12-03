const cachePrefix = "redline:" + self.registration.scope + ":";
const cacheName = cachePrefix + BUILD_ID;
const entryPage = new URL("index.html", self.registration.scope).href;
const assets = new Set(BUILD_FILES.map(file => new URL(file, self.registration.scope).href));

self.addEventListener("install", event => {
  event.waitUntil((async () => {
    const cache = await caches.open(cacheName);
    await cache.addAll([...assets].map(url => new Request(url, { cache: "reload" })));
  })());
});

self.addEventListener("activate", event => {
  event.waitUntil((async () => {
    const names = await caches.keys();
    await Promise.all(names.filter(name => name.startsWith(cachePrefix) && name !== cacheName)
      .map(name => caches.delete(name)));
    await self.clients.claim();
  })());
});

self.addEventListener("fetch", event => {
  const { request } = event;
  if (request.method !== "GET") return;
  const url = new URL(request.url);
  if (request.mode === "navigate" && (url.origin + url.pathname === self.registration.scope ||
      url.origin + url.pathname === entryPage)) {
    event.respondWith(caches.open(cacheName).then(async cache =>
      (await cache.match(entryPage)) || fetch(request)));
  } else if (assets.has(url.href)) {
    event.respondWith(caches.open(cacheName).then(async cache =>
      (await cache.match(request)) || fetch(request)));
  }
});
