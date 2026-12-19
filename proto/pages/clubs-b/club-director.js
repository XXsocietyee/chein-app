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
.screen[data-page="club-director"]>.amb{display:none}
.cdirect{--ink4:var(--ink3);--card:var(--r3-card);--stat:var(--r3-card);--btn:var(--r3-card);--ok:var(--green);--warn:var(--orange);--bad:var(--red)}
.cdirect-sheet{--ink4:var(--ink3);--card:var(--r3-card);--stat:var(--r3-card);--btn:rgba(120,120,128,.14);--ok:var(--green);--warn:var(--orange);--bad:var(--red)}
/* H3-H6 · hero */
.cdirect-hero{position:relative;margin-top:-106px;height:300px;background:linear-gradient(180deg,rgba(0,0,0,.34) 0%,rgba(0,0,0,0) 38%,rgba(0,0,0,0) 62%,var(--bg) 100%),url(${COVER}) center 40%/cover no-repeat}
.cdirect-headrow{display:flex;align-items:flex-start;justify-content:space-between;margin-top:-42px;padding:0 16px;position:relative}
.cdirect-cover{box-sizing:border-box;width:64px;height:64px;border:3px solid var(--bg);border-radius:15px;background:var(--raised) center/cover no-repeat;box-shadow:0 6px 18px rgba(31,26,21,.18)}
.cdirect-status{display:inline-flex;align-items:center;gap:6px;height:28px;padding:0 10px;border-radius:14px;background:var(--r3-card);box-shadow:0 2px 8px rgba(31,26,21,.10);font:600 13px/1 var(--sys);color:var(--ink)}
.cdirect-status i{width:6px;height:6px;border-radius:50%;background:var(--ok)}
.cdirect-status.is-end i{background:var(--ink3)}
.cdirect-name{margin:16px 20px 0;font:900 28px/36px "NotoSerifSC-Black","Songti SC","STSong","Noto Serif CJK SC",serif;letter-spacing:.2px;color:var(--ink)}
.cdirect-meta{display:flex;flex-wrap:wrap;gap:4px 12px;margin:6px 20px 0;color:var(--ink2);font:400 14px/20px var(--sys)}
.cdirect-meta span{display:inline-flex;align-items:center;gap:6px}
.cdirect-meta svg{flex:0 0 auto}
.cdirect-tags{display:flex;flex-wrap:wrap;gap:8px;margin:14px 20px 0}
.cdirect-tag{box-sizing:border-box;display:inline-flex;align-items:center;height:26px;padding:0 11px;border-radius:13px;border:1px solid var(--line);color:var(--ink2);font:400 13px/1 var(--sys)}
.cdirect-rounds{display:grid;grid-template-columns:repeat(4,1fr);margin:28px 20px 0}
.cdirect-round{display:flex;flex-direction:column;align-items:center;gap:9px;padding:0;border:0;background:none;color:var(--ink);cursor:pointer;font:inherit}
.cdirect-round .ic{width:56px;height:56px;border-radius:50%;background:var(--r3-card);box-shadow:0 1px 3px rgba(31,26,21,.10),0 0 0 .5px rgba(31,26,21,.06);display:grid;place-items:center;transition:transform .18s var(--ease)}
.cdirect-round:active .ic{transform:scale(.94)}
.cdirect-round em{font:400 13px/18px var(--sys);font-style:normal;color:var(--ink)}
/* sections */
.cdirect-body{padding:4px 20px 152px}
.cdirect-sec{display:flex;align-items:center;justify-content:space-between;height:28px;margin:32px 0 12px}
.cdirect-sec b{font:700 22px/28px var(--sysd);color:var(--ink)}
.cdirect-jump{display:inline-flex;align-items:center;gap:3px;margin-right:0;border:0;background:none;color:var(--ink2);font:500 15px/1 var(--sys);cursor:pointer;padding:0}
.cdirect-stats{display:grid;grid-template-columns:repeat(3,1fr);gap:0;padding:18px 0;border-radius:20px;background:var(--r3-card)}
.cdirect-stat{box-sizing:border-box;padding:0 16px;position:relative}.cdirect-stat+.cdirect-stat{box-shadow:inset .5px 0 0 var(--line)}
.cdirect-stat b{display:block;font:800 36px/40px var(--sysd);letter-spacing:-.5px;font-variant-numeric:tabular-nums;color:var(--ink)}
.cdirect-stat span{display:block;margin-top:4px;font:400 13px/18px var(--sys);color:var(--ink3)}
.cdirect-theme{display:flex;gap:12px;box-sizing:border-box;width:100%;height:auto;min-height:116px;padding:12px;border:0;border-radius:20px;background:var(--card);color:inherit;text-align:left;cursor:pointer;font:inherit}
.cdirect-theme .cv{width:92px;height:92px;border-radius:12px;background:var(--raised) center/cover no-repeat;flex:0 0 auto}
.cdirect-theme .tx{min-width:0;padding-top:0}
.cdirect-theme .tx b{display:block;font:700 16px/22px var(--sys);color:var(--ink)}
.cdirect-theme .tx>span{display:block;margin-top:1px;font:400 12px/17px var(--sys);color:var(--ink2)}
.cdirect-pills{display:flex;gap:6px;margin-top:6px}
.cdirect-soft{display:inline-flex;align-items:center;height:21px;padding:0 8px;border-radius:11px;background:var(--raised);color:var(--ink);font:500 11px/1 var(--sys)}
.cdirect-soft.ok{color:var(--ok)}
.cdirect-open{display:inline-flex;align-items:center;gap:3px;margin-top:6px;color:var(--ink);font:600 13px/18px var(--sys)}
.cdirect-next{padding:20px;border-radius:20px;background:var(--card)}
.cdirect-slot{display:flex;align-items:flex-start;gap:12px}
.cdirect-slot+.cdirect-slot{margin-top:22px}
.cdirect-slot i{width:8px;height:8px;margin:7px 0 0 0;border-radius:50%;background:var(--ink);flex:0 0 auto}
.cdirect-slot .tx{flex:1;min-width:0}
.cdirect-slot .tx b{display:block;font:700 15px/22px var(--sys);color:var(--ink)}
.cdirect-slot .tx span{display:block;font:400 13px/20px var(--sys);color:var(--ink3)}
.cdirect-slot .tx span+span{font-size:12px;line-height:21px;color:var(--ink4)}
.cdirect-kind{flex:0 0 auto;display:inline-flex;align-items:center;height:24px;padding:0 10px;border-radius:12px;background:var(--btn);color:var(--ink);font:400 12px/1 var(--sys)}
.cdirect-tools{margin-top:0}
/* R3 */.cdirect-trow{min-height:56px}.cdirect-tic{width:30px;height:30px;border-radius:8px;display:grid;place-items:center;background:var(--r3-accent);color:#fff;flex:0 0 auto}.cdirect-trow+.cdirect-trow::before{left:58px!important}
.cdirect-tool{height:32px;padding:0 14px;border:0;border-radius:16px;background:var(--card);color:var(--ink2);font:400 13px/1 var(--sys);cursor:pointer}
/* fixed bottom bar */
.cdirect-foot{position:sticky;bottom:0;z-index:15;padding:18px 20px 31px;background:linear-gradient(rgba(245,240,230,0),var(--bg) 26px)}
.cdirect-rules{display:flex;align-items:center;justify-content:center;gap:5px;width:100%;height:43px;padding:0;border:0;background:none;color:var(--ink4);font:400 13px/1 var(--sys);cursor:pointer}
.cdirect-pill{display:flex;align-items:center;justify-content:center;width:100%;height:55px;padding:0 16px;border:0;border-radius:28px;background:var(--r3-pri-bg);color:var(--r3-pri-fg);font:600 17px/1 var(--sys);cursor:pointer;transition:transform .18s var(--ease)}
.cdirect-pill:active{transform:scale(.98)}
.cdirect-pill.sm{height:48px;border-radius:24px}
.cdirect-pill.is-off{opacity:.4;pointer-events:none}
/* D1 / D9 / E1 pages */
.cdirect-page{padding:0 20px 40px}
.cdirect-kicker{margin:30px 0 0}
.cdirect-kicker b{display:block;font:700 22px/28px var(--sysd);color:var(--ink)}
.cdirect-kicker span{display:block;margin-top:12px;font:400 12px/17px var(--sys);color:var(--ink3)}
.cdirect-kicker+.cdirect-card,.cdirect-kicker+.cdirect-metrics{margin-top:10px}
.cdirect-kicker:not(:has(span))+.cdirect-card{margin-top:16px}
/* inset cards and rows (pages + sheets) */
.cdirect-card{border-radius:20px;background:var(--card);overflow:hidden}
.cdirect-sheet .cdirect-card{background:var(--r3-card)}
.cdirect-row{box-sizing:border-box;position:relative;display:flex;align-items:center;gap:12px;width:100%;min-height:52px;padding:0 16px;border:0;background:none;color:inherit;text-align:left;font:inherit;cursor:pointer}
.cdirect-row.two{min-height:68px;padding-top:8px;padding-bottom:8px}
.cdirect-row.h48{min-height:48px}
.cdirect-row.h50{min-height:50px}
div.cdirect-row{cursor:default}
.cdirect-row.is-on{background:var(--r3-press)}
.cdirect-row+.cdirect-row::before{content:"";position:absolute;left:16px;right:0;top:0;height:.5px;background:var(--line)}
.cdirect-row .tx{flex:1;min-width:0}
.cdirect-row .tx b{display:block;font:400 16px/22px var(--sys);color:var(--ink)}
.cdirect-row .tx span{display:block;margin-top:2px;font:400 14px/19px var(--sys);color:var(--ink3)}
.cdirect-row .v{flex:0 0 auto;font:400 16px/21px var(--sys);font-variant-numeric:tabular-nums;color:var(--ink3)}
.cdirect-row .v.hi{color:var(--ink)}
.cdirect-row .v.ok{color:var(--ok)}
.cdirect-row .v.warn{color:var(--warn)}
.cdirect-row .v.bad{color:var(--bad)}
.cdirect-row.is-danger .tx b{color:var(--bad)}
.cdirect-row .v.plus{font-size:17px;color:var(--ink)}
.cdirect-row .chev{flex:0 0 auto;color:var(--ink3);opacity:.6;margin-right:-4px}
.cdirect-warn{margin:12px 0 0;text-align:center;font:400 12px/17px var(--sys);color:var(--warn)}
.cdirect-cap{margin:22px 0 0;font:400 12px/18px var(--sys);color:var(--ink3)}
.cdirect-metrics{display:grid;grid-template-columns:repeat(3,1fr);gap:0;padding:18px 0;border-radius:20px;background:var(--r3-card)}
.cdirect-metrics div{box-sizing:border-box;padding:0 16px}.cdirect-metrics div+div{box-shadow:inset .5px 0 0 var(--line)}
.cdirect-metrics b{display:block;font:800 34px/40px var(--sysd);letter-spacing:-.5px;font-variant-numeric:tabular-nums}
.cdirect-metrics span{display:block;margin-top:5px;font:400 12px/17px var(--sys);color:var(--ink2)}
.cdirect-page .cdirect-pill{margin-top:24px}
/* sheet content (12-19: the container is the kit's — C medium / D tall sheet, A alert; no own header, × or geometry) */
.cdirect-sheet{position:relative;padding:0 0 12px;color:var(--ink)}
.cdirect-sheet>.cdirect-lab:first-child{margin-top:4px}
.cdirect-pad{padding:0 16px}
.cdirect-gap{height:17px}
.cdirect-lab{display:block;margin:18px 16px 10px;font:400 12px/16px var(--sys);color:var(--ink3)}
.cdirect-chips{display:flex;flex-wrap:wrap;gap:8px;padding:0 16px}
.cdirect-chip{height:34px;padding:0 15px;border:0;border-radius:17px;background:var(--btn);color:var(--ink);font:400 14px/1 var(--sys);cursor:pointer}
.cdirect-chip.is-on{background:var(--r3-pri-bg);color:var(--r3-pri-fg);font-weight:600}
.cdirect-chips.fill{display:grid;grid-template-columns:repeat(4,1fr);gap:10px}
.cdirect-chips.fill .cdirect-chip{padding:0;background:rgba(120,120,128,.14);color:var(--ink2);font-size:15px}
.cdirect-chips.fill .cdirect-chip.is-on{background:var(--r3-pri-bg);color:var(--r3-pri-fg)}
.cdirect-sheet .cdirect-pill{margin-top:20px}
.cdirect-foot2{margin:10px 16px 0;text-align:center;font:400 11px/16px var(--sys);color:var(--ink3)}
.cdirect-foot2.warn{color:var(--warn)}
.cdirect-note{margin:14px 16px 0;font:400 12px/18px var(--sys);color:var(--ink3)}
.cdirect-band{height:1px;margin:24px 16px 0;background:var(--line)}
/* C1 成员 / C2 商家 */
.cdirect-counts{display:flex;gap:0;padding:0 16px;font:400 13px/18px var(--sys);color:var(--ink3)}
.cdirect-counts span{min-width:70px;padding-right:8px;box-sizing:border-box;flex:0 0 auto;white-space:nowrap}
.cdirect-counts span:nth-child(2){min-width:80px}
.cdirect-counts .warn{color:var(--warn)}
.cdirect-counts .ok{color:var(--ok)}
.cdirect-mem{display:flex;align-items:center;gap:16px;padding:0 16px}
.cdirect-mem .in{flex:1;min-width:0;display:flex;align-items:flex-start;gap:12px;padding:14px 0}
.cdirect-mem+.cdirect-mem .in{box-shadow:inset 0 .5px 0 var(--line)}
.cdirect-av{width:44px;height:44px;border-radius:50%;background:var(--raised);display:grid;place-items:center;font:400 15px/1 var(--sys);color:var(--ink3);flex:0 0 auto}
.cdirect-mem .tx{flex:1;min-width:0}
.cdirect-mem .tx b{display:block;font:700 16px/22px var(--sys);color:var(--ink)}
.cdirect-mem .tx span{display:block;font:400 14px/21px var(--sys);color:var(--ink)}
.cdirect-mem .tx span.dim{font-size:13px;color:var(--ink3)}
.cdirect-phone{display:inline-flex!important;align-items:center;gap:6px}
.cdirect-copy{width:22px;height:22px;border:0;background:transparent;color:var(--ink3);display:inline-grid;place-items:center;cursor:pointer;padding:0}
.cdirect-st{text-align:right;flex:0 0 auto}
.cdirect-st b{display:block;font:500 14px/20px var(--sys)}
.cdirect-st span{display:block;margin-top:4px;font:400 13px/18px var(--sys);color:var(--ink3)}
.cdirect-st .ok{color:var(--ok)}
.cdirect-st .warn{color:var(--warn)}
.cdirect-entry{display:flex;align-items:center;gap:8px;width:100%;margin:0;padding:22px 16px 20px;border:0;background:none;color:inherit;text-align:left;cursor:pointer;font:inherit}
.cdirect-entry .tx{flex:1}
.cdirect-entry b{display:block;font:700 16px/22px var(--sys)}
.cdirect-entry span{display:block;margin-top:2px;font:400 13px/18px var(--sys);color:var(--ink3)}
.cdirect-entry .chev{color:var(--ink3)}
/* C3 更多 */
.cdirect-list{padding:0 16px}
.cdirect-list .cdirect-row{padding:10px 0;min-height:64px}
.cdirect-list .cdirect-row+.cdirect-row::before{left:0;right:0}
.cdirect-list .cdirect-row .tx b{font-size:16px;line-height:22px}
.cdirect-list .cdirect-row .tx span{margin-top:2px}
.cdirect-list .cdirect-lab{margin:18px 0 0}
.cdirect-list .cdirect-row.tog{min-height:60px}
.cdirect-list .cdirect-lab+.cdirect-row::before{display:none}
.cdirect-tog{width:52px;height:30px;border:0;border-radius:15px;background:rgba(120,120,128,.22);position:relative;cursor:pointer;flex:0 0 auto;padding:0;transition:background .25s}
.cdirect-tog::after{content:"";position:absolute;top:2px;left:2px;width:26px;height:26px;border-radius:50%;background:#fff;box-shadow:0 3px 8px rgba(0,0,0,.15),0 0 0 .5px rgba(0,0,0,.04);transition:transform .3s var(--spring)}
.cdirect-tog.on{background:#34C759}
.cdirect-tog.on::after{transform:translateX(22px)}
.cdirect-end{display:block;width:100%;padding:22px 16px 0;border:0;background:none;color:inherit;text-align:left;cursor:pointer;font:inherit}
.cdirect-end b{display:block;font:700 16px/22px var(--sys);color:var(--bad)}
.cdirect-end span{display:block;margin-top:4px;font:400 13px/18px var(--sys);color:var(--ink2)}
/* J6 团码 */
.cdirect-qrcard{margin:0 16px;padding:28px 0 22px;border-radius:20px;background:var(--r3-card);text-align:center}
.cdirect-qr{display:block;width:200px;height:200px;margin:0 auto;border-radius:16px;background:#fff}
.cdirect-qr-t{display:block;margin-top:14px;font:700 16px/22px var(--sys)}
.cdirect-qr-m{margin:9px 0 0;font:400 13px/18px var(--sys);color:var(--ink2)}
/* D7 / two-layer broadcast */
.cdirect-input{box-sizing:border-box;display:block;width:calc(100% - 32px);margin:0 16px;height:44px;padding:0 14px;border:0;border-radius:12px;background:var(--r3-card);color:var(--ink);font:400 16px/44px var(--sys);outline:none}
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
.cdirect-sk i{display:block;height:68px;margin:0 0 12px;border-radius:20px;background:var(--raised)}
/* 12-19 round 2: 商家 D sheet + 邀请商家 */
.cdirect-sum{display:grid;grid-template-columns:repeat(3,1fr);gap:10px;padding:0 16px}
.cdirect-sum div{padding:14px 10px 12px;border-radius:16px;background:var(--r3-card);text-align:center}
.cdirect-sum b{display:block;font:700 22px/26px var(--sysd);font-variant-numeric:tabular-nums}
.cdirect-sum span{display:block;margin-top:4px;font:400 12px/16px var(--sys);color:var(--ink3)}
.cdirect-mini{flex:0 0 auto;height:30px;padding:0 12px;border:0;border-radius:15px;background:var(--r3-pri-bg);color:var(--r3-pri-fg);font:600 13px/30px var(--sys);white-space:nowrap;cursor:pointer}
.cdirect-st .cdirect-mini{margin-top:6px}
.cdirect-inv .tx span.dim{line-height:18px}
.cdirect-inv .cdirect-st{max-width:40%}
.cdirect-acts{display:flex;align-items:center;gap:8px;flex-wrap:wrap;padding:0 16px;margin:16px 0 12px}
.cdirect-acts b{flex:1 1 100%;min-width:0;font:600 15px/21px var(--sys)}
.cdirect-acts .cdirect-mini{background:var(--btn);color:var(--ink);font-weight:500}
button.cdirect-mem{width:100%;border:0;background:none;color:inherit;text-align:left;font:inherit;cursor:pointer}
.cdirect-pick .in{align-items:center}
.cdirect-pick.is-on{background:var(--r3-press)}
.cdirect-pick.is-off{opacity:.5;cursor:default}
.cdirect-pick .tx b,.cdirect-pick .tx span{display:block}
.cdirect-row.is-dim{opacity:.5;cursor:default}
.cdirect-to{display:flex;align-items:center;gap:12px;padding:14px}
.cdirect-to .tx b{display:block;font:700 16px/22px var(--sys)}.cdirect-to .tx span{display:block;font:400 13px/18px var(--sys);color:var(--ink3)}
.cdirect-tier{flex:0 0 auto;padding:3px 10px;border-radius:10px;background:rgba(18,184,134,.16);color:var(--ok);font:600 12px/18px var(--sys)}
/* R3 12-19f: sheets over the four merchant (light) pages of this worker — the core .sheet.tall/.full rules paint
   #1C1C1E with !important, so they are overridden here with the same weight (light paper sheet, light grabber/×/dock). */
.phone:has(.screen:is([data-page="club-director"],[data-page="club-live-board"],[data-page="club-topic-detail"],[data-page="club-topic-story"]):not(.under):not(.leave)) :is(.sheet.tall,.sheet.full){background:#F7F2E9!important;border-top-color:rgba(31,26,21,.08)!important;color:var(--ink)}
.phone:has(.screen:is([data-page="club-director"],[data-page="club-live-board"],[data-page="club-topic-detail"],[data-page="club-topic-story"]):not(.under):not(.leave)) .sheet.tall.collapsed>.tall-hd{background:rgba(247,242,233,.92);box-shadow:0 .5px 0 rgba(31,26,21,.1)}
.phone:has(.screen:is([data-page="club-director"],[data-page="club-live-board"],[data-page="club-topic-detail"],[data-page="club-topic-story"]):not(.under):not(.leave)) .sheet.tall .tall-hd .tall-grab{background:rgba(31,26,21,.22)!important}
.phone:has(.screen:is([data-page="club-director"],[data-page="club-live-board"],[data-page="club-topic-detail"],[data-page="club-topic-story"]):not(.under):not(.leave)) .sheet.tall .tall-hd :is(.sh-x,.tall-lead){background:rgba(120,120,128,.14)!important;color:var(--ink)!important}
.phone:has(.screen:is([data-page="club-director"],[data-page="club-live-board"],[data-page="club-topic-detail"],[data-page="club-topic-story"]):not(.under):not(.leave)) .sheet.tall:not(.has-dock)>.dock-legal{background:linear-gradient(rgba(247,242,233,0),rgba(247,242,233,.96) 22px)}
.phone:has(.screen:is([data-page="club-director"],[data-page="club-live-board"],[data-page="club-topic-detail"],[data-page="club-topic-story"]):not(.under):not(.leave)) .sheet .tall-sub{color:var(--ink3)}
.phone:has(.screen:is([data-page="club-director"],[data-page="club-live-board"],[data-page="club-topic-detail"],[data-page="club-topic-story"]):not(.under):not(.leave)) .sheet .legal-pin{color:var(--ink3)}
.screen:is([data-page="club-director"],[data-page="club-live-board"],[data-page="club-topic-detail"],[data-page="club-topic-story"]) .state-box .ico{background:linear-gradient(160deg,#FFFDF8,#EEE7DA)!important;color:var(--ink2);box-shadow:inset 0 0 0 .5px rgba(31,26,21,.10),0 8px 24px rgba(31,26,21,.10)!important}
.screen:is([data-page="club-director"],[data-page="club-live-board"],[data-page="club-topic-detail"],[data-page="club-topic-story"]) .state-box .ico::before,.screen:is([data-page="club-director"],[data-page="club-live-board"],[data-page="club-topic-detail"],[data-page="club-topic-story"]) .state-box .ico::after{border-color:rgba(31,26,21,.07)}
.screen:is([data-page="club-director"],[data-page="club-live-board"],[data-page="club-topic-detail"],[data-page="club-topic-story"]) .sk{background:#EAE3D6!important}.screen:is([data-page="club-director"],[data-page="club-live-board"],[data-page="club-topic-detail"],[data-page="club-topic-story"]) .sk::after{background:linear-gradient(90deg,transparent,rgba(255,255,255,.6) 50%,transparent)}
.screen:is([data-page="club-director"],[data-page="club-live-board"],[data-page="club-topic-detail"],[data-page="club-topic-story"]) .cta{background:linear-gradient(rgba(245,240,230,0),var(--bg) 36%)}
/* T2 centred confirm (00 rules: no top bar, no ✕, 311 wide, r18, #4D4D4D, z 900) */
`;
    document.head.appendChild(st);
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
    live: 'running', normal: 'running', merchants: 'running', 'merchant-invite': 'running', 'merchant-confirm': 'running', paused: 'running', unknown: 'running',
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
    tog: { merchant: true, pin: true, members: false, playerBc: true },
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
  /* 12-19 (owner: pop-ups must look the same everywhere): the container is the kit's. D tall sheets pass the title
     to P.openSheet (large title, round × top right, parent scales back, pinned dock); C medium sheets start with
     <h4> like every other medium sheet. The broadcast opened from 成员 stacks as the kit's second card. The content
     stays inside .cdirect-sheet so replaceSheet() can repaint it in place. */
  function sheet(title, body, o) {
    const opt = o || {};
    const inner = `<div class="cdirect-sheet${opt.layer ? ' layer' : ''}">${body}</div>`;
    if (opt.tall) return { tall: true, title, sub: opt.sub, html: inner };
    return { html: `<h4>${esc(title)}</h4>${inner}` };
  }
  /* primary action in the kit's pinned bottom dock: grey note above the white pill */
  function dock(label, attr, dis, note, warn) {
    return `<div class="dock-legal">${note ? `<p class="legal-pin${warn ? ' warn' : ''}">${esc(note)}</p>` : ''}<button type="button" class="btn primary"${dis ? ' disabled aria-disabled="true"' : ''}${attr || ''}>${esc(label)}</button></div>`;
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
    const y = (el.querySelector('.dock-scroll') || el).scrollTop;
    const res = P.pages['club-director'].sheets[name]({});
    const html = typeof res === 'string' ? res : res.html;
    const cur = el.querySelector('.cdirect-sheet');
    if (!cur) { P.openSheet(name, !!layer); return; }
    const tmp = document.createElement('div');
    tmp.innerHTML = html;
    const next = tmp.querySelector('.cdirect-sheet');
    cur.replaceWith(next);
    const sc = el.querySelector('.dock-scroll') || el;
    // the dock of the repainted content replaces the pinned one
    const d0 = el.querySelector(':scope > .dock-legal'); const d1 = next.querySelector('.dock-legal');
    if (d1) { if (d0) d0.replaceWith(d1); else el.appendChild(d1); }
    sc.scrollTop = y;
  }
  /* destructive confirms: type A centred alert (P.openDialog), the OK button runs B.fn[cfg.cb] */
  function t2(cfg) {
    P.openDialog({ title: cfg.title, msg: cfg.msg, ok: cfg.ok, cancel: cfg.cancel, danger: true, alert: true, then: { cb: cfg.cb } });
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
    return sheet('成员', `<div class="cdirect-counts"><span>已售 3</span><span class="warn">待核销 1</span><span class="ok">已核销 1</span></div><div style="height:16px"></div>${chips(FILTERS, D.mem, 'dirMem', true)}<div style="height:14px"></div>${rows || `<p class="cdirect-note">这个筛选下还没有成员</p>`}<div class="cdirect-band"></div><button type="button" class="cdirect-entry"${B.cb('dirBcLayer')}><div class="tx"><b>定向广播</b><span>选队伍发一条现场通知。进去后先选范围再发送。</span></div><span class="chev">${G.chev(16)}</span></button>`, { tall: true });
  }

  /* C2 商家 — 12-19 round 2 (owner: "the merchants interface must be a full-height D sheet and must let me send a direct
     invitation to a merchant"). Flow and words from the mini-program 招商 drawer, not invented:
     pages/topic/components/project-host/index.wxml — summary 已招站点 / 待处理申请 / 还没人接; 站点 rows with 档位 + 招商;
     收到的申请 → 确认; layer 附近商家 (为「站」找商家, 招商码, 发给好友, rows 邀约承接, empty 附近暂时没有可以邀约的商家);
     layer 邀约承接 (这一站的合作方式 read-only — "商家只能接受或拒绝，不能换档", foot 发出邀约 / 正在发出…).
     Invite statuses: pages/coop (status 0 待确认 / 1 已接受 / 2 已拒绝 "对方已拒绝，可再邀其他商家。" + 再邀别人 /
     3 撤回 "撤回协作邀约" / 5 已过期) and director.js STATION_STATUS_TEXT (INVITED 已邀请, ACCEPTED 已接受).
     The owner's order is kept: pick merchant → stop → send (the mini-program starts from the stop; starting from a stop
     row here presets the stop). */
  const L = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh);
  const STOPS = [
    { id: 's1', no: 1, name: ['老巷口咖啡', 'Old Lane Café'], tier: ['权益', 'Perk'], terms: ['到店玩家饮品 9 折，每人 1 次', '10% off drinks for players, once each'], taker: ['拾光咖啡', 'Shiguang Coffee'], contact: '陈姐 · 138****5621' },
    { id: 's2', no: 2, name: ['老码头补给站', 'Old Wharf supply stop'], tier: ['计酬', 'Paid'], terms: ['每核销 1 位玩家 ¥8', '¥8 per verified player'], taker: ['老码头补给站', 'Old Wharf supply stop'], contact: '阿强 · 186****2210' },
    { id: 's3', no: 3, name: ['钟楼下', 'Under the clock tower'], tier: ['权益', 'Perk'], terms: ['到店玩家送一杯热饮', 'A free hot drink for players'], taker: null },
    { id: 's4', no: 4, name: ['苏河湾', 'Suhe Bay'], tier: ['引流', 'Traffic'], terms: ['不结算，只把玩家带到店里', 'No payout — players are sent to the shop'], taker: null },
  ];
  const SHOPS = [
    { id: 'm0', i: '拾', name: ['拾光咖啡', 'Shiguang Coffee'], sub: ['咖啡 · 已承接第 1 站', 'Café · already takes stop 1'], partner: true },
    { id: 'm1', i: '街', name: ['街角酒馆', 'Corner Tavern'], sub: ['酒馆 · 离第 3 站 80 米', 'Bar · 80 m from stop 3'] },
    { id: 'm2', i: '夜', name: ['夜泊小馆', 'Night Mooring Bistro'], sub: ['餐馆 · 离第 4 站 150 米', 'Bistro · 150 m from stop 4'] },
    { id: 'm3', i: '渡', name: ['渡口书店', 'Ferry Bookshop'], sub: ['书店 · 离第 4 站 220 米', 'Bookshop · 220 m from stop 4'] },
    { id: 'm4', i: '幸', name: ['幸会咖啡', 'Xinghui Coffee'], sub: ['咖啡 · 离第 3 站 300 米', 'Café · 300 m from stop 3'] },
    { id: 'm5', i: '苏', name: ['苏河面馆', 'Suhe Noodles'], sub: ['面馆 · 离第 4 站 90 米', 'Noodles · 90 m from stop 4'] },
  ];
  // newest first; st: invited (0 待确认) · accepted (1) · declined (2) · withdrawn (3) · expired (5)
  const INV = [
    { id: 'i1', m: 'm1', stop: 's3', st: 'invited', when: ['今天 10:12 发出', 'Sent today 10:12'] },
    { id: 'i2', m: 'm2', stop: 's4', st: 'declined', when: ['昨天 21:40 回复', 'Replied yesterday 21:40'] },
    { id: 'i3', m: 'm3', stop: 's4', st: 'expired', when: ['8月28日 发出', 'Sent Aug 28'] },
    { id: 'i0', m: 'm0', stop: 's1', st: 'accepted', when: ['8月20日 接受', 'Accepted Aug 20'] },
  ];
  const INV_ST = {
    invited: [['已邀请', 'Invited'], 'warn'], accepted: [['已接受', 'Accepted'], 'ok'], declined: [['已拒绝', 'Declined'], ''],
    withdrawn: [['已撤回', 'Withdrawn'], ''], expired: [['已过期', 'Expired'], ''],
  };
  const DEADLINE = ['8月30日', 'Aug 30'];
  const T = (pair) => L(pair[0], pair[1]);
  const shopOf = (id) => SHOPS.find((x) => x.id === id);
  const stopOf = (id) => STOPS.find((x) => x.id === id);
  const stopLabel = (s) => L(`第 ${s.no} 站 · ${s.name[0]}`, `Stop ${s.no} · ${s.name[1]}`);
  const pendingInv = (stopId) => INV.find((v) => v.stop === stopId && v.st === 'invited');
  const stopState = (s) => (s.taker ? 'taken' : pendingInv(s.id) ? 'invited' : 'open');
  D.apply = { m: 'm5', stop: 's4' }; // 收到的申请 (one, the mini-program confirms it in the drawer)
  D.inv = { step: 1, m: null, stop: null, fromStop: false, q: '', sending: false };
  const mini = (label, cb, arg, aria) => `<button type="button" class="cdirect-mini"${B.cb(cb, arg)}${aria ? ` aria-label="${esc(aria)}"` : ''}>${esc(label)}</button>`;
  function merchantsSheet() {
    const taken = STOPS.filter((s) => s.taker).length;
    const open = STOPS.filter((s) => stopState(s) === 'open').length;
    const sum = `<div class="cdirect-sum" role="group" aria-label="${esc(L('招商概况', 'Recruiting summary'))}"><div><b>${taken}/${STOPS.length}</b><span>${L('已招站点', 'Stops taken')}</span></div><div><b>${D.apply ? 1 : 0}</b><span>${L('待处理申请', 'Applications')}</span></div><div><b>${open}</b><span>${L('还没人接', 'Still open')}</span></div></div>`;
    const stops = card(STOPS.map((s) => {
      const k = stopState(s); const iv = pendingInv(s.id);
      const sub = k === 'taken' ? `${T(s.taker)} · ${s.contact}` : k === 'invited' ? L(`已邀请 ${shopOf(iv.m).name[0]}，待对方确认`, `Invited ${shopOf(iv.m).name[1]}, waiting for a reply`) : `${T(s.tier)} · ${T(s.terms)}`;
      const right = k === 'taken' ? `<span class="v ok">${L('已承接', 'Taken')}</span>` : k === 'invited' ? `<span class="v warn">${L('已邀请', 'Invited')}</span>` : mini(L('邀请商家', 'Invite'), 'dirInvStart', s.id, L(`为第 ${s.no} 站邀请商家`, `Invite a merchant for stop ${s.no}`));
      return row({ title: stopLabel(s), sub, right, cls: 'two' });
    }));
    const ap = D.apply ? card([row({ title: T(shopOf(D.apply.m).name), sub: L(`申请 ${stopLabel(stopOf(D.apply.stop))}`, `Applied for ${stopLabel(stopOf(D.apply.stop))}`), right: mini(L('确认', 'Confirm'), 'dirApplyOk', null, L(`确认 ${shopOf(D.apply.m).name[0]}`, `Confirm ${shopOf(D.apply.m).name[1]}`)), cls: 'two' })]) : '';
    const invRows = INV.map((v) => {
      const sh = shopOf(v.m); const st = stopOf(v.stop); const [lab0, tone] = INV_ST[v.st];
      let sub = `${stopLabel(st)} · ${T(v.when)}`;
      let act = '';
      if (v.st === 'invited') { sub += L(` · ${DEADLINE[0]}前回复`, ` · reply by ${DEADLINE[1]}`); act = mini(L('撤回', 'Withdraw'), 'dirInvWithdraw', v.id, L('撤回协作邀约', 'Withdraw the invitation')); }
      if (v.st === 'declined') { sub = `${stopLabel(st)} · ${L('对方已拒绝', 'Declined')}`; if (stopState(st) === 'open') act = mini(L('再邀别人', 'Invite another'), 'dirInvStart', st.id, L('为这一站再邀其他商家', 'Invite another merchant for this stop')); }
      if (v.st === 'expired') { sub = `${stopLabel(st)} · ${L('未回复', 'No reply')}`; if (stopState(st) === 'open') act = mini(L('再邀一次', 'Invite again'), 'dirInvAgain', v.id, L(`再邀一次 ${sh.name[0]}`, `Invite ${sh.name[1]} again`)); }
      if (v.st === 'withdrawn') sub = `${stopLabel(st)} · ${L('你已撤回', 'You withdrew it')}`;
      return `<div class="cdirect-mem cdirect-inv"><span class="cdirect-av">${esc(sh.i)}</span><div class="in"><div class="tx"><b>${esc(T(sh.name))}</b><span class="dim">${esc(sub)}</span></div><div class="cdirect-st"><b class="${tone}">${esc(T(lab0))}</b>${act}</div></div></div>`;
    }).join('');
    return sheet(L('商家', 'Merchants'), `${sum}${lab(L('站点', 'Stops'))}<div class="cdirect-pad">${stops}</div>${ap ? lab(L('收到的申请', 'Applications received')) + `<div class="cdirect-pad">${ap}</div>` : ''}${lab(L('定向邀请', 'Direct invitations'))}${invRows}${dock(L('邀请商家', 'Invite a merchant'), B.cb('dirInvStart'), false, L(`招商截止 ${DEADLINE[0]}`, `Recruiting closes ${DEADLINE[1]}`))}`, { tall: true, sub: TITLE });
  }
  /* 邀请商家 — 12-19 owner round 3 (DESIGN-STANDARD-1219 §4): two steps that advance in place inside one D sheet.
     × top-right always; back chevron top-left on step 2; no step pills, no bottom 上一步. Step 1 merchant cards (photo,
     name, rating · distance, tappable → merchant detail). Step 2 stop, terms as key-value rows, personal message, send.
     References: Strava find-friends list, Airbnb / Dianping shop cards, NRC settings rows. */
  const SHOP_X = { m0: ['assets/home-search/shop.jpg', '4.9', '120 m'], m1: ['assets/home-search/mer1.jpg', '4.7', '80 m'], m2: ['assets/midlife-day.jpg', '4.6', '150 m'], m3: ['assets/shanghai-slice.jpg', '4.8', '220 m'], m4: ['assets/home-search/friends.jpg', '4.5', '300 m'], m5: ['assets/flavor-tour.jpg', '4.7', '90 m'] };
  const cat = (x) => T(x.sub).split(' · ')[0];
  function invHead(title, back) {
    return `<div class="cdinv-hd"><span class="cdinv-lead"><button type="button" class="cdinv-x" data-close aria-label="关闭">${P.icon('xmark', 16)}</button>${back ? `<button type="button" class="cdinv-b"${B.cb('dirInvBack')} aria-label="${esc(L('返回', 'Back'))}">${G.back(18)}</button>` : ''}</span><b>${esc(title)}</b><span></span></div>`;
  }
  function shopCard(x, o) {
    const ex = SHOP_X[x.id];
    // §7 · kobra Product Cards — photo on top with rating chip, name, distance · category; select ring + check (radio);
    // the ⓘ on the photo opens the merchant page (kobra Item → detail)
    const partner = o.note === L('已合作', 'Partner');
    return `<div class="cdinv-pc${o.on ? ' is-on' : ''}${o.off ? ' is-off' : ''}"><button type="button" class="cdinv-pick cdirect-pick"${o.off ? ' aria-disabled="true"' : B.cb('dirInvShop', x.id)} role="radio" aria-checked="${!!o.on}" aria-label="${esc(T(x.name))}"><span class="cdinv-img"><img src="${ex[0]}" alt=""><span class="cdinv-rt">★ ${ex[1]}</span><span class="cdinv-ck">${P.icon('check', 13)}</span></span><span class="tx"><b>${esc(T(x.name))}</b><span>${o.off ? P.c7.badge(partner ? 'var(--green)' : 'var(--orange)', o.note) : `${ex[2]} · ${esc(cat(x))}`}</span></span></button><button type="button" class="cdinv-info" data-push="play-merchant" data-params='{"id":"${x.id}"}' aria-label="${esc(L(`查看${x.name[0]}`, `Open ${x.name[1]}`))}">${P.icon('info', 14)}</button></div>`;
  }
  function inviteSheet() {
    const v = D.inv;
    if (v.step === 3) v.step = 2;
    let body = ''; let foot = '';
    if (v.step === 1) {
      const rows = SHOPS.map((x) => {
        const dup = v.stop && INV.some((iv) => iv.m === x.id && iv.stop === v.stop && iv.st === 'invited');
        return shopCard(x, { on: v.m === x.id, off: x.partner || dup, note: x.partner ? L('已合作', 'Partner') : dup ? L('已邀请', 'Invited') : '' });
      }).join('');
      const forStop = v.stop ? L(`为${stopLabel(stopOf(v.stop))}找商家`, `For ${stopLabel(stopOf(v.stop))}`) : '';
      body = `${invHead(L('邀请商家', 'Invite a merchant'))}<div class="cdinv-q">${P.icon('search', 16)}<input type="search" data-no-dirty data-cdirect-shopq value="${esc(v.q || '')}" placeholder="${esc(L('搜索商家', 'Search merchants'))}" aria-label="${esc(L('搜索商家', 'Search merchants'))}"></div>${forStop ? `<p class="cdinv-cap">${esc(forStop)}</p>` : ''}<div class="cdinv-lab">${L('附近商家', 'Nearby')}<span>${mini(L('招商码', 'Code'), 'dirInvQr')}${mini(L('分享', 'Share'), 'dirInvShare')}</span></div><div class="cdinv-list" role="radiogroup" aria-label="${esc(L('附近商家', 'Nearby merchants'))}">${rows}</div>`;
      foot = dock(L('下一步', 'Next'), B.cb('dirInvNext'), !v.m);
    } else {
      const sh = shopOf(v.m); const ex = SHOP_X[sh.id];
      const st = v.stop ? stopOf(v.stop) : null;
      const stops = STOPS.map((s) => {
        const k = stopState(s); const on = v.stop === s.id;
        if (k !== 'open') return `<div class="cdinv-opt is-off"><span class="tx"><b>${esc(stopLabel(s))}</b><span><i class="cdinv-dot" style="background:${k === 'taken' ? 'var(--green)' : 'var(--orange)'}"></i>${esc(k === 'taken' ? L(`${s.taker[0]} 已承接`, `${s.taker[1]} has it`) : L('已邀请 · 待回复', 'Invited · pending'))}</span></span></div>`;
        return `<button type="button" class="cdinv-opt" role="radio" aria-checked="${on}"${B.cb('dirInvStop', s.id)}><span class="tx"><b>${esc(stopLabel(s))}</b><span>${esc(T(s.tier))}</span></span><span class="cdinv-rd${on ? ' on' : ''}"></span></button>`;
      }).join('');
      const terms = st ? `<div class="cdinv-lab">${L('条款', 'Terms')}</div><div class="cdinv-kv"><div><span>${L('合作方式', 'Type')}</span><b>${esc(T(st.tier))}</b></div><div><span>${L('玩家权益', 'Player perk')}</span><b>${esc(T(st.terms))}</b></div><div><span>${L('有效期至', 'Valid until')}</span><b>${esc(T(DEADLINE))}</b></div></div>` : '';
      body = `${invHead(L('邀约设置', 'Invitation'), true)}<button type="button" class="cdinv-to" data-push="play-merchant" data-params='{"id":"${sh.id}"}'><img src="${ex[0]}" alt=""><span class="tx"><b>${esc(T(sh.name))}</b><span>★ ${ex[1]} · ${ex[2]} · ${esc(cat(sh))}</span></span>${G.chev(14)}</button><div class="cdinv-lab">${L('站点', 'Stop')}</div><div class="cdinv-g" role="radiogroup">${stops}</div>${terms}<div class="cdinv-lab">${L('留言', 'Message')}</div><div class="cdinv-msg"><textarea data-cdirect-msg maxlength="50" rows="2" placeholder="${esc(L('说一句话（可选）', 'Add a note (optional)'))}" aria-label="${esc(L('留言', 'Message'))}">${esc(v.msg || '')}</textarea><span data-cdirect-cnt>${(v.msg || '').length}/50</span></div>`;
      foot = dock(v.sending ? L('正在发出…', 'Sending…') : L('发出邀约', 'Send invitation'), B.cb('dirInvSend'), v.sending || !v.stop);
    }
    return { tall: true, html: `<div class="cdirect-sheet layer cdinv"><span hidden data-cdirect-inv></span>${body}${foot}</div>` };
  }

  /* C3 更多 */
  function moreSheet() {
    const tog = (key, title, sub) => `<div class="cdirect-row${sub ? ' two' : ''} tog"><div class="tx"><b>${esc(title)}</b>${sub ? `<span>${esc(sub)}</span>` : ''}</div><button type="button" role="switch" aria-checked="${D.tog[key]}" class="cdirect-tog${D.tog[key] ? ' on' : ''}"${B.cb('dirTog', key)} aria-label="${esc(title)}"></button></div>`;
    return sheet('更多', `<div class="cdirect-list">${[
      row({ title: '编辑主题内容', chev: true, cb: 'dirEdit' }),
      row({ title: '剧情与玩法', value: '3 章 · 7 站', chev: true, cb: 'dirStory' }),
      row({ title: '核销台账', chev: true, cb: 'dirLedger' }),
      row({ title: '场次管理', value: '6 场', chev: true, cb: 'dirSeries' }),
      row({ title: '退出与暂停规则', chev: true, cb: 'dirRules' }),
    ].join('')}${lab('开放商家对接')}${tog('merchant', '开放商家承接', '')}${lab('现场')}${tog('playerBc', '允许队员广播', '')}${lab('在俱乐部页的展示')}${tog('pin', '置顶在俱乐部主页', '')}${tog('members', '只对成员可见', '')}</div><div class="cdirect-band"></div><button type="button" class="cdirect-end"${B.cb('dirEndTheme')}><b>结束主题</b><span>未核销的票原价退回</span></button>`, { tall: true });
  }

  /* J6 出示团码 */
  function codeSheet() {
    return sheet('出示团码', `<div class="cdirect-gap"></div><div class="cdirect-qrcard">${qrSvg()}<b class="cdirect-qr-t">${esc(TITLE)}</b><p class="cdirect-qr-m">8月31日 周六 14:00 · 12 人</p></div><p class="cdirect-foot2" style="margin-top:22px;font-size:13px">仅限本场</p>`);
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
      ? dock('发送', B.cb('dirBcSend'), !ready)
      : dock('确认发送', B.cb('dirBcSend'), !ready);
    return `${head}${layer ? '<div style="height:4px"></div>' : ''}${chips(scopes, D.scope, 'dirBcScope')}<div class="cdirect-pad" style="margin-top:12px">${list}</div>${lab('内容')}<input class="cdirect-input" data-cdirect-bc maxlength="80" aria-label="广播内容" value="${esc(D.bc)}"><div class="cdirect-pad" style="margin-top:12px">${card([row({ title: '发送前预览', value: count, cls: 'h50' })])}</div>${tail}`;
  }
  function broadcastSheet() {
    return sheet('定向广播', bcBody(false), { tall: true });
  }
  function broadcastLayer() {
    return sheet('定向广播', bcBody(true), { tall: true, layer: true });
  }

  /* D4 章节控制 */
  function chapterSheet() {
    return sheet('章节控制', `<div class="cdirect-gap"></div><div class="cdirect-pad">${card([
      row({ title: '第一章 · 苏州河的回声', sub: '3 站 · 12 人在场', value: '已开放', tone: 'ok' }),
      row({ title: '第二章 · 霓虹拾光', sub: '4 站 · 未开放', value: '解锁', tone: 'hi' }),
      row({ title: '第三章 · 苏河湾夜话', sub: '未招商', value: '无站点' }),
    ])}</div>${dock('确认解锁章节', B.cb('dirUnlock'), false, '解锁后不可撤回', true)}`);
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
    ])}</div>${lab('现场看板')}<div class="cdirect-pad">${card([row({ title: '队伍状态', chev: true, cb: 'dirLive' })])}</div>`);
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
      row({ title: '接管「三队 · 向导」', value: '接管', tone: 'hi', cb: 'dirTake' }),
    ])}</div>${dock('确认分配', B.cb('dirRoleOk'))}`);
  }

  /* D8 现场事件 */
  function incidentSheet() {
    const modes = [{ id: 'pause', label: '暂停本站' }, { id: 'fallback', label: '兜底完成' }, { id: 'reject', label: '驳回重交' }];
    return sheet('现场事件', `<div class="cdirect-gap"></div><div class="cdirect-pad">${card([
      row({ title: '商家暂停', sub: '幸会咖啡 · 临时排队,预计 15 分钟', value: '处理', tone: 'warn' }),
      row({ title: '商家兜底', sub: '老码头补给站 · 物料缺失,改为兜底完成', value: '处理', tone: 'warn' }),
      row({ title: '任务驳回', sub: '三队第 2 站照片不符,已驳回待重交', value: '处理', tone: 'bad' }),
    ])}</div>${lab('处理方式')}${chips(modes, D.mode, 'dirMode')}${dock('确认处理', B.cb('dirIncidentOk'))}`);
  }

  /* J8 退出与暂停规则 */
  const RULES = [
    ['退出俱乐部', [
      ['主理人不能直接退出', '先转让主理人或解散俱乐部'],
      ['退出即终止会籍', '未开始的场次随之取消'],
      ['群聊一并退出', '清理失败时退出不生效', 'warn'],
    ]],
    ['退出队伍', [
      ['最后一人退出', '队伍解散，群聊关闭'],
      ['队长退出', '自动移交给最早加入的队员'],
    ]],
    ['退款', [
      ['已核销不退', '探店日转人工处理', 'bad'],
      ['过了截止时间不退', '以集合 / 开始时间为准'],
      ['进入履约窗不退', ''],
      ['截止时间缺失', '转人工处理', 'warn'],
    ]],
    ['暂停一个站点', [
      ['原因和恢复时间必填', ''],
      ['需绑定已批准的备用方案', ''],
      ['暂停期间本站停摆', '玩家不能提交，商家不能核验'],
      ['只影响本站', '已发权益和已完成提交不变'],
      ['兜底完成自动记录', '玩家到达备用站点即记为完成', 'warn'],
    ]],
    ['取消一整场', [
      ['下架、退款、终止候补', '原因 2–255 字，随通知发出', 'bad'],
    ]],
  ];
  function rulesSheet() {
    const body = RULES.map(([h, rows]) => `<div class="cdirect-rule">${lab(h)}<div class="cdirect-card">${rows.map(([t, d, tone]) => row({ title: t, sub: d, cls: tone || '' })).join('')}</div></div>`).join('');
    return sheet('退出与暂停规则', `${body}`, { tall: true });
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
    // R3 12-19f: one inset-grouped list (NATIVE-RULES §2 "List rows with chevrons"), not a chip row
    const r = (title, value, attr, icon) => `<button type="button" class="cdirect-row cdirect-trow"${attr}><span class="cdirect-tic">${icon}</span><div class="tx"><b>${esc(title)}</b></div>${value ? `<span class="v">${esc(value)}</span>` : ''}<span class="chev">${G.chev(16)}</span></button>`;
    return `<div class="cdirect-sec"><b>现场</b></div><div class="cdirect-card" aria-label="现场工具">${r('队伍状态', '4 队', ' data-push="club-live-board"', G.people(18))}${r('队伍进度', '3 / 4 完成', ' data-sheet="teams"', G.clock(18))}${r('手动解锁章节', '第二章', ' data-sheet="chapter"', G.code(18))}${r('角色分配', '2 人待分配', ' data-sheet="roles"', G.pencil(18))}${r('现场事件', '3', ' data-sheet="incident"', G.info(18))}${r('定向广播', '', ' data-sheet="broadcast"', G.cup(18))}</div>`;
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
    return `<div class="cdirect cdirect-page">${kicker('站点准备')}${card([
      row({ title: '第 1 站 幸会咖啡', value: '已准备', tone: 'ok' }),
      row({ title: '第 2 站 老码头补给站', value: '已准备', tone: 'ok' }),
      row({ title: '第 3 站 旧钟楼', value: '未准备', tone: 'warn' }),
    ])}${kicker('队伍与角色')}${card([
      row({ title: '已组队', value: '4 队 / 18 人', on: { sheet: 'teams' }, aria: '查看队伍进度' }),
      row({ title: '角色已分配', value: '16 人', on: { sheet: 'roles' }, aria: '角色分配' }),
      row({ title: '待分配', value: '2 人', tone: 'warn', on: { sheet: 'roles' }, aria: '角色分配' }),
      row({ title: '成员待同步', value: '0 人' }),
    ])}${pill('开始活动', B.cb('dirStart'), false, true)}<p class="cdirect-warn">还有 1 个站点未准备</p></div>`;
  }

  /* D9 活动复盘 */
  function recapPage() {
    return `<div class="cdirect cdirect-page">${kicker('活动漏斗')}<div class="cdirect-metrics"><div><b>24</b><span>付费</span></div><div><b>18</b><span>到场</span></div><div><b>16</b><span>提交</span></div></div>${kicker('完成情况')}${card([
      row({ title: '完成队伍 / 可统计队伍', value: '3 / 4' }),
      row({ title: '正常完成', value: '2 队', tone: 'ok' }),
      row({ title: '兜底完成', value: '1 队', tone: 'warn' }),
      row({ title: '未完成', sub: '三队第 3 站未提交', value: '1 队' }),
    ])}${kicker('榜单')}${card([
      row({ title: '对玩家显示榜单', value: D.board ? '显示榜单' : '不显示榜单', tone: D.board ? 'ok' : '', cb: 'dirBoard' }),
      row({ title: '榜单状态', value: D.board ? '已生效' : '未生效' }),
    ])}</div>`;
  }

  /* E1 场次系列 */
  function seriesPage() {
    return `<div class="cdirect cdirect-page">${kicker('日期清单')}${card([
      row({ title: '8月29日 周四 18:30', sub: '12 人已报名 · 不可编辑', value: '已锁定' }),
      row({ title: '8月31日 周六 14:00', sub: '3 人已报名', value: '编辑', tone: 'hi', cb: 'dirEditDate' }),
      row({ title: '9月5日 周四 18:30', sub: '未开售', value: '编辑', tone: 'hi', cb: 'dirEditDate' }),
      row({ title: '9月7日 周六 14:00', sub: '已退款 4 单', value: '本场已取消', tone: 'bad' }),
      row({ title: '添加日期', value: '+', tone: 'plus', cb: 'dirAddDate' }),
    ])}${kicker('重复方式')}${card([
      row({ title: '首次日期', value: '8月29日' }),
      row({ title: '重复', value: '每周四、周六' }),
      row({ title: '场次数', value: '6 场' }),
      row({ title: '默认负责人', value: '林岸' }),
    ])}${kicker('容量与候补')}${card([
      row({ title: '容量', value: '24 人 / 场' }),
      row({ title: '满员后开启候补', value: '已开', tone: 'ok' }),
      row({ title: '候补认领窗口', value: '30 分钟' }),
    ])}${kicker('本场管理')}${card([
      row({ title: '本场名册', value: '12 人' }),
      D.cancelled
        ? row({ title: '取消本场', value: '已取消', tone: 'bad' })
        : row({ title: '取消本场', cls: 'is-danger', cb: 'dirCancel' }),
    ])}</div>`;
  }

  P.page({
    id: 'club-director',
    title: '活动导演台',
    area: '俱乐部 · 主理人',
    route: '/pages/club/topic-detail/index (导演台)',
    states: ['running', 'confirmed', 'selfrun', 'ended', 'preparing', 'recap', 'series', 'loading', 'error', 'network', 'empty', 'merchants', 'merchant-invite', 'merchant-confirm'],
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
      merchantInvite: inviteSheet,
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
      if (key === 'empty') return ui.empty({ title: '还没有活动', detail: '在俱乐部管理里开一场', action: { label: '俱乐部管理', on: { push: 'club-workbench' } } });
      if (key === 'preparing') return prepPage();
      if (key === 'recap') return recapPage();
      if (key === 'series') return seriesPage();
      if (key === 'confirmed' || key === 'ended' || key === 'selfrun') return activity(key);
      return activity('running');
    },
    // 12-19 round 2 review states: open the 商家 D sheet / the 邀请商家 second card at step 1 / step 3
    bind: (root, ctx) => {
      const st = ctx.state;
      if (st !== 'merchants' && st !== 'merchant-invite' && st !== 'merchant-confirm') return;
      setTimeout(() => {
        if (!root.isConnected) return;
        P.openSheet('merchants');
        if (st === 'merchant-invite') setTimeout(() => B.fn.dirInvStart(), 380);
        if (st === 'merchant-confirm') setTimeout(() => { D.inv = { step: 2, m: 'm4', stop: 's4', fromStop: false, q: '', sending: false, msg: '周末客流大，想请你们承接终点站。' }; P.openSheet('merchantInvite', true); }, 380);
      }, 120);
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
  /* 商家 · 邀请商家 (12-19 round 2) */
  const invOpen = () => { const el = document.getElementById('sheet'); return !!(el && el.classList.contains('on') && el.querySelector('.cdirect-sheet.layer [data-cdirect-inv]')); };
  const invPaint = () => (invOpen() ? replaceSheet('merchantInvite') : P.openSheet('merchantInvite', true));
  B.fn.dirInvStart = (stopId) => { D.inv = { step: 1, m: null, stop: stopId || null, fromStop: !!stopId, q: '', sending: false }; P.openSheet('merchantInvite', true); };
  B.fn.dirInvAgain = (id) => { const v = INV.find((x) => x.id === id); if (!v) return; D.inv = { step: 2, m: v.m, stop: v.stop, fromStop: true, q: '', sending: false }; P.openSheet('merchantInvite', true); };
  B.fn.dirInvShop = (id) => { D.inv.m = id; P.haptic('selection'); invPaint(); };
  B.fn.dirInvStop = (id) => { D.inv.stop = id; P.haptic('selection'); invPaint(); };
  B.fn.dirInvNext = () => { const v = D.inv; if (v.step === 1 && v.m) { v.step = 2; invPaint(); const sc = document.querySelector('#sheet .dock-scroll'); if (sc) sc.scrollTop = 0; } };
  B.fn.dirInvBack = () => { const v = D.inv; v.step = 1; if (!v.fromStop) v.stop = null; invPaint(); };
  document.addEventListener('input', (e) => { const m = e.target.closest && e.target.closest('[data-cdirect-msg]'); if (!m) return; D.inv.msg = m.value.slice(0, 50); const c = document.querySelector('#sheet [data-cdirect-cnt]'); if (c) c.textContent = `${D.inv.msg.length}/50`; });
  B.fn.dirInvQr = () => P.toast(L('已打开这一站的招商码', 'Showing this stop’s recruit code'));
  B.fn.dirInvShare = () => P.toast(L('已打开分享，把位置卡发给好友', 'Share opened — send the location card'));
  B.fn.dirInvSend = () => {
    const v = D.inv; if (v.sending || !v.m || !v.stop) return;
    v.sending = true; invPaint();
    setTimeout(() => {
      INV.unshift({ id: 'i' + Date.now(), m: v.m, stop: v.stop, st: 'invited', when: ['刚刚发出', 'Sent just now'] });
      v.sending = false;
      P.haptic('success');
      P.closeTop();
      setTimeout(() => { replaceSheet('merchants'); P.toast(L('已发出邀约，等对方确认', 'Invitation sent — waiting for the merchant')); }, 330);
    }, 650);
  };
  B.fn.dirInvWithdraw = (id) => { D.withdraw = id; P.openDialog({ title: L('撤回协作邀约？', 'Withdraw the invitation?'), msg: L('对方会收到撤回通知。撤回后这一站可以再邀其他商家。', 'The merchant is told it was withdrawn. You can then invite another merchant for this stop.'), ok: L('撤回', 'Withdraw'), cancel: L('再想想', 'Not now'), danger: true, alert: true, then: { cb: 'dirInvWithdrawOk' } }); };
  B.fn.dirInvWithdrawOk = () => { const v = INV.find((x) => x.id === D.withdraw); if (v) { v.st = 'withdrawn'; v.when = ['刚刚撤回', 'Withdrawn just now']; } if (document.querySelector('#dialog.on, .dialog.on')) P.closeTop(); setTimeout(() => { replaceSheet('merchants'); P.toast(L('已撤回邀约', 'Invitation withdrawn')); }, 120); };
  B.fn.dirApplyOk = () => { const a = D.apply; if (!a) return; const st = stopOf(a.stop); st.taker = shopOf(a.m).name; st.contact = '老苏 · 139****7730'; D.apply = null; P.haptic('success'); replaceSheet('merchants'); P.toast(L(`已确认 ${shopOf(a.m).name[0]} 承接${stopLabel(st)}`, `${shopOf(a.m).name[1]} now takes ${stopLabel(st)}`)); };
  document.addEventListener('input', (e) => {
    const q = e.target.closest && e.target.closest('[data-cdirect-shopq]'); if (!q) return;
    D.inv.q = q.value; const k = q.value.trim().toLowerCase(); let n = 0;
    q.closest('.cdirect-sheet').querySelectorAll('.cdirect-pick').forEach((b) => { const hit = !k || b.textContent.toLowerCase().includes(k); b.hidden = !hit; if (hit) n++; });
    let em = q.closest('.cdirect-sheet').querySelector('[data-cdirect-noshop]');
    if (!n && !em) { em = document.createElement('p'); em.className = 'cdirect-note'; em.dataset.cdirectNoshop = ''; em.style.textAlign = 'center'; em.textContent = L('附近暂时没有可以邀约的商家', 'No merchants nearby to invite right now'); q.parentNode.querySelector('[role="radiogroup"]').appendChild(em); }
    if (em) em.hidden = n > 0;
  });
  B.fn.dirTog = (key) => { D.tog[key] = !D.tog[key]; if (key === 'playerBc') P.teamBcAllowed = D.tog[key]; P.haptic('selection'); replaceSheet('more'); };
  B.fn.dirEdit = () => later(() => P.nav.push('club-topic-detail'));
  B.fn.dirLive = () => later(() => P.nav.push('club-live-board'));
  B.fn.dirStory = () => later(() => P.nav.push('club-topic-story'));
  B.fn.dirLedger = () => later(() => P.nav.push('club-checkin'));
  B.fn.dirEditDate = () => P.toast('已打开场次编辑');
  B.fn.dirAddDate = () => P.toast('已按重复方式添加 2 场');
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
    msg: '玩家将不能再提交，复盘随后生成。',
    cancel: '再想想',
    ok: '结束活动',
    cb: 'dirEndOk',
  });
  B.fn.dirEndOk = () => { P.closeOverlays(); P.haptic('success'); P.nav.setState('ended'); };
  B.fn.dirStart = () => P.openDialog({ title: '还有 1 个站点未准备', msg: '第 3 站 旧钟楼', ok: '去看看', alert: true, then: { sheet: 'merchants' } });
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

  /* 12-19d 邀请商家 */
  const stInv = document.createElement('style');
  stInv.textContent = `
.cdinv{padding:0 20px 24px!important;text-align:left}
.cdinv-hd{position:sticky;top:0;z-index:5;display:grid;grid-template-columns:88px 1fr 88px;align-items:center;height:64px;margin:0 -20px 8px;padding:8px 16px 0;background:transparent}
.cdinv-hd b{text-align:center;font:600 17px var(--sysd)}
.cdinv-lead{display:flex;gap:8px}
.cdinv-x{width:40px;height:40px;min-width:40px;border-radius:22px;padding:0;border:.5px solid var(--glass-edge);background:var(--glass);backdrop-filter:blur(20px) saturate(170%);-webkit-backdrop-filter:blur(20px) saturate(170%);box-shadow:0 2px 10px rgba(31,26,21,.10);color:var(--ink);display:grid;place-items:center;cursor:pointer}
.cdinv-b{width:40px;height:40px;border-radius:20px;border:.5px solid var(--glass-edge);background:var(--glass);box-shadow:0 2px 10px rgba(31,26,21,.10);color:var(--ink);display:grid;place-items:center;cursor:pointer}
.cdinv-q{display:flex;align-items:center;gap:8px;height:40px;padding:0 12px;border-radius:12px;background:rgba(118,118,128,.12);color:var(--ink3)}
.cdinv-q input{flex:1;min-width:0;border:0;background:none;color:var(--ink);font:400 17px var(--sys);outline:none}
.cdinv-cap{margin:12px 0 0;font-size:14px;color:var(--ink3)}
.cdinv-lab{display:flex;align-items:center;justify-content:space-between;margin:28px 0 10px;font:600 20px var(--sysd)}
.cdinv-lab span{display:flex;gap:8px}
.cdinv-list{display:grid;grid-template-columns:1fr 1fr;gap:12px}
.cdinv-pc{position:relative;border-radius:20px;background:var(--r3-card);overflow:hidden;box-shadow:inset 0 0 0 2px transparent;transition:box-shadow .2s,transform .3s var(--spring)}
.cdinv-pc:active{transform:scale(.97)}
.cdinv-pc.is-on{box-shadow:0 0 0 2px var(--ink)}
.cdinv-pc.is-off{opacity:.55}
.cdinv-pc .cdinv-pick{display:flex;flex-direction:column;align-items:stretch;gap:0;width:100%;min-height:0;padding:0}
.cdinv-img{position:relative;display:block;flex:0 0 auto;height:0;padding-bottom:75%;overflow:hidden;background:var(--raised)}
.cdinv-img img{position:absolute;inset:0;width:100%;height:100%!important;min-height:0!important;object-fit:cover;display:block}
.cdinv-list{align-items:start}
.cdinv-rt{position:absolute;left:8px;bottom:8px;height:22px;padding:0 8px;border-radius:11px;background:rgba(0,0,0,.55);-webkit-backdrop-filter:blur(10px);backdrop-filter:blur(10px);font:600 12px/22px var(--sys);color:#fff}
.cdinv-ck{position:absolute;right:8px;top:8px;width:24px;height:24px;border-radius:50%;display:grid;place-items:center;background:rgba(0,0,0,.35);box-shadow:inset 0 0 0 1.5px rgba(255,255,255,.7);color:transparent;transition:all .25s var(--spring)}
.cdinv-pc.is-on .cdinv-ck{background:var(--r3-pri-bg);color:var(--r3-pri-fg);box-shadow:none;transform:scale(1.08)}
.cdinv-pc.is-off .cdinv-ck{display:none}
.cdinv-pc .tx{padding:10px 12px 12px}
.cdinv-pc .tx b{white-space:nowrap;overflow:hidden;text-overflow:ellipsis;font-size:15px!important}
.cdinv-pc .tx>span{font-size:13px!important}
.cdinv-info{position:absolute;left:6px;top:6px;width:30px;height:30px;border:0;border-radius:50%;display:grid;place-items:center;background:rgba(0,0,0,.45);-webkit-backdrop-filter:blur(10px);backdrop-filter:blur(10px);color:#fff;cursor:pointer}
.cdinv-info::after{content:"";position:absolute;inset:-7px}
.cdinv-shop{display:flex;align-items:stretch;border-radius:20px;background:var(--r3-card);overflow:hidden;box-shadow:inset 0 0 0 2px transparent;transition:box-shadow .2s}
.cdinv-shop.is-on{box-shadow:inset 0 0 0 2px var(--ink)}
.cdinv-shop.is-off{opacity:.5}
.cdinv-ph{flex:0 0 88px;padding:0;border:0;background:var(--raised);cursor:pointer}
.cdinv-ph img{width:88px;height:100%;min-height:80px;object-fit:cover;display:block}
.cdinv-pick{flex:1;min-width:0;display:flex;align-items:center;gap:12px;min-height:80px;padding:12px 16px;border:0;background:none;color:inherit;text-align:left;font:inherit;cursor:pointer}
.cdinv-pick .tx,.cdinv-opt .tx,.cdinv-to .tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:4px}
.cdinv-pick .tx b,.cdinv-opt .tx b,.cdinv-to .tx b{font:600 16px var(--sys)}
.cdinv-pick .tx span,.cdinv-opt .tx span,.cdinv-to .tx span{display:flex;align-items:center;gap:6px;font-size:14px;color:var(--ink3);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.cdinv-nt{flex:0 0 auto;display:inline-flex;align-items:center;gap:6px;font-size:14px;color:var(--ink3)}
.cdinv-ph img{height:80px!important;min-height:0!important}
.cdinv-rd{flex:0 0 auto;width:24px;height:24px;border-radius:50%;border:2px solid var(--ink3);box-sizing:border-box}
.cdinv-rd.on{border:7px solid var(--ink)}
.cdinv-to{display:flex;align-items:center;gap:14px;width:100%;min-height:72px;padding:12px 16px;border:0;border-radius:20px;background:var(--r3-card);color:inherit;text-align:left;font:inherit;cursor:pointer}
.cdinv-to img{width:52px;height:52px;border-radius:14px;object-fit:cover}
.cdinv-to>svg{color:var(--ink3);flex:0 0 auto}
.cdinv-g{border-radius:20px;background:var(--r3-card);overflow:hidden}
.cdinv-opt{display:flex;align-items:center;gap:12px;width:100%;min-height:64px;padding:10px 16px;border:0;background:none;color:inherit;text-align:left;font:inherit;cursor:pointer;box-sizing:border-box}
.cdinv-opt+.cdinv-opt{box-shadow:inset 0 .5px 0 var(--line)}
.cdinv-opt.is-off{cursor:default}.cdinv-opt.is-off .tx b{color:var(--ink3)}
.cdinv-dot{width:8px;height:8px;border-radius:50%;flex:0 0 auto;font-style:normal}
.cdinv-kv{border-radius:20px;background:var(--r3-card);padding:0 16px}
.cdinv-kv div{display:flex;align-items:center;justify-content:space-between;gap:16px;min-height:52px}
.cdinv-kv div+div{box-shadow:inset 0 .5px 0 var(--line)}
.cdinv-kv span{font-size:15px;color:var(--ink3);flex:0 0 auto}
.cdinv-kv b{font:500 15px var(--sys);text-align:right}
.cdinv-msg{position:relative;border-radius:20px;background:var(--r3-card);padding:14px 16px 28px}
.cdinv-msg textarea{width:100%;border:0;background:none;color:var(--ink);font:400 16px/1.4 var(--sys);resize:none;outline:none;min-height:46px}
.cdinv-msg span{position:absolute;right:16px;bottom:10px;font-size:13px;color:var(--ink3);font-variant-numeric:tabular-nums}
`;
  document.head.appendChild(stInv);

  /* R3 12-19f: English for the strings this pass added */
  Object.assign(window.__EN = window.__EN || {}, {
    '队伍状态': 'Team status', '4 队': '4 teams', '3 / 4 完成': '3 / 4 done', '2 人待分配': '2 unassigned', '还有 1 个站点未准备': '1 stop isn’t ready',
    '在俱乐部管理里开一场': 'Start one from club management', '解锁后不可撤回': 'Can’t be undone', '未招商': 'No merchant yet', '接管「三队 · 向导」': 'Take over Team 3 · Guide',
    '仅限本场': 'This session only', '未核销的票原价退回': 'Unused tickets are refunded in full', '对玩家显示榜单': 'Show leaderboard to players',
    '已打开场次编辑': 'Editing session', '已按重复方式添加 2 场': 'Added 2 sessions', '玩家将不能再提交，复盘随后生成。': 'Players can’t submit any more. The recap follows.',
    '3 章 · 7 站': '3 chapters · 7 stops', '暂无场次': 'No sessions', '外白渡桥商家未确认': 'Garden Bridge merchant not confirmed', '3 队': '3 teams',
    '结束后不能再核销或调整队伍，不可撤销。': 'No more check-ins or team changes. Can’t be undone.', '仅主办方与接待方可见': 'Only hosts and stop partners see this',
    '先转让主理人或解散俱乐部': 'Transfer ownership or dissolve the club first', '退出即终止会籍': 'Leaving ends the membership', '未开始的场次随之取消': 'Upcoming sessions are cancelled',
    '群聊一并退出': 'Group chats are left too', '清理失败时退出不生效': 'If that fails, you stay in', '最后一人退出': 'Last member leaves', '队伍解散，群聊关闭': 'Team disbands, chat closes',
    '队长退出': 'Leader leaves', '自动移交给最早加入的队员': 'Passes to the earliest member', '探店日转人工处理': 'Shop days go to support',
    '过了截止时间不退': 'No refund after the cut-off', '以集合 / 开始时间为准': 'Meeting or start time applies', '进入履约窗不退': 'No refund inside the service window',
    '截止时间缺失': 'Cut-off missing', '转人工处理': 'Sent to support', '原因和恢复时间必填': 'Reason and resume time required',
    '需绑定已批准的备用方案': 'Needs an approved backup plan', '暂停期间本站停摆': 'The stop is closed while paused', '玩家不能提交，商家不能核验': 'No submissions, no check-ins',
    '只影响本站': 'Only this stop', '已发权益和已完成提交不变': 'Perks and submissions stay', '兜底完成自动记录': 'Backup completion is automatic',
    '玩家到达备用站点即记为完成': 'Reaching the backup stop counts', '下架、退款、终止候补': 'Unlist, refund, end the waitlist', '原因 2–255 字，随通知发出': 'Reason (2–255 chars) goes out with the notice',
    '仅导演和队长可见': 'Directors and leaders only', '队伍进度': 'Team progress', '现场': 'Live',
  });
})(window.Proto);
