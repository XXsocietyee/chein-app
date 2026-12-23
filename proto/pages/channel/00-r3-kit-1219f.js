/* R3 · full restyle lane (owner round 4, 12-19f) — clubs-a, clubs-b, zz-bets-clubs, channel.
   handoff/PROTO-FULL-PASS-1219.md (R3), NATIVE-RULES §0–§4 (owner override: player side always DARK, merchant side always
   LIGHT), DESIGN-STANDARD-1219 §1–§7, DESIGN-DIRECTION-1219 direction A · 朱印 (tokens, type, motion).

   Loads first in the lane (pages/channel/00-…, after core). It does three things:
   1. Direction A tokens on every R3 screen: warm paper dark for player pages, warm paper light for merchant pages
      (club director / operator tools). Scoped by `.screen[data-page]` and by `.phone:has(top screen)` so sheets,
      dialogs and the status bar over a merchant page are light too. Pages of other lanes are untouched.
   2. NRC / Strava spacing for R3 screens: 20 pt side margins, 28–32 pt section gaps, 64–72 pt rows.
   3. Shared parts (P.r3.*), each named after its §7 source:
      P.r3.sec(title, o)        section header (.title2 22 bold) + optional trailing link        NRC section header
      P.r3.hero(v, unit, label) one focal number per screen (.largeTitle scaled)                 NRC run summary · affectui Stat Card
      P.r3.seal(glyph, o)       cinnabar square seal — direction A signature                     DESIGN-DIRECTION A
      P.r3.seals(done, n, o)    progress as a row of seals (team progress n/8)                   A · bencho Progress ticks
      P.r3.kv(rows, o)          inset-grouped LabeledContent rows (key left, value right)       iOS Form · kobra Item
      P.r3.dot(tone, word)      status = dot + word                                             kobra Badge (dot + word)
      P.r3.person(o)            avatar + name + one line, whole row tappable → profile          Telegram row · bencho Avatar
   Colours are tokens (var(--…)) so the same markup works light and dark. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const r3 = (P.r3 = P.r3 || {});

  /* ---- who is light (merchant / club-operator side) and who is dark (player side) ---- */
  /* owner-1219g (FORMS-REVOLUT-1219 §1): one palette — club operator pages (director, workbench, create, edit …) are
     player side and use the same dark tokens as 首页 / 设置. Only true merchant pages stay light (other lanes' lists).
     LIGHT keeps a sentinel id so the :is() selectors built from it stay valid. */
  r3.LIGHT = ['__fk-none__'];
  r3.OPERATOR = ['club-director', 'club-live-board', 'club-workbench', 'club-checkin', 'club-customers', 'club-customer-detail', 'club-settlement', 'club-payout', 'club-event-ops', 'club-governance', 'club-enroll', 'club-join-requests', 'club-roles', 'club-group-code', 'club-notify', 'club-transfer', 'club-ai-plan', 'club-edit', 'club-create', 'club-apply', 'club-badges', 'club-topic-detail', 'club-topic-story'];
  r3.DARK = r3.OPERATOR.concat(['club-detail', 'club-members', 'club-mine', 'club-calendar', 'club-event', 'meetup-checkin', 'pickup-teams',
    'team-create', 'team-detail', 'team-join', 'my-teams',
    'im-list', 'im-chat', 'im-new', 'channel-chat', 'channel-create', 'channel-info', 'friend-profile', 'post-detail', 'post-compose',
    'blocked-users', 'social-privacy', 'dc-events', 'dc-event', 'dc-calendar', 'dc-event-create', 'dc-channel-create',
    'dc-category-create', 'dc-channel-settings', 'dc-server-create', 'dc-join', 'dc-search', 'dc-notify', 'dc-roles',
    'dc-server-profile', 'dc-role-edit']);
  r3.isLight = (id) => r3.LIGHT.indexOf(id) >= 0;
  r3.mine = (id) => r3.isLight(id) || r3.DARK.indexOf(id) >= 0;

  const sel = (ids) => ids.map((i) => `[data-page="${i}"]`).join(',');
  const SL = `.screen:is(${sel(r3.LIGHT)})`; // merchant screens
  const SD = `.screen:is(${sel(r3.DARK)})`; // player screens
  const SA = `.screen:is(${sel(r3.LIGHT.concat(r3.DARK))})`;
  const TOP = (s) => `${s.replace(/\)$/, '')}):not(.under):not(.leave)`;
  const PL = `.phone:has(${TOP(SL)})`; // phone while a merchant screen is on top (sheets, dialogs, status bar)
  const PD = `.phone:has(${TOP(SD)})`;

  /* Direction A · 朱印 tokens (DESIGN-DIRECTION-1219 §3, A table). ink3 is a caption colour checked ≥ 4.5:1 on paper/card. */
  const A_DARK = '--bg:#15110D;--surface:#15110D;--surface2:#1B1611;--elev:#231D17;--raised:#2E2620;--strong:#3A3129;--ink:#F2EBDF;--ink2:#B3A797;--ink3:#9C9081;--ph:#8C8071;--line:rgba(242,235,223,.10);--link:#FF6F61;--green:#5FC2A4;--red:#FF6961;--orange:#E9A23B;--glass:rgba(46,38,32,.56);--glass-strong:rgba(35,29,23,.9);--glass-edge:rgba(242,235,223,.16);--r3-seal:#B8281F;--r3-on-seal:#FFF3EA;--r3-accent:#FF6F61;--r3-jade:#5FC2A4;--r3-gold:#D9B54A;--r3-card:#231D17;--r3-fill:rgba(242,235,223,.07);--r3-press:rgba(242,235,223,.06);--r3-pri-bg:#F2EBDF;--r3-pri-fg:#15110D;';
  const A_LIGHT = '--bg:#F5F0E6;--surface:#F5F0E6;--surface2:#FFFDF8;--elev:#FFFDF8;--raised:#EEE7DA;--strong:#E3D9C8;--ink:#1F1A15;--ink2:#6A5F53;--ink3:#74685B;--ph:#8A7E70;--line:rgba(31,26,21,.11);--link:#B3202C;--green:#1F6E5A;--red:#C4281C;--orange:#A8550B;--yellow:#7A5E0E;--glass:rgba(255,253,248,.62);--glass-strong:rgba(250,246,238,.92);--glass-edge:rgba(255,255,255,.95);--r3-seal:#B3202C;--r3-on-seal:#FFF7EE;--r3-accent:#B3202C;--r3-jade:#1F6E5A;--r3-gold:#7A5E0E;--r3-card:#FFFDF8;--r3-fill:rgba(31,26,21,.05);--r3-press:rgba(31,26,21,.05);--r3-pri-bg:#1F1A15;--r3-pri-fg:#FFFDF8;color-scheme:light;';

  const css = `
${SD},${PD}{${A_DARK}}
${SL},${PL}{${A_LIGHT}}
#phone ${SA}{background:var(--bg);color:var(--ink)}
${PL}{background:var(--bg)}
/* status bar + home indicator over a light screen */
${PL} .status{color:#1F1A15}${PL} .status svg{filter:invert(1) brightness(.12)}
/* nav bar: scroll-edge fade in the page colour, glass buttons monochrome */
${SD}.scrolled>.nav::before{background:linear-gradient(rgba(21,17,13,.72),rgba(21,17,13,.36) 70%,rgba(21,17,13,0))}
${SL}.scrolled>.nav::before{background:linear-gradient(rgba(245,240,230,.82),rgba(245,240,230,.44) 70%,rgba(245,240,230,0))}
${SL} .nav.clear::before{background:linear-gradient(rgba(0,0,0,.28),rgba(0,0,0,0))}
${SL} .glass-btn{box-shadow:0 2px 10px rgba(31,26,21,.08),0 0 0 .5px rgba(31,26,21,.08)}
${SL} .nav .glass-btn,${SL} .nav [data-back]{color:var(--ink)}
${SL} .nav.clear .glass-btn{color:#fff;background:rgba(30,24,18,.36);border-color:rgba(255,255,255,.22)}
/* NRC / Strava spacing (DESIGN-STANDARD §2): 20 pt margins, section gaps 28–32 pt */
${SA} .pad{padding-left:20px;padding-right:20px}
${SA} .lt{margin-left:20px;margin-right:20px}
${SA} .subtitle{margin-left:20px;margin-right:20px}
${SA} .sec{margin:30px 20px 12px}
${SA} .group{margin-left:20px;margin-right:20px;border-radius:20px;background:var(--r3-card)}
${SA} .group-title{margin:30px 36px 8px;font:600 13px var(--sys);color:var(--ink3);letter-spacing:.2px}
${SA} .group-foot{margin:8px 36px 0;color:var(--ink3)}
${SA} .cell{min-height:52px;padding:13px 16px}
${SA} .cell:active,${SA} .lrow:active{background:var(--r3-press)}
${SA} .cell .ic{background:var(--raised)}
${SA} .card{background:var(--r3-card);border-radius:20px}
${SA} .field{margin-left:20px;margin-right:20px}
${SA} .field input,${SA} .field textarea,${SA} .field select{background:var(--r3-card)}
${SA} .chips{padding-left:20px;padding-right:20px}
${SA} .hscroll{padding-left:20px;padding-right:20px;scroll-padding:0 20px}
/* buttons: one primary per view — white on dark, ink on light (DESIGN-DIRECTION §0 primary action) */
${SA} .btn.primary,${PD} .sheet .btn.primary,${PL} .sheet .btn.primary,${PL} .dialog .btn.primary{background:var(--r3-pri-bg);color:var(--r3-pri-fg)}
${SL} .btn.secondary,${PL} .sheet .btn.secondary{background:rgba(31,26,21,.06);border-color:rgba(31,26,21,.10);color:var(--ink)}
${SL} .btn.danger,${PL} .sheet .btn.danger{background:rgba(196,40,28,.10);color:#B3261E}
${SL} .chips button{background:rgba(31,26,21,.05);border-color:rgba(31,26,21,.10)}
${SA} .chips button.sel{background:var(--r3-pri-bg);color:var(--r3-pri-fg)}
/* iOS segmented control (NATIVE-RULES §2): track + raised thumb, label colour text */
${SA} .seg.cyt-segmented{background:rgba(118,118,128,.20);border-radius:9px;padding:2px;margin-left:20px;margin-right:20px}
${SA} .seg.cyt-segmented button{height:32px;border-radius:7px;color:var(--ink);font-weight:500;font-size:14px}
${SA} .seg.cyt-segmented button.sel{color:var(--ink);font-weight:600}
${SA} .seg.cyt-segmented .thumb{top:2px;bottom:2px;border-radius:7px;background:var(--raised);box-shadow:0 3px 8px rgba(0,0,0,.12),0 0 0 .5px rgba(0,0,0,.04)}
${SL} .seg.cyt-segmented .thumb{background:#fff}
${SL} .seg.cyt-segmented{background:rgba(118,118,128,.12)}
${SA} .cyt-fill,${SA} .cyt-wide{border-bottom-color:var(--line);margin-left:20px;margin-right:20px}
${SA} .cyt-fill .thumb,${SA} .cyt-wide .thumb{background:var(--ink)}
${SL} .cyt-fill button,${SL} .cyt-wide button{color:var(--ink3)}${SL} .cyt-fill button.sel,${SL} .cyt-wide button.sel{color:var(--ink)}
/* §7 kit surfaces follow the tokens on R3 screens */
${SA} .c7-list,${SA} .c7-tl.card,${SA} .c7-stats.tiles .c7-stat{background:var(--r3-card)}
${SA} .c7-item:active{background:var(--r3-press)}
${SA} .c7-avs{--rim:var(--r3-card)!important}
${SA} .c7-stats{margin-bottom:28px}
${SA} .state-box .ico{background:var(--raised)}
${SA} .sk{background:var(--raised)}
/* sheets / action sheets / dialogs over an R3 screen */
${PD} .sheet{background:rgba(35,29,23,.78)}
${PL} .sheet{background:rgba(250,246,238,.86);color:var(--ink);box-shadow:0 -10px 40px rgba(31,26,21,.12)}
${PL} .sheet .opt:active{background:rgba(31,26,21,.05)}${PL} .sheet .opt .ic{background:rgba(31,26,21,.06)}
${PL} .asheet .grp,${PL} .dialog{background:rgba(250,246,238,.94);color:var(--ink)}
${PL} .asheet button{color:var(--link)}${PL} .asheet button.destructive{color:var(--red)}
${PL} .scrim.on{background:rgba(31,26,21,.22)}
${PL} .sheet .group,${PL} .sheet .card,${PL} .sheet .c7-list{background:#FFFDF8}
${PL} .sheet .glass-btn{color:var(--ink)}
/* framework layers that paint dark with high specificity: ambient gradient, forced .group fill, fields */
#phone ${SA} .amb>i{background:var(--bg)!important}
#phone ${SA} .amb>i.img::after{background:linear-gradient(180deg,transparent 0%,color-mix(in srgb,var(--bg) 55%,transparent) 38%,var(--bg) 78%)}
#phone ${SL} .amb>i>b{opacity:0}
#phone ${SA} .group{background:var(--r3-card)!important}
#phone ${SA} .field input,#phone ${SA} .field textarea,#phone ${SA} .field select{background:var(--r3-card)!important;color:var(--ink)}
#phone ${SA} .field input::placeholder,#phone ${SA} .field textarea::placeholder{color:var(--ph)}
#phone ${SL} .cell .val{color:var(--ink2)}
/* tall / full sheets: proto.css paints them #1C1C1E !important — follow the scheme of the presenting R3 page */
${PL} :is(.sheet.tall,.sheet.full){background:#F7F2E9!important;border-top-color:rgba(31,26,21,.08)!important;color:var(--ink)}
${PL} .sheet.tall.collapsed>.tall-hd{background:rgba(247,242,233,.92);box-shadow:0 .5px 0 rgba(31,26,21,.1)}
${PL} .sheet.tall .tall-hd .tall-grab{background:rgba(31,26,21,.22)!important}
${PL} .sheet.tall .tall-hd :is(.sh-x,.tall-lead){background:rgba(120,120,128,.14)!important;color:var(--ink)!important}
${PL} .sheet.tall:not(.has-dock)>.dock-legal{background:linear-gradient(rgba(247,242,233,0),rgba(247,242,233,.96) 22px)}
${PD} :is(.sheet.tall,.sheet.full){background:#1E1914!important}
${PD} .sheet.tall.collapsed>.tall-hd{background:rgba(30,25,20,.92)}
${SL} .state-box .ico{background:linear-gradient(160deg,#FFFDF8,#EEE7DA)!important;color:var(--ink2);box-shadow:inset 0 0 0 .5px rgba(31,26,21,.10),0 8px 24px rgba(31,26,21,.10)!important}
${SL} .state-box .ico::before,${SL} .state-box .ico::after{border-color:rgba(31,26,21,.07)}
${SL} .sk{background:#EAE3D6!important}${SL} .sk::after{background:linear-gradient(90deg,transparent,rgba(255,255,255,.6) 50%,transparent)}
/* toast banner stays legible over light */
${PL} .c7-toast,${PL} .toast{color:#1F1A15}

/* ---- shared parts ---- */
.r3-sec{display:flex;align-items:baseline;justify-content:space-between;gap:12px;margin:32px 20px 12px}
.r3-sec h3{margin:0;font:700 22px/1.2 var(--sysd);color:var(--ink);letter-spacing:.1px}
.r3-sec .r3-sub{font:400 15px var(--sys);color:var(--ink3);margin-left:8px}
.r3-sec button,.r3-sec a{border:0;background:none;color:var(--ink2);font:500 15px var(--sys);display:inline-flex;align-items:center;gap:2px;cursor:pointer;padding:6px 0;text-decoration:none;min-height:32px}
.r3-sec button svg,.r3-sec a svg{width:13px;height:13px;opacity:.6}
.r3-hero{margin:4px 20px 24px;display:flex;flex-direction:column;gap:2px}
.r3-hero b{font:800 64px/1 var(--sysd);letter-spacing:-1.5px;font-variant-numeric:tabular-nums;color:var(--ink)}
.r3-hero b small{font:700 22px var(--sysd);letter-spacing:0;margin-left:4px;color:var(--ink2)}
.r3-hero span{font:500 15px var(--sys);color:var(--ink3)}
.r3-seal{--s:28px;width:var(--s);height:var(--s);flex:0 0 auto;display:inline-grid;place-items:center;border-radius:calc(var(--s)*.16);background:var(--r3-seal,#B8281F);color:var(--r3-on-seal,#FFF3EA);font:900 calc(var(--s)*.5)/1 "NotoSerifSC-Black","Songti SC","STSong","Noto Serif CJK SC",serif;box-shadow:inset 0 0 0 calc(var(--s)*.06) rgba(255,255,255,.18);position:relative}
.r3-seal.ghost{background:none;color:var(--ink3);box-shadow:inset 0 0 0 1.5px var(--line)}
.r3-seal.cur{background:none;color:var(--r3-accent);box-shadow:inset 0 0 0 1.5px var(--r3-accent)}
.r3-seal.drop{animation:r3drop .5s cubic-bezier(.32,1.6,.52,1) both;animation-delay:calc(var(--i,0)*60ms)}
@keyframes r3drop{from{transform:scale(1.6);opacity:0}60%{opacity:1}to{transform:none}}
.r3-seals{display:flex;gap:5px;align-items:center;flex-wrap:nowrap}
.r3-seals .r3-seal{--s:22px;font-size:11px}
.r3-kv{margin:0 20px;border-radius:20px;background:var(--r3-card,#1C1C1E);overflow:hidden}
.r3-kv>div{display:flex;justify-content:space-between;align-items:center;gap:16px;min-height:52px;padding:12px 16px;position:relative}
.r3-kv>div+div::before{content:"";position:absolute;top:0;left:16px;right:0;border-top:.5px solid var(--line)}
.r3-kv span{color:var(--ink2);font:400 16px var(--sys);flex:0 0 auto}
.r3-kv b{font:500 16px var(--sys);color:var(--ink);text-align:right;min-width:0;overflow-wrap:anywhere}
.r3-kv [data-push] b,.r3-kv b[data-push]{color:var(--link)}
.r3-dot{display:inline-flex;align-items:center;gap:6px;font:500 14px var(--sys);color:var(--ink2);white-space:nowrap}
.r3-dot i{width:7px;height:7px;border-radius:50%;background:var(--c,var(--ink3));flex:0 0 auto}
.r3-person{display:flex;align-items:center;gap:14px;min-height:68px;padding:10px 16px;border:0;background:none;width:100%;text-align:left;color:inherit;font:inherit;cursor:pointer;position:relative}
.r3-person img{width:44px;height:44px;border-radius:50%;object-fit:cover;flex:0 0 auto;background:var(--raised)}
.r3-person .t{flex:1;min-width:0}.r3-person .t b{display:block;font:600 16px var(--sys)}.r3-person .t span{display:block;font:400 14px var(--sys);color:var(--ink3);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.r3-person+.r3-person::before{content:"";position:absolute;top:0;left:74px;right:0;border-top:.5px solid var(--line)}
.r3-person:active{background:var(--r3-press)}
.r3-list{margin:0 20px;border-radius:20px;background:var(--r3-card,#1C1C1E);overflow:hidden}
.r3-moment{font:900 30px/1.15 "NotoSerifSC-Black","Songti SC","STSong","Noto Serif CJK SC",serif;letter-spacing:.5px}
@media (prefers-reduced-motion: reduce){.r3-seal.drop{animation:none}}
.phone.reduce-motion .r3-seal.drop{animation:none}
`;
  if (typeof document !== 'undefined' && !document.getElementById('r3-kit-1219f')) {
    const st = document.createElement('style'); st.id = 'r3-kit-1219f'; st.textContent = css; document.head.appendChild(st);
  }

  const ic = (n, s) => (P.icon ? P.icon(n, s) : '');
  r3.sec = (title, o) => {
    const opt = o || {};
    const act = opt.action ? `<button type="button"${P.ui.attrs(opt.action.on)}>${esc(opt.action.label)}${ic('chev', 13)}</button>` : '';
    return `<div class="r3-sec"><h3>${esc(title)}${opt.sub ? `<span class="r3-sub">${esc(opt.sub)}</span>` : ''}</h3>${act}</div>`;
  };
  r3.hero = (v, unit, label) => `<div class="r3-hero"><b>${P.c7 ? P.c7.roll(v) : esc(v)}${unit ? `<small>${esc(unit)}</small>` : ''}</b>${label ? `<span>${esc(label)}</span>` : ''}</div>`;
  r3.seal = (glyph, o) => {
    const opt = o || {};
    return `<span class="r3-seal${opt.cls ? ' ' + opt.cls : ''}"${opt.size ? ` style="--s:${opt.size}px${opt.i != null ? `;--i:${opt.i}` : ''}"` : opt.i != null ? ` style="--i:${opt.i}"` : ''} aria-hidden="true">${esc(glyph || '印')}</span>`;
  };
  // n seals; the first `done` are stamped, the next is the current one (outlined in the accent), the rest are ghosts
  r3.seals = (done, n, o) => {
    const opt = o || {}; const glyphs = opt.glyphs || [];
    return `<span class="r3-seals" role="img" aria-label="${esc(opt.label || `${done}/${n}`)}">${Array.from({ length: n }, (_, i) => r3.seal(glyphs[i] || String(i + 1), { cls: i < done ? (opt.drop ? 'drop' : '') : i === done && opt.cur !== false && done < n ? 'cur' : 'ghost', i })).join('')}</span>`;
  };
  // rows: [[k, v, on?]] — on makes the row tappable (entity → detail)
  r3.kv = (rows, o) => `<div class="r3-kv${o && o.cls ? ' ' + o.cls : ''}">${rows.filter(Boolean).map(([k, v, on]) => `<div${on ? P.ui.attrs(on) + ' role="button" style="cursor:pointer"' : ''}><span>${esc(k)}</span><b>${v}</b></div>`).join('')}</div>`;
  const TONE = { ok: 'var(--green)', live: 'var(--r3-accent)', warn: 'var(--orange)', bad: 'var(--red)', off: 'var(--ink3)', info: 'var(--link)' };
  r3.dot = (tone, word) => `<span class="r3-dot" style="--c:${TONE[tone] || tone}"><i></i>${esc(word)}</span>`;
  r3.person = (o) => `<button type="button" class="r3-person"${P.ui.attrs(o.on || { push: 'friend-profile', params: { name: o.name } })}><img src="${esc(o.img || '')}" alt=""><span class="t"><b>${esc(o.name)}</b>${o.sub ? `<span>${esc(o.sub)}</span>` : ''}</span>${o.trail || ic('chev', 13).replace('<svg', '<svg style="opacity:.4"')}</button>`;
  r3.list = (html) => `<div class="r3-list">${html}</div>`;
})(window.Proto);

/* whats-new owner-1219f rows for lane R3 (handoff/PROTO-INTEGRATED-1218-REPORT.md § owner-1219f-R3) */
(function (P) {
  if (!P.wn1219f || !P.wn1219f.add) return;
  P.wn1219f.add('R3', [
    ['俱乐部经营端改为浅色（朱印 A）', 'Club operator screens are light (A · 朱印)',
      '导演台、队伍状态、俱乐部管理、核销、客户、结算、收款、活动运营、成员治理、入会申请、角色、团核销码、勋章、群发、转让、AI 策划、创建 / 编辑 / 成为主理人：纸色浅底、墨色主按钮、点 + 字状态、一个大数字。',
      'Director, team status, club admin, check-in, customers, settlement, payout, event ops, governance, join requests, roles, group code, badges, notify, transfer, AI plan, create / edit / apply: paper light, ink primary button, dot + word status, one big number.',
      [['club-director', 'running'], ['club-live-board', 'normal'], ['club-settlement', 'normal'], ['club-customer-detail', 'normal'], ['club-join-requests', 'normal'], ['club-create', 'step1']]],
    ['队伍进度 = 8 枚朱印', 'Team progress as 8 seals',
      '队伍状态与队伍详情用一排朱印表示 n/8：已到的盖章，当前一站描红，其余留白。',
      'Team status and team detail show n/8 as a row of seals: stamped when reached, the current stop outlined, the rest blank.',
      [['club-live-board', 'normal'], ['club-live-board', 'team'], ['team-detail', 'running']]],
    ['俱乐部与队伍（玩家端，深色）', 'Clubs and teams (player side, dark)',
      '俱乐部详情四个标签改为分段控件，主理人流程为四枚印；成员每行一个 ⋯；我的队伍、发起组队、找队友、活动邀请页（邮票封面 + 夜 印）、俱乐部日历、到场签到（盖章落下）。',
      'Club detail tabs as a segmented control, the owner pipeline as four seals; one ⋯ per member row; my teams, create team, pickup teams, event invite (stamp cover + 夜 seal), club calendar, meetup check-in (seal drops in).',
      [['club-detail', 'normal'], ['club-detail', 'owner'], ['club-members', 'normal'], ['my-teams', 'normal'], ['club-event', 'normal'], ['meetup-checkin', 'checked'], ['pickup-teams', 'normal']]],
    ['消息与帖子（Telegram 行）', 'Messages and posts (Telegram rows)',
      '消息列表 54 pt 头像行 + 分段控件；聊天、频道、主页（大数字 + 私信）、帖子详情与发帖去掉说明文字。',
      'Message list with 54 pt avatar rows + segmented control; chat, channel, profile (big numbers + Message), post detail and compose without explanatory copy.',
      [['im-list', 'normal'], ['im-chat', 'normal'], ['friend-profile', 'normal'], ['post-detail', 'normal']]],
    ['频道服务器设置（系统表单）', 'Channel server settings (system forms)',
      '创建活动 / 频道 / 分类 / 服务器、身份组、频道设置、通知、搜索、隐私、黑名单、新消息、群信息：表头标签 + 一张分组卡 + 脚注校验，选中为 ✓ 行，无步骤胶囊。',
      'Create event / channel / category / server, roles, channel settings, notifications, search, privacy, blocked, new message, group info: header label + one grouped card + footer validation, checkmark rows, no step pills.',
      [['dc-event-create', 'normal'], ['dc-server-create', 'normal'], ['dc-roles', 'normal'], ['social-privacy', 'normal'], ['channel-info', 'normal']]],
  ]);
})(window.Proto);
