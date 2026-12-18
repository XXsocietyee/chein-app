/* Bet 4 — recaps. game-recap (Spotify Wrapped stories: bars, tap / hold, one fact per page, share card last;
   route page reuses the P.replay trace), crew-diary (Retro weekly album + Pikmin Bloom lifelog weekday bar and
   weekly lookback), year-review (Spotify Wrapped sequence + Letterboxd stat pages and firsts + Strava Year in Sport
   distance comparison). Sharing always goes through the system share sheet (bp-share); nothing rewards sharing. */
(function (P) {
  'use strict';
  const BP = P.bp, esc = P.esc, I = P.icon, at = BP.at;
  const ROUTE = [[40, 250], [70, 214], [96, 196], [120, 160], [150, 150], [182, 128], [210, 132], [238, 104], [262, 96], [292, 120], [318, 112], [340, 84], [362, 60]];
  const STOPS = [[70, 214], [120, 160], [182, 128], [238, 104], [292, 120], [362, 60]];
  const routeSvg = () => `<svg class="bpr-route" viewBox="0 0 400 300" aria-hidden="true"><path d="M${ROUTE.map((p) => p.join(' ')).join(' L')}" pathLength="1" fill="none" stroke="#7FD4C6" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/>${STOPS.map(([x, y], i) => `<g class="bpr-stop" style="--d:${i}" transform="translate(${x} ${y})"><rect x="-11" y="-11" width="22" height="22" rx="5" fill="#C8102E" stroke="#EFE6D2" stroke-width="2"/><text y="5" text-anchor="middle" font-size="12" font-weight="900" fill="#EFE6D2" font-family="Songti SC,serif">${i + 1}</text></g>`).join('')}</svg>`;
  const top = (label) => `<div class="bps-top"><span>${BP.seal('城', 'base', 24)}</span><span class="sp">${esc(label)}</span><button class="glass-btn" data-back aria-label="关闭">${I('xmark', 16)}</button></div>`;
  const shareBtn = (title, sub, art) => `<button class="btn secondary"${at({ 'bp-share-cfg': { title, sub, art: art || '' } })}>${I('share', 18)}分享这一页</button>`;
  document.addEventListener('click', (e) => { const b = e.target.closest('[data-bp-share-cfg]'); if (!b) return; e.stopPropagation(); BP.openShare(JSON.parse(b.dataset.bpShareCfg)); }, true);
  const ratioSeg = (cur) => `<div class="bp-sh-seg" role="radiogroup" aria-label="图片比例">${[['916', '9:16'], ['34', '3:4']].map(([k, t]) => `<button role="radio" aria-checked="${cur === k}" class="${cur === k ? 'on' : ''}" data-bpr-ratio="${k}">${t}</button>`).join('')}</div>`;
  document.addEventListener('click', (e) => {
    const b = e.target.closest('[data-bpr-ratio]'); if (!b) return;
    const box = b.closest('.bps-slide'); if (!box) return;
    box.querySelectorAll('[data-bpr-ratio]').forEach((x) => { x.classList.toggle('on', x === b); x.setAttribute('aria-checked', String(x === b)); });
    const c = box.querySelector('.bpr-final'); if (c) { c.classList.remove('r34', 'r916'); c.classList.add('r' + b.dataset.bprRatio); }
    BP.share.ratio = b.dataset.bprRatio;
  });

  /* ======================= game-recap (E · story cover) ======================= */
  const GR = ['normal', 'stations', 'stamps', 'photos', 'numbers', 'persona'];
  const st0 = BP.set.stamps;
  P.page({
    id: 'game-recap', title: '本局回顾', area: BP.AREA4, route: null, nav: false, large: false, dockHide: true,
    states: GR,
    render: () => {
      const stations = [['外白渡桥', '19:32'], ['礼查饭店', '19:44'], ['上海大厦', '19:58'], ['邮政大楼', '20:15'], ['四行仓库', '20:31'], ['苏州河·乍浦路桥', '20:46']];
      const slides = [
        `<div class="bps-slide bpr-map" style="--bg:url(assets/gameplay/map-9914601-dark.jpg)"><div class="bpr-mapimg"></div><div class="in" style="--d:0"><div class="bps-k">完成 · 12月18日 · 城市定向</div><div class="bps-h">外滩夜行计划</div></div><div class="bpr-routebox in" style="--d:1">${routeSvg()}</div><div class="in bpr-chips" style="--d:2"><span>3.2 公里</span><span>1 小时 14 分</span><span>6 / 6 站</span></div>${BP.region() === 'cn' ? '<div class="bpr-st">审图号：GS(2025)1508号</div>' : ''}</div>`,
        `<div class="bps-slide" style="background:#0E2A2A"><div class="in" style="--d:0"><div class="bps-k">站点</div><div class="bps-h">6 站，一站没落下</div></div><ol class="bpr-list">${stations.map(([n, t], i) => `<li class="in" style="--d:${i + 1}"><i>${i + 1}</i><b>${esc(n)}</b><span>${t}</span></li>`).join('')}</ol></div>`,
        `<div class="bps-slide" style="background:#2A0D10"><div class="in" style="--d:0"><div class="bps-k">印章</div><div class="bps-h">这一局盖了 3 枚</div><div class="bps-sub">2 枚基础印章，1 枚商家彩色版</div></div><div class="bpr-seals">${[BP.seal('渡', 'base', 104), BP.seal('铺', 'base', 104), BP.seal('园', 'merchant', 104, st0[0].m)].map((h, i) => `<span class="bpr-sl" style="--d:${i + 1}">${h}</span>`).join('')}</div><div class="in bps-sub" style="--d:4">冬季·老城 9 / 12 · 还差 3 枚</div></div>`,
        `<div class="bps-slide" style="background:#14161C"><div class="in" style="--d:0"><div class="bps-k">照片</div><div class="bps-h">你拍下的 4 个瞬间</div></div><div class="bpr-col">${BP.photos.slice(0, 4).map((src, i) => `<img class="in" style="--d:${i + 1}" src="${src}" alt="">`).join('')}</div></div>`,
        `<div class="bps-slide" style="background:#101A33"><div class="in" style="--d:0"><div class="bps-k">数据</div></div><div class="in" style="--d:1"><div class="bps-big">3.2<small>公里</small></div><div class="bps-sub">用了 1 小时 14 分，比同路线平均快 9 分钟</div></div><div class="in bpr-fog" style="--d:2"><b>+0.8%</b><span>上海的迷雾又散开了一点 · 现在 12.4%</span></div></div>`,
        `<div class="bps-slide" style="background:linear-gradient(160deg,#3A1418,#0A0A0B 70%)"><div class="in" style="--d:0"><div class="bps-k">你的城市人格</div><div class="bps-h">弄堂考古家</div><div class="bps-sub">6 站里有 4 站你绕了小路，总在门牌和老招牌前停下。</div></div>
          <div class="in bpr-cardwrap" style="--d:1"><div class="bpr-final r916"><img src="assets/gameplay/map-9914601-light.jpg" alt=""><div class="bpr-final-tx"><small>城瘾 · 本局回顾</small><b>外滩夜行计划</b><span>弄堂考古家 · 3.2 公里 · 3 枚印章</span>${BP.shenTu()}</div></div></div>
          <div class="bps-acts in" style="--d:2">${ratioSeg('916')}<div class="row2"><button class="btn secondary"${at({ toast: '已保存到相册' })}>保存图片</button><button class="btn primary"${at({ 'bp-share-cfg': { title: '外滩夜行计划', sub: '城瘾 · 本局回顾' } })}>分享</button></div><button class="btn line" data-bpr-again>再看一遍</button></div></div>`,
      ];
      return `<div class="bps" tabindex="0" aria-label="本局回顾，点右侧下一页，点左侧上一页，按住暂停">${BP.storyBars(slides.length)}${top('本局回顾')}${slides.join('')}</div>`;
    },
    bind: (root, ctx) => {
      BP.hideDock(root);
      const start = Math.max(0, GR.indexOf(ctx.state));
      BP.story(root, { start, dur: 5000 });
      root.addEventListener('click', (e) => { if (e.target.closest('[data-bpr-again]')) { e.stopPropagation(); BP.storyGo(0); } });
    },
  });

  /* ======================= crew-diary (本周城市日记) ======================= */
  let grp = 'club', day = 5;
  const DAYS = ['一', '二', '三', '四', '五', '六', '日'];
  const ENTRIES = {
    club: { 0: [], 1: [['林夕', '老西门', '盖到「门」', 2]], 2: [['阿哲', '文庙旧书市', '解锁「文」商家彩色版', 4], ['我', '文庙', '盖到「文」', 5]], 3: [], 4: [['小满', '十六铺', '拍了 3 张照片', 1]],
      5: [['我', '外白渡桥', '一起完成「外滩夜行计划」', 0], ['林夕', '外白渡桥', '一起完成「外滩夜行计划」', 6], ['阿哲', '四行仓库', '盖到「仓」', 3], ['周周', '乍浦路桥', '第一次参加夜行', 7]], 6: [['小满', '豫园', '盖到「园」', 8]] },
    friends: { 0: [], 1: [], 2: [['桃子', '武康路', '盖到「武」', 2]], 3: [], 4: [], 5: [['我', '大境阁', '盖到「阁」', 5], ['阿哲', '大境阁', '盖到「阁」', 4], ['老K', '小南门', '盖到「南」', 1]], 6: [] },
  };
  const STATS = { club: [['+2.4%', '迷雾'], ['9', '新印章'], ['41.6', '公里'], ['3', '次同行']], friends: [['+0.9%', '迷雾'], ['4', '新印章'], ['12.3', '公里'], ['1', '次同行']] };
  const diaryBody = (state) => {
    const g = BP.crew[grp]; const E = ENTRIES[grp];
    const empty = state === 'empty';
    const off = state === 'not-sharing';
    const list = empty ? [] : (E[day] || []).filter((r) => !(off && r[0] === '我'));
    const people = g.people;
    const who = (n) => people.find((p) => p[0] === n) || [n, ''];
    return `<div class="bpd-hd"><div class="bpd-cover">${(empty ? [] : BP.photos.slice(grp === 'club' ? 0 : 4, grp === 'club' ? 5 : 8)).map((s, i) => `<img src="${s}" alt="" style="--i:${i}">`).join('') || `<span class="bpd-cover-empty">${I('camera', 28)}</span>`}</div>
        <div class="bpd-faces">${people.map((p) => BP.avatar(p, 34)).join('')}<span>${esc(g.name)} · ${g.n} 人</span></div>
        <div class="bpd-stats">${(empty ? STATS[grp].map(([, k]) => ['0', k]) : STATS[grp]).map(([v, k]) => `<div><b>${v}</b><span>${k}</span></div>`).join('')}</div></div>
      ${off ? `<div class="bpd-off">${I('lock', 18)}<div><b>你的足迹没有出现在日记里</b><span>你关闭了足迹分享。其他人的足迹照常显示。</span></div><button class="btn secondary small"${at({ sheet: 'bp-consent' })}>设置</button></div>` : ''}
      <div class="bpd-week" role="tablist" aria-label="选择哪一天">${DAYS.map((d, i) => `<button role="tab" aria-selected="${i === day}" class="${i === day ? 'on' : ''}${!empty && (E[i] || []).length ? ' has' : ''}" data-bpd-day="${i}"><small>周${d}</small><b>${14 + i}</b></button>`).join('')}</div>
      ${list.length ? `<div class="bpd-list">${list.map(([n, where, what, ph]) => `<div class="bpd-row">${BP.avatar(who(n), 36)}<div class="tx"><b>${esc(n)} · ${esc(where)}</b><span>${esc(what)}</span></div><img src="${BP.photos[ph % BP.photos.length]}" alt="" data-toast="已打开照片"></div>`).join('')}</div>`
        : `<div class="bpd-none">${empty ? '这周还没人出门。周末一起走走？' : '这一天没人出门'}</div>`}
      ${empty ? `<div class="pad"><button class="btn primary"${at({ push: grp === 'club' ? 'club-events' : 'team-create' })}>${grp === 'club' ? '看看俱乐部活动' : '约小队出门'}</button></div>` : `<div class="bp-sec">这周的照片<small>${grp === 'club' ? 9 : 4} 张</small></div><div class="bpd-grid">${BP.photos.slice(0, grp === 'club' ? 9 : 4).map((s) => `<img src="${s}" alt="" data-toast="已打开照片">`).join('')}</div>`}
      <p class="bp-foot">每周日 21:00 自动生成。只收录成员自己选择分享的站点和照片，不显示实时位置。<button class="bpd-link"${at({ sheet: 'bp-consent' })}>我的足迹分享</button></p>`;
  };
  P.page({
    id: 'crew-diary', title: '本周城市日记', area: BP.AREA4, route: null,
    states: ['normal', 'friends', 'empty', 'not-sharing', 'loading', 'signed-out'],
    nav: { title: '本周城市日记', right: [{ icon: 'share', label: '分享', on: { 'bp-share-cfg': { title: '本周城市日记', sub: '12月14日 – 12月20日' } } }] },
    render: ({ state, ui }) => {
      if (state === 'loading') return ui.skeleton('cards');
      if (state === 'signed-out') return ui.signedOut({ title: '登录后查看城市日记', detail: '和俱乐部或好友小队一起，每周自动生成一本日记' });
      if (state === 'friends') grp = 'friends';
      else if (state === 'normal') grp = 'club';
      return `<div class="bpd-sub">12月14日 – 12月20日 · 第 51 周</div>
        <div class="bpd-grp" role="radiogroup" aria-label="选择日记">${[['club', '外滩夜行俱乐部'], ['friends', '周末小队']].map(([k, t]) => `<button role="radio" aria-checked="${grp === k}" class="${grp === k ? 'on' : ''}" data-bpd-grp="${k}">${t}</button>`).join('')}</div>
        <div data-bpd-body>${diaryBody(state)}</div>`;
    },
    bind: (root, ctx) => {
      root.addEventListener('click', (e) => {
        const d = e.target.closest('[data-bpd-day]');
        const g = e.target.closest('[data-bpd-grp]');
        if (!d && !g) return;
        if (d) day = +d.dataset.bpdDay;
        if (g) { grp = g.dataset.bpdGrp; root.querySelectorAll('[data-bpd-grp]').forEach((x) => { x.classList.toggle('on', x === g); x.setAttribute('aria-checked', String(x === g)); }); }
        root.querySelector('[data-bpd-body]').innerHTML = diaryBody(ctx.state === 'friends' || ctx.state === 'normal' ? 'normal' : ctx.state);
      });
    },
  });

  /* ======================= year-review (年报 · story) ======================= */
  const YR = ['normal', 'distance', 'fog', 'stations', 'stamps', 'clubs', 'firsts', 'persona', 'summary'];
  P.page({
    id: 'year-review', title: '2026 城市年报', area: BP.AREA4, route: null, nav: false, large: false, dockHide: true,
    states: YR.concat(['few', 'not-ready']),
    render: ({ state }) => {
      if (state === 'not-ready') {
        return `<div class="bps"><div class="bps-top"><span class="sp"></span><button class="glass-btn" data-back aria-label="关闭">${I('xmark', 16)}</button></div><div class="bps-slide on" style="background:#14161C"><div class="bps-k">2026 城市年报</div><div class="bps-h">12月28日 见</div><div class="bps-sub">今年还剩几天。走完最后几步，我们把这一年整理好给你。</div><div class="bps-acts"><button class="btn primary" data-toggle="已开启"${at({ toast: '年报生成时会提醒你' })}>生成时提醒我</button></div></div></div>`;
      }
      const few = state === 'few';
      const D = [['黄浦区', 42], ['静安区', 18], ['徐汇区', 7], ['虹口区', 2]];
      const TOP = [['外白渡桥', 14], ['豫园', 9], ['武康大楼', 7], ['四行仓库', 5], ['新天地', 4]];
      const FIRSTS = [['3月2日', '第一枚印章', '黄浦 · 外滩'], ['4月18日', '第一次夜行', '外滩夜行俱乐部'], ['7月9日', '第一次集齐一册', '外滩万国建筑 8 / 8'], ['9月27日', '第一次组队', '周末小队 · 4 人'], ['12月18日', '第一枚隐藏款', '夜雪·九曲桥']];
      const MONTHS = [8, 12, 19, 22, 26, 18, 24, 31, 28, 41, 33, 24];
      const mx = Math.max(...MONTHS);
      const slides = few ? [
        `<div class="bps-slide" style="background:#1A1030"><div class="in" style="--d:0"><div class="bps-k">2026 城市年报</div><div class="bps-h">今年你出门了 2 次</div><div class="bps-sub">不多，但每一步都算数。</div></div><div class="in" style="--d:1"><div class="bps-big">4.1<small>公里</small></div></div><div class="bpr-seals in" style="--d:2">${BP.seal('滩', 'base', 90)}${BP.seal('园', 'base', 90)}</div></div>`,
        `<div class="bps-slide" style="background:#0E2A2A"><div class="in" style="--d:0"><div class="bps-k">明年</div><div class="bps-h">冬季·老城还剩 72 天</div><div class="bps-sub">12 枚基础印章都是免费的。</div></div><div class="bps-acts in" style="--d:1"><button class="btn primary"${at({ push: 'stamp-set' })}>看看冬季·老城</button><button class="btn line" data-back>完成</button></div></div>`,
      ] : [
        `<div class="bps-slide bpy-intro"><div class="bpy-glyphs" aria-hidden="true">${['滩', '园', '河', '武', '门', '渡', '铺', '雪'].map((g, i) => `<span style="--i:${i};left:${8 + (i % 4) * 23}%;top:${10 + Math.floor(i / 4) * 46}%;transform:rotate(${i * 13 - 40}deg)">${BP.seal(g, i === 7 ? 'hidden-found' : 'base', 58)}</span>`).join('')}</div><div class="in" style="--d:0"><div class="bps-k">城瘾</div><div class="bps-h" style="font-size:44px">你的 2026<br>城市年报</div><div class="bps-sub">一年的路，用 30 秒走一遍。</div></div><div class="bps-hint">点一下开始</div></div>`,
        `<div class="bps-slide" style="background:#101A33"><div class="in" style="--d:0"><div class="bps-k">距离</div><div class="bps-h">今年你走了</div></div><div class="in" style="--d:1"><div class="bps-big">286.4<small>公里</small></div><div class="bps-sub">差不多从上海走到南京。</div></div><div class="bpy-months in" style="--d:2">${MONTHS.map((m, i) => `<i class="${m === mx ? 'max' : ''}" style="height:${Math.round((m / mx) * 100)}%"><b>${i + 1}</b></i>`).join('')}</div><div class="in bps-sub" style="--d:3">10 月走得最多：41 公里</div><div class="bpy-share in" style="--d:4">${shareBtn('今年走了 286.4 公里', '城瘾 · 2026 城市年报')}</div></div>`,
        `<div class="bps-slide" style="background:#0B0B0D"><div class="in" style="--d:0"><div class="bps-k">迷雾</div><div class="bps-h">上海的迷雾，你拨开了</div><div class="bps-big">12.4<small>%</small></div></div><div class="bpy-dist">${D.map(([n, v], i) => `<div class="in" style="--d:${i + 1}"><span>${n}</span><i><b style="width:${v}%"></b></i><em>${v}%</em></div>`).join('')}</div><div class="bpy-share in" style="--d:5">${shareBtn('上海迷雾拨开 12.4%', '城瘾 · 2026 城市年报')}</div></div>`,
        `<div class="bps-slide" style="background:#2A1A0A"><div class="in" style="--d:0"><div class="bps-k">最常去</div><div class="bps-h">你的前 5 站</div></div><ol class="bpr-list big">${TOP.map(([n, c], i) => `<li class="in" style="--d:${i + 1}"><i>${i + 1}</i><b>${n}</b><span>${c} 次</span></li>`).join('')}</ol><div class="bpy-share in" style="--d:6">${shareBtn('我的前 5 站：外白渡桥、豫园…', '城瘾 · 2026 城市年报')}</div></div>`,
        `<div class="bps-slide" style="background:#2A0D10"><div class="in" style="--d:0"><div class="bps-k">印章</div><div class="bps-h">64 枚印章</div><div class="bps-sub">集齐 2 册 · 找到 1 枚隐藏款 · 11 枚商家彩色版</div></div><div class="bpy-wall">${['滩', '园', '河', '武', '门', '渡', '铺', '浜', '南', '阁', '文', '庙'].map((g, i) => `<span class="bpr-sl" style="--d:${(i % 6) + 1}">${BP.seal(g, i === 4 ? 'merchant' : 'base', 62, i === 4 ? st0[0].m : null)}</span>`).join('')}<span class="bpr-sl" style="--d:7">${BP.seal('雪', 'hidden-found', 62)}</span></div><div class="bpy-share in" style="--d:8">${shareBtn('今年 64 枚印章', '城瘾 · 2026 城市年报', BP.seal('雪', 'hidden-found', 76))}</div></div>`,
        `<div class="bps-slide" style="background:#0E2A2A"><div class="in" style="--d:0"><div class="bps-k">俱乐部</div><div class="bps-h">18 次一起出门</div></div><div class="bpy-club in" style="--d:1">${BP.crew.club.people.slice(0, 4).map((p) => BP.avatar(p, 52)).join('')}</div><div class="in" style="--d:2"><div class="bpy-tag">外滩夜行俱乐部 · 常客</div><div class="bps-sub">去得最多的俱乐部。另外在「周末小队」里走了 5 次。</div></div><div class="bpy-share in" style="--d:3">${shareBtn('18 次一起出门', '城瘾 · 2026 城市年报')}</div></div>`,
        `<div class="bps-slide" style="background:#1A1030"><div class="in" style="--d:0"><div class="bps-k">第一次</div><div class="bps-h">今年的 5 个第一次</div></div><ol class="bpy-firsts">${FIRSTS.map(([d, t, s], i) => `<li class="in" style="--d:${i + 1}"><small>${d}</small><b>${t}</b><span>${s}</span></li>`).join('')}</ol></div>`,
        `<div class="bps-slide" style="background:linear-gradient(160deg,#3A1418,#0A0A0B 70%)"><div class="in" style="--d:0"><div class="bps-k">你的城市人格</div><div class="bps-h" style="font-size:44px">夜行收藏家</div><div class="bps-sub">你 62% 的印章是晚上 7 点以后盖的。城市灯亮起来的时候，你出门。</div></div><div class="bpy-share in" style="--d:1">${shareBtn('我是夜行收藏家', '城瘾 · 2026 城市年报')}</div></div>`,
        `<div class="bps-slide" style="background:#0A0A0B"><div class="in" style="--d:0"><div class="bps-k">2026 · 总结</div></div><div class="in bpr-cardwrap" style="--d:1"><div class="bpr-final bpy-sum r916"><div class="bpy-sum-in"><small>城瘾 · 2026 城市年报</small><b>夜行收藏家</b><div class="g"><div><b>286.4</b><span>公里</span></div><div><b>12.4%</b><span>上海迷雾</span></div><div><b>64</b><span>印章</span></div><div><b>18</b><span>次同行</span></div></div><span class="top">最常去 · 外白渡桥</span></div></div></div>
          <div class="bps-acts in" style="--d:2">${ratioSeg('916')}<div class="row2"><button class="btn secondary"${at({ toast: '已保存到相册' })}>保存图片</button><button class="btn primary"${at({ 'bp-share-cfg': { title: '夜行收藏家 · 2026', sub: '城瘾 · 2026 城市年报' } })}>分享</button></div><button class="btn line" data-bpr-again>重新播放</button></div></div>`,
      ];
      return `<div class="bps" tabindex="0" aria-label="2026 城市年报，点右侧下一页，点左侧上一页，按住暂停">${BP.storyBars(slides.length)}${top('2026 城市年报')}${slides.join('')}</div>`;
    },
    bind: (root, ctx) => {
      BP.hideDock(root);
      if (ctx.state === 'not-ready') return;
      BP.story(root, { start: Math.max(0, YR.indexOf(ctx.state)), dur: 4200 });
      root.addEventListener('click', (e) => { if (e.target.closest('[data-bpr-again]')) { e.stopPropagation(); BP.storyGo(0); } });
    },
  });

  /* ======================= entry points in existing pages ======================= */
  const start0 = P.start;
  P.start = function () {
    try {
      const mr = P.pages['tools-monthly-recap'];
      if (mr) {
        const r0 = mr.render;
        mr.render = (ctx) => r0(ctx) + `<div class="group-title">更多回顾</div><div class="group">${P.ui.cell({ icon: 'sparkle', tint: '#C8102E', title: '2026 城市年报', sub: '一年的路，用 30 秒走一遍', on: { push: 'year-review' } })}${P.ui.cell({ icon: 'people', tint: '#30D158', title: '本周城市日记', sub: '俱乐部和好友小队的这一周', on: { push: 'crew-diary' } })}${P.ui.cell({ icon: 'route', tint: '#0A84FF', title: '最近一局回顾', sub: '外滩夜行计划 · 12月18日', on: { push: 'game-recap' } })}</div><div style="height:40px"></div>`;
      }
      const pr = P.pages['play-recap'];
      if (pr) {
        const b0 = pr.bind;
        pr.bind = function (root, ctx) {
          if (b0) b0.call(this, root, ctx);
          setTimeout(() => { if (!root.isConnected || root.querySelector('.bpr-entry')) return; const rc = root.querySelector('.gp-rp-acts') || root.querySelector('.pf-recap'); if (rc) rc.insertAdjacentHTML('afterend', `<div class="pad bpr-entry" style="margin-top:10px"><button class="btn line"${at({ push: 'game-recap' })}>${I('play', 16)}看故事回顾</button></div>`); }, 120);
        };
      }
    } catch (e) { console.error(e); }
    return start0.apply(this, arguments);
  };

  const st = document.createElement('style');
  st.textContent = `
.screen[data-page="game-recap"],.screen[data-page="year-review"]{overflow:hidden;background:#000}
.bpr-map{background:#0D0F14}
.bpr-mapimg{position:absolute;inset:0;background:var(--bg) center/cover;opacity:.55}
.bpr-mapimg::after{content:"";position:absolute;inset:0;background:linear-gradient(#0D0F14 0,rgba(13,15,20,0) 30%,rgba(13,15,20,0) 60%,#0D0F14)}
.bpr-map>.in{position:relative}
.bpr-routebox{position:relative;margin:26px -10px 0;height:330px}
.bpr-route{width:100%;height:100%;overflow:visible}
.bpr-route path{stroke-dasharray:1;stroke-dashoffset:1;filter:drop-shadow(0 0 6px rgba(127,212,198,.8))}
.bps-slide.on .bpr-route path{stroke-dashoffset:0;transition:stroke-dashoffset 3.4s cubic-bezier(.45,.05,.35,1) .4s}
.bpr-stop{opacity:0}
.bps-slide.on .bpr-stop{opacity:1;transition:opacity .3s calc(var(--d) * 520ms + 600ms)}
.bpr-chips{display:flex;gap:8px;flex-wrap:wrap;margin-top:auto}.bpr-chips span{padding:7px 12px;border-radius:14px;background:rgba(255,255,255,.12);backdrop-filter:blur(16px);-webkit-backdrop-filter:blur(16px);font:600 14px var(--sys)}
.bpr-st{position:absolute;right:14px;bottom:14px;font-size:10px;color:rgba(255,255,255,.55)}
.bpr-list{list-style:none;margin:26px 0 0;padding:0;display:flex;flex-direction:column;gap:10px}
.bpr-list li{display:flex;align-items:center;gap:14px;padding:12px 14px;border-radius:16px;background:rgba(255,255,255,.08)}
.bpr-list i{flex:none;width:28px;height:28px;border-radius:8px;background:#C8102E;display:grid;place-items:center;font:800 14px var(--sysd);font-style:normal}
.bpr-list b{flex:1;font:700 17px var(--sysd)}.bpr-list span{font:600 14px var(--mono);color:rgba(255,255,255,.65)}
.bpr-list.big li{padding:14px 16px}.bpr-list.big b{font-size:20px}.bpr-list.big li:first-child{background:rgba(255,255,255,.16)}
.bpr-seals{display:flex;justify-content:center;gap:14px;margin:52px 0 30px;flex-wrap:wrap}
.bpr-sl{display:inline-block;opacity:0}
.bps-slide.on .bpr-sl{animation:bprSlam .6s var(--spring) calc(var(--d) * 260ms + 200ms) both}
@keyframes bprSlam{0%{transform:scale(2.1);opacity:0}55%{transform:scale(.9);opacity:1}100%{transform:none;opacity:1}}
.bpr-col{display:grid;grid-template-columns:1fr 1fr;gap:8px;margin-top:24px}
.bpr-col img{width:100%;aspect-ratio:3/4;object-fit:cover;border-radius:14px}
.bpr-col img:nth-child(2n){margin-top:28px}
.bpr-fog{margin-top:36px;padding:16px;border-radius:18px;background:rgba(255,255,255,.08);display:flex;flex-direction:column;gap:4px}.bpr-fog b{font:800 30px var(--sysd);color:#7FD4C6}.bpr-fog span{color:rgba(255,255,255,.75);font-size:14px}
.bpr-cardwrap{display:flex;justify-content:center;margin:20px 0 14px}
.bpr-final{position:relative;height:300px;border-radius:20px;overflow:hidden;background:#EFE6D2;color:#1B1712;box-shadow:0 20px 50px rgba(0,0,0,.6);transition:width .4s var(--spring)}
.bpr-final.r916{width:169px}.bpr-final.r34{width:225px}
.bpr-final img{width:100%;height:58%;object-fit:cover;display:block}
.bpr-final-tx{padding:10px 12px;display:flex;flex-direction:column;gap:3px}.bpr-final-tx small{font:700 9px var(--sys);letter-spacing:.12em;color:#8A6F4C}.bpr-final-tx b{font:800 17px "Songti SC",serif}.bpr-final-tx span{font-size:11px;color:#6B5A44}
.bps-acts .bp-sh-seg{margin:0}
/* crew diary */
.bpd-sub{margin:-6px 16px 12px;color:var(--ink3);font-size:14px}
.bpd-grp{display:flex;gap:8px;margin:0 16px 14px}
.bpd-grp button{height:34px;padding:0 14px;border-radius:17px;border:0;background:#1C1C1E;color:var(--ink2);font:600 14px var(--sys);cursor:pointer}
.bpd-grp button.on{background:#F8F8F8;color:#000}
.bpd-hd{margin:0 16px;border-radius:24px;background:#1C1C1E;overflow:hidden}
.bpd-cover{position:relative;height:170px;display:flex;background:#2C2C2E}
.bpd-cover img{flex:1;min-width:0;height:100%;object-fit:cover}
.bpd-cover img+img{border-left:2px solid #1C1C1E}
.bpd-cover-empty{margin:auto;color:var(--ink3)}
.bpd-faces{display:flex;align-items:center;padding:12px 14px 0}.bpd-faces .bp-av+.bp-av{margin-left:-8px}.bpd-faces span:last-child{margin-left:10px;font:600 14px var(--sys);color:var(--ink2)}
.bpd-stats{display:grid;grid-template-columns:repeat(4,1fr);padding:12px 6px 14px}
.bpd-stats div{text-align:center;display:flex;flex-direction:column;gap:2px}.bpd-stats b{font:800 20px var(--sysd);font-variant-numeric:tabular-nums}.bpd-stats span{font-size:12px;color:var(--ink3)}
.bpd-off{display:flex;align-items:center;gap:12px;margin:12px 16px 0;padding:12px 14px;border-radius:16px;background:#1C1C1E;color:var(--ink3)}
.bpd-off div{flex:1;display:flex;flex-direction:column;gap:2px}.bpd-off b{font-size:14px;color:var(--ink)}.bpd-off span{font-size:12px}
.bpd-week{display:grid;grid-template-columns:repeat(7,1fr);gap:4px;margin:18px 12px 10px}
.bpd-week button{position:relative;display:flex;flex-direction:column;align-items:center;gap:2px;padding:8px 0 12px;border:0;border-radius:14px;background:none;color:var(--ink3);cursor:pointer}
.bpd-week small{font-size:11px}.bpd-week b{font:700 17px var(--sysd);color:var(--ink2)}
.bpd-week button.has::after{content:"";position:absolute;bottom:5px;width:5px;height:5px;border-radius:50%;background:#C8102E}
.bpd-week button.on{background:#F8F8F8}.bpd-week button.on b,.bpd-week button.on small{color:#000}
.bpd-list{margin:0 16px;display:flex;flex-direction:column;gap:8px}
.bpd-row{display:flex;align-items:center;gap:12px;padding:10px 12px;border-radius:16px;background:#1C1C1E}
.bpd-row .tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:2px}.bpd-row b{font-size:15px}.bpd-row .tx span{font-size:13px;color:var(--ink3)}
.bpd-row img{flex:none;width:52px;height:52px;border-radius:10px;object-fit:cover;cursor:pointer}
.bpd-none{margin:14px 16px;padding:22px;border-radius:16px;background:#141416;text-align:center;color:var(--ink3);font-size:14px}
.bpd-grid{display:grid;grid-template-columns:repeat(3,1fr);gap:3px;margin:0 16px;border-radius:16px;overflow:hidden}
.bpd-grid img{width:100%;aspect-ratio:1;object-fit:cover;cursor:pointer}
.bpd-link{display:inline;border:0;background:none;color:var(--link);font:inherit;padding:0;margin-left:4px;cursor:pointer}
/* year review */
.bpy-intro{background:radial-gradient(80% 60% at 50% 30%,#3A1418,#0A0A0B)}
.bpy-glyphs{position:relative;height:260px;margin:0 -10px 10px}
.bpy-glyphs>span{position:absolute;opacity:0}
.bps-slide.on .bpy-glyphs>span{animation:bprSlam .6s var(--spring) calc(var(--i) * 120ms + 150ms) both}
.bpy-months{display:flex;align-items:flex-end;gap:5px;height:120px;margin:30px 0 10px}
.bpy-months i{position:relative;flex:1;border-radius:4px 4px 2px 2px;background:rgba(255,255,255,.22);transform-origin:bottom}
.bpy-months i.max{background:#7FD4C6}
.bpy-months b{position:absolute;bottom:-18px;left:0;right:0;text-align:center;font:500 10px var(--sys);color:rgba(255,255,255,.5)}
.bps-slide.on .bpy-months i{animation:bpyGrow .8s var(--ease) .5s both}
@keyframes bpyGrow{from{transform:scaleY(0)}}
.bpy-dist{display:flex;flex-direction:column;gap:14px;margin-top:30px}
.bpy-dist div{display:flex;align-items:center;gap:12px}.bpy-dist span{flex:none;width:58px;font:700 15px var(--sys)}
.bpy-dist i{flex:1;height:12px;border-radius:6px;background:rgba(255,255,255,.1);overflow:hidden}.bpy-dist i b{display:block;height:100%;background:#F5F5F7;border-radius:6px;transform-origin:left}
.bps-slide.on .bpy-dist i b{animation:bpFill 1s var(--ease) .6s both}
.bpy-dist em{flex:none;width:40px;text-align:right;font:600 14px var(--mono);font-style:normal;color:rgba(255,255,255,.7)}
.bpy-share{margin-top:auto;display:flex;justify-content:center}.bpy-share .btn{width:auto;padding:0 18px;height:44px}
.bpy-wall{display:grid;grid-template-columns:repeat(4,1fr);gap:14px 8px;justify-items:center;margin:30px 0 20px}
.bpy-club{display:flex;justify-content:center;margin:40px 0 24px}.bpy-club .bp-av+.bp-av{margin-left:-12px}
.bpy-tag{display:inline-block;padding:6px 12px;border-radius:12px;background:#30D158;color:#000;font:800 14px var(--sys)}
.bpy-firsts{list-style:none;margin:26px 0 0;padding:0 0 0 18px;border-left:2px solid rgba(255,255,255,.18);display:flex;flex-direction:column;gap:18px}
.bpy-firsts li{position:relative;display:flex;flex-direction:column;gap:2px}
.bpy-firsts li::before{content:"";position:absolute;left:-25px;top:4px;width:10px;height:10px;border-radius:50%;background:#C8102E;border:2px solid #1A1030}
.bpy-firsts small{font:600 12px var(--mono);color:rgba(255,255,255,.55)}.bpy-firsts b{font:700 19px var(--sysd)}.bpy-firsts span{font-size:14px;color:rgba(255,255,255,.7)}
.bpy-sum{background:linear-gradient(160deg,#3A1418,#120809)!important;color:#fff!important}
.bpy-sum-in{position:absolute;inset:0;padding:16px 14px;display:flex;flex-direction:column;gap:6px}
.bpy-sum-in>small{font:700 9px var(--sys);letter-spacing:.12em;color:#FF8A8A}.bpy-sum-in>b{font:900 24px/1.1 "Songti SC",serif}
.bpy-sum-in .g{display:grid;grid-template-columns:1fr 1fr;gap:12px 6px;margin-top:auto}.bpy-sum-in .g div{display:flex;flex-direction:column}.bpy-sum-in .g b{font:800 19px var(--sysd)}.bpy-sum-in .g span{font-size:10px;color:rgba(255,255,255,.6)}
.bpy-sum-in .top{font-size:11px;color:rgba(255,255,255,.7);margin-top:8px}
@media (prefers-reduced-motion:reduce){.bps-slide.on .bpr-route path{transition:none}.bps-slide.on .bpr-stop{transition:none}.bps-slide.on .bpr-sl,.bps-slide.on .bpy-glyphs>span,.bps-slide.on .bpy-months i,.bps-slide.on .bpy-dist i b{animation:none;opacity:1}}
`;
  document.head.appendChild(st);
})(window.Proto);
