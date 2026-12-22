/* ui-1 · place-card (phone A3 on design/ui1-1222, ui1-roam/index.html) — 地点卡, the sheet that replaces the roam-map page.
   One place in: name, coordinate, address, optional phone, opening text, photo, meeting time. Rows and buttons without a
   value are left out. Layout, sizes, colours and copy are copied from the approved phone:
   grabber · close left, name + sub in the middle, share right · 路线 (white) / 电话 / 收藏 · 步行 | 距离 | 开放 ·
   flat dark map with the dotted walking line, you and the place pin · 地址 / 集合 rows.
   路线 opens a system menu (Apple 地图, 高德地图 only when installed). No location permission, offline or a failed walking
   route → pin only (no line, no 步行 / 距离), never a permission pop-up.
   Open it with push('place-card', {name, sub, addr, meet, phone, open, photo, lat, lng, fav}); it presents as a sheet.
   Map © OpenStreetMap contributors (crop of the design's own bwmap.jpg). Scoped classes: .plc-*. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const ID = 'place-card';
  const STATES = ['normal', 'loading', 'no-location', 'offline', 'error', 'no-amap', 'minimal', 'favourited', 'signed-out'];

  Object.assign(P.stateNames, { 'no-location': '没有定位权限', 'no-amap': '未装高德地图', minimal: '只有名字和地址', favourited: '已收藏' });
  if (window.__EN) Object.assign(window.__EN, {
    地点卡: 'Place card', 永嘉路红砖街角: 'Red-brick corner, Yongjia Rd', '集合点 · 上海徐汇': 'Meeting point · Xuhui, Shanghai',
    路线: 'Route', 电话: 'Call', 收藏: 'Save', 已收藏: 'Saved', 步行: 'Walk', 距离: 'Distance', 开放: 'Open', 全天: 'All day',
    '4 分钟': '4 min', '290 米': '290 m', 地址: 'Address', 集合: 'Meet', 永嘉路与陕西南路路口: 'Yongjia Rd at S. Shaanxi Rd',
    '12 月 27 日 14:00': 'Dec 27, 14:00', 分享: 'Share', 关闭: 'Close', 'Apple 地图': 'Apple Maps', 高德地图: 'Amap',
    '正在打开 Apple 地图 · 步行': 'Opening Apple Maps · walking', '正在打开高德地图 · 步行': 'Opening Amap · walking',
    '正在呼叫 021-6433 0000': 'Calling 021-6433 0000', '呼叫 021-6433 0000': 'Call 021-6433 0000', 取消: 'Cancel',
    已取消收藏: 'Removed from saved', 登录后可收藏: 'Sign in to save places', 关闭地点卡: 'Close place card',
    '你和地点的位置': 'Your position and the place', '地点的位置': 'Where the place is', 计算中: 'Working it out',
  });

  /* design sample (A3). Values here are prototype sample content only. */
  const SAMPLE = {
    name: '永嘉路红砖街角', sub: '集合点 · 上海徐汇', addr: '永嘉路与陕西南路路口', meet: '12 月 27 日 14:00',
    phone: '021-6433 0000', open: '全天', photo: 'assets/place-card/photo.jpg', fav: true, walk: '4 分钟', dist: '290 米',
  };
  /* walking line in the map crop's coordinates (design A3 path, original 1752×1678 space; crop 760,100 700×540) */
  const ROUTE = [[845, 494.8], [936.2, 466.2], [955.6, 459.9], [972.3, 454.5], [1170.5, 379.3], [1191, 371.6], [1229, 357.7], [1252.5, 349.8], [1329.7, 323.9], [1347.8, 316.3]];
  const ME = ROUTE[0];
  const PIN = ROUTE[ROUTE.length - 1];

  const SVG = {
    share: '<path d="M12 15V4M8 7.5L12 3.5l4 4M6 11.5v8h12v-8"/>',
    close: '<path d="M6 6l12 12M18 6L6 18"/>',
    route: '<path d="M5 20v-7a4 4 0 014-4h9M14.5 5.5L18 9l-3.5 3.5"/>',
    phone: '<path d="M6 3.5h3l1.5 4.5-2 1.5a12 12 0 006 6l1.5-2 4.5 1.5v3a2 2 0 01-2 2A15.5 15.5 0 014 5.5a2 2 0 012-2z"/>',
    heart: '<path d="M12 19.5S4 15 4 9.3A4.3 4.3 0 0112 7a4.3 4.3 0 018 2.3C20 15 12 19.5 12 19.5z"/>',
  };
  const ic = (k, s, w) => `<svg class="plc-i" viewBox="0 0 24 24" aria-hidden="true" style="width:${s || 20}px;height:${s || 20}px${w ? ';stroke-width:' + w : ''}">${SVG[k]}</svg>`;

  if (!document.getElementById('plc-style')) {
    const st = document.createElement('style');
    st.id = 'plc-style';
    st.textContent = `
.sheet:has(> .plc){left:0;right:0;bottom:0;background:#161618;backdrop-filter:none;-webkit-backdrop-filter:none;border:0;border-radius:30px 30px 0 0;padding:8px 0 34px;box-shadow:none}
.sheet:has(> .plc) > .grab::before{display:none}
.sheet:has(> .plc) > .grab::after{background:#48484a}
.plc{color:#fff;font-family:var(--sys)}
.plc *{box-sizing:border-box}
.plc-i{stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
.plc-h{display:flex;align-items:flex-start;justify-content:space-between;gap:8px;padding:8px 14px 0}
.plc-x{width:44px;height:44px;margin:-5px;border:0;background:none;display:grid;place-items:center;cursor:pointer;color:#fff;flex:0 0 auto;padding:0}
.plc-x span{width:34px;height:34px;border-radius:50%;background:#2c2c2e;display:grid;place-items:center;transition:transform .22s var(--spring)}
.plc-x:active span{transform:scale(.92)}
.plc-t{text-align:center;padding-top:4px;min-width:0;flex:1}
.plc-t b{font-size:20px;font-weight:700;display:block;letter-spacing:-.01em;line-height:1.25}
.plc-t small{color:#98989d;font-size:12.5px;display:block;line-height:1.4}
.plc-bs{display:flex;gap:8px;padding:16px 16px 0}
.plc-bs button{flex:1;min-height:54px;border-radius:14px;background:#2c2c2e;color:#fff;border:0;display:flex;flex-direction:column;align-items:center;justify-content:center;font:600 12px/1.25 var(--sys);gap:2px;cursor:pointer;padding:6px 4px;transition:transform .22s var(--spring)}
.plc-bs button:active{transform:scale(.96)}
.plc-bs button.on{background:#fff;color:#000}
.plc-bs button.saved svg path{fill:currentColor}
.plc-fs{display:flex;padding:14px 8px 0}
.plc-fs div{flex:1;text-align:center;border-left:1px solid #2c2c2e;min-width:0;padding:0 4px}
.plc-fs div:first-child{border:0}
.plc-fs small{display:block;font-size:11px;color:#98989d;line-height:1.4}
.plc-fs b{font-size:15.5px;font-weight:600;display:block;line-height:1.35;font-variant-numeric:tabular-nums}
.plc-fs b.sk{width:44px;height:14px;margin:3px auto 2px;border-radius:7px;background:#2c2c2e;animation:plcsk 1.2s ease-in-out infinite}
@keyframes plcsk{50%{opacity:.45}}
.plc-m{position:relative;margin:14px 16px 0;height:244px;border-radius:18px;overflow:hidden;background:#0c0c0c center/cover no-repeat}
.plc-m svg{position:absolute;inset:0;width:100%;height:100%}
.plc-m .osm{position:absolute;right:10px;bottom:6px;font-size:8.5px;color:#7c7c80}
.plc-m .ln{stroke-dasharray:1 18;animation:plcdraw .6s ease-out both}
@keyframes plcdraw{from{opacity:0}}
.plc-rw{margin:12px 16px 0;background:#232326;border-radius:14px;font-size:14px}
.plc-rw div{display:flex;gap:10px;padding:11px 14px;border-top:1px solid #323236;align-items:center;line-height:1.35}
.plc-rw div:first-child{border:0}
.plc-rw em{font-style:normal;color:#98989d;flex:0 0 auto;font-size:13px}
.plc-rw span{margin-left:auto;text-align:right;min-width:0}
.reduce-motion .plc-m .ln,.reduce-motion .plc-fs b.sk{animation:none}
@media (prefers-reduced-motion:reduce){.plc-m .ln,.plc-fs b.sk{animation:none}}
`;
    document.head.appendChild(st);
  }

  /* map: crop viewBox matches the background crop, slice = background-size:cover */
  const map = (o) => {
    const pts = ROUTE.map((p) => p.join(' ')).join(' L');
    const line = o.line ? `<path class="ln" d="M${pts}" fill="none" stroke="#fff" stroke-width="9" stroke-linecap="round" stroke-linejoin="round"/>` : '';
    const me = o.me ? `<g transform="translate(${ME[0]} ${ME[1]})"><circle r="40" fill="rgba(255,255,255,.12)"/><circle r="16.7" fill="#fff"/><circle r="13.4" fill="#000"/><circle r="7.5" fill="#fff"/></g>` : '';
    const [px, py] = PIN; const r = 37.8; const top = py - 98; // 44 px pin, scale 1.75 × .52 → about 40 pt on screen
    const pin = `<defs><clipPath id="plc-clip"><circle cx="${px}" cy="${top + r}" r="${r - 5.6}"/></clipPath></defs>
      <path d="M${px - 11.3} ${py - 17} L${px} ${py} L${px + 11.3} ${py - 17}Z" fill="#fff"/>
      <circle cx="${px}" cy="${top + r}" r="${r}" fill="#fff"/>
      ${o.photo ? `<image href="${esc(o.photo)}" x="${px - r}" y="${top}" width="${2 * r}" height="${2 * r}" preserveAspectRatio="xMidYMid slice" clip-path="url(#plc-clip)"/>` : `<circle cx="${px}" cy="${top + r}" r="${r - 5.6}" fill="#3a3a3c"/>`}`;
    return `<div class="plc-m" style="background-image:url(assets/place-card/map.jpg)" role="img" aria-label="${o.me ? '你和地点的位置' : '地点的位置'}"><svg viewBox="760 100 700 540" preserveAspectRatio="xMidYMid slice" aria-hidden="true">${line}${me}${pin}</svg><span class="osm">© OpenStreetMap</span></div>`;
  };

  const placeOf = (ctx) => {
    const p = Object.assign({}, SAMPLE, ctx.params || {});
    if (ctx.state === 'minimal') { p.phone = ''; p.open = ''; p.meet = ''; p.fav = false; p.sub = ''; }
    return p;
  };

  const render = (ctx) => {
    const st = ctx.state; const p = placeOf(ctx);
    const pinOnly = st === 'no-location' || st === 'offline' || st === 'error' || st === 'minimal';
    const loading = st === 'loading';
    const routeMenu = { title: p.name, items: [{ t: 'Apple 地图', toast: '正在打开 Apple 地图 · 步行' }].concat(st === 'no-amap' ? [] : [{ t: '高德地图', toast: '正在打开高德地图 · 步行' }]) };
    const btns = [`<button type="button" class="on" data-asheet='${esc(JSON.stringify(routeMenu))}'>${ic('route')}路线</button>`];
    if (p.phone) btns.push(`<button type="button" data-asheet='${esc(JSON.stringify({ title: p.name, items: [{ t: '呼叫 ' + p.phone, toast: '正在呼叫 ' + p.phone }] }))}'>${ic('phone')}电话</button>`);
    if (p.fav) {
      const saved = st === 'favourited';
      btns.push(st === 'signed-out'
        ? `<button type="button" data-push="login" aria-label="收藏，需要登录">${ic('heart')}收藏</button>`
        : `<button type="button" class="${saved ? 'saved' : ''}" data-plc="fav" aria-pressed="${saved}">${ic('heart')}<span>${saved ? '已收藏' : '收藏'}</span></button>`);
    }
    const facts = [];
    if (!pinOnly) {
      facts.push(['步行', loading ? '' : p.walk]);
      facts.push(['距离', loading ? '' : p.dist]);
    }
    if (p.open) facts.push(['开放', p.open]);
    const rows = [['地址', p.addr], ['集合', p.meet]].filter((r) => r[1]);
    return `<div class="plc">
      <div class="plc-h">
        <button type="button" class="plc-x" data-close aria-label="关闭地点卡"><span>${ic('close', 16, 2.2)}</span></button>
        <div class="plc-t"><b>${esc(p.name)}</b>${p.sub ? `<small>${esc(p.sub)}</small>` : ''}</div>
        <button type="button" class="plc-x" data-sheet="share" aria-label="分享"><span>${ic('share', 17)}</span></button>
      </div>
      <div class="plc-bs">${btns.join('')}</div>
      ${facts.length ? `<div class="plc-fs">${facts.map(([k, v]) => `<div${v ? '' : ' aria-label="' + k + ' 计算中"'}><small>${k}</small>${v ? `<b>${esc(v)}</b>` : '<b class="sk"></b>'}</div>`).join('')}</div>` : ''}
      ${map({ line: !pinOnly && !loading, me: !pinOnly, photo: p.photo })}
      ${rows.length ? `<div class="plc-rw">${rows.map(([k, v]) => `<div><em>${k}</em><span>${esc(v)}</span></div>`).join('')}</div>` : ''}
    </div>`;
  };

  P.page({
    id: ID, title: '地点卡', area: '漫游', route: null, states: STATES, tabbar: false,
    present: 'sheet', sheetOpts: { fit: true, title: '' },
    render,
    bind: (root, ctx) => {
      const b = root.querySelector('[data-plc="fav"]'); if (!b) return;
      b.addEventListener('click', () => {
        const on = !b.classList.contains('saved');
        b.classList.toggle('saved', on); b.setAttribute('aria-pressed', String(on));
        b.querySelector('span').textContent = P.t(on ? '已收藏' : '收藏');
        if (P.haptic) P.haptic(on ? 'success' : 'light');
        P.toast(P.t(on ? '已收藏' : '已取消收藏'));
      });
    },
  });
  if (!P.parents[ID]) P.parents[ID] = 'topic-detail'; // presented over the page that showed the place (was roam-map's parent)
})(window.Proto);
