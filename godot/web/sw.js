var SIZE = 38057390;
self.addEventListener('install', function(e){ self.skipWaiting(); });
self.addEventListener('activate', function(e){ e.waitUntil(self.clients.claim()); });
self.addEventListener('fetch', function(event){
  var url = new URL(event.request.url);
  if (url.pathname.slice(-10) === 'index.wasm') {
    event.respondWith((async function(){
      var gz = url.pathname.replace(/index\.wasm$/, 'index.wasm.gz');
      var res = await fetch(gz, {cache: 'force-cache'});
      if (!res.ok || !res.body) return new Response('wasm missing', {status: 404});
      var stream = res.body.pipeThrough(new DecompressionStream('gzip'));
      return new Response(stream, {headers: {'Content-Type': 'application/wasm', 'Content-Length': String(SIZE)}});
    })());
  }
});
