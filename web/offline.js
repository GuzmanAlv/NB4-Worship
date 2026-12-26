const version = 'nb4-COMMIT';
self.addEventListener('install', e => e.waitUntil((async () => {
 const cache = await caches.open(version);
 await cache.addAll(['./','./index.html','./flutter_bootstrap.js','./main.dart.js','./manifest.json','./assets/AssetManifest.bin.json','./assets/FontManifest.json','./assets/fonts/MaterialIcons-Regular.otf','./assets/assets/branding/cover.png','./assets/assets/branding/nb4_worship.png','./assets/assets/audio/880.wav','./assets/assets/audio/1320.wav','./canvaskit/chromium/canvaskit.js','./canvaskit/chromium/canvaskit.wasm','./canvaskit/canvaskit.js','./canvaskit/canvaskit.wasm']);
 await self.skipWaiting();
})()));
self.addEventListener('activate', e=>e.waitUntil((async()=>{
 for (const key of await caches.keys()) if(key.startsWith('nb4-')&&key!==version) await caches.delete(key);
 await clients.claim();
})()));
self.addEventListener('fetch', e=>{
 const u=new URL(e.request.url);
 if(e.request.method!=='GET'||u.origin!==location.origin||e.request.headers.has('range'))return;
 e.respondWith((async()=>{
  const cache=await caches.open(version);
  const hit=await cache.match(e.request,{ignoreSearch:true});
  if(hit) return hit;
  const res=await fetch(e.request);
  if(res.ok&&res.status===200)await cache.put(e.request,res.clone());
  return res;
 })());
});
