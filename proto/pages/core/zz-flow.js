/* Design standards P1 — continuity and coherence.
   #7  Shared elements: when a page opens from something holding a picture, that picture flies to where the same
       picture sits on the new page (matched by image), then hands over. Nothing teleports.
   #9  Pull-to-refresh as a real pull: at the top of a root page, pull down; the seal inks in with the pull and
       releases at 64 pt with a light haptic, then springs back.
   #13 Reduce Transparency: review-panel toggle + the system setting swap glass for solid fills.
   #14 Sheet stacking / sequencing: the dock steps away before a sheet rises. */
(function (P) {
  const phone = document.getElementById('phone');
  const imgOf = (el) => { if (!el) return ''; if (el.tagName === 'IMG') return el.getAttribute('src') || ''; const m = (el.getAttribute('style') || '').match(/background-image:\s*url\(['"]?([^'")]+)/); return m ? m[1] : ''; };
  const pics = (root) => [...root.querySelectorAll('img, [style*="background-image"]')].filter((x) => imgOf(x) && !x.closest('.amb'));
  const rectIn = (el) => { const pr = phone.getBoundingClientRect(); const r = el.getBoundingClientRect(); const z = pr.width / phone.offsetWidth || 1; return { x: (r.left - pr.left) / z, y: (r.top - pr.top) / z, w: r.width / z, h: r.height / z }; };
  let lastTap = null;
  phone.addEventListener('pointerdown', (e) => { lastTap = e.target.closest('[data-push]'); }, true);
  const push0 = P.nav.push;
  P.nav.push = function (id, params, state) {
    const src = lastTap && lastTap.isConnected ? pics(lastTap)[0] : null; lastTap = null;
    const from = src ? rectIn(src) : null; const url = src ? imgOf(src) : '';
    const r = push0.apply(this, arguments);
    if (!from || phone.classList.contains('reduce-motion') || from.w < 24) return r;
    requestAnimationFrame(() => {
      const top = document.querySelector('#stack > .screen:last-child'); if (!top) return;
      const dst = pics(top).find((x) => imgOf(x) === url && x.getBoundingClientRect().width > 20); if (!dst) return;
      const to = rectIn(dst); if (to.y > phone.offsetHeight) return;
      const radius = getComputedStyle(dst).borderRadius || '16px';
      const fly = document.createElement('div'); fly.className = 'share-fly';
      fly.style.cssText = `left:${from.x}px;top:${from.y}px;width:${from.w}px;height:${from.h}px;background-image:url(${url});border-radius:${getComputedStyle(src).borderRadius || '16px'}`;
      phone.appendChild(fly); dst.style.visibility = 'hidden';
      const a = fly.animate([{ transform: 'none' }, { transform: `translate(${to.x - from.x}px,${to.y - from.y}px) scale(${to.w / from.w},${to.h / from.h})`, borderRadius: radius }], { duration: 460, easing: getComputedStyle(document.documentElement).getPropertyValue('--spring') || 'ease-out', fill: 'forwards' });
      a.onfinish = () => { dst.style.visibility = ''; fly.animate([{ opacity: 1 }, { opacity: 0 }], { duration: 120 }).onfinish = () => fly.remove(); };
    });
    return r;
  };

  /* pull-to-refresh */
  const PULL = 64; let pl = null;
  const ind = document.createElement('div'); ind.className = 'ptr'; ind.innerHTML = '<svg viewBox="0 0 40 40" width="34" height="34" aria-hidden="true"><circle cx="20" cy="20" r="16" fill="none" stroke="rgba(255,255,255,.18)" stroke-width="2.5"/><circle class="ptr-ring" cx="20" cy="20" r="16" fill="none" stroke="#FF453A" stroke-width="2.5" stroke-linecap="round" stroke-dasharray="100.5" stroke-dashoffset="100.5" transform="rotate(-90 20 20)"/><text x="20" y="26" text-anchor="middle" font-size="16" font-weight="800" fill="#FF453A" opacity=".0" class="ptr-g">印</text></svg>';
  phone.appendChild(ind);
  const setPull = (d) => { const p = Math.min(1, d / PULL); ind.style.transform = `translate(-50%, ${Math.min(d, 110) * 0.6}px) scale(${0.6 + 0.4 * p})`; ind.style.opacity = String(Math.min(1, d / 24)); ind.querySelector('.ptr-ring').style.strokeDashoffset = String(100.5 * (1 - p)); ind.querySelector('.ptr-g').style.opacity = String(p); };
  const startPull = (y, scr) => { pl = { y0: y, scr, d: 0, fired: false }; };
  const movePull = (y) => {
    if (!pl) return; const raw = y - pl.y0; if (raw <= 0 || pl.scr.scrollTop > 0) { setPull(0); return; }
    pl.d = raw * 0.55; setPull(pl.d); pl.scr.style.transform = `translateY(${Math.min(pl.d, 110) * 0.5}px)`; pl.scr.style.transition = 'none';
    if (!pl.fired && pl.d >= PULL) { pl.fired = true; P.haptic && P.haptic('light'); }
  };
  const endPull = () => {
    if (!pl) return; const s = pl; pl = null; s.scr.style.transition = '';
    const back = () => P.spring({ from: Math.min(s.d, 110) * 0.5, to: 0, response: 0.4, damping: 0.8, onUpdate: (v) => { s.scr.style.transform = v ? `translateY(${v}px)` : ''; setPull(v * 2); } });
    if (s.d >= PULL) {
      ind.classList.add('spin'); P.toast(P.lang && P.lang() === 'en' ? 'Up to date' : '已刷新');
      setTimeout(() => { ind.classList.remove('spin'); P.haptic && P.haptic('success'); back(); }, 700);
    } else back();
  };
  const rootOK = (scr) => scr && scr.classList.contains('is-root') && !['roam', 'channel', 'home'].includes(scr.dataset.page) && scr.scrollTop <= 0;
  phone.addEventListener('touchstart', (e) => { const scr = e.target.closest('#stack > .screen'); if (rootOK(scr) && !e.target.closest('.sheet,.hscroll,[data-seg]')) startPull(e.touches[0].clientY, scr); }, { passive: true });
  phone.addEventListener('touchmove', (e) => { if (pl) movePull(e.touches[0].clientY); }, { passive: true });
  phone.addEventListener('touchend', endPull); phone.addEventListener('touchcancel', endPull);
  phone.addEventListener('mousedown', (e) => { const scr = e.target.closest('#stack > .screen'); if (rootOK(scr) && !e.target.closest('button,a,input,.hscroll,[data-seg]')) startPull(e.clientY, scr); });
  window.addEventListener('mousemove', (e) => { if (pl) movePull(e.clientY); });
  window.addEventListener('mouseup', endPull);

  /* P2: on 主页 the avatar sinks into the Dynamic Island as you scroll (shrinks, rises, fades into the island) */
  new MutationObserver((ms) => ms.forEach((m) => m.addedNodes.forEach((n) => {
    if (n.nodeType !== 1 || n.dataset.page !== 'me') return;
    const av = n.querySelector('.avatar'); if (!av) return;
    n.addEventListener('scroll', () => { const y = Math.min(140, n.scrollTop); const p = y / 140; av.style.transform = `translateY(${-y * 0.55}px) scale(${1 - p * 0.75})`; av.style.opacity = String(1 - p * 1.1); }, { passive: true });
  }))).observe(document.getElementById('stack'), { childList: true });

  /* Final audit P0-2: a sheet's header ✓ mirrors its main button — dimmed while the form is incomplete,
     and a tap on it then says what is missing (warning haptic) instead of doing nothing. */
  const sh = document.getElementById('sheet');
  const syncOk = () => {
    const ok = sh && sh.querySelector('.ios-ok, .tt-gc, .tto-ok'); if (!ok) return;
    const primary = [...sh.querySelectorAll('.btn.primary, .rv-btn.pri')].pop();
    const off = !!(primary && (primary.disabled || primary.classList.contains('dim') || primary.getAttribute('aria-disabled') === 'true'));
    // only write when it changes: setAttribute always queues a mutation record, and this observer watches aria-disabled,
    // so an unconditional write re-triggered syncOk forever and froze the page whenever a sheet with a header ✓ opened
    if (ok.classList.contains('is-off') !== off) ok.classList.toggle('is-off', off);
    if (ok.getAttribute('aria-disabled') !== String(off)) ok.setAttribute('aria-disabled', String(off));
  };
  if (sh) {
    new MutationObserver(syncOk).observe(sh, { subtree: true, childList: true, attributes: true, attributeFilter: ['disabled', 'class', 'aria-disabled'] });
    sh.addEventListener('input', syncOk);
    sh.addEventListener('click', (e) => {
      const ok = e.target.closest('.ios-ok.is-off, .tt-gc.is-off, .tto-ok.is-off'); if (!ok) return;
      e.preventDefault(); e.stopImmediatePropagation();
      P.haptic && P.haptic('warning');
      const need = sh.querySelector('.req, [required], .hint, .field label'); const lab = need ? (need.closest('.field') || need).querySelector('label')?.textContent : '';
      P.toast(lab ? `请先填写「${lab.replace(/[*＊\s]/g, '')}」` : '请先完成必填项');
      const first = sh.querySelector('input:not([type=hidden]), textarea'); if (first && !first.value) first.focus({ preventScroll: false });
    }, true);
  }

  /* Reduce Transparency */
  const box = document.getElementById('pp-a11y');
  if (box && !box.querySelector('[data-a11y="transparency"]')) { const b = document.createElement('button'); b.dataset.a11y = 'transparency'; b.textContent = '降低透明度'; b.addEventListener('click', () => { const on = phone.classList.toggle('reduce-transparency'); b.classList.toggle('sel', on); P.toast(on ? '已降低透明度' : '已恢复透明度'); }); box.appendChild(b); }
  if (window.matchMedia && matchMedia('(prefers-reduced-transparency: reduce)').matches) phone.classList.add('reduce-transparency');
})(window.Proto);
