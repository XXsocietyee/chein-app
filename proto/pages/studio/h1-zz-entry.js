/* studio · H1 · entry point: 我的 → 我的 segment → 创作 · 我的工作室 (after 订单 / 项目).
   Based on: CreatorContentViews.swift (creator centre hosts CreatorStudioEntrySection), CreatorStudioMount.swift (the
   studio row appears only when the creator grant answers). Wraps the me render; leaves the rest of the page as is. */
(function (P) {
  'use strict';
  const d = P.pages.me; if (!d || !P.a1) return;
  const A1 = P.a1;
  const r0 = d.render;
  d.render = (ctx) => {
    const html = r0(ctx);
    if (typeof html !== 'string' || /signed-out|loading|error/.test(ctx.state)) return html;
    const empty = ctx.state === 'empty';
    const sec = `<div class="a1-sec" data-sth-entry>${A1.head('创作')}${A1.list([{ icon: 'pencil', tint: '#B8281F', title: '我的工作室', sub: empty ? '从一句想法或玩法模板开始' : '3 份草稿 · 1 份审核中', on: empty ? { push: 'studio-home', pstate: 'empty' } : { push: 'studio-home' } }])}</div>`;
    const mark = '<div data-pane-for="mes" data-p="1"';
    const i = html.indexOf(mark);
    if (i < 0) return html;
    const j = html.lastIndexOf('</div>', i);
    return html.slice(0, j) + sec + html.slice(j);
  };
})(window.Proto);
