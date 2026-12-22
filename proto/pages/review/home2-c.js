/* #/home2-c — home direction C · "map-first city" structure (Apple Maps / Find My pattern):
   the city IS the home. Full-bleed night map with tonight's places as photo pins and 印仔 as "you";
   floating glass controls; one bottom sheet with a grabber that snaps peek ↔ expanded (drag or tap).
   Tap a pin → the sheet becomes that place. Expanded sheet holds stamps, featured themes, seasonal, start-something,
   and — last — one 玩法 row (games drawer). */
(function (P) {
  'use strict';
  const V = P.v2; const at = V.at; const I = V.I; const esc = P.esc;
  const hs = () => P.hs.data;
  const K = 'h2c-';
  const PEEK = 400; const FULL = 790;

  const css = document.createElement('style');
  css.textContent = `
.screen[data-page="home2-c"]{overflow:hidden}
.${K}wrap{position:absolute;inset:0;overflow:hidden;background:#0C0B0F}
.${K}map{position:absolute;left:-40%;top:-6%;width:180%;height:100%;background:url(assets/gameplay/map-9914601-dark.jpg) center/cover;filter:saturate(.7) brightness(.85) hue-rotate(-12deg)}
.${K}tint{position:absolute;inset:0;pointer-events:none;background:radial-gradient(90% 40% at 50% 0%,rgba(122,96,196,.38),rgba(122,96,196,0) 70%),linear-gradient(180deg,rgba(28,23,41,.55),rgba(12,11,15,0) 28%,rgba(12,11,15,0) 60%,rgba(12,11,15,.6))}
.${K}pins{position:absolute;inset:0}
.${K}pin{position:absolute;transform:translate(-50%,-100%);border:0;background:none;padding:0;cursor:pointer;transition:transform .36s var(--spring)}
.${K}pin .ph{display:block;width:46px;height:46px;border-radius:50%;background:#333 center/cover;box-shadow:0 0 0 3px #F4F1EC,0 8px 18px rgba(0,0,0,.5)}
.${K}pin::after{content:"";display:block;width:10px;height:10px;margin:-3px auto 0;background:#F4F1EC;clip-path:polygon(0 0,100% 0,50% 100%)}
.${K}pin .lb{position:absolute;left:50%;top:100%;transform:translateX(-50%);margin-top:4px;white-space:nowrap;font:600 12px var(--sys);color:var(--ink);text-shadow:0 1px 3px rgba(0,0,0,.9)}
.${K}pin.on{transform:translate(-50%,-100%) scale(1.22);z-index:3}
.${K}pin.on .ph{box-shadow:0 0 0 3px var(--lantern),0 10px 24px rgba(0,0,0,.6)}
.${K}pin.on::after{background:var(--lantern)}
.${K}pin.st .ph{border-radius:10px;width:36px;height:36px;display:grid;place-items:center;background:#C8372D;color:#FFF3EA;font:900 19px/1 var(--a1-serif,serif);box-shadow:0 0 0 2px rgba(255,243,234,.85),0 6px 14px rgba(0,0,0,.5);transform:rotate(-5deg)}
.${K}pin.st.off .ph{background:rgba(12,11,15,.7);color:rgba(244,241,236,.7);box-shadow:inset 0 0 0 1.5px rgba(244,241,236,.5),0 6px 14px rgba(0,0,0,.5)}
.${K}pin.st::after{display:none}
.${K}me{position:absolute;left:46%;top:290px;transform:translate(-50%,-50%)}
.${K}me::before{content:"";position:absolute;left:50%;top:58%;width:120px;height:120px;margin:-60px 0 0 -60px;border-radius:50%;background:radial-gradient(closest-side,rgba(242,179,107,.30),rgba(242,179,107,0));animation:${K}pulse 2.8s ease-out infinite}
@keyframes ${K}pulse{0%{transform:scale(.6);opacity:1}100%{transform:scale(1.3);opacity:0}}
.${K}top{position:absolute;left:16px;right:16px;top:58px;display:flex;align-items:center;gap:10px;z-index:5}
.${K}city{height:48px;padding:0 18px;border-radius:24px;border:0;display:flex;align-items:center;gap:6px;color:var(--ink);font:600 17px var(--sys);background:rgba(44,40,52,.62);backdrop-filter:blur(20px) saturate(170%);-webkit-backdrop-filter:blur(20px) saturate(170%);box-shadow:inset 0 0 0 .5px rgba(255,255,255,.18),0 8px 24px rgba(0,0,0,.35)}
.${K}city small{font:400 13px var(--sys);color:var(--ink2)}
.${K}side{position:absolute;right:16px;display:flex;flex-direction:column;gap:10px;z-index:5;transition:bottom .5s var(--spring),opacity .25s}
.${K}sheet{position:absolute;left:0;right:0;bottom:0;height:${FULL}px;z-index:10;border-radius:34px 34px 0 0;background:rgba(22,20,28,.86);backdrop-filter:blur(30px) saturate(180%);-webkit-backdrop-filter:blur(30px) saturate(180%);box-shadow:inset 0 .5px 0 rgba(255,255,255,.14),0 -10px 40px rgba(0,0,0,.45);transition:transform .55s var(--spring);display:flex;flex-direction:column}
.${K}grab{flex:none;height:26px;display:grid;place-items:center;cursor:grab;touch-action:none}
.${K}grab i{width:38px;height:5px;border-radius:3px;background:rgba(244,241,236,.3)}
.${K}body{flex:1;overflow:hidden;padding-bottom:130px}
.${K}sheet.full .${K}body{overflow-y:auto;scrollbar-width:none}
.${K}hd{display:flex;align-items:flex-end;justify-content:space-between;padding:0 22px 10px}
.${K}hd b{display:block;font:700 24px var(--sysd);letter-spacing:-.3px}.${K}hd span{font:400 14px var(--sys);color:var(--ink2)}
.${K}cards{display:flex;gap:12px;overflow-x:auto;padding:4px 16px 0;scrollbar-width:none;scroll-snap-type:x mandatory;scroll-padding:0 16px}
.${K}cards::-webkit-scrollbar{display:none}
.${K}nc{flex:none;width:156px;cursor:pointer;scroll-snap-align:start;transition:transform .3s var(--spring)}
.${K}nc:active{transform:scale(.96)}
.${K}nc .im{height:96px;border-radius:22px;background:#222 center/cover;position:relative}
.${K}nc .im em{position:absolute;left:10px;top:10px;font:600 12px var(--sys);font-style:normal;padding:4px 9px;border-radius:11px;background:rgba(12,11,15,.6);backdrop-filter:blur(10px)}
.${K}nc b{display:block;margin:10px 4px 0;font:600 15px var(--sys);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.${K}nc small{display:block;margin:2px 4px 0;font:400 12px var(--sys);color:var(--ink2)}
.${K}place{padding:0 16px}
.${K}place .top{display:flex;gap:14px;align-items:center}
.${K}place .im{flex:none;width:96px;height:96px;border-radius:22px;background:#222 center/cover}
.${K}place h2{margin:0 0 4px;font:700 22px var(--sysd)}
.${K}place p{margin:0;font:400 13px/1.4 var(--sys);color:var(--ink2)}
.${K}place .acts{display:flex;gap:10px;margin-top:16px}.${K}place .acts .v2-pill{flex:1}
.${K}book{display:flex;align-items:center;gap:14px;padding:16px 18px}
.${K}book .tx{flex:1}.${K}book b{font:600 16px var(--sys)}.${K}book span{display:block;font:400 13px var(--sys);color:var(--ink2);margin-top:2px}
.${K}book .n{font:800 30px/1 var(--sysd)}.${K}book .n small{font:500 13px var(--sys);color:var(--ink3)}
.${K}rail{display:flex;gap:12px;overflow-x:auto;padding:0 16px;scrollbar-width:none}
.${K}rail div{flex:none;width:250px;cursor:pointer}
.${K}rail .im{height:160px;border-radius:24px;background:#222 center/cover}
.${K}rail b{display:block;margin:10px 4px 0;font:600 16px var(--sys)}.${K}rail small{display:block;margin:2px 4px 0;font:400 12px var(--sys);color:var(--ink2)}
.${K}locate{position:absolute;left:16px;right:16px;top:124px;z-index:6;padding:18px;border-radius:28px;background:rgba(30,26,40,.8);backdrop-filter:blur(24px);-webkit-backdrop-filter:blur(24px);display:flex;gap:14px;align-items:center}
.${K}locate b{display:block;font:600 16px var(--sys)}.${K}locate span{display:block;font:400 13px var(--sys);color:var(--ink2);margin:2px 0 10px}
`;
  document.head.appendChild(css);

  const STAMPS = [{ c: '门', n: '老西门', x: 40, y: 430, off: true }, { c: '庙', n: '城隍庙', x: 64, y: 300 }, { c: '园', n: '豫园', x: 82, y: 268 }];
  const POS = { m1: [24, 182], a1: [70, 198], a2: [17, 366], a3: [62, 424] };
  const pointsAll = () => hs().mapPoints;

  const peekBody = () => {
    const d = hs();
    const cards = d.nearby.map((n) => `<div class="${K}nc" ${at({ push: 'topic-detail', params: { id: n.id } })} role="button"><div class="im" style="background-image:url(${n.img})"><em>${esc(n.dist)}</em></div><b>${esc(n.name)}</b><small>${n.kind === 2 ? '自由探索' : '城市定向'}</small></div>`).join('')
      + d.feedActivities.slice(0, 2).map((a) => `<div class="${K}nc" ${at({ push: 'activity-detail', params: { id: a.id } })} role="button"><div class="im" style="background-image:url(${a.img})"><em>${esc(a.time)}</em></div><b>${esc(a.name)}</b><small>${esc(a.eyebrow)}</small></div>`).join('');
    return `<div class="${K}hd"><div><b>上海 · 今晚</b><span>附近 4 个据点 · 2 场活动</span></div>${V.fab('search', { push: 'search' }, '搜索', 'sm')}</div>
      <div data-v2tabs><div class="v2-ttabs" style="margin:0 22px 12px"><button class="on" data-v2tab="n">附近</button><button data-v2tab="t">主题</button><button data-v2tab="s">印章</button></div>
      <div data-v2pane="n"><div class="${K}cards">${cards}</div></div>
      <div data-v2pane="t" hidden><div class="${K}cards">${d.reco.map((t) => `<div class="${K}nc" ${at({ push: 'topic-detail', params: { id: t.id } })} role="button"><div class="im" style="background-image:url(${t.img})"><em>${esc(t.tag)}</em></div><b>${esc(t.title)}</b><small>${esc(t.metaLine.split(' · ').slice(1).join(' · '))}</small></div>`).join('')}</div></div>
      <div data-v2pane="s" hidden>${V.card(`<div class="${K}book" ${at({ push: 'stamp-set' })} role="button"><span class="n">5<small> / 12</small></span><div class="tx"><b>冬季 · 老城</b><span>下一枚 · 老西门 1.2 km</span></div>${I('chev', 14)}</div>`)}</div></div>`;
  };
  const fullBody = () => {
    const d = hs();
    return `<div class="v2-sec" style="margin-top:28px"><h3>推荐主题</h3><button ${at({ push: 'topic-list' })}>全部 ${I('chev', 13)}</button></div><div class="${K}rail">${d.reco.map((t) => `<div ${at({ push: 'topic-detail', params: { id: t.id } })} role="button"><span class="im" style="display:block;background-image:url(${t.img})"></span><b>${esc(t.title)}</b><small>${esc(t.metaLine)}</small></div>`).join('')}</div>
      <div class="v2-sec"><h3>季节限定</h3></div>${V.card(V.row({ img: 'assets/gameplay/xm-sh.jpg', title: '圣诞颂歌', sub: `12.20 — 12.26 · ${d.xmasCities.length} 座城`, on: { push: 'xmas-intro' } }) + d.xmasCities.map((c) => V.row({ img: c.img, title: esc(c.name), sub: `${c.trees} 棵树 · ${esc(c.best)}`, on: { push: 'xmas-hunt', params: { city: c.id } } })).join(''), { foot: '改编自狄更斯《圣诞颂歌》（1843）。' })}
      <div class="v2-sec" style="margin-top:4px"><h3>发起</h3></div>${V.card([V.row({ icon: 'pen', title: '发布城市主题', sub: '地点 + 玩法 + 故事', on: { tab: 'publish' } }), V.row({ icon: 'people', title: '创建俱乐部', sub: '带同好走城市', on: { push: 'club-apply' } }), V.row({ icon: 'store', title: '成为商家', sub: '让你的店成为一站', on: { push: 'merchant-intro' } })].join(''))}
      <div style="height:22px"></div>${V.card(V.row({ icon: 'dice', title: '玩法', sub: '城市大富翁 · 城市迷雾 · 城市定向', on: { sheet: 'v2games' } }) + V.row({ icon: 'ticket', title: '票夹', sub: '2 张待使用', on: { push: 'ticket-wallet' } }), { foot: '游戏和票夹不占地图；需要时从这里进。' })}`;
  };
  const placeBody = (id) => {
    const p = pointsAll().find((x) => x.id === id) || pointsAll()[0];
    const on = p.merchant ? { push: 'topic-merchant-info', params: { id: p.id } } : { push: 'activity-detail', params: { id: p.id } };
    return `<div class="${K}hd" style="padding-bottom:8px"><span class="v2-kick">${esc(p.label)}</span>${V.fab('xmark', {}, '关闭', 'sm', 'data-h2c="unpick"')}</div><div class="${K}place"><div class="top"><div class="im" style="background-image:url(${p.img})"></div><div><h2>${esc(p.name)}</h2><p>${esc(p.address)}</p><p>${esc(p.start)} — ${esc(p.end)}</p></div></div><div class="acts">${V.pill('查看详情', on)}${V.fab('walk', { toast: '已开始步行导航' }, '去这里', 'light')}</div></div>`;
  };

  P.page({
    id: 'home2-c', title: '首页 C · 地图优先（exploration only · 仅探索）', area: '评审 · 设计 v2', route: null, nav: false, large: false, tabbar: true,
    states: ['normal', 'expanded', 'place', 'no-location', 'loading'],
    render: ({ state, params }) => {
      const full = state === 'expanded'; const place = state === 'place' ? (params.id || 'a1') : '';
      const pins = state === 'loading' ? '' : pointsAll().map((p) => `<button class="${K}pin${place === p.id ? ' on' : ''}" style="left:${(POS[p.id] || [p.x])[0]}%;top:${POS[p.id] ? POS[p.id][1] + 'px' : p.y + '%'}" data-h2c="pin" data-id="${p.id}" aria-label="${esc(p.name)}"><span class="ph" style="background-image:url(${p.img})"></span><span class="lb">${esc(p.name)}</span></button>`).join('')
        + STAMPS.map((s) => `<button class="${K}pin st${s.off ? ' off' : ''}" style="left:${s.x}%;top:${s.y}px" ${at({ push: 'stamp-set' })} aria-label="印章 ${s.n}${s.off ? '，未收集' : '，已收集'}"><span class="ph">${s.c}</span><span class="lb">${s.n}</span></button>`).join('');
      const me = state === 'no-location' || state === 'loading' ? '' : `<span class="${K}me">${V.mascot('seal', 54, { look: 'r' })}</span>`;
      const locate = state === 'no-location' ? `<div class="${K}locate">${V.mascot('seal', 56, { look: 'u' })}<div style="flex:1"><b>印仔找不到你。</b><span>打开定位，看看身边有哪些据点。</span>${V.pill('打开定位', { state: 'normal' }, 'warm', 'style="height:40px;font-size:15px;padding:0 18px"')}</div></div>` : '';
      let body;
      if (state === 'loading') body = `<div class="${K}hd"><div><div class="sk" style="height:26px;width:150px"></div><div class="sk" style="height:14px;width:110px;margin-top:8px"></div></div></div><div class="${K}cards">${'<div class="sk" style="flex:none;width:156px;height:160px;border-radius:22px"></div>'.repeat(3)}</div>`;
      else if (place) body = placeBody(place);
      else body = peekBody() + fullBody();
      const y = full ? 0 : FULL - PEEK;
      return `<div class="v2 ${K}wrap"><div class="${K}map"></div><div class="${K}tint"></div><div class="${K}pins">${pins}${me}</div>
        <div class="${K}top"><button class="${K}city" ${at({ push: 'city-picker' })} aria-label="切换城市">上海 <small>黄浦区</small>${I('down', 14)}</button><span style="flex:1"></span>${V.fab('bell', { push: 'notifications' }, '通知')}</div>
        ${locate}
        <div class="${K}side" data-h2c="side" style="bottom:${PEEK + 14}px;${full ? 'opacity:0;pointer-events:none' : ''}">${V.fab('layers', { asheet: { title: '地图显示', items: [{ t: '据点和活动' }, { t: '只看印章' }, { t: '卫星图' }] } }, '图层')}${V.fab('loc', { toast: '已回到你的位置' }, '回到我的位置')}</div>
        <div class="${K}sheet${full ? ' full' : ''}" data-h2c="sheet" style="transform:translateY(${y}px)"><div class="${K}grab" data-h2c="grab" role="button" aria-label="${full ? '收起' : '展开'}"><i></i></div><div class="${K}body">${body}</div></div></div>`;
    },
    bind: (root, ctx) => {
      const sheet = root.querySelector('[data-h2c="sheet"]'); const side = root.querySelector('[data-h2c="side"]');
      if (!sheet) return;
      let full = ctx.state === 'expanded';
      const snap = (f) => { full = f; sheet.style.transition = ''; sheet.style.transform = `translateY(${f ? 0 : FULL - PEEK}px)`; sheet.classList.toggle('full', f); side.style.opacity = f ? 0 : 1; side.style.pointerEvents = f ? 'none' : ''; if (!f) sheet.querySelector(`.${K}body`).scrollTop = 0; };
      const grab = root.querySelector('[data-h2c="grab"]');
      let y0 = null; let base = 0; let moved = 0;
      grab.addEventListener('pointerdown', (e) => { y0 = e.clientY; base = full ? 0 : FULL - PEEK; moved = 0; sheet.style.transition = 'none'; grab.setPointerCapture(e.pointerId); });
      grab.addEventListener('pointermove', (e) => { if (y0 == null) return; moved = e.clientY - y0; const t = Math.max(-20, Math.min(FULL - PEEK + 40, base + moved)); sheet.style.transform = `translateY(${t}px)`; });
      grab.addEventListener('pointerup', () => { if (y0 == null) return; y0 = null; if (Math.abs(moved) < 6) snap(!full); else snap(moved < 0); });
      root.addEventListener('click', (e) => {
        const t = e.target.closest('[data-h2c]'); if (!t) return;
        if (t.dataset.h2c === 'pin') { const top = P.nav.stack().slice(-1)[0]; if (top) top.params.id = t.dataset.id; P.nav.setState('place'); return; }
        if (t.dataset.h2c === 'unpick') P.nav.setState('normal');
      });
    },
  });
})(window.Proto);
