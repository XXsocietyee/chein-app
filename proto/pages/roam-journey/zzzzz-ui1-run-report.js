/* ui-1 · lane run-report (design/ui1-1222, phones C1 + C2) — 本局战报.
   The mini-program's report stays field for field (result, nodes, time, score, rank, hint deduction, bag, memory,
   seats, node list with photos, 结算 / 分享, in-progress, legacy, loading, error, signed out, missing). New: the top
   is a flat dark map of the walked route plus a ruler with one mark per stop. Dragging follows the finger 1:1;
   release settles on the nearest stop with a spring that keeps the finger's speed and can be caught again; one
   light haptic per stop. Map marker, photo, name and time change together. Keyboard / VoiceOver: role=slider,
   arrows = previous / next stop.
   Route source, in this order: saved track → walking route between the stops → stops only. No coordinates → no map.
   This file loads after every older journey-report layer (journey.js, zzz-fix.js, zzzz-r4-1219f.js) and replaces
   render, sheets and bind, so the page is black / white / grey (no 朱印 palette pass).
   play-recap and game-recap stay as they are: the app keeps game-recap as its own page (L05Journey/Flow.swift) and
   has no play-recap, so pushes are not sent to journey-report (12-22). */
(function (P) {
  'use strict';
  const def = P.pages['journey-report']; if (!def) return;
  const esc = P.esc; const I = P.icon; const at = P.ui.attrs; const ui = P.ui;
  const L = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh); // the app's English where the shared dictionary words it differently
  const EN = (zh) => (P.lang && P.lang() === 'en' && window.__EN && window.__EN[zh]) || zh;
  const A = (n) => 'assets/roam-journey/run-report/' + n;
  const PH = [A('ch-9914611.jpg'), A('ch-9914612.jpg'), A('ch-9914613.jpg')];

  /* ---------------- sample run (the design's 一猫三主 · 上海徐汇, map © OpenStreetMap contributors) ---------------- */
  const RA = [[1347.8, 316.3], [1329.7, 323.9], [1252.5, 349.8], [1229, 357.7], [1191, 371.6], [1170.5, 379.3], [972.3, 454.5], [955.6, 459.9], [936.2, 466.2], [845, 494.8], [662.7, 551.7], [646.5, 561.3], [478, 678.1], [459.9, 690.7], [439.4, 704.7], [347.8, 766.6]];
  const RB = [[347.8, 766.6], [439.4, 704.7], [459.9, 690.7], [478, 678.1], [646.5, 561.3], [662.7, 551.7], [666.4, 709.2], [670.7, 809.5], [673.9, 908], [674.1, 915.7], [686.4, 1206.2], [695.7, 1423.3]];
  const RC = [[695.7, 1423.9], [911.4, 1340.9], [1099.8, 1257.8], [1267.6, 1180.3], [1304.3, 1162.6], [1424.2, 1105.1]];
  const TRACK = [...RA, ...RB.slice(1), ...RC.slice(1)];
  const cum = (pts) => { const L = [0]; for (let i = 1; i < pts.length; i++) L.push(L[i - 1] + Math.hypot(pts[i][0] - pts[i - 1][0], pts[i][1] - pts[i - 1][1])); return L; };
  const TL = cum(TRACK); const TT = TL[TL.length - 1]; const TA = TL[RA.length - 1];
  const atOn = (pts, L, d) => { const T = L[L.length - 1]; d = Math.max(0, Math.min(T, d)); let i = 1; while (i < L.length - 1 && L[i] < d) i++; const t = (d - L[i - 1]) / (L[i] - L[i - 1] || 1); return [pts[i - 1][0] + (pts[i][0] - pts[i - 1][0]) * t, pts[i - 1][1] + (pts[i][1] - pts[i - 1][1]) * t]; };
  // [name, kind, points, time (本局回忆 moment), distance along the saved track, own photo index or -1]
  const STOPS = [
    ['永嘉路红砖街角打卡', '拍照', 100, '14:02', 0, 0],
    ['永嘉路的老名字', '问答', 100, '14:09', 20, -1],
    ['慎成里与“石库门”的由来', '问答', 80, '14:26', TA - 110, 1],
    ['嘉澜庭红砖拱廊打卡', '拍照', 100, '14:35', TA - 18, -1],
    ['梧桐区的理想周末下午', '选择', 90, '14:41', TA - 9, -1],
    ['“法国梧桐”其实不姓梧桐？', '问答', 100, '14:48', TA, -1],
    ['步高里牌楼与 1930 年', '拍照', 90, '15:16', TT - 26, 2],
    ['门楼下的温柔告别', '选择', 100, '15:27', TT, -1],
  ].map(([name, kind, pts, time, d, ph]) => ({ name, kind, pts, time, d, ph, xy: atOn(TRACK, TL, d) }));
  const STOPS_NO_TIME = STOPS.map((s) => Object.assign({}, s, { time: null }));
  const STOPS_ONE_NO_TIME = STOPS.map((s, i) => (i === 3 ? Object.assign({}, s, { time: null }) : s));

  /* route source for a state: saved track → walking route between the stops → stops only → none */
  function routeFor(state, stops) {
    if (state === 'no-coords') return null;
    if (state === 'stops-only') { const pts = stops.map((s) => s.xy); const L = cum(pts); return { kind: 'stops', pts, L, sd: L.slice() }; }
    if (state === 'no-track') { const pts = stops.map((s) => s.xy); const L = cum(pts); return { kind: 'walk', pts, L, sd: L.slice() }; }
    return { kind: 'track', pts: TRACK, L: TL, sd: stops.map((s) => s.d) };
  }
  const stopsFor = (state) => (state === 'in-progress' ? STOPS.slice(0, 3) : state === 'no-times' ? STOPS_NO_TIME : state === 'some-no-times' ? STOPS_ONE_NO_TIME : STOPS);
  const photoAt = (stops, n) => { for (let i = n; i >= 0; i--) if (stops[i].ph >= 0) return PH[stops[i].ph]; return ''; };
  // ruler marks: if one stop has no time, every mark shows its number, never a mix (the stop line keeps each stop's own time)
  const numbered = (stops) => stops.some((s) => !s.time);
  const stopLine = (s, n) => (s.time ? L(`第 ${n + 1} 站 · ${s.time}`, `Stop ${n + 1} · ${s.time}`) : L(`第 ${n + 1} 站`, `Stop ${n + 1}`));
  const axText = (s, n) => (L(`第 ${n + 1} 站，`, `Stop ${n + 1}, `) + EN(s.name) + (s.time ? L('，', ', ') + s.time : ''));

  /* ---------------- CSS (copied from ui1-roam/index.html · C run report; tokens forced neutral) ---------------- */
  const NEUTRAL = P.ui1Neutral; // xcx-roam-root.js (loads earlier in this folder)
  const css = `
#phone#phone #stack#stack .screen.jr1.jr1,#phone#phone:has(#stack>.screen.jr1:not(.under):not(.leave)){${NEUTRAL}}
#phone #stack .screen.jr1.jr1{background:#000!important;color:#fff}
#phone#phone #stack#stack .screen.jr1 .nav .glass-btn:not(.plain){background:rgba(40,40,44,.56)!important}
/* 榜单 sheet, own row: the 我 chip is a small capsule right of the name on the same line (the shared .cell .tx span rule made it a block bar) */
#phone#phone:has(#stack>.screen.jr1:not(.under):not(.leave)) .sheet .cell .tx b>.chip{display:inline-flex;width:auto;margin:0 0 0 6px;padding:2px 8px;vertical-align:2px;font-size:var(--fs-12)!important;font-weight:600;line-height:1.35;white-space:nowrap;background:#E5E5EA!important;color:#1C1C1E!important}
#phone#phone:has(#stack>.screen.jr1:not(.under):not(.leave)) .sheet .ios-sh .ios-ok{background:#F8F8F8!important;color:#000!important;box-shadow:none!important;border-color:transparent!important}
.jr1-hero{position:relative;height:586px;isolation:isolate}
/* the hero runs up behind the status bar and the nav buttons (app: overImage, top safe area ignored); --jr1-up = height of the nav above it */
.jr1-hero{--jr1-up:100px}
.jr1-map{position:absolute;left:0;top:calc(-1 * var(--jr1-up));right:0;height:calc(418px + var(--jr1-up));overflow:hidden;background:#0c0c0c}
.jr1-map .ly{position:absolute;left:0;top:0;width:1752px;height:1678px;transform-origin:0 0;background:url(${A('bwmap.jpg')}) 0 0/1752px 1678px;will-change:transform}
.jr1-map svg{position:absolute;inset:0;width:1752px;height:1678px;overflow:visible}
.jr1-map .dt{position:absolute;width:14px;height:14px;margin:-7px;border-radius:50%;background:#000;border:3px solid #fff;transform:scale(calc(3 * var(--jr1-k,1)))}
.jr1-map .wk{position:absolute;width:26px;height:26px;margin:-13px;border-radius:50%;background:#fff;border:6px solid #000;box-shadow:0 0 0 3px #fff,0 0 0 26px rgba(255,255,255,.14);transform:scale(calc(2.6 * var(--jr1-k,1)))}
.jr1-map .osm{position:absolute;right:8px;top:calc(96px + var(--jr1-up));font-size:9px;color:rgba(255,255,255,.45);z-index:3}
.jr1-fd{position:absolute;left:0;right:0;top:calc(-1 * var(--jr1-up));height:calc(418px + var(--jr1-up));background:linear-gradient(180deg,rgba(0,0,0,.62) 0,rgba(0,0,0,.34) calc(var(--jr1-up) * .7),rgba(0,0,0,0) calc(var(--jr1-up) + 40px),rgba(0,0,0,0) calc(var(--jr1-up) + 259px),#000 100%);z-index:2;pointer-events:none}
.jr1-tt{position:absolute;left:16px;right:16px;top:326px;z-index:5}
.jr1-tt span{background:#fff;color:#000;font-size:11.5px;font-weight:700;border-radius:99px;padding:3px 10px}
.jr1-tt h4{font-size:32px;font-weight:800;letter-spacing:-.02em;margin:7px 0 0;line-height:1.1}
.jr1-tt p{color:#b8b8bd;font-size:12.5px;margin:3px 0 0}
.jr1-tt.flow{position:relative;left:auto;right:auto;top:auto;padding:108px 16px 0}
.jr1-stp{position:absolute;left:16px;right:16px;top:426px;display:flex;gap:12px;align-items:center;z-index:5;min-height:58px}
.jr1-stp .im{width:58px;height:58px;border-radius:13px;background:#232326 center/cover;flex:0 0 auto;transition:background-image .25s;display:flex;align-items:center;justify-content:center;color:#98989d;font-weight:600;font-size:18px}
.jr1-stp b{font-size:16px;font-weight:600;display:block;line-height:1.25}.jr1-stp small{font-size:12.5px;color:#98989d;font-variant-numeric:tabular-nums}
.jr1-scb{position:absolute;left:0;right:0;top:496px;height:78px;z-index:5;cursor:grab;touch-action:pan-y;outline:none;-webkit-mask:linear-gradient(90deg,transparent,#000 22%,#000 78%,transparent);mask:linear-gradient(90deg,transparent,#000 22%,#000 78%,transparent)}
.jr1-scb:focus-visible{box-shadow:inset 0 0 0 2px #fff}
.jr1-scb .tr{position:absolute;top:0;left:50%;height:100%;will-change:transform}
.jr1-scb .tr i{position:absolute;top:18px;width:2px;height:14px;margin-left:-1px;border-radius:1px;background:#4a4a4e}.jr1-scb .tr i.M{height:28px;top:11px;background:#8e8e93}.jr1-scb .tr i.on{background:#fff}
.jr1-scb .tr em{position:absolute;top:50px;width:60px;margin-left:-30px;text-align:center;font-style:normal;font-size:11px;color:#8e8e93;font-variant-numeric:tabular-nums}.jr1-scb .tr em.on{color:#fff;font-weight:600}
.jr1-ndl{position:absolute;left:50%;top:502px;width:3px;height:40px;margin-left:-1.5px;border-radius:2px;background:#fff;z-index:6;pointer-events:none}
.jr1-g3{display:grid;grid-template-columns:repeat(3,1fr);margin:14px 16px 0;background:#141416;border-radius:16px;padding:13px 0}.jr1-g3 div{text-align:center}.jr1-g3 b{display:block;font-size:24px;font-weight:700;font-variant-numeric:tabular-nums;letter-spacing:-.01em}.jr1-g3 small{font-size:11.5px;color:#98989d}
.jr1-gl{margin:12px 16px 0;background:#141416;border-radius:16px;overflow:hidden}
.jr1-gl .r{display:flex;align-items:center;gap:11px;padding:12px 14px;min-height:44px;box-sizing:border-box;border:0;border-top:1px solid #232326;font-size:15px;width:100%;background:none;color:inherit;text-align:left;font-family:inherit}.jr1-gl .r:first-child{border:0}
.jr1-gl .r em{margin-left:auto;font-style:normal;color:#98989d;font-variant-numeric:tabular-nums}.jr1-gl .r em.s{color:#fff;font-weight:600}.jr1-gl .r u{text-decoration:none;color:#636366;margin-left:-4px}
.jr1-gl .r .pc{width:38px;height:38px;border-radius:9px;background-size:cover;background-position:center;flex:0 0 auto}.jr1-gl .r .no{width:38px;height:38px;border-radius:9px;background:#232326;display:flex;align-items:center;justify-content:center;color:#98989d;font-weight:600;font-size:14px;flex:0 0 auto}
.jr1-gl .r small{display:block;color:#98989d;font-size:12px}
.jr1-gh{font-size:19px;font-weight:700;padding:22px 16px 0}
.jr1 .cta{background:linear-gradient(180deg,rgba(0,0,0,0),#000 32%)}
.jr1 .cta .btn{flex:1}.jr1 .cta .btn.gb{background:#1c1c1e;color:#fff}.jr1 .cta .btn.wb{background:#fff;color:#000}
`;
  const st = document.createElement('style'); st.id = 'jr1-css'; st.textContent = css; document.head.appendChild(st);

  /* English: only sentences new to the shared dictionary (window.__EN is global, so an entry here would also change
     the English of every approved page that shows the same sentence). Sentences the app words differently are given
     in place with L(zh, en). */
  Object.assign(window.__EN = window.__EN || {}, {
    '12月20日 · 上海徐汇 · 1.61 公里': 'Dec 20 · Xuhui, Shanghai · 1.61 km', '12月20日 · 上海徐汇': 'Dec 20 · Xuhui, Shanghai',
    '“法国梧桐”其实不姓梧桐？': 'The “French plane tree” isn’t a parasol tree?',
  });
  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, { 'no-track': '无轨迹 · 步行路线', 'stops-only': '只有站点', 'no-coords': '无坐标 · 无地图', 'no-times': '无时间', 'some-no-times': '一站无时间 · 刻度全用序号' });

  /* ---------------- states ---------------- */
  def.states = ['normal', 'in-progress', 'legacy', 'no-track', 'stops-only', 'no-coords', 'no-times', 'some-no-times', 'loading', 'missing-param', 'signed-out', 'gone', 'no-permission', 'error', 'memory-loading', 'memory-empty', 'memory-fail'];
  def.nav = { clear: true, title: '', right: [{ icon: 'share', label: '分享', on: { sheet: 'share' } }] };
  def.large = false;

  const jstate = (icon, title, cta, on) => `<div class="§center" style="min-height:560px;justify-content:center;gap:14px;display:flex;flex-direction:column;align-items:center;padding:0 32px;text-align:center"><span style="color:#8e8e93">${I(icon, 28)}</span><b style="font:700 20px var(--sysd)">${esc(title)}</b>${cta ? `<button class="btn primary" style="width:auto;padding:0 26px;height:44px"${at(on)}>${esc(cta)}</button>` : ''}</div>`;

  def.render = ({ state }) => {
    const ST = { 'missing-param': ['route', '链接已失效', '返回', { back: '' }], 'signed-out': ['person', '登录后查看战报', '登录', { push: 'login' }], gone: ['route', '这一局不存在或无权查看'], 'no-permission': ['lock', '暂时不能查看'], error: ['warn', '战报暂未加载', '重新加载', { busy: '', 'busy-then': { state: 'normal' } }] }[state];
    const head = '<i class="gp-rp" hidden></i>';
    if (state === 'loading') return `${head}<div style="padding:108px 16px 0" aria-busy="true"><div class="sk" style="height:300px;border-radius:16px"></div><div class="sk" style="height:70px;border-radius:16px;margin-top:14px"></div>${ui.skeleton('list')}</div>`;
    if (ST) return head + jstate(ST[0], ST[1], ST[2], ST[3]);
    const prog = state === 'in-progress'; const legacy = state === 'legacy';
    const stops = stopsFor(state); const route = routeFor(state, stops);
    const cur = stops.length - 1;
    const pill = prog ? L('进行中', 'In progress') : legacy ? L('主题记录', 'Theme record') : '通关';
    const sub = route && route.kind === 'track' && !prog ? '12月20日 · 上海徐汇 · 1.61 公里' : '12月20日 · 上海徐汇'; // distance only from a saved track
    const title = `<div class="jr1-tt${route ? '' : ' flow'}"><span>${esc(pill)}</span><h4 data-hero-title>${esc('一猫三主')}</h4><p>${esc(sub)}</p></div>`;
    const g3 = `<div class="jr1-g3"><div><b>${prog ? '3 / 8' : '8 / 8'}</b><small>${L('完成节点', 'Stops done')}</small></div>${prog ? '' : `<div><b>1:25</b><small>${L('用时', 'Time')}</small></div>`}<div><b>${prog ? '280' : '720'}</b><small>${L('解谜分', 'Puzzle points')}</small></div></div>`.replace('jr1-g3"', prog ? 'jr1-g3" style="grid-template-columns:repeat(2,1fr)"' : 'jr1-g3"');
    const hero = route ? `<div class="jr1-hero">
        <div class="jr1-map" aria-hidden="true"><div class="ly"><svg viewBox="0 0 1752 1678">${route.kind === 'stops' ? '' : `<path data-r="0" fill="none" stroke="#8a8a8f" stroke-width="13" stroke-linecap="round" stroke-linejoin="round"/><path data-r="1" fill="none" stroke="#fff" stroke-width="16" stroke-linecap="round" stroke-linejoin="round"/>`}</svg>${stops.map((s) => `<div class="dt" style="left:${s.xy[0]}px;top:${s.xy[1]}px"></div>`).join('')}<div class="wk"></div></div><span class="osm">© OpenStreetMap</span></div>
        <div class="jr1-fd"></div>
        ${title}
        <div class="jr1-stp"><div class="im" data-j="im"></div><div><b data-j="nm"></b><small data-j="tm"></small></div></div>
        <div class="jr1-scb" role="slider" tabindex="0" aria-label="${esc(L('站点刻度', 'Stop ruler'))}" aria-valuemin="1" aria-valuemax="${stops.length}" aria-valuenow="${cur + 1}" aria-valuetext="${esc(axText(stops[cur], cur))}"><div class="tr"></div></div><div class="jr1-ndl"></div>
      </div>` : title;
    const rows = [
      prog ? null : `<button class="r" type="button"${at({ sheet: 'rank' })}>名次<em class="s">${L('第 12 名', 'No. 12')}</em><u>›</u></button>`,
      `<div class="r">提示扣减<em>${L('−40 分', '−40 pts')}</em></div>`,
      legacy ? null : `<div class="r">主题背包<em>${L('3 件', '3 items')}</em></div>`,
      legacy ? null : `<button class="r" type="button"${at({ sheet: 'memory' })}>本局回忆<em></em><u>›</u></button>`,
      `<button class="r" type="button"${at({ push: 'journey-seats' })}>同行席位<em>${L('4 人', '4 people')}</em><u>›</u></button>`,
    ].filter(Boolean).join('');
    const nodes = stops.map((s, i) => {
      const inner = `${s.ph >= 0 ? `<div class="pc" style="background-image:url(${PH[s.ph]})"></div>` : `<div class="no">${i + 1}</div>`}<div>${esc(s.name)}<small>${esc(s.kind)}</small></div><em>${s.pts}</em>`;
      return s.ph >= 0 ? `<button class="r" type="button"${at({ sheet: 'nodephoto' })} data-ph="${s.ph}" aria-label="${esc(s.name + '，' + s.kind + '，' + s.pts + ' 分，看照片')}">${inner}</button>` : `<div class="r">${inner}</div>`;
    }).join('');
    const cta = prog ? '<button class="btn secondary" data-busy data-busy-then=\'{"toast":"已是最新结果"}\'>刷新结果</button>' : `<button class="btn gb"${at({ push: 'journey-settle' })}>结算</button><button class="btn wb"${at({ sheet: 'share' })}>分享</button>`;
    return `${head}${hero}${g3}<div class="jr1-gl">${rows}</div><div class="jr1-gh">节点</div><div class="jr1-gl">${nodes}</div><div style="height:40px"></div><div class="cta">${cta}</div>`;
  };

  /* ---------------- sheets (neutral; replace the palette-passed ones) ---------------- */
  const oldRank = def.sheets && def.sheets.rank;
  def.sheets = {
    // the approved board, its medal colours and warm cells turned grey (avatars keep theirs)
    // the 我 chip: one glyph, which the page translator leaves as it is, so its English (shared dictionary: Me) is set here
    rank: oldRank ? (ctx) => { const me = (h) => h.replace(/(<span class="chip"[^>]*>)我(<\/span>)/, (m, a, z) => a + esc(EN('我')) + z); const v = oldRank(ctx); return v && v.html ? Object.assign({}, v, { html: me(P.ui1.grey(v.html)) }) : me(P.ui1.grey(v)); } : () => '<h4>榜单</h4>',
    memory: (ctx) => {
      if (ctx.state === 'memory-loading') return `<h4>本局回忆</h4><div class="pad">${ui.skeleton('list')}</div>`;
      if (ctx.state === 'memory-fail') return `<h4>本局回忆</h4><div class="pad" style="text-align:center"><b>回忆暂未加载</b><button class="btn primary" style="margin-top:16px" data-busy data-busy-then='{"state":"normal"}'>重试</button></div>`;
      if (ctx.state === 'memory-empty') return `<h4>本局回忆</h4><div class="pad" style="text-align:center;padding:28px 16px"><b>这一局还没有回忆</b></div>`;
      const stops = stopsFor(ctx.state);
      return `<h4>本局回忆</h4><div class="pad"><div class="small muted" style="margin-bottom:12px">探索者 · 阿柚 · 小北</div>${stops.map((s) => `<div class="row" style="align-items:flex-start;gap:12px;margin-bottom:14px"><span style="width:10px;height:10px;border-radius:5px;background:#fff;margin-top:6px;flex:0 0 auto"></span><div style="flex:1"><div class="between"><b>${esc(s.name)}</b>${s.time ? `<span class="tiny faint">${s.time}</span>` : ''}</div>${s.ph >= 0 ? `<img src="${PH[s.ph]}" alt="" style="width:100%;height:130px;object-fit:cover;border-radius:12px;margin-top:8px">` : ''}</div></div>`).join('')}</div>`;
    },
    nodephoto: () => ({ cover: true, html: `<div class="pad" style="padding-top:110px"><img data-j="np" src="${PH[0]}" alt="节点照片" style="width:100%;border-radius:16px"></div>` }),
  };

  /* ---------------- bind: map + ruler ---------------- */
  const G = 66; // px per stop on the ruler (design)
  def.bind = (root, ctx) => {
    const state = ctx.state;
    if (['memory-loading', 'memory-empty', 'memory-fail'].includes(state)) setTimeout(() => { if (root.isConnected) P.openSheet('memory'); }, 80);
    root.classList.add('jr1');
    P.ui1.greyDOM(root); // inline colours of any later layer
    root.addEventListener('click', (e) => { const b = e.target.closest('[data-ph]'); if (b) setTimeout(() => { const im = document.querySelector('[data-j="np"]'); if (im) im.src = PH[+b.dataset.ph]; }, 0); }, true);
    const map = root.querySelector('.jr1-map'); const scb = root.querySelector('.jr1-scb'); if (!map || !scb) return;
    const stops = stopsFor(state); const route = routeFor(state, stops); const N = stops.length; const MAX = N - 1;
    const ly = map.querySelector('.ly'); const wk = map.querySelector('.wk'); const r0 = map.querySelector('[data-r="0"]'); const r1 = map.querySelector('[data-r="1"]');
    const T = route.L[route.L.length - 1];
    // the map starts --jr1-up above the hero (behind status bar + nav); the map below the nav keeps its centre where the picture allows.
    // The picture is zoomed 1.15x and clamped so none of its edges shows; route, stops and map share one transform.
    const hero = root.querySelector('.jr1-hero');
    const place = () => {
      const upH = hero.offsetTop || 100; hero.style.setProperty('--jr1-up', upH + 'px');
      const w = map.clientWidth || 402; const h = map.clientHeight || 418 + upH;
      const s0 = 0.22 * w / 320; const s = Math.max(s0 * 1.15, w / 1752, h / 1678); const cl = (v, lo) => Math.min(0, Math.max(lo, v));
      // markers and line keep their former size on screen
      ly.style.setProperty('--jr1-k', (s0 / s).toFixed(4)); if (r0) { r0.setAttribute('stroke-width', (13 * s0 / s).toFixed(2)); r1.setAttribute('stroke-width', (16 * s0 / s).toFixed(2)); }
      ly.style.transform = `translate(${cl(w * 0.5 - 886 * s, w - 1752 * s)}px,${cl(upH + (h - upH) * 0.5 - 870 * s, h - 1678 * s)}px) scale(${s})`;
    };
    place(); requestAnimationFrame(place);
    if (window.ResizeObserver) new ResizeObserver(place).observe(map);
    let len = 0;
    if (r0) { const d = 'M' + route.pts.map((p) => p.join(' ')).join('L'); r0.setAttribute('d', d); r1.setAttribute('d', d); len = r1.getTotalLength(); r1.style.strokeDasharray = len; }
    // in-progress: the grey line is the whole saved track so far plus the rest; the walked part ends at the last stop reached
    const tr = scb.querySelector('.tr');
    tr.innerHTML = stops.map((s, i) => { let h = ''; for (let j = 0; j < 6; j++) { if (i === MAX && j) break; h += `<i${j ? '' : ' class="M"'} data-p="${i + j / 6}" style="left:${i * G + j * G / 6}px"></i>`; } return h + `<em style="left:${i * G}px">${numbered(stops) ? i + 1 : s.time}</em>`; }).join('');
    const ticks = [...tr.querySelectorAll('i')]; const ems = [...tr.querySelectorAll('em')];
    const im = root.querySelector('[data-j="im"]'); const nm = root.querySelector('[data-j="nm"]'); const tm = root.querySelector('[data-j="tm"]');
    let last = -1; let cur = MAX; let spring = null;
    function show(v, quiet) {
      const vc = Math.max(0, Math.min(MAX, v));
      tr.style.transform = `translateX(${-v * G}px)`;
      const i = Math.min(Math.max(0, MAX - 1), Math.floor(vc)); const f = MAX ? vc - i : 0;
      const d = MAX ? route.sd[i] + (route.sd[i + 1] - route.sd[i]) * f : route.sd[0];
      const p = atOn(route.pts, route.L, d);
      if (r1) r1.style.strokeDashoffset = len * (1 - d / (T || 1));
      wk.style.left = p[0] + 'px'; wk.style.top = p[1] + 'px';
      ticks.forEach((t) => t.classList.toggle('on', +t.dataset.p <= vc + 0.01));
      const n = Math.round(vc);
      if (n !== last) {
        if (last >= 0 && !quiet && P.haptic) P.haptic('light'); // one light haptic per stop
        last = n; const s = stops[n];
        ems.forEach((e, k) => e.classList.toggle('on', k === n));
        nm.textContent = EN(s.name); tm.textContent = stopLine(s, n);
        const ph = photoAt(stops, n); im.style.backgroundImage = ph ? `url(${ph})` : 'none'; im.textContent = ph ? '' : String(n + 1);
        scb.setAttribute('aria-valuenow', String(n + 1)); scb.setAttribute('aria-valuetext', axText(s, n));
      }
    }
    // spring in px so P.spring's thresholds fit; response .48 s, damping 1 ≈ the design's k 170 / c 26; v0 = finger speed
    function settle(target, v0) { if (spring) spring.stop(); const from = cur * G; spring = P.spring({ from, to: target * G, v0: v0 * G, response: 0.48, damping: 1, onUpdate: (x) => { cur = x / G; show(cur); }, onDone: () => { cur = target; show(cur); spring = null; } }); }
    let x0 = null; let c0 = 0; let vx = 0; let lx = 0; let lt = 0;
    scb.addEventListener('pointerdown', (e) => { if (spring) { spring.stop(); spring = null; } x0 = lx = e.clientX; lt = e.timeStamp; c0 = cur; vx = 0; try { scb.setPointerCapture(e.pointerId); } catch (_) { /* synthetic events */ } });
    scb.addEventListener('pointermove', (e) => {
      if (x0 === null) return;
      cur = c0 - (e.clientX - x0) / G; if (cur < 0) cur *= 0.35; if (cur > MAX) cur = MAX + (cur - MAX) * 0.35; // 1:1, rubber band past the ends
      const dt = e.timeStamp - lt; if (dt > 0) vx = (e.clientX - lx) / dt; lx = e.clientX; lt = e.timeStamp; show(cur);
    });
    const up = () => { if (x0 === null) return; x0 = null; const target = Math.max(0, Math.min(MAX, Math.round(cur - vx * 120 / G))); settle(target, -vx * 1000 / G); };
    scb.addEventListener('pointerup', up); scb.addEventListener('pointercancel', up);
    scb.addEventListener('keydown', (e) => {
      const k = e.key; let t = null; const n = Math.round(cur);
      if (k === 'ArrowLeft' || k === 'ArrowDown') t = Math.max(0, n - 1); else if (k === 'ArrowRight' || k === 'ArrowUp') t = Math.min(MAX, n + 1); else if (k === 'Home') t = 0; else if (k === 'End') t = MAX;
      if (t === null) return; e.preventDefault(); settle(t, 0);
    });
    show(cur, true);
    new ResizeObserver(place).observe(map);
  };
})(window.Proto);
