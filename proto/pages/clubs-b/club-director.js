/* clubs-b · 活动详情 / 导演台.
   Phase 1: exact restoration of the owner's Figma frames in proto/refs/figma-director (ground truth, above the
   mini-program). H4 (进行中) is the main state; H3 / H5 / H6 / D1 / D9 / E1 are states; C1-C3, J6, J8, D4-D8 and the
   two-layer broadcast are sheets; D2 / E2 are T2 centred confirms. Scoped .cdirect-* only.
   No second back button, no WeChat capsule, no tab bar — the phone shell draws those. */
(function (P) {
  'use strict';
  const B = P.clubsB;
  const { ui } = P;
  const esc = P.esc;

  /* thin-stroke glyphs drawn to the Figma frames */
  const svg = (s, body, vb) => `<svg width="${s}" height="${s}" viewBox="${vb || '0 0 24 24'}" aria-hidden="true">${body}</svg>`;
  const G = {
    cup: (s) => svg(s, '<path fill="none" stroke="currentColor" stroke-width="1.7" stroke-linejoin="round" d="M4.5 10h12v3.6a5 5 0 0 1-5 5h-2a5 5 0 0 1-5-5V10z"/><path fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" d="M16.5 11.2h1.3a2.3 2.3 0 0 1 0 4.6h-1.6M8 3.8l-.6 3.4M11 3.8l-.6 3.4M14 3.8l-.6 3.4"/>'),
    people: (s) => svg(s, '<circle cx="12" cy="9" r="3.2" fill="none" stroke="currentColor" stroke-width="1.7"/><path fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" d="M5.8 19.5a6.4 6.4 0 0 1 12.4 0M6.7 4.6a2.6 2.6 0 0 0-.2 5M17.3 4.6a2.6 2.6 0 0 1 .2 5M3 15.6a4.6 4.6 0 0 1 2.6-2.8M21 15.6a4.6 4.6 0 0 0-2.6-2.8"/>'),
    code: (s) => svg(s, '<rect x="3.5" y="4.5" width="17" height="15" rx="2.6" fill="none" stroke="currentColor" stroke-width="1.7"/><circle cx="16" cy="9" r="1.3" fill="currentColor"/>'),
    pencil: (s) => svg(s, '<path fill="none" stroke="currentColor" stroke-width="1.7" stroke-linejoin="round" d="M15.2 4.8l4 4L9 19H5v-4L15.2 4.8z"/><path fill="none" stroke="currentColor" stroke-width="1.7" d="M13 7l4 4"/>'),
    cal: (s) => svg(s, '<rect x="4" y="5.5" width="16" height="14.5" rx="2.4" fill="none" stroke="currentColor" stroke-width="1.6"/><path stroke="currentColor" stroke-width="1.6" stroke-linecap="round" d="M4 10h16M8.5 3.5v3.4M15.5 3.5v3.4"/>'),
    clock: (s) => svg(s, '<circle cx="12" cy="12" r="8.4" fill="none" stroke="currentColor" stroke-width="1.6"/><path fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" d="M12 7.6V12h3.6"/>'),
    info: (s) => svg(s, '<circle cx="12" cy="12" r="8.6" fill="none" stroke="currentColor" stroke-width="1.6"/><path stroke="currentColor" stroke-width="1.8" stroke-linecap="round" d="M12 11v5.4M12 7.7v.1"/>'),
    chev: (s) => svg(s, '<path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" d="M10 7l5 5-5 5"/>'),
    back: (s) => svg(s, '<path fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" d="M14.5 6l-6 6 6 6"/>'),
    x: (s) => svg(s, '<path stroke="currentColor" stroke-width="1.7" stroke-linecap="round" d="M5.5 5.5l13 13M18.5 5.5l-13 13"/>'),
    copy: (s) => svg(s, '<rect x="8" y="7.5" width="11" height="13" rx="2" fill="currentColor"/><path fill="none" stroke="currentColor" stroke-width="1.8" d="M15.5 5.5V5a1.5 1.5 0 0 0-1.5-1.5H6.5A1.5 1.5 0 0 0 5 5v10a1.5 1.5 0 0 0 1.5 1.5H6"/>'),
  };
  const COVER = 'assets/topic-template/covers/topic-fe-night.jpg';
  const TITLE = '外滩夜行 · 霓虹拾光';

  if (!document.getElementById('cdirect-style')) {
    const st = document.createElement('style');
    st.id = 'cdirect-style';
    st.textContent = `
.screen[data-page="club-director"]{background:#0A0A0B;color:#F8F8F8}
.screen[data-page="club-director"]>.amb{display:none}
.cdirect{--ink:#F8F8F8;--ink2:#B7B7B7;--ink3:#919191;--ink4:#868686;--card:#1C1C1E;--raised:#2A2A2C;--stat:#3B3B3D;--btn:#4D4D4D;--ok:#12B886;--warn:#D58300;--bad:#E5484D}
.cdirect-sheet,.dialog.cdirect-t2{--ink:#F8F8F8;--ink2:#B7B7B7;--ink3:#919191;--ink4:#868686;--card:#1C1C1E;--raised:#2A2A2C;--stat:#3B3B3D;--btn:#4D4D4D;--ok:#12B886;--warn:#D58300;--bad:#E5484D}
/* H3-H6 · hero */
.cdirect-hero{position:relative;margin-top:-46px;height:241px;background:linear-gradient(180deg,#181521 0%,#252033 55%,#0F0D15 100%)}
.cdirect-headrow{display:flex;align-items:flex-start;justify-content:space-between;margin-top:-42px;padding:0 16px;position:relative}
.cdirect-cover{box-sizing:border-box;width:64px;height:64px;border:3px solid #0A0A0B;border-radius:15px;background:#2A2A2C center/cover no-repeat}
.cdirect-status{display:inline-flex;align-items:center;gap:6px;height:28px;padding:0 10px;border-radius:14px;background:rgba(0,0,0,.6);font:600 12px/1 var(--sys);color:var(--ink)}
.cdirect-status i{width:6px;height:6px;border-radius:50%;background:var(--ok)}
.cdirect-status.is-end i{background:var(--ink3)}
.cdirect-name{margin:13px 16px 0;font:700 22px/30px var(--sysd);letter-spacing:.2px;color:var(--ink)}
.cdirect-meta{display:flex;flex-wrap:wrap;gap:4px 12px;margin:3px 16px 0;color:var(--ink3);font:400 13px/18px var(--sys)}
.cdirect-meta span{display:inline-flex;align-items:center;gap:6px}
.cdirect-meta svg{flex:0 0 auto}
.cdirect-tags{display:flex;flex-wrap:wrap;gap:8px;margin:16px 16px 0}
.cdirect-tag{box-sizing:border-box;display:inline-flex;align-items:center;height:26px;padding:0 11px;border-radius:13px;border:1px solid #343435;color:var(--ink3);font:400 13px/1 var(--sys)}
.cdirect-rounds{display:grid;grid-template-columns:repeat(4,90px);justify-content:center;margin:41px 0 0}
.cdirect-round{display:flex;flex-direction:column;align-items:center;gap:9px;padding:0;border:0;background:none;color:var(--ink);cursor:pointer;font:inherit}
.cdirect-round .ic{width:52px;height:52px;border-radius:50%;background:var(--btn);display:grid;place-items:center;transition:transform .18s var(--ease)}
.cdirect-round:active .ic{transform:scale(.94)}
.cdirect-round em{font:400 13px/18px var(--sys);font-style:normal;color:var(--ink)}
/* sections */
.cdirect-body{padding:13px 16px 152px}
.cdirect-sec{display:flex;align-items:center;justify-content:space-between;height:26px;margin:22px 0 12px}
.cdirect-sec b{font:700 18px/26px var(--sysd);color:var(--ink)}
.cdirect-jump{display:inline-flex;align-items:center;gap:3px;margin-right:20px;border:0;background:none;color:var(--ink3);font:400 13px/1 var(--sys);cursor:pointer;padding:0}
.cdirect-stats{display:grid;grid-template-columns:repeat(3,1fr);gap:11px}
.cdirect-stat{box-sizing:border-box;min-height:84px;padding:17px 14px 12px;border-radius:12px;background:var(--stat)}
.cdirect-stat b{display:block;font:700 28px/32px var(--sysd);font-variant-numeric:tabular-nums;color:var(--ink)}
.cdirect-stat span{display:block;margin-top:4px;font:400 12px/18px var(--sys);color:var(--ink2)}
.cdirect-theme{display:flex;gap:12px;box-sizing:border-box;width:100%;height:116px;padding:10px;border:0;border-radius:14px;background:var(--card);color:inherit;text-align:left;cursor:pointer;font:inherit}
.cdirect-theme .cv{width:96px;height:96px;border-radius:10px;background:#2A2A2C center/cover no-repeat;flex:0 0 auto}
.cdirect-theme .tx{min-width:0;padding-top:0}
.cdirect-theme .tx b{display:block;font:700 16px/22px var(--sys);color:var(--ink)}
.cdirect-theme .tx>span{display:block;margin-top:1px;font:400 12px/17px var(--sys);color:var(--ink2)}
.cdirect-pills{display:flex;gap:6px;margin-top:6px}
.cdirect-soft{display:inline-flex;align-items:center;height:21px;padding:0 8px;border-radius:11px;background:var(--raised);color:var(--ink);font:500 11px/1 var(--sys)}
.cdirect-soft.ok{color:var(--ok)}
.cdirect-open{display:inline-flex;align-items:center;gap:3px;margin-top:6px;color:var(--ink);font:600 13px/18px var(--sys)}
.cdirect-next{padding:19px 20px 44px 20px;border-radius:18px;background:var(--card)}
.cdirect-slot{display:flex;align-items:flex-start;gap:12px}
.cdirect-slot+.cdirect-slot{margin-top:22px}
.cdirect-slot i{width:8px;height:8px;margin:7px 0 0 0;border-radius:50%;background:var(--ink);flex:0 0 auto}
.cdirect-slot .tx{flex:1;min-width:0}
.cdirect-slot .tx b{display:block;font:700 15px/22px var(--sys);color:var(--ink)}
.cdirect-slot .tx span{display:block;font:400 13px/20px var(--sys);color:var(--ink3)}
.cdirect-slot .tx span+span{font-size:12px;line-height:21px;color:var(--ink4)}
.cdirect-kind{flex:0 0 auto;display:inline-flex;align-items:center;height:24px;padding:0 10px;border-radius:12px;background:var(--btn);color:var(--ink);font:400 12px/1 var(--sys)}
.cdirect-tools{display:flex;flex-wrap:wrap;gap:8px;margin-top:20px}
.cdirect-tool{height:32px;padding:0 14px;border:0;border-radius:16px;background:var(--card);color:var(--ink2);font:400 13px/1 var(--sys);cursor:pointer}
/* fixed bottom bar */
.cdirect-foot{position:sticky;bottom:0;z-index:15;padding:0 16px 31px;background:#0A0A0B;border-top:1px solid #1D1D1E}
.cdirect-rules{display:flex;align-items:center;justify-content:center;gap:5px;width:100%;height:43px;padding:0;border:0;background:none;color:var(--ink4);font:400 13px/1 var(--sys);cursor:pointer}
.cdirect-pill{display:flex;align-items:center;justify-content:center;width:100%;height:55px;padding:0 16px;border:0;border-radius:28px;background:#F8F8F8;color:#0A0A0A;font:600 16px/1 var(--sys);cursor:pointer;transition:transform .18s var(--ease)}
.cdirect-pill:active{transform:scale(.98)}
.cdirect-pill.sm{height:48px;border-radius:24px}
.cdirect-pill.is-off{opacity:.4;pointer-events:none}
/* D1 / D9 / E1 pages */
.cdirect-page{padding:0 16px 40px}
.cdirect-kicker{margin:22px 0 0}
.cdirect-kicker b{display:block;font:700 16px/22px var(--sysd);color:var(--ink)}
.cdirect-kicker span{display:block;margin-top:12px;font:400 12px/17px var(--sys);color:var(--ink3)}
.cdirect-kicker+.cdirect-card,.cdirect-kicker+.cdirect-metrics{margin-top:10px}
.cdirect-kicker:not(:has(span))+.cdirect-card{margin-top:16px}
/* inset cards and rows (pages + sheets) */
.cdirect-card{border-radius:14px;background:var(--card);overflow:hidden}
.cdirect-sheet .cdirect-card{background:var(--raised)}
.cdirect-row{box-sizing:border-box;position:relative;display:flex;align-items:center;gap:12px;width:100%;min-height:44px;padding:0 14px;border:0;background:none;color:inherit;text-align:left;font:inherit;cursor:pointer}
.cdirect-row.two{min-height:61px;padding-top:8px;padding-bottom:8px}
.cdirect-row.h48{min-height:48px}
.cdirect-row.h50{min-height:50px}
div.cdirect-row{cursor:default}
.cdirect-row.is-on{background:rgba(255,255,255,.05)}
.cdirect-row+.cdirect-row::before{content:"";position:absolute;left:14px;right:14px;top:0;height:1px;background:#3A3A3C}
.cdirect-row .tx{flex:1;min-width:0}
.cdirect-row .tx b{display:block;font:400 15px/21px var(--sys);color:var(--ink)}
.cdirect-row .tx span{display:block;margin-top:1px;font:400 12px/17px var(--sys);color:var(--ink3)}
.cdirect-row .v{flex:0 0 auto;font:400 15px/21px var(--sys);font-variant-numeric:tabular-nums;color:var(--ink3)}
.cdirect-row .v.hi{color:var(--ink)}
.cdirect-row .v.ok{color:var(--ok)}
.cdirect-row .v.warn{color:var(--warn)}
.cdirect-row .v.bad{color:var(--bad)}
.cdirect-row .v.plus{font-size:17px;color:var(--ink)}
.cdirect-row .chev{flex:0 0 auto;color:#898989;margin-right:-4px}
.cdirect-warn{margin:12px 0 0;text-align:center;font:400 12px/17px var(--sys);color:var(--warn)}
.cdirect-cap{margin:22px 0 0;font:400 12px/18px var(--sys);color:var(--ink3)}
.cdirect-metrics{display:grid;grid-template-columns:repeat(3,1fr);gap:11px}
.cdirect-metrics div{box-sizing:border-box;min-height:78px;padding:17px 14px 10px;border-radius:14px;background:var(--stat)}
.cdirect-metrics b{display:block;font:700 24px/28px var(--sysd);font-variant-numeric:tabular-nums}
.cdirect-metrics span{display:block;margin-top:5px;font:400 12px/17px var(--sys);color:var(--ink2)}
.cdirect-page .cdirect-pill{margin-top:24px}
/* T1 bottom sheets (00 rules: title left + ✕ right, glass rgba(28,28,30,.82) + blur 12, z 800) */
.sheet:has(.cdirect-sheet),.sheet.full:has(.cdirect-sheet),.sheet.large:has(.cdirect-sheet){left:0;right:0;bottom:0;top:auto;max-height:calc(100% - 60px);padding:0;border:0;border-radius:24px 24px 0 0;background:rgba(28,28,30,.82);backdrop-filter:blur(12px);-webkit-backdrop-filter:blur(12px);box-shadow:none}
.sheet:has(.cdirect-sheet.tall){top:60px}
.sheet:has(.cdirect-sheet.layer){top:94px;background:#171719}
.sheet:has(.cdirect-sheet)>.grab{position:sticky;top:0;margin:0;padding:10px 0 0;height:14px;box-sizing:content-box}
.sheet:has(.cdirect-sheet)>.grab::before{left:0;right:0;top:0;height:24px;background:#171719;backdrop-filter:none;-webkit-backdrop-filter:none;-webkit-mask-image:none;mask-image:none}
.sheet:has(.cdirect-sheet)>.grab::after{width:40px;height:4px;border-radius:2px;background:#4D4D4D}
.cdirect-sheet{position:relative;padding:0 0 28px;color:var(--ink)}
.cdirect-sh{display:flex;align-items:center;justify-content:space-between;gap:12px;height:56px;padding:0 5px 0 16px}
.cdirect-sh h4{margin:0!important;text-align:left;font:700 20px/28px var(--sysd)!important;color:var(--ink)}
.cdirect-sh .lead{display:flex;align-items:center;gap:2px;margin-left:-8px}
.cdirect-x{width:44px;height:44px;border:0;border-radius:22px;display:grid;place-items:center;background:none;color:#CECECE;cursor:pointer;flex:0 0 auto;padding:0}
.sheet .cdirect-sh .cdirect-x[aria-label]{width:44px!important;height:44px!important;min-width:44px!important;border:0!important;border-radius:22px!important;background:none!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important;box-shadow:none!important;color:#CECECE!important;animation:none}
.sheet .cdirect-sh .cdirect-x[aria-label] svg{width:16px!important;height:16px!important}
.sheet .cdirect-sheet.layer .cdirect-sh .cdirect-x[aria-label] svg{width:20px!important;height:20px!important}
.cdirect-bk{width:28px;height:44px;border:0;background:none;color:var(--ink);display:grid;place-items:center;cursor:pointer;padding:0}
.cdirect-pad{padding:0 16px}
.cdirect-gap{height:17px}
.cdirect-lab{display:block;margin:18px 16px 10px;font:400 12px/16px var(--sys);color:var(--ink3)}
.cdirect-sh+.cdirect-lab{margin-top:18px}
.cdirect-chips{display:flex;flex-wrap:wrap;gap:8px;padding:0 16px}
.cdirect-chip{height:34px;padding:0 15px;border:0;border-radius:17px;background:var(--btn);color:var(--ink);font:400 14px/1 var(--sys);cursor:pointer}
.cdirect-chip.is-on{background:#F8F8F8;color:#0A0A0A;font-weight:600}
.cdirect-chips.fill{display:grid;grid-template-columns:repeat(4,1fr);gap:10px}
.cdirect-chips.fill .cdirect-chip{padding:0;background:var(--raised);color:var(--ink3);font-size:15px}
.cdirect-chips.fill .cdirect-chip.is-on{background:#F8F8F8;color:#0A0A0A}
.cdirect-sheet .cdirect-pill{margin-top:20px}
.cdirect-foot2{margin:10px 16px 0;text-align:center;font:400 11px/16px var(--sys);color:var(--ink3)}
.cdirect-foot2.warn{color:var(--warn)}
.cdirect-note{margin:14px 16px 0;font:400 12px/18px var(--sys);color:var(--ink3)}
.cdirect-band{height:8px;margin-top:22px;background:#141416}
/* C1 成员 / C2 商家 */
.cdirect-counts{display:flex;gap:0;padding:0 16px;font:400 13px/18px var(--sys);color:var(--ink3)}
.cdirect-counts span{min-width:70px;padding-right:8px;box-sizing:border-box;flex:0 0 auto;white-space:nowrap}
.cdirect-counts span:nth-child(2){min-width:80px}
.cdirect-counts .warn{color:var(--warn)}
.cdirect-counts .ok{color:var(--ok)}
.cdirect-mem{display:flex;align-items:center;gap:16px;padding:0 16px}
.cdirect-mem .in{flex:1;min-width:0;display:flex;align-items:flex-start;gap:12px;padding:14px 0}
.cdirect-mem+.cdirect-mem .in{box-shadow:inset 0 1px 0 #3A3A3C}
.cdirect-av{width:44px;height:44px;border-radius:50%;background:#141416;display:grid;place-items:center;font:400 15px/1 var(--sys);color:var(--ink3);flex:0 0 auto}
.cdirect-mem .tx{flex:1;min-width:0}
.cdirect-mem .tx b{display:block;font:700 16px/22px var(--sys);color:var(--ink)}
.cdirect-mem .tx span{display:block;font:400 14px/21px var(--sys);color:var(--ink)}
.cdirect-mem .tx span.dim{font-size:13px;color:var(--ink3)}
.cdirect-phone{display:inline-flex!important;align-items:center;gap:6px}
.cdirect-copy{width:22px;height:22px;border:0;background:transparent;color:#8A8A8A;display:inline-grid;place-items:center;cursor:pointer;padding:0}
.cdirect-st{text-align:right;flex:0 0 auto}
.cdirect-st b{display:block;font:500 14px/20px var(--sys)}
.cdirect-st span{display:block;margin-top:4px;font:400 13px/18px var(--sys);color:var(--ink3)}
.cdirect-st .ok{color:var(--ok)}
.cdirect-st .warn{color:var(--warn)}
.cdirect-entry{display:flex;align-items:center;gap:8px;width:100%;margin:0;padding:22px 16px 20px;border:0;background:none;color:inherit;text-align:left;cursor:pointer;font:inherit}
.cdirect-entry .tx{flex:1}
.cdirect-entry b{display:block;font:700 16px/22px var(--sys)}
.cdirect-entry span{display:block;margin-top:2px;font:400 13px/18px var(--sys);color:var(--ink3)}
.cdirect-entry .chev{color:#898989}
/* C3 更多 */
.cdirect-list{padding:0 16px}
.cdirect-list .cdirect-row{padding:10px 0;min-height:64px}
.cdirect-list .cdirect-row+.cdirect-row::before{left:0;right:0}
.cdirect-list .cdirect-row .tx b{font-size:16px;line-height:22px}
.cdirect-list .cdirect-row .tx span{margin-top:2px}
.cdirect-list .cdirect-lab{margin:18px 0 0}
.cdirect-list .cdirect-row.tog{min-height:60px}
.cdirect-list .cdirect-lab+.cdirect-row::before{display:none}
.cdirect-tog{width:52px;height:30px;border:0;border-radius:15px;background:#3A3A3C;position:relative;cursor:pointer;flex:0 0 auto;padding:0;transition:background .25s}
.cdirect-tog::after{content:"";position:absolute;top:2px;left:2px;width:26px;height:26px;border-radius:50%;background:#F8F8F8;transition:transform .3s var(--spring)}
.cdirect-tog.on{background:#22C55E}
.cdirect-tog.on::after{transform:translateX(22px)}
.cdirect-end{display:block;width:100%;padding:22px 16px 0;border:0;background:none;color:inherit;text-align:left;cursor:pointer;font:inherit}
.cdirect-end b{display:block;font:700 16px/22px var(--sys);color:var(--bad)}
.cdirect-end span{display:block;margin-top:4px;font:400 13px/18px var(--sys);color:var(--ink2)}
/* J6 团码 */
.cdirect-qrcard{margin:0 16px;padding:28px 0 22px;border-radius:16px;background:var(--raised);text-align:center}
.cdirect-qr{display:block;width:200px;height:200px;margin:0 auto;border-radius:16px;background:#F8F8F8}
.cdirect-qr-t{display:block;margin-top:14px;font:700 16px/22px var(--sys)}
.cdirect-qr-m{margin:9px 0 0;font:400 13px/18px var(--sys);color:var(--ink2)}
/* D7 / two-layer broadcast */
.cdirect-input{box-sizing:border-box;display:block;width:calc(100% - 32px);margin:0 16px;height:44px;padding:0 14px;border:0;border-radius:12px;background:var(--raised);color:var(--ink2);font:400 14px/44px var(--sys);outline:none}
.cdirect-sheet.layer{min-height:calc(874px - 94px - 34px);display:flex;flex-direction:column;padding-bottom:34px;box-sizing:border-box}
.cdirect-sheet.layer .cdirect-spacer{flex:1;min-height:24px}
.cdirect-sheet.layer .cdirect-chips{margin-top:2px}
/* J8 rules */
.cdirect-rule .cdirect-card{margin:0 16px;border-radius:16px}
.cdirect-rule .cdirect-row{align-items:flex-start;padding:15px 14px 16px}
.cdirect-rule .cdirect-row .tx b{font:700 15px/22px var(--sys)}
.cdirect-rule .cdirect-row .tx span{margin-top:4px;font:400 12px/18px var(--sys);color:var(--ink2)}
.cdirect-rule .cdirect-row.warn .tx b{color:var(--warn)}
.cdirect-rule .cdirect-row.bad .tx b{color:var(--bad)}
.cdirect-intro{margin:-6px 16px 0;font:400 13px/18px var(--sys);color:var(--ink2)}
.cdirect-sk{padding:16px}
.cdirect-sk i{display:block;height:64px;margin:0 0 10px;border-radius:14px;background:#1C1C1E}
/* T2 centred confirm (00 rules: no top bar, no ✕, 311 wide, r18, #4D4D4D, z 900) */
.dialog.cdirect-t2{width:311px!important;left:50%!important;right:auto!important;box-sizing:border-box;background:#4D4D4D!important;border:0!important;border-radius:18px!important;padding:24px 20px 24px!important;text-align:left;backdrop-filter:none!important;-webkit-backdrop-filter:none!important}
.dialog.cdirect-t2.on{transform:translate(-50%,-50%) scale(1)}
.dialog.cdirect-t2:not(.on){transform:translate(-50%,-50%) scale(1.08)}
.dialog.cdirect-t2 b{font:700 17px/24px var(--sysd)!important;margin:0!important;color:var(--ink)}
.dialog.cdirect-t2 p{margin:8px 0 0!important;color:var(--ink2);font-size:13px!important;line-height:17px!important}
.dialog.cdirect-t2 .acts{display:grid!important;grid-template-columns:1fr 1fr;gap:11px!important;margin-top:24px}
.cdirect-t2btn{height:44px;border:0;border-radius:22px;background:#252527;color:#fff;font:400 15px/1 var(--sys);cursor:pointer}
.cdirect-t2btn.danger{background:var(--bad)}
`;
    document.head.appendChild(st);
  }

  const dialogEl = document.getElementById('dialog');
  if (dialogEl && !dialogEl.dataset.cdirectWatch) {
    dialogEl.dataset.cdirectWatch = '1';
    new MutationObserver(() => {
      // only write when it changes: classList.remove() always queues a mutation in Chromium, so an unconditional
      // remove re-triggered this observer forever and froze the page whenever any overlay closed
      if (!dialogEl.classList.contains('on') && dialogEl.classList.contains('cdirect-t2')) dialogEl.classList.remove('cdirect-t2');
    }).observe(dialogEl, { attributes: true, attributeFilter: ['class'] });
  }

  P.stateNames = P.stateNames || {};
  if (!P.stateNames.running) P.stateNames.running = '进行中';
  if (!P.stateNames.confirmed) P.stateNames.confirmed = '已确认';
  if (!P.stateNames.selfrun) P.stateNames.selfrun = '进行中 · 自发布';
  if (!P.stateNames.preparing) P.stateNames.preparing = '准备总览';
  if (!P.stateNames.recap) P.stateNames.recap = '活动复盘';
  if (!P.stateNames.series) P.stateNames.series = '场次系列';
  if (!P.stateNames.network) P.stateNames.network = '网络失败';

  const ALIAS = {
    live: 'running', normal: 'running', paused: 'running', unknown: 'running',
    'not-started': 'confirmed', offline: 'network', 'no-permission': 'error',
  };
  const alias = (state) => ALIAS[state] || state || 'running';

  const MEMBERS = [
    { initial: '林', name: '林夏', when: '2026-08-31 14:00', phone: '138****5621', status: '已核销', tone: 'ok', time: '14:08', tag: 'done' },
    { initial: '周', name: '周屿', when: '2026-08-31 14:00', phone: '186****0937', status: '已接洽', tone: 'warn', tag: 'talk' },
    { initial: '许', name: '许棠', when: '2026-08-31 14:00', phone: '159****4180', status: '待核销', tone: 'warn', tag: 'wait' },
  ];
  const FILTERS = [
    { id: 'all', label: '全部' },
    { id: 'wait', label: '待核销' },
    { id: 'talk', label: '已接洽' },
    { id: 'done', label: '已核销' },
  ];

  const D = {
    mem: 'all',
    scope: 'TEAM',
    teams: { san: true, ye: false },
    rolePick: 'guide',
    bc: '第 3 站商家临时排队,先去第 4 站,回头再补。',
    who: '',
    role: 'guide',
    mode: 'pause',
    board: true,
    cancelled: false,
    tog: { merchant: true, pin: true, members: false },
  };

  function row(o) {
    const tag = (o.on || o.cb) ? 'button' : 'div';
    const attr = o.cb ? B.cb(o.cb, o.arg) : (o.on ? B.at(o.on) : '');
    const type = tag === 'button' ? ' type="button"' : '';
    const val = o.value != null ? `<span class="v ${o.tone || ''}">${esc(o.value)}</span>` : '';
    const chev = o.chev ? `<span class="chev">${G.chev(16)}</span>` : '';
    const sub = o.sub ? `<span>${esc(o.sub)}</span>` : '';
    const cls = ['cdirect-row', o.sub ? 'two' : '', o.sel ? 'is-on' : '', o.cls || ''].filter(Boolean).join(' ');
    return `<${tag}${type} class="${cls}"${attr}${o.aria ? ` aria-label="${esc(o.aria)}"` : ''}><div class="tx"><b>${esc(o.title)}</b>${sub}</div>${o.right || val}${chev}</${tag}>`;
  }
  const card = (rows, style) => `<div class="cdirect-card"${style ? ` style="${style}"` : ''}>${rows.join('')}</div>`;
  const kicker = (t, sub) => `<div class="cdirect-kicker"><b>${esc(t)}</b>${sub ? `<span>${esc(sub)}</span>` : ''}</div>`;
  const lab = (t) => `<span class="cdirect-lab">${esc(t)}</span>`;
  function chips(list, cur, cb, fill) {
    return `<div class="cdirect-chips${fill ? ' fill' : ''}" role="radiogroup">${list.map((o) => `<button type="button" role="radio" aria-checked="${o.id === cur}" class="cdirect-chip${o.id === cur ? ' is-on' : ''}"${B.cb(cb, o.id)}>${esc(o.label)}</button>`).join('')}</div>`;
  }
  function pill(label, attr, dis, sm) {
    return `<button type="button" class="cdirect-pill${sm ? ' sm' : ''}${dis ? ' is-off' : ''}"${dis ? ' disabled aria-disabled="true"' : ''}${attr || ''}>${esc(label)}</button>`;
  }
  /* T1 header: title left + ✕ right. o.back adds the ‹ (one step back) of the T3/T4 layer. */
  function sheet(title, body, o) {
    const opt = o || {};
    const kind = opt.tall ? ' tall' : (opt.layer ? ' layer' : '');
    const lead = opt.layer
      ? `<div class="lead"><button type="button" class="cdirect-bk" data-close aria-label="返回上一步">${G.back(18)}</button><h4>${esc(title)}</h4></div>`
      : `<h4>${esc(title)}</h4>`;
    const x = opt.noX ? '' : opt.layer
      ? `<button type="button" class="cdirect-x"${B.cb('dirCloseAll')} aria-label="关闭">${G.x(20)}</button>`
      : `<button type="button" class="cdirect-x" data-close aria-label="关闭">${G.x(16)}</button>`;
    return `<div class="cdirect-sheet${kind}" data-close-own><div class="cdirect-sh">${lead}${x}</div>${body}</div>`;
  }
  function readFields() {
    const root = document.getElementById('sheet');
    if (!root) return;
    const bc = root.querySelector('[data-cdirect-bc]');
    if (bc) D.bc = bc.value;
  }
  function replaceSheet(name, layer) {
    readFields();
    const el = document.getElementById('sheet');
    if (!el || !el.classList.contains('on')) { P.openSheet(name, !!layer); return; }
    const y = el.scrollTop;
    const res = P.pages['club-director'].sheets[name]({});
    const html = typeof res === 'string' ? res : res.html;
    const cur = el.querySelector('.cdirect-sheet');
    if (!cur) { P.openSheet(name, !!layer); return; }
    const tmp = document.createElement('div');
    tmp.innerHTML = html;
    cur.replaceWith(tmp.firstElementChild);
    el.scrollTop = y;
  }
  function t2(cfg) {
    const scrim = document.getElementById('scrim');
    dialogEl.innerHTML = `<b>${esc(cfg.title)}</b><p>${esc(cfg.msg)}</p><div class="acts"><button type="button" class="cdirect-t2btn" data-close>${esc(cfg.cancel)}</button><button type="button" class="cdirect-t2btn danger"${B.cb(cfg.cb)}>${esc(cfg.ok)}</button></div>`;
    scrim.classList.add('on');
    dialogEl.classList.add('cdirect-t2', 'on');
    P.haptic('warning');
  }
  function later(fn) {
    P.closeOverlays();
    setTimeout(fn, 280);
  }

  function qrSvg() {
    let s = '<svg class="cdirect-qr" viewBox="0 0 33 33" aria-label="团码" role="img"><rect width="33" height="33" fill="#F8F8F8"/>';
    const finder = (x, y) => {
      s += `<rect x="${x}" y="${y}" width="7" height="7" fill="#111"/><rect x="${x + 1}" y="${y + 1}" width="5" height="5" fill="#F8F8F8"/><rect x="${x + 2}" y="${y + 2}" width="3" height="3" fill="#111"/>`;
    };
    finder(3, 3); finder(23, 3); finder(3, 23);
    for (let y = 3; y < 30; y++) {
      for (let x = 3; x < 30; x++) {
        if (x < 11 && y < 11) continue;
        if (x > 21 && y < 11) continue;
        if (x < 11 && y > 21) continue;
        if (((x * 7 + y * 13 + x * y) % 5) < 2) s += `<rect x="${x}" y="${y}" width="1" height="1" fill="#111"/>`;
      }
    }
    return s + '</svg>';
  }

  function bcPreview() {
    if (D.scope === 'ALL') return { n: 9, teams: 2, ready: true };
    if (D.scope === 'ROLE') {
      const n = D.rolePick === 'guide' ? 4 : D.rolePick === 'wire' ? 3 : 2;
      return { n, teams: 1, ready: true };
    }
    let n = 0; let teams = 0;
    if (D.teams.san) { n += 5; teams += 1; }
    if (D.teams.ye) { n += 4; teams += 1; }
    return { n, teams, ready: teams > 0 };
  }

  /* C1 成员 */
  function membersSheet() {
    const list = MEMBERS.filter((m) => D.mem === 'all' || m.tag === D.mem);
    const rows = list.map((m) => `<div class="cdirect-mem"><span class="cdirect-av">${esc(m.initial)}</span><div class="in"><div class="tx"><b>${esc(m.name)}</b><span>${esc(m.when)}</span><span class="cdirect-phone">${esc(m.phone)}<button type="button" class="cdirect-copy"${B.cb('dirCopy', m.phone)} aria-label="复制手机号">${G.copy(15)}</button></span></div><div class="cdirect-st"><b class="${m.tone}">${esc(m.status)}</b>${m.time ? `<span>${esc(m.time)}</span>` : ''}</div></div></div>`).join('');
    return sheet('成员', `<div class="cdirect-counts"><span>已售 3</span><span class="warn">待核销 1</span><span class="ok">已核销 1</span></div><div style="height:16px"></div>${chips(FILTERS, D.mem, 'dirMem', true)}<div style="height:14px"></div>${rows || `<p class="cdirect-note">这个筛选下还没有成员</p>`}<p class="cdirect-note" style="margin-top:22px">手机号按岗位权限下发;没有权限时这一格由服务端给替代说明。</p><div class="cdirect-band"></div><button type="button" class="cdirect-entry"${B.cb('dirBcLayer')}><div class="tx"><b>定向广播</b><span>选队伍发一条现场通知。进去后先选范围再发送。</span></div><span class="chev">${G.chev(16)}</span></button>`);
  }

  /* C2 商家 */
  function merchantsSheet() {
    const a = `<div class="cdirect-mem"><span class="cdirect-av">拾</span><div class="in"><div class="tx"><b>拾光咖啡</b><span>第 1 站 · 老巷口咖啡</span><span class="cdirect-phone">陈姐 · 138****5621<button type="button" class="cdirect-copy"${B.cb('dirCopy', '138****5621')} aria-label="复制手机号">${G.copy(15)}</button></span></div></div></div>`;
    const b = `<div class="cdirect-mem"><span class="cdirect-av">街</span><div class="in"><div class="tx"><b>街角酒馆</b><span>第 3 站 · 钟楼下</span><span class="dim">未确认，暂无联系方式</span></div></div></div>`;
    return sheet('商家', `${a}${b}<p class="cdirect-note" style="margin-top:28px">联系方式在商家接受合作后才下发;未确认的商家不展示手机号。</p>`);
  }

  /* C3 更多 */
  function moreSheet() {
    const tog = (key, title, sub) => `<div class="cdirect-row two tog"><div class="tx"><b>${esc(title)}</b><span>${esc(sub)}</span></div><button type="button" role="switch" aria-checked="${D.tog[key]}" class="cdirect-tog${D.tog[key] ? ' on' : ''}"${B.cb('dirTog', key)} aria-label="${esc(title)}"></button></div>`;
    return { html: sheet('更多', `<div style="height:38px"></div><div class="cdirect-list">${[
      row({ title: '编辑主题内容', sub: '名称、封面、剧情、日期、票价都在编辑主题页改。', chev: true, cb: 'dirEdit' }),
      row({ title: '剧情与玩法', sub: '看这条路线有几章几站、玩法配没配。', chev: true, cb: 'dirStory' }),
      row({ title: '核销台账', sub: '按团看报名与核销，能清退退款。', chev: true, cb: 'dirLedger' }),
      row({ title: '场次管理', sub: '加日期、改未来场次、取消本场。', chev: true, cb: 'dirSeries' }),
      row({ title: '退出与暂停规则', sub: '玩家退出、队长移交、暂停与退款的判据。', chev: true, cb: 'dirRules' }),
    ].join('')}${lab('开放商家对接')}${tog('merchant', '开放商家承接', '关掉后本主题不再出现在商家的可承接列表里。')}${lab('在俱乐部页的展示')}${tog('pin', '置顶在俱乐部主页', '俱乐部页「活动」tab 里排在最前。')}${tog('members', '只对成员可见', '开启后非成员看不到这条主题。')}</div><div class="cdirect-band"></div><button type="button" class="cdirect-end"${B.cb('dirEndTheme')}><b>结束主题</b><span>停止售卖，未核销的票原价退回。不可撤回。</span></button><p class="cdirect-note" style="margin-top:14px">只是想让它不再露出的话，下架就够了 —— 下架在编辑主题页。</p>`, { tall: true }), full: true };
  }

  /* J6 出示团码 */
  function codeSheet() {
    return sheet('出示团码', `<div class="cdirect-gap"></div><div class="cdirect-qrcard">${qrSvg()}<b class="cdirect-qr-t">${esc(TITLE)}</b><p class="cdirect-qr-m">8月31日 周六 14:00 · 12 人</p></div><p class="cdirect-foot2" style="margin-top:22px;font-size:12px">团码只登记当前场次,不能跨场次使用。商家扫码后按人数核销。</p>`);
  }

  /* D7 定向广播 (T1) and its two-layer form (opened from C1) share the body */
  function bcBody(layer) {
    const prev = bcPreview();
    const scopes = [{ id: 'ALL', label: '全部' }, { id: 'TEAM', label: '队伍' }, { id: 'ROLE', label: '角色' }];
    let list = '';
    const pick = (on) => (on ? { value: '已选', tone: 'ok' } : { value: '选择', tone: 'hi' });
    if (D.scope === 'TEAM') {
      list = card([
        row(Object.assign({ title: '三队 · 苏河', sub: '5 人', cb: 'dirBcTeam', arg: 'san' }, pick(D.teams.san))),
        row(Object.assign({ title: '四队 · 夜灯', sub: '4 人', cb: 'dirBcTeam', arg: 'ye' }, pick(D.teams.ye))),
      ]);
    } else if (D.scope === 'ROLE') {
      list = card([
        row(Object.assign({ title: '向导', sub: '4 人', cb: 'dirBcRole', arg: 'guide' }, pick(D.rolePick === 'guide'))),
        row(Object.assign({ title: '电报员', sub: '3 人', cb: 'dirBcRole', arg: 'wire' }, pick(D.rolePick === 'wire'))),
        row(Object.assign({ title: '记录员', sub: '2 人', cb: 'dirBcRole', arg: 'note' }, pick(D.rolePick === 'note'))),
      ]);
    } else {
      list = card([row({ title: '全部在场成员', sub: '9 人 · 2 队', value: '已选', tone: 'ok' })]);
    }
    const ready = prev.ready && !!String(D.bc || '').trim();
    const count = prev.n + ' 人' + (prev.teams ? ' · ' + prev.teams + ' 队' : '');
    const head = layer ? '' : lab('范围');
    const tail = layer
      ? `<div class="cdirect-spacer"></div><div class="cdirect-pad">${pill('发送', B.cb('dirBcSend'), !ready, true)}</div>`
      : `<div class="cdirect-pad">${pill('确认发送', B.cb('dirBcSend'), !ready, true)}</div><p class="cdirect-foot2">接收范围待确认时不能发送;已送达按站内回执计。</p>`;
    return `${head}${layer ? '<div style="height:4px"></div>' : ''}${chips(scopes, D.scope, 'dirBcScope')}<div class="cdirect-pad" style="margin-top:12px">${list}</div>${lab('内容')}<input class="cdirect-input" data-cdirect-bc maxlength="80" aria-label="广播内容" value="${esc(D.bc)}"><div class="cdirect-pad" style="margin-top:12px">${card([row({ title: '发送前预览', value: count, cls: 'h50' })])}</div>${tail}`;
  }
  function broadcastSheet() {
    return { html: sheet('定向广播', bcBody(false)), pop: false };
  }
  function broadcastLayer() {
    return { html: sheet('定向广播', bcBody(true), { layer: true }), full: true };
  }

  /* D4 章节控制 */
  function chapterSheet() {
    return sheet('章节控制', `<div class="cdirect-gap"></div><div class="cdirect-pad">${card([
      row({ title: '第一章 · 苏州河的回声', sub: '3 站 · 12 人在场', value: '已开放', tone: 'ok' }),
      row({ title: '第二章 · 霓虹拾光', sub: '4 站 · 未开放', value: '解锁', tone: 'hi' }),
      row({ title: '第三章 · 苏河湾夜话', sub: '未招商,当前没有可解锁的内容', value: '无站点' }),
    ])}${pill('确认解锁章节', B.cb('dirUnlock'), false, true)}</div><p class="cdirect-foot2 warn">解锁后玩家立即可进入该章节的站点,不可撤回。</p>`);
  }

  /* D5 队伍进度 */
  function teamsSheet() {
    return sheet('队伍进度', `<div class="cdirect-gap"></div><div class="cdirect-pad">${card([
      row({ title: '一队 · 梧桐', sub: '5 人 · 全部提交', value: '3 / 3 站', tone: 'ok' }),
      row({ title: '二队 · 霓虹', sub: '4 人 · 全部提交', value: '3 / 3 站', tone: 'ok' }),
      row({ title: '三队 · 苏河', sub: '5 人 · 第 3 站待提交', value: '2 / 3 站', tone: 'warn' }),
      row({ title: '四队 · 夜灯', sub: '4 人 · 兜底完成', value: '3 / 3 站', tone: 'ok' }),
    ])}</div>${lab('队伍协作')}<div class="cdirect-pad">${card([
      row({ title: '同队待分配成员', value: '0 人', cls: 'h48' }),
      row({ title: '回执待同步', value: '1 条', tone: 'warn', cls: 'h48' }),
    ])}</div>`);
  }

  /* D6 角色分配 */
  const ROLE_CHIPS = [{ id: 'wire', label: '电报员' }, { id: 'guide', label: '向导' }, { id: 'note', label: '记录员' }];
  const ROLE_PEOPLE = { lin: '林小满', zhou: '周屿', ken: '阿KEN' };
  function rolesSheet() {
    return sheet('角色分配', `${lab('选择成员')}<div class="cdirect-pad">${card([
      row({ title: '林小满', sub: '一队 · 已确认', value: '电报员', tone: 'hi', sel: D.who === 'lin', cb: 'dirWho', arg: 'lin' }),
      row({ title: '周屿', sub: '三队 · 未接受', value: '待分配', tone: 'warn', sel: D.who === 'zhou', cb: 'dirWho', arg: 'zhou' }),
      row({ title: '阿KEN', sub: '二队 · 已确认', value: '向导', tone: 'hi', sel: D.who === 'ken', cb: 'dirWho', arg: 'ken' }),
    ])}</div>${lab('分配固定角色')}${chips(ROLE_CHIPS, D.role, 'dirRole')}${lab('角色接管')}<div class="cdirect-pad">${card([
      row({ title: '把「三队 · 向导」接管给我', sub: '来源角色待确认时不可接管', value: '接管', tone: 'hi', cb: 'dirTake' }),
    ])}${pill('确认分配', B.cb('dirRoleOk'), false, true)}</div>`);
  }

  /* D8 现场事件 */
  function incidentSheet() {
    const modes = [{ id: 'pause', label: '暂停本站' }, { id: 'fallback', label: '兜底完成' }, { id: 'reject', label: '驳回重交' }];
    return sheet('现场事件', `<div class="cdirect-gap"></div><div class="cdirect-pad">${card([
      row({ title: '商家暂停', sub: '幸会咖啡 · 临时排队,预计 15 分钟', value: '处理', tone: 'warn' }),
      row({ title: '商家兜底', sub: '老码头补给站 · 物料缺失,改为兜底完成', value: '处理', tone: 'warn' }),
      row({ title: '任务驳回', sub: '三队第 2 站照片不符,已驳回待重交', value: '处理', tone: 'bad' }),
    ])}</div>${lab('处理方式')}${chips(modes, D.mode, 'dirMode')}<div class="cdirect-pad">${pill('确认处理', B.cb('dirIncidentOk'), false, true)}</div><p class="cdirect-foot2">暂停只影响本站,不改变已发放的权益与已完成的提交。</p>`);
  }

  /* J8 退出与暂停规则 */
  const RULES = [
    ['退出俱乐部', [
      ['主理人不能直接退出', '要先转让主理人或解散俱乐部。（“主理人不能直接退出；请先在成员治理中转让主理人，或解散俱乐部”）'],
      ['退出会一并终止会籍', '回包给出四个数：已取消期数 / 被拦下的账单 / 待审条数 / 不可退条数，以及打款是否已完成。'],
      ['群聊清理与退出同事务', '清理没成功就整体回滚，不会出现「退了但群还在」。（“退出失败，群聊权限清理未完成”）', 'warn'],
    ]],
    ['退出队伍', [
      ['最后一人退出 = 队伍解散', '同时关闭队伍群聊。'],
      ['队长退出会自动移交', '移交给最早加入的其他在队成员，并通知他“你已成为队长”。'],
      ['不在队里就退不了', '（“你不在该队伍中”）'],
    ]],
    ['退出以后的钱（RefundPolicy 是唯一真源）', [
      ['已核销不退', '（“已核销报名不可退款”）。探店日是唯一例外，转人工：（“已核销订单需人工处理”）', 'bad'],
      ['过了时点不退', '经典定向按集合时间、自由定向按主题有效期、活动按开始时间，各自一句话。'],
      ['进了履约窗不退', '（“已进入履约窗，不可退款”）'],
      ['算不出来 ≠ 不该退', '退款截止时间缺失时转人工——系统没资格自己决定。（“退款截止时间缺失，需人工处理”）', 'warn'],
    ]],
    ['暂停一个站点', [
      ['原因和预计恢复时间都必填', '（“请选择暂停原因” / “请选择预计恢复时间”）'],
      ['必须绑一个已批准的备用方案', '不能直接指定备用站点。（“备用站点必须由已批准方案解析”）'],
      ['暂停期间这一站停摆', '玩家提交不了（“站点暂停中”），商家也核验不了（“站点暂停中，不能核验”）。'],
      ['暂停只影响本站', '不改变已发放的权益，也不动已经完成的提交。'],
      ['「兜底完成」是自动的', '站点暂停并绑好方案后，玩家走到备用站点时由服务端记为兜底完成——没有这个按钮。', 'warn'],
      ['恢复要过两个服务窗', '活动服务窗和站点服务窗都得在窗内才恢复得了。'],
    ]],
    ['取消一整场', [
      ['会下架本场、处理退款并终止候补', '取消原因 2–255 字必填，会随通知一起发给已报名的人。', 'bad'],
    ]],
  ];
  function rulesSheet() {
    const body = RULES.map(([h, rows]) => `<div class="cdirect-rule">${lab(h)}<div class="cdirect-card">${rows.map(([t, d, tone]) => row({ title: t, sub: d, cls: tone || '' })).join('')}</div></div>`).join('');
    return { html: sheet('退出与暂停规则', `<p class="cdirect-intro">这一页写的都是系统真正在执行的判据，不是倡议。括号里是代码里的原话。</p>${body}<p class="cdirect-note" style="margin-top:22px">以上每一条都能在代码里指到具体判据；改文案前先改判据，否则这一页会变成许愿。</p>`, { tall: true, noX: true }), full: true };
  }

  /* H3 / H4 / H5 / H6 */
  function hero(status, ended) {
    const round = (sheetName, label, icon) => `<button type="button" class="cdirect-round" data-sheet="${sheetName}" aria-label="${label}"><span class="ic">${icon}</span><em>${label}</em></button>`;
    return `<div class="cdirect-hero" aria-hidden="true"></div><div class="cdirect-headrow"><div class="cdirect-cover" style="background-image:url(${COVER})" role="img" aria-label="主题封面"></div><span class="cdirect-status${ended ? ' is-end' : ''}"><i></i>${esc(status)}</span></div><h1 class="cdirect-name" data-hero-title>${esc(TITLE)}</h1><div class="cdirect-meta"><span>${G.cal(14)}8月2日 – 8月16日</span><span>${G.clock(14)}玩家可到店核销</span></div><div class="cdirect-tags"><span class="cdirect-tag">经典定向</span><span class="cdirect-tag">本场 24 人</span></div><div class="cdirect-rounds" role="navigation" aria-label="活动快捷入口">${round('merchants', '商家', G.cup(26))}${round('members', '成员', G.people(24))}${round('code', '团码', G.code(24))}${round('more', '更多', G.pencil(22))}</div>`;
  }
  function verify(a, b, c) {
    return `<div class="cdirect-sec"><b>核销</b><button type="button" class="cdirect-jump"${B.cb('dirLedger')} aria-label="打开核销台账">台账 ${G.chev(12)}</button></div><div class="cdirect-stats"><div class="cdirect-stat"><b>${a}</b><span>待我核销</span></div><div class="cdirect-stat"><b>${b}</b><span>我已核销</span></div><div class="cdirect-stat"><b>${c}</b><span>本场总人数</span></div></div>`;
  }
  function theme() {
    return `<div class="cdirect-sec"><b>主题</b></div><button type="button" class="cdirect-theme"${B.cb('dirStory')} aria-label="打开剧情与玩法"><span class="cv" style="background-image:url(${COVER})"></span><span class="tx"><b>${esc(TITLE)}</b><span>3 章 · 7 站 · 经典定向</span><span class="cdirect-pills"><span class="cdirect-soft ok">剧情已写</span><span class="cdirect-soft">玩法 7/7</span></span><span class="cdirect-open">打开剧情与玩法 ${G.chev(12)}</span></span></button>`;
  }
  function nextList() {
    const slot = (when, line, arrive, kind) => `<div class="cdirect-slot"><i></i><div class="tx"><b>${esc(when)}</b><span>${esc(line)}</span><span>${esc(arrive)}</span></div><span class="cdirect-kind">${esc(kind)}</span></div>`;
    return `<div class="cdirect-sec"><b>接下来</b></div><div class="cdirect-next">${slot('8.6 周三 19:30', '夜行者俱乐部 · 8 人', '预计 19:20–19:40 到店', '俱乐部包团')}${slot('8.9 周六 14:00', '3人散客 · 3 人', '预计 13:50–14:10 到店', '自由到店')}</div>`;
  }
  /* mini-program ctd-tools row: the only entry to D4 / D5 / D6 / D8 (no Figma frame shows one; see report) */
  function tools() {
    const b = (label, name) => `<button type="button" class="cdirect-tool" data-sheet="${name}">${esc(label)}</button>`;
    return `<div class="cdirect-tools" aria-label="现场工具">${b('手动解锁章节', 'chapter')}${b('队伍进度', 'teams')}${b('角色分配', 'roles')}${b('现场事件', 'incident')}${b('定向广播', 'broadcast')}</div>`;
  }
  function activity(kind) {
    const ended = kind === 'ended';
    const status = kind === 'confirmed' ? '已确认' : (ended ? '已结束' : '进行中');
    const stats = ended ? verify('0', '24', '24') : (kind === 'confirmed' ? '' : verify('13', '11', '24'));
    let primary = pill('结束活动', B.cb('dirEnd'));
    if (kind === 'confirmed') primary = pill('开始准备', ' data-state="preparing"');
    if (kind === 'ended') primary = pill('查看结算报告', ' data-state="recap"');
    if (kind === 'selfrun') primary = pill('去核销', B.cb('dirLedger'));
    const live = kind === 'running' ? tools() : '';
    return `<div class="cdirect">${hero(status, ended)}<div class="cdirect-body">${stats}${theme()}${nextList()}${live}</div><div class="cdirect-foot"><button type="button" class="cdirect-rules" data-sheet="rules" aria-label="退出与暂停规则">${G.info(14)}退出与暂停规则 ${G.chev(11)}</button>${primary}</div></div>`;
  }

  /* D1 准备总览 */
  function prepPage() {
    return `<div class="cdirect cdirect-page">${kicker('站点准备', '每个站点的商家与物料是否就位')}${card([
      row({ title: '第 1 站 幸会咖啡', value: '已准备', tone: 'ok' }),
      row({ title: '第 2 站 老码头补给站', value: '已准备', tone: 'ok' }),
      row({ title: '第 3 站 旧钟楼', value: '未准备', tone: 'warn' }),
    ])}${kicker('队伍与角色', '开局后玩家将按当前角色和节点状态进入活动')}${card([
      row({ title: '已组队', value: '4 队 / 18 人', on: { sheet: 'teams' }, aria: '查看队伍进度' }),
      row({ title: '角色已分配', value: '16 人', on: { sheet: 'roles' }, aria: '角色分配' }),
      row({ title: '待分配', value: '2 人', tone: 'warn', on: { sheet: 'roles' }, aria: '角色分配' }),
      row({ title: '成员待同步', value: '0 人' }),
    ])}${pill('开始活动', B.cb('dirStart'), false, true)}<p class="cdirect-warn">还有 1 个站点未准备。准备未完成,暂时不能开局。</p></div>`;
  }

  /* D9 活动复盘 */
  function recapPage() {
    return `<div class="cdirect cdirect-page">${kicker('活动漏斗', '复盘由服务端生成,缺失指标不显示为零')}<div class="cdirect-metrics"><div><b>24</b><span>付费</span></div><div><b>18</b><span>到场</span></div><div><b>16</b><span>提交</span></div></div>${kicker('完成情况')}${card([
      row({ title: '完成队伍 / 可统计队伍', value: '3 / 4' }),
      row({ title: '正常完成', value: '2 队', tone: 'ok' }),
      row({ title: '兜底完成', value: '1 队', tone: 'warn' }),
      row({ title: '未完成', sub: '三队第 3 站未提交', value: '1 队' }),
    ])}${kicker('榜单')}${card([
      row({ title: '榜单对外可见性', sub: '确认对玩家显示当前榜单?', value: D.board ? '显示榜单' : '不显示榜单', tone: D.board ? 'ok' : '', cb: 'dirBoard' }),
      row({ title: '榜单状态', value: D.board ? '已生效' : '未生效' }),
    ])}<p class="cdirect-cap">复盘尚未生成时不会把缺失指标显示为零;导出功能当前版本未开放。</p></div>`;
  }

  /* E1 场次系列 */
  function seriesPage() {
    return `<div class="cdirect cdirect-page">${kicker('日期清单', '编辑只影响未来且无报名、无结算事实的场次')}${card([
      row({ title: '8月29日 周四 18:30', sub: '12 人已报名 · 不可编辑', value: '已锁定' }),
      row({ title: '8月31日 周六 14:00', sub: '3 人已报名', value: '编辑', tone: 'hi', cb: 'dirEditDate' }),
      row({ title: '9月5日 周四 18:30', sub: '未开售', value: '编辑', tone: 'hi', cb: 'dirEditDate' }),
      row({ title: '9月7日 周六 14:00', sub: '已退款 4 单', value: '本场已取消', tone: 'bad' }),
      row({ title: '添加日期', sub: '按重复方式批量生成', value: '+', tone: 'plus', cb: 'dirAddDate' }),
    ])}${kicker('重复方式')}${card([
      row({ title: '首次日期', value: '8月29日' }),
      row({ title: '重复', value: '每周四、周六' }),
      row({ title: '场次数', value: '6 场' }),
      row({ title: '默认负责人', value: '林岸' }),
    ])}${kicker('容量与候补', '容量可选;满员后按活动 + 票种先进先出')}${card([
      row({ title: '容量', value: '24 人 / 场' }),
      row({ title: '满员后开启候补', value: '已开', tone: 'ok' }),
      row({ title: '候补认领窗口', sub: '超时自动顺延给下一位', value: '30 分钟' }),
    ])}${kicker('本场管理')}${card([
      row({ title: '本场名册', value: '12 人' }),
      D.cancelled
        ? row({ title: '取消本场', sub: '会下架本场、处理退款并终止候补', value: '已取消', tone: 'bad' })
        : row({ title: '取消本场', sub: '会下架本场、处理退款并终止候补', cb: 'dirCancel' }),
    ])}</div>`;
  }

  P.page({
    id: 'club-director',
    title: '活动导演台',
    area: '俱乐部 · 主理人',
    route: '/pages/club/topic-detail/index (导演台)',
    states: ['running', 'confirmed', 'selfrun', 'ended', 'preparing', 'recap', 'series', 'loading', 'error', 'network', 'empty'],
    nav: (ctx) => {
      const key = alias(ctx.state);
      if (key === 'preparing') return { title: '准备总览' };
      if (key === 'recap') return { title: '活动复盘' };
      if (key === 'series') return { title: '场次系列' };
      if (key === 'loading' || key === 'error' || key === 'network' || key === 'empty') return { title: '活动导演台' };
      return { title: '', clear: true };
    },
    sheets: {
      members: membersSheet,
      merchants: merchantsSheet,
      more: moreSheet,
      code: codeSheet,
      rules: rulesSheet,
      broadcast: broadcastSheet,
      broadcastLayer: broadcastLayer,
      chapter: chapterSheet,
      teams: teamsSheet,
      roles: rolesSheet,
      incident: incidentSheet,
    },
    render: ({ state }) => {
      const key = alias(state);
      if (key === 'loading') return `<div class="cdirect-sk" role="status" aria-label="正在加载"><i></i><i></i><i></i><i></i></div>`;
      if (key === 'error') return ui.error({ title: '导演台读取失败', detail: '活动导演台暂时无法打开', label: '重新加载', on: { state: 'running' } });
      if (key === 'network') return ui.error({ title: '网络连接失败', detail: '活动导演台暂时无法打开', label: '重新连接', on: { state: 'running' } });
      if (key === 'empty') return ui.empty({ title: '还没有可管理的活动局', detail: '先从俱乐部管理区开一场，再进入导演台。' });
      if (key === 'preparing') return prepPage();
      if (key === 'recap') return recapPage();
      if (key === 'series') return seriesPage();
      if (key === 'confirmed' || key === 'ended' || key === 'selfrun') return activity(key);
      return activity('running');
    },
  });

  B.fn.dirCopy = (phone) => B.copy(phone, '已复制');
  B.fn.dirCloseAll = () => P.closeOverlays();
  B.fn.dirMem = (id) => { D.mem = id; replaceSheet('members'); };
  B.fn.dirBcLayer = () => { readFields(); P.openSheet('broadcastLayer', true); };
  B.fn.dirBcScope = (id) => { D.scope = id; replaceSheet(document.querySelector('#sheet .cdirect-sheet.layer') ? 'broadcastLayer' : 'broadcast'); };
  B.fn.dirBcTeam = (id) => { D.teams[id] = !D.teams[id]; replaceSheet(document.querySelector('#sheet .cdirect-sheet.layer') ? 'broadcastLayer' : 'broadcast'); };
  B.fn.dirBcRole = (id) => { D.rolePick = id; replaceSheet(document.querySelector('#sheet .cdirect-sheet.layer') ? 'broadcastLayer' : 'broadcast'); };
  B.fn.dirBcSend = () => {
    readFields();
    const prev = bcPreview();
    if (!prev.ready || !String(D.bc || '').trim()) { P.toast('接收范围待确认时不能发送'); return; }
    P.closeOverlays();
    P.haptic('success');
    P.toast('已发送给 ' + prev.n + ' 人');
  };
  B.fn.dirTog = (key) => { D.tog[key] = !D.tog[key]; P.haptic('selection'); replaceSheet('more'); };
  B.fn.dirEdit = () => P.toast('名称、封面、剧情、日期、票价都在编辑主题页改。');
  B.fn.dirStory = () => later(() => P.nav.push('club-topic-story'));
  B.fn.dirLedger = () => later(() => P.nav.push('club-checkin'));
  B.fn.dirEditDate = () => P.toast('编辑只影响未来且无报名、无结算事实的场次');
  B.fn.dirAddDate = () => P.toast('按重复方式批量生成');
  B.fn.dirSeries = () => later(() => P.nav.setState('series'));
  B.fn.dirRules = () => later(() => P.openSheet('rules', true));
  B.fn.dirEndTheme = () => t2({
    title: '确认结束主题?',
    msg: '停止售卖，未核销的票原价退回。不可撤回。',
    cancel: '再想想',
    ok: '结束主题',
    cb: 'dirEndThemeOk',
  });
  B.fn.dirEndThemeOk = () => { P.closeOverlays(); P.haptic('success'); P.toast('主题已结束'); };
  B.fn.dirEnd = () => t2({
    title: '确认结束活动?',
    msg: '结束后将停止玩家继续提交,并等待服务端生成复盘。',
    cancel: '再想想',
    ok: '结束活动',
    cb: 'dirEndOk',
  });
  B.fn.dirEndOk = () => { P.closeOverlays(); P.haptic('success'); P.nav.setState('ended'); };
  B.fn.dirStart = () => P.toast('还有 1 个站点未准备。准备未完成,暂时不能开局。');
  B.fn.dirWho = (id) => { D.who = id; replaceSheet('roles'); };
  B.fn.dirRole = (id) => { D.role = id; replaceSheet('roles'); };
  B.fn.dirRoleOk = () => {
    const name = ROLE_PEOPLE[D.who] || '林小满';
    const role = (ROLE_CHIPS.find((r) => r.id === D.role) || ROLE_CHIPS[1]).label;
    P.closeOverlays();
    P.haptic('success');
    P.toast('已分配：' + name + ' · ' + role);
  };
  B.fn.dirTake = () => P.toast('来源角色待确认时不可接管');
  B.fn.dirUnlock = () => { P.closeOverlays(); P.haptic('success'); P.toast('已解锁「第二章 · 霓虹拾光」'); };
  B.fn.dirMode = (id) => { D.mode = id; replaceSheet('incident'); };
  B.fn.dirIncidentOk = () => {
    const label = { pause: '暂停本站', fallback: '兜底完成', reject: '驳回重交' }[D.mode] || '暂停本站';
    P.closeOverlays();
    P.haptic('success');
    P.toast('已按「' + label + '」处理');
  };
  B.fn.dirCancel = () => t2({
    title: '确认取消本场?',
    msg: '会下架本场、处理退款并终止候补。已核销的部分不退。',
    cancel: '再想想',
    ok: '取消本场',
    cb: 'dirCancelOk',
  });
  B.fn.dirCancelOk = () => { D.cancelled = true; P.closeOverlays(); P.haptic('warning'); B.rr('series'); };
  B.fn.dirBoard = () => { D.board = !D.board; B.rr('recap'); };
})(window.Proto);
