const version = 'nb4-COMMIT';
const base = ['/ministry.js','/', '/flutter_bootstrap.js','/main.dart.js','/manifest.json','/assets/AssetManifest.bin.json','/assets/FontManifest.json','/assets/fonts/MaterialIcons-Regular.otf','/assets/assets/branding/cover.png','/assets/assets/branding/nb4_worship.png','/assets/assets/fonts/roboto-regular.ttf','/assets/assets/fonts/roboto-bold.ttf'];
self.addEventListener('install', event => event.waitUntil(self.skipWaiting()));
self.addEventListener('activate', event => event.waitUntil(self.clients.claim()));
// Populate offline resources only after the first frame. Never navigate a client.
self.addEventListener('message', event => {
  if(event.data?.type !== 'ready') return;
  event.waitUntil((async()=>{
    const cache=await caches.open(version);
    const dir=event.data.chromium?'/canvaskit/chromium/':'/canvaskit/';
    const paths=[...base,dir+'canvaskit.js',dir+'canvaskit.wasm'];
    const missing=[];
    for (const path of paths) if(!await cache.match(path)) missing.push(path);
    if(missing.length) await cache.addAll(missing.map(p=>new Request(p,{cache:'force-cache'})));
    for(const key of await caches.keys()) if(key.startsWith('nb4-')&&key!==version) await caches.delete(key);
  })());
});
self.addEventListener('fetch', event => {
  const req=event.request, url=new URL(req.url);
  if(req.method!=='GET'||url.origin!==location.origin||req.headers.has('range'))return;
  if(!base.includes(url.pathname)&&!url.pathname.startsWith('/canvaskit/'))return;
  event.respondWith((async()=>{
    const cache=await caches.open(version);
    const cached=await cache.match(req,{ignoreSearch:true});
    if(cached) return cached;
    try {
      const res=await fetch(req);
      if(res.ok && res.status===200 && (url.pathname==='/'||!res.headers.get('content-type')?.includes('text/html'))) {
        try {await cache.put(req,res.clone());} catch(_) {}
      }
      return res;
    } catch(e) {
      const fallback=await caches.match(req,{ignoreSearch:true});
      if(fallback)return fallback;
      throw e;
    }
  })());
});

self.addEventListener('push',event=>{
 const {id,title,body}=event.data.json();
 event.waitUntil(self.registration.showNotification(title,{body,tag:id,icon:'/icons/Icon-192.png',vibrate:[200,100,200]}));
});
self.addEventListener('notificationclick',event=>{
 event.notification.close();
 event.waitUntil(self.clients.openWindow('/'));
});
