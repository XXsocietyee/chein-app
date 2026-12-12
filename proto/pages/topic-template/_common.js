/* topic-template lane: shared helpers + sample data for topic / template / publish / project pages.
   Loaded before the other files in this folder (build_manifest sorts "_common.js" first).
   Everything is namespaced: P.tt (helpers), P.data.tt (data), CSS classes start with .topic-template-. */
(function (P) {
  'use strict';
  const A = (n) => 'assets/topic-template/' + n;
  const tt = (P.tt = P.tt || {});

  /* Inject a lane stylesheet once. Each page file calls tt.css('<file-key>', `...css...`). */
  tt.css = function (key, text) {
    const id = 'topic-template-css-' + key;
    if (document.getElementById(id)) return;
    const s = document.createElement('style');
    s.id = id;
    s.textContent = text;
    document.head.appendChild(s);
  };
  tt.img = A;
  tt.cover = (n) => A('covers/' + n + '.jpg');

  /* Extra state names used by this lane (others come from data.js). */
  Object.assign(P.stateNames, {
    'missing-param': '缺少参数', form: '表单', step2: '第二步', step3: '第三步', preview: '预览',
    offline: P.stateNames.offline || '离线', 'sold-out': '售罄', host: '主办视角', saved: '已保存',
    published: '已上架', 'off-shelf': '已下架', 'not-merchant': '非商家', applied: '已报名',
  });

  /* Extra icons (framework lets lanes add more). */
  Object.assign(P.icons, {
    grip: '<path fill="currentColor" d="M8 6h2v2H8zm6 0h2v2h-2zM8 11h2v2H8zm6 0h2v2h-2zM8 16h2v2H8zm6 0h2v2h-2z"/>',
    up: '<path fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" d="m5 15 7-7 7 7"/>',
    eye: '<path fill="currentColor" d="M12 5c5 0 9 4.5 10 7-1 2.5-5 7-10 7S3 14.5 2 12c1-2.5 5-7 10-7m0 3.5a3.5 3.5 0 1 0 0 7 3.5 3.5 0 0 0 0-7"/>',
    copy: '<path fill="currentColor" d="M8 3h11a2 2 0 0 1 2 2v11h-2V5H8zM4 7h11a2 2 0 0 1 2 2v11a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2V9a2 2 0 0 1 2-2"/>',
    coin: '<circle cx="12" cy="12" r="9" fill="currentColor"/><path fill="#000" opacity=".55" d="M11 6.5h2v1.6c1.4.3 2.4 1.2 2.6 2.6h-2c-.2-.6-.8-1-1.6-1-1 0-1.6.4-1.6 1s.6.9 2 1.2c2.1.4 3.4 1.2 3.4 3 0 1.4-1 2.4-2.8 2.7v1.4h-2v-1.4c-1.6-.3-2.7-1.3-2.9-2.8h2c.2.7.9 1.1 1.9 1.1 1.1 0 1.8-.4 1.8-1.1s-.6-1-2.1-1.3c-2-.4-3.2-1.2-3.2-2.9 0-1.4 1-2.4 2.5-2.7z"/>',
    chart: '<path fill="currentColor" d="M4 20h17v1.5H2.5V3H4zm2-3 4-5 3.5 3L19 8l1.2 1-6.5 7.8-3.5-3-3 3.8z"/>',
    doc: '<path fill="currentColor" d="M6 2.5h8l5 5V20a1.5 1.5 0 0 1-1.5 1.5h-11A1.5 1.5 0 0 1 5 20V4a1.5 1.5 0 0 1 1-1.5M8 11v1.6h8V11zm0 4v1.6h6V15z"/>',
    store: '<path fill="currentColor" d="M4 4h16l1.5 5a3 3 0 0 1-5.2 2 3 3 0 0 1-4.3 0 3 3 0 0 1-4.3 0A3 3 0 0 1 2.5 9zm1 9.3a4.8 4.8 0 0 0 2.7-.3A4.8 4.8 0 0 0 12 13a4.8 4.8 0 0 0 4.3 0 4.8 4.8 0 0 0 2.7.3V21H5z"/>',
  });

  /* Shared lane styles (small; page files add their own blocks). */
  tt.css('common', `
    .topic-template-hero{position:relative;height:360px;margin-top:-56px;background:#0b0f1c center/cover no-repeat;overflow:hidden}
    .topic-template-hero::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.05) 30%,rgba(0,0,0,.85) 100%)}
    .topic-template-hero .cap{position:absolute;left:16px;right:16px;bottom:20px;z-index:1;text-align:center;display:flex;flex-direction:column;align-items:center;gap:8px}
    .topic-template-hero .cap b{font:800 28px var(--sysd);letter-spacing:.5px}
    .topic-template-pill{display:inline-flex;align-items:center;gap:4px;height:24px;padding:0 10px;border-radius:12px;border:1px solid rgba(255,255,255,.28);background:rgba(255,255,255,.08);font-size:12px;color:var(--ink2)}
    .topic-template-tabs{display:flex;justify-content:space-around;border-bottom:1px solid var(--line);margin:0 16px}
    .topic-template-tabs button{flex:1;background:none;border:0;color:var(--ink3);font:600 15px var(--sys);padding:12px 0;position:relative;cursor:pointer}
    .topic-template-tabs button.sel{color:var(--ink)}
    .topic-template-tabs button.sel::after{content:"";position:absolute;left:8%;right:8%;bottom:-1px;height:2px;border-radius:1px;background:var(--ink)}
    .topic-template-bar{position:sticky;bottom:0;z-index:20;display:flex;gap:10px;align-items:center;padding:12px 16px calc(12px + env(safe-area-inset-bottom));background:var(--glass-strong);backdrop-filter:blur(20px) saturate(1.6);-webkit-backdrop-filter:blur(20px) saturate(1.6);border-top:1px solid var(--line);margin-top:24px}
    .topic-template-bar .btn{flex:1}
    .topic-template-kv{display:grid;grid-template-columns:auto 1fr;gap:8px 14px;font-size:13px}
    .topic-template-kv span{color:var(--ink3)}
    .topic-template-insert{animation:topic-template-in .42s var(--spring)}
    @keyframes topic-template-in{from{opacity:0;transform:translateY(10px) scale(.97)}to{opacity:1;transform:none}}
    .topic-template-out{transition:opacity .22s,transform .22s;opacity:0;transform:translateX(-24px)}
    @media (prefers-reduced-motion: reduce){.topic-template-insert{animation:none}.topic-template-out{transition:none}}
  `);

  /* Small UI helpers shared by the lane. */
  tt.tabs = (items, sel, pane) => `<div class="topic-template-tabs" data-tt-tabs="${pane}">${items.map((t, i) => `<button class="${i === (sel || 0) ? 'sel' : ''}" data-p="${i}">${P.esc(t)}</button>`).join('')}</div>`;
  /* Underline tabs (mini-program style tab strip drawn as a native-feeling control) wired via event delegation. */
  document.addEventListener('click', (e) => {
    const b = e.target.closest('[data-tt-tabs] button');
    if (!b) return;
    const strip = b.parentElement; const pane = strip.dataset.ttTabs;
    strip.querySelectorAll('button').forEach((x) => x.classList.toggle('sel', x === b));
    const scope = strip.closest('.screen,.sheet') || document;
    scope.querySelectorAll(`[data-pane-for="${pane}"]`).forEach((d) => { d.hidden = d.dataset.p !== b.dataset.p; });
  });
  tt.bar = (html) => `<div class="topic-template-bar">${html}</div>`;
  tt.stepper = (val, min, max, key) => `<div class="stepper" data-tt-stepper="${key || ''}" data-min="${min}" data-max="${max}"><button data-tt-step="-1" aria-label="减少">−</button><span class="num">${val}</span><button data-tt-step="1" aria-label="增加">+</button></div>`;
  document.addEventListener('click', (e) => {
    const b = e.target.closest('[data-tt-step]');
    if (!b) return;
    const s = b.closest('[data-tt-stepper]');
    const n = s.querySelector('.num');
    const v = Math.max(+s.dataset.min, Math.min(+s.dataset.max, (+n.textContent || 0) + +b.dataset.ttStep));
    n.textContent = v;
    s.dispatchEvent(new CustomEvent('tt-change', { bubbles: true, detail: { key: s.dataset.ttStepper, value: v } }));
  });

  /* ---------------- sample data ---------------- */
  const D = (P.data.tt = {});
  D.topics = [
    { id: 't1', title: '老建筑年份线索', sub: '沿着城市年轮，找到建筑细节与街区故事', type: '城市定向', cover: tt.cover('topic-old-movie'), price: 39, hours: 4, nodes: 6, sold: 128, rating: 4.8, author: '城瘾官方', city: '上海' },
    { id: 't2', title: '街头寻味猎人', sub: '一条巷子一口味道', type: '自由探索', cover: tt.cover('topic-flavor-tour'), price: 39, hours: 4, nodes: 5, sold: 342, rating: 4.9, author: '寻味城市小队', city: '上海' },
    { id: 't3', title: '高温末日逃生', sub: '浦东四座室内方舟', type: '自由探索', cover: tt.cover('topic-heat-escape'), price: 59, hours: 6, nodes: 4, sold: 86, rating: 4.7, author: '城瘾官方', city: '上海' },
    { id: 't4', title: '苏州河胶片计划', sub: '沿苏州河寻找四个镜头', type: '自由探索', cover: tt.cover('topic-shanghai-slice'), price: 49, hours: 5, nodes: 4, sold: 64, rating: 4.6, author: '苏州河摄影社', city: '上海' },
    { id: 't5', title: '中年的一天', sub: '把一天过成一部短片', type: '城市剧情', cover: tt.cover('topic-midlife-day'), price: 39, hours: 3, nodes: 5, sold: 51, rating: 4.5, author: '城瘾官方', city: '上海' },
    { id: 't6', title: '异常坐标', sub: '城市里出现了不该存在的坐标', type: '城市定向', cover: tt.cover('topic-anomaly-coordinate'), price: 0, hours: 2, nodes: 3, sold: 210, rating: 4.4, author: '城瘾官方', city: '上海' },
  ];
  D.chapters = [
    { id: 'ch1', title: '第一章 · 门牌上的年份', story: '老城厢的门牌藏着建筑落成的年份。找到它们，拼出第一条线索。', nodes: [
      { id: 'n1', name: '思南公馆', addr: '复兴中路 505 号', game: '细节观察', mins: 30 },
      { id: 'n2', name: '周公馆', addr: '思南路 73 号', game: '秘密问答', mins: 25 } ] },
    { id: 'ch2', title: '第二章 · 消失的钟楼', story: '钟楼在 1937 年停摆。沿着钟声曾经传到的街道，找到它留下的痕迹。', nodes: [
      { id: 'n3', name: '上海音乐厅', addr: '延安东路 523 号', game: '音乐角落', mins: 30 },
      { id: 'n4', name: '大世界', addr: '西藏南路 1 号', game: '街头拼图', mins: 35 } ] },
    { id: 'ch3', title: '第三章 · 年轮的终点', story: '最后一组数字指向外滩。把所有年份相加，就是答案。', nodes: [
      { id: 'n5', name: '和平饭店', addr: '南京东路 20 号', game: '暗号接头', mins: 30 },
      { id: 'n6', name: '外滩信号塔', addr: '中山东二路 1 号', game: '拍照时刻', mins: 20 } ] },
  ];
  D.games = [
    { id: 'g1', title: '细节观察', sub: '在建筑上找到指定细节并拍照', cat: '城市探索', cover: tt.cover('game-detail-observation'), mins: 20, people: '1-4 人', diff: '简单', uses: 1280 },
    { id: 'g2', title: '秘密问答', sub: '回答与地点有关的问题解锁下一站', cat: '解谜', cover: tt.cover('game-secret-question'), mins: 15, people: '1-6 人', diff: '中等', uses: 960 },
    { id: 'g3', title: '暗号接头', sub: '向店员说出暗号，换取线索卡', cat: '互动', cover: tt.cover('game-secret-code'), mins: 10, people: '2-6 人', diff: '简单', uses: 742 },
    { id: 'g4', title: '街头拼图', sub: '收集碎片，拼出完整的街区地图', cat: '解谜', cover: tt.cover('game-street-puzzle'), mins: 30, people: '1-4 人', diff: '困难', uses: 503 },
    { id: 'g5', title: '拍照时刻', sub: '在指定机位复刻一张老照片', cat: '拍照', cover: tt.cover('game-photo-moment'), mins: 15, people: '1-8 人', diff: '简单', uses: 1650 },
    { id: 'g6', title: '盲品挑战', sub: '蒙眼品尝，猜出三种味道', cat: '美食', cover: tt.cover('game-blind-taste'), mins: 20, people: '2-6 人', diff: '中等', uses: 388 },
    { id: 'g7', title: '城市接力', sub: '小队分段接力完成路线', cat: '团队', cover: tt.cover('game-relay'), mins: 40, people: '4-12 人', diff: '中等', uses: 214 },
    { id: 'g8', title: '分支剧情', sub: '每个选择通往不同的结局', cat: '剧情', cover: tt.cover('game-branch-story'), mins: 35, people: '1-4 人', diff: '困难', uses: 177 },
  ];
  D.projects = [
    { id: 'pj1', kind: 'topic', title: '城市线索路线', status: '进行中', cover: A('route_city_cover.jpg'), signups: 3, views: 28, updated: '12月9日' },
    { id: 'pj2', kind: 'topic', title: '外滩夜行档案', status: '审核中', cover: tt.cover('topic-fe-night'), signups: 0, views: 4, updated: '12月10日' },
    { id: 'pj3', kind: 'topic', title: '咖啡地图（草稿）', status: '草稿', cover: tt.cover('topic-fe-coffee'), signups: 0, views: 0, updated: '12月11日' },
    { id: 'pj4', kind: 'topic', title: '旧书店漫游', status: '未通过', cover: tt.cover('topic-old-movie'), signups: 0, views: 2, updated: '12月6日', reason: '封面图包含第三方商标，请替换后重新提交' },
    { id: 'pj5', kind: 'activity', title: '外滩夜行 · 周五场', status: '报名中', cover: A('../fe-night.jpg'), signups: 12, views: 140, updated: '12月8日' },
    { id: 'pj6', kind: 'template', title: '门牌年份观察', status: '已上架', cover: tt.cover('game-detail-observation'), signups: 7, views: 96, updated: '12月1日' },
    { id: 'pj7', kind: 'template', title: '夜跑接力（草稿）', status: '草稿', cover: tt.cover('game-relay'), signups: 0, views: 0, updated: '12月11日' },
  ];
  D.findTopic = (id) => D.topics.find((t) => t.id === id) || D.topics[0];
  D.findGame = (id) => D.games.find((g) => g.id === id) || D.games[0];
  D.findProject = (id) => D.projects.find((p) => p.id === id) || D.projects[0];
})(window.Proto);
