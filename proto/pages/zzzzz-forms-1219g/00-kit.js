/* owner-1219g · forms, one palette, symmetry — handoff/FORMS-REVOLUT-1219.md (binding), NATIVE-RULES, DESIGN-DIRECTION-1219 (A 朱印).

   Loads after every lane (folder zzzzz-…). Three layers:
   1. One palette. Every player screen uses the 首页 / 设置 dark tokens (A warm paper-black); merchant screens keep the A
      light set. Neutral system greys left in lane CSS (skeletons, segmented tracks, search pills, steppers, toggles,
      sheet ✕) are re-pointed to the same warm tokens.
   2. Symmetry. 16 pt side margin on every page (one variable, --fk-m), cards / groups r20, fields and buttons capsules.
   3. Form kit P.fk — the CURRENT Revolut patterns of §3 / §5 in our style:
        P.fk.field(o)       capsule filled field, floating label, ⓧ clear, helper + counter, inline red error
        P.fk.area(o)        multi-line field (same fill, r24), counter
        P.fk.pick(o)        picker field (trailing chevron) → large search sheet (search pill + Close circle on one row)
        P.fk.split(fields)  equal-width fields side by side (月 / 日 / 年), auto-advance
        P.fk.otp(o)         one-time code, 6 boxes 3-3 with a dash, auto-advance, paste, resend countdown
        P.fk.seg(items)     full-width segmented choice
        P.fk.toggle(o)      a switch row in the same capsule shape
        P.fk.dock(o)        bottom-docked white primary + muted secondary capsule; sits above the keyboard; loading spinner
        P.fk.confirm(o)     centred glass confirm card for confirming a value (named exception, §3)
        P.fk.info(o)        small info sheet: title, 1–2 lines, 知道了
        P.fk.priming(o)     permission priming screen (illustration, title, one line, 开启 / 暂不)
        P.fk.consent(o)     consent page (grouped items, document rows, legal line, 同意并继续)
      P.fk.form(spec, state) renders a whole form for one of the five kit states:
        f-empty · f-focused (keyboard up) · f-filled · f-error · f-loading
      P.fk.bind(root) makes it live: typing floats the label, ⓧ clears, counters count, validation after first blur,
      primary disabled until valid, primary → spinner → the form's `then` action. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const ic = (n, s) => P.icon(n, s || 18);
  const FK = (P.fk = P.fk || {});
  FK.STATES = ['f-empty', 'f-focused', 'f-filled', 'f-error', 'f-loading'];
  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, { 'f-empty': '表单 · 空', 'f-focused': '表单 · 输入中', 'f-filled': '表单 · 已填', 'f-error': '表单 · 出错', 'f-loading': '表单 · 提交中' });
  Object.assign(P.icons, {
    'fk-clear': '<circle cx="12" cy="12" r="10" fill="currentColor"/><path stroke="var(--fk-clear-x,#15110D)" stroke-width="2.2" stroke-linecap="round" d="m8.5 8.5 7 7m0-7-7 7"/>',
    'fk-info': '<circle cx="12" cy="12" r="10" fill="currentColor"/><path stroke="var(--fk-info-x,#15110D)" stroke-width="2.4" stroke-linecap="round" d="M12 11v6M12 7.4v.2"/>',
    'fk-help': '<circle cx="12" cy="12" r="9" fill="none" stroke="currentColor" stroke-width="2"/><path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M9.6 9.3a2.5 2.5 0 0 1 4.8.9c0 1.7-2.4 2.1-2.4 3.6"/><circle cx="12" cy="17" r="1.2" fill="currentColor"/>',
    'fk-search': '<circle cx="10.5" cy="10.5" r="6.5" fill="none" stroke="currentColor" stroke-width="2.2"/><path stroke="currentColor" stroke-width="2.2" stroke-linecap="round" d="m15.5 15.5 5 5"/>',
    'fk-check': '<path fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" d="m5 12.5 4.5 4.5L19 7.5"/>',
    'fk-bell': '<path fill="currentColor" d="M12 2.5a6.5 6.5 0 0 0-6.5 6.5v4.2L3.8 16a1 1 0 0 0 .9 1.5h14.6a1 1 0 0 0 .9-1.5l-1.7-2.8V9A6.5 6.5 0 0 0 12 2.5m-2.6 16.5a2.7 2.7 0 0 0 5.2 0z"/>',
    'fk-pin': '<path fill="currentColor" d="M12 2a7 7 0 0 0-7 7c0 5.2 7 13 7 13s7-7.8 7-13a7 7 0 0 0-7-7m0 9.6A2.6 2.6 0 1 1 12 6.4a2.6 2.6 0 0 1 0 5.2"/>',
    'fk-shield': '<path fill="currentColor" d="M12 2.2 4.5 5v6.1c0 4.7 3.2 9 7.5 10.7 4.3-1.7 7.5-6 7.5-10.7V5zm-1.2 13.6-3.4-3.4 1.4-1.4 2 2 4.6-4.6 1.4 1.4z"/>',
    'fk-doc': '<path fill="currentColor" d="M6 2.5h8l4.5 4.5v13a1.5 1.5 0 0 1-1.5 1.5H6A1.5 1.5 0 0 1 4.5 20V4A1.5 1.5 0 0 1 6 2.5m7.5 1.8V8h3.7zM8 12v1.6h8V12zm0 3.6v1.6h6v-1.6z"/>',
    'fk-phone': '<path fill="currentColor" d="M7.5 1.8h9A1.8 1.8 0 0 1 18.3 3.6v16.8a1.8 1.8 0 0 1-1.8 1.8h-9a1.8 1.8 0 0 1-1.8-1.8V3.6a1.8 1.8 0 0 1 1.8-1.8m3 17.2v1.4h3V19z"/>',
  });

  /* ---------------- tokens (A 朱印, §3 colour table) ---------------- */
  const DARK = '--bg:#15110D;--surface:#15110D;--surface2:#1B1611;--elev:#231D17;--raised:#2E261F;--strong:#3A3128;--ink:#F2EBDF;--ink2:#B3A797;--ink3:#9C9081;--ph:#8C8070;--line:rgba(242,235,223,.10);--link:#FF6F61;--accent:#FF6F61;--red:#FF6961;--green:#5FC2A4;'
    + '--fk-fill:#231D17;--fk-fill-f:#2E261F;--fk-fill-e:#3A1714;--fk-err:#FF6961;--fk-pri:#F2EBDF;--fk-on-pri:#15110D;--fk-sec:#2E261F;--fk-dis:#2E261F;--fk-on-dis:#7A6F62;--fk-sys:rgba(118,104,88,.24);--fk-sys2:rgba(118,104,88,.32);--fk-glass:rgba(46,38,31,.72);--fk-sk1:#1E1914;--fk-sk2:#2A231C;--fk-clear-x:#231D17;--fk-info-x:#3A1714';
  const LIGHT = '--fk-fill:#FFFDF8;--fk-fill-f:#FFFFFF;--fk-fill-e:#F8E1DD;--fk-err:#B3202C;--fk-pri:#1F1A15;--fk-on-pri:#FFF7EE;--fk-sec:#EDE6D8;--fk-dis:#E2D9C8;--fk-on-dis:#8A7F72;--fk-sys:rgba(118,104,88,.14);--fk-sys2:rgba(118,104,88,.24);--fk-glass:rgba(255,253,248,.82);--fk-sk1:#EDE6D8;--fk-sk2:#F7F2E8;--fk-clear-x:#FFFDF8;--fk-info-x:#F8E1DD';
  FK.MERCHANT = ['merchant-intro', 'sc-merchant-home', 'sc-make', 'topic-pricing', 'topic-pricing-partner', 'topic-merchant-info', 'topic-merchant-apply'];
  // review / design pages keep their own canvases (they show several palettes side by side)
  FK.KEEP = ['design-direction', 'whats-new-1218', 'flow-map', 'popup-rules', 'widgets-gallery'];
  const pgSel = (ids) => ids.map((i) => `[data-page="${i}"]`).join(',');

  const css = () => {
    const S = '#phone #stack .screen';
    const DK = `${S}:not(:is(${pgSel(FK.MERCHANT.concat(FK.KEEP))})):not(:has(.a1-light-mark))`;
    const LT = `${S}:is(${pgSel(FK.MERCHANT)},:has(.a1-light-mark))`;
    const PH_DK = `#phone:not(:has(#stack > .screen:is(${pgSel(FK.MERCHANT)},:has(.a1-light-mark)):not(.under):not(.leave)))`;
    return `
/* ===== 1 · one palette ===== */
#phone{${DARK.split(';').filter((d) => /^--fk-/.test(d)).join(';')}}
#phone.fk-light{${LIGHT}}
${DK}{${DARK};background:var(--bg);color-scheme:dark}
${LT}{${LIGHT}}
${DK}>.amb>i:not(.img):not(.map){background:var(--bg)!important}
${DK}>.amb>i.img{background:var(--bg)!important}
${DK}>.amb>i.img::after{background:linear-gradient(180deg,color-mix(in srgb,var(--bg) 15%,transparent) 0%,color-mix(in srgb,var(--bg) 45%,transparent) 38%,var(--bg) 78%)!important}
${DK} .dc-panel{background:rgba(35,29,23,.56)!important}
${DK} .sk{background:linear-gradient(90deg,var(--fk-sk1) 25%,var(--fk-sk2) 37%,var(--fk-sk1) 63%)!important;background-size:400% 100%!important}
${LT} .sk{background:linear-gradient(90deg,var(--fk-sk1) 25%,var(--fk-sk2) 37%,var(--fk-sk1) 63%)!important;background-size:400% 100%!important}
${S} :is(.seg.cyt,.seg.cyt-segmented,.searchf,.stepper,.ivA-search,.ivA-seg,.mt-seg){background:var(--fk-sys)!important}
${S} :is(.toggle:not(.on)){background:var(--fk-sys2)}
${S} .mt-seg .thumb,${S} .ivA-seg .thumb{background:#5A4E42}
${PH_DK} .sheet{--fk-x:1}
${PH_DK} :is(.sheet,.asheet) .sh-x{background:var(--fk-sys2,rgba(118,104,88,.32))!important}
${DK} .nav .glass-btn:not(.plain){background:rgba(46,38,31,.56)}

/* ===== 2 · symmetry: one 16 pt side margin ===== */
${S}{--fk-m:16px}
${S} :is(.pad,.a1-pad,.r2-pad,.cy-pad){padding-left:var(--fk-m)!important;padding-right:var(--fk-m)!important}
${S} :is(.lt){margin-left:var(--fk-m)!important;margin-right:var(--fk-m)!important}
${S} :is(.subtitle,.group,.field,.a1-list:not(.plain),.a1-head,.a1-stats,.banner,.sec,.a1-gt,.a1-gf){margin-left:var(--fk-m)!important;margin-right:var(--fk-m)!important}
${S} :is(.group-title,.group-foot){margin-left:calc(var(--fk-m) + 16px)!important;margin-right:calc(var(--fk-m) + 16px)!important}
${S} :is(.chips,.hscroll,.a1-rail){padding-left:var(--fk-m)!important;padding-right:var(--fk-m)!important;scroll-padding:0 var(--fk-m)}
${S} :is(.seg.cyt-fill,.seg.cyt-wide,.seg.cyt-segmented){margin-left:var(--fk-m)!important;margin-right:var(--fk-m)!important}
${S} :is(.a1-dock,.clubs-a-bottom,.cdirect-foot,.cta){padding-left:var(--fk-m)!important;padding-right:var(--fk-m)!important}
${S} :is(.card,.group,.a1-list:not(.plain)){border-radius:20px}
/* longer English button labels wrap instead of pushing the row past the margin (free-explore merchant card) */
${S} .gameplay-card .row{flex-wrap:wrap;row-gap:8px}

/* ===== 3 · form kit ===== */
.screen:has(>.fk){display:flex;flex-direction:column}
.screen>.fk{flex:1 0 auto}
.fk{padding:0 var(--fk-m,16px);display:flex;flex-direction:column;box-sizing:border-box}
.fk .lt{margin:2px 0 0!important;font:700 34px/1.12 var(--sysd);letter-spacing:.2px;color:var(--ink)}
.fk-sub{margin:8px 0 0;color:var(--ink2);font:400 15px/1.35 var(--sys)}
.fk-body{display:flex;flex-direction:column;gap:12px;margin-top:24px}
.fk-gt{margin:12px 20px -4px;color:var(--ink2);font:600 13px var(--sys);letter-spacing:.2px}
.fk-f{position:relative;display:flex;align-items:center;gap:10px;min-height:58px;padding:0 20px;border-radius:29px;background:var(--fk-fill);transition:background .2s var(--ease);cursor:text;box-sizing:border-box;width:100%;border:0;text-align:left;font:inherit;color:inherit}
.fk-f.ta{border-radius:24px;align-items:flex-start;padding:0 20px}
.fk-f.foc{background:var(--fk-fill-f)}
.fk-f.err{background:var(--fk-fill-e)}
.fk-f{--fk-px:20px}
.fk-f .fk-in{position:static;flex:1;min-width:0;align-self:stretch;display:flex;flex-direction:column;justify-content:center}
.fk-f .fk-l{position:absolute;left:var(--fk-px);right:56px;top:50%;transform:translateY(-50%);font:400 17px/22px var(--sys);color:var(--ink2);pointer-events:none;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;transition:top .22s var(--spring),font-size .22s var(--spring),transform .22s var(--spring)}
.fk-f.ta .fk-l{top:19px;transform:none}
.fk-f:is(.has,.foc) .fk-l{top:9px;transform:none;font-size:13px;line-height:16px}
.fk-f.ta:is(.has,.foc) .fk-l{top:11px}
.fk-f.err .fk-l{color:var(--fk-err)}
.fk-f input,.fk-f textarea,.fk-f .fk-v{appearance:none;-webkit-appearance:none;border:0!important;outline:0;background:transparent!important;box-shadow:none!important;padding:0!important;margin:0;width:100%;font:400 17px/22px var(--sys);color:var(--ink);caret-color:var(--accent,#FF6F61);opacity:0;transition:opacity .15s;border-radius:0!important;min-height:0!important;height:auto!important}
.fk-f:is(.has,.foc) :is(input,textarea,.fk-v){opacity:1;margin-top:18px!important}
.fk-f textarea{resize:none;min-height:66px!important;margin-bottom:14px!important;opacity:1}
.fk-f.ta textarea,.fk-f.ta:is(.has,.foc) textarea{margin-top:32px!important}
.fk-f.ta:not(.has):not(.foc) textarea{opacity:0}
.fk-f .fk-v{white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.fk-f input::placeholder,.fk-f textarea::placeholder{color:var(--ph)}
.fk-f .fk-pre{flex:0 0 auto;font:400 17px var(--sys);color:var(--ink);padding-top:18px;opacity:0;transition:opacity .15s}
.fk-f:not(.has):not(.foc) .fk-pre{display:none}
.fk-f:is(.has,.foc) .fk-pre{opacity:1}
.fk-f.amt .fk-pre{font:600 17px var(--sys)}
.fk-x{flex:0 0 auto;width:30px;height:30px;margin-right:-6px;border:0;background:none;color:var(--ink3);display:none;place-items:center;cursor:pointer;padding:0}
.fk-x svg{width:18px;height:18px}
.fk-f.foc.has .fk-x{display:grid}
.fk-f .fk-cv{flex:0 0 auto;color:var(--ink3);display:grid;place-items:center}
.fk-f .fk-cv svg{width:14px;height:14px}
.fk-f.pick{cursor:pointer}
.fk-f.pick:active{background:var(--fk-fill-f)}
.fk-f .fk-trail{flex:0 0 auto;color:var(--ink2);font:400 15px var(--sys)}
.fk-f .fk-act{flex:0 0 auto;height:34px;padding:0 14px;border:0;border-radius:17px;background:var(--fk-sec);color:var(--ink);font:600 14px var(--sys);cursor:pointer;white-space:nowrap}
.fk-f .fk-act[disabled]{color:var(--ink3)}
.fk-h{display:flex;justify-content:space-between;gap:12px;margin:-6px 20px 0;color:var(--ink2);font:400 13px/1.35 var(--sys)}
.fk-h .fk-c{margin-left:auto;font-variant-numeric:tabular-nums;white-space:nowrap}
.fk-h .fk-c.over{color:var(--fk-err)}
.fk-m{display:none;align-items:flex-start;gap:6px;margin:-6px 20px 0;color:var(--fk-err);font:400 13px/1.35 var(--sys)}
.fk-m svg{width:16px;height:16px;flex:0 0 auto;margin-top:1px;color:var(--fk-err)}
.fk-m.on{display:flex}
.fk-m.on+.fk-h .fk-hl{display:none}
.fk-split{display:grid;grid-template-columns:repeat(var(--n,3),minmax(0,1fr));gap:12px}
.fk-split .fk-f{padding:0 16px;--fk-px:16px}
.fk-grp{display:flex;flex-direction:column;gap:12px}
.fk-seg{display:grid;grid-template-columns:repeat(var(--n,2),minmax(0,1fr));gap:0;height:44px;padding:3px;border-radius:22px;background:var(--fk-fill);box-sizing:border-box}
.fk-seg button{border:0;border-radius:19px;background:none;color:var(--ink2);font:600 15px var(--sys);cursor:pointer;transition:background .2s var(--spring),color .2s}
.fk-seg button.sel{background:var(--fk-fill-f);color:var(--ink);box-shadow:0 2px 8px rgba(0,0,0,.18)}
.fk-tg{display:flex;align-items:center;gap:12px;min-height:58px;padding:8px 12px 8px 20px;border-radius:29px;background:var(--fk-fill);box-sizing:border-box;cursor:pointer}
.fk-tg .tx{flex:1;min-width:0}.fk-tg b{display:block;font:400 17px/22px var(--sys);color:var(--ink)}.fk-tg span{display:block;font:400 13px/1.3 var(--sys);color:var(--ink2)}
.fk-sw{flex:0 0 auto;width:51px;height:31px;border-radius:16px;background:var(--fk-sys2);position:relative;transition:background .2s}
.fk-sw::after{content:"";position:absolute;top:2px;left:2px;width:27px;height:27px;border-radius:50%;background:#fff;box-shadow:0 2px 6px rgba(0,0,0,.25);transition:transform .25s var(--spring)}
.fk-tg.on .fk-sw{background:#34C759}.fk-tg.on .fk-sw::after{transform:translateX(20px)}
.fk-otp{display:grid;grid-template-columns:repeat(3,minmax(0,1fr)) 14px repeat(3,minmax(0,1fr));gap:8px;align-items:center}
.fk-otp i{height:2px;border-radius:1px;background:var(--ink3);font-style:normal}
.fk-otp input{height:58px;border:0;border-radius:18px;background:var(--fk-fill);color:var(--ink);text-align:center;font:600 24px var(--sysd);caret-color:var(--accent,#FF6F61);outline:0;width:100%;min-width:0;padding:0;box-sizing:border-box;transition:background .2s}
.fk-otp input:focus,.fk-otp input.foc{background:var(--fk-fill-f);box-shadow:inset 0 0 0 1.5px var(--ink2)}
.fk-otp.err input{background:var(--fk-fill-e);color:var(--fk-err)}
.fk-rs{display:flex;justify-content:space-between;align-items:center;margin:0 4px;color:var(--ink2);font:400 15px var(--sys)}
.fk-rs button{border:0;background:none;color:var(--ink);font:600 15px var(--sys);cursor:pointer;padding:8px 0}
.fk-rs button[disabled]{color:var(--ink3);font-weight:400;cursor:default}
.fk-media{display:grid;grid-template-columns:repeat(var(--n,2),minmax(0,1fr));gap:12px}
.fk-media button{aspect-ratio:var(--ar,1);border:0;border-radius:20px;background:var(--fk-fill) center/cover;color:var(--ink2);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:6px;font:400 13px var(--sys);cursor:pointer;position:relative;overflow:hidden}
.fk-media button.has span{position:absolute;left:10px;bottom:8px;padding:2px 8px;border-radius:10px;background:rgba(0,0,0,.45);color:#fff}
.fk-note{display:flex;gap:10px;align-items:flex-start;padding:14px 16px;border-radius:20px;background:var(--fk-fill);color:var(--ink2);font:400 13px/1.4 var(--sys);cursor:pointer}
.fk-note svg{flex:0 0 auto;color:var(--ink3);width:18px;height:18px}
.fk-note b{color:var(--ink);font-weight:600}
/* dock: one primary + one secondary, both full width, bottom-docked; above the keyboard when it is up */
.fk-sp{flex:1 0 24px}
.fk-dock{position:sticky;bottom:0;z-index:6;margin:0 calc(-1 * var(--fk-m,16px));padding:16px var(--fk-m,16px) calc(14px + env(safe-area-inset-bottom,0px));display:flex;flex-direction:column;gap:10px;background:linear-gradient(color-mix(in srgb,var(--bg) 0%,transparent),var(--bg) 22px);transition:bottom .32s var(--spring)}
.fk-btn{position:relative;height:54px;width:100%;border:0;border-radius:27px;font:600 17px var(--sys);cursor:pointer;display:flex;align-items:center;justify-content:center;gap:8px;transition:transform .2s var(--spring),background .2s,color .2s}
.fk-btn:active{transform:scale(.97)}
.fk-btn.pri{background:var(--fk-pri);color:var(--fk-on-pri)}
.fk-btn.alt{background:var(--fk-sec);color:var(--ink)}
.fk-btn.pri:is([disabled],[aria-disabled="true"]){background:var(--fk-dis);color:var(--fk-on-dis);cursor:default;transform:none}
.fk-btn.busy{pointer-events:none}
.fk-btn.busy>span{visibility:hidden}
.fk-btn.busy::after{content:"";position:absolute;width:22px;height:22px;border-radius:50%;border:2.5px solid currentColor;border-right-color:transparent;animation:fkspin .8s linear infinite}
@keyframes fkspin{to{transform:rotate(360deg)}}
.fk-legal{margin:0 8px;text-align:center;color:var(--ink3);font:400 12px/1.45 var(--sys)}
.fk-legal a{color:var(--ink2);text-decoration:underline;cursor:pointer}
/* full-screen flows (login, onboarding): token background + the soft warm glow near the bottom (§5) */
.screen.fk-glow{background:radial-gradient(120% 46% at 50% 108%,rgba(184,40,31,.28),rgba(184,40,31,0) 70%) var(--bg)!important}
.screen.fk-glow .fk-dock{background:transparent}
/* keyboard (prototype drawing of the system keyboard) */
.fk-kb{position:absolute;left:0;right:0;bottom:0;height:291px;z-index:60;background:rgba(43,37,31,.94);backdrop-filter:blur(30px);-webkit-backdrop-filter:blur(30px);padding:8px 3px 0;box-sizing:border-box;transform:translateY(100%);transition:transform .32s var(--spring);display:flex;flex-direction:column;gap:11px;pointer-events:none}
.fk-kb.on{transform:none;pointer-events:auto}
.fk-kb .r{display:flex;justify-content:center;gap:6px}
.fk-kb .k{height:42px;min-width:0;flex:0 0 calc((100% - 54px) / 10);border-radius:8px;background:#6B6157;color:#F2EBDF;font:400 22px/42px var(--sys);text-align:center;box-shadow:0 1px 0 rgba(0,0,0,.35)}
.fk-kb .k.w{flex:0 0 calc((100% - 54px) / 10 * 1.35);background:#4A423A;font-size:15px}
.fk-kb .k.sp{flex:1 1 auto;font-size:15px}
.fk-kb.num{gap:7px;padding:6px 6px 0}
.fk-kb.num .r{gap:6px}.fk-kb.num .k{flex:1 1 0;height:47px;line-height:47px;font-size:25px}
.fk-kb.num .k.e{background:transparent;box-shadow:none}
.screen.fk-kbup .fk-dock{bottom:291px}
.screen.fk-kbup .fk{padding-bottom:291px}
/* overlays: confirm card, info sheet, picker sheet */
.fk-ov{position:absolute;inset:0;z-index:80;display:flex;opacity:0;pointer-events:none;transition:opacity .22s var(--ease)}
.fk-ov.on{opacity:1;pointer-events:auto}
.fk-ov .fk-dim{position:absolute;inset:0;background:rgba(0,0,0,.46)}
.fk-cc{position:relative;margin:auto 16px;width:100%;padding:28px 22px 22px;border-radius:40px;background:var(--fk-glass);backdrop-filter:blur(28px) saturate(1.4);-webkit-backdrop-filter:blur(28px) saturate(1.4);box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14),0 20px 60px rgba(0,0,0,.4);display:flex;flex-direction:column;gap:10px;text-align:center;transform:scale(.92);transition:transform .32s var(--spring)}
.fk-ov.on .fk-cc{transform:none}
.fk-cc h3{margin:0;font:600 17px/1.3 var(--sys);color:var(--ink2)}
.fk-cc .val{display:flex;align-items:center;justify-content:center;gap:10px;font:700 28px/1.2 var(--sysd);color:var(--ink);font-variant-numeric:tabular-nums;margin:4px 0 2px}
.fk-cc .val .fl{width:28px;height:28px;border-radius:50%;display:grid;place-items:center;background:var(--fk-sec);font:600 13px var(--sys);color:var(--ink2);flex:0 0 auto}
.fk-cc p{margin:0 0 8px;color:var(--ink2);font:400 13px/1.45 var(--sys)}
.fk-cc .fk-btn{height:52px}
.fk-is{position:absolute;left:8px;right:8px;bottom:8px;padding:10px 22px 22px;border-radius:38px;background:var(--fk-sheet,#231D17);box-shadow:0 -8px 40px rgba(0,0,0,.35);transform:translateY(110%);transition:transform .34s var(--spring);display:flex;flex-direction:column;gap:10px}
.fk-ov.on .fk-is{transform:none}
.fk-is .grab,.fk-ps .grab{width:36px;height:5px;border-radius:3px;background:rgba(242,235,223,.28);margin:0 auto 8px}
.fk-is h3{margin:6px 0 0;font:700 22px/1.25 var(--sysd);color:var(--ink)}
.fk-is p{margin:0 0 10px;color:var(--ink2);font:400 15px/1.45 var(--sys)}
.fk-ps{position:absolute;left:0;right:0;top:54px;bottom:0;border-radius:38px 38px 0 0;background:var(--fk-sheet,#1B1611);box-shadow:0 -8px 40px rgba(0,0,0,.35);transform:translateY(100%);transition:transform .36s var(--spring);display:flex;flex-direction:column;padding-top:8px}
.fk-ov.on .fk-ps{transform:none}
.fk-ps-hd{display:flex;align-items:center;gap:10px;padding:4px 16px 12px}
.fk-ps-hd h3{display:none}
.fk-close{flex:0 0 auto;width:44px;height:44px;border-radius:50%;border:0;background:var(--fk-sys2);color:var(--ink);display:grid;place-items:center;cursor:pointer}
.fk-close svg{width:17px;height:17px}
.fk-sf{flex:1;min-width:0;height:44px;border-radius:22px;background:var(--fk-sys);display:flex;align-items:center;gap:8px;padding:0 14px;color:var(--ink2)}
.fk-sf svg{width:17px;height:17px;flex:0 0 auto}
.fk-sf input{flex:1;min-width:0;border:0;outline:0;background:none;color:var(--ink);font:400 17px var(--sys)}
.fk-sf input::placeholder{color:var(--ink2)}
.fk-ps-t{margin:4px 32px 8px;color:var(--ink2);font:600 13px var(--sys)}
.fk-ps-l{flex:1;overflow:auto;margin:0 16px 16px;border-radius:20px;background:var(--fk-fill);align-self:stretch}
.fk-ps-l:empty{display:none}
.fk-ps-r{display:flex;align-items:center;gap:12px;min-height:56px;padding:0 18px;cursor:pointer;position:relative;color:var(--ink);font:400 17px var(--sys)}
.fk-ps-r+.fk-ps-r::before{content:"";position:absolute;top:0;left:18px;right:0;border-top:.5px solid var(--line)}
.fk-ps-r .tx{flex:1;min-width:0}
.fk-ps-r .cd{color:var(--ink2);font:400 15px var(--sys);font-variant-numeric:tabular-nums}
.fk-ps-r .ck{width:20px;color:var(--accent,#FF6F61);display:grid;place-items:center}
.fk-ps-r:active{background:var(--fk-fill-f)}
.fk-ps-e{margin:8px 16px;padding:16px 18px;border-radius:20px;background:var(--fk-fill);color:var(--ink2);font:400 15px var(--sys);display:none}
.fk-ps-e.on{display:block}
/* permission priming + consent */
.fk-prime{display:flex;flex-direction:column;align-items:center;text-align:center;padding:24px 16px 0;flex:1}
.fk-prime .ill{width:168px;height:168px;border-radius:44px;background:radial-gradient(80% 80% at 50% 30%,#3A2A20,#231D17);display:grid;place-items:center;color:var(--accent,#FF6F61);margin:36px 0 28px;box-shadow:inset 0 0 0 .5px rgba(242,235,223,.08)}
.fk-prime .ill svg{width:72px;height:72px}
.fk-prime h1{margin:0;font:700 30px/1.2 var(--sysd);color:var(--ink)}
.fk-prime p{margin:10px 0 0;color:var(--ink2);font:400 17px/1.4 var(--sys);max-width:30ch}
.fk-cs{border-radius:20px;background:var(--fk-fill);overflow:hidden}
.fk-cs .it{display:flex;gap:14px;padding:16px 18px;position:relative}
.fk-cs .it+.it::before{content:"";position:absolute;top:0;left:62px;right:0;border-top:.5px solid var(--line)}
.fk-cs .it .li{width:30px;height:30px;border-radius:8px;display:grid;place-items:center;background:var(--t,#5A4E42);color:#fff;flex:0 0 auto}
.fk-cs .it .li svg{width:18px;height:18px}
.fk-cs .it b{display:block;font:600 17px/1.3 var(--sys);color:var(--ink)}
.fk-cs .it span{display:block;margin-top:3px;font:400 15px/1.4 var(--sys);color:var(--ink2)}
.fk-cs .doc{display:flex;align-items:center;gap:12px;min-height:52px;padding:0 18px;cursor:pointer;position:relative;color:var(--ink);font:400 17px var(--sys)}
.fk-cs .doc+.doc::before{content:"";position:absolute;top:0;left:18px;right:0;border-top:.5px solid var(--line)}
.fk-cs .doc .tx{flex:1}.fk-cs .doc svg{width:13px;height:13px;color:var(--ink3)}
/* merchant (light) overrides of overlay surfaces */
#phone.fk-light .fk-is,#phone.fk-light .fk-ps{--fk-sheet:#F5F0E6}
#phone.fk-light .fk-is .grab,#phone.fk-light .fk-ps .grab{background:rgba(31,26,21,.2)}
#phone.fk-light .fk-kb{background:rgba(214,206,194,.96)}#phone.fk-light .fk-kb .k{background:#FFFDF8;color:#1F1A15}#phone.fk-light .fk-kb .k.w{background:#BDB3A5}
@media (prefers-reduced-motion:reduce){.fk-f .fk-l,.fk-dock,.fk-kb,.fk-cc,.fk-is,.fk-ps{transition:none}}
#phone.reduce-motion :is(.fk-f .fk-l,.fk-dock,.fk-kb,.fk-cc,.fk-is,.fk-ps){transition:none}
`;
  };
  let styleEl = null;
  FK.refresh = () => { if (!styleEl) { styleEl = document.createElement('style'); styleEl.id = 'fk-1219g'; } styleEl.textContent = css(); document.head.appendChild(styleEl); };

  /* ---------------- components ---------------- */
  const vattr = (o) => { const v = {}; ['req', 'min', 'max', 're', 'msg', 'same'].forEach((k) => { if (o[k] !== undefined) v[k] = o[k]; }); return Object.keys(v).length ? ` data-fkv='${esc(JSON.stringify(v))}'` : ''; };
  const cls = (o, extra) => ['fk-f', extra || '', o.value ? 'has' : '', o.focus ? 'foc' : '', o.error ? 'err' : ''].filter(Boolean).join(' ');
  const tail = (o) => {
    const c = o.max ? `<span class="fk-c">${(o.value || '').length}/${o.max}</span>` : '';
    const msg = `<div class="fk-m${o.error ? ' on' : ''}" role="alert">${ic('info', 16)}<span>${esc(o.error || '')}</span></div>`;
    const help = (o.help || c) ? `<div class="fk-h"><span class="fk-hl">${esc(o.help || '')}</span>${c}</div>` : '';
    return msg + help;
  };
  const ONE = { 年: 'Year', 月: 'Month', 日: 'Day' }; // single glyphs are not word-translated by the shell
  FK.field = (o) => {
    if (ONE[o.label] && P.lang && P.lang() === 'en') o = Object.assign({}, o, { label: ONE[o.label] });
    const kb = o.kb || (o.re === 'phone' || o.re === 'digits' || o.re === 'amount' ? 'num' : 'text');
    return `<label class="${cls(o, o.amount ? 'amt' : '')}" data-fk="${esc(o.k)}" data-kb="${kb}"${vattr(o)}${o.error ? ' data-touched="1"' : ''}>`
      + (o.pre ? `<span class="fk-pre">${esc(o.pre)}</span>` : '')
      + `<span class="fk-in"><span class="fk-l">${esc(o.label)}</span><input type="text" value="${esc(o.value || '')}" ${o.max ? `maxlength="${o.max + 10}"` : ''} inputmode="${kb === 'num' ? (o.re === 'amount' ? 'decimal' : 'numeric') : 'text'}" aria-label="${esc(o.label)}"${o.ph ? ` placeholder="${esc(o.ph)}"` : ''}${o.focus ? ' data-fk-autofocus' : ''} autocomplete="off"></span>`
      + `<button class="fk-x" type="button" aria-label="清除" tabindex="-1">${ic('fk-clear', 18)}</button>`
      + (o.act ? `<button class="fk-act" type="button"${o.act.on ? P.ui.attrs(o.act.on) : ''}${o.act.fk ? ` data-fk-act="${esc(o.act.fk)}"` : ''}${o.act.disabled ? ' disabled' : ''}>${esc(o.act.t)}</button>` : '')
      + (o.trail ? `<span class="fk-trail">${esc(o.trail)}</span>` : '')
      + `</label>` + (o.noTail ? '' : tail(o));
  };
  FK.area = (o) => `<label class="${cls(o, 'ta')}" data-fk="${esc(o.k)}" data-kb="text"${vattr(o)}${o.error ? ' data-touched="1"' : ''}><span class="fk-in"><span class="fk-l">${esc(o.label)}</span><textarea rows="${o.rows || 3}" aria-label="${esc(o.label)}"${o.ph ? ` placeholder="${esc(o.ph)}"` : ''}${o.focus ? ' data-fk-autofocus' : ''}>${esc(o.value || '')}</textarea></span><button class="fk-x" type="button" aria-label="清除" tabindex="-1" style="margin-top:14px">${ic('fk-clear', 18)}</button></label>` + tail(o);
  FK.pick = (o) => `<button type="button" class="${cls(o, 'pick')}" data-fk="${esc(o.k)}" data-fk-pick='${esc(JSON.stringify({ title: o.sheetTitle || o.label, items: o.items || [], search: o.search !== false }))}'${vattr(o)} aria-haspopup="dialog"><span class="fk-in"><span class="fk-l">${esc(o.label)}</span><span class="fk-v">${esc(o.value || '')}</span></span>${o.code ? `<span class="fk-trail">${esc(o.code)}</span>` : ''}<span class="fk-cv">${ic('chev', 14)}</span></button>` + (o.noTail ? '' : tail(o));
  FK.split = (fields, o) => `<div class="fk-split" style="--n:${fields.length}" data-fk-split>${fields.map((f) => { const g = Object.assign({ noTail: true }, f); return g.items ? FK.pick(g) : FK.field(g); }).join('')}</div>${o && o.help ? `<div class="fk-h"><span class="fk-hl">${esc(o.help)}</span></div>` : ''}${o && o.error ? `<div class="fk-m on">${ic('info', 16)}<span>${esc(o.error)}</span></div>` : ''}`;
  FK.otp = (o) => {
    const v = (o.value || '').split('');
    const box = (i) => `<input inputmode="numeric" maxlength="1" value="${esc(v[i] || '')}" aria-label="第 ${i + 1} 位"${o.focus && i === v.length ? ' class="foc" data-fk-autofocus' : ''} autocomplete="one-time-code">`;
    return `<div class="fk-otp${o.error ? ' err' : ''}" data-fk-otp="${o.k || 'code'}" data-kb="num">${[0, 1, 2].map(box).join('')}<i></i>${[3, 4, 5].map(box).join('')}</div>`
      + `<div class="fk-m${o.error ? ' on' : ''}" role="alert">${ic('info', 16)}<span>${esc(o.error || '')}</span></div>`
      + (o.resend === false ? '' : `<div class="fk-rs"><span>${esc(o.hint || '')}</span><button type="button" data-fk-resend="${o.wait == null ? 57 : o.wait}"${o.wait === 0 ? '' : ' disabled'}>${o.wait === 0 ? '重新发送' : `重新发送 00:${String(o.wait == null ? 57 : o.wait).padStart(2, '0')}`}</button></div>`);
  };
  FK.seg = (items, sel, k) => `<div class="fk-seg" style="--n:${items.length}" role="tablist" data-fk-seg="${esc(k || 'seg')}">${items.map((t, i) => `<button type="button" role="tab" class="${i === (sel || 0) ? 'sel' : ''}" aria-selected="${i === (sel || 0)}">${esc(t)}</button>`).join('')}</div>`;
  FK.toggle = (o) => `<div class="fk-tg${o.on ? ' on' : ''}" role="switch" aria-checked="${!!o.on}" tabindex="0" data-fk-tg="${esc(o.k || '')}"><div class="tx"><b>${esc(o.label)}</b>${o.sub ? `<span>${esc(o.sub)}</span>` : ''}</div><span class="fk-sw"></span></div>`;
  FK.media = (items, o) => `<div class="fk-media" style="--n:${items.length};--ar:${(o && o.ar) || 1}">${items.map((m) => `<button type="button" class="${m.img ? 'has' : ''}" ${m.img ? `style="background-image:url(${esc(m.img)})"` : ''} data-toast="${esc(m.toast || '已打开相册')}">${m.img ? '' : ic('plus', 22)}<span>${esc(m.t)}</span></button>`).join('')}</div>`;
  FK.note = (html, o) => `<div class="fk-note"${o && o.info ? ` data-fk-info='${esc(JSON.stringify(o.info))}'` : ''}>${ic('info', 18)}<div>${html}</div></div>`;
  FK.gt = (t) => `<div class="fk-gt">${esc(t)}</div>`;
  FK.btn = (b, kind) => `<button type="button" class="fk-btn ${kind}${b.busy ? ' busy' : ''}"${b.disabled ? ' aria-disabled="true"' : ''}${kind === 'pri' ? ' data-fk-submit' : ''}${b.then ? ` data-fk-then='${esc(JSON.stringify(b.then))}'` : ''}${b.on ? P.ui.attrs(b.on) : ''}${b.confirm ? ` data-fk-confirm='${esc(JSON.stringify(b.confirm))}'` : ''}${b.busy ? ' aria-busy="true"' : ''}><span>${esc(b.t)}</span></button>`;
  FK.dock = (o) => `<div class="fk-sp"></div><div class="fk-dock">${o.pri ? FK.btn(o.pri, 'pri') : ''}${o.sec ? FK.btn(o.sec, 'alt') : ''}${o.legal ? `<p class="fk-legal">${o.legal}</p>` : ''}</div>`;
  FK.kb = (kind) => kind === 'num'
    ? `<div class="fk-kb num" aria-hidden="true" translate="no">${[['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9'], ['', '0', '⌫']].map((r) => `<div class="r">${r.map((k) => `<span class="k${k === '' ? ' e' : ''}">${k}</span>`).join('')}</div>`).join('')}</div>`
    : `<div class="fk-kb" aria-hidden="true" translate="no">${['QWERTYUIOP', 'ASDFGHJKL', 'ZXCVBNM'].map((r, i) => `<div class="r">${i === 2 ? '<span class="k w">⇧</span>' : ''}${r.split('').map((k) => `<span class="k">${k}</span>`).join('')}${i === 2 ? '<span class="k w">⌫</span>' : ''}</div>`).join('')}<div class="r"><span class="k w">123</span><span class="k w">🌐</span><span class="k sp">space</span><span class="k w">return</span></div></div>`;

  /* ---------------- overlays ---------------- */
  const phone = () => document.getElementById('phone');
  FK.closeOv = () => { document.querySelectorAll('#phone > .fk-ov').forEach((o) => { o.classList.remove('on'); setTimeout(() => o.remove(), 260); }); };
  const overlay = (inner, immediate) => {
    FK.closeOv();
    const ov = document.createElement('div'); ov.className = 'fk-ov' + (immediate ? ' on' : ''); ov.innerHTML = `<div class="fk-dim" data-fk-close></div>${inner}`;
    phone().appendChild(ov); if (!immediate) requestAnimationFrame(() => requestAnimationFrame(() => ov.classList.add('on')));
    return ov;
  };
  FK.confirmHtml = (o) => `<div class="fk-cc" role="alertdialog" aria-label="${esc(o.title || '确认')}"><h3>${esc(o.title || '')}</h3><div class="val">${o.flag ? `<span class="fl">${esc(o.flag)}</span>` : ''}<span>${esc(o.value || '')}</span></div><p>${esc(o.legal || '')}</p><button type="button" class="fk-btn pri" data-fk-ok><span>${esc(o.ok || '确认')}</span></button><button type="button" class="fk-btn alt" data-fk-close><span>${esc(o.cancel || '返回')}</span></button></div>`;
  FK.infoHtml = (o) => `<div class="fk-is" role="dialog" aria-label="${esc(o.title)}"><div class="grab"></div><h3>${esc(o.title)}</h3><p>${esc(o.body)}</p><button type="button" class="fk-btn pri" data-fk-close><span>${esc(o.ok || '知道了')}</span></button></div>`;
  FK.pickHtml = (o, cur) => `<div class="fk-ps" role="dialog" aria-label="${esc(o.title)}"><div class="grab"></div><div class="fk-ps-hd"><button type="button" class="fk-close" data-fk-close aria-label="关闭">${ic('xmark', 17)}</button>${o.search !== false ? `<label class="fk-sf">${ic('fk-search', 17)}<input type="search" placeholder="搜索${esc(o.title)}" aria-label="搜索"></label>` : `<b style="font:600 17px var(--sys);color:var(--ink)">${esc(o.title)}</b>`}</div><div class="fk-ps-t">${esc(o.title)}</div><div class="fk-ps-l">${(o.items || []).map((it) => { const t = Array.isArray(it) ? it[0] : it; const c = Array.isArray(it) ? it[1] || '' : ''; return `<div class="fk-ps-r" role="option" data-v="${esc(t)}" data-c="${esc(c)}"><span class="tx">${esc(t)}</span><span class="cd">${esc(c)}</span><span class="ck">${t === cur ? ic('fk-check', 16) : ''}</span></div>`; }).join('')}</div><div class="fk-ps-e">没有结果 · 换个关键词</div></div>`;
  FK.openConfirm = (o, onOk, immediate) => { const ov = overlay(FK.confirmHtml(o), immediate); ov.querySelector('[data-fk-ok]').addEventListener('click', () => { FK.closeOv(); if (onOk) onOk(); }); return ov; };
  FK.openInfo = (o, immediate) => overlay(FK.infoHtml(o), immediate);
  FK.openPick = (o, field, immediate) => {
    const cur = field ? (field.querySelector('.fk-v') || {}).textContent : '';
    const ov = overlay(FK.pickHtml(o, cur), immediate);
    const q = ov.querySelector('.fk-sf input'); const rows = [...ov.querySelectorAll('.fk-ps-r')]; const em = ov.querySelector('.fk-ps-e');
    if (q) q.addEventListener('input', () => { const s = q.value.trim().toLowerCase(); let n = 0; rows.forEach((r) => { const hit = !s || (r.dataset.v + ' ' + r.dataset.c + ' ' + r.textContent).toLowerCase().includes(s); r.style.display = hit ? '' : 'none'; n += hit ? 1 : 0; }); em.classList.toggle('on', n === 0); });
    rows.forEach((r) => r.addEventListener('click', () => {
      if (field) { const v = field.querySelector('.fk-v'); v.textContent = r.dataset.v; const tr = field.querySelector('.fk-trail'); if (tr) tr.textContent = r.dataset.c; field.classList.add('has'); field.classList.remove('err'); const m = field.nextElementSibling; if (m && m.classList.contains('fk-m')) m.classList.remove('on'); field.dispatchEvent(new Event('fk-change', { bubbles: true })); }
      if (P.haptic) P.haptic('selection');
      FK.closeOv();
    }));
    return ov;
  };

  /* ---------------- validation + live binding ---------------- */
  const RE = { phone: /^1\d{10}$/, digits: /^\d+$/, amount: /^\d+(\.\d{1,2})?$/, taxid: /^[0-9A-Z]{15,20}$/, url: /^(https?:\/\/)?[\w-]+(\.[\w-]+)+(\/\S*)?$/i };
  const MSG = { req: '必填', phone: '请输入 11 位手机号', digits: '只能填数字', amount: '金额格式不对', taxid: '税号为 15–20 位数字或大写字母', url: '链接格式不对' };
  const valOf = (f) => { const i = f.querySelector('input,textarea'); return i ? i.value.replace(/\s/g, f.dataset.fkv && /phone|digits/.test(f.dataset.fkv) ? '' : ' ').trim() : ((f.querySelector('.fk-v') || {}).textContent || '').trim(); };
  FK.check = (f) => {
    let v; try { v = JSON.parse(f.dataset.fkv || '{}'); } catch (_) { v = {}; }
    const s = valOf(f);
    if (!s) return v.req ? (v.msg || MSG.req) : '';
    if (v.min && s.length < v.min) return v.msg || `至少 ${v.min} 个字符`;
    if (v.max && s.length > v.max) return `最多 ${v.max} 个字符`;
    if (v.re && RE[v.re] && !RE[v.re].test(s)) return v.msg || MSG[v.re];
    return '';
  };
  const showErr = (f, msg) => {
    f.classList.toggle('err', !!msg);
    let m = f.nextElementSibling; if (m && m.classList.contains('fk-m')) { m.classList.toggle('on', !!msg); const sp = m.querySelector('span'); if (sp && msg) sp.textContent = P.t ? P.t(msg) : msg; }
  };
  const formValid = (root) => [...root.querySelectorAll('.fk-f[data-fkv]')].every((f) => !FK.check(f)) && [...root.querySelectorAll('[data-fk-otp]')].every((o) => [...o.querySelectorAll('input')].every((i) => i.value));
  const refreshPri = (root) => { const b = root.querySelector('.fk [data-fk-submit]'); if (b && !b.classList.contains('busy')) b.setAttribute('aria-disabled', formValid(root) && !root.querySelector('.fk .fk-f.err, .fk .fk-otp.err') ? 'false' : 'true'); };
  let kbEl = null;
  const kbShow = (scr, kind) => {
    const ph = phone(); if (!ph) return;
    if (!kbEl || !kbEl.isConnected || !kbEl.classList.contains(kind === 'num' ? 'num' : 'txt')) {
      if (kbEl) kbEl.remove(); const w = document.createElement('div'); w.innerHTML = FK.kb(kind); kbEl = w.firstChild; kbEl.classList.add(kind === 'num' ? 'num' : 'txt'); ph.appendChild(kbEl);
      void kbEl.offsetWidth;
    }
    kbEl.classList.add('on'); scr.classList.add('fk-kbup');
  };
  const kbHide = (scr) => { if (kbEl) kbEl.classList.remove('on'); if (scr) scr.classList.remove('fk-kbup'); };
  FK.kbHide = kbHide;
  const run = (then, root) => {
    if (!then) return;
    if (then.toast) P.toast(then.toast);
    if (then.state) P.nav.setState(then.state);
    else if (then.push) P.nav.push(then.push, then.params || {});
    else if (then.back) P.nav.pop();
    else if (then.info) FK.openInfo(then.info);
  };
  FK.submit = (btn, root) => {
    if (btn.getAttribute('aria-disabled') === 'true') {
      root.querySelectorAll('.fk-f[data-fkv]').forEach((f) => { f.dataset.touched = '1'; showErr(f, FK.check(f)); });
      const first = root.querySelector('.fk-f.err input, .fk-f.err textarea'); if (first) first.focus();
      if (P.haptic) P.haptic('error'); return;
    }
    const go = () => {
      btn.classList.add('busy'); btn.setAttribute('aria-busy', 'true'); kbHide(root);
      let then = null; try { then = JSON.parse(btn.dataset.fkThen || 'null'); } catch (_) { /* none */ }
      setTimeout(() => { if (!root.isConnected) return; btn.classList.remove('busy'); btn.removeAttribute('aria-busy'); if (P.haptic) P.haptic('success'); run(then, root); }, 1100);
    };
    let cf = null; try { cf = JSON.parse(btn.dataset.fkConfirm || 'null'); } catch (_) { /* none */ }
    if (cf) {
      if (cf.from) { const f = root.querySelector(`[data-fk="${cf.from}"]`); if (f) { const s = valOf(f).replace(/\s/g, ''); cf.value = cf.fmt === 'phone' ? `${cf.prefix || '+86'} ${s.slice(0, 3)} ${s.slice(3, 7)} ${s.slice(7)}` : s; } }
      FK.openConfirm(cf, go);
    } else go();
  };
  FK.bind = (root) => {
    const scr = root.closest('.screen') || root;
    root.querySelectorAll('.fk-f:not(.pick)').forEach((f) => {
      const i = f.querySelector('input,textarea'); if (!i) return;
      const sync = () => {
        f.classList.toggle('has', !!i.value);
        const m = f.nextElementSibling; const h = m && m.classList.contains('fk-m') ? m.nextElementSibling : m;
        const cc = h && h.classList && h.classList.contains('fk-h') ? h.querySelector('.fk-c') : null;
        if (cc) { const mx = +cc.textContent.split('/')[1]; cc.textContent = `${i.value.length}/${mx}`; cc.classList.toggle('over', i.value.length > mx); }
        if (f.dataset.touched) showErr(f, FK.check(f)); refreshPri(root);
      };
      i.addEventListener('input', () => {
        if (f.closest('[data-fk-split]') && i.value.length >= (+i.getAttribute('data-adv') || 99)) { const all = [...f.closest('[data-fk-split]').querySelectorAll('input')]; const nx = all[all.indexOf(i) + 1]; if (nx) nx.focus(); }
        sync();
      });
      i.addEventListener('focus', () => { f.classList.add('foc'); kbShow(scr, f.dataset.kb); });
      i.addEventListener('blur', () => { f.classList.remove('foc'); if (f.dataset.fkv) { f.dataset.touched = '1'; showErr(f, FK.check(f)); } refreshPri(root);
        setTimeout(() => { if (!scr.contains(document.activeElement) || !document.activeElement.matches('input,textarea')) kbHide(scr); }, 60); });
      const x = f.querySelector('.fk-x'); if (x) x.addEventListener('mousedown', (e) => { e.preventDefault(); i.value = ''; sync(); i.focus(); });
      f.addEventListener('click', (e) => { if (!e.target.closest('.fk-x,.fk-act')) i.focus(); });
    });
    root.querySelectorAll('[data-fk-split] input').forEach((i, n, all) => { const lab = i.closest('.fk-f'); const lim = { 月: 2, 日: 2, 年: 4, Month: 2, Day: 2, Year: 4 }[(lab.querySelector('.fk-l') || {}).textContent]; if (lim) i.setAttribute('data-adv', lim); });
    root.querySelectorAll('.fk-f.pick').forEach((f) => f.addEventListener('click', () => { let o = {}; try { o = JSON.parse(f.dataset.fkPick); } catch (_) { /* none */ } FK.openPick(o, f); }));
    root.addEventListener('fk-change', () => refreshPri(root));
    root.querySelectorAll('[data-fk-otp]').forEach((o) => {
      const ins = [...o.querySelectorAll('input')];
      ins.forEach((i, n) => {
        i.addEventListener('focus', () => { i.classList.add('foc'); kbShow(scr, 'num'); });
        i.addEventListener('blur', () => { i.classList.remove('foc'); setTimeout(() => { if (!scr.contains(document.activeElement) || !document.activeElement.matches('input,textarea')) kbHide(scr); }, 60); });
        i.addEventListener('input', () => { i.value = i.value.replace(/\D/g, '').slice(-1); o.classList.remove('err'); const m = o.nextElementSibling; if (m) m.classList.remove('on'); if (i.value && ins[n + 1]) ins[n + 1].focus(); refreshPri(root);
          if (ins.every((x) => x.value)) { const b = root.querySelector('[data-fk-submit]'); if (b && o.dataset.auto !== 'off') setTimeout(() => FK.submit(b, root), 250); } });
        i.addEventListener('keydown', (e) => { if (e.key === 'Backspace' && !i.value && ins[n - 1]) { ins[n - 1].focus(); ins[n - 1].value = ''; refreshPri(root); } });
        i.addEventListener('paste', (e) => { const t = ((e.clipboardData && e.clipboardData.getData('text')) || '').replace(/\D/g, '').slice(0, 6); if (!t) return; e.preventDefault(); ins.forEach((x, k) => { x.value = t[k] || ''; }); (ins[t.length] || ins[5]).focus(); refreshPri(root); });
      });
    });
    root.querySelectorAll('[data-fk-resend]').forEach((b) => {
      let s = +b.dataset.fkResend; if (!s) return;
      const tick = () => { if (!b.isConnected) return; s -= 1; if (s <= 0) { b.disabled = false; b.textContent = P.t ? P.t('重新发送') : '重新发送'; return; } b.textContent = (P.t ? P.t('重新发送') : '重新发送') + ` 00:${String(s).padStart(2, '0')}`; setTimeout(tick, 1000); };
      setTimeout(tick, 1000);
      b.addEventListener('click', () => { if (b.disabled) return; P.toast('验证码已重新发送'); b.disabled = true; s = 60; tick(); });
    });
    root.querySelectorAll('[data-fk-seg]').forEach((g) => g.querySelectorAll('button').forEach((b) => b.addEventListener('click', () => { g.querySelectorAll('button').forEach((x) => { x.classList.toggle('sel', x === b); x.setAttribute('aria-selected', String(x === b)); }); if (P.haptic) P.haptic('selection'); g.dispatchEvent(new CustomEvent('fk-seg', { bubbles: true, detail: [...g.children].indexOf(b) })); })));
    root.querySelectorAll('[data-fk-tg]').forEach((t) => t.addEventListener('click', () => { t.classList.toggle('on'); t.setAttribute('aria-checked', String(t.classList.contains('on'))); if (P.haptic) P.haptic('selection'); }));
    root.querySelectorAll('[data-fk-act]').forEach((b) => b.addEventListener('click', (e) => { e.preventDefault(); e.stopPropagation(); const k = b.dataset.fkAct; if (k === 'sms') { if (b.disabled) return; let s = 57; b.disabled = true; P.toast('验证码已发送'); const t = () => { if (!b.isConnected) return; if (s <= 0) { b.disabled = false; b.textContent = P.t ? P.t('重新获取') : '重新获取'; return; } b.textContent = `${s}s`; s -= 1; setTimeout(t, 1000); }; t(); } else if (k === 'paste') { const i = b.closest('.fk-f').querySelector('input'); i.value = 'https://game.example.cn/neon-walk'; i.dispatchEvent(new Event('input')); P.toast('已粘贴'); } else if (k === 'local') { const i = b.closest('.fk-f').querySelector('input'); i.value = '138 0000 8001'; i.dispatchEvent(new Event('input')); } }));
    root.querySelectorAll('[data-fk-submit]').forEach((b) => b.addEventListener('click', () => FK.submit(b, root)));
    const af = root.querySelector('[data-fk-autofocus]'); if (af) setTimeout(() => { if (af.isConnected) { af.focus({ preventScroll: true }); const len = af.value.length; try { af.setSelectionRange(len, len); } catch (_) { /* n/a */ } } }, 80);
    refreshPri(root);
    // back on a form = glass circle (§5)
    const bb = scr.querySelector(':scope > .nav [data-back]'); if (bb) bb.classList.remove('plain');
  };
  // delegated: overlay close, info rows / help circles, confirm triggers
  document.addEventListener('click', (e) => {
    const c = e.target.closest('[data-fk-close]'); if (c && c.closest('.fk-ov')) { FK.closeOv(); return; }
    const inf = e.target.closest('[data-fk-info]'); if (inf) { let o = null; try { o = JSON.parse(inf.dataset.fkInfo); } catch (_) { o = FK.INFO[inf.dataset.fkInfo]; } if (typeof o === 'string') o = FK.INFO[o]; if (o) FK.openInfo(o); }
  });
  FK.INFO = {};

  /* ---------------- whole form for one state ---------------- */
  // spec: { title, sub, body: (st) => [html…], pri: {t, then, confirm}, sec, legal, glow }
  //   st: { empty, focus, filled, error, loading } booleans, plus v(k, value) that returns the value only when filled
  FK.form = (spec, state) => {
    const s = state || 'f-empty';
    const st = { empty: s === 'f-empty', focus: s === 'f-focused', filled: s === 'f-filled' || s === 'f-error' || s === 'f-loading', error: s === 'f-error', loading: s === 'f-loading', state: s };
    st.v = (val, focusVal) => (st.filled ? val : st.focus ? (focusVal || '') : '');
    const parts = spec.body(st);
    const pri = Object.assign({}, spec.pri, { busy: st.loading, disabled: st.empty || st.error || (st.focus && !spec.focusValid) });
    return `<div class="fk${spec.glow ? ' fk-glowp' : ''}" data-fk-form="${esc(spec.id || '')}" data-fk-state="${s}"><div class="lt">${esc(spec.title)}</div>${spec.sub ? `<p class="fk-sub">${esc(spec.sub)}</p>` : ''}<div class="fk-body">${parts.join('')}</div>${FK.dock({ pri, sec: spec.sec, legal: spec.legal })}</div>`;
  };
  // after render: glow class on the screen, keyboard for the focused state
  FK.after = (root, spec, state) => {
    const scr = root.closest('.screen') || root;
    FK.closeOv();
    if (spec.glow) scr.classList.add('fk-glow');
    FK.bind(root);
    if (state === 'html') { kbHide(scr); return; }
    if (state === 'f-focused') { const f = root.querySelector('[data-fk-autofocus]'); const kind = f && (f.closest('[data-kb]') || {}).dataset ? (f.closest('[data-kb]').dataset.kb) : 'text'; kbShow(scr, kind); }
    else kbHide(scr);
  };

  /* wrap a registered page so the five kit states (and optionally its own states mapped onto them) render the kit form */
  FK.forms = {};
  FK.wrap = (id, spec, o) => {
    const def = P.pages[id]; if (!def) { console.warn('fk: no page', id); return; }
    const opts = o || {}; const map = opts.map || {}; // own state → kit state (e.g. normal → f-empty, submitting → f-loading)
    spec.id = id; FK.forms[id] = spec;
    // extra: own or new states drawn with another spec, e.g. { code: { spec: codeSpec, as: 'f-focused' } } or { consent: { html, spec } }
    const ex = opts.extra || {};
    Object.keys(ex).forEach((k) => { if (def.states.indexOf(k) < 0) def.states.push(k); });
    const pick = (s) => (ex[s] ? { spec: ex[s].spec || spec, as: ex[s].as || 'f-empty', html: ex[s].html } : (FK.STATES.indexOf(s) >= 0 ? { spec, as: s } : (map[s] ? { spec, as: map[s] } : null)));
    FK.STATES.forEach((k) => { if (def.states.indexOf(k) < 0) def.states.push(k); });
    const r0 = def.render; const b0 = def.bind; const n0 = def.nav; const l0 = def.large;
    def.render = (ctx) => { const k = pick(ctx.state); if (!k) return r0(ctx); return k.html ? k.html(ctx) : FK.form(k.spec, k.as); };
    def.bind = (root, ctx) => {
      const k = pick(ctx.state);
      if (k) { FK.after(root, k.spec, k.html ? 'html' : k.as); if (k.spec.bind) k.spec.bind(root, ctx, k.as); return; }
      if (b0) b0(root, ctx);
      // the page's own entry button into the kit form (e.g. 填写申诉 → f-empty)
      (opts.entries || []).forEach(([st, text, to]) => { if (ctx.state !== st) return; [...root.querySelectorAll('button,.btn,[role="button"]')].filter((b) => b.textContent.trim() === text || b.textContent.trim() === (P.t ? P.t(text) : text)).forEach((b) => {
        [...b.attributes].forEach((a) => { if (/^data-(push|state|sheet|dialog|toast|asheet|busy)/.test(a.name)) b.removeAttribute(a.name); });
        b.addEventListener('click', (e) => { e.stopPropagation(); e.preventDefault(); P.nav.setState(to || 'f-empty'); }, true); }); });
    };
    def.nav = (ctx) => {
      const base = typeof n0 === 'function' ? n0(ctx) : n0;
      const k = pick(ctx.state);
      if (!k) return base;
      const sp = k.spec;
      const n = Object.assign({}, base || {}); delete n.left; n.clear = false; n.title = sp.navTitle !== undefined ? sp.navTitle : ''; n.back = true;
      n.right = sp.help ? [{ icon: 'fk-help', label: '帮助', on: { 'fk-info': JSON.stringify(sp.help) } }] : [];
      return n;
    };
    if (l0 === false) def.large = undefined;
    const reg = P.review && P.review[id];
    const note = `12-19 owner-1219g：表单按现版 Revolut 模式重做（胶囊填充字段、浮动标签、清除、提示 + 计数、行内红色错误、底部白色主按钮 + 灰色次按钮、提交中）；五个表单状态 空 / 输入中 / 已填 / 出错 / 提交中`;
    if (P.review) P.review[id] = Object.assign({ kind: 'redesign', status: 'pending', date: '12-19' }, reg || {}, { note: (reg && reg.note ? reg.note + '。' : '') + note, g1219: true });
  };

  /* symmetry normaliser (§2): lanes hard-code a 20 pt side margin in their own kits (r2 / r3 / r4 / r5 / clubs-b …).
     Any block whose two side margins (or the two side paddings of a full-width container) are both 20 becomes 16, and
     card corners of 22 / 26 become the one card radius 20. Runs after every render; review pages keep their layout. */
  const SKIP = '.nav, .fk-kb, .fk, .tabbar, .status, [class*="seal"], [class*="stamp"], svg, img, i';
  FK.sym = (root) => {
    if (!root || !root.querySelectorAll) return;
    const scr = root.classList && root.classList.contains('screen') ? root : root.closest && root.closest('.screen');
    if (scr && FK.KEEP.indexOf(scr.dataset.page) >= 0) return;
    const all = root.querySelectorAll('*'); const sr = (scr || root).getBoundingClientRect(); const W = sr.width || 402;
    for (let n = 0; n < all.length; n += 1) {
      const e = all[n]; if (e.closest(SKIP)) continue;
      const cs = getComputedStyle(e);
      if (cs.marginLeft === '20px' && cs.marginRight === '20px') { e.style.setProperty('margin-left', 'var(--fk-m,16px)', 'important'); e.style.setProperty('margin-right', 'var(--fk-m,16px)', 'important'); }
      // full-bleed children of a 20 pt container (margin −20) follow it to −16
      if (cs.marginLeft === '-20px' && cs.marginRight === '-20px') { e.style.setProperty('margin-left', 'calc(-1 * var(--fk-m,16px))', 'important'); e.style.setProperty('margin-right', 'calc(-1 * var(--fk-m,16px))', 'important'); }
      if (cs.paddingLeft === '20px' && cs.paddingRight === '20px') { const r = e.getBoundingClientRect(); const x = r.left - sr.left; if (r.width >= W - 1 && x > -1 && x < 1) { e.style.setProperty('padding-left', 'var(--fk-m,16px)', 'important'); e.style.setProperty('padding-right', 'var(--fk-m,16px)', 'important'); } }
      if ((cs.borderTopLeftRadius === '22px' || cs.borderTopLeftRadius === '26px') && cs.borderTopLeftRadius === cs.borderBottomRightRadius && e.offsetWidth >= 300 && e.offsetHeight > 60) e.style.setProperty('border-radius', '20px', 'important');
    }
  };
  let symQ = new Set(); let symT = 0;
  const symLater = (el) => { symQ.add(el); if (symT) return; symT = requestAnimationFrame(() => { symT = 0; const q = [...symQ]; symQ = new Set(); q.forEach((x) => { if (x.isConnected) FK.sym(x); }); }); };

  /* boot: re-append our sheet last, phone light flag for merchant tops, drop overlays + keyboard on navigation */
  const start0 = P.start;
  P.start = function () {
    FK.refresh();
    const r = start0.apply(this, arguments);
    const st = document.getElementById('stack'); const ph = phone();
    if (st && ph) new MutationObserver(() => {
      const tops = st.querySelectorAll(':scope > .screen:not(.out)'); const top = tops[tops.length - 1]; if (!top) return;
      ph.classList.toggle('fk-light', FK.MERCHANT.indexOf(top.dataset.page) >= 0 || !!top.querySelector('.a1-light-mark'));
      if (!top.querySelector('.fk')) { kbHide(null); FK.closeOv(); }
    }).observe(st, { childList: true });
    // normalise every screen as it is rendered, and later inserts inside it (lists, panes)
    if (st) new MutationObserver((ms) => { ms.forEach((m) => m.addedNodes.forEach((x) => { if (x.nodeType !== 1) return; const sc = x.classList.contains('screen') ? x : x.closest('.screen'); if (sc) symLater(x.classList.contains('screen') ? x : (x.parentElement || x)); })); }).observe(st, { childList: true, subtree: true });
    if (st) st.querySelectorAll(':scope > .screen').forEach((x) => symLater(x));
    const sh = document.getElementById('sheet'); if (sh) new MutationObserver(() => symLater(sh)).observe(sh, { childList: true });
    return r;
  };
})(window.Proto);
