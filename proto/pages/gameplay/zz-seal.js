/* 落印 — the seal lands. One shared check-in ceremony for every game (城瘾 = "City Seal").
   P.seal(opts)        → plays the ceremony, resolves when the seal has flown into the passport.
   P.sealHold(el, opts) → turns a check-in button into press-and-hold (600 ms ring); early release cancels.
   Check-in buttons in play-session, poi-challenge, roam (city-stamp / roam-session / poi), xmas-hunt and monopoly
   are upgraded automatically after render; fe-play calls P.seal when a station task is finished. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const reduce = () => window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches;
  const css = `
.gp-seal-layer{position:absolute;inset:0;z-index:97;pointer-events:auto;display:grid;place-items:center;padding-bottom:40px}
.gp-seal-layer .wash{position:absolute;inset:0;background:rgba(8,6,6,.62);backdrop-filter:blur(6px) saturate(.8);-webkit-backdrop-filter:blur(6px) saturate(.8);opacity:0;transition:opacity .25s}
.gp-seal-layer.on .wash{opacity:1}
.gp-seal{position:relative;width:168px;height:168px;transform:scale(1.4);opacity:0;will-change:transform}
.gp-seal .paper{position:absolute;inset:-26px;border-radius:28px;background:#efe6d2;background-image:radial-gradient(rgba(120,90,50,.10) 1px,transparent 1.4px),radial-gradient(rgba(120,90,50,.07) 1px,transparent 1.2px);background-size:7px 7px,11px 11px;background-position:0 0,3px 4px;box-shadow:0 18px 50px rgba(0,0,0,.45);opacity:0;transform:rotate(-3deg)}
.gp-seal .ink{position:absolute;inset:0;border-radius:22px 26px 20px 28px / 26px 20px 28px 22px;background:#C8102E;box-shadow:inset 0 0 0 5px #efe6d2,inset 0 0 0 9px #C8102E,inset 0 0 18px rgba(80,0,10,.45);filter:url(#gp-rough);display:grid;place-items:center;color:#efe6d2;overflow:hidden}
.gp-seal .ink b{font:900 64px/1 "Songti SC","STSong","Noto Serif SC",serif;letter-spacing:-2px;writing-mode:vertical-rl;text-orientation:upright}
.gp-seal .ink b.two{font-size:46px}
.gp-seal .ink small{position:absolute;bottom:12px;font:700 12px var(--sys);letter-spacing:.2em;opacity:.9}
.gp-seal .bleed{position:absolute;inset:-10px;border-radius:40%;background:radial-gradient(circle,rgba(200,16,46,.38),rgba(200,16,46,0) 70%);opacity:0;transform:scale(.6)}
.gp-seal-cap{position:absolute;left:0;right:0;top:calc(50% + 120px);text-align:center;color:#fff;opacity:0;transform:translateY(8px);transition:opacity .3s .25s,transform .4s .25s var(--el)}
.gp-seal-layer.on .gp-seal-cap{opacity:1;transform:none}
.gp-seal-cap b{display:block;font:700 17px var(--sysd)}.gp-seal-cap span{font-size:13px;color:rgba(255,255,255,.75)}
.gp-seal-chip{position:absolute;z-index:97;pointer-events:none;height:30px;padding:0 12px;border-radius:16px;background:rgba(20,20,24,.82);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);color:#fff;font:600 13px var(--sys);display:flex;align-items:center;gap:6px;opacity:0;transform:translateY(6px) scale(.9);transition:opacity .2s,transform .35s var(--el)}
.gp-seal-chip.on{opacity:1;transform:none}
.gp-seal-chip i{width:16px;height:16px;border-radius:4px;background:#C8102E}
.gp-hold{position:relative;overflow:hidden;isolation:isolate}
.gp-hold .gp-ring{position:absolute;inset:0;z-index:-1;border-radius:inherit;background:conic-gradient(rgba(200,16,46,.55) calc(var(--p,0) * 1turn),transparent 0);transition:none;pointer-events:none}
.gp-hold.holding{transform:scale(.97)}
.gp-hold{min-height:52px!important;min-width:132px;padding:0 22px!important;border-radius:28px!important;font:600 15px var(--sys)!important;display:inline-flex!important;align-items:center;justify-content:center;gap:8px;box-shadow:inset 0 0 0 2px rgba(200,16,46,.55)}
.gp-hold-hint{font-size:13px;opacity:.85;margin-left:2px;font-weight:600;display:inline-flex;align-items:center;gap:5px}
.gp-hold-hint::before{content:'';width:14px;height:14px;border-radius:50%;border:2px solid currentColor;opacity:.75}
@keyframes gpThump{0%{transform:translateY(0)}30%{transform:translateY(3px)}60%{transform:translateY(-1px)}100%{transform:none}}
.gp-thump{animation:gpThump .26s ease-out}
`;
  const st = document.createElement('style'); st.textContent = css; document.head.appendChild(st);
  // slightly irregular, inked edge for the seal
  const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
  svg.setAttribute('width', '0'); svg.setAttribute('height', '0'); svg.style.position = 'absolute';
  svg.innerHTML = '<filter id="gp-rough"><feTurbulence type="fractalNoise" baseFrequency="0.9" numOctaves="2" seed="7"/><feDisplacementMap in="SourceGraphic" scale="5"/></filter>';
  document.body.appendChild(svg);

  P.data.sealCount = P.data.sealCount || 12;
  const phone = () => document.getElementById('phone');
  function targetRect() {
    const ph = phone(); const pr = ph.getBoundingClientRect(); const z = pr.width / ph.offsetWidth || 1;
    const t = document.querySelector('#tab-avatar'); const tb = document.getElementById('tabbar');
    const vis = t && tb && !tb.classList.contains('hide') && !tb.classList.contains('gone');
    const r = vis ? t.getBoundingClientRect() : { left: pr.right - 60 * z, top: pr.top + 60 * z, width: 40 * z, height: 40 * z };
    return { x: (r.left - pr.left + r.width / 2) / z, y: (r.top - pr.top + r.height / 2) / z, vis };
  }

  P.seal = function (opts) { if (P.haptic) setTimeout(() => P.haptic('heavy'), 420); // seal contact
    const o = Object.assign({ glyph: '印', title: '盖了一枚城瘾', sub: '', label: '城瘾' }, opts || {});
    const ph = phone();
    return new Promise((resolve) => {
      const layer = document.createElement('div'); layer.className = 'gp-seal-layer'; layer.setAttribute('role', 'status');
      layer.setAttribute('aria-label', `${o.title}${o.sub ? '，' + o.sub : ''}`);
      const g = String(o.glyph || '印').slice(0, 2);
      layer.innerHTML = `<div class="wash"></div><div class="gp-seal"><div class="paper"></div><div class="bleed"></div><div class="ink" translate="no" data-no-tr><b class="${g.length > 1 ? 'two' : ''}">${esc(g)}</b><small>${esc(o.label)}</small></div></div><div class="gp-seal-cap"><b>${esc(o.title)}</b>${o.sub ? `<span>${esc(o.sub)}</span>` : ''}</div>`;
      ph.appendChild(layer);
      const seal = layer.querySelector('.gp-seal'); const paper = seal.querySelector('.paper'); const bleed = seal.querySelector('.bleed');
      const done = () => { P.data.sealCount += 1; chip(); layer.remove(); resolve(); };
      requestAnimationFrame(() => layer.classList.add('on'));
      if (reduce() || !seal.animate) { // crossfade alternative
        seal.style.transform = 'none';
        seal.animate ? seal.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 220, fill: 'forwards' }) : (seal.style.opacity = 1);
        paper.style.opacity = 1;
        setTimeout(() => { layer.animate ? layer.animate([{ opacity: 1 }, { opacity: 0 }], { duration: 260, fill: 'forwards' }).onfinish = done : done(); }, 1100);
        return;
      }
      paper.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 180, fill: 'forwards' });
      // drop: scale 1.4 → 0.96 → 1 in 320 ms
      seal.animate([{ transform: 'scale(1.4) rotate(-8deg)', opacity: 0 }, { transform: 'scale(1.4) rotate(-8deg)', opacity: 1, offset: 0.08 }, { transform: 'scale(.96) rotate(-2deg)', opacity: 1, offset: 0.7 }, { transform: 'scale(1) rotate(-2deg)', opacity: 1 }], { duration: 320, easing: 'cubic-bezier(.5,0,.75,0)', fill: 'forwards' });
      setTimeout(() => {
        // ink bleed + screen thump at impact
        bleed.animate([{ opacity: 0.9, transform: 'scale(.7)' }, { opacity: 0, transform: 'scale(1.6)' }], { duration: 700, easing: 'cubic-bezier(.2,.8,.2,1)', fill: 'forwards' });
        const scr = document.querySelector('#stack > .screen:last-child'); if (scr) { scr.classList.remove('gp-thump'); void scr.offsetWidth; scr.classList.add('gp-thump'); setTimeout(() => scr.classList.remove('gp-thump'), 300); }
        { try { (window.Proto && window.Proto.haptic ? window.Proto.haptic('success') : 0); } catch (_) { /* no haptics on web */ } }
      }, 300);
      // hold, then fly along an arc into the passport (avatar) and tick the counter
      setTimeout(() => {
        layer.classList.remove('on');
        const t = targetRect(); const w = ph.offsetWidth; const h = ph.offsetHeight;
        const dx = t.x - w / 2; const dy = t.y - h * 0.46;
        paper.animate([{ opacity: 1 }, { opacity: 0 }], { duration: 200, fill: 'forwards' });
        seal.animate([
          { transform: 'translate(0,0) scale(1) rotate(-2deg)' },
          { transform: `translate(${dx * 0.35}px,${dy * 0.15 - 90}px) scale(.62) rotate(6deg)`, offset: 0.45 },
          { transform: `translate(${dx}px,${dy}px) scale(.16) rotate(14deg)`, opacity: 0.9 },
        ], { duration: 620, easing: 'cubic-bezier(.45,0,.2,1)', fill: 'forwards' }).onfinish = () => {
          const av = document.querySelector('#tab-avatar'); if (av && t.vis && av.animate) av.animate([{ transform: 'scale(1)' }, { transform: 'scale(1.18)' }, { transform: 'scale(1)' }], { duration: 360, easing: 'cubic-bezier(.3,1.5,.5,1)' });
          done();
        };
      }, 1250);
    });
  };
  function chip() {
    const ph = phone(); const t = targetRect();
    const c = document.createElement('div'); c.className = 'gp-seal-chip'; c.innerHTML = `<i></i>漫游护照 ${P.data.sealCount} 枚`;
    c.style.left = '16px'; c.style.right = 'auto'; c.style.top = '112px'; c.style.bottom = 'auto';
    ph.appendChild(c); requestAnimationFrame(() => c.classList.add('on'));
    setTimeout(() => { c.classList.remove('on'); setTimeout(() => c.remove(), 400); }, 1500);
  }

  /* press-and-hold check-in button */
  P.sealHold = function (el, opts) {
    if (!el || el.dataset.gpHold) return; el.dataset.gpHold = '1';
    el.classList.add('gp-hold');
    const ring = document.createElement('span'); ring.className = 'gp-ring'; el.prepend(ring);
    if (!/按住/.test(el.textContent)) { if (P.lang && P.lang() === 'en') { [...el.childNodes].forEach((n) => { if (n.nodeType === 3) n.remove(); }); el.insertAdjacentHTML('beforeend', '<span class="gp-hold-hint" translate="no">Hold to stamp</span>'); } else el.insertAdjacentHTML('beforeend', '<span class="gp-hold-hint">按住盖印</span>'); }
    el.setAttribute('aria-label', `${(el.getAttribute('aria-label') || el.textContent).replace('按住盖印', '').trim()}，按住盖印`);
    let t0 = 0; let raf = 0; let fired = false;
    const set = (p) => el.style.setProperty('--p', String(p));
    const stop = () => { cancelAnimationFrame(raf); el.classList.remove('holding'); if (!fired) set(0); };
    const tick = () => {
      const p = Math.min(1, (performance.now() - t0) / 600); set(p);
      if (p < 1) { raf = requestAnimationFrame(tick); return; }
      fired = true; el.classList.remove('holding');
      const o = typeof opts === 'function' ? opts(el) : opts;
      P.seal(o).then(() => { el._sealOk = true; set(0); fired = false; el.click(); });
    };
    el.addEventListener('pointerdown', (e) => { if (el.disabled) return; e.preventDefault(); fired = false; t0 = performance.now(); el.classList.add('holding'); raf = requestAnimationFrame(tick); });
    ['pointerup', 'pointerleave', 'pointercancel'].forEach((ev) => el.addEventListener(ev, stop));
    // keyboard / VoiceOver: Enter or Space activates the seal directly (no hold needed)
    el.addEventListener('keydown', (e) => { if ((e.key === 'Enter' || e.key === ' ') && !el._sealOk) { e.preventDefault(); const o = typeof opts === 'function' ? opts(el) : opts; P.seal(o).then(() => { el._sealOk = true; el.click(); }); } });
    // swallow the normal click until the ceremony has run
    el.addEventListener('click', (e) => {
      if (el._sealOk) { el._sealOk = false; return; }
      e.preventDefault(); e.stopImmediatePropagation();
      if (!fired) P.toast('按住按钮盖印');
    }, true);
  };

  /* auto-upgrade check-in buttons in the games after they render */
  const CHECKIN = /拍照打卡|打卡，盖|^\s*打卡\s*$|打卡付租金|确认到达|到达打卡|盖章|签到打卡|我已到达|到点打卡/;
  const glyphFor = (id, el) => {
    const title = (document.querySelector('#stack > .screen:last-child .nav .t') || {}).textContent || '';
    const name = (el.closest('[data-arg]') && el.closest('[data-arg]').dataset.arg) || '';
    const map = { 'play-session': '定', 'poi-challenge': '点', 'xmas-hunt': '樹', monopoly: '店', 'city-stamp': '签', 'roam-session': '游', 'poi-detail': '游', 'roam-map': '游' };
    return { glyph: map[id] || '印', title: id === 'monopoly' ? '打卡成功' : '到站，盖印', sub: title || name || '城瘾', label: id === 'xmas-hunt' ? '圣诞' : '城瘾' };
  };
  const wrap = (id) => { const d = P.pages[id]; if (!d) return; const orig = d.bind; d.bind = function (root, ctx) { if (orig) orig(root, ctx); try { upgrade(root, id); } catch (e) { console.error(e); } }; };
  function upgrade(root, id) {
    const scan = (scope) => scope.querySelectorAll('button').forEach((b) => { if (!b.dataset.gpHold && !b.disabled && CHECKIN.test(b.textContent.trim())) P.sealHold(b, () => glyphFor(id, b)); });
    scan(root);
    // VoiceOver: map pins and checkpoints say what they are and whether they're done (not colour alone)
    root.querySelectorAll('[data-cp]:not([aria-label])').forEach((el) => { el.setAttribute('role', 'button'); el.setAttribute('aria-label', `检查点 ${el.dataset.cp}${el.classList.contains('got') || el.classList.contains('on') ? '，已打卡' : ''}`); });
    root.querySelectorAll('.roam-journey-pin').forEach((g) => { const a = g.getAttribute('aria-label') || ''; if (g.classList.contains('done') && !/已打卡/.test(a)) g.setAttribute('aria-label', a + '，已打卡'); });
    // sheets rendered later (poi sheets, place cards) get the same treatment
    const sheet = document.getElementById('sheet');
    const mo = new MutationObserver(() => { if (!root.isConnected) { mo.disconnect(); return; } scan(sheet); });
    mo.observe(sheet, { childList: true, subtree: true });
  }
  const start0 = P.start;
  P.start = function () {
    if (/[?&]sealdemo\b/.test(location.search)) setTimeout(() => P.seal({ glyph: '定', title: '到站，盖印', sub: '外滩夜行计划 · 第 3 站', label: '城瘾' }), 1600);
    // play-session / poi-challenge follow the mini-program (owner 12-17): no hold-to-seal ceremony on their buttons
    ['xmas-hunt', 'monopoly', 'city-stamp', 'roam-session', 'poi-detail', 'roam-map', 'orienteering'].forEach(wrap);
    return start0.apply(this, arguments);
  };
})(window.Proto);
