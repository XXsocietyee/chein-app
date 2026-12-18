/* Lane roam-journey · /subpackageTools: 月度回顾, 探索目标, 那年今日, 导出探索记录. (时光胶囊 has no MP page on master — not drawn.) */
(function (P) {
  'use strict';
  const RJ = P.rj, I = P.icon, esc = P.esc, ui = P.ui, X = RJ.X;
  const AREA = '漫游工具';
  const loginMsg = (t) => RJ.banner(t || '请先登录', '登录', { push: 'login' });
  const xcxArt = (title) => `<div class="xcx-art"><div class="fig"><i></i><img src="assets/xcx/empty_state_figure.svg" alt=""></div><b>${esc(title)}</b></div>`;
  if (!document.getElementById('gl-xcx-css')) {
    const st = document.createElement('style'); st.id = 'gl-xcx-css';
    st.textContent = '.gl-seg{display:flex;margin:8px 16px 0;padding:3px;border-radius:12px;background:#1C1C1E}.gl-seg button{flex:1;height:38px;border:0;border-radius:8px;background:transparent;color:var(--ink2);font:600 15px var(--sys);cursor:pointer}.gl-seg button.on{background:#48484A;color:#fff}.gl-sec{display:flex;align-items:baseline;justify-content:space-between;margin:28px 16px 10px;font:700 20px var(--sysd)}.gl-fab{position:absolute;right:20px;bottom:34px;top:auto;float:none}';
    document.head.appendChild(st);
  }
  /* Create-form dates are the 2026-12-18 capture, not the prototype clock (2026-12-11). */
  const goalPeriods = () => {
    const day = 86400000, t0 = Date.UTC(2026, 11, 18), today = new Date(t0);
    const monday = t0 - ((today.getUTCDay() + 6) % 7) * day;
    const ymd = (ms) => { const d = new Date(ms); return d.getUTCFullYear() + '-' + String(d.getUTCMonth() + 1).padStart(2, '0') + '-' + String(d.getUTCDate()).padStart(2, '0'); };
    return [['本周', Math.max(monday, t0), monday + 7 * day], ['本月', Math.max(Date.UTC(2026, 11, 1), t0), Date.UTC(2027, 0, 1)], ['30 天', t0, t0 + 30 * day]].map(([l, a, b]) => [l, ymd(a), ymd(b)]);
  };
  const dateRow = (id, label, v, title) => `<div class="cell" data-rjact="date" data-target="${id}" data-title="${title || label}"><div class="tx"><span style="font-size:15px;color:var(--ink2)">${label}</span></div><span class="val" id="${id}">${v}</span>${P.icon('chev', 14).replace('<svg', '<svg class="chev"')}</div>`;

  /* ======================= tools-monthly-recap ======================= */
  const MR = { m: 12, kind: 0 };
  const MONTHS = { 12: { c: [5, 4, 2], w: [[1, 0, 1], [2, 1, 0], [0, 2, 1], [2, 1, 0]] }, 11: { c: [3, 2, 1], w: [[1, 1, 0], [0, 0, 1], [2, 1, 0], [0, 0, 0]] }, 10: { c: [0, 0, 0], w: [[0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0]] } };
  const ITEMS = [[['外滩源一小圈', '12-10'], ['苏州河胶片计划', '12-06'], ['老城慢行', '12-03']], [['外滩源', '12-10'], ['老门柱', '12-10']], [['芙城公园 · 老门柱', '12-10']]];
  const KINDS = ['路线', '首次地点', '城市签'];
  const mrBody = (state) => {
    const d = MONTHS[MR.m] || MONTHS[10]; const zero = state === 'empty' || !d.c.some(Boolean);
    const weeks = d.w.map((w) => w[MR.kind]); const max = Math.max(...weeks);
    const items = zero ? [] : ITEMS[MR.kind].map(([t, dt]) => [t, dt.replace(/^12/, String(MR.m))]);
    return `${state === 'error' ? RJ.banner('暂时没读到，请重试', '重试') : ''}${state === 'signed-out' ? loginMsg('请先登录后使用') : ''}
      ${state === 'loading' ? '<div class="pad small muted">正在读取当月记录…</div>' : ''}
      ${!zero && state !== 'loading' && state !== 'signed-out' ? `<div class="§hero">${d.c[0]}</div><div class="§herol">次路线完成</div><div class="§stats"><div><b>${d.c[1]}</b><span>首次地点</span></div><div><b>${d.c[2]}</b><span>城市签</span></div></div><p class="tiny faint" style="margin:10px 16px 0">仅权威完成路线会话、主题首次通关、已结算漫游地点与本人有效城市签；不从报名或客户端进度推测完成</p>` : ''}
      <div class="chips" data-pickgroup>${KINDS.map((k, i) => `<button class="${i === MR.kind ? 'sel' : ''}" data-rjact="mrKind" data-i="${i}">${k}</button>`).join('')}</div>
      ${!zero && state === 'normal' ? `<div style="font:700 17px var(--sysd);margin:18px 16px 4px">每周${KINDS[MR.kind]}</div><div class="§chart">${weeks.map((c, i) => `<div class="§col${c === max && max ? ' max' : ''}" data-rjact="mrWeek" data-label="第${i + 1}周 · ${c} 次"><b>${c}</b><div class="§bar" style="height:${max ? Math.max(6, (c / max) * 100) : 6}px"></div><span>第${i + 1}周</span></div>`).join('')}</div>` : ''}
      ${items.length && state === 'normal' ? `<div class="group">${items.map(([t, dt]) => `<div class="cell §rise" data-push="roam-record"><div class="tx"><b>${esc(t)}</b><span>2026-${dt} · ${KINDS[MR.kind]}</span></div></div>`).join('')}</div><div class="tiny faint" style="text-align:center;margin:14px;cursor:pointer" data-rjact="mrMore">读取下一页</div>` : state === 'normal' || state === 'empty' ? '<div style="text-align:center;font:700 15px var(--sysd);margin:50px 0">这一类本月没有记录</div>' : ''}`;
  };
  RJ.page({
    id: 'tools-monthly-recap', title: '月度回顾', area: AREA, route: '/subpackageTools/monthly-recap/index',
    states: ['normal', 'loading', 'empty', 'error', 'signed-out'],
    refs: { normal: 'F98-monthly-recap', 'signed-out': 'F98-monthly-recap' },
    render: ({ state }) => `${RJ.lt('月度回顾')}<div class="§mrnav"><button class="§mrarr" data-rjact="mrMonth" data-d="-1" aria-label="上个月"${MR.m <= 10 ? ' disabled' : ''}>${I('back', 18)}</button><b style="font:700 17px var(--sysd)" data-h="mlab">2026 年 ${MR.m} 月</b><button class="§mrarr" data-rjact="mrMonth" data-d="1" aria-label="下个月"${MR.m >= 12 ? ' disabled' : ''}>${I('chev', 18)}</button></div><div data-h="mrb">${mrBody(state)}</div>`,
  });
  const mrRefresh = (t) => { const s = t.closest('.screen'); const st = (s && s.dataset.page === 'tools-monthly-recap') ? (location.hash.match(/state=([\w-]+)/) || [0, 'normal'])[1] : 'normal'; P.nav.setState(st); };
  RJ.act('mrKind', (t) => { MR.kind = +t.dataset.i; mrRefresh(t); });
  RJ.act('mrMonth', (t) => { MR.m = Math.max(10, Math.min(12, MR.m + +t.dataset.d)); mrRefresh(t); });
  RJ.act('mrWeek', (t) => { t.parentNode.querySelectorAll('[data-rjact="mrWeek"]').forEach((x) => x.classList.toggle('on', x === t)); P.toast(t.dataset.label); });
  RJ.act('mrMore', (t) => { t.textContent = '正在读取…'; setTimeout(() => { const g = t.previousElementSibling; g.insertAdjacentHTML('beforeend', X(`<div class="cell §rise" data-push="roam-record"><div class="tx"><b>武康路慢走</b><span>2026-${MR.m}-01 · ${KINDS[MR.kind]}</span></div></div>`)); t.remove(); }, 600); });

  /* ======================= tools-goals ======================= */
  const GOALS = [];
  const goalRow = (g) => `<div class="§card §rise" style="cursor:pointer" data-rjact="goal" data-id="${g.id}"><div class="between"><b>${g.p} / ${g.target} ${g.unit}</b><span class="§badge ${g.b}">${g.st}</span></div><div class="§tbar"><i style="width:${Math.min(100, (g.p / g.target) * 100)}%"></i></div><div class="tiny muted">${g.a} – ${g.e} · ${g.metric}</div></div>`;
  RJ.page({
    id: 'tools-goals', title: '探索目标', area: AREA, route: '/subpackageTools/exploration-goals/index',
    states: ['normal', 'creating', 'detail', 'loading', 'empty', 'error', 'pending', 'signed-out'],
    refs: { normal: 'xcx/subpackageTools-exploration-goals__normal', creating: 'xcx/subpackageTools-exploration-goals__create', error: 'xcx/subpackageTools-exploration-goals__error__sim' },
    render: ({ state }) => {
      const head = RJ.lt('探索目标');
      const per = goalPeriods();
      const creating = state === 'creating';
      const blocked = state === 'empty' || state === 'loading' || state === 'signed-out' || state === 'error';
      const list = blocked ? [] : GOALS;
      const g = GOALS[0];
      const showEmpty = !list.length && state !== 'loading' && state !== 'error' && state !== 'signed-out';
      return `${head}${state === 'error' ? RJ.banner('目标列表没有读到', '重试') : ''}${state === 'signed-out' ? RJ.banner('请先登录') : ''}
        ${state === 'pending' ? `<div class="pad" style="margin-bottom:12px"><button class="btn primary" data-busy data-busy-then='{"state":"normal","toast":"已按原操作重试"}'>以原操作重试</button></div>` : ''}
        ${state === 'detail' && g ? `<div class="§card"><div class="tiny muted">${g.metric} · ${g.st}</div><div style="font:900 italic 56px var(--sysd)">${g.p}<span style="font:400 20px var(--sys);color:rgba(255,255,255,.8)"> / ${g.target}</span></div><div class="§tbar"><i style="width:${Math.min(100, (g.p / g.target) * 100)}%"></i></div><div class="tiny muted">${g.a} 至 ${g.e}（不含）</div><div class="row" style="margin-top:12px"><button class="§pill" data-state="normal">收起</button><button class="§pill" style="color:#F87171" data-dialog='{"title":"取消此目标？","msg":"已有进度不会删除","ok":"取消目标","cancel":"再想想","danger":true,"then":{"state":"normal"}}'>取消此目标</button></div></div>` : ''}
        ${creating ? `<div class="gl-seg"><button class="on" data-rjact="gMetric" data-u="条不同路线">不同路线数</button><button data-rjact="gMetric" data-u="个探索日">探索自然日数</button></div>
          <div class="§step"><button data-rjact="gStep" data-d="-1" aria-label="减少">−</button><b data-h="gt">5</b><button data-rjact="gStep" data-d="1" aria-label="增加">+</button></div><div style="text-align:center" class="small muted" data-h="gu">条不同路线</div>
          <div class="group-title">时间段</div><div class="chips" data-pickgroup>${per.map(([l, a, b], i) => `<button class="${i === 1 ? 'sel' : ''}" data-rjact="gPeriod" data-a="${a}" data-b="${b}">${l}</button>`).join('')}</div><div style="height:10px"></div>
          <div class="group">${dateRow('g-start', '开始', per[1][1])}${dateRow('g-end', '结束（不含）', per[1][2])}</div>
          <div class="pad gap8" style="margin:16px 0 8px"><button class="btn primary" data-rjact="gCreate">创建目标</button><button class="btn secondary" data-state="normal">先不定</button></div>` : ''}
        <div class="gl-sec">我的目标${list.length ? `<span class="tiny muted">${list.length} 个</span>` : ''}</div>
        ${state === 'loading' ? '<div class="pad small muted">正在读取…</div>' : ''}
        <div data-h="goals">${list.map(goalRow).join('')}</div>
        ${showEmpty ? xcxArt('还没有探索目标') : ''}
        <div style="height:96px"></div>${creating ? '' : `<button class="§fab gl-fab" data-state="creating" aria-label="定一个新目标">${I('plus', 24)}</button>`}`;
    },
  });
  RJ.act('goal', () => P.nav.setState('detail'));
  RJ.act('gMetric', (t) => { t.parentNode.querySelectorAll('button').forEach((x) => x.classList.toggle('on', x === t)); t.closest('.screen').querySelector('[data-h="gu"]').textContent = t.dataset.u; });
  RJ.act('gStep', (t) => { const b = t.closest('.screen').querySelector('[data-h="gt"]'); b.textContent = Math.max(1, Math.min(100, +b.textContent + +t.dataset.d)); });
  RJ.act('gPeriod', (t) => { t.parentNode.querySelectorAll('button').forEach((x) => x.classList.toggle('sel', x === t)); document.getElementById('g-start').textContent = t.dataset.a; document.getElementById('g-end').textContent = t.dataset.b; });
  RJ.act('gCreate', (t) => {
    const s = t.closest('.screen'); const a = document.getElementById('g-start').textContent, e = document.getElementById('g-end').textContent;
    if (e <= a) { P.toast('结束日期要晚于开始日期'); return; }
    t.classList.add('busy'); t.textContent = '';
    setTimeout(() => { const n = +s.querySelector('[data-h="gt"]').textContent; const u = s.querySelector('[data-h="gu"]').textContent; GOALS.unshift({ id: 'g' + Date.now(), p: 0, target: n, unit: u.replace('不同', ''), metric: u.includes('路线') ? '不同路线数' : '探索自然日数', st: '未开始', b: 'off', a, e }); P.nav.setState('normal'); P.toast('目标已创建'); }, 800);
  });

  /* ======================= tools-anniversary ======================= */
  RJ.page({
    id: 'tools-anniversary', title: '那年今日', area: AREA, route: '/subpackageTools/anniversary/index',
    states: ['normal', 'loading', 'empty', 'error', 'signed-out'],
    refs: { 'signed-out': 'F100-anniversary', normal: 'F100-anniversary' },
    render: ({ state }) => {
      const d = RJ.st.anDate || '2026-12-11'; const [, m, dd] = d.split('-');
      const cards = state === 'normal' ? [[1, '外滩夜行', '2025-' + m + '-' + dd + ' 14:00', 'fe-night.jpg'], [2, '苏州河胶片计划', '2024-' + m + '-' + dd + ' 10:20', 'shanghai-slice.jpg']] : [];
      return `${RJ.lt('那年今日')}<div class="between" style="margin:0 20px 14px"><span style="font:900 italic 64px/1 var(--sysd)">${+m}.${dd}</span><button class="§pill" data-rjact="date" data-target="an-date" data-title="换一天">换一天</button><span id="an-date" hidden>${d}</span></div>
        ${state === 'error' ? RJ.banner('回忆暂时没读到', '重试') : ''}${state === 'signed-out' ? loginMsg() : ''}
        ${state === 'loading' ? ui.skeleton('cards') : ''}
        ${cards.map(([y, t, w, img], i) => `<div class="§an" style="animation-delay:${i * 0.08}s"><div class="§ancv" style="background:linear-gradient(135deg,rgba(90,70,50,.85),rgba(30,25,21,.95)),url(assets/${img}) center/cover">${y} 年前</div><div style="padding:14px 16px 16px"><b style="font:700 17px var(--sysd)">${t}</b><div class="small" style="color:rgba(255,255,255,.8);margin:4px 0 10px">${w} 完成</div><button class="§pill" data-push="official-route" data-params='{"id":"r1"}'>查看当前路线</button></div></div>`).join('')}
        ${state === 'empty' ? '<div style="text-align:center;font:700 15px var(--sysd);margin:60px 0">这一天还没有回忆</div>' : ''}
        ${cards.length ? '<div class="tiny faint" style="text-align:center;margin:10px;cursor:pointer" data-toast="没有更多了">读取更多</div>' : ''}`;
    },
    bind: (root) => { root.addEventListener('rjdate', (e) => { RJ.st.anDate = e.detail; const st = (location.hash.match(/state=([\w-]+)/) || [0, 'normal'])[1]; P.nav.setState(e.detail.slice(5) === '12-25' ? 'empty' : st === 'empty' ? 'normal' : st); P.toast('已换到 ' + e.detail); }); },
  });

  /* ======================= tools-export ======================= */
  const RANGES = [['近 30 天', -29], ['今年', 'y'], ['近一年', -365]];
  const rng = (i) => { const t = RJ.today; const a = RANGES[i][1] === 'y' ? new Date(2026, 0, 1) : RJ.addDays(t, RANGES[i][1]); return [RJ.ymd(a), RJ.ymd(RJ.addDays(t, 1))]; };
  RJ.page({
    id: 'tools-export', title: '导出探索记录', area: AREA, route: '/subpackageTools/exploration-export/index',
    states: ['normal', 'prepared', 'reading', 'ready', 'no-records', 'error', 'stale', 'incomplete', 'signed-out'],
    refs: { 'signed-out': 'F101-exploration-export', normal: 'F101-exploration-export' },
    render: ({ state }) => {
      const head = RJ.lt('导出探索记录');
      const ri = RJ.st.exRange || 0; const [a, b] = rng(ri);
      if (state === 'normal' || state === 'error' || state === 'signed-out' || state === 'stale') return `${head}${state === 'error' ? RJ.banner('导出暂时没准备好', '重试') : ''}${state === 'stale' ? RJ.banner('来源已变化，已有部分不完整，请重新准备') : ''}${state === 'signed-out' ? loginMsg() : ''}
        <div class="chips">${RANGES.map(([l], i) => `<button class="${i === ri ? 'sel' : ''}" data-rjact="exRange" data-i="${i}">${l}</button>`).join('')}</div><div style="height:12px"></div>
        <div class="group">${dateRow('ex-a', '开始', a)}${dateRow('ex-b', '结束（不含）', b)}</div>
        <div class="pad" style="margin-top:20px"><button class="btn primary"${state === 'signed-out' ? ' disabled' : ''} data-busy data-busy-then='{"state":"prepared"}'>准备导出</button></div>`;
      const exp = state === 'no-records' ? 0 : 128; const cnt = { prepared: 0, reading: 64, ready: 128, 'no-records': 0, incomplete: 64 }[state];
      const pct = exp ? Math.round((cnt / exp) * 100) : 100;
      return `${head}<div class="§card"><div class="between" style="align-items:baseline"><span style="font:900 italic 44px var(--sysd)" data-h="pct">${pct}%</span><span class="small" style="color:rgba(255,255,255,.8)" data-h="cnt">已读取 ${cnt} / ${exp} 条</span></div><div class="§tbar"><i data-h="bar" style="width:${pct}%"></i></div></div>
        ${state === 'no-records' ? '<div class="pad small muted" style="text-align:center;margin:20px 0">这个范围内没有记录</div>' : ''}
        ${state === 'incomplete' ? RJ.banner('导出未完成，请继续读取所有分块') : ''}
        ${state === 'ready' ? `<div class="§card §exfile"><span class="§exic">探索记录</span><div><b>探索记录 · ${RANGES[ri][0]}</b><div class="tiny muted">${exp} 条 · JSONL</div></div></div>` : ''}
        <div class="pad gap8" style="margin-top:12px">${state === 'ready' ? `<button class="btn primary" data-sheet="share" aria-label="分享完整文件">分享</button><button class="btn secondary" data-busy data-busy-then='{"toast":"已保存到手机"}' aria-label="保存完整文件">保存到手机</button>` : state === 'incomplete' ? `<button class="btn primary" data-toast="导出未完成，请继续读取所有分块" aria-label="分享完整文件">分享</button><button class="btn secondary" data-state="reading">继续读取</button>` : state === 'reading' ? `<div class="small muted" style="text-align:center" data-h="rd">正在读取下一块…</div>` : state === 'prepared' ? '<button class="btn primary" data-state="reading">开始读取</button>' : ''}<button class="btn secondary" data-state="normal">重新选择范围</button></div>`;
    },
    sheets: {
      share: () => `<h4>分享完整文件</h4><div class="pad gap8"><p class="small muted">探索记录 · JSONL</p><button class="btn primary" data-busy data-busy-then='{"toast":"文件分享已完成"}'>分享</button><button class="btn secondary" data-busy data-busy-then='{"toast":"已保存到手机"}' aria-label="保存完整文件">保存完整文件</button></div>`,
    },
    bind: (root, ctx) => {
      if (ctx.state !== 'reading') return;
      let c = 64; const iv = setInterval(() => { if (!RJ.alive(root)) { clearInterval(iv); return; } c = Math.min(128, c + 16); const p = Math.round(c / 128 * 100); root.querySelector('[data-h="pct"]').textContent = p + '%'; root.querySelector('[data-h="cnt"]').textContent = `已读取 ${c} / 128 条`; root.querySelector('[data-h="bar"]').style.width = p + '%'; if (c >= 128) { clearInterval(iv); setTimeout(() => { if (RJ.alive(root)) P.nav.setState('ready'); }, 400); } }, 450);
    },
  });
  RJ.act('exRange', (t) => { RJ.st.exRange = +t.dataset.i; const [a, b] = rng(+t.dataset.i); t.parentNode.querySelectorAll('button').forEach((x) => x.classList.toggle('sel', x === t)); document.getElementById('ex-a').textContent = a; document.getElementById('ex-b').textContent = b; });
})(window.Proto);
