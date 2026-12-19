/* core · R1 skin — direction A 朱印 (owner-1219f, handoff/PROTO-FULL-PASS-1219.md lane R1; tokens from
   handoff/DESIGN-DIRECTION-1219.md §3 A, rules from NATIVE-RULES §0–§2 and DESIGN-STANDARD-1219 §1–§7).

   Scope: the R1 pages (home-search, onboarding, core roots, widgets). Player pages are always DARK (warm paper-black),
   merchant surfaces are always LIGHT (paper) — owner decision 12 / NATIVE-RULES owner override. Other lanes can opt a
   page in with P.a1.ids.push(id) (dark) or P.a1.light.push(id) (light); a page can also force light for one state by
   rendering P.a1.lightMark.

   Kit (patterns only, no code copied — sources per DESIGN-STANDARD §7):
     P.a1.seal(glyph, o)      the 朱砂方印 (direction A signature) — content layer, never a control
     P.a1.stamp(img, o)       perforated postage-stamp cover (A · imagery)
     P.a1.head(title, o)      section header (.title2 22 bold) + trailing "全部" link            iOS Section header
     P.a1.list(rows, o)       inset-grouped list, 64–72 pt rows, leading media, one-line subtitle    kobra · Item / affectui · Card
     P.a1.stats(items)        2–3 column value + label grid (NRC activity detail)                    affectui · Stat Card
     P.a1.dot(word, tone)     status = coloured dot + word                                           kobra · Badge (dot + word)
     P.a1.cta(label, on, o)   one primary capsule per view (white on dark, ink on light)             .glassProminent
     P.a1.cuv(o)              ContentUnavailableView: symbol, title, one line, one action             affectui · Empty State
     P.a1.skel(kind)          redacted placeholder rows                                             transitions.dev · Skeleton loader */
(function (P) {
  'use strict';
  const esc = P.esc;
  const attrs = (o) => (o ? P.ui.attrs(o) : '');
  const A1 = (P.a1 = P.a1 || {});
  A1.ids = ['home', 'home-feed', 'topic-list', 'activity-list', 'search', 'search-results', 'search-map', 'city-picker',
    'square', 'my-likes', 'notifications', 'notify-settings', 'scan-entry', 'onb-hero', 'onb-location', 'onb-stamp',
    'onb-account', 'clubs', 'template', 'me', 'login', 'popup-rules', 'widgets-gallery'];
  A1.light = ['merchant-intro'];
  A1.lightMark = '<i class="a1-light-mark" hidden></i>';

  /* ---------- kit ---------- */
  A1.seal = (g, o) => {
    const z = (o && o.z) || 28; const r = (o && o.rot) || 0; const off = o && o.off;
    return `<span class="a1-seal${off ? ' off' : ''}${o && o.cls ? ' ' + o.cls : ''}" style="--z:${z}px;--r:${r}deg" aria-hidden="true"><i>${esc(g)}</i></span>`;
  };
  A1.stamp = (img, o) => {
    const w = (o && o.w) || 96; const h = (o && o.h) || 120;
    return `<span class="a1-stamp${o && o.cls ? ' ' + o.cls : ''}" style="--w:${w}px;--h:${h}px"><img src="${esc(img)}" alt="" loading="lazy"></span>`;
  };
  A1.head = (title, o) => `<div class="a1-head"><h2>${esc(title)}</h2>${o && o.more ? `<button class="a1-more"${attrs(o.more)}>${esc(o.moreLabel || '全部')}${P.icon('chev', 13)}</button>` : ''}</div>`;
  A1.dot = (word, tone) => `<span class="a1-dot ${tone || 'ok'}"><i></i>${esc(word)}</span>`;
  A1.row = (r) => {
    const lead = r.img ? `<img class="lm${r.round ? ' rd' : ''}${r.wide ? ' wd' : ''}" src="${esc(r.img)}" alt="">`
      : r.seal ? A1.seal(r.seal, { z: 40, rot: r.rot || 0, off: r.sealOff })
      : r.icon ? `<span class="li" style="${r.tint ? `--t:${r.tint}` : ''}">${P.icon(r.icon, 18)}</span>` : '';
    const trail = r.toggle != null ? `<button class="toggle${r.toggle ? ' on' : ''}" data-toggle aria-label="${esc(r.title)}"></button>`
      : `${r.badge ? `<span class="a1-badge">${esc(r.badge)}</span>` : ''}${r.value != null ? `<span class="v">${r.value}</span>` : ''}${r.chev === false ? '' : P.icon('chev', 13).replace('<svg', '<svg class="cv"')}`;
    return `<div class="a1-row${r.dense ? ' dn' : ''}${r.destructive ? ' ds' : ''}"${attrs(r.on)}${r.label ? ` aria-label="${esc(r.label)}"` : ''}>${lead}<div class="tx"><b>${r.title}</b>${r.sub ? `<span>${r.sub}</span>` : ''}</div>${trail}</div>`;
  };
  A1.list = (rows, o) => `${o && o.title ? `<div class="a1-gt">${esc(o.title)}</div>` : ''}<div class="a1-list${o && o.plain ? ' plain' : ''}">${rows.map(A1.row).join('')}</div>${o && o.foot ? `<div class="a1-gf">${o.foot}</div>` : ''}`;
  A1.stats = (items, o) => `<div class="a1-stats c${(o && o.cols) || items.length}">${items.map((s) => `<div${attrs(s.on)}><b>${s.v}${s.u ? `<small>${esc(s.u)}</small>` : ''}</b><span>${esc(s.l)}</span></div>`).join('')}</div>`;
  A1.cta = (label, on, o) => `<button class="btn primary a1-cta${o && o.cls ? ' ' + o.cls : ''}"${attrs(on)}>${o && o.icon ? P.icon(o.icon, 18) : ''}${esc(label)}</button>`;
  A1.cuv = (o) => `<div class="a1-cuv"><span class="sy">${P.icon(o.icon || 'tray', 34)}</span><b>${esc(o.title)}</b>${o.detail ? `<p>${esc(o.detail)}</p>` : ''}${o.action ? `<button class="btn ${o.action.primary === false ? 'secondary' : 'primary'} small"${attrs(o.action.on || { state: 'normal' })}>${esc(o.action.label)}</button>` : ''}</div>`;
  A1.error = (o) => A1.cuv(Object.assign({ icon: 'wifioff', title: '没有加载出来', detail: '检查网络后重试', action: { label: '重试', on: { busy: '', 'busy-then': { state: 'normal' } } } }, o || {}));
  A1.signedOut = (o) => A1.cuv(Object.assign({ icon: 'person', title: '登录后查看', action: { label: '登录', on: { push: 'login' } } }, o || {}));
  A1.skel = (kind, n) => {
    const k = kind || 'rows';
    if (k === 'rail') return `<div class="a1-rail">${'<div class="sk" style="flex:none;width:228px;height:300px;border-radius:14px"></div>'.repeat(2)}</div>`;
    if (k === 'cards') return `<div class="a1-pad a1-g16">${'<div class="sk" style="height:220px;border-radius:20px"></div>'.repeat(n || 2)}</div>`;
    return `<div class="a1-list">${`<div class="a1-row"><span class="sk" style="width:56px;height:56px;border-radius:12px;flex:none"></span><div class="tx"><span class="sk" style="display:block;height:15px;width:62%"></span><span class="sk" style="display:block;height:12px;width:40%;margin-top:8px"></span></div></div>`.repeat(n || 4)}</div>`;
  };
  A1.serif = (t) => `<span class="a1-serif">${t}</span>`;

  /* ---------- CSS ---------- */
  const sel = (list) => list.map((id) => `[data-page="${id}"]`).join(',');
  const build = () => {
    const D = `#stack .screen:is(${sel(A1.ids)})`;
    const L = `#stack .screen:is(${sel(A1.light)},:has(.a1-light-mark))`;
    const ALL = `#stack .screen:is(${sel(A1.ids.concat(A1.light))},:has(.a1-light-mark))`;
    return `
@font-face{font-family:"A1 Serif";src:url(assets/design-direction/dd-serif.woff2) format("woff2");font-weight:900;font-display:swap}
:root{--a1-serif:"A1 Serif","Noto Serif SC","Songti SC","STSong",ui-serif,serif}
${D}{--bg:#15110D;--surface:#15110D;--surface2:#1B1611;--elev:#231D17;--raised:#2E261F;--strong:#3A3128;--ink:#F2EBDF;--ink2:#B3A797;--ink3:#948878;--ph:#8C8070;--line:rgba(242,235,223,.10);--link:#FF6F61;--accent:#FF6F61;--seal:#B8281F;--on-seal:#FFF3EA;--jade:#5FC2A4;--gold:#D9B54A;--warn:#F0A24A;--a1-card:#231D17;--a1-press:rgba(242,235,223,.06);--a1-pri:#F2EBDF;--a1-on-pri:#15110D;--a1-sk1:#1E1914;--a1-sk2:#2A231C;background:#15110D;color:var(--ink);color-scheme:dark}
${L}{--bg:#F5F0E6;--surface:#F5F0E6;--surface2:#EFE8DA;--elev:#FFFDF8;--raised:#EDE6D8;--strong:#E2D9C8;--ink:#1F1A15;--ink2:#6A5F53;--ink3:#7D7265;--ph:#8A7F72;--line:rgba(31,26,21,.12);--link:#B3202C;--accent:#B3202C;--seal:#B3202C;--on-seal:#FFF7EE;--jade:#1F6E5A;--gold:#7A5E0E;--warn:#9A5B00;--a1-card:#FFFDF8;--a1-press:rgba(31,26,21,.05);--a1-pri:#1F1A15;--a1-on-pri:#FFF7EE;--a1-sk1:#EDE6D8;--a1-sk2:#F7F2E8;background:#F5F0E6;color:var(--ink);color-scheme:light}
${L} .nav .glass-btn{background:rgba(255,253,248,.72);color:#1F1A15;box-shadow:inset 0 0 0 .5px rgba(31,26,21,.12),0 2px 10px rgba(31,26,21,.08)}
${L} .nav .glass-btn.plain{background:rgba(255,253,248,.72)}
${L}.scrolled>.nav::before{background:linear-gradient(rgba(245,240,230,.86),rgba(245,240,230,.5) 70%,rgba(245,240,230,0))!important}
${L} .lt,${L} .nav .t{color:#1F1A15}
${D}.scrolled>.nav::before{background:linear-gradient(rgba(21,17,13,.82),rgba(21,17,13,.45) 70%,rgba(21,17,13,0))}
${ALL} .amb{display:none}
${ALL} .lt{font:700 34px/1.12 var(--sysd);margin:2px 20px 18px;letter-spacing:.2px}
${ALL} .subtitle{margin:-10px 20px 18px;color:var(--ink2);font-size:15px}
${ALL} .pad{padding:0 20px}
${ALL} .card{background:var(--a1-card);border-radius:20px;padding:18px}
${ALL} .group{margin:0 20px;background:var(--a1-card);border-radius:20px}
${ALL} .group-title{margin:28px 36px 8px;color:var(--ink2);font-size:13px}
${ALL} .group-foot{margin:8px 36px 0;color:var(--ink3);font-size:13px}
${ALL} .cell{min-height:56px;padding:12px 18px}
${ALL} .cell .ic{border-radius:8px;color:#fff}
${ALL} .btn.primary{background:var(--a1-pri);color:var(--a1-on-pri)}
${ALL} .btn.secondary{background:var(--a1-press);border:0;box-shadow:inset 0 0 0 .5px var(--line);color:var(--ink)}
${ALL} .link{color:var(--link)}
${ALL} .sk{background:linear-gradient(90deg,var(--a1-sk1) 25%,var(--a1-sk2) 37%,var(--a1-sk1) 63%);background-size:400% 100%}
${ALL} .state-box{border:0;background:transparent;margin:48px 20px}
${ALL} .state-box .ico{background:transparent;color:var(--ink3)}
${ALL} .state-box .ico svg{width:40px;height:40px}
${ALL} .banner{margin:0 20px 16px;border-radius:14px}
${ALL} .toggle.on{background:#34C759}
/* segmented control: the iOS one (track + sliding thumb), replacing underline tabs on R1 pages */
${ALL} .seg.cyt-fill,${ALL} .seg.cyt-wide,${ALL} .seg.cyt-segmented{height:36px;margin:0 20px;padding:2px;border:0;border-radius:10px;background:rgba(118,104,88,.24)}
${L} .seg.cyt-fill,${L} .seg.cyt-wide,${L} .seg.cyt-segmented{background:rgba(118,104,88,.14)}
${ALL} .seg.cyt-fill button,${ALL} .seg.cyt-wide button,${ALL} .seg.cyt-segmented button{height:32px;border-radius:8px;color:var(--ink);font:600 14px var(--sys)}
${ALL} .seg.cyt-fill button.sel,${ALL} .seg.cyt-wide button.sel,${ALL} .seg.cyt-segmented button.sel{color:var(--ink);font-weight:600}
${ALL} .seg.cyt-fill .thumb,${ALL} .seg.cyt-wide .thumb,${ALL} .seg.cyt-segmented .thumb{top:2px;bottom:2px;height:auto;border-radius:8px;background:#5A4E42;box-shadow:0 3px 8px rgba(0,0,0,.18),0 0 0 .5px rgba(0,0,0,.04)}
${L} .seg.cyt-fill .thumb,${L} .seg.cyt-wide .thumb,${L} .seg.cyt-segmented .thumb{background:#FFFDF8}
/* filter chips: kobra · Filter Chips as iOS toggle buttons (same height, baseline-aligned) */
${ALL} .chips{padding:2px 20px;gap:8px}
${ALL} .chips button{height:34px;padding:0 14px;border:0;background:var(--a1-press);box-shadow:inset 0 0 0 .5px var(--line);color:var(--ink);font:500 14px var(--sys)}
${ALL} .chips button.sel{background:var(--a1-pri);color:var(--a1-on-pri);box-shadow:none}

/* ---------- kit classes ---------- */
.a1-serif{font-family:var(--a1-serif);font-weight:900}
.a1-pad{padding:0 20px}.a1-g16{display:flex;flex-direction:column;gap:16px}.a1-g12{display:flex;flex-direction:column;gap:12px}
.a1-sec{margin-top:32px}
.a1-head{display:flex;align-items:baseline;justify-content:space-between;gap:12px;margin:0 20px 12px}
.a1-head h2{margin:0;font:700 22px/1.2 var(--sysd);color:var(--ink);letter-spacing:.1px}
.a1-more{border:0;background:none;color:var(--ink2);font:500 15px var(--sys);display:inline-flex;align-items:center;gap:3px;cursor:pointer;padding:6px 0;min-height:32px}
.a1-more svg{opacity:.7}
.a1-seal{width:var(--z);height:var(--z);border-radius:calc(var(--z) * .12);background:var(--seal,#B8281F);color:var(--on-seal,#FFF3EA);display:inline-flex;align-items:center;justify-content:center;transform:rotate(var(--r));position:relative;flex:0 0 auto;box-shadow:0 1px 0 rgba(0,0,0,.08)}
.a1-seal::after{content:"";position:absolute;inset:calc(var(--z) * .08);border:1px solid currentColor;border-radius:2px;opacity:.55}
.a1-seal i{font:900 calc(var(--z) * .56)/1 var(--a1-serif);font-style:normal}
.a1-seal.off{background:transparent;color:var(--ink3);box-shadow:inset 0 0 0 1.2px var(--ink3)}
.a1-seal.off::after{border-style:dashed;opacity:.35}
.a1-seal.drop{animation:a1drop .5s cubic-bezier(.3,1.5,.5,1) both}
@keyframes a1drop{0%{transform:rotate(var(--r)) scale(1.6);opacity:0}60%{opacity:1}100%{transform:rotate(var(--r)) scale(1)}}
.a1-stamp{width:var(--w);height:var(--h);flex:0 0 auto;padding:6px;background:#F3EBDD;position:relative;display:block;
  -webkit-mask:linear-gradient(#000 0 0) content-box,radial-gradient(circle,transparent 2.6px,#000 2.9px) -4px -4px/8px 8px;mask:linear-gradient(#000 0 0) content-box,radial-gradient(circle,transparent 2.6px,#000 2.9px) -4px -4px/8px 8px}
.a1-stamp::after{content:"";position:absolute;inset:6px;box-shadow:inset 0 0 0 .5px rgba(0,0,0,.12);pointer-events:none}
.a1-stamp img{position:relative;width:100%;height:100%;object-fit:cover;display:block}
.a1-rail{display:flex;gap:14px;overflow-x:auto;padding:4px 20px 8px;scroll-snap-type:x mandatory;scroll-padding:0 20px;scrollbar-width:none}
.a1-rail::-webkit-scrollbar{display:none}
.a1-rail>*{scroll-snap-align:start}
.a1-list{margin:0 20px;background:var(--a1-card,#231D17);border-radius:20px;overflow:hidden}
.a1-list.plain{background:transparent;border-radius:0;margin:0}
.a1-gt{margin:28px 36px 8px;color:var(--ink2);font-size:13px}
.a1-gf{margin:8px 36px 0;color:var(--ink3);font-size:13px;line-height:1.4}
.a1-row{display:flex;align-items:center;gap:14px;min-height:72px;padding:10px 16px;position:relative;cursor:pointer;transition:background .15s}
.a1-row.dn{min-height:56px}
.a1-row:active{background:var(--a1-press)}
.a1-row+.a1-row::before{content:"";position:absolute;top:0;right:0;left:86px;border-top:.5px solid var(--line)}
.a1-row.dn+.a1-row::before,.a1-row.dn+.a1-row.dn::before{left:60px}
.a1-list.plain .a1-row{padding:10px 20px}.a1-list.plain .a1-row+.a1-row::before{left:90px}
.a1-row .lm{width:56px;height:56px;border-radius:12px;object-fit:cover;flex:0 0 auto;background:var(--raised)}
.a1-row .lm.rd{border-radius:50%}
.a1-row .lm.wd{width:76px;height:56px}
.a1-row .li{width:30px;height:30px;border-radius:8px;display:grid;place-items:center;flex:0 0 auto;background:var(--t,#5A4E42);color:#fff}
.a1-row .li svg{width:18px;height:18px}
.a1-row.dn .a1-seal{--z:30px!important}
.a1-row .tx{flex:1;min-width:0}
.a1-row .tx b{display:block;font:600 17px/1.3 var(--sys);color:var(--ink);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.a1-row.dn .tx b{font-weight:400}
.a1-row .tx span{display:block;margin-top:3px;font-size:15px;line-height:1.3;color:var(--ink2);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.a1-row .v{color:var(--ink2);font-size:15px;white-space:nowrap;flex:0 0 auto}
.a1-row .cv{width:13px;height:13px;color:var(--ink3);opacity:.8;flex:0 0 auto}
.a1-row.ds .tx b{color:#FF6961}
.a1-badge{min-width:22px;height:22px;padding:0 7px;border-radius:11px;background:var(--accent);color:#fff;font:600 13px/22px var(--sys);text-align:center;flex:0 0 auto}
.a1-dot{display:inline-flex;align-items:center;gap:6px;font-size:13px;color:var(--ink2);white-space:nowrap}
.a1-dot i{width:7px;height:7px;border-radius:50%;background:var(--jade)}
.a1-dot.warn i{background:var(--warn)}.a1-dot.red i{background:var(--accent)}.a1-dot.off i{background:var(--ink3)}
.a1-stats{display:grid;gap:0;margin:0 20px}
.a1-stats.c2{grid-template-columns:1fr 1fr}.a1-stats.c3{grid-template-columns:1fr 1fr 1fr}.a1-stats.c4{grid-template-columns:repeat(4,1fr)}
.a1-stats>div{padding:4px 0;cursor:pointer}
.a1-stats b{display:block;font:700 28px/1.1 var(--sysd);font-variant-numeric:tabular-nums;color:var(--ink)}
.a1-stats b small{font:600 15px var(--sys);color:var(--ink2);margin-left:3px}
.a1-stats span{display:block;margin-top:4px;font-size:13px;color:var(--ink2)}
.a1-cta{height:54px!important;font:600 17px var(--sys)!important}
.a1-dock{position:sticky;bottom:0;z-index:5;padding:14px 20px calc(16px + env(safe-area-inset-bottom,0px));background:linear-gradient(rgba(21,17,13,0),var(--bg) 38%)}
.a1-cuv{display:flex;flex-direction:column;align-items:center;text-align:center;gap:8px;padding:56px 32px}
.a1-cuv .sy{color:var(--ink3);margin-bottom:6px}
.a1-cuv .sy svg{width:40px;height:40px}
.a1-cuv b{font:700 20px/1.25 var(--sysd);color:var(--ink)}
.a1-cuv p{margin:0;color:var(--ink2);font-size:15px;max-width:26ch}
.a1-cuv .btn{margin-top:12px;height:40px;padding:0 20px;width:auto}
.a1-kick{font:600 13px var(--sys);color:var(--ink2);letter-spacing:.2px}
.a1-pressable{cursor:pointer;transition:transform .2s var(--spring)}
.a1-pressable:active{transform:scale(.97)}
/* shell: the selected tab and the toast take the A tint while an R1 page is on top */
#phone.a1-top .ti.sel{color:#FF6F61}
#phone.a1-light-top .ti.sel{color:#B3202C}
@media (prefers-reduced-motion:reduce){.a1-seal.drop{animation:none}}
#phone.reduce-motion .a1-seal.drop{animation:none}
`;
  };
  let styleEl = null;
  A1.refresh = () => {
    if (typeof document === 'undefined') return;
    if (!styleEl) { styleEl = document.createElement('style'); styleEl.id = 'a1-skin-1219f'; document.head.appendChild(styleEl); }
    styleEl.textContent = build();
  };
  A1.refresh();
  // re-append after every page module has loaded so this sheet wins over lane styles injected later
  if (typeof document !== 'undefined') {
    const start = P.start;
    P.start = function () { A1.refresh(); document.head.appendChild(styleEl); return start.apply(this, arguments); };
    const phone = document.getElementById('phone'); const stack = document.getElementById('stack');
    if (phone && stack) new MutationObserver(() => {
      const tops = stack.querySelectorAll(':scope > .screen:not(.out)'); const top = tops[tops.length - 1]; if (!top) return;
      const light = A1.light.includes(top.dataset.page) || !!top.querySelector('.a1-light-mark');
      phone.classList.toggle('a1-top', A1.ids.includes(top.dataset.page) || light);
      phone.classList.toggle('a1-light-top', light);
    }).observe(stack, { childList: true });
  }
})(window.Proto);
