/* review · studio2 storyboard — the theme-studio author journey (write → place → test → publish) as connected frames.
   Each frame is the real headless render (review-shots/studio2/*.png) of a studio2 page; tap it to open the live page.
   Annotations come from P.s2.SCREENS (pages/studio2/00-kit.js) so the storyboard, the pages and the PR table agree.
   Method (owner's order): 1 structure from a real reference → 2 components (reused vs new) → 3 our style & logic. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const LINKS = { '0': '点一个作品 / 新建', '1': '输入 “/” 或点 ＋', '1b': '点章节下的地点胶囊', '2': '放好后回到文档，点 ▶ 试玩', '3': '回到编辑，点 发布' };

  P.page({
    id: 'studio2-storyboard', title: '主题工作室 · 故事板', area: '主题工作室 · studio2', route: null,
    states: ['normal'],
    nav: { title: '' },
    render: () => {
      const S2 = P.s2;
      if (!S2) return '<div class="pad">studio2 kit 未加载</div>';
      const tags = (arr, cls) => arr.map((t) => `<span class="s2-tag ${cls || ''}">${esc(t)}</span>`).join('');
      const frames = S2.SCREENS.map((s, i) => `
        <div class="s2-fr">
          <div class="th"${P.ui.attrs({ push: s.id, pstate: s.state })} role="button" aria-label="打开 ${esc(s.verb)}"><img src="review-shots/studio2/${s.shot}.png" alt="${esc(s.verb)} 截图" loading="lazy"></div>
          <dl class="an">
            <h4><em>${esc(s.step)}</em>${esc(s.verb)}</h4>
            <dt>参考结构</dt><dd>${esc(s.ref)}</dd>
            <dt>组件 · 复用</dt><dd>${tags(s.reuse)}</dd>
            <dt>组件 · 新增</dt><dd>${tags(s.fresh, 'new')}</dd>
            <dt>页头</dt><dd><b style="color:var(--i)">${esc(s.header)}</b>　${esc(s.why)}</dd>
          </dl>
        </div>${i < S2.SCREENS.length - 1 ? `<div class="s2-link">${esc(LINKS[s.step] || '')}</div>` : ''}`).join('');
      const table = `<div class="s2-table" role="table"><div role="row"><span>页面</span><span>参考 / 组件</span><span>页头</span></div>${S2.SCREENS.map((s) => `<div role="row"><span>${esc(s.verb)}</span><span>${esc(s.ref.split('·')[0])} · 复用 ${s.reuse.length} · 新增 ${s.fresh.length}</span><span>${esc(s.header)}</span></div>`).join('')}</div>`;
      return `<div class="lt">主题工作室</div><div class="s2 s2-sb">
        <p class="intro">作者的一条路：写 → 放 → 试 → 发。每一帧先找一个真实的优秀页面定结构，再把它拆成组件（能复用的都复用），最后套上城瘾玩家端的样式：暖黑纸面、米白主按钮、暖红只做小标记，关闭在左上。</p>
        <div class="s2-steps"><span><b>1</b> 结构</span><span><b>2</b> 组件</span><span><b>3</b> 样式与逻辑</span></div>
        ${frames}${table}</div>`;
    },
    bind: (root) => P.s2 && P.s2.mark(root),
  });
})(window.Proto);
