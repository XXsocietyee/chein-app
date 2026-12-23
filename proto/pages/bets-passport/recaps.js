/* Bet 4 — recaps. game-recap (Spotify Wrapped stories: bars, tap / hold, one fact per page, share card last;
   route page reuses the P.replay trace), crew-diary (Retro weekly album + Pikmin Bloom lifelog weekday bar and
   weekly lookback). year-review (2026 城市年报) was removed on owner feedback 12-19 (too late for 2026). Sharing always goes through the system share sheet (bp-share); nothing rewards sharing. */
(function (P) {
  'use strict';
  const BP = P.bp, esc = P.esc, I = P.icon, at = BP.at;
  const ROUTE = [[40, 250], [70, 214], [96, 196], [120, 160], [150, 150], [182, 128], [210, 132], [238, 104], [262, 96], [292, 120], [318, 112], [340, 84], [362, 60]];
  const STOPS = [[70, 214], [120, 160], [182, 128], [238, 104], [292, 120], [362, 60]];
  const routeSvg = () => `<svg class="bpr-route" viewBox="0 0 400 300" aria-hidden="true"><path d="M${ROUTE.map((p) => p.join(' ')).join(' L')}" pathLength="1" fill="none" stroke="#7FD4C6" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/>${STOPS.map(([x, y], i) => `<g class="bpr-stop" style="--d:${i}" transform="translate(${x} ${y})"><rect x="-11" y="-11" width="22" height="22" rx="5" fill="#C8102E" stroke="#EFE6D2" stroke-width="2"/><text y="5" text-anchor="middle" font-size="12" font-weight="900" fill="#EFE6D2" font-family="Songti SC,serif">${i + 1}</text></g>`).join('')}</svg>`;
  const top = (label) => `<div class="bps-top"><span>${BP.seal('城', 'base', 24)}</span><span class="sp">${esc(label)}</span><button class="glass-btn" data-back aria-label="关闭">${I('xmark', 16)}</button></div>`;
  const shareBtn = (title, sub, art) => `<button class="btn secondary"${at({ 'bp-share-cfg': { title, sub, art: art || '' } })}>${I('share', 18)}分享这一页</button>`;
  document.addEventListener('click', (e) => { const b = e.target.closest('[data-bp-share-cfg]'); if (!b) return; e.stopPropagation(); BP.openShare(JSON.parse(b.dataset.bpShareCfg)); }, true);
  // 12-19 owner review round 2: the 9:16 / 3:4 story export on the last page was removed (no recap video / story export).

  Object.assign(window.__EN = window.__EN || {}, {
    '4 个瞬间': '4 moments', '比平均快': 'faster than average', '迷雾散开': 'fog lifted', '6 站里 4 站绕了小路': 'Side lanes at 4 of 6 stops',
    '这周还没人出门': 'Nobody went out this week', '你的足迹未显示': 'Your footprints are hidden', '足迹分享已关闭': 'Footprint sharing is off',
    '上海已点亮 12.4%': 'Shanghai 12.4% lit', '我的足迹分享': 'My footprint sharing', '每周日 21:00 更新': 'Updated Sundays at 21:00',
  });
  /* ======================= game-recap (E · full-screen cover, direction A 朱印) =======================
     R5 owner-1219f: Close leading (NATIVE-RULES R3), share trailing; slides on A paper. Signature moment (DESIGN-DIRECTION
     §6 "Run finished"): the stop seals stamp in one at a time (60 ms apart), the last a gold date seal; numbers count up. */
  const GR = ['normal', 'stations', 'stamps', 'photos', 'numbers', 'persona'];
  const st0 = BP.set.stamps;
  const STN = [['外白渡桥', '渡', '19:32'], ['礼查饭店', '礼', '19:44'], ['上海大厦', '厦', '19:58'], ['邮政大楼', '邮', '20:15'], ['四行仓库', '仓', '20:31'], ['乍浦路桥', '乍', '20:46']];
  const R5 = () => P.r5;
  const routeSvgA = () => `<svg class="bpr-route" viewBox="0 0 400 300" aria-hidden="true"><path d="M${ROUTE.map((p) => p.join(' ')).join(' L')}" pathLength="1" fill="none" stroke="#FF6F61" stroke-width="4" stroke-linecap="round" stroke-linejoin="round" stroke-dasharray="1"/>${STOPS.map(([x, y], i) => `<g class="bpr-stop" style="--d:${i}" transform="translate(${x} ${y}) rotate(${[-6, 4, -3, 7, -4, 5][i]})"><rect x="-13" y="-13" width="26" height="26" rx="3.5" fill="#B8281F"/><rect x="-10.5" y="-10.5" width="21" height="21" rx="1.5" fill="none" stroke="#FFF3EA" stroke-width="1" opacity=".7"/><text y="5.5" text-anchor="middle" font-size="15" font-weight="900" fill="#FFF3EA" font-family="DD Serif,Songti SC,Noto Serif SC,serif">${STN[i][1]}</text></g>`).join('')}</svg>`;
  const cnt = (v, unit) => `<b><span data-bpr-count="${v}">${v}</span>${unit ? `<small>${esc(unit)}</small>` : ''}</b>`;
  const statGrid = (items) => `<div class="r5-stats bpr-stats" style="--cols:${items.length}">${items.map(([v, u, l]) => `<div class="r5-stat">${cnt(v, u)}<span>${esc(l)}</span></div>`).join('')}</div>`;
  P.page({
    id: 'game-recap', title: '本局回顾', area: BP.AREA4, route: null, nav: false, large: false, dockHide: true,
    states: GR,
    render: () => {
      const r5 = R5();
      const slides = [
        `<div class="bps-slide bpr-map"><div class="bpr-mapimg"></div><div class="in" style="--d:0"><div class="r5-kick">完成 · 12月18日</div><div class="bpr-h">外滩夜行计划</div></div><div class="bpr-routebox in" style="--d:1">${routeSvgA()}</div><div class="in" style="--d:2">${statGrid([['3.2', '公里', '距离'], ['1:14', '', '用时'], ['6/6', '', '站点']])}</div>${BP.region() === 'cn' ? '<div class="bpr-st">审图号：GS(2025)1508号</div>' : ''}</div>`,
        `<div class="bps-slide"><div class="in" style="--d:0"><div class="r5-kick">站点</div><div class="bpr-h">6 站，一站没落下</div></div><div class="in bpr-tl" style="--d:1">${r5.tl(STN.map(([n, g, t]) => ({ st: 'done', g, t: n, meta: t })))}</div></div>`,
        `<div class="bps-slide"><div class="in" style="--d:0"><div class="r5-kick">印章</div><div class="bpr-h">这一局盖了 3 枚</div></div><div class="bpr-seals">${[BP.seal('渡', 'base', 104), BP.seal('铺', 'base', 104), BP.seal('园', 'merchant', 104, st0[0].m)].map((h, i) => `<span class="bpr-sl" style="--d:${i + 1}">${h}</span>`).join('')}</div>
          <button type="button" class="in bpr-set" style="--d:4"${at({ push: 'stamp-set' })}><span class="tx"><b>冬季·老城</b><span>9 / 12 · 还差 3 枚</span></span>${r5.seals(['园', '庙', '门', '文', '渡', '铺', '浜', '南', '阁', '香', '弄', '书'], 9, { z: 18, cur: false })}</button></div>`,
        `<div class="bps-slide"><div class="in" style="--d:0"><div class="r5-kick">照片</div><div class="bpr-h">4 个瞬间</div></div><div class="bpr-col">${BP.photos.slice(0, 4).map((src, i) => `<img class="in" style="--d:${i + 1}" src="${src}" alt="">`).join('')}</div></div>`,
        `<div class="bps-slide"><div class="in" style="--d:0"><div class="r5-kick">数据</div></div><div class="in bpr-big" style="--d:1">${cnt('3.2', '公里')}</div>
          <div class="in" style="--d:2">${statGrid([['1:14', '', '用时'], ['-9', '分钟', '比平均快'], ['+0.8', '%', '迷雾散开']])}</div><div class="in bpr-cap" style="--d:3">上海已点亮 12.4%</div></div>`,
        `<div class="bps-slide bpr-fin"><div class="bpr-finseals" aria-label="6 站全部盖印 · 12月18日">${STN.map(([, g], i) => r5.seal(g, { z: 40, rot: [-6, 4, -3, 7, -4, 5][i], i })).join('')}${r5.seal('18', { z: 40, rot: -8, gold: true, i: 6 })}</div>
          <div class="in" style="--d:3"><div class="r5-kick">你的城市人格</div><div class="bpr-h">弄堂考古家</div><div class="bpr-cap">6 站里 4 站绕了小路</div></div>
          <div class="bps-acts in" style="--d:4"><button class="btn primary" data-back>完成</button><div class="row2"><button class="btn secondary" data-bpr-again>再看一遍</button>${shareBtn('外滩夜行计划', '本局回顾 · 弄堂考古家')}</div></div></div>`,
      ];
      return `<div class="bps bpr-a" tabindex="0" aria-label="本局回顾">${BP.storyBars(slides.length)}<div class="bps-top bpr-top"><button class="glass-btn" data-back aria-label="关闭">${I('xmark', 16)}</button><span class="sp">本局回顾</span><button class="glass-btn"${at({ 'bp-share-cfg': { title: '外滩夜行计划', sub: '本局回顾' } })} aria-label="分享">${I('share', 17)}</button></div>${slides.join('')}</div>`;
    },
    bind: (root, ctx) => {
      BP.hideDock(root);
      const start = Math.max(0, GR.indexOf(ctx.state));
      const RM = () => BP.reduced() || !!document.querySelector('#phone.reduce-motion');
      const countUp = (slide) => slide.querySelectorAll('[data-bpr-count]').forEach((n) => {
        const to = n.dataset.bprCount; const m = to.match(/^([+-]?)(\d+)(?:([.:])(\d+))?(?:\/(\d+))?$/);
        if (!m || RM()) { n.textContent = to; return; }
        const t0 = performance.now(); const dur = 800;
        const step = (t) => { if (!root.isConnected) return; const p = Math.min(1, (t - t0) / dur); const e = 1 - Math.pow(1 - p, 3);
          const a = Math.round(+m[2] * e); const b = m[4] != null ? String(Math.round(+m[4] * e)).padStart(m[4].length, '0') : null;
          n.textContent = `${m[1]}${a}${b != null ? m[3] + b : ''}${m[5] ? '/' + m[5] : ''}`; if (p < 1) requestAnimationFrame(step); else n.textContent = to; };
        requestAnimationFrame(step);
      });
      BP.story(root, { start, dur: 5000, onSlide: (i, el) => countUp(el) });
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
  const STATS = { club: [['+2.4', '%', '迷雾'], ['9', '', '新印章'], ['41.6', '', '公里'], ['3', '', '次同行']], friends: [['+0.9', '%', '迷雾'], ['4', '', '新印章'], ['12.3', '', '公里'], ['1', '', '次同行']] };
  const diaryBody = (state) => {
    const r5 = R5();
    const g = BP.crew[grp]; const E = ENTRIES[grp];
    const empty = state === 'empty';
    const off = state === 'not-sharing';
    const list = empty ? [] : (E[day] || []).filter((r) => !(off && r[0] === '我'));
    const people = g.people;
    const who = (n) => people.find((p) => p[0] === n) || [n, ''];
    const prof = (n) => (n === '我' ? { tab: 'me' } : { push: 'user-profile', params: { name: n } });
    const groupOn = grp === 'club' ? { push: 'club-detail', params: { id: (P.data && P.data.clubs && P.data.clubs[0] && P.data.clubs[0].id) || 'c1' } } : { push: 'my-teams' };
    return `<div class="bpd-hd"><div class="bpd-cover">${(empty ? [] : BP.photos.slice(grp === 'club' ? 0 : 4, grp === 'club' ? 5 : 8)).map((s, i) => `<img src="${s}" alt="" style="--i:${i}">`).join('') || `<span class="bpd-cover-empty">${I('camera', 28)}</span>`}</div>
        <button type="button" class="bpd-faces"${at(groupOn)}>${people.map((p) => BP.avatar(p, 30)).join('')}<span><b>${esc(g.name)}</b> · ${g.n} 人</span>${I('chev', 12)}</button>
        ${statGrid((empty ? STATS[grp].map(([, u, k]) => ['0', u, k]) : STATS[grp]))}</div>
      ${off ? `<div class="r5-gap" style="height:12px"></div>${r5.list([{ icon: 'lock', tint: '#3A3129', title: '你的足迹未显示', sub: '足迹分享已关闭', on: { sheet: 'bp-consent' } }])}` : ''}
      <div class="bpd-week" role="tablist" aria-label="选择哪一天">${DAYS.map((d, i) => `<button role="tab" aria-selected="${i === day}" class="${i === day ? 'on' : ''}${!empty && (E[i] || []).length ? ' has' : ''}" data-bpd-day="${i}"><small>周${d}</small><b>${14 + i}</b><i></i></button>`).join('')}</div>
      ${list.length ? r5.list(list.map(([n, where, what, ph]) => { const p = who(n); return { media: p[1] || undefined, round: true, icon: p[1] ? undefined : 'person', tint: '#5A4A3C', title: `${n} · ${where}`, sub: what, on: prof(n), chev: false, trail: `<img class="bpd-ph" src="${BP.photos[ph % BP.photos.length]}" alt="">` }; }))
        : empty ? r5.empty({ seal: '游', title: '这周还没人出门', action: { t: grp === 'club' ? '看看俱乐部活动' : '约小队出门', on: grp === 'club' ? groupOn : { push: 'team-create' } } }) : `<div class="bpd-none">这一天没人出门</div>`}
      ${empty ? '' : `${r5.sec('这周的照片', { t: `${grp === 'club' ? 9 : 4} 张`, on: { toast: '已打开相册' } })}<div class="bpd-grid">${BP.photos.slice(0, grp === 'club' ? 9 : 4).map((s) => `<img src="${s}" alt="" data-toast="已打开照片">`).join('')}</div>`}
      <div class="r5-gap"></div>${r5.list([{ icon: 'route', tint: '#2F6E5C', title: '我的足迹分享', value: BP.consentOn ? '开' : '关', on: { sheet: 'bp-consent' } }], { foot: '每周日 21:00 更新' })}<div style="height:120px"></div>`;
  };
  P.page({
    id: 'crew-diary', title: '本周城市日记', area: BP.AREA4, route: null,
    states: ['normal', 'friends', 'empty', 'not-sharing', 'loading', 'signed-out'],
    nav: { title: '本周城市日记', right: [{ icon: 'share', label: '分享', on: { 'bp-share-cfg': { title: '本周城市日记', sub: '12月14日 – 12月20日' } } }] },
    render: ({ state, ui }) => {
      if (state === 'loading') return `<div class="bpd-sub">12月14日 – 12月20日</div>${ui.skeleton('cards')}`;
      if (state === 'signed-out') return ui.signedOut({ title: '登录后查看城市日记' });
      if (state === 'friends') grp = 'friends';
      else if (state === 'normal') grp = 'club';
      return `<div class="bpd-sub">12月14日 – 12月20日 · 第 51 周</div>
        <div class="bpd-grp">${ui.seg(['外滩夜行俱乐部', '周末小队'], grp === 'club' ? 0 : 1, null, 'segmented').replace('data-seg', 'data-seg data-bpd-seg')}</div>
        <div data-bpd-body>${diaryBody(state)}</div>`;
    },
    bind: (root, ctx) => {
      const re = () => { root.querySelector('[data-bpd-body]').innerHTML = diaryBody(ctx.state === 'friends' || ctx.state === 'normal' ? 'normal' : ctx.state); };
      root.addEventListener('click', (e) => {
        const d = e.target.closest('[data-bpd-day]');
        const g = e.target.closest('[data-bpd-seg] button[data-p]');
        if (d) { day = +d.dataset.bpdDay; re(); }
        else if (g) { const k = g.dataset.p === '0' ? 'club' : 'friends'; if (k !== grp) { grp = k; re(); } }
      });
    },
  });

  /* ======================= entry points in existing pages ======================= */
  const start0 = P.start;
  P.start = function () {
    try {
      const mr = P.pages['tools-monthly-recap'];
      if (mr) {
        const r0 = mr.render;
        mr.render = (ctx) => r0(ctx) + `<div class="group-title">更多回顾</div><div class="group">${P.ui.cell({ icon: 'people', tint: '#30D158', title: '本周城市日记', sub: '俱乐部和好友小队的这一周', on: { push: 'crew-diary' } })}${P.ui.cell({ icon: 'route', tint: '#0A84FF', title: '最近一局回顾', sub: '外滩夜行计划 · 12月18日', on: { push: 'game-recap' } })}</div><div style="height:40px"></div>`;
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
/* R5 owner-1219f · direction A on the recap story (tokens come from the .r5a screen; fallbacks keep it A anywhere) */
.screen[data-page="game-recap"]{overflow:hidden;background:#15110D}
.bpr-a{--paper:#15110D;--card:#231D17;--card2:#2E261F;--ink:#F2EBDF;--ink2:#B3A797;--ink3:#948878;--accent:#FF6F61;--seal:#B8281F;--on-seal:#FFF3EA;background:var(--paper);color:var(--ink)}
.bpr-a .bps-slide{background:var(--paper);padding:124px 20px 36px}
.bpr-a .bps-bars i{background:rgba(242,235,223,.22)}.bpr-a .bps-bars b{background:var(--ink)}
.bpr-top{left:12px!important;right:12px!important;top:72px!important}
.bpr-top .glass-btn{min-width:44px!important;height:44px!important;border-radius:22px!important}
.bpr-top .sp{text-align:center;font:600 15px var(--sys);color:var(--ink)}
.bpr-h{margin:6px 0 0;font:900 34px/1.15 var(--serif,"DD Serif","Songti SC",serif);letter-spacing:.5px;color:var(--ink)}
.bpr-cap{margin-top:10px;font:400 15px var(--sys);color:var(--ink2)}
.bpr-stats{padding:20px 0 0!important}
.bpr-map{background:var(--paper)}
.bpr-mapimg{position:absolute;inset:0;background:url(assets/gameplay/map-9914601-dark.jpg) center/cover;opacity:.42;filter:sepia(.35) saturate(.7)}
.bpr-mapimg::after{content:"";position:absolute;inset:0;background:linear-gradient(#15110D 0,rgba(21,17,13,0) 32%,rgba(21,17,13,0) 52%,#15110D 80%)}
.bpr-map>.in{position:relative}
.bpr-routebox{position:relative;margin:18px -10px 0;height:320px}
.bpr-route{width:100%;height:100%;overflow:visible}
.bpr-route path{stroke-dashoffset:1}
.bps-slide.on .bpr-route path{stroke-dashoffset:0;transition:stroke-dashoffset 3s cubic-bezier(.45,.05,.35,1) .4s}
.bpr-stop{opacity:0}
.bps-slide.on .bpr-stop{opacity:1;transition:opacity .3s calc(var(--d) * 460ms + 600ms)}
.bpr-st{position:absolute;right:14px;bottom:14px;font-size:11px;color:rgba(242,235,223,.5)}
.bpr-tl{margin:24px -20px 0}
.bpr-tl .r5-tl{background:var(--card)}
.bpr-seals{display:flex;justify-content:center;gap:12px;margin:44px 0 30px;flex-wrap:wrap}
.bpr-sl{display:inline-block;opacity:0}
.bps-slide.on .bpr-sl{animation:bprSlam .6s var(--spring) calc(var(--d) * 260ms + 200ms) both}
@keyframes bprDrop{0%{transform:scale(1.6) rotate(var(--r));opacity:0}60%{opacity:1}100%{transform:rotate(var(--r));opacity:1}}
@keyframes bprSlam{0%{transform:scale(1.6);opacity:0}55%{transform:scale(.94);opacity:1}100%{transform:none;opacity:1}}
.bpr-set{all:unset;box-sizing:border-box;cursor:pointer;display:flex;flex-direction:column;gap:12px;padding:16px 18px;border-radius:22px;background:var(--card)}
.bpr-set .tx{display:flex;justify-content:space-between;align-items:baseline}.bpr-set b{font:600 17px var(--sys)}.bpr-set .tx span{font-size:14px;color:var(--ink2)}
.bpr-set .r5-seals{gap:5px}
.bpr-col{display:grid;grid-template-columns:1fr 1fr;gap:8px;margin-top:22px}
.bpr-col img{width:100%;aspect-ratio:3/4;object-fit:cover;border-radius:16px}
.bpr-col img:nth-child(2n){margin-top:28px}
.bpr-big{margin-top:20px}.bpr-big b{font:800 104px/0.95 var(--sysd);letter-spacing:-4px;font-variant-numeric:tabular-nums;color:var(--ink)}
.bpr-big b small{font:700 28px var(--sysd);letter-spacing:0;color:var(--ink2);margin-left:6px}
.bpr-fin{justify-content:flex-start}
.bpr-finseals{display:flex;flex-wrap:wrap;gap:12px;margin:22px 0 30px}
.bpr-finseals .r5-seal{opacity:0}
.bps-slide.on .bpr-finseals .r5-seal{animation:bprDrop .52s var(--spring) both;animation-delay:calc(var(--i,0) * 60ms + 120ms)}
.bpr-a .bps-acts .btn{height:52px}
/* crew diary */
.bpd-sub{margin:-8px 20px 16px;color:var(--ink2);font-size:15px}
.bpd-grp{margin:0 0 18px}
.bpd-hd{margin:0 20px;border-radius:26px;background:var(--card);overflow:hidden;padding-bottom:18px}
.bpd-hd .bpr-stats{padding:16px 18px 0!important}
.bpd-hd .r5-stat b{font-size:24px}
.bpd-cover{position:relative;height:168px;display:flex;background:var(--card2)}
.bpd-cover img{flex:1;min-width:0;height:100%;object-fit:cover}
.bpd-cover img+img{border-left:2px solid var(--card)}
.bpd-cover-empty{margin:auto;color:var(--ink3)}
.bpd-faces{all:unset;box-sizing:border-box;cursor:pointer;display:flex;align-items:center;width:100%;min-height:44px;padding:14px 18px 0;color:var(--ink2);font-size:15px}
.bpd-faces .bp-av{flex:0 0 auto;box-shadow:0 0 0 2px var(--card)}.bpd-faces .bp-av+.bp-av{margin-left:-8px}
.bpd-faces>span:not(.bp-av){flex:1;min-width:0;margin-left:10px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.bpd-faces b{color:var(--ink);font-weight:600}.bpd-faces svg{opacity:.4}
.bpd-week{display:grid;grid-template-columns:repeat(7,1fr);gap:4px;margin:24px 16px 12px}
.bpd-week button{position:relative;display:flex;flex-direction:column;align-items:center;gap:3px;padding:8px 0 14px;border:0;border-radius:14px;background:none;color:var(--ink3);cursor:pointer;min-height:60px}
.bpd-week small{font-size:12px}.bpd-week b{font:700 18px var(--sysd);color:var(--ink2);font-variant-numeric:tabular-nums}
.bpd-week i{position:absolute;bottom:5px;width:6px;height:6px;border-radius:1.5px;background:transparent}
.bpd-week button.has i{background:var(--accent)}
.bpd-week button.on{background:var(--ink)}.bpd-week button.on b,.bpd-week button.on small{color:#1F1A15}
.bpd-ph{flex:none;width:52px;height:52px;border-radius:12px;object-fit:cover}
.bpd-none{margin:8px 20px;padding:24px;border-radius:22px;background:var(--card);text-align:center;color:var(--ink2);font-size:15px}
.bpd-grid{display:grid;grid-template-columns:repeat(3,1fr);gap:3px;margin:0 20px;border-radius:22px;overflow:hidden}
.bpd-grid img{width:100%;aspect-ratio:1;object-fit:cover;cursor:pointer}
@media (prefers-reduced-motion:reduce){.bps-slide.on .bpr-route path,.bps-slide.on .bpr-stop{transition:none}.bps-slide.on .bpr-sl,.bps-slide.on .bpr-finseals .r5-seal{animation:none;opacity:1}}
#phone.reduce-motion .bps-slide.on .bpr-sl,#phone.reduce-motion .bps-slide.on .bpr-finseals .r5-seal{animation:none;opacity:1}
`;
  document.head.appendChild(st);
})(window.Proto);
