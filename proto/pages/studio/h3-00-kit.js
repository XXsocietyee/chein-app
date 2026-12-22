/* studio · H3 kit (wave-1224) — shared styles, invented sample story and page parents for the theme-studio pages
   版本 (studio-revision, studio-revision-compare), 本机试玩 (studio-trial, studio-trial-summary), 通关 (studio-completion-end,
   studio-completion) and 节奏与性能 (studio-performance).
   Structure and behaviour are read from App/Studio*.swift on feature/questify-city-play-1220; every piece of story
   content here is invented sample text (《旧邮局的信》) — nothing is taken from Resources/StudioStories. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const H = (P.sth3 = P.sth3 || {});

  /* ---------------- invented sample story ---------------- */
  H.STORY = '旧邮局的信';
  // n = 场次, key = 唯一标识, route: 共同 / 路线一 / 路线二, game = 玩法, coop = 双席合作
  H.STATIONS = [
    { key: 's1', n: 1, name: '门前邮筒', game: '观察', route: '共同', coop: false, place: '邮局正门', prompt: '邮筒侧面贴着一张褪色的寄件单。找到上面的寄件编号。' },
    { key: 's2', n: 2, name: '分拣台', game: '排序', route: '共同', coop: true, place: '一楼大厅', prompt: '五封信的邮戳日期都不一样。和搭档各看一半，把它们按时间排好。' },
    { key: 's3', n: 3, name: '钟楼时刻', game: '拨盘', route: '共同', coop: false, place: '钟楼下', prompt: '钟面停在一个奇怪的时刻。把拨盘转到信里写的那个时间。' },
    { key: 's4', n: 4, name: '档案柜', game: '分支选择', route: '共同', coop: false, place: '二楼走廊', prompt: '两只抽屉各放着半封回信。只能打开其中一只。' },
    { key: 's5a', n: 5, name: '河边小屋', game: '寻物', route: '路线一', coop: true, place: '河堤步道', prompt: '小屋门口挂着一串钥匙。数一数有几把是铜色的。' },
    { key: 's5b', n: 5, name: '旧电报室', game: '听音', route: '路线二', coop: false, place: '邮局后院', prompt: '收音机里反复播着一段长短音。记下它重复的次数。' },
    { key: 's6', n: 6, name: '回信', game: '终章', route: '共同', coop: false, place: '邮局正门', prompt: '把一路收集的字句拼成一封回信，投进最初那只邮筒。' },
  ];
  H.TOTAL = 6;
  // the route a single run walks (路线一)
  H.RUN = ['s1', 's2', 's3', 's4', 's5a', 's6'];
  H.byKey = (k) => H.STATIONS.find((s) => s.key === k);

  H.VERSIONS = [
    { v: 4, at: '12-20 21:40', scenes: 7, routes: 2, current: true, bookmark: 3 },
    { v: 3, at: '12-18 19:12', scenes: 6, routes: 2, bookmark: 0, done: true },
    { v: 2, at: '12-15 22:30', scenes: 6, routes: 1, repair: '第 3 场缺少作答格式' },
    { v: 1, at: '12-12 20:05', scenes: 5, routes: 1 },
  ];
  // what changed between frozen versions (by station key): modified / added / removed / moved
  H.DIFF = {
    '3-4': { s2: 'modified', s3: 'modified', s5b: 'added', s4: 'moved' },
    '2-4': { s2: 'modified', s3: 'modified', s5a: 'added', s5b: 'added' },
    '1-4': { s1: 'modified', s2: 'modified', s3: 'added', s4: 'added', s5a: 'added', s5b: 'added' },
    '3-draft': { s2: 'modified', s6: 'modified', s4: 'moved' },
  };
  // fields per station in each version (only what the studio compares: 玩法 · 路线 · 场所 · 文案)
  H.FIELD_DIFF = {
    s2: [['文案', '已修改', '五封信 → 和搭档各看一半'], ['双席合作', '关', '开']],
    s3: [['玩法', '输入数字', '拨盘']],
    s4: [['顺序', '第 5 场', '第 4 场']],
    s5b: [['新增', '—', '旧电报室 · 路线二']],
    s5a: [['新增', '—', '河边小屋 · 路线一']],
    s6: [['文案', '已修改', '收尾一句']],
    s1: [['场所', '邮局侧门', '邮局正门']],
  };
  H.DIFF_LABEL = { modified: '修改', added: '新增', removed: '移除', moved: '移动' };

  /* ---------------- parents (the studio entry belongs to another lane; fall back to 我的项目 until it lands) ---------------- */
  const studioRoot = () => (P.pages['studio-home'] ? 'studio-home' : 'my-projects');
  const def = (id, fn) => Object.defineProperty(P.parents, id, { get: fn, enumerable: true, configurable: true });
  def('studio-revision', studioRoot);
  def('studio-completion', studioRoot);
  P.parents['studio-revision-compare'] = 'studio-revision';
  P.parents['studio-trial'] = 'studio-revision';
  P.parents['studio-trial-summary'] = 'studio-revision';
  P.parents['studio-performance'] = 'studio-revision';
  P.parents['studio-completion-end'] = 'studio-trial';
  Object.assign(P.entryLabels, {
    'studio-revision': ['主题工作室 · 作品 · 版本', 'Studio · project · Versions'],
    'studio-trial': ['版本 · ▶ 试玩', 'Versions · ▶ Trial'],
    'studio-completion-end': ['试玩 · 最后一场完成', 'Trial · last station solved'],
    'studio-completion': ['主题工作室 · 通关凭证', 'Studio · Completion cards'],
  });

  /* ---------------- review panel: new · pending ---------------- */
  P.review = P.review || {};
  if (P.reviewBets) {
    P.reviewBets.studio = P.reviewBets.studio || { zh: '主题工作室', en: 'Theme studio' };
    if (Array.isArray(P.reviewBetOrder) && !P.reviewBetOrder.includes('studio')) P.reviewBetOrder.push('studio');
  }
  H.review = (id, note) => { P.review[id] = { kind: 'new', status: 'pending', date: '12-24', bet: P.reviewBets ? 'studio' : undefined, note: 'wave-1224 H3：' + note }; };

  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, {
    frozen: '已冻结新版', restored: '已恢复版本', repair: '版本需修正', submitted: '已追加送审', 'pending-verify': '送审结果待核实',
    conflict: '版本已变化', 'rate-limited': '操作过于频繁', identical: '内容完全相同', 'version-limit': '已达 6 版上限',
    solved: '本场已解', wrong: '答错', branch: '分支选择', far: '不在站点附近', 'permission-denied': '定位权限关闭',
    'bookmark-failed': '书签保存失败', finished: '故事结束', solo: '本机独自试演', saving: '保存中', saved: '已回读确认',
    'save-failed': '保存未确认', 'share-ready': '分享链接已生成', revoked: '已撤回链接', removed: '已删除凭证', unconfirmed: '结果未确认',
    collecting: '证据收集中', none: '尚未收集', pass: '审核通过', fail: '未通过', background: '应用在后台', invalid: '版本信息无效',
    'meter-idle': '计量 · 未开始', 'meter-active': '计量中', 'meter-paused': '计量暂停', 'meter-stopped': '计量结束', 'meter-failed': '采样失败',
    'only-one': '只有一个版本',
  });

  Object.assign(P.icons, {
    'sth3-snow': '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" d="M12 3v18M4.2 7.5l15.6 9M4.2 16.5l15.6-9M9.5 4.5 12 7l2.5-2.5M9.5 19.5 12 17l2.5 2.5"/>',
    'sth3-compare': '<rect x="3.5" y="4" width="7" height="16" rx="2" fill="none" stroke="currentColor" stroke-width="1.9"/><rect x="13.5" y="4" width="7" height="16" rx="2" fill="none" stroke="currentColor" stroke-width="1.9"/>',
    'sth3-restore': '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" d="M4.5 12a7.5 7.5 0 1 0 2.2-5.3M4.5 4.5v4h4M12 8v4.5l3 1.8"/>',
    'sth3-bug': '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" d="M8 8.5a4 4 0 0 1 8 0V15a4 4 0 0 1-8 0zM12 9v10M4 12h4M16 12h4M5 6.5l3 2M19 6.5l-3 2M5 18l3-2M19 18l-3-2"/>',
    'sth3-gauge': '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" d="M3.5 16a8.5 8.5 0 1 1 17 0M12 16l4-5"/><circle cx="12" cy="16" r="1.6" fill="currentColor"/>',
    'sth3-loc': '<path fill="currentColor" d="M20.5 3.5 3 10.6l7.4 2.9 2.9 7.4z"/>',
    'sth3-seal': '<circle cx="12" cy="12" r="8.5" fill="none" stroke="currentColor" stroke-width="1.9"/><path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" d="m8.5 12.2 2.4 2.4 4.6-5"/>',
    'sth3-link': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1M14 10a4 4 0 0 0-5.7 0l-3 3a4 4 0 0 0 5.7 5.7l1-1"/>',
  });

  /* ---------------- small markup helpers ---------------- */
  const A = P.ui.attrs;
  H.btn = (label, on, kind) => `<button class="btn ${kind || 'primary'} sth3-btn"${A(on)}>${esc(label)}</button>`;
  H.pill = (label, tone) => `<span class="sth3-pill${tone ? ' ' + tone : ''}">${esc(label)}</span>`;
  H.sec = (t, right) => `<div class="sth3-sec"><b>${esc(t)}</b>${right || ''}</div>`;
  H.banner = (icon, text, tone, action) => `<div class="sth3-banner ${tone || ''}">${P.icon(icon, 18)}<span>${esc(text)}</span>${action ? `<button${A(action.on)}>${esc(action.label)}</button>` : ''}</div>`;
  H.menuBtn = (label, menu) => `<button class="sth3-menu"${A({ asheet: menu })}>${esc(label)}${P.icon('down', 12)}</button>`;

  // single-choice rows inside H3 sheets (data-pick within data-sth3-pick); a sibling [data-sth3-digest] follows the pick
  document.addEventListener('click', (e) => {
    const b = e.target.closest && e.target.closest('[data-sth3-pick] [data-pick]'); if (!b) return;
    const box = b.closest('[data-sth3-pick]');
    box.querySelectorAll('[data-pick]').forEach((x) => x.classList.toggle('sel', x === b));
    const d = document.querySelector('#sheet [data-sth3-digest]');
    if (d && b.dataset.digest) d.textContent = b.dataset.digest;
  });

  if (!document.getElementById('sth3-style')) {
    const st = document.createElement('style');
    st.id = 'sth3-style';
    st.textContent = `
.sth3{padding:0 16px 120px;color:var(--ink)}
.sth3 .seg{margin:4px 0 14px}
.sth3-sec{display:flex;align-items:center;justify-content:space-between;margin:22px 4px 8px;min-height:22px}
.sth3-sec b{font:600 13px/18px var(--sys);color:var(--ink3);letter-spacing:.2px}
.sth3-sec button{border:0;background:none;color:var(--accent);font:500 14px/1 var(--sys);cursor:pointer;padding:0}
.sth3-card{position:relative;border-radius:20px;background:var(--elev);overflow:hidden}
.sth3-card+.sth3-card{margin-top:10px}
.sth3-pad{padding:16px}
.sth3-row{box-sizing:border-box;position:relative;display:flex;align-items:center;gap:12px;width:100%;min-height:56px;padding:10px 16px;border:0;background:none;color:inherit;text-align:left;font:inherit;cursor:pointer;transition:background .2s}
.sth3-row:active{background:var(--raised)}
div.sth3-row{cursor:default}div.sth3-row:active{background:none}
.sth3-row+.sth3-row::before{content:"";position:absolute;left:16px;right:0;top:0;height:.5px;background:var(--line)}
.sth3-row .tx{flex:1;min-width:0}
.sth3-row .tx b{display:block;font:500 16px/22px var(--sys);color:var(--ink)}
.sth3-row .tx>span{display:block;margin-top:2px;font:400 13px/18px var(--sys);color:var(--ink3)}
.sth3-row .tx>span.warn{color:var(--orange,#FF9F0A)}
.sth3-row .v{flex:0 0 auto;font:400 15px/20px var(--sys);color:var(--ink3);font-variant-numeric:tabular-nums}
.sth3-row .chev{flex:0 0 auto;color:var(--ink3);opacity:.6}
.sth3-row.dis{opacity:.45}
.sth3-ic{flex:0 0 auto;width:32px;height:32px;border-radius:9px;display:grid;place-items:center;background:var(--raised);color:var(--ink)}
.sth3-ic.acc{background:var(--accent);color:#fff}
.sth3-num{flex:0 0 auto;width:30px;height:30px;border-radius:50%;display:grid;place-items:center;background:var(--raised);font:600 14px/1 var(--sys);font-variant-numeric:tabular-nums;color:var(--ink)}
.sth3-play{flex:0 0 auto;width:34px;height:34px;border-radius:50%;border:0;display:grid;place-items:center;background:var(--raised);color:var(--ink);cursor:pointer;transition:transform .3s var(--spring)}
.sth3-play:active{transform:scale(.9)}
.sth3-play[disabled]{opacity:.35;pointer-events:none}
.sth3-pill{display:inline-flex;align-items:center;height:20px;padding:0 8px;border-radius:10px;background:var(--raised);color:var(--ink2);font:500 11px/1 var(--sys);white-space:nowrap;vertical-align:2px;margin-left:6px}
.sth3-pill.ok{color:var(--green)}.sth3-pill.acc{background:var(--accent);color:#fff}.sth3-pill.warn{color:var(--orange,#FF9F0A)}.sth3-pill.bad{color:var(--red)}
.sth3-pill.modified{background:rgba(255,159,10,.16);color:#FFB340}.sth3-pill.added{background:rgba(95,194,164,.16);color:var(--green)}
.sth3-pill.removed{background:rgba(255,105,97,.16);color:var(--red)}.sth3-pill.moved{background:rgba(100,170,255,.16);color:#7DB6FF}
.sth3-btn{width:100%;margin-top:14px}
.sth3-btns{display:flex;gap:10px;margin-top:14px}.sth3-btns .sth3-btn{margin-top:0;flex:1}
.sth3-banner{display:flex;align-items:center;gap:10px;margin:6px 0 4px;padding:12px 14px;border-radius:16px;background:var(--elev);font:400 14px/19px var(--sys);color:var(--ink)}
.sth3-banner>svg{flex:0 0 auto;color:var(--ink2)}
.sth3-banner span{flex:1;min-width:0}
.sth3-banner button{flex:0 0 auto;border:0;background:none;color:var(--accent);font:600 14px/1 var(--sys);cursor:pointer;padding:4px 0}
.sth3-banner.ok>svg{color:var(--green)}.sth3-banner.warn>svg{color:var(--orange,#FF9F0A)}.sth3-banner.bad>svg{color:var(--red)}
.sth3-menu{display:inline-flex;align-items:center;gap:5px;height:34px;padding:0 13px;border:0;border-radius:17px;background:var(--raised);color:var(--ink);font:600 15px/1 var(--sys);cursor:pointer;transition:transform .3s var(--spring)}
.sth3-menu:active{transform:scale(.96)}
.sth3-kv{display:grid;grid-template-columns:repeat(3,1fr)}
.sth3-kv>div{padding:14px 16px}.sth3-kv>div+div{box-shadow:inset .5px 0 0 var(--line)}
.sth3-kv b{display:block;font:700 26px/30px var(--sysd,var(--sys));font-variant-numeric:tabular-nums;letter-spacing:-.3px}
.sth3-kv b small{font:500 13px/1 var(--sys);color:var(--ink3);margin-left:2px}
.sth3-kv span{display:block;margin-top:3px;font:400 12px/16px var(--sys);color:var(--ink3)}
.sth3-foot{margin:8px 4px 0;font:400 12px/17px var(--sys);color:var(--ink3)}
.sth3-in{animation:sth3-in .55s var(--spring) both}
.sth3-in:nth-child(2){animation-delay:.05s}.sth3-in:nth-child(3){animation-delay:.1s}.sth3-in:nth-child(4){animation-delay:.15s}.sth3-in:nth-child(5){animation-delay:.2s}
@keyframes sth3-in{from{opacity:0;transform:translateY(14px) scale(.97)}to{opacity:1;transform:none}}
@media (prefers-reduced-motion:reduce){.sth3-in{animation:none}.sth3 *{transition:none!important}}
`;
    document.head.appendChild(st);
  }
})(window.Proto);
