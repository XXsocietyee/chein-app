/* Lane roam-journey · 漫游护照 — exact port of the mini-program roam page's passport tab
   (chengyinhub-xcx pages/roam/index.wxml intro-passport + .pp-* in index.wxss + _loadIntroPassport /
   onPassportTileTap / _ppExpand / onPassportPlayTap in index.js, subpackageRoam roam-photo assets).
   Layout: four big italic stat readings → horizontal row of white square tiles with 3D icons (漫游记录 /
   集邮册 / 探索目标) → horizontal row of big photo cards (官方活动 / 官方路线 / 发现附近店铺).
   Tapping a tile first grows it into a large card (the MP "pp-open" layer), then opens the page.
   P.roamPassport(ctx, opts) → html; P.roamPassportBind(root) wires taps. opts: { state } where state is
   'normal' | 'loading' | 'error' | 'guest' | 'mist' (mist = 城市迷雾 on: shows city % + districts + 今天的信). */
(function (P) {
  'use strict';
  const A = (n) => 'assets/roam-journey/passport/' + n;
  const esc = P.esc;
  const r = (rpx) => Math.round(rpx * 0.52 * 10) / 10 + 'px'; // MP rpx at a 402pt screen

  const css = `
.rpp{padding-bottom:${r(168)}}
.rpp-stats{display:flex;padding:${r(20)} ${r(46)} ${r(32)}}
.rpp-stat{flex:1;display:flex;flex-direction:column;align-items:flex-start;gap:${r(4)}}
.rpp-stat b{font-size:${r(64)};font-weight:900;font-style:italic;letter-spacing:-1px;line-height:1;color:var(--ink);font-variant-numeric:tabular-nums}
.rpp-stat span{font-size:${r(21)};color:var(--ink3)}
.rpp-row,.rpp-trips{display:flex;overflow-x:auto;scrollbar-width:none;scroll-snap-type:x mandatory;scroll-padding-left:${r(31)};-webkit-overflow-scrolling:touch}
.rpp-row::-webkit-scrollbar,.rpp-trips::-webkit-scrollbar{display:none}
.rpp-row{padding:0 ${r(31)}}
.rpp-tile{flex:0 0 ${r(308)};margin-right:${r(19)};display:flex;flex-direction:column;cursor:pointer;scroll-snap-align:start;transition:transform .18s var(--spring),opacity .18s;border:0;background:none;padding:0;color:inherit;text-align:left}
.rpp-tile:last-child{margin-right:0}
.rpp-tile:active,.rpp-trip:active{transform:scale(.96);opacity:.85}
.rpp-box{position:relative;width:${r(308)};height:${r(308)};overflow:hidden;border-radius:${r(27)};background:#FFFFFF;display:flex;align-items:center;justify-content:center}
.rpp-box img.ic{width:74%;height:74%;object-fit:contain}
.rpp-box img.ic.goals{width:58%;height:58%;filter:drop-shadow(0 7px 9px rgba(40,36,30,.22))}
.rpp-box img.ph{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
.rpp-box.sk{background:#2C2C2E}
.rpp-tile b{margin-top:${r(15)};font:700 ${r(27)} var(--sys);color:var(--ink);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.rpp-trips{padding:${r(32)} ${r(31)} ${r(14)}}
.rpp-trip{flex:0 0 ${r(615)};height:${r(398)};margin-right:${r(23)};position:relative;overflow:hidden;border-radius:${r(27)};background:#1C1C1E;display:flex;align-items:center;justify-content:center;cursor:pointer;scroll-snap-align:start;transition:transform .18s var(--spring),opacity .18s;border:0;padding:0;color:inherit}
.rpp-trip:last-child{margin-right:0}
.rpp-trip img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
.rpp-trip .shade{position:absolute;inset:0;background:rgba(0,0,0,.32)}
.rpp-trip b{position:relative;max-width:${r(520)};font:700 ${r(42)} var(--sysd);letter-spacing:2px;color:#fff;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.rpp-trip small{position:absolute;left:0;right:0;bottom:${r(26)};text-align:center;font-size:${r(22)};color:rgba(255,255,255,.75)}
.rpp-err{margin:24px 16px;padding:28px 20px;border-radius:22px;border:.5px solid var(--line);text-align:center;display:flex;flex-direction:column;align-items:center;gap:10px}
.rpp-err b{font:700 17px var(--sysd)}
/* 城市迷雾 home (mist on) */
.rpp-mist{margin:${r(23)} ${r(46)} ${r(31)};display:flex;flex-direction:column}
.rpp-mist .pct{display:flex;align-items:baseline;gap:2px;color:#fff}
.rpp-mist .pct b{font-size:${r(115)};font-weight:800;line-height:1;letter-spacing:-2px;font-variant-numeric:tabular-nums}
.rpp-mist .pct i{font-style:normal;font-size:${r(46)};font-weight:800}
.rpp-mist .line{margin-top:${r(12)};font-size:${r(23)};color:rgba(255,255,255,.55)}
.rpp-mist .dist{margin-top:${r(19)};display:flex;align-items:center;gap:${r(19)}}
.rpp-mist .dn{flex:none;width:${r(150)};font:700 ${r(25)} var(--sys);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.rpp-mist .bar{flex:1;height:${r(12)};border-radius:${r(12)};background:rgba(255,255,255,.10);overflow:hidden}
.rpp-mist .fill{height:100%;background:#F5F5F7;transform-origin:left center;animation:rppFill .9s cubic-bezier(.2,.9,.25,1) both}
@keyframes rppFill{from{transform:scaleX(0)}}
.rpp-mist .tier{flex:none;width:${r(80)};text-align:right;font-size:${r(23)};color:rgba(255,255,255,.6)}
.rpp-letter{margin-top:${r(38)};padding:${r(31)} ${r(31)} ${r(12)};border-radius:${r(38)};background:rgba(28,28,30,.86);border:.5px solid rgba(255,255,255,.08)}
.rpp-letter .hd{display:flex;align-items:center;gap:${r(19)};padding-bottom:${r(19)}}
.rpp-letter .cat{flex:none;width:${r(73)};height:${r(73)};border-radius:50%;background:#2C2C2E;display:grid;place-items:center;font-size:20px}
.rpp-letter .t{display:block;font:800 ${r(31)} var(--sys)}
.rpp-letter .s{display:block;font-size:${r(23)};color:rgba(255,255,255,.55)}
.rpp-letter .row{display:flex;align-items:flex-start;gap:${r(19)};padding:${r(23)} 0;border-top:.5px solid rgba(255,255,255,.08);cursor:pointer}
.rpp-letter .tag{flex:none;width:${r(42)};height:${r(42)};border-radius:50%;background:rgba(255,255,255,.10);display:grid;place-items:center;font:800 ${r(21)} var(--sys)}
.rpp-letter .row.done .tag{background:#30D158;color:#000}
.rpp-letter .tx{flex:1;min-width:0;font-size:${r(27)};line-height:1.5}
.rpp-letter .row.done .tx{opacity:.5;text-decoration:line-through}
/* tile → big card (MP pp-open) */
.rpp-open{position:absolute;inset:0;z-index:70;pointer-events:none}
.rpp-open .dim{position:absolute;inset:0;background:rgba(0,0,0,.55);opacity:0;transition:opacity .4s ease}
.rpp-open.on .dim{opacity:1}
.rpp-open .card{position:absolute;overflow:hidden;background:#F8F8F8;color:#0A0A0A;box-shadow:0 12px 40px rgba(0,0,0,.5)}
.rpp-open .ic{position:absolute;left:0;right:0;top:0;bottom:30%;display:flex;align-items:center;justify-content:center;transform:scale(.7);transition:transform .46s cubic-bezier(.2,.9,.25,1)}
.rpp-open .ic img{width:62%;max-height:80%;object-fit:contain}
.rpp-open.on .ic{transform:scale(1)}
.rpp-open .blur{position:absolute;left:0;right:0;bottom:0;height:48%;backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);background:linear-gradient(rgba(0,0,0,0),rgba(0,0,0,.55));-webkit-mask-image:linear-gradient(transparent,#000 45%);mask-image:linear-gradient(transparent,#000 45%)}
.rpp-open .tx{position:absolute;left:20px;right:20px;bottom:22px;display:flex;flex-direction:column;gap:4px;opacity:0;transform:translateY(10px);transition:opacity .3s ease .18s,transform .4s cubic-bezier(.2,.9,.25,1) .18s}
.rpp-open.on .tx{opacity:1;transform:none}
.rpp-open .tx b{font:700 24px var(--sysd);color:#fff}
.rpp-open .tx span{font-size:13px;color:rgba(255,255,255,.78)}
@media (prefers-reduced-motion:reduce){.rpp-open .card,.rpp-open .ic,.rpp-open .tx,.rpp-mist .fill{transition:none!important;animation:none!important}}
`;
  function injectCss() {
    if (document.getElementById('rpp-css')) return;
    const s = document.createElement('style'); s.id = 'rpp-css'; s.textContent = css; document.head.appendChild(s);
  }
  injectCss();

  /* data — same keys / titles / values as _loadIntroPassport (signed-in branch) */
  const PP = {
    summary: { trips: 4, shops: 7, days: 5, distanceM: 12600 },
    stamps: 7,
    tiles: (s, stamps) => [
      { key: 'history', title: '漫游记录', value: s.trips + ' 次已完成旅程', icon: A('history.png') },
      { key: 'stamp', title: '集邮册', value: stamps == null ? '本机邮票暂不可读' : stamps + ' 张本机邮票', icon: A('stamp.png') },
      { key: 'goals', title: '探索目标', value: '给自己定个小目标', icon: A('goals.png') },
    ],
    plays: [
      { key: 'event', title: '官方活动', sub: '限时任务与奖励', cover: A('event.webp') },
      { key: 'routes', title: '官方路线', sub: '6 条路线', cover: A('routes.webp') },
      { key: 'discover', title: '发现附近店铺', sub: '现在能去哪', cover: A('discover.webp') },
    ],
    mist: { pct: 12, line: '上海 · 已拨开 38 / 316 格迷雾', districts: [['黄浦区', .42, '熟客'], ['静安区', .18, '路过'], ['徐汇区', .07, '初见'], ['虹口区', .02, '未至']],
      riddles: [{ tag: '一', text: '找一扇比你年纪还大的门，记下它的门牌。', done: true }, { tag: '二', text: '在河边听见三种不同的船笛声。' }, { tag: '三', text: '数一数一条弄堂里晾着几件红衣服。' }] },
  };
  P.roamPassportData = PP;

  P.roamPassport = function (ctx, opts) {
    const state = (opts && opts.state) || (ctx && ctx.state) || 'normal';
    const guest = state === 'guest' || state === 'signed-out';
    let html = '';
    if (state === 'mist') {
      const m = PP.mist;
      html += `<div class="rpp-mist"><div class="pct"><b>${m.pct}</b><i>%</i></div><span class="line">${esc(m.line)}</span>
        ${m.districts.map(([n, f, t]) => `<div class="dist"><span class="dn">${n}</span><span class="bar"><span class="fill" style="display:block;transform:scaleX(${f})"></span></span><span class="tier">${t}</span></div>`).join('')}
        <div class="rpp-letter"><div class="hd"><span class="cat" aria-hidden="true">🐈</span><div><span class="t">今天的信</span><span class="s">三个谜，解哪个都行</span></div></div>
        ${m.riddles.map((d, i) => `<div class="row${d.done ? ' done' : ''}" data-rpp="riddle" data-i="${i}" role="button"><span class="tag">${d.done ? P.icon('check', 12) : d.tag}</span><span class="tx">${esc(d.text)}</span></div>`).join('')}</div></div>`;
    }
    if (state === 'loading') {
      return `<div class="rpp" aria-busy="true"><div class="rpp-stats" role="status" aria-label="正在读取漫游护照">${['漫游', '探店', '活跃日', '公里'].map((k) => `<div class="rpp-stat"><b>—</b><span>${k}</span></div>`).join('')}</div>
        <div class="rpp-row" aria-hidden="true">${[1, 2, 3, 4, 5].map(() => '<div class="rpp-tile"><div class="rpp-box sk"></div></div>').join('')}</div></div>`;
    }
    if (state === 'error') {
      return `<div class="rpp"><div class="rpp-err">${P.icon('warn', 26)}<b>漫游护照读取失败</b><span class="small muted">网络开小差了，再试一次</span><button class="btn secondary small" data-rpp="retry">重试</button></div></div>`;
    }
    const s = PP.summary;
    const stats = guest ? [] : [['漫游', s.trips], ['探店', s.shops], ['活跃日', s.days], ['公里', (s.distanceM / 1000).toFixed(1)]];
    const tiles = PP.tiles(s, PP.stamps).map((t) => guest ? Object.assign({}, t, { value: '' }) : t);
    html += `<div class="rpp">
      ${stats.length ? `<div class="nrc-passkm"><b>${(s.distanceM / 1000).toFixed(1)}</b><span>走过的路</span></div><div class="rpp-stats">${stats.map(([k, v]) => `<div class="rpp-stat"><b>${v}</b><span>${k}</span></div>`).join('')}</div>` : '<div style="height:10px"></div>'}
      <div class="rpp-row" data-hdrag>${tiles.map((t) => `<button class="rpp-tile" data-rpp="tile" data-key="${t.key}" aria-label="${esc(t.title + ' ' + t.value)}"><span class="rpp-box"><img class="ic ${t.key}" src="${t.icon}" alt=""></span><b>${esc(t.title)}</b></button>`).join('')}</div>
      <div class="rpp-trips" data-hdrag>${PP.plays.map((p) => `<button class="rpp-trip" data-rpp="play" data-key="${p.key}" aria-label="${esc(p.title + ' ' + p.sub)}"><img src="${p.cover}" alt=""><span class="shade"></span><b>${esc(p.title)}</b><small>${esc(p.sub)}</small></button>`).join('')}</div>
    </div>`;
    return html;
  };

  /* ---------- interactions ---------- */
  let busy = false;
  function go(key) {
    if (key === 'history') P.nav.push('roam-history');
    else if (key === 'stamp') P.nav.push('p3-stamp-album');
    else if (key === 'goals') P.nav.push('tools-goals');
    else P.nav.push('roam-passport');
  }
  function expand(tileEl, key, guest) {
    const phone = document.getElementById('phone');
    const reduced = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    const t = PP.tiles(PP.summary, PP.stamps).find((x) => x.key === key);
    if (!phone || reduced || busy || !t) { go(key); return; }
    busy = true;
    const box = tileEl.querySelector('.rpp-box').getBoundingClientRect();
    const pr = phone.getBoundingClientRect();
    const sc = pr.width / phone.offsetWidth || 1;
    const rel = (v) => v / sc;
    const el = document.createElement('div');
    el.className = 'rpp-open';
    el.setAttribute('aria-hidden', 'true');
    el.innerHTML = `<div class="dim"></div><div class="card"><div class="ic"><img src="${t.icon}" alt=""></div><div class="blur"></div><div class="tx"><b>${esc(t.title)}</b><span>${esc(guest ? '登录后查看自己的漫游记录' : t.value)}</span></div></div>`;
    phone.appendChild(el);
    const card = el.querySelector('.card');
    const place = (x, y, w, h, rad, ease) => { card.style.cssText = `left:${x}px;top:${y}px;width:${w}px;height:${h}px;border-radius:${rad}px;${ease ? 'transition:left .46s cubic-bezier(.2,.9,.25,1),top .46s cubic-bezier(.2,.9,.25,1),width .46s cubic-bezier(.2,.9,.25,1),height .46s cubic-bezier(.2,.9,.25,1),border-radius .46s ease;' : 'transition:none;'}`; };
    place(rel(box.left - pr.left), rel(box.top - pr.top), rel(box.width), rel(box.height), 14, false);
    const W = phone.offsetWidth - 32; const top = 108; const H = Math.min(phone.offsetHeight - top - 40, W * 1.25);
    requestAnimationFrame(() => requestAnimationFrame(() => { el.classList.add('on'); place(16, top, W, H, 28, true); }));
    setTimeout(() => {
      if (guest) P.nav.push('login'); else go(key);
      setTimeout(() => { el.remove(); busy = false; }, 380);
    }, 560);
  }
  function play(key) {
    if (key === 'event') P.nav.push('official-detail');
    else if (key === 'routes') P.nav.push('official-routes');
    else P.nav.push('roam-nearby');
  }
  /* drag-to-scroll for the two horizontal rows (desktop review in a browser: a mouse can't swipe) */
  function hdrag(row) {
    let down = false, sx = 0, sl = 0, moved = false;
    row.addEventListener('pointerdown', (e) => { if (e.pointerType !== 'mouse') return; down = true; moved = false; sx = e.clientX; sl = row.scrollLeft; row.style.scrollSnapType = 'none'; });
    window.addEventListener('pointermove', (e) => { if (!down) return; const d = e.clientX - sx; if (Math.abs(d) > 4) moved = true; row.scrollLeft = sl - d; });
    window.addEventListener('pointerup', () => { if (!down) return; down = false; row.style.scrollSnapType = ''; });
    row.addEventListener('click', (e) => { if (moved) { e.stopPropagation(); e.preventDefault(); moved = false; } }, true);
    row.addEventListener('wheel', (e) => { if (Math.abs(e.deltaY) > Math.abs(e.deltaX) && row.scrollWidth > row.clientWidth) { const max = row.scrollWidth - row.clientWidth; const nx = Math.max(0, Math.min(max, row.scrollLeft + e.deltaY)); if (nx !== row.scrollLeft) { e.preventDefault(); row.scrollLeft = nx; } } }, { passive: false });
  }
  P.roamPassportBind = function (root, opts) {
    const guest = !!(opts && (opts.state === 'guest' || opts.state === 'signed-out'));
    root.querySelectorAll('.rpp-row[data-hdrag],.rpp-trips[data-hdrag]').forEach((row) => { if (!row.dataset.hb) { row.dataset.hb = '1'; hdrag(row); } });
    if (root.dataset.rppBound) return;
    root.dataset.rppBound = '1';
    root.addEventListener('click', (e) => {
      const t = e.target.closest('[data-rpp]'); if (!t || !root.contains(t)) return;
      e.preventDefault(); e.stopPropagation();
      const k = t.dataset.rpp;
      if (k === 'tile') expand(t, t.dataset.key, guest);
      else if (k === 'play') play(t.dataset.key);
      else if (k === 'retry') { t.classList.add('busy'); setTimeout(() => P.nav.setState('normal'), 700); }
      else if (k === 'riddle') { const i = +t.dataset.i; const d = PP.mist.riddles[i]; if (d.done) { P.toast('这道谜已经解开了'); return; } P.nav.push('roam-start'); }
    });
  };

  /* roam-passport page (route null in the MP: the passport is the roam root's 2nd tab) — same content */
  // roam.js registers roam-passport after this file loads (alphabetical), so patch it just before boot.
  const patch = () => {
  const def = P.pages['roam-passport'];
  if (def) {
    def.states = ['normal', 'mist', 'loading', 'error', 'signed-out'];
    def.refs = { normal: 'B01-roam-intro' };
    def.render = (ctx) => {
      const st = ctx.state === 'signed-out' ? 'guest' : ctx.state;
      return `<div class="lt">漫游护照</div>${P.roamPassport(ctx, { state: st })}`;
    };
    def.bind = (root, ctx) => P.roamPassportBind(root, { state: ctx.state === 'signed-out' ? 'guest' : ctx.state });
  }
  };
  const start = P.start;
  P.start = function () { try { patch(); } catch (e) { console.error(e); } return start.apply(this, arguments); };
  Object.assign(P.stateNames, { mist: P.stateNames.mist || '城市迷雾开启', guest: P.stateNames.guest || '游客' });
})(window.Proto);
