/* owner-1219f · lane R4 · scan-to-collectible pages on direction A (player dark, merchant light; shared layer:
   pages/gameplay/zzzz-r4-1219f.js). */
(function (P) {
  'use strict';
  const R4 = P.r4; if (!R4) return;
  R4.IDS.forEach((id) => { if (P.pages[id]) R4.wrap(id); });
  R4.sheets();
  R4.lightCopy('sc-css', /cam|coach|ar-|-ar\b|viewer|hud|find|reticle/i);
})(window.Proto);
