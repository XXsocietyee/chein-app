/* core · entity links (12-19 owner round 3, DESIGN-STANDARD-1219 §3: "Entities are tappable everywhere they appear —
   club → club detail, person → profile, stop → stop detail, merchant → merchant detail").
   After a page renders, a known club / merchant name shown as plain text (not already inside a button or link, not the
   page's own title) becomes a tappable link to its page. zh and en names (the en pass may translate first). */
(function (P) {
  'use strict';
  const ENT = [
    { n: ['外滩夜行俱乐部', 'Bund Night Walk Club'], go: { push: 'club-detail', params: { id: 'c1' } } },
    { n: ['苏州河摄影社', 'Suzhou Creek Photo Club'], go: { push: 'club-detail', params: { id: 'c2' } } },
    { n: ['寻味城市小队', 'Taste the City squad'], go: { push: 'club-detail', params: { id: 'c3' } } },
    { n: ['河畔咖啡', 'Riverside Coffee'], go: { push: 'play-merchant', params: { name: '河畔咖啡' } } },
    { n: ['老码头咖啡', 'Old Dock Coffee'], go: { push: 'play-merchant', params: { name: '老码头咖啡' } } },
    { n: ['思南书局', 'Sinan Bookstore'], go: { push: 'play-merchant', params: { name: '思南书局' } } },
    { n: ['拾光咖啡', 'Shiguang Coffee'], go: { push: 'play-merchant', params: { name: '拾光咖啡' } } },
  ];
  // pages that ARE the entity (their header names it), forms where the name is an input value, and chat streams
  const SKIP_PAGES = /^(club-detail|play-merchant|sc-merchant-home|merchant-intro|channel-chat|im-chat|dc-[a-z-]*create|dc-channel-settings|dc-role-edit|dc-roles|dc-server-profile|invoice-apply|club-edit|club-create|whats-new-1218|popup-rules)$/;
  const ACT = 'button,a,input,textarea,select,label,summary,[data-push],[data-sheet],[data-cb],[role=button],[role=link],[data-tab],[data-state],[data-toast],[data-dialog],[data-asheet],[data-hs],[data-ta],.lt,h1,.navbar,.nav,[contenteditable],[translate="no"],.ent-link';
  const all = ENT.flatMap((e) => e.n.map((name) => ({ name, e })));
  const re = new RegExp(all.map((x) => x.name.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')).join('|'));
  function link(screen) {
    if (!screen || screen.dataset.entDone === '1') return;
    if (SKIP_PAGES.test(screen.dataset.page || '')) return;
    const tw = document.createTreeWalker(screen, NodeFilter.SHOW_TEXT);
    const hits = []; let n;
    while ((n = tw.nextNode())) { if (re.test(n.nodeValue) && n.parentElement && !n.parentElement.closest(ACT)) hits.push(n); }
    hits.forEach((node) => {
      const m = node.nodeValue.match(re); if (!m) return;
      const hit = all.find((x) => x.name === m[0]);
      const after = node.splitText(m.index); after.splitText(m[0].length);
      const sp = document.createElement('span');
      sp.className = 'ent-link'; sp.setAttribute('role', 'link'); sp.tabIndex = 0;
      sp.dataset.push = hit.e.go.push; sp.dataset.params = JSON.stringify(hit.e.go.params);
      sp.textContent = after.nodeValue; after.replaceWith(sp);
    });
  }
  const stack = document.getElementById('stack');
  if (stack) {
    let t = 0;
    new MutationObserver(() => { clearTimeout(t); t = setTimeout(() => { const s = [...stack.querySelectorAll('.screen')].pop(); if (s) link(s); }, 60); }).observe(stack, { childList: true, subtree: true });
  }
  const st = document.createElement('style');
  st.textContent = '.ent-link{cursor:pointer;text-decoration:underline;text-decoration-color:rgba(255,255,255,.28);text-underline-offset:3px;text-decoration-thickness:1px}.ent-link:active{opacity:.6}';
  document.head.appendChild(st);
})(window.Proto);
