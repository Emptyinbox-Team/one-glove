// ponytail: cache-first for the shell only; data is always live.
const C='og-v1', SHELL=['./','./index.html','./app.js','./styles.css','./config.js','./demo-data.js','./manifest.json','./icon.svg'];
self.addEventListener('install',e=>e.waitUntil(caches.open(C).then(c=>c.addAll(SHELL)).then(()=>self.skipWaiting())));
self.addEventListener('activate',e=>e.waitUntil(self.clients.claim()));
self.addEventListener('fetch',e=>{const u=new URL(e.request.url);if(u.origin===location.origin&&SHELL.some(p=>u.pathname.endsWith(p.replace('./','/'))))e.respondWith(caches.match(e.request).then(r=>r||fetch(e.request)));});
