/* home-search lane: home-feed (the scroll below the home hero), topic-list, activity-list, merchant-intro. */
(function (P) {
  'use strict';
  const H = P.hs; const K = H.K; const hs = H.data; const a = H.attrs; const esc = P.esc; const I = P.icon;
  const cityShort = () => hs.city.replace(/市$/, '');

  /* ======================= home-feed ======================= */
  /* pages/index/index.wxml below #sec-hero: #sec-reco · #sec-nearby · #sec-club · #sec-shop · #sec-pub · #sec-xmas · #sec-feed,
     plus the v3-locprompt card, the hx-pop 圣诞弹窗 and the hx-splash 开屏 (owner 12-17: exactly the mini-program). */
  // utils/index/home-xmas.js CITIES (covers live on OSS; the prototype reuses local photos)
  const XMAS = [
    ['sh', '上海', 18, '梧桐小马路到外滩江边，大树小店一路收集', '16:00 出发，蓝调时刻亮灯'],
    ['hk', '香港', 22, '冬日小镇三区连灯，维港边一路收集大树', '17:00 出发，18:00 亮灯后看光影秀'],
    ['mo', '澳门', 17, '葡式前地看童话树，路氹度假村比巨树', '17:00 出发，前地亮灯后转路氹'],
    ['hrb', '哈尔滨', 5, '中央大街面包石路上，老建筑穹顶配圣诞灯', '15:30 出发，16:30 天黑亮灯'],
    ['bj', '北京', 15, '王府井酒店大堂到三里屯礼盒楼，红墙城里找树', '16:30 出发，17:30 老建筑亮灯'],
    ['sz', '深圳', 9, '后海、福田、宝安三片商圈，海风里找大树', '17:00 出发，天黑亮灯后逛'],
    ['gz', '广州', 10, '天河路音乐盒到珠江边灯光节，再去沙面老街', '17:00 出发，18:30 灯光节开场'],
    ['cd', '成都', 5, '东大街两棵星愿树，到建设路的 18 米星光树', '17:00 出发，18:30 亮灯'],
    ['qd', '青岛', 10, '红瓦老城老建筑到海边灯塔，带着海风找树', '15:30 出发，17:00 灯塔边点灯'],
    ['tj', '天津', 8, '老建筑、洋楼和海河，树少但夜景足', '16:30 出发，海河边看亮灯'],
    ['xa', '西安', 10, '城墙根下，老街配圣诞树', '16:30 出发，17:40 天黑亮灯后'],
  ];
  const XIMG = ['assets/fe-night.jpg', 'assets/city-camera.jpg', 'assets/home-search/fog.jpg', 'assets/shanghai-slice.jpg', 'assets/home-search/friends.jpg', 'assets/flavor-tour.jpg'];
  const XC = XMAS.map((c, i) => ({ id: c[0], name: c[1], trees: c[2], blurb: c[3], best: c[4], img: XIMG[i % XIMG.length], no: i + 1 }));
  const XTREES = XC.reduce((n, c) => n + c.trees, 0);
  P.xcx && P.xcx.css && P.xcx.css('xcx-home-feed', `
.screen[data-page="home"] .xf-chev[data-hsfeed="next"]{display:block}
.xf-chev{position:absolute;left:50%;top:87.4%;width:11px;height:11px;margin-left:-5.5px;border-right:2px solid rgba(255,255,255,.45);border-bottom:2px solid rgba(255,255,255,.45);transform:rotate(45deg);z-index:3;cursor:pointer}
.${K}label .xf-link{font-weight:700;color:#fff;background:none;border:0;font-size:14.5px;min-height:32px;cursor:pointer;padding:0}
.xf-reco{flex:none;position:relative;width:331px;height:100%;border-radius:10px;overflow:hidden;background:#1C1C1E;cursor:pointer}
.xf-reco img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
.xf-reco::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.15) 35%,rgba(2,1,5,.94) 100%)}
.xf-reco .xf-b{position:absolute;left:16px;right:16px;bottom:18px;z-index:1}
.xf-reco .xf-tg{display:flex;gap:6px;margin-bottom:8px;flex-wrap:wrap}
.xf-reco .xf-tg span{padding:4px 9px;border-radius:999px;font:500 11px var(--sys)}
.xf-reco .xf-tg .beta{background:rgba(10,132,255,.2);color:#F8F8F8;font-weight:700}
.xf-reco .xf-tg .acc{background:#1C1C1E;border:.5px solid #F8F8F8;color:#C7C7C7}
.xf-reco .xf-t{font:700 29px/1.16 var(--sysd);color:#F8F8F8}
.xf-reco .xf-m{margin-top:8px;font-size:12px;color:#C7C7C7;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.xf-bar{position:absolute;left:21px;top:85%;width:119px;height:3px;background:rgba(255,255,255,.25);z-index:2}
.xf-bar i{display:block;height:100%;background:#fff;transition:transform .2s linear}
.${K}page .${K}rail.xf-ev{gap:23px;padding:0 21px}
.xf-ev .${K}ev{width:204px}.xf-ev .${K}ev .im{width:204px;height:286px;border-radius:13px}
.xf-ev .${K}ev .t{margin-top:12px;font:700 16px var(--sysd)}
.xf-kt{position:absolute;left:21px;right:21px;top:29.1%;height:35.5%;border-radius:15px;overflow:hidden;background:#000}
.xf-kt i{position:absolute;border-radius:50%;animation:${K}pop 2.4s var(--spring) infinite alternate}
.xf-pubcopy{position:absolute;left:21px;right:21px;top:67%;z-index:2;display:flex;flex-direction:column;align-items:flex-start}
.xf-pubcopy .bd{font-size:14.5px;line-height:1.7;color:rgba(255,255,255,.82)}
.${K}page .${K}wbtn{height:46px;padding:0 27px;border-radius:23px;font:700 15.5px var(--sys);margin-top:18px}
.${K}page .${K}copy{left:21px;right:21px;bottom:15.2%}
.${K}page .${K}copy .lead{font:800 25px/1.25 var(--sysd);margin-bottom:10px}
.${K}page .${K}copy .bd{font-size:14.5px}
.xf-photo-shade{position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.55) 0%,rgba(0,0,0,0) 30%,rgba(0,0,0,.35) 55%,rgba(0,0,0,.85) 100%)}
.xf-xmas{background:#000}
.xf-xmas .xf-fd{position:absolute;left:0;right:0;height:30%;z-index:1}.xf-xmas .xf-fd.t{top:0;background:linear-gradient(180deg,#000,rgba(0,0,0,.75) 35%,rgba(0,0,0,0))}.xf-xmas .xf-fd.b{bottom:0;background:linear-gradient(0deg,#000,rgba(0,0,0,.7) 35%,rgba(0,0,0,0))}
.xf-xrail{position:absolute;left:0;right:0;top:28.4%;height:58%;z-index:2;display:flex;gap:13.5px;overflow-x:auto;padding:0 21px;scrollbar-width:none;scroll-snap-type:x mandatory}
.xf-xrail::-webkit-scrollbar{display:none}
.xf-xrail .${K}xc{width:288px;border-radius:19px}
.xf-xrail .${K}xc .ft b{font:800 21px/1.2 var(--sysd)}
.xf-xrail .${K}xc .ft p{font-size:12.5px}
.xf-xrail .${K}xbtn{height:37px;padding:0 23px;border-radius:19px;font:800 13.5px var(--sys)}
.xf-dots{position:absolute;left:21px;top:88%;display:flex;gap:6px;z-index:2}
.xf-dots i{width:6px;height:6px;border-radius:3px;background:rgba(244,235,221,.4);transition:width .2s}.xf-dots i.on{width:17px;background:#F4EBDD}
.xf-feed{padding-top:32px;padding-bottom:12px;background:#000}
.xf-feed>.seg{margin:0 16px 12px}
.xf-feed .${K}fitem{margin:0 16px 24px}
.xf-feed .${K}fcard{height:248px;border-radius:22px;background:#F0F0EE}
.xf-feed .${K}fcard .l{left:16px;right:16px;bottom:16px}
.xf-feed .${K}fcard .e{font:400 13px/19.5px var(--sys);color:rgba(255,255,255,.78)}
.xf-feed .${K}fcard .t{font:800 22px/33px var(--sysd);margin:0;color:#fff}
.xf-feed .${K}tag{max-width:60px;padding:3px 8px;border-radius:999px;background:rgba(255,255,255,.2);font:600 10px/15px var(--sys);margin:6px 4px 0 0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.xf-feed .${K}status{margin-top:3px;padding:2px 12px 0}
.xf-feed .${K}srow{min-height:0;padding:11px 0;border-bottom:.5px solid rgba(255,255,255,.08);font-size:14px}
.xf-feed .${K}srow:last-child{border-bottom:0}
.xf-feed .${K}srow .k{font-size:12px;color:#A8A8A8}.xf-feed .${K}srow .v{color:#C7C7C7}.xf-feed .${K}srow .v.price{color:#F8F8F8;font-weight:700}
.xf-more{text-align:center;padding:14px 0;font-size:12px;color:#A8A8A8}.xf-more.end{color:#C7C7C7}
.xf-inl{display:flex;align-items:center;gap:10px;margin:0 16px 12px;padding:12px 14px;border-radius:16px;background:#141416;font-size:13px}
.xf-inl b{flex:1;font-weight:600}.xf-inl button{border:0;border-radius:999px;background:#F8F8F8;color:#0A0A0A;font:600 12px var(--sys);height:32px;padding:0 14px;cursor:pointer}
.xf-sync{position:absolute;left:50%;transform:translateX(-50%);top:31%;z-index:5;padding:6px 14px;border-radius:999px;background:rgba(28,28,30,.82);font-size:11px;color:#A8A8A8;white-space:nowrap}
.xf-loc{margin:16px 16px 0;padding:16px;border-radius:20px;background:#141416;display:flex;flex-direction:column;gap:8px}
.xf-loc b{font:700 18px var(--sysd);color:#F8F8F8}.xf-loc p{margin:0;font-size:14px;line-height:1.6;color:#C7C7C7}
.xf-loc .xf-acts{display:flex;gap:12px;margin-top:8px}.xf-loc .xf-acts button{flex:1;min-height:44px;border:0;border-radius:12px;font:600 14px var(--sys);background:#0A0A0B;color:#F8F8F8;cursor:pointer}.xf-loc .xf-acts button.p{background:#F8F8F8;color:#0A0A0A}
.xf-ov{position:sticky;top:0;height:0;z-index:60}
.xf-ov>div{position:absolute;left:0;top:0;width:100%;height:874px}
.xf-splash,.xf-pop{position:absolute;inset:0}
.xf-splash{background:#000}
.xf-splash img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
.xf-splash .xf-prog{position:absolute;left:16px;right:110px;top:60px;display:flex;gap:4px;z-index:2}
.xf-splash .xf-prog i{flex:1;height:3px;border-radius:2px;background:rgba(255,255,255,.35)}.xf-splash .xf-prog i.on{background:#fff}
.xf-splash .xf-nm{position:absolute;left:21px;bottom:110px;display:flex;flex-direction:column;font:700 50px/1 var(--cond);color:#fff;text-transform:uppercase;z-index:2}
.xf-splash .xf-nm small{margin-top:6px;font-size:21px;letter-spacing:.04em}
.xf-splash .xf-skip{position:absolute;right:16px;bottom:60px;height:38px;padding:0 21px;border-radius:19px;border:1.5px solid #fff;background:rgba(0,0,0,.35);color:#fff;font:400 14.5px var(--sys);z-index:2;cursor:pointer}
.xf-pop{background:rgba(0,0,0,.6);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:21px}
.xf-pop .xf-cd{position:relative;width:307px;height:350px;border-radius:23px;overflow:hidden;background:#F3EBDD}
.xf-pop .xf-dt{position:absolute;left:0;right:0;top:0;height:46%;background-image:radial-gradient(#2340A8 30%,transparent 32%);background-size:7px 7px}
.xf-pop .xf-dt::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(243,235,221,0) 40%,#F3EBDD)}
.xf-pop .xf-bg{position:absolute;left:19px;top:21px;display:flex;flex-direction:column;padding:6px 10px 2px;background:#F3EBDD;color:#2340A8;font:700 50px/.92 var(--cond)}
.xf-pop .xf-pb{position:absolute;left:19px;right:19px;top:200px;display:flex;flex-direction:column;color:#2340A8}
.xf-pop .xf-pb small{font:700 13.5px var(--sys)}.xf-pop .xf-pb b{margin:4px 0 15px;font:700 23px var(--sysd)}
.xf-pop .xf-pb button{height:46px;border:0;border-radius:23px;background:#2340A8;color:#F3EBDD;font:700 15.5px var(--sys);cursor:pointer}
.xf-pop .xf-x{width:44px;height:44px;border-radius:22px;border:2px solid #fff;background:none;color:#fff;font-size:25px;line-height:1;cursor:pointer}
`);
  const homeOv = (state) => {
    if (state === 'splash') return `<div class="xf-splash" data-hsfeed="splash"><img data-hsfeed="ad" src="assets/fe-night.jpg" alt="">${P.xcx && P.xcx.snow ? P.xcx.snow() : ''}<div class="xf-prog"><i class="on"></i><i></i><i></i><i></i></div><div class="xf-nm"><span>CHEIN</span><small>MERRY CHRISTMAS</small></div><button class="xf-skip" data-state="normal" aria-label="跳过开屏">跳过</button></div>`;
    if (state === 'promo') return `<div class="xf-pop" role="dialog" aria-label="圣诞活动"><div class="xf-cd"><div class="xf-dt"></div><div class="xf-bg"><span>MERRY</span><span>CHRISTMAS</span></div><div class="xf-pb"><small>12.20 — 12.26</small><b>圣诞颂歌 · 城市夜游</b><button data-hs="promoGo" aria-label="去看看圣诞颂歌">去看看</button></div></div><button class="xf-x" data-state="normal" aria-label="关闭">×</button></div>`;
    return '';
  };
  P.xcx = P.xcx || {}; P.xcx.homeOv = (state) => { const h = homeOv(state); return h ? `<div class="xf-ov"><div>${h}</div></div>` : ''; };
  P.page({
    id: 'home-feed', title: '首页', area: '首页', route: '/pages/index/index', // embedded under the home hero; opened on its own it is a pushed page
    states: ['normal', 'loading', 'error', 'empty', 'refreshing', 'load-more-error', 'locate', 'splash', 'promo'],
    nav: (ctx) => (['splash', 'promo'].includes(ctx.state) ? false : { clear: true, title: '' }),
    render: (ctx) => {
      const { state } = ctx;
      const loading = state === 'loading'; const error = state === 'error'; const empty = state === 'empty'; const refreshing = state === 'refreshing';
      const chev = '<span class="xf-chev" data-hsfeed="next" role="button" aria-label="下一屏"></span>';
      const box = (html) => `<div class="${K}stbox">${html}</div>`;
      const X = P.xcx;
      /* overlays: hx-splash 开屏 / hx-pop 圣诞弹窗 (the home hero draws them itself, above the hero) */
      const ov = ctx.embedded ? '' : homeOv(state);
      /* x-fix6 L2-1 首页城市定位同意 —— 非阻塞卡片 */
      const loc = state === 'locate' ? `<div class="xf-loc"><b>首页城市定位</b><p>精确位置会发送给城瘾以确定首页城市，之后自动定位，不用于附近排序。</p><div class="xf-acts"><button data-hs="locNo">暂不定位</button><button class="p" data-busy data-busy-then='{"state":"normal"}' data-hs-after="已定位到上海市">同意定位</button></div></div>` : '';

      /* 推荐主题 — hidden entirely when there is nothing (wx:if recoCards.length || err || loading) */
      let reco;
      if (loading) reco = `<div style="padding:0 21px">${'<div class="sk" style="height:100%;min-height:340px;border-radius:22px"></div>'}</div>`;
      else if (error) reco = box(X.error({ title: '推荐主题加载失败' }));
      else reco = `<div class="${K}rail" data-hsfeed="rail" style="gap:13.5px;padding:0 21px">${hs.reco.map((t) => `<div class="xf-reco"${a({ push: 'topic-detail', params: { id: t.id } })}><img src="${t.img}" alt=""><div class="xf-b"><div class="xf-tg">${t.beta ? '<span class="beta">Beta 试玩</span>' : ''}<span class="acc">${esc(t.tag)}</span></div><div class="xf-t">${esc(t.title)}</div><div class="xf-m">${esc(t.metaLine)}</div></div></div>`).join('')}</div>`;
      const recoSec = empty ? '' : `<section class="${K}page" data-sec="reco"><div class="${K}head"><span class="${K}zh">推荐主题</span><span class="${K}en">EDITOR'S PICKS</span></div><div class="${K}label"><span>主题 THEMES</span><button class="xf-link" data-push="ticket-wallet" aria-label="票夹">票夹</button></div>${refreshing ? '<div class="xf-sync" role="status">正在更新推荐主题…</div>' : ''}<div class="${K}body">${reco}</div>${!loading && !error ? `<div class="xf-bar"><i data-hsfeed="bar" style="width:${100 / hs.reco.length}%"></i></div>` : ''}${chev}</section>`;

      /* 附近活动 */
      let near;
      if (loading) near = `<div class="${K}rail xf-ev">${'<div style="flex:none;width:204px"><div class="sk" style="height:286px;border-radius:13px"></div><div class="sk" style="height:18px;width:70%;margin-top:12px"></div></div>'.repeat(2)}</div>`;
      else if (error) near = box(X.error({ title: '附近活动加载失败' }));
      else if (empty) near = box(X.empty({ title: '附近暂时没有活动' }));
      else near = `<div class="${K}rail xf-ev">${hs.nearby.map((n, i) => `<div class="${K}ev"${a({ push: 'activity-detail', params: { id: n.id } })} aria-label="${esc(n.name)}"><div class="im"><img src="${n.img}" alt="" loading="lazy"><span class="dt">${i === 0 ? '进行中' : '随时开玩'}</span><span class="ds">${esc(n.dist)}</span></div><div class="t">${esc(n.name)}</div></div>`).join('')}${hs.upcoming.map((n) => `<div class="${K}ev"${a({ push: 'activity-detail', params: { id: n.id } })}><div class="im"><img src="${n.img}" alt="" loading="lazy"><span class="dt">${esc(n.remaining || '即将开始')}</span></div><div class="t">${esc(n.name)}</div></div>`).join('')}</div>`;
      const nearSec = `<section class="${K}page" data-sec="nearby"><div class="${K}head"><span class="${K}zh">附近活动</span><span class="${K}en">NEARBY EVENTS</span></div><div class="${K}label"><span>活动</span></div>${refreshing ? '<div class="xf-sync" role="status">正在更新附近活动…</div>' : ''}<div class="${K}body">${near}</div>${chev}</section>`;

      const photo = (sec, img, zh, en, lead, body, btn, on) => `<section class="${K}page" data-sec="${sec}"><img class="${K}fill" src="${img}" alt=""><div class="xf-photo-shade"></div><div class="${K}head"><span class="${K}zh">${zh}</span><span class="${K}en">${en}</span></div><div class="${K}copy"><span class="lead">${lead}</span><span class="bd">${body}</span><button class="${K}wbtn"${a(on)} aria-label="${btn}">${btn}</button></div></section>`;
      const club = photo('club', 'assets/home-search/club.jpg', '成为俱乐部', 'CLUBS', '把同好聚在一起。', '建一个俱乐部，带成员去走城市主题、办线下活动。成员报名、签到和结算都在城瘾里完成。', '创建俱乐部', { tab: 'clubs' });
      const shop = photo('shop', 'assets/home-search/shop.jpg', '成为商家', 'MERCHANTS', '让你的店成为城市据点。', '玩家沿着路线走到你店门口，打卡、停留、消费。入驻后你的店会出现在附近玩家的地图和主题里。', '申请入驻', { push: 'merchant-intro' });
      const pub = `<section class="${K}page" data-sec="pub"><div class="${K}head"><span class="${K}zh">发布你的城市主题</span><span class="${K}en">PUBLISH YOUR CITY THEME</span></div><div class="xf-kt" data-hsfeed="conf">${dots(40, ['#FF453A', '#FFD60A', '#30D158', '#0A84FF', '#BF5AF2', '#F8F8F8'])}</div><div class="xf-pubcopy"><span class="bd">在一座城里挑几个地点，给每个地点配一个玩法——解谜、拍照打卡、问答、寻物，多个玩法串成一条路线，再写一段只属于那里的故事，就是你的城市主题。</span><button class="${K}wbtn" data-tab="publish" aria-label="去发布">去发布</button></div>${chev}</section>`;
      const pac = `<div class="${K}xc" data-push="xmas-intro" aria-label="圣诞寻树，选一座城" style="background:#000"><div class="${K}pac" data-hsfeed="pac" style="height:336px">${Array.from({ length: 9 }, (_, i) => `<i class="${i % 4 === 3 ? 'big' : ''}" style="left:${24 + i * 28}px;top:168px;background:${i % 4 === 3 ? '#FF6A1F' : '#F4D6B0'}"></i>`).join('')}<span class="pm" style="left:4px;top:160px"></span></div><div class="ft" style="top:336px;padding-top:12px;justify-content:flex-start;background:linear-gradient(180deg,rgba(0,0,0,0),#000 45%)"><b>选一座城，去找圣诞树</b><p>${XC.length} 座城、${XTREES} 棵树，一路走一路收集。往左滑选城。</p><small>改编自狄更斯《圣诞颂歌》（1843）</small></div></div>`;
      const xmas = `<section class="${K}page xf-xmas" data-sec="xmas"><div class="xf-fd t"></div><div class="xf-fd b"></div><div class="${K}head"><span class="${K}zh">圣诞颂歌</span><span class="${K}en">CHRISTMAS CAROL</span></div><div class="xf-xrail" data-hsfeed="xrail">${pac}${XC.map((c) => `<div class="${K}xc"><img class="${K}fill" src="${c.img}" alt="" loading="lazy"><span class="no">${c.no} / ${XC.length}</span><div class="ft"><b>${esc(c.name)}</b><p>${esc(c.blurb)}</p><div class="m"><span>${c.trees} 棵树</span><span>${esc(c.best)}</span></div><button class="${K}xbtn"${a({ push: 'xmas-hunt', params: { city: c.id } })} aria-label="进入${esc(c.name)}">进入</button></div></div>`).join('')}</div><div class="xf-dots" data-hsfeed="xdots"><i class="on"></i>${'<i></i>'.repeat(XC.length)}</div></section>`;

      /* #sec-feed 主题 / 活动 (cy-tabs variant=wide) */
      const feedList = (arr, kind, noun) => {
        if (loading) return X.skFeed(2).replace('class="xsk"', 'class="xsk" style="padding:0 16px"');
        if (error) return `<div class="xf-inl" role="alert"><b>${noun}列表加载失败</b><button data-busy data-busy-then='{"state":"normal"}'>重试</button></div>`;
        if (empty) return X.empty({ title: `暂时没有${noun}` });
        const more = state === 'load-more-error'
          ? `<div class="xf-inl" role="alert"><b>更多${noun}加载失败</b><button data-hsfeed="retrymore" data-kind="${kind}">重试</button></div>`
          : `<div class="xf-more${kind === 't' ? '' : ' end'}" data-hsfeed="more" data-kind="${kind}">${kind === 't' ? '正在加载更多' : '· 没有更多了 ·'}</div>`;
        return `<div data-hsfeed="list" data-kind="${kind}">${arr.map((t, i) => H.feedItem(t, kind, i)).join('')}</div>${more}`;
      };
      const feed = `<section class="xf-feed" data-sec="feed">${P.ui.seg(['主题', '活动'], 0, 'hfeed', 'wide')}${P.ui.pane('hfeed', 0, feedList(hs.feedTopics, 't', '主题'))}${P.ui.pane('hfeed', 1, feedList(hs.feedActivities, 'a', '活动'))}</section>`;

      return `${ov ? `<div class="xf-ov"><div>${ov}</div></div>` : ''}${loc}${recoSec}${nearSec}${club}${shop}${pub}${xmas}${feed}`;
    },
    bind: (root, ctx) => {
      // splash / promo cover the tab bar; deferred so it runs after the framework's own updateTabbar on push
      const hideTab = () => { if (root.isConnected && (ctx.state === 'splash' || ctx.state === 'promo')) document.getElementById('tabbar').classList.add('hide'); };
      hideTab(); setTimeout(hideTab, 0);
      const alive = () => root.isConnected;
      // carousel progress bar
      const rail = root.querySelector('[data-hsfeed="rail"]'); const bar = root.querySelector('[data-hsfeed="bar"]');
      if (rail && bar) rail.addEventListener('scroll', () => { const max = rail.scrollWidth - rail.clientWidth || 1; const w = 100 / hs.reco.length; bar.style.transform = `translateX(${(rail.scrollLeft / max) * (100 / w - 1) * 100}%)`; });
      // xmas rail dots follow the page (onXmasRail)
      const xr = root.querySelector('[data-hsfeed="xrail"]'); const xd = root.querySelectorAll('[data-hsfeed="xdots"] i');
      if (xr) xr.addEventListener('scroll', () => { const k = Math.round(xr.scrollLeft / 301.5); xd.forEach((d, i) => d.classList.toggle('on', i === k)); }, { passive: true });
      // chevron: snap to the next section
      const fw = root.querySelector('.home-feedwrap');
      root.querySelectorAll('[data-hsfeed="next"]').forEach((b) => b.addEventListener('click', () => { const sec = b.closest('section'); const nx = sec && sec.nextElementSibling; if (nx) root.scrollTo({ top: nx.offsetTop + (fw && fw.contains(nx) ? fw.offsetTop : 0), behavior: 'smooth' }); }));
      // pac-man eats the dots on the Christmas card
      const pac = root.querySelector('[data-hsfeed="pac"]');
      if (pac) { let step = 0; const pm = pac.querySelector('.pm'); const ds = pac.querySelectorAll('i'); const t = setInterval(() => { if (!alive()) return clearInterval(t); step = (step + 1) % (ds.length + 2); pm.style.left = (4 + step * 28) + 'px'; ds.forEach((d, i) => { d.style.opacity = i < step ? 0 : 1; }); }, 420); }
      // splash: four clips, progress bars fill one after another, then the home shows (nextSplash / endSplash)
      if (ctx.state === 'splash') { const ads = ['assets/fe-night.jpg', 'assets/home-search/fog.jpg', 'assets/home-search/friends.jpg', 'assets/city-camera.jpg']; let i = 0; const t = setInterval(() => { if (!alive() || ctx.state !== 'splash') return clearInterval(t); i++; if (i >= ads.length) { clearInterval(t); P.nav.setState('normal'); return; } const img = root.querySelector('[data-hsfeed="ad"]'); const bars = root.querySelectorAll('.xf-splash .xf-prog i'); if (img) img.src = ads[i]; if (bars[i]) bars[i].classList.add('on'); }, 3000); }
      // infinite feed: when the end marker scrolls into view, append the next page once
      const more = root.querySelector('[data-hsfeed="more"][data-kind="t"]');
      if (more) {
        const io = new IntersectionObserver((ents) => {
          if (!ents.some((e) => e.isIntersecting)) return; io.disconnect();
          setTimeout(() => { const list = root.querySelector('[data-hsfeed="list"][data-kind="t"]'); if (!list) return; list.insertAdjacentHTML('beforeend', hs.moreTopics.map((t, i) => H.feedItem(t, 't', i)).join('')); more.textContent = '· 没有更多了 ·'; more.classList.add('end'); }, 700);
        }, { root });
        io.observe(more);
      }
      root.querySelectorAll('[data-hsfeed="retrymore"]').forEach((b) => b.addEventListener('click', () => {
        const kind = b.dataset.kind; const banner = b.closest('.xf-inl'); b.textContent = '…';
        setTimeout(() => { const list = root.querySelector(`[data-hsfeed="list"][data-kind="${kind}"]`); if (kind === 't') list.insertAdjacentHTML('beforeend', hs.moreTopics.map((t, i) => H.feedItem(t, 't', i)).join('')); banner.outerHTML = '<div class="xf-more end">· 没有更多了 ·</div>'; }, 800);
      }));
      // refreshing → settles back to normal like a pull-to-refresh
      if (ctx.state === 'refreshing' && ctx.params.auto) { delete ctx.params.auto; setTimeout(() => alive() && P.nav.setState('normal'), 1400); }
      const after = root.querySelector('[data-hs-after]'); if (after) after.addEventListener('click', () => setTimeout(() => P.toast(after.dataset.hsAfter), 950));
    },
  });
  H.acts.locNo = () => { P.nav.setState('normal'); P.toast('已使用默认城市：' + hs.city); };
  H.acts.promoGo = () => { P.nav.setState('normal'); setTimeout(() => P.nav.push('xmas-intro'), 50); };
  function dots(n, colors) { let s = ''; for (let i = 0; i < n; i++) { const sz = 6 + (i % 4) * 3; s += `<i style="left:${(i * 37) % 96}%;top:${(i * 53) % 92}%;width:${sz}px;height:${sz}px;background:${colors[i % colors.length]};animation-delay:${(i % 7) * 0.3}s"></i>`; } return s; }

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
  /* pages/activity/list/index.wxml: cy-nav-bar 官方活动 → cy-search → cy-tabs chip → 摘要行(我发布的 / 邀约) → 活动卡;
     卡 = 4:3 封面(无封面时 cover-route 兜底) + 标题 / 状态章 / 副题 / 时间·城市·人数 / 全城已点亮。 */
  const EV = [
    { id: 'a1', title: '外滩夜行档案', sub: '', tab: 0, status: '进行中', live: true, time: '进行中', city: '上海', n: null, pct: 62, img: '' },
    { id: 'a4', title: '苏州河夜行计划', sub: '沿河点亮三处城市记忆', tab: 1, status: '即将开始', live: false, time: '9月6日 19:00—21:00', city: '上海', n: 42, pct: -1, img: '' },
    { id: 'a5', title: '城市相机 · 秋日限定', sub: '用一卷胶片记住梧桐区', tab: 2, status: '已结束', live: false, time: '已结束', city: '上海', n: 2310, pct: -1, img: 'assets/city-camera.jpg' },
  ];
  const TABS = ['进行中', '即将上线', '已结束', '我的'];
  const EMPTY = ['暂无进行中的活动', '暂无即将上线的活动', '暂无已结束的活动', '还没有参与的官方活动'];
  P.xcx && P.xcx.css && P.xcx.css('xcx-activity-list', `
.oe-top{position:sticky;top:100px;z-index:10;background:#000;padding:8px 16px 0}
.oe-search{display:flex;align-items:center;gap:8px;min-height:44px;padding:0 12px;border-radius:999px;background:#3B3B3D;box-shadow:inset 0 0 0 1px rgba(255,255,255,.08);color:#A8A8A8}
.oe-search input{flex:1;min-width:0;background:none;border:0;outline:none;color:#F2F2F4;font:400 14px var(--sys)}
.oe-search input::placeholder{color:#9E9E9E}
.oe-tabs{display:flex;gap:8px;padding:19px 0 15px;overflow-x:auto;scrollbar-width:none}
.oe-tabs button{flex:none;height:auto;padding:8px 15px;border:0;border-radius:999px;background:#1C1C1E;color:#F8F8F8;font:400 12px var(--sys);cursor:pointer}
.oe-tabs button.sel{background:#F8F8F8;color:#0A0A0A;font-weight:500}
.oe-sum{display:flex;align-items:center;justify-content:space-between;gap:8px;margin-bottom:4px}
.oe-sum>span{font-size:11px;color:#A8A8A8}
.oe-links{display:flex;align-items:center;gap:4px;margin-right:-8px}
.oe-links button{display:flex;align-items:center;gap:4px;min-height:44px;min-width:44px;padding:0 8px;border:0;background:none;color:#F8F8F8;font:400 11px var(--sys);cursor:pointer}
.oe-list{padding:8px 16px 24px}
.oe-card{background:#0A0A0B;border:1px solid rgba(255,255,255,.08);border-radius:22px;overflow:hidden;margin-bottom:12px;cursor:pointer;animation:${K}rise .45s var(--spring) both}
.oe-cover{position:relative;padding-top:75%;background:#141416 center/cover no-repeat}
.oe-cover .fb{position:absolute;inset:0;display:flex;align-items:center;justify-content:center;background:linear-gradient(160deg,rgba(28,28,30,.82),#0A0A0B)}
.oe-cover .fb img{width:48px;height:36px}
.oe-body{padding:12px}
.oe-tr{display:flex;align-items:center;justify-content:space-between;gap:8px}
.oe-tr b{flex:1;min-width:0;font:700 16px var(--sysd);color:#F8F8F8}
.oe-badge{display:inline-flex;align-items:center;gap:4px;height:20px;padding:0 9px;border-radius:999px;font:500 12px var(--sys);color:#F8F8F8;flex:none}
.oe-sub{display:block;margin-top:4px;font-size:12px;color:#A8A8A8}
.oe-meta{margin-top:8px;font-size:12px}.oe-meta .tm{color:#D58300;font-weight:600}.oe-meta .f{color:#A8A8A8}
.oe-col{margin-top:8px}.oe-bar{height:6px;border-radius:999px;background:rgba(255,255,255,.08);overflow:hidden}.oe-bar i{display:block;height:100%;border-radius:999px;background:#F8F8F8}
.oe-pct{display:block;margin-top:4px;font-size:11px;color:#F8F8F8}
.oe-sync{display:block;padding:8px 16px 0;font-size:11px;color:#C7C7C7}
.oe-fill{min-height:480px;display:flex;flex-direction:column;justify-content:center}
`);
  const playIc = '<svg width="10" height="10" viewBox="0 0 24 24" aria-hidden="true"><path d="M7 4.5v15l12-7.5z" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linejoin="round"/></svg>';
  const arrowIc = '<svg width="11" height="11" viewBox="0 0 24 24" aria-hidden="true"><path d="M5 12h13M13 6l6 6-6 6" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/></svg>';
  const oe = (e, i) => `<div class="oe-card" style="animation-delay:${i * 30}ms"${a({ push: 'official-detail', params: { id: e.id } })} role="button" aria-label="查看活动 ${esc(e.title)}"><div class="oe-cover"${e.img ? ` style="background-image:url('${e.img}')"` : ''}>${e.img ? '' : `<div class="fb" role="img" aria-label="${esc(e.title)} 暂无封面"><img src="assets/xcx/cover-route.svg" alt=""></div>`}</div>
    <div class="oe-body"><div class="oe-tr"><b>${esc(e.title)}</b><span class="oe-badge">${e.live ? playIc : ''}${esc(e.status)}</span></div>${e.sub ? `<span class="oe-sub">${esc(e.sub)}</span>` : ''}
    <div class="oe-meta"><span class="tm">${esc(e.time)}</span>${e.city ? `<span class="f"> · ${esc(e.city)}</span>` : ''}<span class="f"> · ${e.n != null ? e.n + ' 人' : '—'}参与</span></div>${e.pct >= 0 ? `<div class="oe-col"><div class="oe-bar"><i style="width:${e.pct}%"></i></div><span class="oe-pct">全城已点亮 ${e.pct}%</span></div>` : ''}</div></div>`;
  const summary = (tab, n, kw) => (kw ? `「${kw}」${n} 个结果` : tab === 1 ? `${n} 场活动即将开始` : `${TABS[tab]} · 共 ${n} 个活动`);
  const evOut = (tab, kw, mineEmpty) => {
    const arr = tab === 3 ? (mineEmpty ? [] : []) : EV.filter((e) => e.tab === tab && (!kw || (e.title + e.sub + e.city).toLowerCase().includes(kw.toLowerCase())));
    if (arr.length) return { sum: summary(tab, arr.length, kw), body: `<div class="oe-list">${arr.map(oe).join('')}</div>` };
    const em = kw ? P.xcx.empty({ size: 'lg', glyph: 'search', title: '没有找到相关活动', sub: '换个关键词，或看看其他分类' })
      : tab === 3 ? P.xcx.empty({ size: 'lg', glyph: 'info', title: EMPTY[3], sub: '报名或发起活动后，会显示在这里' })
        : P.xcx.empty({ size: 'lg', glyph: tab === 1 ? 'clock' : 'info', title: EMPTY[tab] });
    return { sum: '', body: `<div class="oe-fill">${em}</div>` };
  };
  P.page({
    id: 'activity-list', title: '官方活动', area: '首页', route: '/pages/activity/list/index', large: false,
    states: ['normal', 'upcoming', 'ended', 'mine', 'loading', 'empty', 'error', 'signed-out', 'denied', 'refreshing'],
    refs: { normal: 'B27-activity-list-ongoing', mine: 'B28-activity-list-mine', upcoming: 'B29-activity-list-upcoming' },
    nav: { title: '官方活动' },
    render: ({ state }) => {
      const tab = state === 'upcoming' ? 1 : state === 'ended' ? 2 : /mine|signed-out|denied/.test(state) ? 3 : 0;
      const busy = state === 'loading' || state === 'error';
      const top = (sum) => `<div class="oe-top">${tab === 3 ? '' : `<label class="oe-search" data-hsal="sf">${I('search', 16)}<input placeholder="搜索活动名称或城市" aria-label="搜索活动" data-hsal="kw"></label>`}<div class="oe-tabs" role="tablist" data-hsal="tabs">${TABS.map((t, i) => `<button role="tab" class="${i === tab ? 'sel' : ''}" data-i="${i}">${t}</button>`).join('')}</div>
        <div class="oe-sum"><span data-hsal="sum">${esc(sum || '')}</span><span class="oe-links"><button data-push="official-mine" aria-label="我发布的">我发布的${arrowIc}</button>${busy ? '' : `<button data-push="official-inbox" aria-label="邀约">邀约${arrowIc}</button>`}</span></div></div>`;
      if (state === 'loading') return top('') + `<div style="padding-top:8px">${P.xcx.skFeed(3)}</div>`;
      if (state === 'error') return top('') + `<div class="oe-fill">${P.xcx.error({ title: '活动列表没能打开', sub: '网络开小差了，请稍后重试' })}</div>`;
      if (state === 'signed-out') return top('') + `<div class="oe-fill">${P.xcx.empty({ size: 'lg', glyph: 'lock', title: '登录后查看我的活动', cta: '登录', on: { push: 'login' } })}</div>`;
      if (state === 'denied') return top('') + `<div class="oe-fill">${P.xcx.empty({ size: 'lg', glyph: 'lock', title: '当前身份不能查看这些活动', cta: '重试', on: { busy: '', 'busy-then': { state: 'mine' } } })}</div>`;
      if (state === 'empty') return top('') + `<div data-hsal="out"><div class="oe-fill">${P.xcx.empty({ size: 'lg', glyph: 'info', title: EMPTY[0] })}</div></div>`;
      const o = evOut(tab, '');
      return top(o.sum) + (state === 'refreshing' ? '<span class="oe-sync" role="status">正在更新活动列表…</span>' : '') + `<div data-hsal="out">${o.body}</div>`;
    },
    bind: (root, ctx) => {
      const out = root.querySelector('[data-hsal="out"]'); const tabs = root.querySelector('[data-hsal="tabs"]'); if (!tabs) return;
      const stateOf = ['normal', 'upcoming', 'ended', 'mine'];
      tabs.addEventListener('click', (e) => { const b = e.target.closest('button'); if (!b) return; P.nav.setState(stateOf[+b.dataset.i]); });
      const kw = root.querySelector('[data-hsal="kw"]'); const sum = root.querySelector('[data-hsal="sum"]');
      if (kw && out) { let t; kw.addEventListener('input', () => { clearTimeout(t); t = setTimeout(() => { const tab = Math.max(0, stateOf.indexOf(ctx.state)); const o = evOut(tab, kw.value.trim()); out.innerHTML = o.body; if (sum) sum.textContent = o.sum; }, 200); }); }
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
