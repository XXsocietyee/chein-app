/* The three finished games are the owner's existing builds, embedded unchanged (owner 12-12: "no need to do them all over again"):
   城市大富翁 · 试玩 (artifact 3b143cde), 城瘾 迷雾 · 试玩 (05ffd88a), 城瘾 App theme world with 城市定向 (ff192e6c).
   They live in games/ and open full screen from the play platform; the prototype only adds a back button and the session link. */
(function (P) {
  const GAMES = {
    monopoly: { src: 'games/monopoly.html?v=30', title: '城市大富翁', mode: 'monopoly', sub: '徐汇梧桐区' },
    mist: { src: 'games/mist.html?v=29', title: '城市迷雾', mode: 'roam', sub: '迷雾漫游' },
    orient: { src: 'games/world/index.html?v=30', title: '城市定向', mode: 'orient', sub: '主题路线' },
  };
  const frame = (g) => `<div class="gm-wrap"><iframe class="gm-frame" src="${g.src}" title="${g.title}" allow="autoplay; fullscreen; clipboard-write" loading="eager"></iframe>
    <button class="glass-btn gm-back" data-back aria-label="返回">${P.icon('back', 20)}</button></div>`;
  function def(id, key, extra) {
    const g = GAMES[key];
    const base = { id, title: g.title, area: '玩法', route: null, nav: false, large: false, states: ['normal'], render: () => frame(g),
      bind: () => { if (P.play && P.play.start && !P.play.active) P.play.start(g.mode, { title: g.title, chapter: g.sub, progress: 0.1 }); } };
    if (P.pages[id]) Object.assign(P.pages[id], base, extra || {}); else P.page(Object.assign(base, extra || {}));
  }
  // ui-1 team-panel (12-22): the theme-world game already has theme choice, navigation in the Dynamic Island, pause,
  // chapters, journal and vouchers. The app no longer pins 开始导航 over it and no longer draws its own turn-by-turn
  // (nav states) on play-session / orienteering; the game's own navigation publishes to the island (P.island) as before.
  // Monopoly keeps its nav states (withMonoNav). The app adds one 队伍 button instead (gameplay/zzzz-team-panel-ui1.js).
  const ORIENT_PAGES = { 'play-session': 1, orienteering: 1 };
  function withMonoNav() {
    const d = P.pages.monopoly;
    if (!d) return;
    const phases = { nav: 'go', 'nav-arrive': 'arrive', 'nav-reroute': 'reroute', 'nav-weak': 'weak', 'nav-paused': 'paused' };
    d.states = ['normal', 'nav', 'nav-arrive', 'nav-reroute', 'nav-weak', 'nav-paused'];
    const render0 = d.render;
    d.render = (ctx) => {
      const ph = phases[ctx && ctx.state];
      if (!ph) return render0(ctx);
      const g = GAMES.monopoly;
      const join = g.src.indexOf('?') >= 0 ? '&' : '?';
      return frame(Object.assign({}, g, { src: g.src + join + 'nav=' + ph }));
    };
    d.nav = () => false;
  }
  // replace the re-created versions with the originals — after every lane has registered its pages
  const start = P.start;
  P.start = function () {
    def('monopoly', 'monopoly');
    withMonoNav();
    def('city-fog', 'mist', { title: '城市迷雾' });
    def('orient-world', 'orient');
    // owner 12-12: the play screen IS the finished theme-world game
    def('play-session', 'orient', { title: '城市定向' });
    def('orienteering', 'orient', { title: '城市定向' });
    // 继续游戏 opens the game itself, never the retired nav states
    if (P.play && P.play.openActive && !P.play._ui1) {
      const open0 = P.play.openActive;
      P.play._ui1 = true;
      P.play.openActive = function () {
        const a = P.play.active;
        if (a && ORIENT_PAGES[a.page]) { P.nav.push(a.page, a.params || {}, 'normal'); return; }
        return open0.apply(this, arguments);
      };
    }
    return start.apply(this, arguments);
  };
  // routes into the games
  const _push = P.nav.push;
  const REDIRECT = { 'play-session': 'orient-world', orienteering: 'orient-world', 'roam-start': 'city-fog' };
  P.nav.push = function (id, params, state) {
    const top = document.querySelector('#stack > .screen:last-child');
    const fromHub = top && /play-hub|roam|topic-detail|fe-play/.test(top.dataset.page || '');
    if (REDIRECT[id] && fromHub && (!state || state === 'normal' || state === 'leg')) id = REDIRECT[id];
    return _push(id, params, state);
  };
  document.getElementById('phone').classList.add('gm-ready');
  new MutationObserver(() => { const t = document.querySelector('#stack > .screen:last-child'); document.getElementById('phone').classList.toggle('gm-on', !!(t && t.querySelector('.gm-frame'))); })
    .observe(document.getElementById('stack'), { childList: true });
})(window.Proto);
