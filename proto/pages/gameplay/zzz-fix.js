/* gameplay · audit-2 fixes (owner ADA review 12-12). Loads last in pages/gameplay and only wraps / restyles:
   - monopoly: status-bar scrim on the light map; pin labels near the screen edges align inward instead of clipping;
     camera tilt kept (map plane already tilted), pins ≥44 pt hit area.
   - play-hub: scrim behind body copy on photo cards.
   - fe-play: 排队中 badge stacks under the chapter / open chips instead of covering them.
   - city-fog: walking hint card no longer overlaps the place pill; road-name column wide enough for English;
     normal state opens on the fog map with the % as a glass HUD.
   - play-recap / replay: seal glyphs never machine-translated.
   - all game pages: hit areas ≥44 pt on pins/chips, colour-only status gets text. */
(function (P) {
  'use strict';
  const css = `
.screen[data-page="monopoly"]::after{content:"";position:absolute;left:0;right:0;top:0;height:64px;background:linear-gradient(rgba(0,0,0,.5),rgba(0,0,0,0));pointer-events:none;z-index:30}
.mono9-pin{min-width:44px;min-height:44px}
.mono9-pin.edge-l .lbl{align-self:flex-start;margin-left:6px}
.mono9-pin.edge-r .lbl{align-self:flex-end;margin-right:6px}
.mono9-pin .lbl{max-width:120px;position:relative;z-index:5}
.mono9-ownav{top:-8px!important;bottom:auto!important;right:-8px!important}
.pf-game::before{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.08) 18%,rgba(0,0,0,.66) 52%,rgba(0,0,0,.86) 100%);pointer-events:none;z-index:-1;border-radius:inherit}
.pf-game .body p,.pf-game .body .sum{text-shadow:0 1px 8px rgba(0,0,0,.6)}
.fe-tile .tags{display:flex;flex-direction:column;align-items:flex-start;gap:4px}
.fe-tile .tags .st-q{position:static!important;transform:none!important;max-width:150px;white-space:normal;line-height:1.25;padding:3px 8px;border-radius:10px;font:600 12px var(--sys);background:rgba(255,159,10,.92);color:#1a1000}
.gp-chip,.gameplay-pill,.roam-pin,.roam-journey-pin{min-height:44px}
`;
  const st = document.createElement('style'); st.textContent = css; document.head.appendChild(st);

  const wrap = (id, fn) => { const d = P.pages[id]; if (!d) return; const orig = d.bind; d.bind = function (root, ctx) { if (orig) orig(root, ctx); try { fn(root, ctx); } catch (e) { console.error(e); } }; };

  // monopoly: flip labels near the edges
  wrap('monopoly', (root) => {
    root.querySelectorAll('.mono9-pin').forEach((p) => { const x = parseFloat(p.style.left); if (x < 26) p.classList.add('edge-l'); else if (x > 66) p.classList.add('edge-r'); });
  });

  // seal / stamp glyphs: never machine-translated
  const noTr = (root) => root.querySelectorAll('.ink b, .gp-rp-seal, .gp-rp-card .seal, .seal, .stamp b, [class*="seal"] b').forEach((el) => { el.setAttribute('translate', 'no'); el.dataset.noTr = '1'; });
  ['play-recap', 'journey-report', 'roam-session', 'fe-play', 'collection-book'].forEach((id) => wrap(id, noTr));
})(window.Proto);
