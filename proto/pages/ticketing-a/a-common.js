/* ticketing-a lane — shared styles, sample data, the purchase store and delegated actions used by
   activity.js / checkout.js / market.js / participation.js. Everything is namespaced `.ticketing-a-*` /
   `P.ticketingA` so it never collides with other lanes. Sheets do not get a bind() call from the framework,
   so interactive sheet content (stepper, participant ticks, coupon radio, stars, payment sheet) is driven by
   one delegated click listener on `[data-ta]`. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const A = (P.ticketingA = P.ticketingA || {});

  /* ---------------- state labels ---------------- */
  const names = {
    'sold-out': '售罄', waitlist: '候补排队中', offered: '名额已保留', joined: '已报名', cancelled: '已取消', gate: '需入会',
    'missing-param': '缺参数', owner: '主办视角', 'submit-failed': '提交失败', unchecked: '未勾选同意', 'no-participant': '未选参与人',
    free: '免费票', nonrefundable: '不可退确认', already: '已报名过', merchant: '商家账号', claimed: '已领取', active: '已开通',
    'not-open': '未开放', refunding: '退款审核中', refunded: '已退款', 'refund-form': '填写退款', 'refund-rejected': '退款未通过',
    gift: '送给好友', code: '兑换码', requote: '报价失败', unknown: '结果确认中', privacy: '隐私授权', completed: '已完成',
    'participant-error': '参与人加载失败', max: '已选满', missions: '有任务',
  };
  Object.keys(names).forEach((k) => { if (!P.stateNames[k]) P.stateNames[k] = names[k]; });

  /* ---------------- icons ---------------- */
  P.icons['ta-minus'] = '<path stroke="currentColor" stroke-width="2.4" stroke-linecap="round" d="M5 12h14"/>';
  P.icons['ta-coupon'] = '<path fill="currentColor" d="M3 6.5A1.5 1.5 0 0 1 4.5 5h15A1.5 1.5 0 0 1 21 6.5V9a3 3 0 0 0 0 6v2.5a1.5 1.5 0 0 1-1.5 1.5h-15A1.5 1.5 0 0 1 3 17.5V15a3 3 0 0 0 0-6zM9 8.5a1.5 1.5 0 1 0 0 3 1.5 1.5 0 0 0 0-3m6 4a1.5 1.5 0 1 0 0 3 1.5 1.5 0 0 0 0-3M15.3 7.6 7.6 16.4l1.1.9 7.7-8.8z"/>';
  P.icons['ta-wechat'] = '<path fill="currentColor" d="M9.3 4C5.3 4 2 6.7 2 10c0 1.9 1.1 3.6 2.8 4.7L4.2 17l2.6-1.4c.8.2 1.6.4 2.5.4h.6a5.6 5.6 0 0 1-.3-1.8c0-3.3 3.1-5.9 7-5.9h.6C16.6 5.9 13.3 4 9.3 4M6.8 7.3a.9.9 0 1 1 0 1.8.9.9 0 0 1 0-1.8m5 0a.9.9 0 1 1 0 1.8.9.9 0 0 1 0-1.8m4.9 2.3c-3.3 0-6 2.2-6 5s2.7 5 6 5c.7 0 1.4-.1 2-.3l2.1 1.1-.5-1.9c1.5-.9 2.4-2.3 2.4-3.9 0-2.8-2.7-5-6-5m-2 2.4a.8.8 0 1 1 0 1.6.8.8 0 0 1 0-1.6m4 0a.8.8 0 1 1 0 1.6.8.8 0 0 1 0-1.6"/>';
  P.icons['ta-apple'] = '<path fill="currentColor" d="M16.4 12.6c0-2.4 2-3.6 2.1-3.7a4.5 4.5 0 0 0-3.5-1.9c-1.5-.2-2.9.9-3.7.9s-1.9-.9-3.2-.8A4.7 4.7 0 0 0 4.1 9.5c-1.7 2.9-.4 7.3 1.2 9.7.8 1.2 1.8 2.5 3 2.4 1.2 0 1.7-.8 3.1-.8s1.9.8 3.2.8 2.1-1.2 2.9-2.4a10 10 0 0 0 1.3-2.7 4.2 4.2 0 0 1-2.4-3.9M14 5.5A4.2 4.2 0 0 0 15 2.4a4.3 4.3 0 0 0-2.8 1.5 4 4 0 0 0-1 3 3.6 3.6 0 0 0 2.8-1.4"/>';
  P.icons['ta-points'] = '<circle cx="12" cy="12" r="9" fill="none" stroke="currentColor" stroke-width="2"/><path fill="currentColor" d="M9 7.5h4a3 3 0 0 1 0 6h-2V17H9zm2 2v2h2a1 1 0 0 0 0-2z"/>';

  /* ---------------- helpers ---------------- */
  A.money = (n) => '¥' + (Math.round(n * 100) / 100).toFixed(Math.round(n * 100) % 100 ? 2 : 0);
  A.money2 = (n) => '¥' + (Math.round(n * 100) / 100).toFixed(2);
  A.on = (o) => P.ui.attrs(o); // declarative framework attrs
  A.ta = (name, extra) => ` data-ta="${name}"${extra ? Object.entries(extra).map(([k, v]) => ` data-ta-${k}="${esc(v)}"`).join('') : ''}`;
  A.badge = (label, kind) => `<span class="ticketing-a-badge ${kind || ''}">${esc(label)}</span>`;
  A.initial = (name, i) => `<span class="ticketing-a-av" style="background:${['#5B6CF0', '#E8A23A', '#3FA37A', '#C0506A', '#4C8BD6', '#8A5CC9', '#B87A3D'][i % 7]}">${esc(String(name).slice(0, 1))}</span>`;
  A.topScreen = (id) => { const s = document.querySelectorAll('#stack .screen'); const el = s[s.length - 1]; return el && (!id || el.dataset.page === id) ? el : null; };
  A.sheetEl = () => document.getElementById('sheet');
  A.keep = false; // set before a flow-driven setState so the page keeps the buyer's choices
  A.flowState = (s) => { A.keep = true; P.nav.setState(s); A.keep = false; };
  A.after = (ms, fn) => setTimeout(fn, ms);

  /* ---------------- sample data ---------------- */
  const img = (n) => 'assets/' + n;
  A.people = [
    { id: 'u1', name: '阿柚' }, { id: 'u2', name: '林野' }, { id: 'u3', name: '小满' }, { id: 'u4', name: '北岛' },
    { id: 'u5', name: '橘子' }, { id: 'u6', name: '木木' }, { id: 'u7', name: 'Kiki' }, { id: 'u8', name: '老周' },
  ];
  A.activities = {
    a1: {
      id: 'a1', name: '外滩夜行', img: img('fe-night.jpg'), status: '报名中', date: '12月12日 周六 19:30 – 22:00', dateShort: '12月12日 19:30',
      category: '城市探索', address: '外滩源 · 圆明园路 169 号', meeting: '外滩源', joined: 18, topic: 't1', host: '阿柚', hostRole: '发起人 · 主理人',
      desc: '从外滩源出发，沿着老码头一路向南。夜里的外滩有另一套线索：门牌、灯牌、江面上的倒影。\n跟着 5 个节点完成一次城市夜行，终点有热饮。',
      templates: [{ id: 't1', name: '外滩夜行档案', meta: '5 个节点 · 约 2 小时', img: img('fe-night.jpg') }, { id: 't6', name: '城市相机', meta: '拍照玩法 · 2 小时', img: img('city-camera.jpg') }],
      tickets: [
        { id: 'std', name: '标准票', price: 68, left: 6, date: '12月12日 19:30', deadline: '12月12日 18:00', desc: '含夜行线索卡一套、终点热饮一杯。', people: [0, 1, 2] },
        { id: 'duo', name: '双人票', price: 128, left: 2, seats: 2, date: '12月12日 19:30', deadline: '12月12日 18:00', desc: '两人同行，含两套线索卡。', people: [3, 4] },
        { id: 'stu', name: '学生票', price: 48, left: 0, date: '12月12日 19:30', deadline: '12月12日 18:00', desc: '凭学生证入场核验。', people: [5, 6, 7] },
        { id: 'early', name: '早鸟票', price: 58, left: 4, date: '12月5日 19:30', deadline: '12月5日 18:00', passed: true, desc: '上一场的早鸟名额。', people: [] },
      ],
      rating: '4.8', comments: [
        { name: '小满', time: '12月6日', rating: 5, text: '第三个线索在老码头，找了好久，终点的热可可很加分。' },
        { name: '北岛', time: '11月29日', rating: 4, text: '路线节奏刚好，夜景很好拍。集合点稍微有点难找。' },
      ],
    },
    a2: {
      id: 'a2', name: '城市相机漫步', img: img('city-camera.jpg'), status: '报名中', date: '12月13日 周六 14:00 – 16:00', dateShort: '12月13日 14:00',
      category: '拍照玩法', address: '武康路 · 武康大楼', meeting: '武康大楼', joined: 9, topic: 't6', host: '苏州河摄影社', hostRole: '商家', shop: true,
      desc: '带上手机或胶片机，用一卷 24 张记住武康路。', templates: [{ id: 't6', name: '城市相机', meta: '拍照玩法 · 2 小时', img: img('city-camera.jpg') }],
      tickets: [{ id: 'free', name: '免费体验票', price: 0, left: 12, date: '12月13日 14:00', deadline: '12月13日 12:00', desc: '无需付费，到场核验即可。', people: [1, 2] }],
      rating: '4.6', comments: [],
    },
    a3: {
      id: 'a3', name: '寻宝猎人', img: img('treasure-hunter.jpg'), status: '报名中', date: '12月14日 周日 10:00 – 13:00', dateShort: '12月14日 10:00',
      category: '城市定向', address: '豫园 · 九曲桥', meeting: '九曲桥', joined: 31, topic: 't4', host: '寻味城市小队', hostRole: '发起人 · 主理人',
      desc: '在豫园周边找回失落的六件宝物。', templates: [{ id: 't4', name: '反预制人生实验', meta: '6 个节点 · 3 小时', img: img('treasure-hunter.jpg') }],
      tickets: [{ id: 'std', name: '标准票', price: 88, left: 12, date: '12月14日 10:00', deadline: '12月14日 08:00', desc: '含宝物图鉴一本。', people: [0, 3] }],
      rating: '4.9', comments: [{ name: '橘子', time: '12月1日', rating: 5, text: '谜题设计很用心。' }],
    },
  };
  A.act = (id) => A.activities[id] || A.activities.a1;
  A.participants = [
    { id: 'p1', name: '林野', phone: '13800000000' },
    { id: 'p2', name: '阿柚', phone: '13912345678' },
    { id: 'p3', name: '小满', phone: '13711112222' },
  ];
  A.coupons = [
    { id: 'c1', name: '满 60 减 10', off: 10, min: 60, until: '12月31日到期', scope: '全部活动可用' },
    { id: 'c2', name: '新人立减 15', off: 15, min: 0, until: '12月20日到期', scope: '首单可用' },
    { id: 'c3', name: '夜行专享 8 折', rate: 0.8, min: 0, until: '12月15日到期', scope: '仅限外滩夜行' },
    { id: 'c4', name: '满 200 减 30', off: 30, min: 200, until: '12月31日到期', scope: '全部活动可用' },
    { id: 'c5', name: '周末立减 5', off: 5, min: 0, until: '已过期', scope: '全部活动可用', expired: true },
  ];
  A.points = 320; // 100 积分 = ¥1

  /* ---------------- purchase store ---------------- */
  const S = (A.store = { aid: 'a1', tid: 'std', qty: 1, picked: ['p1'], coupon: null, promo: '', promoDraft: '', promoErr: '', promoBusy: false, usePoints: false, consent: true, rating: 0, reviewImgs: 0 });
  A.resetStore = (o) => Object.assign(S, { aid: 'a1', tid: 'std', qty: 1, picked: ['p1'], coupon: null, promo: '', promoDraft: '', promoErr: '', promoBusy: false, usePoints: false, consent: true }, o || {});
  A.ticket = () => { const a = A.act(S.aid); return a.tickets.find((t) => t.id === S.tid) || a.tickets[0]; };
  A.couponUsable = (c, sub) => !c.expired && sub >= (c.min || 0) && !(c.id === 'c3' && S.aid !== 'a1');
  A.couponOff = (c, sub) => (!c || !A.couponUsable(c, sub) ? 0 : c.rate ? Math.round(sub * (1 - c.rate) * 100) / 100 : Math.min(c.off, sub));
  A.quote = () => {
    const t = A.ticket();
    const sub = t.price * S.qty;
    const c = A.coupons.find((x) => x.id === S.coupon);
    const coupon = A.couponOff(c, sub);
    const promo = S.promo ? Math.min(8, Math.max(0, sub - coupon)) : 0;
    const after = Math.max(0, sub - coupon - promo);
    const pointsMoney = S.usePoints ? Math.min(A.points / 100, after) : 0;
    const total = Math.max(0, Math.round((after - pointsMoney) * 100) / 100);
    return { t, sub, coupon, promo, pointsMoney, pointsUsed: Math.round(pointsMoney * 100), total };
  };
  A.need = () => S.qty * (A.ticket().seats || 1);

  /* ---------------- styles ---------------- */
  const css = `
.ticketing-a-pad{padding:0 16px}
.ticketing-a-hero{position:relative;margin:0 16px;height:200px;border-radius:16px;overflow:hidden;background:center/cover var(--elev)}
.ticketing-a-hero::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.05) 20%,rgba(0,0,0,.78))}
.ticketing-a-hero .cp{position:absolute;left:16px;right:16px;bottom:14px;z-index:1;display:flex;flex-direction:column;gap:5px;align-items:flex-start}
.ticketing-a-hero .cp b{font:700 24px/1.2 var(--sysd)}
.ticketing-a-hero .cp span{font-size:13px;opacity:.86}
.ticketing-a-hero img{width:100%;height:100%;object-fit:cover;animation:taHero .9s var(--ease) both}
@keyframes taHero{from{transform:scale(1.14)}to{transform:none}}
.ticketing-a-badge{display:inline-flex;align-items:center;gap:4px;height:22px;padding:0 9px;border-radius:100px;font:600 12px var(--sys);background:rgba(48,209,88,.2);color:#5BE584}
.ticketing-a-badge.gray{background:rgba(255,255,255,.16);color:var(--ink)}.ticketing-a-badge.red{background:rgba(255,69,58,.2);color:#FF6961}
.ticketing-a-badge.orange{background:rgba(255,159,10,.2);color:#FFB340}.ticketing-a-badge.blue{background:rgba(10,132,255,.2);color:#64A8FF}
.ticketing-a-sec{margin:22px 16px 0}
.ticketing-a-sec>h3{margin:0 0 10px;font:700 17px var(--sysd)}
.ticketing-a-copy{color:var(--ink2);font-size:15px;line-height:1.6;white-space:pre-wrap;margin:0}
.ticketing-a-rows{background:var(--elev);border-radius:16px;overflow:hidden}
.ticketing-a-row{display:flex;justify-content:space-between;gap:14px;padding:13px 16px;font-size:15px;color:var(--ink2);position:relative;align-items:center}
.ticketing-a-row+.ticketing-a-row::before{content:"";position:absolute;left:16px;right:0;top:0;border-top:.5px solid var(--line)}
.ticketing-a-row>b{font-weight:400;color:var(--ink);text-align:right;min-width:0;display:flex;align-items:center;gap:4px;justify-content:flex-end}
.ticketing-a-row[data-push],.ticketing-a-row[data-asheet],.ticketing-a-row[data-sheet],.ticketing-a-row[data-ta],.ticketing-a-row[data-dialog],.ticketing-a-row[data-toast]{cursor:pointer}
.ticketing-a-row[data-push]:active,.ticketing-a-row[data-asheet]:active,.ticketing-a-row[data-sheet]:active,.ticketing-a-row[data-ta]:active{background:rgba(255,255,255,.06)}
.ticketing-a-row .chev{width:13px;height:13px;opacity:.45}
.ticketing-a-row.total{font-weight:600;color:var(--ink)}.ticketing-a-row.total>b{font:700 20px var(--sysd);font-variant-numeric:tabular-nums}
.ticketing-a-row .minus{color:#5BE584}.ticketing-a-row .strike{text-decoration:line-through;color:var(--ink3)}
.ticketing-a-row .off{color:var(--ink3)}
.ticketing-a-host{display:flex;align-items:center;gap:12px;padding:10px 0;cursor:pointer;border-radius:12px}
.ticketing-a-host:active{opacity:.78}
.ticketing-a-av{width:40px;height:40px;border-radius:50%;display:inline-grid;place-items:center;font:700 15px var(--sysd);color:#fff;flex:0 0 auto}
.ticketing-a-av.sm{width:34px;height:34px;font-size:13px}
.ticketing-a-people{display:flex;flex-wrap:wrap;gap:6px}
.ticketing-a-people>*{cursor:pointer;transition:transform .2s var(--spring);animation:taIn .5s var(--ease) both}
.ticketing-a-people>*:active{transform:scale(.92)}
@keyframes taIn{from{opacity:0;transform:translateX(24px)}to{opacity:1;transform:none}}
@keyframes taUp{from{opacity:0;transform:translateY(14px)}to{opacity:1;transform:none}}
.ticketing-a-node{display:flex;align-items:center;gap:12px;padding:10px;border-radius:16px;background:var(--elev);cursor:pointer;margin-bottom:10px;transition:transform .2s var(--spring)}
.ticketing-a-node:active{transform:scale(.98)}
.ticketing-a-node img{width:47px;height:47px;border-radius:8px;object-fit:cover}
.ticketing-a-node .tx{flex:1;min-width:0}.ticketing-a-node b{display:block;font-weight:600;font-size:15px}.ticketing-a-node span{font-size:12px;color:var(--ink3)}
.ticketing-a-tk{padding:14px 16px;border-radius:16px;background:var(--elev);border:1.5px solid transparent;margin-bottom:10px;cursor:pointer;transition:border-color .2s,transform .2s var(--spring),opacity .2s;animation:taUp .45s var(--ease) both}
.ticketing-a-tk:active{transform:scale(.985)}
.ticketing-a-tk.sel{border-color:#F8F8F8}
.ticketing-a-tk.off{opacity:.52}
.ticketing-a-tks.attention .ticketing-a-tk:not(.off){border-color:var(--red);animation:taShake .4s}
@keyframes taShake{20%,60%{transform:translateX(-5px)}40%,80%{transform:translateX(5px)}}
.ticketing-a-tk .hd{display:flex;justify-content:space-between;font:700 15px var(--sysd)}
.ticketing-a-tk .hd b{font-variant-numeric:tabular-nums}
.ticketing-a-tk .mt{font-size:12px;color:var(--ink2);margin-top:4px}
.ticketing-a-tk .more{display:flex;justify-content:space-between;align-items:center;min-height:36px;margin-top:4px;font-size:12px;color:var(--ink);background:none;border:0;width:100%;padding:0;cursor:pointer}
.ticketing-a-tk .more svg{transition:transform .3s var(--spring);opacity:.5}
.ticketing-a-tk.open .more svg{transform:rotate(180deg)}
.ticketing-a-tk .dt{display:none;border-top:.5px solid var(--line);padding-top:10px;font-size:12px;color:var(--ink2);line-height:1.6}
.ticketing-a-tk.open .dt{display:block;animation:taUp .3s var(--ease)}
.ticketing-a-tk .dt .ppl{display:flex;gap:12px;margin-top:8px}
.ticketing-a-tk .dt .ppl>div{display:flex;flex-direction:column;align-items:center;gap:4px;font-size:12px;width:44px;cursor:pointer}
.ticketing-a-score{display:flex;align-items:baseline;gap:6px}.ticketing-a-score b{font:750 28px var(--sysd);font-variant-numeric:tabular-nums}
.ticketing-a-cmt{padding:14px 16px;border-radius:16px;background:var(--elev);margin-top:10px;animation:taUp .4s var(--ease) both}
.ticketing-a-cmt .h{display:flex;justify-content:space-between;font-size:15px;font-weight:600}.ticketing-a-cmt .h span{font-weight:400;color:var(--ink3);font-size:12px}
.ticketing-a-stars{display:flex;gap:2px;color:#FFD60A;margin:4px 0}
.ticketing-a-cmt p{margin:0;color:var(--ink2);font-size:15px;line-height:1.55}
.ticketing-a-mini{font-size:13px;color:var(--ink3);text-align:center;padding:18px 0;border:.5px dashed var(--line);border-radius:12px}
.ticketing-a-bar{position:sticky;bottom:0;z-index:15;padding:12px 16px 30px;background:linear-gradient(rgba(0,0,0,0),var(--bg) 30%);display:flex;gap:10px;align-items:center}
.ticketing-a-bar .btn.primary{flex:1;width:auto}
.ticketing-a-bar .btn.primary[aria-disabled="true"]{background:#2A2A2C;color:var(--ink3)}
.ticketing-a-share{width:auto!important;padding:0 16px;flex:0 0 auto}
.ticketing-a-form{margin:22px 16px 0;padding:16px;border-radius:16px;background:var(--elev);border:.5px solid var(--line);display:flex;flex-direction:column;gap:12px;animation:taUp .35s var(--ease)}
.ticketing-a-form.danger{border-color:rgba(255,69,58,.6)}
.ticketing-a-form textarea,.ticketing-a-sheet textarea,.ticketing-a-input{width:100%;background:var(--surface2);border:.5px solid var(--line);border-radius:12px;color:var(--ink);font:15px var(--sys);padding:12px;outline:none;resize:none}
.ticketing-a-form textarea,.ticketing-a-sheet textarea{min-height:96px}
.ticketing-a-cancelled{margin:14px 16px 0;padding:14px 16px;border-radius:16px;border:.5px solid var(--red);background:rgba(255,69,58,.12);display:flex;flex-direction:column;gap:4px;font-size:13px}
.ticketing-a-cancelled b{color:#FF6961;font-size:15px}.ticketing-a-cancelled span{color:var(--ink3);font-size:12px}
/* checkout */
.ticketing-a-co{padding-bottom:12px}
.ticketing-a-signed{margin:0 16px 14px;padding:12px 14px;border-radius:12px;background:rgba(10,132,255,.14);color:#64A8FF;display:flex;justify-content:space-between;font-size:13px;cursor:pointer}
.ticketing-a-signed b{font-weight:600}
.ticketing-a-pt{display:flex;justify-content:space-between;align-items:center;margin:4px 16px 8px;font:700 17px var(--sysd);cursor:pointer}
.ticketing-a-pt i{color:var(--red);font-style:normal}
.ticketing-a-pt .ticketing-a-reqt{font:500 12px var(--sys);font-style:normal;color:var(--ink3);margin-left:6px;vertical-align:middle}
.ticketing-a-pt .r{display:flex;align-items:center;gap:6px;font:400 13px var(--sys);color:var(--ink3)}
.ticketing-a-plist{margin:0 16px;display:flex;flex-direction:column;gap:6px}
.ticketing-a-pchip{display:flex;gap:14px;font-size:15px;cursor:pointer;animation:taUp .3s var(--ease) both}.ticketing-a-pchip span{color:var(--ink2)}
.ticketing-a-ierr{margin:12px 16px 0;padding:12px 14px;border-radius:12px;background:rgba(10,132,255,.1);border:.5px solid rgba(10,132,255,.3);display:flex;align-items:center;gap:10px;font-size:13px;animation:taUp .3s var(--ease)}
.ticketing-a-ierr.err{background:rgba(255,69,58,.1);border-color:rgba(255,69,58,.35)}
.ticketing-a-ierr .tx{flex:1}.ticketing-a-ierr b{display:block;font-size:13px}.ticketing-a-ierr span{color:var(--ink3)}
.ticketing-a-ierr button{background:none;border:0;color:var(--ink);font:600 13px var(--sys);cursor:pointer;white-space:nowrap}
.ticketing-a-act{display:flex;gap:12px;margin:0 16px;align-items:center;cursor:pointer}
.ticketing-a-act img{width:64px;height:64px;border-radius:12px;object-fit:cover}
.ticketing-a-act b{display:block;font:600 15px var(--sysd)}.ticketing-a-act span{display:block;font-size:12px;color:var(--ink2);margin-top:3px}
.ticketing-a-stepper{display:inline-flex;align-items:center;background:rgba(118,118,128,.24);border-radius:8px;overflow:hidden}
.ticketing-a-stepper button{width:40px;height:30px;border:0;background:none;color:var(--ink);cursor:pointer;display:grid;place-items:center}
.ticketing-a-stepper button[aria-disabled="true"]{opacity:.3}
.ticketing-a-stepper output{min-width:30px;text-align:center;font:600 15px var(--sys);font-variant-numeric:tabular-nums;border-left:.5px solid var(--line);border-right:.5px solid var(--line);line-height:30px}
.ticketing-a-radio{width:22px;height:22px;border-radius:50%;border:1.5px solid var(--ink3);display:inline-grid;place-items:center;flex:0 0 auto;transition:all .2s var(--spring)}
.ticketing-a-radio.on{background:var(--green);border-color:var(--green);color:#000}
.ticketing-a-radio.on::after{content:"";width:9px;height:5px;border-left:2px solid #000;border-bottom:2px solid #000;transform:translateY(-1px) rotate(-45deg)}
.ticketing-a-promo{display:flex;gap:8px;align-items:center;flex:1;justify-content:flex-end}
.ticketing-a-promo input{width:150px;background:var(--surface2);border:.5px solid var(--line);border-radius:100px;color:var(--ink);font:13px var(--sys);padding:7px 12px;outline:none;text-align:right}
.ticketing-a-applied{display:flex;align-items:center;gap:12px;padding:12px 16px}
.ticketing-a-applied .seal{width:30px;height:30px;border-radius:50%;background:rgba(48,209,88,.2);color:#5BE584;display:grid;place-items:center;animation:taPop .5s var(--spring)}
@keyframes taPop{from{transform:scale(.3);opacity:0}to{transform:none;opacity:1}}
.ticketing-a-applied .tx{flex:1}.ticketing-a-applied b{display:block;font-size:15px}.ticketing-a-applied span{font-size:12px;color:var(--ink3)}
.ticketing-a-wl{margin:22px 16px 0;padding:16px;border-radius:16px;background:var(--elev);display:flex;flex-direction:column;gap:8px;animation:taUp .35s var(--ease)}
.ticketing-a-wl h3{margin:0;font:700 15px var(--sysd)}.ticketing-a-wl .st{font:600 15px var(--sys)}.ticketing-a-wl .st.ok{color:#5BE584}
.ticketing-a-wl p{margin:0;color:var(--ink2);font-size:13px;line-height:1.5}
.ticketing-a-wl .links{display:flex;gap:18px}
.ticketing-a-link{background:none;border:0;color:#64A8FF;font:500 13px var(--sys);padding:4px 0;cursor:pointer;text-align:left}
.ticketing-a-pay{position:sticky;bottom:0;z-index:15;padding:12px 16px 28px;background:rgba(0,0,0,.86);backdrop-filter:blur(20px) saturate(160%);-webkit-backdrop-filter:blur(20px) saturate(160%);border-top:.5px solid var(--line);display:flex;flex-direction:column;gap:10px}
.ticketing-a-pay .btn:not(.small):not(.link),.ticketing-a-bar .btn:not(.small):not(.link){height:52px!important;min-height:52px;border-radius:100px!important;font:600 15px var(--sys)!important;padding-top:0;padding-bottom:0}
.ticketing-a-consent{display:flex;gap:10px;align-items:center;font-size:12px;color:var(--ink2);cursor:pointer;background:none;border:0;padding:0;text-align:left}
.ticketing-a-consent.alert{animation:taShake .4s}.ticketing-a-consent.alert .ticketing-a-radio{border-color:var(--red)}
.ticketing-a-payrow{display:flex;gap:14px;align-items:center}
.ticketing-a-sum{display:flex;flex-direction:column;min-width:76px}
.ticketing-a-sum b{font:700 24px var(--sysd);font-variant-numeric:tabular-nums;display:inline-block}
.ticketing-a-sum b.roll{animation:taRoll .35s var(--spring)}
@keyframes taRoll{from{transform:translateY(40%);opacity:.2}to{transform:none;opacity:1}}
.ticketing-a-sum span{font-size:12px;color:var(--ink3)}
.ticketing-a-payrow .btn{flex:1}
.ticketing-a-payrow .btn[aria-disabled="true"]{background:#2A2A2C;color:var(--ink3)}
.ticketing-a-closed{text-align:center;color:#FFB340;font-size:13px}
.ticketing-a-closed{margin-top:8px}
/* AUDIT-5 P1-7: disabled CTAs are really disabled, with the reason as one grey line under the pill */
.ta-offcol{flex:1;display:flex;flex-direction:column;gap:6px;min-width:0}
.ta-offcol .btn{width:100%}
.ta-offwhy{font-size:12px;line-height:1.35;color:var(--ink3);text-align:center}
.ticketing-a-radio{position:relative}.ticketing-a-radio::after{content:"";position:absolute;inset:-11px}
/* sheets */
.ticketing-a-sheet{padding:0 16px 24px}
.ticketing-a-sheet .sub{text-align:center;color:var(--ink3);font-size:13px;margin:-8px 0 14px}
.ticketing-a-opt{display:flex;align-items:center;gap:12px;padding:14px;border-radius:16px;background:rgba(255,255,255,.06);margin-bottom:8px;cursor:pointer;transition:transform .2s var(--spring),background .2s}
.ticketing-a-opt:active{transform:scale(.98)}
.ticketing-a-opt.on{background:rgba(255,255,255,.12)}
.ticketing-a-opt.off{opacity:.45}
.ticketing-a-opt .tx{flex:1;min-width:0}.ticketing-a-opt b{display:block;font-size:15px;font-weight:600}.ticketing-a-opt span{display:block;font-size:12px;color:var(--ink3);margin-top:2px}
.ticketing-a-opt .amt{font:700 17px var(--sysd);font-variant-numeric:tabular-nums}
.ticketing-a-cpn{display:flex;align-items:stretch;border-radius:16px;overflow:hidden;margin-bottom:8px;cursor:pointer;background:rgba(255,255,255,.07);transition:transform .2s var(--spring)}
.ticketing-a-cpn:active{transform:scale(.98)}
.ticketing-a-cpn .v{width:92px;display:flex;flex-direction:column;align-items:center;justify-content:center;background:rgba(255,159,10,.18);color:#FFB340;border-right:1.5px dashed rgba(255,255,255,.2);padding:10px 4px}
.ticketing-a-cpn .v b{font:700 20px var(--sysd)}.ticketing-a-cpn .v small{font-size:12px}
.ticketing-a-cpn .tx{flex:1;padding:12px;min-width:0}.ticketing-a-cpn .tx b{display:block;font-size:15px}.ticketing-a-cpn .tx span{font-size:12px;color:var(--ink3);display:block;margin-top:2px}
.ticketing-a-cpn .r{display:grid;place-items:center;padding-right:14px}
.ticketing-a-cpn.off{opacity:.45}.ticketing-a-cpn.off .v{background:rgba(255,255,255,.08);color:var(--ink3)}
.ticketing-a-cpn .why{color:#FF9F0A!important}
.ticketing-a-paysheet{padding:0 20px 26px;display:flex;flex-direction:column;gap:12px}
.ticketing-a-paysheet .amt{text-align:center;font:700 40px var(--sysd);font-variant-numeric:tabular-nums;margin:4px 0}
.ticketing-a-paysheet .who{text-align:center;color:var(--ink3);font-size:13px;margin-top:-8px}
.ticketing-a-paysheet .sim{display:flex;justify-content:center;gap:18px}
.ticketing-a-paysheet .sim button{background:none;border:0;color:var(--ink3);font-size:12px;cursor:pointer;text-decoration:underline}
.ticketing-a-result{padding:18px 20px 34px;display:flex;flex-direction:column;align-items:center;gap:8px;text-align:center}
.ticketing-a-result b{font:700 20px var(--sysd)}.ticketing-a-result p{margin:0;color:var(--ink2);font-size:13px}
.ticketing-a-result .pill{margin-top:6px;padding:6px 12px;border-radius:100px;background:rgba(255,255,255,.08);font-size:12px;color:var(--ink2)}
.ticketing-a-ring{width:76px;height:76px;border-radius:50%;display:grid;place-items:center;margin-bottom:6px}
.ticketing-a-ring.spin{border:3px solid rgba(255,255,255,.14);border-top-color:#F8F8F8;animation:spin .9s linear infinite}
.ticketing-a-ring.ok{background:var(--green);color:#000;animation:taPop .55s var(--spring)}
.ticketing-a-ring.bad{background:rgba(255,69,58,.2);color:#FF6961;animation:taPop .55s var(--spring)}
.ticketing-a-ring svg{width:38px;height:38px}
.ticketing-a-starpick{display:flex;justify-content:center;gap:6px;margin:4px 0 12px}
.ticketing-a-starpick button{width:46px;height:46px;border:0;background:none;color:var(--strong);cursor:pointer;transition:transform .2s var(--spring),color .2s}
.ticketing-a-starpick button.on{color:#FFD60A;transform:scale(1.12)}
.ticketing-a-ups{display:flex;gap:8px;flex-wrap:wrap;margin:10px 0 14px}
.ticketing-a-ups>*{width:64px;height:64px;border-radius:12px;background:rgba(255,255,255,.08);display:grid;place-items:center;font-size:12px;color:var(--ink3);cursor:pointer;position:relative;border:0;background-size:cover;background-position:center}
.ticketing-a-ups .x{position:absolute;top:3px;right:3px;width:20px;height:20px;border-radius:50%;background:rgba(0,0,0,.6);display:grid;place-items:center;color:#fff}
/* success */
.ticketing-a-ok{display:flex;flex-direction:column;align-items:center;text-align:center;gap:8px;margin:18px 16px 6px}
.ticketing-a-ok .ticketing-a-ring{width:88px;height:88px}
.ticketing-a-ok b{font:700 24px var(--sysd)}.ticketing-a-ok p{margin:0;color:var(--ink2)}
.ticketing-a-stub{margin:22px 16px 0;border-radius:16px;background:#F8F8F8;color:#0A0A0A;display:flex;overflow:hidden;cursor:pointer;animation:taUp .6s .15s var(--spring) both;transition:transform .2s var(--spring)}
.ticketing-a-stub:active{transform:scale(.98)}
.ticketing-a-stub img{width:96px;object-fit:cover}
.ticketing-a-stub .tx{flex:1;padding:14px;border-right:2px dashed rgba(0,0,0,.18)}
.ticketing-a-stub .tx b{display:block;font:700 17px var(--sysd)}.ticketing-a-stub .tx span{display:block;font-size:12px;color:#555;margin-top:3px}
.ticketing-a-stub .qr{width:76px;display:grid;place-items:center;color:#0A0A0A}
.ticketing-a-confetti{position:absolute;left:0;right:0;top:0;height:0;pointer-events:none;z-index:30}
.ticketing-a-confetti i{position:absolute;top:120px;width:7px;height:12px;border-radius:2px;animation:taFall 1.6s var(--ease) forwards;opacity:0}
@keyframes taFall{0%{opacity:1;transform:translate(0,0) rotate(0)}100%{opacity:0;transform:translate(var(--dx),340px) rotate(540deg)}}
/* participant manage */
.ticketing-a-prow{display:flex;align-items:center;gap:12px;padding:12px 16px;cursor:pointer;position:relative;animation:taUp .35s var(--ease) both}
.ticketing-a-prow+.ticketing-a-prow::before{content:"";position:absolute;left:50px;right:0;top:0;border-top:.5px solid var(--line)}
.ticketing-a-prow .tx{flex:1}.ticketing-a-prow b{display:block;font-weight:500;font-size:15px}.ticketing-a-prow span{font-size:13px;color:var(--ink3)}
.ticketing-a-prow .ed{background:none;border:0;color:var(--ink3);cursor:pointer;width:36px;height:36px;display:grid;place-items:center;border-radius:50%}
.ticketing-a-prow .ed:active{background:rgba(255,255,255,.08)}
/* market */
.ticketing-a-bal{margin:0 16px 14px;padding:16px;border-radius:16px;background:linear-gradient(135deg,#2A2418,#1C1C1E);display:flex;justify-content:space-between;align-items:center;cursor:pointer;transition:transform .2s var(--spring)}
.ticketing-a-bal:active{transform:scale(.98)}
.ticketing-a-bal small{display:block;font-size:12px;color:var(--ink3)}.ticketing-a-bal b{font:700 28px var(--sysd);font-variant-numeric:tabular-nums}
.ticketing-a-bal span{display:flex;align-items:center;gap:4px;color:var(--ink2);font-size:13px}
.ticketing-a-mk{margin:0 16px 12px;padding:16px;border-radius:16px;background:var(--elev);cursor:pointer;transition:transform .2s var(--spring);animation:taUp .4s var(--ease) both;display:block}
.ticketing-a-mk:active{transform:scale(.98)}
.ticketing-a-mk .hd{display:flex;gap:8px;font-size:12px;color:var(--ink3)}
.ticketing-a-mk b{display:block;font:700 17px var(--sysd);margin:6px 0 4px}
.ticketing-a-mk .mt{font-size:12px;color:var(--ink3)}
.ticketing-a-mk .ft{display:flex;justify-content:space-between;align-items:center;margin-top:12px;font-size:12px;color:var(--ink2)}.ticketing-a-mk .ft b{margin:0;font-size:15px;font-variant-numeric:tabular-nums}
.ticketing-a-mk.member{display:flex;align-items:center;gap:10px;background:linear-gradient(120deg,#3A2A0C,#1C1C1E 70%)}
.ticketing-a-mk.member b{margin:0;flex:0 0 auto}.ticketing-a-mk.member span{flex:1;color:#F2CF63;font-size:13px}
.ticketing-a-pass{margin:6px auto 18px;width:250px;height:156px;border-radius:22px;position:relative;overflow:hidden;background:linear-gradient(135deg,#F2CF63,#8A6414 55%,#2A1E08);box-shadow:0 18px 50px rgba(212,167,44,.25);color:#1a1204;padding:18px;display:flex;flex-direction:column;justify-content:space-between;animation:taFloat 4s ease-in-out infinite;transform-style:preserve-3d}
.ticketing-a-pass::after{content:"";position:absolute;inset:-40%;background:linear-gradient(105deg,transparent 40%,rgba(255,255,255,.55) 50%,transparent 60%);animation:taShine 3.2s ease-in-out infinite}
.ticketing-a-pass small{font:600 12px var(--sys);letter-spacing:.28em;opacity:.7}.ticketing-a-pass b{font:800 20px var(--sysd)}
.ticketing-a-pass.locked{filter:grayscale(.8) brightness(.6)}
@keyframes taFloat{50%{transform:translateY(-6px) rotateX(6deg)}}
@keyframes taShine{0%{transform:translateX(-60%)}60%,100%{transform:translateX(60%)}}
.ticketing-a-unlock{position:absolute;inset:0;z-index:40;background:rgba(0,0,0,.95);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:14px;animation:taFade .3s}
@keyframes taFade{from{opacity:0}}
.ticketing-a-unlock .ticketing-a-pass{animation:taUnlock 1.4s var(--spring) both}
@keyframes taUnlock{0%{transform:scale(.4) rotateY(180deg);opacity:0}60%{transform:scale(1.08) rotateY(0);opacity:1}100%{transform:none}}
.ticketing-a-unlock ol{list-style:none;margin:0;padding:0;display:flex;flex-direction:column;gap:6px;font-size:13px;color:var(--ink2)}
.ticketing-a-unlock li{display:flex;gap:8px;align-items:center;opacity:0;animation:taUp .4s var(--ease) forwards}
.ticketing-a-plans{display:flex;gap:10px;margin:14px 16px 0}
.ticketing-a-plan{flex:1;position:relative;padding:16px 12px;border-radius:16px;background:var(--elev);border:1.5px solid transparent;cursor:pointer;text-align:center;transition:border-color .2s,transform .2s var(--spring)}
.ticketing-a-plan:active{transform:scale(.97)}
.ticketing-a-plan.on{border-color:#F2CF63}
.ticketing-a-plan b{display:block;font:700 20px var(--sysd)}.ticketing-a-plan span{font-size:12px;color:var(--ink3)}
.ticketing-a-plan i{position:absolute;top:-9px;right:10px;font:600 12px var(--sys);font-style:normal;background:#F2CF63;color:#1a1204;padding:2px 8px;border-radius:100px}
.ticketing-a-pp{margin:0 16px;padding:18px;border-radius:22px;background:linear-gradient(150deg,#2A1E08,#121212 70%);display:flex;justify-content:space-between;gap:10px}
.ticketing-a-pp small{font-size:12px;color:#F2CF63;letter-spacing:.1em}.ticketing-a-pp b{display:block;font:700 24px var(--sysd);margin:4px 0}
.ticketing-a-pp .k{font-size:12px;color:var(--ink2)}
.ticketing-a-gk{width:96px;height:96px;flex:0 0 auto;background:url(assets/ticketing-a/glass-key.webp) 0 0/600% 400%;animation:taGk 2.4s steps(1) infinite}
.ticketing-a-prog{margin-top:12px}.ticketing-a-prog .bar{height:6px;border-radius:3px;background:rgba(255,255,255,.12);overflow:hidden}.ticketing-a-prog .bar i{display:block;height:100%;background:#F2CF63;border-radius:3px;animation:taGrow 1s var(--ease) both}
@keyframes taGrow{from{width:0}}
.ticketing-a-pill{height:52px;border-radius:100px;background:linear-gradient(90deg,#F2CF63,#D4A72C);color:#1a1204;font:700 15px var(--sys);display:grid;place-items:center;cursor:pointer;border:0;width:100%;transition:transform .18s var(--spring)}
.ticketing-a-pill:active{transform:scale(.96)}.ticketing-a-pill.busy{opacity:.7;pointer-events:none}
.ticketing-a-lib{margin:0 16px 14px;height:200px;border-radius:16px;position:relative;overflow:hidden;cursor:pointer;background:center/cover var(--elev);transition:transform .2s var(--spring);animation:taUp .4s var(--ease) both}
.ticketing-a-lib:active{transform:scale(.98)}
.ticketing-a-lib::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.1),rgba(0,0,0,.85))}
.ticketing-a-lib .tp{position:absolute;top:12px;left:12px;right:12px;display:flex;gap:6px;align-items:center;z-index:1}
.ticketing-a-lib .lg{width:26px;height:26px;border-radius:8px;background:#fff;color:#000;font:700 13px var(--sysd);display:grid;place-items:center}
.ticketing-a-lib .bt{position:absolute;left:14px;right:14px;bottom:12px;z-index:1}.ticketing-a-lib .bt b{display:block;font:700 20px var(--sysd)}.ticketing-a-lib .bt span{font-size:12px;color:var(--ink2)}
.ticketing-a-gift{display:flex;flex-direction:column;align-items:center;gap:16px;margin:40px 16px 0;text-align:center}
.ticketing-a-gift .bd{width:128px;height:128px;border-radius:50%;display:grid;place-items:center;background:radial-gradient(circle,rgba(242,207,99,.35),rgba(242,207,99,0) 70%);color:#F2CF63;position:relative}
.ticketing-a-gift .bd::before{content:"";position:absolute;inset:-12px;border-radius:50%;background:radial-gradient(circle,rgba(242,207,99,.25),transparent 70%);animation:taGlow 2.2s ease-in-out infinite}
@keyframes taGlow{50%{transform:scale(1.18);opacity:.4}}
.ticketing-a-gift.off .bd{color:var(--ink3);background:rgba(255,255,255,.06)}.ticketing-a-gift.off .bd::before{display:none}
.ticketing-a-gift.done .bd{color:#000;background:var(--green);animation:taPop .5s var(--spring)}.ticketing-a-gift.done .bd::before{display:none}
.ticketing-a-gift b{font:700 20px var(--sysd)}
/* pass reveal */
.ticketing-a-ky{position:absolute;inset:0;overflow:hidden;background:#0A0908 radial-gradient(ellipse 90% 55% at 50% 30%,#1A1410 0%,#0A0908 70%)}
.ticketing-a-ky .stage{position:absolute;left:50%;top:70px;width:330px;height:440px;transform:translateX(-50%);-webkit-mask-image:linear-gradient(180deg,transparent 0,#000 8%,#000 92%,transparent);mask-image:linear-gradient(180deg,transparent 0,#000 8%,#000 92%,transparent)}
.ticketing-a-ky .stage img{width:100%;height:100%;object-fit:contain}
.ticketing-a-ky .grad{position:absolute;left:0;right:0;bottom:0;height:62%;transform:translateY(100%);transition:transform 1.1s cubic-bezier(.2,.7,.2,1);background:linear-gradient(180deg,rgba(10,9,8,0) 0%,#2A1E08 30%,#8A6414 55%,#D4A72C 80%,#F2CF63 100%)}
.ticketing-a-ky.g .grad{transform:translateY(22%)}
.ticketing-a-ky .txt{position:absolute;left:30px;right:30px;bottom:48px;z-index:5;display:flex;flex-direction:column;align-items:center;text-align:center;text-shadow:0 1px 8px rgba(26,18,4,.45)}
.ticketing-a-ky .in{opacity:0;transform:translateY(9px);transition:opacity .55s ease,transform .55s var(--ease)}
.ticketing-a-ky .in.on{opacity:1;transform:none}
.ticketing-a-ky .eb{font-size:12px;letter-spacing:.32em;color:rgba(255,255,255,.72);margin-bottom:13px}
.ticketing-a-ky .h{font:700 28px/1.2 var(--sysd);margin-bottom:11px}
.ticketing-a-ky .p{font-size:15px;line-height:1.5;color:rgba(255,255,255,.78);margin-bottom:24px;max-width:290px}
.ticketing-a-ky .go{align-self:stretch;height:52px;border-radius:28px;background:#fff;color:#111;font:600 17px var(--sys);border:0;cursor:pointer;transition:transform .18s var(--spring),opacity .55s,translate .55s}
.ticketing-a-ky .go:active{transform:scale(.96)}
.ticketing-a-ky .skip{position:absolute;right:20px;top:110px;z-index:6;background:none;border:0;color:rgba(255,255,255,.75);font-size:15px;cursor:pointer;opacity:0;transition:opacity .5s}
.ticketing-a-ky .skip.on{opacity:1}
/* participation */
.ticketing-a-pc{display:flex;gap:12px;margin:0 16px 12px;padding:10px;border-radius:16px;background:var(--elev);cursor:pointer;transition:transform .2s var(--spring);animation:taUp .4s var(--ease) both}
.ticketing-a-pc:active{transform:scale(.98)}
.ticketing-a-pc img{width:120px;height:120px;border-radius:12px;object-fit:cover;flex:0 0 auto}
.ticketing-a-pc .tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:5px;align-items:flex-start}
.ticketing-a-pc b{font:700 15px/1.3 var(--sysd)}.ticketing-a-pc .m{font-size:12px;color:var(--ink3);display:flex;gap:4px;align-items:center}
.ticketing-a-stats{display:flex;overflow-x:auto;gap:0;margin:0 0 6px;padding:12px 0;background:var(--surface2);scrollbar-width:none}
.ticketing-a-stats>div{flex:0 0 auto;min-width:92px;padding:0 14px;display:flex;flex-direction:column;gap:4px;font-size:12px;color:var(--ink3)}
.ticketing-a-stats>div+div{border-left:.5px solid var(--line)}
.ticketing-a-stats b{font:600 15px var(--sysd);color:var(--ink);font-variant-numeric:tabular-nums}
.ticketing-a-mis{display:flex;align-items:center;gap:12px;padding:12px 16px;cursor:pointer;position:relative}
.ticketing-a-mis+.ticketing-a-mis::before{content:"";position:absolute;left:56px;right:0;top:0;border-top:.5px solid var(--line)}
.ticketing-a-mis .n{width:28px;height:28px;border-radius:50%;background:var(--raised);display:grid;place-items:center;font:600 13px var(--sys);flex:0 0 auto}
.ticketing-a-mis .n.ok{background:var(--green);color:#000}
.ticketing-a-mis .tx{flex:1;min-width:0}.ticketing-a-mis b{display:block;font-weight:500}.ticketing-a-mis span{font-size:12px;color:var(--ink3)}
.ticketing-a-mis em{font-style:normal;font-size:13px;color:#64A8FF}.ticketing-a-mis em.ok{color:#5BE584}.ticketing-a-mis em.no{color:var(--ink3)}
.ticketing-a-rw{display:flex;justify-content:space-between;align-items:center;padding:14px 16px;border:.5px solid var(--line);border-radius:12px;margin-bottom:10px;cursor:pointer}
.ticketing-a-rw:active{background:rgba(255,255,255,.05)}
@keyframes taGk{${Array.from({ length: 24 }, (_, i) => `${((i / 24) * 100).toFixed(2)}%{background-position:${(i % 6) * 20}% ${Math.floor(i / 6) * 33.333}%}`).join('')}}
@media (prefers-reduced-motion:reduce){.ticketing-a-pass,.ticketing-a-pass::after,.ticketing-a-gk,.ticketing-a-gift .bd::before{animation:none!important}.ticketing-a-ky .grad,.ticketing-a-ky .in{transition:none!important}}
`;
  if (!document.getElementById('ticketing-a-style')) {
    const st = document.createElement('style');
    st.id = 'ticketing-a-style';
    st.textContent = css;
    document.head.appendChild(st);
  }

  /* ---------------- delegated actions ([data-ta]) ---------------- */
  A.actions = {};
  document.addEventListener('click', (e) => {
    const el = e.target.closest('[data-ta]');
    if (!el || !document.getElementById('phone').contains(el)) return;
    const fn = A.actions[el.dataset.ta];
    if (!fn) return;
    e.preventDefault();
    fn(el, e);
  });
  // dialogs / action sheets built by the framework can chain into our actions with then:{"ta-then":"name"}
  document.addEventListener('click', (e) => {
    const el = e.target.closest('[data-ta-then]');
    if (!el || !document.getElementById('phone').contains(el)) return;
    const fn = A.actions[el.dataset.taThen];
    if (fn) setTimeout(() => fn(el, e), 300);
  });
  A.state = () => (location.hash.match(/state=([\w-]+)/) || [])[1] || 'normal';
  A.screens = (id) => { const s = document.querySelectorAll(`#stack .screen[data-page="${id}"]:not(.leave)`); return s[s.length - 1] || null; };
  document.addEventListener('input', (e) => {
    const el = e.target.closest('[data-ta-input]');
    if (!el) return;
    const fn = A.actions['input:' + el.dataset.taInput];
    if (fn) fn(el, e);
  });
})(window.Proto);
