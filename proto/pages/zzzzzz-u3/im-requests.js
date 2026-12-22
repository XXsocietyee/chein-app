/* u3 · 私信请求 (im-requests), new page id, parent im-list. One stranger at a time: a deck of cards (the next two peek
   out below). Card: 96 pt picture, name, what you share or the city, the one text message, 忽略 and 接受; ⋯ = 查看主页 /
   举报并拉黑. The card follows the finger and rotates up to 14°; past 90 pt or a fast flick it leaves with the finger's
   speed, otherwise it springs back; the deck moves up. 接受 opens nothing by itself (toast 可以和…聊天了 + 打开).
   More than five requests: 列表 switches to a plain list with the same two actions.
   State waiting / declined-silent = the sender's locked chat after the one request message (both look the same).
   Owner decision 33 + App Review 1.2: one text only, report and block always reachable. No endpoint yet. */
(function (P) {
  'use strict';
  if (!P || !P.pages) return;
  const esc = P.esc;
  const ID = 'im-requests';
  const S = `.screen[data-page="${ID}"]`;
  const ICON = {
    back: '<path d="M15 5l-7 7 7 7"/>',
    more: '<path d="M5 12h.01M12 12h.01M19 12h.01" stroke-width="3.2"/>',
    check: '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
    warn: '<path d="M12 4l9 16H3z"/><path d="M12 10v4.5M12 17.2v.3"/>',
    wifi: '<path d="M2.5 9a14 14 0 0 1 19 0M5.5 12.3a9.5 9.5 0 0 1 13 0M8.6 15.6a5 5 0 0 1 6.8 0"/><path d="M12 19h.01" stroke-width="3"/><path d="M4 4l16 16"/>',
  };
  const ic = (k, s) => `<svg class="u3-i" width="${s}" height="${s}" viewBox="0 0 24 24" aria-hidden="true">${ICON[k]}</svg>`;

  /* ---- sample requests (prototype only) ---- */
  const ALL = [
    { id: 'xu', n: '许言', cm: '你们都在外滩夜行俱乐部', q: '嗨，上次在老码头你帮我们拍的合照，可以发我一份吗？' },
    { id: 'chen', n: '陈默', cm: '你们都在外滩夜行俱乐部', q: '周五那场还有位置吗，我想带一个朋友。' },
    { id: 'fang', n: '方圆', cm: '杭州', q: '你好，看到你发的苏州河路线，想问问全程大概多久？' },
    { id: 'lu', n: '鹿鸣', cm: '上海', q: '你好！看到你在外滩夜行的打卡，想问下第三站怎么走？' },
    { id: 'sam', n: 'Sam', cm: '你们都在苏州河摄影社', q: '周末有人一起跑苏州河胶片计划吗？' },
    { id: 'he', n: '阿禾', cm: '你们都在周末小队', q: '上次组队我们差一点通关，下次还一起吗？' },
    { id: 'ning', n: '宁宁', cm: '苏州', q: '想问一下武康路那条线适合带小朋友吗？' },
  ];
  const seed = (state) => (state === 'one' ? ALL.slice(0, 1) : ['many', 'list'].includes(state) ? ALL.slice() : ['empty'].includes(state) ? [] : ALL.slice(0, 3));
  const LIST_AT = 5; // more than five → 列表
  const FLY = 90; // pt threshold
  let Q = []; let mode = 'deck'; let keep = false;

  const letter = (n) => (/^[A-Za-z]/.test(n) ? n[0].toUpperCase() : n.slice(0, 1));
  const ini = (n, s, l) => `<span class="u3-av u3-ini" aria-hidden="true" style="width:${s}px;height:${s}px;font-size:${Math.round(s * 0.395)}px">${esc(l || letter(n))}</span>`;
  const reduce = () => { const ph = document.getElementById('phone'); return (ph && ph.classList.contains('reduce-motion')) || (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches); };
  const hap = (k) => { if (P.haptic) P.haptic(k); };

  const card = (r, k, off) => `<article class="u3-card" style="--k:${k}" data-u3r-card="${esc(r.id)}" aria-label="${esc(r.n)}的私信请求"${k ? ' aria-hidden="true"' : ''}>
      <button class="u3-c sm mo" data-u3r-more="${esc(r.id)}" aria-label="更多"${k ? ' tabindex="-1"' : ''}>${ic('more', 17)}</button>
      ${ini(r.n, 96)}<h4>${esc(r.n)}</h4><div class="cm">${esc(r.cm)}</div><div class="q">${esc(r.q)}</div>
      <div class="bt"><button class="gbtn" data-u3r-no="${esc(r.id)}"${k ? ' tabindex="-1"' : ''}${off ? ' disabled' : ''}>忽略</button><button class="wbtn" data-u3r-yes="${esc(r.id)}"${k ? ' tabindex="-1"' : ''}${off ? ' disabled' : ''}>接受</button></div></article>`;
  const deckInner = (off) => `<div class="u3-done" aria-hidden="${Q.length ? 'true' : 'false'}">${ic('check', 34)}<span>都处理完了</span></div>` + Q.slice(0, 3).map((r, k) => card(r, k, off)).reverse().join('');
  const listRow = (r) => `<div class="u3-lr" data-u3r-row="${esc(r.id)}"><button class="u3-lr-main" data-u3r-more="${esc(r.id)}" aria-label="${esc(r.n)}，${esc(r.q)}">${ini(r.n, 44)}<span class="tx"><b>${esc(r.n)}</b><small>${esc(r.q)}</small></span></button><button class="u3-act g" data-u3r-no="${esc(r.id)}">忽略</button><button class="u3-act" data-u3r-yes="${esc(r.id)}">接受</button></div>`;
  const listInner = () => (Q.length ? Q.map(listRow).join('') : `<div class="u3-done static">${ic('check', 34)}<span>都处理完了</span></div>`);
  const barRight = () => (Q.length > LIST_AT || mode === 'list' ? `<button class="u3-pillbtn" data-u3r-mode aria-pressed="${mode === 'list'}">${mode === 'list' ? '卡片' : '列表'}</button>` : '<span style="width:44px"></span>');
  const foot = () => `<div class="u3-foot"><p>接受之前，对方不知道你看过</p><button class="u3-act g" data-u3r-privacy>谁可以私信我</button></div>`;

  function requestsHtml(state) {
    const bar = `<div class="u3-bar"><button class="u3-c" data-back aria-label="返回">${ic('back', 18)}</button><b role="heading" aria-level="1">私信请求</b><span data-u3r-right>${barRight()}</span></div>`;
    if (state === 'loading') return bar + `<div class="u3-deck" aria-busy="true"><article class="u3-card u3-sk" style="--k:0" aria-hidden="true"><i class="u3-av" style="width:96px;height:96px"></i><em style="width:80px;height:18px;margin-top:16px"></em><em style="width:150px"></em><em class="q"></em><div class="bt"><em class="b"></em><em class="b"></em></div></article><article class="u3-card u3-sk" style="--k:1" aria-hidden="true"></article><article class="u3-card u3-sk" style="--k:2" aria-hidden="true"></article></div><span class="u3-sr" role="status">正在加载</span>` + foot();
    if (state === 'error') return bar + `<div class="u3-deck"><div class="u3-done" role="alert">${ic('warn', 32)}<span>请求没能加载</span><button class="u3-act" data-u3r-retry>重试</button></div></div>` + foot();
    const off = state === 'offline';
    const top = off ? `<div class="u3-off" role="status">${ic('wifi', 16)}没有网络连接<button class="u3-act g sm" data-u3r-retry>重试</button></div>` : '';
    const body = mode === 'list' ? `<div class="u3-list" data-u3r-list>${listInner()}</div>` : `<div class="u3-deck" data-u3r-deck>${deckInner(off)}</div>`;
    return bar + top + body + foot();
  }

  function waitingHtml(params) {
    const n = params.name || '林夕'; const city = params.city || '上海';
    const text = params.text || '你好，我也常走武康路那条线，想约你周末一起'; const time = params.time || '21:10';
    return `<div class="u3-wt">
      <div class="u3-wt-who">${ini(n, 92, params.l || (params.name ? '' : '夕'))}<b>${esc(n)}</b><small>${esc(city)}</small></div>
      <div class="u3-ms"><div class="u3-tm">今天 ${esc(time)}</div><div class="u3-m me t"><div class="u3-b">${esc(text)}<time>${esc(time)}${ic('check', 11)}</time></div></div><div class="u3-tm s">对方接受后可以继续聊</div></div>
      <div class="u3-ch"><button class="u3-c lg" data-back aria-label="返回">${ic('back', 22)}</button><div class="u3-pill"><b>${esc(n)}</b></div><button class="u3-c lg" data-u3r-wmore aria-label="更多">${ic('more', 22)}</button></div>
      <div class="u3-comp"><div class="u3-sf" role="textbox" aria-readonly="true" aria-disabled="true" aria-label="等待${esc(n)}接受">等待${esc(n)}接受</div></div>
    </div>`;
  }

  /* ---- actions ---- */
  function scr() { const s = [...document.querySelectorAll(`#stack > ${S}:not(.leave)`)]; return s[s.length - 1]; }
  function toastOpen(r) {
    const el = scr(); if (!el) return;
    el.querySelectorAll('.u3-toast').forEach((t) => t.remove());
    const t = document.createElement('div'); t.className = 'u3-toast'; t.setAttribute('role', 'status');
    t.innerHTML = `<span>可以和${esc(r.n)}聊天了</span><button>打开</button>`;
    el.appendChild(t); requestAnimationFrame(() => t.classList.add('on'));
    t.querySelector('button').addEventListener('click', () => P.nav.push('im-chat', { id: r.id, name: r.n }));
    setTimeout(() => { t.classList.remove('on'); setTimeout(() => t.remove(), 400); }, 4000);
  }
  function refreshChrome() {
    const el = scr(); if (!el) return;
    const right = el.querySelector('[data-u3r-right]'); if (right) right.innerHTML = barRight();
    const done = el.querySelector('[data-u3r-deck] .u3-done'); if (done) done.setAttribute('aria-hidden', Q.length ? 'true' : 'false');
    if (mode === 'list') { const l = el.querySelector('[data-u3r-list]'); if (l && !Q.length) l.innerHTML = listInner(); }
  }
  // after the top card left: the deck moves up one step, a new card fades in at the back
  function advance(deck) {
    const left = [...deck.querySelectorAll('.u3-card:not(.gone)')];
    left.forEach((c) => {
      const k = Math.max(0, (+c.style.getPropertyValue('--k')) - 1); c.style.setProperty('--k', k);
      if (!k) { c.removeAttribute('aria-hidden'); c.querySelectorAll('[tabindex]').forEach((b) => b.removeAttribute('tabindex')); }
    });
    const next = Q[2];
    if (next && !deck.querySelector(`[data-u3r-card="${next.id}"]`)) {
      const w = document.createElement('div'); w.innerHTML = card(next, 2, false); const c = w.firstElementChild;
      c.classList.add('u3-new'); const done = deck.querySelector('.u3-done'); done.after(c);
      requestAnimationFrame(() => requestAnimationFrame(() => c.classList.remove('u3-new')));
    }
  }
  function decide(id, yes, how) {
    const i = Q.findIndex((r) => r.id === id); if (i < 0) return;
    const r = Q[i]; Q.splice(i, 1);
    const el = scr();
    const deck = el && el.querySelector('[data-u3r-deck]');
    const row = el && el.querySelector(`[data-u3r-row="${id}"]`);
    if (deck) {
      const c = deck.querySelector(`[data-u3r-card="${id}"]`);
      if (c && !c.classList.contains('gone')) fly(c, yes ? 1 : -1, how && typeof how === 'object' ? how : null);
      advance(deck);
    } else if (row) { row.classList.add('gone'); setTimeout(() => row.remove(), reduce() ? 200 : 320); }
    refreshChrome();
    if (yes) { hap('success'); toastOpen(r); }
    else if (typeof how !== 'string') {
      // 忽略 removes the request without telling the sender; 4 s to take it back
      if (P.undoToast) P.undoToast('已忽略', () => { Q.splice(Math.min(i, Q.length), 0, r); keep = true; P.nav.setState(P.nav.stack().slice(-1)[0].state); });
    }
  }
  // the card leaves with the finger's speed (v px/ms); buttons throw it at a standard speed
  function fly(c, dir, g) {
    c.classList.add('gone'); c.setAttribute('aria-hidden', 'true');
    c.style.transition = 'none';
    const x0 = g ? g.x : 0; const y0 = g ? g.y : 0; const v = g && Math.abs(g.v) > 0.4 ? Math.abs(g.v) : 1.6;
    if (reduce()) { c.style.transition = 'opacity .22s ease'; c.style.opacity = '0'; setTimeout(() => c.remove(), 260); return; }
    const dist = Math.max(80, 460 - Math.abs(x0)); const dur = Math.max(160, Math.min(420, dist / v)) || 300;
    c.animate([
      { transform: `translate(${x0}px,${y0}px) rotate(${rot(x0)}deg)`, opacity: 1 },
      { transform: `translate(${dir * 460}px,${y0 + (g ? g.vy * dur * 0.5 : 24)}px) rotate(${dir * 14}deg)`, opacity: 0.2 },
    ], { duration: dur, easing: 'cubic-bezier(.2,.6,.35,1)', fill: 'forwards' }).onfinish = () => c.remove();
  }
  const rot = (dx) => Math.max(-14, Math.min(14, dx / 150 * 14));

  function more(id) {
    const r = Q.find((x) => x.id === id) || ALL.find((x) => x.id === id); if (!r) return;
    P.openActionSheet({ title: r.n, items: [{ t: '查看主页', u3act: 'profile', u3arg: id }, { t: '举报并拉黑', destructive: true, u3act: 'block', u3arg: id }] });
  }
  function block(id) {
    const r = Q.find((x) => x.id === id); if (!r) return;
    setTimeout(() => P.openDialog({ title: `举报并拉黑${r.n}？`, msg: '对方不会收到通知，也不能再给你发消息。', ok: '举报并拉黑', danger: true, then: { u3act: 'blockGo', u3arg: id } }), 300);
  }
  // own actions run before the shared report interception (window capture precedes document capture)
  window.addEventListener('click', (e) => {
    const b = e.target.closest && e.target.closest('[data-u3act]'); if (!b) return;
    const ph = document.getElementById('phone'); if (!ph || !ph.contains(b)) return;
    e.stopImmediatePropagation(); e.preventDefault();
    const a = b.dataset.u3act; let arg = b.dataset.u3arg; try { arg = JSON.parse(arg); } catch (_) { /* plain */ }
    P.closeOverlays();
    if (a === 'profile') setTimeout(() => P.nav.push('friend-profile', { id: arg }), 250);
    else if (a === 'block') block(arg);
    else if (a === 'blockGo') { decide(arg, false, 'block'); hap('warning'); P.toast('已举报并拉黑'); }
    else if (a === 'withdraw') setTimeout(() => P.openDialog({ title: '撤回请求？', msg: '对方将看不到这条消息。', ok: '撤回', danger: true, then: { u3act: 'withdrawGo', u3arg: arg } }), 300);
    else if (a === 'withdrawGo') { P.nav.pop(); setTimeout(() => P.toast('已撤回请求'), 300); }
    else if (a === 'wblock') setTimeout(() => P.openDialog({ title: `拉黑${arg}？`, msg: '拉黑后，对方将无法给你发消息，也看不到你的动态。', ok: '拉黑', danger: true, then: { u3act: 'wblockGo', u3arg: arg } }), 300);
    else if (a === 'wblockGo') { hap('warning'); P.nav.pop(); setTimeout(() => P.toast('已拉黑'), 300); }
  }, true);

  /* ---- drag: follow the finger, rotate ≤ 14°, threshold 90 pt or a fast flick; otherwise spring back (.45, .8) ---- */
  function bindDrag(deck, off) {
    let g = null;
    deck.addEventListener('pointerdown', (e) => {
      if (off) return;
      const c = e.target.closest('.u3-card'); if (!c || c.classList.contains('gone') || +c.style.getPropertyValue('--k') !== 0) return;
      if (e.target.closest('button')) return;
      if (c._spring) c._spring.stop();
      const now = performance.now();
      g = { c, id: c.dataset.u3rCard, sx: e.clientX - (c._x || 0), sy: e.clientY - (c._y || 0), x: c._x || 0, y: c._y || 0, v: 0, vy: 0, t: now, past: false, moved: false };
      c.setPointerCapture(e.pointerId); c.classList.add('drag');
    });
    deck.addEventListener('pointermove', (e) => {
      if (!g) return;
      const z = (document.getElementById('phone').getBoundingClientRect().width / document.getElementById('phone').offsetWidth) || 1;
      const now = performance.now(); const x = (e.clientX - g.sx) / z; const y = ((e.clientY - g.sy) / z) * 0.35; const dt = Math.max(1, now - g.t);
      g.v = 0.75 * ((x - g.x) / dt) + 0.25 * g.v; g.vy = 0.75 * ((y - g.y) / dt) + 0.25 * g.vy; g.x = x; g.y = y; g.t = now;
      if (Math.abs(x) > 4) g.moved = true;
      g.c._x = x; g.c._y = y;
      g.c.style.transform = `translate(${x}px,${y}px) rotate(${rot(x)}deg)`;
      const past = Math.abs(x) > FLY; if (past !== g.past) { g.past = past; if (past) hap('light'); }
    });
    const end = () => {
      if (!g) return; const d = g; g = null; d.c.classList.remove('drag');
      if (performance.now() - d.t > 90) d.v = 0; // finger rested before lifting: no flick
      const flick = Math.abs(d.v) > 0.6 && Math.abs(d.x) > 16;
      if (Math.abs(d.x) > FLY || flick) { const dir = Math.sign(flick ? d.v : d.x); d.c._x = 0; decide(d.id, dir > 0, { x: d.x, y: d.y, v: d.v, vy: d.vy }); return; }
      // spring back from where it is, keeping the finger's speed
      const c = d.c; const y0 = d.y;
      c._spring = P.spring({ from: d.x, to: 0, v0: d.v * 1000, response: 0.45, damping: 0.8, onUpdate: (x) => { const p = d.x ? x / d.x : 0; c._x = x; c._y = y0 * p; c.style.transform = `translate(${x}px,${y0 * p}px) rotate(${rot(x)}deg)`; }, onDone: () => { c._x = 0; c._y = 0; c.style.transform = ''; } });
      if (reduce()) { c._x = 0; c._y = 0; c.style.transform = ''; }
    };
    deck.addEventListener('pointerup', end); deck.addEventListener('pointercancel', end);
  }

  function bind(root, ctx) {
    const el = root.closest ? (root.closest('.screen') || root) : root;
    const state = ctx.state;
    if (state === 'waiting' || state === 'declined-silent') {
      const n = (ctx.params && ctx.params.name) || '林夕';
      el.querySelector('[data-u3r-wmore]').addEventListener('click', () => P.openActionSheet({ title: n, items: [{ t: '撤回请求', u3act: 'withdraw', u3arg: n }, { t: '拉黑', destructive: true, u3act: 'wblock', u3arg: n }] }));
      return;
    }
    const off = state === 'offline';
    el.addEventListener('click', (e) => {
      const t = e.target.closest('button'); if (!t || !el.contains(t)) return;
      if (t.dataset.u3rYes) decide(t.dataset.u3rYes, true);
      else if (t.dataset.u3rNo) decide(t.dataset.u3rNo, false);
      else if (t.dataset.u3rMore) more(t.dataset.u3rMore);
      else if ('u3rMode' in t.dataset) { mode = mode === 'list' ? 'deck' : 'list'; hap('selection'); keep = true; P.nav.setState(['many', 'list'].includes(state) ? (mode === 'list' ? 'list' : 'many') : state); }
      else if ('u3rPrivacy' in t.dataset) P.nav.push('social-privacy');
      else if ('u3rRetry' in t.dataset) P.nav.setState('normal');
    });
    const deck = el.querySelector('[data-u3r-deck]');
    if (deck) {
      bindDrag(deck, off);
      // VoiceOver / keyboard: the card's own actions, never only swiping
      deck.addEventListener('keydown', (e) => { const c = e.target.closest('.u3-card'); if (!c || off) return; if (e.key === 'ArrowRight') decide(c.dataset.u3rCard, true); if (e.key === 'ArrowLeft') decide(c.dataset.u3rCard, false); });
    }
  }

  P.page({
    id: ID, title: '私信请求', area: (P.pages['im-list'] && P.pages['im-list'].area) || '频道与消息', route: null,
    states: ['normal', 'one', 'many', 'list', 'empty', 'loading', 'error', 'offline', 'waiting', 'declined-silent'],
    nav: false, large: false,
    render: ({ state, params }) => {
      if (state === 'waiting' || state === 'declined-silent') return waitingHtml(params || {});
      // a state picked from the review panel starts that sample again; a mode switch or an undo keeps what is left
      if (!keep) { Q = seed(state); mode = state === 'list' ? 'list' : 'deck'; }
      keep = false;
      return requestsHtml(state);
    },
    bind,
  });
  P.parents = P.parents || {};
  if (!Object.prototype.hasOwnProperty.call(P.parents, ID)) P.parents[ID] = 'im-list';

  P.stateNames = P.stateNames || {};
  Object.entries({ one: '只有一条', many: '超过五条', list: '列表', waiting: '等待对方接受', 'declined-silent': '已被忽略（同等待）' })
    .forEach(([k, v]) => { if (!P.stateNames[k]) P.stateNames[k] = v; });
  const EN = window.__EN = window.__EN || {};
  Object.entries({ 私信请求: 'Message requests', 忽略: 'Ignore', 接受: 'Accept', 都处理完了: 'All caught up', '接受之前，对方不知道你看过': "They won't know you've seen it until you accept", 谁可以私信我: 'Who can message me', 列表: 'List', 卡片: 'Cards', 查看主页: 'View profile', 举报并拉黑: 'Report and block', 你们都在外滩夜行俱乐部: "You're both in Bund Night Walk Club", 对方接受后可以继续聊: 'You can keep chatting once they accept', 撤回请求: 'Withdraw request', 拉黑: 'Block', 打开: 'Open', 请求没能加载: "Couldn't load requests", 没有网络连接: 'No internet connection', 已忽略: 'Ignored', 已举报并拉黑: 'Reported and blocked', 已撤回请求: 'Request withdrawn' })
    .forEach(([k, v]) => { if (!EN[k]) EN[k] = v; });

  const css = `
#stack > ${S}{background:#000!important;color:#fff}
${S} > .amb{display:none}
${S} .u3-i{stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
${S} [hidden]{display:none!important}
${S} .ent-link{text-decoration:none;color:inherit}
${S} .u3-sr{position:absolute;width:1px;height:1px;overflow:hidden;clip:rect(0 0 0 0)}
${S} .u3-av{border-radius:50%;object-fit:cover;flex:0 0 auto;display:block}
${S} .u3-ini{background:#2c2c2e;color:#fff;font-weight:600;display:flex;align-items:center;justify-content:center}
${S} .u3-c{all:unset;box-sizing:border-box;cursor:pointer;width:44px;height:44px;display:flex;align-items:center;justify-content:center;color:#fff;position:relative;flex:0 0 auto}
${S} .u3-c::before{content:"";position:absolute;inset:4px;border-radius:50%;background:rgba(44,44,46,.72);-webkit-backdrop-filter:blur(18px);backdrop-filter:blur(18px);box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14);z-index:-1}
${S} .u3-c.sm::before{inset:5px}
${S} .u3-c.lg::before{inset:0}
${S} .u3-c:active{transform:scale(.94)}
${S} .u3-bar{display:flex;align-items:center;justify-content:space-between;padding:56px 12px 0;gap:10px;position:relative;z-index:4}
${S} .u3-bar b{font-size:17px;font-weight:600}
${S} .u3-bar [data-u3r-right]{min-width:44px;display:flex;justify-content:flex-end}
${S} .u3-pillbtn{all:unset;cursor:pointer;height:32px;padding:0 14px;border-radius:16px;background:#2c2c2e;font-size:13.5px;font-weight:600;display:flex;align-items:center;margin:6px 4px}
${S} .u3-act{all:unset;box-sizing:border-box;cursor:pointer;height:32px;border-radius:16px;padding:0 14px;font-size:13.5px;font-weight:600;background:#fff;color:#000;display:inline-flex;align-items:center;flex:0 0 auto;position:relative}
${S} .u3-act::after{content:"";position:absolute;inset:-6px -2px}
${S} .u3-act.g{background:#2c2c2e;color:#fff}
${S} .u3-act:active{transform:scale(.96)}
${S} .u3-deck{position:relative;height:480px;margin:18px 20px 0;touch-action:pan-y}
${S} .u3-card{position:absolute;inset:0;background:#1c1c1e;border-radius:32px;padding:26px 20px 20px;display:flex;flex-direction:column;align-items:center;text-align:center;transition:transform .45s cubic-bezier(.2,.85,.2,1),filter .45s,opacity .35s;filter:brightness(calc(1 - var(--k)*.22));box-shadow:inset 0 0 0 .5px rgba(255,255,255,.12),0 20px 40px rgba(0,0,0,.5);transform:translateY(calc(var(--k)*13px)) scale(calc(1 - var(--k)*.06));z-index:calc(9 - var(--k));transform-origin:50% 100%;user-select:none;-webkit-user-select:none;touch-action:pan-y;cursor:grab}
${S} .u3-card.drag{transition:none;cursor:grabbing}
${S} .u3-card.u3-new{opacity:0}
${S} .u3-card .mo{position:absolute;right:11px;top:11px}
${S} .u3-card h4{font-size:22px;font-weight:700;margin:14px 0 0;padding:0;line-height:1.3;letter-spacing:0}
${S} .u3-card .cm{font-size:13.5px;color:#aeaeb2;margin:3px 0 0;padding:0;line-height:1.4}
${S} .u3-card .q{margin-top:22px;background:#2c2c2e;border-radius:20px;padding:12px 16px;font-size:16px;line-height:1.45;text-align:left;align-self:stretch}
${S} .u3-card .bt{margin-top:auto;display:grid;grid-template-columns:1fr 1fr;gap:10px;width:100%}
${S} .u3-card .wbtn,${S} .u3-card .gbtn{all:unset;box-sizing:border-box;cursor:pointer;height:52px;border-radius:26px;font-weight:600;font-size:16px;display:flex;align-items:center;justify-content:center}
${S} .u3-card .wbtn{background:#fff;color:#000}${S} .u3-card .gbtn{background:#2c2c2e;color:#fff}
${S} .u3-card button:disabled{opacity:.4;cursor:default}
${S} .u3-card button:not(:disabled):active{transform:scale(.97)}
${S} .u3-card.u3-sk{cursor:default}
${S} .u3-sk i,${S} .u3-sk em{display:block;background:#2c2c2e;border-radius:7px}
${S} .u3-sk i.u3-av{border-radius:50%}
${S} .u3-sk em{height:12px;margin-top:10px}
${S} .u3-sk em.q{align-self:stretch;height:70px;border-radius:20px;margin-top:22px}
${S} .u3-sk .bt em.b{height:52px;border-radius:26px;margin:0}
${S} .u3-done{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;color:#8e8e93;font-size:15px;gap:10px}
${S} .u3-done.static{position:static;padding:120px 0 60px}
${S} .u3-done .u3-act{margin-top:6px}
${S} .u3-foot{text-align:center;padding-top:44px}
${S} .u3-foot p{color:#8e8e93;font-size:13.5px;padding:0 20px}
${S} .u3-foot .u3-act{margin-top:12px}
${S} .u3-off{display:flex;align-items:center;gap:8px;margin:12px 20px 0;padding:6px 6px 6px 14px;border-radius:20px;background:#1c1c1e;color:#8e8e93;font-size:13.5px}
${S} .u3-off .u3-act{margin-left:auto;height:30px}
${S} .u3-list{margin-top:10px}
${S} .u3-lr{display:flex;align-items:center;gap:8px;padding:8px 18px 8px 0;transition:opacity .3s,transform .3s}
${S} .u3-lr.gone{opacity:0;transform:translateX(30px)}
.reduce-motion ${S} .u3-lr.gone{transform:none}
${S} .u3-lr-main{all:unset;box-sizing:border-box;cursor:pointer;flex:1;min-width:0;display:flex;align-items:center;gap:12px;padding:4px 0 4px 18px}
${S} .u3-lr .tx{flex:1;min-width:0}${S} .u3-lr b{display:block;font-size:16px;font-weight:600}
${S} .u3-lr small{display:block;color:#8e8e93;font-size:14px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
${S} .u3-toast{position:absolute;left:16px;right:16px;bottom:34px;z-index:20;display:flex;align-items:center;gap:10px;padding:8px 8px 8px 18px;border-radius:24px;background:rgba(44,44,46,.92);-webkit-backdrop-filter:blur(20px);backdrop-filter:blur(20px);box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14),0 10px 30px rgba(0,0,0,.4);font-size:15px;transform:translateY(140%);opacity:0;transition:transform .5s cubic-bezier(.2,1.1,.3,1),opacity .3s}
${S} .u3-toast.on{transform:none;opacity:1}
${S} .u3-toast span{flex:1}
${S} .u3-toast button{all:unset;cursor:pointer;height:32px;padding:0 16px;border-radius:16px;background:#fff;color:#000;font-weight:600;font-size:14px;display:flex;align-items:center}
.reduce-motion ${S} .u3-toast{transform:none;transition:opacity .25s}
@media (prefers-reduced-motion:reduce){${S} .u3-toast{transform:none;transition:opacity .25s}${S} .u3-card{transition:filter .3s,opacity .3s}}
.reduce-motion ${S} .u3-card{transition:filter .3s,opacity .3s}
/* sender side: the locked chat */
${S} .u3-wt{position:absolute;inset:0;overflow:hidden}
${S} .u3-wt-who{display:flex;flex-direction:column;align-items:center;padding-top:186px}
${S} .u3-wt-who b{font-size:22px;font-weight:700;margin-top:14px}
${S} .u3-wt-who small{color:#8e8e93;font-size:14px}
${S} .u3-ms{padding:60px 12px 96px;display:flex;flex-direction:column;gap:3px}
${S} .u3-m{display:flex;gap:8px;align-items:flex-end;max-width:86%}
${S} .u3-m.me{align-self:flex-end;flex-direction:row-reverse}
${S} .u3-b{background:#fff;color:#000;border-radius:18px;border-bottom-right-radius:6px;padding:7px 12px 8px;font-size:15.5px;line-height:1.35;min-width:0}
${S} .u3-b time{font-size:10.5px;color:#6c6c70;margin-left:8px;float:right;margin-top:6px;display:inline-flex;gap:3px;align-items:center}
${S} .u3-tm{align-self:center;color:#8e8e93;font-size:12px;padding:12px 0 8px}
${S} .u3-tm.s{padding-top:18px}
${S} .u3-ch{position:absolute;left:0;right:0;top:0;padding:56px 14px 26px;display:flex;align-items:center;justify-content:space-between;z-index:7;background:linear-gradient(180deg,#000 80%,rgba(0,0,0,0))}
${S} .u3-pill{height:44px;border-radius:22px;padding:0 20px;background:rgba(44,44,46,.78);-webkit-backdrop-filter:blur(20px);backdrop-filter:blur(20px);display:flex;align-items:center;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14)}
${S} .u3-pill b{font-size:15px;font-weight:600}
${S} .u3-comp{position:absolute;left:12px;right:12px;bottom:30px;display:flex;z-index:8}
${S} .u3-sf{flex:1;height:44px;border-radius:22px;background:rgba(44,44,46,.78);-webkit-backdrop-filter:blur(20px);backdrop-filter:blur(20px);display:flex;align-items:center;justify-content:center;color:#636366;font-size:16px;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14)}
`;
  const st = document.createElement('style'); st.dataset.u3 = ID; st.textContent = css; document.head.appendChild(st);
})(window.Proto);
