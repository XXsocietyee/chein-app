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
        <div class="nrc-prekm"><b>3.2</b><span>公里 · 约 1 小时</span></div>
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
  const paceLabel = (time, km) => {
    const bits = String(time || '0:0').split(':').map(Number);
    const mins = (bits[0] || 0) * 60 + (bits[1] || 0);
    const k = parseFloat(km);
    if (!k) return '—';
    const per = mins / k;
    let m = Math.floor(per); let sec = Math.round((per - m) * 60);
    if (sec === 60) { m += 1; sec = 0; }
    return m + "'" + String(sec).padStart(2, '0') + '"';
  };
  const statGrid = (cells) => `<div class="nrc-grid">${cells.map(([v, k]) => `<div><b>${v}</b><span>${k}</span></div>`).join('')}</div>`;
  const recap = () => {
    const L = RJ.live; const lit = L.lit.size ? L.lit : RJ.litBy(['live']);
    const done = L.done.size ? [...L.done] : ['p1', 'p2', 'p3'];
    const names = RJ.geo.DISTRICTS.filter((d) => lit.has(d.id)).map((d) => d.name);
    const steps = Math.round(3.2 * 1350);
    return `<div class="nrc-sumhd"><span class="chip green">${I('check', 12)}路线完成</span><div class="row" style="margin-top:8px"><b class="nrc-title">外滩源一小圈</b><button class="glass-btn" data-sheet="rename" aria-label="重命名">${I('pencil', 18)}</button></div><div class="tiny faint">12月11日 15:42 出发</div><div class="nrc-giant">3.2<span>km</span></div></div>
      ${statGrid([['1:12', '时间'], [paceLabel('1:12', 3.2), '配速'], [lit.size, '点亮街区'], [done.length, '印章'], [3, '店铺'], [steps, '步数']])}
      <div class="pad" style="margin-top:-4px"><button class="btn secondary" data-sheet="splits">路线详情</button></div>
      <div class="nrc-sum" style="position:relative;height:300px;background:#111;overflow:hidden">${RJ.map({ lit, pins: LIVE_POIS, done: new Set(done), pinSheet: 'rjpoi', viewBox: '40 220 320 470', labels: false, extra: RJ.nrcPaceExtra ? RJ.nrcPaceExtra('live', 3.2) : '' })}<div style="position:absolute;inset:auto 0 0;height:70px;background:linear-gradient(transparent,#000)"></div></div>
      <div class="§sech">点亮的街区</div><div class="chips" style="flex-wrap:wrap">${names.map((n) => `<button data-toast="${esc(n)} · 已点亮">${esc(n)}</button>`).join('')}</div>
      <div class="§sech">收集的印章</div><div class="hscroll">${done.map((id, i) => { const p = RJ.poi(id); return `<div class="§tile §rise" style="width:120px;align-items:center;animation-delay:${0.1 * i}s" data-push="poi-detail" data-params='{"id":"${id}"}'><div style="width:64px;height:64px;border-radius:50%;border:3px double #FF453A;color:#FF453A;display:grid;place-items:center;font:800 13px var(--sysd);transform:rotate(-12deg);background:#fff4ee">${esc(p.name.slice(0, 2))}</div><b class="small">${esc(p.name)}</b></div>`; }).join('')}</div>
      <div class="§sech">解锁奖励</div><div class="§rwr" data-push="p3-badge-wall"><div class="§hex gold §hexl">${I('star', 26)}</div><div><b>老城慢行者</b><span>成就 · 一次漫游超过 3 公里</span></div></div>
      <div class="cta" style="flex-direction:column;margin-top:20px"><button class="btn primary" data-sheet="sharecard">分享足迹卡</button><div class="row"><button class="btn secondary" data-push="roam-record" data-params='{"ts":"s1"}'>查看本次记录</button><button class="btn secondary" data-rjact="liveDone">完成</button></div></div>`;
  };
  RJ.act('liveDone', () => { RJ.live = freshLive(); P.nav.switchTab('roam'); });
  RJ.page({
    id: 'roam-session', title: '漫游中', route: null,
    states: ['normal', 'paused', 'arrived', 'recap', 'offline', 'no-permission', 'signed-out', 'at-store', 'nav', 'nav-arrive', 'nav-reroute', 'nav-weak', 'nav-paused'],
    nav: ({ state }) => state === 'recap' ? { title: '本次漫游', clear: true, right: [{ icon: 'share', label: '分享', on: { sheet: 'sharecard' } }] } : { title: '', clear: true, left: `<button class="glass-btn" data-dialog='{"title":"离开漫游页面？","msg":"漫游会在后台继续记录轨迹","ok":"离开","then":{"back":""}}' aria-label="返回">${P.icon('back', 21)}</button>`, right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '漫游设置', sheet: 'layers' }, { t: '分享实时位置', sheet: 'safety-share' }, { t: '结束漫游', destructive: true, dialog: { title: '结束本次漫游？', msg: '结束后生成本次漫游回顾', ok: '结束', danger: true, then: { state: 'recap' } } }] } } }] },
    render: ({ state }) => {
      if (state === 'nav' || (state && String(state).indexOf('nav-') === 0)) state = 'normal';
      if (state === 'signed-out') return ui.signedOut({ detail: '登录后开始漫游，点亮你走过的街区' });
      if (state === 'recap') return recap();
      const L = RJ.live;
      if (state === 'normal' && L.finished) RJ.live = freshLive();
      if (state === 'paused') RJ.live.paused = true;
      if (state === 'normal' || state === 'offline' || state === 'at-store') RJ.live.paused = false;
      if (state === 'arrived') RJ.live.paused = false;
      if (state === 'arrived' && !RJ.live.wait) { const t = RJ.tOf('live', RJ.poi('p2').at); RJ.live.p = t; RJ.live.arrived = new Set(['p1', 'p2']); RJ.live.wait = 'p2'; RJ.live.lit = new Set([...RJ.live.lit]); }
      const M = RJ.live;
      const dot = RJ.pointAt('live', M.p);
      const noperm = state === 'no-permission';
      const store = state === 'at-store' ? `<div class="nrc-store" data-nrc-store><div class="nrc-grab" data-nrc-grab></div><div class="row"><b style="font:800 20px var(--sysd)">河畔咖啡</b><span class="chip" style="margin-left:8px">到店了</span></div><div class="tiny muted">合作店 · 苏州河 · 步行 1 分钟</div><div class="nrc-stabs"><button type="button" class="on" data-nrc-stab="pass">通行证</button><button type="button" data-nrc-stab="item">商品</button><button type="button" data-nrc-stab="menu">菜单</button></div><div data-nrc-spane="pass"><div class="nrc-sku"><div>城市印章券<span>到店盖章</span></div><b>合作店 9 折</b></div></div><div data-nrc-spane="item" hidden><div class="nrc-sku"><div>手冲 · 苏州河拼配</div><b>¥38</b></div><div class="nrc-sku"><div>河畔美式</div><b>¥28</b></div><div class="nrc-sku"><div>黄油可颂</div><b>¥22</b></div></div><div data-nrc-spane="menu" hidden><div class="nrc-sku"><div>今日手冲</div><b>限量</b></div><div class="nrc-sku"><div>河畔美式 / 拿铁</div><b>常备</b></div></div><div class="row" style="margin-top:10px"><button class="btn secondary" data-toast="已选到店自取">到店自取</button><button class="btn primary" data-toast="已选寄送">寄送</button></div></div>` : '';
      return `<div class="§mapwrap">${RJ.map({ route: 'live', walked: M.p, lit: M.lit, pins: LIVE_POIS, done: M.done, dot: noperm ? null : dot, pinSheet: 'poi' })}</div>
        <div class="§hud"><div class="nrc-livedist"><b data-h="km">${(M.p * 3.2).toFixed(2)}</b><span>公里</span></div><div class="nrc-livemet"><div><b data-h="time">${fmtT(M.el)}</b><span>时间</span></div><div><b data-h="pace">—</b><span>配速</span></div><div><b data-h="lit">${M.lit.size}</b><span>点亮</span></div></div></div>
        ${state === 'offline' ? `<div style="position:absolute;top:186px;left:0;right:0;z-index:21">${ui.offline().replace('显示的是上次缓存的内容', '轨迹先存在本机，联网后同步')}</div>` : ''}
        <div class="§side"><button type="button" class="glass-btn nrc-fogbtn" data-nrc-fog aria-pressed="true" aria-label="关闭迷雾">雾</button>${P.safety && P.safety.button ? P.safety.button({ compact: true }) : ''}<button class="glass-btn" data-sheet="layers" aria-label="图层">${I('map', 20)}</button><button class="glass-btn" data-rjact="liveLocate" aria-label="定位">${I('compass', 20)}</button><button class="glass-btn" data-push="city-stamp" data-pstate="cam" aria-label="拍城市签">${I('camera', 20)}</button><button class="glass-btn" data-rjact="liveSpeed" aria-label="加速演示" style="font-size:13px">${M.speed}×</button></div>
        ${noperm ? `<div style="position:absolute;left:0;right:0;top:200px;z-index:23">${ui.noPermission({ title: '定位已关闭', detail: '打开定位后，地图才能跟着你走、点亮街区', action: { label: '去开启', on: { dialog: { title: '允许城瘾使用你的位置？', msg: '仅在漫游时使用', ok: '允许', then: { state: 'normal' } } } } }).replace('state-box', 'state-box" style="background:rgba(0,0,0,.75)')}</div>` : ''}
        <div class="§dock"><div data-slot="arrive"></div><div class="§dockrow"><div style="flex:1"><span class="§live-chip${M.paused ? ' paused' : ''}" data-h="chip"><i></i>${M.paused ? '已暂停' : '漫游中'}</span><div class="small muted" style="margin-top:6px" data-h="next">下一站 · ${esc(RJ.poi(LIVE_POIS.find((id) => !M.arrived.has(id)) || 'p4').name)}</div></div>
          <button class="§rbtn stop" aria-label="结束" data-dialog='{"title":"结束本次漫游？","msg":"已走的轨迹和点亮的街区都会保存","ok":"结束","danger":true,"then":{"state":"recap"}}'>${I('xmark', 22)}</button>
          <button class="§rbtn main" aria-label="${M.paused ? '继续' : '暂停'}" data-rjact="livePause" data-h="pause">${M.paused ? I('play', 28) : '<svg width="26" height="26" viewBox="0 0 24 24"><path fill="currentColor" d="M6 4h4v16H6zm8 0h4v16h-4z"/></svg>'}</button></div></div>
        <div class="§stampfx" data-slot="stampfx"></div>${store}`;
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
      splits: () => (RJ.nrcSplitHtml ? RJ.nrcSplitHtml(3.2, '1:12') : '<h4>路线详情</h4>'),
      rename: () => `<h4>重命名</h4><div class="field"><input aria-label="路线名称" value="外滩源一小圈"></div><div class="pad"><button class="btn primary" data-busy data-busy-then='{"toast":"已重命名"}'>保存</button></div>`,
      storefront: () => `<h4>河畔咖啡</h4><div class="pad"><div class="tiny muted">合作店 · 苏州河</div><div class="nrc-sku"><div>城市印章券<span>到店盖章</span></div><b>合作店 9 折</b></div><div class="nrc-sku"><div>手冲 · 苏州河拼配</div><b>¥38</b></div><div class="row" style="margin-top:12px"><button class="btn secondary" data-toast="已选到店自取">到店自取</button><button class="btn primary" data-toast="已选寄送">寄送</button></div></div>`,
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
          const kmNow = L.p * 3.2;
          h('km').textContent = kmNow.toFixed(2); h('lit').textContent = L.lit.size; h('time').textContent = fmtT(L.el);
          const paceEl = root.querySelector('[data-h="pace"]');
          if (paceEl) {
            if (kmNow < 0.05) paceEl.textContent = '—';
            else {
              const per = (L.el / 60) / kmNow;
              let pm = Math.floor(per); let ps = Math.round((per - pm) * 60);
              if (ps === 60) { pm += 1; ps = 0; }
              paceEl.textContent = pm + "'" + String(ps).padStart(2, '0') + '"';
            }
          }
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
        <button class="nrc-mapnum" data-push="roam-passport" aria-label="已点亮 ${pct}%"><b>${pct}</b><small>%</small><span>已点亮</span></button>
        <div style="position:absolute;left:16px;top:196px;z-index:21" class="row"><button class="§pill" data-push="city-picker">${I('pin', 14)}上海 ${I('down', 12)}</button></div>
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
  const runCard = (s, i) => `<div class="§rc nrc-acard" data-nrc-card data-date="${s.iso || ''}" data-km="${s.km}" data-mins="${s.mins || 0}" style="animation-delay:${i * 0.06}s" data-push="roam-record" data-params='{"ts":"${s.ts}"}' role="button" aria-label="${s.dateCard} ${esc(s.title)}，${s.km} km"><div class="§rcmap">${RJ.map({ route: s.route, walked: 1, labels: false, lit: RJ.litBy([s.route]), viewBox: '20 200 360 360' })}</div><div class="§rcb"><div class="between"><div class="row" style="gap:6px">${I('route', 16)}<b>${esc(s.title)}</b></div><span class="tiny faint">${s.dateCard}</span></div><div class="§rcst"><div><b>${s.km}</b><span>km</span></div><div><b>${paceLabel(s.time, s.km)}</b><span>配速</span></div><div><b>${s.time}</b><span>用时</span></div></div>${s.medals.length || s.stamps ? `<div class="row" style="margin-top:10px">${s.medals.map(() => `<span class="§hex gold">${I('star', 14)}</span>`).join('')}${s.stamps ? `<span class="chip">${s.stamps} 枚邮票</span>` : ''}</div>` : ''}</div></div>`;
  RJ.page({
    id: 'roam-history', title: '漫游记录', route: '/subpackageRoam/history/index',
    states: ['normal', 'loading', 'error', 'partial', 'empty', 'in-progress', 'signed-out'],
    refs: {},
    nav: ({ state }) => (state === 'normal' || state === 'partial') ? { title: '漫游记录', clear: true } : { title: '漫游记录' },
    sheets: {
      period: () => `<h4>选择时段</h4><div class="pad"><div class="nrc-period" data-nrc-period><button type="button" data-k="W">周</button><button type="button" class="on" data-k="M">月</button><button type="button" data-k="Y">年</button><button type="button" data-k="A">全部</button></div><div class="nrc-wheel" data-nrc-wheel><button type="button" class="on" data-from="2026-12-01" data-to="2026-12-31" data-km="7.8" data-t="2026年12月">2026年12月</button><button type="button" data-from="2026-11-01" data-to="2026-11-30" data-km="5.8" data-t="2026年11月">2026年11月</button></div><div class="nrc-preview" data-nrc-preview>7.8<small> km</small></div><button class="btn primary" type="button" data-nrc-pick>选择</button></div>`,
    },
    render: ({ state }) => {
      const head = RJ.lt('漫游记录');
      if (state === 'signed-out') return head + ui.signedOut({ detail: '登录后查看你的漫游记录' });
      if (state === 'error') return head + RJ.err('漫游记录加载失败');
      if (state === 'loading') return head + `<div class="pad small muted" role="status">正在读取漫游记录…</div>${ui.skeleton('cards')}`;
      const tools = `<div class="§tools"><button class="§tool" data-push="tools-anniversary">${I('calendar', 24)}那年今日</button><button class="§tool" data-push="tools-monthly-recap">${I('filter', 24)}月度回顾</button><button class="§tool" data-push="tools-export">${I('down', 24)}导出</button></div>`;
      if (state === 'empty' || state === 'in-progress') return head + tools + (state === 'in-progress' ? RJ.empty('正在漫游中', '结束后收录', '回到地图', { push: 'roam-session' }, 'route') : RJ.empty('还没有漫游记录', '', '出发第一次漫游', { push: 'roam-start' }, 'route'));
      const dec = RJ.sessions.filter((s) => (s.iso || '').slice(0, 7) === '2026-12');
      const nov = state === 'partial' ? [] : RJ.sessions.filter((s) => (s.iso || '').slice(0, 7) === '2026-11');
      const shown = state === 'partial' ? RJ.sessions.slice(0, 2) : dec;
      return `<div data-nrc-liquid><div class="tiny" data-hero-title="漫游记录" data-nrc-title>漫游记录</div><div class="nrc-giant" data-nrc-total>7.8</div><div class="nrc-unit">km</div><div class="small" data-nrc-sub style="color:var(--ink3);margin-top:4px">2 次漫游 · 23'05"/km</div></div>
        <div class="nrc-period" data-nrc-period><button type="button" data-k="W">周</button><button type="button" class="on" data-k="M">月</button><button type="button" data-k="Y">年</button><button type="button" data-k="A">全部</button></div>
        <button type="button" class="nrc-perlabel" data-nrc-perlabel data-sheet="period">12月</button>
        ${state === 'partial' ? `<div class="§msg" role="button" data-state="normal" style="cursor:pointer">漫游记录读取失败，当前仅显示已读取记录。点此重试</div>` : ''}
        ${tools}
        <div data-nrc-mgroup><div class="§month">2026年12月 · 2 次 · 7.8 km</div>${shown.map(runCard).join('')}</div>
        ${nov.length ? `<div data-nrc-mgroup hidden><div class="§month">2026年11月 · 2 次 · 5.8 km</div>${nov.map(runCard).join('')}</div>` : ''}
        ${state === 'partial' ? '' : `<div class="§msg" style="background:rgba(255,255,255,.06);color:var(--ink2);cursor:pointer;justify-content:center" data-rjact="moreRuns">加载更多漫游记录</div>`}<div style="height:40px"></div>`;
    },
  });
  RJ.act('moreRuns', (t) => { t.textContent = '正在读取漫游记录…'; setTimeout(() => { t.insertAdjacentHTML('beforebegin', X(runCard({ ts: 's5', title: '武康路慢走', dateCard: '10月30日', iso: '2026-10-30', km: '2.4', mins: 58, shops: 2, time: '0:58', medals: [], stamps: 1, route: 'd', month: '2026年10月' }, 0))); t.remove(); }, 700); });

  /* ======================= roam-record (/subpackageRoam/session) ======================= */
  RJ.page({
    id: 'roam-record', title: '本次漫游', route: '/subpackageRoam/session/index',
    states: ['normal', 'loading', 'error', 'missing-param', 'shared-loading', 'gone', 'share-open-error', 'share-drawing', 'share-no-track', 'share-private', 'share-nolink', 'share-fail', 'share-unmade', 'share-denied'],
    refs: { 'missing-param': 'B09-session-notfound' },
    render: ({ state, params }) => {
      const s = RJ.sessions.find((x) => x.ts === params.ts) || RJ.sessions[0];
      const head = RJ.lt('本次漫游', state === 'normal' ? s.dateFull + ' · ' + s.start : '');
      if (state === 'loading') return head + `<div class="pad small muted" role="status">正在读取本次漫游</div><div class="pad gap12" style="margin-top:12px">${'<div class="sk" style="height:48px"></div>'.repeat(3)}</div>`;
      if (state === 'shared-loading') return head + `<div class="pad small muted" role="status">正在打开朋友分享的足迹</div>` + ui.skeleton('detail');
      if (state === 'error') return head + RJ.err('这次漫游无法打开');
      if (state === 'share-open-error') return head + RJ.err('这条足迹无法打开');
      if (state === 'missing-param') return head + RJ.empty('找不到这次漫游', '', '返回漫游历史', { back: '' }, 'route');
      if (state === 'gone') return head + RJ.empty('这条足迹已不再公开', '', '去漫游看看', { tab: 'roam' }, 'lock');
      const litN = RJ.litBy([s.route]).size;
      const steps = Math.round(parseFloat(s.km) * 1350);
      return `${head}
        <div class="nrc-sumhd"><div class="row"><b class="nrc-title">${esc(s.title)}</b><button class="glass-btn" data-sheet="rename" aria-label="重命名">${I('pencil', 18)}</button></div><div class="nrc-giant">${s.km}<span>km</span></div></div>
        ${statGrid([[s.time, '时间'], [paceLabel(s.time, s.km), '配速'], [litN, '点亮街区'], [s.stamps, '印章'], [s.shops, '店铺'], [steps, '步数']])}
        <div class="pad" style="margin-top:-6px"><button class="btn secondary" data-sheet="splits">路线详情</button></div>
        <div class="§replay nrc-sum"><div class="§replayhd"><div><div class="tiny faint">本次路线</div><b>${s.dateFull}</b></div><button class="§pill" data-rjact="replay">回放路线 ${I('play', 14)}</button></div>
          <div style="height:240px;background:#2b2f36">${RJ.map({ route: s.route, walked: 1, lit: RJ.litBy([s.route]), pins: ['p1', 'p2', 'p3'], pinSheet: 'rjpoi', viewBox: '20 200 360 420', par: 'xMidYMid meet', extra: RJ.nrcPaceExtra ? RJ.nrcPaceExtra(s.route, parseFloat(s.km)) : '' })}</div>
          <div style="padding:12px 0 14px"><div class="§track"><div class="§fill" style="width:100%"></div></div><div class="tiny muted" style="margin:8px 16px 0" data-h="rp">路线回放完成</div></div></div>
        <div class="§sech">解锁奖励</div>${s.medals.length ? s.medals.map((m) => `<div class="§rwr" data-push="p3-badge-wall" style="cursor:pointer"><div class="§hex gold §hexl">${I('star', 26)}</div><div><b>${esc(m)}</b><span>成就</span></div></div>`).join('') : '<div class="pad small muted">这次没有解锁新奖励</div>'}
        <div class="§sech">点亮地点</div>${['p1', 'p2', 'p3'].slice(0, Math.max(1, s.shops)).map((id) => { const p = RJ.poi(id); return `<div class="§rwr" data-push="poi-detail" data-params='{"id":"${id}"}' style="cursor:pointer"><div class="§hex §hexl">${I('pin', 24)}</div><div><b>${esc(p.name)}</b><span>${esc(p.kind)}</span></div></div>`; }).join('')}
        <div class="pad" style="margin:24px 0 40px"><button class="btn primary" data-sheet="sharecard">分享足迹卡</button></div>`;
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
      splits: (c) => {
        const s = RJ.sessions.find((x) => x.ts === (c.params && c.params.ts)) || RJ.sessions[0];
        return RJ.nrcSplitHtml ? RJ.nrcSplitHtml(parseFloat(s.km), s.time) : '<h4>路线详情</h4>';
      },
      rename: (c) => {
        const s = RJ.sessions.find((x) => x.ts === (c.params && c.params.ts)) || RJ.sessions[0];
        return `<h4>重命名</h4><div class="field"><input aria-label="路线名称" value="${esc(s.title)}"></div><div class="pad"><button class="btn primary" data-busy data-busy-then='{"toast":"已重命名"}'>保存</button></div>`;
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
    refs: {},
    nav: { right: [{ icon: 'share', label: '分享', on: { sheet: 'share' } }] },
    render: ({ state, params }) => {
      const p = RJ.poi(params.id || 'p1');
      if (state === 'loading') return ui.skeleton('detail');
      if (state === 'error') return RJ.err('节点无法打开', '重试');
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
  RJ.page({
    id: 'official-routes', title: '官方线路', route: '/subpackageRoam/official-routes/index',
    states: ['normal', 'loading', 'error', 'empty'],
    refs: { normal: 'B90-official-routes-content' },
    render: ({ state }) => {
      const head = RJ.lt('官方线路');
      if (state === 'loading') return head + ui.skeleton('cards');
      if (state === 'error') return head + RJ.err('线路加载失败');
      if (state === 'empty') return head + RJ.empty('还没有上架的官方线路');
      return `${head}<div class="§orl §xm nrc-acard" data-push="journey-xmas" role="button" aria-label="圣诞寻树"><div class="cv" style="background:url(assets/fe-night.jpg) center/cover;position:relative"><div class="§snow">${Array.from({ length: 14 }, (_, i) => `<i style="left:${(i * 37) % 100}%;animation-duration:${4 + (i % 5)}s;animation-delay:-${i * 0.7}s"></i>`).join('')}</div></div><div class="§orlb"><b>圣诞寻树</b><span>10 座城 · 88 棵圣诞树 · 一个狄更斯的圣诞故事</span><div class="tiny" style="margin-top:6px">48 分钟 · 10 座城 · 88 棵</div></div></div>
        ${RJ.officialRoutes.map((r, i) => `<div class="§orl nrc-acard" style="animation-delay:${(i + 1) * 0.06}s" data-push="official-route" data-params='{"id":"${r.id}"}' role="button" aria-label="查看线路 ${esc(r.name)}">${i ? `<img src="${r.cover}" alt="">` : ''}<div class="§orlb"><b>${esc(r.name)}</b><span>${r.city} · ${r.km} km · ${RJ.hm(r.mins)}</span><div class="§rcst" style="margin-top:8px"><div><b>${r.km}</b><span>km</span></div><div><b>${RJ.hm(r.mins)}</b><span>预计</span></div><div><b>${r.nodes.length}</b><span>站</span></div></div></div></div>`).join('')}`;
    },
  });
  RJ.page({
    id: 'official-route', title: '线路详情', route: '/subpackageRoam/official-route/index',
    states: ['normal', 'loading', 'error', 'notfound', 'no-nodes'],
    refs: { normal: 'B91-official-route-content' },
    nav: { right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '分享', sheet: 'share' }, { t: '复制线路名', toast: '已复制' }] } } }] },
    render: ({ state, params }) => {
      const r = RJ.officialRoutes.find((x) => x.id === params.id) || RJ.officialRoutes[0];
      if (state === 'loading') return RJ.lt('线路详情') + ui.skeleton('cards');
      if (state === 'error') return RJ.lt('线路详情') + RJ.err('线路加载失败');
      if (state === 'notfound') return RJ.lt('线路详情') + RJ.empty('这条线路不存在或已下架');
      const nodes = state === 'no-nodes' ? [] : r.nodes;
      return `${RJ.lt(r.name, r.city + ' · ' + r.km + ' km')}
        <div class="nrc-sum" style="margin:0 16px 16px;height:200px;border-radius:16px;overflow:hidden;background:#2b2f36">${RJ.map({ lit: RJ.litBy(['live']), pins: ['p1', 'p2', 'p3', 'p4'], pinSheet: 'rjpoi', viewBox: '40 240 320 440', labels: false, extra: RJ.nrcPaceExtra ? RJ.nrcPaceExtra('live', r.km) : '' })}</div>
        ${statGrid([[r.km, '公里'], [RJ.hm(r.mins), '预计'], [nodes.length, '个节点']])}
        <div style="font:600 15px var(--sys);color:var(--ink2);margin:0 20px 10px">节点（${nodes.length}）</div>
        ${nodes.length ? nodes.map((n, i) => `<div class="§node${n.lat !== null ? ' loc' : ''}"${n.lat !== null ? ` data-rjact="sheet" data-name="node" data-arg="${i}"` : ''} role="button" aria-label="第${i + 1}站 ${esc(n.name)}${n.lat !== null ? '，点击查看位置' : ''}"><span class="§no">${i + 1}</span><div><b>${esc(n.name)}</b><div class="tiny muted">${esc(n.address)}</div><div class="tiny muted">参考停留 ${n.stay}</div></div>${n.img ? `<img src="${n.img}" alt="">` : ''}</div>`).join('') : '<div class="pad small muted">这条线路还没有节点</div>'}
        <div class="spacer"></div><div class="cta"><button class="btn primary" data-push="roam-start" data-params='{"id":"${r.id}"}'>沿这条线路漫游</button></div>`;
    },
    sheets: {
      node: () => { const r = RJ.officialRoutes[0]; const n = r.nodes[+RJ.arg] || r.nodes[0]; return `<h4>第${+RJ.arg + 1}站 · ${esc(n.name)}</h4><div style="height:180px;margin:0 16px 12px;border-radius:16px;overflow:hidden;background:#2b2f36">${RJ.map({ pins: ['p2'], labels: true, viewBox: '200 380 200 220', pinSheet: 'rjpoi' })}</div><div class="pad gap12"><div class="small muted">${esc(n.address)} · 参考停留 ${n.stay}</div><button class="btn primary" data-asheet='{"title":"导航到${esc(n.name)}","items":[{"t":"开始导航","gp":"tn-open","tn":"roam"},{"t":"苹果地图","toast":"打开苹果地图"},{"t":"高德地图","toast":"打开高德地图"}]}'>导航</button></div>`; },
    },
  });

  /* ======================= citynode-code (/subpackageRoam/citynode-code) ======================= */
  const qr = (seed) => { let h = seed * 9301 + 49297; const cells = []; for (let i = 0; i < 625; i++) { const x = i % 25, y = (i / 25) | 0; const finder = (a, b) => x >= a && x < a + 7 && y >= b && y < b + 7; let on; if (finder(0, 0) || finder(18, 0) || finder(0, 18)) { const fx = x >= 18 ? x - 18 : x, fy = y >= 18 ? y - 18 : y; on = fx === 0 || fx === 6 || fy === 0 || fy === 6 || (fx >= 2 && fx <= 4 && fy >= 2 && fy <= 4); } else { h = (h * 9301 + 49297) % 233280; on = h / 233280 > 0.52; } cells.push(`<i${on ? ' class="b"' : ''}></i>`); } return cells.join(''); };
  RJ.page({
    id: 'citynode-code', title: '核销码', route: '/subpackageRoam/citynode-code/index',
    states: ['normal', 'loading', 'error', 'missing-param', 'signed-out'],
    refs: { 'missing-param': 'B10-citynode-code-missing' },
    nav: ({ state }) => (state === 'missing-param' || state === 'signed-out') ? { title: '' } : { title: '', left: '<span></span>' },
    render: ({ state, params }) => {
      if (state === 'signed-out') return ui.signedOut({ detail: '登录后出示核销码领券' });
      if (state === 'missing-param') return RJ.empty('这个核销码打不开', '', '返回', { back: '' }, 'qr');
      const name = RJ.poi(params.poiId || 'p1').name;
      if (state === 'error') return `<div class="§qrcard" style="background:var(--elev);color:var(--ink)"><button class="§qrx" data-back aria-label="关闭">${I('xmark', 14)}</button><div style="margin:20px 0 10px">${I('tray', 60)}</div><b>出码失败</b><div class="small muted" style="margin:6px 0 16px">网络开小差了</div><button class="btn primary" style="height:44px" data-busy data-busy-then='{"state":"normal"}'>重试</button></div>`;
      const loading = state === 'loading';
      return `<div class="§qrcard"><button class="§qrx" data-back aria-label="关闭">${I('xmark', 14)}</button><b style="font:700 20px var(--sysd)">${esc(name)}</b>
        <div class="§qr" data-h="qr">${loading ? '<div style="grid-column:1/-1;display:grid;place-items:center;background:#f2f2f2;border-radius:12px"><span class="btn busy" style="background:none;color:#888"></span></div>' : qr(7) + `<span class="§qrlogo">${I('logo', 24)}</span>`}</div>
        <div class="tiny" style="color:#888" data-h="cd">${loading ? '正在出码…' : '30s 后自动刷新'}</div><div class="tiny" style="color:#555;margin-top:4px;font-family:var(--mono)" data-h="code">${loading ? '' : 'CY 7012 8834'}</div></div>
        <div style="text-align:center;margin-top:14px;color:rgba(255,255,255,.72);font-size:13px">出示给商家扫码领券</div>
        <div class="pad" style="margin-top:28px"><button class="btn secondary" data-busy data-busy-then='{"toast":"已刷新核销码"}' data-rjact="qrNow">立即刷新</button></div>`;
    },
    bind: (root, ctx) => {
      if (ctx.state !== 'normal') return;
      let n = 30, seed = 7;
      const iv = setInterval(() => {
        if (!RJ.alive(root)) { clearInterval(iv); return; }
        n -= 1; if (n <= 0) { n = 30; seed += 1; root.querySelector('[data-h="qr"]').innerHTML = X(qr(seed) + `<span class="§qrlogo">${I('logo', 24)}</span>`); root.querySelector('[data-h="code"]').textContent = 'CY 70' + (10 + seed) + ' ' + (8834 + seed * 7); }
        root.querySelector('[data-h="cd"]').textContent = n + 's 后自动刷新';
      }, 1000);
      RJ.qrReset = () => { n = 31; seed += 1; root.querySelector('[data-h="qr"]').innerHTML = X(qr(seed) + `<span class="§qrlogo">${I('logo', 24)}</span>`); };
    },
  });
  RJ.act('qrNow', () => { if (RJ.qrReset) RJ.qrReset(); });

  /* ======================= city-stamp (/subpackageRoam/citystamp) ======================= */
  const sgNav = () => `<div class="§sgnav"><button class="glass-btn" data-back aria-label="返回">${I('back', 20)}</button><div class="t"><b>今日城市签</b><span>12.11 · 芙城公园 · 老门柱</span></div><span style="width:44px"></span></div>`;
  RJ.page({
    id: 'city-stamp', title: '今日城市签', route: '/subpackageRoam/citystamp/index',
    states: ['cam', 'normal', 'sending', 'print', 'print-empty', 'cam-denied', 'album-denied', 'mail-fail', 'save-miss', 'exchange-fail', 'print-guard', 'print-noimg'],
    refs: { normal: 'B65b-citystamp-write', sending: 'B65b-citystamp-write', print: 'B65c-citystamp-print' },
    nav: false,
    render: ({ state }) => {
      if (state === 'cam' || state === 'cam-denied') return `<div class="§sg">${RJ.map({ lit: RJ.litBy(['live']), labels: false, pins: ['p3'] })}</div>
        <div class="§cam" style="background-image:url(${RJ.covers[2]})">${state === 'cam-denied' ? `<div style="position:absolute;inset:0;background:#111;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:12px;padding:24px;text-align:center"><b>需要相机权限</b><span class="small muted">在设置里允许城瘾使用相机，才能拍城市签</span><button class="btn primary small" data-dialog='{"title":"打开设置？","ok":"去设置","then":{"state":"cam"}}'>去设置里开启</button></div>` : '<div class="live"></div><div class="§hint">对准你到达的地方 · 1:1</div><div class="flash" data-h="flash"></div>'}</div>
        <button class="glass-btn §camx" data-back aria-label="关闭">${I('xmark', 18)}</button>
        ${state === 'cam' ? `<button class="§campad" style="left:40px" data-toast="全屏取景" aria-label="全屏">${I('phone', 18)}</button><button class="§shutter" data-rjact="shutter" aria-label="拍照"></button><button class="§campad" style="right:40px" data-toast="已翻转镜头" aria-label="翻转">${I('camera', 18)}</button>` : ''}`;
      if (state === 'normal' || state === 'sending' || state === 'mail-fail') return `<div class="§sg">${state === 'mail-fail' ? '<div class="banner err" style="margin:8px 16px">图没传上去，回去重试一次</div>' : ''}${sgNav()}
        <div class="§note${state === 'sending' ? ' sent' : ''}" data-h="note"><div class="§noteh"><div><b>给下一个来这里的人留一句</b><small data-h="cnt">10/30</small></div><span class="§shot has" data-push="city-stamp" data-pstate="cam" aria-label="重拍"><img src="${RJ.covers[2]}" alt=""></span></div>
          <textarea maxlength="30" placeholder="比如：巷口那家豆浆七点才开，别去早了" aria-label="留一句给下一个人">巷口那家豆浆七点才开</textarea><div class="§notem"><span>芙城公园 · 老门柱</span><span>21:12</span></div></div>
        <div class="§box" data-h="box"><img src="${RJ.A('mailbox.png')}" alt="信箱"></div>
        <div class="§sghint" data-h="hint">${state === 'sending' ? '投进去了' : '把它拖进信箱，或点下面'}</div>
        <div class="§sgfoot"><button class="btn primary${state === 'sending' ? ' busy' : ''}" data-rjact="mail">${state === 'sending' ? '换 TA 那张…' : '投进信箱'}</button></div></div>`;
      if (state === 'print-empty') return `<div class="§sg">${sgNav()}<div class="§printer"></div><div class="§center" style="margin-top:60px"><b style="font:700 20px var(--sysd)">还没有可以换的票</b><p class="muted small">你留的那句已经投进去了，等下一个人来换。</p></div><div class="§sgfoot"><button class="btn primary" data-back>收下，出发</button></div></div>`;
      const bars = Array.from({ length: 46 }, (_, i) => `<i style="width:${1 + ((i * 7) % 3)}px;margin-right:${1 + ((i * 5) % 3)}px"></i>`).join('');
      const slip = state === 'save-miss' ? '没存上，回去重试一次' : state === 'exchange-fail' ? '换的时候断了，回去重试一次' : '';
      const saveBtn = state === 'print-noimg' ? '<button class="link" data-toast="这张没有图可存">保存到相册</button>' : '<button class="link" data-busy data-busy-then=\'{"toast":"已保存到相册"}\'>保存到相册</button>';
      const take = state === 'print-guard' ? '<button class="btn primary" data-toast="先刮开 TA 留的那句">收下，出发</button>' : '<button class="btn primary" data-h="done" disabled data-rjact="takeIt">收下，出发</button>';
      return `<div class="§sg" style="overflow-y:auto">${slip ? `<div class="banner err" style="margin:8px 16px">${slip}</div>` : ''}${sgNav()}<div class="§printer"></div>
        <div class="§paperwrap"><div class="§paper" data-h="paper"><div class="between" style="align-items:flex-start"><div><div class="§slk">出发</div><b style="font-size:15px">芙城公园 · 老门柱</b><div class="§slk">21:12</div></div><div style="text-align:right"><div class="§slk">签号</div><div class="§slbig">NO. 0012</div></div></div><div class="§slhr"></div>
          <div class="row" style="gap:40px"><div><div class="§slk">留签人</div><b class="small">这一站的某个人</b></div><div><div class="§slk">留于</div><b class="small">12.09 18:40</b></div></div><div class="§slhr"></div>
          <img src="${RJ.covers[5]}" alt="" style="width:100%;height:150px;object-fit:cover;display:block"><div class="§slhr"></div><div class="§slk" style="margin-bottom:6px">留给你的一句</div>
          <div class="§poem"><span>雨天走后门，屋檐能躲雨</span><canvas data-h="scratch" aria-label="刮开 TA 留给你的那句"></canvas></div><div class="§slhr"></div><div class="§bars">${bars}</div></div></div>
        <div style="text-align:center;font-size:12px;color:var(--ink2);margin:10px 0" data-h="hint">刮开 TA 留给你的那句</div>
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
        const cv = root.querySelector('[data-h="scratch"]'), btn = root.querySelector('[data-h="done"]'), hint = root.querySelector('[data-h="hint"]');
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
  const TEAMS = [
    { id: 'tm1', name: '外滩夜行 · 三缺一', sub: '今晚 19:30 · 外滩源出发 · 3/4 人', at: RJ.geo.V[4][3], faces: 3 },
    { id: 'tm2', name: '苏州河胶片小队', sub: '周六 14:00 · 四行仓库 · 2/5 人', at: RJ.geo.V[2][2], faces: 2 },
  ];
  RJ.page({
    id: 'roam-nearby', title: '附近的局', route: '/subpackageRoam/nearby/index',
    states: ['normal', 'list', 'loading', 'empty', 'error', 'denied', 'no-permission', 'leader', 'leader-empty'],
    refs: {},
    nav: { title: '附近的局', clear: true, right: [{ icon: 'plus', label: '发起组队', on: { push: 'team-create' } }] },
    render: ({ state }) => {
      const extra = TEAMS.map((t) => `<g transform="translate(${t.at.join(',')})" data-rjact="sheet" data-name="team" data-arg="${t.id}" style="cursor:pointer"><circle r="22" fill="rgba(10,132,255,.25)"/><circle r="16" fill="#0A84FF" stroke="#fff" stroke-width="3"/><text y="5" text-anchor="middle" style="font:700 13px var(--sysd);fill:#fff">${t.faces}</text></g>`).join('');
      const bad = { error: ['附近信息获取失败', '重试'], denied: ['当前内容无法查看', ''] }[state];
      const leaderPanel = state === 'leader' || state === 'leader-empty' ? `<div class="small muted" style="margin-bottom:8px">我的队伍 · 外滩夜行 周五场</div><div class="small muted" style="margin-bottom:10px">申请加入(${state === 'leader-empty' ? 0 : 1})</div>${state === 'leader-empty' ? '<div class="small" style="text-align:center;padding:16px 0">暂无申请</div>' : `<div class="row" style="align-items:flex-start;gap:10px"><img src="${RJ.memoji[1]}" alt="" width="44" height="44" style="border-radius:50%;background:#fff"><div style="flex:1"><b>小北</b><div class="small">同场两个人，十九点半到外滩源</div></div></div><div class="row" style="gap:8px;margin-top:10px"><button class="btn secondary small" data-dialog='{"title":"拒绝这条申请？","msg":"拒绝后对方不能再申请加入这支队伍。此操作不可撤销。","ok":"拒绝申请","danger":true,"then":{"toast":"已拒绝申请"}}'>拒绝</button><button class="btn primary small" data-busy data-busy-then='{"toast":"已同意"}'>同意</button></div>`}` : '';
      const panel = state === 'loading' ? ui.skeleton('list') : state === 'empty' ? RJ.empty('附近暂无节点', '换个范围试试，或者自己发起一个局', '发起组队', { push: 'team-create' }, 'people') : bad ? (bad[1] ? RJ.err(bad[0], bad[1]) : RJ.empty(bad[0], '', '返回', { back: '' }, 'lock')) : leaderPanel ? leaderPanel :
        `${TEAMS.map((t) => `<div class="row card nrc-ncard" style="margin:0 0 10px;cursor:pointer" data-rjact="sheet" data-name="team" data-arg="${t.id}"><img src="${RJ.covers[t.id === 'tm1' ? 0 : 1]}" alt="" style="width:48px;height:48px;border-radius:12px;object-fit:cover"><div style="flex:1;min-width:0"><b>${esc(t.name)}</b><div class="tiny muted">${esc(t.sub)}</div></div><span class="chip blue">主题队伍</span></div>`).join('')}
        <div class="row card nrc-ncard" style="margin:0 0 10px;cursor:pointer" data-push="poi-detail" data-params='{"id":"p1"}'><span class="§hex">${I('pin', 16)}</span><div style="flex:1"><b>河畔咖啡</b><div class="tiny muted">地点玩法 · 拍下你到达这里的样子</div></div><span class="chip">地点玩法</span></div>
        <div class="row card nrc-ncard" style="margin:0;cursor:pointer" data-push="activity-detail" data-params='{"id":"a1"}'><span class="§hex gold">${I('ticket', 16)}</span><div style="flex:1"><b>外滩夜行</b><div class="tiny muted">只读活动 · 今晚 19:30</div></div>${I('chev', 14)}</div>`;
      return `<div class="§mapwrap">${RJ.map({ lit: RJ.litBy(['live']), pins: ['p1', 'p2', 'p6'], pinSheet: 'rjpoi', extra: state === 'normal' || state === 'list' ? extra : '', dot: state === 'no-permission' ? null : RJ.geo.V[3][2] })}</div>
        <div style="position:absolute;top:108px;left:0;right:0;z-index:21">${ui.chips(['全部', '主题队伍', '地点玩法'])}</div>
        ${state === 'no-permission' ? `<div style="position:absolute;left:0;right:0;top:156px;z-index:21"><div class="banner">${I('pin', 16)}开启定位后才能看到附近的局<button class="link" style="margin-left:auto" data-dialog='{"title":"允许城瘾使用你的位置？","ok":"允许","then":{"state":"normal"}}'>开启</button></div></div>` : ''}
        <div class="§side" style="top:160px"><button class="glass-btn" data-sheet="range" aria-label="范围">${I('compass', 20)}</button><button class="glass-btn" data-sheet="style" aria-label="地图样式">${I('map', 20)}</button><button class="glass-btn" data-push="my-teams" aria-label="我的队伍" style="position:relative">${I('people', 20)}<span class="badge" style="position:absolute;top:-4px;right:-4px;background:var(--link)">2</span></button></div>
        <div class="§dock" style="max-height:${state === 'list' || state === 'leader' || state === 'leader-empty' ? 62 : 40}%;overflow-y:auto"><div class="grab" style="margin-bottom:0;cursor:pointer" data-state="${state === 'list' ? 'normal' : 'list'}"></div><div class="tiny faint" style="text-align:center;margin-top:-6px">${state === 'list' ? '下滑收起' : '上滑展开'}</div>${panel}</div>`;
    },
    sheets: {
      team: () => { const t = TEAMS.find((x) => x.id === RJ.arg) || TEAMS[0]; return `<h4>${esc(t.name)}</h4><div class="pad gap12"><div class="row">${RJ.memoji.slice(0, t.faces).map((m, i) => `<img src="${m}" alt="" width="44" height="44" style="border-radius:50%;background:#fff;margin-left:${i ? -12 : 0}px;border:2px solid #000">`).join('')}<span class="small muted" style="margin-left:6px">${esc(t.sub)}</span></div><div class="card small muted">一起走外滩源一小圈，路上解三道谜题。新手友好。</div><div class="row"><button class="btn secondary" data-asheet='{"items":[{"t":"举报队伍","push":"report"},{"t":"复制地点名去搜笔记","toast":"已复制"}]}'>更多</button><button class="btn primary" data-sheet="apply">申请加入</button></div><button class="btn secondary" data-push="team-detail" data-params='{"id":"${t.id}"}'>查看队伍</button><button class="link" data-push="report">举报队伍</button></div>`; },
      apply: () => `<h4>申请加入这支队伍</h4><div class="field"><textarea maxlength="200" placeholder="想跟队长说一句（可选）：同场打算、几个人…" aria-label="想跟队长说一句（可选）：同场打算、几个人…"></textarea></div><div class="pad"><button class="btn primary" data-busy data-busy-then='{"toast":"已申请加入，等队长同意"}'>提交申请</button></div>`,
      leader: (ctx) => { const empty = ctx.state === 'leader-empty'; const n = empty ? 0 : 1; return `<h4>我的队伍 · 外滩夜行 周五场</h4><div class="pad"><div class="small muted" style="margin-bottom:10px">申请加入(${n})</div>${empty ? '<div class="small" style="text-align:center;padding:24px 0">暂无申请</div>' : `<div class="row" style="align-items:flex-start;gap:10px"><img src="${RJ.memoji[1]}" alt="" width="44" height="44" style="border-radius:50%;background:#fff"><div style="flex:1"><b>小北</b><div class="small">同场两个人，十九点半到外滩源</div></div><div class="row" style="gap:6px"><button class="btn secondary small" data-dialog='{"title":"拒绝这条申请？","msg":"拒绝后对方不能再申请加入这支队伍。此操作不可撤销。","ok":"拒绝申请","danger":true,"then":{"toast":"已拒绝申请"}}'>拒绝</button><button class="btn primary small" data-busy data-busy-then='{"toast":"已同意"}'>同意</button></div></div>`}</div>`; },
      range: () => `<h4>范围</h4><div class="group" data-pickgroup>${['1 km', '3 km', '5 km', '全城'].map((r, i) => `<div class="cell${i === 1 ? ' on' : ''}" data-rjact="pick" data-toast="范围：${r}"><div class="tx"><b>${r}</b></div><span class="§chk">${I('check', 18)}</span></div>`).join('')}</div><div class="pad" style="margin-top:12px"><button class="btn primary" data-close>完成</button></div>`,
      style: () => `<h4>地图样式</h4><div class="group" data-pickgroup>${['夜色', '标准', '卫星'].map((r, i) => `<div class="cell${i === 0 ? ' on' : ''}" data-rjact="pick" data-toast="地图样式：${r}"><div class="tx"><b>${r}</b></div><span class="§chk">${I('check', 18)}</span></div>`).join('')}</div><div class="pad" style="margin-top:12px"><button class="btn primary" data-close>完成</button></div>`,
    },
    bind: (root, ctx) => { if (ctx.state === 'leader' || ctx.state === 'leader-empty') setTimeout(() => { if (RJ.alive(root)) P.openSheet('leader'); }, 400); },
  });
})(window.Proto);
