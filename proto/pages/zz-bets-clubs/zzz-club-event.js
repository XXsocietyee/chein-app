/* ui2-1222 · round 4 · invitation and arrival (spec: handoff/ui2-1222/r4-phones.html #ev, phones 1-3).
   One event, one page: first the invitation (photo black and white until 我去), on the day itself the same page as a card
   with a metal stamp (hold 0.8 s), and the leader's six characters when there is no signal.
   Registers club-event again and the player states of meetup-checkin; the leader state keeps the older page.
   Nothing changes before the (simulated) server said yes. Names and numbers are samples. */
(function (P) {
  'use strict';
  const X = P.bcc; const { esc, at } = X;
  const OLD_CK = P.pages['meetup-checkin'];

  /* ---------- sample event (the server's fields) ---------- */
  const EV = {
    title: '外滩夜行', club: '外滩夜行俱乐部', host: '阿柚', img: 'assets/fe-night.jpg', when: '周五 12月25日 19:30', open: '19:00',
    place: '外白渡桥北堍', seal: '夜', stampLine: '12.25 上海', going: 12, cap: 20, price: '¥39', refundBy: '12月24日 19:30',
    queue: 2, arrivedAt: '19:12', visits: 7,
    /* 去过: how many people the server stamped (not the sign-ups) */
    went: 11,
  };
  const FACES = ['assets/clubs-b/memoji-1.webp', 'assets/clubs-b/memoji-2.webp', 'assets/clubs-b/memoji-3.webp', 'assets/avatar.jpg'];
  const SVG = {
    x: '<path d="M6 6l12 12M18 6 6 18"/>',
    share: '<path d="M12 3.5v11M7.5 8 12 3.5 16.5 8M6 11.5H5v9h14v-9h-1"/>',
    pin: '<path d="M12 21s-6.5-6.1-6.5-11a6.5 6.5 0 0 1 13 0c0 4.9-6.5 11-6.5 11z"/><circle cx="12" cy="10" r="2.3"/>',
    dots: '<circle cx="6" cy="12" r="1.2"/><circle cx="12" cy="12" r="1.2"/><circle cx="18" cy="12" r="1.2"/>',
    back: '<path d="M15 5l-7 7 7 7"/>',
    cal: '<rect x="4" y="5.5" width="16" height="14.5" rx="3"/><path d="M4 10h16M8.5 3.5v4M15.5 3.5v4"/>',
    del: '<path d="M9 6h11v12H9l-6-6z"/><path d="m12.5 9.5 5 5M17.5 9.5l-5 5"/>',
  };
  const ic = (n) => `<svg class="cev-i" viewBox="0 0 24 24" aria-hidden="true">${SVG[n]}</svg>`;

  /* ---------- the simulated server: every change waits for its answer ---------- */
  const reduce = () => !!document.querySelector('.phone.reduce-motion') || matchMedia('(prefers-reduced-motion: reduce)').matches;
  const ask = (btn, ms) => new Promise((res) => {
    if (btn) { btn.disabled = true; btn.setAttribute('aria-busy', 'true'); btn.dataset.label = btn.innerHTML; btn.innerHTML = '<span class="cev-spin" aria-hidden="true"></span>'; }
    setTimeout(() => { if (btn) { btn.disabled = false; btn.removeAttribute('aria-busy'); btn.innerHTML = btn.dataset.label; } res(true); }, ms || 700);
  });
  const OK = {};
  document.addEventListener('click', (e) => {
    const b = e.target.closest('[data-cevok]'); if (!b) return;
    const f = OK[b.dataset.cevok]; P.closeOverlays(); if (f) setTimeout(f, 160);
  });
  const confirm = (key, cfg, fn) => { OK[key] = fn; P.openDialog(Object.assign({ alert: true, then: { cevok: key } }, cfg)); };

  /* =================================== invitation =================================== */
  const INV = ['normal', 'going', 'going-full', 'refused', 'paid', 'full', 'ended', 'cancelled', 'error', 'loading', 'signed-out'];
  const ARR = ['arrive', 'stamped', 'too-far', 'code', 'wrong-code', 'not-signed-up', 'offline'];

  function invHTML(state) {
    if (state === 'loading') {
      return `<div class="cev ev ld" aria-busy="true"><div class="bg"></div><div class="topx">${xb('x', '关闭', 'data-back')}</div>
        <div class="evb"><i class="sk" style="width:46%"></i><i class="sk h" style="width:62%"></i><i class="sk" style="width:58%"></i><i class="sk" style="width:40%"></i><i class="sk b"></i></div></div>`;
    }
    if (state === 'error') {
      return `<div class="cev ev er"><div class="topx">${xb('x', '关闭', 'data-back')}</div>
        <div class="mid"><div class="bh">没能打开</div><div class="bs">检查网络后再试一次</div><button class="wb" data-cev="retry">再试一次</button></div></div>`;
    }
    const over = state === 'ended' || state === 'cancelled';
    const on = state === 'going';
    return `<div class="cev ev${on ? ' on' : ''}" data-st="${state}">
      <div class="bg" role="img" aria-label="${esc(EV.title)}的照片${on ? '' : '，黑白'}"></div><div class="bgf"></div>
      <div class="topx">${xb('x', '关闭', 'data-back')}${xb('share', '分享', X.share({ title: EV.title, sub: `${EV.club} · ${EV.when}`, img: EV.img }))}</div>
      <div class="evb">
        ${over ? `<div class="wd">${state === 'ended' ? '已结束' : '已取消'}</div>` : ''}
        <div class="hst">${esc(EV.host)} · ${esc(EV.club)}</div>
        <h3>${esc(EV.title)}</h3>
        <div class="wn">${EV.when}</div>
        <button class="wr"${at({ toast: '已在地图中打开' })}>${ic('pin')}${esc(EV.place)}</button>
        ${state === 'signed-out' /* the link can be forwarded: signed out, only the number */
    ? '<div class="fcr"><span class="wh"></span></div>'
    : '<button class="fcr" data-sheet="cev-guests" aria-label="看谁会去"><span class="fc"></span><span class="wh"></span></button>'}
        <div class="act"></div>
      </div></div>`;
  }
  const xb = (n, label, extra) => `<button class="xb" aria-label="${label}" ${extra || ''}>${ic(n)}</button>`;

  function bindInv(root, state) {
    const P8 = root.querySelector('.cev.ev'); if (!P8 || !P8.dataset.st) {
      const r = root.querySelector('[data-cev=retry]');
      if (r) r.addEventListener('click', () => ask(r, 600).then(() => P.nav.setState('normal')));
      return;
    }
    /* what the server last said */
    const full = state === 'full' || state === 'going-full';
    const S = { going: full ? EV.cap : EV.going + (state === 'going' ? 1 : 0), mine: state === 'going' || state === 'going-full', paid: false, queued: false, waiting: full ? EV.queue : 0, refused: state === 'refused' };
    const f = P8.querySelector('.fc'); const n = P8.querySelector('.wh'); const a = P8.querySelector('.act');
    const draw = (anim) => {
      P8.classList.toggle('on', S.mine);
      P8.querySelector('.bg').setAttribute('aria-label', `${EV.title}的照片${S.mine ? '' : '，黑白'}`);
      const keys = (S.mine ? ['me'] : []).concat([0, 1, 2, 3]).slice(0, 5);
      if (f) f.innerHTML = keys.map((k) => (k === 'me' ? `<i class="me${anim ? ' in' : ''}">我</i>` : `<i style="background-image:url(${FACES[k]})"></i>`)).join('') + `<b>+${Math.max(0, S.going - 4 - (S.mine ? 1 : 0))}</b>`;
      const free = EV.cap - S.going;
      n.innerHTML = state === 'ended' ? `<b>${EV.went} 人去过</b><br>照片只给去过的人看`
        : state === 'cancelled' ? `<b>${S.going} 人报过名</b><br>这场不办了`
          : S.mine ? `<b>${S.going} 人去</b><br>有你`
            : free <= 0 ? `<b>${S.going} 人去</b><br>满了${S.queued ? ` · 你排第 ${S.waiting + 1}` : S.waiting ? ` · ${S.waiting} 人在排队` : ''}`
              : `<b>${S.going} 人去</b><br>还有 ${free} 个位子`;
      let h;
      if (state === 'ended' || state === 'cancelled') {
        h = `<button class="wb"${at({ push: 'club-calendar' })}>看下一场</button><p>${state === 'ended' ? '这场已经结束' : '已付的钱原路退回'}</p>`;
      } else if (S.mine) {
        h = `<div class="two"><button class="wb g"${at(X.calSheet())}>${ic('cal')}加到日历</button><button class="wb g"${X.share({ title: EV.title, sub: `${EV.club} · ${EV.when}`, img: EV.img })}>${ic('share')}叫朋友</button></div><button class="tb2" data-cev="no">不去了</button>`;
      } else if (S.queued) {
        h = `<button class="wb off" disabled>在排队 · 第 ${S.waiting + 1} 位</button><button class="tb2" data-cev="unqueue">不排了</button>`;
      } else if (free <= 0) {
        h = `<button class="wb" data-cev="queue">排队候补</button><p>有人不去了，按顺序补上</p>`;
      } else if (state === 'paid') {
        h = `<button class="wb" data-cev="pay">我去 · ${EV.price}</button><p>${EV.refundBy} 前不去，钱全退</p>`;
      } else {
        h = `<button class="wb" data-cev="${state === 'signed-out' ? 'login' : 'go'}">我去</button><p>回复即同意《用户协议》《隐私政策》</p>`;
      }
      /* the server said no: one line, nothing else changes */
      a.innerHTML = (S.refused ? '<p class="rf" role="status">没成，再试一次</p>' : '') + h;
    };
    draw(false);
    const yes = () => { S.mine = true; S.going += 1; draw(!reduce()); P.haptic && P.haptic('success'); };
    a.addEventListener('click', (e) => {
      const b = e.target.closest('[data-cev]'); if (!b) return;
      const k = b.dataset.cev;
      S.refused = false; const rf = a.querySelector('.rf'); if (rf) rf.remove();
      if (k === 'go') ask(b).then(yes);
      else if (k === 'login') confirm('login', { title: '登录后回复', msg: '登录完回到这一页', ok: '登录' }, () => P.nav.push('login', { back: 'club-event' }));
      else if (k === 'pay') confirm('pay', { title: `支付 ${EV.price}`, msg: `${X.cn() ? '微信支付' : 'Apple Pay'} · ${EV.refundBy} 前不去，钱全退`, ok: '支付' }, () => { S.paid = true; ask(b, 900).then(yes); });
      else if (k === 'queue') ask(b).then(() => { S.queued = true; draw(false); });
      else if (k === 'unqueue') ask(b).then(() => { S.queued = false; draw(false); });
      else if (k === 'no') {
        /* with people waiting, the server gives the place to the first of them: the count stays, the queue shrinks */
        const undo = () => ask(b).then(() => { S.mine = false; if (S.waiting) S.waiting -= 1; else S.going -= 1; draw(false); });
        if (S.paid) confirm('nopay', { title: '不去了？', msg: `${EV.price} 原路退回`, ok: '不去了', danger: true }, undo);
        else if (S.waiting) confirm('nowait', { title: '不去了？', msg: '位子会给排队的第一个人，不能再要回来', ok: '不去了', danger: true }, undo);
        else undo();
      }
    });
  }

  /* =================================== arrival =================================== */
  const ANS = {
    ready: { bh: '到了就按住', bs: '只在按下时看一次位置，不保存', ft: 'code' },
    wait: { bh: '正在确认', bs: '' },
    yes: { bh: '你到了', bs: `${EV.arrivedAt} · 第 ${EV.visits} 次亲临现场`, btn: ['看安排', { push: 'topic-detail', params: { via: 'session' }, pstate: 'club-session' }], nt: '放进护照了' },
    far: { bh: '还差 1.2 公里', bs: `集合点在${EV.place}`, btn: ['去集合点', { toast: '已在地图中打开' }], ft: 'code' },
    early: { bh: `${EV.open} 起可以盖章`, bs: `${EV.when} 开始`, ft: 'none' },
    noloc: { bh: '没有位置权限', bs: '用领队手机上的码也能盖章', btn: ['输入领队的码', { cevst: 'code' }], ft: 'settings' },
    unclear: { bh: '位置不准', bs: '用领队手机上的码也能盖章', btn: ['输入领队的码', { cevst: 'code' }], ft: 'none' },
    ended: { bh: '活动已经结束', bs: '不能再盖章了', btn: ['看下一场', { push: 'club-calendar' }], ft: 'none', dim: 1 },
    notin: { bh: '你还没报名', bs: '报了名的人才能盖章', btn: ['看邀请', { push: 'club-event' }], ft: 'none', dim: 1 },
    offline: { bh: '没连上网', bs: '还没盖章，有网了再按一次', btn: ['再试一次', { cev: 'retry' }], ft: 'code' },
    signedout: { bh: '登录后盖章', bs: '盖章要知道是你', btn: ['登录', { push: 'login', params: { back: 'meetup-checkin' } }], ft: 'none', dim: 1 },
  };
  const STATE_ANS = { arrive: 'ready', normal: 'ready', near: 'ready', stamped: 'yes', checked: 'yes', 'too-far': 'far', early: 'early', 'no-location': 'noloc', ended: 'ended', 'not-signed-up': 'notin', offline: 'offline', loading: 'wait', 'signed-out': 'signedout' };

  function arrHTML(state) {
    const k = STATE_ANS[state] || 'ready'; const A = ANS[k];
    return `<div class="cev arr${k === 'yes' ? ' ok' : ''}${A.dim ? ' dim' : ''}" data-ans="${k}">
      <div class="topx">${xb('x', '关闭', 'data-back')}${xb('dots', '更多', at({ asheet: { items: [{ t: '看邀请', push: 'club-event' }, { t: '分享', sheet: 'share' }, { t: '举报', push: 'report' }] } }))}</div>
      <div class="card"><b>${esc(EV.title)}</b><small>${esc(EV.place)}</small></div>
      <button class="stp" aria-label="${k === 'yes' ? '已盖章' : '按住盖章，表示到了'}"${k === 'yes' || A.dim ? ' data-done="1"' : ''}>
        <svg viewBox="0 0 224 224" aria-hidden="true"><circle cx="112" cy="112" r="109.8" stroke="#3a3a3c"/><circle class="p" cx="112" cy="112" r="109.8" stroke="#fff" stroke-dasharray="690" stroke-dashoffset="${k === 'wait' ? 0 : 690}" stroke-linecap="round"/></svg>
        <span class="med out" aria-hidden="true"><span>${EV.seal}</span></span><span class="med in2" aria-hidden="true"><span>${EV.seal}</span><em>${EV.stampLine}</em></span></button>
      ${k === 'ready' || k === 'offline' || k === 'far' ? '<button class="cev-sr" data-cev="tap">盖章</button>' : ''}
      <div class="tx3" aria-live="polite"><div class="bh">${A.bh}</div><div class="bs">${A.bs}</div></div>
      <div class="ft3">${foot(A)}</div></div>`;
  }
  function foot(A) {
    let h = '';
    if (A.btn) h += `<button class="wb"${at(A.btn[1].cevst ? { cevst: A.btn[1].cevst } : A.btn[1].cev ? { cev: A.btn[1].cev } : A.btn[1])}>${A.btn[0]}</button>`;
    if (A.nt) h += `<p class="nt">${A.nt}</p>`;
    if (A.ft === 'code') h += `<button class="tb2"${at({ cevst: 'code' })}>没信号？输入领队的码</button>`;
    if (A.ft === 'settings') h += `<button class="tb2"${at({ toast: '已打开系统设置' })}>去设置里打开定位</button>`;
    return h;
  }

  function bindArr(root) {
    const R = root.querySelector('.cev.arr'); if (!R) return;
    const b = R.querySelector('.stp'); const ring = R.querySelector('.stp circle.p');
    const say = (k) => {
      const A = ANS[k]; R.dataset.ans = k;
      R.querySelector('.bh').textContent = A.bh; R.querySelector('.bs').textContent = A.bs; R.querySelector('.ft3').innerHTML = foot(A);
    };
    const reset = () => { delete b.dataset.done; ring.style.strokeDashoffset = 690; b.style.setProperty('--k', 0); };
    /* the position is read once, then the server answers; the stamp drops only on its yes */
    const check = () => {
      if (b.dataset.done) return; b.dataset.done = '1'; ring.style.strokeDashoffset = 0; say('wait'); b.setAttribute('aria-busy', 'true');
      const sr = R.querySelector('.cev-sr'); if (sr) sr.disabled = true;
      ask(null, 900).then(() => {
        b.removeAttribute('aria-busy'); R.classList.add('ok'); say('yes'); b.setAttribute('aria-label', '已盖章'); if (sr) sr.remove();
        P.haptic && P.haptic('success');
      });
    };
    hold(b, (k) => { ring.style.strokeDashoffset = 690 * (1 - k); b.style.setProperty('--k', k); }, check);
    R.addEventListener('click', (e) => {
      const t = e.target.closest('[data-cev],[data-cevst]'); if (!t) return;
      if (t.dataset.cevst) { P.nav.setState(t.dataset.cevst); return; }
      if (t.dataset.cev === 'tap') check();
      if (t.dataset.cev === 'retry') { reset(); say('ready'); }
    });
  }
  /* press and hold: fills while held, springs back when released; Space / Enter work too */
  function hold(b, step, done) {
    let t0 = 0; let raf; let on = false; const D = 800;
    const run = (t) => { const k = Math.min(1, (t - t0) / D); step(k); if (k < 1) raf = requestAnimationFrame(run); else { on = false; done(); } };
    const down = () => { if (on || b.dataset.done) return; on = true; t0 = performance.now(); raf = requestAnimationFrame(run); };
    const up = () => { if (!on) return; on = false; cancelAnimationFrame(raf); step(0); };
    b.addEventListener('pointerdown', down); ['pointerup', 'pointerleave', 'pointercancel'].forEach((e) => b.addEventListener(e, up));
    b.addEventListener('keydown', (e) => { if ((e.key === ' ' || e.key === 'Enter') && !e.repeat) { e.preventDefault(); down(); } });
    b.addEventListener('keyup', up); b.addEventListener('contextmenu', (e) => e.preventDefault());
  }

  /* ---------- six characters ---------- */
  const AB = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  const clean = (s) => String(s || '').toUpperCase().replace(/[\s-]/g, '').split('').filter((c) => AB.includes(c)).join('').slice(0, 6);
  function codeHTML(state) {
    const wrong = state === 'wrong-code';
    return `<div class="cev cod${wrong ? ' bad' : ''}">
      <div class="topx">${xb('back', '返回', at({ cevst: 'arrive' }))}</div>
      <div class="mini" aria-hidden="true"><b>${EV.seal}</b></div>
      <div class="tx3"><div class="bh" style="text-align:center" aria-live="polite">${wrong ? '码不对' : '领队手机上的码'}</div>
        ${wrong ? '<div class="bs" style="text-align:center">再看一眼领队的手机</div>' : ''}
        <label class="six"><input class="cev-in" autocomplete="off" autocapitalize="characters" spellcheck="false" inputmode="text" maxlength="20" aria-label="领队的六位码" value="${wrong ? 'K7Q3ZD' : ''}"><span class="cells" aria-hidden="true"></span></label></div>
      <div class="go"><button class="wb off" disabled>盖章</button></div>
      <div class="kbd" aria-hidden="true"></div></div>`;
  }
  function bindCode(root, state) {
    const R = root.querySelector('.cev.cod'); if (!R) return;
    const inp = R.querySelector('.cev-in'); const cells = R.querySelector('.cells'); const go = R.querySelector('.go .wb'); const kb = R.querySelector('.kbd');
    kb.innerHTML = ['23456789', 'QWERTYUP', 'ASDFGHJK', 'ZXCVBNM'].map((r, i) => `<div>${[...r].map((k) => `<button tabindex="-1" data-k="${k}">${k}</button>`).join('')}${i === 3 ? `<button tabindex="-1" class="w" data-k="<" aria-label="删除">${ic('del')}</button>` : ''}</div>`).join('');
    let wrong = state === 'wrong-code';
    const draw = () => {
      const v = clean(inp.value); if (inp.value !== v) inp.value = v;
      cells.innerHTML = [0, 1, 2, 3, 4, 5].map((i) => `<span class="${v[i] ? 'f' : i === v.length ? 'c' : ''}">${v[i] || ''}</span>`).join('');
      R.querySelector('.mini').style.setProperty('--n', v.length / 6);
      const ready = v.length === 6 && !wrong; go.disabled = !ready; go.classList.toggle('off', !ready);
    };
    const edit = () => { if (wrong) { wrong = false; R.classList.remove('bad'); R.querySelector('.bh').textContent = '领队手机上的码'; const s = R.querySelector('.tx3 .bs'); if (s) s.remove(); } draw(); };
    inp.addEventListener('input', edit);
    kb.addEventListener('pointerdown', (e) => e.preventDefault());
    kb.addEventListener('click', (e) => {
      const k = e.target.closest('[data-k]'); if (!k) return;
      inp.value = k.dataset.k === '<' ? clean(inp.value).slice(0, -1) : clean(inp.value + k.dataset.k); edit();
    });
    go.addEventListener('click', () => ask(go, 900).then(() => P.nav.setState('stamped')));
    draw();
  }

  /* ---------- the page ---------- */
  const render = (page) => ({ state }) => {
    if (page === 'club-event' && INV.includes(state)) return invHTML(state);
    if (state === 'code' || state === 'wrong-code') return codeHTML(state);
    if (state === 'no-app') {
      return `<div class="cev arr dim noapp"><div class="topx">${xb('x', '关闭', 'data-back')}</div><div class="card"><b>${esc(EV.title)}</b><small>${esc(EV.place)}</small></div>
        <div class="stp" aria-hidden="true"><svg viewBox="0 0 224 224"><circle cx="112" cy="112" r="109.8" stroke="#3a3a3c"/></svg><span class="med out"><span>${EV.seal}</span></span></div>
        <div class="tx3"><div class="bh">在城瘾 App 里盖章</div><div class="bs">网页里不能盖章</div></div><div class="ft3"><button class="wb"${at({ toast: '正在打开 App Store' })}>下载城瘾</button></div></div>`;
    }
    return arrHTML(state);
  };
  const bind = (page) => (root, ctx) => {
    root.classList.add('cev-root');
    const st = ctx.state;
    root.addEventListener('click', (e) => { const t = e.target.closest('.cev.cod [data-cevst], .cev.noapp [data-cevst]'); if (t) P.nav.setState(t.dataset.cevst); });
    if (page === 'club-event' && INV.includes(st)) return bindInv(root, st);
    if (st === 'code' || st === 'wrong-code') return bindCode(root, st);
    if (st !== 'no-app') bindArr(root);
  };
  const guests = () => ({ tall: true, title: '谁会去', sub: EV.title, html: `<div class="group bc-gl">${X.PEOPLE.slice(0, EV.going).map((n, i) => `<div class="cell"${at({ push: 'friend-profile', params: { name: n } })} role="button"><img class="avatar" src="${X.AV[i % X.AV.length]}" width="40" height="40" alt=""><div class="tx"><b>${esc(n)}</b>${i === 0 ? '<span>领队</span>' : ''}</div></div>`).join('')}</div>` });

  const reg = (def) => { P.page(def); const i = P.order.indexOf(def.id); const j = P.order.lastIndexOf(def.id); if (i !== j) P.order.splice(j, 1); };
  reg({
    id: 'club-event', title: '活动邀请页', area: '俱乐部 · 聚会（新）', route: null, nav: false, dark: true,
    states: INV.slice(0, 9).concat(ARR, ['loading', 'signed-out']),
    render: render('club-event'), bind: bind('club-event'), sheets: { 'cev-guests': guests },
  });
  const ckStates = ['normal', 'near', 'checked', 'early', 'no-location', 'no-app', 'leader'].concat(ARR, ['ended', 'loading', 'signed-out']);
  reg({
    id: 'meetup-checkin', title: '到场签到', area: '俱乐部 · 聚会（新）', route: null, dark: true,
    states: ckStates,
    nav: (ctx) => (ctx && ctx.state === 'leader' ? (typeof OLD_CK.nav === 'function' ? OLD_CK.nav(ctx) : OLD_CK.nav) : false),
    render: (ctx) => (ctx.state === 'leader' ? OLD_CK.render(ctx) : render('meetup-checkin')(ctx)),
    bind: (root, ctx) => (ctx.state === 'leader' ? OLD_CK.bind && OLD_CK.bind(root, ctx) : bind('meetup-checkin')(root, ctx)),
    sheets: Object.assign({}, OLD_CK.sheets || {}, { 'cev-guests': guests }),
  });
  Object.assign(P.stateNames || {}, { 'going-full': '我去 · 满员', refused: '没成', arrive: '盖章', stamped: '已盖章', 'too-far': '太远', code: '输入码', 'wrong-code': '码不对', 'not-signed-up': '没报名' });

  /* ---------- look (spec r4-phones #ev, scoped under .cev) ---------- */
  const css = document.createElement('style');
  css.textContent = `
.cev-root{background:#000!important;overflow:hidden!important}
.cev{position:absolute;inset:0;background:#000;color:#fff;font-family:-apple-system,"PingFang SC",sans-serif;overflow:hidden}
.cev button{font:inherit;-webkit-tap-highlight-color:transparent;transition:transform .16s cubic-bezier(.2,.8,.2,1)}
.cev button:active{transform:scale(.97)}
.cev :focus-visible{outline:2px solid #fff;outline-offset:2px}
.cev .cev-i{width:20px;height:20px;stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
.cev .topx{position:absolute;left:14px;right:14px;top:52px;z-index:7;display:flex;justify-content:space-between}
.cev .xb{width:38px;height:38px;border-radius:50%;background:rgba(30,30,32,.62);backdrop-filter:blur(16px);-webkit-backdrop-filter:blur(16px);color:#fff;border:0;display:flex;align-items:center;justify-content:center;cursor:pointer;flex:0 0 auto;padding:0}
.cev .xb .cev-i{width:19px;height:19px}
.cev .wb{height:54px;border-radius:27px;background:#fff;color:#000;font-weight:600;font-size:16.5px;display:flex;align-items:center;justify-content:center;gap:8px;border:0;width:100%;cursor:pointer}
.cev .wb.g{background:rgba(60,60,64,.72);color:#fff}
.cev .wb.off{background:#2c2c2e;color:#a1a1a6;cursor:default}
.cev .tb2{border:0;background:none;color:#a1a1a6;font-size:15px;height:44px;width:100%;cursor:pointer}
.cev .bh{font-size:29px;font-weight:750;letter-spacing:-.015em;line-height:1.16}
.cev .bs{color:#a1a1a6;font-size:15px;margin-top:5px;line-height:1.5;font-variant-numeric:tabular-nums;min-height:22px}
.cev .nt{color:#a1a1a6;font-size:15px;height:44px;display:flex;align-items:center;justify-content:center;margin:0}
.cev-spin{width:20px;height:20px;border-radius:50%;border:2.5px solid currentColor;border-right-color:transparent;animation:cev-rot .8s linear infinite;opacity:.7}
@keyframes cev-rot{to{transform:rotate(360deg)}}
.cev-sr{position:absolute!important;width:1px;height:1px;padding:0;margin:-1px;overflow:hidden;clip:rect(0 0 0 0);border:0}
/* invitation: black and white until you say you are going */
.cev.ev .bg{position:absolute;left:0;right:0;top:0;height:492px;-webkit-mask:linear-gradient(180deg,#000 52%,transparent 97%);mask:linear-gradient(180deg,#000 52%,transparent 97%);background:url(${EV.img}) 34% 50%/cover;filter:grayscale(1) contrast(1.06) brightness(.78);transition:filter 1.1s cubic-bezier(.3,.7,.2,1),transform 1.6s cubic-bezier(.2,.8,.2,1);transform:scale(1.05)}
.cev.ev.on .bg{filter:none;transform:none}
.cev.ev .bgf{position:absolute;left:0;right:0;top:0;height:476px;background:linear-gradient(180deg,rgba(0,0,0,.42),rgba(0,0,0,0) 24%,rgba(0,0,0,0) 50%,rgba(0,0,0,.5) 84%,rgba(0,0,0,0))}
.cev.ev .evb{position:absolute;left:18px;right:18px;bottom:22px;z-index:5}
.cev.ev .wd{display:inline-block;padding:4px 11px;border-radius:13px;background:rgba(255,255,255,.16);backdrop-filter:blur(10px);-webkit-backdrop-filter:blur(10px);font-size:13.5px;font-weight:600;margin-bottom:8px}
.cev.ev .hst{font-size:14px;color:#d6d6da}
.cev.ev h3{font-size:46px;font-weight:800;letter-spacing:-.03em;line-height:1.06;margin:3px 0 10px}
.cev.ev .wn{font-size:18px;font-weight:600;font-variant-numeric:tabular-nums}
.cev.ev .wr{display:inline-flex;align-items:center;gap:5px;font-size:15px;color:#c9c9ce;margin-top:3px;background:none;border:0;padding:0;min-height:32px;cursor:pointer}
.cev.ev .wr .cev-i{width:17px;height:17px}
.cev .fcr{display:flex;align-items:center;gap:11px;margin:15px 0 18px;height:40px;border:0;background:none;color:#fff;padding:0;text-align:left;cursor:pointer}
.cev .fc{display:flex;flex:0 0 auto}
.cev .fc i,.cev .fc b{width:38px;height:38px;border-radius:50%;margin-left:-11px;box-shadow:0 0 0 2.5px #000;background:#2c2c2e center/cover;font-style:normal;font-size:14px;font-weight:600;display:flex;align-items:center;justify-content:center}
.cev .fc i:first-child{margin-left:0}.cev .fc b{background:#2c2c2e;color:#d6d6da;font-size:13px}
.cev .fc .me{background:#fff;color:#000}
.cev .fc .me.in{animation:cev-mein .62s cubic-bezier(.2,.9,.25,1.12) both}
@keyframes cev-mein{0%{transform:translateY(74px) scale(1.5);opacity:0}55%{opacity:1}100%{transform:none}}
.cev .wh{font-size:14.5px;color:#c9c9ce;line-height:1.35}.cev .wh b{color:#fff;font-size:16.5px;font-weight:650;font-variant-numeric:tabular-nums}
.cev .act .rf{font-size:15px;font-weight:600;color:#fff;text-align:center;margin:0 0 10px}
.cev .act{min-height:98px}.cev .act p{font-size:12px;color:#8e8e93;text-align:center;margin:12px 0 0}
.cev .two{display:flex;gap:9px}.cev .two .wb{font-size:15.5px}
.cev.ev.ld .bg{background:#1c1c1e;filter:none}
.cev .sk{display:block;height:16px;border-radius:8px;background:#1c1c1e;margin-top:12px;animation:cev-pulse 1.4s ease-in-out infinite}
.cev .sk.h{height:44px}.cev .sk.b{height:54px;border-radius:27px;margin-top:40px}
@keyframes cev-pulse{50%{opacity:.5}}
.cev.ev.er .mid{position:absolute;left:18px;right:18px;top:300px;text-align:center}.cev.ev.er .wb{margin-top:28px}
/* arrival: a card and the metal stamp */
.cev .med{border-radius:50%;position:relative;display:flex;align-items:center;justify-content:center;font-weight:800;color:#2f3236;background:radial-gradient(circle at 32% 26%,#ffffff 0,#e9ebee 18%,#b9bdc3 46%,#8e939a 62%,#d6d9dd 78%,#73787f 100%);box-shadow:inset 0 0 0 2px rgba(255,255,255,.55),inset 0 -6px 14px rgba(0,0,0,.35),0 8px 22px rgba(0,0,0,.55)}
.cev .med:before{content:"";position:absolute;inset:9%;border-radius:50%;border:1.5px solid rgba(60,64,70,.45);box-shadow:inset 0 1px 0 rgba(255,255,255,.7)}
.cev .med span{text-shadow:0 1px 0 rgba(255,255,255,.75),0 -1px 0 rgba(0,0,0,.25);font-family:"Songti SC","STSong",serif;position:relative}
.cev.arr .card{position:absolute;left:26px;right:26px;top:104px;height:262px;border-radius:28px;background:url(${EV.img}) 34% 50%/cover}
.cev.arr .card:after{content:"";position:absolute;inset:0;border-radius:28px;background:linear-gradient(180deg,rgba(0,0,0,.05) 30%,rgba(0,0,0,.62))}
.cev.arr.dim .card{filter:grayscale(1) brightness(.8)}
.cev.arr .card b{position:absolute;left:20px;top:18px;font-size:22px;font-weight:750;z-index:1;text-shadow:0 1px 12px rgba(0,0,0,.5)}
.cev.arr .card small{position:absolute;left:20px;top:48px;font-size:14px;z-index:1;text-shadow:0 1px 10px rgba(0,0,0,.6)}
.cev.arr .stp{position:absolute;left:50%;top:262px;width:224px;height:224px;margin-left:-112px;border:0;background:none;padding:0;border-radius:50%;cursor:pointer;touch-action:none;user-select:none;-webkit-user-select:none;z-index:4}
.cev.arr.dim .stp{cursor:default;opacity:.55}
.cev.arr .stp svg{position:absolute;inset:0;width:224px;height:224px;transform:rotate(-90deg)}
.cev.arr .stp circle{fill:none;stroke-width:5}
.cev.arr .stp .med{position:absolute;inset:14px;font-size:84px;transform:scale(calc(1 - var(--k,0)*.05))}
.cev.arr .stp .med.out{background:rgba(12,12,13,.94);box-shadow:none;color:#f2f2f4;border:1.5px solid #5a5a5e}.cev.arr .stp .med.out:before{border-color:#3a3a3c;box-shadow:none}
.cev.arr .stp .med.out span{color:#f2f2f4;text-shadow:none;font-weight:800}
.cev.arr .stp .med.in2{opacity:0}
.cev.arr.ok .stp .med.out,.cev.arr.ok .stp svg{opacity:0}
.cev.arr.ok .stp .med.in2{opacity:1;animation:cev-drp .5s cubic-bezier(.3,1.5,.5,1) both;transform:rotate(-8deg)}
@keyframes cev-drp{0%{transform:rotate(-8deg) scale(1.55);opacity:0}45%{opacity:1}100%{transform:rotate(-8deg) scale(1)}}
.cev.arr .med em{position:absolute;left:0;right:0;bottom:31px;text-align:center;font-style:normal;font-size:12.5px;font-weight:700;letter-spacing:.04em;font-family:-apple-system,sans-serif;color:#3c4046}
.cev.arr .tx3{position:absolute;left:18px;right:18px;top:508px;text-align:center}
.cev.arr .ft3{position:absolute;left:18px;right:18px;bottom:20px;display:flex;flex-direction:column;gap:4px}
/* six characters: one real text field drawn as six cells; the keys stand in for the system keyboard */
.cev .six{display:block;position:relative;margin-top:18px;cursor:text}
.cev .six .cells{display:grid;grid-template-columns:repeat(6,1fr);gap:7px}
.cev .six .cells span{height:56px;border-radius:15px;background:#1c1c1e;display:flex;align-items:center;justify-content:center;font:700 27px "SF Mono",Menlo,monospace}
.cev .six .cells .f{background:#fff;color:#000}
.cev .six .cev-in:focus-visible+.cells .c,.cev .six .cells .c{box-shadow:inset 0 0 0 2px #fff}
.cev .six .cev-in{position:absolute;inset:0;opacity:0;width:100%;height:100%;border:0;font-size:16px;caret-color:transparent}
.cev.cod.bad .six .cells .f{background:#3a3a3c;color:#fff;box-shadow:inset 0 0 0 2px #8e8e93}
.cev.cod.bad .six{animation:cev-shk .36s cubic-bezier(.3,.7,.4,1)}
@keyframes cev-shk{20%{transform:translateX(-8px)}50%{transform:translateX(7px)}80%{transform:translateX(-3px)}}
.cev .kbd{position:absolute;left:0;right:0;bottom:0;background:#161618;padding:9px 4px 28px;display:flex;flex-direction:column;gap:8px}
.cev .kbd div{display:flex;gap:5px;justify-content:center}
.cev .kbd button{height:41px;flex:0 0 33px;border:0;border-radius:8px;background:#4a4a4d;color:#fff;font:500 19px -apple-system,sans-serif;padding:0;cursor:pointer}
.cev .kbd button:active{background:#8a8a8e}.cev .kbd .w{flex:0 0 48px;background:#2f2f32;display:flex;align-items:center;justify-content:center}
.cev.cod .tx3{position:absolute;left:18px;right:18px;top:234px}
.cev.cod .go{position:absolute;left:18px;right:18px;bottom:236px}
.cev.cod .bh{font-size:25px}
.cev .mini{position:absolute;left:50%;top:98px;width:118px;height:118px;margin-left:-59px;border-radius:50%;background:conic-gradient(#fff calc(var(--n,0)*360deg),#2c2c2e 0);transition:background .2s;display:flex;align-items:center;justify-content:center}
.cev .mini b{width:108px;height:108px;border-radius:50%;background:#0b0b0c;display:flex;align-items:center;justify-content:center;font:800 46px "Songti SC","STSong",serif;box-shadow:inset 0 0 0 7px #0b0b0c,inset 0 0 0 8px #3a3a3c}
@media(prefers-reduced-motion:reduce){.cev *{animation:none!important;transition-duration:.01ms!important}}
.phone.reduce-motion .cev *{animation:none!important;transition-duration:.01ms!important}
`;
  document.head.appendChild(css);
})(window.Proto);
