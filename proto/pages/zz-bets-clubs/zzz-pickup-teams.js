/* ui2-1222 · round 5 · find teammates (spec: handoff/ui2-1222/r5-phones.html #tm, phones 1-3).
   Every team is a round table seen from above. Joining a public team is a request: my face sits down black and white
   with a dashed ring, and gets its colour only when the (simulated) server says the leader agreed.
   Registers pickup-teams again; every old state id still opens. Names, numbers and distances are samples. */
(function (P) {
  'use strict';
  const X = P.bcc; const { esc, at } = X;
  const OLD = P.pages['pickup-teams'] || {};

  /* ---------- sample answers of /api/team/nearby (title, leader, people, size, distance; no faces, no tags) ---------- */
  const GAME = { t: '外滩夜行', when: '周五 19:30' };
  const TEAMS = [
    { n: '慢慢走拍照队', l: '小鹿', h: 2, s: 4, m: 320 },
    { n: '冲榜小分队', l: 'Leo', h: 3, s: 4, m: 450, taken: true },
    { n: '下班顺路组', l: '豆豆', h: 2, s: 3, m: 600 },
    { n: '就两个人', l: '阿哲', h: 1, s: 2, m: 780, refuse: true },
    { n: '老码头集合', l: 'Momo', h: 4, s: 4, m: 820 },
  ];
  /* faces come from /info only once I am in */
  const MATES = [{ n: '小鹿', f: 'assets/clubs-b/memoji-1.webp' }, { n: '阿哲', f: 'assets/clubs-b/memoji-3.webp' }, { n: '林夏', f: 'assets/clubs-b/memoji-2.webp' }];
  const CODE = '7K3Q9M'; const WRONG = 'K7Q3ZD';
  const SAFE = [['people', '第一次见面，约在集合点等人多的公共场所'], ['ticket', '不要转账、代买票或私下交易'], ['warn', '感觉不对就点「举报」，城瘾安全团队 24 小时处理'], ['clock', '队伍只在这一场游戏里有效，结束后自动解散']];

  const SVG = {
    back: '<path d="M15 5l-7 7 7 7"/>', x: '<path d="M6 6l12 12M18 6L6 18"/>', check: '<path d="M5 12.5l4.5 4.5L19 7"/>',
    plus: '<path d="M12 5.5v13M5.5 12h13"/>', dots: '<path d="M5.5 12h.01M12 12h.01M18.5 12h.01" stroke-width="3"/>',
    key: '<rect x="3.5" y="6" width="17" height="12" rx="3"/><path d="M7.5 12h.1M12 12h.1M16.5 12h.1"/>',
    per: '<circle cx="12" cy="8.5" r="3.6"/><path d="M5 19.5c.8-3.8 3.5-5.5 7-5.5s6.2 1.7 7 5.5"/>',
    chat: '<path d="M5.5 5.5h13A1.5 1.5 0 0120 7v8.5a1.5 1.5 0 01-1.5 1.5H11l-4.5 3.5V17h-1A1.5 1.5 0 014 15.5V7a1.5 1.5 0 011.5-1.5z"/>',
    share: '<path d="M12 15V4M8 7.5L12 3.5l4 4M6.5 11H6a1.5 1.5 0 00-1.5 1.5V18A1.5 1.5 0 006 19.5h12a1.5 1.5 0 001.5-1.5v-5.5A1.5 1.5 0 0018 11h-.5"/>',
    qr: '<rect x="4" y="4" width="6.5" height="6.5" rx="1.5"/><rect x="13.5" y="4" width="6.5" height="6.5" rx="1.5"/><rect x="4" y="13.5" width="6.5" height="6.5" rx="1.5"/><path d="M14 14h2v2M20 14v6M14 20h2.5"/>',
  };
  const ic = (n) => `<svg class="pickup-teams-i" viewBox="0 0 24 24" aria-hidden="true">${SVG[n]}</svg>`;
  const xb = (n, label, extra) => `<button class="xb" aria-label="${label}" ${extra || ''}>${ic(n)}</button>`;
  const dist = (m) => (m >= 1000 ? `${(m / 1000).toFixed(1)} 公里` : `${m} 米`);
  const missing = (k) => (k > 0 ? `还差 ${k} 人` : '人齐了');
  const reduce = () => !!document.querySelector('.phone.reduce-motion') || matchMedia('(prefers-reduced-motion: reduce)').matches;

  /* ---------- the simulated server: every change waits for its answer ---------- */
  /* resolves true when the server answered, false when the request did not get through (the panel's 断网 switch) */
  const offline = () => { const ph = document.getElementById('phone'); return !!(ph && ph.classList.contains('offline')); };
  const ask = (btn, ms) => new Promise((res) => {
    if (btn) { btn.disabled = true; btn.setAttribute('aria-busy', 'true'); btn.dataset.label = btn.innerHTML; btn.innerHTML = '<span class="pickup-teams-spin" aria-hidden="true"></span>'; }
    setTimeout(() => { if (btn && btn.isConnected) { btn.disabled = false; btn.removeAttribute('aria-busy'); btn.innerHTML = btn.dataset.label; } res(!offline()); }, ms || 700);
  });
  const FAIL = '没成，再试一次';
  const failLine = (on) => (on ? `<p class="pickup-teams-err" role="alert">${FAIL}</p>` : '');
  /* show or clear the failure line just above an element */
  const sayFail = (el, on) => {
    const prev = el && el.parentNode && el.parentNode.querySelector(':scope > .pickup-teams-err'); if (prev) prev.remove();
    if (on && el) el.insertAdjacentHTML('beforebegin', failLine(true));
  };
  const OK = {};
  document.addEventListener('click', (e) => {
    const b = e.target.closest('[data-pktok]'); if (!b) return;
    const f = OK[b.dataset.pktok]; P.closeOverlays(); if (f) setTimeout(f, 160);
  });
  const confirm = (key, cfg, fn) => { OK[key] = fn; P.openDialog(Object.assign({ alert: true, then: { pktok: key } }, cfg)); };

  /* ---------- one table: size, taken, me, state. Seat positions from one function ---------- */
  /* 4: the corners, 3: a triangle (one on top), 2: opposite (top and bottom) */
  const seat = (i, n) => { const a = ((n === 4 ? -135 : -90) + i * 360 / n) * Math.PI / 180; return [+Math.cos(a).toFixed(3), +Math.sin(a).toFixed(3)]; };
  const pos = (i, n) => { const [x, y] = seat(i, n); return `--x:${x};--yy:${y}`; };
  /* st: '' open · 'wt' I asked · 'ok' I am in · 'no' the leader said no. Faces are known only once I am in. */
  const table = (t, st, mid) => {
    let h = `<div class="d">${mid || `<span>${esc(t.n)}</span>`}</div>`;
    const mine = st === 'wt' || st === 'ok';
    for (let i = 0; i < t.s; i++) {
      const me = mine && i === t.h; const on = i < t.h;
      const next = i === t.h && (st === '' || st === 'no');
      const cls = me ? `me${st === 'wt' ? ' wt' : ''}` : on ? (st === 'ok' ? `m${i % 3 + 1}` : i === 0 ? 'l' : '') : `e${next ? ' nx' : ''}`;
      const inner = me || (on && st === 'ok') ? '' : on ? (i === 0 ? esc(t.l[0]) : ic('per')) : next ? ic('plus') : '';
      h += `<i class="c ${cls}" style="${pos(i, t.s)}">${inner}</i>${me ? `<i class="rg" style="${pos(i, t.s)}"></i>` : ''}`;
    }
    return h;
  };

  /* ---------- what the server last said, kept while the page is open ---------- */
  let S = null; let keep = false;
  /* what /api/team/my says about me: null, { k: 'lead' } or { k: 'in', t: table index }. Only real actions change it. */
  let HAVE = null;
  const go = (state) => { keep = true; P.nav.setState(state); };
  const fresh = (state) => ({
    teams: state === 'all-full' ? TEAMS.map((t) => Object.assign({}, t, { h: t.s }))
      : state === 'empty' ? [] : TEAMS.map((t, i) => Object.assign({}, t, state === 'just-full' && i === 1 ? { h: t.s } : {})),
    cur: ['table', 'asking', 'refused', 'joined', 'failed'].includes(state) ? 0 : state === 'just-full' ? 1 : null,
    st: state === 'asking' ? 'wt' : state === 'joined' ? 'ok' : state === 'refused' ? 'no' : state === 'just-full' ? 'full' : '',
    err: state === 'failed',
    verified: state !== 'unverified',
    mine: { n: '慢慢走拍照队', s: 4, h: 2, ask: ['阿哲'] },
  });

  /* ================================ the floor of tables ================================ */
  const head = () => `<div class="ttl"><div class="bh">找队友</div><div class="bs">${GAME.t} · ${GAME.when}</div></div>`;
  const top = (right) => `<div class="topx">${xb('back', '返回', 'data-back')}${right === false ? '' : xb('key', '输入加入码', 'data-pkt="code"')}</div>`;
  const tableLabel = (t, i) => {
    const full = t.h >= t.s; const me = S.cur === i && (S.st === 'wt' || S.st === 'ok');
    return `${t.n}，${t.l}带队，${t.h} 人，一共 ${t.s} 个位子，${full ? '满了' : '离你 ' + dist(t.m)}${me ? (S.st === 'wt' ? `，等${t.l}同意` : '，你在这一队') : ''}`;
  };
  const floorTables = () => S.teams.map((t, i) => {
    const full = t.h >= t.s; const st = S.cur === i && (S.st === 'wt' || S.st === 'ok') ? S.st : '';
    return `<button data-t="${i}" class="${full ? 'full' : ''}" ${full ? 'disabled' : ''} aria-label="${esc(tableLabel(t, i))}"><div class="tb" aria-hidden="true">${table(t, st)}</div><small aria-hidden="true">${full ? '满了' : dist(t.m)}</small></button>`;
  }).join('');

  const haveTeam = () => !!HAVE || S.st === 'ok';
  const mineBtn = (allFull) => (haveTeam()
    ? `<button class="wb" data-pkt="mine">${ic('per')}我的这一队</button>`
    : `<button class="wb${allFull ? '' : ' g'}" data-pkt="start">${ic('plus')}发起一队</button>`);
  function floorHTML(state) {
    const one = (bh, bs, btns, right) => `<div class="pickup-teams fl1">${top(right)}${head()}
      <div class="tb big ghost" style="--y:300px" aria-hidden="true">${table({ n: '', l: ' ', h: 0, s: 4 }, 'x')}</div><div class="mid1" aria-live="polite"><div class="bh">${bh}</div>${bs ? `<div class="bs">${bs}</div>` : ''}</div>
      <div class="bot">${btns}</div></div>`;
    if (state === 'loading') {
      return `<div class="pickup-teams" aria-busy="true">${top(false)}${head()}<div class="flr ld">${[0, 1, 2, 3].map(() => `<button disabled aria-hidden="true"><div class="tb">${table({ n: '', l: ' ', h: 0, s: 4 }, 'x')}</div></button>`).join('')}</div><span class="pickup-teams-sr" role="status">正在找附近的桌子</span></div>`;
    }
    if (state === 'error') return one('没能打开', '检查网络后再试一次', '<button class="wb" data-pkt="retry">再试一次</button>');
    if (state === 'signed-out') return one('登录后找队友', '组队要知道是你', `<button class="wb"${at({ push: 'login', params: { back: 'pickup-teams' } })}>登录</button>`, false);
    if (state === 'no-ticket') return one('先报名这一场', '持本场票才能找队友', `<button class="wb"${at({ push: 'topic-detail', params: { via: 'session' } })}>去报名</button>`);
    if (state === 'no-area') return one('看不到附近的桌子', '打开定位才能看到附近的队伍', `<button class="wb"${at({ toast: '已打开系统设置' })}>去设置里打开定位</button><button class="tb2" data-pkt="code">输入加入码</button>`);
    if (state === 'empty') return one('附近还没有队伍', '自己发起一队，附近的人能看到', `<button class="wb" data-pkt="start">${ic('plus')}发起一队</button>`);
    const allFull = S.teams.length && S.teams.every((t) => t.h >= t.s);
    return `<div class="pickup-teams fl">${top()}${head()}${allFull ? '<div class="af" role="status">都满了，可以自己发起一队</div>' : ''}
      <div class="flr">${floorTables()}</div>
      <div class="bot">${mineBtn(allFull)}</div>
      <div class="fcs" role="dialog" aria-modal="true" aria-label="一张桌子"></div></div>`;
  }

  /* ---------- one table in the middle ---------- */
  const menu = (inTeam) => at({ asheet: { items: [{ t: '安全提示', sheet: 'pk-safe' }, { t: '举报', push: 'report' }].concat(inTeam ? [{ t: '退出这一队', destructive: true, pktq: '1' }] : []) } });
  function focusHTML() {
    const t = S.teams[S.cur]; const st = S.st;
    const bh = st === 'ok' ? '你在这一队了' : st === 'wt' ? `等${esc(t.l)}同意` : st === 'no' ? '这一队没有同意' : st === 'full' ? '刚刚满了' : missing(t.s - t.h);
    const bs = st === 'ok' ? `${esc(t.l)}带队 · ${missing(t.s - t.h - 1)}` : st === 'no' || st === 'full' ? '看看别的桌子' : `${esc(t.l)}带队 · ${dist(t.m)}`;
    const act = st === 'ok' ? `<div class="two"><button class="wb g"${at({ push: 'channel-chat', params: { name: t.n } })}>${ic('chat')}群聊</button><button class="wb" data-sheet="pk-share">${ic('share')}叫朋友</button></div>`
      : st === 'wt' ? '<button class="wb g" data-pkt="undo">不等了</button>'
        : st === 'no' || st === 'full' ? '<button class="wb" data-pkt="close">回到桌子</button>'
          : '<button class="wb" data-pkt="join">加入</button>';
    return `<div class="topx">${xb('x', '关闭', 'data-pkt="close"')}${xb('dots', '更多', menu(st === 'ok'))}</div>
      <div class="tb big${st === 'ok' ? ' lit' : ''}${st === 'full' ? ' dim' : ''}" style="--y:286px" aria-hidden="true">${table(t, st === 'full' ? '' : st)}</div>
      <div class="bt5"><div class="bh" aria-live="polite">${bh}</div><div class="bs">${bs}</div>${failLine(S.err && (st === '' || st === 'wt'))}${act}</div>`;
  }

  /* ================================ my own team (leader) ================================ */
  /* my own table: the join code is read by VoiceOver (spelled out); only the seats are a picture */
  const leaderSeats = (M) => {
    let h = '';
    for (let i = 0; i < M.s; i++) h += `<i class="c ${i === 0 ? 'me' : i < M.h ? 'm' + (i === 1 ? 1 : 3) : 'e'}" style="${pos(i, M.s)}">${i < M.h ? '' : ic('plus')}</i>`;
    return h;
  };
  const leaderTable = (M) => `<div class="d"><small aria-hidden="true">加入码</small><b class="code" role="text" aria-label="加入码 ${CODE.split('').join(' ')}">${CODE}</b></div><div class="pickup-teams-seats" aria-hidden="true">${leaderSeats(M)}</div>`;
  function leaderHTML() {
    const M = S.mine; const q = M.ask[0];
    return `<div class="pickup-teams pv">
      <div class="topx">${xb('back', '返回', 'data-back')}${xb('dots', '更多', at({ asheet: { items: [{ t: '安全提示', sheet: 'pk-safe' }, { t: '举报', push: 'report' }, { t: '解散这一队', destructive: true, pktq: 'disband' }] } }))}</div>
      <div class="tb big lit" style="--y:272px">${leaderTable(M)}</div>
      <div class="bt5"><div class="bh" aria-live="polite">${missing(M.s - M.h)}</div><div class="bs">${esc(M.n)} · 你是队长</div>
        ${q ? `<div class="rq"><i aria-hidden="true"></i><b>${esc(q)}想加入</b><button class="x" data-pkt="no" aria-label="不同意${esc(q)}">${ic('x')}</button><button class="y" data-pkt="yes" aria-label="同意${esc(q)}">${ic('check')}</button></div>` : ''}
        <div class="two"><button class="wb g"${at({ push: 'channel-chat', params: { name: M.n } })}>${ic('chat')}群聊</button><button class="wb" data-sheet="pk-share">${ic('share')}叫朋友</button></div></div></div>`;
  }

  /* ================================ start a team ================================ */
  let draft = { n: '慢慢走拍照队', s: 4, pub: true, real: true };
  function startHTML() {
    const seats = [0, 1, 2, 3].map((i) => `<i class="c ${i === 0 ? 'me' : 'e'}"></i>`).join('');
    return `<div class="pickup-teams pv mk3">
      <div class="topx">${xb('x', '关闭', 'data-pkt="leave-start"')}</div>
      <div class="tb big" style="--y:262px"><div class="d"><div class="nm" contenteditable="plaintext-only" role="textbox" aria-label="队伍名字" data-ph="队伍名字" spellcheck="false">${esc(draft.n)}</div></div>${seats}</div>
      <div class="bt5">
        <div class="sgm" role="radiogroup" aria-label="几个人"><i></i>${[2, 3, 4].map((v) => `<button data-v="${v}" role="radio" aria-checked="${v === draft.s}" class="${v === draft.s ? 'on' : ''}">${v} 人</button>`).join('')}</div>
        <div class="tgs"><label>附近的人能看到<button class="sw" role="switch" data-k="pub" aria-checked="${draft.pub}" aria-label="附近的人能看到"></button></label><label>只要实名的人<button class="sw" role="switch" data-k="real" aria-checked="${draft.real}" aria-label="只要实名的人"></button></label></div>
        <button class="wb" data-pkt="create">发起</button></div></div>`;
  }

  /* ================================ join code ================================ */
  const AB = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  const clean = (s) => String(s || '').toUpperCase().replace(/[\s-]/g, '').split('').filter((c) => AB.includes(c)).join('').slice(0, 6);
  function codeHTML(state) {
    const wrong = state === 'wrong-code';
    return `<div class="pickup-teams pv cod${wrong ? ' bad' : ''}">
      <div class="topx">${xb('back', '返回', 'data-pkt="leave-code"')}</div>
      <div class="tx3"><div class="bh" aria-live="polite">${wrong ? '码不对' : '输入加入码'}</div><div class="bs">${wrong ? '再看一眼朋友给的码' : '朋友给的六位码，直接进队'}</div>
        <label class="six"><input class="pickup-teams-in" autocomplete="off" autocapitalize="characters" spellcheck="false" inputmode="text" maxlength="20" aria-label="六位加入码" value="${wrong ? WRONG : ''}"><span class="cells" aria-hidden="true"></span></label></div>
      <div class="go"><button class="wb off" data-pkt="send-code" disabled>加入</button><button class="tb2"${at({ toast: '打开扫码' })}>${ic('qr')}扫队长的二维码</button></div></div>`;
  }

  /* ================================ after the game ================================ */
  const added = {};
  function endedHTML() {
    const t = { n: '慢慢走拍照队', l: '小鹿', h: 3, s: 4 };
    let seats = `<div class="d"><span>${esc(t.n)}</span><small class="off">散了</small></div>`;
    for (let i = 0; i < t.s; i++) seats += `<i class="c ${i === t.h ? 'me' : 'm' + (i % 3 + 1)}" style="${pos(i, t.s)}"></i>`;
    return `<div class="pickup-teams pv end">
      <div class="topx">${xb('back', '返回', 'data-back')}${xb('dots', '更多', at({ asheet: { items: [{ t: '安全提示', sheet: 'pk-safe' }, { t: '举报队友', push: 'report' }] } }))}</div>
      <div class="tb big off" style="--y:236px" aria-hidden="true">${seats}</div>
      <div class="bt5"><div class="bh">散了</div><div class="bs">1:46 · 3.2 公里</div>
        <div class="pkm">${MATES.map((m) => `<div class="pkm1"><i style="background-image:url(${m.f})" aria-hidden="true"></i><b>${esc(m.n)}</b><button class="wb${added[m.n] ? ' off' : ' g'}" data-pkt="friend" data-n="${esc(m.n)}" ${added[m.n] ? 'disabled' : ''}>${added[m.n] ? '已申请' : '加好友'}</button></div>`).join('')}</div></div></div>`;
  }

  /* ================================ render and behaviour ================================ */
  const FLOOR = ['normal', 'unverified', 'all-full', 'empty', 'no-area', 'loading', 'error', 'signed-out', 'no-ticket', 'table', 'asking', 'refused', 'joined', 'failed', 'just-full'];
  const render = ({ state }) => {
    const fromServer = !keep && state === 'normal' && HAVE;
    if (!keep || !S) S = Object.assign(fresh(state), S && keep ? { mine: S.mine } : {});
    keep = false;
    /* opening the page again: /api/team/my says I have a team, so the page opens on it */
    if (fromServer && HAVE.k === 'lead') { if (HAVE.mine) S.mine = HAVE.mine; return leaderHTML(); }
    if (fromServer && HAVE.k === 'in') { S.cur = HAVE.t; S.st = 'ok'; }
    if (state === 'leader') return leaderHTML();
    if (state === 'start') return startHTML();
    if (state === 'code' || state === 'wrong-code') return codeHTML(state);
    if (state === 'ended') return endedHTML();
    return floorHTML(FLOOR.includes(state) ? state : 'normal');
  };

  function bind(root, ctx) {
    root.classList.add('pickup-teams-root');
    const R = root.querySelector('.pickup-teams'); if (!R) return;
    fit(root, R);
    const st = ctx.state;
    if (st === 'start') return bindStart(R);
    if (st === 'code' || st === 'wrong-code') return bindCode(R, st);
    R.addEventListener('click', (e) => {
      const a = e.target.closest('[data-pkt]'); if (!a) return;
      const k = a.dataset.pkt;
      if (k === 'code') go('code');
      else if (k === 'start') go('start');
      else if (k === 'retry') ask(a, 600).then((ok) => (ok ? P.nav.setState('normal') : P.toast(FAIL)));
      else if (k === 'mine' && !R.querySelector('.flr')) go('leader');
      else if (k === 'yes' || k === 'no') {
        const row = R.querySelector('.rq'); row.querySelectorAll('button').forEach((b) => { b.disabled = true; });
        ask(a, 500).then((ok) => {
          row.querySelectorAll('button').forEach((b) => { b.disabled = false; });
          sayFail(row, !ok); if (!ok) return;
          const name = S.mine.ask.shift(); row.classList.add('gn');
          if (k === 'yes') { S.mine.h = Math.min(S.mine.s, S.mine.h + 1); redrawLeader(R, true); P.haptic && P.haptic('success'); P.toast(`${name}进队了`); } else P.toast('已拒绝');
        });
      } else if (k === 'friend') ask(a, 600).then((ok) => { if (!ok) { P.toast(FAIL); return; } added[a.dataset.n] = true; a.textContent = '已申请'; a.classList.remove('g'); a.classList.add('off'); a.disabled = true; });
    });
    if (FLOOR.includes(st)) bindFloor(R, st);
  }
  /* the ⋯ menu items that ask first (the menu clicks a button that carries data-pktq) */
  document.addEventListener('click', (e) => {
    const b = e.target.closest('[data-pktq]'); if (!b || b.closest('.pickup-teams')) return;
    const k = b.dataset.pktq; P.closeOverlays();
    setTimeout(() => {
      if (k === 'disband') confirm('disband', { title: '解散这支队伍？', msg: '队员会收到通知，大家的票都仍然有效。', ok: '解散', danger: true }, () => { HAVE = null; P.toast('已解散 · 票都还有效'); P.nav.setState('normal'); });
      else confirm('quit', { title: '退出这支队伍？', msg: '退队不会同步退票，你的票仍然有效。', ok: '退出', danger: true }, () => { HAVE = null; P.toast('已退出 · 票还有效'); P.nav.setState('normal'); });
    }, 200);
  });

  /* the verification sheet reports done: only then am I verified */
  document.addEventListener('click', (e) => {
    const b = e.target.closest('[data-pktv]'); if (!b) return;
    ask(b, 700).then((ok) => {
      if (!ok) { P.toast(FAIL); return; }
      if (S) S.verified = true; P.closeOverlays(); P.toast(X.cn() ? '已完成实名认证' : '已完成验证');
    });
  });

  /* the spec draws a 320 pt wide phone: the page is laid out at that width and zoomed to the real screen */
  function fit(root, R) {
    const w = root.clientWidth || 402; const h = root.clientHeight || 874; const z = w / 320;
    R.style.setProperty('--pickup-teams-z', z); R.style.height = `${h / z}px`;
  }

  function redrawLeader(R, anim) {
    const M = S.mine; const box = R.querySelector('.tb.big');
    box.innerHTML = leaderTable(M);
    R.querySelector('.bh').textContent = missing(M.s - M.h);
    const m = box.querySelectorAll('.c')[M.h - 1];
    if (anim && m && !reduce()) { m.style.transition = 'none'; m.style.transform = 'translateY(150px) scale(.7)'; void m.offsetWidth; m.style.transition = ''; m.style.transform = 'none'; }
  }

  function bindFloor(R, st) {
    const F = R.querySelector('.fcs'); const f = R.querySelector('.flr'); if (!F || !f) return;
    let tm = 0;
    const draw = () => { F.innerHTML = focusHTML(); };
    const redrawFloor = () => { f.innerHTML = floorTables(); };
    const open = (i, from) => {
      if (S.cur !== i) { S.cur = i; S.st = ''; }
      if (S.st === 'no' && from) S.st = '';
      draw(); R.classList.add('fo');
      const big = F.querySelector('.big');
      if (from && !reduce()) {
        const r = from.querySelector('.tb').getBoundingClientRect(); const q = R.getBoundingClientRect(); const k = q.width / R.offsetWidth || 1;
        const x = (r.left - q.left) / k - R.offsetWidth / 2; const y = (r.top - q.top) / k - 286;
        big.style.transform = `translate(${x}px,${y}px) scale(.47)`; void big.offsetWidth;
        big.style.transition = 'transform .52s cubic-bezier(.2,.9,.25,1.06)'; big.style.transform = 'none';
      }
      const c = F.querySelector('.bt5 .wb'); if (c && from) setTimeout(() => c.focus({ preventScroll: true }), 380);
    };
    const close = () => {
      R.classList.remove('fo'); S.err = false;
      if (S.st === 'no' || S.st === 'full') { S.st = ''; S.cur = null; }
      if (S.st === '') S.cur = null;
      redrawFloor();
    };
    const sitDown = () => {
      const m = F.querySelector('.c.me'); if (!m || reduce()) return;
      m.style.transition = 'none'; m.style.transform = 'translateY(190px) scale(.8)'; void m.offsetWidth; m.style.transition = ''; m.style.transform = 'none';
    };
    f.addEventListener('click', (e) => {
      const b = e.target.closest('[data-t]'); if (!b || b.disabled) return;
      const i = +b.dataset.t;
      if (S.cur !== null && S.cur !== i && (S.st === 'ok' || S.st === 'wt')) { P.toast(S.st === 'ok' ? '你已经在一支队伍里了' : `先等${S.teams[S.cur].l}回复`); return; }
      open(i, b);
    });
    F.addEventListener('click', (e) => {
      const a = e.target.closest('[data-pkt]'); if (!a) return;
      const k = a.dataset.pkt; const t = S.teams[S.cur];
      if (k === 'close') close();
      else if (k === 'join') {
        if (t.h >= t.s) return; /* a full table cannot be asked */
        if (!S.verified) {
          /* verified only when the verification sheet says it is done; closing it changes nothing */
          confirm('verify', { title: X.cn() ? '先完成实名认证' : '先验证身份', msg: '加入陌生人的队伍前，需要完成一次认证。好友给的加入码不用认证。', ok: '去认证' }, () => P.openSheet('pk-verify'));
          return;
        }
        ask(a, 700).then((ok) => {
          /* the request did not reach the server: my face does not sit down */
          if (!ok) { S.err = true; draw(); return; }
          S.err = false;
          /* someone took the last seat meanwhile */
          if (t.taken) { t.h = t.s; S.st = 'full'; draw(); P.haptic && P.haptic('warning'); return; }
          /* the server took the request; the leader has not answered */
          S.st = 'wt'; draw(); sitDown(); P.haptic && P.haptic('light');
          /* the leader's answer arrives whether or not this table is open */
          clearTimeout(tm);
          tm = setTimeout(() => {
            if (!R.isConnected || S.st !== 'wt' || S.teams[S.cur] !== t) return;
            const shown = R.classList.contains('fo');
            if (t.refuse) {
              S.st = 'no';
              if (shown) draw(); else { S.st = ''; S.cur = null; redrawFloor(); P.toast('这一队没有同意'); }
            } else if (S.undoing) {
              /* the yes crossed my withdrawal: the withdrawal's answer will say I am in */
              S.yesDuringUndo = true;
            } else {
              S.st = 'ok'; HAVE = { k: 'in', t: S.cur }; P.haptic && P.haptic('success');
              if (shown) draw(); else { redrawFloor(); P.toast(`${t.l}同意了`); }
            }
          }, 2600);
        });
      } else if (k === 'undo') {
        S.undoing = true; S.yesDuringUndo = false;
        ask(a, 600).then((ok) => {
          S.undoing = false;
          if (S.yesDuringUndo) {
            /* the answer to the withdrawal decides: the leader had already said yes */
            clearTimeout(tm); S.st = 'ok'; HAVE = { k: 'in', t: S.cur }; S.err = false; draw(); P.haptic && P.haptic('success'); P.toast(`${t.l}已经同意了`);
            return;
          }
          if (!ok) { S.err = true; draw(); return; }
          clearTimeout(tm); S.st = ''; S.err = false; draw();
        });
      }
    });
    R.querySelector('.bot').addEventListener('click', (e) => {
      if (!e.target.closest('[data-pkt="mine"]')) return;
      if (HAVE && HAVE.k === 'lead') { go('leader'); return; }
      const i = HAVE ? HAVE.t : S.cur; if (i !== null && i !== undefined) { S.cur = i; S.st = 'ok'; open(i, f.querySelector(`[data-t="${i}"]`)); }
    });
    R.verified = () => { S.verified = true; };
    if (S.cur !== null && (['table', 'asking', 'refused', 'joined', 'failed', 'just-full'].includes(st) || S.st === 'ok')) open(S.cur, null);
  }

  function bindStart(R) {
    const b = R.querySelector('.big'); const C = [...b.querySelectorAll('.c')]; const sg = R.querySelector('.sgm'); const ind = sg.querySelector('i');
    const nm = b.querySelector('.nm'); const send = R.querySelector('[data-pkt="create"]');
    const lay = () => C.forEach((c, i) => { const [x, y] = seat(Math.min(i, draft.s - 1), draft.s); c.style.setProperty('--x', x); c.style.setProperty('--yy', y); c.style.opacity = i < draft.s ? 1 : 0; });
    const pill = (btn, anim) => { if (!anim) ind.style.transition = 'none'; ind.style.width = `${btn.offsetWidth}px`; ind.style.transform = `translateX(${btn.offsetLeft}px)`; if (!anim) { void ind.offsetWidth; ind.style.transition = ''; } };
    const ok = () => { const v = nm.textContent.trim(); send.disabled = !v; send.classList.toggle('off', !v); };
    lay(); requestAnimationFrame(() => pill(sg.querySelector('.on'), false)); ok();
    sg.addEventListener('click', (e) => {
      const x = e.target.closest('button'); if (!x) return;
      draft.s = +x.dataset.v; sg.querySelectorAll('button').forEach((y) => { y.classList.toggle('on', y === x); y.setAttribute('aria-checked', y === x); });
      pill(x, true); lay(); P.haptic && P.haptic('selection');
    });
    /* at most 12 characters (an emoji is one). Never cut while pinyin is being composed: only on compositionend
       and on ordinary input, then put the caret back at the end. */
    const limit = () => {
      const chars = [...nm.textContent];
      if (chars.length > 12) {
        nm.textContent = chars.slice(0, 12).join('');
        const r = document.createRange(); r.selectNodeContents(nm); r.collapse(false);
        const sel = window.getSelection(); sel.removeAllRanges(); sel.addRange(r);
      }
      draft.n = nm.textContent; ok();
    };
    nm.addEventListener('input', (e) => { if (e.isComposing) return; limit(); });
    nm.addEventListener('compositionend', limit);
    nm.addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); nm.blur(); } });
    R.querySelectorAll('.sw').forEach((s) => s.addEventListener('click', () => { const v = s.getAttribute('aria-checked') !== 'true'; s.setAttribute('aria-checked', v); draft[s.dataset.k] = v; }));
    R.addEventListener('click', (e) => {
      const a = e.target.closest('[data-pkt]'); if (!a) return;
      if (a.dataset.pkt === 'leave-start') P.nav.setState('normal');
      if (a.dataset.pkt === 'create' && !a.disabled) ask(a, 800).then((ok) => { sayFail(a, !ok); if (!ok) return; S.mine = { n: draft.n.trim(), s: draft.s, h: 1, ask: ['阿哲'] }; HAVE = { k: 'lead', mine: S.mine }; go('leader'); P.toast(draft.pub ? '已发起 · 附近持票的人能看到' : '已发起 · 用加入码叫朋友'); });
    });
  }

  function bindCode(R, state) {
    const inp = R.querySelector('.pickup-teams-in'); const cells = R.querySelector('.cells'); const btn = R.querySelector('[data-pkt="send-code"]');
    let wrong = state === 'wrong-code';
    const draw = () => {
      const v = clean(inp.value); if (inp.value !== v) inp.value = v;
      cells.innerHTML = [0, 1, 2, 3, 4, 5].map((i) => `<span class="${v[i] ? 'f' : i === v.length ? 'c' : ''}">${v[i] || ''}</span>`).join('');
      const ready = v.length === 6 && !wrong; btn.disabled = !ready; btn.classList.toggle('off', !ready);
    };
    inp.addEventListener('input', () => {
      if (wrong) { wrong = false; R.classList.remove('bad'); R.querySelector('.bh').textContent = '输入加入码'; R.querySelector('.tx3 .bs').textContent = '朋友给的六位码，直接进队'; }
      draw();
    });
    R.addEventListener('click', (e) => {
      const a = e.target.closest('[data-pkt]'); if (!a) return;
      if (a.dataset.pkt === 'leave-code') P.nav.setState('normal');
      if (a.dataset.pkt === 'send-code' && !a.disabled) {
        const v = clean(inp.value);
        ask(a, 800).then((ok) => {
          sayFail(a, !ok); if (!ok) return;
          if (v === WRONG) { go('wrong-code'); return; }
          HAVE = { k: 'in', t: 0 };
          /* a friend's code: in at once, no waiting for the leader */
          keep = true; S = Object.assign(fresh('joined'), { mine: S.mine }); keep = true; P.nav.setState('joined'); P.haptic && P.haptic('success');
        });
      }
    });
    draw(); if (!wrong) setTimeout(() => inp.focus({ preventScroll: true }), 300);
  }

  /* ---------- the page ---------- */
  const reg = (def) => { P.page(def); const i = P.order.indexOf(def.id); const j = P.order.lastIndexOf(def.id); if (i !== j) P.order.splice(j, 1); };
  reg({
    id: 'pickup-teams', title: '找队友', area: OLD.area || '俱乐部 · 聚会（新）', route: null, nav: false, dark: true,
    states: ['normal', 'unverified', 'joined', 'leader', 'all-full', 'ended', 'no-ticket', 'table', 'asking', 'refused', 'start', 'code', 'wrong-code', 'empty', 'no-area', 'loading', 'error', 'signed-out', 'failed', 'just-full'],
    render, bind,
    sheets: Object.assign({}, OLD.sheets || {}, {
      'pk-verify': () => ({ title: X.cn() ? '实名认证' : '验证身份', html: `<div class="pickup-teams-sh"><div class="pickup-teams-two"><button class="w" data-pktv="done">${X.cn() ? '完成认证' : '完成验证'}</button></div></div>` }),
      'pk-safe': () => ({ title: '安全提示', html: `<div class="group">${SAFE.map(([i, t]) => P.ui.cell({ icon: i, title: t, chev: false })).join('')}</div><div style="height:16px"></div>` }),
      'pk-share': () => ({ title: '叫朋友', html: `<div class="pickup-teams-sh"><div class="bc-code" aria-label="加入码 ${CODE.split('').join(' ')}">${CODE}</div><div class="bc-qr" role="img" aria-label="加入二维码">${P.icon('qr', 130)}</div><div class="pickup-teams-two"><button class="w"${at({ toast: '已复制加入码' })}>复制加入码</button><button${at({ toast: '二维码已存到相册' })}>存二维码</button></div></div>` }),
    }),
  });
  Object.assign(P.stateNames || {}, { unverified: '没实名', joined: '在队里', leader: '我是队长', 'all-full': '都满了', 'no-ticket': '没有票', table: '一张桌子', asking: '等同意', refused: '没同意', start: '发起一队', code: '输入码', 'wrong-code': '码不对', 'no-area': '没有位置', failed: '没发出去', 'just-full': '刚刚满了' });
  Object.assign(window.__EN || {}, { '找队友': 'Find teammates', '发起一队': 'Start a team', '加入': 'Join', '不等了': 'Stop waiting', '你在这一队了': "You're on this team", '这一队没有同意': 'This team said no', '回到桌子': 'Back to the tables', '群聊': 'Group chat', '叫朋友': 'Invite friends', '散了': 'Done', '加好友': 'Add friend', '已申请': 'Requested', '发起': 'Start', '输入加入码': 'Enter a join code', '码不对': 'Wrong code', '人齐了': 'Team is full', '附近的人能看到': 'Visible nearby', '只要实名的人': 'Verified people only', '满了': 'Full', '都满了，可以自己发起一队': 'All full — start your own', '附近还没有队伍': 'No teams nearby yet', '看不到附近的桌子': "Can't see nearby tables", '登录后找队友': 'Sign in to find teammates', '先报名这一场': 'Sign up for this session first', '没成，再试一次': "Didn't go through. Try again.", '刚刚满了': 'Just filled up', '我的这一队': 'My team' });

  /* ---------- look (spec r5-phones #tm, scoped under .pickup-teams) ---------- */
  const css = document.createElement('style');
  css.textContent = `
.pickup-teams-root{background:#000!important;overflow:hidden!important}
.pickup-teams{position:absolute;left:0;top:0;width:320px;height:716px;zoom:var(--pickup-teams-z,1);background:#000;color:#fff;font-family:-apple-system,"PingFang SC",sans-serif;overflow:hidden}
.pickup-teams button{font:inherit;-webkit-tap-highlight-color:transparent;transition:transform .16s cubic-bezier(.2,.8,.2,1)}
.pickup-teams button:active{transform:scale(.97)}
.pickup-teams :focus-visible{outline:2px solid #fff;outline-offset:2px}
.pickup-teams .pickup-teams-i{width:20px;height:20px;stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
.pickup-teams .topx{position:absolute;left:14px;right:14px;top:52px;z-index:12;display:flex;justify-content:space-between}
.pickup-teams .xb{width:44px;height:44px;border-radius:50%;background:rgba(30,30,32,.62);backdrop-filter:blur(16px);-webkit-backdrop-filter:blur(16px);color:#fff;border:0;display:flex;align-items:center;justify-content:center;cursor:pointer;flex:0 0 auto;padding:0;background-clip:content-box;padding:3px}
.pickup-teams .xb .pickup-teams-i{width:19px;height:19px}
.pickup-teams .wb{background-image:none;height:54px;border-radius:27px;background:#fff;color:#000;font-weight:600;font-size:16.5px;display:flex;align-items:center;justify-content:center;gap:8px;border:0;width:100%;cursor:pointer}
.pickup-teams .wb .pickup-teams-i{width:19px;height:19px}
.pickup-teams .wb.g{background:rgba(60,60,64,.72);color:#fff}
.pickup-teams .wb.off{background:#2c2c2e;color:#a1a1a6;cursor:default}
.pickup-teams .tb2{border:0;background:none;color:#a1a1a6;font-size:15px;min-height:44px;width:100%;cursor:pointer;display:flex;align-items:center;justify-content:center;gap:6px}
.pickup-teams .two{display:flex;gap:9px}.pickup-teams .two .wb{font-size:15.5px}
.pickup-teams .bh{font-size:29px;font-weight:750;letter-spacing:-.015em;line-height:1.16}
.pickup-teams .bs{color:#a1a1a6;font-size:15px;margin-top:5px;line-height:1.5;font-variant-numeric:tabular-nums}
.pickup-teams-spin{width:20px;height:20px;border-radius:50%;border:2.5px solid currentColor;border-right-color:transparent;animation:pickup-teams-rot .8s linear infinite;opacity:.7}
@keyframes pickup-teams-rot{to{transform:rotate(360deg)}}
.pickup-teams-sr{position:absolute!important;width:1px;height:1px;padding:0;margin:-1px;overflow:hidden;clip:rect(0 0 0 0);border:0}
.pickup-teams .bot{position:absolute;left:0;right:0;bottom:0;padding:44px 18px 22px;background:linear-gradient(180deg,rgba(0,0,0,0),#000 46%);z-index:6;display:flex;flex-direction:column;gap:4px}
/* the floor */
.pickup-teams .ttl{position:absolute;left:18px;right:18px;top:104px;z-index:3}.pickup-teams .ttl .bs{margin-top:3px}
.pickup-teams .af{position:absolute;left:18px;right:18px;top:170px;font-size:14px;color:#a1a1a6;z-index:3}
.pickup-teams .flr{position:absolute;left:0;right:0;top:186px;bottom:0;overflow-y:auto;scrollbar-width:none;padding:0 8px 120px;display:grid;grid-template-columns:1fr 1fr;align-content:start;transition:opacity .3s}.pickup-teams .flr::-webkit-scrollbar{display:none}
.pickup-teams .af~.flr{top:200px}
.pickup-teams .flr>button{border:0;background:none;color:#fff;padding:0;height:186px;position:relative;cursor:pointer}.pickup-teams .flr>button:nth-child(2n){top:44px}
.pickup-teams .flr>button:disabled{cursor:default}
.pickup-teams .flr small{position:absolute;left:0;right:0;bottom:2px;text-align:center;font-size:13px;color:#a1a1a6;font-variant-numeric:tabular-nums}
.pickup-teams .flr .full{opacity:.42}
.pickup-teams .flr.ld .tb{animation:pickup-teams-pulse 1.4s ease-in-out infinite}
@keyframes pickup-teams-pulse{50%{opacity:.45}}
.pickup-teams.fo .flr,.pickup-teams.fo .ttl,.pickup-teams.fo .af,.pickup-teams.fo .bot,.pickup-teams.fo>.topx{visibility:hidden;transition:visibility 0s .3s}
/* one table */
.pickup-teams .tb{position:absolute;left:50%;top:var(--y,78px);width:0;height:0;--d:84px;--s:31px}
.pickup-teams .tb .d{position:absolute;width:var(--d);height:var(--d);left:calc(var(--d)/-2);top:calc(var(--d)/-2);border-radius:50%;background:radial-gradient(circle at 38% 26%,#4a4a4e,#29292b 58%,#1b1b1d);box-shadow:inset 0 1px 0 rgba(255,255,255,.22),inset 0 0 0 1px rgba(255,255,255,.05),0 14px 26px rgba(0,0,0,.75);display:flex;align-items:center;justify-content:center;text-align:center;flex-direction:column;font-weight:650;line-height:1.24;font-size:calc(var(--d)*.158);transition:box-shadow .6s,filter .6s}
.pickup-teams .tb .d,.pickup-teams .tb .d *{color:#fff}.pickup-teams .tb .d span{display:block;max-width:4.3em;text-wrap:balance}
.pickup-teams .tb .c{position:absolute;width:var(--s);height:var(--s);margin:calc(var(--s)/-2) 0 0 calc(var(--s)/-2);border-radius:50%;left:calc(var(--x)*var(--r));top:calc(var(--yy)*var(--r));--r:calc(var(--d)/2 + var(--s)/2 + 5px);background:#5b5b60 center/cover;color:#fff;display:flex;align-items:center;justify-content:center;font-weight:650;font-style:normal;font-size:calc(var(--s)*.42);transition:left .5s cubic-bezier(.2,.9,.25,1),top .5s cubic-bezier(.2,.9,.25,1),opacity .3s,filter .7s,transform .5s cubic-bezier(.2,.9,.25,1.1)}
.pickup-teams .tb .c .pickup-teams-i{width:52%;height:52%}
.pickup-teams .tb .c.l{background-color:#e9e9ec;color:#000}
.pickup-teams .tb .c.e{background:none;box-shadow:inset 0 0 0 1.6px #6b6b70;color:#8e8e93}
.pickup-teams .tb .c.nx{box-shadow:inset 0 0 0 2px #fff;color:#fff}
.pickup-teams .tb .c.m1{background-image:url(assets/clubs-b/memoji-1.webp)}.pickup-teams .tb .c.m2{background-image:url(assets/clubs-b/memoji-2.webp)}.pickup-teams .tb .c.m3{background-image:url(assets/clubs-b/memoji-3.webp)}
.pickup-teams .tb .c.me{background-image:url(assets/avatar.jpg);background-size:cover}
.pickup-teams .tb .c.wt{filter:grayscale(1) brightness(.62)}
.pickup-teams .tb .c.wt+.rg{opacity:1}
.pickup-teams .tb .rg{position:absolute;width:calc(var(--s) + 12px);height:calc(var(--s) + 12px);margin:calc(var(--s)/-2 - 6px) 0 0 calc(var(--s)/-2 - 6px);left:calc(var(--x)*var(--r));top:calc(var(--yy)*var(--r));--r:calc(var(--d)/2 + var(--s)/2 + 5px);border-radius:50%;border:2px dashed #8e8e93;opacity:0;animation:pickup-teams-rgs 9s linear infinite}
@keyframes pickup-teams-rgs{to{transform:rotate(360deg)}}
.pickup-teams .tb.lit .d{box-shadow:inset 0 1px 0 rgba(255,255,255,.4),inset 0 0 0 1.5px rgba(255,255,255,.55),0 0 54px rgba(255,255,255,.2),0 14px 26px rgba(0,0,0,.75)}
.pickup-teams .tb.off .d{filter:brightness(.55);box-shadow:inset 0 0 0 1px rgba(255,255,255,.05),0 14px 26px rgba(0,0,0,.75)}
.pickup-teams .tb .d small.off{font-size:14px;font-weight:500;color:#a1a1a6;margin-top:4px}
.pickup-teams .tb.ghost .d{background:none;box-shadow:inset 0 0 0 1.6px #3a3a3c}.pickup-teams .tb.ghost .c.e{box-shadow:inset 0 0 0 1.6px #3a3a3c}
.pickup-teams .tb.big{--d:178px;--s:66px;z-index:9}
.pickup-teams .tb.big .d{font-size:23px;font-weight:750}
.pickup-teams .fcs{position:absolute;inset:0;z-index:8;background:#000;opacity:0;pointer-events:none;transition:opacity .3s}.pickup-teams.fo .fcs{opacity:1;pointer-events:auto}
.pickup-teams .bt5{position:absolute;left:18px;right:18px;bottom:22px;text-align:center;z-index:9}.pickup-teams .bt5 .bh{font-size:25px}.pickup-teams .bt5 .bs{margin:4px 0 18px}
.pickup-teams .code{font:700 25px "SF Mono",Menlo,monospace;letter-spacing:.06em}.pickup-teams .tb .d small{font-size:13.5px;font-weight:500;color:#c4c4c9;margin-bottom:5px}
.pickup-teams-seats{position:absolute;left:0;top:0}
/* a request: name, no, yes */
.pickup-teams .rq{display:flex;align-items:center;gap:11px;background:#1c1c1e;border-radius:26px;height:66px;padding:0 10px 0 11px;margin-bottom:12px;text-align:left;transition:opacity .2s,height .36s cubic-bezier(.2,.9,.25,1),margin .36s;overflow:hidden}.pickup-teams .rq.gn{opacity:0;height:0;margin:0}
.pickup-teams .rq i{width:44px;height:44px;border-radius:50%;background:url(assets/clubs-b/memoji-3.webp) center/cover;filter:grayscale(1) brightness(.8);flex:0 0 auto}.pickup-teams .rq b{flex:1;font-size:16px;font-weight:600}
.pickup-teams .rq button{width:44px;height:44px;border-radius:50%;border:0;background:#fff;color:#000;display:flex;align-items:center;justify-content:center;cursor:pointer;padding:0;flex:0 0 auto}.pickup-teams .rq button.x{background:#38383a;color:#fff}.pickup-teams .rq button .pickup-teams-i{width:20px;height:20px;stroke-width:2.2}
/* start a team */
.pickup-teams.mk3 .d .nm{outline:none;min-width:3em;max-width:4.4em;text-wrap:balance;caret-color:#fff;cursor:text}.pickup-teams.mk3 .d .nm:empty:before{content:attr(data-ph);color:#8e8e93}
.pickup-teams .sgm{display:flex;position:relative;padding:3px;background:#1c1c1e;height:50px;border-radius:25px}
.pickup-teams .sgm button{flex:1;border:0;background:none;font-size:16.5px;font-weight:600;color:#a1a1a6;min-height:44px;border-radius:22px;position:relative;z-index:1;cursor:pointer}.pickup-teams .sgm button.on{color:#000}
.pickup-teams .sgm i{position:absolute;top:3px;bottom:3px;left:0;border-radius:22px;background:#fff;transition:transform .34s cubic-bezier(.2,.9,.25,1.08),width .34s cubic-bezier(.2,.9,.25,1.08)}
.pickup-teams .tgs{margin:10px 2px 14px;text-align:left}.pickup-teams .tgs label{display:flex;align-items:center;min-height:50px;font-size:16px}
.pickup-teams .sw{margin-left:auto;width:52px;height:32px;border-radius:16px;border:0;background:#48484a;position:relative;cursor:pointer;padding:0;transition:background .25s}.pickup-teams .sw:after{content:"";position:absolute;left:2.5px;top:2.5px;width:27px;height:27px;border-radius:50%;background:#fff;transition:transform .28s cubic-bezier(.2,.9,.25,1.1)}
.pickup-teams .sw[aria-checked=true]{background:#fff}.pickup-teams .sw[aria-checked=true]:after{transform:translateX(20px);background:#000}
/* empty, error and the other one-line states */
.pickup-teams .mid1{position:absolute;left:18px;right:18px;top:470px;text-align:center}
.pickup-teams .tb.big.ghost{z-index:1}
.pickup-teams .mid1 .bh{font-size:25px}
/* join code */
.pickup-teams.cod .tx3{position:absolute;left:18px;right:18px;top:120px}
.pickup-teams .six{display:block;position:relative;margin-top:26px;cursor:text}
.pickup-teams .six .cells{display:grid;grid-template-columns:repeat(6,1fr);gap:7px}
.pickup-teams .six .cells span{height:56px;border-radius:15px;background:#1c1c1e;display:flex;align-items:center;justify-content:center;font:700 27px "SF Mono",Menlo,monospace}
.pickup-teams .six .cells .f{background:#fff;color:#000}
.pickup-teams .six .cells .c{box-shadow:inset 0 0 0 2px #fff}
.pickup-teams .six .pickup-teams-in{position:absolute;inset:0;opacity:0;width:100%;height:100%;border:0;font-size:16px;caret-color:transparent}
.pickup-teams.cod.bad .six .cells .f{background:#3a3a3c;color:#fff;box-shadow:inset 0 0 0 2px #8e8e93}
.pickup-teams.cod.bad .six{animation:pickup-teams-shk .36s cubic-bezier(.3,.7,.4,1)}
@keyframes pickup-teams-shk{20%{transform:translateX(-8px)}50%{transform:translateX(7px)}80%{transform:translateX(-3px)}}
.pickup-teams.cod .go{position:absolute;left:18px;right:18px;top:330px;display:flex;flex-direction:column;gap:6px}
/* after the game */
.pickup-teams .pkm{display:flex;flex-direction:column;gap:6px;text-align:left}
.pickup-teams .pkm1{display:flex;align-items:center;gap:12px;min-height:56px;margin:0}
.pickup-teams .pkm1 i{width:44px;height:44px;border-radius:50%;background:#2c2c2e center/cover;flex:0 0 auto}
.pickup-teams .pkm1 b{flex:1;font-size:16px;font-weight:600}
.pickup-teams .pkm1 .wb{width:auto;height:44px;padding:0 18px;font-size:15px}
.pickup-teams .pickup-teams-err{font-size:14px;color:#fff;margin:0 0 10px;text-align:center}
.pickup-teams .tb.big.dim{opacity:.42}
.pickup-teams-sh{display:flex;flex-direction:column;align-items:center;gap:14px;padding:4px 16px 24px;text-align:center}
.pickup-teams-two{display:flex;gap:9px;width:100%}.pickup-teams-two button{flex:1;height:54px;border-radius:27px;border:0;background:rgba(60,60,64,.72);color:#fff;font:600 16px -apple-system,"PingFang SC",sans-serif;cursor:pointer}.pickup-teams-two button.w{background:#fff;color:#000}
@media(prefers-reduced-motion:reduce){.pickup-teams *{animation:none!important;transition-duration:.01ms!important}}
.phone.reduce-motion .pickup-teams *{animation:none!important;transition-duration:.01ms!important}
`;
  document.head.appendChild(css);
})(window.Proto);
