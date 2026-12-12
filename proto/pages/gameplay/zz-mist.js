/* 雾散 — the mist lifts as you walk. A real-looking mist layer (drifting fbm noise, cool blue-grey, soft glowing edges)
   that clears in a soft radius along the walked path with a slow dissolve; newly revealed streets glow warm for a moment;
   a city-% ring ticks up. Used by the fog games only (city-fog, roam-session, roam-map) — never on City Monopoly.
   P.mist(host, { points, follow, demo, pct }) → controller { reveal(x, y), stop() }   (x, y in host px) */
(function (P) {
  'use strict';
  const reduce = () => window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches;
  const st = document.createElement('style');
  st.textContent = `
.gp-mist{position:absolute;inset:0;z-index:2;pointer-events:none}
.gp-mist-ring{position:absolute;z-index:24;right:14px;width:64px;height:64px;border-radius:32px;background:rgba(16,16,20,.62);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);display:grid;place-items:center;color:#fff;box-shadow:0 8px 24px rgba(0,0,0,.35)}
.gp-mist-ring svg{position:absolute;inset:4px;transform:rotate(-90deg)}
.gp-mist-ring b{font:800 13px/1 var(--cond,var(--sysd));font-variant-numeric:tabular-nums}
.gp-mist-ring{width:76px!important;height:76px!important;border-radius:38px!important;display:flex!important;flex-direction:column;align-items:center;justify-content:center;gap:1px}
.gp-mist-ring b{position:relative;z-index:1}
.gp-mist-ring small{position:relative;z-index:1;font:600 12px var(--sys);color:rgba(255,255,255,.85);white-space:nowrap}
.gp-mist-ring.tick{animation:gpRingTick .45s cubic-bezier(.3,1.5,.5,1)}
@keyframes gpRingTick{0%{transform:scale(1)}40%{transform:scale(1.12)}100%{transform:none}}
`;
  document.head.appendChild(st);

  // one shared low-res fbm noise texture (value noise, 4 octaves), tinted later
  let NOISE = null;
  function noiseTex() {
    if (NOISE) return NOISE;
    const w = 96, h = 192; const c = document.createElement('canvas'); c.width = w; c.height = h; const g = c.getContext('2d');
    const img = g.createImageData(w, h); const rnd = (x, y, s) => { const n = Math.sin(x * 127.1 + y * 311.7 + s * 74.7) * 43758.5453; return n - Math.floor(n); };
    const vn = (x, y, s) => { const xi = Math.floor(x), yi = Math.floor(y), xf = x - xi, yf = y - yi; const u = xf * xf * (3 - 2 * xf), v = yf * yf * (3 - 2 * yf);
      const a = rnd(xi, yi, s), b = rnd(xi + 1, yi, s), c2 = rnd(xi, yi + 1, s), d = rnd(xi + 1, yi + 1, s); return a + (b - a) * u + (c2 - a) * v + (a - b - c2 + d) * u * v; };
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
      let f = 0, amp = 0.55, fr = 1 / 22; for (let o = 0; o < 4; o++) { f += amp * vn(x * fr, y * fr, o); amp *= 0.5; fr *= 2.1; }
      const i = (y * w + x) * 4; const v = Math.max(0, Math.min(1, (f - 0.25) * 1.6));
      img.data[i] = 150 + v * 70; img.data[i + 1] = 158 + v * 70; img.data[i + 2] = 176 + v * 66; img.data[i + 3] = 150 + v * 95;
    }
    g.putImageData(img, 0, 0); NOISE = c; return c;
  }

  P.mist = function (host, opts) {
    const o = Object.assign({ radius: 46, base: 12.4, gain: 0.05 }, opts || {});
    const W = host.clientWidth || 402, H = host.clientHeight || 874;
    const cv = document.createElement('canvas'); cv.className = 'gp-mist'; cv.width = W; cv.height = H; cv.setAttribute('aria-hidden', 'true');
    if (o.before) host.insertBefore(cv, o.before); else host.appendChild(cv);
    const ctx = cv.getContext('2d');
    const mask = document.createElement('canvas'); mask.width = W; mask.height = H; const mctx = mask.getContext('2d');
    const reveals = []; // {x,y,t0,r}
    const glows = [];   // recent reveals that glow warm for ~1.6 s
    let pct = o.base; let alive = true; let lastX = null, lastY = null;
    const ring = (o.pct === false || o.noRing) ? null : (() => {
      const r = document.createElement('div'); r.className = 'gp-mist-ring'; r.style.top = (o.ringTop || 110) + 'px';
      r.setAttribute('role', 'img');
      r.innerHTML = `<svg viewBox="0 0 56 56"><circle cx="28" cy="28" r="25" fill="none" stroke="rgba(255,255,255,.16)" stroke-width="4"/><circle class="arc" cx="28" cy="28" r="25" fill="none" stroke="#7FD4C6" stroke-width="4" stroke-linecap="round" pathLength="100" stroke-dasharray="100" stroke-dashoffset="100"/></svg><b></b><small>城市点亮</small>`;
      host.appendChild(r); return r;
    })();
    const drawRing = (tick) => { if (!ring) return; ring.querySelector('b').textContent = pct.toFixed(1) + '%'; ring.querySelector('.arc').setAttribute('stroke-dashoffset', String(100 - Math.min(100, pct))); ring.setAttribute('aria-label', `城市点亮 ${pct.toFixed(1)}%`); if (tick) { ring.classList.remove('tick'); void ring.offsetWidth; ring.classList.add('tick'); } };
    drawRing(false);
    const reveal = (x, y, instant) => {
      if (lastX != null && Math.hypot(x - lastX, y - lastY) < 9 && !instant) return;
      lastX = x; lastY = y;
      reveals.push({ x, y, t0: instant ? -1e9 : performance.now(), r: o.radius * (0.85 + Math.random() * 0.3) });
      if (!instant) { glows.push({ x, y, t0: performance.now() }); const before = Math.floor(pct); pct = Math.min(99.9, pct + o.gain); drawRing(Math.floor(pct) !== before || reveals.length % 8 === 0); }
    };
    (o.points ? o.points() : []).forEach(([x, y]) => reveal(x, y, true));
    const tex = noiseTex(); const t0 = performance.now();
    const frame = (now) => {
      if (!alive) return;
      if (!host.isConnected) { stop(); return; }
      const t = (now - t0) / 1000;
      // mist: two drifting noise layers + vignette density
      ctx.globalCompositeOperation = 'source-over'; ctx.clearRect(0, 0, W, H);
      ctx.fillStyle = 'rgba(18,20,28,.55)'; ctx.fillRect(0, 0, W, H);
      ctx.imageSmoothingEnabled = true; ctx.globalAlpha = 0.85;
      const dx = reduce() ? 0 : (t * 6) % W, dy = reduce() ? 0 : Math.sin(t * 0.2) * 12;
      ctx.drawImage(tex, -dx, dy - 20, W * 1.6, H * 1.1); ctx.drawImage(tex, W * 1.6 - dx, dy - 20, W * 1.6, H * 1.1);
      ctx.globalAlpha = 0.5; ctx.drawImage(tex, dx * 0.6 - W * 0.4, -dy, W * 1.4, H * 1.05);
      ctx.globalAlpha = 1;
      // reveal mask: soft holes that open over ~900 ms (slow dissolve)
      mctx.clearRect(0, 0, W, H);
      reveals.forEach((r) => { const k = Math.min(1, (now - r.t0) / 900); const e = 1 - Math.pow(1 - k, 3); const rad = r.r * (0.35 + 0.65 * e);
        const g = mctx.createRadialGradient(r.x, r.y, rad * 0.25, r.x, r.y, rad); g.addColorStop(0, `rgba(0,0,0,${0.95 * e})`); g.addColorStop(0.6, `rgba(0,0,0,${0.6 * e})`); g.addColorStop(1, 'rgba(0,0,0,0)');
        mctx.fillStyle = g; mctx.beginPath(); mctx.arc(r.x, r.y, rad, 0, 7); mctx.fill(); });
      // glowing edges: mist near cleared areas picks up a cool rim light
      ctx.globalCompositeOperation = 'source-atop'; ctx.globalAlpha = 0.55;
      if ('filter' in ctx) { ctx.filter = 'blur(10px)'; ctx.drawImage(mask, 0, 0); ctx.filter = 'none'; }
      ctx.globalAlpha = 1;
      ctx.globalCompositeOperation = 'destination-out'; ctx.drawImage(mask, 0, 0);
      // newly revealed streets glow warm, fading out over 1.6 s
      ctx.globalCompositeOperation = 'lighter';
      for (let i = glows.length - 1; i >= 0; i--) { const gl = glows[i]; const k = (now - gl.t0) / 1600; if (k >= 1) { glows.splice(i, 1); continue; }
        const a = 0.32 * (1 - k); const g = ctx.createRadialGradient(gl.x, gl.y, 0, gl.x, gl.y, 30); g.addColorStop(0, `rgba(255,214,150,${a})`); g.addColorStop(1, 'rgba(255,214,150,0)'); ctx.fillStyle = g; ctx.fillRect(gl.x - 30, gl.y - 30, 60, 60); }
      ctx.globalCompositeOperation = 'source-over';
      // follow the player's dot
      if (o.follow) { const p = o.follow(); if (p) reveal(p[0], p[1]); }
      requestAnimationFrame(frame);
    };
    requestAnimationFrame(frame);
    // demo walk so a reviewer sees the mist lifting (stops when the player touches the map)
    let demoT = null;
    if (o.demo) { let i = 0; const path = o.demo; const go = () => { if (!alive || !host.isConnected) return; if (i >= path.length) return; const [x, y] = path[i++]; if (o.onDemo) o.onDemo(x, y, i, path.length); else reveal(x, y); demoT = setTimeout(go, 70); }; demoT = setTimeout(go, o.demoDelay || 1400); host.addEventListener('pointerdown', (e) => { if (e.isTrusted) clearTimeout(demoT); }); }
    function stop() { alive = false; clearTimeout(demoT); }
    return { reveal, stop, canvas: cv };
  };

  // a smooth demo path through the host (fractions → px), with gentle wiggle
  const pathPts = (W, H, pts, steps) => { const out = []; for (let s = 0; s < pts.length - 1; s++) { const [x0, y0] = pts[s], [x1, y1] = pts[s + 1]; for (let k = 0; k < steps; k++) { const t = k / steps; out.push([(x0 + (x1 - x0) * t) * W + Math.sin((s * steps + k) * 0.5) * 3, (y0 + (y1 - y0) * t) * H]); } } return out; };

  /* ---------------- wire into the fog games ---------------- */
  const wrap = (id, fn) => { const d = P.pages[id]; if (!d) return; const orig = d.bind; d.bind = function (root, ctx) { if (orig) orig(root, ctx); const go = (n) => { if (root.isConnected && root.clientWidth) { try { fn(root, ctx); } catch (e) { console.error(e); } } else if (n < 40) setTimeout(() => go(n + 1), 50); }; setTimeout(() => go(0), 0); }; };
  P.data.mistPts = P.data.mistPts || [];
  function cityFog(root, ctx) {
    const old = root.querySelector('canvas.gameplay-fog'); if (!old || old.style.display === 'none') return;
    if (!['normal', 'walking', 'paused', 'street-done', 'loop', 'riddles', 'pocket', 'place'].includes(ctx.state)) return;
    const host = old.parentElement; const W = host.clientWidth, H = host.clientHeight;
    old.style.opacity = '0'; // keep its drag-to-walk input, replace its flat look
    const me = root.querySelector('.gameplay-fog-me');
    const pctEl = root.querySelector('.gameplay-fog-pct');
    const base = pctEl ? parseFloat(pctEl.textContent) || 12.4 : 12.4;
    const saved = P.data.mistPts;
    const m = P.mist(host, { before: old, base, ringTop: 150, noRing: ctx.state === 'normal', points: () => saved.map(([x, y]) => [x * W, y * H]),
      follow: () => { if (!me) return null; const l = parseFloat(me.style.left), t = parseFloat(me.style.top); if (isNaN(l)) return null; const p = [l / 100 * W, t / 100 * H]; const k = saved[saved.length - 1]; if (!k || Math.hypot(k[0] - l / 100, k[1] - t / 100) > 0.01) saved.push([l / 100, t / 100]); return p; },
      demo: ctx.state === 'walking' ? pathPts(W, H, [[0.5, 0.4], [0.42, 0.48], [0.36, 0.6], [0.48, 0.66], [0.62, 0.58], [0.66, 0.46]], 10) : null,
      // the demo walks by sending the same pointer input a finger would, so finds, % and toasts all fire
      onDemo: (x, y, i, n) => { const r = old.getBoundingClientRect(); const z = r.width / W; const ev = (type) => { try { old.dispatchEvent(new PointerEvent(type, { clientX: r.left + x * z, clientY: r.top + y * z, bubbles: true, pointerId: 1, isPrimary: true })); } catch (_) { /* synthetic pointer capture can throw */ } }; if (i === 1) ev('pointerdown'); ev('pointermove'); if (i === n) ev('pointerup'); } });
    root.__mist = m;
  }
  function roamMap(root, ctx) {
    const host = root.querySelector('.roam-journey-mapwrap'); if (!host) return;
    if (['loading', 'signed-out', 'recap', 'no-permission'].includes(ctx.state)) return;
    const svg = host.querySelector('svg'); if (!svg) return;
    host.querySelectorAll('.roam-journey-fog').forEach((f) => { f.style.opacity = '0'; });
    const W = host.clientWidth, H = host.clientHeight; const hr = host.getBoundingClientRect(); const z = hr.width / W || 1;
    const toLocal = (r) => [(r.left + r.width / 2 - hr.left) / z, (r.top + r.height / 2 - hr.top) / z];
    // seed: lit districts and the walked part of the route are already clear
    const seed = [];
    host.querySelectorAll('.roam-journey-fog.lit').forEach((f) => { const r = f.getBoundingClientRect(); const [cx, cy] = toLocal(r); for (let a = 0; a < 5; a++) seed.push([cx + Math.cos(a * 1.3) * r.width / z * 0.25, cy + Math.sin(a * 1.3) * r.height / z * 0.25]); });
    const walk = host.querySelector('.roam-journey-rt-walk'); const base = host.querySelector('.roam-journey-rt-base');
    const ctm = svg.getScreenCTM && svg.getScreenCTM();
    const ptAt = (path, f) => { const L = path.getTotalLength(); const p = path.getPointAtLength(L * f); const sp = svg.createSVGPoint(); sp.x = p.x; sp.y = p.y; const q = sp.matrixTransform(ctm); return [(q.x - hr.left) / z, (q.y - hr.top) / z]; };
    let walked = 1;
    if (walk && ctm) { const off = parseFloat(walk.style.strokeDashoffset) || 0; walked = 1 - off / 1000; for (let f = 0; f <= walked; f += 0.02) seed.push(ptAt(walk, f)); }
    const dot = host.querySelector('.roam-journey-dot');
    const lit = root.querySelector('[data-h="lit"]');
    // AUDIT-5 P1-18: one number per fact — roam-map already shows 已点亮 N% (same value as the passport), so no second ring there
    const m = P.mist(host, { base: 12.4, ringTop: 196, noRing: root.dataset.page === 'roam-map', points: () => seed,
      follow: () => { if (!dot) return null; return toLocal(dot.getBoundingClientRect()); } });
    // keep pins, labels and the player dot above the mist
    m.canvas.style.zIndex = '1'; svg.style.position = 'relative';
    host.querySelectorAll('.roam-journey-pin, .roam-journey-dot, .roam-journey-dl').forEach((n) => { n.style.isolation = 'isolate'; });
    const top = svg.cloneNode(false); // overlay svg carrying only pins + dot above the mist
    top.style.cssText = 'position:absolute;inset:0;width:100%;height:100%;z-index:3;pointer-events:none';
    host.appendChild(top);
    host.querySelectorAll('.roam-journey-pin, .roam-journey-dot').forEach((n) => { top.appendChild(n); n.style.pointerEvents = 'auto'; });
    // demo: if the session is live but the dot isn't moving, walk it along the route so the mist visibly lifts
    if (ctx.state === 'normal' && base && dot && ctm && root.dataset.page === 'roam-session') {
      let f = walked; const step = () => { if (!host.isConnected || f >= 0.98) return; f += 0.004; const L = base.getTotalLength(); const p = base.getPointAtLength(L * f); dot.setAttribute('transform', `translate(${p.x},${p.y})`); if (walk) walk.style.strokeDashoffset = String(1000 * (1 - f)); setTimeout(step, 60); };
      setTimeout(step, 1600);
    }
  }
  const start0 = P.start;
  P.start = function () {
    wrap('city-fog', cityFog);
    wrap('roam-session', roamMap);
    wrap('roam-map', roamMap);
    return start0.apply(this, arguments);
  };
})(window.Proto);
