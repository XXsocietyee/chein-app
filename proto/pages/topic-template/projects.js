/* topic-template lane · 我的项目 + 账户收益 + 城瘾玩法说明.
   Pages: my-projects, project-detail, info-guide, info-detail, earnings, income-detail, earnings-analysis.
   Mini-program sources: subpackageA/pages/myproject, pages/topic/components/project-host (merchantinfo host view),
   subpackageA/pages/infomation(+detail), subpackageA/pages/assetcenter/{earnings,income-detail,analysis}
   and subpackageA/components/{earnings-overview,scene-asset-earnings,scene-asset-income-detail,revenue-allocations,scene-merchant-profit}. */
(function (P) {
  'use strict';
  const { ui } = P;
  const I = P.icon;
  const esc = P.esc;
  const tt = P.tt;
  const D = P.data.tt;
  const A = tt.img;
  const reduced = () => !!(window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches);
  const top = () => { const s = [...document.querySelectorAll('#stack .screen')]; return s[s.length - 1]; };
  const curState = () => { const m = location.hash.match(/state=([\w-]+)/); return m ? m[1] : 'normal'; };

  Object.assign(P.stateNames, { templates: '模板页签', activities: '活动页签', brand: '品牌筛选', 'capsule-empty': '筛选空' });
  Object.assign(P.icons, {
    list: '<path stroke="currentColor" stroke-width="2.2" stroke-linecap="round" d="M9 6h11M9 12h11M9 18h11"/><circle cx="4.5" cy="6" r="1.4" fill="currentColor"/><circle cx="4.5" cy="12" r="1.4" fill="currentColor"/><circle cx="4.5" cy="18" r="1.4" fill="currentColor"/>',
    arrowr: '<path fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" d="M4 12h15M13 6l6 6-6 6"/>',
    store2: '<path fill="currentColor" d="M4 4h16l1.5 5a3 3 0 0 1-5.2 2 3 3 0 0 1-4.3 0 3 3 0 0 1-4.3 0A3 3 0 0 1 2.5 9zm1 9.3a4.8 4.8 0 0 0 2.7-.3A4.8 4.8 0 0 0 12 13a4.8 4.8 0 0 0 4.3 0 4.8 4.8 0 0 0 2.7.3V21H5z"/>',
    nav: '<path fill="currentColor" d="M3 11 21 3l-8 18-2-8z"/>',
  });

  /* ---------------- data (this file only) ---------------- */
  const EXTRA = {
    pj1: { acceptStatus: 'clubOpen', sold: 3, price: 39, when: '' },
    pj2: { when: '12月20日 – 12月31日' },
    pj3: { when: '' },
    pj4: { when: '12月14日 全天' },
    pj5: { when: '12月12日 19:30—21:30', address: '外滩 · 中山东一路 1 号', sold: 12, price: 68 },
    pj6: { uses: 8, mins: 30, market: 'on', short: '通过' },
    pj7: { uses: 0, mins: 20, market: 'none', short: '草稿' },
  };
  const BASE = D.projects.map((p) => Object.assign({}, p, EXTRA[p.id] || {}));
  BASE.push({ id: 'pj8', kind: 'topic', title: '思南路年份线索 · 第二站', status: '招募中', cover: tt.cover('topic-life-backup'), signups: 0, views: 0, invite: true, when: '12月18日 – 1月3日' });
  const S = { over: {}, removed: {}, market: {}, appealed: {}, topicTpls: [], tabFor: null, cur: null };
  const proj = (id) => { const p = BASE.find((x) => x.id === id) || BASE[0]; return Object.assign({}, p, S.over[p.id] ? { status: S.over[p.id] } : {}); };
  const RANK = { 未通过: 0, 草稿: 1, 审核中: 2 };
  const ST_CLS = { 进行中: '', 报名中: 'ok', 已上架: 'ok', 审核中: 'warn', 未通过: 'bad', 草稿: '', 已下架: '', 已取消: '', 招募中: 'info', 通过: 'ok' };
  D.regs = [
    { id: 'r1', name: '阿柚', n: 1, when: '12月9日 20:14', status: '已付款', amount: '39.00', img: P.img('avatar.jpg') },
    { id: 'r2', name: '林小舟', n: 1, when: '12月8日 13:02', status: '已核销', amount: '39.00' },
    { id: 'r3', name: 'Momo', n: 1, when: '12月6日 09:47', status: '已付款', amount: '39.00' },
  ];
  D.infoDocs = [
    { id: 'd1', title: '新手上路指南', description: '第一次玩城市定向？从买票到点亮第一站', time: '2026-11-20 10:00', html: '<p>城市定向把一座城拆成几站，每一站都有一个小玩法。到达地点后打开主题，按提示完成任务，就能解锁下一站。</p><h5>开始之前</h5><ul><li>在首页挑一条主题，买票后它会出现在「我的票夹」。</li><li>出发当天打开定位，第一站附近会自动亮起。</li><li>和朋友组队时，每个人都需要一张票。</li></ul><h5>遇到问题</h5><p>某一站卡住了，可以点「求助」查看提示；店铺关门或地址变动，在站点页点「反馈」，我们会尽快处理。</p>' },
    { id: 'd2', title: '自由探索怎么玩', description: '没有固定顺序，按自己的节奏走', time: '2026-11-18 16:30', html: '<p>自由探索没有固定路线。主题会给出一组站点，你可以按任意顺序到访，每到一站就盖一枚印章。</p><p>集齐指定数量的印章即可完成主题，领取 <a>城市印记</a>。</p>' },
    { id: 'd3', title: '漫游与城市印章', description: '走过的街区会被点亮', time: '2026-11-02 09:15', html: '<p>开启漫游后，城瘾会记录你走过的街区，并在地图上点亮它们。在地标附近停留，还能收集城市印章。</p>' },
  ];
  const TPLS = [
    { id: 'g1', title: '城市线索路线', desc: '沿着老建筑的门牌年份，拼出城市年轮的线索', cover: A('route_city_cover.jpg'), used: 0 },
    { id: 'g5', title: '拍照时刻', desc: '在指定机位复刻一张老照片', cover: tt.cover('game-photo-moment'), used: 1650 },
    { id: 'g3', title: '暗号接头', desc: '向店员说出暗号，换取线索卡', cover: tt.cover('game-secret-code'), used: 742 },
  ];
  const INCOME = [
    { id: 'i1', ev: 1, title: '城市线索路线 · 门票分润', date: '今天', income: true, amount: '23.40' },
    { id: 'i2', ev: 2, title: '品牌合作 · 外滩夜行', date: '昨天', income: true, amount: '120.00' },
    { id: 'i3', ev: 3, title: '提现', date: '12月6日', income: false, amount: '200.00' },
    { id: 'i4', ev: 1, title: '城市线索路线 · 门票分润', date: '12月5日', income: true, amount: '23.40' },
    { id: 'i5', ev: 2, title: '品牌合作 · 咖啡地图', date: '12月2日', income: true, amount: '86.00' },
    { id: 'i6', ev: 5, title: '邀请奖励', date: '11月28日', income: true, amount: '10.00' },
  ];
  const MORE_INCOME = [
    { id: 'i7', ev: 1, title: '老建筑年份线索 · 门票分润', date: '11月21日', income: true, amount: '31.20' },
    { id: 'i8', ev: 2, title: '活动分润 · 苏州河胶片计划', date: '11月18日', income: true, amount: '45.00' },
  ];

  /* ---------------- styles ---------------- */
  tt.css('projects', `
    .topic-template-mp-list{padding:4px 16px 24px}
    .topic-template-mp-sync{margin:0 16px 4px;display:inline-flex;align-items:center;min-height:28px;padding:4px 12px;border-radius:999px;background:var(--elev);color:var(--ink2);font-size:11px}
    .screen[data-page="my-projects"]{background:#000}
    .screen[data-page="my-projects"]>.lt{margin-top:24px!important;margin-bottom:8px!important;font:800 29px/1.22 var(--sysd)!important}
    .topic-template-mp-card{background:#0A0A0B;border-radius:20px;padding:16px 16px 0;margin-top:12px;cursor:pointer;transition:transform .18s var(--spring),opacity .22s,max-height .3s var(--ease),margin .3s var(--ease),padding .3s var(--ease);overflow:hidden}
    .topic-template-mp-card:active{transform:scale(.98)}
    .topic-template-mp-main{display:flex;align-items:flex-start;gap:12px;padding-bottom:12px}
    .topic-template-mp-cover{width:88px;height:88px;border-radius:12px;object-fit:cover;flex:0 0 auto;background:var(--raised)}
    .topic-template-mp-body{flex:1;min-width:0}
    .topic-template-mp-head{display:flex;align-items:center;gap:8px;min-height:20px}
    .topic-template-mp-dot{width:7px;height:7px;border-radius:50%;background:#E5484D;flex:0 0 auto}
    .topic-template-mp-when{flex:1;min-width:0;font-size:11px;color:var(--ink3);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-mp-st{flex:none;margin-left:auto;font-size:11px;font-weight:600;color:#A8A8A8;white-space:nowrap}
    .topic-template-mp-st.ok{color:#22C55E}.topic-template-mp-st.warn{color:#F59F00}.topic-template-mp-st.bad{color:#E5484D}.topic-template-mp-st.info{color:var(--link)}
    .topic-template-mp-more{flex:none;width:44px;height:44px;margin:-11px -10px -11px 0;border:0;background:none;color:var(--ink2);font:700 15px var(--sys);letter-spacing:1px;cursor:pointer;border-radius:22px}
    .topic-template-mp-more:active{background:rgba(255,255,255,.08)}
    .topic-template-mp-tit{margin-top:8px;font:700 18px/1.25 var(--sys);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-mp-addr{display:block;margin-top:4px;font-size:11px;color:#A8A8A8;background:none;border:0;padding:0;cursor:pointer;max-width:100%;text-align:left;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-mp-type{display:inline-block;font-size:11px;color:var(--ink2);background:var(--surface2);padding:0 6px;line-height:17px;border-radius:999px;flex:none}
    .topic-template-mp-meta{margin-top:6px;font-size:11px;color:#A8A8A8;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-mp-bot{display:flex;align-items:center;min-height:44px;border-top:1px solid rgba(255,255,255,.08);font-size:12px;color:var(--ink2);font-variant-numeric:tabular-nums}
    .topic-template-mp-ops{display:flex;justify-content:flex-end;align-items:center;gap:6px;padding:8px 0;border-top:.5px solid var(--line)}
    .topic-template-mp-op{min-height:44px;padding:0 12px;border-radius:999px;border:.5px solid rgba(255,255,255,.16);background:none;color:var(--ink2);font:500 11px var(--sys);cursor:pointer;display:inline-flex;align-items:center;gap:6px;transition:transform .18s var(--spring)}
    .topic-template-mp-op:active{transform:scale(.96)}
    .topic-template-mp-op.del{color:#E5484D;border-color:rgba(229,72,77,.45)}
    .topic-template-mp-op.busy{pointer-events:none;opacity:.6}
    .topic-template-mp-op.busy::after{content:"";width:12px;height:12px;border-radius:50%;border:2px solid currentColor;border-right-color:transparent;animation:spin .8s linear infinite}
    .topic-template-mp-foot{text-align:center;padding:18px;color:var(--ink3);font-size:12px}
    .topic-template-mp-loading{display:flex;flex-direction:column;align-items:center;gap:14px;padding:60px 0 0;color:var(--ink3);font-size:13px}
    .topic-template-mp-spin{width:26px;height:26px;border-radius:50%;border:2.5px solid var(--ink3);border-right-color:transparent;animation:spin .8s linear infinite}
    .topic-template-mp-gone{opacity:0;transform:translateX(-24px);max-height:0!important;margin-top:0;padding-top:0;padding-bottom:0}
    .topic-template-mp-tabs{padding:0 16px;margin-bottom:0}
    .topic-template-mp-empty{display:flex;flex-direction:column;align-items:center;text-align:center;padding:24px 16px 32px}
    .topic-template-mp-art{position:relative;width:260px;height:250px;margin-bottom:12px}
    .topic-template-mp-art .bg{position:absolute;left:.03%;top:0;width:99.94%;height:99.94%;object-fit:contain}
    .topic-template-mp-art .fg{position:absolute;left:21.17%;top:14%;width:57.8%;height:72%;object-fit:contain}
    .topic-template-mp-empty b{font:600 18px var(--sys);color:var(--ink)}
    .topic-template-tl{padding:0 20px 8px}
    .topic-template-tl-row{display:flex;gap:12px;position:relative;padding-bottom:16px}
    .topic-template-tl-row:last-child{padding-bottom:0}
    .topic-template-tl-row::before{content:"";position:absolute;left:5px;top:14px;bottom:0;width:1.5px;background:var(--line)}
    .topic-template-tl-row:last-child::before{display:none}
    .topic-template-tl-dot{width:12px;height:12px;border-radius:50%;background:var(--strong);margin-top:4px;flex:0 0 auto}
    .topic-template-tl-dot.ok{background:var(--green)}.topic-template-tl-dot.bad{background:var(--red)}.topic-template-tl-dot.now{background:var(--orange)}
    .topic-template-tl-row b{display:block;font-weight:500;font-size:15px}
    .topic-template-tl-row span{display:block;font-size:12px;color:var(--ink3);margin-top:2px}
    .topic-template-ap-imgs{display:flex;flex-wrap:wrap;gap:8px;margin:0 16px 14px}
    .topic-template-ap-img{width:72px;height:72px;border-radius:12px;background:center/cover var(--raised);position:relative;border:0;cursor:pointer}
    .topic-template-ap-img i{position:absolute;top:-6px;right:-6px;width:22px;height:22px;border-radius:50%;background:#636366;display:grid;place-items:center;font-style:normal}
    .topic-template-ap-add{width:72px;height:72px;border-radius:12px;border:1.5px dashed rgba(255,255,255,.25);background:none;color:var(--ink2);display:grid;place-items:center;cursor:pointer}
    .topic-template-pd-hero{position:relative;height:250px;margin-top:-106px;background:center/cover var(--elev)}
    .topic-template-pd-hero::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.35),rgba(0,0,0,0) 40%,rgba(0,0,0,.7))}
    .topic-template-pd-status{position:absolute;left:16px;bottom:14px;z-index:1;display:inline-flex;align-items:center;gap:6px;height:28px;padding:0 12px;border-radius:12px;background:rgba(0,0,0,.45);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);font-size:13px;font-weight:600;border:0;color:var(--ink);cursor:pointer}
    .topic-template-pd-status i{width:7px;height:7px;border-radius:50%;background:var(--green)}
    .topic-template-pd-status i.warn{background:var(--orange)}.topic-template-pd-status i.bad{background:var(--red)}.topic-template-pd-status i.mute{background:var(--ink3)}
    .topic-template-pd-head{padding:16px 16px 4px}
    .topic-template-pd-title{font:700 24px/1.25 var(--sysd)}
    .topic-template-pd-meta{display:flex;flex-wrap:wrap;gap:8px;margin-top:10px}
    .topic-template-pd-meta button{display:inline-flex;align-items:center;gap:5px;height:28px;padding:0 10px;border-radius:12px;border:0;background:rgba(255,255,255,.1);color:var(--ink2);font:500 12px var(--sys);cursor:pointer}
    .topic-template-pd-meta svg{width:14px;height:14px}
    .topic-template-pd-qa{display:flex;justify-content:space-between;padding:18px 20px 6px}
    .topic-template-pd-qa button{display:flex;flex-direction:column;align-items:center;gap:7px;background:none;border:0;color:var(--ink);font:500 12px var(--sys);cursor:pointer;width:58px}
    .topic-template-pd-qa span{width:52px;height:52px;border-radius:50%;background:var(--elev);display:grid;place-items:center;transition:transform .18s var(--spring)}
    .topic-template-pd-qa button:active span{transform:scale(.92)}
    .topic-template-pd-qa button[aria-disabled=true]{opacity:.4}
    .topic-template-pd-metrics{display:flex;margin:0 16px;background:var(--elev);border-radius:16px;padding:16px 0}
    .topic-template-pd-metrics button{flex:1;background:none;border:0;color:var(--ink);cursor:pointer;display:flex;flex-direction:column;align-items:center;gap:3px}
    .topic-template-pd-metrics button+button{border-left:.5px solid var(--line)}
    .topic-template-pd-metrics b{font:700 20px var(--sysd);font-variant-numeric:tabular-nums}
    .topic-template-pd-metrics span{font-size:12px;color:var(--ink3)}
    .topic-template-pd-reg{display:flex;align-items:center;gap:12px;padding:11px 16px;cursor:pointer;position:relative}
    .topic-template-pd-reg+.topic-template-pd-reg::before{content:"";position:absolute;top:0;left:64px;right:0;border-top:.5px solid var(--line)}
    .topic-template-pd-reg:active{background:rgba(255,255,255,.05)}
    .topic-template-pd-av{width:36px;height:36px;border-radius:50%;background:var(--raised);display:grid;place-items:center;font-weight:600;flex:0 0 auto;object-fit:cover}
    .topic-template-pd-reg .tx{flex:1;min-width:0}.topic-template-pd-reg .tx b{display:block;font-weight:500}.topic-template-pd-reg .tx span{font-size:12px;color:var(--ink3)}
    .topic-template-pd-reg em{font-style:normal;font-size:12px;color:var(--ink2)}
    .topic-template-pd-reg em.ok{color:var(--green)}
    .topic-template-pd-tcard{display:flex;gap:12px;margin:0 16px;background:var(--elev);border-radius:16px;padding:12px;cursor:pointer}
    .topic-template-pd-tcard img{width:72px;height:72px;border-radius:8px;object-fit:cover}
    .topic-template-pd-tcard b{display:block;font:600 15px var(--sysd)}
    .topic-template-pd-tcard span{display:block;font-size:12px;color:var(--ink3);margin-top:2px}
    .topic-template-pd-tcard em{display:inline-flex;align-items:center;gap:2px;margin-top:8px;font-style:normal;font-size:13px;color:var(--link)}
    .topic-template-pd-rules{display:flex;align-items:center;gap:6px;width:100%;background:none;border:0;color:var(--ink3);font:13px var(--sys);padding:0 2px 10px;text-align:left;cursor:pointer}
    .topic-template-pd-rules svg{flex:0 0 auto;width:15px;height:15px}
    .topic-template-pd-bar{flex-direction:column;align-items:stretch;gap:0}
    .topic-template-pd-bar .btn{flex:none}
    .topic-template-pd-pg{margin:0 16px;background:var(--elev);border-radius:16px;padding:16px}
    .topic-template-pd-step{display:flex;gap:12px;position:relative;padding-bottom:16px}
    .topic-template-pd-step:last-child{padding-bottom:0}
    .topic-template-pd-step::before{content:"";position:absolute;left:8px;top:20px;bottom:0;width:2px;background:var(--line)}
    .topic-template-pd-step.done::before{background:#E0457B}
    .topic-template-pd-step:last-child::before{display:none}
    .topic-template-pd-step>i{width:18px;height:18px;border-radius:50%;border:2px solid var(--strong);flex:0 0 auto;margin-top:1px;display:grid;place-items:center}
    .topic-template-pd-step.done>i{background:#E0457B;border-color:#E0457B}
    .topic-template-pd-step.now>i{border-color:#E0457B}
    .topic-template-pd-step .m{flex:1;min-width:0}
    .topic-template-pd-step .t{display:flex;justify-content:space-between;gap:8px}
    .topic-template-pd-step .t b{font-weight:600;font-size:15px}
    .topic-template-pd-step .t span{font-size:13px;color:var(--link)}
    .topic-template-pd-step .t span.mute{color:var(--ink3)}
    .topic-template-pd-sub{display:flex;align-items:center;gap:8px;margin-top:6px;font-size:13px;color:var(--ink2)}
    .topic-template-pd-sub button{margin-left:auto;background:none;border:0;color:var(--link);font:13px var(--sys);cursor:pointer;display:inline-flex;align-items:center;gap:2px;padding:4px 0}
    .topic-template-pd-qr{width:200px;height:200px;margin:0 auto;border-radius:22px;background:#fff;color:#000;display:grid;place-items:center}
    .topic-template-ig-mode{display:flex;align-items:center;gap:12px;margin:0 16px 12px;background:var(--elev);border:.5px solid var(--line);border-radius:12px;padding:12px 16px}
    .topic-template-ig-ico{width:39px;height:39px;border-radius:50%;background:var(--raised);border:.5px solid rgba(255,255,255,.14);display:grid;place-items:center;flex:0 0 auto}
    .topic-template-ig-mode b{flex:1;font:700 17px var(--sysd)}
    .topic-template-ig-mode .btn{width:107px}
    .topic-template-ig-tpl{display:flex;gap:12px;margin:0 16px 12px;background:var(--elev);border:.5px solid var(--line);border-radius:12px;padding:12px;cursor:pointer;transition:transform .18s var(--spring)}
    .topic-template-ig-tpl:active{transform:scale(.98)}
    .topic-template-ig-tpl img{width:86px;height:86px;border-radius:8px;object-fit:cover;flex:0 0 auto}
    .topic-template-ig-tpl .m{flex:1;min-width:0;display:flex;flex-direction:column}
    .topic-template-ig-tpl .m b{font:600 15px var(--sysd);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-ig-tpl .m p{margin:4px 0 0;font-size:13px;color:var(--ink2);display:-webkit-box;-webkit-box-orient:vertical;-webkit-line-clamp:2;overflow:hidden}
    .topic-template-ig-tpl .f{margin-top:auto;display:flex;align-items:center;justify-content:space-between;font-size:12px;color:var(--ink3)}
    .topic-template-ig-tpl .f .btn{width:76px;height:36px}
    .topic-template-ig-more{display:flex;align-items:center;justify-content:center;gap:4px;margin:4px auto 0;background:none;border:0;color:var(--ink3);font:13px var(--sys);padding:10px 16px;cursor:pointer}
    .topic-template-ig-h{margin:28px 16px 12px;font:700 20px var(--sysd)}
    .topic-template-ig-rule{margin:0 16px;border-top:1px solid var(--line)}
    .topic-template-ig-err{display:flex;flex-direction:column;align-items:center;gap:8px;margin:0 16px;padding:26px 16px;border-radius:16px;border:.5px solid var(--line);text-align:center}
    .topic-template-ig-err b{font-size:15px}.topic-template-ig-err p{margin:0;font-size:13px;color:var(--ink3)}
    .topic-template-if-title{margin:6px 16px 0;font:700 20px/1.3 var(--sysd)}
    .topic-template-if-meta{margin:8px 16px 0;padding-bottom:14px;border-bottom:1px solid var(--line);font-size:13px;color:var(--ink3);display:flex;justify-content:space-between;align-items:center}
    .topic-template-if-html{padding:14px 16px 40px;font-size:15px;line-height:1.75;color:var(--ink2)}
    .topic-template-if-html h5{font:600 17px var(--sysd);color:var(--ink);margin:18px 0 6px}
    .topic-template-if-html p{margin:0 0 12px}.topic-template-if-html ul{margin:0 0 12px;padding-left:20px}
    .topic-template-if-html a{color:#4C86FF;cursor:pointer}
    .topic-template-er-hero{display:flex;flex-direction:column;align-items:center;padding:26px 16px 30px}
    .topic-template-er-label{font-size:13px;color:var(--ink3);font-weight:500}
    .topic-template-er-amt{margin-top:6px;font:700 51px/1.1 var(--sysd);letter-spacing:-1px;font-variant-numeric:tabular-nums}
    .topic-template-er-acts{display:flex;justify-content:center;gap:22px;margin-top:26px}
    .topic-template-er-act{display:flex;flex-direction:column;align-items:center;gap:8px;background:none;border:0;color:var(--ink);font:500 12px var(--sys);cursor:pointer}
    .topic-template-er-act span{width:60px;height:60px;border-radius:50%;background:rgba(255,255,255,.1);display:grid;place-items:center;transition:transform .18s var(--spring)}
    .topic-template-er-act:active span{transform:scale(.92)}
    .topic-template-er-act span.pri{background:#F8F8F8;color:#0A0A0A}
    .topic-template-er-act span.pri svg{transform:rotate(-45deg)}
    .topic-template-er-sec{display:flex;justify-content:space-between;align-items:center;margin:8px 16px 10px}
    .topic-template-er-sec b{font:700 17px var(--sysd)}
    .topic-template-er-sec button{background:none;border:0;color:var(--ink3);font:13px var(--sys);display:inline-flex;align-items:center;gap:2px;cursor:pointer}
    .topic-template-er-card{margin:0 16px 22px;background:var(--elev);border-radius:16px;padding:4px 16px}
    .topic-template-er-row{display:flex;align-items:center;gap:12px;padding:12px 0;cursor:pointer}
    .topic-template-er-row+.topic-template-er-row{border-top:.5px solid var(--line)}
    .topic-template-er-ic{width:36px;height:36px;border-radius:50%;background:var(--raised);display:grid;place-items:center;flex:0 0 auto}
    .topic-template-er-row .m{flex:1;min-width:0}
    .topic-template-er-row .m b{display:block;font-weight:500;font-size:15px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-er-row .m span{font-size:12px;color:var(--ink3)}
    .topic-template-er-row .m i{font-style:normal;margin-right:6px;padding:0 6px;border-radius:8px;background:rgba(255,255,255,.08);color:var(--ink2)}
    .topic-template-er-row .v{font-weight:600;font-variant-numeric:tabular-nums}
    .topic-template-er-row .v.in{color:var(--green)}
    .topic-template-er-none{display:block;text-align:center;padding:16px 0;color:var(--ink3);font-size:13px;background:none;border:0;width:100%}
    .topic-template-wd-amt{display:flex;align-items:center;gap:6px;margin:0 16px;background:var(--elev);border-radius:12px;padding:0 16px}
    .topic-template-wd-amt span{font:700 28px var(--sysd)}
    .topic-template-wd-amt input{flex:1;min-width:0;background:none;border:0;outline:none;color:var(--ink);font:700 28px var(--sysd);padding:14px 0;font-variant-numeric:tabular-nums}
    .topic-template-wd-hint{display:flex;justify-content:space-between;margin:8px 20px 14px;font-size:12px;color:var(--ink3)}
    .topic-template-wd-hint.err{color:#FF6961}
    .topic-template-wd-done{display:flex;flex-direction:column;align-items:center;gap:10px;padding:10px 16px 0;text-align:center}
    .topic-template-wd-done .ok{width:60px;height:60px;border-radius:50%;background:rgba(48,209,88,.18);color:var(--green);display:grid;place-items:center}
    .topic-template-id-item{display:flex;align-items:center;gap:12px;padding:12px 16px;cursor:pointer}
    .topic-template-id-item:active{background:rgba(255,255,255,.05)}
    .topic-template-id-badge{width:40px;height:40px;border-radius:50%;display:grid;place-items:center;font-weight:700;font-size:15px;background:rgba(10,132,255,.18);color:#64A8FF;flex:0 0 auto}
    .topic-template-id-badge.create{background:rgba(48,209,88,.16);color:#5BE584}
    .topic-template-id-item .m{flex:1;min-width:0;border-bottom:.5px solid var(--line);padding-bottom:12px;margin-bottom:-12px}
    .topic-template-id-item .m b{display:block;font-weight:500;font-size:15px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-id-item .m span{font-size:12px;color:var(--ink3)}
    .topic-template-id-amt{font-weight:600;font-variant-numeric:tabular-nums}
    .topic-template-id-amt.in{color:var(--green)}.topic-template-id-amt.out{color:#FF6961}
    .topic-template-id-filter{margin:14px 16px 6px}
    .topic-template-id-filter .seg{margin:0}
    .topic-template-id-filter .seg button{font-size:13px}
    .topic-template-rv{margin:0 16px 12px;background:var(--elev);border-radius:16px;padding:14px 16px;cursor:pointer}
    .topic-template-rv-h{display:flex;justify-content:space-between;gap:8px}.topic-template-rv-h b{font-weight:600}
    .topic-template-rv-h span{font-size:12px;color:var(--green)}.topic-template-rv-h span.wait{color:var(--orange)}
    .topic-template-rv-when{font-size:12px;color:var(--ink3);margin-top:2px}
    .topic-template-rv-line{display:flex;justify-content:space-between;margin-top:8px;font-size:13px;color:var(--ink2)}
    .topic-template-rv-line em{font-style:normal;color:var(--ink);font-variant-numeric:tabular-nums}
    .topic-template-rv-line em.rev{color:#FF6961}
    .topic-template-an-card{margin:0 16px 18px;background:var(--elev);border-radius:16px;padding:18px 16px}
    .topic-template-an-k{font-size:13px;color:var(--ink3)}
    .topic-template-an-v{margin-top:3px;font:700 34px var(--sysd);font-variant-numeric:tabular-nums}
    .topic-template-an-bars{display:flex;align-items:flex-end;gap:12px;margin-top:22px}
    .topic-template-an-bar{flex:1;display:flex;flex-direction:column;align-items:center;gap:8px;background:none;border:0;color:var(--ink3);font:12px var(--sys);cursor:pointer;padding:0}
    .topic-template-an-track{width:28px;height:129px;display:flex;align-items:flex-end}
    .topic-template-an-fill{width:100%;border-radius:8px;background:rgba(255,255,255,.16);transition:height .5s var(--spring),background .2s}
    .topic-template-an-bar.cur{color:var(--ink);font-weight:600}
    .topic-template-an-bar.cur .topic-template-an-fill{background:var(--ink)}
    .topic-template-an-sec{display:block;margin-bottom:4px;font:700 17px var(--sysd)}
    .topic-template-an-src{padding:14px 0;cursor:pointer}
    .topic-template-an-src .r{display:flex;justify-content:space-between;font-size:15px}
    .topic-template-an-src .r b{font-weight:600;font-variant-numeric:tabular-nums}
    .topic-template-an-src .t{height:6px;margin-top:8px;border-radius:3px;background:rgba(255,255,255,.12);overflow:hidden}
    .topic-template-an-src .t i{display:block;height:100%;border-radius:3px;background:var(--green)}
    .topic-template-an-none{display:block;text-align:center;padding:22px 0 6px;font-size:13px;color:var(--ink3)}
    @media (prefers-reduced-motion: reduce){.topic-template-mp-card,.topic-template-an-fill{transition:none}}
  `);

  /* ---------------- shared delegated behaviour ---------------- */
  // remember which project an action sheet / sheet refers to
  document.addEventListener('click', (e) => {
    const c = e.target.closest('[data-ttcur]');
    if (c) S.cur = c.dataset.ttcur;
  }, true);
  // delete a card with an animation (data-ttdel on the dialog OK button)
  document.addEventListener('click', (e) => {
    const d = e.target.closest('[data-ttdel]');
    if (!d) return;
    const id = d.dataset.ttdel;
    S.removed[id] = true;
    const scr = top();
    const card = scr && scr.querySelector(`[data-pj="${id}"]`);
    if (scr && scr.dataset.page === 'project-detail') { setTimeout(() => P.nav.pop(), 300); return; }
    if (!card) return;
    const done = () => { card.remove(); if (!scr.querySelector('[data-pane-for="mp"]:not([hidden]) [data-pj]')) P.nav.setState(curState()); };
    if (reduced()) { done(); return; }
    card.style.maxHeight = card.offsetHeight + 'px';
    requestAnimationFrame(() => { card.classList.add('topic-template-mp-gone'); setTimeout(done, 340); });
  });
  // change a card's status (data-ttset='{"id":"pj2","status":"草稿"}'); market state for templates (data-ttmarket)
  document.addEventListener('click', (e) => {
    const d = e.target.closest('[data-ttset],[data-ttmarket],[data-ttsave]');
    if (!d) return;
    const apply = () => {
      if (d.dataset.ttset) { const o = JSON.parse(d.dataset.ttset); S.over[o.id] = o.status; }
      if (d.dataset.ttmarket) { const o = JSON.parse(d.dataset.ttmarket); S.market[o.id] = o.m; }
      if (d.dataset.ttsave) { const p = proj(d.dataset.ttsave); if (!S.topicTpls.find((t) => t.id === 'tt-' + p.id)) S.topicTpls.push({ id: 'tt-' + p.id, title: p.title, cover: p.cover, fresh: true }); }
      const scr = top();
      if (scr && (scr.dataset.page === 'my-projects' || scr.dataset.page === 'project-detail')) setTimeout(() => P.nav.setState(curState()), 60);
    };
    if (d.hasAttribute('data-busy')) setTimeout(apply, 950); else apply();
  });
  // appeal form (lives in the sheet; no page bind there)
  const appeal = { text: '', imgs: [] };
  document.addEventListener('input', (e) => {
    if (e.target.matches('[data-ttappeal]')) {
      appeal.text = e.target.value.slice(0, 500);
      const sh = e.target.closest('.sheet');
      sh.querySelector('[data-ttcount]').textContent = appeal.text.length + '/500';
      sh.querySelector('[data-ttapsubmit]').disabled = !appeal.text.trim();
    }
    if (e.target.matches('[data-ttwd]')) wdCheck(e.target.closest('.sheet'));
  });
  document.addEventListener('click', (e) => {
    const add = e.target.closest('[data-ttapadd]');
    if (add) {
      if (appeal.imgs.length >= 6) { P.toast('最多 6 张'); return; }
      const pics = [P.img('fe-night.jpg'), P.img('flavor-tour.jpg'), P.img('shanghai-slice.jpg'), P.img('city-camera.jpg'), P.img('heat-escape.jpg'), P.img('midlife-day.jpg')];
      appeal.imgs.push(pics[appeal.imgs.length % 6]);
      const b = document.createElement('button');
      b.className = 'topic-template-ap-img topic-template-insert'; b.setAttribute('data-ttapdel', ''); b.setAttribute('aria-label', '移除附件');
      b.style.backgroundImage = `url(${appeal.imgs[appeal.imgs.length - 1]})`; b.innerHTML = `<i>${I('xmark', 12)}</i>`;
      add.before(b);
      if (appeal.imgs.length >= 6) add.hidden = true;
      return;
    }
    const del = e.target.closest('[data-ttapdel]');
    if (del) {
      const wrap = del.parentElement; const idx = [...wrap.querySelectorAll('[data-ttapdel]')].indexOf(del);
      appeal.imgs.splice(idx, 1); del.remove(); const a = wrap.querySelector('[data-ttapadd]'); if (a) a.hidden = false;
      return;
    }
    const sub = e.target.closest('[data-ttapsubmit]');
    if (sub) {
      if (!appeal.text.trim()) return;
      sub.classList.add('busy');
      const id = S.cur || 'pj4';
      setTimeout(() => { sub.classList.remove('busy'); S.appealed[id] = { text: appeal.text, n: appeal.imgs.length }; appeal.text = ''; appeal.imgs = []; P.closeOverlays(); P.toast('申诉已提交，正在核对结果'); }, 900);
    }
  });

  /* audit timeline + appeal sheets (shared by my-projects and project-detail) */
  function auditRows(p) {
    if (p.status === '未通过') return [['ok', '提交审核', '12月5日 18:20'], ['bad', '审核未通过', p.reason || '封面图包含第三方商标，请替换后重新提交']];
    if (p.status === '审核中') return [['ok', '提交审核', '12月10日 09:12'], ['now', '等待平台审核', '通常 1 个工作日内完成']];
    if (p.status === '草稿') return [];
    if (p.kind === 'template') return [['ok', '提交广场审核', '11月28日 11:30'], ['ok', '广场审核通过', '12月1日 10:05']];
    return [['ok', '提交审核', '12月1日 10:02'], ['ok', '平台审核通过', '12月1日 15:40'], ['ok', '开始售票', '12月2日 00:00']];
  }
  const auditSheet = (ctx) => {
    const id = S.cur || ctx.params.id || 'pj4';
    let p = proj(id);
    if (ctx.state === 'rejected') p = Object.assign({}, p, { status: '未通过', reason: proj('pj4').reason });
    if (ctx.state === 'review') p = Object.assign({}, p, { status: '审核中' });
    const rows = auditRows(p);
    const ap = S.appealed[id];
    const can = p.status === '未通过' && !ap;
    return `<h4>审核记录</h4><div class="topic-template-tl">${rows.length ? rows.map((r) => `<div class="topic-template-tl-row"><i class="topic-template-tl-dot ${r[0]}"></i><div><b>${esc(r[1])}</b><span>${esc(r[2])}</span></div></div>`).join('') : '<div class="muted small" style="text-align:center;padding:12px 0">暂无记录</div>'}${ap ? `<div class="topic-template-tl-row"><i class="topic-template-tl-dot now"></i><div><b>申诉</b><span>已提交，等待平台复核${ap.n ? ' · ' + ap.n + ' 张图片' : ''}</span></div></div>` : ''}</div>
      <div class="pad gap8" style="margin-top:14px">${can ? `<button class="btn primary" data-sheet="appeal" data-ttcur="${esc(id)}">申诉</button>` : ''}${ap ? `<button class="btn secondary" data-toast="原申诉结果：平台复核中">读取原申诉结果</button>` : ''}<button class="btn secondary" data-close>关闭</button></div>`;
  };
  const appealSheet = () => {
    appeal.text = ''; appeal.imgs = [];
    return `<h4>申诉</h4><label class="field"><textarea data-ttappeal maxlength="500" placeholder="写清你认为处理有误的理由（500 字内），每条内容只能申诉一次" aria-label="申诉理由"></textarea><div class="hint"><span>每条内容只能申诉一次</span><span data-ttcount>0/500</span></div></label>
      <div class="group-title" style="margin-top:0">申诉图片（选填，最多 6 张）</div><div class="topic-template-ap-imgs"><button class="topic-template-ap-add" data-ttapadd aria-label="添加申诉图片">${I('plus', 22)}</button></div>
      <div class="pad gap8"><button class="btn primary" data-ttapsubmit disabled>提交申诉</button><button class="btn secondary" data-sheet="audit">返回审核记录</button></div>`;
  };

  /* ================= my-projects ================= */
  function opsFor(p) {
    const n = p.title;
    const edit = { t: '编辑', push: p.kind === 'activity' ? 'publish-activity' : 'project-edit', params: { id: p.id } };
    const audit = { t: '审核记录', sheet: 'audit', ttcur: p.id };
    const del = { t: '删除', destructive: true, dialog: p.kind === 'activity'
      ? { title: `删除场次「${n}」？`, msg: '只是想停止售卖的话，下架就够了。这一场的时间、名额和报名记录会一起删掉，此操作不可撤销。', ok: '删除场次', danger: true, then: { toast: '场次已删除', ttdel: p.id } }
      : { title: `删除路线「${n}」？`, msg: '只是想让它不再出现在列表里的话，下架就够了。路线下的节点、玩法配置和已排的场次会一起删掉，此操作不可撤销。', ok: '删除路线', danger: true, then: { toast: '路线已删除', ttdel: p.id } } };
    const off = { t: '下架', dialog: { title: `下架「${n}」？`, msg: '下架后玩家看不到它，已售出的票不受影响，随时可以重新上架。', ok: '下架', then: { toast: '操作成功', ttset: { id: p.id, status: '已下架' } } } };
    const on = { t: '上架', toast: '操作成功', ttset: { id: p.id, status: p.kind === 'activity' ? '报名中' : '进行中' } };
    const save = { t: '另存为模板', dialog: { title: '另存为模板', msg: `「${n}」会出现在主题模板货架上，其他人可以复制它作为草稿起点。`, ok: '另存为模板', then: { toast: '已另存为主题模板', ttsave: p.id } } };
    const sold = p.sold || p.signups || 0;
    const cancel = p.kind === 'activity'
      ? { t: '取消活动', dialog: { title: '取消这场活动并退款？', msg: `将给 ${sold} 位已付款玩家全额退款，不可撤销。活动同时下架。`, ok: '取消并退款', danger: true, then: { toast: '活动已取消', ttset: { id: p.id, status: '已取消' } } } }
      : { t: '取消主题并退款', dialog: { title: `取消「${n}」并退款？`, msg: `将给 ${sold} 位已付款玩家全额退款，不可撤销。主题同时停售，名下场次一并取消。`, ok: '取消并退款', danger: true, then: { toast: '主题已取消', ttset: { id: p.id, status: '已取消' } } } };
    const applies = { t: '收到的申请', push: 'topic-merchant-info', params: { topicId: p.id, tab: 'applies' } };
    const withdraw = { t: '取消发布', dialog: { title: `取消发布「${n}」？`, msg: '撤回审核后回到草稿，可以继续编辑再提交。', ok: '取消发布', then: { toast: '已撤回，回到草稿', ttset: { id: p.id, status: '草稿' } } } };
    switch (p.status) {
      case '进行中': return [p.acceptStatus ? applies : null, off, cancel, save].filter(Boolean);
      case '报名中': return [edit, off, cancel];
      case '审核中': return [];
      case '草稿': return [edit, del];
      case '未通过': return [edit, audit, del];
      case '已下架': return [edit, on, p.kind === 'topic' ? save : null, audit, del].filter(Boolean);
      case '已取消': return [del];
      default: return [];
    }
  }
  const PSTATE = { 审核中: 'review', 未通过: 'rejected', 草稿: 'draft' };
  function projectCard(p) {
    const ops = p.invite ? [] : opsFor(p);
    const tap = p.invite ? { push: 'topic-merchant-info', params: { id: p.id, invite: 1 } }
      : p.kind === 'activity' ? (p.status === '审核中' || p.status === '未通过' ? { push: 'publish-activity', params: { id: p.id } } : { push: 'activity-detail', params: { id: 'a1' } })
        : { push: 'project-detail', params: { id: p.id }, pstate: PSTATE[p.status] || 'normal' };
    const bot = p.invite ? '待接受邀请' : `${p.signups || 0} 报名 · ${p.views || 0} 浏览`;
    return `<div class="topic-template-mp-card" data-pj="${p.id}"${ui.attrs(tap)}>
      <div class="topic-template-mp-main"><img class="topic-template-mp-cover" src="${p.cover || A('route_free_cover.jpg')}" alt="" loading="lazy">
        <div class="topic-template-mp-body"><div class="topic-template-mp-head">${RANK[p.status] != null ? '<i class="topic-template-mp-dot" aria-label="待处理"></i>' : ''}${p.invite ? '<span class="topic-template-mp-type">受邀</span>' : ''}<span class="topic-template-mp-when">${esc(p.when || '')}</span><span class="topic-template-mp-st ${ST_CLS[p.status] || ''}">${esc(p.status)}</span>${ops.length ? `<button class="topic-template-mp-more" aria-label="更多" data-ttcur="${p.id}"${ui.attrs({ asheet: { title: p.title, items: ops } })}>···</button>` : ''}</div>
          <div class="topic-template-mp-tit">${esc(p.title)}</div>${p.address ? `<button class="topic-template-mp-addr" aria-label="在地图中打开 ${esc(p.address)}"${ui.attrs({ push: 'roam-map', params: { q: p.address } })}>${esc(p.address)}</button>` : ''}</div></div>
      <div class="topic-template-mp-bot">${esc(bot)}</div></div>`;
  }
  function tplCard(p) {
    const m = S.market[p.id] || p.market;
    const mText = { on: '广场已上架', off: '广场已下架', none: '未提交广场', review: '广场审核中' }[m];
    const n = p.title;
    const opsHtml = [];
    if (m === 'none' && p.short === '通过') opsHtml.push(`<button class="topic-template-mp-op" data-busy${ui.attrs({ 'busy-then': { toast: '已提交广场审核' }, ttmarket: { id: p.id, m: 'review' } })}>提交广场</button>`);
    if (m === 'on') opsHtml.push(`<button class="topic-template-mp-op"${ui.attrs({ dialog: { title: '从广场下架', msg: `下架后，其他人不能再从广场选用「${n}」。`, ok: '下架', then: { toast: '已从广场下架，可随时重新上架', ttmarket: { id: p.id, m: 'off' } } } })}>从广场下架</button>`);
    if (m === 'off') opsHtml.push(`<button class="topic-template-mp-op" data-busy${ui.attrs({ 'busy-then': { toast: '已上架广场' }, ttmarket: { id: p.id, m: 'on' } })}>重新上架</button>`);
    if (m === 'review') opsHtml.push(`<button class="topic-template-mp-op" data-busy${ui.attrs({ 'busy-then': { toast: '已撤回广场审核，可重新提交' }, ttmarket: { id: p.id, m: 'none' } })}>撤回审核</button>`);
    if (m !== 'none') opsHtml.push(`<button class="topic-template-mp-op" data-sheet="audit" data-ttcur="${p.id}" aria-label="查看${esc(n)}的审核记录">审核记录</button>`);
    opsHtml.push(`<button class="topic-template-mp-op del" aria-label="删除${esc(n)}"${ui.attrs({ dialog: { title: `删除节点玩法「${n}」？`, msg: '只是不想让别人再用的话，从玩法库下架就够了。已经引用了这个玩法的节点不受影响，此操作不可撤销。', ok: '删除玩法', danger: true, then: { toast: '节点玩法已删除', ttdel: p.id } } })}>删除</button>`);
    return `<div class="topic-template-mp-card" data-pj="${p.id}"${ui.attrs({ push: 'template-detail', params: { id: 'g1', mine: p.id } })}>
      <div class="topic-template-mp-main"><img class="topic-template-mp-cover" src="${p.cover}" alt="" loading="lazy"><div class="topic-template-mp-body">
        <div class="topic-template-mp-head"><span class="topic-template-mp-type">节点玩法</span><span class="topic-template-mp-when">${mText}</span><span class="topic-template-mp-st ${ST_CLS[p.short] || ''}">${esc(p.short)}</span></div>
        <div class="topic-template-mp-tit">${esc(n)}</div><div class="topic-template-mp-meta">${p.uses} 次引用 · ${p.mins} 分钟</div></div></div>
      <div class="topic-template-mp-ops">${opsHtml.join('')}</div></div>`;
  }
  const topicTplCard = (t) => `<div class="topic-template-mp-card${t.fresh ? ' topic-template-insert' : ''}" data-pj="${t.id}"${ui.attrs({ push: 'topic-template-detail', params: { id: t.id } })}><div class="topic-template-mp-main"><img class="topic-template-mp-cover" src="${t.cover}" alt="" loading="lazy"><div class="topic-template-mp-body"><div class="topic-template-mp-tit">${esc(t.title)}</div><div style="margin-top:8px"><span class="topic-template-mp-type">主题模板</span></div></div></div></div>`;

  /* 截图账号：三张审核中的主题、四条节点玩法、活动为空。封面裁自 subpackageA-myproject__ready.jpg。 */
  const SHOT_TOPICS = [
    { id: 'xm-heat', kind: 'topic', title: '高温末日逃生', status: '审核中', cover: 'assets/topic-template/covers/xm-mp-heat.jpg', signups: 0, views: 0, address: '上海市浦东新区', when: '' },
    { id: 'xm-prefab', kind: 'topic', title: '预制人生', status: '审核中', cover: 'assets/topic-template/covers/xm-mp-prefab.jpg', signups: 0, views: 0, address: '上海市人民广场片区', when: '' },
    { id: 'xm-flavor', kind: 'topic', title: '风味巡游', status: '审核中', cover: 'assets/topic-template/covers/xm-mp-flavor.jpg', signups: 0, views: 0, address: '上海市黄浦区', when: '' },
  ];
  const SHOT_TPLS = [
    { id: 'xm-th', title: '上海单人探索·高温末日逃生', short: '通过', market: 'none', uses: 0, mins: 10, cover: A('route_city_cover.jpg') },
    { id: 'xm-tp', title: '上海单人探索·预制人生', short: '通过', market: 'none', uses: 0, mins: 10, cover: A('route_city_cover.jpg') },
    { id: 'xm-tf', title: '上海单人探索·风味巡游', short: '通过', market: 'none', uses: 0, mins: 10, cover: A('route_city_cover.jpg') },
    { id: 'xm-tb', title: '闭眼味觉师', short: '草稿', market: 'none', uses: 0, mins: 5, cover: A('route_city_cover.jpg') },
  ];
  const mpEmpty = (title, action) => `<div class="topic-template-mp-empty"><div class="topic-template-mp-art" aria-hidden="true"><img class="bg" src="assets/topic-template/empty_state_bg.svg" alt=""><img class="fg" src="assets/topic-template/empty_state_figure.svg" alt=""></div><b>${esc(title)}</b>${action ? `<button class="btn primary" style="margin-top:12px"${ui.attrs(action.on)}>${esc(action.label)}</button>` : ''}</div>`;

  P.page({
    id: 'my-projects', title: '我的项目', area: '我的项目', route: '/subpackageA/pages/myproject/index',
    states: ['normal', 'templates', 'activities', 'activities-plain', 'loading', 'empty', 'error', 'refreshing', 'capped', 'signed-out', 'no-permission', 'tpl-loading', 'tpl-error', 'tpl-denied'],
    refs: { normal: 'B43-myproject-topic', templates: 'B44-myproject-template' },
    nav: { title: '' },
    sheets: { audit: auditSheet, appeal: appealSheet },
    render: ({ state }) => {
      const head = '<div class="lt">我的项目</div>';
      if (state === 'signed-out') return head + ui.signedOut({ title: '登录后查看我的项目', detail: '' });
      if (state === 'no-permission') return head + `<div class="state-box"><span class="ico">${I('lock', 26)}</span><b>当前身份不能查看这些项目</b></div>`;
      const tplTab = state === 'templates' || state === 'tpl-denied' || state === 'tpl-loading' || state === 'tpl-error';
      const def = tplTab ? 2 : (state === 'activities' || state === 'activities-plain' ? 1 : 0);
      const sel = S.tabFor && S.tabFor.state === state ? S.tabFor.tab : def;
      const tabs = `<div class="topic-template-mp-tabs">${ui.seg(['主题', '活动', '模板'], sel, 'mp', 'wide')}</div>`;
      if (state === 'loading') return head + tabs + `<div class="topic-template-mp-state">${ui.empty({ icon: 'clock', title: '项目加载中' })}</div>`;
      if (state === 'error') return head + tabs + ui.error({ title: '项目加载失败', detail: '项目加载失败，请重试' });
      const empty = state === 'empty';
      const gate = empty || state === 'tpl-loading' || state === 'tpl-error' || state === 'tpl-denied';
      const topics = (empty ? [] : SHOT_TOPICS.filter((p) => !S.removed[p.id]).map((p) => (S.over[p.id] ? Object.assign({}, p, { status: S.over[p.id] }) : p)));
      const acts = [];
      const tpls = gate ? [] : SHOT_TPLS.filter((p) => !S.removed[p.id]);
      const ttpls = gate ? [] : S.topicTpls.filter((t) => !S.removed[t.id]);
      const sync = state === 'refreshing' ? '<div class="topic-template-mp-sync" role="status">正在同步最新项目…</div>' : '';
      const cap = state === 'capped' ? '<div class="topic-template-mp-foot">仅显示最近 200 条</div>' : '';
      const e1 = mpEmpty('还没有主题', { label: '去发布', on: { push: 'publish-topic' } });
      const e2 = mpEmpty('还没有活动', state === 'activities-plain' ? { label: '发布单场活动', on: { push: 'publish-activity' } } : null);
      const e3 = state === 'tpl-denied'
        ? `<div class="state-box"><span class="ico">${I('lock', 26)}</span><b>当前身份不能查看这些模板</b></div>`
        : state === 'tpl-error'
          ? ui.error({ title: '节点玩法加载失败', detail: ' ', label: '重试' })
          : state === 'tpl-loading'
            ? ui.skeleton('cards')
            : mpEmpty('还没有模板', { label: '做一个玩法', on: { push: 'publish-template' } });
      const tplSync = state === 'refreshing' ? '<div class="topic-template-mp-sync" role="status">正在同步最新节点玩法…</div>' : '';
      const tplBody = state === 'tpl-denied' || state === 'tpl-error' || state === 'tpl-loading' ? e3 : (tpls.length || ttpls.length ? `${tplSync}<div class="topic-template-mp-list">${ttpls.map(topicTplCard).join('')}${tpls.map(tplCard).join('')}</div>` : e3);
      const out = head + tabs
        + ui.pane('mp', 0, topics.length ? `${sync}<div class="topic-template-mp-list">${topics.map(projectCard).join('')}</div>${cap}` : e1, sel)
        + ui.pane('mp', 1, acts.length ? `${sync}<div class="topic-template-mp-list">${acts.map(projectCard).join('')}</div>${cap}` : e2, sel)
        + ui.pane('mp', 2, tplBody, sel);
      S.topicTpls.forEach((t) => { t.fresh = false; });
      return out;
    },
    bind: (root, ctx) => {
      const strip = root.querySelector('[data-pane="mp"]');
      if (strip) strip.addEventListener('click', (e) => { const b = e.target.closest('button'); if (b) S.tabFor = { state: ctx.state, tab: +b.dataset.p }; });
    },
  });

  /* ================= project-detail ================= */
  const PD_STATUS = { normal: null, review: '审核中', rejected: '未通过', draft: '草稿', empty: '进行中' };
  P.page({
    id: 'project-detail', title: '项目主页', area: '我的项目', route: '/pages/topic/index/index',
    states: ['normal', 'review', 'rejected', 'draft', 'loading', 'error', 'empty', 'no-permission'],
    nav: ({ params }) => ({ clear: true, title: '', right: [{ icon: 'share', label: '分享', on: { sheet: 'share' } }, { icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '编辑', push: 'project-edit', params: { id: params.id || 'pj1' } }, { t: '查看玩家视角', push: 'topic-detail', params: { id: 't1' } }, { t: '定价', push: 'topic-pricing', params: { id: params.id || 'pj1' } }, { t: '分享', sheet: 'share' }, { t: '审核记录', sheet: 'audit' }, { t: '下架', destructive: true, dialog: { title: '下架这条主题？', msg: '下架后玩家看不到它，已售出的票不受影响，随时可以重新上架。', ok: '下架', danger: true, then: { toast: '已下架，可随时重新上架' } } }] } } }] }),
    sheets: {
      audit: auditSheet, appeal: appealSheet,
      clubs: () => `<h4>合作俱乐部</h4><div class="stat" style="margin:0 16px 14px"><div><b>1</b><span>已合作</span></div><div><b>1</b><span>等回复</span></div><div><b>2</b><span>可邀约</span></div></div>
        <div class="group-title" style="margin-top:0">已邀约</div>${ui.group([{ icon: 'people', title: '外滩夜行俱乐部', sub: '已接受 · 负责人 阿柚', on: { push: 'club-detail', params: { id: 'c1' } } }, { icon: 'people', title: '苏州河摄影社', sub: '已读 · 等回复', on: { push: 'club-detail', params: { id: 'c2' } } }])}
        <div class="group-title">可以邀约的俱乐部</div><div class="group">${[['c3', '寻味城市小队', '上海 · 12 位成员']].concat([['c4', '静安城市漫步团', '上海 · 31 位成员']]).map((c) => `<div class="cell"><div class="tx"><b>${c[1]}</b><span>${c[2]}</span></div><button class="btn secondary small" data-toggle="已发出邀约">邀约</button><button class="btn secondary small"${ui.attrs({ push: 'club-detail', params: { id: c[0] } })}>主页</button></div>`).join('')}</div><div style="height:12px"></div>`,
      merchants: () => `<h4>招商</h4><div class="stat" style="margin:0 16px 14px"><div><b>4/6</b><span>已招站点</span></div><div><b>1</b><span>待处理申请</span></div><div><b>2</b><span>还没人接</span></div></div>
        ${ui.group(D.chapters.flatMap((c) => c.nodes).map((n, i) => ({ title: n.name, sub: i < 4 ? '已承接 · ' + ['思南咖啡', '周公馆书店', '音乐厅小卖部', '大世界面包房'][i] : '还没人接 · 分润档', value: i < 4 ? '已承接' : '招商', on: i < 4 ? { push: 'topic-merchant-info', params: { node: n.id } } : { push: 'topic-merchant-apply', params: { node: n.id } } })), '站点')}
        <div class="pad gap8" style="margin-top:14px"><button class="btn primary"${ui.attrs({ push: 'topic-merchant-info', params: { tab: 'applies' } })}>收到的申请（1）</button></div>`,
      customers: () => `<h4>客户</h4>${ui.group(D.regs.map((r) => ({ title: r.name, sub: r.when + ' · ' + r.n + ' 份', value: r.status, on: { push: 'order-detail', params: { id: r.id } } })))}<div class="pad gap8" style="margin-top:14px"><button class="btn primary" data-sheet="broadcast">定向广播</button></div>`,
      broadcast: () => `<h4>定向广播</h4><label class="field"><textarea placeholder="写给已购票玩家的一段通知（例如集合地点变更）" aria-label="广播内容"></textarea></label><div class="pad"><button class="btn primary" data-busy${ui.attrs({ 'busy-then': { toast: '已发送给 3 位玩家' } })}>发送</button></div>`,
      qr: () => `<h4>主题二维码</h4><div class="pad gap12" style="text-align:center"><div class="topic-template-pd-qr">${I('qr', 150)}</div><div class="muted small">玩家扫码直接进入主题购票页</div><button class="btn primary" data-toast="已保存到相册">保存图片</button></div>`,
    },
    render: ({ state, params }) => {
      if (state === 'loading') return ui.skeleton('detail');
      if (state === 'error') return `<div style="height:20px"></div>${ui.error({ title: '项目加载失败' })}`;
      // state gap (create area): a shared link or a removed co-host opens a project that is not theirs to manage
      if (state === 'no-permission') return `<div style="height:20px"></div>${ui.noPermission({ title: '无法管理这个项目', detail: '这个项目不属于你，或者你已不再是协作者', action: { label: '回到我的项目', on: { back: '' } } })}`;
      const base = proj(params.id || 'pj1');
      const status = PD_STATUS[state] || (['进行中', '报名中', '已上架', '已下架'].includes(base.status) ? base.status : '进行中');
      const regs = state === 'empty' || status !== '进行中' ? [] : D.regs;
      const live = status === '进行中' || status === '已下架';
      const dot = { 进行中: '', 审核中: 'warn', 未通过: 'bad', 草稿: 'mute', 已下架: 'mute' }[status] || '';
      const stText = { 进行中: '售票中', 审核中: '待审核', 未通过: '审核未通过', 草稿: '草稿', 已下架: '已下架' }[status] || status;
      const price = base.price || 39;
      const rev = (regs.length * price).toFixed(2);
      const id = base.id;
      const qa = [['people', '俱乐部', { sheet: 'clubs' }], ['store2', '商家', { sheet: 'merchants' }], ['person', '客户', { sheet: 'customers' }], ['qr', '二维码', { sheet: 'qr' }], ['pencil', '更多', { asheet: { items: [{ t: '编辑', push: 'project-edit', params: { id } }, { t: '定价', push: 'topic-pricing', params: { id } }, { t: '票种', push: 'topic-tickets', params: { id } }, { t: '查看玩家视角', push: 'topic-detail', params: { id: 't1' } }] } }]];
      const banner = status === '审核中' ? `<div class="banner" style="margin-top:14px">${I('clock', 16)}平台审核中，通常 1 个工作日内完成 <button class="link" data-sheet="audit" style="margin-left:auto">查看</button></div>`
        : status === '未通过' ? `<div class="banner err" style="margin-top:14px">${I('warn', 16)}<span style="flex:1">审核未通过：${esc(proj('pj4').reason)}</span><button class="link" data-sheet="audit" data-ttcur="${id}">申诉</button></div>`
          : status === '草稿' ? `<div class="banner info" style="margin-top:14px">${I('pencil', 16)}草稿还没有提交审核，玩家看不到 <button class="link"${ui.attrs({ push: 'project-edit', params: { id } })} style="margin-left:auto">继续编辑</button></div>` : '';
      const timeline = auditRows(Object.assign({}, base, { status: status === '已下架' ? '进行中' : status }));
      const ap = S.appealed[id];
      const steps = [
        ['发布主题', status === '草稿' ? 'now' : 'done', status === '草稿' ? '继续编辑' : '', status === '草稿' ? { push: 'project-edit', params: { id } } : null],
        ['平台审核', status === '审核中' || status === '未通过' ? 'now' : status === '草稿' ? '' : 'done', status === '审核中' ? '审核中' : status === '未通过' ? '去修改' : '', status === '未通过' ? { push: 'project-edit', params: { id } } : null],
        ['招募节点', live ? 'now' : '', live ? '4/6 站' : '', null, live ? [['已承接 4 站', true], ['还差 2 站没人接', false, '去招商', { sheet: 'merchants' }]] : []],
        ['开售', live ? 'done' : '', '', null],
        ['结算', '', live ? '活动结束后' : '', null],
      ];
      const primary = status === '审核中' ? `<button class="btn secondary"${ui.attrs({ dialog: { title: '取消发布？', msg: '撤回审核后回到草稿，可以继续编辑再提交。', ok: '取消发布', then: { toast: '已撤回，回到草稿', state: 'draft' } } })}>取消发布</button>`
        : status === '未通过' ? `<button class="btn primary"${ui.attrs({ push: 'project-edit', params: { id } })}>修改后重新提交</button>`
          : status === '草稿' ? `<button class="btn primary"${ui.attrs({ push: 'project-edit', params: { id } })}>继续编辑</button>`
            : `<button class="btn primary"${ui.attrs({ push: 'project-edit', params: { id } })}>编辑</button>`;
      return `<div class="topic-template-pd-hero" style="background-image:url(${base.cover})"><button class="topic-template-pd-status" data-sheet="audit" data-ttcur="${id}" aria-label="状态：${stText}，查看审核记录"><i class="${dot}"></i>${stText}</button></div>
        <div class="topic-template-pd-head"><div class="topic-template-pd-title">${esc(base.title)}</div>
          <div class="topic-template-pd-meta"><button${ui.attrs({ push: 'project-edit', params: { id, focus: 'schedule' } })}>${I('calendar', 14)}${esc(base.when || '开放时间待定')}</button><button data-toast="你是这条主题的主办方">主办</button>${regs.length ? `<button${ui.attrs({ push: 'order-list', params: { topic: id } })}>已售 ${regs.length} 份</button>` : ''}</div></div>
        ${banner}
        <div class="topic-template-pd-qa">${qa.map((q) => `<button${ui.attrs(q[2])}><span>${I(q[0], 22)}</span>${q[1]}</button>`).join('')}</div>
        <div class="sec"><h3>概览</h3><button class="link" data-push="earnings">结算 ${I('chev', 14)}</button></div>
        <div class="topic-template-pd-metrics"><button${ui.attrs({ sheet: 'customers' })}><b>${regs.length}</b><span>报名</span></button><button data-toast="近 30 天浏览 ${base.views || 0} 次"><b>${status === '草稿' ? 0 : base.views || 0}</b><span>浏览</span></button><button data-push="income-detail"><b>¥${rev}</b><span>收入</span></button></div>
        <div class="sec"><h3>售卖</h3><button class="link" data-push="topic-pricing"${ui.attrs({ params: { id } })}>定价 ${I('chev', 14)}</button></div>
        <div class="topic-template-pd-metrics"><button${ui.attrs({ push: 'order-list', params: { topic: id } })}><b>${regs.length}</b><span>已售份数</span></button><button data-sheet="merchants"><b>${live ? 4 : 0}</b><span>已招节点</span></button><button data-sheet="clubs"><b>${live ? 1 : 0}</b><span>合作俱乐部</span></button></div>
        ${regs.length ? `<div class="sec"><h3>核销</h3><button class="link"${ui.attrs({ push: 'order-list', params: { topic: id, view: 'ledger' } })}>台账 ${I('chev', 14)}</button></div><div class="topic-template-pd-metrics"><button data-sheet="customers"><b>2</b><span>待核销</span></button><button data-sheet="customers"><b>1</b><span>已核销</span></button></div>` : ''}
        <div class="sec"><h3>报名<span>${regs.length} 人</span></h3>${regs.length ? `<button class="link" data-sheet="customers">全部 ${I('chev', 14)}</button>` : ''}</div>
        ${regs.length ? `<div class="group">${regs.map((r) => `<div class="topic-template-pd-reg"${ui.attrs({ push: 'order-detail', params: { id: r.id } })}>${r.img ? `<img class="topic-template-pd-av" src="${r.img}" alt="">` : `<span class="topic-template-pd-av">${esc(r.name.charAt(0))}</span>`}<div class="tx"><b>${esc(r.name)}</b><span>${r.when} · ${r.n} 份 · ¥${r.amount}</span></div><em class="${r.status === '已核销' ? 'ok' : ''}">${r.status}</em></div>`).join('')}</div>`
          : `<div class="state-box" style="margin:0 16px;padding:26px 16px"><span class="ico">${I('people', 24)}</span><b>${status === '进行中' ? '还没有人报名' : '开售后这里会显示报名'}</b><p>${status === '进行中' ? '分享给朋友，或者邀请俱乐部一起带团' : '审核通过并开售后，玩家的报名会出现在这里'}</p>${status === '进行中' ? '<button class="btn primary" data-sheet="share">分享主题</button>' : ''}</div>`}
        <div class="sec"><h3>主题</h3></div>
        <div class="topic-template-pd-tcard"${ui.attrs({ push: 'topic-detail', params: { id: 't1', host: 1 } })}><img src="${base.cover}" alt=""><div><b>${esc(base.title)}</b><span>城市定向 · 6 站</span><em>查看玩家视角 ${I('chev', 12)}</em></div></div>
        <div class="sec"><h3>审核记录</h3><button class="link" data-sheet="audit" data-ttcur="${id}">详情 ${I('chev', 14)}</button></div>
        <div class="topic-template-pd-pg">${timeline.length ? `<div class="topic-template-tl" style="padding:0">${timeline.map((r) => `<div class="topic-template-tl-row"><i class="topic-template-tl-dot ${r[0]}"></i><div><b>${esc(r[1])}</b><span>${esc(r[2])}</span></div></div>`).join('')}${ap ? '<div class="topic-template-tl-row"><i class="topic-template-tl-dot now"></i><div><b>申诉</b><span>已提交，等待平台复核</span></div></div>' : ''}</div>` : `<div class="muted small" style="text-align:center">还没有提交审核</div>`}</div>
        <div class="sec"><h3>进度<span>城市定向 · 主办</span></h3></div>
        <div class="topic-template-pd-pg">${steps.map((s) => `<div class="topic-template-pd-step ${s[1]}"><i>${s[1] === 'done' ? I('check', 11) : ''}</i><div class="m"><div class="t"><b>${s[0]}</b>${s[2] ? (s[3] ? `<button class="link small"${ui.attrs(s[3])}>${s[2]}</button>` : `<span class="mute">${s[2]}</span>`) : ''}</div>${(s[4] || []).map((u) => `<div class="topic-template-pd-sub">${I(u[1] ? 'check' : 'clock', 13)}${u[0]}${u[2] ? `<button${ui.attrs(u[3])}>${u[2]} ${I('chev', 11)}</button>` : ''}</div>`).join('')}</div></div>`).join('')}</div>
        ${tt.bar(`<button class="topic-template-pd-rules" data-ttact="rules" aria-expanded="false">${I('info', 15)}<span>哪些内容还能改</span>${I('chev', 12)}</button>${primary}`).replace('topic-template-bar"', 'topic-template-bar topic-template-pd-bar"')}`;
    },
    bind: (root) => {
      const r = root.querySelector('[data-ttact="rules"]');
      if (r) r.addEventListener('click', () => {
        const open = r.getAttribute('aria-expanded') !== 'true';
        r.setAttribute('aria-expanded', String(open));
        r.querySelector('span').textContent = open ? '开卖后日期、节点和票价不能再改，名称、描述和封面可以随时改。' : '哪些内容还能改';
      });
    },
  });

  /* ================= info-guide ================= */
  const MODES = [['城市定向', 'flag', { tab: 'home' }], ['自由探索', 'route', { tab: 'home' }], ['漫游', 'nav', { tab: 'roam' }]];
  P.page({
    id: 'info-guide', title: '城瘾玩法', area: '我的项目', route: '/subpackageA/pages/infomation/infomation',
    states: ['normal', 'loading', 'empty', 'error', 'tpl-error', 'docs-error', 'tpl-empty', 'docs-empty'],
    refs: { normal: 'B35-infomation-content', empty: 'B36-infomation-empty' },
    nav: { title: '' },
    render: ({ state }) => {
      const modes = MODES.map((m) => `<div class="topic-template-ig-mode"><span class="topic-template-ig-ico">${I(m[1], 20)}</span><b>${m[0]}</b><button class="btn primary small" style="height:42px"${ui.attrs(m[2])}>去看看</button></div>`).join('');
      let tpls; let docs;
      const tplErr = `<div class="topic-template-ig-err"><span class="ico" style="color:var(--ink3)">${I('warn', 24)}</span><b>现成玩法加载失败</b><p>网络异常，请重试</p><button class="btn secondary small" data-busy${ui.attrs({ 'busy-then': { state: 'normal' } })}>重新加载</button></div>`;
      const docErr = `<div class="topic-template-ig-err"><span class="ico" style="color:var(--ink3)">${I('warn', 24)}</span><b>玩法文档加载失败</b><p>网络异常，请重试</p><button class="btn secondary small" data-busy${ui.attrs({ 'busy-then': { state: 'normal' } })}>重试</button></div>`;
      const tplOk = () => TPLS.map((t) => `<div class="topic-template-ig-tpl"${ui.attrs({ push: 'template-detail', params: { id: t.id } })}><img src="${t.cover}" alt="" loading="lazy"><div class="m"><b>${esc(t.title)}</b><p>${esc(t.desc)}</p><div class="f"><span>${t.used > 0 ? '已玩 ' + t.used + ' 次' : ''}</span><button class="btn primary small"${ui.attrs({ push: 'template-detail', params: { id: t.id, start: 1 } })}>开始</button></div></div></div>`).join('')
          + `<button class="topic-template-ig-more" data-tab="publish">更多玩法 ${I('arrowr', 14)}</button>`;
      const docOk = () => ui.group(D.infoDocs.map((d) => ({ title: d.title, sub: d.description, on: { push: 'info-detail', params: { id: d.id } } })));
      if (state === 'loading') { tpls = ui.skeleton('list').replace(/<div class="row pad">/g, '<div class="row pad" style="margin-bottom:4px">'); docs = '<div class="pad gap8"><div class="sk" style="height:48px"></div><div class="sk" style="height:48px"></div></div>'; }
      else if (state === 'error') { tpls = tplErr; docs = docErr; }
      else if (state === 'tpl-error') { tpls = tplErr; docs = docOk(); }
      else if (state === 'docs-error') { tpls = tplOk(); docs = docErr; }
      else if (state === 'empty') {
        tpls = ui.empty({ icon: 'sparkle', title: '还没有上架的现成玩法', action: { label: '去发布广场', primary: false, on: { tab: 'publish' } } });
        docs = ui.empty({ icon: 'doc', title: '暂无玩法说明' });
      } else if (state === 'tpl-empty') {
        tpls = ui.empty({ icon: 'sparkle', title: '还没有上架的现成玩法', action: { label: '去发布广场', primary: false, on: { tab: 'publish' } } });
        docs = docOk();
      } else if (state === 'docs-empty') {
        tpls = tplOk();
        docs = ui.empty({ icon: 'doc', title: '暂无玩法说明' });
      } else {
        tpls = tplOk();
        docs = docOk();
      }
      return `<div class="lt">城瘾玩法</div>${modes}<div class="topic-template-ig-h">现成玩法</div>${tpls}<div class="topic-template-ig-h">玩法文档</div>${state === 'normal' ? '' : ''}${docs}<div style="height:40px"></div>`;
    },
  });

  /* ================= info-detail ================= */
  P.page({
    id: 'info-detail', title: '玩法详情', area: '我的项目', route: '/subpackageA/pages/infomationdetail/infomationdetail',
    states: ['normal', 'loading', 'missing-param', 'unavailable', 'error'],
    refs: { normal: 'B37-infodetail-content', loading: 'B38-infodetail-loading', 'missing-param': 'B39-infodetail-badparam', unavailable: 'B37-infodetail-content' },
    nav: { title: '', right: [{ icon: 'share', label: '分享', on: { sheet: 'share' } }] },
    render: ({ state, params }) => {
      const head = '<div class="lt">玩法详情</div>';
      if (state === 'loading') return head + `<div class="pad gap12"><div class="sk" style="height:28px;width:70%"></div><div class="sk" style="height:14px;width:40%"></div><div class="sk" style="height:16px"></div><div class="sk" style="height:16px"></div><div class="sk" style="height:16px;width:85%"></div><div class="sk" style="height:140px"></div></div>`;
      if (state === 'missing-param') return head + `<div style="height:140px"></div>` + ui.empty({ icon: 'info', title: '链接已失效', action: { label: '返回', primary: false, on: { back: '' } } }).replace('class="state-box"', 'class="state-box" style="border:0"');
      if (state === 'unavailable') return head + `<div style="height:140px"></div>` + ui.empty({ icon: 'doc', title: '这篇玩法说明暂时没有内容', action: { label: '返回玩法列表', primary: false, on: { push: 'info-guide' } } }).replace('class="state-box"', 'class="state-box" style="border:0"');
      if (state === 'error') return head + ui.error({ title: '玩法说明加载失败' });
      const d = D.infoDocs.find((x) => x.id === params.id) || D.infoDocs[0];
      return head + `<div class="topic-template-if-title">${esc(d.title)}</div><div class="topic-template-if-meta"><span>${esc(d.time)}</span><button class="link small" data-sheet="share">分享</button></div><div class="topic-template-if-html">${d.html.replace(/<a>/g, '<a data-push="badges">')}</div>
        ${ui.group(D.infoDocs.filter((x) => x.id !== d.id).map((x) => ({ title: x.title, sub: x.description, on: { push: 'info-detail', params: { id: x.id } } })), '更多玩法说明')}<div style="height:40px"></div>`;
    },
  });

  /* ================= earnings ================= */
  const BAL = '1286.40';
  const WITHDRAWABLE = 1086.4;
  const fmt = (n) => Number(n).toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 });
  function wdCheck(sh) {
    const inp = sh.querySelector('[data-ttwd]'); const hint = sh.querySelector('[data-ttwdhint]'); const btn = sh.querySelector('[data-ttwdgo]');
    const v = Number(inp.value);
    let err = '';
    if (inp.value && !(v > 0)) err = '请输入正确的金额';
    else if (v > WITHDRAWABLE) err = '超出可提现金额';
    else if (v && v < 1) err = '单笔最少 1 元';
    hint.classList.toggle('err', !!err);
    hint.querySelector('span').textContent = err || `可提现 ¥${fmt(WITHDRAWABLE)}`;
    btn.disabled = !!err || !inp.value;
  }
  document.addEventListener('click', (e) => {
    const all = e.target.closest('[data-ttwdall]');
    if (all) { const sh = all.closest('.sheet'); sh.querySelector('[data-ttwd]').value = WITHDRAWABLE.toFixed(2); wdCheck(sh); return; }
    const go = e.target.closest('[data-ttwdgo]');
    if (go) {
      const sh = go.closest('.sheet'); const amt = Number(sh.querySelector('[data-ttwd]').value);
      go.classList.add('busy');
      setTimeout(() => {
        go.classList.remove('busy');
        sh.innerHTML = `<div class="grab"></div><div class="topic-template-wd-done topic-template-insert"><span class="ok">${I('check', 28)}</span><b style="font:600 20px var(--sysd)">提现申请已提交</b><p class="muted small" style="margin:0">¥${fmt(amt)} · 请在小程序客服会话里确认金额。平台不直接打款。</p></div><div class="pad gap8" style="margin-top:18px"><button class="btn primary" data-push="withdraw-history">查看提现记录</button><button class="btn secondary" data-close>完成</button></div>`;
        P.toast('提现申请已提交');
      }, 900);
    }
  });
  function countUp(el, to) {
    if (!el) return;
    if (reduced()) { el.textContent = fmt(to); return; }
    const t0 = performance.now(); const dur = 1300;
    const step = (t) => { const k = Math.min(1, (t - t0) / dur); const e = k < .5 ? 4 * k * k * k : 1 - Math.pow(-2 * k + 2, 3) / 2; el.textContent = fmt(to * e); if (k < 1 && el.isConnected) requestAnimationFrame(step); };
    requestAnimationFrame(step);
  }
  P.page({
    id: 'earnings', title: '账户收益', area: '我的项目', route: '/subpackageA/pages/assetcenter/earnings/index',
    states: ['normal', 'loading', 'empty', 'error', 'signed-out', 'no-permission'],
    nav: { title: '' },
    sheets: {
      withdraw: () => `<h4>提现</h4><div class="topic-template-wd-amt"><span>¥</span><input data-ttwd type="number" inputmode="decimal" placeholder="0.00" aria-label="提现金额"></div><div class="topic-template-wd-hint" data-ttwdhint><span>可提现 ¥${fmt(WITHDRAWABLE)}</span><button class="link small" data-ttwdall>全部提现</button></div>
        <div class="banner info">${I('info', 16)}请在小程序客服会话里确认金额。平台不直接打款。</div><div class="pad gap8"><button class="btn primary" data-ttwdgo disabled>提交提现申请</button><button class="btn secondary" data-push="withdraw-history">提现记录</button></div>`,
      receiver: () => `<h4>个人收款</h4>${ui.group([{ icon: 'person', title: '收款人', value: '探索者', chev: false, on: { toast: '收款人与实名一致' } }, { icon: 'bag', title: '收款方式', value: '微信零钱', chev: false, on: { toast: '目前只支持微信零钱' } }])}<div class="pad gap8" style="margin-top:16px"><button class="btn danger"${ui.attrs({ dialog: { title: '解除个人收款？', msg: '解除后新的俱乐部收入会暂停，重新绑定后继续', ok: '解除绑定', danger: true, then: { toast: '已解除绑定' } } })}>解除绑定</button></div>`,
    },
    render: ({ state }) => {
      const head = '<div class="lt">账户收益</div>';
      if (state === 'loading') return head + `<div class="topic-template-er-hero"><div class="sk" style="height:14px;width:110px"></div><div class="sk" style="height:52px;width:220px;margin-top:12px"></div><div class="row" style="gap:32px;margin-top:26px">${'<div class="sk" style="width:60px;height:60px;border-radius:50%"></div>'.repeat(4)}</div></div>${ui.skeleton('list')}`;
      if (state === 'error') return head + ui.error({ title: '收益加载失败' });
      if (state === 'signed-out') return head + ui.signedOut({ title: '登录后查看账户收益', detail: '' });
      if (state === 'no-permission') return head + ui.noPermission({ title: '当前身份不能查看收益', detail: ' ', action: { label: '返回', on: { back: '' } } });
      const empty = state === 'empty';
      const acts = [['arrowr', '提现', { sheet: 'withdraw' }, true], ['list', '明细', { push: 'income-detail' }], ['chart', '分析', { push: 'earnings-analysis' }], ['ellipsis', '更多', { asheet: { items: [{ t: '本人俱乐部结算', push: 'club-settlement', params: { mine: 1 } }, { t: '个人收款', sheet: 'receiver' }, { t: '提现记录', push: 'withdraw-history' }, { t: '邀请记录', push: 'invite' }] } }]];
      const hero = `<div class="topic-template-er-hero"><span class="topic-template-er-label">账户收益（元）</span><span class="topic-template-er-amt" data-ttamt>${empty ? '0.00' : fmt(BAL)}</span>
        <div class="topic-template-er-acts">${acts.map((a) => `<button class="topic-template-er-act"${ui.attrs(empty && a[1] === '提现' ? { dialog: { title: '联系平台客服提现', msg: '还没有可提现的收益。请在小程序客服会话里确认金额。平台不直接打款。', ok: '知道了', cancel: false, then: { toast: '知道了' } } } : a[2])}><span class="${a[3] ? 'pri' : ''}">${I(a[0], 22)}</span>${a[1]}</button>`).join('')}</div></div>`;
      if (empty) return head + hero + ui.empty({ icon: 'coin', title: '还没有收益', action: { label: '去发布路线', on: { tab: 'publish' } } });
      const month = INCOME.filter((x) => x.income).slice(0, 4);
      const ico = { 1: 'route', 2: 'flag', 5: 'gift' };
      const tag = { 1: '主题售卖', 2: '活动分润', 5: '邀请奖励' };
      return head + hero + `<div class="topic-template-er-sec"><b>本月收入明细</b><button data-push="income-detail" aria-label="查看全部收益明细">12月 全部 ${I('chev', 12)}</button></div>
        <div class="topic-template-er-card">${month.map((r) => `<div class="topic-template-er-row"${ui.attrs({ push: 'income-detail', params: { id: r.id } })}><span class="topic-template-er-ic">${I(ico[r.ev] || 'coin', 18)}</span><div class="m"><b>${esc(r.title)}</b><span><i>${tag[r.ev]}</i>${r.date}</span></div><span class="v in">+${r.amount}</span></div>`).join('')}
          <div class="topic-template-er-row"${ui.attrs({ push: 'club-settlement', params: { mine: 1 } })}><span class="topic-template-er-ic">${I('people', 18)}</span><div class="m"><b>核销 #20481</b><span><i>俱乐部计酬 · 待结清</i>12月3日</span></div><span class="v in">+18.00</span></div></div>
        <div class="topic-template-er-sec"><b>我的资产</b></div>
        <div class="topic-template-er-card"><div class="topic-template-er-row" data-sheet="withdraw"><span class="topic-template-er-ic">${I('coin', 18)}</span><div class="m"><b>可提现</b></div><span class="v">${fmt(WITHDRAWABLE)}</span></div><div class="topic-template-er-row" data-dialog='{"title":"待结算","msg":"活动未结束和客诉期内的收入会先放在这里，结束后自动转为可提现。","ok":"知道了","cancel":false,"then":{"toast":"知道了"}}'><span class="topic-template-er-ic">${I('clock', 18)}</span><div class="m"><b>待结算</b></div><span class="v">200.00</span></div></div><div style="height:30px"></div>`;
    },
    bind: (root, ctx) => { if (ctx.state === 'normal') countUp(root.querySelector('[data-ttamt]'), Number(BAL)); },
  });

  /* ================= income-detail ================= */
  const FILTERS = ['全部', '创作收益', '品牌收益', '主办分润'];
  const extra = { loaded: false };
  function incomeRow(r) {
    const badge = r.ev === 1 ? '创' : r.ev === 2 ? '品' : r.title.charAt(0);
    return `<div class="topic-template-id-item${r.fresh ? ' topic-template-insert' : ''}"${ui.attrs({ dialog: { title: r.title, msg: `${r.date} · ${r.income ? '收入' : '支出'} ${r.income ? '+' : '−'}¥${r.amount}`, ok: '好', cancel: false, then: { toast: '好' } } })}><span class="topic-template-id-badge ${r.ev === 1 ? 'create' : ''}">${badge}</span><div class="m"><b>${esc(r.title)}</b><span>${r.date} · ${r.income ? '收入' : '支出'}</span></div><span class="topic-template-id-amt ${r.income ? 'in' : 'out'}">${r.income ? '+' : '−'}${r.amount}</span></div>`;
  }
  const profitPane = () => `<div class="card" style="margin:14px 16px 12px" data-toast="入账口径以平台到账记录为准，已结算不等于已入账"><div class="muted small">已入账分润</div><div style="font:700 28px var(--sysd);margin-top:4px">¥231.60</div></div>
    <div class="pad"><button class="btn primary"${ui.attrs({ dialog: { title: '联系平台客服提现', msg: '请在小程序客服会话里确认金额。平台不直接打款。', ok: '知道了', cancel: false, then: { toast: '知道了' } } })}>联系平台客服提现</button></div>
    <div class="sec"><h3>各主题结算</h3></div>${ui.group([{ title: '城市线索路线', sub: '已入账 · 已打款', value: '¥117.00', on: { push: 'club-settlement', params: { topic: 'pj1' } } }, { title: '外滩夜行 · 周五场', sub: '待结算 · 待打款', value: '—', on: { push: 'club-settlement', params: { topic: 'pj5' } } }])}`;
  P.page({
    id: 'income-detail', title: '收益明细', area: '我的项目', route: '/subpackageA/pages/assetcenter/income-detail/income-detail',
    states: ['normal', 'brand', 'empty', 'error', 'capsule-empty', 'loading', 'signed-out', 'no-permission', 'profit-empty', 'profit-denied', 'profit-error', 'profit-login'],
    nav: { title: '' },
    render: ({ state }) => {
      const head = '<div class="lt">收益明细</div>';
      const sel = state === 'brand' ? 2 : state === 'capsule-empty' ? 1 : state === 'profit-empty' ? 3 : 0;
      const filter = `<div class="topic-template-id-filter">${ui.seg(FILTERS, sel, 'idf')}</div>`;
      const rev = `<div class="topic-template-rv"${ui.attrs({ push: 'club-settlement', params: { rev: 1 } })}><div class="topic-template-rv-h"><b>外滩夜行 · 周五场</b><span>已分配</span></div><div class="topic-template-rv-when">12月8日</div><div class="topic-template-rv-line"><span>推广分佣</span><em>+12.00</em></div><div class="topic-template-rv-line"><span>退款冲回</span><em class="rev">−3.40</em></div></div>
        <div class="topic-template-rv"${ui.attrs({ push: 'club-settlement', params: { rev: 2 } })}><div class="topic-template-rv-h"><b>城市线索路线</b><span class="wait">待分配</span></div><div class="topic-template-rv-when">12月10日</div><div class="topic-template-rv-line"><span>推广分佣</span><em>+5.85</em></div></div>`;
      if (state === 'error') return head + ui.seg(['收益', '分佣'], 0, 'idr') + filter + ui.error({ title: '收益明细加载失败' });
      if (state === 'no-permission') return head + ui.noPermission({ title: '当前身份不能查看收益明细', detail: ' ', action: { label: '返回', on: { back: '' } } });
      if (state === 'profit-denied') return head + ui.noPermission({ title: '当前身份不能查看分润', detail: ' ', action: { label: '返回', on: { back: '' } } });
      if (state === 'profit-error') return head + ui.error({ title: '分润数据加载失败' });
      if (state === 'profit-login') return head + ui.signedOut({ title: '登录后查看主办分润', detail: '' });
      // state gap (create area): income is the creator's own ledger — it loads, and needs sign-in
      if (state === 'loading') return head + ui.seg(['收益', '分佣'], 0, 'idr') + filter + ui.skeleton('list');
      if (state === 'signed-out') return head + ui.signedOut({ title: '登录后查看收益明细', detail: '' });
      const all = state === 'empty' || state === 'capsule-empty' ? [] : INCOME.concat(extra.loaded ? MORE_INCOME : []);
      const lists = [all, all.filter((r) => r.ev === 1), all.filter((r) => r.ev === 2)];
      const pane = (i) => {
        if (i === 3) return state === 'empty' || state === 'profit-empty' ? ui.empty({ icon: 'tray', title: '还没有合作结算' }) : profitPane();
        const l = lists[i];
        if (state === 'capsule-empty' && i === 0) return ui.empty({ icon: 'tray', title: '还没有收益记录' });
        if (!l.length) return ui.empty({ icon: 'tray', title: i === 0 ? '还没有收益记录' : FILTERS[i] + '还没有收益' });
        return `<div data-ttlist="${i}" style="margin-top:6px">${l.map(incomeRow).join('')}</div>${i === 0 && !extra.loaded ? '<div style="text-align:center;padding:14px"><button class="btn secondary small" data-ttact="more">加载更多</button></div>' : ''}`;
      };
      const inc = filter + FILTERS.map((f, i) => ui.pane('idf', i, pane(i), sel)).join('');
      return head + ui.seg(['收益', '分佣'], 0, 'idr') + ui.pane('idr', 0, inc) + ui.pane('idr', 1, `<div style="height:14px"></div>${state === 'empty' ? ui.empty({ icon: 'tray', title: '还没有分佣' }) : rev}`) + '<div style="height:30px"></div>';
    },
    bind: (root) => {
      const b = root.querySelector('[data-ttact="more"]');
      if (b) b.addEventListener('click', () => {
        b.classList.add('busy');
        setTimeout(() => {
          extra.loaded = true;
          const list = root.querySelector('[data-ttlist="0"]');
          list.insertAdjacentHTML('beforeend', MORE_INCOME.map((r) => incomeRow(Object.assign({ fresh: true }, r))).join(''));
          b.parentElement.innerHTML = '<span class="muted small">没有更多了</span>';
        }, 800);
      });
    },
  });

  /* ================= earnings-analysis ================= */
  const SERIES = { income: [86.2, 140, 64.5, 212.8, 168.3, 262.8], withdraw: [0, 100, 0, 300, 0, 200] };
  const MONTHS = ['7月', '8月', '9月', '10月', '11月', '12月'];
  const SOURCES = [['主题售卖', 46.8], ['活动分润', 206], ['邀请奖励', 10]];
  P.page({
    id: 'earnings-analysis', title: '分析', area: '我的项目', route: '/subpackageA/pages/assetcenter/analysis/index',
    states: ['normal', 'loading', 'empty', 'error', 'signed-out'],
    nav: { title: '' },
    render: ({ state }) => {
      const head = '<div class="lt">分析</div>';
      const seg = ui.seg(['收入', '提现'], 0, 'anm');
      if (state === 'loading') return head + seg + '<div style="height:16px"></div>' + ui.skeleton('list');
      if (state === 'error') return head + seg + ui.error({ title: '分析数据加载失败' });
      if (state === 'signed-out') return head + seg + ui.signedOut({ title: '登录后查看', detail: '' });
      const empty = state === 'empty';
      const card = (mode) => {
        const s = empty ? [0, 0, 0, 0, 0, 0] : SERIES[mode];
        const max = Math.max.apply(null, s) || 1;
        return `<div class="topic-template-an-card" data-ttmode="${mode}"><div class="topic-template-an-k" data-ttk>12月${mode === 'income' ? '收入' : '提现'}</div><div class="topic-template-an-v" data-ttv>¥${fmt(s[5])}</div>
          <div class="topic-template-an-bars">${s.map((v, i) => `<button class="topic-template-an-bar${i === 5 ? ' cur' : ''}" data-ttact="bar" data-i="${i}" data-v="${v}" aria-label="${MONTHS[i]} ${v} 元"><span class="topic-template-an-track"><i class="topic-template-an-fill" style="height:${Math.max(3, Math.round(v / max * 100))}%"></i></span>${MONTHS[i]}</button>`).join('')}</div></div>`;
      };
      const total = SOURCES.reduce((a, b) => a + b[1], 0);
      const src = `<div class="topic-template-an-card"><span class="topic-template-an-sec">收入来源</span>${empty ? '<span class="topic-template-an-none">这个月还没有收入</span>' : SOURCES.map((x) => `<div class="topic-template-an-src"${ui.attrs({ push: 'income-detail', pstate: x[0] === '活动分润' ? 'brand' : 'normal' })}><div class="r"><span>${x[0]}</span><b>¥${fmt(x[1])}</b></div><div class="t"><i style="width:${Math.round(x[1] / total * 100)}%"></i></div></div>`).join('')}</div>`;
      return head + seg + '<div style="height:20px"></div>' + ui.pane('anm', 0, card('income') + src) + ui.pane('anm', 1, card('withdraw') + `<div class="pad"><button class="btn secondary" data-push="withdraw-history">提现记录</button></div>`);
    },
    bind: (root) => {
      root.querySelectorAll('[data-ttmode]').forEach((c) => c.addEventListener('click', (e) => {
        const b = e.target.closest('[data-ttact="bar"]'); if (!b) return;
        c.querySelectorAll('.topic-template-an-bar').forEach((x) => x.classList.toggle('cur', x === b));
        c.querySelector('[data-ttk]').textContent = MONTHS[+b.dataset.i] + (c.dataset.ttmode === 'income' ? '收入' : '提现');
        c.querySelector('[data-ttv]').textContent = '¥' + fmt(b.dataset.v);
      }));
    },
  });
})(window.Proto);
