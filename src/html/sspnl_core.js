/*
 * SmartSupply - Painel de Compras · nova interface (Opção A - Cockpit)
 * sspnl_core.js: estado da tela, comunicação com o AdvPL (TWebChannel) e regras de exibição.
 * O cálculo das sugestões, os carrinhos e todas as gravações continuam no AdvPL (GMPAICOM.prw): esta camada só guarda
 * o que está na tela, aplica os filtros rápidos de exibição (giro, busca, sugestões, ruptura, carrinho, mínimo) e envia
 * as ações. Protocolo: jsToAdvpl('ss', {action, requestId, payload}) -> advplToJs('ss', {requestId, ok, data, error}).
 * Sem script embutido e sem eval: o WebApp publica a pasta web com CSP sem 'unsafe-inline'/'unsafe-eval'.
 */
(function (global) {
  'use strict';

  // ================================================================ utilitários
  const NF0 = new Intl.NumberFormat('pt-BR', { maximumFractionDigits: 0 });
  const NF2 = new Intl.NumberFormat('pt-BR', { minimumFractionDigits: 2, maximumFractionDigits: 2 });
  const NFQ = new Intl.NumberFormat('pt-BR', { maximumFractionDigits: 2 });
  const NF4 = new Intl.NumberFormat('pt-BR', { maximumFractionDigits: 4 });
  const BRL = new Intl.NumberFormat('pt-BR', { style: 'currency', currency: 'BRL' });
  const BRL0 = new Intl.NumberFormat('pt-BR', { style: 'currency', currency: 'BRL', maximumFractionDigits: 0 });
  const U = {
    $: (s, r) => (r || document).querySelector(s),
    $$: (s, r) => Array.from((r || document).querySelectorAll(s)),
    esc: v => String(v === undefined || v === null ? '' : v).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c])),
    n0: n => NF0.format(n || 0),
    n2: n => NF2.format(n || 0),
    n4: n => NF4.format(n || 0),
    qty: n => NFQ.format(Math.round((n || 0) * 100) / 100),
    brl: n => BRL.format(n || 0),
    brl0: n => BRL0.format(n || 0),
    dias: n => (n >= 999 ? '∞' : NFQ.format(Math.round((n || 0) * 10) / 10)),
    dBR: s => { if (!s) return ''; const p = String(s).split('-'); return p.length === 3 ? p[2] + '/' + p[1] + '/' + p[0] : s; },
    toDate: s => { const p = String(s).split('-'); return new Date(+p[0], +p[1] - 1, +p[2]); },
    iso: d => d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0'),
    addDays: (s, n) => { const d = U.toDate(s); d.setDate(d.getDate() + n); return U.iso(d); },
    norm: s => String(s || '').toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, ''),
    sum: (a, f) => a.reduce((s, x) => s + (f ? f(x) : x), 0),
    clamp: (n, a, b) => Math.max(a, Math.min(b, n)),
    debounce(fn, ms) { let t; return function () { const a = arguments; clearTimeout(t); t = setTimeout(() => fn.apply(this, a), ms); }; },
    round: (n, d) => { const f = Math.pow(10, d || 0); return Math.round(n * f) / f; },
    plural: (n, s, p) => U.n0(n) + ' ' + (n === 1 ? s : p),
    parseNum(v) { if (typeof v === 'number') return v; const s = String(v || '').trim().replace(/\./g, '').replace(',', '.'); const n = parseFloat(s); return isNaN(n) ? NaN : n; },
    numIn: v => String(U.round(v || 0, 4)).replace('.', ','),
    store: {
      get(k) { try { const v = localStorage.getItem('smartsupply.' + k); return v ? JSON.parse(v) : null; } catch (e) { return null; } },
      set(k, v) { try { localStorage.setItem('smartsupply.' + k, JSON.stringify(v)); } catch (e) { /* armazenamento indisponível */ } },
      del(k) { try { localStorage.removeItem('smartsupply.' + k); } catch (e) { /* ignorado */ } }
    }
  };

  // ================================================================ ponte com o AdvPL
  // Dentro do Protheus: twebchannel (sstwebchannel.js). Nos testes fora do Protheus: window.SS_FAKE (mesmo contrato).
  const Bridge = {
    seq: 0, pend: {}, ok: false, fila: [], ocupado: 0,
    init() {
      return new Promise((resolve, reject) => {
        if (global.SS_FAKE) { Bridge.ok = true; resolve('fake'); return; }
        const tw = global.twebchannel;
        if (!tw) { reject(new Error('Biblioteca de comunicação com o Protheus (twebchannel) não carregada.')); return; }
        tw.advplToJs = function (chave, valor) { if (chave === 'ss') Bridge.receber(valor); };
        let feito = false;
        const tempo = setTimeout(() => { if (!feito) { feito = true; reject(new Error('Sem conexão com o Protheus.')); } }, 20000);
        tw.connect(function () { if (feito) return; feito = true; clearTimeout(tempo); Bridge.ok = true; resolve('protheus'); Bridge.fila.splice(0).forEach(f => f()); });
      });
    },
    receber(txt) {
      let m; try { m = typeof txt === 'string' ? JSON.parse(txt) : txt; } catch (e) { console.error('Resposta inválida do Protheus', e); return; }
      const p = m && Bridge.pend[m.requestId]; if (!p) return;
      delete Bridge.pend[m.requestId]; Bridge.ocupado = Math.max(0, Bridge.ocupado - 1); Bridge.busy();
      if (m.ok) p.resolve(m.data || {}); else p.reject(Object.assign(new Error(m.error || 'Falha na comunicação com o Protheus.'), { data: m.data || {} }));
    },
    // O canal só transporta ASCII: os acentos vão como \uXXXX
    ascii: s => s.replace(/[\u007f-￿]/g, c => '\\u' + ('0000' + c.charCodeAt(0).toString(16)).slice(-4)),
    // ações que recalculam a análise ou abrem telas do Protheus podem demorar; as demais respondem em segundos
    LONGAS: { carga: 1, filtro: 1, iaAplica: 1, iaInterp: 1, dias: 1, perfil: 1, filiais: 1, nativo: 1, carGerar: 1, marcarTodos: 1, restaurar: 1, carEsvazia: 1, f3: 1, pedImp: 1, pedMail: 1, sair: 1 },
    call(action, payload) {
      const id = 'r' + (++Bridge.seq) + '_' + Date.now().toString(36);
      Bridge.ocupado++; Bridge.busy();
      return new Promise((resolve, reject) => {
        // sem resposta no prazo, a chamada é encerrada para a tela não ficar presa esperando
        const lim = setTimeout(() => { if (Bridge.pend[id]) Bridge.receber({ requestId: id, ok: false, error: 'O Protheus não respondeu a tempo (' + action + '). Tente novamente; persistindo, feche e abra a rotina.' }); }, Bridge.LONGAS[action] ? 1800000 : 180000);
        Bridge.pend[id] = { resolve: v => { clearTimeout(lim); resolve(v); }, reject: e => { clearTimeout(lim); reject(e); } };
        const envia = () => {
          if (global.SS_FAKE) {
            global.SS_FAKE.call(action, JSON.parse(JSON.stringify(payload || {})))
              .then(d => Bridge.receber({ requestId: id, ok: !(d && d.__erro), data: d, error: d && d.__erro ? d.__erro : '' }))
              .catch(e => Bridge.receber({ requestId: id, ok: false, error: String(e && e.message || e) }));
            return;
          }
          global.twebchannel.jsToAdvpl('ss', Bridge.ascii(JSON.stringify({ action, requestId: id, payload: payload || {} })));
        };
        if (Bridge.ok) envia(); else Bridge.fila.push(envia);
      });
    },
    busy() { document.documentElement.classList.toggle('ss-busy', Bridge.ocupado > 0); }
  };

  // ================================================================ constantes de exibição
  const GIRO = { cri: 'Crítico', alt: 'Alto giro', med: 'Médio giro', bai: 'Baixo giro', sem: 'Sem giro' };
  const GIRO_ORD = { cri: 5, alt: 4, med: 3, bai: 2, sem: 1 };
  const TPLT = { P: 'Produto', H: 'Histórico', F: 'Fornecedor', C: 'Calculado' };
  const PALETA = {
    VERDE: '#43a047', VERMELHO: '#e53935', LARANJA: '#fb8c00', AMARELO: '#fdd835', AZUL: '#1e88e5', AZUL_CLARO: '#4fc3f7',
    VIOLETA: '#8e24aa', PINK: '#ec407a', MARROM: '#795548', CINZA: '#9e9e9e', PRETO: '#424242'
  };
  const PAL_ESCURO = { AMARELO: 1, AZUL_CLARO: 1 };

  // Campos da grade (aHeaPro / U_JSMAINFD) -> propriedades da linha na página
  const FMAP = {
    B1_COD: 'cod', B1_DESC: 'desc', B1_TIPO: 'tipo', B1_UM: 'um', NECCOMP: 'sug', ORIGCALC: 'origemCod', QTDBLOQ: 'bloq',
    PRCNEGOC: 'precoNeg', ULTPRECO: 'ultPreco', PRCVEN: 'precoVenda', CONSMED: 'cons', DURACAO: 'dur', DURAPRV: 'durPrv',
    ESTOQUE: 'saldo', EMPENHO: 'emp', QTDSOL: 'sol', QTDCOMP: 'comp', ORDPROD: 'prod', LEADTIME: 'lt', TPLDTIME: 'tplt',
    PREVENT: 'prevEnt', ULTENT: 'ultEnt', QTDULT: 'qtdUlt', B1_LM: 'lm', B1_QE: 'qe', B1_LE: 'le', B1_EMIN: 'emin',
    B1_EMAX: 'emax', A5_FORNECE: 'forn', A5_LOJA: 'loja', A5_CODPRF: 'codPrf', CHK: 'chk', INC: 'ind', ROT: 'rotulos'
  };
  // Apresentação conhecida das colunas (largura, formato, destino da gravação). Campos de pontos de entrada usam o padrão
  const CDEF = {
    cod: { w: 82, frz: 1 }, desc: { w: 270, frz: 1, cad: 1, grava: 'no cadastro do produto (B1_DESC)' }, tipo: { w: 44, al: 'c' },
    um: { w: 54, al: 'c', cad: 1, grava: 'no cadastro do produto (B1_UM)', f3: 'um' },
    sug: { w: 92, fmt: 'qty', grava: 'só na análise e no carrinho', cls: r => (r.sug > 0 ? 'sug' : 'sug0') },
    valor: { w: 96, fmt: 'brl', calc: 1, t: 'Valor Sug.' }, origemCod: { w: 92, get: r => r.origemCod === 'E' ? 'Reversa' : 'Convencional' },
    bloq: { w: 80, fmt: 'qty', grava: 'no pedido aguardando aprovação' }, precoNeg: { w: 86, fmt: 'brl', grava: 'só na análise e no carrinho' },
    ultPreco: { w: 86, fmt: 'brl' }, precoVenda: { w: 86, fmt: 'brl', grava: 'na tabela de preço de venda' },
    cons: { w: 82, fmt: 'dec' }, dur: { w: 72, fmt: 'dias', cls: r => r.risco ? 'neg' : '' }, durPrv: { w: 76, fmt: 'dias', cls: r => r.risco ? 'neg' : '' },
    saldo: { w: 80, fmt: 'qty' }, emp: { w: 74, fmt: 'qty' }, sol: { w: 78, fmt: 'qty' }, comp: { w: 78, fmt: 'qty' }, prod: { w: 72, fmt: 'qty' },
    lt: { w: 68, fmt: 'qty', cad: 1, grava: 'no cadastro do produto (B1_PE); zero volta para o do fornecedor' }, tplt: { w: 84, get: r => TPLT[r.tplt] || r.tplt },
    prevEnt: { w: 86, fmt: 'data' }, ultEnt: { w: 86, fmt: 'data' }, qtdUlt: { w: 92, fmt: 'qty' },
    lm: { w: 74, fmt: 'qty', cad: 1, grava: 'no cadastro do produto (B1_LM)' }, qe: { w: 74, fmt: 'qty', cad: 1, grava: 'no cadastro do produto (B1_QE)' },
    le: { w: 78, fmt: 'qty', cad: 1, grava: 'no cadastro do produto (B1_LE)' },
    emin: { w: 80, fmt: 'qty', cad: 1, grava: 'no indicador da filial (BZ_EMIN) ou no cadastro do produto (B1_EMIN)' },
    emax: { w: 80, fmt: 'qty', cad: 1, grava: 'no indicador da filial (BZ_EMAX) ou no cadastro do produto (B1_EMAX)' },
    forn: { w: 160, t: 'Fornecedor', get: r => r.fornNome || r.forn, editId: 'forn', grava: 'no vínculo produto x fornecedor (SA5)' },
    loja: { w: 44, al: 'c' }, codPrf: { w: 96, grava: 'no vínculo produto x fornecedor (SA5)' }
  };

  // ================================================================ estado
  const SS = { U, Bridge, GIRO, GIRO_ORD, TPLT, ev: {} };
  SS.on = (n, fn) => { (SS.ev[n] = SS.ev[n] || []).push(fn); };
  SS.emit = (n, d) => { (SS.ev[n] || []).forEach(fn => { try { fn(d); } catch (e) { console.error(e); } }); };
  SS.api = (action, payload) => Bridge.call(action, payload);

  SS.init = function () {
    const c = global.SS_INIT || {};
    SS.ctx = c; SS.cfg = c.cfg || {};
    SS.hoje = c.hoje || U.iso(new Date());
    SS.filiais = c.filiais || [];
    SS.perfisLst = c.perfis || [];
    SS.rotulosLst = c.rotulos || [];
    SS.fn = {};
    SS.rowsAll = []; SS.rowMap = new Map(); SS._view = null;
    SS.carts = []; SS.pas = 0; SS.det = {}; SS._saz = {};
    SS.buildCols(c.colunas || []);
    const g = SS.cfg;
    SS.st = {
      filSel: (c.filSel && c.filSel.length) ? c.filSel.slice() : [c.filialAcesso],
      dias: c.dias || g.PRJEST || 30, perfil: c.perfil || '',
      giro: { cri: g.ITECRI !== false, alt: g.ITEALT !== false, med: g.ITEMED !== false, bai: g.ITEBAI !== false, sem: g.ITESEM !== false },
      quick: 'todos', busca: '', sort: { col: '', asc: true }, focus: null,
      filtros: c.filtros || {}, docs: [], entCent: false, tpDoc: c.tpDoc || '1'
    };
    return SS;
  };

  // colunas na ordem da grade clássica (aHeaPro), com o valor sugerido calculado ao lado da sugestão
  SS.buildCols = function (cols) {
    const out = [];
    cols.forEach(c => {
      const id = FMAP[c.id] || c.id;
      if (id === 'cod' && out.some(x => x.id === 'cod')) return;
      const d = CDEF[id] || {};
      const col = Object.assign({ id, fid: c.id, t: d.t || c.t, w: d.w || Math.max(60, Math.min(200, (c.t || '').length * 9 + 24)), n: c.tp === 'N', edit: !!c.ed, dec: c.dec }, d);
      if (!d.fmt && c.tp === 'N') col.fmt = c.dec > 2 ? 'dec' : 'qty';
      if (!d.fmt && c.tp === 'D') col.fmt = 'data';
      col.n = c.tp === 'N';
      out.push(col);
      if (id === 'sug') out.push(Object.assign({ id: 'valor', fid: '', n: true, edit: false }, CDEF.valor));
    });
    if (!out.some(x => x.id === 'cod')) out.unshift(Object.assign({ id: 'cod', fid: 'B1_COD', t: 'Produto', n: false }, CDEF.cod));
    SS.COLS = out;
  };
  SS.col = id => SS.COLS.find(c => c.id === id);
  SS.fmtCell = function (c, r) {
    const v = c.get ? c.get(r) : r[c.id];
    switch (c.fmt) {
      case 'qty': return U.qty(v);
      case 'brl': return U.n2(v);
      case 'dec': return U.n4(v);
      case 'dias': return U.dias(v);
      case 'data': return U.dBR(v);
      default: return v === undefined || v === null ? '' : String(v);
    }
  };

  SS.giroOf = ind => { const c = SS.cfg; return ind >= c.INDCRI ? 'cri' : ind >= c.INDALT ? 'alt' : ind >= c.INDMED ? 'med' : ind >= c.INDBAI ? 'bai' : 'sem'; };
  SS.filial = cod => SS.filiais.find(f => f.cod === cod) || { cod, nome: cod };
  SS.filNome = cod => SS.filial(cod).nome;
  SS.rotulo = id => SS.rotulosLst.find(x => +x.id === +id);
  SS.palHex = cor => PALETA[String(cor || '').toUpperCase().replace(/^BR_/, '')] || '#9e9e9e';
  SS.palDark = cor => !!PAL_ESCURO[String(cor || '').toUpperCase().replace(/^BR_/, '')];
  SS.perfil = id => SS.perfisLst.find(p => p.id === id) || { id, desc: '' };
  SS.entCent = () => !!SS.st.entCent;
  SS.dataAlvo = function (dias) {
    const d = U.toDate(SS.hoje);
    if (SS.cfg.TPDIAS === 'U') { let n = 0; while (n < dias) { d.setDate(d.getDate() + 1); const w = d.getDay(); if (w !== 0 && w !== 6) n++; } } else d.setDate(d.getDate() + dias);
    return U.iso(d);
  };

  // ================================================================ linhas da grade (dados do servidor)
  function mkRow(f, a, fn) {
    const r = {};
    f.forEach((id, i) => { r[FMAP[id] || id] = a[i]; });
    r.cod = String(r.cod || '');
    r.rotulos = Array.isArray(r.rotulos) ? r.rotulos : [];
    r.fornNome = r.forn ? (fn[(r.forn || '') + (r.loja || '')] || r.forn) : '';
    r.giro = SS.giroOf(r.ind || 0);
    r.valor = U.round((r.sug || 0) * (r.precoNeg || 0), 2);
    // mesma regra do filtro "Apenas risco de ruptura" da interface clássica: duração menor que projeção + lead time
    r.risco = (r.dur || 0) < (SS.cfg.PRJEST || 0) + (r.lt || 0) && (r.cons || 0) > 0;
    r.abaixoMin = (r.emin || 0) > 0 && (r.saldo || 0) < (r.emin || 0);
    return r;
  }
  SS.aplicaDados = function (d, parcial) {
    if (!d || !d.f) return;
    Object.assign(SS.fn, d.fn || {});
    const rows = d.r.map(a => mkRow(d.f, a, SS.fn));
    if (parcial) {
      rows.forEach(r => {
        const old = SS.rowMap.get(r.cod);
        if (old) { Object.assign(old, r); for (const k in old) if (!(k in r)) delete old[k]; } else { SS.rowsAll.push(r); SS.rowMap.set(r.cod, r); }
        delete SS.det[r.cod];
      });
    } else {
      SS.rowsAll = rows; SS.rowMap = new Map(rows.map(r => [r.cod, r])); SS.det = {}; SS._saz = {};
    }
    SS._view = null;
  };
  // resposta padrão das ações: linhas, carrinhos e situação da análise
  SS.aplica = function (res) {
    if (!res) return res;
    if (res.dados) SS.aplicaDados(res.dados, !!res.parcial);
    if (res.carts) { SS.carts = res.carts.lista || []; SS.pas = res.carts.pas || 0; }
    if (res.info) {
      const i = res.info; const st = SS.st;
      st.dias = i.dias || st.dias; st.perfil = i.perfil || st.perfil; if (i.filSel && i.filSel.length) st.filSel = i.filSel;
      st.filtros = i.filtros || st.filtros; st.semFiltro = !!i.semFiltro; st.entCent = !!i.entCent; st.tpDoc = i.tpDoc || st.tpDoc;
      SS.ctx.ucm = i.ucm || SS.ctx.ucm; SS.ctx.ucr = i.ucr || SS.ctx.ucr;
      if (i.aviso) SS.emit('aviso', i.aviso);
    }
    if (res.aviso) SS.emit('aviso', res.aviso);
    if (res.perfis) SS.perfisLst = res.perfis;
    if (res.rotulos) SS.rotulosLst = res.rotulos;
    if (res.ctx) { Object.assign(SS.ctx, res.ctx); SS.cfg = res.ctx.cfg || SS.cfg; SS.filiais = res.ctx.filiais || SS.filiais; if (res.ctx.perfis) SS.perfisLst = res.ctx.perfis; if (res.ctx.rotulos) SS.rotulosLst = res.ctx.rotulos; SS.emit('cfg'); }
    if (res.dados || res.carts || res.info) { SS.emit('rows'); SS.emit('cart'); }
    return res;
  };
  // chamada que altera a análise: aplica a resposta e devolve o resultado; erro de regra vira {ok:false,msg}
  SS.acao = function (action, payload) {
    return SS.api(action, payload).then(res => { SS.aplica(res); return Object.assign({ ok: true }, res); })
      .catch(e => { if (e.data) SS.aplica(e.data); return Object.assign({ ok: false, msg: e.message }, e.data || {}); });
  };

  SS.row = cod => SS.rowMap.get(cod);
  SS.inCart = cod => { const r = SS.row(cod); return !!(r && r.chk && r.tipo !== 'PA'); };
  SS.marcado = cod => { const r = SS.row(cod); return !!(r && r.chk); };

  // ================================================================ filtros de exibição e visão
  function passBase(r) {
    const st = SS.st;
    if (!st.giro[r.giro]) return false;
    if (st.busca) { const b = U.norm(st.busca); if (U.norm(r.desc).indexOf(b) < 0 && U.norm(r.cod).indexOf(b) < 0 && U.norm(r.codPrf).indexOf(b) < 0 && U.norm(r.fornNome).indexOf(b) < 0) return false; }
    return true;
  }
  function passQuick(r, q) {
    if (q === 'sugestao') return r.sug > 0;
    if (q === 'ruptura') return r.risco;
    if (q === 'carrinho') return !!r.chk;
    if (q === 'minimo') return r.abaixoMin;
    return true;
  }
  SS.base = () => SS.rowsAll.filter(passBase);
  SS.view = function () {
    if (SS._view) return SS._view;
    const v = SS.rowsAll.filter(r => passBase(r) && passQuick(r, SS.st.quick));
    SS.sortRows(v, SS.st.sort);
    SS._view = v; return v;
  };
  SS.sortRows = function (v, sort) {
    if (!sort || !sort.col) { v.sort((a, b) => String(a.desc).localeCompare(String(b.desc))); return v; }
    const c = SS.col(sort.col); const g = c && c.get ? c.get : (r => r[sort.col]);
    const dir = sort.asc ? 1 : -1;
    v.sort((a, b) => { const x = g(a), y = g(b); let k = 0; if (x === y) k = 0; else if (x === null || x === undefined || x === '') k = -1; else if (y === null || y === undefined || y === '') k = 1; else k = typeof x === 'number' && typeof y === 'number' ? x - y : String(x).localeCompare(String(y)); return (k * dir) || String(a.desc).localeCompare(String(b.desc)); });
    return v;
  };
  SS.invalidate = () => { SS._view = null; };
  SS.counts = function () {
    const b = SS.base();
    const c = { todos: b.length, sugestao: 0, ruptura: 0, carrinho: 0, minimo: 0, valor: 0, giro: { cri: 0, alt: 0, med: 0, bai: 0, sem: 0 } };
    b.forEach(r => { if (r.sug > 0) { c.sugestao++; c.valor += r.valor; } if (r.risco) c.ruptura++; if (r.chk) c.carrinho++; if (r.abaixoMin) c.minimo++; });
    SS.rowsAll.forEach(r => { c.giro[r.giro]++; });
    return c;
  };
  SS.cartResumo = () => SS.carts.slice().sort((a, b) => b.total - a.total);
  SS.kpis = function () {
    const c = SS.counts(); const cart = SS.carts;
    return {
      ruptura: c.ruptura, sugestoes: c.sugestao, valorSug: c.valor, minimo: c.minimo, total: c.todos,
      carrinhoItens: U.sum(cart, x => x.itens), carrinhoValor: U.sum(cart, x => x.total), fornecedores: cart.length,
      pas: SS.pas, docs: SS.st.docs.length
    };
  };
  SS.set = function (patch) { Object.assign(SS.st, patch); SS.invalidate(); SS.emit('rows'); };
  SS.toggleGiro = k => { SS.st.giro[k] = !SS.st.giro[k]; SS.invalidate(); SS.emit('rows'); };
  SS.setSort = function (col) {
    const s = SS.st.sort;
    if (s.col === col) { if (s.asc) s.asc = false; else { s.col = ''; s.asc = true; } } else { s.col = col; s.asc = true; }
    SS.invalidate(); SS.emit('rows');
  };
  SS.setFocus = function (cod) { if (SS.st.focus === cod) return; SS.st.focus = cod; SS.emit('focus', cod); };

  // filtros da análise (tela de filtro): só exibição dos que estão em uso
  SS.filtrosAtivos = function () {
    const f = SS.st.filtros || {}; const a = [];
    if (f.iaTexto) a.push({ k: 'ia', t: 'IA: ' + f.iaTexto });
    if (f.nome) a.push({ k: 'nome', t: 'Nome: ' + f.nome });
    if (f.tipos && f.tipos !== (SS.cfg.TIPOS || '')) a.push({ k: 'tipos', t: 'Tipos: ' + f.tipos });
    if (f.forn) a.push({ k: 'forn', t: 'Fornecedor: ' + f.forn + (f.loja ? '/' + f.loja : '') });
    if (f.grupo) a.push({ k: 'grupo', t: 'Grupo: ' + f.grupo });
    if (f.prod) a.push({ k: 'prod', t: 'Produto: ' + f.prod });
    if (f.gptp) a.push({ k: 'gptp', t: 'Grupo de preço: ' + f.gptp });
    if (f.rot && !f.rot.todos) a.push({ k: 'rot', t: 'Rótulos: ' + ((f.rot.ids || []).length + (f.rot.sem ? 1 : 0)) + ' marcado(s)' });
    return a;
  };
  SS.filtroPayload = function (f) {
    f = f || SS.st.filtros || {};
    return { nome: f.nome || '', tipos: f.tipos || '', forn: f.forn || '', loja: f.loja || '', grupo: f.grupo || '', prod: f.prod || '', gptp: f.gptp || '', rot: f.rot || { todos: true, ids: [], sem: true } };
  };
  // filtros no padrão da filial (o mesmo conteúdo do "Limpar campos" da tela de filtro)
  SS.filtroPadrao = () => ({ nome: '', tipos: SS.cfg.TIPOS || '', forn: '', loja: '', grupo: '', prod: '', gptp: '', rot: { todos: true, ids: [], sem: true } });
  // filtros que sobram ao remover um deles (k vazio = todos)
  SS.filtroSem = function (k) {
    if (!k) return SS.filtroPadrao();
    const f = Object.assign({}, SS.st.filtros); delete f.iaTexto;
    if (k === 'ia') return f;
    if (k === 'rot') f.rot = { todos: true, ids: [], sem: true };
    else if (k === 'forn') { f.forn = ''; f.loja = ''; }
    else if (k === 'tipos') f.tipos = SS.cfg.TIPOS || '';
    else f[k] = '';
    return f;
  };
  // filtro que traz uma faixa muito grande de produtos (mesmo critério do aviso da tela de filtro)
  SS.filtroAmplo = f => ((f.nome || '').trim().length < 3 && !(f.forn || '').trim() && !(f.grupo || '').trim() && !(f.prod || '').trim());
  SS.limpaFiltro = k => SS.acao('filtro', SS.filtroPayload(SS.filtroSem(k)));
  // grade limpa sem pesquisar: filtros no padrão e a leitura dos produtos não traz registros até um novo filtro
  SS.filtroVazio = () => SS.acao('filtro', Object.assign(SS.filtroPayload(SS.filtroPadrao()), { vazio: true }));

  // ================================================================ ações da análise
  SS.carga = () => SS.acao('carga', {});
  SS.setDias = d => SS.acao('dias', { dias: d });
  SS.setPerfil = id => SS.acao('perfil', { id });
  SS.setFiliais = fils => SS.acao('filiais', { fils });
  SS.mark = (cod, on) => SS.acao('marcar', { cod, on });
  SS.markAll = (cods, on) => SS.acao('marcarTodos', { cods, on: on !== false });
  SS.unmarkAll = () => SS.acao('carEsvazia', {});

  // travas da edição (mesmas de U_PCOMPRE), conferidas de novo no servidor
  SS.podeEditar = function (r, c) {
    const fid = c.fid; const fils = SS.st.filSel;
    if (fid === 'NECCOMP' && !((fils.length === 1 && fils[0] === SS.ctx.filialAcesso) || SS.entCent())) return { ok: false, abre: 'qtdFil', msg: 'Com mais de uma filial na análise, a quantidade é ajustada filial por filial.' };
    if (fid === 'QTDBLOQ' && !(fils.length === 1 && fils[0] === SS.ctx.filialAcesso && r.bloq > 0)) return { ok: false, msg: 'A quantidade bloqueada só pode ser alterada na filial de acesso e quando há pedidos aguardando aprovação.' };
    if (fid === 'PRCVEN' && !(SS.ctx.usuario || {}).podePreco) return { ok: false, msg: 'Seu usuário não tem permissão para alterar o preço de venda (parâmetro MV_X_PNC15).' };
    return { ok: true };
  };
  SS.editar = (cod, campo, valor, extra) => SS.acao('editar', Object.assign({ cod, campo, valor }, extra || {}));
  SS.mmInfo = (cod, campo, mmOpc) => SS.api('mmInfo', { cod, campo, mmOpc });
  SS.qtdFil = (cod, valores) => SS.acao('qtdFil', { cod, valores });
  SS.desfazer = cod => SS.acao('desfazer', { cod });
  SS.trocaForn = (cod, forn, loja) => SS.acao('trocaForn', { cod, forn, loja });
  SS.fornRemove = (cod, forn, loja) => SS.api('fornRemove', { cod, forn, loja });
  SS.fornBusca = texto => SS.api('fornBusca', { texto }).then(d => d.lista || []);
  SS.detalhe = function (cod, force) {
    if (!force && SS.det[cod]) return Promise.resolve(SS.det[cod]);
    return SS.api('detalhe', { cod }).then(d => { SS.det[cod] = d; if (d.linha) { /* linha atualizada junto */ } return d; });
  };
  // histórico de consumo não muda com as edições: fica em cache até a próxima análise completa
  SS.sazonal = function (cod, tipo, qtd, fil) {
    const k = [cod, tipo, qtd, fil].join('|');
    if (SS._saz[k]) return Promise.resolve(SS._saz[k]);
    return SS.api('saz', { cod, tipo, qtd, fil }).then(d => { SS._saz[k] = d; return d; });
  };
  SS.lista = (acao, payload) => SS.api(acao, payload).then(d => d);
  SS.nativo = (rotina, cod) => SS.acao('nativo', { rotina, cod: cod || '' });
  // pesquisa padrão (F3) do Protheus para um campo: { ok, valor, loja, desc }
  SS.f3 = chave => SS.api('f3', { chave });

  // ================================================================ carrinho
  SS.carAbrir = key => SS.api('carAbrir', { key });
  SS.carItem = (key, fil, cod, campo, valor, extra) => SS.acao('carItem', Object.assign({ key, fil, cod, campo, valor }, extra || {}));
  SS.carRep = (key, fil, cod, campo) => SS.acao('carRep', { key, fil, cod, campo });
  SS.carDel = (key, fil, cod) => SS.acao('carDel', { key, fil, cod });
  SS.carCab = (key, cab, base) => SS.acao('carCab', { key, cab, base: base || 'valor' });
  SS.carGerar = (key, entCenOk, wf) => SS.acao('carGerar', { key, entCenOk: !!entCenOk, wf: !!wf });

  global.SS = SS;
})(window);
