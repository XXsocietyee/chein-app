/* Interaction layer (owner refs 12-12: Messages, Telegram, Threads, X, Discord recordings)
   1. Dynamic Island: live activities (route / timer), drop-down notifications (messages, friend invites, team-ups).
      Tap = expand, long-press = expand with actions, swipe left/right on the island = switch activity,
      swipe up on a banner = dismiss, drag the expanded island down = open the related page.
   2. Swipe actions on list rows: drag left reveals 置顶 / 静音 / 删除, a long drag deletes (row stretches red);
      drag right reveals 标为已读.
   3. Long-press preview: the item lifts out over a blurred backdrop with a glass context menu
      (chat messages also get a reactions row, like Discord/Telegram).
   4. Long-press a floating ＋ → fan of round actions (X). */
(function (P) {
  'use strict';
  const phone = document.getElementById('phone');
  const I = P.icon;
  const esc = P.esc;
  const reduce = () => window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches;
  const zoom = () => (phone.getBoundingClientRect().width / phone.offsetWidth) || 1;
  const rel = (el) => { const pr = phone.getBoundingClientRect(); const r = el.getBoundingClientRect(); const z = zoom(); return { x: (r.left - pr.left) / z, y: (r.top - pr.top) / z, w: r.width / z, h: r.height / z }; };

  /* ---------------- 1. Dynamic Island ---------------- */
  const island = phone.querySelector('.island');
  island.innerHTML = '<div class="di-c"></div>';
  island.setAttribute('role', 'status');
  const di = { acts: [], idx: 0, mode: 'idle', banner: null, timer: null };
  const elapsed = (t0) => { const s = Math.max(0, Math.floor((Date.now() - t0) / 1000)); return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`; };
  function actRoute() {
    const liveNow = () => P.gp && P.gp.turnNav && P.gp.turnNav.live;
    const a = P.play && P.play.active;
    if (liveNow()) {
      return {
        id: 'route',
        get icon() { const l = liveNow(); return '<i class="di-arrow">' + ((l && l.glyph) || '↑') + '</i>'; },
        get lead() { const l = liveNow(); return (l && l.distLabel) || ''; },
        trail: () => { const l = liveNow(); return (l && l.street) || ''; },
        get title() { const l = liveNow(); return (l && l.title) || (a && a.title) || '导航'; },
        get sub() { const l = liveNow(); return (l && l.sub) || ''; },
        get ring() { const l = liveNow(); return l ? (l.progress || 0) : 0; },
        get actions() {
          const l = liveNow(); const paused = !!(l && l.phase === 'paused');
          return [
            { t: paused ? '继续' : '暂停', on: () => { const was = liveNow() && liveNow().phase === 'paused'; if (P.gp.turnNav && P.gp.turnNav.pause) P.gp.turnNav.pause(); P.toast(was ? '继续导航' : '导航已暂停'); } },
            { t: '提示', on: () => { const l2 = liveNow(); P.toast((l2 && l2.hint) || '沿路线继续'); } },
            { t: '打开', primary: true, on: () => { if (P.gp.turnNav && P.gp.turnNav.open) P.gp.turnNav.open(); } },
          ];
        },
      };
    }
    if (!a) return null;
    return { id: 'route', icon: '<i class="di-arrow">↑</i>', get lead() { return Math.round(a.dist != null ? a.dist : 320) + ' m'; }, trail: () => elapsed(a.startedAt || Date.now()),
      title: a.title, get sub() { const d = a.dist != null ? a.dist : 320; return (a.chapter ? a.chapter + ' · ' : '') + '下一站 ' + (a.next || '老码头') + ' · 步行 ' + Math.max(1, Math.round(d / 80)) + ' 分钟'; }, ring: a.progress || 0.4,
      actions: [{ t: '暂停', on: () => { if (P.play.pause) P.play.pause(); P.toast('已暂停'); } }, { t: '提示', on: () => P.toast('沿中山东二路往南，路口左转') }, { t: '打开', primary: true, on: () => P.play.openActive() }] };
  }
  function render() {
    const c = island.querySelector('.di-c');
    island.className = 'island di-' + di.mode + (di.banner ? ' di-has-banner' : '');
    if (di.banner) {
      const b = di.banner;
      c.innerHTML = `<div class="di-ban"><img src="${b.avatar}" alt=""><div class="tx"><small>${esc(b.app)} · 现在</small><b>${esc(b.title)}</b><span>${esc(b.body)}</span></div></div>${b.actions ? `<div class="di-acts">${b.actions.map((a, i) => `<button data-di-b="${i}" class="${a.primary ? 'p' : ''}">${esc(a.t)}</button>`).join('')}</div>` : ''}`;
      return;
    }
    const a = di.acts[di.idx];
    if (!a || di.mode === 'idle') { c.innerHTML = ''; return; }
    if (di.mode === 'compact') {
      c.innerHTML = `<span class="l">${a.icon}<b>${esc(a.lead)}</b></span><span class="r">${esc(typeof a.trail === 'function' ? a.trail() : a.trail)}</span>${di.acts.length > 1 ? `<i class="di-dots">${di.acts.map((_, i) => `<i class="${i === di.idx ? 'on' : ''}"></i>`).join('')}</i>` : ''}`;
    } else {
      c.innerHTML = `<div class="di-exp"><div class="di-ring" style="--p:${a.ring || 0}">${a.icon}</div><div class="tx"><b>${esc(a.title)}</b><span>${esc(a.sub)}</span></div><span class="t">${esc(typeof a.trail === 'function' ? a.trail() : a.trail)}</span></div><div class="di-acts">${a.actions.map((x, i) => `<button data-di-a="${i}" class="${x.primary ? 'p' : ''}">${esc(x.t)}</button>`).join('')}</div>`;
    }
  }
  function refreshActs() { const r = actRoute(); di.acts = [r].concat(di.extra || []).filter(Boolean); if (di.idx >= di.acts.length) di.idx = 0; if (!di.acts.length && di.mode !== 'idle' && !di.banner) di.mode = 'idle'; else if (di.acts.length && di.mode === 'idle') di.mode = 'compact'; render(); }
  P.island = {
    refresh: refreshActs,
    notify(b) { // {app, avatar, title, body, actions:[{t, primary, push, params, toast}], open:{push, params}}
      clearTimeout(di.bt); di.banner = b; render();
      if (!reduce()) island.animate([{ transform: 'translateX(-50%) scale(.6,.5)' }, { transform: 'translateX(-50%) scale(1.03,1.03)', offset: 0.7 }, { transform: 'translateX(-50%)' }], { duration: 520, easing: 'cubic-bezier(.3,1.2,.5,1)' });
      di.bt = setTimeout(() => P.island.dismiss(), b.actions ? 7000 : 4200);
    },
    dismiss() { di.banner = null; render(); },
    add(act) { di.extra = (di.extra || []).filter((x) => x.id !== act.id).concat([act]); refreshActs(); },
  };
  setInterval(() => { if (di.mode === 'compact' || di.mode === 'expanded') render(); }, 1000);
  // gestures on the island
  let g = null;
  island.addEventListener('pointerdown', (e) => { g = { x: e.clientX, y: e.clientY, t: Date.now(), lp: setTimeout(() => { g && (g.long = true); di.mode = 'expanded'; render(); }, 450) }; });
  island.addEventListener('pointerup', (e) => {
    if (!g) return; clearTimeout(g.lp); const dx = (e.clientX - g.x) / zoom(); const dy = (e.clientY - g.y) / zoom(); const was = g; g = null;
    if (was.long) return;
    if (di.banner) { if (dy < -20) { P.island.dismiss(); return; } if (Math.abs(dx) < 8 && Math.abs(dy) < 8 && !e.target.closest('[data-di-b]')) { const o = di.banner.open; P.island.dismiss(); if (o) P.nav.push(o.push, o.params || {}); } return; }
    if (Math.abs(dx) > 30 && di.acts.length > 1) { di.idx = (di.idx + (dx < 0 ? 1 : -1) + di.acts.length) % di.acts.length; render(); return; }
    if (di.mode === 'expanded' && dy > 30) { const a = di.acts[di.idx]; di.mode = 'compact'; render(); if (a && a.id === 'route') P.play.openActive(); return; }
    if (Math.abs(dx) < 8 && Math.abs(dy) < 8 && !e.target.closest('[data-di-a]')) { di.mode = di.mode === 'expanded' ? 'compact' : (di.acts.length ? 'expanded' : 'idle'); render(); }
  });
  island.addEventListener('click', (e) => {
    const a = e.target.closest('[data-di-a]'); const b = e.target.closest('[data-di-b]');
    if (a) { e.stopPropagation(); const x = di.acts[di.idx].actions[+a.dataset.diA]; di.mode = 'compact'; render(); x.on(); }
    if (b) { e.stopPropagation(); const x = di.banner.actions[+b.dataset.diB]; P.island.dismiss(); if (x.push) P.nav.push(x.push, x.params || {}); if (x.toast) P.toast(x.toast); }
  });
  document.addEventListener('pointerdown', (e) => { if (di.mode === 'expanded' && !e.target.closest('.island')) { di.mode = 'compact'; render(); } });
  // demo notifications (review panel + a gentle auto demo)
  const DEMOS = {
    message: { app: '频道', avatar: 'assets/member/memoji-2.webp', title: '阿柚 · 外滩夜行俱乐部', body: '今晚 19:30 老码头集合，你来吗？', actions: [{ t: '回复', push: 'channel-chat', params: { id: 'c1' } }, { t: '来', primary: true, toast: '已回复：来' }], open: { push: 'channel-chat', params: { id: 'c1' } } },
    invite: { app: '好友', avatar: 'assets/member/memoji-1.webp', title: '林野邀请你一起玩', body: '「老建筑年份线索」· 周六 14:00 · 还差 1 人', actions: [{ t: '稍后', toast: '已稍后提醒' }, { t: '接受', primary: true, toast: '已加入林野的队伍' }], open: { push: 'topic-detail' } },
    team: { app: '组队', avatar: 'assets/member/memoji-3.webp', title: '外滩夜行小队 · 3/5 人', body: '老周发起了组队，19:30 出发', actions: [{ t: '查看', push: 'team-detail' }, { t: '加入', primary: true, toast: '已加入小队' }], open: { push: 'team-detail' } },
  };
  P.island.demo = (k) => { if (k !== 'route' && !DEMOS[k]) return; if (k === 'route') { if (P.play && !P.play.active && P.play.start) P.play.start('orient', { title: '外滩夜行计划', chapter: '第 3 章', progress: 0.42 }); refreshActs(); di.mode = 'expanded'; render(); return; } P.island.notify(DEMOS[k]); };
  setTimeout(() => { refreshActs(); if (P.play && P.play.onChange) P.play.onChange(refreshActs); }, 300);
  // no unsolicited demo banner: it covered page titles (owner 12-12). Demos run from the review panel or ?di=…
  const qd = location.search.match(/[?&]di=(\w+)/); if (qd) setTimeout(() => P.island.demo(qd[1]), 1600);
  const pp = document.getElementById('pp-island');
  if (pp) pp.addEventListener('click', (e) => { const b = e.target.closest('[data-di]'); if (b) P.island.demo(b.dataset.di); });

  /* ---------------- 2. Swipe actions on rows ---------------- */
  const SWIPE_PAGES = { 'im-list': 1, notifications: 1, channel: 1, 'order-list': 1, 'dc-notify': 1, 'ticket-wallet': 0 };
  function swipeable(screen) {
    if (!SWIPE_PAGES[screen.dataset.page]) return;
    const W = screen.clientWidth;
    screen.querySelectorAll('[data-push],[role="button"]').forEach((row) => {
      if (row.dataset.sw || row.closest('.nav,.sheet,.tabbar,.di-c') || row.closest('[data-sw]')) return;
      const r = row.getBoundingClientRect(); const h = r.height / zoom(); const w = r.width / zoom();
      if (w < W * 0.8 || h < 48 || h > 130) return;
      row.dataset.sw = '1';
      const wrap = document.createElement('div'); wrap.className = 'sw-wrap'; row.parentNode.insertBefore(wrap, row); wrap.appendChild(row);
      wrap.insertAdjacentHTML('afterbegin', `<div class="sw-l"><button class="b blue" data-sw-a="read">${I('check', 18)}<span>已读</span></button></div><div class="sw-r"><button class="b grey" data-sw-a="pin">${I('pin', 18)}<span>置顶</span></button><button class="b purple" data-sw-a="mute">${I('bell', 18)}<span>静音</span></button><button class="b red" data-sw-a="del">${I('trash', 18)}<span>删除</span></button></div>`);
      let s = null;
      row.addEventListener('pointerdown', (e) => { s = { x: e.clientX, y: e.clientY, dx: 0, base: +(row.dataset.off || 0), drag: false }; });
      row.addEventListener('pointermove', (e) => {
        if (!s) return; const dx = (e.clientX - s.x) / zoom(); const dy = (e.clientY - s.y) / zoom();
        if (!s.drag) { if (Math.abs(dx) > 10 && Math.abs(dx) > Math.abs(dy) * 1.4) { s.drag = true; row.setPointerCapture(e.pointerId); row.classList.add('sw-drag'); } else return; }
        let x = s.base + dx; if (x > 90) x = 90 + (x - 90) * 0.3; s.dx = x;
        row.style.transform = `translateX(${x}px)`; wrap.classList.toggle('sw-full', x < -W * 0.62); wrap.classList.toggle('sw-left', x > 0);
      });
      const end = () => {
        if (!s) return; const was = s; s = null; row.classList.remove('sw-drag');
        if (!was.drag) return; row._swiped = Date.now();
        const x = was.dx; let to = 0;
        if (x < -W * 0.62) { act('del'); return; }
        if (x < -60) to = -216; else if (x > 60) to = 84;
        row.dataset.off = to; row.style.transform = `translateX(${to}px)`; wrap.classList.toggle('sw-left', to > 0); wrap.classList.remove('sw-full');
      };
      row.addEventListener('pointerup', end); row.addEventListener('pointercancel', end);
      row.addEventListener('click', (e) => { if (row._swiped && Date.now() - row._swiped < 300) { e.stopPropagation(); e.preventDefault(); } else if (+(row.dataset.off || 0) !== 0) { e.stopPropagation(); e.preventDefault(); row.dataset.off = 0; row.style.transform = ''; } }, true);
      function act(k) {
        row.dataset.off = 0;
        if (k === 'del') { row.style.transform = `translateX(-${W}px)`; wrap.classList.add('sw-gone'); setTimeout(() => { wrap.style.height = wrap.offsetHeight + 'px'; requestAnimationFrame(() => { wrap.style.height = '0px'; }); }, 180); setTimeout(() => { wrap.style.display = 'none'; }, 520); P.haptic && P.haptic('medium'); P.undoToast && P.undoToast('已删除', () => { wrap.style.display = ''; wrap.style.height = ''; wrap.classList.remove('sw-gone'); row.style.transform = ''; P.haptic && P.haptic('light'); }, () => wrap.remove()); return; }
        row.style.transform = '';
        if (k === 'read') { row.querySelectorAll('.badge,.dot,.unread').forEach((b) => b.remove()); P.haptic && P.haptic('selection'); P.toast('已标为已读'); }
        if (k === 'pin') { wrap.parentNode.prepend(wrap); P.haptic && P.haptic('light'); P.toast('已置顶'); }
        if (k === 'mute') { P.haptic && P.haptic('selection'); P.toast('已静音，@提及仍会提醒'); }
      }
      wrap.addEventListener('click', (e) => { const b = e.target.closest('[data-sw-a]'); if (b) { e.stopPropagation(); act(b.dataset.swA); } });
    });
  }

  /* ---------------- 3. Long-press preview + context menu ---------------- */
  const LP_SEL = '.th-post,.th2-post,.pcard,.club-card,.clubs-a-ev,.ticket,.dc-ch,.channel-row,.dc-msg,.lrow,[data-ctx]';
  const ctx = document.createElement('div'); ctx.className = 'ctx'; ctx.setAttribute('role', 'menu'); phone.appendChild(ctx);
  function menuFor(el) {
    if (el.dataset.ctx) { try { return JSON.parse(el.dataset.ctx); } catch (_) { /* ignore */ } }
    const msg = el.closest('.channel-row,.dc-msg');
    if (msg) return { react: true, items: [['reply', '回复'], ['copy', '复制'], ['share', '转发'], ['star-o', '标记'], ['trash', '删除', 1]] };
    if (el.matches('.th-post,.th2-post')) return { items: [['share', '分享'], ['star-o', '收藏'], ['copy', '复制链接'], ['xmark', '不感兴趣'], ['warn', '举报', 1]] };
    if (el.matches('.dc-ch')) return { items: [['check', '标为已读'], ['bell-slash', '静音频道'], ['copy', '复制链接'], ['gear', '频道设置']] };
    if (el.matches('.ticket')) return { items: [['qr', '出示核销码'], ['share', '转赠好友'], ['calendar', '加入日历'], ['trash', '申请退款', 1]] };
    return { items: [['share', '分享'], ['star-o', '收藏'], ['copy', '复制链接'], ['eye', '预览'], ['xmark', '不感兴趣']] };
  }
  let lp = null, suppress = 0;
  phone.addEventListener('pointerdown', (e) => {
    const el = e.target.closest(LP_SEL); if (!el || e.target.closest('.sheet,.ctx,.tabbar,.island,input,textarea,[data-ix-no-lp]')) return;
    if (el.closest('.sw-wrap') && el.dataset.off && +el.dataset.off) return;
    lp = { el, x: e.clientX, y: e.clientY, t: setTimeout(() => open(el), 480) };
    el.classList.add('lp-press');
  });
  const cancel = () => { if (lp) { clearTimeout(lp.t); lp.el.classList.remove('lp-press'); lp = null; } };
  phone.addEventListener('pointermove', (e) => { if (lp && (Math.abs(e.clientX - lp.x) > 8 || Math.abs(e.clientY - lp.y) > 8)) cancel(); });
  phone.addEventListener('pointerup', cancel); phone.addEventListener('pointercancel', cancel);
  phone.addEventListener('click', (e) => { if (Date.now() - suppress < 400) { e.stopPropagation(); e.preventDefault(); } }, true);
  phone.addEventListener('contextmenu', (e) => { if (e.target.closest(LP_SEL)) e.preventDefault(); });
  function open(el) {
    el.classList.remove('lp-press'); lp = null; suppress = Date.now();
    const m = menuFor(el); const r = rel(el); const H = phone.offsetHeight; ctx._src = el; P.haptic && P.haptic('medium'); // lift
    const clone = el.cloneNode(true); clone.classList.add('ctx-clone'); clone.removeAttribute('data-push');
    const maxH = Math.min(r.h, H * 0.45);
    clone.style.cssText = `left:${r.x}px;top:${r.y}px;width:${r.w}px;height:${maxH}px`;
    const menuH = 48 * m.items.length + (m.react ? 56 : 0) + 12;
    let top = r.y; if (top + maxH + menuH + 20 > H - 30) top = Math.max(64, H - 30 - menuH - maxH - 12);
    ctx.innerHTML = `<div class="ctx-bg" data-ctx-close></div>${m.react ? `<div class="ctx-react">${['❤️', '👍', '😂', '😮', '😢', '🔥', '🎉'].map((x) => `<button data-react="${x}">${x}</button>`).join('')}</div>` : ''}<div class="ctx-menu">${m.items.map(([ic, t, danger]) => `<button class="${danger ? 'danger' : ''}" data-ctx-item="${esc(t)}"><span>${esc(t)}</span>${I(ic, 18)}</button>`).join('')}</div>`;
    ctx.appendChild(clone);
    const menu = ctx.querySelector('.ctx-menu'); const react = ctx.querySelector('.ctx-react');
    const left = Math.min(Math.max(16, r.x), phone.offsetWidth - 16 - 250);
    if (react) { react.style.left = left + 'px'; react.style.top = (top - 62) + 'px'; }
    menu.style.left = left + 'px'; menu.style.top = (top + maxH + 10) + 'px';
    ctx.classList.add('on');
    if (!reduce()) clone.animate([{ top: r.y + 'px', transform: 'scale(1)' }, { top: top + 'px', transform: 'scale(1.035)', offset: 0.6 }, { top: top + 'px', transform: 'scale(1.02)' }], { duration: 380, easing: 'cubic-bezier(.3,1.3,.5,1)', fill: 'forwards' });
    else clone.style.top = top + 'px';
  }
  function closeCtx() {
    const mo = ctx._morph; ctx._morph = null;
    if (mo) { // shrink back into the button it came from
      mo.kids.forEach((a) => { a.cancel(); }); [...(mo.shape.effect.target.children)].forEach((k) => k.animate([{ opacity: 1 }, { opacity: 0 }], { duration: 90, fill: 'forwards' }));
      mo.shape.playbackRate = 1.35; mo.shape.reverse(); mo.shape.onfinish = () => { mo.src.style.opacity = ''; ctx.classList.remove('on'); ctx.innerHTML = ''; };
      const bg = ctx.querySelector('.ctx-bg'); if (bg) bg.style.opacity = '0';
      return;
    }
    ctx.classList.remove('on'); setTimeout(() => { if (!ctx.classList.contains('on')) ctx.innerHTML = ''; }, 260);
  }
  ctx.addEventListener('click', (e) => {
    const it = e.target.closest('[data-ctx-item]'); const rc = e.target.closest('[data-react]');
    if (it) { const k = it.dataset.ctxItem; const src = ctx._src; closeCtx();
      const OUT = { 收藏: '已收藏，可在 我的 → 收藏 查看', 复制: '已复制', 复制链接: '已复制链接', 不感兴趣: '将减少类似内容', 标为已读: '已标为已读', 静音频道: '已静音，@提及仍会提醒', 标记: '已标记，可在频道顶部查看', 加入日历: '已加入日历 · 开始前 1 小时提醒', 转赠好友: '选择要转赠的好友' };
      if (k === '分享' || k === '转发') { P.openSheet('share'); return; }
      if (k === '回复') { const i = document.querySelector('#stack > .screen:last-child textarea, #stack > .screen:last-child input[type="text"]'); if (i) i.focus({ preventScroll: true }); P.toast('回复这条消息'); return; }
      if (k === '预览' || k === '出示核销码') { if (src) { const t = src.closest('[data-push]') || src.querySelector('[data-push]'); if (t) { t.click(); return; } } P.nav.push(k === '出示核销码' ? 'ticket-detail' : 'search'); return; }
      if (k === '频道设置') { P.nav.push('channel-info'); return; }
      if (k === '举报') { P.nav.push('report'); return; }
      if (k === '删除') { P.openDialog({ title: '删除这条内容？', msg: '删除后其他人将看不到它。', ok: '删除', danger: true, then: { toast: '已删除' } }); return; }
      if (k === '申请退款') { P.openDialog({ title: '申请退款？', msg: '退款会原路返回，通常 1–3 个工作日到账。', ok: '申请退款', danger: true, then: { push: 'refund' } }); return; }
      P.haptic && P.haptic(k === '收藏' || k === '标记' ? 'success' : 'selection'); P.toast(OUT[k] || k); return; }
    if (rc) { P.haptic && P.haptic('light'); P.toast('已回应 ' + rc.dataset.react); closeCtx(); return; }
    if (e.target.closest('[data-ctx-close]') || e.target === ctx) closeCtx();
  });

  /* ---------------- 4. Long-press ＋ → fan (X) ---------------- */
  const FAN = [['pencil', '写帖文', { push: 'post-compose' }], ['camera', '发照片', { push: 'post-compose', params: { photo: 1 } }], ['sparkle', '发起投票', { push: 'post-compose', params: { poll: 1 } }]];
  phone.addEventListener('pointerdown', (e) => {
    const fab = e.target.closest('.th2-fab,[data-fan]'); if (!fab) return;
    const t = setTimeout(() => {
      suppress = Date.now(); const r = rel(fab);
      ctx.innerHTML = `<div class="ctx-bg" data-ctx-close></div><div class="fan" style="left:${r.x + r.w / 2}px;top:${r.y + r.h / 2}px">${FAN.map(([ic, t2, on], i) => `<button style="--i:${i}" data-fan-i="${i}" aria-label="${t2}"><em>${t2}</em><span>${I(ic, 20)}</span></button>`).join('')}<button class="x" data-ctx-close aria-label="关闭">${I('xmark', 20)}</button></div>`;
      ctx.classList.add('on');
    }, 420);
    const stop = () => { clearTimeout(t); phone.removeEventListener('pointerup', stop); };
    phone.addEventListener('pointerup', stop);
  });
  ctx.addEventListener('click', (e) => { const b = e.target.closest('[data-fan-i]'); if (b) { const on = FAN[+b.dataset.fanI][2]; closeCtx(); P.nav.push(on.push, on.params || {}); } });

  /* ---------------- 5. Accessibility controls (Dynamic Type-like text size, Reduce Motion, Increase Contrast) ---------------- */
  const a11y = document.getElementById('pp-a11y');
  if (a11y) a11y.addEventListener('click', (e) => {
    const b = e.target.closest('button'); if (!b) return;
    if (b.dataset.ts) { document.documentElement.style.setProperty('--ts', b.dataset.ts); a11y.querySelectorAll('[data-ts]').forEach((x) => x.classList.toggle('sel', x === b)); phone.classList.toggle('ts-big', +b.dataset.ts > 1); P.toast('文字大小：' + b.textContent); }
    if (b.dataset.a11y === 'motion') { const on = phone.classList.toggle('reduce-motion'); b.classList.toggle('sel', on); P.toast(on ? '已减弱动态效果' : '已恢复动态效果'); }
    if (b.dataset.a11y === 'contrast') { const on = phone.classList.toggle('hi-contrast'); b.classList.toggle('sel', on); P.toast(on ? '已增强对比度' : '已恢复'); }
  });

  /* ---------------- 6. Menus grow out of the button that opened them (iOS 26 / Telegram) ---------------- */
  const _asheet = P.openActionSheet;
  P.openActionSheet = function (cfg) {
    const src = P._lastTap && P._lastTap.closest && P._lastTap.closest('.nav .glass-btn,.nav button,.th-meta .more,.more,.th2-more,[aria-label="更多"],[aria-label="更多操作"],[data-pop]');
    if (!src || !src.isConnected) return _asheet(cfg);
    const r = rel(src); const items = (cfg.items || []).map((it) => (typeof it === 'string' ? Object.assign({ t: it }, P.outcomeFor(it)) : it));
    const W = 240; const left = Math.max(12, Math.min(phone.offsetWidth - W - 12, r.x + r.w - W)); const top = r.y + r.h + 8;
    ctx.innerHTML = `<div class="ctx-bg pop" data-ctx-close></div><div class="ctx-menu pop" style="left:${left}px;top:${top}px;width:${W}px;transform-origin:${r.x + r.w / 2 - left}px -10px">${cfg.title ? `<div class="pop-h">${esc(cfg.title)}</div>` : ''}${items.map((it, i) => `<button class="${it.destructive ? 'danger' : ''}" data-pop-i="${i}"><span>${esc(it.t)}</span></button>`).join('')}</div>`;
    ctx.classList.add('on');
    ctx._pop = items;
    // morph: the button itself stretches into the menu (FLIP from the button's rect), items arrive after the shape settles
    const m = ctx.querySelector('.ctx-menu.pop');
    if (m && m.animate && !phone.classList.contains('reduce-motion') && !(window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches)) {
      m.style.animation = 'none';
      const mh = m.offsetHeight; const sx = r.w / W; const sy = r.h / mh;
      const dx = r.x - left; const dy = r.y - top;
      const shape = m.animate([
        { transform: `translate(${dx}px,${dy}px) scale(${sx},${sy})`, borderRadius: `${r.h / 2 / sx}px / ${r.h / 2 / sy}px`, opacity: 0.6 },
        { transform: 'none', borderRadius: '22px', opacity: 1 },
      ], { duration: 460, easing: 'cubic-bezier(.32,1.25,.5,1)', transformOrigin: '0 0' });
      m.style.transformOrigin = '0 0';
      const kids = [...m.children].map((k, i) => k.animate([{ opacity: 0, transform: 'translateY(-6px)' }, { opacity: 1, transform: 'none' }], { duration: 260, delay: 140 + i * 28, easing: 'ease-out', fill: 'backwards' }));
      src.style.transition = 'opacity .18s'; src.style.opacity = '0';
      ctx._morph = { shape, kids, src };
    }
  };
  ctx.addEventListener('click', (e) => {
    const b = e.target.closest('[data-pop-i]'); if (!b) return;
    const it = ctx._pop[+b.dataset.popI]; closeCtx();
    const d = Object.fromEntries(Object.entries(it).filter(([k]) => !['t', 'destructive'].includes(k)).map(([k, v]) => [k, typeof v === 'string' ? v : JSON.stringify(v)]));
    const tmp = document.createElement('button'); Object.entries(d).forEach(([k, v]) => { tmp.dataset[k] = v; }); tmp.style.display = 'none'; phone.appendChild(tmp); tmp.click(); tmp.remove();
  }, true);
  phone.addEventListener('pointerdown', (e) => { P._lastTap = e.target; }, true);

  /* hook new screens */
  new MutationObserver((ms) => ms.forEach((m) => m.addedNodes.forEach((n) => { if (n.nodeType === 1 && n.classList.contains('screen')) setTimeout(() => swipeable(n), 120); })))
    .observe(document.getElementById('stack'), { childList: true });
})(window.Proto);
