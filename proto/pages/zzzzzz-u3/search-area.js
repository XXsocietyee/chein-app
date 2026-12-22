/* u3 · search-area (搜这一片): a new state of search-map (handoff/u3b/search-area.md, drawing u3b/search-area.html).
   Wraps the existing page: the search field, filter, layer switch 全部 / 活动 / 店铺, result button, pins and colours
   stay as they are. Only the 搜这一片 button and the pin swap after it are new. New review states: moved,
   searching-area, area-empty. The rule for when the button shows is the same as the native U3SearchAreaModel:
   0.3 s after the map stops, if the centre moved more than half a screen or the zoom changed by more than one step
   since the last search; never during a drag, never before the first results have loaded. */
(function (P) {
  'use strict';
  const page = P.pages['search-map'];
  if (!page || page._u3area) return;
  page._u3area = true;
  const H = P.hs; const hs = H.data; const K = H.K; const esc = P.esc;
  const NEW = { moved: 'normal', 'searching-area': 'normal', 'area-empty': 'normal' };
  const base = (s) => NEW[s] || s;
  P.stateNames = Object.assign(P.stateNames || {}, { moved: '地图已移动', 'searching-area': '正在搜这一片', 'area-empty': '这一片没有结果' });

  const SETTLE = 300; const EMPTY_NOTE = 2000; const STAGGER = 40; const MAX_PINS = 12; const BUSY = 900;
  const ICON = '<svg class="u3-i" viewBox="0 0 24 24" aria-hidden="true"><circle cx="11" cy="11" r="6.5"/><path d="M16 16l4.5 4.5"/></svg>';
  const reduce = () => { const ph = document.querySelector('.phone'); return (ph && ph.classList.contains('reduce-motion')) || (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches); };

  /* Pins found in the searched area (sample data): the page's own points at new places, at most 12. A far-away area
     (more than three screens from the start) or a keyword starting with zzz / 无 finds nothing. */
  const areaPoints = (area, kw) => {
    if (/^(zzz|无)/.test(kw || '') || Math.hypot(area.x, area.y) > 3) return [];
    const seed = Math.abs(Math.round(area.x * 7 + area.y * 13 + area.z * 5));
    const pts = hs.mapPoints.slice(seed % 2).concat(hs.mapPoints.slice(0, seed % 2)).slice(0, 2 + (seed % 3));
    return pts.slice(0, MAX_PINS).map((p, i) => Object.assign({}, p, {
      x: 18 + ((p.x * 1.7 + seed * 11 + i * 23) % 64),
      y: 24 + ((p.y * 1.3 + seed * 17 + i * 19) % 52),
    }));
  };

  /* ---------- states and sheets ---------- */
  page.states = page.states.filter((s) => !NEW[s]).concat(Object.keys(NEW));
  const list0 = page.sheets.list;
  page.sheets.list = (ctx) => {
    const kept = hs.mapPoints;
    const st = ctx.state === 'area-empty' || (H.u3Area && H.u3Area.length === 0) ? 'empty' : base(ctx.state);
    if (H.u3Area) hs.mapPoints = H.u3Area;
    try { return list0(Object.assign({}, ctx, { state: st })); } finally { hs.mapPoints = kept; }
  };
  const sel0 = page.sheets.sel;
  page.sheets.sel = (ctx) => {
    const kept = hs.mapPoints;
    if (H.u3Area && H.u3Area.length) hs.mapPoints = H.u3Area;
    try { return sel0(ctx); } finally { hs.mapPoints = kept; }
  };

  /* ---------- render ---------- */
  const render0 = page.render;
  page.render = (ctx) => {
    if (!NEW[ctx.state]) H.u3Area = null;
    let html = render0(Object.assign({}, ctx, { state: base(ctx.state) }));
    if (ctx.state === 'area-empty') {
      html = html.replace(/<button class="[^"]*\bhome-search-mk\b[\s\S]*?<\/button>/g, '')
        .replace(/(data-hsm="cap"[^>]*>)[\s\S]*?(<\/button>\s*)$/, '$1这一片还没有$2');
    }
    const on = ctx.state === 'moved' || ctx.state === 'searching-area' || ctx.state === 'area-empty';
    return html + `<button class="u3-here${on ? ' on' : ''}${ctx.state === 'searching-area' ? ' ld' : ''}" data-u3-here aria-label="搜这一片"${on ? '' : ' tabindex="-1" aria-hidden="true"'}>${ICON}<span>搜这一片</span></button><span class="u3-live" data-u3-live aria-live="polite"></span>`;
  };

  /* ---------- behaviour ---------- */
  const bind0 = page.bind;
  page.bind = (root, ctx) => {
    if (bind0) bind0(root, ctx);
    const map = root.querySelector('[data-hsm="map"]'); const svg = map && map.querySelector('svg');
    const btn = root.querySelector('[data-u3-here]'); const live = root.querySelector('[data-u3-live]');
    const cap = root.querySelector('[data-hsm="cap"]'); const kw = root.querySelector('[data-hsm="kw"]');
    if (!map || !btn) return;
    if (ctx.state === 'offline') btn.classList.add('off');
    // Model: positions in screens (x, y), zoom in steps (z). `last` = the area of the last search.
    const st = ctx.state;
    const moved0 = st === 'moved' || st === 'searching-area' || st === 'area-empty';
    const m = {
      first: st !== 'loading', // the first results are in (loading = first open)
      last: { x: 0, y: 0, z: 0 },
      cur: moved0 ? { x: 0.8, y: 0.3, z: 0 } : { x: 0, y: 0, z: 0 },
      drag: null, busy: st === 'searching-area', said: false, timer: 0, sticky: st === 'area-empty',
    };
    if (moved0 && svg) svg.style.transform = 'translate(-80px,-30px)';
    const far = () => Math.hypot(m.cur.x - m.last.x, m.cur.y - m.last.y) > 0.5 || Math.abs(m.cur.z - m.last.z) > 1;
    const show = (on) => {
      btn.classList.toggle('on', on);
      if (on) { btn.removeAttribute('aria-hidden'); btn.removeAttribute('tabindex'); } else { btn.setAttribute('aria-hidden', 'true'); btn.setAttribute('tabindex', '-1'); }
      if (on && !m.said) { m.said = true; live.textContent = '可以搜这一片'; }
    };
    const settle = () => {
      clearTimeout(m.timer);
      m.timer = setTimeout(() => { if (!root.isConnected || m.drag || m.busy) return; show(m.first && (far() || m.sticky)); }, SETTLE);
    };
    // Drag: count the real finger travel (the drawn map itself stops at ±80 px).
    const W = () => map.clientWidth || 402; const Hh = () => map.clientHeight || 874;
    map.addEventListener('pointerdown', (e) => {
      if (e.target.closest('button')) return;
      m.drag = { x: e.clientX, y: e.clientY, cx: m.cur.x, cy: m.cur.y }; clearTimeout(m.timer); m.sticky = false;
      if (!m.busy) show(false);
    });
    const move = (e) => {
      if (!root.isConnected) { window.removeEventListener('pointermove', move); window.removeEventListener('pointerup', up); window.removeEventListener('pointercancel', up); return; }
      if (!m.drag) return;
      m.cur.x = m.drag.cx - (e.clientX - m.drag.x) / W(); m.cur.y = m.drag.cy - (e.clientY - m.drag.y) / Hh();
    };
    const up = () => { if (!m.drag) return; m.drag = null; settle(); };
    window.addEventListener('pointermove', move); window.addEventListener('pointerup', up); window.addEventListener('pointercancel', up);
    // Zoom: wheel / trackpad pinch. One step = a doubling; the drawn map scales gently as a stand-in.
    map.addEventListener('wheel', (e) => {
      e.preventDefault(); m.sticky = false; if (!m.busy) show(false);
      m.cur.z = Math.max(-4, Math.min(4, m.cur.z - e.deltaY / (e.ctrlKey ? 60 : 200)));
      map.style.setProperty('--u3-z', Math.max(0.8, Math.min(2.2, Math.pow(1.3, m.cur.z))).toFixed(3));
      settle();
    }, { passive: false });
    // 回到我的位置 counts as moving.
    const loc = root.querySelector('[data-hsm="loc"]');
    if (loc) loc.addEventListener('click', () => { m.cur = { x: 0, y: 0, z: m.cur.z }; m.sticky = false; if (!m.busy) show(false); settle(); });

    const pinHtml = (p) => `<button class="${K}mk${p.merchant ? ' m' : ''} u3-n u3-pz" style="left:${p.x}%;top:${p.y}%" data-hsm="mk" data-id="${p.id}" aria-label="${esc(p.label)}：${esc(p.name)}"><span>${P.icon(p.merchant ? 'store' : 'flag', 18)}</span></button>`;
    const layer = () => { const s = root.querySelector('[data-sm-l].sel'); return s ? +s.dataset.smL : 0; };
    const swapPins = (pts) => {
      const rm = reduce();
      root.querySelectorAll('[data-hsm="mk"]').forEach((el) => { el.classList.remove('in', 'sel'); el.classList.add('u3-out'); el.removeAttribute('data-hsm'); setTimeout(() => el.remove(), rm ? 220 : 260); });
      const k = layer();
      pts.forEach((p, i) => {
        map.insertAdjacentHTML('beforeend', pinHtml(p));
        const el = map.lastElementChild;
        el.hidden = (k === 1 && p.merchant) || (k === 2 && !p.merchant);
        setTimeout(() => el.classList.remove('u3-pz'), (rm ? 120 : 200) + i * STAGGER);
      });
    };
    const capCount = (n) => {
      const small = cap.querySelector('small');
      cap.innerHTML = `查看全部 ${n} 个结果${small ? ' ' + small.outerHTML : ''}`;
    };
    let capTimer = 0;
    btn.addEventListener('click', (e) => {
      e.stopPropagation();
      if (m.busy || !btn.classList.contains('on')) return;
      if (P.haptic) P.haptic('light');
      m.busy = true; btn.classList.add('ld'); btn.setAttribute('aria-busy', 'true');
      const area = { x: m.cur.x, y: m.cur.y, z: m.cur.z };
      setTimeout(() => {
        if (!root.isConnected) return;
        m.busy = false; btn.classList.remove('ld'); btn.removeAttribute('aria-busy');
        if (ctx.state === 'offline') { P.toast('活动加载失败'); show(!m.drag); return; } // failed: nothing changes, the button stays
        const pts = areaPoints(area, kw.value.trim());
        m.last = area; H.u3Area = pts; clearTimeout(capTimer);
        swapPins(pts);
        if (pts.length) { m.sticky = false; capCount(pts.length); show(false); live.textContent = `查看全部 ${pts.length} 个结果`; return; }
        // Nothing found: the result button says so for 2 s, pins are gone, the button stays.
        m.sticky = true; cap.textContent = '这一片还没有'; live.textContent = '这一片还没有'; show(!m.drag);
        capTimer = setTimeout(() => { if (root.isConnected && H.u3Area && !H.u3Area.length) cap.textContent = '这一带还没有活动'; }, EMPTY_NOTE);
      }, BUSY);
    });
  };

  /* ---------- styles (drawing u3b/_kit.html .b-here, .b-pin motion) ---------- */
  const S = '.screen[data-page="search-map"]';
  const css = `
${S} .u3-here{position:absolute;left:50%;top:128px;z-index:6;height:42px;padding:0 20px;border:0;border-radius:21px;background:#fff;color:#000;font:600 15px var(--sys);display:flex;align-items:center;gap:7px;white-space:nowrap;cursor:pointer;box-shadow:0 8px 24px rgba(0,0,0,.45);transform:translate(-50%,-14px) scale(.9);opacity:0;pointer-events:none;transition:transform .4s cubic-bezier(.2,.9,.25,1.2),opacity .25s}
${S} .u3-here::after{content:"";position:absolute;left:0;right:0;top:-1px;bottom:-1px;min-height:44px}
${S} .u3-here.on{transform:translate(-50%,0);opacity:1;pointer-events:auto}
${S} .u3-here.on:active{transform:translate(-50%,0) scale(.96)}
${S} .u3-here.off{top:186px}
${S} .u3-here .u3-i{width:17px;height:17px;flex:0 0 auto;fill:none;stroke:currentColor;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round}
${S} .u3-here.ld .u3-i{animation:u3ro .7s linear infinite}
@keyframes u3ro{to{transform:rotate(360deg)}}
${S} .u3-live{position:absolute;width:1px;height:1px;overflow:hidden;clip:rect(0 0 0 0);white-space:nowrap}
${S} [data-hsm="map"] svg.base{scale:var(--u3-z,1);transition:transform .5s var(--ease),scale .3s ease-out}
${S} .${K}mk.u3-pz{transform:translate(-50%,-100%) scale(0);opacity:0}
${S} .${K}mk.u3-n{transition:transform .45s cubic-bezier(.2,.9,.25,1.25),opacity .25s}
${S} .${K}mk.u3-out{transform:translate(-50%,-100%) scale(0);opacity:0;pointer-events:none;transition:transform .25s ease-in,opacity .2s}
${S} [data-sm-area]{display:none!important}
.phone.reduce-motion ${S} .u3-here,.phone.reduce-motion ${S} .u3-here.on{transform:translate(-50%,0)}
.phone.reduce-motion ${S} .u3-here.ld .u3-i{animation:none;opacity:.4}
.phone.reduce-motion ${S} .${K}mk.u3-pz,.phone.reduce-motion ${S} .${K}mk.u3-out{transform:translate(-50%,-100%)}
@media (prefers-reduced-motion:reduce){${S} .u3-here,${S} .u3-here.on{transform:translate(-50%,0)}${S} .u3-here.ld .u3-i{animation:none;opacity:.4}${S} .${K}mk.u3-pz,${S} .${K}mk.u3-out{transform:translate(-50%,-100%)}}
.phone.reduce-transparency ${S} .u3-here{box-shadow:none}`;
  const st = document.createElement('style'); st.dataset.u3 = 'search-area'; st.textContent = css; document.head.appendChild(st);
})(window.Proto);
