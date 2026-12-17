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

  /* ---------------- styles ---------------- */
  const css = `
.imp{--imp-serif:ui-serif,"New York","Songti SC","STSong",Georgia,serif;--imp-warm:#FFB86B;--imp-mine:#FFD60A}
.imp-eyebrow{margin:-4px 16px 0;font:600 13px var(--sys);color:var(--ink3);letter-spacing:.02em}
.imp-hero{margin:22px 16px 6px}
.imp-hero .l1{font:400 20px/1.35 var(--imp-serif);color:var(--ink2)}
.imp-num{display:flex;align-items:baseline;gap:6px;margin:2px 0 4px;font:900 italic 104px/0.92 var(--sysd);letter-spacing:-5px;font-variant-numeric:tabular-nums;color:#fff}
.imp-num small{font:700 34px var(--sysd);letter-spacing:-1px;color:var(--ink2)}
.imp-num .dec{font-size:56px;letter-spacing:-2px;color:var(--ink2)}
.imp-hero .l2{font:400 24px/1.35 var(--imp-serif);color:var(--ink)}
.imp-hero .l2 b{font:800 34px var(--sysd);letter-spacing:-1px;color:#fff;padding:0 2px;font-variant-numeric:tabular-nums}
.imp-spark{display:flex;align-items:flex-end;gap:3px;height:46px;margin:20px 16px 4px}
.imp-spark i{flex:1;border-radius:3px;background:rgba(255,255,255,.88);min-height:3px;transform-origin:bottom;animation:impGrow .7s var(--ease) both}
.imp-spark i.z{background:rgba(255,255,255,.16)}
.imp-spark i.f{background:none;border-bottom:2px dotted rgba(255,255,255,.18);border-radius:0;animation:none}
.imp-spark-l{display:flex;justify-content:space-between;margin:0 16px;font:500 12px var(--sys);color:var(--ink3)}
@keyframes impGrow{from{transform:scaleY(0)}}
.imp-metrics{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin:22px 16px 6px}
.imp-metrics>div{padding:14px 12px 12px;border-radius:16px;background:rgba(255,255,255,.06);border:.5px solid rgba(255,255,255,.08)}
.imp-metrics b{display:block;font:800 28px var(--sysd);letter-spacing:-.8px;font-variant-numeric:tabular-nums}
.imp-metrics span{font:500 12px var(--sys);color:var(--ink3)}
.imp-h{display:flex;align-items:baseline;justify-content:space-between;margin:34px 16px 4px}
.imp-h h3{margin:0;font:700 20px var(--sysd);letter-spacing:-.2px}
.imp-h span{font:500 13px var(--sys);color:var(--ink3)}
.imp-lede{margin:2px 16px 14px;font:400 15px/1.45 var(--imp-serif);color:var(--ink2)}
.imp-shop{display:flex;gap:14px;align-items:center;padding:10px 16px;cursor:pointer;min-height:44px}
.imp-shop:active{background:rgba(255,255,255,.05)}
.imp-shop img{width:72px;height:72px;border-radius:16px;object-fit:cover;flex:0 0 auto;background:#222}
.imp-shop .tx{flex:1;min-width:0}
.imp-shop .tx b{display:block;font:600 17px var(--sysd)}
.imp-shop .tx .w{display:block;font:500 12px var(--sys);color:var(--ink3);margin-top:1px}
.imp-shop .tx .d{display:block;font:400 13px/1.35 var(--sys);color:var(--ink2);margin-top:5px}
.imp-shop .vt{font:600 12px var(--sys);color:var(--ink3);text-align:right;flex:0 0 auto}
.imp-shop .vt svg{display:block;margin:6px 0 0 auto;opacity:.45}
.imp-note{margin:8px 16px 0;padding:12px 14px;border-radius:12px;background:rgba(255,255,255,.04);font:400 13px/1.45 var(--sys);color:var(--ink3)}
.imp-card{margin:0 16px;border-radius:22px;overflow:hidden;background:rgba(255,255,255,.06);border:.5px solid rgba(255,255,255,.1);cursor:pointer;position:relative}
.imp-card:active{transform:scale(.985)}
.imp-card{transition:transform .25s var(--spring)}
.imp-her{display:grid;grid-template-columns:1fr 118px;gap:0}
.imp-her .tx{padding:18px 16px 16px}
.imp-her .q{font:400 20px/1.4 var(--imp-serif)}
.imp-her .q b{font:800 24px var(--sysd);color:#fff;letter-spacing:-.5px}
.imp-her .q em{font-style:normal;color:#fff;white-space:nowrap}
.imp-her .mm{position:relative;background:#0d1320 url(assets/gameplay/map-9914601-dark.jpg) 58% 30%/300% no-repeat}
.imp-her .mm i{position:absolute;width:7px;height:7px;margin:-3.5px;border-radius:50%;background:var(--imp-mine);box-shadow:0 0 0 3px rgba(255,214,10,.22)}
.imp-tl{position:relative;height:58px;margin:0 16px 14px}
.imp-tl::before{content:"";position:absolute;left:0;right:0;top:26px;border-top:1px solid rgba(255,255,255,.18)}
.imp-tl i{position:absolute;top:22px;width:9px;height:9px;margin-left:-4.5px;border-radius:50%;background:var(--imp-mine);box-shadow:0 0 0 2px #1b1b1e}
.imp-tl i.p{background:#1b1b1e;border:1.5px solid var(--imp-mine)}
.imp-tl span{position:absolute;top:38px;font:600 12px var(--sys);color:var(--ink3);transform:translateX(-50%);font-variant-numeric:tabular-nums}
.imp-club{display:flex;gap:14px;align-items:center;padding:14px 16px}
.imp-club img.c{width:60px;height:60px;border-radius:16px;object-fit:cover}
.imp-club .q{flex:1;font:400 17px/1.4 var(--imp-serif)}
.imp-club .q b{font:800 24px var(--sysd);color:#fff}
.imp-walks{display:flex;gap:8px;padding:0 16px 16px;flex-wrap:wrap}
.imp-walks span{font:500 12px var(--sys);padding:6px 10px;border-radius:100px;background:rgba(255,255,255,.08);color:var(--ink2)}
.imp-faces{display:flex;padding-left:8px}
.imp-faces img{width:28px;height:28px;border-radius:50%;margin-left:-8px;border:2px solid #222;background:#444}
.imp-pills{display:flex;gap:8px;flex-wrap:wrap;margin:30px 16px 0}
.imp-pill{height:44px;padding:0 18px;border-radius:100px;border:0;display:inline-flex;align-items:center;gap:8px;font:600 15px var(--sys);cursor:pointer;background:rgba(255,255,255,.1);color:var(--ink);transition:transform .2s var(--spring)}
.imp-pill:active{transform:scale(.95)}
.imp-pill.pri{background:#F8F8F8;color:#0A0A0A}
.imp-pill svg{width:18px;height:18px}
.imp-cta{margin:14px 16px 0}
.imp-link{display:flex;align-items:center;justify-content:center;gap:4px;margin:18px 16px 0;min-height:44px;font:500 13px var(--sys);color:var(--ink3);cursor:pointer}
.imp-first{margin:18px 16px 0;padding:16px;border-radius:22px;background:linear-gradient(135deg,rgba(255,184,107,.16),rgba(255,184,107,.04));border:.5px solid rgba(255,184,107,.25)}
.imp-first b{display:block;font:700 17px var(--sysd);margin-bottom:4px}
.imp-first p{margin:0;font:400 13px/1.45 var(--sys);color:var(--ink2)}
/* share card */
.imp-sc{margin:4px 16px 16px;border-radius:28px;overflow:hidden;position:relative;aspect-ratio:4/5;background:#0d1320;color:#fff;box-shadow:0 20px 50px rgba(0,0,0,.45)}
.imp-sc .bg{position:absolute;inset:0;background:url(assets/gameplay/map-9914601-dark.jpg) center/cover;opacity:.55}
.imp-sc .bg::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(13,19,32,.1),rgba(13,19,32,.92) 70%)}
.imp-sc .in{position:absolute;inset:0;padding:22px;display:flex;flex-direction:column}
.imp-sc .top{display:flex;justify-content:space-between;font:600 12px var(--sys);letter-spacing:.08em;color:rgba(255,255,255,.75)}
.imp-sc .big{margin-top:auto;font:800 78px/0.9 var(--sysd);letter-spacing:-4px}
.imp-sc .big small{font:700 24px var(--sysd);letter-spacing:-.5px;color:rgba(255,255,255,.75)}
.imp-sc .s{font:400 17px/1.4 var(--imp-serif);margin-top:8px}
.imp-sc .s b{color:var(--imp-warm);font:800 20px var(--sysd)}
.imp-sc .row3{display:flex;gap:18px;margin-top:14px;padding-top:12px;border-top:.5px solid rgba(255,255,255,.2);font:500 12px var(--sys);color:rgba(255,255,255,.75)}
.imp-sc .row3 b{display:block;font:800 20px var(--sysd);color:#fff}
.imp-sc svg.rt{position:absolute;left:0;top:0;width:100%;height:62%}
.imp-share-acts{display:grid;grid-template-columns:repeat(4,1fr);gap:8px;margin:0 16px 10px}
.imp-share-acts button{display:flex;flex-direction:column;align-items:center;gap:6px;background:none;border:0;color:var(--ink2);font:500 12px var(--sys);cursor:pointer;min-height:44px}
.imp-share-acts button span{width:56px;height:56px;border-radius:50%;display:grid;place-items:center;background:rgba(255,255,255,.1);color:#fff}
/* 老城记忆 map */
.imp-map{position:relative;margin:6px 16px 0;border-radius:22px;overflow:hidden;aspect-ratio:1/1.02;background:#0d1320 url(assets/gameplay/map-9914601-dark.jpg) center/cover}
.imp-map::after{content:"";position:absolute;inset:0;pointer-events:none;background:radial-gradient(120% 90% at 60% 40%,transparent 55%,rgba(10,10,11,.35))}
/* AUDIT-5 P1-20: the dots sit on the real roam dark city tiles (same asset as the 漫游 root), lifted so the streets read */
.imp-mapimg{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;filter:brightness(1.9) contrast(1.15) saturate(1.1);pointer-events:none}
.imp-dot{position:absolute;width:44px;height:44px;margin:-22px;border:0;padding:0;background:none;cursor:pointer;z-index:1;display:grid;place-items:center;transition:opacity .3s,transform .3s var(--spring)}
.imp-dot i{width:7px;height:7px;border-radius:50%;background:var(--imp-warm);opacity:.62;box-shadow:0 0 8px rgba(255,184,107,.55)}
.imp-dot.me{z-index:2}
.imp-dot.me i{width:11px;height:11px;opacity:1;background:var(--imp-mine);box-shadow:0 0 0 3px rgba(255,214,10,.28),0 0 14px rgba(255,214,10,.7)}
.imp-dot.me.p i{background:#0d1320;border:2px solid var(--imp-mine)}
.imp-dot.off{opacity:.08;transform:scale(.6);pointer-events:none}
.imp-dot.sel i{transform:scale(1.5)}
.imp-pop{position:absolute;left:12px;right:12px;bottom:12px;z-index:3;padding:12px 14px;border-radius:16px;background:rgba(28,28,30,.72);backdrop-filter:blur(20px) saturate(170%);-webkit-backdrop-filter:blur(20px) saturate(170%);border:.5px solid rgba(255,255,255,.14);display:flex;gap:12px;align-items:center;transform:translateY(8px);opacity:0;transition:transform .35s var(--spring),opacity .2s;pointer-events:none}
.imp-pop.on{transform:none;opacity:1;pointer-events:auto}
.imp-pop .yr{font:800 28px var(--sysd);letter-spacing:-1px;font-variant-numeric:tabular-nums;color:var(--imp-mine)}
.imp-pop .yr.c{color:var(--imp-warm)}
.imp-pop .tx{flex:1;min-width:0}
.imp-pop .tx b{display:block;font:600 15px var(--sys)}
.imp-pop .tx span{display:block;font:400 12px var(--sys);color:var(--ink2)}
.imp-legend{display:flex;gap:16px;margin:12px 16px 0;font:500 12px var(--sys);color:var(--ink3)}
.imp-legend i{display:inline-block;width:9px;height:9px;border-radius:50%;margin-right:6px;vertical-align:-1px}
.imp-stat{display:flex;gap:22px;margin:18px 16px 0}
.imp-stat b{display:block;font:800 28px var(--sysd);letter-spacing:-1px;font-variant-numeric:tabular-nums}
.imp-stat span{font:500 12px var(--sys);color:var(--ink3)}
.imp-hist{display:flex;align-items:flex-end;gap:5px;height:96px;margin:14px 16px 0}
.imp-hist>div{flex:1;display:flex;flex-direction:column;justify-content:flex-end;height:100%;position:relative}
.imp-hist .c{background:rgba(255,184,107,.34);border-radius:4px 4px 0 0;animation:impGrow .7s var(--ease) both}
.imp-hist .m{position:absolute;left:0;right:0;bottom:0;background:var(--imp-mine);border-radius:4px 4px 0 0}
.imp-hist-l{display:flex;gap:5px;margin:6px 16px 0}
.imp-hist-l span{flex:1;text-align:center;font:500 12px var(--sys);color:var(--ink3);font-variant-numeric:tabular-nums}
.imp-yr{display:flex;align-items:center;gap:14px;padding:11px 16px;min-height:44px}
.imp-yr+.imp-yr{border-top:.5px solid var(--line)}
.imp-yr .y{font:800 20px var(--sysd);width:58px;font-variant-numeric:tabular-nums;color:var(--imp-mine);letter-spacing:-.5px}
.imp-yr .tx{flex:1;min-width:0}
.imp-yr .tx b{display:block;font:500 15px var(--sys)}
.imp-yr .tx span{display:block;font:400 12px var(--sys);color:var(--ink3)}
.imp-how{margin:0 16px;counter-reset:h}
.imp-how>div{display:flex;gap:14px;padding:14px 0}
.imp-how>div+div{border-top:.5px solid var(--line)}
.imp-how>div::before{counter-increment:h;content:counter(h);flex:0 0 28px;height:28px;border-radius:50%;background:rgba(255,255,255,.1);display:grid;place-items:center;font:700 13px var(--sysd)}
.imp-how b{display:block;font:600 15px var(--sys);margin-bottom:3px}
.imp-how p{margin:0;font:400 13px/1.5 var(--sys);color:var(--ink2)}
@media (prefers-reduced-motion: reduce){.imp-spark i,.imp-hist .c{animation:none}.imp-dot,.imp-pop{transition:opacity .2s}}
.phone.reduce-motion .imp-spark i,.phone.reduce-motion .imp-hist .c{animation:none}
`;
  const st = document.createElement('style'); st.id = 'imp-style'; st.textContent = css; document.head.appendChild(st);

  /* ---------------- impact-month ---------------- */
  const heroHtml = (d) => {
    const whole = Math.floor(d.km); const dec = Math.round((d.km - whole) * 10);
    const l1 = en() ? 'This month you walked' : '这个月你走了';
    const l2 = en() ? `and supported <b>${d.shops}</b> independent ${d.shops === 1 ? 'shop' : 'shops'}` : `光顾了 <b>${d.shops}</b> 家独立小店`;
    return `<div class="imp-hero" role="text" aria-label="${esc(en() ? `This month you walked ${d.km} km and supported ${d.shops} independent shops` : `这个月你走了 ${d.km} 公里，光顾了 ${d.shops} 家独立小店`)}">
      <div class="l1">${l1}</div>
      <div class="imp-num"><span data-imp-count="${whole}">${whole}</span><span class="dec">.${dec}</span><small>km</small></div>
      <div class="l2">${l2}</div></div>`;
  };
  const sparkHtml = (d) => {
    const max = Math.max(...d.daily, 1);
    const bars = Array.from({ length: 31 }, (_, i) => {
      if (i >= d.daily.length) return '<i class="f"></i>';
      const v = d.daily[i]; return `<i class="${v ? '' : 'z'}" style="height:${v ? Math.max(8, (v / max) * 100) : 6}%;animation-delay:${(i * 0.025).toFixed(3)}s"></i>`;
    }).join('');
    return `<div class="imp-spark" aria-hidden="true">${bars}</div><div class="imp-spark-l"><span>${en() ? 'Dec 1' : '12月1日'}</span><span>${en() ? 'Today' : '今天'}</span><span>${en() ? 'Dec 31' : '12月31日'}</span></div>`;
  };
  const metricsHtml = (d) => `<div class="imp-metrics">
    <div><b>${d.years}</b><span>建筑年份</span></div>
    <div><b>${d.club}</b><span>俱乐部同行</span></div>
    <div><b>${d.lit}</b><span>新点亮街区</span></div></div>`;
  const shopRow = (s) => `<div class="imp-shop" role="link"${A(s.on)} aria-label="${esc(s.n)}"><img src="${s.img}" alt="" loading="lazy"><div class="tx"><b>${esc(s.n)}</b><span class="w">${esc(s.where)}</span><span class="d">${esc(s.did)}</span></div><div class="vt">${md(s.when)}${s.visits > 1 ? `<br>${en() ? `${s.visits} visits` : `去了 ${s.visits} 次`}` : ''}${I('chev', 14)}</div></div>`;
  const shopsHtml = (d) => `<div class="imp-h"><h3>你光顾的独立小店</h3></div>
    <div class="imp-lede">每一站都是店主自己开的小店。你走进去，城市就多了一点生意。</div>
    <div class="group" style="padding:6px 0">${d.list.map(shopRow).join('')}</div>
    <div class="imp-note">「独立小店」指非连锁、由店主自己经营的门店：入驻时由商家申报，城瘾到店核实后才会标注。</div>`;
  const timelineHtml = (list) => {
    const y0 = 1860, y1 = 1950; const pos = (y) => ((y - y0) / (y1 - y0)) * 100;
    return `<div class="imp-tl" aria-hidden="true">${list.map((m) => `<i class="${m.ok ? '' : 'p'}" style="left:${pos(m.y).toFixed(1)}%"></i>`).join('')}${[1870, 1900, 1930].map((y) => `<span style="left:${pos(y)}%">${y}</span>`).join('')}</div>`;
  };
  const heritageHtml = (d, list) => `<div class="imp-h"><h3>老城记忆</h3></div>
    <div class="imp-card"${A({ push: 'impact-memory' })} role="link" aria-label="${esc(en() ? 'Open the Old City Memory map' : '打开老城记忆地图')}">
      <div class="imp-her"><div class="tx"><div class="q">${en() ? `You uncovered <b>${d.years}</b> building years, now part of the <em>Old City Memory</em> map` : `你发现了 <b>${d.years}</b> 个建筑年份，已收入<em>「老城记忆」</em>地图`}</div></div>
        <div class="mm" aria-hidden="true">${list.map((m) => `<i style="left:${Math.min(92, Math.max(8, (m.x - 40) * 3)).toFixed(0)}%;top:${Math.min(92, Math.max(8, (m.yy - 10) * 1.6)).toFixed(0)}%"></i>`).join('')}</div></div>
      ${timelineHtml(list)}</div>`;
  const clubHtml = (d) => {
    if (!d.club) {
      return `<div class="imp-h"><h3>和俱乐部一起走</h3></div><div class="imp-card" style="cursor:default"><div class="imp-club"><span style="width:60px;height:60px;border-radius:16px;background:rgba(255,255,255,.08);display:grid;place-items:center">${I('people', 26)}</span><div class="q" style="font-size:15px">夜里结伴走更安心，也更好玩。找一个附近的俱乐部，下次一起出发。</div></div><div style="padding:0 16px 16px"><button class="imp-pill"${A({ tab: 'clubs' })}>找俱乐部</button></div></div>`;
    }
    const c = P.data.clubs[0];
    return `<div class="imp-h"><h3>和俱乐部一起走</h3></div>
    <div class="imp-card"${A({ push: 'club-detail', params: { id: c.id } })} role="link" aria-label="${esc(c.name)}">
      <div class="imp-club"><img class="c" src="${c.img}" alt=""><div class="q">${en() ? `You walked with <em style="font-style:normal">${esc('外滩夜行俱乐部')}</em> <b>${d.club}</b> times` : `你和外滩夜行俱乐部一起走了 <b>${d.club}</b> 次`}</div></div>
      <div class="imp-walks"><span>${md('2026-12-03')} · 外滩源</span><span>${md('2026-12-06')} · 苏州河</span><span>${md('2026-12-10')} · 北外滩</span><span class="imp-faces" style="background:none;padding:0 0 0 6px"><img src="assets/member/memoji-1.webp" alt=""><img src="assets/member/memoji-2.webp" alt=""><img src="assets/member/memoji-3.webp" alt=""></span></div></div>`;
  };

  P.page({
    id: 'impact-month', title: '本月足迹', area: '漫游工具', route: null,
    states: ['normal', 'first-month', 'empty', 'loading', 'error', 'signed-out'],
    bg: 'assets/fe-night.jpg',
    nav: { right: [{ icon: 'share', label: '分享本月足迹卡', on: { sheet: 'impact-card' } }] },
    render: ({ state }) => {
      const eyebrow = `<div class="imp-eyebrow">${en() ? 'December 2026 · Shanghai' : '2026 年 12 月 · 上海'}</div>`;
      // state gap (create area): the month is the player's own data — it loads, can fail, and needs sign-in
      if (state === 'loading') return `<div class="imp">${eyebrow}${ui.skeleton('cards')}</div>`;
      if (state === 'error') return `<div class="imp">${eyebrow}${ui.error({ detail: '本月足迹没有加载出来，检查网络后重试' })}</div>`;
      if (state === 'signed-out') return `<div class="imp">${eyebrow}${ui.signedOut({ detail: '登录后查看你这个月走过的路、光顾的小店' })}</div>`;
      if (state === 'empty') {
        return `<div class="imp">${eyebrow}<div style="height:40px"></div>${ui.empty({ icon: 'route', title: '这个月还没有出门', detail: '走一段路，这里会记下你光顾的小店、发现的老建筑和一起走过的人。', action: { label: '开始漫游', on: { tab: 'roam' } } })}
          <div class="imp-link"${A({ push: 'impact-memory' })}>看看大家的老城记忆地图 ${I('chev', 12)}</div></div>`;
      }
      const d = MONTH[state] || MONTH.normal; const mine = state === 'first-month' ? MINE.slice(0, 2) : MINE;
      return `<div class="imp">${eyebrow}${heroHtml(d)}${sparkHtml(d)}${metricsHtml(d)}
        ${state === 'first-month' ? '<div class="imp-first"><b>你在城瘾的第一个月</b><p>数字还小，但每一步都算数。多走几次，这一页会越来越满。</p></div>' : ''}
        ${shopsHtml(d)}${heritageHtml(d, mine)}${clubHtml(d)}
        <div class="imp-pills"><button class="imp-pill pri"${A({ sheet: 'impact-card' })}>${I('share', 18)}分享本月足迹卡</button><button class="imp-pill"${A({ push: 'roam-history' })}>${I('route', 18)}本月路线</button></div>
        <div class="imp-link"${A({ push: 'tools-monthly-recap' })}>查看完整月度数据 ${I('chev', 12)}</div><div style="height:120px"></div></div>`;
    },
    sheets: {
      'impact-card': ({ state }) => {
        const d = MONTH[state] || MONTH.normal;
        return { full: true, html: `<h4>本月足迹卡</h4>
          <div class="imp"><div class="imp-sc" role="img" aria-label="${esc(en() ? `Share card: ${d.km} km, ${d.shops} independent shops, ${d.years} building years` : `足迹卡：${d.km} 公里，${d.shops} 家独立小店，${d.years} 个建筑年份`)}"><div class="bg"></div>
            <svg class="rt" viewBox="0 0 100 100" preserveAspectRatio="none" aria-hidden="true"><path d="M18 78 C30 60 34 64 44 52 S60 40 58 28 S70 18 82 20" fill="none" stroke="#FFB86B" stroke-width="1.4" stroke-linecap="round" stroke-dasharray="0.1 3.2" vector-effect="non-scaling-stroke"/></svg>
            <div class="in"><div class="top"><span>CHEIN · 城瘾</span><span>${en() ? 'DEC 2026' : '2026.12'}</span></div>
              <div class="big">${d.km}<small> km</small></div>
              <div class="s">${en() ? `and <b>${d.shops}</b> independent shops along the way` : `一路光顾了 <b>${d.shops}</b> 家独立小店`}</div>
              <div class="row3"><div><b>${d.years}</b>${en() ? 'building years' : '建筑年份'}</div><div><b>${d.club}</b>${en() ? 'club walks' : '俱乐部同行'}</div><div><b>${d.lit}</b>${en() ? 'new blocks' : '新街区'}</div></div></div></div></div>
          <div class="imp-share-acts">${[['微信好友', 'bubble'], ['朋友圈', 'sparkle'], ['小红书', 'heart'], ['保存图片', 'down']].map(([t, ic]) => `<button${A({ toast: (en() ? 'Ready: ' : '已准备：') + t })}><span>${I(ic, 22)}</span>${t}</button>`).join('')}</div>
          <div class="group-foot" style="margin:6px 24px 24px;text-align:center">卡片不显示具体路线、家附近的位置和时间，只显示本月总数。</div>` };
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
  const PHOTOS = ['assets/fe-night.jpg', 'assets/shanghai-slice.jpg', 'assets/flavor-tour.jpg', 'assets/city-camera.jpg', 'assets/treasure-hunter.jpg', 'assets/midlife-day.jpg'];
  const memStatus = (m) => (m.b === '中国银行大楼' ? 'disputed' : m.b === '百老汇大厦' ? 'pending' : 'confirmed');
  const STATUS_LABEL = { confirmed: '已确认', pending: '待确认', disputed: '有争议' };
  const WAIT = [
    { b: '圆明园路 33 号', y: 1928, confirms: 1, disputes: 0, photo: 'assets/shanghai-slice.jpg', mine: false },
    { b: '四川中路 220 号', y: 1916, confirms: 1, disputes: 0, photo: 'assets/fe-night.jpg', mine: false },
  ];
  let memArg = null;
  const memPack = (o) => encodeURIComponent(JSON.stringify(o));
  const memCard = (o) => `<div class="nrc-memcard nrc-acard" data-mem-open="${memPack(o)}" role="button"><img src="${o.photo}" alt=""><div class="tx"><b>${esc(o.b)}</b><span>${o.mine ? md(o.d) + ' · ' : ''}${STATUS_LABEL[o.status]} · ${o.confirms} 人确认${o.disputes ? ' · ' + o.disputes + ' 人异议' : ''}</span></div><span class="yr">${o.y}</span></div>`;
  document.addEventListener('click', (e) => {
    const sub = e.target.closest('[data-mem-submit]');
    if (sub) {
      const sheet = sub.closest('#sheet');
      const year = +((sheet && sheet.querySelector('[data-mem-year]') || {}).value);
      const name = ((sheet && sheet.querySelector('[data-mem-name]') || {}).value || '').trim();
      if (!name) { P.toast('写上建筑名字'); return; }
      if (!(year >= 1800 && year <= 2026)) { P.toast('年份要在 1800 到 2026 之间'); return; }
      P.toast('已提交，等待其他玩家确认');
      P.closeOverlays();
      return;
    }
    const vote = e.target.closest('[data-mem-vote]');
    if (!vote) return;
    const sheet = vote.closest('#sheet');
    const chip = sheet && sheet.querySelector('[data-mem-chip]');
    const yes = vote.dataset.memVote === 'yes';
    if (chip) chip.textContent = yes ? '已确认' : '有争议';
    P.toast(yes ? '已确认这个年份' : '已标为有争议');
    if (P.haptic) P.haptic('selection');
  });
  P.page({
    id: 'impact-memory', title: '老城记忆', area: '漫游工具', route: null,
    states: ['normal', 'empty', 'mine-empty', 'loading', 'error', 'offline', 'signed-out', 'pending-review', 'confirmed', 'disputed'],
    bg: 'assets/gameplay/map-9914601-dark.jpg',
    nav: ({ state }) => {
      const bare = state === 'loading' || state === 'error' || state === 'signed-out';
      return { title: '老城记忆', clear: !bare, right: [{ icon: 'info', label: '贡献怎么被使用', on: { toast: '向下滑动查看说明' } }, { icon: 'plus', label: '提交发现', on: { sheet: 'submit' } }] };
    },
    sheets: {
      submit: () => `<h4>提交一处发现</h4><div class="pad gap12"><button class="btn secondary" data-toast="已选择照片">${I('camera', 18)}添加照片</button><div class="small muted">位置 · 外滩源一带，已定位</div><div class="field" style="margin:0"><input data-mem-name aria-label="建筑名字" placeholder="建筑名字"></div><div class="field" style="margin:0"><input data-mem-year aria-label="年份" inputmode="numeric" placeholder="年份，例如 1924" value="1924"></div><button class="btn primary" type="button" data-mem-submit>提交</button><div class="tiny muted">提交后进入待确认，要有其他玩家拍到同一个年份才会上图。</div></div>`,
      'mem-find': () => {
        const o = memArg || { b: '圆明园路 33 号', y: 1928, status: 'pending', confirms: 1, disputes: 0, photo: PHOTOS[1], mine: false };
        const chip = STATUS_LABEL[o.status] || '待确认';
        return `<h4>${esc(o.b)}</h4><div class="pad gap12"><img src="${o.photo}" alt="" style="width:100%;height:160px;object-fit:cover;border-radius:16px"><div class="row"><span class="yr" style="font:800 italic 28px var(--sysd);color:#FFD60A">${o.y}</span><span class="chip" data-mem-chip>${chip}</span></div><div class="small muted">${o.confirms || 0} 人确认${o.disputes ? ' · ' + o.disputes + ' 人认为年份不同' : ''}${o.mine ? ' · 这是你的贡献' : ''}</div>${o.mine ? '<div class="tiny muted">你的发现正在用其他玩家的照片核对。</div>' : '<div class="row"><button class="btn secondary" type="button" data-mem-vote="no">年份不对</button><button class="btn primary" type="button" data-mem-vote="yes">我看到的也是这个年份</button></div>'}</div>`;
      },
    },
    render: ({ state }) => {
      if (state === 'loading') return `<div class="imp">${ui.skeleton('detail')}</div>`;
      if (state === 'error') return `<div class="imp">${ui.error({ detail: '老城记忆地图没有加载出来，检查网络后重试' })}</div>`;
      if (state === 'signed-out') return `<div class="imp">${ui.signedOut({ detail: '登录后查看你发现的老建筑，也可以确认别人的发现' })}</div>`;
      const none = state === 'empty' || state === 'mine-empty';
      const mine = none ? [] : MINE.map((m, i) => Object.assign({ photo: PHOTOS[i % PHOTOS.length], status: memStatus(m), confirms: memStatus(m) === 'disputed' ? 2 : memStatus(m) === 'pending' ? 1 : 3 + (i % 4), disputes: memStatus(m) === 'disputed' ? 3 : 0, mine: true }, m));
      const confirmedN = mine.filter((m) => m.status === 'confirmed').length;
      const pendingN = mine.filter((m) => m.status === 'pending').length;
      const disputeN = mine.filter((m) => m.status === 'disputed').length;
      const dots = COMMUNITY.map((c, i) => `<button class="imp-dot" style="left:${c.x}%;top:${c.yy}%" data-imp-dot="c${i}" data-y="${c.y}" aria-label="${esc('社区贡献：' + c.y + ' 年')}"><i></i></button>`).join('')
        + mine.map((m, i) => `<button class="imp-dot me${m.status === 'confirmed' ? '' : ' p'}" style="left:${m.x}%;top:${m.yy}%" data-imp-dot="m${i}" data-y="${m.y}" aria-label="${esc('你的发现：' + m.b + ' ' + m.y + ' 年')}"><i></i></button>`).join('');
      const banner = state === 'offline' ? `<div class="banner" style="margin:8px 16px">${I('warn', 16)}网络不通，显示的是上次同步的发现</div>`
        : state === 'pending-review' ? `<div class="banner" style="margin:8px 16px">百老汇大厦还在等其他玩家确认</div>`
          : state === 'confirmed' ? `<div class="banner" style="margin:8px 16px">${I('check', 16)}你的发现已有玩家确认</div>`
            : state === 'disputed' ? `<div class="banner" style="margin:8px 16px">中国银行大楼的年份有不同说法</div>` : '';
      const focus = state === 'pending-review' ? '百老汇大厦' : state === 'disputed' ? '中国银行大楼' : '';
      const ordered = focus ? mine.filter((m) => m.b === focus).concat(mine.filter((m) => m.b !== focus)) : mine;
      return `<div class="imp">
        ${banner}
        <div data-nrc-liquid><div class="tiny" data-hero-title="老城记忆" data-nrc-title>老城记忆</div><div class="nrc-giant">${mine.length}</div><div class="nrc-unit">处建筑</div></div>
        <div class="nrc-grid"><div><b>${confirmedN}</b><span>已确认</span></div><div><b>${pendingN}</b><span>待确认</span></div><div><b>${disputeN}</b><span>争议</span></div><div><b>${mine.length}</b><span>我的贡献</span></div><div><b>3482</b><span>全城</span></div><div><b>1206</b><span>玩家</span></div></div>
        ${none ? `<div class="pad">${ui.empty({ icon: 'camera', title: '还没有发现', detail: '走到老建筑门口，拍下门牌或奠基石上的年份。', action: { label: '提交一处发现', on: { sheet: 'submit' } } })}</div>` : ''}
        <div class="imp-map" data-imp-map><img class="imp-mapimg" src="assets/gameplay/map-9914601-dark.jpg" alt="" aria-hidden="true">${dots}<div class="imp-pop" data-imp-pop aria-live="polite"></div></div>
        <div class="imp-legend"><span><i style="background:#FFD60A"></i>你的发现</span><span><i style="background:#FFB86B;opacity:.7"></i>其他玩家</span><span><i style="border:1.5px solid #FFD60A"></i>待确认</span></div>
        <div style="margin:12px 16px 0">${ui.seg(['全部', '1900 前', '1900–1929', '1930 后'], 0, null, 'segmented').replace('data-seg', 'data-seg data-imp-era')}</div>
        ${none ? '' : `<div class="imp-h"><h3>你发现的建筑</h3></div><div class="group">${ordered.map(memCard).join('')}</div>`}
        <div class="imp-h"><h3>等待你确认</h3><span>2 处</span></div>
        <div class="group">${WAIT.map((w) => memCard(Object.assign({ status: 'pending', mine: false, d: '' }, w))).join('')}</div>
        <div class="pad"><button class="btn primary" data-sheet="submit">${I('camera', 18)}提交一处发现</button></div>
        <div class="imp-h"><h3>你的贡献怎么被使用</h3></div>
        <div class="imp-how">
          <div><div><b>收录什么</b><p>只收录你在打卡照片里读到的年份，和这栋建筑的大致位置。</p></div></div>
          <div><div><b>怎么确认</b><p>至少 2 位玩家拍到同一个年份才会上图。还没对上的标「待确认」，不会算你答错。</p></div></div>
          <div><div><b>不收录什么</b><p>照片里的人脸和车牌上传前会自动打码；你的轨迹、到达时间和账号信息都不进入这张地图。</p></div></div>
          <div><div><b>用在哪里</b><p>地图对所有玩家免费开放。我们不出售这些数据，也不拿来做广告。如果档案馆或学校想用于研究，会先在这里告诉你，你可以退出。</p></div></div>
        </div>
        <div class="group" style="margin-top:18px">${ui.cell({ title: '署名方式', value: '探索者', on: { asheet: { title: '在地图上怎么署名', items: [{ t: '显示我的昵称', toast: '署名：探索者' }, { t: '匿名', toast: '之后的贡献将匿名显示' }] } } })}${ui.cell({ title: '撤回我的全部贡献', destructive: true, chev: false, on: { dialog: { title: '撤回全部贡献？', msg: '你发现的年份会从地图上移除；已经被其他玩家确认的年份会保留，但不再显示你的署名。', ok: '撤回', danger: true, then: { toast: '已撤回，地图会在几分钟内更新' } } } })}</div>
        <div style="height:120px"></div></div>`;
    },
    bind: (root, { state }) => {
      const map = root.querySelector('[data-imp-map]'); if (!map) return;
      const none = state === 'empty' || state === 'mine-empty';
      const mine = none ? [] : MINE;
      const pop = map.querySelector('[data-imp-pop]');
      const show = (btn) => {
        map.querySelectorAll('.imp-dot.sel').forEach((x) => x.classList.remove('sel'));
        if (!btn) { pop.classList.remove('on'); return; }
        btn.classList.add('sel');
        const k = btn.dataset.impDot; const isMe = k[0] === 'm'; const o = isMe ? mine[+k.slice(1)] : COMMUNITY[+k.slice(1)];
        const st = isMe ? STATUS_LABEL[memStatus(o)] : (o.c + ' 位玩家确认');
        pop.innerHTML = `<span class="yr${isMe ? '' : ' c'}">${o.y}</span><div class="tx"><b>${isMe ? esc(o.b) : '其他玩家的发现'}</b><span>${isMe ? '你在 ' + md(o.d) + ' 发现 · ' + st : st}</span></div>`;
        pop.classList.add('on');
        if (P.haptic) P.haptic('light');
      };
      map.addEventListener('click', (e) => { const b = e.target.closest('.imp-dot'); show(b && !b.classList.contains('sel') ? b : null); });
      if (mine.length && state !== 'pending-review' && state !== 'disputed') setTimeout(() => { if (root.isConnected) show(map.querySelector('[data-imp-dot="m8"]')); }, reduce() ? 0 : 700);
      if (state === 'pending-review') setTimeout(() => { if (root.isConnected) show(map.querySelector('[data-imp-dot="m10"]')); }, 400);
      if (state === 'disputed') setTimeout(() => { if (root.isConnected) show(map.querySelector('[data-imp-dot="m11"]')); }, 400);
      const seg = root.querySelector('[data-imp-era]');
      if (seg) seg.addEventListener('click', (e) => {
        const b = e.target.closest('button[data-p]'); if (!b) return; const [a, z] = ERAS[+b.dataset.p];
        map.querySelectorAll('.imp-dot').forEach((d) => { const y = +d.dataset.y; d.classList.toggle('off', y < a || y > z); });
        show(null);
      });
      root.addEventListener('click', (e) => {
        const card = e.target.closest('[data-mem-open]');
        if (!card || !root.contains(card)) return;
        try { memArg = JSON.parse(decodeURIComponent(card.dataset.memOpen)); } catch (_) { memArg = null; }
        P.openSheet('mem-find');
      });
    },
  });
  Object.assign(P.stateNames, { 'pending-review': '待确认', confirmed: '已确认', disputed: '有争议', 'mine-empty': '还没有发现' });
})(window.Proto);
