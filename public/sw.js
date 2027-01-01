/* Guarda o app no aparelho para abrir rápido e funcionar sem internet.
   Arquivos do app: busca a versão nova na internet e, se não houver conexão, usa a guardada.
   Fontes do Google: usa a guardada. As músicas vêm do banco e o app guarda a última cópia sozinho. */
const VERSAO = 'gela-v1';
const ARQUIVOS = [
  './', 'index.html', 'estilo.css', 'app.js', 'config.js', 'vendor/supabase.js',
  'dados-iniciais.json', 'manifest.webmanifest', 'fontes/noto-music.woff2',
  'img/logo-gela.png', 'img/logo-mocidade.png',
  'icones/icone-192.png', 'icones/icone-512.png', 'icones/apple-touch-icon.png', 'icones/favicon-48.png'
];
self.addEventListener('install', e => {
  e.waitUntil(caches.open(VERSAO).then(c => c.addAll(ARQUIVOS)).then(() => self.skipWaiting()));
});
self.addEventListener('activate', e => {
  e.waitUntil(caches.keys().then(ks => Promise.all(ks.filter(k => k !== VERSAO && k !== 'gela-fontes').map(k => caches.delete(k)))).then(() => self.clients.claim()));
});
self.addEventListener('fetch', e => {
  const req = e.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);
  if (url.hostname === 'fonts.googleapis.com' || url.hostname === 'fonts.gstatic.com') {
    e.respondWith(caches.open('gela-fontes').then(async c => {
      const hit = await c.match(req);
      if (hit) return hit;
      const res = await fetch(req);
      c.put(req, res.clone());
      return res;
    }));
    return;
  }
  if (url.origin !== location.origin) return; // banco de dados: sempre direto
  e.respondWith(fetch(req).then(res => {
    if (res.ok) { const copia = res.clone(); caches.open(VERSAO).then(c => c.put(req, copia)); }
    return res;
  }).catch(() => caches.match(req, { ignoreSearch: true }).then(hit => hit || (req.mode === 'navigate' ? caches.match('index.html') : Response.error()))));
});
