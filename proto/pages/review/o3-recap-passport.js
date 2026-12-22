/* review-o3 (wave-1224 lane O3) — "something of mine after playing". PROPOSALS for the owner's review, not approved.
   What already exists in the approved prototype and is NOT redesigned here:
     game-recap (stories), play-recap (route redraw + share card), tools-monthly-recap, crew-diary,
     roam-passport, passport-sets / stamp-set / stamp-earn / set-reward, badges (收集册), collection-book (收集册).
   What these pages propose (each component carries its native primitive in data-native):
     review-o3-run-recap   one scrolling recap after ANY game: route, stations, choices → consequences, companions,
                           time, share preview → system share sheet (ShareLink). Close leading, no sounds.
     review-o3-monthly     月度回顾 rules made visible: my runs only, local-month boundaries, a replayed route counts
                           once (×2 shown), withdrawn runs not counted, designed empty state.
     review-o3-passport    护照 + 收集册 merged: ONE page with 印章 · 勋章 · 卡片 (badges + collection-book are
                           duplicates today); fair stamps — one per station visit record, merchant-verified colour
                           version, seasonal limited stamps with stock and no double claim (server decides; client shows).
   Player side dark; 16 pt margins; one palette (direction A tokens from 00-r5a-kit.js); labels, not sentences. */
(function (P) {
  'use strict';
  const esc = P.esc, I = P.icon;
  const R = () => P.r5;
  const BP = () => P.bp || {};
  const at = (o) => (o ? P.ui.attrs(o) : '');
  const AREA = '评审 · O3';
  const IDS = ['review-o3-run-recap', 'review-o3-monthly', 'review-o3-passport'];
  const skin = (el) => { el.classList.add('r5a', 'o3'); if (P.r5segify) P.r5segify(el); };
  const share = (title, sub) => at({ 'bp-share-cfg': { title, sub } });

  Object.assign(window.__EN = window.__EN || {}, {
    '本局回顾': 'Run recap', '路线': 'Route', '站点': 'Stops', '你的选择': 'Your choices', '同伴': 'Companions', '用时': 'Time',
    '分享预览': 'Share preview', '分享': 'Share', '完成': 'Done', '只看我的': 'Mine only', '月度回顾': 'Monthly recap',
    '重玩合并': 'Replays merged', '已撤回不计': 'Withdrawn not counted', '护照': 'Passport', '印章': 'Stamps', '勋章': 'Badges', '卡片': 'Cards',
    '商家彩色版': 'Merchant colour', '限定': 'Limited', '已领取': 'Claimed', '已领完': 'All claimed', '剩余': 'Left',
  });

  /* ======================= review-o3-run-recap ======================= */
  const STN = [['外白渡桥', '渡', '19:32'], ['礼查饭店', '礼', '19:44'], ['上海大厦', '厦', '19:58'], ['邮政大楼', '邮', '20:15'], ['四行仓库', '仓', '20:31'], ['乍浦路桥', '乍', '20:46']];
  const CHOICES = [
    ['礼查饭店', '跟着门童走侧门', '解锁隐藏线索「旧账本」', 'ok'],
    ['邮政大楼', '先拍照再答题', '答题限时少 30 秒', 'wait'],
    ['四行仓库', '把线索分给队友', '队伍提前 6 分钟到终点', 'ok'],
  ];
  const MATES = [['我', '3 枚印章 · 2 条线索'], ['林夕', '2 枚印章 · 拍照 4 张'], ['阿哲', '1 枚印章 · 解开谜题 2 个']];
  const face = (n) => { const c = BP().crew && BP().crew.club; const p = c && c.people.find((x) => x[0] === n); return (p && p[1]) || 'assets/avatar.jpg'; };
  const ROUTE = [[24, 150], [60, 120], [92, 108], [128, 84], [170, 76], [206, 60], [246, 64], [282, 40], [318, 30]];
  const routeSvg = () => `<svg viewBox="0 0 342 180" class="o3-route" role="img" aria-label="路线：6 站"><path d="M${ROUTE.map((p) => p.join(' ')).join(' L')}" fill="none" stroke="#FF6F61" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>${[0, 2, 3, 5, 6, 8].map((k, i) => `<g transform="translate(${ROUTE[k][0]} ${ROUTE[k][1]})"><rect x="-11" y="-11" width="22" height="22" rx="3" fill="#B8281F"/><text y="5" text-anchor="middle" font-size="13" font-weight="900" fill="#FFF3EA" font-family="DD Serif,Songti SC,serif">${STN[i][1]}</text></g>`).join('')}</svg>`;
  P.page({
    id: 'review-o3-run-recap', title: '本局回顾', area: AREA, route: null, large: false, dockHide: true,
    states: ['normal', 'solo', 'free-roam', 'loading', 'error'],
    nav: { title: '本局回顾', right: [{ icon: 'share', label: '分享', on: { 'bp-share-cfg': { title: '外滩夜行计划', sub: '本局回顾' } } }] },
    render: ({ state, ui }) => {
      const r5 = R();
      if (state === 'loading') return ui.skeleton('detail');
      if (state === 'error') return ui.error({ title: '回顾没有读到' });
      const free = state === 'free-roam';
      const solo = state === 'solo' || free;
      const hero = r5.hero({ kicker: '完成 · 12月18日 20:46', title: free ? '自由漫游 · 外滩' : '外滩夜行计划' });
      const stats = r5.stats([{ v: '3.2', unit: 'km', l: '距离' }, { v: '1:14', l: '用时' }, { v: free ? '4' : '6/6', l: '站点' }]);
      const stations = r5.tl((free ? STN.slice(0, 4) : STN).map(([n, g, t]) => ({ st: 'done', g, t: n, meta: t })));
      const choices = free ? '' : `${r5.sec('你的选择')}<div class="o3-list" data-native="list.plain">${CHOICES.map(([where, pick, result, tone]) => `<div class="o3-ch"><span class="o3-ch-w">${esc(where)}</span><b>${esc(pick)}</b><span class="o3-ch-r">${r5.badge(r5.tone[tone], result)}</span></div>`).join('')}</div>`;
      const mates = solo ? '' : `${r5.sec('同伴')}${r5.list(MATES.map(([n, what]) => ({ media: face(n), round: true, title: n, sub: what, on: n === '我' ? { tab: 'me' } : { push: 'user-profile', params: { name: n } } })))}`;
      const preview = `${r5.sec('分享预览')}<button type="button" class="o3-card" data-native="sharelink.preview"${share(free ? '自由漫游 · 外滩' : '外滩夜行计划', '本局回顾')} aria-label="分享这张卡片"><span class="o3-card-k">城瘾 · 12月18日</span><b>${free ? '自由漫游 · 外滩' : '外滩夜行计划'}</b>${routeSvg()}<span class="o3-card-s">3.2 km · 1:14 · ${free ? '4' : '6'} 站</span></button>`;
      return `<div class="o3-pad">${hero}</div><div class="o3-routebox" data-native="map.snapshot">${routeSvg()}</div>${stats}
        ${r5.sec('站点')}<div class="o3-pad">${stations}</div>${choices}${mates}${preview}
        <div class="o3-acts" data-native="toolbar.bottom"><button type="button" class="btn primary" data-back>完成</button><button type="button" class="btn secondary"${share('外滩夜行计划', '本局回顾')}>${I('share', 17)}分享</button></div><div style="height:40px"></div>`;
    },
    bind: (root) => skin(root),
  });

  /* ======================= review-o3-monthly ======================= */
  const MONTH = {
    12: { counts: [5, 7, 9], weeks: [1, 0, 2, 2, 0], rows: [['外滩夜行计划', '12/18', 2], ['豫园寻灯', '12/14', 1], ['武康路漫游', '12/09', 1], ['苏州河胶片计划', '12/01', 1]] },
    11: { counts: [2, 3, 3], weeks: [0, 1, 0, 0, 1], rows: [['北外滩夜行', '11/30', 1], ['老码头', '11/08', 1]] },
  };
  let mm = 12;
  P.page({
    id: 'review-o3-monthly', title: '月度回顾', area: AREA, route: null,
    states: ['normal', 'empty', 'loading', 'error', 'signed-out'],
    render: ({ state, ui }) => {
      const r5 = R();
      const head = `<div class="o3-mnav" data-native="toolbar.principal"><button type="button" class="glass-btn" data-o3m="-1" aria-label="上个月"${mm <= 11 ? ' disabled' : ''}>${I('back', 16)}</button><b>2026 年 ${mm} 月</b><button type="button" class="glass-btn" data-o3m="1" aria-label="下个月"${mm >= 12 ? ' disabled' : ''}>${I('chev', 16)}</button></div>`;
      if (state === 'signed-out') return head + ui.signedOut({ title: '登录后查看月度回顾' });
      if (state === 'loading') return head + ui.skeleton('cards');
      if (state === 'error') return head + ui.error({ title: '月度回顾没有读到' });
      const d = MONTH[mm];
      if (state === 'empty') return head + r5.empty({ seal: '月', title: `${mm} 月还没有出门`, action: { t: '去漫游', on: { tab: 'roam' } } });
      const max = Math.max(...d.weeks);
      return `${head}${r5.stats([{ v: String(d.counts[0]), l: '路线' }, { v: String(d.counts[1]), l: '首次地点' }, { v: String(d.counts[2]), l: '印章' }])}
        <div class="o3-rules" data-native="label.caption">${r5.badge(r5.tone.ok, '只看我的')}${r5.badge(r5.tone.info, '重玩合并')}${r5.badge(r5.tone.off, '已撤回不计')}</div>
        ${max > 0 ? `${r5.sec('每周')}<div class="o3-weeks" data-native="chart.bar" role="img" aria-label="每周路线">${d.weeks.map((c, i) => `<div class="o3-wk${c === max ? ' max' : ''}"><i style="height:${Math.round((c / max) * 96)}px"></i><span>第${i + 1}周</span></div>`).join('')}</div>` : ''}
        ${r5.sec('路线')}${r5.list(d.rows.map(([t, day, n]) => ({ seal: t[0], title: t, sub: day, trail: n > 1 ? `<span class="o3-x">×${n}</span>` : '', chev: true, on: { push: 'review-o3-run-recap' } })))}
        <div class="o3-foot">按本地时间分月 · 12/01 00:10 计入 12 月</div><div style="height:40px"></div>`;
    },
    bind: (root) => {
      skin(root);
      root.addEventListener('click', (e) => { const b = e.target.closest('[data-o3m]'); if (!b || b.disabled) return; mm = Math.max(11, Math.min(12, mm + +b.dataset.o3m)); P.nav.setState((location.hash.match(/state=([\w-]+)/) || [0, 'normal'])[1]); });
    },
  });

  /* ======================= review-o3-passport (护照 + 收集册 merged) ======================= */
  // img = order of P.bp.set.stamps (冬季·老城: 园 庙 门 文 渡 铺 浜 南 阁 …); -m art exists only for merchant stops
  const STAMPS = [
    { g: '渡', n: '外白渡桥', img: 5, visits: 2, merchant: false },
    { g: '园', n: '豫园', img: 1, visits: 1, merchant: true },
    { g: '门', n: '老西门', img: 3, visits: 1, merchant: false },
    { g: '文', n: '文庙', img: 4, visits: 3, merchant: true },
    { g: '铺', n: '十六铺', img: 6, visits: 1, merchant: false },
    { g: '庙', n: '城隍庙', img: 2, visits: 0 },
    { g: '南', n: '小南门', img: 8, visits: 0 },
    { g: '阁', n: '大境阁', img: 9, visits: 0 },
  ];
  const LIMITED = [
    { set: 'xmas-bund', n: '圣诞·外滩', left: 128, of: 500, ends: '12月26日', claimed: false },
    { set: 'winter-old', n: '冬季·老城', left: 0, of: 300, ends: '1月15日', claimed: true },
  ];
  // mini-program badge wall: art where the mini-program ships it (assets/xcx), the A seal otherwise (as `badges`)
  const BADGES = [['开始在场', 'assets/xcx/badge-arrival.png'], ['完成一程', 'assets/xcx/badge-route.png'], ['夜行者', '夜'], ['老建筑通', '建'], ['雨中漫游', '雨', true], ['一日三城', '城', true]];
  const CARDS = [['外滩夜色', '明信片', 0], ['苏州河', '明信片', 2], ['夜行侦探', '角色卡', 8], ['钟表匠老周', '角色卡', 7]];
  let tab = 0;
  const stampTile = (s) => {
    const got = s.visits > 0;
    const src = `assets/badges/stamp-${s.img}${got ? (s.merchant ? '-m' : '') : '-l'}.webp`;
    return `<button type="button" class="o3-st${got ? '' : ' off'}" data-native="grid.item+context-menu" aria-label="${esc(s.n)}${got ? `，${s.visits} 次到访` : '，未盖'}"${at({ sheet: 'o3-stamp', params: { n: s.n } })}><img src="${src}" alt=""><b>${esc(s.n)}</b><span>${got ? `${s.merchant ? '彩色 · ' : ''}${s.visits} 次` : '未盖'}</span></button>`;
  };
  const limitedRow = (l, state) => {
    const r5 = R();
    const soldOut = l.left === 0 || state === 'sold-out';
    const claimed = l.claimed || state === 'claimed';
    const badge = claimed ? r5.badge(r5.tone.ok, '已领取') : soldOut ? r5.badge(r5.tone.off, '已领完') : r5.badge(r5.tone.run, `剩余 ${l.left}/${l.of}`);
    return `<div class="o3-lim" data-native="list.row"><img src="assets/badges/set-${l.set}${claimed ? '' : '-l'}.webp" alt=""><span class="tx"><b>${esc(l.n)} ${r5.badge(r5.tone.wait, '限定')}</b><span>${badge}<em>·</em>至 ${esc(l.ends)}</span></span>${claimed || soldOut ? '' : `<button type="button" class="btn primary sm" data-native="button.prominent+haptic" data-busy data-busy-then='{"toast":"已领取"}'>领取</button>`}</div>`;
  };
  P.page({
    id: 'review-o3-passport', title: '护照', area: AREA, route: null,
    states: ['normal', 'empty', 'claimed', 'sold-out', 'loading', 'error', 'signed-out'],
    sheets: {
      'o3-stamp': (ctx) => {
        const r5 = R(); const s = STAMPS.find((x) => x.n === ((ctx && ctx.params && ctx.params.n) || '豫园')) || STAMPS[1];
        return `<h4>${esc(s.n)}</h4><div class="o3-sheet"><img src="assets/badges/stamp-${s.img}${s.visits ? (s.merchant ? '-m' : '') : '-l'}.webp" alt="" width="132" height="132">${r5.kv([['到访记录', s.visits ? `${s.visits} 次 · ${s.visits} 枚` : '未盖'], ['版本', s.merchant ? '商家彩色版' : s.visits ? '基础版' : '未盖'], ['最近一次', s.visits ? '12月18日 19:32' : '未盖']])}</div>`;
      },
    },
    render: ({ state, ui }) => {
      const r5 = R();
      const seg = ui.seg(['印章', '勋章', '卡片'], tab, 'o3p', 'segmented');
      if (state === 'signed-out') return ui.signedOut({ title: '登录后查看护照' });
      if (state === 'loading') return `${seg}${ui.skeleton('cards')}`;
      if (state === 'error') return `${seg}${ui.error({ title: '护照没有读到' })}`;
      const empty = state === 'empty';
      const got = STAMPS.filter((s) => s.visits > 0);
      const visits = got.reduce((a, s) => a + s.visits, 0);
      const stats = r5.stats([{ v: empty ? '0' : String(visits), l: '印章' }, { v: empty ? '0' : String(got.filter((s) => s.merchant).length), l: '彩色' }, { v: empty ? '0' : String(BADGES.filter((b) => !b[2]).length), l: '勋章' }, { v: empty ? '0' : String(CARDS.length), l: '卡片' }]);
      const stamps = empty ? r5.empty({ seal: '印', title: '还没有印章', action: { t: '去漫游', on: { tab: 'roam' } } })
        : `${r5.sec('限定印章')}<div class="o3-lims">${LIMITED.map((l) => limitedRow(l, state)).join('')}</div>${r5.sec('站点印章', { t: '套组', on: { push: 'passport-sets' } })}<div class="o3-grid">${STAMPS.map(stampTile).join('')}</div><div class="o3-foot">每次到访一枚 · 商家核验后为彩色</div>`;
      const badges = empty ? r5.empty({ seal: '场', title: '还没有勋章', action: { t: '去探索', on: { tab: 'roam' } } })
        : `<div class="o3-grid">${BADGES.map(([n, img, locked]) => `<button type="button" class="o3-st${locked ? ' off' : ''}" data-native="grid.item" aria-label="${esc(n)}"${at({ push: 'badges' })}>${img.length > 1 ? `<img src="${img}" alt="">` : r5.seal(img, { z: 60, rot: -4, off: !!locked, gold: !locked })}<b>${esc(n)}</b><span>${locked ? '未点亮' : '已点亮'}</span></button>`).join('')}</div>`;
      const cards = empty ? r5.empty({ icon: 'photo', title: '还没有卡片' })
        : `<div class="o3-cards">${CARDS.map(([n, k, i]) => `<button type="button" class="o3-cd" data-native="grid.item" style="background-image:url(${(BP().photos || [])[i % 9] || ''})" aria-label="${esc(k)} ${esc(n)}"${at({ toast: n })}><span>${esc(k)}</span><b>${esc(n)}</b></button>`).join('')}</div>`;
      return `${seg}${stats}${ui.pane('o3p', 0, stamps, tab)}${ui.pane('o3p', 1, badges, tab)}${ui.pane('o3p', 2, cards, tab)}<div style="height:48px"></div>`;
    },
    bind: (root) => {
      skin(root);
      root.addEventListener('click', (e) => { const b = e.target.closest('.seg button[data-p]'); if (b) tab = +b.dataset.p || 0; });
    },
  });

  const st = document.createElement('style');
  st.textContent = `
#phone .o3{--m:16px}
#phone .o3 .r5-stats,#phone .o3 .r5-sec,#phone .o3 .r5-list,#phone .o3 .r5-kv,#phone .o3 .seg,#phone .o3 .r5-empty{margin-left:var(--m)!important;margin-right:var(--m)!important}
#phone .o3 .o3-pad{padding:0 var(--m)}
#phone .o3 .o3-routebox{margin:8px var(--m) 16px;border-radius:20px;background:var(--card);padding:8px}
#phone .o3 .o3-route{width:100%;height:auto;display:block}
#phone .o3 .o3-list{margin:0 var(--m);background:var(--card);border-radius:20px;overflow:hidden}
#phone .o3 .o3-ch{display:grid;gap:4px;padding:14px 16px}
#phone .o3 .o3-ch+.o3-ch{border-top:1px solid var(--line)}
#phone .o3 .o3-ch-w{font:600 13px var(--sys);color:var(--ink2)}
#phone .o3 .o3-ch b{font:600 17px var(--sys);color:var(--ink)}
#phone .o3 .o3-card{display:grid;gap:6px;width:calc(100% - 32px);margin:0 var(--m);padding:18px;border-radius:22px;background:linear-gradient(160deg,#2E261F,#15110D);text-align:left;color:var(--ink);border:1px solid var(--line)}
#phone .o3 .o3-card-k,#phone .o3 .o3-card-s{font:600 13px var(--sys);color:var(--ink2)}
#phone .o3 .o3-card b{font:900 24px var(--serif)}
#phone .o3 .o3-acts{display:grid;grid-template-columns:1fr 1fr;gap:12px;margin:24px var(--m) 0}
#phone .o3 .o3-mnav{display:flex;align-items:center;justify-content:space-between;margin:4px var(--m) 16px}
#phone .o3 .o3-mnav b{font:700 17px var(--sys)}
#phone .o3 .o3-rules{display:flex;flex-wrap:wrap;gap:8px 12px;margin:12px var(--m) 0}
#phone .o3 .o3-weeks{display:grid;grid-template-columns:repeat(5,1fr);gap:8px;align-items:end;height:128px;margin:0 var(--m)}
#phone .o3 .o3-wk{display:grid;justify-items:center;gap:6px}
#phone .o3 .o3-wk i{display:block;width:100%;min-height:4px;border-radius:8px;background:rgba(242,235,223,.18)}
#phone .o3 .o3-wk.max i{background:var(--accent)}
#phone .o3 .o3-wk span{font:500 12px var(--sys);color:var(--ink3)}
#phone .o3 .o3-x{font:700 15px var(--sys);color:var(--ink2)}
#phone .o3 .o3-foot{margin:12px var(--m) 0;font:500 13px var(--sys);color:var(--ink3)}
#phone .o3 .o3-grid{display:grid;grid-template-columns:repeat(3,1fr);gap:12px;margin:0 var(--m)}
#phone .o3 .o3-st{border:0!important;box-shadow:none!important;display:grid;justify-items:center;gap:4px;padding:12px 6px;border-radius:18px;background:var(--card);color:var(--ink)}
#phone .o3 .o3-st img{width:72px;height:72px;object-fit:contain}
#phone .o3 .o3-st b{font:600 15px var(--sys)}
#phone .o3 .o3-st span{font:500 12px var(--sys);color:var(--ink2)}
#phone .o3 .o3-st.off img{opacity:.55}
#phone .o3 .o3-lims{display:grid;gap:12px;margin:0 var(--m)}
#phone .o3 .o3-lim{display:flex;align-items:center;gap:12px;padding:12px 16px;border-radius:20px;background:var(--card)}
#phone .o3 .o3-lim img{width:52px;height:52px;object-fit:contain}
#phone .o3 .o3-lim .tx{flex:1;display:grid;gap:4px}
#phone .o3 .o3-lim .tx b{font:600 17px var(--sys);display:flex;gap:8px;align-items:center}
#phone .o3 .o3-lim .tx span{font:500 13px var(--sys);color:var(--ink2);display:flex;gap:6px;align-items:center}
#phone .o3 .o3-lim em{font-style:normal;color:var(--ink3)}
#phone .o3 .o3-lim .btn.sm{min-height:44px;padding:0 18px;width:auto}
#phone .o3 .o3-cards{display:grid;grid-template-columns:1fr 1fr;gap:12px;margin:0 var(--m)}
#phone .o3 .o3-cd{aspect-ratio:3/4;border-radius:18px;background:center/cover var(--card);display:flex;flex-direction:column;justify-content:flex-end;padding:12px;text-align:left;color:#FFF7EE;box-shadow:inset 0 -80px 60px -30px rgba(0,0,0,.7)}
#phone .o3 .o3-cd span{font:500 12px var(--sys);opacity:.8}
#phone .o3 .o3-cd b{font:700 17px var(--sys)}
.o3-sheet{display:grid;justify-items:center;gap:16px;padding:8px 16px 24px}
`;
  document.head.appendChild(st);
  P.o3ids = IDS;
})(window.Proto);
