/* 回放 — your walk replays. On finish (play-recap, journey-report, roam-session recap) the walked route draws itself
   over the city with a moving head while the map plane slowly tilts and zooms; stops pop in as seals; stats count up;
   then everything settles into a themed share card (保存图片 / 分享). "隐藏起终点" (on by default) clips the first and
   last 150 m so a walk that starts or ends at home doesn't reveal it.
   P.replay.html(rec) + P.replay.bind(root)   rec = { title, when, km, mins, stamps, pct, mode, tint } */
(function (P) {
  'use strict';
  const esc = P.esc;
  const reduce = () => window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches;
  const st = document.createElement('style');
  st.textContent = `
.gp-rp{margin:0 0 18px;position:relative}
.gp-rp-stage{position:relative;height:330px;perspective:900px;perspective-origin:50% 20%;overflow:hidden;border-radius:0 0 28px 28px;background:#0d0f14}
.gp-rp-plane{position:absolute;inset:-10% -12%;background:center/cover no-repeat;transform-origin:50% 60%;will-change:transform}
.gp-rp-plane::after{content:"";position:absolute;inset:0;background:radial-gradient(70% 60% at 50% 45%,rgba(13,15,20,0),rgba(13,15,20,.7))}
.gp-rp-plane svg{position:absolute;inset:10% 12%;width:76%;height:80%;overflow:visible;z-index:1}
.gp-rp-stage .shade{position:absolute;inset:auto 0 0;height:90px;background:linear-gradient(rgba(13,15,20,0),#0d0f14);z-index:2;pointer-events:none}
.gp-rp-meta{position:absolute;left:16px;right:16px;bottom:14px;z-index:3;display:flex;justify-content:space-between;align-items:flex-end;color:#fff}
.gp-rp-meta b{display:block;font:800 20px var(--sysd)}.gp-rp-meta span{font-size:12px;color:rgba(255,255,255,.75)}
.gp-rp-ctl{display:flex;gap:8px}
.gp-rp-ctl button{height:34px;padding:0 12px;border-radius:16px;border:0;background:rgba(255,255,255,.16);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);color:#fff;font:600 13px var(--sys);display:inline-flex;align-items:center;gap:5px;cursor:pointer}
.gp-rp-stats{display:flex;margin:14px 16px 0;border-radius:16px;background:rgba(28,28,32,.6);border:.5px solid rgba(255,255,255,.08)}
.gp-rp-stats div{flex:1;text-align:center;padding:12px 0}.gp-rp-stats div+div{border-left:.5px solid rgba(255,255,255,.08)}
.gp-rp-stats b{display:block;font:800 20px var(--cond,var(--sysd));font-variant-numeric:tabular-nums}.gp-rp-stats span{font-size:12px;color:var(--ink3)}
.gp-rp-priv{display:flex;align-items:center;justify-content:space-between;gap:10px;margin:12px 16px 0;font-size:13px;color:var(--ink2)}
/* the share card is always laid out and visible (no empty band while the replay runs); it settles with a small pop when the replay lands */
.gp-rp-card{margin:16px 16px 0;border-radius:28px;overflow:hidden;background:#efe6d2;color:#1b1712;box-shadow:0 20px 50px rgba(0,0,0,.45)}
.gp-rp-card.on{animation:gpRpCard .6s cubic-bezier(.3,1.3,.5,1)}
@keyframes gpRpCard{0%{transform:scale(.97)}60%{transform:scale(1.01)}100%{transform:none}}
.gp-rp-card .hd{display:flex;justify-content:space-between;align-items:flex-start;padding:18px 18px 8px}
.gp-rp-card .hd small{display:block;font:700 12px var(--sys);letter-spacing:.18em;color:#8a6f4c}
.gp-rp-card .hd b{display:block;font:800 20px/1.2 "Songti SC","STSong",serif;margin-top:4px}
.gp-rp-card .seal{width:46px;height:46px;border-radius:9px 11px 8px 12px;background:#C8102E;color:#efe6d2;display:grid;place-items:center;font:900 20px "Songti SC",serif;box-shadow:inset 0 0 0 3px #efe6d2,inset 0 0 0 5px #C8102E;transform:rotate(-6deg)}
.gp-rp-card .thumb{margin:4px 18px;height:150px;border-radius:16px;background:center/cover;position:relative;overflow:hidden}
.gp-rp-card .thumb svg{position:absolute;inset:6%;width:88%;height:88%}
.gp-rp-card .row3{display:grid;grid-template-columns:repeat(4,1fr);padding:12px 18px 6px}
.gp-rp-card .row3 b{display:block;font:800 17px var(--sysd);font-variant-numeric:tabular-nums}.gp-rp-card .row3 span{font-size:12px;color:#7a6a55}
.gp-rp-card .ft{display:flex;justify-content:space-between;padding:8px 18px 16px;font-size:12px;color:#8a6f4c}
.gp-rp-acts{display:flex;gap:10px;margin:14px 16px 4px}
`;
  document.head.appendChild(st);
  // route through a 400x300 city, with stop fractions
  const ROUTE = [[40, 250], [70, 214], [96, 196], [120, 160], [150, 150], [182, 128], [210, 132], [238, 104], [262, 96], [292, 120], [318, 112], [340, 84], [362, 60]];
  const STOPS = [0.12, 0.33, 0.52, 0.7, 0.88];
  const d = (pts) => 'M' + pts.map((p) => p.join(' ')).join(' L');
  const svgRoute = (cls) => `<svg viewBox="0 0 400 300" aria-hidden="true" class="${cls || ''}"><path d="${d(ROUTE)}" fill="none" stroke="rgba(255,255,255,.18)" stroke-width="3" stroke-dasharray="2 6" stroke-linecap="round" class="ghost"/><path d="${d(ROUTE)}" fill="none" stroke="#7FD4C6" stroke-width="5" stroke-linecap="round" stroke-linejoin="round" class="walk" style="filter:drop-shadow(0 0 6px rgba(127,212,198,.8))"/>${STOPS.map((f, i) => `<g class="stop" data-f="${f}" style="opacity:0"><rect x="-11" y="-11" width="22" height="22" rx="5" fill="#C8102E" stroke="#efe6d2" stroke-width="2" transform="rotate(-6)"/><text y="5" text-anchor="middle" font-size="12" font-weight="900" fill="#efe6d2" font-family="Songti SC,serif">${'印游定点章'[i]}</text></g>`).join('')}<g class="head"><circle r="11" fill="rgba(127,212,198,.3)"/><circle r="6" fill="#fff" stroke="#7FD4C6" stroke-width="3"/></g><g class="ends"></g></svg>`;

  P.replay = {
    html(rec) {
      const r = Object.assign({ title: '外滩夜行计划', when: '今天', km: 3.2, mins: 74, stamps: 5, pct: 12.9, tint: '#7FD4C6', glyph: '印' }, rec || {});
      return `<div class="gp-rp" data-gp-rp='${esc(JSON.stringify({ km: +r.km || 3.2, mins: +r.mins || 74, stamps: +r.stamps || 5, pct: +r.pct || 12.9 }))}'>
        <div class="gp-rp-stage" role="img" aria-label="${esc(r.title)} 路线回放：${(+r.km || 0).toFixed(1)} 公里，${r.stamps} 枚印章">
          <div class="gp-rp-plane" style="background-image:url(assets/gameplay/map-9914601-dark.jpg)">${svgRoute('main')}</div><div class="shade"></div>
          <div class="gp-rp-meta"><div><span>回放 · ${esc(r.when)}</span><b>${esc(r.title)}</b></div><div class="gp-rp-ctl"><button data-gp-rp-again aria-label="重新回放">${P.icon('play', 13)}重播</button></div></div>
        </div>
        <div class="gp-rp-stats"><div><b data-n="km" data-dec="1">${(+r.km || 3.2).toFixed(1)}</b><span>公里</span></div><div><b data-n="mins">${+r.mins || 74}</b><span>分钟</span></div><div><b data-n="stamps">${+r.stamps || 5}</b><span>枚印章</span></div><div><b data-n="pct" data-dec="1">${(+r.pct || 12.9).toFixed(1)}</b><span>城市 %</span></div></div>
        <div class="gp-rp-priv"><span>隐藏起终点 · 前后 150 米不显示</span><button class="toggle on" data-gp-rp-priv aria-label="隐藏起终点" aria-pressed="true"></button></div>
        <div class="gp-rp-card" aria-label="分享卡片"><div class="hd"><div><small>城瘾 · CITY SEAL</small><b>${esc(r.title)}</b></div><span class="seal">${esc(r.glyph)}</span></div>
          <div class="thumb" style="background-image:url(assets/gameplay/map-9914601-light.jpg)">${svgRoute('thumb')}</div>
          <div class="row3"><div><b>${(+r.km || 0).toFixed(1)}</b><span>公里</span></div><div><b>${r.mins}</b><span>分钟</span></div><div><b>${r.stamps}</b><span>印章</span></div><div><b>${(+r.pct || 0).toFixed(1)}%</b><span>城市</span></div></div>
          <div class="ft"><span>${esc(r.when)} · 上海</span><span>chein.city</span></div></div>
        <div class="gp-rp-acts"><button class="btn secondary" data-toast="已保存到相册">保存图片</button><button class="btn primary" data-sheet="share">分享</button></div>
      </div>`;
    },
    bind(root) {
      const box = root.querySelector('.gp-rp'); if (!box) return;
      const data = JSON.parse(box.dataset.gpRp || '{}');
      const plane = box.querySelector('.gp-rp-plane'); const svgs = [...box.querySelectorAll('svg')].filter((s) => s.querySelector('.walk'));
      let priv = true; let anim = null;
      const totalKm = data.km || 3.2; const clip = () => (priv ? Math.min(0.2, 0.15 / totalKm) : 0);
      const setEnds = (svg, a, b) => { const p = svg.querySelector('.walk'); const L = p.getTotalLength(); const s = p.getPointAtLength(L * a), e = p.getPointAtLength(L * b);
        svg.querySelector('.ends').innerHTML = priv ? [s, e].map((q) => `<circle cx="${q.x}" cy="${q.y}" r="5" fill="none" stroke="rgba(255,255,255,.6)" stroke-width="1.5" stroke-dasharray="2 2"/>`).join('') : ''; };
      const drawTo = (svg, f) => { const p = svg.querySelector('.walk'); const L = p.getTotalLength(); const a = clip(); const b = 1 - clip(); const upto = a + (b - a) * f;
        p.style.strokeDasharray = `0 ${L * a} ${Math.max(0, L * (upto - a))} ${L}`;
        const ghost = svg.querySelector('.ghost'); ghost.style.strokeDasharray = priv ? `0 ${L * a} 2 6` : '2 6';
        const h = p.getPointAtLength(L * upto); const head = svg.querySelector('.head'); head.setAttribute('transform', `translate(${h.x},${h.y})`); head.style.opacity = f >= 1 ? '0' : '1';
        svg.querySelectorAll('.stop').forEach((g) => { const sf = +g.dataset.f; const q = p.getPointAtLength(L * sf); g.setAttribute('transform', `translate(${q.x},${q.y})`); const on = sf <= upto && sf >= a && sf <= b;
          if (on && g.style.opacity === '0') { g.style.opacity = '1'; if (g.animate) g.animate([{ transform: `translate(${q.x}px,${q.y}px) scale(1.8)`, opacity: 0 }, { transform: `translate(${q.x}px,${q.y}px) scale(.9)`, opacity: 1, offset: 0.7 }, { transform: `translate(${q.x}px,${q.y}px) scale(1)` }], { duration: 360, easing: 'cubic-bezier(.3,1.4,.5,1)' }); }
          if (!on) g.style.opacity = '0'; });
        setEnds(svg, a, b); };
      const counters = [...box.querySelectorAll('[data-n]')];
      const card = box.querySelector('.gp-rp-card');
      const run = () => {
        cancelAnimationFrame(anim); card.classList.remove('on');
        svgs.forEach((s) => s.querySelectorAll('.stop').forEach((g) => { g.style.opacity = '0'; }));
        const T = reduce() ? 1 : 4200; const t0 = performance.now();
        const step = (now) => {
          if (!root.isConnected) return;
          const k = Math.min(1, (now - t0) / T); const e = k < 0.5 ? 2 * k * k : 1 - Math.pow(-2 * k + 2, 2) / 2;
          drawTo(svgs[0], e);
          if (!reduce()) { const tilt = Math.sin(Math.min(1, k * 1.15) * Math.PI) * 38; const zoom = 1 + Math.sin(Math.min(1, k * 1.15) * Math.PI) * 0.18; plane.style.transform = `rotateX(${tilt}deg) scale(${zoom}) translateY(${-tilt * 0.6}px)`; }
          const kc = Math.min(1, (now - t0) / (reduce() ? 1 : 900)); const ec = 1 - Math.pow(1 - kc, 3);
          counters.forEach((c) => { const v = (data[c.dataset.n] || 0) * ec; c.textContent = c.dataset.dec ? v.toFixed(+c.dataset.dec) : Math.round(v); });
          if (k < 1) anim = requestAnimationFrame(step); else { plane.style.transform = ''; drawTo(svgs[1], 1); setTimeout(() => card.classList.add('on'), 150); }
        };
        anim = requestAnimationFrame(step);
      };
      box.querySelector('[data-gp-rp-again]').addEventListener('click', (e) => { e.stopPropagation(); run(); });
      const pv = box.querySelector('[data-gp-rp-priv]');
      pv.addEventListener('click', (e) => { e.stopPropagation(); priv = !priv; pv.classList.toggle('on', priv); pv.setAttribute('aria-pressed', String(priv)); drawTo(svgs[0], 1); drawTo(svgs[1], 1); P.toast(priv ? '已隐藏起终点 · 前后 150 米' : '显示完整路线'); }, true);
      setTimeout(run, 350);
    },
  };

  /* ---------------- wire into the finish screens ---------------- */
  const wrap = (id, fn) => { const d0 = P.pages[id]; if (!d0) return; const orig = d0.bind; d0.bind = function (root, ctx) { if (orig) orig(root, ctx); const go = (n) => { if (root.isConnected && root.clientWidth) { try { fn(root, ctx); } catch (e) { console.error(e); } } else if (n < 40) setTimeout(() => go(n + 1), 50); }; setTimeout(() => go(0), 0); }; };
  const recOf = () => { const S = P.data.play || {}; const r = S.last || (S.history && S.history[0]) || {}; return r; };
  const start0 = P.start;
  P.start = function () {
    wrap('play-recap', (root) => {
      const rc = root.querySelector('.pf-recap'); if (!rc || rc.querySelector('.gp-rp')) return;
      const r = recOf(); const cover = rc.querySelector('.cover'); if (cover) cover.style.display = 'none';
      rc.insertAdjacentHTML('afterbegin', P.replay.html({ title: r.title, when: r.when || '刚刚', km: r.km, mins: r.mins, stamps: r.stamps || 5, pct: 12.9, glyph: { explore: '探', monopoly: '店', score: '分', orient: '定' }[r.mode] || '印' }));
      rc.style.paddingTop = '0'; P.replay.bind(root);
    });
    wrap('journey-report', (root, ctx) => {
      if (!['normal', 'legacy'].includes(ctx.state) || root.querySelector('.gp-rp')) return;
      const nav = root.querySelector(':scope > .nav'); const lt = root.querySelector(':scope > .lt');
      const html = P.replay.html({ title: '外滩夜行计划', when: '12月12日', km: 3.2, mins: 74, stamps: 5, pct: 12.9, glyph: '定' });
      (lt || nav).insertAdjacentHTML('afterend', html); P.replay.bind(root);
    });
    wrap('roam-session', (root, ctx) => {
      if (ctx.state !== 'recap' || root.querySelector('.gp-rp')) return;
      const html = P.replay.html({ title: '湖南路 · 自由漫游', when: '今天', km: 3.2, mins: 58, stamps: 3, pct: 13.4, glyph: '游' });
      const map = root.querySelector('.nrc-sum');
      if (map) map.insertAdjacentHTML('afterend', html);
      else root.querySelector(':scope > .nav').insertAdjacentHTML('afterend', html);
      P.replay.bind(root);
    });
    return start0.apply(this, arguments);
  };
})(window.Proto);
