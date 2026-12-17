/* home-search lane: home-feed (the scroll below the home hero), topic-list, activity-list, merchant-intro. */
(function (P) {
  'use strict';
  const H = P.hs; const K = H.K; const hs = H.data; const a = H.attrs; const esc = P.esc; const I = P.icon;
  const cityShort = () => hs.city.replace(/市$/, '');

  /* ======================= home-feed ======================= */
  const navCity = () => `<button class="glass-btn" data-push="city-picker" aria-label="切换城市：${esc(hs.city)}" style="font:600 15px var(--sys);padding:0 14px">${esc(cityShort())} ${I('down', 13)}</button>`;
  P.page({
    id: 'home-feed', title: '首页', area: '首页', route: '/pages/index/index', // embedded in home (owner rule 17); if opened on its own it is a pushed page without the dock
    states: ['normal', 'loading', 'error', 'empty', 'refreshing', 'load-more-error', 'locate', 'offline', 'splash', 'promo'],
    refs: { normal: 'A01-index-normal', loading: 'A02-index-skeleton', error: 'A03-index-error' },
    nav: (ctx) => (['splash'].includes(ctx.state) ? false : { clear: true, title: '', right: [{ icon: 'search', label: '搜索', on: { push: 'search' } }, `<button class="glass-btn" data-push="notifications" aria-label="通知" style="position:relative">${I('bell', 21)}<span class="badge" style="position:absolute;top:-3px;right:-3px;min-width:18px;height:18px;font-size:12px">3</span></button>`] }),
    render: ({ state }) => {
      const loading = state === 'loading'; const error = state === 'error'; const empty = state === 'empty'; const refreshing = state === 'refreshing';
      const chev = `<button class="${K}chev glass-btn" data-hsfeed="next" aria-label="下一屏" style="width:44px">${I('down', 20)}</button>`;
      const box = (html) => `<div class="${K}stbox">${html}</div>`;
      /* overlay layer (splash / promo / location consent / offline) */
      let ov = '';
      if (state === 'splash') ov = `<div class="${K}ov ${K}splash" style="z-index:50"><img class="${K}fill" data-hsfeed="ad" src="assets/fe-night.jpg" alt="开屏广告"><div class="${K}shade"></div><div class="prog"><i class="on"></i><i></i><i></i></div><button class="glass-btn skip" data-state="normal" aria-label="跳过开屏">跳过</button><div style="position:absolute;left:22px;bottom:80px;z-index:2"><div class="${K}zh">圣诞颂歌 · 城市夜游</div><div class="${K}en">12.20 — 12.26</div></div></div>`;
      if (state === 'promo') ov = `<div class="${K}ov ${K}promo" style="z-index:50"><div class="card"><div class="${K}dots">${dots(14, ['#fff', '#FFD60A', '#30D158'])}</div><div class="big" style="position:relative"><span>MERRY</span><span>CHRISTMAS</span></div><div class="pb"><span class="k">12.20 — 12.26</span><b>圣诞颂歌 · 城市夜游</b><button class="btn primary" style="height:44px;margin-top:10px;background:#B3141D;color:#fff" data-hs="promoGo">去看看</button></div></div><button class="glass-btn" data-state="normal" aria-label="关闭" style="width:44px">${I('xmark', 18)}</button></div>`;
      if (state === 'locate') ov = `<div class="${K}ov" style="height:0"><div class="${K}locp" style="position:absolute;left:0;right:0;top:106px;margin:0 16px;box-shadow:0 20px 40px rgba(0,0,0,.6);border:.5px solid var(--glass-edge)"><b>首页城市定位</b><p>精确位置会发送给城瘾以确定首页城市，之后自动定位，不用于附近排序。</p><div class="acts"><button class="btn secondary small" style="flex:1;height:40px" data-hs="locNo">暂不定位</button><button class="btn primary" style="flex:1;height:40px" data-busy data-busy-then='{"state":"normal"}' data-hs-after="已定位到上海市">同意定位</button></div></div></div>`;
      if (state === 'offline') ov = `<div class="${K}ov" style="height:0"><div style="position:absolute;left:0;right:0;top:700px">${P.ui.offline()}</div></div>`;

      /* 推荐主题 */
      let reco;
      if (loading) reco = `<div class="${K}rail">${'<div class="sk" style="flex:none;width:355px;height:100%;border-radius:22px"></div>'.repeat(2)}</div>`;
      else if (error) reco = box(P.ui.error({ title: '推荐主题加载失败' }));
      else if (empty) reco = '';
      else reco = `<div class="${K}rail" data-hsfeed="rail">${hs.reco.map((t) => `<div class="${K}reco"${a({ push: 'topic-detail', params: { id: t.id } })}><img class="${K}fill" src="${t.img}" alt=""><div class="b"><div>${t.beta ? `<span class="${K}tag beta">Beta 试玩</span>` : ''}<span class="${K}tag acc">${esc(t.tag)}</span></div><div class="t">${esc(t.title)}</div><div class="m">${esc(t.metaLine)}</div></div></div>`).join('')}</div>`;
      const recoSec = empty ? `<section class="${K}page" data-sec="reco"><div class="${K}head"><span class="${K}zh">推荐主题</span><span class="${K}en">EDITOR'S PICKS</span></div><div style="padding-top:150px">${P.ui.empty({ icon: 'route', title: '这个城市还没有推荐主题', detail: '换个城市看看，或者去搜索', action: { label: '切换城市', on: { push: 'city-picker' } } })}</div></section>` : `<section class="${K}page" data-sec="reco"><div class="${K}head"><span class="${K}zh">推荐主题</span><span class="${K}en">EDITOR'S PICKS</span></div><div class="${K}label"><span>主题 THEMES</span><button class="link small" style="color:rgba(255,255,255,.85)" data-push="topic-list">全部 ${I('chev', 12)}</button></div>${refreshing ? `<div class="${K}pill">正在更新推荐主题…</div>` : ''}<div class="${K}body">${reco}</div>${!loading && !error ? `<div class="${K}bar"><i data-hsfeed="bar" style="width:${100 / hs.reco.length}%"></i></div>` : ''}${chev}</section>`;

      /* 附近活动 */
      let near;
      if (loading) near = `<div class="${K}rail">${'<div style="flex:none;width:219px"><div class="sk" style="height:307px;border-radius:12px"></div><div class="sk" style="height:18px;width:70%;margin-top:13px"></div></div>'.repeat(2)}</div>`;
      else if (error) near = box(P.ui.error({ title: '附近活动加载失败' }));
      else if (empty) near = box(P.ui.empty({ icon: 'pin', title: '附近暂时没有主题', detail: '换个城市看看，或者去搜索', action: { label: '切换城市', on: { push: 'city-picker' } } }));
      else near = `<div class="${K}rail">${hs.nearby.map((n) => `<div class="${K}ev"${a({ push: 'topic-detail', params: { id: n.id } })} aria-label="${esc(n.name)}"><div class="im"><img src="${n.img}" alt="" loading="lazy"><span class="dt">${n.kind === 2 ? '自由探索' : '城市定向'}</span><span class="ds">${esc(n.dist)}</span></div><div class="t">${esc(n.name)}</div></div>`).join('')}${hs.upcoming.map((n) => `<div class="${K}ev"${a({ push: 'activity-detail', params: { id: n.id } })}><div class="im"><img src="${n.img}" alt="" loading="lazy"><span class="dt">${esc(n.remaining)}</span></div><div class="t">${esc(n.name)}</div></div>`).join('')}</div>`;
      const nearSec = `<section class="${K}page" data-sec="nearby"><div class="${K}head"><span class="${K}zh">附近活动</span><span class="${K}en">NEARBY EVENTS</span></div><div class="${K}label"><span>主题</span><button class="link small" style="color:rgba(255,255,255,.85)" data-push="activity-list">${P.lang() === 'en' ? 'Official events' : '官方活动'} ${I('chev', 12)}</button></div>${refreshing ? `<div class="${K}pill">正在更新附近活动…</div>` : ''}<div class="${K}body">${near}</div>${chev}</section>`;

      const photo = (sec, img, zh, en, lead, body, btn, on) => `<section class="${K}page" data-sec="${sec}"><img class="${K}fill" src="${img}" alt=""><div class="${K}shade"></div><div class="${K}head"><span class="${K}zh">${zh}</span><span class="${K}en">${en}</span></div><div class="${K}copy"><span class="lead">${lead}</span><span class="bd">${body}</span><button class="${K}wbtn"${a(on)} aria-label="${btn}">${btn}</button></div>${chev}</section>`;
      const club = photo('club', 'assets/home-search/club.jpg', '成为俱乐部', 'CLUBS', '把同好聚在一起。', '建一个俱乐部，带成员去走城市主题、办线下活动。成员报名、签到和结算都在城瘾里完成。', '创建俱乐部', { tab: 'clubs' });
      const shop = photo('shop', 'assets/home-search/shop.jpg', '成为商家', 'MERCHANTS', '让你的店成为城市据点。', '玩家沿着路线走到你店门口，打卡、停留、消费。入驻后你的店会出现在附近玩家的地图和主题里。', '申请入驻', { push: 'merchant-intro' });
      const pub = `<section class="${K}page" data-sec="pub"><div class="${K}dots" data-hsfeed="conf">${dots(26, ['#FF453A', '#FFD60A', '#30D158', '#0A84FF', '#BF5AF2'])}</div><div class="${K}head"><span class="${K}zh">发布你的城市主题</span><span class="${K}en">PUBLISH YOUR CITY THEME</span></div><div class="${K}copy"><span class="bd">在一座城里挑几个地点，给每个地点配一个玩法——解谜、拍照打卡、问答、寻物，多个玩法串成一条路线，再写一段只属于那里的故事，就是你的城市主题。</span><button class="${K}wbtn" data-tab="publish" aria-label="去发布">去发布</button></div>${chev}</section>`;
      const pac = `<div class="${K}xc" data-push="xmas-intro" aria-label="圣诞寻树，选一座城" style="background:#000"><div class="${K}pac" data-hsfeed="pac">${Array.from({ length: 9 }, (_, i) => `<i class="${i % 4 === 3 ? 'big' : ''}" style="left:${24 + i * 30}px;top:180px"></i>`).join('')}<span class="pm" style="left:4px;top:172px"></span></div><div class="ft" style="top:360px;padding-top:12px;background:linear-gradient(180deg,rgba(0,0,0,0),#000 45%)"><b>选一座城，去找圣诞树</b><p>${hs.xmasCities.length} 座城、${hs.xmasCities.reduce((n, c) => n + c.trees, 0)} 棵树，一路走一路收集。往左滑选城。</p><small>改编自狄更斯《圣诞颂歌》（1843）</small></div></div>`;
      const xmas = `<section class="${K}page ${K}xmas" data-sec="xmas"><div class="${K}snow">${snow(26)}</div><div class="${K}head"><span class="${K}zh">圣诞颂歌</span><span class="${K}en">CHRISTMAS CAROL</span></div><div class="${K}body" style="top:27%;bottom:9%"><div class="${K}rail">${pac}${hs.xmasCities.map((c) => `<div class="${K}xc"${a({ push: 'xmas-hunt', params: { city: c.id } })}><img class="${K}fill" src="${c.img}" alt="" loading="lazy"><span class="no">${c.no} / ${hs.xmasCities.length}</span><div class="ft"><b>${esc(c.name)}</b><p>${esc(c.blurb)}</p><div class="m"><span>${c.trees} 棵树</span><span>${esc(c.best)}</span></div><button class="${K}xbtn"${a({ push: 'xmas-hunt', params: { city: c.id } })} aria-label="进入${esc(c.name)}">进入</button></div></div>`).join('')}</div></div><div class="dots" style="position:absolute;left:0;right:0;bottom:5%;z-index:3"><i class="on"></i>${'<i></i>'.repeat(hs.xmasCities.length)}</div></section>`;

      /* 主题 / 活动 feed */
      const feedList = (arr, kind, noun) => {
        if (loading) return `<div class="pad gap12">${'<div class="sk" style="height:200px;border-radius:16px"></div><div class="sk" style="height:110px"></div>'.repeat(2)}</div>`;
        if (error) return P.ui.error({ title: `${noun}列表加载失败` });
        if (empty) return P.ui.empty({ icon: kind === 'a' ? 'calendar' : 'route', title: `暂时没有${noun}` });
        const more = state === 'load-more-error'
          ? `<div class="banner err" style="margin-top:4px">${I('wifioff', 16)}更多${noun}加载失败<button class="link" data-hsfeed="retrymore" data-kind="${kind}" style="margin-left:auto">重试</button></div>`
          : `<div class="${K}end" data-hsfeed="more" data-kind="${kind}">${kind === 't' ? '正在加载更多' : '· 没有更多了 ·'}</div>`;
        return `<div data-hsfeed="list" data-kind="${kind}">${arr.map((t, i) => H.feedItem(t, kind, i)).join('')}</div>${more}`;
      };
      const feed = `<section class="${K}feed" data-sec="feed">${P.ui.seg(['主题', '活动'], 0, 'hfeed')}<div style="height:18px"></div>${P.ui.pane('hfeed', 0, feedList(hs.feedTopics, 't', '主题'))}${P.ui.pane('hfeed', 1, feedList(hs.feedActivities, 'a', '活动'))}</section>`;

      return `<div class="${K}ovw">${ov}</div>${recoSec}${nearSec}${club}${shop}${pub}${xmas}${feed}`;
    },
    bind: (root, ctx) => {
      root.style.scrollSnapType = 'y proximity';
      // splash / promo cover the tab bar; deferred so it runs after the framework's own updateTabbar on push
      const hideTab = () => { if (root.isConnected && (ctx.state === 'splash' || ctx.state === 'promo')) document.getElementById('tabbar').classList.add('hide'); };
      hideTab(); setTimeout(hideTab, 0);
      const alive = () => root.isConnected;
      // carousel progress bar
      const rail = root.querySelector('[data-hsfeed="rail"]'); const bar = root.querySelector('[data-hsfeed="bar"]');
      if (rail && bar) rail.addEventListener('scroll', () => { const max = rail.scrollWidth - rail.clientWidth || 1; const w = 100 / hs.reco.length; bar.style.transform = `translateX(${(rail.scrollLeft / max) * (100 / w - 1) * 100}%)`; });
      // chevron: snap to the next section
      root.querySelectorAll('[data-hsfeed="next"]').forEach((b) => b.addEventListener('click', () => { const sec = b.closest('section'); const nx = sec && sec.nextElementSibling; if (nx) root.scrollTo({ top: nx.offsetTop, behavior: 'smooth' }); }));
      // pac-man eats the dots on the Christmas card
      const pac = root.querySelector('[data-hsfeed="pac"]');
      if (pac) { let step = 0; const pm = pac.querySelector('.pm'); const ds = pac.querySelectorAll('i'); const t = setInterval(() => { if (!alive()) return clearInterval(t); step = (step + 1) % (ds.length + 2); pm.style.left = (4 + step * 30) + 'px'; ds.forEach((d, i) => { d.style.opacity = i < step ? 0 : 1; }); }, 420); }
      // splash: rotate three ads, progress bars fill one after another
      if (ctx.state === 'splash') { const ads = ['assets/fe-night.jpg', 'assets/home-search/fog.jpg', 'assets/home-search/friends.jpg']; let i = 0; const t = setInterval(() => { if (!alive() || i >= 2) return clearInterval(t); i++; const img = root.querySelector('[data-hsfeed="ad"]'); const bars = root.querySelectorAll(`.${K}splash .prog i`); if (img) img.src = ads[i]; if (bars[i]) bars[i].classList.add('on'); }, 3000); }
      // infinite feed: when the end marker scrolls into view, append the next page once
      const more = root.querySelector('[data-hsfeed="more"][data-kind="t"]');
      if (more) {
        const io = new IntersectionObserver((ents) => {
          if (!ents.some((e) => e.isIntersecting)) return; io.disconnect();
          setTimeout(() => { const list = root.querySelector('[data-hsfeed="list"][data-kind="t"]'); if (!list) return; list.insertAdjacentHTML('beforeend', hs.moreTopics.map((t, i) => H.feedItem(t, 't', i)).join('')); more.textContent = '· 没有更多了 ·'; }, 700);
        }, { root });
        io.observe(more);
      }
      root.querySelectorAll('[data-hsfeed="retrymore"]').forEach((b) => b.addEventListener('click', () => {
        const kind = b.dataset.kind; const banner = b.closest('.banner'); b.textContent = ''; b.classList.add('btn', 'busy');
        setTimeout(() => { const list = root.querySelector(`[data-hsfeed="list"][data-kind="${kind}"]`); if (kind === 't') list.insertAdjacentHTML('beforeend', hs.moreTopics.map((t, i) => H.feedItem(t, 't', i)).join('')); banner.outerHTML = `<div class="${K}end">· 没有更多了 ·</div>`; }, 800);
      }));
      // refreshing → settles back to normal like a pull-to-refresh
      if (ctx.state === 'refreshing' && ctx.params.auto) { delete ctx.params.auto; setTimeout(() => alive() && P.nav.setState('normal'), 1400); }
      const after = root.querySelector('[data-hs-after]'); if (after) after.addEventListener('click', () => setTimeout(() => P.toast(after.dataset.hsAfter), 950));
    },
  });
  H.acts.locNo = () => { P.nav.setState('normal'); P.toast('已使用默认城市：' + hs.city); };
  H.acts.promoGo = () => { P.nav.setState('normal'); setTimeout(() => P.nav.push('xmas-intro'), 50); };
  function dots(n, colors) { let s = ''; for (let i = 0; i < n; i++) s += `<i style="left:${(i * 37) % 100}%;top:${(i * 53) % 100}%;background:${colors[i % colors.length]};animation-delay:${(i % 7) * 0.3}s"></i>`; return s; }
  function snow(n) { let s = ''; for (let i = 0; i < n; i++) { const sz = 3 + (i % 4) * 2; s += `<i style="left:${(i * 41) % 100}%;width:${sz}px;height:${sz}px;opacity:${0.4 + (i % 5) / 10};animation-duration:${6 + (i % 6)}s;animation-delay:${-(i % 9)}s"></i>`; } return s; }

  /* ======================= topic-list (推荐主题 全部) ======================= */
  const allTopics = () => P.data.topics.map((t, i) => Object.assign({}, t, { place: ['黄浦区', '静安区', '浦东新区', '长宁区', '徐汇区', '黄浦区'][i] }));
  const tcard = (t, i) => `<div class="${K}tcard ${K}fly" style="animation-delay:${i * 40}ms"${a({ push: 'topic-detail', params: { id: t.id } })} data-cat="${esc(t.tag)}"><div class="md"><img src="${t.img}" alt="" loading="lazy"><span class="k">${esc(t.tag)}</span></div><div class="bd"><b>${esc(t.title)}</b><span>${esc(t.sub)}</span><div class="between" style="margin-top:8px"><div class="${K}rtags"><i>${esc(t.meta)}</i><i>${esc(t.place)}</i></div><b style="font:700 15px var(--sysd)">${t.price ? '¥' + t.price + ' 起' : '免费'}</b></div></div></div>`;
  P.page({
    id: 'topic-list', title: '推荐主题', area: '首页', route: null,
    states: ['normal', 'loading', 'empty', 'error', 'refreshing', 'offline'],
    nav: { title: '', right: [{ icon: 'search', label: '搜索', on: { push: 'search' } }, { icon: 'map', label: '地图', on: { push: 'search-map' } }] },
    render: ({ state }) => {
      const head = `<div class="lt">推荐主题</div><div class="subtitle" style="font:700 15px var(--cond);letter-spacing:.02em">EDITOR'S PICKS · ${esc(cityShort())}</div>${state === 'offline' ? P.ui.offline() : ''}${P.ui.chips(['全部', '自由探索', '城市剧情', '玩法'])}<div style="height:12px"></div>`;
      if (state === 'loading') return head + `<div class="pad gap12">${'<div class="sk" style="height:240px;border-radius:16px"></div>'.repeat(3)}</div>`;
      if (state === 'error') return head + P.ui.error({ title: '推荐主题加载失败' });
      if (state === 'empty') return head + P.ui.empty({ icon: 'route', title: '暂时没有主题', detail: '这个城市还没有推荐主题，换个城市看看', action: { label: '切换城市', on: { push: 'city-picker' } } });
      return head + (state === 'refreshing' ? `<div class="${K}refresh"><span>正在更新推荐主题…</span></div>` : '') + `<div class="${K}rlist" data-hstl>${allTopics().map(tcard).join('')}</div><div class="${K}end" style="padding-top:20px">· 没有更多了 ·</div>`;
    },
    bind: (root) => {
      const chips = root.querySelector('.chips'); const list = root.querySelector('[data-hstl]');
      if (!chips || !list) return;
      chips.addEventListener('click', (e) => {
        const b = e.target.closest('button'); if (!b) return;
        const cat = ['全部', '自由探索', '城市剧情', '玩法'][[...chips.querySelectorAll('button')].indexOf(b)] || '全部'; const items = allTopics().filter((t) => cat === '全部' || t.tag === cat); // by index: labels are translated in English
        list.innerHTML = items.length ? items.map(tcard).join('') : P.ui.empty({ icon: 'route', title: '暂时没有主题', detail: `「${cat}」下还没有主题` });
      });
    },
  });

  /* ======================= activity-list (官方活动) ======================= */
  const EV = [
    { id: 'a1', title: '外滩夜行 · 冬夜篇', sub: '跟着灯光点亮整条外滩', tab: 0, status: '进行中', v: 'green', live: true, time: '12月1日 - 12月31日', city: '上海', n: 1284, pct: 37, img: 'assets/fe-night.jpg', mine: true },
    { id: 'a2', title: '苏州河胶片计划 · 全城接力', sub: '每人一站，拼出一条完整的河', tab: 0, status: '进行中', v: 'green', live: true, time: '11月20日 - 12月20日', city: '上海', n: 632, pct: 62, img: 'assets/shanghai-slice.jpg' },
    { id: 'a4', title: '圣诞颂歌 · 城市夜游', sub: '选一座城，去找圣诞树', tab: 1, status: '即将上线', v: 'orange', time: '12月20日 - 12月26日', city: '上海', n: null, pct: -1, img: '', gap: '报名 12月15日 开放' },
    { id: 'a5', title: '城市相机 · 秋日限定', sub: '用一卷胶片记住梧桐区', tab: 2, status: '已结束', v: '', time: '10月1日 - 11月15日', city: '上海', n: 2310, pct: 100, img: 'assets/city-camera.jpg', mine: true },
  ];
  const EMPTY = ['暂无进行中的活动', '暂无即将上线的活动', '暂无已结束的活动', '还没有参与的活动'];
  const oe = (e, i) => `<div class="${K}oe" style="animation-delay:${i * 50}ms"${a({ push: 'official-detail', params: { id: e.id } })} aria-label="查看活动 ${esc(e.title)}"><div class="cv"${e.img ? ` style="background-image:url(${e.img})"` : ` role="img" aria-label="${esc(e.title)} 暂无封面"`}>${e.img ? '' : I('route', 40)}</div><div class="bd"><div class="tr"><b>${esc(e.title)}</b><span class="chip ${e.v}">${e.live ? I('play', 10) : ''}${e.status}</span></div><div class="sub">${esc(e.sub)}</div>${e.gap ? `<div class="small" style="margin-top:6px;color:#FFB340">${esc(e.gap)}</div>` : ''}<div class="mt">${esc(e.time)} · ${esc(e.city)} · ${e.n != null ? e.n.toLocaleString() + ' 人' : '—'}参与</div>${e.pct >= 0 ? `<div class="pg"><span class="b"><i style="width:${e.pct}%"></i></span><span>全城已点亮 ${e.pct}%</span></div>` : ''}</div></div>`;
  const evList = (tab, kw) => {
    const arr = EV.filter((e) => (tab === 3 ? e.mine : e.tab === tab) && (!kw || (e.title + e.sub + e.city).toLowerCase().includes(kw.toLowerCase())));
    const sum = arr.length ? (P.lang() === 'en' ? `${arr.length} ${['ongoing', 'upcoming', 'ended', 'joined'][tab]} ${arr.length === 1 ? 'event' : 'events'}` : `共 ${arr.length} 场${['进行中', '即将上线', '已结束', '我参与的'][tab]}活动`) : '';
    const body = arr.length ? arr.map(oe).join('') : P.ui.empty({ icon: tab === 1 ? 'clock' : 'calendar', title: kw ? '没有找到相关活动' : EMPTY[tab], detail: kw ? `换个关键词试试，当前：「${kw}」` : '' });
    return `<div class="${K}sum"><span>${sum}</span><span class="row" style="gap:14px"><button class="link small" data-push="official-mine">我发布的</button><button class="link small" data-push="official-inbox">邀约</button></span></div>${body}`;
  };
  const manageRow = (inbox) => `<div class="between" style="margin:0 16px 8px"><span></span><span class="row" style="gap:14px"><button class="link small" data-push="official-mine">我发布的</button>${inbox ? '<button class="link small" data-push="official-inbox">邀约</button>' : ''}</span></div>`;
  P.page({
    id: 'activity-list', title: '官方活动', area: '首页', route: '/pages/activity/list/index',
    states: ['normal', 'loading', 'empty', 'error', 'signed-out', 'refreshing', 'denied'],
    render: ({ state }) => {
      const top = `<div class="searchf" style="margin-bottom:10px" data-hsal="sf">${I('search', 16)}<input placeholder="搜索活动名称或城市" aria-label="搜索活动" data-hsal="kw"></div><div class="chips" data-hsal="tabs">${['进行中', '即将上线', '已结束', '我的'].map((t, i) => `<button class="${(state === 'signed-out' || state === 'denied' ? i === 3 : i === 0) ? 'sel' : ''}" data-i="${i}">${t}</button>`).join('')}</div>`;
      if (state === 'loading') return top + manageRow(false) + `<div class="pad gap12">${'<div class="sk" style="height:250px;border-radius:16px"></div>'.repeat(2)}</div>`;
      if (state === 'error') return top + manageRow(false) + P.ui.error({ title: '活动列表没能打开' });
      if (state === 'signed-out') return top + manageRow(true) + `<div data-hsal="out">${P.ui.signedOut({ title: '登录后查看我的活动', detail: '你参与过的官方活动会出现在这里' })}</div>`;
      if (state === 'denied') return top + manageRow(true) + `<div class="state-box"><span class="ico">${I('lock', 26)}</span><b>当前身份不能查看这些活动</b><button class="btn primary" data-busy data-busy-then='{"state":"normal"}'>重试</button></div>`;
      if (state === 'empty') return top + manageRow(true) + `<div data-hsal="out">${P.ui.empty({ icon: 'calendar', title: EMPTY[0] })}</div>`;
      return top + (state === 'refreshing' ? `<div class="${K}refresh"><span>正在更新活动列表…</span></div>` : '') + `<div data-hsal="out">${evList(0, '')}</div>`;
    },
    bind: (root, ctx) => {
      if (!['normal', 'refreshing'].includes(ctx.state)) return;
      let tab = 0; const out = root.querySelector('[data-hsal="out"]'); const kw = root.querySelector('[data-hsal="kw"]'); const sf = root.querySelector('[data-hsal="sf"]');
      const draw = () => { out.innerHTML = evList(tab, kw.value.trim()); sf.hidden = tab === 3; };
      root.querySelector('[data-hsal="tabs"]').addEventListener('click', (e) => { const b = e.target.closest('button'); if (!b) return; tab = +b.dataset.i; draw(); });
      kw.addEventListener('input', draw);
    },
  });

  /* ======================= merchant-intro (成为商家 explainer) ======================= */
  const BEN = [
    ['map', '出现在附近玩家的地图上', '入驻后，你的店会作为据点出现在附近玩家的地图和主题里。'],
    ['route', '成为城市主题的一站', '主题作者可以把你的店编进路线，玩家沿着路线走到你店门口打卡。'],
    ['ticket', '核销玩家权益', '玩家到店出示城市据点核销码，你在商家端扫码核销，停留和消费都有记录。'],
    ['sparkle', '看见到店数据', '到访、核销、评价一目了然，商家端还有 AI 店铺参谋帮你解读经营数据。'],
  ];
  const STEPS = [['基础信息', '先认识你的店：店铺名称、行业类型、联系电话'], ['经营信息', '告诉大家怎样找到你：店铺地址、经营时间、店铺介绍'], ['资质信息', '补齐审核需要的资料：营业执照、品牌形象图（选填）'], ['预览确认', '确认这份入驻信息，提交后进入资料初审']];
  P.page({
    id: 'merchant-intro', title: '成为商家', area: '首页', route: '/pages/merchant/apply/index',
    states: ['normal', 'loading', 'error', 'signed-out', 'submitting', 'applied', 'rejected', 'approved'],
    nav: { clear: true, title: '', right: [{ icon: 'share', label: '分享', on: { sheet: 'share' } }] },
    sheets: {
      apply: () => ({ full: true, html: `<h4>商家入驻 · 基础信息</h4><div class="subtitle" style="text-align:center;margin:-8px 16px 14px">第 1 步，共 4 步 · 标 * 的是必填</div>
        <div class="field"><label>店铺名称 *</label><input placeholder="品牌名称" aria-label="店铺名称，必填"></div>
        <div class="field"><label>行业类型 *</label><div class="chips" style="padding:0">${['咖啡', '餐饮', '书店', '文创', '酒吧', '展览'].map((c, i) => `<button class="${i ? '' : 'sel'}">${c}</button>`).join('')}</div></div>
        <div class="field"><label>联系电话 *</label><input inputmode="tel" placeholder="11位手机号" aria-label="联系电话，必填"></div>
        <div class="field"><label>店铺地址 *</label><button class="${K}opt" style="border-radius:12px" data-hs="addr" data-name="选择店铺位置" data-addr="静安区南苏州路 1247 号"><span>静安区南苏州路 1247 号</span>${I('chev', 14)}</button></div>
        <div class="field"><label>店铺介绍</label><textarea placeholder="介绍你的品牌、特色产品或服务，让用户快速了解你。"></textarea></div>
        <div class="field"><label>营业执照 *</label><button class="btn secondary" style="height:96px;border-style:dashed" data-asheet='{"items":[{"t":"拍照","toast":"已上传营业执照"},{"t":"从相册选择","toast":"已上传营业执照"}]}'>${I('camera', 22)} 上传营业执照</button></div>
        <div class="pad" style="padding-bottom:20px"><button class="btn primary" data-hs="submit" data-then='{"state":"applied","toast":"申请已提交"}'>提交申请</button></div>` }),
      claim: () => `<h4>认领已有门店</h4><div class="searchf" style="margin-bottom:12px">${I('search', 16)}<input placeholder="搜索门店名称" aria-label="搜索门店"></div><div class="group" style="margin-bottom:16px">${P.ui.cell({ title: '河畔咖啡', sub: '静安区南苏州路 1247 号', on: { dialog: { title: '认领「河畔咖啡」？', msg: '提交后需上传营业执照，审核通过即可管理这家门店。', ok: '去认领', then: { state: 'applied' } } } })}${P.ui.cell({ title: '梧桐书房', sub: '徐汇区武康路 99 号', on: { dialog: { title: '认领「梧桐书房」？', msg: '提交后需上传营业执照，审核通过即可管理这家门店。', ok: '去认领', then: { state: 'applied' } } } })}</div>`,
    },
    render: ({ state }) => {
      const hero = `<div class="${K}hero"><img class="${K}fill" src="assets/home-search/shop.jpg" alt=""><div class="${K}shade"></div><div class="t"><span class="${K}zh">成为商家</span><span class="${K}en" style="display:block">MERCHANTS</span><div class="lead">让你的店成为城市据点。</div><p>玩家沿着路线走到你店门口，打卡、停留、消费。入驻后你的店会出现在附近玩家的地图和主题里。</p></div></div>`;
      if (state === 'loading') return hero + `<div class="pad gap12" style="margin-top:20px"><div class="sk" style="height:20px;width:50%"></div><div class="sk" style="height:90px"></div><div class="sk" style="height:90px"></div><div class="small muted" style="text-align:center">正在确认申请资格</div></div>`;
      if (state === 'error') return hero + P.ui.error({ title: '暂时无法确认申请状态' });
      const done = state === 'applied' ? 1 : state === 'rejected' ? 2 : 3;
      const status = (title, chip, body, acts) => `<div class="sec"><h3>商家入驻申请</h3></div><div class="${K}stcard"><div class="between"><b>${title}</b>${chip}</div><div class="small muted">河畔咖啡 · 静安区南苏州路 1247 号 · 138 **** 0000</div>${body}</div><div class="${K}steps" style="margin-top:12px">${['提交申请', '资料初审', '审核结果'].map((s, i) => `<div class="${K}step ${i < done ? 'done' : i === done ? 'cur' : ''}"><span class="n">${i < done ? I('check', 14) : i + 1}</span><div><b>${s}</b><span>${['12月11日 21:04', state === 'applied' ? '预计 1–3 个工作日' : '12月12日 10:20', state === 'applied' ? '等待中' : state === 'rejected' ? '未通过' : '已通过'][i]}</span></div></div>`).join('')}</div><div class="${K}cta">${acts}</div>`;
      if (state === 'applied') return hero + status('审核中', '<span class="chip orange">资料初审</span>', '<p class="small muted" style="margin:6px 0 0">我们会在 1–3 个工作日内完成审核，结果会通过通知告诉你。</p>', `<button class="btn secondary" data-toast="审核中，请耐心等待">查看进度</button><button class="link small" data-push="notifications">去通知中心</button>`);
      if (state === 'rejected') return hero + status('审核未通过', '<span class="chip red">已驳回</span>', '<div class="banner err" style="margin:8px 0 0">营业执照照片不清晰，请重新上传清晰完整的照片。</div>', `<button class="btn primary" data-sheet="apply">修改后重新提交</button>`);
      if (state === 'approved') return hero + status('已入驻', '<span class="chip green">审核通过</span>', '<p class="small muted" style="margin:6px 0 0">你的店已出现在附近玩家的地图上。日常经营请到城瘾商家端完成。</p>', `<button class="btn primary" data-dialog='{"title":"打开城瘾商家端？","msg":"商家工作台在商家端里使用，玩家端不提供经营管理。","ok":"打开","cancel":"取消","then":{"toast":"正在打开商家端"}}'>${I('store', 18)} 打开商家工作台</button><button class="link small" data-push="poi-detail" data-params='{"id":"m1"}'>看看我的据点页</button>`);
      const cta = state === 'signed-out'
        ? `<button class="btn primary" data-push="login">登录后申请商家入驻</button>`
        : `<button class="btn primary${state === 'submitting' ? ' busy' : ''}" data-sheet="apply" data-full>${state === 'submitting' ? '' : '开始入驻'}</button><button class="link small" data-sheet="claim" aria-label="认领已有门店">门店已在城瘾上线？认领已有门店</button>`;
      return hero + `<div class="sec"><h3>入驻后你能得到</h3></div><div class="${K}ben">${BEN.map(([ic, t, d]) => `<div${a({ dialog: { title: t, msg: d, ok: '知道了', cancel: false, then: { toast: '' } } })}>${I(ic, 22)}<b>${t}</b><span>${d.slice(0, 18)}…</span></div>`).join('')}</div>
        <div class="sec"><h3>入驻流程<span>4 步</span></h3></div><div class="${K}steps">${STEPS.map(([t, d], i) => `<div class="${K}step" data-toast="${esc(t)}：${esc(d)}"><span class="n">${i + 1}</span><div><b>${t}</b><span>${d}</span></div></div>`).join('')}</div>
        <div class="sec"><h3>常见问题</h3></div><div class="group ${K}faq">
          <details><summary>入驻要收费吗？${I('chev', 14)}</summary><p>入驻免费。玩家在你店里核销的主题权益，按主题作者与你约定的方式结算。</p></details>
          <details><summary>我是俱乐部主理人，可以申请吗？${I('chev', 14)}</summary><p>可以申请，但商家账号生效前，须完成俱乐部移交。仅已生效的俱乐部可移交。</p></details>
          <details><summary>审核要多久？${I('chev', 14)}</summary><p>资料初审一般 1–3 个工作日，结果会出现在通知中心。</p></details>
          <details><summary>入驻后在哪里管理店铺？${I('chev', 14)}</summary><p>门店装修、核销、营销和数据都在城瘾商家端完成，玩家端只负责展示你的据点。</p></details>
        </div><div style="height:16px"></div><div class="${K}cta">${cta}</div>`;
    },
  });
})(window.Proto);
