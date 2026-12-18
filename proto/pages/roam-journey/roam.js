/* Lane roam-journey · 漫游: start → live session (moving dot, fog, POI check-in, stamp, recap), city map, passport,
   history, session record, POI detail, official routes, city-node voucher, city stamp (3 steps), nearby. */
(function (P) {
  'use strict';
  const RJ = P.rj, I = P.icon, esc = P.esc, ui = P.ui, X = RJ.X;
  const A = ui.attrs;

  /* ---------- app-wide POI pin sheet (any rendered map) ---------- */
  P.sheets.rjpoi = () => {
    const p = RJ.poi(RJ.arg);
    return X(`<h4>${esc(p.name)}</h4><div class="pad gap12"><div class="row"><span class="chip" style="background:${p.tone}33;color:${p.tone}">${esc(p.kind)}</span><span class="small muted">${esc(p.sub)}</span></div>
      <div class="row" style="gap:10px"><button class="btn secondary" data-push="poi-detail" data-params='{"id":"${p.id}"}'>据点详情</button><button class="btn primary" data-asheet='{"title":"导航到${esc(p.name)}","items":[{"t":"开始导航","gp":"tn-open","tn":"roam"},{"t":"苹果地图","toast":"打开苹果地图"},{"t":"高德地图","toast":"打开高德地图"},{"t":"腾讯地图","toast":"打开腾讯地图"}]}'>导航</button></div>
      <button class="btn secondary" data-push="city-stamp">${I('camera', 18)}在这里投一张城市签</button></div>`);
  };

  /* ======================= roam-start ======================= */
  RJ.page({
    id: 'roam-start', title: '开始漫游', route: null,
    // offline: owner review pending (state-gap lane, play) — starting without a connection; same local-track rule as roam-session offline
    states: ['normal', 'loading', 'no-permission', 'in-progress', 'signed-out', 'offline'],
    render: ({ state, params }) => {
      if (state === 'signed-out') return RJ.lt('开始漫游') + ui.signedOut({ detail: '登录后开始漫游，点亮你走过的街区' });
      if (state === 'loading') return RJ.lt('开始漫游') + ui.skeleton('detail');
      const t = (P.data.topics || []).find((x) => x.id === params.id);
      const routes = [['live', t ? t.title : '外滩源一小圈', '3.2 km · 约 1 小时 · 4 个据点', 0], ['free', '自由漫游', '不设路线，走到哪亮到哪', 1], ['r1', '老城慢行', '官方线路 · 4 km · 1 小时 30 分', 2]];
      const noperm = state === 'no-permission';
      return `${RJ.lt('开始漫游', '上海 · 今天 12月11日 · 多云 9°')}
        ${state === 'offline' ? ui.offline().replace('显示的是上次缓存的内容', '可以先出发，轨迹先存在本机，联网后同步') : ''}
        ${state === 'in-progress' ? `<div class="banner info">${I('route', 16)}<span>有一次漫游还没结束（已走 1.4 km）</span></div><div class="pad row" style="margin-bottom:16px"><button class="btn secondary" style="height:44px" data-dialog='{"title":"结束上一次漫游？","msg":"会保存已走的 1.4 km 和点亮的街区","ok":"结束并保存","then":{"state":"normal"}}'>结束并保存</button><button class="btn primary" style="height:44px" data-push="roam-session">继续漫游</button></div>` : ''}
        <div style="position:relative;height:220px;margin:0 16px 16px;border-radius:22px;overflow:hidden;background:#2b2f36">${RJ.map({ route: 'live', walked: 0, pins: ['p1', 'p2', 'p3', 'p4'], pinSheet: 'rjpoi', lit: RJ.litBy(['c']), viewBox: '40 230 320 470' })}<span class="chip" style="position:absolute;left:12px;top:12px;background:rgba(0,0,0,.6)">${I('pin', 12)}点地图上的据点看看</span></div>
        <div class="group-title" style="margin-top:4px">选一条路线</div>
        <div class="group" data-pickgroup>${routes.map(([k, n, s, i]) => `<div class="cell${i === 0 ? ' on' : ''}" data-rjact="pick" data-toast="已选：${esc(n)}"><span class="ic" style="background:${['#62B26F', '#5B8DEF', '#E8A23A'][i]}">${I(['route', 'compass', 'flag'][i], 18)}</span><div class="tx"><b>${esc(n)}</b><span>${esc(s)}</span></div><span class="§chk">${I('check', 18)}</span></div>`).join('')}</div>
        <div class="group-title">漫游设置</div>
        ${ui.group([{ title: '记录轨迹', sub: '结束后生成足迹卡', toggle: true }, { title: '到达据点时提醒', toggle: true }, { title: '允许后台定位', sub: '锁屏也能继续点亮', toggle: false }])}
        <div class="group-title">出发前检查</div>
        <div class="group">${ui.cell({ icon: 'pin', title: '定位权限', value: noperm ? '未开启' : '已开启', tint: noperm ? '#FF453A' : '#30D158', on: noperm ? { dialog: { title: '允许城瘾使用你的位置？', msg: '用于在地图上点亮你走过的街区', ok: '允许', then: { state: 'normal' } } } : { toast: '定位已开启' } })}${ui.cell({ icon: 'camera', title: '相机', value: '已开启', tint: '#30D158', on: { toast: '相机已开启' } })}${ui.cell({ icon: 'flag', title: '安全提示', sub: '注意路况，别边走边看手机', on: { sheet: 'safety' } })}</div>
        <div class="spacer"></div>
        <div class="cta"><button class="btn primary"${noperm ? ' disabled' : ''} data-busy data-busy-then='{"push":"roam-session"}'>${I('play', 18)}开始漫游</button></div>
        `;
    },
    sheets: { safety: () => `<h4>安全提示</h4><div class="pad gap12 small muted"><p style="margin:0">· 过马路时先抬头，地图会继续记录。</p><p style="margin:0">· 天黑后尽量走主路，据点营业时间以现场为准。</p><p style="margin:0">· 遇到紧急情况请拨打 110。</p><button class="btn primary" data-close>知道了</button></div>` },
  });

  /* ======================= roam-session (live) ======================= */
  const LIVE_POIS = ['p1', 'p2', 'p3', 'p4'];
  const freshLive = () => ({ p: 0, el: 0, lit: new Set(), arrived: new Set(), done: new Set(), paused: false, speed: 1, finished: false, wait: null });
  RJ.live = freshLive();
  const fmtT = (s) => { const m = Math.floor(s / 60), x = Math.floor(s % 60); return String(m).padStart(2, '0') + ':' + String(x).padStart(2, '0'); };
  const recap = () => {
    const L = RJ.live; const lit = L.lit.size ? L.lit : RJ.litBy(['live']);
    const done = L.done.size ? [...L.done] : ['p1', 'p2', 'p3'];
    const names = RJ.geo.DISTRICTS.filter((d) => lit.has(d.id)).map((d) => d.name);
    return `<div style="position:relative;height:330px;background:#2b2f36;overflow:hidden">${RJ.map({ route: 'live', walked: 1, lit, pins: LIVE_POIS, done: new Set(done), pinSheet: 'rjpoi', viewBox: '40 220 320 470' })}<div style="position:absolute;inset:auto 0 0;height:90px;background:linear-gradient(transparent,#000)"></div></div>
      <div class="§center §rise" style="margin-top:-36px;position:relative"><span class="chip green">${I('check', 12)}路线完成</span><div class="§big" style="margin-top:10px">3.2<span class="§unit">km</span></div><div class="muted small">外滩源一小圈 · 12月11日 15:42 出发</div></div>
      <div class="§jngrid §rise" style="animation-delay:.1s;margin-top:18px"><div><b>${(() => { const m = Math.round(Math.max(L.el, 4320) / 60); return Math.floor(m / 60) + ':' + String(m % 60).padStart(2, '0'); })()}</b><span>用时</span></div><div><b>${lit.size}</b><span>点亮街区</span></div><div><b>${done.length}</b><span>城市印章</span></div></div>
      <div class="§sech">点亮的街区</div><div class="chips" style="flex-wrap:wrap">${names.map((n) => `<button data-toast="${esc(n)} · 已点亮">${esc(n)}</button>`).join('')}</div>
      <div class="§sech">收集的印章</div><div class="hscroll">${done.map((id, i) => { const p = RJ.poi(id); return `<div class="§tile §rise" style="width:120px;align-items:center;animation-delay:${0.1 * i}s" data-push="poi-detail" data-params='{"id":"${id}"}'><div style="width:64px;height:64px;border-radius:50%;border:3px double #FF453A;color:#FF453A;display:grid;place-items:center;font:800 13px var(--sysd);transform:rotate(-12deg);background:#fff4ee">${esc(p.name.slice(0, 2))}</div><b class="small">${esc(p.name)}</b></div>`; }).join('')}</div>
      <div class="§sech">解锁奖励</div><div class="§rwr" data-push="p3-badge-wall"><div class="§hex gold §hexl">${I('star', 26)}</div><div><b>老城慢行者</b><span>成就 · 一次漫游超过 3 公里</span></div></div>
      <div class="cta" style="flex-direction:column;margin-top:20px"><button class="btn primary" data-sheet="sharecard">分享足迹卡</button><div class="row"><button class="btn secondary" data-push="roam-record" data-params='{"ts":"s1"}'>查看本次记录</button><button class="btn secondary" data-rjact="liveDone">完成</button></div></div>`;
  };
  RJ.act('liveDone', () => { RJ.live = freshLive(); P.nav.switchTab('roam'); });
  RJ.page({
    id: 'roam-session', title: '漫游中', route: null,
    states: ['normal', 'paused', 'arrived', 'recap', 'offline', 'no-permission', 'signed-out', 'nav', 'nav-arrive', 'nav-reroute', 'nav-weak', 'nav-paused'],
    nav: ({ state }) => state === 'recap' ? { title: '本次漫游', clear: true, right: [{ icon: 'share', label: '分享', on: { sheet: 'sharecard' } }] } : { title: '', clear: true, left: `<button class="glass-btn" data-dialog='{"title":"离开漫游页面？","msg":"漫游会在后台继续记录轨迹","ok":"离开","then":{"back":""}}' aria-label="返回">${P.icon('back', 21)}</button>`, right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '漫游设置', sheet: 'layers' }, { t: '分享实时位置', sheet: 'safety-share' }, { t: '结束漫游', destructive: true, dialog: { title: '结束本次漫游？', msg: '结束后生成本次漫游回顾', ok: '结束', danger: true, then: { state: 'recap' } } }] } } }] },
    render: ({ state }) => {
      if (state === 'nav' || (state && String(state).indexOf('nav-') === 0)) state = 'normal';
      if (state === 'signed-out') return ui.signedOut({ detail: '登录后开始漫游，点亮你走过的街区' });
      if (state === 'recap') return recap();
      const L = RJ.live;
      if (state === 'normal' && L.finished) RJ.live = freshLive();
      if (state === 'paused') RJ.live.paused = true;
      if (state === 'normal' || state === 'offline') RJ.live.paused = false;
      if (state === 'arrived') RJ.live.paused = false;
      if (state === 'arrived' && !RJ.live.wait) { const t = RJ.tOf('live', RJ.poi('p2').at); RJ.live.p = t; RJ.live.arrived = new Set(['p1', 'p2']); RJ.live.wait = 'p2'; RJ.live.lit = new Set([...RJ.live.lit]); }
      const M = RJ.live;
      const dot = RJ.pointAt('live', M.p);
      const noperm = state === 'no-permission';
      return `<div class="§mapwrap">${RJ.map({ route: 'live', walked: M.p, lit: M.lit, pins: LIVE_POIS, done: M.done, dot: noperm ? null : dot, pinSheet: 'poi' })}</div>
        <div class="§hud"><div class="§hudc"><b data-h="time">${fmtT(M.el)}</b><span>时长</span></div><div class="§hudc"><b data-h="km">${(M.p * 3.2).toFixed(2)}</b><span>公里</span></div><div class="§hudc"><b data-h="lit">${M.lit.size}</b><span>点亮街区</span></div></div>
        ${state === 'offline' ? `<div style="position:absolute;top:186px;left:0;right:0;z-index:21">${ui.offline().replace('显示的是上次缓存的内容', '轨迹先存在本机，联网后同步')}</div>` : ''}
        <div class="§side">${P.safety && P.safety.button ? P.safety.button({ compact: true }) : ''}<button class="glass-btn" data-sheet="layers" aria-label="图层">${I('map', 20)}</button><button class="glass-btn" data-rjact="liveLocate" aria-label="定位">${I('compass', 20)}</button><button class="glass-btn" data-push="city-stamp" data-pstate="cam" aria-label="拍城市签">${I('camera', 20)}</button><button class="glass-btn" data-rjact="liveSpeed" aria-label="加速演示" style="font-size:13px">${M.speed}×</button></div>
        ${noperm ? `<div style="position:absolute;left:0;right:0;top:200px;z-index:23">${ui.noPermission({ title: '定位已关闭', detail: '打开定位后，地图才能跟着你走、点亮街区', action: { label: '去开启', on: { dialog: { title: '允许城瘾使用你的位置？', msg: '仅在漫游时使用', ok: '允许', then: { state: 'normal' } } } } }).replace('state-box', 'state-box" style="background:rgba(0,0,0,.75)')}</div>` : ''}
        <div class="§dock"><div data-slot="arrive"></div><div class="§dockrow"><div style="flex:1"><span class="§live-chip${M.paused ? ' paused' : ''}" data-h="chip"><i></i>${M.paused ? '已暂停' : '漫游中'}</span><div class="small muted" style="margin-top:6px" data-h="next">下一站 · ${esc(RJ.poi(LIVE_POIS.find((id) => !M.arrived.has(id)) || 'p4').name)}</div></div>
          <button class="§rbtn stop" aria-label="结束" data-dialog='{"title":"结束本次漫游？","msg":"已走的轨迹和点亮的街区都会保存","ok":"结束","danger":true,"then":{"state":"recap"}}'>${I('xmark', 22)}</button>
          <button class="§rbtn main" aria-label="${M.paused ? '继续' : '暂停'}" data-rjact="livePause" data-h="pause">${M.paused ? I('play', 28) : '<svg width="26" height="26" viewBox="0 0 24 24"><path fill="currentColor" d="M6 4h4v16H6zm8 0h4v16h-4z"/></svg>'}</button></div></div>
        <div class="§stampfx" data-slot="stampfx"></div>`;
    },
    sheets: {
      poi: () => {
        const p = RJ.poi(RJ.arg); const L = RJ.live; const here = L.arrived.has(p.id); const done = L.done.has(p.id);
        const dist = Math.max(40, Math.round(Math.abs(RJ.tOf('live', p.at) - L.p) * 3200));
        return `<h4>${esc(p.name)}</h4><div class="pad gap12"><div class="row"><span class="chip" style="background:${p.tone}33;color:${p.tone}">${esc(p.kind)}</span><span class="small muted">${done ? '已打卡 · 印章已收进护照' : here ? '你已到达这里' : '距你约 ' + dist + ' m'}</span></div>
          ${done ? '<button class="btn secondary" disabled>已打卡</button>' : here ? `<button class="btn primary" data-rjact="checkin" data-arg="${p.id}">${I('check', 18)}打卡，盖一个城市印章</button>` : `<button class="btn secondary" data-toast="走到 50 m 以内才能打卡">还没到，走近一点</button>`}
          <div class="row"><button class="btn secondary" data-push="poi-detail" data-params='{"id":"${p.id}"}'>据点详情</button><button class="btn secondary" data-push="citynode-code" data-params='{"poiId":"${p.id}"}'>核销码</button></div></div>`;
      },
      layers: () => `<h4>地图图层</h4><div class="group">${[['迷雾', 'fog'], ['据点', 'pin'], ['街区名', 'dl'], ['路线', 'rt-base']].map(([t, k]) => `<div class="§toggle-row"><b style="font-weight:500">${t}</b><button class="toggle on" data-rjact="layer" data-k="${k}" aria-label="${t}"></button></div>`).join('')}</div><div class="group-foot">关掉迷雾就能看到整座城</div><div style="height:12px"></div>`,
      sharecard: () => `<h4>分享足迹卡</h4><div class="§ticket" style="background:#111;color:#fff;border:.5px solid var(--line)"><div style="height:200px;background:#2b2f36">${RJ.map({ route: 'live', walked: 1, lit: RJ.live.lit.size ? RJ.live.lit : RJ.litBy(['live']), labels: false, viewBox: '40 220 320 470' })}</div><div style="padding:14px"><b style="font:700 17px var(--sysd)">外滩源一小圈</b><div class="tiny muted">完成 · 2026年12月11日</div><div class="row" style="gap:22px;margin-top:10px"><div><b>3.2</b> <span class="tiny muted">km</span></div><div><b>18%</b> <span class="tiny muted">探索度</span></div><div><b>4</b> <span class="tiny muted">处到达</span></div></div><div class="tiny faint" style="margin-top:10px">城瘾 · CityFog</div></div></div><div class="pad row"><button class="btn primary" data-busy data-busy-then='{"toast":"已保存到相册"}'>${I('down', 18)}保存到相册</button><button class="btn secondary" data-sheet="share">${I('share', 18)}微信分享</button></div>`,
    },
    bind: (root, ctx) => {
      if (ctx.state === 'nav' || (ctx.state && String(ctx.state).indexOf('nav-') === 0)) ctx = Object.assign({}, ctx, { state: 'normal' });
      if (['recap', 'signed-out', 'no-permission'].includes(ctx.state)) { if (ctx.state === 'recap') { RJ.live.finished = true; } return; }
      const L = RJ.live;
      const dot = RJ.q(root, '.§dot'), walk = RJ.q(root, '.§rt-walk');
      const h = (k) => root.querySelector(`[data-h="${k}"]`);
      const slot = root.querySelector('[data-slot="arrive"]');
      const tOf = {}; LIVE_POIS.forEach((id) => { tOf[id] = RJ.tOf('live', RJ.poi(id).at); });
      // light the districts already walked (re-render keeps them)
      L.lit.forEach((id) => RJ.light(root, id));
      const showArrive = (id) => {
        const p = RJ.poi(id); L.wait = id;
        slot.innerHTML = X(`<div class="§arrive"><span style="width:40px;height:40px;border-radius:12px;background:${p.tone};display:grid;place-items:center">${I('pin', 20)}</span><div style="flex:1;min-width:0"><b>${P.lang && P.lang() === 'en' ? 'Arrived at ' + esc(P.t ? P.t(p.name) : p.name) : '到达 ' + esc(p.name)}</b><div class="tiny muted">${esc(p.sub)}</div></div><div class="§arracts"><button class="rv-btn" data-rjact="liveSkip">稍后</button><button class="rv-btn pri" data-rjact="checkin" data-arg="${id}">打卡</button></div></div>`);
        const pin = root.querySelector(`[data-pin="${id}"]`); if (pin) pin.classList.add('arrive');
      };
      if (L.wait) showArrive(L.wait);
      let last = performance.now();
      const frame = (now) => {
        if (!RJ.alive(root)) return;
        const dt = Math.min(0.1, (now - last) / 1000); last = now;
        if (!L.paused && !L.wait && !L.finished) {
          L.p = Math.min(1, L.p + dt * L.speed / 45); L.el += dt * 96; // 45 s demo ≈ 72 min walk
          const pt = RJ.pointAt('live', L.p);
          if (dot) dot.setAttribute('transform', `translate(${pt[0]},${pt[1]})`);
          if (walk) walk.style.strokeDashoffset = 1000 * (1 - L.p);
          const d = RJ.districtAt(pt);
          if (d && RJ.light(root, d.id)) { L.lit.add(d.id); P.toast('点亮了 ' + d.name); }
          h('km').textContent = (L.p * 3.2).toFixed(2); h('lit').textContent = L.lit.size; h('time').textContent = fmtT(L.el);
          const nxt = LIVE_POIS.find((id) => !L.arrived.has(id));
          if (nxt && L.p >= tOf[nxt]) { L.arrived.add(nxt); showArrive(nxt); const n2 = LIVE_POIS.find((id) => !L.arrived.has(id)); h('next').textContent = n2 ? '下一站 · ' + RJ.poi(n2).name : '快到终点了'; }
          if (L.p >= 1) { L.finished = true; P.toast('路线完成'); setTimeout(() => { if (RJ.alive(root)) P.nav.setState('recap'); }, 900); }
        }
        requestAnimationFrame(frame);
      };
      requestAnimationFrame(frame);
      RJ.liveCtl = {
        root,
        checkin(id) {
          const fx = root.querySelector('[data-slot="stampfx"]'); const p = RJ.poi(id);
          L.done.add(id); L.wait = null; slot.innerHTML = '';
          fx.innerHTML = X(`<div class="§stamp">${esc(p.name)}<small>CHEIN · 12.11</small></div>`);
          requestAnimationFrame(() => fx.classList.add('on'));
          try { (window.Proto && window.Proto.haptic ? window.Proto.haptic('rigid') : 0); } catch (_) { /* no haptics */ }
          const pin = root.querySelector(`[data-pin="${id}"]`);
          if (pin) { const c = pin.querySelectorAll('circle')[1]; if (c) c.setAttribute('fill', '#FFD60A'); const inner = pin.querySelectorAll('circle')[2]; if (inner) inner.remove(); pin.insertAdjacentHTML('beforeend', '<path d="M-4.5 0.5 l3 3 l6-6.5" stroke="#000" stroke-width="2.4" fill="none" stroke-linecap="round" stroke-linejoin="round"/>'); }
          setTimeout(() => { fx.classList.remove('on'); P.toast('盖章成功 · ' + p.name + ' 已收进护照'); setTimeout(() => { fx.innerHTML = ''; }, 300); }, 1500);
        },
        skip() { L.wait = null; slot.innerHTML = ''; P.toast('可以稍后在据点上打卡'); },
      };
    },
  });
  RJ.act('checkin', (t) => { P.closeOverlays(); if (RJ.liveCtl && RJ.alive(RJ.liveCtl.root)) RJ.liveCtl.checkin(t.dataset.arg); });
  RJ.act('liveSkip', () => RJ.liveCtl && RJ.liveCtl.skip());
  RJ.act('livePause', (t) => {
    const L = RJ.live; L.paused = !L.paused;
    t.innerHTML = L.paused ? I('play', 28) : '<svg width="26" height="26" viewBox="0 0 24 24"><path fill="currentColor" d="M6 4h4v16H6zm8 0h4v16h-4z"/></svg>';
    const chip = t.closest('.screen').querySelector('[data-h="chip"]');
    chip.className = X('§live-chip') + (L.paused ? ' paused' : ''); chip.innerHTML = '<i></i>' + (L.paused ? '已暂停' : '漫游中');
    P.toast(L.paused ? '已暂停记录' : '继续漫游');
  });
  RJ.act('liveSpeed', (t) => { const L = RJ.live; L.speed = L.speed >= 4 ? 1 : L.speed * 2; t.textContent = L.speed + '×'; if (P.haptic) P.haptic('selection'); });
  RJ.act('liveLocate', (t) => { const s = t.closest('.screen'); const d = s && s.querySelector('.roam-journey-dot'); if (d) { d.style.transition = 'opacity .2s'; d.style.opacity = '.2'; setTimeout(() => { d.style.opacity = '1'; }, 220); } P.toast('已回到当前位置'); });
  RJ.act('layer', (t) => { t.classList.toggle('on'); const s = RJ.top(); const on = t.classList.contains('on'); s.querySelectorAll('.roam-journey-' + t.dataset.k).forEach((el) => { el.style.display = on ? '' : 'none'; }); P.toast((on ? '显示' : '隐藏') + t.closest('div').querySelector('b').textContent); });

  /* ======================= roam-map (city map home) ======================= */
  RJ.page({
    id: 'roam-map', title: '城市地图', route: null,
    states: ['normal', 'loading', 'no-permission', 'offline', 'empty'],
    nav: { title: '', clear: true, right: [{ icon: 'search', label: '搜索地点', on: { push: 'search-map' } }, { icon: 'people', label: '附近的局', on: { push: 'roam-nearby' } }] },
    render: ({ state }) => {
      if (state === 'loading') return `<div class="§mapwrap"><div class="sk" style="position:absolute;inset:0;border-radius:0"></div></div><div class="§dock">${'<div class="sk" style="height:22px"></div>'.repeat(3)}</div>`;
      const lit = state === 'empty' ? new Set() : RJ.litBy(['live', 'c', 'a']);
      const pct = Math.round(lit.size / 24 * 100);
      return `<div class="§mapwrap">${RJ.map({ lit, pins: 'all', pinSheet: 'rjpoi', pinLabels: true, dot: state === 'no-permission' ? null : RJ.geo.V[4][2] })}</div>
        <div style="position:absolute;left:16px;top:108px;z-index:21" class="row"><button class="§pill" data-push="city-picker">${I('pin', 14)}上海 ${I('down', 12)}</button><button class="§pill" data-push="roam-passport">已点亮 ${pct}%</button></div>
        ${state === 'no-permission' ? `<div style="position:absolute;left:0;right:0;top:152px;z-index:21"><div class="banner">${I('pin', 16)}开启定位后才能点亮附近的街区<button class="link" style="margin-left:auto" data-dialog='{"title":"允许城瘾使用你的位置？","msg":"用于显示附近路线和点亮城市地图","ok":"允许","then":{"state":"normal"}}'>开启</button></div></div>` : ''}
        ${state === 'offline' ? `<div style="position:absolute;left:0;right:0;top:152px;z-index:21">${ui.offline()}</div>` : ''}
        <div class="§side" style="top:260px"><button class="glass-btn" data-sheet="layers" aria-label="图层">${I('map', 20)}</button><button class="glass-btn" data-rjact="liveLocate" aria-label="定位">${I('compass', 20)}</button></div>
        <div class="§dock" style="bottom:calc(env(safe-area-inset-bottom, 0px) + 24px)">
          ${state === 'empty' ? '<div class="small muted">整座城还在迷雾里。走一次，就亮一片。</div>' : `${ui.seg(['推荐线路', '最近记录'], 0, 'mapseg').replace('class="seg"', 'class="seg" style="margin:0"')}
          ${ui.pane('mapseg', 0, `<div class="gap8">${RJ.officialRoutes.map((r) => `<div class="row" style="cursor:pointer" data-push="official-route" data-params='{"id":"${r.id}"}'><img src="${r.cover}" alt="" style="width:56px;height:42px;border-radius:8px;object-fit:cover"><div style="flex:1"><b class="small">${esc(r.name)}</b><div class="tiny muted">${r.city} · ${r.km} km · ${RJ.hm(r.mins)}</div></div>${I('chev', 14)}</div>`).join('')}</div>`)}
          ${ui.pane('mapseg', 1, `<div class="gap8">${RJ.sessions.slice(0, 2).map((s) => `<div class="row" style="cursor:pointer" data-push="roam-record" data-params='{"ts":"${s.ts}"}'><span class="§hex">${I('route', 16)}</span><div style="flex:1"><b class="small">${esc(s.title)}</b><div class="tiny muted">${s.dateCard} · ${s.km} km</div></div>${I('chev', 14)}</div>`).join('')}</div>`)}`}
          <button class="btn primary" data-push="roam-start">${I('play', 18)}开始漫游</button></div>`;
    },
    // AUDIT-5 P2-6: map mode is its own full-screen page (rule 11): no dock over it, the bottom card sits on the safe area
    tabbar: false, dockHide: true,
    sheets: { layers: (c) => P.pages['roam-session'].sheets.layers(c) },
  });

  /* ======================= roam-passport ======================= */
  RJ.page({
    id: 'roam-passport', title: '漫游护照', route: null,
    states: ['normal', 'loading', 'empty', 'error', 'signed-out'],
    nav: { title: '', right: [{ icon: 'share', label: '分享', on: { sheet: 'share' } }] },
    render: ({ state }) => {
      if (state === 'signed-out') return RJ.lt('漫游护照') + ui.signedOut({ detail: '登录后查看你点亮的城市' });
      if (state === 'loading') return RJ.lt('漫游护照') + ui.skeleton('profile');
      if (state === 'error') return RJ.lt('漫游护照') + RJ.err('护照暂时打不开');
      const empty = state === 'empty';
      const lit = empty ? new Set() : RJ.litBy(['live', 'c', 'a']);
      const pct = Math.round(lit.size / 24 * 100);
      const tile = (ic, t, s, on, tint) => `<div class="§tile"${A(on)}><span class="ic" style="background:${tint}">${I(ic, 18)}</span><b>${t}</b><span>${s}</span></div>`;
      return `${RJ.lt('漫游护照', '上海 · 探索者')}
        <div class="§fogmap" style="height:250px" data-push="roam-map">${RJ.map({ lit, labels: false, viewBox: '0 120 400 560' })}<div style="position:absolute;left:16px;top:14px"><div class="§big" style="font-size:52px">${pct}<span class="§unit">%</span></div><div class="small muted">上海已点亮 · ${lit.size} / 24 个街区</div></div><div class="§legend"><span><i style="background:#FFC44D"></i>已点亮区域</span><span><i style="background:#555"></i>仍有迷雾</span></div></div>
        ${empty ? `<div class="pad" style="margin-bottom:16px"><button class="btn primary" data-push="roam-start">出发第一次漫游</button></div>` : ''}
        <div class="stat" style="margin:0 16px 22px"><div data-push="roam-history" style="cursor:pointer"><b>${empty ? 0 : 4}</b><span>次漫游</span></div><div data-push="roam-history" style="cursor:pointer"><b>${empty ? 0 : 13.6}</b><span>公里</span></div><div data-push="p3-stamp-album" style="cursor:pointer"><b>${empty ? 0 : 7}</b><span>城市印章</span></div><div data-push="p3-badge-wall" style="cursor:pointer"><b>${empty ? 0 : 6}</b><span>勋章</span></div></div>
        <div class="§grid2">
          ${tile('route', '漫游记录', '每一次走过的路', { push: 'roam-history' }, '#62B26F')}
          ${tile('flag', '官方线路', '平台推荐的城市路线', { push: 'official-routes' }, '#5B8DEF')}
          ${tile('medal', '收集册', '勋章 · 邮票 · 藏品', { push: 'p3-badge-wall' }, '#E8A23A')}
          ${tile('camera', '今日城市签', '投一张，换一张', { push: 'city-stamp', pstate: 'cam' }, '#C2554B')}
          ${tile('people', '附近的局', '一起走的人', { push: 'roam-nearby' }, '#7B5BD6')}
          ${tile('sparkle', '圣诞寻树', '11 座城的圣诞树', { push: 'journey-xmas' }, '#2F6F4F')}
        </div>
        <div class="group-title">漫游工具</div>
        ${ui.group([{ icon: 'flag', title: '探索目标', sub: '2 / 5 条路线 · 进行中', on: { push: 'tools-goals' } }, { icon: 'calendar', title: '月度回顾', sub: '本月 5 次路线完成', on: { push: 'tools-monthly-recap' } }, { icon: 'clock', title: '那年今日', sub: '1 年前的今天，你在外滩', on: { push: 'tools-anniversary' } }, { icon: 'down', title: '导出探索记录', on: { push: 'tools-export' } }])}
        <div class="spacer"></div>`;
    },
  });

  /* ======================= roam-history (/subpackageRoam/history) ======================= */
  /* Captured account (history__normal + scroll1): 0.1 km, 3 trips, no fog map, single-point thumbs. */
  const HIST = [
    { ts: 'h1', month: '2026年10月', title: '城市漫游', date: '10月29日 周四 · 下午', km: '0.0', shops: '0', time: '0:02' },
    { ts: 'h2', title: '城市漫游', date: '10月22日 周四 · 下午', km: '0.1', shops: '0', time: '97:04' },
    { ts: 'h3', month: '2026年8月', title: '城市漫游', date: '8月20日 周四 · 下午', km: '0.0', shops: '—', time: '0:00' },
  ];
  const histCard = (s, i) => `${s.month ? `<span class="§month">${esc(s.month)}</span>` : ''}<div class="§rc" style="animation-delay:${i * 0.06}s" data-push="roam-record" data-params='{"ts":"${s.ts}"}' role="button" aria-label="${esc(s.date)} ${esc(s.title)}，${s.km} km"><div class="§rcmap"><i class="§only"></i></div><div class="§rcb"><div class="between"><div class="row" style="gap:5px;min-width:0">${I('route', 18)}<b>${esc(s.title)}</b></div><span class="tiny faint">${esc(s.date)}</span></div><div class="§rcst"><div><b>${esc(s.km)}</b><span>km</span></div><div><b>${esc(s.shops)}</b><span>探店</span></div><div><b>${esc(s.time)}</b><span>用时</span></div></div></div></div>`;
  RJ.page({
    id: 'roam-history', title: '漫游记录', route: '/subpackageRoam/history/index',
    states: ['normal', 'loading', 'error', 'partial', 'local', 'empty', 'in-progress', 'signed-out', 'more'],
    refs: { normal: 'xcx/subpackageRoam-history__normal', error: 'xcx/subpackageRoam-history__error__sim' },
    render: ({ state }) => {
      const head = RJ.lt('漫游记录');
      if (state === 'signed-out') return head + ui.empty({ icon: 'lock', title: '登录后查看', action: { label: '登录', on: { push: 'login' } } });
      if (state === 'error') return head + RJ.err('漫游记录加载失败');
      if (state === 'loading') return head + `<div class="pad small muted" role="status" style="text-align:center;padding-top:48px">正在读取漫游记录…</div>`;
      const dl = '<svg width="16" height="16" viewBox="0 0 24 24" aria-hidden="true"><path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="M12 4v10m0 0 4-4m-4 4-4-4M5 19h14"/></svg>';
      const tools = `<div class="§tools"><button class="§tool" data-push="tools-anniversary">${I('calendar', 16)}那年今日</button><button class="§tool" data-push="tools-monthly-recap">${I('filter', 16)}月度回顾</button><button class="§tool" data-push="tools-export">${dl}导出</button></div>`;
      if (state === 'empty') return head + tools + xcxArt('还没有漫游记录') + `<div style="display:flex;justify-content:center;margin-top:12px"><button class="btn primary" data-back>出发第一次漫游</button></div>`;
      if (state === 'in-progress') return head + tools + `<div class="xcx-err" style="display:flex;flex-direction:column;align-items:center;gap:8px;padding:48px 24px;text-align:center"><span style="width:56px;height:56px;border-radius:50%;background:var(--raised);display:grid;place-items:center">${I('clock', 26)}</span><b>正在漫游中</b><p class="small muted" style="margin:0">结束后收录</p><button class="btn primary" data-back>回到地图</button></div>`;
      return `${head}
        ${state === 'partial' ? `<div class="§msg" role="button" data-state="normal" style="cursor:pointer">漫游记录读取失败，当前仅显示已读取记录。点此重试</div>` : ''}
        ${state === 'local' ? `<div class="§msg">本机补充记录暂时无法读取</div>` : ''}
        <div class="§tot"><div class="§big" style="font-size:45px">0.1<span class="§unit">km</span></div><div class="§totrow"><div><b>3</b><span>次漫游</span></div><div><b>—</b><span>家店</span></div><div><b>97:07</b><span>用时</span></div></div></div>
        ${tools}
        ${HIST.map(histCard).join('')}
        ${state === 'more' ? `<div class="§msg" style="background:rgba(255,255,255,.06);color:var(--ink2);cursor:pointer;justify-content:center" data-rjact="moreRuns">加载更多漫游记录</div>` : ''}<div style="height:40px"></div>`;
    },
  });
  RJ.act('moreRuns', (t) => { t.textContent = '正在读取漫游记录…'; setTimeout(() => { if (t.isConnected) t.remove(); }, 700); });

  /* ======================= roam-record (/subpackageRoam/session) ======================= */
  RJ.page({
    id: 'roam-record', title: '本次漫游', route: '/subpackageRoam/session/index',
    states: ['normal', 'loading', 'error', 'missing-param', 'notfound', 'shared-loading', 'gone', 'no-track', 'server-fact', 'no-places', 'no-rewards', 'share-open-error', 'share-drawing', 'share-no-track', 'share-private', 'share-nolink', 'share-fail', 'share-unmade', 'share-denied'],
    refs: { 'missing-param': 'xcx/subpackageRoam-session__notfound', notfound: 'xcx/subpackageRoam-session__notfound' },
    render: ({ state, params }) => {
      const s = RJ.sessions.find((x) => x.ts === params.ts) || RJ.sessions[0];
      const head = RJ.lt('本次漫游');
      if (state === 'loading') return head + `<div class="pad small muted" role="status">正在读取本次漫游</div><div class="pad gap12" style="margin-top:12px">${'<div class="sk" style="height:48px"></div>'.repeat(3)}</div>`;
      if (state === 'shared-loading') return head + `<div class="pad small muted" role="status">正在打开朋友分享的足迹</div>` + ui.skeleton('detail');
      if (state === 'error') return head + RJ.err('这次漫游无法打开');
      if (state === 'share-open-error') return head + RJ.err('这条足迹无法打开');
      if (state === 'missing-param' || state === 'notfound') return head + ui.empty({ icon: 'info', title: '找不到这次漫游', action: { label: '返回漫游历史', on: { back: '' } } });
      if (state === 'gone') return head + RJ.empty('这条足迹已不再公开', '', '去漫游看看', { tab: 'roam' }, 'lock');
      const noRoute = state === 'no-track' || state === 'server-fact';
      const medals = state === 'no-rewards' ? [] : s.medals;
      const placeIds = state === 'no-places' ? [] : ['p1', 'p2', 'p3'].slice(0, Math.max(1, s.shops));
      const mapBlock = noRoute
        ? `<div class="pad small muted" style="min-height:120px;display:grid;place-items:center;text-align:center">${state === 'server-fact' ? '这台设备没有本次路线；仅显示平台记录的完成统计' : '这次没有记录到连续轨迹'}</div>`
        : `<div style="height:240px;background:#2b2f36">${RJ.map({ route: s.route, walked: 1, lit: RJ.litBy([s.route]), pins: ['p1', 'p2', 'p3'], pinSheet: 'rjpoi', viewBox: '20 200 360 420', par: 'xMidYMid meet' })}</div><div style="padding:12px 0 14px"><div class="§track"><div class="§fill" style="width:0"></div></div><div class="tiny muted" style="margin:8px 16px 0" data-h="rp"></div></div>`;
      return `${head}
        <div class="§replay"><div class="§replayhd"><div><div class="tiny faint">本次路线</div><b>${s.dateFull}</b></div>${noRoute ? '' : `<button class="§pill" data-rjact="replay">回放路线 ${I('play', 14)}</button>`}</div>
          ${mapBlock}</div>
        <div class="§kv" style="margin-top:12px">${[['总距离', s.km + ' km'], ['时长', s.time], ['探店', s.shops + ' 家'], ['到达', s.foot + ' 处'], ['探索度', s.pct + '%']].map(([k, v]) => `<div class="§kvr"><span class="muted">${k}</span><b>${v}</b></div>`).join('')}</div>
        <div class="§sech">解锁奖励</div>${medals.length ? medals.map((m) => `<div class="§rwr"><div class="§hex gold §hexl">${I('star', 26)}</div><div><b>${esc(m)}</b><span>成就</span></div></div>`).join('') : '<div class="pad small muted">这次没有解锁新奖励</div>'}
        <div class="§sech">点亮地点</div>${placeIds.length ? placeIds.map((id) => { const p = RJ.poi(id); return `<div class="§rwr"><div class="§hex §hexl">${I('pin', 24)}</div><div><b>${esc(p.name)}</b><span>点亮</span></div></div>`; }).join('') : '<div class="pad small muted">这次没有点亮新地点</div>'}
        ${state === 'server-fact' ? '' : '<div class="pad" style="margin:24px 0 40px"><button class="btn primary" data-sheet="sharecard">分享足迹卡</button></div>'}`;
    },
    sheets: {
      sharecard: (c) => {
        const st = c.state || '';
        if (st.indexOf('share-') === 0 && st !== 'share-denied' && st !== 'share-open-error') {
          const drawing = st === 'share-drawing';
          const unmade = st === 'share-unmade';
          const noTrack = st === 'share-no-track';
          const err = st === 'share-fail' ? '保存失败，请重试' : unmade ? '足迹卡还没生成，请重试' : '';
          const link = st === 'share-private' ? '当前可见范围为仅自己，朋友点开只能看到漫游首页' : st === 'share-nolink' ? '足迹链接没生成，朋友点开只能看到漫游首页' : '';
          const card = drawing ? '<div style="text-align:center;padding:28px 0"><span class="btn busy" style="background:none"></span><b>正在生成足迹卡</b></div>' : unmade ? '' : `<div class="§ticket" style="background:#111;color:#fff;border:.5px solid var(--line)"><div style="height:150px;background:#2b2f36;display:grid;place-items:center">${noTrack ? '<span class="small">这次没有记录到轨迹</span>' : ''}</div><div style="padding:14px"><b>外滩源一小圈</b><div class="tiny muted">2026年12月11日</div><div class="tiny faint" style="margin-top:8px">城瘾 · CityFog</div></div></div>`;
          return `<h4>分享足迹卡</h4><div class="pad gap12">${card}${err ? `<div class="banner err">${P.esc(err)}<button class="btn secondary small" style="margin-left:8px" data-busy data-busy-then='{"toast":"${st === 'share-fail' ? '正在重试保存' : '正在重新生成'}"}'>${st === 'share-fail' ? '重试保存' : '重新生成'}</button></div>` : ''}${link ? `<div class="small">${P.esc(link)}${st === 'share-nolink' ? ' <button class="link" data-busy data-busy-then=\'{"toast":"正在重新生成足迹链接"}\' aria-label="重新生成足迹链接">重试</button>' : ''}</div>` : ''}${drawing || unmade ? '' : '<div class="row"><button class="btn primary" data-busy data-busy-then=\'{"toast":"已保存到相册"}\'>保存到相册</button><button class="btn secondary" data-sheet="share">微信分享</button></div>'}<button class="btn secondary" data-close>返回本次漫游</button></div>`;
        }
        return P.pages['roam-session'].sheets.sharecard(c) + `<div class="pad" style="margin-top:12px"><button class="btn secondary" data-close>返回本次漫游</button></div>`;
      },
    },
    bind: (root, ctx) => {
      const open = ['share-drawing', 'share-no-track', 'share-private', 'share-nolink', 'share-fail', 'share-unmade'];
      if (open.indexOf(ctx.state) >= 0) setTimeout(() => { if (RJ.alive(root)) P.openSheet('sharecard'); }, 80);
      if (ctx.state === 'share-denied') setTimeout(() => { if (RJ.alive(root)) P.openDialog({ title: '需要相册权限', msg: '在设置里允许保存到相册，返回后点“重试保存”。', ok: '去设置', cancel: '取消' }); }, 80);
    },
  });
  RJ.act('replay', (t) => {
    const s = t.closest('.screen'); const w = s.querySelector('.roam-journey-rt-walk'); const f = s.querySelector('.roam-journey-fill'); const lab = s.querySelector('[data-h="rp"]');
    if (t.dataset.playing) { w.classList.remove('anim'); w.style.strokeDashoffset = 0; f.style.transition = 'none'; f.style.width = '100%'; lab.textContent = '路线回放完成'; t.innerHTML = '重新回放 ' + I('play', 14); delete t.dataset.playing; return; }
    t.dataset.playing = '1'; t.textContent = '跳过';
    w.classList.remove('anim'); w.style.strokeDashoffset = 1000; f.style.transition = 'none'; f.style.width = '0';
    void w.getBoundingClientRect();
    requestAnimationFrame(() => { w.classList.add('anim'); w.style.strokeDashoffset = 0; f.style.transition = 'width 3.2s linear'; f.style.width = '100%'; });
    let pct = 0; const iv = setInterval(() => { pct = Math.min(100, pct + 5); if (!RJ.alive(lab) || !t.dataset.playing) { clearInterval(iv); return; } lab.textContent = pct < 100 ? '正在沿足迹前进 · ' + pct + '%' : '路线回放完成'; if (pct >= 100) { clearInterval(iv); delete t.dataset.playing; t.innerHTML = '重新回放 ' + I('play', 14); } }, 160);
  });

  /* ======================= poi-detail (/subpackageRoam/poi-detail) ======================= */
  RJ.page({
    id: 'poi-detail', title: '据点详情', route: '/subpackageRoam/poi-detail/index',
    states: ['normal', 'loading', 'error', 'unavailable', 'missing-param', 'catalog', 'completed', 'pending', 'merchant-error', 'review-fail'],
    refs: { error: 'xcx/subpackageRoam-poi-detail__error' },
    nav: ({ state }) => state === 'error' ? false : { right: [{ icon: 'share', label: '分享', on: { sheet: 'share' } }] },
    render: ({ state, params }) => {
      const p = RJ.poi(params.id || 'p1');
      if (state === 'loading') return ui.skeleton('detail');
      if (state === 'error') return `<div style="position:absolute;inset:0;background:#000;z-index:5;display:flex;flex-direction:column"><div style="display:flex;align-items:center;justify-content:space-between;padding:58px 16px 8px"><span style="width:32px"></span><b style="font:700 17px var(--sysd)">节点详情</b><button class="glass-btn" data-back aria-label="关闭">${I('xmark', 16)}</button></div><div style="flex:1;display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center;padding:24px;gap:12px"><b style="font:700 17px var(--sysd)">节点无法打开</b><p class="small muted" style="margin:0;max-width:28ch">请求参数类型不匹配，参数[id]要求类型为：'Long'，但输入值为：'sh-shanyin-road'</p><button class="btn primary" data-busy data-busy-then='{"state":"error"}'>重试</button></div></div>`;
      if (state === 'unavailable') return RJ.empty('节点未开放或已下线', '', '返回地图', { back: '' }, 'lock');
      if (state === 'missing-param') return RJ.empty('找不到这个节点', '', '返回地图', { back: '' }, 'pin');
      const catalog = state === 'catalog', done = state === 'completed' || state === 'review-fail', pending = state === 'pending';
      const gal = RJ.covers.slice(0, 4);
      const section = (t, body) => `<div style="margin:0 16px 22px"><div style="font:700 17px var(--sysd);margin-bottom:10px">${t}</div>${body}</div>`;
      const row = (k, v, on) => `<div class="cell"${on ? A(on) : ''}><div class="tx"><b style="font-size:15px">${k}</b></div><span class="val"${on ? ' style="color:var(--link)"' : ''}>${esc(v)}</span></div>`;
      if (catalog) return `${RJ.lt(p.name)}<div class="pad gap8" style="margin-bottom:20px"><span class="muted">黄浦区圆明园路（北京东路至南苏州路）</span><div class="row"><button class="§pill" data-asheet='{"title":"导航","items":[{"t":"苹果地图","toast":"打开苹果地图"},{"t":"高德地图","toast":"打开高德地图"}]}'>${I('pin', 14)}导航</button></div><div class="row">${['历史建筑', '免费', '拍照好看'].map((t) => `<span class="chip">${t}</span>`).join('')}</div></div>${section('地点相册', `<img src="${gal[1]}" alt="" style="width:100%;border-radius:12px">`)}${section('地点详情', '<p class="muted" style="margin:0">十九世纪的洋行旧址群，傍晚灯亮时最好看。<br>这是一处城市名录地点，暂未开放互动。</p><button class="link small" style="margin-top:8px" data-rjact="credit">资料来源 展开</button><p class="small muted" data-h="credit" hidden>资料来源：上海市文物局 · 2026</p>')}`;
      return `${state === 'review-fail' ? '<div class="banner err" style="margin:8px 16px">评价没有发出去，请重试</div>' : ''}${state === 'merchant-error' ? '' : `<div style="margin:0 0 18px"><img src="${RJ.covers[0]}" alt="" style="width:100%;height:200px;object-fit:cover;display:block"><div class="row pad" style="margin-top:-30px;align-items:flex-end;gap:12px"><img class="avatar" src="${RJ.memoji[0]}" width="64" height="64" alt="" style="border:3px solid #000;background:#fff"><div style="flex:1"><b style="font:700 20px var(--sysd)">${esc(p.name)}</b><div class="small" style="color:#5BE584">营业中 · 10:00–22:00</div><div class="tiny faint">城市据点 · 第 12 号</div></div></div><div class="row pad" style="margin-top:10px">${['咖啡', '可带宠物', '安静'].map((t) => `<span class="chip">${t}</span>`).join('')}</div></div>`}
        ${section('店铺相册', `<img data-h="photo" src="${gal[0]}" alt="" style="width:100%;border-radius:12px;cursor:zoom-in" data-sheet="photo"><div class="tiny faint" data-h="pidx" style="margin:6px 0">1 / ${gal.length}</div><div class="hscroll" style="padding:0">${gal.map((g, i) => `<img src="${g}" alt="切换第${i + 1}张照片" data-rjact="photo" data-i="${i}" style="width:72px;height:72px;object-fit:cover;border-radius:8px;cursor:pointer;${i ? 'opacity:.5' : ''}">`).join('')}</div>`)}
        ${section('招牌主推', `<div class="row card" data-sheet="featured" style="cursor:pointer"><img src="${RJ.covers[2]}" alt="" style="width:64px;height:64px;border-radius:8px;object-fit:cover"><b>手冲 · 苏州河拼配</b>${I('chev', 14)}</div>`)}
        <div class="card" style="margin:0 16px 22px"><span class="chip blue">漫游 · 到店互动</span><div style="font:700 17px var(--sysd);margin:8px 0 4px">河边的那杯咖啡</div><div class="small muted">到场拍照，观察答题，收藏勋章 · 完成领券</div><div class="small" style="margin:8px 0">拍一张窗边那盆龟背竹，再回答一道观察题。</div><div class="tiny faint">照片仅作任务凭证，不会自动公开到评价。</div><div class="small" style="margin:8px 0">${done ? '地点挑战已完成，勋章已进入我的收藏' : '完成挑战，收藏本地点探索勋章'}</div>
          <div class="row" style="margin-top:6px"><button class="§pill" data-rjact="fav">收藏</button><button class="§pill" data-asheet='{"title":"导航到${esc(p.name)}","items":[{"t":"苹果地图","toast":"打开苹果地图"},{"t":"高德地图","toast":"打开高德地图"},{"t":"腾讯地图","toast":"打开腾讯地图"}]}'>导航</button><button class="§pill" data-push="city-stamp" data-pstate="cam">投一张</button></div></div>
        ${state === 'merchant-error' ? `<div style="margin:0 16px 22px">${RJ.banner('商家信息无法打开', '重试')}</div>` : `${section('品牌故事', '<p class="muted" style="margin:0">开在苏州河边的第三年。老板每天早上沿河走一圈，再开门。</p>')}
        ${section('基本信息', `<div class="group" style="margin:0">${row('商家名称', p.name)}${row('品类', '咖啡 · 轻食')}${row('收费方式', '到店消费')}${row('营业状态', '营业中')}${row('门店地址', '静安区南苏州路 1295 号', { asheet: { title: '导航', items: [{ t: '苹果地图', toast: '打开苹果地图' }, { t: '高德地图', toast: '打开高德地图' }] } })}</div>`)}`}
        ${section('地点详情', '<p class="muted" style="margin:0">河边的老仓库改的，二楼窗边能看见整段苏州河。</p><button class="link small" style="margin-top:8px" data-rjact="credit">资料来源 展开</button><p class="small muted" data-h="credit" hidden>照片由店主提供 · 2026</p>')}
        ${section('玩家评价', `<div class="small muted" style="margin-bottom:10px">4.8 分 · 12 条评价</div>${[['阿柚', 5, '窗边的位置太好了，题目也有意思。'], ['探索者', 4, '豆子很新鲜，勋章做得很可爱。', 1]].map(([n, r, c, mine]) => `<div class="card" style="margin-bottom:10px"><b class="small">${n} · 已完成挑战</b><div class="tiny" style="color:#FFD60A">${'★'.repeat(r)}${'☆'.repeat(5 - r)} ${r} / 5</div><p class="small" style="margin:6px 0 0">${c}</p>${mine ? `<button class="btn danger small" style="margin-top:8px" data-dialog='{"title":"删除我的评价？","ok":"删除","danger":true,"then":{"toast":"评价已删除"}}'>删除我的评价</button>` : ''}</div>`).join('')}${done ? '<button class="btn secondary" data-sheet="review">写评价</button>' : ''}`)}
        ${pending ? `<div style="margin:0 16px 22px" class="gap8"><div class="small muted">结果待确认：商家正在核对你的打卡照片</div><button class="btn secondary" data-busy data-busy-then='{"toast":"仍在确认中"}'>查询当前状态</button><button class="btn secondary" data-busy data-busy-then='{"state":"normal"}'>重新现场核验</button></div>` : ''}
        <div class="cta"><button class="btn secondary" style="flex:1" data-asheet='{"title":"导航","items":[{"t":"苹果地图","toast":"打开苹果地图"},{"t":"高德地图","toast":"打开高德地图"}]}'>导航</button><button class="btn primary" style="flex:1.4"${done || pending ? ' disabled' : ''} data-sheet="challenge">${done ? '挑战已完成' : pending ? '结果待确认' : '开始挑战'}</button></div>`;
    },
    sheets: {
      photo: () => `<div class="pad"><img src="${RJ.covers[0]}" alt="完整照片" style="width:100%;border-radius:16px"></div><div class="pad" style="margin-top:12px"><button class="btn secondary" data-close>关闭</button></div>`,
      featured: () => `<h4>手冲 · 苏州河拼配</h4><div class="pad gap12"><img src="${RJ.covers[2]}" alt="" style="width:100%;border-radius:12px"><div class="muted small">每日限量 20 杯。完成地点挑战可领 5 元券。</div><button class="btn primary" data-close>好</button></div>`,
      challenge: () => `<h4>河边的那杯咖啡</h4><div class="pad gap12"><div class="card gap8"><b>① 拍一张窗边那盆龟背竹</b><button class="btn secondary" data-push="p3-stamp-camera">${I('camera', 18)}去拍照</button></div><div class="card gap8"><b>② 观察题：吧台上方挂着几盏灯？</b><div class="gap8" data-pickgroup>${['2 盏', '3 盏', '4 盏'].map((t) => `<button class="btn secondary" style="height:44px" data-rjact="pick">${t}</button>`).join('')}</div></div><button class="btn primary" data-busy data-busy-then='{"state":"completed"}'>提交</button></div>`,
      review: () => `<h4>评价据点</h4><div class="pad gap12"><div class="§stars" data-stars data-value="0">${[1, 2, 3, 4, 5].map((n) => `<button data-rjact="star" data-n="${n}" aria-label="${n}星">${I('star', 34)}</button>`).join('')}</div><div class="field" style="margin:0"><textarea placeholder="写下真实游玩感受" maxlength="500" data-h="rvtext"></textarea></div><button class="btn primary" data-rjact="poiReview">提交评价</button></div>`,
    },
  });
  RJ.act('photo', (t) => { const s = t.closest('.screen'); s.querySelector('[data-h="photo"]').src = t.src; s.querySelector('[data-h="pidx"]').textContent = (+t.dataset.i + 1) + ' / 4'; t.parentNode.querySelectorAll('img').forEach((x) => { x.style.opacity = x === t ? '1' : '.5'; }); });
  RJ.act('fav', (t) => { if (t.dataset.busy) return; t.dataset.busy = 1; t.textContent = '处理中…'; setTimeout(() => { delete t.dataset.busy; const on = t.dataset.on !== '1'; t.dataset.on = on ? '1' : '0'; t.textContent = on ? '已收藏' : '收藏'; t.classList.toggle('w', on); P.toast(on ? '已收藏' : '已取消收藏'); }, 600); });
  RJ.act('credit', (t) => { const p = t.parentNode.querySelector('[data-h="credit"]'); p.hidden = !p.hidden; t.textContent = '资料来源 ' + (p.hidden ? '展开' : '收起'); });
  RJ.act('poiReview', (t) => {
    const sh = t.closest('.sheet'); const stars = +((sh.querySelector('[data-stars]') || {}).dataset.value || 0); const text = ((sh.querySelector('[data-h="rvtext"]') || {}).value || '').trim();
    if (stars < 1) { P.toast('先点星星打个分'); return; }
    if (!text) { P.toast('写一句游玩感受'); return; }
    const fail = /state=review-fail/.test(location.hash);
    t.classList.add('busy');
    setTimeout(() => { t.classList.remove('busy'); if (fail) { P.toast('评价没有发出去，请重试'); return; } P.closeOverlays(); P.toast('评价已发布'); }, 700);
  });

  /* ======================= official-routes / official-route ======================= */
  /* Captured list (subpackageRoam-official-routes__normal.jpg + scroll1).
     Preset routes open official-route; platform topics open the topic page.
     外滩夜线 is id 1, the route the detail screenshot loaded. */
  const XCX_ROUTES = [
    { id: 'xmas', kind: 'topic', name: '圣诞寻树', meta: '10 座城 · 88 棵圣诞树 · 一个狄更斯的圣诞故事', cover: 'assets/xcx/route-xmas.jpg' },
    { id: '1', kind: 'preset', name: '外滩夜线', meta: '上海 · 2.4 公里 · 2 小时', cover: '', nodes: [
      { order: 1, name: '外滩观景台', address: '上海市黄浦区中山东一路', stay: '30 分钟' },
      { order: 2, name: '外白渡桥', address: '上海市黄浦区中山东一路北端', stay: '25 分钟' },
      { order: 3, name: '东方明珠对岸', address: '上海市黄浦区中山东二路', stay: '30 分钟' },
      { order: 4, name: '十六铺码头', address: '上海市黄浦区中山东二路501号', stay: '35 分钟' },
    ] },
    { id: 'wukang', kind: 'preset', name: '武康路文艺线', meta: '上海 · 1.8 公里 · 1 小时 30 分', cover: '' },
    { id: 'yuyuan', kind: 'preset', name: '豫园老城线', meta: '上海 · 1.5 公里 · 1 小时 20 分', cover: '' },
    { id: 'winter', kind: 'topic', name: '末日寒冬', meta: '上海', cover: 'assets/xcx/route-winter.jpg' },
    { id: 'grad', kind: 'topic', name: '毕业清仓', meta: '厦门', cover: 'assets/xcx/route-grad.jpg' },
    { id: 'band', kind: 'topic', name: '乐队重聚', meta: '西安', cover: 'assets/xcx/route-band.jpg' },
    { id: 'cat', kind: 'topic', name: '一猫三主', meta: '上海', cover: 'assets/xcx/route-cat.jpg' },
    { id: 'mask', kind: 'topic', name: '冒牌货', meta: '上海', cover: 'assets/xcx/route-mask.jpg' },
  ];
  const xcxArt = (title) => `<div class="xcx-art"><div class="fig"><i></i><img src="assets/xcx/empty_state_figure.svg" alt=""></div><b>${esc(title)}</b></div>`;
  const feedSkel = (n) => `<div class="xcx-feedsk" role="status" aria-label="正在读取">${Array.from({ length: n }, () => '<div class="c"><i></i><div class="t"><b></b><b></b><b class="s"></b><span><em></em><em class="z"></em></span></div></div>').join('')}</div>`;
  if (!document.getElementById('xcx-art-css')) {
    const st = document.createElement('style');
    st.id = 'xcx-art-css';
    st.textContent = '.xcx-art{display:flex;flex-direction:column;align-items:center;text-align:center;padding:48px 24px 8px}.xcx-art .fig{position:relative;width:168px;height:150px}.xcx-art .fig i{position:absolute;inset:8px 6px 0;background:url(assets/xcx/empty_state_bg.svg) center/contain no-repeat}.xcx-art .fig img{position:relative;width:100%;height:100%;object-fit:contain}.xcx-art b{margin-top:18px;font:600 15px var(--sys)}.xcx-feedsk{display:flex;flex-direction:column;gap:16px;padding:4px 16px 16px}.xcx-feedsk .c{border-radius:16px;overflow:hidden;background:#1c1c1e}.xcx-feedsk i{display:block;height:171px;background:#141416}.xcx-feedsk .t{padding:16px}.xcx-feedsk b{display:block;height:12px;border-radius:6px;background:#2e2e32;margin-top:8px}.xcx-feedsk b:first-child{width:70%;margin-top:0}.xcx-feedsk b.s{width:85%}.xcx-feedsk span{display:flex;gap:8px;margin-top:14px}.xcx-feedsk em{display:block;width:60px;height:22px;border-radius:99px;background:#2e2e32}.xcx-feedsk em.z{width:44px}.screen[data-page="official-routes"] .§orl{border-radius:16px}.screen[data-page="official-routes"] .§orl img{height:171px;aspect-ratio:auto}.screen[data-page="official-routes"] .§orlb b{font-weight:600;font-size:16px}.screen[data-page="official-route"] .§no{border-color:var(--ink);color:var(--ink);width:30px;height:30px}.screen[data-page="official-route"] .§node b{font:600 15px var(--sys)}.screen[data-page="official-route"] .xcx-sec{font:600 15px var(--sys);color:var(--ink2);margin:0 16px}';
    document.head.appendChild(st);
  }
  RJ.page({
    id: 'official-routes', title: '官方线路', route: '/subpackageRoam/official-routes/index',
    states: ['normal', 'loading', 'error', 'empty'],
    refs: { normal: 'xcx/subpackageRoam-official-routes__normal', empty: 'xcx/subpackageRoam-official-routes__empty__sim', error: 'xcx/subpackageRoam-official-routes__error__sim', loading: 'xcx/subpackageRoam-official-routes__loading__sim' },
    render: ({ state }) => {
      const head = RJ.lt('官方线路');
      if (state === 'loading') return head + feedSkel(3);
      if (state === 'error') return head + RJ.err('线路加载失败');
      if (state === 'empty') return head + xcxArt('还没有上架的官方线路');
      return `${head}${XCX_ROUTES.map((r, i) => {
        const go = r.kind === 'topic'
          ? `data-push="topic-detail" data-params='{"id":"${r.id}"}'`
          : `data-push="official-route" data-params='{"id":"${r.id}"}'`;
        return `<div class="§orl" style="animation-delay:${i * 0.06}s" ${go} role="button" aria-label="查看线路 ${esc(r.name)}">${r.cover ? `<img src="${r.cover}" alt="">` : ''}<div class="§orlb"><b>${esc(r.name)}</b><span>${esc(r.meta)}</span></div></div>`;
      }).join('')}`;
    },
  });
  RJ.page({
    id: 'official-route', title: '线路详情', route: '/subpackageRoam/official-route/index',
    states: ['normal', 'loading', 'error', 'notfound', 'no-nodes'],
    refs: { normal: 'xcx/subpackageRoam-official-route__normal', loading: 'xcx/subpackageRoam-official-route__loading__sim', error: 'xcx/subpackageRoam-official-route__error__sim', notfound: 'xcx/subpackageRoam-official-route__notfound__sim' },
    render: ({ state, params }) => {
      const id = (params && params.id) || '';
      const preset = XCX_ROUTES.find((x) => x.kind === 'preset' && x.id === id);
      const captured = XCX_ROUTES.find((x) => x.id === '1');
      /* error / loading / notfound shots were setData on the already open 外滩夜线 page, so the title stays. */
      const coldMiss = id && !preset;
      const shown = coldMiss ? null : (preset || captured);
      const head = RJ.lt(shown ? shown.name : '线路详情', shown ? shown.meta : '');
      if (state === 'loading') return head + feedSkel(2);
      if (state === 'error') return head + RJ.err('线路加载失败');
      if (state === 'notfound' || (state === 'normal' && coldMiss)) return head + xcxArt('这条线路不存在或已下架');
      const nodes = state === 'no-nodes' || !shown.nodes ? [] : shown.nodes;
      const cover = shown.cover ? `<img src="${shown.cover}" alt="" style="width:calc(100% - 32px);height:171px;object-fit:cover;border-radius:16px;margin:0 16px;display:block">` : '';
      return `${head}${cover}
        <div class="xcx-sec">节点（${nodes.length}）</div>
        ${nodes.length ? nodes.map((n) => `<div class="§node"><span class="§no">${n.order}</span><div><b>${esc(n.name)}</b>${n.address ? `<div class="tiny muted">${esc(n.address)}</div>` : ''}<div class="tiny muted">参考停留 ${esc(n.stay)}</div></div></div>`).join('') : xcxArt('这条线路还没有节点')}`;
    },
  });

  /* ======================= citynode-code (/subpackageRoam/citynode-code) ======================= */
  const qr = (seed) => { let h = seed * 9301 + 49297; const cells = []; for (let i = 0; i < 625; i++) { const x = i % 25, y = (i / 25) | 0; const finder = (a, b) => x >= a && x < a + 7 && y >= b && y < b + 7; let on; if (finder(0, 0) || finder(18, 0) || finder(0, 18)) { const fx = x >= 18 ? x - 18 : x, fy = y >= 18 ? y - 18 : y; on = fx === 0 || fx === 6 || fy === 0 || fy === 6 || (fx >= 2 && fx <= 4 && fy >= 2 && fy <= 4); } else { h = (h * 9301 + 49297) % 233280; on = h / 233280 > 0.52; } cells.push(`<i${on ? ' class="b"' : ''}></i>`); } return cells.join(''); };
  RJ.page({
    id: 'citynode-code', title: '核销码', route: '/subpackageRoam/citynode-code/index',
    states: ['normal', 'loading', 'error', 'error-issue', 'error-qr', 'error-ttl', 'missing-param', 'signed-out'],
    refs: { 'missing-param': 'xcx/subpackageRoam-citynode-code__missing', loading: 'xcx/subpackageRoam-citynode-code__loading__sim' },
    nav: ({ state }) => (state === 'missing-param' || state === 'signed-out') ? { title: '' } : { title: '', left: '<span></span>' },
    render: ({ state }) => {
      if (state === 'signed-out') return ui.signedOut({ title: '登录后查看', detail: '' });
      if (state === 'missing-param') return RJ.empty('链接已失效', '', '返回', { back: '' }, 'info');
      const errText = { error: '网络异常，请稍后重试', 'error-issue': '暂时无法生成核销码，请稍后重试', 'error-qr': '核销码二维码没能生成，请重试', 'error-ttl': '核销码有效期未确认，请重新生成' }[state];
      if (errText) return `<div class="§qrcard" style="background:var(--elev);color:var(--ink)"><button class="§qrx" data-back aria-label="关闭">${I('xmark', 14)}</button><div style="margin:20px 0 10px">${I('tray', 60)}</div><b>${esc(errText)}</b><button class="btn primary" style="height:44px;margin-top:16px" data-busy data-busy-then='{"state":"normal"}'>重试</button></div>`;
      const loading = state === 'loading';
      return `<div class="§qrcard"><button class="§qrx" data-back aria-label="关闭">${I('xmark', 14)}</button>
        <div class="§qr" data-h="qr" aria-label="${loading ? '二维码加载中' : '核销码'}">${loading ? '<div style="grid-column:1/-1;display:grid;place-items:center;background:#f2f2f2;border-radius:12px"><span class="btn busy" style="background:none;color:#888"></span></div>' : qr(7) + `<span class="§qrlogo">${I('logo', 24)}</span>`}</div>
        ${loading ? '' : '<div class="tiny" style="color:#888" data-h="cd">30s 后自动刷新</div>'}</div>
        <div style="text-align:center;margin-top:14px;color:rgba(255,255,255,.72);font-size:13px">出示给商家扫码领券</div>`;
    },
    bind: (root, ctx) => {
      if (ctx.state !== 'normal') return;
      let n = 30, seed = 7;
      const iv = setInterval(() => {
        if (!RJ.alive(root)) { clearInterval(iv); return; }
        n -= 1; if (n <= 0) { n = 30; seed += 1; root.querySelector('[data-h="qr"]').innerHTML = X(qr(seed) + `<span class="§qrlogo">${I('logo', 24)}</span>`); }
        const cd = root.querySelector('[data-h="cd"]'); if (cd) cd.textContent = n + 's 后自动刷新';
      }, 1000);
      RJ.qrReset = () => { n = 31; seed += 1; root.querySelector('[data-h="qr"]').innerHTML = X(qr(seed) + `<span class="§qrlogo">${I('logo', 24)}</span>`); };
    },
  });
  RJ.act('qrNow', () => { if (RJ.qrReset) RJ.qrReset(); });

  /* ======================= city-stamp (/subpackageRoam/citystamp) ======================= */
  const sgNav = () => `<div class="§sgnav"><button class="glass-btn" data-back aria-label="返回">${I('back', 20)}</button><div class="t"><b>今日城市签</b><span>12.17 · 山阴路</span></div><span style="width:44px"></span></div>`;
  RJ.page({
    id: 'city-stamp', title: '今日城市签', route: '/subpackageRoam/citystamp/index',
    states: ['cam', 'cam-denied', 'cam-fail', 'cam-full', 'normal', 'sending', 'print', 'print-empty', 'album-denied', 'mail-fail', 'save-miss', 'exchange-fail', 'print-guard', 'print-noimg'],
    refs: { normal: 'xcx/subpackageRoam-citystamp__write__sim', print: 'xcx/subpackageRoam-citystamp__print__sim', cam: 'xcx/subpackageRoam-citystamp__cam', 'print-empty': 'xcx/subpackageRoam-citystamp__print-empty__sim' },
    nav: false,
    render: ({ state }) => {
      if (state === 'cam' || state === 'cam-denied' || state === 'cam-fail' || state === 'cam-full') {
        const camErr = state === 'cam-denied' ? '相机没授权，去设置里打开' : state === 'cam-fail' ? '相机无法打开，去设置里检查权限' : '正在打开相机';
        return `<div class="§sg">${RJ.map({ lit: RJ.litBy(['live']), labels: false, pins: ['p3'] })}</div>
        <div class="xcxn-cam${state === 'cam-full' ? ' full' : ''}" style="top:140px"><div class="off">${camErr}</div><button class="x" data-back aria-label="关闭取景框">${I('xmark', 14)}</button><button class="fs" data-state="${state === 'cam-full' ? 'cam' : 'cam-full'}" aria-label="${state === 'cam-full' ? '退出全屏' : '全屏放大'}">${I(state === 'cam-full' ? 'down' : 'plus', 16)}</button><button class="fl" aria-label="翻转镜头">${I('camera', 16)}</button><button class="shutter" data-state="normal" aria-label="拍照"></button></div>`;
      }
      if (state === 'normal' || state === 'sending' || state === 'mail-fail') return `<div class="§sg">${state === 'mail-fail' ? '<div class="banner err" style="margin:8px 16px">图没传上去，回去重试一次</div>' : ''}${sgNav()}
        <div class="§note${state === 'sending' ? ' sent' : ''}" data-h="note"><div class="§noteh"><div><b>给下一个来这里的人留一句</b><small data-h="cnt">5/30</small></div><span class="§shot has" data-push="city-stamp" data-pstate="cam" aria-label="重拍"><img src="assets/xcx/stamp-route.svg" alt=""></span></div>
          <textarea maxlength="30" placeholder="比如：巷口那家豆浆七点才开，别去早了" aria-label="留一句给下一个人">山阴路的风</textarea><div class="§notem"><span>山阴路</span><span>18:27</span></div></div>
        <div class="§box" data-h="box" hidden></div>
        <div class="§sghint" data-h="hint">${state === 'sending' ? '投进去了' : '把它拖进信箱，或点下面'}</div>
        <div class="§sgfoot"><button class="btn primary${state === 'sending' ? ' busy' : ''}" data-rjact="mail">${state === 'sending' ? '换 TA 那张…' : '投进信箱'}</button></div></div>`;
      if (state === 'print-empty') return `<div class="§sg">${sgNav()}<div class="§printer"></div><div class="§center" style="margin-top:60px"><b style="font:700 20px var(--sysd)">还没有可以换的票</b><p class="muted small">你留的那句已经投进去了，等下一个人来换。</p></div><div class="§sgfoot"><button class="btn primary" data-back>收下，出发</button></div></div>`;
      const bars = Array.from({ length: 46 }, (_, i) => `<i style="width:${1 + ((i * 7) % 3)}px;margin-right:${1 + ((i * 5) % 3)}px"></i>`).join('');
      const slip = state === 'save-miss' ? '没存上，回去重试一次' : state === 'exchange-fail' ? '换的时候断了，回去重试一次' : '';
      const saveBtn = state === 'print-noimg' ? '<button class="link" data-toast="这张没有图可存">保存到相册</button>' : '<button class="link" data-busy data-busy-then=\'{"toast":"已保存到相册"}\'>保存到相册</button>';
      const shown = state === 'print';
      const take = state === 'print-guard' ? '<button class="btn primary" data-toast="先刮开 TA 留的那句">收下，出发</button>' : shown ? '<button class="btn primary" data-rjact="takeIt">收下，出发</button>' : '<button class="btn primary" data-h="done" disabled data-rjact="takeIt">收下，出发</button>';
      return `<div class="§sg" style="overflow-y:auto">${slip ? `<div class="banner err" style="margin:8px 16px">${slip}</div>` : ''}${sgNav()}<div class="§printer"></div>
        <div class="§paperwrap"><div class="§paper" data-h="paper"><div class="between" style="align-items:flex-start"><div><div class="§slk">出发</div><b style="font-size:18px">山阴路</b><div class="§slk">18:27</div></div><div style="text-align:right"><div class="§slk">签号</div><div class="§slbig">NO. 0007</div></div></div><div class="§slhr"></div>
          <div class="row" style="gap:40px"><div><div class="§slk">留签人</div><b class="small">这一站的某个人</b></div><div><div class="§slk">留于</div><b class="small">12.17 18:20</b></div></div><div class="§slhr"></div>
          <img src="assets/xcx/stamp-route.svg" alt="" style="width:100%;height:140px;object-fit:cover;display:block;border-radius:4px"><div class="§slhr"></div><div class="§slk" style="margin-bottom:6px">留给你的一句</div>
          <div class="§poem"><span>山阴路的风</span>${shown ? '' : '<canvas data-h="scratch" aria-label="刮开 TA 留给你的那句"></canvas>'}</div><div class="§slhr"></div><div class="§bars">${bars}</div></div></div>
        <div style="text-align:center;font-size:12px;color:var(--ink2);margin:10px 0" data-h="hint">${shown ? '把它拖进信箱，或点下面' : '刮开 TA 留给你的那句'}</div>
        <div class="pad gap8" style="align-items:center;padding-bottom:30px">${saveBtn}${take}</div></div>`;
    },
    bind: (root, ctx) => {
      const s = ctx.state;
      if (s === 'album-denied') setTimeout(() => { if (RJ.alive(root)) P.openDialog({ title: '需要相册权限', msg: '在设置里允许保存到相册后再存一次。', ok: '去设置', cancel: '取消' }); }, 80);
      if (s === 'normal') {
        const note = root.querySelector('[data-h="note"]'), box = root.querySelector('[data-h="box"]'), hint = root.querySelector('[data-h="hint"]');
        const ta = note.querySelector('textarea'), cnt = root.querySelector('[data-h="cnt"]');
        ta.addEventListener('input', () => { cnt.textContent = ta.value.length + '/30'; });
        let sx = 0, sy = 0, drag = false;
        note.addEventListener('pointerdown', (e) => { if (e.target === ta || e.target.closest('[data-push]')) return; drag = true; sx = e.clientX; sy = e.clientY; note.classList.add('grab'); note.setPointerCapture(e.pointerId); });
        note.addEventListener('pointermove', (e) => { if (!drag) return; const dx = e.clientX - sx, dy = e.clientY - sy; note.style.transform = `translate(${dx}px,${dy}px) rotate(${dx / 30}deg) scale(.88)`; const over = dy > 200; box.classList.toggle('armed', over); hint.textContent = over ? '松手，投进去' : '把它拖进信箱，或点下面'; });
        const up = (e) => { if (!drag) return; drag = false; note.classList.remove('grab'); const over = e.clientY - sy > 200; box.classList.remove('armed'); if (over) RJ.acts.mail(); else { note.style.transform = ''; hint.textContent = '把它拖进信箱，或点下面'; } };
        note.addEventListener('pointerup', up); note.addEventListener('pointercancel', up);
      }
      if (s === 'print' || s === 'album-denied' || s === 'save-miss' || s === 'exchange-fail' || s === 'print-noimg') {
        const paper = root.querySelector('[data-h="paper"]');
        setTimeout(() => paper.classList.add('out'), 150);
        const cv = root.querySelector('[data-h="scratch"]');
        if (!cv) return;
        const btn = root.querySelector('[data-h="done"]'), hint = root.querySelector('[data-h="hint"]');
        const setup = () => {
          const r = cv.getBoundingClientRect(); if (!r.width) { setTimeout(setup, 200); return; }
          cv.width = r.width; cv.height = r.height; const g = cv.getContext('2d');
          g.fillStyle = '#b9b9b9'; g.fillRect(0, 0, cv.width, cv.height); g.fillStyle = '#9a9a9a'; g.font = '600 12px sans-serif'; g.fillText('刮开这里', 12, cv.height / 2 + 4);
          g.globalCompositeOperation = 'destination-out';
          let down = false; let revealed = false;
          const scratch = (e) => { const b = cv.getBoundingClientRect(); g.beginPath(); g.arc(e.clientX - b.left, e.clientY - b.top, 16, 0, 7); g.fill(); };
          const check = () => { const d = g.getImageData(0, 0, cv.width, cv.height).data; let clear = 0; for (let i = 3; i < d.length; i += 16) if (d[i] === 0) clear++; if (!revealed && clear / (d.length / 16) > 0.6) { revealed = true; cv.style.transition = 'opacity .4s'; cv.style.opacity = '0'; btn.disabled = false; hint.textContent = '收下就走 · 你留的那句已经在等下一个人'; } };
          cv.addEventListener('pointerdown', (e) => { down = true; cv.setPointerCapture(e.pointerId); scratch(e); });
          cv.addEventListener('pointermove', (e) => { if (down) scratch(e); });
          cv.addEventListener('pointerup', () => { down = false; check(); });
          cv.addEventListener('dblclick', () => { g.clearRect(0, 0, cv.width, cv.height); check(); });
        };
        setTimeout(setup, 1700);
      }
    },
  });
  RJ.act('shutter', (t) => { const s = t.closest('.screen'); const f = s.querySelector('[data-h="flash"]'); f.classList.add('on'); setTimeout(() => P.nav.setState('normal'), 450); });
  RJ.act('mail', () => { P.nav.setState('sending'); setTimeout(() => { const top = RJ.top(); if (top && top.dataset.page === 'city-stamp') P.nav.setState('print'); }, 1500); });
  RJ.act('takeIt', () => { P.toast('城市签已收进集邮册'); P.nav.pop(); });

  /* ======================= roam-nearby (/subpackageRoam/nearby) ======================= */
  const NB = [
    { kind: 'team', id: 'tm1', name: '外滩夜行', sub: '城市定向 · 外滩源集合 · 距你 800 m', badge: '3/4', tone: 'team', img: RJ.covers[0], round: false, members: '队长 玩家 · 已组 3 人 · 还差 1 人满员', faces: 3 },
    { kind: 'team', id: 'tm2', name: '苏州河胶片小队', sub: '自由探索 · 四行仓库附近 · 距你 1.2 km', badge: '2/5', tone: 'team', img: RJ.covers[1], round: false, members: '队长 玩家 · 已组 2 人 · 还差 3 人满员', faces: 2 },
    { kind: 'poi', id: 'shanyin', name: '山阴路', sub: '上海市虹口区山阴路', badge: '里弄建筑', tone: 'place', img: RJ.covers[2], round: true, chip: '里弄建筑', letter: '里', color: '#34C759', address: '上海市虹口区山阴路', desc: '看里弄与老公寓的门窗细节，把阅读上海的起点放在居民日常里。', tags: '里弄建筑 · 街巷漫步', sources: ['https://touch.shio.gov.cn/jsp/whjljd_detail.jsp?id=89', 'https://www.shhk.gov.cn/qyfwy/030002/030002002/030002002002/20181206/7cc9807d-1b83-42ec-8803-c81449ed54c5.html'] },
  ];
  if (!document.getElementById('xcx-nearby-css')) {
    const st = document.createElement('style');
    st.id = 'xcx-nearby-css';
    st.textContent = `
.xcxn{position:absolute;inset:0;overflow:hidden;color:#fff;background:#0c1014}
.xcxn-back{position:absolute;z-index:40;left:12px;top:62px;width:36px;height:36px;border:0;border-radius:50%;background:#000;color:#fff;display:grid;place-items:center}
.xcxn-top{position:absolute;z-index:20;left:12px;right:12px;top:108px;display:flex;align-items:center;gap:8px}
.xcxn-top.is-hide{opacity:0;pointer-events:none}
.xcxn-chips{flex:1;min-width:0;display:flex;gap:6px;overflow:auto;scrollbar-width:none}
.xcxn-chip{flex:none;height:35px;padding:0 11px;border:0;border-radius:17px;background:rgba(28,28,30,.88);color:#fff;font:400 13px var(--sys);box-shadow:inset 0 0 0 .5px rgba(255,255,255,.1);display:inline-flex;align-items:center;gap:4px}
.xcxn-chip.on{background:#fff;color:#000;font-weight:600}
.xcxn-caret{width:5px;height:5px;border-right:1.5px solid currentColor;border-bottom:1.5px solid currentColor;transform:translateY(-1px) rotate(45deg)}
.xcxn-caret.up{transform:translateY(2px) rotate(225deg)}
.xcxn-mode{flex:none;height:35px;padding:2px;border-radius:18px;background:rgba(28,28,30,.92);display:flex}
.xcxn-mode button{width:34px;border:0;border-radius:16px;background:transparent;color:rgba(255,255,255,.6);display:grid;place-items:center}
.xcxn-mode button.on{background:#fff;color:#000}
.xcxn-list{position:absolute;z-index:15;left:0;right:0;bottom:0;top:164px;overflow:auto;background:#000;border-radius:22px 22px 0 0;padding:0 16px 40px}
.xcxn-sec{padding:16px 2px 6px;font-size:13px;color:#8A93A0}
.xcxn-row{display:flex;align-items:center;gap:12px;margin-top:10px;padding:13px;border-radius:16px;background:#18181A}
.xcxn-row img{width:51px;height:51px;border-radius:13px;object-fit:cover;flex:none}
.xcxn-row img.r{border-radius:50%}
.xcxn-row b{display:block;font:600 16px var(--sysd)}
.xcxn-row span{display:block;margin-top:4px;font-size:12px;color:#8A93A0}
.xcxn-badge{flex:none;padding:4px 9px;border-radius:100px;font:600 12px var(--sys)}
.xcxn-badge.team{background:rgba(10,132,255,.18);color:#5AA9FF}
.xcxn-badge.place{background:rgba(124,240,160,.16);color:#7CF0A0}
.xcxn-badge.shop{background:rgba(255,159,10,.16);color:#FFB547}
.xcxn-strip{position:absolute;z-index:18;left:0;right:0;bottom:0;padding:0 0 28px}
.xcxn-head{display:inline-flex;align-items:center;height:29px;margin:0 0 8px 16px;padding:0 12px;border-radius:15px;background:rgba(28,28,30,.88);font:600 13px var(--sys)}
.xcxn-cards{display:flex;gap:12px;overflow:auto;padding:0 16px 8px;scrollbar-width:none}
.xcxn-card{position:relative;flex:none;width:350px;height:139px;border-radius:14px;overflow:hidden;background:#2C2C2E}
.xcxn-card img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
.xcxn-card .sh{position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0) 30%,rgba(0,0,0,.8))}
.xcxn-card .cp{position:absolute;left:14px;right:14px;bottom:12px;display:flex;flex-direction:column}
.xcxn-card em{font:700 11px var(--sys);font-style:normal}
.xcxn-card em.team{color:#64D2FF}.xcxn-card em.place{color:#7CF0A6}.xcxn-card em.shop{color:#FFB340}
.xcxn-card b{font:700 15px var(--sysd);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.xcxn-card small{margin-top:2px;font-size:11px;color:rgba(255,255,255,.72);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.xcxn-empty{margin:0 16px;padding:16px 16px 18px;border-radius:16px;background:#000;text-align:center;display:flex;flex-direction:column;align-items:center}
.xcxn-empty .fig{position:relative;width:132px;height:118px}.xcxn-empty .fig i{position:absolute;inset:6px 4px 0;background:url(assets/xcx/empty_state_bg.svg) center/contain no-repeat}.xcxn-empty .fig img{position:relative;width:100%;height:100%;object-fit:contain}
.xcxn-empty b{margin-top:6px;font:600 13px var(--sys);color:#8A93A0}
.xcxn-light{background:#e7e2d8}.xcxn-light>img{width:100%;height:100%;object-fit:cover;display:block}
.xcxn-me{position:absolute;left:50%;top:46%;width:34px;height:34px;margin-left:-17px;border-radius:50%;border:2px solid #fff;box-shadow:0 2px 6px rgba(0,0,0,.28);background:#fff}
.xcxn-me img{width:100%;height:100%;border-radius:50%;object-fit:cover;display:block}
.xcxn-me:after{content:"";position:absolute;left:50%;bottom:-7px;margin-left:-5px;border:5px solid transparent;border-top-color:#fff}
.xcxn-corners{position:absolute;z-index:20;left:16px;right:16px;display:flex;justify-content:space-between}
.xcxn-corner{width:44px;height:44px;border:0;border-radius:22px;background:#000;color:#fff;display:grid;place-items:center}
.xcxn-err{position:absolute;z-index:22;left:24px;right:24px;top:180px;padding:22px 16px;border-radius:16px;background:#1C1C1E;text-align:center}
.xcxn-err b{display:block;margin-bottom:12px}
.xcxn-dim{position:absolute;inset:0;z-index:60;background:rgba(0,0,0,.62)}
.xcxn-sheet{position:absolute;z-index:70;left:0;right:0;bottom:0;max-height:78%;overflow:auto;padding:8px 20px 28px;border-radius:28px 28px 0 0;background:#1C1C1E;color:#fff}
.xcxn-grab{width:40px;height:4px;border-radius:2px;margin:6px auto 0;background:rgba(255,255,255,.28)}
.xcxn-x{position:absolute;right:16px;top:16px;width:32px;height:32px;border:0;background:transparent;color:#C4CBD4}
.xcxn-h{margin:18px 0 0;font:700 20px var(--sysd)}
.xcxn-mem{display:flex;align-items:center;gap:8px;margin-top:12px;color:#C4CBD4;font-size:13px}
.xcxn-mem img{width:28px;height:28px;border-radius:50%;margin-left:-8px;border:2px solid #1C1C1E}
.xcxn-mem img:first-child{margin-left:0}
.xcxn-note{margin-top:16px;padding:10px 14px;border-radius:12px;font-size:13px;line-height:1.4}
.xcxn-note.plain{background:#1A1A1A;color:#C4CBD4}
.xcxn-note.ok{background:rgba(74,222,128,.14);color:#4ADE80}
.xcxn-note.wait{background:rgba(150,97,10,.28);color:#F5B446}
.xcxn-note.bad{background:rgba(248,113,113,.14);color:#F87171}
.xcxn-btn{display:flex;align-items:center;justify-content:center;height:48px;margin-top:18px;border:0;border-radius:999px;background:#fff;color:#000;font:600 16px var(--sys);width:100%}
.xcxn-btn.s{background:#2C2C2E;color:#fff}
.xcxn-foot{display:block;margin-top:10px;text-align:center;color:#8A93A0;font-size:12px}
.xcxn-report{display:block;margin:16px auto 0;border:0;background:none;color:#8A93A0;font-size:13px}
.xcxn-app{display:flex;gap:10px;align-items:flex-start;margin-top:12px}
.xcxn-app img{width:44px;height:44px;border-radius:50%}
.xcxn-app b{display:block}.xcxn-app span{display:block;color:#8A93A0;font-size:12px}
.xcxn-acts{display:flex;gap:8px;margin-left:auto}
.xcxn-sbtn{height:32px;padding:0 12px;border:0;border-radius:12px;font:600 13px var(--sys)}
.xcxn-sbtn.w{background:#fff;color:#000}.xcxn-sbtn.s{background:#2C2C2E;color:#fff}
.xcxn-mdd{position:absolute;z-index:31;top:156px;left:16px;min-width:180px;padding:6px;border-radius:16px;background:rgba(36,36,38,.97)}
.xcxn-mdd div{display:flex;align-items:center;gap:8px;padding:10px;border-radius:10px;font-size:14px}
.xcxn-mdd span{margin-left:auto;font-size:11px;color:#8E8E93}
.xcxn-pc{position:absolute;z-index:65;left:50%;top:180px;width:280px;margin-left:-140px;border-radius:22px;overflow:visible;background:#1C1C1E;color:#fff}
.xcxn-pc.x{left:12px;right:12px;top:108px;bottom:24px;width:auto;margin:0;display:flex;flex-direction:column}
.xcxn-chip2{position:absolute;left:50%;top:-16px;transform:translateX(-50%);display:flex;align-items:center;gap:6px;padding:4px 12px 4px 4px;border-radius:18px;background:#2C2C2E;font:800 15px var(--sysd);white-space:nowrap}
.xcxn-chip2 i{width:24px;height:24px;border-radius:50%;display:grid;place-items:center;font:700 13px var(--sys);font-style:normal;background:#34C759}
.xcxn-ph{position:relative;height:168px;border-radius:22px 22px 0 0;overflow:hidden}
.xcxn-ph img{width:100%;height:100%;object-fit:cover}
.xcxn-ph .nm{position:absolute;left:12px;right:12px;bottom:10px}
.xcxn-ph b{display:block;font:700 16px var(--sysd)}
.xcxn-meta{padding:8px 14px 0;font-size:12px;color:#C4CBD4}
.xcxn-backf{padding:16px 14px 12px}
.xcxn-backf .ad{color:#8A93A0;font-size:13px}
.xcxn-ft{display:flex;justify-content:space-between;padding:8px 14px 12px;color:#8A93A0;font-size:12px}
.xcxn-game{margin-top:12px;padding:12px;border-radius:12px;background:#2C2C2E}
.xcxn-game b{display:block;margin:4px 0}
.xcxn-step{display:block;font-size:13px;color:#C4CBD4}
.xcxn-row2{display:flex;justify-content:space-between;gap:12px;padding:10px 0;border-top:.5px solid rgba(255,255,255,.08);font-size:14px}
.xcxn-row2 span{color:#8A93A0}
.xcxn-cam{position:absolute;z-index:26;left:14px;right:14px;top:120px;height:360px;border-radius:22px;overflow:hidden;background:#15181C;box-shadow:0 18px 44px rgba(0,0,0,.7)}
.xcxn-cam.full{left:0;right:0;top:0;height:100%;border-radius:0}
.xcxn-cam .off{position:absolute;inset:0;display:grid;place-items:center;color:#8A93A0;font-size:13px}
.xcxn-cam .x{position:absolute;left:12px;top:12px;width:32px;height:32px;border:0;border-radius:16px;background:rgba(0,0,0,.5);color:#fff}
.xcxn-cam.full .x{top:62px}
.xcxn-cam .fs{position:absolute;left:16px;bottom:24px;width:34px;height:34px;border:0;border-radius:17px;background:rgba(0,0,0,.5);color:#fff}
.xcxn-cam .fl{position:absolute;right:16px;bottom:26px;width:30px;height:30px;border:0;background:transparent;color:#fff}
.xcxn-cam .shutter{position:absolute;left:50%;bottom:18px;width:62px;height:62px;margin-left:-31px;border-radius:50%;border:4px solid rgba(255,255,255,.45);background:#fff}
.xcxn-hint{display:block;margin-top:8px;color:#F5B446;font-size:12px}
`;
    document.head.appendChild(st);
  }
  const nbRows = (state) => (state === 'teams' ? NB.filter((r) => r.kind === 'team') : (state === 'normal' || state === 'list' || state === 'wide' || state === 'empty' || state === 'list-empty' || state === 'loading' || state === 'error' || state === 'denied' || state === 'filter' || state === 'filter-shop' ? [] : NB));
  const nbHeader = (rows, loaded) => (!loaded ? '附近' : !rows.length ? '附近 · 0 个节点' : '附近 · ' + rows.filter((r) => r.kind === 'team').length + ' 支队伍' + (rows.some((r) => r.tone === 'place') ? ' · ' + rows.filter((r) => r.tone === 'place').length + ' 处地点' : '') + (rows.some((r) => r.tone === 'shop') ? ' · ' + rows.filter((r) => r.tone === 'shop').length + ' 家商家' : ''));
  const TEAM_MODES = {
    team: { notice: '加入队伍需要先持有这一场的票', tone: 'plain', primary: '去买这场的票', on: 'data-push="activity-detail"' },
    'team-ticket': { notice: '✓ 你已持有这一场的票', tone: 'ok', primary: '申请加入', on: 'data-sheet="apply"' },
    'team-joined': { notice: '✓ 你已在这支队伍里', tone: 'ok', primary: '进入队伍', on: 'data-push="team-detail" data-params=\'{"id":"tm1"}\'' },
    'team-pending': { notice: '◷ 已申请 · 等队长同意', tone: 'wait', secondary: '撤回申请', foot: '开场前未处理会自动失效' },
    'team-rejected': { notice: '不能再申请这支队伍', tone: 'bad' },
  };
  RJ.page({
    id: 'roam-nearby', title: '附近', route: '/subpackageRoam/nearby/index',
    states: ['normal', 'list', 'teams', 'wide', 'loading', 'empty', 'list-empty', 'error', 'denied', 'team', 'team-ticket', 'team-joined', 'team-pending', 'team-rejected', 'leader', 'leader-empty', 'filter', 'filter-shop', 'poi', 'poi-back', 'poi-expand', 'poi-game', 'poi-hint', 'poi-src', 'fail', 'cam', 'cam-full'],
    refs: { normal: 'xcx/subpackageRoam-nearby__normal', list: 'xcx/subpackageRoam-nearby__list' },
    nav: false,
    render: ({ state }) => {
      const list = state === 'list' || state === 'list-empty';
      const loaded = state !== 'loading';
      const rows = nbRows(state);
      const sheet = TEAM_MODES[state] || state === 'leader' || state === 'leader-empty' || state.indexOf('poi') === 0;
      const poiOpen = state.indexOf('poi') === 0;
      const rangeAll = state === 'wide';
      const rangeText = rangeAll ? '全部距离' : '20 公里';
      const teamOn = state === 'teams';
      const place = NB[2];
      const chips = `<div class="xcxn-chips"><button class="xcxn-chip${teamOn ? '' : ' on'}" data-state="normal">全部</button><button class="xcxn-chip${teamOn ? ' on' : ''}" data-state="teams">主题队伍</button><button class="xcxn-chip" data-state="filter">地点玩法<i class="xcxn-caret${state === 'filter' ? ' up' : ''}"></i></button><button class="xcxn-chip" data-state="filter-shop">商家<i class="xcxn-caret${state === 'filter-shop' ? ' up' : ''}"></i></button></div><div class="xcxn-mode"><button class="${list ? '' : 'on'}" data-state="normal" aria-label="地图">${I('map', 18)}</button><button class="${list ? 'on' : ''}" data-state="list" aria-label="列表"><svg width="18" height="18" viewBox="0 0 24 24" aria-hidden="true"><path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M8 7h12M8 12h12M8 17h12M4 7h.01M4 12h.01M4 17h.01"/></svg></button></div>`;
      const rowHtml = rows.map((r) => `<div class="xcxn-row" data-state="${r.kind === 'team' ? 'team' : 'poi'}" role="button"><img class="${r.round ? 'r' : ''}" src="${r.img}" alt=""><div style="flex:1;min-width:0"><b>${esc(r.name)}</b><span>${esc(r.sub)}</span></div><em class="xcxn-badge ${r.tone}">${esc(r.badge)}</em></div>`).join('');
      const cards = rows.map((r) => `<div class="xcxn-card" data-state="${r.kind === 'team' ? 'team' : 'poi'}" role="button" aria-label="${esc(r.name)}，${esc(r.badge)}"><img src="${r.img}" alt=""><div class="sh"></div><div class="cp"><em class="${r.tone}">${esc(r.badge)}</em><b>${esc(r.name)}</b><small>${esc(r.sub)}</small></div></div>`).join('');
      const listPane = list ? `<div class="xcxn-list"><div class="xcxn-sec">${rangeAll ? '范围 全部距离' : '范围 ' + rangeText + '内'} · ${loaded ? rows.length : '—'} 个</div>${rowHtml}${loaded && !rows.length ? '<div class="xcxn-foot" style="text-align:left;margin:8px 2px">附近暂无节点</div>' : ''}</div>` : '';
      const emptyCard = '<div class="xcxn-empty"><div class="fig"><i></i><img src="assets/xcx/empty_state_figure.svg" alt=""></div><b>附近暂无节点</b></div>';
      const mapPane = !list && !sheet ? `<div class="xcxn-strip"><div class="xcxn-head">${esc(nbHeader(rows, loaded))}</div>${loaded && !rows.length && state !== 'error' && state !== 'denied' ? emptyCard : ''}${rows.length ? `<div class="xcxn-cards">${cards}</div>` : ''}</div><div class="xcxn-corners" style="bottom:${rows.length ? 220 : 210}px"><button class="xcxn-corner" data-sheet="range" aria-label="范围：${rangeText}"><svg width="18" height="18" viewBox="0 0 24 24" aria-hidden="true"><path fill="currentColor" d="m3 11 18-8-8 18-2-8z"/></svg></button><button class="xcxn-corner" data-sheet="style" aria-label="地图样式">${I('map', 18)}</button><button class="xcxn-corner" data-push="my-teams" aria-label="我的队伍">${I('people', 18)}</button></div>` : '';
      const err = state === 'error' || state === 'denied' ? `<div class="xcxn-err"><b>${state === 'denied' ? '当前内容无法查看' : '附近信息获取失败'}</b><button class="xcxn-btn" data-state="normal">重试</button></div>` : '';
      const t = NB[0];
      const mode = TEAM_MODES[state];
      const teamSheet = mode ? `<div class="xcxn-dim" data-state="normal" aria-label="关闭"></div><div class="xcxn-sheet"><div class="xcxn-grab"></div><button class="xcxn-x" data-state="normal" aria-label="关闭">${I('xmark', 16)}</button><div class="xcxn-h">${esc(t.name)}</div><div class="xcxn-mem">${RJ.memoji.slice(0, t.faces).map((m) => `<img src="${m}" alt="">`).join('')}<span>${esc(t.members)}</span></div><div class="xcxn-note ${mode.tone}">${esc(mode.notice)}</div>${mode.primary ? `<button class="xcxn-btn" ${mode.on}>${esc(mode.primary)}</button>` : ''}${mode.secondary ? `<button class="xcxn-btn s" data-busy data-busy-then='{"state":"normal"}'>${esc(mode.secondary)}</button>` : ''}${mode.foot ? `<span class="xcxn-foot">${esc(mode.foot)}</span>` : ''}<button class="xcxn-report" data-push="report">举报队伍</button></div>` : '';
      const leadN = state === 'leader-empty' ? 0 : 1;
      const lead = state === 'leader' || state === 'leader-empty' ? `<div class="xcxn-dim" data-state="normal" aria-label="关闭"></div><div class="xcxn-sheet"><div class="xcxn-grab"></div><button class="xcxn-x" data-state="normal" aria-label="关闭">${I('xmark', 16)}</button><div class="xcxn-h">我的队伍 · 外滩夜行</div><div class="xcxn-sec">申请加入(${leadN})</div>${leadN ? `<div class="xcxn-app"><img src="${RJ.memoji[0]}" alt=""><div style="flex:1"><b>玩家</b><span>持本场票 · 12 分钟前申请</span></div><div class="xcxn-acts"><button class="xcxn-sbtn s" data-dialog='{"title":"拒绝这条申请？","msg":"拒绝后对方不能再申请加入这支队伍。此操作不可撤销。","ok":"拒绝申请","danger":true,"then":{"toast":"已拒绝申请"}}'>拒绝</button><button class="xcxn-sbtn w" data-busy data-busy-then='{"toast":"已同意"}'>同意</button></div></div>` : '<span class="xcxn-foot">暂无申请</span>'}</div>` : '';
      const drop = state === 'filter' || state === 'filter-shop' ? `<div class="xcxn-dim" style="background:transparent;z-index:25" data-state="normal" aria-label="收起选项"></div><div class="xcxn-mdd" role="listbox">${(state === 'filter' ? [['全部地点', 1], ['里弄建筑', 1], ['街巷漫步', 1]] : [['全部商家', 0]]).map(([l, n]) => `<div role="option" data-state="${state === 'filter' ? 'normal' : 'teams'}"><span>${l}</span><span>${n}</span></div>`).join('')}</div>` : '';
      const game = state === 'poi-game' || state === 'poi-hint';
      const expanded = state === 'poi-expand' || state === 'poi-src' || game;
      const poi = poiOpen ? `<div class="xcxn-dim" style="background:transparent" data-state="normal" aria-label="收起卡片"></div><div class="xcxn-pc${expanded ? ' x' : ''}">${state === 'poi' ? `<div class="xcxn-chip2"><i>${place.letter}</i>${esc(place.chip)}</div><div class="xcxn-ph" data-state="poi-back" role="button" aria-label="翻面看介绍"><img src="${place.img}" alt=""><div class="nm"><b>${esc(place.name)}</b></div></div><div class="xcxn-meta">${esc(place.address)}</div><div class="xcxn-ft"><span data-state="poi-expand" role="button">上滑展开</span><span>${esc(place.chip)}</span></div>` : `<div class="xcxn-backf"><div class="between"><b style="font:700 18px var(--sysd)">${esc(place.name)}</b><button class="xcxn-x" style="position:static" data-state="normal" aria-label="收起">${I('xmark', 16)}</button></div><div class="ad">${esc(place.address)}</div><p>${esc(place.desc)}</p>${game ? `<div class="xcxn-game"><div class="between"><span>地点玩法</span></div><b>地点挑战</b><span class="xcxn-step">1 到场拍照</span><span class="xcxn-step">2 观察答题</span><span class="xcxn-step">3 收藏勋章</span></div><div class="xcxn-row2" data-toast="已复制地点名"><span>小红书</span><span>复制地点名去搜笔记</span></div><div class="xcxn-row2"><span>类型</span><b>${esc(place.tags)}</b></div><div class="xcxn-row2"><span>地址</span><b>${esc(place.address)}</b></div><div class="xcxn-sec">玩家评价</div><div class="xcxn-foot">还没有评价。完成挑战后来写第一条。</div>${state === 'poi-hint' ? '<span class="xcxn-hint">需要定位才能确认你到了这里</span>' : ''}` : `<div class="xcxn-row2"><span>类型</span><b>${esc(place.tags)}</b></div><div class="xcxn-row2"><span>地址</span><b>${esc(place.address)}</b></div><button class="xcxn-report" data-state="${state === 'poi-src' ? 'poi-expand' : 'poi-src'}">资料来源 ${state === 'poi-src' ? '收起' : '展开'}</button>${state === 'poi-src' ? place.sources.map((u) => `<div class="xcxn-foot" data-toast="已复制">${esc(u)}</div>`).join('') : ''}`}${expanded ? `<button class="xcxn-btn" data-state="${game ? 'cam' : 'normal'}">${game ? '开始挑战' : '去这里'}</button>${game ? '<button class="xcxn-btn s">导航</button>' : ''}` : '<div class="xcxn-ft"><span data-state="poi-expand" role="button">上滑展开</span><span>里弄建筑</span></div>'}</div>`}</div>` : '';
      const cam = state === 'cam' || state === 'cam-full' ? `<div class="xcxn-cam${state === 'cam-full' ? ' full' : ''}"><div class="off">正在打开相机</div><button class="x" data-state="poi-game" aria-label="关闭取景框">${I('xmark', 14)}</button><button class="fs" data-state="${state === 'cam-full' ? 'cam' : 'cam-full'}" aria-label="${state === 'cam-full' ? '退出全屏' : '全屏放大'}">${I(state === 'cam-full' ? 'down' : 'plus', 16)}</button><button class="fl" aria-label="翻转镜头">${I('camera', 16)}</button><button class="shutter" aria-label="拍照"></button></div>` : '';
      const fail = state === 'fail' ? `<div class="xcxn-dim" data-state="normal"></div><div class="xcxn-sheet"><div class="xcxn-h">要先买这一场的票</div><p class="xcxn-foot">请稍后再试</p><div style="display:flex;gap:10px"><button class="xcxn-btn" data-push="activity-detail">去买票</button><button class="xcxn-btn s" data-state="normal">先不买</button></div></div>` : '';
      const mapHtml = rows.length ? `<div class="§mapwrap">${RJ.map({ lit: RJ.litBy(['live']), dot: RJ.geo.V[3][2] })}</div>` : `<div class="§mapwrap xcxn-light"><img src="assets/gameplay/map-9914601-light.jpg" alt=""><span class="xcxn-me"><img src="assets/avatar.jpg" alt=""></span></div>`;
      return `<div class="xcxn"><div>${mapHtml}</div><button class="xcxn-back" data-back aria-label="返回">${I('back', 18)}</button><div class="xcxn-top${poiOpen ? ' is-hide' : ''}">${chips}</div>${listPane}${mapPane}${err}${teamSheet}${lead}${drop}${poi}${cam}${fail}</div>`;
    },
    sheets: {
      apply: () => `<h4>申请加入这支队伍</h4><div class="field"><textarea maxlength="200" placeholder="想跟队长说一句（可选）：同场打算、几个人…" aria-label="想跟队长说一句（可选）：同场打算、几个人…"></textarea></div><div class="pad"><button class="btn primary" data-busy data-busy-then='{"toast":"已申请加入，等队长同意"}'>提交申请</button></div>`,
      range: () => `<h4>范围</h4><div class="group" data-pickgroup>${['1 km', '3 km', '5 km', '10 km', '20 km'].map((r, i) => `<div class="cell${i === 4 ? ' on' : ''}" data-rjact="pick" data-toast="范围：${r}"><div class="tx"><b>${r}</b></div><span class="§chk" style="width:18px;height:18px;border-radius:50%;border:1.5px solid var(--ink3);display:grid;place-items:center">${i === 4 ? '<i style="width:8px;height:8px;border-radius:50%;background:#fff"></i>' : ''}</span></div>`).join('')}</div><div class="pad" style="margin-top:12px"><button class="btn primary" data-close>确定</button></div>`,
      style: () => `<h4>地图样式</h4><div class="group" data-pickgroup>${['白', '黑', '纸本', '2077'].map((r, i) => `<div class="cell${i === 1 ? ' on' : ''}" data-rjact="pick" data-toast="地图样式：${r}"><div class="tx"><b>${r}</b></div><span class="§chk">${I('check', 18)}</span></div>`).join('')}</div><div class="pad" style="margin-top:12px"><button class="btn primary" data-close>完成</button></div>`,
    },
  });
})(window.Proto);
