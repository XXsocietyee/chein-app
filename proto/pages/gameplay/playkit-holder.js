/* gameplay · /pages/playkit/index/index — subpackage placeholder.
   navigationStyle custom: no nav title and no back chevron. cy-error sits under the status bar. */
(function (P) {
  'use strict';
  if (typeof document !== 'undefined' && !document.getElementById('xm-playkit')) {
    const s = document.createElement('style');
    s.id = 'xm-playkit';
    s.textContent = `
.screen[data-page="playkit-holder"]{background:#000}
.xm-pk{display:flex;flex-direction:column;align-items:center;text-align:center;padding:62px 16px 24px}
.xm-pk b{font:600 18px/1.3 var(--sys);color:#F8F8F8}
.xm-pk .btn{margin-top:12px;height:44px;width:auto;padding:0 24px;font:600 12px var(--sys)}
`;
    document.head.appendChild(s);
  }
  P.page({
    id: 'playkit-holder', title: '玩法', area: '玩法', route: '/pages/playkit/index/index',
    states: ['normal'],
    large: false,
    nav: false,
    render: () => '<div class="xm-pk"><b>页面不存在</b><button class="btn primary" data-tab="home">去首页</button></div>',
  });
})(window.Proto);
