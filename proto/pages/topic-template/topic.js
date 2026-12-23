/* topic-template lane · topic.js — 主题详情 / 主题票夹 / 定价 / 合作方 / 商家承接视图 / 商家报名.
   Mirrors chengyinhub-xcx/pages/topic/{index,tickets,pricing,pricing/partner,merchantinfo,merchantapply}.
   Skipped on purpose: /pages/topic/catalog (dead redirect, 城市合集已下线) and /pages/topic/settlement (legacy duplicate). */
(function (P) {
  'use strict';
  const ui = P.ui;
  const I = P.icon;
  const esc = P.esc;
  const at = ui.attrs;
  const tt = P.tt;
  const D = P.data.tt;
  const A = tt.img;
  const C = tt.cover;
  const yuan = (n) => '¥' + (Math.round(Number(n) * 100) / 100).toFixed(2).replace(/\.00$/, '');
  const reduced = () => window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  const topScreen = () => { const s = document.querySelectorAll('#stack .screen'); return s[s.length - 1]; };
  const L = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh);

  P.icons['tp-bookmark'] = '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round" d="M6.5 3.5h11v17L12 16.5l-5.5 4z"/>';
  P.icons['tp-bookmark-on'] = '<path fill="currentColor" d="M6.5 3.5h11v17L12 16.5l-5.5 4z"/>';

  /* ======================================================================
     shared sample data for this file
     ====================================================================== */
  const TD = (D.topicDetail = {
    publisher: { name: '城瘾官方', avatar: 'assets/avatar.jpg' },
    heroIntro: '沿着城市年轮，找到建筑细节与街区故事。六座老建筑、三章线索，一个下午走完一段上海。',
    gallery: [C('topic-old-movie'), C('topic-time-pollution'), C('topic-life-backup')],
    story: '1937 年的一个清晨，城里的钟楼一夜之间停摆。七十年后，有人在老建筑的门牌、窗棂和奠基石上留下了一串年份。\n\n你会收到第一张线索卡：从思南路出发，读懂每一栋房子开口说的那一年。',
    departNotes: ['标准单人票 ¥39', '双人同玩票 ¥69 · 2 人同玩一张票', '含 线索卡、到店礼、通关勋章', '中途可暂停，下次接着玩', '通关得勋章「老建筑年份线索 · 通关」', '全程步行约 3.2 公里，请穿舒适的鞋'],
    stats: (T) => [
      { label: '评价', value: T.rating.toFixed(1), stars: Math.round(T.rating) },
      { label: '预计游玩', value: T.hours + '+', sub: '小时' },
      { label: '总里程', value: '3.2', sub: '公里' },
      { label: '游玩关卡', value: String(T.nodes), sub: '站' },
      { label: '互动游戏', value: '6', sub: '个' },
      { label: '已参加', value: String(T.sold), sub: '人' },
    ],
    merchants: [
      { id: 'm1', name: '思南书局', perk: '到店送一张年份书签', desc: '老洋房里的书店，第一章的线索藏在二楼', place: '思南公馆', gift: '书签', img: C('topic-fe-craft') },
      { id: 'm2', name: '老码头咖啡', perk: '到店出示订单，拿铁减 8 元', desc: '外滩边上的烘焙工坊', place: '外滩信号塔', gift: '咖啡券', img: C('topic-fe-coffee') },
      { id: 'm3', name: '大世界茶室', perk: '免费续一壶茶', desc: '钟声曾经传到的地方', place: '大世界', gift: '', img: C('topic-fe-tea') },
    ],
    chapterImgs: [C('topic-old-movie'), C('topic-time-pollution'), C('topic-life-backup')],
    nodeImgs: { n1: C('game-detail-observation'), n2: C('game-secret-question'), n3: C('game-music-corner'), n4: C('game-street-puzzle'), n5: C('game-secret-code'), n6: C('game-photo-moment') },
    walks: { n2: '直线约 450 米', n4: '直线约 1.1 公里', n6: '直线约 600 米' },
    gifts: { n1: '年份书签', n5: '拿铁减 8 元' },
    days: [
      { id: 'd1', week: '周六', day: '12/13', detailText: '2 场' },
      { id: 'd2', week: '周日', day: '12/14', detailText: '1 场' },
      { id: 'd3', week: '周六', day: '12/20', detailText: '2 场' },
      { id: 'd4', week: '周日', day: '12/21', detailText: '1 场' },
    ],
    tickets: [
      { id: 'k1', name: '成人票 · 14:00 场', rule: '含全程线索卡与到店礼', price: 39, remaining: 8 },
      { id: 'k2', name: '学生票 · 14:00 场', rule: '凭学生证到场核验', price: 29, remaining: 0 },
      { id: 'k3', name: '双人票 · 19:00 夜场', rule: '2 人同玩一张票', price: 69, remaining: 3 },
    ],
    sessions: [
      { id: 's1', name: '周六下午场', time: '12月13日 14:00–18:00', meet: '思南公馆南门', refund: '开场前 24 小时可退', price: 39, remaining: 8 },
      { id: 's2', name: '周日夜行场', time: '12月14日 19:00–22:30', meet: '大世界正门', refund: '开场前 24 小时可退', price: 49, remaining: 3 },
    ],
    lineup: [
      { key: 'l1', name: '外滩夜行俱乐部', role: '俱乐部', kind: 'club', id: 'c1', avatar: 'assets/club_apply_hero.jpg' },
      { key: 'l2', name: '思南书局', role: '商家', kind: 'merchant', id: 'm1', avatar: C('topic-fe-craft') },
      { key: 'l3', name: '老码头咖啡', role: '商家', kind: 'merchant', id: 'm2', avatar: C('topic-fe-coffee') },
    ],
    teams: { need: 3, rows: [
      // 12-19 v4: sub = 开始时间 · 集合点 (mini-program topic-motion buildTeams: 'M/D HH:mm · addressName'); need = Σ missing
      { id: 'tm1', title: '周六下午 · 年份侦探队', en: 'Sat afternoon · Year Detectives', sub: '12/13 14:00 · 思南公馆南门', subEn: '12/13 14:00 · Sinan Mansions south gate', count: '3/4', missing: 1 },
      { id: 'tm2', title: '周日夜行 · 钟声小组', en: 'Sun night walk · Bell Chimes', sub: '12/14 19:00 · 大世界正门', subEn: '12/14 19:00 · Great World main gate', count: '2/4', missing: 2 },
      { id: 'tm3', title: '周日夜行 · 老码头四人组', en: 'Sun night walk · Old Dock Four', sub: '12/14 19:30 · 大世界正门', subEn: '12/14 19:30 · Great World main gate', count: '4/4', missing: 0 },
    ] },
    reviews: [
      { id: 'r1', who: '阿柚', when: '12月7日', rating: 5, verified: true, dims: ['路线 5', '谜题 5', '商家 4'], tags: ['适合拍照', '节奏刚好'], text: '第一次知道门牌上能读出这么多故事，走到外滩那一章真的有点感动。', photos: [C('topic-old-movie'), C('topic-shanghai-slice')] },
      { id: 'r2', who: '城市漫步者', when: '12月3日', rating: 5, verified: true, dims: ['路线 4', '谜题 5'], tags: ['含剧透'], text: '最后的答案是把六个年份加起来，钟楼停摆那年就是密码……', spoiler: true, photos: [] },
      { id: 'r3', who: '小林', when: '11月29日', rating: 4, verified: false, dims: [], tags: ['亲子友好'], text: '带孩子走了一半，剩下的下周接着玩，暂停很方便。', photos: [] },
    ],
    moreReviews: [
      { id: 'r4', who: 'Momo', when: '11月21日', rating: 5, verified: true, dims: ['路线 5'], tags: [], text: '思南书局送的书签很好看，店员也知道这条线。', photos: [] },
      { id: 'r5', who: '周末出逃', when: '11月18日', rating: 4, verified: true, dims: [], tags: ['走得有点多'], text: '3 公里多，穿运动鞋。线索设计很用心。', photos: [] },
      { id: 'r6', who: 'Echo', when: '11月10日', rating: 5, verified: false, dims: [], tags: [], text: '和朋友两个人买的双人票，很划算。', photos: [] },
    ],
    bars: [{ star: 5, percent: 78, count: 18 }, { star: 4, percent: 17, count: 4 }, { star: 3, percent: 5, count: 1 }, { star: 2, percent: 0, count: 0 }, { star: 1, percent: 0, count: 0 }],
    cast: [
      { id: 'c1', name: '钟表匠老周', identity: '钟楼最后的守夜人', face: C('game-midnight-radio') },
      { id: 'c2', name: '林小姐', identity: '1937 年的报社记者', face: C('game-style-mission') },
      { id: 'c3', name: '邮差阿福', identity: '每封信都记得年份', face: C('game-relay') },
    ],
  });

  /* live state that must survive state flips / sheet reopen */
  const S = {
    fav: {},
    buy: { opt: 0, qty: 1 },
    sess: { day: 0, ticket: null, qty: 1 },
    ck: { consent: false, promo: '', promoOk: false, name: '探索者' }, // the phone number lives in P.link
    vote: { star: -1, text: '', photos: [] },
    prep: [false, false, false],
    pr: { mode: 0, leadCost: '200', teamSize: '10', price: 49 },
    ma: { address: '', rule: '', photos: [], start: '', end: '', time: '', limit: '', touched: false, calA: null, calB: null },
    mi: { chapter: 1, tpl: null },
  };

  const BUY_OPTS = [
    { name: '标准单人票', short: '单人', people: 1, k: 1, icon: 'person' },
    { name: '双人同玩票', short: '双人', people: 2, k: 69 / 39, icon: 'people' },
    { name: '三人小队票', short: '小队', people: 3, k: 99 / 39, icon: 'people' },
  ];
  const optPrice = (T, i) => Math.round((T.price || 39) * BUY_OPTS[i].k);

  /* ======================================================================
     CSS
     ====================================================================== */
  tt.css('topic', `
    .topic-template-tpd-cover{position:relative;height:874px;margin-top:-106px;overflow:hidden;background:#0b0f1c}
    .topic-template-tpd-cover .kb{position:absolute;inset:0;background:center/cover no-repeat;animation:topic-template-tpd-kb 14s ease-in-out infinite alternate}
    .topic-template-tpd-cover::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.25) 0,rgba(0,0,0,0) 30%,rgba(0,0,0,.2) 55%,rgba(0,0,0,.88) 100%)}
    @keyframes topic-template-tpd-kb{from{transform:scale(1)}to{transform:scale(1.12) translateY(-10px)}}
    .topic-template-tpd-cover .txt{position:absolute;left:20px;right:20px;bottom:150px;z-index:1;display:flex;flex-direction:column;align-items:center;text-align:center;gap:10px}
    .topic-template-tpd-cover .ty{height:26px;padding:0 12px;border-radius:12px;border:1px solid rgba(255,255,255,.35);background:rgba(255,255,255,.08);font-size:12px;letter-spacing:2px;display:inline-flex;align-items:center;color:var(--ink2)}
    .topic-template-tpd-cover h1{margin:0;font:600 34px/1.15 var(--sysd);letter-spacing:-.5px}
    .topic-template-tpd-cover p{margin:0;color:var(--ink2);font-size:15px}
    .topic-template-tpd-cvbtn{margin-top:16px;height:49px;padding:0 35px;border-radius:22px;background:rgba(255,255,255,.14);border:.5px solid rgba(255,255,255,.38);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);font:600 15px var(--sys);color:#fff;cursor:pointer;transition:transform .2s var(--spring)}
    .topic-template-tpd-cvbtn:active,.topic-template-tpd-cta:active,.topic-template-tpd-sq:active{transform:scale(.96)}
    .topic-template-tpd-cover .off{position:absolute;top:112px;left:0;right:0;z-index:2}
    .topic-template-tpd-hero{position:relative;height:560px;overflow:hidden}
    .topic-template-tpd-hero .trk{position:absolute;inset:0;display:flex;overflow-x:auto;scroll-snap-type:x mandatory;scrollbar-width:none}
    .topic-template-tpd-hero .trk::-webkit-scrollbar{display:none}
    .topic-template-tpd-hero .trk>div{flex:0 0 100%;scroll-snap-align:start;background:center/cover no-repeat}
    .topic-template-tpd-hero .shade{position:absolute;inset:0;pointer-events:none;background:linear-gradient(180deg,rgba(0,0,0,0) 30%,rgba(0,0,0,.65) 62%,#000 100%)}
    .topic-template-tpd-hero .dots{position:absolute;top:120px;left:0;right:0;display:flex;justify-content:center;gap:5px;pointer-events:none}
    .topic-template-tpd-hero .dots i{width:6px;height:6px;border-radius:3px;background:rgba(255,255,255,.35)}.topic-template-tpd-hero .dots i.on{background:#fff;width:16px}
    .topic-template-tpd-hero .info{position:absolute;left:16px;right:16px;bottom:18px;display:flex;flex-direction:column;gap:8px}
    .topic-template-tpd-by{display:flex;align-items:center;gap:6px;font-size:13px;color:var(--ink2);cursor:pointer}
    .topic-template-tpd-by img{width:22px;height:22px;border-radius:50%;object-fit:cover}
    .topic-template-tpd-by b{color:#fff;font-weight:600}
    .topic-template-tpd-place{font-size:12px;letter-spacing:2px;color:var(--ink3)}
    .topic-template-tpd-hero h2{margin:0;font:600 37px/1.08 var(--sysd);letter-spacing:-.5px}
    .topic-template-tpd-hero .desc{font-size:13px;color:var(--ink2);line-height:1.55}
    .topic-template-tpd-acts{display:flex;gap:10px;align-items:center;margin-top:6px}
    .topic-template-tpd-cta{height:51px;min-width:154px;padding:0 27px;border-radius:28px;background:#fff;color:#000;border:0;font:600 15px var(--sys);cursor:pointer;transition:transform .2s var(--spring)}
    .topic-template-tpd-cta.off{background:rgba(255,255,255,.2);color:var(--ink2)}
    .topic-template-tpd-sq{width:51px;height:51px;border-radius:16px;background:rgba(255,255,255,.12);border:.5px solid rgba(255,255,255,.3);display:grid;place-items:center;color:#fff;cursor:pointer;transition:transform .2s var(--spring)}
    .topic-template-tpd-sq .on-i{display:none}.topic-template-tpd-sq.on .on-i{display:block}.topic-template-tpd-sq.on .off-i{display:none}
    .topic-template-tpd-banner{margin:12px 16px 0}
    .topic-template-tpd-stat{display:flex;overflow-x:auto;scrollbar-width:none;padding:14px 8px;border-top:.5px solid var(--line);border-bottom:.5px solid var(--line);background:#0c0c0d}
    .topic-template-tpd-stat::-webkit-scrollbar{display:none}
    .topic-template-tpd-stat .c{flex:0 0 121px;display:flex;flex-direction:column;align-items:center;gap:3px;text-align:center}
    .topic-template-tpd-stat .c+.c{border-left:.5px solid var(--line)}
    .topic-template-tpd-stat .l{font-size:12px;color:var(--ink3)}
    .topic-template-tpd-stat .v{font:600 20px var(--sysd);font-variant-numeric:tabular-nums}
    .topic-template-tpd-stat .s{font-size:12px;color:var(--ink3)}
    .topic-template-tpd-stat .st{display:flex;gap:1px;color:#FFD60A}.topic-template-tpd-stat .st svg{width:10px;height:10px}
    .topic-template-tpd-stat .badge-img{width:34px;height:34px;object-fit:contain;cursor:pointer}
    .topic-template-tpd-tabs{position:sticky;top:96px;z-index:12;background:var(--bg);padding-top:4px}
    .topic-template-tpd-tabs .topic-template-tabs{margin:0}
    .topic-template-tpd-pane{padding:0 16px 8px}
    .topic-template-tpd-h{margin:24px 0 12px;font:600 17px var(--sysd);color:#ddd;display:flex;justify-content:space-between;align-items:baseline}
    .topic-template-tpd-h small{font:400 13px var(--sys);color:var(--ink3)}
    .topic-template-tpd-p{color:var(--ink2);font-size:15px;line-height:1.7;white-space:pre-line;margin:0}
    .topic-template-tpd-hr{height:.5px;background:var(--line);margin:20px 0 0}
    .topic-template-tpd-mc{display:flex;gap:12px;overflow-x:auto;scrollbar-width:none;margin:0 -16px;padding:0 16px 4px}
    .topic-template-tpd-mc::-webkit-scrollbar{display:none}
    .topic-template-tpd-mcard{flex:0 0 248px;height:200px;border-radius:22px;position:relative;overflow:hidden;background:center/cover var(--elev);cursor:pointer}
    .topic-template-tpd-mcard::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0) 25%,rgba(0,0,0,.85))}
    .topic-template-tpd-mcard .gift{position:absolute;top:10px;left:10px;z-index:1;font-size:12px;padding:3px 8px;border-radius:8px;background:rgba(255,159,10,.9);color:#000;font-weight:600}
    .topic-template-tpd-mcard .in{position:absolute;left:12px;right:12px;bottom:12px;z-index:1;display:flex;flex-direction:column;gap:3px}
    .topic-template-tpd-mcard b{font:600 15px var(--sysd)}.topic-template-tpd-mcard .perk{font-size:12px;color:#FFB340}.topic-template-tpd-mcard .d{font-size:12px;color:var(--ink2);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-tpd-mcard .row2{display:flex;justify-content:space-between;align-items:center;margin-top:4px;font-size:12px;color:var(--ink3)}
    .topic-template-tpd-mcard .go{height:28px;padding:0 12px;border-radius:12px;background:#fff;color:#000;font:600 12px var(--sys);border:0;cursor:pointer}
    .topic-template-tpd-row{display:flex;align-items:center;gap:10px;padding:14px;border-radius:16px;background:var(--elev);margin-top:12px;cursor:pointer;font-size:15px}
    .topic-template-tpd-row span{flex:1}.topic-template-tpd-row .chev{opacity:.5}.topic-template-tpd-row.tp-prep-err{color:#FF6961}.topic-template-tpd-row.tp-prep-ok>svg:first-child{color:#30D158}
    .topic-template-tpd-teams .tr[role=button]{cursor:pointer}.topic-template-tpd-teams .tr .chev{opacity:.4;flex:0 0 auto}.topic-template-tpd-teams .ft{cursor:pointer}
    .topic-template-tpd-chaps{display:flex;flex-direction:column;gap:10px}
    .topic-template-tpd-chap{display:flex;gap:12px;padding:10px;border-radius:16px;background:var(--elev);cursor:pointer;transition:background .2s}
    .topic-template-tpd-chap img{width:96px;height:72px;border-radius:12px;object-fit:cover;flex:0 0 auto}
    .topic-template-tpd-chap b{display:block;font:600 15px var(--sysd)}
    .topic-template-tpd-chap .m{font-size:12px;color:var(--ink3);margin-top:4px}
    .topic-template-tpd-chap .x{display:grid;grid-template-rows:0fr;transition:grid-template-rows .35s var(--ease)}
    .topic-template-tpd-chap .x>div{overflow:hidden;font-size:13px;color:var(--ink2);line-height:1.6}
    .topic-template-tpd-chap.is-open{background:var(--raised)}.topic-template-tpd-chap.is-open .x{grid-template-rows:1fr}.topic-template-tpd-chap.is-open .x>div{margin-top:6px}
    .topic-template-tpd-inc{border-radius:16px;background:var(--elev);padding:14px 16px;margin-top:16px}
    .topic-template-tpd-inc b{display:block;font-size:13px;margin-bottom:8px}
    .topic-template-tpd-inc div{font-size:13px;color:var(--ink2);padding:5px 0 5px 14px;position:relative}
    .topic-template-tpd-inc div::before{content:"";position:absolute;left:0;top:13px;width:5px;height:5px;border-radius:50%;background:var(--ink3)}
    .topic-template-tpd-sess{display:flex;gap:12px;padding:14px;border-radius:16px;background:var(--elev);margin-bottom:10px;cursor:pointer}
    .topic-template-tpd-sess .mn{flex:1;min-width:0}.topic-template-tpd-sess b{display:block;font-size:15px}
    .topic-template-tpd-sess .t{font-size:13px;color:var(--ink2);margin-top:3px}.topic-template-tpd-sess .mt{font-size:12px;color:var(--ink3);margin-top:3px}
    .topic-template-tpd-sess .sd{text-align:right}.topic-template-tpd-sess .pr{font:600 17px var(--sysd)}.topic-template-tpd-sess .lf{font-size:12px;color:var(--green);margin-top:4px}.topic-template-tpd-sess .lf.no{color:var(--red)}
    .topic-template-tpd-note{font-size:12px;color:var(--ink3);text-align:center;margin-top:4px}
    .topic-template-tpd-lineup{display:flex;gap:14px;overflow-x:auto;scrollbar-width:none}
    .topic-template-tpd-lu{flex:0 0 auto;width:84px;display:flex;flex-direction:column;align-items:center;gap:6px;cursor:pointer;text-align:center}
    .topic-template-tpd-lu img{width:47px;height:47px;border-radius:50%;object-fit:cover;box-shadow:0 0 0 .5px var(--glass-edge)}
    .topic-template-tpd-lu b{font-size:13px;font-weight:500;max-width:84px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.topic-template-tpd-lu span{font-size:12px;color:var(--ink3)}
    .topic-template-tpd-teams{border-radius:16px;background:var(--elev);padding:14px 16px;cursor:pointer}
    .topic-template-tpd-teams .hd{display:flex;justify-content:space-between;font-size:13px;margin-bottom:6px}.topic-template-tpd-teams .hd i{font-style:normal;color:#FFB340}
    .topic-template-tpd-teams .tr{display:flex;align-items:center;gap:10px;padding:9px 0;border-top:.5px solid var(--line)}
    .topic-template-tpd-teams .fc{display:flex}.topic-template-tpd-teams .fc img{width:24px;height:24px;border-radius:50%;border:1.5px solid var(--elev);margin-left:-6px;object-fit:cover}.topic-template-tpd-teams .fc img:first-child{margin-left:0}
    .topic-template-tpd-teams .tx{flex:1;min-width:0}.topic-template-tpd-teams .tx b{display:block;font-size:13px;font-weight:500}.topic-template-tpd-teams .tx span{font-size:12px;color:var(--ink3)}
    .topic-template-tpd-teams .cn{text-align:right;font:600 15px var(--sysd)}.topic-template-tpd-teams .cn small{display:block;font:400 12px var(--sys);color:#FFB340}
    .topic-template-tpd-teams .ft{display:flex;justify-content:center;align-items:center;gap:4px;font-size:13px;color:var(--ink2);padding-top:10px;border-top:.5px solid var(--line)}
    .topic-template-tpd-rv{border-radius:16px;background:var(--elev);padding:16px}
    .topic-template-tpd-rv .top{display:flex;align-items:center;gap:14px}
    .topic-template-tpd-rv .big{font:700 40px var(--sysd)}
    .topic-template-tpd-rv .stars{display:flex;gap:2px;color:#FFD60A}.topic-template-tpd-rv .stars svg{width:13px;height:13px}
    .topic-template-tpd-rv .cnt{font-size:12px;color:var(--ink3);margin-top:3px}
    .topic-template-tpd-rv .w{margin-left:auto;height:32px;padding:0 14px;border-radius:16px;border:.5px solid rgba(255,255,255,.2);background:rgba(255,255,255,.08);color:#fff;font:600 13px var(--sys);cursor:pointer}
    .topic-template-tpd-bars{margin-top:12px;display:flex;flex-direction:column;gap:5px}
    .topic-template-tpd-bars div{display:flex;align-items:center;gap:8px;font-size:12px;color:var(--ink3)}
    .topic-template-tpd-bars i{flex:1;height:5px;border-radius:3px;background:rgba(255,255,255,.1);overflow:hidden;position:relative}
    .topic-template-tpd-bars i u{position:absolute;inset:0 auto 0 0;background:#FFD60A;border-radius:3px}
    .topic-template-tpd-rvi{padding:14px 0;border-top:.5px solid var(--line)}.topic-template-tpd-rvi:first-child{border-top:0}
    .topic-template-tpd-rvi .hd{display:flex;justify-content:space-between;align-items:flex-start}
    .topic-template-tpd-rvi .n{font-size:15px;font-weight:600;display:flex;gap:6px;align-items:center}
    .topic-template-tpd-rvi .vf{font:500 12px var(--sys);color:#5BE584;background:rgba(48,209,88,.14);padding:2px 6px;border-radius:8px}
    .topic-template-tpd-rvi .tm{font-size:12px;color:var(--ink3);margin-top:2px}
    .topic-template-tpd-rvi .r{display:flex;align-items:center;gap:8px;color:#FFD60A}.topic-template-tpd-rvi .r svg{width:12px;height:12px}
    .topic-template-tpd-rvi .rep{background:none;border:0;color:var(--ink3);font-size:12px;cursor:pointer;padding:4px}
    .topic-template-tpd-rvi .dims{display:flex;gap:6px;flex-wrap:wrap;margin-top:8px}
    .topic-template-tpd-rvi .dims span{font-size:12px;color:var(--ink2);background:rgba(255,255,255,.06);padding:2px 8px;border-radius:8px}
    .topic-template-tpd-rvi .dims span.tg{color:#64A8FF;background:rgba(10,132,255,.12)}
    .topic-template-tpd-rvi .bd{font-size:13px;color:var(--ink2);line-height:1.6;margin-top:8px}
    .topic-template-tpd-spoil{position:relative;margin-top:8px;border-radius:12px;overflow:hidden;cursor:pointer}
    .topic-template-tpd-spoil .bl{filter:blur(6px);font-size:13px;color:var(--ink2);line-height:1.6;padding:6px}
    .topic-template-tpd-spoil .vl{position:absolute;inset:0;display:grid;place-items:center;background:rgba(0,0,0,.35);font-size:13px;font-weight:600}
    .topic-template-tpd-ph{display:flex;gap:8px;margin-top:10px}
    .topic-template-tpd-ph img{width:84px;height:84px;border-radius:8px;object-fit:cover;cursor:pointer}
    .topic-template-tpd-more{display:block;width:100%;margin-top:6px;padding:12px;border:0;background:none;color:var(--link);font:500 13px var(--sys);cursor:pointer}
    .topic-template-tpd-report{display:block;margin:18px auto 0;background:none;border:0;color:var(--ink3);font-size:13px;cursor:pointer;text-decoration:underline}
    .topic-template-tpd-fan{position:relative;height:250px;margin:16px 0 6px;cursor:pointer}
    .topic-template-tpd-fan div{position:absolute;left:50%;top:14px;width:172px;height:220px;margin-left:-86px;border-radius:22px;background:center/cover var(--elev);box-shadow:0 18px 40px rgba(0,0,0,.6);transition:transform .55s var(--spring);display:flex;align-items:flex-end;padding:12px;overflow:hidden}
    .topic-template-tpd-fan div::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0) 45%,rgba(0,0,0,.8))}
    .topic-template-tpd-fan div span{position:relative;z-index:1;font:600 13px var(--sysd)}
    .topic-template-tpd-fan .p0{transform:rotate(0) translateY(0);z-index:3}.topic-template-tpd-fan .p1{transform:rotate(-11deg) translate(-74px,14px);z-index:2}.topic-template-tpd-fan .p2{transform:rotate(11deg) translate(74px,14px);z-index:1}
    .topic-template-tpd-shead{text-align:center}.topic-template-tpd-shead b{display:block;font:700 20px var(--sysd)}.topic-template-tpd-shead span{font-size:13px;color:var(--ink3)}
    .topic-template-tpd-lead{text-align:center;color:var(--ink2);font-size:13px;margin:10px 12px 0}
    .topic-template-tpd-cast{display:flex;gap:16px;overflow-x:auto;scrollbar-width:none}
    .topic-template-tpd-cast>div{flex:0 0 auto;width:76px;text-align:center;cursor:pointer}
    .topic-template-tpd-cast img{width:54px;height:54px;border-radius:50%;object-fit:cover}
    .topic-template-tpd-cast b{display:block;font-size:13px;font-weight:500;margin-top:4px}.topic-template-tpd-cast span{font-size:12px;color:var(--ink3);display:block;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-tpd-scs{display:flex;flex-direction:column;gap:10px}
    .topic-template-tpd-sc{position:relative;min-height:87px;border-radius:22px;overflow:hidden;cursor:pointer;background:var(--elev)}
    .topic-template-tpd-sc .im{position:absolute;inset:0;background:center/cover;filter:saturate(.9)}
    .topic-template-tpd-sc .sh{position:absolute;inset:0;background:linear-gradient(90deg,rgba(0,0,0,.8),rgba(0,0,0,.35))}
    .topic-template-tpd-sc .hd{position:relative;padding:16px 46px 0 16px}.topic-template-tpd-sc .hd small{display:block;font-size:12px;color:var(--ink3);letter-spacing:1px}.topic-template-tpd-sc .hd b{font:600 17px var(--sysd)}
    .topic-template-tpd-sc .cv{position:absolute;right:16px;top:30px;opacity:.75;transition:transform .3s var(--spring)}
    .topic-template-tpd-sc.is-open .cv{transform:rotate(90deg)}
    .topic-template-tpd-sc .bd{position:relative;display:grid;grid-template-rows:0fr;transition:grid-template-rows .35s var(--ease);padding:0 16px}
    .topic-template-tpd-sc .bd>div{overflow:hidden;font-size:13px;color:var(--ink2);line-height:1.6}
    .topic-template-tpd-sc .bd small{display:block;color:var(--ink3);margin-top:6px}
    .topic-template-tpd-sc.is-open .bd{grid-template-rows:1fr;padding-bottom:16px}.topic-template-tpd-sc.is-open .bd>div{margin-top:8px}
    .topic-template-tpd-sc:not(.is-open){padding-bottom:16px}
    .topic-template-tpd-sc.is-locked .hd b{color:var(--ink2)}
    .topic-template-tpd-chars{display:flex;justify-content:space-around}
    .topic-template-tpd-chars>div{text-align:center;width:96px;cursor:pointer}.topic-template-tpd-chars img{width:71px;height:71px;border-radius:50%;object-fit:cover}
    .topic-template-tpd-chars b{display:block;font-size:13px;margin-top:6px}.topic-template-tpd-chars span{font-size:12px;color:var(--ink3)}
    .topic-template-tpd-pay{position:relative;margin-top:20px;border-radius:22px;padding:22px 18px;text-align:center;background:linear-gradient(160deg,#2a2016,#151515 60%);border:.5px solid rgba(255,179,64,.3)}
    .topic-template-tpd-pay b{display:block;font:700 20px var(--sysd)}.topic-template-tpd-pay p{margin:6px 0 12px;font-size:13px;color:var(--ink2)}
    .topic-template-tpd-pay .pz{font:700 28px var(--sysd);margin-bottom:12px}
    .topic-template-tpd-pay .btn{margin-bottom:8px}
    .topic-template-tpd-rp{border-radius:16px;background:var(--elev);padding:14px 16px;margin-top:16px}
    .topic-template-tpd-rp .hd{display:flex;justify-content:space-between;font-size:13px;font-weight:600}.topic-template-tpd-rp .hd span{font-variant-numeric:tabular-nums}
    .topic-template-tpd-rp .msg{font-size:12px;color:var(--ink3);margin:3px 0 14px}
    .topic-template-tpd-rp .trk{position:relative;height:30px;margin:0 22px 8px 6px}
    .topic-template-tpd-rp .rail{position:absolute;left:0;right:0;top:9px;height:4px;border-radius:2px;background:rgba(255,255,255,.12)}
    .topic-template-tpd-rp .fill{position:absolute;left:0;top:9px;height:4px;border-radius:2px;background:#FF8A3D;transform-origin:left}
    .topic-template-tpd-rp .mk{position:absolute;top:4px;width:14px;height:14px;margin-left:-7px;border-radius:50%;background:#2a2a2c;border:2px solid rgba(255,255,255,.3)}
    .topic-template-tpd-rp .mk.lit{background:#FF8A3D;border-color:#FF8A3D}
    .topic-template-tpd-rp .lb{position:absolute;top:20px;font-size:12px;color:var(--ink3);transform:translateX(-50%);white-space:nowrap}
    .topic-template-tpd-rp .chest{position:absolute;right:-22px;top:-2px;font-size:20px}
    .topic-template-tpd-map{position:relative;margin-top:12px;height:190px;border-radius:16px;overflow:hidden;background:#0d1220;cursor:pointer}
    .topic-template-tpd-map>svg{position:absolute;inset:0;width:100%;height:100%}
    .topic-template-tpd-map .open{position:absolute;right:10px;bottom:10px;height:30px;padding:0 12px;border-radius:16px;background:var(--glass);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);border:.5px solid var(--glass-edge);font-size:12px;display:flex;align-items:center;gap:4px}
    .topic-template-tpd-rnote{display:flex;gap:8px;align-items:center;padding:12px 14px;border-radius:16px;background:var(--elev);margin-top:12px;font-size:13px;color:var(--ink2)}
    .topic-template-tpd-rnote b{flex:0 0 auto;font:600 12px var(--sys);color:#111;background:#FF8A3D;padding:3px 7px;border-radius:8px}
    .topic-template-tpd-rnote.free b{background:#5BE584}
    .topic-template-tpd-ct{margin:24px 0 10px;font:600 17px var(--sysd)}
    .topic-template-tpd-walk{font-size:12px;color:var(--ink3);padding:0 0 0 48px;height:46px;display:flex;align-items:center;position:relative;margin:0}
    .topic-template-tpd-gap{height:14px;position:relative}
    .topic-template-tpd-gap:has(+ .topic-template-tpd-walk){height:0}
    .topic-template-tpd-gap::before{content:"";position:absolute;left:25.5px;top:-14px;bottom:-14px;border-left:2px dashed rgba(255,138,61,.55)}
    .topic-template-tpd-walk::before{content:"";position:absolute;left:25.5px;top:-14px;bottom:-14px;border-left:2px dashed rgba(255,138,61,.55);z-index:0}
    .topic-template-tpd-walk span{position:relative;z-index:2;padding:3px 10px;border-radius:8px;background:rgba(255,138,61,.12);color:#FFB27A}
    .topic-template-tpd-node,.topic-template-tpd-walk+.topic-template-tpd-node{position:relative;z-index:1}
    .topic-template-tpd-node .xh{position:relative;z-index:3;box-shadow:0 0 0 4px var(--elev)}
    .topic-template-tpd-node{display:flex;align-items:center;gap:12px;padding:12px;border-radius:16px;background:var(--elev);cursor:pointer;transition:transform .2s var(--spring)}
    .topic-template-tpd-node:active{transform:scale(.98)}
    .topic-template-tpd-node .xh{flex:0 0 27px;height:27px;border-radius:50%;background:#FF8A3D;color:#111;font:800 13px var(--sysd);display:grid;place-items:center}
    .topic-template-tpd-node img{width:62px;height:62px;border-radius:8px;object-fit:cover;flex:0 0 auto}
    .topic-template-tpd-node .tx{flex:1;min-width:0}.topic-template-tpd-node b{display:block;font:600 15px var(--sysd)}
    .topic-template-tpd-node .a{font-size:12px;color:var(--ink3);margin-top:3px}.topic-template-tpd-node .g{font-size:12px;color:#FFB340;margin-top:3px}
    .topic-template-tpd-missing{height:640px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:16px}
    .topic-template-tpd-missing .ic{color:var(--ink2)}
    .topic-template-tpd-missing b{font:600 17px var(--sysd)}
    .topic-template-tpd-skel{margin-top:-106px}
    .topic-template-tpd-nav-solid::before{background:var(--bg)!important}
    /* sheets */
    .topic-template-tpd-sh{padding:0 16px}
    .topic-template-tpd-sh .sub{text-align:center;color:var(--ink2);font-size:13px;margin:-8px 0 14px}
    .topic-template-tpd-hticket{position:relative;height:150px;border-radius:16px;overflow:hidden;display:flex;background:#fff;color:#000;margin-bottom:14px}
    .topic-template-tpd-hticket .im{width:120px;background:center/cover}
    .topic-template-tpd-hticket .pf{width:0;border-left:2px dashed rgba(0,0,0,.25)}
    .topic-template-tpd-hticket .in{flex:1;padding:14px;display:flex;flex-direction:column;gap:2px}
    .topic-template-tpd-hticket small{font-size:12px;color:#666;letter-spacing:1px}.topic-template-tpd-hticket b{font:700 17px var(--sysd)}
    .topic-template-tpd-hticket .p{font:700 24px var(--sysd);margin-top:auto}.topic-template-tpd-hticket .u{font-size:12px;color:#555}
    .topic-template-tpd-hticket .holo{position:absolute;inset:0;background:linear-gradient(115deg,transparent 30%,rgba(255,255,255,.55) 45%,transparent 60%);animation:topic-template-tpd-holo 3.6s ease-in-out infinite;pointer-events:none}
    @keyframes topic-template-tpd-holo{from{transform:translateX(-100%)}to{transform:translateX(100%)}}
    .topic-template-tpd-bseg{display:flex;gap:8px;margin-bottom:12px}
    .topic-template-tpd-bseg button{flex:1;display:flex;flex-direction:column;align-items:center;gap:2px;padding:10px 4px;border-radius:12px;border:1px solid rgba(255,255,255,.12);background:rgba(255,255,255,.06);cursor:pointer;transition:transform .2s var(--spring),background .2s}
    .topic-template-tpd-bseg button:active{transform:scale(.96)}
    .topic-template-tpd-bseg button.on{background:#fff;color:#000;border-color:#fff}
    .topic-template-tpd-bseg b{font-size:13px}.topic-template-tpd-bseg span{font-size:12px;opacity:.7}
    .topic-template-tpd-chips{display:flex;gap:6px;flex-wrap:wrap;margin-bottom:10px}
    .topic-template-tpd-chips span{font-size:12px;color:var(--ink2);background:rgba(255,255,255,.08);padding:4px 9px;border-radius:8px}
    .topic-template-tpd-kvrow{display:flex;justify-content:space-between;align-items:center;padding:12px 0;border-top:.5px solid var(--line);font-size:15px}
    .topic-template-tpd-total{display:flex;align-items:baseline;gap:8px;justify-content:flex-end;margin:6px 0 14px}
    .topic-template-tpd-total b{font:700 24px var(--sysd);font-variant-numeric:tabular-nums}.topic-template-tpd-total span{font-size:13px;color:var(--ink3)}
    .topic-template-tpd-snote{font-size:12px;color:var(--ink3);line-height:1.5}
    .topic-template-tpd-days{display:flex;gap:8px;overflow-x:auto;scrollbar-width:none;margin:0 -16px 6px;padding:0 16px}
    .topic-template-tpd-days button{flex:0 0 72px;padding:10px 0;border-radius:12px;border:1px solid rgba(255,255,255,.12);background:rgba(255,255,255,.06);display:flex;flex-direction:column;align-items:center;gap:2px;cursor:pointer}
    .topic-template-tpd-days button.on{background:#fff;color:#000}
    .topic-template-tpd-days b{font:600 15px var(--sysd)}.topic-template-tpd-days span{font-size:12px;opacity:.7}
    .topic-template-tpd-sph{font-size:13px;color:var(--ink3);margin:14px 4px 8px}
    .topic-template-tpd-tk{display:flex;align-items:center;gap:10px;padding:14px;border-radius:16px;background:rgba(255,255,255,.06);border:1.5px solid transparent;margin-bottom:8px;cursor:pointer}
    .topic-template-tpd-tk.on{border-color:#fff}.topic-template-tpd-tk.off{opacity:.45;cursor:default}
    .topic-template-tpd-tk .mn{flex:1}.topic-template-tpd-tk b{display:block;font-size:15px}.topic-template-tpd-tk span{font-size:12px;color:var(--ink3)}
    .topic-template-tpd-tk .pr{text-align:right;font:600 15px var(--sysd)}.topic-template-tpd-tk .pr small{display:block;font:400 12px var(--sys);color:var(--red)}
    .topic-template-tpd-foot{position:sticky;bottom:-26px;background:var(--glass-strong);padding:12px 0 6px;margin-top:8px}
    .topic-template-tpd-foot .row{justify-content:space-between;margin-bottom:10px}
    .topic-template-tpd-ck .hero{position:relative;height:150px;border-radius:22px;overflow:hidden;background:center/cover;margin-bottom:12px}
    .topic-template-tpd-ck .hero::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0) 30%,rgba(0,0,0,.8))}
    .topic-template-tpd-ck .hero div{position:absolute;left:14px;right:14px;bottom:12px;z-index:1}.topic-template-tpd-ck .hero b{font:700 20px var(--sysd);display:block}
    .topic-template-tpd-ck .pills{display:flex;gap:6px;margin-top:6px}.topic-template-tpd-ck .pills span{font-size:12px;padding:2px 8px;border-radius:8px;background:rgba(255,255,255,.18)}
    .topic-template-tpd-ck .ckopt{display:flex;align-items:center;gap:10px;padding:14px;border-radius:16px;background:rgba(255,255,255,.08);border:1.5px solid #fff;cursor:pointer}
    .topic-template-tpd-ck .ckopt .dot{width:10px;height:10px;border-radius:50%;background:#30D158}
    .topic-template-tpd-ck .ckopt b{flex:1;font-size:15px}.topic-template-tpd-ck .ckopt .m{font-size:12px;color:var(--ink3)}
    .topic-template-tpd-ck h5{margin:18px 4px 8px;font:600 13px var(--sys);color:var(--ink3)}
    .topic-template-tpd-ck .grp{border-radius:16px;background:rgba(255,255,255,.07);padding:0 14px}
    .topic-template-tpd-ck .fld{display:flex;align-items:center;gap:10px;min-height:48px;border-top:.5px solid var(--line);cursor:pointer}
    .topic-template-tpd-ck .fld:first-child{border-top:0}
    .topic-template-tpd-ck .fld span{width:64px;color:var(--ink2);font-size:13px}
    .topic-template-tpd-ck .fld input{flex:1;background:none;border:0;color:var(--ink);font:15px var(--sys);outline:none;min-width:0}
    .topic-template-tpd-ck .fld em{flex:1;font-style:normal;color:var(--link);font-size:15px}
    .topic-template-tpd-ck .fld em.ok{color:var(--ink)}
    .topic-template-tpd-ck .tot{display:flex;justify-content:space-between;align-items:baseline;padding:12px 0;border-top:.5px solid var(--line)}
    .topic-template-tpd-ck .tot b{font:700 20px var(--sysd)}
    .topic-template-tpd-ck .minus{color:#5BE584}
    .topic-template-tpd-ck .trust{display:flex;justify-content:space-around;margin-top:10px;font-size:12px;color:var(--ink3)}
    .topic-template-tpd-ck .trust div{display:flex;flex-direction:column;align-items:center;gap:4px}
    .topic-template-tpd-ck .pbtn{height:32px;padding:0 14px;border-radius:16px;border:0;background:#fff;color:#000;font:600 13px var(--sys);cursor:pointer}
    .topic-template-tpd-ck .err{font-size:12px;color:#FF6961;margin:6px 4px 0}
    .topic-template-tpd-consent{display:flex;gap:10px;align-items:flex-start;margin:16px 4px 10px;font-size:13px;color:var(--ink2);cursor:pointer}
    .topic-template-tpd-consent i{flex:0 0 20px;height:20px;border-radius:50%;border:1.5px solid rgba(255,255,255,.4);display:grid;place-items:center;transition:background .2s}
    .topic-template-tpd-consent.on i{background:#30D158;border-color:#30D158}
    .topic-template-tpd-consent.alert i{border-color:#FF453A}
    .topic-template-tpd-payrow{display:flex;align-items:center;gap:12px}
    .topic-template-tpd-payrow .sum b{display:block;font:700 20px var(--sysd)}.topic-template-tpd-payrow .sum span{font-size:12px;color:var(--ink3)}
    .topic-template-tpd-payrow .btn{flex:1}
    .topic-template-tpd-stars{display:flex;justify-content:center;gap:10px;margin:6px 0 16px}
    .topic-template-tpd-stars button{background:none;border:0;color:rgba(255,255,255,.25);cursor:pointer;padding:2px;transition:transform .2s var(--spring)}
    .topic-template-tpd-stars button.on{color:#FFD60A}.topic-template-tpd-stars button:active{transform:scale(.85)}
    .topic-template-tpd-pics{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin:12px 0}
    .topic-template-tpd-pics>div{position:relative;aspect-ratio:1;border-radius:12px;background:center/cover rgba(255,255,255,.08);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;font-size:12px;color:var(--ink2);cursor:pointer}
    .topic-template-tpd-pics .del{position:absolute;top:4px;right:4px;width:24px;height:24px;border-radius:12px;border:0;background:rgba(0,0,0,.6);color:#fff;display:grid;place-items:center;cursor:pointer}
    .topic-template-tpd-prep{display:flex;align-items:center;gap:10px;padding:14px 4px;border-top:.5px solid var(--line);font-size:15px;cursor:pointer}
    .topic-template-tpd-prep i{flex:0 0 22px;height:22px;border-radius:50%;border:1.5px solid rgba(255,255,255,.4);display:grid;place-items:center}
    .topic-template-tpd-prep.on i{background:#30D158;border-color:#30D158}
    .topic-template-tpd-sh .stepper,.topic-template-pr-stp .stepper{align-items:center}.topic-template-tpd-sh .stepper .num,.topic-template-pr-stp .stepper .num{min-width:30px;text-align:center;font:600 15px var(--sys)}
    .topic-template-tpd-big{width:100%;border-radius:16px;display:block}
    @media (prefers-reduced-motion: reduce){.topic-template-tpd-cover .kb,.topic-template-tpd-hticket .holo{animation:none}.topic-template-tpd-fan div,.topic-template-tpd-chap .x,.topic-template-tpd-sc .bd{transition:none}}

    /* ---------- tickets (票夹) ---------- */
    .topic-template-tk{position:relative;margin:4px 16px 40px;overflow:hidden;border-radius:22px 22px 0 0}
    .topic-template-tk .t{position:absolute;left:0;right:0;height:468px;border-radius:22px;overflow:hidden;background:#1c1c1e;transition:transform .55s var(--spring);box-shadow:0 -6px 20px rgba(0,0,0,.45)}
    .topic-template-tk .hd{position:relative;height:50px;overflow:hidden;cursor:pointer;transition:height .5s var(--spring)}
    .topic-template-tk .t.on .hd{height:196px}
    .topic-template-tk .hd .im{position:absolute;inset:0;background:center/cover}
    .topic-template-tk .hd::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.15),rgba(0,0,0,.7))}
    .topic-template-tk .no{position:absolute;top:10px;left:14px;z-index:1;font:600 12px var(--mono);color:var(--ink2);opacity:0;transition:opacity .3s}
    .topic-template-tk .n{position:absolute;left:14px;bottom:11px;z-index:1;font:700 20px var(--sysd);transition:font-size .4s var(--spring)}
    .topic-template-tk .t.on .n{font-size:28px;bottom:16px}.topic-template-tk .t.on .no{opacity:1}
    .topic-template-tk .c{position:absolute;right:14px;bottom:14px;z-index:1;font-size:12px;color:var(--ink2);font-weight:600}
    .topic-template-tk .bd{padding:14px 16px}
    .topic-template-tk .d{font-size:15px;color:var(--ink2)}
    .topic-template-tk .m{display:flex;gap:30px;margin:14px 6px 0}
    .topic-template-tk .m b{display:block;font:700 20px var(--sysd);text-align:center}.topic-template-tk .m span{font-size:12px;color:var(--ink3);display:block;text-align:center}
    .topic-template-tk .perf{position:relative;margin:22px -16px 18px;border-top:1.5px dashed rgba(255,255,255,.18)}
    .topic-template-tk .perf::before,.topic-template-tk .perf::after{content:"";position:absolute;top:-11px;width:20px;height:20px;border-radius:50%;background:var(--bg)}
    .topic-template-tk .perf::before{left:-10px}.topic-template-tk .perf::after{right:-10px}
    .topic-template-tk .stub{display:flex;align-items:center;justify-content:space-between}
    .topic-template-tk .live{display:block;font-size:12px;color:#5BE584;font-weight:600}.topic-template-tk .route{font-size:12px;color:var(--ink3)}
    .topic-template-tk .go{height:46px;padding:0 28px;border-radius:22px;border:0;background:#F2F0EA;color:#000;font:700 15px var(--sys);cursor:pointer;transition:transform .2s var(--spring)}
    .topic-template-tk .go:active{transform:scale(.96)}
    .topic-template-tk-state{height:520px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:14px;color:var(--ink2);font-size:15px}
    @media (prefers-reduced-motion: reduce){.topic-template-tk .t,.topic-template-tk .hd{transition:none}}

    /* ---------- pricing ---------- */
    .topic-template-pr-card{margin:0 16px 12px;padding:16px;border-radius:22px;background:var(--elev)}
    .topic-template-pr-card .tt{font:600 15px var(--sysd);margin-bottom:12px}
    .topic-template-pr-fields{display:grid;grid-template-columns:1fr 1fr;gap:10px;margin-bottom:12px}
    .topic-template-pr-fields label{display:block;font-size:12px;color:var(--ink2);margin:0 2px 6px}
    .topic-template-pr-fields i{color:var(--red);font-style:normal}
    .topic-template-pr-fields input{width:100%;height:44px;border-radius:12px;border:0;background:var(--raised);color:var(--ink);font:17px var(--sys);padding:0 12px;outline:none}
    .topic-template-pr-fields .er input{box-shadow:inset 0 0 0 1.5px var(--red)}
    .topic-template-pr-err{font-size:12px;color:#FF6961;margin:6px 2px 0}
    .topic-template-pr-floor{display:flex;justify-content:space-between;align-items:baseline}
    .topic-template-pr-floor span{font-size:13px;color:var(--ink3);letter-spacing:1px}
    .topic-template-pr-floor b{font:700 28px var(--sysd);font-variant-numeric:tabular-nums}
    .topic-template-pr-prow{display:flex;justify-content:space-between;align-items:center;margin-bottom:12px}
    .topic-template-pr-final{font:700 28px var(--sysd);font-variant-numeric:tabular-nums}
    .topic-template-pr-range{width:100%;accent-color:#fff;margin:4px 0}
    .topic-template-pr-rl{display:flex;justify-content:space-between;font-size:12px;color:var(--ink3)}
    .topic-template-pr-fee{margin-top:12px;padding-top:10px;border-top:.5px solid var(--line)}
    .topic-template-pr-fee div{display:flex;justify-content:space-between;font-size:13px;color:var(--ink2);padding:4px 0}
    .topic-template-pr-fee div.net{color:var(--ink);font-weight:600}
    .topic-template-pr-ref{margin-top:10px;padding:10px 12px;border-radius:12px;background:rgba(10,132,255,.12);color:#64A8FF;font-size:12px;display:flex;justify-content:space-between;gap:8px}
    .topic-template-pr-pend{padding:8px 0;border-top:.5px solid var(--line)}.topic-template-pr-pend:first-of-type{border-top:0}
    .topic-template-pr-pend div{display:flex;justify-content:space-between;font-size:13px}.topic-template-pr-pend span{font-size:12px;color:#FFB340}
    .topic-template-pr-lu{display:flex;align-items:center;gap:10px;padding:12px 0;border-top:.5px solid var(--line);cursor:pointer}
    .topic-template-pr-lu:first-of-type{border-top:0}
    .topic-template-pr-lu .tx{flex:1;min-width:0}.topic-template-pr-lu b{display:block;font-size:15px;font-weight:500}.topic-template-pr-lu span{font-size:12px;color:var(--ink3)}
    .topic-template-pr-acts{padding:8px 16px 40px}
    .topic-template-pr-note{text-align:center;font-size:13px;color:var(--ink3);margin-bottom:10px}
    .topic-template-pr-note.ok{color:#5BE584}
    .topic-template-pr-seg{margin:0 16px 14px}
    .topic-template-pr-seg .seg{margin:0}
    .topic-template-pr-stp{display:flex;align-items:center;gap:10px}
    .topic-template-pr-name{display:flex;justify-content:space-between;align-items:center;margin-bottom:10px}
    .topic-template-pr-name b{font:700 20px var(--sysd)}
    .topic-template-pr-view{display:flex;align-items:center;gap:2px;color:var(--ink2);font-size:13px;background:none;border:0;cursor:pointer}
    .topic-template-pr-kv{display:flex;justify-content:space-between;gap:16px;padding:11px 0;border-top:.5px solid var(--line);font-size:13px}
    .topic-template-pr-kv span:first-child{color:var(--ink3);flex:0 0 auto}.topic-template-pr-kv span:last-child{text-align:right}
    .topic-template-pr-kv.link{cursor:pointer}.topic-template-pr-kv.link span:last-child{color:var(--link)}
    .topic-template-pr-desc{font-size:13px;color:var(--ink2);line-height:1.6;margin-bottom:6px}
    .topic-template-pr-bar{display:flex;height:30px;border-radius:8px;overflow:hidden;margin:10px 0 8px}
    .topic-template-pr-bar div{display:grid;place-items:center;font-size:12px;font-weight:600;color:#000;transition:flex .4s var(--spring)}
    .topic-template-pr-legend{display:flex;flex-direction:column;gap:6px;font-size:13px}
    .topic-template-pr-legend div{display:flex;align-items:center;gap:8px}.topic-template-pr-legend i{width:10px;height:10px;border-radius:3px}.topic-template-pr-legend span{margin-left:auto;color:var(--ink2);font-variant-numeric:tabular-nums}

    /* ---------- merchant info ---------- */
    .topic-template-mi-hero{position:relative;height:300px;margin-top:-106px;background:center/cover}
    .topic-template-mi-hero::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.3),rgba(0,0,0,0) 40%,#000)}
    .topic-template-mi-status{position:absolute;left:16px;bottom:16px;z-index:1;display:inline-flex;align-items:center;gap:6px;height:28px;padding:0 12px;border-radius:12px;background:var(--glass);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);border:.5px solid var(--glass-edge);font-size:13px;font-weight:600}
    .topic-template-mi-status i{width:8px;height:8px;border-radius:50%;background:#FF9F0A}
    .topic-template-mi-status.ok i{background:#30D158}.topic-template-mi-status.bad i{background:#FF453A}.topic-template-mi-status.mute i{background:#8E8E93}
    .topic-template-mi-head{display:flex;gap:12px;padding:6px 16px 4px;align-items:flex-start}
    .topic-template-mi-head img{width:52px;height:52px;object-fit:contain;flex:0 0 auto}
    .topic-template-mi-head b{display:block;font:700 20px var(--sysd)}
    .topic-template-mi-meta{display:flex;gap:6px;flex-wrap:wrap;margin-top:6px}
    .topic-template-mi-meta span{font-size:12px;color:var(--ink2);background:rgba(255,255,255,.08);padding:3px 9px;border-radius:8px}
    .topic-template-mi-meta span.k{color:#FFB340;background:rgba(255,159,10,.14)}
    .topic-template-mi-qa{display:grid;grid-template-columns:repeat(4,1fr);gap:8px;padding:14px 16px 0}
    .topic-template-mi-qa button{display:flex;flex-direction:column;align-items:center;gap:6px;background:none;border:0;cursor:pointer;font-size:12px;color:var(--ink2)}
    .topic-template-mi-qa button span{width:52px;height:52px;border-radius:16px;background:var(--elev);display:grid;place-items:center;color:var(--ink);transition:transform .2s var(--spring)}
    .topic-template-mi-qa button:active span{transform:scale(.92)}
    .topic-template-mi-sec{margin:22px 16px 0}
    .topic-template-mi-sec .h{display:flex;justify-content:space-between;align-items:center;font:600 17px var(--sysd);margin-bottom:10px}
    .topic-template-mi-sec .h button{font:400 13px var(--sys)}
    .topic-template-mi-box{border-radius:16px;background:var(--elev);padding:14px 16px}
    .topic-template-mi-box .mn{font-size:15px;font-weight:600}
    .topic-template-mi-box .mt{font-size:12px;color:var(--ink3);margin-top:4px;line-height:1.5}
    .topic-template-mi-acts{display:flex;gap:8px;margin-top:12px;flex-wrap:wrap}
    .topic-template-mi-reject{margin:16px 16px 0;padding:14px;border-radius:16px;background:rgba(255,69,58,.12)}
    .topic-template-mi-reject b{display:block;color:#FF6961;font-size:13px}.topic-template-mi-reject p{margin:4px 0 0;font-size:13px;color:var(--ink2)}
    .topic-template-mi-metrics{display:flex;border-radius:16px;background:var(--elev);padding:14px 0}
    .topic-template-mi-metrics div{flex:1;text-align:center}.topic-template-mi-metrics div+div{border-left:.5px solid var(--line)}
    .topic-template-mi-metrics b{display:block;font:700 24px var(--sysd)}.topic-template-mi-metrics span{font-size:12px;color:var(--ink3)}
    .topic-template-mi-assigned{border-radius:16px;background:var(--elev);overflow:hidden;cursor:pointer}
    .topic-template-mi-assigned .cv{height:120px;background:center/cover;position:relative}
    .topic-template-mi-assigned .cv::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0),rgba(0,0,0,.55))}
    .topic-template-mi-assigned .bd{padding:12px 16px}
    .topic-template-mi-assigned small{font-size:12px;color:var(--ink3);letter-spacing:1px}
    .topic-template-mi-assigned b{display:block;font:600 17px var(--sysd);margin-top:2px}
    .topic-template-mi-assigned .nd{font-size:13px;color:var(--ink2);margin-top:2px}
    .topic-template-mi-assigned .tl{display:flex;justify-content:space-between;margin-top:10px;padding-top:10px;border-top:.5px solid var(--line);font-size:13px;color:var(--ink3)}
    .topic-template-mi-assigned .tl span:last-child{color:var(--ink);font-weight:600}
    .topic-template-mi-tpl{display:flex;gap:12px;padding:10px 0;border-top:.5px solid var(--line);cursor:pointer;align-items:center}
    .topic-template-mi-tpl:first-child{border-top:0}
    .topic-template-mi-tpl img{width:88px;height:60px;border-radius:8px;object-fit:cover}
    .topic-template-mi-tpl b{display:block;font-size:15px}.topic-template-mi-tpl span{font-size:12px;color:var(--ink3);margin-right:8px}
    .topic-template-mi-guide h6{margin:18px 0 6px;font:600 15px var(--sysd)}
    .topic-template-mi-guide .gm{display:flex;gap:12px;font-size:12px;color:var(--ink3);margin-bottom:8px}
    .topic-template-mi-guide p{font-size:13px;color:var(--ink2);line-height:1.7;margin:0 0 8px}
    .topic-template-mi-guide .dv{display:flex;align-items:center;gap:8px;font-size:12px;color:var(--ink3);margin:12px 0 8px}
    .topic-template-mi-guide .dv::before,.topic-template-mi-guide .dv::after{content:"";flex:1;border-top:.5px solid var(--line)}
    .topic-template-mi-guide img{width:100%;height:150px;object-fit:cover;border-radius:12px;cursor:pointer}
    .topic-template-mi-steps{display:flex;flex-direction:column}
    .topic-template-mi-steps div{display:flex;gap:12px;align-items:flex-start;padding-bottom:16px;position:relative}
    .topic-template-mi-steps i{flex:0 0 12px;height:12px;border-radius:50%;margin-top:4px;background:#3a3a3c}
    .topic-template-mi-steps .done i{background:#30D158}.topic-template-mi-steps .now i{background:#FF9F0A;box-shadow:0 0 0 4px rgba(255,159,10,.25)}.topic-template-mi-steps .bad i{background:#FF453A}
    .topic-template-mi-steps div:not(:last-child)::after{content:"";position:absolute;left:5.5px;top:18px;bottom:0;border-left:1px solid var(--line)}
    .topic-template-mi-steps b{font-size:15px;font-weight:500;flex:1}.topic-template-mi-steps span{font-size:12px;color:var(--ink3)}
    .topic-template-mi-opt{padding:14px;border-radius:16px;background:rgba(255,255,255,.06);border:1.5px solid transparent;margin-bottom:8px;cursor:pointer}
    .topic-template-mi-opt.on{border-color:#fff}
    .topic-template-mi-opt b{display:block;font-size:15px}.topic-template-mi-opt span{display:block;font-size:12px;color:var(--ink3);margin-top:3px}
    .topic-template-mi-qr{width:200px;height:200px;margin:6px auto 10px;border-radius:16px;background:#fff;display:grid;place-items:center;color:#000}

    /* ---------- merchant apply ---------- */
    .topic-template-ma-target{margin:4px 16px 12px;padding:14px 16px;border-radius:16px;background:linear-gradient(135deg,rgba(255,159,10,.16),rgba(255,159,10,.04));border:.5px solid rgba(255,159,10,.3)}
    .topic-template-ma-target small{font-size:12px;color:#FFB340;letter-spacing:1px}.topic-template-ma-target b{display:block;font:700 20px var(--sysd);margin-top:2px}.topic-template-ma-target span{font-size:13px;color:var(--ink2)}
    .topic-template-ma-shop{display:flex;gap:12px;margin:0 16px 12px;padding:12px;border-radius:16px;background:var(--elev);align-items:center;cursor:pointer}
    .topic-template-ma-shop img{width:64px;height:64px;border-radius:12px;object-fit:cover}
    .topic-template-ma-shop .tm{font-size:12px;color:var(--ink3)}.topic-template-ma-shop b{display:block;font-size:15px}.topic-template-ma-shop .ad{font-size:12px;color:var(--link)}
    .topic-template-ma-gt{margin:18px 32px 6px;font-size:13px;color:var(--ink3)}
    .topic-template-ma-card{margin:0 16px 12px;border-radius:16px;background:var(--elev);padding:4px 16px}
    .topic-template-ma-row{padding:12px 0;border-top:.5px solid var(--line);cursor:pointer}
    .topic-template-ma-row:first-child{border-top:0}
    .topic-template-ma-row .k{font-size:13px;color:var(--ink2);margin-bottom:6px}.topic-template-ma-row .k i{color:var(--red);font-style:normal;margin-left:2px}.topic-template-ma-row .k em{font-style:normal;color:var(--ink3);margin-left:6px;font-size:12px}
    .topic-template-ma-row .v{display:flex;justify-content:space-between;align-items:center;font-size:15px;min-height:24px}
    .topic-template-ma-row .v.ph{color:var(--ph)}
    .topic-template-ma-row input,.topic-template-ma-row textarea{width:100%;background:none;border:0;color:var(--ink);font:15px var(--sys);outline:none;resize:none}
    .topic-template-ma-row textarea{min-height:96px;line-height:1.5}
    .topic-template-ma-row .cnt{text-align:right;font-size:12px;color:var(--ink3)}
    .topic-template-ma-row .er{font-size:12px;color:#FF6961;margin-top:6px}
    .topic-template-ma-row.err .v,.topic-template-ma-row.err textarea{color:#FF6961}
    .topic-template-ma-up{display:flex;flex-direction:column;align-items:center;gap:4px;padding:20px 0;border-radius:12px;border:1px dashed rgba(255,255,255,.25);font-size:13px;cursor:pointer}
    .topic-template-ma-up small{font-size:12px;color:var(--ink3)}
    .topic-template-ma-grid{display:grid;grid-template-columns:repeat(3,1fr);gap:8px}
    .topic-template-ma-grid>div{position:relative;aspect-ratio:5/3;border-radius:8px;background:center/cover rgba(255,255,255,.06);display:flex;flex-direction:column;align-items:center;justify-content:center;font-size:12px;color:var(--ink2);cursor:pointer}
    .topic-template-ma-grid .del{position:absolute;top:3px;right:3px;width:22px;height:22px;border-radius:12px;border:0;background:rgba(0,0,0,.6);color:#fff;display:grid;place-items:center;cursor:pointer}
    .topic-template-ma-succ{display:flex;flex-direction:column;align-items:center;text-align:center;padding:60px 24px 20px;gap:10px}
    .topic-template-ma-succ .ic{width:76px;height:76px;border-radius:50%;background:rgba(48,209,88,.16);color:#30D158;display:grid;place-items:center;animation:topic-template-in .5s var(--spring)}
    .topic-template-ma-succ b{font:700 24px var(--sysd)}.topic-template-ma-succ p{margin:0;color:var(--ink2);font-size:15px}
    .topic-template-ma-succ .cd{margin-top:16px;width:100%;padding:16px;border-radius:16px;background:var(--elev);text-align:left}
    .topic-template-ma-succ .cd b{font-size:17px}.topic-template-ma-succ .cd div{display:flex;gap:10px;font-size:13px;color:var(--ink3);margin-top:4px}
    .topic-template-ma-cal{display:grid;grid-template-columns:repeat(7,1fr);gap:4px;text-align:center}
    .topic-template-ma-cal span{font-size:12px;color:var(--ink3);padding:4px 0}
    .topic-template-ma-cal button{height:40px;border:0;background:none;border-radius:22px;font:500 15px var(--sys);cursor:pointer;color:var(--ink)}
    .topic-template-ma-cal button.dis{color:var(--ink3);opacity:.35;pointer-events:none}
    .topic-template-ma-cal button.in{background:rgba(255,255,255,.12);border-radius:8px}
    .topic-template-ma-cal button.ed{background:#fff;color:#000}
    .topic-template-ma-calhd{display:flex;justify-content:space-between;align-items:center;margin:0 4px 10px;font-weight:600}
  `);

  /* ======================================================================
     shared bits
     ====================================================================== */
  const stars = (n, size) => Array.from({ length: n }, () => I('star', size || 12)).join('');
  const topicOf = (params) => D.findTopic(params && params.id);
  const priceText = (T) => (T.price ? '¥' + T.price : '免费');

  function heroCta(state, T) {
    if (state === 'applied') return { text: '去票夹', on: { push: 'ticket-wallet' } };
    if (state === 'sold-out') return { text: '已售罄', off: true, on: { toast: '本期已售罄，收藏后加场会通知你' } };
    if (state === 'ended') return { text: '已截止', off: true, on: { toast: '主题已截止' } };
    if (state === 'signed-out') return { text: (T.price ? priceText(T) + ' ' : '') + '立即购买', on: { push: 'login' } };
    if (state === 'offline') return { text: (T.price ? priceText(T) + ' ' : '') + '立即购买', on: { toast: '网络未连接，请稍后再试' } };
    if (!T.price) return { text: '立即报名', on: { sheet: 'session' } };
    return { text: priceText(T) + ' 立即购买', on: { sheet: 'buy' } };
  }

  /* ======================================================================
     topic-detail · /pages/topic/index/index
     ====================================================================== */
  /* 开局前准备 row (12-19 v4 · mini-program topic/index _loadPrep / _buildPrep). Bought topics only; the row text carries the state:
     loading 正在加载… · error 开局前准备加载失败 · 轻点重试 · closed 开局前准备 · 夜间 20:00–06:00 开放 · left 还有 n 项未勾选 · done 已全部勾选.
     Signed-out: the mini-program draws no row (setup needs login); the prototype shows a login row so the state can be reviewed. */
  const PREP_STATES = ['prep-done', 'prep-night', 'prep-loading', 'prep-error', 'prep-refused'];
  function prepInfo() {
    const m = S.prepMode;
    if (m === 'prep-loading') return { icon: 'clock', text: L('正在加载…', 'Loading…'), on: { toast: L('正在加载…', 'Loading…') }, busy: true };
    if (m === 'prep-error') return { icon: 'warn', text: L('开局前准备加载失败 · 轻点重试', 'Couldn’t load pre-round prep · tap to retry'), on: { busy: '', 'busy-then': { state: 'applied' } }, err: true };
    if (m === 'prep-night') return { icon: 'clock', text: L('开局前准备 · 夜间 20:00–06:00 开放', 'Pre-round prep · opens at night 20:00–06:00'), on: { sheet: 'prep' } };
    const left = S.prep.filter((x) => !x).length;
    return left ? { icon: 'info', text: L(`开局前准备 · 还有 ${left} 项未勾选`, `Pre-round prep · ${left} item${left > 1 ? 's' : ''} not ticked`), on: { sheet: 'prep' } }
      : { icon: 'check', text: L('开局前准备 · 已全部勾选', 'Pre-round prep · all ticked'), on: { sheet: 'prep' }, ok: true };
  }
  function prepRow(state) {
    if (state === 'signed-out') return `<div class="topic-template-tpd-row" role="button"${at({ push: 'login' })}>${I('clock', 20)}<span>${L('开局前准备 · 登录并购买后可查看', 'Pre-round prep · sign in and buy to see it')}</span>${I('chev', 14).replace('<svg', '<svg class="chev"')}</div>`;
    if (state !== 'applied') return '';
    const p = prepInfo();
    return `<div class="topic-template-tpd-row${p.err ? ' tp-prep-err' : ''}${p.ok ? ' tp-prep-ok' : ''}" role="button" aria-label="${esc(p.text)}" data-tp-preprow${at(p.on)}>${p.busy ? '<span class="spinner" style="width:20px;height:20px"></span>' : I(p.icon, 20)}<span data-tp-preptx>${esc(p.text)}</span>${I('chev', 14).replace('<svg', '<svg class="chev"')}</div>`;
  }

  function tdDetailPane(state, T) {
    const applied = state === 'applied';
    const soldOut = state === 'sold-out';
    const ended = state === 'ended';
    const blocked = soldOut || ended;
    const chapters = D.chapters.map((c, i) => `<div class="topic-template-tpd-chap" data-ttact="tp-chap" role="button" aria-expanded="false"><img src="${TD.chapterImgs[i]}" alt=""><div style="flex:1;min-width:0"><b>${esc(c.title)}</b><div class="m">${c.nodes.length} 个节点 · ${c.nodes.length} 个玩法 · 约 ${c.nodes.reduce((a, n) => a + n.mins, 0)} 分钟</div><div class="x"><div>${esc(c.story)}</div></div></div></div>`).join('');
    const merchants = `<div class="topic-template-tpd-h">参与商家 · ${TD.merchants.length} 家</div><div class="topic-template-tpd-mc">${TD.merchants.map((m) => `<div class="topic-template-tpd-mcard" style="background-image:url(${m.img})"${at({ push: 'topic-merchant-info', params: { id: T.id, merchant: m.id } })}>${m.gift ? `<span class="gift">到店礼 · ${esc(m.gift)}</span>` : ''}<div class="in"><b>${esc(m.name)}</b><span class="perk">${esc(m.perk)}</span><span class="d">${esc(m.desc)}</span><div class="row2"><span>${esc(m.place)}</span><button class="go"${at({ push: 'topic-merchant-info', params: { id: T.id, merchant: m.id } })}>${applied ? '去核销' : '去看看'}</button></div></div></div>`).join('')}</div>`;
    const prep = prepRow(state);
    const sessions = `<div class="topic-template-tpd-h" style="margin-top:28px">场次</div><div class="topic-template-tpd-snote" style="margin:-6px 0 10px">本期可售 ${blocked ? 0 : 40} 张</div>${TD.sessions.map((s) => { const left = blocked ? 0 : s.remaining; return `<div class="topic-template-tpd-sess"${at(blocked ? { toast: ended ? '主题已截止' : '该场次已售罄' } : applied ? { push: 'ticket-wallet' } : state === 'signed-out' ? { push: 'login' } : { sheet: 'session' })}><div class="mn"><b>${esc(s.name)}</b><div class="t">${esc(s.time)}</div><div class="mt">集合点 · ${esc(s.meet)}</div><div class="mt">退改 · ${esc(s.refund)}</div></div><div class="sd"><div class="pr">${yuan(s.price)}</div><div class="lf${left ? '' : ' no'}">${left ? '余 ' + left + ' 席' : (ended ? '已截止' : '已售罄')}</div></div></div>`; }).join('')}<div class="topic-template-tpd-note">场次内自由顺序，不带队</div>`;
    const lineup = `<div class="topic-template-tpd-h">参与品牌</div><div class="topic-template-tpd-lineup">${TD.lineup.map((l) => `<div class="topic-template-tpd-lu" role="button" aria-label="查看${l.role}：${esc(l.name)}"${at(l.kind === 'club' ? { push: 'club-detail', params: { id: l.id } } : { push: 'topic-merchant-info', params: { id: T.id, merchant: l.id } })}><img src="${l.avatar}" alt=""><b>${esc(l.name)}</b><span>${l.role}</span></div>`).join('')}</div>`;
    const faces = ['assets/avatar.jpg', C('game-gather'), C('game-team-energy')];
    // 12-19 v4 (owner's 10-27 prototype + mini-program topic-teams): 已组 N 支队伍 / 还差 N 人; per team 开始时间 · 集合点, n/m, 还差 n 人 (hidden when full).
    // Bought: each team row → 队伍详情, footer 「查看本场全部队伍 ›」 → 我的队伍 · 本场招募. Not bought: whole card → toast (mini-program: 购买后才能在地图上组队).
    const teamRow = (r) => `<div class="tr"${applied ? ` role="button" aria-label="${esc(L(r.title, r.en))} ${r.count}"${at({ push: 'team-detail', params: { id: r.id } })}` : ''}><div class="fc">${faces.slice(0, Math.min(3, 4 - r.missing)).map((f) => `<img src="${f}" alt="">`).join('')}</div><div class="tx"><b>${esc(L(r.title, r.en))}</b><span>${esc(L(r.sub, r.subEn))}</span></div><div class="cn">${r.count}${r.missing > 0 ? `<small>${L(`还差 ${r.missing} 人`, `${r.missing} more needed`)}</small>` : ''}</div>${applied ? I('chev', 12).replace('<svg', '<svg class="chev"') : ''}</div>`;
    const need = TD.teams.rows.reduce((a, r) => a + r.missing, 0);
    const teams = `<div class="topic-template-tpd-h">组队</div><div class="topic-template-tpd-teams"${applied ? '' : ` role="button" aria-label="组队"${at({ toast: L('购买后可在地图上组队', 'Buy a ticket to team up on the map') })}`}><div class="hd"><span>${L(`已组 ${TD.teams.rows.length} 支队伍`, `${TD.teams.rows.length} teams formed`)}</span>${need > 0 ? `<i>${L(`还差 ${need} 人`, `${need} more needed`)}</i>` : ''}</div>${TD.teams.rows.map(teamRow).join('')}${applied ? `<div class="ft" role="button"${at({ push: 'my-teams', params: { tab: 'recruit', scope: T.title + ' · 12月13日 14:00 场' }, pstate: 'open' })}>查看本场全部队伍 ${I('chev', 12)}</div>` : ''}</div>`;
    const reviewItem = (r) => `<div class="topic-template-tpd-rvi topic-template-insert"><div class="hd"><div><div class="n">${esc(r.who)}${r.verified ? '<span class="vf">已实走通关</span>' : ''}</div><div class="tm">${r.when}</div></div><div class="r">${stars(r.rating)}<button class="rep"${at({ asheet: { title: '举报评价', items: [{ t: '垃圾广告', toast: '已提交举报' }, { t: '不实内容', toast: '已提交举报' }, { t: '辱骂攻击', toast: '已提交举报' }, { t: '其他原因', push: 'report' }] } })}>举报</button></div></div>${r.dims.length || r.tags.length ? `<div class="dims">${r.dims.map((d) => `<span>${esc(d)}</span>`).join('')}${r.tags.map((d) => `<span class="tg">${esc(d)}</span>`).join('')}</div>` : ''}${r.spoiler ? `<div class="topic-template-tpd-spoil" data-ttact="tp-spoiler" role="button" aria-label="含剧透评价，点此展开查看"><div class="bl">${esc(r.text)}</div><div class="vl">含剧透 · 点击展开</div></div>` : `<div class="bd">${esc(r.text)}</div>`}${r.photos.length ? `<div class="topic-template-tpd-ph">${r.photos.map((p) => `<img src="${p}" alt="评价图片" role="button"${at({ sheet: 'photo' })} data-ttact="tp-photo" data-src="${p}">`).join('')}</div>` : ''}</div>`;
    const reviews = `<div class="topic-template-tpd-h">评价</div><div class="topic-template-tpd-rv"><div class="top"><div class="big">${T.rating.toFixed(1)}</div><div><div class="stars">${stars(5, 13)}</div><div class="cnt">基于${TD.reviews.length + TD.moreReviews.length + 17}条评论</div></div><button class="w"${at(state === 'signed-out' ? { push: 'login' } : { sheet: 'vote' })}>写评价</button></div><div class="topic-template-tpd-bars">${TD.bars.map((b) => `<div><span>${b.star}★</span><i><u style="width:${b.percent}%"></u></i><span>${b.count}</span></div>`).join('')}</div><div style="margin-top:6px" data-tp-reviews>${TD.reviews.map(reviewItem).join('').replace(/ topic-template-insert/g, '')}</div><button class="topic-template-tpd-more" data-ttact="tp-more-reviews">查看全部 ${TD.reviews.length + TD.moreReviews.length + 17} 条评价</button></div>`;
    TD._reviewItem = reviewItem;
    const report = `<button class="topic-template-tpd-report"${at({ asheet: { title: '选择举报原因', items: [{ t: '内容不实或夸大', toast: '举报已提交，我们会尽快处理' }, { t: '涉及违法违规', toast: '举报已提交，我们会尽快处理' }, { t: '侵犯他人权益', toast: '举报已提交，我们会尽快处理' }, { t: '其他（填写说明）', push: 'report', params: { kind: 'topic', id: T.id } }] } })}>举报</button>`;
    const sessRow = !applied && !blocked ? `<div class="topic-template-tpd-row" data-sheet="session">${I('calendar', 20)}<span>查看场次</span>${I('chev', 14).replace('<svg', '<svg class="chev"')}</div>` : '';
    return `<div class="topic-template-tpd-h" style="margin-top:20px">${esc(T.title)}</div><p class="topic-template-tpd-p">${esc(T.sub)}</p>
      ${merchants}${prep}
      <div class="topic-template-tpd-h">节点介绍</div><div class="topic-template-tpd-chaps">${chapters}</div>
      <div class="topic-template-tpd-hr"></div>
      <div class="topic-template-tpd-h">活动内容</div><p class="topic-template-tpd-p">${esc(TD.story)}</p>
      <div class="topic-template-tpd-inc"><b>出发前</b>${TD.departNotes.map((n) => `<div>${esc(n)}</div>`).join('')}</div>
      ${sessions}<div class="topic-template-tpd-hr"></div>${lineup}${teams}${reviews}${report}${sessRow}`;
  }

  function tdStoryPane(state, T) {
    const applied = state === 'applied';
    const fan = TD.chapterImgs.map((img, i) => `<div class="p${i}" data-i="${i}" style="background-image:url(${img})"><span>${esc(D.chapters[i].title.split(' · ')[0])}</span></div>`).join('');
    const cards = D.chapters.map((c, i) => {
      const locked = !applied && i === 2;
      const [k, t] = c.title.split(' · ');
      return `<div class="topic-template-tpd-sc${locked ? ' is-locked' : ''}" role="button" aria-label="${esc(c.title)}，${locked ? '未解锁，点按解锁' : '展开'}"${locked ? at({ sheet: state === 'signed-out' ? 'login-hint' : 'buy' }) : ` data-ttact="tp-story" data-i="${i}"`}><div class="im" style="background-image:url(${TD.chapterImgs[i]})"></div><div class="sh"></div><div class="hd"><small>${esc(k)}</small><b>${esc(t)}</b></div><span class="cv">${I(locked ? 'lock' : 'chev', 16)}</span><div class="bd"><div>${esc(c.story)}<small>约 ${c.nodes.reduce((a, n) => a + n.mins, 0)} 分钟 · ${c.nodes.length} 个节点</small></div></div></div>`;
    }).join('');
    const cast = `<div class="topic-template-tpd-h">人物</div><div class="topic-template-tpd-cast">${TD.cast.map((c) => `<div role="button" tabindex="0" data-tt-char='${esc(JSON.stringify({ id: c.id, name: c.name, identity: c.identity, face: c.face }))}' aria-label="${esc(c.name)}，查看人物卡"><img src="${c.face}" alt=""><b>${esc(c.name)}</b><span>${esc(c.identity)}</span></div>`).join('')}</div>`;
    const chars = `<div class="topic-template-tpd-h">主要角色</div><div class="topic-template-tpd-chars">${TD.cast.map((c) => `<div role="button" tabindex="0" data-tt-char='${esc(JSON.stringify({ id: c.id, name: c.name, identity: c.identity, face: c.face }))}' aria-label="${esc(c.name)}，查看人物卡"><img src="${c.face}" alt=""><b>${esc(c.name)}</b><span>${esc(D.chapters[0].nodes[0].name)}</span></div>`).join('')}</div>`;
    const pay = applied ? '' : `<div class="topic-template-tpd-pay"><b>解锁完整体验</b><p>解锁后可看全部故事线、答题揭秘与到店权益</p><div class="pz">${yuan(T.price || 39)}</div>${state === 'ended' ? '' : `<button class="btn primary"${at(state === 'signed-out' ? { push: 'login' } : state === 'sold-out' ? { toast: '本期已售罄' } : { sheet: 'buy' })}>立即解锁</button>`}<button class="btn secondary small" style="width:100%" data-push="ticket-wallet">已购？去票夹</button></div>`;
    return `<div class="topic-template-tpd-fan" data-ttact="tp-fan" role="button" aria-label="翻看章节卡">${fan}</div>
      <div class="topic-template-tpd-shead"><b>${esc(T.title)}</b><span>${D.chapters.length} 章 · 约 ${T.hours} 小时 · 3.2 公里</span></div>
      <div class="topic-template-tpd-lead">${esc(T.sub)}</div>${cast}
      <div class="topic-template-tpd-h">章节</div><div class="topic-template-tpd-scs">${cards}</div>${chars}${pay}`;
  }

  function tdRoutePane(state, T) {
    const nodes = []; D.chapters.forEach((c) => c.nodes.forEach((n) => nodes.push(n)));
    const done = state === 'applied' ? 2 : 0;
    const total = nodes.length;
    const marks = nodes.map((n, i) => { const left = ((i + 1) / total) * 100; return `<i class="mk${i < done ? ' lit' : ''}" style="left:${left}%"></i>${i % 2 === 0 ? `<span class="lb" style="left:${left}%">第${i + 1}站</span>` : ''}`; }).join('');
    const pts = [[30, 150], [90, 110], [150, 125], [215, 70], [280, 95], [340, 40]];
    const map = `<div class="topic-template-tpd-map" role="button" aria-label="打开路线地图"${at({ push: 'roam-map', params: { topic: T.id } })}><svg viewBox="0 0 370 190" preserveAspectRatio="none" aria-hidden="true"><g stroke="rgba(255,255,255,.08)" stroke-width="1">${Array.from({ length: 9 }, (_, i) => `<line x1="${i * 46}" y1="0" x2="${i * 46 - 30}" y2="190"/>`).join('')}${Array.from({ length: 5 }, (_, i) => `<line x1="0" y1="${i * 45 + 10}" x2="370" y2="${i * 45 + 25}"/>`).join('')}</g><polyline points="${pts.map((p) => p.join(',')).join(' ')}" fill="none" stroke="#FF8A3D" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/>${pts.map((p, i) => `<circle cx="${p[0]}" cy="${p[1]}" r="8" fill="${i < done ? '#FF8A3D' : '#1c1c1e'}" stroke="#fff" stroke-width="2.5"/>`).join('')}</svg><span class="open">${I('map', 14)} 查看地图</span></div>`;
    const chapters = D.chapters.map((c) => `<div class="topic-template-tpd-ct">${esc(c.title)}</div>${c.nodes.map((n) => { const idx = nodes.indexOf(n) + 1; return `${TD.walks[n.id] ? `<div class="topic-template-tpd-walk"><span>${TD.walks[n.id]}</span></div>` : ''}<div class="topic-template-tpd-node"${at({ push: 'poi-detail', params: { id: n.id, name: n.name } })}><span class="xh">${idx}</span><img src="${TD.nodeImgs[n.id]}" alt=""><div class="tx"><b>${esc(n.name)}</b><div class="a">${esc(n.addr)}</div><div class="a">约 ${n.mins} 分钟 · ${esc(n.game)}</div>${TD.gifts[n.id] ? `<div class="g">到店礼 · ${esc(TD.gifts[n.id])}</div>` : ''}</div></div>`; }).join('<div class="topic-template-tpd-gap"></div>')}`).join('');
    return `<div class="topic-template-tpd-rp"><div class="hd"><span>通关进度</span><span>${done}/${total}</span></div><div class="msg">${done ? '已点亮 ' + done + ' 站，继续前往' + nodes[done].name : '走完 ' + total + ' 站，打开终点宝箱'}</div><div class="trk"><div class="rail"></div><div class="fill" style="width:${(done / total) * 100}%"></div>${marks}<span class="chest" aria-hidden="true">${I('gift', 20)}</span></div></div>
      ${map}<div class="topic-template-tpd-rnote"><b>固定路线</b><span>按章节顺序解锁，全程约 3.2 公里，站间显示直线距离</span></div>${chapters}`;
  }

  P.page({
    id: 'topic-detail', title: '主题详情', area: '主题', route: '/pages/topic/index/index',
    states: ['normal', 'route', 'loading', 'error', 'missing-param', 'signed-out', 'sold-out', 'ended', 'applied', 'offline', 'prep-done', 'prep-night', 'prep-loading', 'prep-error', 'prep-refused'],
    refs: { normal: 'C23-topic-index-detail', route: 'C24-topic-index-route', 'missing-param': 'C25-topic-index-missing' },
    nav: ({ state, params }) => {
      if (state === 'error' || state === 'missing-param') return { title: '' };
      const T = topicOf(params);
      return {
        clear: true, title: state === 'route' ? T.title : '',
        right: state === 'loading' ? [] : [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '分享', sheet: 'share' }, { t: '查看路线地图', push: 'roam-map' }, { t: '举报', destructive: true, asheet: { title: '选择举报原因', items: [{ t: '内容不实或夸大', toast: '举报已提交，我们会尽快处理' }, { t: '涉及违法违规', toast: '举报已提交，我们会尽快处理' }, { t: '其他（填写说明）', push: 'report' }] } }] } } }],
      };
    },
    sheets: {
      buy: (ctx) => buySheet(topicOf(ctx.params)),
      session: (ctx) => sessionSheet(topicOf(ctx.params), ctx.state),
      checkout: (ctx) => ({ html: checkoutSheet(topicOf(ctx.params)), full: true }),
      vote: () => voteSheet(),
      prep: () => prepSheet(),
      photo: () => ({ cover: true, html: `<div class="topic-template-tpd-sh" style="padding-top:110px"><img class="topic-template-tpd-big" data-tp-photo src="${S.photoSrc || C('topic-old-movie')}" alt="评价图片"></div>` }), // E cover: photo viewer (12-19 audit)
      'login-hint': () => `<h4>登录后解锁</h4><div class="topic-template-tpd-sh"><p class="topic-template-tpd-snote" style="text-align:center;margin:0 0 16px">登录城瘾，购买后即可查看全部章节</p><button class="btn primary" data-push="login">登录</button></div>`,
    },
    render: ({ state, params }) => {
      // 12-19 v4: prep-* states = 已购 (applied) with the 开局前准备 row / sheet in that state; ticks reset when the state changes
      if (state !== S.prepSt) { S.prepSt = state; S.prep = state === 'prep-done' || state === 'prep-refused' ? [true, true, true] : state === 'applied' ? [true, false, false] : [false, false, false]; S.prepRefused = false; }
      S.prepMode = PREP_STATES.includes(state) ? state : (state === 'applied' ? 'prep-left' : null);
      if (PREP_STATES.includes(state)) state = 'applied';
      if (state === 'loading') return `<div class="topic-template-tpd-skel">${ui.skeleton('detail')}</div>`;
      if (state === 'error') return ui.error({ title: '主题详情加载失败', detail: '主题详情暂时无法加载，请稍后重试。', label: '重新加载' });
      if (state === 'missing-param') return `<div class="topic-template-tpd-missing"><span class="ic">${I('info', 30)}</span><b>链接已失效</b><button class="btn primary small" style="height:44px;padding:0 22px" data-tab="home">去首页</button></div>`;
      const T = topicOf(params);
      const cta = heroCta(state, T);
      const tab = state === 'route' ? 2 : 0;
      const fav = !!S.fav[T.id];
      const favBtn = state === 'signed-out'
        ? `<button class="topic-template-tpd-sq" aria-label="收藏主题" data-push="login">${I('tp-bookmark', 22)}</button>`
        : `<button class="topic-template-tpd-sq${fav ? ' on' : ''}" aria-label="收藏主题" data-toggle="已收藏" data-ttact="tp-fav" data-id="${T.id}"><span class="off-i">${I('tp-bookmark', 22)}</span><span class="on-i">${I('tp-bookmark-on', 22)}</span></button>`;
      const banner = state === 'signed-out' ? `<div class="banner info topic-template-tpd-banner">${I('person', 16)}登录后可购买、收藏和评价 <button class="link" data-push="login" style="margin-left:auto">登录</button></div>`
        : state === 'sold-out' ? `<div class="banner topic-template-tpd-banner">${I('ticket', 16)}本期票已售罄，收藏后加场会第一时间通知你</div>`
          : state === 'ended' ? `<div class="banner err topic-template-tpd-banner">${I('clock', 16)}主题已截止，不再开放购买</div>`
            : state === 'applied' ? `<div class="banner info topic-template-tpd-banner">${I('ticket', 16)}你已购买此主题，门票在票夹里 <button class="link" data-push="ticket-wallet" style="margin-left:auto">去票夹</button></div>` : '';
      const gallery = [T.cover].concat(TD.gallery.filter((g) => g !== T.cover)).slice(0, 3);
      return `<section class="topic-template-tpd-cover tt-wel" id="tp-s1"><div class="kb" style="background-image:url(${T.cover})"></div>${tt.welcome(T, D.chapters, TD.chapterImgs)}${state === 'offline' ? `<div class="off">${ui.offline()}</div>` : ''}
        <div class="txt tt-wel-txt"><span class="ty">${esc(T.type)}</span><h1>${esc(T.title)}</h1><p>${esc(T.sub)}</p><button class="tt-wel-cta" data-ttact="tp-go-detail" aria-label="查看详情与报名">查看详情与报名${I('chev', 14)}</button></div></section>
        <section id="tp-s2"><div class="topic-template-tpd-hero"><div class="trk" data-tp-trk>${gallery.map((g) => `<div style="background-image:url(${g})"></div>`).join('')}</div><div class="shade"></div><div class="dots" data-tp-dots>${gallery.map((_, i) => `<i class="${i ? '' : 'on'}"></i>`).join('')}</div>
          <div class="info"><div class="topic-template-tpd-by" role="button"${at({ push: 'friend-profile', params: { name: TD.publisher.name } })}><img src="${TD.publisher.avatar}" alt="">${P.lang() === 'en' ? `<span>Published by</span><b>${esc(T.author || TD.publisher.name)}</b>` : `<b>${esc(T.author || TD.publisher.name)}</b><span>发布</span>`}</div>
          <span class="topic-template-tpd-place">${esc(T.city)} · ${esc(T.type)}</span><h2>${esc(T.title)}</h2><div class="desc">${esc(TD.heroIntro)}</div>
          <div class="topic-template-tpd-acts"><button class="topic-template-tpd-cta${cta.off ? ' off' : ''}"${at(cta.on)}>${esc(cta.text)}</button>${favBtn}<button class="topic-template-tpd-sq" aria-label="分享主题" data-sheet="share">${I('share', 22)}</button></div></div></div>
        ${banner}
        <div class="topic-template-tpd-stat"><div class="c"><span class="l">主题徽章</span><img class="badge-img" src="${A('3d/star.png')}" alt="通关勋章" role="button"${at({ toast: '通关得勋章「' + T.title + ' · 通关」' })}><span class="s">通关可得</span></div>${TD.stats(T).filter((c) => c.label !== '互动游戏').map((c) => `<div class="c"><span class="l">${c.label}</span><span class="v">${c.value}</span>${c.stars ? `<span class="st">${stars(c.stars, 10)}</span>` : `<span class="s">${c.sub || ''}</span>`}</div>`).join('')}</div>
        <div class="topic-template-tpd-tabs" id="tp-tabs">${tt.tabs(['详情', '剧情', '路线'], tab, 'tptab')}</div>
        ${ui.pane('tptab', 0, `<div class="topic-template-tpd-pane">${tdDetailPane(state, T)}</div>`, tab)}
        ${ui.pane('tptab', 1, `<div class="topic-template-tpd-pane">${tdStoryPane(state, T)}</div>`, tab)}
        ${ui.pane('tptab', 2, `<div class="topic-template-tpd-pane" id="tp-route">${tdRoutePane(state, T)}</div>`, tab)}
        <div style="height:60px"></div></section>`;
    },
    bind: (root, ctx) => {
      root._tpParams = ctx.params;
      const nav = root.querySelector('.nav');
      const T = topicOf(ctx.params);
      const title = nav && nav.querySelector('.t');
      const onScroll = () => {
        const s2 = root.querySelector('#tp-s2'); if (!s2 || !nav) return;
        const solid = root.scrollTop > s2.offsetTop + 300;
        nav.classList.toggle('topic-template-tpd-nav-solid', solid);
        if (title && ctx.state !== 'route') title.textContent = solid ? T.title : '';
      };
      root.addEventListener('scroll', onScroll, { passive: true });
      const trk = root.querySelector('[data-tp-trk]');
      if (trk) trk.addEventListener('scroll', () => { const i = Math.round(trk.scrollLeft / trk.clientWidth); root.querySelectorAll('[data-tp-dots] i').forEach((d, k) => d.classList.toggle('on', k === i)); }, { passive: true });
      if (ctx.state === 'route') requestAnimationFrame(() => { const tabs = root.querySelector('#tp-tabs'); if (tabs) { root.scrollTop = tabs.offsetTop - 300; onScroll(); } });
    },
  });

  /* ---------- topic-detail sheets ---------- */
  function buySheet(T) {
    const b = S.buy;
    const o = BUY_OPTS[b.opt];
    const unit = optPrice(T, b.opt);
    return `<h4>${esc(o.name)}</h4><div class="topic-template-tpd-sh topic-template-tpd-buy">
      <div class="sub">可玩至购买后 90 天，不用选场次</div>
      <div class="topic-template-tpd-hticket"><div class="im" style="background-image:url(${T.cover})"></div><div class="pf"></div><div class="in"><small>城瘾 · 主题门票</small><b>${esc(T.title)}</b><div class="p" data-tp="unit">${yuan(unit)}</div><div class="u" data-tp="oname">${esc(o.name)}</div></div><div class="holo"></div></div>
      <div class="topic-template-tpd-bseg" role="tablist">${BUY_OPTS.map((x, i) => `<button class="${i === b.opt ? 'on' : ''}" role="tab" data-ttact="buy-opt" data-i="${i}">${I(x.icon, 18)}<b>${x.short}</b><span>${yuan(optPrice(T, i))}</span></button>`).join('')}</div>
      <div class="topic-template-tpd-chips"><span>${D.chapters.length} 章</span><span>约 ${T.hours} 小时</span><span>3.2 公里</span><span>中途可暂停</span></div>
      <div class="topic-template-tpd-kvrow"><span>购买份数</span>${tt.stepper(b.qty, 1, 5, 'tp-buy-qty')}</div>
      <p class="topic-template-tpd-snote">期间可随时开玩本路线。请遵守安全须知，注意交通与人身安全。</p>
      <div class="topic-template-tpd-total"><span>合计</span><span data-tp="pp">${o.people > 1 ? '人均 ' + yuan(unit / o.people) : ''}</span><b data-tp="total">${yuan(unit * b.qty)}</b></div>
      <button class="btn primary" data-sheet="checkout" data-full>去结算</button>
      <div style="height:8px"></div><button class="btn secondary" data-sheet="session">改为选场次</button></div>`;
  }
  function refreshBuy() {
    const sh = document.querySelector('#sheet .topic-template-tpd-buy'); if (!sh) return;
    const T = topicOf(currentParams());
    const o = BUY_OPTS[S.buy.opt]; const unit = optPrice(T, S.buy.opt);
    sh.querySelectorAll('[data-ttact="buy-opt"]').forEach((b) => b.classList.toggle('on', +b.dataset.i === S.buy.opt));
    sh.querySelector('[data-tp="unit"]').textContent = yuan(unit);
    sh.querySelector('[data-tp="oname"]').textContent = o.name;
    sh.querySelector('[data-tp="pp"]').textContent = o.people > 1 ? '人均 ' + yuan(unit / o.people) : '';
    sh.querySelector('[data-tp="total"]').textContent = yuan(unit * S.buy.qty);
    const h = document.querySelector('#sheet h4'); if (h) h.textContent = o.name;
  }
  function currentParams() {
    const top = topScreen();
    return (top && top._tpParams) || {};
  }

  function sessionSheet(T, state) {
    const s = S.sess;
    const soldOut = state === 'sold-out';
    const tickets = TD.tickets.map((k) => (soldOut ? Object.assign({}, k, { remaining: 0 }) : k));
    const pick = tickets.find((k) => k.id === s.ticket && k.remaining > 0);
    return `<h4>选择场次</h4><div class="topic-template-tpd-sh topic-template-tpd-sess-sheet">
      <div class="topic-template-tpd-sph">日期</div>
      <div class="topic-template-tpd-days">${TD.days.map((d, i) => `<button class="${i === s.day ? 'on' : ''}" data-ttact="sess-day" data-i="${i}" aria-label="选择 ${d.day}"><span>${d.week}</span><b>${d.day}</b><span>${d.detailText}</span></button>`).join('')}</div>
      <div class="topic-template-tpd-sph">票种</div>
      <div data-tp="tks">${tickets.map((k) => `<div class="topic-template-tpd-tk${pick && pick.id === k.id ? ' on' : ''}${k.remaining ? '' : ' off'}" role="button" data-ttact="sess-ticket" data-id="${k.id}" aria-disabled="${!k.remaining}"><div class="mn"><b>${esc(k.name)}</b><span>${esc(k.rule)}</span></div><div class="pr">${yuan(k.price)}${k.remaining ? `<small style="color:var(--ink3)">余 ${k.remaining} 张</small>` : '<small>已售罄</small>'}</div></div>`).join('')}</div>
      <div class="topic-template-tpd-kvrow"><span>参与人数</span>${tt.stepper(s.qty, 1, 6, 'tp-sess-qty')}</div>
      <div class="topic-template-tpd-foot"><div class="row"><span class="muted" data-tp="cnt">共 ${s.qty} 张</span><b class="num" style="font:700 20px var(--sysd)" data-tp="sum">${pick ? yuan(pick.price * s.qty) : '—'}</b></div>
      <button class="btn primary" data-ttact="sess-next"${pick ? '' : ' disabled'}>下一步 · 去结算</button></div></div>`;
  }
  function refreshSess() {
    const sh = document.querySelector('#sheet .topic-template-tpd-sess-sheet'); if (!sh) return;
    const pick = TD.tickets.find((k) => k.id === S.sess.ticket);
    const ok = pick && !sh.querySelector(`[data-id="${pick.id}"]`).classList.contains('off');
    sh.querySelectorAll('[data-ttact="sess-day"]').forEach((b) => b.classList.toggle('on', +b.dataset.i === S.sess.day));
    sh.querySelectorAll('[data-ttact="sess-ticket"]').forEach((b) => b.classList.toggle('on', !!ok && b.dataset.id === S.sess.ticket));
    sh.querySelector('[data-tp="cnt"]').textContent = '共 ' + S.sess.qty + ' 张';
    sh.querySelector('[data-tp="sum"]').textContent = ok ? yuan(pick.price * S.sess.qty) : '—';
    const btn = sh.querySelector('[data-ttact="sess-next"]'); if (ok) btn.removeAttribute('disabled'); else btn.setAttribute('disabled', '');
  }

  function ckTotals(T) {
    const unit = optPrice(T, S.buy.opt);
    const sub = unit * S.buy.qty;
    const off = S.ck.promoOk ? Math.min(10, sub) : 0;
    return { unit, sub, off, total: sub - off };
  }
  /* 手机号绑定 (pages/core/phone-link.js): the phone row opens the form inside this sheet; ticket, name and promo code stay in S.
     After a switch to the other account the consent needs a new tick. */
  const LK = P.link;
  const ckPhone = () => { const n = LK.phone || LK.orderPhone; return n ? LK.mask(n) : ''; };
  const ckLinked = () => {
    const sh = document.getElementById('sheet'); const em = sh.querySelector('[data-tp="phone"]'); if (!em) return;
    const n = ckPhone(); em.textContent = n || '绑定手机号'; em.classList.toggle('ok', !!n);
    const c = sh.querySelector('[data-ttact="ck-consent"]'); c.classList.toggle('on', S.ck.consent); c.setAttribute('aria-checked', String(S.ck.consent));
    if (LK.owned) { sh.querySelector('.ckopt b').textContent = LK.T.owned(); sh.querySelector('[data-ttact="ck-pay"]').textContent = LK.T.keepPlaying(); }
  };
  LK.hosts.checkout = {
    pays: true,
    show: (state) => {
      if (state) { S.ck.consent = /done/.test(state) && !/switched/.test(state); S.ck.promo = /done|cancel/.test(state) ? 'CHENGYIN10' : ''; S.ck.promoOk = !!S.ck.promo; }
      P.openSheet('checkout', true); ckLinked();
    },
    open: (start, instant) => LK.pushIn(LK.hosts.checkout, start, instant),
    close: () => { LK.popIn(); ckLinked(); },
    done: ({ switched }) => { if (switched) S.ck.consent = false; LK.popIn(); ckLinked(); },
    contact: () => LK.contactMenu(),
  };
  function checkoutSheet(T) {
    const t = ckTotals(T); const o = BUY_OPTS[S.buy.opt]; const ck = S.ck; const ph = ckPhone();
    return `<h4>确认订单</h4><div class="topic-template-tpd-sh topic-template-tpd-ck">
      <div class="hero" style="background-image:url(${T.cover})"><div><b>${esc(T.title)}</b><div class="pills"><span>${esc(T.type)}</span><span>${D.chapters.length} 章</span><span>${esc(T.city)}</span></div></div></div>
      <div class="ckopt" role="button" data-sheet="buy"><span class="dot"></span><b>${esc(o.name)} × ${S.buy.qty}</b><span class="num">${yuan(t.unit)}</span>${I('chev', 14)}</div>
      <div class="m topic-template-tpd-snote" style="margin:6px 4px 0">可玩至购买后 90 天 · 期间随时开玩</div>
      <h5>参与人信息</h5><div class="grp"><label class="fld"><span>姓名</span><input data-ttin="ck-name" value="${esc(ck.name)}" placeholder="输入姓名" aria-label="姓名"></label>
        <div class="fld" role="button" data-ttact="ck-phone"><span>手机号</span><em class="${ph ? 'ok' : ''}" data-tp="phone">${ph || '绑定手机号'}</em>${I('chev', 14)}</div></div>
      <h5>费用明细</h5><div class="grp"><div class="tot" style="border-top:0"><span class="muted">${esc(o.name)} × ${S.buy.qty}</span><span data-tp="sub">${yuan(t.sub)}</span></div>
        <div class="tot" data-tp="offrow"${t.off ? '' : ' hidden'}><span class="muted">优惠码</span><span class="minus" data-tp="off">-${yuan(t.off)}</span></div>
        <div class="tot"><span class="muted">截止日期</span><span>购买后 90 天</span></div>
        <div class="tot"><span>总计</span><b data-tp="ctotal">${yuan(t.total)}</b></div></div>
      <h5>购买须知</h5><div class="grp"><div class="fld" role="button"${at({ dialog: { title: '购买须知与退款规则', msg: '未开始游玩可随时全额退款；已开始游玩不支持退款。门票有效期 90 天，过期未玩自动退款。', cancel: false, ok: '知道了', then: { toast: '已阅读' } } })}><span style="width:auto;flex:1">购买须知与退款规则</span>${I('chev', 14)}</div></div>
      <div class="trust"><div>${I('check', 18)}未玩随时退</div><div>${I('lock', 18)}支付安全</div><div>${I('ticket', 18)}即买即玩</div></div>
      <h5>优惠码</h5><div class="grp"><div class="fld"><span>优惠码</span><input data-ttin="ck-promo" value="${esc(ck.promo)}" placeholder="输入优惠码" maxlength="32" aria-label="优惠码"><button class="pbtn" data-ttact="ck-promo">${ck.promoOk ? '清除' : '使用'}</button></div></div>
      <div class="err" data-tp="promoerr" hidden></div>
      </div><div class="dock-legal"><div class="topic-template-tpd-consent legal-pin${ck.consent ? ' on' : ''}" role="checkbox" aria-checked="${ck.consent}" data-ttact="ck-consent"><i>${I('check', 12)}</i><span>同意将姓名、手机号提供给主办方，用于报名核验</span></div>
      <div class="err" data-tp="consenterr" hidden>请先勾选同意</div>
      <div class="topic-template-tpd-payrow"><div class="sum"><b data-tp="ptotal">${yuan(t.total)}</b><span>${o.people * S.buy.qty} 人</span></div><button class="btn primary" data-ttact="ck-pay">去支付</button></div>
      <button class="btn line" style="width:100%"${at({ push: 'checkout', params: { topic: T.id, sku: o.name, qty: S.buy.qty } })}>在完整结算页打开</button></div>`;
  }
  function refreshCk() {
    const sh = document.querySelector('#sheet .topic-template-tpd-ck'); if (!sh) return;
    const t = ckTotals(topicOf(currentParams()));
    sh.querySelector('[data-tp="offrow"]').hidden = !t.off;
    sh.querySelector('[data-tp="off"]').textContent = '-' + yuan(t.off);
    sh.querySelector('[data-tp="ctotal"]').textContent = yuan(t.total);
    const pay = document.querySelector('#sheet [data-tp="ptotal"]'); if (pay) pay.textContent = yuan(t.total);
    sh.querySelector('[data-ttact="ck-promo"]').textContent = S.ck.promoOk ? '清除' : '使用';
  }

  function voteSheet() {
    const v = S.vote;
    return `<h4>评价路线</h4><div class="topic-template-tpd-sh topic-template-tpd-vote">
      <div class="topic-template-tpd-stars">${[0, 1, 2, 3, 4].map((i) => `<button class="${i <= v.star ? 'on' : ''}" data-ttact="vote-star" data-i="${i}" aria-label="评 ${i + 1} 星">${I('star', 34)}</button>`).join('')}</div>
      <label class="field" style="margin:0"><textarea data-ttin="vote-text" placeholder="请输入您的评价内容..." aria-label="评价内容">${esc(v.text)}</textarea></label>
      <div class="topic-template-tpd-pics" data-tp="pics">${votePics()}</div>
      <button class="btn primary" data-ttact="vote-submit"${v.star >= 0 && v.text.trim() ? '' : ' disabled'}>发布评价</button></div>`;
  }
  function votePics() {
    const ph = [C('topic-old-movie'), C('topic-shanghai-slice'), C('topic-fe-craft'), C('topic-time-pollution')];
    return S.vote.photos.map((p, i) => `<div style="background-image:url(${p})" class="${S.vote.justAdded === i ? 'topic-template-insert' : ''}"><button class="del" data-ttact="vote-del" data-i="${i}" aria-label="删除第${i + 1}张图片">${I('trash', 12)}</button></div>`).join('') + (S.vote.photos.length < 9 ? `<div role="button" data-ttact="vote-add" data-src="${ph[S.vote.photos.length % ph.length]}">${I('camera', 22)}<span>添加图片</span></div>` : '');
  }

  const PREP = ['已阅读安全须知，注意交通与人身安全', '手机电量充足，已开启定位', '已和同行伙伴确认集合点'];
  function prepSheet() {
    // 12-19 v4: mini-program prep sheet — 可玩时段 row (夜间 20:00–06:00 · 当前未开放 when closed), ticks, 开始游玩 (disabled until ready),
    // 安全预检 refusal note 按平台规则，现在不能开始这个主题。 (未成年夜间等规则只在服务端判)
    const closed = S.prepMode === 'prep-night';
    const ready = !closed && S.prep.every(Boolean);
    const win = closed ? L('夜间 20:00–06:00 · 当前未开放', 'Night 20:00–06:00 · not open now') : L('白天 06:00–20:00', 'Daytime 06:00–20:00');
    return `<h4>开局前准备</h4><div class="topic-template-tpd-sh topic-template-tpd-prepsh">
      <div class="topic-template-tpd-kvrow" style="border-top:0"><span>可玩时段</span><span class="muted"${closed ? ' style="color:#FF6961"' : ''}>${win}</span></div>
      ${PREP.map((t, i) => `<div class="topic-template-tpd-prep${S.prep[i] ? ' on' : ''}" role="checkbox" aria-checked="${S.prep[i]}" data-ttact="prep-tick" data-i="${i}"><i>${I('check', 12)}</i><span>${t}</span></div>`).join('')}
      <div style="height:12px"></div><button class="btn primary" data-ttact="prep-start"${ready && !S.prepRefused ? '' : ' disabled'}>开始游玩</button>
      <p class="topic-template-tpd-snote" data-tp-prepnote style="text-align:center;margin:10px 0 0${S.prepRefused ? '' : ';display:none'}">${L('按平台规则，现在不能开始这个主题。', 'Platform rules don’t allow starting this topic right now.')}</p></div>`;
  }

  /* Captured topic-tickets__ok.jpg / __open.jpg. The route is absent from app.json; the shots are the ground truth.
     Expanded copy exists only for 末日寒冬 and 一猫三主. The other three stay collapsed. */
  const TTK = [
    { name: '末日寒冬', place: '上海 · 星尘', cover: 'assets/gameplay/cover-9915101.jpg', desc: '2043 极寒应急电台：零下 28°C 静安热网红警，05:40 维护窗口倒计时', stats: [['120', '分钟'], ['1.53', '公里'], ['12', '章'], ['星尘', '外观']] },
    { name: '一猫三主', place: '上海 · 星尘', cover: 'assets/gameplay/cover-9914601.jpg', desc: '借一只在三条街干饭的胖猫，慢逛徐汇梧桐区的红砖洋房与老弄堂', stats: [['85', '分钟'], ['1.38', '公里'], ['6', '章'], ['星尘', '外观']] },
    { name: '冒牌货', place: '上海 · 星尘', cover: 'assets/gameplay/cover-9914501.jpg' },
    { name: '陌生同学', place: '上海 · 星尘', cover: 'assets/gameplay/cover-9914401.jpg' },
    { name: '旧物罢工', place: '上海 · 城市', cover: 'assets/gameplay/cover-9914301.jpg' },
  ];
  if (typeof document !== 'undefined' && !document.getElementById('xm-ttk')) {
    const st = document.createElement('style');
    st.id = 'xm-ttk';
    st.textContent = `
.ttk{display:flex;flex-direction:column;gap:10px;padding:4px 16px 28px}
.ttk-card{border-radius:18px;overflow:hidden;background:#1C1C1E}
.ttk-cover{position:relative;display:block;width:100%;height:76px;border:0;padding:0;background:#111 center/cover no-repeat;color:#fff;cursor:pointer;text-align:left}
.ttk-card.open .ttk-cover{height:188px}
.ttk-cover::after{content:"";position:absolute;left:0;right:0;bottom:0;height:70%;background:linear-gradient(transparent,rgba(0,0,0,.62))}
.ttk-cover b,.ttk-cover em{position:absolute;z-index:1;bottom:12px;font-style:normal;text-shadow:0 1px 8px rgba(0,0,0,.65)}
.ttk-cover b{left:14px;right:96px;font:700 20px/1.15 var(--sysd)}
.ttk-card.open .ttk-cover b{font-size:28px}
.ttk-cover em{right:14px;font:500 12px/1 var(--sys)}
.ttk-body{padding:14px 16px 16px}
.ttk-body p{margin:0 0 16px;color:#D1D1D6;font-size:14px;line-height:1.45}
.ttk-stats{display:grid;grid-template-columns:repeat(4,1fr);text-align:center;padding-bottom:14px}
.ttk-stats b{display:block;font:700 22px/1.1 var(--sysd)}
.ttk-stats span{display:block;margin-top:3px;color:#8E8E93;font-size:12px}
.ttk-foot{display:flex;align-items:center;justify-content:space-between;gap:12px;padding-top:14px;border-top:1px dashed rgba(255,255,255,.18)}
.ttk-foot span{color:#8E8E93;font-size:13px}
.ttk-pick{height:36px;padding:0 22px;border:0;border-radius:100px;background:#F8F8F8;color:#0A0A0A;font:600 15px var(--sys);cursor:pointer}`;
    document.head.appendChild(st);
  }
  function ttkCard(t, i, open) {
    const body = t.stats ? `<div class="ttk-body"${open ? '' : ' hidden'}><p>${esc(t.desc)}</p><div class="ttk-stats">${t.stats.map(([n, u]) => `<div><b>${esc(n)}</b><span>${esc(u)}</span></div>`).join('')}</div><div class="ttk-foot"><span>一条步行路线 · 上海</span><button type="button" class="ttk-pick" data-ttk-pick="${i}">选择</button></div></div>` : '';
    return `<article class="ttk-card${open ? ' open' : ''}" data-ttk="${i}"><button type="button" class="ttk-cover" data-ttk-toggle="${i}" style="background-image:url(${t.cover})" aria-expanded="${open}"><b>${esc(t.name)}</b><em>${esc(t.place)}</em></button>${body}</article>`;
  }
  P.page({
    id: 'topic-tickets', title: '主题', area: '主题', route: '/pages/topic/tickets/index',
    states: ['normal', 'open'],
    large: false,
    nav: { title: '主题' },
    render: ({ state }) => {
      const open = state === 'open' ? 1 : 0;
      return `<div class="ttk">${TTK.map((t, i) => ttkCard(t, i, i === open)).join('')}</div>`;
    },
    bind: (root, ctx) => {
      const paint = (i) => {
        root.querySelectorAll('[data-ttk]').forEach((card) => {
          const on = Number(card.dataset.ttk) === i;
          card.classList.toggle('open', on);
          const cover = card.querySelector('.ttk-cover');
          if (cover) cover.setAttribute('aria-expanded', String(on));
          const body = card.querySelector('.ttk-body');
          if (body) body.hidden = !on;
        });
      };
      root.addEventListener('click', (e) => {
        const pick = e.target.closest('[data-ttk-pick]');
        if (pick) { P.toast('已选择「' + TTK[+pick.dataset.ttkPick].name + '」'); return; }
        const tog = e.target.closest('[data-ttk-toggle]');
        if (!tog || e.target.closest('[data-ttk-pick]')) return;
        const i = +tog.dataset.ttkToggle;
        if (!TTK[i].stats) return;
        const card = tog.closest('[data-ttk]');
        paint(card.classList.contains('open') ? -1 : i);
      });
      if (ctx.state === 'open') {
        const card = root.querySelector('[data-ttk="1"]');
        const nav = root.querySelector(':scope > .nav');
        if (card) root.scrollTop = Math.max(0, card.offsetTop - ((nav && nav.offsetHeight) || 0));
      }
    },
  });

  /* ======================================================================
     topic-pricing · /pages/topic/pricing/index
     ====================================================================== */
  const PR = {
    merchantFee: 15, rate: 0.1, reference: 45, samples: 12,
    lineup: [
      { key: 'l1', name: '外滩夜行俱乐部', toType: 'club', termsText: '分成型 · 20%', shareMode: 1, shareRate: 20 },
      { key: 'l2', name: '老码头咖啡', toType: 'merchant', termsText: '固定 · ¥15/人', shareMode: 2, fixedFee: 15 },
      { key: 'l3', name: '思南书局', toType: 'merchant', termsText: '章节供给 · 给权益', shareMode: 0 },
    ],
    pending: [{ key: 'p1', name: '外滩夜行 · 周五场', money: '¥136.00', reason: '商家核销数据待确认' }],
  };
  function prCalc() {
    const p = S.pr;
    const cost = Number(p.leadCost) || 0; const team = Number(p.teamSize) || 0;
    const teamErr = p.mode === 0 && !(team > 0) ? '请填写大于 0 的成团人数' : '';
    const floor = p.mode === 0 && team > 0 ? Math.ceil(cost / team + PR.merchantFee) : PR.merchantFee;
    const max = Math.max(floor + 100, floor * 2, Math.ceil(PR.reference * 1.5), Math.ceil(p.price * 1.5));
    const price = p.price;
    const priceErr = price < floor ? '不能低于最低价 ¥' + floor : '';
    const fee = Math.round(price * PR.rate * 100) / 100;
    const pct = Math.round(((price - PR.reference) / PR.reference) * 100);
    return { floor, max, teamErr, priceErr, fee, take: price - fee, delta: pct > 0 ? '高于同城参考 ' + pct + '%' : '未高于同城参考价', ok: !teamErr && !priceErr };
  }
  function prUpdate(root) {
    const c = prCalc(); const q = (s) => root.querySelector(s);
    if (!q('[data-pr="final"]')) return;
    q('[data-pr="floor"]').textContent = yuan(c.floor) + '.00';
    q('[data-pr="final"]').textContent = yuan(S.pr.price) + '.00';
    q('[data-pr="floorl"]').textContent = '地板 ' + yuan(c.floor);
    q('[data-pr="max"]').textContent = '最高 ' + yuan(c.max);
    const r = q('[data-pr="range"]'); r.min = String(c.floor > 0 ? Math.min(c.floor, S.pr.price) : 0); r.max = String(c.max); r.value = String(S.pr.price);
    q('[data-pr="fee"]').textContent = yuan(c.fee) + '（10%）';
    q('[data-pr="take"]').textContent = yuan(c.take);
    q('[data-pr="delta"]').textContent = c.delta;
    const pe = q('[data-pr="perr"]'); pe.textContent = c.priceErr; pe.hidden = !c.priceErr;
    const te = q('[data-pr="terr"]'); if (te) { te.textContent = c.teamErr; te.hidden = !c.teamErr; te.parentElement.classList.toggle('er', !!c.teamErr); }
    const st = q('[data-tt-stepper="pr-price"] .num'); if (st) st.textContent = S.pr.price;
    const btn = q('[data-ttact="pr-confirm"]'); if (btn) btn.toggleAttribute('data-blocked', !c.ok);
  }
  P.page({
    id: 'topic-pricing', title: '确认终价', area: '主题', route: '/pages/topic/pricing/index',
    states: ['normal', 'loading', 'error', 'missing-param', 'submitting', 'saved'],
    nav: { title: '' },
    render: ({ state }) => {
      const head = '<div class="lt">确认终价</div>';
      if (state === 'loading') return head + `<div class="pad gap12"><div class="sk" style="height:130px;border-radius:22px"></div><div class="sk" style="height:180px;border-radius:22px"></div></div>`;
      if (state === 'error') return head + ui.error({ title: '定价信息加载失败', detail: '网络异常，请稍后重试' });
      if (state === 'missing-param') return head + ui.empty({ icon: 'info', title: '缺少主题信息', detail: '这个定价链接缺少主题参数', action: { label: '返回', on: { back: '' } } });
      const p = S.pr; const c = prCalc();
      const saved = state === 'saved'; const busy = state === 'submitting';
      const dis = saved || busy ? ' disabled' : '';
      const cost = p.mode === 0 && !saved ? `<div class="topic-template-pr-card topic-template-insert"><div class="tt">带队成本</div><div class="topic-template-pr-fields"><div><label>本团带队总成本</label><input type="number" inputmode="decimal" data-ttin="pr-cost" value="${esc(p.leadCost)}" placeholder="0"${dis}></div><div class="${c.teamErr ? 'er' : ''}"><label>成团人数<i>*</i></label><input type="number" data-ttin="pr-team" value="${esc(p.teamSize)}" placeholder="0"${dis}><div class="topic-template-pr-err" data-pr="terr"${c.teamErr ? '' : ' hidden'}>${c.teamErr}</div></div></div><button class="btn secondary" data-ttact="pr-recalc"${dis}>重新计算地板</button></div>` : '';
      return `${head}<div class="topic-template-pr-seg">${ui.seg(['有人带', '无人带'], p.mode)}</div>${cost}
        <div class="topic-template-pr-card topic-template-pr-floor"><span>最低价</span><b data-pr="floor">${yuan(c.floor)}.00</b></div>
        <div class="topic-template-pr-card"><div class="topic-template-pr-prow"><span class="tt" style="margin:0">你的终价</span><span class="topic-template-pr-final" data-pr="final">${yuan(p.price)}.00</span></div>
          <div class="topic-template-pr-stp"><input class="topic-template-pr-range" type="range" data-ttin="pr-range" data-pr="range" min="${Math.min(c.floor, p.price)}" max="${c.max}" step="1" value="${p.price}" aria-label="终价"${dis}>${saved || busy ? '' : tt.stepper(p.price, 0, 999, 'pr-price')}</div>
          <div class="topic-template-pr-rl"><span data-pr="floorl">地板 ${yuan(c.floor)}</span><span data-pr="max">最高 ${yuan(c.max)}</span></div>
          <div class="topic-template-pr-err" data-pr="perr"${c.priceErr ? '' : ' hidden'}>${c.priceErr}</div>
          <div class="topic-template-pr-fee"><div><span>平台服务费</span><span data-pr="fee">${yuan(c.fee)}（10%）</span></div><div class="net"><span>预计到手</span><span data-pr="take">${yuan(c.take)}</span></div></div>
          <div class="topic-template-pr-ref"><span>上海同类已开售均价 ¥${PR.reference}（${PR.samples} 个样本）</span><span data-pr="delta">${c.delta}</span></div></div>
        <div class="topic-template-pr-card"><div class="tt">结算待处理</div>${PR.pending.map((r) => `<div class="topic-template-pr-pend"><div><span style="color:var(--ink)">${esc(r.name)}</span><b>${r.money}</b></div><span>${esc(r.reason)}</span></div>`).join('')}</div>
        <div class="topic-template-pr-card"><div class="tt">合作阵容</div>${PR.lineup.map((l, i) => `<div class="topic-template-pr-lu" role="button" aria-label="查看${esc(l.name)}的结算条款"${at({ push: 'topic-pricing-partner', params: { idx: i } })}><div class="tx"><b>${esc(l.name)}</b><span>${esc(l.termsText)}</span></div>${I('chev', 14)}</div>`).join('')}</div>
        <div class="topic-template-pr-acts">${saved ? `<div class="topic-template-pr-note ok">${I('check', 14)} 终价已确认，请等待开售审核</div>` : ''}
          ${saved ? `<button class="btn primary" style="opacity:.4" data-toast="终价已确认">确认终价并提交开售审核</button><div style="height:10px"></div><button class="btn secondary" data-push="project-detail">查看项目</button><div style="height:10px"></div><button class="btn secondary" data-state="normal">重新调整终价</button>`
            : `<button class="btn primary${busy ? ' busy' : ''}" data-ttact="pr-confirm">${busy ? '' : '确认终价并提交开售审核'}</button>`}</div>`;
    },
    bind: (root, ctx) => {
      const seg = root.querySelector('.topic-template-pr-seg .seg');
      if (seg && ctx.state !== 'saved' && ctx.state !== 'submitting') seg.querySelectorAll('button').forEach((b) => b.addEventListener('click', () => { if (S.pr.mode !== +b.dataset.p) { S.pr.mode = +b.dataset.p; setTimeout(() => rerender(ctx.state), 280); } }));
      root.querySelectorAll('.topic-template-pr-seg button').forEach((b) => b.setAttribute('data-ttact', 'pr-mode'));
      root.addEventListener('tt-change', (e) => { if (e.detail.key === 'pr-price') { S.pr.price = e.detail.value; prUpdate(root); } });
      if (ctx.state === 'submitting') setTimeout(() => { if (root.isConnected && topScreen() === root) P.nav.setState('saved'); }, 1300);
    },
  });

  /* ======================================================================
     topic-pricing-partner · /pages/topic/pricing/partner/index
     ====================================================================== */
  const PARTNER = [
    { name: '外滩夜行俱乐部', toType: 'club', shareMode: 1, shareRate: 20, items: [{ block: true, v: '专注城市夜行与老建筑导览的俱乐部，每周两场带队活动。' }, { k: '主理人', v: '阿柚' }, { k: '所在城市', v: '上海' }, { k: '俱乐部类型', v: '城市探索' }, { k: '成员数', v: '26 人' }, { k: '等级', v: 'Lv.3 活跃俱乐部' }] },
    { name: '老码头咖啡', toType: 'merchant', shareMode: 2, fixedFee: 15, items: [{ block: true, v: '外滩边上的烘焙工坊，可承接 20 人以内的小团。' }, { k: '品类', v: '咖啡 · 烘焙' }, { k: '可容纳', v: '20 人' }, { k: '适合路线', v: '城市定向 · 自由探索' }, { k: '可承接时段', v: '每天 10:00–18:00' }, { k: '收费方式', v: '收费承接' }, { k: '营业时间', v: '09:00–21:00' }, { k: '门店地址', v: '中山东二路 1 号', link: true }] },
    { name: '思南书局', toType: 'merchant', shareMode: 0, items: [{ k: '品类', v: '书店 · 文创' }, { k: '可容纳', v: '12 人' }, { k: '收费方式', v: '免费承接' }, { k: '合作诉求', v: '希望带来更多年轻读者' }, { k: '门店地址', v: '复兴中路 505 号', link: true }] },
  ];
  const partnerOf = (params) => PARTNER[Math.max(0, Math.min(PARTNER.length - 1, Number(params && params.idx) || 0))];
  P.page({
    id: 'topic-pricing-partner', title: '合作方', area: '主题', route: '/pages/topic/pricing/partner/index',
    states: ['normal', 'loading', 'error', 'missing-param'],
    nav: ({ params }) => ({ title: partnerOf(params).toType === 'club' ? '合作俱乐部' : '承接商家' }),
    sheets: { profile: ({ params }) => { const pt = partnerOf(params); return `<h4>${esc(pt.name)}</h4><div class="topic-template-tpd-sh">${pt.items.map((it) => it.block ? `<p class="topic-template-pr-desc">${esc(it.v)}</p>` : `<div class="topic-template-pr-kv"><span>${esc(it.k)}</span><span>${esc(it.v)}</span></div>`).join('')}<div style="height:12px"></div></div>`; } },
    render: ({ state, params }) => {
      if (state === 'missing-param') return ui.empty({ icon: 'info', title: '合作链接已失效', detail: '', action: { label: '返回上一页', on: { back: '' } } });
      if (state === 'error') return ui.error({ title: '合作信息加载失败', detail: '合作条款加载失败，请重试。' });
      const pt = partnerOf(params);
      const top = state === 'loading' ? `<div class="topic-template-pr-card" aria-label="合作信息加载中"><div class="sk" style="height:26px;width:60%"></div><div style="height:12px"></div><div class="sk" style="height:14px"></div><div style="height:8px"></div><div class="sk" style="height:14px;width:80%"></div></div>`
        : `<div class="topic-template-pr-card"><div class="topic-template-pr-name"><b>${esc(pt.name)}</b><button class="topic-template-pr-view" aria-label="查看${esc(pt.name)}完整主页"${at(pt.toType === 'club' ? { push: 'club-detail', params: { id: 'c1' } } : { sheet: 'profile' })}>查看 ${I('chev', 13)}</button></div>${pt.items.length ? pt.items.map((it) => it.block ? `<div class="topic-template-pr-desc">${esc(it.v)}</div>` : `<div class="topic-template-pr-kv${it.link ? ' link' : ''}"${it.link ? at({ push: 'poi-detail', params: { name: pt.name } }) + ' role="button"' : ''}><span>${esc(it.k)}</span><span>${esc(it.v)}${it.link ? ' ›' : ''}</span></div>`).join('') : '<div class="topic-template-pr-desc">暂无档案</div>'}</div>`;
      const mode = pt.shareMode === 1 ? '分成型' : pt.shareMode === 2 ? '固定型' : '引流型';
      const foot = pt.shareMode === 1 ? '开售后条款锁定，按实际票款分成结算' : pt.shareMode === 2 ? '开售后条款锁定，按实际核销人数结算' : '开售后阵容锁定，引流型合作不产生现金分成';
      const price = S.pr.price; const fee = Math.round(price * PR.rate * 100) / 100;
      const partnerCut = pt.shareMode === 1 ? Math.round((price - fee) * pt.shareRate) / 100 : pt.shareMode === 2 ? pt.fixedFee : 0;
      const host = Math.max(0, price - fee - partnerCut);
      const parts = [['平台服务费', fee, '#8E8E93'], [pt.name, partnerCut, '#FF9F0A'], ['主办方', host, '#30D158']].filter((x) => x[1] > 0);
      return `${top}<div class="group-title">合作条款</div><div class="topic-template-pr-card" style="padding-top:4px;padding-bottom:4px">
        <div class="topic-template-pr-kv" style="border-top:0"><span>结算方式</span><span>${mode}</span></div>
        ${pt.shareMode === 1 ? `<div class="topic-template-pr-kv"><span>分成比例</span><span>${pt.shareRate}%</span></div>` : ''}
        ${pt.shareMode === 2 ? `<div class="topic-template-pr-kv"><span>固定合作费</span><span>${yuan(pt.fixedFee)}/人</span></div>` : ''}
        <div class="topic-template-pr-kv"><span>锁定时间</span><span>开售即锁定</span></div></div><div class="group-foot">${foot}</div>
        <div class="group-title">分账预览 · 按终价 ${yuan(price)}</div><div class="topic-template-pr-card"><div class="between small muted"><span>每卖出 1 份</span><span>怎么分</span></div>
        <div class="topic-template-pr-bar">${parts.map((x) => `<div style="flex:${x[1]};background:${x[2]}">${Math.round((x[1] / price) * 100)}%</div>`).join('')}</div>
        <div class="topic-template-pr-legend">${parts.map((x) => `<div><i style="background:${x[2]}"></i>${esc(x[0])}<span>${yuan(x[1])}</span></div>`).join('')}</div>
        <div style="height:12px"></div><button class="btn secondary small" style="width:100%" data-back>回到定价调整终价</button></div><div style="height:40px"></div>`;
    },
  });

  /* ======================================================================
     topic-merchant-info · /pages/topic/merchantinfo/merchantinfo
     ====================================================================== */
  const MI_STATE = {
    normal: { cls: '', text: '待接受邀请', sub: '主办方邀请你承接「第二章 · 消失的钟楼」' },
    done: { cls: 'ok', text: '承接中', sub: '玩家可到店核销' },
    closed: { cls: 'mute', text: '已拒绝邀请', sub: '可随时重新申请承接其他章节' },
    rejected: { cls: 'bad', text: '未通过', sub: '门店照片与承接说明不一致，请补充现场照片后重新提交' },
  };
  function miSheetChapters() {
    const ch = D.chapters.map((c, i) => `<div class="topic-template-mi-opt${S.mi.chapter === i ? ' on' : ''}" role="button" data-ttact="mi-ch" data-i="${i}" aria-label="选择 ${esc(c.title)}"><b>${esc(c.title)}</b><span>适合店铺：${['书店 · 文创', '茶室 · 咖啡', '餐饮 · 酒店'][i]}</span><span>权益示例：${['到店送书签', '免费续一壶茶', '甜品 8 折'][i]}</span><span>最低交付要求：每日可接待 ${[6, 10, 8][i]} 人次</span></div>`).join('');
    const tp = D.games.slice(0, 4).map((g) => `<div class="topic-template-mi-opt${S.mi.tpl === g.id ? ' on' : ''}" role="button" data-ttact="mi-tpl" data-id="${g.id}" aria-label="选择玩法 ${esc(g.title)}"><b>${esc(g.title)}</b><span>${esc(g.sub)} · ${g.mins} 分钟</span></div>`).join('');
    return `<h4>申请承接章节</h4><div class="topic-template-tpd-sh topic-template-mi-pick"><div class="topic-template-tpd-sph">选择章节</div>${ch}<div class="topic-template-tpd-sph">选择玩法模板</div>${tp}<div style="height:8px"></div><button class="btn primary" data-ttact="mi-next"${S.mi.tpl ? '' : ' disabled'}>下一步 · 填报名</button></div>`;
  }
  P.page({
    id: 'topic-merchant-info', title: '主题', area: '主题', route: '/pages/topic/merchantinfo/merchantinfo',
    states: ['normal', 'loading', 'error', 'missing-param', 'signed-out', 'no-permission', 'done', 'closed', 'rejected'],
    nav: ({ state }) => (['normal', 'done', 'closed', 'rejected', 'loading'].includes(state)
      ? { clear: true, title: '', right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '分享主题', sheet: 'share' }, { t: '联系主办', push: 'im-chat' }, { t: '查看玩家主题页', push: 'topic-detail' }, { t: '举报', destructive: true, push: 'report' }] } } }] }
      : { title: '' }),
    sheets: {
      pick: () => miSheetChapters(),
      rules: () => `<h4>玩法规则</h4><div class="topic-template-tpd-sh"><p class="topic-template-tpd-p" style="font-size:13px">玩家到店出示门票，你在「扫码核销」里扫一下即可完成核销。每核销 1 人次，按合作条款结算。</p><div class="topic-template-tpd-inc"><b>退出与暂停规则</b><div>场次开始前 3 天可申请退出</div><div>开始后不能退出或暂停</div><div>紧急情况请联系客服</div></div><div style="height:14px"></div><button class="btn secondary" data-close>知道了</button></div>`,
      qr: () => `<h4>本站打卡码</h4><div class="topic-template-tpd-sh" style="text-align:center"><div class="topic-template-mi-qr">${I('qr', 150)}</div><p class="topic-template-tpd-snote" style="margin:0 0 14px">长期有效，可保存后张贴</p><button class="btn primary" data-toast="已保存到相册">保存到相册</button></div>`,
      progress: ({ state }) => { const rows = state === 'done' ? [['报名已提交', 'done', '12月1日'], ['审核通过', 'done', '12月3日'], ['开始接待', 'now', '12月13日'], ['结束', '', '12月31日']] : state === 'rejected' ? [['报名已提交', 'done', '12月1日'], ['审核未通过', 'bad', '12月2日'], ['开始接待', '', '—']] : [['主办方发出邀请', 'done', '12月9日'], ['等你接受', 'now', '进行中'], ['开始接待', '', '待定'], ['结束', '', '待定']]; return `<h4>承接进度</h4><div class="topic-template-tpd-sh"><div class="topic-template-mi-steps">${rows.map((r) => `<div class="${r[1]}"><i></i><b>${r[0]}</b><span>${r[2]}</span></div>`).join('')}</div></div>`; },
      chapter: () => { const c = D.chapters[1]; return `<h4>${esc(c.title)}</h4><div class="topic-template-tpd-sh"><div class="topic-template-tpd-sph" style="margin-top:0">本章剧情</div><p class="topic-template-tpd-p" style="font-size:13px">${esc(c.story)}</p><div class="topic-template-tpd-sph">这一站玩什么</div><div class="topic-template-tpd-inc" style="margin-top:0"><b>${esc(c.nodes[0].game)}</b><div>玩家在上海音乐厅门口听一段旋律，说出曲名换线索卡</div><div>玩家可获得：探索值 +20</div></div><div style="height:14px"></div><button class="btn primary"${at({ push: 'template-detail', params: { id: 'g1' } })}>打开剧情与玩法</button></div>`; },
    },
    render: ({ state }) => {
      if (state === 'missing-param') return ui.empty({ icon: 'info', title: '链接已失效', detail: '缺少主题参数', action: { label: '返回上一页', on: { back: '' } } });
      if (state === 'signed-out') return ui.signedOut({ title: '登录后查看主题', detail: '登录后查看主办方发给你的承接邀请' });
      if (state === 'no-permission') return ui.noPermission({ title: '当前身份不能查看', detail: '这条承接邀请只对受邀商家开放', action: { label: '返回上一页', on: { back: '' } } });
      if (state === 'error') return ui.error({ title: '加载失败', detail: '主题信息暂时没取到，请稍后重试' });
      if (state === 'loading') return `<div class="sk" style="height:300px;margin-top:-106px;border-radius:0"></div><div class="pad gap12" style="margin-top:16px"><div class="sk" style="height:28px;width:70%"></div><div class="sk" style="height:16px;width:50%"></div><div class="sk" style="height:70px"></div><div class="sk" style="height:130px"></div></div>`;
      const T = D.topics[0]; const st = MI_STATE[state] || MI_STATE.normal; const c2 = D.chapters[1];
      const pending = state === 'normal'; const done = state === 'done';
      const qa = [['联系主办', 'bubble', { push: 'im-chat', params: { with: '城瘾官方' } }], ['玩法规则', 'doc', { sheet: 'rules' }], [done ? '扫码核销' : '打卡码', done ? 'camera' : 'qr', done ? { toast: '已打开扫码核销' } : { sheet: 'qr' }], ['更多', 'ellipsis', { asheet: { items: [{ t: '承接进度', sheet: 'progress' }, { t: '分润明细', push: 'income-detail' }, { t: '全部收益', push: 'earnings' }, { t: '退出承接', destructive: true, dialog: { title: '联系客服申请退出？', msg: '场次开始前 3 天可申请退出，开始后不能退出或暂停。', ok: '联系客服', then: { push: 'im-chat' } } }] } }]];
      const app = `<div class="topic-template-mi-box"><div class="mn">${esc(c2.title)} · ${esc(st.text)}</div><div class="mt">章节供给 · ¥8/核销人次</div>${pending ? '<div class="mt">票款由主办方收取；店铺如需结算，请联系主办方线下处理</div>' : ''}${done ? '<div class="mt">实际供给已生效 · 本期剩余 32 人次 · 最近确认 12月10日</div>' : ''}
        <div class="topic-template-mi-acts">${pending ? `<button class="btn primary small"${at({ dialog: { title: '接受合作邀请？', msg: '接受后按「章节供给 · ¥8/核销人次」结算，开售后条款锁定。', ok: '接受邀请', then: { state: 'done' } } })}>接受邀请</button><button class="btn secondary small"${at({ dialog: { title: '拒绝这条邀请？', msg: '拒绝后主办方会邀请其他商家承接本章。', ok: '拒绝邀请', danger: true, then: { state: 'closed' } } })}>拒绝邀请</button>`
          : done ? `<button class="btn secondary small"${at({ push: 'topic-merchant-apply', params: { edit: 1 } })}>填写实际供给</button><button class="btn secondary small" data-toggle="已暂停新售">暂停新售</button><button class="btn secondary small"${at({ dialog: { title: '退出供给？', msg: '退出后玩家将不能在本站核销权益。', ok: '退出供给', danger: true, then: { toast: '已提交退出申请' } } })}>退出供给</button>`
            : state === 'rejected' ? `<button class="btn primary small"${at({ push: 'topic-merchant-apply', params: { edit: 1 } })}>修改并重新提交</button>` : `<button class="btn secondary small" data-sheet="pick">申请承接其他章节</button>`}</div></div>`;
      const tpls = []; D.chapters.forEach((c) => c.nodes.forEach((n) => tpls.push({ n, g: D.games.find((g) => g.title === n.game) || D.games[0] })));
      const detail = `<div class="topic-template-tpd-h" style="margin-top:16px">${esc(T.title)}</div><p class="topic-template-tpd-p">${esc(T.sub)}</p><div class="topic-template-tpd-hr"></div>
        <div class="topic-template-tpd-h">节点介绍</div><div class="topic-template-mi-box" style="padding:4px 14px">${tpls.map((x) => `<div class="topic-template-mi-tpl" role="button"${at({ push: 'template-detail', params: { id: x.g.id } })}><img src="${x.g.cover}" alt=""><div style="flex:1;min-width:0"><b>${esc(x.g.title)}</b><span>${x.g.people}</span><span>${x.n.mins}分钟</span></div>${I('chev', 13)}</div>`).join('')}</div>
        <div class="topic-template-tpd-h">主题介绍</div><p class="topic-template-tpd-p">${esc(TD.story)}</p><div class="topic-template-tpd-inc"><b>活动内容</b><div>${D.chapters.length} 章 · ${T.nodes} 个站点 · 6 个玩法</div><div>语音导览</div><div>通关勋章</div><div>通关后可领一张优惠券</div></div>`;
      const guide = `<div class="topic-template-mi-guide">${D.chapters.map((c, i) => `<h6>${esc(c.title)}</h6><div class="gm"><span>${I('clock', 12)} 约 ${c.nodes.reduce((a, n) => a + n.mins, 0)} 分钟</span><span>${I('pin', 12)} ${c.nodes.length} 个节点</span><span>${I('people', 12)} ${c.nodes.length} 个玩法</span></div><p>${esc(c.story)}</p>${c.nodes.map((n, k) => `<div class="dv">第 ${i * 2 + k + 1} 站</div><img src="${TD.nodeImgs[n.id]}" alt="${esc(n.name)}" role="button"${at({ push: 'poi-detail', params: { id: n.id } })}><p style="margin-top:6px"><b style="color:var(--ink)">${esc(n.name)}</b> · ${esc(n.addr)}</p>`).join('')}`).join('')}</div>`;
      const primary = pending ? { t: '承接进度', on: { sheet: 'progress' } } : state === 'closed' ? { t: '申请承接', on: { sheet: 'pick' } } : state === 'rejected' ? { t: '修改并重新提交', on: { push: 'topic-merchant-apply', params: { edit: 1 } } } : { t: '去核销', on: { toast: '已打开扫码核销' } };
      return `<div class="topic-template-mi-hero" style="background-image:url(${T.cover})"><span class="topic-template-mi-status ${st.cls}"><i></i>${esc(st.text)}</span></div>
        <div class="topic-template-mi-head"><img src="${A('3d/star.png')}" alt=""><div style="flex:1;min-width:0"><b>${esc(T.title)}</b><div class="topic-template-mi-meta"><span>12月13日 – 12月31日</span><span class="k">${esc(st.sub)}</span></div><div class="topic-template-mi-meta"><span>${done ? '第 3 步 / 共 4 步' : '第 2 步 / 共 4 步'}</span><span>本场 ${done ? 42 : 0} 人</span></div></div></div>
        ${state === 'rejected' ? `<div class="topic-template-mi-reject"><b>未通过原因</b><p>${esc(st.sub)}</p></div>` : ''}
        <div class="topic-template-mi-qa">${qa.map((q) => `<button${at(q[2])} aria-label="${q[0]}"><span>${I(q[1], 22)}</span>${q[0]}</button>`).join('')}</div>
        <div class="topic-template-mi-sec"><div class="h">我的章节供给</div>${app}</div>
        <div class="topic-template-mi-sec"><div class="h">核销<button class="link" data-push="income-detail" aria-label="打开核销台账">台账</button></div><div class="topic-template-mi-metrics"><div><b>${done ? 6 : 0}</b><span>待我核销</span></div><div><b>${done ? 14 : 0}</b><span>我已核销</span></div><div><b>${done ? 42 : 0}</b><span>本场总人数</span></div></div></div>
        <div class="topic-template-mi-sec"><div class="h">${done ? '我承接的' : '邀请你承接'}</div><div class="topic-template-mi-assigned" role="button" data-sheet="chapter"><div class="cv" style="background-image:url(${TD.chapterImgs[1]})"></div><div class="bd"><small>当前承接章节</small><b>${esc(c2.title)}</b><div class="nd">${esc(c2.nodes[0].name)} · ${esc(c2.nodes[0].addr)}</div><div class="tl"><span>分润比例</span><span>¥8 / 核销人次</span></div></div></div></div>
        <div class="topic-template-mi-sec"><div class="h">主题内容</div></div>
        <div style="margin:0 16px">${tt.tabs(['详情', '任务向导'], 0, 'mitab')}</div>
        <div class="topic-template-tpd-pane">${ui.pane('mitab', 0, detail)}${ui.pane('mitab', 1, guide)}</div>
        ${tt.bar(`<button class="btn primary"${at(primary.on)}>${primary.t}</button>`)}`;
    },
  });

  /* ======================================================================
     topic-merchant-apply · /pages/topic/merchantapply/index
     ====================================================================== */
  const POIS = [{ name: '上海音乐厅', addr: '延安东路 523 号' }, { name: '音乐厅南广场', addr: '延安东路 523 号南侧' }, { name: '大世界茶室', addr: '西藏南路 1 号 2 楼' }];
  const SLOTS = ['全天', '10:00 至 18:00', '14:00 至 22:00', '18:00 至 23:00'];
  function maErrors() {
    const m = S.ma; const e = {};
    if (!m.address) e.address = '请选择承接地点';
    if (!m.rule.trim()) e.rule = '请填写承接说明';
    if (!m.photos.length) e.pic = '请上传至少 1 张现场照片';
    if (!m.start || !m.end) e.range = '请选择可配合日期';
    return e;
  }
  function maCal() {
    const m = S.ma; const days = []; const first = 2; // 2026-12-01 is a Tuesday
    for (let i = 0; i < first; i++) days.push('<i></i>');
    const a = m.calA; const b = m.calB;
    for (let d = 1; d <= 31; d++) {
      const cls = d < 11 ? 'dis' : (d === a || d === b) ? 'ed' : (a && b && d > a && d < b) ? 'in' : '';
      days.push(`<button class="${cls}" data-ttact="ma-day" data-d="${d}" aria-label="12月${d}日">${d}</button>`);
    }
    return `<h4>选择可配合日期</h4><div class="topic-template-tpd-sh topic-template-ma-calsh"><div class="topic-template-ma-calhd"><span>2026年12月</span><span class="small muted" data-tp="calsel">${a ? '12月' + a + '日' + (b ? ' 至 12月' + b + '日' : ' 起') : '先选开始日期'}</span></div>
      <div class="topic-template-ma-cal">${(P.lang() === 'en' ? ['S', 'M', 'T', 'W', 'T', 'F', 'S'] : ['日', '一', '二', '三', '四', '五', '六']).map((w) => `<span>${w}</span>`).join('')}${days.join('')}</div><div style="height:14px"></div><button class="btn primary" data-ttact="ma-range-ok"${a && b ? '' : ' disabled'}>确定</button></div>`;
  }
  P.page({
    id: 'topic-merchant-apply', title: '商家报名', area: '主题', route: '/pages/topic/merchantapply/index',
    states: ['normal', 'loading', 'error', 'signed-out', 'not-merchant', 'missing-param', 'submitting', 'success', 'review'],
    nav: ({ state, params }) => ({ title: state === 'success' ? '提交成功' : state === 'review' ? '修改已保存' : (params && params.edit ? '修改报名' : '商家报名') }),
    sheets: {
      poi: () => `<h4>选择承接地点</h4>${POIS.map((p) => `<div class="opt" data-ttact="ma-poi" data-name="${esc(p.name)}"><span class="ic">${I('pin', 20)}</span><div><b>${esc(p.name)}</b><span>${esc(p.addr)}</span></div></div>`).join('')}<div style="height:8px"></div>`,
      cal: () => maCal(),
      time: () => `<h4>可配合时间</h4>${SLOTS.map((s) => `<div class="opt" data-ttact="ma-slot" data-v="${s}"><span class="ic">${I('clock', 20)}</span><div><b>${s}</b><span>${s === '全天' ? '营业时间内均可接待' : '每日固定时段'}</span></div>${S.ma.time === s ? I('check', 18) : ''}</div>`).join('')}<div style="height:8px"></div>`,
    },
    render: ({ state, params }) => {
      if (state === 'loading') return `<div class="pad gap12">${'<div class="sk" style="height:92px;border-radius:16px"></div>'.repeat(4)}</div>`;
      if (state === 'error') return ui.error({ title: '报名信息加载失败', detail: '网络开小差了，请稍后重试' });
      if (state === 'signed-out') return ui.signedOut({ title: '登录后填写报名', detail: '登录商家账号后即可报名承接章节' });
      if (state === 'missing-param') return ui.empty({ icon: 'info', title: '链接已失效', detail: '缺少承接章节参数', action: { label: '返回', on: { back: '' } } });
      if (state === 'not-merchant') return `<div class="state-box"><span class="ico">${I('store', 26)}</span><b>当前身份不能提交商家报名</b><p>成为城瘾商家后，才能承接主题章节、接待玩家到店</p><button class="btn primary" data-push="merchant-intro">了解成为商家</button></div>`;
      const T = D.topics[0]; const c2 = D.chapters[1]; const node = c2.nodes[0];
      if (state === 'success' || state === 'review') {
        const edit = state === 'review';
        return `<div class="topic-template-ma-succ"><span class="ic">${I('check', 36)}</span><b>${edit ? '修改已保存' : '报名已提交'}</b><p>${edit ? '已重新提交审核' : '主理人确认后生效，预计 1–3 天'}</p><div class="cd"><b>${esc(T.title)}</b><div><span>${esc(c2.title)}</span><span>${esc(node.name)}</span></div></div></div>
          <div class="pad gap12"><button class="btn primary"${at({ push: 'topic-merchant-info', pstate: edit ? 'normal' : 'normal' })}>查看承接进度</button>${edit ? '<button class="btn secondary" data-push="my-projects">返回商家首页</button>' : ''}</div>`;
      }
      const m = S.ma; const busy = state === 'submitting'; const er = m.touched ? maErrors() : {};
      const edit = params && params.edit;
      const dis = busy ? ' disabled' : '';
      return `<div class="topic-template-ma-target"><small>承接标的</small><b>${esc(node.name)}</b><span>${esc(T.title)} · ${esc(c2.title)}</span></div>
        <div class="topic-template-ma-gt" style="margin-top:4px">你的门店</div>
        <div class="topic-template-ma-shop" role="button"${at({ push: 'poi-detail', params: { name: '大世界茶室' } })}><img src="${C('topic-fe-tea')}" alt=""><div><div class="tm">营业时间 10:00–22:00</div><b>大世界茶室</b><div class="ad">西藏南路 1 号 2 楼</div></div></div>
        <div class="topic-template-ma-card"><div class="topic-template-ma-row${er.address ? ' err' : ''}" role="button" data-sheet="poi"><div class="k">承接地点<i>*</i></div><div class="v${m.address ? '' : ' ph'}">${esc(m.address || '点击选择承接地点')}${I('chev', 13)}</div>${er.address ? `<div class="er">${er.address}</div>` : ''}</div></div>
        <div class="topic-template-ma-card"><div class="topic-template-ma-row${er.rule ? ' err' : ''}" style="cursor:text"><div class="k">承接说明<i>*</i></div><textarea data-ttin="ma-rule" maxlength="500" placeholder="填写可用空间、接待安全条件、拍摄许可、现场可配置物料" aria-label="承接说明"${dis}>${esc(m.rule)}</textarea><div class="cnt" data-tp="cnt">${m.rule.length}/500</div>${er.rule ? `<div class="er">${er.rule}</div>` : ''}</div></div>
        <div class="topic-template-ma-card"><div class="topic-template-ma-row${er.pic ? ' err' : ''}" style="cursor:default"><div class="k">承接图片<i>*</i></div><div data-tp="pics">${maPics()}</div>${er.pic ? `<div class="er">${er.pic}</div>` : ''}</div></div>
        <div class="topic-template-ma-gt">可配合的时间</div>
        <div class="topic-template-ma-card"><div class="topic-template-ma-row${er.range ? ' err' : ''}" role="button" data-sheet="cal" aria-label="选择可配合日期区间"><div class="k">可配合日期<i>*</i></div><div class="v${m.start ? '' : ' ph'}">${m.start ? m.start + '  至  ' + m.end : '点击选择日期区间'}${I('calendar', 16)}</div>${er.range ? `<div class="er">${er.range}</div>` : ''}</div>
          <div class="topic-template-ma-row" role="button" data-sheet="time"><div class="k">每日可接待时段<em>选填</em></div><div class="v${m.time ? '' : ' ph'}">${m.time || '点击选择时段'}${I('chev', 13)}</div></div>
          <div class="topic-template-ma-row" style="cursor:text"><div class="k">限定人数</div><input type="number" data-ttin="ma-limit" value="${esc(m.limit)}" placeholder="不填则不限" aria-label="限定人数"${dis}></div></div>
        ${tt.bar(`<button class="btn primary${busy ? ' busy' : ''}" data-ttact="ma-submit">${busy ? '' : (edit ? '保存修改' : '提交报名')}</button>`)}`;
    },
    bind: (root, ctx) => {
      if (ctx.state === 'submitting') setTimeout(() => { if (root.isConnected && topScreen() === root) P.nav.setState(ctx.params && ctx.params.edit ? 'review' : 'success'); }, 1300);
    },
  });
  function maPics() {
    const m = S.ma;
    if (!m.photos.length) return `<div class="topic-template-ma-up" role="button" data-ttact="ma-add" aria-label="上传现场照片">${I('plus', 18)}<span>上传现场照片</span><small>${P.lang() === 'en' ? '5:3 landscape, 1–9 photos' : '5:3 横图，1–9 张'}</small></div>`;
    return `<div class="topic-template-ma-grid">${m.photos.map((p, i) => `<div style="background-image:url(${p})" class="${m.justAdded === i ? 'topic-template-insert' : ''}"><button class="del" data-ttact="ma-del" data-i="${i}" aria-label="删除场地照片 ${i + 1}">${I('xmark', 10)}</button></div>`).join('')}${m.photos.length < 9 ? `<div role="button" data-ttact="ma-add" aria-label="添加场地照片">${I('plus', 22)}<span>添加照片</span></div>` : ''}</div>`;
  }

  /* ======================================================================
     global delegated behaviour (screens + sheets)
     ====================================================================== */
  const PHOTO_POOL = [C('topic-fe-tea'), C('topic-fe-craft'), C('topic-fe-coffee'), C('topic-fe-style'), C('topic-old-movie')];
  function rerender(state) { const sc = topScreen(); const y = sc ? sc.scrollTop : 0; P.nav.setState(state); const n = topScreen(); if (n) n.scrollTop = y; }
  function closeThen(fn) { P.closeOverlays(); setTimeout(fn, 320); }
  document.addEventListener('click', (e) => {
    const el = e.target.closest('[data-ttact]');
    if (!el || el.hasAttribute('disabled')) return;
    const act = el.dataset.ttact;
    const screen = el.closest('.screen');
    const sheet = el.closest('#sheet');
    switch (act) {
      /* topic-detail */
      case 'tp-go-detail': { const s2 = screen.querySelector('#tp-s2'); if (s2) screen.scrollTo({ top: s2.offsetTop - 40, behavior: reduced() ? 'auto' : 'smooth' }); break; }
      case 'tp-fav': { S.fav[el.dataset.id] = el.classList.contains('on'); break; }
      case 'tp-chap': { el.classList.toggle('is-open'); el.setAttribute('aria-expanded', String(el.classList.contains('is-open'))); break; }
      case 'tp-story': { if (tt.flip) tt.flip(el, +el.dataset.i || 0); else el.classList.toggle('is-open'); break; }
      case 'tp-fan': {
        const hit = e && e.target && e.target.closest ? e.target.closest('.topic-template-tpd-fan > div') : null;
        const front = el.querySelector('.p0');
        if (tt.flip && (!hit || hit === front) && front) { tt.flip(front, +front.dataset.i || 0); break; }
        const cs = [...el.children]; const steps = hit ? ((3 - +hit.className.replace('p', '')) % 3) : 1;
        for (let k = 0; k < steps; k++) cs.forEach((c) => { const n = (+c.className.replace('p', '') + 2) % 3; c.className = 'p' + n; });
        break;
      }
      case 'tp-spoiler': { const t = el.querySelector('.bl').textContent; const d = document.createElement('div'); d.className = 'bd topic-template-insert'; d.textContent = t; el.replaceWith(d); break; }
      case 'tp-photo': { S.photoSrc = el.dataset.src; const im = document.querySelector('#sheet [data-tp-photo]'); if (im) im.src = el.dataset.src; break; }
      case 'tp-more-reviews': {
        const box = screen.querySelector('[data-tp-reviews]');
        if (el.dataset.open) { box.querySelectorAll('[data-more]').forEach((x) => x.remove()); delete el.dataset.open; el.textContent = '查看全部 ' + (TD.reviews.length + TD.moreReviews.length + 17) + ' 条评价'; break; }
        el.textContent = '加载中…';
        setTimeout(() => { box.insertAdjacentHTML('beforeend', TD.moreReviews.map((r) => TD._reviewItem(r).replace('class="topic-template-tpd-rvi', 'data-more class="topic-template-tpd-rvi')).join('')); el.dataset.open = '1'; el.textContent = '收起部分评价'; }, 500);
        break;
      }
      case 'buy-opt': { S.buy.opt = +el.dataset.i; refreshBuy(); break; }
      case 'sess-day': { S.sess.day = +el.dataset.i; refreshSess(); break; }
      case 'sess-ticket': { if (el.classList.contains('off')) { P.toast('该票种已售罄'); break; } S.sess.ticket = el.dataset.id; refreshSess(); break; }
      case 'sess-next': { const k = TD.tickets.find((x) => x.id === S.sess.ticket); const T = topicOf(currentParams()); closeThen(() => P.nav.push('checkout', { topic: T.id, ticket: k && k.name, qty: S.sess.qty, day: TD.days[S.sess.day].day })); break; }
      case 'ck-consent': { S.ck.consent = !S.ck.consent; el.classList.toggle('on', S.ck.consent); el.classList.remove('alert'); el.setAttribute('aria-checked', String(S.ck.consent)); sheet.querySelector('[data-tp="consenterr"]').hidden = true; break; }
      case 'ck-phone': { if (ckPhone()) P.toast('手机号已绑定'); else LK.hosts.checkout.open(); break; }
      case 'ck-promo': {
        const err = sheet.querySelector('[data-tp="promoerr"]');
        if (S.ck.promoOk) { S.ck.promoOk = false; S.ck.promo = ''; sheet.querySelector('[data-ttin="ck-promo"]').value = ''; err.hidden = true; refreshCk(); break; }
        if (!S.ck.promo.trim()) { err.textContent = '请输入优惠码'; err.hidden = false; break; }
        el.textContent = '核验中…';
        setTimeout(() => { if (/^CHENGYIN/i.test(S.ck.promo.trim())) { S.ck.promoOk = true; err.hidden = true; P.toast('已减免 ¥10'); } else { err.textContent = '优惠码无效或已使用（试试 CHENGYIN10）'; err.hidden = false; } refreshCk(); }, 600);
        break;
      }
      case 'ck-pay': {
        if (LK.owned) { closeThen(() => P.nav.push('play-session', { topic: topicOf(currentParams()).id })); break; }
        if (!ckPhone()) { P.toast('请先绑定手机号'); break; }
        if (!S.ck.consent) { sheet.querySelector('[data-tp="consenterr"]').hidden = false; sheet.querySelector('.topic-template-tpd-consent').classList.add('alert'); break; }
        el.classList.add('busy'); el.textContent = '';
        setTimeout(() => { el.classList.remove('busy'); closeThen(() => P.nav.push('checkout-success', { topic: topicOf(currentParams()).id })); }, 900);
        break;
      }
      case 'vote-star': { S.vote.star = +el.dataset.i; sheet.querySelectorAll('[data-ttact="vote-star"]').forEach((b) => b.classList.toggle('on', +b.dataset.i <= S.vote.star)); voteBtn(sheet); break; }
      case 'vote-add': { S.vote.photos.push(el.dataset.src); S.vote.justAdded = S.vote.photos.length - 1; sheet.querySelector('[data-tp="pics"]').innerHTML = votePics(); break; }
      case 'vote-del': { const tile = el.parentElement; tile.classList.add('topic-template-out'); S.vote.photos.splice(+el.dataset.i, 1); S.vote.justAdded = -1; setTimeout(() => { const p = sheet.querySelector('[data-tp="pics"]'); if (p) p.innerHTML = votePics(); }, reduced() ? 0 : 220); break; }
      case 'vote-submit': { el.classList.add('busy'); setTimeout(() => { S.vote = { star: -1, text: '', photos: [] }; P.closeOverlays(); P.toast('评价成功'); }, 900); break; }
      case 'prep-tick': {
        const i = +el.dataset.i; S.prep[i] = !S.prep[i]; el.classList.toggle('on', S.prep[i]); el.setAttribute('aria-checked', String(S.prep[i]));
        const b = sheet.querySelector('[data-ttact="prep-start"]'); b.toggleAttribute('disabled', S.prepMode === 'prep-night' || S.prepRefused || !S.prep.every(Boolean));
        // keep the page row in step (还有 n 项未勾选 ↔ 已全部勾选)
        const sc = topScreen(); const row = sc && sc.querySelector('[data-tp-preprow]');
        if (row && S.prepMode !== 'prep-night') { const p = prepInfo(); row.querySelector('[data-tp-preptx]').textContent = p.text; row.setAttribute('aria-label', p.text); row.classList.toggle('tp-prep-ok', !!p.ok); const ic = row.querySelector('svg'); if (ic) ic.outerHTML = I(p.icon, 20); }
        break;
      }
      case 'prep-start': {
        // 安全预检 (POST /api/orient/safety/check): refused → neutral note, stay on the sheet
        el.classList.add('busy'); el.setAttribute('disabled', '');
        setTimeout(() => {
          el.classList.remove('busy');
          if (S.prepSt === 'prep-refused') { S.prepRefused = true; const n = sheet.querySelector('[data-tp-prepnote]'); if (n) n.style.display = ''; return; }
          el.removeAttribute('disabled'); closeThen(() => P.nav.push('play-session', { topic: topicOf(currentParams()).id }));
        }, 700);
        break;
      }
      /* pricing */
      case 'pr-mode': break;
      case 'pr-recalc': { prUpdate(screen); P.toast('已按新成本重算最低价'); break; }
      case 'pr-confirm': {
        if (el.hasAttribute('data-blocked') || !prCalc().ok) { S.pr.touched = true; const c = prCalc(); P.toast(c.teamErr || c.priceErr); prUpdate(screen); break; }
        P.nav.setState('submitting'); break;
      }
      /* merchant-info */
      case 'mi-ch': { S.mi.chapter = +el.dataset.i; sheet.querySelectorAll('[data-ttact="mi-ch"]').forEach((x) => x.classList.toggle('on', x === el)); break; }
      case 'mi-tpl': { S.mi.tpl = el.dataset.id; sheet.querySelectorAll('[data-ttact="mi-tpl"]').forEach((x) => x.classList.toggle('on', x === el)); sheet.querySelector('[data-ttact="mi-next"]').removeAttribute('disabled'); break; }
      case 'mi-next': { closeThen(() => P.nav.push('topic-merchant-apply', { chapter: S.mi.chapter, tpl: S.mi.tpl })); break; }
      /* merchant-apply */
      case 'ma-poi': { S.ma.address = el.dataset.name; closeThen(() => rerender('normal')); break; }
      case 'ma-slot': { S.ma.time = el.dataset.v; closeThen(() => rerender('normal')); break; }
      case 'ma-day': {
        const d = +el.dataset.d; const m = S.ma;
        if (!m.calA || (m.calA && m.calB)) { m.calA = d; m.calB = null; } else if (d < m.calA) { m.calA = d; } else { m.calB = d; }
        const sh = document.querySelector('#sheet .topic-template-ma-calsh'); if (sh) sh.parentElement.innerHTML = '<div class="grab"></div>' + maCal();
        break;
      }
      case 'ma-range-ok': { S.ma.start = '2026-12-' + String(S.ma.calA).padStart(2, '0'); S.ma.end = '2026-12-' + String(S.ma.calB).padStart(2, '0'); closeThen(() => rerender('normal')); break; }
      case 'ma-add': { const m = S.ma; m.photos.push(PHOTO_POOL[m.photos.length % PHOTO_POOL.length]); m.justAdded = m.photos.length - 1; screen.querySelector('[data-tp="pics"]').innerHTML = maPics(); break; }
      case 'ma-del': { const tile = el.parentElement; tile.classList.add('topic-template-out'); S.ma.photos.splice(+el.dataset.i, 1); S.ma.justAdded = -1; setTimeout(() => { const p = screen.querySelector('[data-tp="pics"]'); if (p) p.innerHTML = maPics(); }, reduced() ? 0 : 220); break; }
      case 'ma-submit': {
        const er = maErrors();
        if (Object.keys(er).length) { S.ma.touched = true; rerender('normal'); P.toast(er[Object.keys(er)[0]]); break; }
        P.nav.setState('submitting'); break;
      }
      default: break;
    }
  });
  function voteBtn(sheet) { const b = sheet.querySelector('[data-ttact="vote-submit"]'); if (b) b.toggleAttribute('disabled', !(S.vote.star >= 0 && S.vote.text.trim())); }

  document.addEventListener('input', (e) => {
    const el = e.target.closest('[data-ttin]'); if (!el) return;
    const k = el.dataset.ttin; const v = el.value;
    const screen = el.closest('.screen');
    if (k === 'ck-name') S.ck.name = v;
    else if (k === 'ck-promo') S.ck.promo = v;
    else if (k === 'vote-text') { S.vote.text = v; voteBtn(el.closest('#sheet')); }
    else if (k === 'pr-cost') { S.pr.leadCost = v; prUpdate(screen); }
    else if (k === 'pr-team') { S.pr.teamSize = v; prUpdate(screen); }
    else if (k === 'pr-range') { S.pr.price = Number(v); prUpdate(screen); }
    else if (k === 'ma-rule') { S.ma.rule = v; const c = screen.querySelector('[data-tp="cnt"]'); if (c) c.textContent = v.length + '/500'; }
    else if (k === 'ma-limit') S.ma.limit = v;
  });
  document.addEventListener('tt-change', (e) => {
    const k = e.detail.key;
    if (k === 'tp-buy-qty') { S.buy.qty = e.detail.value; refreshBuy(); }
    else if (k === 'tp-sess-qty') { S.sess.qty = e.detail.value; refreshSess(); }
  });
})(window.Proto);
