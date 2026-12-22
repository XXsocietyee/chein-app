/* #/home2-b — home direction B · "dark logistics" structure (owner X reference 12-22):
   location line at the top · ONE headline mixing grey and white words with inline icons · a search field ·
   a row of 4 big quick-action tiles with 3D orbs (扫码 · 地图 · 票夹 · 玩法) · ONE focused task card (From → To, the next stamp).
   Everything else (tonight, featured themes, seasonal, start something) sits below in quiet grouped cards.
   Games are tucked behind the 4th quick action (玩法) → games drawer. */
(function (P) {
  'use strict';
  const V = P.v2; const at = V.at; const I = V.I; const esc = P.esc;
  const hs = () => P.hs.data;
  const K = 'h2b-';

  const css = document.createElement('style');
  css.textContent = `
.${K}loc{display:flex;align-items:center;justify-content:space-between;padding:62px 16px 0 22px}
.${K}loc button.l{display:flex;align-items:center;gap:6px;background:none;border:0;padding:6px 0;color:var(--ink2);font:500 15px var(--sys)}
.${K}loc .r{display:flex;gap:10px}
.${K}hl{margin:22px 24px 22px}
.${K}task{padding:20px 18px 18px}
.${K}task .hd{display:flex;align-items:center;justify-content:space-between;margin-bottom:8px}
.${K}task .meta{display:flex;gap:18px;margin:14px 0 16px;padding-top:14px;box-shadow:inset 0 .5px 0 rgba(255,255,255,.08)}
.${K}task .meta div{display:flex;flex-direction:column;gap:2px}
.${K}task .meta b{font:700 22px var(--sysd);letter-spacing:-.3px}.${K}task .meta span{font:400 12px var(--sys);color:var(--ink3)}
.${K}task .acts{display:flex;gap:10px}.${K}task .acts .v2-pill{flex:1}
.${K}task .seal{position:absolute;right:18px;top:62px}
.${K}tonight{display:flex;gap:14px;align-items:center;padding:14px;cursor:pointer}
.${K}tonight .im{width:84px;height:84px;border-radius:20px;background:#222 center/cover;flex:none}
.${K}tonight .tx{flex:1;min-width:0}.${K}tonight b{display:block;font:600 17px var(--sys)}.${K}tonight span{display:block;font:400 13px var(--sys);color:var(--ink2);margin-top:3px}
.${K}tonight .t{font:700 15px var(--sysd);color:var(--lantern)}
.${K}grid{display:grid;grid-template-columns:1fr 1fr;gap:12px;margin:0 16px}
.${K}grid div{cursor:pointer}
.${K}grid .im{aspect-ratio:1/1;border-radius:24px;background:#222 center/cover}
.${K}grid b{display:block;margin:10px 4px 0;font:600 15px var(--sys)}.${K}grid small{display:block;margin:2px 4px 0;font:400 12px var(--sys);color:var(--ink2)}
.${K}xm{display:flex;gap:10px;margin:0 16px;overflow-x:auto;scrollbar-width:none}
.${K}xm div{flex:none;width:150px;height:190px;border-radius:24px;background:#222 center/cover;position:relative;overflow:hidden;cursor:pointer}
.${K}xm div::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0) 45%,rgba(0,0,0,.75))}
.${K}xm div span{position:absolute;left:14px;bottom:12px;z-index:1;font:600 15px var(--sys)}.${K}xm div small{display:block;font:400 12px var(--sys);color:rgba(255,255,255,.7)}
`;
  document.head.appendChild(css);

  P.page({
    id: 'home2-b', title: '首页 B · 物流式（exploration only · 仅探索）', area: '评审 · 设计 v2', route: null, nav: false, large: false, tabbar: true,
    states: ['normal', 'loading', 'signed-out', 'no-task'],
    render: ({ state }) => {
      const d = hs(); const out = state === 'signed-out';
      const loc = `<div class="${K}loc"><button class="l" ${at({ push: 'city-picker' })} aria-label="切换城市">${I('loc', 16)}上海 · 黄浦区 外滩附近 ${I('down', 14)}</button><div class="r">${V.fab('bell', { push: 'notifications' }, '通知', 'sm')}</div></div>`;
      if (state === 'loading') return `<div class="v2 v2-screen"><div class="v2-atmo warm"></div><div class="v2-in">${loc}<div style="margin:22px 24px"><div class="sk" style="height:34px;width:80%"></div><div class="sk" style="height:34px;width:60%;margin-top:8px"></div></div><div class="sk" style="height:54px;border-radius:27px;margin:0 16px"></div><div class="v2-qa" style="margin-top:16px">${'<div class="sk" style="height:96px;border-radius:24px"></div>'.repeat(4)}</div><div class="sk" style="height:250px;border-radius:28px;margin:26px 16px"></div></div></div>`;
      const hl = out
        ? `<h1 class="v2-headline ${K}hl"><span class="g">走进</span>城市<span class="ii">${I("pin", 18)}</span><span class="g">一站一枚</span>印章<span class="g">。</span></h1>`
        : `<h1 class="v2-headline ${K}hl"><span class="g">晚上好。今晚</span><span class="ii">${I('moon', 18)}</span><span class="g">适合去</span>老西门<span class="g">，</span>盖第 6 枚<span class="ii">${I('spark', 18)}</span><span class="g">。</span></h1>`;
      const search = `<div class="v2-fsearch inline" ${at({ push: 'search' })} role="button" aria-label="搜索">${I('search', 18)}<span>搜主题、活动、地点</span></div>`;
      const qa = `<div class="v2-qa" style="margin-top:16px">
        <button ${at({ push: 'scan-entry' })} aria-label="扫码打卡">${V.orb('scan', 205)}扫码</button>
        <button ${at({ push: 'search-map' })} aria-label="地图找活动">${V.orb('map', 255)}地图</button>
        <button ${at(out ? { push: 'login' } : { push: 'ticket-wallet' })} aria-label="票夹">${V.orb('ticket', 32)}票夹</button>
        <button data-sheet="v2games" aria-label="玩法：城市大富翁、城市迷雾、城市定向">${V.orb('dice', 335)}玩法</button></div>
        <p class="v2-foot" style="margin-bottom:0">三款游戏收在「玩法」里。</p>`;
      let task;
      if (out) task = V.card(`<div class="${K}task"><div class="hd"><span class="v2-kick">第一枚印章</span></div><div class="leg" style="display:flex;gap:14px;align-items:center">${V.mascot('seal', 64, { look: 'r' })}<div><b style="font:600 18px var(--sys)">冬季 · 老城</b><div style="font:400 13px var(--sys);color:var(--ink2);margin-top:2px">12 枚印章，从豫园开始</div></div></div><div class="acts" style="margin-top:18px">${V.pill('登录后开始', { push: 'login' })}</div></div>`, { foot: '印章册记在你的账号里，换手机也不会丢。' });
      else if (state === 'no-task') task = V.card(`<div class="${K}task" style="text-align:center;padding:28px 18px">${V.mascot('seal', 72, { look: 'u' })}<b style="display:block;font:600 18px var(--sys);margin-top:10px">这一册已经集满了。</b><div style="font:400 14px var(--sys);color:var(--ink2);margin:4px 0 16px">去挑一本新的印章册。</div>${V.pill('全部主题', { push: 'topic-list' }, 'ghost')}</div>`, { foot: '集满的印章册在「我的 · 护照」里。' });
      else task = V.card(`<div class="v2-task ${K}task" style="margin:0;background:none"><div class="hd"><span class="v2-kick">下一枚印章 · 冬季 · 老城 6 / 12</span>${V.fab('route', { toast: '已换成：文庙 · 2.1 km' }, '换一枚', 'sm')}</div>
          <div class="leg"><span class="d"></span><div class="tx"><small>从</small><b>你的位置 · 外滩观景平台</b></div></div><span class="rail" style="top:100px;height:28px"></span>
          <div class="leg"><span class="d to"></span><div class="tx"><small>到</small><b>老西门 · 方浜中路口</b></div></div>
          <div class="meta"><div><b>16 分</b><span>步行</span></div><div><b>1.2 km</b><span>距离</span></div><div><b>18:40</b><span>预计到达</span></div></div>
          <div class="acts">${V.pill(`${I('walk', 20)}出发`, { push: 'stamp-set' })}${V.fab('map', { push: 'search-map' }, '在地图上看')}</div></div>`, { foot: '到了老西门 40 米内，印仔会提醒你盖章。' });
      const tonight = `<div class="v2-sec"><h3>今晚</h3><button ${at({ push: 'activity-list' })}>官方活动 ${I('chev', 13)}</button></div>` + V.card(`<div class="${K}tonight" ${at({ push: 'activity-detail', params: { id: 'a1' } })} role="button"><span class="im" style="background-image:url(assets/fe-night.jpg)"></span><div class="tx"><span class="t">19:30</span><b>外滩夜行</b><span>黄浦区 · 外滩 · ¥68 · 剩 6 席</span></div>${I('chev', 14)}</div>`, { foot: '离开始还有 1 小时 50 分。' });
      const reco = `<div class="v2-sec"><h3>推荐主题</h3><button ${at({ push: 'topic-list' })}>全部 ${I('chev', 13)}</button></div><div class="${K}grid">${d.reco.map((t) => `<div ${at({ push: 'topic-detail', params: { id: t.id } })} role="button"><span class="im" style="display:block;background-image:url(${t.img})"></span><b>${esc(t.title)}</b><small>${esc(t.metaLine)}</small></div>`).join('')}</div>`;
      const near = `<div class="v2-sec"><h3>附近</h3></div>` + V.card(d.nearby.map((n) => V.row({ img: n.img, title: esc(n.name), sub: n.kind === 2 ? '自由探索' : '城市定向', value: n.dist, on: { push: 'topic-detail', params: { id: n.id } } })).join('') + d.upcoming.map((n) => V.row({ img: n.img, title: esc(n.name), sub: esc(n.remaining), on: { push: 'activity-detail', params: { id: n.id } } })).join(''));
      const xm = `<div class="v2-sec"><h3>圣诞颂歌</h3><button ${at({ push: 'xmas-intro' })}>12.20 — 12.26 ${I('chev', 13)}</button></div><div class="${K}xm">${d.xmasCities.map((c) => `<div style="background-image:url(${c.img})" ${at({ push: 'xmas-hunt', params: { city: c.id } })} role="button"><span>${esc(c.name.split(' · ')[0])}<small>${c.trees} 棵树</small></span></div>`).join('')}</div><p class="v2-foot">选一座城，一路走一路收集。</p>`;
      const start = `<div class="v2-sec"><h3>发起</h3></div>` + V.card([
        V.row({ icon: 'pen', title: '发布城市主题', sub: '地点 + 玩法 + 故事', on: { tab: 'publish' } }),
        V.row({ icon: 'people', title: '创建俱乐部', sub: '带同好走城市', on: { push: 'club-apply' } }),
        V.row({ icon: 'store', title: '成为商家', sub: '让你的店成为一站', on: { push: 'merchant-intro' } }),
      ].join(''));
      return `<div class="v2 v2-screen"><div class="v2-atmo warm"></div><div class="v2-sbar"></div><div class="v2-in">${loc}${hl}${search}${qa}<div style="height:26px"></div>${task}${tonight}${reco}${near}${xm}${start}<div style="height:20px"></div></div></div>`;
    },
  });
})(window.Proto);
