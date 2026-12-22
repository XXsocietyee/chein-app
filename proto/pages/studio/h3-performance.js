/* studio · H3 · 节奏与性能 (studio-performance).
   节奏 (pacing / difficulty per station) is built from the local trial record: PlayReviewEvent visit / hint / wrong /
   solve / exit / replay / finish noted per version and scene in App/LocalStoryStudioView.swift (查看本版试玩记录), the
   routes of StudioRehearsalPlan (路线一 / 路线二, 合作 / 可选实地观察 / 仅查档 / 空间信标) and the per-level weekly view of
   App/StudioPublisherView.swift (关卡复测, 已复测解决). 设备 is App/StudioPerformanceMeter.swift: status 性能计量 / 计量中 /
   计量暂停 / 计量结束 / 采样失败, 开始计量 / 重试 / 收起 / 停止 / 分享汇总 / 重置, P50 / P95 / P99 frame-callback
   interval, 最慢, 超过 50 ms, 前台活跃分钟, 样本, scene entries (menu · puzzle · map · video · ar · audio · web · director),
   thermal state (标称 / 轻度 / 严重 / 危急), memory footprint MiB, and its notice. Sample numbers are invented. */
(function (P) {
  'use strict';
  const H = P.sth3; const esc = P.esc; const ic = P.icon; const A = P.ui.attrs;

  // per station: target minutes, median minutes, hint rate %, wrong per run, exits
  const PACE = {
    s1: [5, 4, 10, 0.2, 0], s2: [6, 9.5, 40, 1.4, 0], s3: [5, 6, 25, 0.8, 0], s4: [3, 2.5, 0, 0, 0],
    s5a: [8, 8.5, 60, 2.6, 1], s5b: [7, 6.5, 20, 0.6, 0], s6: [6, 5, 10, 0.3, 0],
  };
  const level = (k) => { const [t, m, h, w] = PACE[k]; const d = h >= 50 || w >= 2 ? 3 : h >= 30 || w >= 1 ? 2 : 1; const slow = m > t * 1.3; return { d, slow, t, m, h, w }; };
  const DL = ['', '易', '中', '难'];
  const DT = ['', 'green', 'orange', 'red'];

  function paceRows(route) {
    const keys = route === 1 ? H.RUN : route === 2 ? ['s1', 's2', 's3', 's4', 's5b', 's6'] : H.STATIONS.map((s) => s.key);
    const max = 10;
    return keys.map((k) => {
      const s = H.byKey(k); const L = level(k);
      return `<button class="sth3-pace" ${A({ sheet: 'st-' + k })}>
        <span class="sth3-num">${s.n}</span>
        <div class="tx"><b>${esc(s.name)}${s.route !== '共同' ? `<span class="sth3-pill">${esc(s.route)}</span>` : ''}${L.slow ? H.pill('偏慢', 'warn') : ''}${L.d === 3 ? H.pill('偏难', 'bad') : ''}</b>
          <div class="bar"><i class="m${L.slow ? ' slow' : ''}" style="width:${(L.m / max) * 100}%"></i><i class="t" style="left:${(L.t / max) * 100}%"></i></div>
          <span>${L.m} 分 / 目标 ${L.t} · 提示 ${L.h}% · 错 ${L.w} 次</span></div>
        <span class="sth3-diff" style="color:var(--${DT[L.d]})">${DL[L.d]}</span>
      </button>`;
    }).join('');
  }

  const SCENES = [['menu', 1], ['puzzle', 4], ['map', 2], ['video', 1], ['ar', 0], ['audio', 1], ['web', 1], ['director', 0]];
  function meterPane(state) {
    const st = state.replace('meter-', '');
    const m = ['idle', 'active', 'paused', 'stopped', 'failed'].includes(st) ? st : 'stopped';
    const label = { idle: '性能计量', active: '计量中', paused: '计量暂停', stopped: '计量结束', failed: '采样失败' }[m];
    const btns = m === 'active' ? [['停止', { state: 'meter-stopped' }, 'primary']]
      : m === 'paused' ? [['停止', { state: 'meter-stopped' }, 'primary']]
      : m === 'stopped' ? [['分享汇总', { toast: '已打开系统分享 · 汇总文本' }, 'primary'], ['重置', { state: 'meter-idle' }, 'secondary']]
      : m === 'failed' ? [['重试', { state: 'meter-active' }, 'primary'], ['重置', { state: 'meter-idle' }, 'secondary']]
      : [['开始计量', { state: 'meter-active' }, 'primary']];
    const head = `<div class="sth3-card sth3-pad">
      <div class="sth3-mh"><span class="sth3-ic${m === 'active' ? ' acc' : ''}">${ic('sth3-gauge', 18)}</span><b>${label}</b>${m === 'active' ? '<i class="rec"></i>' : ''}${m === 'paused' ? H.pill('回到前台继续', 'warn') : ''}</div>
      ${m === 'idle' ? '<p class="sth3-mnote">仅本次计量 · 离开即停止 · 不落盘</p>' : ''}
      ${m === 'failed' ? '<p class="sth3-mnote" style="color:var(--red)">未采到有效帧间隔 · 保持应用在前台后重试</p>' : ''}
      <div class="sth3-btns">${btns.map(([t, on, k]) => H.btn(t, on, k)).join('')}</div>
    </div>`;
    if (m === 'idle' || m === 'failed') return head + `<div class="sth3-foot">仅测前台帧回调间隔，不代表 GPU 帧率，不能判定实际发热或耗电是否合格。</div>`;
    const maxN = 4;
    return head + `
      ${H.sec('帧回调间隔 · ms')}
      <div class="sth3-card"><div class="sth3-kv" data-sth3-live><div><b>16.7</b><span>P50</span></div><div><b data-k="p95">18.4</b><span>P95</span></div><div><b data-k="p99">33.1</b><span>P99</span></div></div>
        <div class="sth3-row"><div class="tx"><b>最慢</b></div><span class="v">61.20 ms</span></div>
        <div class="sth3-row"><div class="tx"><b>超过 50 ms</b></div><span class="v" data-k="slow">${m === 'active' ? 2 : 3} 次</span></div>
        <div class="sth3-row"><div class="tx"><b>前台活跃 · 样本</b></div><span class="v" data-k="fg">12.40 分 · 44,612</span></div></div>
      ${H.sec('场景进入 · 切换 6 次')}
      <div class="sth3-card sth3-pad"><div class="sth3-scn">${SCENES.map(([n, c]) => `<div><i style="height:${Math.max(4, (c / maxN) * 56)}px"></i><b>${c}</b><span>${n}</span></div>`).join('')}</div></div>
      ${H.sec('系统')}
      <div class="sth3-card">
        <div class="sth3-row"><div class="tx"><b>热状态</b><span>末次 · 采样最高</span></div><span class="v">标称 · 轻度</span></div>
        <div class="sth3-row"><div class="tx"><b>内存 footprint</b><span>开始 · 末次 · 峰值</span></div><span class="v">182.4 · 201.7 · 236.0 MiB</span></div>
      </div>
      <div class="sth3-foot">百分位按 0.1 ms 向下分组，≥1000 ms 合并 · 热状态与内存约每秒采样一次<br>仅测前台帧回调间隔，不代表 GPU 帧率，不能判定实际发热或耗电是否合格。</div>`;
  }

  if (!document.getElementById('sth3-perf-style')) {
    const st = document.createElement('style');
    st.id = 'sth3-perf-style';
    st.textContent = `
.sth3-pace{box-sizing:border-box;position:relative;display:flex;align-items:center;gap:12px;width:100%;padding:12px 16px;border:0;background:none;color:inherit;text-align:left;font:inherit;cursor:pointer}
.sth3-pace:active{background:var(--raised)}
.sth3-pace+.sth3-pace::before{content:"";position:absolute;left:58px;right:0;top:0;height:.5px;background:var(--line)}
.sth3-pace .tx{flex:1;min-width:0}
.sth3-pace .tx b{display:block;font:500 15px/20px var(--sys)}
.sth3-pace .tx>span{display:block;margin-top:6px;font:400 12px/16px var(--sys);color:var(--ink3);font-variant-numeric:tabular-nums}
.sth3-pace .bar{position:relative;height:6px;margin-top:8px;border-radius:3px;background:var(--raised)}
.sth3-pace .bar .m{position:absolute;left:0;top:0;bottom:0;border-radius:3px;background:var(--ink2);transform-origin:left;animation:sth3-grow .7s var(--spring) both}
.sth3-pace .bar .m.slow{background:#FF9F0A}
.sth3-pace .bar .t{position:absolute;top:-3px;width:2px;height:12px;margin-left:-1px;border-radius:1px;background:var(--ink)}
@keyframes sth3-grow{from{transform:scaleX(0)}to{transform:none}}
.sth3-diff{flex:0 0 auto;width:30px;text-align:center;font:700 15px/1 var(--sys)}
.sth3-mh{display:flex;align-items:center;gap:10px}.sth3-mh b{font:600 17px/22px var(--sys)}
.sth3-mh .rec{width:9px;height:9px;border-radius:50%;background:var(--red);animation:sth3-blink 1.2s infinite}
.sth3-mnote{margin:10px 0 0;font:400 13px/18px var(--sys);color:var(--ink3)}
.sth3-scn{display:grid;grid-template-columns:repeat(8,1fr);align-items:end;gap:4px;height:100px}
.sth3-scn div{display:flex;flex-direction:column;align-items:center;justify-content:flex-end;gap:4px;height:100%}
.sth3-scn i{width:14px;border-radius:4px;background:var(--accent);transform-origin:bottom;animation:sth3-rise .7s var(--spring) both}
.sth3-scn b{font:600 12px/1 var(--sys);font-variant-numeric:tabular-nums}.sth3-scn span{font:400 10px/1 var(--sys);color:var(--ink3)}
@keyframes sth3-rise{from{transform:scaleY(0)}to{transform:none}}
@keyframes sth3-blink{50%{opacity:.3}}
@media (prefers-reduced-motion:reduce){.sth3-pace .bar .m,.sth3-scn i{animation:none}}
`;
    document.head.appendChild(st);
  }

  const verMenu = { title: '试玩记录版本', items: [4, 3, 2, 1].map((v) => ({ t: 'v' + v, push: 'studio-performance', params: { v } })) };

  const def = {
    id: 'studio-performance',
    title: '节奏与性能',
    area: '主题工作室',
    route: null,
    states: ['normal', 'loading', 'empty', 'error', 'meter-idle', 'meter-active', 'meter-paused', 'meter-stopped', 'meter-failed'],
    nav: { title: '节奏与性能' },
    sheets: {},
    render: ({ state, params, ui }) => {
      const meter = state.indexOf('meter-') === 0;
      const sel = meter ? 1 : 0;
      const v = params.v || 4;
      let pace;
      if (state === 'loading') pace = `<div class="sk" style="height:84px;border-radius:20px;margin-bottom:12px"></div>${ui.skeleton('list')}`;
      else if (state === 'error') pace = ui.error({ title: '试玩记录读取失败' });
      else if (state === 'empty') pace = ui.empty({ icon: 'play', title: `v${v} 还没有试玩记录`, action: { label: '去试玩', on: { push: 'studio-trial', params: { v } } } });
      else {
        pace = `<div class="sth3-card"><div class="sth3-kv"><div><b>5<small>次</small></b><span>试玩</span></div><div><b>48<small>分</small></b><span>中位用时</span></div><div><b>80<small>%</small></b><span>完成</span></div></div></div>
          ${H.banner('warn', '第 5 场 河边小屋 提示率 60%', 'warn', { label: '查看', on: { sheet: 'st-s5a' } })}
          <div style="margin-top:12px">${ui.seg(['全部', '路线一', '路线二'], 0)}</div>
          <div class="sth3-card" data-sth3-pace>${paceRows(0)}</div>
          <div class="sth3-foot">竖线为目标用时 · 难度按提示率与答错次数</div>`;
      }
      return `<div class="sth3">
        <div style="display:flex;justify-content:flex-start;margin:0 0 10px">${H.menuBtn('v' + v + ' 试玩记录', verMenu)}</div>
        ${ui.seg(['节奏', '设备'], sel, 'sth3perf')}
        ${ui.pane('sth3perf', 0, pace, sel)}
        ${ui.pane('sth3perf', 1, meterPane(meter ? state : 'meter-stopped'), sel)}
      </div>`;
    },
    bind: (root, ctx) => {
      const wrap = root.querySelector('[data-sth3-pace]');
      const seg = wrap && wrap.previousElementSibling && wrap.previousElementSibling.querySelector('.seg');
      if (seg) seg.addEventListener('click', (e) => { const b = e.target.closest('button[data-p]'); if (b) wrap.innerHTML = paceRows(+b.dataset.p); });
      if (ctx.state !== 'meter-active') return;
      const live = root.querySelector('[data-sth3-live]'); if (!live) return;
      let k = 0;
      const timer = setInterval(() => {
        if (!root.isConnected) { clearInterval(timer); return; }
        k++;
        const set = (key, v) => { const el = root.querySelector(`[data-k="${key}"]`); if (el) el.textContent = v; };
        set('p95', (18.2 + (k % 3) * 0.1).toFixed(1)); set('p99', (33.1 + (k % 4) * 0.2).toFixed(1));
        set('slow', (2 + Math.floor(k / 5)) + ' 次'); set('fg', (12.4 + k / 60).toFixed(2) + ' 分 · ' + (44612 + k * 60).toLocaleString('en-US'));
      }, 1000);
    },
  };
  H.STATIONS.forEach((s) => {
    def.sheets['st-' + s.key] = () => {
      const L = level(s.key); const ex = PACE[s.key][4];
      return {
        title: `第 ${s.n} 场 · ${s.name}`,
        html: `<div class="sth3" style="padding-bottom:24px">
          <div class="sth3-card"><div class="sth3-kv"><div><b>${L.m}<small>分</small></b><span>中位用时</span></div><div><b>${L.h}<small>%</small></b><span>提示率</span></div><div><b style="color:var(--${DT[L.d]})">${DL[L.d]}</b><span>难度</span></div></div></div>
          <div class="sth3-card" style="margin-top:10px">
            <div class="sth3-row"><div class="tx"><b>目标用时</b></div><span class="v">${L.t} 分</span></div>
            <div class="sth3-row"><div class="tx"><b>每局答错</b></div><span class="v">${L.w} 次</span></div>
            <div class="sth3-row"><div class="tx"><b>中途退出</b></div><span class="v">${ex} 次</span></div>
            <div class="sth3-row"><div class="tx"><b>玩法 · 路线</b></div><span class="v">${esc(s.game)} · ${esc(s.route)}</span></div>
            <div class="sth3-row"><div class="tx"><b>已复测解决</b></div><button class="toggle" data-toggle="已标记复测解决" aria-label="已复测解决"></button></div>
          </div>
          <div class="sth3-btns">${H.btn('编辑本场', { toast: '打开编辑场景 · 第 ' + s.n + ' 场' }, 'secondary')}${H.btn('从这一场试玩', { push: 'studio-trial', params: { v: 'draft', at: s.key } })}</div>
        </div>`,
      };
    };
  });
  P.page(def);
  H.review('studio-performance', '节奏与性能：逐场用时 vs 目标、提示率、答错、难度（易 / 中 / 难）、偏慢 / 偏难标记、路线筛选、逐场详情；设备：帧回调 P50 / P95 / P99、慢帧、场景进入、热状态、内存，五种计量状态');
})(window.Proto);
