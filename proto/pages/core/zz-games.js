/* The three finished games are the owner's existing builds, embedded unchanged (owner 12-12: "no need to do them all over again"):
   城市大富翁 · 试玩 (artifact 3b143cde), 城瘾 迷雾 · 试玩 (05ffd88a), 城瘾 App theme world with 城市定向 (ff192e6c).
   They live in games/ and open full screen from the play platform; the prototype only adds a back button and the session link. */
(function (P) {
  const GAMES = {
    monopoly: { src: 'games/monopoly.html?v=30', title: '城市大富翁', mode: 'monopoly', sub: '徐汇梧桐区' },
    mist: { src: 'games/mist.html?v=31', title: '城市迷雾', mode: 'roam', sub: '迷雾漫游' },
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
  function isNav(st) { return st === 'nav' || (st && String(st).indexOf('nav-') === 0); }
  // The finished game stays the default screen. Nav states keep the stand-in turn-by-turn map.
  function pinStart(root, tn) {
    if (!root || root.querySelector('[data-gp="tn-open"]')) return;
    const b = document.createElement('button');
    b.type = 'button';
    b.className = 'btn primary';
    b.dataset.gp = 'tn-open';
    b.dataset.tn = tn;
    b.textContent = '开始导航';
    b.style.cssText = 'position:absolute;top:108px;right:16px;z-index:6;height:44px;width:auto;padding:0 16px;border-radius:22px';
    (root.querySelector('.gm-wrap') || root).appendChild(b);
  }
  function withEntry(id, tn) {
    const d = P.pages[id];
    if (!d) return;
    const bind0 = d.bind;
    d.bind = (root, ctx) => { if (bind0) bind0(root, ctx); pinStart(root, tn); };
  }
  function withNav(id, key, extra, tn) {
    const prev = P.pages[id];
    const saved = prev ? { states: (prev.states || []).slice() } : null;
    def(id, key, extra);
    const d = P.pages[id];
    if (!saved || !d) return;
    const iframeRender = d.render, iframeBind = d.bind;
    const navKey = tn === 'orient' ? 'orient' : (tn || 'story');
    d.states = ['normal'].concat(saved.states.filter(isNav));
    d.render = (ctx) => {
      const html = iframeRender(ctx);
      if (!(ctx && isNav(ctx.state) && P.gp && P.gp.turnNav)) return html;
      P.gp.turnNav.key = navKey;
      return html + P.gp.turnNav.view(navKey, ctx.state);
    };
    d.bind = (root, ctx) => {
      if (iframeBind) iframeBind(root, ctx);
      if (ctx && isNav(ctx.state) && P.gp && P.gp.turnNav) P.gp.turnNav.mount(root, navKey, ctx.state);
      else pinStart(root, tn);
    };
    d.nav = () => false;
  }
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
    // one-tap 迷雾 on the embedded mist game (the page #/city-fog actually shows)
    (function () {
      const d = P.pages['city-fog']; if (!d) return;
      const bind0 = d.bind;
      d.bind = (root) => {
        if (bind0) bind0(root);
        if (root.querySelector('[data-gp="fog-toggle"]')) return;
        const b = document.createElement('button');
        b.type = 'button';
        b.className = 'glass-btn';
        b.dataset.gp = 'fog-toggle';
        b.setAttribute('aria-pressed', 'true');
        b.setAttribute('aria-label', '关闭迷雾');
        b.textContent = '雾';
        b.style.cssText = 'position:absolute;right:16px;bottom:164px;z-index:80;width:52px;height:52px;font:700 15px var(--sys);background:rgba(20,20,24,.78);color:#fff';
        (root.querySelector('.gm-wrap') || root).appendChild(b);
      };
    })();
    def('orient-world', 'orient');
    withEntry('orient-world', 'story');
    // owner 12-12: the play screen IS the finished theme-world game, except the nav states (2026-12-17)
    withNav('play-session', 'orient', { title: '城市定向' }, 'story');
    withNav('orienteering', 'orient', { title: '城市定向' }, 'orient');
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
