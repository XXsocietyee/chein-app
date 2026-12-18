/* Lane roam-journey · /subpackageTools: 月度回顾, 探索目标, 那年今日, 导出探索记录. (时光胶囊 has no MP page on master — not drawn.) */
(function (P) {
  'use strict';
  const RJ = P.rj, I = P.icon, esc = P.esc, ui = P.ui, X = RJ.X;
  const AREA = '漫游工具';
  const loginMsg = (t) => RJ.banner(t || '请先登录', '登录', { push: 'login' });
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

  /* ===== 探索目标 / 那年今日 / 导出探索记录 · 按小程序 subpackageTools/style/tool-ui.wxss 还原 (px = rpx / 2) ===== */
  if (!document.getElementById('xt-css')) {
    const st = document.createElement('style'); st.id = 'xt-css';
    st.textContent = `
.screen[data-page="tools-goals"],.screen[data-page="tools-anniversary"],.screen[data-page="tools-export"]{background:#000}
.screen[data-page="tools-goals"]>.amb,.screen[data-page="tools-anniversary"]>.amb,.screen[data-page="tools-export"]>.amb{display:none}
.xt{color:#fff;padding-bottom:80px}
.xt-sec{display:flex;align-items:baseline;justify-content:space-between;padding:27px 16px 10px;font:700 19px var(--sys)}
.xt-sec span{font:500 12px var(--sys);color:rgba(255,255,255,.8)}
.xt-card{margin:0 16px 12px;padding:16px;border-radius:20px;background:#1C1C1E}
.xt-group{margin:0 16px;border-radius:20px;overflow:hidden;background:#1C1C1E}
.xt-row{display:flex;align-items:center;gap:14px;min-height:56px;padding:10px 16px;box-sizing:border-box;cursor:pointer}
.xt-row+.xt-row{border-top:.5px solid rgba(255,255,255,.07)}
.xt-row__body{flex:1;min-width:0;display:flex;flex-direction:column;gap:3px}
.xt-row__t{font:600 16px var(--sys);overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.xt-row__s{font:400 12px var(--sys);color:rgba(255,255,255,.8)}
.xt-row__v{flex:none;font:400 14px var(--sys);color:#fff}
.xt-chips{display:flex;flex-wrap:wrap;gap:8px;padding:14px 16px 0}
.xt-chip{min-height:33px;padding:0 15px;border-radius:999px;border:0;background:#1C1C1E;color:rgba(255,255,255,.8);font:600 14px var(--sys);display:flex;align-items:center;cursor:pointer}
.xt-chip.on{background:#fff;color:#0A0A0A}
.xt-btns{display:flex;flex-direction:column;gap:10px;padding:19px 16px 0}
.xt-btn{height:50px;border-radius:999px;border:0;display:flex;align-items:center;justify-content:center;font:700 16px var(--sys);cursor:pointer;width:100%}
.xt-btn.w{background:#fff;color:#0A0A0A}.xt-btn.s{background:#3A3A3C;color:#fff}.xt-btn.off{opacity:.4}
.xt-sbtn{flex:none;min-width:54px;height:33px;padding:0 14px;border-radius:999px;border:0;display:inline-flex;align-items:center;justify-content:center;font:600 14px var(--sys);background:#3A3A3C;color:#fff;cursor:pointer}
.xt-badge{flex:none;padding:2px 8px;border-radius:999px;font:600 12px var(--sys);white-space:nowrap}
.xt-badge.ok{background:rgba(74,222,128,.18);color:#4ADE80}.xt-badge.wait{background:rgba(245,180,70,.18);color:#F5B446}.xt-badge.plain{background:#3A3A3C;color:rgba(255,255,255,.8)}
.xt-note{display:flex;gap:10px;margin:14px 16px 0;padding:12px 14px;border-radius:12px;background:#1C1C1E;font:400 12px/1.55 var(--sys);color:rgba(255,255,255,.8)}
.xt-msg{margin:12px 16px 0;padding:12px 14px;border-radius:12px;font:400 12px/1.5 var(--sys);background:rgba(248,113,113,.14);color:#F87171;display:flex;align-items:center;justify-content:space-between;gap:10px}
.xt-retry{flex:none;min-width:44px;min-height:33px;padding:0 12px;border-radius:999px;border:0;background:rgba(248,113,113,.18);color:#F87171;font:700 12px var(--sys);cursor:pointer}
.xt-empty{padding:60px 31px 20px;text-align:center;font:700 18px var(--sys)}
.xt-loading{padding:40px 0;text-align:center;font:400 12px var(--sys);color:rgba(255,255,255,.8)}
.xt-more{margin:12px 16px 0;height:44px;border-radius:999px;background:#1C1C1E;display:flex;align-items:center;justify-content:center;font:400 14px var(--sys);cursor:pointer}
.xt-bar{height:4px;margin-top:14px;border-radius:8px;overflow:hidden;background:#48484A}.xt-bar i{display:block;height:100%;border-radius:8px;background:#fff}
.xt-fab{position:absolute;right:19px;bottom:67px;z-index:20;width:54px;height:54px;border-radius:50%;border:0;background:#fff;color:#0A0A0A;display:flex;align-items:center;justify-content:center;box-shadow:0 8px 23px rgba(0,0,0,.5);cursor:pointer}
.xt-hero{display:block;font:italic 900 88px/.95 var(--sys);letter-spacing:-4px;padding-top:19px}
.xt-rd{padding:15px 16px 8px;font:400 12px var(--sys);color:rgba(255,255,255,.8)}
.xt-gk{font:400 12px var(--sys);color:rgba(255,255,255,.8)}
.xt-gbig{display:block;margin-top:4px;font:italic 900 46px/1 var(--sys);letter-spacing:-1.5px}
.xt-gbig span{font:normal 700 22px var(--sys);color:rgba(255,255,255,.8)}
.xt-gm{display:block;margin-top:8px;font:400 12px var(--sys);color:rgba(255,255,255,.8)}
.xt-gacts{display:flex;gap:8px;margin-top:14px}
.xt-seg{display:flex;margin:0 16px;padding:3px;border-radius:12px;background:#1C1C1E}
.xt-seg button{flex:1;height:36px;border:0;border-radius:8px;background:none;font:600 14px var(--sys);color:rgba(255,255,255,.8);cursor:pointer}
.xt-seg button.on{background:#48484A;color:#fff}
.xt-step{display:flex;align-items:center;justify-content:center;gap:27px;margin-top:21px}
.xt-step button{width:52px;height:52px;border-radius:50%;border:0;background:#3A3A3C;color:#fff;font:400 29px var(--sys);display:flex;align-items:center;justify-content:center;cursor:pointer}
.xt-step b{min-width:106px;text-align:center;font:italic 900 61px var(--sys);letter-spacing:-2px}
.xt-stepl{display:block;margin-top:4px;text-align:center;font:400 14px var(--sys);color:rgba(255,255,255,.8)}
.xt-grow{cursor:pointer}.xt-grow .top{display:flex;align-items:center;justify-content:space-between;gap:8px}.xt-grow .top b{font:700 16px var(--sys)}
.xt-art{position:relative;width:260px;height:250px;margin:0 auto 12px}
.xt-art img{position:absolute}.xt-art .bg{left:0;top:0;width:100%;height:100%}.xt-art .fg{left:21.17%;top:14%;width:57.8%;height:72%}
.xt-anrow{display:flex;align-items:flex-end;justify-content:space-between;padding:0 16px 16px}
.xt-an{margin:0 16px 12px;border-radius:20px;overflow:hidden;background:#1C1C1E}
.xt-ancv{position:relative;height:115px;background:linear-gradient(135deg,#5A4632,#1E1915)}
.xt-ancv b{position:absolute;left:16px;bottom:12px;font:italic 900 33px var(--sys);letter-spacing:-1px}
.xt-anb{padding:14px 16px 16px;display:flex;flex-direction:column;align-items:flex-start;gap:4px}
.xt-anb b{font:700 16px var(--sys)}.xt-anb span{font:400 12px var(--sys);color:rgba(255,255,255,.8)}
.xt-expct{font:italic 900 39px var(--sys);letter-spacing:-1px}
.xt-exfile{display:flex;align-items:center;gap:14px}
.xt-exic{flex:none;width:46px;height:54px;border-radius:8px;background:#fff;color:#0A0A0A;display:flex;align-items:center;justify-content:center;font:800 10px var(--sys);white-space:nowrap;letter-spacing:-.5px}
.xt-msg+.xt-an{margin-top:8px}
`;
    document.head.appendChild(st);
  }
  const xtMsg = (txt, retry) => `<div class="xt-msg" role="alert"><span>${esc(txt)}</span>${retry ? `<button class="xt-retry"${ui.attrs(retry)}>${esc(retry.label || '重试')}</button>` : ''}</div>`;
  const xtRetry = (st) => ({ label: '重试', busy: '', 'busy-then': { state: st || 'normal' } });
  const xtDate = (id, label, v, title, aria) => `<div class="xt-row" data-rjact="date" data-target="${id}" data-title="${title}" role="button" aria-label="${aria}"><div class="xt-row__body"><span class="xt-row__s">${label}</span></div><span class="xt-row__v" id="${id}">${v}</span></div>`;
  const xtArt = (title) => `<div style="padding:48px 16px 24px;text-align:center"><div class="xt-art"><img class="bg" src="assets/xcx/empty_state_bg.svg" alt=""><img class="fg" src="assets/xcx/empty_state_figure.svg" alt=""></div><div style="font:600 18px var(--sys)">${esc(title)}</div></div>`;

  /* ======================= tools-goals ======================= */
  /* MP: subpackageTools/exploration-goals — 错误条 / 以原操作重试 / 选中目标卡 / 新目标表单 / 我的目标列表 / 空态插画 / 读取更多 / 右下 + */
  const GOALS = [
    { id: 'g1', p: 2, target: 5, unit: '条路线', metric: '不同路线数', st: '进行中', b: 'wait', a: '2026-10-15', e: '2026-11-01', cancelable: true },
    { id: 'g2', p: 3, target: 3, unit: '个探索日', metric: '探索自然日数', st: '已达成', b: 'ok', a: '2026-11-01', e: '2026-11-08', cancelable: false },
  ];
  const GS = { metric: 0, target: 5, period: 1, sel: 'g1' };
  const gPeriods = () => [['本周', '2026-12-11', '2026-12-14'], ['本月', '2026-12-11', '2027-01-01'], ['30 天', '2026-12-11', '2027-01-10']];
  const goalRow = (g, i) => `<div class="xt-card xt-grow §rise" style="animation-delay:${i * 60}ms" data-rjact="goal" data-id="${g.id}" role="button" aria-label="查看目标 ${g.target} ${g.metric}"><div class="top"><b>${g.p} / ${g.target} ${g.unit}</b><span class="xt-badge ${g.b}">${g.st}</span></div><div class="xt-bar"><i style="width:${Math.min(100, Math.round((g.p / g.target) * 100))}%"></i></div><span class="xt-gm">${g.a} – ${g.e} · ${g.metric}</span></div>`;
  RJ.page({
    id: 'tools-goals', title: '探索目标', area: AREA, route: '/subpackageTools/exploration-goals/index',
    states: ['normal', 'detail', 'creating', 'create-error', 'pending', 'has-more', 'loading', 'empty', 'error', 'signed-out'],
    refs: { 'signed-out': 'F99-exploration-goals' },
    render: ({ state }) => {
      const creating = state === 'creating' || state === 'create-error';
      const list = state === 'empty' || state === 'loading' ? [] : state === 'signed-out' ? GOALS.slice(0, 1) : GOALS;
      const g = GOALS.find((x) => x.id === GS.sel) || GOALS[0];
      const per = gPeriods(); const pp = per[GS.period];
      const err = state === 'error' ? xtMsg('操作失败，请重试', xtRetry()) : state === 'signed-out' ? xtMsg('请先登录') : '';
      const cancelDlg = { title: '取消这个目标？', msg: '取消后不再统计进度\n此操作不可撤销，取消后不能恢复这个目标', ok: '取消目标', cancel: '保留', danger: true, then: { rjact: 'gCancel' } };
      return `${RJ.lt('探索目标')}<div class="xt">${err}
        ${state === 'pending' ? `<div class="xt-btns"><button class="xt-btn w" data-busy data-busy-then='{"state":"normal"}' aria-label="以原操作重试">以原操作重试</button></div>` : ''}
        ${state === 'detail' ? `<div class="xt-card" style="margin-top:16px;display:flex;flex-direction:column"><span class="xt-gk">${g.metric} · ${g.st}</span><span class="xt-gbig">${g.p}<span>&nbsp;/ ${g.target}</span></span><div class="xt-bar"><i style="width:${Math.round((g.p / g.target) * 100)}%"></i></div><span class="xt-gm">${g.a} 至 ${g.e}（不含）</span><div class="xt-gacts"><button class="xt-sbtn" data-state="normal">收起</button>${g.cancelable ? `<button class="xt-sbtn" style="color:#F87171"${ui.attrs({ dialog: cancelDlg })}>取消此目标</button>` : ''}</div></div>` : ''}
        ${creating ? `<div class="xt-seg">${['不同路线数', '探索自然日数'].map((m, i) => `<button class="${GS.metric === i ? 'on' : ''}" data-rjact="gMetric" data-i="${i}" aria-label="目标口径 ${m}">${m}</button>`).join('')}</div>
          <div class="xt-step"><button data-rjact="gStep" data-d="-1" aria-label="减少目标">−</button><b data-h="gt">${GS.target}</b><button data-rjact="gStep" data-d="1" aria-label="增加目标">${I('plus', 23)}</button></div><span class="xt-stepl" data-h="gu">${GS.metric === 0 ? '条不同路线' : '个探索日'}</span>
          <div class="xt-rd">时间段</div><div class="xt-chips" style="padding-top:0">${per.map(([l], i) => `<button class="xt-chip${GS.period === i ? ' on' : ''}" data-rjact="gPeriod" data-i="${i}">${l}</button>`).join('')}</div>
          <div class="xt-group" style="margin-top:12px">${xtDate('g-start', '开始', pp[1], '开始', '开始日期 ' + pp[1])}${xtDate('g-end', '结束（不含）', pp[2], '结束（不含）', '结束日期 ' + pp[2] + '，不含当天')}</div>
          ${state === 'create-error' ? `<div class="xt-msg" role="alert"><span>结束日期要晚于开始日期</span><button class="xt-retry" data-state="creating">知道了</button></div>` : ''}
          <div class="xt-btns"><button class="xt-btn w" data-rjact="gCreate">创建目标</button><button class="xt-btn s" data-state="normal">先不定</button></div>` : ''}
        <div class="xt-sec">我的目标${list.length ? `<span>${list.length} 个</span>` : ''}</div>
        ${state === 'loading' ? '<div class="xt-loading">正在读取…</div>' : ''}
        ${list.map(goalRow).join('')}
        ${!list.length && state !== 'loading' && state !== 'error' ? xtArt('还没有探索目标') : ''}
        ${state === 'has-more' ? `<div class="xt-more" data-busy data-busy-then='{"state":"normal","toast":"没有更多了"}' role="button" aria-label="读取更多目标">读取更多</div>` : ''}
        </div>${creating ? '' : `<button class="xt-fab" data-rjact="gOpen" aria-label="定一个新目标">${I('plus', 23)}</button>`}`;
    },
  });
  RJ.act('goal', (t) => { GS.sel = t.dataset.id; P.nav.setState('detail'); });
  RJ.act('gCancel', () => { const g = GOALS.find((x) => x.id === GS.sel); if (g) Object.assign(g, { st: '已取消', b: 'plain', cancelable: false }); P.closeOverlays(); P.nav.setState('detail'); });
  RJ.act('gOpen', () => { GS.period = 1; P.nav.setState('creating'); });
  RJ.act('gMetric', (t) => { GS.metric = +t.dataset.i; t.parentNode.querySelectorAll('button').forEach((x) => x.classList.toggle('on', x === t)); t.closest('.screen').querySelector('[data-h="gu"]').textContent = GS.metric === 0 ? '条不同路线' : '个探索日'; });
  RJ.act('gStep', (t) => { GS.target = Math.max(1, Math.min(100, GS.target + +t.dataset.d)); t.closest('.screen').querySelector('[data-h="gt"]').textContent = GS.target; });
  RJ.act('gPeriod', (t) => { GS.period = +t.dataset.i; const p = gPeriods()[GS.period]; t.parentNode.querySelectorAll('button').forEach((x) => x.classList.toggle('on', x === t)); document.getElementById('g-start').textContent = p[1]; document.getElementById('g-end').textContent = p[2]; });
  RJ.act('gCreate', (t) => {
    const a = document.getElementById('g-start').textContent, e = document.getElementById('g-end').textContent;
    if (e <= a) { P.nav.setState('create-error'); return; }
    t.classList.add('off');
    setTimeout(() => { const n = GS.target; const id = 'g' + Date.now(); GOALS.unshift({ id, p: 0, target: n, unit: GS.metric === 0 ? '条路线' : '个探索日', metric: GS.metric === 0 ? '不同路线数' : '探索自然日数', st: '进行中', b: 'wait', a, e, cancelable: true }); GS.sel = id; P.nav.setState('detail'); }, 700);
  });

  /* ======================= tools-anniversary ======================= */
  /* MP: subpackageTools/anniversary — 大号日期 + 换一天 / 错误条 / 骨架 / 回忆卡(封面 N 年前 + 标题 + 完成时间 + 查看当前路线) / 空态 / 读取更多 */
  RJ.page({
    id: 'tools-anniversary', title: '那年今日', area: AREA, route: '/subpackageTools/anniversary/index',
    states: ['normal', 'has-more', 'loading', 'empty', 'error', 'signed-out'],
    refs: { 'signed-out': 'F100-anniversary', normal: 'F100-anniversary' },
    render: ({ state }) => {
      const d = RJ.st.anDate || '2026-10-15'; const [, m, dd] = d.split('-');
      const all = [[1, '外滩夜行', '2025-' + m + '-' + dd + ' 14:00'], [2, '苏州河胶片计划', '2024-' + m + '-' + dd + ' 10:20']];
      const cards = state === 'normal' || state === 'has-more' ? all : state === 'signed-out' ? all.slice(0, 1) : [];
      const err = state === 'error' ? xtMsg('操作失败，请重试', xtRetry()) : state === 'signed-out' ? xtMsg('请先登录') : '';
      return `${RJ.lt('那年今日')}<div class="xt"><div class="xt-anrow"><span class="xt-hero">${+m}.${dd}</span><button class="xt-sbtn" data-rjact="date" data-target="an-date" data-title="换一天" aria-label="换一天">换一天</button><span id="an-date" hidden>${d}</span></div>
        ${err}${state === 'loading' ? ui.skeleton('cards') : ''}
        ${cards.map(([y, t, w], i) => `<div class="xt-an §rise" style="animation-delay:${i * 60}ms"><div class="xt-ancv"><b>${y} 年前</b></div><div class="xt-anb"><b>${esc(t)}</b><span>${w} 完成</span><button class="xt-sbtn" style="margin-top:8px" data-push="official-route" data-params='{"id":"r1"}' aria-label="查看当前路线 ${esc(t)}">查看当前路线</button></div></div>`).join('')}
        ${state === 'empty' ? '<div class="xt-empty">这一天还没有回忆</div>' : ''}
        ${state === 'has-more' ? `<div class="xt-more" data-busy data-busy-then='{"state":"normal"}' role="button" aria-label="读取更早的回忆">读取更多</div>` : ''}</div>`;
    },
    bind: (root) => { root.addEventListener('rjdate', (e) => { RJ.st.anDate = e.detail; const st = (location.hash.match(/state=([\w-]+)/) || [0, 'normal'])[1]; P.nav.setState(e.detail.slice(5) === '12-25' ? 'empty' : st === 'empty' ? 'normal' : st); }); },
  });

  /* ======================= tools-export ======================= */
  /* MP: subpackageTools/exploration-export — 未准备:范围胶囊 + 开始/结束(不含) + 准备导出;已准备:进度卡 + (文件卡 | 没有记录 | 读取中 | 开始/读取下一块) + 重新选择范围 */
  const RANGES = [['近 30 天', -29], ['今年', 'y'], ['近一年', -365]];
  const rng = (i) => { const t = RJ.today; const a = RANGES[i][1] === 'y' ? new Date(2026, 0, 1) : RJ.addDays(t, RANGES[i][1]); return [RJ.ymd(a), RJ.ymd(RJ.addDays(t, 1))]; };
  RJ.page({
    id: 'tools-export', title: '导出探索记录', area: AREA, route: '/subpackageTools/exploration-export/index',
    states: ['normal', 'preparing', 'error', 'stale', 'signed-out', 'prepared', 'partial', 'reading', 'read-error', 'ready', 'no-records'],
    refs: { 'signed-out': 'F101-exploration-export' },
    render: ({ state }) => {
      const head = RJ.lt('导出探索记录');
      const ri = RJ.st.exRange || 0; const [a, b] = rng(ri);
      if (['normal', 'preparing', 'error', 'stale', 'signed-out'].includes(state)) {
        const guest = state === 'signed-out';
        const err = state === 'error' ? xtMsg('操作失败，请重试', xtRetry()) : state === 'stale' ? xtMsg('来源已变化，已有部分不完整，请重新准备', xtRetry('prepared')) : guest ? xtMsg('请先登录') : '';
        return `${head}<div class="xt">${err}
          ${guest ? '' : `<div class="xt-chips">${RANGES.map(([l], i) => `<button class="xt-chip${i === ri ? ' on' : ''}" data-rjact="exRange" data-i="${i}" aria-label="导出范围 ${l}">${l}</button>`).join('')}</div>`}
          <div class="xt-group" style="margin-top:14px">${xtDate('ex-a', '开始', guest ? '' : a, '开始', '开始日期')}${xtDate('ex-b', '结束（不含）', guest ? '' : b, '结束（不含）', '结束日期，不含当天')}</div>
          <div class="xt-btns"><button class="xt-btn w${state === 'preparing' ? ' off' : ''}" ${guest ? 'data-toast="请先登录"' : `data-busy data-busy-then='{"state":"prepared"}'`} aria-label="准备导出">准备导出</button></div></div>`;
      }
      const exp = state === 'no-records' ? 0 : 128; const cnt = { prepared: 0, partial: 64, reading: 64, 'read-error': 64, ready: 128, 'no-records': 0 }[state];
      const pct = exp ? Math.round((cnt / exp) * 100) : (state === 'no-records' ? 100 : 0);
      const ready = state === 'ready', none = state === 'no-records';
      return `${head}<div class="xt">${state === 'read-error' ? xtMsg('操作失败，请重试', xtRetry('partial')) : ''}
        <div class="xt-card" style="margin-top:16px"><div style="display:flex;align-items:baseline;justify-content:space-between"><span class="xt-expct" data-h="pct">${pct}%</span><span class="xt-row__s" data-h="cnt">已读取 ${cnt} / ${exp} 条</span></div><div class="xt-bar"><i data-h="bar" style="width:${pct}%"></i></div></div>
        ${none ? '<div class="xt-note"><span>这个范围内没有记录</span></div>' : ''}
        ${ready ? `<div class="xt-card xt-exfile"><div class="xt-exic">探索记录</div><div class="xt-row__body"><span class="xt-row__t">探索记录 · ${RANGES[ri][0]}</span><span class="xt-row__s">${exp} 条</span></div></div>` : ''}
        <div class="xt-btns">${ready ? `<button class="xt-btn w" data-busy data-busy-then='{"toast":"文件分享已完成"}' aria-label="分享完整文件">分享</button><button class="xt-btn s" data-busy data-busy-then='{"toast":"文件保存已完成"}' aria-label="保存完整文件">保存到手机</button>`
          : state === 'reading' ? '<div class="xt-loading">正在读取下一块…</div>'
          : !none ? `<button class="xt-btn w" data-state="reading" aria-label="读取下一块">${cnt ? '读取下一块' : '开始读取'}</button>` : ''}<button class="xt-btn s" data-state="normal" aria-label="重新选择范围">重新选择范围</button></div></div>`;
    },
    bind: (root, ctx) => {
      if (ctx.state !== 'reading') return;
      setTimeout(() => { if (RJ.alive(root)) P.nav.setState('ready'); }, 1200);
    },
  });
  RJ.act('exRange', (t) => { RJ.st.exRange = +t.dataset.i; const [a, b] = rng(+t.dataset.i); t.parentNode.querySelectorAll('button').forEach((x) => x.classList.toggle('on', x === t)); document.getElementById('ex-a').textContent = a; document.getElementById('ex-b').textContent = b; });
})(window.Proto);
