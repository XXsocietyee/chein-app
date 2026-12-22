/* #/home2-a — home direction A · "Lens" structure (owner reference 12-22):
   atmosphere gradient · one HERO DEMO card that shows the thing (印仔 surrounded by tonight's real places, tap one to go) ·
   grouped r28 cards with the explanation as grey footer text UNDER each card · a floating search pinned above the dock.
   Games are tucked into one 2-up tile (玩法) two-thirds down the page → games drawer. */
(function (P) {
  'use strict';
  const V = P.v2; const at = V.at; const I = V.I; const esc = P.esc;
  const hs = () => P.hs.data;
  const K = 'h2a-';

  const css = document.createElement('style');
  css.textContent = `
.${K}top{display:flex;align-items:center;justify-content:space-between;padding:62px 16px 14px}
.${K}city{display:flex;align-items:center;gap:4px;background:none;border:0;color:var(--ink);font:600 17px var(--sys);padding:8px 8px}
.${K}city svg{color:var(--ink3)}
.${K}hero{height:356px}
.${K}hero .stage{position:absolute;left:0;right:0;top:0;height:220px}
.${K}hero .me{position:absolute;left:50%;top:56px;margin-left:-52px}
.${K}hero .halo{position:absolute;left:50%;top:40px;width:200px;height:150px;margin-left:-100px;border-radius:50%;background:radial-gradient(closest-side,rgba(242,179,107,.28),rgba(242,179,107,0))}
.${K}chip{position:absolute;display:flex;align-items:center;gap:8px;height:38px;padding:0 14px 0 5px;border-radius:19px;border:0;color:var(--ink);font:500 14px var(--sys);
  background:rgba(30,26,40,.58);backdrop-filter:blur(16px);-webkit-backdrop-filter:blur(16px);box-shadow:inset 0 0 0 .5px rgba(255,255,255,.16),0 8px 18px rgba(0,0,0,.25);white-space:nowrap;transition:transform .32s var(--spring)}
.${K}chip:active{transform:scale(.94)}
.${K}chip i{width:28px;height:28px;border-radius:50%;background:#333 center/cover;flex:none}
.${K}chip small{color:var(--ink3);font:400 12px var(--sys)}
.${K}hero .copy{position:absolute;left:22px;right:22px;bottom:20px}
.${K}hero h1{margin:0;font:800 30px/1.15 var(--sysd);letter-spacing:-.6px}
.${K}hero p{margin:6px 0 16px;font:400 15px var(--sys);color:var(--ink2)}
.${K}hero .acts{display:flex;gap:10px;align-items:center}
.${K}hero .acts .v2-pill{flex:1}
.${K}book{padding:18px 18px 16px}
.${K}book .hd{display:flex;align-items:baseline;justify-content:space-between}
.${K}book .n{font:800 40px/1 var(--sysd);letter-spacing:-1px}.${K}book .n small{font:500 15px var(--sys);color:var(--ink3);margin-left:6px;letter-spacing:0}
.${K}book .seals{display:flex;gap:6px;margin-top:14px}
.${K}book .seals .a1-seal{flex:none}
.${K}rail{display:flex;gap:12px;overflow-x:auto;padding:0 16px;scroll-snap-type:x mandatory;scrollbar-width:none}
.${K}rail::-webkit-scrollbar{display:none}
.${K}tc{flex:none;width:300px;scroll-snap-align:center;cursor:pointer}
.${K}tc .im{height:200px;border-radius:var(--r);background:#222 center/cover;position:relative;overflow:hidden}
.${K}tc .im::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0) 55%,rgba(0,0,0,.55))}
.${K}tc .im span{position:absolute;left:16px;bottom:14px;z-index:1;font:600 13px var(--sys);color:rgba(255,255,255,.85)}
.${K}tc b{display:block;margin:12px 4px 2px;font:600 17px var(--sys)}
.${K}tc small{display:block;margin:0 4px;font:400 13px var(--sys);color:var(--ink2)}
.${K}xm{position:relative;height:184px;background:#111 center/cover}
.${K}xm::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(12,11,15,.05),rgba(12,11,15,.85))}
.${K}xm .tx{position:absolute;left:18px;right:18px;bottom:16px;z-index:1}
.${K}xm .tx b{font:700 24px var(--sysd)}.${K}xm .tx span{display:block;font:400 13px var(--sys);color:var(--ink2);margin-top:2px}
.${K}games{display:flex;margin-left:2px}.${K}games i{width:34px;height:34px;border-radius:11px;background:#222 center/cover;box-shadow:0 0 0 2px #1a1720;margin-left:-8px}
.${K}games i:first-child{margin-left:0}
.${K}tk{font:800 44px/1 var(--sysd);letter-spacing:-1px}
.${K}ttabs{display:flex;gap:22px;margin:30px 32px 14px}
.${K}ttabs button{background:none;border:0;padding:0;color:var(--ink3);font:700 20px var(--sysd)}
.${K}ttabs button.on{color:var(--ink)}
.${K}fd{margin:0 16px 22px;cursor:pointer}
.${K}fd .im{height:190px;border-radius:var(--r);background:#222 center/cover}
.${K}fd b{display:block;margin:12px 4px 2px;font:600 17px var(--sys)}
.${K}fd small{display:block;margin:0 4px;font:400 13px var(--sys);color:var(--ink2)}
.${K}sticky{position:sticky;bottom:-68px;height:54px;margin:10px 0 -64px;z-index:30}
.${K}sticky .v2-fsearch{bottom:0}
`;
  document.head.appendChild(css);

  const stampsRow = (signedOut) => {
    const set = (P.a1 && P.a1.passportSet) || [];
    if (!P.a1 || !P.a1.seal) return '';
    const rot = [-6, 4, -3, 7, -4, 3, -7, 5, -2, 6, -5, 2];
    return set.slice(0, 7).map((s, i) => P.a1.seal(s[0], { z: 38, rot: s[2] && !signedOut ? rot[i] : 0, off: !s[2] || signedOut })).join('');
  };

  P.page({
    id: 'home2-a', title: '首页 A · Lens 式（exploration only · 仅探索）', area: '评审 · 设计 v2', route: null, nav: false, large: false, tabbar: true,
    states: ['normal', 'loading', 'signed-out'],
    render: ({ state }) => {
      const d = hs(); const out = state === 'signed-out';
      const top = `<div class="${K}top"><button class="${K}city" ${at({ push: 'city-picker' })} aria-label="切换城市">上海 ${I('down', 16)}</button>${V.fab('bell', { push: 'notifications' }, '通知', 'sm')}</div>`;
      if (state === 'loading') {
        return `<div class="v2 v2-screen"><div class="v2-atmo"></div><div class="v2-in">${top}<div class="sk" style="height:356px;border-radius:28px;margin:0 16px"></div><div class="sk" style="height:132px;border-radius:28px;margin:26px 16px 0"></div><div class="sk" style="height:200px;border-radius:28px;margin:26px 16px 0"></div></div></div>`;
      }
      const chips = [
        { t: '外滩夜行', s: '今晚 19:30', img: 'assets/fe-night.jpg', on: { push: 'activity-detail', params: { id: 'a1' } }, x: 14, y: 22 },
        { t: '苏州河', s: '2.8 km', img: 'assets/shanghai-slice.jpg', on: { push: 'topic-detail', params: { id: 't2' } }, r: 14, y: 54 },
        { t: '老西门', s: '下一枚', img: 'assets/heat-escape.jpg', on: out ? { push: 'login' } : { push: 'stamp-set' }, r: 20, y: 150 },
        { t: '豫园', s: '3 天后', img: 'assets/treasure-hunter.jpg', on: { push: 'activity-detail', params: { id: 'a3' } }, x: 22, y: 124 },
      ];
      const hero = `<div class="v2-hero ${K}hero"><div class="stage">${chips.map((c, i) => `<button class="${K}chip v2-float" style="${c.r != null ? `right:${c.r}px` : `left:${c.x}px`};top:${c.y}px;animation-delay:${-i * 1.1}s" ${at(c.on)} aria-label="${c.t} ${c.s}"><i style="background-image:url(${c.img})"></i>${c.t} <small>${c.s}</small></button>`).join('')}<span class="halo"></span><span class="me">${V.mascot('seal', 104, { look: 'l' })}</span></div>
        <div class="copy"><h1>${out ? '认识城瘾。' : '今晚，去哪儿盖章。'}</h1><p>${out ? '走进城市，一站一枚印章。' : '附近 4 个据点开着，步行都在 20 分钟内。'}</p>
        <div class="acts">${out ? V.pill('登录', { push: 'login' }) : V.pill(`${I('compass', 20)}开始探索`, { tab: 'roam' })}${V.fab('map', { push: 'search-map' }, '地图找活动')}</div></div></div>
        <p class="v2-foot">点一个地点直接过去；印仔会看向离你最近的那个。</p>`;
      const book = V.card(`<div class="${K}book"><div class="hd"><span class="v2-kick">冬季 · 老城 印章册</span>${I('chev', 14)}</div><div class="hd" style="margin-top:8px"><span class="n">${out ? 0 : 5}<small>/ 12 枚</small></span></div><div class="seals">${stampsRow(out)}</div></div>`,
        { on: out ? { push: 'login' } : { push: 'stamp-set' }, foot: out ? '登录后开始收集。12 枚集满换老城限定徽章。' : '下一枚在老西门，1.2 km。12 枚集满换老城限定徽章。' });
      const reco = `<div class="v2-sec"><h3>推荐主题</h3><button ${at({ push: 'topic-list' })}>全部 ${I('chev', 13)}</button></div><div class="${K}rail">${d.reco.map((t) => `<div class="${K}tc" ${at({ push: 'topic-detail', params: { id: t.id } })} role="button" aria-label="${esc(t.title)}"><div class="im" style="background-image:url(${t.img})"><span>${esc(t.tag)}</span></div><b>${esc(t.title)}</b><small>${esc(t.metaLine)}</small></div>`).join('')}</div>`;
      const near = `<div class="v2-sec"><h3>附近</h3><button ${at({ push: 'activity-list' })}>官方活动 ${I('chev', 13)}</button></div>`
        + V.card(d.nearby.map((n) => V.row({ img: n.img, title: esc(n.name), sub: n.kind === 2 ? '自由探索' : '城市定向', value: n.dist, on: { push: 'topic-detail', params: { id: n.id } } })).join('')
          + d.upcoming.map((n) => V.row({ img: n.img, title: esc(n.name), sub: esc(n.remaining), on: { push: 'activity-detail', params: { id: n.id } } })).join(''), { foot: '按步行距离排序，只算你现在的位置。' });
      const c = d.xmasCities;
      const season = `<div class="v2-sec"><h3>季节限定</h3></div>` + V.card(`<div class="${K}xm" style="background-image:url(assets/gameplay/xm-sh.jpg)"><div class="tx"><span class="v2-kick" style="color:rgba(255,255,255,.7)">12.20 — 12.26</span><b>圣诞颂歌</b><span>${c.length} 座城 · ${c.reduce((n, x) => n + x.trees, 0)} 棵树</span></div></div>${c.map((x) => V.row({ title: esc(x.name.split(' · ')[0]), sub: esc(x.name.split(' · ')[1] || ''), value: x.trees + ' 棵', on: { push: 'xmas-hunt', params: { city: x.id } } })).join('')}`,
        { foot: '改编自狄更斯《圣诞颂歌》（1843）。选一座城，一路走一路收集。' });
      const tiles = `<div class="v2-sec"><h3>更多</h3></div><div class="v2-tiles2">
        <div class="v2-tile" ${at(out ? { push: 'login' } : { push: 'ticket-wallet' })} role="button" aria-label="票夹"><div class="${K}tk">${out ? "—" : "2"}</div><div><b>票夹</b><br><span>${out ? '登录后查看' : '张待使用'}</span></div></div>
        <div class="v2-tile" data-sheet="v2games" role="button" aria-label="玩法：城市大富翁、城市迷雾、城市定向"><span class="${K}games">${V.GAMES.map((g) => `<i style="background-image:url(${g.img})"></i>`).join('')}</span><div><b>玩法</b><br><span>大富翁 · 迷雾 · 定向</span></div></div></div>
        <p class="v2-foot">三款游戏收在「玩法」里；首页只留一个入口。</p>`;
      const start = `<div class="v2-sec"><h3>发起</h3></div>` + V.card([
        V.row({ icon: 'pen', title: '发布城市主题', sub: '地点 + 玩法 + 故事', on: { tab: 'publish' } }),
        V.row({ icon: 'people', title: '创建俱乐部', sub: '带同好走城市', on: { push: 'club-apply' } }),
        V.row({ icon: 'store', title: '成为商家', sub: '让你的店成为一站', on: { push: 'merchant-intro' } }),
      ].join(''), { foot: '在一座城里挑几个地点，给每个地点配一个玩法，串成一条路线。' });
      const fitem = (t, kind) => `<div class="${K}fd" ${at({ push: kind === 'a' ? 'activity-detail' : 'topic-detail', params: { id: t.id } })} role="button"><div class="im" style="background-image:url(${t.img})"></div><b>${esc(t.name)}</b><small>${esc(t.eyebrow)} · ${t.price ? '¥' + t.price + ' 起' : '免费'} · ${esc(t.place)}</small></div>`;
      const feed = `<div data-v2tabs><div class="${K}ttabs v2-ttabs" style="margin:30px 32px 14px"><button class="on" data-v2tab="t">发现主题</button><button data-v2tab="a">活动</button></div>
        <div data-v2pane="t">${d.feedTopics.map((t) => fitem(t, 't')).join('')}</div><div data-v2pane="a" hidden>${d.feedActivities.map((t) => fitem(t, 'a')).join('')}</div></div>`;
      const search = `<div class="${K}sticky">${V.fsearch('搜主题、活动、地点', { push: 'search' }, 'seal')}</div>`;
      return `<div class="v2 v2-screen"><div class="v2-atmo"></div><div class="v2-sbar"></div><div class="v2-in">${top}${hero}${book}${reco}${near}${season}${tiles}${start}${feed}</div>${search}</div>`;
    },
  });
})(window.Proto);
