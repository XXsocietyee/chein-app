/* home-search · R1 restyle (owner-1219f, handoff/PROTO-FULL-PASS-1219.md lane R1). Direction A 朱印, NATIVE-RULES §2.
   Rebuilds: home-feed (H), topic-list (S), activity-list (S), merchant-intro (S, merchant side → LIGHT, owner decision 3:
   the application itself lives in the mini-program), search (S), city-picker (S). Restyles in place (CSS + copy):
   search-results, search-map, square, my-likes, notifications, notify-settings, scan-entry.
   Earlier renders in feed.js / merchant.js / search.js stay in the files for history; these defs replace them. */
(function (P) {
  'use strict';
  const H = P.hs; const hs = H.data; const esc = P.esc; const I = P.icon; const A1 = P.a1; const ui = P.ui;
  const at = (o) => ui.attrs(o);
  const K = H.K;
  const def = (id) => P.pages[id];
  const cityShort = () => hs.city.replace(/市$/, '');

  const css = document.createElement('style');
  css.textContent = `
/* home-feed (A) */
.a1-tcard{flex:none;width:228px;cursor:pointer}
.a1-tcard .a1-stamp{margin-bottom:12px}
.a1-tcard .k{display:flex;align-items:center;gap:8px;margin-bottom:4px}
.a1-tcard b{display:block;font:600 17px/1.3 var(--sys);color:var(--ink)}
.a1-tcard span.m{display:block;font-size:15px;color:var(--ink2);margin-top:2px}
.a1-season{position:relative;margin:0 20px;height:300px;border-radius:24px;overflow:hidden;cursor:pointer;background:#0d0a08}
.a1-season img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;opacity:.82}
.a1-season::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(13,10,8,0) 35%,rgba(13,10,8,.9))}
.a1-season .a1-seal{position:absolute;top:18px;right:18px;z-index:1}
.a1-season .tx{position:absolute;left:20px;right:20px;bottom:18px;z-index:1;color:#F2EBDF}
.a1-season .tx small{display:block;font:600 13px var(--sys);color:#D8CFC2}
.a1-season .tx b{display:block;font:900 32px/1.15 var(--a1-serif);margin:6px 0 4px}
.a1-season .tx span{font-size:15px;color:#D8CFC2}
.a1-cities{display:flex;gap:10px;overflow-x:auto;padding:14px 20px 2px;scrollbar-width:none}
.a1-cities::-webkit-scrollbar{display:none}
.a1-city2{flex:none;display:flex;align-items:center;gap:10px;height:56px;padding:0 16px 0 8px;border-radius:16px;background:var(--a1-card);cursor:pointer}
.a1-city2 img{width:40px;height:40px;border-radius:10px;object-fit:cover}
.a1-city2 b{display:block;font:600 15px var(--sys);color:var(--ink)}.a1-city2 span{font-size:13px;color:var(--ink2)}
.a1-fcard{margin:0 20px 28px;cursor:pointer}
.a1-fcard .im{position:relative;height:210px;border-radius:20px;overflow:hidden;background:var(--raised)}
.a1-fcard .im img{width:100%;height:100%;object-fit:cover;display:block}
.a1-fcard .im .a1-seal{position:absolute;left:14px;top:14px}
.a1-fcard .bd{padding:14px 2px 0}
.a1-fcard .bd .e{font:600 13px var(--sys);color:var(--accent)}
.a1-fcard .bd b{display:block;font:700 20px/1.25 var(--sysd);color:var(--ink);margin-top:2px}
.a1-fcard .bd .r{display:flex;align-items:center;gap:6px;flex-wrap:wrap;margin-top:6px;font-size:15px;color:var(--ink2)}
.a1-fcard .bd .r .p{color:var(--ink);font-weight:600}
.a1-fcard .bd .r button{border:0;background:none;padding:0;color:var(--ink2);font:inherit;display:inline-flex;align-items:center;gap:3px;cursor:pointer}
.a1-endrow{text-align:center;color:var(--ink3);font-size:13px;padding:4px 0 28px}
.a1-loadrow{display:flex;align-items:center;justify-content:center;gap:10px;color:var(--ink2);font-size:15px;padding:4px 0 28px}
.a1-loadrow i{width:16px;height:16px;border-radius:50%;border:2px solid currentColor;border-right-color:transparent;animation:spin .8s linear infinite}
.a1-splash{position:absolute;inset:0;z-index:70;background:#000}
.a1-splash img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
.a1-splash::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.25),rgba(0,0,0,0) 30%,rgba(0,0,0,.7))}
.a1-splash .skip{position:absolute;top:58px;right:16px;z-index:2;height:36px;padding:0 14px;border-radius:18px;border:0;background:rgba(40,34,28,.55);backdrop-filter:blur(16px);-webkit-backdrop-filter:blur(16px);color:#fff;font:600 15px var(--sys);cursor:pointer}
.a1-splash .prog{position:absolute;top:50px;left:20px;right:120px;z-index:2;display:flex;gap:4px}
.a1-splash .prog i{flex:1;height:3px;border-radius:2px;background:rgba(255,255,255,.3)}.a1-splash .prog i.on{background:#fff}
.a1-splash .tx{position:absolute;left:24px;right:24px;bottom:72px;z-index:2;color:#fff}
.a1-splash .tx small{font:600 13px var(--sys);opacity:.85}.a1-splash .tx b{display:block;font:900 34px/1.15 var(--a1-serif);margin-top:6px}
.a1-promo{position:absolute;inset:0;z-index:70;background:rgba(0,0,0,.55);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:18px}
.a1-promo .card{width:300px;padding:0;overflow:hidden;border-radius:28px;background:#231D17}
.a1-promo .card img{width:100%;height:220px;object-fit:cover;display:block}
.a1-promo .card .b{padding:18px 20px 20px;position:relative}
.a1-promo .card .a1-seal{position:absolute;right:18px;top:-22px}
.a1-promo .card small{font:600 13px var(--sys);color:var(--ink2)}.a1-promo .card b{display:block;font:700 22px/1.25 var(--sysd);color:var(--ink);margin:4px 0 14px}
.a1-promo .x{width:44px;height:44px;border-radius:22px;border:0;background:rgba(60,52,44,.7);color:#fff;display:grid;place-items:center;cursor:pointer}
/* topic-list rows with stamp thumbnails */
.a1-trow{display:flex;gap:16px;align-items:center;padding:12px 20px;cursor:pointer;position:relative}
.a1-trow:active{background:var(--a1-press)}
.a1-trow+.a1-trow::before{content:"";position:absolute;top:0;left:112px;right:20px;border-top:.5px solid var(--line)}
.a1-trow .tx{flex:1;min-width:0}
.a1-trow .tx b{display:block;font:600 17px/1.3 var(--sys);color:var(--ink)}
.a1-trow .tx span{display:block;margin-top:3px;font-size:15px;color:var(--ink2);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.a1-trow .tx .r{display:flex;align-items:center;gap:10px;margin-top:6px}
.a1-trow .pr{font:600 15px var(--sys);color:var(--ink);white-space:nowrap}
/* activity-list event cards */
.a1-ev{margin:0 20px 28px;cursor:pointer}
.a1-ev .cv{height:180px;border-radius:20px;overflow:hidden;background:var(--raised);display:grid;place-items:center;position:relative}
.a1-ev .cv img{width:100%;height:100%;object-fit:cover}
.a1-ev .bd{padding:14px 2px 0}
.a1-ev .bd .top{display:flex;justify-content:space-between;align-items:center;gap:10px}
.a1-ev .bd b{font:700 20px/1.25 var(--sysd);color:var(--ink)}
.a1-ev .bd .s{font-size:15px;color:var(--ink2);margin-top:4px}
.a1-ev .meter{display:flex;align-items:center;gap:10px;margin-top:12px;font-size:13px;color:var(--ink2)}
.a1-ev .meter .bar{flex:1;height:4px;border-radius:2px;background:rgba(242,235,223,.12);overflow:hidden}
.a1-ev .meter .bar i{display:block;height:100%;border-radius:2px;background:var(--accent)}
.a1-searchf{display:flex;align-items:center;gap:8px;height:40px;margin:0 20px 14px;padding:0 12px;border-radius:12px;background:rgba(118,104,88,.24);color:var(--ink2)}
.a1-searchf input{flex:1;min-width:0;border:0;background:none;outline:none;color:var(--ink);font:17px var(--sys)}
.a1-searchf input::placeholder{color:var(--ph)}
.a1-searchf .x{width:18px;height:18px;border-radius:50%;border:0;background:rgba(242,235,223,.35);color:#15110D;display:grid;place-items:center;cursor:pointer;padding:0}
/* merchant-intro (light) */
.a1-mhero{position:relative;height:340px;margin-top:-106px;overflow:hidden}
.a1-mhero img{width:100%;height:100%;object-fit:cover}
.a1-mhero::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(245,240,230,0) 45%,#F5F0E6)}
.a1-mtitle{margin:-64px 20px 0;position:relative;z-index:1}
.a1-mtitle h1{margin:0;font:700 34px/1.15 var(--sysd);color:var(--ink)}
.a1-mtitle p{margin:6px 0 0;font-size:17px;color:var(--ink2)}
.a1-ben{display:grid;grid-template-columns:1fr 1fr;gap:12px;margin:0 20px}
.a1-ben>div{background:var(--a1-card);border-radius:20px;padding:16px;min-height:112px;display:flex;flex-direction:column;justify-content:space-between;cursor:pointer;box-shadow:0 1px 2px rgba(31,26,21,.05)}
.a1-ben .ic{width:34px;height:34px;border-radius:10px;display:grid;place-items:center;color:#fff}
.a1-ben b{font:600 15px/1.3 var(--sys);color:var(--ink)}
.a1-tl{margin:0 20px;background:var(--a1-card);border-radius:20px;padding:6px 16px}
.a1-tl .st{display:flex;gap:14px;padding:12px 0;position:relative}
.a1-tl .st .n{width:26px;height:26px;border-radius:50%;flex:0 0 auto;display:grid;place-items:center;font:600 13px var(--sys);background:var(--raised);color:var(--ink2);position:relative;z-index:1}
.a1-tl .st.done .n{background:var(--jade);color:#fff}.a1-tl .st.cur .n{background:var(--accent);color:#fff}
.a1-tl .st:not(:last-child)::after{content:"";position:absolute;left:12.5px;top:40px;bottom:-12px;border-left:1.5px solid var(--line)}
.a1-tl .st b{display:block;font:600 17px var(--sys);color:var(--ink)}.a1-tl .st span{display:block;font-size:15px;color:var(--ink2);margin-top:2px}
.a1-mdock{position:sticky;bottom:0;z-index:5;padding:16px 20px 30px;background:linear-gradient(rgba(245,240,230,0),#F5F0E6 30%)}
.a1-mdock .btn+.btn{margin-top:10px}
.a1-mpcard{margin:4px 16px 0;padding:22px 20px;border-radius:24px;background:#FFFDF8;color:#1F1A15;text-align:center}
.a1-mpcard .qr{width:168px;height:168px;margin:0 auto 14px;border-radius:50%;background:#F5F0E6;display:grid;place-items:center;color:#1F6E5A}
.a1-mpcard b{display:block;font:600 17px var(--sys)}.a1-mpcard span{display:block;font-size:15px;color:#6A5F53;margin-top:4px}
/* search */
.a1-recent{display:flex;gap:8px;flex-wrap:wrap;margin:0 20px}
.a1-recent button{height:34px;padding:0 14px;border-radius:17px;border:0;background:var(--a1-press);box-shadow:inset 0 0 0 .5px var(--line);color:var(--ink);font:500 15px var(--sys);cursor:pointer;display:inline-flex;align-items:center;gap:6px}
.a1-recent button svg{color:var(--ink3)}
/* restyles: notifications (Telegram rows), favourites, search results, map, scan */
#stack .screen[data-page="notifications"] .${K}nrow{padding:14px 20px;gap:14px;min-height:76px}
#stack .screen[data-page="notifications"] .${K}nrow .ic{width:44px;height:44px;border-radius:50%}
#stack .screen[data-page="notifications"] .${K}nrow b{font:600 16px/1.3 var(--sys);color:var(--ink)}
#stack .screen[data-page="notifications"] .${K}nrow p{font-size:15px;color:var(--ink2)}
#stack .screen[data-page="notifications"] .${K}nrow.unread b::before{background:var(--accent)}
#stack .screen:is([data-page="search-results"],[data-page="my-likes"],[data-page="topic-list"]) .${K}tcard,#stack .screen:is([data-page="search-results"],[data-page="my-likes"]) .${K}rcard,#stack .screen[data-page="search-results"] .${K}big{background:var(--a1-card);border-radius:20px}
#stack .screen:is([data-page="search-results"],[data-page="search-map"]) .${K}sbar .searchf,#stack .screen[data-page="search-map"] .${K}mtop .searchf{background:rgba(118,104,88,.32)}
#stack .screen:is([data-page="search-results"],[data-page="my-likes"],[data-page="square"]) .${K}rtags i,#stack .screen:is([data-page="search-results"],[data-page="my-likes"],[data-page="square"]) .${K}tag{background:transparent;box-shadow:inset 0 0 0 .5px var(--line);color:var(--ink2)}
#stack .screen[data-page="search-map"] .${K}mk span{background:#B8281F;color:#FFF3EA;border-radius:6px}
#stack .screen[data-page="search-map"] .${K}cap{background:rgba(35,29,23,.86);color:var(--ink)}
#stack .screen[data-page="scan-entry"] .se-frame i{border-color:#FF6F61}
#stack .screen[data-page="city-picker"] .${K}ccur{margin:0 20px;border-radius:20px;background:var(--a1-card);min-height:56px}
#stack .screen[data-page="city-picker"] .${K}hot{padding:0 20px;gap:10px}
#stack .screen[data-page="city-picker"] .${K}hot button{height:44px;border:0;border-radius:22px;background:var(--a1-card)}
#stack .screen[data-page="city-picker"] .${K}hot button.sel{background:var(--a1-pri);color:var(--a1-on-pri)}
#stack .screen[data-page="city-picker"] .${K}idx button{color:var(--accent)}
#stack .screen[data-page="scan-entry"] .se-card{background:var(--a1-card);border-radius:20px}
`;
  document.head.appendChild(css);

  /* ======================= home-feed (H) ======================= */
  {
    const d = def('home-feed');
    d.large = false;
    d.nav = (ctx) => (['splash', 'promo'].includes(ctx.state) ? false : { title: '发现', right: [{ icon: 'search', label: '搜索', on: { push: 'search' } }, `<button class="glass-btn a1-bellb" data-push="notifications" aria-label="通知，3 条未读">${I('bell', 21)}<span class="a1-badge">3</span></button>`] });
    const tcard = (t) => `<div class="a1-tcard"${at({ push: 'topic-detail', params: { id: t.id } })} data-zoom aria-label="${esc(t.title)}">${A1.stamp(t.img, { w: 228, h: 270 })}<div class="k">${A1.dot(t.beta ? 'Beta 试玩' : t.tag, t.beta ? 'warn' : 'red')}</div><b>${esc(t.title)}</b><span class="m">${esc(t.metaLine)}</span></div>`;
    const fcard = (t, kind, i) => {
      const go = kind === 'a' ? { push: 'activity-detail', params: { id: t.id } } : { push: 'topic-detail', params: { id: t.id } };
      return `<div class="a1-fcard rise" style="animation-delay:${Math.min(i || 0, 5) * 50}ms"${at(go)} data-zoom><div class="im"><img src="${esc(t.img)}" alt="" loading="lazy"></div><div class="bd"><span class="e">${esc(t.eyebrow)}</span><b>${esc(t.name)}</b><div class="r"><span class="p">${t.price ? '¥' + t.price + ' 起' : '免费'}</span><span>·</span><span>${esc(t.time)}</span><span>·</span><span>${esc(t.place)}</span></div></div></div>`;
    };
    H.a1fcard = fcard;
    d.render = ({ state, params }) => {
      const embedded = params && params.embedded;
      const loading = state === 'loading'; const error = state === 'error'; const empty = state === 'empty';
      let ov = '';
      if (state === 'splash') ov = `<div class="a1-splash"><img data-hsfeed="ad" src="assets/fe-night.jpg" alt="开屏：圣诞颂歌"><div class="prog"><i class="on"></i><i></i><i></i></div><button class="skip" data-state="normal" aria-label="跳过开屏">跳过</button><div class="tx"><small>12月20日 – 12月26日</small><b>圣诞颂歌</b></div></div>`;
      if (state === 'promo') ov = `<div class="a1-promo" role="dialog" aria-label="圣诞颂歌"><div class="card"><img src="assets/fe-night.jpg" alt=""><div class="b">${A1.seal('颂', { z: 44, rot: -6, cls: 'drop' })}<small>12月20日 – 12月26日</small><b>圣诞颂歌 · 城市夜游</b><button class="btn primary a1-cta" data-hs="promoGo">去看看</button></div></div><button class="x" data-state="normal" aria-label="关闭">${I('xmark', 18)}</button></div>`;
      const top = state === 'refreshing' ? '<div class="a1-upd"><i></i>更新中…</div>' : state === 'offline' ? P.ui.offline() : '';
      if (error) return `${top}${A1.error({ title: '首页内容没有加载出来' })}`;
      if (empty) return `${top}${A1.cuv({ icon: 'route', title: `${cityShort()}还没有主题`, action: { label: '切换城市', on: { sheet: 'citySheet' } } })}`;
      // 推荐主题
      const reco = loading ? A1.skel('rail') : `<div class="a1-rail">${hs.reco.map(tcard).join('')}</div>`;
      const recoSec = `<section class="a1-sec" data-sec="reco" style="margin-top:${embedded ? 36 : 8}px">${A1.head('推荐主题', { more: { push: 'topic-list' } })}${reco}</section>`;
      // 附近
      const near = loading ? A1.skel('rows', 3) : A1.list(hs.nearby.map((n) => ({ img: n.img, title: esc(n.name), sub: `${n.kind === 2 ? '自由探索' : '城市定向'}`, value: esc(n.dist.replace('km', ' km')), on: { push: 'topic-detail', params: { id: n.id } } }))
        .concat(hs.upcoming.map((n) => ({ img: n.img, title: esc(n.name), sub: A1.dot(n.remaining, 'warn'), on: { push: 'activity-detail', params: { id: n.id } } }))));
      const nearSec = `<section class="a1-sec" data-sec="nearby">${A1.head('附近', { more: { push: 'activity-list' }, moreLabel: '官方活动' })}${near}</section>`;
      // 圣诞颂歌 (seasonal)
      const xm = hs.xmasCities;
      const xmasSec = loading ? '' : `<section class="a1-sec" data-sec="xmas">${A1.head('季节限定')}<div class="a1-season"${at({ push: 'xmas-intro' })} data-zoom aria-label="圣诞颂歌"><img src="assets/home-search/fog.jpg" alt="">${A1.seal('颂', { z: 46, rot: -7 })}<div class="tx"><small>12月20日 – 12月26日</small><b>圣诞颂歌</b><span>${xm.length} 座城 · ${xm.reduce((n, c) => n + c.trees, 0)} 棵树</span></div></div><div class="a1-cities">${xm.map((c) => `<div class="a1-city2"${at({ push: 'xmas-hunt', params: { city: c.id } })}><img src="${esc(c.img)}" alt=""><div><b>${esc(c.name.split(' · ')[0])}</b><span>${c.trees} 棵树</span></div></div>`).join('')}</div></section>`;
      // 发起
      const makeSec = loading ? '' : `<section class="a1-sec" data-sec="make">${A1.head('发起')}${A1.list([
        { icon: 'plus-doc', tint: '#B8281F', title: '发布城市主题', sub: '地点 + 玩法 + 故事', on: { tab: 'publish' } },
        { icon: 'people', tint: '#1F6E5A', title: '创建俱乐部', sub: '带同好走城市', on: { push: 'club-apply' } },
        { icon: 'store', tint: '#7A5E0E', title: '成为商家', sub: '让你的店成为一站', on: { push: 'merchant-intro' } }])}</section>`;
      // 发现 feed
      const feedList = (arr, kind, noun) => {
        if (loading) return A1.skel('cards', 2);
        const more = state === 'load-more-error'
          ? `<div class="a1-sec" style="margin-top:0;margin-bottom:28px">${A1.list([{ icon: 'wifioff', tint: '#9A5B00', title: `更多${noun}没有加载出来`, sub: '点按重试', on: { hs: '' }, dense: true }]).replace('class="a1-row', `data-hsfeed="retrymore" data-kind="${kind}" class="a1-row`)}</div>`
          : kind === 't' ? `<div class="a1-loadrow" data-hsfeed="more" data-kind="t"><i></i>正在加载</div>` : '<div class="a1-endrow">没有更多了</div>';
        return `<div data-hsfeed="list" data-kind="${kind}">${arr.map((t, i) => fcard(t, kind, i)).join('')}</div>${more}`;
      };
      const feed = `<section class="a1-sec" data-sec="feed">${A1.head('发现')}${ui.seg(['主题', '活动'], 0, 'hfeed', 'segmented')}<div style="height:20px"></div>${ui.pane('hfeed', 0, feedList(hs.feedTopics, 't', '主题'))}${ui.pane('hfeed', 1, feedList(hs.feedActivities, 'a', '活动'))}</section>`;
      if (state === 'locate' && A1.locAlert) ov = A1.locAlert();
      return `${ov}${top}${recoSec}${nearSec}${xmasSec}${makeSec}${feed}`;
    };
    d.bind = (root, ctx) => {
      const alive = () => root.isConnected;
      const hideTab = () => { if (alive() && (ctx.state === 'splash' || ctx.state === 'promo')) document.getElementById('tabbar').classList.add('hide'); };
      hideTab(); setTimeout(hideTab, 0);
      if (ctx.state === 'splash') { const ads = ['assets/fe-night.jpg', 'assets/home-search/fog.jpg', 'assets/home-search/friends.jpg']; let i = 0; const t = setInterval(() => { if (!alive() || i >= 2) return clearInterval(t); i++; const img = root.querySelector('[data-hsfeed="ad"]'); const bars = root.querySelectorAll('.a1-splash .prog i'); if (img) img.src = ads[i]; if (bars[i]) bars[i].classList.add('on'); }, 3000); }
      const more = root.querySelector('[data-hsfeed="more"][data-kind="t"]');
      if (more && typeof IntersectionObserver !== 'undefined') {
        const io = new IntersectionObserver((ents) => {
          if (!ents.some((e) => e.isIntersecting)) return; io.disconnect();
          setTimeout(() => { const list = root.querySelector('[data-hsfeed="list"][data-kind="t"]'); if (!list) return; list.insertAdjacentHTML('beforeend', hs.moreTopics.map((t, i) => fcard(t, 't', i)).join('')); more.outerHTML = '<div class="a1-endrow">没有更多了</div>'; }, 700);
        }, { root });
        io.observe(more);
      }
      root.querySelectorAll('[data-hsfeed="retrymore"]').forEach((b) => b.addEventListener('click', (e) => {
        e.stopPropagation(); const kind = b.dataset.kind; const sec = b.closest('.a1-sec'); sec.outerHTML = '<div class="a1-loadrow" data-a1-tmp><i></i>正在加载</div>';
        setTimeout(() => { const list = root.querySelector(`[data-hsfeed="list"][data-kind="${kind}"]`); if (kind === 't' && list) list.insertAdjacentHTML('beforeend', hs.moreTopics.map((t, i) => fcard(t, 't', i)).join('')); const tmp = root.querySelector('[data-a1-tmp]'); if (tmp) tmp.outerHTML = '<div class="a1-endrow">没有更多了</div>'; }, 800);
      }, true));
      if (ctx.state === 'locate' && A1.bindLoc) { A1.bindLoc(root); A1.hideTab(root); }
      if (ctx.state === 'refreshing' && !ctx.embedded) setTimeout(() => alive() && P.nav.setState('normal'), 1500);
    };
  }

  /* ======================= topic-list 推荐主题 (S) ======================= */
  {
    const d = def('topic-list');
    d.large = true;
    d.nav = { title: '推荐主题', right: [{ icon: 'search', label: '搜索', on: { push: 'search' } }, { icon: 'map', label: '地图', on: { push: 'search-map' } }] };
    const PLACE = ['黄浦区', '静安区', '浦东新区', '长宁区', '徐汇区', '黄浦区'];
    const all = () => P.data.topics.map((t, i) => Object.assign({}, t, { place: PLACE[i] }));
    const CATS = ['全部', '自由探索', '城市剧情', '玩法'];
    const row = (t, i) => `<div class="a1-trow rise" style="animation-delay:${i * 40}ms"${at({ push: 'topic-detail', params: { id: t.id } })} data-zoom>${A1.stamp(t.img, { w: 76, h: 92 })}<div class="tx"><b>${esc(t.title)}</b><span>${esc(t.sub)}</span><div class="r">${A1.dot(t.tag, 'red')}<span style="margin:0;font-size:13px;color:var(--ink2)">${esc(t.place)}</span></div></div><span class="pr">${t.price ? '¥' + t.price : '免费'}</span></div>`;
    const list = (arr) => arr.length ? arr.map(row).join('') : A1.cuv({ icon: 'route', title: '这个分类还没有主题' });
    d.render = ({ state }) => {
      const head = `<div class="subtitle">${esc(cityShort())} · ${all().length} 个主题</div>${state === 'offline' ? P.ui.offline() : ''}${ui.chips(CATS)}<div style="height:12px"></div>`;
      if (state === 'loading') return head + A1.skel('rows', 5);
      if (state === 'error') return head + A1.error({ title: '推荐主题没有加载出来' });
      if (state === 'empty') return head + A1.cuv({ icon: 'route', title: `${cityShort()}还没有推荐主题`, action: { label: '切换城市', on: { sheet: 'citySheet' } } });
      return `${state === 'refreshing' ? '<div class="a1-upd"><i></i>更新中…</div>' : ''}${head}<div data-a1tl>${list(all())}</div><div class="a1-endrow" style="padding-top:16px">没有更多了</div>`;
    };
    d.bind = (root, ctx) => {
      const chips = root.querySelector('.chips'); const box = root.querySelector('[data-a1tl]');
      if (chips && box) chips.addEventListener('click', (e) => { const b = e.target.closest('button'); if (!b) return; const cat = CATS[[...chips.children].indexOf(b)] || '全部'; box.innerHTML = list(all().filter((t) => cat === '全部' || t.tag === cat)); });
      if (ctx.state === 'refreshing') setTimeout(() => root.isConnected && P.nav.setState('normal'), 1500);
    };
  }

  /* ======================= activity-list 官方活动 (S) ======================= */
  {
    const d = def('activity-list');
    d.large = true;
    d.nav = { title: '官方活动', right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { title: '官方活动', items: [{ t: '我发布的', push: 'official-mine' }, { t: '邀约', push: 'official-inbox' }] } } }] };
    const EV = [
      { id: 'a1', title: '外滩夜行 · 冬夜篇', sub: '跟着灯光点亮整条外滩', tab: 0, status: '进行中', tone: 'ok', time: '12月1日 – 12月31日', n: 1284, pct: 37, img: 'assets/fe-night.jpg', mine: true, seal: '夜' },
      { id: 'a2', title: '苏州河胶片计划 · 全城接力', sub: '每人一站，拼出一条完整的河', tab: 0, status: '进行中', tone: 'ok', time: '11月20日 – 12月20日', n: 632, pct: 62, img: 'assets/shanghai-slice.jpg', seal: '河' },
      { id: 'a4', title: '圣诞颂歌 · 城市夜游', sub: '选一座城，去找圣诞树', tab: 1, status: '即将上线', tone: 'warn', time: '12月20日 – 12月26日', n: null, pct: -1, img: '', gap: '12月15日开放报名', seal: '颂' },
      { id: 'a5', title: '城市相机 · 秋日限定', sub: '用一卷胶片记住梧桐区', tab: 2, status: '已结束', tone: 'off', time: '10月1日 – 11月15日', n: 2310, pct: 100, img: 'assets/city-camera.jpg', mine: true, seal: '秋' },
    ];
    const EMPTY = ['没有进行中的活动', '没有即将上线的活动', '没有已结束的活动', '还没有参与的活动'];
    const card = (e, i) => `<div class="a1-ev rise" style="animation-delay:${i * 50}ms"${at({ push: 'official-detail', params: { id: e.id } })} data-zoom aria-label="${esc(e.title)}"><div class="cv">${e.img ? `<img src="${esc(e.img)}" alt="" loading="lazy">` : A1.seal(e.seal, { z: 72, rot: -6 })}</div><div class="bd"><div class="top"><b>${esc(e.title)}</b>${A1.dot(e.status, e.tone)}</div><div class="s">${esc(e.time)}${e.n != null ? ` · ${e.n.toLocaleString()} 人参与` : e.gap ? ` · ${esc(e.gap)}` : ''}</div>${e.pct >= 0 && e.pct < 100 ? `<div class="meter"><span class="bar"><i style="width:${e.pct}%"></i></span><span>全城点亮 ${e.pct}%</span></div>` : ''}</div></div>`;
    const evList = (tab, kw) => { const arr = EV.filter((e) => (tab === 3 ? e.mine : e.tab === tab) && (!kw || (e.title + e.sub).toLowerCase().includes(kw.toLowerCase()))); return arr.length ? arr.map(card).join('') : A1.cuv({ icon: tab === 1 ? 'clock' : 'calendar', title: kw ? '没有找到相关活动' : EMPTY[tab] }); };
    const segOf = (sel) => ui.seg(['进行中', '即将上线', '已结束', '我的'], sel, null, 'segmented').replace('data-seg', 'data-seg data-a1al="tabs"');
    d.render = ({ state }) => {
      const sel = state === 'signed-out' || state === 'denied' ? 3 : 0;
      const top = `<div class="a1-searchf">${I('search', 16)}<input placeholder="活动名称或城市" aria-label="搜索活动" data-a1al="kw"></div>${segOf(sel)}<div style="height:24px"></div>`;
      if (state === 'loading') return top + A1.skel('cards', 2);
      if (state === 'error') return top + A1.error({ title: '活动没有加载出来' });
      if (state === 'signed-out') return top + `<div data-a1al="out">${A1.signedOut({ icon: 'calendar', title: '登录后查看我的活动' })}</div>`;
      if (state === 'denied') return top + A1.cuv({ icon: 'lock', title: '当前身份不能查看这些活动', action: { label: '重试', on: { busy: '', 'busy-then': { state: 'normal' } } } });
      if (state === 'empty') return top + `<div data-a1al="out">${A1.cuv({ icon: 'calendar', title: EMPTY[0] })}</div>`;
      return (state === 'refreshing' ? '<div class="a1-upd"><i></i>更新中…</div>' : '') + top + `<div data-a1al="out">${evList(0, '')}</div>`;
    };
    d.bind = (root, ctx) => {
      if (ctx.state === 'refreshing') setTimeout(() => root.isConnected && P.nav.setState('normal'), 1500);
      if (!['normal', 'refreshing'].includes(ctx.state)) return;
      let tab = 0; const out = root.querySelector('[data-a1al="out"]'); const kw = root.querySelector('[data-a1al="kw"]');
      const draw = () => { out.innerHTML = evList(tab, kw.value.trim()); };
      root.querySelectorAll('[data-a1al="tabs"] button').forEach((b) => b.addEventListener('click', () => { tab = +b.dataset.p; draw(); }));
      kw.addEventListener('input', draw);
    };
  }

  /* ======================= merchant-intro 成为商家 (S, LIGHT) ======================= */
  {
    const d = def('merchant-intro');
    d.large = false;
    d.states = ['normal', 'loading', 'error', 'signed-out', 'applied', 'rejected', 'approved', 'has-clubs'];
    d.nav = { clear: true, title: '', right: [{ icon: 'share', label: '分享', on: { sheet: 'share' } }] };
    const MP = { sheet: 'mi-mp' };
    d.sheets = Object.assign({}, d.sheets, {
      'mi-mp': () => `${P.ui.sheetHead ? P.ui.sheetHead('在小程序中申请', false) : '<h4>在小程序中申请</h4>'}<div class="a1-mpcard"><div class="qr">${I('qr', 120)}</div><b>城瘾 · 商家入驻</b><span>微信扫码，或直接打开</span></div><div class="pad gap8" style="margin:16px 0 20px"><button class="btn primary a1-cta" data-dialog='{"title":"打开“微信”？","ok":"打开","then":{"toast":"正在打开微信小程序"}}'>打开微信小程序</button><button class="btn secondary" data-toast="链接已复制">复制链接</button></div>`,
    });
    const ben = [['map', '#1F6E5A', '出现在玩家地图上', '入驻后，你的店会作为据点出现在附近玩家的地图和主题里。'], ['route', '#B3202C', '成为主题的一站', '主题作者可以把你的店编进路线，玩家沿着路线走到你店门口。'], ['ticket', '#7A5E0E', '到店核销', '玩家到店出示核销码，你在商家端扫码核销。'], ['sparkle', '#33415C', '到店数据', '到访、核销、评价都在商家端。']];
    const FAQ = [['入驻要收费吗？', '入驻免费。玩家在你店里核销的权益，按与主题作者约定的方式结算。'], ['主理人可以申请吗？', '可以，但商家账号生效前须完成俱乐部移交。'], ['审核要多久？', '资料初审一般 1–3 个工作日，结果会出现在通知里。'], ['在哪里管理店铺？', '门店、核销和数据都在城瘾商家小程序里。']];
    const hero = `${A1.lightMark}<div class="a1-mhero"><img src="assets/home-search/shop.jpg" alt=""></div><div class="a1-mtitle"><h1 data-hero-title>成为商家</h1><p>让你的店成为城市据点</p></div>`;
    const steps = (done, cur) => `<div class="a1-tl">${[['提交申请', '12月11日 21:04'], ['资料初审', cur === 1 ? '预计 1–3 个工作日' : '12月12日 10:20'], ['审核结果', done >= 3 ? '已入驻' : done === 2 ? '未通过' : '等待中']].map(([t, s], i) => `<div class="st ${i < done ? 'done' : i === cur ? 'cur' : ''}"><span class="n">${i < done ? I('check', 14) : i + 1}</span><div><b>${t}</b><span>${s}</span></div></div>`).join('')}</div>`;
    const shop = (status, tone) => A1.list([{ img: 'assets/home-search/mer1.jpg', title: '河畔咖啡', sub: '静安区南苏州路 1247 号', value: A1.dot(status, tone), chev: false }]);
    d.render = ({ state }) => {
      if (state === 'loading') return hero + `<div class="a1-sec">${A1.skel('rows', 3)}</div>`;
      if (state === 'error') return hero + A1.error({ title: '申请状态没有加载出来' });
      if (state === 'applied' || state === 'has-clubs') {
        const xfer = state === 'has-clubs' ? `<div class="a1-sec">${A1.head('俱乐部移交')}${A1.list([['外滩夜行俱乐部', '已生效', 'ok', true], ['苏州河摄影社', '审核中', 'warn', false]].map(([n, s, t, can]) => ({ img: n[0] === '外' ? 'assets/club_apply_hero.jpg' : 'assets/shanghai-slice.jpg', title: n, sub: A1.dot(s, t), value: can ? '移交' : '', chev: can, on: can ? { dialog: { title: `移交「${n}」？`, msg: '选一位成员接任主理人。', ok: '选择成员', then: { toast: '已发出移交请求' } } } : { toast: '审核通过后才能移交' } })), { foot: '商家账号生效前，须完成俱乐部移交' })}</div>` : '';
        return hero + `<div class="a1-sec">${A1.head('入驻申请')}${shop('审核中', 'warn')}</div><div class="a1-sec" style="margin-top:16px">${steps(1, 1)}</div>${xfer}<div class="a1-sec">${A1.list([{ icon: 'bell', tint: '#5A4E42', title: '通知', sub: '审核结果会发到这里', on: { push: 'notifications' }, dense: true }])}</div><div style="height:40px"></div>`;
      }
      if (state === 'rejected') return hero + `<div class="a1-sec">${A1.head('入驻申请')}${shop('未通过', 'red')}</div><div class="a1-sec" style="margin-top:16px">${steps(2, 2)}</div><div class="a1-sec">${A1.list([{ icon: 'warn', tint: '#B3202C', title: '营业执照照片不清晰', sub: '重新上传清晰完整的照片', chev: false, dense: true }], { title: '原因' })}</div><div class="a1-mdock">${A1.cta('在小程序中修改', MP)}</div>`;
      if (state === 'approved') return hero + `<div class="a1-sec">${A1.head('入驻申请')}${shop('已入驻', 'ok')}</div><div class="a1-sec" style="margin-top:16px">${steps(3, -1)}</div><div class="a1-sec">${A1.list([{ icon: 'pin', tint: '#1F6E5A', title: '我的据点页', on: { push: 'poi-detail', params: { id: 'm1' } }, dense: true }])}</div><div class="a1-mdock">${A1.cta('打开商家小程序', MP, { icon: 'store' })}</div>`;
      const cta = state === 'signed-out' ? A1.cta('登录后申请', { push: 'login' }) : `${A1.cta('在小程序中申请', MP)}<button class="btn secondary" style="height:50px"${at(MP)}>认领已有门店</button>`;
      return hero + `<div class="a1-sec"><div class="a1-ben">${ben.map(([ic, c, t, dd]) => `<div${at({ dialog: { title: t, msg: dd, ok: '好', cancel: false, then: { toast: '' } } })}><span class="ic" style="background:${c}">${I(ic, 18)}</span><b>${t}</b></div>`).join('')}</div></div>
        <div class="a1-sec">${A1.head('入驻流程')}<div class="a1-tl">${[['在小程序中提交', '店铺、营业执照'], ['资料初审', '1–3 个工作日'], ['入驻', '出现在玩家地图上']].map(([t, s], i) => `<div class="st"><span class="n">${i + 1}</span><div><b>${t}</b><span>${s}</span></div></div>`).join('')}</div></div>
        <div class="a1-sec">${A1.list(FAQ.map(([q, ans]) => ({ title: q, dense: true, on: { dialog: { title: q, msg: ans, ok: '好', cancel: false, then: { toast: '' } } } })), { title: '常见问题' })}</div>
        <div class="a1-mdock">${cta}</div>`;
    };
    d.bind = null;
  }

  /* ======================= search 搜索 (S) ======================= */
  {
    const d = def('search');
    d.large = true; d.nav = { title: '搜索' };
    const bind0 = d.bind;
    d.render = ({ state, params }) => {
      if (state !== 'no-history' && !hs.history.length) hs.history = ['外滩', '夜行'];
      const hist = state === 'no-history' ? [] : hs.history;
      const cats = state === 'loading' ? A1.skel('rows', 3)
        : A1.list([{ icon: 'warn', tint: '#9A5B00', title: '类别没有加载出来', sub: '点按重试', on: { busy: '', 'busy-then': { state: 'normal' } }, dense: true }]);
      const catsHtml = state === 'loading' || state === 'error' ? cats : `<div class="a1-list">${hs.categories.map((c, i) => `<div class="a1-row dn" data-hscat="${esc(c.n)}" aria-label="搜索类别${esc(c.n)}"><span class="li" style="--t:${['#B8281F', '#9A5B00', '#33415C', '#3D2B1F', '#1F6E5A', '#7A2E3B', '#2E4A3A', '#5A4E42'][i]}">${I(c.i, 18)}</span><div class="tx"><b>${P.lang() === 'en' && c.n === '城市探索' ? 'Explore' : esc(c.n)}</b></div>${I('chev', 13).replace('<svg', '<svg class="cv"')}</div>`).join('')}</div>`;
      return `<div class="a1-searchf" style="display:flex">${I('search', 16)}<input data-hss="kw" enterkeyhint="search" placeholder="主题、活动、店铺" value="${esc(params.keyword || '')}" aria-label="搜索"><button class="x" data-hss="clear" aria-label="清除" hidden>${I('xmark', 9)}</button><button class="glass-btn plain" data-sheet="hs-filter" data-full aria-label="筛选" style="min-width:32px;height:32px;padding:0">${I('filter', 18)}</button></div>
        <div data-hss="hist"${hist.length ? '' : ' hidden'}><div class="a1-head" style="margin-top:8px"><h2 style="font-size:17px">最近</h2><button class="a1-more" data-dialog='{"title":"清除最近搜索？","ok":"清除","danger":true,"then":{"state":"no-history"}}'>清除</button></div><div class="a1-recent" data-hss="histlist">${hist.map((h) => `<button data-hskw="${esc(h)}">${I('clock', 14)}${esc(h)}</button>`).join('')}</div></div>
        <div class="a1-head" style="margin-top:24px"><h2 style="font-size:17px">热门</h2></div><div class="a1-recent">${hs.hot.map((h) => `<button data-hskw="${esc(h)}">${esc(h)}</button>`).join('')}</div>
        ${state === 'no-category' ? '' : `<div class="a1-gt">类别</div>${catsHtml}`}
        <div class="a1-sec" style="margin-top:20px">${A1.list([{ icon: 'map', tint: '#1F6E5A', title: '在地图上找', on: { push: 'search-map' }, dense: true }])}</div><div style="height:32px"></div>`;
    };
    d.bind = (root, ctx) => {
      if (bind0) bind0(root, ctx);
      // keep the history row in sync after a search (search.js writes the old markup into histlist)
      const hl = root.querySelector('[data-hss="histlist"]');
      if (hl) new MutationObserver(() => { if (hl.querySelector('button:not([data-hskw])') || [...hl.children].some((b) => !b.querySelector('svg'))) { const v = hs.history; hl.innerHTML = v.map((h) => `<button data-hskw="${esc(h)}">${I('clock', 14)}${esc(h)}</button>`).join(''); } }).observe(hl, { childList: true });
    };
  }

  /* ======================= city-picker 选择城市 (S) ======================= */
  {
    const d = def('city-picker');
    d.large = true;
    d.nav = { title: '选择城市', left: `<button class="glass-btn" data-back aria-label="关闭">${I('xmark', 18)}</button>` };
    const r0 = d.render;
    d.render = (ctx) => {
      // same data + hooks (data-hscity / data-hsidx / data-hsc) as search.js; presentation rebuilt: no in-content ✕, inset lists
      const html = r0(ctx)
        .replace(/<button class="sh-x" data-back[^>]*>[\s\S]*?<\/button>/, '')
        .replace('<div class="pick-bar"><div class="searchf">', '<div class="a1-searchf">')
        .replace('</div></div>\n        <div class="group-title">当前定位</div>', '</div>\n        <div class="group-title">当前定位</div>');
      return html;
    };
  }

  /* ======================= restyles in place ======================= */
  const tweak = (id, fn) => { const d0 = def(id); if (!d0) return; const r = d0.render; d0.render = (ctx) => fn(r(ctx), ctx); };
  // notifications: Telegram rows; the in-content 全部标为已读 lives in the toolbar ⋯; labels not explanations
  tweak('notifications', (h, ctx) => h
    .replace(/<div class="between" style="margin:12px 16px 4px"><span class="small muted" data-hs-unread>([^<]*)<\/span><button class="btn small secondary" data-hs="notifAll">全部标为已读<\/button><\/div>/, '<div class="a1-gt" style="margin:16px 36px 4px" data-hs-unread>$1</div>')
    .replace('有人点赞、评论，或者你报名的活动快开始时，会在这里告诉你', '')
    .replace(/class="seg cyt cyt-fill"/, 'class="seg cyt cyt-segmented"'));
  if (def('notifications')) { def('notifications').large = true; def('notifications').nav = { title: '通知', right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '全部标为已读', hs: 'notifAll' }, { t: '通知设置', push: 'notify-settings' }] } } }] }; }
  tweak('my-likes', (h) => h.replace(/class="seg cyt cyt-fill"/, 'class="seg cyt cyt-segmented"'));
  if (def('my-likes')) def('my-likes').large = true;
  tweak('notify-settings', (h) => h.replace('<div class="group-foot">进行中的漫游显示在灵动岛</div>', ''));
  tweak('scan-entry', (h, ctx) => h.replace('把门店、活动或主题上的城瘾码放进框里', '对准城瘾码').replace('你在 30 米内，可以直接开始这一站', '30 米内'));
  tweak('search-results', (h) => h.replace('没有和「', '换个关键词试试「').replace('」相关的主题、活动、帖文、俱乐部或商家', '」'));
  tweak('square', (h) => h);
})(window.Proto);
