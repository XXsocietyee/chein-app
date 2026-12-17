/* gameplay · 城市定向 (city orienteering, mode 1 of /pages/play/index in the app): checkpoints on the map, a live
   timer, punch → points, penalties for skips, final score that feeds 本局计分 (orient-score, member lane). */
(function (P) {
  'use strict';
  const GP = P.gp; const ui = P.ui; const esc = P.esc; const I = P.icon;
  const CPS = [['A', '永嘉路路牌', 10, { x: 82, y: 22 }], ['B', '慎成里弄口', 20, { x: 58, y: 34 }], ['C', '嘉澜庭拱廊', 20, { x: 46, y: 55 }], ['D', '襄阳南路转角', 30, { x: 52, y: 68 }], ['E', '步高里牌楼', 40, { x: 80, y: 66 }]];
  const O = { got: [], t0: 0, paused: 0, pausedAt: 0, score: 0 };
  const elapsed = () => { const now = O.pausedAt || Date.now(); return O.t0 ? Math.floor((now - O.t0 - O.paused) / 1000) : 0; };
  const fmt = (s) => `${String(Math.floor(s / 60)).padStart(2, '0')}:${String(s % 60).padStart(2, '0')}`;
  const next = () => CPS.find((c) => !O.got.includes(c[0]));
  const map = (big) => GP.map({ img: 'assets/gameplay/map-9914601-dark.jpg', streets: false, pins: CPS.map((c) => ({ x: c[3].x, y: c[3].y, label: c[0], on: { gp: 'cp-punch', cp: c[0] } })), done: O.got.length - 1, color: '#30D158', ps: big ? 0.6 : 1, me: (() => { const n = next(); const p = n ? n[3] : CPS[4][3]; return { x: p.x - 6, y: p.y + 5 }; })(), cls: big ? '' : '' });

  P.page({
    id: 'orienteering', title: '城市定向', area: '玩法', route: null,
    states: ['normal', 'running', 'checkpoint', 'paused', 'done', 'loading', 'no-location', 'not-started', 'nav', 'nav-arrive', 'nav-reroute', 'nav-weak', 'nav-paused'],
    nav: ({ state }) => (state === 'nav' || (state && state.indexOf('nav-') === 0)) ? false : { title: '城市定向 · 徐汇梧桐区', right: [{ icon: 'info', label: '规则', on: { sheet: 'rules' } }] },
    sheets: {
      rules: () => `<h4>规则</h4><div class="pad">${[['检查点', '5 个，顺序不限，到点 40 米内打卡'], ['计分', '检查点分值 + 时间奖励（60 分钟内每快 1 分钟 +1）'], ['跳过', '跳过一个检查点 −10 分'], ['提示', '每用一次提示 −5 分'], ['结算', '终点打卡后自动结算，可在本局计分里申诉']].map(([k, v]) => `<div class="gameplay-kv"><span>${k}</span><b style="text-align:right;max-width:240px">${v}</b></div>`).join('')}<div style="height:24px"></div></div>`,
      board: () => `<h4>本场榜单</h4><div class="pad">${[['河岸队', '120 分 · 38:12'], ['我', `${O.score} 分 · ${fmt(elapsed())}`], ['第一队', '90 分 · 41:05']].map(([n, v], i) => `<div class="gameplay-kv"><b>${i + 1} · ${n}</b><span>${v}</span></div>`).join('')}<div style="height:24px"></div></div>`,
    },
    render: ({ state }) => {
      if (state === 'nav' || (state && state.indexOf('nav-') === 0)) {
        const n = next();
        GP.turnNav.key = 'orient';
        GP.turnNav.patch = n ? { key: 'orient', dest: n[1], chapter: '检查点 ' + n[0], cp: n[0] } : { key: 'orient', dest: '终点', chapter: '终点', cp: 'E' };
        return GP.turnNav.view('orient', state);
      }
      if (state === 'loading') return ui.skeleton('detail');
      if (state === 'not-started') return ui.empty({ icon: 'flag', title: '城市定向计分尚未启用', detail: '活动开始后，这里会出现检查点地图', action: { label: '返回', on: { back: '' } } });
      if (state === 'no-location') return `<div class="mapbox"></div>${ui.empty({ icon: 'pin', title: '定位没开，打不了卡', detail: '在设置里打开定位；也可以扫检查点现场的码打卡', action: { label: '允许定位', on: { dialog: { title: '允许城瘾使用你的位置？', msg: '只在定向进行中使用，用于检查点打卡', ok: '允许', then: { state: 'running' } } } } })}`;
      if (state === 'normal') return `<div class="pad"><div class="gameplay-mapbox" style="height:300px">${map()}</div><div class="gameplay-h1" style="margin-top:16px">5 个检查点 · 60 分钟</div><p class="gameplay-sub" style="font-size:13px">顺序不限。到点 40 米内打卡，越快越高分。同场 3 支队伍。</p>
        <div class="group-title" style="margin-left:0">检查点</div><div class="group" style="margin:0">${CPS.map((c) => ui.cell({ title: `${c[0]} · ${c[1]}`, value: c[2] + ' 分', chev: false })).join('')}</div>
        <div class="cta" style="padding-inline:0"><button class="btn secondary" style="flex:0 0 110px" data-push="team-detail">我的队伍</button><button class="btn primary" data-gp="or-gonav">开始导航</button></div></div>`;
      if (state === 'done') {
        const t = elapsed() || 2291; const bonus = Math.max(0, 60 - Math.ceil(t / 60)); const total = (O.score || 120) + bonus;
        return `<div class="pad" style="text-align:center"><div class="gameplay-k" style="margin-top:12px">终点已打卡</div><div style="font:italic 800 96px var(--cond)" class="gameplay-or-total">${total}</div><div class="gameplay-sub">总分</div><div class="between" style="margin:24px 0">${GP.stat(fmt(t), '用时')}${GP.stat(`${O.got.length || 5}/5`, '检查点')}${GP.stat('+' + bonus, '时间奖励')}${GP.stat('第 2', '本场名次')}</div>${ui.group([{ icon: 'medal', title: '本局计分', sub: '逐条计分与申诉', on: { push: 'orient-score' } }, { icon: 'star', title: '本场榜单', on: { sheet: 'board' } }, { icon: 'share', title: '分享成绩', on: { sheet: 'share' } }]).replace('class="group"', 'class="group" style="margin:0;text-align:left"')}<div class="cta" style="padding-inline:0"><button class="btn primary" data-gp="or-reset">再跑一次</button></div></div>`;
      }
      const n = next();
      return `<div class="gameplay-full" style="top:0">${map(true)}</div><div style="position:relative;z-index:2;padding:0 12px"><div class="gameplay-card row" style="background:rgba(20,20,24,.86);backdrop-filter:blur(20px);justify-content:space-between"><div><div class="gameplay-k">用时</div><div class="gameplay-timer gameplay-or-t">${fmt(elapsed())}</div></div><div style="text-align:right"><div class="gameplay-k">得分</div><div class="gameplay-timer">${O.score}</div></div></div>
        ${state === 'paused' ? `<div class="banner" style="margin:10px 0">${I('clock', 16)}已暂停 · 计时停下，进度保留</div>` : ''}
        ${state === 'checkpoint' ? `<div class="gameplay-card gameplay-verdict" style="background:rgba(20,20,24,.92);margin-top:10px"><div class="okm">${I('check', 30)}</div><b style="font-size:20px">检查点 ${esc(O.last)} 已打卡</b><span class="gameplay-sub">+${(CPS.find((c) => c[0] === O.last) || CPS[0])[2]} 分 · ${O.got.length}/5</span><button class="btn primary" style="margin-top:8px" data-state="${O.got.length >= 5 ? 'done' : 'running'}">${O.got.length >= 5 ? '去终点结算' : '继续'}</button></div>` : ''}</div>
        <div style="position:absolute;left:12px;right:12px;bottom:30px;z-index:2"><div class="gameplay-card" style="background:rgba(20,20,24,.9);backdrop-filter:blur(20px)">${n ? `<div class="between"><div><div class="gameplay-k">最近的检查点</div><b style="font-size:17px">${n[0]} · ${esc(n[1])}</b><div class="gameplay-sub">约 180 米 · ${n[2]} 分</div></div><span class="gameplay-pill">${O.got.length}/5</span></div><div class="row" style="margin-top:12px"><button class="btn secondary" style="flex:0 0 90px" data-dialog='${esc(JSON.stringify({ title: '跳过这个检查点？', msg: '跳过会扣 10 分，且不能再回来打卡。', ok: '跳过', danger: true, then: { toast: '已跳过 · −10 分' } }))}'>跳过</button><button class="btn primary" data-gp="cp-punch" data-cp="${n[0]}">打卡</button></div>${state === 'running' ? '<button class="btn secondary" style="width:100%;margin-top:10px" data-gp="or-gonav">开始导航</button>' : ''}` : '<button class="btn primary" data-state="done">去终点结算</button>'}
        <div class="row" style="margin-top:10px;justify-content:space-around"><button class="link" style="background:none;border:0;color:var(--ink2);cursor:pointer" data-gp="or-pause">${state === 'paused' ? '继续' : '暂停'}</button><button class="link" style="background:none;border:0;color:var(--ink2);cursor:pointer" data-toast="提示：沿永嘉路往西，红砖墙后面 · −5 分">提示</button><button class="link" style="background:none;border:0;color:var(--ink2);cursor:pointer" data-sheet="board">榜单</button><button class="link" style="background:none;border:0;color:#FF6961;cursor:pointer" data-dialog='${esc(JSON.stringify({ title: '结束本局？', msg: `还有 ${5 - O.got.length} 个检查点未完成`, ok: '结束', danger: true, then: { state: 'done' } }))}'>结束</button></div></div></div>`;
    },
    bind: (root, { state }) => {
      if (state === 'nav' || (state && state.indexOf('nav-') === 0)) { GP.turnNav.mount(root, 'orient', state); return; }
      if (state === 'running' && !O.t0) O.t0 = Date.now() - 754000;
      if (state === 'done') { const c = root.querySelector('.gameplay-or-total'); if (c) GP.countUp(c, +c.textContent, 900); }
      const t = root.querySelector('.gameplay-or-t'); if (!t) return;
      const iv = setInterval(() => { if (!root.isConnected) return clearInterval(iv); if (state !== 'paused') t.textContent = fmt(elapsed()); }, 1000);
    },
  });
  P.sheets = P.sheets || {};
  const armOrient = (back) => { if (!O.t0) { O.t0 = Date.now(); O.got = []; O.score = 0; O.paused = 0; O.pausedAt = 0; } GP.turnNav.key = 'orient'; GP.turnNav._armed = { page: 'orienteering', state: back, pop: false }; P.nav.setState('nav'); };
  GP.on('or-gonav', () => { const st = (location.hash.match(/state=([\w-]+)/) || [])[1] || 'normal'; armOrient(st.indexOf('nav') === 0 ? 'running' : st); });
  GP.on('or-start', () => armOrient('normal'));
  GP.on('or-reset', () => { O.t0 = 0; O.got = []; O.score = 0; P.nav.setState('normal'); });
  GP.on('or-pause', () => { if (O.pausedAt) { O.paused += Date.now() - O.pausedAt; O.pausedAt = 0; P.nav.setState('running'); } else { O.pausedAt = Date.now(); P.nav.setState('paused'); } });
  GP.on('cp-punch', (el) => { const id = el.dataset.cp; if (!id) return; if (O.got.includes(id)) return P.toast('检查点 ' + id + ' 已打过卡'); if (!O.t0) O.t0 = Date.now(); el.classList && el.classList.add('busy'); setTimeout(() => { O.got.push(id); O.score += (CPS.find((c) => c[0] === id) || [0, 0, 10])[2]; O.last = id; GP.haptic(); P.nav.setState(O.got.length >= 5 ? 'done' : 'checkpoint'); }, 600); });
})(window.Proto);
