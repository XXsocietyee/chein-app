/* studio2 · shared kit for the theme-studio (主题工作室) author journey: write → place → test → publish.
   One kit for the five screens (works / editor / place / test / publish) and the review storyboard.
   Owner 12-21: the H1–H10 studio pages were rejected (spec forms, red, one template everywhere). This kit starts
   again from the approved prototype: player-side warm dark (direction A paper/ink), warm accent only on small marks,
   white-ish prominent button, Close/Cancel leading, 16 pt margins, no UI sounds.

   Reused (not redrawn): Proto.ui (cell/group/attrs/empty), glass-btn, .btn.primary, .lt large title, mini-program
   fabu-* icons + 我的项目 card + 发布主题 rows, roam map (P.rj.map), play look + play kits (P.gp.lookClass, P.gp.kits.type).
   New here (the only new components): doc header bar, chapter heading, place chip, puzzle block (with answer + hints),
   media blocks (photo, audio), slash insert menu, keyboard accessory + format bar, in-screen sheet frame, centre pin. */
(function (P) {
  'use strict';
  const I = P.icon;
  const esc = P.esc;
  const ui = P.ui;
  const S2 = (P.s2 = P.s2 || {});

  Object.assign(P.stateNames, { check: '下一步 · 发布前检查', map: '地图', writing: '写作中', insert: '插入菜单', 'format': '格式栏', 'publish-sheet': '发布弹层', submitted: '已提交', searching: '搜索地点', gate: '到达前', puzzle: '谜题' });

  /* parents: 我的 → 我的作品 → 编辑器 → (地点 · 试玩 · 发布); the storyboard is review-only */
  Object.assign(P.parents, { 'studio2-works': 'me', 'studio2-publish': 'studio2-works', 'studio2-editor': 'studio2-publish', 'studio2-place': 'studio2-editor', 'studio2-test': 'studio2-editor', 'studio2-storyboard': '' });

  /* ---------------- sample work (original fiction; answers are never shown in the clear) ---------------- */
  S2.work = {
    title: '梧桐邮差',
    chapters: [
      { no: 1, title: '寄出', place: { id: 'p3', name: '老门柱', addr: '黄浦区四川中路 220 号', r: 50 },
        paras: ['一九九七年的冬天，邮差老周在这根门柱下停过自行车。他说，有一封信寄了二十年，还没有送到。', '你手里这张明信片，是他留下的最后一件东西。背面只写了一行字：去巷口，问豆浆铺的老板娘。'] },
      { no: 2, title: '巷口', place: { id: 'p4', name: '巷口豆浆', addr: '黄浦区福州路 88 号', r: 50 },
        paras: ['老板娘把围裙擦了擦，说老周每天早上都来，只点一碗咸的。'],
        puzzle: { kind: '文字作答', q: '豆浆铺门口那只旧邮筒，侧面漆着一个字。是哪个字？', answers: 2, hints: ['别看正面，绕到靠墙那一侧。', '它和邮筒的颜色有关。'], pass: '对。老板娘说，老周每次寄信前，都会在这只邮筒边站一会儿。' },
        photo: { src: 'assets/flavor-tour.jpg', cap: '早上七点的巷口' } },
      { no: 3, title: '回信', place: null, paras: ['（还没写）'] },
    ],
  };

  /* journey frames — shared by the storyboard and the PR table */
  /* journey frames — shared by the storyboard and the PR table.
     origin: 'xcx' = the page exists in the mini-program → optimised from its current state (owner rule 12-22: same name,
     structure, sections and order); 'new' = no mini-program page → reference-first (excellent reference → components → our style). */
  S2.SCREENS = [
    { id: 'studio2-works', step: '0', verb: '我的项目', state: 'normal', shot: 'studio2-works', origin: 'xcx',
      ref: '小程序 我的项目（B43 / B44）原样保留：大标题、主题 / 活动 / 模板 三个标签、卡片（左缩略图 · 标题 · 右上状态 · 底部 “3 报名 · 28 浏览”）',
      reuse: ['.lt 大标题', 'ui.seg 主题/活动/模板', '我的项目 卡片结构', '小程序空状态插画'], fresh: ['主题按 最近 / 已上架 分组', '状态圆点', '底部搜索 + 新建 栏'],
      header: '大标题（与小程序相同）', why: '小程序已有的页面只做优化：名字、标签、卡片结构和顺序都不变，只加分组、更好的封面、底部搜索和空状态。' },
    { id: 'studio2-publish', step: '1', verb: '发布主题', state: 'normal', shot: 'studio2-publish', origin: 'xcx',
      ref: '小程序 发布主题（publish-fabu__new / B48）逐行保留：大标题 + 已存本机 · 主题详情 · 模式 / 票务 两格 · 角色 · 章节 · 底栏 列表/地图 + 保存草稿 + 下一步',
      reuse: ['未命名主题 标题', '已存本机 胶囊', '主题详情 行', '模式 / 票务 两格', '角色 开关', '章节 空状态', '列表/地图 底栏'], fresh: ['章节行（点开进入故事编辑器）', '玩家端暗色', '下一步 里的发布前检查'],
      header: '与小程序相同：前置返回 + 大标题', why: '这是小程序已有的页面：结构、名称、顺序不变，只换成暗色、理清层级，并让每一章直接打开新的故事编辑器。' },
    { id: 'studio2-editor', step: '2', verb: '写', state: 'writing', shot: 'studio2-editor-writing', origin: 'new',
      ref: 'Craft / Notion（一份流动文档，块菜单在键盘上方）· Bear（纯文字优先）· Substack（Cancel 在前、已保存胶囊、主按钮在后）· Squarespace（键盘上方的 B/I/H/引用 工具栏）',
      reuse: ['小程序 章节/插入词汇（段落·图片·音频·玩法·分割线）', 'fabu-* 图标', '草稿 · 已存本机 文案', 'glass-btn', '.btn.primary'], fresh: ['文档页头条', '章节标题块', '地点胶囊', '谜题块（答案 + 提示）', '照片/音频块', '键盘工具栏 + 格式栏', '“/” 插入菜单'],
      header: '只有工具条，没有标题', why: '写作要专注：标题就是文档第一行，页头只留 关闭 · 保存状态 · 试玩 · 完成。' },
    { id: 'studio2-editor', step: '2b', verb: '插入', state: 'insert', shot: 'studio2-editor-insert', origin: 'new',
      ref: 'Notion 块菜单（键盘上方网格）· Substack 插入弹层（图片/视频/按钮/分割线）',
      reuse: ['小程序 STORY_ADD 六类', 'fabu-* 图标'], fresh: ['“/” 插入菜单（替换键盘位置的半屏弹层）'],
      header: '弹层：抓手 + 前置关闭', why: '插入是一次性的选择，用弹层盖住键盘，选完回到同一行继续写。' },
    { id: 'studio2-place', step: '3', verb: '放', state: 'normal', shot: 'studio2-place', origin: 'new',
      ref: 'Wolt / Lyft / Grab 选点（全屏地图、中心大头针、顶部搜索、底部短卡片 一个标题 + 一个主按钮）· 漫游地图外观',
      reuse: ['P.rj.map 漫游地图（不用自建瓦片）', 'glass-btn', '.btn.primary', '搜索框'], fresh: ['中心大头针 + 到达范围圈', '选点底卡'],
      header: '全屏地图 + 浮动按钮', why: '地图就是内容，不能被导航栏切掉；关闭和搜索浮在地图上。' },
    { id: 'studio2-test', step: '4', verb: '试', state: 'normal', shot: 'studio2-test', origin: 'new',
      ref: '真实游玩页（play-session 外观 + 玩法卡 文字作答 F42）+ 一个很小的预览浮层',
      reuse: ['P.gp.lookClass 游玩外观', 'P.gp.kits.type 文字作答卡', '玩法提示/提交逻辑'], fresh: ['预览浮层（不计分 · 跳章 · 模拟到达 · 回到编辑）'],
      header: '游玩页自己的界面', why: '试玩必须和玩家看到的一模一样，所以不另画页面，只加一层很小的预览控制。' },
    { id: 'studio2-publish', step: '5', verb: '下一步', state: 'check', shot: 'studio2-publish-check', origin: 'xcx',
      ref: '小程序 下一步（B49 / B50）之前加一层发布前检查 · Substack 发布前确认',
      reuse: ['发布主题 底栏 下一步', '.btn.primary', '审核中 文案'], fresh: ['发布前检查（跳回对应的行或章节）'],
      header: '弹层：抓手 + 前置关闭', why: '检查只是 下一步 里的增强，不改变小程序的步骤；没填完的项直接跳过去补。' },
  ];

  /* ---------------- styles ---------------- */
  const css = `
  .s2{--p:#15110D;--c:#231D17;--r:#2E261F;--k:#3D342B;--i:#F2EBDF;--i2:#B3A797;--i3:#958979;--a:#FF6F61;--am:#E9895F;--j:#5FC2A4;--g:#D9B54A;--ln:rgba(242,235,223,.12);color:var(--i);font-family:var(--sys)}
  .screen.s2-scr{background:#15110D}
  .s2 .btn.primary{background:#F2EBDF;color:#15110D}
  .s2 .glass-btn{background:rgba(46,38,31,.62);border-color:rgba(242,235,223,.14);color:#F2EBDF}

  /* — works (library) — */
  .s2-works{padding:0 16px 120px}
  .s2-sec{margin:22px 4px 8px;font:600 13px var(--sys);color:var(--i3);letter-spacing:.02em}
  .s2-sec:first-child{margin-top:6px}
  .s2-cards{display:flex;flex-direction:column;gap:10px}
  /* 我的项目 card — the mini-program anatomy (B43): thumbnail left · title · status top-right · hairline · '3 报名 · 28 浏览' footer */
  .s2-tabs{margin:0 16px 4px}
  #stack .screen.s2-scr .s2-tabs .seg.cyt.cyt-wide{margin:0!important;height:44px!important;background:none!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important;border-radius:0!important;box-shadow:inset 0 -.5px 0 var(--ln)!important}
  .s2-card{display:block;padding:14px 14px 0;border-radius:20px;background:var(--c);cursor:pointer;transition:transform .18s var(--spring)}
  .s2-card:active{transform:scale(.98)}
  .s2-card .mn{display:flex;gap:14px;align-items:flex-start;padding-bottom:14px}
  .s2-card img{width:84px;height:84px;border-radius:14px;object-fit:cover;flex:none;background:var(--r)}
  .s2-card .tx{flex:1;min-width:0;display:flex;flex-direction:column;min-height:84px}
  .s2-card .hd{display:flex;align-items:center;gap:6px;min-height:20px}
  .s2-card .hd .when{flex:1;min-width:0;font-size:12px;color:var(--i3);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
  .s2-card b{display:block;margin-top:6px;font:600 17px/1.35 var(--sysd);display:-webkit-box;-webkit-box-orient:vertical;-webkit-line-clamp:2;overflow:hidden}
  .s2-card p{margin:4px 0 0;font-size:13px;line-height:1.45;color:var(--i2);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
  .s2-card .ft{display:flex;align-items:center;gap:8px;height:40px;border-top:.5px solid var(--ln);font-size:13px;color:var(--i2);font-variant-numeric:tabular-nums}
  .s2-card .ft span{margin-left:auto;color:var(--i3);display:inline-flex;align-items:center;gap:2px}
  .s2-st{flex:none;font:600 12px var(--sys);color:var(--i2)}.s2-st.ok{color:var(--j)}.s2-st.warn{color:var(--g)}.s2-st.dim{color:var(--i3)}
  .s2-st.ok::before,.s2-st.warn::before{content:"";display:inline-block;width:6px;height:6px;border-radius:50%;background:currentColor;margin-right:5px;vertical-align:1px}
  .s2-works{min-height:620px}
  .s2-bottom{position:sticky;bottom:30px;margin:0 16px;display:flex;gap:10px;z-index:30}
  .s2-search{flex:1;height:48px;border-radius:24px;display:flex;align-items:center;gap:8px;padding:0 16px;background:rgba(46,38,31,.72);backdrop-filter:blur(24px) saturate(160%);-webkit-backdrop-filter:blur(24px) saturate(160%);border:.5px solid rgba(242,235,223,.14);color:var(--i3);font-size:15px;cursor:text}
  .s2-compose{width:48px;height:48px;border-radius:24px;border:0;background:#F2EBDF;color:#15110D;display:grid;place-items:center;cursor:pointer;flex:none;transition:transform .18s var(--spring)}
  .s2-compose:active{transform:scale(.94)}
  .s2-empty{display:flex;flex-direction:column;align-items:center;text-align:center;padding:40px 24px 0}
  .s2-empty .art{position:relative;width:220px;height:212px}
  .s2-empty .art img{position:absolute;object-fit:contain}
  .s2-empty .art .bg{inset:0;width:100%;height:100%}.s2-empty .art .fg{left:21%;top:14%;width:58%;height:72%}
  .s2-empty b{margin-top:14px;font:600 20px var(--sysd)}
  .s2-empty p{margin:8px 0 0;font-size:15px;line-height:1.5;color:var(--i2);max-width:270px}

  /* — editor — */
  .s2-ed{position:absolute;inset:0;display:flex;flex-direction:column;background:var(--p)}
  .s2-bar{flex:none;display:flex;align-items:center;gap:8px;padding:56px 16px 8px}
  .s2-saved{display:inline-flex;align-items:center;gap:6px;height:28px;padding:0 12px;border-radius:14px;background:rgba(242,235,223,.08);font-size:12px;color:var(--i2);margin:0 auto}
  .s2-saved i{width:6px;height:6px;border-radius:50%;background:var(--j)}
  .s2-pub{height:36px;padding:0 16px;border-radius:18px;border:0;background:#F2EBDF;color:#15110D;font:600 15px var(--sys);cursor:pointer}
  .s2-pub:active{transform:scale(.96)}
  .s2-doc{flex:1;overflow-y:auto;padding:8px 16px 40px;scrollbar-width:none;-webkit-mask-image:linear-gradient(transparent,#000 18px);mask-image:linear-gradient(transparent,#000 18px)}
  .s2-doc [contenteditable]{outline:none}
  .s2-title{font:700 30px/1.25 var(--sysd);margin:6px 0 4px;letter-spacing:.01em}
  .s2-title:empty::before,.s2-p:empty::before{content:attr(data-ph);color:var(--i3)}
  .s2-sub{font-size:13px;color:var(--i3);margin-bottom:18px}
  .s2-h{margin:26px 0 8px}
  .s2-h small{display:block;font:600 12px var(--sys);color:var(--i3);letter-spacing:.06em}
  .s2-h div{font:700 22px/1.3 var(--sysd);margin-top:2px}
  .s2-p{font-size:17px;line-height:1.7;color:var(--i);margin:0 0 12px;min-height:1.7em}
  .s2-p.dim{color:var(--i3)}
  .s2-chip{display:inline-flex;align-items:center;gap:6px;max-width:100%;height:32px;padding:0 12px 0 10px;border-radius:16px;border:.5px solid rgba(95,194,164,.35);background:rgba(95,194,164,.1);color:var(--i);font:500 13px var(--sys);cursor:pointer;margin:0 0 12px}
  .s2-chip svg{color:var(--j);flex:none}.s2-chip span{color:var(--i3);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
  .s2-chip.add{border-style:dashed;border-color:rgba(242,235,223,.22);background:none;color:var(--i2)}.s2-chip.add svg{color:var(--i3)}
  .s2-pz{margin:6px 0 16px;border-radius:18px;background:var(--c);padding:14px 16px 8px;position:relative}
  .s2-pz::before{content:"";position:absolute;left:0;top:18px;bottom:18px;width:2px;border-radius:0 2px 2px 0;background:rgba(242,235,223,.18)}
  .s2-pz .s2-k>svg{color:var(--am)}
  .s2-k{display:flex;align-items:center;gap:6px;font:600 12px var(--sys);color:var(--i3);letter-spacing:.04em}
  .s2-k button{margin-left:auto;border:0;background:none;color:var(--i3);display:grid;place-items:center;width:32px;height:28px;cursor:pointer;margin-right:-8px}
  .s2-pz .q{font:600 17px/1.5 var(--sysd);margin:8px 0 10px}
  .s2-row{display:flex;align-items:center;gap:10px;min-height:44px;border-top:.5px solid var(--ln);font-size:15px;cursor:pointer}
  .s2-row>em{font-style:normal;flex:none;width:44px;font-size:13px;color:var(--i3)}
  .s2-row>span{flex:1;min-width:0;color:var(--i2)}
  .s2-row .mask{letter-spacing:3px;color:var(--i)}
  .s2-row>svg{color:var(--i3);flex:none}
  .s2-row.add{color:var(--i3);font-size:14px}
  .s2-ph{margin:4px 0 16px}
  .s2-ph img{display:block;width:100%;height:190px;object-fit:cover;border-radius:16px}
  .s2-ph figcaption{margin-top:6px;font-size:13px;color:var(--i3);text-align:center}
  .s2-au{display:flex;align-items:center;gap:12px;height:56px;padding:0 14px;border-radius:16px;background:var(--c);margin:4px 0 16px}
  .s2-au button{width:34px;height:34px;border-radius:50%;border:0;background:#F2EBDF;color:#15110D;display:grid;place-items:center;cursor:pointer}
  .s2-au .wv{flex:1;display:flex;align-items:center;gap:2px;height:24px}
  .s2-au .wv i{flex:1;border-radius:1px;background:var(--i3)}
  .s2-au small{font-size:12px;color:var(--i3);font-variant-numeric:tabular-nums}
  .s2-caret{display:inline-block;width:2px;height:1.15em;vertical-align:-3px;background:var(--i);margin-left:1px;animation:s2blink 1s steps(1) infinite}
  @keyframes s2blink{50%{opacity:0}}
  .s2-slash{background:rgba(242,235,223,.12);border-radius:4px;padding:0 3px;color:var(--i)}
  .s2-hr{height:1px;background:var(--ln);margin:22px 0}

  /* accessory toolbar + format bar + keyboard */
  .s2-acc{flex:none;display:flex;align-items:center;gap:2px;height:50px;padding:0 8px;background:#1E1915;border-top:.5px solid var(--ln)}
  .s2-acc button{min-width:44px;height:44px;border:0;background:none;color:var(--i);border-radius:12px;display:inline-flex;align-items:center;justify-content:center;gap:4px;font:600 13px var(--sys);cursor:pointer;padding:0 8px}
  .s2-acc button:active,.s2-acc button.on{background:rgba(242,235,223,.1)}
  .s2-acc .sp{flex:1}.s2-acc .sep{width:.5px;height:22px;background:var(--ln);margin:0 4px}
  .s2-acc .ins{background:rgba(242,235,223,.1)}
  .s2-fmt{flex:none;display:flex;gap:6px;padding:8px;background:#1E1915;border-top:.5px solid var(--ln);overflow-x:auto;scrollbar-width:none}
  .s2-fmt button{flex:1 0 auto;height:36px;min-width:44px;padding:0 12px;border-radius:10px;border:0;background:rgba(242,235,223,.08);color:var(--i);font:600 15px var(--sys);cursor:pointer}
  .s2-fmt button.on{background:#F2EBDF;color:#15110D}
  .s2-kb{flex:none;background:#2A2622;padding:6px 3px calc(env(safe-area-inset-bottom,0px) + 30px)}
  .s2-cand{display:flex;gap:18px;height:36px;align-items:center;padding:0 12px;font-size:17px;color:var(--i);border-bottom:.5px solid rgba(242,235,223,.08);margin:-6px -3px 6px}
  .s2-cand span:first-child{color:#F2EBDF;font-weight:600}
  .s2-kr{display:flex;justify-content:center;gap:6px;margin:0 0 11px}
  .s2-kr i{font-style:normal;height:42px;flex:0 0 calc((100% - 54px) / 10);border-radius:6px;background:#57514B;display:grid;place-items:center;font:400 20px var(--sys);color:#F2EBDF;box-shadow:0 1px 0 rgba(0,0,0,.45)}
  .s2-kr i.f{background:#3B3632;font-size:15px}
  .s2-kr i.w{flex:1}
  .s2-kr i.m{flex:0 0 calc((100% - 54px) / 10 * 1.4)}

  /* in-screen sheet frame (grabber + leading Close) */
  .s2-scrim{position:absolute;inset:0;background:rgba(0,0,0,.42);z-index:40}
  .s2-sheet{position:absolute;left:0;right:0;bottom:0;z-index:41;border-radius:28px 28px 0 0;background:#211B16;border-top:.5px solid rgba(242,235,223,.12);box-shadow:0 -10px 40px rgba(0,0,0,.4);padding:8px 0 calc(env(safe-area-inset-bottom,0px) + 30px);animation:s2up .45s var(--spring) both}
  @keyframes s2up{from{transform:translateY(40%);opacity:0}to{transform:none;opacity:1}}
  .s2-sheet .gr{width:36px;height:5px;border-radius:3px;background:rgba(242,235,223,.28);margin:0 auto 6px}
  .s2-sh{display:flex;align-items:center;gap:8px;padding:0 16px 8px;min-height:44px}
  .s2-sh b{font:600 17px var(--sysd);flex:1;text-align:center;margin-right:44px}
  .s2-x{width:36px;height:36px;border-radius:18px;border:0;background:rgba(242,235,223,.1);color:var(--i);display:grid;place-items:center;cursor:pointer;flex:none}
  .s2-sheet .group{background:var(--c)}
  .s2-sheet .group-title{color:var(--i3)}
  .s2-sheet .cell .ic{background:var(--r)!important;color:var(--i)}
  .s2-sheet .cell .val.warn{color:var(--g)}

  /* insert menu */
  .s2-q{margin:0 16px 10px;height:40px;border-radius:12px;background:rgba(242,235,223,.08);display:flex;align-items:center;gap:8px;padding:0 12px;color:var(--i3);font-size:15px}
  .s2-q b{color:var(--i);font-weight:500}
  .s2-grid{display:grid;grid-template-columns:repeat(4,1fr);gap:8px;padding:0 16px}
  .s2-grid button{display:flex;flex-direction:column;align-items:center;gap:6px;padding:12px 0 10px;border-radius:16px;border:0;background:rgba(242,235,223,.06);color:var(--i);font:500 13px var(--sys);cursor:pointer;transition:transform .18s var(--spring)}
  .s2-grid button:active{transform:scale(.95)}
  .s2-grid button span{width:36px;height:36px;border-radius:10px;display:grid;place-items:center;background:var(--r)}
  .s2-grid button.hl span{background:var(--r);color:var(--am)}
  .s2-grid button.pl span{background:rgba(95,194,164,.16);color:var(--j)}
  .s2-kinds{margin:14px 16px 0}
  .s2-kinds .group-title{margin:0 4px 8px}
  .s2-kc{display:flex;gap:8px;overflow-x:auto;scrollbar-width:none}
  .s2-kc button{flex:none;display:inline-flex;align-items:center;gap:6px;height:40px;padding:0 14px;border-radius:20px;border:.5px solid var(--ln);background:none;color:var(--i);font:500 14px var(--sys);cursor:pointer}
  .s2-kc button svg{color:var(--i2)}

  /* place picker */
  .s2-map{position:absolute;inset:0;overflow:hidden;background:#0c1014}
  .s2-map svg{width:100%;height:100%}
  .s2-top{position:absolute;left:16px;right:16px;top:58px;display:flex;gap:10px;z-index:20}
  .s2-top .s2-search{height:44px;border-radius:22px;background:rgba(30,26,22,.7)}
  .s2-pinc{position:absolute;left:50%;top:44%;z-index:15;pointer-events:none}
  .s2-ring{position:absolute;left:0;top:0;width:150px;height:150px;margin:-75px 0 0 -75px;border-radius:50%;background:rgba(95,194,164,.14);border:1.5px solid rgba(95,194,164,.55)}
  .s2-pin{position:absolute;left:-18px;top:-58px;width:36px;height:58px}
  .s2-pin .hd{width:36px;height:36px;border-radius:50%;background:#F2EBDF;display:grid;place-items:center;color:#15110D;box-shadow:0 6px 16px rgba(0,0,0,.45)}
  .s2-pin .st{width:3px;height:18px;margin:0 auto;background:#F2EBDF;border-radius:0 0 2px 2px}
  .s2-pin .sh{position:absolute;left:12px;bottom:-4px;width:12px;height:5px;border-radius:50%;background:rgba(0,0,0,.5)}
  .s2-mk{position:absolute;z-index:14;transform:translate(-50%,-50%);width:26px;height:26px;border-radius:50%;background:rgba(21,17,13,.86);border:1.5px solid rgba(242,235,223,.6);color:#F2EBDF;font:700 12px var(--sys);display:grid;place-items:center;cursor:pointer}
  .s2-side{position:absolute;right:16px;z-index:20;display:flex;flex-direction:column;gap:10px}
  .s2-pcard{position:absolute;left:8px;right:8px;bottom:calc(env(safe-area-inset-bottom,0px) + 8px);z-index:25;border-radius:32px;background:rgba(33,27,22,.9);backdrop-filter:blur(30px) saturate(160%);-webkit-backdrop-filter:blur(30px) saturate(160%);border:.5px solid rgba(242,235,223,.14);padding:18px 16px 22px}
  .s2-pcard small{font:600 12px var(--sys);color:var(--i3);letter-spacing:.04em}
  .s2-pcard h3{margin:4px 0 2px;font:700 22px var(--sysd)}
  .s2-pcard p{margin:0;font-size:14px;color:var(--i2)}
  .s2-rad{display:flex;align-items:center;gap:8px;margin:14px 0 16px;font-size:14px;color:var(--i2)}
  .s2-rad .seg{margin:0 0 0 auto;width:180px}
  .s2-res{margin:4px -16px 12px}
  .s2-res .cell .ic{background:rgba(95,194,164,.14)!important;color:var(--j)}

  /* test play overlay */
  .s2-pv{position:absolute;left:50%;top:56px;transform:translateX(-50%);z-index:30;display:flex;align-items:center;gap:8px;height:36px;padding:0 6px 0 14px;border-radius:18px;background:rgba(21,17,13,.78);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);border:.5px solid rgba(242,235,223,.16);font:600 13px var(--sys);color:#F2EBDF;white-space:nowrap}
  .s2-pv i{width:7px;height:7px;border-radius:50%;background:var(--am)}
  .s2-pv button{height:28px;border-radius:14px;border:0;background:rgba(242,235,223,.12);color:#F2EBDF;font:600 12px var(--sys);padding:0 10px;cursor:pointer;display:inline-flex;align-items:center;gap:3px}
  .s2-back{position:absolute;left:16px;bottom:calc(env(safe-area-inset-bottom,0px) + 30px);z-index:30}
  .s2-back.glass-btn{padding:0 16px;font-size:15px}
  .s2-sim{position:absolute;right:16px;bottom:calc(env(safe-area-inset-bottom,0px) + 30px);z-index:30}
  .s2-play{padding:104px 16px 120px}
  .s2-play .lead{font-size:16px;line-height:1.75;color:rgba(242,235,223,.86);margin:0 4px 16px}
  .s2-play .chap{font:600 12px var(--sys);letter-spacing:.08em;color:rgba(242,235,223,.6);margin:0 4px 6px}
  .s2-play h2{font:700 24px var(--sysd);margin:0 4px 12px}
  .s2-gate{margin-top:8px;border-radius:22px;background:rgba(40,34,28,.72);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);padding:16px;text-align:center}
  .s2-gate .mini{height:150px;border-radius:14px;overflow:hidden;position:relative;margin-bottom:14px}
  .s2-gate .mini svg{width:100%;height:100%}
  .s2-gate b{display:block;font:600 17px var(--sysd)}
  .s2-gate p{margin:6px 0 14px;font-size:14px;color:rgba(242,235,223,.7)}
  .s2-gate .dist{font:700 34px var(--sysd);font-variant-numeric:tabular-nums;margin:2px 0}

  /* 发布主题 page — the mini-program hub (publish-fabu__new) kept row for row, in the player-dark palette */
  .s2-pg{position:absolute;inset:0;display:flex;flex-direction:column;background:var(--p)}
  .s2-pg-sc{flex:1;overflow-y:auto;scrollbar-width:none;padding:0 16px 24px}
  .s2-ptop{display:flex;justify-content:space-between;padding:56px 0 6px}
  .s2-pt{display:flex;align-items:flex-start;gap:4px;margin:14px 0 0}
  .s2-pt i{font-style:normal;color:var(--am);font:700 18px var(--sys);margin-top:6px}
  .s2-pt textarea{flex:1;min-width:0;resize:none;border:0;background:none;color:var(--i);font:700 32px/1.25 var(--sysd);padding:0;outline:none;height:42px;overflow:hidden}
  .s2-pt textarea::placeholder{color:var(--i3)}
  .s2-local{display:inline-flex;align-items:center;gap:6px;height:28px;margin:10px 0 0 14px;padding:0 12px;border-radius:14px;background:rgba(217,181,74,.14);color:#E3C878;font-size:12px}
  .s2-local i{width:6px;height:6px;border-radius:50%;background:currentColor}
  .s2-entry{display:flex;align-items:center;gap:12px;min-height:72px;margin-top:16px;padding:0 16px 0 18px;border-radius:20px;background:var(--c);cursor:pointer;transition:transform .18s var(--spring)}
  .s2-entry:active{transform:scale(.985)}
  .s2-entry .m{flex:1;min-width:0}
  .s2-entry b{display:block;font:600 17px var(--sysd)}
  .s2-entry>svg{color:var(--i3);flex:none}
  .s2-miss{display:block;margin-top:4px;font-size:13px;color:var(--am)}
  .s2-miss.ok{color:var(--i3)}
  .s2-entry .faces{display:flex;align-items:center;margin-top:6px}
  .s2-entry .faces span{width:24px;height:24px;border-radius:50%;border:2px solid var(--c);margin-left:-6px;display:grid;place-items:center;font:600 11px var(--sys);color:#15110D}
  .s2-entry .faces span:first-child{margin-left:0}
  .s2-entry .faces small{margin-left:8px;font-size:12px;color:var(--i3)}
  .s2-tiles{display:grid;grid-template-columns:1fr 1fr;gap:12px;margin-top:12px}
  .s2-tile{display:flex;flex-direction:column;align-items:flex-start;text-align:left;padding:18px 16px 18px 18px;min-height:178px;border-radius:24px;border:0;background:var(--c);color:var(--i);cursor:pointer;transition:transform .18s var(--spring)}
  .s2-tile:active{transform:scale(.97)}
  .s2-tile .ico{width:40px;height:40px;border-radius:20px;background:var(--r);display:grid;place-items:center;margin-bottom:auto}
  .s2-tile .eb{margin-top:18px;font-size:13px;color:var(--i3)}
  .s2-tile .nm{margin-top:4px;font:600 18px var(--sysd)}
  .s2-tile .ac{margin-top:6px;font-size:13px;color:var(--i2);display:inline-flex;align-items:center;gap:2px}
  .s2-tile .ac.s2-miss{color:var(--am)}
  .s2-chh{display:flex;align-items:baseline;justify-content:space-between;margin:26px 2px 10px}
  .s2-chh b{font:700 20px var(--sysd)}.s2-chh span{font-size:13px;color:var(--i3)}
  .s2-chs{border-radius:20px;background:var(--c);overflow:hidden}
  .s2-chr{display:flex;align-items:center;gap:12px;min-height:76px;padding:10px 14px 10px 12px;cursor:pointer;position:relative}
  .s2-chr+.s2-chr::before{content:"";position:absolute;left:62px;right:0;top:0;border-top:.5px solid var(--ln)}
  .s2-chr:active{background:rgba(242,235,223,.04)}
  .s2-chr .no{width:38px;height:38px;border-radius:12px;background:var(--r);display:grid;place-items:center;font:700 15px var(--sysd);flex:none}
  .s2-chr .tx{flex:1;min-width:0}
  .s2-chr .tx b{display:block;font:600 16px var(--sysd)}
  .s2-chr .tx p{margin:3px 0 0;font-size:13px;color:var(--i2);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
  .s2-chr .tx small{display:flex;align-items:center;gap:4px;margin-top:5px;font-size:12px;color:var(--i3)}
  .s2-chr .tx small svg{color:var(--j)}.s2-chr .tx small.no-pl svg{color:var(--g)}
  .s2-chr>svg{color:var(--i3);flex:none}
  .s2-chempty{display:flex;flex-direction:column;align-items:center;padding:34px 20px 26px;border-radius:24px;background:var(--c);text-align:center}
  .s2-chempty .ico{width:56px;height:56px;border-radius:28px;background:var(--r);color:var(--i2);display:grid;place-items:center}
  .s2-chempty b{margin-top:14px;font:600 18px var(--sysd);color:var(--i2)}
  .s2-chempty p{margin:6px 0 16px;font-size:14px;line-height:1.5;color:var(--i3);max-width:250px}
  .s2-pill{display:inline-flex;align-items:center;gap:6px;height:40px;padding:0 16px;border-radius:20px;border:.5px dashed rgba(242,235,223,.28);background:none;color:var(--i2);font:500 14px var(--sys);cursor:pointer;margin-top:12px}
  .s2-fbar{flex:none;display:flex;align-items:center;gap:10px;padding:10px 16px calc(env(safe-area-inset-bottom,0px) + 26px);background:linear-gradient(rgba(21,17,13,0),var(--p) 30%);position:relative;z-index:20}
  .s2-fbar .tabs{display:flex;gap:2px;margin-right:auto}
  .s2-fbar .tab{width:44px;height:44px;border-radius:22px;border:0;background:none;color:var(--i3);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:3px;cursor:pointer}
  .s2-fbar .tab.on{color:var(--i)}
  .s2-fbar .tab i{width:4px;height:4px;border-radius:2px;background:transparent}.s2-fbar .tab.on i{background:var(--i)}
  .s2-fbar .sec{height:44px;padding:0 18px;border-radius:22px;border:0;background:var(--r);color:var(--i);font:600 15px var(--sys);cursor:pointer}
  .s2-fbar .pri{height:44px;padding:0 20px;border-radius:22px;border:0;background:#F2EBDF;color:#15110D;font:600 15px var(--sys);cursor:pointer;display:inline-flex;align-items:center;gap:6px}
  .s2-fbar button:active{transform:scale(.96)}
  .s2-pg .s2-map{position:relative;flex:1;inset:auto}
  .s2-pg.mapv .s2-fbar{background:rgba(21,17,13,.86);backdrop-filter:blur(24px);-webkit-backdrop-filter:blur(24px);border-top:.5px solid var(--ln);padding-top:12px}
  .s2-pg.mapv .s2-ptop{position:absolute;left:16px;right:16px;top:0;z-index:20}

  /* publish */
  .s2-checks{margin:0 16px;border-radius:16px;background:var(--c);padding:4px 14px}
  .s2-ck{display:flex;align-items:center;gap:10px;min-height:46px;font-size:15px}
  .s2-ck+.s2-ck{border-top:.5px solid var(--ln)}
  .s2-ck svg{flex:none}.s2-ck .ok{color:var(--j)}.s2-ck .w{color:var(--g)}
  .s2-ck>span{flex:1}.s2-ck>span.ok,.s2-ck>span.w{flex:none;display:grid}.s2-ck button{border:0;background:none;color:var(--i2);font:500 14px var(--sys);cursor:pointer;display:inline-flex;align-items:center;gap:2px;min-height:44px}
  .s2-done{display:flex;flex-direction:column;align-items:center;text-align:center;padding:18px 24px 8px}
  .s2-done .ic{width:64px;height:64px;border-radius:50%;background:rgba(95,194,164,.14);color:var(--j);display:grid;place-items:center}
  .s2-done b{margin-top:14px;font:700 22px var(--sysd)}
  .s2-done p{margin:8px 0 18px;font-size:15px;line-height:1.5;color:var(--i2)}

  .s2-spin{width:20px;height:20px;border-radius:50%;border:2.5px solid #15110D;border-right-color:transparent;animation:spin .8s linear infinite}
  /* storyboard */
  .s2-sb{padding:0 16px 60px}
  .s2-sb .intro{font-size:14px;line-height:1.6;color:var(--i2);margin:0 0 14px}
  .s2-steps{display:flex;gap:6px;margin:0 0 18px;flex-wrap:wrap}
  .s2-steps span{height:28px;padding:0 10px;border-radius:14px;background:var(--c);font:600 12px var(--sys);color:var(--i2);display:inline-flex;align-items:center;gap:4px}
  .s2-steps span b{color:var(--i)}
  .s2-fr{display:flex;gap:12px;position:relative}
  .s2-fr .th{flex:none;width:132px;cursor:pointer;transition:transform .18s var(--spring)}
  .s2-fr .th:active{transform:scale(.97)}
  .s2-fr .th img{display:block;width:132px;height:286px;object-fit:cover;object-position:top;border-radius:18px;border:.5px solid rgba(242,235,223,.18);background:var(--c)}
  .s2-fr .an{flex:1;min-width:0;font-size:12px;line-height:1.5;color:var(--i2)}
  .s2-fr .an h4{margin:0 0 6px;font:700 17px var(--sysd);color:var(--i);display:flex;align-items:center;gap:8px}
  .s2-fr .an h4 em{font-style:normal;width:24px;height:24px;border-radius:12px;background:#F2EBDF;color:#15110D;font-size:12px;display:grid;place-items:center}
  .s2-fr .an dt{margin-top:8px;font-weight:600;color:var(--i3);font-size:11px;letter-spacing:.04em}
  .s2-fr .an dd{margin:2px 0 0}
  .s2-orig{display:inline-flex;align-items:center;gap:4px;height:22px;padding:0 9px;border-radius:11px;font:600 11px var(--sys);margin:0 0 2px}
  .s2-orig.xcx{background:rgba(95,194,164,.14);color:#9FD6C4}.s2-orig.new{background:rgba(242,235,223,.1);color:var(--i)}
  .s2-tag{display:inline-block;margin:2px 3px 0 0;padding:1px 7px;border-radius:8px;background:var(--r);color:var(--i2);font-size:11px}
  .s2-tag.new{background:none;border:.5px solid rgba(242,235,223,.4);color:var(--i)}
  .s2-link{display:flex;align-items:center;gap:8px;margin:6px 0 6px 58px;height:44px;font-size:12px;color:var(--i3)}
  .s2-link::before{content:"";width:2px;height:44px;background:repeating-linear-gradient(var(--i3) 0 4px,transparent 4px 8px);margin-right:4px}
  .s2-table{margin:22px 0 0;border-radius:16px;background:var(--c);overflow:hidden;font-size:12px}
  .s2-table div{display:grid;grid-template-columns:72px 1fr 92px;gap:8px;padding:10px 12px;border-top:.5px solid var(--ln)}
  .s2-table div:first-child{border-top:0;color:var(--i3);font-weight:600}
  @media (prefers-reduced-motion: reduce){.s2-sheet{animation:none}.s2-caret{animation:none}}
  `;
  const st = document.createElement('style'); st.id = 's2-css'; st.textContent = css; document.head.appendChild(st);

  /* ---------------- helpers ---------------- */
  S2.attrs = ui.attrs;
  /* mark the screen so the page gets the paper background (the framework creates .screen) */
  S2.mark = (root) => { const s = root.closest ? root.closest('.screen') : null; if (s) s.classList.add('s2-scr'); };

  /* header vocabulary (one per screen type, see SCREENS[].header) */
  S2.docBar = (o) => `<div class="s2-bar">
      <button class="glass-btn" style="width:44px;padding:0" data-back aria-label="关闭">${I('xmark', 18)}</button>
      <span class="s2-saved" role="status"><i></i>草稿 · ${o && o.cloud ? '已存云端' : '已存本机'}</span>
      <button class="glass-btn" style="width:44px;padding:0" data-push="studio2-test" aria-label="试玩">${I('play', 18)}</button>
      <button class="s2-pub" data-back aria-label="完成，回到发布主题">完成</button></div>`;
  S2.sheetHead = (title, closeAttr) => `<div class="gr" aria-hidden="true"></div><div class="s2-sh"><button class="s2-x" ${closeAttr || 'data-s2="close"'} aria-label="关闭">${I('xmark', 16)}</button><b>${esc(title)}</b></div>`;

  /* ---------------- editor blocks (new) ---------------- */
  S2.heading = (c) => `<div class="s2-h"><small>第 ${c.no} 章</small><div contenteditable="true" aria-label="章节名称">${esc(c.title)}</div></div>`;
  S2.placeChip = (c) => (c.place
    ? `<button class="s2-chip" data-push="studio2-place" data-params='{"ch":${c.no}}' aria-label="地点：${esc(c.place.name)}，点按在地图上调整">${I('pin', 15)}${esc(c.place.name)}<span>· 到达 ${c.place.r} 米内解锁</span></button>`
    : `<button class="s2-chip add" data-push="studio2-place" data-params='{"ch":${c.no}}'>${I('pin', 15)}放一个地点</button>`);
  S2.para = (t, dim) => `<p class="s2-p${dim ? ' dim' : ''}" contenteditable="true">${esc(t)}</p>`;
  S2.puzzle = (z) => `<div class="s2-pz" role="group" aria-label="谜题">
      <div class="s2-k">${I('sparkle', 14)}谜题 · ${esc(z.kind)}<button data-asheet='${JSON.stringify({ title: '谜题', items: [{ t: '换成选项问答', toast: '已换成选项问答' }, { t: '换成拍照打卡', toast: '已换成拍照打卡' }, { t: '在试玩里看看', push: 'studio2-test' }, { t: '删除谜题', destructive: true, toast: '已删除，可撤销' }] }).replace(/'/g, '&#39;')}' aria-label="谜题选项">${I('ellipsis', 16)}</button></div>
      <div class="q" contenteditable="true">${esc(z.q)}</div>
      <div class="s2-row" data-s2="reveal" role="button" aria-label="答案，点按查看"><em>答案</em><span><b class="mask">• •</b>　${z.answers} 种写法都算对</span>${I('eye', 16)}</div>
      ${z.hints.map((h, i) => `<div class="s2-row"><em>提示 ${i + 1}</em><span contenteditable="true">${esc(h)}</span></div>`).join('')}
      <div class="s2-row add" data-s2="hint">${I('plus', 14)}再加一条提示</div></div>`;
  S2.photo = (p) => `<figure class="s2-ph" style="margin-left:0;margin-right:0"><img src="${p.src}" alt=""><figcaption contenteditable="true">${esc(p.cap)}</figcaption></figure>`;
  S2.audio = () => `<div class="s2-au"><button data-toggle aria-label="播放旁白">${I('play', 14)}</button><div class="wv" aria-hidden="true">${[6, 12, 18, 9, 14, 22, 16, 8, 12, 19, 24, 14, 10, 6, 12, 18, 13, 9, 15, 20, 11, 7, 12, 16, 9, 5].map((h) => `<i style="height:${h}px"></i>`).join('')}</div><small>0:42 旁白</small></div>`;

  /* the whole document (one flowing doc; scenes are headings) */
  S2.doc = (o) => {
    o = o || {};
    const w = S2.work;
    if (o.empty) return `<div class="s2-title" contenteditable="true" data-ph="故事标题" aria-label="故事标题"></div><div class="s2-sub">第 1 章</div><p class="s2-p" contenteditable="true" data-ph="从这里开始写。输入 / 插入谜题、地点、照片…" aria-label="正文"></p>`;
    const ch = w.chapters;
    let h = `<div class="s2-title" contenteditable="true">${esc(w.title)}</div><div class="s2-sub">城市定向 · 3 章 · 上海</div>`;
    h += S2.heading(ch[0]) + S2.placeChip(ch[0]) + ch[0].paras.map((t) => S2.para(t)).join('') + S2.audio();
    // caret: the author is mid-sentence in chapter 2, right under its heading and place chip
    h += S2.heading(ch[1]) + S2.placeChip(ch[1]) + (o.caret ? `<p class="s2-p" contenteditable="true">${esc(ch[1].paras[0])}她说，他总是把信封翻过来<span class="s2-caret"></span></p>` : S2.para(ch[1].paras[0])) + S2.photo(ch[1].photo) + S2.puzzle(ch[1].puzzle);
    if (o.slash) h += `<p class="s2-p">他走之前说，<span class="s2-slash">/</span><span class="s2-caret"></span></p>`;
    else h += S2.para('他走之前说，回信会寄到第三个地方。');
    h += S2.heading(ch[2]) + S2.placeChip(ch[2]) + S2.para(ch[2].paras[0], true);
    return h;
  };

  /* accessory toolbar above the keyboard + format bar (Aa) */
  S2.acc = (fmt) => `<div class="s2-acc" role="toolbar" aria-label="插入与格式">
      <button class="${fmt ? 'on' : ''}" data-s2="fmt" aria-label="文字格式" aria-pressed="${fmt ? 'true' : 'false'}" style="font:700 17px var(--sysd)">Aa</button>
      <button class="ins" data-s2="insert" aria-label="插入">${I('plus', 18)}</button><span class="sep"></span>
      <button data-s2="insert" aria-label="插入谜题">${I('sparkle', 18)}</button>
      <button data-push="studio2-place" aria-label="插入地点">${I('pin', 18)}</button>
      <button data-toast="从相册选一张" aria-label="插入照片">${I('fabu-photo', 18)}</button>
      <button data-toast="按住录音" aria-label="插入音频">${I('fabu-audio', 18)}</button>
      <span class="sp"></span><button data-s2="kb" aria-label="收起键盘">${I('keyboard', 20)}</button></div>`;
  S2.fmt = () => `<div class="s2-fmt" role="toolbar" aria-label="文字格式">${[['B', 'font-weight:800'], ['I', 'font-style:italic'], ['章节', ''], ['小标题', ''], ['引用', ''], ['列表', '']].map((b, i) => `<button class="${i === 0 ? 'on' : ''}" style="${b[1]}" data-toggle>${b[0]}</button>`).join('')}</div>`;
  S2.keyboard = () => {
    const r1 = 'qwertyuiop'.split(''), r2 = 'asdfghjkl'.split(''), r3 = 'zxcvbnm'.split('');
    return `<div class="s2-kb" aria-hidden="true"><div class="s2-cand"><span>写</span><span>谢</span><span>些</span><span>鞋</span><span>邪</span><span>协</span></div>
      <div class="s2-kr">${r1.map((k) => `<i>${k}</i>`).join('')}</div>
      <div class="s2-kr" style="padding:0 5%">${r2.map((k) => `<i>${k}</i>`).join('')}</div>
      <div class="s2-kr"><i class="f m">⇧</i>${r3.map((k) => `<i>${k}</i>`).join('')}<i class="f m">⌫</i></div>
      <div class="s2-kr"><i class="f m">123</i><i class="f">,</i><i class="w" style="font-size:15px">空格</i><i class="f m" style="flex-basis:22%">换行</i></div></div>`;
  };

  /* insert menu (sheet over the keyboard area) */
  S2.INSERT = [['章节', 'fabu-para', '', 'h'], ['段落', 'fabu-para', '', 'p'], ['谜题', 'sparkle', 'hl', 'z'], ['提示', 'gp-bulb', '', 'hint'], ['地点', 'pin', 'pl', 'place'], ['照片', 'fabu-photo', '', 'img'], ['音频', 'fabu-audio', '', 'au'], ['分割线', 'fabu-divider', '', 'hr']];
  S2.insertSheet = () => `<div class="s2-sheet" role="dialog" aria-label="插入">${S2.sheetHead('插入')}
      <div class="s2-q">${I('search', 16)}<b>/</b>　继续输入筛选，如“谜”“地点”</div>
      <div class="s2-grid">${S2.INSERT.map(([t, ic, cls, k]) => `<button class="${cls}" data-s2="ins-${k}"><span>${I(ic, 20)}</span>${t}</button>`).join('')}</div>
      <div class="s2-kinds"><div class="group-title">谜题的玩法</div><div class="s2-kc">${[['pencil', '文字作答'], ['list', '选项问答'], ['camera', '拍照打卡'], ['qr', '扫码']].map(([ic, t]) => `<button data-toast="已插入谜题：${t}">${I(ic, 15)}${t}</button>`).join('')}</div></div></div>`;

  /* map with chapters' places; centre pin is drawn separately */
  S2.map = () => {
    const rj = P.rj;
    if (!rj || !rj.map) return '<div class="s2-map"></div>';
    const lit = new Set(rj.geo.DISTRICTS.map((d) => d.id));
    return `<div class="s2-map">${rj.X(rj.map({ lit, pins: [], labels: true }))}</div>`;
  };

  /* 下一步 → 发布前检查 (enhancement inside 下一步; the mini-program goes straight to step 2) */
  S2.publishBody = (done) => (done
    ? `<div class="s2-done"><span class="ic">${I('check', 30)}</span><b>已提交审核</b><p>通常 1 个工作日内完成，结果会发到通知里。审核期间你仍可以继续改草稿。</p><button class="btn primary" data-push="studio2-works">回到我的项目</button></div>`
    : `<p style="margin:0 20px 12px;font-size:14px;line-height:1.5;color:var(--i2)">提交前看一眼。没填完的可以直接跳过去补，补完回到这里。</p>
      <div class="s2-checks">
        <div class="s2-ck"><span class="w">${I('warn', 18)}</span><span>主题详情还有 1 项未填（封面）</span><button data-state="normal" aria-label="去填主题详情">去填 ${I('chev', 12)}</button></div>
        <div class="s2-ck"><span class="w">${I('warn', 18)}</span><span>票务设置还有 5 项未填</span><button data-push="topic-pricing" aria-label="去填票务设置">去填 ${I('chev', 12)}</button></div>
        <div class="s2-ck"><span class="ok">${I('check', 18)}</span><span>第 1、2 章都放了地点</span></div>
        <div class="s2-ck"><span class="ok">${I('check', 18)}</span><span>谜题有答案和 2 条提示</span></div>
        <div class="s2-ck"><span class="w">${I('warn', 18)}</span><span>第 3 章还没写完</span><button${ui.attrs({ push: 'studio2-editor', params: { ch: 3 }, pstate: 'writing' })} aria-label="去写第 3 章">去写 ${I('chev', 12)}</button></div>
      </div>
      <div class="pad gap8" style="margin-top:18px"><button class="btn primary" data-s2p="submit">提交审核</button><button class="btn" style="background:none;color:var(--i2);height:44px" data-push="studio2-test">先试玩一遍</button></div>`);

  /* behaviour shared by the editor + publish screens */
  S2.bindDoc = (root) => {
    S2.mark(root);
    const ed = root.querySelector('.s2-ed'); if (!ed) return;
    const tray = ed.querySelector('[data-s2-tray]');
    const setTray = (kind) => { // kind: kb | fmt | none
      if (!tray) return;
      tray.innerHTML = kind === 'none' ? '' : (kind === 'fmt' ? S2.acc(true) + S2.fmt() : S2.acc(false)) + (kind === 'none' ? '' : S2.keyboard());
      tray.dataset.kind = kind;
    };
    const close = () => { ed.querySelectorAll('.s2-sheet,.s2-scrim').forEach((n) => n.remove()); };
    ed.addEventListener('click', (e) => {
      const b = e.target.closest('[data-s2]'); if (!b) return;
      const a = b.dataset.s2;
      if (a === 'fmt') setTray(tray && tray.dataset.kind === 'fmt' ? 'kb' : 'fmt');
      else if (a === 'kb') setTray('none');
      else if (a === 'insert') { close(); ed.insertAdjacentHTML('beforeend', '<div class="s2-scrim" data-s2="close"></div>' + S2.insertSheet()); }
      else if (a === 'close') close();
      else if (a === 'reveal') { const m = b.querySelector('.mask'); if (m) { const on = m.dataset.on === '1'; m.dataset.on = on ? '0' : '1'; m.textContent = on ? '• •' : '（示例）'; } }
      else if (a === 'hint') { b.insertAdjacentHTML('beforebegin', `<div class="s2-row"><em>提示 ${b.parentNode.querySelectorAll('.s2-row em').length}</em><span contenteditable="true" class="s2-p" style="margin:0;font-size:15px" data-ph="写一条提示"></span></div>`); const n = b.previousElementSibling.querySelector('[contenteditable]'); if (n) n.focus(); }
      else if (a.indexOf('ins-') === 0) { close(); P.toast('已插入' + (b.textContent || '').trim()); if (a === 'ins-place') P.nav.push('studio2-place', { ch: 3 }); }
    });
    // '/' at the start of a word opens the insert menu (Notion)
    ed.addEventListener('keydown', (e) => { if (e.key === '/' && e.target.closest('[contenteditable]')) { setTimeout(() => { close(); ed.insertAdjacentHTML('beforeend', '<div class="s2-scrim" data-s2="close"></div>' + S2.insertSheet()); }, 0); } });
  };
})(window.Proto);
