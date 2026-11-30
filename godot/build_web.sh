#!/bin/bash
set -e
cd /tmp/godot/crimson-echo
rm -rf build && mkdir -p build
/tmp/godot/bin/Godot_v4.5-stable_linux.x86_64 --headless --path . --export-release "Web" build/index.html >/dev/null 2>&1
cd build
gzip -9 -c index.wasm > index.wasm.gz
SIZE=$(stat -c%s index.wasm)
rm -f index.wasm
cat > sw.js <<SW
var SIZE = __SIZE__;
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
SW
sed -i "s/__SIZE__/$SIZE/" sw.js
python3 - <<'PY'
s = open('index.html', encoding='utf-8').read()
patch = """<script>
(function(){
  window.__swReady = new Promise(function(resolve){
    if (!('serviceWorker' in navigator) || !('DecompressionStream' in window)) { resolve(); return; }
    navigator.serviceWorker.register('sw.js', {scope: './'}).then(function(){
      if (navigator.serviceWorker.controller) { resolve(); return; }
      navigator.serviceWorker.addEventListener('controllerchange', function(){ resolve(); });
      navigator.serviceWorker.ready.then(function(){ setTimeout(function(){ resolve(); }, 1800); });
    }).catch(function(){ resolve(); });
  });
  if (window.Engine && Engine.prototype.startGame) {
    var _s = Engine.prototype.startGame;
    Engine.prototype.startGame = function(o){ var self = this; return window.__swReady.then(function(){ return _s.call(self, o); }); };
  }
})();
</script>
"""
i = s.rfind('<script>')
assert i > 0, 'no script tag'
s = s[:i] + patch + s[i:]
open('index.html', 'w', encoding='utf-8').write(s)
print('index.html patched')
PY
python3 - <<'PY2'
s = open('index.html', encoding='utf-8').read()
hook = """<script>window.__log=[];(function(){['error','warn'].forEach(function(k){var o=console[k];console[k]=function(){try{window.__log.push(k+': '+Array.prototype.map.call(arguments,function(a){return (a&&a.message)||String(a)}).join(' ').slice(0,240))}catch(e){};o.apply(console,arguments)}});window.addEventListener('error',function(e){window.__log.push('onerror: '+(e.message||''))});window.addEventListener('unhandledrejection',function(e){window.__log.push('rej: '+String(e.reason).slice(0,240))});})();</script>"""
if 'window.__log' not in s:
    i = s.find('<head>')
    s = s[:i+6] + hook + s[i+6:]
    open('index.html','w',encoding='utf-8').write(s)
    print('log hook added')
PY2
ls -l
