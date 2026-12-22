/* u3 · crew-diary (本周城市日记) — 12-22 hand-off (handoff/u3/crew-diary.md + .html on proto/u3-spec-1222).
   Seven days, one large photo a day. Replaces the body of the old page (bets-passport/recaps.js) and keeps its id,
   area, route, incoming links and states. Kept from the old page: group switch (club / friend crew), day pick,
   profile links, the group link (club-detail / my-teams), the empty-week action, the footprint consent with
   "删除我的位置记录", the share button (system share via bp-share), loading and signed-out.
   Dropped on the drawing's order: the four statistics, the photo grid, the faces row and the 每周日 21:00 line.
   Consent: one switch per group, all off until the player turns one on; own entries only show in groups that share. */
(function (P) {
  'use strict';
  const ID = 'crew-diary';
  const S = `.screen[data-page="${ID}"]`;
  const esc = P.esc;
  const A = 'assets/';
  const IMG = {
    m1: A + 'member/memoji-1.webp', m2: A + 'member/memoji-2.webp', m3: A + 'member/memoji-3.webp', m4: A + 'member/avatar-default.webp',
    p5: A + 'gameplay/cover-9913601.jpg', p7: A + 'gameplay/cover-9914301.jpg', p8: A + 'gameplay/cover-9914401.jpg', p11: A + 'gameplay/cover-9915101.jpg',
    p12: A + 'fe-night.jpg', p13: A + 'shanghai-slice.jpg', p16: A + 'midlife-day.jpg', p19: A + 'treasure-hunter.jpg', p20: A + 'gameplay/xm-sh.jpg', p21: A + 'club_apply_hero.jpg',
  };
  const WD = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
  const WD_EN = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const EN = () => document.documentElement.lang === 'en' || /(^|[?&])lang=en\b/.test(location.search);
  const T = (zh, en) => (EN() ? en : zh);
  Object.assign(window.__EN = window.__EN || {}, {
    '让大家看到你去了哪？': 'Let others see where you went?', '只在你选的群里显示，随时可以关': 'Only in the groups you pick. Turn it off any time.',
    '去过的地方、照片和印章': 'Places you went, photos and stamps', '不会显示实时位置和走过的路线': 'Never your live location or the route you walked',
    '开始分享': 'Start sharing', '先不用': 'Not now', '分享设置': 'Sharing', '从日记删除': 'Remove from diary', '没有人出门': 'Nobody went out',
    '这周还没人出门': 'Nobody went out this week', '看看俱乐部活动': 'See club events', '约小队出门': 'Plan a walk with the crew',
    '已从日记删除': 'Removed from the diary', '已开始分享': 'Sharing on', '你的足迹未显示': 'Your footprints are hidden', '本周': 'This week', '上周': 'Last week',
    '打开俱乐部': 'Open club', '打开小队': 'Open crew', '删除我的位置记录': 'Delete my location records', '完成': 'Done',
  });

  /* ---------------- sample data (prototype only) ----------------
     day: { place, cover, rows: [[name, avatar, place, what, photo, mine]] }; null = nobody went out. */
  const r = (n, av, where, what, ph, me) => ({ n, av, where, what, ph, me: !!me });
  const GROUPS = {
    club: { name: '外滩夜行俱乐部', en: 'Bund Night Walk Club', pic: 'p21', link: { push: 'club-detail', params: { id: 'c1' } }, linkT: ['打开俱乐部', 'Open club'], cta: ['看看俱乐部活动', 'See club events'], ctaOn: { push: 'club-detail', params: { id: 'c1' } } },
    friends: { name: '周末小队', en: 'Weekend crew', pic: 'p16', link: { push: 'my-teams' }, linkT: ['打开小队', 'Open crew'], cta: ['约小队出门', 'Plan a walk with the crew'], ctaOn: { push: 'team-create' } },
  };
  const WEEKS0 = {
    club: [
      { m: 12, d0: 14, days: [null,
        { place: '豫园', cover: 'p13', rows: [r('阿柚', 'm2', '豫园', '盖到「园」', 'p13')] },
        { place: '武康路', cover: 'p16', rows: [r('我', 'm4', '武康路', '盖到「武」', 'p16', 1), r('林野', 'm1', '武康路', '拍了 3 张照片', 'p19')] },
        null,
        { place: '苏州河', cover: 'p8', rows: [r('老周', 'm3', '苏州河', '走完夜行第 2 章', 'p8'), r('林野', 'm1', '乍浦路桥', '盖到「乍」', 'p5'), r('周周', '', '苏州河', '第一次参加夜行', 'p7')] },
        { place: '老码头', cover: 'p21', rows: [r('林野', 'm1', '老码头', '盖到「老」', 'p12'), r('阿柚', 'm2', '四行仓库', '走完夜行第 3 章', 'p11'), r('老周', 'm3', '外白渡桥', '', 'p8')] },
        { place: '南京西路', cover: 'p20', rows: [r('阿柚', 'm2', '南京西路', '盖到「南」', 'p20'), r('我', 'm4', '南京西路', '', 'p12', 1)] }] },
      { m: 12, d0: 7, days: [null,
        { place: '新天地', cover: 'p11', rows: [r('老周', 'm3', '新天地', '走完夜行第 1 章', 'p11')] },
        null,
        { place: '外滩', cover: 'p12', rows: [r('林野', 'm1', '外滩', '盖到「滩」', 'p12'), r('阿柚', 'm2', '外白渡桥', '盖到「渡」', 'p5')] },
        null,
        { place: '田子坊', cover: 'p19', rows: [r('我', 'm4', '田子坊', '盖到「田」', 'p19', 1), r('老周', 'm3', '田子坊', '', 'p7')] },
        null] },
    ],
    friends: [
      { m: 12, d0: 14, days: [null, null,
        { place: '武康路', cover: 'p16', rows: [r('我', 'm4', '武康路', '盖到「武」', 'p16', 1), r('桃子', '', '武康路', '盖到「康」', 'p19')] },
        null, null,
        { place: '外滩', cover: 'p12', rows: [r('阿柚', 'm2', '外白渡桥', '盖到「渡」', 'p8'), r('老K', '', '外滩', '拍了 4 张照片', 'p20')] },
        null] },
      { m: 12, d0: 7, days: [null, null, null, null, null, null,
        { place: '豫园', cover: 'p13', rows: [r('桃子', '', '豫园', '盖到「园」', 'p13')] }] },
    ],
  };
  const clone = (o) => JSON.parse(JSON.stringify(o));
  const M = { grp: 'club', wk: 0, day: 5, share: { club: false, friends: false }, weeks: clone(WEEKS0), lastState: null, empty: false };
  const reset = (state) => {
    M.weeks = clone(WEEKS0); M.wk = 0; M.empty = state === 'empty';
    M.grp = state === 'friends' ? 'friends' : 'club';
    M.day = state === 'empty-day' ? 0 : M.grp === 'friends' ? 2 : 5;
    // the player said yes for the group the state shows; consent / not-sharing start with every switch off
    M.share = state === 'consent' || state === 'not-sharing' ? { club: false, friends: false } : { club: M.grp === 'club', friends: M.grp === 'friends' };
  };
  const week = () => M.weeks[M.grp][M.wk];
  const rowsOf = (d) => (M.empty || !d ? [] : d.rows.filter((x) => !x.me || M.share[M.grp]));
  const dayOf = (i) => { const d = week().days[i]; return rowsOf(d).length ? d : null; };

  /* ---------------- drawing ---------------- */
  const SY = {
    back: '<path d="M15 5l-7 7 7 7"/>', down: '<path d="M6 9.5l6 6 6-6"/>', share: '<path d="M12 15V4M8 7.5L12 3.8l4 3.7"/><path d="M7 11H5.5v9h13v-9H17"/>',
    check: '<path d="M5 12.5l4.5 4.5L19 7.5"/>', x: '<path d="M6 6l12 12M18 6L6 18"/>', trash: '<path d="M5 7h14M10 7V4.5h4V7M7 7l1 13h8l1-13"/>',
    people: '<circle cx="9" cy="8.5" r="3.2"/><path d="M3 19c.6-3.5 3-5.2 6-5.2s5.4 1.7 6 5.2"/><path d="M15.5 5.7a3 3 0 0 1 0 5.6M17.5 14.2c2 .6 3.1 2.2 3.5 4.8"/>',
    gear: '<circle cx="12" cy="12" r="3"/><path d="M12 3v2.5M12 18.5V21M3 12h2.5M18.5 12H21M5.6 5.6l1.8 1.8M16.6 16.6l1.8 1.8M5.6 18.4l1.8-1.8M16.6 7.4l1.8-1.8"/>',
    cal: '<rect x="4" y="5" width="16" height="15" rx="3"/><path d="M4 10h16M9 3v4M15 3v4"/>', person: '<circle cx="12" cy="8.5" r="3.6"/><path d="M5 20c.8-4 3.6-6 7-6s6.2 2 7 6"/>',
  };
  const ic = (n, s) => `<svg class="u3-i" width="${s}" height="${s}" viewBox="0 0 24 24" aria-hidden="true">${SY[n]}</svg>`;
  const av = (name, key, size) => (key ? `<img class="u3-av" src="${IMG[key]}" alt="" style="width:${size}px;height:${size}px">`
    : `<span class="u3-av u3-ini" style="width:${size}px;height:${size}px;font-size:${Math.round(size * 0.4)}px" aria-hidden="true">${esc(name.slice(0, 1))}</span>`);
  const dateOf = (i) => week().d0 + i;
  const dayLabel = (i) => { const d = dayOf(i); return d ? `${T(WD[i], WD_EN[i])}，${d.place}，${rowsOf(d).length} 人` : `${T(WD[i], WD_EN[i])}，${T('没有人出门', 'Nobody went out')}`; };
  const circles = () => WD.map((w, i) => { const d = dayOf(i); const on = i === M.day;
    return `<button type="button" role="tab" data-u3d-day="${i}" class="${on ? 'on' : ''}" aria-selected="${on}" aria-label="${esc(dayLabel(i))}"><i class="${d ? 'p' : ''}"${d ? ` style="background-image:url(${IMG[d.cover]})"` : ''}>${dateOf(i)}</i>${T(w, WD_EN[i])}</button>`; }).join('');
  const smallLine = () => { const d = dayOf(M.day); if (M.empty) return T(`${week().m}月${week().d0}日 – ${week().m}月${week().d0 + 6}日`, `Dec ${week().d0} – Dec ${week().d0 + 6}`); return d ? d.place : T('没有人出门', 'Nobody went out'); };
  const rowHtml = (x, di, ri) => `<div class="u3-row" data-u3d-row="${di}:${ri}"${x.me ? ' data-mine' : ''}>
      <button type="button" class="u3-who" data-u3d-prof="${esc(x.n)}" aria-label="${esc(x.n)}">${av(x.n, x.av, 46)}</button>
      <div class="tx"><button type="button" class="u3-tx" data-u3d-prof="${esc(x.n)}"><b>${esc(x.n)}</b><p>${esc(x.where)}${x.what ? ' · ' + esc(x.what) : ''}</p></button>
      <button type="button" class="u3-thb" data-u3d-photo="${x.ph}" aria-label="${esc(T('打开照片', 'Open photo'))}"><img class="u3-th" src="${IMG[x.ph]}" alt=""></button></div></div>`;
  const people = () => {
    if (M.empty) {
      const g = GROUPS[M.grp];
      return `<div class="u3-none wk"><b>${T('这周还没人出门', 'Nobody went out this week')}</b><button type="button" class="u3-act g" data-u3d-cta>${esc(T(g.cta[0], g.cta[1]))}</button></div>`;
    }
    const d = dayOf(M.day);
    const rows = d ? week().days[M.day].rows.map((x, ri) => ((!x.me || M.share[M.grp]) ? rowHtml(x, M.day, ri) : '')).join('') : '';
    const hidden = !M.share[M.grp] && week().days.some((dd) => dd && dd.rows.some((x) => x.me));
    return `${rows}${hidden ? `<div class="u3-off">${T('你的足迹未显示', 'Your footprints are hidden')} · <button type="button" data-u3d-settings>${T('分享设置', 'Sharing')}</button></div>` : ''}`;
  };
  const cover = () => { const d = dayOf(M.day); return d ? `url(${IMG[d.cover]})` : 'none'; };
  const pillName = () => T(GROUPS[M.grp].name, GROUPS[M.grp].en);
  const bar = (dim) => `<div class="u3-bar">
      <button type="button" class="u3-c" data-back aria-label="${T('返回', 'Back')}">${ic('back', 22)}</button>
      <button type="button" class="u3-pill" data-u3d-menu aria-haspopup="menu" aria-label="${esc(pillName())}，${T('切换群', 'switch group')}"${dim ? ' disabled' : ''}><span>${esc(pillName())}</span>${ic('down', 16)}</button>
      <button type="button" class="u3-c" data-u3d-share aria-label="${T('分享', 'Share')}"${dim ? ' disabled' : ''}>${ic('share', 22)}</button></div>`;
  const diary = () => `<div class="u3d">
      <div class="u3-dy" data-u3d-head><div class="im" data-u3d-im style="background-image:${cover()}"></div><div class="im b" data-u3d-im2></div>
        ${bar()}
        <div class="hd"><span data-u3d-pl>${esc(smallLine())}</span><b class="wd" data-u3d-wd><span>${T(WD[M.day], WD_EN[M.day])}</span></b></div>
        <div class="u3-wk" data-u3d-wk role="tablist" aria-label="${T('选择哪一天，左右滑动换一周', 'Pick a day; swipe for another week')}">${circles()}</div></div>
      <div class="u3-ppl" data-u3d-ppl>${people()}</div><div style="height:60px"></div></div>`;
  const loading = () => `<div class="u3d u3-load" aria-busy="true" aria-label="${T('正在加载', 'Loading')}"><div class="u3-dy u3-sk">${bar(true)}<div class="hd"><span class="skl" style="width:64px;height:15px"></span><span class="skl" style="width:128px;height:48px;margin-top:8px;display:block"></span></div>
      <div class="u3-wk">${WD.map((w) => `<button type="button" tabindex="-1" disabled><i></i>${w}</button>`).join('')}</div></div>
      <div class="u3-ppl">${[0, 1, 2].map(() => '<div class="u3-row"><span class="u3-av skl" style="width:46px;height:46px"></span><div class="tx" style="display:flex;align-items:center"><div style="flex:1"><span class="skl" style="width:64px;height:16px;display:block"></span><span class="skl" style="width:150px;height:13px;display:block;margin-top:7px"></span></div><span class="u3-th skl"></span></div></div>').join('')}</div></div>`;
  const signedOut = () => `<div class="u3d u3-so"><div class="u3-bar plain"><button type="button" class="u3-c" data-back aria-label="${T('返回', 'Back')}">${ic('back', 22)}</button></div>
      <div class="u3-none so"><span class="u3-c big" aria-hidden="true">${ic('person', 30)}</span><b>${T('登录后查看城市日记', 'Sign in to see the city diary')}</b><button type="button" class="u3-act" data-push="login">${T('登录', 'Sign in')}</button></div></div>`;

  /* ---------------- page ---------------- */
  const def = P.pages[ID];
  const page = {
    states: ['normal', 'friends', 'empty', 'empty-day', 'not-sharing', 'consent', 'photo-open', 'loading', 'signed-out'],
    nav: false, large: false, sheets: {},
    render: ({ state }) => {
      if (state !== M.lastState) { reset(state); M.lastState = state; }
      if (state === 'loading') return loading();
      if (state === 'signed-out') return signedOut();
      return diary();
    },
    bind: (root, ctx) => bind(root, ctx),
  };
  if (P.review && P.review['crew-diary']) P.review['crew-diary'].status = 'approved'; // the orange review label would cover the title
  if (def) Object.assign(def, page); else { P.page(Object.assign({ id: ID, title: '本周城市日记', area: '回顾', route: null }, page)); P.parents[ID] = 'tools-monthly-recap'; }
  Object.assign(P.stateNames = P.stateNames || {}, { 'empty-day': P.stateNames['empty-day'] || '空的一天', consent: P.stateNames.consent || '第一次 · 分享', 'photo-open': P.stateNames['photo-open'] || '照片全屏', 'not-sharing': P.stateNames['not-sharing'] || '未分享' });

  const RM = () => !!document.querySelector('#phone.reduce-motion') || (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches);

  function bind(root, ctx) {
    const st = ctx.state;
    if (st === 'loading' || st === 'signed-out') return;
    const $ = (s) => root.querySelector(s);
    // overlays sit over the visible part of the scrolling screen and lock its scroll while up
    const overlay = (cls) => { const o = document.createElement('div'); o.className = 'u3-ov ' + cls; o.style.top = root.scrollTop + 'px'; o.style.height = root.clientHeight + 'px'; root.classList.add('u3-lock'); root.appendChild(o); return o; };
    const unlock = () => { if (!root.querySelector('.u3-ov')) root.classList.remove('u3-lock'); };
    const closeOv = (o, ms) => { o.classList.add('out'); setTimeout(() => { o.remove(); unlock(); }, RM() ? 160 : ms || 320); };

    /* day change: photo cross-fade .35 s, the big word rolls up */
    const setDay = (i, quiet) => {
      if (i === M.day && !quiet) return;
      const up = i > M.day; M.day = i;
      const im = $('[data-u3d-im]'), im2 = $('[data-u3d-im2]');
      im2.style.backgroundImage = im.style.backgroundImage; im2.style.transition = 'none'; im2.style.opacity = 1;
      im.style.backgroundImage = cover();
      requestAnimationFrame(() => { im2.style.transition = ''; im2.style.opacity = 0; });
      const wd = $('[data-u3d-wd]'); const old = wd.querySelector('span:last-child');
      const nw = document.createElement('span'); nw.textContent = T(WD[i], WD_EN[i]);
      if (RM()) { wd.innerHTML = ''; wd.appendChild(nw); nw.classList.add('fade'); }
      else { nw.className = up ? 'in-up' : 'in-dn'; if (old) { old.className = up ? 'out-up' : 'out-dn'; setTimeout(() => old.remove(), 380); } wd.appendChild(nw); }
      $('[data-u3d-pl]').textContent = smallLine();
      $('[data-u3d-wk]').innerHTML = circles();
      const ppl = $('[data-u3d-ppl]'); ppl.innerHTML = people(); ppl.classList.remove('swap'); void ppl.offsetWidth; ppl.classList.add('swap');
      if (navigator.vibrate) try { navigator.vibrate(1); } catch (e) { /* selection haptic is native-only */ }
    };
    const redraw = () => { $('[data-u3d-head] .u3-pill span').textContent = pillName(); $('[data-u3d-pl]').textContent = smallLine(); $('[data-u3d-wk]').innerHTML = circles(); $('[data-u3d-ppl]').innerHTML = people(); $('[data-u3d-im]').style.backgroundImage = cover(); };
    const firstDay = () => { const ds = week().days; for (let k = 6; k >= 0; k--) if (dayOf(k)) return k; return 0; };
    const setWeek = (w, dir) => {
      if (w < 0 || w >= M.weeks[M.grp].length || w === M.wk) { const wk = $('[data-u3d-wk]'); wk.classList.remove('edge'); void wk.offsetWidth; wk.classList.add('edge'); return; }
      M.wk = w; const wk = $('[data-u3d-wk]');
      wk.classList.remove('sl-l', 'sl-r'); void wk.offsetWidth; if (!RM()) wk.classList.add(dir < 0 ? 'sl-l' : 'sl-r');
      setDay(w === 0 && M.grp === 'club' ? 5 : firstDay(), true);
    };
    const setGroup = (g) => { if (g === M.grp) return; M.grp = g; M.wk = 0; const ppl = $('[data-u3d-ppl]'); redraw(); setDay(g === 'club' ? 5 : firstDay(), true); ppl.scrollTop = 0; };

    /* group pill menu (Menu in native) */
    const menu = () => {
      const o = overlay('u3-mn');
      const g = M.grp;
      const item = (k, label, on, icn, red) => `<button type="button" role="menuitem" data-k="${k}"${red ? ' class="r"' : ''}><span class="ck">${on ? ic('check', 18) : ''}</span><span class="l">${esc(label)}</span>${icn ? ic(icn, 20) : ''}</button>`;
      o.innerHTML = `<div class="u3-menu" role="menu" style="top:${(root.querySelector('.u3-pill').getBoundingClientRect().bottom - root.getBoundingClientRect().top) + 8}px">
        ${item('club', T('外滩夜行俱乐部', 'Bund Night Walk Club'), g === 'club')}${item('friends', T('周末小队', 'Weekend crew'), g === 'friends')}<hr>
        ${item('w0', T('本周', 'This week'), M.wk === 0, 'cal')}${item('w1', T('上周', 'Last week'), M.wk === 1, 'cal')}<hr>
        ${item('link', T(GROUPS[g].linkT[0], GROUPS[g].linkT[1]), false, 'people')}${item('settings', T('分享设置', 'Sharing'), false, 'gear')}</div>`;
      o.addEventListener('click', (e) => {
        e.stopPropagation();
        const b = e.target.closest('[data-k]'); closeOv(o, 220); if (!b) return;
        const k = b.dataset.k;
        if (k === 'club' || k === 'friends') setGroup(k);
        else if (k === 'w0' || k === 'w1') setWeek(+k[1], k === 'w1' ? 1 : -1);
        else if (k === 'link') P.run(GROUPS[M.grp].link);
        else if (k === 'settings') setTimeout(() => consent(false), 200);
      });
    };

    /* consent sheet: one switch per group, all off at first; 开始分享 only once one is on */
    const consent = (first, still) => {
      const o = overlay('u3-cs' + (still ? ' still' : ''));
      const sw = Object.assign({}, M.share);
      const tg = (k) => `<div class="r">${av('', GROUPS[k].pic, 34)}<span class="nm">${esc(T(GROUPS[k].name, GROUPS[k].en))}</span><button type="button" role="switch" aria-checked="${sw[k]}" aria-label="${esc(T(GROUPS[k].name, GROUPS[k].en))}" class="u3-tg${sw[k] ? ' on' : ''}" data-g="${k}"></button></div>`;
      const any = () => sw.club || sw.friends;
      o.innerHTML = `<div class="u3-scrim" data-x></div><div class="u3-sheet" role="dialog" aria-modal="true" aria-labelledby="u3d-ct"><div class="gb" data-grab aria-hidden="true"></div>
        <div class="u3-shd"><div class="u3-h" id="u3d-ct">${T('让大家看到你去了哪？', 'Let others see where you went?')}</div><div class="u3-p">${T('只在你选的群里显示，随时可以关', 'Only in the groups you pick. Turn it off any time.')}</div></div>
        <div class="u3-g">${tg('club')}${tg('friends')}</div>
        <div class="u3-what"><div>${ic('check', 20)}${T('去过的地方、照片和印章', 'Places you went, photos and stamps')}</div><div class="no">${ic('x', 20)}${T('不会显示实时位置和走过的路线', 'Never your live location or the route you walked')}</div></div>
        ${first ? '' : `<button type="button" class="u3-del" data-del>${T('删除我的位置记录', 'Delete my location records')}</button>`}
        <div class="u3-ft">${first ? `${T('<p class="u3-law">依据《个人信息保护法》，行踪轨迹属于敏感个人信息，这里需要你单独同意。</p>', '')}<button type="button" class="wbtn" data-go${any() ? '' : ' aria-disabled="true"'}>${T('开始分享', 'Start sharing')}</button><button type="button" class="tbtn" data-x>${T('先不用', 'Not now')}</button>`
          : `<button type="button" class="wbtn" data-done>${T('完成', 'Done')}</button>`}</div></div>`;
      const go = o.querySelector('[data-go]');
      const shut = (save) => {
        if (save) { M.share = Object.assign({}, sw); redraw(); }
        closeOv(o, 380);
        if (first && ctx.state === 'consent') setTimeout(() => P.nav.setState(any() && save ? 'normal' : 'not-sharing'), 400);
      };
      o.addEventListener('click', (e) => {
        e.stopPropagation();
        const t = e.target.closest('[data-g]');
        if (t) { sw[t.dataset.g] = !sw[t.dataset.g]; t.classList.toggle('on', sw[t.dataset.g]); t.setAttribute('aria-checked', sw[t.dataset.g]); if (go) go.toggleAttribute('aria-disabled', !any()); if (!first) { M.share = Object.assign({}, sw); redraw(); } return; }
        if (e.target.closest('[data-go]')) { if (!any()) return; shut(true); P.toast(T('已开始分享', 'Sharing on')); return; }
        if (e.target.closest('[data-done]')) { shut(true); return; }
        if (e.target.closest('[data-del]')) { P.openDialog({ title: T('删除我的位置记录？', 'Delete my location records?'), msg: T('会删除你所有的行走轨迹和足迹记录，已盖的印章会保留。删除后不能恢复。', 'This deletes all your walking tracks and footprints; your stamps stay. It can\'t be undone.'), ok: T('删除', 'Delete'), cancel: T('取消', 'Cancel'), danger: true, alert: true, then: { toast: T('位置记录已删除', 'Location records deleted') } }); return; }
        if (e.target.closest('[data-x]')) shut(!first);
      });
      // drag the grabber (or the sheet top) down to dismiss = 先不用
      const sh = o.querySelector('.u3-sheet'); let y0 = null, dy = 0;
      sh.addEventListener('pointerdown', (e) => { if (e.target.closest('button')) return; y0 = e.clientY; dy = 0; sh.setPointerCapture(e.pointerId); sh.style.transition = 'none'; });
      sh.addEventListener('pointermove', (e) => { if (y0 === null) return; dy = Math.max(0, e.clientY - y0); sh.style.transform = `translateY(${dy}px)`; });
      const end = () => { if (y0 === null) return; y0 = null; sh.style.transition = ''; sh.style.transform = ''; if (dy > 110) shut(!first); };
      sh.addEventListener('pointerup', end); sh.addEventListener('pointercancel', end);
    };

    /* photo: opens from its thumbnail (zoom), tap again = back to its place */
    const openPhoto = (thumb, key, still) => {
      const o = overlay('u3-ph' + (still ? ' still' : ''));
      o.setAttribute('role', 'dialog'); o.setAttribute('aria-label', T('照片', 'Photo'));
      o.innerHTML = `<div class="bg"></div><img src="${IMG[key]}" alt=""><button type="button" class="u3-sr" data-x>${T('关闭', 'Close')}</button>`;
      const img = o.querySelector('img'); const R = root.getBoundingClientRect();
      const fromRect = () => { const t = thumb && thumb.isConnected ? thumb.getBoundingClientRect() : null; return t ? { x: t.left - R.left, y: t.top - R.top, w: t.width, h: t.height } : null; };
      const place = (rc, rad) => { Object.assign(img.style, { left: rc.x + 'px', top: rc.y + 'px', width: rc.w + 'px', height: rc.h + 'px', borderRadius: rad + 'px' }); };
      const full = () => { const W = root.clientWidth, H = root.clientHeight, ar = (img.naturalWidth || 4) / (img.naturalHeight || 3); const w = W, h = Math.min(H, W / ar); return { x: 0, y: (H - h) / 2, w, h }; };
      const f0 = fromRect();
      const start = () => {
        if (still || RM() || !f0) { place(full(), 0); o.classList.add('on'); return; }
        place(f0, 10); img.getBoundingClientRect(); o.classList.add('on', 'anim'); place(full(), 0);
      };
      if (img.complete) start(); else img.onload = start;
      o.addEventListener('click', (e) => {
        e.stopPropagation();
        const f1 = fromRect();
        if (RM() || !f1) { closeOv(o, 200); return; }
        o.classList.add('anim'); o.classList.remove('on'); place(f1, 10); setTimeout(() => { o.remove(); unlock(); }, 380);
      });
    };

    /* own entry: long press → 从日记删除 (context menu in native) */
    const ctxMenu = (row) => {
      const [di, ri] = row.dataset.u3dRow.split(':').map(Number);
      const o = overlay('u3-cx'); const rr = row.getBoundingClientRect(), R = root.getBoundingClientRect();
      const clone = row.cloneNode(true); clone.classList.add('lift'); clone.style.top = (rr.top - R.top) + 'px'; clone.removeAttribute('data-u3d-row');
      o.innerHTML = '<div class="u3-blur" data-x></div>';
      o.appendChild(clone);
      o.insertAdjacentHTML('beforeend', `<div class="u3-menu sm" role="menu" style="top:${rr.bottom - R.top + 8}px"><button type="button" role="menuitem" class="r" data-del><span class="l">${T('从日记删除', 'Remove from diary')}</span>${ic('trash', 20)}</button></div>`);
      o.addEventListener('click', (e) => {
        e.stopPropagation();
        if (e.target.closest('[data-del]')) { week().days[di].rows.splice(ri, 1); closeOv(o, 220); setDay(M.day, true); P.toast(T('已从日记删除', 'Removed from the diary')); return; }
        closeOv(o, 220);
      });
    };

    /* clicks */
    let swiped = false, pressT = null, pressed = false;
    root.addEventListener('click', (e) => {
      if (swiped) { swiped = false; e.stopPropagation(); e.preventDefault(); return; }
      if (pressed) { pressed = false; e.stopPropagation(); e.preventDefault(); return; }
      const b = (s) => e.target.closest(s);
      if (b('.u3-ov')) return;
      let x;
      if ((x = b('[data-u3d-day]'))) setDay(+x.dataset.u3dDay);
      else if (b('[data-u3d-menu]')) menu();
      else if (b('[data-u3d-share]')) { if (P.bp && P.bp.openShare) P.bp.openShare({ title: T('本周城市日记', 'This week\'s city diary'), sub: `${week().m}月${week().d0}日 – ${week().m}月${week().d0 + 6}日` }); else P.toast(T('已打开系统分享', 'Opened the share sheet')); }
      else if ((x = b('[data-u3d-photo]'))) openPhoto(x.querySelector('img'), x.dataset.u3dPhoto);
      else if ((x = b('[data-u3d-prof]'))) { const n = x.dataset.u3dProf; if (n === '我') P.nav.switchTab('me'); else P.nav.push('user-profile', { name: n, id: n }); }
      else if (b('[data-u3d-settings]')) consent(false);
      else if (b('[data-u3d-cta]')) P.run(GROUPS[M.grp].ctaOn);
    });
    root.addEventListener('keydown', (e) => { if (e.key === 'Escape') { const o = root.querySelector('.u3-ov'); if (o) o.click(); } });
    root.addEventListener('contextmenu', (e) => { const row = e.target.closest('[data-u3d-row][data-mine]'); if (row) { e.preventDefault(); ctxMenu(row); } });
    root.addEventListener('pointerdown', (e) => {
      const row = e.target.closest('[data-u3d-row][data-mine]'); if (!row || e.button) return;
      pressed = false; clearTimeout(pressT);
      pressT = setTimeout(() => { pressed = true; ctxMenu(row); }, 500);
      const cancel = () => { clearTimeout(pressT); row.removeEventListener('pointerup', cancel); row.removeEventListener('pointerleave', cancel); };
      row.addEventListener('pointerup', cancel); row.addEventListener('pointerleave', cancel);
    });

    /* swipe the day row = another week (left = newer, right = older) */
    const wk = $('[data-u3d-wk]');
    let x0 = null, dx = 0;
    wk.addEventListener('pointerdown', (e) => { x0 = e.clientX; dx = 0; });
    wk.addEventListener('pointermove', (e) => { if (x0 === null) return; dx = e.clientX - x0; if (Math.abs(dx) > 8) { wk.style.transition = 'none'; wk.style.transform = `translateX(${dx * 0.5}px)`; } });
    const wend = () => { if (x0 === null) return; x0 = null; wk.style.transition = ''; wk.style.transform = ''; if (Math.abs(dx) > 8) swiped = true; setTimeout(() => { swiped = false; }, 0);
      if (dx > 50) setWeek(M.wk + 1, 1); else if (dx < -50) setWeek(M.wk - 1, -1); };
    wk.addEventListener('pointerup', wend); wk.addEventListener('pointercancel', wend); wk.addEventListener('pointerleave', wend);

    /* the header photo stretches when pulled down at the top */
    const head = $('[data-u3d-head]'); const im = $('[data-u3d-im]'); let p0 = null;
    head.addEventListener('pointerdown', (e) => { if (e.target.closest('button') || root.scrollTop > 0) return; p0 = e.clientY; });
    head.addEventListener('pointermove', (e) => { if (p0 === null) return; const d = Math.max(0, e.clientY - p0); if (d > 2) { im.style.transition = 'none'; im.style.transform = `scale(${1 + Math.min(d, 220) / 600})`; } });
    const hend = () => { if (p0 === null) return; p0 = null; im.style.transition = ''; im.style.transform = ''; };
    head.addEventListener('pointerup', hend); head.addEventListener('pointercancel', hend); head.addEventListener('pointerleave', hend);
    root.addEventListener('wheel', (e) => { if (root.scrollTop > 0 || e.deltaY >= 0 || root.classList.contains('u3-lock')) return; im.style.transform = 'scale(1.06)'; clearTimeout(im._t); im._t = setTimeout(() => { im.style.transform = ''; }, 140); }, { passive: true });

    if (st === 'consent') setTimeout(() => consent(true, true), 30);
    if (st === 'photo-open') setTimeout(() => openPhoto(null, week().days[M.day].rows[0].ph, true), 30);
  }

  /* ---------------- style (from _kit.html, only the rules used, scoped) ---------------- */
  const css = `
#phone ${S},#phone .screen.r5a[data-page="${ID}"]{background:#000!important;color:#fff}
${S}.u3-lock{overflow:hidden}
${S} .u3d{position:relative;min-height:100%;background:#000;color:#fff;font-family:-apple-system,BlinkMacSystemFont,"PingFang SC","Helvetica Neue",sans-serif}
${S} button{font:inherit;color:inherit}
${S} .u3-i{stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
${S} .u3-av{border-radius:50%;object-fit:cover;flex:0 0 auto;display:block}
${S} .u3-ini{background:#2c2c2e;color:#fff;font-weight:600;display:flex;align-items:center;justify-content:center}
${S} .u3-c{all:unset;box-sizing:border-box;cursor:pointer;width:44px;height:44px;border-radius:50%;background:rgba(44,44,46,.72);-webkit-backdrop-filter:blur(18px);backdrop-filter:blur(18px);display:flex;align-items:center;justify-content:center;color:#fff;flex:0 0 auto;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14);transition:transform .2s}
${S} .u3-c:active,${S} .u3-pill:active{transform:scale(.94)}
${S} .u3-c.big{width:72px;height:72px;cursor:default;background:#1c1c1e}
${S} .u3-bar{display:flex;align-items:center;justify-content:space-between;padding:58px 16px 0;gap:10px;position:relative;z-index:4}
${S} .u3-bar.plain{padding-top:58px}
${S} .u3-pill{all:unset;box-sizing:border-box;cursor:pointer;height:44px;border-radius:22px;padding:0 18px;background:rgba(44,44,46,.72);-webkit-backdrop-filter:blur(20px);backdrop-filter:blur(20px);display:flex;align-items:center;gap:6px;font-size:16px;font-weight:600;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14);min-width:0;max-width:calc(100% - 128px);transition:transform .2s}
${S} .u3-pill span{white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
${S} [disabled]{cursor:default;opacity:.5}
${S} .u3-dy{position:relative;height:552px;overflow:hidden;background:#1c1c1e}
${S} .u3-dy .im{position:absolute;inset:0;background-size:cover;background-position:center;transition:transform .5s cubic-bezier(.2,.9,.25,1.05);transform-origin:50% 0;will-change:transform}
${S} .u3-dy .im.b{transition:opacity .35s ease;pointer-events:none;opacity:0}
${S} .u3-dy:after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.55) 0,rgba(0,0,0,0) 26%,rgba(0,0,0,0) 42%,#000 98%);pointer-events:none;z-index:1}
${S} .u3-dy>.u3-bar{z-index:4}
${S} .u3-dy .hd{position:absolute;left:18px;right:18px;bottom:104px;z-index:3;text-shadow:0 1px 12px rgba(0,0,0,.45)}
${S} .u3-dy .hd span{font-size:15px;color:#e5e5ea}
${S} .u3-dy .wd{position:relative;display:block;height:56px;overflow:hidden;font-size:52px;font-weight:800;line-height:56px;letter-spacing:-.02em;margin-top:-2px}
${S} .u3-dy .wd span{position:absolute;left:0;top:0;font-size:inherit;color:#fff;white-space:nowrap}
${S} .wd .in-up{animation:u3dIn .42s cubic-bezier(.2,.9,.25,1.1) both}${S} .wd .out-up{animation:u3dOut .32s ease both}
${S} .wd .in-dn{animation:u3dInD .42s cubic-bezier(.2,.9,.25,1.1) both}${S} .wd .out-dn{animation:u3dOutD .32s ease both}
${S} .wd .fade{animation:u3dFade .3s ease both}
@keyframes u3dIn{from{transform:translateY(100%);opacity:0}to{transform:none;opacity:1}}@keyframes u3dOut{to{transform:translateY(-100%);opacity:0}}
@keyframes u3dInD{from{transform:translateY(-100%);opacity:0}to{transform:none;opacity:1}}@keyframes u3dOutD{to{transform:translateY(100%);opacity:0}}
@keyframes u3dFade{from{opacity:0}to{opacity:1}}
${S} .u3-wk{position:absolute;left:8px;right:8px;bottom:14px;display:grid;grid-template-columns:repeat(7,1fr);z-index:3;touch-action:pan-y;transition:transform .35s cubic-bezier(.2,.9,.25,1.05)}
${S} .u3-wk.sl-l{animation:u3dSlL .38s cubic-bezier(.2,.9,.25,1.05)}${S} .u3-wk.sl-r{animation:u3dSlR .38s cubic-bezier(.2,.9,.25,1.05)}${S} .u3-wk.edge{animation:u3dEdge .3s ease}
@keyframes u3dSlL{from{transform:translateX(40%);opacity:0}to{transform:none;opacity:1}}@keyframes u3dSlR{from{transform:translateX(-40%);opacity:0}to{transform:none;opacity:1}}@keyframes u3dEdge{40%{transform:translateX(6px)}}
${S} .u3-wk button{all:unset;cursor:pointer;display:flex;flex-direction:column;align-items:center;gap:6px;font-size:12px;color:#aeaeb2;min-height:44px;min-width:0;-webkit-tap-highlight-color:transparent}
${S} .u3-wk i{width:calc(100% - 4px);max-width:44px;aspect-ratio:1;height:auto;border-radius:50%;background:#2c2c2e center/cover;display:flex;align-items:center;justify-content:center;font-style:normal;font-size:16px;font-weight:600;color:#8e8e93;transition:box-shadow .25s,transform .35s cubic-bezier(.2,.9,.25,1.2)}
${S} .u3-wk i.p{color:#fff;text-shadow:0 0 5px #000,0 1px 2px #000;box-shadow:inset 0 0 0 24px rgba(0,0,0,.28)}
${S} .u3-wk .on{color:#fff;font-weight:600}
${S} .u3-wk .on i{box-shadow:0 0 0 2px #000,0 0 0 4px #fff,inset 0 0 0 24px rgba(0,0,0,.18);transform:scale(1.04)}
${S} .u3-wk button:focus-visible i{outline:2px solid #fff;outline-offset:4px}
${S} .u3-ppl.swap{animation:u3dFade .35s ease}
${S} .u3-row{display:flex;gap:12px;align-items:center;padding:11px 18px;background:#000;position:relative;user-select:none;-webkit-user-select:none;-webkit-touch-callout:none}
${S} .u3-row .tx{flex:1;min-width:0;display:flex;align-items:center;gap:10px}
${S} .u3-row:after{content:"";position:absolute;left:76px;right:18px;bottom:0;height:.5px;background:#2c2c2e}
${S} .u3-row:last-of-type:after{display:none}
${S} .u3-who,${S} .u3-tx,${S} .u3-thb{all:unset;cursor:pointer;box-sizing:border-box}
${S} .u3-who{border-radius:50%;min-width:46px;min-height:46px}
${S} .u3-tx{flex:1;min-width:0;min-height:44px;display:flex;flex-direction:column;justify-content:center}
${S} .u3-tx b{font-size:16px;font-weight:600;display:block}
${S} .u3-tx p{color:#8e8e93;font-size:14px;margin:1px 0 0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
${S} .u3-thb{margin-left:auto;border-radius:10px}
${S} .u3-th{width:44px;height:44px;border-radius:10px;object-fit:cover;flex:0 0 auto;display:block}
${S} .u3-who:focus-visible,${S} .u3-tx:focus-visible,${S} .u3-thb:focus-visible,${S} .u3-c:focus-visible,${S} .u3-pill:focus-visible{outline:2px solid #fff;outline-offset:2px}
${S} .u3-row.lift{position:absolute;left:0;right:0;z-index:2;background:#1c1c1e;border-radius:20px;margin:0 8px;animation:u3dLift .3s cubic-bezier(.2,.9,.25,1.1) both;box-shadow:0 18px 40px rgba(0,0,0,.6)}
${S} .u3-row.lift .tx{border:0}
@keyframes u3dLift{from{transform:scale(.97)}to{transform:scale(1.02)}}
${S} .u3-none{display:flex;flex-direction:column;align-items:center;gap:16px;padding:44px 24px;text-align:center}
${S} .u3-none b{font-size:17px;font-weight:600}
${S} .u3-none.so{min-height:600px;justify-content:center}
${S} .u3-act{all:unset;box-sizing:border-box;cursor:pointer;height:44px;border-radius:22px;padding:0 20px;font-size:15px;font-weight:600;background:#fff;color:#000;display:inline-flex;align-items:center}
${S} .u3-act.g{background:#2c2c2e;color:#fff}
${S} .u3-off{padding:18px 18px 0;color:#8e8e93;font-size:14px}
${S} .u3-off button{all:unset;cursor:pointer;color:#fff;font-weight:600;min-height:44px;display:inline-flex;align-items:center}
/* loading */
${S} .skl{background:#2c2c2e;border-radius:8px;animation:u3dPulse 1.4s ease-in-out infinite alternate}
${S} .u3-dy.u3-sk:after{display:none}
${S} .u3-wk button[disabled]{opacity:1}
@keyframes u3dPulse{from{opacity:.55}to{opacity:1}}
/* overlays */
${S} .u3-ov{position:absolute;left:0;right:0;z-index:40;overflow:hidden}
${S} .u3-ov.u3-mn,${S} .u3-ov.u3-cx{animation:u3dFade .2s ease both}
${S} .u3-ov.out{opacity:0;transition:opacity .2s}
${S} .u3-menu{position:absolute;left:50%;width:250px;margin-left:-125px;border-radius:26px;background:rgba(44,44,46,.92);-webkit-backdrop-filter:blur(30px);backdrop-filter:blur(30px);padding:8px 0;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.16),0 20px 50px rgba(0,0,0,.5);animation:u3dMenu .42s cubic-bezier(.2,.9,.25,1.12) both;transform-origin:50% 0;z-index:3}
${S} .u3-menu.sm{left:auto;right:16px;margin-left:0;width:220px;transform-origin:100% 0}
${S} .u3-menu button{all:unset;box-sizing:border-box;cursor:pointer;display:flex;align-items:center;gap:8px;width:100%;min-height:44px;padding:0 18px 0 12px;font-size:16px}
${S} .u3-menu button:active{background:rgba(255,255,255,.08)}
${S} .u3-menu .ck{width:22px;display:flex}
${S} .u3-menu .l{flex:1}
${S} .u3-menu.sm button{padding-left:18px}
${S} .u3-menu hr{border:0;height:.5px;background:#48484a;margin:6px 0}
${S} .u3-menu .r{color:#ff6961}
@keyframes u3dMenu{0%{transform:scale(.4);opacity:0}100%{transform:none;opacity:1}}
${S} .u3-mn:before{content:"";position:absolute;inset:0}
${S} .u3-blur{position:absolute;inset:0;background:rgba(0,0,0,.45);-webkit-backdrop-filter:blur(16px);backdrop-filter:blur(16px)}
/* consent sheet */
${S} .u3-cs .u3-scrim{position:absolute;inset:0;background:rgba(0,0,0,.65);animation:u3dFade .3s ease both}
${S} .u3-cs.out{opacity:1}${S} .u3-cs.out .u3-scrim{opacity:0;transition:opacity .3s}${S} .u3-cs.out .u3-sheet{transform:translateY(100%)!important;transition:transform .36s cubic-bezier(.4,0,.6,1)}
${S} .u3-sheet{position:absolute;left:0;right:0;bottom:0;height:580px;max-height:calc(100% - 60px);background:#1c1c1e;border-radius:38px 38px 50px 50px;overflow:auto;animation:u3dUp .5s cubic-bezier(.2,.9,.25,1.02) both;transition:transform .36s cubic-bezier(.2,.9,.25,1.02);touch-action:none;display:flex;flex-direction:column}
${S} .u3-cs.still .u3-sheet,${S} .u3-cs.still .u3-scrim{animation:none}
@keyframes u3dUp{from{transform:translateY(100%)}to{transform:none}}
${S} .u3-sheet .gb{width:36px;height:5px;border-radius:3px;background:#5a5a5e;margin:6px auto 0;flex:0 0 auto}
${S} .u3-shd{padding:26px 4px 0}
${S} .u3-h{font-size:28px;font-weight:700;line-height:1.15;letter-spacing:-.01em;padding:0 20px}
${S} .u3-p{color:#8e8e93;font-size:15.5px;padding:8px 20px 0}
${S} .u3-g{margin:18px 16px 0;background:#2c2c2e;border-radius:20px;overflow:hidden}
${S} .u3-g .r{display:flex;align-items:center;gap:12px;min-height:58px;padding:8px 16px;font-size:16px;position:relative}
${S} .u3-g .r+.r:before{content:"";position:absolute;left:62px;right:0;top:0;height:.5px;background:#38383a}
${S} .u3-g .nm{flex:1;min-width:0}
${S} .u3-tg{all:unset;margin-left:auto;width:52px;height:32px;border-radius:16px;background:#3a3a3c;position:relative;flex:0 0 auto;cursor:pointer;transition:background .25s}
${S} .u3-tg:after{content:"";position:absolute;left:2px;top:2px;width:28px;height:28px;border-radius:50%;background:#fff;transition:transform .3s cubic-bezier(.2,.9,.25,1.1)}
${S} .u3-tg.on{background:#fff}${S} .u3-tg.on:after{transform:translateX(20px);background:#000}
${S} .u3-tg:focus-visible{outline:2px solid #fff;outline-offset:3px}
${S} .u3-what{display:grid;gap:12px;padding:22px 26px 0;font-size:15px;color:#d1d1d6}
${S} .u3-what div{display:flex;gap:12px;align-items:center}${S} .u3-what .no{color:#8e8e93}
${S} .u3-del{all:unset;cursor:pointer;color:#ff6961;font-size:15px;min-height:44px;display:flex;align-items:center;padding:10px 26px 0}
${S} .u3-law{margin:0 0 10px;font-size:13px;line-height:1.45;color:#8e8e93;text-align:center}
${S} .u3-ft{margin-top:auto;padding:16px 16px 26px;display:grid;gap:4px}
${S} .wbtn{all:unset;box-sizing:border-box;cursor:pointer;height:54px;border-radius:27px;background:#fff;color:#000;font-weight:600;font-size:17px;display:flex;align-items:center;justify-content:center;transition:opacity .2s,transform .2s}
${S} .wbtn:active{transform:scale(.97)}${S} .wbtn[aria-disabled]{opacity:.35;cursor:default}
${S} .tbtn{all:unset;box-sizing:border-box;cursor:pointer;height:46px;color:#8e8e93;font-size:16px;display:flex;align-items:center;justify-content:center}
/* photo */
${S} .u3-ph .bg{position:absolute;inset:0;background:#000;opacity:0}
${S} .u3-ph.on .bg{opacity:1}
${S} .u3-ph.anim .bg{transition:opacity .35s ease}
${S} .u3-ph img{position:absolute;object-fit:cover;display:block}
${S} .u3-ph.anim img{transition:left .38s cubic-bezier(.2,.9,.25,1),top .38s cubic-bezier(.2,.9,.25,1),width .38s cubic-bezier(.2,.9,.25,1),height .38s cubic-bezier(.2,.9,.25,1),border-radius .38s}
${S} .u3-ph.out{transition:opacity .2s}
${S} .u3-sr{position:absolute;width:1px;height:1px;overflow:hidden;clip:rect(0 0 0 0)}
@media (prefers-reduced-motion:reduce){${S} *{animation:none!important}${S} .u3-dy .im{transition:none}${S} .u3-ph.anim img{transition:none}}
#phone.reduce-motion ${S} *{animation-duration:.01s!important}
#phone.reduce-motion ${S} .u3-dy .im:not(.b),#phone.reduce-motion ${S} .u3-wk,#phone.reduce-motion ${S} .u3-ph.anim img{transition:none!important}
#phone.reduce-motion ${S} .u3-ov,#phone.reduce-motion ${S} .wd .fade,#phone.reduce-motion ${S} .u3-ppl.swap{animation:u3dFade .2s ease both!important}
#phone.reduce-motion ${S} .u3-cs .u3-sheet{animation:u3dFade .2s ease both!important}
`;
  const tag = document.createElement('style'); tag.id = 'u3-crew-diary-css'; tag.textContent = css; document.head.appendChild(tag);
})(window.Proto);
