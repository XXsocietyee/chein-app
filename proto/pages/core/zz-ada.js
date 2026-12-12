/* ADA verification checklist in the review panel: each row jumps to the exact page/state that demonstrates it. */
(function (P) {
  const ITEMS = [
    ['落印 · 盖下城瘾印章', '按住「按住盖印」0.6 秒：印章落下、晕墨、飞进护照', { id: 'fe-play', state: 'station', demo: 'seal' }],
    ['雾散 · 走过的街雾气散开', '城市迷雾地图自动演示行走', { id: 'city-fog' }],
    ['回放 · 路线重绘 + 分享卡', '本局回顾自动播放', { id: 'play-recap' }],
    ['灵动岛 · 路线实时活动', '点按展开，长按看操作，左右滑切换', { id: 'roam', demo: 'route' }],
    ['灵动岛 · 消息 / 邀请 / 组队通知', '上滑关闭，点按打开', { id: 'clubs', demo: 'invite' }],
    ['底部导航 · 玻璃 + 黑色选中', '拖动选中块在标签间移动；滚动后收起', { id: 'clubs' }],
    ['卡片放大转场 + 果冻回弹', '点任意俱乐部卡片进入，返回时缩回卡片', { id: 'clubs' }],
    ['长按预览 + 玻璃菜单', '长按一条帖文或卡片', { id: 'post-feed' }],
    ['左右滑动操作', '在频道 → 消息里左滑一行，长按看更多操作', { id: 'channel', state: 'dm' }],
    ['弹窗 · 半屏/全屏、叠层、玻璃 ✕/✓', '发布 → 新建主题（全屏），任意表单弹窗', { id: 'template' }],
    ['表单 · 照小程序版式', '发布主题 / 发布玩法 / 编辑玩法模板，原生分组单元格', { id: 'publish-topic' }],
    ['自由探索 · 卡包不分先后', '拆卡包、任选一家、集章', { id: 'fe-play' }],
    ['城市大富翁 · v9 浅色地图', '地契、骰子、租金、赛季', { id: 'monopoly' }],
    ['开始漫游 · 三种玩法同一平台', '城市定向 / 自由探索 / 城市大富翁', { id: 'play-hub' }],
    ['到达核验 · 距离精度、申诉', '', { id: 'play-arrive', state: 'too-far' }],
    ['频道 · Discord 结构', '服务器栏、分类、活动日历、建频道', { id: 'channel' }],
    ['帖文 · Threads 样式', '', { id: 'post-feed' }],
    ['我的 · 等级/连续/收集册', '', { id: 'me' }],
    ['英文版 · 全部翻译', '切到 English 再看任意页面', { id: 'home', lang: 'en' }],
    ['辅助功能 · 大字号/减弱动态/增强对比', '用上方「辅助功能」切换', { id: 'topic-detail' }],
  ];
  const box = document.getElementById('pp-ada'); if (!box) return;
  box.innerHTML = ITEMS.map(([t, d, go], i) => `<button data-ada="${i}"><span><b style="color:#F8F8F8;font-weight:600">${i + 1}. ${P.esc(t)}</b>${d ? `<br><span style="color:#8a8a93">${P.esc(d)}</span>` : ''}</span><small>查看</small></button>`).join('');
  box.addEventListener('click', (e) => {
    const b = e.target.closest('[data-ada]'); if (!b) return;
    const go = ITEMS[+b.dataset.ada][2];
    if (go.lang && P.lang && P.lang() !== go.lang) { P.setLang(go.lang); return; }
    const tab = Object.keys(P.roots).find((k) => P.roots[k] === go.id);
    if (tab) P.nav.switchTab(tab, { state: go.state }); else { P.nav.switchTab('home'); P.nav.push(go.id, {}, go.state || 'normal'); }
    if (go.demo === 'seal' && P.seal) setTimeout(() => P.seal({ glyph: '探', title: '一只猫咖啡', sub: '自由探索 · 第 1 站' }), 900);
    else if (go.demo && P.island) setTimeout(() => P.island.demo(go.demo), 900);
  });
})(window.Proto);
