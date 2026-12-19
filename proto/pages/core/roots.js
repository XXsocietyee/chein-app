/* Core: the six tab roots + login. Reference implementation for every other page module. */
(function (P) {
  const { ui, data, esc } = P;
  const I = P.icon;

  /* 主题 / 玩法 tab icons: monochrome line glyphs in the app's icon language (replaces the 3D-emoji SVGs, audit-3 P1) */
  const lineIc = (body) => 'data:image/svg+xml,' + encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 40 40" fill="none" stroke="#F8F8F8" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">${body}</svg>`);
  // owner 12-12: keep the 3D 主题/玩法 icons, shown as square tiles
  P.tplTabIcons = { topic: 'assets/core/tpl-tab-topic.svg', game: 'assets/core/tpl-tab-game.svg' };
  /* audit-3 P1: the full-width 'wide' tab bar underline hugs the label (never starts at x=0 or spans the whole cell).
     Overrides the framework's placeThumb for that variant only; every other variant keeps proto.js maths. */
  const basePlace = ui.placeThumb;
  ui.placeThumb = (seg, b) => {
    const thumb = seg.querySelector('.thumb');
    if (b && thumb && /\bcyt-wide\b/.test(seg.className)) {
      const lb = b.querySelector('.lb');
      const w = lb && lb.offsetWidth ? lb.offsetWidth : Math.min(36, b.offsetWidth);
      const x = lb && lb.offsetWidth ? lb.offsetLeft : (b.offsetWidth - w) / 2;
      thumb.style.left = (b.offsetLeft + x) + 'px'; thumb.style.width = w + 'px';
      return;
    }
    basePlace(seg, b);
  };

  P.page({
    id: 'home', title: '首页', area: '核心', route: '/pages/index/index', nav: false,
    bind: (root, ctx) => {
      const tb = document.getElementById('tabbar'); const fw = root.querySelector('.home-feedwrap');
      root.addEventListener('scroll', () => { root.classList.toggle('scrolled', root.scrollTop > 8); const inFeed = !!fw && root.scrollTop > fw.offsetTop - root.clientHeight * 0.55; if (inFeed !== root.classList.contains('in-feed')) { root.classList.toggle('in-feed', inFeed); if (tb && root === document.querySelector('#stack > .screen:last-child')) tb.classList.toggle('mp-off', !inFeed); } }, { passive: true });
      const down = root.querySelector('[data-home-down]');
      if (down) { const place = () => { down.style.bottom = 'auto'; down.style.top = (root.clientHeight - 196) + 'px'; }; place(); requestAnimationFrame(place); root.addEventListener('scroll', () => down.classList.toggle('hid', root.scrollTop > 40), { passive: true }); }
      if (down) down.addEventListener('click', () => { const f = root.querySelector('.home-feedwrap'); if (f) root.scrollTo({ top: f.offsetTop - 8, behavior: 'smooth' }); });
      const hf = P.pages['home-feed']; if (hf && hf.bind) { try { hf.bind(root, Object.assign({}, ctx, { state: 'normal' })); } catch (e) { console.error(e); } }
    },
    states: ['normal', 'loading', 'error', 'signed-out', 'locate', 'privacy'],
    refs: { normal: 'A04-index-logout', loading: 'A02-index-skeleton', error: 'A03-index-error', 'signed-out': 'A04-index-logout' },
    render: ({ state }) => {
      const menu = [['推荐主题', "EDITOR'S PICKS", { push: 'topic-list' }], ['附近活动', 'NEARBY', { push: 'activity-list' }], ['创建俱乐部', 'CLUBS', { push: 'club-apply' }], ['成为商家', 'MERCHANTS', { push: 'merchant-intro' }], ['圣诞颂歌', 'CHRISTMAS CAROL', { push: 'xmas-intro' }]];
      const item = ([cn, en, on], big) => `<div class="hm${big ? ' big' : ''}" tabindex="0"${ui.attrs(on)}><b>${cn}</b><i>${en}</i></div>`;
      let body;
      if (state === 'loading') body = `<div class="gap12" style="margin-top:20px">${'<div class="sk" style="height:30px;width:60%"></div>'.repeat(5)}</div>`;
      else if (state === 'error') body = `<div class="banner err" style="margin:20px 0">${I('warn', 16)}首页内容加载失败 <button class="link" data-state="normal" style="margin-left:auto">重试</button></div>${menu.map((m) => item(m)).join('')}`;
      else body = menu.map((m) => item(m)).join('') + `<div style="height:6px"></div>${item(['开始探索', 'START EXPLORING', { tab: 'roam' }], true)}${state === 'signed-out' ? item(['登录城瘾', 'SIGN IN', { push: 'login' }], true) : item(['我的票夹', 'MY TICKETS', { push: 'ticket-wallet' }], true)}`;
      const privacy = state === 'privacy' ? `<div class="card" style="margin:16px 0;padding:16px"><b>隐私保护</b><div class="small" style="margin-top:8px">仅在你使用对应功能时收集必要信息</div><div class="small" style="margin-top:6px">位置仅用于确定首页城市与漫游记录，不作他用</div><div class="small" style="margin-top:6px">可随时在「设置 · 隐私与定位」中撤回授权</div><div class="tiny muted" style="margin:10px 0">继续即表示同意《用户服务协议》《隐私保护指引》</div><button class="btn primary" data-state="normal">同意并继续</button><button class="btn secondary" style="margin-top:8px" data-state="normal">暂不同意</button></div>` : '';
      const feed = P.pages['home-feed'] && !/loading|error/.test(state) ? P.pages['home-feed'].render({ state: state === 'locate' ? 'locate' : 'normal', params: {}, P, ui, data, icon: I, esc: P.esc }) : '';
      return `<div class="home-top" aria-hidden="true"></div><section class="home-hero"><div class="home-bg"></div><div class="home-c"><div class="between"><span class="row" style="gap:10px">${I('logo', 30)}<button class="home-city" data-push="city-picker" aria-label="切换城市">${I('pin', 14)}${data.me.city || '上海'}${I('down', 14)}</button></span><button class="avatar-btn" ${ui.attrs(state === 'signed-out' ? { push: 'login' } : { tab: 'me' })} aria-label="我的"><img src="${data.me.avatar}" alt="" style="width:40px;height:40px"></button></div><div class="wordmark">CHEIN</div>${privacy}${body}</div></section><div class="home-feedwrap">${feed}</div>`;
    },
  });

  P.page({
    id: 'roam', title: '漫游', area: '核心', route: '/pages/roam/index',
    bind: (root, ctx) => {
      if (P.roamPassportBind) P.roamPassportBind(root, { state: ctx.state === 'signed-out' ? 'guest' : 'normal' });
      // AUDIT-5 P1-16: the map pins live only in the open map window above 附近活动 — never over the section header or cards
      const pinsL = root.querySelector('.roam-pins'); const win = root.querySelector('.roam-mapwin');
      const fitPins = () => { if (!pinsL || !win || !win.offsetHeight) return; let y = 0; for (let n = win; n && n !== root; n = n.offsetParent) y += n.offsetTop; pinsL.style.top = y + 'px'; pinsL.style.height = win.offsetHeight + 'px'; pinsL.style.overflow = 'hidden'; };
      fitPins(); requestAnimationFrame(fitPins); setTimeout(fitPins, 300);
      // 漫游护照 is a fixed dark page: no 继续游戏 over it (owner 12-12)
      const tb = document.getElementById('tabbar');
      root.querySelectorAll('[data-pane="roamseg"] button').forEach((b, i) => b.addEventListener('click', () => { if (tb) tb.classList.toggle('mp-off', i === 1); root.classList.toggle('pp-on', i === 1); })); // 漫游护照 sits on plain black, like the mini-program
    },
    states: ['normal', 'loading', 'error', 'no-permission', 'empty', 'signed-out', 'recover', 'denied', 'passport-error'],
    refs: { normal: 'B01-roam-intro', 'no-permission': 'B03-roam-noperm', empty: 'B04-roam-notrack' },
    bg: 'map:assets/gameplay/map-9914601-dark.jpg',
    nav: { title: '', right: [{ icon: 'pin', label: '定位', on: { push: 'city-picker' } }, { icon: 'map', label: '地图', on: { push: 'roam-map' } }] },
    render: ({ state }) => {
      const pins = /signed-out|no-permission|loading|error/.test(state) ? '' : `<div class="roam-pins"><span class="roam-me" style="left:52%;top:50%"></span>${[[22, 30, 'flag', 'activity-detail'], [80, 24, 'camera', 'activity-detail'], [68, 70, 'star', 'activity-detail'], [32, 72, 'route', 'roam-start']].map(([x, y, ic, to]) => `<span class="roam-pin" style="left:${x}%;top:${y}%" data-push="${to}" role="button" aria-label="地图标记">${I(ic, 15)}</span>`).join('')}</div>`;
      if (state === 'signed-out') return `<div class="lt">漫游</div>${ui.signedOut({ detail: '登录后开始漫游，点亮你走过的城市' })}`;
      if (state === 'denied') return `<div class="lt">漫游</div><div class="state-box"><span class="ico">${I('lock', 26)}</span><b>当前内容无法查看</b></div>`;
      if (state === 'no-permission') return `<div class="lt">漫游</div>${ui.noPermission({ title: '需要定位才能开始漫游', detail: '请开启定位后重试', action: { label: '去设置', on: { dialog: { title: '允许城瘾使用你的位置？', msg: '用于显示附近路线和点亮城市地图', ok: '允许', then: { state: 'normal' } } } } })}`;
      // state gap (create area): the roam root loads nearby routes and the passport — a first open waits, a dropped network fails
      if (state === 'loading') return `<div class="roam-c"><div class="lt">漫游</div>${ui.skeleton('cards')}</div>`;
      if (state === 'error') return `<div class="roam-c"><div class="lt">漫游</div>${ui.error({ detail: '附近路线没有加载出来，检查网络后重试' })}</div>`;
      const perm = state === 'recover' ? `<div class="banner err">${I('warn', 16)}<span style="flex:1"><b>上次漫游需要确认</b><div class="small">本机漫游记录暂时无法读取，请重试确认</div></span><button class="link" data-busy data-busy-then='{"state":"normal"}'>确认漫游记录</button></div>` : '';
      const tickets = state === 'empty'
        ? ui.empty({ icon: 'route', title: '还没有漫游路线', detail: '从附近活动或主题里选一条，开始你的第一次漫游', action: { label: '去看看主题', on: { push: 'topic-list' } } })
        : `<div class="hscroll">${data.topics.slice(0, 3).map((t, i) => `<div class="ticket" style="--tc:${['#62B26F', '#5B8DEF', '#E8A23A'][i]}" data-push="play-hub" data-params='{"id":"${t.id}"}'><div class="stub">${I(['route', 'compass', 'flag'][i], 26)}<small>NO.0${i + 1}</small></div><div class="body"><b>${t.title}</b><span>${t.sub}</span></div></div>`).join('')}</div><div class="dots"><i class="on"></i><i></i><i></i></div>`;
      const passSel = state === 'passport-error' ? 1 : 0;
      return `${pins}<div class="roam-c"><div class="lt">漫游</div>${perm}<div class="roam-tabs" style="display:flex;align-items:center;justify-content:space-between">${ui.seg(['开始漫游', '漫游护照'], passSel, 'roamseg', 'plain').replace('margin:0 16px', '')}</div>${ui.pane('roamseg', 0, tickets, passSel)}${ui.pane('roamseg', 1, P.roamPassport ? P.roamPassport({ state, P, ui, data }, { state: state === 'passport-error' ? 'error' : 'normal' }) : '', passSel)}
        ${ui.pane('roamseg', 0, `<div class="roam-mapwin" style="height:176px"></div>
        <div class="sec"><h3>附近活动</h3><button class="link" data-push="activity-list">全部 ${I('chev', 14)}</button></div>
        <div class="hscroll">${data.activities.map((a) => `<div class="pcard" style="width:250px;height:170px;background-image:url(${a.img})" data-push="activity-detail" data-params='{"id":"${a.id}"}'><div class="cap"><b>${a.title}</b><span>${a.when} · ${a.where}</span></div></div>`).join('')}</div><div class="roam-endpad" aria-hidden="true"></div>`, passSel)}</div>`;
    },
  });

  /* 俱乐部 — clubs only. Posts are a separate page (post-feed) per owner review 12-11. */
  P.page({
    id: 'clubs', title: '俱乐部', area: '核心', route: '/pages/talent/list/index',
    states: ['normal', 'loading', 'empty', 'error', 'signed-out', 'denied', 'refreshing', 'merchant', 'merchant-empty', 'merchant-city'],
    refs: { normal: 'A14-talent-mine-content', empty: 'A16-talent-nearby-empty' },
    bg: () => data.clubs[0] && data.clubs[0].img,
    nav: { left: `<button class="glass-btn" data-push="notifications" aria-label="通知">${P.icon('bell', 21)}</button>`, right: [{ icon: 'search', label: '搜索', on: { push: 'search' } }] },
    render: ({ state }) => {
      if (state === 'signed-out') return ui.signedOut({ title: '登录后查看我的俱乐部', detail: '登录后可查看我的俱乐部' });
      if (state === 'denied') return `<div class="state-box"><span class="ico">${I('lock', 26)}</span><b>当前身份不能查看俱乐部</b><button class="btn primary" data-busy data-busy-then='{"state":"normal"}'>重试</button></div>`;
      if (state === 'error') return `${ui.seg(['推荐', '我加入的', '附近'], 0, 'cl', 'wide')}${ui.error({ title: '俱乐部列表加载失败', detail: '俱乐部列表加载失败，请重试' })}`;
      const merchant = state === 'merchant' || state === 'merchant-empty' || state === 'merchant-city';
      const card = (c) => `<div class="pcard club-card" style="background-image:url(${c.img})" data-push="club-detail" data-params='{"id":"${c.id}"}'><span class="tl chip">${P.icon('pin', 12)}${c.city}</span><div class="cap"><b>${c.name}</b><span>${P.icon('people', 13)} ${c.members} 位成员 · ${c.groups} 个近期团</span><div style="margin-top:8px"><span class="chip">${c.free ? '免费加入' : '需申请'}</span></div></div></div>`;
      const list = (arr, k) => state === 'loading' ? ui.skeleton('cards') : state === 'empty'
        ? ui.empty({ icon: 'people', title: '还没有俱乐部', action: { label: '创建俱乐部', on: { push: 'club-create' } } })
        : state === 'merchant-empty'
          ? ui.empty({ icon: 'people', title: '本城还没有俱乐部' })
          : arr.map(card).join('');
      const create = merchant || state === 'empty' || state === 'merchant-empty' ? '' : `<div class="between" style="margin:20px 16px 14px"><b style="font:700 17px var(--sysd)">创建你自己的俱乐部</b><button class="btn secondary small" data-push="club-create">创建俱乐部</button></div>`;
      const refreshing = state === 'refreshing' ? `<div class="banner" style="margin:12px 16px">正在更新俱乐部</div>` : '';
      const cityErr = state === 'merchant-city' ? `<div class="banner err" style="margin:12px 16px">${I('warn', 16)}<span style="flex:1"><b>同城范围暂未确认</b><div class="small">网络异常，同城范围暂未确认</div></span><button class="link" data-busy data-busy-then='{"state":"merchant"}'>重试</button></div>` : '';
      const nearby = list(data.clubs.slice().reverse(), 2);
      return `${ui.seg(['推荐', '我加入的', '附近'], 0, 'cl', 'wide')}${refreshing}${cityErr}${create}
        ${ui.pane('cl', 0, merchant ? nearby : list(data.clubs, 0))}
        ${ui.pane('cl', 1, merchant ? nearby : (state === 'empty' || state === 'loading' ? '' : `<div class="between" style="margin:0 16px 12px"><span class="small muted">已加入 1 个俱乐部</span><button class="btn small secondary" data-push="club-mine">管理我的俱乐部</button></div>`) + list(data.clubs.slice(0, 1), 1))}
        ${ui.pane('cl', 2, nearby)}`;
    },
  });

  /* 帖文 — the post feed, split out of 俱乐部; Threads-style layout (owner review 2). */
  const TH = {
    heart: '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round" d="M12 19.8s-7.5-4.4-7.5-10.2A4.2 4.2 0 0 1 12 7a4.2 4.2 0 0 1 7.5 2.6c0 5.8-7.5 10.2-7.5 10.2z"/>',
    heartF: '<path fill="currentColor" d="M12 19.8s-7.5-4.4-7.5-10.2A4.2 4.2 0 0 1 12 7a4.2 4.2 0 0 1 7.5 2.6c0 5.8-7.5 10.2-7.5 10.2z"/>',
    reply: '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round" d="M20 11.5a8 8 0 1 1-3.1-6.3A8 8 0 0 1 20 11.5zM20 11.5v8l-3-2.2"/>',
    repost: '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" d="M17 3.5l3 3-3 3M4 11V9.5a3 3 0 0 1 3-3h13M7 20.5l-3-3 3-3M20 13v1.5a3 3 0 0 1-3 3H4"/>',
    send: '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round" d="M21 3.5 3.5 10.2l7 2.8 2.8 7zM10.5 13l4.5-4.5"/>',
    plus: '<path stroke="currentColor" stroke-width="3" stroke-linecap="round" d="M12 6v12M6 12h12"/>',
    check: '<path fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round" stroke-linejoin="round" d="m6 12.5 4 4L18 8"/>',
    ver: '<path fill="currentColor" d="m12 2 2.4 1.8 3-.2.9 2.9 2.5 1.7-1 2.8 1 2.8-2.5 1.7-.9 2.9-3-.2L12 22l-2.4-1.8-3 .2-.9-2.9-2.5-1.7 1-2.8-1-2.8 2.5-1.7.9-2.9 3 .2z"/><path fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="m8.5 12 2.4 2.4L15.5 9.8"/>',
    dots: '<circle cx="5" cy="12" r="1.7" fill="currentColor"/><circle cx="12" cy="12" r="1.7" fill="currentColor"/><circle cx="19" cy="12" r="1.7" fill="currentColor"/>',
  };
  const sv = (k, n) => `<svg width="${n || 20}" height="${n || 20}" viewBox="0 0 24 24" aria-hidden="true">${TH[k]}</svg>`;
  const FACES = ['assets/member/memoji-1.webp', 'assets/member/memoji-2.webp', 'assets/member/memoji-3.webp', 'assets/avatar.jpg'];
  P.page({
    id: 'post-feed', title: '帖文', area: '核心', route: '/pages/talent/list/index?tab=post',
    states: ['normal', 'loading', 'empty', 'error', 'signed-out', 'refreshing'],
    refs: { normal: 'A10-square-detail-normal' },
    nav: { right: [{ icon: 'search', label: '搜索', on: { push: 'search' } }, { icon: 'bell', label: '动态', on: { push: 'notifications' } }] },
    render: ({ state }) => {
      if (state === 'signed-out') return ui.signedOut({ title: '登录后查看帖文', detail: '登录后查看和发布帖文' });
      const compose = `<div class="th-compose" data-push="post-compose"><img class="avatar" src="${data.me.avatar}" width="36" height="36" alt=""><div class="ph"><b>${esc(data.me.name)}</b>有什么新鲜事？</div><button class="btn secondary small" data-push="post-compose">发布</button></div>`;
      const store = `<div class="card" data-push="market" style="margin:12px 16px;padding:14px 16px;display:flex;gap:12px;align-items:center"><div style="flex:1"><b>上海通票</b><div class="small muted">5 个主题</div><div style="margin-top:8px;display:flex;gap:6px;flex-wrap:wrap"><span class="chip">外滩夜行档案</span><span class="chip">城市相机</span><span class="chip">高温末日逃生</span></div></div><div style="text-align:right"><b>¥99.00</b><div class="tiny" style="margin-top:4px">获取通票</div></div></div>`;
      if (state === 'loading') return `${ui.seg(['为你推荐', '关注'], 0, 'pf', 'wide')}${compose}${ui.skeleton('list')}`;
      if (state === 'error') return `${ui.seg(['为你推荐', '关注'], 0, 'pf', 'wide')}${compose}${ui.error({ title: '动态加载失败', detail: '动态加载失败，请重试' })}`;
      if (state === 'empty') return `${ui.seg(['为你推荐', '关注'], 0, 'pf', 'wide')}${compose}${ui.empty({ icon: 'bubble', title: '还没有帖文' })}`;
      const refreshing = state === 'refreshing' ? `<div class="banner" style="margin:12px 16px">正在更新帖文</div>` : '';
      const extra = [
        { id: 'p1', who: '城瘾官方', ver: true, where: '城瘾', when: '2 分钟', text: '外滩夜行路线本周更新：第 3 站换成老码头，夜里灯光最好看。今晚 19:30 集合 👇', imgs: ['assets/fe-night.jpg', 'assets/shanghai-slice.jpg', 'assets/flavor-tour.jpg'], likes: 391, comments: 36, face: 'assets/member/memoji-2.webp' },
      ];
      const posts = extra.concat(data.posts.map((p, i) => Object.assign({}, p, { imgs: p.img ? [p.img] : [], face: FACES[i % FACES.length] })));
      const card = (p, i) => `<article class="th-post" data-push="post-detail" data-params='${esc(JSON.stringify({ id: p.id }))}'>
        <div class="th-l"><div class="th-av"><img src="${p.face}" alt=""><button class="fl" data-th="follow" aria-label="关注">${sv('plus', 10)}</button></div><span class="th-line"></span><span class="th-faces"><img src="${FACES[(i + 1) % 4]}" style="left:0;top:0" alt=""><img src="${FACES[(i + 2) % 4]}" style="left:11px;top:4px" alt=""></span></div>
        <div class="th-r"><div class="th-meta"><b>${esc(p.who)}</b>${p.ver ? `<span class="ver">${sv('ver', 15)}</span>` : ''}<time>${esc(p.when)}</time><button class="more" aria-label="更多" data-th="more">${sv('dots', 18)}</button></div>
          ${p.where ? `<div class="th-sub">${esc(p.where)}</div>` : ''}
          <div class="th-text">${esc(p.text)}</div>
          ${p.imgs.length ? `<div class="th-media" data-th="media">${p.imgs.map((m) => `<img src="${m}" alt="" style="${p.imgs.length > 1 ? 'width:200px' : ''}">`).join('')}</div>` : ''}
          <div class="th-acts"><button class="lk" data-th="like" data-n="${p.likes}">${sv('heart')}<span>${p.likes}</span></button><button data-th="reply">${sv('reply')}<span>${p.comments}</span></button><button class="rp" data-th="repost">${sv('repost')}<span></span></button><button data-th="share">${sv('send')}</button></div>
          <div class="th-foot">${p.comments} 条回复 · ${p.likes} 次赞</div></div></article>`;
      const list = posts.map(card).join('');
      return `${ui.seg(['为你推荐', '关注'], 0, 'pf', 'wide')}${refreshing}${store}${compose}${ui.pane('pf', 0, list)}${ui.pane('pf', 1, posts.slice(1, 3).map(card).join(''))}`;
    },
    bind: (root) => {
      const burst = (x, y, host) => { const b = document.createElement('div'); b.className = 'th-burst'; b.innerHTML = sv('heartF', 80); b.style.left = x + 'px'; b.style.top = y + 'px'; host.appendChild(b); setTimeout(() => b.remove(), 750); };
      const like = (btn, force) => {
        const on = force || !btn.classList.contains('on'); if (force && btn.classList.contains('on')) return;
        btn.classList.toggle('on', on); const n = +btn.dataset.n + (on ? 1 : 0);
        btn.querySelector('svg').innerHTML = on ? TH.heartF : TH.heart; btn.querySelector('span').textContent = n;
      };
      let lastTap = 0;
      root.addEventListener('click', (e) => {
        const t = e.target.closest('[data-th]'); if (!t) return;
        e.stopPropagation(); e.preventDefault();
        const k = t.dataset.th;
        if (k === 'like') like(t);
        else if (k === 'repost') { t.classList.toggle('on'); P.toast(t.classList.contains('on') ? '已转发' : '已取消转发'); }
        else if (k === 'reply') P.nav.push('post-detail', { id: t.closest('.th-post') && JSON.parse(t.closest('.th-post').dataset.params).id });
        else if (k === 'share') P.openSheet('share');
        else if (k === 'more') P.openActionSheet({ items: [{ t: '收藏', toast: '已收藏' }, { t: '不感兴趣', toast: '将减少此类内容' }, { t: '屏蔽', toast: '已屏蔽' }, { t: '举报', destructive: true, toast: '已提交举报' }] });
        else if (k === 'follow') { t.classList.toggle('on'); t.innerHTML = sv(t.classList.contains('on') ? 'check' : 'plus', 10); P.toast(t.classList.contains('on') ? '已关注' : '已取消关注'); }
        else if (k === 'media') {
          const now = Date.now();
          if (now - lastTap < 320) { const post = t.closest('.th-post'); const r = post.getBoundingClientRect(); const pr = root.getBoundingClientRect(); burst(e.clientX - pr.left, e.clientY - pr.top + root.scrollTop, root); like(post.querySelector('[data-th="like"]'), true); }
          lastTap = now;
        }
      }, true);
    },
  });

  P.page({
    id: 'template', title: '模板', area: '核心', route: '/pages/template/index',
    states: ['normal', 'loading', 'empty', 'error', 'merchant', 'merchant-locked', 'merchant-error', 'publish-error'],
    refs: { normal: 'B59-template-index', empty: 'B45-template-intro' },
    bg: () => data.topics[0] && data.topics[0].img,
    nav: { left: `<button class="glass-btn" data-push="im-list" aria-label="消息">${P.icon('bell', 21)}</button>`, right: [{ icon: 'tray', label: '我的模板', on: { push: 'my-templates' } }, { icon: 'search', label: '搜索', on: { push: 'search' } }] },
    dockHide: true, plus: { asheet: { title: '发布模板', msg: '选择你要发布的内容', items: [{ t: '发布主题', push: 'publish-topic' }, { t: '发布玩法模板', push: 'publish-template' }, { t: '导入游戏', push: 'game-import' }] } },
    bind: (root) => {
      const tg = root.querySelector('.tgtabs .seg');
      if (tg) {
        const n = [data.topics.length, (data.games || data.templates || []).length || 8];
        [...tg.querySelectorAll('button')].forEach((bt, i) => bt.insertAdjacentHTML('beforeend', `<i class="tgc">${n[i]}</i>`));
        const th = tg.querySelector('.thumb');
        tg.querySelectorAll('button').forEach((bt) => bt.addEventListener('click', () => { if (!th || bt.classList.contains('sel') && !th.classList.contains('moving')) return; th.classList.add('moving'); clearTimeout(th._t); th._t = setTimeout(() => th.classList.remove('moving'), 300); }, true));
      }
      // AUDIT-5 P1-9: the tag chips really filter both lists (sections with nothing left hide; an empty tag shows the empty state)
      const chipRow = root.querySelector('.chips');
      const TAGS = [null, ['t1', 't2', 't4', 't6'], ['t3'], ['t2', 't5', 't6'], ['t1', 't2', 't6']];
      if (chipRow) chipRow.addEventListener('click', (e) => {
        const b = e.target.closest('button'); if (!b) return;
        const allow = TAGS[[...chipRow.querySelectorAll('button')].indexOf(b)] || null;
        if (P.haptic) P.haptic('selection');
        root.querySelectorAll('[data-pane-for="tm"]').forEach((pn) => {
          let total = 0; let sec = null; let secN = 0;
          const close = () => { if (sec) sec.hidden = secN === 0; };
          [...pn.children].forEach((el) => {
            if (el.classList.contains('sec')) { close(); sec = el; secN = 0; return; }
            if (!el.classList.contains('lrow')) return;
            let id = ''; try { id = JSON.parse(el.dataset.params || '{}').id; } catch (_) { /* no params */ }
            const on = !allow || allow.includes(id); el.hidden = !on; if (on) { secN++; total++; }
          });
          close();
          const old = pn.querySelector('.tpl-fempty'); if (old) old.remove();
          if (!total) pn.insertAdjacentHTML('beforeend', `<div class="tpl-fempty">${ui.empty({ icon: 'sparkle', title: '这个分类还没有模板', detail: '换个分类看看，或者自己发布一个' })}</div>`);
        });
      });
      // the top carousel auto-advances every 3s and the page's blurred background follows the current cover
      const rail = root.querySelector('.hscroll'); const amb = root.querySelector('.amb > i');
      if (!rail || !amb) return;
      const cards = [...rail.children]; const dots = [...root.querySelectorAll('.dots i')]; let i = 0;
      const show = (k) => {
        i = k; dots.forEach((d, j) => d.classList.toggle('on', j === k));
        const img = (cards[k].style.backgroundImage || '').match(/url\(["']?(.*?)["']?\)/); if (!img) return;
        const b = document.createElement('b'); b.style.backgroundImage = `url("${img[1]}")`; b.style.opacity = '0'; amb.appendChild(b);
        requestAnimationFrame(() => requestAnimationFrame(() => { b.style.opacity = '1'; }));
        setTimeout(() => { [...amb.querySelectorAll('b')].slice(0, -1).forEach((x) => x.remove()); }, 950);
      };
      let paused = false; rail.addEventListener('pointerdown', () => { paused = true; setTimeout(() => { paused = false; }, 5000); });
      rail.addEventListener('scroll', () => { const k = Math.round(rail.scrollLeft / (cards[0].offsetWidth + 12)); if (k !== i && cards[k]) show(k); }, { passive: true });
      const t = setInterval(() => {
        if (!root.isConnected) { clearInterval(t); return; }
        if (paused || root.classList.contains('under')) return;
        const k = (i + 1) % cards.length; rail.scrollTo({ left: cards[k].offsetLeft - 16, behavior: 'smooth' }); show(k);
      }, 3000);
    },
    render: ({ state }) => {
      // owner 12-12: Telegram folder tabs — text in one glass capsule, count badges, a dark see-through pill that travels as a lens
      const top = `<div class="tgtabs">${ui.seg(['主题', '玩法'], 0, 'tm', 'tg')}</div>`;
      if (state === 'loading') return top + ui.skeleton('cards');
      if (state === 'error') return top + ui.error({ detail: '模板没有加载出来，检查网络后重试' });
      if (state === 'empty') return top + ui.empty({ icon: 'sparkle', title: '还没有可用的模板', detail: '换个分类看看，或者自己发布一个', action: { label: '发布模板', on: { asheet: { title: '发布模板', msg: '选择你要发布的内容', items: [{ t: '发布主题', push: 'publish-topic' }, { t: '发布玩法模板', push: 'publish-template' }] } } } });
      const quick = (toast) => ({ asheet: { title: '发布', items: toast
        ? [{ t: '自由探索', toast }, { t: '城市定向', toast }, { t: '互动', toast }]
        : [{ t: '自由探索', push: 'publish-topic' }, { t: '城市定向', push: 'publish-topic' }, { t: '互动', push: 'publish-template' }] } });
      const note = state === 'merchant-error'
        ? `<button class="banner" data-busy data-busy-then='{"state":"merchant"}' style="margin:12px 16px;width:calc(100% - 32px);text-align:left">岗位权限没加载出来，点此重试</button>`
        : state === 'publish-error'
          ? `<button class="banner" data-busy data-busy-then='{"toast":"发布信息加载失败，请重试"}' style="margin:12px 16px;width:calc(100% - 32px);text-align:left">发布信息没加载出来，点此重试</button>`
          : state === 'merchant-locked'
            ? `<div class="banner" style="margin:12px 16px">仅店主、店长可发布和复制</div>`
            : '';
      const pub = state === 'merchant' || state === 'publish-error'
        ? `<div style="margin:8px 16px 0"><button class="btn primary"${ui.attrs(quick(state === 'publish-error' ? '发布信息尚未就绪，请稍后重试' : ''))}>发布</button></div>`
        : state === 'merchant-locked'
          ? `<div style="margin:8px 16px 0"><button class="btn primary" data-toast="当前身份不能发布项目">发布</button></div>`
          : '';
      const list = (arr) => arr.map((t) => `<div class="lrow" data-push="template-detail" data-params='{"id":"${t.id}"}'><img src="${t.img}" alt=""><div class="tx"><b>${t.title}</b><div class="s">${t.sub}</div><div class="m"><span class="chip green">${t.tag}</span>${t.meta}</div></div></div>`).join('');
      return `${note}${pub}${top}<div class="hscroll">${data.topics.slice(0, 3).map((t) => `<div class="pcard" style="width:300px;height:190px;background-image:url(${t.img})" data-push="template-detail" data-params='{"id":"${t.id}"}'><div class="cap"><span class="chip green">${t.tag}</span><b style="margin-top:6px">${t.title}</b><span>${t.meta}</span></div></div>`).join('')}</div><div class="dots"><i class="on"></i><i></i><i></i></div>
        ${ui.chips(['全部', '城市探索', '生存逃脱', '怀旧', '约会'])}
        ${ui.pane('tm', 0, `<div class="sec"><h3>全部主题</h3><button class="link" data-push="topic-list">更多 ${P.icon('chev', 14)}</button></div>${list(data.topics.slice(0, 5))}<div class="sec"><h3>两小时内玩完</h3></div>${list(data.topics.slice(3))}`)}
        ${ui.pane('tm', 1, `<div class="sec"><h3>全部玩法</h3></div>${list(data.topics.slice(5).concat(data.topics.slice(0, 2)))}`)}
        `;
    },
  });

  P.page({
    id: 'me', title: '主页', area: '核心', route: '/pages/member/index/index',
    bg: 'assets/member/profile-hero.jpg',
    states: ['normal', 'empty', 'loading', 'error', 'signed-out'],
    refs: { normal: 'A32-member-home-player', empty: 'A34-member-home-empty' },
    nav: { left: `<button class="glass-btn" data-push="settings" aria-label="设置">${P.icon('gear', 21)}</button>`, right: [{ icon: 'qr', label: '我的二维码', on: { sheet: 'myqr' } }] },
    sheets: { myqr: () => `${P.ui.sheetHead ? P.ui.sheetHead('我的城瘾码', false) : '<h4>我的城瘾码</h4>'}<div class="pad gap12" style="align-items:center;text-align:center"><div style="width:200px;height:200px;border-radius:22px;background:#fff;display:grid;place-items:center;color:#000">${P.icon('qr', 150)}</div><div class="muted small">让朋友扫一扫，加你为好友</div><button class="btn primary" data-toast="已保存到相册">保存图片</button></div>` },
    render: ({ state }) => {
      if (state === 'signed-out') return ui.signedOut();
      if (state === 'loading') return ui.skeleton('profile');
      if (state === 'error') return ui.error({ detail: '主页没有加载出来，检查网络后重试' });
      const m = state === 'empty' ? Object.assign({}, data.me, { level: 'Lv.1 新手探索者', streak: 0, following: 0, fans: 0 }) : data.me;
      const mine = state === 'empty'
        ? ui.empty({ icon: 'ticket', title: '还没有订单和项目', detail: '去发现一个感兴趣的主题吧', action: { label: '去逛逛', on: { tab: 'publish' } } })
        : `<div class="sec"><h3>我的订单</h3><button class="link" data-push="order-list">${P.icon('chev', 16)}</button></div><div class="pcard" style="margin:0 16px;width:230px;height:140px;background-image:url(assets/fe-night.jpg)" data-push="order-detail" data-params='{"id":"o1"}'><div class="cap"><b>外滩夜行路线</b></div></div>
          <div class="sec"><h3>我的项目</h3><button class="link" data-push="my-projects">管理全部 ${P.icon('chev', 14)}</button></div>
          <div class="group">${ui.cell({ title: '外滩夜行档案', sub: '8月1日 · 已发布', on: { push: 'project-detail' } })}${ui.cell({ icon: 'sparkle', title: '视频悬赏', sub: '参与城市影像征集', on: { push: 'video-bounty' } })}</div>`;
      return `<div class="row" style="margin:6px 16px 18px;gap:14px"><div style="position:relative" data-push="profile-edit"><img class="avatar" src="${m.avatar}" width="74" height="74" alt="头像" style="box-shadow:0 0 0 2px var(--purple)"><span class="glass-btn" style="position:absolute;right:-6px;top:-6px;min-width:26px;height:26px;padding:0">${P.icon('pencil', 12)}</span></div><div><b style="font:700 20px var(--sysd)">${m.name}</b><div class="small muted">${m.level}</div><div class="tiny muted">${P.icon('pin', 12)} ${m.city} · 连续探索 ${m.streak} 天</div></div></div>
        <div class="stat" style="margin:0 16px 18px"><div data-push="follow-list" style="cursor:pointer"><b>${m.following}</b><span>关注</span></div><div data-push="follow-list" data-params='{"tab":1}' style="cursor:pointer"><b>${m.fans}</b><span>粉丝</span></div></div>
        <div class="pad" style="margin-bottom:18px"><button class="btn primary" data-push="ticket-wallet">${P.icon('ticket', 18)}票夹</button></div>
        ${ui.seg(['我的', '成就', '帖文', '关于'], 0, 'mes')}
        ${(() => {
          const ex = P.meExtras ? P.meExtras({ state, P, ui, data }) : '';
          const iPost = ex.indexOf('<div class="sec"><h3>我的帖文'); const iAbout = ex.indexOf('<div class="group" style="margin-top:12px">');
          const achv = iPost > 0 ? ex.slice(0, iPost) : (state === 'empty' ? ex : ex);
          const posts = iPost > 0 ? ex.slice(iPost, iAbout > 0 ? iAbout : undefined) : '';
          const about = iAbout > 0 ? ex.slice(iAbout) : '';
          return ui.pane('mes', 0, mine)
            + ui.pane('mes', 1, `<div style="height:12px"></div>${achv}<div class="group" style="margin-top:12px">${ui.cell({ icon: 'route', title: '本月足迹', sub: '23 km · 光顾 4 家独立小店 · 发现 12 个建筑年份', on: { push: 'impact-month' } })}${ui.cell({ icon: 'medal', title: '城市点亮 12%', sub: '上海 · 已点亮 38 个街区', on: { push: 'roam-passport' } })}${ui.cell({ icon: 'star', title: '徽章墙', sub: '已获得 6 枚', on: { push: 'badges' } })}${ui.cell({ icon: 'sparkle', title: '成长中心', sub: '等级、经验与连续探索', on: { push: 'growth' } })}</div>`)
            + ui.pane('mes', 2, (() => { // owner 12-12: drafts + published posts in full, right here; no composing from 我的
              if (state === 'empty') return ui.empty({ icon: 'bubble', title: '还没有帖文和草稿', detail: '在帖文里发布后，会出现在这里' });
              const T = P.thread; const me = data.me;
              const mineP = T ? T.all().filter((x) => x.mine) : [];
              const pubs = (mineP.length >= 2 ? mineP : (T ? T.all().slice(0, 3).map((x) => Object.assign({}, x, { who: me.name, mine: true, face: me.avatar })) : []));
              const drafts = `<div class="sec me-sec"><h3>草稿<span>2</span></h3></div><div class="group">${ui.cell({ icon: 'pencil', title: '外滩夜行 · 第三站的灯', sub: '草稿 · 昨天 22:14 · 2 张图', on: { push: 'post-compose' } })}${ui.cell({ icon: 'pencil', title: '周末胶片散步记录', sub: '草稿 · 12月8日', on: { push: 'post-compose' } })}</div>`;
              return `${drafts}<div class="sec me-sec"><h3>已发布<span>${pubs.length}</span></h3></div><div class="me-posts">${pubs.map((x) => T.post(x)).join('')}</div>`;
            })())
            + ui.pane('mes', 3, `<div style="height:12px"></div><div class="group">${ui.cell({ title: '个人简介', sub: '喜欢在城市里慢慢走的人。', on: { push: 'profile-edit' } })}${ui.cell({ title: '常驻城市', value: data.me.city || '上海', on: { push: 'city-picker' } })}${ui.cell({ title: '加入城瘾', value: '2026 年 8 月', chev: false })}</div>${about}`);
        })()}`;
    },
  });

  P.page({
    id: 'channel', title: '频道', area: '核心', route: null,
    states: ['normal', 'empty', 'signed-out'],
    nav: { left: '<span></span>', right: [{ icon: 'plus', label: '新建', on: { asheet: { items: [{ t: '新建群聊', push: 'channel-create' }, { t: '扫一扫加入', toast: '打开扫码' }] } } }] },
    render: ({ state }) => {
      if (state === 'signed-out') return ui.signedOut({ detail: '登录后查看俱乐部频道和消息' });
      if (state === 'empty') return `<div class="searchf">${P.icon('search', 16)}搜索频道和消息</div>${ui.empty({ icon: 'bubble', title: '还没有频道', detail: '加入俱乐部后，这里会出现俱乐部频道', action: { label: '去发现俱乐部', on: { tab: 'clubs' } } })}`;
      const rows = [['夜', '#2F5E3A', '外滩夜行俱乐部', '21:04', '群主：今晚 19:30 老码头集合', 3], ['摄', '#3A4C7A', '苏州河摄影社', '昨天', '阿柚：第二站的照片已上传', 0], ['圣', '#7A3A3A', '圣诞颂歌 · 城市夜游', '周一', '活动通知：线索更新', 1], ['印', '#555', '城瘾官方', '12月8日', '新的城市主题上线了', 0]];
      return `<div class="searchf" style="margin-bottom:8px">${P.icon('search', 16)}<input placeholder="搜索频道和消息" aria-label="搜索频道"></div>${rows.map(([a, c, n, t, m, u]) => `<div class="lrow" data-push="channel-chat" data-params='{"name":"${n}"}'><span style="width:46px;height:46px;border-radius:12px;background:${c};display:grid;place-items:center;font:700 17px var(--sysd);flex:0 0 auto">${a}</span><div class="tx"><div class="between"><b>${n}</b><span class="tiny faint">${t}</span></div><div class="between"><span class="s">${m}</span>${u ? `<span class="badge">${u}</span>` : ''}</div></div></div>`).join('')}`;
    },
  });

  P.page({
    id: 'login', title: '登录', area: '核心', route: '/pages/login/index',
    // K02 (v1 adults only): the first sign-in on a device asks once, in a centred alert (type A), before any channel.
    states: ['normal', 'age-gate', 'age-declined', 'submitting', 'error'],
    nav: { title: '' },
    bind: (root, ctx) => {
      if (ctx.state !== 'age-gate') return;
      P.openDialog({ title: '你已年满 18 周岁吗？', msg: '城瘾目前只面向 18 周岁及以上的用户。', ok: '已满 18 周岁', cancel: '未满 18 周岁', then: { state: 'normal' } });
      const no = document.querySelector('#dialog [data-close]');
      if (no) no.addEventListener('click', () => setTimeout(() => P.nav.setState('age-declined'), 0), { once: true });
    },
    render: ({ state }) => state === 'age-declined'
      ? ui.empty({ icon: 'lock', title: '暂时无法注册', detail: '城瘾目前只面向 18 周岁及以上的用户。', action: { label: '返回', on: { back: '' } } })
      : `<div class="lt">登录城瘾</div><div class="subtitle">同步你的票夹、俱乐部和城市印记</div>
      <div class="field${state === 'error' ? ' err' : ''}"><label>手机号</label><input inputmode="tel" value="${state === 'normal' ? '' : '138 0000 0000'}" placeholder="请输入手机号"><div class="hint">${state === 'error' ? '验证码错误，请重新获取' : '我们会发送 6 位验证码'}</div></div>
      <div class="field"><label>验证码</label><div class="row"><input inputmode="numeric" placeholder="6 位验证码" style="flex:1"><button class="btn secondary small" data-busy data-busy-then='{"toast":"验证码已发送"}'>获取验证码</button></div></div>
      <div class="pad gap12" style="margin-top:20px"><button class="btn primary${state === 'submitting' ? ' busy' : ''}" data-busy data-busy-then='{"tab":"me"}'>${state === 'submitting' ? '' : '登录'}</button><button class="btn secondary" data-busy data-busy-then='{"tab":"me"}'> 通过 Apple 登录</button><div class="tiny faint" style="text-align:center">登录即表示同意 <button class="link tiny" data-push="legal">用户协议</button> ${P.lang() === 'en' ? 'and' : '和'} <button class="link tiny" data-push="legal">隐私政策</button></div></div>`,
  });
})(window.Proto);
