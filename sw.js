// Offline support. The build (see vite.config.ts) writes every file of the deployment
// into BUILD, and installing the worker caches all of them, so one visit is enough to
// work offline. After that the app opens from the cache, online or not, without waiting
// on the network. A new deploy installs in the background and shows up on the next open;
// a page that's already open keeps running its build and is never reloaded.
//
// Production and every PR preview share one origin (previews live under
// pr-preview/pr-N/), so each deployment's worker keeps its own caches, named after its
// scope, and the production worker leaves preview pages alone.
const BUILD = {"version":"e231f83c00cd","files":["assets/groan-processor-DkdZ1_vK.js","assets/index-BZQ0QEEy.css","assets/index-D0WU3OQR.js","icons/apple-touch-icon.png","icons/icon-192.png","icons/icon-512.png","icons/icon-maskable-512.png","icons/icon.svg","index.html","manifest.webmanifest"]};
const SCOPE = self.registration.scope;
const CACHE = `groan-tubes ${BUILD.version} ${SCOPE}`;
const ROOT = new URL(SCOPE).pathname;
const INDEX = new URL("index.html", SCOPE);
const PREVIEWS = new URL("pr-preview/", SCOPE).pathname;

self.addEventListener("install", (event) => {
  event.waitUntil(
    (async () => {
      const cache = await caches.open(CACHE);
      try {
        // Skip the HTTP cache, or a stale index.html could be stored with new assets.
        await cache.addAll(BUILD.files.map((f) => new Request(f, { cache: "reload" })));
      } catch (err) {
        // A half-downloaded build must never be served. The old worker stays in charge.
        await caches.delete(CACHE);
        throw err;
      }
      await self.skipWaiting();
    })(),
  );
});

self.addEventListener("activate", (event) => {
  event.waitUntil(
    (async () => {
      // Only this deployment's caches, plus the pre-v5 unscoped ones; never another
      // deployment's. Keys come back oldest first.
      const keys = (await caches.keys()).filter((k) => k.endsWith(` ${SCOPE}`) || !k.includes(" "));
      const older = keys.filter((k) => k !== CACHE);
      // Keep the build before this one: a page still running it loads the audio worklet
      // again every time it starts audio.
      const previous = older.filter((k) => k.endsWith(` ${SCOPE}`)).pop();
      await Promise.all(older.filter((k) => k !== previous).map((k) => caches.delete(k)));
      await self.clients.claim();
    })(),
  );
});

/** This build's copy first, then an older build's, for a page that's still running one. */
async function cached(key) {
  return (await (await caches.open(CACHE)).match(key)) ?? (await caches.match(key));
}

self.addEventListener("fetch", (event) => {
  const req = event.request;
  const url = new URL(req.url);
  if (req.method !== "GET" || url.origin !== self.location.origin) return;
  // A preview has its own worker; don't let production cache or serve it.
  if (url.pathname.startsWith(PREVIEWS)) return;

  const page = req.mode === "navigate" && (url.pathname === ROOT || url.pathname === INDEX.pathname);
  event.respondWith(cached(page ? INDEX.href : req).then((res) => res ?? fetch(req)));
});
