/* Lane roam-journey · /subpackageP3: 收集册 (勋章墙 / 集邮册 / 藏品册), 集邮相机, 3D 徽章预览. Growth center belongs to lane member. */
(function (P) {
  'use strict';
  const RJ = P.rj, I = P.icon, esc = P.esc, ui = P.ui, X = RJ.X;
  const AREA = '收集册';
  const MONO = ['#C2554B', '#3F7D5C', '#4E6BB0', '#B08A2E'];
  /* Captured wall (subpackageP3-badge-wall__normal / __sheet). Ring is 9 of 18.
     Only the two named enamel pins are readable. The next row is the same etching twice;
     its names sit under the home indicator, so they are not invented. The other 14 are off-screen. */
  const WALL = [
    { name: '开始在场', meta: '2026-09-28', rar: '探索', col: '#34C759', desc: '我不是路过,我开始在场。', cond: '完成你的第一个有效节点', pin: 'assets/xcx/badge-arrival.png' },
    { name: '完成一程', meta: '2026-12-18', pin: 'assets/xcx/badge-route.png' },
    { pin: 'assets/xcx/badge-etch.jpg', quiet: 1 },
    { pin: 'assets/xcx/badge-etch.jpg', quiet: 1 },
  ];
  const xcxArt = (title) => `<div class="xcx-art"><div class="fig"><i></i><img src="assets/xcx/empty_state_figure.svg" alt=""></div><b>${esc(title)}</b></div>`;
  const artBtn = (title, label, on) => `${xcxArt(title)}<div style="display:flex;justify-content:center;margin-top:14px"><button class="btn primary"${ui.attrs(on)}>${esc(label)}</button></div>`;
  const plainFill = (title, label, on) => `<div class="bw-fill"><b>${esc(title)}</b>${label ? `<button class="btn primary"${ui.attrs(on)}>${esc(label)}</button>` : ''}</div>`;
  if (!document.getElementById('bw-xcx-css')) {
    const st = document.createElement('style'); st.id = 'bw-xcx-css';
    st.textContent = '.bw-fill{min-height:62vh;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:16px;text-align:center;padding:24px}.bw-fill b{font:600 17px var(--sys)}.bw-sec{margin:10px 20px 4px;font:650 12px var(--sys);letter-spacing:.08em;color:var(--ink3)}.bw-grid{display:grid;grid-template-columns:1fr 1fr;gap:4px 8px;padding:0 8px 28px}.bw-cell{display:flex;flex-direction:column;align-items:center;padding:8px 8px 14px}.bw-card{width:100%;aspect-ratio:1;border-radius:15px;background:rgba(120,160,255,.16);display:grid;place-items:center;border:0;padding:14%;color:inherit}.bw-card img{width:100%;height:100%;object-fit:contain}.bw-card.quiet{background:rgba(255,255,255,.06);padding:8%}.bw-card.tilt{transform:rotate(-1.5deg)}.bw-card.tilt2{transform:rotate(1.5deg)}.bw-cell>b{margin-top:10px;font:600 16px "Songti SC","Songti SC",serif;text-align:center}.bw-cell>span{margin-top:2px;font-size:12px;color:var(--ink3)}.§ring{width:90px;height:90px}.§ring b{font:600 28px/1 "Songti SC","Songti SC",serif}.§ring i.on{background:#E2412E;transform:scale(1.15)}.bw-pin{width:148px;height:148px;object-fit:contain;display:block;margin:4px auto 8px}.bw-rar{display:inline-flex;margin:4px 20px 0;padding:2px 8px;border:1px solid currentColor;border-radius:100px;font-size:12px;background:none}.bw-desc{margin:12px 20px 0;font-size:16px;text-align:left}.bw-meta{margin:14px 16px 0;border-radius:14px;background:#2C2C2E;padding:0 14px}.bw-sm{display:flex;justify-content:space-between;align-items:center;min-height:52px;gap:12px;font-size:16px}.bw-sm+.bw-sm{border-top:.5px solid rgba(255,255,255,.1)}.bw-sm.wide{flex-direction:column;align-items:flex-start;justify-content:center;padding:12px 0;gap:4px}.bw-sm p{margin:0;color:var(--ink2)}.bw-sm b{font-weight:400;color:var(--ink2)}';
    document.head.appendChild(st);
  }

  /* ======================= p3-badge-wall ======================= */
  RJ.page({
    id: 'p3-badge-wall', title: '勋章', area: AREA, route: '/subpackageP3/pages/badge-wall/index/index',
    states: ['normal', 'loading', 'empty', 'error', 'partial', 'signed-out'],
    refs: { normal: 'xcx/subpackageP3-badge-wall__normal', empty: 'xcx/subpackageP3-badge-wall__empty__sim', error: 'xcx/subpackageP3-badge-wall__error__sim', sheet: 'xcx/subpackageP3-badge-wall__sheet' },
    nav: { title: '', clear: true },
    render: ({ state }) => {
      const head = RJ.albumHead('medal');
      const retry = { busy: '', 'busy-then': { state: state === 'partial' ? 'partial' : 'error' } };
      if (state === 'loading') return `<div class="pad small muted">正在加载勋章</div>` + ui.skeleton('list');
      if (state === 'signed-out') return artBtn('登录后查看我的勋章', '登录', { push: 'login' });
      if (state === 'error') return head + artBtn('勋章数据没有到达', '重试', retry);
      if (state === 'partial') return head + artBtn('部分勋章数据未到达，当前结果不完整', '重试', retry);
      if (state === 'empty') return plainFill('还没有点亮勋章', '去探索', { push: 'home' });
      const dots = Array.from({ length: 24 }, (_, i) => { const a = (i / 24) * Math.PI * 2 - Math.PI / 2; return `<i style="left:${50 + 46 * Math.cos(a)}%;top:${50 + 46 * Math.sin(a)}%;transition-delay:${i * 40}ms"></i>`; }).join('');
      const cards = WALL.map((b, i) => `<div class="bw-cell">${b.quiet ? `<div class="bw-card quiet ${i % 2 ? 'tilt2' : 'tilt'}"><img src="${b.pin}" alt=""></div>` : `<button class="bw-card ${i % 2 ? 'tilt2' : 'tilt'}" data-rjact="sheet" data-name="badge" data-arg="${i}" aria-label="${esc(b.name)}"><img src="${b.pin}" alt=""></button><b>${esc(b.name)}</b><span>${esc(b.meta)}</span>`}</div>`).join('');
      return `${head}<div class="§ring" data-lit="12">${dots}<div><b>9</b><span>${P.lang() === 'en' ? 'of 18' : '共 18'}</span></div></div><div class="bw-sec">已点亮</div><div class="bw-grid">${cards}</div>`;
    },
    sheets: {
      badge: () => {
        const b = WALL[+RJ.arg] || WALL[0];
        if (b.quiet) return '';
        return `<div class="between pad" style="margin-bottom:6px"><b style="font:700 20px var(--sysd)">${esc(b.name)}</b><button class="glass-btn" data-close aria-label="关闭">${I('xmark', 16)}</button></div>
          <img class="bw-pin" src="${b.pin}" alt="">
          ${b.rar ? `<span class="bw-rar" style="color:${b.col}">${esc(b.rar)}</span>` : ''}
          ${b.desc ? `<p class="bw-desc">${esc(b.desc)}</p>` : ''}
          <div class="bw-meta"><div class="bw-sm"><span>获得时间</span><b>${esc(b.meta || '—')}</b></div>${b.cond ? `<div class="bw-sm wide"><span>获得条件</span><p>${esc(b.cond)}</p></div>` : ''}</div>
          <div class="pad" style="margin-top:16px"><button class="btn primary" data-push="p3-badge-3d" data-params='{"i":${+RJ.arg},"wall":1}'>查看 3D 徽章 ${I('chev', 14)}</button></div>`;
      },
    },
    bind: (root) => { const r = RJ.q(root, '.§ring'); if (!r) return; const n = +r.dataset.lit; setTimeout(() => r.querySelectorAll('i').forEach((d, i) => d.classList.toggle('on', i < n)), 200); },
  });

  /* ======================= p3-badge-3d ======================= */
  RJ.page({
    id: 'p3-badge-3d', title: '徽章', area: AREA, route: '/subpackageP3/pages/badge-3d/index',
    states: ['normal', 'loading', 'fallback', 'reduced', 'missing-param'],
    refs: {},
    nav: { title: '徽章' },
    render: ({ state, params }) => {
      if (state === 'missing-param') return RJ.empty('这个徽章打不开', '', '返回', { back: '' }, 'medal');
      const b = (params.wall ? WALL[+params.i] : null) || RJ.badges[+(params.i || 0)] || RJ.badges[0];
      const face = b.pin ? `<img src="${b.pin}" alt="" style="width:78%;height:78%;object-fit:contain">` : esc(b.glyph);
      const stage = state === 'loading' ? `<div class="§stage3d"><div class="sk" style="width:200px;height:200px;border-radius:50%"></div></div>` : state === 'fallback' ? `<div class="§stage3d" style="cursor:default"><div class="§mono" style="width:220px;background:${b.pin ? 'transparent' : MONO[b.tone || 0]};font-size:80px">${face}</div></div>` : `<div class="§stage3d" data-h="stage"><div class="§medal3d" data-h="medal"><div class="f"${b.pin ? ' style="background:#1c1c1e;box-shadow:none"' : ''}>${face}</div><div class="b">CHEIN<br>${esc(b.meta || '')}</div></div></div>`;
      const hint = { loading: '正在准备 3D 徽章…', fallback: '静态预览', reduced: '已减少动态效果', normal: '点一下转一圈，左右拖动' }[state];
      return `${stage}<div style="text-align:center;font:700 20px var(--sysd)">${esc(b.name)}</div><div style="text-align:center;margin-top:5px" class="muted">${esc(b.rar)}</div><div class="tiny faint" style="text-align:center;margin:12px 0 24px">${hint}</div>
        ${state === 'normal' || state === 'reduced' ? `<div class="pad row"><button class="btn secondary" data-sheet="share">${I('share', 18)}分享</button><button class="btn secondary" data-busy data-busy-then='{"toast":"已保存到相册"}'>保存图片</button></div>` : ''}`;
    },
    bind: (root, ctx) => {
      const st = root.querySelector('[data-h="stage"]'), m = root.querySelector('[data-h="medal"]'); if (!st) return;
      let rot = 0, drag = false, sx = 0, base = 0, moved = false;
      const set = (v, anim) => { m.style.transition = anim ? '' : 'none'; m.style.transform = `rotateY(${v}deg)`; };
      if (ctx.state === 'normal' && !RJ.reduced()) { m.style.transition = 'transform 1.6s var(--spring)'; setTimeout(() => { rot = 360; set(rot, true); }, 300); }
      st.addEventListener('pointerdown', (e) => { drag = true; moved = false; sx = e.clientX; base = rot; st.setPointerCapture(e.pointerId); });
      st.addEventListener('pointermove', (e) => { if (!drag) return; const dx = e.clientX - sx; if (Math.abs(dx) > 4) moved = true; rot = base + dx * 0.8; set(rot, false); });
      st.addEventListener('pointerup', () => { drag = false; if (!moved) { rot += 360; set(rot, true); } else { rot = Math.round(rot / 180) * 180; set(rot, true); } });
    },
  });

  /* ======================= p3-stamp-album ======================= */
  const collage = (list) => list.map((s, i) => { const x = 14 + (i % 3) * 112 + ((i * 17) % 20), y = 10 + Math.floor(i / 3) * 150 + ((i * 29) % 24); return `<div class="§perf" style="position:absolute;left:${x}px;top:${y}px;width:100px;height:124px;transform:rotate(${((i * 37) % 21) - 10}deg);cursor:pointer;z-index:${i};animation:rjin .6s var(--spring) both;animation-delay:${i * 0.06}s" data-rjact="fly" data-i="${i}" role="button" aria-label="${esc(s.place)} 的邮票"><img src="${s.src}" alt=""></div>`; }).join('');
  RJ.page({
    id: 'p3-stamp-album', title: '邮票', area: AREA, route: '/subpackageP3/pages/stamp-album/index/index',
    states: ['normal', 'loading', 'empty', 'error', 'next-page', 'page-failed', 'signed-out', 'no-permission'],
    refs: { normal: 'B62-stamp-album-real', empty: 'B63-stamp-album-empty', error: 'B64-stamp-album-fail' },
    nav: { title: '', clear: true },
    render: ({ state }) => {
      const head = RJ.albumHead('stamp');
      if (state === 'signed-out') return head + RJ.empty('登录后查看自己的册子', '', '去登录', { push: 'login' }, 'person');
      if (state === 'no-permission') return head + RJ.empty('当前身份不能查看', '', '', null, 'lock');
      if (state === 'error') return head + RJ.err('集邮册无法打开', '重新载入');
      if (state === 'loading') return head + ui.skeleton('cards');
      if (state === 'empty') return head + RJ.empty('还没有邮票', '', '打开集邮相机', { push: 'p3-stamp-camera' }, 'camera');
      const list = RJ.stamps.slice(0, state === 'normal' ? 7 : 6);
      return `${head}<div style="margin:0 20px 6px"><span style="font:300 44px var(--sysd)">${list.length}</span><span class="small muted"> 枚</span></div>
        <div style="position:relative;height:${Math.ceil(list.length / 3) * 150 + 40}px" data-h="stage">${collage(list)}</div>
        ${state === 'next-page' ? '<div class="tiny faint" style="text-align:center">正在读取下一页</div>' : state === 'page-failed' ? '<div class="tiny faint" style="text-align:center;cursor:pointer" data-state="normal">这一页没读到 · 点此重试</div>' : ''}
        <div style="height:90px"></div><button class="§fab" style="position:absolute;right:20px;bottom:40px" data-push="p3-stamp-camera" aria-label="打开集邮相机">${I('plus', 24)}</button>`;
    },
  });
  RJ.act('fly', (t) => {
    const s = RJ.stamps[+t.dataset.i]; const scr = t.closest('.screen');
    const v = document.createElement('div'); v.className = X('§veil'); v.style.position = 'fixed';
    v.innerHTML = X(`<div class="gap12" style="align-items:center"><div class="§perf" style="width:260px;height:320px;transform:rotate(-3deg)"><img src="${s.src}" alt=""></div><b>${esc(s.place)}</b><span class="tiny muted">${s.date} · 点任意处返回</span></div>`);
    const phone = document.getElementById('phone'); v.style.position = 'absolute'; phone.appendChild(v);
    t.style.opacity = '0';
    requestAnimationFrame(() => v.classList.add('on'));
    v.addEventListener('click', () => { v.classList.remove('on'); setTimeout(() => { v.remove(); if (scr) t.style.opacity = ''; }, 300); });
  });

  /* ======================= p3-stamp-camera ======================= */
  RJ.page({
    id: 'p3-stamp-camera', title: '集邮相机', area: AREA, route: '/subpackageP3/pages/stamp-camera/index/index',
    states: ['normal', 'shot', 'saving', 'save-error', 'save-blocked', 'cam-denied', 'cam-fail', 'cam-noset', 'pending', 'confirm-pending', 'shutter-fail'],
    nav: false,
    render: ({ state }) => {
      const camErr = state === 'cam-denied' || state === 'cam-fail' || state === 'cam-noset';
      const shot = state !== 'normal' && state !== 'shutter-fail' && !camErr;
      const errCard = state === 'cam-denied' ? `<div style="position:absolute;inset:0;background:#111;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:12px;padding:24px;text-align:center"><b>相机没有打开</b><span class="small muted">需要相机权限才能拍邮票</span><button class="btn primary small" data-dialog='{"title":"去设置里开启相机？","ok":"去设置","then":{"state":"normal"}}'>去设置里开启</button></div>`
        : state === 'cam-fail' ? `<div style="position:absolute;inset:0;background:#111;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:12px;padding:24px;text-align:center"><b>相机没能启动</b><button class="btn primary small" data-dialog='{"title":"去设置里开启相机？","ok":"去设置","then":{"state":"normal"}}'>去设置里开启</button></div>`
        : state === 'cam-noset' ? `<div style="position:absolute;inset:0;background:#111;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:12px;padding:24px;text-align:center"><b>相机没能启动</b><button class="btn secondary small" data-back>返回上一页</button></div>` : '';
      const saveBanner = state === 'save-error' ? ['没有存进去', '网络开小差了，照片还在'] : state === 'save-blocked' ? ['暂时未能存入', '暂时无法安全保存，请稍后重试'] : state === 'pending' || state === 'confirm-pending' ? ['入册结果待确认', '保存结果待确认，请重试'] : null;
      const card = `<div class="§cam" style="top:110px;height:440px;background-image:url(${RJ.covers[3]})">${errCard || (shot ? '' : '<div class="live"></div><div class="§hint">邮票比例 4 : 5 · 双指缩放</div><div class="flash" data-h="flash"></div>')}
        ${state === 'shutter-fail' ? '<div class="banner err" style="position:absolute;left:12px;right:12px;bottom:12px">拍摄失败</div>' : ''}
        ${saveBanner ? `<div style="position:absolute;left:12px;right:12px;bottom:12px;padding:12px;border-radius:12px;background:rgba(0,0,0,.75)" class="between"><div><b class="small" style="color:#FF6961">${saveBanner[0]}</b><div class="tiny muted">${saveBanner[1]}</div></div><button class="btn small secondary" data-busy data-busy-then='{"state":"saving"}'>重试</button></div>` : ''}</div>`;
      const retake = state === 'confirm-pending' ? 'data-toast="请先确认上次入册结果"' : 'data-state="normal"';
      return `<div class="§sg"></div>${card}<button class="glass-btn §camx" style="top:122px" data-back aria-label="关闭">${I('xmark', 18)}</button>
        ${state === 'normal' || state === 'shutter-fail' ? `<button class="§shutter" style="bottom:150px" data-rjact="stampShot" aria-label="拍照"></button>` : ''}
        ${shot ? `<div class="§rv" style="top:572px"><button class="btn secondary" ${retake}${state === 'saving' ? ' disabled' : ''}>重拍</button><button class="btn primary${state === 'saving' ? ' busy' : ''}" data-rjact="stampSave">${state === 'saving' ? '存入中…' : '存入集邮册'}</button></div>` : ''}`;
    },
    bind: (root, ctx) => {
      if (ctx.state === 'saving') setTimeout(() => { if (RJ.alive(root)) { P.toast('已存入集邮册'); P.nav.pop(); } }, 1200);
      if (ctx.state === 'confirm-pending') setTimeout(() => { if (RJ.alive(root)) P.toast('请先确认上次入册结果'); }, 200);
    },
  });
  RJ.act('stampShot', (t) => { const f = t.closest('.screen').querySelector('[data-h="flash"]'); if (f) f.classList.add('on'); setTimeout(() => P.nav.setState('shot'), 420); });
  RJ.act('stampSave', () => P.nav.setState('saving'));

  /* ======================= p3-object-cards ======================= */
  const pileSpots = (n) => Array.from({ length: n }, (_, i) => ({ x: 10 + ((i * 97) % 260), y: 400 - Math.floor(i / 4) * 70 - ((i * 31) % 30), r: ((i * 53) % 50) - 25 }));
  RJ.page({
    id: 'p3-object-cards', title: '藏品', area: AREA, route: '/subpackageP3/pages/object-cards/index/index',
    states: ['normal', 'gathered', 'filtered', 'filtered-empty', 'loading', 'empty', 'error', 'signed-out', 'no-permission', 'cat-failed', 'rename-fail', 'rename-net'],
    refs: { normal: 'F94-object-cards-grid', empty: 'F94-object-cards-grid' },
    nav: { title: '', clear: true },
    render: ({ state }) => {
      const filt = state === 'filtered' ? ['食物', 'food'] : state === 'filtered-empty' ? ['日用', 'daily'] : ['全部', 'all'];
      const tools = `<button class="§pill${filt[1] !== 'all' ? ' w' : ''}" data-sheet="cats"><img src="${RJ.A('cat-' + filt[1] + '.png')}" alt="" width="18" height="18">${filt[0]}</button>${state === 'normal' || state === 'gathered' ? `<button class="§pill${state === 'gathered' ? ' w' : ''}" data-state="${state === 'gathered' ? 'normal' : 'gathered'}" aria-label="聚成一团">${I('sparkle', 14)}</button>` : ''}`;
      const head = RJ.albumHead('object', tools);
      if (state === 'signed-out') return head + RJ.empty('登录后查看自己的册子', '', '去登录', { push: 'login' }, 'person');
      if (state === 'no-permission') return head + RJ.empty('当前身份不能查看', '', '', null, 'lock');
      if (state === 'error') return head + RJ.empty('藏品册无法打开', '正在返回…', '', null, 'warn');
      if (state === 'loading') return head + ui.skeleton('cards');
      if (state === 'empty' || state === 'filtered-empty') return head + `<div class="§pile"><div class="§ground"></div>${RJ.empty(state === 'empty' ? '还没有收过东西' : '这一类还没收过东西', '', '', null, 'bag')}</div>`;
      const list = state === 'filtered' ? RJ.objects.filter((o) => o.key === 'food') : RJ.objects;
      const spots = pileSpots(list.length);
      const catFail = state === 'cat-failed' ? '<div class="banner" style="margin:8px 16px">这一类没读到，再点一次试试</div>' : '';
      return `${head}${catFail}<div class="§pile"><div class="§ground"></div>${list.map((o, i) => { const g = state === 'gathered'; const p = spots[i]; return `<div class="§obj drop" style="left:${g ? 130 + ((i * 13) % 40) - 20 : p.x}px;top:${g ? 200 + ((i * 17) % 40) - 20 : p.y}px;transform:rotate(${g ? i * 51 : p.r}deg);animation-delay:${i * 0.12}s" data-rjact="sheet" data-name="obj" data-arg="${o.id}" role="button" aria-label="${esc(o.title)}"><img src="${o.img}" alt=""></div>`; }).join('')}</div>`;
    },
    sheets: {
      cats: () => `<h4>分类</h4><div class="§catg">${RJ.cats.map(([l, k]) => `<button class="§cat${k === 'all' ? ' on' : ''}" ${ui.attrs({ state: k === 'all' ? 'normal' : k === 'food' ? 'filtered' : 'filtered-empty' })}><img src="${RJ.A('cat-' + k + '.png')}" alt="">${l}</button>`).join('')}</div><div style="height:12px"></div>`,
      obj: () => { const o = RJ.objects.find((x) => x.id === RJ.arg) || RJ.objects[0]; return `<h4>${esc(o.title)}</h4><div class="§center" style="margin-bottom:14px"><div class="§medal3d" style="width:180px;height:180px" data-rjact="spin"><div class="f" style="background:radial-gradient(circle,#2a2a2e,#151517);box-shadow:none"><img src="${o.img}" alt="" style="width:70%"></div><div class="b">${esc(o.place)}</div></div><span class="tiny faint">点一下翻面</span></div>
        <div class="group"><div class="§ocrow" data-sheet="rename"><span class="§ocdot" style="background:#0A84FF">${I('pencil', 13)}</span><span>名称</span><span class="v" data-h="oname">${esc(o.title)}</span></div><div class="§ocrow"><span class="§ocdot" style="background:#FF9F0A">${I('filter', 13)}</span><span>分类</span><span class="v">${esc(o.cat)}</span></div></div>
        <div class="group-title">物品信息</div><div class="group"><div class="§ocrow" data-push="poi-detail" data-params='{"id":"p1"}'><span class="§ocdot" style="background:#30D158">${I('pin', 13)}</span><span>地点</span><span class="v">${esc(o.place)}</span></div></div>${o.generating ? '<div class="tiny faint" style="text-align:center;margin-top:10px">3D 生成中</div>' : ''}<div style="height:10px"></div>`; },
      rename: (ctx) => { const err = ctx.state === 'rename-fail' ? '改名没成功，请稍后重试' : ctx.state === 'rename-net' ? '网络异常，请重试' : ''; return `<h4>改名</h4><div class="field${err ? ' err' : ''}"><label>卡名</label><input maxlength="64" value="外滩夜行票根" placeholder="给这张卡起个名字" data-h="rn"><div class="hint"><span data-h="rne">${err}</span><span data-h="rnc">6/64</span></div></div><div class="pad"><button class="btn primary" data-rjact="rename">保存</button></div>`; },
    },
    bind: (root, ctx) => { if (ctx.state === 'rename-fail' || ctx.state === 'rename-net') setTimeout(() => { if (RJ.alive(root)) P.openSheet('rename'); }, 80); },
  });
  RJ.act('spin', (t) => { const r = (+(t.dataset.r || 0)) + 180; t.dataset.r = r; t.style.transform = `rotateY(${r}deg)`; });
  RJ.act('rename', (t) => { const sh = t.closest('.sheet'); const v = sh.querySelector('[data-h="rn"]').value.trim(); if (!v) { sh.querySelector('[data-h="rne"]').textContent = '名字不能为空'; sh.querySelector('.field').classList.add('err'); return; } t.classList.add('busy'); setTimeout(() => { P.closeOverlays(); P.toast('已改名为「' + v + '」'); }, 700); });
  document.addEventListener('input', (e) => { if (e.target.matches && e.target.matches('[data-h="rn"]')) { const c = e.target.closest('.sheet').querySelector('[data-h="rnc"]'); if (c) c.textContent = e.target.value.length + '/64'; } });
})(window.Proto);
