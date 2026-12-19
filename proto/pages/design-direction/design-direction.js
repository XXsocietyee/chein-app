/* #/design-direction — initiative A (handoff/INITIATIVES-1219.md): three visual directions for 城瘾, each on the same six
   key screens (home, topic detail, play HUD, passport, team status, settings), light + dark, 402×874.
   Containers and controls are drawn as their iOS 26 equivalents (system nav bar with glass buttons, floating tab bar with a
   search tab, tab-view bottom accessory, sheets with a grabber, Close in the cancellation position, inset-grouped lists,
   glass only on controls). The directions differ only in content: type in moments, colour, imagery, motion.
   Spec + critique: handoff/DESIGN-DIRECTION-1219.md.
   States: normal (side by side + recommendation), a / b / c (one direction: tokens, type, motion, 12 screens),
   <dir>-<screen>-<theme> (one screen full size, e.g. a-home-light) — used for the 402×874 screenshots. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const at = P.ui.attrs;
  const en = () => P.lang && P.lang() === 'en';
  const T = (zh, e) => (en() ? e : zh);

  /* ---------------- icons (SF Symbols stand-ins, 24 grid) ---------------- */
  const X = {
    pause: '<path fill="currentColor" d="M7 4.5h3.2v15H7zm6.8 0H17v15h-3.2z"/>',
    loc: '<path fill="currentColor" d="M20.6 3.4 3.8 10.2c-.8.3-.7 1.4.1 1.6l6.6 1.7 1.7 6.6c.2.8 1.3.9 1.6.1z"/>',
    layers: '<path fill="currentColor" d="m12 3 9.5 5L12 13 2.5 8zm-7.6 8.6L12 15.6l7.6-4 1.9 1L12 17.6 2.5 12.6zm0 4.4L12 20l7.6-4 1.9 1L12 22 2.5 17z"/>',
    walk: '<circle cx="13.5" cy="4.2" r="2" fill="currentColor"/><path fill="currentColor" d="M12.3 7.2c.9-.3 1.9.1 2.3 1l1.3 2.6 2.6 1.2a1 1 0 0 1-.8 1.8l-3-1.3-.9-1.7-.8 3.6 2.6 2.6.9 4.4a1 1 0 0 1-2 .4l-.8-3.8-2.2-2-1 4.2a1 1 0 0 1-1.9-.5l2-8.6-1.6.8-1 2.9a1 1 0 0 1-1.9-.6l1.1-3.3a1 1 0 0 1 .5-.6z"/>',
    globe: '<path fill="none" stroke="currentColor" stroke-width="1.8" d="M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18m0 0c2.6 2.4 3.9 5.4 3.9 9s-1.3 6.6-3.9 9m0-18C9.4 5.4 8.1 8.4 8.1 12s1.3 6.6 3.9 9M3.5 9h17m-17 6h17"/>',
    hand: '<path fill="currentColor" d="M8 11V5.5a1.5 1.5 0 0 1 3 0V10h.5V4a1.5 1.5 0 0 1 3 0v6h.5V5.5a1.5 1.5 0 0 1 3 0V14c0 4.4-2.6 7-6.4 7-2.7 0-4.3-1.1-5.7-3.3L3.6 13a1.5 1.5 0 0 1 2.4-1.7L8 13.6z"/>',
    wave: '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M3 12h2m3-5v10m4-13v16m4-12v8m4-5v2"/>',
    moon: '<path fill="currentColor" d="M14.5 2.8a8.6 8.6 0 1 0 6.7 12.6A7.4 7.4 0 0 1 14.5 2.8"/>',
    timer: '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M10 2.5h4M12 8v5l3 2"/><circle cx="12" cy="13.5" r="7.5" fill="none" stroke="currentColor" stroke-width="2"/>',
    scan: '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M4 8V5.5A1.5 1.5 0 0 1 5.5 4H8m8 0h2.5A1.5 1.5 0 0 1 20 5.5V8m0 8v2.5a1.5 1.5 0 0 1-1.5 1.5H16m-8 0H5.5A1.5 1.5 0 0 1 4 18.5V16M7 12h10"/>',
    bulb: '<path fill="currentColor" d="M12 2.5a6.5 6.5 0 0 0-3.9 11.7c.6.5.9 1.1.9 1.8v.5h6V16c0-.7.3-1.3.9-1.8A6.5 6.5 0 0 0 12 2.5M9.5 18.5h5v1a2 2 0 0 1-2 2h-1a2 2 0 0 1-2-2z"/>',
    sparkles: '<path fill="currentColor" d="M10 3l1.6 4.6L16 9.2l-4.4 1.6L10 15.4l-1.6-4.6L4 9.2l4.4-1.6zm7.5 9 .9 2.4 2.4.9-2.4.9-.9 2.4-.9-2.4-2.4-.9 2.4-.9z"/>',
    chevr: '<path fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" d="m9.5 5.5 6.5 6.5-6.5 6.5"/>',
    chevd: '<path fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" d="m6.5 9.5 5.5 5.5 5.5-5.5"/>',
  };
  const I = (n, s) => X[n] ? `<svg width="${s || 20}" height="${s || 20}" viewBox="0 0 24 24" aria-hidden="true">${X[n]}</svg>` : P.icon(n, s);
  const SIG = '<svg width="18" height="12" viewBox="0 0 18 12"><path fill="currentColor" d="M1 9h2v3H1zm4-2h2v5H5zm4-2h2v7H9zm4-3h2v10h-2z"/></svg>';
  const WIFI = '<svg width="16" height="12" viewBox="0 0 16 12"><path fill="currentColor" d="M8 3c2.2 0 4.2.9 5.6 2.3l1.2-1.2A9.6 9.6 0 0 0 8 1.3 9.6 9.6 0 0 0 1.2 4.1l1.2 1.2A7.9 7.9 0 0 1 8 3m0 3.3c1.3 0 2.5.5 3.4 1.4l1.2-1.2A6.4 6.4 0 0 0 8 4.6a6.4 6.4 0 0 0-4.6 1.9l1.2 1.2A4.7 4.7 0 0 1 8 6.3M8 9.5 9.7 8.8a2.4 2.4 0 0 0-3.4 0z"/></svg>';
  const BAT = '<svg width="27" height="13" viewBox="0 0 27 13"><rect x=".5" y=".5" width="23" height="12" rx="3.5" fill="none" stroke="currentColor" opacity=".4"/><rect x="2" y="2" width="18" height="9" rx="2" fill="currentColor"/><path fill="currentColor" opacity=".4" d="M25 4.5v4a2 2 0 0 0 0-4"/></svg>';

  /* ---------------- real content (mini-program + owner art) ---------------- */
  const A = (p) => 'assets/' + p;
  const MAP = (t) => A(`gameplay/map-9914601-${t}.jpg`);
  const AV = [A('avatar.jpg'), A('roam-journey/memoji-1.png'), A('roam-journey/memoji-2.png'), A('roam-journey/memoji-3.png')];
  // 外滩夜行计划 — 8 stops (mini-program task list), next = 邮政大楼 (index 4)
  const STOPS = [['外滩源', '源'], ['外白渡桥', '渡'], ['礼查饭店', '礼'], ['上海大厦', '厦'], ['邮政大楼', '邮'], ['四行仓库', '仓'], ['乍浦路桥', '乍'], ['苏河湾', '湾']];
  const NEXT = 4;
  // B: streets lit by earlier walks (23 % of the city), normalised polylines
  const LIT = [[[0.08, 0.18], [0.22, 0.16], [0.34, 0.2], [0.42, 0.14]], [[0.62, 0.08], [0.7, 0.22], [0.86, 0.3], [0.97, 0.28]], [[0.1, 0.42], [0.2, 0.47], [0.26, 0.58]], [[0.84, 0.5], [0.9, 0.62], [0.82, 0.74]], [[0.5, 0.3], [0.58, 0.38]], [[0.14, 0.7], [0.3, 0.76], [0.4, 0.9]]];
  // route on the map, normalised (x, y)
  const PTS = [[0.78, 0.86], [0.70, 0.77], [0.60, 0.70], [0.53, 0.61], [0.44, 0.52], [0.31, 0.45], [0.38, 0.35], [0.24, 0.27]];
  // 冬季·老城 seasonal stamp book (P.bp.set) — owner's enamel-pin art in assets/badges
  const SET = [['园', '豫园', '12月10日', 1, '#1F6E5A'], ['庙', '城隍庙', '12月10日', 0, '#8E3B2F'], ['门', '老西门', '12月11日', 0], ['文', '文庙', '12月11日', 1, '#33415C'], ['渡', '董家渡', '12月13日', 0], ['铺', '十六铺', '12月13日', 0, '#3D2B1F'],
    ['浜', '方浜中路', '12月14日', 0], ['南', '小南门', '12月14日', 0], ['阁', '大境阁', '12月16日', 0, '#2E4A3A'], ['香', '露香园', null, 0], ['乔', '乔家路', null, 0, '#7A2E3B'], ['书', '书隐楼', null, 0]];
  const pin = (i, locked) => A(`badges/stamp-${i + 1}${locked ? '-l' : ''}.webp`);
  const pinM = (i) => A(`badges/stamp-${i + 1}-m.webp`);
  const TOPICS = [['街头寻味猎人', '一条巷子一口味道', 'flavor-tour.jpg', '¥39', '4 小时'], ['苏州河胶片计划', '沿苏州河寻找四个镜头', 'shanghai-slice.jpg', '¥49', '5 小时'], ['中年的一天', '把一天过成一部短片', 'midlife-day.jpg', '¥39', '3 小时'], ['高温末日逃生', '浦东四座室内方舟', 'heat-escape.jpg', '¥59', '6 小时']];
  const TEAMS = [['周末小队', 4, '01:12', 'go', [0, 1, 2, 3]], ['外滩夜行 2 队', 6, '01:31', 'go', [1, 3, 2]], ['阿哲和朋友们', 8, '01:48', 'done', [2, 0, 3, 1]], ['夜猫子', 2, '00:41', 'stop', [3, 1]], ['四行观察员', 0, '—', 'wait', [0, 2]]];
  const ST = { go: ['在路上', 'var(--ok)'], done: ['已完成', 'var(--ink3)'], stop: ['停留 12 分钟', 'var(--warn)'], wait: ['未出发', 'var(--ink3)'] };

  /* ---------------- shared iOS 26 chrome ---------------- */
  const status = (onDark) => `<div class="dd-sb${onDark ? ' on-dark' : ''}"><span>9:41</span><span class="r">${SIG}${WIFI}${BAT}</span></div><i class="dd-island"></i>`;
  const gb = (ic, label, cls) => `<span class="dd-gb${cls ? ' ' + cls : ''}" role="button" aria-label="${esc(label)}">${I(ic, 20)}</span>`;
  const gg = (items) => `<span class="dd-gg">${items.map(([ic, l]) => `<span role="button" aria-label="${esc(l)}">${I(ic, 20)}</span>`).join('')}</span>`;
  const gtext = (t, cls) => `<span class="dd-gt${cls ? ' ' + cls : ''}" role="button">${t}</span>`;
  const nav = (o) => `<div class="dd-nav${o.over ? ' over' : ''}"><div class="l">${o.left || ''}</div>${o.title ? `<div class="t">${o.title}</div>` : ''}<div class="r">${o.right || ''}</div></div>`;
  const edge = (cls) => `<div class="dd-edge${cls ? ' ' + cls : ''}" aria-hidden="true"></div>`;
  const home = () => '<i class="dd-hi" aria-hidden="true"></i>';
  const HUDBOX = [0.06, -0.02, 1.02, 0.64];
  const TABS = [['house', '首页', 'Home'], ['compass', '漫游', 'Roam'], ['people', '俱乐部', 'Clubs'], ['me', '我的', 'Me']];
  const tabbar = (sel) => `<div class="dd-tabs"><div class="dd-tabcap">${TABS.map(([ic, zh, e], i) => `<span class="dd-ti${i === sel ? ' sel' : ''}">${ic === 'me' ? `<img src="${AV[0]}" alt="">` : I(ic, 24)}<b>${T(zh, e)}</b></span>`).join('')}</div><span class="dd-tsearch" role="button" aria-label="搜索">${I('search', 24)}</span></div>`;
  const accessory = (art, k, t, ic) => `<div class="dd-acc"><span class="art" style="background-image:url(${art})"></span><span class="tx"><small>${k}</small><b>${t}</b></span><span class="dd-accb" role="button" aria-label="暂停">${I(ic || 'pause', 20)}</span></div>`;
  const seg = (items, sel) => `<div class="dd-seg">${items.map((t, i) => `<span class="${i === sel ? 'sel' : ''}">${t}</span>`).join('')}</div>`;
  const avs = (ix, n) => `<span class="dd-avs">${ix.slice(0, n || 4).map((i) => `<img src="${AV[i]}" alt="">`).join('')}</span>`;
  const btnP = (t, cls) => `<span class="dd-bp${cls ? ' ' + cls : ''}" role="button">${t}</span>`;
  const btnG = (t, cls) => `<span class="dd-bg${cls ? ' ' + cls : ''}" role="button">${t}</span>`;
  const sheet = (inner, h, cls) => `<div class="dd-sheet${cls ? ' ' + cls : ''}" style="height:${h}px"><i class="dd-grab"></i>${inner}</div>`;
  const S = (t) => `<span class="dd-serif">${t}</span>`; // display face for moments (subset: assets/design-direction/dd-serif.woff2)

  // settings — S class, the same Form in every direction (only accent + profile imagery differ)
  const cell = (ic, bg, t, v, o) => `<div class="dd-row"><span class="dd-ic" style="background:${bg}">${I(ic, 17)}</span><span class="tt">${t}</span>${v ? `<span class="vv">${v}</span>` : ''}${o && o.toggle !== undefined ? `<span class="dd-tg${o.toggle ? ' on' : ''}"><i></i></span>` : `<span class="ch">${I('chevr', 14)}</span>`}</div>`;
  const settings = (dir, theme, extra) => `${status()}<div class="dd-body grouped">
      <div class="dd-lt-wrap"><div class="dd-lt">设置</div></div>
      <div class="dd-group"><div class="dd-row prof"><img class="av" src="${AV[0]}" alt=""><span class="tt"><b>探索者</b><small>${extra}</small></span><span class="ch">${I('chevr', 14)}</span></div></div>
      <div class="dd-group">${cell('bell', '#FF3B30', '通知')}${cell('loc', '#007AFF', '位置与隐私', '仅本场')}${cell('hand', '#FF9500', '未成年模式', '关闭')}</div>
      <div class="dd-group">${cell('wave', '#5856D6', '触感反馈', '', { toggle: true })}${cell('walk', '#34C759', '自动记录足迹', '', { toggle: true })}${cell('moon', '#AF52DE', '夜间提醒', '', { toggle: false })}</div>
      <div class="dd-group">${cell('globe', '#007AFF', '语言', '简体中文')}${cell('info', '#8E8E93', '关于城瘾', 'v4.0')}</div>
      <div class="dd-group"><div class="dd-row center"><span class="tt dz">退出登录</span></div></div>
    </div>${edge('solid')}${nav({ left: gb('back', '返回'), title: '' })}${edge('bot')}${tabbar(3)}${home()}`;

  /* ---------------- map layer (MapKit stand-in) ---------------- */
  function routeSvg(w, h, style, theme, opt) {
    const o = opt || {};
    const bx = o.box || [0, 0, 1, 1];
    const pts = PTS.map(([x, y]) => [(bx[0] + x * (bx[2] - bx[0])) * w, (bx[1] + y * (bx[3] - bx[1])) * h]);
    const path = (arr) => arr.map((p, i) => `${i ? 'L' : 'M'}${p[0].toFixed(1)} ${p[1].toFixed(1)}`).join(' ');
    const done = pts.slice(0, NEXT + 1); const rest = pts.slice(NEXT);
    let s = '';
    if (style === 'a') {
      s += `<path d="${path(rest)}" fill="none" stroke="var(--accent)" stroke-width="3" stroke-dasharray="2 7" stroke-linecap="round"/>`;
      s += `<path d="${path(done)}" fill="none" stroke="var(--ink)" stroke-width="4.5" stroke-linecap="round" stroke-linejoin="round"/>`;
      pts.forEach((p, i) => {
        const z = o.seal || 26;
        if (i < NEXT) s += `<g transform="translate(${p[0]} ${p[1]}) rotate(${[-6, 4, -3, 7][i % 4]})"><rect x="${-z / 2}" y="${-z / 2}" width="${z}" height="${z}" rx="3" fill="var(--seal)"/><rect x="${-z / 2 + 2.5}" y="${-z / 2 + 2.5}" width="${z - 5}" height="${z - 5}" rx="1.5" fill="none" stroke="var(--on-seal)" stroke-width="1" opacity=".7"/><text x="0" y="${z * 0.2}" text-anchor="middle" font-size="${z * 0.56}" class="svgserif" fill="var(--on-seal)">${STOPS[i][1]}</text></g>`;
        else if (i === NEXT) s += `<g transform="translate(${p[0]} ${p[1]})"><rect class="dd-pulse" x="${-z / 2 - 6}" y="${-z / 2 - 6}" width="${z + 12}" height="${z + 12}" rx="6" fill="none" stroke="var(--accent)" stroke-width="2"/><rect x="${-z / 2}" y="${-z / 2}" width="${z}" height="${z}" rx="3" fill="var(--paper)" stroke="var(--accent)" stroke-width="2" stroke-dasharray="3 2.4"/><text x="0" y="${z * 0.2}" text-anchor="middle" font-size="${z * 0.56}" class="svgserif" fill="var(--accent)">${STOPS[i][1]}</text></g>`;
        else s += `<rect x="${p[0] - 6}" y="${p[1] - 6}" width="12" height="12" rx="2" fill="var(--paper)" stroke="var(--ink2)" stroke-width="1.5"/>`;
      });
    } else if (style === 'b') {
      s += `<path d="${path(rest)}" fill="none" stroke="var(--ink)" stroke-opacity=".35" stroke-width="2.5" stroke-dasharray="1 7" stroke-linecap="round"/>`;
      s += `<path d="${path(done)}" fill="none" stroke="var(--lamp)" stroke-width="14" stroke-linecap="round" stroke-linejoin="round" opacity=".35" filter="url(#ddglow-${theme})"/>`;
      s += `<path d="${path(done)}" fill="none" stroke="var(--lamp)" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>`;
      pts.forEach((p, i) => {
        if (i < NEXT) s += `<circle cx="${p[0]}" cy="${p[1]}" r="9" fill="var(--lamp)" opacity=".35" filter="url(#ddglow-${theme})"/><circle cx="${p[0]}" cy="${p[1]}" r="5" fill="var(--lamp)" stroke="var(--bg)" stroke-width="2"/>`;
        else if (i === NEXT) s += `<circle class="dd-pulse" cx="${p[0]}" cy="${p[1]}" r="16" fill="none" stroke="var(--lamp)" stroke-width="2"/><circle cx="${p[0]}" cy="${p[1]}" r="8" fill="var(--bg)" stroke="var(--lamp)" stroke-width="3"/>`;
        else s += `<circle cx="${p[0]}" cy="${p[1]}" r="4" fill="var(--bg)" stroke="var(--ink)" stroke-opacity=".5" stroke-width="1.5"/>`;
      });
    } else {
      s += `<path d="${path(pts)}" fill="none" stroke="var(--road-edge)" stroke-width="20" stroke-linecap="round" stroke-linejoin="round"/>`;
      s += `<path d="${path(pts)}" fill="none" stroke="var(--road)" stroke-width="15" stroke-linecap="round" stroke-linejoin="round"/>`;
      s += `<path d="${path(done)}" fill="none" stroke="var(--d-blue)" stroke-width="5" stroke-linecap="round" stroke-linejoin="round" stroke-dasharray="0.1 9"/>`;
      pts.forEach((p, i) => {
        const c = DC[i % DC.length]; const z = o.tile || 30;
        s += `<g transform="translate(${p[0]} ${p[1]})"><rect x="${-z / 2}" y="${-z / 2 + 3}" width="${z}" height="${z}" rx="9" fill="var(--tile-shadow)"/><rect x="${-z / 2}" y="${-z / 2}" width="${z}" height="${z}" rx="9" fill="${i <= NEXT ? `var(--d-${c})` : 'var(--tile-off)'}"/><text x="0" y="${z * 0.19}" text-anchor="middle" font-size="${z * 0.5}" class="svground" fill="${i <= NEXT ? '#fff' : 'var(--ink2)'}">${i + 1}</text></g>`;
      });
      const p = pts[NEXT];
      s += `<g class="dd-hop" transform="translate(${p[0] + 4} ${p[1] - 30})"><circle r="15" fill="#fff"/><circle r="15" fill="none" stroke="var(--d-orange)" stroke-width="3"/><clipPath id="ddtok-${theme}${o.id || ''}"><circle r="12"/></clipPath><image href="${AV[0]}" x="-12" y="-12" width="24" height="24" clip-path="url(#ddtok-${theme}${o.id || ''})"/></g>`;
    }
    const defs = `<defs><filter id="ddglow-${theme}" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="5"/></filter></defs>`;
    return `<svg class="dd-route" viewBox="0 0 ${w} ${h}" width="${w}" height="${h}" aria-hidden="true">${defs}${s}</svg>`;
  }
  // fog of war for direction B: map dims except the lit corridor along the walked route
  function fogSvg(w, h, theme, strength, box, lit) {
    const bx = box || [0, 0, 1, 1];
    const pts = PTS.slice(0, NEXT + 1).map(([x, y]) => `${((bx[0] + x * (bx[2] - bx[0])) * w).toFixed(1)},${((bx[1] + y * (bx[3] - bx[1])) * h).toFixed(1)}`).join(' ');
    const id = 'ddfog' + theme + w + h;
    return `<svg class="dd-fog" viewBox="0 0 ${w} ${h}" width="${w}" height="${h}" aria-hidden="true"><defs><filter id="${id}b"><feGaussianBlur stdDeviation="18"/></filter><mask id="${id}"><rect width="${w}" height="${h}" fill="#fff"/><polyline points="${pts}" fill="none" stroke="#000" stroke-width="70" stroke-linecap="round" stroke-linejoin="round" filter="url(#${id}b)"/>${lit ? LIT.map((l) => `<polyline points="${l.map(([x, y]) => `${(x * w).toFixed(1)},${(y * h).toFixed(1)}`).join(' ')}" fill="none" stroke="#000" stroke-width="54" stroke-linecap="round" stroke-linejoin="round" filter="url(#${id}b)"/>`).join('') : ''}</mask></defs><rect width="${w}" height="${h}" fill="var(--fog)" opacity="${strength || 0.78}" mask="url(#${id})"/>${lit ? LIT.map((l) => { const d = l.map(([x, y], i) => `${i ? 'L' : 'M'}${(x * w).toFixed(1)} ${(y * h).toFixed(1)}`).join(' '); return `<path d="${d}" fill="none" stroke="var(--lamp)" stroke-width="10" stroke-linecap="round" stroke-linejoin="round" opacity=".3" filter="url(#ddglow-${theme})"/><path d="${d}" fill="none" stroke="var(--lamp)" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round" opacity=".85"/>`; }).join('') : ''}</svg>`;
  }
  const mapBox = (dir, theme, w, h, inner, pos) => `<div class="dd-map" style="width:${w}px;height:${h}px;background-image:url(${MAP(theme)});background-position:${pos || 'center'}">${inner || ''}</div>`;
  const DC = ['orange', 'red', 'violet', 'blue', 'teal', 'orange', 'red', 'blue'];

  /* ================= A · 朱印 Cinnabar passport ================= */
  const sealA = (g, on, z, rot) => `<span class="a-seal${on ? '' : ' off'}" style="--z:${z || 26}px;--r:${rot || 0}deg"><i>${g}</i></span>`;
  const stampA = (img, w, h, cls) => `<span class="a-stamp${cls ? ' ' + cls : ''}" style="width:${w}px;height:${h}px"><span class="ph" style="background-image:url(${img})"></span></span>`;
  const A_SCREENS = {
    home: (t) => `${status()}<div class="dd-body">
        <div class="dd-lt-wrap"><small class="dd-kick">12月19日 星期六 · 上海 4°</small><div class="dd-lt">今天</div></div>
        <div class="a-pass" role="button">
          <div class="a-pass-h"><span class="k">本季护照</span><span class="k">还剩 72 天</span></div>
          <div class="a-pass-m"><img src="${A('badges/set-winter-old.webp')}" alt=""><div><div class="ttl">${S('冬季·老城')}</div><div class="num"><b>9</b><span>/ 12 枚</span></div></div></div>
          <div class="a-seals">${SET.map((s, i) => sealA(s[0], !!s[2], 24, [-4, 3, -2, 5, -5, 2][i % 6])).join('')}</div>
        </div>
        <div class="dd-sec"><h3>今晚</h3><span>全部</span></div>
        <div class="a-ev">${stampA(A('fe-night.jpg'), 92, 112)}<div class="tx"><b>外滩夜行</b><span>今晚 19:30 · 外滩 2.1 km</span><span class="dd-dot" style="--c:var(--warn)">剩 6 席</span></div>${sealA('夜', true, 34, -8)}</div>
        <div class="dd-sec"><h3>本周主题</h3><span>全部</span></div>
        <div class="a-rail">${TOPICS.map(([n, s, img, p, d]) => `<div class="a-card">${stampA(A(img), 148, 180)}<b>${n}</b><span>${p} · ${d}</span></div>`).join('')}</div>
      </div>${edge()}${nav({ left: gtext(`上海 ${I('chevd', 12)}`), right: gb('bell', '通知') })}${accessory(A('fe-night.jpg'), '第 5 站 · 420 m', '外滩夜行计划')}${edge('bot')}${tabbar(0)}${home()}`,
    topic: (t) => `${status(true)}<div class="dd-body">
        <div class="a-hero" style="background-image:url(${A('fe-night.jpg')})"></div>
        <div class="a-thead">${sealA('夜', true, 58, -7)}<small class="dd-kick">城市定向 · 外滩夜行俱乐部</small><h1>${S('外滩夜行计划')}</h1><p>跟着线索走过外滩的夜色，在老建筑之间找出藏起来的钟声。</p></div>
        <div class="dd-stats3"><div><b>8</b><span>站</span></div><div><b>2.1</b><span>公里</span></div><div><b>90</b><span>分钟</span></div></div>
        <div class="dd-sec"><h3>沿途印章</h3><span>0 / 8</span></div>
        <div class="a-route">${STOPS.map(([n, g], i) => `<span>${sealA(g, false, 34, 0)}<small>${n.slice(0, 4)}</small></span>`).join('')}</div>
        <div class="dd-sec"><h3>我的队伍</h3></div>
        <div class="dd-card row"><span class="dd-avs">${[0, 1, 2].map((i) => `<img src="${AV[i]}" alt="">`).join('')}<i class="add">+</i></span><span class="tx"><b>周末小队</b><small>3 / 4 · 还差 1 人</small></span><span class="ch">${I('chevr', 14)}</span></div>
      </div>${nav({ left: gb('back', '返回'), right: gg([['share', '分享'], ['ellipsis', '更多']]), over: true })}${edge('bot tall')}<div class="dd-cta">${btnP('开始 · ¥68', 'wide')}</div>${edge('bot')}${tabbar(0)}${home()}`,
    hud: (t) => `${status()}${mapBox('a', t, 402, 874, routeSvg(402, 874, 'a', t, { seal: 28, box: HUDBOX }), '40% 50%')}<div class="a-paper-veil"></div>
        ${nav({ left: gb('xmark', '关闭'), title: `<span class="dd-gcap"><b>外滩夜行计划</b><small>第 3 章</small></span>`, right: gb('ellipsis', '更多'), over: true })}
        <div class="dd-mapctl">${gg([['loc', '我的位置'], ['layers', '地图样式']])}</div>
        ${sheet(`<div class="a-hud"><div class="k">下一站 · 第 5 / 8 站</div><div class="nm">${S('邮政大楼')}</div><div class="sub">420 m · 步行约 6 分钟</div>
          <div class="dd-stats3 in"><div><b>01:12:08</b><span>用时</span></div><div><b>1.4</b><span>公里</span></div><div><b>3/4</b><span>队伍在附近</span></div></div>
          <div class="dd-btnrow">${btnG(`${I('bulb', 18)} 线索`)}${btnP(`${I('scan', 18)} 扫码到达`, 'grow')}</div></div>`, 318)}${home()}`,
    passport: (t) => `${status()}<div class="dd-body">
        <div class="a-ph">
          <img src="${A('badges/set-winter-old.webp')}" alt="">
          <h1>${S('冬季·老城')}</h1><p>12 月 1 日 – 2 月 28 日 · 还剩 72 天</p>
          <div class="a-prog"><i style="width:75%"></i></div><div class="a-progl"><b>9 / 12</b><span>集齐得限量编号徽章</span></div>
        </div>
        ${seg(['全部', '已盖', '未盖'], 0)}
        <div class="a-grid">${SET.slice(0, 9).map((s, i) => `<div class="a-gi"><span class="pinw"><img src="${s[3] ? pinM(i) : pin(i)}" alt="">${s[3] ? '<i class="gold">彩</i>' : ''}</span><b>${s[1]}</b><small>${s[2]}</small></div>`).join('')}</div>
      </div>${edge()}${nav({ left: gb('back', '返回'), title: '', right: gb('share', '分享') })}${edge('bot')}${tabbar(1)}${home()}`,
    team: (t) => `${status()}<div class="dd-body">
        <div class="dd-lt-wrap"><div class="dd-lt">队伍状态</div><small class="dd-sub">外滩夜行计划 · 今晚 19:30 场</small></div>
        <div class="dd-stats3 big"><div><b>2</b><span>在路上</span></div><div><b>1</b><span>已完成</span></div><div><b>1</b><span>未出发</span></div></div>
        ${TEAMS.slice(0, 4).map(([n, k, tm, st, m]) => `<div class="a-team"><div class="h"><b>${n}</b><span class="dd-dot" style="--c:${ST[st][1]}">${ST[st][0]}</span></div>
          <div class="a-tstops">${STOPS.map(([, g], i) => sealA(g, i < k, 22, 0)).join('')}</div>
          <div class="f">${avs(m)}<span>${k ? `第 ${Math.min(k + 1, 8)} 站 · ${STOPS[Math.min(k, 7)][0]}` : '集合点 · 外滩源'}</span><b class="tm">${tm}</b></div></div>`).join('')}
      </div>${edge()}${nav({ left: gb('back', '返回'), right: gb('ellipsis', '更多') })}${edge('bot')}${tabbar(2)}${home()}`,
    settings: (t) => settings('a', t, `护照 · 9 枚印章 · Lv.6`),
  };

  /* ================= B · 灯火 Lit city ================= */
  const B_SCREENS = {
    home: (t) => `${status()}<div class="dd-body">
        <div class="b-hero">${mapBox('b', t, 402, 470, fogSvg(402, 470, t, 0.86, null, true) + routeSvg(402, 470, 'b', t), '30% 40%')}<div class="b-hero-fade"></div>
          <div class="b-lit"><small>上海 · 已点亮</small><div class="b-big">23<i>%</i></div><span>本周 +1.8% · 6 条街新亮起</span></div></div>
        <div class="b-week"><div><b>6</b><span>条街新亮起</span></div><div><b>12.4</b><span>公里 · 本周</span></div><div><b>3</b><span>枚印章</span></div></div>
        <div class="dd-sec"><h3>今晚</h3><span>全部</span></div>
        <div class="b-list">${[['外滩夜行', '19:30 · 外滩 · 2.1 km', 'fe-night.jpg', '剩 6 席'], ['城市相机漫步', '周六 14:00 · 武康路', 'city-camera.jpg', '免费'], ['寻宝猎人', '周日 10:00 · 豫园', 'treasure-hunter.jpg', '剩 12 席']].map(([n, s, img, r]) => `<div class="b-li"><span class="th" style="background-image:url(${A(img)})"></span><span class="tx"><b>${n}</b><small>${s}</small></span><span class="rt">${r}</span></div>`).join('')}</div>
      </div>${nav({ right: gb('bell', '通知'), left: gtext(`上海 ${I('chevd', 12)}`), over: true })}${edge('bot')}${accessory(A('fe-night.jpg'), '第 5 站 · 420 m', '外滩夜行计划')}${tabbar(0)}${home()}`,
    topic: (t) => `${status()}<div class="dd-body">
        <div class="b-thero">${mapBox('b', t, 402, 400, fogSvg(402, 400, t, 0.5) + routeSvg(402, 400, 'b', t), '35% 45%')}<div class="b-hero-fade"></div>
          <div class="b-ttl"><small>城市定向 · 外滩夜行俱乐部</small><h1>外滩夜行计划</h1></div></div>
        <div class="b-nums"><div><b>8</b><span>站</span></div><div><b>2.1</b><span>公里</span></div><div><b>90</b><span>分钟</span></div><div><b>¥68</b><span>每人</span></div></div>
        <div class="b-strip">${['fe-night.jpg', 'gameplay/cover-9915101.jpg', 'home-bg.jpg'].map((f) => `<span style="background-image:url(${A(f)})"></span>`).join('')}</div>
        <div class="dd-group b-grp">${[['第 1 章', '外滩源 → 礼查饭店', '3 站'], ['第 2 章', '上海大厦 → 四行仓库', '3 站'], ['第 3 章', '乍浦路桥 → 苏河湾', '2 站']].map(([a, b, c]) => `<div class="dd-row"><span class="tt"><b>${a}</b><small>${b}</small></span><span class="vv">${c}</span><span class="ch">${I('chevr', 14)}</span></div>`).join('')}</div>
      </div>${nav({ left: gb('back', '返回'), right: gg([['share', '分享'], ['ellipsis', '更多']]), over: true })}${edge('bot tall')}<div class="dd-cta">${btnP('开始', 'wide')}</div>${edge('bot')}${tabbar(0)}${home()}`,
    hud: (t) => `${status()}${mapBox('b', t, 402, 874, fogSvg(402, 874, t, 0.82, HUDBOX) + routeSvg(402, 874, 'b', t, { box: HUDBOX }), '40% 50%')}
        ${nav({ left: gb('xmark', '关闭'), title: `<span class="dd-gcap"><b>外滩夜行计划</b><small>第 3 章</small></span>`, right: gb('ellipsis', '更多'), over: true })}
        <div class="dd-mapctl">${gg([['loc', '我的位置'], ['layers', '地图样式']])}</div>
        ${sheet(`<div class="b-hud"><div class="b-next"><span><small>下一站</small><b>邮政大楼</b></span><span class="d"><b>420</b><small>米</small></span></div>
          <div class="b-hudnums"><div><b>1:12:08</b><span>用时</span></div><div><b>1.42</b><span>公里</span></div><div><b>3/4</b><span>队伍</span></div></div>
          <div class="dd-btnrow">${btnG(I('pause', 18), 'sq')}${btnP(`${I('scan', 18)} 扫码到达`, 'grow')}</div></div>`, 300)}${home()}`,
    passport: (t) => `${status()}<div class="dd-body">
        <div class="b-pmap">${mapBox('b', t, 402, 360, fogSvg(402, 360, t, 0.7) + SET.map((s, i) => { const x = [0.16, 0.3, 0.44, 0.52, 0.7, 0.82, 0.62, 0.9, 0.24, 0.76, 0.58, 0.88][i] * 402; const y = [0.3, 0.42, 0.33, 0.5, 0.36, 0.48, 0.62, 0.66, 0.5, 0.78, 0.8, 0.28][i] * 360; return s[2] ? `<span class="b-lamp" style="left:${x}px;top:${y}px"></span>` : `<span class="b-lamp off" style="left:${x}px;top:${y}px"></span>`; }).join(''), '60% 60%')}<div class="b-hero-fade"></div>
          <div class="b-pt"><small>冬季·老城</small><div class="b-big sm">9<i>/12</i></div><span>老城已点亮 41% · 还剩 72 天</span></div></div>
        ${seg(['全部', '已盖', '未盖'], 0)}
        <div class="dd-group b-grp b-stamps">${SET.slice(0, 6).map((s, i) => `<div class="dd-row"><img class="pinx" src="${s[3] ? pinM(i) : pin(i)}" alt=""><span class="tt"><b>${s[1]}</b><small>${s[2]} · ${['第 2,318 位', '第 2,904 位', '第 1,207 位', '第 986 位', '第 642 位', '第 1,530 位'][i]}</small></span>${s[3] ? '<span class="vv gold">彩色版</span>' : ''}<span class="ch">${I('chevr', 14)}</span></div>`).join('')}</div>
      </div>${nav({ left: gb('back', '返回'), right: gb('share', '分享'), over: true })}${edge('bot')}${tabbar(1)}${home()}`,
    team: (t) => `${status()}<div class="dd-body">
        <div class="dd-lt-wrap"><div class="dd-lt">队伍状态</div><small class="dd-sub">外滩夜行计划 · 今晚 19:30 场</small></div>
        <div class="b-tmap">${mapBox('b', t, 370, 168, routeSvg(370, 168, 'b', t) + [[0.44, 0.52, 0], [0.6, 0.7, 1], [0.24, 0.27, 2], [0.7, 0.77, 3]].map(([x, y, i]) => `<img class="b-tav" src="${AV[i]}" style="left:${x * 370}px;top:${y * 168}px" alt="">`).join(''), '40% 50%')}</div>
        <div class="b-teams">${TEAMS.slice(0, 4).map(([n, k, tm, st, m]) => `<div class="b-tr"><div class="l"><b>${n}</b><span class="dd-dot" style="--c:${ST[st][1]}">${k ? `第 ${Math.min(k + 1, 8)} 站 · ${STOPS[Math.min(k, 7)][0]}` : '集合点'}</span><div class="b-ticks">${STOPS.map((s, i) => `<i class="${i < k ? 'on' : ''}"></i>`).join('')}</div></div><div class="r"><b>${tm}</b><small>${ST[st][0]}</small></div></div>`).join('')}</div>
      </div>${edge()}${nav({ left: gb('back', '返回'), right: gb('ellipsis', '更多') })}${edge('bot')}${tabbar(2)}${home()}`,
    settings: (t) => settings('b', t, `上海已点亮 23% · Lv.6`),
  };

  /* ================= C · 棋盘 City board ================= */
  const tileC = (n, c, lab, cls) => `<span class="c-tile${cls ? ' ' + cls : ''}" style="--c:var(--d-${c});--ct:var(--t-${c});--ci:var(--i-${c})"><b>${n}</b>${lab ? `<small>${lab}</small>` : ''}</span>`;
  const board = (t) => { // 8 stops as a snake of tiles, token on the next stop
    const cells = STOPS.map(([nm], i) => tileC(i + 1, DC[i], nm.slice(0, 4), i < NEXT ? 'done' : i === NEXT ? 'now' : ''));
    return `<div class="c-board"><div class="c-row">${cells.slice(0, 4).join('<i class="c-road"></i>')}</div><i class="c-turn"></i><div class="c-row rev">${cells.slice(4).join('<i class="c-road"></i>')}</div></div>`;
  };
  const C_SCREENS = {
    home: (t) => `${status()}<div class="dd-body">
        <div class="dd-lt-wrap"><small class="dd-kick">12月19日 星期六 · 上海</small><div class="dd-lt c-r">今天</div></div>
        <div class="c-play" role="button"><div class="h"><span><small>上海棋盘 · 9 个区</small><b>已走过 23%</b></span><span class="c-dice">${I('sparkles', 16)} 本周 +2 格</span></div>
          <div class="c-dist">${[['黄浦', 41, 'orange', 1], ['静安', 18, 'red'], ['虹口', 22, 'blue'], ['徐汇', 12, 'violet'], ['长宁', 6, 'teal'], ['普陀', 3, 'blue'], ['杨浦', 9, 'teal'], ['浦东', 4, 'violet'], ['闵行', 0, 'orange']].map(([n, v, c, me]) => `<span class="c-dt${v ? '' : ' off'}" style="--c:var(--d-${c});--ct:var(--t-${c});--ci:var(--i-${c})"><small>${n}</small><b class="c-r">${v}<i>%</i></b><span class="bar"><i style="width:${v}%"></i></span>${me ? `<img src="${AV[0]}" alt="">` : ''}</span>`).join('')}</div></div>
        <div class="dd-sec"><h3>选一盘</h3><span>全部</span></div>
        <div class="c-grid">${TOPICS.map(([n, s, img, p, d], i) => `<div class="c-tc" style="--c:var(--d-${['orange', 'teal', 'violet', 'red'][i]});--ct:var(--t-${['orange', 'teal', 'violet', 'red'][i]});--ci:var(--i-${['orange', 'teal', 'violet', 'red'][i]})"><span class="im" style="background-image:url(${A(img)})"><i>${p}</i></span><b>${n}</b><small>${d}</small></div>`).join('')}</div>
      </div>${edge()}${nav({ left: gtext(`上海 ${I('chevd', 12)}`), right: gb('bell', '通知') })}${edge('bot')}${accessory(A('fe-night.jpg'), '第 5 格 · 420 m', '外滩夜行计划')}${tabbar(0)}${home()}`,
    topic: (t) => `${status(true)}<div class="dd-body grouped-c">
        <div class="c-thero" style="--c:var(--d-blue);--ct:var(--t-blue)"><span class="im" style="background-image:url(${A('fe-night.jpg')})"></span><div class="c-tok">${avs([0, 1, 2], 3)}<i class="add">+</i></div></div>
        <div class="c-thead"><small>城市定向 · 外滩夜行俱乐部</small><h1 class="c-r">外滩夜行计划</h1></div>
        <div class="c-pills"><span><b>8</b> 格</span><span><b>2.1</b> 公里</span><span><b>90</b> 分钟</span><span><b>¥68</b></span></div>
        <div class="dd-sec"><h3>棋盘</h3><span>第 1 – 8 格</span></div>
        <div class="c-play flat">${board(t).replace(/ (done|now)"/g, ' pre"')}</div>
        <div class="dd-sec"><h3>队伍</h3><span>3 / 4</span></div>
        <div class="c-team">${[0, 1, 2].map((i) => `<span class="tok" style="--c:var(--d-${['orange', 'blue', 'teal'][i]})"><img src="${AV[i]}" alt=""><small>${['我', '林夕', '阿哲'][i]}</small></span>`).join('')}<span class="tok empty"><i>+</i><small>邀请</small></span></div>
      </div>${nav({ left: gb('back', '返回'), right: gg([['share', '分享'], ['ellipsis', '更多']]), over: true })}${edge('bot tall')}<div class="dd-cta">${btnP('开始 · ¥68', 'wide')}</div>${edge('bot')}${tabbar(0)}${home()}`,
    hud: (t) => `${status()}${mapBox('c', t, 402, 874, routeSvg(402, 874, 'c', t, { tile: 32, box: HUDBOX }), '40% 50%')}<div class="c-veil"></div>
        ${nav({ left: gb('xmark', '关闭'), title: `<span class="dd-gcap"><b>外滩夜行计划</b><small>第 3 章</small></span>`, right: gb('ellipsis', '更多'), over: true })}
        <div class="dd-mapctl">${gg([['loc', '我的位置'], ['layers', '地图样式']])}</div>
        ${sheet(`<div class="c-hud"><div class="h">${tileC(5, 'teal', '', 'big now')}<span><small>下一格 · 还有 4 格</small><b class="c-r">邮政大楼</b><em>420 米 · 约 6 分钟</em></span></div>
          <div class="c-hudnums"><div><b>1:12</b><span>用时</span></div><div><b>1.4</b><span>公里</span></div><div><b>3/4</b><span>队友在附近</span></div></div>
          <div class="dd-btnrow">${btnG(`${I('bulb', 18)} 线索`)}${btnP(`${I('scan', 18)} 扫码到达`, 'grow')}</div></div>`, 304)}${home()}`,
    passport: (t) => `${status()}<div class="dd-body">
        <div class="c-ph"><div class="c-ring"><svg viewBox="0 0 120 120"><circle cx="60" cy="60" r="50" fill="none" stroke="var(--tile-off)" stroke-width="14"/><circle cx="60" cy="60" r="50" fill="none" stroke="var(--d-orange)" stroke-width="14" stroke-linecap="round" stroke-dasharray="${(2 * Math.PI * 50 * 0.75).toFixed(1)} 400" transform="rotate(-90 60 60)"/></svg><b class="c-r">9<small>/12</small></b></div>
          <div><small>冬季·老城</small><h1 class="c-r">再盖 3 枚</h1><p>还剩 72 天 · 集齐得编号徽章</p></div></div>
        ${seg(['全部', '已盖', '未盖'], 0)}
        <div class="c-pgrid">${SET.slice(0, 11).map((s, i) => `<div class="c-pt${s[2] ? '' : ' off'}" style="--pc:${s[4] || 'var(--d-' + ['red', 'orange', 'blue', 'violet', 'teal'][i % 5] + ')'}"><img src="${s[2] ? (s[3] ? pinM(i) : pin(i)) : pin(i, true)}" alt=""><b>${s[1]}</b></div>`).join('')}<div class="c-pt hid"><span class="q c-r">?</span><b>隐藏款</b></div></div>
        <div class="c-reward"><img src="${A('badges/reward-white.webp')}" alt=""><span><b>集齐 12 格</b><small>限量 500 枚编号徽章 · 还差 3 枚</small></span><span class="ch">${I('chevr', 14)}</span></div>
      </div>${edge()}${nav({ left: gb('back', '返回'), right: gb('share', '分享') })}${edge('bot')}${tabbar(1)}${home()}`,
    team: (t) => `${status()}<div class="dd-body">
        <div class="dd-lt-wrap"><div class="dd-lt c-r">队伍状态</div><small class="dd-sub">外滩夜行计划 · 今晚 19:30 场</small></div>
        <div class="c-lead">${TEAMS.slice(0, 5).map(([n, k, tm, st, m], r) => { const c = ['orange', 'blue', 'teal', 'violet', 'red'][r]; return `<div class="c-tr" style="--c:var(--d-${c});--ct:var(--t-${c});--ci:var(--i-${c})"><div class="h"><span class="rk c-r">${r + 1}</span><b>${n}</b><span class="dd-dot" style="--c:${ST[st][1]}">${ST[st][0]}</span><em class="c-r">${tm}</em></div><div class="trk">${STOPS.map((s, i) => `<i class="${i < k ? 'on' : ''}${i === Math.min(k, 7) && st !== 'done' ? ' here' : ''}">${i === Math.min(k, 7) && st !== 'done' ? `<img src="${AV[m[0]]}" alt="">` : ''}</i>`).join('')}</div></div>`; }).join('')}</div>
      </div>${edge()}${nav({ left: gb('back', '返回'), right: gb('ellipsis', '更多') })}${edge('bot')}${tabbar(2)}${home()}`,
    settings: (t) => settings('c', t, `第 5 格 · 外滩夜行计划 · Lv.6`),
  };

  const DIRS = {
    a: { k: 'A', name: '朱印', en: 'Cinnabar passport', screens: A_SCREENS,
      thesis: '城市是一本护照：走到一处，盖下一枚印。', thesisEn: 'The city is a passport: every place you reach leaves a seal.',
      sig: '朱砂方印 — 每一次进度（到站、盖章、入队、完赛）都落成一枚印；封面像邮票，有齿孔。', sigEn: 'The cinnabar seal: every bit of progress (stop, stamp, team, finish) lands as a seal; covers are perforated like postage stamps.',
      refs: 'Tide Guide 的温度和排版 · Moonlitt 的仪式感 · Gentler Streak 的柔和', type: '时刻用宋体（思源宋体 Black，Font.custom relativeTo: .largeTitle）；其余 PingFang / SF 文字样式' },
    b: { k: 'B', name: '灯火', en: 'Lit city', screens: B_SCREENS,
      thesis: '城市是夜里的一张棋盘：你走过的街会亮起来。', thesisEn: 'The city is a board at night: the streets you walk light up.',
      sig: '点亮的地图 — 迷雾里只有走过的街在发光；首页的主角是「已点亮 23%」。', sigEn: 'The lit map: in the fog only the streets you walked glow; the home hero is "23% lit".',
      refs: 'Nike Run Club 的大数字 · Strava 的地图 + 数据 · Flighty 的实时感', type: '数字用 SF Pro Compressed Bold（.fontWidth(.compressed)）；文字 PingFang / SF' },
    c: { k: 'C', name: '棋盘', en: 'City board', screens: C_SCREENS,
      thesis: '城市是一盘棋：每一站是一格，每支队伍是一枚棋子。', thesisEn: 'The city is a board game: every stop is a square, every team a piece.',
      sig: '格子路 — 每局都是一条彩色格子路，队伍是在格子间跳动的棋子；每个城区一种颜色。', sigEn: 'The board track: each game is a path of coloured squares and teams are pieces hopping along it; one colour per district.',
      refs: 'Gentler Streak 的友好 · Telegram 的贴纸感 · Crouton 的色块', type: '标题和数字用 SF Pro Rounded（.fontDesign(.rounded)）；不加第三方字体' },
  };
  const SCREENS = [['home', '首页', 'Home'], ['topic', '主题详情', 'Topic detail'], ['hud', '游玩 HUD', 'Play HUD'], ['passport', '护照', 'Passport'], ['team', '队伍状态', 'Team status'], ['settings', '设置', 'Settings']];
  const device = (d, s, t) => `<div class="dd-dev dd-${d} dd-${t}" data-dd="${d}-${s}-${t}" lang="zh-Hans">${DIRS[d].screens[s](t)}</div>`;
  const mini = (d, s, t, scale) => `<div class="dd-mini" style="width:${402 * scale}px;height:${874 * scale}px" role="button"${at({ state: `${d}-${s}-${t}` })} aria-label="${DIRS[d].name} · ${s} · ${t}"><div style="transform:scale(${scale});transform-origin:0 0">${device(d, s, t)}</div></div>`;

  /* ---------------- tokens for the spec view (mirrors handoff/DESIGN-DIRECTION-1219.md) ---------------- */
  const TOK = {
    a: [['Paper', '#F5F0E6', '#15110D', '内容底'], ['Card', '#FFFDF8', '#231D17', '卡片'], ['Ink', '#1F1A15', '#F2EBDF', '正文 15.2 / 15.9'], ['Ink 2', '#6A5F53', '#B3A797', '次要 5.5 / 8.0'], ['Cinnabar', '#B3202C', '#FF6F61', '印 · 强调 5.9 / 6.9'], ['Jade', '#1F6E5A', '#5FC2A4', '商家 5.4 / 8.7'], ['Gold', '#7A5E0E', '#D9B54A', '彩色版 6.0 / 9.5']],
    b: [['Night', '#F4F5F7', '#07090F', '内容底'], ['Card', '#FFFFFF', '#121722', '卡片'], ['Ink', '#0E1320', '#F4F6FA', '正文 17.0 / 18.4'], ['Ink 2', '#5B6475', '#9AA3B2', '次要 5.5 / 7.8'], ['Lamp', '#9A5200', '#FFB224', '点亮 · 强调 5.4 / 11.0'], ['Lamp fill', '#FFB224', '#FFB224', '路线 · 非文字'], ['Fog', '#F4F5F7', '#07090F', '迷雾 78%']],
    c: [['Ground', '#F2F2F7', '#000000', '系统分组底'], ['Card', '#FFFFFF', '#1C1C1E', '系统卡片'], ['Orange', '#C2500A', '#FF8A3D', '格 4.7 · 字 6.8 / 6.4'], ['Red', '#D13438', '#FF6369', '格 4.9 · 字 6.7 / 5.6'], ['Violet', '#7C3FB5', '#B98AF0', '格 6.5 · 字 8.2 / 6.1'], ['Blue', '#1E5BEA', '#6B9BFF', '格 5.6 · 字 7.2 / 5.9'], ['Teal', '#0D8577', '#3FD1BE', '格 4.5 · 字 6.6 / 7.7']],
  };
  const MOTION = {
    a: [['盖到印章', '印从 1.6 倍落下（spring response 0.32, damping 0.62），落定 .impact(.heavy)，朱砂从边缘渗开 240 ms'], ['完赛', '八枚站印依次盖下（间隔 60 ms），最后一枚日期印 .success'], ['迷雾散开', '水墨晕开：遮罩半径从路线向外 600 ms，无循环'], ['入队', '四枚成员小印合成一枚队印（matchedGeometry 内容层）']],
    b: [['盖到印章', '徽章从地图上的灯点放大成卡片（zoom transition），灯点亮起 .impact(.medium)'], ['完赛', '路线沿走过的顺序点亮 900 ms，数字 count-up（.numericText）'], ['迷雾散开', '迷雾遮罩随步行实时退开；到站时一圈光晕 400 ms'], ['入队', '新队员的光点在地图上飞入队伍位置，.success']],
    c: [['盖到印章', '格子翻面（rotation3D 180°，spring 0.4/0.7）露出徽章，.impact(.rigid)'], ['完赛', '棋子沿整条格子路跳一圈（每格 90 ms），终点格放礼花（内容层，Reduce Motion 关）'], ['迷雾散开', '格子一块块从灰变彩（间隔 40 ms）'], ['入队', '新棋子落到空位，轻弹一次 .selection']],
  };

  function overview(theme) {
    const cols = ['a', 'b', 'c'];
    const head = `<div class="ddo-head"><p>${T('同一套 iOS 26 系统框架（导航栏、浮动标签栏 + 搜索、弹层、分组列表、玻璃只在控件上），三种内容方向。点任一屏看大图。', 'One iOS 26 system frame (nav bar, floating tab bar + search, sheets, inset-grouped lists, glass on controls only), three content directions. Tap any screen for full size.')}</p>
      <div class="ddo-theme">${[['light', T('浅色', 'Light')], ['dark', T('深色', 'Dark')]].map(([k, l]) => `<button class="${theme === k ? 'sel' : ''}" data-ddtheme="${k}">${l}</button>`).join('')}</div></div>`;
    const dhead = `<div class="ddo-cols">${cols.map((d) => `<button class="ddo-dh${d === 'a' ? ' rec' : ''}"${at({ state: d })}><b>${DIRS[d].k} · ${DIRS[d].name}</b><small>${T(DIRS[d].thesis, DIRS[d].thesisEn)}</small>${d === 'a' ? `<i>${T('推荐', 'Recommended')}</i>` : ''}</button>`).join('')}</div>`;
    const rows = SCREENS.map(([s, zh, e]) => `<div class="ddo-sl">${T(zh, e)}</div><div class="ddo-cols">${cols.map((d) => mini(d, s, theme, 0.285)).join('')}</div>`).join('');
    const rec = `<div class="ddo-rec"><small>${T('推荐', 'Recommendation')}</small><h3>A · 朱印</h3>
      <p>${T('朱印是只有城瘾能做的：负责人的珐琅徽章、季节印章、城市护照已经在产品里，印把四个时刻（盖章、完赛、迷雾、入队）连成一种语言。它在浅色和深色里都成立，红色只落在印上，系统框架保持干净。', 'Only 城瘾 can own the seal: the owner\'s enamel pins, seasonal stamp books and the city passport already exist, and the seal ties the four moments (stamp, finish, fog, team) into one language. It holds in light and dark, red lands only on seals, and the system frame stays clean.')}</p>
      <p>${T('B 借一样：HUD 和漫游地图用「点亮的迷雾」做地图层（A 的印落在 B 的灯上）。C 的格子留给大富翁玩法，不做全局语言。', 'Borrow one thing from B: the lit fog as the map layer on the HUD and roam map (A\'s seals sit on B\'s lights). Keep C\'s squares for the Monopoly game only, not as the app-wide language.')}</p>
      <div class="ddo-links">${['a', 'b', 'c'].map((d) => `<button${at({ state: d })}>${DIRS[d].k} · ${T('规格', 'Spec')} ›</button>`).join('')}</div></div>`;
    return `<div class="ddo">${head}${dhead}${rows}${rec}<div style="height:60px"></div></div>`;
  }
  function spec(d, theme) {
    const D = DIRS[d];
    const sw = TOK[d].map(([n, l, k, u]) => `<div class="dds-sw"><span class="c"><i style="background:${l}"></i><i style="background:${k}"></i></span><b>${n}</b><small>${l} · ${k}</small><em>${u}</em></div>`).join('');
    const mo = MOTION[d].map(([n, m]) => `<div class="dds-mo"><b>${n}</b><p>${m}</p></div>`).join('');
    const shots = SCREENS.map(([s, zh, e]) => `<div class="ddo-sl">${T(zh, e)}</div><div class="ddo-pair">${mini(d, s, 'light', 0.43)}${mini(d, s, 'dark', 0.43)}</div>`).join('');
    return `<div class="ddo dds dd-${d}"><div class="dds-h"><small>${T('方向', 'Direction')} ${D.k}</small><h2>${D.name} · ${D.en}</h2><p class="th">${T(D.thesis, D.thesisEn)}</p></div>
      <div class="dds-box"><small>${T('标志元素', 'Signature element')}</small><p>${T(D.sig, D.sigEn)}</p></div>
      <div class="dds-box"><small>${T('参考', 'References')}</small><p>${D.refs}</p></div>
      <div class="dds-box"><small>${T('字体', 'Type')}</small><p>${D.type}</p><div class="dds-type dd-dev dd-${d} dd-dark">${d === 'a' ? `<span class="dd-serif" style="font-size:34px">冬季·老城</span>` : d === 'b' ? `<span class="b-big" style="font-size:64px;line-height:1">23<i>%</i></span>` : `<span class="c-r" style="font:800 34px var(--round)">9/12 再盖 3 枚</span>`}</div></div>
      <div class="dds-box"><small>${T('颜色（浅 · 深，对比度）', 'Colour (light · dark, contrast)')}</small><div class="dds-sws">${sw}</div></div>
      <div class="dds-box"><small>${T('四个时刻', 'Four moments')}</small>${mo}</div>
      ${shots}<div style="height:60px"></div></div>`;
  }

  const STATES = ['normal', 'a', 'b', 'c'];
  ['a', 'b', 'c'].forEach((d) => SCREENS.forEach(([s]) => ['light', 'dark'].forEach((t) => STATES.push(`${d}-${s}-${t}`))));
  Object.assign(P.stateNames = P.stateNames || {}, { a: 'A · 朱印', b: 'B · 灯火', c: 'C · 棋盘' });
  ['a', 'b', 'c'].forEach((d) => SCREENS.forEach(([s, zh]) => ['light', 'dark'].forEach((t) => { P.stateNames[`${d}-${s}-${t}`] = `${DIRS[d].k} ${zh} · ${t === 'light' ? '浅' : '深'}`; })));

  let ovTheme = 'light';
  P.page({
    id: 'design-direction',
    title: '设计方向',
    area: '设计方向 · 12-19',
    route: null,
    states: STATES,
    large: false,
    nav: (ctx) => (/^[abc]-/.test(ctx.state) ? false : { title: ctx.state === 'normal' ? T('设计方向', 'Design direction') : `${DIRS[ctx.state].k} · ${DIRS[ctx.state].name}` }),
    render: ({ state }) => {
      const m = state.match(/^([abc])-(\w+)-(light|dark)$/);
      if (m) return `<div class="dd-full">${device(m[1], m[2], m[3])}</div>`;
      if (DIRS[state]) return `<div class="lt">${DIRS[state].k} · ${DIRS[state].name}</div>${spec(state, ovTheme)}`;
      return `<div class="lt">${T('设计方向', 'Design direction')}</div>${overview(ovTheme)}`;
    },
    bind: (root) => {
      root.querySelectorAll('[data-ddtheme]').forEach((b) => b.addEventListener('click', () => { ovTheme = b.dataset.ddtheme; P.nav.setState('normal'); }));
    },
  });

  /* ---------------- styles ---------------- */
  const css = `
@font-face{font-family:"DD Serif";src:url(assets/design-direction/dd-serif.woff2) format("woff2");font-weight:900;font-display:block}
@font-face{font-family:"DD Compressed";src:url(assets/design-direction/dd-comp.woff2) format("woff2");font-weight:700;font-display:block}
@font-face{font-family:"DD Rounded";src:url(assets/design-direction/dd-round.woff2) format("woff2");font-weight:200 1000;font-display:block}
.phone:has(> .stack > .screen:last-child .dd-full) > .status{display:none}
.phone:has(> .stack > .screen:last-child .dd-full) > #rv-banner,.phone:has(> .stack > .screen:last-child .dd-full) > .island{display:none}
.screen:has(.dd-full){background:#000;overflow:hidden}
.dd-full{position:absolute;inset:0}
.dd-dev{--sys:-apple-system,"SF Pro Text","PingFang SC","Inter","WenQuanYi Zen Hei",sans-serif;--disp:-apple-system,"SF Pro Display","PingFang SC","Inter Display","Inter","WenQuanYi Zen Hei",sans-serif;--serif:"DD Serif","Songti SC","Noto Serif SC",serif;--comp:"SF Pro Compressed","DD Compressed","Inter Display",sans-serif;--round:"SF Pro Rounded",ui-rounded,"DD Rounded","PingFang SC","WenQuanYi Zen Hei",sans-serif;
  position:relative;width:402px;height:874px;overflow:hidden;background:var(--bg);color:var(--ink);font:400 17px/1.3 var(--sys);text-align:left;-webkit-font-smoothing:antialiased;isolation:isolate}
.dd-dev *{box-sizing:border-box}
.dd-dev b{font-weight:600}
/* system palettes */
.dd-light{--label:#000;--label2:rgba(60,60,67,.6);--label3:rgba(60,60,67,.3);--gbg:#F2F2F7;--gbg2:#FFFFFF;--sep:rgba(60,60,67,.2);--fill:rgba(120,120,128,.16);--glass:rgba(255,255,255,.58);--glass-edge:rgba(255,255,255,.95);--glass-sh:0 8px 24px rgba(0,0,0,.10),0 0 0 .5px rgba(0,0,0,.06);--ok:#248A3D;--warn:#C93400;--onp:#fff;--pbg:#000;--sheet:rgba(250,250,252,.82)}
.dd-dark{--label:#fff;--label2:rgba(235,235,245,.6);--label3:rgba(235,235,245,.3);--gbg:#000;--gbg2:#1C1C1E;--sep:rgba(84,84,88,.6);--fill:rgba(120,120,128,.32);--glass:rgba(44,44,48,.55);--glass-edge:rgba(255,255,255,.18);--glass-sh:0 8px 24px rgba(0,0,0,.35),0 0 0 .5px rgba(255,255,255,.06);--ok:#30D158;--warn:#FF9F0A;--onp:#000;--pbg:#fff;--sheet:rgba(30,30,32,.8)}
/* A · 朱印 */
.dd-a.dd-light{--bg:#F5F0E6;--paper:#F5F0E6;--card:#FFFDF8;--ink:#1F1A15;--ink2:#6A5F53;--ink3:#9A8F82;--accent:#B3202C;--seal:#B3202C;--on-seal:#FFF7EE;--line:rgba(31,26,21,.12);--tint:#B3202C}
.dd-a.dd-dark{--bg:#15110D;--paper:#15110D;--card:#231D17;--ink:#F2EBDF;--ink2:#B3A797;--ink3:#7E7366;--accent:#FF6F61;--seal:#B8281F;--on-seal:#FFF3EA;--line:rgba(242,235,223,.12);--tint:#FF6F61}
/* B · 灯火 */
.dd-b.dd-light{--bg:#F4F5F7;--card:#FFFFFF;--ink:#0E1320;--ink2:#5B6475;--ink3:#8A93A3;--accent:#9A5200;--lamp:#F59E0B;--fog:#F4F5F7;--line:rgba(14,19,32,.1);--tint:#9A5200}
.dd-b.dd-dark{--bg:#07090F;--card:#121722;--ink:#F4F6FA;--ink2:#9AA3B2;--ink3:#667085;--accent:#FFB224;--lamp:#FFB224;--fog:#07090F;--line:rgba(244,246,250,.1);--tint:#FFB224}
/* C · 棋盘 */
.dd-c.dd-light{--bg:#F2F2F7;--card:#FFFFFF;--ink:#000;--ink2:rgba(60,60,67,.62);--ink3:rgba(60,60,67,.35);--tint:#000;--road:#FFFFFF;--road-edge:rgba(0,0,0,.14);--tile-off:#E3E3E8;--tile-shadow:rgba(0,0,0,.14);
  --d-orange:#C2500A;--d-red:#D13438;--d-violet:#7C3FB5;--d-blue:#1E5BEA;--d-teal:#0D8577;--t-orange:#FFE8D9;--t-red:#FFE3E4;--t-violet:#F0E6FB;--t-blue:#E3ECFF;--t-teal:#D8F3EF;--i-orange:#8A3600;--i-red:#9C1C22;--i-violet:#5B2690;--i-blue:#1342B5;--i-teal:#075E54}
.dd-c.dd-dark{--bg:#000;--card:#1C1C1E;--ink:#fff;--ink2:rgba(235,235,245,.62);--ink3:rgba(235,235,245,.32);--tint:#fff;--road:#2C2C2E;--road-edge:rgba(0,0,0,.5);--tile-off:#2C2C2E;--tile-shadow:rgba(0,0,0,.55);
  --d-orange:#C2500A;--d-red:#D13438;--d-violet:#7C3FB5;--d-blue:#1E5BEA;--d-teal:#0D8577;--t-orange:#3A2010;--t-red:#3B1517;--t-violet:#2A1A3C;--t-blue:#14213F;--t-teal:#0C2E2A;--i-orange:#FF8A3D;--i-red:#FF6369;--i-violet:#B98AF0;--i-blue:#6B9BFF;--i-teal:#3FD1BE}
/* status bar, island, home indicator */
.dd-sb{position:absolute;inset:0 0 auto;height:54px;display:flex;align-items:center;justify-content:space-between;padding:4px 34px 0 50px;font:600 17px var(--disp);color:var(--label);z-index:60;pointer-events:none}
.dd-sb .r{display:flex;gap:6px;align-items:center}
.dd-sb.on-dark{color:#fff}
.dd-island{position:absolute;top:11px;left:50%;transform:translateX(-50%);width:124px;height:36px;border-radius:22px;background:#000;z-index:61}
.dd-hi{position:absolute;left:50%;bottom:8px;transform:translateX(-50%);width:140px;height:5px;border-radius:3px;background:var(--label);z-index:70;opacity:.9}
/* glass controls (functional layer only) */
.dd-gb,.dd-gg,.dd-gt,.dd-tabcap,.dd-tsearch,.dd-acc,.dd-bg{background:var(--glass);-webkit-backdrop-filter:blur(14px) saturate(180%);backdrop-filter:blur(14px) saturate(180%);box-shadow:var(--glass-sh),inset 0 0 0 .5px var(--glass-edge),inset 0 1px 0 var(--glass-edge)}
.dd-gb{width:44px;height:44px;border-radius:22px;display:inline-flex;align-items:center;justify-content:center;color:var(--label)}
.dd-gg{height:44px;border-radius:22px;display:inline-flex;align-items:center;padding:0 4px;color:var(--label)}
.dd-gg>span{width:40px;height:44px;display:inline-flex;align-items:center;justify-content:center}
.dd-gt{height:44px;border-radius:22px;display:inline-flex;align-items:center;gap:4px;padding:0 16px;font:600 17px var(--sys);color:var(--label)}
.dd-nav{position:absolute;top:54px;left:0;right:0;height:52px;display:flex;align-items:center;justify-content:space-between;padding:0 16px;z-index:40}
.dd-nav .l,.dd-nav .r{display:flex;gap:8px;align-items:center;min-width:44px}
.dd-nav .t{position:absolute;left:50%;transform:translateX(-50%);font:600 17px var(--sys);color:var(--label)}
.dd-gcap{display:inline-flex;flex-direction:column;align-items:center;padding:4px 16px;border-radius:20px;background:var(--glass);-webkit-backdrop-filter:blur(14px) saturate(180%);backdrop-filter:blur(14px) saturate(180%);box-shadow:var(--glass-sh),inset 0 0 0 .5px var(--glass-edge)}
.dd-gcap b{font:600 15px var(--sys);line-height:1.2}.dd-gcap small{font:400 12px var(--sys);color:var(--label2)}
.dd-edge{position:absolute;top:0;left:0;right:0;height:118px;z-index:30;pointer-events:none;background:linear-gradient(var(--bg) 40%,transparent);opacity:.92}
.dd-edge.bot{top:auto;bottom:0;height:150px;z-index:44;background:linear-gradient(transparent,var(--bg) 70%);opacity:.94}
.dd-edge.bot.tall{height:250px;z-index:44;background:linear-gradient(transparent,var(--bg) 45%)}
.grouped~.dd-edge.bot{background:linear-gradient(transparent,var(--gbg) 70%)}
.dd-edge.solid{background:linear-gradient(var(--gbg) 45%,transparent)}
/* tab bar (iOS 26 floating) + search tab + bottom accessory */
.dd-tabs{position:absolute;left:16px;right:16px;bottom:24px;height:62px;display:flex;gap:10px;z-index:50}
.dd-tabcap{flex:1;border-radius:31px;display:flex;align-items:center;padding:4px}
.dd-ti{flex:1;height:54px;border-radius:27px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:1px;color:var(--label)}
.dd-ti b{font:500 10px var(--sys);letter-spacing:.1px}
.dd-ti img{width:26px;height:26px;border-radius:13px;object-fit:cover}
.dd-ti.sel{background:var(--fill);color:var(--tint)}
.dd-ti.sel img{box-shadow:0 0 0 2px var(--tint)}
.dd-tsearch{width:62px;height:62px;border-radius:31px;display:flex;align-items:center;justify-content:center;color:var(--label)}
.dd-acc{position:absolute;left:16px;right:16px;bottom:96px;height:52px;border-radius:26px;display:flex;align-items:center;gap:10px;padding:0 6px 0 8px;z-index:50}
.dd-acc .art{width:36px;height:36px;border-radius:10px;background:center/cover}
.dd-acc .tx{flex:1;display:flex;flex-direction:column;line-height:1.2}.dd-acc small{font:400 12px var(--sys);color:var(--label2)}.dd-acc b{font:600 15px var(--sys);color:var(--label)}
.dd-accb{width:40px;height:40px;display:flex;align-items:center;justify-content:center;color:var(--label)}
/* buttons */
.dd-bp{height:50px;border-radius:25px;display:inline-flex;align-items:center;justify-content:center;gap:6px;padding:0 22px;background:var(--pbg);color:var(--onp);font:600 17px var(--sys);box-shadow:0 6px 18px rgba(0,0,0,.18)}
.dd-bp.wide{width:100%}.dd-bp.grow{flex:1}
.dd-bg{height:50px;border-radius:25px;display:inline-flex;align-items:center;justify-content:center;gap:6px;padding:0 18px;color:var(--label);font:600 17px var(--sys)}
.dd-bg.sq{width:50px;padding:0}
.dd-cta{position:absolute;left:20px;right:20px;bottom:100px;z-index:45}
.dd-btnrow{display:flex;gap:10px;margin-top:16px}
/* sheet (iOS 26 partial-height: inset, glass, grabber) */
.dd-sheet{position:absolute;left:8px;right:8px;bottom:8px;border-radius:38px;background:var(--sheet);-webkit-backdrop-filter:blur(24px) saturate(180%);backdrop-filter:blur(24px) saturate(180%);box-shadow:0 -4px 30px rgba(0,0,0,.18),inset 0 0 0 .5px var(--glass-edge);padding:22px 20px 30px;z-index:45;color:var(--label)}
.dd-grab{position:absolute;top:7px;left:50%;transform:translateX(-50%);width:36px;height:5px;border-radius:3px;background:var(--label3)}
.dd-mapctl{position:absolute;right:16px;top:300px;z-index:40}
.dd-mapctl .dd-gg{flex-direction:column;height:auto;width:44px;padding:4px 0}
.dd-mapctl .dd-gg>span{height:40px}
/* content */
.dd-body{position:absolute;inset:0;overflow:hidden;padding-top:54px}
.dd-body.grouped{background:var(--gbg)}
.dd-lt-wrap{padding:52px 20px 10px}
.dd-lt{font:700 34px/1.12 var(--disp);color:var(--ink);letter-spacing:.2px}
.dd-kick{display:block;font:600 13px var(--sys);color:var(--ink2);margin-bottom:2px;letter-spacing:.2px}
.dd-sub{display:block;font:400 15px var(--sys);color:var(--ink2);margin-top:2px}
.dd-sec{display:flex;align-items:baseline;justify-content:space-between;margin:26px 20px 12px}
.dd-sec h3{margin:0;font:700 22px var(--disp);color:var(--ink)}.dd-sec span{font:400 15px var(--sys);color:var(--ink2)}
.dd-dot{display:inline-flex;align-items:center;gap:6px;font:500 13px var(--sys);color:var(--ink2)}
.dd-dot::before{content:"";width:7px;height:7px;border-radius:4px;background:var(--c)}
.dd-avs{display:inline-flex}.dd-avs img,.dd-avs .add{width:28px;height:28px;border-radius:14px;object-fit:cover;box-shadow:0 0 0 2px var(--card,var(--bg));margin-left:-8px;background:#ddd}.dd-avs>:first-child{margin-left:0}
.dd-avs .add{display:inline-flex;align-items:center;justify-content:center;font:600 16px var(--sys);font-style:normal;color:var(--ink2);background:var(--fill)}
.dd-card{margin:0 20px;padding:14px 16px;border-radius:20px;background:var(--card)}
.dd-card.row{display:flex;align-items:center;gap:12px}.dd-card .tx{flex:1;display:flex;flex-direction:column}.dd-card .tx b{font:600 17px var(--sys)}.dd-card .tx small{font:400 15px var(--sys);color:var(--ink2)}
.dd-card .ch,.dd-row .ch{color:var(--label3);display:flex}
.dd-stats3{display:grid;grid-template-columns:repeat(3,1fr);margin:18px 20px 0;gap:8px}
.dd-stats3>div{display:flex;flex-direction:column}.dd-stats3 b{font:700 28px/1.1 var(--disp);font-variant-numeric:tabular-nums;color:var(--ink)}.dd-stats3 span{font:400 13px var(--sys);color:var(--ink2);margin-top:2px}
.dd-stats3.in{margin:16px 0 0}.dd-stats3.in b{font-size:22px}
.dd-stats3.big b{font-size:40px}
.dd-seg{display:flex;margin:18px 20px 0;padding:2px;border-radius:9px;background:var(--fill)}
.dd-seg span{flex:1;text-align:center;font:500 13px/28px var(--sys);color:var(--label);border-radius:7px}
.dd-seg span.sel{background:var(--gbg2);box-shadow:0 2px 6px rgba(0,0,0,.12);font-weight:600}
.dd-dark .dd-seg span.sel{background:#636366}
/* inset grouped list */
.dd-group{margin:0 16px 22px;border-radius:26px;background:var(--gbg2);overflow:hidden}
.dd-row{display:flex;align-items:center;gap:12px;min-height:52px;padding:8px 16px;position:relative;color:var(--label)}
.dd-row+.dd-row::before{content:"";position:absolute;top:0;right:0;left:58px;height:.5px;background:var(--sep)}
.dd-row .tt{flex:1;font:400 17px var(--sys);display:flex;flex-direction:column}.dd-row .tt small{font:400 13px var(--sys);color:var(--label2)}
.dd-row .vv{font:400 17px var(--sys);color:var(--label2)}
.dd-row.center{justify-content:center}.dd-row .dz{color:#FF3B30;text-align:center;flex:0 1 auto}
.dd-dark .dd-row .dz{color:#FF453A}
.dd-row.prof{min-height:76px}.dd-row.prof .av{width:56px;height:56px;border-radius:28px;object-fit:cover}.dd-row.prof b{font:600 20px var(--sys)}
.dd-row.prof+.dd-row::before{left:84px}
.dd-ic{width:30px;height:30px;border-radius:8px;display:flex;align-items:center;justify-content:center;color:#fff;flex:0 0 auto}
.dd-tg{width:51px;height:31px;border-radius:16px;background:var(--fill);position:relative}.dd-tg i{position:absolute;top:2px;left:2px;width:27px;height:27px;border-radius:14px;background:#fff;box-shadow:0 2px 4px rgba(0,0,0,.2)}
.dd-tg.on{background:#34C759}.dd-tg.on i{left:22px}
.dd-map{position:absolute;left:0;top:0;background-size:cover;overflow:hidden}
.dd-route,.dd-fog{position:absolute;left:0;top:0}
.dd-serif,.svgserif{font-family:var(--serif);font-weight:900}
.svground{font-family:var(--round);font-weight:800}
@keyframes ddpulse{0%{opacity:.9;transform:scale(.9)}100%{opacity:0;transform:scale(1.5)}}
.dd-pulse{transform-box:fill-box;transform-origin:center;animation:ddpulse 1.8s var(--ease,ease-out) 3}
@keyframes ddhop{0%,100%{transform:translateY(0)}40%{transform:translateY(-6px)}}

/* ===== A ===== */
.a-seal{width:var(--z);height:var(--z);border-radius:calc(var(--z) * .12);background:var(--seal);color:var(--on-seal);display:inline-flex;align-items:center;justify-content:center;transform:rotate(var(--r));position:relative;flex:0 0 auto}
.a-seal::after{content:"";position:absolute;inset:calc(var(--z) * .08);border:1px solid currentColor;border-radius:2px;opacity:.55}
.a-seal i{font:900 calc(var(--z) * .56)/1 var(--serif);font-style:normal}
.a-seal.off{background:transparent;color:var(--ink3);box-shadow:inset 0 0 0 1.2px var(--ink3)}
.a-seal.off::after{border-style:dashed;opacity:.35}
.a-stamp{display:block;padding:7px;background:var(--card);position:relative;filter:drop-shadow(0 2px 3px rgba(0,0,0,.12));
  -webkit-mask:radial-gradient(circle 3.6px at center,transparent 96%,#000) -5px -5px/10px 10px,linear-gradient(#000 0 0) center/calc(100% - 10px) calc(100% - 10px) no-repeat;mask:radial-gradient(circle 3.6px at center,transparent 96%,#000) -5px -5px/10px 10px,linear-gradient(#000 0 0) center/calc(100% - 10px) calc(100% - 10px) no-repeat}
.a-stamp .ph{display:block;width:100%;height:100%;background:center/cover}
.a-pass{margin:12px 20px 0;padding:16px 18px 18px;border-radius:24px;background:var(--card);box-shadow:0 1px 0 var(--line)}
.a-pass-h{display:flex;justify-content:space-between}.a-pass-h .k{font:600 13px var(--sys);color:var(--ink2)}
.a-pass-m{display:flex;align-items:center;gap:16px;margin:8px 0 14px}.a-pass-m img{width:92px;height:92px;filter:drop-shadow(0 6px 10px rgba(0,0,0,.25))}
.a-pass-m .ttl{font-size:28px;line-height:1.15;color:var(--ink)}
.a-pass-m .num{display:flex;align-items:baseline;gap:6px;margin-top:4px}.a-pass-m .num b{font:700 34px var(--disp);font-variant-numeric:tabular-nums}.a-pass-m .num span{font:400 15px var(--sys);color:var(--ink2)}
.a-seals{display:flex;justify-content:space-between}
.a-ev{margin:0 20px;padding:14px;border-radius:22px;background:var(--card);display:flex;align-items:center;gap:14px;position:relative}
.a-ev .tx{flex:1;display:flex;flex-direction:column;gap:3px}.a-ev b{font:600 20px var(--sys)}.a-ev .tx>span:not(.dd-dot){font:400 15px var(--sys);color:var(--ink2)}
.a-ev .a-seal{position:absolute;right:16px;top:14px;opacity:.95}
.a-rail{display:flex;gap:14px;padding:0 20px;overflow:hidden}
.a-card{flex:0 0 148px;display:flex;flex-direction:column;gap:2px}.a-card b{font:600 15px var(--sys);margin-top:6px}.a-card span{font:400 13px var(--sys);color:var(--ink2)}
.a-hero{height:330px;background:center/cover}
.a-thead{position:relative;padding:20px 20px 0}.a-thead .a-seal{position:absolute;right:22px;top:-36px;box-shadow:0 6px 16px rgba(0,0,0,.25)}
.a-thead h1{margin:2px 0 6px;font-size:32px;line-height:1.15;color:var(--ink);font-weight:900}
.a-thead p{margin:0;font:400 15px/1.45 var(--sys);color:var(--ink2)}
.a-route{display:grid;grid-template-columns:repeat(8,1fr);gap:4px;padding:0 16px}
.a-route>span{display:flex;flex-direction:column;align-items:center;gap:6px}.a-route small{font:400 11px var(--sys);color:var(--ink2);white-space:nowrap}
.a-paper-veil{position:absolute;inset:0;background:var(--paper);opacity:.18;mix-blend-mode:multiply;pointer-events:none}
.dd-dark .a-paper-veil{opacity:.1}
.a-hud .k{font:600 13px var(--sys);color:var(--label2)}.a-hud .nm{font-size:30px;line-height:1.2;margin-top:2px}.a-hud .sub{font:400 15px var(--sys);color:var(--label2)}
.a-hud .dd-stats3 b{color:var(--label)}.a-hud .dd-stats3 span{color:var(--label2)}
.a-ph{display:flex;flex-direction:column;align-items:center;text-align:center;padding:62px 20px 0}
.a-ph img{width:132px;height:132px;filter:drop-shadow(0 10px 18px rgba(0,0,0,.28))}
.a-ph h1{margin:10px 0 2px;font-size:30px;font-weight:900;color:var(--ink)}.a-ph p{margin:0;font:400 15px var(--sys);color:var(--ink2)}
.a-prog{width:100%;height:6px;border-radius:3px;background:var(--line);margin-top:16px;overflow:hidden}.a-prog i{display:block;height:100%;background:var(--accent);border-radius:3px}
.a-progl{width:100%;display:flex;justify-content:space-between;margin-top:8px}.a-progl b{font:600 15px var(--sys)}.a-progl span{font:400 13px var(--sys);color:var(--ink2)}
.a-grid{display:grid;grid-template-columns:repeat(3,1fr);gap:18px 10px;padding:20px 20px 0}
.a-gi{display:flex;flex-direction:column;align-items:center;text-align:center}.a-gi .pinw{position:relative}.a-gi img{width:86px;height:86px;filter:drop-shadow(0 5px 8px rgba(0,0,0,.22))}
.a-gi .gold{position:absolute;right:-2px;bottom:4px;width:22px;height:22px;border-radius:4px;background:#7A5E0E;color:#FFF7E0;font:900 13px/22px var(--serif);font-style:normal;transform:rotate(8deg)}
.dd-dark .a-gi .gold{background:#D9B54A;color:#231D17}
.a-gi b{font:600 15px var(--sys);margin-top:4px}.a-gi small{font:400 12px var(--sys);color:var(--ink2)}
.a-team{margin:0 20px 12px;padding:14px 16px;border-radius:22px;background:var(--card)}
.a-team .h{display:flex;justify-content:space-between;align-items:center}.a-team .h b{font:600 17px var(--sys)}
.a-tstops{display:flex;gap:7px;margin:12px 0}
.a-team .f{display:flex;align-items:center;gap:10px}.a-team .f span:not(.dd-avs){flex:1;font:400 13px var(--sys);color:var(--ink2)}.a-team .tm{font:600 17px var(--disp);font-variant-numeric:tabular-nums}
.dd-a .dd-stats3.big{margin-top:6px;margin-bottom:18px}

/* ===== B ===== */
.b-hero{position:relative;height:470px}
.b-hero-fade{position:absolute;left:0;right:0;bottom:0;height:160px;background:linear-gradient(transparent,var(--bg))}
.b-thero .b-hero-fade{height:200px}
.b-lit{position:absolute;left:20px;bottom:18px}
.b-lit small,.b-pt small{font:600 13px var(--sys);color:var(--ink2);letter-spacing:.3px}
.b-big{font:700 112px/0.9 var(--comp);color:var(--ink);letter-spacing:-1px;font-variant-numeric:tabular-nums}
.b-big i{font-style:normal;font-size:.5em;color:var(--accent);margin-left:2px}
.b-big.sm{font-size:88px}
.b-lit span,.b-pt span{font:400 15px var(--sys);color:var(--ink2)}
.b-week{display:grid;grid-template-columns:repeat(3,1fr);margin:6px 20px 0;padding:16px 0;border-top:.5px solid var(--line);border-bottom:.5px solid var(--line)}
.b-week div{display:flex;flex-direction:column}.b-week b{font:700 40px/1 var(--comp);font-variant-numeric:tabular-nums}.b-week span{font:400 13px var(--sys);color:var(--ink2);margin-top:2px}
.b-cont{margin:6px 20px 0;padding:12px;border-radius:22px;background:var(--card);display:flex;align-items:center;gap:12px}
.b-cont .art{width:60px;height:60px;border-radius:14px;background:center/cover;flex:0 0 auto}
.b-cont .tx{flex:1;display:flex;flex-direction:column;gap:2px}.b-cont small{font:400 13px var(--sys);color:var(--ink2)}.b-cont b{font:600 17px var(--sys)}
.b-cont .n{display:flex;align-items:baseline}.b-cont .n b{font:700 40px var(--comp)}.b-cont .n small{font:700 20px var(--comp);color:var(--ink2)}
.b-ticks{display:flex;gap:4px;margin-top:6px}.b-ticks i{flex:1;height:5px;border-radius:3px;background:var(--line);max-width:24px}
.b-ticks i.on{background:var(--lamp)}.b-ticks i.now{background:linear-gradient(90deg,var(--lamp) 40%,var(--line) 40%)}
.b-list{margin:0 20px}
.b-li{display:flex;align-items:center;gap:12px;min-height:72px;border-bottom:.5px solid var(--line)}
.b-li .th{width:52px;height:52px;border-radius:12px;background:center/cover}
.b-li .tx{flex:1;display:flex;flex-direction:column}.b-li b{font:600 17px var(--sys)}.b-li small{font:400 15px var(--sys);color:var(--ink2)}
.b-li .rt{font:600 13px var(--sys);color:var(--ink2)}
.b-thero{position:relative;height:400px}
.b-ttl{position:absolute;left:20px;right:20px;bottom:6px}.b-ttl small{font:600 13px var(--sys);color:var(--ink2)}
.b-ttl h1{margin:2px 0 0;font:800 34px/1.1 var(--disp);color:var(--ink)}
.b-nums{display:grid;grid-template-columns:repeat(4,1fr);margin:16px 20px 0}
.b-nums div{display:flex;flex-direction:column}.b-nums b{font:700 44px/1 var(--comp);color:var(--ink)}.b-nums span{font:400 13px var(--sys);color:var(--ink2)}
.b-strip{display:flex;gap:8px;margin:20px 20px 18px}.b-strip span{flex:1;height:84px;border-radius:14px;background:center/cover}
.b-grp{margin:0 16px;background:var(--card)}
.b-grp .dd-row{color:var(--ink)}.b-grp .dd-row .tt b{font:600 17px var(--sys)}.b-grp .dd-row .tt small,.b-grp .vv{color:var(--ink2)}
.dd-b .dd-row+.dd-row::before{background:var(--line);left:16px}
.b-next{display:flex;justify-content:space-between;align-items:flex-end}
.b-next small{display:block;font:600 13px var(--sys);color:var(--label2)}.b-next b{font:700 28px var(--disp)}
.b-next .d{display:flex;align-items:baseline;gap:4px}.b-next .d b{font:700 56px/0.9 var(--comp);color:var(--accent)}.b-next .d small{font:600 17px var(--sys);color:var(--label2)}
.b-hudnums{display:grid;grid-template-columns:1.3fr 1fr 1fr;margin-top:18px;padding-top:14px;border-top:.5px solid var(--sep)}
.b-hudnums div{display:flex;flex-direction:column}.b-hudnums b{font:700 40px/1 var(--comp);font-variant-numeric:tabular-nums}.b-hudnums span{font:400 13px var(--sys);color:var(--label2);margin-top:2px}
.b-pmap{position:relative;height:360px}
.b-lamp{position:absolute;width:14px;height:14px;margin:-7px;border-radius:7px;background:var(--lamp);box-shadow:0 0 0 3px var(--bg),0 0 22px 8px color-mix(in srgb,var(--lamp) 55%,transparent)}
.b-lamp.off{background:var(--bg);box-shadow:0 0 0 2px color-mix(in srgb,var(--ink) 40%,transparent)}
.b-pt{position:absolute;left:20px;bottom:10px}
.b-stamps{margin-top:16px}.b-stamps .pinx{width:44px;height:44px;filter:drop-shadow(0 3px 5px rgba(0,0,0,.25))}
.b-stamps .dd-row+.dd-row::before{left:72px}
.b-stamps .vv.gold{font:600 13px var(--sys);color:var(--accent)}
.b-tmap{position:relative;margin:8px 16px 6px;height:168px;border-radius:22px;overflow:hidden}
.b-tav{position:absolute;width:30px;height:30px;margin:-15px;border-radius:15px;object-fit:cover;box-shadow:0 0 0 2.5px var(--lamp),0 0 14px 4px color-mix(in srgb,var(--lamp) 50%,transparent)}
.b-teams{margin:6px 20px 0}
.b-tr{display:flex;align-items:center;gap:12px;padding:14px 0;border-bottom:.5px solid var(--line)}
.b-tr .l{flex:1;display:flex;flex-direction:column;gap:3px}.b-tr .l b{font:600 17px var(--sys)}
.b-tr .r{display:flex;flex-direction:column;align-items:flex-end}.b-tr .r b{font:700 38px/1 var(--comp);font-variant-numeric:tabular-nums}.b-tr .r small{font:400 13px var(--sys);color:var(--ink2)}
.b-tr .b-ticks i{max-width:none}

/* ===== C ===== */
.c-r,.dd-c .dd-lt,.dd-c .dd-sec h3{font-family:var(--round)!important;font-weight:800}
.c-tile{width:62px;height:62px;border-radius:18px;background:var(--tile-off);color:var(--ink2);display:flex;flex-direction:column;align-items:center;justify-content:center;flex:0 0 auto;box-shadow:0 3px 0 var(--tile-shadow);position:relative}
.c-tile b{font:800 22px/1 var(--round)}.c-tile small{font:600 11px var(--sys);margin-top:3px;white-space:nowrap}
.c-tile.pre{background:var(--ct);color:var(--ci)}
.c-tile.done,.c-tile.now{background:var(--c);color:#fff}
.c-tile.now{box-shadow:0 3px 0 var(--tile-shadow),0 0 0 3px var(--bg),0 0 0 6px var(--c)}
.c-tile.big{width:56px;height:56px}.c-tile.big b{font-size:26px}
.c-board{position:relative;padding:2px 0}
.c-row{display:flex;align-items:center;justify-content:space-between}
.c-row.rev{flex-direction:row-reverse}
.c-road{flex:1;height:8px;margin:0 -2px;background:var(--tile-off);border-radius:4px}
.c-turn{display:block;width:8px;height:16px;margin:0 27px 0 auto;background:var(--tile-off)}
.c-play{margin:10px 20px 0;padding:16px;border-radius:26px;background:var(--card)}
.c-play.flat{margin-top:0}
.c-play .h{display:flex;justify-content:space-between;align-items:center;margin-bottom:14px}.c-play .h>span:first-child{display:flex;flex-direction:column}
.c-play .h small{font:600 13px var(--sys);color:var(--ink2)}.c-play .h b{font:800 22px var(--round)}
.c-play .c-board .c-tile.now::after{content:"";position:absolute;top:-16px;right:-10px;width:30px;height:30px;border-radius:15px;background:url(${AV[0]}) center/cover;box-shadow:0 0 0 3px #fff,0 4px 8px rgba(0,0,0,.25)}
.c-dice{display:inline-flex;align-items:center;gap:4px;padding:6px 10px;border-radius:14px;background:var(--fill);font:600 13px var(--sys);color:var(--ink)}
.c-dist{display:grid;grid-template-columns:repeat(3,1fr);gap:8px}
.c-dt{position:relative;padding:10px 10px 12px;border-radius:18px;background:var(--ct);color:var(--ci);display:flex;flex-direction:column;box-shadow:0 3px 0 var(--tile-shadow)}
.c-dt small{font:600 13px var(--sys)}.c-dt b{font-size:26px;line-height:1.1}.c-dt b i{font-style:normal;font-size:15px}
.c-dt .bar{height:6px;border-radius:3px;background:color-mix(in srgb,var(--c) 22%,transparent);margin-top:6px;overflow:hidden}.c-dt .bar i{display:block;height:100%;background:var(--c);border-radius:3px}
.c-dt.off{background:var(--tile-off);color:var(--ink2)}
.c-dt img{position:absolute;right:-6px;top:-8px;width:32px;height:32px;border-radius:16px;object-fit:cover;box-shadow:0 0 0 3px #fff,0 4px 8px rgba(0,0,0,.25)}
.c-grid{display:grid;grid-template-columns:1fr 1fr;gap:12px;padding:0 20px}
.c-tc{border-radius:24px;background:var(--ct);padding:8px 8px 12px;display:flex;flex-direction:column}
.c-tc .im{height:112px;border-radius:18px;background:center/cover;position:relative}
.c-tc .im i{position:absolute;left:8px;top:8px;padding:3px 9px;border-radius:12px;background:var(--c);color:#fff;font:800 13px var(--round);font-style:normal}
.c-tc b{font:700 16px var(--sys);color:var(--ci);margin:8px 6px 0}.c-tc small{font:500 13px var(--sys);color:var(--ci);opacity:.8;margin:0 6px}
.c-thero{position:relative;margin:-54px 0 0;height:380px}
.c-thero .im{position:absolute;inset:0;border-radius:0 0 40px 40px;background:center/cover;box-shadow:0 6px 0 var(--c)}
.c-tok{position:absolute;right:32px;bottom:14px;display:flex;align-items:center;gap:4px;padding:5px 6px;border-radius:22px;background:var(--card)}
.c-tok .add{width:28px;height:28px;border-radius:14px;border:2px dashed var(--ink3);display:flex;align-items:center;justify-content:center;font:700 16px var(--round);font-style:normal;color:var(--ink2)}
.c-thead{padding:16px 20px 0}.c-thead small{font:600 13px var(--sys);color:var(--ink2)}.c-thead h1{margin:2px 0 0;font-size:32px;color:var(--ink)}
.c-pills{display:flex;gap:8px;padding:14px 20px 0}.c-pills span{padding:8px 12px;border-radius:16px;background:var(--card);font:500 13px var(--sys);color:var(--ink2)}.c-pills b{font:800 17px var(--round);color:var(--ink)}
.c-team{display:flex;gap:18px;padding:0 20px}
.c-team .tok{display:flex;flex-direction:column;align-items:center;gap:4px}.c-team .tok img{width:52px;height:52px;border-radius:26px;object-fit:cover;box-shadow:0 0 0 3px var(--bg),0 0 0 6px var(--c)}
.c-team .tok small{font:500 13px var(--sys);color:var(--ink2)}
.c-team .tok.empty i{width:52px;height:52px;border-radius:26px;border:2.5px dashed var(--ink3);display:flex;align-items:center;justify-content:center;font:700 22px var(--round);font-style:normal;color:var(--ink2);margin:3px}
.c-veil{position:absolute;inset:0;background:var(--bg);opacity:.12;pointer-events:none}
.c-hud .h{display:flex;align-items:center;gap:14px}.c-hud .h span{display:flex;flex-direction:column}.c-hud small{font:600 13px var(--sys);color:var(--label2)}.c-hud .h b{font-size:26px;line-height:1.15}.c-hud em{font:400 15px var(--sys);font-style:normal;color:var(--label2)}
.c-hudnums{display:grid;grid-template-columns:repeat(3,1fr);margin-top:16px;gap:8px}
.c-hudnums div{padding:10px 12px;border-radius:18px;background:var(--fill);display:flex;flex-direction:column}.c-hudnums b{font:800 24px var(--round);font-variant-numeric:tabular-nums}.c-hudnums span{font:500 12px var(--sys);color:var(--label2)}
.c-ph{display:flex;align-items:center;gap:18px;padding:66px 20px 0}
.c-ring{position:relative;width:120px;height:120px;flex:0 0 auto}.c-ring svg{width:120px;height:120px}
.c-ring>b{position:absolute;inset:0;display:flex;align-items:baseline;justify-content:center;padding-top:38px;font-size:38px}.c-ring>b small{font-size:18px;color:var(--ink2)}
.c-ph small{font:600 13px var(--sys);color:var(--ink2)}.c-ph h1{margin:2px 0;font-size:30px}.c-ph p{margin:0;font:400 15px var(--sys);color:var(--ink2)}
.c-pgrid{display:grid;grid-template-columns:repeat(4,1fr);gap:10px;padding:18px 20px 0}
.c-pt{border-radius:20px;background:var(--pc);padding:8px 4px 8px;display:flex;flex-direction:column;align-items:center;box-shadow:0 3px 0 var(--tile-shadow)}
.c-pt img{width:62px;height:62px;filter:drop-shadow(0 3px 5px rgba(0,0,0,.3))}.c-pt b{font:600 12px var(--sys);color:#fff;margin-top:2px;white-space:nowrap}
.c-pt.off{background:var(--tile-off)}.c-pt.off img{opacity:.45;filter:none}.dd-light .c-pt.off img{filter:invert(1)}.c-pt.off b{color:var(--ink2)}
.c-pt.hid{background:repeating-linear-gradient(-45deg,var(--tile-off) 0 8px,transparent 8px 16px),var(--card);box-shadow:inset 0 0 0 2px var(--tile-off)}.c-pt.hid .q{width:62px;height:62px;display:flex;align-items:center;justify-content:center;font-size:34px;color:var(--ink2)}.c-pt.hid b{color:var(--ink2)}
.c-reward{display:flex;align-items:center;gap:12px;margin:16px 20px 0;padding:12px 14px;border-radius:22px;background:var(--card)}.c-reward img{width:48px;height:48px}.c-reward span:not(.ch){flex:1;display:flex;flex-direction:column}.c-reward b{font:800 17px var(--round)}.c-reward small{font:400 13px var(--sys);color:var(--ink2)}.c-reward .ch{color:var(--ink3);display:flex}
.c-lead{display:flex;flex-direction:column;gap:10px;padding:8px 20px 0}
.c-tr{padding:12px 14px 14px;border-radius:22px;background:var(--card)}
.c-tr .h{display:flex;align-items:center;gap:10px}.c-tr .rk{width:28px;height:28px;border-radius:9px;background:var(--c);color:#fff;font-size:16px;display:flex;align-items:center;justify-content:center}
.c-tr .h b{font:600 17px var(--sys);flex:1}.c-tr em{font-style:normal;font-size:17px;font-variant-numeric:tabular-nums}
.c-tr .trk{display:flex;gap:5px;margin-top:12px}.c-tr .trk i{flex:1;height:22px;border-radius:7px;background:var(--tile-off);position:relative}.c-tr .trk i.on{background:var(--c)}
.c-tr .trk i.here{background:var(--ct);box-shadow:inset 0 0 0 2px var(--c)}
.c-tr .trk img{position:absolute;left:50%;top:50%;width:26px;height:26px;margin:-13px;border-radius:13px;object-fit:cover;box-shadow:0 0 0 2.5px #fff}
.dd-c .dd-ti.sel{color:var(--label)}.dd-c .dd-ti.sel img{box-shadow:0 0 0 2px var(--label)}

/* ===== overview / spec (inside the dark prototype shell) ===== */
.ddo{padding:0 0 20px}
.ddo-head{margin:0 16px 10px}.ddo-head p{margin:0 0 10px;color:var(--ink2);font-size:14px;line-height:1.5}
.ddo-theme{display:flex;background:#1C1C1E;border-radius:9px;padding:2px;width:180px}
.ddo-theme button{flex:1;border:0;background:none;color:var(--ink);font:500 13px/28px var(--sys);border-radius:7px;cursor:pointer}.ddo-theme button.sel{background:#636366;font-weight:600}
.ddo-cols{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin:0 10px;align-items:start}
.ddo-dh{border:0;text-align:left;padding:10px;border-radius:14px;background:#1C1C1E;color:var(--ink);cursor:pointer;display:flex;flex-direction:column;gap:3px;position:relative;min-height:112px}
.ddo-dh b{font:700 15px var(--sysd)}.ddo-dh small{font-size:12px;line-height:1.35;color:var(--ink2)}
.ddo-dh.rec{box-shadow:inset 0 0 0 1.5px #FF6F61}.ddo-dh i{position:absolute;right:8px;top:8px;font:600 11px var(--sys);font-style:normal;color:#FF6F61}
.ddo-sl{margin:16px 12px 6px;font:600 13px var(--sys);color:var(--ink3)}
.dd-mini{overflow:hidden;border-radius:16px;cursor:pointer;box-shadow:0 0 0 .5px rgba(255,255,255,.14)}
.ddo-pair{display:flex;gap:10px;margin:0 16px}
.ddo-rec{margin:24px 16px 0;padding:16px;border-radius:20px;background:#1C1C1E;box-shadow:inset 0 0 0 1px rgba(255,111,97,.4)}
.ddo-rec small{font:600 12px var(--sys);color:#FF6F61}.ddo-rec h3{margin:2px 0 8px;font:700 22px var(--sysd)}.ddo-rec p{margin:0 0 10px;font-size:14px;line-height:1.55;color:var(--ink2)}
.ddo-links{display:flex;gap:8px;flex-wrap:wrap}.ddo-links button{border:0;border-radius:16px;padding:6px 12px;background:#2C2C2E;color:var(--ink);font:600 13px var(--sys);cursor:pointer}
.dds-h{margin:0 16px 12px}.dds-h small{font:600 12px var(--sys);color:var(--ink3)}.dds-h h2{margin:2px 0 6px;font:700 22px var(--sysd)}.dds-h .th{margin:0;font-size:17px;line-height:1.45;color:var(--ink)}
.dds-box{margin:0 16px 10px;padding:14px;border-radius:18px;background:#1C1C1E}.dds-box>small{font:600 12px var(--sys);color:var(--ink3)}.dds-box p{margin:4px 0 0;font-size:14px;line-height:1.5;color:var(--ink2)}
.dds-type.dd-dev{width:auto;height:auto;margin-top:10px;padding:14px;border-radius:14px}
.dds-sws{display:grid;grid-template-columns:1fr 1fr;gap:10px;margin-top:8px}
.dds-sw{display:grid;grid-template-columns:44px 1fr;column-gap:8px;align-items:center}.dds-sw .c{grid-row:span 3;display:flex;border-radius:10px;overflow:hidden;height:44px;box-shadow:0 0 0 .5px rgba(255,255,255,.2)}.dds-sw .c i{flex:1}
.dds-sw b{font:600 13px var(--sys)}.dds-sw small{font:11px var(--mono);color:var(--ink3)}.dds-sw em{font-style:normal;font-size:11px;color:var(--ink2)}
.dds-mo{padding:8px 0;border-top:.5px solid rgba(255,255,255,.08)}.dds-mo:first-of-type{border-top:0}.dds-mo b{font:600 14px var(--sys)}.dds-mo p{margin:2px 0 0}
@media (prefers-reduced-motion:reduce){.dd-pulse{animation:none}}
`;
  const st = document.createElement('style'); st.id = 'dd-css'; st.textContent = css; document.head.appendChild(st);
})(window.Proto);
