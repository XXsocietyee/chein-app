/* studio · H2 lane (wave-1224) · shared state, sample story, validation and styles for the theme-studio editors:
   studio-story (故事编辑) · studio-scene (场景编辑) · studio-kit (玩法编辑) · studio-branch (剧情路线图) ·
   studio-site-puzzle (实地谜题).

   Model (from App/LocalStoryStudio.swift · StudioStory, App/StudioStoryFile.swift, App/StudioSchema.swift):
   a story is { title, style, scenes[1…128] }; each scene has the nine keys game · prompt · items · payoff · route ·
   hint · clueA · clueB (+ id) and an optional echo { source, first, second }. Branching comes only from route tags
   (共同 / 路线一 / 路线二) set by a 分支选择 (fork) scene — there are no chapters, stations or free-form conditions.

   All sample content below is invented for the prototype (「旧邮局的信」). Nothing is taken from Resources/StudioStories. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const ST = (P.studio = P.studio || {});

  Object.assign(P.icons, {
    'st-grip': '<path stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M5 9h14M5 15h14"/>',
    'st-branch': '<circle cx="6" cy="5" r="2.2" fill="none" stroke="currentColor" stroke-width="1.8"/><circle cx="6" cy="19" r="2.2" fill="none" stroke="currentColor" stroke-width="1.8"/><circle cx="18" cy="8" r="2.2" fill="none" stroke="currentColor" stroke-width="1.8"/><path fill="none" stroke="currentColor" stroke-width="1.8" d="M6 7.2v9.6M18 10.2c0 4-6 3.6-11 7"/>',
    'st-zin': '<circle cx="10.5" cy="10.5" r="6.5" fill="none" stroke="currentColor" stroke-width="2"/><path stroke="currentColor" stroke-width="2" stroke-linecap="round" d="m15.5 15.5 5 5M7.5 10.5h6M10.5 7.5v6"/>',
    'st-zout': '<circle cx="10.5" cy="10.5" r="6.5" fill="none" stroke="currentColor" stroke-width="2"/><path stroke="currentColor" stroke-width="2" stroke-linecap="round" d="m15.5 15.5 5 5M7.5 10.5h6"/>',
    'st-fit': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="M4 9V4h5M20 9V4h-5M4 15v5h5M20 15v5h-5"/>',
    'st-link': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1M14 10a4 4 0 0 0-5.7 0l-3 3a4 4 0 0 0 5.7 5.7l1-1"/>',
    'st-in': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="M12 4v11m-4.5-4.5L12 15l4.5-4.5M5 19h14"/>',
    'st-out': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="M12 15V4M7.5 8.5 12 4l4.5 4.5M5 19h14"/>',
    'st-undo': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="M9 7 4.5 11.5 9 16M5 11.5h9a5 5 0 0 1 0 10h-2"/>',
    'st-eye': '<path fill="none" stroke="currentColor" stroke-width="1.8" d="M2.5 12S6 5.5 12 5.5 21.5 12 21.5 12 18 18.5 12 18.5 2.5 12 2.5 12z"/><circle cx="12" cy="12" r="3" fill="none" stroke="currentColor" stroke-width="1.8"/>',
    'st-up': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="m6 14 6-6 6 6"/>',
    'st-down': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="m6 10 6 6 6-6"/>',
    'st-minus': '<circle cx="12" cy="12" r="9" fill="currentColor"/><path stroke="#fff" stroke-width="2.2" stroke-linecap="round" d="M8 12h8"/>',
    'st-dice': '<rect x="4" y="4" width="16" height="16" rx="3.5" fill="none" stroke="currentColor" stroke-width="1.8"/><circle cx="9" cy="9" r="1.3" fill="currentColor"/><circle cx="15" cy="15" r="1.3" fill="currentColor"/><circle cx="12" cy="12" r="1.3" fill="currentColor"/>',
    'st-wave': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M4 12h1.5M8 8v8M11.5 5v14M15 9v6M18.5 11v2"/>',
    'st-grid': '<path fill="none" stroke="currentColor" stroke-width="1.8" d="M4 4h16v16H4zM9.3 4v16M14.7 4v16M4 9.3h16M4 14.7h16"/>',
    'st-shuffle': '<path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" d="M4 7h3.5c4.5 0 4.5 10 9 10H20m0 0-2.5-2.5M20 17l-2.5 2.5M4 17h3.5c1.5 0 2.4-1 3.2-2.4M20 7h-3.5c-1.5 0-2.4 1-3.2 2.4M20 7l-2.5-2.5M20 7l-2.5 2.5"/>',
    'st-walk': '<circle cx="13" cy="4.5" r="2" fill="currentColor"/><path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" d="m9 21 2.5-6 2.5 2v4M11.5 15l1-5.5-3 1.5-1.5 3M12.5 9.5l2.5 2.5 3 .5"/>',
  });

  /* ---------- vocab from the Swift enums ---------- */
  ST.GAMES = [
    { k: 'quiz', t: '单选', ic: 'bubble' }, { k: 'order', t: '排序', ic: 'st-grip' }, { k: 'find', t: '找物', ic: 'search' },
    { k: 'scratch', t: '刮卡', ic: 'sparkle' }, { k: 'fork', t: '分支选择', ic: 'st-branch' }, { k: 'shake', t: '摇动或点按', ic: 'st-wave' },
    { k: 'partners', t: '同屏合作', ic: 'people' }, { k: 'field', t: '场景互动', ic: 'pin' }, { k: 'kit', t: '玩法库', ic: 'st-grid' },
  ];
  ST.game = (k) => ST.GAMES.find((g) => g.k === k) || ST.GAMES[0];
  ST.ROUTES = [{ k: 'both', t: '共同' }, { k: 'first', t: '路线一' }, { k: 'second', t: '路线二' }];
  ST.routeT = (k) => (ST.ROUTES.find((r) => r.k === k) || ST.ROUTES[0]).t;
  ST.STYLES = [{ k: 'paper', t: '纸本' }, { k: 'cyber', t: '霓虹' }, { k: 'stardust', t: '星尘' }, { k: 'survival', t: '荒野' }];
  ST.styleT = (k) => (ST.STYLES.find((s) => s.k === k) || ST.STYLES[0]).t;
  ST.FIELDS = [
    { k: 'site', t: '实地谜题' }, { k: 'director', t: '双线导演' }, { k: 'sound', t: '声音线索' }, { k: 'beacon', t: '信标' },
    { k: 'dial', t: '拨盘' }, { k: 'walk', t: '步行' }, { k: 'filter', t: '滤镜' }, { k: 'tape', t: '磁带' }, { k: 'clip', t: '影像片段' }, { k: 'duet', t: '二重奏' },
  ];
  ST.fieldT = (k) => (ST.FIELDS.find((f) => f.k === k) || { t: k || '未选择' }).t;

  /* 42 kit kinds · StudioKitEditor groups, titles, layouts and limits */
  ST.KIT_GROUPS = [
    { t: '问答与剧情', kits: [['qa', '知识问答', 'choice', 2, 8], ['trueFalse', '判断题', 'choice', 2, 2], ['predict', '结果预测', 'choice', 2, 8], ['blindTaste', '盲猜风味', 'choice', 2, 6], ['musicCorner', '音乐角', 'choice', 3, 8], ['branch', '剧情分支', 'outcomes', 2, 4], ['profile', '偏好画像', 'outcomes', 2, 6], ['estimate', '数字估算', 'estimate'], ['typeIn', '输入短答', 'answer'], ['note', '封存短笺', 'empty'], ['diyName', '自由命名', 'empty']] },
    { t: '排序、配对与交换', kits: [['sort', '顺序排列', 'ordered', 2, 8], ['silentOrder', '默契排序', 'ordered', 2, 8], ['match', '左右配对', 'match', 2, 4], ['classify', '双组分类', 'classify', 2, 8], ['compare', '比较双选', 'pair', 2, 8], ['pricePair', '价格配对', 'pair', 2, 8], ['barter', '物品交换', 'trade', 2, 4]] },
    { t: '随机与计时', kits: [['coinFlip', '抛硬币', 'lines', 2, 2], ['diceRoll', '掷骰子', 'lines', 6, 6], ['random', '随机抽取', 'lines', 2, 8], ['reaction', '反应挑战', 'number', 300, 10000, '毫秒'], ['ballShake', '摇动挑战', 'number', 3, 24, '次'], ['quietHold', '静止保持', 'number', 2, 15, '秒'], ['countdown', '倒计时挑战', 'number', 3, 30, '秒'], ['stopwatch', '秒表挑战', 'number', 2, 30, '秒']] },
    { t: '图像与文字', kits: [['imageGuess', '看图猜物', 'image', 2, 6], ['jigsaw', '九宫格拼图', 'icon'], ['scratchCard', '刮刮卡', 'lines', 1, 1], ['hiddenObject', '寻找目标', 'choice', 3, 8], ['bingo', '九宫格连线', 'bingo', 9, 9], ['hangman', '猜字拼词', 'word', 5, 16]] },
    { t: '创作与时段', kits: [['mixer', '声音混合', 'mixer', 2, 4], ['shout', '发声挑战', 'empty'], ['slowTask', '慢动作任务', 'number', 2, 30, '秒'], ['dailySign', '每日签到', 'empty'], ['timeWindow', '限时窗口', 'window']] },
    { t: '探索与档案', kits: [['steps', '步数探索', 'archive', 5, 300, '步'], ['walk', '距离探索', 'archive', 10, 300, '米'], ['photoCheck', '图像识别', 'archivePhoto'], ['scan', '指定码扫描', 'archiveScan'], ['compass', '方向探索', 'archive', 0, 359, '°']] },
  ];
  ST.KITS = {};
  ST.KIT_GROUPS.forEach((g) => g.kits.forEach((k) => { ST.KITS[k[0]] = { k: k[0], t: k[1], layout: k[2], min: k[3], max: k[4], unit: k[5], group: g.t }; }));
  ST.ICONS = [['moon', '月亮'], ['sun', '太阳'], ['star', '星星'], ['leaf', '树叶'], ['key', '钥匙'], ['boat', '小船'], ['bird', '小鸟'], ['clock', '时钟'], ['door', '门'], ['bell', '铃铛']];
  ST.GLYPH = { moon: '☾', sun: '☀︎', star: '★', leaf: '❦', key: '⚷', boat: '⛵︎', bird: '✦', clock: '◷', door: '▯', bell: '♪' };

  /* ---------- invented sample story ---------- */
  let uid = 100;
  const sc = (game, route, prompt, items, payoff, extra) => Object.assign({ id: 's' + (uid++), game, route, prompt, items, payoff, hint: '', clueA: '', clueB: '' }, extra || {});
  ST.sample = () => { uid = 100; return {
    title: '旧邮局的信', style: 'paper',
    scenes: [
      sc('quiz', 'both', '你在旧邮局门口捡到一封没贴邮票的信，信封上只画了一只钟。邮局门口的钟停在几点？', '三点\n七点\n十点', '钟针指向七点，信封背后多了一行铅笔字。', { hint: '看钟面上被擦亮的那一格' }),
      sc('find', 'both', '柜台下有三只旧邮包，只有一只缝着蓝线。', '蓝线邮包\n红线邮包\n麻绳邮包', '蓝线邮包里夹着一张分拣单。'),
      sc('fork', 'both', '分拣单上有两个房间号。先去哪一间？', '分拣室\n档案柜', '你推开了门。'),
      sc('kit', 'first', '分拣室里散着四张明信片，按邮戳日期把它们排好。', 'sort', '最后一张明信片上写着收信人的名字。', { clueA: '春\n夏\n秋\n冬', clueB: '' }),
      sc('field', 'second', '档案柜的抽屉里有一张旧街区地图，圈出了一座钟楼。', 'site', '你在档案里找到了钟楼的落成年份。', { clueA: '示例市 · 中央广场钟楼', clueB: '钟楼铭牌上刻着落成的年份。\n档案馆的街区志第三页记录了同一年份。\n答案：1931|一九三一' }),
      sc('order', 'second', '把档案里的三段记录按时间排好。', '建成\n改为邮局\n停用', '记录拼成了一条完整的时间线。'),
      sc('scratch', 'both', '两条线索在邮局后门汇合。刮开信封上的蜡封。', '一枚褪色的回邮地址', '地址就在你出发的那条街上。', { echo: { source: 's102', first: '分拣室的明信片和回邮地址对上了。', second: '钟楼的年份和回邮地址对上了。' } }),
      sc('partners', 'both', '两人各看一半地址，合起来念出门牌号。', '左半张\n右半张', '信终于可以寄出了。', { clueA: '门牌的前两位', clueB: '门牌的后两位' }),
    ],
  }; };
  ST.mk = (game) => sc(game, 'both', '', game === 'kit' ? '' : '', '');
  ST.story = ST.sample();
  ST.reset = () => { ST.story = ST.sample(); };
  ST.byId = (id) => ST.story.scenes.find((s) => s.id === id);
  ST.indexOf = (id) => ST.story.scenes.findIndex((s) => s.id === id);

  /* ---------- validation (LocalStoryStudio scene issues + routeIssue) ---------- */
  const lines = (t) => String(t || '').split('\n').map((x) => x.trim()).filter(Boolean);
  ST.lines = lines;
  ST.sceneIssues = (s, story) => {
    const out = []; const st = story || ST.story; const i = st.scenes.indexOf(s);
    if (!s.prompt.trim() && !s.payoff.trim()) out.push('请填写剧情和完成后的回应');
    else if (!s.prompt.trim()) out.push('请填写剧情');
    else if (!s.payoff.trim()) out.push('请填写完成后的回应');
    const opts = lines(s.items);
    if (s.game === 'fork' && opts.length !== 2) out.push('分支需要两行选项');
    else if (['quiz', 'order', 'find'].includes(s.game) && (opts.length < 2 || opts.length > 8)) out.push('请写 2 至 8 行选项');
    if (new Set(opts).size !== opts.length) out.push('选项不能重复');
    if (s.game === 'scratch' && !s.items.trim()) out.push('请填写刮开的内容');
    if (s.game === 'partners' && (!s.clueA.trim() || !s.clueB.trim())) out.push('两位玩家各需要一份线索');
    if (s.game === 'field' && !ST.FIELDS.some((f) => f.k === s.items)) out.push('请选择可用的场景互动');
    if (s.game === 'kit' && !ST.KITS[s.items]) out.push('请先选择一种玩法');
    if (s.game === 'fork' && s.route !== 'both') out.push('错支，分支选择必须设为共同');
    if (s.route !== 'both' && !st.scenes.slice(0, i).some((x) => x.game === 'fork')) out.push('缺少前置的共同分支选择');
    if (s.echo) {
      if (s.route !== 'both' || s.game === 'fork') out.push('选择回应只能放在共同的非分支场景');
      const src = st.scenes.findIndex((x) => x.id === s.echo.source);
      if (src < 0 || src >= i || st.scenes[src].game !== 'fork') out.push('回应的来源必须是前面的分支选择');
      if (!s.echo.first.trim() || !s.echo.second.trim() || s.echo.first.trim() === s.echo.second.trim()) out.push('请填写两段不同的单行回应');
    }
    return out;
  };
  ST.storyIssues = (story) => {
    const st = story || ST.story; const out = [];
    if (!st.title.trim()) out.push({ n: 0, m: '请填写主题名称' });
    if (!st.scenes.length) out.push({ n: 0, m: '请添加一个场景' });
    if (st.scenes.filter((s) => s.game === 'fork').length > 4) out.push({ n: 0, m: '共同分支超过上限' });
    st.scenes.forEach((s, i) => ST.sceneIssues(s, st).forEach((m) => out.push({ n: i + 1, m, id: s.id })));
    // each fork segment needs at least one exclusive scene on each route
    st.scenes.forEach((s, i) => {
      if (s.game !== 'fork') return;
      const seg = []; for (let j = i + 1; j < st.scenes.length && st.scenes[j].game !== 'fork'; j++) seg.push(st.scenes[j]);
      if (!seg.some((x) => x.route === 'first') || !seg.some((x) => x.route === 'second')) out.push({ n: i + 1, m: '路线冲突 · 分叉后两条路线各需要至少一场', id: s.id });
    });
    return out;
  };

  /* ---------- shared UI bits ---------- */
  ST.routePill = (r) => `<span class="studio-rt rt-${r}">${esc(ST.routeT(r))}</span>`;
  ST.gameIc = (k, s) => `<span class="studio-gic g-${k}">${P.icon(ST.game(k).ic, s || 18)}</span>`;
  ST.rerender = () => { const st = P.nav.stack(); P.nav.setState(st.length ? st[st.length - 1].state : 'normal'); };
  ST.offline = () => P.ui.offline().replace('显示的是上次缓存的内容', '修改先存在本机，联网后同步');

  /* delegated actions: data-sta="name" → ST.act.name(el, event); data-sti="name" on inputs → ST.inp.name(el) */
  ST.act = ST.act || {}; ST.inp = ST.inp || {};
  if (!ST.wired) {
    ST.wired = true;
    document.addEventListener('click', (e) => { const el = e.target.closest('[data-sta]'); if (!el || !ST.act[el.dataset.sta]) return; e.preventDefault(); e.stopPropagation(); ST.act[el.dataset.sta](el, e); }, true);
    document.addEventListener('input', (e) => { const el = e.target.closest('[data-sti]'); if (el && ST.inp[el.dataset.sti]) ST.inp[el.dataset.sti](el, e); });
  }

  if (!document.getElementById('studio-style')) {
    const s = document.createElement('style');
    s.id = 'studio-style';
    s.textContent = `
.studio{--st-a:#FF6F61;--st-b:#5FC2A4;--st-w:var(--orange,#FF9F0A);padding-bottom:120px}
.studio .group{background:var(--elev)}
.studio-rt{display:inline-flex;align-items:center;height:20px;padding:0 8px;border-radius:10px;font:600 11px/1 var(--sys);background:var(--raised);color:var(--ink2);flex:0 0 auto;white-space:nowrap}
.studio-rt.rt-first{background:rgba(255,111,97,.16);color:#FF8A7E}
.studio-rt.rt-second{background:rgba(95,194,164,.16);color:#7FD6BB}
.studio-gic{width:30px;height:30px;border-radius:8px;display:grid;place-items:center;background:var(--raised);color:var(--ink);flex:0 0 auto}
.studio-gic.g-fork{background:rgba(255,159,10,.18);color:#FFB340}
.studio-gic.g-kit{background:rgba(123,91,214,.22);color:#B9A4FF}
.studio-gic.g-field{background:rgba(95,194,164,.18);color:#7FD6BB}
.studio-hd{display:flex;align-items:center;gap:8px;margin:0 16px 4px;color:var(--ink2);font-size:13px;flex-wrap:wrap}
.studio-hd .dot{width:3px;height:3px;border-radius:50%;background:var(--ink3)}
.studio-sec{display:flex;align-items:baseline;justify-content:space-between;margin:24px 32px 7px;font-size:13px;color:var(--ink3)}
.studio-sec button{border:0;background:none;color:var(--accent);font:500 15px var(--sys);cursor:pointer;padding:0}
.studio-row{position:relative;display:flex;align-items:center;gap:12px;width:100%;min-height:60px;padding:10px 16px;border:0;background:none;color:inherit;text-align:left;font:inherit;cursor:pointer;box-sizing:border-box;transition:background .2s}
.studio-row:active{background:rgba(255,255,255,.06)}
.studio-row+.studio-row::before{content:"";position:absolute;top:0;left:58px;right:0;border-top:.5px solid var(--line)}
.studio-row .tx{flex:1;min-width:0}
.studio-row .tx b{display:flex;align-items:center;gap:6px;font:500 16px/22px var(--sys);color:var(--ink)}
.studio-row .tx b em{font-style:normal;color:var(--ink3);font-weight:400;font-variant-numeric:tabular-nums}
.studio-row .tx span{display:block;margin-top:2px;font:400 13px/18px var(--sys);color:var(--ink3);overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.studio-row .chev{color:var(--ink3);opacity:.6;flex:0 0 auto}
.studio-row .warn{color:var(--st-w);flex:0 0 auto}
.studio-row.sel{background:rgba(255,255,255,.06)}
.studio-row .del{border:0;background:none;color:var(--red);padding:0;cursor:pointer;display:grid;place-items:center;flex:0 0 auto}
.studio-row .mv{border:0;background:var(--raised);color:var(--ink);width:30px;height:30px;border-radius:15px;display:grid;place-items:center;cursor:pointer;flex:0 0 auto;padding:0}
.studio-row .mv[disabled]{opacity:.3}
.studio-list .studio-row{animation:studio-in .38s var(--spring) both}
@keyframes studio-in{from{opacity:0;transform:translateY(8px)}to{opacity:1;transform:none}}
@media (prefers-reduced-motion:reduce){.studio-list .studio-row,.studio-pv,.studio-node{animation:none!important;transition:none!important}}
.studio-banner{display:flex;align-items:flex-start;gap:10px;margin:8px 16px 0;padding:12px 14px;border-radius:16px;background:var(--elev);font-size:14px;line-height:20px;cursor:pointer;border:0;color:var(--ink);text-align:left;width:calc(100% - 32px);box-sizing:border-box}
.studio-banner.warn{background:rgba(255,159,10,.12);color:#FFC46B}
.studio-banner.ok{background:rgba(95,194,164,.12);color:#8FDCC3}
.studio-banner.bad{background:rgba(255,105,97,.12);color:#FF8A7E}
.studio-banner svg{flex:0 0 auto;margin-top:1px}
.studio-banner .tx{flex:1}.studio-banner .tx b{display:block;font-weight:600}
.studio-banner .tx span{display:block;color:inherit;opacity:.8;font-size:13px}
.studio-field{margin:0 16px;background:var(--elev);border-radius:20px;padding:12px 16px}
.studio-field+.studio-field{margin-top:10px}
.studio-field label{display:flex;justify-content:space-between;font:400 12px/16px var(--sys);color:var(--ink3);margin-bottom:6px}
.studio-field textarea,.studio-field input{display:block;box-sizing:border-box;width:100%;border:0;background:none;color:var(--ink);font:400 16px/22px var(--sys);outline:none;resize:none;padding:0;field-sizing:content;min-height:22px}
.studio-field textarea{min-height:66px}
.studio-field.err{box-shadow:inset 0 0 0 1px rgba(255,105,97,.6);background:#2A1714}
.studio-field .msg{margin-top:6px;font-size:12px;color:var(--red)}
.studio-field .cnt{font-variant-numeric:tabular-nums}
.studio-field.ro{opacity:.6;pointer-events:none}
.studio-rseg{display:flex;gap:6px;margin:0 16px;padding:3px;border-radius:999px;background:var(--fk-sys,rgba(118,104,88,.24))}
.studio-rseg button{flex:1;height:34px;border:0;border-radius:999px;background:none;color:var(--ink2);font:600 14px var(--sys);cursor:pointer;transition:background .3s var(--spring),color .2s}
.studio-rseg button.sel{background:#F2EBDF;color:#15110D}
.studio-rseg button[disabled]{opacity:.35;pointer-events:none}
.studio-cap{margin:7px 32px 0;font-size:13px;line-height:18px;color:var(--ink3)}
.studio-cap.bad{color:var(--red)}
.studio-dock{position:sticky;bottom:0;z-index:15;padding:14px 16px 30px;background:linear-gradient(transparent,var(--bg) 22px);display:flex;gap:10px}
.studio-dock .btn{flex:1}
.studio-tag{display:inline-flex;align-items:center;gap:4px;height:24px;padding:0 10px;border-radius:12px;background:var(--raised);font:500 12px/1 var(--sys);color:var(--ink2);border:0;cursor:pointer}
.studio-tags{display:flex;flex-wrap:wrap;gap:6px;margin:10px 16px 0}
.studio-empty-cta{margin:18px 16px 0}
/* kit editor */
.studio-kitpick{display:flex;align-items:center;gap:12px;margin:0 16px;padding:14px 16px;border-radius:20px;background:var(--elev);border:0;width:calc(100% - 32px);box-sizing:border-box;color:var(--ink);cursor:pointer;text-align:left;font:inherit}
.studio-kitpick .tx{flex:1}.studio-kitpick .tx b{display:block;font:600 17px/22px var(--sys)}.studio-kitpick .tx span{display:block;font-size:13px;color:var(--ink3)}
.studio-pv{margin:0 16px;border-radius:24px;padding:18px 16px 16px;background:linear-gradient(160deg,#2A221B,#1B1611);box-shadow:inset 0 0 0 .5px rgba(242,235,223,.10);transition:transform .4s var(--spring);animation:studio-pv .45s var(--spring) both}
@keyframes studio-pv{from{opacity:.4;transform:scale(.97)}to{opacity:1;transform:none}}
.studio-pv .k{display:flex;align-items:center;justify-content:space-between;font:600 11px/1 var(--sys);letter-spacing:.6px;color:var(--ink3);text-transform:uppercase}
.studio-pv h5{margin:10px 0 12px;font:600 17px/24px var(--sys);color:var(--ink)}
.studio-pv .opt{display:flex;align-items:center;gap:10px;width:100%;min-height:44px;margin-top:8px;padding:0 14px;border-radius:14px;border:0;background:rgba(242,235,223,.07);color:var(--ink);font:400 15px var(--sys);text-align:left;cursor:pointer;box-sizing:border-box;transition:transform .2s var(--spring),background .2s}
.studio-pv .opt:active{transform:scale(.98)}
.studio-pv .opt.sel{background:#F2EBDF;color:#15110D}
.studio-pv .opt .n{width:22px;height:22px;border-radius:11px;display:grid;place-items:center;background:rgba(242,235,223,.12);font-size:12px;font-variant-numeric:tabular-nums}
.studio-pv .opt.sel .n{background:#15110D;color:#F2EBDF}
.studio-pv .go{margin-top:14px;height:46px;font-size:16px}
.studio-pv .grid9{display:grid;grid-template-columns:repeat(3,1fr);gap:6px}
.studio-pv .grid9 button{aspect-ratio:1;border:0;border-radius:12px;background:rgba(242,235,223,.08);color:var(--ink);font:600 22px var(--sys);cursor:pointer;transition:transform .25s var(--spring),background .2s}
.studio-pv .grid9 button.sel{background:#F2EBDF;color:#15110D}
.studio-pv .big{display:grid;place-items:center;height:120px;border-radius:16px;background:rgba(242,235,223,.06);font:700 40px var(--sysd);font-variant-numeric:tabular-nums}
.studio-pv .two{display:grid;grid-template-columns:1fr 1fr;gap:8px}
.studio-pv .bin{border-radius:14px;padding:10px;min-height:70px;background:rgba(242,235,223,.05);font-size:13px;color:var(--ink2)}
.studio-pv .meter{display:flex;gap:4px;margin-top:8px}.studio-pv .meter i{flex:1;height:22px;border-radius:5px;background:rgba(242,235,223,.08)}.studio-pv .meter i.on{background:#FF6F61}
.studio-pv .note{margin-top:10px;font-size:12px;color:var(--ink3)}
.studio-pv.bad{background:#2A1714}
.studio-er{display:flex;align-items:center;gap:8px;min-height:50px;padding:6px 8px 6px 16px;position:relative}
.studio-er+.studio-er::before{content:"";position:absolute;top:0;left:16px;right:0;border-top:.5px solid var(--line)}
.studio-er .lab{width:56px;flex:0 0 auto;font-size:13px;color:var(--ink3)}
.studio-er input{flex:1;min-width:0;border:0;background:none;color:var(--ink);font:400 16px var(--sys);outline:none;padding:8px 0}
.studio-er input.err{color:var(--red)}
.studio-er .ok{width:30px;height:30px;border-radius:15px;border:1.5px solid var(--ink3);background:none;display:grid;place-items:center;cursor:pointer;color:transparent;flex:0 0 auto;padding:0;transition:background .25s var(--spring)}
.studio-er .ok.on{background:var(--green);border-color:var(--green);color:#15110D}
.studio-er .mini{height:30px;padding:0 10px;border-radius:15px;border:0;background:var(--raised);color:var(--ink);font:500 13px var(--sys);cursor:pointer;flex:0 0 auto}
.studio-er .ic{border:0;background:none;color:var(--ink2);padding:4px;cursor:pointer;display:grid;place-items:center;flex:0 0 auto}
.studio-er .ic.del{color:var(--red)}
.studio-add{display:flex;align-items:center;gap:8px;width:100%;min-height:48px;padding:0 16px;border:0;background:none;color:var(--accent);font:500 16px var(--sys);cursor:pointer;position:relative}
.studio-add::before{content:"";position:absolute;top:0;left:16px;right:0;border-top:.5px solid var(--line)}
.studio-add[disabled]{opacity:.35;pointer-events:none}
.studio-icons{display:grid;grid-template-columns:repeat(5,1fr);gap:8px;padding:12px 16px}
.studio-icons button{aspect-ratio:1;border:0;border-radius:14px;background:var(--raised);color:var(--ink);font:400 22px var(--sys);cursor:pointer;display:grid;place-items:center;transition:transform .25s var(--spring)}
.studio-icons button.sel{background:#F2EBDF;color:#15110D;transform:scale(1.04)}
.studio-kgrid{display:grid;grid-template-columns:repeat(2,1fr);gap:8px;padding:0 16px}
.studio-kgrid button{display:flex;align-items:center;gap:8px;min-height:48px;padding:0 12px;border:0;border-radius:14px;background:var(--elev);color:var(--ink);font:500 15px var(--sys);text-align:left;cursor:pointer}
.studio-kgrid button.sel{box-shadow:inset 0 0 0 2px #F2EBDF}
.studio-kgrid button .ck{margin-left:auto;color:var(--green)}
/* branch map */
.studio-map{position:relative;margin:0 16px;height:420px;border-radius:24px;background:radial-gradient(circle at 1px 1px,rgba(242,235,223,.10) 1px,transparent 1.2px) 0 0/22px 22px,var(--surface2,#1B1611);overflow:hidden;touch-action:none;cursor:grab;box-shadow:inset 0 0 0 .5px var(--line)}
.studio-map.grab{cursor:grabbing}
.studio-map .cv{position:absolute;left:0;top:0;transform-origin:0 0;transition:transform .35s var(--spring)}
.studio-map.grab .cv{transition:none}
.studio-map svg{position:absolute;left:0;top:0;overflow:visible;pointer-events:none}
.studio-map svg path{fill:none;stroke-width:2.4;stroke-linecap:round}
.studio-map svg path.e-both{stroke:rgba(242,235,223,.38)}
.studio-map svg path.e-first{stroke:#FF6F61}
.studio-map svg path.e-second{stroke:#5FC2A4}
.studio-map svg path.dim{opacity:.12}
.studio-map svg path.draft{stroke:#F2EBDF;stroke-dasharray:6 6}
.studio-node{position:absolute;width:132px;min-height:58px;box-sizing:border-box;padding:8px 10px;border-radius:16px;background:#2E261F;border:0;color:var(--ink);text-align:left;cursor:pointer;font:inherit;box-shadow:0 6px 16px rgba(0,0,0,.35),inset 0 0 0 .5px rgba(242,235,223,.14);transition:transform .3s var(--spring),box-shadow .2s,opacity .25s;animation:studio-in .4s var(--spring) both}
.studio-node:active{transform:scale(.96)}
.studio-node b{display:flex;align-items:center;gap:5px;font:600 13px/18px var(--sys)}
.studio-node span{display:block;margin-top:3px;font:400 11px/15px var(--sys);color:var(--ink3);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.studio-node.rt-first{box-shadow:0 6px 16px rgba(0,0,0,.35),inset 0 0 0 1.5px rgba(255,111,97,.7)}
.studio-node.rt-second{box-shadow:0 6px 16px rgba(0,0,0,.35),inset 0 0 0 1.5px rgba(95,194,164,.7)}
.studio-node.sel{transform:scale(1.06);box-shadow:0 0 0 3px #F2EBDF,0 10px 24px rgba(0,0,0,.5)}
.studio-node.dim{opacity:.25}
.studio-node.bad::after{content:"!";position:absolute;top:-7px;right:-7px;width:20px;height:20px;border-radius:10px;background:var(--orange,#FF9F0A);color:#15110D;font:700 13px/20px var(--sys);text-align:center}
.studio-node.unreach{opacity:.55;border:1.5px dashed rgba(242,235,223,.4)}
.studio-node.src{box-shadow:0 0 0 3px #FF9F0A}
.studio-mapbar{display:flex;align-items:center;justify-content:space-between;margin:10px 16px 0}
.studio-mapbar .studio-legend{margin:0 0 0 16px}
.studio-mapctl{display:flex;gap:8px}
.studio-mapctl button{width:40px;height:40px;border-radius:20px;border:0;background:rgba(46,38,31,.82);backdrop-filter:blur(16px);-webkit-backdrop-filter:blur(16px);color:var(--ink);display:grid;place-items:center;cursor:pointer;box-shadow:inset 0 0 0 .5px rgba(242,235,223,.16);transition:transform .2s var(--spring)}
.studio-mapctl button:active{transform:scale(.9)}
.studio-zoom{position:absolute;left:12px;bottom:12px;z-index:3;font:600 12px var(--sys);color:var(--ink3);font-variant-numeric:tabular-nums}
.studio-legend{display:flex;gap:12px;margin:10px 32px 0;font-size:12px;color:var(--ink3)}
.studio-legend i{display:inline-block;width:14px;height:3px;border-radius:2px;margin-right:5px;vertical-align:middle}
.studio-insp{margin:12px 16px 0;padding:14px 16px;border-radius:20px;background:var(--elev)}
.studio-insp .hd{display:flex;align-items:center;gap:10px}
.studio-insp .hd .tx{flex:1;min-width:0}.studio-insp .hd b{display:block;font:600 16px/22px var(--sys)}.studio-insp .hd span{display:block;font-size:13px;color:var(--ink3)}
.studio-insp .studio-rseg{margin:12px 0 0}
.studio-insp .acts{display:flex;gap:8px;margin-top:12px;flex-wrap:wrap}
.studio-insp .acts .btn{flex:1;min-width:90px}
.studio-path{font:600 15px/22px var(--sys);font-variant-numeric:tabular-nums;color:var(--ink);word-break:break-all}
.studio-met{display:grid;grid-template-columns:repeat(3,1fr);margin:0 16px;padding:14px 0;border-radius:20px;background:var(--elev)}
.studio-met div{padding:0 14px}.studio-met div+div{box-shadow:inset .5px 0 0 var(--line)}
.studio-met b{display:block;font:700 24px/30px var(--sysd);font-variant-numeric:tabular-nums}
.studio-met span{font-size:12px;color:var(--ink3)}
/* site puzzle */
.studio-ans{display:flex;flex-wrap:wrap;gap:8px;padding:12px 16px}
.studio-ans .studio-tag{height:30px;font-size:14px;color:var(--ink)}
.studio-ans .studio-tag button{border:0;background:none;color:var(--ink3);padding:0;margin-left:2px;cursor:pointer;display:grid}
.studio-evi{counter-reset:ev;padding:4px 0}
.studio-try{display:flex;gap:8px;margin-top:10px}
.studio-try input{flex:1;min-width:0;height:44px;border-radius:22px;border:0;background:rgba(242,235,223,.08);color:var(--ink);padding:0 16px;font:400 16px var(--sys);outline:none}
.studio-try .btn{width:auto;height:44px;padding:0 18px}
.studio-verdict{margin-top:10px;padding:10px 12px;border-radius:12px;font-size:14px;animation:studio-pv .4s var(--spring) both}
.studio-verdict.ok{background:rgba(95,194,164,.14);color:#8FDCC3}.studio-verdict.bad{background:rgba(255,105,97,.14);color:#FF8A7E}
.studio-lock{display:flex;align-items:center;gap:6px;margin:7px 32px 0;font-size:12px;color:var(--ink3)}
`;
    document.head.appendChild(s);
  }
})(window.Proto);
