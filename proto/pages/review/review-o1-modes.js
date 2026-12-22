/* review-o1-modes (wave-1224 lane O1) — PROPOSAL for the owner, not an approved page.
   Goal: a new player tells 城市定向 from 自由探索 within 10 s, and starts either one with as few taps as possible.
   States: normal = audit + tap counts; home-before / home-after; hub-before / hub-after; guest-after.
   Native mapping (data-native) is noted on each proposed component. Nothing here changes an approved page until approved. */
(function (P) {
  'use strict';
  const T = (zh, en) => (P.lang === 'en' ? en : zh);
  const css = `<style>
  .o1{padding:0 16px 40px;color:var(--ink)}
  .o1 h2{font:700 22px var(--sys);margin:8px 0 4px}
  .o1 h3{font:600 15px var(--sys);color:var(--ink2);margin:22px 0 8px}
  .o1 .tag{display:inline-block;font:600 12px var(--sys);padding:3px 8px;border-radius:99px;background:var(--elev);color:var(--ink2)}
  .o1 .tag.new{background:#3a2a12;color:#f3c27a}
  .o1 table{width:100%;border-collapse:collapse;font:13px/1.35 var(--sys)}
  .o1 td,.o1 th{padding:8px 6px;border-bottom:.5px solid var(--line);text-align:left;vertical-align:top}
  .o1 th{color:var(--ink3);font-weight:600}
  .o1 td b{font-variant-numeric:tabular-nums}
  .o1 .pair{display:grid;grid-template-columns:1fr 1fr;gap:12px}
  .o1 .mode{border-radius:20px;background:var(--elev);padding:14px;display:flex;flex-direction:column;gap:8px;min-height:150px;cursor:pointer}
  .o1 .seal{width:38px;height:38px;border-radius:50%;display:grid;place-items:center;font:700 18px var(--serif,var(--sys));color:#fff}
  .o1 .seal.ori{background:#c8731f} .o1 .seal.fre{background:#7a5bd6}
  .o1 .mode .t{font:700 19px var(--serif,var(--sys))}
  .o1 .mode .l{font:13px var(--sys);color:var(--ink2)}
  .o1 .mode .go{margin-top:auto;align-self:flex-start;background:#F8F8F8;color:#000;font:600 14px var(--sys);padding:8px 16px;border-radius:99px}
  .o1 .row{display:flex;gap:10px;align-items:center;padding:12px 14px;background:var(--elev);border-radius:16px;margin-bottom:8px;font:14px var(--sys)}
  .o1 .row .s{color:var(--ink3);font-size:12px}
  .o1 .cta{display:block;text-align:center;background:#F8F8F8;color:#000;font:600 16px var(--sys);padding:14px;border-radius:99px;margin:10px 0}
  .o1 .ban{background:#1f2a1f;color:#bfe6bf;border-radius:14px;padding:10px 12px;font:13px var(--sys);margin:8px 0}
  .o1 .note{font:12px/1.4 var(--sys);color:var(--ink3);margin-top:6px}
  .o1 .x{text-decoration:line-through;color:var(--ink3)}
  </style>`;

  const modeCard = (k, guest) => {
    const o = k === 'ori';
    return `<div class="mode" data-native="button.card (push.zoom)" data-push="${o ? 'orient-world' : 'fe-play'}"${o ? '' : ` data-pstate="pack"`}>
      <div class="seal ${k}">${o ? '定' : '探'}</div>
      <div class="t">${o ? T('城市定向', 'City orienteering') : T('自由探索', 'Free explore')}</div>
      <div class="l">${o ? T('跟着故事 · 按顺序走', 'A story · stops in order') : T('一包好店 · 不分先后', 'A pack of shops · any order')}</div>
      <span class="go">${guest ? T('试玩', 'Try') : T('开始', 'Start')}</span></div>`;
  };

  const audit = () => `
    <span class="tag new">${T('提案 · 待审', 'Proposal · for review')}</span>
    <h3>${T('从冷启动到可玩（轻点次数）', 'Cold launch → first playable (taps)')}</h3>
    <table>
      <tr><th></th><th>${T('现在 · 原型', 'Now · prototype')}</th><th>${T('现在 · App', 'Now · app')}</th><th>${T('提案', 'Proposed')}</th></tr>
      <tr><td>${T('城市定向', 'Orienteering')}</td><td><b>3</b>${T('（须先滑到信息流才出现迷你播放条；否则经主题详情 ≥6）', ' (only via the hidden miniplayer; else ≥6 via topic detail)')}</td><td><b>≥6</b>${T('（主题→报名→结账→票夹→开始游戏）；已有票 3', ' (topic→buy→checkout→ticket→start); 3 with a ticket')}</td><td><b>1</b>${T('（首页卡「开始」，推荐主题已选好）', ' (home card, nearest theme preselected)')}</td></tr>
      <tr><td>${T('自由探索', 'Free explore')}</td><td><b>2</b>${T('（同样藏在迷你播放条后）', ' (same hidden miniplayer)')}</td><td><b>≥5</b>${T('（只能从订单/票夹进）', ' (only from orders / tickets)')}</td><td><b>1</b></td></tr>
      <tr><td>${T('漫游（迷雾）', 'Roam (fog)')}</td><td><b>2</b></td><td><b>3</b> + ${T('0.7 秒假等待 + 骨架屏', '0.7 s scripted wait + skeleton')}</td><td><b>3</b>${T('，无等待（已在 App 修复）', ', no wait (fixed natively)')}</td></tr>
      <tr><td>${T('游客试玩', 'Guest trial')}</td><td>${T('只能漫游；两种玩法都要求登录', 'Roam only; both modes ask to sign in')}</td><td>${T('漫游也要求登录', 'Roam asks to sign in too')}</td><td><b>1</b>${T('（「试玩」· 不保存奖励）', ' ("Try" · no rewards kept)')}</td></tr>
    </table>
    <h3>${T('哪里让人分不清', 'What makes them hard to tell apart')}</h3>
    <div class="row">1 · ${T('「漫游」同时是标签栏、玩法页标题「开始漫游」、迷雾地图和开始页', '"漫游" is the tab, the hub title, the fog map and the start page')}</div>
    <div class="row">2 · ${T('「自由探索」既指主题卡包，又指活动的第二类；主题页里的「自由探索」行打开的是定向', '"自由探索" means the card pack and an activity type; in 主题 it even opens orienteering')}</div>
    <div class="row">3 · ${T('首页和漫游页都不出现两种玩法的名字；玩法页只有「继续游戏」迷你条能进', 'Neither home nor 漫游 names a mode; the hub is only reachable via the 继续游戏 miniplayer')}</div>
    <div class="row">4 · ${T('顺序不一：玩法页 定向→探索→大富翁；主题页 圣诞→大富翁→迷雾→定向', 'Order differs: hub 定向→探索→大富翁; 主题 圣诞→大富翁→迷雾→定向')}</div>
    <div class="row">5 · ${T('定向必须先过「选择定向玩法」面板；主题详情要勾 3 个框再按一次开始', 'Orienteering always goes through a pick sheet; topic detail needs 3 ticks + a second Start')}</div>
    <h3>${T('提案（轻点看前后对比）', 'Proposals (tap for before / after)')}</h3>
    <div class="row" data-state="home-before">A · ${T('首页：两张等宽玩法卡 · 前', 'Home: two equal mode cards · before')}</div>
    <div class="row" data-state="home-after">A · ${T('首页：两张等宽玩法卡 · 后', 'Home: two equal mode cards · after')}</div>
    <div class="row" data-state="hub-before">B · ${T('玩法页：改名、定序、直接开始 · 前', 'Hub: rename, fixed order, direct start · before')}</div>
    <div class="row" data-state="hub-after">B · ${T('玩法页：改名、定序、直接开始 · 后', 'Hub: rename, fixed order, direct start · after')}</div>
    <div class="row" data-state="guest-after">C · ${T('游客试玩 · 后', 'Guest trial · after')}</div>
    <p class="note">${T('命名规则：「城市定向」=定（橙）· 旗帜；「自由探索」=探（紫）· 散点；「漫游」只留给标签栏和迷雾地图。两种玩法在每个入口都同序：定向在左/上，探索在右/下。', 'Naming: 城市定向 = 定 (orange) · flag; 自由探索 = 探 (purple) · scatter; 漫游 only for the tab and the fog map. Same order at every entry: orienteering left/top, explore right/bottom.')}</p>`;

  const homeBefore = () => `
    <h3>${T('首页 · 现在', 'Home · now')}</h3>
    <div class="row">${T('印章册（主视觉）', 'Stamp book hero')}</div>
    <span class="cta">${T('开始探索', 'Start exploring')}</span>
    <div class="row">${T('我的票夹', 'My tickets')}</div>
    <p class="note">${T('一个按钮通往漫游标签；新玩家看不到有两种玩法。', 'One button to the 漫游 tab; a new player never sees there are two modes.')}</p>`;

  const homeAfter = (guest) => `
    <h3>${guest ? T('首页 · 游客 · 提案', 'Home · guest · proposed') : T('首页 · 提案', 'Home · proposed')}</h3>
    <div class="row">${T('印章册（主视觉，不变）', 'Stamp book hero (unchanged)')}</div>
    ${guest ? `<div class="ban" data-native="TipView">${T('试玩不保存印章和奖励 · 登录后保存', 'A trial keeps no stamps or rewards · sign in to keep them')}</div>` : ''}
    <div class="pair" data-native="Grid 2 col · Button cards">${modeCard('ori', guest)}${modeCard('fre', guest)}</div>
    <div class="row" data-tab="roam">${T('漫游 · 迷雾地图', 'Roam · fog map')} <span class="s">${T('走过的街会被点亮', 'Streets you walk light up')}</span></div>
    ${guest ? `<span class="cta" data-push="login">${T('登录', 'Sign in')}</span>` : `<div class="row">${T('我的票夹', 'My tickets')}</div>`}
    <p class="note">${T('替换单个「开始探索」按钮；卡片「开始」直接进入（定向用离你最近的推荐主题，可在游戏里换）。', 'Replaces the single 开始探索 button; Start goes straight in (orienteering uses the nearest featured theme, changeable in game).')}</p>`;

  const hubBefore = () => `
    <h3>${T('玩法页「开始漫游」· 现在', 'Hub "开始漫游" · now')}</h3>
    <div class="row">${T('城市定向 · 主题路线 · 按顺序', '城市定向 · themed route')} — ${T('开始 → 选择定向玩法面板 → 主题路线', 'Start → pick sheet → themed route')}</div>
    <div class="row">${T('自由探索 · 主题卡包 · 不分先后', '自由探索 · card pack')} — ${T('开始', 'Start')}</div>
    <div class="row">${T('城市大富翁 · 仅 App', 'City Monopoly')}</div>
    <div class="row">${T('更多：城市漫游 · 迷雾 / 漫游护照 / 全部主题', 'More: 城市漫游 · 迷雾 / passport / all themes')}</div>`;

  const hubAfter = () => `
    <h3>${T('玩法页「玩法」· 提案', 'Hub "玩法" · proposed')}</h3>
    <p class="note"><span class="x">${T('开始漫游', '开始漫游')}</span> → ${T('标题改为「玩法」；从漫游标签的第一张票和首页都能进', 'title becomes 玩法; reachable from home and the first 漫游 ticket')}</p>
    <div class="pair">${modeCard('ori')}${modeCard('fre')}</div>
    <p class="note">${T('定向「开始」直接进入主题路线；「计分定向」移到游戏内更多菜单（play-menu），不再先弹面板。', 'Orienteering Start opens the themed route directly; 计分定向 moves to the in-game menu, no pick sheet first.')}</p>
    <h3>${T('更多玩法', 'More games')}</h3>
    <div class="row">${T('城市大富翁', 'City Monopoly')} <span class="s">${T('仅 App', 'App only')}</span></div>
    <div class="row">${T('漫游 · 迷雾地图', 'Roam · fog map')}</div>
    <div class="row">${T('全部主题', 'All themes')} <span class="s">${T('主题页里「自由探索」行改为打开卡包', 'the 自由探索 row in 主题 opens the pack')}</span></div>
    <p class="note">${T('主题详情：3 个出发前勾选改为一行提示，按一次「开始游玩」即开始。', 'Topic detail: the 3 pre-start ticks become one line of guidance; one Start begins.')}</p>`;

  P.page({
    id: 'review-o1-modes',
    title: T('两种玩法', 'Two modes'),
    area: 'review',
    route: null,
    states: ['normal', 'home-before', 'home-after', 'hub-before', 'hub-after', 'guest-after'],
    nav: { title: T('两种玩法 · 提案', 'Two modes · proposal') },
    render: ({ state }) => {
      const body = {
        'home-before': homeBefore, 'home-after': () => homeAfter(false),
        'hub-before': hubBefore, 'hub-after': hubAfter, 'guest-after': () => homeAfter(true)
      }[state] || audit;
      return css + `<div class="o1">${body()}${state !== 'normal' ? `<div class="row" data-state="normal">← ${T('回到审计', 'Back to the audit')}</div>` : ''}</div>`;
    }
  });
})(window.Proto);
