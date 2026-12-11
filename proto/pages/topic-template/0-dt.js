/* Date localisation for this folder (AUDIT-2 P0 #2): remembers where this folder's pages start in P.order; the folder's
   zz-opt.js then wraps their render so "12月12日 周六 19:30"-style dates go through P.fmtDate in English. */
(function (P) {
  P.__dt = P.__dt || {};
  P.__dt['topic-template'] = P.order.length;
  if (!P.__dtWrap) {
    const fd = (html) => html.replace(/(\d{1,2})月(\d{1,2})日(\s*周[一二三四五六日])?(\s*\d{1,2}:\d{2})?/g, (m, mo, d, w, t) => {
      const iso = '2026-' + String(mo).padStart(2, '0') + '-' + String(d).padStart(2, '0') + (t ? ' ' + t.trim() : '');
      try { return P.fmtDate(iso, { style: t ? 'mdt' : w ? 'mdw' : 'md' }); } catch (_) { return m; }
    });
    P.__dtWrap = (folder) => {
      const from = P.__dt[folder] || 0;
      P.order.slice(from).forEach((id) => {
        const def = P.pages[id]; if (!def || def.__dt) return; def.__dt = 1;
        const r0 = def.render;
        def.render = function (ctx) { const h = r0.call(this, ctx); return (P.fmtDate && P.lang && P.lang() === 'en' && typeof h === 'string') ? fd(h) : h; };
      });
    };
  }
})(window.Proto);
