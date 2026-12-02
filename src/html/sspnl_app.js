/*
 * SmartSupply - Painel de Compras · nova interface (Opção A - Cockpit)
 * sspnl_app.js: montagem da tela. Indicadores clicáveis no topo, filtros e parâmetros numa barra só, a grade de
 * produtos no centro e o detalhe do produto ao lado (gráfico, filiais, fornecedores, pedidos, movimentos, cálculo e
 * rótulos), com os carrinhos por fornecedor sempre visíveis na barra inferior.
 */
(function () {
  'use strict';
  const SS = window.SS, UI = window.UI, D = window.SSD, U = SS.U, esc = U.esc, I = UI.icon, $ = U.$;
  SS.init();
  UI.fillIcons();
  const KEY = 'cockpit';
  let prefs = UI.gridPrefs(KEY);
  let tab = 'resumo';
  const sub = { mov: 'entradas', ped: 'pedidos' };
  const work = $('#work');
  const GN = { cri: 'Críticos', alt: 'Alto', med: 'Médio', bai: 'Baixo', sem: 'Sem giro' };

  // ---------------------------------------------------------------- faixa superior
  function ctx() {
    const c = SS.ctx; const n = SS.st.filSel.length; const u = c.usuario || {};
    $('#ctx').innerHTML = `<span class="chip-ctx"><span class="dot"></span><b>${esc(c.empresa)}</b> · ${esc(c.filialAcesso)} ${esc(c.filialNome || '')}</span>
      <span class="chip-ctx">${n > 1 ? n + ' filiais na análise' : 'Análise: ' + esc(SS.st.filSel[0]) + ' ' + esc(SS.filNome(SS.st.filSel[0]))}${SS.entCent() ? ' · entrega centralizada' : ''}</span>
      <span class="chip-ctx hide-sm" title="Último cálculo de médias (U.C.M.) e último cálculo reverso (U.C.R.)">U.C.M. ${esc(c.ucm || 'N/A')} · U.C.R. ${esc(c.ucr || 'N/A')}</span>
      <span class="chip-ctx hide-sm">v${esc(String(c.versao || '').split(' ')[0])}</span>`;
    const nome = String(u.nome || u.cod || '');
    const ini = nome.split(' ').filter(Boolean).map(x => x[0]).slice(0, 2).join('').toUpperCase();
    $('#user').innerHTML = `<span class="avatar">${esc(ini || '?')}</span><span>${esc(nome.split(' ')[0] || '')}</span>`;
  }

  // ---------------------------------------------------------------- indicadores
  function kpis() {
    const k = SS.kpis(); const q = SS.st.quick;
    const t = (cls, ic, lbl, val, s, data, on, go) => `<button class="kpi ${cls} ${on ? 'on' : ''}" type="button" data-k="${data}"><div class="lbl">${I(ic)}${lbl}</div><div class="val">${val}</div><div class="sub">${s}</div>${go ? '<span class="go">' + I('arrowR') + '</span>' : ''}</button>`;
    $('#kpis').innerHTML =
      t('k-rup', 'alert', 'Risco de ruptura', U.n0(k.ruptura), 'estoque não cobre projeção + lead time', 'ruptura', q === 'ruptura') +
      t('k-sug', 'target', 'Sugestões de compra', U.n0(k.sugestoes), U.brl0(k.valorSug) + ' sugeridos', 'sugestao', q === 'sugestao') +
      t('k-min', 'zap', 'Abaixo do mínimo', U.n0(k.minimo), 'saldo menor que o estoque mínimo', 'minimo', q === 'minimo') +
      t('k-car', 'cart', 'Marcados', U.n0(k.carrinhoItens) + ' itens', U.brl0(k.carrinhoValor) + ' · ' + U.plural(k.fornecedores, 'fornecedor', 'fornecedores'), 'carrinho', q === 'carrinho') +
      t('k-prd', 'factory', 'Produção', U.n0(k.pas) + ' PAs', 'a produzir · gerar OPs', 'producao', false, true) +
      t('k-ale', 'doc', 'Documentos gerados', U.n0(k.docs), 'nesta sessão · imprimir e enviar', 'docs', false, true);
  }
  $('#kpis').addEventListener('click', e => {
    const b = e.target.closest('[data-k]'); if (!b) return; const k = b.dataset.k;
    if (k === 'producao' || k === 'docs') { UI.run(k); return; }
    SS.set({ quick: SS.st.quick === k ? 'todos' : k });
  });

  // ---------------------------------------------------------------- barra de filtros e parâmetros
  function toolbar() {
    $('#dias input').value = SS.st.dias;
    $('#diasAte').textContent = 'dias · até ' + U.dBR(SS.dataAlvo(SS.st.dias)) + (SS.cfg.TPDIAS === 'U' ? ' (úteis)' : '');
    const c = SS.counts();
    $('#giros').innerHTML = ['cri', 'alt', 'med', 'bai', 'sem'].map(g => `<button type="button" class="chip ${SS.st.giro[g] ? 'on' : 'off'}" data-g="${g}" title="${SS.GIRO[g]}: clique para mostrar/ocultar">${UI.giroDot(g)}${GN[g]} <span class="n">${U.n0(c.giro[g])}</span></button>`).join('');
    $('#quick').innerHTML = [['todos', 'Todos', c.todos], ['sugestao', 'Sugestões', c.sugestao], ['ruptura', 'Ruptura', c.ruptura], ['carrinho', 'Marcados', c.carrinho]].map(x => `<button type="button" data-q="${x[0]}" class="${SS.st.quick === x[0] ? 'on' : ''}">${x[1]} <span class="n">${U.n0(x[2])}</span></button>`).join('');
    $('#perfil').innerHTML = SS.perfisLst.map(p => `<option value="${esc(p.id)}" ${p.id === SS.st.perfil ? 'selected' : ''}>${esc(p.id)} - ${esc(p.desc)}</option>`).join('');
    const n = SS.st.filSel.length;
    $('#btnFiliais').innerHTML = I('branch') + (n > 1 ? n + ' filiais' : esc(SS.filNome(SS.st.filSel[0])));
    const fa = SS.filtrosAtivos();
    $('#btnFiltro').innerHTML = I(fa.some(f => f.k === 'ia') ? 'sparkles' : 'filter') + 'Filtro' + (fa.length ? ` <span class="badge blue">${fa.length}</span>` : '');
    const fb = $('#filterbar');
    fb.classList.toggle('hidden', !fa.length);
    fb.innerHTML = fa.length ? '<span class="tlbl">Filtros da análise</span>' + fa.map(f => `<button class="chip" type="button" data-rmf="${f.k}" title="Remover este filtro e atualizar a análise">${esc(f.t)} <span class="x">✕</span></button>`).join('') + '<button class="btn ghost sm" type="button" data-rmf="*">Limpar tudo</button>' : '';
  }
  const setDias = U.debounce(v => { D.busy('Recalculando para ' + v + ' dias…', () => SS.setDias(v)).then(res => { if (!res.ok) UI.erro(res); }); }, 600);
  $('#dias').addEventListener('click', e => { const b = e.target.closest('[data-d]'); if (!b) return; const v = U.clamp(SS.st.dias + (+b.dataset.d), 1, 360); $('#dias input').value = v; SS.st.dias = v; $('#diasAte').textContent = 'dias · até ' + U.dBR(SS.dataAlvo(v)); setDias(v); });
  $('#dias input').addEventListener('change', e => { const v = U.clamp(parseInt(e.target.value, 10) || SS.cfg.PRJEST || 30, 1, 360); SS.st.dias = v; setDias(v); });
  $('#giros').addEventListener('click', e => { const b = e.target.closest('[data-g]'); if (b) SS.toggleGiro(b.dataset.g); });
  $('#quick').addEventListener('click', e => { const b = e.target.closest('[data-q]'); if (b) SS.set({ quick: b.dataset.q }); });
  $('#perfil').addEventListener('change', e => { const id = e.target.value; D.busy('Recalculando com o perfil ' + id + '…', () => SS.setPerfil(id)).then(res => { if (res.ok) UI.toast('Sugestões recalculadas com o perfil ' + esc(SS.perfil(id).desc) + '.', 'ok'); else { UI.erro(res); toolbar(); } }); });
  // "Limpar tudo" (ou remover um filtro deixando a faixa muito grande) não pesquisa direto: abre a tela de filtro
  $('#filterbar').addEventListener('click', e => {
    const b = e.target.closest('[data-rmf]'); if (!b) return;
    const k = b.dataset.rmf === '*' ? null : b.dataset.rmf; const f = SS.filtroSem(k);
    if (!k || SS.filtroAmplo(f)) { D.limpaFiltros(k, f, b.textContent.replace('✕', '').trim()); return; }
    D.busy('Atualizando a análise…', () => SS.limpaFiltro(k)).then(res => { if (!res.ok) UI.erro(res); });
  });
  $('#busca').addEventListener('input', U.debounce(e => SS.set({ busca: e.target.value.trim() }), 180));

  // ---------------------------------------------------------------- grade
  const grid = UI.Grid($('#grid'), {
    prefs, rows: () => SS.view(),
    onDbl: () => { work.classList.remove('det-off'); },
    onMarkAll: () => UI.run('marcarTodos'),
    onPrefs: p => UI.saveGridPrefs(KEY, p)
  });
  function gfoot() {
    const v = SS.view(); const sug = v.filter(r => r.sug > 0);
    $('#gfoot').innerHTML = `<span><b>${U.n0(v.length)}</b> de ${U.n0(SS.rowsAll.length)} produtos</span><span><b>${U.n0(sug.length)}</b> com sugestão · <b>${U.brl0(U.sum(sug, r => r.valor))}</b></span>
      <span class="hide-sm">${['cri', 'alt', 'med', 'bai', 'sem'].map(g => UI.giroDot(g) + ' ' + GN[g]).join(' &nbsp; ')}</span><span class="sp"></span>
      <span class="hide-sm"><span class="lg-ed"></span> edita na grade · <span class="lg-cad"></span> grava no cadastro do produto · duplo clique, Enter ou digite para editar</span>`;
  }

  // ---------------------------------------------------------------- detalhe do produto
  const TABS = [['resumo', 'Resumo'], ['filiais', 'Filiais'], ['forn', 'Fornec.'], ['ped', 'Pedidos'], ['mov', 'Movim.'], ['calc', 'Cálculo'], ['rot', 'Rótulos']];
  function detail() {
    const cod = SS.st.focus; const r = cod && SS.row(cod);
    $('#dtabs').innerHTML = TABS.map(t => `<button type="button" data-t="${t[0]}" class="${tab === t[0] ? 'on' : ''}">${t[1]}${r ? tabBadge(t[0], r) : ''}</button>`).join('');
    const b = $('#dbody'); const keep = b.scrollTop;
    if (!r) { b.innerHTML = `<div class="det-empty"><div>${I('box')}<br><b>Selecione um produto</b><br><span>Clique numa linha da grade para ver indicadores, histórico, filiais, fornecedores, pedidos e o cálculo da sugestão.</span></div></div>`; return; }
    b.innerHTML = '';
    const head = document.createElement('div'); const body = document.createElement('div');
    if (tab !== 'resumo') { head.innerHTML = D.prodHead(r); b.appendChild(head); }
    b.appendChild(body);
    const segBox = (k, opts) => { const s = document.createElement('div'); s.className = 'seg det-sub'; s.innerHTML = opts.map(o => `<button type="button" data-s="${o[0]}" class="${sub[k] === o[0] ? 'on' : ''}">${o[1]}</button>`).join(''); s.addEventListener('click', e => { const x = e.target.closest('[data-s]'); if (x) { sub[k] = x.dataset.s; detail(); } }); body.appendChild(s); const h = document.createElement('div'); body.appendChild(h); return h; };
    switch (tab) {
      case 'resumo': D.panel.resumo(body, cod, { onChange: detail }); break;
      case 'filiais': D.panel.filiais(body, cod, { onDone: detail }); break;
      case 'forn': D.panel.fornecedores(body, cod, { onDone: detail }); break;
      case 'ped': { const h = segBox('ped', [['pedidos', 'Pedidos'], ['solic', 'Solicitações'], ['ops', 'OPs']]); D.panel[sub.ped](h, cod); break; }
      case 'mov': { const h = segBox('mov', [['entradas', 'Entradas'], ['saidas', 'Saídas'], ['empenhos', 'Empenhos'], ['kardex', 'Kardex']]); D.panel[sub.mov](h, cod); break; }
      case 'calc': D.panel.calculo(body, cod); break;
      case 'rot': D.panel.rotulos(body, cod, { onDone: detail }); break;
    }
    b.scrollTop = keep;
  }
  function tabBadge(t, r) {
    if (t === 'rot' && r.rotulos.length) return ' <span class="n">' + r.rotulos.length + '</span>';
    if (t === 'filiais' && SS.st.filSel.length > 1) return ' <span class="n">' + SS.st.filSel.length + '</span>';
    if (t === 'ped' && (r.comp || r.sol)) return ' <span class="n">•</span>';
    return '';
  }
  let detT = 0; let detCod = null;
  const scheduleDetail = force => { clearTimeout(detT); detT = setTimeout(() => { if (force || detCod !== SS.st.focus || tab === 'resumo') { detCod = SS.st.focus; detail(); } }, 60); };
  $('#dtabs').addEventListener('click', e => { const b = e.target.closest('[data-t]'); if (b) { tab = b.dataset.t; $('#dbody').scrollTop = 0; detail(); } });
  $('#btnDetClose').addEventListener('click', () => { work.classList.add('det-off'); requestAnimationFrame(() => grid.paint()); });
  const toTab = (t, s) => cod => { if (cod && cod !== SS.st.focus) { SS.setFocus(cod); grid.focusCod(cod); } tab = t; if (s) sub[s[0]] = s[1]; work.classList.remove('det-off'); $('#dbody').scrollTop = 0; detail(); };
  UI.override('fornecedores', toTab('forn'));
  UI.override('qtdFil', toTab('filiais'));
  UI.override('pedidosProd', toTab('ped', ['ped', 'pedidos']));
  UI.override('saidas', toTab('mov', ['mov', 'saidas']));
  UI.override('kardex', toTab('mov', ['mov', 'kardex']));
  UI.override('empenhos', toTab('mov', ['mov', 'empenhos']));
  UI.override('colunas', () => D.colunas(prefs, p => { prefs = p; UI.saveGridPrefs(KEY, p); grid.prefs = p; grid.renderHead(); grid.refresh(); }));
  UI.hooks.gotoProduct = function (cod) {
    const r = SS.row(cod); if (!r) return;
    if (!SS.view().some(x => x.cod === cod)) { SS.st.quick = 'todos'; SS.st.busca = ''; $('#busca').value = ''; SS.st.giro[r.giro] = true; SS.invalidate(); SS.emit('rows'); UI.toast('Filtros rápidos limpos para mostrar o produto.', 'info'); }
    SS.setFocus(cod); grid.refresh(); grid.focusCod(cod); work.classList.remove('det-off'); detail();
  };

  // divisória arrastável entre a grade e o detalhe
  (function () {
    const w = U.store.get('cockpit.detw'); if (w) work.style.setProperty('--det-w', w + 'px');
    $('#splitter').addEventListener('mousedown', e => {
      e.preventDefault(); const x0 = e.clientX; const w0 = $('#detail').offsetWidth;
      const mv = ev => { const nw = U.clamp(w0 - (ev.clientX - x0), 340, Math.min(900, innerWidth * .6)); work.style.setProperty('--det-w', nw + 'px'); };
      const up = () => { document.removeEventListener('mousemove', mv); document.removeEventListener('mouseup', up); U.store.set('cockpit.detw', $('#detail').offsetWidth); grid.paint(); };
      document.addEventListener('mousemove', mv); document.addEventListener('mouseup', up);
    });
  })();

  // ---------------------------------------------------------------- carrinhos (barra inferior) e fechamento em gaveta
  function dock() {
    const cs = SS.cartResumo(); const k = SS.kpis();
    $('#dock').innerHTML = `<button class="dbtn" data-a="producao" type="button">${I('factory')}Produção <b>${k.pas}</b></button><span class="lbl">Carrinhos</span>` +
      (cs.length ? cs.map(c => `<button class="cart-chip" data-key="${esc(c.key)}" type="button" title="Abrir o carrinho de ${esc(c.nome)}"><b>${esc(c.fantasia || c.nome)}</b><small>${c.itens} ${c.itens === 1 ? 'item' : 'itens'} · ${U.brl0(c.total)} · L.T. ${U.n0(c.ltCalc)}d${c.ltInf ? '/' + U.n0(c.ltInf) + 'd' : ''}</small></button>`).join('')
        : '<span class="empty-d">Marque produtos na grade (Espaço ou a caixa à esquerda) para montar os carrinhos por fornecedor.</span>') +
      `<div class="tot">Total nos carrinhos<b>${U.brl(k.carrinhoValor)}</b></div><button class="dbtn" data-a="docs" type="button">${I('doc')}Documentos gerados <b>${SS.st.docs.length}</b></button>`;
  }
  $('#dock').addEventListener('click', e => { const c = e.target.closest('[data-key]'); if (c) { openDrawer(c.dataset.key); return; } const a = e.target.closest('[data-a]'); if (a) UI.run(a.dataset.a); });
  function openDrawer(key) {
    $('#drawerOvl').classList.remove('hidden');
    const d = $('#drawer'); d.innerHTML = ''; const host = document.createElement('div'); d.appendChild(host);
    D.checkout(host, key, { onClose: closeDrawer, onKey: k => openDrawer(k) });
  }
  function closeDrawer() { $('#drawerOvl').classList.add('hidden'); $('#drawer').innerHTML = ''; UI.hooks.ctrlR = null; grid.el.focus(); }
  UI.hooks.openCart = openDrawer;
  UI.override('carrinhos', () => { const cs = SS.cartResumo(); if (cs.length === 1) openDrawer(cs[0].key); else D.run.carrinhos(); });
  $('#drawerOvl').addEventListener('mousedown', e => { if (e.target.id === 'drawerOvl') closeDrawer(); });
  document.addEventListener('keydown', e => { if (e.key === 'Escape' && !UI.topModal() && !$('#drawerOvl').classList.contains('hidden')) closeDrawer(); });

  // ---------------------------------------------------------------- botões
  const on = (id, fn) => $(id).addEventListener('click', fn);
  on('#btnPalette', () => UI.palette());
  on('#btnAlertas', () => UI.run('eventos'));
  on('#btnNotif', () => UI.run('notif'));
  on('#btnTema', () => UI.run('tema'));
  on('#btnAjuda', () => UI.run('atalhos'));
  on('#btnMais', e => UI.menuOutrasAcoes(e.currentTarget));
  on('#btnSair', () => UI.run('sair'));
  on('#btnFiliais', () => UI.run('filiais'));
  on('#btnFiltro', () => UI.run('filtro'));
  on('#btnMarcar', () => UI.run('marcarTodos'));
  on('#btnColunas', () => UI.run('colunas'));
  on('#btnExport', () => UI.run('exportar'));
  on('#btnRecalc', () => UI.run('recalc'));
  UI.hooks.key = e => { if (e.key === '/') { e.preventDefault(); $('#busca').focus(); } };
  UI.hooks.extraKeys = [['/', 'Filtrar a grade (busca rápida)']];

  // ---------------------------------------------------------------- reações às mudanças
  SS.on('rows', () => { grid.refresh(); kpis(); toolbar(); gfoot(); ctx(); scheduleDetail(true); });
  SS.on('cart', () => { dock(); kpis(); });
  SS.on('focus', cod => { const i = grid.rows.findIndex(r => r.cod === cod); if (i >= 0 && i !== grid.cur.r) { grid.cur.r = i; grid.paint(); } scheduleDetail(); });
  SS.on('cfg', () => { prefs = UI.gridPrefs(KEY); grid.prefs = prefs; grid.renderHead(); grid.refresh(); toolbar(); ctx(); });
  SS.on('docs', () => { dock(); kpis(); });
  SS.on('aviso', msg => UI.aviso('Entrega centralizada', '<p>' + esc(msg) + '</p>', ['OK'], 'warn'));

  ctx(); kpis(); toolbar(); gfoot(); dock(); detail();
  UI.keys();
  SS.Bridge.init().then(() => {
    document.documentElement.classList.add('ss-ok');
    // avisa o servidor de que a página está conectada (o vigia da janela só oferece o fechamento sem esse aviso)
    SS.api('ping', {}).catch(() => { });
    return D.abertura();
  }).then(() => {
    const first = SS.view()[0]; if (first && !SS.st.focus) { SS.setFocus(first.cod); grid.refresh(); }
    grid.el.focus();
  }).catch(e => {
    console.error(e);
    UI.aviso('Sem comunicação com o Protheus', '<p>' + esc(e.message || e) + '</p><p class="muted">Em instantes o Protheus vai oferecer o fechamento desta janela. Depois, abra a rotina novamente; persistindo, volte à interface clássica pelo parâmetro MV_X_PNC24 = 1.</p>', ['OK'], 'bad');
  });
})();
