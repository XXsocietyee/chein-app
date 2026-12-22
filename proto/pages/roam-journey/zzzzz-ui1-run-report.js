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
   play-recap and game-recap are retired: P.aliases sends every push to journey-report (files kept). */
(function (P) {
  'use strict';
  const def = P.pages['journey-report']; if (!def) return;
  const esc = P.esc; const I = P.icon; const at = P.ui.attrs; const ui = P.ui;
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

  /* route source for a state: saved track → walking route between the stops → stops only → none */
  function routeFor(state, stops) {
    if (state === 'no-coords') return null;
    if (state === 'stops-only') { const pts = stops.map((s) => s.xy); const L = cum(pts); return { kind: 'stops', pts, L, sd: L.slice() }; }
    if (state === 'no-track') { const pts = stops.map((s) => s.xy); const L = cum(pts); return { kind: 'walk', pts, L, sd: L.slice() }; }
    return { kind: 'track', pts: TRACK, L: TL, sd: stops.map((s) => s.d) };
  }
  const stopsFor = (state) => (state === 'in-progress' ? STOPS.slice(0, 3) : STOPS);
  const photoAt = (stops, n) => { for (let i = n; i >= 0; i--) if (stops[i].ph >= 0) return PH[stops[i].ph]; return ''; };
  const noTimes = (state) => state === 'no-times';
  const stopLine = (state, s, n) => (noTimes(state) ? `第 ${n + 1} 站` : `第 ${n + 1} 站 · ${s.time}`);
  const axText = (state, s, n) => `第 ${n + 1} 站，${s.name}${noTimes(state) ? '' : '，' + s.time}`;

  /* ---------------- CSS (copied from ui1-roam/index.html · C run report; tokens forced neutral) ---------------- */
  const NEUTRAL = '--bg:#000;--surface:#0A0A0B;--surface2:#141416;--elev:#1C1C1E;--raised:#2A2A2C;--strong:#3B3B3D;--ink:#F8F8F8;--ink2:#C7C7C7;--ink3:#A8A8A8;--ph:#9E9E9E;--line:rgba(255,255,255,.10);--link:#F8F8F8;--glass:rgba(40,40,44,.55);--glass-strong:rgba(28,28,30,.86);--glass-edge:rgba(255,255,255,.16);--r4-paper:#000;--r4-card:#1C1C1E;--r4-raised:#2A2A2C;--r4-ink:#F8F8F8;--r4-ink2:#C7C7C7;--r4-ink3:#A8A8A8;--r4-accent:#F8F8F8;--r4-seal:#F8F8F8;--r4-on-seal:#000;--r4-jade:#F8F8F8;--r4-gold:#F8F8F8;--r4-line:rgba(255,255,255,.10);--r4-pbg:#F8F8F8;--r4-pink:#000;--r4-fill:rgba(255,255,255,.10);--r4-seg:rgba(118,118,128,.32);--r4-thumb:#636366;--accent:#F8F8F8;--red:#FF453A;--fk-fill:#1C1C1E;--fk-fill-f:#2A2A2C;--fk-fill-e:#3A1414;--fk-err:#FF453A;--fk-pri:#F8F8F8;--fk-on-pri:#000;--fk-sec:#2A2A2C;--fk-dis:#2A2A2C;--fk-on-dis:#636366;--fk-sys:rgba(118,118,128,.24);--fk-sys2:rgba(118,118,128,.32);--fk-glass:rgba(40,40,44,.72);--fk-sk1:#1C1C1E;--fk-sk2:#2A2A2C;--fk-clear-x:#1C1C1E;--fk-info-x:#1C1C1E';
  const css = `
#phone#phone #stack#stack .screen.jr1.jr1,#phone#phone:has(#stack>.screen.jr1:not(.under):not(.leave)){${NEUTRAL}}
#phone #stack .screen.jr1.jr1{background:#000!important;color:#fff}
.jr1-hero{position:relative;height:586px;isolation:isolate}
.jr1-map{position:absolute;left:0;top:0;right:0;height:418px;overflow:hidden;background:#0c0c0c}
.jr1-map .ly{position:absolute;left:0;top:0;width:1752px;height:1678px;transform-origin:0 0;background:url(${A('bwmap.jpg')}) 0 0/1752px 1678px;will-change:transform}
.jr1-map svg{position:absolute;inset:0;width:1752px;height:1678px;overflow:visible}
.jr1-map .dt{position:absolute;width:14px;height:14px;margin:-7px;border-radius:50%;background:#000;border:3px solid #fff;transform:scale(3)}
.jr1-map .wk{position:absolute;width:26px;height:26px;margin:-13px;border-radius:50%;background:#fff;border:6px solid #000;box-shadow:0 0 0 3px #fff,0 0 0 26px rgba(255,255,255,.14);transform:scale(2.6)}
.jr1-map .osm{position:absolute;right:8px;top:96px;font-size:9px;color:rgba(255,255,255,.45);z-index:3}
.jr1-fd{position:absolute;left:0;right:0;top:0;height:418px;background:linear-gradient(180deg,rgba(0,0,0,.72) 0,rgba(0,0,0,0) 26%,rgba(0,0,0,0) 62%,#000 100%);z-index:2;pointer-events:none}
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

  Object.assign(window.__EN = window.__EN || {}, {
    '通关': 'Cleared', '进行中': 'In progress', '本局战报': 'Run report', '主题记录': 'Theme record', '完成节点': 'Stops done', '用时': 'Time', '解谜分': 'Puzzle score',
    '名次': 'Rank', '提示扣减': 'Hint deduction', '主题背包': 'Theme bag', '本局回忆': 'Run memories', '同行席位': 'Seats', '节点': 'Stops', '结算': 'Settle', '分享': 'Share', '刷新结果': 'Refresh result',
    '一猫三主': 'One Cat, Three Owners', '12 月 20 日 · 上海徐汇 · 1.61 公里': 'Dec 20 · Xuhui, Shanghai · 1.61 km', '12 月 20 日 · 上海徐汇': 'Dec 20 · Xuhui, Shanghai',
    '拍照': 'Photo', '问答': 'Quiz', '选择': 'Choice', '拖动刻度，把这一局再走一遍': 'Drag the ruler to walk the run again',
    '没有轨迹 · 按站点之间的步行路线': 'No track · walking route between stops', '只有站点': 'Stops only', '没有坐标': 'No coordinates', '没有时间': 'No times',
    '永嘉路红砖街角打卡': 'Red-brick corner, Yongjia Rd', '永嘉路的老名字': 'The old name of Yongjia Rd', '慎成里与“石库门”的由来': 'Shenchengli and the shikumen', '嘉澜庭红砖拱廊打卡': 'Red-brick arcade, Jialan Court',
    '梧桐区的理想周末下午': 'A perfect plane-tree afternoon', '“法国梧桐”其实不姓梧桐？': 'The "French plane tree" isn\u2019t a parasol tree?', '步高里牌楼与 1930 年': 'Bugaoli gate and 1930', '门楼下的温柔告别': 'A gentle goodbye under the gate',
    '战报暂未加载': "Couldn't load the report", '重新加载': 'Reload', '链接已失效': 'Link no longer works', '返回': 'Back', '登录后查看战报': 'Sign in to see the report', '登录': 'Sign in',
    '这一局不存在或无权查看': "This run doesn't exist or isn't yours", '暂时不能查看': "Can't open this yet", '加载中': 'Loading', '这一局还没有回忆': 'No memories in this run yet', '回忆暂未加载': "Couldn't load memories", '重试': 'Retry', '节点照片': 'Stop photo',
  });
  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, { 'no-track': '无轨迹 · 步行路线', 'stops-only': '只有站点', 'no-coords': '无坐标 · 无地图', 'no-times': '无时间' });

  /* ---------------- states ---------------- */
  def.states = ['normal', 'in-progress', 'legacy', 'no-track', 'stops-only', 'no-coords', 'no-times', 'loading', 'missing-param', 'signed-out', 'gone', 'no-permission', 'error', 'memory-loading', 'memory-empty', 'memory-fail'];
  def.nav = { clear: true, title: '', right: [{ icon: 'share', label: '分享', on: { sheet: 'share' } }] };
  def.large = false;

  const jstate = (icon, title, cta, on) => `<div class="§center" style="min-height:560px;justify-content:center;gap:14px;display:flex;flex-direction:column;align-items:center"><span style="color:#8e8e93">${I(icon, 28)}</span><b style="font:700 20px var(--sysd)">${esc(title)}</b>${cta ? `<button class="btn primary" style="width:auto;padding:0 26px;height:44px"${at(on)}>${esc(cta)}</button>` : ''}</div>`;

  def.render = ({ state }) => {
    const ST = { 'missing-param': ['route', '链接已失效', '返回', { back: '' }], 'signed-out': ['person', '登录后查看战报', '登录', { push: 'login' }], gone: ['route', '这一局不存在或无权查看'], 'no-permission': ['lock', '暂时不能查看'], error: ['warn', '战报暂未加载', '重新加载', { busy: '', 'busy-then': { state: 'normal' } }] }[state];
    const head = '<i class="gp-rp" hidden></i>';
    if (state === 'loading') return `${head}<div style="padding:108px 16px 0" aria-busy="true"><div class="sk" style="height:300px;border-radius:16px"></div><div class="sk" style="height:70px;border-radius:16px;margin-top:14px"></div>${ui.skeleton('list')}</div>`;
    if (ST) return head + jstate(ST[0], ST[1], ST[2], ST[3]);
    const prog = state === 'in-progress'; const legacy = state === 'legacy';
    const stops = stopsFor(state); const route = routeFor(state, stops);
    const cur = stops.length - 1;
    const pill = prog ? '进行中' : legacy ? '主题记录' : '通关';
    const sub = route && route.kind === 'track' && !prog ? '12 月 20 日 · 上海徐汇 · 1.61 公里' : '12 月 20 日 · 上海徐汇'; // distance only from a saved track
    const title = `<div class="jr1-tt${route ? '' : ' flow'}"><span>${esc(pill)}</span><h4 data-hero-title>${esc('一猫三主')}</h4><p>${esc(sub)}</p></div>`;
    const g3 = `<div class="jr1-g3"><div><b>${prog ? '3 / 8' : '8 / 8'}</b><small>完成节点</small></div>${prog ? '' : '<div><b>1:25</b><small>用时</small></div>'}<div><b>${prog ? '280' : '720'}</b><small>解谜分</small></div></div>`.replace('jr1-g3"', prog ? 'jr1-g3" style="grid-template-columns:repeat(2,1fr)"' : 'jr1-g3"');
    const hero = route ? `<div class="jr1-hero">
        <div class="jr1-map" aria-hidden="true"><div class="ly"><svg viewBox="0 0 1752 1678">${route.kind === 'stops' ? '' : `<path data-r="0" fill="none" stroke="#8a8a8f" stroke-width="13" stroke-linecap="round" stroke-linejoin="round"/><path data-r="1" fill="none" stroke="#fff" stroke-width="16" stroke-linecap="round" stroke-linejoin="round"/>`}</svg>${stops.map((s) => `<div class="dt" style="left:${s.xy[0]}px;top:${s.xy[1]}px"></div>`).join('')}<div class="wk"></div></div><span class="osm">© OpenStreetMap</span></div>
        <div class="jr1-fd"></div>
        ${title}
        <div class="jr1-stp"><div class="im" data-j="im"></div><div><b data-j="nm"></b><small data-j="tm"></small></div></div>
        <div class="jr1-scb" role="slider" tabindex="0" aria-label="${esc('站点刻度')}" aria-valuemin="1" aria-valuemax="${stops.length}" aria-valuenow="${cur + 1}" aria-valuetext="${esc(axText(state, stops[cur], cur))}"><div class="tr"></div></div><div class="jr1-ndl"></div>
      </div>` : title;
    const rows = [
      prog ? null : `<button class="r" type="button"${at({ sheet: 'rank' })}>名次<em class="s">第 12 名</em><u>›</u></button>`,
      `<div class="r">提示扣减<em>−40</em></div>`,
      legacy ? null : `<div class="r">主题背包<em>3 件</em></div>`,
      legacy ? null : `<button class="r" type="button"${at({ sheet: 'memory' })}>本局回忆<em></em><u>›</u></button>`,
      `<button class="r" type="button"${at({ push: 'journey-seats' })}>同行席位<em>4 人</em><u>›</u></button>`,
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
    rank: oldRank ? (ctx) => oldRank(ctx) : () => '<h4>榜单</h4>',
    memory: (ctx) => {
      if (ctx.state === 'memory-loading') return `<h4>本局回忆</h4><div class="pad">${ui.skeleton('list')}</div>`;
      if (ctx.state === 'memory-fail') return `<h4>本局回忆</h4><div class="pad" style="text-align:center"><b>回忆暂未加载</b><button class="btn primary" style="margin-top:16px" data-busy data-busy-then='{"state":"normal"}'>重试</button></div>`;
      if (ctx.state === 'memory-empty') return `<h4>本局回忆</h4><div class="pad" style="text-align:center;padding:28px 16px"><b>这一局还没有回忆</b></div>`;
      const stops = stopsFor(ctx.state);
      return `<h4>本局回忆</h4><div class="pad">${stops.map((s) => `<div class="row" style="align-items:flex-start;gap:12px;margin-bottom:14px"><span style="width:10px;height:10px;border-radius:5px;background:#fff;margin-top:6px;flex:0 0 auto"></span><div style="flex:1"><div class="between"><b>${esc(s.name)}</b>${noTimes(ctx.state) ? '' : `<span class="tiny faint">${s.time}</span>`}</div>${s.ph >= 0 ? `<img src="${PH[s.ph]}" alt="" style="width:100%;height:130px;object-fit:cover;border-radius:12px;margin-top:8px">` : ''}</div></div>`).join('')}</div>`;
    },
    nodephoto: () => ({ cover: true, html: `<div class="pad" style="padding-top:110px"><img data-j="np" src="${PH[0]}" alt="节点照片" style="width:100%;border-radius:16px"></div>` }),
  };

  /* ---------------- bind: map + ruler ---------------- */
  const G = 66; // px per stop on the ruler (design)
  def.bind = (root, ctx) => {
    const state = ctx.state;
    if (['memory-loading', 'memory-empty', 'memory-fail'].includes(state)) setTimeout(() => { if (root.isConnected) P.openSheet('memory'); }, 80);
    root.classList.add('jr1');
    root.addEventListener('click', (e) => { const b = e.target.closest('[data-ph]'); if (b) setTimeout(() => { const im = document.querySelector('[data-j="np"]'); if (im) im.src = PH[+b.dataset.ph]; }, 0); }, true);
    const map = root.querySelector('.jr1-map'); const scb = root.querySelector('.jr1-scb'); if (!map || !scb) return;
    const stops = stopsFor(state); const route = routeFor(state, stops); const N = stops.length; const MAX = N - 1;
    const ly = map.querySelector('.ly'); const wk = map.querySelector('.wk'); const r0 = map.querySelector('[data-r="0"]'); const r1 = map.querySelector('[data-r="1"]');
    const T = route.L[route.L.length - 1];
    const place = () => { const w = map.clientWidth || 320; const h = map.clientHeight || 418; const s = 0.22 * w / 320; ly.style.transform = `translate(${w * 0.5 - 886 * s}px,${h * 0.5 - 870 * s}px) scale(${s})`; };
    place();
    let len = 0;
    if (r0) { const d = 'M' + route.pts.map((p) => p.join(' ')).join('L'); r0.setAttribute('d', d); r1.setAttribute('d', d); len = r1.getTotalLength(); r1.style.strokeDasharray = len; }
    // in-progress: the grey line is the whole saved track so far plus the rest; the walked part ends at the last stop reached
    const tr = scb.querySelector('.tr');
    tr.innerHTML = stops.map((s, i) => { let h = ''; for (let j = 0; j < 6; j++) { if (i === MAX && j) break; h += `<i${j ? '' : ' class="M"'} data-p="${i + j / 6}" style="left:${i * G + j * G / 6}px"></i>`; } return h + `<em style="left:${i * G}px">${noTimes(state) ? i + 1 : s.time}</em>`; }).join('');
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
        nm.textContent = s.name; tm.textContent = stopLine(state, s, n);
        const ph = photoAt(stops, n); im.style.backgroundImage = ph ? `url(${ph})` : 'none'; im.textContent = ph ? '' : String(n + 1);
        scb.setAttribute('aria-valuenow', String(n + 1)); scb.setAttribute('aria-valuetext', axText(state, s, n));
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

  /* ---------------- retired pages: every push of play-recap / game-recap opens journey-report ---------------- */
  P.aliases = P.aliases || {};
  P.aliases['play-recap'] = 'journey-report';
  P.aliases['game-recap'] = 'journey-report';
})(window.Proto);
