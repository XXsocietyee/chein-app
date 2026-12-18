/* gameplay · 圣诞寻树: /subpackageJourney/pages/xmas/index (选一座城) and /subpackageJourney/pages/xmas/city/index.
   12-18 xcx-parity: the invented copy that lived here (resume card, 和朋友一起走 group, in-page hunt / finale / card
   sheets) is gone. The mini-program pages are rebuilt once, in roam-journey/journey.js (ids journey-xmas /
   journey-xmas-city). These two ids stay registered because the home feed, theme picker and zz-seal link to them;
   journey.js (loaded later) fills them with the same render, states and refs, so both ids show the mini-program page. */
(function (P) {
  'use strict';
  P.page({ id: 'xmas-intro', title: '圣诞寻树', area: '玩法', route: '/subpackageJourney/pages/xmas/index', nav: false, render: () => '' });
  P.page({ id: 'xmas-hunt', title: '圣诞寻树', area: '玩法', route: '/subpackageJourney/pages/xmas/city/index', nav: false, render: () => '' });
})(window.Proto);
