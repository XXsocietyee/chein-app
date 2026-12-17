/* gameplay · 城市迷雾 (City Fog = Mist v2, app only). Ported from chengyin design/mist-monopoly-prototypes mist/: fog
   covers the map; walking clears a 20 m band along your path (drag on the map to walk), districts rise through
   初见 10 · 熟客 35 · 点亮 60 · 通透 90 %, finds wait in the fog, three daily riddles, pocket flip cards, settlement.
   Owner rule kept: no sparks/confetti/shake — an object spring and one light haptic. */
(function (P) {
  'use strict';
  const GP = P.gp; const ui = P.ui; const esc = P.esc; const I = P.icon;
  const DIST = [['湖南路', 0, 0.36], ['武康路', 0.36, 0.68], ['安福路', 0.68, 1]];
  const TIERS = [[90, '通透'], [60, '点亮'], [35, '熟客'], [10, '初见'], [0, '未到']];
  const FINDS = [['店猫', '#FF9F0A', '趴在收银台上，看了你一眼，又睡了。', '它认得常来的人。你还不算。', 0.3, 0.3], ['门牌', '#0A84FF', '蓝底白字，边角的漆掉了一块。', '这个号码在这条街上住了几十年。', 0.62, 0.5], ['梧桐叶', '#30D158', '巴掌大，叶柄还是绿的。', '这条街的树是一九二几年种下的。', 0.4, 0.62], ['邮筒', '#2E9E5B', '投信口还开着，下午四点取信。', '很久没人往里投东西了。', 0.7, 0.24], ['老窗', '#AC8E68', '木框，铁插销，窗台上一盆葱。', '傍晚这扇窗会亮灯。', 0.25, 0.8]];
  const RIDDLES = [['一', '有条路，名字里藏着一个省。把它从头走到尾。', '就在你脚下这一片。地图上找找「湖」字。', '湖南。一个省。就这么简单。'], ['二', '绕着藏书最多的那栋楼走一整圈。', '圈要闭合：绕回到你走过的路上，圈住的雾会一下子散开。', '一整圈。书都在里面。'], ['三', '找一条没有出口的弄堂，走到底。', '地图上细细的虚线，往往走不通。', '走到底了。回头吧，没别的路。']];
  const F = { pts: [], got: [], solved: [], pct: 1.7, dist: [8, 3, 0], loops: 0, streets: 0, fog: true, pocketI: 0, tier: {} };
  const tierOf = (p) => TIERS.find((t) => p >= t[0])[1];
  const sticker = (f, size) => `<svg width="${size}" height="${size}" viewBox="0 0 48 48" aria-hidden="true"><circle cx="24" cy="24" r="23" fill="#F5F5F7"/><circle cx="24" cy="24" r="18" fill="${f[1]}"/><path d="M15 26c3-6 15-6 18 0M18 20h.01M30 20h.01" stroke="#fff" stroke-width="3" stroke-linecap="round" fill="none"/></svg>`;

  const stats = () => `<div class="gameplay-card" style="background:#fff;color:#111;border-radius:28px;padding:14px 16px"><div class="between"><b style="font-size:13px">${F.solved.length >= 3 ? '三个谜都解开了' : `还有 ${3 - F.solved.length} 个谜`}</b><span class="gameplay-pill" style="background:#111;color:#fff;height:24px" data-state="riddles" role="button">${I('gp-cat', 12)} ${F.solved.length}/3</span></div><div class="between" style="margin-top:8px;text-align:center"><div class="gameplay-stat"><b class="gameplay-fog-pct">${F.pct.toFixed(1)}%</b><span style="color:#6A7282">全城的街</span></div><div class="gameplay-stat" style="background:#F2F2F4;border-radius:12px;padding:4px 14px;cursor:pointer" data-state="pocket" role="button"><b class="gameplay-fog-pocket">${F.got.length}</b><span style="color:#6A7282">口袋 · 点开看</span></div><div class="gameplay-stat"><b>${F.loops}</b><span style="color:#6A7282">圈住的街块</span></div></div></div>`;
  const normalHud = () => `<div style="border-radius:22px;padding:14px 16px;background:rgba(18,18,22,.62);backdrop-filter:blur(20px) saturate(160%);-webkit-backdrop-filter:blur(20px) saturate(160%);border:.5px solid rgba(255,255,255,.16);color:#fff">
    <div class="between" style="align-items:flex-end"><div><div class="gameplay-k" style="opacity:.75">漫游护照 · 上海</div><div style="font:800 44px/1 var(--cond)" aria-label="全城点亮 ${F.pct.toFixed(1)}%">${F.pct.toFixed(1)}<span style="font-size:20px">%</span></div></div>
    <button class="btn secondary small" style="height:44px" data-state="ledger">片区与图鉴</button></div>
    <div style="font-size:13px;opacity:.8;margin-top:6px">走过的街 · ${F.streets} 条走完 · 圈住 ${F.loops} 块 · 今天的信 ${RIDDLES.length - F.solved.length} 个谜</div></div>`;
  const controls = (paused) => `<div class="row" style="justify-content:space-around;margin-top:12px"><button class="glass-btn" style="width:56px;height:56px" data-sheet="more" aria-label="更多">${I('ellipsis', 20)}</button><button class="glass-btn" style="width:66px;height:66px;background:#FF9F0A;color:#000" data-state="${paused ? 'walking' : 'paused'}" aria-label="${paused ? '继续' : '暂停'}">${I(paused ? 'play' : 'clock', 24)}</button><button class="glass-btn" style="width:56px;height:56px;background:#fff;color:#000" data-state="place" aria-label="打卡">${I('camera', 20)}</button></div>`;

  function walkScreen(state) {
    const slam = state === 'street-done' ? ['路牌', '湖南路 · 走完了', '路牌进了口袋'] : state === 'loop' ? ['门牌', '圈住了一块', '里面有 2 样东西露出来了'] : null;
    const d0 = F.dist.findIndex((v) => v === Math.max(...F.dist));
    return `<div class="gameplay-full" style="background:#0e1218"><div style="position:absolute;inset:0;background:url(assets/gameplay/map-9914601-dark.jpg) center/cover"></div>${FINDS.map((f, i) => `<div style="position:absolute;left:${f[4] * 100}%;top:${f[5] * 100}%;transform:translate(-50%,-50%);z-index:1;opacity:${F.got.includes(i) ? 0 : 1}" data-find="${i}">${sticker(f, 34)}</div>`).join('')}<canvas class="gameplay-fog" aria-label="迷雾地图，在地图上拖动来行走"${state === 'fog-off' || !F.fog ? ' style="display:none"' : ''}></canvas>
      <div style="position:absolute;left:50%;top:40%;z-index:3;transform:translate(-50%,-50%);pointer-events:none" class="gameplay-fog-me"><svg width="40" height="40" viewBox="-20 -20 40 40"><circle class="gameplay-pulse" r="9" fill="rgba(10,132,255,.35)"/><circle r="8" fill="#0A84FF" stroke="#fff" stroke-width="3"/></svg></div>
      <button type="button" class="glass-btn" data-gp="fog-toggle" aria-pressed="${state === 'fog-off' || !F.fog ? 'false' : 'true'}" aria-label="${state === 'fog-off' || !F.fog ? '打开迷雾' : '关闭迷雾'}" style="position:absolute;top:210px;right:16px;z-index:8;width:52px;height:52px;font:700 15px var(--sys)">雾</button></div>
      <div style="position:absolute;top:${state === 'normal' ? 100 : 108}px;left:12px;right:12px;z-index:4">${state === 'normal' ? normalHud() : state === 'walking' && !F.pts.length ? `<div class="gameplay-card row gameplay-rise" style="background:#fff;color:#111;border-radius:22px;padding:10px 12px">${I('gp-cat', 22)}<div><b style="font-size:13px">信上三个谜，随便先解哪个。</b><div style="font-size:12px;color:#6A7282">雾不会跑。在地图上拖动来走路。</div></div></div>` : `<div class="gameplay-card" style="background:rgba(255,255,255,.92);color:#111;border-radius:22px;padding:10px 14px"><div class="between"><b>${DIST[d0][0]} · ${tierOf(F.dist[d0])}</b><span class="gameplay-sub" style="color:#6A7282">${F.dist[d0]}%</span></div><div class="gameplay-progress" style="background:rgba(0,0,0,.1);margin-top:6px"><i style="background:${F.dist[d0] >= 60 ? '#30D158' : '#111'};width:${Math.min(100, (F.dist[d0] / 60) * 100)}%"></i></div></div>`}${state === 'paused' ? `<div class="banner" style="margin-top:8px">${I('clock', 16)}已暂停 · 雾不会跑</div>` : ''}${state === 'fog-off' ? `<div class="banner" style="margin-top:8px">${I('gp-fog', 16)}迷雾已关闭 · 足迹照常记录</div>` : ''}</div>
      <div style="position:absolute;left:12px;right:12px;bottom:26px;z-index:4">${state === 'normal' ? `<button class="btn primary" style="height:56px;font-size:17px" data-state="walking" aria-label="出发，开始漫游">${I('play', 18)}出发</button>` : stats() + controls(state === 'paused')}</div>
      ${slam ? `<div class="gameplay-slam" style="z-index:30"><div>${sticker(FINDS[1], 130)}<div style="font:800 24px var(--sysd);margin-top:12px;text-shadow:0 2px 12px #000">${slam[1]}</div><div style="opacity:.85;text-shadow:0 2px 12px #000">${slam[2]}</div></div></div>` : ''}`;
  }

  function overlay(state) {
    const close = `<button class="gameplay-sheetx" data-state="walking" aria-label="关闭">${I('xmark', 14)}</button>`;
    if (state === 'riddles') return `<div class="gameplay-card gameplay-rise" style="position:absolute;left:10px;right:10px;bottom:20px;z-index:20;background:#1C1C1E;border-radius:28px">${close}<div class="gameplay-h2">今天的信</div><p class="gameplay-sub">三个谜，先解哪个都行。想不出来，可以要一个提示。</p>${RIDDLES.map((r, i) => `<div style="background:#2C2C2E;border-radius:16px;padding:12px;margin-bottom:8px" class="row"><span class="gameplay-pill" style="background:${F.solved.includes(i) ? '#30D158' : 'rgba(255,255,255,.14)'};color:${F.solved.includes(i) ? '#000' : '#fff'};width:30px;padding:0;justify-content:center">${F.solved.includes(i) ? '✓' : r[0]}</span><div style="flex:1"><div style="font-size:13px">${r[1]}</div><div class="gameplay-fog-h${i}"></div>${F.solved.includes(i) ? `<div class="gameplay-sub" style="color:#5BE584">解开了 · ${['湖南路', '上海图书馆', '永嘉路 291 弄'][i]}</div>` : ''}</div>${F.solved.includes(i) ? '' : `<div style="display:flex;flex-direction:column;gap:4px"><button class="btn secondary small" data-gp="fog-hint" data-i="${i}">提示</button><button class="btn secondary small" data-gp="fog-solve" data-i="${i}">找到了</button></div>`}</div>`).join('')}</div>`;
    if (state === 'pocket') {
      if (!F.got.length) return `<div class="gameplay-card gameplay-rise" style="position:absolute;left:30px;right:30px;top:30%;z-index:20;background:#1C1C1E;text-align:center;border-radius:34px">${close}${I('gp-cat', 40)}<div class="gameplay-h2">口袋是空的。</div><p class="gameplay-sub">朝有光的地方走。</p></div>`;
      const f = FINDS[F.got[F.pocketI % F.got.length]];
      return `<div style="position:absolute;inset:0;z-index:19;background:rgba(0,0,0,.55)"></div><div style="position:absolute;left:50%;top:50%;transform:translate(-50%,-55%);width:270px;z-index:20" class="gameplay-rise"><div class="gameplay-flip" data-gp="fog-flip" style="height:340px;cursor:pointer"><div class="in" style="height:100%"><div class="face" style="height:100%;background:#1C1C1E;border-radius:34px;display:grid;place-items:center;text-align:center"><div><div class="gameplay-sub">${(F.pocketI % F.got.length) + 1} / ${F.got.length}</div>${sticker(f, 150)}<b style="display:block;font-size:20px;margin-top:8px">${f[0]}</b><div class="gameplay-sub">轻点翻面</div></div></div><div class="back" style="height:100%;background:#1C1C1E;border-radius:34px;padding:26px;display:flex;flex-direction:column;justify-content:center"><b style="font-size:20px">${f[0]}</b><p>${f[2]}</p><p class="gameplay-sub">${f[3]}</p><div class="gameplay-sub" style="margin-top:auto">湖南路 · 收进图鉴</div></div></div></div><button class="btn primary" style="margin-top:14px" data-gp="fog-next">${(F.pocketI % F.got.length) + 1 < F.got.length ? '下一样' : '都收好'}</button></div>`;
    }
    if (state === 'place') return `<div class="gameplay-card gameplay-rise" style="position:absolute;left:20px;right:20px;top:24%;z-index:20;background:#1C1C1E;border-radius:28px;padding:0;overflow:hidden">${close.replace('gameplay-sheetx"', 'gameplay-sheetx" style="z-index:2"')}<div style="height:170px;background:url(assets/gameplay/cover-9913601.jpg) center/cover;position:relative"><span class="gameplay-pill" style="position:absolute;left:12px;top:12px;background:#5E5CE6">● 地标</span></div><div style="padding:16px"><b style="font-size:20px">上海图书馆</b><div class="gameplay-sub">淮海中路 · 47 米</div><button class="btn primary" style="margin-top:14px" data-gp="fog-checkin">拍照打卡</button></div></div>`;
    return '';
  }

  P.page({
    id: 'city-fog', title: '城市迷雾', area: '玩法', route: null,
    states: ['normal', 'ledger', 'walking', 'street-done', 'loop', 'riddles', 'pocket', 'place', 'paused', 'settle', 'fog-off', 'no-location', 'loading'],
    nav: false,
    sheets: {
      more: () => `<h4>更多</h4>${ui.group([{ icon: 'gp-fog', title: '迷雾', sub: F.fog ? '迷雾，已开启' : '迷雾，已关闭 · 足迹照常记录', on: { gp: 'fog-toggle' } }, { icon: 'person', title: '隐藏我', sub: '附近的人看不到你在走', toggle: false }, { icon: 'book', title: '图鉴', sub: `${F.got.length} 样 · 3 条街`, on: { state: 'pocket' } }, { icon: 'people', title: '附近正在走的人', sub: '这片街区有 3 个人在点亮', on: { sheet: 'runners' } }])}<div class="pad" style="margin-top:12px"><button class="btn danger" data-dialog='${esc(JSON.stringify({ title: '结束本次漫游？', msg: '会先确认你点亮的区域，再显示本次结果。', ok: '结束漫游', danger: true, then: { state: 'settle' } }))}'>结束漫游</button></div><div style="height:24px"></div>`,
      runners: () => `<h4>附近正在走的人</h4><div class="pad">${[['林野', '12 分钟', '武康路'], ['阿青', '30 分钟', '安福路'], ['Mika', '5 分钟', '湖南路']].map(([n, t, d]) => `<div class="gameplay-kv"><b>${n}</b><span>正在附近漫游 · ${t} · ${d}</span></div>`).join('')}<div style="height:24px"></div></div>`,
    },
    render: ({ state }) => {
      if (state === 'loading') return `<div class="pad gap12" style="padding-top:110px"><div class="sk" style="height:90px"></div><div class="sk" style="height:140px"></div><div class="sk" style="height:180px"></div></div>`;
      if (state === 'no-location') return `<div style="padding-top:120px">${ui.empty({ icon: 'pin', title: '定位已关闭', detail: '在设置里打开定位，才能点亮你走过的地方。你仍然可以浏览自己选的地点。', action: { label: '打开设置', on: { dialog: { title: '点亮你走过的地方', msg: '仅在使用 App 时 · 不会在后台定位 · 随时可在设置里关闭', ok: '继续', cancel: '以后再说', then: { state: 'normal' } } } } })}</div><button class="glass-btn" style="position:absolute;left:16px;top:60px" data-back aria-label="返回">${I('back', 21)}</button>`;
      if (state === 'normal') return walkScreen('normal') + `<button class="glass-btn" style="position:absolute;left:16px;top:52px;z-index:6" data-back aria-label="返回">${I('back', 21)}</button>`;
      if (state === 'ledger') return `<div style="background:#000;min-height:100%;padding:60px 16px 40px"><button class="glass-btn" data-back aria-label="返回">${I('back', 21)}</button><div class="gameplay-k" style="margin-top:14px">漫游护照</div><div style="font:800 64px/1 var(--cond)">${F.pct.toFixed(1)}<span style="font-size:28px">%</span></div><div class="gameplay-sub">上海 · 走过的街 · ${F.streets} 条走完 · 圈住 ${F.loops} 块</div>
        <div style="margin:18px 0">${DIST.map((d, i) => `<div class="row" style="margin-bottom:8px"><b style="flex:0 0 40%;font-size:13px;line-height:1.25">${d[0]}</b><div class="gameplay-progress" style="flex:1"><i style="width:${Math.min(100, (F.dist[i] / 60) * 100)}%;background:${F.dist[i] >= 60 ? '#30D158' : '#fff'}"></i></div><span class="gameplay-sub" style="width:30px;text-align:right">${tierOf(F.dist[i])}</span></div>`).join('')}</div>
        <div class="gameplay-card"><div class="row">${I('gp-cat', 26)}<div><b>今天的信</b><div class="gameplay-sub">三个谜，解哪个都行</div></div></div>${RIDDLES.map((r, i) => `<div class="row" style="background:#2C2C2E;border-radius:12px;padding:10px;margin-top:8px;font-size:13px"><span class="gameplay-pill" style="width:26px;height:26px;padding:0;justify-content:center;${F.solved.includes(i) ? 'background:#30D158;color:#000' : ''}">${F.solved.includes(i) ? '✓' : r[0]}</span>${r[1]}</div>`).join('')}</div>
        <div class="row" style="justify-content:space-between;margin-top:40px"><button class="glass-btn" style="width:64px;height:56px;border-radius:16px;font-size:12px;flex-direction:column" data-state="pocket">${I('book', 18)}图鉴</button><button class="gameplay-tap" style="width:96px;height:96px;border-radius:50%;border:0;background:#30D158;color:#000;font:800 20px var(--sysd);box-shadow:0 0 0 10px rgba(48,209,88,.2)" data-state="walking">出发</button><button class="glass-btn" style="width:64px;height:56px;border-radius:16px;font-size:12px;flex-direction:column" data-sheet="more">${I('person', 18)}足迹</button></div></div>`;
      if (state === 'settle') return `<div style="background:#000;min-height:100%;padding:0 0 30px"><div style="height:300px;position:relative;background:#0b0c10">${GP.map({ bg: '#0b0c10', pins: [{ x: 20, y: 25 }, { x: 50, y: 60 }, { x: 70, y: 40 }, { x: 40, y: 30 }], done: 3, color: '#fff' })}</div><div class="pad"><div class="gameplay-k" style="margin-top:12px">湖南路 · 自由漫游</div><div class="between" style="margin:12px 0">${GP.stat(`<span class="gameplay-cu" data-to="${F.streets || 1}">0</span>`, '走完的街')}${GP.stat(`<span class="gameplay-cu" data-to="${F.pct}" data-dec="1">0</span>%`, '全城的街')}${GP.stat(`<span class="gameplay-cu" data-to="${F.loops}">0</span>`, '圈住的街块')}</div><div class="gameplay-card" style="font-size:13px">${I('gp-cat', 14)} ${F.solved.length ? `解开了 ${F.solved.length} 个谜 · 湖南路` : '信上的谜还没解开，留到明天'}</div><div class="row" style="margin:12px 0;gap:6px">${F.got.length ? F.got.map((i) => sticker(FINDS[i], 40)).join('') : '<span class="gameplay-sub">这次没捡到东西。雾散了也算数。</span>'}</div><div class="gameplay-card row" style="align-items:flex-start;font-size:13px;line-height:1.6">${I('gp-cat', 22)}<span>从家门口走到湖南路。把湖南路从头走到了尾，绕了 ${F.loops} 个圈，碰到 1 只猫，都没理你。这些路，你以后会认得。</span></div></div><div class="cta"><button class="btn primary" data-gp="fog-home">回到护照</button><button class="btn secondary" style="flex:0 0 70px" data-sheet="share" aria-label="分享">${I('share', 18)}</button></div></div>`;
      return walkScreen(state) + overlay(state);
    },
    bind: (root, { state }) => {
      root.querySelectorAll('.gameplay-cu').forEach((e, i) => setTimeout(() => GP.countUp(e, +e.dataset.to, 500 + i * 200, +e.dataset.dec || 0), 200));
      const cv = root.querySelector('canvas.gameplay-fog'); if (!cv || cv.style.display === 'none') return;
      const W = root.clientWidth || 402, H = root.clientHeight || 874; const dpr = 1; cv.width = W * dpr; cv.height = H * dpr;
      const ctx = cv.getContext('2d');
      const paint = () => {
        ctx.globalCompositeOperation = 'source-over'; ctx.clearRect(0, 0, W, H); ctx.fillStyle = 'rgba(7,7,10,.84)'; ctx.fillRect(0, 0, W, H);
        [[0.2, 0.2, 140], [0.7, 0.35, 170], [0.4, 0.7, 160], [0.85, 0.8, 120]].forEach(([x, y, r]) => { const g = ctx.createRadialGradient(x * W, y * H, 0, x * W, y * H, r); g.addColorStop(0, 'rgba(58,60,74,.55)'); g.addColorStop(1, 'rgba(30,32,42,0)'); ctx.fillStyle = g; ctx.fillRect(0, 0, W, H); });
        ctx.globalCompositeOperation = 'destination-out';
        F.pts.forEach(([x, y]) => { const g = ctx.createRadialGradient(x * W, y * H, 6, x * W, y * H, 34); g.addColorStop(0, 'rgba(0,0,0,1)'); g.addColorStop(1, 'rgba(0,0,0,0)'); ctx.fillStyle = g; ctx.beginPath(); ctx.arc(x * W, y * H, 34, 0, 7); ctx.fill(); });
        ctx.globalCompositeOperation = 'source-over'; ctx.fillStyle = 'rgba(94,92,230,.55)'; F.pts.forEach(([x, y], i) => { if (i % 3 === 0) { ctx.beginPath(); ctx.arc(x * W, y * H, 2, 0, 7); ctx.fill(); } });
        [[0.62, 0.5], [0.7, 0.24]].forEach(([x, y]) => { const g = ctx.createRadialGradient(x * W, y * H, 0, x * W, y * H, 40); g.addColorStop(0, 'rgba(255,214,10,.35)'); g.addColorStop(1, 'rgba(255,214,10,0)'); ctx.fillStyle = g; ctx.fillRect(x * W - 40, y * H - 40, 80, 80); });
      };
      paint();
      if (!['normal', 'walking', 'paused', 'fog-off', 'street-done', 'loop'].includes(state)) return;
      let down = false; let last = null; const me = root.querySelector('.gameplay-fog-me');
      const pctEl = root.querySelector('.gameplay-fog-pct'); const pocketEl = root.querySelector('.gameplay-fog-pocket');
      const step = (e) => {
        if (state === 'paused') return P.toast('已暂停 · 点继续再走');
        const r = cv.getBoundingClientRect(); const x = (e.clientX - r.left) / r.width, y = (e.clientY - r.top) / r.height;
        if (last && Math.hypot(x - last[0], (y - last[1]) * 2) < 0.012) return; last = [x, y];
        F.pts.push([x, y]); me.style.left = x * 100 + '%'; me.style.top = y * 100 + '%';
        F.pct = Math.min(99, F.pct + 0.06); if (pctEl) pctEl.textContent = F.pct.toFixed(1) + '%';
        const di = DIST.findIndex((d) => y >= d[1] && y < d[2]); if (di >= 0) { const before = tierOf(F.dist[di]); F.dist[di] = Math.min(100, F.dist[di] + 1); const after = tierOf(F.dist[di]); if (after !== before) P.toast(`${DIST[di][0]} · ${after}${after === '点亮' ? ' · 这片算是点亮了。' : ''}`); }
        FINDS.forEach((f, i) => { if (!F.got.includes(i) && Math.hypot(x - f[4], (y - f[5]) * 2) < 0.07) { F.got.push(i); const el = root.querySelector(`[data-find="${i}"]`); if (el) el.animate([{ transform: 'translate(-50%,-50%) scale(1)', opacity: 1 }, { transform: 'translate(-50%,-120%) scale(1.4)', opacity: 1, offset: 0.3 }, { transform: 'translate(30%,600%) scale(.3)', opacity: 0 }], { duration: GP.reduced() ? 1 : 820, fill: 'forwards' }); if (pocketEl) pocketEl.textContent = F.got.length; GP.haptic(); P.toast('捡到东西了。不急着看。停下来再说。'); } });
        if (F.pts.length > 12 && !F.loopShown) { const a = F.pts[0], b = F.pts[F.pts.length - 1]; if (Math.hypot(a[0] - b[0], (a[1] - b[1]) * 2) < 0.05) { F.loopShown = true; F.loops += 1; P.nav.setState('loop'); } }
        if (F.pts.length === 40 && !F.streetShown) { F.streetShown = true; F.streets += 1; P.nav.setState('street-done'); }
        paint();
      };
      cv.addEventListener('pointerdown', (e) => { down = true; cv.setPointerCapture && cv.setPointerCapture(e.pointerId); step(e); });
      cv.addEventListener('pointermove', (e) => { if (down) step(e); });
      cv.addEventListener('pointerup', () => { down = false; });
    },
  });
  GP.on('fog-toggle', (el) => {
    const frame = el && el.closest && el.closest('.screen') && el.closest('.screen').querySelector('iframe.gm-frame');
    if (frame && frame.contentWindow) {
      const on = el.getAttribute('aria-pressed') !== 'true';
      el.setAttribute('aria-pressed', on ? 'true' : 'false');
      el.setAttribute('aria-label', on ? '关闭迷雾' : '打开迷雾');
      frame.contentWindow.postMessage({ type: 'chein-fog', on: on }, '*');
      P.toast(on ? '迷雾，已开启' : '迷雾，已关闭');
      return;
    }
    F.fog = !F.fog; P.closeOverlays(); P.nav.setState(F.fog ? 'walking' : 'fog-off'); P.toast(F.fog ? '迷雾，已开启' : '迷雾，已关闭');
  });
  GP.on('fog-hint', (el) => { const i = +el.dataset.i; const box = document.querySelector('.gameplay-fog-h' + i); if (box) box.innerHTML = `<div class="gameplay-hint" style="margin:6px 0 0">${I('gp-bulb', 12)} ${esc(RIDDLES[i][2])}</div>`; });
  GP.on('fog-solve', (el) => { const i = +el.dataset.i; if (!F.solved.includes(i)) F.solved.push(i); GP.haptic(); P.toast('答对了。信上划掉一条。'); P.nav.setState('riddles'); });
  GP.on('fog-flip', (el) => el.classList.toggle('on'));
  GP.on('fog-next', () => { F.pocketI += 1; if (F.pocketI % F.got.length === 0) { F.pocketI = 0; P.nav.setState('walking'); } else P.nav.setState('pocket'); });
  GP.on('fog-checkin', (el) => { el.classList.add('busy'); setTimeout(() => { P.toast('已打卡 · 盖了一枚片区邮票'); P.nav.setState('walking'); }, 800); });
  GP.on('fog-home', () => P.nav.setState('normal'));
  /* the slams clear themselves after 2.6 s */
  document.addEventListener('animationend', (e) => { if (e.target.parentNode && e.target.parentNode.classList && e.target.parentNode.classList.contains('gameplay-slam')) { const top = GP.top(); if (top && top.dataset.page === 'city-fog') P.nav.setState('walking'); } });
})(window.Proto);
