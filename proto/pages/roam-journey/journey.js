/* Lane roam-journey · /subpackageJourney — rebuilt 12-18 to match the mini-program exactly (owner: "mini-program design
   only"). Source: chengyinhub-xcx/subpackageJourney/pages/{report,landing,seats,promo,settle,xmas,xmas/city} (.wxml/.wxss/.js),
   style/journey.wxss, components/rank-board, components/cy-illus, components/xmas-map, data/xmas-tree-hunt.js.
   Sizes: rpx / 2 = px. Colours: theme-dark tokens (page #000, group rgba(255,255,255,.07), text #F8F8F8 / #C7C7C7).
   Every wx:if state of each page is a review-panel state; the missing-param shots are F309–F313, the xmas shots F317/F318.
   gameplay/xmas.js used to register a second, invented copy of the two xmas routes (ids xmas-intro / xmas-hunt); those ids
   now alias the pages below (see the end of this file) so every link shows the same mini-program layout. */
(function (P) {
  'use strict';
  const I = P.icon, esc = P.esc, ui = P.ui;
  const AREA = '旅程';
  const A = (n) => 'assets/xcx/' + n;
  const at = (o) => ui.attrs(o);
  const JX = (P.jx = { st: { mode: {}, sel: 0 }, acts: {} });
  JX.act = (n, fn) => { JX.acts[n] = fn; };
  document.addEventListener('click', (e) => {
    const phone = document.getElementById('phone');
    const t = e.target.closest && e.target.closest('[data-jx]');
    if (!t || !phone || !phone.contains(t)) return;
    const fn = JX.acts[t.dataset.jx];
    if (fn) { e.preventDefault(); e.stopPropagation(); fn(t, e); }
  }, true);

  /* ---------------- page-scoped CSS (journey.wxss + per-page wxss, rpx/2) ---------------- */
  const CSS = `
.screen[data-page="journey-report"],.screen[data-page="journey-landing"],.screen[data-page="journey-seats"],.screen[data-page="journey-promo"],.screen[data-page="journey-settle"]{background:#000!important}
.screen[data-page^="journey-"]>.amb,.screen[data-page^="xmas-"]>.amb{display:none}
.screen[data-page="journey-xmas"],.screen[data-page="journey-xmas-city"],.screen[data-page="xmas-intro"],.screen[data-page="xmas-hunt"]{background:#1A2550!important}
.jx{color:#F8F8F8;min-height:calc(100% - 106px);display:flex;flex-direction:column;box-sizing:border-box;font-family:var(--sys)}
.jx-pt{font:800 29px/1.22 var(--sysd);margin:24px 0 8px;padding:0 16px}.jx-pt.c{text-align:center}
.jx-st{flex:1;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:12px;padding:0 24px 170px;text-align:center}
.jx-st .ic{width:64px;height:64px;border-radius:50%;display:grid;place-items:center;background:rgba(255,255,255,.07);color:#F8F8F8}
.jx-st .ic svg{width:28px;height:28px}
.jx-st b{font:600 16px var(--sys)}
.jx-st .jx-cta{margin-top:8px;min-height:44px;padding:0 32px;border:0;border-radius:12px;background:#F8F8F8;color:#0A0A0A;font:600 14px var(--sys);cursor:pointer}
.jx-em{display:flex;flex-direction:column;align-items:center;padding:24px 16px;text-align:center}
.jx-em .g{width:120px;height:90px;display:grid;place-items:center;color:#C7C7C7;margin-bottom:12px}.jx-em .g svg{width:32px;height:32px}
.jx-em b{font:600 18px var(--sys);color:#F8F8F8}
.jx-em .jx-cta{margin-top:12px;padding:0 16px;height:44px;border:0;border-radius:999px;background:#F8F8F8;color:#0A0A0A;font:12px var(--sys);cursor:pointer}
.jx-em .spin{width:24px;height:24px;margin-bottom:12px;border:2px solid #C7C7C7;border-top-color:transparent;border-radius:50%;animation:jxspin .8s linear infinite}
.jx-em .art{position:relative;width:260px;height:250px;margin-bottom:12px}.jx-em .art img{position:absolute}
.jx-em .art .bg{left:0;top:0;width:100%;height:100%}.jx-em .art .fg{left:21.17%;top:14%;width:57.8%;height:72%}
.jx-em.sm{padding:8px 12px}.jx-em.sm b{font:500 11px var(--sys);color:#A8A8A8}.jx-em.sm .art{width:120px;height:115px}.jx-em.sm .g{width:80px;height:60px}.jx-em.sm .g svg{width:24px;height:24px}
@keyframes jxspin{to{transform:rotate(360deg)}}
.jx-head{display:flex;flex-direction:column;align-items:center;padding:8px 19px 0;text-align:center}
.jx-eb{font-size:12px;color:#C7C7C7}
.jx-pill{margin-top:8px;padding:4px 15.5px;border-radius:999px;font:600 12px var(--sys);background:rgba(255,255,255,.07);color:#F8F8F8}
.jx-pill.win{background:rgba(34,197,94,.14);color:#22C55E}
.jx-grid{display:flex;margin:19px 19px 0;border-radius:14px;background:rgba(255,255,255,.07);border:.5px solid rgba(255,255,255,.07)}
.jx-stat{flex:1;min-width:0;display:flex;flex-direction:column;align-items:center;gap:4px;padding:16px 0}
.jx-stat+.jx-stat{border-left:.5px solid rgba(255,255,255,.07)}
.jx-stat .v{font:700 18px var(--sys);font-variant-numeric:tabular-nums}.jx-stat .v.m{font:500 14px var(--sys);color:#C7C7C7;padding:5px 0}
.jx-stat .l{font-size:12px;color:#C7C7C7}
.jx-sec{margin:27px 19px 0;display:flex;flex-direction:column;gap:9.5px}.jx-sec.first{margin-top:12px}
.jx-sec>h3{margin:0;font:700 16px var(--sys)}
.jx-grp{border-radius:14px;overflow:hidden;background:rgba(255,255,255,.07)}
.jx-row{position:relative;display:flex;align-items:center;gap:12px;min-height:44px;padding:10px 15.5px;box-sizing:border-box}
.jx-row[data-sheet],.jx-row[data-push],.jx-row[data-jx]{cursor:pointer}
.jx-row+.jx-row::before{content:'';position:absolute;top:0;left:15.5px;right:0;height:.5px;background:rgba(255,255,255,.07)}
.jx-row .t{flex:1;min-width:0;display:flex;flex-direction:column;gap:2px}
.jx-row .t b{font:500 14px var(--sys);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.jx-row .t span{font-size:12px;color:#C7C7C7;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.jx-row .v{flex:none;font-size:14px;color:#C7C7C7;font-variant-numeric:tabular-nums}.jx-row .v.s{color:#F8F8F8;font-weight:600}
.jx-row .arr{flex:none;color:#C7C7C7;display:flex}.jx-row .arr svg{width:14px;height:14px}
.jx-row .pic{flex:none;width:44px;height:44px;border-radius:12px;background:#1C1C1E center/cover}
.jx-row .no{flex:none;width:28px;text-align:center;font:700 14px var(--sys);color:#C7C7C7;font-variant-numeric:tabular-nums}
.jx-row .dg{flex:none;min-height:44px;line-height:44px;padding:0 4px;color:#E5484D;cursor:pointer}
.jx-foot{position:sticky;bottom:0;z-index:3;margin-top:auto;display:flex;gap:10px;padding:10px 19px 24px;background:#000}
.jx-foot.stack{flex-direction:column;gap:4px}
.jx-btn{flex:1;min-height:44px;border:0;border-radius:12px;font:700 14px var(--sys);cursor:pointer;display:flex;align-items:center;justify-content:center;gap:6px}
.jx-btn.p{background:#F8F8F8;color:#0A0A0A}.jx-btn.s{background:#141416;color:#F8F8F8}.jx-btn.gh{background:rgba(28,28,30,.82);color:#F8F8F8}
.jx-foot.pill .jx-btn{border-radius:999px}
.jx-sec2{min-height:44px;display:flex;align-items:center;justify-content:center;font-size:14px;color:#F8F8F8;cursor:pointer}
.jx-err{margin-top:4px;font-size:12px;color:#E5484D;text-align:center}
.jx-link{color:#F8F8F8;cursor:pointer}
/* rank-board */
.jx-rb{display:flex;flex-direction:column;gap:16px;padding:0 3px 12px}
.jx-rb-bar{display:flex;align-items:center;gap:12px;min-height:44px}.jx-rb-bar .seg{flex:1}
.jx-rb-more{flex:none;display:flex;align-items:center;gap:3px;min-height:44px;padding:0 12px;border-radius:999px;font-size:12px;color:#C7C7C7;background:rgba(255,255,255,.07);cursor:pointer}
.jx-rb-more svg{width:12px;height:12px;transform:rotate(90deg)}
.jx-rb-hero{display:flex;flex-direction:column;align-items:center;padding-top:8px}
.jx-rb-wr{display:flex;align-items:center;justify-content:center;gap:4px;height:120px}
.jx-rb-wr img{width:48px;height:110px}.jx-rb-wr img.r{transform:scaleX(-1)}
.jx-rb-wr b{margin:0 8px;font:800 84px/84px var(--sysd);letter-spacing:-.04em;font-variant-numeric:tabular-nums}
.jx-rb-pct{margin-top:4px;font-size:14px;color:#C7C7C7}
.jx-rb-stats{align-self:stretch;display:grid;grid-template-columns:1fr 1fr;gap:12px;margin-top:16px}
.jx-rb-stat{display:flex;flex-direction:column;gap:4px;padding:12px 16px;border-radius:14px;background:rgba(28,28,30,.82);border:.5px solid rgba(255,255,255,.07)}
.jx-rb-stat span{font-size:11px;color:#C7C7C7}.jx-rb-stat b{font:700 18px var(--sys)}
.jx-rb-per{display:flex;justify-content:center}
.jx-rb-list{border-radius:14px;overflow:hidden;background:rgba(255,255,255,.07)}
.jx-rb-row{position:relative;display:flex;align-items:center;gap:12px;min-height:48px;padding:8px 15.5px;box-sizing:border-box}
.jx-rb-row+.jx-rb-row::before{content:'';position:absolute;top:0;left:15.5px;right:0;height:.5px;background:rgba(255,255,255,.07)}
.jx-rb-row.hd{justify-content:space-between;min-height:40px}.jx-rb-row.hd span{font-size:12px;color:#C7C7C7}
.jx-rb-row .n{flex:none;width:24px;text-align:center;font:700 14px var(--sys);color:#C7C7C7}.jx-rb-row .n.top{color:#22C55E}
.jx-rb-row .av{flex:none;width:32px;height:32px;border-radius:50%;display:grid;place-items:center;background:#1C1C1E;font:600 12px var(--sys)}
.jx-rb-row .nm{flex:1;min-width:0;font:500 14px var(--sys);overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.jx-rb-row.me .nm{color:#22C55E}
.jx-rb-row .sc{flex:none;font-size:14px;color:#C7C7C7;font-variant-numeric:tabular-nums}
/* memory timeline */
.jx-mw{display:block;margin:0 0 12px;font-size:12px;color:#C7C7C7}
.jx-tl-day{display:block;margin:8px 0;font:600 12px var(--sys);color:#C7C7C7}
.jx-tl-row{position:relative;display:flex;gap:12px;padding-bottom:16px}
.jx-tl-row::before{content:'';position:absolute;left:5.5px;top:15px;bottom:0;width:1px;background:rgba(255,255,255,.07)}
.jx-tl-it:last-child .jx-tl-row::before{display:none}
.jx-tl-dot{flex:none;width:12px;height:12px;margin-top:5px;border-radius:50%;background:#22C55E;box-shadow:0 0 0 3px rgba(34,197,94,.14)}
.jx-tl-b{flex:1;min-width:0;display:flex;flex-direction:column;gap:4px}
.jx-tl-h{display:flex;align-items:baseline;justify-content:space-between;gap:12px}
.jx-tl-h b{font:600 14px var(--sys)}.jx-tl-h span{font-size:12px;color:#C7C7C7}
.jx-tl-b p{margin:0;font-size:12px;line-height:1.6;color:#C7C7C7}
.jx-tl-b i{display:block;width:100%;height:160px;margin-top:4px;border-radius:12px;background:#1C1C1E center/cover}
/* landing */
.jx-l{align-items:center}
.jx-duo{display:flex;align-items:center;justify-content:center;margin-top:12px}
.jx-seat{position:relative;width:68px;height:68px;display:grid;place-items:center}
.jx-av{position:relative;z-index:1;width:56px;height:56px;border-radius:50%;overflow:hidden;display:grid;place-items:center;background:#1C1C1E;color:#F8F8F8;font:700 18px var(--sys);box-sizing:border-box}
.jx-av img{width:100%;height:100%;object-fit:cover}.jx-av svg{width:22px;height:22px}
.jx-av.you{background:transparent;border:1.5px dashed #C7C7C7;color:#C7C7C7}.jx-av.you svg{width:20px;height:20px}
.jx-seat.on .jx-av.you{border-style:solid;border-color:#F8F8F8;background:rgba(248,248,248,.12);color:#F8F8F8}
.jx-ring{position:absolute;inset:0;border-radius:50%;border:1px solid #F8F8F8;opacity:0;animation:jxring 2.4s ease-out infinite}
.jx-seat.you .jx-ring{animation-delay:1.2s}
@keyframes jxring{0%{opacity:.6;transform:scale(.82)}70%,100%{opacity:0;transform:scale(1.18)}}
.jx-lnk{position:relative;width:75px;height:4px;margin:0 2px;border-radius:2px;background:rgba(255,255,255,.08);overflow:hidden}
.jx-lnk i{position:absolute;top:0;left:0;width:4px;height:4px;border-radius:50%;background:#F8F8F8;opacity:0;animation:jxdot 1.8s linear infinite}
.jx-lnk i:nth-child(2){animation-delay:.6s}.jx-lnk i:nth-child(3){animation-delay:1.2s}
@keyframes jxdot{0%{opacity:0;transform:translateX(-6px)}10%{opacity:1}80%{opacity:1}100%{opacity:0;transform:translateX(75px)}}
.jx-name{margin-top:8px;font-size:12px;color:#C7C7C7}
.jx-play{align-self:stretch;margin:24px 19px 0}
.jx-play>b{display:block;margin-bottom:9.5px;font:700 16px var(--sys)}
.jx-tiles{display:flex;gap:9.5px}
.jx-tile{flex:1;min-width:0;min-height:88px;box-sizing:border-box;padding:12px;display:flex;flex-direction:column;gap:4px;border-radius:14px;background:rgba(255,255,255,.07);border:1.5px solid transparent;color:#C7C7C7;cursor:pointer;transition:border-color .18s,background-color .18s}
.jx-tile.on{border-color:#F8F8F8;background:rgba(248,248,248,.12);color:#F8F8F8}
.jx-tile.off{opacity:.55}
.jx-tile .tp{display:flex;align-items:center;justify-content:space-between;margin-bottom:6px}.jx-tile .tp svg{width:18px;height:18px}
.jx-tile .rd{width:16px;height:16px;box-sizing:border-box;border-radius:50%;border:1.5px solid rgba(255,255,255,.16);transition:border-width .18s,border-color .18s}
.jx-tile.on .rd{border-width:5px;border-color:#F8F8F8}
.jx-tile .nm{font:700 18px var(--sys);color:#F8F8F8}
.jx-tile .sb{font-size:12px;color:#C7C7C7;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.jx-rules{margin-top:9.5px;padding:4px 15.5px;border-radius:14px;background:rgba(255,255,255,.07)}
.jx-rule{display:flex;align-items:center;gap:9.5px;min-height:40px}
.jx-rule i{flex:none;width:7px;height:7px;border-radius:50%;background:rgba(255,255,255,.16)}.jx-rule i.on{background:#F8F8F8}
.jx-rule span{flex:1;font-size:14px;color:#C7C7C7}.jx-rule b{font:600 14px var(--sys)}
/* seats */
.jx-lbh{display:flex;align-items:center;gap:16px;margin:0 19px 16px}
.jx-lbh i{flex:none;width:56px;height:56px;border-radius:16px;background:#0A0A0B center/cover}
.jx-lbh b{flex:1;min-width:0;font:700 16px var(--sys)}
.jx-card{margin:24px 19px 0;padding:24px;border-radius:20px;background:#0A0A0B}
.jx-party-top{display:flex;align-items:baseline;gap:12px}
.jx-party-top b{font:700 14px var(--sys)}.jx-party-top span{font-size:14px;color:#C7C7C7;font-variant-numeric:tabular-nums}
.jx-party-top .inv{margin-left:auto;min-height:44px;line-height:44px;margin-top:-12px;margin-bottom:-12px;font-size:14px;color:#F8F8F8;cursor:pointer}
.jx-seats{display:flex;flex-wrap:wrap;gap:16px 12px;margin-top:16px}
.jx-st2{display:flex;flex-direction:column;align-items:center;gap:5px;width:56px}
.jx-st2 .c{position:relative;width:52px;height:52px;border-radius:50%;display:grid;place-items:center;box-sizing:border-box;background:#4D4D4D;color:#F8F8F8;font:700 14px var(--sys)}
.jx-st2 .c img{width:100%;height:100%;border-radius:50%;object-fit:cover}
.jx-st2.me .c{box-shadow:0 0 0 2px #F8F8F8}
.jx-st2.open .c,.jx-st2.invited .c{background:transparent;border:1.5px dashed rgba(255,255,255,.16);color:#C7C7C7}
.jx-st2.invited .c{border-color:#F8F8F8;color:#F8F8F8}
.jx-st2.open{cursor:pointer}.jx-st2 .plus{font:400 24px/1 var(--sys)}
.jx-st2 .bd{position:absolute;left:50%;bottom:-5px;transform:translateX(-50%);padding:0 6px;border-radius:999px;background:#F8F8F8;color:#0A0A0A;font-size:10px;line-height:16px;white-space:nowrap}
.jx-st2 .l{font-size:11px;color:#C7C7C7;white-space:nowrap}
.jx-lbt{display:flex;gap:12px;margin-top:16px}
.jx-lbt>div{flex:1;min-width:0;display:flex;align-items:center;gap:12px;padding:16px;border-radius:16px;background:#4D4D4D}
.jx-lbt svg{width:18px;height:18px;flex:none}.jx-lbt b{font:700 14px var(--sys)}.jx-lbt span{flex:1;text-align:right;font-size:11px;color:#C7C7C7}
.jx-inv{margin:16px 19px 0;display:flex;flex-direction:column;gap:12px}
/* share-card (invite) */
.jx-sc{position:absolute;inset:0;z-index:70;display:flex;flex-direction:column;background:var(--scbg,#7A2619);color:#F8F8F8;padding-top:54px;transition:background .3s}
.jx-sc-top{position:relative;height:44px;display:flex;align-items:center;padding:0 102px 0 8px}
.jx-sc-top button{width:44px;height:44px;border:0;background:none;color:#F8F8F8;display:grid;place-items:center;cursor:pointer}
.jx-sc-top b{position:absolute;left:0;right:0;text-align:center;font:700 16px var(--sys);pointer-events:none}
.jx-sc-stage{flex:1;min-height:0;display:flex;align-items:center;justify-content:center;padding:8px 0}
.jx-sc-card{position:relative;width:280px;height:448px;border-radius:20px;overflow:hidden;background:var(--scbg) center/cover;box-shadow:0 16px 40px rgba(0,0,0,.45),inset 0 0 0 1px rgba(255,255,255,.08)}
.jx-sc-card .sh{position:absolute;inset:0;background:rgba(0,0,0,.55)}
.jx-sc-in{position:absolute;inset:0;display:flex;flex-direction:column;padding:20px;box-sizing:border-box}
.jx-sc-in .eb{font:600 12px var(--sys);color:rgba(255,255,255,.7)}
.jx-sc-in .big{margin:8px 0 14px;font:italic 900 32px/1.05 var(--sysd)}
.jx-sc-in .ln{flex:1;display:flex;flex-direction:column}
.jx-sc-in .stp{position:relative;display:flex;align-items:center;gap:10px;min-height:34px;font:600 14px var(--sys)}
.jx-sc-in .stp+.stp::before{content:'';position:absolute;left:9.5px;top:-14px;height:14px;border-left:1.5px solid rgba(255,255,255,.4)}
.jx-sc-in .stp i{flex:none;width:20px;height:20px;border-radius:50%;background:#fff;color:#121317;font:800 11px/20px var(--sys);text-align:center;font-style:normal}
.jx-sc-in .who{display:flex;align-items:center;gap:8px;margin:4px 0 6px;font-size:12px;color:rgba(255,255,255,.85)}
.jx-sc-in .ft{margin-top:auto;display:flex;align-items:flex-end;justify-content:space-between}.jx-sc-in .ft b{font:800 16px var(--sys)}
.jx-sc-sw{display:flex;justify-content:center;gap:4px;padding:4px 0}
.jx-sc-sw button{width:36px;height:44px;border:0;background:none;display:grid;place-items:center;cursor:pointer}
.jx-sc-sw i{width:16px;height:16px;border-radius:50%;box-shadow:inset 0 0 0 1.5px rgba(255,255,255,.35);transition:transform .2s}
.jx-sc-sw button.on i{transform:scale(1.25);box-shadow:0 0 0 2px #fff}
.jx-sc-acts{padding:8px 24px 30px;display:flex;flex-direction:column;gap:16px}
.jx-sc-acts .pri{height:48px;border:0;border-radius:12px;background:#fff;color:#121317;font:700 14px var(--sys);cursor:pointer}
.jx-sc-ch{display:flex;justify-content:space-between}
.jx-sc-ch button{display:flex;flex-direction:column;align-items:center;gap:6px;border:0;background:none;color:#F8F8F8;font-size:11px;cursor:pointer}
.jx-sc-ch i{width:56px;height:56px;border-radius:50%;display:grid;place-items:center;background:rgba(255,255,255,.14)}.jx-sc-ch svg{width:24px;height:24px}
/* settle */
.jx-s{padding-bottom:0}
.jx-dots{display:flex;justify-content:center;gap:6px;margin-top:2px}.jx-dots i{width:30px;height:2px;border-radius:999px;background:rgba(255,255,255,.07)}.jx-dots i.on{background:#F8F8F8}
.jx-sb{flex:1;display:flex;flex-direction:column;gap:16px;padding:24px 24px 0}
.jx-sb.c{justify-content:center;align-items:center;text-align:center;padding-top:0}.jx-sb.top{justify-content:flex-start;padding-top:16px}
.jx-hero{position:relative;width:150px;height:150px;margin-bottom:12px;display:grid;place-items:center}
.jx-hero .gl{position:absolute;left:-45px;top:-45px;width:240px;height:240px;border-radius:50%;background:radial-gradient(circle,rgba(233,196,124,.28) 0%,rgba(233,196,124,0) 68%)}
.jx-hero .tr{position:relative;width:150px;height:150px}
.jx-hero .sa{position:absolute;right:-18px;top:-5px;width:40px;height:40px}.jx-hero .sb2{position:absolute;left:-15px;bottom:10px;width:28px;height:28px}
.jx-kick{font-size:12px;letter-spacing:.12em;color:#C7C7C7}
.jx-tt{font:800 29px/1.25 var(--sysd)}
.jx-rk{font-size:14px;color:#C7C7C7}.jx-rk b{color:#F8F8F8;font-weight:700}
.jx-two{display:flex;width:300px;margin-top:14px;gap:1px;border-radius:12px;overflow:hidden;background:rgba(255,255,255,.07);border:.5px solid rgba(255,255,255,.07)}
.jx-two>div{flex:1;min-width:0;display:flex;flex-direction:column;align-items:center;gap:4px;padding:18px 10px;background:#000}
.jx-two b{font:700 18px var(--sys);font-variant-numeric:tabular-nums}.jx-two span{font-size:12px;color:#C7C7C7}
.jx-tkm{margin-top:10px;display:flex;flex-direction:column;align-items:center;gap:5px;cursor:pointer}
.jx-tkm i{width:120px;height:150px;border-radius:16px;border:.5px solid rgba(229,194,122,.36);background:linear-gradient(180deg,#1C1C1E,#0A0A0B)}
.jx-tkm span{font-size:11px;color:#E9C47C}
.jx-offer{display:flex;align-items:center;gap:12px;width:300px;box-sizing:border-box;margin-top:16px;padding:14px 16px;border-radius:14px;background:rgba(255,255,255,.07);border:.5px solid rgba(255,255,255,.07);text-align:left;cursor:pointer}
.jx-offer svg{width:20px;height:20px;flex:none}.jx-offer .n{flex:1;min-width:0;font:600 14px var(--sys);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.jx-offer .p{flex:none;font:700 14px var(--sys);color:#E9C47C}.jx-offer .c svg{width:14px;height:14px}
.jx-links{display:flex;justify-content:center;gap:24px}
.jx-sl{min-height:44px;display:flex;align-items:center;justify-content:center;font-size:14px;color:#C7C7C7;cursor:pointer}
.jx-sf{position:sticky;bottom:0;z-index:5;margin-top:auto;display:flex;flex-direction:column;gap:4px;padding:10px 24px 24px;background:#000}.jx-sf.row{flex-direction:row;gap:10px}
.jx-panel{position:absolute;left:0;right:0;bottom:0;top:14px;z-index:4;border-radius:20px 20px 0 0;overflow:auto;background:rgba(44,44,46,.98);box-shadow:0 -8px 24px rgba(0,0,0,.45);padding:16px 16px 140px;box-sizing:border-box;animation:jxup .45s cubic-bezier(.2,.8,.2,1)}
@keyframes jxup{from{transform:translateY(100%)}to{transform:none}}
.jx-panel>b{display:block;margin-bottom:16px;font:700 16px var(--sys)}
.jx-stars{display:flex;gap:12px;color:#C7C7C7;margin-top:8px;justify-content:center}
.jx-star{width:48px;height:48px;display:grid;place-items:center;cursor:pointer;transition:transform .2s}.jx-star svg{width:32px;height:32px}
.jx-star.on{color:#E9C47C;transform:scale(1.08)}.jx-star.on svg *{fill:currentColor}
.jx-dims{align-self:stretch;display:flex;flex-direction:column;gap:8px;padding:10px 12px;border-radius:14px;background:rgba(255,255,255,.07)}
.jx-dim{display:flex;align-items:center;justify-content:space-between;gap:8px}.jx-dim>span{font-size:12px;color:#C7C7C7}
.jx-dim .ds{display:flex;gap:18px}
.jx-dim .ds i{width:26px;height:26px;border-radius:50%;display:grid;place-items:center;font:700 11px var(--sys);font-style:normal;background:#000;color:#C7C7C7;border:.5px solid rgba(255,255,255,.07);cursor:pointer}
.jx-dim .ds i.on{background:#E9C47C;color:#0E0C0B;border-color:#E9C47C}
.jx-tags{display:flex;flex-wrap:wrap;justify-content:center;gap:8px}
.jx-tag{display:inline-flex;align-items:center;min-height:32px;padding:0 13px;border-radius:999px;font-size:12px;background:rgba(255,255,255,.07);border:.5px solid rgba(255,255,255,.07);color:#F8F8F8;cursor:pointer}
.jx-tag.on{background:#F8F8F8;color:#000;border-color:#F8F8F8}
.jx-spo{align-self:stretch;display:flex;align-items:center;gap:8px;padding:7px 10px;border-radius:12px;background:rgba(255,255,255,.07);text-align:left;cursor:pointer}
.jx-spo i{flex:none;width:17px;height:17px;border-radius:4px;border:1px solid rgba(255,255,255,.07);display:grid;place-items:center;font:800 11px var(--sys);font-style:normal;color:#0E0C0B}
.jx-spo.on i{background:#E9C47C;border-color:#E9C47C}.jx-spo span{font-size:11px;color:#C7C7C7}
.jx-fld{align-self:stretch;position:relative;padding:12px 16px 24px;border-radius:14px;background:rgba(255,255,255,.07);text-align:left}
.jx-fld textarea{width:100%;min-height:70px;border:0;background:none;color:#F8F8F8;font:14px var(--sys);resize:none;outline:none}
.jx-fld textarea::placeholder{color:#C7C7C7}
.jx-fld span{position:absolute;right:16px;bottom:8px;font-size:11px;color:#C7C7C7}
.jx-pop{position:absolute;inset:0;z-index:60;display:grid;place-items:center;background:rgba(0,0,0,.6)}
.jx-pop>div{width:280px;box-sizing:border-box;padding:24px 20px 20px;border-radius:20px;display:flex;flex-direction:column;align-items:center;gap:6px;background:rgba(44,44,46,.98);box-shadow:0 24px 48px rgba(0,0,0,.45)}
.jx-pop img{width:90px;height:90px}.jx-pop b{margin-top:6px;font:800 18px var(--sys)}.jx-pop .jx-btn{align-self:stretch;margin-top:10px}
.jx-scard{position:relative;width:250px;height:312px;border-radius:20px;overflow:hidden;background:linear-gradient(180deg,#1C1C1E,#0A0A0B);box-shadow:0 24px 60px rgba(0,0,0,.6);display:flex;align-items:center;justify-content:center}
.jx-scard.story{width:225px;height:400px}
.jx-save{display:inline-flex;align-items:center;justify-content:center;min-height:38px;padding:0 18px;margin-top:4px;border-radius:999px;background:rgba(255,255,255,.07);border:.5px solid rgba(233,196,124,.42);color:#E9C47C;font:600 14px var(--sys);letter-spacing:.04em;cursor:pointer}
.jx-next{display:flex;align-items:center;gap:8px;padding:8px 14px;border-radius:999px;background:rgba(255,255,255,.07);border:.5px solid rgba(255,255,255,.07);cursor:pointer}
.jx-next span{font:700 11px var(--sys);color:#E9C47C}.jx-next b{font:400 12px var(--sys)}
/* xmas · cities */
.jx-xm{--bg:#1A2550;--ink:#F4F6FC;--mute:#AEB8D6;--acc:#F2E6CF;--ctl:#22305C;--navy:#1A2550;--night:#101633;--cream:#F7F1E3;--cream2:#F7F3EA;--red:#B8333A;--ivory:#EFE7D6;--knit:#1F2B5E;--knit2:#18234D;--gold:#F2CC6B;--mint:#9BE8CF;--paid:#F2A0A4;color:#F4F6FC;font-family:var(--sys)}
.jx-xhd{position:sticky;top:0;z-index:20;height:98px;padding:54px 12px 0;box-sizing:border-box;display:flex;align-items:center;gap:6px}
.jx-xhd .glass-btn{flex:none}.jx-xhd b{font:700 15px var(--sys);color:#F4F6FC}
.jx-xcs{position:relative;min-height:100%;overflow:hidden}
.jx-xcs .film{position:absolute;inset:0;z-index:0;overflow:hidden;pointer-events:none}
.jx-xcs .film i{position:absolute;inset:-29px;background:center/cover;filter:blur(3px) saturate(.75)}
.jx-xcs .film u{position:absolute;inset:0;background:linear-gradient(180deg,rgba(10,14,34,.6),rgba(10,14,34,.86) 38%,rgba(10,14,34,.95))}
.jx-xcs .body{position:relative;z-index:1;padding:0 15.5px 40px}
.jx-xlead{display:flex;flex-direction:column;gap:6px;margin:6px 4px 15.5px}
.jx-xlead b{font:700 21px/1.2 var(--sysd)}.jx-xlead span{font:500 12.5px/1.6 var(--sys);color:var(--mute)}
.jx-xgrid{display:grid;grid-template-columns:1fr 1fr;gap:9.5px}
.jx-xc{position:relative;height:144px;border-radius:19px;overflow:hidden;background:var(--ctl) center/cover;color:#fff;cursor:pointer;animation:jxcin .7s cubic-bezier(.22,1.18,.36,1) both}
@keyframes jxcin{from{opacity:0;transform:translateY(17px) scale(.97)}to{opacity:1;transform:none}}
.jx-xc .sh{position:absolute;inset:0;background:linear-gradient(rgba(10,14,36,0) 35%,rgba(10,14,36,.82))}
.jx-xc .nm{position:absolute;left:13.5px;bottom:29px;font:700 19px/1 var(--sys);letter-spacing:.04em}
.jx-xc .xmt{position:absolute;left:13.5px;bottom:11.5px;font:600 10.5px/1 var(--sys);color:rgba(255,255,255,.82)}
.jx-xc .got{position:absolute;right:9.5px;top:9.5px;padding:4px 7.5px;border-radius:9.5px;background:rgba(242,230,207,.92);color:var(--navy);font:700 10.5px/1 var(--sys)}
.jx-knit{background:repeating-linear-gradient(90deg,var(--red) 0 8.5px,var(--ivory) 8.5px 11.5px) 0 15.5px/100% 9.5px no-repeat,linear-gradient(var(--knit),var(--knit2))}
.jx-xcr{display:block;margin:17.5px 6px 0;font:500 10.5px/1.7 var(--sys);color:var(--mute)}
@media (prefers-reduced-motion:reduce){.jx-xc{animation:none}.jx-ring,.jx-lnk i{animation:none;opacity:0}.jx-panel{animation:none}}
/* xmas · city */
.jx-xcity{position:absolute;inset:0;overflow:hidden;background:var(--bg)}
.jx-xmap{position:absolute;inset:0;background:#141C38}
.jx-xmap svg{position:absolute;inset:0;width:100%;height:100%}
.jx-xnomap{position:absolute;left:0;right:0;top:40%;z-index:4;text-align:center;font:500 12.5px var(--sys);color:var(--mute)}
.jx-xtop{position:absolute;left:0;right:0;top:0;height:98px;z-index:5;pointer-events:none;background:linear-gradient(rgba(10,14,36,.75),rgba(10,14,36,0))}
.jx-xcity .jx-xhd{position:absolute;left:0;right:0;top:0}
.jx-xsheet{position:absolute;left:9.5px;right:9.5px;bottom:24px;z-index:6;padding:15.5px 13.5px 13.5px;border-radius:25px;background:rgba(18,26,58,.62);-webkit-backdrop-filter:blur(21px) saturate(1.5);backdrop-filter:blur(21px) saturate(1.5);box-shadow:0 19px 48px rgba(0,0,0,.45);color:var(--ink)}
.jx-xpane{display:flex;flex-direction:column;animation:jxpane .34s cubic-bezier(.2,.9,.3,1) both}
@keyframes jxpane{from{opacity:0;transform:translateY(8px)}to{opacity:1;transform:none}}
.jx-xhead{display:flex;flex-direction:column;gap:3px;margin:0 4px 11.5px}
.jx-xhead b{font:600 13.5px/1.45 var(--sys)}.jx-xhead span{font:500 10.5px/1.4 var(--sys);color:rgba(244,246,252,.66)}
.jx-xrs{display:flex;flex-direction:column;gap:7.5px}
.jx-xr{position:relative;display:flex;gap:11.5px;align-items:center;padding:9.5px 11.5px;border-radius:15.5px;overflow:hidden;background:rgba(255,255,255,.07);box-shadow:inset 3px 0 0 var(--rc);cursor:pointer}
.jx-xr .i{flex:none;width:27px;height:27px;line-height:27px;border-radius:50%;text-align:center;background:var(--rc);color:var(--night);font:800 13.5px/27px var(--sys)}
.jx-xr .d{flex:1;min-width:0;display:flex;flex-direction:column;gap:3px}
.jx-xr .d b{font:700 14.5px/1.3 var(--sys)}.jx-xr .d span{font:500 11.5px/1.4 var(--sys);opacity:.62}.jx-xr .d em{margin-top:2px;font:500 11.5px/1.4 var(--sys);font-style:normal;opacity:.78;color:var(--mint)}
.jx-xacts{display:flex;gap:9.5px;margin-top:11.5px}
.jx-xbook{flex:none;width:73px;min-height:44px;display:flex;flex-direction:column;align-items:center;justify-content:center;border-radius:22px;background:rgba(255,255,255,.1);cursor:pointer}
.jx-xbook b{font:800 13.5px/1 var(--sys)}.jx-xbook span{margin-top:2px;font:600 9.5px/1 var(--sys);opacity:.7}
.jx-xhint{flex:1;align-self:center;text-align:center;font:500 12px/1.4 var(--sys);color:var(--mute)}
.jx-xgo{flex:1;height:46px;line-height:46px;text-align:center;border-radius:23px;background:var(--acc);color:var(--navy);font:700 15.5px/46px var(--sys);cursor:pointer}
.jx-xres{display:flex;align-items:center;gap:7.5px;margin-bottom:9.5px;padding:9.5px 11.5px;border-radius:15.5px;background:rgba(242,204,107,.12)}
.jx-xres .m{flex:1;min-width:0;display:flex;flex-direction:column}
.jx-xres .m span{font:600 11.5px/1.3 var(--sys);color:var(--gold)}.jx-xres .m b{font:700 14.5px/1.35 var(--sys);color:var(--cream2)}
.jx-xback{flex:none;min-width:92px;height:50px;line-height:50px;text-align:center;border-radius:25px;background:rgba(255,255,255,.12);color:var(--ink);font:700 14.5px/50px var(--sys);cursor:pointer}
.jx-xback.sm{min-width:0;height:44px;line-height:44px;padding:0 11.5px;font-size:12.5px}
.jx-xgo.sm{flex:none;height:44px;line-height:44px;padding:0 17.5px}
.jx-xdet{max-height:min(46vh,384px)}
.jx-xdh{display:flex;gap:11.5px;align-items:flex-start;margin-bottom:9.5px}
.jx-xdh .i{flex:none;width:29px;height:29px;border-radius:50%;text-align:center;background:var(--rc);color:var(--night);font:800 14.5px/29px var(--sys)}
.jx-xdh .d{flex:1;min-width:0;display:flex;flex-direction:column}.jx-xdh b{font:700 16.5px/1.35 var(--sys)}.jx-xdh span{margin-top:3px;font:500 12px/1.5 var(--sys);color:var(--mute)}
.jx-xfrom{margin:-4px 0 7.5px 40.5px;font:500 12px/1.45 var(--sys);color:var(--mute)}
.jx-xfacts{display:flex;flex-direction:column;gap:4px;margin:0 0 9.5px 40.5px}
.jx-xfacts span{font:500 12.5px/1.5 var(--sys);color:rgba(247,243,234,.78)}.jx-xfacts span.paid{color:var(--paid)}
.jx-xstops{flex:1;min-height:0;overflow-y:auto;margin-bottom:11.5px;scrollbar-width:none;-webkit-mask-image:linear-gradient(#000 calc(100% - 27px),transparent);mask-image:linear-gradient(#000 calc(100% - 27px),transparent)}
.jx-xstop{position:relative;display:flex;flex-direction:column;padding:6px 0 6px 29px}.jx-xstop:last-child{padding-bottom:25px}
.jx-xstop .n{position:absolute;left:4px;top:7.5px;width:17.5px;height:17.5px;line-height:17.5px;border-radius:50%;text-align:center;background:rgba(255,255,255,.1);box-shadow:inset 0 0 0 1.5px var(--rc);font:700 10px/17.5px var(--sys)}
.jx-xstop .ln{position:absolute;left:12px;top:27px;bottom:-6px;width:1.5px;background:var(--rc);opacity:.45}
.jx-xstop b{font:600 13.5px/1.4 var(--sys)}.jx-xstop span{font:500 11.5px/1.4 var(--sys);color:var(--mute)}
.jx-xbk{position:absolute;inset:0;z-index:50;display:flex;align-items:center;justify-content:center;padding:23px;background:rgba(0,0,0,.22)}
.jx-xbk[hidden]{display:none}
.jx-xbkp{position:relative;width:318px;padding:25px 23px 19px;border-radius:32.5px;background:rgba(12,13,20,.3);-webkit-backdrop-filter:blur(11.5px) saturate(1.7) brightness(.86);backdrop-filter:blur(11.5px) saturate(1.7) brightness(.86);box-shadow:0 23px 57px rgba(0,0,0,.4);color:#fff;text-align:center;animation:jxpane .34s cubic-bezier(.2,.9,.3,1.2) both}
.jx-xbkp .x{position:absolute;right:6px;top:6px;width:44px;height:44px;border:0;background:none;color:#fff;display:grid;place-items:center;cursor:pointer}
.jx-xbkp .k{display:block;font:700 11.5px/1 var(--sys);letter-spacing:.2em;color:rgba(235,236,245,.8)}
.jx-xbkp .t{display:block;margin:9.5px 0;font:600 21px/1.35 var(--sys)}
.jx-xbkg{height:404px;overflow-y:auto;margin:11.5px 0 4px;display:grid;grid-template-columns:repeat(3,1fr);gap:7.5px;align-content:start;scrollbar-width:none}
.jx-xbkc{display:flex;flex-direction:column;gap:4px;padding-bottom:6px;border-radius:13.5px;overflow:hidden;background:rgba(255,255,255,.06);cursor:pointer}
.jx-xbkc i{display:block;width:100%;height:85px;background:var(--ctl) center/cover;filter:grayscale(1) brightness(.55)}
.jx-xbkc.got i{filter:none}
.jx-xbkc b{padding:0 4px;font:600 10.5px/1.3 var(--sys)}.jx-xbkc span{font:500 9.5px/1 var(--sys);opacity:.6}.jx-xbkc.got span{color:#FFD27A;opacity:1}
.jx-xbkgo{margin-top:15.5px;height:48px;line-height:48px;border-radius:999px;background:#fff;color:var(--night);font:700 13.5px/48px var(--sys);letter-spacing:.06em;cursor:pointer}
.jx-xflip{position:absolute;inset:0;z-index:95;overflow:hidden;background:#0B1026;cursor:pointer;perspective:865px;perspective-origin:50% 100%}
.jx-xflip .p{position:absolute;inset:0;transform-origin:50% 100%;animation:jxflip .9s cubic-bezier(.2,.9,.3,1) both}
@keyframes jxflip{from{transform:rotateX(-88deg);opacity:.2}to{transform:none;opacity:1}}
.jx-xflip .kn{position:absolute;inset:0}
.jx-xflip .t{position:absolute;left:34.5px;right:34.5px;top:38%;z-index:2;display:flex;flex-direction:column;align-items:center;padding:21px 17.5px 19px;border-radius:23px;text-align:center;color:var(--cream2);background:rgba(10,14,36,.82);box-shadow:0 17.5px 38.5px rgba(0,0,0,.35);animation:jxpane .7s .5s both}
.jx-xflip .t b{font:700 34.5px/1.2 var(--sysd);letter-spacing:.08em;text-shadow:0 3px 17.5px rgba(0,0,0,.55)}
.jx-xflip .t span{margin-top:9.5px;font:500 14.5px/1.5 var(--sys);color:rgba(247,243,234,.85)}
.jx-xflip .go{position:absolute;left:27px;right:27px;bottom:54px;z-index:2;height:50px;line-height:50px;text-align:center;border-radius:25px;background:var(--cream);color:#121833;font:700 15.5px/50px var(--sys);animation:jxfade .5s .9s both}
@keyframes jxfade{from{opacity:0}to{opacity:1}}
@media (prefers-reduced-motion:reduce){.jx-xpane,.jx-xbkp,.jx-xflip .p,.jx-xflip .t,.jx-xflip .go{animation:none}}
`;
  if (!document.getElementById('jx-css')) { const st = document.createElement('style'); st.id = 'jx-css'; st.textContent = CSS; document.head.appendChild(st); }

  /* ---------------- shared pieces ---------------- */
  const pt = (t, center) => `<div class="jx-pt${center ? ' c' : ''}">${esc(t)}</div>`;
  // cy-empty (kind → glyph): missing-param / data / not-found → info, no-permission → lock, not-started → clock, success → check
  const GLYPH = { 'missing-param': 'info', data: 'info', 'not-found': 'info', 'no-permission': 'lock', 'not-started': 'clock', success: 'check', error: 'warn' };
  const empty = (kind, title, cta, on, sm) => {
    if (kind === 'loading') return `<div class="jx-em${sm ? ' sm' : ''}" role="status"><span class="spin"></span><b>${esc(title || '加载中')}</b></div>`;
    const art = kind === 'empty' ? `<div class="art" aria-hidden="true"><img class="bg" src="${A('jn-empty-bg.svg')}" alt=""><img class="fg" src="${A('jn-empty-figure.svg')}" alt=""></div>` : `<div class="g" aria-hidden="true">${I(GLYPH[kind] || 'info', 32)}</div>`;
    return `<div class="jx-em${sm ? ' sm' : ''}" role="status">${art}<b>${esc(title)}</b>${cta ? `<button class="jx-cta"${at(on || { back: '' })}>${esc(cta)}</button>` : ''}</div>`;
  };
  const row = (b, v, o) => { o = o || {}; return `<div class="jx-row"${o.on ? at(o.on) : ''}${o.on ? ' role="button"' : ''}>${o.pic ? `<i class="pic" style="background-image:url(${o.pic})"></i>` : ''}${o.no != null ? `<span class="no">${o.no}</span>` : ''}<div class="t"><b>${esc(b)}</b>${o.s ? `<span>${esc(o.s)}</span>` : ''}</div>${v != null && v !== '' ? `<span class="v${o.strong ? ' s' : ''}">${esc(v)}</span>` : ''}${o.after || ''}${o.arr ? `<span class="arr">${I('chev', 14)}</span>` : ''}</div>`; };
  const btn = (label, kind, on, extra) => `<button class="jx-btn ${kind}"${on ? at(on) : ''}${extra || ''}>${esc(label)}</button>`;
  const AV = ['assets/roam-journey/memoji-1.png', 'assets/roam-journey/memoji-2.png', 'assets/roam-journey/memoji-3.png'];

  /* ---------------- rank-board component (subpackageJourney/components/rank-board) ---------------- */
  const QUEST = [['阿柚', '6'], ['小北', '6'], ['探索者', '5', 1], ['Momo', '5'], ['老周', '4'], ['Kiki', '3']];
  const TEAM = [['阿柚', '9'], ['探索者', '8', 1], ['小北', '6'], ['大熊', '4']];
  const rbList = (basis, rows) => `<div class="jx-rb-list"><div class="jx-rb-row hd"><span class="rb">${esc(basis)}</span></div>${rows.map((r, i) => `<div class="jx-rb-row${r[2] ? ' me' : ''}"><span class="n${i < 3 ? ' top' : ''}">${i + 1}</span><span class="av">${esc(r[0].slice(0, 1))}</span><span class="nm">${esc(r[0])}</span><span class="sc">${esc(r[1])}</span></div>`).join('')}</div>`;
  const rbHero = (n, pct, stats) => `<div class="jx-rb-hero"><div class="jx-rb-wr" aria-label="第 ${n} 名"><img src="${A('jn-laurel.svg')}" alt=""><b>${n}</b><img class="r" src="${A('jn-laurel.svg')}" alt=""></div>${pct ? `<span class="jx-rb-pct">${esc(pct)}</span>` : ''}${stats ? `<div class="jx-rb-stats">${stats.map((s) => `<div class="jx-rb-stat"><span>${esc(s[0])}</span><b>${esc(s[1])}</b></div>`).join('')}</div>` : ''}</div>`;
  const MORE = { title: '更多榜单', items: [{ t: '城市榜', toast: '城市榜' }, { t: '国家榜', toast: '国家榜' }, { t: '世界榜', toast: '世界榜' }, { t: '俱乐部榜', toast: '俱乐部榜' }] };
  // preset settle: only 全体 / 队内, no 更多
  const rankBoard = (settle, uid) => {
    const p = 'rb' + (uid || '');
    const quest = `<div class="jx-rb-per">${ui.seg(['累计', '本周'], 0)}</div>${rbHero(3, '前 50%')}${rbList('完成节点数', QUEST)}`;
    const team = `${rbHero(2, '', null)}${rbList('完成任务数', TEAM)}`;
    const tabs = settle ? ['全体', '队内'] : ['队内', '全体'];
    const panes = settle ? [quest, team] : [team, quest];
    return `<div class="jx-rb"><div class="jx-rb-bar">${ui.seg(tabs, 0, p, 'segmented')}${settle ? '' : `<span class="jx-rb-more" role="button"${at({ asheet: MORE })}>更多${I('chev', 12)}</span>`}</div>${panes.map((h, i) => ui.pane(p, i, `<div class="jx-rb" style="padding:0">${h}</div>`, 0)).join('')}</div>`;
  };

  /* ======================= journey-report (本局战报) ======================= */
  const NODES = [['老码头', '', '160', ('assets/gameplay/xm-sh-peninsula.jpg')], ['外滩源', '', '150', ('assets/gameplay/xm-sh-rockbund.jpg')], ['圆明园路', '看过答案', '不计分'], ['宝格丽酒店', '', '140', ('assets/gameplay/xm-sh-bulgari.jpg')], ['河南路桥', '已跳过', '不计分'], ['北外滩', '', '130']];
  const REPORT_ST = {
    'missing-param': ['route', '链接已失效', '返回', { back: '' }],
    'signed-out': ['person', '登录后查看战报', '登录', { push: 'login' }],
    gone: ['route', '这一局不存在或无权查看'],
    'no-permission': ['lock', '暂时不能查看'],
    error: ['warn', '战报暂未加载', '重新加载', { busy: '', 'busy-then': { state: 'normal' } }],
  };
  P.page({
    id: 'journey-report', title: '本局战报', area: AREA, route: '/subpackageJourney/pages/report/index',
    states: ['normal', 'in-progress', 'legacy', 'loading', 'missing-param', 'signed-out', 'gone', 'no-permission', 'error', 'memory-loading', 'memory-empty', 'memory-fail'],
    refs: { 'missing-param': 'F309-journey-report-missing-param' },
    nav: { title: '' }, large: false,
    render: ({ state }) => {
      const head = pt(state === 'legacy' ? '主题记录' : '本局战报', true);
      if (state === 'loading') return `<div class="jx">${head}<div class="jx-st">${empty('loading').replace('jx-em', 'jx-em" style="padding:0')}</div></div>`;
      const s = REPORT_ST[state];
      if (s) return `<div class="jx">${head}<div class="jx-st" role="status" aria-label="${esc(s[1])}"><span class="ic" aria-hidden="true">${I(s[0], 28)}</span><b>${esc(s[1])}</b>${s[2] ? `<button class="jx-cta"${at(s[3])}>${esc(s[2])}</button>` : ''}</div></div>`;
      const prog = state === 'in-progress', legacy = state === 'legacy';
      const nodes = prog ? NODES.slice(0, 3) : NODES;
      return `<div class="jx">${head}
        <div class="jx-head"><span class="jx-eb">2026.12.11 · 外滩夜行计划</span><span class="jx-pill${prog ? '' : ' win'}">${prog ? '进行中' : '已通关'}</span></div>
        <div class="jx-grid"><div class="jx-stat"><span class="v">${prog ? '3/6' : '5/6'}</span><span class="l">完成节点</span></div><div class="jx-stat"><span class="v${prog ? ' m' : ''}">${prog ? '—' : '42:18'}</span><span class="l">用时</span></div><div class="jx-stat"><span class="v">${prog ? '450' : '580'}</span><span class="l">解谜分</span></div></div>
        <div class="jx-sec"><div class="jx-grp">
          ${row('名次', prog ? '暂无名次' : '第 3 名', { s: prog ? '' : '完成节点数 5', strong: !prog, arr: 1, on: { sheet: 'rank' } })}
          ${row('提示扣减', '-40')}
          ${prog ? '' : row('主题背包', '3 件')}
          ${legacy ? '' : row('本局回忆', '', { arr: 1, on: { sheet: 'memory' } })}
          ${legacy ? '' : row('同行席位', '', { arr: 1, on: { push: 'journey-seats' } })}
        </div></div>
        <div class="jx-sec"><h3>节点</h3><div class="jx-grp">${nodes.map((n) => row(n[0], n[2], { s: n[1], pic: n[3] })).join('')}</div></div>
        <div style="height:24px"></div>
        ${prog ? `<div class="jx-foot">${btn('刷新结果', 's', { busy: '', 'busy-then': { toast: '已是最新结果' } })}</div>` : `<div class="jx-foot pill">${btn('结算', 's', { push: 'journey-settle' })}${btn('分享', 'p', { toast: '已打开微信分享' })}</div>`}
      </div>`;
    },
    sheets: {
      rank: () => ({ html: `<h4>榜单</h4><div class="pad">${rankBoard(false, 'r')}</div>` }),
      memory: (ctx) => {
        const h = '<h4>本局回忆</h4>';
        if (ctx.state === 'memory-loading') return `${h}<div class="pad">${ui.skeleton('list')}</div>`;
        if (ctx.state === 'memory-fail') return `${h}<div class="pad">${empty('data', '回忆暂未加载', '重试', { busy: '', 'busy-then': { toast: '回忆暂未加载' } }, true)}</div>`;
        if (ctx.state === 'memory-empty') return `${h}<div class="pad">${empty('empty', '这一局还没有回忆', '', null, true)}</div>`;
        const M = [['2026.12.11', '老码头', '19:32', '第一条线索藏在码头的旧铁环上。', ('assets/gameplay/xm-sh-peninsula.jpg')], ['', '外滩源', '19:58', '', ('assets/gameplay/xm-sh-rockbund.jpg')], ['', '宝格丽酒店', '20:41', '最后一站，四个人一起拍了合影。', '']];
        return `${h}<div class="pad"><span class="jx-mw">3 人同行</span><div>${M.map((m) => `<div class="jx-tl-it">${m[0] ? `<span class="jx-tl-day">${m[0]}</span>` : ''}<div class="jx-tl-row"><span class="jx-tl-dot" aria-hidden="true"></span><div class="jx-tl-b"><div class="jx-tl-h"><b>${esc(m[1])}</b><span>${m[2]}</span></div>${m[3] ? `<p>${esc(m[3])}</p>` : ''}${m[4] ? `<i style="background-image:url(${m[4]})"></i>` : ''}</div></div></div>`).join('')}</div></div>`;
      },
    },
    bind: (root, ctx) => { if (/^memory-/.test(ctx.state)) setTimeout(() => { if (root.isConnected) P.openSheet('memory'); }, 80); },
  });

  /* ======================= journey-landing (推荐 / 赠送 / 同行落地) ======================= */
  const TILES = [
    { key: 'SHARED_TEAM', name: '一起玩', sub: '全队一个分数', icon: 'people', rules: [['提示', '全队共享', 1], ['进度', '全队共享', 1], ['计分', '全队共享', 1], ['队伍', '2/4', 1]] },
    { key: 'INDEPENDENT', name: '各自比', sub: '结束后排名', icon: 'flag', rules: [['提示', '各自', 0], ['进度', '各自', 0], ['计分', '各自', 0]] },
  ];
  const tilesHtml = () => `<div class="jx-play"><b>怎么玩</b><div class="jx-tiles" role="radiogroup">${TILES.map((t, i) => `<div class="jx-tile${i === 0 ? ' on' : ''}" data-jx="mode" data-i="${i}" role="radio" aria-checked="${i === 0}" aria-label="${t.name}"><div class="tp">${I(t.icon, 18)}<span class="rd"></span></div><span class="nm">${t.name}</span><span class="sb">${t.sub}</span></div>`).join('')}</div>${TILES.map((t, i) => `<div class="jx-rules" data-rules="${i}"${i ? ' hidden' : ''}>${t.rules.map((r) => `<div class="jx-rule"><i class="${r[2] ? 'on' : ''}"></i><span>${r[0]}</span><b>${r[1]}</b></div>`).join('')}</div>`).join('')}</div>`;
  JX.act('mode', (t) => { const w = t.closest('.jx-play'); if (!w || t.classList.contains('on')) return; w.querySelectorAll('.jx-tile').forEach((x) => { x.classList.toggle('on', x === t); x.setAttribute('aria-checked', String(x === t)); }); w.querySelectorAll('[data-rules]').forEach((x) => { x.hidden = x.dataset.rules !== t.dataset.i; }); });
  const LANDING_ST = {
    loading: ['loading', '加载中'],
    'missing-param': ['missing-param', '链接已失效', '返回', { back: '' }],
    expired: ['missing-param', '邀请链接已过期'],
    revoked: ['missing-param', '邀请已撤销'],
    'gift-claimed-by-other': ['success', '礼物已被领取'],
    error: ['data', '链接暂未读取', '重试', { busy: '', 'busy-then': { state: 'normal' } }],
  };
  P.page({
    id: 'journey-landing', title: '同行邀请', area: AREA, route: '/subpackageJourney/pages/landing/index',
    states: ['normal', 'gift', 'gift-claimed', 'seat', 'seat-claimed', 'claim-failed', 'loading', 'missing-param', 'expired', 'revoked', 'gift-claimed-by-other', 'error'],
    refs: { 'missing-param': 'F310-journey-landing-missing-param' },
    nav: { title: '' }, large: false,
    render: ({ state }) => {
      const s = LANDING_ST[state];
      if (s) return `<div class="jx jx-l"><div style="height:32px"></div>${empty(s[0], s[1], s[2], s[3])}</div>`;
      const ref = state === 'normal', gift = /^gift/.test(state), seatClaimed = state === 'seat-claimed';
      const headline = ref ? '朋友邀请你一起玩' : state === 'gift' ? '朋友送你一局' : state === 'gift-claimed' ? '礼物已领取' : seatClaimed ? '已领取同行席位' : '朋友邀请你同行';
      const host = ref ? `<img src="${AV[0]}" alt="">` : I('people', 22);
      const facts = ref ? [['邀请', '2026.12.20 18:00 前有效']] : gift ? [['领取', '2026.12.24 23:59 前领取']] : seatClaimed ? [['席位', '第 2 席']] : [];
      const primary = ref ? '去看看' : state === 'gift' ? '领取' : state === 'gift-claimed' ? '去看看' : seatClaimed ? '进入本局' : state === 'claim-failed' ? '查询领取结果' : '领取席位';
      const primaryOn = state === 'gift' ? { busy: '', 'busy-then': { state: 'gift-claimed' } } : /^seat$/.test(state) ? { busy: '', 'busy-then': { state: 'seat-claimed' } } : state === 'claim-failed' ? { busy: '', 'busy-then': { state: 'seat-claimed' } } : seatClaimed ? { push: 'play-session' } : { push: 'topic-detail' };
      return `<div class="jx jx-l">${pt(headline, true)}
        <div class="jx-duo" aria-hidden="true"><div class="jx-seat"><span class="jx-ring"></span><span class="jx-av">${host}</span></div><div class="jx-lnk"><i></i><i></i><i></i></div><div class="jx-seat you${seatClaimed ? ' on' : ''}"><span class="jx-ring"></span><span class="jx-av you">${seatClaimed ? '2' : I('plus', 20)}</span></div></div>
        ${ref ? '<span class="jx-name">阿柚</span>' : ''}
        ${ref || gift ? `<span class="jx-pill">外滩夜行计划</span>` : ''}
        ${ref || /^seat/.test(state) || state === 'claim-failed' ? tilesHtml() : ''}
        ${facts.length ? `<div class="jx-sec" style="align-self:stretch"><div class="jx-grp">${facts.map((f) => `<div class="jx-row"><div class="t"><span>${f[0]}</span></div><span class="v s">${f[1]}</span></div>`).join('')}</div></div>` : ''}
        <div style="height:24px"></div>
        <div class="jx-foot stack pill" style="align-self:stretch">${btn(primary, 'p', primaryOn)}${state === 'claim-failed' ? '<div class="jx-err">结果还没确认，请稍后查询</div>' : ''}<div class="jx-sec2" role="button" data-tab="home">先逛逛</div></div>
      </div>`;
    },
  });

  /* ======================= journey-seats (开局大厅) ======================= */
  const SEATS = [['me', '我'], ['taken', '已领取'], ['invited', '等待领取'], ['open', '可邀请']];
  const seatCircle = (k, l, n, canInvite) => `<div class="jx-st2 ${k}"${k === 'open' && canInvite ? ` role="button" data-jx="invite"` : ''} aria-label="第${n}席 ${l}"><div class="c">${k === 'me' ? `<img src="${AV[2]}" alt="">` : k === 'open' ? '<span class="plus">+</span>' : `${n}`}${k === 'me' ? '<span class="bd">房主</span>' : ''}</div><span class="l">${esc(l)}</span></div>`;
  const SEATS_ST = {
    loading: ['loading', '加载中'],
    'missing-param': ['missing-param', '链接已失效', '返回', { back: '' }],
    'no-permission': ['no-permission', '席位管理仅购票人可看'],
    error: ['data', '席位暂未加载', '重新加载', { busy: '', 'busy-then': { state: 'normal' } }],
  };
  JX.act('invite', () => P.openSheet('invite', true));
  P.page({
    id: 'journey-seats', title: '开局大厅', area: AREA, route: '/subpackageJourney/pages/seats/index',
    states: ['normal', 'solo', 'full', 'action-error', 'loading', 'missing-param', 'no-permission', 'error'],
    refs: { 'missing-param': 'F311-journey-seats-missing-param' },
    nav: { title: '' }, large: false,
    render: ({ state }) => {
      const s = SEATS_ST[state];
      if (s) return `<div class="jx">${pt('开局大厅')}${empty(s[0], s[1], s[2], s[3])}</div>`;
      const solo = state === 'solo', full = state === 'full';
      const seats = full ? [['me', '我'], ['taken', '已领取'], ['taken', '已领取'], ['taken', '已领取']] : SEATS;
      const party = solo ? '' : `<div class="jx-card"><div class="jx-party-top"><b>一起玩的人</b><span>${full ? '4/4' : '2/4'}</span>${full ? '' : '<span class="inv" role="button" data-jx="invite">邀请</span>'}</div><div class="jx-seats">${seats.map((x, i) => seatCircle(x[0], x[1], i + 1, !full)).join('')}</div></div>
        <div class="jx-card"><b style="font:700 14px var(--sys)">怎么玩</b><div class="jx-lbt">${TILES.map((t) => `<div aria-label="${t.name}">${I(t.icon, 18)}<b>${t.name}</b><span>${t.sub}</span></div>`).join('')}</div></div>`;
      const invited = solo ? '' : `<div class="jx-inv">${state === 'action-error' ? '<div class="jx-err" style="text-align:left">撤销失败</div>' : ''}<div class="jx-grp">${row('已领取', '', { no: 2 })}${full ? row('已领取', '', { no: 3 }) + row('已领取', '', { no: 4 }) : row('小北 138****5521', '', { no: 3, s: '等待领取', after: `<span class="dg" role="button" aria-label="撤回第3席邀请"${at({ dialog: { title: '撤销第 3 席的邀请？', msg: '已发出的邀请链接立即失效；席位回到可邀请，可以重新邀请别人', ok: '撤销邀请', danger: true, then: { toast: '邀请已撤销' } } })}>撤回</span>` })}</div>${full ? '' : `<div class="jx-grp">${row('可转赠', '', { no: 4, after: `<span class="v jx-link" role="button" aria-label="第4席转赠给同伴" data-sheet="transfer">转赠给同伴</span>` })}</div>`}</div>`;
      return `<div class="jx">${pt('开局大厅')}
        <div class="jx-lbh"><i style="background-image:url(assets/fe-night.jpg)"></i><b>外滩夜行计划</b></div>
        <div class="jx-grp" style="margin:0 19px" role="button" aria-label="以 探索者 身份游玩，编辑" data-push="profile-edit">${row('以 探索者 身份游玩', '编辑', { strong: 0 }).replace('class="v"', 'class="v jx-link"')}</div>
        ${party}
        ${invited}<div style="height:24px"></div>
        <div class="jx-foot stack">${btn('去起点', 'p', { push: 'play-session' })}</div>
      </div>`;
    },
    sheets: {
      transfer: () => `<h4>转赠第 4 席</h4><label class="field"><label>称呼</label><input maxlength="20" placeholder="称呼"></label><label class="field"><label>手机号</label><input inputmode="numeric" maxlength="11" placeholder="手机号"></label><div class="pad">${btn('确认转赠', 'p', { busy: '', 'busy-then': { toast: '已转赠' } })}</div>`,
      invite: () => ({ full: true, cover: true, html: inviteCard() }),
    },
  });
  // cy-share-card kind=invite (邀请好友)
  const SC_COL = ['#7A2619', '#B8862F', '#2C2A26', '#121317'];
  function inviteCard() {
    return `<div class="jx-sc" style="--scbg:${SC_COL[0]};position:relative;inset:auto;min-height:760px;padding-top:0"><div class="jx-sc-top"><button data-close aria-label="关闭分享">${I('xmark', 18)}</button><b>邀请好友</b></div>
      <div class="jx-sc-stage"><div class="jx-sc-card" style="background-image:url(assets/fe-night.jpg)"><span class="sh"></span><div class="jx-sc-in"><span class="eb">邀请 · 和我一起走这条路</span><span class="big">外滩夜行计划</span><div class="ln">${['老码头', '外滩源', '圆明园路', '宝格丽酒店'].map((n, i) => `<div class="stp"><i>${i + 1}</i><span>${n}</span></div>`).join('')}</div><div class="who"><span>探索者 邀请你 · 还有 1 个席位</span></div><div class="ft"><b>城瘾</b></div></div></div></div>
      <div class="jx-sc-sw">${SC_COL.map((c, i) => `<button class="${i ? '' : 'on'}" data-jx="swatch" data-c="${c}" aria-label="换第 ${i + 1} 种底色"><i style="background:${c}"></i></button>`).join('')}</div>
      <div class="jx-sc-acts"><button class="pri" data-toast="已发给微信好友">发给微信好友</button><div class="jx-sc-ch">${[['朋友圈', 'camera'], ['小红书', 'share'], ['保存图片', 'down'], ['复制文案', 'plus-doc'], ['更多', 'ellipsis']].map((c) => `<button data-toast="${c[0]}"><i>${I(c[1], 24)}</i>${c[0]}</button>`).join('')}</div></div></div>`;
  }
  JX.act('swatch', (t) => { const sc = t.closest('.jx-sc'); sc.style.setProperty('--scbg', t.dataset.c); sc.querySelectorAll('.jx-sc-sw button').forEach((b) => b.classList.toggle('on', b === t)); });

  /* ======================= journey-promo (邀请与收益) ======================= */
  P.page({
    id: 'journey-promo', title: '邀请与收益', area: AREA, route: '/subpackageJourney/pages/promo/index',
    states: ['normal', 'empty', 'loading', 'error', 'signed-out'],
    refs: { error: 'F312-journey-promo-missing-param' },
    nav: { title: '' }, large: false,
    render: ({ state }) => {
      const head = pt('邀请与收益');
      if (state === 'loading') return `<div class="jx">${head}${empty('loading', '加载中')}</div>`;
      if (state === 'error') return `<div class="jx">${head}${empty('data', '收益暂未加载', '重新加载', { busy: '', 'busy-then': { state: 'normal' } })}</div>`;
      if (state === 'signed-out') return `<div class="jx">${head}${empty('no-permission', '登录后查看', '登录', { push: 'login' })}</div>`;
      if (state === 'empty') return `<div class="jx">${head}${empty('empty', '暂无可核实记录', '', null, true)}</div>`;
      return `<div class="jx">${head}
        <div class="jx-sec first"><div class="jx-grp">${[['待确认', '2 笔', '¥36.00'], ['已确认', '1 笔', '¥18.00'], ['已标记付款', '3 笔', '¥54.00'], ['已冲销', '', '¥0.00']].map((b) => row(b[0], b[2], { s: b[1], strong: 1 })).join('')}${row('待核算', '1 笔待核算')}</div></div>
        <div class="jx-sec"><h3>成交</h3><div class="jx-grp">${row('外滩夜行计划', '', { s: '来源 5 · 已付 3 · 退款 1' })}${row('城隍庙寻宝', '', { s: '来源 2 · 已付 2' })}</div></div>
        <div class="jx-sec"><h3>我的邀请链接</h3><div class="jx-grp">${row('外滩夜行计划', '有效', { s: '2026.12.31 到期' })}${row('城隍庙寻宝', '已失效', { s: '2026.11.30 到期' })}</div></div>
        <div style="height:40px"></div></div>`;
    },
  });

  /* ======================= journey-settle (结算四步) ======================= */
  const SETTLE_ST = {
    loading: ['loading', '加载中'],
    'missing-param': ['missing-param', '链接已失效', '返回', { back: '' }],
    'signed-out': ['no-permission', '登录后查看结算', '登录', { push: 'login' }],
    'not-found': ['not-found', '这一局不存在或无权查看'],
    error: ['data', '结算暂未加载', '重新加载', { busy: '', 'busy-then': { state: 'normal' } }],
    'not-finished': ['not-started', '这一局还没结束'],
  };
  const TAGS = ['故事好', '地点选得好', '谜题有意思', '路太远', '提示不够', '太难了'];
  const DIMS = ['故事氛围', '互动玩法', '路线实景'];
  const STAR = '<svg viewBox="0 0 24 24" aria-hidden="true"><path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" d="M12 3.2l2.7 5.6 6.1.8-4.5 4.2 1.1 6-5.4-2.9-5.4 2.9 1.1-6-4.5-4.2 6.1-.8z"/></svg>';
  const settleIdx = { normal: 0, rank: 3, rate: 1, 'rate-picked': 1, rated: 1, share: 2, 'share-story': 2 };
  P.page({
    id: 'journey-settle', title: '结算', area: AREA, route: '/subpackageJourney/pages/settle/index',
    states: ['normal', 'rank', 'rate', 'rate-picked', 'rated', 'share', 'share-story', 'loading', 'missing-param', 'signed-out', 'not-found', 'not-finished', 'error'],
    refs: { 'missing-param': 'F313-journey-settle-missing-param' },
    nav: { title: '结算' }, large: false,
    render: ({ state }) => {
      const s = SETTLE_ST[state];
      if (s) return `<div class="jx jx-s">${empty(s[0], s[1], s[2], s[3])}</div>`;
      const si = settleIdx[state] || 0;
      const dots = `<div class="jx-dots" aria-label="第 ${si + 1} 步，共 4 步">${[0, 1, 2, 3].map((i) => `<i class="${i <= si ? 'on' : ''}"></i>`).join('')}</div>`;
      let body = '', foot = '';
      if (state === 'normal') {
        body = `<div class="jx-sb c"><div class="jx-hero" aria-hidden="true"><span class="gl"></span><img class="tr" src="${A('jn-illus-trophy.svg')}" alt=""><img class="sa" src="${A('jn-illus-sparkles.svg')}" alt=""><img class="sb2" src="${A('jn-illus-sparkles.svg')}" alt=""></div>
          <span class="jx-kick">已通关</span><span class="jx-tt">外滩夜行计划</span><span class="jx-rk">本关<b>第 3 名</b></span>
          <div class="jx-two"><div><b>580</b><span>分数</span></div><div><b>5/6</b><span>节点</span></div></div>
          <div class="jx-tkm" role="button" aria-label="查看并保存纪念票根海报" data-state="share"><i></i><span>点击放大 / 保存纪念票根</span></div>
          <div class="jx-offer" role="button" aria-label="城市通行证 · 上海 ¥68" data-push="market">${I('ticket', 20)}<span class="n">城市通行证 · 上海</span><span class="p">¥68</span><span class="c">${I('chev', 14)}</span></div></div>`;
        foot = `<div class="jx-sf">${btn('5 秒评价与分享', 'p', { state: 'rate' })}<div class="jx-links"><span class="jx-sl" role="button" data-state="rank">看排行榜</span><span class="jx-sl" role="button" data-back>完成</span></div></div>`;
      } else if (state === 'rank') {
        body = `<div style="flex:1"></div><div class="jx-panel" role="dialog" aria-label="排行榜"><b>外滩夜行计划</b>${rankBoard(true, 's')}</div>`;
        foot = `<div class="jx-sf" style="z-index:6">${btn('评价与分享', 'p', { state: 'rate' })}<span class="jx-sl" role="button" data-back>完成</span></div>`;
      } else if (/^rate|rated/.test(state)) {
        const picked = state !== 'rate', n = picked ? 4 : 0;
        body = `<div class="jx-sb c top"><span class="jx-tt">这一局怎么样？</span>
          <div class="jx-stars" role="radiogroup">${[1, 2, 3, 4, 5].map((i) => `<span class="jx-star${i <= n ? ' on' : ''}" role="radio" aria-checked="${i <= n}" aria-label="${i} 星" data-jx="star" data-n="${i}">${STAR}</span>`).join('')}</div>
          <div data-after-stars${picked ? '' : ' hidden'} style="align-self:stretch;display:flex;flex-direction:column;gap:16px">
            <div class="jx-dims">${DIMS.map((d) => `<div class="jx-dim"><span>${d}</span><div class="ds">${[1, 2, 3, 4, 5].map((k) => `<i class="${k <= n ? 'on' : ''}" role="button" aria-label="${d} ${k} 分" data-jx="dim" data-n="${k}">${k}</i>`).join('')}</div></div>`).join('')}</div>
            <div class="jx-tags">${TAGS.map((t, i) => `<span class="jx-tag${picked && i < 2 ? ' on' : ''}" role="checkbox" aria-checked="${picked && i < 2}" data-jx="tag">${t}</span>`).join('')}</div></div>
          <div class="jx-spo" role="checkbox" aria-checked="false" data-jx="spoiler"><i></i><span>含剧透内容（标记 [剧透] 折叠防误看）</span></div>
          <div class="jx-fld"><textarea maxlength="500" placeholder="喜欢哪一站？" data-count>${picked ? '最后在宝格丽看夜景太值了' : ''}</textarea><span>${picked ? 12 : 0} / 500</span></div></div>`;
        foot = `<div class="jx-sf">${btn('提交', 'p', null, ' data-jx="rate-submit"')}<span class="jx-sl" role="button" data-state="share">跳过</span></div>`;
        if (state === 'rated') body += `<div class="jx-pop" role="dialog" aria-label="评价已提交"><div><img src="${A('jn-illus-star.svg')}" alt=""><b>谢谢</b>${btn('去分享', 'p', { state: 'share' })}</div></div>`;
      } else {
        const story = state === 'share-story';
        body = `<div class="jx-sb" style="align-items:center;padding-top:16px"><div class="jx-seg-wrap">${ui.seg(['帖文', '故事'], story ? 1 : 0)}</div>
          <div class="jx-scard${story ? ' story' : ''}" role="img" aria-label="分享卡：外滩夜行计划"></div>
          <span class="jx-save" role="button" aria-label="保存纪念海报" data-busy data-busy-then='{"toast":"已保存到相册"}'>保存纪念海报</span>
          <span class="jx-next" role="button" aria-label="推荐下一程：城市通行证 · 上海" data-push="market"><span>推荐下一程</span><b>城市通行证 · 上海</b></span></div>`;
        foot = `<div class="jx-sf row">${btn('分享', 'p', { toast: '已打开微信分享' })}${btn('完成', 'gh', { back: '' })}</div>`;
      }
      return `<div class="jx jx-s" style="position:relative">${dots}${body}${foot}</div>`;
    },
    bind: (root, ctx) => {
      if (!/^share/.test(ctx.state)) return;
      root.querySelectorAll('.jx-seg-wrap [role="tab"]').forEach((b, i) => b.addEventListener('click', () => setTimeout(() => P.nav.setState(i ? 'share-story' : 'share'), 180)));
    },
  });
  JX.act('star', (t) => { const n = +t.dataset.n; const w = t.closest('.jx-sb'); w.querySelectorAll('.jx-star').forEach((s) => { const on = +s.dataset.n <= n; s.classList.toggle('on', on); s.setAttribute('aria-checked', String(on)); }); const a = w.querySelector('[data-after-stars]'); if (a) a.hidden = false; w.querySelectorAll('.jx-dim').forEach((d) => { if (!d.querySelector('i.on')) d.querySelectorAll('i').forEach((i) => i.classList.toggle('on', +i.dataset.n <= n)); }); });
  JX.act('dim', (t) => { const n = +t.dataset.n; t.parentNode.querySelectorAll('i').forEach((i) => i.classList.toggle('on', +i.dataset.n <= n)); });
  JX.act('tag', (t) => { t.classList.toggle('on'); t.setAttribute('aria-checked', String(t.classList.contains('on'))); });
  JX.act('spoiler', (t) => { const on = !t.classList.contains('on'); t.classList.toggle('on', on); t.querySelector('i').textContent = on ? '✓' : ''; t.setAttribute('aria-checked', String(on)); });
  JX.act('rate-submit', (t) => { const w = t.closest('.jx'); if (!w.querySelector('.jx-star.on')) { P.toast('先选星级'); return; } t.textContent = '正在提交'; t.disabled = true; setTimeout(() => P.nav.setState('rated'), 700); });
  document.addEventListener('input', (e) => { const ta = e.target; if (!ta.matches || !ta.matches('.jx-fld textarea')) return; const c = ta.parentNode.querySelector('span'); if (c) c.textContent = ta.value.length + ' / 500'; });

  /* ======================= 圣诞寻树 (data = subpackageJourney/data/xmas-tree-hunt.js, hidden cities removed) ======================= */
  const XM = [{"id":"sh","name":"上海","blurb":"外滩源一小圈：半岛大堂树、德式市集巨树、宝格丽节日树","best":"16:00 出发，蓝调时刻亮灯","trees":[["静安嘉里中心","静安区南京西路1515号",0,121.44919,31.22399],["外滩源","黄浦区圆明园路（北京东路至南苏州路）",1,121.48819,31.24164],["半岛酒店","黄浦区中山东一路32号",0,121.48925,31.24129],["浦东嘉里城","浦东新区芳甸路1155号",0,121.56361,31.21247],["宝格丽酒店","静安区北苏州路470号（河南北路33号）",0,121.48209,31.24304],["上海万象城","闵行区吴中路1599号",0,121.36929,31.17024],["迪士尼小镇","浦东新区 上海迪士尼度假区 迪士尼小镇",0,121.66136,31.14014],["蟠龙天地","青浦区蟠鼎路123弄",0,121.276,31.18897],["凯宾斯基","浦东新区陆家嘴环路1288号",0,121.50421,31.24252]],"routes":[{"n":"北外滩到外滩源 · 江边市集","km":1.3,"mins":36,"story":165,"col":"#7CC8FF","from":"上海半岛酒店大堂","how":"地铁12号线国际客运中心站","fit":"路最短 · 适合带老人小孩","paid":["外滩源 预售30—38元，现场40—48元"],"old":0,"rest":3,"cold":"","stops":[2,1,4],"line":[[121.48925,31.24128],[121.48909,31.24072],[121.4883,31.24072],[121.48805,31.24288],[121.48608,31.24267],[121.48577,31.24342],[121.48564,31.24438],[121.48423,31.24361],[121.4827,31.24217],[121.48235,31.24309]]}]},{"id":"hk","name":"香港","blurb":"中环、湾仔铜锣湾、西九到尖沙咀，维港两岸一路收集大树","best":"17:00 出发，18:00 亮灯后看光影秀","trees":[["皇后像广场","中环遮打道皇后像广场",0,114.16012,22.28178],["中环街市","中环皇后大道中93号",0,114.15542,22.28403],["大馆","中环荷李活道10号",0,114.15401,22.28116],["利东街","湾仔利东街",0,114.17242,22.27578],["时代广场","铜锣湾勿地臣街1号",0,114.18211,22.27836],["西九艺术公园","西九文化区博物馆道18号",0,114.15456,22.3012],["中港城","尖沙咀广东道33号",0,114.16771,22.29997],["海港城","尖沙咀广东道海运大厦外",0,114.16761,22.29522],["半岛酒店","尖沙咀梳士巴利道22号",0,114.17179,22.29507],["K11购物艺术馆","尖沙咀河内道18号K11购物艺术馆地下Piaz…",0,114.17359,22.29764],["美丽华广场","尖沙咀弥敦道132号",0,114.17258,22.30088],["尖东百周年花园","尖沙咀东部麽地道",0,114.17649,22.29908],["合和商场","湾仔皇后大道东183号 3楼中庭",0,114.17164,22.27463],["希慎广场","铜锣湾轩尼诗道500号",0,114.18377,22.27981],["荃新天地","荃湾大河道1号荃新天地",0,114.11378,22.36993],["启德AIRSIDE","九龙城启德协调道2号AIRSIDE",0,114.1984,22.3305],["奥海城","大角咀海庭道18号奥海城二期",0,114.16159,22.31642],["MegaBox","九龙湾宏照道38号MegaBox",0,114.20849,22.31979]],"routes":[{"n":"中环 · 广场与老建筑","km":1.1,"mins":34,"story":165,"col":"#7CC8FF","from":"皇后像广场花园","how":"港铁中环站K出口（遮打花园）","fit":"路最短 · 适合带老人小孩","paid":[],"old":0,"rest":3,"cold":"","stops":[0,1,2],"line":[[114.16015,22.28187],[114.15991,22.28193],[114.15963,22.28147],[114.15799,22.28189],[114.15784,22.2818],[114.1559,22.28413],[114.15557,22.2839],[114.15545,22.28405],[114.15557,22.2839],[114.15515,22.2836],[114.15552,22.28313],[114.15444,22.28188],[114.15429,22.28134],[114.15402,22.28144],[114.154,22.28114]]},{"n":"湾仔到铜锣湾 · 利东街到希慎","km":1.7,"mins":48,"story":165,"col":"#FF8FB1","from":"合和商场3楼中庭","how":"港铁湾仔站A3出口","fit":"室内多 · 好歇脚","paid":[],"old":0,"rest":4,"cold":"","stops":[12,3,4,13],"line":[[114.17165,22.27465],[114.1718,22.27458],[114.17191,22.27478],[114.17181,22.27484],[114.17198,22.27493],[114.17253,22.27599],[114.17249,22.27641],[114.17496,22.27661],[114.17543,22.27673],[114.17542,22.27683],[114.17644,22.27693],[114.17829,22.27783],[114.17893,22.27786],[114.18063,22.2784],[114.18102,22.27839],[114.18103,22.27853],[114.18182,22.27853],[114.18202,22.27833],[114.18241,22.27838],[114.18247,22.27875],[114.18351,22.2792],[114.18335,22.2797],[114.18377,22.27978]]},{"n":"西九到尖沙咀 · 海滨树线","km":2.9,"mins":59,"story":165,"col":"#B9A2FF","from":"西九文化区艺术公园","how":"港铁柯士甸站步行至M+，约10分钟","fit":"边逛边走","paid":[],"old":0,"rest":2,"cold":"","stops":[5,6,7],"line":[[114.15452,22.30125],[114.15613,22.30118],[114.15642,22.30079],[114.15692,22.30072],[114.1591,22.30205],[114.15931,22.30257],[114.15953,22.30264],[114.16035,22.30235],[114.16325,22.30238],[114.16339,22.3026],[114.16355,22.30259],[114.16372,22.30302],[114.16444,22.30276],[114.16574,22.30271],[114.16591,22.30252],[114.16699,22.30269],[114.16708,22.30253],[114.16745,22.30254],[114.16747,22.30203],[114.16781,22.30185],[114.16811,22.30043],[114.16763,22.30028],[114.16767,22.30007],[114.16786,22.30002],[114.1678,22.30011],[114.16771,22.29996],[114.16784,22.30012],[114.16786,22.30002],[114.16767,22.30007],[114.16763,22.30028],[114.16804,22.30042],[114.16825,22.30023],[114.16927,22.29563],[114.16758,22.29535]]},{"n":"尖沙咀 · 酒店与尖东星光","km":1.8,"mins":49,"story":165,"col":"#7FE3C4","from":"香港半岛酒店","how":"港铁尖沙咀站E出口","fit":"边逛边走","paid":[],"old":0,"rest":2,"cold":"","stops":[8,9,10,11],"line":[[114.17179,22.295],[114.17191,22.29485],[114.17223,22.29489],[114.17213,22.29629],[114.1722,22.29649],[114.17236,22.29649],[114.17232,22.29702],[114.17296,22.29708],[114.17293,22.29764],[114.17304,22.29773],[114.17324,22.29754],[114.1735,22.29781],[114.17364,22.29769],[114.1735,22.29781],[114.17324,22.29754],[114.17304,22.29773],[114.17228,22.29761],[114.17211,22.30049],[114.17465,22.30097],[114.17504,22.30118],[114.17615,22.30079],[114.17581,22.29961],[114.17565,22.29955],[114.17577,22.29939],[114.17635,22.29934],[114.17655,22.29912]]}]},{"id":"mo","name":"澳门","blurb":"议事亭前地的方块童话树，路氹度假村一路比巨树","best":"17:00 出发，前地亮灯后转路氹","trees":[["议事亭前地","澳门议事亭前地",0,113.53999,22.19383],["塔石广场","澳门塔石广场",0,113.54713,22.19812],["澳门银河","路氹城澳门银河",0,113.55457,22.14745],["威尼斯人","路氹金光大道威尼斯人",0,113.56017,22.14672],["巴黎人","路氹金光大道巴黎人",0,113.56168,22.14363],["新濠天地","路氹连贯公路新濠天地",0,113.56641,22.14918],["美狮美高梅","路氹体育馆大马路美狮美高梅",0,113.56801,22.14588],["新濠影汇","路氹连贯公路新濠影汇",0,113.56072,22.14102],["银河时尚汇","路氹城澳门银河时尚汇",0,113.5538,22.14848],["雅辰酒店","新口岸友谊大马路956-1110号",0,113.5536,22.1925],["葡京人H853","路氹溜冰路葡京人H853",0,113.57331,22.14033]],"routes":[{"n":"路氹西 · 度假村巨树线","km":3.5,"mins":80,"story":166,"col":"#7CC8FF","from":"银河时尚汇中央大道","how":"可乘酒店免费穿梭巴士","fit":"室内多 · 好歇脚","paid":[],"old":0,"rest":5,"cold":"","stops":[8,2,7,4,3],"line":[[113.55338,22.14798],[113.55386,22.14742],[113.5526,22.14713],[113.5527,22.14629],[113.55553,22.14598],[113.55584,22.14583],[113.55604,22.14545],[113.55593,22.143],[113.55721,22.14282],[113.55756,22.14259],[113.55771,22.14218],[113.55764,22.14063],[113.55786,22.1404],[113.55948,22.14022],[113.55984,22.13985],[113.55997,22.13994],[113.55981,22.14012],[113.55993,22.14032],[113.55981,22.14012],[113.55997,22.13994],[113.55984,22.13985],[113.5603,22.13941],[113.56063,22.13938],[113.56063,22.13949],[113.56204,22.13932],[113.56206,22.13964],[113.56277,22.13967],[113.56272,22.14059],[113.56291,22.14096],[113.56276,22.14135],[113.56318,22.14148],[113.5634,22.14222],[113.56327,22.14222],[113.56323,22.14278],[113.56262,22.1428],[113.56263,22.14295],[113.56238,22.14306],[113.5623,22.14362],[113.56243,22.14416],[113.5633,22.14423],[113.56331,22.14438],[113.56022,22.14449],[113.56009,22.14473],[113.55981,22.14475],[113.55988,22.14617],[113.56033,22.14655]]},{"n":"路氹东 · 金树与复古树","km":1.6,"mins":41,"story":165,"col":"#FF8FB1","from":"新濠天地大堂","how":"轻轨路氹东站","fit":"路最短 · 适合带老人小孩","paid":[],"old":0,"rest":3,"cold":"","stops":[5,6,10],"line":[[113.56639,22.14827],[113.56723,22.14825],[113.56794,22.14784],[113.56884,22.14779],[113.56905,22.14761],[113.56912,22.14694],[113.56892,22.14689],[113.56892,22.14609],[113.56856,22.14573],[113.56835,22.14519],[113.56848,22.14425],[113.56877,22.14397],[113.56864,22.14314],[113.56893,22.14298],[113.56887,22.14251],[113.57194,22.1425],[113.57219,22.1424],[113.57266,22.14107],[113.57249,22.14019],[113.57254,22.14003],[113.5727,22.14003]]},{"n":"澳门半岛 · 前地到新口岸","km":2.4,"mins":52,"story":165,"col":"#B9A2FF","from":"议事亭前地","how":"新马路西段，巴士新马路站","fit":"室内多 · 好歇脚","paid":[],"old":0,"rest":2,"cold":"","stops":[0,1,9],"line":[[113.53995,22.19387],[113.54055,22.19442],[113.54051,22.19457],[113.54094,22.19467],[113.54148,22.19445],[113.54201,22.19448],[113.54289,22.19461],[113.54442,22.1951],[113.54471,22.19493],[113.54664,22.19751],[113.54679,22.1974],[113.5469,22.19755],[113.54681,22.19764],[113.54717,22.1981],[113.54681,22.19764],[113.54684,22.19747],[113.5476,22.19689],[113.54749,22.19675],[113.54834,22.19584],[113.54903,22.19541],[113.54923,22.195],[113.54889,22.19454],[113.54954,22.19365],[113.5498,22.19386],[113.55048,22.1923],[113.55158,22.19262],[113.55188,22.19208],[113.5529,22.19251],[113.55308,22.19236],[113.55335,22.19266]]}]},{"id":"bj","name":"北京","blurb":"三里屯礼盒楼到亮马河边的蓝杉","best":"16:30 出发，17:30 老建筑亮灯","trees":[["王府半岛","东城区金鱼胡同8号",0,116.41653,39.91511],["三里屯太古里","朝阳区三里屯路19号北区",0,116.45449,39.93849],["宝格丽酒店","朝阳区新源南路8号院（亮马河畔）",0,116.45775,39.94782],["环球影城","通州区北京环球度假区",1,116.68373,39.85598],["丽泽天街","丰台区丽泽商务区（地铁丽泽商务区站上盖）",0,116.33173,39.86758],["丽思卡尔顿","朝阳区建国路华贸中心（丽思路）",0,116.48082,39.9105],["三里屯南区","朝阳区三里屯路19号 太古里南区",0,116.45297,39.9346]],"routes":[{"n":"三里屯到亮马河 · 礼盒与蓝杉","km":1.8,"mins":44,"story":165,"col":"#7CC8FF","from":"三里屯太古里南区","how":"地铁10号线团结湖站","fit":"路最短 · 适合带老人小孩","paid":[],"old":0,"rest":2,"cold":"","stops":[6,1,2],"line":[[116.45258,39.9346],[116.45258,39.93587],[116.4541,39.93587],[116.45414,39.93793],[116.45438,39.93793],[116.45441,39.93879],[116.45548,39.93879],[116.45548,39.94701],[116.45785,39.94743]]}]},{"id":"sz","name":"深圳","blurb":"福田屋顶花火树，宝安星光街大树","best":"17:00 出发，天黑亮灯后逛","trees":[["深圳湾万象城","南山区科苑南路2888号",0,113.94378,22.51488],["火玺·园","南山区创业路1777号海信南方大厦1层",1,113.94026,22.5124],["星河COCO Park","福田区福华三路268号",0,114.05397,22.53365],["前海壹方城","宝安区新湖路99号",0,113.88835,22.5523],["K11 ECOAST","南山区蛇口太子湾",0,113.9151,22.47127],["卓悦中心","福田区深南大道2005号",0,114.06508,22.53759],["宝安大仟里","宝安区海城路3号",0,113.87193,22.56902]],"routes":[{"n":"福田CBD · 屋顶花火","km":1.5,"mins":33,"story":165,"col":"#7CC8FF","from":"福田星河COCO Park天台","how":"地铁1/3号线购物公园站","fit":"路最短 · 适合带老人小孩","paid":[],"old":0,"rest":1,"cold":"","stops":[2,5],"line":[[114.05473,22.53397],[114.05468,22.5344],[114.05487,22.53459],[114.05645,22.53462],[114.05645,22.53478],[114.05772,22.5348],[114.05772,22.53492],[114.05835,22.53499],[114.0628,22.53497],[114.06295,22.53513],[114.06295,22.53678],[114.06529,22.53686],[114.06528,22.53699],[114.06557,22.537],[114.06556,22.5376]]},{"n":"宝安 · 星光街到星愿树","km":2.8,"mins":53,"story":165,"col":"#FF8FB1","from":"前海壹方城L1星辰街","how":"地铁1/5/11号线宝安中心站","fit":"边逛边走","paid":[],"old":0,"rest":2,"cold":"","stops":[3,6],"line":[[113.8881,22.55194],[113.88792,22.5518],[113.88739,22.55243],[113.88658,22.55256],[113.88585,22.55296],[113.88592,22.55307],[113.88556,22.55342],[113.88679,22.55448],[113.88681,22.55469],[113.88398,22.55741],[113.88418,22.55769],[113.88389,22.55812],[113.87926,22.56228],[113.87142,22.5685]]}]},{"id":"gz","name":"广州","blurb":"太古汇声音树，经柏悦、天汇，走到天德广场水晶树","best":"16:00 出发，天德广场 16:00 已亮灯","trees":[["太古汇","天河区天河路383号",0,113.33255,23.13433],["天德广场","天河区临江大道391号 合利天德广场中庭",0,113.3328,23.11425],["广州柏悦","天河区华夏路16号",0,113.32591,23.1162],["igc 天汇广场","天河区兴民路222号",0,113.33192,23.11591],["广州康莱德","天河区兴民路222号",0,113.33152,23.11611]],"routes":[{"n":"天河路到珠江新城 · 声音树到天德树","km":3.8,"mins":75,"story":166,"col":"#7CC8FF","from":"太古汇西门","how":"地铁3号线石牌桥站","fit":"路最短 · 适合带老人小孩","paid":[],"old":0,"rest":5,"cold":"","stops":[0,2,3,4,1],"line":[[113.33255,23.13434],[113.32591,23.1162],[113.33192,23.11591],[113.33152,23.11611],[113.3328,23.11425]]}]},{"id":"cd","name":"成都","blurb":"环贸音乐树、光环万灯树，走到建设路18米星光树","best":"17:00 出发，18:30 亮灯","trees":[["IFS","锦江区红星路三段1号",0,104.0816,30.65532],["光环购物公园","锦江区东大街东大路段333号",0,104.1115,30.63559],["环贸ICD","锦江区东大街",0,104.11511,30.63032],["来福士","武侯区人民南路四段3号",0,104.06784,30.63164],["SM广场","成华区二环路东二段29号",0,104.11434,30.6666],["新光天地","温江区光华大道三段1599号",0,103.85982,30.68324]],"routes":[{"n":"东大街到建设路 · 三棵星光树","km":5,"mins":89,"story":165,"col":"#7CC8FF","from":"成都环贸ICD","how":"地铁2号线东大路站","fit":"路最短 · 适合带老人小孩","paid":[],"old":0,"rest":1,"cold":"","stops":[2,1,4],"line":[[104.11546,30.63063],[104.11592,30.63025],[104.11605,30.63037],[104.11718,30.63232],[104.11508,30.63339],[104.10797,30.63977],[104.10937,30.64191],[104.10961,30.64219],[104.11018,30.6424],[104.11054,30.64271],[104.11056,30.64299],[104.11094,30.64335],[104.11108,30.64365],[104.11107,30.64473],[104.11357,30.64878],[104.11478,30.65095],[104.115,30.65171],[104.11505,30.65917],[104.11334,30.6639],[104.11427,30.66426],[104.115,30.66519],[104.11432,30.66555],[104.11483,30.66642],[104.11489,30.66685],[104.11458,30.66654]]}]},{"id":"qd","name":"青岛","blurb":"银鱼巷走到琴屿路，老城小巷到海边的考拉树","best":"15:30 出发，16:30 后琴屿路蓝调亮灯","trees":[["银鱼巷","市南区宁阳路 银鱼巷（南巷口）",0,120.31443,36.06717],["银鱼巷","市南区宁阳路3号 银鱼巷",0,120.31463,36.06747],["琴屿路","市南区琴屿路",0,120.33009,36.05361],["ECHO","市南区琴屿路 ECHO",0,120.33049,36.05391],["Koala one Coffee","市南区琴屿路 Koala one Coffee",0,120.33059,36.05401],["青岛万象城","市南区山东路6号 1号门外东南广场",0,120.37863,36.06647],["海天MALL","市南区香港西路48号 海天MALL G层中庭",0,120.36938,36.05682],["瑞吉酒店","市南区香港西路48号 海天中心59层",0,120.36971,36.05668],["冬日爵士小镇","市南区奥帆中心 海上剧场观海平台",1,120.39627,36.05598],["冬日小镇","市南区太平角一路21号",1,120.36231,36.05264],["太平角 Sòf","市南区太平角一路33号东",0,120.36111,36.05084]],"routes":[{"n":"银鱼巷到琴屿路 · 树塔到考拉树","km":2.7,"mins":54,"story":166,"col":"#7CC8FF","from":"银鱼巷南巷口","how":"地铁1号线中山路站D口","fit":"路最短 · 适合带老人小孩","paid":[],"old":0,"rest":3,"cold":"海边风大，记得围巾帽子","stops":[0,1,2,3,4],"line":[[120.31443,36.06717],[120.31463,36.06747],[120.33009,36.05361],[120.33059,36.05401]]}]},{"id":"tj","name":"天津","blurb":"五大道小店门口的树，一路走到泰安道红砖街角","best":"14:00 出发慢慢逛，16:30 泰安道街角亮灯","trees":[["和尔泰餐厅","和平区睦南道 和尔泰餐厅",0,117.20083,39.11052],["棠礼的花园","和平区睦南道 棠礼的花园",0,117.20183,39.11052],["睦南道104","和平区睦南道104号",0,117.20263,39.11052],["布拉格餐厅","和平区重庆道83号 民园广场西楼",0,117.20499,39.11235],["重庆道","和平区重庆道（民园往泰安道方向）",0,117.20399,39.11205],["安里甘艺术中心","和平区泰安道 安里甘艺术中心",0,117.21279,39.11825],["泰安道最美街角","和平区泰安道 12Stay 街角",0,117.21219,39.11805],["恒隆广场","和平区兴安路166号",0,117.20031,39.12777],["丽思卡尔顿","和平区大沽北路167号",0,117.21507,39.1212]],"routes":[{"n":"五大道到泰安道 · 小店树到格纹树","km":1.8,"mins":36,"story":166,"col":"#7CC8FF","from":"睦南道和尔泰餐厅","how":"地铁8号线马场道站","fit":"路最短 · 适合带老人小孩","paid":[],"old":0,"rest":6,"cold":"","stops":[0,1,2,4,3,5,6],"line":[[117.20083,39.11052],[117.20263,39.11052],[117.204,39.11205],[117.20498,39.11235],[117.21279,39.11825],[117.21219,39.11805]]}]},{"id":"xa","name":"西安","blurb":"红砖小镇的巨树，走到老城根会下雪的童话广场","best":"16:30 出发，17:30 后老城根逢半点飘雪","trees":[["海德小镇","莲湖区大兴东路81号（近方欣海鲜市场）",0,108.90245,34.28645],["鸳鸯Bistro","莲湖区星火路22号 老城根G PARK",0,108.91606,34.28458],["老城根","莲湖区星火路22号 老城根G PARK",0,108.91626,34.28508],["下沉广场","莲湖区星火路22号 老城根G PARK 下沉广场",0,108.91666,34.28528],["晶梦童话广场","莲湖区星火路22号 老城根G PARK",0,108.91696,34.28558]],"routes":[{"n":"海德小镇到老城根 · 巨树到落雪广场","km":1.8,"mins":35,"story":166,"col":"#7CC8FF","from":"海德小镇","how":"地铁8号线光化门站A口","fit":"路最短 · 适合带老人小孩","paid":[],"old":0,"rest":3,"cold":"","stops":[0,1,2,3,4],"line":[[108.90245,34.28645],[108.91606,34.28458],[108.91626,34.28508],[108.91696,34.28558]]}]}];
  const XM_CREDIT = '本故事改编自查尔斯·狄更斯《圣诞颂歌》（1843）。';
  const XM_COVER = (id) => 'assets/gameplay/xm-' + id + '.jpg';
  const XM_BOOK_IMG = { '半岛酒店': 'assets/gameplay/xm-sh-peninsula.jpg', '外滩源': 'assets/gameplay/xm-sh-rockbund.jpg', '宝格丽酒店': 'assets/gameplay/xm-sh-bulgari.jpg' };
  const hm = (m) => (m >= 90 ? (Math.round(m / 30) / 2) + ' 小时' : m + ' 分钟');
  const letter = (i) => String.fromCharCode(65 + i);
  const xcity = (params) => XM.find((c) => c.id === ((params && params.city) || 'sh'));
  const xhd = (title) => `<div class="jx-xhd"><button class="glass-btn" data-back aria-label="返回">${I('back', 21)}</button><b>${esc(title)}</b></div>`;

  P.page({
    id: 'journey-xmas', title: '圣诞寻树', area: AREA, route: '/subpackageJourney/pages/xmas/index',
    states: ['normal', 'lit', 'cover-failed'],
    refs: { normal: 'F317-xmas-cities-normal' },
    nav: false,
    render: ({ state }) => `<div class="jx-xm jx-xcs"><div class="film" aria-hidden="true">${state === 'cover-failed' ? '' : `<i style="background-image:url(${XM_COVER('sh')})"></i>`}<u></u></div>${xhd('圣诞寻树')}
      <div class="body"><div class="jx-xlead"><b>选一座城</b><span>每座城有好几条路线、好几个起点。大多数树免费看，要买票的会标出来。</span></div>
      <div class="jx-xgrid">${XM.map((c, i) => `<div class="jx-xc${state === 'cover-failed' && i % 5 === 4 ? ' jx-knit' : ''}" style="animation-delay:${i * 40}ms;${state === 'cover-failed' && i % 5 === 4 ? '' : `background-image:url(${XM_COVER(c.id)})`}" role="button" aria-label="${esc(c.name)}，${c.trees.length} 棵树 · ${c.routes.length} 条路线" data-push="journey-xmas-city" data-params='{"city":"${c.id}"}'><span class="sh"></span><span class="nm">${esc(c.name)}</span><span class="xmt">${c.trees.length} 棵树 · ${c.routes.length} 条路线</span>${state === 'lit' && i === 0 ? '<span class="got">已点亮 2</span>' : ''}</div>`).join('')}</div>
      <span class="jx-xcr">${XM_CREDIT}</span></div></div>`,
  });

  /* city map: the mini-program draws a baked dark basemap + routes / start letters / 3D trees (components/xmas-map);
     the prototype has no basemap tiles, so it projects the same route lines and trees onto the map's own navy ground. */
  function xmMap(c, sel, padBottom) {
    const pts = [];
    c.routes.forEach((r) => { r.line.forEach((p) => pts.push(p)); r.stops.forEach((ti) => pts.push([c.trees[ti][3], c.trees[ti][4]])); });
    const mx = (l) => (l + 180) / 360, my = (la) => { const s = Math.sin(la * Math.PI / 180); return 0.5 - Math.log((1 + s) / (1 - s)) / (4 * Math.PI); };
    const xs = pts.map((p) => mx(p[0])), ys = pts.map((p) => my(p[1]));
    const x0 = Math.min(...xs), x1 = Math.max(...xs), y0 = Math.min(...ys), y1 = Math.max(...ys);
    const W = 402, H = 874, top = 120, bot = padBottom, side = 40;
    const k = Math.min((W - side * 2) / Math.max(x1 - x0, 1e-9), (H - top - bot) / Math.max(y1 - y0, 1e-9));
    const ox = (W - (x1 - x0) * k) / 2, oy = top + (H - top - bot - (y1 - y0) * k) / 2;
    const pr = (lng, lat) => [ox + (mx(lng) - x0) * k, oy + (my(lat) - y0) * k];
    const path = (line) => line.map((p) => pr(p[0], p[1]).map((v) => v.toFixed(1)).join(',')).join(' ');
    const on = (i) => sel < 0 || sel === i;
    const lines = c.routes.map((r, i) => { const d = path(r.line); const o = on(i); return `<g data-jx="xroute" data-i="${i}" style="cursor:pointer"><polyline points="${d}" fill="none" stroke="transparent" stroke-width="22" stroke-linecap="round"/><polyline points="${d}" fill="none" stroke="#F7F1E3" stroke-width="11" stroke-linecap="round" stroke-linejoin="round" opacity="${o ? 0.9 : 0.2}"/><polyline points="${d}" fill="none" stroke="#0B1230" stroke-width="8.5" stroke-linecap="round" stroke-linejoin="round" opacity="${o ? 1 : 0.3}"/><polyline points="${d}" fill="none" stroke="${r.col}" stroke-width="5.5" stroke-linecap="round" stroke-linejoin="round" opacity="${o ? 1 : 0.3}" style="filter:drop-shadow(0 0 5px ${r.col})"/></g>`; }).join('');
    const trees = c.trees.map((t, ti) => {
      const owner = c.routes.findIndex((r) => r.stops.indexOf(ti) >= 0); if (owner < 0) return '';
      const n = sel >= 0 ? c.routes[sel].stops.indexOf(ti) : -1; const dim = sel >= 0 && n < 0;
      const [x, y] = pr(t[3], t[4]);
      return `<g transform="translate(${x.toFixed(1)} ${y.toFixed(1)})" opacity="${dim ? 0.28 : 1}" data-jx="xtree" data-t="${ti}" style="cursor:pointer" role="button" aria-label="${esc(t[0])}"><rect x="-22" y="-44" width="44" height="44" fill="transparent"/><path d="M0 -30 L9 -14 H5 L12 -3 H-12 L-5 -14 H-9 Z" fill="#2F8F5B" stroke="#0E2A1C" stroke-width="1"/><rect x="-2" y="-3" width="4" height="4" fill="#6B4A2B"/><circle cy="-30" r="2" fill="#F2CC6B"/><g transform="translate(0 12)"><rect x="${-(t[0].slice(0, 10).length * 5.5 + 12) / 2}" y="-8" width="${t[0].slice(0, 10).length * 5.5 + 12}" height="16" rx="8" fill="rgba(14,20,48,.72)"/><text text-anchor="middle" y="4" font-size="11" font-weight="600" fill="#F4F2EC">${esc(t[0].slice(0, 10))}</text></g>${n >= 0 ? `<g transform="translate(12 -32)"><circle r="9" fill="#F7F1E3"/><text y="4" text-anchor="middle" font-size="11" font-weight="800" fill="#101633">${n + 1}</text></g>` : ''}</g>`;
    }).join('');
    const starts = c.routes.map((r, i) => { const s0 = r.line[0]; const [x, y] = pr(s0[0], s0[1]); const o = sel === i; return `<g transform="translate(${x.toFixed(1)} ${y.toFixed(1)})" data-jx="xroute" data-i="${i}" style="cursor:pointer" role="button" aria-label="路线 ${letter(i)}"><circle r="22" fill="transparent"/><circle r="${o ? 17 : 15}" fill="${o ? r.col : '#1A2550'}" stroke="${r.col}" stroke-width="2.5"/><text y="4.5" text-anchor="middle" font-size="13" font-weight="800" fill="${o ? '#101633' : r.col}">${letter(i)}</text></g>`; }).join('');
    return `<svg viewBox="0 0 ${W} ${H}" preserveAspectRatio="xMidYMid slice" aria-hidden="false">${lines}${trees}${starts}</svg>`;
  }
  const routeMeta = (r) => '走路 ' + r.km + ' 公里 · 约 ' + hm(r.mins) + ' · ' + r.stops.length + ' 棵树';
  const bookHtml = (c, got) => `<div class="jx-xbk" data-xbook${got == null ? ' hidden' : ''} role="dialog" aria-label="${esc(c.name)} · 圣诞树图鉴"><div class="jx-xbkp"><button class="x" data-jx="xbook-close" aria-label="关闭">${I('xmark', 14)}</button><span class="k">${esc(c.name)} · 圣诞树图鉴</span><span class="t">${got || 0} / ${c.trees.length} 棵已点亮</span><div class="jx-xbkg">${c.trees.map((t, i) => { const g = i < (got || 0); const img = XM_BOOK_IMG[t[0]]; return `<div class="jx-xbkc${g ? ' got' : ''}" role="button" aria-label="${esc(t[0])}，${g ? '已点亮' : t[2] ? '需购票' : '未点亮'}" data-toast="${esc(t[0])}"><i class="${img ? '' : 'jx-knit'}"${img ? ` style="background-image:url(${img})"` : ''}></i><b>${esc(t[0])}</b><span>${g ? '已点亮' : t[2] ? '需购票' : '未点亮'}</span></div>`; }).join('')}</div><div class="jx-xbkgo" role="button" data-jx="xbook-close">好</div></div></div>`;
  P.page({
    id: 'journey-xmas-city', title: '圣诞寻树', area: AREA, route: '/subpackageJourney/pages/xmas/city/index',
    states: ['normal', 'nomap', 'resume', 'picked', 'chosen', 'book', 'notfound'],
    refs: { normal: 'F318-xmas-city-map-normal', nomap: 'F318-xmas-city-map-normal' },
    nav: false,
    render: ({ state, params }) => {
      const c = xcity(params);
      if (c) JX.st.city = c.id;
      if (state === 'notfound' || !c) return `<div class="jx-xm jx-xcity">${xhd('')}<div style="padding-top:110px">${empty('empty', '没有这座城').replace('<b>', '<b style="color:#F4F6FC;font-size:14px">')}</div></div>`;
      const sel = state === 'picked' || state === 'chosen' ? Math.min(JX.st.sel || 0, c.routes.length - 1) : -1;
      let pane;
      if (sel < 0) {
        pane = `<div class="jx-xpane">${state === 'resume' ? `<div class="jx-xres"><div class="m"><span>上次走到</span><b>${esc(c.routes[0].n)} · 第二章</b></div><div class="jx-xback sm" role="button" aria-label="重新开始" data-state="normal">重新开始</div><div class="jx-xgo sm" role="button" aria-label="继续：${esc(c.routes[0].n)}" data-push="topic-detail">继续</div></div>` : ''}
          <div class="jx-xhead"><b>${esc(c.blurb)}</b><span>${esc(c.best)}</span></div>
          <div class="jx-xrs">${c.routes.map((r, i) => `<div class="jx-xr" style="--rc:${r.col}" role="button" aria-label="路线 ${letter(i)}：${esc(r.n)}" data-jx="xroute" data-i="${i}"><span class="i">${letter(i)}</span><div class="d"><b>${esc(r.n)}</b><span>${routeMeta(r)}${r.paid.length ? ' · 含 ' + r.paid.length + ' 处收费' : ''}</span><em>${esc(r.fit)}</em></div></div>`).join('')}</div>
          <div class="jx-xacts"><div class="jx-xbook" role="button" aria-label="图鉴，0 / ${c.trees.length} 棵已点亮" data-jx="xbook"><b>0 / ${c.trees.length}</b><span>图鉴</span></div><span class="jx-xhint">点地图上的路线，或下面的一条</span></div></div>`;
      } else {
        const r = c.routes[sel];
        const facts = [['故事约 ' + hm(r.story) + '，比走路长，可以坐下来听；中途可「今天先到这儿」，改天接着走']];
        if (r.rest) facts.push([r.rest + ' 处可以歇脚、上洗手间、暖和一下']);
        if (c.best) facts.push(['建议：' + c.best]);
        if (r.paid.length) facts.push(['收费：' + r.paid.join('；'), 1]);
        if (r.old) facts.push([r.old + ' 处是往年信息，以现场为准']);
        if (r.cold) facts.push([r.cold]);
        pane = `<div class="jx-xpane jx-xdet" style="--rc:${r.col}"><div class="jx-xdh"><span class="i">${letter(sel)}</span><div class="d"><b>${esc(r.n)}</b><span>${routeMeta(r)}</span></div></div>
          <span class="jx-xfrom">从 ${esc(r.from)} 出发${r.how ? ' · ' + esc(r.how) : ''}</span>
          <div class="jx-xfacts">${facts.map((f) => `<span class="${f[1] ? 'paid' : ''}">${esc(f[0])}</span>`).join('')}</div>
          <div class="jx-xstops">${r.stops.map((ti, k) => { const t = c.trees[ti]; return `<div class="jx-xstop"><span class="n">${k + 1}</span>${k < r.stops.length - 1 ? '<span class="ln"></span>' : ''}<b>${esc(t[0])}</b><span>${esc(String(t[1]).slice(0, 20))}${t[2] ? ' · 需购票' : ''}</span></div>`; }).join('')}</div>
          <div class="jx-xacts" style="margin-top:0"><div class="jx-xback" role="button" aria-label="返回，看整座城的路线" data-state="normal">返回</div><div class="jx-xgo" style="align-self:center" role="button" aria-label="选择这条路线：${esc(r.n)}" data-state="chosen">选择这条路线</div></div></div>`;
      }
      const nomap = state === 'nomap';
      const flip = state === 'chosen' ? `<div class="jx-xflip" role="button" aria-label="出发" data-push="topic-detail"><div class="p"><div class="kn jx-knit"></div><div class="t"><b>圣诞颂歌</b><span>${esc(c.name)} · ${esc(c.routes[sel].n)}</span></div><div class="go">出发</div></div></div>` : '';
      return `<div class="jx-xm jx-xcity"><div class="jx-xmap" aria-label="${esc(c.name)} · 圣诞寻树地图，点起点字母或路线选择">${nomap ? '' : xmMap(c, sel, sel < 0 ? 320 : 420)}</div>${nomap ? '<div class="jx-xnomap">地图加载失败，仍可直接选路线出发</div>' : ''}<div class="jx-xtop" aria-hidden="true"></div>${xhd(c.name + ' · 圣诞寻树')}<div class="jx-xsheet">${pane}</div>${bookHtml(c, state === 'book' ? 0 : null)}${flip}</div>`;
    },
  });
  JX.act('xroute', (t) => { JX.st.sel = +t.dataset.i || 0; P.nav.setState('picked'); });
  JX.act('xtree', (t) => {
    const c = XM.find((x) => x.id === JX.st.city) || XM[0];
    const ti = +t.dataset.t; const k = c.routes.findIndex((r) => r.stops.indexOf(ti) >= 0);
    if (k >= 0) { JX.st.sel = k; P.nav.setState('picked'); }
    P.toast(c.trees[ti][0]);
  });
  JX.act('xbook', (t) => { const b = t.closest('.jx-xcity').querySelector('[data-xbook]'); if (b) b.hidden = false; });
  JX.act('xbook-close', (t) => { const b = t.closest('[data-xbook]'); if (b) b.hidden = true; });

  /* gameplay/xmas.js registered the same two routes under ids xmas-intro / xmas-hunt (home feed, theme picker and
     zz-seal link to those ids). They now show exactly the pages above. */
  [['xmas-intro', 'journey-xmas'], ['xmas-hunt', 'journey-xmas-city']].forEach(([alias, src]) => {
    const a = P.pages[alias], s = P.pages[src]; if (!a || !s) return;
    ['states', 'refs', 'nav', 'render', 'sheets', 'title', 'route'].forEach((k) => { a[k] = s[k]; });
    a.bind = s.bind;
  });
})(window.Proto);
