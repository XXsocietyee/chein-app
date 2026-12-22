/* studio · lane H1 (wave-1224) — shared kit for the 主题工作室 pages: studio-home, studio-idea, studio-new,
   studio-directory. Dark player palette (the one palette from owner-1219g), 16 pt margins, A1 lists.
   Sample content is invented for review ("旧邮局的信" etc.); nothing here comes from the app's story files.
   Scoped classes: .sth-*. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const I = P.icon;
  const at = (o) => P.ui.attrs(o);
  const S = (P.studioH1 = P.studioH1 || {});

  Object.assign(P.icons, {
    'sth-wand': '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" d="M4 20 15 9M13.5 4.5v2.5M19.5 10.5H17M17.8 6.2l-1.7 1.7M9.5 6.2 11 7.7"/><path fill="currentColor" d="m15 9 1.6-1.6 0 0L15 9z"/>',
    'sth-grid': '<rect x="4" y="4" width="7" height="7" rx="2" fill="none" stroke="currentColor" stroke-width="1.9"/><rect x="13" y="4" width="7" height="7" rx="2" fill="none" stroke="currentColor" stroke-width="1.9"/><rect x="4" y="13" width="7" height="7" rx="2" fill="none" stroke="currentColor" stroke-width="1.9"/><path stroke="currentColor" stroke-width="1.9" stroke-linecap="round" d="M16.5 13.5v6M13.5 16.5h6"/>',
    'sth-globe': '<circle cx="12" cy="12" r="8.5" fill="none" stroke="currentColor" stroke-width="1.8"/><path fill="none" stroke="currentColor" stroke-width="1.6" d="M3.5 12h17M12 3.5c2.6 2.6 3.6 5.4 3.6 8.5s-1 5.9-3.6 8.5M12 3.5C9.4 6.1 8.4 8.9 8.4 12s1 5.9 3.6 8.5"/>',
    'sth-branch': '<circle cx="6" cy="5.5" r="2.2" fill="none" stroke="currentColor" stroke-width="1.8"/><circle cx="6" cy="18.5" r="2.2" fill="none" stroke="currentColor" stroke-width="1.8"/><circle cx="18" cy="9" r="2.2" fill="none" stroke="currentColor" stroke-width="1.8"/><path fill="none" stroke="currentColor" stroke-width="1.8" d="M6 7.7v8.6M18 11.2c0 3.3-3 4.3-6 4.6-2.6.3-4.6 1-6 2.5"/>',
    'sth-doc': '<path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" d="M6.5 3.5h7l4 4v13h-11z"/><path fill="none" stroke="currentColor" stroke-width="1.8" d="M13.5 3.5v4h4M9 12h6M9 15.5h6"/>',
    'sth-import': '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" d="M12 4v10m-4-4 4 4 4-4M5 15v3.5A1.5 1.5 0 0 0 6.5 20h11a1.5 1.5 0 0 0 1.5-1.5V15"/>',
    'sth-export': '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" d="M12 15V4M8 8l4-4 4 4M5 13v5.5A1.5 1.5 0 0 0 6.5 20h11a1.5 1.5 0 0 0 1.5-1.5V13"/>',
    'sth-flag': '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" d="M6 21V4m0 1h10l-2 4 2 4H6"/>',
    'sth-hourglass': '<path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" d="M7 3.5h10M7 20.5h10M8 3.5c0 4.5 8 5 8 8.5s-8 4-8 8.5M16 3.5c0 4.5-8 5-8 8.5s8 4 8 8.5"/>',
    'sth-cloud': '<path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" d="M7.5 18.5h9.5a4 4 0 0 0 .4-8 5.5 5.5 0 0 0-10.6-1.2A4.6 4.6 0 0 0 7.5 18.5z"/>',
    'sth-copy': '<rect x="8" y="8" width="11.5" height="12" rx="2.2" fill="none" stroke="currentColor" stroke-width="1.8"/><path fill="none" stroke="currentColor" stroke-width="1.8" d="M15.5 8V5.7A1.7 1.7 0 0 0 13.8 4H6.2a1.7 1.7 0 0 0-1.7 1.7v8.6A1.7 1.7 0 0 0 6.2 16H8"/>',
    'sth-history': '<path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" d="M4.5 12a7.5 7.5 0 1 0 2.2-5.3M4.5 4.5v3.5H8M12 8v4.3l3 1.8"/>',
    'sth-shield': '<path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" d="M12 3.2 5 5.8v5.6c0 4.3 2.9 8 7 9.4 4.1-1.4 7-5.1 7-9.4V5.8z"/>',
  });

  /* ---------- vocabulary from the studio model (labels only) ---------- */
  // StudioStory.Style
  S.STYLES = [['paper', '纸笺'], ['cyber', '霓虹'], ['stardust', '星尘'], ['survival', '生存']];
  S.styleName = (k) => (S.STYLES.find((s) => s[0] === k) || S.STYLES[0])[1];
  // StudioStory.Game.label
  S.GAMES = [
    ['quiz', '单选', 'check'], ['order', '排序', 'filter'], ['find', '找物', 'search'], ['scratch', '刮卡', 'sparkle'],
    ['fork', '分支选择', 'sth-branch'], ['shake', '摇动或点按', 'phone'], ['partners', '同屏合作', 'people'],
    ['field', '场景互动', 'camera'], ['kit', '玩法库', 'sth-grid']];
  S.gameName = (k) => (S.GAMES.find((g) => g[0] === k) || ['', k])[1];
  // StudioStory.Route
  S.ROUTE = { both: '共同', first: '路线一', second: '路线二' };

  /* ---------- generated cover (no images: one tile per style, serif glyph) ---------- */
  S.cover = (title, style, o) => {
    const z = (o && o.z) || 56; const r = (o && o.r) || Math.round(z * 0.22);
    const g = String(title || '题').replace(/[《》「」\s]/g, '').charAt(0) || '题';
    return `<span class="sth-cv sth-cv-${esc(style || 'paper')}${o && o.cls ? ' ' + o.cls : ''}" style="--z:${z}px;--r:${r}px" aria-hidden="true"><i>${esc(g)}</i></span>`;
  };

  /* ---------- invented sample content (review only) ---------- */
  S.drafts = [
    { id: 'd1', title: '旧邮局的信', style: 'paper', scenes: 6, routes: 2, games: ['quiz', 'fork', 'find', 'order', 'partners', 'scratch'], edited: '今天 09:12', versions: [{ v: 2, current: true }, { v: 1 }], diff: '新增 1 · 修改 2', resume: true },
    { id: 'd2', title: '钟楼停摆', style: 'cyber', scenes: 4, routes: 1, games: ['order', 'shake', 'quiz', 'scratch'], edited: '昨天 21:40', versions: [{ v: 1, current: true }], issue: '第 3 场 · 请填写刮开的内容' },
    { id: 'd3', title: '夜航灯塔', style: 'stardust', scenes: 5, routes: 2, games: ['fork', 'find', 'field', 'quiz', 'order'], edited: '12月18日', versions: [], source: '江边风筝 · 第 4 版' },
  ];
  S.review = [
    { id: 'r1', title: '旧邮局的信', style: 'paper', v: 1, status: 'pending', at: '12月20日 18:02' },
    { id: 'r2', title: '雨巷借伞', style: 'survival', v: 2, status: 'rejected', at: '12月17日', reason: '第 4 场的地点需要写明开放时间' },
    { id: 'r3', title: '雨巷借伞', style: 'survival', v: 1, status: 'withdrawn', at: '12月12日' },
  ];
  S.REVIEW = { pending: ['待审核', 'warn'], rejected: ['已退回', 'bad'], withdrawn: ['已撤回', 'off'], approved: ['审核通过', 'ok'] };
  S.published = [
    { id: 'p1', title: '雨巷借伞', style: 'survival', v: 3, def: true, listed: true, rooms: 12, done: '58%', scenes: 7 },
    { id: 'p2', title: '老街照相馆', style: 'paper', v: 1, def: true, listed: false, rooms: 0, done: '—', scenes: 4 },
  ];
  S.season = {
    week: '12月21日 – 27日',
    sites: [
      { id: 's1', scene: 2, label: '街角邮筒', story: '旧邮局的信', state: 'open' },
      { id: 's2', scene: 5, label: '钟楼台阶', story: '钟楼停摆', state: 'applied', rank: 3 },
      { id: 's3', scene: 1, label: '雨巷口', story: '雨巷借伞', state: 'open' },
    ],
    records: [
      { id: 'h1', date: '12月14日 20:31', label: '雨巷口', rank: 1, appeal: null },
      { id: 'h2', date: '12月9日 15:06', label: '照相馆橱窗', rank: 4, appeal: 'pending' },
      { id: 'h3', date: '12月2日 11:48', label: '老街牌坊', rank: 2, appeal: 'dismissed' },
    ],
  };
  S.APPEAL = { pending: ['异议待人工复核', 'warn'], upheld: ['异议成立，原始次序不变', 'ok'], dismissed: ['异议未成立', 'off'] };
  S.directory = [
    { id: 'w1', title: '夜市寻味记', style: 'survival', v: 2, scenes: 5, region: '上海' },
    { id: 'w2', title: '江边风筝', style: 'stardust', v: 4, scenes: 8, region: '全国' },
    { id: 'w3', title: '图书馆的第七层', style: 'paper', v: 1, scenes: 3, region: '上海', source: '旧书摊 · 第 2 版' },
    { id: 'w4', title: '霓虹洗衣店', style: 'cyber', v: 3, scenes: 6, region: '全国' },
  ];
  S.directoryMore = [
    { id: 'w5', title: '早班渡轮', style: 'stardust', v: 1, scenes: 4, region: '全国' },
    { id: 'w6', title: '旧书摊', style: 'paper', v: 2, scenes: 5, region: '上海' },
  ];
  S.CITIES = [['全国', ''], ['上海', '310000'], ['北京', '110000'], ['杭州', '330100'], ['成都', '510100'], ['广州', '440100'], ['西安', '610100']];
  S.REPORT = [['UNSAFE_SITE', '地点安全风险'], ['INAPPROPRIATE', '内容不当'], ['PRIVACY', '隐私风险'], ['RIGHTS', '权利争议'], ['BROKEN', '无法游玩']];
  S.REPORT_STATUS = { pending: ['待独立复核', 'warn'], dismissed: ['已驳回', 'off'], revoked: ['已撤销该版公开许可', 'bad'], stale: ['原发行已失效，已归档', 'off'] };

  /* ---------- small builders ---------- */
  S.dot = (word, tone) => `<span class="sth-dot ${tone || 'ok'}"><i></i>${esc(word)}</span>`;
  S.sec = (title, o) => `<div class="sth-sec"><h2>${esc(title)}</h2>${o && o.more ? `<button class="sth-more"${at(o.more)}>${esc(o.moreLabel || '全部')}${I('chev', 13)}</button>` : ''}</div>`;
  S.row = (r) => {
    const lead = r.cover ? S.cover(r.cover[0], r.cover[1], { z: 52 }) : r.icon ? `<span class="sth-li" style="--t:${r.tint || 'var(--raised)'}">${I(r.icon, 18)}</span>` : '';
    const trail = r.toggle != null ? `<button class="toggle${r.toggle ? ' on' : ''}" data-toggle aria-label="${esc(r.plain || r.title)}"></button>`
      : `${r.value != null ? `<span class="v">${r.value}</span>` : ''}${r.btn ? `<button class="sth-pillbtn${r.btn.off ? ' off' : ''}"${at(r.btn.on)}>${esc(r.btn.t)}</button>` : ''}${r.chev === false || r.btn ? '' : I('chev', 13).replace('<svg', '<svg class="cv"')}`;
    return `<div class="sth-row${r.ds ? ' ds' : ''}${r.dim ? ' dim' : ''}${r.on ? '' : ' st'}"${at(r.on)}${r.label ? ` aria-label="${esc(r.label)}"` : ''}>${lead}<div class="tx"><b>${r.title}</b>${r.sub ? `<span>${r.sub}</span>` : ''}${r.sub2 ? `<span class="s2">${r.sub2}</span>` : ''}</div>${trail}</div>`;
  };
  S.list = (rows, o) => `${o && o.title ? `<div class="sth-gt">${esc(o.title)}</div>` : ''}<div class="sth-list">${rows.map(S.row).join('')}</div>${o && o.foot ? `<div class="sth-gf">${o.foot}</div>` : ''}`;
  S.cuv = (o) => `<div class="sth-cuv"><span class="sy">${I(o.icon || 'tray', 30)}</span><b>${esc(o.title)}</b>${o.detail ? `<p>${esc(o.detail)}</p>` : ''}${o.action ? `<button class="btn ${o.action.primary === false ? 'secondary' : 'primary'} small"${at(o.action.on || { state: 'normal' })}>${esc(o.action.label)}</button>` : ''}${o.alt ? `<button class="sth-link"${at(o.alt.on)}>${esc(o.alt.label)}</button>` : ''}</div>`;
  S.banner = (icon, text, tone) => `<div class="sth-banner ${tone || ''}">${I(icon, 16)}<span>${esc(text)}</span></div>`;
  S.skel = (n) => `<div class="sth-list">${'<div class="sth-row st"><span class="sk" style="width:52px;height:52px;border-radius:12px;flex:none"></span><div class="tx"><span class="sk" style="display:block;height:15px;width:58%"></span><span class="sk" style="display:block;height:12px;width:38%;margin-top:8px"></span></div></div>'.repeat(n || 3)}</div>`;
  S.head = (title, close) => (P.ui.sheetHead ? P.ui.sheetHead(title, close === undefined ? false : close) : `<h4>${esc(title)}</h4>`);
  S.dock = (pri, sec) => `<div class="sth-dock">${pri}${sec || ''}</div>`;

  const css = document.createElement('style');
  css.id = 'studio-h1';
  css.textContent = `
.sth-cv{position:relative;flex:none;display:inline-grid;place-items:center;width:var(--z);height:var(--z);border-radius:var(--r);overflow:hidden;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.08)}
.sth-cv i{opacity:1!important;color:inherit!important;font:900 calc(var(--z) * .5)/1 var(--a1-serif,"Songti SC",serif);font-style:normal;position:relative}
.sth-cv-paper{background:radial-gradient(120% 90% at 80% 10%,#F6EBD6,#E6D3B3);color:#B8281F}
.sth-cv-paper::after{content:"";position:absolute;inset:auto 0 0 0;height:30%;background:repeating-linear-gradient(0deg,rgba(120,80,40,.10) 0 1px,transparent 1px 5px)}
.sth-cv-cyber{background:linear-gradient(140deg,#1A1440,#3A0F4A 55%,#0E3A52);color:#FF5FD2;text-shadow:0 0 10px rgba(255,95,210,.8)}
.sth-cv-stardust{background:radial-gradient(1px 1px at 20% 30%,#fff 50%,transparent 51%),radial-gradient(1px 1px at 70% 20%,#fff 50%,transparent 51%),radial-gradient(1.5px 1.5px at 40% 75%,#fff 50%,transparent 51%),radial-gradient(1px 1px at 85% 65%,#fff 50%,transparent 51%),linear-gradient(170deg,#121A3A,#2B2350);color:#E9E2FF}
.sth-cv-survival{background:radial-gradient(90% 70% at 50% 110%,#E0662A,#5A2412 60%,#24140E);color:#FFD9B0}
.sth-sec{display:flex;align-items:baseline;justify-content:space-between;gap:12px;margin:28px 16px 12px}
.sth-sec h2{margin:0;font:700 22px/28px var(--sysd);color:var(--ink)}
.sth-more{display:inline-flex;align-items:center;gap:3px;border:0;background:none;padding:0;color:var(--ink2);font:500 15px var(--sys);cursor:pointer}
.sth-gt{margin:24px 32px 8px;font:400 13px/18px var(--sys);color:var(--ink3)}
.sth-gf{margin:8px 32px 0;font:400 13px/18px var(--sys);color:var(--ink3)}
.sth-list{margin:0 16px;background:var(--a1-card,var(--elev));border-radius:20px;overflow:hidden}
.sth-row{position:relative;display:flex;align-items:center;gap:14px;min-height:56px;padding:10px 16px;cursor:pointer;transition:background .15s}
.sth-row.st{cursor:default}
.sth-row:not(.st):active{background:var(--raised)}
.sth-row+.sth-row::before{content:"";position:absolute;top:0;right:0;left:16px;border-top:.5px solid var(--line)}
.sth-row:has(.sth-cv)+.sth-row::before,.sth-row:has(.sth-li)+.sth-row::before{left:66px}
.sth-row:has(.sth-cv)+.sth-row:has(.sth-cv)::before{left:82px}
.sth-row .tx{flex:1;min-width:0}
.sth-row .tx b{display:block;font:400 17px/22px var(--sys);color:var(--ink)}
.sth-row .tx span{display:block;margin-top:2px;font:400 14px/19px var(--sys);color:var(--ink2)}
.sth-row .tx span.s2{font-size:13px;color:var(--ink3)}
.sth-row .v{flex:none;font:400 15px var(--sys);color:var(--ink2);font-variant-numeric:tabular-nums}
.sth-row .cv{flex:none;color:var(--ink3);opacity:.7}
.sth-row.ds .tx b{color:#FF6961}
.sth-row.dim{opacity:.55}
.sth-li{flex:none;width:32px;height:32px;border-radius:9px;display:grid;place-items:center;background:var(--t);color:#fff}
.sth-dot{display:inline-flex;align-items:center;gap:6px;font:500 14px var(--sys);white-space:nowrap}
.sth-dot i{width:7px;height:7px;border-radius:50%;background:currentColor}
.sth-dot.ok{color:var(--jade,#5FC2A4)}.sth-dot.warn{color:var(--warn,#F0A24A)}.sth-dot.bad{color:#FF6961}.sth-dot.off{color:var(--ink3)}
.sth-pillbtn{flex:none;height:32px;padding:0 14px;border:0;border-radius:16px;background:var(--raised);color:var(--ink);font:600 14px var(--sys);cursor:pointer;transition:transform .2s var(--spring)}
.sth-pillbtn:active{transform:scale(.94)}
.sth-pillbtn.off{opacity:.45;pointer-events:none}
.sth-cuv{display:flex;flex-direction:column;align-items:center;text-align:center;gap:8px;padding:48px 32px}
.sth-cuv .sy{width:64px;height:64px;border-radius:50%;display:grid;place-items:center;background:var(--raised);color:var(--ink2);margin-bottom:6px}
.sth-cuv b{font:600 20px/1.3 var(--sysd);color:var(--ink)}
.sth-cuv p{margin:0;font:400 15px/1.4 var(--sys);color:var(--ink2)}
.sth-cuv .btn{margin-top:10px}
.sth-link{border:0;background:none;padding:6px;color:var(--link,#FF6F61);font:500 15px var(--sys);cursor:pointer}
.sth-banner{display:flex;align-items:center;gap:8px;margin:0 16px 12px;padding:10px 14px;border-radius:14px;background:var(--raised);color:var(--ink2);font:400 14px/1.35 var(--sys)}
.sth-banner svg{flex:none}
.sth-banner.warn{color:var(--warn,#F0A24A)}.sth-banner.bad{color:#FF6961}.sth-banner.ok{color:var(--jade,#5FC2A4)}
.sth-chips{display:flex;flex-wrap:wrap;gap:6px}
.sth-chip{display:inline-flex;align-items:center;gap:5px;height:26px;padding:0 10px;border-radius:13px;background:var(--raised);color:var(--ink2);font:500 12px var(--sys)}
.sth-chip svg{width:13px;height:13px}
.sth-dock{position:sticky;bottom:0;z-index:5;display:flex;flex-direction:column;gap:10px;padding:16px 16px 30px;background:linear-gradient(transparent,var(--bg) 22px)}
.sth-dock .btn{width:100%}
.sth-pad{padding:0 16px}
.sth-fk{display:flex;flex-direction:column;gap:12px}
.sth-sp{height:24px}
.sheet .sth-list{margin:0}
.sheet .sth-gt{margin:20px 16px 8px}
.sheet .sth-gf{margin:8px 16px 0}
@keyframes sth-in{from{opacity:0;transform:translateY(10px) scale(.98)}to{opacity:1;transform:none}}
.sth-in{animation:sth-in .45s var(--spring) both}
#phone.reduce-motion .sth-in{animation:none}
@media (prefers-reduced-motion:reduce){.sth-in{animation:none}}
`;
  document.head.appendChild(css);

  // dark player canvas + large-title metrics of the A1 roots
  if (P.a1 && P.a1.ids) ['studio-home', 'studio-idea', 'studio-new', 'studio-directory'].forEach((id) => { if (P.a1.ids.indexOf(id) < 0) P.a1.ids.push(id); });
  Object.assign(P.stateNames, {
    'tab-review': '审核中', 'tab-published': '已发布', 'tab-seasons': '赛季', unreadable: '本机草稿无法读取', 'import-failed': '导入失败',
    analyzing: '分析中', suggested: '已建议', 'suggested-rules': '规则建议', preview: '故事预览', 'preview-error': '预览校验失败', adopted: '已创建草稿', typing: '输入中', 'input-error': '输入有误',
    'step-play': '1 · 玩法', 'step-route': '2 · 路线', 'step-title': '3 · 名字和封面', creating: '创建中', 'save-failed': '保存失败', adapt: '只用玩法和路线',
    'page-empty': '本页无适用作品', 'catalog-mismatch': '玩法目录不一致', 'signing-unavailable': '暂不能开局', 'not-leader': '非队长', launching: '开局中', more: '已加载更多',
  });
})(window.Proto);
