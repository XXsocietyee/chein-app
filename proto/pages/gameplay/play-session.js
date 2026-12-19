/* gameplay · /pages/play/index — the play runtime (city mode「城市定向」 story stream + free mode「自由探索」 card pack).
   Screens ported from the game prototype (core.js brief/flyover/top bar, stop.js stop sheet, panel tools, finale.js) with
   the mini-program's copy and states (empty mask variants, route banners, finish sheet). A per-session state object S keeps
   progress so answering a stop really marks it done, fills the backpack and moves the chapter on. */
(function (P) {
  'use strict';
  const GP = P.gp; const ui = P.ui; const esc = P.esc; const I = P.icon;
  const S = (GP.S = { done: {}, points: 0, items: [], ci: 0, hints: 0, pack: false, run: true, cur: null, results: {} });
  const ITEMS = ['🍡 一块桂花糕', '📮 旧明信片', '🐾 猫爪贴纸', '🍵 一杯热茶', '🔑 铜钥匙', '🎫 老电影票', '🌿 梧桐叶书签', '📷 胶片一卷'];
  const th = () => GP.theme();
  const allStops = () => GP.stops(th());
  const lookWrap = (inner, extra) => `<div class="${GP.lookClass()}" style="${GP.lookStyle()};--gp-cover:url(${th().cover})${extra || ''}">${inner}</div>`;
  const doneCount = () => allStops().filter((s) => S.done[s.id]).length;
  const playable = () => th().chapters.filter((c) => !c.end);

  GP.onKitDone = (root, o) => {
    const top = GP.top();
    if (!S.cur || S.done[S.cur] || !top || top.dataset.page !== 'play-session' || !root.closest('#sheet')) return;
    S.done[S.cur] = true; S.points += (o && o.points) || 30;
    const tries = +root.dataset.tries || 1;
    S.results[S.cur] = root.dataset.kit === 'branch' ? '已选择' : tries > 1 ? '解开 · 第 ' + tries + ' 次' : '解开';
    if (tries <= 1 && root.dataset.kit !== 'branch') S.items.push(ITEMS[S.items.length % ITEMS.length]);
  };
  GP.onKitContinue = () => {
    P.closeOverlays();
    const top = GP.top(); if (!top || top.dataset.page !== 'play-session') { P.toast('已记在你的收藏里'); return; }
    const last = S.items[S.items.length - 1];
    setTimeout(() => { P.nav.setState('normal'); if (last && S._lastToast !== last) { S._lastToast = last; P.toast('背包 +1 · ' + last.split(' ')[1]); } }, 260);
  };

  /* ---------- HUD (top bar of the story stream: back · title · progress · backpack · companion · more) ---------- */
  const hud = (title) => `<div class="gameplay-hud"><button class="glass-btn" data-dialog='${esc(JSON.stringify({ title: '回到主题列表？', msg: '进度会保存在这一站，回来时从这里继续。', cancel: '留在故事里', ok: '回到主题', then: { back: '' } }))}' aria-label="返回">${I('back', 21)}</button><span class="t">${esc(title)}</span><button class="glass-btn" data-sheet="music" aria-label="背景音乐">${I('gp-music', 19)}</button></div>
    <div class="gameplay-chiprow"><span class="gameplay-pill" data-sheet="record" role="button" style="cursor:pointer">${doneCount()}/${allStops().length}</span><button class="glass-btn" style="width:38px;height:38px" data-sheet="bag" aria-label="背包">${I('gp-backpack', 17)}</button><button class="glass-btn" style="width:38px;height:38px;font:700 13px var(--sys)" data-sheet="guide" aria-label="和白袜团长说话">猫</button><button class="glass-btn" style="width:38px;height:38px" data-sheet="tools" aria-label="更多">${I('ellipsis', 17)}</button></div>`;

  const nodeCard = (s, i) => {
    const done = S.done[s.id];
    return `<div class="gameplay-nx${done ? ' done' : ''}" ${done ? `data-gp="station" data-id="${s.id}"` : `data-gp="open-stop" data-id="${s.id}"`} role="button" tabindex="0"><div class="m">${GP.map({ img: 'assets/gameplay/map-9914601-dark.jpg', pins: GP.routePins.slice(Math.max(0, s.num - 2), s.num + 1).map((p, k) => Object.assign({ label: s.num - 1 + k }, p)), done: 0, streets: false, cls: '' })}<span class="gameplay-pill" style="position:absolute;left:6px;bottom:6px;height:22px;font-size:12px" data-gp="map-popup">${I('map', 12)}地图</span></div><div class="b"><span class="gameplay-k">${done ? `第 ${s.num} 站 · 已完成` : `下一站 · 第 ${s.num} 站 · 步行约 ${3 + (s.num % 4)} 分钟`}</span><b>${esc(s.name)}</b>${done ? `<span class="gameplay-sub">✓ ${esc(S.results[s.id] || '已完成')}</span>` : `<span class="gameplay-sub" style="display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden">${esc(s.addr)}</span><div class="go"><span class="gameplay-pill white" style="height:30px">到了，开始</span><button class="link" style="background:none;border:0;color:inherit;cursor:pointer" data-gp="tn-open" data-tn="story" data-id="${s.id}">开始导航</button><button class="link" style="background:none;border:0;color:inherit;opacity:.7;cursor:pointer" data-gp="how-to" data-id="${s.id}">怎么走</button></div>`}</div></div>`;
  };

  /* story stream for chapter ci */
  function stream(ci) {
    const t = th(); const c = t.chapters[ci] || t.chapters[0];
    const stops = GP.chapterStops(t, ci);
    const chDone = stops.every((s) => S.done[s.id]);
    const imgs = ['ch-9914611', 'ch-9914612', 'ch-9914613'];
    const blocks = c.blocks.map((b) => {
      if (b.k === 'text') return `<p class="gameplay-p">${esc(b.text)}</p>`;
      if (b.k === 'node') { const s = t.nodes[b.id]; return s ? nodeCard(Object.assign({ id: b.id }, s)) : ''; }
      if (b.k === 'optional') return `<details class="gameplay-card" style="margin:14px 0"><summary style="cursor:pointer;font-weight:600">延伸阅读 · ${esc(b.who)}</summary><p class="gameplay-p" style="margin-top:10px;font-size:13px">${esc(b.text)}</p></details>`;
      if (b.k === 'image') return `<div class="gameplay-card gameplay-tap" style="margin:14px 0;display:flex;gap:12px;align-items:center" data-sheet="evidence"><div style="width:56px;height:56px;border-radius:12px;background:url(assets/gameplay/${imgs[ci % 3]}.jpg) center/cover"></div><div><div class="gameplay-k">证据卡</div><b>${esc(b.alt.replace('证据卡：', ''))}</b></div></div>`;
      return '';
    }).join('');
    const end = chDone ? `<div class="gameplay-card gameplay-rise" style="text-align:center;margin:26px 0"><div class="gameplay-k">${ci + 1 >= playable().length ? '本章走完 · 去看结局' : '本章走完'}</div><div class="gameplay-h2">${esc(c.name)}</div><button class="btn primary" style="margin-top:10px" ${ci + 1 >= playable().length ? 'data-state="success"' : 'data-gp="next-chapter"'}>继续故事</button></div>`
      : `<div class="gameplay-sub" style="text-align:center;margin:26px 0">下滑 · 继续上路</div>`;
    return `${hud(t.name + ' · ' + c.name)}<div class="gameplay-wrap"><div style="height:200px;border-radius:22px;background:url(assets/gameplay/${imgs[ci % 3]}.jpg) center/cover;margin-bottom:16px" data-sheet="lightbox" role="button" aria-label="查看图片"></div><div class="gameplay-k">第${GP.cn(ci + 1)}章</div><div class="gameplay-h1">${esc(c.name)}</div><p class="gameplay-sub" style="margin:0 0 18px">${P.lang && P.lang() === 'en' ? `${stops.length} stops · about ${stops.length * 9} min` : `本章要走 ${stops.length} 站 · 约 ${stops.length * 9} 分钟`}</p>${blocks}${end}</div>
      <div style="height:120px" aria-hidden="true"></div><div class="gp-dock" style="position:sticky;bottom:0;display:flex;justify-content:flex-end;align-items:center;gap:10px;padding:12px 16px 30px;pointer-events:none;z-index:5"><button class="gameplay-pill white" style="height:44px;padding:0 18px;pointer-events:auto;cursor:pointer;border:0" data-toggle="边走边听已开启" aria-label="边走边听">${I('play', 14)} 边走边听</button></div>`;
  }

  /* blocking empty mask of the mini-program (.play-empty) */
  const mask = (tip, primary, secondary) => `<div style="position:absolute;inset:0;background:rgba(13,13,13,.94);display:grid;place-items:center;padding:24px"><div style="width:300px;padding:32px 24px;border-radius:16px;background:var(--elev);text-align:center"><p style="margin:0 0 20px;font-size:15px;line-height:1.6">${esc(tip)}</p>${primary ? `<button class="btn primary"${GP.a(primary[1])}>${esc(primary[0])}</button>` : ''}${secondary ? `<button class="btn secondary" style="margin-top:10px"${GP.a(secondary[1])}>${esc(secondary[0])}</button>` : ''}</div></div><button class="glass-btn" style="position:absolute;left:16px;top:60px" data-back aria-label="返回">${I('back', 21)}</button>`;

  function intro() {
    const t = th(); const s0 = allStops()[0];
    return `<div class="gameplay-full" style="background:#000"><div style="position:absolute;inset:0;background:url(${t.cover}) center/cover;opacity:.55"></div><div style="position:absolute;inset:0;background:linear-gradient(transparent 20%,rgba(0,0,0,.92) 62%)"></div>
      <div class="gameplay-hud" style="background:none"><button class="glass-btn" data-back aria-label="返回">${I('back', 21)}</button><span class="t">${esc(t.name)}</span><span style="width:44px"></span></div>
      <div style="position:absolute;left:20px;right:20px;bottom:36px" class="gameplay-rise"><div class="gameplay-k">出发前 · 午后 · ${esc(t.city)}</div><div class="gameplay-h1" style="font-size:40px">${esc(t.name)}</div><p class="gameplay-sub" style="font-size:15px;color:rgba(255,255,255,.8)">${esc(t.subtitle)}</p>
      <div class="gameplay-stats">${GP.stat(t.km, '公里')}${GP.stat(t.mins, '分钟')}${GP.stat(allStops().length, '站')}${GP.stat(1930, '年')}</div>
      <p style="font-size:13px;line-height:1.6;margin:8px 0">这条线有 <b>3 个视角</b>：周伯 · 林眠 · 小苏。合起来才能破案。</p>
      <div class="row" style="margin:12px 0 22px;align-items:flex-start">${I('pin', 18)}<div><b>第一站 · ${esc(s0.name)}</b><div class="gameplay-sub">${esc(s0.addr)}</div></div></div>
      <button class="btn primary" style="background:#F2E6CF;color:#111" data-state="flight">看路线，出发</button><button class="btn" style="background:none;color:#fff;height:46px;width:100%;margin-top:6px" data-sheet="guide">先听白袜团长说两句</button></div></div>`;
  }
  function flight() {
    const t = th();
    return `<div class="gameplay-full" style="background:#0b0d12">${GP.map({ img: 'assets/gameplay/map-9914601-dark.jpg', pins: GP.routePins, done: GP.routePins.length - 2, streets: false, color: '#F2E6CF', ps: 0.6 })}<span class="gameplay-pill" style="position:absolute;top:64px;left:50%;transform:translateX(-50%)">${allStops().length} / ${allStops().length} 关</span><span class="gameplay-sub" style="position:absolute;right:12px;bottom:8px;font-size:12px">© OpenStreetMap 贡献者</span>
      <div class="gameplay-card gameplay-rise" style="position:absolute;left:16px;right:16px;bottom:40px;background:rgba(22,22,26,.92);backdrop-filter:blur(20px);animation-delay:1.6s"><div class="gameplay-k" style="text-align:center">${esc(t.city)} · 一条步行路线</div><div class="gameplay-h2" style="text-align:center">${esc(t.name)}</div><div class="gameplay-stats" style="justify-content:space-around">${GP.stat(t.km, '公里')}${GP.stat(t.mins, '分钟')}${GP.stat(allStops().length, '站')}${GP.stat(allStops().length - 1, '个玩法')}</div>
      ${playable().map((c, i) => `<div class="between" style="padding:7px 0;font-size:13px"><span><span class="gameplay-pill" style="height:22px;width:22px;padding:0;justify-content:center;margin-right:8px">${GP.cn(i + 1)}</span>${esc(c.name)}</span><span class="gameplay-sub">${GP.chapterStops(t, i).length} 站</span></div>`).join('')}
      <button class="btn primary" style="margin-top:12px" data-state="gate">进入第一章</button></div></div>`;
  }
  function gate() {
    const t = th(); const c = t.chapters[S.ci] || t.chapters[0];
    return `<div class="gameplay-full gameplay-flip" style="display:grid;place-items:center;padding:24px" data-gp="gate-open"><div class="in gameplay-rise" style="width:100%"><div class="gameplay-card" style="padding:0;overflow:hidden;cursor:pointer"><div style="height:280px;background:url(assets/gameplay/ch-${c.id}.jpg) center/cover,#222"></div><div style="padding:20px"><div class="gameplay-k">${S.ci === 0 ? '序章' : '第' + GP.cn(S.ci + 1) + '章'}</div><div class="gameplay-h1">${esc(c.name)}</div><p class="gameplay-sub" style="font-size:13px;line-height:1.6">${esc(c.desc)}</p><div class="gameplay-sub" style="text-align:center;margin-top:12px">轻点翻开这一章</div></div></div></div></div>`;
  }
  function leg() {
    const t = th(); const ci = Math.min(S.ci, playable().length - 1); const s = GP.chapterStops(t, ci)[0] || allStops()[0];
    return `<div class="gameplay-full" style="background:#0b0d12">${GP.map({ img: 'assets/gameplay/map-9914601-dark.jpg', pins: GP.routePins, done: Math.max(0, s.num - 2), streets: false, ps: 0.6, me: { x: GP.routePins[Math.max(0, s.num - 2)].x - 3, y: GP.routePins[Math.max(0, s.num - 2)].y + 2 } })}
      <div class="gameplay-hud" style="background:linear-gradient(#000a,transparent)"><button class="glass-btn" data-dialog='${esc(JSON.stringify({ title: '回到主题列表？', msg: '进度会保存在这一站，回来时从这里继续。', cancel: '留在故事里', ok: '回到主题', then: { back: '' } }))}' aria-label="返回">${I('back', 21)}</button><span class="t">${esc(t.name)} · 第${GP.cn(ci + 1)}章</span><span class="gameplay-pill">约 5 分钟</span></div>
      <div class="gameplay-card gameplay-rise" style="position:absolute;left:12px;right:12px;bottom:34px;background:rgba(28,28,32,.94)"><div class="between"><div><div class="gameplay-k">第${GP.cn(ci + 1)}章 · 下一站</div><div class="gameplay-h2">${esc(s.name)}</div></div><div style="text-align:right"><b style="font:700 24px var(--cond)">5 分</b><div class="gameplay-sub">步行 · 350 米</div></div></div><div class="row gameplay-sub" style="margin:6px 0 14px">${I('pin', 14)}${esc(s.addr)}</div><div class="row"><button class="btn primary" data-gp="tn-open" data-tn="story">开始导航</button><button class="btn secondary" data-gp="leg-start">开始第${GP.cn(ci + 1)}章</button></div></div></div>`;
  }
  function journal() {
    const t = th();
    return lookWrap(`${hud(t.name + ' · 旅程手记')}<div class="gameplay-wrap"><div class="gameplay-card" style="background:rgba(40,40,44,.6);backdrop-filter:blur(20px)"><button class="gameplay-sheetx" data-state="normal" aria-label="关闭">${I('xmark', 14)}</button><div class="gameplay-h2" style="margin-top:20px">旅程手记</div>
      ${[['身份', '值班的新邻居'], ['精力', '8 / 10'], ['幸运', '3'], ['已走', `${doneCount()} 站 · ${t.km} 公里`]].map(([k, v]) => `<div class="gameplay-kv"><span>${k}</span><b>${v}</b></div>`).join('')}
      ${playable().map((c, ci) => `<div class="gameplay-k" style="margin:18px 0 4px">第${GP.cn(ci + 1)}章 · ${esc(c.name)}</div>${GP.chapterStops(t, ci).map((s) => { const open = S.done[s.id] || ci <= S.ci; return `<div class="gameplay-kv"${open ? ` style="cursor:pointer" data-gp="open-story" data-id="${s.id}"` : ''}><span style="flex:0 0 52px">${S.done[s.id] ? '第 ' + s.num + ' 站' : '未到'}</span><div style="flex:1;min-width:0"><b>${esc(s.name)}</b><div class="gameplay-sub" style="white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${open ? esc(s.story.slice(0, 40)) : '走到这里才能看'}</div></div>${open ? I('chev', 12) : I('lock', 14)}</div>`; }).join('')}`).join('')}</div></div>`);
  }
  function story() {
    const s = allStops().find((x) => x.id === S.story) || allStops()[0];
    return lookWrap(`<div class="gameplay-full" style="display:grid;align-items:end;padding:16px 16px 36px"><div style="position:absolute;inset:0;background:url(assets/gameplay/ch-9914611.jpg) center/cover;opacity:.25"></div><div class="gameplay-card gameplay-rise" style="background:var(--gp-bg);border:1px solid rgba(255,255,255,.1)"><button class="gameplay-sheetx" data-state="normal" aria-label="关闭">${I('xmark', 14)}</button><div class="gameplay-k">第 ${s.num} 站 · 故事</div><div class="gameplay-h2">${esc(s.name)}</div><p class="gameplay-p" style="font-size:15px">${esc(s.story)}</p><p class="gameplay-p" style="font-size:15px;opacity:.8">${esc(s.pass)}</p><button class="btn primary" data-state="normal">回到故事</button></div></div>`);
  }
  function finish(ended) {
    const t = th(); const d = doneCount() || (ended ? 5 : allStops().length); const all = !ended;
    const today = new Date(); const wk = '日一二三四五六'[today.getDay()];
    return `<div style="background:#000;min-height:100%;padding-bottom:30px"><div class="gameplay-hud" style="background:none"><button class="glass-btn" data-back aria-label="返回">${I('back', 21)}</button><span class="t"></span><button class="glass-btn" data-sheet="share" aria-label="分享">${I('share', 19)}</button></div>
      <div class="pad"><div style="height:220px;border-radius:22px;overflow:hidden;position:relative">${GP.map({ img: 'assets/gameplay/map-9914601-dark.jpg', pins: GP.routePins, done: all ? 7 : d - 1, streets: false })}</div><div class="row" style="margin:10px 0"><button class="btn secondary" data-toast="已保存到相册">保存图片</button><button class="btn primary" data-sheet="share">分享</button></div>
      <div class="gameplay-sub">${today.getMonth() + 1}月${today.getDate()}日 周${wk} · ${esc(t.name)}</div><div class="between" style="align-items:flex-end"><div class="gameplay-h1" style="font-size:28px">${all ? esc(t.name) : '步高里牌楼下的重逢'}</div><span class="gameplay-pill ${all ? 'white' : ''}">${all ? '已通关' : '已结束'}</span></div>
      <div style="display:grid;grid-template-columns:1.4fr 1fr 1fr;gap:6px;margin:22px 0;align-items:end"><div><b style="font:italic 800 96px/0.9 var(--cond)" class="gameplay-count" data-to="${d}">0</b><div class="gameplay-sub">点亮站点</div></div><div>${GP.stat('1:42', '用时')}${GP.stat(t.km + ' km', '距离')}</div><div>${GP.stat(S.points || 480, '解谜分')}<span class="gameplay-sub">个人最佳 520</span></div></div>
      <div class="gameplay-card" style="background:#1C1C1E;margin-bottom:12px"><div class="gameplay-k">本局结局</div><div class="gameplay-h2">结局 · 今天不用猫主持</div><p class="gameplay-sub" style="font-size:13px;line-height:1.6;margin:0">四点二十，门楼底下不用胖猫当借口，她笑盈盈地把三位街坊请来碰了杯热茶。</p></div>
      <div class="gameplay-k" style="margin:18px 0 6px">他们怎么看你</div>${[['周伯', '“顺路的人，都是好邻居。”'], ['林眠', '“第四十八页，我画你。”'], ['小苏', '“下周四你还值班吗？”']].map(([n, q]) => `<div class="gameplay-kv"><b>${n}</b><span>${q}</span></div>`).join('')}
      <div class="gameplay-k" style="margin:18px 0 6px">每一站</div>${allStops().map((s) => `<div class="gameplay-kv"><span>第 ${s.num} 站 · ${esc(s.name)}</span><b>${S.done[s.id] ? esc(S.results[s.id] || '解开') : all ? '解开' : '跳过'}</b></div>`).join('')}
      <div class="gameplay-k" style="margin:18px 0 6px">城市探索</div><div class="gameplay-card"><div class="between"><b>探索值 +${(S.points || 480) / 10}</b><span class="gameplay-sub">再完成 2 个到 5 个主题</span></div><div class="gameplay-progress" style="margin-top:10px"><i style="width:60%"></i></div></div>
      ${ui.group([{ icon: 'book', title: '回看旅程手记', on: { state: 'journal' } }, { icon: 'medal', title: '本局成绩', sub: '暂列第 3 名', on: { push: 'orient-score' } }, { icon: 'star', title: '我的游玩记录', on: { push: 'order-list' } }, { icon: 'route', title: '再玩一次', on: { dialog: { title: '再玩一次？', msg: '会开启新的一局，这一局的记录保留在游玩记录里。', ok: '开始新一局', then: { state: 'intro' } } } }]).replace('class="group"', 'class="group" style="margin:16px 0"')}
      <div class="gameplay-k" style="margin:18px 0 6px">附近下一程</div><div class="gameplay-card gameplay-tap" style="display:flex;gap:12px" data-push="topic-detail" data-params='{"id":"t2"}'><div style="width:84px;height:84px;border-radius:12px;background:url(assets/gameplay/cover-9913601.jpg) center/cover;flex:0 0 auto"></div><div style="flex:1"><b>七封信</b><div class="gameplay-sub">上海 · 纸本 · 100 分钟</div><div class="between" style="margin-top:12px"><b>¥49</b><span class="gameplay-pill white">查看票价并购票</span></div></div></div></div>
      <div class="gameplay-dock" style="--gp-bg:#000">${all ? '<button class="btn primary" data-gp="settle">查看成绩</button><button class="btn" style="background:none;color:#fff" data-back>继续</button>' : '<button class="btn primary" data-back>继续</button>'}</div></div>`;
  }
  function free() {
    const shops = [['一只猫咖啡', '店猫领导常驻', 'ch-9914611', 'done'], ['慎成里面包房', '排队中，建议先去别家', 'ch-9914612', 'crowded'], ['嘉澜庭花店', '寻找第 48 页', 'ch-9914613', 'open'], ['步高里书店', '前路未知', 'cover-9913601', 'locked'], ['永嘉路照相馆', '拍一张合照', 'cover-9914301', 'open'], ['老洋房茶室', '前路未知', 'cover-9914001', 'locked']];
    const done = 1;
    if (!S.pack) return `<div class="gameplay-full" style="background:radial-gradient(circle at 50% 45%,#C2552B,#2a0d05 70%)"><div class="gameplay-hud" style="background:none"><button class="glass-btn" data-back aria-label="返回">${I('back', 21)}</button><span class="t"></span><span style="width:44px"></span></div><div class="gameplay-pack" data-gp="pack-open" role="button" aria-label="打开卡包">自由探索<br>· 城市附<br>近发现</div><p style="text-align:center;opacity:.8">轻点卡包，拆开今天的探索</p></div>`;
    return `<div style="min-height:100%;background:linear-gradient(rgba(0,0,0,.6),#000 50%),url(assets/gameplay/cover-9914301.jpg) center/cover"><div class="gameplay-hud" style="background:none"><button class="glass-btn" data-back aria-label="返回">${I('back', 21)}</button><span class="t"></span><button class="glass-btn" data-sheet="tools" aria-label="更多">${I('ellipsis', 19)}</button></div>
      <div class="pad gameplay-rise"><div style="font:700 24px var(--sysd)">城市附近发现</div><p class="gameplay-sub">从一只胖猫开始，逛完徐汇梧桐区的六家小店</p>
      <div class="gameplay-ring"><svg viewBox="0 0 148 148"><circle cx="74" cy="74" r="64" fill="none" stroke="rgba(255,255,255,.14)" stroke-width="10"/><circle cx="74" cy="74" r="64" fill="none" stroke="#fff" stroke-width="10" stroke-dasharray="${(402 * done) / shops.length} 402" stroke-linecap="round"/></svg><div style="text-align:center"><b style="font:700 28px var(--cond)">${done}/${shops.length}</b><div class="gameplay-sub">已完成</div></div></div>
      <div class="gameplay-sub" style="text-align:center;margin:6px 0 2px">自由探索中 · 有效期至 12月31日</div><div class="gameplay-sub" style="text-align:center">今晚身份 · 值班的新邻居 · 3 章 · 6 家商家</div>
      <div class="between" style="margin:22px 0 10px"><b>探索节点</b><button class="glass-btn" style="width:34px;height:34px" data-asheet='${esc(JSON.stringify({ items: [{ t: '我的权益', push: 'free-explore' }, { t: '入场码', sheet: 'qr' }, { t: '旅程手记', state: 'journal' }] }))}' aria-label="更多">${I('ellipsis', 16)}</button></div>
      <div class="gameplay-g2">${shops.map(([n, s, img, st], i) => `<div class="gameplay-tile${st === 'locked' ? ' locked' : ''}" style="background-image:url(assets/gameplay/${img}.jpg);height:200px;animation:gameplay-rise .5s ${i * 0.06}s var(--spring) both" ${st === 'locked' ? `data-dialog='${esc(JSON.stringify({ title: '前路未知', msg: '走到附近 300 米内，或扫店里的码解锁。', ok: '扫码解锁', then: { toast: '（演示）没有识别到门店码' } }))}'` : `data-push="play-merchant" data-params='{"id":"${i}"}'`}><span class="tr">${st === 'done' ? GP.pill('已核销', 'green') : st === 'crowded' ? GP.pill('排队中', 'red') : st === 'locked' ? I('lock', 18) : GP.pill('营业中')}</span><div class="c"><span>第${GP.cn(Math.floor(i / 2) + 1)}章</span><b>${st === 'locked' ? '前路未知' : n}</b><span>${s}</span></div></div>`).join('')}</div></div></div>`;
  }

  P.page({
    id: 'play-session', title: '游玩', area: '玩法', route: '/pages/play/index',
    states: ['normal', 'loading', 'intro', 'flight', 'gate', 'leg', 'hold', 'journal', 'story', 'success', 'free', 'ended', 'offline', 'need-pass', 'signup', 'signed-out', 'error', 'empty', 'missing-param', 'nav', 'nav-arrive', 'nav-reroute', 'nav-weak', 'nav-paused', 'lead-ended', 'lead', 'lead-follow', 'lead-retry', 'coupon', 'face-down', 'face-down-on', 'face-down-done', 'chapter-video', 'board-empty', 'clues-empty', 'team-consent'],
    refs: { normal: 'B12-play-classic', free: 'B13-play-free' },
    nav: false,
    sheets: {
      /* 12-19 v4 align (owner-1219c): rows follow the mini-program tools sheet (pages/play/index.wxml) — 联系主办 / 联系商家
         first (only dial, number not on screen), 同路的人 → 同行者榜, 暂停这一局 tap = pause, hold 3 s = end, 队伍位置 n/m;
         free explore keeps 我的权益 · 入场码 / 旅程手记 / 自动记录足迹 / 到点提醒. Helpers in zzz-1219c-play-menu.js (GP.pm). */
      tools: (ctx) => {
        const pm = GP.pm; const free = !!(pm && pm.isFree(ctx));
        const grp = (cells) => `<div class="group">${cells.filter(Boolean).map((c) => (typeof c === 'string' ? c : ui.cell(c))).join('')}</div>`;
        const L = pm ? pm.L : (zh) => zh;
        const head = `<h4>${esc(free ? L('自由探索 · 游玩工具', 'Free explore · tools') : th().name)}</h4>${!free && GP.teamBcRow ? GP.teamBcRow(ctx) : ''}${pm ? pm.contactGroup(ctx) : ''}`;
        const ticket = { icon: 'ticket', title: free ? L('入场码', 'Entry code') : L('我的权益 · 入场码', 'My perks · entry code'), sub: L('这条线附带的优惠和入场凭证', 'Perks and entry passes that come with this route'), on: { sheet: 'qr' } };
        const journal = { icon: 'book', title: L('旅程手记', 'Journey notes'), sub: L('照片、留言和路过的站', 'Photos, notes and the stops you passed'), on: { push: 'journey-report' } };
        const trail = { icon: 'pin', title: L('自动记录足迹', 'Record my trail'), sub: L('走过的路线画进手记', 'Draws the route you walked into your notes'), toggle: true };
        const remind = { icon: 'bell', title: L('到点提醒', 'Arrival alert'), sub: L('快到下一站时轻震一下', 'A light buzz when you are near the next stop'), toggle: true };
        if (free) return `${head}${grp([ticket, journal, trail, remind])}<div style="height:24px"></div>`;
        return `${head}${grp([
          { icon: 'person', title: L('同路的人', 'People on this route'), sub: L('正在走这条线的人 · 打个招呼', 'People walking this route now · say hi'), value: L('第 2 名', 'No. 2'), on: { sheet: 'board' } },
          pm ? pm.holdRow() : '',
          pm ? pm.teamRow() : '',
          { icon: 'route', title: L('切换章节', 'Switch chapter'), sub: L(`第${GP.cn(S.ci + 1)}章 · 共 ${playable().length} 章`, `Chapter ${S.ci + 1} · ${playable().length} in all`), on: { sheet: 'chapters' } },
          journal, ticket,
        ])}<div style="height:12px"></div>${ui.group([
          { icon: 'people', title: L('人物表', 'Cast'), sub: L('这条线上的人', 'The people on this route'), on: { sheet: 'cast' } },
          { icon: 'gp-bulb', title: L('提示', 'Hints'), sub: S.cur && !S.done[S.cur] ? th().nodes[S.cur].name : L('没有进行中的站', 'No stop in progress'), on: { sheet: 'hints' } },
          { icon: 'search', title: L('本局线索', 'Clues so far'), sub: L('你已经知道的', 'What you already know'), on: { sheet: 'clues' } },
          { icon: 'gift', title: L('各站奖励', 'Stop rewards'), sub: L('背包与任务', 'Bag and tasks'), on: { sheet: 'bag' } },
          { icon: 'star', title: L('本局用时 · 当前得分', 'Time · score'), sub: `0:42 · ${S.points} ${L('分', 'pts')}`, on: { push: 'orient-score' } },
          { icon: 'qr', title: L('扫码到达', 'Scan to arrive'), sub: L('到站后扫现场的码', 'Scan the code at the stop when you get there'), on: { gp: 'scan-arrive' } },
        ])}<div style="height:12px"></div>${ui.group([
          trail, remind,
          { icon: 'gp-music', title: L('背景音乐', 'Music'), sub: L('这条线自己的音乐和环境声', 'This route’s own music and ambience'), toggle: true },
          { icon: 'bubble', title: L('旁白', 'Narration'), sub: L('把故事读给你听', 'Reads the story to you'), toggle: false },
          { icon: 'sparkle', title: L('动态效果', 'Motion'), sub: L('正常播放', 'On'), toggle: true },
          { icon: 'gp-palette', title: L('外观与配色', 'Look and colours'), sub: GP.famLabel(GP.look.fam) + ' · ' + GP.palLabel(GP.look.fam, GP.look.pal), on: { push: 'theme-editor' } },
        ])}<div style="height:24px"></div>`;
      },
      bag: () => { const cap = 9; const it = S.items; return `<h4>背包</h4><div class="pad"><div class="row" style="justify-content:space-around;margin-bottom:12px">${GP.stat('♥ 5', '生命值')}${GP.stat('✦ ' + (10 + it.length), '体力')}${GP.stat('★ 3', '幸运')}</div><p class="gameplay-sub">每走完一站，会发一件这一站的东西。 · 已用 ${it.length} / ${cap} 格</p>${ui.seg(['物品', '线索', '任务'], 0, 'bag')}<div style="height:12px"></div>${ui.pane('bag', 0, it.length ? `<div class="gameplay-bag">${it.map((x, i) => `<div data-asheet='${esc(JSON.stringify({ title: x, items: [{ t: '使用', toast: '用掉了 ' + x.split(' ')[1] + ' · 体力 +1' }, { t: '收着', toast: '收好了' }, { t: '丢弃', destructive: true, dialog: { title: '丢掉 ' + x.split(' ')[1] + '？', danger: true, ok: '丢弃', then: { toast: '已丢弃' } } }] }))}' role="button" aria-label="${esc(x)}">${x.split(' ')[0]}</div>`).join('')}${'<div class="empty"></div>'.repeat(Math.max(0, cap - it.length))}</div>` : `<div class="gameplay-bag">${'<div class="empty"></div>'.repeat(6)}</div><div style="text-align:center;margin:16px 0"><b>背包还是空的</b><p class="gameplay-sub">一次答对的站会送你一件东西：吃的能回体力，护身符涨幸运。</p></div>`)}${ui.pane('bag', 1, `<div class="gameplay-card" style="margin-bottom:8px">墙上的三张启事 · 同一只猫</div><div class="gameplay-card">周伯的扇面 · 和右边那张一个笔路</div>`)}${ui.pane('bag', 2, `<div class="gameplay-kv"><span>找到白袜团长</span><b>进行中</b></div><div class="gameplay-kv"><span>拍下三张启事</span><b>${doneCount() ? '已完成' : '未完成'}</b></div>`)}<div style="height:24px"></div></div>`; },
      stop: () => {
        const s = Object.assign({ id: S.cur }, th().nodes[S.cur]);
        if (S.arrived !== S.cur) return `<h4 style="text-align:left;padding:0 20px">第 ${s.num} 站 · 就在前方</h4><div class="pad"><div class="gameplay-h2">${esc(s.name)}</div><div class="gameplay-sub">${esc(s.addr)}</div><p class="gameplay-p" style="font-size:15px;margin-top:10px">${esc(s.story)}</p><div class="row" style="gap:16px;margin-bottom:14px;font-size:13px"><button class="link" style="background:none;border:0;color:var(--link);cursor:pointer" data-gp="tn-open" data-tn="story" data-id="${s.id}">开始导航</button><button class="link" style="background:none;border:0;color:var(--link);cursor:pointer" data-gp="lock-walk">锁屏走过去</button><button class="link" style="background:none;border:0;color:var(--link);cursor:pointer" data-toast="AR 箭头：前方 120 米右转">AR 箭头</button><button class="link" style="background:none;border:0;color:var(--link);cursor:pointer" data-gp="scan-arrive">扫码到达</button></div><div class="row"><button class="btn secondary" data-close>还在路上</button><button class="btn primary" data-gp="arrive">我到了</button></div><div style="height:24px"></div></div>`;
        return { html: `<div class="pad" style="padding-top:6px"><div class="gameplay-k">第 ${s.num} 站 · ${esc(s.name)}</div>${GP.nodeKit(s)}<div style="height:24px"></div></div>`, full: true };
      },
      qr: () => `<h4>入场码</h4><div class="pad" style="text-align:center"><div class="gameplay-sub">优惠券</div><div style="font:800 40px var(--sysd)">入场</div><div class="gameplay-sub">凭码核销</div><div class="gameplay-qr">${I('qr', 160)}</div><div class="gameplay-sub">第 1 席 · 5 分钟内有效</div><div style="margin:12px 0"><b>一只猫咖啡</b><div class="gameplay-sub">永嘉路 291 弄 · 合作商家</div></div><button class="btn primary" data-busy data-busy-then='{"toast":"商家已核销"}'>现在核销！</button><button class="btn" style="background:none;color:var(--ink2);height:44px" data-toast="已切换席位">重新选择席位</button><div style="height:16px"></div></div>`,
      guide: () => `<h4>出发前</h4><div class="pad"><div class="row" style="align-items:flex-start"><div style="width:56px;height:56px;border-radius:50%;background:#F2E6CF;color:#111;display:grid;place-items:center;font:700 20px var(--sys);flex:0 0 auto">猫</div><div class="gameplay-card" style="flex:1"><b>白袜团长</b><p style="margin:6px 0 0;line-height:1.6">喵。我在三条街各有一个饭碗。今天你值班，我带路。走慢一点，红砖墙会说话。</p></div></div><input class="gameplay-input" style="margin-top:14px" placeholder="和白袜团长说话…" aria-label="说话" data-gp-chat><div class="row" style="margin-top:10px"><button class="btn secondary" data-toast="正在播放 · AI 合成语音">播放</button><button class="btn primary" data-close>出发</button></div><div style="height:24px"></div></div>`,
      chapters: () => `<h4>跳到哪一章？</h4><div class="pad">${playable().map((c, i) => `<button class="gameplay-opt${i === S.ci ? ' sel' : ''}" data-gp="jump-chapter" data-ci="${i}"><span class="o">${GP.cn(i + 1)}</span>${esc(c.name)}</button>`).join('')}<div style="height:20px"></div></div>`,
      cast: () => `<h4>人物表</h4><div class="pad">${[['周伯', '慎成里住了四十年，折扇', '“顺路就是顺路。”'], ['林眠', '画夹里四十七页都是它', '“它答应过要来的。”'], ['小苏', '每天来送猫粮', '“我只是路过。”'], ['白袜团长', '三条街的胖猫', '喵。']].map(([n, d, q]) => `<div class="gameplay-kv"><div><b>${n}</b><div class="gameplay-sub">${d}</div></div><span>${q}</span></div>`).join('')}<div style="height:24px"></div></div>`,
      hints: () => { const s = S.cur && th().nodes[S.cur]; return `<h4>提示</h4><div class="pad">${s ? s.hints.map((h, i) => `<div class="gameplay-hint">提示 ${i + 1}　${esc(h)}</div>`).join('') : '<p class="gameplay-sub" style="text-align:center">没有进行中的站</p>'}<div style="height:24px"></div></div>`; },
      clues: () => `<h4>本局线索</h4><div class="pad"><div class="gameplay-card" style="margin-bottom:8px"><div class="gameplay-k">我的身份</div><b>值班的新邻居</b><div class="gameplay-sub">状态更新于 14:18</div></div>${allStops().filter((s) => S.done[s.id]).map((s) => `<div class="gameplay-kv"><span>${esc(s.name)}</span><b>${esc(S.results[s.id])}</b></div>`).join('') || '<p class="gameplay-sub">还没有线索 · 拍下的照片和站点给的线索会收在这里。</p>'}<div style="height:24px"></div></div>`,
      peers: () => `<h4>同路的人</h4><div class="pad">${[['林野', '第 2 名', '3 站'], ['阿青', '第 4 名', '2 站']].map(([n, r, s]) => `<div class="gameplay-kv"><b>${n}</b><span>${r} · ${s}</span><button class="btn secondary small" data-push="im-chat" data-params='{"id":"${n}"}'>打个招呼</button></div>`).join('')}<div style="height:24px"></div></div>`,
      record: () => `<h4>我的游玩记录</h4><div class="pad">${[['用时', '0:42'], ['站数', doneCount() + ' / ' + allStops().length], ['答题', S.points + ' 解谜分'], ['用掉提示', S.hints + ' 次']].map(([k, v]) => `<div class="gameplay-kv"><span>${k}</span><b>${v}</b></div>`).join('')}<div style="height:24px"></div></div>`,
      music: () => `<h4>背景音乐</h4><div class="pad"><div class="gameplay-card row"><div style="width:52px;height:52px;border-radius:12px;background:url(${th().cover}) center/cover"></div><div style="flex:1"><b>${esc(th().name)} · 主题曲</b><div class="gameplay-progress" style="margin-top:8px"><i style="width:35%"></i></div></div><button class="glass-btn" data-toggle="正在播放" aria-label="播放">${I('play', 18)}</button></div><div style="height:12px"></div>${ui.group([{ title: '环境声', toggle: true }, { title: '旁白', toggle: false }])}<div style="height:24px"></div></div>`,
      evidence: () => `<h4>证据卡</h4><div class="pad"><div style="height:220px;border-radius:16px;background:url(assets/gameplay/ch-9914611.jpg) center/cover"></div><p class="gameplay-p" style="margin-top:12px">墙上的三张启事：炭笔「急寻团长」、水彩「寻找模特」、毛笔「领导失联」。画的是同一只猫。</p><button class="btn primary" data-close data-toast="已收进本局线索">收进线索</button><div style="height:20px"></div></div>`,
      lightbox: () => ({ html: `<div class="pad"><div style="height:520px;border-radius:16px;background:url(assets/gameplay/ch-9914611.jpg) center/contain no-repeat #000"></div><button class="btn secondary" style="margin-top:12px" data-close>关闭</button></div>`, full: true }),
      share: () => `<h4>分享</h4><div class="pad"><div class="gameplay-card" style="text-align:center"><div class="gameplay-k">通关</div><div class="gameplay-h2">收下白袜团长的小鱼干签</div><div style="height:200px;border-radius:12px;background:url(${th().cover}) center/cover;margin:10px 0"></div><b>${esc(th().name)}</b><div class="gameplay-sub">上海 · 8 站 · ${th().km} 公里</div></div><div class="row" style="margin-top:12px"><button class="btn secondary" data-toast="已保存到相册">存到相册</button><button class="btn primary" data-push="channel-chat" data-params='{"share":"play"}'>发到频道</button></div><div style="height:20px"></div></div>`,
      mappop: () => ({ html: `<div class="pad"><div class="gameplay-k">导航 · 第 1 站</div><div class="gameplay-h2">201 米后到达</div><div class="gameplay-sub">永嘉路红砖街角</div><div style="height:420px;border-radius:22px;overflow:hidden;margin:12px 0">${GP.map({ img: 'assets/gameplay/map-9914601-dark.jpg', pins: GP.routePins, done: doneCount() - 1, streets: false, ps: 0.7, me: { x: 78, y: 30 } })}</div><button class="btn primary" data-close>好的</button></div>`, full: true }),
      board: () => `<h4>同行者榜</h4><div class="pad" style="text-align:center"><b>这一场还没人上榜，你走一关就是第一名</b><div style="height:16px"></div><button class="btn secondary" data-close>关闭</button></div>`,
      cluebook: () => `<h4>线索册</h4><div class="pad" style="text-align:center"><p class="gameplay-sub">暂无线索，推进剧情后线索会沉淀在这里</p><button class="btn secondary" data-sheet="bag">背包</button><button class="btn" style="background:none;color:var(--ink2);height:44px" data-close>收起线索册</button></div>`,
      consent: () => `<h4>同场路线</h4><div class="pad"><div class="between" style="margin:8px 0 18px"><b>让同场队伍看到我的路线</b><button class="btn secondary small" data-toggle aria-label="让同场队伍看到我的路线">开</button></div><button class="btn primary" data-busy data-busy-then='{"state":"normal","toast":"已开始"}'>开始</button><div style="height:12px"></div></div>`,
    },
    render: ({ state }) => {
      if (state === 'nav' || (state && state.indexOf('nav-') === 0)) return GP.turnNav.view('story', state);
      const t = th();
      if (state === 'loading') return `<div style="padding-top:110px">${ui.skeleton('detail')}</div><button class="glass-btn" style="position:absolute;left:16px;top:60px" data-back aria-label="返回">${I('back', 21)}</button>`;
      if (state === 'missing-param') return mask('链接已失效', ['返回活动详情', { back: '' }]);
      if (state === 'need-pass') return mask('请先购买本主题门票后再开始', ['获取门票', { push: 'topic-pricing', params: '{"id":"t1"}' }]);
      if (state === 'signed-out') return mask('登录已过期，请重新登录', ['重新登录', { push: 'login' }]);
      if (state === 'error') return `<div class="nav"><div class="side"><button class="glass-btn plain" data-back aria-label="返回">${I('back', 21)}</button></div><span class="t" style="opacity:1">外滩夜行计划</span><div class="side r"></div></div><div style="height:60px"></div>${ui.error({ title: '游戏没有加载出来', detail: '网络开小差了。你的进度已保存在本机，重新加载后会从第 3 章继续。', label: '重新加载' })}<div class="pad"><button class="btn secondary" data-back>返回活动详情</button></div>`;
      if (state === 'signup') return mask('你还没有报名这个场次', ['去报名', { push: 'activity-detail', params: '{"id":"a1"}' }]);
      if (state === 'empty') return mask('路线配置中', null, ['返回', { back: '' }]);
      if (state === 'intro') return intro();
      if (state === 'flight') return flight();
      if (state === 'gate') return lookWrap(gate());
      if (state === 'leg') return leg();
      if (state === 'hold') return lookWrap(`<div class="gameplay-full" style="display:grid;place-items:center;text-align:center"><div><div class="gameplay-h1" style="letter-spacing:.08em">等待放行</div><div class="row" style="justify-content:center;gap:8px;margin:14px 0">${[0, 1, 2].map((i) => `<i style="width:8px;height:8px;border-radius:50%;background:currentColor;animation:gameplay-beat 1.2s ${i * 0.2}s infinite"></i>`).join('')}</div><p class="gameplay-sub">队长放行下一章后会自动打开</p></div><div style="position:absolute;left:16px;right:16px;bottom:36px" class="row"><button class="btn secondary" data-sheet="mappop" data-gp-hold>返回地图</button></div></div>${(setTimeout(() => { const t = document.querySelector('#stack > .screen:last-child'); if (t && t.dataset.page === 'play-session' && t.querySelector('[data-gp-hold]')) { P.toast('队长已放行下一章'); P.nav.setState('gate'); } }, 4500), '')}`);
      if (state === 'journal') return journal();
      if (state === 'story') return story();
      if (state === 'success') return finish(false);
      if (state === 'ended') return finish(true);
      if (state === 'free') return free();
      const note = {
        offline: `<div class="banner err" style="position:sticky;top:8px;z-index:30;margin:8px 16px 0" data-busy data-busy-then='{"state":"normal"}' role="button">${I('wifioff', 16)}路线状态暂未同步，请稍后重试</div>`,
        'lead-ended': `<div class="banner" style="position:sticky;top:8px;z-index:30;margin:8px 16px 0">本场已结束 · 你完成了 3/8 站</div>`,
        lead: `<div class="banner" style="position:sticky;top:8px;z-index:30;margin:8px 16px 0">到场 4/6 人 · 第一章<span style="margin-left:12px">队长带领中 · 工具在更多</span></div>`,
        'lead-follow': `<div class="banner" style="position:sticky;top:8px;z-index:30;margin:8px 16px 0">到场 4/6 人 · 第一章<span style="margin-left:12px">队长带队中</span></div>`,
        'lead-retry': `<button class="banner err" style="position:sticky;top:8px;z-index:30;margin:8px 16px 0;width:calc(100% - 32px);border:0;text-align:left" data-busy data-busy-then='{"state":"normal"}'>网络状态暂未刷新 · 点击重试</button>`,
        coupon: `<button class="banner" style="position:sticky;top:8px;z-index:30;margin:8px 16px 0;width:calc(100% - 32px);border:0;text-align:left" data-push="coupon-wallet"><b>已放入卡券包</b><div class="small">到店有礼 · 点击查看</div></button>`,
      }[state] || '';
      const ritual = state === 'face-down' || state === 'face-down-on' || state === 'face-down-done' ? `<div style="position:absolute;inset:0;z-index:40;background:rgba(0,0,0,.72);display:grid;place-items:center;padding:28px"><div class="card" style="width:100%;text-align:center;padding:28px 20px"><div class="gameplay-k">三十秒留白仪式</div><div style="font:800 56px var(--sysd);margin:8px 0">${state === 'face-down-done' ? '完成' : state === 'face-down-on' ? '24s' : '30s'}</div><p class="gameplay-sub">${state === 'face-down-done' ? '此刻已被轻轻接住，继续回到故事' : state === 'face-down-on' ? '静默凝视中，请保持片刻宁静…' : '将手机正面朝下静置 30 秒，听听此刻的街道'}</p>${state === 'face-down' ? '<button class="btn primary" data-state="face-down-on">静默凝视 30 秒</button>' : ''}${state === 'face-down-done' ? '<button class="btn primary" data-state="normal">继续</button>' : '<button class="btn" style="background:none;color:var(--ink2);height:44px" data-state="normal">先收起</button>'}</div></div>` : '';
      const film = state === 'chapter-video' ? `<div style="position:absolute;inset:0;z-index:40;background:#000" role="button" aria-label="跳过视频"><button class="btn secondary" style="position:absolute;top:70px;right:16px;width:auto;padding:0 16px" data-state="normal">跳过</button><button class="btn secondary" style="position:absolute;right:16px;bottom:40px;width:auto;padding:0 16px" data-toast="已开声音">开声音</button></div>` : '';
      return lookWrap(note + stream(Math.min(S.ci, playable().length - 1)) + ritual + film);
    },
    bind: (root, { state }) => {
      if (state === 'nav' || (state && state.indexOf('nav-') === 0)) { GP.turnNav.mount(root, 'story', state); return; }
      if (state === 'board-empty') setTimeout(() => { if (root.isConnected) P.openSheet('board'); }, 80);
      if (state === 'clues-empty') setTimeout(() => { if (root.isConnected) P.openSheet('cluebook'); }, 80);
      if (state === 'team-consent') setTimeout(() => { if (root.isConnected) P.openSheet('consent'); }, 80);
      if (state === 'success' || state === 'ended') { const c = root.querySelector('.gameplay-count'); if (c) GP.countUp(c, +c.dataset.to, 1200); }
      if (state === 'flight') { const t = setTimeout(() => {}, 0); clearTimeout(t); }
    },
  });

  GP.on('open-stop', (el, e) => { if (e.target.closest('[data-gp="how-to"],[data-gp="map-popup"],[data-gp="tn-open"]')) return; S.cur = el.dataset.id; S.arrived = el.dataset.id; P.openSheet('stop'); });
  GP.on('how-to', (el) => { S.cur = el.dataset.id; S.arrived = null; P.openSheet('stop'); });
  GP.on('map-popup', () => P.openSheet('mappop'));
  GP.on('arrive', () => { S.arrived = S.cur; P.closeOverlays(); setTimeout(() => P.openSheet('stop'), 320); });
  GP.on('scan-arrive', () => { P.closeOverlays(); P.toast('已扫到这一站的二维码'); const nx = allStops().find((s) => !S.done[s.id]); if (nx) { S.cur = nx.id; S.arrived = nx.id; setTimeout(() => P.openSheet('stop'), 600); } });
  GP.on('lock-walk', () => { P.closeOverlays(); P.toast('锁屏走过去 · 到达时轻敲手腕'); setTimeout(() => { S.arrived = S.cur; P.openSheet('stop'); }, 1400); });
  GP.on('next-chapter', () => { S.ci = Math.min(S.ci + 1, playable().length - 1); GP.turnNav.key = 'story'; GP.turnNav.patch = null; GP.turnNav._armed = { page: 'play-session', state: 'normal', pop: false }; P.nav.setState('nav'); });
  GP.on('leg-start', () => P.nav.setState('gate'));
  GP.on('gate-open', (el) => { el.classList.add('on'); setTimeout(() => P.nav.setState('normal'), GP.reduced() ? 50 : 520); });
  GP.on('jump-chapter', (el) => { S.ci = +el.dataset.ci; P.closeOverlays(); setTimeout(() => P.nav.setState('gate'), 300); });
  GP.on('open-story', (el) => { S.story = el.dataset.id; P.nav.setState('story'); });
  GP.on('released', () => { P.toast('队长已放行下一章'); setTimeout(() => P.nav.setState('gate'), 500); });
  GP.on('settle', () => P.nav.push('orient-score'));
  GP.on('pack-open', (el) => { el.classList.add('burst'); GP.haptic(); setTimeout(() => { S.pack = true; P.nav.setState('free'); }, GP.reduced() ? 50 : 600); });
  document.addEventListener('keydown', (e) => { if (e.key === 'Enter' && e.target.matches('[data-gp-chat]') && e.target.value.trim()) { const v = e.target.value.trim(); e.target.value = ''; e.target.insertAdjacentHTML('beforebegin', `<div class="gameplay-card gameplay-rise" style="margin-top:8px;text-align:right">${esc(v)}</div><div class="gameplay-card gameplay-rise" style="margin-top:6px">喵。往前走两个路口，红砖墙后面就是。</div>`); } });

  /* ---------- kit gallery (/pages/play/index?mock=1 shots F42–F105) ---------- */
  const kitStates = GP.KIT_ORDER;
  P.page({
    id: 'play-kit', title: '玩法', area: '玩法', route: '/pages/play/index?mock=1',
    states: kitStates, refs: Object.fromEntries(kitStates.filter((k) => GP.kits[k].ref).map((k) => [k, GP.kits[k].ref])),
    nav: { title: '玩法 · 全部', right: [{ icon: 'filter', label: '切换玩法', on: { sheet: 'all' } }] },
    sheets: { all: () => `<h4>玩法 · ${kitStates.length} 种</h4><div class="pad">${['问答', '推理', '互动', '挑战', '决定', '营销'].map((c) => `<div class="gameplay-k" style="margin:12px 0 6px">${c}</div><div class="row" style="flex-wrap:wrap;gap:6px">${kitStates.filter((k) => GP.kits[k].cat === c).map((k) => `<button class="btn secondary small" data-state="${k}">${GP.kits[k].name}</button>`).join('')}</div>`).join('')}<div style="height:24px"></div></div>` },
    render: ({ state }) => {
      const k = GP.kits[state] || GP.kits.qa;
      const i = kitStates.indexOf(state in GP.kits ? state : 'qa');
      return lookWrap(`<div class="gameplay-wrap" style="padding-top:8px"><div class="gameplay-card" style="background:rgba(40,40,44,.55);backdrop-filter:blur(20px)">${k.render()}</div><div class="row" style="margin-top:14px"><button class="btn secondary" data-state="${kitStates[(i + kitStates.length - 1) % kitStates.length]}">‹ 上一种</button><button class="btn secondary" data-state="${kitStates[(i + 1) % kitStates.length]}">下一种 ›</button></div><p class="gameplay-sub" style="text-align:center">${k.cat} · ${k.name} · ${i + 1}/${kitStates.length}</p></div>`);
    },
  });
})(window.Proto);
