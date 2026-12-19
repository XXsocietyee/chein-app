/* R2 restyle kit (owner-1219f, handoff/PROTO-FULL-PASS-1219.md lane R2: topic-template, ticketing-a, ticketing-b).
   Loaded first among the R2 folders (ticketing-a/00-…). Everything here is scoped to R2 pages.

   Direction A · 朱印 (handoff/DESIGN-DIRECTION-1219.md §1, §3, §6), fixed appearance by role (OWNER-DECISIONS #12):
   player pages dark (paper #15110D, card #231D17, ink #F2EBDF, cinnabar #FF6F61, seal #B8281F),
   merchant pages light (paper #F5F0E6, card #FFFDF8, ink #1F1A15, cinnabar #B3202C).

   How a page opts in: every R2 page's render output is prefixed with <i class="r2-mark" data-s="dark|light">, so CSS
   scopes with .screen:has(>.r2-mark) and the phone-level parts (status bar, sheets) with .phone:has(… top screen …).

   P.r2 — shared parts (each from its §7 source; NATIVE-RULES §2 equivalent in brackets):
     T(zh,en)                         copy in both languages
     seal(g,{z,rot,off})              A signature seal (content layer, custom drawn — H/C pages only)
     stamp(img,{w,h,cls})             perforated stamp cover (A imagery rule: 7 pt paper border, perforated edge)
     hero(o)                          stamp cover + kicker + serif moment title + one line + seal  [content, H]
     dot(c,word)                      status dot + word (kobra · Badge)                           [Label + circle.fill]
     sec(title, trailing)             section header (title2 bold), optional trailing link        [Section header]
     list(rows) / row(o)              inset-grouped list, 64–72 pt rows (kobra · Item, affectui · Card) [List .insetGrouped]
     kv(pairs)                        LabeledContent rows                                         [LabeledContent]
     stats(items,{cols})              value + label grid (affectui · Stat Card)                   [Grid of Text]
     bar(v,max)                       one progress bar (boardui · Agent progress)                 [ProgressView .linear]
     seals(done,n,glyphs)             progress as seals (A signature: n ≤ 8)                      [content, H]
     cta(primary, secondary)          bottom action in the safe-area inset (glass dock)           [.safeAreaInset + .glassProminent]
     empty(o) / error(o) / skeleton(k)  ContentUnavailableView / .redacted skeleton (affectui · Empty State, Skeleton)
     note(text, title)                ⓘ row that opens the policy text in a sheet (DESIGN-STANDARD §1: rules behind ⓘ)
     wrap(id, fn)                     wrap a page's render(ctx) → html (fn(html, ctx, orig))
   P.parents — parent table for lane N (each R2 page → its real presenting page). */
(function (P) {
  'use strict';
  const esc = P.esc;
  const at = P.ui.attrs;
  const I = (n, s) => P.icon(n, s);
  const T = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh);
  const R2 = (P.r2 = P.r2 || {});
  R2.T = T;

  /* ---------- which pages belong to R2, and their appearance ---------- */
  R2.ids = ['activity-detail', 'official-detail', 'checkout', 'checkout-success', 'participant-pick', 'market', 'market-pass', 'market-pass-order',
    'market-membership', 'market-library', 'market-gift', 'pass-reveal', 'official-inbox', 'official-mine', 'official-organizer', 'participation-list',
    'participation-detail', 'invoice-list', 'invoice-apply', 'invoice-detail', 'invoice-titles', 'invoice-title-edit', 'order-list', 'order-detail', 'refund',
    'ticket-wallet', 'ticket-detail', 'coupon-wallet', 'coupon-detail', 'points-history', 'withdraw-history', 'withdraw-apply', 'published-coupons',
    'station-reveal', 'ar-reveal', 'game-import', 'my-templates', 'my-projects', 'project-detail', 'info-guide', 'info-detail', 'earnings', 'income-detail',
    'earnings-analysis', 'publish-template', 'template-editor', 'publish-activity', 'publishkit', 'publish-topic', 'project-edit', 'publish-map',
    'template-detail', 'topic-preview', 'topic-template-detail', 'template-shelf', 'topic-detail', 'topic-tickets', 'topic-pricing', 'topic-pricing-partner',
    'topic-merchant-info', 'topic-merchant-apply'];
  // merchant side = always light (owner 12-19 #12). published-coupons is light only in its merchant states.
  R2.merchant = { 'topic-merchant-info': 1, 'topic-merchant-apply': 1, 'topic-pricing': 1, 'topic-pricing-partner': 1 };
  R2.scheme = (id, state) => (R2.merchant[id] || (id === 'published-coupons' && /merchant/.test(state || '')) ? 'light' : 'dark');

  /* ---------- parent table (lane N consumes P.parents; R2 fills its own pages) ---------- */
  P.parents = P.parents || {};
  const PARENTS = {
    'topic-detail': 'home', 'topic-tickets': 'topic-detail', 'checkout': 'topic-detail', 'participant-pick': 'checkout', 'checkout-success': 'checkout',
    'activity-detail': 'club-detail', 'official-detail': 'home', 'official-inbox': 'me', 'official-mine': 'me', 'official-organizer': 'official-mine',
    'participation-list': 'me', 'participation-detail': 'participation-list',
    'order-list': 'me', 'order-detail': 'order-list', 'refund': 'order-detail',
    'invoice-list': 'order-list', 'invoice-apply': 'invoice-list', 'invoice-detail': 'invoice-list', 'invoice-titles': 'invoice-list', 'invoice-title-edit': 'invoice-titles',
    'ticket-wallet': 'me', 'ticket-detail': 'ticket-wallet', 'coupon-wallet': 'me', 'coupon-detail': 'coupon-wallet', 'published-coupons': 'me',
    'points-history': 'me', 'earnings': 'me', 'income-detail': 'earnings', 'earnings-analysis': 'earnings', 'withdraw-apply': 'earnings', 'withdraw-history': 'withdraw-apply',
    'my-projects': 'me', 'project-detail': 'my-projects', 'project-edit': 'project-detail', 'topic-pricing': 'project-detail', 'topic-pricing-partner': 'topic-pricing',
    'topic-merchant-info': 'me', 'topic-merchant-apply': 'topic-merchant-info',
    'my-templates': 'template', 'template-shelf': 'template', 'template-detail': 'template-shelf', 'topic-preview': 'template-shelf', 'topic-template-detail': 'template-shelf',
    'publishkit': 'template', 'publish-topic': 'template', 'publish-map': 'publish-topic', 'publish-template': 'template', 'template-editor': 'publish-template',
    'publish-activity': 'template', 'game-import': 'template', 'station-reveal': 'template-editor', 'ar-reveal': 'roam',
    'info-guide': 'template', 'info-detail': 'info-guide',
    'market': 'me', 'market-pass': 'market', 'market-pass-order': 'market-pass', 'market-membership': 'market', 'market-library': 'market', 'market-gift': 'market', 'pass-reveal': 'market-pass',
  };
  Object.keys(PARENTS).forEach((k) => { if (!P.parents[k]) P.parents[k] = PARENTS[k]; });

  /* ---------- shared parts ---------- */
  R2.seal = (g, o) => { const x = o || {}; return `<span class="r2-seal${x.off ? ' off' : ''}${x.cls ? ' ' + x.cls : ''}" style="--z:${x.z || 26}px;--r:${x.rot || 0}deg" aria-hidden="true"><i>${esc(g)}</i></span>`; };
  R2.stamp = (img, o) => { const x = o || {}; return `<span class="r2-stamp${x.cls ? ' ' + x.cls : ''}" style="${x.w ? `--w:${x.w}px;` : ''}${x.h ? `--h:${x.h}px;` : ''}"><img src="${esc(img)}" alt="${esc(x.alt || '')}"></span>`; };
  R2.hero = (o) => `<header class="r2-hero">
      <div class="r2-hero-art">${R2.stamp(o.img, { cls: 'big', alt: o.title })}${o.seal ? R2.seal(o.seal, { z: 54, rot: -7, cls: 'r2-hero-seal' }) : ''}</div>
      ${o.kicker ? `<span class="r2-kick">${o.kicker}</span>` : ''}
      <h1 class="r2-moment" data-hero-title>${esc(o.title)}</h1>
      ${o.sub ? `<p class="r2-hero-sub">${o.sub}</p>` : ''}
      ${o.meta ? `<div class="r2-hero-meta">${o.meta}</div>` : ''}
    </header>`;
  R2.dot = (c, word, o) => `<span class="r2-dot${o && o.live ? ' live' : ''}" style="--c:${c}"><i></i>${esc(word)}</span>`;
  R2.C = { ok: 'var(--r2-jade)', warn: '#FF9F0A', bad: 'var(--r2-red)', idle: 'var(--r2-ink3)', accent: 'var(--r2-accent)', live: '#30D158' };
  R2.sec = (title, trail) => `<div class="r2-sec"><h2>${esc(title)}</h2>${trail ? `<span class="r2-sec-r">${trail}</span>` : ''}</div>`;
  R2.row = (o) => {
    const lead = o.img ? `<img class="r2-lead img" src="${esc(o.img)}" alt="">` : o.seal ? R2.seal(o.seal, { z: 40, rot: o.rot || 0, cls: 'r2-lead' }) : o.icon ? `<span class="r2-lead ic"${o.tint ? ` style="--t:${o.tint}"` : ''}>${I(o.icon, 20)}</span>` : '';
    const act = o.on ? at(o.on) : '';
    const tag = o.on ? 'button type="button"' : 'div';
    const trail = o.value != null ? `<span class="r2-val">${o.value}</span>` : '';
    return `<${tag} class="r2-row${o.cls ? ' ' + o.cls : ''}${o.on ? ' tap' : ''}"${act}${o.aria ? ` aria-label="${esc(o.aria)}"` : ''}>${lead}<span class="r2-rt"><b>${o.title}</b>${o.sub ? `<span>${o.sub}</span>` : ''}</span>${trail}${o.on && o.chev !== false ? `<span class="r2-chev">${I('chev', 14)}</span>` : ''}</${o.on ? 'button' : 'div'}>`;
  };
  R2.list = (rows, o) => `<div class="r2-list${o && o.cls ? ' ' + o.cls : ''}">${rows.map((r) => (typeof r === 'string' ? r : R2.row(r))).join('')}</div>`;
  R2.kv = (pairs, o) => `<div class="r2-list r2-kv${o && o.cls ? ' ' + o.cls : ''}">${pairs.filter(Boolean).map((p) => `<div class="r2-kvr"${p[2] ? at(p[2]) + ' role="button" tabindex="0"' : ''}><span>${esc(p[0])}</span><b>${p[1]}</b>${p[2] ? `<span class="r2-chev">${I('chev', 13)}</span>` : ''}</div>`).join('')}</div>`;
  R2.stats = (items, o) => `<div class="r2-stats" style="--cols:${(o && o.cols) || items.length}">${items.map((s) => `<div class="r2-stat"${s.on ? at(s.on) + ' role="button" tabindex="0"' : ''}><b>${P.c7 && !s.raw ? P.c7.roll(s.v) : s.v}${s.unit ? `<small>${esc(s.unit)}</small>` : ''}</b><span>${esc(s.l)}</span></div>`).join('')}</div>`;
  R2.bar = (v, max, o) => `<span class="r2-bar${o && o.cls ? ' ' + o.cls : ''}" role="progressbar" aria-valuenow="${v}" aria-valuemax="${max}"><i style="--w:${Math.max(0, Math.min(1, v / max)) * 100}%"></i></span>`;
  R2.seals = (done, n, glyphs, o) => `<div class="r2-seals${o && o.cls ? ' ' + o.cls : ''}" role="img" aria-label="${done}/${n}">${Array.from({ length: n }, (_, i) => R2.seal((glyphs && glyphs[i]) || String(i + 1), { z: (o && o.z) || 30, off: i >= done, rot: [-5, 3, -2, 6, -4, 2, -6, 4][i % 8] })).join('')}</div>`;
  R2.cta = (primary, secondary) => `<div class="r2-cta">${secondary || ''}${primary || ''}</div>`;
  R2.btn = (label, on, o) => `<button class="r2-btn${o && o.kind ? ' ' + o.kind : ' primary'}"${on ? at(on) : ''}${o && o.disabled ? ' disabled' : ''}>${o && o.icon ? I(o.icon, 18) : ''}${esc(label)}</button>`;
  R2.empty = (o) => `<div class="r2-cuv"><span class="r2-cuv-ic">${o.seal ? R2.seal(o.seal, { z: 56, off: true }) : I(o.icon || 'info', 44)}</span><b>${esc(o.title)}</b>${o.sub ? `<span>${esc(o.sub)}</span>` : ''}${o.action ? R2.btn(o.action[0], o.action[1], { kind: 'tinted' }) : ''}</div>`;
  R2.error = (o) => R2.empty(Object.assign({ icon: 'wifioff', title: T('加载失败', 'Couldn’t load'), sub: T('检查网络后重试', 'Check your connection and try again'), action: [T('重试', 'Try again'), { state: 'normal' }] }, o || {}));
  R2.signedOut = () => R2.empty({ icon: 'person', title: T('登录后查看', 'Sign in to continue'), action: [T('登录', 'Sign in'), { push: 'login' }] });
  R2.noPerm = (t) => R2.empty({ icon: 'lock', title: t || T('没有权限', 'No access'), sub: T('请联系管理员开通', 'Ask an admin for access') });
  R2.skeleton = (k) => {
    const r = '<div class="r2-sk-row"><i class="r2-sk sq"></i><span><i class="r2-sk l1"></i><i class="r2-sk l2"></i></span></div>';
    if (k === 'detail') return `<div class="r2-skel" aria-busy="true"><i class="r2-sk hero"></i><i class="r2-sk t"></i><i class="r2-sk l2"></i><div class="r2-list">${r + r + r}</div></div>`;
    if (k === 'cards') return `<div class="r2-skel" aria-busy="true"><i class="r2-sk card"></i><i class="r2-sk card"></i></div>`;
    return `<div class="r2-skel" aria-busy="true"><div class="r2-list">${r + r + r + r + r}</div></div>`;
  };
  R2.note = (text, title) => `<button class="r2-note" data-sheet="r2-note" data-r2-note="${esc(text)}" data-r2-title="${esc(title || T('说明', 'Details'))}">${I('info', 16)}<span>${esc(title || T('规则与说明', 'Rules and details'))}</span></button>`;
  let noteNow = { t: '', h: '' };
  document.addEventListener('click', (e) => { const b = e.target.closest && e.target.closest('[data-r2-note]'); if (b) noteNow = { t: b.dataset.r2Note, h: b.dataset.r2Title }; }, true);
  P.sheets = P.sheets || {};
  P.sheets['r2-note'] = () => `<h4>${esc(noteNow.h)}</h4><div class="r2-note-body">${esc(noteNow.t).replace(/\n/g, '<br>')}</div>`;

  /* ---------- wrapping (after every page module has loaded) ---------- */
  const wraps = [];
  R2.wrap = (id, fn) => wraps.push([id, fn]);
  const mark = (id, st) => `<i class="r2-mark" data-s="${R2.scheme(id, st)}" data-p="${esc(id)}" hidden></i>`;
  function install() {
    wraps.forEach(([id, fn]) => {
      const d = P.pages[id]; if (!d) return;
      const r0 = d.render;
      d.render = function (ctx) { const h0 = r0.call(this, ctx); try { const h = fn(h0, ctx, r0.bind(this)); return h == null ? h0 : h; } catch (e) { console.error('r2', id, e); return h0; } };
    });
    R2.ids.forEach((id) => {
      const d = P.pages[id]; if (!d || d.__r2) return; d.__r2 = true;
      const r0 = d.render;
      d.render = function (ctx) { const h = r0.call(this, ctx); return typeof h === 'string' ? mark(id, ctx.state) + h : h; };
    });
  }
  const s0 = P.start;
  P.start = function () { install(); return s0.apply(this, arguments); };

  /* ---------- styles ---------- */
  const S = (sel) => R2.ids.length && sel; // keep lint quiet
  S(1);
  const css = `
@font-face{font-family:"R2 Serif";src:url(assets/design-direction/dd-serif.woff2) format("woff2");font-weight:900;font-display:swap}
.screen:has(>.r2-mark){
  --r2-paper:#15110D;--r2-card:#231D17;--r2-raised:#2E261F;--r2-ink:#F2EBDF;--r2-ink2:#B3A797;--r2-ink3:#9A8E7F;--r2-line:rgba(242,235,223,.10);
  --r2-accent:#FF6F61;--r2-seal:#B8281F;--r2-on-seal:#FFF3EA;--r2-jade:#5FC2A4;--r2-gold:#D9B54A;--r2-red:#FF6961;--r2-btn:#F2EBDF;--r2-on-btn:#15110D;
  --r2-serif:"R2 Serif","Songti SC","Noto Serif SC","Source Han Serif SC",serif;
  --bg:var(--r2-paper);--surface:var(--r2-paper);--surface2:var(--r2-card);--elev:var(--r2-card);--raised:var(--r2-raised);--strong:#4A3F34;
  --ink:var(--r2-ink);--ink2:var(--r2-ink2);--ink3:var(--r2-ink3);--ph:var(--r2-ink3);--line:var(--r2-line);--link:var(--r2-accent);
  background:var(--r2-paper)!important;color:var(--r2-ink);color-scheme:dark}
.screen:has(>.r2-mark[data-s=light]){
  --r2-paper:#F5F0E6;--r2-card:#FFFDF8;--r2-raised:#EFE8DB;--r2-ink:#1F1A15;--r2-ink2:#6A5F53;--r2-ink3:#7A6F62;--r2-line:rgba(31,26,21,.12);
  --r2-accent:#B3202C;--r2-seal:#B3202C;--r2-on-seal:#FFF7EE;--r2-jade:#1F6E5A;--r2-gold:#7A5E0E;--r2-red:#C4282F;--r2-btn:#1F1A15;--r2-on-btn:#FFFDF8;
  --strong:#D8CFC0;color-scheme:light}
/* paper grain: one quiet fixed layer, content only */
.screen:has(>.r2-mark)>.amb{opacity:.0}
.screen:has(>.r2-mark)>.nav .t{color:var(--r2-ink)}
.screen:has(>.r2-mark)>.lt{color:var(--r2-ink);margin-left:20px}
.screen:has(>.r2-mark[data-s=light]) .glass-btn{background:rgba(255,253,248,.72);color:var(--r2-ink);border-color:rgba(31,26,21,.10)}
.screen:has(>.r2-mark[data-s=light]) .glass-btn.plain{background:transparent}
.screen:has(>.r2-mark).scrolled>.nav::before{background:linear-gradient(var(--r2-paper) 55%,color-mix(in srgb,var(--r2-paper) 0%,transparent))!important;backdrop-filter:none!important}
/* system parts re-toned (they stay system parts) */
.screen:has(>.r2-mark) .group{background:var(--r2-card)!important;margin-left:20px!important;margin-right:20px!important}
.screen:has(>.r2-mark) .group-title{margin-left:24px!important;color:var(--r2-ink2)!important}
.screen:has(>.r2-mark) .group-foot{margin-left:24px!important;margin-right:24px!important;color:var(--r2-ink3)!important}
.screen:has(>.r2-mark) .cell .ic{background:color-mix(in srgb,var(--r2-ink) 8%,transparent)!important;color:var(--r2-ink)}
.screen:has(>.r2-mark) .cell .tx span,.screen:has(>.r2-mark) .cell .val{color:var(--r2-ink2)!important}
.screen:has(>.r2-mark) .card{background:var(--r2-card)}
.screen:has(>.r2-mark) .seg{background:color-mix(in srgb,var(--r2-ink) 9%,transparent)!important;margin-left:20px;margin-right:20px}
.screen:has(>.r2-mark) .seg .thumb{background:var(--r2-btn)!important}
.screen:has(>.r2-mark) .seg button.sel{color:var(--r2-on-btn)!important}
.screen:has(>.r2-mark) .chips button{background:color-mix(in srgb,var(--r2-ink) 7%,transparent);border-color:var(--r2-line);color:var(--r2-ink)}
.screen:has(>.r2-mark) .chips button.sel{background:var(--r2-btn);color:var(--r2-on-btn)}
.screen:has(>.r2-mark) .btn.primary{background:var(--r2-btn)!important;color:var(--r2-on-btn)!important}
.screen:has(>.r2-mark) .btn.secondary,.screen:has(>.r2-mark) .btn.line{background:color-mix(in srgb,var(--r2-ink) 8%,transparent)!important;color:var(--r2-ink)!important;border-color:var(--r2-line)!important}
.screen:has(>.r2-mark) .toggle.on,.screen:has(>.r2-mark) .toggle[aria-checked=true]{--on:#30D158}
.screen:has(>.r2-mark) .c7-stats.tiles .c7-stat,.screen:has(>.r2-mark) .c7-tk,.screen:has(>.r2-mark) .c7-tl.card,.screen:has(>.r2-mark) .c7-list{background:var(--r2-card)}
.screen:has(>.r2-mark) .c7-avs{--rim:var(--r2-paper)!important}
.screen:has(>.r2-mark) .state-box{background:transparent!important}
.screen:has(>.r2-mark) .sk,.screen:has(>.r2-mark) .r2-sk{background:color-mix(in srgb,var(--r2-ink) 8%,transparent)}
.screen:has(>.r2-mark) .dock-legal{background:linear-gradient(color-mix(in srgb,var(--r2-paper) 0%,transparent),var(--r2-paper) 38%)!important}
/* ---- R2 parts ---- */
.r2-moment{font:900 32px/1.12 var(--r2-serif);letter-spacing:.5px;margin:0;color:var(--r2-ink)}
.r2-kick{display:block;font:600 13px var(--sys);color:var(--r2-ink2);margin:0 0 6px;letter-spacing:.2px}
.r2-seal{width:var(--z);height:var(--z);border-radius:calc(var(--z) * .12);background:var(--r2-seal);color:var(--r2-on-seal);display:inline-flex;align-items:center;justify-content:center;transform:rotate(var(--r));position:relative;flex:0 0 auto}
.r2-seal::after{content:"";position:absolute;inset:calc(var(--z) * .08);border:1px solid currentColor;border-radius:2px;opacity:.55}
.r2-seal i{font:900 calc(var(--z) * .54)/1 var(--r2-serif);font-style:normal}
.r2-seal.off{background:transparent;color:var(--r2-ink3);box-shadow:inset 0 0 0 1.2px var(--r2-ink3)}
.r2-seal.off::after{border-style:dashed;opacity:.35}
.r2-seal.stamp-in{animation:r2-stamp .52s cubic-bezier(.3,1.5,.5,1) both}
@keyframes r2-stamp{0%{transform:scale(1.6) rotate(var(--r));opacity:0}60%{opacity:1}100%{transform:scale(1) rotate(var(--r))}}
.r2-stamp{--w:100%;--h:auto;display:block;width:var(--w);padding:9px;background:#F5F0E6;position:relative;filter:drop-shadow(0 8px 18px rgba(0,0,0,.28));
  -webkit-mask:linear-gradient(#000 0 0) center/calc(100% - 10px) calc(100% - 10px) no-repeat,radial-gradient(circle 3.6px at 5px 5px,#0000 96%,#000) -5px -5px/10px 10px;
  mask:linear-gradient(#000 0 0) center/calc(100% - 10px) calc(100% - 10px) no-repeat,radial-gradient(circle 3.6px at 5px 5px,#0000 96%,#000) -5px -5px/10px 10px}
.r2-stamp img{display:block;width:100%;height:var(--h);aspect-ratio:4/3;object-fit:cover}
.r2-stamp.big img{aspect-ratio:5/4}
.r2-stamp.sq img{aspect-ratio:1}
.r2-hero{padding:4px 20px 0;position:relative}
.r2-hero-art{position:relative;margin:0 6px 22px}
.r2-hero-seal{position:absolute!important;right:-6px;bottom:-18px;box-shadow:0 6px 16px rgba(0,0,0,.35)}
.r2-hero-sub{margin:10px 0 0;font:400 15px/1.45 var(--sys);color:var(--r2-ink2)}
.r2-hero-meta{display:flex;flex-wrap:wrap;gap:8px 16px;margin-top:14px;font:500 15px var(--sys);color:var(--r2-ink)}
.r2-hero-meta>span{display:inline-flex;align-items:center;gap:6px}
.r2-hero-meta svg{color:var(--r2-ink2)}
.r2-sec{display:flex;align-items:baseline;justify-content:space-between;gap:12px;margin:30px 20px 12px}
.r2-sec h2{margin:0;font:700 22px/1.2 var(--sysd);color:var(--r2-ink)}
.r2-sec-r{font:500 15px var(--sys);color:var(--r2-accent);cursor:pointer;white-space:nowrap}
.r2-sec-r button{all:unset;cursor:pointer}
.r2-list{margin:0 20px;background:var(--r2-card);border-radius:22px;overflow:hidden}
.r2-row{all:unset;box-sizing:border-box;display:flex;align-items:center;gap:14px;width:100%;min-height:68px;padding:12px 16px;position:relative;cursor:default;color:var(--r2-ink)}
.r2-row.tap{cursor:pointer}
.r2-row.tap:active{background:color-mix(in srgb,var(--r2-ink) 6%,transparent)}
.r2-row+.r2-row::before{content:"";position:absolute;top:0;left:var(--sep,16px);right:0;border-top:.5px solid var(--r2-line)}
.r2-row:has(>.r2-lead)+.r2-row:has(>.r2-lead)::before{--sep:70px}
.r2-lead{flex:0 0 auto}
.r2-lead.img{width:44px;height:44px;border-radius:10px;object-fit:cover}
.r2-lead.ic{width:40px;height:40px;border-radius:12px;display:grid;place-items:center;background:color-mix(in srgb,var(--t,var(--r2-ink)) 16%,transparent);color:var(--t,var(--r2-ink))}
.r2-rt{flex:1;min-width:0;display:flex;flex-direction:column;gap:3px}
.r2-rt b{font:500 17px/1.3 var(--sys)}
.r2-rt>span{font:400 15px/1.35 var(--sys);color:var(--r2-ink2)}
.r2-val{font:400 15px var(--sys);color:var(--r2-ink2);text-align:right;white-space:nowrap;display:inline-flex;align-items:center;gap:6px}
.r2-val b{font:600 17px var(--sys);color:var(--r2-ink);font-variant-numeric:tabular-nums}
.r2-chev{color:var(--r2-ink3);display:inline-flex;flex:0 0 auto}
.r2-kv .r2-kvr{display:flex;align-items:center;gap:12px;min-height:52px;padding:10px 16px;position:relative}
.r2-kv .r2-kvr+.r2-kvr::before{content:"";position:absolute;top:0;left:16px;right:0;border-top:.5px solid var(--r2-line)}
.r2-kv .r2-kvr>span:first-child{flex:0 0 auto;font:400 17px var(--sys);color:var(--r2-ink)}
.r2-kv .r2-kvr>b{flex:1;min-width:0;text-align:right;font:400 17px var(--sys);color:var(--r2-ink2);font-variant-numeric:tabular-nums;overflow-wrap:anywhere}
.r2-kv .r2-kvr[role=button]{cursor:pointer}
.r2-stats{display:grid;grid-template-columns:repeat(var(--cols),minmax(0,1fr));gap:18px 12px;margin:0 20px}
.r2-stat{display:flex;flex-direction:column;gap:4px;min-width:0}
.r2-stat[role=button]{cursor:pointer}
.r2-stat b{font:700 30px/1.05 var(--sysd);font-variant-numeric:tabular-nums;color:var(--r2-ink);white-space:nowrap}
.r2-stat b small{font:600 15px var(--sys);color:var(--r2-ink2);margin-left:2px}
.r2-stat>span{font:400 13px var(--sys);color:var(--r2-ink2)}
.r2-bar{display:block;height:6px;border-radius:3px;background:color-mix(in srgb,var(--r2-ink) 12%,transparent);overflow:hidden}
.r2-bar i{display:block;height:100%;width:var(--w);border-radius:3px;background:var(--r2-accent);transition:width .45s cubic-bezier(.32,1.28,.52,1)}
.r2-seals{display:flex;gap:8px;flex-wrap:wrap}
.r2-dot{display:inline-flex;align-items:center;gap:6px;font:500 13px var(--sys);color:var(--r2-ink2);white-space:nowrap}
.r2-dot i{width:7px;height:7px;border-radius:50%;background:var(--c);flex:0 0 auto}
.r2-dot.live i{box-shadow:0 0 0 3px color-mix(in srgb,var(--c) 30%,transparent)}
.r2-cta{position:sticky;bottom:0;z-index:15;display:flex;gap:10px;padding:14px 20px calc(16px + env(safe-area-inset-bottom,0px) + 18px);margin-top:28px;background:linear-gradient(color-mix(in srgb,var(--r2-paper) 0%,transparent),var(--r2-paper) 36%)}
.r2-cta>*{flex:1}
.screen:has(>.r2-mark):has(>.r2-cta){display:flex;flex-direction:column}
.screen:has(>.r2-mark):has(>.r2-cta)>*{flex-shrink:0}
.screen:has(>.r2-mark)>.r2-cta{margin-top:auto}
.screen:has(>.r2-mark) .seg.cyt-fill button.sel{color:var(--r2-ink)!important}
.r2-btn{border:0;height:52px;border-radius:26px;padding:0 20px;font:600 17px var(--sys);display:inline-flex;align-items:center;justify-content:center;gap:8px;cursor:pointer;transition:transform .18s var(--spring),opacity .2s;white-space:nowrap}
.r2-btn:active{transform:scale(.96)}
.r2-btn.primary{background:var(--r2-btn);color:var(--r2-on-btn)}
.r2-btn.glass{background:color-mix(in srgb,var(--r2-ink) 10%,transparent);color:var(--r2-ink);backdrop-filter:blur(18px) saturate(160%);-webkit-backdrop-filter:blur(18px) saturate(160%);flex:0 0 auto;min-width:52px}
.r2-btn.tinted{background:color-mix(in srgb,var(--r2-accent) 16%,transparent);color:var(--r2-accent);height:44px;font-size:15px}
.r2-btn.plain{background:none;color:var(--r2-accent);height:44px}
.r2-btn[disabled]{opacity:.4;pointer-events:none}
.r2-cuv{display:flex;flex-direction:column;align-items:center;text-align:center;gap:8px;padding:72px 32px 40px;color:var(--r2-ink)}
.r2-cuv-ic{color:var(--r2-ink3);margin-bottom:8px}
.r2-cuv b{font:700 22px var(--sysd)}
.r2-cuv>span:not(.r2-cuv-ic){font:400 15px/1.4 var(--sys);color:var(--r2-ink2);max-width:280px}
.r2-cuv .r2-btn{margin-top:14px}
.r2-skel{padding:8px 0 0}
.r2-sk{display:block;border-radius:8px;background:color-mix(in srgb,var(--r2-ink) 8%,transparent);animation:r2-sk 1.4s ease-in-out infinite}
.r2-sk.hero{height:260px;margin:0 26px 22px;border-radius:4px}.r2-sk.t{height:30px;width:60%;margin:0 20px 12px}.r2-sk.card{height:150px;margin:0 20px 14px;border-radius:22px}
.r2-sk-row{display:flex;gap:14px;align-items:center;padding:14px 16px}.r2-sk-row>span{flex:1;display:flex;flex-direction:column;gap:8px}
.r2-sk.sq{width:44px;height:44px;border-radius:10px}.r2-sk.l1{height:14px;width:62%}.r2-sk.l2{height:12px;width:40%;margin-left:20px}.r2-sk-row .r2-sk.l2{margin:0}
@keyframes r2-sk{50%{opacity:.45}}
.r2-note{all:unset;box-sizing:border-box;display:flex;align-items:center;gap:8px;margin:14px 20px 0;padding:6px 0;font:400 15px var(--sys);color:var(--r2-ink2);cursor:pointer}
.r2-note svg{color:var(--r2-ink3)}
.r2-note-body{font:400 15px/1.55 var(--sys);color:var(--ink2);padding:0 20px 24px}
.r2-pad{height:28px}
.reduce-motion .r2-seal.stamp-in,.reduce-motion .r2-sk{animation:none}
@media (prefers-reduced-motion: reduce){.r2-seal.stamp-in,.r2-sk{animation:none}}
/* merchant light: status bar + sheets follow the top page's scheme */
.phone:has(.stack>.screen:last-child>.r2-mark[data-s=light]){background:#F5F0E6}
.phone:has(.stack>.screen:last-child>.r2-mark[data-s=light]) .status{color:#1F1A15}
.phone:has(.stack>.screen:last-child>.r2-mark[data-s=light]) .status svg path,.phone:has(.stack>.screen:last-child>.r2-mark[data-s=light]) .status svg rect{fill:#1F1A15;stroke:#1F1A15}
.phone:has(.stack>.screen:last-child>.r2-mark[data-s=light]) .island{background:#000}
.phone:has(.stack>.screen:last-child>.r2-mark) .sheet{--elev:#231D17;--raised:#2E261F;--ink:#F2EBDF;--ink2:#B3A797;--ink3:#9A8E7F;--line:rgba(242,235,223,.10);--link:#FF6F61}
.phone:has(.stack>.screen:last-child>.r2-mark[data-s=light]) .sheet{--elev:#FFFDF8;--raised:#EFE8DB;--ink:#1F1A15;--ink2:#6A5F53;--ink3:#7A6F62;--line:rgba(31,26,21,.12);--link:#B3202C;color:#1F1A15;background:#F5F0E6!important;color-scheme:light}
`;
  if (!document.getElementById('r2-1219f-css')) { const st = document.createElement('style'); st.id = 'r2-1219f-css'; st.textContent = css; document.head.appendChild(st); }
})(window.Proto);
