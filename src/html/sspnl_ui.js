/*
 * SmartSupply - Painel de Compras · nova interface (Opção A - Cockpit)
 * sspnl_ui.js: kit de interface (ícones, diálogos, menus, paleta de comandos, grade virtualizada com edição na
 * célula, gráficos SVG e atalhos de teclado). Sem script embutido e sem eventos inline (CSP do WebApp).
 */
(function (global) {
  'use strict';
  const SS = global.SS; const U = SS.U; const esc = U.esc;
  const UI = { hooks: {}, overrides: {} };

  // ================================================================ ícones (traço 1.8, 24x24)
  const P = {
    search: '<circle cx="11" cy="11" r="7"/><path d="m20 20-3.5-3.5"/>',
    filter: '<path d="M3 5h18l-7 8v6l-4-2v-4z"/>',
    refresh: '<path d="M20 11a8 8 0 0 0-14.6-4.4L4 8"/><path d="M4 4v4h4"/><path d="M4 13a8 8 0 0 0 14.6 4.4L20 16"/><path d="M20 20v-4h-4"/>',
    cart: '<circle cx="9" cy="20" r="1.4"/><circle cx="18" cy="20" r="1.4"/><path d="M2 3h3l2.6 12.2a1 1 0 0 0 1 .8h9.7a1 1 0 0 0 1-.8L21 7H6"/>',
    truck: '<path d="M2 6h11v10H2z"/><path d="M13 9h4l4 4v3h-8"/><circle cx="6" cy="18" r="2"/><circle cx="17" cy="18" r="2"/>',
    factory: '<path d="M3 21V10l6 4V10l6 4V6l6 3v12z"/><path d="M7 17h2M12 17h2M17 17h2"/>',
    alert: '<path d="M12 3 2 20h20z"/><path d="M12 10v4M12 17.5v.5"/>',
    bell: '<path d="M6 16V11a6 6 0 1 1 12 0v5l2 2H4z"/><path d="M10 20a2 2 0 0 0 4 0"/>',
    gear: '<circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.5-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1z"/>',
    sliders: '<path d="M4 6h10M18 6h2M4 12h4M12 12h8M4 18h12M20 18h0"/><circle cx="16" cy="6" r="2"/><circle cx="10" cy="12" r="2"/><circle cx="18" cy="18" r="2"/>',
    tag: '<path d="M3 12V4h8l10 10-8 8z"/><circle cx="7.5" cy="8.5" r="1.3"/>',
    users: '<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20a6.5 6.5 0 0 1 13 0"/><path d="M16 4.5a3.5 3.5 0 0 1 0 7M18 14a6 6 0 0 1 3.5 6"/>',
    inbox: '<path d="M3 13h5l1.5 3h5L16 13h5"/><path d="M5 5h14l2 8v6H3v-6z"/>',
    out: '<path d="M14 4h6v6"/><path d="M20 4 11 13"/><path d="M18 14v5a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1V7a1 1 0 0 1 1-1h5"/>',
    list: '<path d="M9 6h12M9 12h12M9 18h12"/><circle cx="4" cy="6" r="1"/><circle cx="4" cy="12" r="1"/><circle cx="4" cy="18" r="1"/>',
    formula: '<path d="M18 4H7l6 8-6 8h11"/>',
    edit: '<path d="M4 20h4L19 9l-4-4L4 16z"/><path d="m13.5 6.5 4 4"/>',
    ban: '<circle cx="12" cy="12" r="9"/><path d="m5.7 5.7 12.6 12.6"/>',
    columns: '<rect x="3" y="4" width="18" height="16" rx="1.5"/><path d="M9 4v16M15 4v16"/>',
    download: '<path d="M12 4v11"/><path d="m7 10 5 5 5-5"/><path d="M4 20h16"/>',
    upload: '<path d="M12 20V9"/><path d="m7 14 5-5 5 5"/><path d="M4 4h16"/>',
    doc: '<path d="M6 3h8l4 4v14H6z"/><path d="M14 3v4h4M9 12h6M9 16h6"/>',
    branch: '<path d="M4 21V8l8-5 8 5v13"/><path d="M9 21v-6h6v6"/><path d="M4 21h16"/>',
    x: '<path d="M6 6l12 12M18 6 6 18"/>',
    check: '<path d="m5 12 5 5L20 7"/>',
    chevD: '<path d="m6 9 6 6 6-6"/>', chevR: '<path d="m9 6 6 6-6 6"/>', chevL: '<path d="m15 6-6 6 6 6"/>', chevU: '<path d="m6 15 6-6 6 6"/>',
    plus: '<path d="M12 5v14M5 12h14"/>', minus: '<path d="M5 12h14"/>',
    trash: '<path d="M4 7h16M10 11v6M14 11v6M6 7l1 13h10l1-13M9 7V4h6v3"/>',
    eye: '<path d="M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/>',
    mail: '<rect x="3" y="5" width="18" height="14" rx="1.5"/><path d="m3 7 9 6 9-6"/>',
    print: '<path d="M7 9V3h10v6"/><rect x="3" y="9" width="18" height="8" rx="1.5"/><path d="M7 14h10v7H7z"/>',
    help: '<circle cx="12" cy="12" r="9"/><path d="M9.5 9a2.5 2.5 0 1 1 3.5 2.3c-.6.3-1 .9-1 1.6v.6M12 17v.5"/>',
    moon: '<path d="M20 14.5A8 8 0 1 1 9.5 4a6.5 6.5 0 0 0 10.5 10.5z"/>',
    sun: '<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M2 12h2M20 12h2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"/>',
    sparkles: '<path d="M12 3l1.8 4.7L18.5 9.5l-4.7 1.8L12 16l-1.8-4.7L5.5 9.5l4.7-1.8z"/><path d="M19 15l.8 2.2L22 18l-2.2.8L19 21l-.8-2.2L16 18l2.2-.8z"/>',
    grid: '<rect x="3" y="3" width="7" height="7" rx="1"/><rect x="14" y="3" width="7" height="7" rx="1"/><rect x="3" y="14" width="7" height="7" rx="1"/><rect x="14" y="14" width="7" height="7" rx="1"/>',
    lock: '<rect x="5" y="11" width="14" height="10" rx="1.5"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>',
    clipboard: '<rect x="5" y="4" width="14" height="17" rx="1.5"/><path d="M9 4V3h6v1M9 10h6M9 14h6M9 18h4"/>',
    calendar: '<rect x="3" y="5" width="18" height="16" rx="1.5"/><path d="M3 10h18M8 3v4M16 3v4"/>',
    chart: '<path d="M4 20V10M10 20V4M16 20v-7M22 20H2"/>',
    star: '<path d="m12 3 2.8 5.8 6.2.9-4.5 4.4 1 6.2L12 17.4 6.5 20.3l1-6.2L3 9.7l6.2-.9z"/>',
    arrowR: '<path d="M5 12h14M13 6l6 6-6 6"/>', arrowL: '<path d="M19 12H5M11 6l-6 6 6 6"/>',
    more: '<circle cx="5" cy="12" r="1.3"/><circle cx="12" cy="12" r="1.3"/><circle cx="19" cy="12" r="1.3"/>',
    info: '<circle cx="12" cy="12" r="9"/><path d="M12 11v6M12 7.5v.5"/>',
    save: '<path d="M5 3h11l4 4v14H4V3z"/><path d="M8 3v5h8M8 21v-7h8v7"/>',
    logout: '<path d="M15 4h4a1 1 0 0 1 1 1v14a1 1 0 0 1-1 1h-4"/><path d="M10 17l5-5-5-5M15 12H3"/>',
    keyboard: '<rect x="2" y="6" width="20" height="12" rx="1.5"/><path d="M6 10h0M10 10h0M14 10h0M18 10h0M7 14h10"/>',
    chat: '<path d="M4 19l1.4-4.2A8 8 0 1 1 9 18.5z"/>',
    box: '<path d="M3 7l9-4 9 4v10l-9 4-9-4z"/><path d="M3 7l9 4 9-4M12 11v10"/>',
    target: '<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="5"/><circle cx="12" cy="12" r="1.3"/>',
    clock: '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
    zap: '<path d="M13 2 4 14h7l-1 8 9-12h-7z"/>',
    layers: '<path d="m12 3 9 5-9 5-9-5z"/><path d="m3 13 9 5 9-5"/>',
    send: '<path d="M22 2 11 13"/><path d="M22 2 15 22l-4-9-9-4z"/>',
    undo: '<path d="M9 14 4 9l5-5"/><path d="M4 9h10a6 6 0 0 1 0 12h-3"/>',
    drag: '<circle cx="9" cy="6" r="1"/><circle cx="15" cy="6" r="1"/><circle cx="9" cy="12" r="1"/><circle cx="15" cy="12" r="1"/><circle cx="9" cy="18" r="1"/><circle cx="15" cy="18" r="1"/>',
    skip: '<path d="M5 5l9 7-9 7z"/><path d="M19 5v14"/>',
    pin: '<path d="M12 21s-7-6.3-7-12a7 7 0 0 1 14 0c0 5.7-7 12-7 12z"/><circle cx="12" cy="9" r="2.5"/>',
    whats: '<path d="M4 20l1.3-3.8A8.5 8.5 0 1 1 8 19z"/><path d="M9 9.5c.3 2.3 2.2 4.2 4.5 4.5l1-1 2 1-.5 1.5c-3.5.5-7.5-3.5-7-7L10.5 8l1 2z"/>',
    logo: '<path d="M4 15l4-4 3 3 6-7"/><path d="M14 7h3v3"/><path d="M3 20h18"/>'
  };
  UI.icon = (n, cls) => '<svg class="' + (cls || '') + '" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' + (P[n] || P.info) + '</svg>';
  UI.fillIcons = root => U.$$('[data-ic]', root || document).forEach(e => { e.outerHTML = UI.icon(e.dataset.ic); });

  // ================================================================ toasts
  UI.toast = function (msg, kind) {
    let host = U.$('.toasts'); if (!host) { host = document.createElement('div'); host.className = 'toasts'; host.setAttribute('aria-live', 'polite'); document.body.appendChild(host); }
    const t = document.createElement('div'); t.className = 'toast ' + (kind || 'info');
    t.innerHTML = UI.icon(kind === 'ok' ? 'check' : kind === 'bad' ? 'x' : kind === 'warn' ? 'alert' : 'info') + '<div>' + msg + '</div>';
    host.appendChild(t); while (host.children.length > 3) host.firstChild.remove(); setTimeout(() => { t.style.transition = 'opacity .3s'; t.style.opacity = '0'; setTimeout(() => t.remove(), 320); }, kind === 'bad' || kind === 'warn' ? 5600 : 3400);
  };

  // ================================================================ modal
  const stack = [];
  UI.modal = function (o) {
    const ovl = document.createElement('div'); ovl.className = 'ovl' + (o.top ? ' top' : '');
    const d = document.createElement('div'); d.className = 'dlg ' + (o.size || 'md'); d.setAttribute('role', 'dialog'); d.setAttribute('aria-modal', 'true');
    d.innerHTML = '<header>' + (o.icon ? '<div class="ic ' + (o.tone || '') + '">' + UI.icon(o.icon) + '</div>' : '') + '<div class="grow"><h2>' + esc(o.title || '') + '</h2>' + (o.sub ? '<p>' + o.sub + '</p>' : '') + '</div>' + (o.headExtra || '') + (o.noClose ? '' : '<button class="x" type="button" data-close aria-label="Fechar">' + UI.icon('x') + '</button>') + '</header>' +
      '<div class="body' + (o.flush ? ' flush' : '') + '"></div>' + (o.footer === false ? '' : '<footer></footer>');
    ovl.appendChild(d); document.body.appendChild(ovl);
    const body = d.querySelector('.body'); const foot = d.querySelector('footer');
    if (typeof o.body === 'string') body.innerHTML = o.body; else if (o.body) body.appendChild(o.body);
    const m = { el: d, ovl, body, foot, closed: false, onClose: o.onClose, data: {} };
    m.close = function (v) { if (m.closed) return; if (m.beforeClose && m.beforeClose(v) === false) return; m.closed = true; ovl.remove(); const i = stack.indexOf(m); if (i >= 0) stack.splice(i, 1); if (m.onClose) m.onClose(v); if (m._resolve) m._resolve(v); };
    m.setFooter = function (btns) {
      if (!foot) return; foot.innerHTML = '';
      (btns || []).forEach(b => {
        if (b === '|') { const s = document.createElement('span'); s.className = 'sp'; foot.appendChild(s); return; }
        if (typeof b === 'string') { const s = document.createElement('span'); s.className = 'muted'; s.style.fontSize = '12px'; s.innerHTML = b; foot.appendChild(s); return; }
        const e = document.createElement('button'); e.type = 'button'; e.className = 'btn ' + (b.cls || ''); e.innerHTML = (b.icon ? UI.icon(b.icon) : '') + esc(b.label); if (b.id) e.id = b.id; if (b.disabled) e.disabled = true;
        e.addEventListener('click', () => {
          if (!b.click) { m.close(b.value); return; }
          const r = b.click(m, e);
          if (r && typeof r.then === 'function') { e.disabled = true; r.then(v => { e.disabled = false; if (v !== false && b.close !== false && !b.keep) m.close(b.value); }, () => { e.disabled = false; }); return; }
          if (r !== false && b.close !== false && !b.keep) m.close(b.value);
        });
        foot.appendChild(e);
      });
    };
    if (o.footer && foot) m.setFooter(o.footer);
    d.addEventListener('click', e => { if (e.target.closest('[data-close]')) m.close(); });
    if (o.closeOnBackdrop) ovl.addEventListener('mousedown', e => { if (e.target === ovl) m.close(); });
    stack.push(m);
    m.promise = new Promise(res => { m._resolve = res; });
    setTimeout(() => { const f = d.querySelector('[autofocus]') || d.querySelector('.body input:not([type=checkbox]):not([readonly]), .body select, .body textarea'); if (f && !o.noFocus) f.focus(); }, 30);
    return m;
  };
  UI.topModal = () => stack[stack.length - 1];
  UI.closeAll = () => { stack.slice().forEach(m => m.close()); };
  // Aviso (equivalente ao Aviso() do Protheus): devolve o índice do botão (ou -1 ao fechar)
  UI.aviso = function (title, msg, botoes, tone) {
    return new Promise(res => {
      let done = false;
      const m = UI.modal({ title, icon: tone === 'warn' ? 'alert' : tone === 'bad' ? 'x' : tone === 'ok' ? 'check' : 'info', tone: tone || '', size: 'sm', top: true, body: '<div class="aviso-msg">' + msg + '</div>', noFocus: true,
        onClose: () => { if (!done) res(-1); } });
      m.setFooter(['|'].concat((botoes || ['OK']).map((b, i) => ({ label: b, cls: i === 0 ? 'primary' : '', click: () => { done = true; res(i); } }))));
      setTimeout(() => { const b = m.foot.querySelector('.btn.primary'); if (b) b.focus(); }, 40);
    });
  };
  UI.confirm = (title, msg, ok, tone) => UI.aviso(title, msg, [ok || 'Confirmar', 'Cancelar'], tone).then(i => i === 0);
  // Erro devolvido pelo servidor (com a lista de pendências, quando houver)
  UI.erro = function (res, titulo) {
    let msg = '<p>' + esc(res.msg || 'Não foi possível concluir a operação.') + '</p>';
    if (res.erros && res.erros.length) msg += '<ul class="err-list">' + res.erros.map(x => '<li>' + esc(x) + '</li>').join('') + '</ul>';
    // falha de execução no Protheus: pilha de chamadas para o suporte (selecionável para copiar)
    if (res.pilha) msg += '<details style="margin-top:10px"><summary class="muted" style="cursor:pointer;font-size:12px">Detalhes técnicos</summary><pre class="pre" style="user-select:text;max-height:220px;overflow:auto">' + esc(res.pilha) + '</pre></details>';
    return UI.aviso(titulo || 'Atenção', msg, ['OK'], 'warn');
  };

  // ================================================================ menu (popover)
  UI.menu = function (anchor, items, opts) {
    UI.closeMenu();
    const m = document.createElement('div'); m.className = 'menu'; m.setAttribute('role', 'menu');
    items.forEach(it => {
      if (it === '-') { m.appendChild(document.createElement('hr')); return; }
      if (it.h) { const h = document.createElement('h6'); h.textContent = it.h; m.appendChild(h); return; }
      const b = document.createElement('button'); b.type = 'button'; b.setAttribute('role', 'menuitem');
      b.innerHTML = (it.icon ? UI.icon(it.icon) : '<span style="width:15px"></span>') + '<span class="grow">' + esc(it.label) + (it.sub ? '<br><small class="muted">' + esc(it.sub) + '</small>' : '') + '</span>' + (it.key ? '<kbd>' + esc(it.key) + '</kbd>' : '') + (it.check !== undefined ? (it.check ? UI.icon('check') : '') : '');
      if (it.disabled) b.disabled = true;
      b.addEventListener('click', () => { UI.closeMenu(); if (it.run) it.run(); });
      m.appendChild(b);
    });
    document.body.appendChild(m);
    const r = anchor.getBoundingClientRect(); const mw = m.offsetWidth, mh = m.offsetHeight;
    let x = (opts && opts.alignRight) ? r.right - mw : r.left; let y = r.bottom + 4;
    if (x + mw > innerWidth - 8) x = innerWidth - mw - 8; if (x < 8) x = 8;
    if (y + mh > innerHeight - 8) y = Math.max(8, r.top - mh - 4);
    m.style.left = x + 'px'; m.style.top = y + 'px';
    UI._menu = m;
    setTimeout(() => document.addEventListener('mousedown', UI._menuOut = e => { if (!m.contains(e.target)) UI.closeMenu(); }), 0);
    return m;
  };
  UI.closeMenu = function () { if (UI._menu) { UI._menu.remove(); UI._menu = null; document.removeEventListener('mousedown', UI._menuOut); } };

  // ================================================================ gráficos
  UI.chart = {
    bars(labels, values, o) {
      o = o || {}; const W = o.w || 560, H = o.h || 180, pl = 8, pr = 8, pt = 18, pb = 22;
      const max = Math.max(1, ...values); const n = values.length; const bw = (W - pl - pr) / Math.max(1, n); const avg = U.sum(values) / (n || 1);
      let s = '<svg class="chart" width="' + W + '" height="' + H + '" viewBox="0 0 ' + W + ' ' + H + '" role="img" aria-label="' + esc(o.aria || 'Gráfico') + '">';
      for (let g = 1; g <= 3; g++) { const y = pt + (H - pt - pb) * g / 4; s += '<line class="grid" x1="' + pl + '" x2="' + (W - pr) + '" y1="' + y + '" y2="' + y + '"/>'; }
      values.forEach((v, i) => {
        const h = (H - pt - pb) * v / max; const x = pl + i * bw + bw * 0.16; const w = bw * 0.68; const y = H - pb - h;
        const hl = o.hl === i || (o.hl === 'last' && i === n - 1);
        s += '<rect class="bar' + (hl ? ' hl' : '') + '" x="' + x.toFixed(1) + '" y="' + y.toFixed(1) + '" width="' + w.toFixed(1) + '" height="' + Math.max(0, h).toFixed(1) + '" rx="2"><title>' + esc(labels[i]) + ': ' + U.qty(v) + '</title></rect>';
        if (n <= 14) s += '<text class="val" x="' + (x + w / 2).toFixed(1) + '" y="' + (y - 4).toFixed(1) + '" text-anchor="middle">' + U.qty(v) + '</text>';
        if (n <= 14 || i % Math.ceil(n / 10) === 0) s += '<text x="' + (x + w / 2).toFixed(1) + '" y="' + (H - 6) + '" text-anchor="middle">' + esc(labels[i]) + '</text>';
      });
      if (o.avg && n > 1) { const y = H - pb - (H - pt - pb) * avg / max; s += '<line class="avg" x1="' + pl + '" x2="' + (W - pr) + '" y1="' + y + '" y2="' + y + '"><title>Média: ' + U.qty(avg) + '</title></line>'; }
      return s + '</svg>';
    }
  };

  // ================================================================ helpers visuais
  UI.giroDot = g => '<span class="giro ' + g + '" title="' + SS.GIRO[g] + '"></span>';
  UI.lblTag = id => { const l = SS.rotulo(id); if (!l) return ''; return '<span class="lbl-tag' + (SS.palDark(l.cor) ? ' dark-txt' : '') + '" style="background:' + SS.palHex(l.cor) + '">' + esc(l.nome) + '</span>'; };
  UI.lblTags = ids => (ids || []).map(UI.lblTag).join(' ');
  UI.dbar = function (r) {
    const max = Math.max(SS.st.dias + (r.lt || 0), 1); const d = Math.min(r.dur || 0, max * 1.2);
    const pct = U.clamp(d / max * 100, 0, 100); const cls = r.risco ? 'bad' : (r.dur || 0) < SS.st.dias + (r.lt || 0) ? 'warn' : '';
    return '<div class="dbar" title="Estoque dura ' + U.dias(r.dur) + ' dia(s); reposição leva ' + (r.lt || 0) + ' dia(s)"><i class="' + cls + '" style="width:' + pct.toFixed(0) + '%"></i><b style="left:' + U.clamp((r.lt || 0) / max * 100, 0, 100).toFixed(0) + '%"></b></div>';
  };
  UI.tipoNome = t => ({ ME: 'Mercadoria', MP: 'Matéria-prima', PA: 'Produto acabado', PI: 'Intermediário', MC: 'Material de consumo' }[t] || t);
  UI.filOpts = (sel, todas) => (todas ? '<option value="YY"' + (sel === 'YY' ? ' selected' : '') + '>Filiais da análise</option><option value="XX"' + (sel === 'XX' ? ' selected' : '') + '>Todas as filiais</option>' : '') + SS.st.filSel.map(f => '<option value="' + esc(f) + '"' + (sel === f ? ' selected' : '') + '>' + esc(f) + ' - ' + esc(SS.filNome(f)) + '</option>').join('');
  UI.theme = function (t) {
    const root = document.documentElement;
    if (!t) t = root.getAttribute('data-theme') === 'dark' ? 'light' : (root.getAttribute('data-theme') === 'light' ? 'dark' : (matchMedia('(prefers-color-scheme: dark)').matches ? 'light' : 'dark'));
    root.setAttribute('data-theme', t); U.store.set('tema', t);
  };
  (function () { const t = U.store.get('tema'); if (t) document.documentElement.setAttribute('data-theme', t); })();
  UI.loading = msg => '<div class="det-loading"><span class="spin"></span>' + esc(msg || 'Carregando…') + '</div>';

  // ================================================================ grade virtualizada (grade de produtos)
  UI.gridPrefs = function (key) {
    const saved = U.store.get('cols.' + key);
    const base = SS.COLS.map(c => ({ id: c.id, w: c.w, hide: false, t: '' }));
    if (!saved) return base;
    const out = []; saved.forEach(s => { if (SS.col(s.id)) out.push(Object.assign({ id: s.id, w: SS.col(s.id).w, hide: false, t: '' }, s)); });
    base.forEach(b => { if (!out.some(o => o.id === b.id)) out.push(b); });
    return out;
  };
  UI.saveGridPrefs = (key, prefs) => U.store.set('cols.' + key, prefs);
  UI.colTitle = (pref, c) => (pref && pref.t) || c.t;

  UI.Grid = function (host, o) {
    const G = { o, rowH: o.rowH || 30, prefs: o.prefs, cur: { r: -1, c: 2 }, editing: null };
    host.innerHTML = '<div class="vgrid" tabindex="0" role="grid" aria-label="Produtos"><table><colgroup></colgroup><thead><tr></tr></thead><tbody></tbody></table><div class="vgrid-empty hidden"></div></div>';
    const box = host.querySelector('.vgrid'); const table = box.querySelector('table'); const cg = table.querySelector('colgroup'); const thr = table.querySelector('thead tr'); const tb = table.querySelector('tbody');
    G.el = box;
    box.querySelector('.vgrid-empty').addEventListener('click', e => { if (e.target.closest('[data-abrefil]')) UI.run('filtro'); });
    const lead = () => { const a = [{ id: '_mk', w: 34, lead: 1 }, { id: '_giro', w: 26, lead: 1 }]; const nr = SS.cfg.ROTCOL || 0; for (let i = 0; i < nr; i++) a.push({ id: '_rot' + i, w: 28, lead: 1, rot: i }); return a; };
    G.columns = function () {
      const a = lead();
      G.prefs.filter(p => !p.hide).forEach(p => { const c = SS.col(p.id); if (c) a.push(Object.assign({}, c, { w: p.w || c.w, title: UI.colTitle(p, c) })); });
      let left = 0; let lastFrz = -1;
      a.forEach((c, i) => { if (c.lead || c.frz) { c._left = left; left += c.w; lastFrz = i; } });
      if (lastFrz >= 0) a[lastFrz]._last = true;
      return a;
    };
    G.renderHead = function () {
      const cols = G.cols = G.columns(); const s = SS.st.sort;
      cg.innerHTML = cols.map(c => '<col style="width:' + c.w + 'px">').join('');
      table.style.width = U.sum(cols, c => c.w) + 'px';
      thr.innerHTML = cols.map((c, i) => {
        const frz = c._left !== undefined ? ' frz' + (c._last ? ' frz-last' : '') : ''; const st = c._left !== undefined ? ' style="left:' + c._left + 'px"' : '';
        if (c.id === '_mk') return '<th class="c' + frz + '"' + st + ' data-ci="' + i + '" title="Clique para marcar todos os produtos com sugestão">' + UI.icon('check').replace('<svg', '<svg style="width:13px;height:13px;vertical-align:-2px"') + '</th>';
        if (c.id === '_giro') return '<th class="c' + frz + '"' + st + ' data-ci="' + i + '" title="Classificação de giro" data-sort="ind">G</th>';
        if (c.rot !== undefined) return '<th class="c' + frz + '"' + st + ' data-ci="' + i + '" title="Rótulos">' + (c.rot === 0 ? UI.icon('tag').replace('<svg', '<svg style="width:13px;height:13px;vertical-align:-2px"') : '') + '</th>';
        return '<th class="' + (c.n ? 'r' : '') + (c.edit ? ' ed' : '') + (c.cad ? ' cad' : '') + frz + '"' + st + ' data-ci="' + i + '" data-sort="' + c.id + '" title="' + esc(c.title) + (c.edit ? ' — editável na grade: grava ' + esc(c.grava || 'na análise') : '') + '">' + esc(c.title) + (s.col === c.id ? '<span class="srt">' + (s.asc ? '▲' : '▼') + '</span>' : '') + '<span class="rsz" data-rsz="' + c.id + '"></span></th>';
      }).join('');
    };
    G.rows = [];
    // Estado de edição: com uma célula aberta, os redesenhos da grade (respostas do servidor, rolagem, mudança de
    // tamanho) ficam pendentes até o fim da edição; se o campo sair da tela por qualquer motivo, a edição é dada por
    // encerrada. Assim a grade nunca fica presa em "editando". Uma gravação por vez (G.saving)
    G.saving = 0;
    G.isEditing = function () { if (G.editing && !(G.editing.inp && G.editing.inp.isConnected)) G.editing = null; return !!G.editing; };
    G.refresh = function () {
      if (G.isEditing()) { G._pend = true; return; }
      G._pend = false;
      G.rows = o.rows();
      const foc = SS.st.focus; G.cur.r = foc ? G.rows.findIndex(r => r.cod === foc) : -1;
      G.paint();
      const em = box.querySelector('.vgrid-empty');
      if (!G.rows.length) {
        em.classList.remove('hidden');
        em.innerHTML = SS.rowsAll.length ? '<div class="empty">' + UI.icon('search') + '<b>Nenhum produto neste filtro.</b><br>Revise as faixas de giro, o filtro rápido ou a busca.</div>'
          : SS.st.semFiltro ? '<div class="empty">' + UI.icon('filter') + '<b>Grade limpa, sem pesquisa.</b><br>Escolha no filtro os produtos que entram na análise.<br><button class="btn primary sm" type="button" data-abrefil style="margin-top:10px">' + UI.icon('filter') + 'Abrir filtro</button></div>'
          : '<div class="empty">' + UI.icon('search') + '<b>Nenhum produto analisado.</b><br>Use o Filtro para escolher os produtos e clique em Atualizar.</div>';
      } else em.classList.add('hidden');
    };
    let raf = 0;
    G.paint = function () {
      if (G.isEditing()) { G._pend = true; return; }
      const n = G.rows.length; const vh = box.clientHeight || 600; const st0 = box.scrollTop;
      const hh = 34; const first = Math.max(0, Math.floor(st0 / G.rowH) - 8); const last = Math.min(n, Math.ceil((st0 + vh - hh) / G.rowH) + 8);
      const cols = G.cols; const out = [];
      out.push('<tr class="spacer"><td colspan="' + cols.length + '" style="height:' + (first * G.rowH) + 'px"></td></tr>');
      for (let i = first; i < last; i++) out.push(G.rowHtml(G.rows[i], i));
      out.push('<tr class="spacer"><td colspan="' + cols.length + '" style="height:' + ((n - last) * G.rowH) + 'px"></td></tr>');
      tb.innerHTML = out.join('');
    };
    G.rowHtml = function (r, i) {
      const cols = G.cols; const mk = !!r.chk;
      let h = '<tr data-i="' + i + '" class="' + (i === G.cur.r ? 'cur' : '') + (mk ? ' mk' : '') + '">';
      for (let ci = 0; ci < cols.length; ci++) {
        const c = cols[ci]; const frz = c._left !== undefined; const st = frz ? ' style="left:' + c._left + 'px"' : '';
        let cls = frz ? 'frz' + (c._last ? ' frz-last' : '') : '';
        if (i === G.cur.r && ci === G.cur.c) cls += ' cell-cur';
        if (c.id === '_mk') { h += '<td class="c ld mkc ' + cls + '"' + st + ' data-c="' + ci + '"><span class="mk-box"></span></td>'; continue; }
        if (c.id === '_giro') { h += '<td class="c ld ' + cls + '"' + st + ' data-c="' + ci + '">' + UI.giroDot(r.giro) + '</td>'; continue; }
        if (c.rot !== undefined) { const id = r.rotulos[c.rot]; const l = id !== undefined && SS.rotulo(id); h += '<td class="c ld rotc ' + cls + '"' + st + ' data-c="' + ci + '">' + (l ? '<span class="lbl-dot" style="background:' + SS.palHex(l.cor) + '" title="' + esc(l.nome) + '"></span>' : '') + '</td>'; continue; }
        const v = SS.fmtCell(c, r);
        cls += (c.n ? ' r' : '') + (c.al === 'c' ? ' c' : '') + (c.edit ? ' ed' : '') + (c.cls ? ' ' + c.cls(r) : '');
        let inner = esc(v);
        if (c.id === 'desc' && r.tipo === 'PA') inner = '<span class="pill neutral" style="font-size:10px;padding:0 5px" title="Produto acabado: marcação vai para a lista de produção">PA</span> ' + inner;
        h += '<td class="' + cls + '"' + st + ' data-c="' + ci + '" title="' + esc(v) + '">' + inner + '</td>';
      }
      return h + '</tr>';
    };
    box.addEventListener('scroll', () => { if (raf) return; raf = requestAnimationFrame(() => { raf = 0; if (!G.isEditing()) G.paint(); }); });
    G.setCur = function (ri, ci, scroll) {
      if (ri < 0 || ri >= G.rows.length) return;
      G.cur.r = ri; if (ci !== undefined) G.cur.c = U.clamp(ci, 0, G.cols.length - 1);
      const r = G.rows[ri]; SS.setFocus(r.cod);
      if (scroll) { const top = ri * G.rowH, bot = top + G.rowH; const vh = box.clientHeight - 34; if (top < box.scrollTop) box.scrollTop = top; else if (bot > box.scrollTop + vh) box.scrollTop = bot - vh; }
      // só troca as classes (sem redesenhar): redesenhar no clique trocava a célula e o duplo clique se perdia
      if (!tb.querySelector('tr[data-i="' + ri + '"]')) G.paint(); else G.markCur();
    };
    G.markCur = function () {
      U.$$('tr.cur', tb).forEach(x => x.classList.remove('cur')); U.$$('td.cell-cur', tb).forEach(x => x.classList.remove('cell-cur'));
      const tr = tb.querySelector('tr[data-i="' + G.cur.r + '"]'); if (!tr) return; tr.classList.add('cur');
      const td = tr.querySelector('td[data-c="' + G.cur.c + '"]'); if (td) td.classList.add('cell-cur');
    };
    G.focusCod = function (cod, scroll) { const i = G.rows.findIndex(r => r.cod === cod); if (i >= 0) G.setCur(i, undefined, scroll !== false); };
    G.curRow = () => G.rows[G.cur.r];
    thr.addEventListener('click', e => {
      if (e.target.closest('.rsz')) return;
      const th = e.target.closest('th'); if (!th) return; const c = G.cols[+th.dataset.ci];
      if (c.id === '_mk') { if (o.onMarkAll) o.onMarkAll(); return; }
      const sc = th.dataset.sort; if (sc) SS.setSort(sc);
    });
    thr.addEventListener('mousedown', e => {
      const h = e.target.closest('.rsz'); if (!h) return; e.preventDefault(); e.stopPropagation();
      const id = h.dataset.rsz; const pref = G.prefs.find(p => p.id === id); const x0 = e.clientX; const w0 = pref.w || SS.col(id).w;
      const mv = ev => { pref.w = Math.max(40, w0 + ev.clientX - x0); G.renderHead(); G.paint(); };
      const up = () => { document.removeEventListener('mousemove', mv); document.removeEventListener('mouseup', up); if (o.onPrefs) o.onPrefs(G.prefs); };
      document.addEventListener('mousemove', mv); document.addEventListener('mouseup', up);
    });
    // clique seleciona a célula; duplo clique (detail = 2 no segundo mousedown) edita, como no FWBrowse do painel atual
    tb.addEventListener('mousedown', e => {
      const td = e.target.closest('td[data-c]'); const tr = e.target.closest('tr[data-i]'); if (!td || !tr || G.isEditing()) return;
      const ri = +tr.dataset.i, ci = +td.dataset.c; const c = G.cols[ci]; const r = G.rows[ri];
      if (c.id === '_mk') { e.preventDefault(); if (e.detail === 1) { G.setCur(ri, G.cur.c); UI.toggleMark(r.cod); } return; }
      if (e.detail >= 2) {
        e.preventDefault();
        if (c.rot !== undefined) { UI.run('rotulos', r.cod); return; }
        if (c.edit) { G.edit(ri, ci); return; }
        if (o.onDbl) o.onDbl(r.cod, c.id);
        return;
      }
      G.setCur(ri, ci);
    });
    box.addEventListener('keydown', e => {
      if (G.isEditing()) return;
      const k = e.key; const ri = G.cur.r, ci = G.cur.c;
      if (k === 'ArrowDown') { e.preventDefault(); G.setCur(Math.min(G.rows.length - 1, ri + 1), ci, true); }
      else if (k === 'ArrowUp') { e.preventDefault(); G.setCur(Math.max(0, ri - 1), ci, true); }
      else if (k === 'ArrowRight') { e.preventDefault(); G.setCur(Math.max(0, ri), ci + 1, true); scrollColIntoView(); }
      else if (k === 'ArrowLeft') { e.preventDefault(); G.setCur(Math.max(0, ri), ci - 1, true); scrollColIntoView(); }
      else if (k === 'PageDown') { e.preventDefault(); G.setCur(Math.min(G.rows.length - 1, ri + 15), ci, true); }
      else if (k === 'PageUp') { e.preventDefault(); G.setCur(Math.max(0, ri - 15), ci, true); }
      else if (k === 'Home' && e.ctrlKey) { e.preventDefault(); G.setCur(0, ci, true); }
      else if (k === 'End' && e.ctrlKey) { e.preventDefault(); G.setCur(G.rows.length - 1, ci, true); }
      else if (k === ' ' && ri >= 0) { e.preventDefault(); UI.toggleMark(G.rows[ri].cod); }
      else if ((k === 'Enter' || k === 'F2') && ri >= 0) { e.preventDefault(); const c = G.cols[ci]; if (c && c.edit) G.edit(ri, ci); else if (o.onDbl) o.onDbl(G.rows[ri].cod, c ? c.id : ''); }
      else if (ri >= 0 && k.length === 1 && !e.ctrlKey && !e.altKey && !e.metaKey) { const c = G.cols[ci]; if (c && c.edit && c.editId !== 'forn' && (c.n ? /[0-9,]/.test(k) : true)) { e.preventDefault(); G.edit(ri, ci, k); } }
    });
    function scrollColIntoView() {
      const td = tb.querySelector('tr.cur td.cell-cur'); if (!td || td.classList.contains('frz')) return;
      const frzW = U.sum(G.cols.filter(c => c._left !== undefined), c => c.w);
      const l = td.offsetLeft, r = l + td.offsetWidth;
      if (l < box.scrollLeft + frzW) box.scrollLeft = l - frzW; else if (r > box.scrollLeft + box.clientWidth) box.scrollLeft = r - box.clientWidth;
    }
    G.edit = function (ri, ci, first) {
      const r = G.rows[ri]; const c = G.cols[ci];
      if (c.editId === 'forn') { UI.run('fornecedores', r.cod); return; }
      if (G.saving) { UI.toast('Aguarde: gravando a alteração anterior…', 'info'); return; }
      const chk = SS.podeEditar(r, c);
      if (!chk.ok) { if (chk.abre === 'qtdFil') UI.run('qtdFil', r.cod); else UI.aviso('Edição não permitida', esc(chk.msg), ['OK'], 'warn'); return; }
      G.setCur(ri, ci);
      const tr = tb.querySelector('tr[data-i="' + ri + '"]'); const td = tr && tr.querySelector('td[data-c="' + ci + '"]'); if (!td) return;
      const orig = c.n ? (r[c.id] || 0) : String(r[c.id] === undefined || r[c.id] === null ? '' : r[c.id]);
      td.classList.add('edit-mode');
      td.innerHTML = '<div class="cell-ed"><input type="text" inputmode="' + (c.n ? 'decimal' : 'text') + '" value="' + esc(first !== undefined ? first : (c.n ? U.numIn(orig) : orig)) + '">' + (c.f3 ? '<button type="button" class="f3in" tabindex="-1" title="Pesquisar (F3)">' + UI.icon('search') + '</button>' : '') + '</div>';
      const inp = td.querySelector('input'); G.editing = { ri, ci, inp };
      inp.focus(); if (first === undefined) inp.select();
      let finished = false; let f3Aberto = false;
      const end = async (commit) => {
        if (finished || f3Aberto) return; finished = true;
        const val = inp.value; G.editing = null;
        const changed = c.n ? U.parseNum(val) !== U.round(orig, 4) : val.trim().toUpperCase() !== String(orig).trim().toUpperCase();
        if (commit && changed) { td.classList.add('saving'); G.saving++; try { await UI.editCell(r.cod, c, val); } finally { G.saving--; } }
        G.refresh(); box.focus();
      };
      // pesquisa padrão do Protheus (F3) para o campo, sem encerrar a edição enquanto a consulta está aberta
      const abreF3 = () => {
        if (!c.f3 || f3Aberto) return; f3Aberto = true;
        UI.f3(c.f3).then(res => { f3Aberto = false; if (res && res.ok) { inp.value = res.valor; end(true); } else inp.focus(); });
      };
      const bf3 = td.querySelector('.f3in'); if (bf3) bf3.addEventListener('mousedown', ev => { ev.preventDefault(); abreF3(); });
      inp.addEventListener('keydown', ev => {
        if (ev.key === 'Enter') { ev.preventDefault(); end(true).then(() => { G.setCur(Math.min(G.rows.length - 1, G.cur.r + 1), G.cur.c, true); }); }
        else if (ev.key === 'Escape') { ev.preventDefault(); ev.stopPropagation(); end(false); }
        else if (ev.key === 'Tab') { ev.preventDefault(); end(true); }
        else if (ev.key === 'F3') { ev.preventDefault(); ev.stopPropagation(); abreF3(); }
      });
      inp.addEventListener('blur', () => end(true));
    };
    G.renderHead(); { const di = G.cols.findIndex(c => c.id === 'desc'); if (di >= 0) G.cur.c = di; } G.refresh();
    if (typeof ResizeObserver !== 'undefined') new ResizeObserver(() => { if (!G.isEditing()) G.paint(); }).observe(box);
    return G;
  };

  // ================================================================ edição de células com as regras do produto (servidor)
  UI.editCell = async function (cod, c, valor) {
    if (c.fid === 'B1_EMIN' || c.fid === 'B1_EMAX') return UI.minMax(cod, c, valor);
    if (c.n) { const v = U.parseNum(valor); if (isNaN(v) || v < 0) { await UI.aviso('Valor inválido', 'Informe um número válido (zero ou maior).', ['OK'], 'warn'); return false; } }
    const res = await SS.editar(cod, c.fid, c.n ? U.parseNum(valor) : valor);
    if (!res.ok) {
      if (res.abre === 'qtdFil') { UI.run('qtdFil', cod); return false; }
      await UI.aviso('Não foi possível alterar', esc(res.msg || 'Valor inválido.'), ['OK'], 'warn'); return false;
    }
    if (res.msg) UI.toast(esc(res.msg), 'ok');
    return true;
  };
  // estoque mínimo/máximo: pergunta Filial Atual x Filiais Selecionadas, avisa outras filiais afetadas; Cancelar devolve o valor
  UI.minMax = async function (cod, c, valor) {
    const v = U.parseNum(valor); if (isNaN(v) || v < 0) { await UI.aviso('Valor inválido', 'Informe um número válido (zero ou maior).', ['OK'], 'warn'); return false; }
    const r = SS.row(cod); const nome = c.title || c.t;
    let mmOpc = 1, mmCont = true;
    if (SS.st.filSel.length > 1) {
      const fa = SS.ctx.filialAcesso;
      let msg = '<p>Você está alterando <b>' + esc(nome) + '</b> do produto <b>' + esc(cod) + ' - ' + esc(r.desc) + '</b> com mais de uma filial selecionada. Para qual filial a alteração deve valer?</p>' +
        '<p><b>Filial atual:</b> ' + esc(fa) + ' - ' + esc(SS.filNome(fa)) + '<br><b>Filiais selecionadas:</b> ' + esc(SS.st.filSel.join(', ')) + '</p>' +
        '<p class="muted">O valor é gravado em cada filial escolhida. A coluna soma o indicador de cada filial; o cadastro do produto, compartilhado pelas filiais sem indicador, conta uma vez só.</p>';
      if (SS.st.filSel.indexOf(fa) < 0) msg += '<div class="note warn">A filial atual não está entre as selecionadas: o total da grade só muda se a alteração também valer para alguma delas.</div>';
      const op = await UI.aviso('Mais de uma filial selecionada', msg, ['Filial Atual', 'Filiais Selecionadas', 'Cancelar']);
      if (op !== 0 && op !== 1) { UI.toast('Alteração cancelada. O valor anterior foi mantido.', 'info'); return false; }
      mmOpc = op + 1;
      let info = {}; try { info = await SS.mmInfo(cod, c.fid, mmOpc); } catch (e) { await UI.aviso('Atenção', esc(e.message), ['OK'], 'warn'); return false; }
      if (info.msg) {
        const op2 = await UI.aviso('Alteração em outras filiais', '<div class="pre">' + esc(info.msg) + '</div>', ['Continuar', 'Cancelar'], 'warn');
        if (op2 !== 0) { UI.toast('Alteração cancelada. O valor anterior foi mantido.', 'info'); return false; }
      }
    }
    const res = await SS.editar(cod, c.fid, v, { mmOpc, mmCont });
    if (!res.ok) { await UI.aviso('Não foi possível alterar', esc(res.msg || ''), ['OK'], 'warn'); return false; }
    UI.toast(esc(nome) + ' gravado' + (mmOpc === 2 ? ' nas filiais selecionadas.' : ' na filial atual.'), 'ok');
    return true;
  };

  // pesquisa padrão do Protheus (F3): a consulta abre na tela do Protheus, sobre a página
  UI.f3 = function (chave) {
    const o = document.createElement('div'); o.className = 'ovl busy-ovl';
    o.innerHTML = '<div class="card busy-card"><span class="spin"></span><b>Pesquisa aberta no Protheus…</b></div>';
    document.body.appendChild(o);
    return SS.f3(chave).then(r => { o.remove(); return r && r.fallback ? UI.f3Lista(chave, r) : r; })
      .catch(e => { o.remove(); if (e.data && e.data.pilha) UI.erro({ msg: e.message, pilha: e.data.pilha }); else UI.toast(esc(e.message), 'warn'); return { ok: false }; });
  };
  // pesquisa própria do painel, aberta quando a consulta padrão do Protheus falha no ambiente (mesmos cadastros)
  const F3NOME = { forn: 'fornecedor', transpF: 'fornecedor transportador', transpC: 'transportadora', cond: 'condição de pagamento', comprador: 'comprador', local: 'armazém', prod: 'produto', grupo: 'grupo de produto', tipo: 'tipo de produto', um: 'unidade de medida' };
  UI.f3Lista = function (chave, info) {
    return new Promise(resolve => {
      let feito = false; let lista = []; let seq = 0;
      const m = UI.modal({ title: 'Pesquisar ' + (F3NOME[chave] || ''), sub: 'Digite o início do código ou parte da descrição e clique no registro.', icon: 'search', size: 'md', top: true, onClose: () => { if (!feito) resolve({ ok: false }); } });
      m.body.innerHTML = '<input class="input" data-q placeholder="Código ou descrição" autofocus><div data-res style="margin-top:10px">' + UI.loading('Pesquisando…') + '</div>' +
        '<details style="margin-top:10px"><summary class="muted" style="cursor:pointer;font-size:12px">Por que esta pesquisa?</summary><p class="muted" style="font-size:12px;margin:6px 0">A pesquisa padrão do Protheus não abriu neste ambiente' + (info.aviso ? ' (' + esc(info.aviso) + ')' : '') + '. Esta é a pesquisa do próprio painel, nos mesmos cadastros.</p>' +
        (info.pilha ? '<pre class="pre" style="user-select:text;max-height:160px;overflow:auto">' + esc(info.pilha) + '</pre>' : '') + '</details>';
      m.setFooter(['|', { label: 'Cancelar' }]);
      const res = m.body.querySelector('[data-res]'); const inp = m.body.querySelector('[data-q]');
      const escolhe = i => { const r = lista[i]; if (!r) return; feito = true; m.close(); resolve(Object.assign({ ok: true }, r)); };
      const busca = () => {
        const n = ++seq;
        SS.api('f3busca', { chave, texto: inp.value.trim() }).then(d => {
          if (n !== seq) return;
          lista = d.lista || []; const lj = lista.some(r => r.loja);
          res.innerHTML = lista.length ? '<div class="tbl-wrap" style="max-height:46vh"><table class="tbl"><thead><tr><th>Código</th>' + (lj ? '<th>Loja</th>' : '') + '<th>Descrição</th></tr></thead><tbody>' +
            lista.map((r, i) => '<tr data-i="' + i + '" style="cursor:pointer"><td class="mono"><b>' + esc(r.valor) + '</b></td>' + (lj ? '<td>' + esc(r.loja) + '</td>' : '') + '<td>' + esc(r.desc) + '</td></tr>').join('') +
            '</tbody></table></div>' + (lista.length >= 50 ? '<div class="muted" style="font-size:12px;margin-top:6px">Mostrando os 50 primeiros: refine a pesquisa.</div>' : '') : '<div class="empty">Nada encontrado.</div>';
        }).catch(e => { if (n === seq) res.innerHTML = '<div class="note warn">' + esc(e.message) + '</div>'; });
      };
      inp.addEventListener('input', U.debounce(busca, 300));
      inp.addEventListener('keydown', e => { if (e.key === 'Enter') { e.preventDefault(); e.stopPropagation(); escolhe(0); } });
      res.addEventListener('click', e => { const tr = e.target.closest('tr[data-i]'); if (tr) escolhe(+tr.dataset.i); });
      busca();
    });
  };
  UI.f3Btn = chave => '<button class="btn icon f3" type="button" data-f3="' + chave + '" tabindex="-1" title="Pesquisar (F3)">' + UI.icon('search') + '</button>';

  UI.toggleMark = async function (cod) {
    const r = SS.row(cod); if (!r) return;
    const was = !!r.chk;
    const res = await SS.mark(cod, !was);
    if (!res.ok) {
      const i = await UI.aviso(was ? 'Não foi possível desmarcar' : 'Não foi possível marcar', esc(res.msg || ''), res.abre === 'fornecedores' ? ['Escolher fornecedor', 'Fechar'] : ['OK'], 'warn');
      if (res.abre === 'fornecedores' && i === 0) UI.run('fornecedores', cod);
      return;
    }
    const n = SS.row(cod);
    if (n && n.tipo === 'PA') UI.toast(was ? 'PA retirado da lista de produção.' : 'PA incluído na lista de produção (' + U.qty(n.sug) + ' ' + esc(n.um) + ').', 'info');
    else if (!was && n) UI.toast('<b>' + esc(n.desc) + '</b> no carrinho de ' + esc(n.fornNome || n.forn) + '.', 'ok');
  };

  // ================================================================ paleta de comandos (Ctrl+K)
  UI.palette = function () {
    if (U.$('.ovl .palette')) return;
    const ovl = document.createElement('div'); ovl.className = 'ovl top';
    ovl.innerHTML = '<div class="palette" role="dialog" aria-label="Buscar produto ou ação"><div class="pin">' + UI.icon('search') + '<input placeholder="Buscar produto (código, descrição, fornecedor) ou ação…" autocomplete="off"><kbd>Esc</kbd></div><div class="plist"></div><div class="pfoot"><span><kbd>↑</kbd> <kbd>↓</kbd> navegar</span><span><kbd>Enter</kbd> abrir</span><span><kbd>Esc</kbd> fechar</span></div></div>';
    document.body.appendChild(ovl);
    const inp = ovl.querySelector('input'); const list = ovl.querySelector('.plist'); let items = [], hl = 0;
    const close = () => ovl.remove();
    const render = () => {
      const q = U.norm(inp.value.trim()); items = [];
      const acts = UI.ACTIONS.filter(a => !a.hidden && (!q || U.norm(a.label + ' ' + (a.group || '') + ' ' + (a.key || '')).indexOf(q) >= 0));
      let prods = [];
      if (q.length >= 2) prods = SS.rowsAll.filter(r => U.norm(r.cod).indexOf(q) === 0 || U.norm(r.desc).indexOf(q) >= 0 || U.norm(r.fornNome).indexOf(q) >= 0).slice(0, 8);
      let h = '';
      if (prods.length) { h += '<h6>Produtos</h6>'; prods.forEach(r => { items.push({ prod: r.cod }); h += '<div class="pit" data-i="' + (items.length - 1) + '">' + UI.giroDot(r.giro) + '<div class="t"><b>' + esc(r.desc) + '</b><small>' + esc(r.cod) + ' · ' + esc(r.fornNome) + ' · sugestão ' + U.qty(r.sug) + ' ' + esc(r.um) + '</small></div>' + (r.chk ? '<span class="pill info">marcado</span>' : '') + '</div>'; }); }
      const grp = {}; acts.forEach(a => { (grp[a.group || 'Ações'] = grp[a.group || 'Ações'] || []).push(a); });
      Object.keys(grp).forEach(g => { h += '<h6>' + esc(g) + '</h6>'; grp[g].forEach(a => { items.push({ act: a.id }); const dis = a.needs && !SS.st.focus; h += '<div class="pit' + (dis ? ' faint' : '') + '" data-i="' + (items.length - 1) + '">' + UI.icon(a.icon || 'zap') + '<div class="t">' + esc(a.label) + (a.needs ? '<small>' + (SS.st.focus ? 'Produto: ' + esc(SS.row(SS.st.focus) ? SS.row(SS.st.focus).desc : '') : 'Selecione um produto primeiro') + '</small>' : '') + '</div>' + (a.key ? '<kbd>' + a.key + '</kbd>' : '') + '</div>'; }); });
      if (!items.length) h = '<div class="empty">Nada encontrado para “' + esc(inp.value) + '”.</div>';
      list.innerHTML = h; hl = Math.min(hl, items.length - 1); if (hl < 0) hl = 0; mark();
    };
    const mark = () => { U.$$('.pit', list).forEach(e => e.classList.toggle('hl', +e.dataset.i === hl)); const e = list.querySelector('.pit.hl'); if (e) e.scrollIntoView({ block: 'nearest' }); };
    const go = i => { const it = items[i]; if (!it) return; close(); if (it.prod) { if (UI.hooks.gotoProduct) UI.hooks.gotoProduct(it.prod); else SS.setFocus(it.prod); } else UI.run(it.act); };
    inp.addEventListener('input', () => { hl = 0; render(); });
    inp.addEventListener('keydown', e => { if (e.key === 'ArrowDown') { e.preventDefault(); hl = Math.min(items.length - 1, hl + 1); mark(); } else if (e.key === 'ArrowUp') { e.preventDefault(); hl = Math.max(0, hl - 1); mark(); } else if (e.key === 'Enter') { e.preventDefault(); go(hl); } else if (e.key === 'Escape') { e.preventDefault(); close(); } });
    list.addEventListener('click', e => { const p = e.target.closest('.pit'); if (p) go(+p.dataset.i); });
    ovl.addEventListener('mousedown', e => { if (e.target === ovl) close(); });
    render(); inp.focus();
  };

  // ================================================================ ações (Outras Ações + teclas + paleta)
  UI.ACTIONS = [
    { id: 'recalc', label: 'Atualizar análise', group: 'Análise', key: 'F5', icon: 'refresh' },
    { id: 'filtro', label: 'Filtro de produtos', group: 'Análise', icon: 'filter' },
    { id: 'filtroIA', label: 'Filtrar produtos descrevendo com suas palavras (IA)', group: 'Análise', icon: 'sparkles', ia: 1 },
    { id: 'filiais', label: 'Filiais da análise (multi-filial)', group: 'Análise', icon: 'branch' },
    { id: 'marcarTodos', label: 'Marcar todos os produtos com sugestão', group: 'Análise', icon: 'check' },
    { id: 'desmarcarTodos', label: 'Esvaziar carrinhos e lista de produção', group: 'Análise', icon: 'undo' },
    { id: 'pedidos', label: 'Pedidos em aberto (por fornecedor ou produto)', group: 'Compras', icon: 'truck' },
    { id: 'carrinhos', label: 'Carrinhos por fornecedor', group: 'Compras', icon: 'cart' },
    { id: 'docs', label: 'Pedidos gerados nesta sessão', group: 'Compras', icon: 'doc' },
    { id: 'producao', label: 'Produção: PAs a produzir e geração de OPs', group: 'Compras', icon: 'factory' },
    { id: 'eventos', label: 'Alertas de ruptura e exceções', group: 'Compras', icon: 'alert' },
    { id: 'solicPend', label: 'Solicitações de compra pendentes', group: 'Compras', icon: 'clipboard' },
    { id: 'opsPend', label: 'OPs em aberto', group: 'Compras', icon: 'factory' },
    { id: 'fornecedores', label: 'Fornecedores do produto', group: 'Produto', key: 'F4', icon: 'users', needs: 1 },
    { id: 'entradas', label: 'Documentos de entrada e formação de preço', group: 'Produto', key: 'F6', icon: 'inbox', needs: 1 },
    { id: 'rotulos', label: 'Rótulos do produto', group: 'Produto', key: 'F7', icon: 'tag', needs: 1 },
    { id: 'marcar', label: 'Marcar/desmarcar o produto para compra', group: 'Produto', key: 'Alt+X', icon: 'cart', needs: 1 },
    { id: 'qtdFil', label: 'Quantidades por filial', group: 'Produto', icon: 'grid', needs: 1 },
    { id: 'sequencia', label: 'Sequência de cálculo da sugestão', group: 'Produto', icon: 'formula', needs: 1 },
    { id: 'empenhos', label: 'Empenhos do produto', group: 'Produto', icon: 'lock', needs: 1 },
    { id: 'pedidosProd', label: 'Pedidos, solicitações e OPs do produto', group: 'Produto', icon: 'truck', needs: 1 },
    { id: 'saidas', label: 'Saídas (vendas e produção)', group: 'Produto', icon: 'out', needs: 1 },
    { id: 'kardex', label: 'Kardex do produto', group: 'Produto', icon: 'list', needs: 1 },
    { id: 'manut', label: 'Manutenção do produto', group: 'Produto', icon: 'edit', needs: 1 },
    { id: 'mrp', label: 'Remover produto do MRP', group: 'Produto', icon: 'ban', needs: 1 },
    { id: 'perfis', label: 'Perfis de cálculo', group: 'Configuração', icon: 'formula' },
    { id: 'parametros', label: 'Parâmetros internos', group: 'Configuração', key: 'F12', icon: 'sliders' },
    { id: 'colunas', label: 'Configurar colunas da grade', group: 'Configuração', icon: 'columns' },
    { id: 'layoutPed', label: 'Layout do relatório de pedido', group: 'Configuração', icon: 'doc' },
    { id: 'exportar', label: 'Exportar dados de produtos (planilha)', group: 'Dados', icon: 'download' },
    { id: 'impVinc', label: 'Importar vínculo produto x fornecedor', group: 'Dados', icon: 'upload' },
    { id: 'impInd', label: 'Importar índices dos produtos', group: 'Dados', icon: 'upload' },
    { id: 'notif', label: 'Central de notificações', group: 'Geral', icon: 'bell' },
    { id: 'salvar', label: 'Continuar mais tarde (salvar o processo)', group: 'Geral', icon: 'save' },
    { id: 'atalhos', label: 'Atalhos de teclado', group: 'Geral', key: '?', icon: 'keyboard' },
    { id: 'tema', label: 'Alternar tema claro/escuro', group: 'Geral', icon: 'moon' },
    { id: 'sobre', label: 'Sobre o SmartSupply', group: 'Geral', icon: 'info' },
    { id: 'assistente', label: 'Assistente de configuração', group: 'Administração', key: 'Alt+F11', icon: 'gear' },
    { id: 'cadNotif', label: 'Cadastro de notificações (mantenedor)', group: 'Administração', key: 'Ctrl+F11', icon: 'bell', hidden: true },
    { id: 'sair', label: 'Sair do SmartSupply', group: 'Geral', icon: 'logout' }
  ];
  UI.action = id => UI.ACTIONS.find(a => a.id === id);
  UI.run = function (id, cod) {
    const a = UI.action(id); if (!a) return;
    if (a.ia && !SS.cfg.IAFILTRO) { UI.toast('O filtro por IA não está habilitado nesta filial (parâmetro MV_X_PNC21).', 'warn'); return; }
    const c = cod || SS.st.focus;
    if (a.needs && !c) { UI.toast('Selecione um produto na lista primeiro.', 'warn'); return; }
    if (UI.overrides[id]) return UI.overrides[id](c);
    const D = global.SSD; if (D && D.run[id]) return D.run[id](c);
    UI.toast('Ação “' + esc(a.label) + '” indisponível.', 'warn');
  };
  UI.override = (id, fn) => { UI.overrides[id] = fn; };
  UI.menuOutrasAcoes = function (anchor) {
    const groups = {}; UI.ACTIONS.filter(a => !a.hidden && !(a.ia && !SS.cfg.IAFILTRO)).forEach(a => { (groups[a.group] = groups[a.group] || []).push(a); });
    const items = []; Object.keys(groups).forEach((g, i) => { if (i) items.push('-'); items.push({ h: g }); groups[g].forEach(a => items.push({ label: a.label, icon: a.icon, key: a.key, disabled: a.needs && !SS.st.focus, run: () => UI.run(a.id) })); });
    UI.menu(anchor, items, { alignRight: true });
  };

  // ================================================================ atalhos de teclado (mesmas teclas do painel atual)
  UI.keys = function () {
    document.addEventListener('keydown', e => {
      const tag = (e.target.tagName || '').toLowerCase(); const typing = tag === 'input' || tag === 'textarea' || tag === 'select' || e.target.isContentEditable;
      const k = e.key;
      if ((e.ctrlKey || e.metaKey) && k.toLowerCase() === 'k') { e.preventDefault(); UI.palette(); return; }
      if (k === 'F3') { e.preventDefault(); const g = e.target.closest && e.target.closest('.inp-f3'); const b = g && g.querySelector('[data-f3]'); if (b) b.click(); return; }
      if (k === 'Escape') { if (UI._menu) { UI.closeMenu(); return; } const m = UI.topModal(); if (m && !typing) { m.close(); e.preventDefault(); } return; }
      if ((e.ctrlKey || e.metaKey) && k.toLowerCase() === 'r') { e.preventDefault(); if (UI.hooks.ctrlR) UI.hooks.ctrlR(); return; }
      if (UI.topModal()) return;
      if (k === 'F4') { e.preventDefault(); UI.run('fornecedores'); }
      else if (k === 'F5') { e.preventDefault(); UI.run('recalc'); }
      else if (k === 'F6') { e.preventDefault(); UI.run('entradas'); }
      else if (k === 'F7') { e.preventDefault(); UI.run('rotulos'); }
      else if (k === 'F12' || ((e.ctrlKey || e.metaKey) && k === ',')) { e.preventDefault(); UI.run('parametros'); }
      else if (e.altKey && (k === 'x' || k === 'X' || e.code === 'KeyX')) { e.preventDefault(); UI.run('marcar'); }
      else if (e.altKey && k === 'F11') { e.preventDefault(); UI.run('assistente'); }
      else if (e.ctrlKey && k === 'F11') { e.preventDefault(); UI.run('cadNotif'); }
      else if (!typing && k === '?') { e.preventDefault(); UI.run('atalhos'); }
      else if (UI.hooks.key && !typing) UI.hooks.key(e);
    });
  };

  global.UI = UI;
})(window);
