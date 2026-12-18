/* Lane roam-journey · shared base: lane CSS (classes are written as "§x" in templates and expand to
   ".roam-journey-x"), the stylised city map, the date-wheel sheet, delegated actions and sample data.
   Pages live in roam.js / journey.js / p3.js / tools.js. */
(function (P) {
  'use strict';
  const PFX = 'roam-journey-';
  const X = (s) => (typeof s === 'string' ? s.replace(/§/g, PFX) : s);
  const RJ = (P.rj = { X, arg: null, st: {} });
  const A = (n) => 'assets/roam-journey/' + n;
  RJ.A = A;
  RJ.q = (root, sel) => root.querySelector(X(sel));
  RJ.qa = (root, sel) => [...root.querySelectorAll(X(sel))];
  RJ.alive = (el) => !!(el && el.isConnected);
  RJ.reduced = () => window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  /* Page wrapper: expands § in render/sheets/nav output so templates stay short. */
  RJ.page = function (def) {
    const r = def.render;
    def.render = (ctx) => X(r(ctx));
    if (def.sheets) Object.keys(def.sheets).forEach((k) => { const f = def.sheets[k]; def.sheets[k] = (ctx) => { const v = f(ctx); return typeof v === 'string' ? X(v) : Object.assign({}, v, { html: X(v.html) }); }; });
    if (typeof def.nav === 'function') { const n = def.nav; def.nav = (ctx) => n(ctx); }
    def.area = def.area || '漫游';
    P.page(def);
  };

  /* ---------- delegated actions: data-rjact="name" (custom behaviour the declarative attrs can't express) ---------- */
  RJ.acts = {};
  RJ.act = (name, fn) => { RJ.acts[name] = fn; };
  document.addEventListener('click', (e) => {
    const phone = document.getElementById('phone');
    const t = e.target.closest && e.target.closest('[data-rjact]');
    if (!t || !phone || !phone.contains(t)) return;
    const fn = RJ.acts[t.dataset.rjact];
    if (fn) { e.preventDefault(); fn(t, e); }
  });
  RJ.top = () => { const s = document.querySelectorAll('#stack > .screen'); return s[s.length - 1]; };
  // open a page/app sheet with an argument: data-rjact="sheet" data-name="poi" data-arg="p2"
  RJ.act('sheet', (t) => { RJ.arg = t.dataset.arg; const inSheet = t.closest('.sheet'); if (inSheet) { P.closeOverlays(); setTimeout(() => P.openSheet(t.dataset.name, 'full' in t.dataset), 320); } else P.openSheet(t.dataset.name, 'full' in t.dataset); });
  // swap between sibling pages (album head chips) without growing the stack
  RJ.act('swap', (t) => { const id = t.dataset.id; const top = RJ.top(); if (top && top.dataset.page === id) return; P.nav.pop(); setTimeout(() => P.nav.push(id), 60); });
  // single-select inside a group: data-rjact="pick" on children of [data-pickgroup]
  RJ.act('pick', (t) => { const g = t.closest('[data-pickgroup]'); if (!g) return; g.querySelectorAll('[data-rjact="pick"]').forEach((x) => x.classList.toggle('on', x === t)); if (t.dataset.toast) P.toast(t.dataset.toast); });
  RJ.act('toast', (t) => P.toast(t.dataset.msg));
  // star rating: data-rjact="star" data-n="3" inside [data-stars]
  RJ.act('star', (t) => { const g = t.closest('[data-stars]'); const n = +t.dataset.n; g.dataset.value = n; g.querySelectorAll('[data-rjact="star"]').forEach((x) => x.classList.toggle('on', +x.dataset.n <= n)); g.dispatchEvent(new CustomEvent('rjstar', { bubbles: true, detail: n })); });

  /* ---------- date wheel sheet (native UIDatePicker .wheels look) ---------- */
  const pad = (n) => String(n).padStart(2, '0');
  RJ.ymd = (d) => d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate());
  RJ.today = new Date(2026, 11, 11);
  RJ.addDays = (d, n) => new Date(d.getFullYear(), d.getMonth(), d.getDate() + n);
  RJ.act('date', (t) => {
    RJ.dateReq = { target: t.dataset.target, title: t.dataset.title || '选择日期', value: (document.getElementById(t.dataset.target) || {}).textContent || RJ.ymd(RJ.today), then: t.dataset.then || '' };
    P.openSheet('rjdate');
    setTimeout(() => {
      const [y, m, d] = RJ.dateReq.value.split('-').map(Number);
      const sh = document.getElementById('sheet');
      const set = (k, i) => { const c = sh.querySelector(X(`.§wheel[data-k="${k}"]`)); if (c) c.scrollTop = i * 36; };
      set('y', y - 2023); set('m', m - 1); set('d', d - 1);
    }, 40);
  });
  P.sheets.rjdate = () => {
    const col = (k, arr) => `<div class="§wheel" data-k="${k}"><div class="§wpad"></div>${arr.map((v) => `<div class="§wi">${v}</div>`).join('')}<div class="§wpad"></div></div>`;
    const years = [2023, 2024, 2025, 2026, 2027, 2028].map((y) => y + ' 年');
    const months = Array.from({ length: 12 }, (_, i) => i + 1 + ' 月');
    const days = Array.from({ length: 31 }, (_, i) => i + 1 + ' 日');
    return X(`<div class="§sheethd"><button class="tt-gx" data-close aria-label="关闭">${P.icon('xmark', 17)}</button><b>${P.esc((RJ.dateReq || {}).title || '选择日期')}</b><button class="tt-gc" style="font-weight:600" data-rjact="dateok" data-keep aria-label="完成">${P.icon('check', 18)}</button></div>
      <div class="§wheels"><div class="§wsel"></div>${col('y', years)}${col('m', months)}${col('d', days)}</div>`);
  };
  RJ.act('dateok', () => {
    const sh = document.getElementById('sheet');
    const get = (k) => { const c = sh.querySelector(X(`.§wheel[data-k="${k}"]`)); return Math.round(c.scrollTop / 36); };
    const d = new Date(2023 + get('y'), get('m'), 1);
    const last = new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate();
    const v = d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(Math.min(get('d') + 1, last));
    const el = document.getElementById(RJ.dateReq.target);
    if (el) { el.textContent = v; el.dispatchEvent(new CustomEvent('rjdate', { bubbles: true, detail: v })); }
    P.closeOverlays();
  });

  /* ---------- stylised city map (SVG): blocks = districts with fog, streets, river, route, pins ---------- */
  const W = 400, H = 800, COLS = 4, ROWS = 6;
  const NAMES = ['苏州河', '北外滩', '提篮桥', '虹口港', '静安寺', '南京西路', '人民广场', '外滩', '愚园路', '江宁路', '南京东路', '陆家嘴',
    '武康路', '淮海中路', '新天地', '豫园', '安福路', '思南路', '田子坊', '十六铺', '衡山路', '徐家汇', '打浦桥', '董家渡'];
  const V = [];
  for (let j = 0; j <= ROWS; j++) { V[j] = []; for (let i = 0; i <= COLS; i++) { const edge = i === 0 || i === COLS || j === 0 || j === ROWS; const jx = edge ? 0 : ((i * 37 + j * 91) % 23 - 11) * 2.2; const jy = edge ? 0 : ((i * 53 + j * 29) % 19 - 9) * 2.4; V[j][i] = [Math.round(i * W / COLS + jx), Math.round(j * H / ROWS + jy)]; } }
  const DISTRICTS = [];
  for (let j = 0; j < ROWS; j++) for (let i = 0; i < COLS; i++) {
    const pts = [V[j][i], V[j][i + 1], V[j + 1][i + 1], V[j + 1][i]];
    const c = [pts.reduce((s, p) => s + p[0], 0) / 4, pts.reduce((s, p) => s + p[1], 0) / 4];
    DISTRICTS.push({ id: 'd' + (j * COLS + i), name: NAMES[j * COLS + i], pts, c });
  }
  const pv = (seq) => seq.map(([j, i]) => V[j][i]);
  const ROUTES = {
    live: pv([[5, 1], [5, 2], [4, 2], [4, 3], [3, 3], [3, 2], [2, 2], [2, 1], [3, 1]]),
    a: pv([[4, 1], [4, 2], [3, 2], [3, 3], [2, 3]]),
    b: pv([[2, 2], [2, 3], [3, 3], [4, 3], [4, 2]]),
    c: pv([[5, 2], [4, 2], [4, 1], [3, 1], [3, 2], [2, 2]]),
    d: pv([[3, 1], [3, 2], [4, 2]]),
  };
  RJ.geo = { W, H, V, DISTRICTS, ROUTES };
  RJ.POIS = [
    { id: 'p1', name: '河畔咖啡', kind: '咖啡', at: V[5][2], tone: '#FF9F0A', sub: '城市据点 · 到店互动' },
    { id: 'p2', name: '外滩源', kind: '地标', at: V[4][3], tone: '#30D158', sub: '官方据点 · 免费地点挑战' },
    { id: 'p3', name: '老门柱', kind: '地点', at: V[3][2], tone: '#64A8FF', sub: '今日城市签 · 投一张换一张' },
    { id: 'p4', name: '巷口豆浆', kind: '小吃', at: V[2][1], tone: '#FF6961', sub: '城市据点 · 到店互动' },
    { id: 'p5', name: '苏州河书店', kind: '书店', at: V[1][2], tone: '#BF5AF2', sub: '城市据点 · 到店互动' },
    { id: 'p6', name: '弄堂照相馆', kind: '店铺', at: V[2][3], tone: '#FF9F0A', sub: '城市据点 · 到店互动' },
  ];
  RJ.poi = (id) => RJ.POIS.find((p) => p.id === id) || RJ.POIS[0];
  const pathD = (pts) => 'M' + pts.map((p) => p.join(' ')).join(' L');
  RJ.pathD = pathD;
  const inPoly = (pt, poly) => { let c = false; for (let a = 0, b = poly.length - 1; a < poly.length; b = a++) { const [xi, yi] = poly[a], [xj, yj] = poly[b]; if ((yi > pt[1]) !== (yj > pt[1]) && pt[0] < (xj - xi) * (pt[1] - yi) / (yj - yi) + xi) c = !c; } return c; };
  RJ.districtAt = (pt) => DISTRICTS.find((d) => inPoly(pt, d.pts));
  // districts the given routes pass through (sampled), used for "lit" defaults
  RJ.litBy = (routeKeys) => { const s = new Set(); routeKeys.forEach((k) => { const pts = ROUTES[k]; for (let n = 0; n < pts.length - 1; n++) for (let t = 0; t <= 1; t += 0.1) { const d = RJ.districtAt([pts[n][0] + (pts[n + 1][0] - pts[n][0]) * t + 0.5, pts[n][1] + (pts[n + 1][1] - pts[n][1]) * t + 0.5]); if (d) s.add(d.id); } }); return s; };

  /* opts: {lit:Set, route:'live'|..., walked:0..1, pins:[poi ids] | 'all', dot:[x,y], labels:bool, viewBox, cls, routes:[{key,col}], fogAll:bool, extra:svg} */
  RJ.map = function (o) {
    o = o || {};
    const lit = o.lit || new Set();
    const vb = o.viewBox || `0 0 ${W} ${H}`;
    const blocks = DISTRICTS.map((d) => `<polygon class="§blk" points="${d.pts.map((p) => p.join(',')).join(' ')}"/>`).join('');
    const fogs = DISTRICTS.map((d) => `<polygon class="§fog${lit.has(d.id) ? ' lit' : ''}" data-d="${d.id}" points="${d.pts.map((p) => p.join(',')).join(' ')}"/>`).join('');
    const glows = DISTRICTS.map((d) => `<polygon class="§glow${lit.has(d.id) ? ' lit' : ''}" data-g="${d.id}" points="${d.pts.map((p) => p.join(',')).join(' ')}"/>`).join('');
    const labels = o.labels === false ? '' : DISTRICTS.map((d) => `<text class="§dl${lit.has(d.id) ? ' lit' : ''}" data-l="${d.id}" x="${d.c[0]}" y="${d.c[1]}">${d.name}</text>`).join('');
    const river = `<path class="§river" d="M-10 318 C80 300 140 360 210 352 S330 300 410 330"/><path class="§river2" d="M-10 318 C80 300 140 360 210 352 S330 300 410 330"/>`;
    const route = o.route ? `<path class="§rt-base" d="${pathD(ROUTES[o.route])}"/><path class="§rt-walk" d="${pathD(ROUTES[o.route])}" pathLength="1000" style="stroke-dasharray:1000;stroke-dashoffset:${1000 * (1 - (o.walked == null ? 1 : o.walked))}"/>` : '';
    const routes = (o.routes || []).map((r, i) => `<path class="§rt-x${r.dim ? ' dim' : ''}" d="${pathD(ROUTES[r.key])}" style="stroke:${r.col}"${r.on ? ` data-rjact="${r.on}" data-i="${i}"` : ''}/><g transform="translate(${ROUTES[r.key][0].join(',')})" class="§rt-start${r.dim ? ' dim' : ''}"${r.on ? ` data-rjact="${r.on}" data-i="${i}"` : ''}><circle r="12" fill="${r.col}"/><text y="4.5">${r.letter || ''}</text></g>`).join('');
    const pinIds = o.pins === 'all' ? RJ.POIS.map((p) => p.id) : (o.pins || []);
    const pins = pinIds.map((id) => { const p = RJ.poi(id); const done = o.done && o.done.has(id); return `<g class="§pin${done ? ' done' : ''}" data-pin="${id}" transform="translate(${p.at[0]},${p.at[1]})" data-rjact="${o.pinAct || 'sheet'}" data-name="${o.pinSheet || 'rjpoi'}" data-arg="${id}" role="button" aria-label="${p.name}"><circle class="§pinhalo" r="17"/><circle r="11" fill="${done ? '#FFD60A' : p.tone}" stroke="#fff" stroke-width="2.5"/>${done ? '<path d="M-4.5 0.5 l3 3 l6-6.5" stroke="#000" stroke-width="2.4" fill="none" stroke-linecap="round" stroke-linejoin="round"/>' : '<circle r="3.4" fill="#fff"/>'}${o.pinLabels ? `<text class="§pinl" y="-18">${p.name}</text>` : ''}</g>`; }).join('');
    const dot = o.dot ? `<g class="§dot" transform="translate(${o.dot.join(',')})"><circle class="§dotpulse" r="20"/><circle r="8" fill="#0A84FF" stroke="#fff" stroke-width="3"/></g>` : '';
    return `<svg class="§map ${o.cls || ''}" viewBox="${vb}" preserveAspectRatio="${o.par || 'xMidYMid slice'}" aria-label="城市地图">
      <defs><pattern id="rjfog" width="14" height="14" patternUnits="userSpaceOnUse"><rect width="14" height="14" fill="#161b22"/><circle cx="3" cy="4" r="1.1" fill="#3a3e46"/><circle cx="10" cy="10" r="1.4" fill="#33363d"/></pattern></defs>
      <rect x="-50" y="-50" width="${W + 100}" height="${H + 100}" class="§street"/>${blocks}${river}${glows}${fogs}${labels}${route}${routes}${o.extra || ''}${pins}${dot}</svg>`;
  };
  RJ.routeLen = (key) => { const pts = ROUTES[key]; let l = 0; for (let n = 1; n < pts.length; n++) l += Math.hypot(pts[n][0] - pts[n - 1][0], pts[n][1] - pts[n - 1][1]); return l; };
  RJ.pointAt = (key, t) => { const pts = ROUTES[key]; const L = RJ.routeLen(key) * Math.max(0, Math.min(1, t)); let acc = 0; for (let n = 1; n < pts.length; n++) { const s = Math.hypot(pts[n][0] - pts[n - 1][0], pts[n][1] - pts[n - 1][1]); if (acc + s >= L) { const f = (L - acc) / s; return [pts[n - 1][0] + (pts[n][0] - pts[n - 1][0]) * f, pts[n - 1][1] + (pts[n][1] - pts[n - 1][1]) * f]; } acc += s; } return pts[pts.length - 1].slice(); };
  RJ.tOf = (key, pt) => { let best = 0, bd = 1e9; for (let t = 0; t <= 1.0001; t += 0.002) { const q = RJ.pointAt(key, t); const d = Math.hypot(q[0] - pt[0], q[1] - pt[1]); if (d < bd) { bd = d; best = t; } } return best; };
  // light one district on a rendered map (fog fades, glow and label warm up)
  RJ.light = (root, id) => { const f = root.querySelector(X(`.§fog[data-d="${id}"]`)); if (!f || f.classList.contains('lit')) return false; f.classList.add('lit'); const g = root.querySelector(X(`.§glow[data-g="${id}"]`)); if (g) g.classList.add('lit', 'flash'); const l = root.querySelector(X(`.§dl[data-l="${id}"]`)); if (l) l.classList.add('lit'); return true; };

  /* ---------- sample data ---------- */
  const IMG = (n) => 'assets/' + n;
  RJ.img = IMG;
  RJ.covers = ['fe-night.jpg', 'shanghai-slice.jpg', 'flavor-tour.jpg', 'city-camera.jpg', 'treasure-hunter.jpg', 'midlife-day.jpg', 'heat-escape.jpg', 'home-bg.jpg'].map(IMG);
  RJ.sessions = [
    { ts: 's1', title: '外滩源一小圈', dateCard: '12月10日', dateFull: '2026年12月10日', start: '15:42', km: '3.2', shops: 3, time: '1:12', foot: 6, pct: 18, medals: ['老城慢行者'], stamps: 2, route: 'live', month: '2026年12月' },
    { ts: 's2', title: '苏州河胶片计划', dateCard: '12月6日', dateFull: '2026年12月6日', start: '10:05', km: '4.6', shops: 2, time: '1:48', foot: 5, pct: 12, medals: [], stamps: 1, route: 'c' },
    { ts: 's3', title: '自由漫游', dateCard: '11月29日', dateFull: '2026年11月29日', start: '19:20', km: '1.8', shops: 1, time: '0:41', foot: 3, pct: 6, medals: [], stamps: 0, route: 'a', month: '2026年11月' },
    { ts: 's4', title: '老城慢行', dateCard: '11月15日', dateFull: '2026年11月15日', start: '14:00', km: '4.0', shops: 4, time: '1:30', foot: 7, pct: 9, medals: ['第一次漫游'], stamps: 1, route: 'b' },
  ];
  RJ.officialRoutes = [
    { id: 'r1', name: '老城慢行', city: '上海', km: 4, mins: 90, cover: A('home-route-city-placeholder.jpg'), nodes: [
      { name: '第一站', address: '上海市黄浦区中山东一路', stay: '20 分钟', img: IMG('fe-night.jpg'), lat: 1 },
      { name: '外滩源', address: '黄浦区圆明园路', stay: '30 分钟', img: IMG('shanghai-slice.jpg'), lat: 1 },
      { name: '老门柱', address: '黄浦区四川中路 220 号', stay: '15 分钟', img: '', lat: null },
      { name: '巷口豆浆', address: '黄浦区福州路 88 号', stay: '20 分钟', img: IMG('flavor-tour.jpg'), lat: 1 },
    ] },
    { id: 'r2', name: '苏州河慢走', city: '上海', km: 5.2, mins: 120, cover: IMG('shanghai-slice.jpg'), nodes: [
      { name: '四行仓库', address: '静安区光复路 1 号', stay: '25 分钟', img: IMG('city-camera.jpg'), lat: 1 },
      { name: '苏州河书店', address: '静安区南苏州路 1295 号', stay: '20 分钟', img: '', lat: 1 },
    ] },
  ];
  // AUDIT-5 en: the Christmas "best time" lines start with a time, so the dictionary can't key them — localised here
  const XBEST = { '15:30 出发，17:00 灯塔边点灯': 'Leave at 15:30; the lighthouse lights up at 17:00', '16:00 出发，蓝调时刻亮灯': 'Leave at 16:00; lights come on at blue hour', '16:30 出发，17:30 老建筑亮灯': 'Leave at 16:30; the old buildings light up at 17:30', '16:30 出发，17:40 天黑亮灯后': 'Leave at 16:30; after dark, from 17:40', '16:30 出发，海河边看亮灯': 'Leave at 16:30; watch the lights come on by the Hai River', '17:00 出发，18:00 亮灯后看光影秀': 'Leave at 17:00; light show after 18:00', '17:00 出发，18:30 亮灯': 'Leave at 17:00; lights on at 18:30', '17:00 出发，18:30 灯光节开场': 'Leave at 17:00; the light festival opens at 18:30', '17:00 出发，前地亮灯后转路氹': 'Leave at 17:00; after the square lights up, head on to Cotai', '17:00 出发，天黑亮灯后逛': 'Leave at 17:00; wander once it is dark and lit' };
  P.xmasBest = (s) => (P.lang && P.lang() === 'en' && XBEST[s]) || s;
  // AUDIT-5 en: minutes are 'min' in English (never the score word 'pts')
  RJ.hm = (mins) => { const h = Math.floor(mins / 60), m = mins % 60; if (P.lang && P.lang() === 'en') return (h ? h + ' h' : '') + (m ? (h ? ' ' : '') + m + ' min' : ''); return (h ? h + ' 小时' : '') + (m ? (h ? ' ' : '') + m + ' 分' : ''); };
  RJ.badges = [
    { g: '城市纪念章', name: '外滩源', meta: '12月10日', glyph: '外', tone: 0, desc: '城市节点点亮奖励', cond: '到达外滩源并完成地点挑战', rar: '城市纪念章', col: '#64A8FF' },
    { g: '城市纪念章', name: '老门柱', meta: '12月10日', glyph: '门', tone: 1, desc: '城市节点点亮奖励', cond: '在老门柱投一张城市签', rar: '城市纪念章', col: '#64A8FF' },
    { g: '城市纪念章', name: '苏州河', meta: '尚未点亮', glyph: '河', tone: 2, locked: 1, desc: '城市节点点亮奖励', cond: '沿苏州河走完 3 公里', rar: '城市纪念章', col: '#64A8FF' },
    { g: '成就', name: '开始在场', meta: '已点亮', glyph: '★', tone: 3, desc: '第一次在城市里留下足迹', cond: '完成第一次漫游', rar: '成就徽章', col: '#FFD60A' },
    { g: '成就', name: '老城慢行者', meta: '12月10日', glyph: '慢', tone: 0, desc: '慢慢走，才看得见城市', cond: '一次漫游超过 3 公里', rar: '成就徽章', col: '#FFD60A' },
    { g: '成就', name: '夜行者', meta: '天黑后漫游一次', glyph: '夜', tone: 1, locked: 1, desc: '', cond: '在 19:00 之后开始一次漫游', rar: '成就徽章', col: '#FFD60A' },
    { g: '探店', name: '三家店', meta: '11月15日', glyph: '店', tone: 2, desc: '一次漫游探三家店', cond: '一次漫游内到店互动 3 家', rar: '探店勋章', col: '#FF9F0A' },
    { g: '探店', name: '老主顾', meta: '同一家店去 3 次', glyph: '熟', tone: 3, locked: 1, desc: '', cond: '在同一家店完成 3 次互动', rar: '探店勋章', col: '#FF9F0A' },
  ];
  RJ.stamps = RJ.covers.slice(0, 7).map((src, i) => ({ id: 'st' + i, src, place: ['芙城公园 · 老门柱', '外滩源', '苏州河', '巷口豆浆', '武康路', '豫园', '北外滩'][i], date: ['12.10', '12.10', '12.06', '11.29', '11.20', '11.15', '11.02'][i] }));
  RJ.objects = [
    { id: 'o1', title: '外滩夜行票根', cat: '其他', key: 'other', place: '外滩源', img: A('cat-other.png') },
    { id: 'o2', title: '豆浆杯', cat: '食物', key: 'food', place: '巷口豆浆', img: A('cat-food.png') },
    { id: 'o3', title: '旧书一本', cat: '书籍', key: 'books', place: '苏州河书店', img: A('cat-books.png'), generating: 1 },
    { id: 'o4', title: '帆布包', cat: '包袋', key: 'bags', place: '武康路', img: A('cat-bags.png') },
    { id: 'o5', title: '胶片相机', cat: '电子', key: 'electronics', place: '弄堂照相馆', img: A('cat-electronics.png') },
    { id: 'o6', title: '围巾', cat: '服饰', key: 'clothing', place: '北外滩', img: A('cat-clothing.png') },
    { id: 'o7', title: '小熊挂件', cat: '玩具', key: 'toys', place: '豫园', img: A('cat-toys.png') },
  ];
  RJ.cats = [['全部', 'all'], ['食物', 'food'], ['书籍', 'books'], ['包袋', 'bags'], ['服饰', 'clothing'], ['电子', 'electronics'], ['日用', 'daily'], ['玩具', 'toys'], ['其他', 'other']];
  RJ.memoji = [A('memoji-1.png'), A('memoji-2.png'), A('memoji-3.png')];

  /* MP cy-empty / cy-error, drawn as the native state box with the MP copy */
  RJ.empty = (title, sub, cta, on, icon) => P.ui.empty({ icon: icon || 'tray', title, detail: sub, action: cta ? { label: cta, on: on || { back: '' } } : null });
  RJ.err = (title, retry, on) => P.ui.error({ title, detail: '', label: retry || '重试', on }).replace('class="state-box"', 'class="state-box xcx-err"');
  RJ.banner = (txt, retry, on) => `<div class="§msg">${P.esc(txt)}${retry ? `<button class="§msgbtn"${P.ui.attrs(on || { busy: '', 'busy-then': { state: 'normal' } })}>${P.esc(retry)}</button>` : ''}</div>`;
  RJ.lt = (t, sub) => `<div class="lt">${P.esc(t)}</div>${sub ? `<div class="subtitle">${P.esc(sub)}</div>` : ''}`;

  /* Collection album head (album-head): 收集册 + 勋章 / 邮票 / 藏品 chips */
  RJ.albumHead = (active, tools) => `<div class="lt">收集册</div><div class="§ahbar"><div class="§ahseg">${[['medal', '勋章', 'p3-badge-wall'], ['stamp', '邮票', 'p3-stamp-album'], ['object', '藏品', 'p3-object-cards']].map(([k, l, id]) => `<button class="§ahchip${k === active ? ' on' : ''}" data-rjact="swap" data-id="${id}">${l}</button>`).join('')}</div><div class="§ahtools">${tools || ''}</div></div>`;

  /* ---------- lane CSS ---------- */
  const css = `
.§map{display:block;width:100%;height:100%;touch-action:none}
.§street{fill:#0c1014}.§blk{fill:#12161c;stroke:#1a2028;stroke-width:5;stroke-linejoin:round}
.§river{fill:none;stroke:#071018;stroke-width:24}.§river2{fill:none;stroke:#0c2030;stroke-width:2;stroke-dasharray:6 8}
.§fog{fill:url(#rjfog);opacity:.92;stroke:#2b2f36;stroke-width:5;transition:opacity .9s var(--ease)}.§fog.lit{opacity:0}
.§glow{fill:rgba(255,196,77,0);stroke:none;transition:fill .9s}.§glow.lit{fill:rgba(255,196,77,.13)}
.§glow.flash{animation:rjflash 1.2s ease}@keyframes rjflash{0%{fill:rgba(255,214,10,.55)}100%{fill:rgba(255,196,77,.13)}}
.§dl{font:600 12px var(--sys);fill:rgba(255,255,255,.22);text-anchor:middle;pointer-events:none;transition:fill .6s}.§dl.lit{fill:rgba(255,226,150,.85)}
.§rt-base{fill:none;stroke:rgba(255,255,255,.35);stroke-width:4;stroke-dasharray:2 9;stroke-linecap:round}
.§rt-walk{fill:none;stroke:#FFD60A;stroke-width:6;stroke-linecap:round;stroke-linejoin:round;filter:drop-shadow(0 0 6px rgba(255,214,10,.6))}
.§rt-walk.anim{transition:stroke-dashoffset 3.2s linear}
.§rt-x{fill:none;stroke-width:7;stroke-linecap:round;stroke-linejoin:round;cursor:pointer;transition:opacity .3s}.§rt-x.dim,.§rt-start.dim{opacity:.25}
.§rt-start{cursor:pointer}.§rt-start text{font:700 13px var(--sysd);fill:#0A0A0A;text-anchor:middle}
.§pin{cursor:pointer;transition:transform .3s var(--spring)}.§pin:active{opacity:.7}
.§pinhalo{fill:rgba(255,255,255,.12)}.§pin.arrive .§pinhalo{animation:rjhalo 1.2s ease infinite}
@keyframes rjhalo{0%{r:12;opacity:1}100%{r:30;opacity:0}}
.§pinl{font:600 12px var(--sys);fill:#fff;text-anchor:middle;paint-order:stroke;stroke:#000;stroke-width:3px}
.§dotpulse{fill:rgba(10,132,255,.25);animation:rjpulse 1.8s ease-out infinite;transform-origin:center}
@keyframes rjpulse{0%{transform:scale(.4);opacity:1}100%{transform:scale(1.6);opacity:0}}
.§mapwrap{position:absolute;inset:0;overflow:hidden;background:#0c1014}
.§hud{position:absolute;left:16px;right:16px;top:110px;z-index:21;display:flex;gap:8px}
.§hudc{flex:1;border-radius:22px;padding:10px 12px;background:var(--glass);backdrop-filter:blur(20px) saturate(160%);-webkit-backdrop-filter:blur(20px) saturate(160%);border:.5px solid var(--glass-edge);text-align:center}
.§hudc b{display:block;font:700 20px var(--sysd);font-variant-numeric:tabular-nums}.§hudc span{font-size:12px;color:var(--ink2)}
.§live-chip{display:inline-flex;align-items:center;gap:6px;font:600 13px var(--sys);padding:6px 12px;border-radius:100px;background:rgba(255,69,58,.2);color:#FF6961}
.§live-chip i{width:8px;height:8px;border-radius:50%;background:#FF453A;animation:rjblink 1.2s infinite}.§live-chip.paused{background:rgba(255,255,255,.12);color:var(--ink2)}.§live-chip.paused i{background:var(--ink3);animation:none}
@keyframes rjblink{50%{opacity:.25}}
.§dock{position:absolute;left:12px;right:12px;bottom:26px;z-index:22;border-radius:32px;padding:14px;background:var(--glass-strong);backdrop-filter:blur(30px) saturate(170%);-webkit-backdrop-filter:blur(30px) saturate(170%);border:.5px solid var(--glass-edge);display:flex;flex-direction:column;gap:12px}
.§dockrow{display:flex;gap:10px;align-items:center}
.§rbtn{width:56px;height:56px;border-radius:28px;display:grid;place-items:center;border:0;cursor:pointer;background:rgba(255,255,255,.1);color:var(--ink);transition:transform .2s var(--spring);flex:0 0 auto}
.§rbtn:active{transform:scale(.92)}.§rbtn.main{background:#F8F8F8;color:#0A0A0A;width:72px;height:72px;border-radius:36px}.§rbtn.stop{background:rgba(255,69,58,.18);color:#FF6961}
.§side{position:absolute;right:16px;top:200px;z-index:21;display:flex;flex-direction:column;gap:10px}
.§arrive{display:flex;flex-wrap:wrap;align-items:center;gap:12px;padding:14px;border-radius:22px;background:rgba(255,255,255,.08);animation:rjup .45s var(--spring)}
.§arracts{flex:1 0 100%;display:flex;gap:10px}.§arracts .rv-btn{flex:1;height:52px;white-space:nowrap}.§arracts .rv-btn.pri{flex:2}
@keyframes rjup{from{transform:translateY(30px);opacity:0}}
.§stampfx{position:absolute;inset:0;z-index:70;display:grid;place-items:center;pointer-events:none;background:rgba(0,0,0,0);transition:background .3s}
.§stampfx.on{background:rgba(0,0,0,.5)}
.§stamp{width:190px;height:190px;border-radius:50%;border:6px double #FF453A;color:#FF453A;display:grid;place-items:center;text-align:center;font:800 24px/1.1 var(--sysd);transform:scale(3) rotate(-30deg);opacity:0;background:rgba(255,240,230,.94);box-shadow:0 20px 60px rgba(0,0,0,.5)}
.§stamp small{display:block;font:700 12px var(--mono);letter-spacing:1px;margin-top:6px}
.§stampfx.on .§stamp{animation:rjstamp .7s var(--spring) forwards}
@keyframes rjstamp{0%{transform:scale(3) rotate(-30deg);opacity:0}60%{transform:scale(.92) rotate(-8deg);opacity:1}100%{transform:scale(1) rotate(-12deg);opacity:1}}
.§grid2{display:grid;grid-template-columns:1fr 1fr;gap:12px;padding:0 16px}
.§grid3{display:grid;grid-template-columns:repeat(3,1fr);gap:10px;padding:0 16px}
.§tile{background:var(--elev);border-radius:16px;padding:14px;display:flex;flex-direction:column;gap:8px;cursor:pointer;transition:transform .2s var(--spring);min-height:92px;position:relative}
.§tile:active{transform:scale(.96)}.§tile b{font:600 15px var(--sysd)}.§tile span{font-size:12px;color:var(--ink3)}
.§tile .ic{width:34px;height:34px;border-radius:8px;display:grid;place-items:center;background:var(--raised)}
.§big{font:900 italic 64px/1 var(--sysd);letter-spacing:-1px;font-variant-numeric:tabular-nums}
.§unit{font:600 15px var(--sys);color:var(--ink3);margin-left:6px}
.§tot{padding:4px 16px 16px}.§totrow{display:flex;gap:28px;margin-top:10px}.§totrow b{display:block;font:800 italic 19px var(--sysd)}.§totrow span{font-size:12px;color:var(--ink3)}
.§tools{display:flex;gap:8px;padding:0 16px 12px}
.§tool{flex:1;min-height:47px;display:flex;align-items:center;justify-content:center;gap:5px;padding:0 8px;border-radius:999px;background:rgba(255,255,255,.08);font:600 12px var(--sys);cursor:pointer;border:0;color:var(--ink)}
.§tool:active{opacity:.88}
.state-box.xcx-err{border:0!important;background:transparent!important;box-shadow:none!important;min-height:46vh;margin:0!important;justify-content:center}
.state-box.xcx-err .ico{display:none}
.state-box.xcx-err b{font:600 19px var(--sys)!important}
.§fogmap{position:relative;margin:0 16px 16px;height:230px;border-radius:16px;overflow:hidden;background:#0c1014}
.§legend{position:absolute;left:10px;bottom:10px;display:flex;gap:12px;font-size:12px;padding:5px 10px;border-radius:100px;background:rgba(0,0,0,.6)}
.§legend i{display:inline-block;width:9px;height:9px;border-radius:50%;margin-right:4px;vertical-align:-1px}
.§month{display:block;font:700 12px var(--sys);color:var(--ink3);margin:8px 16px}
.§rc{margin:0 16px 12px;border-radius:16px;background:var(--surface2);overflow:hidden;cursor:pointer;transition:transform .2s var(--spring);animation:rjin .5s var(--spring) both}
.§rc:active{opacity:.88}@keyframes rjin{from{opacity:0;transform:translateY(16px)}}
.§rcmap{height:193px;position:relative;background-color:#15171C;background-image:linear-gradient(rgba(255,255,255,.035) 1px,transparent 1px),linear-gradient(90deg,rgba(255,255,255,.035) 1px,transparent 1px);background-size:34px 34px}
.§only{position:absolute;left:50%;top:50%;width:12px;height:12px;margin:-9px 0 0 -9px;border-radius:50%;background:#8C88FF;border:3px solid #15171C}
.§rcb{padding:12px 14px 14px}.§rcb .between b{font:800 17px var(--sys);overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.§rcst{display:flex;gap:28px;padding-top:10px}.§rcst>div{display:flex;flex-direction:column;gap:2px}.§rcst b{font:800 italic 19px var(--sysd)}.§rcst span{font-size:12px;color:var(--ink3)}
.§hex{width:30px;height:34px;clip-path:polygon(50% 0,100% 25%,100% 75%,50% 100%,0 75%,0 25%);background:#3a3a3c;display:grid;place-items:center;color:#fff}
.§hex.gold{background:linear-gradient(160deg,#FFE27A,#D4A017);color:#5a3d00}
.§hexl{width:60px;height:68px}
.§kv{padding:0 20px}.§kvr{display:flex;justify-content:space-between;align-items:center;height:57px;border-bottom:.5px solid var(--line);font-size:15px}.§kvr b{font-weight:700;font-variant-numeric:tabular-nums}
.§sech{font:700 20px var(--sysd);margin:28px 20px 12px}
.§rwr{display:flex;align-items:center;gap:14px;padding:8px 20px}.§rwr b{display:block;font-size:15px}.§rwr span{font-size:13px;color:var(--ink3)}
.§replay{margin:0 16px;border-radius:22px;background:var(--surface2);overflow:hidden}
.§replayhd{display:flex;justify-content:space-between;align-items:center;padding:14px 16px}
.§track{height:4px;border-radius:2px;background:rgba(255,255,255,.12);overflow:hidden;margin:0 16px}.§fill{height:100%;width:0;background:#FFD60A;border-radius:2px}
.§pill{display:inline-flex;align-items:center;gap:6px;height:32px;padding:0 14px;border-radius:100px;background:rgba(255,255,255,.12);border:0;color:var(--ink);font:600 13px var(--sys);cursor:pointer}
.§pill:active{transform:scale(.96)}.§pill.w{background:#F8F8F8;color:#0A0A0A}
.§orl{margin:0 16px 12px;border-radius:16px;background:var(--elev);overflow:hidden;cursor:pointer;transition:transform .2s var(--spring);animation:rjin .5s var(--spring) both}
.§orl:active{transform:scale(.97)}.§orl img,.§orl .cv{display:block;width:100%;aspect-ratio:686/320;object-fit:cover}
.§orlb{padding:12px 16px 16px;display:flex;flex-direction:column;gap:4px}.§orlb b{font:700 17px var(--sysd)}.§orlb span{font-size:13px;color:var(--ink2)}
.§xm{background:linear-gradient(160deg,#1d2a4a,#0e1424)}
.§node{display:flex;align-items:center;gap:12px;margin:0 16px 10px;padding:12px 14px;border-radius:12px;background:var(--elev)}
.§node.loc{cursor:pointer}.§node.loc:active{transform:scale(.97)}
.§no{width:29px;height:29px;border-radius:50%;border:1.5px solid var(--ink2);display:grid;place-items:center;font:600 13px var(--sysd);flex:0 0 auto}
.§node img{width:58px;height:58px;border-radius:8px;object-fit:cover;margin-left:auto}
.§qrcard{margin:24px auto 0;width:312px;background:#fff;color:#0A0A0A;border-radius:16px;padding:25px;text-align:center;position:relative}
.§qr{width:229px;height:229px;margin:12px auto;display:grid;grid-template-columns:repeat(25,1fr);gap:0;background:#fff;position:relative}
.§qr i{display:block}.§qr i.b{background:#0A0A0A}
.§qrlogo{position:absolute;left:50%;top:50%;width:44px;height:44px;margin:-22px 0 0 -22px;border-radius:12px;background:#0A0A0A;display:grid;place-items:center;border:4px solid #fff}
.§qrx{position:absolute;right:12px;top:12px;width:30px;height:30px;border-radius:16px;border:0;background:#eee;display:grid;place-items:center;cursor:pointer;color:#333}
.§msg{margin:0 16px 12px;padding:10px 12px 10px 14px;border-radius:12px;background:rgba(255,69,58,.14);color:#FF6961;font-size:13px;display:flex;align-items:center;justify-content:space-between;gap:10px}
.§msgbtn{border:0;border-radius:100px;padding:6px 12px;background:rgba(255,69,58,.22);color:#FF8A82;font:600 12px var(--sys);cursor:pointer;flex:0 0 auto}
.§msgbtn.busy{opacity:.6}
.§sheethd{display:flex;justify-content:space-between;align-items:center;padding:0 20px 8px}.§sheethd b{font:600 17px var(--sysd)}
.§wheels{position:relative;display:flex;height:216px;margin:0 16px;mask-image:linear-gradient(transparent,#000 30%,#000 70%,transparent);-webkit-mask-image:linear-gradient(transparent,#000 30%,#000 70%,transparent)}
.§wsel{position:absolute;left:0;right:0;top:90px;height:36px;border-radius:8px;background:rgba(255,255,255,.1);pointer-events:none}
.§wheel{flex:1;overflow-y:auto;scroll-snap-type:y mandatory;scrollbar-width:none;text-align:center}.§wheel::-webkit-scrollbar{display:none}
.§wi{height:36px;line-height:36px;font-size:20px;scroll-snap-align:start}.§wpad{height:90px}
.§ahbar{display:flex;justify-content:space-between;align-items:center;margin:0 16px 14px}
.§ahseg{display:flex;gap:8px}.§ahchip{height:30px;padding:0 14px;border-radius:100px;border:0;background:rgba(255,255,255,.1);color:var(--ink);font:600 13px var(--sys);cursor:pointer}
.§ahchip.on{background:#F8F8F8;color:#0A0A0A}.§ahtools{display:flex;gap:8px}
.§fab{position:sticky;float:right;margin-right:20px;bottom:40px;width:52px;height:52px;border-radius:28px;background:#F8F8F8;color:#0A0A0A;display:grid;place-items:center;border:0;cursor:pointer;z-index:30;box-shadow:0 8px 24px rgba(0,0,0,.5);transition:transform .2s var(--spring)}
.§fab:active{transform:scale(.9)}
.§veil{position:absolute;inset:0;z-index:58;background:rgba(0,0,0,.82);display:grid;place-items:center;opacity:0;transition:opacity .3s;cursor:pointer}
.§veil.on{opacity:1}.§veil>*{transform:scale(.5) rotate(-8deg);transition:transform .5s var(--spring)}.§veil.on>*{transform:none}
.§perf{padding:7px;background:radial-gradient(circle,transparent 3px,#fff 3.6px) -5px -5px/10px 10px;filter:drop-shadow(0 6px 10px rgba(0,0,0,.45))}
.§perf img{display:block;width:100%;height:100%;object-fit:cover}
.§bcard{aspect-ratio:1;border-radius:16px;display:grid;place-items:center;cursor:pointer;transition:transform .25s var(--spring)}
.§bcard:active{transform:scale(.94)}.§bcard.locked{filter:grayscale(1) brightness(.55)}
.§mono{width:76%;aspect-ratio:1;border-radius:50%;display:grid;place-items:center;font:800 28px var(--sysd);color:#fff;box-shadow:inset 0 -6px 0 rgba(0,0,0,.25),0 6px 14px rgba(0,0,0,.4)}
.§ring{position:relative;width:87px;height:87px;margin:6px 20px 8px}.§ring i{position:absolute;width:5px;height:5px;margin:-2.5px;border-radius:50%;background:rgba(255,255,255,.22);transition:background .4s,transform .4s var(--spring)}
.§ring i.on{background:#FF453A;transform:scale(1.3)}.§ring div{position:absolute;inset:0;display:grid;place-content:center;text-align:center}.§ring b{font:700 24px var(--sysd)}.§ring span{font-size:12px;color:var(--ink3)}
.§stage3d{perspective:900px;height:320px;display:grid;place-items:center;touch-action:none;cursor:grab}
.§medal3d{width:200px;height:200px;position:relative;transform-style:preserve-3d;transition:transform .9s var(--spring)}
.§medal3d .f,.§medal3d .b{position:absolute;inset:0;border-radius:50%;backface-visibility:hidden;display:grid;place-items:center;font:800 72px var(--sysd)}
.§medal3d .f{background:radial-gradient(circle at 35% 30%,#FFF2B0,#E5B12E 45%,#8A6410);color:#5a3d00;box-shadow:inset 0 0 0 10px rgba(255,255,255,.25),0 30px 60px rgba(0,0,0,.6)}
.§medal3d .b{transform:rotateY(180deg);background:radial-gradient(circle at 60% 30%,#e8e8e8,#9a9a9a 50%,#555);color:#333;font-size:17px}
.§pile{position:relative;height:520px;margin:0 16px;overflow:hidden}
.§obj{position:absolute;width:84px;height:84px;cursor:pointer;transition:left .8s var(--spring),top .8s var(--spring),transform .8s var(--spring)}
.§obj img{width:100%;height:100%;object-fit:contain;filter:drop-shadow(0 8px 10px rgba(0,0,0,.6))}
.§obj.drop{animation:rjdrop .9s cubic-bezier(.3,1.4,.5,1) both}@keyframes rjdrop{from{top:-120px!important;transform:rotate(-40deg)}}
.§ground{position:absolute;left:0;right:0;bottom:30px;border-top:1px solid rgba(255,255,255,.15)}
.§catg{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;padding:0 16px}
.§cat{display:flex;flex-direction:column;align-items:center;gap:6px;padding:12px 6px;border-radius:12px;background:rgba(255,255,255,.06);cursor:pointer;font-size:13px;border:0;color:var(--ink)}
.§cat img{width:37px;height:37px}.§cat.on{background:#F8F8F8;color:#0A0A0A}
.§ocrow{display:flex;align-items:center;gap:12px;height:52px;padding:0 14px;cursor:pointer}.§ocrow+.§ocrow{border-top:.5px solid var(--line)}
.§ocdot{width:26px;height:26px;border-radius:50%;display:grid;place-items:center;color:#fff}.§ocrow .v{margin-left:auto;color:var(--ink2)}
.§hero{font:900 italic 88px/1 var(--sysd);letter-spacing:-2px;margin:8px 20px 4px;font-variant-numeric:tabular-nums}
.§herol{font-size:13px;color:var(--ink2);margin:0 20px 16px}
.§stats{display:flex;gap:60px;margin:0 20px 18px}.§stats b{display:block;font:800 italic 26px var(--sysd)}.§stats span{font-size:12px;color:var(--ink3)}
.§mrnav{display:flex;justify-content:space-between;align-items:center;margin:0 16px 16px}
.§mrarr{width:44px;height:44px;border-radius:22px;border:0;background:#1C1C1E;color:var(--ink);display:grid;place-items:center;cursor:pointer}.§mrarr[disabled]{opacity:.3;pointer-events:none}
.§chart{display:flex;align-items:flex-end;gap:10px;height:150px;margin:6px 16px 18px}
.§col{flex:1;display:flex;flex-direction:column;align-items:center;gap:6px;cursor:pointer;height:100%;justify-content:flex-end}
.§bar{width:100%;border-radius:8px 8px 4px 4px;background:rgba(255,255,255,.18);transition:height .6s var(--spring),background .3s}
.§col.max .§bar,.§col.on .§bar{background:#F8F8F8}.§col span{font-size:12px;color:var(--ink3)}.§col b{font:700 13px var(--sysd);color:var(--ink3)}.§col.max b,.§col.on b{color:var(--ink)}
.§card{margin:0 16px 12px;border-radius:16px;background:var(--elev);padding:16px}
.§tbar{height:6px;border-radius:3px;background:rgba(255,255,255,.12);overflow:hidden;margin:12px 0 8px}.§tbar i{display:block;height:100%;background:#F8F8F8;border-radius:3px;transition:width .6s var(--spring)}
.§badge{font:600 12px var(--sys);padding:3px 8px;border-radius:100px;background:rgba(255,214,10,.16);color:#FFD60A}.§badge.done{background:rgba(48,209,88,.16);color:#5BE584}.§badge.off{background:rgba(255,255,255,.1);color:var(--ink3)}
.§step{display:flex;align-items:center;justify-content:center;gap:28px;margin:18px 0 4px}.§step button{width:52px;height:52px;border-radius:28px;border:0;background:#3A3A3C;color:var(--ink);font-size:28px;cursor:pointer}
.§step b{font:900 italic 64px var(--sysd);min-width:80px;text-align:center}
.§an{margin:0 16px 14px;border-radius:16px;overflow:hidden;background:var(--elev);animation:rjin .5s var(--spring) both}
.§ancv{height:115px;background:linear-gradient(135deg,#5A4632,#1E1915);display:flex;align-items:flex-end;padding:14px 18px;font:900 italic 30px var(--sysd)}
.§exfile{display:flex;align-items:center;gap:14px}.§exic{width:46px;height:54px;border-radius:8px;background:#fff;color:#0A0A0A;display:grid;place-items:center;font:700 12px var(--sys);text-align:center;padding:4px}
.§duo{display:flex;align-items:center;justify-content:center;gap:10px;margin:10px 0 12px}
.§av{width:84px;height:84px;border-radius:50%;background:var(--raised);display:grid;place-items:center;position:relative;font:700 28px var(--sysd);overflow:visible}
.§av img{width:100%;height:100%;border-radius:50%;object-fit:cover}
.§av::after{content:"";position:absolute;inset:-7px;border-radius:50%;border:2px solid rgba(255,255,255,.25);animation:rjring 2.4s ease-out infinite}
@keyframes rjring{0%{transform:scale(.9);opacity:1}100%{transform:scale(1.25);opacity:0}}
.§av.you{border:2px dashed rgba(255,255,255,.4);background:none}.§av.you.on{border:0;background:#F8F8F8;color:#0A0A0A}
.§link{display:flex;gap:10px}.§link i{width:7px;height:7px;border-radius:50%;background:rgba(255,255,255,.3);animation:rjdots 1.4s infinite}.§link i:nth-child(2){animation-delay:.2s}.§link i:nth-child(3){animation-delay:.4s}
@keyframes rjdots{30%{background:#fff;transform:scale(1.4)}}
.§mtiles{display:grid;grid-template-columns:1fr 1fr;gap:10px;padding:0 16px}
.§mtile{padding:14px;border-radius:16px;background:var(--elev);border:1.5px solid transparent;cursor:pointer;display:flex;flex-direction:column;gap:6px;animation:rjin .5s var(--spring) both}
.§mtile.on{border-color:#F8F8F8}.§mtile.off{opacity:.45;pointer-events:none}.§mtile b{font:600 15px var(--sysd)}.§mtile span{font-size:12px;color:var(--ink3)}
.§rule{display:flex;align-items:center;gap:10px;padding:8px 20px;font-size:13px}.§rule i{width:8px;height:8px;border-radius:50%;background:rgba(255,255,255,.25)}.§rule i.on{background:#30D158}.§rule span{margin-left:auto;color:var(--ink2)}
.§seats{display:flex;gap:16px;flex-wrap:wrap;padding:6px 16px}
.§seat{display:flex;flex-direction:column;align-items:center;gap:6px;cursor:pointer;width:62px}.§seat .c{width:56px;height:56px;border-radius:50%;background:var(--raised);display:grid;place-items:center;font:700 20px var(--sysd);position:relative}
.§seat .c img{width:100%;height:100%;border-radius:50%}.§seat.open .c{background:none;border:1.5px dashed rgba(255,255,255,.35);color:var(--ink2)}
.§seat small{font-size:12px;color:var(--ink3)}.§seat .tag{position:absolute;bottom:-4px;left:50%;transform:translateX(-50%);font:600 12px var(--sys);padding:1px 5px;border-radius:5px;background:#FFD60A;color:#000;white-space:nowrap}
.§jngrid{display:grid;grid-template-columns:repeat(3,1fr);margin:6px 16px 8px;border-radius:16px;background:var(--elev);padding:18px 0;text-align:center}
.§jngrid b{display:block;font:800 24px var(--sysd);font-variant-numeric:tabular-nums}.§jngrid span{font-size:12px;color:var(--ink3)}.§jngrid>div+div{border-left:.5px solid var(--line)}
.§jnhead{display:flex;flex-direction:column;align-items:center;gap:8px;margin:0 0 10px}
.§jnpill{padding:5px 14px;border-radius:100px;background:rgba(255,255,255,.12);font:600 13px var(--sys)}.§jnpill.win{background:rgba(255,214,10,.18);color:#FFD60A}
.§dots{display:flex;gap:6px;justify-content:center;margin:0 0 10px}.§dots i{width:22px;height:4px;border-radius:2px;background:rgba(255,255,255,.2);transition:background .3s}.§dots i.on{background:#F8F8F8}
.§center{display:flex;flex-direction:column;align-items:center;text-align:center;padding:0 24px}
.§trophy{width:150px;height:150px;border-radius:50%;display:grid;place-items:center;background:radial-gradient(circle,rgba(255,214,10,.35),transparent 70%);animation:rjglow 2.4s ease-in-out infinite;color:#FFD60A}
@keyframes rjglow{50%{transform:scale(1.06)}}
.§rise{animation:rjin .6s var(--spring) both}
.§stars{display:flex;gap:10px;justify-content:center;margin:16px 0}.§stars button{border:0;background:none;color:rgba(255,255,255,.25);cursor:pointer;transition:transform .25s var(--spring),color .2s}
.§stars button.on{color:#FFD60A;transform:scale(1.1)}
.§dim{display:flex;align-items:center;justify-content:space-between;width:100%;padding:6px 0}.§dim .dd{display:flex;gap:6px}
.§dim .dd button{width:30px;height:30px;border-radius:16px;border:0;background:rgba(255,255,255,.1);color:var(--ink2);font:600 12px var(--sys);cursor:pointer}.§dim .dd button.on{background:#F8F8F8;color:#0A0A0A}
.§tagw{display:flex;flex-wrap:wrap;gap:8px;justify-content:center;margin:10px 0}
.§tagb{height:32px;padding:0 13px;border-radius:100px;border:.5px solid rgba(255,255,255,.2);background:none;color:var(--ink);font-size:13px;cursor:pointer}.§tagb.on{background:#F8F8F8;color:#0A0A0A}
.§ticket{width:280px;margin:16px auto;border-radius:16px;overflow:hidden;background:#F4EFE6;color:#1a1a1a;box-shadow:0 20px 40px rgba(0,0,0,.5)}
.§xgrid{display:grid;grid-template-columns:1fr 1fr;gap:10px;padding:0 16px 30px}
.§xc{position:relative;aspect-ratio:1/.92;border-radius:16px;overflow:hidden;background:center/cover;cursor:pointer;animation:rjin .6s var(--spring) both;transition:transform .2s var(--spring)}
.§xc:active{transform:scale(.96)}.§xc::after{content:"";position:absolute;inset:0;background:linear-gradient(transparent 40%,rgba(0,0,0,.8))}
.§xc b{position:absolute;left:12px;bottom:26px;z-index:1;font:700 20px var(--sysd)}.§xc span{position:absolute;left:12px;bottom:9px;z-index:1;font-size:12px;color:var(--ink2)}
.§xc em{position:absolute;right:10px;top:10px;z-index:1;font:600 12px var(--sys);font-style:normal;padding:3px 8px;border-radius:100px;background:rgba(255,214,10,.9);color:#000}
.§knit{background:repeating-linear-gradient(45deg,#7a1f2b 0 10px,#8d2733 10px 20px),#7a1f2b}
.§xsheet{position:absolute;left:8px;right:8px;bottom:8px;z-index:22;border-radius:32px;padding:16px;background:rgba(20,26,44,.86);backdrop-filter:blur(30px);-webkit-backdrop-filter:blur(30px);border:.5px solid rgba(255,255,255,.14);max-height:62%;overflow-y:auto;animation:rjup .5s var(--spring)}
.§xr{display:flex;gap:12px;align-items:flex-start;padding:12px;border-radius:16px;background:rgba(255,255,255,.06);margin-bottom:8px;cursor:pointer;border-left:4px solid var(--rc)}
.§xr:active{transform:scale(.98)}.§xr .l{width:28px;height:28px;border-radius:50%;background:var(--rc);color:#000;font:700 13px var(--sysd);display:grid;place-items:center;flex:0 0 auto}
.§xr b{display:block;font:600 15px var(--sysd)}.§xr span{display:block;font-size:12px;color:var(--ink2)}.§xr em{display:block;font-size:12px;color:#8FD3FF;font-style:normal;margin-top:2px}
.§xstop{display:flex;gap:12px;position:relative;padding-bottom:14px}.§xstop .n{width:24px;height:24px;border-radius:50%;background:var(--rc);color:#000;display:grid;place-items:center;font:700 12px var(--sysd);flex:0 0 auto;z-index:1}
.§xstop::before{content:"";position:absolute;left:11px;top:24px;bottom:0;width:2px;background:rgba(255,255,255,.15)}.§xstop:last-child::before{display:none}
.§fact{font-size:12px;color:var(--ink2);padding:6px 10px;border-radius:8px;background:rgba(255,255,255,.05);margin-bottom:6px}.§fact.paid{color:#FFB340;background:rgba(255,159,10,.12)}
.§flip{position:absolute;inset:0;z-index:72;display:grid;place-items:center;background:rgba(0,0,0,.4);cursor:pointer}
.§flipp{width:300px;height:380px;border-radius:22px;transform-origin:bottom;animation:rjflip .9s var(--spring) both;display:flex;flex-direction:column;justify-content:center;align-items:center;gap:10px;text-align:center;padding:24px;box-shadow:0 30px 70px rgba(0,0,0,.6)}
@keyframes rjflip{from{transform:perspective(900px) rotateX(-95deg)}}
.§snow{position:absolute;inset:0;pointer-events:none;overflow:hidden}.§snow i{position:absolute;top:-10px;width:5px;height:5px;border-radius:50%;background:#fff;opacity:.8;animation:rjsnow linear infinite}
@keyframes rjsnow{to{transform:translateY(900px)}}
.§book{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;padding:0 16px}
.§bk{border-radius:12px;overflow:hidden;background:rgba(255,255,255,.06);cursor:pointer;text-align:center;padding-bottom:6px}.§bk .im{aspect-ratio:1;background:center/cover}.§bk b{display:block;font-size:12px;margin-top:4px}.§bk span{font-size:12px;color:var(--ink3)}
.§bk:not(.got) .im{filter:grayscale(1) brightness(.4)}
/* city stamp */
.§sg{position:absolute;inset:0;background:radial-gradient(120% 80% at 50% 0%,#1b2433,#05070a);overflow:hidden}
.§sgnav{display:flex;align-items:center;justify-content:space-between;padding:58px 16px 8px}.§sgnav .t{text-align:center}.§sgnav .t b{display:block;font:700 17px var(--sysd)}.§sgnav .t span{font-size:12px;color:var(--ink2)}
.§note{position:relative;z-index:5;margin:8px 22px;background:#fff;color:#1a1a1a;border-radius:8px;padding:14px 16px 10px;box-shadow:0 14px 30px rgba(0,0,0,.45);touch-action:none;cursor:grab;transition:transform .3s var(--ease),opacity .4s}
.§note.grab{cursor:grabbing;transition:none}.§note.sent{transform:translateY(330px) scale(.3)!important;opacity:0}
.§note textarea{width:100%;border:0;resize:none;font:600 17px var(--sys);color:#111;background:none;outline:none;min-height:56px;margin-top:8px}
.§noteh{display:flex;justify-content:space-between;gap:10px}.§noteh b{font-size:13px}.§noteh small{display:block;color:#888;font-size:12px}
.§shot{width:36px;height:36px;border:1.5px dashed #aaa;border-radius:4px;display:grid;place-items:center;color:#999;overflow:hidden;flex:0 0 auto;cursor:pointer;background:#f3f3f3}
.§shot.has{border:0}.§shot img{width:100%;height:100%;object-fit:cover}
.§notem{display:flex;justify-content:space-between;font-size:12px;color:#999;border-top:1px dashed #ccc;padding-top:6px}
.§box{position:absolute;left:50%;bottom:150px;width:150px;margin-left:-75px;transition:transform .35s var(--spring)}.§box.armed{transform:translateY(-8px) scale(1.04)}
.§box img{width:100%;display:block;filter:drop-shadow(0 20px 30px rgba(0,0,0,.6))}
.§sghint{position:absolute;left:0;right:0;bottom:104px;text-align:center;font-size:12px;color:var(--ink2)}
.§sgfoot{position:absolute;left:16px;right:16px;bottom:30px;display:flex;flex-direction:column;align-items:center;gap:10px}
.§printer{margin:6px 22px 0;height:58px;border-radius:12px;background:linear-gradient(#e8e8ea,#a9abb0);position:relative;box-shadow:0 10px 20px rgba(0,0,0,.5)}
.§printer::after{content:"";position:absolute;left:18px;right:18px;bottom:16px;height:8px;border-radius:4px;background:#111}
.§paperwrap{margin:-22px 40px 0;overflow:hidden;padding-top:0;height:470px;position:relative}
.§paper{background:#fff;color:#1a1a1a;padding:14px 14px 18px;transform:translateY(-100%);transition:transform 1.6s cubic-bezier(.2,.8,.2,1);-webkit-mask:linear-gradient(#000,#000) top/100% calc(100% - 8px) no-repeat,radial-gradient(circle 5px at 50% 100%,transparent 4.5px,#000 5px) bottom/10px 8px repeat-x;mask:linear-gradient(#000,#000) top/100% calc(100% - 8px) no-repeat,radial-gradient(circle 5px at 50% 100%,transparent 4.5px,#000 5px) bottom/10px 8px repeat-x}
.§paper.out{transform:none}
.§slk{font-size:12px;color:#888}.§slhr{border-top:1px dashed #ccc;margin:8px 0}.§slbig{font:800 20px var(--mono)}
.§poem{position:relative;background:#f4f4f4;border-radius:8px;padding:12px;font:600 13px var(--sys);min-height:52px}
.§poem canvas{position:absolute;inset:0;width:100%;height:100%;border-radius:8px;touch-action:none;cursor:crosshair}
.§bars{display:flex;height:26px;gap:0;margin-top:6px}.§bars i{background:#111;height:100%}
.§cam{position:absolute;left:20px;right:20px;top:120px;height:470px;border-radius:28px;overflow:hidden;background:center/cover;box-shadow:0 0 0 999px rgba(0,0,0,.6)}
.§cam .live{position:absolute;inset:0;background:inherit;animation:rjsway 6s ease-in-out infinite alternate}
@keyframes rjsway{to{transform:scale(1.08) translate(-8px,6px)}}
.§cam .flash{position:absolute;inset:0;background:#fff;opacity:0;pointer-events:none}.§cam .flash.on{animation:rjflashw .45s ease}
@keyframes rjflashw{0%{opacity:.95}100%{opacity:0}}
.§shutter{position:absolute;left:50%;bottom:110px;width:76px;height:76px;margin-left:-38px;border-radius:50%;border:5px solid #fff;background:rgba(255,255,255,.25);cursor:pointer;transition:transform .15s var(--spring)}
.§shutter:active{transform:scale(.88)}.§shutter::after{content:"";position:absolute;inset:5px;border-radius:50%;background:#fff}
.§camx{position:absolute;left:32px;top:132px;z-index:3}
.§campad{position:absolute;bottom:126px;width:44px;height:44px;border-radius:22px;background:rgba(0,0,0,.5);border:0;color:#fff;display:grid;place-items:center;cursor:pointer;z-index:3}
.§rv{position:absolute;left:20px;right:20px;top:610px;display:flex;gap:12px}
.§hint{position:absolute;left:0;right:0;top:12px;text-align:center;font-size:12px;color:rgba(255,255,255,.85);z-index:2}
.§chk{opacity:0;color:var(--link)}.cell.on .§chk{opacity:1}.sheet .btn.on,.§pickb.on{background:#F8F8F8;color:#000}
.§spo span svg{opacity:0}.§spo.on span{background:#F8F8F8;color:#000;border-color:#F8F8F8}.§spo.on span svg{opacity:1}
.§toggle-row{display:flex;justify-content:space-between;align-items:center;padding:12px 16px}
`;
  const st = document.createElement('style');
  st.id = 'roam-journey-css';
  st.textContent = X(css);
  document.head.appendChild(st);
})(window.Proto);
