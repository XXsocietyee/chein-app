/* R5 · direction A 朱印 kit (owner-1219f, handoff/PROTO-FULL-PASS-1219.md lane R5).
   Player side is always dark (OWNER-DECISIONS-1219 #12), so only the dark A tokens are used here
   (handoff/DESIGN-DIRECTION-1219.md §3: paper #15110D, card #231D17, ink #F2EBDF, ink2 #B3A797, cinnabar #FF6F61,
   seal #B8281F / glyph #FFF3EA, jade #5FC2A4, gold #D9B54A).

   Every R5 page (member, bets-passport, impact) gets the class .r5a on its screen (pages/member/zzz-r5a-apply.js), which
   re-skins the shared parts it already uses onto the A tokens and the NATIVE-RULES §2 iOS equivalents:
     .group/.cell           → inset-grouped Form, 26 pt corners, 56 pt rows, 20 pt margins (Telegram settings)
     .seg (any variant)     → Picker(.segmented)                    (motion: transitions.dev · Tabs sliding)
     .chips                 → kobra · Filter Chips (Toggle .button style)
     .state-box             → ContentUnavailableView               (affectui · Empty State)
     .sk                    → .redacted(.placeholder)              (transitions.dev · Skeleton loader)
     .btn.primary           → .borderedProminent / .glassProminent, white in dark
     c7-* parts             → recoloured to A (seal red only on seals and progress)
   Helpers (P.r5):
     seal(g, o)        the cinnabar square seal (A signature; DESIGN-DIRECTION §1) — stamp, step, team, finish
     seals(list, done) a row of seals = progress (replaces dot matrices; ≤ 8 per row)
     hero(o)           moment header: kicker, serif title, one secondary line, optional art
     stats(items)      NRC activity-detail grid (value + label, no borders)  — affectui · Stat Card
     list(items, o)    kobra · Item rows 64–72 pt with leading media, dot+word badge, trailing value
     kv(rows)          LabeledContent rows                                  — kobra · Item
     quote(t, who)     message bubble                                       — Finch goal-buddy invite
     tl(steps)         vertical timeline with seal nodes                    — affectui · Workflow Run Timeline
     sec(t, link)      section header (title2 22 bold + trailing link)
     cta(label, on, o) bottom primary in the safe-area inset (one per view)
*/
(function (P) {
  'use strict';
  const esc = P.esc;
  const at = (o) => (o ? P.ui.attrs(o) : '');
  const ic = (n, s) => P.icon(n, s);
  const r5 = (P.r5 = P.r5 || {});

  r5.seal = (g, o) => {
    const opt = o || {};
    const cls = ['r5-seal', opt.off ? 'off' : '', opt.gold ? 'gold' : '', opt.jade ? 'jade' : '', opt.cur ? 'cur' : '', opt.drop ? 'drop' : ''].filter(Boolean).join(' ');
    return `<span class="${cls}" style="--z:${opt.z || 26}px;--r:${opt.rot != null ? opt.rot : 0}deg${opt.i != null ? `;--i:${opt.i}` : ''}"${opt.label ? ` role="img" aria-label="${esc(opt.label)}"` : ' aria-hidden="true"'}><i>${esc(g)}</i></span>`;
  };
  r5.seals = (list, done, o) => {
    const opt = o || {};
    const rots = [-5, 3, -2, 6, -4, 2, -6, 4];
    return `<span class="r5-seals${opt.names ? ' named' : ''}" role="img" aria-label="${esc(opt.label || `${done}/${list.length}`)}">${list.map((g, i) => {
      const glyph = typeof g === 'string' ? g : g.g;
      const s = r5.seal(glyph, { z: opt.z || 22, rot: i < done ? rots[i % 8] : 0, off: i >= done, cur: i === done && opt.cur !== false, i });
      return opt.names ? `<span class="r5-sn">${s}<small>${esc(typeof g === 'string' ? '' : g.n)}</small></span>` : s;
    }).join('')}</span>`;
  };

  r5.hero = (o) => `<header class="r5-hero${o.center ? ' c' : ''}">
    ${o.art ? `<div class="r5-hero-art">${o.art}</div>` : ''}
    ${o.kicker ? `<span class="r5-kick">${o.kicker}</span>` : ''}
    <h1 class="r5-moment">${esc(o.title)}</h1>
    ${o.sub ? `<p class="r5-sub">${o.sub}</p>` : ''}
  </header>`;

  r5.stats = (items, o) => `<div class="r5-stats" style="--cols:${(o && o.cols) || items.length}">${items.map((s) => `<div class="r5-stat"${at(s.on)}><b>${P.c7 && P.c7.roll && !s.raw ? P.c7.roll(s.v) : esc(s.v)}${s.unit ? `<small>${esc(s.unit)}</small>` : ''}</b><span>${esc(s.l)}</span></div>`).join('')}</div>`;

  r5.badge = (c, word) => `<span class="r5-badge" style="--c:${c}"><i></i>${esc(word)}</span>`;
  const TONE = { ok: '#5FC2A4', run: '#FF6F61', wait: '#D9B54A', off: '#8F8475', bad: '#FF6961', info: '#8EB8FF' };
  r5.tone = TONE;

  r5.item = (o) => {
    const media = o.seal ? `<span class="r5-im seal">${r5.seal(o.seal, { z: 40, rot: -4, off: o.sealOff })}</span>`
      : o.media ? `<img class="r5-im${o.round ? ' round' : ''}" src="${esc(o.media)}" alt="">`
        : o.icon ? `<span class="r5-im ic" style="--t:${o.tint || '#3A3129'}">${ic(o.icon, 20)}</span>` : '';
    const tag = o.on ? 'button type="button"' : 'div';
    const badge = o.badge ? r5.badge(TONE[o.badge[0]] || o.badge[0], o.badge[1]) : '';
    return `<${tag} class="r5-item${o.cls ? ' ' + o.cls : ''}"${at(o.on)}>${media}<span class="r5-it"><b>${esc(o.title)}</b>${o.sub || badge ? `<span class="r5-is">${badge}${badge && o.sub ? '<em>·</em>' : ''}${o.sub ? esc(o.sub) : ''}</span>` : ''}</span>${o.value != null ? `<span class="r5-iv">${o.value}</span>` : ''}${o.trail || ''}${o.on && o.chev !== false ? ic('chev', 13).replace('<svg', '<svg class="r5-chev"') : ''}</${o.on ? 'button' : 'div'}>`;
  };
  r5.list = (items, o) => `${o && o.title ? `<div class="r5-gt">${esc(o.title)}</div>` : ''}<div class="r5-list${o && o.cls ? ' ' + o.cls : ''}">${items.map(r5.item).join('')}</div>${o && o.foot ? `<div class="r5-gf">${esc(o.foot)}</div>` : ''}`;

  r5.kv = (rows, o) => `<div class="r5-kv${o && o.plain ? ' plain' : ''}">${rows.map(([k, v, on]) => `<${on ? 'button type="button"' : 'div'} class="r5-kvr"${at(on)}><span>${esc(k)}</span><b>${v}</b>${on ? ic('chev', 12).replace('<svg', '<svg class="r5-chev"') : ''}</${on ? 'button' : 'div'}>`).join('')}</div>`;

  r5.quote = (t, who) => `<figure class="r5-quote"><blockquote>${esc(t)}</blockquote>${who ? `<figcaption>${who}</figcaption>` : ''}</figure>`;

  r5.tl = (steps) => `<ol class="r5-tl">${steps.map((s, i) => `<li class="${s.st || 'todo'}"><span class="r5-tn">${s.st === 'done' ? r5.seal(s.g || '✓', { z: 22, rot: [-4, 3, -2][i % 3] }) : s.st === 'run' ? '<i class="r5-pulse"></i>' : s.st === 'fail' ? ic('xmark', 11) : ''}</span><span class="r5-tt"><b>${esc(s.t)}</b>${s.sub ? `<span>${s.sub}</span>` : ''}</span>${s.meta ? `<span class="r5-tm">${esc(s.meta)}</span>` : ''}</li>`).join('')}</ol>`;

  r5.sec = (t, link) => `<div class="r5-sec"><h3>${esc(t)}</h3>${link ? `<button type="button" class="r5-link"${at(link.on)}>${esc(link.t)}${ic('chev', 12)}</button>` : ''}</div>`;

  r5.cta = (label, on, o) => `<div class="r5-cta${o && o.two ? ' two' : ''}">${o && o.second ? `<button type="button" class="btn secondary"${at(o.second.on)}>${esc(o.second.t)}</button>` : ''}<button type="button" class="btn primary"${at(on)}${o && o.disabled ? ' disabled' : ''}>${esc(label)}</button>${o && o.foot ? `<small>${o.foot}</small>` : ''}</div>`;

  r5.empty = (o) => `<div class="r5-empty">${o.seal ? r5.seal(o.seal, { z: 64, off: true }) : `<span class="r5-eic">${ic(o.icon || 'tray', 30)}</span>`}<b>${esc(o.title)}</b>${o.sub ? `<p>${esc(o.sub)}</p>` : ''}${o.action ? `<button type="button" class="btn secondary small"${at(o.action.on)}>${esc(o.action.t)}</button>` : ''}</div>`;

  const CSS = `
@font-face{font-family:"DD Serif";src:url(assets/design-direction/dd-serif.woff2) format("woff2");font-weight:900;font-display:swap}
#phone .r5a,#sheet.r5a-sheet,.r5a-sheet{--paper:#15110D;--card:#231D17;--card2:#2E261F;--ink:#F2EBDF;--ink2:#B3A797;--ink3:#948878;--accent:#FF6F61;--seal:#B8281F;--on-seal:#FFF3EA;--jade:#5FC2A4;--gold:#D9B54A;--line:rgba(242,235,223,.10);--elev:#231D17;--raised:#3A3129;--strong:#3A3129;
  --serif:"DD Serif","Songti SC","Noto Serif SC","Noto Serif CJK SC","Source Han Serif SC",serif;--r5m:20px}
#phone .screen.r5a{background:var(--paper)!important;color:var(--ink)}
#phone .screen.r5a>.amb{display:none!important}
#phone .screen.r5a.scrolled>.nav::before{background:linear-gradient(rgba(21,17,13,.82),rgba(21,17,13,.4) 70%,rgba(21,17,13,0))!important}
#phone .r5a .lt{margin:4px var(--r5m) 14px;max-width:calc(100% - 40px)}
#phone .r5a .subtitle{margin:-8px var(--r5m) 18px;color:var(--ink2)}
#phone .r5a .pad{padding-left:var(--r5m);padding-right:var(--r5m)}
#phone .r5a .muted{color:var(--ink2)}#phone .r5a .faint{color:var(--ink3)}
#phone .r5a .sec{margin:32px var(--r5m) 12px}
/* inset-grouped Form */
#phone .r5a .group{margin-left:var(--r5m)!important;margin-right:var(--r5m)!important;background:var(--card)!important;border-radius:26px!important}
#phone .r5a .group-title{margin:30px 36px 8px;color:var(--ink2);font-size:13px}
#phone .r5a .group-foot{margin:8px 36px 0;color:var(--ink3)}
#phone .r5a .cell{min-height:56px;padding:12px 18px}
#phone .r5a .cell:active{background:rgba(242,235,223,.06)}
#phone .r5a .cell+.cell::before{left:18px;border-color:var(--line)}
#phone .r5a .cell.icon+.cell.icon::before{left:60px}
#phone .r5a .cell .tx span,#phone .r5a .cell .val{color:var(--ink2)}
#phone .r5a .toggle.on,.r5a-sheet .toggle.on{background:#34C759}
/* buttons: white primary in dark */
#phone .r5a .btn.primary,.r5a-sheet .btn.primary{background:#FFF7EE;color:#1F1A15}
#phone .r5a .btn.secondary,.r5a-sheet .btn.secondary{background:rgba(242,235,223,.08);border-color:rgba(242,235,223,.12);color:var(--ink)}
#phone .r5a .btn.danger,.r5a-sheet .btn.danger{background:rgba(255,105,97,.14);color:#FF8A7F}
/* segmented control (Picker .segmented) */
#phone .r5a .seg,.r5a-sheet .seg{margin:0 var(--r5m);height:36px;padding:2px;border-radius:10px;background:rgba(242,235,223,.08);border:0}
#phone .r5a .seg button,.r5a-sheet .seg button{height:32px;border-radius:8px;font:600 14px var(--sys);color:var(--ink2);padding:0 6px}
#phone .r5a .seg button.sel,.r5a-sheet .seg button.sel{color:var(--ink)}
#phone .r5a .seg .thumb,.r5a-sheet .seg .thumb{top:2px;bottom:2px;height:auto;border-radius:8px;background:#4A3F35;box-shadow:0 2px 6px rgba(0,0,0,.25)}
#phone .r5a .seg .ti-ic{display:none}
/* filter chips */
#phone .r5a .chips{padding:4px var(--r5m)}
#phone .r5a .chips button{height:34px;background:var(--card);border-color:transparent;color:var(--ink2)}
#phone .r5a .chips button.sel{background:var(--ink);color:#1F1A15}
#phone .r5a .chip{background:rgba(242,235,223,.10);color:var(--ink)}
/* ContentUnavailableView */
#phone .r5a .state-box,.r5-empty{border:0!important;background:none!important;margin:56px 24px;padding:0;gap:12px}
#phone .r5a .state-box .ico{background:none;width:auto;height:auto;color:var(--ink3)}
#phone .r5a .state-box .ico svg{width:44px;height:44px}
#phone .r5a .state-box b{font:700 22px var(--sysd);color:var(--ink)}
#phone .r5a .state-box p{color:var(--ink2);font-size:15px;margin:0;max-width:280px}
#phone .r5a .state-box .btn{width:auto;min-width:140px;height:44px;padding:0 22px;font-size:15px}
.r5-empty{display:flex;flex-direction:column;align-items:center;text-align:center}
.r5-empty .r5-eic{color:var(--ink3)}.r5-empty b{font:700 22px var(--sysd)}.r5-empty p{margin:0;color:var(--ink2);font-size:15px;max-width:280px}
.r5-empty .btn{width:auto;min-width:140px;height:44px;padding:0 22px}
/* skeleton */
#phone .r5a .sk{background:linear-gradient(90deg,#211B15 25%,#2E261F 37%,#211B15 63%);background-size:400% 100%}
/* fields */
#phone .r5a .field input,#phone .r5a .field textarea,.r5a-sheet .field input,.r5a-sheet .field textarea{background:var(--card)}
#phone .r5a .c7-box,.r5a-sheet .c7-box{background:var(--card)}
/* c7 parts on A */
#phone .r5a .c7-badge{--c:var(--jade)}
#phone .r5a .c7-ticks i.on,#phone .r5a .c7-meter span{background:var(--accent)}
#phone .r5a .c7-tl.card,#phone .r5a .c7-list,#phone .r5a .c7-stats{background:var(--card)}
#phone .r5a .c7-avs{--rim:var(--card)!important}
#phone .r5a .member-card,#phone .r5a .mn-card,#phone .r5a .imp-card,#phone .r5a .card{background:var(--card)!important;border-color:transparent!important}
#phone .r5a .cta{background-image:linear-gradient(rgba(21,17,13,0),var(--paper) 40%)!important}
#phone .r5a .banner{background:var(--card2);color:var(--ink)}
/* sheets opened from R5 pages */
#sheet.r5a-sheet{background:rgba(30,24,19,.92)!important;color:var(--ink)}
#sheet.r5a-sheet .group{background:var(--card2)!important;border-radius:22px}
/* ---- kit parts ---- */
.r5-seal{width:var(--z);height:var(--z);border-radius:calc(var(--z) * .14);background:var(--seal);color:var(--on-seal);display:inline-flex;align-items:center;justify-content:center;transform:rotate(var(--r));position:relative;flex:0 0 auto;box-shadow:0 1px 0 rgba(0,0,0,.25)}
.r5-seal::after{content:"";position:absolute;inset:calc(var(--z) * .08);border:1px solid currentColor;border-radius:2px;opacity:.55}
.r5-seal i{font:900 calc(var(--z) * .56)/1 var(--serif);font-style:normal}
.r5-seal.gold{background:#7A5E0E;color:#FFE9A8}.r5-seal.jade{background:#1F6E5A;color:#E6FFF6}
.r5-seal.off{background:transparent;color:var(--ink3);box-shadow:inset 0 0 0 1.2px rgba(242,235,223,.28)}
.r5-seal.off::after{border-style:dashed;opacity:.3}
.r5-seal.cur{box-shadow:inset 0 0 0 1.5px var(--accent);color:var(--accent)}
.r5-seal.drop{animation:r5drop .52s var(--spring) both;animation-delay:calc(var(--i,0) * 60ms)}
@keyframes r5drop{0%{transform:scale(1.6) rotate(var(--r));opacity:0}60%{opacity:1}100%{transform:scale(1) rotate(var(--r))}}
.r5-seals{display:flex;gap:6px;flex-wrap:wrap}
.r5-seals.named{display:grid;grid-template-columns:repeat(8,1fr);gap:4px}
.r5-sn{display:flex;flex-direction:column;align-items:center;gap:6px}.r5-sn small{font-size:11px;color:var(--ink2);white-space:nowrap;max-width:44px;overflow:hidden;text-overflow:ellipsis}
.r5-hero{padding:8px var(--r5m) 4px;display:flex;flex-direction:column;gap:6px}
.r5-hero.c{align-items:center;text-align:center}
.r5-hero-art{margin:4px 0 10px}
.r5-kick{font:600 13px var(--sys);color:var(--accent);letter-spacing:.2px}
.r5-moment{margin:0;font:900 32px/1.15 var(--serif);color:var(--ink);letter-spacing:.5px}
.r5-sub{margin:0;font:400 15px/1.45 var(--sys);color:var(--ink2)}
.r5-stats{display:grid;grid-template-columns:repeat(var(--cols),1fr);gap:18px 12px;padding:20px var(--r5m) 4px}
.r5-stat{display:flex;flex-direction:column;gap:2px;min-width:0}
.r5-stat b{font:700 30px/1.1 var(--sysd);font-variant-numeric:tabular-nums;color:var(--ink);white-space:nowrap}
.r5-stat b small{font:600 15px var(--sys);color:var(--ink2);margin-left:3px}
.r5-stat>span{font-size:13px;color:var(--ink2)}
.r5-stat[data-push],.r5-stat[data-sheet]{cursor:pointer}
.r5-badge{display:inline-flex;align-items:center;gap:5px;font:500 13px var(--sys);color:var(--ink2);white-space:nowrap}
.r5-badge i{width:7px;height:7px;border-radius:50%;background:var(--c)}
.r5-gt{margin:30px 36px 8px;font-size:13px;color:var(--ink2)}
.r5-gf{margin:8px 36px 0;font-size:13px;color:var(--ink3)}
.r5-list{margin:0 var(--r5m);background:var(--card);border-radius:26px;overflow:hidden}
.r5-list.plain{background:none;border-radius:0;margin:0;padding:0 var(--r5m)}
.r5-item{all:unset;box-sizing:border-box;display:flex;align-items:center;gap:14px;width:100%;min-height:68px;padding:12px 18px;position:relative;cursor:default;color:var(--ink)}
button.r5-item{cursor:pointer}button.r5-item:active{background:rgba(242,235,223,.06)}
.r5-list.plain .r5-item{padding:12px 0}
.r5-item+.r5-item::before{content:"";position:absolute;top:0;left:18px;right:0;border-top:.5px solid var(--line)}
.r5-item:has(.r5-im)+.r5-item:has(.r5-im)::before{left:74px}
.r5-list.plain .r5-item+.r5-item::before{left:0}
.r5-im{width:44px;height:44px;border-radius:12px;object-fit:cover;flex:0 0 auto;display:grid;place-items:center}
.r5-im.round{border-radius:50%}
.r5-im.ic{background:var(--t);color:#fff}
.r5-im.seal{background:none}
.r5-it{flex:1;min-width:0;display:flex;flex-direction:column;gap:3px}
.r5-it b{font:600 17px/1.3 var(--sys);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.r5-is{display:flex;align-items:center;gap:6px;font-size:14px;color:var(--ink2);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.r5-is em{font-style:normal;color:var(--ink3)}
.r5-iv{font:600 15px var(--sys);color:var(--ink2);font-variant-numeric:tabular-nums;white-space:nowrap}
.r5-chev{width:13px;height:13px;opacity:.4;flex:0 0 auto}
.r5-kv{margin:0 var(--r5m);background:var(--card);border-radius:22px;overflow:hidden}
.r5-kv.plain{background:none;margin:0}
.r5-kvr{all:unset;box-sizing:border-box;display:flex;align-items:center;gap:10px;width:100%;min-height:52px;padding:12px 18px;position:relative;cursor:default}
button.r5-kvr{cursor:pointer}
.r5-kvr+.r5-kvr::before{content:"";position:absolute;top:0;left:18px;right:0;border-top:.5px solid var(--line)}
.r5-kvr span{flex:1;color:var(--ink2);font-size:15px}.r5-kvr b{font:500 15px var(--sys);color:var(--ink);text-align:right}
.r5-quote{margin:0;position:relative;padding:14px 16px;background:var(--card2);border-radius:18px 18px 18px 6px;max-width:100%}
.r5-quote blockquote{margin:0;font:400 16px/1.45 var(--sys);color:var(--ink)}
.r5-quote figcaption{margin-top:6px;font-size:13px;color:var(--ink2)}
.r5-tl{list-style:none;margin:0 var(--r5m);padding:6px 18px;background:var(--card);border-radius:26px}
.r5-tl li{display:flex;align-items:flex-start;gap:14px;padding:12px 0;position:relative}
.r5-tl li:not(:last-child)::after{content:"";position:absolute;left:11px;top:40px;bottom:-6px;border-left:1.5px dashed rgba(242,235,223,.18)}
.r5-tl li.done:not(:last-child)::after{border-left-style:solid;border-color:rgba(255,111,97,.5)}
.r5-tn{width:22px;height:22px;flex:0 0 auto;display:grid;place-items:center;border-radius:5px;box-shadow:inset 0 0 0 1.2px rgba(242,235,223,.28);margin-top:1px}
.r5-tl li.done .r5-tn{box-shadow:none}
.r5-tl li.run .r5-tn{box-shadow:inset 0 0 0 1.5px var(--accent)}
.r5-tl li.fail .r5-tn{box-shadow:none;background:rgba(255,105,97,.2);color:#FF8A7F}
.r5-pulse{width:8px;height:8px;border-radius:2px;background:var(--accent);animation:r5pulse 1.6s ease-out 3}
@keyframes r5pulse{0%{box-shadow:0 0 0 0 rgba(255,111,97,.6)}100%{box-shadow:0 0 0 10px rgba(255,111,97,0)}}
.r5-tt{flex:1;display:flex;flex-direction:column;gap:3px;min-width:0}.r5-tt b{font:600 16px var(--sys)}.r5-tt span{font-size:14px;color:var(--ink2)}
.r5-tl li.todo .r5-tt b{color:var(--ink2);font-weight:500}
.r5-tm{font-size:13px;color:var(--ink3);white-space:nowrap}
.r5-sec{display:flex;align-items:baseline;justify-content:space-between;margin:32px var(--r5m) 12px}
.r5-sec h3{margin:0;font:700 22px var(--sysd);color:var(--ink)}
.r5-link{all:unset;cursor:pointer;display:inline-flex;align-items:center;gap:2px;color:var(--ink2);font-size:15px;min-height:44px}
.r5-link svg{width:12px;height:12px;opacity:.6}
.r5-cta{position:sticky;bottom:0;z-index:5;display:flex;flex-direction:column;gap:10px;padding:16px var(--r5m) calc(26px + env(safe-area-inset-bottom,0px));margin-top:28px;background:linear-gradient(rgba(21,17,13,0),rgba(21,17,13,.92) 34%)}
.r5-cta.two{flex-direction:row}.r5-cta.two .btn{flex:1}
.r5-cta small{text-align:center;color:var(--ink3);font-size:12px}
#phone .screen.r5a.with-tab .r5-cta{bottom:84px}
.r5-card{margin:0 var(--r5m);background:var(--card);border-radius:26px;padding:18px}
.r5-gap{height:28px}
@media (prefers-reduced-motion:reduce){.r5-seal.drop,.r5-pulse{animation:none}}
#phone.reduce-motion .r5-seal.drop,#phone.reduce-motion .r5-pulse{animation:none}
`;
  const st = document.createElement('style');
  st.id = 'r5a-kit';
  st.textContent = CSS;
  document.head.appendChild(st);
})(window.Proto);
