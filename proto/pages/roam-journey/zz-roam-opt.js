/* roam-journey · optimisations (12-12, FEATURE-GAPS #2 #6 #11 #12 #17 #21 + ADA map craft):
   roam-session gains crash recovery ("继续上次的漫游？"), background-location permission states, nearby explorers
   (presence dots, runner card, say-hi, privacy toggle), a reward chooser after each discovery, a timed challenge,
   the official-event overlay + task list, a VoiceOver list alternative for the map, and an offline banner.
   roam-map gains pin clustering when zoomed out and the same list alternative. The passport gets a streak + EXP card.
   Implemented by wrapping the existing page objects (roam.js / passport.js stay untouched). */
(function (P) {
  'use strict';
  const RJ = P.rj; if (!RJ) return;
  const I = P.icon; const esc = P.esc; const ui = P.ui;
  const RUNNERS = [
    { id: 'r1', name: '林野', av: 'assets/member/memoji-1.webp', x: 56, y: 38, pct: 31, km: 2.4, note: '正在走苏州河沿岸', sameTeam: false },
    { id: 'r2', name: '阿柚', av: 'assets/member/memoji-2.webp', x: 34, y: 55, pct: 18, km: 1.1, note: '刚点亮 外滩源', sameTeam: true },
    { id: 'r3', name: '老周', av: 'assets/member/memoji-3.webp', x: 70, y: 62, pct: 44, km: 5.6, note: '在挑战 · 外白渡桥', sameTeam: false },
  ];
  const O = (P.data.roamOpt = P.data.roamOpt || { visible: true, hi: {}, challenge: { left: 15 * 60, accepted: false }, eventTasks: [true, true, false, false], streak: 6 });

  if (!document.getElementById('roam-opt-css')) {
    const st = document.createElement('style'); st.id = 'roam-opt-css';
    st.textContent = `
.ro-runners{position:absolute;inset:0;z-index:4;pointer-events:none}
.ro-run{position:absolute;transform:translate(-50%,-50%);pointer-events:auto;width:34px;height:34px;border-radius:50%;border:2px solid #fff;background:center/cover #333;box-shadow:0 0 0 4px rgba(10,132,255,.25),0 4px 10px rgba(0,0,0,.35);cursor:pointer;animation:roPulse 3s ease-in-out infinite}
.ro-run.team{box-shadow:0 0 0 4px rgba(48,209,88,.35),0 4px 10px rgba(0,0,0,.35)}
@keyframes roPulse{50%{transform:translate(-50%,-50%) scale(1.08)}}
.ro-chips{position:absolute;left:16px;right:16px;top:176px;z-index:22;display:flex;gap:8px;flex-wrap:wrap}
.ro-chip{height:32px;padding:0 12px;border-radius:16px;border:0;background:rgba(28,28,32,.72);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);color:#fff;font:600 13px var(--sys);display:inline-flex;align-items:center;gap:6px;cursor:pointer}
.ro-chip .av{display:flex}.ro-chip .av img{width:18px;height:18px;border-radius:50%;margin-left:-5px;border:1.5px solid #222}
.ro-chip.warn{background:rgba(255,159,10,.9);color:#1C1C1E}
.ro-chip.gold{background:linear-gradient(#FFE08A,#F2B705);color:#5A3B00}
.ro-card{position:absolute;left:12px;right:12px;z-index:24;border-radius:22px;background:rgba(28,28,32,.86);backdrop-filter:blur(20px) saturate(160%);-webkit-backdrop-filter:blur(20px) saturate(160%);border:.5px solid rgba(255,255,255,.14);padding:16px;color:#fff;animation:roUp .4s cubic-bezier(.2,.9,.25,1.05)}
@keyframes roUp{from{transform:translateY(20px);opacity:0}}
.ro-card h4{margin:0 0 4px;font:700 17px var(--sysd);text-align:left}
.ro-card p{margin:0 0 12px;color:rgba(255,255,255,.7);font-size:13px}
.ro-row{display:flex;gap:10px}
.ro-row .btn{flex:1}
.ro-prog{height:8px;border-radius:4px;background:rgba(255,255,255,.14);overflow:hidden;margin:8px 0}
.ro-prog i{display:block;height:100%;background:linear-gradient(90deg,#0A84FF,#30D158);border-radius:4px}
.ro-task{display:flex;align-items:center;gap:10px;padding:9px 0;border-top:.5px solid rgba(255,255,255,.1);font-size:13px}
.ro-task i{width:22px;height:22px;border-radius:50%;border:2px solid rgba(255,255,255,.4);display:grid;place-items:center;flex:0 0 auto}
.ro-task.done i{background:#30D158;border-color:#30D158}
.ro-rewards{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin:10px 0 4px}
.ro-reward{border:0;border-radius:16px;background:rgba(255,255,255,.08);color:#fff;padding:14px 6px;display:flex;flex-direction:column;align-items:center;gap:6px;font:600 13px var(--sys);cursor:pointer;transition:transform .3s cubic-bezier(.3,1.3,.5,1),background .2s}
.ro-reward b{font-size:24px}
.ro-reward.on{background:rgba(10,132,255,.35);transform:scale(1.04);box-shadow:inset 0 0 0 2px #0A84FF}
.ro-cluster{position:absolute;transform:translate(-50%,-50%);z-index:5;min-width:40px;height:40px;padding:0 10px;border-radius:22px;background:#0A84FF;color:#fff;font:800 15px var(--sys);display:grid;place-items:center;border:3px solid #fff;box-shadow:0 6px 14px rgba(0,0,0,.35);cursor:pointer}
.screen.ro-clustered .roam-journey-pin,.screen.ro-clustered [data-pin]{opacity:0;pointer-events:none}
.ro-list .row{padding:10px 0;border-top:.5px solid var(--line)}
.ro-exp{margin:12px 16px;padding:14px 16px;border-radius:22px;background:rgba(28,28,32,.72);border:.5px solid rgba(255,255,255,.1)}
.ro-exp .days{display:flex;gap:6px;margin-top:10px}
.ro-exp .days i{flex:1;height:28px;border-radius:8px;background:rgba(255,255,255,.08);display:grid;place-items:center;font:600 12px var(--sys);font-style:normal;color:rgba(255,255,255,.5)}
.ro-exp .days i.on{background:#FF9F0A;color:#1C1C1E}
`;
    document.head.appendChild(st);
  }

  const wrap = (id, fn) => { const d = P.pages[id]; if (!d) return null; return fn(d); };

  /* ---------------- roam-session ---------------- */
  wrap('roam-session', (d) => {
    const extra = ['recover', 'bg-denied', 'approx', 'nearby', 'reward', 'challenge', 'event', 'hidden'];
    d.states = d.states.concat(extra.filter((s) => !d.states.includes(s)));
    const render0 = d.render; const bind0 = d.bind;
    d.render = (ctx) => {
      if (ctx.state === 'nav' || (ctx.state && String(ctx.state).indexOf('nav-') === 0)) return render0(ctx);
      const base = extra.includes(ctx.state) ? 'normal' : ctx.state;
      let html = render0(Object.assign({}, ctx, { state: base }));
      if (['recap', 'signed-out'].includes(ctx.state)) return html;
      const visible = ctx.state !== 'hidden' && O.visible;
      const runners = ctx.state === 'no-permission' ? '' : `<div class="ro-runners" aria-hidden="${ctx.state === 'nearby' ? 'false' : 'true'}">${RUNNERS.map((r) => `<button class="ro-run${r.sameTeam ? ' team' : ''}" style="left:${r.x}%;top:${r.y}%;background-image:url(${r.av})" data-sheet="ro-runner" data-roarg="${r.id}" aria-label="附近的探索者 ${esc(r.name)}，点亮 ${r.pct}%"></button>`).join('')}</div>`;
      const chips = `<div class="ro-chips"><button class="ro-chip" data-sheet="ro-nearby" aria-label="附近 ${RUNNERS.length} 位探索者"><span class="av">${RUNNERS.map((r) => `<img src="${r.av}" alt="">`).join('')}</span>附近 ${RUNNERS.length} 人</button>${ctx.state === 'challenge' || O.challenge.accepted ? `<button class="ro-chip gold" data-state="challenge" aria-label="限时挑战进行中">⏱ <span data-ro-cd>${fmt(O.challenge.left)}</span></button>` : `<button class="ro-chip" data-state="challenge">⏱ 限时挑战</button>`}<button class="ro-chip" data-state="event">🎪 外滩夜行节</button><button class="ro-chip" data-sheet="ro-list" aria-label="用列表查看地图内容">${I('filter', 14)}列表</button>${visible ? '' : '<span class="ro-chip warn">你已对附近隐身</span>'}</div>`;
      let card = '';
      if (ctx.state === 'recover') card = `<div class="ro-card" style="top:30%"><h4>继续上次的漫游？</h4><p>昨天 21:40 · 已走 1.8 公里 · 点亮 6 个街区。App 被系统关掉了，轨迹已经保存在本机。</p><div class="ro-row"><button class="btn secondary" data-dialog='{"title":"结束并保存上次的漫游？","msg":"已走的 1.8 公里和 6 个街区都会保存，本次从零开始。","ok":"结束并保存","then":{"state":"normal"}}'>结束并保存</button><button class="btn primary" data-state="normal">继续漫游</button></div></div>`;
      if (ctx.state === 'bg-denied') card = `<div class="ro-card" style="top:186px"><h4>锁屏后不会记录轨迹</h4><p>定位权限是"使用 App 期间"。想在口袋里也点亮街区，请在设置里改为"始终"。</p><div class="ro-row"><button class="btn secondary" data-state="normal">先这样</button><button class="btn primary" data-dialog='{"title":"打开系统设置？","msg":"设置 › 城瘾 › 位置 › 始终","ok":"去设置","then":{"state":"normal"}}'>去设置</button></div></div>`;
      if (ctx.state === 'approx') card = `<div class="ro-card" style="top:186px"><h4>精确位置已关闭</h4><p>大概位置误差约 1 公里，街区不会被点亮，打卡也无法确认。</p><button class="btn primary" style="width:100%" data-dialog='{"title":"允许使用精确位置？","msg":"仅在漫游时使用","ok":"允许","then":{"state":"normal"}}'>打开精确位置</button></div>`;
      if (ctx.state === 'challenge') card = `<div class="ro-card" style="bottom:150px"><h4>限时挑战 · 外白渡桥</h4><p>15 分钟内走到外白渡桥并打卡，奖励 ✦50 和一枚"桥"字印。距离 640 m，步行约 9 分钟。</p><div class="ro-prog"><i style="width:${Math.round((1 - O.challenge.left / 900) * 100)}%"></i></div><div class="ro-row"><button class="btn secondary" data-state="normal">${O.challenge.accepted ? '收起' : '不了'}</button><button class="btn primary" data-roact="ch-accept">${O.challenge.accepted ? '导航过去' : '接受挑战'}</button></div></div>`;
      if (ctx.state === 'event') card = `<div class="ro-card" style="top:170px"><h4>🎪 外滩夜行节 · 官方活动</h4><p>全城一起点亮外滩：集体进度 68%，今晚 22:00 结束。</p><div class="ro-prog"><i style="width:68%"></i></div>${['走到外滩源并打卡', '拍一张外白渡桥夜景', '和 1 位附近的人打招呼', '点亮 3 个新街区'].map((t, i) => `<div class="ro-task${O.eventTasks[i] ? ' done' : ''}"><i>${O.eventTasks[i] ? I('check', 12) : ''}</i>${t}${O.eventTasks[i] ? '' : `<button class="link" style="margin-left:auto" data-roact="task" data-i="${i}">去完成</button>`}</div>`).join('')}<div class="ro-row" style="margin-top:12px"><button class="btn secondary" data-state="normal">收起</button><button class="btn primary" data-push="official-detail">活动详情</button></div></div>`;
      if (ctx.state === 'reward') card = rewardCard();
      if (ctx.state === 'nearby') card = `<div class="ro-card" style="bottom:150px"><h4>附近 ${RUNNERS.length} 位探索者</h4><p>头像只显示大致位置，误差约 200 m。</p>${RUNNERS.map((r) => `<div class="ro-task"><img src="${r.av}" alt="" style="width:30px;height:30px;border-radius:50%"><div style="flex:1"><b>${esc(r.name)}</b><div class="tiny muted">${esc(r.note)} · 点亮 ${r.pct}%</div></div><button class="btn small secondary" data-roact="hi" data-id="${r.id}">${O.hi[r.id] ? '已打招呼' : '打招呼'}</button></div>`).join('')}</div>`;
      html = html.replace('<div class="roam-journey-hud">', `${visible ? runners : ''}<div class="roam-journey-hud">`);
      return html + chips + card;
    };
    d.bind = (root, ctx) => {
      const base = extra.includes(ctx.state) ? 'normal' : ctx.state;
      if (bind0) bind0(root, Object.assign({}, ctx, { state: base }));
      const cd = root.querySelector('[data-ro-cd]');
      if (cd) { const iv = setInterval(() => { if (!root.isConnected) return clearInterval(iv); O.challenge.left = Math.max(0, O.challenge.left - 1); cd.textContent = fmt(O.challenge.left); }, 1000); }
      // after each check-in, offer a reward choice (MP: discover-reward chooser)
      if (RJ.liveCtl && !RJ.liveCtl._ro) { const c0 = RJ.liveCtl.checkin; RJ.liveCtl.checkin = function (id) { c0.call(this, id); RJ.lastFind = id; setTimeout(() => { if (root.isConnected) P.nav.setState('reward'); }, 1900); }; RJ.liveCtl._ro = true; }
    };
    const sheets0 = d.sheets || {};
    d.sheets = Object.assign({}, sheets0, {
      'ro-runner': () => { const r = RUNNERS.find((x) => x.id === RJ.roArg) || RUNNERS[0]; return `<h4>${esc(r.name)}</h4><div class="pad gap12" style="align-items:center;text-align:center"><img src="${r.av}" alt="" style="width:72px;height:72px;border-radius:50%"><div class="muted">${esc(r.note)}</div><div class="row" style="justify-content:center;gap:18px"><div><b style="font:700 20px var(--sysd)">${r.pct}%</b><div class="tiny muted">点亮城市</div></div><div><b style="font:700 20px var(--sysd)">${r.km}</b><div class="tiny muted">今天公里</div></div></div><div class="row" style="width:100%"><button class="btn secondary" data-push="friend-profile" data-params='{"name":"${esc(r.name)}"}'>看主页</button><button class="btn primary" data-roact="hi" data-id="${r.id}">打招呼 👋</button></div><div class="tiny muted">打招呼会发一条私信，对方可以忽略。</div></div>`; },
      'ro-nearby': () => `<h4>附近的探索者</h4><div class="pad gap12">${RUNNERS.map((r) => `<div class="row"><img src="${r.av}" alt="" style="width:40px;height:40px;border-radius:50%"><div style="flex:1"><b>${esc(r.name)}</b>${r.sameTeam ? ' <span class="chip green">队友</span>' : ''}<div class="tiny muted">${esc(r.note)} · 点亮 ${r.pct}%</div></div><button class="btn small secondary" data-roact="hi" data-id="${r.id}">打招呼</button></div>`).join('')}<div class="between" style="padding-top:6px;border-top:.5px solid var(--line)"><div><b>对附近的人可见</b><div class="tiny muted">关闭后别人看不到你，你也看不到别人</div></div><button class="toggle${O.visible ? ' on' : ''}" data-roact="vis" aria-label="对附近的人可见"></button></div></div>`,
      'ro-list': () => { const L = RJ.live; return `<h4>地图内容</h4><div class="pad ro-list"><div class="group-title" style="margin:0 0 6px">据点</div>${['p1', 'p2', 'p3', 'p4'].map((id) => { const p = RJ.poi(id); const done = L.done.has(id); return `<div class="row" role="button" data-rjact="sheet" data-name="poi" data-arg="${id}"><span style="width:10px;height:10px;border-radius:5px;background:${p.tone}"></span><div style="flex:1"><b>${esc(p.name)}</b><div class="tiny muted">${esc(p.kind)} · ${done ? '已打卡' : L.arrived.has(id) ? '已到达，可打卡' : '未到达'}</div></div>${done ? I('check', 16) : ''}</div>`; }).join('')}<div class="group-title" style="margin:14px 0 6px">附近的人</div>${RUNNERS.map((r) => `<div class="row"><img src="${r.av}" alt="" style="width:26px;height:26px;border-radius:50%"><div style="flex:1"><b>${esc(r.name)}</b><div class="tiny muted">约 ${Math.round(200 + r.x * 6)} m · ${esc(r.note)}</div></div></div>`).join('')}<div class="group-title" style="margin:14px 0 6px">已点亮街区</div><div class="small muted">${[...L.lit].length ? [...L.lit].map((id) => (RJ.geo.DISTRICTS.find((x) => x.id === id) || { name: id }).name).join('、') : '还没有'}</div></div>`; },
    });
  });
  function fmt(s) { return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`; }
  function rewardCard() {
    const p = RJ.poi(RJ.lastFind || 'p2');
    return `<div class="ro-card" style="bottom:150px"><h4>发现了 ${esc(p.name)}，选一份奖励</h4><p>三选一，选好就收进护照。</p><div class="ro-rewards">${[['✦', '城币 +20', 'coin'], ['🎟️', '合作店 9 折', 'coupon'], ['📮', '城市邮票', 'stamp']].map(([e, t, k], i) => `<button class="ro-reward${i === 0 ? ' on' : ''}" data-roact="pick" data-k="${k}" aria-label="${t}"><b>${e}</b>${t}</button>`).join('')}</div><button class="btn primary" style="width:100%;margin-top:8px" data-roact="claim">收下</button></div>`;
  }
  // actions (own delegation so other lanes' handlers aren't affected)
  document.addEventListener('click', (e) => {
    const s = e.target.closest('[data-roarg]'); if (s) RJ.roArg = s.dataset.roarg;
    const t = e.target.closest('[data-roact]'); if (!t) return;
    const k = t.dataset.roact;
    if (k === 'hi') { O.hi[t.dataset.id] = true; t.textContent = '已打招呼'; P.toast('已打招呼 · 对方会收到一条私信'); }
    if (k === 'vis') { O.visible = !O.visible; t.classList.toggle('on', O.visible); P.toast(O.visible ? '附近的人能看到你' : '已对附近隐身'); }
    if (k === 'pick') { t.parentNode.querySelectorAll('.ro-reward').forEach((x) => x.classList.toggle('on', x === t)); }
    if (k === 'claim') { const on = document.querySelector('.ro-reward.on'); P.toast('已收下 · ' + (on ? on.textContent.trim() : '奖励')); P.nav.setState('normal'); }
    if (k === 'ch-accept') { if (!O.challenge.accepted) { O.challenge.accepted = true; P.toast('挑战开始 · 15 分钟'); P.nav.setState('normal'); } else P.toast('已在地图 App 打开步行路线'); }
    if (k === 'task') { O.eventTasks[+t.dataset.i] = true; P.toast('任务完成 · 集体进度 +1%'); P.nav.setState('event'); }
  });

  /* ---------------- roam-map: clustering + list ---------------- */
  wrap('roam-map', (d) => {
    if (!d.states.includes('zoomed-out')) d.states = d.states.concat(['zoomed-out']);
    const render0 = d.render; const bind0 = d.bind;
    d.render = (ctx) => {
      const html = render0(Object.assign({}, ctx, { state: ctx.state === 'zoomed-out' ? 'normal' : ctx.state }));
      const clusters = ctx.state === 'zoomed-out' ? [[30, 34, 6, '外滩一带'], [62, 46, 4, '苏州河'], [44, 66, 9, '新天地']].map(([x, y, n, name]) => `<button class="ro-cluster" style="left:${x}%;top:${y}%" data-state="normal" aria-label="${name}，${n} 个据点，点开放大">${n}</button>`).join('') : '';
      return html + clusters + `<div style="position:absolute;right:16px;top:108px;z-index:21" class="row"><button class="ro-chip" data-state="${ctx.state === 'zoomed-out' ? 'normal' : 'zoomed-out'}" aria-label="${ctx.state === 'zoomed-out' ? '放大地图' : '缩小地图'}">${ctx.state === 'zoomed-out' ? '＋ 放大' : '－ 缩小'}</button><button class="ro-chip" data-sheet="ro-list" aria-label="用列表查看地图内容">${I('filter', 14)}列表</button></div>`;
    };
    d.bind = (root, ctx) => { if (bind0) bind0(root, ctx); root.classList.toggle('ro-clustered', ctx.state === 'zoomed-out'); };
    // AUDIT-5 P0-1: the list rows (and any pin using pinSheet:'poi') open the same 据点 sheet as roam-session
    d.sheets = Object.assign({}, d.sheets || {}, { 'ro-list': (c) => P.pages['roam-session'].sheets['ro-list'](c), poi: (c) => P.pages['roam-session'].sheets.poi(c) });
  });

  /* ---------------- passport: streak + EXP ---------------- */
  const wrapPassport = () => wrap('roam-passport', (d) => {
    if (d._roExp) return; d._roExp = true;
    const render0 = d.render;
    d.render = (ctx) => {
      const html = render0(ctx);
      if (['loading', 'error', 'guest', 'signed-out'].includes(ctx.state)) return html;
      const exp = `<div class="ro-exp"><div class="between"><div><b style="font:700 17px var(--sysd)">🔥 连续漫游 ${O.streak} 天</b><div class="tiny muted">明天再走 500 m 就是 7 天</div></div><div style="text-align:right"><b>Lv.6</b><div class="tiny muted">还差 120 EXP</div></div></div><div class="ro-prog"><i style="width:72%"></i></div><div class="days">${(P.lang() === 'en' ? ['M', 'T', 'W', 'T', 'F', 'S', 'S'] : ['一', '二', '三', '四', '五', '六', '日']).map((w, i) => `<i class="${i < O.streak ? 'on' : ''}" translate="no">${w}</i>`).join('')}</div></div>`;
      const m = html.match(/<div[^>]*class="lt"[^>]*>[^<]*<\/div>/); return m ? html.replace(m[0], m[0] + exp) : exp + html;
    };
  });
  const st0 = P.start; P.start = function () { const r = st0.apply(this, arguments); setTimeout(wrapPassport, 0); return r; };
})(window.Proto);
