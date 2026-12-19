/* R5 · apply direction A (owner-1219f). Marks every R5 page (member, bets-passport, impact) with .r5a so the A kit
   (pages/bets-passport/00-r5a-kit.js) re-skins it, turns every in-page tab row into the iOS segmented control
   (Picker .segmented; NATIVE-RULES §2), and skins sheets presented over an R5 page. Loads after every R5 page file. */
(function (P) {
  'use strict';
  const R5 = ['passport-sets', 'stamp-set', 'stamp-earn', 'set-reward', 'game-recap', 'crew-diary', 'impact-month', 'impact-memory',
    'safety-share', 'privacy-nearby', 'profile-edit', 'crop', 'user-profile', 'follow-list', 'address-list', 'address-edit', 'character',
    'orient-score', 'badges', 'badge-3d', 'growth', 'leaderboard', 'video-bounty', 'settings', 'about', 'marketing', 'privacy', 'legal',
    'deregister', 'report', 'report-list', 'report-detail', 'complaint', 'appeal', 'invite', 'age-gate', 'minor-mode', 'guardian-auth',
    'collection-book'];
  P.r5ids = R5;
  const segify = (root) => root.querySelectorAll('.seg.cyt').forEach((seg) => {
    if (seg.classList.contains('cyt-segmented')) return;
    seg.className = seg.className.replace(/\bcyt-(fill|wide|plain|icon)\b/g, '').trim() + ' cyt-segmented';
    const b = seg.querySelector('button.sel') || seg.querySelector('button');
    requestAnimationFrame(() => P.ui.placeThumb(seg, b));
  });
  P.r5segify = segify;
  // screens are tagged as they are added to the stack, so later re-registrations of a page keep the A skin
  const R5set = new Set(R5);
  const tag = (el) => { if (el.classList && el.classList.contains('screen') && R5set.has(el.dataset.page) && !el.classList.contains('r5a')) { el.classList.add('r5a'); segify(el); } };
  const stackEl = document.getElementById('stack');
  if (stackEl && window.MutationObserver) {
    new MutationObserver((ms) => ms.forEach((m) => m.addedNodes.forEach(tag))).observe(stackEl, { childList: true });
    stackEl.querySelectorAll('.screen').forEach(tag);
  }
  // sheets presented over an R5 page take the A surface
  const sheet = document.getElementById('sheet');
  if (sheet && window.MutationObserver) {
    new MutationObserver(() => {
      const on = sheet.classList.contains('on');
      const tops = [...document.querySelectorAll('#stack > .screen')].filter((s) => !s.classList.contains('leave'));
      const top = tops[tops.length - 1];
      const want = on && top && top.classList.contains('r5a');
      if (want && !sheet.classList.contains('r5a-sheet')) { sheet.classList.add('r5a-sheet'); segify(sheet); }
      else if (!want && sheet.classList.contains('r5a-sheet')) sheet.classList.remove('r5a-sheet');
    }).observe(sheet, { attributes: true, attributeFilter: ['class'] });
  }
})(window.Proto);
