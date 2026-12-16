// Service Worker for YAYTM Web Client
// Handles offline caching + background playback notifications

const CACHE_NAME = "yaytm-v1";
const STATIC_ASSETS = ["./", "./index.html", "./style.css", "./app.js", "./manifest.json", "./icon.svg"];

self.addEventListener("install", (event) => {
  event.waitUntil(caches.open(CACHE_NAME).then(cache => cache.addAll(STATIC_ASSETS)));
  self.skipWaiting();
});

self.addEventListener("activate", (event) => {
  event.waitUntil(caches.keys().then(keys => Promise.all(keys.filter(k => k !== CACHE_NAME).map(k => caches.delete(k)))));
  self.clients.claim();
});

self.addEventListener("fetch", (event) => {
  const url = new URL(event.request.url);
  // Network-first for API calls, cache-first for static assets
  if (url.hostname === "music.youtube.com" || url.pathname.startsWith("/youtubei/")) {
    event.respondWith(fetch(event.request).catch(() => caches.match(event.request)));
  } else {
    event.respondWith(caches.match(event.request).then(cached => cached || fetch(event.request)));
  }
});

// Background playback: keep audio playing when app is backgrounded
self.addEventListener("message", (event) => {
  if (event.data === "play") {
    self.clients.matchAll().then(clients => clients.forEach(c => c.postMessage({ type: "play" })));
  }
  if (event.data === "pause") {
    self.clients.matchAll().then(clients => clients.forEach(c => c.postMessage({ type: "pause" })));
  }
});
