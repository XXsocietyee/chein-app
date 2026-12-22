/* #/design-language-v2 — owner feedback 12-22 ("our pages look unattractive and uniform").
   The page is itself built in the language it describes: centred icon-tile header, r28 cards with grey footer text,
   hero demo cards, mixed controls, one warm accent at most per screen.
   Sections: diagnosis → fix · 11 page archetypes (when, header type, components, where) · component inventory (have vs new,
   new ones live) · 3 brand motif candidates × 3 places · palette v2 · 2 motion delights with spring values (live).
   States: normal · archetypes · components · motif · palette · motion (each scrolls to its section). */
(function (P) {
  'use strict';
  const V = P.v2; const at = V.at; const I = V.I; const esc = P.esc;
  const K = 'dl2-';

  const css = document.createElement('style');
  css.textContent = `
.${K}back{position:absolute;left:16px;top:56px;z-index:5}
.${K}hdr{padding-top:96px}
.${K}toc{display:flex;flex-wrap:wrap;justify-content:center;gap:8px;margin:0 24px 30px}
.${K}toc button{height:36px;padding:0 14px;border-radius:18px;border:0;background:var(--card);color:var(--ink);font:500 14px var(--sys)}
.${K}h2{margin:40px 32px 6px;font:800 28px/1.15 var(--sysd);letter-spacing:-.5px}
.${K}lead{margin:0 32px 18px;font:400 15px/1.5 var(--sys);color:var(--ink2)}
.${K}diag .v2-row{align-items:flex-start;padding-top:14px;padding-bottom:14px}
.${K}diag .no{flex:none;width:26px;height:26px;border-radius:50%;background:var(--card-hi);display:grid;place-items:center;font:700 13px var(--sysd);color:var(--ink);margin-top:1px}
.${K}diag .tx span{white-space:normal}
.${K}diag .tx i{font-style:normal;color:var(--ink)}
.${K}arch{display:flex;gap:16px;padding:16px}
.${K}arch .meta{flex:1;min-width:0}
.${K}arch h4{margin:0 0 2px;font:700 18px var(--sysd)}
.${K}arch .en{font:500 12px var(--sys);color:var(--ink3);letter-spacing:.3px}
.${K}arch dl{margin:10px 0 0;display:grid;grid-template-columns:36px 1fr;gap:6px 8px;font:400 13px/1.45 var(--sys)}
.${K}arch dt{color:var(--ink3)}.${K}arch dd{margin:0;color:var(--ink2)}
.${K}arch dd b{color:var(--ink);font-weight:600}
.${K}uses{display:flex;flex-wrap:wrap;gap:6px;padding:0 16px 16px}
.${K}uses button{height:30px;padding:0 12px;border-radius:15px;border:0;background:var(--card-hi);color:var(--ink);font:500 13px var(--sys)}
.${K}wf{flex:none;position:relative;width:96px;height:196px;border-radius:18px;background:#0C0B0F;overflow:hidden;box-shadow:inset 0 0 0 1px rgba(255,255,255,.12)}
.${K}wf i{position:absolute;display:block;border-radius:3px;background:rgba(255,255,255,.12)}
.${K}wf i.b{border-radius:9px;background:rgba(255,255,255,.08)}
.${K}wf i.h{border-radius:12px;background:linear-gradient(160deg,rgba(185,168,240,.45),rgba(127,167,232,.18))}
.${K}wf i.t{background:rgba(255,255,255,.22)}
.${K}wf i.T{background:rgba(255,255,255,.85)}
.${K}wf i.g{background:rgba(255,255,255,.3)}
.${K}wf i.p{border-radius:99px;background:#F4F1EC}
.${K}wf i.q{border-radius:99px;background:rgba(255,255,255,.14)}
.${K}wf i.c{border-radius:50%;background:rgba(255,255,255,.2)}
.${K}wf i.cl{border-radius:50%;background:#F4F1EC}
.${K}wf i.m{border-radius:5px;background:#C8372D}
.${K}wf i.a{border-radius:99px;background:#F2B36B}
.${K}wf i.o{border-radius:7px;background:radial-gradient(circle at 30% 25%,#cfc3ff,#6a55c8)}
.${K}wf i.map{border-radius:0;background:repeating-linear-gradient(35deg,rgba(255,255,255,.05) 0 1px,transparent 1px 12px),repeating-linear-gradient(-55deg,rgba(255,255,255,.05) 0 1px,transparent 1px 16px),#16141c}
.${K}wf i.img{border-radius:0;background:url(assets/fe-night.jpg) center/cover}
.${K}wf i.dim{border-radius:0;background:rgba(0,0,0,.5)}
.${K}wf i.sh{border-radius:14px 14px 0 0;background:#1d1a24}
.${K}wf i.ch{border-radius:0;background:linear-gradient(180deg,rgba(127,209,185,.35),rgba(127,209,185,0));clip-path:polygon(0 70%,12% 60%,24% 66%,38% 40%,52% 48%,66% 22%,80% 30%,100% 8%,100% 100%,0 100%)}
.${K}inv .v2-row em{font-size:13px}
.${K}tag{font:600 12px var(--sys);padding:3px 9px;border-radius:10px;background:var(--card-hi);color:var(--ink2);font-style:normal}
.${K}demo{padding:16px}
.${K}demo + .${K}demo{box-shadow:inset 0 .5px 0 rgba(255,255,255,.07)}
.${K}demo .lbl{display:flex;justify-content:space-between;align-items:baseline;margin-bottom:12px}
.${K}demo .lbl b{font:600 15px var(--sys)}.${K}demo .lbl span{font:400 12px var(--sys);color:var(--ink3)}
.${K}wheel{width:44px;height:44px;border-radius:50%;background:conic-gradient(#F2B36B,#E0705A,#B9A8F0,#7FA7E8,#7FD1B9,#F2B36B);box-shadow:inset 0 0 0 7px rgba(22,20,28,.9)}
.${K}aa{font:700 40px/1 var(--sysd);letter-spacing:-1px}
.${K}mot{display:grid;grid-template-columns:1fr 1fr 1fr;gap:8px;padding:14px}
.${K}mot .cell{background:rgba(0,0,0,.28);border-radius:20px;height:150px;position:relative;overflow:hidden;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:8px;padding:8px;text-align:center}
.${K}mot .cell>*{flex:none}
.${K}mot .cell small{font:400 11px var(--sys);color:var(--ink3)}
.${K}mot .cell b{font:700 13px/1.25 var(--sysd)}
.${K}mot .fs{width:100%;height:30px;border-radius:15px;background:rgba(255,255,255,.08);display:flex;align-items:center;gap:4px;padding:0 4px;font:400 11px var(--sys);color:var(--ink3)}
.${K}mot .pl{display:flex;gap:4px;align-items:center}.${K}mot .pl i{width:18px;height:18px;border-radius:50%;background:rgba(255,255,255,.14)}.${K}mot .pl u{width:46px;height:18px;border-radius:9px;background:#F4F1EC}
.${K}motif-hd{display:flex;gap:14px;align-items:center;padding:16px 16px 0}
.${K}motif-hd b{font:700 20px var(--sysd)}.${K}motif-hd span{display:block;font:400 13px var(--sys);color:var(--ink2);margin-top:2px}
.${K}motif-hd b .${K}rec{display:inline-block;margin-top:0;font:600 11px var(--sys);padding:3px 8px;border-radius:9px;background:#F2B36B;color:#1B130B;margin-left:8px;vertical-align:3px}
.${K}sw{display:grid;grid-template-columns:repeat(4,1fr);gap:10px;padding:16px}
.${K}sw div{display:flex;flex-direction:column;gap:6px}
.${K}sw i{height:58px;border-radius:16px;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14)}
.${K}sw b{font:600 12px var(--sys)}.${K}sw span{font:400 11px var(--mono);color:var(--ink3)}
.${K}atm{display:grid;grid-template-columns:1fr 1fr 1fr;gap:10px;padding:0 16px 16px}
.${K}atm div{height:150px;border-radius:20px;position:relative;overflow:hidden;display:flex;align-items:flex-end;padding:10px;font:600 13px var(--sys)}
.${K}bar{display:flex;height:34px;border-radius:12px;overflow:hidden;margin:0 16px 8px}
.${K}bar i{flex:1}
.${K}barlbl{display:flex;justify-content:space-between;margin:0 18px 16px;font:400 12px var(--sys);color:var(--ink3)}
.${K}stage{height:250px;margin:16px;border-radius:22px;background:rgba(0,0,0,.3);position:relative;overflow:hidden}
.${K}ptr-m{position:absolute;left:50%;top:-60px;margin-left:-26px}
.${K}ptr-l{position:absolute;left:14px;right:14px;top:14px}
.${K}ptr-l div{height:40px;border-radius:14px;background:rgba(255,255,255,.08);margin-bottom:8px;display:flex;align-items:center;gap:10px;padding:0 10px;font:500 13px var(--sys)}
.${K}ptr-l div i{width:24px;height:24px;border-radius:8px;background:#333 center/cover;flex:none}
.${K}dust{position:absolute;width:3px;height:3px;border-radius:50%;background:#F4F1EC;pointer-events:none}
.${K}ink{position:absolute;left:50%;top:50%;width:96px;height:96px;margin:-48px 0 0 -48px;border-radius:12px;display:grid;place-items:center;font:900 54px/1 var(--a1-serif,serif);color:#C8372D;box-shadow:inset 0 0 0 4px #C8372D;opacity:0}
.${K}st-m{position:absolute;left:50%;top:50%;margin:-120px 0 0 -40px}
.${K}spec{margin:0 16px;border-radius:20px;background:rgba(0,0,0,.25);padding:12px 14px;font:400 12px/1.6 var(--mono);color:var(--ink2);white-space:pre-wrap}
.${K}stbtns{display:flex;gap:10px;padding:0 16px 16px}
.${K}stbtns .v2-pill{flex:1;height:46px;font-size:15px}
.${K}shtop{display:flex;align-items:center;justify-content:space-between;padding:0 0 18px}
.${K}shtop b{font:700 17px var(--sys)}
`;
  document.head.appendChild(css);

  /* ---------------- archetypes ---------------- */
  const R = (k, x, y, w, h) => `<i class="${k}" style="left:${x}px;top:${y}px;width:${w}px;height:${h}px"></i>`;
  const WF = {
    hero: [['h', 6, 30, 84, 70], ['m', 40, 50, 16, 14], ['q', 10, 38, 24, 7], ['q', 62, 46, 24, 7], ['q', 58, 76, 26, 7], ['cl', 8, 10, 14, 14], ['b', 6, 108, 84, 30], ['t', 12, 142, 56, 3], ['b', 6, 152, 84, 24], ['t', 12, 180, 46, 3]],
    centred: [['c', 8, 10, 14, 14], ['b', 37, 30, 22, 22], ['T', 30, 58, 36, 5], ['t', 22, 67, 52, 3], ['b', 6, 80, 84, 82], ['t', 12, 92, 60, 3], ['t', 12, 108, 50, 3], ['t', 12, 124, 64, 3], ['t', 12, 140, 44, 3], ['q', 8, 172, 80, 14]],
    sheet: [['img', 0, 0, 96, 40], ['dim', 0, 0, 96, 40], ['sh', 0, 30, 96, 166], ['c', 6, 38, 14, 14], ['cl', 76, 38, 14, 14], ['T', 36, 43, 24, 4], ['b', 6, 60, 40, 34], ['b', 50, 60, 40, 34], ['b', 6, 100, 84, 16], ['q', 8, 124, 25, 9], ['q', 36, 124, 25, 9], ['p', 64, 124, 25, 9], ['q', 8, 136, 25, 9], ['q', 36, 136, 25, 9], ['q', 64, 136, 25, 9], ['t', 10, 152, 60, 3]],
    onboard: [['m', 34, 44, 28, 26], ['q', 14, 36, 14, 8], ['q', 68, 60, 14, 8], ['T', 14, 96, 64, 7], ['T', 14, 106, 40, 7], ['t', 14, 120, 60, 3], ['b', 14, 134, 68, 14], ['c', 10, 170, 16, 16], ['p', 30, 170, 56, 16]],
    map: [['map', 0, 0, 96, 196], ['q', 6, 10, 36, 12], ['c', 76, 10, 14, 14], ['c', 26, 40, 12, 12], ['c', 62, 56, 12, 12], ['m', 44, 72, 10, 9], ['c', 76, 92, 12, 12], ['sh', 0, 120, 96, 76], ['t', 40, 124, 16, 2], ['T', 10, 132, 40, 5], ['b', 10, 146, 30, 26], ['b', 44, 146, 30, 26]],
    editor: [['c', 6, 10, 14, 14], ['p', 64, 10, 26, 14], ['T', 10, 38, 70, 6], ['t', 10, 52, 76, 3], ['t', 10, 60, 64, 3], ['t', 10, 68, 70, 3], ['b', 10, 82, 36, 36], ['b', 50, 82, 36, 36], ['q', 6, 172, 84, 16]],
    feed: [['t', 10, 12, 40, 3], ['c', 78, 8, 10, 10], ['T', 10, 22, 70, 6], ['g', 10, 31, 50, 6], ['q', 6, 44, 84, 11], ['o', 8, 62, 18, 18], ['o', 29, 62, 18, 18], ['o', 50, 62, 18, 18], ['o', 71, 62, 18, 18], ['b', 6, 90, 84, 56], ['c', 12, 98, 5, 5], ['c', 12, 114, 5, 5], ['t', 22, 99, 40, 3], ['t', 22, 115, 48, 3], ['p', 12, 130, 56, 10], ['b', 6, 152, 84, 36]],
    data: [['c', 6, 10, 12, 12], ['g', 10, 30, 30, 3], ['T', 10, 36, 52, 11], ['T', 10, 54, 12, 3], ['t', 26, 54, 12, 3], ['t', 42, 54, 12, 3], ['ch', 6, 62, 84, 52], ['b', 6, 120, 84, 40], ['q', 6, 172, 40, 16], ['p', 50, 172, 40, 16]],
    collect: [['c', 6, 10, 12, 12], ['b', 10, 28, 76, 82], ['T', 18, 36, 20, 10], ['m', 18, 56, 12, 12], ['m', 34, 56, 12, 12], ['m', 50, 56, 12, 12], ['b', 66, 56, 12, 12], ['b', 18, 72, 12, 12], ['b', 34, 72, 12, 12], ['b', 50, 72, 12, 12], ['b', 66, 72, 12, 12], ['b', 10, 120, 76, 30], ['t', 16, 158, 50, 3]],
    chat: [['c', 40, 8, 16, 16], ['t', 34, 28, 28, 3], ['b', 8, 44, 50, 16], ['q', 38, 66, 50, 16], ['b', 8, 88, 60, 24], ['q', 46, 118, 42, 16], ['q', 6, 172, 70, 16], ['cl', 78, 172, 14, 16]],
    story: [['img', 0, 0, 96, 108], ['c', 6, 10, 12, 12], ['T', 10, 80, 60, 8], ['g', 10, 93, 40, 4], ['t', 10, 118, 76, 3], ['t', 10, 126, 70, 3], ['t', 10, 134, 60, 3], ['b', 6, 144, 84, 22], ['p', 10, 174, 76, 14]],
  };
  const ARCH = [
    { k: 'hero', n: '演示卡详情', en: 'HERO-DEMO DETAIL', when: '讲清一个功能、规则或设置。先让人看到它怎么动，再给说明。', hdr: '<b>演示卡即头部</b>；圆形返回钮浮在卡上，滚过后才出标题', comp: '演示卡 · r28 分组卡 · 卡下灰字 · 开关', uses: [['玩法规则', 'play-hub'], ['印章册', 'stamp-set'], ['隐私', 'settings']] },
    { k: 'centred', n: '居中图标列表', en: 'CENTRED-ICON LIST', when: '一串同类的“我的东西”。列表本身就是内容。', hdr: '<b>居中图标块 + 标题 + 一行副标题</b>，没有大标题栏', comp: '居中头部 · 分组行 · 底部浮动搜索', uses: [['通知', 'notifications'], ['我的收藏', 'my-likes'], ['票夹', 'ticket-wallet']] },
    { k: 'sheet', n: '浮钮弹层', en: 'SHEET + FLOATING ACTION', when: '在当前内容之上改几项设置或筛选，改完回到原处。', hdr: '<b>居中标题 + 左右圆形浮钮</b>（返回 / ✓）', comp: '2 宫格 · 步进行 · 3×2 胶囊网格 · 开关', uses: [['演示', '__sheet'], ['搜索筛选', 'search']] },
    { k: 'onboard', n: '标题式引导', en: 'HEADLINE ONBOARDING', when: '第一次、请求权限、一个功能的空白起点。', hdr: '<b>没有头部</b>：插画 + 以句号结尾的粗标题', comp: '形象插画 · 一行灰字 · 一个控件 · 黑胶囊 + 圆形返回', uses: [['引导', 'onboarding']] },
    { k: 'map', n: '全屏地图', en: 'FULL-BLEED MAP', when: '“地方”本身就是内容：漫游、找活动、导航。', hdr: '<b>浮动玻璃控件</b>，无栏', comp: '照片钉 · 印仔“我” · 吸附底部弹层 · 侧边圆钮', uses: [['首页 C', 'home2-c'], ['地图找活动', 'search-map'], ['漫游', '__tab:roam']] },
    { k: 'editor', n: '专注编辑', en: 'EDITOR / FOCUS', when: '创作：发帖、发布主题、写评价。一次一件事。', hdr: '<b>关闭 + 完成</b>，标题可省', comp: '大输入画布 · 底部工具条 · 唯一主按钮', uses: [['发帖', 'post-compose'], ['发布', '__tab:publish']] },
    { k: 'feed', n: '信息流 + 快捷', en: 'FEED + QUICK ACTIONS', when: '启动面：回答“现在做什么”。', hdr: '<b>位置行 + 灰白混排大标题</b>（带内嵌图标）', comp: '混排标题 · 搜索框 · 4 个 3D 快捷块 · 一张专注任务卡', uses: [['首页 B', 'home2-b']] },
    { k: 'data', n: '数据详情', en: 'DATA DETAIL', when: '有随时间变化的数字，且只有两个决定（报名 / 分享，买 / 卖）。', hdr: '<b>大数字 + 文字标签</b>', comp: '真实图表 · 文字标签 · 双按钮底栏', uses: [['俱乐部看板', 'club-live-board'], ['活动详情', 'activity-detail']] },
    { k: 'collect', n: '收藏陈列', en: 'COLLECTION OBJECT', when: '收集来的东西：印章、徽章、护照。', hdr: '<b>物件本身即头部</b>（印章册封面）', comp: '物件 · 网格 · 进度画进物件里', uses: [['印章册', 'stamp-set'], ['护照', 'roam-passport']] },
    { k: 'chat', n: '对话', en: 'CONVERSATION', when: '私信、群聊、频道。', hdr: '<b>紧凑头像 + 名称</b>，居中', comp: '气泡 · 输入条 · 圆形发送', uses: [['频道', '__tab:channel']] },
    { k: 'story', n: '叙事长页', en: 'STORY', when: '一个主题、一场活动的故事。', hdr: '<b>全幅图 + 叠印标题</b>，滚过后变细栏', comp: '全幅图 · 章节 · 吸底主按钮', uses: [['主题详情', 'topic-detail'], ['圣诞颂歌', 'xmas-intro']] },
  ];
  const useBtn = ([t, id]) => {
    if (id === '__sheet') return `<button data-sheet="dl2settings">${t}</button>`;
    if (id.indexOf('__tab:') === 0) return `<button data-tab="${id.slice(6)}">${t}</button>`;
    return `<button ${at({ push: id, params: id === 'topic-detail' ? { id: 't1' } : id === 'activity-detail' ? { id: 'a1' } : {} })}>${t}</button>`;
  };
  const archCard = (a) => V.card(`<div class="${K}arch"><div class="${K}wf" aria-hidden="true">${WF[a.k].map((r) => R(...r)).join('')}</div><div class="meta"><h4>${a.n}</h4><div class="en">${a.en}</div><dl><dt>何时</dt><dd>${a.when}</dd><dt>头部</dt><dd>${a.hdr}</dd><dt>组件</dt><dd>${a.comp}</dd></dl></div></div><div class="${K}uses">${a.uses.map(useBtn).join('')}</div>`);

  /* ---------------- inventory ---------------- */
  const HAVE = [
    ['导航栏 + 玻璃圆钮', 'proto.css .nav / .glass-btn', '保留 · 按原型分头部'],
    ['分段控件', 'ui.seg', '少用 · 改文字标签'],
    ['胶囊 chips', 'ui.chips', '少用 · 选择改 3×2 网格'],
    ['分组列表', 'ui.cell · ui.group', '改造 · r28，说明放卡下'],
    ['骨架 / 空 / 错 / 未登录', 'ui.skeleton · empty · error', '改造 · 空状态由形象出镜'],
    ['弹层 / 菜单 / 对话框 / 提示', 'sheet · asheet · dialog · toast', '保留'],
    ['悬浮 Tab 栏 + 继续游戏', 'index.html .tabbar', '保留'],
    ['朱印 + 印章册', 'P.a1.seal · passport', '保留 · 升为品牌物件'],
    ['票', '.ticket', '保留'],
    ['小程序内容与顺序', 'refs/*.jpg · inventory.json', '保留内容 · 重排优先级'],
    ['统计行 · 小徽标 · 小字标签', '各页自绘', '删减'],
  ];
  const tilesDemo = `<div class="v2-tiles2" style="margin:0"><div class="v2-tile" ${at({ toast: '字号：标准' })} role="button"><div class="${K}aa">Aa</div><div><b>字号</b><br><span>标准</span></div></div><div class="v2-tile" ${at({ toast: '主题色：夜游' })} role="button"><div class="${K}wheel"></div><div><b>主题色</b><br><span>夜游</span></div></div></div>`;
  const NEW = [
    ['演示卡', 'Hero demo card', `<div class="v2-hero" style="margin:0;height:150px"><span style="position:absolute;left:50%;top:22px;margin-left:-32px">${V.mascot('seal', 64, { look: 'l' })}</span><span class="v2-float" style="position:absolute;left:18px;top:24px;height:30px;padding:0 12px;border-radius:15px;background:rgba(30,26,40,.6);display:flex;align-items:center;font:500 13px var(--sys)">外滩夜行</span><span class="v2-float" style="position:absolute;right:18px;top:60px;height:30px;padding:0 12px;border-radius:15px;background:rgba(30,26,40,.6);display:flex;align-items:center;font:500 13px var(--sys);animation-delay:-2s">老西门</span><b style="position:absolute;left:18px;bottom:14px;font:800 20px var(--sysd)">今晚，去哪儿盖章。</b></div>`],
    ['2 宫格', '2-up tiles', tilesDemo],
    ['步进行', 'Stepper row', `<div style="background:var(--card-hi);border-radius:22px;margin:0 -4px">${V.stepper('地图文字大小', 100, '%', '只影响地图标注')}</div>`],
    ['3×2 胶囊网格', 'Chip grid', `<div style="background:var(--card-hi);border-radius:22px;margin:0 -4px">${V.chipgrid(['12 小时', '24 小时', '3 天', '1 周', '30 天', '永不'], 3)}</div>`],
    ['卡下灰字', 'Footer-text card', `<div class="v2-card" style="margin:0;background:var(--card-hi)">${V.row({ icon: 'loc', title: '精确位置', toggle: true })}</div><p class="v2-foot" style="margin:8px 16px 0">只在打卡和漫游时使用；关掉后改用“大致位置”。</p>`],
    ['底部浮动搜索', 'Floating bottom search', `<div style="position:relative;height:54px">${V.fsearch('搜主题、活动、地点', { push: 'search' }, 'seal').replace('class="v2-fsearch"', 'class="v2-fsearch" style="left:0;right:0;bottom:0"')}</div>`],
    ['圆形浮钮', 'Circular floating buttons', `<div style="display:flex;gap:12px;align-items:center">${V.fab('back', { toast: '返回' }, '返回')}${V.fab('check', { toast: '已完成' }, '完成', 'light')}${V.fab('map', { toast: '地图' }, '地图')}${V.fab('xmark', { toast: '关闭' }, '关闭', 'sm')}</div>`],
    ['3D 快捷块', 'Quick-action tiles', `<div class="v2-qa" style="margin:0"><button ${at({ toast: '扫码' })}>${V.orb('scan', 205)}扫码</button><button ${at({ toast: '地图' })}>${V.orb('map', 255)}地图</button><button ${at({ toast: '票夹' })}>${V.orb('ticket', 32)}票夹</button><button ${at({ toast: '玩法' })}>${V.orb('dice', 335)}玩法</button></div>`],
    ['专注任务卡', 'Focused task (From / To)', `<div class="v2-task" style="margin:0;background:var(--card-hi)"><div class="leg"><span class="d"></span><div class="tx"><small>从</small><b>你的位置</b></div></div><span class="rail" style="top:58px;height:26px"></span><div class="leg"><span class="d to"></span><div class="tx"><small>到</small><b>老西门 · 1.2 km</b></div></div></div>`],
    ['混排大标题', 'Mixed headline', `<div class="v2-headline" style="margin:0;font-size:26px"><span class="g">今晚</span><span class="ii">${I('moon', 16)}</span><span class="g">适合去</span>外滩<span class="g">。</span></div>`],
    ['文字标签 + 双按钮底栏', 'Text tabs + bottom bar', `<div data-v2tabs><div class="v2-ttabs" style="margin:0 0 12px"><button class="on" data-v2tab="1">日</button><button data-v2tab="2">周</button><button data-v2tab="3">月</button></div></div><div style="display:flex;gap:10px">${V.pill('分享', { sheet: 'share' }, 'ghost', 'style="flex:1;height:46px;font-size:15px"')}${V.pill('报名', { toast: '已报名' }, '', 'style="flex:1;height:46px;font-size:15px"')}</div>`],
  ];

  /* ---------------- motifs × places ---------------- */
  const motifPlaces = (m) => `<div class="${K}mot">
    <div class="cell">${V.mascot(m.key, 52, { look: 'u' })}<b>认识城瘾。</b><span class="pl"><i></i><u></u></span><small>引导</small></div>
    <div class="cell"><div class="fs">${V.mascot(m.key, 22, { look: 'r' })}搜地点</div><div class="fs">${V.mascot(m.key, 22, { look: 'l' })}找到 3 个</div><small>搜索框</small></div>
    <div class="cell">${m.key === 'pin' ? V.mascot('pin', 46, { look: 'l' }) : `<span style="position:relative;display:inline-block">${V.mascot(m.key, 46, { look: 'd' })}</span>`}<b style="font-weight:600;font-size:12px;color:var(--ink2)">${m.key === 'seal' ? '这里还没有印章' : m.key === 'lantern' ? '天黑了，出门吗' : '你在这儿'}</b><small>${m.key === 'pin' ? '地图上的“我”' : '空状态'}</small></div></div>`;

  /* ---------------- palette ---------------- */
  const SW = [['夜', '#0C0B0F', '#0C0B0F'], ['暮紫', '#221C33', '#221C33'], ['卡片', 'rgba(255,255,255,.055)', '白 5.5%'], ['卡片·高', 'rgba(255,255,255,.09)', '白 9%'],
    ['字', '#F4F1EC', '#F4F1EC'], ['次字', 'rgba(244,241,236,.62)', '62%'], ['灯笼 · 点缀', '#F2B36B', '#F2B36B'], ['印泥 · 仅印章', '#C8372D', '#C8372D']];

  /* ---------------- settings sheet demo (archetype 3) ---------------- */
  const settingsSheet = () => `<div class="v2 v2-sheet"><div class="${K}shtop">${V.fab('back', { close: '' }, '返回', 'sm')}<b>地图显示</b>${V.fab('check', { close: '', toast: '已保存' }, '完成', 'sm light')}</div>
    ${tilesDemo}<p class="v2-foot" style="margin:8px 16px 18px">字号和主题色只改地图，不改全局。</p>
    <div class="v2-card">${V.stepper('标注大小', 100, '%')}</div><p class="v2-foot" style="margin:8px 16px 18px">放大后，远处的据点会先隐藏。</p>
    <div class="v2-card"><div style="padding:14px 18px 0;font:600 16px var(--sys)">足迹保留</div>${V.chipgrid(['12 小时', '24 小时', '3 天', '1 周', '30 天', '永不'], 3)}</div><p class="v2-foot" style="margin:8px 16px 18px">过期的足迹会变回迷雾。</p>
    <div class="v2-card">${V.row({ icon: 'layers', title: '只看印章', toggle: false })}${V.row({ icon: 'moon', title: '夜间地图', toggle: true })}</div></div>`;

  P.page({
    id: 'design-language-v2', title: '设计语言 v2', area: '评审 · 设计 v2', route: null, nav: false, large: false,
    states: ['normal', 'archetypes', 'components', 'motif', 'palette', 'motion'],
    sheets: { dl2settings: settingsSheet },
    render: () => {
      const toc = [['原型', 'archetypes'], ['组件', 'components'], ['形象', 'motif'], ['色板', 'palette'], ['动效', 'motion'], ['首页 ×3', 'homes']];
      const diag = [
        ['模板先行', '每页都是 导航 + 标题 + 数字行 + 分段 + 列表。', '先选<i>页面原型</i>，再选组件；11 种原型，头部各不相同。'],
        ['没有想法', '只摆数据：数字、行、标签。', '每页一张<i>演示卡</i>：让人看到它本身——地图、印章、路线。'],
        ['没有性格', '没有形象，没有母题。', '一个反复出现的<i>形象</i>：引导、搜索、空状态、地图。'],
        ['太吵', '徽标、标签、描边、小字，一样重。', '一卡一事，<i>说明写在卡下</i>，留白翻倍，删掉徽标。'],
        ['颜色太平', '一层暗棕红，强调色到处都是。', '<i>暮紫氛围</i> + 深度；灯笼色一屏最多一次；红只留给印章。'],
        ['游戏占首页', '三款游戏放在正中。', '收进<i>一个入口</i>（玩法），首页回到“今晚去哪儿”。'],
      ];
      const head = `${V.fab('back', { back: '' }, '返回', `sm ${K}back`)}<div class="v2-ctitle ${K}hdr"><span class="tile">${V.mascot('seal', 48, { look: 'c' })}</span><b>设计语言 v2</b><span>从模板到想法：每页一个想法，每类页一种头部。</span></div>
        <div class="${K}toc">${toc.map(([t, s]) => `<button data-dl2go="${s}">${t}</button>`).join('')}</div>`;
      const sDiag = V.card(diag.map(([a, b, c], i) => `<div class="v2-row"><span class="no">${i + 1}</span><div class="tx"><b>${a}</b><span>${b}</span><span style="color:var(--ink2);margin-top:4px">→ ${c}</span></div></div>`).join(''), { cls: K + 'diag', foot: '来自主人 12-22 的反馈，以及 Lens、物流 App、加密货币详情、3D 引导这几张参考。' });
      const sArch = `<h2 class="${K}h2" id="dl2-archetypes">页面原型</h2><p class="${K}lead">先决定这页是哪一种，再动手。头部跟着原型变（像 Revolut：首页、详情、设置、列表的头部各不相同）。</p>${ARCH.map(archCard).join('<div style="height:12px"></div>')}<p class="v2-foot">小图是骨架示意；点下面的胶囊打开现有页面对照。</p>`;
      const sInv = `<h2 class="${K}h2" id="dl2-components">组件清单</h2><p class="${K}lead">上面是已有的，下面是新增的——新增的都能点。</p>
        <div class="v2-sec" style="margin-top:6px"><h3>已有</h3></div>${V.card(HAVE.map(([a, b, c]) => `<div class="v2-row"><div class="tx"><b>${a}</b><span>${b}</span></div><em class="${K}tag">${c}</em></div>`).join(''), { cls: K + 'inv', foot: 'Proto.ui 和小程序参考图（proto/refs）里的内容都保留，只改分量和摆法。' })}
        <div class="v2-sec"><h3>新增</h3><button data-sheet="dl2settings">弹层演示 ${I('chev', 13)}</button></div>${V.card(NEW.map(([a, b, h]) => `<div class="${K}demo"><div class="lbl"><b>${a}</b><span>${b}</span></div>${h}</div>`).join(''), { foot: '实现都在 pages/review/00-kit.js（P.v2），类名前缀 v2-。' })}`;
      const sMotif = `<h2 class="${K}h2" id="dl2-motif">品牌形象</h2><p class="${K}lead">三个候选，各放进三个地方看。共同点：两只卡通眼睛，会看向你要去的方向。</p>${V.MOTIFS.map((m) => V.card(`<div class="${K}motif-hd">${V.mascot(m.key, 64, { look: 'r' })}<div><b>${m.name}${m.rec ? `<span class="${K}rec">推荐</span>` : ''}</b><span>${m.en}</span><span>${m.line}</span></div></div>${motifPlaces(m)}`, { foot: m.why })).join('')}`;
      const sPal = `<h2 class="${K}h2" id="dl2-palette">色板 · 夜游</h2><p class="${K}lead">保留小程序玩家端的深色身份，加上氛围：顶部一层暮紫天光，低处一点灯笼暖光，卡片用半透明叠出深度。</p>
        ${V.card(`<div class="${K}sw">${SW.map(([n, c, v]) => `<div><i style="background:${c}"></i><b>${n}</b><span>${v}</span></div>`).join('')}</div>`, { foot: '灯笼色一屏最多出现一次（一个主按钮或一个时间）。红色只在印章和形象里。其余颜色全部来自内容：照片、地图、游戏封面。' })}
        ${V.card(`<div style="padding:16px 16px 10px;font:600 15px var(--sys)">三种氛围</div><div class="${K}atm"><div class="v2-atmo" style="position:relative;height:150px">夜游</div><div class="v2-atmo warm" style="position:relative;height:150px">暖夜</div><div style="background:radial-gradient(90% 60% at 50% 0%,rgba(127,209,185,.25),rgba(127,209,185,0) 70%),linear-gradient(#141A1C,#0C0B0F)">雾</div></div>`, { foot: '夜游用于首页和发现；暖夜用于夜间活动和票务；雾用于迷雾漫游。' })}
        ${V.card(`<div style="padding:16px 16px 10px;font:600 15px var(--sys)">之前 → 之后</div><div class="${K}bar"><i style="background:#15110D"></i><i style="background:#231D17"></i><i style="background:#2E261F"></i><i style="background:#FF6F61"></i><i style="background:#B8281F"></i><i style="background:#FF6F61"></i></div><div class="${K}barlbl"><span>暗棕 + 红，强调色到处是</span></div><div class="${K}bar"><i style="background:#221C33"></i><i style="background:#17141F"></i><i style="background:#0C0B0F"></i><i style="background:#1C1A22"></i><i style="background:#0C0B0F"></i><i style="flex:.3;background:#F2B36B"></i></div><div class="${K}barlbl"><span>暮紫 → 夜，暖色只占一点</span></div>`)}`;
      const sMot = `<h2 class="${K}h2" id="dl2-motion">动效</h2><p class="${K}lead">两个只属于城瘾的小惊喜。数值用 SwiftUI 的 spring(response:dampingFraction:)。</p>
        ${V.card(`<div style="padding:16px 16px 0"><b style="font:700 18px var(--sysd)">拉一下，盖个章</b><div style="font:400 13px var(--sys);color:var(--ink2);margin-top:2px">下拉刷新：印仔从上面落下来盖一下，旧列表碎成墨点散开，新内容从墨点里聚回来。</div></div>
          <div class="${K}stage" data-dl2="ptr"><span class="${K}ptr-m">${V.mascot('seal', 52, { look: 'd' })}</span><div class="${K}ptr-l">${['外滩夜行 · 今晚', '苏州河胶片计划', '老西门 · 下一枚', '寻宝猎人 · 豫园'].map((t, i) => `<div><i style="background-image:url(${['assets/fe-night.jpg', 'assets/shanghai-slice.jpg', 'assets/heat-escape.jpg', 'assets/treasure-hunter.jpg'][i]})"></i>${t}</div>`).join('')}</div></div>
          <div class="${K}stbtns">${V.pill('演示下拉刷新', {}, 'ghost', 'data-dl2="ptr-go"')}</div>
          <div class="${K}spec">跟手   interactiveSpring(response: 0.18, dampingFraction: 0.86)，过 72pt 后阻尼 0.5
过阈值 印仔下压 spring(response: 0.28, dampingFraction: 0.55) + .rigid 触感
碎墨   36 粒，每粒 420ms easeOut，错开 12ms，向上 40–90pt
回弹   列表 spring(response: 0.45, dampingFraction: 0.82)，新行错开 40ms</div><div style="height:16px"></div>`, { foot: '减弱动态效果时：只淡入淡出，不碎墨。' })}
        ${V.card(`<div style="padding:16px 16px 0"><b style="font:700 18px var(--sysd)">盖章</b><div style="font:400 13px var(--sys);color:var(--ink2);margin-top:2px">到店打卡成功：印仔抬起、停一拍、重重落下，印泥晕开，留下一枚略歪的朱印。</div></div>
          <div class="${K}stage" data-dl2="stamp"><span class="${K}ink">门</span><span class="${K}st-m">${V.mascot('seal', 80, { look: 'd' })}</span></div>
          <div class="${K}stbtns">${V.pill('演示盖章', {}, 'ghost', 'data-dl2="stamp-go"')}</div>
          <div class="${K}spec">抬起   spring(response: 0.30, dampingFraction: 0.70)  y −22pt, scale 1.08
停一拍 120ms
落下   spring(response: 0.22, dampingFraction: 0.50)  落地压扁 scaleY 0.82
晕开   260ms easeOut  scale 1.3→1, blur 6→0, 旋转 −6°…6° 随机
触感   落地 .heavy，晕开结束 .soft</div><div style="height:16px"></div>`, { foot: '同一个动作也用在印章册收集页和首页 B 的“出发 → 到达”。' })}`;
      const sHomes = `<h2 class="${K}h2" id="dl2-homes">首页 · 三个方向</h2><p class="${K}lead">首页是小程序已有的页面，所以采用的是优化版（结构和顺序不变）。下面 A / B / C 三个方向只作探索参考；设计语言 v2 用在小程序里没有的新页面上。</p>${V.card([
        V.row({ icon: 'check', title: '优化版 · 采用', sub: '小程序首页原结构 + v2 细节，三款游戏收进一个「玩法」行', on: { push: 'home2-opt' } }),
        V.row({ icon: 'spark', title: 'A · Lens 式（仅探索）', sub: '演示卡 + 卡下灰字 + 底部浮动搜索', on: { push: 'home2-a' } }),
        V.row({ icon: 'bolt', title: 'B · 物流式（仅探索）', sub: '混排大标题 + 4 个快捷块 + 一张任务卡', on: { push: 'home2-b' } }),
        V.row({ icon: 'map', title: 'C · 地图优先（仅探索）', sub: '全屏城市地图 + 吸附底部弹层', on: { push: 'home2-c' } }),
      ].join(''), { foot: '游戏入口：A 在「更多」里的一个 2 宫格；B 是第 4 个快捷块；C 在底部弹层最后一行。' })}<div style="height:60px"></div>`;
      return `<div class="v2 v2-screen"><div class="v2-atmo"></div><div class="v2-sbar"></div><div class="v2-in">${head}${sDiag}${sArch}${sInv}${sMotif}${sPal}${sMot}${sHomes}</div></div>`;
    },
    bind: (root, ctx) => {
      const go = (s) => { const el = root.querySelector('#dl2-' + s); if (el) root.scrollTo({ top: el.offsetTop - 70, behavior: 'smooth' }); };
      root.querySelectorAll('[data-dl2go]').forEach((b) => b.addEventListener('click', () => go(b.dataset.dl2go)));
      if (ctx.state !== 'normal') setTimeout(() => { const el = root.querySelector('#dl2-' + ctx.state); if (el) root.scrollTop = el.offsetTop - 70; }, 30);
      /* pull-to-refresh → ink dust */
      const ptr = root.querySelector('[data-dl2="ptr"]');
      const ptrGo = root.querySelector('[data-dl2="ptr-go"]');
      if (ptr && ptrGo) ptrGo.addEventListener('click', () => {
        const m = ptr.querySelector(`.${K}ptr-m`); const list = ptr.querySelector(`.${K}ptr-l`);
        P.spring({ from: 0, to: 84, response: 0.18 * 3, damping: 0.86, onUpdate: (y) => { list.style.transform = `translateY(${y}px)`; m.style.transform = `translateY(${y * 1.05}px)`; },
          onDone: () => {
            P.spring({ from: 1, to: 0.82, response: 0.28, damping: 0.55, onUpdate: (s) => { m.style.transform = `translateY(88px) scale(${2 - s}, ${s})`; } });
            const rows = list.querySelectorAll('div'); const pr = ptr.getBoundingClientRect();
            rows.forEach((r, ri) => { const rr = r.getBoundingClientRect(); for (let i = 0; i < 9; i++) { const d = document.createElement('i'); d.className = `${K}dust`; d.style.left = (rr.left - pr.left + 10 + Math.random() * (rr.width - 20)) + 'px'; d.style.top = (rr.top - pr.top + Math.random() * rr.height) + 'px'; d.style.background = i % 4 ? '#F4F1EC' : '#C8372D'; ptr.appendChild(d); d.animate([{ transform: 'translate(0,0)', opacity: 1 }, { transform: `translate(${(Math.random() - 0.5) * 50}px,${-40 - Math.random() * 50}px)`, opacity: 0 }], { duration: 420, delay: (ri * 9 + i) * 12, easing: 'cubic-bezier(.2,.8,.2,1)', fill: 'forwards' }).onfinish = () => d.remove(); } r.style.opacity = 0; });
            setTimeout(() => {
              P.spring({ from: 84, to: 0, response: 0.45, damping: 0.82, onUpdate: (y) => { list.style.transform = `translateY(${y}px)`; m.style.transform = `translateY(${y * 1.05}px)`; } });
              rows.forEach((r, i) => { r.animate([{ opacity: 0, transform: 'translateY(10px) scale(.97)' }, { opacity: 1, transform: 'none' }], { duration: 380, delay: 80 + i * 40, easing: 'cubic-bezier(.2,.8,.2,1)', fill: 'forwards' }).onfinish = () => { r.style.opacity = 1; }; });
            }, 520);
          } });
      });
      /* stamp press */
      const st = root.querySelector('[data-dl2="stamp"]'); const stGo = root.querySelector('[data-dl2="stamp-go"]');
      if (st && stGo) stGo.addEventListener('click', () => {
        const m = st.querySelector(`.${K}st-m`); const ink = st.querySelector(`.${K}ink`);
        ink.style.opacity = 0; const rot = Math.round(Math.random() * 12 - 6);
        P.spring({ from: 0, to: 1, response: 0.30, damping: 0.70, onUpdate: (p) => { m.style.transform = `translateY(${-22 * p}px) scale(${1 + 0.08 * p})`; },
          onDone: () => setTimeout(() => {
            P.spring({ from: -22, to: 52, response: 0.22, damping: 0.50, onUpdate: (y) => { const sq = y > 44 ? 0.82 + (52 - y) / 8 * 0.18 : 1; m.style.transform = `translateY(${y}px) scale(${1 + (1 - sq) * 0.6}, ${sq})`; },
              onDone: () => {
                ink.animate([{ opacity: 0, transform: `scale(1.3) rotate(${rot}deg)`, filter: 'blur(6px)' }, { opacity: 1, transform: `scale(1) rotate(${rot}deg)`, filter: 'blur(0)' }], { duration: 260, easing: 'cubic-bezier(.2,.8,.2,1)', fill: 'forwards' });
                P.spring({ from: 52, to: -60, response: 0.45, damping: 0.86, onUpdate: (y) => { m.style.transform = `translateY(${y}px)`; m.style.opacity = String(Math.max(0, Math.min(1, (y + 60) / 60))); },
                  onDone: () => setTimeout(() => { m.style.opacity = 1; P.spring({ from: -60, to: 0, response: 0.4, damping: 0.8, onUpdate: (y) => { m.style.transform = `translateY(${y}px)`; } }); }, 900) });
              } });
          }, 120) });
      });
    },
  });
})(window.Proto);
