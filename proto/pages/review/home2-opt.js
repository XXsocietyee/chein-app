/* #/home2-opt — lane D3 (owner rule 12-22): home EXISTS in the mini-program, so it is OPTIMISED, not reinvented.
   This page renders the approved home (#/home: P.pages.home.render, which is the mini-program home as approved in
   owner-1219f) with the same structure and the same section order:
     toolbar (城市 · 搜索 · 通知) → 印章册 hero → 开始探索 → 我的票夹 → 推荐主题 → 附近 → 季节限定 → 发起 → 发现
   and only enhances it with design-language v2 details where they fit:
     · less badge noise — the bell's red "3" becomes a small dot, the 票夹 tile and the feed kickers go neutral,
       coloured status dots on the topic rail go grey; red stays only inside the stamp book (the seals);
     · clearer hierarchy — one hero idea (the 印章册); the 季节限定 card's red seal is quietened so it does not compete,
       grey footer text under 附近 and 发起 says what each group is for;
     · motif touch — 印仔 (the v2 seal mascot) peeks over the stamp-book card and signs off the 发现 feed;
     · the three games are TUCKED AWAY into one 玩法 row lower down (after 季节限定, before 发起) that opens the
       v2 games drawer — they never take a place in the main layout.
   Nothing on #/home changes; everything here is scoped to [data-page="home2-opt"]. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const SEL = '#stack .screen[data-page="home2-opt"]';

  const css = document.createElement('style');
  css.id = 'h2o-css';
  css.textContent = `
${SEL} .a1-bellb .a1-badge{min-width:0;width:9px;height:9px;padding:0;top:7px;right:8px;font-size:0;box-shadow:0 0 0 2px #15110D}
${SEL} .a1-sec .a1-row .li[style*="#B8281F"]{--t:#3A3128!important}
${SEL} .a1-dot i{background:var(--ink3)!important}
${SEL} .a1-dot{color:var(--ink3)!important}
${SEL} .h2o-kick-neutral{color:var(--ink3)!important}
${SEL} .h2o-quiet{filter:saturate(.35) brightness(.9);opacity:.75}
${SEL} .h2o-hero{position:relative}
${SEL} .h2o-mascot{position:absolute;right:92px;top:-24px;z-index:3;pointer-events:none;filter:drop-shadow(0 6px 10px rgba(0,0,0,.35))}
${SEL} .h2o-foot{margin:8px 20px 0;font:400 13px/1.45 var(--sys);color:var(--ink3)}
${SEL} .h2o-gamerow .h2o-games{display:flex!important;flex-direction:row!important;margin-top:0!important;align-items:center;margin-right:2px;flex:none}
${SEL} .h2o-games .gi{display:block;flex:none;width:36px;height:36px;border-radius:11px;background:#222 center/cover;box-shadow:0 0 0 2px var(--a1-card,#231D17);margin-left:-10px}
${SEL} .h2o-games .gi:first-child{margin-left:0}
${SEL} .h2o-gamerow{display:flex;align-items:center;gap:12px;min-height:68px;padding:0 16px;border-radius:24px;background:var(--a1-card,#231D17);cursor:pointer;margin:0 16px;transition:transform .18s var(--spring)}
${SEL} .h2o-gamerow:active{transform:scale(.98)}
${SEL} .h2o-gamerow .tx{flex:1;min-width:0}
${SEL} .h2o-gamerow b{display:block;font:600 16px var(--sysd);color:var(--ink)}
${SEL} .h2o-gamerow span{display:block;margin-top:2px;font-size:13px;color:var(--ink3);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
${SEL} .h2o-gamerow svg.cv{color:var(--ink3);flex:none}
${SEL} .h2o-end{display:flex;flex-direction:column;align-items:center;gap:6px;padding:18px 0 140px;font-size:13px;color:var(--ink3)}
`;
  document.head.appendChild(css);
  // wear the same player-dark home tokens as #/home
  if (P.a1 && P.a1.ids && P.a1.ids.indexOf('home2-opt') < 0) { P.a1.ids.push('home2-opt'); if (P.a1.refresh) P.a1.refresh(); }

  const GAMES = () => (P.v2 && P.v2.GAMES) || [
    { name: '城市大富翁', img: 'assets/gameplay/cover-9914601.jpg' },
    { name: '城市迷雾', img: 'assets/home-search/fog.jpg' },
    { name: '城市定向', img: 'assets/gameplay/cover-9913601.jpg' },
  ];
  const mascot = (z, look) => (P.v2 && P.v2.mascot ? P.v2.mascot('seal', z, { look }) : '');

  /* the single games entry — one row, lower down */
  const gamesSection = () => {
    const g = GAMES();
    const A1 = P.a1;
    const head = A1 && A1.head ? A1.head('玩法') : '<div class="a1-head"><h2>玩法</h2></div>';
    return `<section class="a1-sec h2o-play">${head}<div class="h2o-gamerow" role="button" tabindex="0" data-sheet="v2games" aria-label="玩法：${g.map((x) => esc(x.name)).join('、')}">
      <span class="h2o-games" aria-hidden="true">${g.map((x) => `<span class="gi" style="background-image:url(${x.img})"></span>`).join('')}</span>
      <div class="tx"><b>三种玩法</b><span>${g.map((x) => esc(x.name.replace('城市', ''))).join(' · ')}</span></div>${P.icon('chev', 13).replace('<svg', '<svg class="cv"')}</div>
      <p class="h2o-foot">游戏都收在这里；首页的主线还是印章册和主题。</p></section>`;
  };

  /* insert before the section whose <h2> is `title` (keeps the approved order; adds only the one games row) */
  const before = (html, title, add) => {
    const at = html.indexOf(`<h2>${title}</h2>`);
    if (at < 0) return html + add;
    const s = html.lastIndexOf('<section', at);
    return s < 0 ? html + add : html.slice(0, s) + add + html.slice(s);
  };

  const homeDef = () => P.pages.home;

  P.page({
    id: 'home2-opt', title: '首页 · 小程序优化版（D3）', area: '评审 · 设计 v2', route: '/pages/index/index',
    states: ['normal', 'signed-out', 'games'],
    refs: { normal: 'A04-index-logout', 'signed-out': 'A04-index-logout' },
    nav: (ctx) => { const n = homeDef() && homeDef().nav; return Object.assign({}, typeof n === 'function' ? n(ctx) : (n || {}), { title: '首页' }); },
    large: false,
    render: (ctx) => {
      const h = homeDef();
      let html = h && h.render ? h.render(Object.assign({}, ctx, { state: ctx.state === 'signed-out' ? 'signed-out' : 'normal' })) : '';
      html = before(html, '发起', gamesSection());
      return html + `<div class="h2o-end">${mascot(40, 'u')}<span>· 今天就看到这里 ·</span></div>`;
    },
    bind: (root, ctx) => {
      const h = homeDef();
      if (h && h.bind) { try { h.bind(root, Object.assign({}, ctx, { state: ctx.state === 'signed-out' ? 'signed-out' : 'normal' })); } catch (e) { console.error(e); } }
      // one hero idea: 印仔 peeks over the stamp book
      const book = root.querySelector('.a1-pass, .a1-passport, [class*="a1-pass"]');
      if (book && !book.querySelector('.h2o-mascot')) { book.classList.add('h2o-hero'); book.insertAdjacentHTML('afterbegin', `<span class="h2o-mascot" aria-hidden="true">${mascot(56, 'l')}</span>`); book.style.overflow = 'visible'; }
      // grey footers that say what a group is for
      const secBy = (t) => Array.prototype.find.call(root.querySelectorAll('section.a1-sec'), (s) => { const h2 = s.querySelector('h2'); return h2 && h2.textContent.trim() === t; });
      const foot = (t, txt) => { const s = secBy(t); if (s && !s.querySelector('.h2o-foot')) s.insertAdjacentHTML('beforeend', `<p class="h2o-foot">${esc(txt)}</p>`); };
      foot('附近', '按步行距离排序，只用你现在的位置。');
      foot('发起', '在一座城里挑几个地点，配上玩法和故事，就是一条主题。');
      // less badge noise: coloured kickers in the rails / feed go grey; the seasonal card's seal stops competing with the hero
      root.querySelectorAll('section.a1-sec').forEach((s) => {
        const t = (s.querySelector('h2') || {}).textContent || '';
        if (t === '季节限定') s.querySelectorAll('.a1-seal, [class*="seal"]').forEach((x) => x.classList.add('h2o-quiet'));
        if (t === '推荐主题' || t === '发现') s.querySelectorAll('*').forEach((x) => { if (x.children.length === 0 && /^(自由探索|城市定向|Beta 试玩|城市剧情)$/.test(x.textContent.trim())) { x.classList.add('h2o-kick-neutral'); const dot = x.querySelector('i') || (x.previousElementSibling && x.previousElementSibling.tagName === 'I' ? x.previousElementSibling : null); if (dot) dot.style.background = 'var(--ink3)'; } });
      });
      if (ctx.state === 'games') setTimeout(() => { if (root.isConnected) P.openSheet('v2games'); }, 300);
    },
  });
})(window.Proto);
