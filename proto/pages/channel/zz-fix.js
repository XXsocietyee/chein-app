/* Audit-2 fixes for the channel lane (ada/AUDIT-2.md §4).
   - P0 #9 channel-chat: the pinned notice is part of the message flow (no sticky overlap of the first message header).
   - P1 #13 channel: voice "说话中" label no longer clips at the right edge.
   - P1 #11 post-feed: the ＋ FAB drops to the bottom corner when the dock hides, and never sits on the dock.
   - P2 #15 dc-events: tighter invite card.
   - Glass only on floating controls: content panels/cards lose backdrop blur.
   - Single-character avatar initials / server letters are marked translate="no" so English mode never turns 圣 into "Holy". */
(function (P) {
  'use strict';
  const st = document.createElement('style');
  st.textContent = `
.channel-pinned{position:relative;top:auto;z-index:1;margin:2px 12px 10px;background:rgba(255,255,255,.07);backdrop-filter:none;-webkit-backdrop-filter:none}
.channel-pinned .tx b{font-size:12px}
.dc-panel{background:rgba(24,24,27,.96);backdrop-filter:none;-webkit-backdrop-filter:none}
.dc-vu{margin-right:16px}
.dc-vu>span{min-width:0}
.dc-vu .live{flex:0 0 auto;white-space:nowrap;font:600 12px var(--sys);padding-left:2px;margin-left:4px!important}
/* audit-3: the speaking label sits right after the name (never under the avatar dock button), and the list scrolls clear of the dock */
.dc-panel{padding-bottom:156px}
.dc-vu .dcav{font-size:12px}
.dcx-inv{background:rgba(36,36,40,.92);backdrop-filter:none;-webkit-backdrop-filter:none}
#phone:has(.tabbar.gone) .th2-fab{top:672px}
/* ≥44 pt hit areas for small text buttons on social pages (visual size unchanged) */
:is(.screen[data-page^="dc-"],.screen[data-page^="club"],.screen[data-page^="channel"],.screen[data-page^="im-"],.screen[data-page^="post-"],.screen[data-page="notifications"],.screen[data-page="search"],.screen[data-page="city-picker"],.screen[data-page="home-feed"]) :is(button.link,.clubs-a-mini,.clubs-a-quit,.dc-cath,.th2-acts button){position:relative}
:is(.screen[data-page^="dc-"],.screen[data-page^="club"],.screen[data-page^="channel"],.screen[data-page^="im-"],.screen[data-page^="post-"],.screen[data-page="notifications"],.screen[data-page="search"],.screen[data-page="city-picker"],.screen[data-page="home-feed"]) :is(button.link,.clubs-a-mini,.clubs-a-quit)::after{content:"";position:absolute;left:-6px;right:-6px;top:50%;height:44px;transform:translateY(-50%)}
.th2-fab{box-shadow:0 8px 24px rgba(0,0,0,.45)}
.dcx-inv{border-radius:16px}
.dcx-inv .pill{padding:8px 12px;min-height:52px}
.dcx-inv .map{height:112px}
.dcx-inv.open .card{max-height:380px}
`;
  document.head.appendChild(st);

  // translate="no" on single CJK glyph avatars / letters / seals
  const CJK1 = /^[一-鿿]$/;
  function markGlyphs(root) {
    root.querySelectorAll('span,em,b,i,div,button').forEach((el) => {
      if (el.childElementCount || el.hasAttribute('translate')) return;
      const t = (el.textContent || '').trim();
      if (CJK1.test(t)) el.setAttribute('translate', 'no');
    });
  }
  const stack = document.getElementById('stack');
  if (stack) new MutationObserver((ms) => ms.forEach((m) => m.addedNodes.forEach((n) => { if (n.nodeType === 1) markGlyphs(n); }))).observe(stack, { childList: true, subtree: true });
})(window.Proto);
