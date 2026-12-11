/* Audit-2 fixes for the home-search lane (ada/AUDIT-2.md §4).
   - P0 #8 notifications: the push card's 打开 button never wraps.
   - P1 #16 city-picker: the A–Z index is one tall 44 pt-wide strip; touch-dragging along it scrubs the list.
   - P1 #17 merchant-intro: a house-style illustration replaces the stock photo; step 1 explains why 继续 is disabled.
   - Hit areas ≥ 44 pt for small text links in these pages. */
(function (P) {
  'use strict';
  const K = 'home-search-';
  const st = document.createElement('style');
  st.textContent = `
.np-card>div{flex:1;min-width:0}
.np-card .btn{flex:0 0 auto;white-space:nowrap;min-width:64px;height:36px}
.${K}idx{right:0;top:180px;width:44px;align-items:center;font:600 12px var(--sys);padding:6px 0;touch-action:none;user-select:none}
.${K}idx button{width:44px;height:19px;padding:0;border:0;background:none;color:inherit;font:inherit;cursor:pointer}
.${K}idx.on{background:rgba(255,255,255,.08);border-radius:22px}
.${K}idx-bubble{position:absolute;right:60px;width:56px;height:56px;border-radius:28px;background:rgba(40,40,44,.92);display:grid;place-items:center;font:700 24px var(--sysd);color:#fff;pointer-events:none;z-index:6}
.mi-illu{background:#141418!important}
.mi-illu svg{position:absolute;inset:0;width:100%;height:100%}
.mi-why{display:flex;align-items:center;gap:6px;justify-content:center;font-size:13px;color:var(--ink2)}
.mi-why b{color:#FF6961}
`;
  document.head.appendChild(st);

  /* House-style illustration: a street of small shop fronts under awnings, a route of seals walking past them. */
  P.mInfoIllu = () => {
    const shops = [['#C8102E', '咖'], ['#E8A23A', '书'], ['#5B8DEF', '茶'], ['#62B26F', '花']];
    const w = 402; const base = 380;
    const fronts = shops.map(([c, g], i) => {
      const x = 22 + i * 94;
      const stripes = Array.from({ length: 6 }, (_, k) => `<rect x="${x + k * 13}" y="${base - 150}" width="13" height="26" fill="${k % 2 ? '#F6F1E6' : c}"/>`).join('');
      return `<g><rect x="${x}" y="${base - 124}" width="78" height="124" rx="4" fill="#24242a"/>${stripes}<path d="M${x} ${base - 124} q6.5 10 13 0 q6.5 10 13 0 q6.5 10 13 0 q6.5 10 13 0 q6.5 10 13 0 q6.5 10 13 0" fill="${c}"/><rect x="${x + 12}" y="${base - 96}" width="54" height="40" rx="3" fill="#F6D88A" opacity=".85"/><rect x="${x + 28}" y="${base - 48}" width="22" height="48" rx="2" fill="#141418"/><circle cx="${x + 39}" cy="${base - 168}" r="15" fill="#F6F1E6"/><text x="${x + 39}" y="${base - 163}" text-anchor="middle" font-size="16" font-weight="700" fill="${c}" font-family="PingFang SC,sans-serif">${g}</text></g>`;
    }).join('');
    const route = `<path d="M10 ${base + 34} C 90 ${base + 14}, 160 ${base + 54}, 240 ${base + 30} S 360 ${base + 18}, 392 ${base + 38}" fill="none" stroke="#F6F1E6" stroke-width="3" stroke-dasharray="2 9" stroke-linecap="round" opacity=".7"/>`;
    const seals = [[70, 28], [180, 40], [290, 30]].map(([x, dy]) => `<g transform="translate(${x} ${base + dy}) rotate(-8)"><rect x="-13" y="-13" width="26" height="26" rx="4" fill="#C8102E"/><text y="5" text-anchor="middle" font-size="14" font-weight="800" fill="#F6F1E6" font-family="PingFang SC,sans-serif">印</text></g>`).join('');
    return `<svg viewBox="0 0 ${w} 520" preserveAspectRatio="xMidYMid slice" role="img" aria-label="一条街上的几家小店，玩家沿路线依次盖印"><defs><radialGradient id="mi-sky" cx="50%" cy="20%" r="80%"><stop offset="0" stop-color="#3a2d52"/><stop offset=".6" stop-color="#1a1822"/><stop offset="1" stop-color="#141418"/></radialGradient></defs><rect width="${w}" height="520" fill="url(#mi-sky)"/><circle cx="320" cy="90" r="26" fill="#F6D88A" opacity=".9"/><rect y="${base}" width="${w}" height="140" fill="#1d1d22"/>${fronts}${route}${seals}</svg>`;
  };

  /* city-picker: drag along the index to scrub */
  const stack = document.getElementById('stack');
  if (stack) new MutationObserver((ms) => ms.forEach((m) => m.addedNodes.forEach((n) => {
    if (n.nodeType !== 1 || n.dataset.page !== 'city-picker') return;
    const idx = n.querySelector('.' + K + 'idx'); if (!idx) return;
    let bubble = null;
    const at = (e) => { const b = document.elementFromPoint(e.clientX, e.clientY); const k = b && b.closest('[data-hsidx]'); if (!k) return;
      const t = n.querySelector('#hs-city-' + k.dataset.hsidx); if (t) n.scrollTop = t.offsetTop - 110;
      if (!bubble) { bubble = document.createElement('div'); bubble.className = K + 'idx-bubble'; n.appendChild(bubble); }
      bubble.textContent = k.dataset.hsidx; bubble.style.top = (k.offsetTop + idx.offsetTop - 18) + 'px'; };
    const pin = () => { idx.style.top = (n.scrollTop + 150) + 'px'; }; n.addEventListener('scroll', pin, { passive: true }); pin();
    idx.addEventListener('pointerdown', (e) => { idx.classList.add('on'); idx.setPointerCapture(e.pointerId); at(e); });
    idx.addEventListener('pointermove', (e) => { if (idx.classList.contains('on')) at(e); });
    const end = () => { idx.classList.remove('on'); if (bubble) { bubble.remove(); bubble = null; } };
    idx.addEventListener('pointerup', end); idx.addEventListener('pointercancel', end);
  }))).observe(stack, { childList: true });
})(window.Proto);
