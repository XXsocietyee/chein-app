/* roam-journey · audit-2 fixes: content-layer cards on the map are opaque (glass is reserved for floating
   controls); pins/chips get 44 pt hit areas; stamp glyphs are never machine-translated. */
(function (P) {
  'use strict';
  const st = document.createElement('style');
  st.textContent = `
.ro-card{background:rgba(24,24,28,.97)!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important}
.roam-journey-pin,.ro-chip,.ro-pin{min-width:44px;min-height:44px}
`;
  document.head.appendChild(st);
  const wrap = (id, fn) => { const d = P.pages[id]; if (!d) return; const orig = d.bind; d.bind = function (root, ctx) { if (orig) orig(root, ctx); try { fn(root, ctx); } catch (e) { console.error(e); } }; };
  const noTr = (root) => root.querySelectorAll('.stamp b, [class*="stamp"] b, [class*="seal"] b').forEach((el) => { el.setAttribute('translate', 'no'); el.dataset.noTr = '1'; });
  ['roam-session', 'roam-passport', 'journey-report', 'p3-stamp-album', 'city-stamp'].forEach((id) => wrap(id, noTr));
})(window.Proto);
