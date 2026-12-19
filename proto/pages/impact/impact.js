/* Lane C · ADA-GAP #20 — the social-impact story.
   impact-month  : monthly recap told as impact (km walked, independent shops supported, building years found, club walks)
                   — sits on top of tools-monthly-recap (that page keeps the raw counts; this one tells the story).
   impact-memory : 老城记忆, the community heritage map built from building years players uncover; your dots highlighted,
                   plus an honest note on how contributions are used.
   Class prefix: imp- */
(function (P) {
  'use strict';
  const ui = P.ui; const esc = P.esc; const I = P.icon; const A = ui.attrs;
  const en = () => P.lang() === 'en';
  const reduce = () => (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches) || !!document.querySelector('.phone.reduce-motion');

  /* ---------------- fixtures (consistent with P.data / roam-journey POIs / play-merchant shops) ---------------- */
  const SHOPS = [
    { n: '河畔咖啡', where: '苏州河 · 咖啡', img: 'assets/home-search/shop.jpg', did: '盖了城市印章 · 用掉一张到店券', when: '2026-12-10', visits: 2, on: { push: 'poi-detail', params: { id: 'p1' } } },
    { n: '步高里书店', where: '陕西南路 · 书店', img: 'assets/gameplay/cover-9913601.jpg', did: '买了一本旧书 · 答对了门牌年份题', when: '2026-12-07', visits: 1, on: { push: 'play-merchant', params: { id: 3 } } },
    { n: '永嘉路照相馆', where: '永嘉路 · 照相馆', img: 'assets/gameplay/cover-9914301.jpg', did: '和林野拍了一张合照', when: '2026-12-06', visits: 1, on: { push: 'play-merchant', params: { id: 4 } } },
    { n: '一只猫咖啡', where: '武康路 · 咖啡', img: 'assets/home-search/merchant_coop_banner.jpg', did: '坐了 40 分钟 · 听店主讲这条街', when: '2026-12-03', visits: 1, on: { push: 'play-merchant', params: { id: 0 } } },
  ];
  // the player's 12 building years (dates are real construction years); x/y are % positions on the 老城记忆 map
  const MINE = [
    { b: '英国领事馆旧址', y: 1873, x: 55, yy: 30, d: '2026-12-10', ok: true },
    { b: '外白渡桥', y: 1907, x: 60, yy: 22, d: '2026-12-10', ok: true },
    { b: '东方汇理银行大楼', y: 1914, x: 57, yy: 41, d: '2026-12-10', ok: true },
    { b: '亚细亚大楼', y: 1916, x: 54, yy: 58, d: '2026-12-06', ok: true },
    { b: '汇丰银行大楼', y: 1923, x: 56, yy: 50, d: '2026-12-06', ok: true },
    { b: '邮政大楼', y: 1924, x: 47, yy: 20, d: '2026-12-06', ok: true },
    { b: '武康大楼', y: 1924, x: 14, yy: 80, d: '2026-12-03', ok: true },
    { b: '海关大楼', y: 1927, x: 58, yy: 47, d: '2026-12-06', ok: true },
    { b: '和平饭店', y: 1929, x: 58, yy: 36, d: '2026-12-10', ok: true },
    { b: '步高里', y: 1930, x: 22, yy: 74, d: '2026-12-07', ok: true },
    { b: '百老汇大厦', y: 1934, x: 63, yy: 17, d: '2026-12-10', ok: false },
    { b: '中国银行大楼', y: 1937, x: 59, yy: 33, d: '2026-12-10', ok: false },
  ];
  // community dots: deterministic pseudo-random spread, denser along the river and the old French concession
  const COMMUNITY = (() => {
    let s = 20261211; const r = () => { s = (s * 1103515245 + 12345) & 0x7fffffff; return s / 0x7fffffff; };
    const out = [];
    for (let i = 0; i < 78; i++) {
      const band = r();
      const x = band < 0.45 ? 48 + r() * 18 : band < 0.75 ? 8 + r() * 30 : 20 + r() * 60;
      const y = band < 0.45 ? 12 + r() * 60 : band < 0.75 ? 55 + r() * 35 : 10 + r() * 80;
      const yr = Math.round(1860 + Math.pow(r(), 0.8) * 120);
      out.push({ x: +x.toFixed(1), yy: +y.toFixed(1), y: yr, c: 2 + Math.floor(r() * 9) });
    }
    return out;
  })();
  const DAILY = [2.1, 0, 3.4, 1.2, 0, 4.6, 3.8, 0.9, 0, 5.2, 2.2]; // Dec 1–11, sums to 23.4 km
  const MONTH = {
    normal: { km: 23.4, shops: 4, years: 12, club: 3, lit: 9, daily: DAILY, list: SHOPS },
    'first-month': { km: 3.1, shops: 1, years: 2, club: 0, lit: 2, daily: [0, 0, 0, 0, 0, 0, 0, 0, 0, 3.1, 0], list: [SHOPS[0]] },
  };
  const md = (s) => P.fmtDate(s, { style: 'md' });

  /* ---------------- styles (R5 owner-1219f · direction A 朱印, dark) ---------------- */
  const css = `
.imp{--paper:#15110D;--card:#231D17;--card2:#2E261F;--ink:#F2EBDF;--ink2:#B3A797;--ink3:#948878;--accent:#FF6F61;--seal:#B8281F;--on-seal:#FFF3EA;--gold:#D9B54A;--jade:#5FC2A4;--line:rgba(242,235,223,.10)}
.imp-hero{margin:8px 20px 0}
.imp-hero .l1{font:400 17px var(--sys);color:var(--ink2)}
.imp-num{display:flex;align-items:baseline;gap:4px;margin:4px 0 6px;font:800 112px/0.9 var(--sysd);letter-spacing:-5px;font-variant-numeric:tabular-nums;color:var(--ink)}
.imp-num .dec{font-size:60px;letter-spacing:-2px;color:var(--ink)}
.imp-num small{font:700 28px var(--sysd);letter-spacing:0;color:var(--ink2);margin-left:6px}
.imp-hero .l2{font:900 24px/1.3 var(--serif,"DD Serif","Songti SC",serif);color:var(--ink)}
.imp-hero .l2 b{color:var(--accent);font-variant-numeric:tabular-nums}
/* evilcharts-style daily bars: rounded columns, baseline grid, today marker */
.imp-chart{margin:24px 20px 0;padding:16px 16px 12px;border-radius:26px;background:var(--card)}
.imp-chart-h{display:flex;justify-content:space-between;align-items:baseline;margin-bottom:12px}
.imp-chart-h b{font:600 15px var(--sys)}.imp-chart-h span{font-size:13px;color:var(--ink2);font-variant-numeric:tabular-nums}
.imp-bars{position:relative;display:flex;align-items:flex-end;gap:3px;height:84px;border-bottom:1px solid var(--line);background:linear-gradient(var(--line) 1px,transparent 1px) 0 0/100% 42px}
.imp-bars i{flex:1;border-radius:4px 4px 1px 1px;background:var(--accent);min-height:3px;transform-origin:bottom;animation:impGrow .7s var(--ease) both}
.imp-bars i.z{background:rgba(242,235,223,.12);min-height:3px;height:3px!important}
.imp-bars i.f{background:none;animation:none}
.imp-bars i.t{box-shadow:0 0 0 2px var(--card),0 0 0 3.5px var(--accent)}
.imp-bars-l{display:flex;justify-content:space-between;margin-top:8px;font:500 12px var(--sys);color:var(--ink3)}
@keyframes impGrow{from{transform:scaleY(0)}}
.imp-first{display:flex;gap:14px;align-items:center;margin:16px 20px 0;padding:16px 18px;border-radius:22px;background:var(--card)}
.imp-first b{display:block;font:600 17px var(--sys)}.imp-first span{font-size:14px;color:var(--ink2)}
/* heritage card */
.imp-card{all:unset;box-sizing:border-box;display:block;width:calc(100% - 40px);margin:0 20px;border-radius:26px;overflow:hidden;background:var(--card);cursor:pointer;transition:transform .25s var(--spring)}
.imp-card:active{transform:scale(.985)}
.imp-her{display:grid;grid-template-columns:1fr 124px}
.imp-her .tx{padding:18px 18px 12px;display:flex;flex-direction:column;gap:4px}
.imp-her .tx b{font:800 40px/1 var(--sysd);font-variant-numeric:tabular-nums}
.imp-her .tx span{font-size:15px;color:var(--ink2)}
.imp-her .mm{position:relative;background:#0d1320 url(assets/gameplay/map-9914601-dark.jpg) 58% 30%/300% no-repeat;filter:sepia(.3)}
.imp-her .mm i{position:absolute;width:9px;height:9px;margin:-4.5px;border-radius:2px;background:var(--seal);box-shadow:0 0 0 1.5px var(--on-seal);transform:rotate(-6deg)}
.imp-tl{position:relative;height:56px;margin:0 18px 12px}
.imp-tl::before{content:"";position:absolute;left:0;right:0;top:24px;border-top:1px solid rgba(242,235,223,.18)}
.imp-tl i{position:absolute;top:19px;width:10px;height:10px;margin-left:-5px;border-radius:2px;background:var(--seal);transform:rotate(-6deg)}
.imp-tl i.p{background:var(--card);box-shadow:inset 0 0 0 1.5px var(--gold)}
.imp-tl span{position:absolute;top:36px;font:500 12px var(--sys);color:var(--ink3);transform:translateX(-50%);font-variant-numeric:tabular-nums}
/* share card (sheet) */
.imp-sc{margin:4px 20px 16px;border-radius:28px;overflow:hidden;position:relative;aspect-ratio:4/5;background:#15110D;color:#F2EBDF;box-shadow:0 20px 50px rgba(0,0,0,.45)}
.imp-sc .bg{position:absolute;inset:0;background:url(assets/gameplay/map-9914601-dark.jpg) center/cover;opacity:.4;filter:sepia(.4)}
.imp-sc .bg::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(21,17,13,.1),rgba(21,17,13,.94) 68%)}
.imp-sc .in{position:absolute;inset:0;padding:22px;display:flex;flex-direction:column}
.imp-sc .top{display:flex;justify-content:space-between;align-items:center;font:600 12px var(--sys);letter-spacing:.08em;color:rgba(242,235,223,.75)}
.imp-sc .big{margin-top:auto;font:800 80px/0.9 var(--sysd);letter-spacing:-4px}
.imp-sc .big small{font:700 24px var(--sysd);letter-spacing:0;color:rgba(242,235,223,.7)}
.imp-sc .s{font:900 19px/1.4 var(--serif,"DD Serif","Songti SC",serif);margin-top:8px}
.imp-sc .s b{color:#FF6F61}
.imp-sc .row3{display:grid;grid-template-columns:repeat(3,1fr);gap:12px;margin-top:14px;padding-top:12px;border-top:.5px solid rgba(242,235,223,.2);font:500 12px var(--sys);color:rgba(242,235,223,.7)}
.imp-sc .row3 b{display:block;font:800 22px var(--sysd);color:#F2EBDF}
.imp-sc svg.rt{position:absolute;left:0;top:0;width:100%;height:62%}
.imp-sc-foot{margin:0 24px 8px;text-align:center;font-size:13px;color:var(--ink3)}
/* 老城记忆 map */
.imp-map{position:relative;margin:4px 20px 0;border-radius:26px;overflow:hidden;aspect-ratio:1/1.02;background:#0d1320}
.imp-mapimg{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;filter:brightness(1.7) contrast(1.1) sepia(.35);pointer-events:none}
.imp-map::after{content:"";position:absolute;inset:0;pointer-events:none;background:rgba(21,17,13,.18)}
.imp-dot{position:absolute;width:44px;height:44px;margin:-22px;border:0;padding:0;background:none;cursor:pointer;z-index:1;display:grid;place-items:center;transition:opacity .3s,transform .3s var(--spring)}
.imp-dot i{width:7px;height:7px;border-radius:50%;background:var(--gold);opacity:.6}
.imp-dot.me{z-index:2}
.imp-dot.me i{width:12px;height:12px;border-radius:2.5px;opacity:1;background:var(--seal);box-shadow:0 0 0 1.5px var(--on-seal),0 2px 6px rgba(0,0,0,.5);transform:rotate(-6deg)}
.imp-dot.me.p i{background:#15110D;box-shadow:inset 0 0 0 1.5px var(--gold),0 0 0 1.5px rgba(21,17,13,.6)}
.imp-dot.off{opacity:.08;transform:scale(.6);pointer-events:none}
.imp-dot.sel i{transform:scale(1.5) rotate(-6deg)}
.imp-pop{position:absolute;left:12px;right:12px;bottom:12px;z-index:3;padding:12px 16px;border-radius:20px;background:var(--card);box-shadow:0 8px 24px rgba(0,0,0,.4);display:flex;gap:14px;align-items:center;transform:translateY(8px);opacity:0;transition:transform .35s var(--spring),opacity .2s;pointer-events:none}
.imp-pop.on{transform:none;opacity:1;pointer-events:auto}
.imp-pop .yr{font:800 28px var(--sysd);letter-spacing:-1px;font-variant-numeric:tabular-nums;color:var(--accent)}
.imp-pop .yr.c{color:var(--gold)}
.imp-pop .tx{flex:1;min-width:0}
.imp-pop .tx b{display:block;font:600 15px var(--sys)}
.imp-pop .tx span{display:block;font-size:13px;color:var(--ink2)}
.imp-legend{display:flex;gap:18px;margin:12px 20px 0;font:500 13px var(--sys);color:var(--ink2)}
.imp-legend i{display:inline-block;width:9px;height:9px;margin-right:6px;vertical-align:-1px}
.imp-legend .m{background:var(--seal);border-radius:2px}.imp-legend .c{background:var(--gold);border-radius:50%;opacity:.7}.imp-legend .p{border-radius:2px;box-shadow:inset 0 0 0 1.5px var(--gold)}
.imp-segw{margin:18px 0 0}
.imp-hist{display:flex;align-items:flex-end;gap:5px;height:96px;border-bottom:1px solid var(--line);background:linear-gradient(var(--line) 1px,transparent 1px) 0 0/100% 48px}
.imp-hist>div{flex:1;display:flex;flex-direction:column;justify-content:flex-end;height:100%;position:relative}
.imp-hist .c{background:rgba(217,181,74,.38);border-radius:4px 4px 0 0;animation:impGrow .7s var(--ease) both}
.imp-hist .m{position:absolute;left:0;right:0;bottom:0;background:var(--accent);border-radius:4px 4px 0 0}
.imp-hist-l{display:flex;gap:5px;margin-top:8px}
.imp-hist-l span{flex:1;text-align:center;font:500 12px var(--sys);color:var(--ink3);font-variant-numeric:tabular-nums}
.imp-danger .r5-it b{color:#FF6961;font-weight:500}
.imp-yr{font:800 20px var(--sysd);font-variant-numeric:tabular-nums;color:var(--ink);letter-spacing:-.4px}
@media (prefers-reduced-motion: reduce){.imp-bars i,.imp-hist .c{animation:none}.imp-dot,.imp-pop{transition:opacity .2s}}
#phone.reduce-motion .imp-bars i,#phone.reduce-motion .imp-hist .c{animation:none}
`;
  const st = document.createElement('style'); st.id = 'imp-style'; st.textContent = css; document.head.appendChild(st);

  Object.assign(window.__EN = window.__EN || {}, {
    '本月足迹': 'This month', '2026 年 12 月 · 上海': 'December 2026 · Shanghai', '这个月你走了': 'This month you walked',
    '每日距离': 'Daily distance', '建筑年份': 'Building years', '俱乐部同行': 'Club walks', '新点亮街区': 'New blocks lit',
    '独立小店': 'Independent shops', '非连锁 · 店主自营 · 经城瘾核实': 'Not a chain · owner-run · verified by Chein',
    '老城记忆': 'Old City Memory', '个建筑年份已上图': 'building years on the map', '和俱乐部一起走': 'Walks with your club',
    '外滩夜行俱乐部': 'Bund Night Walk Club', '一起走了 3 次': '3 walks together', '本月路线': 'This month\'s routes',
    '完整月度数据': 'Full monthly stats', '分享足迹卡': 'Share card', '第一个月': 'Your first month', '每一步都算数': 'Every step counts',
    '这个月还没有出门': 'No walks yet this month', '开始漫游': 'Start roaming', '老城记忆地图': 'Old City Memory map',
    '找俱乐部': 'Find a club', '还没加入俱乐部': 'Not in a club yet', '足迹卡': 'Share card', '分享': 'Share',
    '不含路线、位置和时间': 'No routes, places or times', '你的发现': 'Your finds', '其他玩家': 'Other players', '待确认': 'Pending',
    '个年份已上图': 'years on the map', '位玩家贡献': 'contributors', '来自你': 'from you', '上海的年轮': 'Shanghai by decade',
    '按年代': 'by decade', '你的贡献': 'Your finds', '已上图': 'On the map', '还没有贡献年份': 'No years found yet',
    '试试「老建筑年份线索」': 'Try the building-year clue', '贡献怎么被使用': 'How finds are used', '署名方式': 'Credit as',
    '撤回我的全部贡献': 'Withdraw all my finds', '收录': 'Collected', '确认': 'Confirmed', '不收录': 'Never collected', '用途': 'Use',
    '照片里读到的年份 + 建筑大致位置': 'The year read from your photo + rough building location', '2 位玩家拍到同一年份': 'Two players photograph the same year',
    '人脸、车牌、轨迹、账号': 'Faces, plates, tracks, account', '免费开放，不出售，不做广告': 'Free to all; never sold or used for ads',
    '研究使用会先通知你，可退出': 'Research use is announced first; you can opt out', '一个已确认': 'confirmed',
  });

  /* ---------------- impact-month ---------------- */
  const heroHtml = (d) => {
    const whole = Math.floor(d.km); const dec = Math.round((d.km - whole) * 10);
    const l2 = en() ? `<b>${d.shops}</b> independent ${d.shops === 1 ? 'shop' : 'shops'} supported` : `光顾了 <b>${d.shops}</b> 家独立小店`;
    return `<div class="imp-hero" role="text" aria-label="${esc(en() ? `This month you walked ${d.km} km and supported ${d.shops} independent shops` : `这个月你走了 ${d.km} 公里，光顾了 ${d.shops} 家独立小店`)}">
      <div class="l1">这个月你走了</div>
      <div class="imp-num"><span data-imp-count="${whole}">${whole}</span><span class="dec">.${dec}</span><small>km</small></div>
      <div class="l2">${l2}</div></div>`;
  };
  const chartHtml = (d) => {
    const max = Math.max(...d.daily, 1); const today = d.daily.length - 1;
    const bars = Array.from({ length: 31 }, (_, i) => {
      if (i >= d.daily.length) return '<i class="f"></i>';
      const v = d.daily[i]; return `<i class="${v ? '' : 'z'}${i === today && v ? ' t' : ''}" style="height:${v ? Math.max(8, (v / max) * 100) : 4}%;animation-delay:${(i * 0.025).toFixed(3)}s"></i>`;
    }).join('');
    const days = d.daily.filter(Boolean).length;
    return `<div class="imp-chart" role="img" aria-label="${esc(en() ? `Walked on ${days} days` : `走了 ${days} 天`)}"><div class="imp-chart-h"><b>每日距离</b><span>${en() ? `${days} days` : `${days} 天`}</span></div><div class="imp-bars">${bars}</div><div class="imp-bars-l"><span>${en() ? 'Dec 1' : '12月1日'}</span><span>${en() ? 'Today' : '今天'}</span><span>${en() ? 'Dec 31' : '12月31日'}</span></div></div>`;
  };
  const clubOn = () => ({ push: 'club-detail', params: { id: (P.data && P.data.clubs && P.data.clubs[0] && P.data.clubs[0].id) || 'c1' } });
  const statsHtml = (d) => P.r5.stats([
    { v: String(d.years), l: '建筑年份', on: { push: 'impact-memory' } },
    { v: String(d.club), l: '俱乐部同行', on: d.club ? clubOn() : { tab: 'clubs' } },
    { v: String(d.lit), l: '新点亮街区', on: { push: 'roam-history' } },
  ]);
  const shopsHtml = (d) => `${P.r5.sec('独立小店', { t: en() ? `${d.list.length}` : `${d.list.length} 家`, on: { push: 'roam-history' } })}
    ${P.r5.list(d.list.map((s) => ({ media: s.img, title: s.n, sub: s.did, value: `${md(s.when)}${s.visits > 1 ? ` ×${s.visits}` : ''}`, on: s.on })), { foot: '非连锁 · 店主自营 · 经城瘾核实' })}`;
  const timelineHtml = (list) => {
    const y0 = 1860, y1 = 1950; const pos = (y) => ((y - y0) / (y1 - y0)) * 100;
    return `<div class="imp-tl" aria-hidden="true">${list.map((m) => `<i class="${m.ok ? '' : 'p'}" style="left:${pos(m.y).toFixed(1)}%"></i>`).join('')}${[1870, 1900, 1930].map((y) => `<span style="left:${pos(y)}%">${y}</span>`).join('')}</div>`;
  };
  const heritageHtml = (d, list) => `${P.r5.sec('老城记忆')}
    <button type="button" class="imp-card"${A({ push: 'impact-memory' })} aria-label="${esc(en() ? 'Open the Old City Memory map' : '打开老城记忆地图')}">
      <div class="imp-her"><div class="tx"><b>${d.years}</b><span>个建筑年份已上图</span></div>
        <div class="mm" aria-hidden="true">${list.map((m) => `<i style="left:${Math.min(92, Math.max(8, (m.x - 40) * 3)).toFixed(0)}%;top:${Math.min(92, Math.max(8, (m.yy - 10) * 1.6)).toFixed(0)}%"></i>`).join('')}</div></div>
      ${timelineHtml(list)}</button>`;
  const clubHtml = (d) => {
    if (!d.club) return `${P.r5.sec('和俱乐部一起走')}${P.r5.list([{ icon: 'people', tint: '#3A3129', title: '还没加入俱乐部', sub: '', value: '找俱乐部', on: { tab: 'clubs' } }])}`;
    const c = P.data.clubs[0];
    const faces = P.c7 && P.c7.avatars ? P.c7.avatars(['assets/member/memoji-1.webp', 'assets/member/memoji-2.webp', 'assets/member/memoji-3.webp'], { size: 26, total: 5, spread: false }) : '';
    return `${P.r5.sec('和俱乐部一起走')}${P.r5.list([
      { media: c.img, title: '外滩夜行俱乐部', sub: '一起走了 3 次', trail: faces, on: clubOn() },
      { icon: 'route', tint: '#7A2A22', title: '外滩源', value: md('2026-12-03'), on: { push: 'roam-history' } },
      { icon: 'route', tint: '#7A2A22', title: '苏州河', value: md('2026-12-06'), on: { push: 'roam-history' } },
      { icon: 'route', tint: '#7A2A22', title: '北外滩', value: md('2026-12-10'), on: { push: 'roam-history' } },
    ])}`;
  };

  P.page({
    id: 'impact-month', title: '本月足迹', area: '漫游工具', route: null,
    states: ['normal', 'first-month', 'empty', 'loading', 'error', 'signed-out'],
    nav: { right: [{ icon: 'share', label: '分享本月足迹卡', on: { sheet: 'impact-card' } }] },
    render: ({ state }) => {
      const kick = `<div class="r5-hero" style="padding-top:0"><span class="r5-kick">2026 年 12 月 · 上海</span></div>`;
      if (state === 'loading') return `<div class="imp">${kick}<div class="pad"><div class="sk" style="height:120px;width:70%;margin:12px 0"></div><div class="sk" style="height:140px;border-radius:26px"></div></div>${ui.skeleton('list')}</div>`;
      if (state === 'error') return `<div class="imp">${kick}${ui.error({ detail: '检查网络后重试' })}</div>`;
      if (state === 'signed-out') return `<div class="imp">${kick}${ui.signedOut({ detail: '登录后查看本月足迹' })}</div>`;
      if (state === 'empty') {
        return `<div class="imp">${kick}${P.r5.empty({ seal: '足', title: '这个月还没有出门', action: { t: '开始漫游', on: { tab: 'roam' } } })}
          ${P.r5.list([{ icon: 'map', tint: '#7A5E0E', title: '老城记忆地图', on: { push: 'impact-memory' } }])}</div>`;
      }
      const d = MONTH[state] || MONTH.normal; const mine = state === 'first-month' ? MINE.slice(0, 2) : MINE;
      return `<div class="imp">${kick}${heroHtml(d)}${chartHtml(d)}${statsHtml(d)}
        ${state === 'first-month' ? `<div class="imp-first">${P.r5.seal('初', { z: 40, rot: -6 })}<div><b>第一个月</b><span>每一步都算数</span></div></div>` : ''}
        ${shopsHtml(d)}${heritageHtml(d, mine)}${clubHtml(d)}
        <div class="r5-gap"></div>${P.r5.list([{ icon: 'route', tint: '#2F6E5C', title: '本月路线', on: { push: 'roam-history' } }, { icon: 'calendar', tint: '#3A3129', title: '完整月度数据', on: { push: 'tools-monthly-recap' } }])}
        ${P.r5.cta('分享足迹卡', { sheet: 'impact-card' })}</div>`;
    },
    sheets: {
      'impact-card': ({ state }) => {
        const d = MONTH[state] || MONTH.normal;
        return { full: true, html: `<h4>足迹卡</h4>
          <div class="imp"><div class="imp-sc" role="img" aria-label="${esc(en() ? `Share card: ${d.km} km, ${d.shops} independent shops, ${d.years} building years` : `足迹卡：${d.km} 公里，${d.shops} 家独立小店，${d.years} 个建筑年份`)}"><div class="bg"></div>
            <svg class="rt" viewBox="0 0 100 100" preserveAspectRatio="none" aria-hidden="true"><path d="M18 78 C30 60 34 64 44 52 S60 40 58 28 S70 18 82 20" fill="none" stroke="#FF6F61" stroke-width="1.6" stroke-linecap="round" vector-effect="non-scaling-stroke"/></svg>
            <div class="in"><div class="top"><span>CHEIN · 城瘾</span>${P.r5.seal('印', { z: 30, rot: -6 })}</div>
              <div class="big">${d.km}<small> km</small></div>
              <div class="s">${en() ? `<b>${d.shops}</b> independent shops along the way` : `一路光顾了 <b>${d.shops}</b> 家独立小店`}</div>
              <div class="row3"><div><b>${d.years}</b>${en() ? 'building years' : '建筑年份'}</div><div><b>${d.club}</b>${en() ? 'club walks' : '俱乐部同行'}</div><div><b>${d.lit}</b>${en() ? 'new blocks' : '新街区'}</div></div></div></div>
          <div class="imp-sc-foot">不含路线、位置和时间</div>
          <div class="pad" style="padding-bottom:24px"><button class="btn primary"${A({ 'bp-share-cfg': { title: en() ? `${d.km} km this month` : `本月 ${d.km} 公里`, sub: en() ? 'Chein · This month' : '城瘾 · 本月足迹' } })}>${I('share', 18)}分享</button></div></div>` };
      },
    },
    bind: (root) => {
      const n = root.querySelector('[data-imp-count]'); if (!n || reduce()) return;
      const to = +n.dataset.impCount; const t0 = performance.now(); const dur = 900;
      const step = (t) => { if (!root.isConnected) return; const p = Math.min(1, (t - t0) / dur); n.textContent = String(Math.round(to * (1 - Math.pow(1 - p, 3)))); if (p < 1) requestAnimationFrame(step); };
      n.textContent = '0'; requestAnimationFrame(step);
    },
  });

  /* ---------------- impact-memory (老城记忆) ---------------- */
  const ERAS = [[0, 9999], [0, 1899], [1900, 1929], [1930, 9999]];
  const DECADES = [1860, 1870, 1880, 1890, 1900, 1910, 1920, 1930, 1940, 1950, 1960, 1970];
  P.page({
    id: 'impact-memory', title: '老城记忆', area: '漫游工具', route: null,
    states: ['normal', 'mine-empty', 'loading', 'error'],
    nav: { right: [{ icon: 'info', label: '贡献怎么被使用', on: { sheet: 'imp-how' } }] },
    sheets: {
      'imp-how': () => `<h4>贡献怎么被使用</h4><div class="imp" style="padding-bottom:24px">${P.r5.kv([
        ['收录', '照片里读到的年份 + 建筑大致位置'], ['确认', '2 位玩家拍到同一年份'], ['不收录', '人脸、车牌、轨迹、账号'], ['用途', '免费开放，不出售，不做广告'], ['研究', '研究使用会先通知你，可退出'],
      ])}</div>`,
    },
    render: ({ state }) => {
      if (state === 'loading') return `<div class="imp"><div class="pad"><div class="sk" style="aspect-ratio:1/1.02;border-radius:26px"></div><div class="sk" style="height:36px;margin-top:18px;border-radius:10px"></div></div>${ui.skeleton('list')}</div>`;
      if (state === 'error') return `<div class="imp">${ui.error({ detail: '检查网络后重试' })}</div>`;
      const mine = state === 'mine-empty' ? [] : MINE;
      const dots = COMMUNITY.map((c, i) => `<button class="imp-dot" style="left:${c.x}%;top:${c.yy}%" data-imp-dot="c${i}" data-y="${c.y}" aria-label="${esc(en() ? `Community find: ${c.y}` : `社区贡献：${c.y} 年`)}"><i></i></button>`).join('')
        + mine.map((m, i) => `<button class="imp-dot me${m.ok ? '' : ' p'}" style="left:${m.x}%;top:${m.yy}%" data-imp-dot="m${i}" data-y="${m.y}" aria-label="${esc(en() ? `Your find: ${m.y}` : `你的发现：${m.b} ${m.y} 年`)}"><i></i></button>`).join('');
      const counts = DECADES.map((d) => COMMUNITY.filter((c) => c.y >= d && c.y < d + 10).length);
      const mineC = DECADES.map((d) => mine.filter((m) => m.y >= d && m.y < d + 10).length);
      const max = Math.max(...counts.map((c, i) => c + mineC[i]), 1);
      const hist = `<div class="r5-card"><div class="imp-hist" aria-hidden="true">${DECADES.map((d, i) => `<div><span class="c" style="display:block;height:${((counts[i] + mineC[i]) / max) * 100}%;animation-delay:${i * 0.04}s"></span>${mineC[i] ? `<span class="m" style="height:${(mineC[i] / max) * 100}%"></span>` : ''}</div>`).join('')}</div><div class="imp-hist-l">${DECADES.map((d, i) => `<span>${i % 3 === 0 ? d : ''}</span>`).join('')}</div></div>`;
      const ok = mine.filter((m) => m.ok).length;
      const list = P.r5.list(mine.map((m) => ({ trail: '', title: m.b, sub: md(m.d), badge: m.ok ? ['ok', '已上图'] : ['wait', '待确认'], value: `<span class="imp-yr">${m.y}</span>` })));
      return `<div class="imp">
        <div class="imp-map" data-imp-map><img class="imp-mapimg" src="assets/gameplay/map-9914601-dark.jpg" alt="" aria-hidden="true">${dots}<div class="imp-pop" data-imp-pop aria-live="polite"></div></div>
        <div class="imp-legend"><span><i class="m"></i>你的发现</span><span><i class="c"></i>其他玩家</span><span><i class="p"></i>待确认</span></div>
        <div class="imp-segw">${ui.seg(en() ? ['All', 'Before 1900', '1900–1929', '1930 on'] : ['全部', '1900 前', '1900–1929', '1930 后'], 0, null, 'segmented').replace('data-seg', 'data-seg data-imp-era')}</div>
        ${P.r5.stats([{ v: '3,482', l: '个年份已上图', raw: true }, { v: '1,206', l: '位玩家贡献', raw: true }, { v: String(mine.length), l: '来自你' }])}
        ${P.r5.sec('上海的年轮')}${hist}
        ${P.r5.sec('你的贡献', mine.length ? { t: en() ? `${ok} confirmed` : `${ok} 个已确认`, on: { toast: en() ? `${ok} confirmed` : `${ok} 个已确认` } } : null)}
        ${mine.length ? list : `${P.r5.empty({ seal: '年', title: '还没有贡献年份', action: { t: '试试「老建筑年份线索」', on: { push: 'topic-detail' } } })}`}
        <div class="r5-gap"></div>${P.r5.list([
          { icon: 'info', tint: '#3A3129', title: '贡献怎么被使用', on: { sheet: 'imp-how' } },
          { icon: 'person', tint: '#3A3129', title: '署名方式', value: '探索者', on: { asheet: { title: '在地图上怎么署名', items: [{ t: '显示我的昵称', toast: '署名：探索者' }, { t: '匿名', toast: '之后的贡献将匿名显示' }] } } },
        ])}
        <div class="r5-gap" style="height:16px"></div>${P.r5.list([{ cls: 'imp-danger', title: '撤回我的全部贡献', chev: false, on: { dialog: { title: '撤回全部贡献？', msg: '已被其他玩家确认的年份会保留，但不再显示你的署名。', ok: '撤回', danger: true, then: { toast: '已撤回，地图会在几分钟内更新' } } } }])}
        <div style="height:120px"></div></div>`;
    },
    bind: (root, { state }) => {
      const map = root.querySelector('[data-imp-map]'); if (!map) return;
      const pop = map.querySelector('[data-imp-pop]'); const mine = state === 'mine-empty' ? [] : MINE;
      const show = (btn) => {
        map.querySelectorAll('.imp-dot.sel').forEach((x) => x.classList.remove('sel'));
        if (!btn) { pop.classList.remove('on'); return; }
        btn.classList.add('sel');
        const k = btn.dataset.impDot; const isMe = k[0] === 'm'; const o = isMe ? mine[+k.slice(1)] : COMMUNITY[+k.slice(1)];
        const title = isMe ? esc(o.b) : (en() ? 'Found by other players' : '其他玩家的发现');
        const sub = isMe ? (en() ? `Found ${md(o.d)} · ${o.ok ? 'on the map' : 'pending'}` : `${md(o.d)} · ${o.ok ? '已上图' : '待确认'}`) : (en() ? `Confirmed by ${o.c} players` : `${o.c} 位玩家确认`);
        pop.innerHTML = `<span class="yr${isMe ? '' : ' c'}">${o.y}</span><div class="tx"><b>${title}</b><span>${sub}</span></div>`;
        pop.classList.add('on');
        try { (window.Proto && window.Proto.haptic ? window.Proto.haptic('light') : 0); } catch (_) { /* haptic: selection */ }
      };
      map.addEventListener('click', (e) => { const b = e.target.closest('.imp-dot'); show(b && !b.classList.contains('sel') ? b : null); });
      if (mine.length) setTimeout(() => { if (root.isConnected) show(map.querySelector('[data-imp-dot="m8"]')); }, reduce() ? 0 : 700);
      const seg = root.querySelector('[data-imp-era]');
      if (seg) seg.addEventListener('click', (e) => {
        const b = e.target.closest('button[data-p]'); if (!b) return; const [a, z] = ERAS[+b.dataset.p];
        map.querySelectorAll('.imp-dot').forEach((d) => { const y = +d.dataset.y; d.classList.toggle('off', y < a || y > z); });
        show(null);
      });
    },
  });
})(window.Proto);
