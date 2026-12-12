/* widgets · 小组件预览 (ADA-GAP #10). WidgetKit is native-only, but the owner signs designs off in this prototype first,
   so this page is a faithful design preview of every widget surface, at real iOS geometry (402pt phone):
     主屏幕   systemSmall 170×170 (城市进度 · 连续探索), systemMedium 364×170 (下一场活动, interactive 感兴趣 App Intent),
              systemLarge 364×382 (漫游护照 · 最新 6 枚印章), with app icons, search pill and dock around them
     锁定屏幕 accessoryCircular 72 (city %, streak), accessoryRectangular 160×72 (下一站 / 下一场活动), accessoryInline (streak)
     待机     StandBy two-widget landscape view, red night mode; tap = rotate the phone to full landscape
     控制中心 ControlWidgetToggle「开始漫游」(2×1 and 1×1)
   Live switches: sky tint 黎明/白天/黄昏/夜晚 (Tide Guide's lesson: art follows the sky) and the iOS 26 widget appearances
   默认/深色/透明/着色. Long-press any widget → Revolut action sheet (编辑小组件 / 编辑主屏幕 / 移除小组件).
   「标注」overlays family, data-source page id, refresh policy and intent on every widget for the native build. */
(function (P) {
  'use strict';
  const esc = P.esc; const I = P.icon;
  const en = () => P.lang && P.lang() === 'en';
  const A = (o) => P.ui.attrs(o);

  /* ---------------- state ---------------- */
  const SKIES = ['dawn', 'day', 'dusk', 'night'];
  const APS = ['default', 'dark', 'clear', 'tinted'];
  const S = { sky: 'day', ap: 'default', ann: false, interested: false, interestedN: 23, roam: false, roamAt: 0, rect: 0, night: true, removed: {}, jiggle: false, editing: 'city' };
  const EVENT_AT = Date.now() + ((9 * 60 + 49) * 60 + 12) * 1000; // 9:41 now → 周五夜行 at 19:30 tonight
  const pad = (n) => String(n).padStart(2, '0');
  const left = () => { const s = Math.max(0, Math.round((EVENT_AT - Date.now()) / 1000)); return { h: Math.floor(s / 3600), m: Math.floor(s / 60) % 60, s: s % 60 }; };
  const timer = () => { const t = left(); return `${pad(t.h)}:${pad(t.m)}:${pad(t.s)}`; };
  const dist = () => { const a = P.play && P.play.active; return a && a.dist != null ? a.dist : 420; };

  /* ---------------- fixtures (consistent with P.data / roam-passport / p3-stamp-album) ---------------- */
  const CITY = { pct: 17.4, city: '上海', district: '徐汇', week: '+2.1%' };
  const STAMPS = [
    { g: '外', n: '外滩', d: '12·11', shape: 'sq', white: true, rot: -7, fresh: true },
    { g: '老', n: '老码头', d: '12·10', shape: 'rd', white: false, rot: 5 },
    { g: '豫', n: '豫园', d: '12·09', shape: 'rs', white: true, rot: -3 },
    { g: '武', n: '武康路', d: '12·07', shape: 'ov', white: false, rot: 8 },
    { g: '思', n: '思南公馆', d: '12·06', shape: 'sq', white: false, rot: -5 },
    { g: '新', n: '新天地', d: '12·04', shape: 'rd', white: true, rot: 4 },
  ];
  const NAMES = { city: '城市进度', streak: '连续探索', event: '下一场活动', passport: '漫游护照', lcirc: '城市进度', lstreak: '连续探索', lrect: '下一站', linline: '连续探索', standby: '待机 · 护照', control: '开始漫游' };
  const FAM = { city: '小', streak: '小', event: '中', passport: '大' };
  const NAMES_EN = { city: 'City progress', streak: 'Streak', event: 'Next event', passport: 'Roam passport' };
  const FAM_EN = { city: 'Small', streak: 'Small', event: 'Medium', passport: 'Large' };
  const wname = (k) => en() ? `${NAMES_EN[k] || NAMES[k]} · ${FAM_EN[k]} widget` : `${NAMES[k]} · ${FAM[k]}号小组件`;
  const rmTitle = (k) => en() ? `Remove “${NAMES_EN[k]}”?` : `移除「${NAMES[k]}」小组件？`;
  const TAP = { city: 'roam-passport', streak: 'growth', event: 'dc-event', passport: 'p3-stamp-album' };
  // annotation layer: [family, data source page id(s), refresh policy, intent / config]
  const ANN = {
    city: ['systemSmall', 'roam-passport', '30 分钟 · 点亮街区后即时', 'AppIntentConfiguration · 区域'],
    streak: ['systemSmall', 'growth', '每天 0:00 · 打卡后即时', 'StaticConfiguration'],
    event: ['systemMedium', 'activity-list', '开始前每 15 分钟 · 倒计时自走', 'Button(intent:) 感兴趣 · 触感'],
    passport: ['systemLarge', 'p3-stamp-album', '盖印后即时 (reloadTimelines)', 'AppIntentConfiguration · 城市'],
    lcirc: ['accessoryCircular', 'roam-passport', '30 分钟', '系统单色渲染'],
    lstreak: ['accessoryCircular', 'growth', '每天 0:00', '系统单色渲染'],
    lrect: ['accessoryRectangular', 'roam-session · activity-list', '漫游中实时 · 否则 15 分钟', 'AppIntentConfiguration · 内容'],
    linline: ['accessoryInline', 'growth', '每天 0:00', '系统单色渲染'],
    standby: ['StandBy · systemSmall ×2', 'p3-stamp-album · roam-passport', '同主屏幕时间线', '夜间模式由系统着红色'],
    control: ['ControlWidgetToggle', 'roam-session', '随漫游会话状态', 'StartRoamIntent → 实时活动'],
  };
  const ann = (k) => { const a = ANN[k]; return `<div class="wg-ann" aria-hidden="true"><b translate="no">${esc(a[0])}</b><span><i>数据</i><em translate="no">${esc(a[1])}</em></span><span><i>刷新</i>${esc(a[2])}</span><span><i>意图</i>${esc(a[3])}</span></div>`; };

  /* ---------------- glyphs ---------------- */
  const G = {
    flame: '<path fill="currentColor" d="M12 2.5c.6 3.2 4.8 5.3 4.8 10.2A4.8 4.8 0 0 1 12 21.5a5 5 0 0 1-5-5c0-2.4 1.3-3.9 2.6-5 .2 1.5.9 2.6 2 3 0-3.4-.6-7.2.4-12"/>',
    roam: '<circle cx="12" cy="12" r="9" fill="none" stroke="currentColor" stroke-width="2"/><path fill="currentColor" d="m15.8 8.2-2.3 5.3-5.3 2.3 2.3-5.3z"/>',
    pin: '<path fill="currentColor" d="M12 2a7 7 0 0 0-7 7c0 5 7 13 7 13s7-8 7-13a7 7 0 0 0-7-7m0 9.5A2.5 2.5 0 1 1 12 6.5a2.5 2.5 0 0 1 0 5"/>',
    star: '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round" d="m12 3.5 2.6 5.5 6 .7-4.5 4.1 1.2 5.9L12 16.8l-5.3 2.9 1.2-5.9-4.5-4.1 6-.7z"/>',
    check: '<path class="ck" fill="none" stroke="currentColor" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round" d="m5 12.5 4.5 4.5L19 7.5"/>',
    lock: '<path fill="currentColor" d="M7 10V7.5a5 5 0 0 1 10 0V10h1a1.5 1.5 0 0 1 1.5 1.5v8A1.5 1.5 0 0 1 18 21H6a1.5 1.5 0 0 1-1.5-1.5v-8A1.5 1.5 0 0 1 6 10zm2 0h6V7.5a3 3 0 0 0-6 0z"/>',
    torch: '<path fill="currentColor" d="M8 2h8v4l-2 4v11a1 1 0 0 1-1 1h-2a1 1 0 0 1-1-1V10L8 6zm3 10v3h2v-3z"/>',
    camera: '<path fill="currentColor" d="M9 4h6l1.5 2H20a1.5 1.5 0 0 1 1.5 1.5v10A1.5 1.5 0 0 1 20 19H4a1.5 1.5 0 0 1-1.5-1.5v-10A1.5 1.5 0 0 1 4 6h3.5zm3 4a4.5 4.5 0 1 0 0 9 4.5 4.5 0 0 0 0-9m0 2a2.5 2.5 0 1 1 0 5 2.5 2.5 0 0 1 0-5"/>',
    plane: '<path fill="currentColor" d="M21 15.5v-1.8l-8-5V3.5a1.5 1.5 0 0 0-3 0v5.2l-8 5v1.8l8-2.5v5l-2 1.5V21l3.5-1 3.5 1v-1.5l-2-1.5v-5z" transform="translate(.5 0)"/>',
    cell: '<path fill="currentColor" d="M4 16h2.5v4H4zm4.5-3H11v7H8.5zM13 9.5h2.5V20H13zM17.5 5H20v15h-2.5z"/>',
    wifi: '<path fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" d="M3 9.5a13 13 0 0 1 18 0M6 13a8.5 8.5 0 0 1 12 0M9 16.5a4 4 0 0 1 6 0"/><circle cx="12" cy="19.5" r="1.5" fill="currentColor"/>',
    bt: '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="m7 7 10 10-5 4V3l5 4L7 17"/>',
    moon: '<path fill="currentColor" d="M14.5 3a8.5 8.5 0 1 0 6.5 13.9A9 9 0 0 1 14.5 3"/>',
    sun: '<circle cx="12" cy="12" r="4.2" fill="currentColor"/><path stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M12 2.5v2M12 19.5v2M2.5 12h2M19.5 12h2M5.3 5.3l1.4 1.4M17.3 17.3l1.4 1.4M5.3 18.7l1.4-1.4M17.3 6.7l1.4-1.4"/>',
    vol: '<path fill="currentColor" d="M4 9h4l5-4v14l-5-4H4z"/><path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M16 9a4 4 0 0 1 0 6"/>',
    mirror: '<rect x="3" y="4.5" width="18" height="12" rx="2" fill="none" stroke="currentColor" stroke-width="2"/><rect x="7" y="9" width="14" height="10" rx="2" fill="currentColor" opacity=".55"/>',
    rot: '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M19.5 12a7.5 7.5 0 1 1-2.2-5.3"/><path fill="currentColor" d="M20 3v6h-6z"/><rect x="9" y="11" width="6" height="5" rx="1" fill="currentColor"/><path fill="none" stroke="currentColor" stroke-width="1.6" d="M10.2 11V9.6a1.8 1.8 0 0 1 3.6 0V11"/>',
    play: '<path fill="currentColor" d="M7 4.5v15l12.5-7.5z"/>',
    prev: '<path fill="currentColor" d="M11 6v12L3 12zm9 0v12l-8-6z"/>',
    next: '<path fill="currentColor" d="M13 6v12l8-6zM4 6v12l8-6z"/>',
    note: '<path fill="currentColor" d="M9 18.5a3 3 0 1 1-2-2.8V5l12-2.5v12a3 3 0 1 1-2-2.8V6.6L9 8.3z"/>',
    phone: '<path fill="currentColor" d="M6.6 3.5h3l1.5 4.2-2 1.6a12 12 0 0 0 5.6 5.6l1.6-2 4.2 1.5v3a2 2 0 0 1-2.2 2A17 17 0 0 1 4.6 5.7a2 2 0 0 1 2-2.2"/>',
    bubble: '<path fill="currentColor" d="M12 3.5c5 0 9 3.3 9 7.5s-4 7.5-9 7.5c-.9 0-1.8-.1-2.6-.3L5 20.2l1-3.6C4.2 15.3 3 13.3 3 11c0-4.2 4-7.5 9-7.5"/>',
    compass: '<circle cx="12" cy="12" r="9" fill="none" stroke="currentColor" stroke-width="1.8"/><path fill="currentColor" d="m16.5 7.5-3 6-6 3 3-6z"/>',
    cloud: '<circle cx="9" cy="8.5" r="3.6" fill="#FFD60A"/><path fill="#fff" d="M7.5 19a4 4 0 0 1-.4-8 5.5 5.5 0 0 1 10.6 1.6A3.3 3.3 0 0 1 17.3 19z"/>',
    map: '<path fill="currentColor" d="M3 6.5 8.5 4l7 2.5L21 4v13.5L15.5 20l-7-2.5L3 20z" opacity=".35"/><path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M6 16c3-1 3-6 6-7s4 2 6 1"/>',
  };
  const g = (k, s) => `<svg width="${s || 16}" height="${s || 16}" viewBox="0 0 24 24" aria-hidden="true">${G[k]}</svg>`;
  const logo = (s) => `<svg width="${s}" height="${s}" viewBox="0 0 24 24" aria-hidden="true"><path fill="currentColor" d="M12 1.5 21 6.8v10.4L12 22.5 3 17.2V6.8zm0 4.9a5.6 5.6 0 1 0 5.3 7.4h-3.2a2.7 2.7 0 1 1-2.1-4.4z"/></svg>`;

  let uid = 0;
  /* fogged mini-map: the district under fog, the streets you have walked cut clear (same idea as roam-passport) */
  function fogMap(w, h, holes, route) {
    const id = 'wgf' + (++uid);
    return `<div class="wg-map" aria-hidden="true"></div><svg class="wg-fog" viewBox="0 0 ${w} ${h}" preserveAspectRatio="xMidYMid slice" aria-hidden="true"><defs><filter id="${id}b" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="${Math.round(w / 22)}"/></filter><mask id="${id}m" maskUnits="userSpaceOnUse" x="0" y="0" width="${w}" height="${h}"><rect width="${w}" height="${h}" fill="#fff"/><g filter="url(#${id}b)">${holes.map(([x, y, r]) => `<circle cx="${x}" cy="${y}" r="${r}" fill="#000"/>`).join('')}</g></mask></defs>
      <path class="wg-lit" d="${route}" fill="none" stroke-width="${w / 60}" stroke-linecap="round" stroke-linejoin="round"/>
      <rect width="${w}" height="${h}" class="wg-fogc" mask="url(#${id}m)"/></svg>`;
  }
  function ring(size, sw, pct, cls) {
    const r = (size - sw) / 2; const c = 2 * Math.PI * r; const o = size / 2;
    return `<svg class="wg-ring ${cls || ''}" width="${size}" height="${size}" viewBox="0 0 ${size} ${size}" aria-hidden="true"><circle class="tr" cx="${o}" cy="${o}" r="${r}" stroke-width="${sw}"/><circle class="pr" cx="${o}" cy="${o}" r="${r}" stroke-width="${sw}" stroke-dasharray="${c.toFixed(2)}" stroke-dashoffset="${(c * (1 - pct)).toFixed(2)}" transform="rotate(-90 ${o} ${o})"/></svg>`;
  }
  /* red seal — same family as 收集册 .cb-seal (#C8102E, Songti glyph, slight tilt), drawn as SVG with a worn-ink edge.
     白文 (paper glyph cut out of red) and 朱文 (red glyph + red border on paper) alternate like real chops. */
  function seal(st, size) {
    const sh = st.shape; const w = st.white;
    let body;
    if (sh === 'rd') body = w ? '<circle cx="50" cy="50" r="45" class="sf"/><circle cx="50" cy="50" r="38" class="sl" stroke-width="2.4"/>' : '<circle cx="50" cy="50" r="44" class="so" stroke-width="7"/><circle cx="50" cy="50" r="35.5" class="so" stroke-width="1.6"/>';
    else if (sh === 'ov') body = w ? '<ellipse cx="50" cy="50" rx="38" ry="46" class="sf"/>' : '<ellipse cx="50" cy="50" rx="37" ry="45" class="so" stroke-width="6.5"/>';
    else if (sh === 'rs') body = w ? '<rect x="7" y="7" width="86" height="86" rx="22" class="sf"/><rect x="15" y="15" width="70" height="70" rx="15" class="sl" stroke-width="2.2"/>' : '<rect x="8" y="8" width="84" height="84" rx="22" class="so" stroke-width="7"/>';
    else body = w ? '<rect x="7" y="7" width="86" height="86" rx="7" class="sf"/>' : '<rect x="9" y="9" width="82" height="82" rx="5" class="so" stroke-width="7"/><rect x="17" y="17" width="66" height="66" rx="2" class="so" stroke-width="1.6"/>';
    return `<svg class="wg-seal${w ? ' w' : ''}" width="${size}" height="${size}" viewBox="0 0 100 100" style="transform:rotate(${st.rot}deg)" aria-hidden="true"><g filter="url(#wg-ink)">${body}<text x="50" y="${sh === 'ov' ? 67 : 68}" text-anchor="middle" class="sg">${esc(st.g)}</text></g></svg>`;
  }

  /* ---------------- widgets ---------------- */
  const pctTxt = () => `<span class="pv"><b class="num">${CITY.pct}</b><small>%</small></span>`;
  const W = {
    city: () => `${fogMap(170, 170, [[26, 140, 22], [58, 150, 18], [142, 44, 18], [150, 78, 14], [120, 30, 14]], 'M10 132 L30 142 L62 152 L92 160 M106 24 L142 44 L156 80')}
      <i class="wg-here" style="left:150px;top:72px" aria-hidden="true"></i>
      <div class="wg-pad wg-city">
        <div class="wg-top"><span class="wg-lbl">${g('pin', 13)}${esc(CITY.district)}</span><span class="wg-mark">${logo(14)}</span></div>
        <div class="wg-cring">${ring(84, 8, CITY.pct / 100)}<div class="c">${pctTxt()}</div></div>
        <div class="wg-foot"><span>${esc(CITY.city)}</span><span class="num">${en() ? `${CITY.week} wk` : `本周 ${CITY.week}`}</span></div>
      </div>`,
    streak: () => {
      const days = en() ? ['M', 'T', 'W', 'T', 'F', 'S', 'S'] : ['一', '二', '三', '四', '五', '六', '日'];
      return `<div class="wg-glow" aria-hidden="true"></div><div class="wg-pad wg-streak">
        <div class="wg-top"><span class="wg-lbl">${g('flame', 13)}连续探索</span><span class="wg-mark">${logo(14)}</span></div>
        <div class="wg-big"><b class="num">5</b><span>${en() ? 'days' : '天'}</span></div>
        <div class="wg-best">最长 12 天</div>
        <div class="wg-week">${days.map((d, i) => `<span class="${i < 5 ? 'on' : ''}${i === 4 ? ' today' : ''}"><i></i><em>${d}</em></span>`).join('')}</div>
      </div>`;
    },
    event: () => `<div class="wg-photo" aria-hidden="true"></div>
      <div class="wg-pad wg-event">
        <div class="wg-lbl"><img src="assets/club_apply_hero.jpg" alt="">外滩夜行俱乐部</div>
        <b class="wg-ttl">周五夜行</b>
        <span class="wg-sub">今晚 19:30 · 老码头集合</span>
        <div class="wg-cd"><small>距开始</small><b class="num" data-wg-timer>${timer()}</b></div>
        <div class="wg-who" aria-hidden="true"><i style="background-image:url(assets/roam-journey/memoji-1.png)"></i><i style="background-image:url(assets/roam-journey/memoji-2.png)"></i><i style="background-image:url(assets/roam-journey/memoji-3.png)"></i><span class="num" data-wg-n>${S.interestedN + (S.interested ? 1 : 0)}</span></div>
        <button class="wg-int${S.interested ? ' on' : ''}" data-wg-int aria-pressed="${S.interested}"><span class="ic">${g('star', 15)}${g('check', 15)}</span><span class="t">${S.interested ? '已感兴趣' : '感兴趣'}</span></button>
      </div>`,
    passport: () => `<div class="wg-pad wg-pass">
        <div class="wg-top"><div><b class="wg-ttl">漫游护照</b><span class="wg-sub">${en() ? 'Shanghai · 18 stamps' : '上海 · 已集 18 枚'}</span></div><span class="wg-pmark" translate="no">${logo(15)}PASSPORT</span></div>
        <div class="wg-paper">
          <div class="wg-paper-hd"><span translate="no">SHANGHAI</span><span>最新 6 枚</span></div>
          <div class="wg-sgrid">${STAMPS.map((s) => `<div class="wg-st">${seal(s, 64)}${s.fresh ? '<i class="new" translate="no">NEW</i>' : ''}<b>${esc(s.n)}</b><span class="num">${s.d}</span></div>`).join('')}</div>
        </div>
        <div class="wg-pfoot"><span>城市点亮</span><span class="bar"><i style="width:${CITY.pct}%"></i></span><b class="num">${CITY.pct}%</b></div>
      </div>`,
  };
  const GHOST_T = (k) => en() ? `Add “${NAMES_EN[k]}”` : `添加「${NAMES[k]}」`;
  function slot(k, fam) {
    const label = wname(k);
    const body = S.removed[k]
      ? `<button class="wg wg-ghost" data-wg-restore="${k}"><span>${I('plus', 22)}</span><b>${esc(GHOST_T(k))}</b></button>`
      : `<div class="wg wg-k-${k}" role="button" tabindex="0" aria-label="${esc(label)}" data-wg-k="${k}" data-ix-no-lp${A({ push: TAP[k] })}>${W[k]()}</div><button class="wg-minus" data-wg-minus="${k}" aria-label="移除小组件">${I('xmark', 12)}</button>`;
    return `<div class="wg-slot wg-${fam}" data-wg="${k}">${body}<span class="wg-name">城瘾</span>${ann(k)}</div>`;
  }

  /* ---------------- surfaces ---------------- */
  const APPS = [
    ['城瘾', 'chein', logo(34)], ['地图', 'maps', g('map', 34)], ['相机', 'cam', g('camera', 32)], ['天气', 'wx', `<svg width="38" height="38" viewBox="0 0 24 24" aria-hidden="true">${G.cloud}</svg>`],
  ];
  const DOCK = [['phone', '#30D158'], ['compass', '#0A84FF'], ['bubble', '#30D158'], ['note', '#FF375F']];
  function homeScreen() {
    return `<section class="wg-home${S.jiggle ? ' jiggle' : ''}" aria-label="主屏幕">
      <div class="wg-sech"><div><b>主屏幕</b><span>小 170×170 · 中 364×170 · 大 364×382 · 圆角 22</span></div><button class="wg-done" data-wg-done ${S.jiggle ? '' : 'hidden'}>完成</button></div>
      <div class="wg-row">${slot('city', 's')}${slot('streak', 's')}</div>
      <div class="wg-row">${slot('event', 'm')}</div>
      <div class="wg-apps">${APPS.map(([n, c, ic]) => `<button class="wg-app" data-toast="${n === '城瘾' ? '打开城瘾' : '打开' + n}" aria-label="${n}"><span class="wg-ico ${c}">${ic}</span><em>${n}</em></button>`).join('')}</div>
      <div class="wg-row">${slot('passport', 'l')}</div>
      <div class="wg-search" aria-hidden="true">${I('search', 14)}<span>搜索</span></div>
      <div class="wg-dock" aria-hidden="true">${DOCK.map(([k, c]) => `<span class="wg-ico dk" style="--dk:${c}">${g(k, 30)}</span>`).join('')}</div>
    </section>`;
  }
  const lockDate = () => en() ? 'Friday, December 11' : '12月11日 星期五';
  function lockRect() {
    if (S.rect === 1) return `<div class="ls-rect" data-ls-rect><span class="h">${g('star', 12)}周五夜行 · 19:30</span><b>外滩夜行俱乐部</b><span class="s">${en() ? 'Starts in ' : '还有 '}<em class="num" data-wg-timer>${timer()}</em></span></div>`;
    return `<div class="ls-rect" data-ls-rect><span class="h">${g('pin', 12)}下一站</span><b>老码头 · <em class="num" data-wg-dist>${dist()}</em> m</b><span class="s"><i class="bar"><i style="width:50%"></i></i><span class="num">3/6</span></span></div>`;
  }
  function lockScreen() {
    return `<section class="wg-sec" aria-label="锁定屏幕">
      <div class="wg-sech"><div><b>锁定屏幕</b><span>圆形 72 · 矩形 160×72 · 内联 · 系统单色渲染，不随天色</span></div></div>
      <div class="wg-dev wg-ls"><div class="wg-ls-in">
        <div class="ls-wall" aria-hidden="true"></div>
        <div class="ls-status" aria-hidden="true"><span>中国移动</span><span class="r">${g('cell', 15)}${g('wifi', 15)}<i class="bat"><i></i></i></span></div>
        <i class="ls-island" aria-hidden="true"></i>
        <span class="ls-lock" aria-hidden="true">${g('lock', 16)}</span>
        <div class="ls-date wg-annable"><span>${lockDate()}</span><span class="ls-inline">${g('flame', 15)}连续探索 5 天</span>${ann('linline')}</div>
        <div class="ls-clock num" aria-label="9:41">9:41</div>
        <div class="ls-acc">
          <div class="ls-circ wg-annable" aria-label="城市进度 17.4%">${ring(72, 6, CITY.pct / 100, 'lsr')}<div class="c"><b class="num">${CITY.pct}</b><small>徐汇</small></div>${ann('lcirc')}</div>
          <div class="ls-circ wg-annable" aria-label="连续探索 5 天">${ring(72, 6, 5 / 7, 'lsr')}<div class="c">${g('flame', 17)}<b class="num">5</b></div>${ann('lstreak')}</div>
          <div class="ls-rwrap wg-annable">${lockRect()}${ann('lrect')}</div>
        </div>
        <div class="ls-notif" aria-hidden="true"><span class="ic">${logo(16)}</span><div><b>城瘾</b><span>外白渡桥附近有 2 个未点亮街区</span></div><em>现在</em></div>
        <span class="ls-btn l" aria-hidden="true">${g('torch', 20)}</span><span class="ls-btn r" aria-hidden="true">${g('camera', 20)}</span>
        <i class="ls-home" aria-hidden="true"></i>
      </div></div>
      <div class="wg-under">${P.ui.seg(['下一站', '下一场活动'], S.rect, null, 'segmented').replace('data-seg', 'data-seg data-wg-rect')}</div>
    </section>`;
  }
  function standbyInner() {
    return `<div class="sb-in${S.night ? ' night' : ''}">
      <div class="sb-w sb-pass"><div class="sb-hd"><b>漫游护照</b><span>${en() ? 'Shanghai · 18' : '上海 · 18 枚'}</span></div>
        <div class="sb-grid">${STAMPS.map((s) => `<div>${seal(s, 92)}<span>${esc(s.n)}</span></div>`).join('')}</div></div>
      <div class="sb-w sb-city">${ring(232, 20, CITY.pct / 100, 'sbr')}<div class="c"><b class="num">${CITY.pct}<small>%</small></b><span>${esc(CITY.city)} · ${esc(CITY.district)}</span><em class="num">${en() ? `${CITY.week} this week` : `本周 ${CITY.week}`}</em></div></div>
    </div>`;
  }
  function standby() {
    return `<section class="wg-sec" aria-label="待机">
      <div class="wg-sech"><div><b>待机 StandBy</b><span>横屏充电时显示 · 夜间整屏变红 · 轻点横过来看</span></div></div>
      <div class="wg-annable wg-sbwrap"><button class="wg-dev wg-sb" data-wg-sb aria-label="横屏查看待机">${standbyInner()}<i class="sb-red" aria-hidden="true"></i></button>${ann('standby')}</div>
      <div class="wg-under row"><span>夜间模式</span><button class="toggle${S.night ? ' on' : ''}" data-wg-night aria-label="夜间模式" aria-pressed="${S.night}"></button></div>
    </section>`;
  }
  const roamSub = () => { if (!S.roam) return '迷雾 · 徐汇'; const s = Math.floor((Date.now() - S.roamAt) / 1000); return `漫游中 ${pad(Math.floor(s / 60))}:${pad(s % 60)}`; };
  function control() {
    const ci = (k, on, col) => `<span class="cc-c${on ? ' on' : ''}" style="--on:${col || '#0A84FF'}">${g(k, 22)}</span>`;
    return `<section class="wg-sec" aria-label="控制中心">
      <div class="wg-sech"><div><b>控制中心</b><span>ControlWidget 开关 · 2×1 与 1×1 · 不打开 App</span></div></div>
      <div class="wg-dev wg-cc"><div class="wg-cc-in">
        <div class="cc-wall" aria-hidden="true"></div>
        <div class="cc-grid">
          <div class="cc-m cc-conn" aria-hidden="true">${ci('plane', false, '#FF9F0A')}${ci('cell', true, '#30D158')}${ci('wifi', true)}${ci('bt', true)}</div>
          <div class="cc-m cc-np" aria-hidden="true"><span class="art"></span><b>未在播放</b><span class="ctl">${g('prev', 18)}${g('play', 22)}${g('next', 18)}</span></div>
          <div class="cc-m cc-focus" aria-hidden="true">${g('moon', 18)}<b>专注模式</b></div>
          <div class="cc-m cc-sl b" aria-hidden="true"><i style="height:62%"></i>${g('sun', 20)}</div>
          <div class="cc-m cc-sl v" aria-hidden="true"><i style="height:44%"></i>${g('vol', 20)}</div>
          <span class="cc-m cc-1 a" aria-hidden="true">${g('rot', 22)}</span>
          <span class="cc-m cc-1 b2" aria-hidden="true">${g('mirror', 22)}</span>
          <div class="wg-annable cc-roamw"><button class="cc-m cc-roam${S.roam ? ' on' : ''}" data-wg-roam aria-pressed="${S.roam}" aria-label="开始漫游"><span class="ic">${g('roam', 24)}</span><span class="tx"><b>${S.roam ? '正在漫游' : '开始漫游'}</b><span data-wg-roamsub>${roamSub()}</span></span></button>${ann('control')}</div>
          <button class="cc-m cc-1 cc-roam1${S.roam ? ' on' : ''}" data-wg-roam aria-pressed="${S.roam}" aria-label="开始漫游 · 小">${g('roam', 24)}</button>
          <span class="cc-m cc-1 t" aria-hidden="true">${g('torch', 22)}</span>
        </div>
      </div></div>
    </section>`;
  }

  /* ---------------- styles (prefix wg-, ls-, sb-, cc-) ---------------- */
  const css = document.createElement('style');
  css.textContent = `
@property --s1{syntax:'<color>';inherits:true;initial-value:#6EC3F5}
@property --s2{syntax:'<color>';inherits:true;initial-value:#2C6FD6}
@property --s3{syntax:'<color>';inherits:true;initial-value:#DDF3FF}
@property --acc{syntax:'<color>';inherits:true;initial-value:#fff}
@property --fogc{syntax:'<color>';inherits:true;initial-value:rgba(225,240,255,.7)}
.wg-root{--ink:#fff;--ink2:rgba(255,255,255,.78);--track:rgba(255,255,255,.26);--tint:#F2C46D;--seal:#C8102E;--sealg:#F6F1E6;--paper:#F4EEE2;--pink:#5A4A3A;--pink2:#8A7660;
  --wbg:linear-gradient(160deg,var(--s1),var(--s2));--mapo:.55;--photo:none;
  transition:--s1 .7s var(--ease),--s2 .7s var(--ease),--s3 .7s var(--ease),--acc .7s var(--ease),--fogc .7s var(--ease);position:relative;min-height:100%;padding-bottom:60px;isolation:isolate;font-variant-numeric:tabular-nums}
.wg-root[data-sky="dawn"]{--s1:#F4A98F;--s2:#7A69B6;--s3:#FFE2C4;--acc:#FFE7C2;--fogc:rgba(255,226,214,.74)}
.wg-root[data-sky="day"]{--s1:#6EC3F5;--s2:#2C6FD6;--s3:#DDF3FF;--acc:#FFFFFF;--fogc:rgba(214,234,255,.42)}
.wg-root[data-sky="dusk"]{--s1:#FF965C;--s2:#5E3486;--s3:#FFD28A;--acc:#FFD48A;--fogc:rgba(255,200,176,.66)}
.wg-root[data-sky="night"]{--s1:#283A68;--s2:#090D1C;--s3:#7FA2FF;--acc:#FFD27A;--fogc:rgba(110,130,186,.55)}
.wg-root[data-ap="dark"]{--wbg:linear-gradient(160deg,#26262A,#141416);--acc:var(--s1);--fogc:rgba(40,40,46,.72);--mapo:.45;--paper:#2B2723;--pink:#D9C9B2;--pink2:#A8977F;--seal:#D4233B}
.wg-root[data-ap="clear"]{--wbg:rgba(255,255,255,.07);--acc:#fff;--fogc:rgba(255,255,255,.12);--mapo:.28;--paper:rgba(255,255,255,.08);--pink:#fff;--pink2:rgba(255,255,255,.72);--seal:rgba(255,255,255,.94);--sealg:rgba(18,18,22,.72);--photo:grayscale(1) brightness(1.1)}
.wg-root[data-ap="tinted"]{--ink:var(--tint);--ink2:rgba(242,196,109,.78);--track:rgba(242,196,109,.25);--wbg:rgba(242,196,109,.12);--acc:var(--tint);--fogc:rgba(242,196,109,.1);--mapo:.24;--paper:rgba(242,196,109,.08);--pink:var(--tint);--pink2:rgba(242,196,109,.75);--seal:var(--tint);--sealg:rgba(30,20,0,.75);--photo:grayscale(1) sepia(.6) brightness(.9)}
.wg-wall{position:sticky;top:0;height:0;z-index:-1;pointer-events:none}
.screen[data-page="widgets-gallery"]{background:#07080c}
.wg-wall>i{position:absolute;left:0;right:0;top:-180px;height:1054px;background:#07080c url(assets/roam-journey/home-hero-fog.jpg) center 30%/cover;filter:brightness(.62) saturate(.8)}
.wg-wall>i::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(8,12,28,.35),rgba(8,12,28,.15) 40%,rgba(5,6,10,.75))}
@media (max-width:460px){.wg-wall>i{height:calc(100dvh + 180px)}}
.wg-ctl{position:sticky;top:100px;z-index:19;margin:0 0 8px;padding:8px 16px 10px;display:flex;flex-direction:column;gap:8px;background:rgba(18,18,22,.5);backdrop-filter:blur(20px) saturate(160%);-webkit-backdrop-filter:blur(20px) saturate(160%);border-bottom:.5px solid rgba(255,255,255,.08)}
.wg-ctl .seg{margin:0}
.wg-ctl .wg-cap{display:flex;justify-content:space-between;font:600 12px var(--sys);color:rgba(255,255,255,.7);padding:0 4px}
.glass-btn.wg-annbtn.on{background:#F8F8F8;color:#0A0A0A}
.wg-sech{display:flex;align-items:flex-end;justify-content:space-between;gap:12px;padding:18px 19px 12px}
.wg-sech b{display:block;font:700 22px var(--sysd);color:#fff;text-shadow:0 1px 12px rgba(0,0,0,.5)}
.wg-sech span{display:block;margin-top:3px;font:500 12.5px var(--sys);color:rgba(255,255,255,.72);text-shadow:0 1px 8px rgba(0,0,0,.6)}
.wg-done{height:36px;padding:0 16px;border-radius:18px;border:0;background:#F8F8F8;color:#0A0A0A;font:700 14px var(--sys);cursor:pointer}
.wg-row{display:flex;gap:24px;padding:0 19px;margin-bottom:16px}
.wg-slot{position:relative;flex:0 0 auto;display:flex;flex-direction:column;align-items:center;gap:6px}
.wg-s{width:170px}.wg-m,.wg-l{width:364px}
.wg-name{font:500 12px var(--sys);color:rgba(255,255,255,.9);text-shadow:0 1px 4px rgba(0,0,0,.6)}
.wg{position:relative;width:100%;border-radius:22px;overflow:hidden;background:var(--wbg);color:var(--ink);cursor:pointer;isolation:isolate;box-shadow:0 10px 30px rgba(0,0,0,.28),inset 0 .5px 0 rgba(255,255,255,.28);transition:transform .35s var(--spring),box-shadow .35s,opacity .3s;-webkit-user-select:none;user-select:none;-webkit-touch-callout:none}
.wg-s .wg{height:170px}.wg-m .wg{height:170px}.wg-l .wg{height:382px}
.wg:focus-visible{outline:2px solid #fff;outline-offset:3px}
.wg.pressing{transform:scale(.96)}
.wg.lifted{transform:scale(1.04);box-shadow:0 24px 60px rgba(0,0,0,.5)}
.wg.gone{transform:scale(.2);opacity:0}
.wg-root[data-ap="clear"] .wg,.wg-root[data-ap="tinted"] .wg{backdrop-filter:blur(6px) saturate(1.5);-webkit-backdrop-filter:blur(6px) saturate(1.5);box-shadow:inset 0 0 0 .6px rgba(255,255,255,.42),inset 0 1px 1px rgba(255,255,255,.4),inset 0 -1px 1px rgba(255,255,255,.12),0 10px 30px rgba(0,0,0,.18)}
.wg-root[data-ap="tinted"] .wg{box-shadow:inset 0 0 0 .6px rgba(242,196,109,.5),inset 0 1px 1px rgba(255,240,210,.45),0 10px 30px rgba(0,0,0,.18)}
.wg-pad{position:absolute;inset:0;padding:15px 16px 14px;display:flex;flex-direction:column}
.wg-top{display:flex;align-items:center;justify-content:space-between;gap:6px}
.wg-lbl{display:inline-flex;align-items:center;gap:4px;font:700 13px var(--sys);color:var(--ink);text-shadow:0 1px 6px rgba(0,0,0,.25)}
.wg-mark{opacity:.8;display:inline-flex}
.num{font-variant-numeric:tabular-nums}
.wg-map{position:absolute;inset:0;background:url(assets/gameplay/map-9914601-dark.jpg) 38% 46%/260% auto;filter:grayscale(1) brightness(2.4) contrast(1.25);mix-blend-mode:screen;opacity:var(--mapo);z-index:-1;transition:opacity .5s}
.wg-fog{position:absolute;inset:0;width:100%;height:100%;z-index:-1}
.wg-fog .wg-fogc{fill:var(--fogc)}
.wg-fog .wg-lit{stroke:var(--acc);opacity:.7}
.wg-here{position:absolute;width:10px;height:10px;margin:-5px 0 0 -5px;border-radius:50%;background:#fff;box-shadow:0 0 0 3px var(--acc),0 2px 6px rgba(0,0,0,.4);z-index:0}
.wg-here::after{content:"";position:absolute;inset:-3px;border-radius:50%;border:2px solid var(--acc);animation:wgPing 2.2s ease-out infinite}
@keyframes wgPing{to{transform:scale(3.2);opacity:0}}
.wg-ring .tr{fill:none;stroke:var(--track)}.wg-ring .pr{fill:none;stroke:var(--acc);stroke-linecap:round;transition:stroke-dashoffset .9s var(--ease)}
.wg-cring{position:relative;width:84px;height:84px;margin:8px 0 0 0;align-self:center;border-radius:50%;background:rgba(0,0,0,.16);backdrop-filter:blur(6px);-webkit-backdrop-filter:blur(6px)}
.wg-cring .c,.ls-circ .c,.sb-city .c{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center}
.wg-cring .pv{display:inline-flex;align-items:baseline}
.wg-cring b{font:800 23px/1 var(--sysd);letter-spacing:-.5px;text-shadow:0 1px 8px rgba(0,0,0,.25)}
.wg-cring small{font:700 13px var(--sysd);margin-left:1px}
.wg-foot{margin-top:auto;display:flex;justify-content:space-between;font:600 12px var(--sys);color:var(--ink2);text-shadow:0 1px 6px rgba(0,0,0,.3)}
.wg-glow{position:absolute;right:-40px;bottom:-50px;width:180px;height:180px;border-radius:50%;background:radial-gradient(circle,var(--s3),transparent 65%);opacity:.45;z-index:-1}
.wg-big{display:flex;align-items:baseline;gap:4px;margin-top:6px}
.wg-big b{font:800 52px/1 var(--sysd);letter-spacing:-1px}
.wg-big span{font:700 17px var(--sys)}
.wg-best{font:600 12px var(--sys);color:var(--ink2);margin-top:2px}
.wg-week{margin-top:auto;display:flex;justify-content:space-between}
.wg-week span{display:flex;flex-direction:column;align-items:center;gap:3px;width:17px}
.wg-week i{width:13px;height:13px;border-radius:50%;background:var(--track)}
.wg-week .on i{background:var(--acc)}
.wg-week .today i{box-shadow:0 0 0 2px var(--s2),0 0 0 3.5px var(--acc)}
.wg-week em{font:600 12px var(--sys);font-style:normal;color:var(--ink2)}
.wg-root[data-ap="dark"] .wg-week .today i{box-shadow:0 0 0 2px #1D1D20,0 0 0 3.5px var(--acc)}
.wg-photo{position:absolute;right:0;top:0;bottom:0;width:58%;background:url(assets/club_apply_hero.jpg) center 40%/cover;filter:var(--photo);-webkit-mask:linear-gradient(90deg,transparent,#000 46%);mask:linear-gradient(90deg,transparent,#000 46%);z-index:-1}
.wg-photo::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,transparent 40%,rgba(0,0,0,.45))}
.wg-root[data-ap="clear"] .wg-photo,.wg-root[data-ap="tinted"] .wg-photo{opacity:.45}
.wg-event .wg-lbl{gap:6px;font-size:12.5px;color:var(--ink2)}
.wg-event .wg-lbl img{width:18px;height:18px;border-radius:50%;object-fit:cover;filter:var(--photo)}
.wg-ttl{display:block;font:800 21px/1.15 var(--sysd);margin-top:6px;letter-spacing:.2px}
.wg-sub{display:block;font:600 12.5px var(--sys);color:var(--ink2);margin-top:3px}
.wg-cd{margin-top:auto}
.wg-cd small{display:block;font:600 12px var(--sys);color:var(--ink2)}
.wg-cd b{font:800 26px/1.05 var(--sysd);letter-spacing:.3px}
.wg-who{position:absolute;right:16px;top:15px;display:flex;align-items:center;padding:3px 8px 3px 3px;border-radius:14px;background:rgba(0,0,0,.35);backdrop-filter:blur(6px);-webkit-backdrop-filter:blur(6px)}
.wg-who i{width:20px;height:20px;border-radius:50%;background:#2C2C2E center/cover;margin-right:-6px;box-shadow:0 0 0 1.5px rgba(0,0,0,.4)}
.wg-who span{margin-left:10px;font:700 12px var(--sys);color:#fff}
.wg-int{position:absolute;right:14px;bottom:14px;height:44px;min-width:112px;padding:0 16px;border-radius:22px;border:0;display:inline-flex;align-items:center;justify-content:center;gap:6px;font:700 14px var(--sys);color:#fff;background:rgba(255,255,255,.2);backdrop-filter:blur(20px) saturate(1.6);-webkit-backdrop-filter:blur(20px) saturate(1.6);box-shadow:inset 0 0 0 .6px rgba(255,255,255,.4);cursor:pointer;transition:background .3s,color .3s,transform .3s var(--spring)}
.wg-int:active{transform:scale(.94)}
.wg-int .ic{position:relative;width:15px;height:15px}
.wg-int .ic svg{position:absolute;inset:0;transition:opacity .2s,transform .35s var(--spring)}
.wg-int .ic svg:last-child{opacity:0}
.wg-int .ck{stroke-dasharray:24;stroke-dashoffset:24;transition:stroke-dashoffset .38s var(--ease) .08s}
.wg-int.on{background:#F8F8F8;color:#0A0A0A}
.wg-int.on .ic svg:first-child{opacity:0;transform:scale(.4) rotate(-40deg)}
.wg-int.on .ic svg:last-child{opacity:1}
.wg-int.on .ck{stroke-dashoffset:0}
.wg-int.pop{animation:wgPop .45s var(--spring)}
@keyframes wgPop{40%{transform:scale(1.08)}}
.wg-root[data-ap="tinted"] .wg-int{color:var(--tint)}.wg-root[data-ap="tinted"] .wg-int.on{background:var(--tint);color:#1E1400}
.wg-pass .wg-top{align-items:flex-start}
.wg-pass .wg-ttl{margin-top:0;font-size:19px}
.wg-pmark{display:inline-flex;align-items:center;gap:5px;font:700 12px var(--cond);letter-spacing:2px;color:var(--ink2);padding-top:3px}
.wg-paper{position:relative;margin-top:12px;flex:1;border-radius:14px;padding:10px 10px 8px;background:var(--paper);color:var(--pink);overflow:hidden;box-shadow:inset 0 0 0 .5px rgba(0,0,0,.08),0 4px 14px rgba(0,0,0,.18)}
.wg-paper::before{content:"";position:absolute;inset:0;background:repeating-radial-gradient(circle at 110% -20%,transparent 0 9px,rgba(138,118,96,.09) 9px 10px);pointer-events:none}
.wg-root[data-ap="clear"] .wg-paper,.wg-root[data-ap="tinted"] .wg-paper{box-shadow:inset 0 0 0 .6px rgba(255,255,255,.25)}
.wg-root[data-ap="clear"] .wg-paper::before,.wg-root[data-ap="tinted"] .wg-paper::before{opacity:.35}
.wg-paper-hd{position:relative;display:flex;justify-content:space-between;font:700 12px var(--sys);letter-spacing:.4px;color:var(--pink2);padding:0 4px}
.wg-paper-hd span:first-child{font-family:var(--cond);letter-spacing:2.4px}
.wg-sgrid{position:relative;display:grid;grid-template-columns:repeat(3,1fr);gap:4px 6px;margin-top:6px}
.wg-st{position:relative;display:flex;flex-direction:column;align-items:center;gap:1px}
.wg-st b{font:700 12px var(--sys);color:var(--pink);margin-top:1px}
.wg-st span{font:600 12px var(--cond);letter-spacing:.6px;color:var(--pink2)}
.wg-st .new{position:absolute;right:10px;top:-2px;font:800 12px/1 var(--cond);font-style:normal;letter-spacing:1px;padding:3px 5px 2px;border-radius:6px;background:var(--seal);color:var(--sealg)}
.wg-seal .sf{fill:var(--seal)}.wg-seal .so{fill:none;stroke:var(--seal)}.wg-seal .sl{fill:none;stroke:var(--sealg)}
.wg-seal .sg{font:700 52px "Songti SC","STSong","Noto Serif SC",serif;fill:var(--seal)}
.wg-seal.w .sg{fill:var(--sealg)}
.wg-seal{opacity:.94}
.wg-pfoot{display:flex;align-items:center;gap:10px;margin-top:11px;font:600 12px var(--sys);color:var(--ink2)}
.wg-pfoot .bar{flex:1;height:6px;border-radius:3px;background:var(--track);overflow:hidden}
.wg-pfoot .bar i{display:block;height:100%;border-radius:3px;background:var(--acc)}
.wg-pfoot b{font:800 14px var(--sysd);color:var(--ink)}
.wg-ghost{display:flex;flex-direction:column;align-items:center;justify-content:center;gap:8px;background:rgba(255,255,255,.06);border:1.5px dashed rgba(255,255,255,.35);box-shadow:none;color:#fff;font:600 13px var(--sys);animation:wgIn .45s var(--spring)}
.wg-ghost span{width:44px;height:44px;border-radius:22px;background:rgba(255,255,255,.16);display:grid;place-items:center}
@keyframes wgIn{from{transform:scale(.85);opacity:0}}
.wg-minus{position:absolute;left:-8px;top:-8px;width:28px;height:28px;border-radius:14px;border:0;background:rgba(60,60,64,.92);color:#fff;display:none;place-items:center;cursor:pointer;z-index:3;box-shadow:0 2px 6px rgba(0,0,0,.4)}
.wg-minus::before{content:"";position:absolute;inset:-8px}
.jiggle .wg-minus{display:grid}
.jiggle .wg:not(.wg-ghost),.jiggle .wg-ico{animation:wgJig .26s ease-in-out infinite alternate}
.jiggle .wg-slot:nth-child(2) .wg,.jiggle .wg-app:nth-child(even) .wg-ico{animation-delay:-.13s}
@keyframes wgJig{from{transform:rotate(-1.2deg)}to{transform:rotate(1.2deg)}}
.jiggle .wg-l .wg{animation-name:wgJigL}
@keyframes wgJigL{from{transform:rotate(-.5deg)}to{transform:rotate(.5deg)}}
.wg-apps{display:grid;grid-template-columns:repeat(4,1fr);padding:0 19px;margin:2px 0 16px}
.wg-app{display:flex;flex-direction:column;align-items:center;gap:6px;background:none;border:0;color:#fff;cursor:pointer;padding:0;min-height:44px}
.wg-app em{font:500 12px var(--sys);font-style:normal;text-shadow:0 1px 4px rgba(0,0,0,.6)}
.wg-ico{width:64px;height:64px;border-radius:15px;display:grid;place-items:center;color:#fff;box-shadow:0 6px 16px rgba(0,0,0,.3),inset 0 .5px 0 rgba(255,255,255,.3);transition:background .4s,color .4s}
.wg-ico.chein{background:radial-gradient(circle at 70% 20%,#2a3b66,#0B0D14 70%)}
.wg-ico.maps{background:linear-gradient(160deg,#3a4a3e,#1b2420);color:#7EE08A}
.wg-ico.cam{background:linear-gradient(160deg,#3a3a3e,#161618);color:#D8D8DC}
.wg-ico.wx{background:linear-gradient(160deg,#2C6FD6,#0E2A5C)}
.wg-ico.dk{background:linear-gradient(160deg,#2a2a2e,#151517);color:var(--dk)}
.wg-root[data-ap="clear"] .wg-ico{background:rgba(255,255,255,.08);color:#fff;backdrop-filter:blur(6px);-webkit-backdrop-filter:blur(6px);box-shadow:inset 0 0 0 .6px rgba(255,255,255,.42),inset 0 1px 1px rgba(255,255,255,.35)}
.wg-root[data-ap="tinted"] .wg-ico{background:rgba(242,196,109,.12);color:var(--tint);backdrop-filter:blur(6px);-webkit-backdrop-filter:blur(6px);box-shadow:inset 0 0 0 .6px rgba(242,196,109,.5)}
.wg-root[data-ap="clear"] .wg-ico svg,.wg-root[data-ap="tinted"] .wg-ico svg{filter:grayscale(1) brightness(1.6)}
.wg-root[data-ap="tinted"] .wg-ico svg{filter:grayscale(1) sepia(1) saturate(2.4) hue-rotate(-8deg) brightness(1.2)}
.wg-search{margin:6px auto 12px;width:max-content;display:flex;align-items:center;gap:5px;height:30px;padding:0 14px;border-radius:15px;font:600 13px var(--sys);color:#fff;background:rgba(255,255,255,.14);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px)}
.wg-dock{margin:0 10px;height:96px;border-radius:36px;display:flex;align-items:center;justify-content:space-around;padding:0 12px;background:rgba(255,255,255,.12);backdrop-filter:blur(20px) saturate(1.6);-webkit-backdrop-filter:blur(20px) saturate(1.6);box-shadow:inset 0 .6px 0 rgba(255,255,255,.35)}
/* annotation layer */
.wg-ann{display:none;position:absolute;left:6px;top:6px;z-index:4;max-width:calc(100% - 12px);padding:6px 8px;border-radius:10px;background:rgba(20,18,8,.86);border:1px solid #FFD60A;color:#FFF3B0;font:500 12px/1.35 var(--sys);pointer-events:none;flex-direction:column;gap:1px;text-align:left;backdrop-filter:blur(6px);-webkit-backdrop-filter:blur(6px)}
.wg-ann b{font:700 12px var(--mono);color:#FFD60A}
.wg-ann i{font-style:normal;color:rgba(255,243,176,.62);margin-right:5px}
.wg-ann em{font-style:normal;font-family:var(--mono)}
.wg-root.ann .wg-ann{display:flex}
.wg-root.ann .wg-slot>.wg,.wg-root.ann .wg-annable{outline:1.5px dashed #FFD60A;outline-offset:3px}
.wg-annable{position:relative}
.wg-ls .wg-ann,.wg-cc .wg-ann{font-size:13.5px;width:max-content;max-width:260px}.wg-ls .wg-ann b,.wg-cc .wg-ann b{font-size:13.5px}
.ls-circ .wg-ann{left:0;top:calc(100% + 6px)}
.ls-circ+.ls-circ .wg-ann{top:calc(100% + 96px)}
.ls-rwrap .wg-ann{left:auto;right:0;top:auto;bottom:calc(100% + 6px)}
.ls-date .wg-ann{left:50%;transform:translateX(-50%);top:auto;bottom:calc(100% + 4px)}
/* device frames */
.wg-sec{margin-top:8px}
.wg-dev{position:relative;display:block;margin:0 auto;border-radius:44px;overflow:hidden;background:#000;box-shadow:0 0 0 5px #121214,0 0 0 6px #3a3a3e,0 24px 60px rgba(0,0,0,.55);border:0;padding:0;color:#fff;text-align:left}
.wg-under{display:flex;justify-content:center;margin:16px 19px 4px}
.wg-under .seg{width:100%;margin:0}
.wg-under.row{align-items:center;justify-content:space-between;gap:12px;padding:10px 16px;border-radius:18px;background:rgba(18,18,22,.62);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);font:600 15px var(--sys)}
.wg-ls{width:364px;height:634px}
.wg-ls-in{position:absolute;left:0;top:0;width:402px;height:700px;transform:scale(.9055);transform-origin:0 0;font-family:var(--sys)}
.ls-wall{position:absolute;inset:0;background:url(assets/fe-night.jpg) 62% center/cover;filter:brightness(.72) saturate(1.1)}
.ls-wall::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.35),transparent 40%,rgba(0,0,0,.5))}
.ls-status{position:absolute;left:34px;right:28px;top:17px;display:flex;justify-content:space-between;align-items:center;font:600 15px var(--sys)}
.ls-status .r{display:inline-flex;gap:6px;align-items:center}
.ls-status .bat{width:25px;height:12px;border-radius:4px;border:1px solid rgba(255,255,255,.55);padding:1.5px;display:inline-block}
.ls-status .bat i{display:block;height:100%;width:80%;border-radius:2px;background:#fff}
.ls-island{position:absolute;left:50%;top:11px;width:124px;height:36px;border-radius:18px;background:#000;transform:translateX(-50%)}
.ls-lock{position:absolute;left:50%;top:58px;transform:translateX(-50%);opacity:.9}
.ls-date{position:absolute;left:0;right:0;top:84px;display:flex;justify-content:center;align-items:center;gap:8px;font:600 20px var(--sysd);text-shadow:0 1px 10px rgba(0,0,0,.3)}
.ls-inline{display:inline-flex;align-items:center;gap:3px;color:rgba(255,255,255,.88)}
.ls-clock{position:absolute;left:0;right:0;top:104px;text-align:center;font:700 112px/1 var(--sysd);letter-spacing:-3px;color:rgba(255,255,255,.93);text-shadow:0 2px 24px rgba(0,0,0,.25)}
.ls-acc{position:absolute;left:0;right:0;top:238px;display:flex;justify-content:center;gap:12px}
.ls-circ{position:relative;width:72px;height:72px;border-radius:50%;background:rgba(255,255,255,.14);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px)}
.ls-circ .lsr .tr{stroke:rgba(255,255,255,.28)}.ls-circ .lsr .pr{stroke:#fff}
.ls-circ .c b{font:700 17px/1 var(--sysd);color:#fff}
.ls-circ .c small{font:600 13.5px var(--sys);color:rgba(255,255,255,.75);margin-top:2px}
.ls-circ .c svg{margin-bottom:1px}
.ls-rwrap{width:160px;height:72px}
.ls-rect{width:160px;height:72px;display:flex;flex-direction:column;justify-content:center;gap:2px;color:#fff;cursor:pointer}
.ls-rect .h{display:inline-flex;align-items:center;gap:4px;font:700 13.5px var(--sys);color:rgba(255,255,255,.8)}
.ls-rect b{font:700 17px/1.2 var(--sysd);white-space:nowrap}
.ls-rect b em,.ls-rect .s em{font-style:normal}
.ls-rect .s{display:flex;align-items:center;gap:6px;font:600 13px var(--sys);color:rgba(255,255,255,.8)}
.ls-rect .bar{flex:1;height:5px;border-radius:3px;background:rgba(255,255,255,.3);overflow:hidden;display:block}
.ls-rect .bar i{display:block;height:100%;background:#fff;border-radius:3px}
.ls-notif{position:absolute;left:12px;right:12px;bottom:120px;display:flex;align-items:center;gap:10px;padding:12px 14px;border-radius:24px;background:rgba(40,40,44,.5);backdrop-filter:blur(20px) saturate(1.6);-webkit-backdrop-filter:blur(20px) saturate(1.6)}
.ls-notif .ic{width:38px;height:38px;border-radius:10px;background:radial-gradient(circle at 70% 20%,#2a3b66,#0B0D14 70%);display:grid;place-items:center;flex:0 0 auto}
.ls-notif div{flex:1;min-width:0}.ls-notif b{display:block;font:700 15px var(--sys)}.ls-notif span{display:block;font:500 15px var(--sys);color:rgba(255,255,255,.88);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.ls-notif em{font:500 13px var(--sys);font-style:normal;color:rgba(255,255,255,.6);align-self:flex-start}
.ls-btn{position:absolute;bottom:44px;width:50px;height:50px;border-radius:25px;display:grid;place-items:center;background:rgba(40,40,44,.5);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px)}
.ls-btn.l{left:46px}.ls-btn.r{right:46px}
.ls-home{position:absolute;left:50%;bottom:9px;width:140px;height:5px;border-radius:3px;background:#fff;transform:translateX(-50%)}
/* StandBy (landscape 874×402 → 364 wide) */
.wg-sbwrap{width:364px;margin:0 auto}
.wg-sb{width:364px;height:167px;border-radius:26px;cursor:zoom-in}
.wg-sb .sb-in{transform:scale(.41648);transform-origin:0 0}
.sb-in{position:absolute;left:0;top:0;width:874px;height:402px;background:#000;display:flex;gap:26px;padding:30px 36px;font-family:var(--sys);color:#fff;transition:filter .6s}
.sb-in.night{filter:grayscale(1) brightness(.78) contrast(1.2)}
.sb-red{display:none;position:absolute;inset:0;background:#FF1E0A;mix-blend-mode:multiply;pointer-events:none;z-index:1}
.sb-in.night+.sb-red{display:block}
.sb-w{flex:1;border-radius:40px;background:linear-gradient(160deg,var(--s1),var(--s2));position:relative;overflow:hidden;padding:26px 30px}
.wg-root[data-ap="dark"] .sb-w,.sb-in.night .sb-w{background:#141416}
.wg-root[data-ap="clear"] .sb-w{background:rgba(255,255,255,.08)}
.wg-root[data-ap="tinted"] .sb-w{background:rgba(242,196,109,.12);color:var(--tint)}
.sb-hd{display:flex;align-items:baseline;justify-content:space-between}
.sb-hd b{font:800 32px var(--sysd)}.sb-hd span{font:600 22px var(--sys);opacity:.75}
.sb-grid{display:grid;grid-template-columns:repeat(3,1fr);gap:4px 10px;margin-top:12px}
.sb-grid div{display:flex;flex-direction:column;align-items:center;gap:2px}
.sb-grid span{font:700 20px var(--sys);opacity:.85}
.sb-w .wg-seal{--seal:#E8E2D6;--sealg:#141416}
.wg-root[data-ap="default"] .sb-in:not(.night) .wg-seal{--seal:#fff;--sealg:var(--s2)}
.sb-city{display:flex;align-items:center;justify-content:center}
.sb-city .sbr .tr{fill:none;stroke:rgba(255,255,255,.2)}.sb-city .sbr .pr{stroke:var(--acc)}
.sb-in.night .sb-city .sbr .pr{stroke:#fff}
.sb-city .c b{font:800 64px/1 var(--sysd);letter-spacing:-1px}.sb-city .c b small{font-size:30px;margin-left:2px}
.sb-city .c span{font:600 22px var(--sys);opacity:.85;margin-top:8px}.sb-city .c em{font:600 18px var(--sys);font-style:normal;opacity:.6;margin-top:4px}
.wg-sbf{position:absolute;inset:0;z-index:90;background:#000;cursor:zoom-out;opacity:0;transition:opacity .25s}
.wg-sbf.on{opacity:1}
.wg-sbf .sb-in{left:50%;top:50%;margin:-201px 0 0 -437px;transform:rotate(90deg);border-radius:0}
.wg-sbf .hint{position:absolute;z-index:2;left:50%;bottom:22px;transform:translateX(-50%);font:600 12px var(--sys);color:rgba(255,255,255,.55);white-space:nowrap}
/* Control Center */
.wg-cc{width:364px;height:466px;border-radius:44px}
.wg-cc-in{position:absolute;left:0;top:0;width:402px;height:515px;transform:scale(.9055);transform-origin:0 0}
.cc-wall{position:absolute;inset:0;background:url(assets/roam-journey/home-hero-fog.jpg) center/cover;filter:blur(30px) brightness(.45) saturate(1.3);transform:scale(1.2)}
.cc-grid{position:absolute;left:28px;right:28px;top:40px;display:grid;grid-template-columns:repeat(4,74px);grid-auto-rows:74px;gap:16px}
.cc-m{border-radius:24px;background:rgba(255,255,255,.12);backdrop-filter:blur(20px) saturate(1.6);-webkit-backdrop-filter:blur(20px) saturate(1.6);box-shadow:inset 0 .6px 0 rgba(255,255,255,.3);color:#fff;border:0;display:grid;place-items:center;font-family:var(--sys)}
.cc-conn{grid-column:1/3;grid-row:1/3;border-radius:32px;grid-template-columns:1fr 1fr;padding:14px;gap:10px}
.cc-c{width:58px;height:58px;border-radius:29px;display:grid;place-items:center;background:rgba(255,255,255,.16)}
.cc-c.on{background:var(--on)}
.cc-np{grid-column:3/5;grid-row:1/3;border-radius:32px;display:flex;flex-direction:column;align-items:flex-start;justify-content:space-between;padding:18px}
.cc-np .art{width:44px;height:44px;border-radius:10px;background:rgba(255,255,255,.14)}
.cc-np b{font:600 15px var(--sys);color:rgba(255,255,255,.75)}
.cc-np .ctl{display:flex;gap:22px;align-items:center;align-self:center;opacity:.6}
.cc-focus{grid-column:1/3;border-radius:37px;display:flex;align-items:center;justify-content:flex-start;gap:10px;padding:0 20px}
.cc-focus b{font:600 15px var(--sys)}
.cc-sl{grid-row:span 2;border-radius:30px;position:relative;overflow:hidden;align-items:end;padding-bottom:16px}
.cc-sl i{position:absolute;left:0;right:0;bottom:0;background:#fff}
.cc-sl svg{position:relative;color:#8E8E93}
.cc-sl.b{grid-column:3}.cc-sl.v{grid-column:4}
.cc-1{border-radius:37px}
.cc-1.a{grid-column:1}.cc-1.b2{grid-column:2}
.cc-roamw{grid-column:1/3}
.cc-roam{width:100%;height:100%;border-radius:37px;display:flex;align-items:center;gap:10px;padding:0 10px;cursor:pointer;justify-content:flex-start;text-align:left;transition:background .35s}
.cc-roam .ic{width:50px;height:50px;border-radius:25px;display:grid;place-items:center;background:rgba(255,255,255,.18);flex:0 0 auto;transition:background .35s,color .35s,transform .35s var(--spring)}
.cc-roam .tx{min-width:0;white-space:nowrap}.cc-roam .tx b{display:block;font:700 15px var(--sys)}.cc-roam .tx span{display:block;font:600 12px var(--sys);color:rgba(255,255,255,.7);font-variant-numeric:tabular-nums}
.cc-roam.on .ic{background:#3FB6A8;color:#fff}
.cc-roam:active .ic,.cc-roam1:active{transform:scale(.9)}
.cc-roam1{cursor:pointer;transition:background .35s,transform .3s var(--spring)}
.cc-roam1.on{background:#3FB6A8}
.cc-1.t{grid-column:4}
.wg-cc .wg-ann{left:0;top:auto;bottom:calc(100% + 6px)}
/* edit sheet */
.wg-edit{padding:22px 18px 18px}
.wg-edit-hd{display:flex;align-items:center;gap:12px;margin-bottom:16px}
.wg-edit-hd .ic{width:44px;height:44px;border-radius:11px;background:radial-gradient(circle at 70% 20%,#2a3b66,#0B0D14 70%);display:grid;place-items:center;color:#fff}
.wg-edit-hd b{display:block;font:700 19px var(--sysd)}.wg-edit-hd span{font-size:13px;color:var(--ink2)}
.wg-edit-row{margin-bottom:14px}
.wg-edit-row>b{display:block;font:600 13px var(--sys);color:var(--ink2);margin:0 4px 8px}
.wg-edit-row .seg{margin:0}
.wg-edit-note{font-size:12.5px;color:var(--ink3);line-height:1.5;margin:4px 4px 16px}
@media (prefers-reduced-motion: reduce){.wg-root,.wg-here::after,.jiggle .wg,.jiggle .wg-ico,.wg-int.pop{animation:none!important;transition:none!important}}
.phone.reduce-motion .wg-here::after,.phone.reduce-motion .jiggle .wg,.phone.reduce-motion .jiggle .wg-ico{animation:none!important}
`;
  document.head.appendChild(css);

  /* shared ink filter for the seals */
  const INK = '<svg width="0" height="0" style="position:absolute" aria-hidden="true"><filter id="wg-ink" x="-6%" y="-6%" width="112%" height="112%"><feTurbulence type="fractalNoise" baseFrequency="1.1" numOctaves="2" seed="7" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale="3.2" xChannelSelector="R" yChannelSelector="G" result="d"/><feComponentTransfer in="n" result="sp"><feFuncA type="discrete" tableValues="1 1 1 1 1 0 1 1"/></feComponentTransfer><feComposite in="d" in2="sp" operator="in"/></filter></svg>';

  /* ---------------- edit sheet (AppIntentConfiguration parameters) ---------------- */
  const EDIT = {
    city: [['区域', ['跟随定位', '徐汇', '黄浦', '静安'], 1], ['显示', ['百分比', '已点亮街区'], 0]],
    streak: [['一周开始于', ['周一', '周日'], 0]],
    event: [['俱乐部', ['外滩夜行俱乐部', '全部俱乐部'], 0], ['倒计时', ['显示', '隐藏'], 0]],
    passport: [['城市', ['上海', '全部城市'], 0], ['印章', ['最新 6 枚', '稀有优先'], 0]],
  };
  const famName = (k) => ({ city: '城瘾 · 小', streak: '城瘾 · 小', event: '城瘾 · 中', passport: '城瘾 · 大' }[k] || '城瘾');

  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, { dawn: P.stateNames.dawn || '黎明', day: P.stateNames.day || '白天', dusk: P.stateNames.dusk || '黄昏', night: P.stateNames.night || '夜晚', clear: P.stateNames.clear || '透明', tinted: P.stateNames.tinted || '着色', annotated: P.stateNames.annotated || '标注' });

  /* ---------------- page ---------------- */
  P.page({
    id: 'widgets-gallery', title: '小组件', area: '我的', route: null,
    states: ['normal', 'dawn', 'dusk', 'night', 'clear', 'tinted', 'annotated'],
    nav: () => ({ right: [`<button class="glass-btn wg-annbtn${S.ann ? ' on' : ''}" data-wg-ann aria-pressed="${S.ann}">标注</button>`] }),
    sheets: {
      'wg-edit': () => {
        const k = S.editing; const rows = EDIT[k] || EDIT.city;
        return { pop: true, html: `<div class="wg-edit"><div class="wg-edit-hd"><span class="ic">${logo(24)}</span><div><b>${esc(NAMES[k])}</b><span>${esc(famName(k))}</span></div></div>
          ${rows.map(([t, opts, sel]) => `<div class="wg-edit-row"><b>${esc(t)}</b>${P.ui.seg(opts, sel, null, 'segmented')}</div>`).join('')}
          <button class="btn primary" data-close>完成</button></div>` };
      },
    },
    render: ({ state }) => {
      if (SKIES.includes(state)) S.sky = state;
      if (state === 'normal') { S.sky = 'day'; S.ap = 'default'; }
      if (state === 'clear' || state === 'tinted') S.ap = state;
      if (state === 'annotated') S.ann = true;
      const skyIx = SKIES.indexOf(S.sky); const apIx = APS.indexOf(S.ap);
      return `<div class="wg-root${S.ann ? ' ann' : ''}" data-sky="${S.sky}" data-ap="${S.ap}">${INK}
        <div class="wg-wall" aria-hidden="true"><i></i></div>
        <div class="wg-ctl">
          <div class="wg-cap"><span>天色</span><span>跟随日出日落自动切换</span></div>
          <div data-wg-sky>${P.ui.seg(['黎明', '白天', '黄昏', '夜晚'], skyIx, null, 'segmented')}</div>
          <div class="wg-cap"><span>外观 · iOS 26</span></div>
          <div data-wg-ap>${P.ui.seg(['默认', '深色', '透明', '着色'], apIx, null, 'segmented')}</div>
        </div>
        ${homeScreen()}${lockScreen()}${standby()}${control()}
      </div>`;
    },
    bind: (root) => {
      const R = root.querySelector('.wg-root'); if (!R) return;
      const tb = document.getElementById('tabbar'); if (tb) tb.classList.add('hide');
      const phone = document.getElementById('phone');
      const buzz = (ms) => { try { (window.Proto && window.Proto.haptic ? window.Proto.haptic((Array.isArray(ms) ? 'success' : (ms >= 20 ? 'rigid' : ms >= 12 ? 'medium' : 'light'))) : 0); } catch (_) { /* haptics only — no sound */ } };

      // live retint: sky + appearance
      root.querySelectorAll('[data-wg-sky] button').forEach((b) => b.addEventListener('click', () => { S.sky = SKIES[+b.dataset.p]; R.dataset.sky = S.sky; buzz(8); }));
      root.querySelectorAll('[data-wg-ap] button').forEach((b) => b.addEventListener('click', () => { S.ap = APS[+b.dataset.p]; R.dataset.ap = S.ap; buzz(8); }));
      root.querySelectorAll('[data-wg-rect] button').forEach((b) => b.addEventListener('click', () => { S.rect = +b.dataset.p; const r = root.querySelector('[data-ls-rect]'); if (r) r.outerHTML = lockRect(); }));

      // live clocks: countdown (Text(.timer)), next-stop distance, roam timer
      const tick = setInterval(() => {
        if (!root.isConnected) { clearInterval(tick); return; }
        const t = timer(); root.querySelectorAll('[data-wg-timer]').forEach((e) => { if (e.textContent !== t) e.textContent = t; });
        const d = String(dist()); root.querySelectorAll('[data-wg-dist]').forEach((e) => { if (e.textContent !== d) e.textContent = d; });
        if (S.roam) root.querySelectorAll('[data-wg-roamsub]').forEach((e) => { e.textContent = roamSub(); });
      }, 1000);

      // long-press → lift + Revolut action sheet; the click that follows is eaten
      let lp = null; let eat = 0;
      const menu = (k) => {
        S.editing = k; buzz(18);
        P.openActionSheet({ title: wname(k), items: [
          { t: '编辑小组件', 'wg-edit': k },
          { t: '编辑主屏幕', 'wg-jiggle': '1' },
          { t: '移除小组件', destructive: true, dialog: { title: rmTitle(k), msg: '移除后主屏幕不再显示，你的印章和进度不受影响。', ok: '移除', cancel: '取消', danger: true, then: { 'wg-rm': k } } },
        ] });
      };
      root.addEventListener('pointerdown', (e) => {
        const w = e.target.closest('[data-wg-k]'); if (!w || e.target.closest('[data-wg-int]') || S.jiggle) return;
        w.classList.add('pressing');
        lp = { w, x: e.clientX, y: e.clientY, t: setTimeout(() => { w.classList.remove('pressing'); w.classList.add('lifted'); eat = Date.now(); lp = null; setTimeout(() => { w.classList.remove('lifted'); menu(w.dataset.wgK); }, 160); }, 480) };
      });
      const cancel = () => { if (lp) { clearTimeout(lp.t); lp.w.classList.remove('pressing'); lp = null; } };
      root.addEventListener('pointermove', (e) => { if (lp && (Math.abs(e.clientX - lp.x) > 8 || Math.abs(e.clientY - lp.y) > 8)) cancel(); });
      root.addEventListener('pointerup', cancel); root.addEventListener('pointercancel', cancel);
      root.addEventListener('contextmenu', (e) => { if (e.target.closest('[data-wg-k]')) e.preventDefault(); });
      root.addEventListener('keydown', (e) => { const w = e.target.closest && e.target.closest('[data-wg-k]'); if (!w) return; if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); P.nav.push(TAP[w.dataset.wgK]); } else if (e.key === 'ContextMenu' || (e.shiftKey && e.key === 'F10')) { e.preventDefault(); menu(w.dataset.wgK); } });

      root.addEventListener('click', (e) => {
        if (Date.now() - eat < 500 && e.target.closest('[data-wg-k]')) { e.stopPropagation(); e.preventDefault(); return; }
        if (S.jiggle && e.target.closest('[data-wg-k],.wg-app')) { e.stopPropagation(); e.preventDefault(); return; }
        const t = e.target;
        // App Intent button: toggles in place, never opens the app
        const ib = t.closest('[data-wg-int]');
        if (ib) {
          e.stopPropagation(); e.preventDefault();
          S.interested = !S.interested; buzz(S.interested ? [10, 40, 16] : 8);
          ib.classList.toggle('on', S.interested); ib.setAttribute('aria-pressed', String(S.interested));
          ib.querySelector('.t').textContent = S.interested ? '已感兴趣' : '感兴趣';
          ib.classList.remove('pop'); void ib.offsetWidth; ib.classList.add('pop');
          const n = root.querySelector('[data-wg-n]'); if (n) n.textContent = String(S.interestedN + (S.interested ? 1 : 0));
          return;
        }
        if (t.closest('[data-wg-ann]')) {
          S.ann = !S.ann; R.classList.toggle('ann', S.ann);
          const b = t.closest('[data-wg-ann]'); b.classList.toggle('on', S.ann); b.setAttribute('aria-pressed', String(S.ann)); return;
        }
        const rb = t.closest('[data-wg-roam]');
        if (rb) {
          S.roam = !S.roam; S.roamAt = Date.now(); buzz(S.roam ? [12, 30, 12] : 8);
          root.querySelectorAll('[data-wg-roam]').forEach((x) => { x.classList.toggle('on', S.roam); x.setAttribute('aria-pressed', String(S.roam)); const bb = x.querySelector('.tx b'); if (bb) bb.textContent = S.roam ? '正在漫游' : '开始漫游'; });
          root.querySelectorAll('[data-wg-roamsub]').forEach((x) => { x.textContent = roamSub(); });
          return;
        }
        const nb = t.closest('[data-wg-night]');
        if (nb) { S.night = !S.night; nb.classList.toggle('on', S.night); nb.setAttribute('aria-pressed', String(S.night)); root.querySelectorAll('.sb-in').forEach((x) => x.classList.toggle('night', S.night)); return; }
        if (t.closest('[data-wg-sb]')) { openStandby(R, phone); return; }
        const mb = t.closest('[data-wg-minus]');
        if (mb) { e.stopPropagation(); askRemove(mb.dataset.wgMinus); return; }
        const rs = t.closest('[data-wg-restore]');
        if (rs) { e.stopPropagation(); restore(root, rs.dataset.wgRestore); return; }
        if (t.closest('[data-wg-done]')) { setJiggle(root, false); }
      });
    },
  });

  function askRemove(k) {
    P.openDialog({ title: rmTitle(k), msg: '移除后主屏幕不再显示，你的印章和进度不受影响。', ok: '移除', cancel: '取消', danger: true, then: { 'wg-rm': k } });
  }
  const pageRoot = () => document.querySelector('#stack > .screen[data-page="widgets-gallery"]:last-child');
  function remove(k) {
    const root = pageRoot(); S.removed[k] = true; if (!root) return;
    const sl = root.querySelector(`.wg-slot[data-wg="${k}"]`); const w = sl && sl.querySelector('.wg');
    const swap = () => { if (sl) sl.outerHTML = slot(k, sl.classList.contains('wg-l') ? 'l' : sl.classList.contains('wg-m') ? 'm' : 's'); };
    if (w) { w.classList.add('gone'); setTimeout(swap, 320); } else swap();
  }
  function restore(root, k) {
    delete S.removed[k];
    const sl = root.querySelector(`.wg-slot[data-wg="${k}"]`); if (!sl) return;
    sl.outerHTML = slot(k, sl.classList.contains('wg-l') ? 'l' : sl.classList.contains('wg-m') ? 'm' : 's');
    const w = root.querySelector(`.wg-slot[data-wg="${k}"] .wg`); if (w) w.style.animation = 'wgIn .5s var(--spring)';
  }
  function setJiggle(root, on) {
    S.jiggle = on; const h = root.querySelector('.wg-home'); if (!h) return;
    h.classList.toggle('jiggle', on); const d = h.querySelector('[data-wg-done]'); if (d) d.hidden = !on;
  }
  function openStandby(R, phone) {
    const o = document.createElement('div');
    o.className = 'wg-sbf wg-root'; o.dataset.sky = R.dataset.sky; o.dataset.ap = R.dataset.ap;
    o.setAttribute('role', 'dialog'); o.setAttribute('aria-label', '待机 · 横屏');
    o.innerHTML = `${standbyInner()}<i class="sb-red" aria-hidden="true"></i><span class="hint">轻点任意处返回</span>`;
    phone.appendChild(o);
    const sb = o.querySelector('.sb-in');
    const reduce = window.matchMedia('(prefers-reduced-motion: reduce)').matches || phone.classList.contains('reduce-motion');
    requestAnimationFrame(() => o.classList.add('on'));
    if (!reduce && sb.animate) sb.animate([{ transform: 'rotate(0deg) scale(.42)' }, { transform: 'rotate(96deg) scale(1.01)', offset: 0.72 }, { transform: 'rotate(90deg) scale(1)' }], { duration: 700, easing: 'cubic-bezier(.3,1.1,.4,1)' });
    o.addEventListener('click', () => {
      o.classList.remove('on');
      if (!reduce && sb.animate) sb.animate([{ transform: 'rotate(90deg) scale(1)' }, { transform: 'rotate(0deg) scale(.42)' }], { duration: 380, easing: 'cubic-bezier(.4,0,.2,1)', fill: 'forwards' });
      setTimeout(() => o.remove(), reduce ? 0 : 380);
    });
  }

  // action-sheet / dialog buttons live outside the page: catch our own data-wg-* actions in the capture phase
  document.addEventListener('click', (e) => {
    const t = e.target.closest && e.target.closest('[data-wg-edit],[data-wg-jiggle],[data-wg-rm]'); if (!t) return;
    e.stopPropagation(); e.preventDefault();
    P.closeOverlays();
    if (t.dataset.wgEdit) { S.editing = t.dataset.wgEdit; setTimeout(() => P.openSheet('wg-edit', false, false, true), 280); return; }
    if (t.dataset.wgJiggle) { const r = pageRoot(); if (r) setJiggle(r, true); return; }
    if (t.dataset.wgRm) { remove(t.dataset.wgRm); P.toast('已移除 · 轻点空位可重新添加'); }
  }, true);
})(window.Proto);
