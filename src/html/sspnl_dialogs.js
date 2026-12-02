/*
 * SmartSupply - Painel de Compras · nova interface (Opção A - Cockpit)
 * sspnl_dialogs.js: painéis do detalhe do produto e telas secundárias. Os dados vêm do AdvPL a cada abertura; as
 * telas que continuam na interface padrão do Protheus (cadastros, rotinas padrão e configurações) são abertas pela
 * ação "nativo" e, ao fechar, a página recebe os dados atualizados.
 */
(function (global) {
  'use strict';
  const SS = global.SS, UI = global.UI, U = SS.U, esc = U.esc, I = UI.icon;
  const D = { run: {}, panel: {}, saz: { tipo: null, qtd: null, fil: 'YY' } };

  const num = v => U.qty(v);
  const tblWrap = (head, body, foot, maxH) => `<div class="tbl-wrap"${maxH ? ` style="max-height:${maxH}"` : ''}><table class="tbl"><thead><tr>${head}</tr></thead><tbody>${body}</tbody>${foot ? `<tfoot><tr>${foot}</tr></tfoot>` : ''}</table></div>`;
  const emptyRow = (cols, msg) => `<tr><td colspan="${cols}"><div class="empty" style="padding:22px">${esc(msg)}</div></td></tr>`;
  const natBtn = (rotina, label, icon) => `<button class="btn sm" type="button" data-nat="${rotina}">${I(icon || 'out')}${esc(label)}</button>`;

  // sobreposição de espera enquanto o Protheus processa
  D.busy = function (msg, fnc) {
    const o = document.createElement('div'); o.className = 'ovl busy-ovl';
    o.innerHTML = `<div class="card busy-card"><span class="spin"></span><b>${esc(msg)}</b></div>`;
    document.body.appendChild(o);
    return Promise.resolve().then(fnc).finally(() => o.remove());
  };
  // telas padrão do Protheus abertas sobre a página
  D.nativo = function (rotina, cod, msg) {
    return D.busy(msg || 'Abrindo a tela do Protheus…', () => SS.nativo(rotina, cod)).then(res => { if (!res.ok && res.msg) UI.aviso('Atenção', esc(res.msg), ['OK'], 'warn'); return res; });
  };
  function bindNat(el, cod, after) {
    el.addEventListener('click', e => { const b = e.target.closest('[data-nat]'); if (!b || !el.contains(b)) return; D.nativo(b.dataset.nat, cod).then(() => { if (after) after(); }); });
  }
  function wrapModal(title, sub, icon, size, render, opts) {
    const m = UI.modal(Object.assign({ title, sub, icon, size: size || 'lg', footer: [{ label: 'Fechar' }] }, opts || {}));
    render(m.body, m);
    return m;
  }
  function prodSub(cod) { const r = SS.row(cod); return r ? `${esc(r.cod)} · ${esc(r.desc)}` : esc(cod); }

  // ================================================================ cabeçalho e indicadores do produto
  D.prodHead = function (r) {
    const pf = SS.perfil(SS.st.perfil);
    return `<div class="ph">
      <div class="ph-top">${UI.giroDot(r.giro)}<h3>${esc(r.desc)}</h3>${r.chk ? '<span class="pill info">' + I('cart') + (r.tipo === 'PA' ? ' na lista de produção' : ' no carrinho') + '</span>' : ''}</div>
      <div class="ph-meta"><span class="mono">${esc(r.cod)}</span><span>${esc(UI.tipoNome(r.tipo))}</span><span>${esc(r.um)}</span><span title="Índice de incidência: participação do produto nos documentos de saída do período">${SS.GIRO[r.giro]} · incidência ${U.n2(r.ind || 0)}%</span><span>Perfil ${esc(pf.id)}${pf.desc ? ' · ' + esc(pf.desc) : ''}</span>${r.origemCod === 'E' ? '<span class="pill warn">Análise reversa</span>' : ''}${UI.lblTags(r.rotulos)}</div>
    </div>`;
  };
  D.kpis = function (r) {
    const k = (lbl, val, sub, cls) => `<div class="kpi ${cls || ''}"><div class="lbl">${lbl}</div><div class="val">${val}</div><div class="sub">${sub || '&nbsp;'}</div></div>`;
    return `<div class="kpis-p">
      ${k('Sugestão de compra', num(r.sug) + ' <small>' + esc(r.um) + '</small>', r.sug > 0 ? U.brl(r.valor) + ' a ' + U.brl(r.precoNeg) : 'sem necessidade', 'accent')}
      ${k('Saldo atual', num(r.saldo), 'empenhado ' + num(r.emp) + ' · solic. ' + num(r.sol))}
      ${k('Consumo médio', U.n4(r.cons) + '<small>/dia</small>', 'índice de incidência ' + U.n2(r.ind || 0) + '%')}
      ${k('Duração do estoque', U.dias(r.dur) + ' <small>dias</small>', UI.dbar(r) + '<span style="font-size:11px">após a reposição: ' + U.dias(r.durPrv) + ' d</span>', r.risco ? 'bad' : '')}
      ${k('Lead time', num(r.lt) + ' <small>dias</small>', (SS.TPLT[r.tplt] || '') + (r.prevEnt ? ' · entrega ' + U.dBR(r.prevEnt) : ''))}
      ${k('Pedidos em aberto', num(r.comp), r.bloq ? num(r.bloq) + ' aguardando aprovação' : (r.ultEnt ? 'últ. entrada ' + U.dBR(r.ultEnt) : 'sem entradas'))}
      ${k('Estoque mín. / máx.', num(r.emin) + ' / ' + num(r.emax), r.abaixoMin ? '<span style="color:var(--bad)">saldo abaixo do mínimo</span>' : 'lote mín. ' + num(r.lm) + ' · emb. ' + num(r.qe))}
      ${k('Preço negociado', U.brl(r.precoNeg), 'último ' + U.brl(r.ultPreco) + ' · venda ' + U.brl(r.precoVenda))}
    </div>`;
  };
  D.porque = function (r) {
    const pf = SS.perfil(SS.st.perfil);
    const txt = r.origemCod === 'E' ? 'Matéria-prima calculada pela <b>análise reversa</b> de estruturas: demanda dos produtos acabados que a utilizam somada à venda direta, menos a posição disponível.'
      : `Calculado pela fórmula do perfil <b>${esc(pf.id)}${pf.desc ? ' - ' + esc(pf.desc) : ''}</b> para ${U.plural(SS.st.dias, 'dia', 'dias')} de projeção${SS.st.filSel.length > 1 ? ' (' + (SS.cfg.MODNEC === '2' ? 'Pool/Consolidado' : 'Individual por filial') + ')' : ''}, arredondado por lote mínimo, lote econômico e embalagem.`;
    return `<div class="why">${I('formula')}<div><b>Por que ${num(r.sug)} ${esc(r.um)}?</b> ${txt} <button class="btn ghost sm" data-act="sequencia" type="button">Ver passo a passo</button></div></div>`;
  };

  // ================================================================ painel: resumo (indicadores + gráfico + ações rápidas)
  D.panel.resumo = function (el, cod, o) {
    o = o || {};
    const r = SS.row(cod); if (!r) { el.innerHTML = '<div class="empty">Produto fora da análise.</div>'; return; }
    el.innerHTML = `${D.prodHead(r)}
      <div class="qa">
        <button class="btn ${r.chk ? '' : 'primary'}" data-act="marcar" type="button">${I('cart')}${r.chk ? 'Retirar' : (r.tipo === 'PA' ? 'Incluir na produção' : 'Colocar no carrinho')}</button>
        <button class="btn" data-act="qtdFil" type="button">${I('grid')}Qtde por filial</button>
        <button class="btn" data-act="fornecedores" type="button">${I('users')}Fornecedores <kbd>F4</kbd></button>
        <button class="btn" data-act="entradas" type="button">${I('inbox')}Entradas e preço <kbd>F6</kbd></button>
        <button class="btn" data-act="rotulos" type="button">${I('tag')}Rótulos <kbd>F7</kbd></button>
      </div>
      ${D.kpis(r)}${D.porque(r)}
      <div class="saz-host"></div>`;
    D.panel.sazonal(el.querySelector('.saz-host'), cod);
    bindProdActions(el, cod, o.onChange);
  };
  function bindProdActions(el, cod, onChange) {
    el.addEventListener('click', e => {
      const b = e.target.closest('[data-act]'); if (!b || !el.contains(b)) return;
      const a = b.dataset.act;
      if (a === 'marcar') UI.toggleMark(cod).then(() => { if (onChange) onChange(); });
      else UI.run(a, cod);
    });
  }
  D.bindProdActions = bindProdActions;

  // ================================================================ painel: gráfico de sazonalidade (fLoadAna)
  D.panel.sazonal = function (el, cod, o) {
    o = o || {};
    if (!D.saz.tipo) { D.saz.tipo = SS.cfg.TIPANA || '3'; D.saz.qtd = SS.cfg.QTDANA || 6; }
    let tok = 0;
    const draw = () => {
      const box = el.querySelector('.saz-chart'); const my = ++tok;
      box.innerHTML = UI.loading('Analisando o consumo…');
      SS.sazonal(cod, D.saz.tipo, D.saz.qtd, D.saz.fil).then(s => {
        if (my !== tok || !box.isConnected) return;
        const vals = (s.values || []).map(Number); const misto = D.saz.tipo === '4';
        box.innerHTML = vals.length ? UI.chart.bars(s.labels || [], vals, { h: o.h || 170, w: Math.max(280, box.clientWidth || 640), hl: 'last', avg: !misto, aria: 'Histórico de consumo' }) : '<div class="empty">Sem consumo no período.</div>';
        el.querySelector('.saz-unid').textContent = (s.unid ? s.unid + ' · ' : '') + (misto ? 'média diária de 12, 6 e 3 meses, mês anterior e mês atual — compare para ver se o produto está esquentando ou esfriando' : 'quantidade por período');
      }).catch(e => { if (box.isConnected) box.innerHTML = '<div class="empty">' + esc(e.message) + '</div>'; });
    };
    el.innerHTML = `<div class="saz">
      <div class="saz-bar"><b>${I('chart')} Histórico de consumo</b><span class="sp"></span>
        <div class="seg" role="tablist">${[['1', 'Diário'], ['2', 'Semanal'], ['3', 'Mensal'], ['4', 'Misto']].map(x => `<button type="button" data-t="${x[0]}" class="${D.saz.tipo === x[0] ? 'on' : ''}">${x[1]}</button>`).join('')}</div>
        <label class="row" style="gap:6px;font-size:12px" ${D.saz.tipo === '4' ? 'hidden' : ''} data-q title="Quantidade de períodos"><input class="input sm num fw" type="number" min="1" max="99" value="${D.saz.qtd}" aria-label="Quantidade de períodos"></label>
        <select class="select sm fw" data-f aria-label="Filial">${UI.filOpts(D.saz.fil, true)}</select>
      </div>
      <div class="saz-chart"></div><div class="saz-unid faint" style="font-size:11px"></div></div>`;
    el.querySelector('.seg').addEventListener('click', e => { const b = e.target.closest('button'); if (!b) return; D.saz.tipo = b.dataset.t; D.panel.sazonal(el, cod, o); });
    const q = el.querySelector('[data-q] input'); if (q) q.addEventListener('change', () => { D.saz.qtd = U.clamp(+q.value || 6, 1, 99); draw(); });
    el.querySelector('[data-f]').addEventListener('change', e => { D.saz.fil = e.target.value; draw(); });
    draw();
  };

  // ================================================================ painel: quantidades por filial (Qtde x Filial)
  D.panel.filiais = function (el, cod, o) {
    o = o || {};
    const r = SS.row(cod); if (!r) return;
    el.innerHTML = UI.loading('Lendo os dados por filial…');
    SS.detalhe(cod).then(d => {
      const fils = d.fil || []; const multi = SS.st.filSel.length > 1; const cent = SS.entCent(); const edita = multi && !cent && r.origemCod !== 'E';
      const tot = k => U.sum(fils, x => x[k] || 0);
      el.innerHTML = `
        ${multi ? `<div class="note" style="margin-bottom:10px">Modo de cálculo <b>${SS.cfg.MODNEC === '2' ? 'Pool/Consolidado' : 'Individual por filial'}</b> · entrega <b>${cent ? 'centralizada na filial ' + esc(SS.ctx.filialAcesso) : 'distribuída (um pedido por filial)'}</b>. ${cent ? 'Na entrega centralizada o total é ajustado direto na grade e rateado pela demanda.' : 'Ajuste a quantidade de cada filial antes de fechar o pedido.'}</div>` : ''}
        ${tblWrap(`<th>Filial</th><th class="r" style="width:110px">Comprar</th><th class="r">Cons./dia</th><th class="r">Média 12m</th><th class="r">Mês atual</th><th class="r">Saldo</th><th class="r">Empenho</th><th class="r">Comprado</th><th class="r">Duração</th><th class="r">Est. mín.</th><th class="r">Est. máx.</th><th>Origem mín/máx</th><th class="r">L.T.</th>`,
          fils.map(x => `<tr><td class="nowrap"><b>${esc(x.fil)}</b> ${esc(x.nome)}</td><td class="r">${edita ? `<input class="input sm num" data-f="${esc(x.fil)}" value="${U.numIn(x.nec)}">` : '<b>' + num(x.nec) + '</b>'}</td><td class="r">${U.n4(x.cons)}</td><td class="r">${U.n4(x.m12)}</td><td class="r">${num(x.atual)}</td><td class="r">${num(x.saldo)}</td><td class="r">${num(x.emp)}</td><td class="r">${num(x.comp)}</td><td class="r">${U.dias(x.dur)}</td><td class="r">${num(x.emin)}</td><td class="r">${num(x.emax)}</td><td><span class="pill ${x.orig === 'SBZ' ? 'info' : 'neutral'}" title="${x.orig === 'SBZ' ? 'Indicador de produto da filial' : 'Cadastro do produto (compartilhado)'}">${x.orig === 'SBZ' ? 'SBZ (filial)' : 'SB1 (produto)'}</span></td><td class="r">${num(x.lt)}</td></tr>`).join('') || emptyRow(13, 'Sem dados por filial.'),
          `<td>Total</td><td class="r" data-tot>${num(tot('nec'))}</td><td class="r">${U.n4(tot('cons'))}</td><td class="r">${U.n4(tot('m12'))}</td><td class="r">${num(tot('atual'))}</td><td class="r">${num(tot('saldo'))}</td><td class="r">${num(tot('emp'))}</td><td class="r">${num(tot('comp'))}</td><td></td><td class="r">${num(r.emin)}</td><td class="r">${num(r.emax)}</td><td class="faint" style="font-weight:normal">SB1 conta 1 vez</td><td></td>`)}
        <div class="row" style="margin-top:12px"><span class="faint" style="font-size:12px">${I('info').replace('<svg', '<svg style="width:14px;height:14px;vertical-align:-2px"')} Consumo do mês atual até hoje, para acompanhar a tendência sem esperar o mês fechar.</span><span class="sp"></span>
          ${r.origemCod !== 'E' ? `<button class="btn" data-act="calc" type="button">${I('undo')}Voltar ao calculado</button>` : ''}
          ${edita ? `<button class="btn primary" data-act="ok" type="button">${I('check')}Aplicar quantidades</button>` : ''}</div>`;
      el.oninput = e => { if (e.target.matches('input[data-f]')) { const t = U.sum(U.$$('input[data-f]', el), i => Math.max(0, U.parseNum(i.value) || 0)); el.querySelector('[data-tot]').textContent = num(t); } };
      el.onclick = e => {
        const b = e.target.closest('[data-act]'); if (!b) return;
        if (b.dataset.act === 'ok') {
          const v = {}; let bad = false; U.$$('input[data-f]', el).forEach(i => { const n = U.parseNum(i.value); if (isNaN(n) || n < 0) { bad = true; i.classList.add('err'); } else v[i.dataset.f] = n; });
          if (bad) { UI.toast('Há quantidades inválidas.', 'warn'); return; }
          D.busy('Aplicando as quantidades…', () => SS.qtdFil(cod, v)).then(res => { if (!res.ok) { UI.erro(res); return; } UI.toast('Quantidades por filial aplicadas.', 'ok'); if (o.onDone) o.onDone(); else D.panel.filiais(el, cod, o); });
        } else if (b.dataset.act === 'calc') {
          D.busy('Recalculando a sugestão…', () => SS.desfazer(cod)).then(res => { if (!res.ok) { UI.erro(res); return; } UI.toast('Sugestão recalculada.', 'ok'); if (o.onDone) o.onDone(); else D.panel.filiais(el, cod, o); });
        }
      };
    }).catch(e => { el.innerHTML = '<div class="empty">' + esc(e.message) + '</div>'; });
  };

  // ================================================================ painel: fornecedores do produto (F4)
  D.panel.fornecedores = function (el, cod, o) {
    o = o || {};
    const r = SS.row(cod); if (!r) return;
    el.innerHTML = UI.loading('Lendo os fornecedores do produto…');
    SS.detalhe(cod, true).then(d => {
      const lst = d.forn || [];
      el.innerHTML = `<div class="row" style="margin-bottom:10px"><span class="muted" style="font-size:12px">Preço pela tabela vigente do fornecedor ou pelo histórico de compras; lead time calculado pelo histórico de entregas (C) e informado no cadastro do fornecedor (I).</span></div>
        ${tblWrap('<th>Fornecedor</th><th>Cód. no fornecedor</th><th class="r">Preço</th><th class="r">L.T. calc.</th><th class="r">L.T. inf.</th><th></th><th></th>',
          lst.length ? lst.map(l => `<tr class="${l.atual ? 'sel' : ''}"><td><b>${esc(l.nome)}</b><br><small class="muted">${esc(l.forn)}/${esc(l.loja)}</small></td><td class="mono">${esc(l.codPrf || '—')}</td><td class="r">${U.brl(l.preco)}</td><td class="r">${num(l.ltCalc)} d</td><td class="r">${l.ltInf ? num(l.ltInf) + ' d' : '—'}</td><td>${l.atual ? '<span class="pill info">em uso</span>' : ''}</td><td class="r nowrap">${l.atual ? '' : `<button class="btn sm primary" data-use="${esc(l.forn)}|${esc(l.loja)}" type="button">Usar este</button> <button class="btn icon sm danger" title="Remover vínculo" data-rm="${esc(l.forn)}|${esc(l.loja)}" type="button">${I('trash')}</button>`}</td></tr>`).join('') : emptyRow(7, 'Nenhum fornecedor vinculado a este produto.'))}
        <div class="card" style="margin-top:12px;padding:10px 12px"><div class="row wrap" style="gap:8px"><b style="font-size:12px">Vincular outro fornecedor:</b><div class="search-in fw-lg"><span data-ic="search"></span><input data-busca placeholder="Código ou nome do fornecedor" aria-label="Buscar fornecedor"></div><span class="faint" style="font-size:11px">digite ao menos 2 letras</span></div><div data-res style="margin-top:8px"></div></div>`;
      UI.fillIcons(el);
      const res = el.querySelector('[data-res]');
      el.querySelector('[data-busca]').addEventListener('input', U.debounce(ev => {
        const t = ev.target.value.trim(); if (t.length < 2) { res.innerHTML = ''; return; }
        res.innerHTML = UI.loading('Buscando…');
        SS.fornBusca(t).then(fs => {
          res.innerHTML = fs.length ? tblWrap('<th>Fornecedor</th><th>Código</th><th class="r">L.T. inf.</th><th></th>', fs.map(f => `<tr><td><b>${esc(f.fantasia || f.nome)}</b><br><small class="muted">${esc(f.nome)}</small></td><td class="mono">${esc(f.forn)}/${esc(f.loja)}</td><td class="r">${f.lt ? num(f.lt) + ' d' : '—'}</td><td class="r"><button class="btn sm" data-use="${esc(f.forn)}|${esc(f.loja)}" type="button">${I('plus')}Vincular e usar</button></td></tr>`).join(''), '', '30vh') : '<div class="empty" style="padding:12px">Nenhum fornecedor encontrado.</div>';
        }).catch(e => { res.innerHTML = '<div class="empty">' + esc(e.message) + '</div>'; });
      }, 300));
      el.onclick = e => {
        const u = e.target.closest('[data-use]'); const rm = e.target.closest('[data-rm]');
        if (u) {
          const pr = u.dataset.use.split('|');
          D.busy('Trocando o fornecedor…', () => SS.trocaForn(cod, pr[0], pr[1])).then(x => {
            if (!x.ok) { UI.erro(x); return; }
            const n = SS.row(cod); UI.toast('Fornecedor de <b>' + esc(n ? n.desc : cod) + '</b> alterado para ' + esc(n ? n.fornNome : pr[0]) + '. Código no fornecedor e preço atualizados.', 'ok');
            if (o.onDone) o.onDone(); else D.panel.fornecedores(el, cod, o);
          });
        } else if (rm) {
          const pr = rm.dataset.rm.split('|');
          UI.confirm('Remover vínculo', 'Remover o vínculo do produto com o fornecedor <b>' + esc(pr[0]) + '/' + esc(pr[1]) + '</b>?', 'Remover', 'warn').then(ok => {
            if (!ok) return;
            SS.fornRemove(cod, pr[0], pr[1]).then(() => { UI.toast('Vínculo removido.', 'ok'); D.panel.fornecedores(el, cod, o); }).catch(err => UI.aviso('Atenção', esc(err.message), ['OK'], 'warn'));
          });
        }
      };
    }).catch(e => { el.innerHTML = '<div class="empty">' + esc(e.message) + '</div>'; });
  };

  // ================================================================ painéis: pedidos, solicitações, OPs, empenhos, entradas e saídas
  function listaPanel(el, acao, payload, render, carregando) {
    el.innerHTML = UI.loading(carregando || 'Consultando…');
    return SS.lista(acao, payload).then(d => { el.innerHTML = render(d); }).catch(e => { el.innerHTML = '<div class="empty">' + esc(e.message) + '</div>'; });
  }
  const pedSit = x => x.bloq ? '<span class="pill warn">Aguardando aprovação</span>' : (x.saldo < x.qtd ? '<span class="pill info">Parcial</span>' : '<span class="pill ok">Liberado</span>');
  D.panel.pedidos = function (el, cod) {
    listaPanel(el, 'pedidos', { cod }, d => {
      const lst = d.lista || []; const hoje = d.hoje || SS.hoje;
      return `<div class="row" style="margin-bottom:8px"><span class="muted" style="font-size:12px">Itens de pedidos de compra em aberto nas filiais analisadas.</span><span class="sp"></span>${natBtn('pedidos', 'Alterar / excluir pedidos', 'edit')}</div>` +
        tblWrap('<th>Pedido</th><th>Filial</th><th>Fornecedor</th><th>Emissão</th><th>Entrega</th><th class="r">Qtde</th><th class="r">Saldo</th><th class="r">Preço</th><th>Situação</th>',
          lst.length ? lst.map(x => `<tr><td class="mono">${esc(x.num)}/${esc(x.item)}</td><td>${esc(x.fil)}</td><td>${esc(x.fornNome)}</td><td>${U.dBR(x.emissao)}</td><td class="${x.entrega < hoje ? 'neg' : ''}">${U.dBR(x.entrega)}${x.entrega < hoje ? ' (atrasado)' : ''}</td><td class="r">${num(x.qtd)}</td><td class="r">${num(x.saldo)}</td><td class="r">${U.brl(x.preco)}</td><td>${pedSit(x)}</td></tr>`).join('') : emptyRow(9, 'Nenhum pedido de compra em aberto para este produto.'));
    }, 'Consultando os pedidos em aberto…');
    bindNat(el, cod, () => D.panel.pedidos(el, cod));
  };
  D.panel.solic = function (el, cod) {
    listaPanel(el, 'solic', { cod }, d => {
      const lst = d.lista || [];
      return `<div class="row" style="margin-bottom:8px"><span class="muted" style="font-size:12px">Solicitações de compra sem pedido nas filiais analisadas.</span><span class="sp"></span>${natBtn('solic', 'Excluir solicitações', 'edit')}</div>` +
        tblWrap('<th>Solicitação</th><th>Filial</th><th>Emissão</th><th>Necessidade</th><th>Solicitante</th><th class="r">Qtde</th><th class="r">Saldo</th>',
          lst.length ? lst.map(s => `<tr><td class="mono">${esc(s.num)}/${esc(s.item)}</td><td>${esc(s.filEnt || s.fil)}</td><td>${U.dBR(s.emissao)}</td><td>${U.dBR(s.necessidade)}</td><td>${esc(s.solicitante)}</td><td class="r">${num(s.qtd)}</td><td class="r">${num(s.saldo)}</td></tr>`).join('') : emptyRow(7, 'Nenhuma solicitação de compra em aberto para este produto.'));
    }, 'Consultando as solicitações…');
    bindNat(el, cod, () => D.panel.solic(el, cod));
  };
  D.panel.ops = function (el, cod) {
    listaPanel(el, 'ops', { cod }, d => {
      const lst = d.lista || [];
      return `<div class="row" style="margin-bottom:8px"><span class="muted" style="font-size:12px">Ordens de produção em aberto nas filiais analisadas.</span><span class="sp"></span>${natBtn('ops', 'Abrir OPs em aberto', 'factory')}</div>` +
        tblWrap('<th>OP</th><th>Filial</th><th>Emissão</th><th>Entrega</th><th class="r">Qtde</th><th class="r">Produzido</th><th class="r">Saldo</th>',
          lst.length ? lst.map(op => `<tr><td class="mono">${esc(op.num)}</td><td>${esc(op.fil)}</td><td>${U.dBR(op.emissao)}</td><td>${U.dBR(op.entrega)}</td><td class="r">${num(op.qtd)}</td><td class="r">${num(op.quje)}</td><td class="r">${num(op.qtd - op.quje)}</td></tr>`).join('') : emptyRow(7, 'Nenhuma ordem de produção em aberto para este produto.'));
    }, 'Consultando as OPs…');
    bindNat(el, cod, () => D.panel.ops(el, cod));
  };
  D.panel.empenhos = function (el, cod) {
    listaPanel(el, 'empenhos', { cod }, d => {
      const lst = d.lista || [];
      return `<div class="row" style="margin-bottom:8px"><span class="muted" style="font-size:12px">${d.emsatu ? 'O empenho é descontado do saldo disponível no cálculo (parâmetro interno).' : 'O empenho não é descontado do saldo no cálculo (parâmetro interno).'}</span></div>` +
        tblWrap('<th>Documento</th><th>Tipo</th><th>Data</th><th>Produto pai</th><th>Armazém</th><th>Endereço</th><th class="r">Qtde</th>',
          lst.length ? lst.map(x => `<tr><td class="mono">${esc(x.num)}/${esc(x.item)}</td><td>${x.tipo === '2' ? 'Ordem de produção' : 'Pedido de venda'}</td><td>${U.dBR(x.data)}</td><td>${x.prodPai ? esc(x.prodPai) + ' ' + esc(x.descPai) : '—'}</td><td>${esc(x.local)}</td><td>${esc(x.endereco || '—')}</td><td class="r">${num(x.qtd)}</td></tr>`).join('') : emptyRow(7, 'Sem empenhos para este produto.'),
          lst.length ? `<td colspan="6">Total empenhado</td><td class="r">${num(U.sum(lst, x => x.qtd))}</td>` : '');
    }, 'Consultando os empenhos…');
  };
  D.panel.entradas = function (el, cod) {
    listaPanel(el, 'entradas', { cod }, d => {
      const lst = d.lista || [];
      return `<div class="row" style="margin-bottom:8px"><span class="muted" style="font-size:12px">Últimas notas fiscais de entrada (compras) nas filiais analisadas.</span><span class="sp"></span>${natBtn('entradas', 'Conferência e formação de preço (F6)', 'target')}</div>` +
        tblWrap('<th>Nota</th><th>Filial</th><th>Fornecedor</th><th>Digitação</th><th class="r">Qtde</th><th class="r">Custo un.</th><th class="r">Total</th>',
          lst.length ? lst.map(x => `<tr><td class="mono">${esc(x.nf)}/${esc(x.serie)}</td><td>${esc(x.fil)}</td><td>${esc(x.fornNome)}</td><td>${U.dBR(x.data)}</td><td class="r">${num(x.qtd)}</td><td class="r">${U.brl(x.custo)}</td><td class="r">${U.brl(x.total)}</td></tr>`).join('') : emptyRow(7, 'Nenhuma entrada de compra para este produto.'), '', '50vh');
    }, 'Consultando as entradas…');
    bindNat(el, cod, () => D.panel.entradas(el, cod));
  };
  D.panel.saidas = function (el, cod) {
    listaPanel(el, 'saidas', { cod }, d => {
      const lst = d.lista || []; const tot = U.sum(lst, x => x.qtd);
      return `<div class="row" style="margin-bottom:8px"><span class="muted" style="font-size:12px">Vendas e consumo de produção de ${U.dBR(d.de)} a ${U.dBR(d.ate)} (período de análise dos parâmetros internos): <b>${num(tot)}</b> no período.</span><span class="sp"></span>${natBtn('saidas', 'Tela completa de saídas', 'out')}</div>` +
        tblWrap('<th>Tipo</th><th>Filial</th><th>Documento</th><th>Data</th><th>Cliente / origem</th><th>Armazém</th><th class="r">Qtde</th>',
          lst.length ? lst.map(x => `<tr><td>${x.tipo === 'P' ? 'Produção' : 'Venda'}</td><td>${esc(x.fil)}</td><td class="mono">${esc(x.doc)}</td><td>${U.dBR(x.data)}</td><td>${esc(x.cliente)}</td><td>${esc(x.local)}</td><td class="r">${num(x.qtd)}</td></tr>`).join('') : emptyRow(7, 'Sem saídas no período.'), '', '50vh');
    }, 'Consultando as saídas…');
    bindNat(el, cod, () => D.panel.saidas(el, cod));
  };
  D.panel.kardex = function (el, cod) {
    el.innerHTML = `<div class="note">O kardex é a consulta padrão do Protheus, com todos os movimentos e o saldo dia a dia do produto.</div><div class="row" style="margin-top:10px">${natBtn('kardex', 'Abrir o kardex do produto', 'list')}</div>`;
    bindNat(el, cod);
  };

  // ================================================================ painel: cálculo da sugestão
  D.panel.calculo = function (el, cod) {
    const r = SS.row(cod); if (!r) return;
    const pf = SS.perfil(SS.st.perfil);
    const lin = (a, b) => `<tr><td>${a}</td><td class="r">${b}</td></tr>`;
    el.innerHTML = `<div class="note" style="margin-bottom:10px">${r.origemCod === 'E' ? 'Matéria-prima com sugestão da <b>análise reversa</b> de estruturas.' : 'Sugestão calculada pela fórmula do perfil <b>' + esc(pf.id) + (pf.desc ? ' - ' + esc(pf.desc) : '') + '</b>.'} A sequência completa, com os valores de cada variável, a fórmula aplicada e cada arredondamento (lote mínimo, lote econômico, embalagem), fica na tela de sequência de cálculo.</div>
      ${tblWrap('<th>Variável</th><th class="r">Valor</th>', [
        lin('Dias de projeção', num(SS.st.dias)), lin('Lead time (' + esc(SS.TPLT[r.tplt] || r.tplt || '') + ')', num(r.lt) + ' d'),
        lin('Saldo atual', num(r.saldo)), lin('Empenhado', num(r.emp)), lin('Consumo médio diário', U.n4(r.cons)),
        lin('Pedidos de compra em aberto', num(r.comp)), lin('Quantidade bloqueada', num(r.bloq)), lin('Solicitações em aberto', num(r.sol)), lin('Em produção', num(r.prod)),
        lin('Estoque mínimo / máximo', num(r.emin) + ' / ' + num(r.emax)), lin('Lote mínimo / lote econômico / embalagem', num(r.lm) + ' / ' + num(r.le) + ' / ' + num(r.qe)),
        lin('<b>Sugestão de compra</b>', '<b>' + num(r.sug) + ' ' + esc(r.um) + '</b>')].join(''))}
      <div class="row" style="margin-top:12px">${natBtn('sequencia', 'Ver a sequência de cálculo completa', 'formula')}</div>`;
    bindNat(el, cod);
  };

  // ================================================================ painel: rótulos do produto
  D.panel.rotulos = function (el, cod, o) {
    const r = SS.row(cod); if (!r) return;
    el.innerHTML = `<div class="row wrap" style="gap:6px;margin-bottom:12px">${r.rotulos.length ? UI.lblTags(r.rotulos) : '<span class="muted">Produto sem rótulos.</span>'}</div>
      <div class="note">Rótulos ajudam a separar produtos por assunto (ex.: promoção, descontinuado, comprar com o representante). O vínculo segue o compartilhamento do cadastro de produtos e os rótulos podem ser usados como filtro da análise.</div>
      <div class="row" style="margin-top:10px">${natBtn('rotulos', 'Gerenciar rótulos do produto (F7)', 'tag')}</div>`;
    bindNat(el, cod, () => { D.panel.rotulos(el, cod, o); if (o && o.onDone) o.onDone(); });
  };

  // ================================================================ ações dos produtos (modais) e telas do Protheus
  D.run.fornecedores = cod => wrapModal('Fornecedores do produto', prodSub(cod), 'users', 'lg', (b, m) => D.panel.fornecedores(b, cod, { onDone: () => m.close() }));
  D.run.qtdFil = cod => wrapModal('Quantidades por filial', prodSub(cod), 'grid', 'xl', (b, m) => D.panel.filiais(b, cod, { onDone: () => m.close() }));
  D.run.empenhos = cod => wrapModal('Empenhos do produto', prodSub(cod), 'lock', 'lg', b => D.panel.empenhos(b, cod));
  D.run.pedidosProd = cod => wrapModal('Pedidos em aberto do produto', prodSub(cod), 'truck', 'xl', b => D.panel.pedidos(b, cod));
  D.run.saidas = cod => wrapModal('Saídas do produto', prodSub(cod), 'out', 'xl', b => D.panel.saidas(b, cod));
  D.run.entradas = cod => D.nativo('entradas', cod, 'Abrindo os documentos de entrada…');
  D.run.rotulos = cod => D.nativo('rotulos', cod, 'Abrindo os rótulos do produto…');
  D.run.sequencia = cod => D.nativo('sequencia', cod, 'Abrindo a sequência de cálculo…');
  D.run.kardex = cod => D.nativo('kardex', cod, 'Abrindo o kardex…');
  D.run.manut = cod => D.nativo('manut', cod, 'Abrindo o cadastro do produto…');
  D.run.mrp = cod => D.nativo('mrp', cod, 'Removendo do MRP…');
  D.run.marcar = cod => UI.toggleMark(cod);
  D.run.perfis = () => D.nativo('perfis', '', 'Abrindo os perfis de cálculo…');
  D.run.parametros = () => D.nativo('parametros', '', 'Abrindo os parâmetros internos…').then(res => { if (res.ok && res.ctx) UI.toast('Parâmetros atualizados. Clique em Atualizar (F5) para recalcular a análise com eles.', 'info'); });
  D.run.layoutPed = () => D.nativo('layout', '', 'Abrindo o layout do pedido…');
  D.run.notif = () => D.nativo('notif', '', 'Abrindo a central de notificações…');
  D.run.cadNotif = () => D.nativo('cadNotif', '', 'Abrindo o cadastro de notificações…');
  D.run.assistente = () => D.nativo('assistente', '', 'Abrindo o assistente de configuração…');
  D.run.producao = () => D.nativo('producao', '', 'Abrindo a produção…');
  D.run.eventos = () => D.nativo('eventos', '', 'Abrindo os alertas de ruptura…');
  D.run.solicPend = () => D.nativo('solic', '', 'Abrindo as solicitações pendentes…');
  D.run.opsPend = () => D.nativo('ops', '', 'Abrindo as OPs em aberto…');
  D.run.exportar = () => D.nativo('exportar', '', 'Preparando a exportação…');
  D.run.impVinc = () => D.nativo('impVinc', '', 'Abrindo a importação…');
  D.run.impInd = () => D.nativo('impInd', '', 'Abrindo a importação…');
  D.run.tema = () => UI.theme();

  D.run.marcarTodos = function () {
    const cods = SS.view().filter(r => r.sug > 0 && !r.chk).map(r => r.cod);
    if (!cods.length) { UI.toast('Nenhum produto novo com sugestão neste filtro.', 'info'); return; }
    UI.confirm('Marcar produtos', 'Colocar nos carrinhos (ou na lista de produção) os <b>' + U.n0(cods.length) + '</b> produtos com sugestão exibidos na grade?', 'Marcar').then(ok => {
      if (!ok) return;
      D.busy('Marcando ' + U.plural(cods.length, 'produto', 'produtos') + '…', () => SS.markAll(cods, true)).then(res => {
        if (!res.ok) { UI.erro(res); return; }
        UI.toast(U.plural(res.n || 0, 'produto marcado', 'produtos marcados') + '.' + (res.sem ? ' ' + U.plural(res.sem, 'produto ficou', 'produtos ficaram') + ' de fora (sem fornecedor ou sem quantidade).' : ''), res.n ? 'ok' : 'info');
      });
    });
  };
  D.run.desmarcarTodos = () => UI.confirm('Esvaziar carrinhos', 'Retirar todos os produtos dos carrinhos e da lista de produção?', 'Esvaziar', 'warn').then(ok => {
    if (ok) D.busy('Esvaziando os carrinhos…', () => SS.unmarkAll()).then(res => { if (res.ok) UI.toast('Carrinhos esvaziados.', 'ok'); else UI.erro(res); });
  });
  D.run.recalc = () => SS.st.semFiltro ? D.run.filtro('trad', false, { sub: 'A grade está limpa, sem pesquisa. Escolha os produtos que entram na análise.' }) : SS.carga().then(res => { if (res.ok) UI.toast('Análise atualizada com ' + U.n0(SS.rowsAll.length) + ' produtos.', 'ok'); else UI.erro(res); });
  D.run.salvar = () => SS.api('salvar', {}).then(d => UI.toast(esc(d.msg || 'Processo salvo.'), 'ok')).catch(e => UI.aviso('Atenção', esc(e.message), ['OK'], 'warn'));

  // ================================================================ filtro de produtos (tradicional e por IA)
  D.run.filtroIA = () => D.run.filtro('ia');
  // opc.base: filtros para preencher a tela no lugar dos atuais; opc.sub: subtítulo da tela
  D.run.filtro = function (aba, inicial, opc) {
    opc = opc || {};
    return new Promise(resolve => {
      const f = Object.assign({ rot: { todos: true, ids: [], sem: true } }, opc.base || SS.st.filtros || {});
      let tab = aba === 'ia' && SS.cfg.IAFILTRO ? 'ia' : 'trad'; let rot = Object.assign({}, f.rot); let feito = false;
      const m = UI.modal({ title: 'Filtro de seleção de produtos', sub: opc.sub || 'Defina quais produtos entram na análise de compra.', icon: 'filter', size: 'md', onClose: () => { if (!feito) resolve(false); } });
      const rotTxt = () => rot.todos ? 'Todos os produtos (sem filtro de rótulo)' : (rot.ids.length + ' rótulo(s)' + (rot.sem ? ' + produtos sem rótulo' : ''));
      const draw = () => {
        m.body.innerHTML = `${SS.cfg.IAFILTRO ? `<div class="seg" style="margin-bottom:12px"><button type="button" data-tab="trad" class="${tab === 'trad' ? 'on' : ''}">${I('filter')}Filtro tradicional</button><button type="button" data-tab="ia" class="${tab === 'ia' ? 'on' : ''}">${I('sparkles')}Descrever com IA</button></div>` : ''}
          ${tab === 'trad' ? `<div class="fgrid">
            <label class="fld span2"><span>Nome do produto contém (use * como coringa e ! para excluir palavras)</span><input class="input" data-k="nome" value="${esc(f.nome || '')}" autofocus></label>
            <label class="fld"><span>Tipos de produto (separados por /)</span><span class="inp-f3"><input class="input" data-k="tipos" value="${esc(f.tipos || SS.cfg.TIPOS || '')}">${UI.f3Btn('tipo')}</span></label>
            <label class="fld"><span>Grupo de produto</span><span class="inp-f3"><input class="input" data-k="grupo" value="${esc(f.grupo || '')}">${SS.cfg.F3GRUPO ? UI.f3Btn('grupo') : ''}</span></label>
            <label class="fld"><span>Fornecedor (código)</span><span class="inp-f3"><input class="input" data-k="forn" value="${esc(f.forn || '')}">${UI.f3Btn('forn')}</span></label>
            <label class="fld"><span>Loja</span><input class="input" data-k="loja" value="${esc(f.loja || '')}"></label>
            <label class="fld"><span>Produto (código começa com)</span><span class="inp-f3"><input class="input" data-k="prod" value="${esc(f.prod || '')}">${UI.f3Btn('prod')}</span></label>
            ${SS.cfg.GPTP ? `<label class="fld"><span>Grupo de preço</span><input class="input" data-k="gptp" value="${esc(f.gptp || '')}"></label>` : ''}
            <div class="fld span2"><span>Rótulos</span><div class="row" style="gap:8px"><span class="muted" data-rottxt>${esc(rotTxt())}</span><span class="sp"></span><button class="btn sm" type="button" data-rot>${I('tag')}Escolher rótulos</button></div></div>
          </div>` : `<div class="col" style="gap:10px">
            <label class="fld"><span>Descreva com suas palavras os produtos que quer analisar</span><textarea class="input" data-ia rows="3" placeholder="Ex.: chapas MDF 15mm da Fibraplac com estoque abaixo do mínimo" autofocus>${esc(f.iaTexto || '')}</textarea></label>
            <div data-iares></div></div>`}`;
        UI.fillIcons(m.body);
        m.setFooter(tab === 'trad'
          ? [{ label: 'Limpar campos', click: () => { U.$$('[data-k]', m.body).forEach(i => { i.value = i.dataset.k === 'tipos' ? (SS.cfg.TIPOS || '') : ''; }); rot = { todos: true, ids: [], sem: true }; m.body.querySelector('[data-rottxt]').textContent = rotTxt(); return false; } }, '|', { label: 'Cancelar' }, { label: 'Aplicar filtro', cls: 'primary', icon: 'check', click: () => aplicar() }]
          : [ '|', { label: 'Cancelar' }, { label: 'Interpretar', cls: 'primary', icon: 'sparkles', click: () => interpretar() }]);
      };
      const aplicar = () => {
        const v = {}; U.$$('[data-k]', m.body).forEach(i => { v[i.dataset.k] = i.value.trim(); }); v.rot = rot;
        const amplo = (v.nome || '').length < 3 && !v.forn && !v.grupo && !v.prod;
        const segue = amplo ? UI.confirm('Faixa de dados muito grande', 'Você está pesquisando uma faixa de dados muito grande, está certo(a) de que deseja prosseguir?', 'Prosseguir', 'warn') : Promise.resolve(true);
        return segue.then(ok => {
          if (!ok) return false;
          feito = true; m.close();
          return D.busy('Analisando os produtos…', () => SS.acao('filtro', SS.filtroPayload(v))).then(res => { if (!res.ok) UI.erro(res); resolve(true); return true; });
        });
      };
      const interpretar = () => {
        const txt = (m.body.querySelector('[data-ia]').value || '').trim(); const out = m.body.querySelector('[data-iares]');
        if (!txt) { UI.toast('Descreva o filtro desejado antes de confirmar.', 'warn'); return false; }
        out.innerHTML = UI.loading('Interpretando com a IA…');
        return SS.api('iaInterp', { texto: txt }).then(d => {
          out.innerHTML = `<div class="card" style="padding:12px"><b>Entendi assim:</b> ${esc(d.explicacao || '')}<div class="muted" style="margin-top:6px;font-size:12px">${d.fornome ? 'Fornecedor: ' + esc(d.fornome) + ' · ' : ''}Tipos de produto: ${esc(d.tipos || 'todos')}</div><details style="margin-top:8px"><summary class="muted" style="cursor:pointer;font-size:12px">Ver a expressão SQL</summary><pre class="pre">${esc(d.where ? 'WHERE ' + d.where : 'Nenhuma condição adicional: o filtro utiliza apenas fornecedor e/ou tipos de produto.')}</pre></details></div>`;
          m.setFooter(['|', { label: 'Ajustar', click: () => { out.innerHTML = ''; draw(); return false; } }, { label: 'Aplicar', cls: 'primary', icon: 'check', click: () => { feito = true; m.close(); return D.busy('Analisando os produtos…', () => SS.acao('iaAplica', {})).then(res => { if (!res.ok) UI.erro(res); resolve(true); return true; }); } }]);
          return false;
        }).catch(e => { out.innerHTML = '<div class="note warn">' + esc(e.message) + '</div>'; return false; });
      };
      m.body.addEventListener('click', e => {
        const t = e.target.closest('[data-tab]'); if (t) { tab = t.dataset.tab; draw(); return; }
        const b3 = e.target.closest('[data-f3]'); if (b3) {
          const ch = b3.dataset.f3; const inp = b3.parentElement.querySelector('input');
          UI.f3(ch).then(r => {
            if (!r.ok) { inp.focus(); return; }
            if (ch === 'tipo') { const l = inp.value.split('/').map(x => x.trim()).filter(Boolean); if (l.indexOf(r.valor) < 0) l.push(r.valor); inp.value = l.join('/'); }
            else inp.value = r.valor;
            if (ch === 'forn') { const lj = m.body.querySelector('[data-k="loja"]'); if (lj) lj.value = r.loja || ''; }
            if (r.desc) UI.toast(esc(r.valor) + ' · ' + esc(r.desc), 'info');
            inp.focus();
          });
          return;
        }
        if (e.target.closest('[data-rot]')) D.rotFiltro(rot, nv => { rot = nv; const x = m.body.querySelector('[data-rottxt]'); if (x) x.textContent = rotTxt(); });
      });
      if (inicial) m.data.inicial = true;
      draw();
    });
  };
  // "Limpar tudo" dos filtros da análise (k vazio) ou remoção de um filtro que deixaria a faixa de produtos muito
  // grande: em vez de pesquisar direto, abre a tela de filtro. Aplicando, segue o filtro escolhido; cancelando o
  // "Limpar tudo", a grade fica vazia sem pesquisa; cancelando a remoção de um filtro, nada muda
  D.limpaFiltros = function (k, f, rotulo) {
    const sub = k ? 'Sem o filtro “' + rotulo + '” a análise ficaria muito ampla e demorada. Ajuste os filtros e aplique, ou cancele para manter a análise como está.'
      : 'Os filtros voltaram ao padrão. Ajuste e aplique o filtro, ou cancele para limpar a grade sem pesquisar.';
    return D.run.filtro('trad', false, { base: k ? f : SS.filtroPadrao(), sub }).then(ok => {
      if (ok || k) return;
      return D.busy('Limpando a grade…', () => SS.filtroVazio()).then(res => { if (res.ok) UI.toast('Grade limpa, sem pesquisa. Use o botão Filtro para escolher os produtos da análise.', 'info'); else UI.erro(res); });
    });
  };
  D.rotFiltro = function (cur, cb) {
    const all = SS.rotulosLst;
    const m = UI.modal({ title: 'Rótulos da análise', sub: 'Com tudo marcado não há filtro, inclusive para rótulos criados depois.', icon: 'tag', size: 'sm', top: true });
    m.body.innerHTML = `<div class="rot-list"><label class="rot-it"><input type="checkbox" data-sem ${cur.todos || cur.sem ? 'checked' : ''}><b>Produtos sem rótulo</b></label>${all.map(l => `<label class="rot-it"><input type="checkbox" data-id="${l.id}" ${cur.todos || (cur.ids || []).indexOf(+l.id) >= 0 ? 'checked' : ''}><span class="lbl-tag${SS.palDark(l.cor) ? ' dark-txt' : ''}" style="background:${SS.palHex(l.cor)}">${esc(l.nome)}</span></label>`).join('')}</div>`;
    m.setFooter([{ label: 'Marcar todos', click: () => { U.$$('input', m.body).forEach(i => { i.checked = true; }); return false; } }, '|', { label: 'Cancelar' }, { label: 'Confirmar', cls: 'primary', click: () => {
      const ids = U.$$('[data-id]', m.body).filter(i => i.checked).map(i => +i.dataset.id); const sem = m.body.querySelector('[data-sem]').checked;
      cb(ids.length === all.length && sem ? { todos: true, ids: [], sem: true } : { todos: false, ids, sem });
    } }]);
  };

  // ================================================================ filiais da análise
  D.run.filiais = function () {
    const sel = new Set(SS.st.filSel);
    const m = UI.modal({ title: 'Filiais da análise', sub: 'A escolha fica guardada para o seu usuário nesta empresa e filial de acesso.', icon: 'branch', size: 'sm' });
    m.body.innerHTML = `<div class="rot-list">${SS.filiais.map(F => `<label class="rot-it"><input type="checkbox" data-f="${esc(F.cod)}" ${sel.has(F.cod) ? 'checked' : ''}><b>${esc(F.cod)}</b> ${esc(F.nome)}<span class="sp"></span>${F.cod === SS.ctx.filialAcesso ? '<span class="pill info">filial de acesso</span>' : ''}<span class="pill ${F.usaSBZ ? 'ok' : 'neutral'}" title="Parâmetro MV_ARQPROD da filial">${F.usaSBZ ? 'SBZ' : 'SB1'}</span></label>`).join('')}</div>
      <div class="row" style="margin-top:10px;gap:6px"><button class="btn sm" data-q="atual" type="button">Só a filial atual</button><button class="btn sm" data-q="todas" type="button">Todas</button></div>
      <div class="note" style="margin-top:10px">Cálculo multi-filial: <b>${SS.cfg.MODNEC === '2' ? 'Pool/Consolidado' : 'Individual por filial'}</b> · entrega <b>${SS.cfg.ENTCEN === '2' ? 'centralizada na filial de acesso' : 'distribuída'}</b>.</div>`;
    m.body.addEventListener('click', e => { const q = e.target.closest('[data-q]'); if (!q) return; U.$$('[data-f]', m.body).forEach(i => { i.checked = q.dataset.q === 'todas' || i.dataset.f === SS.ctx.filialAcesso; }); });
    m.setFooter(['|', { label: 'Cancelar' }, { label: 'Aplicar', cls: 'primary', icon: 'check', click: () => {
      const fils = U.$$('[data-f]', m.body).filter(i => i.checked).map(i => i.dataset.f);
      if (!fils.length) { UI.toast('Selecione pelo menos uma filial.', 'warn'); return false; }
      m.close();
      D.busy('Analisando ' + U.plural(fils.length, 'filial', 'filiais') + '…', () => SS.setFiliais(fils)).then(res => { if (!res.ok) UI.erro(res); else UI.toast('Análise atualizada para ' + U.plural(fils.length, 'filial', 'filiais') + '.', 'ok'); });
      return false;
    } }]);
  };

  // ================================================================ colunas da grade
  D.colunas = function (prefs, onSave) {
    const p = prefs.map(x => Object.assign({}, x));
    const m = UI.modal({ title: 'Colunas da grade', sub: 'Mostre, esconda, renomeie, reordene e defina a largura das colunas (também dá para arrastar a borda do título na grade).', icon: 'columns', size: 'lg' });
    const draw = () => {
      m.body.innerHTML = `<div class="tbl-wrap" style="max-height:56vh"><table class="tbl"><thead><tr><th style="width:40px"></th><th>Coluna</th><th>Título exibido</th><th class="r" style="width:150px">Largura (px)</th><th class="r" style="width:90px">Ordem</th></tr></thead><tbody>${p.map((x, i) => { const c = SS.col(x.id); return c ? `<tr><td><input type="checkbox" data-v="${i}" ${x.hide ? '' : 'checked'}></td><td>${esc(c.t)}${c.edit ? ' <span class="pill neutral" style="font-size:10px">editável</span>' : ''}</td><td><input class="input sm" data-t="${i}" value="${esc(x.t || '')}" placeholder="${esc(c.t)}"></td><td class="r nowrap"><div class="stepper sm w-step" data-wi="${i}"><button type="button" data-wd="-10" aria-label="Diminuir">−</button><input type="text" inputmode="numeric" data-w="${i}" value="${x.w || c.w}" aria-label="Largura de ${esc(c.t)} em pixels"><button type="button" data-wd="10" aria-label="Aumentar">+</button></div></td><td class="r nowrap"><button class="btn icon sm" data-up="${i}" type="button" title="Subir">${I('chevU')}</button><button class="btn icon sm" data-dn="${i}" type="button" title="Descer">${I('chevD')}</button></td></tr>` : ''; }).join('')}</tbody></table></div>`;
    };
    m.body.addEventListener('click', e => {
      const up = e.target.closest('[data-up]'), dn = e.target.closest('[data-dn]');
      if (up) { const i = +up.dataset.up; if (i > 0) { [p[i - 1], p[i]] = [p[i], p[i - 1]]; draw(); } }
      if (dn) { const i = +dn.dataset.dn; if (i < p.length - 1) { [p[i + 1], p[i]] = [p[i], p[i + 1]]; draw(); } }
      const wd = e.target.closest('[data-wd]'); if (wd) { const box = wd.closest('[data-wi]'); const i = +box.dataset.wi; const inp = box.querySelector('[data-w]'); const nw = U.clamp((parseInt(inp.value, 10) || SS.col(p[i].id).w) + (+wd.dataset.wd), 40, 800); inp.value = nw; p[i].w = nw; }
    });
    m.body.addEventListener('change', e => {
      const v = e.target.closest('[data-v]'); if (v) p[+v.dataset.v].hide = !v.checked;
      const t = e.target.closest('[data-t]'); if (t) p[+t.dataset.t].t = t.value.trim();
      const w = e.target.closest('[data-w]'); if (w) { const i = +w.dataset.w; const nw = U.clamp(parseInt(w.value, 10) || SS.col(p[i].id).w, 40, 800); w.value = nw; p[i].w = nw; }
    });
    m.setFooter([{ label: 'Restaurar padrão', click: () => { onSave(SS.COLS.map(c => ({ id: c.id, w: c.w, hide: false, t: '' }))); } }, '|', { label: 'Cancelar' }, { label: 'Salvar', cls: 'primary', click: () => onSave(p) }]);
    draw();
  };

  // ================================================================ carrinho do fornecedor (fechamento)
  D.checkout = function (el, key, o) {
    o = o || {};
    let car = null; let fil = null; let selCod = null;
    el.innerHTML = UI.loading('Abrindo o carrinho…');
    const apply = res => {
      if (!res) return;
      if (res.carrinho) car = res.carrinho;
      if (!res.ok && res.msg) UI.erro(res);
      if (!car || !car.fils || !car.fils.length) { if (o.onClose) o.onClose(); UI.toast('O carrinho ficou vazio.', 'info'); return; }
      if (!car.fils.some(x => x.fil === fil)) fil = car.fils[0].fil;
      draw();
    };
    SS.carAbrir(key).then(d => { car = d.carrinho; fil = car.fils[0] ? car.fils[0].fil : null; draw(); }).catch(e => { el.innerHTML = '<div class="empty">' + esc(e.message) + '</div>'; });
    const ed = id => (car.editaveis || []).indexOf(id) >= 0;
    // campos acrescentados ou trocados no carrinho pelo ponto de entrada PEPNC01 (car.extras; valores em it.x)
    const xcols = () => car.extras || [];
    const xnum = (c, v) => Number(v || 0).toLocaleString('pt-BR', { minimumFractionDigits: c.dec || 0, maximumFractionDigits: c.dec || 0 });
    const xfmt = (c, v) => {
      const o = (c.opc || []).find(x => x.v === String(v)); if (o) return o.t;
      if (c.tp === 'N') return xnum(c, v);
      if (c.tp === 'D') return v ? U.dBR(v) : '';
      if (c.tp === 'L') return v ? 'Sim' : 'Não';
      return v === undefined || v === null ? '' : String(v);
    };
    const xcell = (it, c) => {
      const v = (it.x || {})[c.id]; const at = `data-it="${esc(it.cod)}" data-c="${esc(c.id)}" data-x="1"`;
      if (!c.ed) return `<td class="${c.tp === 'N' ? 'r' : ''}">${esc(xfmt(c, v))}</td>`;
      if ((c.opc || []).length) return `<td><select class="select sm" ${at}>${c.opc.some(o => o.v === String(v)) ? '' : '<option value=""></option>'}${c.opc.map(o => `<option value="${esc(o.v)}" ${o.v === String(v) ? 'selected' : ''}>${esc(o.t)}</option>`).join('')}</select></td>`;
      if (c.tp === 'L') return `<td class="c"><input type="checkbox" ${at} ${v ? 'checked' : ''}></td>`;
      if (c.tp === 'N') return `<td class="r"><input class="input sm num" ${at} value="${U.numIn(v || 0)}"></td>`;
      if (c.tp === 'D') return `<td class="r"><input class="input sm" type="date" ${at} value="${esc(v || '')}"></td>`;
      return `<td><input class="input sm" ${at} value="${esc(v === undefined || v === null ? '' : String(v))}" ${c.tam ? `maxlength="${c.tam}"` : ''} style="min-width:${U.clamp((c.tam || 12) * 7, 80, 260)}px"></td>`;
    };
    const draw = () => {
      const h = car.cab; const F = car.fils.find(x => x.fil === fil) || car.fils[0]; const t = F.totais; const pc = car.tpDoc === '1';
      const outros = SS.cartResumo().filter(c => c.key !== car.key);
      const cell = (it, id, campo, val, cls) => ed(id) ? `<td class="r"><input class="input sm num ${cls || ''}" data-it="${esc(it.cod)}" data-c="${id}" value="${campo === 'date' ? esc(val) : U.numIn(val)}" ${campo === 'date' ? 'type="date"' : ''}></td>` : `<td class="r">${campo === 'date' ? U.dBR(val) : (campo === 'brl' ? U.n2(val) : num(val))}</td>`;
      el.innerHTML = `<div class="co">
        <div class="co-head"><div class="grow"><div class="muted" style="font-size:11px;text-transform:uppercase;letter-spacing:.5px">${pc ? 'Pedido de compra' : 'Solicitação de compra'}${car.entCent ? ' · entrega centralizada na filial ' + esc(SS.ctx.filialAcesso) : ''}</div><h2>${esc(car.fantasia || car.nome)}</h2><div class="muted" style="font-size:12px">${esc(car.forn)}/${esc(car.loja)} · ${esc(car.nome)}</div></div>
          ${outros.length ? `<select class="select sm fw-lg" data-outro aria-label="Outro carrinho"><option value="">Outros carrinhos (${outros.length})…</option>${outros.map(c => `<option value="${esc(c.key)}">${esc(c.fantasia || c.nome)} · ${U.brl0(c.total)}</option>`).join('')}</select>` : ''}
          <button class="btn icon ghost" type="button" data-fechar title="Fechar (Esc)">${I('x')}</button></div>
        <div class="co-cab card"><div class="fgrid co-grid">
          <label class="fld"><span>Emissão</span><input class="input" type="date" data-h="emissao" value="${esc(h.emissao)}"></label>
          ${pc ? `<label class="fld"><span>Condição de pagamento</span><span class="inp-f3"><input class="input" data-h="cond" value="${esc(h.cond)}" title="${esc(h.condDesc)}">${UI.f3Btn('cond')}</span></label>
          <label class="fld"><span>&nbsp;</span><input class="input" value="${esc(h.condDesc)}" readonly tabindex="-1"></label>
          <label class="fld"><span>Contato</span><input class="input" data-h="contato" value="${esc(h.contato)}"></label>
          <label class="fld span2"><span>E-mail do fornecedor</span><input class="input" data-h="email" value="${esc(h.email)}"></label>
          <label class="fld"><span>Tipo de frete</span><select class="select" data-h="frete"><option value="C" ${h.frete === 'C' ? 'selected' : ''}>CIF</option><option value="F" ${h.frete === 'F' ? 'selected' : ''}>FOB</option><option value="S" ${h.frete === 'S' ? 'selected' : ''}>Sem frete</option></select></label>
          ${car.usaFrete ? `<label class="fld"><span>Valor do frete</span><input class="input num" data-h="valFrete" value="${U.numIn(h.valFrete)}" ${h.frete === 'S' ? 'disabled' : ''}></label><label class="fld"><span>% do frete</span><input class="input num" data-h="percFrete" value="${U.numIn(h.percFrete)}" ${h.frete === 'S' ? 'disabled' : ''}></label>` : ''}
          ${(h.frete === 'C' && car.usaTrCif) || (h.frete === 'F' && car.usaTrFob) ? `<label class="fld"><span>${h.frete === 'C' ? 'Transportadora' : 'Fornecedor transportador'}</span><span class="inp-f3"><input class="input" data-h="transp" value="${esc(h.transp)}">${UI.f3Btn(h.frete === 'C' ? 'transpC' : 'transpF')}</span></label>${h.frete === 'F' ? `<label class="fld"><span>Loja</span><input class="input" data-h="transLj" value="${esc(h.transLj)}"></label>` : ''}<label class="fld"><span>&nbsp;</span><input class="input" value="${esc(h.transNome)}" readonly tabindex="-1"></label>` : ''}
          <label class="fld"><span>Desconto (R$)</span><input class="input num" data-h="desconto" value="${U.numIn(h.desconto)}"></label>` :
          `<label class="fld"><span>Comprador</span><span class="inp-f3"><input class="input" data-h="comprador" value="${esc(h.comprador)}">${UI.f3Btn('comprador')}</span></label>`}
        </div></div>
        ${car.fils.length > 1 ? `<div class="tabs co-tabs">${car.fils.map(x => `<button type="button" data-fil="${esc(x.fil)}" class="${x.fil === fil ? 'on' : ''}">${esc(x.fil)} · ${esc(x.nome)} <span class="n">${x.itens.length}</span></button>`).join('')}</div>` : `<div class="muted" style="font-size:12px;margin:8px 0">Filial ${esc(F.fil)} · ${esc(F.nome)}</div>`}
        <div class="row" style="gap:8px;margin:6px 0"><span class="muted" style="font-size:12px">Clique numa linha e use <kbd>Ctrl+R</kbd> (ou o botão) para replicar uma coluna para todos os itens desta filial.</span><span class="sp"></span><select class="select sm fw" data-repcol aria-label="Coluna a replicar">${[['QUANT', 'Quantidade'], ['PRECO', 'Preço'], ['DATPRF', 'Entrega'], ['C7_LOCAL', 'Armazém'], ['C7_IPI', '% IPI']].concat(xcols().map(c => [c.id, c.t])).filter(c => ed(c[0])).map(c => `<option value="${c[0]}">${c[1]}</option>`).join('')}</select><button class="btn sm" type="button" data-rep>${I('layers')}Replicar</button></div>
        ${tblWrap(`<th>Produto</th><th>UM</th><th class="r">Qtde</th><th class="r">Preço</th><th class="r">Total</th><th class="r">Entrega</th><th class="r">Arm.</th><th class="r">% IPI</th>${car.usaSeg ? '<th class="r">Qtde 2ª UM</th><th class="r">Preço 2ª UM</th>' : ''}${car.usaObs ? '<th>Observação</th>' : ''}${xcols().map(c => `<th class="${c.tp === 'N' ? 'r' : ''}">${esc(c.t)}</th>`).join('')}<th></th>`,
          F.itens.map(it => `<tr data-row="${esc(it.cod)}" class="${it.cod === selCod ? 'sel' : ''}"><td><b>${esc(it.cod)}</b> ${esc(it.desc)}</td><td>${esc(it.um)}</td>${cell(it, 'QUANT', 'n', it.qtd)}${cell(it, 'PRECO', 'brl', it.preco)}${cell(it, 'TOTAL', 'brl', it.total)}${cell(it, 'DATPRF', 'date', it.entrega)}${ed('C7_LOCAL') ? `<td class="r"><span class="inp-f3 sm"><input class="input sm" style="width:58px" data-it="${esc(it.cod)}" data-c="C7_LOCAL" value="${esc(it.local)}">${UI.f3Btn('local')}</span></td>` : `<td class="r">${esc(it.local)}</td>`}${cell(it, 'C7_IPI', 'n', it.ipi)}${car.usaSeg ? cell(it, 'QTSEGUM', 'n', it.qtSeg || 0) + cell(it, 'VALSEGUM', 'brl', it.valSeg || 0) : ''}${car.usaObs ? `<td><input class="input sm" data-it="${esc(it.cod)}" data-c="OBS" value="${esc(it.obs)}" placeholder="—"></td>` : ''}${xcols().map(c => xcell(it, c)).join('')}<td class="r"><button class="btn icon sm danger" type="button" data-del="${esc(it.cod)}" title="Remover do carrinho desta filial">${I('trash')}</button></td></tr>`).join(''), '', '42vh')}
        <div class="co-foot">
          <div class="co-tot"><span>Itens <b>${U.brl(t.itens)}</b></span><span>IPI <b>${U.brl(t.ipi)}</b></span>${pc ? `<span>Frete <b>${U.brl(t.frete)}</b></span><span>Desconto <b>${U.brl(t.desconto)}</b></span>` : ''}<span>Qtde 1ª UM <b>${num(t.qtd1)}</b></span>${car.usaSeg ? `<span>Qtde 2ª UM <b>${num(t.qtd2)}</b></span>` : ''}<span class="big">Total ${car.fils.length > 1 ? 'da filial' : ''} <b>${U.brl(t.total)}</b></span>${car.fils.length > 1 ? `<span class="big">Total do carrinho <b>${U.brl(car.total)}</b></span>` : ''}</div>
          <div class="row" style="gap:8px">${!pc ? '<label class="row" style="gap:6px;font-size:12px"><input type="checkbox" data-wf checked> Notificar o comprador por workflow</label>' : ''}<span class="sp"></span><button class="btn" type="button" data-fechar>Fechar</button><button class="btn primary" type="button" data-gerar>${I('send')}${pc ? 'Gerar pedido' + (car.fils.length > 1 ? 's' : '') : 'Gerar solicitaç' + (car.fils.length > 1 ? 'ões' : 'ão')}</button></div>
        </div></div>`;
    };
    const cab = (k, v) => { const c = {}; c[k] = v; return SS.carCab(car.key, c, k === 'percFrete' ? 'perc' : 'valor').then(apply); };
    el.addEventListener('change', e => {
      const hEl = e.target.closest('[data-h]'); if (hEl) { const k = hEl.dataset.h; const v = ['valFrete', 'percFrete', 'desconto'].indexOf(k) >= 0 ? U.parseNum(hEl.value) || 0 : hEl.value; cab(k, v); return; }
      const iEl = e.target.closest('[data-it]'); if (iEl) {
        const c = iEl.dataset.c; let v = iEl.value;
        if (['QUANT', 'PRECO', 'TOTAL', 'C7_IPI', 'QTSEGUM', 'VALSEGUM'].indexOf(c) >= 0) { v = U.parseNum(v); if (isNaN(v) || v < 0) { UI.toast('Informe um número válido.', 'warn'); draw(); return; } }
        if (iEl.dataset.x) {
          const xc = xcols().find(x => x.id === c) || {};
          if (xc.tp === 'N') { v = String(v).trim() === '' ? 0 : U.parseNum(v); if (isNaN(v)) { UI.toast('Informe um número válido.', 'warn'); draw(); return; } }
          else if (xc.tp === 'L') v = iEl.checked;
        }
        const go = extra => SS.carItem(car.key, fil, iEl.dataset.it, c, v, extra).then(apply);
        if (c === 'C7_IPI') UI.aviso('Alíquota de IPI', 'Gostaria de alterar também a alíquota padrão de IPI do produto?', ['Só neste pedido', 'Também no produto']).then(i => go(i === 1 ? { ipiPadrao: true } : {}));
        else go();
        return;
      }
      const ou = e.target.closest('[data-outro]'); if (ou && ou.value && o.onKey) o.onKey(ou.value);
    });
    el.addEventListener('click', e => {
      const b3 = e.target.closest('[data-f3]'); if (b3) {
        const ch = b3.dataset.f3; const inp = b3.parentElement.querySelector('input');
        UI.f3(ch).then(r => {
          if (!r.ok) { inp.focus(); return; }
          if (inp.dataset.it) { SS.carItem(car.key, fil, inp.dataset.it, inp.dataset.c, r.valor).then(apply); return; }
          const c = {}; c[inp.dataset.h] = r.valor;
          if (ch === 'transpF') c.transLj = r.loja || '';
          SS.carCab(car.key, c, 'valor').then(apply);
        });
        return;
      }
      const tr = e.target.closest('tr[data-row]'); if (tr && !e.target.closest('button')) { selCod = tr.dataset.row; U.$$('tr[data-row]', el).forEach(x => x.classList.toggle('sel', x === tr)); }
      const fb = e.target.closest('[data-fil]'); if (fb) { fil = fb.dataset.fil; selCod = null; draw(); return; }
      if (e.target.closest('[data-fechar]')) { if (o.onClose) o.onClose(); return; }
      const del = e.target.closest('[data-del]'); if (del) {
        const it = (car.fils.find(x => x.fil === fil) || {}).itens.find(x => x.cod === del.dataset.del);
        UI.confirm('Remover item', 'Confirma a remoção do produto <b>' + esc(it ? it.desc : del.dataset.del) + '</b> do carrinho desta filial?', 'Remover', 'warn').then(ok => { if (ok) SS.carDel(car.key, fil, del.dataset.del).then(apply); });
        return;
      }
      if (e.target.closest('[data-rep]')) replica();
      if (e.target.closest('[data-gerar]')) gerar();
    });
    const replica = () => {
      if (!selCod) { UI.toast('Clique na linha cujo valor será replicado.', 'warn'); return; }
      const col = el.querySelector('[data-repcol]').value; const nome = el.querySelector('[data-repcol] option:checked').textContent;
      UI.confirm('Replicar coluna', 'Replicar <b>' + esc(nome) + '</b> do item ' + esc(selCod) + ' para todos os itens desta filial?', 'Replicar').then(ok => { if (ok) SS.carRep(car.key, fil, selCod, col).then(apply); });
    };
    UI.hooks.ctrlR = replica;
    const gerar = (entCenOk) => {
      const wfEl = el.querySelector('[data-wf]'); const wf = wfEl ? wfEl.checked : false;
      D.busy(car.tpDoc === '1' ? 'Gerando o pedido de compra…' : 'Gerando a solicitação de compra…', () => SS.carGerar(car.key, entCenOk, wf)).then(res => {
        if (res.confirmar) { UI.aviso('Entrega centralizada', '<p>' + esc(res.confirmar) + '</p>', ['Gerar mesmo assim', 'Cancelar'], 'warn').then(i => { if (i === 0) gerar(true); }); return; }
        if (!res.ok) { UI.erro(res, 'Não foi possível gerar'); return; }
        (res.docs || []).forEach(d => SS.st.docs.unshift(d));
        SS.emit('docs');
        if (o.onClose) o.onClose();
        D.posGeracao(res);
      });
    };
  };
  D.posGeracao = function (res) {
    const docs = res.docs || []; if (!docs.length) { UI.toast('Processo concluído.', 'ok'); return; }
    const pc = docs[0].tipo === 'PC';
    const m = UI.modal({ title: pc ? 'Pedido de compra gerado' : 'Solicitação de compra gerada', icon: 'check', tone: 'ok', size: 'md' });
    m.body.innerHTML = tblWrap('<th>Documento</th><th>Filial</th><th>Fornecedor</th><th class="r">Itens</th><th class="r">Total</th><th></th>', docs.map((d, i) => `<tr><td class="mono"><b>${d.tipo} ${esc(d.num)}</b></td><td>${esc(d.fil)}</td><td>${esc(d.nome)}</td><td class="r">${d.itens}</td><td class="r">${U.brl(d.total)}</td><td class="r nowrap">${d.tipo === 'PC' ? `<button class="btn sm" data-pr="${i}" type="button">${I('print')}Imprimir</button>${res.envMail ? ` <button class="btn sm" data-ml="${i}" type="button">${I('mail')}E-mail</button>` : ''}` : ''}</td></tr>`).join(''));
    m.body.addEventListener('click', e => { const p = e.target.closest('[data-pr]'), ml = e.target.closest('[data-ml]'); if (p) D.imprimir(docs[+p.dataset.pr]); if (ml) D.email(docs[+ml.dataset.ml]); });
    m.setFooter(['|', { label: 'Fechar', cls: 'primary' }]);
  };
  D.imprimir = d => D.busy('Preparando a impressão do pedido ' + d.num + '…', () => SS.api('pedImp', { fil: d.fil, num: d.num })).catch(e => UI.aviso('Atenção', esc(e.message), ['OK'], 'warn'));
  D.email = d => D.busy('Enviando o pedido ' + d.num + ' por e-mail…', () => SS.api('pedMail', { fil: d.fil, num: d.num })).then(() => UI.toast('E-mail do pedido ' + esc(d.num) + ' processado.', 'ok')).catch(e => UI.aviso('Atenção', esc(e.message), ['OK'], 'warn'));
  D.run.carrinhos = function () {
    const cs = SS.cartResumo();
    const m = UI.modal({ title: 'Carrinhos por fornecedor', icon: 'cart', size: 'lg', footer: [{ label: 'Fechar' }] });
    m.body.innerHTML = tblWrap('<th>Fornecedor</th><th class="r">Itens</th><th>Filiais</th><th class="r">L.T. calc./inf.</th><th class="r">Total</th><th></th>', cs.length ? cs.map(c => `<tr><td><b>${esc(c.fantasia || c.nome)}</b><br><small class="muted">${esc(c.forn)}/${esc(c.loja)}</small></td><td class="r">${c.itens}</td><td>${esc((c.fils || []).join(', '))}</td><td class="r">${num(c.ltCalc)} / ${c.ltInf ? num(c.ltInf) : '—'} d</td><td class="r">${U.brl(c.total)}</td><td class="r"><button class="btn sm primary" data-key="${esc(c.key)}" type="button">Abrir</button></td></tr>`).join('') : emptyRow(6, 'Nenhum carrinho. Marque produtos na grade para montar os carrinhos por fornecedor.'));
    m.body.addEventListener('click', e => { const b = e.target.closest('[data-key]'); if (b) { m.close(); if (UI.hooks.openCart) UI.hooks.openCart(b.dataset.key); } });
  };
  D.run.docs = function () {
    const lst = SS.st.docs;
    const m = UI.modal({ title: 'Documentos gerados nesta sessão', icon: 'doc', size: 'lg', footer: [{ label: 'Fechar' }] });
    m.body.innerHTML = tblWrap('<th>Hora</th><th>Documento</th><th>Filial</th><th>Fornecedor</th><th class="r">Itens</th><th class="r">Total</th><th></th>', lst.length ? lst.map((d, i) => `<tr><td>${esc(d.hora)}</td><td class="mono"><b>${d.tipo} ${esc(d.num)}</b></td><td>${esc(d.fil)}</td><td>${esc(d.nome)}</td><td class="r">${d.itens}</td><td class="r">${U.brl(d.total)}</td><td class="r nowrap">${d.tipo === 'PC' ? `<button class="btn icon sm" data-pr="${i}" type="button" title="Imprimir">${I('print')}</button><button class="btn icon sm" data-ml="${i}" type="button" title="E-mail">${I('mail')}</button>` : ''}</td></tr>`).join('') : emptyRow(7, 'Nenhum documento gerado ainda nesta sessão.'));
    m.body.addEventListener('click', e => { const p = e.target.closest('[data-pr]'), ml = e.target.closest('[data-ml]'); if (p) D.imprimir(lst[+p.dataset.pr]); if (ml) D.email(lst[+ml.dataset.ml]); });
  };

  // ================================================================ pedidos em aberto (todos, com busca por fornecedor e produto)
  D.run.pedidos = function () {
    const m = UI.modal({ title: 'Pedidos em aberto', sub: 'Itens de pedidos de compra em aberto nas filiais analisadas. Busque por nome do fornecedor e/ou descrição do produto.', icon: 'truck', size: 'xl' });
    m.body.innerHTML = `<div class="row wrap" style="gap:8px;margin-bottom:10px"><div class="search-in fw-lg"><span data-ic="search"></span><input data-pf placeholder="Nome do fornecedor contém…"></div><div class="search-in fw-lg"><span data-ic="search"></span><input data-pp placeholder="Descrição do produto contém…"></div><button class="btn sm primary" type="button" data-go>${I('search')}Buscar</button><span class="sp"></span>${natBtn('pedidos', 'Alterar / excluir pedidos', 'edit')}</div><div data-res></div>`;
    UI.fillIcons(m.body);
    const res = m.body.querySelector('[data-res]');
    const busca = () => listaPanel(res, 'pedidos', { tudo: true, forn: m.body.querySelector('[data-pf]').value, prod: m.body.querySelector('[data-pp]').value }, d => {
      const lst = d.lista || []; const hoje = d.hoje || SS.hoje;
      const peds = {}; lst.forEach(x => { const k = x.num + '|' + x.fil; (peds[k] = peds[k] || { x, its: [] }).its.push(x); });
      const keys = Object.keys(peds);
      return `<div class="muted" style="font-size:12px;margin-bottom:6px">${U.plural(keys.length, 'pedido', 'pedidos')} · ${U.plural(lst.length, 'item', 'itens')}${lst.length >= 2000 ? ' (limite de 2.000 itens: refine a busca)' : ''}</div>` +
        tblWrap('<th>Pedido</th><th>Filial</th><th>Fornecedor</th><th>Produto</th><th>Emissão</th><th>Entrega</th><th class="r">Qtde</th><th class="r">Saldo</th><th class="r">Preço</th><th>Situação</th>',
          lst.length ? lst.map(x => `<tr><td class="mono">${esc(x.num)}/${esc(x.item)}</td><td>${esc(x.fil)}</td><td>${esc(x.fornNome)}</td><td><b>${esc(x.cod)}</b> ${esc(x.desc)}</td><td>${U.dBR(x.emissao)}</td><td class="${x.entrega < hoje ? 'neg' : ''}">${U.dBR(x.entrega)}</td><td class="r">${num(x.qtd)}</td><td class="r">${num(x.saldo)}</td><td class="r">${U.brl(x.preco)}</td><td>${pedSit(x)}</td></tr>`).join('') : emptyRow(10, 'Nenhum pedido em aberto encontrado.'), '', '58vh');
    }, 'Consultando os pedidos em aberto…');
    m.body.addEventListener('click', e => { if (e.target.closest('[data-go]')) busca(); });
    m.body.addEventListener('keydown', e => { if (e.key === 'Enter' && e.target.matches('[data-pf],[data-pp]')) { e.preventDefault(); busca(); } });
    bindNat(m.body, '', busca);
    m.setFooter(['|', { label: 'Fechar' }]);
    busca();
  };

  // ================================================================ atalhos, sobre e saída
  D.run.atalhos = function () {
    const ks = [['F4', 'Fornecedores do produto'], ['F5', 'Atualizar análise'], ['F6', 'Documentos de entrada e formação de preço'], ['F7', 'Rótulos do produto'], ['F12', 'Parâmetros internos'], ['Alt+X', 'Marcar/desmarcar o produto'], ['Espaço', 'Marcar/desmarcar o produto da linha'], ['Enter / F2 / duplo clique', 'Editar a célula'], ['Ctrl+K', 'Buscar produto ou ação'], ['Ctrl+R', 'Replicar coluna no carrinho'], ['Alt+F11', 'Assistente de configuração'], ['Esc', 'Fechar janela']].concat(UI.hooks.extraKeys || []);
    UI.modal({ title: 'Atalhos de teclado', icon: 'keyboard', size: 'sm', body: '<table class="tbl"><tbody>' + ks.map(k => `<tr><td class="nowrap"><kbd>${esc(k[0])}</kbd></td><td>${esc(k[1])}</td></tr>`).join('') + '</tbody></table>', footer: [{ label: 'Fechar' }] });
  };
  D.run.sobre = function () {
    const c = SS.ctx;
    UI.modal({ title: 'SmartSupply · Painel de Compras', icon: 'info', size: 'sm', footer: [{ label: 'Fechar' }],
      body: `<table class="tbl"><tbody><tr><td>Versão</td><td>${esc(c.versao)}</td></tr><tr><td>Empresa</td><td>${esc(c.empresa)} · ${esc(c.empresaNome)}</td></tr><tr><td>Filial de acesso</td><td>${esc(c.filialAcesso)} · ${esc(c.filialNome)}</td></tr><tr><td>Último cálculo de médias</td><td>${esc(c.ucm || '—')}</td></tr><tr><td>Último cálculo reverso</td><td>${esc(c.ucr || '—')}</td></tr><tr><td>Documento gerado</td><td>${SS.st.tpDoc === '2' ? 'Solicitação de compra' : 'Pedido de compra'}</td></tr></tbody></table><p class="muted" style="font-size:12px;margin-top:10px">JS Soluções Tecnológicas. Para voltar à interface clássica, altere o parâmetro MV_X_PNC24 para 1.</p>` });
  };
  D.run.sair = function () {
    if (!SS.carts.length) { UI.confirm('Sair', 'Fechar o SmartSupply?', 'Sair').then(ok => { if (ok) SS.api('sair', { modo: '' }); }); return; }
    UI.aviso('Carrinhos em aberto', 'Seu carrinho não está vazio: você pode <b>descartar</b> os itens do carrinho ou <b>continuar mais tarde</b> para dar continuidade no processo de compra. O que deseja fazer?', SS.cfg.CMT ? ['Continuar mais tarde', 'Descartar carrinho', 'Ficar na rotina'] : ['Descartar carrinho', 'Ficar na rotina'], 'warn').then(i => {
      const opc = SS.cfg.CMT ? ['continuar', 'descartar', ''][i] : ['descartar', ''][i];
      if (opc) SS.api('sair', { modo: opc });
    });
  };

  // ================================================================ abertura: processo salvo, filtro inicial e carga
  D.abertura = function () {
    const passo1 = SS.ctx.restaurar
      ? UI.aviso('Processo de compra em andamento', 'Foi identificado que existe processo de compra em andamento, deseja restaurá-lo? Se disser que "não", o processo será eliminado.', ['Restaurar', 'Eliminar'], 'warn')
        .then(i => SS.acao('restaurar', { restaurar: i === 0 }).then(r => r && r.restaurado))
      : Promise.resolve(false);
    return passo1.then(rest => {
      if (rest) return D.busy('Analisando os produtos do processo salvo…', () => SS.carga());
      // Filtro inicial cancelado: grade vazia sem pesquisa (mesmo comportamento do Cancelar da interface clássica)
      return D.run.filtro(SS.cfg.IAFILTRO ? 'ia' : 'trad', true).then(ok => { if (!ok) return D.busy('Preparando a análise…', () => SS.filtroVazio()); return null; });
    });
  };

  global.SSD = D;
})(window);
