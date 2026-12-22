/* quest-cert (ui2-1222, spec handoff/ui2-1222/r3-phones.html #ct): 通关凭证, the ticket stub a player keeps after finishing a story.
   1 after the finish: cover on the upper half, three numbers on the lower half (chapters finished, puzzles solved together, choices
     made at a fork). Hold 0.8 s to keep it: the ticket tears along the dotted line. Letting go early springs back. Holding is the
     consent to save these three numbers and the time. With Reduce Motion the hold becomes a normal button with the same confirmation.
   2 the stubs: newest first, tap one to pull it out, tap again to push it back. 给人看 opens 3. The bin asks once, then deletes.
     Pages of 20, 看更早的 loads the page before the last id (no doubles).
   3 show it: a link that expires after 24 hours. Others see the three numbers and nothing else: no name, title, date or place.
     收回链接 kills it at once; opening a new one also kills the old one. The token lives only in this visit (shown once):
     a link opened in an earlier visit can be revoked or replaced, not copied again.
   Never write that somebody was at a place: the certificate does not prove that.
   Covers: proto/games/world/assets/xmas/img/sh-*.jpg (read by path only); the spec's rockbund cover is not on this branch. */
(function (P) {
  'use strict';
  const esc = P.esc || ((s) => String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c])));
  const IMG = (n) => `games/world/assets/xmas/img/${n}.jpg`;
  const PATHS = {
    back: 'M15 5l-7 7 7 7', x: 'M6 6l12 12M18 6L6 18',
    bin: 'M5 7h14M10 7V4.500h4V7M7 7l.8 12.500h8.400L17 7M10.500 10.500v5.500M13.500 10.500v5.500',
    copy: 'M15.500 8.500V7a2.500 2.500 0 00-2.500-2.500H7A2.500 2.500 0 004.500 7v6A2.500 2.500 0 007 15.500h1.500',
    link: 'M10 14a4 4 0 005.700 0l3-3A4 4 0 0013 5.300l-1 1M14 10a4 4 0 00-5.700 0l-3 3A4 4 0 0011 18.700l1-1',
  };
  const ic = (n) => `<svg class="qc-i" viewBox="0 0 24 24" aria-hidden="true">${n === 'copy' ? '<rect x="8.500" y="8.500" width="11" height="11" rx="3"/>' : ''}<path d="${PATHS[n]}"/></svg>`;
  const RM = () => !!document.querySelector('#phone.reduce-motion') || (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches);
  const DAY = 864e5, HOUR = 36e5, PAGE = 20, LIFE = 24 * HOUR;

  /* ---------- rules (the native page has the same rules with unit tests) ---------- */
  const COVERS = [['sh-lapie', 'center'], ['sh-bulgari', 'center'], ['sh-moneyshops', '30% center'], ['sh-xintiandi', 'center'], ['sh-xtd-market', 'center']];
  const TITLES = ['老楼散步', '雾港来信', '旧城钟表铺', '夜航小站', '弄堂里的灯', '江边的信', '最后一班渡轮', '钟楼下', '雨天的书店', '屋顶花园'];
  const clamp = (n, lo, hi) => Math.max(lo, Math.min(hi, n | 0));
  // the engine's limits: stages 1-128, partners >= 0, decisions 0-4
  const card = (id, title, cv, stages, partners, decisions, savedAt) => ({ id, title, cover: IMG(COVERS[cv % COVERS.length][0]), pos: COVERS[cv % COVERS.length][1],
    stages: clamp(stages, 1, 128), partners: Math.max(0, partners | 0), decisions: clamp(decisions, 0, 4), savedAt });
  const newestFirst = (a, b) => b.savedAt - a.savedAt || (a.id < b.id ? 1 : -1);
  const dayLabel = (t, now) => { const d = new Date(t), n = new Date(now); if (d.toDateString() === n.toDateString()) return '今天收下'; return `${d.getMonth() + 1}月${d.getDate()}日`; };
  const hoursLeft = (l, now) => Math.max(0, Math.ceil((l.expiresAt - now) / HOUR));
  const linkState = (l, now) => (!l ? 'none' : l.revoked ? 'revoked' : l.expiresAt <= now ? 'expired' : 'open');
  // what other people see: the three numbers and nothing else
  const shared = (c) => ({ stages: c.stages, partners: c.partners, decisions: c.decisions });
  const token = () => Array.from({ length: 22 }, () => 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789'[Math.floor(Math.random() * 56)]).join('');

  /* ---------- one model per state ---------- */
  function seed(state) {
    const now = Date.now();
    const FIN = { id: 'run-1222', title: '老楼散步', cover: IMG('sh-lapie'), pos: 'center', stages: 4, partners: 2, decisions: 1 };
    let all = [
      card('c4', '雾港来信', 1, 12, 3, 2, now - 1 * DAY - 2 * HOUR),
      card('c3', '旧城钟表铺', 2, 8, 2, 1, now - 4 * DAY),
      card('c2', '夜航小站', 3, 6, 1, 0, now - 13 * DAY),
    ];
    if (state === 'many') { all = []; for (let i = 0; i < 26; i++) all.push(card('m' + (100 + i), TITLES[i % TITLES.length] + (i >= TITLES.length ? ' ' + (Math.floor(i / TITLES.length) + 1) : ''), i, 3 + (i * 5) % 14, i % 4, i % 5, now - (i + 1) * DAY - i * HOUR)); }
    const kept = card('c5', '老楼散步', 0, 4, 2, 1, now - 3 * HOUR);
    if (['stubs', 'pulled', 'delete', 'link-open', 'link-new', 'link-revoked', 'link-expired', 'no-link', 'already-kept'].includes(state)) all.unshift(kept);
    if (state === 'empty') all = [];
    all.sort(newestFirst);
    const s = { view: 'finish', now, fin: FIN, keep: 'can', all, shown: Math.min(PAGE, all.length), cur: -1, ask: null, links: {}, showId: null, copied: false };
    if (['stubs', 'pulled', 'delete', 'empty', 'many'].includes(state)) s.view = 'stubs';
    if (state === 'pulled' || state === 'delete') s.cur = 0;
    if (state === 'delete') s.ask = all[0].id;
    if (state === 'many') s.cur = -1;
    if (state === 'holding') s.keep = 'holding';
    if (state === 'kept') { s.keep = 'kept'; s.all.unshift(card('c5', FIN.title, 0, FIN.stages, FIN.partners, FIN.decisions, now)); s.shown++; }
    if (state === 'already-kept') s.keep = 'already';
    if (state.startsWith('link-') || state === 'no-link') { s.view = 'show'; s.showId = kept.id; }
    if (state === 'link-open') s.links[kept.id] = { version: 2, expiresAt: now + 18 * HOUR - 20 * 60e3, revoked: false, token: null };
    if (state === 'link-new') s.links[kept.id] = { version: 3, expiresAt: now + LIFE, revoked: false, token: token() };
    if (state === 'link-revoked') s.links[kept.id] = { version: 2, expiresAt: now + 10 * HOUR, revoked: true, token: null };
    if (state === 'link-expired') s.links[kept.id] = { version: 1, expiresAt: now - 2 * HOUR, revoked: false, token: null };
    return s;
  }

  /* ---------- views ---------- */
  const N3 = (c) => `<div class="qc-n3"><div><b>${c.stages}</b><small>章走完</small></div><div><b>${c.partners}</b><small>题一起解开</small></div><div><b>${c.decisions}</b><small>个岔路口</small></div></div>`;
  const backBtn = (label, act) => `<button type="button" class="qc-xb qc-tl" ${act ? `data-qc="${act}"` : 'data-back'} aria-label="${label}">${ic(act === 'close' || label.includes('关闭') ? 'x' : 'back')}</button>`;

  function finish(s) {
    const f = s.fin, got = s.keep === 'kept' || s.keep === 'already', rm = RM();
    const line = s.keep === 'kept' ? '收好了' : s.keep === 'already' ? '这一局已经收过了' : s.keep === 'saving' ? '正在收' : '收下以后，只有你看得到';
    const btn = got ? `<button type="button" class="qc-hld done" data-qc="stubs"><span>看我的票根</span></button>`
      : rm ? `<button type="button" class="qc-hld qc-tap" data-qc="confirm"${s.keep === 'saving' ? ' disabled' : ''}><span>收下</span></button>`
      : `<button type="button" class="qc-hld" data-qc="hold" aria-label="按住收下。收下以后，只有你看得到" aria-describedby="qc-line"${s.keep === 'holding' ? ' style="--h:.5"' : ''}${s.keep === 'saving' ? ' disabled' : ''}><span>按住收下</span></button>`;
    return `<div class="qc-fin${got ? ' got' : ''}">${got && s.keep !== 'already' ? backBtn('关闭') : backBtn('不收，关闭')}
      <div class="qc-tk" role="img" aria-label="${esc(f.title)}，走完 ${f.stages} 章，一起解开 ${f.partners} 题，${f.decisions} 个岔路口">
        <div class="qc-up" style="background-image:url(${f.cover});background-position:${f.pos}"><b>${esc(f.title)}</b></div>
        <div class="qc-dn">${N3(f)}</div></div>
      <div class="qc-bt"><p id="qc-line" aria-live="polite">${line}</p>${btn}</div>
</div>
      <button type="button" class="qc-dim${s.ask === 'keep' ? ' on' : ''}" data-qc="shut" aria-label="关闭" tabindex="-1"></button>
      <div class="qc-shx${s.ask === 'keep' ? ' on' : ''}" role="dialog" aria-modal="true" aria-labelledby="qc-shx-t">${s.ask === 'keep' ? `<div class="qc-hx"><b id="qc-shx-t">收下这张票根？</b><button type="button" class="qc-rb" data-qc="shut" aria-label="关闭">${ic('x')}</button></div>
        <p>收下以后，只有你看得到</p><button type="button" class="qc-wb" data-qc="keep">收下</button>` : ''}</div>`;
  }

  function stubs(s) {
    const list = s.all.slice(0, s.shown), more = s.shown < s.all.length;
    const head = s.all.length ? `${s.all.length} 张票根` : '还没有票根';
    const sub = s.all.length ? '只有你看得到' : '走完一个故事，就能收一张';
    const vis = (i) => i === s.cur || i === list.length - 1;
    const cards = list.map((c, i) => `<div class="qc-c" data-id="${c.id}"><button type="button" class="qc-hh" data-i="${i}" aria-expanded="${i === s.cur}" style="background-image:url(${c.cover});background-position:${c.pos}"><b>${esc(c.title)}</b><small>${dayLabel(c.savedAt, s.now)}</small></button>
      <div class="qc-body"${vis(i) ? '' : ' aria-hidden="true"'}>${N3(c)}<div class="qc-ac"><button type="button" class="qc-wb" data-show="${c.id}"${vis(i) ? '' : ' tabindex="-1"'}>给人看</button><button type="button" class="qc-xb qc-bin" data-del="${c.id}" aria-label="删掉${esc(c.title)}"${vis(i) ? '' : ' tabindex="-1"'}>${ic('bin')}</button></div></div></div>`).join('');
    const ask = s.all.find((c) => c.id === s.ask);
    return `<div class="qc-scroll">${backBtn('返回')}<div class="qc-bh">${head}</div><div class="qc-bs">${sub}</div>
      <div class="qc-stk">${cards}</div>${more ? `<div class="qc-more"><button type="button" class="qc-wb qc-g" data-qc="older">看更早的</button></div>` : ''}</div>
      <button type="button" class="qc-dim${ask ? ' on' : ''}" data-qc="shut" aria-label="关闭" tabindex="-1"></button>
      <div class="qc-shx${ask ? ' on' : ''}" role="dialog" aria-modal="true" aria-labelledby="qc-shx-t">${ask ? `<div class="qc-hx"><b id="qc-shx-t">删掉「${esc(ask.title)}」？</b><button type="button" class="qc-rb" data-qc="shut" aria-label="关闭">${ic('x')}</button></div>
        <p>删了就找不回来，也不能再收。</p><button type="button" class="qc-wb" data-qc="remove">删掉</button>` : ''}</div>`;
  }

  function show(s) {
    const c = s.all.find((x) => x.id === s.showId) || s.all[0], l = s.links[c.id], st = linkState(l, s.now);
    const h5 = st === 'open' ? '走完了一个故事' : st === 'revoked' ? '这条链接收回了' : st === 'expired' ? '这条链接过期了' : '还没有链接';
    const lk = st === 'open' ? `${hoursLeft(l, s.now)} 小时后自动失效` : st === 'revoked' ? '以前发出去的也打不开了' : st === 'expired' ? '已经打不开了' : '';
    const open = st === 'open';
    const btns = open ? (l.token ? `<button type="button" class="qc-wb" data-qc="copy">${ic('copy')}<span>${s.copied ? '拷贝好了' : '拷贝链接'}</span></button>`
      : `<button type="button" class="qc-wb" data-qc="new">${ic('link')}<span>开一条新的</span></button>`) + `<button type="button" class="qc-wb qc-g" data-qc="revoke">收回链接</button>`
      : `<button type="button" class="qc-wb" data-qc="new">${ic('link')}<span>${st === 'none' ? '开一条链接' : '开一条新的'}</span></button>`;
    const v = shared(c);
    return `<div class="qc-scroll">${backBtn('返回', 'tostubs')}<div class="qc-bh">别人看到的</div>
      <div class="qc-gst${open ? '' : ' off'}"><div class="qc-u">${ic('link')}<span>城瘾 · 一张通关凭证</span></div><h5>${h5}</h5>${N3(v)}</div>
      <div class="qc-lk" aria-live="polite">${lk}</div></div><div class="qc-bt3">${btns}</div>`;
  }

  const plain = (inner) => `${backBtn('返回')}<div class="qc-plain">${inner}</div>`;
  function html(state, s) {
    if (state === 'loading') return `<div class="qc-scroll" aria-busy="true" aria-label="正在加载票根">${backBtn('返回')}<div class="qc-bh"><span class="qc-sk qc-skt"></span></div><div class="qc-bs"><span class="qc-sk qc-sks"></span></div><div class="qc-stk qc-skl">${'<span class="qc-sk"></span>'.repeat(4)}</div></div>`;
    if (state === 'error') return plain('<b>票根没加载出来</b><button type="button" class="qc-wb" data-qc="reload">重试</button>');
    if (state === 'signed-out') return plain('<b>登录后才能收票根</b><button type="button" class="qc-wb" data-push="login">登录</button>');
    if (state === 'not-open') return plain('<b>通关凭证还没开放</b><small>这个功能还在准备</small><button type="button" class="qc-wb" data-back>返回</button>');
    return s.view === 'show' ? show(s) : s.view === 'stubs' ? stubs(s) : finish(s);
  }

  P.page({
    id: 'quest-cert', title: '通关凭证', area: '漫游 · 旅程（新）', route: null, parent: 'journey-report',
    nav: false, large: false, dockHide: true,
    states: ['normal', 'holding', 'kept', 'already-kept', 'stubs', 'pulled', 'delete', 'empty', 'many', 'link-open', 'link-new', 'link-revoked', 'link-expired', 'no-link', 'signed-out', 'loading', 'error', 'not-open'],
    render: ({ state }) => `<div class="quest-cert" tabindex="-1">${html(state, seed(state))}</div>`,
    bind: (screen, ctx) => {
      const root = screen.querySelector('.quest-cert'); if (!root) return;
      const tb = document.getElementById('tabbar'); if (tb) requestAnimationFrame(() => { if (root.isConnected) tb.classList.add('hide'); });
      const $ = (q) => root.querySelector(q);
      if (ctx.state === 'error') { root.addEventListener('click', (e) => { const b = e.target.closest('[data-qc="reload"]'); if (!b) return; b.textContent = '正在加载'; b.disabled = true; setTimeout(() => { if (root.isConnected) P.nav.setState('stubs'); }, 700); }); return; }
      if (['loading', 'signed-out', 'not-open'].includes(ctx.state)) return;
      const s = seed(ctx.state);
      const draw = (focus) => { root.innerHTML = html(ctx.state, s); if (s.view === 'stubs') lay(); if (s.view === 'finish') bindHold(); if (focus) { const f = $(focus); if (f) f.focus({ preventScroll: true }); } };
      const lay = () => { let y = 0, last = -1; root.querySelectorAll('.qc-c').forEach((c, i) => { c.style.top = y + 'px'; c.style.zIndex = i; last = y; y += i === s.cur ? 278 : 72; }); const k = $('.qc-stk'); if (k) k.style.height = (last < 0 ? 0 : last + 300 + 24) + 'px'; };
      const setCur = (i) => { s.cur = s.cur === i ? -1 : i; const cs = root.querySelectorAll('.qc-c'); cs.forEach((c, j) => { const on = j === s.cur || j === cs.length - 1; c.firstElementChild.setAttribute('aria-expanded', j === s.cur); const b = c.querySelector('.qc-body'); if (on) b.removeAttribute('aria-hidden'); else b.setAttribute('aria-hidden', 'true'); b.querySelectorAll('button').forEach((x) => (on ? x.removeAttribute('tabindex') : x.setAttribute('tabindex', '-1'))); }); lay(); };
      // keep: save the three numbers and the time, then read the card again; only then show 收好了
      const save = () => { s.keep = 'saving'; draw(); setTimeout(() => { if (!root.isConnected) return; const c = card('c5', s.fin.title, 0, s.fin.stages, s.fin.partners, s.fin.decisions, Date.now()); s.all.unshift(c); s.shown++; s.keep = 'kept'; draw('.qc-hld'); if (!RM()) root.querySelector('.qc-fin').classList.add('tear'); }, 550); };
      function bindHold() {
        const b = $('.qc-hld[data-qc="hold"]'); if (!b || s.keep === 'saving') return;
        let t0 = 0, raf = 0, on = false; const D = 800;
        const step = (k) => b.style.setProperty('--h', k);
        const run = (t) => { const k = Math.min(1, (t - t0) / D); step(k); if (k < 1) raf = requestAnimationFrame(run); else { on = false; save(); } };
        const down = (e) => { if (on) return; if (e && e.pointerId != null && b.setPointerCapture) { try { b.setPointerCapture(e.pointerId); } catch (_) { /* ignore */ } } on = true; t0 = performance.now(); raf = requestAnimationFrame(run); };
        const up = () => { if (!on) return; on = false; cancelAnimationFrame(raf); b.classList.add('back'); step(0); setTimeout(() => b.classList.remove('back'), 260); };
        b.addEventListener('pointerdown', down); ['pointerup', 'pointerleave', 'pointercancel'].forEach((n) => b.addEventListener(n, up));
        b.addEventListener('keydown', (e) => { if ((e.key === ' ' || e.key === 'Enter') && !e.repeat) { e.preventDefault(); down(); } });
        b.addEventListener('keyup', up); b.addEventListener('contextmenu', (e) => e.preventDefault());
        if (s.keep === 'holding') { step(0.5); s.keep = 'can'; }
      }
      root.addEventListener('click', (e) => {
        const t = e.target;
        const hh = t.closest('.qc-hh'); if (hh) { setCur(+hh.dataset.i); return; }
        const del = t.closest('[data-del]'); if (del) { s.ask = del.dataset.del; draw('.qc-shx .qc-rb'); return; }
        const sh = t.closest('[data-show]'); if (sh) { s.showId = sh.dataset.show; s.view = 'show'; s.copied = false; draw('.qc-tl'); return; }
        const a = t.closest('[data-qc]'); if (!a) return;
        const act = a.dataset.qc;
        if (act === 'close') { P.nav.pop(); return; }
        if (act === 'confirm') { s.ask = 'keep'; draw('.qc-shx .qc-wb'); return; }
        if (act === 'keep') { s.ask = null; save(); return; }
        if (act === 'stubs') { s.view = 'stubs'; s.cur = 0; draw('.qc-hh'); return; }
        if (act === 'tostubs') { s.view = 'stubs'; draw('.qc-hh'); return; }
        if (act === 'shut') { const id = s.ask; s.ask = null; draw(id === 'keep' ? '.qc-hld' : `[data-del="${id}"]`); return; }
        if (act === 'remove') { const i = s.all.findIndex((c) => c.id === s.ask); if (i >= 0) { delete s.links[s.ask]; s.all.splice(i, 1); if (i < s.shown) s.shown--; } s.ask = null; s.cur = s.all.length ? 0 : -1; draw('.qc-tl'); P.toast && P.toast('删掉了'); return; }
        if (act === 'older') { const last = s.all[s.shown - 1]; const rest = s.all.slice(s.shown).filter((c) => newestFirst(c, last) > 0); s.shown += Math.min(PAGE, rest.length); draw(); const cs = root.querySelectorAll('.qc-hh'); const f = cs[s.shown - Math.min(PAGE, rest.length)]; if (f) f.focus({ preventScroll: false }); return; }
        if (act === 'revoke') { const l = s.links[s.showId]; if (l) { l.revoked = true; l.token = null; } s.copied = false; draw('[data-qc="new"]'); return; }
        if (act === 'new') { const old = s.links[s.showId]; s.now = Date.now(); s.links[s.showId] = { version: (old ? old.version : 0) + 1, expiresAt: s.now + LIFE, revoked: false, token: token() }; s.copied = false; draw('[data-qc="copy"]'); return; }
        if (act === 'copy') { const l = s.links[s.showId]; if (!l || !l.token) return; const url = `https://chein.app/c#${l.token}`; try { if (navigator.clipboard) navigator.clipboard.writeText(url).catch(() => {}); } catch (_) { /* no clipboard */ } s.copied = true; draw('[data-qc="copy"]'); setTimeout(() => { if (!root.isConnected || !s.copied) return; s.copied = false; const sp = $('[data-qc="copy"] span'); if (sp) sp.textContent = '拷贝链接'; }, 1300); }
      });
      root.addEventListener('keydown', (e) => { if (e.key === 'Escape' && s.ask) { const id = s.ask; s.ask = null; draw(id === 'keep' ? '.qc-hld' : `[data-del="${id}"]`); } });
      draw();
    },
  });

  const st = document.createElement('style');
  st.textContent = `
.quest-cert{position:absolute;inset:0;background:#000;color:#fff;overflow:hidden;overflow:clip;outline:0}
.quest-cert button{font:inherit;-webkit-tap-highlight-color:transparent;transition:transform .16s cubic-bezier(.2,.8,.2,1)}
.quest-cert button:active{transform:scale(.97)}
.quest-cert :focus-visible{outline:2px solid #fff;outline-offset:2px}
.quest-cert .qc-i{width:19px;height:19px;stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
.quest-cert .qc-xb{width:38px;height:38px;border-radius:50%;background:rgba(30,30,32,.62);-webkit-backdrop-filter:blur(16px);backdrop-filter:blur(16px);color:#fff;border:0;display:flex;align-items:center;justify-content:center;cursor:pointer;flex:0 0 auto;padding:0}
.quest-cert .qc-tl{position:absolute;left:14px;top:56px;z-index:11}
.quest-cert .qc-scroll .qc-tl{position:relative;left:auto;top:auto;margin:56px 0 0 14px}
.quest-cert .qc-wb{height:54px;border-radius:27px;background:#fff;color:#000;font-weight:600;font-size:16.5px;display:flex;align-items:center;justify-content:center;gap:8px;border:0;width:100%;cursor:pointer}
.quest-cert .qc-wb.qc-g{background:#2c2c2e;color:#fff}
.quest-cert .qc-scroll{position:absolute;inset:0;overflow-y:auto;overflow-x:hidden;scrollbar-width:none}
.quest-cert .qc-scroll::-webkit-scrollbar{display:none}
.quest-cert .qc-n3{display:grid;grid-template-columns:repeat(3,1fr);text-align:center}
.quest-cert .qc-n3 b{display:block;font-size:38px;font-weight:800;letter-spacing:-.03em;line-height:1;font-variant-numeric:tabular-nums}
.quest-cert .qc-n3 small{font-size:12.5px;color:#6b6b6b;display:block;margin-top:7px}
.quest-cert .qc-tk{position:absolute;left:26px;right:26px;top:128px;z-index:3}
.quest-cert .qc-up,.quest-cert .qc-dn{position:relative;background:#fff;color:#111;transition:transform .7s cubic-bezier(.2,.9,.25,1),opacity .5s}
.quest-cert .qc-up{height:372px;border-radius:26px 26px 0 0;overflow:hidden;background-size:cover;background-position:center}
.quest-cert .qc-up:after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.05) 40%,rgba(0,0,0,.66))}
.quest-cert .qc-up b{position:absolute;left:20px;right:20px;bottom:18px;z-index:2;color:#fff;font-size:34px;font-weight:800;letter-spacing:-.02em;line-height:1.1}
.quest-cert .qc-dn{height:128px;border-radius:0 0 26px 26px;display:grid;align-items:center;transform-origin:0 0;-webkit-mask:radial-gradient(circle at 0 0,transparent 10px,#000 10.5px) left/51% 100% no-repeat,radial-gradient(circle at 100% 0,transparent 10px,#000 10.5px) right/51% 100% no-repeat;mask:radial-gradient(circle at 0 0,transparent 10px,#000 10.5px) left/51% 100% no-repeat,radial-gradient(circle at 100% 0,transparent 10px,#000 10.5px) right/51% 100% no-repeat}
.quest-cert .qc-dn:before{content:"";position:absolute;left:18px;right:18px;top:0;border-top:2px dashed #c4c4c4}
.quest-cert .qc-fin.got .qc-up{transform:translateY(-10px)}
.quest-cert .qc-fin.got .qc-dn{transform:translateY(16px) rotate(2.6deg)}
.quest-cert .qc-fin.got:not(.tear) .qc-up,.quest-cert .qc-fin.got:not(.tear) .qc-dn{transition:none}
.quest-cert .qc-bt{position:absolute;left:0;right:0;bottom:0;padding:0 26px 40px;z-index:6;text-align:center}
.quest-cert .qc-bt p{font-size:13.5px;color:#a1a1a6;margin:0 0 14px}
.quest-cert .qc-hld{position:relative;overflow:hidden;height:56px;border-radius:28px;background:#2c2c2e;color:#fff;border:0;width:100%;font-weight:600;font-size:17px;cursor:pointer;touch-action:none;user-select:none;-webkit-user-select:none}
.quest-cert .qc-hld:before{content:"";position:absolute;inset:0;background:#fff;transform:scaleX(var(--h,0));transform-origin:0 50%}
.quest-cert .qc-hld.back:before{transition:transform .26s cubic-bezier(.2,1.3,.3,1)}
.quest-cert .qc-hld span{position:relative;mix-blend-mode:difference;color:#fff}
.quest-cert .qc-hld.done,.quest-cert .qc-hld.qc-tap{background:#fff}
.quest-cert .qc-hld.done:before,.quest-cert .qc-hld.qc-tap:before{display:none}
.quest-cert .qc-hld.done span,.quest-cert .qc-hld.qc-tap span{mix-blend-mode:normal;color:#000}
.quest-cert .qc-hld:disabled{opacity:.6}
.quest-cert .qc-bh{font-size:33px;font-weight:800;letter-spacing:-.015em;line-height:1.14;padding:14px 18px 0}
.quest-cert .qc-bs{color:#a1a1a6;font-size:13.5px;padding:4px 18px 0;font-variant-numeric:tabular-nums}
.quest-cert .qc-stk{position:relative;margin:18px 14px 0;transition:height .45s cubic-bezier(.2,.9,.25,1)}
.quest-cert .qc-c{position:absolute;left:0;right:0;height:300px;border-radius:26px;overflow:hidden;background:#1c1c1e;box-shadow:0 -10px 26px rgba(0,0,0,.55);transition:top .45s cubic-bezier(.2,.9,.25,1)}
.quest-cert .qc-hh{display:block;width:100%;height:84px;border:0;padding:0 18px;text-align:left;color:#fff;background-size:cover;background-position:center;position:relative;cursor:pointer}
.quest-cert .qc-hh:active{transform:none}
.quest-cert .qc-hh:before{content:"";position:absolute;inset:0;background:linear-gradient(90deg,rgba(0,0,0,.66),rgba(0,0,0,.2))}
.quest-cert .qc-hh b,.quest-cert .qc-hh small{position:relative;display:block}
.quest-cert .qc-hh b{font-size:19px;font-weight:700}
.quest-cert .qc-hh small{font-size:12.5px;opacity:.9;margin-top:2px;font-variant-numeric:tabular-nums}
.quest-cert .qc-c .qc-n3{padding:26px 0 24px}
.quest-cert .qc-c .qc-n3 small{color:#a1a1a6}
.quest-cert .qc-ac{display:grid;grid-template-columns:1fr 54px;gap:8px;padding:0 16px}
.quest-cert .qc-bin{width:54px;height:54px;background:#2c2c2e}
.quest-cert .qc-more{padding:0 14px 40px}
.quest-cert .qc-dim{position:absolute;inset:0;background:rgba(0,0,0,.28);z-index:38;opacity:0;pointer-events:none;transition:opacity .28s;border:0;width:100%;padding:0}
.quest-cert .qc-dim.on{opacity:1;pointer-events:auto}
.quest-cert .qc-dim:active{transform:none}
.quest-cert .qc-shx{position:absolute;left:8px;right:8px;bottom:8px;border-radius:32px 32px 36px 36px;background:#1c1c1e;color:#fff;z-index:39;padding:16px 16px 22px;transform:translateY(108%);visibility:hidden;transition:transform .42s cubic-bezier(.2,.9,.25,1),visibility 0s .42s}
.quest-cert .qc-shx.on{transform:none;visibility:visible;transition:transform .42s cubic-bezier(.2,.9,.25,1)}
.quest-cert .qc-hx{display:flex;align-items:center;justify-content:space-between;gap:10px}
.quest-cert .qc-hx b{font-size:20px;font-weight:700;letter-spacing:-.01em}
.quest-cert .qc-rb{width:34px;height:34px;border-radius:50%;background:#2c2c2e;color:#fff;border:0;display:flex;align-items:center;justify-content:center;padding:0;cursor:pointer}
.quest-cert .qc-rb .qc-i{width:18px;height:18px}
.quest-cert .qc-shx p{margin:10px 0 16px;font-size:15px;line-height:1.5;color:#b0b0b5}
.quest-cert .qc-gst{margin:22px 40px 0;height:300px;border-radius:30px;background:#fff;color:#111;position:relative;overflow:hidden;transition:background .4s,color .4s;text-align:center}
.quest-cert .qc-u{height:38px;border-bottom:1px solid #ececec;font-size:12.5px;color:#6b6b6b;display:flex;align-items:center;justify-content:center;gap:6px}
.quest-cert .qc-u .qc-i{width:14px;height:14px}
.quest-cert .qc-gst h5{font-size:24px;font-weight:800;margin:44px 0 38px;letter-spacing:-.01em}
.quest-cert .qc-gst .qc-n3{padding:0 10px}
.quest-cert .qc-gst.off{background:#1c1c1e;color:#a1a1a6}
.quest-cert .qc-gst.off .qc-u{border-color:#2c2c2e;color:#8e8e93}
.quest-cert .qc-gst.off .qc-n3{display:none}
.quest-cert .qc-gst.off h5{font-size:19px;margin-top:100px;color:#d0d0d4}
.quest-cert .qc-lk{text-align:center;font-size:15px;color:#d0d0d4;margin-top:16px;height:22px;font-variant-numeric:tabular-nums}
.quest-cert .qc-bt3{position:absolute;left:14px;right:14px;bottom:40px;display:grid;gap:8px}
.quest-cert .qc-plain{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:10px;padding:0 30px;text-align:center}
.quest-cert .qc-plain b{font-size:22px;font-weight:700}
.quest-cert .qc-plain small{color:#a1a1a6;font-size:14px}
.quest-cert .qc-plain .qc-wb{margin-top:18px}
.quest-cert .qc-sk{display:block;background:#1c1c1e;border-radius:26px;position:relative;overflow:hidden}
.quest-cert .qc-sk:after{content:"";position:absolute;inset:0;background:linear-gradient(90deg,transparent,rgba(255,255,255,.06),transparent);transform:translateX(-100%);animation:quest-cert-sh 1.3s infinite}
.quest-cert .qc-skt{width:150px;height:34px;border-radius:10px}
.quest-cert .qc-sks{width:90px;height:14px;border-radius:7px;margin-top:6px}
.quest-cert .qc-skl{display:grid;gap:12px}
.quest-cert .qc-skl .qc-sk{height:84px}
@keyframes quest-cert-sh{to{transform:translateX(100%)}}
.reduce-motion .quest-cert *{transition:none!important}
.reduce-motion .quest-cert .qc-sk:after{animation:none}
@media (prefers-reduced-motion:reduce){.quest-cert *{transition:none!important}.quest-cert .qc-sk:after{animation:none}}
`;
  document.head.appendChild(st);
})(window.Proto);
