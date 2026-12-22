/* review lane D2 (owner 12-22, wave 1224): design language v2 kit.
   Shared by #/design-language-v2 and the three home directions #/home2-a, #/home2-b, #/home2-c.
   Everything is scoped under `.v2` / `v2-` so no existing page changes.

   What this kit adds (the "new" column of the component inventory):
   atmosphere backgrounds · hero demo card · grouped r28 cards with grey footer text · 2-up tiles · stepper row ·
   3×2 chip grid · floating bottom search · circular floating buttons · quick-action tiles with 3D orbs ·
   focused task card (From / To) · mixed-weight headline · centred icon-tile header · text tabs · two-button bottom bar ·
   the three brand motif candidates (印仔 seal, 灯灯 lantern, 针针 pin) · a monochrome line icon set · the games drawer. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const at = (o) => P.ui.attrs(o);
  const V = (P.v2 = P.v2 || {});
  V.at = at;

  /* ---------------- palette v2 · 夜游 Dusk ----------------
     Keeps the mini-program's player-dark identity (near-black canvas, white type) and adds atmosphere:
     a dusk-violet sky at the top of the page, a faint lantern glow low down, depth through translucent cards.
     The warm accent (lantern amber) is used once per screen at most; seal red only lives inside the motif. */
  V.pal = {
    night: '#0C0B0F', dusk: '#221C33', plum: '#2E2342', card: 'rgba(255,255,255,.055)', cardHi: 'rgba(255,255,255,.09)',
    ink: '#F4F1EC', ink2: 'rgba(244,241,236,.62)', ink3: 'rgba(244,241,236,.40)',
    lantern: '#F2B36B', seal: '#C8372D', jade: '#7FD1B9', lilac: '#B9A8F0', river: '#7FA7E8',
  };

  /* ---------------- monochrome line icons (1.7 stroke, 24 grid) ---------------- */
  const S = (d, extra) => `<path fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" d="${d}"${extra || ''}/>`;
  V.icons = {
    search: S('M10.5 4a6.5 6.5 0 1 0 0 13 6.5 6.5 0 0 0 0-13zm4.8 11.3L20 20'),
    pin: S('M12 21s-6.5-6-6.5-11a6.5 6.5 0 0 1 13 0c0 5-6.5 11-6.5 11z') + S('M12 7.6a2.4 2.4 0 1 0 0 4.8 2.4 2.4 0 0 0 0-4.8z'),
    bell: S('M6 16.5V11a6 6 0 0 1 12 0v5.5l1.5 1.5h-15zM10 20.5a2.2 2.2 0 0 0 4 0'),
    scan: S('M4 8V5.5A1.5 1.5 0 0 1 5.5 4H8m8 0h2.5A1.5 1.5 0 0 1 20 5.5V8m0 8v2.5a1.5 1.5 0 0 1-1.5 1.5H16m-8 0H5.5A1.5 1.5 0 0 1 4 18.5V16M7 12h10'),
    map: S('M3.5 6.5 9 4.5l6 2 5.5-2v13l-5.5 2-6-2-5.5 2zM9 4.5v13m6-11v13'),
    ticket: S('M4 7.5A1.5 1.5 0 0 1 5.5 6h13A1.5 1.5 0 0 1 20 7.5V10a2 2 0 0 0 0 4v2.5a1.5 1.5 0 0 1-1.5 1.5h-13A1.5 1.5 0 0 1 4 16.5V14a2 2 0 0 0 0-4zM14 6v12', ' stroke-dasharray="0"'),
    dice: S('M5.5 4h13A1.5 1.5 0 0 1 20 5.5v13a1.5 1.5 0 0 1-1.5 1.5h-13A1.5 1.5 0 0 1 4 18.5v-13A1.5 1.5 0 0 1 5.5 4z') + '<circle cx="8.5" cy="8.5" r="1.3" fill="currentColor"/><circle cx="15.5" cy="15.5" r="1.3" fill="currentColor"/><circle cx="12" cy="12" r="1.3" fill="currentColor"/>',
    compass: S('M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18z') + S('m15.5 8.5-2 5-5 2 2-5z'),
    chev: S('m9.5 5.5 6.5 6.5-6.5 6.5'),
    down: S('m6.5 9.5 5.5 5.5 5.5-5.5'),
    back: S('M15 5.5 8.5 12l6.5 6.5'),
    check: S('m5 12.5 4.5 4.5L19 7.5'),
    xmark: S('M6.5 6.5l11 11m0-11-11 11'),
    plus: S('M12 5v14M5 12h14'),
    minus: S('M5 12h14'),
    moon: S('M19.5 14.5A8 8 0 1 1 9.5 4.5a6.5 6.5 0 0 0 10 10z'),
    camera: S('M4 8.5A1.5 1.5 0 0 1 5.5 7h2.3L9.3 5h5.4l1.5 2h2.3A1.5 1.5 0 0 1 20 8.5v9a1.5 1.5 0 0 1-1.5 1.5h-13A1.5 1.5 0 0 1 4 17.5z') + S('M12 9.5a3.5 3.5 0 1 0 0 7 3.5 3.5 0 0 0 0-7z'),
    walk: S('M13 4.5a1.5 1.5 0 1 0 0 .1M11 8.5l-2.5 3 1 1 3-1.5 1.5 3-2 6.5m-1-7-3 7M14 11l3 1.5'),
    route: S('M6 18.5a2 2 0 1 0 0 .1M18 5.5a2 2 0 1 0 0 .1M6 16.5V12a3 3 0 0 1 3-3h6a3 3 0 0 0 3-3'),
    spark: S('M12 3.5l1.8 5.2 5.2 1.8-5.2 1.8L12 17.5l-1.8-5.2L5 10.5l5.2-1.8z'),
    people: S('M9 11a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM3.5 19c.6-3.2 2.8-5 5.5-5s4.9 1.8 5.5 5M16 11a2.5 2.5 0 1 0 0-5M17.5 14c1.8.4 3 1.9 3.3 4.5'),
    store: S('M4.5 9.5V19h15V9.5M3.5 9.5 5 5h14l1.5 4.5a2.5 2.5 0 0 1-5 0 2.5 2.5 0 0 1-5 0 2.5 2.5 0 0 1-5 0zM10 19v-4.5h4V19'),
    pen: S('M5 19l1-4L15.5 5.5a2.1 2.1 0 0 1 3 3L9 18z M13.5 7.5l3 3'),
    clock: S('M12 3.5a8.5 8.5 0 1 0 0 17 8.5 8.5 0 0 0 0-17zM12 7.5V12l3 2'),
    layers: S('m12 4 8.5 4.5L12 13 3.5 8.5zm-8.5 8L12 17l8.5-4.5'),
    loc: S('M20 4 4 10.5l7 2.5 2.5 7z'),
    mist: S('M4 9h12M7 13h13M4 17h10'),
    flag: S('M6 21V4m0 1h10l-2 4 2 4H6'),
    gear: S('M12 9a3 3 0 1 0 0 6 3 3 0 0 0 0-6z') + S('M12 3v2.5M12 18.5V21M3 12h2.5M18.5 12H21M5.6 5.6l1.8 1.8M16.6 16.6l1.8 1.8M5.6 18.4l1.8-1.8M16.6 7.4l1.8-1.8'),
    aa: '<text x="2.5" y="18" font-family="-apple-system,PingFang SC,sans-serif" font-weight="600" font-size="15" fill="currentColor">Aa</text>',
    bolt: S('M13 3 5.5 13.5H12L11 21l7.5-10.5H12z'),
    book: S('M5 5.5A1.5 1.5 0 0 1 6.5 4H19v14H6.5A1.5 1.5 0 0 0 5 19.5zM5 19.5A1.5 1.5 0 0 0 6.5 21H19'),
  };
  V.I = (n, s) => `<svg width="${s || 20}" height="${s || 20}" viewBox="0 0 24 24" aria-hidden="true">${V.icons[n] || P.icons[n] || ''}</svg>`;

  /* ---------------- brand motif candidates ----------------
     印仔 seal · 灯灯 lantern · 针针 pin. Each is one SVG with two cartoon eyes that can look left / right / up,
     blink, or squash (stamp press). `o.look` = 'l' | 'r' | 'u' | 'c'. */
  const eyes = (cx, cy, gap, r, look) => {
    const d = { l: [-1.1, 0], r: [1.1, 0], u: [0, -1.2], c: [0, 0.3], d: [0, 1.1] }[look || 'c'];
    const one = (x) => `<g class="v2-eye"><ellipse cx="${x}" cy="${cy}" rx="${r}" ry="${r * 1.18}" fill="#fff"/><circle cx="${x + d[0] * r * 0.38}" cy="${cy + d[1] * r * 0.38}" r="${r * 0.52}" fill="#14110F"/><circle cx="${x + d[0] * r * 0.38 - r * 0.18}" cy="${cy + d[1] * r * 0.38 - r * 0.2}" r="${r * 0.16}" fill="#fff"/></g>`;
    return one(cx - gap / 2) + one(cx + gap / 2);
  };
  V.mascot = (kind, size, o) => {
    o = o || {}; const z = size || 64; const look = o.look || 'c';
    let body = '';
    if (kind === 'lantern') {
      body = `<defs><radialGradient id="v2lg${z}" cx="50%" cy="45%" r="60%"><stop offset="0" stop-color="#FFD9A0"/><stop offset=".6" stop-color="#F2A04E"/><stop offset="1" stop-color="#C9652A"/></radialGradient></defs>
        <circle cx="32" cy="35" r="30" fill="#F2B36B" opacity=".14"/>
        <rect x="24" y="7" width="16" height="6" rx="2.5" fill="#3A2A22"/><path d="M32 2v5" stroke="#3A2A22" stroke-width="2" stroke-linecap="round"/>
        <ellipse cx="32" cy="34" rx="21" ry="20" fill="url(#v2lg${z})"/>
        <path d="M18 34c0-10 6-17 14-19M46 34c0-10-6-17-14-19M18 34c0 10 6 17 14 19M46 34c0 10-6 17-14 19" stroke="#B45A24" stroke-width="1.2" fill="none" opacity=".45"/>
        <rect x="25" y="53" width="14" height="5" rx="2.2" fill="#3A2A22"/><path d="M30 58v4m4-4v4" stroke="#C8372D" stroke-width="1.6" stroke-linecap="round"/>
        ${eyes(32, 33, 13, 4.6, look)}`;
    } else if (kind === 'pin') {
      body = `<defs><linearGradient id="v2pg${z}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#E9E3FF"/><stop offset="1" stop-color="#A996EE"/></linearGradient></defs>
        <ellipse cx="32" cy="60" rx="10" ry="2.6" fill="#000" opacity=".35"/>
        <path d="M32 58C22 46 12 36 12 25a20 20 0 0 1 40 0c0 11-10 21-20 33z" fill="url(#v2pg${z})"/>
        <path d="M32 58C22 46 12 36 12 25a20 20 0 0 1 3-10.6" stroke="#fff" stroke-width="1.4" fill="none" opacity=".55"/>
        ${eyes(32, 25, 14, 5, look)}`;
    } else {
      /* seal 印仔: a wooden knob on a red seal block; the face is the side of the block */
      const sq = o.squash ? ' transform="translate(0 6) scale(1 .86)" transform-origin="32 40"' : '';
      body = `<defs><linearGradient id="v2sg${z}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#E05246"/><stop offset="1" stop-color="#A8261E"/></linearGradient><linearGradient id="v2sk${z}" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#7A4E33"/><stop offset=".5" stop-color="#B07A52"/><stop offset="1" stop-color="#7A4E33"/></linearGradient></defs>
        <ellipse cx="32" cy="60" rx="18" ry="2.6" fill="#000" opacity=".35"/>
        <g${sq}><path d="M25 21c-2-9 2-16 7-16s9 7 7 16z" fill="url(#v2sk${z})"/><rect x="22" y="19" width="20" height="5" rx="2" fill="#5E3B27"/>
        <rect x="12" y="24" width="40" height="33" rx="7" fill="url(#v2sg${z})"/><rect x="12" y="51" width="40" height="6" rx="3" fill="#8E1E17" opacity=".75"/>
        <path d="M15 28h10" stroke="#fff" stroke-width="1.6" stroke-linecap="round" opacity=".35"/>
        ${eyes(32, 38, 14, 4.8, look)}</g>`;
    }
    return `<svg class="v2-mascot${o.cls ? ' ' + o.cls : ''}" width="${z}" height="${z}" viewBox="0 0 64 64" aria-hidden="true">${body}</svg>`;
  };
  V.MOTIFS = [
    { key: 'seal', name: '印仔', en: 'Yinzai · the seal', line: '一枚长了眼睛的印章。走到哪，盖到哪。', why: '和印章册、到店盖章、朱印一脉相承；按下去的动作本身就是品牌动效。', rec: true },
    { key: 'lantern', name: '灯灯', en: 'Dengdeng · the lantern', line: '一盏夜里出门的纸灯笼。', why: '夜游、外滩夜行、圣诞颂歌都在晚上；暖光天然就是点缀色。' },
    { key: 'pin', name: '针针', en: 'Zhenzhen · the pin', line: '一颗会东张西望的地图针。', why: '最直白的“城市探索”；在地图上一眼能认出“这是城瘾的点”。' },
  ];

  /* ---------------- games drawer (the three finished builds, unchanged inside) ---------------- */
  V.GAMES = [
    { id: 'monopoly', name: '城市大富翁', line: '到店打卡，占下整条街', img: 'assets/gameplay/cover-9914601.jpg', ic: 'dice' },
    { id: 'city-fog', name: '城市迷雾', line: '随便走走，走过的街会被点亮', img: 'assets/home-search/fog.jpg', ic: 'mist' },
    { id: 'orient-world', name: '城市定向', line: '跟着故事，一站一站解锁', img: 'assets/gameplay/cover-9913601.jpg', ic: 'flag' },
  ];
  P.sheets = P.sheets || {};
  const gamesSheet = () => `<div class="v2 v2-sheet"><div class="v2-sh-head"><span class="v2-sh-ic">${V.I('dice', 22)}</span><b>玩法</b><span>三种玩法，共用一本印章册</span></div>
    <div class="v2-card">${V.GAMES.map((g) => `<div class="v2-row" ${at({ push: g.id })} role="button" aria-label="${g.name}"><span class="v2-thumb" style="background-image:url(${g.img})"></span><div class="tx"><b>${g.name}</b><span>${g.line}</span></div>${V.I('chev', 14)}</div>`).join('')}</div>
    <p class="v2-foot">已经做好的三款游戏，点进去就是完整的游戏本身。</p>
    <div class="v2-card"><div class="v2-row" ${at({ push: 'play-hub' })} role="button"><span class="v2-rowic">${V.I('compass', 20)}</span><div class="tx"><b>开始漫游</b><span>玩法平台 · 漫游记录 · 护照</span></div>${V.I('chev', 14)}</div></div></div>`;
  P.sheets.v2games = gamesSheet;
  V.gamesSheet = gamesSheet;

  /* ---------------- small builders ---------------- */
  V.card = (inner, o) => `<div class="v2-card${o && o.cls ? ' ' + o.cls : ''}"${o && o.on ? ' ' + at(o.on) + ' role="button"' : ''}>${inner}</div>${o && o.foot ? `<p class="v2-foot">${o.foot}</p>` : ''}`;
  V.row = (o) => `<div class="v2-row"${o.on ? ' ' + at(o.on) + ' role="button"' : ''}${o.label ? ` aria-label="${esc(o.label)}"` : ''}>${o.img ? `<span class="v2-thumb" style="background-image:url(${o.img})"></span>` : o.icon ? `<span class="v2-rowic">${V.I(o.icon, 20)}</span>` : ''}<div class="tx"><b>${o.title}</b>${o.sub ? `<span>${o.sub}</span>` : ''}</div>${o.value ? `<em>${o.value}</em>` : ''}${o.toggle != null ? `<button class="toggle${o.toggle ? ' on' : ''}" data-toggle aria-label="${esc(o.title)}"></button>` : V.I('chev', 14)}</div>`;
  V.fab = (icon, on, label, cls, extra) => `<button class="v2-fab${cls ? ' ' + cls : ''}" ${at(on)}${extra ? ' ' + extra : ''} aria-label="${label}">${V.I(icon, 20)}</button>`;
  V.pill = (t, on, cls, extra) => `<button class="v2-pill${cls ? ' ' + cls : ''}" ${at(on)}${extra ? ' ' + extra : ''}>${t}</button>`;
  V.orb = (icon, hue) => `<span class="v2-orb" style="--h:${hue}">${V.I(icon, 26)}</span>`;
  V.stepper = (label, val, unit, sub) => `<div class="v2-stepper" data-v2step data-v="${val}" data-unit="${unit || ''}"><div class="tx"><b>${label}</b>${sub ? `<span>${sub}</span>` : ''}</div><div class="ctl"><button data-v2s="-1" aria-label="减少">${V.I('minus', 18)}</button><output>${val}${unit || ''}</output><button data-v2s="1" aria-label="增加">${V.I('plus', 18)}</button></div></div>`;
  V.chipgrid = (items, sel) => `<div class="v2-chipgrid" role="radiogroup">${items.map((t, i) => `<button role="radio" aria-checked="${i === sel}" class="${i === sel ? 'on' : ''}" data-v2chip>${t}</button>`).join('')}</div>`;
  V.fsearch = (ph, on, mascot) => `<div class="v2-fsearch" ${at(on)} role="button" aria-label="搜索">${mascot ? V.mascot(mascot, 30, { look: 'r' }) : V.I('search', 18)}<span>${ph}</span>${V.I('search', 18)}</div>`;

  /* delegated behaviour for kit controls (stepper, chip grid, text tabs) */
  document.addEventListener('click', (e) => {
    const s = e.target.closest('[data-v2s]');
    if (s) { const w = s.closest('[data-v2step]'); const step = w.dataset.step ? +w.dataset.step : 10; let v = +w.dataset.v + (+s.dataset.v2s) * step; v = Math.max(+(w.dataset.min || 50), Math.min(+(w.dataset.max || 200), v)); w.dataset.v = v; const out = w.querySelector('output'); out.textContent = v + w.dataset.unit; out.classList.remove('bump'); void out.offsetWidth; out.classList.add('bump'); return; }
    const c = e.target.closest('[data-v2chip]');
    if (c) { c.parentNode.querySelectorAll('button').forEach((b) => { b.classList.toggle('on', b === c); b.setAttribute('aria-checked', String(b === c)); }); return; }
    const t = e.target.closest('[data-v2tab]');
    if (t) { const g = t.parentNode; g.querySelectorAll('[data-v2tab]').forEach((b) => b.classList.toggle('on', b === t)); const host = g.closest('[data-v2tabs]'); if (host) host.querySelectorAll('[data-v2pane]').forEach((p) => { p.hidden = p.dataset.v2pane !== t.dataset.v2tab; }); }
  });

  /* ---------------- styles ---------------- */
  const css = document.createElement('style');
  css.id = 'v2-kit';
  css.textContent = `
.v2{--n:#0C0B0F;--ink:#F4F1EC;--ink2:rgba(244,241,236,.62);--ink3:rgba(244,241,236,.40);--card:rgba(255,255,255,.055);--card-hi:rgba(255,255,255,.09);--lantern:#F2B36B;--seal:#C8372D;--r:28px;color:var(--ink);font-family:var(--sys)}
.v2.v2-screen{position:relative;min-height:100%}
.screen:has(>.v2-screen){background:#0C0B0F}
.v2-atmo{position:absolute;left:0;right:0;top:0;height:760px;pointer-events:none;z-index:0;
  background:radial-gradient(120% 60% at 20% -10%,rgba(122,96,196,.42),rgba(122,96,196,0) 60%),radial-gradient(90% 50% at 100% 8%,rgba(64,92,170,.30),rgba(64,92,170,0) 62%),radial-gradient(80% 40% at 50% 85%,rgba(242,179,107,.07),rgba(242,179,107,0) 70%),linear-gradient(180deg,#1C1729 0%,#14111C 38%,#0C0B0F 100%)}
.v2-atmo.warm{background:radial-gradient(110% 55% at 80% -8%,rgba(242,150,80,.26),rgba(242,150,80,0) 60%),radial-gradient(90% 50% at 0% 10%,rgba(120,90,190,.30),rgba(120,90,190,0) 62%),linear-gradient(180deg,#1A1420 0%,#120F15 40%,#0C0B0F 100%)}
.v2 .v2-in{position:relative;z-index:1}
.v2-sbar{position:sticky;top:0;height:66px;margin-bottom:-66px;z-index:25;pointer-events:none;opacity:0;transition:opacity .25s;background:linear-gradient(180deg,rgba(12,11,15,.96),rgba(12,11,15,.82) 62%,rgba(12,11,15,0))}
.screen.scrolled .v2-sbar{opacity:1}
.v2-card{margin:0 16px;background:var(--card);border-radius:var(--r);overflow:hidden;position:relative;backdrop-filter:blur(14px);-webkit-backdrop-filter:blur(14px)}
.v2-card[role=button],.v2-row[role=button],.v2-qa button,.v2-tile,.v2-pill,.v2-fab,.v2-fsearch{transition:transform .32s var(--spring);cursor:pointer}
.v2-card[role=button]:active,.v2-qa button:active,.v2-tile:active,.v2-pill:active,.v2-fab:active,.v2-fsearch:active{transform:scale(.96)}
.v2-foot{margin:8px 32px 26px;font:400 13px/1.45 var(--sys);color:var(--ink3)}
.v2-row{display:flex;align-items:center;gap:14px;min-height:64px;padding:10px 18px;color:var(--ink3)}
.v2-row+.v2-row{box-shadow:inset 0 .5px 0 rgba(255,255,255,.07)}
.v2-row:active{background:rgba(255,255,255,.04)}
.v2-row .tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:2px}
.v2-row .tx b{font:600 16px/1.3 var(--sys);color:var(--ink)}
.v2-row .tx span{font:400 13px/1.35 var(--sys);color:var(--ink2);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.v2-row em{font:500 15px var(--sys);font-style:normal;color:var(--ink2)}
.v2-thumb{flex:none;width:44px;height:44px;border-radius:12px;background:#222 center/cover}
.v2-rowic{flex:none;width:36px;height:36px;border-radius:11px;background:var(--card-hi);display:grid;place-items:center;color:var(--ink)}
.v2-sec{display:flex;align-items:baseline;justify-content:space-between;margin:30px 32px 10px}
.v2-sec h3{margin:0;font:700 20px var(--sysd);letter-spacing:-.2px}
.v2-sec button{background:none;border:0;color:var(--ink2);font:500 14px var(--sys);display:flex;align-items:center;gap:2px;padding:6px 0}
.v2-hero{margin:0 16px;border-radius:var(--r);position:relative;overflow:hidden;background:linear-gradient(160deg,rgba(185,168,240,.22),rgba(127,167,232,.10) 55%,rgba(255,255,255,.03));box-shadow:inset 0 0 0 .5px rgba(255,255,255,.10)}
.v2-fab{width:48px;height:48px;border-radius:50%;border:0;display:grid;place-items:center;color:var(--ink);background:rgba(44,40,52,.62);backdrop-filter:blur(20px) saturate(170%);-webkit-backdrop-filter:blur(20px) saturate(170%);box-shadow:inset 0 0 0 .5px rgba(255,255,255,.18),0 8px 24px rgba(0,0,0,.35)}
.v2-fab.light{background:#F4F1EC;color:#121014}
.v2-fab.sm{width:40px;height:40px}
.v2-pill{height:54px;border-radius:27px;border:0;padding:0 26px;font:600 17px var(--sys);background:#F4F1EC;color:#121014;display:inline-flex;align-items:center;justify-content:center;gap:8px}
.v2-pill.dark{background:#000;color:#fff;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.2)}
.v2-pill.warm{background:var(--lantern);color:#1B130B}
.v2-pill.ghost{background:var(--card-hi);color:var(--ink)}
.v2-tiles2{display:grid;grid-template-columns:1fr 1fr;gap:12px;margin:0 16px}
.v2-tile{background:var(--card);border-radius:24px;padding:16px;min-height:132px;display:flex;flex-direction:column;justify-content:space-between;position:relative;overflow:hidden}
.v2-tile b{font:600 15px var(--sys)} .v2-tile span{font:400 13px var(--sys);color:var(--ink2)}
.v2-stepper{display:flex;align-items:center;gap:12px;padding:12px 12px 12px 18px;min-height:64px}
.v2-stepper .tx{flex:1;display:flex;flex-direction:column;gap:2px} .v2-stepper .tx b{font:600 16px var(--sys)} .v2-stepper .tx span{font:400 13px var(--sys);color:var(--ink2)}
.v2-stepper .ctl{display:flex;align-items:center;background:var(--card-hi);border-radius:22px;height:44px}
.v2-stepper .ctl button{width:44px;height:44px;border:0;background:none;color:var(--ink);display:grid;place-items:center;border-radius:22px}
.v2-stepper .ctl button:active{background:rgba(255,255,255,.08)}
.v2-stepper output{min-width:56px;text-align:center;font:600 16px var(--sysd);font-variant-numeric:tabular-nums}
.v2-stepper output.bump{animation:v2bump .38s var(--spring)}
@keyframes v2bump{0%{transform:scale(1)}35%{transform:scale(1.14)}100%{transform:scale(1)}}
.v2-chipgrid{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;padding:14px}
.v2-chipgrid button{height:44px;border-radius:22px;border:0;background:var(--card-hi);color:var(--ink);font:500 15px var(--sys);transition:background .2s,color .2s,transform .3s var(--spring)}
.v2-chipgrid button.on{background:#F4F1EC;color:#121014}
.v2-chipgrid button:active{transform:scale(.94)}
.v2-fsearch{position:absolute;left:16px;right:16px;height:54px;border-radius:27px;display:flex;align-items:center;gap:10px;padding:0 18px 0 12px;color:var(--ink2);background:rgba(40,36,48,.66);backdrop-filter:blur(24px) saturate(180%);-webkit-backdrop-filter:blur(24px) saturate(180%);box-shadow:inset 0 0 0 .5px rgba(255,255,255,.16),0 12px 30px rgba(0,0,0,.4);z-index:20}
.v2-fsearch span{flex:1;font:400 16px var(--sys)}
.v2-fsearch.inline{position:relative;left:auto;right:auto;margin:0 16px}
.v2-orb{--h:30;width:52px;height:52px;border-radius:18px;display:grid;place-items:center;color:#fff;position:relative;
  background:radial-gradient(circle at 32% 26%,hsla(var(--h),90%,82%,.95),hsla(var(--h),70%,56%,.92) 45%,hsla(var(--h),62%,30%,1) 100%);
  box-shadow:inset 0 -6px 12px rgba(0,0,0,.28),inset 0 3px 6px rgba(255,255,255,.35),0 10px 18px hsla(var(--h),70%,30%,.38)}
.v2-orb svg{filter:drop-shadow(0 1px 1px rgba(0,0,0,.35))}
.v2-orb svg path{stroke-width:2}
.v2-qa{display:grid;grid-template-columns:repeat(4,1fr);gap:10px;margin:0 16px}
.v2-qa button{border:0;background:var(--card);border-radius:24px;padding:14px 0 12px;display:flex;flex-direction:column;align-items:center;gap:10px;color:var(--ink);font:500 13px var(--sys)}
.v2-headline{margin:0 24px;font:700 32px/1.18 var(--sysd);letter-spacing:-.6px;color:var(--ink)}
.v2-headline .g{color:rgba(244,241,236,.38)}
.v2-headline .ii{display:inline-grid;place-items:center;width:40px;height:30px;border-radius:15px;vertical-align:-3px;margin:0 2px;color:var(--ink);background:var(--card-hi)}
.v2-ctitle{display:flex;flex-direction:column;align-items:center;text-align:center;gap:6px;padding:12px 40px 24px}
.v2-ctitle .tile{width:64px;height:64px;border-radius:20px;background:var(--card-hi);display:grid;place-items:center;margin-bottom:8px;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.12)}
.v2-ctitle b{font:700 24px var(--sysd)} .v2-ctitle span{font:400 15px/1.4 var(--sys);color:var(--ink2)}
.v2-ttabs{display:flex;gap:22px;margin:0 24px;font:600 16px var(--sys)}
.v2-ttabs button{background:none;border:0;padding:6px 0;color:var(--ink3);font:inherit}
.v2-ttabs button.on{color:var(--ink)}
.v2-bar2{position:absolute;left:0;right:0;bottom:0;display:flex;gap:10px;padding:14px 16px 34px;background:linear-gradient(180deg,rgba(12,11,15,0),#0C0B0F 30%);z-index:20}
.v2-bar2 .v2-pill{flex:1}
.v2-task{margin:0 16px;border-radius:var(--r);background:var(--card);padding:18px;position:relative}
.v2-task .leg{display:flex;align-items:center;gap:14px;min-height:46px}
.v2-task .leg .d{width:12px;height:12px;border-radius:50%;border:2px solid var(--ink2);flex:none}
.v2-task .leg .d.to{background:var(--lantern);border-color:var(--lantern)}
.v2-task .leg .tx{flex:1;display:flex;flex-direction:column} .v2-task .leg small{font:400 12px var(--sys);color:var(--ink3)} .v2-task .leg b{font:600 17px var(--sys)}
.v2-task .rail{position:absolute;left:23px;top:44px;height:34px;border-left:2px dotted rgba(244,241,236,.28)}
.v2-sheet{padding:0 0 18px}
.v2-sh-head{display:flex;flex-direction:column;align-items:center;gap:4px;padding:6px 24px 20px;text-align:center}
.v2-sh-head b{font:700 22px var(--sysd)} .v2-sh-head span{font:400 14px var(--sys);color:var(--ink2)}
.v2-sh-ic{width:56px;height:56px;border-radius:18px;background:var(--card-hi);display:grid;place-items:center;margin-bottom:8px}
.sheet .v2-card{margin:0}
.sheet .v2-foot{margin:8px 16px 20px}
.v2-mascot .v2-eye{transform-box:fill-box;transform-origin:center;animation:v2blink 5.2s infinite}
@keyframes v2blink{0%,94%,100%{transform:scaleY(1)}96%{transform:scaleY(.08)}}
.v2-float{animation:v2float 4.6s ease-in-out infinite}
@keyframes v2float{0%,100%{transform:translateY(0)}50%{transform:translateY(-6px)}}
.v2-kick{font:600 12px var(--sys);letter-spacing:.6px;color:var(--ink3);text-transform:uppercase}
@media (prefers-reduced-motion:reduce){.v2-mascot .v2-eye,.v2-float{animation:none}}
.phone.reduce-motion .v2-mascot .v2-eye,.phone.reduce-motion .v2-float{animation:none}
`;
  document.head.appendChild(css);
})(window.Proto);
