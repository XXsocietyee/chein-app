/* owner-1219f · lane R4 · roam-journey pages on direction A 朱印 (shared layer: pages/gameplay/zzzz-r4-1219f.js).
   Every page in this folder gets the A palette pass; the pages below are rebuilt part by part (structure, data and
   words stay the mini-program's; parts come from the §7 sources, see handoff report § owner-1219f-R4):
   roam-passport (+ the 漫游 tab's 护照 segment), journey-report, roam-record, official-routes, official-route,
   poi-detail, roam-history, roam-start, journey-seats (邀请 moved to the toolbar → sheet). */
(function (P) {
  'use strict';
  const R4 = P.r4; const RJ = P.rj; if (!R4 || !RJ) return;
  const esc = P.esc; const I = P.icon; const at = P.ui.attrs; const ui = P.ui;
  R4.IDS.forEach((id) => { if (P.pages[id]) R4.wrap(id); });
  R4.sheets();
  const rebuild = (id, states, fn) => R4.rebuild(id, states, (ctx, prev) => RJ.X(fn(ctx, prev)));

  const PA = (n) => 'assets/roam-journey/passport/' + n;
  /* the passport's seal book: places you have stamped in Shanghai (glyph = the seal carved for that place) */
  const BOOK = [
    ['源', '外滩源', 'p2'], ['邮', '邮政大楼'], ['湾', '苏河湾'], ['渡', '外白渡桥'], ['仓', '四行仓库'], ['园', '豫园'], ['庙', '城隍庙'],
    ['书', '苏州河书店', 'p5'], ['门', '老门柱', 'p3'], ['楼', '和平饭店'], ['乍', '乍浦路桥'], ['香', '香港路'],
  ];
  const EARNED = 7;

  /* ======================= roam-passport (and the 漫游 tab's 护照 segment) ======================= */
  const rp = P.roamPassport; const PP = P.roamPassportData;
  P.roamPassport = function (ctx, opts) {
    const state = (opts && opts.state) || (ctx && ctx.state) || 'normal';
    const guest = state === 'guest' || state === 'signed-out';
    if (!PP) return rp ? rp(ctx, opts) : '';
    if (state === 'loading') return `<div class="r4-pp" aria-busy="true"><div class="sk" style="height:236px;margin:6px 20px 24px;border-radius:26px"></div>${R4.stats([{ v: '—', l: '漫游' }, { v: '—', l: '公里' }, { v: '—', l: '探店' }], { cols: 3 })}</div>`;
    if (state === 'error') return ui.error({ title: '护照暂时打不开', on: { busy: '', 'busy-then': { state: 'normal' } } });
    if (guest) return ui.signedOut({ title: '登录后查看你的护照', detail: '' });
    const s = PP.summary;
    let html = '<div class="r4-pp">';
    if (state === 'mist') {
      const m = PP.mist;
      html += `<div class="r4-ppm"><span class="r4-kick">城市迷雾</span><div class="r4-ppbig"><b>${m.pct}</b><i>%</i></div><span class="r4-ppline">上海 · 38 / 316 格</span></div>
        ${R4.list(m.districts.map(([n, f, t]) => ({ t: n, s: null, v: Math.round(f * 100) + '%', dot: [f > 0.3 ? 'var(--r4-accent)' : f > 0.1 ? 'var(--r4-gold)' : 'var(--r4-ink3)', t], on: { push: 'roam-map' } })), { h: '街区' })}
        ${R4.list(m.riddles.map((d, i) => ({ t: d.text, seal: d.tag, sealState: d.done ? 'on' : i === 1 ? 'next' : 'todo', s: d.done ? '已解开' : '去找找', on: d.done ? { toast: '这道谜已经解开了' } : { push: 'roam-start' } })), { h: '今天的信 · 三选一' })}`;
    } else {
      const next = BOOK[EARNED];
      html += `<div class="r4-book">
          <div class="r4-bookhd"><div><span class="r4-kick">上海 · 探索者</span><b class="r4t">城市护照</b></div><span class="r4-bookn"><b>${EARNED}</b> / ${BOOK.length}</span></div>
          <div class="r4-bookgrid r4-stamp">${BOOK.map(([g, n, poi], i) => `<button class="r4-bk" type="button"${at(i < EARNED ? (poi ? { push: 'poi-detail', params: { id: poi } } : { toast: n + ' · 已盖印' }) : i === EARNED ? { push: 'roam-start' } : { toast: n + ' · 还没去过' })} aria-label="${esc(n + (i < EARNED ? ' · 已盖印' : i === EARNED ? ' · 下一枚' : ' · 未盖'))}">${R4.seal(g, { size: 42, state: i < EARNED ? 'on' : i === EARNED ? 'next' : 'todo' })}<em>${esc(n)}</em></button>`).join('')}</div>
          <button class="r4-booknext" type="button"${at({ push: 'roam-start' })}><span>下一枚 · ${esc(next[1])}</span><span class="r4-dw">1.2 km${I('chev', 12)}</span></button>
        </div>
        ${R4.stats([{ v: String(s.trips), l: '次漫游', on: { push: 'roam-history' } }, { v: (s.distanceM / 1000).toFixed(1), u: 'km', l: '公里', on: { push: 'roam-history' } }, { v: String(s.shops), l: '家店', on: { push: 'roam-nearby' } }, { v: String(s.days), l: '活跃日', on: { push: 'tools-monthly-recap' } }], { cols: 4, cls: 'r4-ppst' })}
        ${R4.list([
          { t: '漫游记录', img: PA('history.png'), v: s.trips + ' 次', on: { push: 'roam-history' } },
          { t: '集邮册', img: PA('stamp.png'), v: PP.stamps + ' 张', on: { push: 'p3-stamp-album' } },
          { t: '探索目标', img: PA('goals.png'), v: '2 / 5', on: { push: 'tools-goals' } },
        ], { h: '我的', cls: 'r4-ppl' })}
        ${R4.sec('去走走')}
        <div class="r4-pptrips">${PP.plays.map((p) => `<button class="r4-trip" type="button"${at(p.key === 'event' ? { push: 'official-detail' } : p.key === 'routes' ? { push: 'official-routes' } : { push: 'roam-nearby' })} aria-label="${esc(p.title)}"><span class="r4-stamp-frame"><div style="background-image:url(${p.cover})"></div></span><b>${esc(p.title)}</b><span>${esc(p.sub)}</span></button>`).join('')}</div>`;
    }
    return html + '<div style="height:40px"></div></div>';
  };
  /* ======================= journey-report (本局战报 · run finished) ======================= */
  const STOPS = [['码', '老码头', '解谜', 180, '19:32'], ['源', '外滩源', '拍照', 150, '19:58'], ['门', '老门柱', '观察', 120, '20:11'], ['咖', '河畔咖啡', '到店', 160, '20:40'], ['豆', '巷口豆浆', '解谜', 145, '20:58'], ['铺', '十六铺', '终点', 150, '21:14']];
  rebuild('journey-report', ['normal', 'in-progress', 'legacy'], ({ state }) => {
    const prog = state === 'in-progress'; const legacy = state === 'legacy';
    const done = prog ? 3 : 6;
    return `<i class="gp-rp" hidden></i><div class="r4-pad-top"></div>
      ${R4.moment(prog ? '第 4 站 · 进行中' : '六站全印', '外滩夜行 · 圣诞颂歌 · 12月10日')}
      <div class="r4-card r4-stamp" style="margin-top:20px">${R4.sealRow(STOPS.map((x) => [x[0], x[1]]), done, { size: 40, label: '节点' })}</div>
      <div style="height:26px"></div>
      ${R4.stats([{ v: prog ? '—' : '1:42', l: '用时' }, { v: prog ? '420' : '905', l: '解谜分' }, { v: prog ? '—' : '3', u: prog ? '' : '名', l: prog ? '名次' : '共 128 人', on: prog ? null : { sheet: 'rank' } }], { cols: 3, cls: 'big' })}
      ${R4.list([
        { t: '名次', v: prog ? '—' : '第 3 名', on: prog ? null : { sheet: 'rank' } },
        { t: '提示扣减', v: '−30 分' },
        legacy ? null : { t: '主题背包', v: '2 件道具 · 1 张券', on: { toast: '主题背包 · 2 件道具 · 1 张券' } },
        legacy ? null : { t: '本局回忆', v: '3 条', on: { sheet: 'memory' } },
        { t: '同行席位', v: '3 人', on: { push: 'journey-seats' } },
      ].filter(Boolean), { h: '本局' })}
      ${R4.list(STOPS.slice(0, done).map(([g, n, k, pts, t], i) => ({ t: n, seal: g, s: k + ' · ' + t, v: '+' + pts, on: i < 2 ? { sheet: 'nodephoto' } : { toast: n + ' · ' + k } })), { h: '节点' })}
      <div style="height:110px"></div>
      <div class="r4-cta">${prog ? '<button class="btn secondary" data-busy data-busy-then=\'{"toast":"已是最新结果"}\'>刷新结果</button>' : '<div class="row" style="gap:12px"><button class="btn secondary" style="flex:1" data-push="journey-settle">结算</button><button class="btn primary" style="flex:1" data-sheet="share">分享</button></div>'}</div>`;
  });
  const jrBind = P.pages['journey-report'].bind;
  P.pages['journey-report'].bind = (root, ctx) => { if (jrBind) jrBind(root, ctx); if (['normal', 'legacy'].includes(ctx.state)) R4.stampIn(root); };
  P.pages['journey-report'].nav = { title: '本局战报', right: [{ icon: 'share', label: '分享', on: { sheet: 'share' } }] };

  /* ======================= roam-record (本次漫游) ======================= */
  const PLACE_G = { p1: '咖', p2: '源', p3: '门', p4: '豆', p5: '书', p6: '照' };
  rebuild('roam-record', ['normal', 'no-track', 'server-fact', 'no-places', 'no-rewards', 'share-drawing', 'share-no-track', 'share-private', 'share-nolink', 'share-fail', 'share-unmade', 'share-denied'], ({ state, params }) => {
    const s = RJ.sessions.find((x) => x.ts === params.ts) || RJ.sessions[0];
    const noRoute = state === 'no-track' || state === 'server-fact';
    const medals = state === 'no-rewards' ? [] : s.medals;
    const placeIds = state === 'no-places' ? [] : ['p1', 'p2', 'p3'].slice(0, Math.max(1, s.shops));
    const map = noRoute
      ? `<div class="r4-card r4-nomap">${I('route', 22)}<b>${state === 'server-fact' ? '仅平台记录' : '没有连续轨迹'}</b></div>`
      : `<div class="r4-map">${RJ.map({ route: s.route, walked: 1, lit: RJ.litBy([s.route]), pins: ['p1', 'p2', 'p3'], pinSheet: 'rjpoi', viewBox: '20 200 360 420', par: 'xMidYMid slice' })}<button class="r4-mapbtn" data-rjact="replay" aria-label="回放路线">${I('play', 14)}回放</button><div class="roam-journey-track" style="display:none"><div class="roam-journey-fill"></div></div><span data-h="rp" hidden></span></div>`;
    return `${R4.moment(s.title, s.dateFull + ' · ' + s.start + ' 出发')}
      <div style="height:18px"></div>${map}<div style="height:24px"></div>
      ${R4.stats([{ v: s.km, u: 'km', l: '距离' }, { v: s.time, l: '用时' }, { v: s.pct + '%', l: '探索度' }, { v: String(s.shops), l: '探店' }, { v: String(s.foot), l: '到达' }, { v: String(s.stamps), l: '印章' }], { cols: 3 })}
      ${placeIds.length ? R4.list(placeIds.map((id) => { const p = RJ.poi(id); return { t: p.name, seal: PLACE_G[id] || p.name[0], s: p.kind + ' · 已点亮', on: { push: 'poi-detail', params: { id } } }; }), { h: '点亮的地点' }) : `<div class="r4-gh">点亮的地点</div><div class="r4-list"><div class="r4-row"><span class="r4-rt"><span>这次没有点亮新地点</span></span></div></div>`}
      ${medals.length ? R4.list(medals.map((m) => ({ t: m, seal: '行', sealState: 'gold', s: '成就 · 一次漫游超过 3 公里', on: { push: 'p3-badge-wall' } })), { h: '解锁奖励' }) : `<div class="r4-gh">解锁奖励</div><div class="r4-list"><div class="r4-row"><span class="r4-rt"><span>这次没有解锁新奖励</span></span></div></div>`}
      <div style="height:${state === 'server-fact' ? 40 : 110}px"></div>
      ${state === 'server-fact' ? '' : '<div class="r4-cta"><button class="btn primary" data-sheet="sharecard">分享足迹卡</button></div>'}`;
  });
  P.pages['roam-record'].nav = { title: '本次漫游', right: [{ icon: 'share', label: '分享', on: { sheet: 'sharecard' } }] };

  /* ======================= official-routes / official-route ======================= */
  const ROUTES = [
    { id: 'xmas', kind: 'topic', name: '圣诞寻树', meta: '10 座城 · 88 棵树', cover: 'assets/xcx/route-xmas.jpg' },
    { id: '1', kind: 'preset', name: '外滩夜线', meta: '上海 · 2.4 公里 · 2 小时', glyph: '滩' },
    { id: 'wukang', kind: 'preset', name: '武康路文艺线', meta: '上海 · 1.8 公里 · 1 小时 30 分', glyph: '文' },
    { id: 'yuyuan', kind: 'preset', name: '豫园老城线', meta: '上海 · 1.5 公里 · 1 小时 20 分', glyph: '园' },
    { id: 'winter', kind: 'topic', name: '末日寒冬', meta: '上海', cover: 'assets/xcx/route-winter.jpg' },
    { id: 'grad', kind: 'topic', name: '毕业清仓', meta: '厦门', cover: 'assets/xcx/route-grad.jpg' },
    { id: 'band', kind: 'topic', name: '乐队重聚', meta: '西安', cover: 'assets/xcx/route-band.jpg' },
    { id: 'cat', kind: 'topic', name: '一猫三主', meta: '上海', cover: 'assets/xcx/route-cat.jpg' },
    { id: 'mask', kind: 'topic', name: '冒牌货', meta: '上海', cover: 'assets/xcx/route-mask.jpg' },
  ];
  rebuild('official-routes', ['normal'], () => {
    const topics = ROUTES.filter((r) => r.kind === 'topic'); const presets = ROUTES.filter((r) => r.kind === 'preset');
    return `${RJ.lt('官方线路')}
      <div class="r4-stamps">${topics.slice(0, 4).map((r) => `<button class="r4-stampc" type="button"${at({ push: 'topic-detail', params: { id: r.id } })} aria-label="${esc(r.name)}"><span class="r4-stamp-frame"><div style="background-image:url(${r.cover})"></div></span><b>${esc(r.name)}</b><span>${esc(r.meta)}</span></button>`).join('')}</div>
      ${R4.list(presets.map((r) => ({ t: r.name, seal: r.glyph, sealState: 'todo', s: r.meta, tall: true, on: { push: 'official-route', params: { id: r.id } } })), { h: '城市线路' })}
      ${R4.list(topics.slice(4).map((r) => ({ t: r.name, img: r.cover, s: r.meta + ' · 主题', tall: true, on: { push: 'topic-detail', params: { id: r.id } } })), { h: '更多主题' })}
      <div style="height:40px"></div>`;
  });
  const NODES1 = [['台', '外滩观景台', '中山东一路', '30 分钟'], ['桥', '外白渡桥', '中山东一路北端', '25 分钟'], ['珠', '东方明珠对岸', '中山东二路', '30 分钟'], ['铺', '十六铺码头', '中山东二路 501 号', '35 分钟']];
  rebuild('official-route', ['normal', 'no-nodes'], ({ state, params }) => {
    const id = (params && params.id) || '1';
    const r = ROUTES.find((x) => x.id === id && x.kind === 'preset');
    if (!r) return `${RJ.lt('线路详情')}${ui.empty({ icon: 'route', title: '这条线路不存在或已下架', action: { label: '看看其他线路', on: { back: '' } } })}`;
    const nodes = state === 'no-nodes' || id !== '1' ? [] : NODES1;
    return `${R4.moment(r.name, '官方线路 · 上海')}
      <div style="height:18px"></div>
      <div class="r4-map sm">${RJ.map({ route: 'live', walked: 0, lit: RJ.litBy(['live']), pins: ['p1', 'p2', 'p3'], pinSheet: 'rjpoi', viewBox: '20 200 360 420', par: 'xMidYMid slice' })}</div>
      <div style="height:22px"></div>
      ${R4.stats([{ v: r.meta.match(/([\d.]+) 公里/)[1], u: 'km', l: '距离' }, { v: r.meta.replace(/.*公里 · /, '').replace(' 小时 ', ':').replace(' 小时', ':00').replace(' 分', ''), l: '时长' }, { v: String(nodes.length || '—'), l: '站点' }], { cols: 3 })}
      ${nodes.length ? `${R4.list(nodes.map(([g, n, a, st]) => ({ t: n, seal: g, sealState: 'todo', s: a, v: st, on: { asheet: { title: '导航到' + n, items: [{ t: '苹果地图', toast: '打开苹果地图' }, { t: '高德地图', toast: '打开高德地图' }] } } })), { h: '站点' })}` : `<div class="r4-gh">站点</div>${ui.empty({ icon: 'pin', title: '这条线路还没有站点' })}`}
      <div style="height:110px"></div>
      <div class="r4-cta"><button class="btn primary"${at({ push: 'roam-start' })}>沿这条线路漫游</button></div>`;
  });
  P.pages['official-route'].nav = { title: '', right: [{ icon: 'share', label: '分享', on: { sheet: 'share' } }] };

  /* ======================= roam-history (漫游记录) ======================= */
  const HIST = [
    { ts: 's1', month: '2026年10月', title: '城市漫游', date: '10月29日 周四', km: '0.0', shops: '0', time: '0:02' },
    { ts: 's2', title: '城市漫游', date: '10月22日 周四', km: '0.1', shops: '0', time: '97:04' },
    { ts: 's3', month: '2026年8月', title: '城市漫游', date: '8月20日 周四', km: '0.0', shops: '—', time: '0:00' },
  ];
  rebuild('roam-history', ['normal', 'partial', 'local', 'more'], ({ state }) => {
    const groups = []; HIST.forEach((h) => { if (h.month) groups.push({ m: h.month, rows: [] }); groups[groups.length - 1].rows.push(h); });
    return `${RJ.lt('漫游记录')}
      ${state === 'partial' ? `<div class="banner err" role="button" data-state="normal">${I('warn', 16)}部分记录没读到 · 轻点重试</div>` : ''}
      ${state === 'local' ? `<div class="banner">${I('info', 16)}本机补充记录暂时无法读取</div>` : ''}
      ${R4.stats([{ v: '0.1', u: 'km', l: '总距离' }, { v: '3', l: '次漫游' }, { v: '97:07', l: '用时' }], { cols: 3, cls: 'big' })}
      <div class="r4-tools">${[['calendar', '那年今日', 'tools-anniversary'], ['filter', '月度回顾', 'tools-monthly-recap'], ['down', '导出', 'tools-export']].map(([ic, t, id]) => `<button type="button"${at({ push: id })}>${I(ic, 16)}${t}</button>`).join('')}</div>
      ${groups.map((g) => R4.list(g.rows.map((h) => ({ t: h.title, ic: 'route', s: h.date, v: h.km + ' km · ' + h.time, tall: true, on: { push: 'roam-record', params: { ts: h.ts } } })), { h: g.m })).join('')}
      ${state === 'more' ? `<div class="r4-gf" style="text-align:center;margin-top:16px"><button class="r4-more" data-rjact="moreRuns">加载更多</button></div>` : ''}
      <div style="height:40px"></div>`;
  });

  /* ======================= poi-detail (据点详情) ======================= */
  rebuild('poi-detail', ['normal', 'completed', 'pending', 'merchant-error', 'review-fail'], ({ state, params }) => {
    const p = RJ.poi(params.id || 'p1');
    const done = state === 'completed' || state === 'review-fail'; const pending = state === 'pending';
    const gal = RJ.covers.slice(0, 4);
    const navs = { title: '导航到' + p.name, items: [{ t: '苹果地图', toast: '打开苹果地图' }, { t: '高德地图', toast: '打开高德地图' }, { t: '腾讯地图', toast: '打开腾讯地图' }] };
    return `${state === 'review-fail' ? '<div class="banner err" style="margin-top:110px">评价没有发出去 · 请重试</div>' : ''}
      ${state === 'merchant-error' ? '<div style="height:110px"></div>' : `<div class="r4-hero" style="background-image:url(${gal[0]})" data-sheet="photo" role="button" aria-label="查看照片"></div>`}
      <div class="r4-poihd"><div style="min-width:0"><h1>${esc(p.name)}</h1>${R4.dot('var(--r4-jade)', '营业中 · 10:00–22:00')}<span class="r4-poisub">${esc(p.kind)} · 城市据点 · 第 12 号</span></div>${R4.seal(PLACE_G[p.id] || p.name[0], { size: 56, state: done ? 'on' : 'todo', label: done ? '已盖印' : '完成挑战盖印' })}</div>
      <div class="r4-acts"><button type="button" data-rjact="fav">${I('heart', 18)}<span>收藏</span></button><button type="button"${at({ asheet: navs })}>${I('pin', 18)}<span>导航</span></button><button type="button"${at({ push: 'city-stamp', pstate: 'cam' })}>${I('camera', 18)}<span>投一张</span></button><button type="button"${at({ sheet: 'review' })}>${I('star', 18)}<span>评价</span></button></div>
      <button class="r4-chal" type="button"${at(done || pending ? { toast: done ? '地点挑战已完成' : '结果待确认' } : { sheet: 'challenge' })}><span class="r4-kick">地点挑战 · 到店互动</span><b>河边的那杯咖啡</b><span>拍照 · 观察题 · 领 5 元券</span>${done ? R4.dot('var(--r4-jade)', '已完成 · 勋章已收进收藏') : pending ? R4.dot('var(--orange)', '结果待确认') : R4.dot('var(--r4-accent)', '未完成')}</button>
      ${pending ? `<div class="row" style="gap:10px;margin:12px 20px 0"><button class="btn secondary" style="height:44px;flex:1" data-busy data-busy-then='{"toast":"仍在确认中"}'>查询状态</button><button class="btn secondary" style="height:44px;flex:1" data-busy data-busy-then='{"state":"normal"}'>重新核验</button></div>` : ''}
      ${R4.sec('店铺相册')}
      <div class="r4-gal">${gal.map((g, i) => `<button type="button" style="background-image:url(${g})"${at({ sheet: 'photo' })} aria-label="照片 ${i + 1}"></button>`).join('')}</div>
      ${state === 'merchant-error' ? `<div class="banner err" style="margin-top:24px" role="button" data-busy data-busy-then='{"state":"normal"}'>${I('warn', 16)}商家信息没读到 · 轻点重试</div>` : R4.list([
        { t: '招牌 · 手冲苏州河拼配', img: RJ.covers[2], s: '每日限量 20 杯', on: { sheet: 'featured' } },
        { t: '品类', v: '咖啡 · 轻食' },
        { t: '收费', v: '到店消费' },
        { t: '地址', v: '南苏州路 1295 号', on: { asheet: navs } },
      ], { h: '店铺' })}
      ${R4.sec('玩家评价', { t: '4.8 · 12 条', on: { toast: '全部评价' } })}
      <div class="r4-list">${[['阿柚', 5, '窗边的位置太好了，题目也有意思。'], ['探索者', 4, '豆子很新鲜，勋章做得很可爱。', 1]].map(([n, r, c, mine]) => `<div class="r4-row r4-rev"><img src="${RJ.memoji[mine ? 1 : 0]}" alt="" class="r4-rav"><span class="r4-rt"><b>${n}</b><span class="r4-stars">${'★'.repeat(r)}<i>${'★'.repeat(5 - r)}</i></span><p>${c}</p></span>${mine ? `<button class="r4-more" aria-label="删除我的评价"${at({ dialog: { title: '删除我的评价？', ok: '删除', danger: true, then: { toast: '评价已删除' } } })}>${I('trash', 16)}</button>` : ''}</div>`).join('')}</div>
      <div style="height:110px"></div>
      <div class="r4-cta"><div class="row" style="gap:12px"><button class="btn secondary" style="flex:1"${at({ asheet: navs })}>导航</button><button class="btn primary" style="flex:1.4"${done || pending ? ' disabled' : ''} data-sheet="challenge">${done ? '挑战已完成' : pending ? '结果待确认' : '开始挑战'}</button></div></div>`;
  });

  /* ======================= roam-start (开始漫游) ======================= */
  rebuild('roam-start', ['normal', 'no-permission', 'in-progress', 'offline'], ({ state, params }) => {
    const t = (P.data.topics || []).find((x) => x.id === params.id);
    const noperm = state === 'no-permission';
    const routes = [['live', t ? t.title : '外滩源一小圈', '3.2 km · 约 1 小时 · 4 个据点', '源'], ['free', '自由漫游', '走到哪亮到哪', '游'], ['r1', '老城慢行', '官方线路 · 4 km · 1 小时 30 分', '老']];
    return `${RJ.lt('开始漫游', '上海 · 12月11日 · 多云 9°')}
      ${state === 'offline' ? `<div class="banner">${I('wifioff', 16)}离线 · 轨迹先存在本机</div>` : ''}
      ${state === 'in-progress' ? `<div class="banner info" role="button"${at({ push: 'roam-session' })}>${I('route', 16)}上一次漫游还没结束 · 已走 1.4 km</div>` : ''}
      <div class="r4-map">${RJ.map({ route: 'live', walked: 0, pins: ['p1', 'p2', 'p3', 'p4'], pinSheet: 'rjpoi', lit: RJ.litBy(['c']), viewBox: '40 230 320 470', par: 'xMidYMid slice' })}</div>
      <div class="r4-gh">路线</div>
      <div class="r4-list" data-pickgroup>${routes.map(([k, n, s, g], i) => `<button type="button" class="r4-row tall r4-pick${i === 0 ? ' on' : ''}" data-rjact="pick" aria-pressed="${i === 0}">${R4.seal(g, { size: 36, state: i === 0 ? 'on' : 'todo' })}<span class="r4-rt"><b>${esc(n)}</b><span>${esc(s)}</span></span><span class="r4-ck">${I('check', 18)}</span></button>`).join('')}</div>
      <div class="r4-gh">设置</div>
      <div class="group" style="margin-top:0">${ui.cell({ title: '记录轨迹', toggle: true })}${ui.cell({ title: '到达据点时提醒', toggle: true })}${ui.cell({ title: '允许后台定位', toggle: false })}</div>
      <div class="r4-gh">出发前</div>
      <div class="group" style="margin-top:0">${ui.cell({ icon: 'pin', title: '定位', value: noperm ? '未开启' : '已开启', tint: noperm ? '#FF453A' : '#2F7A64', on: noperm ? { dialog: { title: '允许城瘾使用你的位置？', msg: '用来点亮你走过的街区', ok: '允许', then: { state: 'normal' } } } : { toast: '定位已开启' } })}${ui.cell({ icon: 'warn', title: '安全提示', on: { sheet: 'safety' } })}</div>
      <div style="height:120px"></div>
      <div class="r4-cta"><button class="btn primary"${noperm ? ' disabled' : ''} data-busy data-busy-then='{"push":"roam-session"}'>${I('play', 18)}开始漫游</button></div>`;
  });
  RJ.act('pick', (t) => { const g = t.closest('[data-pickgroup]'); if (!g) return; g.querySelectorAll('[data-rjact="pick"]').forEach((x) => { const on = x === t; x.classList.toggle('on', on); x.setAttribute('aria-pressed', String(on)); const s = x.querySelector('.r4-seal'); if (s) s.className = 'r4-seal ' + (on ? 'on' : 'todo'); }); P.haptic && P.haptic('selection'); });

  /* ======================= journey-seats (开局大厅): no 邀请 in content — toolbar + opens the send sheet ======================= */
  const js = P.pages['journey-seats'];
  if (js) {
    const n0 = js.nav;
    js.nav = (ctx) => { const n = typeof n0 === 'function' ? n0(ctx) : (n0 || {}); return Object.assign({}, n, { right: [{ icon: 'plus', label: '邀请同行', on: { sheet: 'invite' } }].concat((n.right || []).filter((b) => b.icon !== 'plus')) }); };
    const r0 = js.render;
    js.render = (ctx) => r0(ctx).replace(/<button[^>]*>\s*邀请\s*<\/button>/g, '').replace(/<a[^>]*>\s*邀请\s*<\/a>/g, '').replace(/(<span[^>]*class="[^"]*link[^"]*"[^>]*>)\s*邀请\s*(<\/span>)/g, '');
  }

  /* ======================= journey-settle (结算): no step dots; the result is the seal ======================= */
  const jsd = P.pages['journey-settle'];
  if (jsd) {
    const r0 = jsd.render;
    jsd.render = (ctx) => r0(ctx).replace(/<div class="roam-journey-dots">(?:<i[^>]*><\/i>)*<\/div>/, '');
  }
  rebuild('journey-settle', ['normal'], () => `<i class="gp-rp" hidden></i>
      <div class="r4-settle r4-stamp">${R4.seal('印', { size: 96, state: 'on', label: '已通关' }).replace('r4-seal on', 'r4-seal on r4-stamp-one')}</div>
      ${R4.moment('外滩夜行 · 圣诞颂歌', '已通关 · 12月10日')}
      <div style="height:22px"></div>
      ${R4.stats([{ v: '905', l: '分数' }, { v: '6/6', l: '节点' }, { v: '3', u: '名', l: '本关', on: { state: 'rank' } }], { cols: 3, cls: 'big' })}
      ${R4.list([{ t: '纪念票根', img: RJ.covers[0], s: '保存或分享', on: { state: 'share' } }, { t: '排行榜', ic: 'medal', v: '第 3 名', on: { state: 'rank' } }], { h: '本局' })}
      <div style="height:120px"></div>
      <div class="r4-cta"><button class="btn primary" data-state="rate">评价与分享</button><div class="row" style="justify-content:center;margin-top:6px"><button class="r4-more" data-back>完成</button></div></div>`);
  if (jsd) { const b1 = jsd.bind; jsd.bind = (root, ctx) => { if (b1) b1(root, ctx); if (ctx.state === 'normal') R4.stampIn(root); }; }

  /* ======================= 漫游 tab · 护照 segment: same passport as roam-passport ======================= */
  const rr = P.pages.roam;
  if (rr) {
    const b0 = rr.bind;
    rr.bind = (root, ctx) => {
      if (b0) b0(root, ctx);
      if (ctx.state === 'passport' || ctx.state === 'signed-out') {
        const box = root.querySelector('.xcx-pass'); if (!box) return;
        box.classList.add('r4-xpass'); box.innerHTML = P.roamPassport(ctx, { state: ctx.state === 'signed-out' ? 'guest' : 'normal' });
        R4.stampIn(box);
      }
    };
  }

  /* ---------------- CSS for the rebuilt parts ---------------- */
  const css = `
.r4-pp{padding-top:4px}
.r4-settle{display:flex;justify-content:center;margin:18px 0 22px}
/* 收集册 勋章 / 邮票 / 藏品 → segmented control (Picker .segmented) */
.screen.r4s .roam-journey-ahseg{display:flex;background:var(--r4-seg);border-radius:10px;padding:2px;gap:0;min-width:228px;height:34px}
.screen.r4s .roam-journey-ahchip{flex:1;height:30px;min-width:72px;border:0;border-radius:8px;background:none;color:var(--r4-ink);font:500 14px var(--sys);padding:0 12px}
.screen.r4s .roam-journey-ahchip.on{background:var(--r4-thumb);font-weight:600;box-shadow:0 3px 8px rgba(0,0,0,.18)}
.r4-xpass{padding-top:8px!important}
.r4-xpass .r4-book{margin-left:16px;margin-right:16px}
.r4-book{margin:6px 20px 0;padding:20px 18px 6px;border-radius:26px;background:var(--r4-card);position:relative}
.r4-bookhd{display:flex;align-items:flex-end;justify-content:space-between;gap:12px;margin-bottom:16px}
.r4-bookhd b{display:block;margin-top:2px;font-size:28px;line-height:1.15;color:var(--r4-ink)}
.r4-bookn{font:600 15px var(--sysd);color:var(--r4-ink2);white-space:nowrap}
.r4-bookn b{display:inline;font:700 22px var(--sysd);color:var(--r4-accent);margin:0}
.r4-bookgrid{display:grid;grid-template-columns:repeat(6,minmax(0,1fr));gap:14px 4px}
.r4-bk{border:0;background:none;padding:0;color:inherit;display:flex;flex-direction:column;align-items:center;gap:6px;min-width:0;cursor:pointer;min-height:44px}
.r4-bk em{font-style:normal;font-size:11px;color:var(--r4-ink2);max-width:100%;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.r4-booknext{display:flex;align-items:center;justify-content:space-between;width:100%;margin-top:16px;padding:14px 0 12px;border:0;border-top:.5px solid var(--r4-line);background:none;color:var(--r4-ink);font:500 15px var(--sys);cursor:pointer}
.r4-ppst{margin-top:26px}
.r4-ppst .r4-st b{font-size:26px}
.r4-ppl .r4-li.img{background-color:#FFF8EE;background-size:76%;background-repeat:no-repeat}
.r4-pptrips,.r4-stamps{display:flex;gap:14px;overflow-x:auto;padding:0 20px 6px;scroll-snap-type:x mandatory;scrollbar-width:none}
.r4-pptrips::-webkit-scrollbar,.r4-stamps::-webkit-scrollbar{display:none}
.r4-trip,.r4-stampc{flex:0 0 200px;scroll-snap-align:start;border:0;background:none;padding:0;color:inherit;text-align:left;display:flex;flex-direction:column;gap:4px;cursor:pointer}
.r4-trip .r4-stamp-frame,.r4-stampc .r4-stamp-frame{height:150px;display:block;transform:rotate(-1deg)}
.r4-trip:nth-child(2n) .r4-stamp-frame,.r4-stampc:nth-child(2n) .r4-stamp-frame{transform:rotate(1deg)}
.r4-trip b,.r4-stampc b{margin-top:10px;font:600 17px var(--sysd);color:var(--r4-ink)}
.r4-trip>span:last-child,.r4-stampc>span:last-child{font-size:14px;color:var(--r4-ink2)}
.r4-stamps{margin-top:6px}
.r4-stampc{flex-basis:150px}.r4-stampc .r4-stamp-frame{height:188px}
.r4-ppm{margin:4px 20px 0}
.r4-ppbig{display:flex;align-items:baseline;gap:2px;color:var(--r4-ink)}
.r4-ppbig b{font:700 96px/1 var(--sysd);letter-spacing:-3px;font-variant-numeric:tabular-nums}
.r4-ppbig i{font:700 40px var(--sysd);font-style:normal}
.r4-ppline{color:var(--r4-ink2);font-size:15px}
.r4-card{margin:0 20px;padding:18px 16px;border-radius:22px;background:var(--r4-card)}
.r4-pad-top{height:4px}
.r4-map{position:relative;height:220px;margin:0 20px;border-radius:22px;overflow:hidden;background:#2A231C}
.r4-map.sm{height:180px}
.r4-map>svg{width:100%;height:100%;display:block}
.r4-mapbtn{position:absolute;right:10px;bottom:10px;height:36px;padding:0 14px;border-radius:18px;border:.5px solid var(--glass-edge);background:var(--glass);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);color:var(--r4-ink);font:600 14px var(--sys);display:inline-flex;align-items:center;gap:6px;cursor:pointer}
.r4-nomap{display:flex;flex-direction:column;align-items:center;gap:8px;padding:30px 16px;color:var(--r4-ink2)}
.r4-nomap b{color:var(--r4-ink);font:600 17px var(--sysd)}
.r4-tools{display:flex;gap:10px;margin:26px 20px 0}
.r4-tools button{flex:1;height:40px;border:0;border-radius:20px;background:var(--r4-fill);color:var(--r4-ink);font:500 14px var(--sys);display:inline-flex;align-items:center;justify-content:center;gap:6px;cursor:pointer}
.r4-hero{height:280px;margin-top:0;background:center/cover #2A231C;cursor:zoom-in;position:relative}
.r4-hero::after{content:"";position:absolute;inset:auto 0 0;height:90px;background:linear-gradient(rgba(21,17,13,0),var(--r4-paper))}
.r4-poihd{display:flex;align-items:flex-start;justify-content:space-between;gap:14px;margin:-26px 20px 0;position:relative;z-index:2}
.r4-poihd h1{margin:0 0 6px;font:700 28px/1.15 var(--sysd);color:var(--r4-ink)}
.r4-poisub{display:block;margin-top:4px;font-size:14px;color:var(--r4-ink2)}
.r4-acts{display:grid;grid-template-columns:repeat(4,1fr);gap:8px;margin:22px 20px 0}
.r4-acts button{height:60px;border:0;border-radius:16px;background:var(--r4-card);color:var(--r4-ink);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;font:500 13px var(--sys);cursor:pointer}
.r4-acts button svg{color:var(--r4-accent)}
.r4-chal{display:flex;flex-direction:column;align-items:flex-start;gap:4px;width:calc(100% - 40px);margin:14px 20px 0;padding:18px;border:0;border-radius:22px;background:var(--r4-card);color:var(--r4-ink);text-align:left;cursor:pointer}
.r4-chal b{font:700 20px/1.25 var(--sysd)}
.r4-chal>span:not(.r4-kick):not(.r4-dw){font-size:15px;color:var(--r4-ink2)}
.r4-chal .r4-dw{margin-top:8px}
.r4-gal{display:grid;grid-template-columns:2fr 1fr 1fr;grid-template-rows:84px 84px;gap:6px;margin:0 20px}
.r4-gal button{border:0;border-radius:12px;background:center/cover #2A231C;cursor:zoom-in;padding:0}
.r4-gal button:first-child{grid-row:span 2;border-radius:16px}
.r4-gal button:nth-child(4){grid-column:2/4}
.r4-rev{align-items:flex-start;padding-top:14px;padding-bottom:14px}
.r4-rav{width:36px;height:36px;border-radius:50%;background:#FFF8EE;flex:0 0 auto}
.r4-rev p{margin:4px 0 0;font-size:15px;color:var(--r4-ink);white-space:normal}
.r4-stars{color:var(--r4-gold)!important;font-size:12px!important;letter-spacing:1px}
.r4-stars i{font-style:normal;color:var(--r4-line)}
.r4-pick .r4-ck{color:var(--r4-accent);opacity:0;transition:opacity .2s}
.r4-pick.on .r4-ck{opacity:1}
`;
  const st = document.createElement('style'); st.id = 'r4-1219f-rj'; st.textContent = css; document.head.appendChild(st);

  R4.en({
    '城市护照': 'City passport', '上海 · 探索者': 'Shanghai · explorer', '下一枚 · 苏州河书店': 'Next · Suzhou Creek Bookshop', '次漫游': 'roams', '家店': 'shops', '活跃日': 'active days',
    '我的': 'Mine', '去走走': 'Go explore', '城市迷雾': 'City fog', '上海 · 38 / 316 格': 'Shanghai · 38 / 316 cells', '街区': 'Districts', '今天的信 · 三选一': "Today's letter · pick one", '已解开': 'Solved', '去找找': 'Go find it',
    '六站全印': 'All six sealed', '第 4 站 · 进行中': 'Stop 4 · in progress', '外滩夜行 · 圣诞颂歌 · 12月10日': 'Bund Night Walk · A Christmas Carol · Dec 10', '解谜分': 'Puzzle points', '共 128 人': 'of 128', '名次': 'Rank', '本局': 'This run', '节点': 'Stops',
    '3 条': '3', '3 人': '3 people', '距离': 'Distance', '探索度': 'Explored', '探店': 'Shops', '到达': 'Arrived', '印章': 'Seals', '点亮的地点': 'Places lit', '解锁奖励': 'Rewards', '这次没有点亮新地点': 'No new places this time', '这次没有解锁新奖励': 'No new rewards this time', '仅平台记录': 'Platform record only', '没有连续轨迹': 'No continuous track', '回放': 'Replay',
    '城市线路': 'City routes', '更多主题': 'More themes', '站点': 'Stops', '这条线路还没有站点': 'No stops on this route yet', '沿这条线路漫游': 'Roam this route', '官方线路 · 上海': 'Official route · Shanghai', '看看其他线路': 'See other routes', '时长': 'Duration',
    '总距离': 'Total', '加载更多': 'Load more', '部分记录没读到 · 轻点重试': 'Some records did not load · tap to retry',
    '营业中 · 10:00–22:00': 'Open · 10:00–22:00', '地点挑战 · 到店互动': 'Place challenge · in store', '拍照 · 观察题 · 领 5 元券': 'Photo · observation · ¥5 coupon', '已完成 · 勋章已收进收藏': 'Done · badge collected', '未完成': 'Not done', '店铺相册': 'Photos', '店铺': 'Shop', '招牌 · 手冲苏州河拼配': 'Signature · Suzhou Creek pour-over', '每日限量 20 杯': '20 cups a day', '玩家评价': 'Reviews', '4.8 · 12 条': '4.8 · 12', '评价': 'Review', '查询状态': 'Check status', '重新核验': 'Verify again', '商家信息没读到 · 轻点重试': "Shop info didn't load · tap to retry", '收费': 'Payment', '地址': 'Address', '南苏州路 1295 号': '1295 S Suzhou Rd',
    '上海 · 12月11日 · 多云 9°': 'Shanghai · Dec 11 · cloudy 9°', '路线': 'Route', '走到哪亮到哪': 'Light up wherever you walk', '设置': 'Settings', '出发前': 'Before you go', '定位': 'Location', '离线 · 轨迹先存在本机': 'Offline · track saved on this phone', '上一次漫游还没结束 · 已走 1.4 km': 'Last roam not finished · 1.4 km walked', '用来点亮你走过的街区': 'To light up the streets you walk', '邀请同行': 'Invite',
  });
})(window.Proto);
