/* gameplay lane · shared runtime: looks (星尘 / 纸本 / 末世 / 城市 / 圣诞), delegated game actions, map + dice helpers and
   the lane stylesheet (all classes prefixed .gameplay-). Ported from chengyin design/prototype-web (src/world/*),
   design/mist-monopoly-prototypes (city-monopoly, mist) and the mini-program pages under /pages/play/*. */
(function (P) {
  'use strict';
  const GP = (P.gp = P.gp || {});
  const esc = P.esc;

  /* ---------- looks: families × palettes (panel.js / palettes.js of the game prototype) ---------- */
  GP.LOOKS = [['stardust', '星尘'], ['paper', '纸本'], ['survival', '末世'], ['cyber', '城市']];
  GP.PALS = [['default', '黑'], ['blue', '松绿'], ['red', '红'], ['yellow', '黄'], ['white', '白'], ['xmas', '圣诞']];
  GP.PAL_LABELS = { paper: { white: '宣纸', red: '红格信笺', yellow: '旧纸', blue: '牛皮纸', default: '乌金笺' }, survival: { yellow: '晴', blue: '雪', default: '雷暴', red: '沙尘暴', white: '雾' }, cyber: { white: '白天', blue: '阴天', red: '黎明', yellow: '黄昏', default: '夜晚' } };
  GP.PAL_ORDER = { stardust: ['default', 'blue', 'red', 'yellow', 'white'], paper: ['white', 'red', 'yellow', 'blue', 'default'], survival: ['yellow', 'blue', 'default', 'red', 'white'], cyber: ['white', 'blue', 'red', 'yellow', 'default'] };
  GP.PAL_HEAD = { stardust: '配色', paper: '纸', survival: '天气', cyber: '时段' };
  GP.FONTS = [['hand', '手写', "'Kaiti SC','STKaiti','KaiTi',serif"], ['song', '宋体', "'Songti SC','STSong','SimSun',serif"], ['kai', '楷体', "'Kaiti SC','STKaiti',serif"], ['hei', '黑体', 'var(--sys)'], ['mono', '等宽', 'var(--mono)']];
  GP.BGS = [['auto', '跟随外观'], ['cover', '主题封面'], ['map', '城市地图'], ['plain', '纯色']];
  const FAM_OF = { STARDUST: 'stardust', PAPER: 'paper', SURVIVAL: 'survival', CYBER: 'cyber' };
  GP.famOf = (look) => FAM_OF[(look && look.style) || 'STARDUST'] || 'stardust';
  GP.palLabel = (fam, pal) => (GP.PAL_LABELS[fam] || {})[pal] || (GP.PALS.find((x) => x[0] === pal) || ['', pal])[1];
  GP.famLabel = (fam) => (GP.LOOKS.find((x) => x[0] === fam) || ['', '星尘'])[1];

  /* palette tokens per family: [bg, card, ink, ink2, accent, buttonBg, buttonInk, line] */
  const T = {
    stardust: { default: ['#05060A', 'rgba(255,255,255,.07)', '#F4F1EA', 'rgba(244,241,234,.62)', '#F2E6CF', '#F4F1EA', '#0A0A0A'], blue: ['#04110E', 'rgba(140,220,190,.08)', '#EAF5F0', 'rgba(234,245,240,.6)', '#7FD6B4', '#EAF5F0', '#05211A'], red: ['#12060A', 'rgba(255,140,140,.08)', '#F8ECEC', 'rgba(248,236,236,.6)', '#FF7A7A', '#F8ECEC', '#2A0A0A'], yellow: ['#0E0B03', 'rgba(255,214,10,.08)', '#F8F2DE', 'rgba(248,242,222,.6)', '#FFD60A', '#FFD60A', '#1A1400'], white: ['#F4F3F0', 'rgba(0,0,0,.05)', '#111', 'rgba(0,0,0,.55)', '#111', '#111', '#F4F3F0'], xmas: ['#1A2550', 'rgba(255,255,255,.08)', '#F4F6FC', '#AEB8D6', '#F2CC6B', '#F2E6CF', '#1A2550'] },
    paper: { white: ['#F3EEE3', 'rgba(60,40,20,.06)', '#2B2219', 'rgba(43,34,25,.6)', '#9B2D20', '#2B2219', '#F3EEE3'], red: ['#F6ECE4', 'rgba(155,45,32,.07)', '#3A1F18', 'rgba(58,31,24,.6)', '#B23A2A', '#B23A2A', '#FFF6EE'], yellow: ['#EADBB8', 'rgba(80,60,20,.08)', '#33270F', 'rgba(51,39,15,.62)', '#8A5A12', '#33270F', '#EADBB8'], blue: ['#D9C29A', 'rgba(70,45,15,.09)', '#2F2210', 'rgba(47,34,16,.62)', '#6B3E12', '#2F2210', '#E8D6B4'], default: ['#17130E', 'rgba(230,200,140,.08)', '#EBDDBF', 'rgba(235,221,191,.6)', '#D9A441', '#D9A441', '#17130E'] },
    survival: { yellow: ['#1B1A12', 'rgba(229,190,70,.08)', '#EFE6C8', 'rgba(239,230,200,.6)', '#E0B23A', '#E0B23A', '#1B1A12'], blue: ['#101820', 'rgba(200,225,245,.08)', '#E6EEF5', 'rgba(230,238,245,.6)', '#9CC6E8', '#E6EEF5', '#101820'], default: ['#0F1011', 'rgba(255,255,255,.06)', '#E7E3D8', 'rgba(231,227,216,.6)', '#D7A63A', '#D7A63A', '#0F1011'], red: ['#1E120B', 'rgba(230,140,80,.08)', '#F1E0CF', 'rgba(241,224,207,.6)', '#E0834A', '#E0834A', '#1E120B'], white: ['#2A2C2E', 'rgba(255,255,255,.08)', '#ECECEA', 'rgba(236,236,234,.62)', '#C9CCCF', '#ECECEA', '#2A2C2E'] },
    cyber: { white: ['#E9EDF2', 'rgba(10,20,40,.06)', '#0B1020', 'rgba(11,16,32,.6)', '#0A84FF', '#0B1020', '#F5E50A'], blue: ['#0D1520', 'rgba(120,180,255,.08)', '#E4EEFA', 'rgba(228,238,250,.6)', '#5AC8FA', '#5AC8FA', '#0D1520'], red: ['#170C14', 'rgba(255,90,140,.08)', '#F9E6EE', 'rgba(249,230,238,.6)', '#FF5A8C', '#FF5A8C', '#170C14'], yellow: ['#16120A', 'rgba(255,170,40,.08)', '#FFF1D6', 'rgba(255,241,214,.6)', '#FFAA28', '#FFAA28', '#16120A'], default: ['#0A0A0C', 'rgba(255,255,255,.06)', '#F2F2F2', 'rgba(242,242,242,.6)', '#F5E50A', '#F5E50A', '#0A0A0C'] },
  };
  GP.tokens = (fam, pal) => { const f = T[fam] || T.stardust; return f[pal] || f[Object.keys(f)[0]]; };
  GP.defaultPal = (fam) => (GP.PAL_ORDER[fam] || ['default'])[fam === 'stardust' ? 0 : 4] || 'default';
  /* current look the player picked (theme picker / editor); memory first, localStorage only as a convenience */
  let saved = null;
  try { saved = JSON.parse(localStorage.getItem('gameplay-look') || 'null'); } catch (_) { saved = null; }
  GP.look = Object.assign({ fam: 'stardust', pal: 'default', font: 'hand', bg: 'auto', size: 17, theme: 0 }, saved || {});
  GP.saveLook = () => { try { localStorage.setItem('gameplay-look', JSON.stringify(GP.look)); } catch (_) { /* private mode */ } };
  GP.lookStyle = (lk) => {
    const l = lk || GP.look; const t = GP.tokens(l.fam, l.pal);
    const font = (GP.FONTS.find((f) => f[0] === l.font) || GP.FONTS[0])[2];
    return `--gp-bg:${t[0]};--gp-card:${t[1]};--gp-ink:${t[2]};--gp-ink2:${t[3]};--gp-acc:${t[4]};--gp-btn:${t[5]};--gp-btn-ink:${t[6]};--gp-font:${font};--gp-size:${l.size || 17}px`;
  };
  GP.lookClass = (lk) => { const l = lk || GP.look; return `gameplay-look gameplay-fam-${l.fam} gameplay-pal-${l.pal} gameplay-bg-${l.bg || 'auto'}`; };

  /* ---------- theme data helpers ---------- */
  GP.themes = () => P.data.gpThemes || [];
  GP.theme = (i) => GP.themes()[i == null ? GP.look.theme || 0 : i] || GP.themes()[0];
  GP.stops = (th) => Object.entries(th.nodes).map(([id, n]) => Object.assign({ id }, n)).sort((a, b) => a.num - b.num);
  GP.chapterStops = (th, ci) => { const c = th.chapters[ci]; return GP.stops(th).filter((s) => String(s.chapter) === String(c.id)); };
  GP.cn = (n) => '零一二三四五六七八九十'[n] || String(n);

  /* ---------- delegated actions: data-gp="name" (works inside sheets, which have no bind hook) ---------- */
  const handlers = {};
  GP.on = (name, fn) => { handlers[name] = fn; };
  document.addEventListener('click', (e) => {
    const el = e.target.closest('[data-gp]');
    if (!el || !document.getElementById('phone').contains(el)) return;
    const fn = handlers[el.dataset.gp];
    if (!fn) return;
    e.preventDefault();
    try { fn(el, e); } catch (err) { console.error(err); }
  });
  GP.reduced = () => window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  GP.haptic = (kind) => { if (P.haptic) P.haptic(kind || 'light'); /* the real app plays a haptic here; the prototype shows a tiny pulse on the island */ const i = document.querySelector('.island'); if (!i || GP.reduced()) return; i.animate([{ transform: 'translateX(-50%) scale(1)' }, { transform: 'translateX(-50%) scale(1.06)' }, { transform: 'translateX(-50%) scale(1)' }], { duration: 220 }); };
  GP.top = () => { const s = document.querySelectorAll('#stack .screen'); return s[s.length - 1]; };
  GP.scope = (el, sel) => el.closest(sel || '.gameplay-kit');

  /* ---------- small builders ---------- */
  GP.btn = (label, attrs, kind) => `<button class="btn ${kind || 'primary'}"${attrs || ''}>${label}</button>`;
  GP.a = (o) => P.ui.attrs(o);
  GP.pill = (t, cls) => `<span class="gameplay-pill ${cls || ''}">${t}</span>`;
  GP.stat = (v, k) => `<div class="gameplay-stat"><b>${v}</b><span>${k}</span></div>`;

  /* stylised street map + route (SVG); pins: [{x,y,label,state}] in 0..100 coords */
  GP.map = (o) => {
    const pins = o.pins || [];
    const pts = pins.map((p) => `${p.x * 4},${p.y * 4}`).join(' ');
    const streets = o.streets !== false ? `<g stroke="rgba(255,255,255,.07)" stroke-width="7" fill="none" stroke-linecap="round"><path d="M-10 70 L420 40"/><path d="M-10 190 L420 160"/><path d="M-10 300 L420 290"/><path d="M60 -10 L90 420"/><path d="M190 -10 L170 420"/><path d="M320 -10 L340 420"/><path d="M-10 380 L420 330"/></g><g stroke="rgba(255,255,255,.035)" stroke-width="3" fill="none"><path d="M-10 120 L420 100"/><path d="M-10 240 L420 225"/><path d="M130 -10 L120 420"/><path d="M260 -10 L250 420"/></g>` : '';
    const done = o.done == null ? -1 : o.done;
    const route = pins.length > 1 ? `<polyline points="${pts}" fill="none" stroke="rgba(255,255,255,.22)" stroke-width="5" stroke-linejoin="round" stroke-linecap="round"/><polyline class="gameplay-route" points="${pins.slice(0, Math.max(done + 2, 1)).map((p) => `${p.x * 4},${p.y * 4}`).join(' ')}" fill="none" stroke="${o.color || 'var(--gp-acc,#F2E6CF)'}" stroke-width="5" stroke-linejoin="round" stroke-linecap="round"/>` : '';
    const pinEls = pins.map((p, i) => `<g class="gameplay-pin${i <= done ? ' done' : ''}${i === done + 1 ? ' next' : ''}" transform="translate(${p.x * 4} ${p.y * 4}) scale(${o.ps || 1})"${p.on ? GP.a(p.on) : ''}><circle r="${i === done + 1 ? 15 : 12}" fill="${i <= done ? (o.color || '#F2E6CF') : i === done + 1 ? '#0A84FF' : 'rgba(30,30,34,.92)'}" stroke="#fff" stroke-width="2"/><text y="4.5" text-anchor="middle" font-size="12" font-weight="700" fill="${i <= done ? '#111' : '#fff'}">${esc(p.label != null ? p.label : i + 1)}</text></g>`).join('');
    const bg = o.img ? `<image href="${o.img}" x="0" y="0" width="400" height="400" preserveAspectRatio="xMidYMid slice" opacity="${o.imgOpacity || 0.9}"/>` : `<rect width="400" height="400" fill="${o.bg || '#101318'}"/>`;
    const me = o.me ? `<g transform="translate(${o.me.x * 4} ${o.me.y * 4}) scale(${o.ps || 1})"><circle class="gameplay-pulse" r="10" fill="rgba(10,132,255,.35)"/><circle r="8" fill="#0A84FF" stroke="#fff" stroke-width="3"/></g>` : '';
    return `<svg class="gameplay-map ${o.cls || ''}" viewBox="0 0 400 400" preserveAspectRatio="xMidYMid slice" role="img" aria-label="${esc(o.label || '路线地图')}">${bg}${streets}${route}${o.extra || ''}${pinEls}${me}</svg>`;
  };
  /* the 一猫三主 route on its baked dark map (prototype map.js keeps the real streets; we keep the image + 8 projected pins) */
  GP.routePins = [{ x: 82, y: 22 }, { x: 70, y: 26 }, { x: 58, y: 34 }, { x: 46, y: 41 }, { x: 46, y: 55 }, { x: 52, y: 68 }, { x: 66, y: 74 }, { x: 80, y: 66 }];

  /* d20 / d6 (dice3d.js look: gold coin→gold gradient hexagon; d6 = white cube with pips) */
  GP.d20 = (n, cls) => `<div class="gameplay-d20 ${cls || ''}" data-n="${n == null ? 20 : n}"><svg viewBox="0 0 100 100" aria-hidden="true"><defs><linearGradient id="gpd20" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#F6C544"/><stop offset="1" stop-color="#DB8C1A"/></linearGradient></defs><polygon points="50,3 93,27 93,73 50,97 7,73 7,27" fill="url(#gpd20)" stroke="rgba(255,255,255,.35)" stroke-width="1.5"/><polygon points="50,22 76,66 24,66" fill="rgba(0,0,0,.12)" stroke="rgba(0,0,0,.22)"/><path d="M50 3 50 22M93 27 76 66M7 27 24 66M50 97 76 66M50 97 24 66M93 73 76 66M7 73 24 66M7 27 50 22 93 27" stroke="rgba(0,0,0,.22)" fill="none"/></svg><b>${n == null ? 20 : n}</b></div>`;
  const PIPS = { 1: [5], 2: [1, 9], 3: [1, 5, 9], 4: [1, 3, 7, 9], 5: [1, 3, 5, 7, 9], 6: [1, 3, 4, 6, 7, 9] };
  GP.d6 = (n) => `<div class="gameplay-d6" data-n="${n}">${[1, 2, 3, 4, 5, 6, 7, 8, 9].map((k) => `<i${PIPS[n].includes(k) ? ' class="on"' : ''}></i>`).join('')}</div>`;
  GP.rollAnim = (el, cb, ms) => {
    if (!el) { cb && cb(); return; }
    el.classList.add('gameplay-rolling');
    setTimeout(() => { el.classList.remove('gameplay-rolling'); cb && cb(); }, GP.reduced() ? 150 : ms || 1200);
  };
  GP.countUp = (el, to, ms, dec) => {
    if (!el) return; const from = parseFloat(el.textContent) || 0; const t0 = performance.now(); const d = GP.reduced() ? 1 : ms || 700;
    const step = (t) => { const k = Math.min(1, (t - t0) / d); const v = from + (to - from) * (1 - Math.pow(1 - k, 3)); el.textContent = dec ? v.toFixed(dec) : Math.round(v); if (k < 1) requestAnimationFrame(step); };
    requestAnimationFrame(step);
  };

  /* ---------- icons this lane needs ---------- */
  Object.assign(P.icons, {
    book: '<path fill="currentColor" d="M5 3.5h11a2 2 0 0 1 2 2V20H7a2 2 0 0 1-2-2zm2 13V18h9v-1.5z"/>',
    'gp-dice': '<rect x="3.5" y="3.5" width="17" height="17" rx="4" fill="none" stroke="currentColor" stroke-width="2"/><circle cx="8.5" cy="8.5" r="1.6" fill="currentColor"/><circle cx="15.5" cy="15.5" r="1.6" fill="currentColor"/><circle cx="12" cy="12" r="1.6" fill="currentColor"/>',
    'gp-backpack': '<path fill="currentColor" d="M9 3h6a2 2 0 0 1 2 2v1.2A5 5 0 0 1 20 11v8a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2v-8a5 5 0 0 1 3-4.8V5a2 2 0 0 1 2-2m0 2v.6A5 5 0 0 1 9 6h6V5zm-1 9v2h8v-2z"/>',
    'gp-music': '<path fill="currentColor" d="M18 3v12.5a3 3 0 1 1-2-2.8V7l-7 1.6v8.9a3 3 0 1 1-2-2.8V5.5z"/>',
    'gp-bulb': '<path fill="currentColor" d="M12 2.5a6.5 6.5 0 0 1 4 11.6V17H8v-2.9A6.5 6.5 0 0 1 12 2.5M9 18.5h6V20a1.5 1.5 0 0 1-1.5 1.5h-3A1.5 1.5 0 0 1 9 20z"/>',
    'gp-cat': '<path fill="currentColor" d="M4 3l4 4h8l4-4v9a8 8 0 0 1-16 0zm5 9a1.2 1.2 0 1 0 0 2.4A1.2 1.2 0 0 0 9 12m6 0a1.2 1.2 0 1 0 0 2.4 1.2 1.2 0 0 0 0-2.4"/>',
    'gp-shield': '<path fill="currentColor" d="M12 2.5 20 5.5v6c0 5-3.4 8.7-8 10-4.6-1.3-8-5-8-10v-6z"/>',
    'gp-coin': '<circle cx="12" cy="12" r="9" fill="#F6C544"/><path fill="#9A5B0B" d="M12 6.5 13.6 10l3.9.4-2.9 2.6.8 3.8L12 14.9 8.6 16.8l.8-3.8-2.9-2.6 3.9-.4z"/>',
    'gp-tree': '<path fill="currentColor" d="M12 2 17 8h-2.5l4 5.5H16l4 5.5H4l4-5.5H5.5l4-5.5H7zM11 19h2v3h-2z"/>',
    'gp-fog': '<path fill="currentColor" d="M6 9a5 5 0 0 1 9.6-1.9A4 4 0 1 1 17 15H6.5a3.5 3.5 0 0 1-.5-6M3 18h14v2H3zm4 3h14v1.5H7z"/>',
    'gp-timer': '<circle cx="12" cy="13" r="8" fill="none" stroke="currentColor" stroke-width="2"/><path stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M12 13V9M9 2.5h6"/>',
    'gp-scan': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M4 8V5a1 1 0 0 1 1-1h3M16 4h3a1 1 0 0 1 1 1v3M20 16v3a1 1 0 0 1-1 1h-3M8 20H5a1 1 0 0 1-1-1v-3M4 12h16"/>',
    'gp-palette': '<path fill="currentColor" d="M12 3a9 9 0 0 0 0 18c1.2 0 1.8-.8 1.8-1.7 0-1.2-1-1.4-1-2.5 0-.9.7-1.6 1.7-1.6H17a4 4 0 0 0 4-4C21 6.6 17 3 12 3M7.5 12a1.5 1.5 0 1 1 0-3 1.5 1.5 0 0 1 0 3m3-4a1.5 1.5 0 1 1 0-3 1.5 1.5 0 0 1 0 3m4.5 0a1.5 1.5 0 1 1 0-3 1.5 1.5 0 0 1 0 3"/>',
  });

  /* ---------- stylesheet ---------- */
  const css = `
.gameplay-look{min-height:100%;background:var(--gp-bg);color:var(--gp-ink);font-family:var(--gp-font);position:relative;isolation:isolate}
.gameplay-look .btn.primary{background:var(--gp-btn);color:var(--gp-btn-ink)}
.gameplay-look .btn.secondary{background:var(--gp-card);color:var(--gp-ink);border-color:color-mix(in srgb,var(--gp-ink) 16%,transparent)}
.gameplay-look .muted,.gameplay-look .gameplay-sub{color:var(--gp-ink2)}
.gameplay-fam-stardust.gameplay-bg-auto::before{content:"";position:absolute;inset:0;z-index:-1;pointer-events:none;background:radial-gradient(1px 1px at 12% 18%,#fff8 50%,transparent),radial-gradient(1px 1px at 72% 8%,#fff9 50%,transparent),radial-gradient(1.5px 1.5px at 40% 36%,#fff7 50%,transparent),radial-gradient(1px 1px at 88% 44%,#fff6 50%,transparent),radial-gradient(1px 1px at 22% 62%,#fff8 50%,transparent),radial-gradient(1.5px 1.5px at 60% 74%,#fff6 50%,transparent),radial-gradient(1px 1px at 8% 88%,#fff7 50%,transparent),radial-gradient(1px 1px at 92% 92%,#fff6 50%,transparent),radial-gradient(120% 80% at 50% 0%,color-mix(in srgb,var(--gp-acc) 10%,transparent),transparent 60%);background-size:260px 340px,260px 340px,260px 340px,260px 340px,260px 340px,260px 340px,260px 340px,260px 340px,100% 100%;animation:gameplay-drift 60s linear infinite}
.gameplay-fam-paper.gameplay-bg-auto::before{content:"";position:absolute;inset:0;z-index:-1;pointer-events:none;background:repeating-linear-gradient(0deg,transparent 0 31px,color-mix(in srgb,var(--gp-acc) 14%,transparent) 31px 32px),radial-gradient(140% 100% at 50% 0%,transparent 50%,rgba(60,40,10,.18))}
.gameplay-fam-survival.gameplay-bg-auto::before{content:"";position:absolute;inset:0;z-index:-1;pointer-events:none;background:repeating-linear-gradient(115deg,transparent 0 3px,rgba(255,255,255,.025) 3px 4px),radial-gradient(120% 70% at 50% 100%,color-mix(in srgb,var(--gp-acc) 16%,transparent),transparent 70%)}
.gameplay-fam-cyber.gameplay-bg-auto::before{content:"";position:absolute;inset:0;z-index:-1;pointer-events:none;background:linear-gradient(color-mix(in srgb,var(--gp-acc) 10%,transparent) 1px,transparent 1px) 0 0/28px 28px,linear-gradient(90deg,color-mix(in srgb,var(--gp-acc) 10%,transparent) 1px,transparent 1px) 0 0/28px 28px;mask:linear-gradient(transparent,#000 60%)}
.gameplay-pal-xmas::after{content:"";position:absolute;inset:0;z-index:-1;pointer-events:none;background:radial-gradient(2px 2px at 20% 10%,#fff 50%,transparent),radial-gradient(2px 2px at 70% 30%,#fffc 50%,transparent),radial-gradient(1.5px 1.5px at 40% 60%,#fffa 50%,transparent),radial-gradient(2px 2px at 85% 80%,#fffc 50%,transparent);background-size:200px 260px;animation:gameplay-snow 14s linear infinite}
.gameplay-bg-cover::before{content:"";position:absolute;inset:0;z-index:-1;background:var(--gp-cover) center/cover;filter:blur(18px) brightness(.45);transform:scale(1.15)}
.gameplay-bg-map::before{content:"";position:absolute;inset:0;z-index:-1;background:url(assets/gameplay/map-9914601-dark.jpg) center/cover;opacity:.5}
.gameplay-fam-cyber .gameplay-card{border-left:3px solid var(--gp-acc);border-radius:8px}
.gameplay-fam-paper .gameplay-card{border-radius:4px;box-shadow:0 1px 0 rgba(0,0,0,.08),0 8px 20px rgba(60,40,10,.12)}
.gameplay-fam-survival .gameplay-card{border-radius:3px;clip-path:polygon(0 6px,6px 0,100% 0,100% calc(100% - 6px),calc(100% - 6px) 100%,0 100%)}
.gameplay-fam-survival .btn.primary,.gameplay-fam-cyber .btn.primary{border-radius:4px}
@keyframes gameplay-drift{to{background-position:260px 340px,-260px 340px,260px -340px,-260px -340px,260px 340px,-260px 340px,260px 340px,-260px -340px,0 0}}
@keyframes gameplay-snow{to{background-position:0 260px}}
.gameplay-card{background:var(--gp-card,var(--elev));border-radius:22px;padding:16px;position:relative}
.gameplay-k{font:600 12px var(--sys);letter-spacing:.06em;color:var(--gp-ink2,var(--ink3))}
.gameplay-h1{font:700 28px/1.15 var(--gp-font,var(--sysd));margin:6px 0 8px;letter-spacing:.02em}
.gameplay-h2{font:700 20px/1.25 var(--gp-font,var(--sysd));margin:4px 0 6px}
.gameplay-p{font-size:var(--gp-size,16px);line-height:1.75;margin:0 0 14px;white-space:pre-line}
.gameplay-sub{font-size:13px;color:var(--ink3)}
.gameplay-pill{display:inline-flex;align-items:center;gap:4px;height:28px;padding:0 12px;border-radius:12px;background:rgba(255,255,255,.12);font:600 13px var(--sys);white-space:nowrap}
.gameplay-pill.white{background:#F8F8F8;color:#0A0A0A}.gameplay-pill.green{background:rgba(48,209,88,.18);color:#5BE584}.gameplay-pill.red{background:rgba(255,69,58,.18);color:#FF6961}.gameplay-pill.gold{background:rgba(246,197,68,.18);color:#F6C544}
.gameplay-stats{display:flex;gap:22px;margin:10px 0}
.gameplay-stat b{display:block;font:700 24px var(--cond);font-variant-numeric:tabular-nums}
.gameplay-stat span{font-size:12px;color:var(--gp-ink2,var(--ink3))}
.gameplay-wrap{padding:0 16px 140px}
.gameplay-tap{cursor:pointer;transition:transform .18s var(--spring)}
.gameplay-tap:active{transform:scale(.96)}
.gameplay-map{display:block;width:100%;height:100%}
.gameplay-pin{cursor:pointer}.gameplay-pin.next circle{animation:gameplay-beat 1.6s ease-in-out infinite;transform-box:fill-box;transform-origin:center}
.gameplay-route{stroke-dasharray:1400;stroke-dashoffset:1400;animation:gameplay-draw 2.4s var(--ease) forwards}
.gameplay-pulse{animation:gameplay-ping 1.8s ease-out infinite;transform-box:fill-box;transform-origin:center}
@keyframes gameplay-draw{to{stroke-dashoffset:0}}
@keyframes gameplay-beat{50%{transform:scale(1.12)}}
@keyframes gameplay-ping{from{transform:scale(1);opacity:.9}to{transform:scale(3.2);opacity:0}}
.gameplay-mapbox{position:relative;height:250px;border-radius:22px;overflow:hidden;background:#101318}
.gameplay-mapbox .gameplay-maptag{position:absolute;left:10px;bottom:10px}
.gameplay-full{position:absolute;inset:0;overflow:hidden}
.gameplay-hud{position:sticky;top:0;z-index:20;padding:54px 12px 8px;display:flex;align-items:center;gap:8px;background:linear-gradient(var(--gp-bg,#000) 55%,transparent)}
.gameplay-hud .t{flex:1;text-align:center;font:600 15px var(--sys);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.gameplay-hud .glass-btn{flex:0 0 auto}
.gameplay-chiprow{display:flex;gap:6px;align-items:center;justify-content:flex-end;padding:0 12px 6px}
.gameplay-nx{display:flex;gap:12px;align-items:stretch;border-radius:22px;overflow:hidden;background:var(--gp-card,var(--elev));margin:18px 0;cursor:pointer;transition:transform .18s var(--spring)}
.gameplay-nx:active{transform:scale(.97)}
.gameplay-nx .m{flex:0 0 116px;height:132px;position:relative}
.gameplay-nx .b{flex:1;padding:12px 12px 12px 0;display:flex;flex-direction:column;gap:3px;min-width:0}
.gameplay-nx .b b{font-size:15px}
.gameplay-nx .go{margin-top:auto;display:flex;gap:10px;align-items:center}
.gameplay-nx.done{opacity:.72}
.gameplay-opt{display:flex;align-items:center;gap:12px;width:100%;min-height:52px;padding:10px 14px;margin-bottom:8px;border-radius:12px;border:1.5px solid color-mix(in srgb,var(--gp-ink,#fff) 14%,transparent);background:var(--gp-card,rgba(255,255,255,.06));color:inherit;text-align:left;cursor:pointer;font-size:15px;transition:transform .18s var(--spring),border-color .2s,background .2s}
.gameplay-opt:active{transform:scale(.97)}
.gameplay-opt .o{width:22px;height:22px;border-radius:50%;border:2px solid currentColor;opacity:.5;flex:0 0 auto;display:grid;place-items:center;font:700 12px var(--sys)}
.gameplay-opt.sel{border-color:var(--gp-acc,#fff)}.gameplay-opt.sel .o{opacity:1;background:var(--gp-acc,#fff)}
.gameplay-opt.ok{border-color:#30D158;background:rgba(48,209,88,.14)}.gameplay-opt.bad{border-color:#FF453A;background:rgba(255,69,58,.12);animation:gameplay-shake .4s}
@keyframes gameplay-shake{25%{transform:translateX(-6px)}75%{transform:translateX(6px)}}
.gameplay-input{width:100%;height:52px;border-radius:12px;border:1.5px solid rgba(255,255,255,.14);background:rgba(255,255,255,.06);color:inherit;font:15px var(--sys);padding:0 14px;outline:none}
.gameplay-input:focus{border-color:var(--gp-acc,#fff)}
textarea.gameplay-input{height:96px;padding:12px 14px;resize:none}
.gameplay-hint{margin:10px 0;padding:10px 12px;border-radius:12px;background:rgba(255,214,10,.1);color:#FFE27A;font-size:13px;line-height:1.5}
.gameplay-verdict{display:flex;flex-direction:column;align-items:center;text-align:center;gap:8px;padding:18px 0 6px;animation:gameplay-pop .5s var(--spring)}
.gameplay-verdict .okm{width:64px;height:64px;border-radius:50%;display:grid;place-items:center;background:#30D158;color:#000}
.gameplay-verdict .okm.bad{background:#FF453A;color:#fff}
@keyframes gameplay-pop{from{transform:scale(.6);opacity:0}}
@keyframes gameplay-rise{from{transform:translateY(24px);opacity:0}}
.gameplay-rise{animation:gameplay-rise .55s var(--spring) both}
.gameplay-kit{padding:4px 0}
.gameplay-kit h3{font:700 20px/1.3 var(--sysd);margin:4px 0 12px}
.gameplay-kitk{display:flex;justify-content:space-between;align-items:center;font:600 12px var(--sys);color:var(--ink3);margin-bottom:4px}
.gameplay-grid3{display:grid;grid-template-columns:repeat(3,1fr);gap:8px}
.gameplay-cellb{aspect-ratio:1;border-radius:12px;background:rgba(255,255,255,.08);border:0;color:inherit;display:flex;flex-direction:column;justify-content:space-between;padding:8px;text-align:left;cursor:pointer;font-size:13px;transition:transform .18s var(--spring),background .25s}
.gameplay-cellb small{font:600 12px var(--mono);opacity:.6}
.gameplay-cellb.on{background:#F8F8F8;color:#0A0A0A}
.gameplay-cellb:active{transform:scale(.94)}
.gameplay-d20{width:120px;height:120px;position:relative;display:grid;place-items:center;margin:0 auto}
.gameplay-d20 svg{position:absolute;inset:0;width:100%;height:100%;filter:drop-shadow(0 12px 24px rgba(219,140,26,.35))}
.gameplay-d20 b{position:relative;font:800 34px var(--cond);color:#3A2300}
.gameplay-d20.lost svg{filter:grayscale(1) brightness(.7)}
.gameplay-rolling{animation:gameplay-tumble .24s linear infinite}
.gameplay-rolling b{opacity:0}
@keyframes gameplay-tumble{0%{transform:rotate(0) scale(1)}50%{transform:rotate(180deg) scale(1.06)}100%{transform:rotate(360deg) scale(1)}}
.gameplay-d6{width:84px;height:84px;border-radius:16px;background:linear-gradient(145deg,#fff,#d9d9de);box-shadow:inset 0 -6px 0 rgba(0,0,0,.12),0 14px 30px rgba(0,0,0,.45);display:grid;grid-template-columns:repeat(3,1fr);padding:12px;gap:4px;margin:0 auto;cursor:pointer}
.gameplay-d6 i{border-radius:50%}.gameplay-d6 i.on{background:#1a1a1a}
.gameplay-coin{width:120px;height:120px;border-radius:50%;margin:0 auto;display:grid;place-items:center;font:800 24px var(--sysd);color:#3A2300;background:radial-gradient(circle at 35% 30%,#FFE38A,#DB8C1A);box-shadow:0 10px 30px rgba(219,140,26,.35);transition:transform .9s var(--ease)}
.gameplay-coin.flip{transform:rotateY(1440deg)}
.gameplay-react{height:420px;border-radius:28px;display:grid;place-items:center;font:800 34px var(--sysd);color:#000;background:#FF453A;cursor:pointer;user-select:none;transition:background .1s}
.gameplay-react.go{background:#30D158}.gameplay-react.wait{background:#3A3A3C;color:#fff}
.gameplay-lcd{font:700 56px var(--mono);text-align:center;letter-spacing:.04em;font-variant-numeric:tabular-nums;padding:18px 0}
.gameplay-sortrow{display:flex;align-items:center;gap:10px;padding:10px 12px;border-radius:12px;background:rgba(255,255,255,.07);margin-bottom:8px;transition:transform .3s var(--spring)}
.gameplay-sortrow b{width:18px;font:700 15px var(--cond)}
.gameplay-sortrow span{flex:1}
.gameplay-sortrow button{width:36px;height:36px;border-radius:50%;border:0;background:rgba(255,255,255,.1);color:inherit;cursor:pointer}
.gameplay-tile{position:relative;border-radius:22px;overflow:hidden;height:150px;background:#222 center/cover;cursor:pointer;transition:transform .18s var(--spring)}
.gameplay-tile:active{transform:scale(.97)}
.gameplay-tile::after{content:"";position:absolute;inset:0;background:linear-gradient(transparent 35%,rgba(0,0,0,.78))}
.gameplay-tile .c{position:absolute;left:12px;right:12px;bottom:10px;z-index:1}
.gameplay-tile .c b{display:block;font:700 15px var(--sys)}
.gameplay-tile .c span{font-size:12px;opacity:.8}
.gameplay-tile .tr{position:absolute;top:10px;right:10px;z-index:1}
.gameplay-tile.locked{filter:grayscale(1) brightness(.6)}
.gameplay-g2{display:grid;grid-template-columns:1fr 1fr;gap:11px}
.gameplay-themecard{border-radius:28px;overflow:hidden;background:#18181a;margin-bottom:12px;transition:transform .3s var(--spring)}
.gameplay-themecard .hero{height:200px;background:center/cover;position:relative}
.gameplay-themecard .hero::after{content:"";position:absolute;inset:0;background:linear-gradient(transparent 45%,rgba(0,0,0,.7))}
.gameplay-themecard .hero b{position:absolute;left:16px;bottom:14px;z-index:1;font:700 24px var(--sysd)}
.gameplay-themecard .hero small{position:absolute;right:16px;bottom:18px;z-index:1;font-size:12px;opacity:.85}
.gameplay-themecard .no{position:absolute;left:14px;top:12px;z-index:1;font:600 12px var(--mono);letter-spacing:.1em;opacity:.8}
.gameplay-themecard .bd{padding:14px 16px 16px}
.gameplay-themecard .ft{display:flex;align-items:center;justify-content:space-between;border-top:1px dashed rgba(255,255,255,.18);padding:12px 16px}
.gameplay-live{color:#30D158;font-size:12px;font-weight:600}
.gameplay-strip{height:56px;border-radius:16px;margin-bottom:8px;display:flex;align-items:center;justify-content:space-between;padding:0 16px;background:#222 center/cover;position:relative;overflow:hidden;cursor:pointer}
.gameplay-strip::before{content:"";position:absolute;inset:0;background:linear-gradient(90deg,rgba(0,0,0,.75),rgba(0,0,0,.25))}
.gameplay-strip>*{position:relative}
.gameplay-swatch{width:44px;height:44px;border-radius:50%;border:2px solid transparent;cursor:pointer;flex:0 0 auto;box-shadow:inset 0 0 0 1px rgba(255,255,255,.2)}
.gameplay-swatch.sel{border-color:#fff;transform:scale(1.08)}
.gameplay-preview{border-radius:28px;overflow:hidden;height:360px;position:relative;box-shadow:0 0 0 1px rgba(255,255,255,.08)}
.gameplay-preview .gameplay-look{position:absolute;inset:0;padding:22px 18px;transition:background .35s}
.gameplay-bag{display:grid;grid-template-columns:repeat(3,1fr);gap:8px}
.gameplay-bag>div{aspect-ratio:1;border-radius:12px;background:rgba(255,255,255,.06);display:grid;place-items:center;font-size:28px;cursor:pointer}
.gameplay-bag>div.empty{border:1.5px dashed rgba(255,255,255,.12);background:none;cursor:default}
.gameplay-qr{width:200px;height:200px;margin:8px auto;border-radius:22px;background:#fff;color:#000;display:grid;place-items:center}
.gameplay-sheetx{position:absolute;right:16px;top:14px;width:30px;height:30px;border-radius:50%;border:0;background:rgba(255,255,255,.12);color:inherit;display:grid;place-items:center;cursor:pointer}
.gameplay-kv{display:flex;justify-content:space-between;gap:12px;padding:12px 0;border-bottom:1px solid rgba(255,255,255,.07);font-size:13px}
.gameplay-kv span{color:var(--ink3)}
.gameplay-progress{height:6px;border-radius:3px;background:rgba(255,255,255,.14);overflow:hidden}
.gameplay-progress i{display:block;height:100%;background:#fff;border-radius:3px;transition:width .6s var(--ease)}
.gameplay-dock{position:sticky;bottom:0;padding:14px 16px 32px;z-index:15;display:flex;flex-direction:column;gap:10px;background:linear-gradient(transparent,var(--gp-bg,#000) 35%)}
.gameplay-dock .btn:not(.small):not(.link),.gameplay-k~.cta .btn:not(.small){height:52px!important;min-height:52px;border-radius:100px!important;font:600 15px var(--sys)!important;padding-top:0;padding-bottom:0}
.gameplay-ring{width:148px;height:148px;margin:0 auto;position:relative;display:grid;place-items:center}
.gameplay-ring svg{position:absolute;inset:0;transform:rotate(-90deg)}
.gameplay-pack{width:230px;height:320px;margin:30px auto;border-radius:16px;background:linear-gradient(135deg,#c9d6ff,#e2e2e2 20%,#ffd1ff 40%,#c2ffd8 60%,#d4c2ff 80%,#e8e8e8);box-shadow:0 30px 60px rgba(0,0,0,.6);display:grid;place-items:center;color:#111;font:800 28px/1.2 var(--sysd);text-align:center;padding:24px;cursor:pointer;animation:gameplay-foil 4s ease-in-out infinite;background-size:300% 300%}
@keyframes gameplay-foil{50%{background-position:100% 100%;transform:rotate(-2deg)}}
.gameplay-pack.burst{animation:gameplay-burst .6s var(--ease) forwards}
@keyframes gameplay-burst{to{transform:scale(1.4);opacity:0;filter:blur(8px)}}
.gameplay-slam{position:absolute;inset:0;z-index:40;display:grid;place-items:center;pointer-events:none}
.gameplay-slam>div{text-align:center;animation:gameplay-slam 2.6s var(--spring) forwards}
@keyframes gameplay-slam{0%{transform:scale(.4) rotate(-8deg);opacity:0}20%{transform:scale(1.05) rotate(-8deg);opacity:1}80%{transform:scale(1) rotate(-8deg);opacity:1}100%{transform:scale(1.06) rotate(-8deg);opacity:0}}
.gameplay-flip{perspective:900px}
.gameplay-flip>.in{transition:transform .52s var(--ease);transform-style:preserve-3d;position:relative}
.gameplay-flip.on>.in{transform:rotateY(180deg)}
.gameplay-flip .face,.gameplay-flip .back{backface-visibility:hidden}
.gameplay-flip .back{position:absolute;inset:0;transform:rotateY(180deg)}
.gameplay-xm{--xm-bg:#1A2550;--xm-ink:#F4F6FC;--xm-mute:#AEB8D6;--xm-cream:#F2E6CF;--xm-gold:#F2CC6B;--xm-mint:#9BE8CF;--xm-pink:#F2A0A4;background:var(--xm-bg);color:var(--xm-ink);min-height:100%}
.gameplay-xmcity{height:150px;border-radius:16px;background:#22305C center/cover;position:relative;overflow:hidden;cursor:pointer;animation:gameplay-rise .5s var(--spring) both;transition:transform .18s var(--spring)}
.gameplay-xmcity:active{transform:scale(.96)}
.gameplay-xmcity::after{content:"";position:absolute;inset:0;background:linear-gradient(transparent 40%,rgba(10,14,34,.85))}
.gameplay-xmcity b{position:absolute;left:14px;bottom:28px;z-index:1;font:700 20px var(--sysd)}
.gameplay-xmcity span{position:absolute;left:14px;bottom:11px;z-index:1;font-size:12px;opacity:.82}
.gameplay-xmcity .lit{position:absolute;right:10px;top:10px;z-index:1;background:var(--xm-cream);color:#1A2550;border-radius:8px;padding:2px 8px;font:700 12px var(--sys)}
.gameplay-xmsheet{position:absolute;left:10px;right:10px;bottom:18px;z-index:10;border-radius:28px;background:rgba(18,26,58,.72);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);padding:16px 14px;max-height:62%;overflow:auto}
.gameplay-xmroute{display:flex;gap:10px;align-items:center;padding:10px 12px;border-radius:16px;background:rgba(255,255,255,.07);margin-bottom:8px;border-left:4px solid var(--rc);cursor:pointer;transition:transform .18s var(--spring)}
.gameplay-xmroute:active{transform:scale(.97)}
.gameplay-xmroute .l{width:28px;height:28px;border-radius:50%;background:var(--rc);color:#101633;display:grid;place-items:center;font:800 13px var(--sys);flex:0 0 auto}
.gameplay-knit{height:300px;border-radius:22px;background:repeating-linear-gradient(90deg,#B8333A 0 14px,#EFE7D6 14px 16px),#B8333A;position:relative;overflow:hidden;transform-origin:bottom;animation:gameplay-flipup 1.1s var(--ease) both}
.gameplay-knit::before{content:"";position:absolute;inset:0;background:repeating-linear-gradient(0deg,transparent 0 20px,rgba(239,231,214,.85) 20px 26px,transparent 26px 60px)}
@keyframes gameplay-flipup{from{transform:perspective(800px) rotateX(-90deg);opacity:0}}
.gameplay-fog{position:absolute;inset:0;z-index:2;cursor:crosshair;touch-action:none}
.gameplay-mono-pin{cursor:pointer;transition:transform .25s var(--spring);transform-box:fill-box;transform-origin:center}
.gameplay-mono-pin:hover{transform:scale(1.12)}
.gameplay-deed{border-radius:22px;overflow:hidden;background:#2A2A2C}
.gameplay-deed .band{height:32px;display:flex;align-items:center;justify-content:space-between;padding:0 12px;color:#0A0A0A;font:700 13px var(--sys)}
.gameplay-deed .ph{height:140px;background:center/cover}
.gameplay-deed .bd{padding:12px 14px}
.gameplay-pips{display:inline-flex;gap:4px;margin-right:6px}.gameplay-pips i{width:6px;height:6px;border-radius:50%;background:rgba(255,255,255,.25)}.gameplay-pips i.on{background:#fff}
.gameplay-odds{display:flex;gap:2px;margin:8px 0}.gameplay-odds i{flex:1;height:12px;border-radius:4px;background:rgba(255,255,255,.16)}.gameplay-odds i.w{background:#F8F8F8}
.gameplay-seal{position:absolute;right:16px;top:110px;width:84px;height:84px;border-radius:12px;background:linear-gradient(135deg,#F6C544,#DB8C1A);color:#3A2300;display:grid;place-items:center;font:800 17px var(--sys);transform:rotate(-8deg);animation:gameplay-seal .6s var(--spring) .6s both;box-shadow:0 10px 30px rgba(0,0,0,.4)}
@keyframes gameplay-seal{from{transform:scale(1.6) rotate(-24deg);opacity:0}}
.gameplay-timer{font:700 40px var(--mono);font-variant-numeric:tabular-nums}
.gameplay-check{display:flex;gap:12px;align-items:center;padding:12px 0;border-bottom:1px solid rgba(255,255,255,.07)}
.gameplay-check .g{width:26px;height:26px;border-radius:50%;display:grid;place-items:center;background:rgba(255,255,255,.1);flex:0 0 auto}
.gameplay-check.ok .g{background:#30D158;color:#000}
@media (prefers-reduced-motion: reduce){.gameplay-look::before,.gameplay-look::after,.gameplay-route,.gameplay-pulse,.gameplay-pin.next circle,.gameplay-pack,.gameplay-xmcity,.gameplay-rise,.gameplay-slam>div,.gameplay-knit,.gameplay-seal{animation:none!important}.gameplay-route{stroke-dashoffset:0}}
`;
  const st = document.createElement('style');
  st.id = 'gameplay-style';
  st.textContent = css;
  document.head.appendChild(st);

  /* lane state names (added, not edited in data.js) */
  Object.assign(P.stateNames, {
    intro: '开场', flight: '路线飞行', leg: '章间路段', gate: '章节翻页', hold: '等待放行', journal: '旅程手记', story: '故事', finish: '通关', free: '自由探索',
    'need-pass': '需通行证', signup: '未报名', 'missing-param': '缺参数', 'not-found': '找不到', photo: '拍照', quiz: '答题', repeat: '重复完成', 'too-far': '距离太远',
    arrived: '已到店', 'receipt-unknown': '结果待确认', 'supply-exited': '门店调整中', catalog: '权益目录', reserve: '预约中', choosing: '选择对局',
    running: '进行中', paused: '已暂停', checkpoint: '到达检查点', detail: '路线详情', book: '图鉴', flip: '出发翻牌', hunting: '寻树中', 'xmas-finale': '圣诞卡', 'map-failed': '地图失败',
    property: '空店', mine: '我的店', other: '别人的店', claim: '圈地', claimed: '已圈下', challenge: '挑战', 'dice-win': '掷赢', 'dice-lose': '掷输', chance: '机会卡', 'my-shops': '我的地盘', rent: '收租明细', season: '赛季目标',
    walking: '行走中', 'street-done': '走完一条街', loop: '圈住一块', riddles: '今天的信', pocket: '口袋', place: '地点', settle: '结算', 'fog-off': '迷雾关闭', 'no-location': '定位关闭',
    preview: '预览', saved: '已保存',
  });
})(window.Proto);
