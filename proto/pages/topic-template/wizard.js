/* topic-template lane · guided creation (owner review 12-12: "the theme configuration and gameplay template
   configuration forms need to be clear and easy to understand").

   发布主题 (publish-topic) becomes a 5-step guide that edits the SAME draft as the full editor (tt.pub):
     1 基本信息 → 2 玩法 → 3 路线与章节 → 4 票务 → 5 预览发布
   The original full editor stays available as 'publish-topic-editor' (step 3 opens it for chapters/stations).
   发布玩法模板 (publish-template) becomes a 4-step guide: 1 选机制 → 2 任务内容 → 3 判定与奖励 → 4 预览发布;
   the original intro stays as 'publish-template-intro', the full editor stays 'template-editor'.
   Every step: plain title + one-sentence purpose, progress at the top, grouped fields with helper lines and
   example placeholders, inline validation that says how to fix it, 上一步/下一步 at the bottom, live preview
   from any step, and 从模板开始 starters. */
(function (P) {
  'use strict';
  const { ui, esc } = P;
  const I = P.icon;
  const tt = P.tt;
  const D = P.data.tt;
  if (!tt || !tt.pub) return;

  /* ===================================================================== styles */
  tt.css('wizard', `
    .wz{padding:0 0 8px}
    .wz-head{margin:2px 16px 14px}
    .wz-prog{display:flex;gap:4px;margin-bottom:12px}
    .wz-prog button{flex:1;min-width:0;height:44px;border:0;background:none;padding:6px 0 0;cursor:pointer;display:flex;flex-direction:column;gap:6px;align-items:stretch;justify-content:flex-start;color:var(--ink3);font:600 13px/1.2 var(--sys);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .wz-prog button i{display:block;height:4px;border-radius:2px;background:rgba(255,255,255,.14);transition:background .3s}
    .wz-prog button.done i{background:rgba(10,132,255,.55)}
    .wz-prog button.cur i{background:#0A84FF}
    .wz-prog button.cur{color:var(--ink)}
    .wz-prog button.miss i{background:rgba(255,159,10,.7)}
    .wz-head small{display:block;font:600 13px var(--sys);color:#64A8FF;margin-bottom:2px}
    .wz-head h2{margin:0;font:700 26px/1.2 var(--sysd)}
    .wz-head p{margin:6px 0 0;color:var(--ink2);font-size:14.5px;line-height:1.5}
    .wz-sec{margin:18px 16px 0}
    .wz-sec > .t{font:600 13px var(--sys);color:var(--ink3);margin:0 4px 7px;display:flex;justify-content:space-between}
    .wz-grp{background:rgba(44,44,48,.62);border-radius:16px;overflow:hidden}
    .wz-f{padding:12px 16px;position:relative}
    .wz-f + .wz-f::before{content:"";position:absolute;top:0;left:16px;right:0;border-top:.5px solid var(--line)}
    .wz-f label{display:flex;justify-content:space-between;align-items:baseline;gap:8px;font:600 15px var(--sys)}
    .wz-f label em{font-style:normal;color:#FF9F0A;font-size:12px;font-weight:600}
    .wz-f label .n{color:var(--ink3);font:400 12px var(--sys)}
    .wz-f .help{display:block;color:var(--ink3);font-size:13px;line-height:1.45;margin-top:3px}
    .wz-in{display:block;width:100%;margin-top:8px;background:rgba(118,118,128,.18);border:1px solid transparent;border-radius:12px;color:var(--ink);font:16px/1.45 var(--sys);padding:11px 13px;outline:none;resize:none;transition:border-color .2s,background .2s}
    .wz-in:focus{border-color:rgba(10,132,255,.7);background:rgba(118,118,128,.26)}
    .wz-in::placeholder{color:var(--ph)}
    textarea.wz-in{min-height:96px;overflow:hidden}
    .wz-f.bad .wz-in{border-color:rgba(255,159,10,.75)}
    .wz-f .err{display:none;color:#FFB340;font-size:13px;margin-top:6px;gap:5px;align-items:center}
    .wz-f.bad .err{display:flex}
    .wz-foot{color:var(--ink3);font-size:12.5px;line-height:1.45;margin:7px 4px 0}
    .wz-row{display:flex;align-items:center;gap:12px;padding:12px 16px;min-height:52px;position:relative}
    .wz-row + .wz-row::before,.wz-f + .wz-row::before,.wz-row + .wz-f::before{content:"";position:absolute;top:0;left:16px;right:0;border-top:.5px solid var(--line)}
    .wz-row .tx{flex:1;min-width:0}
    .wz-row .tx b{display:block;font:500 16px var(--sys)}
    .wz-row .tx span{display:block;color:var(--ink3);font-size:13px;line-height:1.4}
    .wz-chips{display:flex;flex-wrap:wrap;gap:8px;margin-top:10px}
    .wz-chips button{display:inline-flex;align-items:center;gap:6px;height:36px;padding:0 13px 0 8px;border-radius:18px;border:1px solid rgba(255,255,255,.12);background:rgba(255,255,255,.06);color:var(--ink);font:500 14px var(--sys);cursor:pointer}
    .wz-chips button img{width:22px;height:22px}
    .wz-chips button.on{background:rgba(10,132,255,.22);border-color:rgba(10,132,255,.8)}
    .wz-covers{display:flex;gap:10px;overflow-x:auto;margin-top:10px;padding-bottom:2px;scrollbar-width:none}
    .wz-covers button{flex:0 0 auto;width:84px;height:112px;border-radius:12px;border:2px solid transparent;background:center/cover #222;cursor:pointer;position:relative}
    .wz-covers button.on{border-color:#0A84FF}
    .wz-covers button.on::after{content:"";position:absolute;right:6px;top:6px;width:20px;height:20px;border-radius:50%;background:#0A84FF url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'%3E%3Cpath fill='none' stroke='white' stroke-width='3' stroke-linecap='round' stroke-linejoin='round' d='m6 12.5 4 4L18 8'/%3E%3C/svg%3E") center/14px no-repeat}
    .wz-covers .up{display:grid;place-items:center;border:1.5px dashed rgba(255,255,255,.28);background:rgba(255,255,255,.04);color:var(--ink2);font-size:12px}
    .wz-cards{display:grid;gap:10px}
    .wz-card{display:flex;gap:14px;align-items:flex-start;text-align:left;width:100%;padding:14px;border-radius:18px;border:1.5px solid rgba(255,255,255,.1);background:rgba(44,44,48,.62);color:var(--ink);cursor:pointer;transition:border-color .2s,transform .2s var(--spring)}
    .wz-card:active{transform:scale(.98)}
    .wz-card.on{border-color:#0A84FF;background:rgba(10,132,255,.14)}
    .wz-card .art{flex:0 0 auto;width:64px;height:64px;border-radius:14px;display:grid;place-items:center;background:rgba(255,255,255,.08)}
    .wz-card .art svg{width:46px;height:46px}
    .wz-card .tx{flex:1;min-width:0}
    .wz-card .tx b{display:flex;align-items:center;gap:8px;font:700 17px var(--sysd)}
    .wz-card .tx span{display:block;color:var(--ink2);font-size:14px;line-height:1.45;margin-top:3px}
    .wz-card .tx small{display:block;color:var(--ink3);font-size:12.5px;margin-top:6px}
    .wz-card .rd{flex:0 0 auto;width:28px;height:28px;border-radius:50%;border:2px solid rgba(255,255,255,.34);margin-top:0;transition:border-width .25s var(--spring),border-color .2s}
    .wz-card.on .rd{border:8px solid #0A84FF}
    .wz-ex{display:block;margin-top:8px;padding:8px 10px;border-radius:10px;background:rgba(0,0,0,.25);color:var(--ink2);font-size:13px;line-height:1.4}
    .wz-ex b{display:inline;font:600 12px var(--sys);color:var(--ink3);margin-right:4px}
    .wz-tk{display:flex;gap:10px;align-items:flex-start;padding:12px 16px;position:relative}
    .wz-tk + .wz-tk::before{content:"";position:absolute;top:0;left:16px;right:0;border-top:.5px solid var(--line)}
    .wz-tk .fields{flex:1;display:grid;grid-template-columns:1fr;gap:8px}
    .wz-tk .two{display:grid;grid-template-columns:1fr 1fr;gap:8px}
    .wz-tk .two .wz-in{margin-top:4px}
    .wz-tk .two label{font:600 12px var(--sys);color:var(--ink3)}
    .wz-price{display:flex;align-items:center;gap:12px;margin:12px 16px 0;padding:14px 16px;border-radius:16px;background:linear-gradient(135deg,rgba(10,132,255,.22),rgba(123,91,214,.18));border:.5px solid rgba(255,255,255,.12)}
    .wz-price b{font:700 24px var(--sysd);font-variant-numeric:tabular-nums}
    .wz-price span{color:var(--ink2);font-size:13px;line-height:1.4}
    .wz-adv{display:flex;align-items:center;justify-content:space-between;width:100%;padding:14px 16px;border:0;background:none;color:var(--ink);font:500 16px var(--sys);cursor:pointer}
    .wz-adv svg{transition:transform .3s var(--spring)}
    .wz-adv.open svg{transform:rotate(90deg)}
    .wz-chlist .wz-row b{font-weight:600}
    .wz-chlist .no{flex:0 0 auto;width:28px;height:28px;border-radius:50%;display:grid;place-items:center;background:rgba(10,132,255,.2);color:#64A8FF;font:700 13px var(--sys)}
    .wz-chk{display:flex;align-items:center;gap:8px;font-size:14px;color:var(--ink2);padding:4px 0}
    .wz-chk i{width:18px;height:18px;border-radius:50%;display:grid;place-items:center;background:rgba(255,255,255,.1);flex:0 0 auto}
    .wz-chk.ok i{background:#30D158;color:#000}
    .wz-chk.ok i svg{width:12px;height:12px}
    .wz-rv .wz-row .tx span{white-space:normal}
    .wz-rv .wz-row .miss{color:#FFB340}
    .wz-rv .fix{flex:0 0 auto;border:0;background:rgba(255,255,255,.1);color:var(--ink);height:36px;min-width:64px;padding:0 16px;border-radius:18px;font:600 15px var(--sys);cursor:pointer;position:relative}
    .wz-rv .fix::after{content:"";position:absolute;inset:-4px}
    .wz-rv .fix.warn{background:#F8F8F8;color:#0A0A0A}
    .wz-start{margin:16px 16px 0;padding:14px;border-radius:18px;background:rgba(44,44,48,.5);border:.5px dashed rgba(255,255,255,.2)}
    .wz-start > b{display:block;font:600 15px var(--sys)}
    .wz-start > span{display:block;color:var(--ink3);font-size:13px;margin:2px 0 10px}
    .wz-starters{display:flex;gap:10px;overflow-x:auto;scrollbar-width:none}
    .wz-starters button{flex:0 0 auto;width:150px;border:0;padding:0;border-radius:14px;overflow:hidden;background:#222;color:var(--ink);text-align:left;cursor:pointer}
    .wz-starters img{display:block;width:100%;height:86px;object-fit:cover}
    .wz-starters div{padding:8px 10px}
    .wz-starters b{display:block;font:600 14px var(--sys)}
    .wz-starters span{display:block;color:var(--ink3);font-size:12px;margin-top:2px}
    .wz-bar{position:sticky;bottom:0;z-index:15;display:flex;gap:10px;padding:14px 16px 30px;margin-top:22px;background:linear-gradient(rgba(10,10,11,0),rgba(10,10,11,.92) 38%)}
    .wz-bar .btn{height:52px}
    .wz-bar .btn.primary{flex:1.6}
    .wz-bar .btn.secondary{flex:1}
    .wz-tg{flex:0 0 auto}
    .wz-pv{padding:0 16px 22px}
    .wz-pv h5{margin:16px 4px 8px;font:600 13px var(--sys);color:var(--ink3)}
    .wz-pv .card1{border-radius:20px;overflow:hidden;position:relative;height:220px;background:center/cover #222}
    .wz-pv .card1::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0) 40%,rgba(0,0,0,.78))}
    .wz-pv .card1 .cap{position:absolute;left:14px;right:14px;bottom:12px;z-index:1}
    .wz-pv .card1 .cap b{display:block;font:700 22px var(--sysd)}
    .wz-pv .card1 .cap span{color:var(--ink2);font-size:13px}
    .wz-pv .card1 .tag{position:absolute;left:12px;top:12px;z-index:1}
    .wz-pv .card2{display:flex;gap:12px;padding:12px;border-radius:16px;background:rgba(44,44,48,.7)}
    .wz-pv .card2 img{width:84px;height:84px;border-radius:12px;object-fit:cover}
    .wz-pv .card2 b{display:block;font:600 16px var(--sys)}
    .wz-pv .card2 span{display:block;color:var(--ink3);font-size:13px;margin-top:3px}
    .wz-task{border-radius:20px;padding:18px;background:linear-gradient(160deg,#2a2a33,#18181d);border:.5px solid rgba(255,255,255,.12)}
    .wz-task small{color:#64A8FF;font:600 12px var(--sys)}
    .wz-task h4{margin:6px 0 8px;font:700 20px var(--sysd)}
    .wz-task p{margin:0 0 14px;color:var(--ink2);line-height:1.5}
    .wz-task .opt{display:block;width:100%;text-align:left;margin-top:8px;padding:12px 14px;border-radius:12px;border:1px solid rgba(255,255,255,.14);background:rgba(255,255,255,.05);color:var(--ink);font:15px var(--sys)}
    @media (prefers-reduced-motion: reduce){.wz-card,.wz-adv svg{transition:none}}
  `);

  /* ===================================================================== helpers */
  const A = (o) => P.ui.attrs(o);
  const wz = (name, arg) => ` data-wz="${name}"${arg != null ? ` data-a="${esc(String(arg))}"` : ''}`;
  const helper = (t) => (t ? `<span class="help">${esc(t)}</span>` : '');
  const req = '<em>必填</em>';
  const opt = '<span class="n">选填</span>';
  const counter = (v, max) => `<span class="n" data-wzn>${(v || '').length}/${max}</span>`;
  const field = ({ key, label, help, ph, val, max, area, required, bad, errText, type, mode }) => `<div class="wz-f${bad ? ' bad' : ''}" data-wzf="${key}">
      <label for="wz-${key}">${esc(label)}${required ? req : max ? counter(val, max) : opt}</label>${helper(help)}
      ${area ? `<textarea id="wz-${key}" class="wz-in" rows="3" maxlength="${max || 400}" placeholder="${esc(ph)}" data-wzin="${key}">${esc(val || '')}</textarea>`
    : `<input id="wz-${key}" class="wz-in" ${type ? `type="${type}"` : ''} ${mode ? `inputmode="${mode}"` : ''} maxlength="${max || 60}" placeholder="${esc(ph)}" data-wzin="${key}" value="${esc(val == null ? '' : val)}">`}
      <span class="err">${I('warn', 14)}${esc(errText || '')}</span></div>`;
  const toggleRow = (key, title, sub, on) => `<div class="wz-row"><div class="tx"><b>${esc(title)}</b>${sub ? `<span>${esc(sub)}</span>` : ''}</div><button class="toggle wz-tg${on ? ' on' : ''}"${wz('tog', key)} aria-label="${esc(title)}" aria-pressed="${!!on}"></button></div>`;
  const head = (steps, cur, missing, kicker, title, purpose) => `<div class="wz-head">
      <div class="wz-prog" role="tablist" aria-label="创建进度">${steps.map((s, i) => `<button class="${i < cur ? 'done' : ''}${i === cur ? ' cur' : ''}${missing[i] && i < cur ? ' miss' : ''}"${wz('go', i)} role="tab" aria-selected="${i === cur}" aria-label="第 ${i + 1} 步 ${esc(s)}"><i></i>${esc(s)}</button>`).join('')}</div>
      <small>${esc(kicker)}</small><h2>${esc(title)}</h2><p>${esc(purpose)}</p></div>`;
  const bar = (back, next, nextLabel) => `<div class="wz-bar">${back ? `<button class="btn secondary"${wz('prev')}>上一步</button>` : ''}<button class="btn primary"${wz(next || 'next')}>${esc(nextLabel || '下一步')}</button></div>`;
  const ART = {
    route: '<svg viewBox="0 0 48 48"><circle cx="10" cy="38" r="5" fill="#0A84FF"/><circle cx="24" cy="22" r="5" fill="#64A8FF"/><circle cx="38" cy="10" r="5" fill="#B4D4FF"/><path d="M13 35 21 25M27 19l8-6" stroke="#fff" stroke-width="2.4" stroke-linecap="round" stroke-dasharray="3 4"/><text x="8" y="41" font-size="7" font-weight="700" fill="#fff">1</text><text x="22" y="25" font-size="7" font-weight="700" fill="#fff">2</text><text x="36" y="13" font-size="7" font-weight="700" fill="#0b2a52">3</text></svg>',
    pack: '<svg viewBox="0 0 48 48"><rect x="6" y="12" width="16" height="22" rx="3" fill="#7B5BD6" transform="rotate(-12 14 23)"/><rect x="16" y="10" width="16" height="22" rx="3" fill="#B39DF0"/><rect x="26" y="12" width="16" height="22" rx="3" fill="#E8A23A" transform="rotate(12 34 23)"/><circle cx="24" cy="21" r="4" fill="#fff"/></svg>',
    free: '<svg viewBox="0 0 48 48"><circle cx="24" cy="24" r="16" fill="none" stroke="#30D158" stroke-width="3"/><text x="24" y="30" text-anchor="middle" font-size="16" font-weight="800" fill="#30D158">0</text></svg>',
    paid: '<svg viewBox="0 0 48 48"><rect x="6" y="14" width="36" height="20" rx="4" fill="#E8A23A"/><circle cx="6" cy="24" r="3" fill="#1c1c20"/><circle cx="42" cy="24" r="3" fill="#1c1c20"/><text x="24" y="29" text-anchor="middle" font-size="12" font-weight="800" fill="#1c1c20">¥</text></svg>',
  };
  function autogrow(el) { if (el && el.tagName === 'TEXTAREA') { el.style.height = 'auto'; el.style.height = Math.max(96, el.scrollHeight + 2) + 'px'; } }

  /* ===================================================================== 发布主题 · guided */
  const TSTEPS = ['基本信息', '玩法', '路线与章节', '票务', '预览发布'];
  const TSTATE = ['normal', 's2', 's3', 's4', 's5'];
  const UI = { adv2: false, adv4: false, tried: {} };
  const COVER_PICKS = ['topic-old-movie', 'topic-flavor-tour', 'topic-shanghai-slice', 'topic-fe-night', 'topic-fe-coffee', 'topic-anomaly-coordinate'].map(tt.cover);
  const STARTERS = [['t1', '城市定向 · 按顺序', '3 章 6 站，带剧情'], ['t2', '自由探索 · 卡包', '5 家店，不分先后'], ['t6', '免费 · 短线', '2 小时 3 站，适合第一次']];
  const S = () => tt.pub.getS();
  const nodeCount = (s) => s.chapters.reduce((n, c) => n + c.nodes.length, 0);

  function topicIssues(s) {
    const st = [[], [], [], [], []];
    if (!s.name.trim()) st[0].push({ k: 'name', t: '给主题起个名字', how: '一句能让人想点开的名字，比如「老建筑年份线索」' });
    if (!s.sub.trim()) st[0].push({ k: 'sub', t: '补一句一句话简介', how: '显示在卡片标题下面，20 字以内' });
    if (s.desc.trim().length < 15) st[0].push({ k: 'desc', t: '主题介绍至少 15 个字', how: '写清楚玩家会经历什么、大概多久' });
    if (!s.coverV) st[0].push({ k: 'cover', t: '选一张封面', how: '从下面挑一张，或上传自己的照片' });
    if (!s.cats.length) st[0].push({ k: 'cats', t: '至少选一个类别', how: '玩家按类别筛选主题' });
    if (!s.chapters.length) st[2].push({ k: 'chapters', t: '还没有章节', how: '点「编辑章节与站点」添加第一章' });
    else {
      const empty = s.chapters.findIndex((c) => !c.nodes.length);
      if (empty >= 0) st[2].push({ k: 'chapters', t: `第 ${empty + 1} 章还没有站点`, how: '每章至少放一个站点' });
      if (s.mode === 2 && nodeCount(s) < 3) st[2].push({ k: 'chapters', t: '自由探索至少需要 3 个地点', how: '卡包里要有可选的余地' });
    }
    if (!s.dates.start || !s.dates.end) st[3].push({ k: 'dates', t: '填写开始和结束时间', how: '玩家只能在这段时间内报名和游玩' });
    else if (s.dates.end <= s.dates.start) st[3].push({ k: 'dates', t: '结束时间要晚于开始时间', how: '检查一下日期顺序' });
    if (s.priceMode !== 'free') {
      if (!s.tickets.length) st[3].push({ k: 'tickets', t: '至少设置一个票种', how: '比如「标准票 ¥39」' });
      s.tickets.forEach((k, i) => { if (!k.name.trim()) st[3].push({ k: 'tickets', t: `第 ${i + 1} 个票种缺少名称`, how: '比如「早鸟票」' }); if (!(+k.stock > 0)) st[3].push({ k: 'tickets', t: `「${k.name || '票种'}」数量要大于 0`, how: '' }); });
    }
    return st;
  }
  function ensureDefaults(s) {
    if (s.priceMode == null) s.priceMode = s.tickets.length && s.tickets.some((k) => +k.price > 0) ? 'paid' : (s.tickets.length ? 'free' : 'paid');
    if (s.priceMode === 'paid' && !s.tickets.length) s.tickets.push({ id: tt.pub.nid('k'), name: '标准票', price: 39, stock: 50, child: false, saleStart: '', saleEnd: '', note: '' });
    if (!s.hours) s.hours = 3;
  }

  function topicStep1(s, issues, tried) {
    const bad = (k) => tried && issues[0].some((x) => x.k === k);
    const errT = (k) => (issues[0].find((x) => x.k === k) || {}).how || '';
    const empty = !s.name && !s.desc;
    return `${empty ? `<div class="wz-start"><b>从模板开始</b><span>挑一个相近的例子，表单会自动填好，之后都能改。</span><div class="wz-starters">${STARTERS.map(([id, t, sub]) => { const tp = D.findTopic(id); return `<button${wz('starter', id)}><img src="${tp.cover}" alt=""><div><b>${esc(tp.title)}</b><span>${esc(t)} · ${esc(sub)}</span></div></button>`; }).join('')}</div></div>` : ''}
      <div class="wz-sec"><div class="t">名字与介绍</div><div class="wz-grp">
        ${field({ key: 'name', label: '主题名称', help: '玩家在列表里第一眼看到的名字', ph: '例如：老建筑年份线索', val: s.name, max: 30, required: true, bad: bad('name'), errText: errT('name') })}
        ${field({ key: 'sub', label: '一句话简介', help: '显示在封面标题下面，说清楚这条路线的看点', ph: '例如：沿着城市年轮，找到建筑细节与街区故事', val: s.sub, max: 24, required: true, bad: bad('sub'), errText: errT('sub') })}
        ${field({ key: 'desc', label: '主题介绍', help: '玩家报名前会读：会经历什么、大概多久、需要准备什么', ph: '例如：用一个下午走过老城厢，在门牌上找到建筑落成的年份，拼出钟楼停摆的真相。全程约 4 公里，建议穿舒适的鞋。', val: s.desc, max: 200, area: true, required: true, bad: bad('desc'), errText: errT('desc') })}
      </div></div>
      <div class="wz-sec"><div class="t">封面<span>${s.coverV ? '已选择' : '必填'}</span></div><div class="wz-grp"><div class="wz-f${bad('cover') ? ' bad' : ''}"><label>竖版封面${req}</label>${helper('3:4 竖图，用在主题卡和详情页顶部；画面里最好有地点的特征')}
        <div class="wz-covers">${COVER_PICKS.map((c) => `<button class="${s.coverV === c ? 'on' : ''}" style="background-image:url(${c})"${wz('cover', c)} aria-label="使用这张封面"></button>`).join('')}<button class="up"${A({ toast: '打开相册（原型）' })}>${I('camera', 20)}<span>上传</span></button></div>
        <span class="err">${I('warn', 14)}${esc(errT('cover'))}</span></div></div></div>
      <div class="wz-sec"><div class="t">类别<span>可多选</span></div><div class="wz-grp"><div class="wz-f${bad('cats') ? ' bad' : ''}"><label>主题类别${req}</label>${helper('玩家按类别筛选；选最贴切的 1–3 个')}
        <div class="wz-chips">${tt.pub.CATS.map(([k, l]) => `<button class="${s.cats.includes(k) ? 'on' : ''}"${wz('cat', k)} aria-pressed="${s.cats.includes(k)}"><img src="${tt.img('cat/' + k + '.png')}" alt="">${esc(l)}</button>`).join('')}</div>
        <span class="err">${I('warn', 14)}${esc(errT('cats'))}</span></div></div></div>`;
  }

  function topicStep2(s) {
    const modeCard = (m, art, title, sub, fit, ex) => `<button class="wz-card${s.mode === m ? ' on' : ''}"${wz('mode', m)} role="radio" aria-checked="${s.mode === m}"><span class="art">${art}</span><span class="tx"><b>${title}</b><span>${sub}</span><small>适合：${fit}</small><span class="wz-ex"><b>玩家体验</b>${ex}</span></span><span class="rd"></span></button>`;
    return `<div class="wz-sec"><div class="t">选一种玩法</div><div class="wz-cards" role="radiogroup" aria-label="玩法">
        ${modeCard(1, ART.route, '城市定向', '按顺序走站点，跟着故事一章一章解锁', '有剧情、有先后顺序的路线', '到第 1 站打卡解谜 → 故事告诉你下一站在哪 → 过章节门进入下一章')}
        ${modeCard(2, ART.pack, '自由探索', '拆开卡包，几家店和地点一次发给你，不分先后', '商圈、街区、几家互补的小店', '想去哪家先去哪家，体验一家盖一枚章，集满领奖励')}
      </div><p class="wz-foot">之后还能改。改动玩法不会删掉你已经添加的站点。</p></div>
      <div class="wz-sec"><div class="t">完成规则</div><div class="wz-grp">
        <div class="wz-row"><div class="tx"><b>怎样算通关</b><span>${s.mode === 2 ? '自由探索建议「完成指定数量」' : '城市定向通常要求全部完成'}</span></div></div>
        <div class="wz-f" style="padding-top:0">${ui.seg(['全部站点', '完成指定数量'], s.passRule === 'all' ? 0 : 1).replace('data-seg', `data-seg data-wzseg="passRule"`)}${s.passRule !== 'all' ? `<div style="margin-top:10px;display:flex;align-items:center;justify-content:space-between"><span class="muted">至少完成</span>${tt.stepper(s.passMin || Math.max(1, nodeCount(s) - 1) || 3, 1, Math.max(1, nodeCount(s) || 6), 'passMin')}</div>` : ''}</div>
        <div class="wz-row"><div class="tx"><b>预计时长</b><span>帮玩家决定今天能不能玩完</span></div>${tt.stepper(s.hours || 3, 1, 12, 'hours')}<span class="muted">小时</span></div>
      </div></div>
      <div class="wz-sec"><div class="wz-grp"><button class="wz-adv${UI.adv2 ? ' open' : ''}"${wz('adv', 'adv2')} aria-expanded="${UI.adv2}">高级设置 · 角色与身份 ${I('chev', 14)}</button>
        ${UI.adv2 ? `${toggleRow('castOn', '开启角色', '玩家在故事里会遇到你设定的人物，对话随表现变化', s.castOn)}${toggleRow('castNamed', '玩家给自己起名', '开局时玩家输入一个名字，故事里会用到', s.castNamed)}
          <div class="wz-row"><div class="tx"><b>角色与身份</b><span>${s.cast.length} 个角色 · ${s.idents.length} 个玩家身份</span></div><button class="btn secondary small" data-push="publish-topic-editor">去设置</button></div>` : ''}
      </div><p class="wz-foot">不确定就先跳过，默认不开启角色也能发布。</p></div>`;
  }

  function topicStep3(s, issues, tried) {
    const n = nodeCount(s);
    const chk = (ok, t) => `<div class="wz-chk${ok ? ' ok' : ''}"><i>${ok ? I('check', 12) : ''}</i>${esc(t)}</div>`;
    const list = s.chapters.length ? `<div class="wz-grp wz-chlist">${s.chapters.map((c, i) => `<div class="wz-row"><span class="no">${i + 1}</span><div class="tx"><b>${esc(c.title || '第 ' + (i + 1) + ' 章')}</b><span>${c.nodes.length ? c.nodes.map((x) => esc(x.name || '未命名站点')).join(' · ') : '<span style="color:#FFB340">还没有站点</span>'}</span></div></div>`).join('')}</div>`
      : `<div class="state-box" style="margin:0"><span class="ico">${I('route', 26)}</span><b>还没有章节</b><p>${s.mode === 2 ? '自由探索也用章节来分组，最少一组' : '一章就是一段故事，里面放几个站点'}</p></div>`;
    return `<div class="wz-sec"><div class="t">${s.mode === 2 ? '卡包里的地点' : '章节与站点'}<span>${s.chapters.length} 章 · ${n} 个站点</span></div>${list}</div>
      <div class="wz-sec"><div class="wz-cards">
        <button class="wz-card" data-push="publish-topic-editor"><span class="art">${I('pencil', 30)}</span><span class="tx"><b>编辑章节与站点</b><span>添加章节、写故事、放站点、给每个站点选一个玩法</span><small>长按可拖动排序，拖到底部删除</small></span>${I('chev', 16)}</button>
        <button class="wz-card" data-push="publish-map"><span class="art">${I('map', 30)}</span><span class="tx"><b>在地图上摆站点</b><span>全屏地图，拖动编号调整位置，看路线顺不顺</span></span>${I('chev', 16)}</button>
      </div></div>
      <div class="wz-sec"><div class="t">检查</div><div class="wz-grp"><div class="wz-f">
        ${chk(s.chapters.length > 0, '至少一章')}
        ${chk(s.chapters.length > 0 && s.chapters.every((c) => c.nodes.length), '每章至少一个站点')}
        ${s.mode === 2 ? chk(n >= 3, '自由探索至少 3 个地点') : chk(n >= 2, '城市定向建议至少 2 站')}
      </div></div>${tried && issues[2].length ? `<p class="wz-foot" style="color:#FFB340">${esc(issues[2][0].t)}：${esc(issues[2][0].how)}</p>` : '<p class="wz-foot">站点的具体玩法（答题、拍照、扫码…）在编辑器里给每个站点单独选。</p>'}</div>`;
  }

  function topicStep4(s, issues, tried) {
    const bad = (k) => tried && issues[3].some((x) => x.k === k);
    const paid = s.priceMode !== 'free';
    const min = paid && s.tickets.length ? Math.min(...s.tickets.map((k) => +k.price || 0)) : 0;
    const total = paid ? s.tickets.reduce((n, k) => n + (+k.stock || 0), 0) : 0;
    const card = (m, art, title, sub) => `<button class="wz-card${s.priceMode === m ? ' on' : ''}"${wz('price', m)} role="radio" aria-checked="${s.priceMode === m}"><span class="art">${art}</span><span class="tx"><b>${title}</b><span>${sub}</span></span><span class="rd"></span></button>`;
    return `<div class="wz-sec"><div class="t">收费方式</div><div class="wz-cards" role="radiogroup">${card('free', ART.free, '免费', '报名即玩，适合引流和第一次办活动')}${card('paid', ART.paid, '收费', '按票种售卖，可以设早鸟价和限量')}</div></div>
      ${paid ? `<div class="wz-price">${I('ticket', 22)}<div><b>¥${min} 起</b><span>玩家在主题卡上看到的价格 · 共 ${total} 张${s.tickets.length > 1 ? ` · ${s.tickets.length} 个票种` : ''}</span></div></div>
      <div class="wz-sec"><div class="t">票种<span>${s.tickets.length} 个</span></div><div class="wz-grp${bad('tickets') ? ' bad' : ''}">${s.tickets.map((k, i) => `<div class="wz-tk"><div class="fields">
          <div class="wz-f" style="padding:0"><label for="wz-tk${i}n">票种名称${req}</label><input id="wz-tk${i}n" class="wz-in" maxlength="12" placeholder="例如：早鸟票" data-wzin="tk.${i}.name" value="${esc(k.name)}"></div>
          <div class="two"><div><label for="wz-tk${i}p">价格（元）</label><input id="wz-tk${i}p" class="wz-in" inputmode="decimal" placeholder="39" data-wzin="tk.${i}.price" value="${esc(k.price)}"></div><div><label for="wz-tk${i}s">数量（张）</label><input id="wz-tk${i}s" class="wz-in" inputmode="numeric" placeholder="50" data-wzin="tk.${i}.stock" value="${esc(k.stock)}"></div></div>
        </div>${s.tickets.length > 1 ? `<button class="glass-btn plain"${wz('tk-del', i)} aria-label="删除票种 ${esc(k.name)}" style="color:#FF6961;margin-top:22px">${I('trash', 18)}</button>` : ''}</div>`).join('')}
        <div class="wz-row"><button class="link"${wz('tk-add')}>${I('plus', 14)} 添加票种</button><span class="muted small" style="margin-left:auto">比如早鸟票、双人票</span></div></div></div>` : ''}
      <div class="wz-sec"><div class="t">档期</div><div class="wz-grp">
        ${field({ key: 'dates.start', label: '开始时间', help: '从这一刻起玩家可以开始游玩', ph: '2026-12-20 09:00', val: s.dates.start, required: true, bad: bad('dates'), errText: (issues[3].find((x) => x.k === 'dates') || {}).how, type: 'text' })}
        ${field({ key: 'dates.end', label: '结束时间', help: '结束后主题下架，已购票未使用的自动退款', ph: '2026-12-27 21:00', val: s.dates.end, required: true, bad: bad('dates'), errText: (issues[3].find((x) => x.k === 'dates') || {}).t })}
      </div><p class="wz-foot">格式：年-月-日 时:分。原型里直接输入即可。</p></div>
      <div class="wz-sec"><div class="wz-grp"><button class="wz-adv${UI.adv4 ? ' open' : ''}"${wz('adv', 'adv4')} aria-expanded="${UI.adv4}">高级设置 · 组队与合作 ${I('chev', 14)}</button>
        ${UI.adv4 ? `${toggleRow('teamOn', '允许组队', `最多 ${s.teamMax} 人一队，队员共享进度`, s.teamOn)}${toggleRow('merchantOpen', '开放商家承接站点', '附近商家可以申请成为站点，提供权益', s.merchantOpen)}${toggleRow('clubInvite', '允许俱乐部带团', '俱乐部可以把这个主题办成团队活动', s.clubInvite)}${toggleRow('square', '同步到广场', '审核通过后出现在发现页', s.square)}` : ''}</div></div>`;
  }

  function topicStep5(s, issues) {
    const rows = [
      [0, '基本信息', s.name ? `${s.name} · ${s.sub || '缺一句话简介'}` : '还没有名字', issues[0]],
      [1, '玩法', `${s.mode === 2 ? '自由探索' : '城市定向'} · ${s.passRule === 'all' ? '全部完成通关' : '完成 ' + (s.passMin || '若干') + ' 个通关'} · 约 ${s.hours || 3} 小时`, issues[1]],
      [2, '路线与章节', `${s.chapters.length} 章 · ${nodeCount(s)} 个站点`, issues[2]],
      [3, '票务', s.priceMode === 'free' ? `免费 · ${s.dates.start || '未设开始'} — ${s.dates.end || '未设结束'}` : `${s.tickets.map((k) => `${k.name || '票种'} ¥${k.price}`).join('、') || '还没有票种'} · ${s.dates.start || '未设开始'} — ${s.dates.end || '未设结束'}`, issues[3]],
    ];
    const missing = issues.reduce((n, x) => n + x.length, 0);
    return `<div class="wz-sec"><div class="wz-cards"><button class="wz-card"${wz('preview')}><span class="art">${I('eye', 28)}</span><span class="tx"><b>看看玩家会看到什么</b><span>主题卡、详情和第一个站点的样子</span></span>${I('chev', 16)}</button></div></div>
      <div class="wz-sec wz-rv"><div class="t">核对一遍<span>${missing ? `还差 ${missing} 项` : '全部就绪'}</span></div><div class="wz-grp">${rows.map(([i, t, v, iss]) => `<div class="wz-row"><div class="tx"><b>${t}</b><span>${esc(v)}</span>${iss.map((x) => `<span class="miss">${I('warn', 12)} ${esc(x.t)}</span>`).join('')}</div><button class="fix${iss.length ? ' warn' : ''}"${wz('go', i)}>${iss.length ? '去补全' : '修改'}</button></div>`).join('')}</div>
      <p class="wz-foot">提交后进入审核，通常 1 个工作日内有结果。审核期间可以撤回修改。</p></div>`;
  }

  function topicRender(ctx) {
    const s = S(); ensureDefaults(s);
    const st = ctx.state;
    if (st === 'signed-out') return `<div class="lt">发布主题</div>${ui.signedOut({ title: '登录后创建主题', detail: '登录城瘾，创建你的城市路线主题' })}`;
    if (st === 'loading') return `<div class="wz-head"><div class="sk" style="height:30px"></div></div>${ui.skeleton('detail')}`;
    if (st === 'submitting') return `<div class="state-box"><span class="ico"><span class="topic-template-fabu-spin"></span></span><b>正在提交审核…</b><p>正在做内容安全检查，请不要离开这个页面</p></div>`;
    if (st === 'submitted') return `<div class="state-box"><span class="ico" style="background:rgba(48,209,88,.18);color:#5BE584">${I('check', 26)}</span><b>已提交审核</b><p>「${esc(s.name || '未命名主题')}」通常 1 个工作日内有结果，会通过通知告诉你。</p><div class="gap8" style="width:100%;margin-top:8px"><button class="btn primary" data-push="my-projects">查看我的项目</button><button class="btn secondary"${wz('preview')}>预览玩家视角</button></div></div>`;
    if (st === 'failed') return `<div class="banner err">${I('warn', 16)}<span style="flex:1">网络中断，没有提交成功。内容已保存在本机。</span></div>${topicRender({ state: 's5', params: ctx.params })}`;
    if (st === 'draft') return `<div class="banner info">${I('check', 16)}<span style="flex:1">草稿已保存，随时回来继续</span><button class="link" data-push="my-projects">我的项目</button></div>${topicRender({ state: 'normal', params: ctx.params })}`;
    const cur = Math.max(0, TSTATE.indexOf(st));
    const issues = topicIssues(s);
    const tried = UI.tried['t' + cur];
    const purposes = [
      ['第 1 步，共 5 步', '先介绍一下这个主题', '名字、介绍和封面会出现在主题卡上，是玩家决定要不要点开的第一印象。'],
      ['第 2 步，共 5 步', '选择怎么玩', '按顺序走的「城市定向」，还是不分先后的「自由探索」卡包。'],
      ['第 3 步，共 5 步', '安排路线和章节', '把路线拆成几章，每章放几个站点，再给站点选具体玩法。'],
      ['第 4 步，共 5 步', '设置票务和档期', '决定免费还是收费、卖哪些票、什么时候开放。'],
      ['第 5 步，共 5 步', '预览并提交', '最后核对一遍。缺的项目会标出来，点「去补全」直接跳过去。'],
    ][cur];
    const body = [topicStep1, topicStep2, topicStep3, topicStep4, topicStep5][cur](s, issues, tried);
    return `<div class="wz" data-wz-root="topic">${head(TSTEPS, cur, issues.map((x) => x.length > 0), ...purposes)}${body}${cur < 4 ? bar(cur > 0, 'next', cur === 3 ? '下一步：预览' : '下一步') : bar(true, 'submit', '提交审核')}</div>`;
  }

  function topicAct(name, a, el, root) {
    const s = S();
    const cur = Math.max(0, TSTATE.indexOf(curState(root)));
    const re = (st) => P.nav.setState(st || curState(root));
    switch (name) {
      case 'go': UI.tried['t' + cur] = UI.tried['t' + cur] || false; return re(TSTATE[+a]);
      case 'prev': return re(TSTATE[Math.max(0, cur - 1)]);
      case 'next': {
        const iss = topicIssues(s)[cur];
        if (iss.length) { UI.tried['t' + cur] = true; re(); P.toast(iss[0].t); return; }
        UI.tried['t' + cur] = false; return re(TSTATE[cur + 1]);
      }
      case 'submit': {
        const all = topicIssues(s); const first = all.findIndex((x) => x.length);
        if (first >= 0) { UI.tried['t' + first] = true; P.toast('还有内容没填完：' + all[first][0].t); return re(TSTATE[first]); }
        re('submitting'); setTimeout(() => P.nav.setState('submitted'), 1300); return;
      }
      case 'starter': tt.pub.reset(a); P.toast('已用「' + D.findTopic(a).title + '」填好，可以随便改'); return re('normal');
      case 'cover': s.coverV = a; return re();
      case 'cat': { const i = s.cats.indexOf(a); if (i >= 0) s.cats.splice(i, 1); else s.cats.push(a); el.classList.toggle('on', i < 0); el.setAttribute('aria-pressed', String(i < 0)); return; }
      case 'mode': s.mode = +a; if (s.mode === 2 && s.passRule === 'all') s.passRule = 'count'; return re();
      case 'price': s.priceMode = a; if (a === 'paid' && !s.tickets.length) ensureDefaults(s); return re();
      case 'adv': UI[a] = !UI[a]; return re();
      case 'tog': s[a] = !s[a]; el.classList.toggle('on', s[a]); el.setAttribute('aria-pressed', String(s[a])); return;
      case 'tk-add': s.tickets.push({ id: tt.pub.nid('k'), name: '', price: 59, stock: 20, child: false, saleStart: '', saleEnd: '', note: '' }); return re();
      case 'tk-del': s.tickets.splice(+a, 1); P.toast('已删除票种'); return re();
      case 'preview': return P.openSheet('wz-preview');
      default:
    }
  }

  function topicPreview() {
    const s = S(); ensureDefaults(s);
    const first = (s.chapters[0] && s.chapters[0].nodes[0]) || null;
    const min = s.priceMode === 'free' ? '免费' : '¥' + Math.min(...(s.tickets.length ? s.tickets.map((k) => +k.price || 0) : [0])) + ' 起';
    return `<h4>玩家视角预览</h4><div class="wz-pv">
      <h5>主题卡 · 出现在模板和发现页</h5>
      <div class="card1" style="background-image:url(${s.coverV || COVER_PICKS[0]})"><span class="chip ${s.mode === 2 ? 'orange' : 'blue'} tag">${s.mode === 2 ? '自由探索' : '城市定向'}</span><div class="cap"><b>${esc(s.name || '未命名主题')}</b><span>${esc(s.sub || '一句话简介会显示在这里')} · ${s.chapters.length} 章 ${nodeCount(s)} 站 · 约 ${s.hours || 3} 小时 · ${min}</span></div></div>
      <h5>${s.mode === 2 ? '卡包里的一张卡' : '第一个站点'}</h5>
      ${first ? `<div class="card2"><img src="${s.coverV || COVER_PICKS[0]}" alt=""><div><b>${esc(first.name || '未命名站点')}</b><span>${esc(first.addr || '还没选地点')}</span><span>${esc(D.findGame(first.gameId).title)} · ${esc(D.findGame(first.gameId).sub)}</span></div></div>` : `<div class="card2"><div><b>还没有站点</b><span>在「路线与章节」里添加后，这里会显示玩家看到的站点卡</span></div></div>`}
      <h5>介绍</h5><p class="muted" style="margin:0 4px;line-height:1.55">${esc(s.desc || '主题介绍会显示在详情页。')}</p></div>`;
  }

  /* ===================================================================== 发布玩法模板 · guided */
  const GSTEPS = ['选机制', '任务内容', '判定与奖励', '预览发布'];
  const GSTATE = ['normal', 's2', 's3', 's4'];
  const MECH = [
    ['quiz', '答题', '玩家输入一个答案', '「钟楼停摆的年份是？」答案：1937', 'info'],
    ['photo', '拍照', '在指定地点拍一张符合要求的照片', '「拍下门牌上的年份」', 'camera'],
    ['scan', '扫码', '扫店里或现场的城瘾码确认到场', '「扫柜台上的城瘾码，领一张明信片」', 'qr'],
    ['choice', '选择', '从几个选项里选一个，可以有对错也可以分支', '「三扇门，你推开哪一扇？」', 'route'],
    ['code', '暗号', '对店员说出暗号，店员确认后完成', '「说出：今晚月色很好」', 'bubble'],
    ['estimate', '估算', '猜一个数字，越接近得分越高', '「这栋楼有几扇窗？」', 'sparkle'],
  ];
  let G = freshG();
  function freshG() { return { mech: '', title: '', task: '', answer: '', alts: '', photoRule: '', place: '', options: ['', '', ''], correct: 0, phrase: '', target: '', hint: '', mins: 10, people: '1-4 人', tries: 3, onWrong: 'hint', skip: true, reward: 'stamp', rewardText: '', gps: true, radius: 300, team: false, adv: false, tried: {} }; }
  const mechOf = (k) => MECH.find((m) => m[0] === k);
  function tplIssues(g) {
    const st = [[], [], [], []];
    if (!g.mech) st[0].push({ k: 'mech', t: '先选一种机制', how: '决定玩家在这个站点要做什么' });
    if (!g.title.trim()) st[1].push({ k: 'title', t: '写一个玩法名称', how: '例如「门牌年份观察」' });
    if (g.task.trim().length < 6) st[1].push({ k: 'task', t: '任务说明至少 6 个字', how: '玩家到站后读到的那句话' });
    if (g.mech === 'quiz' && !g.answer.trim()) st[1].push({ k: 'answer', t: '填写正确答案', how: '玩家输入的内容会和它比对' });
    if (g.mech === 'photo' && !g.photoRule.trim()) st[1].push({ k: 'photoRule', t: '说明照片要拍什么', how: '审核照片时以此为准' });
    if (g.mech === 'choice' && g.options.filter((o) => o.trim()).length < 2) st[1].push({ k: 'options', t: '至少两个选项', how: '' });
    if (g.mech === 'code' && !g.phrase.trim()) st[1].push({ k: 'phrase', t: '填写暗号', how: '店员会核对这句话' });
    if (g.mech === 'estimate' && !(+g.target > 0)) st[1].push({ k: 'target', t: '填写正确数值', how: '用来计算玩家的误差' });
    if (g.reward === 'text' && !g.rewardText.trim()) st[2].push({ k: 'rewardText', t: '写下完成后给的线索', how: '' });
    return st;
  }
  function tplStep1(g, iss, tried) {
    return `<div class="wz-sec"><div class="t">玩家在站点要做什么<span>选一种</span></div><div class="wz-cards" role="radiogroup" aria-label="玩法机制">${MECH.map(([k, t, sub, ex, ic]) => `<button class="wz-card${g.mech === k ? ' on' : ''}"${wz('mech', k)} role="radio" aria-checked="${g.mech === k}"><span class="art">${I(ic, 28)}</span><span class="tx"><b>${t}</b><span>${sub}</span><span class="wz-ex"><b>例</b>${ex}</span></span><span class="rd"></span></button>`).join('')}</div>
      ${tried && iss[0].length ? `<p class="wz-foot" style="color:#FFB340">${esc(iss[0][0].t)}</p>` : '<p class="wz-foot">之后还可以在高级编辑器里组合多个机制（比如先答题再拍照）。</p>'}</div>`;
  }
  function tplStep2(g, iss, tried) {
    const bad = (k) => tried && iss[1].some((x) => x.k === k);
    const err = (k) => (iss[1].find((x) => x.k === k) || {}).how;
    const m = mechOf(g.mech) || MECH[0];
    let spec = '';
    if (g.mech === 'quiz') spec = field({ key: 'g.answer', label: '正确答案', help: '不区分大小写和空格；多个答案都算对就写在下面', ph: '例如：1937', val: g.answer, required: true, bad: bad('answer'), errText: err('answer') }) + field({ key: 'g.alts', label: '也算对的答案', help: '用顿号分隔', ph: '例如：一九三七、1937年', val: g.alts });
    if (g.mech === 'photo') spec = field({ key: 'g.photoRule', label: '照片要求', help: '写清楚画面里必须出现什么，玩家拍之前会看到', ph: '例如：门牌和年份数字都要清楚可见', val: g.photoRule, area: true, max: 80, required: true, bad: bad('photoRule'), errText: err('photoRule') });
    if (g.mech === 'scan') spec = field({ key: 'g.place', label: '城瘾码放在哪里', help: '提示玩家去哪里找码；码由商家后台生成', ph: '例如：收银台左手边的亚克力牌', val: g.place, max: 40 });
    if (g.mech === 'choice') spec = `<div class="wz-f${bad('options') ? ' bad' : ''}"><label>选项${req}</label>${helper('点圆圈标记正确答案；不设对错的话，每个选项都会算完成')}${g.options.map((o, i) => `<div style="display:flex;gap:10px;align-items:center;margin-top:8px"><button class="glass-btn plain"${wz('correct', i)} aria-label="设为正确答案" style="color:${g.correct === i ? '#30D158' : 'var(--ink3)'}">${I(g.correct === i ? 'check' : 'info', 20)}</button><input class="wz-in" style="margin:0" placeholder="选项 ${i + 1}" data-wzin="g.options.${i}" value="${esc(o)}"></div>`).join('')}<button class="link" style="margin-top:10px"${wz('opt-add')}>${I('plus', 14)} 添加选项</button><span class="err">${I('warn', 14)}至少两个选项</span></div>`;
    if (g.mech === 'code') spec = field({ key: 'g.phrase', label: '暗号', help: '玩家对店员说出这句话；店员在商家端确认', ph: '例如：今晚月色很好', val: g.phrase, max: 20, required: true, bad: bad('phrase'), errText: err('phrase') });
    if (g.mech === 'estimate') spec = field({ key: 'g.target', label: '正确数值', help: '误差 10% 以内算满分', ph: '例如：48', val: g.target, mode: 'numeric', required: true, bad: bad('target'), errText: err('target') });
    return `<div class="wz-sec"><div class="t">基本</div><div class="wz-grp">
        ${field({ key: 'g.title', label: '玩法名称', help: '创作者在模板库里看到的名字', ph: '例如：门牌年份观察', val: g.title, max: 16, required: true, bad: bad('title'), errText: err('title') })}
        ${field({ key: 'g.task', label: '任务说明', help: '玩家到站后读到的那句话，越具体越好', ph: m[3].replace(/[「」]/g, ''), val: g.task, area: true, max: 120, required: true, bad: bad('task'), errText: err('task') })}
      </div></div>
      ${g.mech ? `<div class="wz-sec"><div class="t">${m[1]} · 设置</div><div class="wz-grp">${spec}</div></div>` : `<p class="wz-foot" style="margin:12px 20px 0">在第 1 步选好机制后，这里会出现对应的设置（比如答题的正确答案）。</p>`}
      <div class="wz-sec"><div class="t">提示与时长</div><div class="wz-grp">
        ${field({ key: 'g.hint', label: '提示', help: '玩家卡住时可以点开看', ph: '例如：抬头看门楣上方', val: g.hint, max: 40 })}
        <div class="wz-row"><div class="tx"><b>预计用时</b><span>显示在站点卡上</span></div>${tt.stepper(g.mins, 5, 60, 'g.mins')}<span class="muted">分钟</span></div>
      </div></div>`;
  }
  function tplStep3(g, iss, tried) {
    const bad = (k) => tried && iss[2].some((x) => x.k === k);
    const rcard = (k, t, sub) => `<button class="wz-card${g.reward === k ? ' on' : ''}"${wz('reward', k)} role="radio" aria-checked="${g.reward === k}"><span class="tx"><b>${t}</b><span>${sub}</span></span><span class="rd"></span></button>`;
    return `<div class="wz-sec"><div class="t">答错或没完成时</div><div class="wz-grp">
        <div class="wz-row"><div class="tx"><b>最多尝试次数</b><span>用完后可以跳过或看答案</span></div>${tt.stepper(g.tries, 1, 9, 'g.tries')}</div>
        <div class="wz-f">${ui.seg(['给提示', '直接显示答案', '不处理'], ['hint', 'answer', 'none'].indexOf(g.onWrong)).replace('data-seg', 'data-seg data-wzseg="g.onWrong"')}<span class="help" style="margin-top:8px">答错 ${g.tries} 次以后玩家会看到的内容</span></div>
        ${toggleRow('g.skip', '允许跳过', '跳过的站点不计分，但不影响后面的路线', g.skip)}
      </div></div>
      <div class="wz-sec"><div class="t">完成奖励</div><div class="wz-cards" role="radiogroup">${rcard('stamp', '盖一枚印章', '最常用；集章进玩家的护照')}${rcard('points', '积分', '计入排行榜，适合计分定向')}${rcard('text', '一条线索', '给出下一站的线索文字')}</div>
        ${g.reward === 'text' ? `<div class="wz-grp" style="margin-top:10px">${field({ key: 'g.rewardText', label: '线索内容', help: '完成后玩家会读到', ph: '例如：下一站在钟声曾经传到的地方', val: g.rewardText, area: true, max: 80, required: true, bad: bad('rewardText'), errText: '写下完成后给的线索' })}</div>` : ''}</div>
      <div class="wz-sec"><div class="wz-grp"><button class="wz-adv${g.adv ? ' open' : ''}"${wz('gadv')} aria-expanded="${g.adv}">高级设置 · 到场与团队 ${I('chev', 14)}</button>
        ${g.adv ? `${toggleRow('g.gps', '需要到场', `玩家要在站点 ${g.radius} 米内才能开始`, g.gps)}<div class="wz-row"><div class="tx"><b>到场范围</b><span>城区建议 300 米</span></div>${tt.stepper(g.radius, 50, 500, 'g.radius')}<span class="muted">米</span></div>${toggleRow('g.team', '团队协作', '队里任意一人完成就算全队完成', g.team)}` : ''}</div></div>`;
  }
  function tplTaskCard(g) {
    const m = mechOf(g.mech) || MECH[0];
    let act = '';
    if (g.mech === 'quiz' || g.mech === 'estimate') act = `<input class="wz-in" placeholder="${g.mech === 'estimate' ? '输入一个数字' : '写下答案'}" aria-label="答案">`;
    if (g.mech === 'photo') act = `<button class="btn primary">${I('camera', 18)}拍照</button>`;
    if (g.mech === 'scan') act = `<button class="btn primary">${I('qr', 18)}扫城瘾码</button>`;
    if (g.mech === 'choice') act = g.options.filter((o) => o.trim()).map((o) => `<button class="opt">${esc(o)}</button>`).join('') || '<span class="muted">选项会显示在这里</span>';
    if (g.mech === 'code') act = `<button class="btn primary">${I('bubble', 18)}我已说出暗号</button>`;
    return `<div class="wz-task"><small>${esc(m[1])} · 约 ${g.mins} 分钟</small><h4>${esc(g.title || '未命名玩法')}</h4><p>${esc(g.task || '任务说明会显示在这里')}</p>${act}${g.hint ? `<p class="small muted" style="margin:12px 0 0">提示：${esc(g.hint)}</p>` : ''}</div>`;
  }
  function tplStep4(g, iss) {
    const m = mechOf(g.mech);
    const rows = [[0, '机制', m ? m[1] + ' · ' + m[2] : '还没选', iss[0]], [1, '任务内容', g.title ? `${g.title} · ${g.task || '缺任务说明'}` : '还没有名称', iss[1]], [2, '判定与奖励', `最多 ${g.tries} 次 · ${{ hint: '答错给提示', answer: '答错显示答案', none: '不处理' }[g.onWrong]} · ${{ stamp: '盖章', points: '积分', text: '线索' }[g.reward]}`, iss[2]]];
    const missing = iss.reduce((n, x) => n + x.length, 0);
    return `<div class="wz-sec"><div class="t">玩家看到的任务卡</div>${tplTaskCard(g)}</div>
      <div class="wz-sec wz-rv"><div class="t">核对一遍<span>${missing ? `还差 ${missing} 项` : '全部就绪'}</span></div><div class="wz-grp">${rows.map(([i, t, v, is]) => `<div class="wz-row"><div class="tx"><b>${t}</b><span>${esc(v)}</span>${is.map((x) => `<span class="miss">${I('warn', 12)} ${esc(x.t)}</span>`).join('')}</div><button class="fix${is.length ? ' warn' : ''}"${wz('go', i)}>${is.length ? '去补全' : '修改'}</button></div>`).join('')}</div>
      <p class="wz-foot">发布后会进入你的模板库，发布主题时可以直接选用。<button class="link" data-push="template-editor">在高级编辑器中打开</button></p></div>`;
  }
  function tplRender(ctx) {
    const st = ctx.state;
    if (st === 'loading') return `<div class="wz-head"><div class="sk" style="height:30px"></div></div>${ui.skeleton('cards')}`;
    if (st === 'error') return P.ui.error({ title: '模板库暂时打不开', detail: '网络开小差了，你填的内容没有丢', label: '重试' });
    if (st === 'submitting') return `<div class="state-box"><span class="ico"><span class="topic-template-fabu-spin"></span></span><b>正在发布…</b><p>正在检查内容</p></div>`;
    if (st === 'submitted') return `<div class="state-box"><span class="ico" style="background:rgba(48,209,88,.18);color:#5BE584">${I('check', 26)}</span><b>玩法已发布</b><p>「${esc(G.title)}」已加入你的模板库，发布主题时可以选用。</p><div class="gap8" style="width:100%;margin-top:8px"><button class="btn primary"${wz('again')}>再做一个</button><button class="btn secondary" data-push="publish-topic">去发布主题</button></div></div>`;
    const cur = Math.max(0, GSTATE.indexOf(st));
    const iss = tplIssues(G);
    const tried = G.tried['g' + cur];
    const purposes = [
      ['第 1 步，共 4 步', '玩家在站点要做什么', '选一种机制。每张卡下面都有一个例子，看看哪种最接近你的想法。'],
      ['第 2 步，共 4 步', '写下任务内容', '玩家到站后读到什么、怎样算完成。右上角可以随时预览。'],
      ['第 3 步，共 4 步', '判定与奖励', '答错怎么办、完成给什么。不确定就用默认设置。'],
      ['第 4 步，共 4 步', '预览并发布', '这是玩家看到的任务卡。核对无误就发布到你的模板库。'],
    ][cur];
    const body = [tplStep1, tplStep2, tplStep3, tplStep4][cur](G, iss, tried);
    return `<div class="wz" data-wz-root="tpl">${head(GSTEPS, cur, iss.map((x) => x.length > 0), ...purposes)}${body}${cur < 3 ? bar(cur > 0, 'next', '下一步') : bar(true, 'submit', '发布玩法')}</div>`;
  }
  function tplAct(name, a, el, root) {
    const cur = Math.max(0, GSTATE.indexOf(curState(root)));
    const re = (st) => P.nav.setState(st || curState(root));
    switch (name) {
      case 'go': return re(GSTATE[+a]);
      case 'prev': return re(GSTATE[Math.max(0, cur - 1)]);
      case 'next': { const iss = tplIssues(G)[cur]; if (iss.length) { G.tried['g' + cur] = true; re(); P.toast(iss[0].t); return; } G.tried['g' + cur] = false; return re(GSTATE[cur + 1]); }
      case 'submit': { const all = tplIssues(G); const f = all.findIndex((x) => x.length); if (f >= 0) { G.tried['g' + f] = true; P.toast('还有内容没填完：' + all[f][0].t); return re(GSTATE[f]); } re('submitting'); setTimeout(() => P.nav.setState('submitted'), 1100); return; }
      case 'again': G = freshG(); return re('normal');
      case 'mech': { const first = !G.mech; G.mech = a; const m = mechOf(a); if (first && !G.task) G.task = ''; re(); if (first) setTimeout(() => P.toast('已选「' + m[1] + '」，点下一步填写内容'), 50); return; }
      case 'correct': G.correct = +a; return re();
      case 'opt-add': G.options.push(''); return re();
      case 'reward': G.reward = a; return re();
      case 'gadv': G.adv = !G.adv; return re();
      case 'tog': { const k = a.replace(/^g\./, ''); G[k] = !G[k]; el.classList.toggle('on', G[k]); el.setAttribute('aria-pressed', String(G[k])); return; }
      case 'preview': return P.openSheet('wz-tpl-preview');
      default:
    }
  }

  /* ===================================================================== shared binding */
  function curState(root) { const m = location.hash.match(/state=([\w-]+)/); return (root && root.dataset.wzState) || (m ? m[1] : 'normal'); }
  function setPath(kind, path, v) {
    if (kind === 'tpl' || path.startsWith('g.')) {
      const p = path.replace(/^g\./, '').split('.');
      if (p[0] === 'options') G.options[+p[1]] = v; else G[p[0]] = (p[0] === 'mins' || p[0] === 'tries' || p[0] === 'radius') ? +v : v;
      return;
    }
    const s = S(); const p = path.split('.');
    if (p[0] === 'tk') { const k = s.tickets[+p[1]]; if (k) k[p[2]] = p[2] === 'name' ? v : v.replace(/[^\d.]/g, ''); return; }
    if (p[0] === 'dates') { s.dates[p[1]] = v; return; }
    s[p[0]] = (p[0] === 'hours' || p[0] === 'passMin') ? +v : v;
  }
  function bindWizard(kind) {
    return (root, ctx) => {
      root.dataset.wzState = ctx.state;
      root.querySelectorAll('textarea.wz-in').forEach(autogrow);
      root.addEventListener('input', (e) => {
        const inp = e.target.closest('[data-wzin]'); if (!inp) return;
        setPath(kind, inp.dataset.wzin, inp.value); autogrow(inp);
        const f = inp.closest('.wz-f'); if (f) { f.classList.remove('bad'); const n = f.querySelector('[data-wzn]'); if (n) n.textContent = inp.value.length + '/' + inp.maxLength; }
        if (kind === 'topic' && /^tk\./.test(inp.dataset.wzin)) { const s = S(); const pr = root.querySelector('.wz-price b'); if (pr) pr.textContent = '¥' + Math.min(...s.tickets.map((k) => +k.price || 0)) + ' 起'; const sp = root.querySelector('.wz-price span'); if (sp) sp.textContent = `玩家在主题卡上看到的价格 · 共 ${s.tickets.reduce((n, k) => n + (+k.stock || 0), 0)} 张${s.tickets.length > 1 ? ` · ${s.tickets.length} 个票种` : ''}`; }
      });
      root.addEventListener('tt-change', (e) => { setPath(kind, e.detail.key, e.detail.value); });
      root.querySelectorAll('[data-wzseg]').forEach((seg) => seg.addEventListener('click', (e) => {
        const b = e.target.closest('button[data-p]'); if (!b) return;
        const key = seg.dataset.wzseg; const i = +b.dataset.p;
        if (key === 'passRule') { S().passRule = i ? 'count' : 'all'; setTimeout(() => P.nav.setState(curState(root)), 260); }
        if (key === 'g.onWrong') { G.onWrong = ['hint', 'answer', 'none'][i]; const h = seg.parentElement.querySelector('.help'); if (h) h.textContent = `答错 ${G.tries} 次以后玩家会看到的内容`; }
      }));
      root.addEventListener('click', (e) => {
        const b = e.target.closest('[data-wz]'); if (!b || !root.contains(b)) return;
        e.preventDefault(); e.stopPropagation();
        (kind === 'tpl' ? tplAct : topicAct)(b.dataset.wz, b.dataset.a, b, root);
      }, true);
    };
  }

  /* ===================================================================== page wiring */
  // keep the full editors / intro under new ids, then turn the entry ids into the guided flows
  const oldTopic = P.pages['publish-topic'];
  if (oldTopic && !P.pages['publish-topic-editor']) {
    P.page(Object.assign({}, oldTopic, { id: 'publish-topic-editor', title: '章节与站点', states: ['step2', 'normal', 'step3'].concat(oldTopic.states.filter((x) => !['step2', 'normal', 'step3'].includes(x))) }));
    const odef = P.pages['publish-topic-editor']; const oRender = oldTopic.render;
    odef.render = (ctx) => oRender(Object.assign({}, ctx, { state: ctx.state === 'normal' ? 'normal' : ctx.state }));
  }
  const oldTpl = P.pages['publish-template'];
  if (oldTpl && !P.pages['publish-template-intro']) P.page(Object.assign({}, oldTpl, { id: 'publish-template-intro', title: '创建节点玩法 · 封面' }));

  Object.assign(P.pages['publish-topic'], {
    title: '发布主题', large: false,
    states: ['normal', 's2', 's3', 's4', 's5', 'draft', 'submitting', 'submitted', 'failed', 'loading', 'signed-out'],
    refs: { normal: 'B48-fabu-step1', s3: 'B49-fabu-step2', s4: 'B50-fabu-step3' },
    nav: { title: '发布主题', right: [{ icon: 'eye', label: '预览', on: { sheet: 'wz-preview' } }, { icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '保存草稿', state: 'draft' }, { t: '打开完整编辑器', push: 'publish-topic-editor' }, { t: '从模板开始', state: 'normal' }] } } }] },
    sheets: Object.assign({}, oldTopic ? oldTopic.sheets : {}, { 'wz-preview': () => ({ full: true, html: topicPreview() }) }),
    render: topicRender,
    bind: bindWizard('topic'),
  });
  Object.assign(P.pages['publish-template'], {
    title: '发布玩法模板', large: false,
    states: ['normal', 's2', 's3', 's4', 'submitting', 'submitted', 'loading', 'error'],
    refs: { normal: 'B45-template-intro', s2: 'B52-temp-init' },
    nav: { title: '发布玩法模板', right: [{ icon: 'eye', label: '预览', on: { sheet: 'wz-tpl-preview' } }, { icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '打开高级编辑器', push: 'template-editor' }, { t: '看看别人做的玩法', push: 'template' }, { t: '清空重来', destructive: true, dialog: { title: '清空这个玩法？', msg: '已填写的内容会被清空。', ok: '清空', danger: true, then: { state: 'normal', toast: '已清空' } } }] } } }] },
    sheets: Object.assign({}, oldTpl ? oldTpl.sheets : {}, { 'wz-tpl-preview': () => ({ html: `<h4>玩家看到的任务卡</h4><div class="wz-pv">${tplTaskCard(G)}</div>` }) }),
    render: tplRender,
    bind: bindWizard('tpl'),
  });
  Object.assign(P.stateNames, { s2: '第 2 步', s3: '第 3 步', s4: '第 4 步', s5: '第 5 步', submitted: '已提交' });
})(window.Proto);
