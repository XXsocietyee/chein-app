/* ui-1 lane fog-memory (12-22, design/ui1-1222 · ui1-play phone B2 「以前走亮的地方」).
   Earlier walks on the roam map and the fog switch.
   - Earlier tiles (server footprint, GET api/roam/tiles/page, all pages) are drawn one step darker than today's walk.
     They arrive in the background after the map is up and never block it. A read error draws only today's walk and
     shows nothing. Signed out / account change: cleared at once.
   - The layers button on the map opens 「地图显示」: two switches, 迷雾 (display only, recording goes on) and
     以前走亮的地方. Both are stored on this phone (localStorage here, UserDefaults in the app).
   Wraps roam-session and roam-map (roam.js stays untouched). The city fog game is a different thing and is not touched. */
(function (P) {
  'use strict';
  const RJ = P.rj; if (!RJ) return;
  const KEY = 'cy-roam-map-display';
  const S = (P.data.fogMemory = P.data.fogMemory || { fog: true, earlier: true, tiles: null, account: 'me' });
  try { const v = JSON.parse(localStorage.getItem(KEY) || 'null'); if (v) { S.fog = v.fog !== false; S.earlier = v.earlier !== false; } } catch (_) { /* storage blocked: defaults */ }
  const save = () => { try { localStorage.setItem(KEY, JSON.stringify({ fog: S.fog, earlier: S.earlier })); } catch (_) { /* ignore */ } };

  if (!document.getElementById('fog-memory-css')) {
    const st = document.createElement('style'); st.id = 'fog-memory-css';
    // fog is .92; earlier tiles let the map through one step darker (design: mask #383838 → fog at ~22 %), today's walk clears it fully
    st.textContent = `
.roam-journey-fog.fm-old:not(.lit){opacity:.22}
.screen.fm-nofog .roam-journey-fog{opacity:0!important}
.fm-row{display:flex;align-items:center;gap:11px;padding:12px 14px;min-height:48px;font-size:15px}
.fm-row+.fm-row{border-top:.5px solid #2c2c2e}
.fm-row .tx{flex:1;min-width:0}
.fm-row small{display:block;color:#98989d;font-size:12px}
.fm-gl{margin:12px 16px 0;background:#232326;border-radius:16px;overflow:hidden}
.fm-gl .toggle{background:#39393d}.fm-gl .toggle.on{background:#fff}.fm-gl .toggle.on::after{background:#000}
@media (prefers-reduced-motion: reduce){.roam-journey-fog{transition:none!important}}
.phone.reduce-motion .roam-journey-fog{transition:none!important}`;
    document.head.appendChild(st);
  }
  Object.assign(window.__EN = window.__EN || {}, {
    '地图显示': 'Map display', '迷雾': 'Fog', '关掉也照样记录': 'Still recording when off',
    '以前走亮的地方': 'Places you lit before', '来自你的全部漫游': 'From all your walks', '图层': 'Layers',
  });
  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, { 'mem-loading': '以前的足迹加载中', 'mem-error': '以前的足迹读取失败', 'mem-empty': '没有以前的足迹' });

  // sample footprint for the prototype only (the app reads the server pages)
  const earlierSet = (state) => {
    if (state === 'mem-error' || state === 'mem-empty' || state === 'signed-out') return new Set();
    return RJ.litBy(['c', 'a']);
  };
  const paint = (root, state) => {
    if (!RJ.alive(root)) return;
    const screen = root.closest('.screen') || root;
    screen.classList.toggle('fm-nofog', !S.fog);
    const old = S.earlier && S.tiles ? S.tiles : new Set();
    root.querySelectorAll('.roam-journey-fog').forEach((f) => f.classList.toggle('fm-old', old.has(f.dataset.d)));
  };
  // background load after the map is up: never blocks the map; error → only today's walk, no message
  const load = (root, state) => {
    paint(root, state);
    if (state === 'signed-out') { S.tiles = null; return; }
    if (state === 'mem-loading') return; // pages still coming in: today's walk only
    const t = setTimeout(() => { if (!RJ.alive(root)) return; S.tiles = earlierSet(state); paint(root, state); }, 600);
    root.__fmT = t;
  };

  const sheet = () => `<h4>地图显示</h4><div class="fm-gl">
    <div class="fm-row"><div class="tx">迷雾<small>关掉也照样记录</small></div><button class="toggle${S.fog ? ' on' : ''}" role="switch" aria-checked="${S.fog}" aria-label="迷雾" data-rjact="fmSwitch" data-k="fog"></button></div>
    <div class="fm-row"><div class="tx">以前走亮的地方<small>来自你的全部漫游</small></div><button class="toggle${S.earlier ? ' on' : ''}" role="switch" aria-checked="${S.earlier}" aria-label="以前走亮的地方" data-rjact="fmSwitch" data-k="earlier"></button></div>
  </div><div style="height:30px"></div>`;
  RJ.act('fmSwitch', (t) => {
    const k = t.dataset.k; S[k] = !S[k]; save();
    t.classList.toggle('on', S[k]); t.setAttribute('aria-checked', String(S[k]));
    if (P.haptic) P.haptic('selection');
    const top = RJ.top(); if (top) paint(top, null);
  });

  ['roam-session', 'roam-map'].forEach((id) => {
    const d = P.pages[id]; if (!d) return;
    ['mem-loading', 'mem-error', 'mem-empty'].forEach((s) => { if (!d.states.includes(s)) d.states.push(s); });
    const render0 = d.render; const bind0 = d.bind;
    d.render = (ctx) => {
      const base = /^mem-/.test(ctx.state || '') ? 'normal' : ctx.state;
      return render0(Object.assign({}, ctx, { state: base }));
    };
    d.bind = (root, ctx) => {
      const st = ctx.state;
      const base = /^mem-/.test(st || '') ? 'normal' : st;
      if (bind0) bind0(root, Object.assign({}, ctx, { state: base }));
      if (['recap', 'loading'].includes(base)) return;
      if (st === 'signed-out') { S.tiles = null; return; }
      load(root, st);
    };
    d.sheets = Object.assign({}, d.sheets, { layers: sheet });
  });
})(window.Proto);
