/* ui-1 fog-memory (12-22): earlier walks on the walk map.
   - Earlier tiles (server footprint, GET api/roam/tiles/page, all pages) are drawn one step darker than today's walk.
     They arrive in the background after the map is up and never block it. A read error draws only today's walk and
     shows nothing. Signed out / account change: cleared at once.
   - The approved sheet 地图图层 stays as it is; it gains one row, 已点亮的区域, stored on this phone
     (localStorage here, UserDefaults in the app).
   Wraps roam-session only (roam.js and the city map page roam-map stay untouched). */
(function (P) {
  'use strict';
  const RJ = P.rj; if (!RJ) return;
  const d = P.pages['roam-session']; if (!d) return;
  const KEY = 'cy-roam-map-display';
  const S = (P.data.fogMemory = P.data.fogMemory || { earlier: true, tiles: null });
  try { const v = JSON.parse(localStorage.getItem(KEY) || 'null'); if (v) S.earlier = v.earlier !== false; } catch (_) { /* storage blocked: default */ }
  const save = () => { try { localStorage.setItem(KEY, JSON.stringify({ earlier: S.earlier })); } catch (_) { /* ignore */ } };

  if (!document.getElementById('fog-memory-css')) {
    const st = document.createElement('style'); st.id = 'fog-memory-css';
    // without the mist layer the SVG fog is .92; earlier tiles let the map through one step darker, today's walk clears it fully
    st.textContent = '.roam-journey-fog.fm-old:not(.lit){opacity:.22}';
    document.head.appendChild(st);
  }
  Object.assign(window.__EN = window.__EN || {}, { '已点亮的区域': 'Places you’ve lit' });
  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, { 'mem-loading': '以前的足迹加载中', 'mem-error': '以前的足迹读取失败', 'mem-empty': '没有以前的足迹' });

  // sample footprint for the prototype only (the app reads the server pages)
  const earlierSet = (state) => (['mem-error', 'mem-empty', 'signed-out'].includes(state) ? new Set() : RJ.litBy(['c', 'a']));
  // The walk map's visible fog is the mist canvas (gameplay/zz-mist.js, bound after this file at start); the SVG fog
  // polygons stay in the page at opacity 0. Earlier tiles therefore thin the mist through a CSS mask on that canvas.
  let seq = 0; // only the latest paint may set the mask (an older retry must not clear a newer mask)
  const maskMist = (root, old, tries, id) => {
    if (!RJ.alive(root) || id !== seq) return;
    const cv = root.querySelector('.roam-journey-mapwrap canvas.gp-mist');
    if (!cv) { if (tries < 20) setTimeout(() => maskMist(root, old, tries + 1, id), 150); return; }
    if (!old.size) { cv.style.maskImage = cv.style.webkitMaskImage = ''; return; }
    const r = cv.getBoundingClientRect(); const z = r.width / (cv.clientWidth || r.width) || 1;
    const m = document.createElement('canvas'); m.width = cv.width; m.height = cv.height; const g = m.getContext('2d');
    g.fillStyle = '#000'; g.fillRect(0, 0, m.width, m.height);
    g.globalCompositeOperation = 'destination-out'; g.globalAlpha = 0.6; if ('filter' in g) g.filter = 'blur(10px)';
    const sx = m.width / (r.width / z || 1), sy = m.height / (r.height / z || 1);
    root.querySelectorAll('.roam-journey-fog').forEach((f) => {
      if (!old.has(f.dataset.d) || !f.points || !f.getScreenCTM) return;
      const ctm = f.getScreenCTM(); if (!ctm) return;
      g.beginPath();
      [...f.points].forEach((pt, i) => { const q = new DOMPoint(pt.x, pt.y).matrixTransform(ctm); const x = (q.x - r.left) / z * sx, y = (q.y - r.top) / z * sy; if (i) g.lineTo(x, y); else g.moveTo(x, y); });
      g.closePath(); g.fill();
    });
    const url = `url(${m.toDataURL()})`;
    cv.style.maskImage = cv.style.webkitMaskImage = url; cv.style.maskSize = cv.style.webkitMaskSize = '100% 100%';
  };
  const paint = (root) => {
    if (!RJ.alive(root)) return;
    const old = S.earlier && S.tiles ? S.tiles : new Set();
    root.querySelectorAll('.roam-journey-fog').forEach((f) => f.classList.toggle('fm-old', old.has(f.dataset.d)));
    maskMist(root, old, 0, ++seq);
  };
  RJ.act('fmEarlier', (t) => {
    S.earlier = !S.earlier; save();
    t.classList.toggle('on', S.earlier); t.setAttribute('aria-checked', String(S.earlier));
    if (P.haptic) P.haptic('selection');
    const top = RJ.top(); if (top) paint(top);
  });

  const plain = (state) => (/^mem-/.test(state || '') ? 'normal' : state);
  ['mem-loading', 'mem-error', 'mem-empty'].forEach((s) => { if (!d.states.includes(s)) d.states.push(s); });
  const render0 = d.render; const bind0 = d.bind; const layers0 = d.sheets.layers;
  d.render = (ctx) => render0(Object.assign({}, ctx, { state: plain(ctx.state) }));
  d.bind = (root, ctx) => {
    if (bind0) bind0(root, Object.assign({}, ctx, { state: plain(ctx.state) }));
    if (['recap', 'loading'].includes(ctx.state)) return;
    if (ctx.state === 'signed-out') { S.tiles = null; return; }
    paint(root);
    if (ctx.state === 'mem-loading') return; // pages still coming in: today's walk only
    setTimeout(() => { if (!RJ.alive(root)) return; S.tiles = earlierSet(ctx.state); paint(root); }, 600);
  };
  // roam-map shows the approved sheet by calling this page's one, so the row is added on the walk page only
  const row = () => RJ.X(`<div class="§toggle-row"><b style="font-weight:500">已点亮的区域</b><button class="toggle${S.earlier ? ' on' : ''}" role="switch" aria-checked="${S.earlier}" data-rjact="fmEarlier" aria-label="已点亮的区域"></button></div>`);
  const map = P.pages['roam-map']; if (map && map.sheets) map.sheets.layers = layers0;
  d.sheets = Object.assign({}, d.sheets, { layers: (c) => layers0(c).replace('</div><div class="group-foot">', `${row()}</div><div class="group-foot">`) });
})(window.Proto);
