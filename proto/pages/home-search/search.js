/* home-search lane: search (/pages/search2/index), search-results (/pages/search2/result/index),
   search-map (/pages/searchmap/index) and city-picker (home city dropdown → native list). */
(function (P) {
  'use strict';
  const H = P.hs; const K = H.K; const hs = H.data; const a = H.attrs; const esc = P.esc; const I = P.icon;

  /* ======================= search ======================= */
  const kwBtn = (w, cls) => `<button class="${cls || ''}"${a({ hskw: w })} aria-label="搜索${esc(w)}">${esc(w)}</button>`;
  const goSearch = (kw) => {
    kw = (kw || '').trim(); if (!kw) { P.toast('请输入搜索内容'); return; }
    hs.history = [kw].concat(hs.history.filter((h) => h !== kw)).slice(0, 10);
    H.lastKeyword = kw;
    const hl = document.querySelector('[data-page="search"] [data-hss="histlist"]');
    if (hl) { hl.innerHTML = hs.history.map((h, i) => kwBtn(h, i ? '' : 'in')).join(''); hl.parentElement.hidden = false; }
    P.nav.push('search-results', { keyword: kw, auto: true }, 'loading');
  };
  H.goSearch = goSearch;
  P.page({
    id: 'search', title: '搜索', area: '首页', route: '/pages/search2/index',
    states: ['normal', 'no-history', 'no-category', 'loading', 'error'],
    refs: { normal: 'A23-search2-history', 'no-history': 'A22-search2-before', 'no-category': 'A24-search2-nocategory' },
    nav: { title: '' },
    render: ({ state, params }) => {
      if (state !== 'no-history' && !hs.history.length) hs.history = ['外滩', '夜行'];
      const hist = state === 'no-history' ? [] : hs.history;
      const cats = state === 'loading' ? `<div class="pad gap12"><div class="sk" style="height:56px"></div><div class="sk" style="height:56px"></div></div>`
        : state === 'error' ? `<div class="banner err">${I('warn', 16)}类别加载失败<button class="link" data-busy data-busy-then='{"state":"normal"}' style="margin-left:auto">重试</button></div>`
          : `<div class="${K}cats">${hs.categories.map((c) => `<button class="${K}cat" data-hscat="${esc(c.n)}" aria-label="搜索类别${esc(c.n)}"><span class="ic">${I(c.i, 18)}</span>${P.lang() === 'en' && c.n === '城市探索' ? 'Explore' : esc(c.n)}</button>`).join('')}</div>`;
      return `<div class="lt">搜索</div>
        <div class="${K}sbar"><div class="searchf">${I('search', 16)}<input data-hss="kw" enterkeyhint="search" placeholder="搜索主题、活动、店铺" value="${esc(params.keyword || '')}" aria-label="搜索"><button class="${K}sx" data-hss="clear" aria-label="清除" hidden>${I('xmark', 10)}</button></div><button class="glass-btn" data-sheet="hs-filter" data-full aria-label="筛选" style="height:40px">${I('filter', 18)}<span class="small">筛选</span></button></div>
        <div data-hss="hist"${hist.length ? '' : ' hidden'}><div class="${K}sec"><span>搜索历史</span><button data-dialog='{"title":"清空搜索历史？","msg":"只清除这台设备上最近 10 条搜索记录。","ok":"清空","danger":true,"then":{"state":"no-history"}}' aria-label="清空搜索历史">清空</button></div><div class="${K}kw" data-hss="histlist">${hist.map((h) => kwBtn(h)).join('')}</div></div>
        <div class="${K}sec"><span>推荐搜索</span></div><div class="${K}kw">${hs.hot.map((h) => kwBtn(h)).join('')}</div>
        ${state === 'no-category' ? '' : `<div class="${K}sec"><span>类别</span></div>${cats}`}
        <div class="${K}mapbtn"><button class="btn secondary" data-push="search-map">${I('gps', 16)} 在地图上找</button></div>`;
    },
    bind: (root, ctx) => {
      if (ctx.state === 'no-history') hs.history = [];
      const input = root.querySelector('[data-hss="kw"]'); const clr = root.querySelector('[data-hss="clear"]');
      const sync = () => { clr.hidden = !input.value; H.lastKeyword = input.value; };
      input.addEventListener('input', sync); sync();
      input.addEventListener('keydown', (e) => { if (e.key === 'Enter') goSearch(input.value); });
      clr.addEventListener('click', () => { input.value = ''; sync(); input.focus(); });
      root.addEventListener('click', (e) => {
        const k = e.target.closest('[data-hskw]'); if (k) { input.value = k.dataset.hskw; goSearch(k.dataset.hskw); return; }
        const c = e.target.closest('[data-hscat]'); if (c) { root.querySelectorAll('[data-hscat]').forEach((x) => x.classList.toggle('sel', x === c)); setTimeout(() => P.nav.push('search-results', { keyword: c.dataset.hscat, auto: true, category: true }, 'loading'), 180); }
      });
    },
  });

  /* ======================= search-results ======================= */
  const RESULTS = [
    { type: 'topic', label: '主题', id: 't2', title: '苏州河胶片计划', detail: '沿苏州河寻找四个镜头 · 5 小时', tags: ['摄影', '苏州河'], img: 'assets/shanghai-slice.jpg', on: { push: 'topic-detail', params: { id: 't2' } } },
    { type: 'topic', label: '主题', id: 't1', title: '街头寻味猎人', detail: '外滩 · 4 小时', tags: ['美食', '夜行'], img: 'assets/flavor-tour.jpg', on: { push: 'topic-detail', params: { id: 't1' } } },
    { type: 'activity', label: '活动', id: 'a1', title: '外滩夜行', detail: '今晚 19:30 · 外滩 · 剩 6 席', tags: ['夜游'], img: 'assets/fe-night.jpg', on: { push: 'activity-detail', params: { id: 'a1' } } },
    { type: 'activity', label: '活动', id: 'a2', title: '城市相机漫步', detail: '周六 14:00 · 武康路 · 免费', tags: ['摄影'], img: 'assets/city-camera.jpg', on: { push: 'activity-detail', params: { id: 'a2' } } },
    { type: 'template', label: '玩法模板', id: 't6', title: '城市相机', detail: '拍照 · 2 小时', img: 'assets/city-camera.jpg', on: { push: 'template-detail', params: { id: 't6' } } },
    { type: 'post', label: '帖文', id: 'p2', title: '胶片计划第二站，光线刚刚好。', detail: '阿柚 · 苏州河摄影社 · 昨天', tags: [], img: 'assets/shanghai-slice.jpg', on: { push: 'square', params: { id: 'p2' } } },
    { type: 'club', label: '俱乐部', id: 'c2', title: '苏州河摄影社', detail: '58 位成员 · 1 个近期团', tags: ['免费加入'], img: 'assets/shanghai-slice.jpg', on: { push: 'club-detail', params: { id: 'c2' } } },
    { type: 'merchant', label: '商家', id: 'm1', title: '河畔咖啡', detail: '静安区南苏州路 1247 号 · 08:00-20:00', tags: ['咖啡', '城市据点'], img: 'assets/home-search/mer1.jpg', on: { push: 'poi-detail', params: { id: 'm1' } } },
  ];
  const MORE = [{ type: 'post', label: '帖文', id: 'p1', title: '昨晚的外滩夜行路线太好玩了，第三个线索在老码头。', detail: '探索者 · 外滩夜行俱乐部 · 2 小时前', tags: [], img: 'assets/fe-night.jpg', on: { push: 'square', params: { id: 'p1' } } }];
  const card = (r, i) => {
    const d = `style="animation-delay:${i < 5 ? i * 40 : 200}ms"`;
    if (r.type === 'topic') return `<div class="${K}tcard ${K}fly" ${d}${a(r.on)} aria-label="查看主题：${esc(r.title)}"><div class="md"><img src="${r.img}" alt="" loading="lazy"><span class="k">主题</span></div><div class="bd"><b>${esc(r.title)}</b><span>${esc(r.detail)}</span><div class="${K}rtags">${r.tags.map((t) => `<i>${esc(t)}</i>`).join('')}</div></div></div>`;
    if (r.type === 'template') return `<div class="${K}big ${K}fly" ${d}${a(r.on)} aria-label="查看${r.label}：${esc(r.title)}"><img src="${r.img}" alt=""><span class="tg">${r.label}</span><div class="bd"><b>${esc(r.title)}</b><div class="ft"><span>${esc(r.detail)}</span><span class="btn">查看</span></div></div></div>`;
    if (r.type === 'club') return `<div class="pcard ${K}fly" ${d} style="height:170px;background-image:url(${r.img});animation-delay:${i * 40}ms"${a(r.on)} aria-label="查看俱乐部：${esc(r.title)}"><span class="tl chip">${I('people', 12)}俱乐部</span><div class="cap"><b>${esc(r.title)}</b><span>${esc(r.detail)}</span><div style="margin-top:8px" class="between"><span class="chip">${esc(r.tags[0])}</span><span class="btn small" style="background:#F8F8F8;color:#000;height:30px">查看</span></div></div></div>`;
    if (r.type === 'merchant') return `<div class="${K}rcard ${K}fly" ${d}${a(r.on)} aria-label="查看商家：${esc(r.title)}"><img class="cv" src="${r.img}" alt=""><div class="bd"><div class="ty">商家 · 营业中</div><b>${esc(r.title)}</b><div class="dt">${esc(r.detail)}</div><div class="${K}rtags">${r.tags.map((t) => `<i>${esc(t)}</i>`).join('')}</div></div><button class="btn small secondary" style="width:auto" data-push="poi-detail" data-params='{"id":"m1"}'>到店权益</button></div>`;
    return `<div class="${K}rcard ${K}fly" ${d}${a(r.on)}><img class="cv" src="${r.img}" alt=""><div class="bd"><div class="ty">${r.label}</div><b>${esc(r.title)}</b><div class="dt">${esc(r.detail)}</div>${r.tags.length ? `<div class="${K}rtags">${r.tags.map((t) => `<i>${esc(t)}</i>`).join('')}</div>` : ''}</div><span class="ar">${I('chev', 14)}</span></div>`;
  };
  const tabsOf = (arr) => [['all', '全部']].concat(['topic', 'activity', 'template', 'post', 'club', 'merchant'].map((t) => { const n = arr.filter((r) => r.type === t).length; return n ? [t, ({ topic: '主题', activity: '活动', template: '玩法模板', post: '帖文', club: '俱乐部', merchant: '商家' })[t] + ' ' + n] : null; }).filter(Boolean));
  P.page({
    id: 'search-results', title: '搜索结果', area: '首页', route: '/pages/search2/result/index',
    states: ['normal', 'loading', 'empty', 'error', 'load-more-error', 'club-denied'],
    refs: { normal: 'A26-result-multi', loading: 'A28-result-loading', empty: 'A27-result-empty' },
    nav: { title: '' },
    render: ({ state, params }) => {
      const kw = params.keyword || (state === 'empty' ? 'zzz' : '路线');
      const bar = `<div class="${K}sbar" style="margin-top:-8px"><div class="searchf">${I('search', 16)}<input data-hsr="kw" enterkeyhint="search" value="${esc(kw)}" placeholder="搜索主题、活动、店铺" aria-label="搜索"><button class="${K}sx" data-hsr="clear" aria-label="清除">${I('xmark', 10)}</button></div></div>${params.filter ? `<div class="pad"><span class="chip blue" style="margin-top:8px">${I('filter', 12)} ${esc(params.filter)}</span></div>` : ''}`;
      const res = state === 'club-denied' ? RESULTS.filter((r) => r.type !== 'club') : RESULTS;
      const tabs = state === 'loading' || state === 'error' || state === 'empty' ? [['all', '全部']] : tabsOf(res);
      const chips = `<div class="${K}rtabs"><div class="chips" data-hsr="tabs">${tabs.map(([k, l], i) => `<button class="${i ? '' : 'sel'}" data-k="${k}">${l}</button>`).join('')}</div></div>`;
      let body;
      if (state === 'loading') body = `<div class="pad gap12">${'<div class="sk" style="height:96px;border-radius:16px"></div>'.repeat(4)}</div>`;
      else if (state === 'error') body = `<div class="state-box"><span class="ico">${I('warn', 26)}</span><b>没能完成搜索</b><p>网络开小差了，请稍后重试</p><button class="btn primary" data-busy data-busy-then='{"state":"normal"}'>重试</button></div>`;
      else if (state === 'empty') body = `<div class="state-box"><span class="ico">${I('search', 26)}</span><b>没有找到</b><p>没有和「${esc(kw)}」相关的主题、活动、帖文、俱乐部或商家</p><button class="btn secondary" data-back>换个关键词</button></div>`;
      else {
        body = (state === 'club-denied' ? `<div class="banner" style="margin-top:4px">${I('lock', 16)}俱乐部搜索暂不可用，其余结果正常显示</div>` : '') + `<div class="${K}rlist" data-hsr="list">${res.map(card).join('')}</div>` +
          (state === 'load-more-error' ? `<div class="banner err" style="margin-top:14px" data-hsr="moreerr">${I('wifioff', 16)}这一页没有加载出来<button class="link" data-hsr="retry" style="margin-left:auto">重试本页</button></div>` : '') +
          `<div class="${K}pager"><button class="btn secondary" data-hsr="more" style="width:auto;padding:0 28px;height:44px"${state === 'load-more-error' ? ' hidden' : ''}>加载更多</button><button class="btn small" style="background:none;color:var(--ink2)" data-hsr="again">重新搜索</button></div>`;
      }
      return bar + chips + body;
    },
    bind: (root, ctx) => {
      const input = root.querySelector('[data-hsr="kw"]');
      input.addEventListener('keydown', (e) => { if (e.key === 'Enter') { const v = input.value.trim(); if (!v) return P.toast('请输入搜索内容'); ctx.params.keyword = v; hs.history = [v].concat(hs.history.filter((h) => h !== v)).slice(0, 10); ctx.params.auto = true; P.nav.setState('loading'); } });
      root.querySelector('[data-hsr="clear"]').addEventListener('click', () => { input.value = ''; input.focus(); });
      if (ctx.state === 'loading' && ctx.params.auto) { delete ctx.params.auto; const v = (ctx.params.keyword || '').toLowerCase(); setTimeout(() => root.isConnected && P.nav.setState(/^(zzz|xyz|无)/.test(v) ? 'empty' : 'normal'), 900); }
      const list = root.querySelector('[data-hsr="list"]'); if (!list) return;
      const res = ctx.state === 'club-denied' ? RESULTS.filter((r) => r.type !== 'club') : RESULTS;
      let shown = res.slice(); let filter = 'all';
      const draw = () => { const arr = shown.filter((r) => filter === 'all' || r.type === filter); list.innerHTML = arr.map(card).join(''); };
      root.querySelector('[data-hsr="tabs"]').addEventListener('click', (e) => { const b = e.target.closest('button'); if (!b) return; filter = b.dataset.k; draw(); });
      const more = root.querySelector('[data-hsr="more"]');
      const loadMore = (btn) => { btn.classList.add('busy'); const label = btn.textContent; btn.textContent = ''; setTimeout(() => { btn.classList.remove('busy'); shown = shown.concat(MORE); draw(); more.outerHTML = `<span class="${K}end">没有更多了</span>`; if (label !== '加载更多') btn.closest('.banner').remove(); }, 800); };
      if (more) more.addEventListener('click', () => loadMore(more));
      const retry = root.querySelector('[data-hsr="retry"]'); if (retry) retry.addEventListener('click', () => loadMore(retry));
      root.querySelector('[data-hsr="again"]').addEventListener('click', () => { ctx.params.auto = true; P.nav.setState('loading'); });
    },
  });

  /* ======================= search-map ======================= */
  P.page({
    id: 'search-map', title: '地图找活动', area: '首页', route: '/pages/searchmap/index', nav: false,
    states: ['normal', 'loading', 'empty', 'error', 'no-permission', 'offline'],
    refs: { normal: 'A31-searchmap-summary', 'no-permission': 'A30-searchmap-noloc' },
    sheets: {
      list: ({ state }) => {
        const pts = hs.mapPoints;
        let body;
        if (state === 'error') body = P.ui.error({ title: '活动加载失败', on: { busy: '', 'busy-then': { state: 'normal' } } });
        else if (state === 'empty') body = P.ui.empty({ icon: 'pin', title: '这一带还没有活动', detail: '拖动地图或调整筛选再看看' });
        else if (state === 'loading') body = `<div class="pad"><div class="sk" style="height:260px;border-radius:16px"></div></div>`;
        else body = `<div class="${K}swipe" data-hsm="swipe">${pts.map(H.actItem).join('')}</div><div class="dots" data-hsm="dots">${pts.map((_, i) => `<i class="${i ? '' : 'on'}"></i>`).join('')}</div><div class="pad" style="padding-bottom:20px"><button class="btn secondary" data-busy data-busy-then='{"toast":"已加载全部结果"}' data-keep>加载更多</button></div>`;
        return { full: true, html: `<h4>${state === 'normal' || state === 'no-permission' || state === 'offline' ? '全部 ' + pts.length + ' 个结果' : '搜索结果'}</h4>${body}` };
      },
      sel: () => {
        const it = hs.mapPoints.find((p) => p.id === H.mapSel) || hs.mapPoints[0];
        return `<h4>${esc(it.name)}</h4>${H.actItem(it)}<div class="pad gap8" style="margin:14px 0 16px"><button class="btn primary"${a({ push: it.merchant ? 'poi-detail' : 'activity-detail', params: { id: it.id } })}>${it.merchant ? '查看据点详情' : '查看活动详情'}</button>${it.topicId ? `<button class="btn secondary"${a({ push: 'topic-detail', params: { id: it.topicId } })}>查看关联主题</button>` : ''}</div>`;
      },
    },
    render: ({ state }) => {
      const pts = state === 'empty' || state === 'error' || state === 'loading' ? [] : hs.mapPoints;
      const cap = state === 'loading' ? `<span class="sp"></span>附近活动`
        : state === 'error' ? `${I('warn', 14)}活动加载失败，点此重试`
          : state === 'empty' ? `这一带还没有活动`
            : `查看全部 ${pts.length} 个结果 <small>· 1 个活动只在列表显示</small>`;
      return `<div class="${K}map" data-hsm="map">${H.mapSvg()}${state === 'no-permission' ? '' : `<span class="${K}me" aria-label="我的位置"></span>`}
          ${pts.map((p, i) => `<button class="${K}mk in${p.merchant ? ' m' : ''}" style="left:${p.x}%;top:${p.y}%;animation-delay:${i * 80}ms" data-hsm="mk" data-id="${p.id}" aria-label="${esc(p.label)}：${esc(p.name)}"><span>${I(p.merchant ? 'store' : 'flag', 18)}</span></button>`).join('')}</div>
        <div class="${K}mtop"><button class="glass-btn" data-back aria-label="返回">${I('back', 21)}</button><div class="searchf">${I('search', 16)}<input data-hsm="kw" placeholder="搜索路线、地点等" enterkeyhint="search" aria-label="搜索地图"></div><button class="glass-btn" data-sheet="hs-filter-map" data-full aria-label="筛选地图结果">${I('filter', 20)}</button></div>
        ${state === 'offline' ? `<div class="${K}moff">${P.ui.offline().replace('</div>', `<button class="link" data-busy data-busy-then='{"state":"normal"}' style="margin-left:auto">重试连接</button></div>`)}</div>` : ''}
        ${state === 'no-permission' ? `<div class="${K}locerr">${I('pin', 18)}<span>定位权限未开启</span><button class="btn small" style="background:#F8F8F8;color:#000" data-dialog='{"title":"允许城瘾使用你的位置？","msg":"在系统设置中允许定位后，地图会显示你附近的活动和据点。","ok":"去设置","then":{"state":"normal"}}' aria-label="打开设置开启定位权限">去设置</button></div>` : `<button class="glass-btn ${K}loc" data-hsm="loc" aria-label="定位到当前位置">${I('gps', 20)}</button>`}
        <button class="${K}cap${state === 'error' ? ' err' : ''}" data-hsm="cap" aria-label="打开地图结果列表">${cap}</button>`;
    },
    bind: (root, ctx) => {
      const map = root.querySelector('[data-hsm="map"]'); const svg = map.querySelector('svg');
      root.addEventListener('click', (e) => {
        const mk = e.target.closest('[data-hsm="mk"]');
        if (mk) { root.querySelectorAll('[data-hsm="mk"]').forEach((m) => m.classList.toggle('sel', m === mk)); H.mapSel = mk.dataset.id; P.openSheet('sel'); return; }
        const cap = e.target.closest('[data-hsm="cap"]');
        if (cap) { if (ctx.state === 'error') { cap.innerHTML = '<span class="sp"></span>正在重试…'; setTimeout(() => P.nav.setState('normal'), 900); } else P.openSheet('list', true); return; }
        const loc = e.target.closest('[data-hsm="loc"]');
        if (loc) { svg.style.transform = 'translate(0,0) scale(1)'; P.toast('已定位到当前位置'); }
      });
      // drag to pan the map
      let drag = null; let ox = 0; let oy = 0;
      map.addEventListener('pointerdown', (e) => { if (e.target.closest('button')) return; drag = { x: e.clientX - ox, y: e.clientY - oy }; svg.style.transition = 'none'; });
      const move = (e) => { if (!root.isConnected) { window.removeEventListener('pointermove', move); window.removeEventListener('pointerup', up); return; } if (!drag) return; ox = Math.max(-80, Math.min(80, e.clientX - drag.x)); oy = Math.max(-80, Math.min(80, e.clientY - drag.y)); svg.style.transform = `translate(${ox}px,${oy}px)`; };
      const up = () => { if (drag) { drag = null; svg.style.transition = ''; } };
      window.addEventListener('pointermove', move); window.addEventListener('pointerup', up);
      const kw = root.querySelector('[data-hsm="kw"]');
      kw.addEventListener('keydown', (e) => { if (e.key === 'Enter') { P.toast(kw.value ? `搜索「${kw.value}」` : '显示全部活动'); P.nav.setState('loading'); setTimeout(() => P.nav.setState(/^(zzz|无)/.test(kw.value) ? 'empty' : 'normal'), 900); } });
      // swipe dots inside the results sheet
      const sheet = document.getElementById('sheet');
      if (!H.mapSheetBound) {
        H.mapSheetBound = true;
        new MutationObserver(() => { const sw = sheet.querySelector('[data-hsm="swipe"]'); const dots = sheet.querySelector('[data-hsm="dots"]'); if (!sw || sw.dataset.b) return; sw.dataset.b = 1; sw.addEventListener('scroll', () => { const i = Math.round(sw.scrollLeft / (sw.clientWidth - 20)); [...dots.children].forEach((d, j) => d.classList.toggle('on', j === i)); }); }).observe(sheet, { childList: true });
      }
    },
  });

  /* ======================= city-picker ======================= */
  const INITIAL = { 北京市: 'B', 上海市: 'S', 广州市: 'G', 深圳市: 'S', 杭州市: 'H', 成都市: 'C', 重庆市: 'C', 武汉市: 'W', 西安市: 'X', 南京市: 'N', 苏州市: 'S', 天津市: 'T', 长沙市: 'C', 郑州市: 'Z', 青岛市: 'Q', 厦门市: 'X', 昆明市: 'K', 沈阳市: 'S', 济南市: 'J', 合肥市: 'H' };
  const groups = (q) => {
    const g = {};
    hs.cities.filter((c) => !q || c.includes(q) || INITIAL[c].toLowerCase() === q.toLowerCase()).forEach((c) => { (g[INITIAL[c]] = g[INITIAL[c]] || []).push(c); });
    return Object.keys(g).sort().map((k) => [k, g[k]]);
  };
  const cityList = (q) => {
    const gs = groups(q);
    if (!gs.length) return P.ui.empty({ icon: 'search', title: '没有找到这个城市', detail: '目前开通了 20 座城市，更多城市即将上线' });
    return gs.map(([k, cs]) => `<div class="group-title" id="hs-city-${k}">${k}</div><div class="group">${cs.map((c) => `<div class="cell" data-hscity="${c}"><div class="tx"><b>${c}</b></div><span class="val">${INITIAL[c] || ''}</span>${c === hs.city ? `<span style="color:var(--ink)">${I('check', 18)}</span>` : ''}</div>`).join('')}</div>`).join('');
  };
  P.page({
    id: 'city-picker', title: '选择城市', area: '首页', route: null,
    states: ['normal', 'locating', 'no-permission', 'error'],
    nav: { title: '选择城市' },
    render: ({ state }) => {
      const cur = state === 'locating' ? `<span class="sk" style="width:18px;height:18px;border-radius:50%"></span><b>定位中…</b>`
        : state === 'no-permission' ? `${I('lock', 18)}<b style="color:var(--ink2)">定位权限未开启</b><button class="btn small secondary" data-dialog='{"title":"需要定位权限","msg":"无法获取位置。请确认已开启手机定位，并在设置中允许城瘾使用位置信息。","ok":"去设置","cancel":"暂不","then":{"state":"normal"}}'>去设置</button>`
          : state === 'error' ? `${I('warn', 18)}<b style="color:#FF6961">暂时无法获取当前位置</b><button class="btn small secondary" data-busy data-busy-then='{"state":"normal"}'>重试定位</button>`
            : `${I('gps', 18)}<b>上海市</b><button class="btn small secondary" data-hscity="上海市">使用</button><button class="btn small secondary" data-state="locating" aria-label="重新定位">重新定位</button>`;
      return `<div class="pick-bar"><div class="searchf">${I('search', 16)}<input data-hsc="q" placeholder="搜索城市" aria-label="搜索城市"></div><button class="sh-x" data-back aria-label="关闭">${I('xmark', 16)}</button></div>
        <div class="group-title">当前定位</div><div class="${K}ccur">${cur}</div>
        ${(hs.recent || ['杭州市', '苏州市']).filter((c) => !hs.hotCities.includes(c)).length ? `<div class="group-title" style="margin-top:18px">最近访问</div><div class="${K}hot">${(hs.recent || ['杭州市', '苏州市']).filter((c) => !hs.hotCities.includes(c)).map((c) => `<button data-hscity="${c}">${c.replace(/市$/, '')}</button>`).join('')}</div>` : ''}<div class="group-title" style="margin-top:18px">热门城市</div><div class="${K}hot">${hs.hotCities.map((c) => `<button class="${c === hs.city ? 'sel' : ''}" data-hscity="${c}">${c.replace(/市$/, '')}</button>`).join('')}</div>
        <div data-hsc="list" style="margin-top:8px;padding-bottom:40px">${cityList('')}</div>
        <div class="${K}idx" aria-label="字母索引">${groups('').map(([k]) => `<button data-hsidx="${k}">${k}</button>`).join('')}</div>`;
    },
    bind: (root, ctx) => {
      if (ctx.state === 'locating') setTimeout(() => root.isConnected && P.nav.setState('normal'), 1300);
      const q = root.querySelector('[data-hsc="q"]'); const list = root.querySelector('[data-hsc="list"]');
      q.addEventListener('input', () => { const h = cityList(q.value.trim()); list.innerHTML = h && h.indexOf('data-hscity') > -1 ? h : P.ui.empty({ icon: 'search', title: '没有找到这个城市', detail: '城瘾目前在 40 多个城市开放，换个关键词试试' }); });
      root.addEventListener('click', (e) => {
        const c = e.target.closest('[data-hscity]');
        if (c) { hs.recent = [c.dataset.hscity].concat((hs.recent || []).filter((x) => x !== c.dataset.hscity)).slice(0, 4); hs.city = c.dataset.hscity; P.data.me.city = hs.city.replace(/市$/, ''); P.toast('已切换到' + hs.city); document.querySelectorAll('.nav [data-push="city-picker"]').forEach((b) => { b.firstChild.textContent = hs.city.replace(/市$/, '') + ' '; }); setTimeout(() => P.nav.pop(), 250); return; }
        const x = e.target.closest('[data-hsidx]');
        if (x) { const t = root.querySelector('#hs-city-' + x.dataset.hsidx); if (t) root.scrollTo({ top: t.offsetTop - 110, behavior: 'smooth' }); }
      });
    },
  });
})(window.Proto);
