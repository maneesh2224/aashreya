/* Gold Loan Manager service worker.
   It only lets the phone install the website as an app and open it when the internet is down.
   Loan data never passes through here: it is read from and written to OneDrive by the page itself,
   and requests to Microsoft or any other site are not touched.
   Files from this website are always fetched fresh first (so a new index.html shows at once);
   the saved copy is used only when the network fails. */
const CACHE = 'glm-shell-v2';
const SHELL = ['./', 'manifest.webmanifest', 'icons/icon-192.png', 'icons/icon-512.png', 'icons/maskable-512.png', 'icons/apple-touch-icon.png'];

self.addEventListener('install', e => {
  e.waitUntil(caches.open(CACHE).then(c => c.addAll(SHELL)).catch(() => {}).then(() => self.skipWaiting()));
});
self.addEventListener('activate', e => {
  e.waitUntil(caches.keys().then(ks => Promise.all(ks.filter(k => k.startsWith('glm-') && k !== CACHE).map(k => caches.delete(k)))).then(() => self.clients.claim()));
});
self.addEventListener('fetch', e => {
  const req = e.request, url = new URL(req.url);
  if (req.method !== 'GET' || url.origin !== self.location.origin) return;   // OneDrive, Microsoft sign-in, WhatsApp: straight to the network
  if (url.pathname.endsWith('/gold-rate.json')) return;                       // the app handles a missing rate itself
  const root = new URL('./', self.registration.scope).pathname;
  const page = req.mode === 'navigate' && (url.pathname === root || url.pathname === root + 'index.html');   // the staff app only; /my/ (customer app) is left alone
  const shell = !page && !url.search && SHELL.some(p => new URL(p, self.registration.scope).pathname === url.pathname);
  if (!page && !shell) return;                                                 // anything else (the update check, photos): network only
  e.respondWith((async () => {
    try {
      const res = await fetch(req);
      if (res.ok) {
        const c = await caches.open(CACHE);
        await c.put(page ? new URL('./', self.registration.scope).href : req, res.clone());   // keep one copy of the page, whatever ?code= or ?v= it was opened with
      }
      return res;
    } catch (err) {
      const c = await caches.open(CACHE);
      const hit = await c.match(page ? new URL('./', self.registration.scope).href : req);
      if (hit) return hit;
      throw err;
    }
  })());
});
