(() => {
'use strict';
const $ = (s, r = document) => r.querySelector(s);
const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const app = $('#app');

let M = null;            // { versao, config, musicas: [...] }
let R = null;            // { versao, repertorios: [...] }
let podeEditar = false;
let erroCarga = null;

/* ---------- conexão com o banco (Supabase) ---------- */
const CFG = window.GELA_CONFIG || {};
const temBanco = !!(CFG.supabaseUrl && CFG.supabaseChave && window.supabase);
// o link do e-mail ("primeiro acesso / esqueci minha senha") volta para o app com dados no endereço: guardamos antes que a biblioteca os leia
const hashInicial = location.hash || '';
const veioDoEmail = /access_token=|type=(magiclink|recovery|signup|invite)/.test(hashInicial);
const erroDoEmail = /error_description=/.test(hashInicial) ? decodeURIComponent((hashInicial.match(/error_description=([^&]*)/) || [])[1] || '').replace(/\+/g, ' ') : '';
const sb = temBanco ? window.supabase.createClient(CFG.supabaseUrl, CFG.supabaseChave, { auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: true, flowType: 'implicit' } }) : null;
let sessaoEmail = '';
let offline = false;
let instalar = null;      // evento de instalação do navegador (Android/computador)
let editores = null;      // lista de e-mails com permissão de edição (carregada ao abrir Ajustes)
let linkEnviadoPara = '';
const CACHE_DADOS = 'gela-dados-v1';

const ui = {
  tela: 'musicas', cat: 'lenta', busca: '',
  fila: [], idx: 0, repId: null,
  rasc: null, repRasc: null, repBusca: '', repCat: 'todas',
  confirmar: null, ajuste: null
};

/* ---------- utilidades ---------- */
const CATS = { lenta: 'Lentas', agitada: 'Agitadas' };
const cmp = (a, b) => a.titulo.localeCompare(b.titulo, 'pt-BR', { sensitivity: 'base' });
const norm = s => String(s || '').normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase();
const porId = id => M.musicas.find(m => m.id === id);
const hoje = () => { const d = new Date(); return d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0'); };
const dataObj = s => { const [y, m, d] = (s || '').split('-').map(Number); return y ? new Date(y, m - 1, d) : null; };
const fmtData = (s, o) => { const d = dataObj(s); return d ? d.toLocaleDateString('pt-BR', o) : ''; };
const novoId = p => p + '-' + Date.now().toString(36) + Math.random().toString(36).slice(2, 6);
const slug = s => norm(s).replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '') || 'musica';
const clone = o => JSON.parse(JSON.stringify(o));
const PEQ = new Set(['a','o','as','os','e','de','da','do','das','dos','em','no','na','nos','nas','que','se','um','uma','por','pra','com','ao']);
function tituloBonito(t) {
  t = t.trim();
  if (t !== t.toUpperCase()) return t;
  return t.toLowerCase().split(/(\s+)/).map((w, i) => (i > 0 && PEQ.has(w)) ? w : w.charAt(0).toUpperCase() + w.slice(1)).join('');
}

function salvarNav() {
  try { sessionStorage.setItem('gela-nav', JSON.stringify(ui)); } catch (e) {}
}
function lerNav() {
  try { const s = JSON.parse(sessionStorage.getItem('gela-nav') || 'null'); if (s) Object.assign(ui, s); } catch (e) {}
}

let tToast;
function toast(msg) {
  let t = $('.toast');
  if (!t) { t = document.createElement('div'); t.className = 'toast'; t.setAttribute('role', 'status'); document.body.appendChild(t); }
  t.textContent = msg; t.hidden = false;
  clearTimeout(tToast); tToast = setTimeout(() => { t.hidden = true; }, 4200);
}
function ocupado(on) {
  let o = $('.ocupado');
  if (on && !o) { o = document.createElement('div'); o.className = 'ocupado'; o.innerHTML = '<div>Salvando…</div>'; document.body.appendChild(o); }
  if (!on && o) o.remove();
}

/* ---------- emblemas ---------- */
function girassolSVG(centro) {
  let p = '';
  for (let i = 0; i < 22; i++) p += `<path d="M0 -17 C7 -27 6 -40 0 -47 C-6 -40 -7 -27 0 -17Z" transform="rotate(${i * 360 / 22 + 8})" fill="#d48a00"/>`;
  for (let i = 0; i < 22; i++) p += `<path d="M0 -17 C6.5 -26 5.5 -38 0 -44 C-5.5 -38 -6.5 -26 0 -17Z" transform="rotate(${i * 360 / 22})" fill="#f2b51d"/>`;
  let c = `<circle r="20" fill="#4a2f17"/>`;
  if (centro === 'clave') {
    c += `<circle r="20" fill="none" stroke="#7a4d22" stroke-width="2"/><text x="0" y="1" text-anchor="middle" dominant-baseline="central" font-family='Noto Music, Segoe UI Symbol, Noto Sans Symbols 2, serif' font-size="31" fill="#f2b51d">&#x1D11E;</text>`;
  } else {
    const ga = Math.PI * (3 - Math.sqrt(5));
    for (let i = 1; i < 95; i++) { const r = 1.9 * Math.sqrt(i); if (r > 18.6) break; const a = i * ga; c += `<circle cx="${(r * Math.cos(a)).toFixed(2)}" cy="${(r * Math.sin(a)).toFixed(2)}" r="${(0.7 + r / 30).toFixed(2)}" fill="#a7712f"/>`; }
  }
  return `<svg viewBox="-50 -50 100 100" aria-hidden="true">${p}${c}</svg>`;
}
function claveSVG() {
  return `<svg viewBox="-50 -50 100 100" aria-hidden="true"><rect x="-46" y="-46" width="92" height="92" rx="24" fill="#2f5a2c"/>
    <g stroke="#f2b51d" stroke-opacity=".28" stroke-width="1.6">${[-16,-8,0,8,16].map(y => `<line x1="-36" x2="36" y1="${y + 4}" y2="${y + 4}"/>`).join('')}</g>
    <text x="0" y="2" text-anchor="middle" dominant-baseline="central" font-family='Noto Music, Segoe UI Symbol, Noto Sans Symbols 2, serif' font-size="66" fill="#f2b51d">&#x1D11E;</text></svg>`;
}
const EMBLEMAS = { girassol: ['Girassol', () => girassolSVG()], clave: ['Clave de sol', claveSVG], ambos: ['Girassol com clave', () => girassolSVG('clave')] };
const emblema = () => (EMBLEMAS[M?.config?.emblema] || EMBLEMAS.girassol)[1]();

/* ---------- gravação ---------- */
function guardarCache() {
  try { localStorage.setItem(CACHE_DADOS, JSON.stringify({ M: { config: M.config, musicas: M.musicas.filter(m => m.id !== '__previa') }, R, em: Date.now() })); } catch (e) {}
}
function lerCache() {
  try { const c = JSON.parse(localStorage.getItem(CACHE_DADOS) || 'null'); if (c && c.M && c.R) return c; } catch (e) {}
  return null;
}
function usarDados(musicas, repertorios, config) {
  const previa = M && M.musicas.find(m => m.id === '__previa');
  M = { config: config || {}, musicas: musicas.map(m => ({ id: m.id, titulo: m.titulo, autor: m.autor || '', categoria: m.categoria === 'agitada' ? 'agitada' : 'lenta', letra: m.letra || '', colunas: Number(m.colunas) || 0, escala: Number(m.escala) || 1 })) };
  if (previa) M.musicas.push(previa);
  R = { repertorios: repertorios.map(r => ({ id: r.id, nome: r.nome, data: r.data || '', ids: Array.isArray(r.ids) ? r.ids : [] })) };
}

/* Baixa tudo do banco. Se falhar, continua com a última cópia guardada no aparelho. */
async function baixarTudo() {
  if (!sb) {
    const d = await fetch('dados-iniciais.json').then(r => r.json());
    usarDados(d.musicas.musicas, d.repertorios.repertorios, d.musicas.config);
    return;
  }
  const [a, b, c] = await Promise.all([
    sb.from('musicas').select('*'),
    sb.from('repertorios').select('*'),
    sb.from('ajustes').select('*')
  ]);
  for (const x of [a, b, c]) if (x.error) throw x.error;
  const config = {}; (c.data || []).forEach(k => { config[k.chave] = k.valor; });
  usarDados(a.data || [], b.data || [], config);
  guardarCache();
  if (offline) { offline = false; }
}

let tAtualiza;
function agendarAtualizacao() {
  clearTimeout(tAtualiza);
  tAtualiza = setTimeout(async () => {
    try { await baixarTudo(); } catch (e) { offline = true; }
    // não redesenha formulários em edição, para não atrapalhar quem está digitando
    if (!['musica-editar', 'rep-editar', 'entrar', 'recuperar', 'senha'].includes(ui.tela)) render();
  }, 500);
}

function msgErro(e) {
  const t = String((e && (e.message || e.code)) || e || '');
  if (!navigator.onLine || /fetch|network|Failed to fetch/i.test(t)) return 'Sem conexão com a internet. Verifique e salve de novo.';
  if (/JWT|expired|sess/i.test(t)) return 'Sua sessão expirou. Entre de novo para salvar.';
  if ((e && e.code === '42501') || /permiss|row-level|policy/i.test(t)) return 'Esta conta não tem permissão para editar.';
  return 'Não foi possível salvar agora. Tente de novo em instantes.';
}

/* Grava no banco. Todos os aparelhos com o app aberto recebem a mudança em poucos segundos. */
async function gravar(passos, msg) {
  if (!sb || !podeEditar) { toast('Entre com o seu login de edição para salvar.'); return false; }
  ocupado(true);
  try {
    for (const passo of passos) {
      const r = await passo();
      if (r && r.error) throw r.error;
      if (r && r.conferir && (!r.data || !r.data.length)) throw { code: '42501' };
    }
    try { await baixarTudo(); } catch (e) {}
    toast(msg);
    return true;
  } catch (e) {
    console.error(e);
    toast(msgErro(e));
    return false;
  } finally { ocupado(false); }
}
// update/delete bloqueados pelas regras do banco não dão erro, só não mexem em nada: por isso conferimos as linhas
const conferir = p => p.then(r => Object.assign(r, { conferir: true }));

async function verificarEditor() {
  if (!sb) return;
  let pode = false, email = '';
  try {
    const { data } = await sb.auth.getSession();
    const s = data && data.session;
    if (s) {
      email = s.user.email || '';
      const r = await sb.rpc('sou_editor');
      pode = !r.error && r.data === true;
    }
  } catch (e) {}
  sessaoEmail = email;
  if (pode !== podeEditar) { podeEditar = pode; if (ui.tela !== 'apresentar') render(); }
}

/* ---------- navegação ---------- */
function ir(tela) {
  if (tela === 'recuperar') linkEnviadoPara = '';
  ui.tela = tela; ui.confirmar = null; render(); window.scrollTo(0, 0);
  if (tela === 'ajustes') carregarEditores();
}

function listaCat(cat) {
  return M.musicas.filter(m => cat === 'todas' || m.categoria === cat).slice().sort(cmp);
}
function filtrada() {
  const q = norm(ui.busca);
  return listaCat(ui.cat).filter(m => !q || norm(m.titulo + ' ' + m.autor + ' ' + m.letra).includes(q));
}

function apresentar(fila, idx, repId) {
  ui.fila = fila; ui.idx = idx; ui.repId = repId || null; ui.ajuste = null; barraVisivel = false;
  ui.tela = 'apresentar'; render();
  try { navigator.wakeLock?.request('screen').catch(() => {}); } catch (e) {}
}

/* ---------- telas ---------- */
function topo() {
  const aba = (t, rot) => `<button data-a="ir" data-v="${t}" aria-current="${ui.tela === t || (t === 'repertorios' && ui.tela === 'rep-editar') || (t === 'musicas' && ui.tela === 'musica-editar')}">${rot}</button>`;
  return `<header class="topo"><div class="topo-in">
    <button class="marca" data-a="ir" data-v="musicas" aria-label="Início">${emblema()}<span><b>GELA</b><small>Cânticos da Mocidade Ranulfo Xavier</small></span></button>
    <nav class="abas" aria-label="Seções">${aba('musicas', 'Músicas')}${aba('repertorios', 'Repertórios')}${podeEditar ? aba('ajustes', 'Ajustes') : ''}</nav>
    ${offline ? `<span class="chip-off" title="Mostrando a última cópia guardada neste aparelho">Sem internet</span>` : ''}
    ${instalar ? `<button class="btn-tela" data-a="instalar">Instalar app</button>` : ''}
    <button class="btn-tela" data-a="cheia" title="Tela cheia">⛶ Tela cheia</button>
    ${sb && !podeEditar ? `<button class="btn-entrar" data-a="ir" data-v="entrar" title="Entrar para editar" aria-label="Entrar para editar"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M7 10V7a5 5 0 0 1 10 0v3" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"/><rect x="4.5" y="10" width="15" height="11" rx="2.5" fill="none" stroke="currentColor" stroke-width="2"/></svg></button>` : ''}
    <div class="logos" aria-hidden="true"><i class="logo-gela"></i><i class="logo-moc"></i></div>
  </div></header>`;
}

function repDestaque() {
  const h = hoje();
  const lim = new Date(); lim.setDate(lim.getDate() + 7);
  const prox = R.repertorios.filter(r => r.data && r.data >= h && dataObj(r.data) <= lim && r.ids.length).sort((a, b) => a.data.localeCompare(b.data))[0];
  if (!prox) return '';
  const quando = prox.data === h ? 'Repertório de hoje' : 'Próximo repertório · ' + fmtData(prox.data, { weekday: 'long', day: 'numeric', month: 'long' });
  return `<section class="hoje">${emblema()}<div><small>${esc(quando)}</small><b>${esc(prox.nome)}</b><div class="aviso-mini">${prox.ids.length} ${prox.ids.length === 1 ? 'música' : 'músicas'}</div></div>
    <button class="btn sol" data-a="rep-apresentar" data-v="${prox.id}">▶ Apresentar</button></section>`;
}

function telaMusicas() {
  const n = c => M.musicas.filter(m => c === 'todas' || m.categoria === c).length;
  const seg = (v, r) => `<button data-a="cat" data-v="${v}" aria-pressed="${ui.cat === v}">${r} <em>${n(v)}</em></button>`;
  return `${repDestaque()}
  <div class="cabeca"><div><h1>Músicas</h1><p>Toque em uma música para projetar. Use as setas do teclado ou do passador para seguir.</p></div>
    ${podeEditar ? `<div class="acoes"><button class="btn prim" data-a="musica-nova">+ Nova música</button></div>` : ''}</div>
  <div class="filtros">
    <div class="seg" role="group" aria-label="Categoria">${seg('lenta', 'Lentas')}${seg('agitada', 'Agitadas')}${seg('todas', 'Todas')}</div>
    <input class="busca" id="busca" type="search" placeholder="Buscar por título, autor ou trecho" value="${esc(ui.busca)}" aria-label="Buscar música">
  </div>
  <div id="grade">${gradeHTML()}</div>`;
}
function gradeHTML() {
  const l = filtrada();
  if (!M.musicas.length) return `<div class="vazio">Nenhuma música cadastrada ainda.${podeEditar ? ' Use “+ Nova música” para começar.' : ''}</div>`;
  if (!l.length) return `<div class="vazio">Nenhuma música encontrada para “${esc(ui.busca)}”.</div>`;
  return `<div class="grade">${l.map(m => `<div class="item">
    <button class="musica" data-a="abrir" data-v="${m.id}">
      ${ui.cat === 'todas' ? `<p class="tag tag-${m.categoria}">${m.categoria === 'lenta' ? 'Lenta' : 'Agitada'}</p>` : ''}
      <b>${esc(m.titulo)}</b><span>${esc(m.autor || '—')}</span></button>
    ${podeEditar ? `<button class="lapis" data-a="musica-editar" data-v="${m.id}" aria-label="Editar ${esc(m.titulo)}">Editar</button>` : ''}
  </div>`).join('')}</div>`;
}

function telaMusicaEditar() {
  const r = ui.rasc;
  const novo = !r.id;
  return `<div class="cabeca"><div><h1>${novo ? 'Nova música' : 'Editar música'}</h1>
    <p>Deixe uma linha em branco entre as estrofes; o app usa isso para montar as colunas na TV.</p></div></div>
  <div class="form">
    <div class="duas">
      <div class="campo"><label for="f-titulo">Título</label><input id="f-titulo" data-campo="titulo" value="${esc(r.titulo)}" autocomplete="off"></div>
      <div class="campo"><label>Categoria</label><div class="seg" role="group">
        <button type="button" data-a="f-cat" data-v="lenta" aria-pressed="${r.categoria === 'lenta'}">Lenta</button>
        <button type="button" data-a="f-cat" data-v="agitada" aria-pressed="${r.categoria === 'agitada'}">Agitada</button></div></div>
    </div>
    <div class="campo"><label for="f-autor">Autor</label><input id="f-autor" data-campo="autor" value="${esc(r.autor)}" autocomplete="off"></div>
    <div class="campo"><label for="f-letra">Letra</label><textarea id="f-letra" data-campo="letra" spellcheck="false">${esc(r.letra)}</textarea>
      <small>Também dá para carregar um arquivo .txt: a 1ª linha vira o título e a 2ª, entre parênteses, o autor.</small></div>
    <div class="acoes">
      <button class="btn prim" data-a="musica-salvar">Salvar</button>
      <label class="btn" for="f-arquivo">Carregar .txt</label><input id="f-arquivo" type="file" accept=".txt,text/plain" hidden>
      ${r.letra.trim() ? `<button class="btn" data-a="musica-previa">Ver na tela</button>` : ''}
      <button class="btn" data-a="ir" data-v="musicas">Cancelar</button>
      ${!novo ? `<button class="btn perigo" data-a="musica-excluir">Excluir música</button>` : ''}
    </div>
    ${ui.confirmar === 'musica' ? `<div class="confirma" role="alert"><span>Excluir “${esc(r.titulo)}” de vez? Ela também sai dos repertórios.</span>
      <button class="btn perigo" data-a="musica-excluir-sim">Excluir</button><button class="btn" data-a="nao">Manter</button></div>` : ''}
  </div>`;
}

function telaRepertorios() {
  const h = hoje();
  const lista = R.repertorios.slice().sort((a, b) => {
    const fa = (a.data || '') >= h, fb = (b.data || '') >= h;
    if (fa !== fb) return fa ? -1 : 1;
    return fa ? (a.data || '').localeCompare(b.data || '') : (b.data || '').localeCompare(a.data || '');
  });
  return `<div class="cabeca"><div><h1>Repertórios</h1><p>Monte a sequência de cada encontro e apresente na ordem.</p></div>
    ${podeEditar ? `<div class="acoes"><button class="btn prim" data-a="rep-novo">+ Novo repertório</button></div>` : ''}</div>
  ${lista.length ? `<div class="reps">${lista.map(r => {
    const d = dataObj(r.data);
    const nomes = r.ids.map(porId).filter(Boolean).map(m => m.titulo);
    return `<article class="rep ${r.data && r.data < h ? 'passado' : ''}">
      <div class="data">${d ? `<b>${d.getDate()}</b><small>${esc(fmtData(r.data, { month: 'short' }).replace('.', ''))}</small><small>${esc(fmtData(r.data, { weekday: 'short' }).replace('.', ''))}</small>` : '<small>Sem data</small>'}</div>
      <div><h3>${esc(r.nome)}</h3><p>${nomes.length} ${nomes.length === 1 ? 'música' : 'músicas'} · ${esc(nomes.join(' · ') || 'vazio')}</p></div>
      <div class="acoes">
        <button class="btn sol mini" data-a="rep-apresentar" data-v="${r.id}" ${nomes.length ? '' : 'disabled'}>▶ Apresentar</button>
        ${podeEditar ? `<button class="btn mini" data-a="rep-editar" data-v="${r.id}">Editar</button>
        <button class="btn mini" data-a="rep-duplicar" data-v="${r.id}">Duplicar</button>
        <button class="btn mini perigo" data-a="rep-excluir" data-v="${r.id}">Excluir</button>` : ''}
      </div>
      ${ui.confirmar === 'rep:' + r.id ? `<div class="confirma" style="grid-column:1/-1" role="alert"><span>Excluir o repertório “${esc(r.nome)}”? As músicas continuam no app.</span>
        <button class="btn perigo" data-a="rep-excluir-sim" data-v="${r.id}">Excluir</button><button class="btn" data-a="nao">Manter</button></div>` : ''}
    </article>`;
  }).join('')}</div>`
  : `<div class="vazio">Nenhum repertório ainda.${podeEditar ? ' Crie um com “+ Novo repertório”, dê um nome e uma data e escolha as músicas na ordem.' : ''}</div>`}`;
}

function telaRepEditar() {
  const r = ui.repRasc;
  return `<div class="cabeca"><div><h1>${r.novo ? 'Novo repertório' : 'Editar repertório'}</h1><p>Toque nas músicas à direita para colocá-las na sequência.</p></div>
    <div class="acoes"><button class="btn prim" data-a="rep-salvar">Salvar</button><button class="btn" data-a="ir" data-v="repertorios">Cancelar</button></div></div>
  <div class="form" style="max-width:none;margin-bottom:1rem"><div class="duas">
    <div class="campo"><label for="r-nome">Nome</label><input id="r-nome" data-rep="nome" value="${esc(r.nome)}" placeholder="Ex.: Reunião de sábado" autocomplete="off"></div>
    <div class="campo"><label for="r-data">Data</label><input id="r-data" type="date" data-rep="data" value="${esc(r.data)}"></div>
  </div></div>
  <div class="editor-rep">
    <section class="painel"><h2>Sequência <span style="color:var(--suave);font-weight:400">(${r.ids.length})</span></h2><div id="seq">${seqHTML()}</div></section>
    <section class="painel"><h2>Adicionar músicas</h2>
      <div class="filtros" style="margin:0">
        <div class="seg" role="group">${['lenta', 'agitada', 'todas'].map(v => `<button data-a="rep-cat" data-v="${v}" aria-pressed="${ui.repCat === v}">${{ lenta: 'Lentas', agitada: 'Agitadas', todas: 'Todas' }[v]}</button>`).join('')}</div>
        <input class="busca" id="rep-busca" type="search" placeholder="Buscar" value="${esc(ui.repBusca)}" aria-label="Buscar música para adicionar">
      </div>
      <div class="escolha" id="escolha">${escolhaHTML()}</div></section>
  </div>`;
}
function seqHTML() {
  const ids = ui.repRasc.ids;
  if (!ids.length) return `<div class="vazio">A sequência está vazia.</div>`;
  return `<ol class="seq">${ids.map((id, i) => {
    const m = porId(id); if (!m) return '';
    return `<li><b>${i + 1}</b><div><span>${esc(m.titulo)}</span><small class="tag-${m.categoria}">${m.categoria === 'lenta' ? 'Lenta' : 'Agitada'}</small></div>
      <div class="botoes"><button data-a="seq-sobe" data-v="${i}" aria-label="Subir" ${i ? '' : 'disabled'}>↑</button><button data-a="seq-desce" data-v="${i}" aria-label="Descer" ${i < ids.length - 1 ? '' : 'disabled'}>↓</button><button data-a="seq-tira" data-v="${i}" aria-label="Tirar">✕</button></div></li>`;
  }).join('')}</ol>`;
}
function escolhaHTML() {
  const q = norm(ui.repBusca);
  const l = listaCat(ui.repCat).filter(m => !q || norm(m.titulo + ' ' + m.autor).includes(q));
  if (!l.length) return `<div class="vazio">Nada encontrado.</div>`;
  return l.map(m => { const ja = ui.repRasc.ids.includes(m.id);
    return `<button data-a="seq-poe" data-v="${m.id}" ${ja ? 'disabled' : ''}><span>${esc(m.titulo)}</span><em>${ja ? 'na lista' : (m.categoria === 'lenta' ? 'lenta' : 'agitada')}</em></button>`; }).join('');
}

function telaAjustes() {
  return `<div class="cabeca"><div><h1>Ajustes</h1><p>Escolha o emblema que aparece no app.</p></div></div>
  <div class="emblemas">${Object.entries(EMBLEMAS).map(([k, [nome, svg]]) =>
    `<button class="emb" data-a="emblema" data-v="${k}" aria-pressed="${(M.config.emblema || 'girassol') === k}">${svg()}<b>${nome}</b></button>`).join('')}</div>
  <div class="cabeca"><div><h1 style="font-size:1.4rem">Cópia de segurança</h1><p>Baixa todas as músicas e repertórios em um arquivo.</p></div></div>
  <div class="acoes"><button class="btn" data-a="backup">Baixar cópia (.json)</button></div>
  <div class="cabeca"><div><h1 style="font-size:1.4rem">Editores</h1><p>Quem está nesta lista pode incluir músicas, montar repertórios e mudar os ajustes.</p></div></div>
  ${editoresHTML()}
  <div class="cabeca"><div><h1 style="font-size:1.4rem">Sua conta</h1><p>Você está editando como <b>${esc(sessaoEmail)}</b>.</p></div></div>
  <div class="acoes"><button class="btn" data-a="ir" data-v="senha">Alterar minha senha</button><button class="btn" data-a="sair-conta">Sair da conta</button></div>`;
}

function editoresHTML() {
  if (!editores) return `<div class="aviso">Carregando a lista…</div>`;
  const eu = sessaoEmail.toLowerCase();
  return `<div class="painel editores">
    <ul class="lista-ed">${editores.map(e => `<li><span>${esc(e)}${e.toLowerCase() === eu ? ' <em>(você)</em>' : ''}</span>
      ${e.toLowerCase() === eu ? '' : (ui.confirmar === 'ed:' + e
        ? `<span class="acoes"><button class="btn mini perigo" data-a="ed-remover-sim" data-v="${esc(e)}">Confirmar remoção</button><button class="btn mini" data-a="nao">Manter</button></span>`
        : `<button class="btn mini perigo" data-a="ed-remover" data-v="${esc(e)}">Remover</button>`)}</li>`).join('')}</ul>
    <form class="ed-novo" id="form-editor" novalidate>
      <label for="ed-email">Adicionar editor</label>
      <div class="linha-form"><input id="ed-email" type="email" placeholder="email@dapessoa.com" autocomplete="off"><button class="btn prim" type="submit">Adicionar</button></div>
      <small>Depois de adicionar, avise a pessoa: ela abre o app, toca no cadeado e escolhe <b>Primeiro acesso ou esqueci minha senha</b>. Chega um link no e-mail dela para criar a senha.</small>
    </form>
  </div>`;
}
async function carregarEditores() {
  if (!sb || !podeEditar) return;
  const r = await sb.from('editores').select('email').order('email');
  editores = r.error ? [] : r.data.map(x => x.email);
  if (ui.tela === 'ajustes') render();
}

function telaRecuperar() {
  if (linkEnviadoPara) return `<div class="cabeca"><div><h1>Confira seu e-mail</h1>
    <p>Enviamos um link de acesso para <b>${esc(linkEnviadoPara)}</b>. Abra o e-mail e toque no link: o app abre e pede para você criar uma senha nova.</p>
    <p>Não chegou em alguns minutos? Veja a caixa de spam ou promoções.</p></div></div>
    <div class="acoes"><button class="btn" data-a="recuperar-outro">Enviar de novo</button><button class="btn" data-a="ir" data-v="musicas">Voltar</button></div>`;
  return `<div class="cabeca"><div><h1>Primeiro acesso ou esqueci minha senha</h1><p>Digite o e-mail cadastrado como editor. Vamos mandar um link para você criar uma senha.</p></div></div>
  <form class="form entrar" id="form-recuperar" novalidate>
    <div class="campo"><label for="r-email">E-mail</label><input id="r-email" type="email" autocomplete="username" required></div>
    <div class="acoes"><button class="btn prim" type="submit">Enviar link</button><button class="btn" type="button" data-a="ir" data-v="entrar">Voltar</button></div>
  </form>`;
}

function telaSenha() {
  return `<div class="cabeca"><div><h1>Crie sua senha</h1><p>Use pelo menos 8 caracteres. É com ela que você vai entrar para editar${sessaoEmail ? ', junto com o e-mail <b>' + esc(sessaoEmail) + '</b>' : ''}.</p></div></div>
  <form class="form entrar" id="form-senha" novalidate>
    <div class="campo"><label for="s-nova">Nova senha</label><input id="s-nova" type="password" autocomplete="new-password" minlength="8" required></div>
    <div class="campo"><label for="s-conf">Repita a senha</label><input id="s-conf" type="password" autocomplete="new-password" minlength="8" required></div>
    <div class="acoes"><button class="btn prim" type="submit">Salvar senha</button><button class="btn" type="button" data-a="ir" data-v="musicas">Agora não</button></div>
  </form>`;
}

function telaEntrar() {
  return `<div class="cabeca"><div><h1>Entrar para editar</h1><p>Só quem cuida do repertório precisa entrar. Para ver e projetar as músicas, não é preciso login.</p></div></div>
  <form class="form entrar" id="form-entrar" novalidate>
    <div class="campo"><label for="e-email">E-mail</label><input id="e-email" type="email" autocomplete="username" required></div>
    <div class="campo"><label for="e-senha">Senha</label><input id="e-senha" type="password" autocomplete="current-password" required></div>
    <div class="acoes"><button class="btn prim" type="submit">Entrar</button><button class="btn" type="button" data-a="ir" data-v="musicas">Voltar</button></div>
    <button class="link" type="button" data-a="ir" data-v="recuperar">Primeiro acesso ou esqueci minha senha</button>
  </form>`;
}

/* ---------- apresentação ---------- */
const atual = () => porId(ui.fila[ui.idx]);
function ajusteDe(m) {
  if (ui.ajuste && ui.ajuste.id === m.id) return ui.ajuste;
  return { id: m.id, escala: m.escala || 1, colunas: m.colunas || 0 };
}
function letraHTML(txt) {
  return String(txt || '').trim().split(/\n\s*\n/).map(e => `<div class="estrofe">${e.split('\n').map(l => `<div class="verso">${esc(l) || '&nbsp;'}</div>`).join('')}</div>`).join('');
}
function telaApresentar() {
  const m = atual();
  if (!m) { ui.tela = 'musicas'; return telaMusicas(); }
  const a = ajusteDe(m);
  const rep = ui.repId && R.repertorios.find(r => r.id === ui.repId);
  const prox = porId(ui.fila[ui.idx + 1]);
  const mudou = a.escala !== (m.escala || 1) || a.colunas !== (m.colunas || 0);
  const col = (v, r) => `<button data-a="col" data-v="${v}" aria-pressed="${a.colunas === v}">${r}</button>`;
  return `<div class="show${barraVisivel ? ' ativo' : ''}" id="show">
    <header class="show-topo"><h1>${esc(m.titulo)}${m.autor ? `<small>${esc(m.autor)}</small>` : ''}</h1>
      <div class="show-pos">${rep ? esc(rep.nome) + ' · ' : ''}${ui.idx + 1} de ${ui.fila.length}</div></header>
    <main class="palco" id="palco"><div class="letra" id="letra">${letraHTML(m.letra)}</div></main>
    <nav class="show-barra" aria-label="Controles da apresentação">
      <button data-a="ant" ${ui.idx ? '' : 'disabled'}>◀ Anterior</button>
      <button data-a="sair">Sair</button>
      <span class="sep"></span>
      <button data-a="menor" aria-label="Diminuir letra">A−</button>
      <button data-a="maior" aria-label="Aumentar letra">A+</button>
      ${col(0, 'Auto <span id="nauto"></span>')}${col(1, '1')}${col(2, '2')}${col(3, '3')}
      <button data-a="cheia">⛶</button>
      ${mudou && podeEditar ? `<button class="salvar" data-a="ajuste-salvar">Salvar ajuste</button>` : ''}
      <span class="sep"></span>
      <button class="prox" data-a="prox" ${prox ? '' : 'disabled'}>${prox ? 'Próxima: ' + esc(prox.titulo) + ' ▶' : 'Fim da lista'}</button>
    </nav>
    <div class="show-dica">Toque na tela para mostrar ou esconder · ← → trocar · Esc sair</div>
  </div>`;
}

function caberGrade() {
  const g = $('.grade');
  if (!g || ui.tela !== 'musicas') return;
  const n = g.children.length;
  const W = g.clientWidth;
  const H = window.innerHeight - g.getBoundingClientRect().top - Math.max(14, window.innerHeight * 0.02);
  if (window.innerWidth < 700 || H < 160 || !n) { g.classList.remove('cabe', 'sem-autor'); return; }
  const gap = Math.max(6, Math.min(14, H / 80));
  let c, rh, cw;
  for (c = Math.max(2, Math.floor(W / 460)); c <= 10; c++) {
    const rows = Math.ceil(n / c);
    rh = (H - gap * (rows - 1)) / rows; cw = (W - gap * (c - 1)) / c;
    if (rh >= 50 || c === 10) break;
  }
  rh = Math.min(rh, 120);
  const fs = Math.max(12, Math.min(rh * 0.3, cw / 13, 30));
  g.style.setProperty('--c', c); g.style.setProperty('--h', rh + 'px');
  g.style.setProperty('--fs', fs + 'px'); g.style.setProperty('--g', gap + 'px');
  g.classList.add('cabe');
  g.classList.toggle('sem-autor', rh < fs * 2.9);
}
window.addEventListener('resize', () => caberGrade());

let ro = null;
function ajustar() {
  const palco = $('#palco'), el = $('#letra'), m = atual();
  if (!palco || !el || !m) return;
  const cs = getComputedStyle(palco);
  const W = palco.clientWidth - parseFloat(cs.paddingLeft) - parseFloat(cs.paddingRight);
  const H = palco.clientHeight - parseFloat(cs.paddingTop) - parseFloat(cs.paddingBottom);
  if (W < 50 || H < 50) return;
  const a = ajusteDe(m);
  const testa = (n, px) => {
    el.style.columnCount = n; el.style.width = n === 1 ? 'fit-content' : W + 'px'; el.style.fontSize = px + 'px';
    return el.scrollHeight <= H + 0.5 && el.scrollWidth <= W + 1;
  };
  const busca = n => {
    let lo = 10, hi = Math.max(12, Math.min(260, H / 2.2));
    if (!testa(n, lo)) return lo;
    for (let i = 0; i < 16; i++) { const mid = (lo + hi) / 2; if (testa(n, mid)) lo = mid; else hi = mid; }
    return lo;
  };
  let n, px;
  if (a.colunas) { n = a.colunas; px = busca(n); }
  else {
    let best = null;
    for (const k of [1, 2, 3]) { const p = busca(k); if (!best || p > best.px * 1.12) best = { n: k, px: p }; }
    n = best.n; px = best.px;
  }
  testa(n, Math.max(10, px * a.escala));
  palco.classList.toggle('rola', el.scrollHeight > H + 1);
  const na = $('#nauto'); if (na) na.textContent = a.colunas ? '' : '(' + n + ')';
}

/* Barra de controles: no toque, aparece e some a cada toque na tela; com mouse, aparece ao mexer e some sozinha. */
let tBarra, barraVisivel = false, ultimoToque = 0;
function aplicarBarra() { const s = $('#show'); if (s) s.classList.toggle('ativo', barraVisivel); }
function mostrarBarra() {
  barraVisivel = true; aplicarBarra();
  clearTimeout(tBarra); tBarra = setTimeout(() => { barraVisivel = false; aplicarBarra(); }, 3000);
}
function alternarBarra() { clearTimeout(tBarra); barraVisivel = !barraVisivel; aplicarBarra(); }
function mudar(d) {
  const i = ui.idx + d;
  if (i < 0 || i >= ui.fila.length) { if (d > 0) toast('Esta é a última música da lista.'); return; }
  ui.idx = i; ui.ajuste = null; render();
}
function ajusteMuda(f) {
  const m = atual(); if (!m) return;
  const a = { ...ajusteDe(m) }; f(a); ui.ajuste = a;
  render();
}
function telaCheia() {
  try {
    if (document.fullscreenElement) document.exitFullscreen?.();
    else document.documentElement.requestFullscreen?.().catch(() => toast('A tela cheia não está disponível aqui. Use a tecla F11 do navegador.'));
  } catch (e) { toast('A tela cheia não está disponível aqui. Use a tecla F11 do navegador.'); }
}

/* ---------- render ---------- */
function render() {
  if (erroCarga) { app.innerHTML = `<div class="casca"><div class="carregando"><div><h1 style="font-family:var(--f-titulo);font-weight:400">Não foi possível abrir os cânticos</h1><p>${esc(erroCarga)}</p><button class="btn" onclick="location.reload()">Tentar de novo</button></div></div></div>`; return; }
  if (!M || !R) { app.innerHTML = `<div class="casca"><div class="carregando"><div>${girassolSVG()}<p>Carregando os cânticos…</p></div></div></div>`; return; }
  if (!podeEditar && ['musica-editar', 'rep-editar', 'ajustes'].includes(ui.tela)) ui.tela = 'musicas';
  if (ui.tela === 'senha' && !sessaoEmail) ui.tela = 'musicas';
  if (ui.tela === 'musica-editar' && !ui.rasc) ui.tela = 'musicas';
  if (ui.tela === 'rep-editar' && !ui.repRasc) ui.tela = 'repertorios';
  let corpo;
  switch (ui.tela) {
    case 'apresentar': corpo = telaApresentar(); break;
    case 'musica-editar': corpo = telaMusicaEditar(); break;
    case 'repertorios': corpo = telaRepertorios(); break;
    case 'rep-editar': corpo = telaRepEditar(); break;
    case 'ajustes': corpo = telaAjustes(); break;
    case 'entrar': corpo = podeEditar || !sb ? (ui.tela = 'musicas', telaMusicas()) : telaEntrar(); break;
    case 'recuperar': corpo = !sb ? (ui.tela = 'musicas', telaMusicas()) : telaRecuperar(); break;
    case 'senha': corpo = telaSenha(); break;
    default: ui.tela = 'musicas'; corpo = telaMusicas();
  }
  app.innerHTML = ui.tela === 'apresentar' ? corpo : topo() + `<main class="casca${ui.tela === 'musicas' ? ' tela-musicas' : ''}">${corpo}</main>`;
  document.body.style.overflow = ui.tela === 'apresentar' ? 'hidden' : '';
  salvarNav();
  caberGrade();
  if (ui.tela === 'apresentar') {
    ajustar();
    if (ro) ro.disconnect();
    ro = new ResizeObserver(() => ajustar()); ro.observe($('#palco'));
  } else if (ro) { ro.disconnect(); ro = null; }
}

/* ---------- ações ---------- */
const acoes = {
  ir: v => ir(v),
  cat: v => { ui.cat = v; render(); },
  cheia: () => telaCheia(),
  nao: () => { ui.confirmar = null; render(); },
  abrir: v => { const l = filtrada().map(m => m.id); apresentar(l, Math.max(0, l.indexOf(v))); },
  prox: () => mudar(1), ant: () => mudar(-1),
  sair: () => { M.musicas = M.musicas.filter(m => m.id !== '__previa'); const voltar = ui.repId ? 'repertorios' : (ui.voltar || 'musicas'); ui.ajuste = null; if (document.fullscreenElement) document.exitFullscreen?.(); ir(ui.voltarPara || voltar); ui.voltarPara = null; },
  maior: () => ajusteMuda(a => { a.escala = Math.min(1.6, Math.round((a.escala + 0.08) * 100) / 100); }),
  menor: () => ajusteMuda(a => { a.escala = Math.max(0.5, Math.round((a.escala - 0.08) * 100) / 100); }),
  col: v => ajusteMuda(a => { a.colunas = Number(v); }),
  'ajuste-salvar': async () => {
    const m = atual(), a = ui.ajuste; if (!m || !a) return;
    if (m.id === '__previa') { toast('Salve a música primeiro; depois ajuste o tamanho na tela.'); return; }
    if (await gravar([() => conferir(sb.from('musicas').update({ escala: a.escala, colunas: a.colunas }).eq('id', m.id).select('id'))], 'Ajuste salvo para “' + m.titulo + '”.')) { ui.ajuste = null; render(); }
  },

  'musica-nova': () => { ui.rasc = { id: null, titulo: '', autor: '', categoria: ui.cat === 'agitada' ? 'agitada' : 'lenta', letra: '' }; ir('musica-editar'); },
  'musica-editar': v => { const m = porId(v); if (!m) return; ui.rasc = { id: m.id, titulo: m.titulo, autor: m.autor, categoria: m.categoria, letra: m.letra }; ir('musica-editar'); },
  'f-cat': v => { ui.rasc.categoria = v; render(); },
  'musica-previa': () => {
    const r = ui.rasc; const tmp = { id: '__previa', titulo: r.titulo || 'Sem título', autor: r.autor, categoria: r.categoria, letra: r.letra, escala: 1, colunas: 0 };
    M.musicas = M.musicas.filter(m => m.id !== '__previa'); M.musicas.push(tmp);
    ui.voltarPara = 'musica-editar'; apresentar(['__previa'], 0);
  },
  'musica-salvar': async () => {
    const r = ui.rasc;
    if (!r.titulo.trim()) { toast('Dê um título à música.'); $('#f-titulo')?.focus(); return; }
    if (!r.letra.trim()) { toast('Cole ou digite a letra.'); $('#f-letra')?.focus(); return; }
    M.musicas = M.musicas.filter(m => m.id !== '__previa');
    const dados = { titulo: r.titulo.trim(), autor: r.autor.trim(), categoria: r.categoria, letra: r.letra.replace(/\r\n/g, '\n').replace(/\n{3,}/g, '\n\n').trim() };
    let passo;
    if (r.id) passo = () => conferir(sb.from('musicas').update(dados).eq('id', r.id).select('id'));
    else { let id = slug(dados.titulo); if (M.musicas.some(m => m.id === id)) id = novoId(id); passo = () => sb.from('musicas').insert({ id, ...dados, colunas: 0, escala: 1 }); }
    if (await gravar([passo], '“' + dados.titulo + '” salva.')) { ui.rasc = null; ui.cat = dados.categoria; ui.busca = ''; ui.confirmar = null; ir('musicas'); }
  },
  'musica-excluir': () => { ui.confirmar = 'musica'; render(); },
  'musica-excluir-sim': async () => {
    const id = ui.rasc.id; const t = ui.rasc.titulo;
    const passos = R.repertorios.filter(r => r.ids.includes(id)).map(r => () => conferir(sb.from('repertorios').update({ ids: r.ids.filter(x => x !== id) }).eq('id', r.id).select('id')));
    passos.push(() => conferir(sb.from('musicas').delete().eq('id', id).select('id')));
    if (await gravar(passos, '“' + t + '” foi excluída.')) { ui.rasc = null; ui.confirmar = null; ir('musicas'); }
  },

  'rep-novo': () => { ui.repRasc = { novo: true, id: novoId('rep'), nome: '', data: hoje(), ids: [] }; ui.repBusca = ''; ir('rep-editar'); },
  'rep-editar': v => { const r = R.repertorios.find(x => x.id === v); if (!r) return; ui.repRasc = clone(r); ui.repBusca = ''; ir('rep-editar'); },
  'rep-duplicar': v => { const r = R.repertorios.find(x => x.id === v); if (!r) return; ui.repRasc = { novo: true, id: novoId('rep'), nome: r.nome + ' (cópia)', data: hoje(), ids: r.ids.slice() }; ir('rep-editar'); },
  'rep-excluir': v => { ui.confirmar = 'rep:' + v; render(); },
  'rep-excluir-sim': async v => {
    if (await gravar([() => conferir(sb.from('repertorios').delete().eq('id', v).select('id'))], 'Repertório excluído.')) { ui.confirmar = null; render(); }
  },
  'rep-apresentar': v => { const r = R.repertorios.find(x => x.id === v); if (!r) return; const ids = r.ids.filter(porId); if (!ids.length) return; ui.voltarPara = ui.tela; apresentar(ids, 0, r.id); },
  'rep-cat': v => { ui.repCat = v; render(); },
  'seq-poe': v => { if (!ui.repRasc.ids.includes(v)) ui.repRasc.ids.push(v); refazSeq(); },
  'seq-tira': v => { ui.repRasc.ids.splice(Number(v), 1); refazSeq(); },
  'seq-sobe': v => { const i = Number(v), l = ui.repRasc.ids; if (i > 0) [l[i - 1], l[i]] = [l[i], l[i - 1]]; refazSeq(); },
  'seq-desce': v => { const i = Number(v), l = ui.repRasc.ids; if (i < l.length - 1) [l[i + 1], l[i]] = [l[i], l[i + 1]]; refazSeq(); },
  'rep-salvar': async () => {
    const r = ui.repRasc;
    if (!r.nome.trim()) { toast('Dê um nome ao repertório.'); $('#r-nome')?.focus(); return; }
    const reg = { id: r.id, nome: r.nome.trim(), data: r.data || null, ids: r.ids.slice() };
    if (await gravar([() => sb.from('repertorios').upsert(reg).select('id')], 'Repertório “' + reg.nome + '” salvo.')) { ui.repRasc = null; ir('repertorios'); }
  },

  emblema: async v => {
    if ((M.config.emblema || 'girassol') === v) return;
    if (await gravar([() => sb.from('ajustes').upsert({ chave: 'emblema', valor: v }).select('chave')], 'Emblema atualizado.')) render();
  },
  backup: () => {
    const dados = { musicas: { config: M.config, musicas: M.musicas.filter(m => m.id !== '__previa') }, repertorios: R };
    const url = URL.createObjectURL(new Blob([JSON.stringify(dados, null, 2)], { type: 'application/json' }));
    const a = document.createElement('a'); a.href = url; a.download = 'canticos-gela-' + hoje() + '.json';
    document.body.appendChild(a); a.click(); a.remove(); setTimeout(() => URL.revokeObjectURL(url), 5000);
  },
  'recuperar-outro': () => { linkEnviadoPara = ''; render(); },
  'ed-remover': v => { ui.confirmar = 'ed:' + v; render(); },
  'ed-remover-sim': async v => {
    if (await gravar([() => conferir(sb.from('editores').delete().eq('email', v).select('email'))], v + ' não é mais editor.')) { ui.confirmar = null; await carregarEditores(); }
  },
  'sair-conta': async () => { try { await sb.auth.signOut(); } catch (e) {} podeEditar = false; sessaoEmail = ''; toast('Você saiu da conta.'); ir('musicas'); },
  instalar: async () => {
    if (!instalar) return;
    const ev = instalar; instalar = null;
    try { ev.prompt(); await ev.userChoice; } catch (e) {}
    render();
  }
};
function refazSeq() { const s = $('#seq'), e = $('#escolha'); if (s) s.innerHTML = seqHTML(); if (e) e.innerHTML = escolhaHTML(); const h = $('.painel h2 span'); if (h) h.textContent = '(' + ui.repRasc.ids.length + ')'; salvarNav(); }

document.addEventListener('click', e => {
  const b = e.target.closest('[data-a]');
  if (!b || b.disabled) return;
  const f = acoes[b.dataset.a]; if (f) { e.preventDefault(); f(b.dataset.v); }
});
document.addEventListener('input', e => {
  const t = e.target;
  if (t.id === 'busca') { ui.busca = t.value; $('#grade').innerHTML = gradeHTML(); caberGrade(); salvarNav(); }
  else if (t.id === 'rep-busca') { ui.repBusca = t.value; $('#escolha').innerHTML = escolhaHTML(); }
  else if (t.dataset.campo && ui.rasc) { ui.rasc[t.dataset.campo] = t.value; salvarNav(); }
  else if (t.dataset.rep && ui.repRasc) { ui.repRasc[t.dataset.rep] = t.value; salvarNav(); }
});
document.addEventListener('change', e => {
  if (e.target.id !== 'f-arquivo') return;
  const f = e.target.files && e.target.files[0]; if (!f) return;
  const rd = new FileReader();
  rd.onload = () => {
    let ls = String(rd.result).replace(/\r\n/g, '\n').split('\n');
    while (ls.length && !ls[0].trim()) ls.shift();
    let titulo = ui.rasc.titulo, autor = ui.rasc.autor;
    if (ls.length > 1 && /^\(.*\)$/.test(ls[1].trim())) { titulo = tituloBonito(ls[0]); autor = ls[1].trim().slice(1, -1).trim(); ls = ls.slice(2); }
    else if (!titulo && f.name) titulo = tituloBonito(f.name.replace(/\.[^.]+$/, '').replace(/[-_]+/g, ' '));
    Object.assign(ui.rasc, { titulo, autor, letra: ls.join('\n').replace(/\n{3,}/g, '\n\n').trim() });
    render(); toast('Arquivo carregado. Confira e clique em Salvar.');
  };
  rd.readAsText(f, 'utf-8');
});
document.addEventListener('keydown', e => {
  if (ui.tela !== 'apresentar') return;
  if (e.target.closest && e.target.closest('input,textarea')) return;
  const k = e.key;
  const map = { ArrowRight: 'prox', PageDown: 'prox', ' ': 'prox', ArrowDown: 'prox', ArrowLeft: 'ant', PageUp: 'ant', ArrowUp: 'ant', Escape: 'sair', '+': 'maior', '=': 'maior', '-': 'menor', f: 'cheia', F: 'cheia', '0': 'col', '1': 'col', '2': 'col', '3': 'col' };
  const a = map[k]; if (!a) return;
  if (k === 'Escape' && document.fullscreenElement) return; // o navegador sai da tela cheia primeiro
  e.preventDefault(); acoes[a](a === 'col' ? k : undefined);
});
document.addEventListener('pointerdown', e => {
  if (ui.tela !== 'apresentar') return;
  const toque = e.pointerType === 'touch' || e.pointerType === 'pen';
  if (toque) ultimoToque = Date.now();
  if (e.target.closest('.show-barra')) { if (!toque) mostrarBarra(); return; }
  alternarBarra();
});
document.addEventListener('mousemove', () => { if (ui.tela === 'apresentar' && Date.now() - ultimoToque > 1200) mostrarBarra(); }, { passive: true });
document.addEventListener('visibilitychange', () => { if (ui.tela === 'apresentar' && document.visibilityState === 'visible') { try { navigator.wakeLock?.request('screen').catch(() => {}); } catch (e) {} } });

document.addEventListener('submit', async e => {
  const id = e.target.id;
  if (id === 'form-recuperar') {
    e.preventDefault();
    const email = $('#r-email').value.trim().toLowerCase();
    if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) { toast('Digite um e-mail válido.'); return; }
    ocupado(true);
    try {
      const lib = await sb.rpc('email_liberado', { e: email });
      if (lib.error) { toast(msgErro(lib.error)); return; }
      if (lib.data !== true) { toast('Este e-mail não está na lista de editores. Peça a um editor para incluir você em Ajustes.'); return; }
      const { error } = await sb.auth.signInWithOtp({ email, options: { shouldCreateUser: true, emailRedirectTo: location.origin + location.pathname } });
      if (error) {
        const t = String(error.message || '');
        toast(/rate|seconds|too many/i.test(t) ? 'Um link acabou de ser enviado. Espere um minuto antes de pedir outro.' : /not authorized|Signups not allowed/i.test(t) ? 'O envio de e-mails ainda não está configurado. Avise o responsável pelo app.' : msgErro(error));
        return;
      }
      linkEnviadoPara = email; render();
    } finally { ocupado(false); }
    return;
  }
  if (id === 'form-senha') {
    e.preventDefault();
    const a = $('#s-nova').value, b = $('#s-conf').value;
    if (a.length < 8) { toast('A senha precisa ter pelo menos 8 caracteres.'); return; }
    if (a !== b) { toast('As duas senhas estão diferentes. Digite de novo.'); return; }
    ocupado(true);
    try {
      const { error } = await sb.auth.updateUser({ password: a });
      if (error) { toast(/different|same/i.test(error.message) ? 'Escolha uma senha diferente da anterior.' : /weak|short/i.test(error.message) ? 'Senha fraca. Use mais caracteres, misturando letras e números.' : msgErro(error)); return; }
      toast('Senha salva. Use-a, com o seu e-mail, para entrar.'); ir(podeEditar ? 'musicas' : 'musicas');
    } finally { ocupado(false); }
    return;
  }
  if (id === 'form-editor') {
    e.preventDefault();
    const email = $('#ed-email').value.trim().toLowerCase();
    if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) { toast('Digite um e-mail válido.'); return; }
    if ((editores || []).some(x => x.toLowerCase() === email)) { toast('Esse e-mail já é editor.'); return; }
    if (await gravar([() => sb.from('editores').insert({ email }).select('email')], email + ' agora é editor. Avise a pessoa para fazer o primeiro acesso.')) await carregarEditores();
    return;
  }
  if (id !== 'form-entrar') return;
  e.preventDefault();
  const email = $('#e-email').value.trim(), senha = $('#e-senha').value;
  if (!email || !senha) { toast('Preencha o e-mail e a senha.'); return; }
  ocupado(true);
  try {
    const { error } = await sb.auth.signInWithPassword({ email, password: senha });
    if (error) { toast(/invalid/i.test(error.message) ? 'E-mail ou senha incorretos.' : msgErro(error)); return; }
    await verificarEditor();
    if (!podeEditar) { await sb.auth.signOut(); toast('Este e-mail não está liberado para editar. Fale com o responsável pelo app.'); return; }
    toast('Pronto, a edição está liberada.'); ir('musicas');
  } finally { ocupado(false); }
});

/* ---------- início ---------- */
async function carregar() {
  lerNav();
  if (ui.tela === 'apresentar') ui.ajuste = null;
  if (['entrar', 'recuperar', 'senha'].includes(ui.tela)) ui.tela = 'musicas';
  const c = sb ? lerCache() : null;
  if (c) { M = c.M; M.config = M.config || {}; R = c.R; }
  render();
  try {
    await Promise.race([baixarTudo(), new Promise((_, nao) => setTimeout(() => nao(new Error('tempo')), 8000))]);
  } catch (e) {
    offline = true;
    // primeira vez neste aparelho e sem conexão com o banco: mostra as músicas que vieram com o app
    if (!M) {
      try { const d = await fetch('dados-iniciais.json').then(r => r.json()); usarDados(d.musicas.musicas, d.repertorios.repertorios, d.musicas.config); }
      catch (e2) { erroCarga = 'Não foi possível buscar as músicas. Verifique a internet e tente de novo.'; }
    }
    if (sb) setTimeout(() => agendarAtualizacao(), 10000);
  }
  render();
  document.fonts?.ready?.then(() => { if (ui.tela === 'apresentar') ajustar(); else caberGrade(); });
  if (sb) {
    await verificarEditor();
    if (veioDoEmail && sessaoEmail) {
      history.replaceState(null, '', location.pathname);
      if (!podeEditar) { toast('Este e-mail não está liberado para editar.'); }
      else { ui.tela = 'senha'; render(); toast('Acesso confirmado. Agora crie sua senha.'); }
    } else if (erroDoEmail) {
      history.replaceState(null, '', location.pathname);
      toast(/expired|invalid/i.test(erroDoEmail) ? 'Este link expirou ou já foi usado. Peça um novo em Primeiro acesso ou esqueci minha senha.' : 'Não foi possível entrar pelo link. Peça um novo.');
    }
    // a biblioteca pede para não chamar o banco dentro deste aviso; por isso o setTimeout
    sb.auth.onAuthStateChange(() => setTimeout(verificarEditor, 0));
    sb.channel('gela').on('postgres_changes', { event: '*', schema: 'public' }, () => agendarAtualizacao()).subscribe();
    // ao voltar para o app (tela que dormiu, aba que ficou escondida), confere se há novidades
    document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'visible') agendarAtualizacao(); });
    window.addEventListener('online', () => agendarAtualizacao());
  }
}
window.addEventListener('beforeinstallprompt', e => { e.preventDefault(); instalar = e; if (ui.tela !== 'apresentar') render(); });
window.addEventListener('appinstalled', () => { instalar = null; toast('App instalado.'); });
if ('serviceWorker' in navigator && location.protocol !== 'file:') {
  window.addEventListener('load', () => navigator.serviceWorker.register('sw.js').catch(() => {}));
}
carregar();
})();
