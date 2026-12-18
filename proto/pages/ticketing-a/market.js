/* ticketing-a: 通行证 market (/subpackageMember/market/*) and the key reveal (/subpackagePass/reveal), rebuilt 1:1 from
   the mini-program (passes / pass / gift / membership / library wxml+wxss, refs F304–F308, F314). Copy follows
   market-view.js / platform-pass.js / product-order.js; the reveal plays the mini-program's baked key frames.
   market-pass-order (/subpackageMember/market/pass-order) is owned by another lane and left as it was. */
(function (P) {
  'use strict';
  const A = P.ticketingA;
  const { ui, esc } = P;
  const I = P.icon;
  const on = A.on;
  const M = (A.market = { plan: 'MONTH', agreed: false, forGift: false, kind: 0, active: false });

  /* products as the server-side catalogue shows them (ref F304: kind 'city', price text without ¥) */
  const products = [
    { id: 'm1', kind: 'city', city: '上海', name: '河畔咖啡', validity: '城市探索', cover: 3, seats: '城市探索', price: '69.00', cash: '69', points: 690, topics: ['外滩夜行档案', '苏州河胶片计划', '街头寻味猎人'], gift: true },
  ];
  A.marketProducts = products;
  const prod = (id) => products.find((p) => p.id === id) || products[0];

  const css = `
.mk{min-height:calc(100% - 106px);background:#000;color:#F8F8F8;display:flex;flex-direction:column}
.mk-pt{margin:24px 16px 8px;font:800 29px/1.22 var(--sysd)}
.mk-body{flex:1;display:flex;flex-direction:column;gap:12px;padding:0 16px 32px}
.mk-tap{cursor:pointer;transition:opacity .15s,transform .15s}.mk-tap:active{opacity:.92;transform:scale(.97)}
.mk .cyt-chip{display:flex;gap:8px;background:none;padding:7px 0;margin:0;border-radius:0}
.mk .cyt-chip .thumb{display:none}
.mk .cyt-chip button{flex:none;height:auto;padding:7px 14px;border-radius:999px;background:#1C1C1E;color:#F8F8F8;font:400 12px/1.4 var(--sys)}
.mk .cyt-chip button.sel{background:#F8F8F8;color:#0A0A0A;font-weight:500}
.mk-card{display:flex;flex-direction:column;gap:6px;padding:16px;background:#0A0A0B;border:.5px solid rgba(255,255,255,.08);border-radius:16px}
.mk-card .hd{display:flex;gap:8px;font-size:12px;color:#C7C7C7}
.mk-card .nm{font-size:17px;font-weight:700}
.mk-card .mmt{font-size:12px;color:#C7C7C7}
.mk-card .ft{display:flex;justify-content:space-between;align-items:baseline;gap:12px;margin-top:4px;font-size:12px;color:#C7C7C7}
.mk-card .ft b{font-size:14px;font-weight:700;color:#F8F8F8;font-variant-numeric:tabular-nums}
.mk-group{background:#0A0A0B;border:.5px solid rgba(255,255,255,.08);border-radius:16px;overflow:hidden}
.mk-gt{display:block;margin-top:8px;font-size:12px;font-weight:700;color:#C7C7C7}
.mk-row{display:flex;align-items:flex-start;gap:12px;min-height:44px;box-sizing:border-box;padding:12px 16px;border-bottom:.5px solid rgba(255,255,255,.08)}
.mk-row:last-child{border-bottom:0}
.mk-row .m{flex:1;min-width:0;display:flex;flex-direction:column;gap:2px}
.mk-row .sd{flex:none;display:flex;flex-direction:column;align-items:flex-end;gap:2px}
.mk-row .t{font-size:14px}.mk-row .s{font-size:12px;color:#C7C7C7;font-variant-numeric:tabular-nums}.mk-row .a{font-size:14px;font-weight:700;font-variant-numeric:tabular-nums}
.mk-row.go{margin-top:16px;border-radius:14px;background:rgba(255,255,255,.07);border:0;align-items:center}
.mk-row.go svg{color:#A8A8A8}
.mk-bal{display:flex;align-items:center;justify-content:space-between;gap:12px;padding:16px;background:#0A0A0B;border:.5px solid rgba(255,255,255,.08);border-radius:16px}
.mk-bal .k{display:block;font-size:12px;color:#C7C7C7}.mk-bal .v{display:block;margin-top:2px;font:800 28px var(--sysd);font-variant-numeric:tabular-nums}
.mk-bal .go{display:flex;align-items:center;gap:2px;min-height:44px;font-size:12px;color:#C7C7C7}
.mk-member{display:flex;align-items:center;gap:12px;min-height:60px;margin-bottom:16px;padding:0 16px;border-radius:16px;color:#FFF4EA;background:radial-gradient(ellipse 120% 160% at 0% 0%,#B8431A 0%,#3B1708 60%,#0B0908 100%)}
.mk-member .t{flex:1;font-size:17px;font-weight:800}.mk-member .s{font-size:12px;color:rgba(255,244,234,.75)}
.mk-sk{display:flex;flex-direction:column;gap:0}
.mk-sk .r{display:flex;align-items:center;gap:12px;padding:12px 0}
.mk-sk .av{width:44px;height:44px;border-radius:50%}
.mk-sk .cv{height:160px;border-radius:12px;margin-bottom:12px}
.mk-sk .ln{height:14px;border-radius:7px;margin-top:8px}
.mk-sk .av,.mk-sk .ln,.mk-sk .cv{background:linear-gradient(90deg,#191919,#242424,#191919);background-size:400% 100%;animation:mkSk 1.4s ease infinite}
@keyframes mkSk{0%{background-position:100% 0}100%{background-position:-100% 0}}
.mk-st{flex:1;display:flex;flex-direction:column;align-items:center;text-align:center;padding:24px 16px}
.mk-st .art{position:relative;width:240px;height:231px;margin-bottom:12px}
.mk-st .art img{position:absolute}
.mk-st .art .bg{left:0;top:0;width:100%;height:100%}.mk-st .art .fg{left:21.17%;top:14%;width:57.8%;height:72%}
.mk-st .gl{width:60px;height:60px;display:grid;place-items:center;color:#C7C7C7;margin:8px 0 22px}
.mk-st b{font-size:18px;font-weight:600;color:#F8F8F8}
.mk-st p{margin:8px 0 0;font-size:14px;color:#C7C7C7}
.mk-st .mcta{margin-top:12px;height:44px;padding:0 24px;border-radius:999px;background:#F8F8F8;color:#0A0A0A;font:600 12px var(--sys);border:0;cursor:pointer}
.mk-st.center{justify-content:center;padding-bottom:120px}
/* pass detail */
.mp-body{display:flex;flex-direction:column;gap:12px;padding:0 16px 190px}
.mp-sec{margin-top:8px;font-size:12px;font-weight:700;color:#C7C7C7}
.mp-row{display:flex;justify-content:space-between;align-items:center;gap:12px;min-height:44px;box-sizing:border-box;padding:12px 16px;border-bottom:.5px solid rgba(255,255,255,.08);font-size:14px}
.mp-row:last-child{border-bottom:0}
.mp-row .k{color:#C7C7C7;flex:none}.mp-row .k.main{color:#F8F8F8;flex:1;min-width:0}
.mp-row .v{text-align:right;min-width:0}.mp-row .v.strong{font-weight:700;font-variant-numeric:tabular-nums}
.mp-row.off .v{color:#C7C7C7;font-weight:500}
.mp-row .kk{display:flex;flex-direction:column;gap:2px}.mp-row .note{font-size:12px;color:#C7C7C7}
.mp-hero{padding:16px 0 32px}
.mp-bar{position:sticky;bottom:0;z-index:15;display:flex;flex-direction:column;gap:8px;padding:12px 16px 34px;background:#000;border-top:.5px solid rgba(255,255,255,.08);margin-top:auto}
.mp-bar .reason{min-height:44px;display:flex;align-items:center;justify-content:center;font-size:14px;color:#C7C7C7}
.mp-bar .note{font-size:12px;color:#C7C7C7;text-align:center}
.mk-btn{display:flex;align-items:center;justify-content:center;gap:6px;width:100%;min-height:44px;border-radius:12px;border:0;font:600 14px var(--sys);cursor:pointer;background:#F8F8F8;color:#0A0A0A;transition:transform .18s var(--spring)}
.mk-btn:active{transform:scale(.97)}
.mk-btn.msec{background:#2A2A2C;color:#F8F8F8}
.mk-btn.dis{background:rgba(255,255,255,.04);color:#9E9E9E;pointer-events:none}
.mk-btn.busy::before{content:"";width:16px;height:16px;border-radius:50%;border:2px solid currentColor;border-right-color:transparent;animation:spin .8s linear infinite}
.mk-ie{display:flex;align-items:center;gap:12px;min-height:44px;padding:8px 12px;border-radius:12px;background:rgba(76,134,255,.14)}
.mk-ie .ic{color:#4C86FF;flex:none;display:grid;place-items:center;width:24px;height:24px}.mk-ie b{font-size:14px;font-weight:600}
/* cy-pass-object (assembled) */
.po{position:relative;width:210px;height:126px;margin:0 auto}
.po .glow{position:absolute;left:-45px;right:-45px;top:-20px;bottom:-60px;border-radius:50%;opacity:0;background:radial-gradient(closest-side,rgba(234,108,32,.55),rgba(234,108,32,0));transition:opacity .9s ease .3s}
.po .tilt{position:absolute;inset:0;transform-style:preserve-3d;transform:perspective(700px) rotateY(28deg) rotateX(-6deg) scale(.86);transition:transform 1.1s cubic-bezier(.2,1.25,.4,1)}
.po .p{position:absolute;opacity:.5;transition:transform .9s cubic-bezier(.2,1.25,.4,1),opacity .5s ease}
.po .edge{left:5px;top:7px;width:210px;height:126px;border-radius:14px;background:#5A3606;opacity:0;transform:translate(-75px,-60px) rotate(-24deg) scale(.7)}
.po .body{left:0;top:0;width:150px;height:126px;border-radius:14px 4px 4px 14px;overflow:hidden;background:linear-gradient(135deg,#96610A 0%,#FFCB3C 32%,#FFF1B8 46%,#FFCB3C 60%,#96610A 100%);transform:translate(-80px,-70px) rotate(-24deg) scale(.7)}
.po .stub{left:152px;top:0;width:58px;height:126px;border-radius:4px 14px 14px 4px;overflow:hidden;background:linear-gradient(160deg,#FFCB3C 0%,#FFF1B8 40%,#96610A 100%);transform:translate(100px,80px) rotate(38deg) scale(.7);transition-delay:.08s}
.po .perf{left:148px;top:9px;width:8px;height:108px;background:radial-gradient(circle,#5A3606 2px,rgba(0,0,0,0) 2.5px) 0 0/8px 9px repeat-y;transform:translate(20px,-110px) rotate(90deg);transition-delay:.16s}
.po .seal{left:33px;top:23px;width:68px;height:68px;border-radius:50%;background:radial-gradient(circle at 35% 30%,#FFF1B8,#FFCB3C 45%,#96610A 100%);box-shadow:inset 0 0 0 3px #96610A,0 3px 7px rgba(0,0,0,.35);transform:translate(95px,-95px) rotate(-120deg) scale(.5);transition-delay:.24s}
.po .ring{position:absolute;inset:7px;border-radius:50%;box-shadow:inset 0 0 0 1.5px #5A3606;opacity:.6}
.po .mark{position:absolute;left:17px;top:17px;width:34px;height:34px;display:grid;place-items:center;font:900 20px var(--sysd);color:#121213}
.po .face{position:absolute;left:15px;right:12px;bottom:11px;font-size:13px;font-weight:700;letter-spacing:2px;color:#5A3606;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.po .bars{position:absolute;left:14px;right:14px;top:18px;bottom:18px;display:flex;flex-direction:column;justify-content:space-between}
.po .bars i{height:3px;border-radius:2px;background:#5A3606;opacity:.35}
.po.on .glow{opacity:.7}
.po.on .tilt{transform:perspective(700px) rotateX(12deg) rotateY(-18deg) rotateZ(-4deg)}
.po.on .p{transform:none;opacity:1}
/* cy-pass-unlock */
.pu{position:absolute;inset:0;z-index:40;background:#000;color:#F8F8F8;overflow:hidden;opacity:0;transition:opacity .35s ease}
.pu.on{opacity:1}
.pu .warm{position:absolute;left:-10%;right:-10%;bottom:0;height:72%;background:linear-gradient(180deg,rgba(0,0,0,0) 0%,rgba(110,36,8,.6) 42%,rgba(214,84,20,.92) 82%,rgba(240,120,40,1) 100%);transform:translateY(46%);transition:transform 1.1s cubic-bezier(.2,.8,.2,1)}
.pu.on .warm{transform:translateY(14%)}.pu.on.s1 .warm{transform:translateY(8%)}
.pu .skip{position:absolute;right:12px;top:106px;min-width:44px;min-height:44px;padding:0 8px;background:none;border:0;color:rgba(255,255,255,.78);font-size:14px;cursor:pointer}
.pu .stage{position:absolute;left:0;right:0;top:166px;height:300px;display:flex;flex-direction:column;align-items:center;justify-content:center}
.pu .obj{transform:scale(1.18)}.pu .mini{transform:scale(.62);margin:-24px 0 -20px}
.pu .rows{width:310px;display:flex;flex-direction:column}
.pu .rw{display:flex;align-items:center;gap:10px;min-height:44px;opacity:.55;transform:translateY(8px);transition:opacity .4s ease,transform .5s cubic-bezier(.2,1.2,.4,1)}
.pu .rw.hit{opacity:1;transform:none}
.pu .bx{flex:none;width:18px;height:18px;border-radius:5px;box-shadow:inset 0 0 0 1.5px rgba(255,255,255,.78);display:grid;place-items:center;color:#121213}
.pu .rw.hit .bx{background:#FFCB3C;box-shadow:inset 0 0 0 1.5px #FFCB3C}
.pu .rt{flex:1;min-width:0;font-size:14px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.pu .coin{flex:none;font-size:12px;font-weight:700;color:#FFCB3C;opacity:0;transform:translateY(9px) scale(.5);transition:opacity .3s ease .12s,transform .45s cubic-bezier(.2,1.2,.4,1) .12s}
.pu .rw.hit .coin{opacity:1;transform:none}
.pu .txt{position:absolute;left:24px;right:24px;bottom:184px;display:flex;flex-direction:column;align-items:center;gap:6px;text-align:center}
.pu .eb{font-size:12px;font-weight:700;letter-spacing:4px;color:rgba(255,255,255,.78)}
.pu .h{font:700 26px/1.25 var(--sysd)}.pu .ln{font-size:14px;color:rgba(255,255,255,.78)}
.pu .foot{position:absolute;left:24px;right:24px;bottom:58px;display:flex;flex-direction:column;align-items:center;gap:18px}
.pu .pdots{display:flex;gap:6px}.pu .pdots i{width:6px;height:6px;border-radius:3px;background:rgba(255,255,255,.4);transition:transform .3s,background-color .3s}.pu .pdots i.cur{background:#F8F8F8;transform:scaleX(2.2)}
.pu .btn2{width:100%;min-height:48px;border-radius:999px;background:#F8F8F8;color:#000;border:0;font:700 14px var(--sys);cursor:pointer}
/* gift */
.gf{flex:1;display:flex;flex-direction:column}
.gf-hero{flex:1;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:16px;padding:0 16px 120px;text-align:center}
.gf-hero .bd{position:relative;width:88px;height:88px;border-radius:50%;display:grid;place-items:center;background:rgba(248,248,248,.12);color:#F8F8F8;animation:taPop .48s cubic-bezier(.3,1.3,.5,1)}
.gf-hero .bd::after{content:"";position:absolute;inset:0;border-radius:50%;border:1.5px solid #F8F8F8;opacity:0;animation:gfGlow 2.4s ease-out infinite}
@keyframes gfGlow{0%{opacity:.6;transform:scale(.9)}70%,100%{opacity:0;transform:scale(1.3)}}
.gf-hero.off .bd{background:#1C1C1E;color:#C7C7C7}.gf-hero.done .bd{background:rgba(34,197,94,.14);color:#22C55E}
.gf-hero.off .bd::after,.gf-hero.done .bd::after,.gf-hero.code .bd::after{display:none}
.gf-hero b{font-size:18px;font-weight:700}
.gf-bar{position:sticky;bottom:0;display:flex;flex-direction:column;gap:8px;padding:12px 16px 34px;background:#000}
.gf-bar .note{font-size:12px;color:#C7C7C7;text-align:center}
.gf-bar input{height:48px;padding:0 16px;border-radius:14px;background:#1C1C1E;color:#F8F8F8;border:0;outline:0;font:14px var(--sys)}
.gf-bar input::placeholder{color:#9E9E9E}
/* membership */
.pp-body{display:flex;flex-direction:column;gap:10px;padding:8px 16px 0}
.pp-card{padding:20px 20px 18px;border-radius:20px;background:#0A0A0B;border:1px solid rgba(255,255,255,.08)}
.pp-card .top{display:flex;align-items:center;justify-content:space-between}
.pp-card .eb{font-size:12px;font-weight:600;letter-spacing:.2em;color:#C7C7C7}
.pp-card .h{display:block;margin-top:8px;font:700 28px/1.1 var(--sysd)}
.pp-card .k{display:block;margin-top:8px;font-size:12px;color:#C7C7C7;font-variant-numeric:tabular-nums}
.pp-card .tags{display:flex;flex-wrap:wrap;gap:6px;margin-top:10px}.pp-card .tags span{padding:2px 8px;border-radius:999px;background:#2A2A2C;font-size:12px;font-weight:600}
.pp-card .ticketing-a-gk{width:92px;height:92px;margin:0 -10px -10px 0}
.pp-card .prog{margin-top:14px}.pp-card .bar{height:4px;border-radius:999px;background:rgba(255,255,255,.08);overflow:hidden}.pp-card .bar i{display:block;height:100%;border-radius:999px;background:#F8F8F8}
.pp-card .prog span{display:block;margin-top:6px;font-size:12px;color:#C7C7C7}
.pp-list{border-radius:20px;background:#0A0A0B;border:1px solid rgba(255,255,255,.08);overflow:hidden}
.pp-row{display:flex;align-items:center;gap:12px;min-height:44px;padding:12px 14px;color:#A8A8A8}
.pp-row+.pp-row{border-top:1px solid rgba(255,255,255,.08)}
.pp-row .ic{flex:none;width:40px;height:40px;display:grid;place-items:center}.pp-row .ic img{width:36px;height:36px}
.pp-row .m{flex:1;min-width:0;display:flex;flex-direction:column;gap:4px}
.pp-row .t{font-size:16px;font-weight:600;color:#F8F8F8}.pp-row .s{font-size:12px;color:#C7C7C7}
.pp-plans{display:flex;gap:10px;margin-top:10px}
.pp-plan{position:relative;flex:1;min-height:44px;padding:14px;border-radius:20px;background:#0A0A0B;border:1.5px solid rgba(255,255,255,.08);cursor:pointer;transition:border-color .2s ease}
.pp-plan.on{border-color:#F8F8F8}
.pp-plan b{display:block;font-size:22px;font-weight:800}.pp-plan span{display:block;margin-top:2px;font-size:12px;color:#C7C7C7}
.pp-pad{height:190px}
.pp-foot{position:sticky;bottom:0;z-index:15;padding:14px 20px 34px;background:linear-gradient(180deg,transparent,#000 55%);margin-top:auto}
.pp-agree{display:flex;align-items:flex-start;gap:6px;margin-bottom:8px;font-size:12px;line-height:1.6;color:#F8F8F8;cursor:pointer;background:none;border:0;padding:0;text-align:left}
.pp-agree .ck{flex:none;width:18px;height:18px;border-radius:50%;border:1.5px solid #A8A8A8;box-sizing:border-box;display:grid;place-items:center;margin-top:1px}
.pp-agree .ck.on{background:#22C55E;border-color:#22C55E;color:#fff}
.pp-agree.alert .ck{border-color:#E5484D;animation:taShake .4s}
.pp-pill{height:52px;border-radius:999px;background:#F8F8F8;color:#000;display:flex;align-items:center;justify-content:center;font:600 16px var(--sys);cursor:pointer;border:0;width:100%}
.pp-pill.off{opacity:.45}
/* library */
.lb-kinds{display:flex;gap:8px;padding:4px 16px 14px;background:none;margin:0;border-radius:0}
.lb-kinds .thumb{display:none}
.lb-kinds button{flex:none;min-height:32px;height:32px;padding:0 14px;border-radius:999px;background:rgba(255,255,255,.07);color:#C7C7C7;font:600 12px var(--sys)}
.lb-kinds button.sel{background:#F8F8F8;color:#000}
.lb-list{display:flex;flex-direction:column;gap:12px;padding:0 16px 20px}
.lb-card{position:relative;display:flex;flex-direction:column;box-sizing:border-box;min-height:214px;padding:14px 12px;gap:6px;overflow:hidden;border-radius:22px;color:#fff;background:#30383d;cursor:pointer;transition:opacity .15s}
.lb-card:active{opacity:.88}
.lb-card>img.cv,.lb-card .gr{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;border-radius:inherit;pointer-events:none}
.lb-card .gr{background:linear-gradient(180deg,rgba(0,0,0,.24) 0%,rgba(0,0,0,.14) 32%,rgba(0,0,0,.7) 60%,rgba(0,0,0,.94) 100%)}
.lb-card .tp,.lb-card .bd{position:relative}
.lb-card .tp{display:flex;align-items:center;gap:6px;min-height:28px}
.lb-card .lg{display:grid;place-items:center;width:28px;height:28px;border-radius:7px;background:#fff;color:#111;font-size:12px;font-weight:900}
.lb-card .free{padding:3px 7px;border-radius:12px;background:#CDFF71;color:#121213;font-size:12px;font-weight:800;line-height:14px}
.lb-card .city{margin-left:auto;display:flex;align-items:center;gap:4px;font-size:12px;line-height:15px;color:rgba(255,255,255,.9)}
.lb-card .sp{flex:1;min-height:1px}
.lb-card .bd{display:flex;flex-direction:column;gap:4px}
.lb-card .nm{font-size:18px;font-weight:700;line-height:25px}
.lb-card .dt{font-size:12px;line-height:15px;color:rgba(255,255,255,.84)}
.lb-card .bt{display:flex;align-items:flex-end;gap:8px;min-height:12px}
.lb-card .tags{display:flex;flex:1;flex-wrap:wrap;gap:6px;min-width:0}
.lb-card .tags span{padding:3px 7px;border-radius:12px;background:rgba(255,255,255,.12);color:rgba(255,255,255,.82);font-size:12px;line-height:14px}
.lb-card .ar{margin-left:auto;color:#fff;opacity:.9}
`;
  if (!document.getElementById('mk-style')) { const st = document.createElement('style'); st.id = 'mk-style'; st.textContent = css; document.head.appendChild(st); }

  const chevR = (n) => `<svg width="${n || 14}" height="${n || 14}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M9 5l7 7-7 7"/></svg>`;
  const tick = (n) => `<svg width="${n}" height="${n}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5 12.5l4.5 4.5L19 7.5"/></svg>`;
  const black = (root) => { root.style.background = '#000'; };
  /* cy-empty / cy-error (fill, lg) */
  const emptyArt = (title, cta) => `<div class="mk-st"><div class="art" aria-hidden="true"><img class="bg" src="assets/xcx/empty_state_bg.svg" alt=""><img class="fg" src="assets/xcx/empty_state_figure.svg" alt=""></div><b>${esc(title)}</b>${cta || ''}</div>`;
  const emptyGlyph = (glyph, title, cta) => `<div class="mk-st"><span class="gl">${I(glyph, 24)}</span><b>${esc(title)}</b>${cta || ''}</div>`;
  const errorBox = (title, label, act) => `<div class="mk-st" role="alert"><b>${esc(title)}</b><button class="mcta"${act}>${esc(label)}</button></div>`;
  const skList = (n) => `<div class="mk-sk" role="status" aria-label="加载中">${Array.from({ length: n }, () => '<div class="r"><span class="av"></span><div style="flex:1"><div class="ln" style="width:60%;margin-top:0"></div><div class="ln" style="width:35%"></div></div></div>').join('')}</div>`;
  const skCards = (n) => `<div class="mk-sk" style="padding:12px 16px" role="status" aria-label="加载中">${Array.from({ length: n }, () => '<div style="margin-bottom:16px"><div class="cv"></div><div class="ln" style="width:60%"></div><div class="ln" style="width:35%"></div></div>').join('')}</div>`;
  const passObject = (face) => `<div class="po" aria-hidden="true"><div class="glow"></div><div class="tilt"><div class="p edge"></div><div class="p body"><span class="face">${esc(face || '')}</span></div><div class="p stub"><div class="bars">${'<i></i>'.repeat(6)}</div></div><div class="p perf"></div><div class="p seal"><div class="ring"></div><span class="mark">城</span></div></div></div>`;
  const assemble = (root) => setTimeout(() => root.querySelectorAll('.po').forEach((p) => p.classList.add('on')), 80);

  /* ====================== 通行证 (市场首页) ====================== */
  P.page({
    id: 'market', title: '通行证', area: '票务 · 通行证', route: '/subpackageMember/market/passes/index',
    states: ['normal', 'member', 'orders', 'gifts', 'loading', 'error', 'empty', 'signed-out'],
    refs: { normal: 'F304-market-passes-normal' },
    large: false,
    nav: { title: '' },
    render: ({ state }) => {
      const tab = state === 'orders' ? 1 : state === 'gifts' ? 2 : 0;
      const member = state === 'member';
      const bal = member ? `<div class="mk-bal mk-tap"${on({ push: 'points-history' })} role="button" aria-label="积分 ${A.points}，查看积分记录"><div><span class="k">积分</span><span class="v">${A.points}</span></div><span class="go">积分记录${chevR(14)}</span></div>` : '';
      const body = (pane) => {
        if (state === 'loading') return skList(3);
        if (state === 'error') return errorBox('加载失败', '重试', on({ busy: '', 'busy-then': { state: 'normal' } }));
        const none = state === 'empty' || state === 'signed-out';
        if (pane === 0) {
          const mem = member ? `<div class="mk-member mk-tap"${on({ push: 'market-membership', pstate: 'open' })} role="button" aria-label="通行证 12 个主题全部可玩"><span class="t">通行证</span><span class="s">12 个主题全部可玩</span>${chevR(14)}</div>` : '';
          if (none) return emptyArt('暂无在售通行证');
          return `${mem}${products.map((p) => `<div class="mk-card mk-tap"${on({ push: 'market-pass', params: { id: p.id } })} role="button" aria-label="${esc(p.name)}"><div class="hd"><span>${esc(p.kind)}</span><span>${esc(p.city)}</span></div><span class="nm">${esc(p.name)}</span><span class="mmt">${esc(p.validity)}</span><div class="ft"><span>含 ${p.cover} 个作品${p.seats ? ' · ' + esc(p.seats) : ''}</span><b>${esc(p.price)}</b></div></div>`).join('')}
            ${member ? `<div class="mk-row go mk-tap"${on({ push: 'market-library' })} role="button" aria-label="进入游戏主题库"><div class="m"><span class="t">游戏主题库</span></div>${chevR(14)}</div><div class="mk-row go mk-tap" style="margin-top:0"${on({ push: 'market-gift', params: { mode: 'code' }, pstate: 'code' })} role="button" aria-label="兑换码"><div class="m"><span class="t">兑换码</span></div>${chevR(14)}</div>` : ''}`;
        }
        if (pane === 1) {
          if (none) return emptyArt('还没有通行证订单');
          return `<div class="mk-group">${[['河畔咖啡', '已购买', '¥69.00', '2026.12.02', 'normal'], ['城瘾30天通行证', '待支付', '¥19.90', '2026.12.10', 'pending'], ['外滩夜行档案', '退款审核中', '¥39.00', '2026.11.28', 'refunding']].map(([n, s, amt, t, st]) => `<div class="mk-row mk-tap"${on({ push: 'market-pass-order', params: { no: st }, pstate: st })} role="button" aria-label="${n} ${s}"><div class="m"><span class="t">${n}</span><span class="s">${s}</span></div><div class="sd"><span class="a">${amt}</span><span class="s">${t}</span></div></div>`).join('')}</div>`;
        }
        if (none) return emptyArt('还没有礼品记录');
        return `<span class="mk-gt">我送出的</span><div class="mk-group"><div class="mk-row"><div class="m"><span class="t">河畔咖啡</span><span class="s">待领取</span><span class="s">2026.12.16 前领取</span></div><span class="s">2026.12.09</span></div></div>
          <span class="mk-gt">我领取的</span><div class="mk-group"><div class="mk-row"><div class="m"><span class="t">河畔咖啡</span><span class="s">已领取</span></div><span class="s">2026.11.11</span></div></div>`;
      };
      return `<div class="mk"><div class="mk-pt">通行证</div><div class="mk-body">${bal}${ui.seg(['可购买', '我的订单', '礼品'], tab, 'mkt', 'chip')}${[0, 1, 2].map((i) => ui.pane('mkt', i, `<div style="display:flex;flex-direction:column;gap:12px">${body(i)}</div>`, tab)).join('')}</div></div>`;
    },
    bind: black,
  });

  /* ====================== 通行证详情 ====================== */
  function passBar(state, p) {
    if (state === 'signed-out') return `<button class="mk-btn"${on({ push: 'login' })}>购买</button>`;
    if (state === 'checkout') return `<button class="mk-btn"${on({ push: 'checkout' })}>去报名</button>`;
    if (state === 'unavailable') return '<div class="reason">商品当前未在售</div>';
    if (state === 'requote') return `<div class="reason">报价暂不可用</div><button class="mk-btn" data-busy data-busy-then='{"state":"normal"}'>重试</button>`;
    const err = state === 'buy-error' ? `<div class="mk-ie" role="alert"><span class="ic">${I('info', 18)}</span><b>积分不足</b></div>` : '';
    const cashOff = state === 'cash-off';
    return `${err}${cashOff ? '<div class="reason" style="min-height:0">现金支付暂未开通</div>' : ''}<button class="mk-btn" data-ta="pass-buy" data-ta-mode="points" data-ta-id="${p.id}">${p.points} 积分兑换</button>${cashOff ? '' : `<button class="mk-btn msec" data-ta="pass-buy" data-ta-mode="cash" data-ta-id="${p.id}">支付 ¥${esc(p.price)}</button>`}`;
  }
  P.page({
    id: 'market-pass', title: '通行证详情', area: '票务 · 通行证', route: '/subpackageMember/market/pass/index',
    states: ['normal', 'gift', 'cash-off', 'buy-error', 'signed-out', 'unavailable', 'requote', 'checkout', 'loading', 'error', 'missing-param'],
    refs: { 'missing-param': 'F305-market-pass-missing-param' },
    large: false,
    nav: { title: '' },
    sheets: {
      giftDone: () => `<h4>礼品已买好</h4><div class="ticketing-a-sheet"><div style="padding:16px 0;font-size:14px;color:#C7C7C7;text-align:center">领取前你和好友都不能游玩</div><button class="mk-btn" style="border-radius:999px" data-sheet="share">发给好友</button></div>`,
    },
    render: ({ state, params }) => {
      if (state === 'loading') return `<div class="mk">${skCards(2)}</div>`;
      if (state === 'error') return `<div class="mk">${errorBox('加载失败', '重试', on({ busy: '', 'busy-then': { state: 'normal' } }))}</div>`;
      if (state === 'missing-param') return `<div class="mk">${errorBox('商品不存在或已下架', '返回', ' data-back')}</div>`;
      const p = prod(params.id);
      M.forGift = state === 'gift';
      const gift = M.forGift;
      const sum = state === 'signed-out' || state === 'unavailable' || state === 'checkout' ? (p.price ? [['价格', '¥' + p.price, '']] : [])
        : [['现金', '¥' + p.price, state === 'cash-off' ? '现金支付暂未开通' : ''], ['积分兑换', p.points + ' 积分', '']];
      return `<div class="mk"><div class="mk-pt">${esc(p.name)}</div><div class="mp-body">
        <div class="mp-hero">${passObject(p.city)}</div>
        <div class="mk-group"><div class="mp-row"><span class="k">类型</span><span class="v">${esc(p.kind)}</span></div><div class="mp-row"><span class="k">城市</span><span class="v">${esc(p.city)}</span></div><div class="mp-row"><span class="k">有效期</span><span class="v">${esc(p.validity)}</span></div>${p.seats ? `<div class="mp-row"><span class="k">包含人数</span><span class="v">${esc(p.seats)}</span></div>` : ''}${gift || !p.seats ? `<div class="mp-row"><span class="k">使用人</span><span class="v">${gift ? '领取礼品的好友' : '你本人'}</span></div>` : ''}</div>
        <span class="mp-sec">可游玩作品</span>
        <div class="mk-group">${p.topics.map((t) => `<div class="mp-row"><span class="k main">${esc(t)}</span></div>`).join('')}</div>
        ${p.gift ? `<div style="margin-top:8px">${ui.seg(['自己用', '送给好友'], gift ? 1 : 0, null, 'chip').replace('data-seg', 'data-seg data-ta-seg="gift"')}</div>` : ''}
        ${sum.length ? `<span class="mp-sec">结算</span><div class="mk-group">${sum.map(([k, v, note]) => `<div class="mp-row${note ? ' off' : ''}"><div class="kk"><span class="k">${k}</span>${note ? `<span class="note">${note}</span>` : ''}</div><span class="v strong">${v}</span></div>`).join('')}</div>` : ''}
      </div><div class="mp-bar">${passBar(state, p)}</div></div>`;
    },
    bind: (root) => {
      black(root); assemble(root);
      const seg = root.querySelector('[data-ta-seg="gift"]');
      if (seg) seg.addEventListener('click', (e) => { const b = e.target.closest('button'); if (!b) return; M.forGift = b.dataset.p === '1'; setTimeout(() => A.flowState(M.forGift ? 'gift' : 'normal'), 200); });
    },
  });
  function unlockOverlay(root, p) {
    const steps = [{ eb: '已到账', h: p.name, ln: [p.kind, p.city].filter(Boolean).join(' · '), key: 'pass' }, { eb: '可玩主题', h: p.topics.length + ' 个主题', key: 'themes' }];
    let i = 0;
    const box = document.createElement('div');
    box.className = 'pu'; box.setAttribute('role', 'dialog');
    box.style.top = root.scrollTop + 'px';
    const draw = () => {
      const s = steps[i];
      const last = i === steps.length - 1;
      box.classList.toggle('s1', i > 0);
      box.innerHTML = `<div class="warm"></div>${last ? '' : '<button class="skip" data-pu="skip" aria-label="跳过">跳过</button>'}
        <div class="stage">${s.key === 'pass' ? `<div class="obj">${passObject(p.city)}</div>` : `<div class="mini">${passObject(p.city)}</div><div class="rows">${p.topics.map((t, k) => `<div class="rw" data-k="${k}"><span class="bx">${tick(12)}</span><span class="rt">${esc(t)}</span><span class="coin">+1</span></div>`).join('')}</div>`}</div>
        <div class="txt"><span class="eb">${s.eb}</span><span class="h">${esc(s.h)}</span>${s.ln ? `<span class="ln">${esc(s.ln)}</span>` : ''}</div>
        <div class="foot"><div class="pdots">${steps.map((_, k) => `<i class="${k === i ? 'cur' : ''}"></i>`).join('')}</div><button class="btn2" data-pu="next">${last ? '完成' : '继续'}</button></div>`;
      setTimeout(() => { box.querySelectorAll('.po').forEach((x) => x.classList.add('on')); box.querySelectorAll('.rw').forEach((r, k) => setTimeout(() => r.classList.add('hit'), 300 + k * 260)); }, 60);
    };
    const done = () => { box.remove(); root.style.overflow = ''; P.toast('已购买'); P.nav.push('market', {}, 'orders'); };
    box.addEventListener('click', (e) => { const b = e.target.closest('[data-pu]'); if (!b) return; if (b.dataset.pu === 'skip' || i === steps.length - 1) return done(); i++; draw(); });
    draw();
    root.appendChild(box); root.style.overflow = 'hidden';
    requestAnimationFrame(() => requestAnimationFrame(() => box.classList.add('on')));
  }
  Object.assign(A.actions, {
    'pass-buy': (el) => {
      const p = prod(el.dataset.taId);
      if (el.dataset.taMode === 'points' && A.points < p.points) { A.flowState('buy-error'); return; }
      el.classList.add('busy'); el.textContent = '';
      el.parentNode.querySelectorAll('.mk-btn').forEach((b) => { if (b !== el) b.classList.add('dis'); });
      const gift = M.forGift;
      setTimeout(() => {
        const root = A.screens('market-pass');
        if (!root) return;
        if (el.dataset.taMode === 'points') A.points -= p.points;
        if (gift) { P.openSheet('giftDone'); A.flowState('gift'); } else unlockOverlay(root, p);
      }, 900);
    },
  });

  /* ====================== 通行证订单 ====================== */
  P.page({
    id: 'market-pass-order', title: '通行证订单', area: '票务 · 通行证', route: '/subpackageMember/market/pass-order/index',
    states: ['normal', 'pending', 'refund-form', 'refunding', 'refunded', 'refund-rejected', 'loading', 'error', 'missing-param', 'signed-out'],
    refs: { 'missing-param': 'F316-market-pass-order-missing-param' },
    nav: { title: '' },
    render: ({ state }) => {
      const head = '<div class="lt">通行证订单</div>';
      if (state === 'loading') return head + ui.skeleton('list');
      if (state === 'missing-param') return head + ui.empty({ icon: 'warn', title: '缺少订单信息', action: { label: '返回', on: { back: '' } } });
      if (state === 'error') return head + ui.error({ title: '加载失败' });
      /* State gap (account area): opened from a payment notice or order link after the session expired. */
      if (state === 'signed-out') return head + ui.signedOut({ title: '登录后查看订单', detail: '登录购买通行证的账号，查看订单和退款进度' });
      const st = { normal: '已购买 · 首次游玩时开始计算有效期', pending: '待付款', 'refund-form': '已购买', refunding: '已购买', refunded: '已退款', 'refund-rejected': '已购买' }[state];
      const refund = { refunding: '退款审核中', refunded: '已退款', 'refund-rejected': '退款申请未通过' }[state];
      const rows = [`<div class="ticketing-a-row"><span style="color:var(--ink)">城瘾30天通行证<br><span class="tiny faint">月卡 · 30 天</span></span><b>¥19.90</b></div>`, `<div class="ticketing-a-row">订单状态<b>${st}</b></div>`];
      if (refund) rows.push(`<div class="ticketing-a-row">退款进度<b>${refund}</b></div>`);
      if (state === 'refunded') rows.push('<div class="ticketing-a-row">退款金额<b>¥19.90</b></div><div class="ticketing-a-row">退款时间<b>12月11日 10:24</b></div>');
      if (state === 'refund-rejected') rows.push(`<div class="ticketing-a-row">未通过原因<b>已开始游玩的通行证不支持退款</b></div><div class="ticketing-a-row"${on({ push: 'im-chat', params: { name: '城瘾小助手' } })}>申请复核<b>联系城瘾小助手${I('chev', 13)}</b></div>`);
      if (state !== 'pending') rows.push('<div class="ticketing-a-row">有效期至<b>2027年1月1日</b></div><div class="ticketing-a-row">支付时间<b>12月2日 21:03</b></div>');
      rows.push(`<div class="ticketing-a-row"${on({ toast: '订单号已复制' })}>订单号<b>复制订单号</b></div>`);
      let acts = '';
      if (state === 'pending') acts = `<div class="banner">${I('clock', 16)}订单将在 14:32 后关闭</div><div class="pad gap12" style="display:flex;flex-direction:column"><button class="btn primary" data-busy data-busy-then='{"push":"pass-reveal","pstate":"active"}'>继续付款</button><button class="btn secondary"${on({ dialog: { title: '取消这笔订单？', ok: '取消订单', cancel: '再想想', danger: true, then: { back: '' } } })}>取消订单</button></div>`;
      else if (state === 'normal') acts = `<div class="pad"><button class="btn secondary" data-state="refund-form">申请退款</button></div>`;
      else if (state === 'refund-form') acts = `<div class="ticketing-a-sec" style="margin-bottom:12px"><div class="ticketing-a-rows"><div class="ticketing-a-row">续费<b>不自动续费</b></div><div class="ticketing-a-row">退款规则<b>退款为整单</b></div></div></div>
        <div class="field"><label>退款原因</label><textarea maxlength="200" placeholder="请填写退款原因" data-ta-input="refund-reason" aria-label="退款原因"></textarea><div class="hint"><span id="ta-refund-note"></span><span id="ta-refund-count">0/200</span></div></div>
        <div class="pad gap12" style="display:flex;flex-direction:column"><button class="btn primary" data-ta="refund-submit">提交申请</button><button class="btn secondary" data-state="normal">取消</button></div>`;
      else if (state === 'refunding') acts = `<div class="pad"><button class="btn secondary"${on({ push: 'im-chat', params: { name: '城瘾小助手' } })}>联系城瘾小助手</button></div>`;
      return `${head}<div class="ticketing-a-rows" style="margin:0 16px 16px">${rows.join('')}</div>${acts}`;
    },
  });
  Object.assign(A.actions, {
    'input:refund-reason': (el) => { document.getElementById('ta-refund-count').textContent = el.value.length + '/200'; document.getElementById('ta-refund-note').textContent = ''; el.closest('.field').classList.remove('err'); },
    'refund-submit': (el) => {
      const ta = document.querySelector('[data-ta-input="refund-reason"]');
      if (!ta.value.trim()) { ta.closest('.field').classList.add('err'); document.getElementById('ta-refund-note').textContent = '请填写退款原因'; return; }
      el.classList.add('busy'); el.textContent = '';
      setTimeout(() => { A.flowState('refunding'); P.toast('退款申请已提交'); }, 900);
    },
  });

  /* ====================== 城瘾30天通行证 ====================== */
  P.page({
    id: 'market-membership', title: '城瘾30天通行证', area: '票务 · 通行证', route: '/subpackageMember/market/membership/index',
    states: ['normal', 'open', 'active', 'no-channel', 'merchant', 'loading', 'error'],
    refs: { normal: 'F307-market-membership-normal' },
    large: false,
    nav: { title: '城瘾30天通行证' },
    render: ({ state }) => {
      if (state === 'loading') return `<div class="mk"><div style="padding:12px 16px">${skList(3)}</div></div>`;
      if (state === 'error') return `<div class="mk">${errorBox('加载失败', '重试', on({ busy: '', 'busy-then': { state: 'normal' } }))}</div>`;
      if (state === 'merchant') return `<div class="mk">${emptyArt('商家账号没有通行证')}</div>`;
      if (state === 'normal') return `<div class="mk">${emptyArt('通行证暂未开放')}</div>`;
      const active = state === 'active' || M.active;
      const label = state === 'no-channel' ? '当前设备暂不支持开通' : (active ? '续买30天 ' : '开通通行证 ') + '¥19.9';
      return `<div class="mk"><div class="pp-body">
        <div class="pp-card"><div class="top"><div style="display:flex;flex-direction:column;min-width:0"><span class="eb">城瘾30天通行证</span><span class="h">${active ? '已开通' : '未开通'}</span>${active ? '<span class="k">有效期至 2027.01.16</span><div class="tags"><span>月卡</span><span>同行可用</span></div>' : ''}</div><div class="ticketing-a-gk" aria-hidden="true"></div></div>
          ${active ? '<div class="prog"><div class="bar" role="progressbar" aria-label="剩余 18 天 / 共 30 天"><i style="width:60%"></i></div><span>剩余 18 天 / 共 30 天</span></div>' : ''}</div>
        <div class="pp-list"><div class="pp-row mk-tap"${on({ push: 'market-library' })} role="button" aria-label="查看包含主题"><span class="ic"><img src="assets/xcx/illus-seal.svg" alt=""></span><div class="m"><span class="t">查看包含主题</span><span class="s">12 个主题</span></div>${chevR(16)}</div></div>
        <div class="pp-plans" role="radiogroup"><div class="pp-plan on" role="radio" aria-checked="true" aria-label="30天·不自动续费 首发价 ¥19.9"><b>首发价 ¥19.9</b><span>30天·不自动续费</span></div></div>
        <div class="pp-list">${[['可玩主题', '12 个主题'], ['有效期', '30 天'], ['续费', '不自动续费'], ['退款规则', '退款为整单']].map(([k, v]) => `<div class="pp-row"><div class="m"><span class="s">${k}</span><span class="t">${v}</span></div></div>`).join('')}</div>
        <div class="pp-pad"></div></div>
        <div class="pp-foot"><button class="pp-agree" data-ta="agree" role="checkbox" aria-checked="${M.agreed}"><span class="ck${M.agreed ? ' on' : ''}">${M.agreed ? tick(11) : ''}</span>已阅读并同意购买须知：不自动续费、退款为整单</button>
          <button class="pp-pill${state === 'no-channel' ? ' off' : ''}" data-ta="member-buy"${state === 'no-channel' ? ' aria-disabled="true"' : ''}>${label}</button></div></div>`;
    },
    bind: black,
  });
  Object.assign(A.actions, {
    agree: (el) => { M.agreed = !M.agreed; el.setAttribute('aria-checked', String(M.agreed)); const ck = el.querySelector('.ck'); ck.classList.toggle('on', M.agreed); ck.innerHTML = M.agreed ? tick(11) : ''; el.classList.remove('alert'); },
    'member-buy': (el) => {
      if (el.getAttribute('aria-disabled') === 'true') return P.toast('当前设备暂不支持开通');
      if (!M.agreed) { const c = el.parentNode.querySelector('.pp-agree'); c.classList.remove('alert'); void c.offsetWidth; c.classList.add('alert'); return; }
      el.textContent = '处理中…'; el.classList.add('off');
      setTimeout(() => { M.active = true; P.nav.push('pass-reveal', {}, 'active'); }, 1000);
    },
  });

  /* ====================== 游戏主题库 ====================== */
  const lib = [
    { id: 't1', title: '外滩夜行计划', city: '上海', kind: 1, free: true, data: '城市探索', tags: [] },
  ];
  P.page({
    id: 'market-library', title: '游戏主题库', area: '票务 · 通行证', route: '/subpackageMember/market/library/index',
    states: ['normal', 'loading', 'empty', 'error'],
    refs: { normal: 'F308-market-library-normal' },
    large: false,
    nav: { title: '' },
    render: ({ state }) => {
      const head = `<div class="mk-pt">游戏主题库</div>${ui.seg(['全部', '城市定向', '自由探索'], M.kind, 'lib', 'chip').replace('class="seg cyt cyt-chip"', 'class="seg cyt lb-kinds"')}`;
      const cards = (k) => {
        if (state === 'loading') return `<div style="padding:0 16px">${skList(3)}</div>`;
        if (state === 'error') return emptyGlyph('info', '主题库暂未加载', `<button class="mcta"${on({ busy: '', 'busy-then': { state: 'normal' } })}>重试</button>`);
        const l = state === 'empty' ? [] : lib.filter((x) => !k || x.kind === k);
        if (!l.length) return emptyArt('这一类还没有主题');
        return `<div class="lb-list">${l.map((x) => `<div class="lb-card"${on({ push: 'topic-detail', params: { id: x.id } })} role="button" aria-label="查看主题：${esc(x.title)}"><img class="cv" src="assets/xcx/route_city_cover.jpg" alt=""><div class="gr" aria-hidden="true"></div>
          <div class="tp"><span class="lg">城</span>${x.free ? '<span class="free">¥0 可玩</span>' : ''}<span class="city">${I('pin', 12)}${esc(x.city)}</span></div><div class="sp"></div>
          <div class="bd"><span class="nm">${esc(x.title)}</span>${x.data ? `<span class="dt">${esc(x.data)}</span>` : ''}<div class="bt"><div class="tags">${x.tags.map((t) => `<span>${esc(t)}</span>`).join('')}</div><span class="ar">${chevR(12)}</span></div></div></div>`).join('')}</div>`;
      };
      return `<div class="mk">${head}${[0, 1, 2].map((k) => ui.pane('lib', k, cards(k), M.kind)).join('')}</div>`;
    },
    bind: (root) => {
      black(root);
      const seg = root.querySelector('[data-pane="lib"]');
      if (seg) seg.addEventListener('click', (e) => { const b = e.target.closest('button'); if (b) M.kind = +b.dataset.p; });
    },
  });

  /* ====================== 领取礼品 / 兑换码 ====================== */
  const CODE_REASON = { INVALID_CODE: '兑换码无效', CODE_EXPIRED: '兑换码已过期' };
  P.page({
    id: 'market-gift', title: '领取礼品', area: '票务 · 通行证', route: '/subpackageMember/market/gift/index',
    states: ['normal', 'claimed', 'failed', 'unknown', 'code', 'code-claimed', 'code-error', 'code-off', 'missing-param'],
    refs: { 'missing-param': 'F306-market-gift-missing-param' },
    large: false,
    nav: (ctx) => ({ title: /^code/.test(ctx.state) || ctx.params.mode === 'code' ? '兑换码' : '领取礼品' }),
    render: ({ state, params }) => {
      if (state === 'missing-param') return `<div class="mk">${emptyGlyph('info', '链接已失效', '<button class="mcta" data-back>返回</button>')}</div>`;
      const code = /^code/.test(state) || params.mode === 'code';
      const st = state === 'code-claimed' ? 'claimed' : state;
      const codeTitle = state === 'code-claimed' ? '兑换成功' : state === 'code-error' ? CODE_REASON.INVALID_CODE : state === 'code-off' ? '兑换码暂不可用' : '';
      const off = st === 'failed' || state === 'code-error' || state === 'code-off';
      const title = code ? codeTitle : st === 'claimed' ? '已领取' : st === 'failed' ? '礼品领取码已过期' : '好友送你一份通行证';
      let bar;
      if (st === 'failed') bar = `<button class="mk-btn msec" data-back>返回</button>`;
      else if (st === 'claimed') bar = `<button class="mk-btn"${on(code ? { push: 'market-library' } : { push: 'market', pstate: 'orders' })}>${code ? '去玩' : '查看'}</button>`;
      else if (state === 'code-off') bar = `<button class="mk-btn msec" data-back>返回</button>`;
      else if (code) bar = `<input placeholder="输入兑换码" maxlength="64" data-ta-input="code" aria-label="兑换码"><button class="mk-btn dis" data-ta="gift-claim" data-ta-mode="code" aria-disabled="true">兑换</button>`;
      else bar = `${st === 'unknown' ? '<div class="note">还在确认结果，再点一次看看</div>' : ''}<button class="mk-btn" data-ta="gift-claim">领取</button>`;
      return `<div class="mk"><div class="gf"><div class="gf-hero${off ? ' off' : ''}${st === 'claimed' ? ' done' : ''}${code ? ' code' : ''}" role="status"><div class="bd">${I(st === 'claimed' ? 'check' : 'gift', 36)}</div>${title ? `<b>${esc(title)}</b>` : ''}</div><div class="gf-bar">${bar}</div></div></div>`;
    },
    bind: black,
  });
  Object.assign(A.actions, {
    'input:code': (el) => { const b = el.parentNode.querySelector('[data-ta="gift-claim"]'); const has = !!el.value.trim(); b.classList.toggle('dis', !has); if (has) b.removeAttribute('aria-disabled'); else b.setAttribute('aria-disabled', 'true'); },
    'gift-claim': (el) => {
      if (el.getAttribute('aria-disabled') === 'true') return;
      const v = ((el.parentNode.querySelector('input') || {}).value || '').trim().toUpperCase();
      el.classList.add('busy'); el.textContent = '';
      setTimeout(() => {
        if (el.dataset.taMode === 'code') A.flowState(/^CY/.test(v) ? 'code-claimed' : 'code-error');
        else A.flowState('claimed');
      }, 900);
    },
  });

  /* ====================== 钥匙开场 ====================== */
  const R = { timers: [] };
  const frame = (k, i) => `assets/ticketing-a/key/${k}-${String(i).padStart(2, '0')}.webp`;
  const pre = [];
  ['intro', 'idle'].forEach((k) => { for (let i = 0; i < (k === 'intro' ? 28 : 24); i++) { const im = new Image(); im.dataset.src = frame(k, i); pre.push(im); } });
  function play(root, state) {
    R.timers.forEach(clearTimeout); clearInterval(R.iv);
    pre.forEach((im) => { if (!im.src) im.src = im.dataset.src; });
    const ky = root.querySelector('.ticketing-a-ky');
    const img = root.querySelector('.ticketing-a-ky .stage img');
    const reduced = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    const show = (sel) => { const n = ky.querySelector(sel); if (n) n.classList.add('on'); };
    const finish = () => { clearInterval(R.iv); ky.classList.add('g'); ['.eb', '.h', '.p', '.go'].forEach(show); const sk = ky.querySelector('.skip'); if (sk) sk.remove(); idle(); };
    function idle() { let i = 0; clearInterval(R.iv); if (reduced) { img.src = frame('idle', 0); return; } R.iv = setInterval(() => { if (!document.contains(img)) return clearInterval(R.iv); img.src = frame('idle', i++ % 24); }, 125); }
    R.finish = finish;
    // MP: the full intro plays on first visit and right after paying; returning visits / reduced motion land on the end state
    if (reduced || state === 'returning') return finish();
    let i = 0;
    R.iv = setInterval(() => { if (!document.contains(img)) return clearInterval(R.iv); if (i >= 28) { clearInterval(R.iv); return finish(); } img.src = frame('intro', i++); }, 166);
    const at = (ms, fn) => R.timers.push(setTimeout(() => { if (document.contains(ky)) fn(); }, ms));
    at(600, () => show('.skip'));
    at(3000, () => ky.classList.add('g'));
    at(3400, () => show('.eb')); at(3550, () => show('.h')); at(3750, () => show('.p')); at(4050, () => show('.go'));
  }
  P.page({
    id: 'pass-reveal', title: '通行证', area: '票务 · 通行证', route: '/subpackagePass/reveal/index',
    states: ['normal', 'returning', 'active', 'merchant'],
    refs: { normal: 'F314-pass-reveal-normal', returning: 'F314-pass-reveal-normal' },
    large: false,
    nav: (ctx) => (ctx.state === 'merchant' ? { title: '' } : { title: '', clear: true }),
    render: ({ state }) => {
      if (state === 'merchant') return `<div class="mk">${emptyArt('商家账号没有通行证')}</div>`;
      const copy = state === 'active' ? { eb: '通行证 · 已开通', h: '12 个主题，全部可玩', p: '到 2027.01.16', btn: '进入可玩主题库', go: { push: 'market-library' } } : { eb: '通行证', h: '赢取你的钥匙', p: '持证期间，主题库里的城市定向随时开玩。', btn: '开始', go: { push: 'market-membership', pstate: 'open' } };
      return `<style>.ticketing-a-ky .stage{left:0;top:73px;width:100%;height:536px;transform:none}.ticketing-a-ky .txt{left:28px;right:28px;bottom:80px}.ticketing-a-ky .eb{font-size:12px;letter-spacing:.32em;margin-bottom:12px}.ticketing-a-ky .h{font-size:25px;letter-spacing:-.01em;margin-bottom:10px}.ticketing-a-ky .p{font-size:14px;margin-bottom:22px;max-width:270px}.ticketing-a-ky .go{height:50px;border-radius:25px;font-size:16px}.ticketing-a-ky .skip{right:16px;top:114px;font-size:14px;min-height:44px}</style>
        <div class="ticketing-a-ky"><div class="stage" aria-hidden="true"><img src="${frame(state === 'normal' || state === 'active' ? 'intro' : 'idle', 0)}" alt=""></div><div class="grad" aria-hidden="true"></div>
        <button class="skip" data-ta="ky-skip" aria-label="跳过">跳过</button>
        <div class="txt"><span class="eb in">${copy.eb}</span><span class="h in">${copy.h}</span>${copy.p ? `<span class="p in">${copy.p}</span>` : ''}<button class="go in"${on(copy.go)}>${copy.btn}</button></div></div>`;
    },
    bind: (root, ctx) => { if (ctx.state === 'merchant') black(root); else setTimeout(() => play(root, ctx.state), 60); },
  });
  // MP: 跳过 / 开始 both leave the page (paid → 主题库, otherwise → 通行证页)
  A.actions['ky-skip'] = () => { R.timers.forEach(clearTimeout); clearInterval(R.iv); const st = A.state(); P.nav.push(st === 'active' ? 'market-library' : 'market-membership', {}, st === 'active' ? 'normal' : 'open'); };
})(window.Proto);
