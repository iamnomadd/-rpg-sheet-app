const VERSION='2.17.1+239';
const CACHE='rpg-sheet-'+VERSION;
const CORE=['/','/index.html','/manifest.json','/icons/Icon-192.png','/icons/Icon-512.png','/icons/apple-touch-icon.png','/icons/apple-touch-icon-167.png','/icons/loader.png','/icons/tarot_back.png','/icons/tarot_front.png','/favicon.ico','/icons/favicon-32.png','/icons/favicon-16.png','/apple-touch-icon.png','/rpg_fluidez.js','/flutter_shim.js'];

// 2.11.0: arquivos de inicialização do build, guardados já na instalação
// (antes só entravam no cache depois de uma visita + recarregamento). A lista
// segue a escolha do flutter.js para este navegador: build Wasm (main.dart.mjs
// + main.dart.wasm + skwasm) com WasmGC; senão, o JS (main.dart.js +
// CanvasKit). Chromium usa a variante "chromium" do CanvasKit e o skwasm
// leve; os outros, o CanvasKit completo e o skwasm_heavy. Arquivo que não
// existir no build (ex.: build só JS) é ignorado: nunca derruba a instalação.
function supportsWasmGC(){
  try{return WebAssembly.validate(new Uint8Array([0,97,115,109,1,0,0,0,1,5,1,95,1,120,0]));}catch(_){return false;}
}
function bootFiles(){
  const chromium=typeof Intl!=='undefined'&&typeof Intl.v8BreakIterator!=='undefined'&&typeof Intl.Segmenter!=='undefined';
  const canvaskit=chromium?'/canvaskit/chromium/':'/canvaskit/';
  const skwasm=chromium?'skwasm':'skwasm_heavy';
  return {
    common:['/flutter.js','/assets/AssetManifest.bin.json','/assets/FontManifest.json','/assets/fonts/MaterialIcons-Regular.otf','/assets/fonts/fallback/Roboto-Regular.ttf'],
    wasm:supportsWasmGC()?['/main.dart.mjs','/main.dart.wasm']:[],
    skwasm:['/canvaskit/'+skwasm+'.js','/canvaskit/'+skwasm+'.wasm'],
    js:['/main.dart.js',canvaskit+'canvaskit.js',canvaskit+'canvaskit.wasm'],
  };
}

// Guarda cada URL separadamente; falha (404, rede) só pula aquela URL.
// Devolve as URLs que ficaram no cache.
async function cacheEach(cache,urls){
  const results=await Promise.allSettled(urls.map(async url=>{
    if(await cache.match(url))return url;
    const response=await fetch(url,{cache:'no-cache'});
    if(!response||!response.ok)throw new Error(url);
    await cache.put(url,response);
    return url;
  }));
  return results.filter(r=>r.status==='fulfilled').map(r=>r.value);
}

self.addEventListener('install',event=>{
  self.skipWaiting();
  event.waitUntil(caches.open(CACHE).then(async c=>{
    await c.addAll(CORE);
    const boot=bootFiles();
    const done=await cacheEach(c,[...boot.common,...boot.wasm]);
    // Com o build Wasm, o renderizador skwasm; sem ele (ou sem WasmGC), o
    // navegador usa o JS com o CanvasKit.
    await cacheEach(c,done.includes('/main.dart.wasm')?boot.skwasm:boot.js);
  }));
});

self.addEventListener('activate',event=>{
  event.waitUntil((async()=>{
    const keys=await caches.keys();
    await Promise.all(keys.filter(k=>k.startsWith('rpg-sheet-')&&k!==CACHE).map(k=>caches.delete(k)));
    await self.clients.claim();
  })());
});

// 2.11.0: a página manda os arquivos que já baixou antes de o service worker
// assumir (artes das abas, personagem do tema, fontes...). Só mesma origem,
// sem version.json; os que faltarem são ignorados.
self.addEventListener('message',event=>{
  const data=event.data;
  if(!data||data.type!=='rpg-cache-loaded'||!Array.isArray(data.urls))return;
  const urls=data.urls.filter(u=>{
    try{const url=new URL(u,self.location.origin);return url.origin===self.location.origin&&!url.pathname.endsWith('/version.json')&&!url.pathname.endsWith('/rpg_service_worker.js');}catch(_){return false;}
  });
  event.waitUntil(caches.open(CACHE).then(c=>cacheEach(c,urls)));
});

self.addEventListener('fetch',event=>{
  if(event.request.method!=='GET')return;
  const url=new URL(event.request.url);
  if(url.origin!==self.location.origin)return;
  if(url.pathname.endsWith('/version.json'))return;

  // HTML/navigation: network first, cached shell only when offline.
  if(event.request.mode==='navigate'){
    event.respondWith(
      fetch(event.request,{cache:'no-store'}).then(response=>{
        if(response&&response.ok){
          const copy=response.clone();
          caches.open(CACHE).then(c=>c.put('/index.html',copy));
        }
        return response;
      }).catch(()=>caches.match('/index.html'))
    );
    return;
  }

  // Static Flutter assets: cache first for substantially faster repeat launches.
  event.respondWith(
    caches.match(event.request).then(cached=>{
      if(cached)return cached;
      return fetch(event.request).then(response=>{
        if(response&&response.ok){
          const copy=response.clone();
          caches.open(CACHE).then(c=>c.put(event.request,copy));
        }
        return response;
      });
    })
  );
});
