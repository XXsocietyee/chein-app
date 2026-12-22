/* studio · H3 · 本机试玩 (studio-trial) and TEST 证据审核汇总 (studio-trial-summary).
   studio-trial is based on App/LocalStoryStudioView.swift (StudioPlayView: 本机试玩 · v{n} / 草稿预览, scene prompt,
   StudioInteraction, 提示, 收起并交给搭档, 再对照一下线索, 继续, 本场评测, 故事结束 + 本机独自试演回顾, 关闭, bookmark per
   version and 保存书签失败; PlayReviewEvent visit / hint / wrong / solve / exit / replay / finish), App/StudioKitPlayer.swift
   (暂不支持这份互动), App/StudioRouteSurvey*.swift + StudioSiteBindingSurvey.swift (site location), StudioBranchMap.swift
   (路线一 / 路线二) and App/StudioPerformanceMeter.swift (the trailing 性能计量 overlay while playing).
   studio-trial-summary is App/StudioTrialPanel.swift (stage NONE / COLLECTING / SEALED, PASS / FAIL + reason labels,
   评审一 / 评审二, PXI / GUESS-18, 刷新 / 重试, unavailable messages). Sample content is invented. */
(function (P) {
  'use strict';
  const H = P.sth3; const esc = P.esc; const ic = P.icon; const A = P.ui.attrs;

  const T = (H.trial = H.trial || { at: 's2', loc: 's2', route: '路线一', meter: 'idle', events: [] });
  const runKeys = () => (T.route === '路线二' ? ['s1', 's2', 's3', 's4', 's5b', 's6'] : H.RUN);
  const idx = () => Math.max(0, runKeys().indexOf(T.at));
  const PAYOFF = {
    s1: '寄件编号指向分拣台的第七格。', s2: '邮戳最早的那封，寄件地址写着钟楼。', s3: '钟声响起，二楼走廊的灯亮了。',
    s4: '你带走了半封回信。', s5a: '铜钥匙打开了小屋的信箱。', s5b: '长短音拼出了一个门牌号。', s6: '回信落进邮筒，故事结束。',
  };
  // invented map positions (percent) for each station and the river
  const POS = { s1: [18, 70], s2: [32, 52], s3: [52, 30], s4: [60, 58], s5a: [82, 76], s5b: [80, 30], s6: [18, 70] };

  function mapCard(state) {
    const st = H.byKey(T.at);
    const me = state === 'permission-denied' ? null : (state === 'far' ? [44, 86] : POS[T.loc] || POS.s2);
    const pins = runKeys().filter((k, i, a) => a.indexOf(k) === i && k !== 's6').map((k, i) => {
      const [x, y] = POS[k]; const s = H.byKey(k); const done = runKeys().indexOf(k) < idx();
      return `<i class="sth3-pin${k === T.at ? ' cur' : ''}${done ? ' done' : ''}" style="left:${x}%;top:${y}%">${done ? ic('check', 11) : s.n}</i>`;
    }).join('');
    const dist = state === 'far' ? '距本场 320 m' : state === 'permission-denied' ? '定位不可用' : '距本场 8 m';
    return `<div class="sth3-map">
      <svg class="bg" viewBox="0 0 100 60" preserveAspectRatio="none" aria-hidden="true"><path d="M0 48 C 25 40, 45 58, 70 46 S 100 40, 100 44 L100 60 L0 60Z" fill="rgba(100,170,255,.10)"/><path d="M8 0 L 30 60 M0 26 L100 18 M48 0 L 66 60 M0 40 L100 34" stroke="rgba(242,235,223,.08)" stroke-width="1.2" fill="none"/></svg>
      ${pins}${me ? `<i class="sth3-me" style="left:${me[0]}%;top:${me[1]}%"></i>` : ''}
      <button class="sth3-mapchip l"${A({ sheet: 'loc' })}>${ic('sth3-loc', 12)} ${state === 'permission-denied' ? '未开启定位' : '模拟 · ' + esc(H.byKey(T.loc).name)}</button>
      <span class="sth3-mapchip r">${esc(dist)}</span>
      <span class="sth3-mapplace">${esc(st.place)}</span>
    </div>`;
  }

  function interaction(state, st) {
    if (state === 'repair') return P.ui.empty({ icon: 'warn', title: '此版本需修正', detail: '第 3 场缺少作答格式', action: { label: '返回版本', on: { back: '' } } });
    if (state === 'error') return P.ui.error({ title: '未能打开本场互动，请重试。', detail: '' });
    if (state === 'far') return H.banner('pin', '到达站点附近后开始本场', 'warn', { label: '用模拟位置', on: { state: 'normal' } });
    if (state === 'permission-denied') return H.banner('lock', '定位权限已关闭', 'warn', { label: '去设置', on: { toast: '打开系统设置 · 定位' } })
      + `<button class="btn secondary sth3-btn"${A({ state: 'normal' })}>用模拟位置继续</button>`;
    if (state === 'solved') return `<div class="sth3-payoff sth3-in">${ic('sth3-seal', 18)}<span>${esc(PAYOFF[st.key])}</span></div>
      <button class="btn primary sth3-btn" data-sth3-next>${idx() >= runKeys().length - 1 ? '完成' : '继续'}</button>`;
    if (state === 'branch' || st.key === 's4') return `<div class="sth3-forks">
        <button class="sth3-fork" data-sth3-fork="路线一"><b>左边的抽屉</b><span>沿河那条路 · 路线一</span></button>
        <button class="sth3-fork" data-sth3-fork="路线二"><b>右边的抽屉</b><span>后院那条路 · 路线二</span></button></div>`;
    return `<div class="sth3-answer${state === 'wrong' ? ' bad' : ''}">
        <input type="text" placeholder="作答" aria-label="作答" data-no-dirty${state === 'wrong' ? ' value="0312"' : ''}>
        <button class="btn primary" data-sth3-submit>提交</button></div>
      ${state === 'wrong' ? '<div class="sth3-wrong">再对照一下线索，换个答案试试。</div>' : ''}
      <div class="sth3-tools">
        <button${A({ dialog: { title: '提示', msg: '先看邮戳上的年份，再看月份。', ok: '知道了', cancel: false } })}>${ic('sparkle', 15)} 提示</button>
        ${st.coop ? `<button${A({ toast: '已收起 · 交给搭档' })}>${ic('people', 15)} 收起并交给搭档</button>` : ''}
        <button${A({ sheet: 'review' })}>${ic('star', 15)} 本场评测</button>
      </div>`;
  }

  function scrubber() {
    const keys = runKeys(); const i = idx();
    const dots = keys.map((k, j) => `<i class="${j < i ? 'done' : j === i ? 'cur' : ''}" style="left:${(j / (keys.length - 1)) * 100}%"></i>`).join('');
    return `<div class="sth3-scrub">
      <div class="sth3-scrub-h"><span>进度</span><b data-sth3-scrub-l>${i + 1} / ${keys.length} · ${esc(H.byKey(keys[i]).name)}</b></div>
      <div class="sth3-track" data-sth3-track role="slider" aria-label="试玩进度" aria-valuemin="1" aria-valuemax="${keys.length}" aria-valuenow="${i + 1}" tabindex="0">
        <span class="fill" style="width:${(i / (keys.length - 1)) * 100}%"></span>${dots}<span class="thumb" style="left:${(i / (keys.length - 1)) * 100}%"></span></div>
    </div>`;
  }

  function meterPill() {
    const m = T.meter;
    const label = { idle: '性能计量', active: '计量中', paused: '计量暂停', stopped: '计量结束', failed: '采样失败' }[m];
    return `<div class="sth3-meter${T.meterOpen ? ' open' : ''}" data-sth3-meter>
      <button class="hd" data-sth3-meter-t>${m === 'active' ? '<i class="rec"></i>' : ic('sth3-gauge', 14)}<span>${label}</span></button>
      ${T.meterOpen ? `<div class="bd">
        ${m === 'idle' ? '<p>仅前台帧回调间隔 · 离开即停止</p>' : `<p class="mono" data-sth3-meter-n>P50 16.7 · P95 18.4 · P99 33.1 ms<br>超过 50 ms ${m === 'active' ? 2 : 3} 次 · 场景切换 4 次</p>`}
        <div class="acts">${m === 'active' ? '<button data-sth3-meter-a="close">收起</button><button data-sth3-meter-a="stop">停止</button>'
          : m === 'stopped' ? `<button${A({ toast: '已打开系统分享 · 汇总文本' })}>分享汇总</button><button data-sth3-meter-a="reset">重置</button>`
          : `<button data-sth3-meter-a="start">${m === 'failed' ? '重试' : '开始计量'}</button>${m !== 'idle' ? '<button data-sth3-meter-a="reset">重置</button>' : ''}`}</div>
      </div>` : ''}
    </div>`;
  }

  function finished() {
    return `<div class="sth3-end sth3-in">
      <span class="sth3-ic acc" style="width:56px;height:56px;border-radius:18px">${ic('sth3-seal', 30)}</span>
      <b>故事结束</b><span>本机独自试演回顾</span>
    </div>
    <div class="sth3-card sth3-in"><div class="sth3-kv"><div><b>6<small>场</small></b><span>走完</span></div><div><b>1<small>次</small></b><span>分路</span></div><div><b>2<small>场</small></b><span>双席合作</span></div></div></div>
    <div class="sth3-card sth3-in" style="margin-top:10px"><div class="sth3-row"><div class="tx"><span>第 4 场</span><b>打开了左边的抽屉</b></div></div><div class="sth3-row"><div class="tx"><span>双席合作场次</span><b>2、5</b></div></div></div>
    <div class="sth3-btns sth3-in">${H.btn('完成', { back: '' }, 'secondary')}${H.btn('通关卡片', { push: 'studio-completion-end', pstate: 'solo' })}</div>`;
  }

  if (!document.getElementById('sth3-trial-style')) {
    const st = document.createElement('style');
    st.id = 'sth3-trial-style';
    st.textContent = `
.sth3-trial{padding-bottom:24px}
.sth3-map{position:relative;height:172px;margin:4px 0 12px;border-radius:20px;background:#1C1813;overflow:hidden}
.sth3-map .bg{position:absolute;inset:0;width:100%;height:100%}
.sth3-pin{position:absolute;width:24px;height:24px;margin:-12px 0 0 -12px;border-radius:50%;display:grid;place-items:center;background:var(--raised);color:var(--ink2);font:600 12px/1 var(--sys);font-style:normal;box-shadow:0 0 0 2px #1C1813;transition:transform .45s var(--spring)}
.sth3-pin.done{background:var(--green);color:#15110D}
.sth3-pin.cur{background:var(--accent);color:#fff;transform:scale(1.25)}
.sth3-me{position:absolute;width:14px;height:14px;margin:-7px 0 0 -7px;border-radius:50%;background:#64AAFF;box-shadow:0 0 0 3px rgba(255,255,255,.9),0 0 0 10px rgba(100,170,255,.22);transition:left .6s var(--spring),top .6s var(--spring)}
.sth3-mapchip{position:absolute;top:10px;display:inline-flex;align-items:center;gap:5px;height:28px;padding:0 11px;border:0;border-radius:14px;background:rgba(46,38,31,.82);backdrop-filter:blur(12px);-webkit-backdrop-filter:blur(12px);color:var(--ink);font:500 12px/1 var(--sys)}
.sth3-mapchip.l{left:10px;cursor:pointer}.sth3-mapchip.r{right:10px;color:var(--ink2)}
.sth3-mapplace{position:absolute;left:12px;bottom:10px;font:500 12px/1 var(--sys);color:var(--ink3)}
.sth3-stage{padding:18px 16px 16px}
.sth3-kick{font:500 12px/16px var(--sys);color:var(--ink3)}
.sth3-stage h3{margin:4px 0 8px;font:700 24px/30px var(--sysd,var(--sys));letter-spacing:.2px}
.sth3-stage p.pr{margin:0 0 16px;font:400 16px/24px var(--sys);color:var(--ink)}
.sth3-answer{display:flex;gap:8px}
.sth3 .sth3-answer input{flex:1 1 auto;width:auto;min-width:0;box-sizing:border-box;height:48px;padding:0 18px;border:0;border-radius:24px;background:var(--raised);color:var(--ink);font:400 16px/48px var(--sys);outline:none}
.sth3 .sth3-answer .btn{flex:0 0 auto;width:auto;min-width:0;height:48px;margin:0;padding:0 20px}
.sth3-answer.bad input{box-shadow:inset 0 0 0 1.5px var(--red);animation:sth3-shake .4s}
@keyframes sth3-shake{20%,60%{transform:translateX(-5px)}40%,80%{transform:translateX(5px)}}
.sth3-wrong{margin:8px 6px 0;font:400 13px/18px var(--sys);color:var(--red)}
.sth3-tools{display:flex;flex-wrap:wrap;gap:8px;margin-top:14px}
.sth3-tools button{display:inline-flex;align-items:center;gap:6px;height:34px;padding:0 13px;border:0;border-radius:17px;background:var(--raised);color:var(--ink);font:500 13px/1 var(--sys);cursor:pointer;transition:transform .3s var(--spring)}
.sth3-tools button:active{transform:scale(.96)}
.sth3-payoff{display:flex;gap:10px;align-items:flex-start;padding:14px;border-radius:16px;background:rgba(95,194,164,.12);font:500 15px/22px var(--sys)}
.sth3-payoff svg{flex:0 0 auto;color:var(--green);margin-top:2px}
.sth3-forks{display:grid;gap:10px}
.sth3-fork{display:block;width:100%;padding:16px;border:0;border-radius:16px;background:var(--raised);color:var(--ink);text-align:left;cursor:pointer;font:inherit;transition:transform .3s var(--spring)}
.sth3-fork:active{transform:scale(.97)}
.sth3-fork b{display:block;font:600 16px/22px var(--sys)}.sth3-fork span{display:block;margin-top:2px;font:400 13px/18px var(--sys);color:var(--ink3)}
.sth3-scrub{position:sticky;bottom:0;z-index:6;margin:14px -16px 0;padding:12px 24px 30px;background:linear-gradient(transparent,var(--bg) 18px)}
.sth3-scrub-h{display:flex;justify-content:space-between;margin-bottom:12px;font:400 12px/16px var(--sys);color:var(--ink3)}
.sth3-scrub-h b{font:600 13px/16px var(--sys);color:var(--ink);font-variant-numeric:tabular-nums}
.sth3-track{position:relative;height:6px;border-radius:3px;background:var(--raised);touch-action:none;cursor:pointer}
.sth3-track .fill{position:absolute;left:0;top:0;bottom:0;border-radius:3px;background:var(--accent)}
.sth3-track i{position:absolute;top:50%;width:8px;height:8px;margin:-4px 0 0 -4px;border-radius:50%;background:var(--strong)}
.sth3-track i.done{background:#fff}
.sth3-track .thumb{position:absolute;top:50%;width:26px;height:26px;margin:-13px 0 0 -13px;border-radius:50%;background:#fff;box-shadow:0 3px 10px rgba(0,0,0,.35);transition:left .35s var(--spring)}
.sth3-track.drag .thumb{transition:none;transform:scale(1.12)}
.sth3-meter{position:sticky;bottom:96px;z-index:7;margin:10px 0 0 auto;width:max-content;max-width:290px;border-radius:14px;background:rgba(46,38,31,.86);backdrop-filter:blur(14px);-webkit-backdrop-filter:blur(14px);box-shadow:0 6px 20px rgba(0,0,0,.3);transition:width .4s var(--spring)}
.sth3-meter .hd{display:flex;align-items:center;gap:6px;height:34px;padding:0 12px;border:0;background:none;color:var(--ink);font:500 13px/1 var(--sys);cursor:pointer}
.sth3-meter .rec{width:8px;height:8px;border-radius:50%;background:var(--red);animation:sth3-blink 1.2s infinite}
@keyframes sth3-blink{50%{opacity:.3}}
.sth3-meter .bd{padding:0 12px 12px}
.sth3-meter p{margin:0 0 10px;font:400 12px/17px var(--sys);color:var(--ink2)}
.sth3-meter p.mono{font-variant-numeric:tabular-nums;color:var(--ink)}
.sth3-meter .acts{display:flex;gap:8px}
.sth3-meter .acts button{height:30px;padding:0 12px;border:0;border-radius:15px;background:var(--strong);color:var(--ink);font:500 13px/1 var(--sys);cursor:pointer}
.sth3-end{display:flex;flex-direction:column;align-items:center;gap:6px;padding:26px 0 18px;text-align:center}
.sth3-end b{margin-top:8px;font:700 26px/32px var(--sysd,var(--sys))}.sth3-end>span:last-child{font:400 14px/1 var(--sys);color:var(--ink3)}
.sth3-chipset{display:flex;flex-wrap:wrap;gap:8px;padding:12px 16px}
.sth3-chipset button{height:32px;padding:0 13px;border:0;border-radius:16px;background:var(--raised);color:var(--ink);font:500 13px/1 var(--sys);cursor:pointer}
.sth3-chipset button.sel{background:var(--ink);color:var(--bg)}
.sth3-log{padding:4px 16px 12px;font:400 12px/20px var(--sys);color:var(--ink2);font-variant-numeric:tabular-nums}
.sth3-log em{font-style:normal;color:var(--ink3);margin-right:8px}
.sth3-stars{display:flex;gap:10px;justify-content:center;padding:8px 0 4px}
.sth3-stars button{border:0;background:none;color:var(--strong);cursor:pointer;padding:0;transition:transform .3s var(--spring)}
.sth3-stars button.on{color:#FFC94A}.sth3-stars button:active{transform:scale(.85)}
.sth3-note{box-sizing:border-box;width:100%;min-height:96px;margin-top:10px;padding:14px 16px;border:0;border-radius:20px;background:var(--elev);color:var(--ink);font:400 15px/21px var(--sys);outline:none;resize:none}
`;
    document.head.appendChild(st);
  }

  const vLabel = (p) => (p && p.v === 'draft' ? '草稿预览' : '本机试玩 · v' + ((p && p.v) || 4));

  P.page({
    id: 'studio-trial',
    title: '本机试玩',
    area: '主题工作室',
    route: null,
    large: false,
    states: ['normal', 'solved', 'wrong', 'branch', 'far', 'permission-denied', 'finished', 'loading', 'error', 'offline', 'repair', 'bookmark-failed'],
    nav: (ctx) => ({
      title: vLabel(ctx.params),
      left: `<button class="glass-btn" data-back aria-label="关闭">${ic('xmark', 18)}</button>`,
      right: [{ icon: 'sth3-bug', label: '调试', on: { sheet: 'debug' } }],
    }),
    sheets: {
      debug: () => ({
        title: '调试',
        tall: true,
        html: `<div class="sth3" style="padding-bottom:28px">
          <div class="sth3-sec"><b>模拟位置</b></div>
          <div class="sth3-card">
            <div class="sth3-row"><div class="tx"><b>使用模拟位置</b></div><button class="toggle on" data-toggle="已使用模拟位置" data-toggle-off="已改用实际定位" aria-label="使用模拟位置"></button></div>
            <div class="sth3-chipset">${H.STATIONS.map((s) => `<button data-sth3-loc="${s.key}" class="${s.key === T.loc ? 'sel' : ''}">${s.n} ${esc(s.name)}</button>`).join('')}</div>
            <div class="sth3-row"><div class="tx"><b>精度</b></div>${P.ui.seg(['±5 m', '±30 m', '±100 m'], 0)}</div>
          </div>
          <div class="sth3-sec"><b>进度</b></div>
          <div class="sth3-card">
            <div class="sth3-chipset">${runKeys().map((k, i) => `<button data-sth3-jump="${k}" class="${k === T.at ? 'sel' : ''}">第 ${i + 1} 场</button>`).join('')}</div>
            <button class="sth3-row"${A({ state: 'solved' })}><div class="tx"><b>标记本场已解</b></div></button>
            <button class="sth3-row"${A({ push: 'studio-completion-end', pstate: 'solo' })}><div class="tx"><b>跳到故事结束</b></div></button>
            <button class="sth3-row"${A({ dialog: { title: '重置本版书签？', msg: '从第 1 场重新开始，其他版本的书签不受影响。', ok: '重置', danger: true, then: { toast: '已重置书签' } } })}><div class="tx"><b style="color:var(--red)">重置书签</b></div></button>
          </div>
          <div class="sth3-sec"><b>分支与环境</b></div>
          <div class="sth3-card">
            <div class="sth3-row"><div class="tx"><b>路线</b></div><div data-sth3-routeseg>${P.ui.seg(['路线一', '路线二'], T.route === '路线二' ? 1 : 0)}</div></div>
            <div class="sth3-row"><div class="tx"><b>天气</b></div>${P.ui.seg(['晴', '雨'], 0)}</div>
            <div class="sth3-row"><div class="tx"><b>时段</b></div>${P.ui.seg(['白天', '夜晚'], 1)}</div>
          </div>
          <div class="sth3-sec"><b>本次事件</b></div>
          <div class="sth3-card"><div class="sth3-log">
            <div><em>21:52</em>进入第 1 场</div><div><em>21:55</em>第 1 场 已解</div><div><em>21:56</em>进入第 2 场</div><div><em>21:58</em>第 2 场 提示</div><div><em>21:59</em>第 2 场 答错</div>
          </div></div>
          <div class="sth3-card" style="margin-top:10px">
            <button class="sth3-row"${A({ sheet: 'review' })}><span class="sth3-ic">${ic('star', 16)}</span><div class="tx"><b>本场评测</b></div>${ic('chev', 14).replace('<svg', '<svg class="chev"')}</button>
            <button class="sth3-row"${A({ push: 'studio-performance', pstate: 'meter-idle' })}><span class="sth3-ic">${ic('sth3-gauge', 16)}</span><div class="tx"><b>节奏与性能</b></div>${ic('chev', 14).replace('<svg', '<svg class="chev"')}</button>
            <button class="sth3-row"${A({ push: 'studio-trial-summary' })}><span class="sth3-ic">${ic('sth3-seal', 16)}</span><div class="tx"><b>TEST 证据审核汇总</b></div>${ic('chev', 14).replace('<svg', '<svg class="chev"')}</button>
          </div>
        </div>`,
      }),
      loc: () => ({
        title: '模拟位置',
        html: `<div class="sth3" style="padding-bottom:24px"><div class="sth3-card">
          <button class="sth3-row" data-sth3-loc="real" data-close><span class="sth3-ic">${ic('sth3-loc', 16)}</span><div class="tx"><b>实际定位</b></div></button>
          ${H.STATIONS.filter((s) => s.key !== 's6').map((s) => `<button class="sth3-row${s.key === T.loc ? ' sel' : ''}" data-sth3-loc="${s.key}" data-close><span class="sth3-num">${s.n}</span><div class="tx"><b>${esc(s.name)}</b><span>${esc(s.place)}</span></div>${s.key === T.loc ? ic('check', 16) : ''}</button>`).join('')}
        </div></div>`,
      }),
      review: () => ({
        title: '本场评测',
        tall: true,
        html: `<div class="sth3" style="padding-bottom:28px">
          <div class="sth3-sec"><b>第 ${idx() + 1} 场 · ${esc(H.byKey(T.at).name)}</b></div>
          <div class="sth3-card sth3-pad"><div class="sth3-stars" data-sth3-stars>${[1, 2, 3, 4, 5].map((n) => `<button data-n="${n}" class="${n <= 4 ? 'on' : ''}" aria-label="${n} 星">${ic('star', 30)}</button>`).join('')}</div></div>
          <div class="sth3-sec"><b>难度</b></div>
          ${P.ui.seg(['太简单', '刚好', '太难'], 1)}
          <div class="sth3-sec"><b>节奏</b></div>
          ${P.ui.seg(['太快', '刚好', '太慢'], 2)}
          <textarea class="sth3-note" placeholder="仅记匿名现象"></textarea>
          <button class="btn primary sth3-btn"${A({ busy: '', 'busy-then': { toast: '已记录本场评测' } })}>提交</button>
        </div>`,
      }),
    },
    render: ({ state, params }) => {
      if (params && params.at && !params.applied) { T.at = H.byKey(params.at) ? params.at : T.at; T.loc = T.at; params.applied = true; if (T.at === 's5b') T.route = '路线二'; if (T.at === 's5a') T.route = '路线一'; }
      if (state === 'loading') return `<div class="sth3 sth3-trial"><div class="sk" style="height:172px;border-radius:20px;margin:4px 0 12px"></div><div class="sk" style="height:240px;border-radius:20px"></div></div>`;
      if (state === 'finished') return `<div class="sth3 sth3-trial">${finished()}</div>`;
      if (state === 'branch') T.at = 's4';
      else if (T.at === 's4' && !['normal', 'solved', 'wrong'].includes(state)) T.at = 's2';
      if (state === 'wrong' && T.at === 's4') T.at = 's2';
      const st = H.byKey(T.at);
      const top = state === 'offline' ? H.banner('wifioff', '离线可继续试玩 · 书签存在本机', '') : state === 'bookmark-failed' ? H.banner('warn', '保存书签失败，原进度已保留。', 'bad', { label: '重试', on: { busy: '', 'busy-then': { state: 'normal' } } }) : '';
      return `<div class="sth3 sth3-trial">${top}
        ${state === 'repair' ? '' : mapCard(state)}
        <div class="sth3-card sth3-stage">
          <div class="sth3-kick">第 ${idx() + 1} 场 · 共 ${runKeys().length} 场 · ${esc(st.game)}${st.coop ? ' · 双席合作' : ''} · ${esc(st.route)}</div>
          <h3>${esc(st.name)}</h3>
          ${state === 'repair' || state === 'error' ? '' : `<p class="pr">${esc(st.prompt)}</p>`}
          ${interaction(state, st)}
        </div>
        ${state === 'repair' ? '' : meterPill() + scrubber()}
      </div>`;
    },
    bind: (root) => {
      const rerender = (s) => P.nav.setState(s || 'normal');
      root.addEventListener('click', (e) => {
        const t = e.target.closest('[data-sth3-next],[data-sth3-submit],[data-sth3-fork],[data-sth3-meter-t],[data-sth3-meter-a]');
        if (!t) return;
        if ('sth3Submit' in t.dataset) {
          const v = (root.querySelector('.sth3-answer input') || {}).value || '';
          rerender(v.trim() ? 'solved' : 'wrong');
        } else if ('sth3Next' in t.dataset) {
          const keys = runKeys(); const i = idx();
          if (i >= keys.length - 1) { P.nav.push('studio-completion-end', {}, 'solo'); return; }
          T.at = keys[i + 1]; T.loc = T.at; rerender('normal');
        } else if (t.dataset.sth3Fork) {
          T.route = t.dataset.sth3Fork; T.at = runKeys()[4]; T.loc = T.at; P.toast('进入' + T.route); rerender('normal');
        } else if ('sth3MeterT' in t.dataset) {
          T.meterOpen = !T.meterOpen; rerender(P.nav.stack().slice(-1)[0].state);
        } else if (t.dataset.sth3MeterA) {
          const a = t.dataset.sth3MeterA;
          if (a === 'start') { T.meter = 'active'; T.meterOpen = true; }
          if (a === 'stop') T.meter = 'stopped';
          if (a === 'reset') T.meter = 'idle';
          if (a === 'close') T.meterOpen = false;
          rerender(P.nav.stack().slice(-1)[0].state);
        }
      });
      // live meter numbers while 计量中
      const n = root.querySelector('[data-sth3-meter-n]');
      if (n && T.meter === 'active') {
        let k = 0; const timer = setInterval(() => {
          if (!root.isConnected) { clearInterval(timer); return; }
          k++; n.innerHTML = `P50 16.7 · P95 ${(18.2 + (k % 3) * 0.1).toFixed(1)} · P99 ${(33.1 + (k % 4) * 0.2).toFixed(1)} ms<br>超过 50 ms ${2 + Math.floor(k / 6)} 次 · 场景切换 4 次`;
        }, 1000);
      }
      // progress scrubber: drag or tap to jump to a station
      const tr = root.querySelector('[data-sth3-track]');
      if (!tr) return;
      const keys = runKeys(); const thumb = tr.querySelector('.thumb'); const fill = tr.querySelector('.fill'); const lab = root.querySelector('[data-sth3-scrub-l]');
      const at = (x) => { const r = tr.getBoundingClientRect(); const p = Math.min(1, Math.max(0, (x - r.left) / r.width)); return Math.round(p * (keys.length - 1)); };
      const show = (i) => { const p = (i / (keys.length - 1)) * 100; thumb.style.left = p + '%'; fill.style.width = p + '%'; lab.textContent = `${i + 1} / ${keys.length} · ${H.byKey(keys[i]).name}`; };
      let dragging = false; let cur = idx();
      tr.addEventListener('pointerdown', (e) => { dragging = true; tr.classList.add('drag'); try { tr.setPointerCapture(e.pointerId); } catch (_) { /* jsdom */ } cur = at(e.clientX); show(cur); });
      tr.addEventListener('pointermove', (e) => { if (!dragging) return; const i = at(e.clientX); if (i !== cur) { cur = i; show(i); if (P.haptic) P.haptic('selection'); } });
      const end = () => { if (!dragging) return; dragging = false; tr.classList.remove('drag'); if (keys[cur] !== T.at) { T.at = keys[cur]; T.loc = T.at; rerender('normal'); } };
      tr.addEventListener('pointerup', end); tr.addEventListener('pointercancel', end);
      tr.addEventListener('keydown', (e) => { if (e.key !== 'ArrowRight' && e.key !== 'ArrowLeft') return; const i = Math.min(keys.length - 1, Math.max(0, idx() + (e.key === 'ArrowRight' ? 1 : -1))); T.at = keys[i]; T.loc = T.at; rerender('normal'); });
    },
  });

  // debug-drawer chips act on the trial page underneath (the sheet stays open)
  document.addEventListener('click', (e) => {
    const c = e.target.closest && e.target.closest('[data-sth3-loc],[data-sth3-jump],[data-sth3-routeseg] button[data-p],[data-sth3-stars] button');
    if (!c) return;
    const top = P.nav.stack().slice(-1)[0];
    if (c.closest('[data-sth3-stars]')) { const n = +c.dataset.n; c.parentNode.querySelectorAll('button').forEach((b) => b.classList.toggle('on', +b.dataset.n <= n)); return; }
    if (c.dataset.sth3Loc) {
      if (c.dataset.sth3Loc === 'real') { P.toast('已改用实际定位'); return; }
      T.loc = c.dataset.sth3Loc; P.toast('模拟位置 · ' + H.byKey(T.loc).name);
    } else if (c.dataset.sth3Jump) { T.at = c.dataset.sth3Jump; T.loc = T.at; P.toast('跳到 ' + H.byKey(T.at).name); }
    else { T.route = c.dataset.p === '1' ? '路线二' : '路线一'; if (T.at === 's5a' || T.at === 's5b') T.at = runKeys()[4]; P.toast('分支 · ' + T.route); }
    if (c.parentNode) c.parentNode.querySelectorAll('[data-sth3-loc],[data-sth3-jump]').forEach((b) => b.classList.toggle('sel', b === c));
    if (top && top.id === 'studio-trial') P.nav.setState(top.state === 'far' || top.state === 'solved' ? 'normal' : top.state);
  });
  H.review('studio-trial', '本机试玩：模拟位置地图、作答 / 提示 / 交给搭档 / 本场评测、分支选择、进度拖条、性能计量浮层、调试抽屉（模拟位置、跳场、分支、天气时段、事件记录）');

  /* ---------------- TEST 证据审核汇总 ---------------- */
  const REASONS = ['存在阻断性问题', '关键维度未达标', '独立评审得分未达标', '问卷得分未达标', '完成情况未达标', '实地场所要求未满足', '伙伴相关要求未满足', '次日跟进要求未满足'];
  const grp = (title, rows) => H.sec(title) + `<div class="sth3-card">${rows.map(([k, v, tone]) => `<div class="sth3-row"><div class="tx"><b>${esc(k)}</b></div><span class="v"${tone ? ` style="color:var(--${tone})"` : ''}>${esc(v)}</span></div>`).join('')}</div>`;
  P.page({
    id: 'studio-trial-summary',
    title: '证据审核汇总',
    area: '主题工作室',
    route: null,
    states: ['normal', 'fail', 'collecting', 'none', 'loading', 'error', 'signed-out', 'background', 'invalid'],
    nav: { title: '证据审核汇总', right: [{ icon: 'sth3-restore', label: '刷新审核汇总', on: { busy: '', 'busy-then': { toast: '已刷新' } } }] },
    render: ({ state, ui }) => {
      const tag = `<div class="sth3-foot" style="margin:0 4px 6px">${H.pill('TEST', 'warn').replace('margin-left:6px', '')} 仅本项目测试约定 · 未核验原始实地证据</div>`;
      if (state === 'loading') return `<div class="sth3">${tag}${H.banner('clock', '正在读取审核汇总…', '')}${ui.skeleton('list')}</div>`;
      if (state === 'error') return `<div class="sth3">${tag}${ui.error({ title: '无法读取或核对审核汇总，请重试。', detail: '' })}</div>`;
      if (state === 'signed-out') return `<div class="sth3">${ui.signedOut({ title: '请先登录后再查看审核汇总。', detail: '' })}</div>`;
      if (state === 'background') return `<div class="sth3">${ui.empty({ icon: 'clock', title: '回到应用后可查看审核汇总。' })}</div>`;
      if (state === 'invalid') return `<div class="sth3">${ui.empty({ icon: 'warn', title: '作品版本信息无效', detail: '请返回后重新选择作品', action: { label: '返回', on: { back: '' } } })}</div>`;
      if (state === 'collecting' || state === 'none') {
        return `<div class="sth3">${tag}${grp('证据状态', [['阶段', state === 'collecting' ? '收集中' : '未开始']])}
          <div class="sth3-card" style="margin-top:10px">${ui.empty({ icon: state === 'collecting' ? 'tray' : 'sth3-seal', title: state === 'collecting' ? '正在收集证据' : '尚未开始收集测试证据', detail: state === 'collecting' ? '封存后可查看审核结果' : '' })}</div></div>`;
      }
      const pass = state !== 'fail';
      const sc = pass ? ['96.5', '97', '95.25', '98'] : ['92', '96.5', '88.75', '95'];
      const tone = (v) => (+v >= 95 ? 'green' : 'red');
      return `<div class="sth3">${tag}
        <div class="sth3-card sth3-pad sth3-in" style="display:flex;align-items:center;gap:14px">
          <span class="sth3-ic ${pass ? '' : ''}" style="width:48px;height:48px;border-radius:16px;color:var(--${pass ? 'green' : 'red'})">${ic(pass ? 'sth3-seal' : 'warn', 26)}</span>
          <div style="flex:1"><b style="display:block;font:700 22px/28px var(--sys)">${pass ? '通过' : '未通过'}</b><span style="font:400 13px/18px var(--sys);color:var(--ink3)">证据已封存 · 送审第 2 版</span></div>
        </div>
        ${pass ? '' : H.sec('未通过原因') + `<div class="sth3-card">${[REASONS[2], REASONS[3]].map((r) => `<div class="sth3-row"><span class="sth3-ic" style="color:var(--red)">${ic('warn', 15)}</span><div class="tx"><b>${esc(r)}</b></div></div>`).join('')}</div>`}
        ${grp('独立评审 · 百分制', [['评审一', sc[0] + ' 分', tone(sc[0])], ['评审二', sc[1] + ' 分', tone(sc[1])]])}
        ${grp('问卷得分 · 百分制', [['PXI', sc[2] + ' 分', tone(sc[2])], ['GUESS-18', sc[3] + ' 分', tone(sc[3])]])}
        <div class="sth3-foot">四项均 ≥ 95 分且满足其他审核要求方可通过</div>
      </div>`;
    },
  });
  H.review('studio-trial-summary', 'TEST 证据审核汇总：通过 / 未通过（原因）/ 收集中 / 未开始，两项评审与两项问卷得分，登录 / 后台 / 版本无效');
})(window.Proto);
