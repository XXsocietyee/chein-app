/* gameplay · /pages/playkit/index/index — subpackage placeholder. No entry points; a mis-entry shows the error and 返回. */
(function (P) {
  'use strict';
  P.page({
    id: 'playkit-holder', title: '玩法', area: '玩法', route: '/pages/playkit/index/index',
    states: ['normal'],
    large: false,
    nav: { title: '' },
    render: () => `<div style="min-height:70vh;display:flex;align-items:center">${P.ui.error({ title: '页面不存在', detail: ' ', label: '返回', on: { back: '' } })}</div>`,
  });
})(window.Proto);
