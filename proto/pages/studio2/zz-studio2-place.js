/* studio2-place · 选地点 (ui2-1222 spec, section #plc, phones 1 + 2). Replaces the earlier studio2-place in screens.js.
   The map is the page: the pin stays in the centre and the author drags the map under it. The circle is the area the
   player must walk into; the slider in the card sets it (20–200 米). Search flies the map to a result.
   States: normal · moving · searching · empty (no results) · offline · loading · error. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const ID = 'studio2-place';

  /* ---------- the story the place belongs to (same chapters as the editor spec: 雨夜的来信) ---------- */
  const CHAPTERS = [
    { no: 1, title: '外滩源', place: { x: 448, y: 300, name: '外滩源 33 号', addr: '中山东一路 33 号', r: 50 } },
    { no: 2, title: '钟楼下', place: { x: 466, y: 650, name: '海关大楼', addr: '中山东一路 13 号', r: 50 } },
    { no: 3, title: '靠窗的位子', place: { x: 408, y: 352, name: '圆明园路', addr: '近北京东路', r: 30 } },
    { no: 4, title: '外白渡桥', place: null },
  ];
  /* places the reverse lookup knows (map px), from the spec's POI table */
  const POI = [
    [448, 300, '外滩源 33 号', '中山东一路 33 号'], [492, 206, '外白渡桥', '中山东一路、北苏州路口'], [462, 492, '和平饭店', '南京东路 20 号'],
    [462, 650, '海关大楼', '中山东一路 13 号'], [408, 360, '圆明园路步行街', '近北京东路'], [300, 160, '上海邮政总局大楼', '北苏州路 250 号'],
    [325, 505, '南京东路、四川中路口', '南京东路'], [225, 712, '福州路、江西中路口', '福州路'], [120, 505, '南京东路、河南中路口', '南京东路'],
  ];
  /* what search can find: name, address, map point, distance, one pinyin syllable per character ('' for a space) */
  const FIND = [
    ['和平饭店', '南京东路 20 号', 462, 492, '560 米', 'he ping fan dian'],
    ['和平影都', '西藏中路 290 号', -14, 560, '1.9 公里', 'he ping ying du'],
    ['和平公园', '天宝路 891 号', 40, 130, '3.7 公里', 'he ping gong yuan'],
    ['外滩源 33 号', '中山东一路 33 号', 448, 300, '420 米', 'wai tan yuan _ 3 3 _ hao'],
    ['外白渡桥', '中山东一路、北苏州路口', 492, 206, '610 米', 'wai bai du qiao'],
    ['海关大楼', '中山东一路 13 号', 462, 650, '380 米', 'hai guan da lou'],
    ['圆明园路步行街', '近北京东路', 408, 360, '450 米', 'yuan ming yuan lu bu xing jie'],
    ['上海邮政总局大楼', '北苏州路 250 号', 300, 160, '820 米', 'shang hai you zheng zong ju da lou'],
    ['外滩美术馆', '虎丘路 20 号', 430, 330, '400 米', 'wai tan mei shu guan'],
    ['福州路', '黄浦区', 225, 712, '300 米', 'fu zhou lu'],
  ];
  const NEAR = 70; // px: a place further than this from the pin is 未命名地点
  const CX = 201; // pin column (402 / 2)
  const BOUNDS = { x0: -20, x1: 640, y0: 120, y1: 900 };

  /* ---------- live page state (kept across state re-renders) ---------- */
  const S = { ch: 0, x: 448, y: 300, r: 50, name: '', addr: '', named: true, q: '', seedQ: null, fly: null, saved: {} };

  /* ---------- map: the real street grid around the Bund, grey on grey (ported from the spec) ---------- */
  function bund() {
    const c = { land: '#eceded', bl: '#e1e3e3', st: '#ffffff', st2: '#ffffff', wa: '#cfd4d8', pk: '#dcdfde', tx: '#6e7376', hl: '#f3f4f4' };
    let s = 7; const R = () => (s = (s * 16807) % 2147483647) / 2147483647; let b = '';
    const X = [-60, 30, 120, 225, 325, 408, 478], Y = [250, 318, 372, 438, 505, 572, 640, 712, 790, 880, 1000, 1080];
    for (let i = 0; i < X.length - 1; i++) for (let j = 0; j < Y.length - 1; j++) {
      const x = X[i] + 9, y = Y[j] + 8, w = X[i + 1] - X[i] - 18, h = Y[j + 1] - Y[j] - 16; const n = 1 + Math.floor(R() * 3); let u = x;
      for (let k = 0; k < n; k++) { const ww = w / n - 3; const hh = h * (0.62 + R() * 0.38); b += `<rect x="${u.toFixed(0)}" y="${(y + (R() > 0.5 ? 0 : h - hh)).toFixed(0)}" width="${ww.toFixed(0)}" height="${hh.toFixed(0)}" rx="3"/>`; u += w / n; }
    }
    for (let i = 0; i < 9; i++) for (let j = 0; j < 4; j++) b += `<rect x="${-50 + i * 62}" y="${-20 + j * 48}" width="${(40 + R() * 14) | 0}" height="${(30 + R() * 9) | 0}" rx="3"/>`;
    const V = (x, w, y1, y2) => `<path d="M${x} ${y1 === undefined ? 240 : y1}V${y2 === undefined ? 1080 : y2}" stroke-width="${w}"/>`;
    const H = (y, w, x2) => `<path d="M-80 ${y}H${x2 === undefined ? 484 : x2}" stroke-width="${w}"/>`;
    const T = (t, x, y, r, z) => `<text x="${x}" y="${y}" font-size="${z || 11}" ${r ? `transform="rotate(${r} ${x} ${y})"` : ''}>${t}</text>`;
    const U = (t, x, y, z) => Array.from(t).map((ch, i) => T(ch, x, y + i * ((z || 11) + 2.5), 0, z || 11)).join('');
    const HH = (t, y, z) => T(t, 366, y + 4, 0, z) + T(t, 172, y + 4, 0, z);
    return `<svg viewBox="0 0 800 1000" xmlns="http://www.w3.org/2000/svg" style="background:${c.land}" aria-hidden="true"><g fill="${c.bl}">${b}</g>
<path d="M506 -40C540 60 556 140 536 214C520 262 512 300 516 360C520 470 522 640 508 780C500 880 470 980 460 1060H820V-40Z" fill="${c.wa}"/><path d="M-80 176C80 186 220 190 330 200C410 206 470 212 540 208V244C470 246 400 242 330 236C210 228 80 224 -80 214Z" fill="${c.wa}"/>
<path d="M496 262C506 262 512 300 514 344L494 346C490 320 488 280 496 262Z" fill="${c.pk}"/>
<g stroke="${c.st}" fill="none" stroke-linecap="round">${V(120, 13)}${V(225, 8)}${V(325, 8)}${V(408, 6, 250, 440)}${V(30, 7)}${H(318, 6, 470)}${H(372, 8)}${H(438, 6)}${H(505, 13)}${H(572, 7)}${H(640, 7)}${H(712, 8)}${H(790, 7)}${H(880, 20, 478)}
<path d="M-80 248C80 254 300 262 486 262" stroke-width="7"/><path d="M-80 160C100 168 300 178 494 192" stroke-width="7"/><path d="M325 -20V178M225 -20V172M120 -20V168" stroke-width="7"/>
<path d="M488 120L490 262C484 330 482 420 486 520C490 640 488 760 478 880L456 1040" stroke="${c.st2}" stroke-width="18"/></g>
<g fill="${c.tx}" font-family="-apple-system,PingFang SC,sans-serif" font-weight="500" text-anchor="middle" stroke="${c.hl}" stroke-width="3.500" paint-order="stroke">
${HH('北京东路', 372)}${HH('南京东路', 505, 12)}${HH('九江路', 572)}${HH('汉口路', 640)}${HH('福州路', 712)}${HH('广东路', 790)}${HH('延安东路', 880, 12)}${U('河南中路', 120, 410)}${U('四川中路', 325, 400)}${U('四川中路', 325, 745)}${U('江西中路', 225, 400)}${U('圆明园路', 408, 392, 10)}${U('中山东一路', 485, 392)}${U('中山东一路', 487, 720)}${T('北苏州路', 400, 190)}${T('苏州河', 395, 226, 2, 12)}${T('苏州河', 170, 212, 3, 12)}${U('黄浦江', 650, 420, 15)}${T('外白渡桥', 541, 196, 0, 10)}</g></svg>`;
  }

  /* ---------- icons (the spec's own strokes) ---------- */
  const ICON = {
    x: '<path d="M6 6l12 12M18 6L6 18"/>',
    sea: '<circle cx="11" cy="11" r="6.5"/><path d="M16 16l4 4"/>',
    loc: '<path d="M20 4L4 11l7 2 2 7z"/>',
    pin: '<path d="M12 21s-6.5-5.7-6.5-11a6.5 6.5 0 0113 0c0 5.3-6.5 11-6.5 11z"/><circle cx="12" cy="10" r="2.3"/>',
    wifi: '<path d="M3 3l18 18M8.5 16.5a5 5 0 017 0M5 12.5a10 10 0 015-2.6M14 9.9a10 10 0 015 2.6M12 20h.01"/>',
  };
  const ic = (n, sz) => `<svg class="i" viewBox="0 0 24 24" style="width:${sz || 20}px;height:${sz || 20}px" aria-hidden="true">${ICON[n]}</svg>`;

  /* ---------- search with pinyin, highlighting the matched characters ---------- */
  function matchRange(name, syl, q) {
    if (!q) return null;
    const i = name.indexOf(q);
    if (i >= 0) return [i, i + q.length];
    const lq = q.toLowerCase().replace(/\s+/g, '');
    if (!/^[a-z0-9]+$/.test(lq)) return null;
    const chars = Array.from(name);
    for (let st = 0; st < chars.length; st++) {
      if (!syl[st] || syl[st] === '_') continue;
      let rest = lq, j = st;
      while (rest && j < chars.length) {
        const s = syl[j];
        if (s === '_') { j++; continue; }
        if (rest.indexOf(s) === 0) { rest = rest.slice(s.length); j++; } else if (s.indexOf(rest) === 0) { rest = ''; j++; } else if (rest[0] === s[0]) { rest = rest.slice(1); j++; } else break;
      }
      if (!rest) return [st, j];
    }
    return null;
  }
  function search(q) {
    q = (q || '').trim();
    if (!q) return FIND.slice(3, 8).map((f) => ({ f, m: null }));
    return FIND.map((f) => ({ f, m: matchRange(f[0], f[5].split(' '), q) })).filter((h) => h.m).slice(0, 5);
  }
  function hl(name, m) {
    const ch = Array.from(name);
    if (!m) return esc(name);
    return esc(ch.slice(0, m[0]).join('')) + '<u>' + esc(ch.slice(m[0], m[1]).join('')) + '</u>' + esc(ch.slice(m[1]).join(''));
  }

  /* ---------- helpers ---------- */
  const phone = () => document.getElementById('phone');
  const reduce = () => { const ph = phone(); return !!((ph && ph.classList.contains('reduce-motion')) || (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches)); };
  const clampX = (x) => Math.max(BOUNDS.x0, Math.min(BOUNDS.x1, x));
  const clampY = (y) => Math.max(BOUNDS.y0, Math.min(BOUNDS.y1, y));
  function nearest(x, y) {
    const b = POI.reduce((a, p) => { const d = Math.hypot(p[0] - x, p[1] - y); return d < a[0] ? [d, p] : a; }, [1e9, null]);
    return b[0] > NEAR ? null : b[1];
  }
  function chapterFrom(params) {
    const p = params || {};
    let no = Number(p.ch || p.chapter || 0);
    if (!no && p.chapterID) no = Number(String(p.chapterID).replace(/\D/g, '')) || 1;
    return CHAPTERS[(no || 1) - 1] || CHAPTERS[0];
  }
  /* load the chapter's place into the live state when the page is opened for a (new) chapter */
  function load(ch) {
    if (S.ch === ch.no) return;
    S.ch = ch.no; S.q = '';
    const pl = S.saved[ch.no] || ch.place;
    if (pl) { S.x = pl.x; S.y = pl.y; S.r = pl.r || 50; S.name = pl.name; S.addr = pl.addr; S.named = true; } else { S.x = 380; S.y = 230; S.r = 50; S.name = ''; S.addr = '拖到建筑入口，或自己取个名字'; S.named = false; }
  }

  /* ---------- styles (scoped under .studio2-place) ---------- */
  if (!document.getElementById('studio2-place-css')) {
    const st = document.createElement('style'); st.id = 'studio2-place-css';
    st.textContent = `
.studio2-place{position:absolute;inset:0;background:#e9ebeb;color:#111;font-family:-apple-system,BlinkMacSystemFont,"PingFang SC","Helvetica Neue",sans-serif;-webkit-font-smoothing:antialiased;overflow:hidden}
.studio2-place svg.i{stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
.studio2-place button{font:inherit;-webkit-tap-highlight-color:transparent;transition:transform .16s cubic-bezier(.2,.8,.2,1)}
.studio2-place button:active{transform:scale(.96)}
.studio2-place button:focus-visible,.studio2-place .es:focus-visible,.studio2-place .map:focus-visible,.studio2-place input:focus-visible{outline:2px solid #000;outline-offset:2px}
.studio2-place .map{position:absolute;inset:0;overflow:hidden;cursor:grab;touch-action:none}
.studio2-place .map .w{position:absolute;left:0;top:0;width:800px;height:1000px;will-change:transform}
.studio2-place .map svg{position:absolute;left:0;top:0;width:800px;height:1000px}
.studio2-place .mk{position:absolute;width:28px;height:28px;margin:-14px;border-radius:50%;background:#fff;color:#111;font-size:13px;font-weight:700;display:flex;align-items:center;justify-content:center;box-shadow:0 0 0 1.5px #111,0 4px 12px rgba(0,0,0,.18);border:0;padding:0;cursor:pointer}
.studio2-place .rb{width:38px;height:38px;border-radius:50%;background:#fff;color:#111;display:flex;align-items:center;justify-content:center;box-shadow:0 1px 2px rgba(0,0,0,.05),0 6px 18px rgba(0,0,0,.07);border:0;padding:0;cursor:pointer;flex:0 0 auto}
.studio2-place .bar{position:absolute;left:14px;right:14px;top:58px;z-index:8;display:flex;gap:8px}
.studio2-place .bar .rb{width:44px;height:44px;background:rgba(255,255,255,.92)}
.studio2-place .sea{flex:1;min-width:0;height:44px;border-radius:22px;background:rgba(255,255,255,.92);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);box-shadow:0 1px 2px rgba(0,0,0,.05),0 8px 24px rgba(0,0,0,.1);display:flex;align-items:center;gap:8px;padding:0 14px;color:#8a8a8a;font-size:15.5px;border:0;cursor:text;text-align:left}
.studio2-place .sea input{flex:1;min-width:0;border:0;background:none;font:inherit;color:#111;outline:none;padding:0;caret-color:#000}
.studio2-place .sea input::placeholder{color:#8a8a8a}
.studio2-place .sea input:focus-visible{outline:none}
.studio2-place .net{position:absolute;left:50%;top:112px;transform:translateX(-50%);z-index:8;display:flex;align-items:center;gap:6px;height:30px;padding:0 12px;border-radius:15px;background:#111;color:#fff;font-size:12.5px;font-weight:600;white-space:nowrap}
.studio2-place .lo{position:absolute;right:14px;z-index:8}
.studio2-place .ctr{position:absolute;left:${CX}px;top:330px;z-index:5;pointer-events:none}
.studio2-place .ring{position:absolute;left:0;top:0;border-radius:50%;background:rgba(0,0,0,.09);box-shadow:inset 0 0 0 1.5px rgba(0,0,0,.6);transform:translate(-50%,-50%);width:104px;height:104px;transition:opacity .2s}
.studio2-place .pn{position:absolute;left:0;top:0;transform:translate(-50%,-100%);transition:transform .34s cubic-bezier(.2,.9,.25,1.25);transform-origin:50% 100%}
.studio2-place .pn b{display:flex;width:46px;height:46px;border-radius:50%;background:#000;color:#fff;align-items:center;justify-content:center;font-size:19px;font-weight:700;box-shadow:0 0 0 3px #fff,0 10px 22px rgba(0,0,0,.3)}
.studio2-place .pn i{display:block;width:3px;height:13px;background:#000;margin:3px auto 0;border-radius:2px}
.studio2-place .dt{position:absolute;left:0;top:0;width:9px;height:9px;margin:-4.5px;border-radius:50%;background:#000;box-shadow:0 0 0 2.5px #fff}
.studio2-place.mv .pn{transform:translate(-50%,-136%)}
.studio2-place.mv .ring{opacity:.35}
.studio2-place.mv .map{cursor:grabbing}
.studio2-place .shc{position:absolute;left:8px;right:8px;bottom:8px;border-radius:32px 32px 44px 44px;background:rgba(255,255,255,.95);backdrop-filter:blur(24px);-webkit-backdrop-filter:blur(24px);box-shadow:0 0 0 .5px rgba(0,0,0,.07),0 -10px 44px rgba(0,0,0,.14);z-index:8;padding:18px 16px 18px}
.studio2-place .shc .c{font-size:12.5px;color:#8a8a8a}
.studio2-place .shc .nm{display:block;width:100%;border:0;background:none;padding:0;margin:0;font:800 25px/1.25 -apple-system,BlinkMacSystemFont,"PingFang SC",sans-serif;letter-spacing:-.01em;color:#111;outline:none;transition:opacity .18s;text-overflow:ellipsis}
.studio2-place .shc .nm::placeholder{color:#111}
.studio2-place .shc .nm:focus::placeholder{color:#b5b5b5}
.studio2-place .shc .ad{font-size:13.5px;color:#6b6b6b;margin-top:1px;transition:opacity .18s;min-height:20px}
.studio2-place.mv .nm,.studio2-place.mv .ad{opacity:.35}
.studio2-place .ld{display:block;border-radius:6px;background:linear-gradient(90deg,#ececea 0,#f6f6f5 50%,#ececea 100%);background-size:200% 100%;animation:studio2-place-sh 1.1s linear infinite}
@keyframes studio2-place-sh{from{background-position:100% 0}to{background-position:-100% 0}}
.studio2-place .es{position:relative;height:50px;border-radius:25px;background:#ececea;margin:14px 0 10px;overflow:hidden;cursor:ew-resize;touch-action:none;transition:transform .4s cubic-bezier(.2,.9,.25,1.3);user-select:none;-webkit-user-select:none}
.studio2-place .es .f{position:absolute;left:0;top:0;bottom:0;background:#fff;border-radius:25px;box-shadow:0 0 0 1px rgba(0,0,0,.07),0 2px 8px rgba(0,0,0,.08)}
.studio2-place .es span{position:absolute;left:18px;top:0;line-height:50px;font-size:15px;font-weight:600}
.studio2-place .es em{position:absolute;right:18px;top:0;line-height:50px;font-style:normal;font-size:15px;font-weight:600;font-variant-numeric:tabular-nums}
.studio2-place .kb{height:52px;border-radius:26px;background:#000;color:#fff;font-weight:600;font-size:16.5px;display:flex;align-items:center;justify-content:center;gap:7px;border:0;width:100%;cursor:pointer}
.studio2-place .kb.g{background:#ececea;color:#111;margin-top:8px}
.studio2-place .res{margin:0 -4px;max-height:360px;overflow-y:auto;scrollbar-width:none}
.studio2-place .res .r{display:flex;align-items:center;gap:12px;padding:11px 4px;position:relative;width:100%;border:0;background:none;text-align:left;color:#111;cursor:pointer}
.studio2-place .res .r+.r:before{content:"";position:absolute;left:54px;right:0;top:0;height:1px;background:#ececea}
.studio2-place .res .q{width:38px;height:38px;border-radius:50%;background:#111;color:#fff;display:flex;align-items:center;justify-content:center;flex:0 0 auto}
.studio2-place .res .r:not(:first-child) .q{background:#ececea;color:#111}
.studio2-place .res .tx{min-width:0}
.studio2-place .res b{font-size:16px;font-weight:600;display:block;line-height:1.3}
.studio2-place .res b u{text-decoration:none;background:#111;color:#fff;border-radius:4px;padding:0 2px}
.studio2-place .res small{color:#8a8a8a;font-size:12.5px;display:block}
.studio2-place .res em{margin-left:auto;font-style:normal;color:#8a8a8a;font-size:13px;font-variant-numeric:tabular-nums;white-space:nowrap}
.studio2-place .none{padding:18px 4px 14px;text-align:center}
.studio2-place .none b{display:block;font-size:16px;font-weight:600}
.studio2-place .none small{display:block;color:#8a8a8a;font-size:13px;margin-top:2px}
.studio2-place .kbd{position:absolute;left:0;right:0;bottom:0;height:236px;background:#d6d9de;border-radius:26px 26px 56px 56px;z-index:8;padding:11px 5px 0;user-select:none;-webkit-user-select:none}
.studio2-place .kbd .rw{display:flex;gap:5px;justify-content:center;margin-bottom:9px}
.studio2-place .kbd .rw button{flex:0 1 33px;height:42px;border-radius:7px;background:#fff;border:0;padding:0;font-size:20px;color:#111;display:flex;align-items:center;justify-content:center;box-shadow:0 1px 0 rgba(0,0,0,.16);cursor:pointer}
.studio2-place .kbd .rw button.g{background:#c1c5cc;font-size:13px;flex:0 0 44px}
.studio2-place .kbd .rw button.sp{flex:1 1 auto;font-size:14px}
.studio2-place .kbd .rw button.on{background:#111;color:#fff}
.studio2-place.dim .map{filter:grayscale(1) opacity(.55)}
.studio2-place.rm .pn,.studio2-place.rm .es,.studio2-place.rm .nm,.studio2-place.rm .ad,.studio2-place.rm button{transition:none}
.studio2-place.rm .ld{animation:none}
@media (prefers-reduced-motion:reduce){.studio2-place .pn,.studio2-place .es{transition:none}.studio2-place .ld{animation:none}}
.studio2-place-light .status{color:#111}
.studio2-place-light .status [fill="#fff"]{fill:#111}
.studio2-place-light .status [stroke="#fff"]{stroke:#111}
`;
    document.head.appendChild(st);
  }

  /* ---------- the card for phone 1 ---------- */
  function slider() {
    return `<div class="es" role="slider" tabindex="0" aria-label="到达范围" aria-valuemin="20" aria-valuemax="200" aria-valuenow="${S.r}" aria-valuetext="${S.r} 米"><div class="f"></div><span>到达范围</span><em>${S.r} 米</em></div>`;
  }
  function placeCard(ch, state) {
    const head = `<div class="c">第 ${ch.no} 章 · ${esc(ch.title)}</div>`;
    if (state === 'error') {
      return `<div class="shc" role="group" aria-label="读不到这一章">${head}<div class="nm" role="heading" aria-level="2">读不到这一章</div><div class="ad">草稿文件还在本机</div>
        <div style="height:14px"></div><button class="kb" data-act="retry">重试</button><button class="kb g" data-back>回到编辑</button></div>`;
    }
    const loading = state === 'loading';
    const offline = state === 'offline';
    const nameEl = loading
      ? '<div style="padding:6px 0 4px" aria-label="正在找地址"><span class="ld" style="width:62%;height:24px"></span></div>'
      : `<input class="nm" value="${esc(S.name)}" placeholder="未命名地点" maxlength="24" aria-label="地点名称" enterkeyhint="done">`;
    const ad = loading ? '<span class="ld" style="width:44%;height:13px;margin-top:4px"></span>' : esc(offline ? '离线 · 坐标已记下' : S.addr);
    return `<div class="shc">${head}${nameEl}<div class="ad">${ad}</div>${slider()}<button class="kb" data-act="save">放在这里</button></div>`;
  }
  function keyboard() {
    const rows = ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'];
    return `<div class="kbd" aria-hidden="true">${rows.map((r, n) => `<div class="rw">${n === 2 ? '<button class="g" tabindex="-1" data-k="shift">⇧</button>' : ''}${Array.from(r).map((c) => `<button tabindex="-1" data-k="${c}">${c}</button>`).join('')}${n === 2 ? '<button class="g" tabindex="-1" data-k="del">⌫</button>' : ''}</div>`).join('')}<div class="rw" style="padding:0 1px"><button class="g" tabindex="-1" data-k="123">123</button><button class="sp" tabindex="-1" data-k=" ">拼音</button><button class="g" tabindex="-1" data-k="go" style="flex-basis:76px">搜索</button></div></div>`;
  }
  function results() {
    const hits = search(S.q);
    if (!hits.length) return `<div class="none" role="status"><b>没有找到「${esc(S.q.trim())}」</b><small>换个说法，或拖动地图</small></div>`;
    return `<div class="res" role="list" aria-label="${S.q.trim() ? '搜索结果' : '附近'}">${hits.map((h, i) => `<button class="r" role="listitem" data-pick="${FIND.indexOf(h.f)}" aria-label="${esc(h.f[0])}，${esc(h.f[1])}，${esc(h.f[4])}"><span class="q">${ic('pin')}</span><span class="tx"><b>${hl(h.f[0], h.m)}</b><small>${esc(h.f[1])}</small></span><em>${esc(h.f[4])}</em></button>`).join('')}</div>`;
  }

  P.page({
    id: ID, title: '选地点', area: '主题工作室 · studio2', route: '/pages/publish/fabu/index?view=map',
    states: ['normal', 'moving', 'searching', 'empty', 'offline', 'loading', 'error'],
    refs: {},
    nav: false, tabbar: false,
    render: ({ state, params }) => {
      const ch = chapterFrom(params);
      load(ch);
      const finding = state === 'searching' || state === 'empty';
      if (finding) {
        if (S.seedQ !== null) { S.q = S.seedQ; S.seedQ = null; } else if (state === 'empty') S.q = '和平码头'; else if (!S.q || !search(S.q).length) S.q = '和平';
      }
      const marks = CHAPTERS.filter((c) => c.no !== ch.no && (S.saved[c.no] || c.place)).map((c) => { const p = S.saved[c.no] || c.place; return `<button class="mk" style="left:${p.x}px;top:${p.y}px" data-mk="${c.no}" aria-label="第 ${c.no} 章 · ${esc(p.name)}" tabindex="-1">${c.no}</button>`; }).join('');
      const map = `<div class="map" tabindex="${finding ? -1 : 0}" role="application" aria-roledescription="地图" aria-label="地图，方向键移动；也可以搜索地点"><div class="w">${bund()}${marks}</div></div>`;
      const cls = 'studio2-place' + (state === 'moving' ? ' mv' : '') + (state === 'error' ? ' dim' : '') + (reduce() ? ' rm' : '');
      if (finding) {
        const bar = `<div class="bar"><button class="rb" data-act="cancel" aria-label="取消搜索">${ic('x')}</button><label class="sea" style="color:#111">${ic('sea', 18)}<input type="search" value="${esc(S.q)}" placeholder="搜索地点或地址" aria-label="搜索地点或地址" enterkeyhint="search" autocomplete="off"></label></div>`;
        return `<div class="${cls}" data-st="${state}">${map}${bar}<div class="shc" style="bottom:244px;padding:8px 16px" aria-live="polite">${results()}</div>${keyboard()}</div>`;
      }
      const bar = `<div class="bar"><button class="rb" data-back aria-label="关闭">${ic('x')}</button><button class="sea" data-act="find" aria-label="搜索地点或地址">${ic('sea', 18)}搜索地点或地址</button></div>`;
      const net = state === 'offline' ? `<div class="net" role="status">${ic('wifi', 14)}网络未连接</div>` : '';
      const pin = `<div class="ctr" aria-hidden="true"><div class="ring"></div><div class="dt"></div><div class="pn"><b>${ch.no}</b><i></i></div></div>`;
      const lo = state === 'error' ? '' : `<button class="rb lo" data-act="home" aria-label="回到这一章的地点" style="bottom:282px">${ic('loc')}</button>`;
      return `<div class="${cls}" data-st="${state}">${map}${bar}${net}${state === 'error' ? '' : pin}${lo}${placeCard(ch, state)}</div>`;
    },
    bind: (root, ctx) => {
      const el = root.querySelector('.studio2-place'); if (!el) return;
      const ch = chapterFrom(ctx.params);
      const state = ctx.state;
      const screen = root.closest ? root.closest('.screen') || root : root;
      const ph = phone();
      /* dark status bar over the light map while this page is on top */
      if (ph) {
        ph.classList.add('studio2-place-light');
        const stack = document.getElementById('stack');
        if (stack && window.MutationObserver) {
          const mo = new MutationObserver(() => {
            const top = stack.lastElementChild;
            const mine = top && top.dataset && top.dataset.page === ID;
            if (!mine) ph.classList.remove('studio2-place-light'); else ph.classList.add('studio2-place-light');
            if (!screen.isConnected) mo.disconnect();
          });
          mo.observe(stack, { childList: true });
        }
      }
      const map = el.querySelector('.map'), W = el.querySelector('.map .w');
      const ctr = el.querySelector('.ctr'), ring = el.querySelector('.ring'), card = el.querySelector('.shc'), lo = el.querySelector('.lo');
      let CY = 330;
      const layout = () => {
        if (card && ctr) {
          const top = el.clientHeight - 8 - card.offsetHeight; // card top
          CY = Math.round((102 + top) / 2 - 20);
          ctr.style.top = CY + 'px';
          if (lo) lo.style.bottom = (card.offsetHeight + 50) + 'px';
        }
        if (W) W.style.transform = `translate(${CX - S.x}px,${CY - S.y}px)`;
      };
      const lay = () => { if (W) W.style.transform = `translate(${CX - S.x}px,${CY - S.y}px)`; };
      const nm = el.querySelector('input.nm'), ad = el.querySelector('.ad');
      if (nm) nm.addEventListener('input', () => { S.name = nm.value; S.named = !!nm.value.trim(); });
      if (nm) nm.addEventListener('keydown', (e) => { if (e.key === 'Enter' && !e.isComposing) { e.preventDefault(); nm.blur(); } });

      /* reverse lookup after the map lands: one request per release (debounced), cancelled by the next drag */
      let lookT = 0, lookSeq = 0;
      const land = () => {
        clearTimeout(lookT);
        const seq = ++lookSeq;
        if (state === 'offline') { if (ad) ad.textContent = '离线 · 坐标已记下'; return; }
        if (nm) { nm.style.opacity = '.35'; }
        if (ad) ad.innerHTML = '<span class="ld" style="width:44%;height:13px;margin-top:4px"></span>';
        lookT = setTimeout(() => {
          if (seq !== lookSeq) return;
          const p = nearest(S.x, S.y);
          if (p) { S.name = p[2]; S.addr = p[3]; S.named = true; } else { S.name = ''; S.addr = '拖到建筑入口，或自己取个名字'; S.named = false; }
          if (nm) { nm.value = S.name; nm.style.opacity = ''; }
          if (ad) ad.textContent = S.addr;
        }, 380);
      };
      const flyTo = (tx, ty, after) => {
        tx = clampX(tx); ty = clampY(ty);
        if (reduce()) { S.x = tx; S.y = ty; lay(); if (after) after(); return; }
        const sx = S.x, sy = S.y, t0 = performance.now();
        el.classList.add('mv');
        (function f(t) {
          if (!screen.isConnected) return;
          const k = Math.min(1, (t - t0) / 520), q = 1 - Math.pow(1 - k, 3);
          S.x = sx + (tx - sx) * q; S.y = sy + (ty - sy) * q; lay();
          if (k < 1) requestAnimationFrame(f); else { el.classList.remove('mv'); if (after) after(); }
        })(t0);
      };

      /* ---------- map drag (pin lifts while moving, lands on release) ---------- */
      if (map && state !== 'searching' && state !== 'empty') {
        let g = null;
        map.addEventListener('pointerdown', (e) => {
          if (state === 'error') return;
          const k = map.getBoundingClientRect().width / map.offsetWidth || 1;
          g = { x0: e.clientX, y0: e.clientY, sx: S.x, sy: S.y, k, moved: false, t: e.target };
          try { map.setPointerCapture(e.pointerId); } catch (_) {}
        });
        map.addEventListener('pointermove', (e) => {
          if (!g) return;
          const dx = (e.clientX - g.x0) / g.k, dy = (e.clientY - g.y0) / g.k;
          if (!g.moved && Math.hypot(dx, dy) < 4) return;
          if (!g.moved) { g.moved = true; el.classList.add('mv'); lookSeq++; clearTimeout(lookT); }
          S.x = clampX(g.sx - dx); S.y = clampY(g.sy - dy); lay();
        });
        const up = () => {
          if (!g) return;
          const was = g; g = null;
          if (!was.moved) {
            const mk = was.t && was.t.closest && was.t.closest('[data-mk]');
            if (mk) P.toast(mk.getAttribute('aria-label'));
            return;
          }
          el.classList.remove('mv');
          if (state === 'moving' || state === 'loading') { P.nav.setState('normal'); return; }
          land();
        };
        map.addEventListener('pointerup', up);
        map.addEventListener('pointercancel', up);
        /* keyboard path: arrow keys move the map, the place is looked up when the keys stop */
        let keyT = 0;
        map.addEventListener('keydown', (e) => {
          const d = { ArrowLeft: [-24, 0], ArrowRight: [24, 0], ArrowUp: [0, -24], ArrowDown: [0, 24] }[e.key];
          if (!d || state === 'error') return;
          e.preventDefault();
          S.x = clampX(S.x + d[0]); S.y = clampY(S.y + d[1]); lay();
          el.classList.add('mv'); clearTimeout(keyT);
          keyT = setTimeout(() => { el.classList.remove('mv'); land(); }, 300);
        });
      }

      /* ---------- the reach slider: 20–200 米, ring follows live, stretches past the ends ---------- */
      const es = el.querySelector('.es');
      if (es) {
        const f = es.querySelector('.f'), em = es.querySelector('em');
        const show = () => {
          const p = (S.r - 20) / 180;
          f.style.width = (36 + p * 64) + '%';
          em.textContent = S.r + ' 米';
          es.setAttribute('aria-valuenow', S.r); es.setAttribute('aria-valuetext', S.r + ' 米');
          if (ring) { const r = 40 + p * 150; ring.style.width = ring.style.height = (r * 1.6) + 'px'; }
        };
        let on = false;
        const mv = (e) => {
          const b = es.getBoundingClientRect(), q = ((e.clientX - b.left) / b.width - 0.36) / 0.64;
          S.r = Math.round(Math.max(0, Math.min(1, q)) * 36) * 5 + 20;
          const o = q > 1 ? q - 1 : q < 0 ? q : 0;
          es.style.transition = 'none';
          es.style.transform = o && !reduce() ? `scaleX(${1 + Math.min(0.04, Math.abs(o) * 0.12)}) translateX(${Math.max(-6, Math.min(6, o * 16))}px)` : '';
          show();
        };
        es.addEventListener('pointerdown', (e) => { on = true; try { es.setPointerCapture(e.pointerId); } catch (_) {} mv(e); });
        es.addEventListener('pointermove', (e) => { if (on) mv(e); });
        const eu = () => { on = false; es.style.transition = ''; es.style.transform = ''; };
        es.addEventListener('pointerup', eu); es.addEventListener('pointercancel', eu);
        es.addEventListener('keydown', (e) => {
          const d = { ArrowRight: 5, ArrowUp: 5, ArrowLeft: -5, ArrowDown: -5, PageUp: 50, PageDown: -50 }[e.key];
          if (e.key === 'Home' || e.key === 'End') { e.preventDefault(); S.r = e.key === 'Home' ? 20 : 200; show(); return; }
          if (d) { e.preventDefault(); S.r = Math.max(20, Math.min(200, S.r + d)); show(); }
        });
        show();
      }

      /* ---------- search: live filter, pinyin, keyboard keys, pick flies the map ---------- */
      const inp = el.querySelector('.sea input');
      if (inp) {
        const box = el.querySelector('.shc');
        const redraw = () => {
          S.q = inp.value;
          box.innerHTML = results();
          const want = search(S.q).length ? 'searching' : 'empty';
          el.dataset.st = want;
        };
        inp.addEventListener('input', redraw);
        inp.addEventListener('keydown', (e) => {
          if (e.key === 'Escape') { e.preventDefault(); P.nav.setState('normal'); }
          if (e.key === 'Enter' && !e.isComposing) { e.preventDefault(); const b = box.querySelector('[data-pick]'); if (b) b.click(); }
        });
        requestAnimationFrame(() => { try { inp.focus({ preventScroll: true }); const n = inp.value.length; inp.setSelectionRange(n, n); } catch (_) {} });
        let shift = false, digits = false;
        const kbd = el.querySelector('.kbd');
        const setRows = () => {
          const rows = digits ? ['1234567890', '-/:;()', '.,?!'] : ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'];
          kbd.querySelectorAll('.rw').forEach((rw, n) => {
            if (n > 2) return;
            rw.querySelectorAll('button:not(.g)').forEach((b) => b.remove());
            const end = rw.querySelector('[data-k="del"]');
            Array.from(rows[n]).forEach((c) => { const b = document.createElement('button'); b.tabIndex = -1; b.dataset.k = c; b.textContent = shift ? c.toUpperCase() : c; rw.insertBefore(b, end || null); });
          });
          const k123 = kbd.querySelector('[data-k="123"]'); if (k123) k123.textContent = digits ? 'ABC' : '123';
        };
        kbd.addEventListener('pointerdown', (e) => e.preventDefault()); // keep focus in the field
        kbd.addEventListener('click', (e) => {
          const b = e.target.closest('[data-k]'); if (!b) return;
          const k = b.dataset.k;
          if (k === 'del') inp.value = Array.from(inp.value).slice(0, -1).join('');
          else if (k === 'shift') { shift = !shift; b.classList.toggle('on', shift); setRows(); return; }
          else if (k === '123') { digits = !digits; setRows(); return; }
          else if (k === 'go') { const r = box.querySelector('[data-pick]'); if (r) r.click(); return; }
          else inp.value += k === ' ' ? ' ' : (shift ? k.toUpperCase() : k);
          redraw(); inp.focus({ preventScroll: true });
        });
        box.addEventListener('click', (e) => {
          const b = e.target.closest('[data-pick]'); if (!b) return;
          const f = FIND[Number(b.dataset.pick)];
          S.fly = { x: f[2], y: f[3], name: f[0], addr: f[1] };
          P.nav.setState('normal');
        });
      }

      /* ---------- buttons ---------- */
      el.addEventListener('click', (e) => {
        const b = e.target.closest('[data-act]'); if (!b) return;
        const a = b.dataset.act;
        if (a === 'find') {
          if (state === 'offline') { P.toast('离线 · 拖动地图来放'); return; }
          S.seedQ = ''; P.nav.setState('searching');
        }
        if (a === 'cancel') P.nav.setState('normal');
        if (a === 'retry') { S.ch = 0; P.nav.setState('loading'); setTimeout(() => { if (screen.isConnected) P.nav.setState('normal'); }, 700); }
        if (a === 'home') {
          const pl = S.saved[ch.no] || ch.place;
          if (!pl) { P.toast('这一章还没放地点'); return; }
          flyTo(pl.x, pl.y, () => { S.name = pl.name; S.addr = pl.addr; if (nm) nm.value = pl.name; if (ad) ad.textContent = state === 'offline' ? '离线 · 坐标已记下' : pl.addr; });
        }
        if (a === 'save') {
          const name = (nm && nm.value.trim()) || '未命名地点';
          const saved = { x: Math.round(S.x), y: Math.round(S.y), r: S.r, name, addr: state === 'offline' ? '' : S.addr };
          S.saved[ch.no] = saved;
          /* hand the place to the shared studio2 work, so the editor's place chip and 发布主题 show it */
          const w = P.s2 && P.s2.work; const wc = w && w.chapters && w.chapters[ch.no - 1];
          if (wc) wc.place = Object.assign({}, wc.place || {}, { name, addr: saved.addr, r: saved.r });
          try { document.dispatchEvent(new CustomEvent('studio2-place:saved', { detail: { chapter: ch.no, place: saved } })); } catch (_) {}
          P.toast(`已放进第 ${ch.no} 章`);
          S.ch = 0; // reload from the saved place next time
          P.nav.pop();
        }
      });

      requestAnimationFrame(() => {
        layout();
        if (S.fly) {
          const t = S.fly; S.fly = null;
          flyTo(t.x, t.y, () => { S.name = t.name; S.addr = t.addr; S.named = true; if (nm) nm.value = t.name; if (ad) ad.textContent = t.addr; });
        }
      });
      layout();
    },
  });
})(window.Proto);
