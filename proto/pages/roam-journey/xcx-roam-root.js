/* 漫游 root — pages/roam/index of chengyinhub-xcx, rebuilt to the mini-program.
   Ground truth: proto/refs/xcx/roam__start.jpg, roam__passport.jpg, then index.wxml / index.wxss / index.js.
   750rpx = the 402px prototype phone, so px = rpx * 402/750. Replaces the stub registered in core/roots.js. */
(function (P) {
  'use strict';
  const { ui, data } = P;
  const I = P.icon;
  const esc = P.esc;
  const S = 402 / 750;
  const px = (r) => (Math.round(r * S * 10) / 10) + 'px';
  const A = (n) => 'assets/roam-journey/passport/' + n;
  const AV = (data.me && data.me.avatar) || 'assets/avatar.jpg';

  const IC = {
    route: '<svg viewBox="0 0 52 52" fill="none" stroke="#141414" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"><circle cx="13" cy="39" r="4.5"/><circle cx="39" cy="13" r="4.5"/><path d="M17.5 39H32a6 6 0 0 0 0-12H20a6 6 0 0 1 0-12h14.5"/></svg>',
    map: '<svg viewBox="0 0 52 52" fill="none" stroke="#141414" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"><path d="M7 14l13-5 12 5 13-5v29l-13 5-12-5-13 5z"/><path d="M20 9v29M32 14v29"/></svg>',
    team: '<svg viewBox="0 0 52 52" fill="none" stroke="#141414" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"><circle cx="26" cy="18" r="6.5"/><path d="M13 42c0-7.5 5.8-12 13-12s13 4.5 13 12"/><circle cx="10" cy="22" r="4"/><circle cx="42" cy="22" r="4"/></svg>',
    pause: '<svg viewBox="0 0 24 24" width="22" height="22" aria-hidden="true"><path fill="currentColor" d="M7 5h3.2v14H7zM13.8 5H17v14h-3.2z"/></svg>',
  };

  const NEAR = [
    { title: '圣诞颂歌', tag: '城市定向', meta: '西安市碑林区·德福巷出发', img: 'assets/gameplay/xm-xa.jpg', kind: 'activity' },
    { title: '圣诞颂歌', tag: '城市定向', meta: '天津市和平区', img: 'assets/gameplay/xm-tj.jpg', kind: 'activity' },
  ];
  const CITY = [
    { name: '山阴路', cat: '宝藏街道', reason: '看里弄与老公寓的门窗细节，把阅读上海的起点放在居民日常里。', img: 'assets/shanghai-slice.jpg' },
    { name: '鲁迅公园', cat: '公园绿地', reason: '在树荫与湖边走一段，听听居民合唱，再接着逛周边的文学街巷。', img: 'assets/fe-night.jpg' },
    { name: '1927·鲁迅与内山纪念书局', cat: '推荐店铺', reason: '在老书店延续出的阅读空间里，翻翻海派文化与文学主题的书。', img: 'assets/flavor-tour.jpg' },
  ];

  const css = `
.screen[data-page="roam"]{padding-bottom:0!important;background:#111!important;overflow:hidden}
.screen[data-page="roam"]>.amb{display:none}
.xcxr{position:absolute;inset:0;display:flex;flex-direction:column;background:#111;color:#fff;z-index:1}
.xcxr.is-map,.xcxr.is-settle{background:#000}
.xcx-stage{position:absolute;inset:0;z-index:0;pointer-events:none}
.xcxr.pp-on .xcx-stage,.xcxr.is-map .xcx-stage,.xcxr.is-settle .xcx-stage{display:none}
.xcx-stage .map{position:absolute;inset:0;background:#1a1c20 center 40%/cover;opacity:.32}
.xcx-stage .shade{position:absolute;inset:0;background:linear-gradient(90deg,#111 0%,rgba(17,17,17,.7) 8%,transparent 26%,transparent 74%,rgba(17,17,17,.7) 92%,#111 100%),linear-gradient(180deg,#111 0%,rgba(17,17,17,.6) 20%,transparent 34%,transparent 62%,rgba(17,17,17,.9) 78%,#111 100%)}
.xcx-chrome{position:relative;z-index:4;flex:none;padding:54px 0 0}
.xcx-ava{display:block;width:${px(77)};height:${px(77)};margin-left:${px(35)};border-radius:999px;object-fit:cover;background:#2c2c2e}
.xcx-title{margin:${px(39)} ${px(46)} 0;height:${px(108)};box-sizing:border-box;font:700 ${px(54)}/${px(65)} var(--sysd);letter-spacing:-1px}
.xcx-tabs{height:${px(77)};padding:0 ${px(46)};box-sizing:border-box}
.xcx-tabs .seg{margin:0}
.xcx-tabs .cyt-plain button{font:700 ${px(32)} var(--sys);padding:${px(8)} ${px(32)} ${px(16)} 0;color:#6b6b6b}
.xcx-tabs .cyt-plain button.sel{color:#fff}
.xcx-note{position:relative;z-index:4;margin:${px(24)} ${px(46)} 0;padding:${px(20)} ${px(24)};border-radius:${px(20)};background:#1c1c1e}
.xcx-note b{display:block;font:700 15px var(--sysd)}
.xcx-note p{margin:4px 0 0;color:#a8a8a8;font-size:13px}
.xcx-note .row{display:flex;gap:8px;margin-top:10px}
.xcxr>[data-pane-for]{position:relative;z-index:3;flex:1;min-height:0;display:flex;flex-direction:column}
.xcxr>[data-pane-for][hidden]{display:none!important}
.xcx-cards{display:flex;overflow-x:auto;scroll-snap-type:x mandatory;scrollbar-width:none;height:${px(192)};flex:none}
.xcx-cards::-webkit-scrollbar{display:none}
.xcx-ticket{flex:0 0 calc(100% - ${px(46)} - ${px(85)});margin-right:${px(23)};scroll-snap-align:start;height:100%;display:flex;border-radius:${px(23)};overflow:hidden;background:#fff;color:#111;cursor:pointer}
.xcx-ticket:first-child{margin-left:${px(46)}}
.xcx-ticket .stub{width:${px(184)};flex:none;padding:${px(22)} ${px(20)};display:flex;flex-direction:column;align-items:flex-start;justify-content:space-between;box-sizing:border-box}
.xcx-ticket .stub.roam{background:#5DBE6E}
.xcx-ticket .stub.map{background:#5B8FE0}
.xcx-ticket .stub.team{background:#DD9447}
.xcx-ticket .stub svg{width:${px(64)};height:${px(64)}}
.xcx-ticket .stub small{font:500 ${px(20)}/${px(24)} ui-monospace,Menlo,Consolas,monospace;letter-spacing:1px;color:#141414}
.xcx-ticket .tear{width:0;border-left:${px(3)} dashed rgba(0,0,0,.28)}
.xcx-ticket .body{flex:1;min-width:0;padding:${px(22)} ${px(28)} ${px(22)} ${px(32)};display:flex;flex-direction:column;justify-content:center;gap:${px(6)}}
.xcx-ticket .body b{font:800 ${px(36)}/${px(44)} var(--sysd);letter-spacing:.5px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.xcx-ticket .body span{font-size:${px(25)};line-height:${px(32)};color:#4A463F;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.xcx-ticket .live{margin-top:${px(8)};font:${px(19)}/${px(26)} ui-monospace,Menlo,monospace;letter-spacing:1.5px;color:#6E695F}
.xcx-dots{height:${px(54)};display:flex;gap:${px(12)};justify-content:center;align-items:flex-start;padding-top:${px(19)};flex:none}
.xcx-dot{width:${px(12)};height:${px(12)};border-radius:999px;background:#48484A}
.xcx-dot.on{width:${px(35)};background:#fff}
.xcx-gap{flex:1;min-height:0}
.xcx-peek{flex:none;height:${px(460)};max-height:50vh;overflow:hidden;box-sizing:border-box;padding:${px(31)} 0 ${px(38)};margin-bottom:96px;background:linear-gradient(180deg,transparent 0%,rgba(17,17,17,.45) 55%,#111 100%);display:flex;flex-direction:column}
.xcx-peek.fold{height:auto;padding-bottom:${px(16)};margin-bottom:96px}
.xcx-peek-h{display:flex;align-items:center;justify-content:space-between;height:${px(36)};padding:0 ${px(46)};margin-bottom:${px(19)};font:700 ${px(33)}/${px(36)} var(--sys)}
.xcx-peek-tabs{display:flex;gap:${px(32)};min-width:0}
.xcx-peek-tabs button{background:none;border:0;padding:0;color:#6b6b6b;font:700 ${px(33)} var(--sys);cursor:pointer}
.xcx-peek-tabs button.on{color:#fff}
.xcx-fold{width:${px(88)};height:${px(88)};margin:${px(-26)} 0;background:none;border:0;color:#a8a8a8;display:grid;place-items:center;cursor:pointer;flex:none}
.xcx-fold i{width:${px(20)};height:${px(20)};border-right:2px solid #a8a8a8;border-bottom:2px solid #a8a8a8;transform:rotate(45deg);margin-top:-4px;display:block}
.xcx-peek.fold .xcx-fold i{transform:rotate(-135deg);margin-top:4px}
.xcx-locate{background:none;border:0;color:#5A90D6;font:600 13px var(--sys);cursor:pointer}
.xcx-h{display:flex;gap:${px(23)};overflow-x:auto;padding:0 ${px(46)};scrollbar-width:none;height:${px(330)}}
.xcx-h::-webkit-scrollbar{display:none}
.xcx-ac{position:relative;flex:none;width:${px(540)};height:${px(330)};border-radius:${px(27)};overflow:hidden;background:#1c1c1e;cursor:pointer}
.xcx-ac img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
.xcx-ac .sh{position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0) 30%,rgba(0,0,0,.8))}
.xcx-ac .tx{position:absolute;left:${px(23)};right:${px(23)};bottom:${px(19)};display:flex;flex-direction:column}
.xcx-ac .tag{align-self:flex-start;margin-bottom:${px(8)};padding:${px(4)} ${px(13)};border-radius:${px(12)};background:#5A90D6;color:#000;font:700 ${px(21)} var(--sys);max-width:100%;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.xcx-ac .tag.free{background:#5DBE6E}
.xcx-ac .tag.place{background:#5A90D6}
.xcx-ac b{font:700 ${px(29)}/1.25 var(--sysd);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.xcx-ac small{margin-top:${px(8)};color:rgba(255,255,255,.7);font-size:${px(23)};white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.xcx-empty{height:${px(330)};margin:0 ${px(46)};border-radius:${px(27)};background:linear-gradient(180deg,#1c1c1e,#111);display:flex;flex-direction:column;align-items:center;justify-content:center;cursor:pointer}
.xcx-empty b{font:700 16px var(--sysd)}
.xcx-empty span{margin-top:4px;color:#6b6b6b;font-size:13px}
.xcx-sk{background:#1c1c1e}
.xcx-pass{flex:1;min-height:0;overflow-y:auto;padding-bottom:96px;scrollbar-width:none}
.xcx-pass::-webkit-scrollbar{display:none}
.xcx-stats{display:flex;padding:${px(20)} ${px(46)} ${px(32)}}
.xcx-stat{flex:1;display:flex;flex-direction:column;align-items:flex-start;gap:${px(4)}}
.xcx-stat b{font-size:${px(58)};font-weight:800;font-style:italic;letter-spacing:-1px;line-height:1;font-variant-numeric:tabular-nums}
.xcx-stat span{font-size:${px(21)};color:#6b6b6b}
.xcx-row,.xcx-trips{display:flex;overflow-x:auto;scrollbar-width:none}
.xcx-row::-webkit-scrollbar,.xcx-trips::-webkit-scrollbar{display:none}
.xcx-row{height:${px(368)};padding-left:${px(31)};box-sizing:border-box}
.xcx-tile{flex:none;width:${px(308)};margin-right:${px(19)};display:flex;flex-direction:column;background:none;border:0;color:inherit;padding:0;text-align:left;cursor:pointer}
.xcx-tile:last-child{margin-right:${px(31)}}
.xcx-box{width:${px(308)};height:${px(308)};border-radius:${px(27)};background:#F6F5F2;display:flex;align-items:center;justify-content:center;overflow:hidden}
.xcx-box.sk{background:#2c2c2e}
.xcx-box img{width:100%;height:100%;object-fit:cover}
.xcx-box img.goals{width:58%;height:58%;filter:drop-shadow(0 7px 9px rgba(40,36,30,.22))}
.xcx-tile em{margin-top:${px(15)};font:700 ${px(27)} var(--sys);font-style:normal;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.xcx-trips{height:${px(444)};padding:${px(32)} 0 ${px(14)} ${px(31)};box-sizing:border-box}
.xcx-trip{position:relative;flex:none;width:${px(615)};height:${px(398)};margin-right:${px(23)};border-radius:${px(27)};overflow:hidden;background:#1c1c1e;border:0;padding:0;color:#fff;cursor:pointer;display:flex;align-items:center;justify-content:center}
.xcx-trip:last-child{margin-right:${px(31)}}
.xcx-trip img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
.xcx-trip .sh{position:absolute;inset:0;background:rgba(0,0,0,.32)}
.xcx-trip b{position:relative;z-index:1;font:700 ${px(42)} var(--sysd);letter-spacing:${px(4)}}
.xcx-err{margin:28px ${px(46)};text-align:center;display:flex;flex-direction:column;align-items:center;gap:8px}
.xcx-err b{font:700 17px var(--sysd)}
.xcx-map{position:absolute;inset:0;background:#121418 center/cover}
.xcx-map .fog{position:absolute;inset:0;background:radial-gradient(circle at 58% 46%,transparent 0 70px,rgba(0,0,0,.55) 180px)}
.xcx-me{position:absolute;left:58%;top:42%;width:14px;height:14px;margin:-7px 0 0 -7px;border-radius:50%;background:#0A84FF;box-shadow:0 0 0 3px #fff}
.xcx-search{position:absolute;left:16px;right:16px;top:62px;height:44px;border-radius:14px;background:#fff;color:#111;display:flex;align-items:center;gap:8px;padding:0 14px;font:600 15px var(--sys);z-index:30}
.xcx-search span{flex:1;color:#8e8e93}
.xcx-pin{position:absolute;top:118px;left:16px;height:32px;padding:0 12px;border-radius:999px;background:rgba(0,0,0,.72);color:#fff;font:600 13px var(--sys);display:flex;align-items:center}
.xcx-top{position:absolute;left:12px;right:12px;top:118px}
.xcx-card{background:rgba(28,28,30,.94);border-radius:16px;padding:14px 14px 12px;border:1px solid rgba(255,255,255,.08)}
.xcx-card .k{display:block;color:#a8a8a8;font-size:12px}
.xcx-card .tt{display:block;font:700 17px var(--sysd);margin-top:2px}
.xcx-x{width:32px;height:32px;border-radius:50%;background:rgba(255,255,255,.12);border:0;color:#fff;display:grid;place-items:center;cursor:pointer}
.xcx-row2{display:flex;align-items:flex-start;justify-content:space-between;gap:8px}
.xcx-task{display:flex;align-items:center;gap:8px;margin-top:10px}
.xcx-task .go{margin-left:auto;height:32px;padding:0 10px;border-radius:999px;background:#fff;color:#111;border:0;font:700 13px var(--sys);cursor:pointer}
.xcx-task .done{margin-left:auto;color:#a8a8a8;font-size:13px}
.xcx-hint{display:block;margin-top:8px;color:#a8a8a8;font-size:13px}
.xcx-risk{display:block;margin-top:6px;color:#ffb340;font-size:13px}
.xcx-pcard{position:absolute;left:${px(23)};right:${px(23)};bottom:168px;height:${px(246)};box-sizing:border-box;border-radius:${px(38)};padding:${px(29)} ${px(38)} ${px(31)};background:rgba(8,10,13,.56);border:1px solid rgba(255,255,255,.1);backdrop-filter:blur(22px);-webkit-backdrop-filter:blur(22px);display:flex;flex-direction:column;justify-content:space-between}
.xcx-pcard .hd{display:flex;align-items:center;gap:8px}
.xcx-pcard .hd b{flex:1;min-width:0;font:700 ${px(25)} var(--sys);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.xcx-stats3{display:flex;align-items:flex-end}
.xcx-stats3 div{flex:1.3;min-width:0;display:flex;flex-direction:column}
.xcx-stats3 div:nth-child(2){flex:1;align-items:center;text-align:center}
.xcx-stats3 div:nth-child(3){flex:1;align-items:flex-end;text-align:right}
.xcx-stats3 b{font:800 ${px(62)}/1 var(--sysd);letter-spacing:-1px;font-variant-numeric:tabular-nums}
.xcx-stats3 span{margin-top:${px(13)};color:#6A7282;font-size:${px(21)};white-space:nowrap}
.xcx-pbar{position:absolute;left:0;right:0;bottom:28px;height:${px(192)};display:flex;align-items:center;justify-content:center;gap:${px(123)}}
.xcx-pact{display:flex;flex-direction:column;align-items:center;gap:${px(13)};background:none;border:0;color:#99A1AF;cursor:pointer;padding:0}
.xcx-pact i{width:${px(108)};height:${px(108)};border-radius:50%;background:#fff;color:#1a1a1a;display:grid;place-items:center}
.xcx-pact.main i{width:${px(123)};height:${px(123)};background:#F97316;color:#fff}
.xcx-pact.main.go i{background:#22C55E}
.xcx-pact.main b{color:#F97316;font-weight:700}
.xcx-pact.main.go b{color:#4ADE80}
.xcx-pact b{font-size:${px(21)};font-weight:500}
.xcx-tip{position:absolute;left:50%;top:168px;transform:translateX(-50%);max-width:80%;padding:8px 14px;border-radius:999px;background:rgba(20,20,20,.92);border:1px solid rgba(255,255,255,.14);font-size:13px;display:flex;align-items:center;gap:6px;white-space:nowrap}
.xcx-live{position:absolute;left:0;right:0;bottom:300px;display:flex;gap:${px(23)};overflow-x:auto;padding:0 ${px(46)};scrollbar-width:none}
.xcx-live .xcx-ac{width:${px(420)};height:${px(200)}}
.xcx-shop{position:absolute;left:16px;right:64px;bottom:36px;background:#fff;color:#111;border-radius:18px;padding:14px;display:flex;gap:12px}
.xcx-shop b{display:block;font:700 17px var(--sysd)}
.xcx-shop span{color:#6b6b6b;font-size:13px}
.xcx-shop .go{margin-top:8px;height:32px;padding:0 14px;border-radius:999px;background:#111;color:#fff;border:0;font:700 14px var(--sys)}
.xcx-shop img{width:72px;height:72px;border-radius:12px;object-fit:cover}
.xcx-host{position:absolute;inset:0;z-index:20}
.xcx-dim{position:absolute;inset:0;background:rgba(0,0,0,.62)}
.xcx-sheet{position:absolute;left:0;right:0;bottom:0;max-height:86%;overflow-y:auto;background:rgba(28,28,30,.94);border-radius:22px 22px 0 0;padding:8px 20px 110px;backdrop-filter:blur(24px);-webkit-backdrop-filter:blur(24px)}
.xcx-grab{width:36px;height:5px;border-radius:99px;background:rgba(255,255,255,.28);margin:6px auto 10px}
.xcx-sheet h3{margin:0 36px 8px 0;font:800 20px/1.25 var(--sysd)}
.xcx-sheet .x{position:absolute;top:12px;right:12px}
.xcx-pri{display:flex;align-items:center;justify-content:center;height:48px;margin-top:16px;border-radius:999px;background:#fff;color:#111;font:800 16px var(--sys);border:0;width:100%;cursor:pointer}
.xcx-sec{margin-top:16px;padding-top:14px;border-top:1px solid rgba(255,255,255,.12)}
.xcx-sec .h{font:800 16px var(--sysd);margin-bottom:8px}
.xcx-team{display:flex;align-items:center;gap:10px;padding:8px 0}
.xcx-team .tx{flex:1;min-width:0}
.xcx-team b,.xcx-team span{display:block}
.xcx-team span{color:#a8a8a8;font-size:13px}
.xcx-team .act{color:#a8a8a8;font-size:13px}
.xcx-cover{width:100%;height:140px;object-fit:cover;border-radius:14px;background:#2c2c2e}
.xcx-quote{display:block;margin-top:10px;font-size:15px;line-height:1.45}
.xcx-tags{display:flex;gap:6px;flex-wrap:wrap;margin-top:8px}
.xcx-tags i{font-style:normal;padding:3px 8px;border-radius:8px;background:rgba(255,255,255,.1);font-size:12px}
.xcx-src{display:flex;justify-content:space-between;margin-top:12px;color:#a8a8a8;font-size:14px;background:none;border:0;width:100%;padding:0;cursor:pointer}
.xcx-link{display:block;margin-top:6px;color:#5A90D6;font-size:14px;background:none;border:0;padding:0;cursor:pointer}
.xcx-drow{display:flex;align-items:center;gap:12px;min-height:56px;border-bottom:1px solid rgba(255,255,255,.08);width:100%;background:none;border-left:0;border-right:0;border-top:0;color:#fff;font:600 16px var(--sys);cursor:pointer;text-align:left}
.xcx-drow .tx{flex:1}
.xcx-sw{width:48px;height:28px;border-radius:99px;background:#3a3a3c;position:relative;flex:none}
.xcx-sw.on{background:#34c759}
.xcx-sw i{position:absolute;top:2px;left:2px;width:24px;height:24px;border-radius:50%;background:#fff}
.xcx-sw.on i{left:22px}
.xcx-kinds{display:flex;gap:6px}
.xcx-kinds b{font-weight:600;font-size:13px;padding:4px 8px;border-radius:8px;background:rgba(255,255,255,.08)}
.xcx-kinds b.on{background:#fff;color:#111}
.xcx-settle{position:absolute;inset:0;background:#000;display:flex;flex-direction:column;z-index:5}
.xcx-settle .sc{flex:1;min-height:0;overflow-y:auto}
.xcx-meta{padding:54px ${px(38)} 0;color:#6A7282;font-size:${px(27)}}
.xcx-sh{display:flex;align-items:center;justify-content:space-between;padding:${px(8)} ${px(38)} ${px(23)}}
.xcx-sh b{font:700 ${px(46)} var(--sysd)}
.xcx-hr{height:1px;margin:0 ${px(38)};background:rgba(255,255,255,.14)}
.xcx-big{display:block;padding:${px(24)} ${px(38)} 0;font:800 italic ${px(138)}/1.05 var(--sysd)}
.xcx-unit{display:block;padding:0 ${px(38)} ${px(18)};font-size:${px(38)}}
.xcx-grid{display:flex;flex-wrap:wrap;padding:${px(18)} ${px(38)} 0}
.xcx-grid div{width:25%;padding-bottom:${px(26)};display:flex;flex-direction:column}
.xcx-grid b{font:800 italic ${px(44)}/1.2 var(--sysd)}
.xcx-grid span{margin-top:2px;color:#6A7282;font-size:${px(25)}}
.xcx-smap{position:relative;margin:${px(8)} ${px(32)} ${px(28)};height:${px(430)};border-radius:${px(28)};overflow:hidden;background:#1a1a1a center/cover}
.xcx-smap .btn{position:absolute;right:${px(23)};bottom:${px(23)};height:44px;padding:0 14px;border-radius:999px;background:rgba(20,20,20,.92);border:1px solid rgba(255,255,255,.14);color:#fff;font:700 13px var(--sys);display:flex;align-items:center;gap:6px}
.xcx-cta{padding:${px(31)} ${px(38)} 28px}
.xcx-minor{margin-top:${px(23)};text-align:center;color:#B7B7B7;font-size:${px(27)};background:none;border:0;width:100%;cursor:pointer}
.xcx-cam{position:absolute;left:16px;right:16px;top:70px;bottom:150px;border-radius:22px;background:#1a1a1a;z-index:6;display:flex;align-items:center;justify-content:center;color:#a8a8a8}
.xcx-cam .shutter{position:absolute;bottom:18px;left:50%;width:64px;height:64px;margin-left:-32px;border-radius:50%;border:4px solid #fff;background:transparent}
.xcx-face{width:28px;height:28px;border-radius:50%;object-fit:cover;border:2px solid #5DBE6E}
.xcx-who{display:flex;align-items:center;gap:8px;padding:8px 0}
.xcx-who b{flex:1}
.xcx-fogh{padding:${px(8)} ${px(46)} 0}
.xcx-fogh b{display:block;font:800 ${px(128)}/1 var(--sysd);letter-spacing:-2px}
.xcx-fogh b i{font-style:normal;font-size:${px(56)}}
.xcx-fogh em{display:block;margin-top:${px(12)};color:#8e8e93;font-style:normal;font-size:${px(26)}}
.xcx-fogh.sk b,.xcx-fogh.sk em{color:transparent;background:#2c2c2e;border-radius:8px;width:42%}
.xcx-fogh.sk em{width:72%;height:14px;margin-top:10px}
.xcx-letter{margin:${px(28)} ${px(32)} ${px(8)};padding:${px(28)} ${px(28)} ${px(8)};border-radius:${px(36)};background:#1c1c1e}
.xcx-letter .hd{display:flex;gap:10px;align-items:center}
.xcx-letter .cat{width:36px;height:36px;border-radius:50%;background:#2c2c2e;display:grid;place-items:center;font-size:18px;flex:none}
.xcx-letter .hd b{display:block;font:700 16px var(--sysd)}
.xcx-letter .hd span{color:#8e8e93;font-size:12px}
.xcx-letter .rd{display:flex;gap:10px;align-items:flex-start;padding:12px 0;border-top:1px solid rgba(255,255,255,.08);margin-top:10px}
.xcx-letter .rd i{flex:none;width:22px;height:22px;border-radius:50%;background:#2c2c2e;display:grid;place-items:center;font-style:normal;font-size:12px}
.xcx-letter .rd p{margin:0;font-size:14px;line-height:1.45}
.xcx-pcard.fog{height:auto}
.xcx-pcard .top{display:flex;align-items:center;gap:10px}
.xcx-pcard .track{flex:1;height:4px;border-radius:99px;background:rgba(255,255,255,.22)}
.xcx-pcard .q{flex:none;height:28px;padding:0 10px;border-radius:999px;background:#fff;color:#111;font:700 13px var(--sys);display:flex;align-items:center;gap:4px}
.xcx-pcard.fog .xcx-stats3{margin-top:8px}
.xcx-pcard.fog .xcx-stats3 span{color:#31405f}
.xcx-pace-acts{display:flex;gap:10px;margin-top:16px}
.xcx-pace-acts .xcx-pri{flex:1;margin-top:0}
.xcx-pace-acts .nav{background:#1c1c1e;color:#fff}
.xcx-sum{display:flex;gap:10px;align-items:center;background:#2c2c2e;border-radius:14px;padding:10px;margin-top:4px}
.xcx-sum img{width:72px;height:72px;border-radius:10px;object-fit:cover;flex:none}
.xcx-sum b,.xcx-sum span{display:block}
.xcx-sum span{color:#a8a8a8;font-size:13px;margin-top:4px}
.xcx-team.box{background:#2c2c2e;border-radius:14px;padding:12px 12px}
.xcx-team .pill{padding:6px 10px;border-radius:999px;background:#3a3a3c;color:#c7c7cc;font-size:12px;white-space:nowrap}
.xcx-open{position:absolute;left:16px;right:16px;top:108px;z-index:30;background:#F6F5F2;color:#111;border-radius:28px;min-height:320px;display:flex;flex-direction:column;align-items:center;justify-content:flex-end;padding:28px 16px;text-align:center}
.xcx-open img{width:52%;margin-bottom:16px}
.xcx-open b{font:800 22px var(--sysd)}
.xcx-open span{margin-top:6px;color:#6b6b6b}
.xcx-tasks{position:absolute;inset:0;z-index:30;background:#111;display:flex;flex-direction:column;padding:54px 16px 24px}
.xcx-tasks h3{margin:12px 0;font:800 22px var(--sysd)}
.xcx-search2{height:40px;border-radius:12px;background:#1c1c1e;color:#8e8e93;display:flex;align-items:center;gap:8px;padding:0 12px;font-size:14px}
.xcx-chips{display:flex;gap:8px;margin:12px 0;overflow:auto}
.xcx-chips b{font-weight:600;font-size:13px;padding:6px 12px;border-radius:999px;background:#1c1c1e;white-space:nowrap}
.xcx-chips b.on{background:#fff;color:#111}
.xcx-tasks .sum{color:#a8a8a8;font-size:13px;margin:4px 0 18px}
.xcx-map.light{background:#e7e4dc center/cover}
.xcx-map.light .fog{background:radial-gradient(circle at 58% 46%,transparent 0 90px,rgba(255,255,255,.08) 220px)}
.xcx-quote i{display:inline-block;width:3px;height:1em;background:#fff;margin-right:8px;vertical-align:-2px}
`;
  /* ui-1 (12-22): the 漫游 tab and 本局战报 are black, white and grey. grey() turns every colour literal of a CSS or
     HTML text into the grey of the same lightness (alpha kept); pictures (img, url(…)) are not touched. */
  const luma = (r, g, b) => Math.round(0.2126 * r + 0.7152 * g + 0.0722 * b);
  const hx = (n) => n.toString(16).padStart(2, '0');
  P.ui1 = P.ui1 || {};
  P.ui1.grey = (txt) => (typeof txt !== 'string' ? txt : txt
    .replace(/(?<![&\w]|url\()#([0-9a-fA-F]{8}|[0-9a-fA-F]{6}|[0-9a-fA-F]{3,4})(?![\w-])/g, (m, h) => {
      const f = h.length <= 4 ? h.split('').map((c) => c + c).join('') : h;
      const y = hx(luma(parseInt(f.slice(0, 2), 16), parseInt(f.slice(2, 4), 16), parseInt(f.slice(4, 6), 16)));
      return '#' + y + y + y + f.slice(6);
    })
    .replace(/rgba?\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*(,\s*[\d.]+%?\s*)?\)/g, (m, r, g, b, a) => {
      const y = luma(+r, +g, +b); return a ? `rgba(${y},${y},${y}${a})` : `rgb(${y},${y},${y})`;
    }));
  /* the same on a rendered tree: style attributes and SVG paint attributes (later layers' inline colours included) */
  P.ui1.greyDOM = (root) => {
    if (!root) return;
    [root, ...root.querySelectorAll('[style],[fill],[stroke],[stop-color]')].forEach((el) => {
      ['style', 'fill', 'stroke', 'stop-color'].forEach((a) => { const v = el.getAttribute && el.getAttribute(a); if (v) { const g = P.ui1.grey(v); if (g !== v) el.setAttribute(a, g); } });
    });
  };
  /* the phone-level R4 skin (.phone.r4: warm sheets, dialogs, cells, buttons) stays off while one of these pages is on
     top, so their sheets are black, white and grey too */
  P.ui1.pages = ['roam', 'journey-report'];
  const unR4 = () => {
    const ph = document.getElementById('phone'); const st = document.getElementById('stack'); if (!ph || !st) return;
    const live = [...st.children].filter((x) => x.classList.contains('screen') && !x.classList.contains('leave') && !x.classList.contains('out'));
    const top = live[live.length - 1];
    if (top && P.ui1.pages.includes(top.dataset.page) && ph.classList.contains('r4')) ph.classList.remove('r4');
  };
  const watchR4 = () => {
    const ph = document.getElementById('phone'); const st = document.getElementById('stack'); if (!ph || !st) return;
    new MutationObserver(unR4).observe(st, { childList: true, attributes: true, attributeFilter: ['class'], subtree: true });
    new MutationObserver(unR4).observe(ph, { attributes: true, attributeFilter: ['class'] });
    unR4();
  };
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', watchR4); else watchR4();
  if (!document.getElementById('xcx-roam-css')) {
    // grey, and marked so the R4 palette pass (R4.warmSheet) leaves it alone
    const s = document.createElement('style'); s.id = 'xcx-roam-css'; s.dataset.r4 = '1'; s.textContent = P.ui1.grey(css); document.head.appendChild(s);
  }
  /* ui-1 roam-tab: own sheet, not in R4.SHEETS, so the warm palette pass leaves it black, white and grey */
  /* ui-1 (12-22): neutral tokens for the 漫游 tab and 本局战报 — black, white and grey; the warm A ramp (R4, forms kit)
     does not reach them. Shared with zzzzz-ui1-run-report.js. */
  P.ui1Neutral = '--bg:#000;--surface:#0A0A0B;--surface2:#141416;--elev:#1C1C1E;--raised:#2A2A2C;--strong:#3B3B3D;--ink:#F8F8F8;--ink2:#C7C7C7;--ink3:#A8A8A8;--ph:#9E9E9E;--line:rgba(255,255,255,.10);--link:#F8F8F8;--glass:rgba(40,40,44,.55);--glass-strong:rgba(28,28,30,.86);--glass-edge:rgba(255,255,255,.16);--r4-paper:#000;--r4-card:#1C1C1E;--r4-raised:#2A2A2C;--r4-ink:#F8F8F8;--r4-ink2:#C7C7C7;--r4-ink3:#A8A8A8;--r4-accent:#F8F8F8;--r4-seal:#F8F8F8;--r4-on-seal:#000;--r4-jade:#F8F8F8;--r4-gold:#F8F8F8;--r4-line:rgba(255,255,255,.10);--r4-pbg:#F8F8F8;--r4-pink:#000;--r4-fill:rgba(255,255,255,.10);--r4-seg:rgba(118,118,128,.32);--r4-thumb:#636366;--accent:#F8F8F8;--red:#FF453A;--fk-fill:#1C1C1E;--fk-fill-f:#2A2A2C;--fk-fill-e:#3A1414;--fk-err:#FF453A;--fk-pri:#F8F8F8;--fk-on-pri:#000;--fk-sec:#2A2A2C;--fk-dis:#2A2A2C;--fk-on-dis:#636366;--fk-sys:rgba(118,118,128,.24);--fk-sys2:rgba(118,118,128,.32);--fk-glass:rgba(40,40,44,.72);--fk-sk1:#1C1C1E;--fk-sk2:#2A2A2C;--fk-clear-x:#1C1C1E;--fk-info-x:#1C1C1E';
  const u1css = `/* ui-1 roam-tab · A1 + A2 (design/ui1-1222 ui1-roam/index.html) */
/* black, white and grey only: the warm R4 skin (.screen.r4s) does not apply to the 漫游 tab */
#phone#phone #stack#stack .screen[data-page="roam"],#phone#phone:has(#stack>.screen[data-page="roam"]:not(.under):not(.leave):not(.out)){${P.ui1Neutral}}
#phone #stack .screen.screen[data-page="roam"]{color:#fff}
.screen.screen[data-page="roam"],.screen.screen[data-page="roam"] .xcxr{background:#000!important}
#phone #stack .screen[data-page="roam"] .xcx-tabs .seg.cyt.cyt-plain,.screen.screen[data-page="roam"] .xcx-tabs .seg{background:none!important;box-shadow:none!important;border:0!important;height:auto!important;padding:0!important;margin:0!important;border-radius:0!important}
.screen.screen[data-page="roam"] .xcx-tabs .seg .thumb{display:none!important}
.screen.screen[data-page="roam"] .xcx-tabs .seg button{flex:0 0 auto!important;height:44px!important;margin:-13px 0!important;padding:0 16px 0 0!important;font:600 14.5px var(--sys)!important;color:#8e8e93!important;border-radius:0!important}
.screen.screen[data-page="roam"] .xcx-tabs .seg button.sel{color:#fff!important}
.screen.screen[data-page="roam"] .u1-tk .st{background-color:#1c1c1e}
.screen.screen[data-page="roam"] .xcx-peek{background:none!important}
.xcxr .xcx-chrome{padding-top:52px}
.xcxr .xcx-ava{width:32px;height:32px;margin-left:0;box-shadow:0 0 0 1.5px #fff}
.xcxr .u1-ava{display:block;width:44px;height:44px;margin:-6px 0 -6px 10px;padding:6px;border:0;background:none;border-radius:22px;cursor:pointer}
.xcxr .xcx-title{margin:14px 16px 0;height:auto;font:700 26px/1.2 var(--sysd);letter-spacing:-.01em}
.xcxr .xcx-tabs{height:auto;padding:14px 16px 0}
.xcxr .xcx-tabs .cyt-plain button{font:600 14.5px var(--sys);padding:0 16px 0 0;min-height:44px;margin:-13px 0 -13px;color:#8e8e93}
.xcxr .xcx-tabs .cyt-plain button.sel{color:#fff}
.u1-stage .map{opacity:1;background-position:center 54%}
.u1-stage .shade{background:linear-gradient(180deg,#000 0,#000 30%,rgba(0,0,0,.25) 46%,rgba(0,0,0,.25) 56%,#000 78%)}
.u1-me{position:absolute;left:50%;top:372px;width:16px;height:16px;margin:-8px;border-radius:50%;background:#fff;border:3.5px solid #000;box-shadow:0 0 0 2px #fff,0 0 0 16px rgba(255,255,255,.12);box-sizing:border-box}
.u1-tks{display:flex;gap:10px;height:auto;overflow-x:auto;scroll-snap-type:x mandatory;padding:12px 16px 0;scroll-padding-left:16px;scrollbar-width:none}
.u1-tks::-webkit-scrollbar{display:none}
.u1-tk{flex:0 0 238px;height:86px;scroll-snap-align:start;border-radius:12px;background:#fff;color:#000;display:flex;overflow:hidden;position:relative;cursor:pointer;transition:transform .18s var(--spring)}
.u1-tk:last-child{margin-right:16px}
.u1-tk:active{transform:scale(.96)}
.u1-tk .st{width:92px;flex:none;position:relative;background:#1c1c1e center/cover;color:#fff;display:flex;align-items:center;justify-content:center}
.u1-tk .st i{position:absolute;left:9px;bottom:6px;font-style:normal;font-size:9.5px;font-weight:700;letter-spacing:.04em;text-shadow:0 1px 3px rgba(0,0,0,.7)}
.u1-tk .te{width:0;border-left:2px dashed #cfcfd3;margin:9px 0}
.u1-tk:before,.u1-tk:after{content:"";position:absolute;left:86px;width:12px;height:12px;border-radius:50%;background:#070707;z-index:2}
.u1-tk:before{top:-6px}.u1-tk:after{bottom:-6px}
.u1-tk .bd{flex:1;min-width:0;padding:0 12px;display:flex;flex-direction:column;justify-content:center}
.u1-tk .bd b{font-size:16.5px;font-weight:700;line-height:1.2}
.u1-tk .bd small{font-size:11.5px;line-height:1.3;color:#6b6b70;margin-top:2px}
/* page dots = a native page control: one 44 pt tall control, a tap left / right of the lit dot goes back / on one ticket */
.u1-dots{height:44px;display:flex;gap:5px;justify-content:center;align-items:center;padding:0 19.5px;margin:-7px auto -17px;width:max-content;min-width:44px;box-sizing:border-box;cursor:pointer;position:relative;z-index:2;border:0;background:none;font:inherit;color:inherit;-webkit-tap-highlight-color:transparent}
.u1-dots:focus-visible{outline:2px solid #fff;outline-offset:-2px;border-radius:22px}
.u1-dots .xcx-dot{width:5px;height:5px;border-radius:3px;background:#48484a;transition:width .3s cubic-bezier(.2,.9,.25,1.05),background .3s}
.u1-dots .xcx-dot.on{width:14px;background:#fff}
@media (prefers-reduced-motion:reduce){.u1-dots .xcx-dot{transition:none}.u1-tk{transition:none}}
.xcxr .xcx-peek-h{height:auto;padding:0 16px 10px;margin:0;font:600 14px var(--sys)}
.xcxr .xcx-peek-tabs{gap:14px}
.xcxr .xcx-peek-tabs button{font:600 14px var(--sys);color:#8e8e93;min-height:44px;margin:-13px 0}
.xcxr .xcx-peek-tabs button.on{color:#fff}
.xcxr .xcx-h{gap:10px;padding:0 16px;height:132px}
.xcxr .xcx-ac{width:228px;height:132px;border-radius:14px}
.xcxr .xcx-ac .sh{background:linear-gradient(180deg,rgba(0,0,0,0) 35%,rgba(0,0,0,.82))}
.xcxr .xcx-ac .tx{left:12px;right:12px;bottom:10px}
.xcxr .xcx-ac .tag,.xcxr .xcx-ac .tag.free,.xcxr .xcx-ac .tag.place{background:#fff;color:#000;border-radius:5px;font:600 10px var(--sys);padding:1.5px 6px;margin-bottom:4px}
.xcxr .xcx-ac b{font:700 15px/1.3 var(--sysd)}
.xcxr .xcx-ac small{margin-top:0;font-size:11px;color:#c7c7cc}
.xcxr .xcx-locate{color:#fff;text-decoration:underline}
.xcxr .xcx-empty{height:132px;margin:0 16px;border-radius:14px}
.u1-pass{flex:1;min-height:0;overflow-y:auto;padding-bottom:110px;scrollbar-width:none;background:#000}
.u1-pass::-webkit-scrollbar{display:none}
.u1-pct{display:flex;align-items:baseline;padding:14px 16px 0;font-weight:700;letter-spacing:-.03em}
.u1-pct b{font-size:52px;line-height:1;font-variant-numeric:tabular-nums}
.u1-pct i{font-style:normal;font-size:22px;margin-left:3px}
.u1-sub{padding:5px 16px 0;font-size:12.5px;color:#8e8e93}
.u1-pct.u1-skel b,.u1-pct.u1-skel i,.u1-sub.u1-skel{color:transparent;background:#1c1c1e;border-radius:8px}
.u1-sub.u1-skel{margin:5px 16px 0;padding:0;width:60%}
.u1-let{margin:14px 16px 0;background:#141416;border-radius:16px;padding:12px 14px}
.u1-let .h{display:flex;gap:10px;align-items:center}
.u1-let .h b{font-size:14.5px;font-weight:700}
.u1-let .q{display:flex;gap:10px;border-top:1px solid #232326;padding:9px 0 0;margin-top:9px;font-size:13px;line-height:1.4}
.u1-let .q em{font-style:normal;color:#8e8e93;width:14px;flex:0 0 auto}
.u1-st4{display:flex;padding:16px 16px 0}
.u1-st4 div{flex:1;min-width:0}
.u1-st4 b{font-size:20px;font-weight:700;font-variant-numeric:tabular-nums}
.u1-st4 small{display:block;font-size:11px;color:#8e8e93}
.u1-sea{display:block;width:calc(100% - 32px);margin:16px 16px 0;background:#141416;border-radius:16px;padding:13px 14px 14px;border:0;color:#fff;text-align:left;cursor:pointer;min-height:44px;font:inherit}
.u1-sea:active{opacity:.8}
.u1-sea .h{display:flex;align-items:baseline;font-size:15px;font-weight:600}
.u1-sea .h em{margin-left:auto;font-style:normal;color:#8e8e93;font-size:13px;font-weight:400;font-variant-numeric:tabular-nums}
.u1-sea .m{display:flex;margin-top:11px}
.u1-sea .med{width:38px;height:38px;flex:none;margin-right:-5px;border-radius:50%;position:relative;display:flex;align-items:center;justify-content:center;font-weight:800;font-size:15px;color:#2f3236;background:radial-gradient(circle at 32% 26%,#ffffff 0,#e9ebee 18%,#b9bdc3 46%,#8e939a 62%,#d6d9dd 78%,#73787f 100%);box-shadow:inset 0 0 0 1.5px rgba(255,255,255,.55),inset 0 -3px 7px rgba(0,0,0,.35),0 0 0 2.5px #141416}
.u1-sea .med:before{content:"";position:absolute;inset:9%;border-radius:50%;border:1.5px solid rgba(60,64,70,.45);box-shadow:inset 0 1px 0 rgba(255,255,255,.7)}
.u1-sea .med span{position:relative;font-family:"Songti SC","STSong",serif;text-shadow:0 1px 0 rgba(255,255,255,.75),0 -1px 0 rgba(0,0,0,.25)}
.u1-sea .med.out{background:#141416;border:1.5px solid #3a3a3a;color:#4a4a4a;box-shadow:0 0 0 2.5px #141416}
.u1-sea .med.out:before{border-color:#2c2c2c;box-shadow:none}
.u1-sea .med.out span{text-shadow:none;color:#4a4a4a}
/* three tiles fit the width (402 pt: 116 pt each), so the third is never cut at the edge */
.u1-tl3{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:10px;padding:16px 16px 0}
.u1-tl3::-webkit-scrollbar{display:none}
.u1-tile{min-width:0;font:600 12.5px var(--sys);color:#fff;background:none;border:0;padding:0;text-align:left;cursor:pointer}
.u1-tile img{width:100%;height:auto;aspect-ratio:1;border-radius:14px;display:block;margin-bottom:6px;background:#fff;object-fit:cover}
.u1-tile:active{transform:scale(.96)}
/* review 12-23 (map states): the main button was orange / green; grey read as switched off, so it is a black disc with a
   white symbol and a black label. The labels under the fog numbers (and the same number rows in the topic, runner and share sheets) are full white
   (follow-up 12-23: white at 70 % was 2.6–3:1 on the mid-grey card). Warnings were orange: white,
   semibold, with a warning symbol. */
.screen[data-page="roam"] .xcx-pact.main i,.screen[data-page="roam"] .xcx-pact.main.go i{background:#000!important;color:#fff!important}
.screen[data-page="roam"] .xcx-pact.main b,.screen[data-page="roam"] .xcx-pact.main.go b{color:#000!important;font-weight:700}
/* the two side labels (更多, 拍照 / 打卡) on the light map: dark neutral grey, about 10:1 */
.screen[data-page="roam"] .xcx-pbar .xcx-pact:not(.main) b{color:#3A3A3C!important}
.screen[data-page="roam"] .xcx-stats3 span{color:#fff!important}
.screen[data-page="roam"] .xcx-risk{display:flex;align-items:flex-start;gap:6px;color:#fff!important;font-weight:600}
.screen[data-page="roam"] .xcx-risk svg{flex:none;margin-top:2px}
`;
  if (!document.getElementById('u1-roam-css')) {
    const s = document.createElement('style'); s.id = 'u1-roam-css'; s.textContent = u1css; document.head.appendChild(s);
  }

  const btn = (label, on, cls) => `<button class="${cls || 'xcx-pri'}"${ui.attrs(on)}>${esc(label)}</button>`;
  const sheet = (title, body, close) => `<div class="xcx-host"><div class="xcx-dim" data-state="${close}" role="button" aria-label="关闭弹窗"></div><div class="xcx-sheet"><div class="xcx-grab"></div><button class="xcx-x x" data-state="${close}" aria-label="关闭弹窗">${I('xmark', 16)}</button><h3>${esc(title)}</h3>${body}</div></div>`;
  const sw = (on) => `<span class="xcx-sw${on ? ' on' : ''}"><i></i></span>`;

  /* ui-1 roam-tab (A1, design/ui1-1222): the mini-program's perforated ticket row, black stubs, game covers on the
     game tickets, page dots that stretch. 城市定向 / 城市大富翁 are TestFlight-only (CheinCityGames.previewBuild);
     state 'app-store' shows the mini-program's three tickets NO.01–NO.03. */
  const UI1 = (n) => 'assets/roam-journey/ui1/' + n;
  const L = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh); // the app's English where the shared dictionary words it differently
  const TK = {
    route: '<svg viewBox="0 0 52 52" width="34" height="34" fill="none" stroke="#fff" stroke-width="3" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="13" cy="39" r="4.5"/><circle cx="39" cy="13" r="4.5"/><path d="M17.5 39H32a6 6 0 0 0 0-12H20a6 6 0 0 1 0-12h14.5"/></svg>',
    map: '<svg viewBox="0 0 24 24" width="32" height="32" fill="none" stroke="#fff" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M3 6.5l6-2.5 6 2.5 6-2.5v13.5l-6 2.5-6-2.5-6 2.5zM9 4v13.5M15 6.5V20"/></svg>',
    team: '<svg viewBox="0 0 24 24" width="32" height="32" fill="none" stroke="#fff" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="9" cy="8.5" r="3.5"/><path d="M2.5 19.5c.6-3.6 3.2-5.5 6.5-5.5s5.9 1.9 6.5 5.5M16 5.3a3.3 3.3 0 010 6.4M18.2 14.5c1.9.8 3 2.5 3.3 5"/></svg>',
  };
  function ticketList(state) {
    const preview = state !== 'app-store';
    const list = [
      { k: 'roam', t: state === 'continue' ? '继续漫游' : '开始漫游', sub: preview ? L('城市迷雾', 'City Mist') : '', art: TK.route, on: { state: 'map' } },
      preview && { k: 'orient', t: '城市定向', sub: '5 条步行路线', img: 'assets/gameplay/cover-9914601.jpg', on: { push: 'orienteering' } },
      preview && { k: 'monopoly', t: '城市大富翁', sub: '走到店门口就能买', img: UI1('monopoly-art.jpg'), on: { push: 'monopoly' } },
      { k: 'map', t: '寻找组队', sub: state === 'teams-live' ? '附近 2 支队伍在组队' : '', art: TK.map, on: { push: 'roam-nearby' } },
      { k: 'team', t: '我的队伍', sub: '', art: TK.team, on: { push: 'my-teams' } },
    ].filter(Boolean);
    return list.map((x, i) => Object.assign(x, { no: 'NO.' + String(i + 1).padStart(2, '0') }));
  }
  function cardIdx(state, list) {
    const want = { 'card-map': 'map', 'card-teams': 'team' }[state];
    const i = want ? list.findIndex((x) => x.k === want) : 0;
    return i < 0 ? 0 : i;
  }

  function tickets(state) {
    const list = ticketList(state);
    const idx = cardIdx(state, list);
    const dots = list.map((x, n) => `<i class="xcx-dot${n === idx ? ' on' : ''}"></i>`).join('');
    const cards = list.map((x) => `<div class="u1-tk" role="button" data-k="${x.k}" aria-label="${esc(x.no + ' ' + x.t + (x.sub ? '，' + x.sub : ''))}"${ui.attrs(x.on)}><div class="st"${x.img ? ` style="background-image:url(${x.img})"` : ''}>${x.art || ''}<i>${x.no}</i></div><div class="te"></div><div class="bd"><b>${esc(x.t)}</b>${x.sub ? `<small>${esc(x.sub)}</small>` : ''}</div></div>`).join('');
    return `<div class="xcx-cards u1-tks" data-card="${idx}">${cards}</div><div class="xcx-dots u1-dots" role="slider" tabindex="0" aria-label="${esc(L('票根', 'Tickets'))}" aria-valuemin="1" aria-valuemax="${list.length}" aria-valuenow="${idx + 1}" aria-valuetext="${esc(L(`第 ${idx + 1} 张，共 ${list.length} 张`, `Ticket ${idx + 1} of ${list.length}`))}">${dots}</div>`;
  }

  function acard(a, on) {
    const tagCls = a.tag === '自由探索' ? ' free' : (a.cat ? ' place' : '');
    return `<div class="xcx-ac" role="button" aria-label="打开 ${esc(a.title || a.name)}"${ui.attrs(on)}><img src="${a.img}" alt=""><div class="sh"></div><div class="tx"><i class="tag${tagCls}">${esc(a.tag || a.cat)}</i><b>${esc(a.title || a.name)}</b><small>${esc(a.meta || a.reason || '')}</small></div></div>`;
  }

  function peek(state) {
    const fold = state === 'fold';
    const city = state === 'city';
    const located = state !== 'locate';
    let body = '';
    if (!fold) {
      if (state === 'denied' || state === 'no-permission') body = `<div class="xcx-empty"><b>当前内容无法查看</b></div>`;
      else if (state === 'error') body = `<div class="xcx-err"><b>出错了</b>${btn('重试', { busy: '', 'busy-then': { state: 'normal' } })}</div>`;
      else if (state === 'loading') body = `<div class="xcx-h" role="status" aria-label="正在读取附近活动"><div class="xcx-ac xcx-sk"></div><div class="xcx-ac xcx-sk"></div></div>`;
      else if (state === 'empty' || state === 'loc-error') body = `<div class="xcx-empty" data-push="roam-nearby" role="button" aria-label="附近暂无活动，打开地图寻找附近活动"><b>附近暂无活动</b><span>打开地图寻找附近活动</span></div>`;
      else if (city) body = `<div class="xcx-h">${CITY.map((p) => acard(p, { state: 'entry-place' })).join('')}</div>`;
      else body = `<div class="xcx-h">${NEAR.map((a) => acard(a, { state: 'entry-activity' })).join('')}</div>`;
    }
    return `<div class="xcx-peek${fold ? ' fold' : ''}"><div class="xcx-peek-h"><div class="xcx-peek-tabs"><button class="${city ? '' : 'on'}" data-state="${state === 'fold' ? 'fold' : 'normal'}">附近活动</button><button class="${city ? 'on' : ''}" data-state="city">本城推荐</button></div>${located ? '' : '<button class="xcx-locate" data-state="normal">开启定位</button>'}<button class="xcx-fold" data-state="${fold ? 'normal' : 'fold'}" aria-label="${fold ? '展开卡片带' : '收起卡片带'}"><i></i></button></div>${body}</div>`;
  }

  /* ui-1 roam-tab (A2): the mini-program passport — percent, today's letter, four totals, the season strip
     (earned = silver, open = outline; taps open the season's stamp page), three picture tiles. The old red seal
     book (R4) is no longer drawn on this tab. */
  const RIDDLES = ['有条路，名字里藏着一个省。把它从头走到尾。', '绕着藏书最多的那栋楼走一整圈。', '找一条没有出口的弄堂，走到底。'];
  const CAT = '<svg viewBox="0 0 30 30" width="30" height="30" aria-hidden="true"><circle cx="15" cy="15" r="15" fill="#2c2c2e"/><path d="M8.5 8l3.8 2.6a9 9 0 015.4 0L21.5 8v8.3a6.5 6.5 0 01-13 0z" fill="#fff"/><circle cx="12.4" cy="15.2" r="1.2"/><circle cx="17.6" cy="15.2" r="1.2"/></svg>';
  function letter() {
    return `<div class="u1-let"><div class="h">${CAT}<b>今天的信</b></div>${RIDDLES.map((t, i) => `<div class="q"><em>${'一二三'[i]}</em><span>${esc(t)}</span></div>`).join('')}</div>`;
  }
  function fogHead(skel) {
    if (skel) return `<div class="u1-pct u1-skel" aria-hidden="true"><b>0.0</b><i>%</i></div><div class="u1-sub u1-skel" aria-hidden="true">走过的街</div>`;
    return `<div class="u1-pct" role="text" aria-label="走过的街 12.4%"><b>12.4</b><i>%</i></div><div class="u1-sub">走过的街 · 6 条走完 · 圈住 2 块</div>`;
  }
  /* season strip — from the stamp data the app already reads (bets-passport P.bp.set). No data → no strip. */
  function season(state) {
    const bp = P.bp && P.bp.set;
    if (!bp || state === 'passport-no-stamps') return '';
    const st = bp.stamps || [];
    if (!st.length) return '';
    const got = st.filter((x) => x.got);
    const open = st.filter((x) => !x.got);
    const show = got.slice(0, 6).concat(open.slice(0, Math.max(1, 7 - Math.min(6, got.length)))).slice(0, 7);
    const name = String(bp.name || '').replace('·', ' · ');
    return `<button class="u1-sea" aria-label="${esc(`${name}，已盖 ${got.length} 枚，共 ${st.length} 枚，打开印章页`)}"${ui.attrs({ push: 'stamp-set' })}><span class="h">${esc(name)}<em>${got.length} / ${st.length} ›</em></span><span class="m" aria-hidden="true">${show.map((x) => `<span class="med${x.got ? '' : ' out'}"><span>${esc(x.g)}</span></span>`).join('')}</span></button>`;
  }

  function passport(state) {
    const tot = (v) => `<div class="u1-st4">${['漫游', '探店', '活跃日', '公里'].map((k, i) => `<div><b>${v[i]}</b><small>${k}</small></div>`).join('')}</div>`;
    if (state === 'passport-loading') {
      return `<div class="u1-pass" aria-busy="true">${fogHead(true)}${letter()}<div role="status" aria-label="正在读取漫游护照">${tot(['—', '—', '—', '—'])}</div></div>`;
    }
    if (state === 'passport-error') {
      return `<div class="u1-pass">${letter()}<div class="xcx-err"><b>漫游护照读取失败</b>${btn('重试', { busy: '', 'busy-then': { state: 'passport' } })}</div></div>`;
    }
    const guest = state === 'signed-out';
    const tiles = [
      ['漫游记录', UI1('tile-log.jpg'), 'roam-history'],
      ['集邮册', UI1('tile-album.jpg'), 'p3-stamp-album'],
      ['探索目标', UI1('tile-goals.jpg'), 'tools-goals'],
    ];
    const tileOn = (to) => (guest ? { push: 'login' } : { push: to });
    const head = guest ? '' : fogHead(false);
    const totals = guest ? '' : tot(['14', '9', '11', '38.2']);
    return `<div class="u1-pass">${head}${letter()}${totals}${guest ? '' : season(state)}<div class="u1-tl3">${tiles.map(([t, img, to]) => `<button class="u1-tile" aria-label="${esc(t)}"${ui.attrs(tileOn(to))}><img src="${img}" alt="">${esc(t)}</button>`).join('')}</div></div>`;
  }

  function banners(state) {
    if (state === 'loc-error') return `<div class="xcx-note"><b>需要定位才能开始漫游</b><p>需要定位权限才能开始漫游</p><div class="row">${btn('去设置', { state: 'normal' })}</div></div>`;
    if (state === 'recover') return `<div class="xcx-note"><b>上次漫游需要确认</b><p>本机漫游记录暂时无法读取，请重试确认</p><div class="row">${btn('确认漫游记录', { busy: '', 'busy-then': { state: 'normal' } })}</div></div>`;
    return '';
  }

  function intro(state) {
    const passOn = state === 'passport' || state === 'passport-loading' || state === 'passport-error' || state === 'passport-no-stamps' || state === 'signed-out';
    const sel = passOn ? 1 : 0;
    const tasks = state === 'tasks' ? `<div class="xcx-tasks"><button class="xcx-x" data-state="passport" aria-label="返回">${I('back', 16)}</button><h3>官方活动任务</h3><div class="xcx-search2">${I('search', 16)}<span>搜索活动名称或城市</span></div><div class="xcx-chips"><b class="on">进行中</b><b>即将上线</b><b>已结束</b><b>我的</b></div><div class="sum">进行中 · 共 0 个活动</div><div class="xcx-empty" style="height:180px"><b>暂无进行中的活动</b></div></div>` : '';
    return `<div class="xcxr${passOn ? ' pp-on' : ''}"><div class="xcx-stage u1-stage" aria-hidden="true"><div class="map" style="background-image:url(assets/gameplay/map-9914601-dark.jpg)"></div><div class="shade"></div><span class="u1-me"></span></div><div class="xcx-chrome"><button class="u1-ava" type="button" data-tab="me" aria-label="打开我的"><img class="xcx-ava" src="${AV}" alt=""></button><div class="xcx-title">漫游</div><div class="xcx-tabs">${ui.seg(['开始漫游', '漫游护照'], sel, 'roamseg', 'plain')}</div></div>${banners(state)}${ui.pane('roamseg', 0, `${tickets(state)}<div class="xcx-gap"></div>${peek(state)}`, sel)}${ui.pane('roamseg', 1, passport(passOn ? state : (state === 'signed-out' ? 'signed-out' : 'passport')), sel)}${overlayIntro(state)}${tasks}</div>`;
  }

  function overlayIntro(state) {
    if (state === 'entry-activity' || state === 'entry-joined') {
      const joined = state === 'entry-joined';
      const teamAct = joined ? '申请加入' : '报名后申请';
      const body = `<div class="xcx-sum"><img src="assets/gameplay/map-9914601-dark.jpg" alt=""><div><b>山阴路城市散步</b><span>周六 14:00 · 虹口</span></div></div>${joined ? '' : btn('去报名', { push: 'activity-detail', params: { id: 'shanyin' } })}<div style="margin-top:10px;color:#a8a8a8">12 人参加</div><div class="xcx-sec"><div class="h">一起参加 · 1 队正在招募</div><div class="xcx-team box" role="button" data-state="entry-team" aria-label="查看队伍 周末小队"><div class="tx"><b>周末小队</b><span>2/6人 · 队长审核</span></div><span class="pill">${teamAct}</span></div></div>${joined ? btn('发起组队', { push: 'activity-detail' }) : ''}<div class="xcx-sec"><div class="h">现场动态</div><div class="xcx-empty" style="height:72px;margin:0"><b>还没有现场动态</b></div></div>`;
      return sheet('山阴路城市散步', body, 'normal');
    }
    if (state === 'entry-team') {
      return sheet('周末小队', `<div class="xcx-team"><span>2/6人</span></div>${btn('申请加入', { push: 'activity-detail' })}`, 'entry-activity');
    }
    if (state === 'entry-place' || state === 'entry-sources') {
      const body = `<div class="xcx-team"><span class="xcx-x" style="position:static">${I('pin', 16)}</span><div class="tx"><b>宝藏街道</b><span>上海市虹口区山阴路</span></div></div><span class="xcx-quote">看里弄与老公寓的门窗细节，把阅读上海的起点放在居民日常里。</span>`;
      return sheet('山阴路', body, 'city');
    }
    return '';
  }

  function pace(state) {
    const far = state === 'pace' || state === 'pace-sources' || state === 'pace-far';
    const open = state === 'pace-sources';
    const done = state === 'pace-done';
    const err = state === 'pace-err';
    const sources = `<button class="xcx-src" data-state="${open ? 'pace' : 'pace-sources'}"><span>资料来源</span><span>${open ? '收起' : '展开'}</span></button>${open ? '<button class="xcx-link" data-toast="已复制资料链接">来源 1</button><p>城瘾地点目录</p>' : ''}`;
    const acts = done
      ? '<div class="xcx-pri" style="opacity:.7">已到达</div>'
      : `<div class="xcx-pace-acts">${btn('确认到点', { state: 'pace-done' })}${btn('导航', { toast: '已打开地图导航' }, 'xcx-pri nav')}</div>`;
    return `<div class="xcx-host" style="background:none"><div class="xcx-sheet"><div class="xcx-grab"></div><button class="xcx-x x" data-state="map" aria-label="关闭地点提示">${I('xmark', 16)}</button><h3>山阴路</h3><p>街道 · 120米</p><p>上海市虹口区山阴路</p><p>鲁迅曾经住过的马路。</p><span class="xcx-quote"><i></i>文学散步的起点。</span>${sources}${far && !done && !err ? '<p class="xcx-hint">靠近后可确认地点</p>' : ''}${acts}${err ? `<p class="xcx-risk">${I('warn', 14)}<span>先移动一小段，建立本次漫游记录后再确认地点。</span></p>${btn('重试', { state: 'pace' })}` : ''}</div></div>`;
  }

  function topCard(state) {
    if (state === 'nearby') {
      return `<div class="xcx-top"><div class="xcx-card"><div class="xcx-row2"><b>内山书店</b><button class="xcx-x" data-state="map" aria-label="还差 180 米才能打卡，走近后再试">${I('chev', 16)}</button></div><div style="color:#a8a8a8;font-size:13px;margin-top:6px">书店 · 260米<span style="margin-left:8px">还差 180 米才能打卡</span><span style="margin-left:8px">未集 · 附近已集 1/4</span><button class="xcx-x" data-state="map" aria-label="关闭附近商家提示" style="margin-left:auto">${I('xmark', 12)}</button></div><div class="xcx-team" style="margin-top:8px"><span style="width:48px;height:48px;border-radius:10px;background:#2c2c2e;flex:none"></span><b style="flex:1">内山书店</b></div><div style="display:flex;gap:6px;align-items:center;color:#a8a8a8;font-size:13px"><i style="width:6px;height:6px;border-radius:50%;background:#fff"></i>1927·鲁迅与内山纪念书局</div></div></div>`;
    }
    if (state === 'event' || state === 'event-paused') {
      return `<div class="xcx-top"><div class="xcx-card"><div class="xcx-row2"><div><span class="k">官方活动 · 到达验证</span><span class="tt">圣诞颂歌</span></div><button class="xcx-x" data-state="map" aria-label="关闭官方活动提示">${I('xmark', 14)}</button></div>${state === 'event-paused' ? `<span class="xcx-risk">${I('warn', 14)}<span>活动暂停：等待运营处理</span></span>` : '<span class="xcx-hint">报名后的到达才计入活动</span>'}<div class="xcx-task"><div><b>走到山阴路</b></div><button class="go" data-toast="先移动建立会话">先移动建立会话</button></div><div class="xcx-task"><div><b>到达指定路口</b><div style="color:#a8a8a8;font-size:12px">集一枚城市签</div></div><span class="done">自动同步</span></div></div></div>`;
    }
    if (state === 'footprint') return `<div class="xcx-top"><div class="xcx-card"><div class="xcx-row2"><span class="k">足迹边缘</span><button class="xcx-x" data-state="map" aria-label="关闭足迹提示">${I('xmark', 14)}</button></div><div style="margin-top:6px">这附近有你走过的路</div></div></div>`;
    if (state === 'prompt') return `<div class="xcx-top"><div class="xcx-card"><span class="k">漫游提示</span><div style="margin-top:6px">沿马路慢慢走，雾会自己散开</div></div></div>`;
    if (state === 'multi') return `<div class="xcx-top"><div class="xcx-card"><div class="xcx-row2"><div><span class="k">附近正在走的人</span><span class="tt">这片街区有 2 个人在点亮</span></div><button class="xcx-x" data-state="map" aria-label="关闭">${I('xmark', 14)}</button></div><div class="xcx-who"><img class="xcx-face" src="${AV}" alt=""><b>阿柚</b><span>12%</span></div><div class="xcx-who"><span class="xcx-face" style="display:grid;place-items:center;background:#2c2c2e">林</span><b>林深</b><span>4%</span></div></div></div>`;
    if (state === 'visit' || state === 'visit-ok') {
      const ok = state === 'visit-ok';
      return `<div class="xcx-top"><div class="xcx-ac" style="width:100%;height:206px;background:#111"><div class="sh"></div><div class="tx"><div style="display:flex;justify-content:space-between"><i class="tag">街道</i><span>40M</span></div><b>山阴路</b><small>到了这一站</small><small>${ok ? '打卡成功 · 可拍照留邮票' : '正在确认打卡'}</small></div></div></div>`;
    }
    return '';
  }

  function mapScreen(state) {
    const shops = state === 'shops' || state === 'shops-error';
    const tips = [];
    if (state === 'map-slow') tips.push(`<div class="xcx-tip" data-state="map" role="button">地图没加载出来 · 重试</div>`);
    if (state === 'idle') tips.push(`<div class="xcx-tip">${I('pin', 14)}原地停留中</div>`);
    if (state === 'map-recover') tips.push(`<div class="xcx-tip" data-busy data-busy-then='{"state":"map"}'>${I('warn', 14)}点亮的格子还没确认 · 确认</div>`);
    if (state === 'offline') tips.push(`<div class="xcx-tip">${I('warn', 14)}网络不稳定，足迹先记在这台手机上</div>`);
    if (state === 'pin-count') tips.push(`<button class="xcx-pin" data-toast="已回到这一带">附近 12 个地点</button>`);
    const search = state === 'search'
      ? `<div class="xcx-host"><div class="xcx-dim" data-state="map" aria-label="收起地址搜索"></div><div class="xcx-sheet"><div class="xcx-search" style="position:relative;top:0;left:0;right:0"><span>路名、门牌号或店名</span></div><p style="color:#a8a8a8;text-align:center;margin-top:24px">这附近没有搜到</p></div></div>`
      : `<div class="xcx-search" data-state="search" role="button" aria-label="输入地址">${I('search', 16)}<span>输入地址</span>${I('filter', 16)}</div>`;
    const live = state === 'live' ? `<div class="xcx-live">${acard({ title: '圣诞颂歌', tag: '城市定向', meta: '西安市碑林区·德福巷出发', img: 'assets/gameplay/xm-xa.jpg' }, { push: 'activity-detail' })}</div>` : '';
    const shop = state === 'shops-error'
      ? `<div class="xcx-shop" style="background:#1c1c1e;color:#fff"><div><b>加载失败</b><div><span>商家没有读出来</span></div>${btn('重试', { state: 'shops' })}</div></div>`
      : (state === 'shops' ? `<div class="xcx-shop"><div style="flex:1"><b>外滩源 1 号</b><span>180 米</span><div><button class="go" data-toast="去这儿">去这儿</button></div></div><img src="assets/flavor-tour.jpg" alt=""></div><div class="xcx-dim" data-state="map" aria-label="收起附近商家"></div>` : '');
    const pcard = shops ? '' : `<div class="xcx-pcard fog"><div class="top"><div class="track"></div><button class="q" data-state="rules" aria-label="查看玩法说明">${I('info', 14)} 0/3</button></div><div class="xcx-stats3"><div><b>0.0%</b><span>走过的街</span></div><div><b>0</b><span>条走完</span></div><div><b>0</b><span>圈住</span></div></div></div>`;
    const running = state === 'idle' || state === 'hold';
    const bar = `<div class="xcx-pbar"><button class="xcx-pact" data-state="more" aria-label="更多，打开工具抽屉"><i>${I('ellipsis', 18)}</i><b>更多</b></button><button class="xcx-pact main${running ? '' : ' go'}" data-state="${running ? 'map' : 'idle'}" aria-label="${running ? '暂停漫游' : '继续漫游'}，长按 3 秒结束本次漫游"><i>${running ? IC.pause : I('play', 22)}</i><b>${state === 'hold' ? '松开取消' : (running ? '暂停' : '继续')}</b></button><button class="xcx-pact" data-state="${state === 'visit-ok' ? 'checkin' : 'cam'}" aria-label="${state === 'visit-ok' ? '完成探店打卡' : '拍摄探索照片'}"><i>${I('camera', 18)}</i><b>${state === 'visit-ok' ? '打卡' : '拍照'}</b></button></div>`;
    let over = '';
    if (state === 'pace' || state === 'pace-far' || state === 'pace-done' || state === 'pace-err' || state === 'pace-sources') over = pace(state);
    if (state === 'more') over = sheet('更多', `<button class="xcx-drow" data-state="multi"><span class="tx">附近正在走的人</span>${I('chev', 14)}</button><button class="xcx-drow" data-state="rules"><span class="tx">玩法说明</span>${I('chev', 14)}</button><button class="xcx-drow" data-state="settings"><span class="tx">设置</span>${I('chev', 14)}</button>`, 'map');
    if (state === 'settings') over = sheet('设置', `<div class="xcx-drow"><span class="tx">迷雾</span>${sw(true)}</div><div class="xcx-drow"><span class="tx">地图样式</span><span class="xcx-kinds"><b>白</b><b class="on">黑</b><b>纸本</b><b>2077</b></span></div><div class="xcx-drow"><span class="tx">减少动态效果</span>${sw(false)}</div><div class="xcx-drow"><span class="tx">附近的人位置分享</span>${sw(true)}</div><button class="xcx-drow" data-toast="去系统设置"><span class="tx">位置权限</span><span>开</span>${I('chev', 14)}</button><button class="xcx-drow" data-toast="去系统设置"><span class="tx">后台持续定位</span><span>关</span>${I('chev', 14)}</button><button class="xcx-drow" data-toast="去系统设置"><span class="tx">到点提醒</span><span>开</span>${I('chev', 14)}</button><button class="xcx-drow" data-state="clear"><span class="tx">清空本机缓存</span>${I('chev', 14)}</button>`, 'more');
    if (state === 'clear') over = sheet('清空本机缓存', `<p>清掉本机的迷雾、足迹和漫游记录 · 已上传的记录保留</p><div style="display:flex;gap:10px">${btn('先不清', { state: 'settings' }, 'xcx-pri')}${btn('清空', { busy: '', 'busy-then': { state: 'map', toast: '已清空本机缓存' } }, 'xcx-pri')}</div>`, 'settings');
    if (state === 'rules') over = sheet('怎么玩', `<p>走近就点亮，别的都不用管</p><div class="xcx-team"><div class="tx"><b>走近店铺 55 米</b><span>这家店自动点亮，周围的雾跟着开一圈</span></div></div><div class="xcx-team"><div class="tx"><b>点亮过的地方能拍照</b><span>照片和一句话投进信箱，换一张别人留的</span></div></div><div class="xcx-team"><div class="tx"><b>别人点亮的地盘贴他自己的颜色</b><span>你的是绿的，同一片区能看见谁在走</span></div></div><p class="xcx-hint">关掉定位就不记录，已经记下的不会丢。</p>`, 'map');
    if (state === 'topic') over = sheet('外滩夜行', `<span class="k">自由探索</span><p>沿外滩把没走过的一段走完。</p><div class="xcx-stats3" style="margin:12px 0"><div><b>4</b><span>个点</span></div><div><b>2.1</b><span>公里</span></div><div><b>1h</b><span>预计</span></div></div>${btn('查看详情', { push: 'topic-detail' })}`, 'map');
    if (state === 'checkin') over = sheet('外滩源 1 号', `<p style="color:#a8a8a8">打完卡，这里还能做两件事</p><button class="xcx-drow" data-push="p3-stamp-camera"><span class="tx">城市贴纸</span>${I('chev', 14)}</button><button class="xcx-drow" data-push="city-stamp"><span class="tx">今日城市签</span>${I('chev', 14)}</button>`, 'map');
    if (state === 'runner') over = sheet('阿柚', `<div class="xcx-who"><img class="xcx-face" src="${AV}" alt=""><div><b>阿柚</b><div style="color:#a8a8a8;font-size:13px">正在附近漫游 · 刚出发</div></div></div><div class="xcx-stats3"><div><b>12%</b><span>地盘</span></div><div><b>2</b><span>探店</span></div><div><b>18:00</b><span>在走</span></div></div><div class="h" style="margin-top:12px">TA 点亮的店</div>${btn('看 TA 的漫游', { push: 'friend-profile' })}`, 'map');
    if (state === 'place-card') over = `<div class="xcx-host"><div class="xcx-dim" data-state="map" aria-label="关闭地点卡"></div><div class="xcx-sheet" style="top:160px;bottom:auto;border-radius:18px;margin:0 16px"><img class="xcx-cover" src="assets/shanghai-slice.jpg" alt=""><h3>山阴路</h3><p>上海市虹口区山阴路</p><div style="display:flex;gap:8px"><button class="xcx-pri" data-toast="已打开地图导航">导航</button><button class="xcx-pri" data-sheet="share">分享</button></div></div></div>`;
    if (state === 'reward') over = sheet('首次发现', `<img class="xcx-cover" src="assets/flavor-tour.jpg" alt=""><h3 style="margin-top:8px">外滩源 1 号</h3><p>选一份见面礼</p><div style="display:flex;gap:8px"><button class="xcx-drow" data-toast="已领取优惠券"><span class="tx">领优惠券</span><span>到店有礼</span></button><button class="xcx-drow" data-toast="已接微任务"><span class="tx">做微任务</span><span>赚探索值</span></button></div><button class="xcx-minor" data-state="map">先继续走</button>`, 'map');
    const cam = state === 'cam' ? `<div class="xcx-cam"><button class="xcx-x" style="position:absolute;left:12px;top:12px" data-state="map" aria-label="关闭取景框">${I('xmark', 16)}</button><span>正在打开相机</span><button class="shutter" data-toast="已拍摄" aria-label="拍照"></button></div>` : '';
    return `<div class="xcxr is-map"><div class="xcx-map light" style="background-image:url(assets/gameplay/map-9914601-light.jpg)"><div class="fog"></div><span class="xcx-me"></span></div>${search}${tips.join('')}${topCard(state)}${live}${shop}${pcard}${bar}${over}${cam}</div>`;
  }

  function settle(state) {
    const err = state === 'arrive-err' ? `<div class="xcx-note" style="margin:12px ${px(38)}"><b>漫游结果需要确认</b><p>结果未保存，请重试</p>${btn('重新提交', { busy: '', 'busy-then': { state: 'arrive' } })}</div>` : '';
    const inc = state === 'arrive-incomplete' ? `<p style="padding:0 ${px(38)};color:#a8a8a8">已确认本次探索值；历史记录不完整，无法显示当次勋章与回顾</p>` : '';
    const share = state === 'share' ? sheet('分享足迹', `<div class="xcx-card" style="background:#121317"><div class="xcx-smap" style="margin:0;height:140px"></div><div class="xcx-stats3" style="margin-top:10px"><div><b>0</b><span>处到达</span></div><div><b>0</b><span>km</span></div><div><b>0%</b><span>探索度</span></div></div></div><p style="text-align:center;color:#a8a8a8">城瘾 · CityFog</p><div class="xcx-kinds" style="justify-content:center;margin:8px 0"><b class="on" style="width:22px;height:22px;border-radius:50%;background:#121317"></b><b style="width:22px;height:22px;border-radius:50%;background:#20283A"></b><b style="width:22px;height:22px;border-radius:50%;background:#3A2A1E"></b><b style="width:22px;height:22px;border-radius:50%;background:#2E2A6B"></b></div><div style="display:flex;justify-content:space-between;align-items:center"><span>谁能看到</span><span class="xcx-kinds"><b class="on">公开</b><b>仅好友</b><b>仅自己</b></span></div><div class="xcx-row" style="height:auto;padding:12px 0"><button class="xcx-pact" data-toast="已发送给微信好友"><i>${I('share', 18)}</i><b>微信好友</b></button><button class="xcx-pact" data-toast="已分享到朋友圈"><i>${I('camera', 18)}</i><b>朋友圈</b></button><button class="xcx-pact" data-toast="已复制文案"><i>${I('pencil', 18)}</i><b>小红书</b></button><button class="xcx-pact" data-toast="已保存到相册"><i>${I('share', 18)}</i><b>保存图片</b></button><button class="xcx-pact" data-toast="更多"><i>${I('ellipsis', 18)}</i><b>更多</b></button></div>`, 'arrive') : '';
    return `<div class="xcxr is-settle"><div class="xcx-settle"><div class="sc"><div class="xcx-sh"><b>自由漫游</b><button class="xcx-x" data-state="normal" aria-label="关闭本次结果">${I('xmark', 18)}</button></div><div class="xcx-hr"></div><span class="xcx-big">0</span><span class="xcx-unit">处到达</span><div class="xcx-grid"><div><b>0.0</b><span>公里</span></div><div><b>00:00</b><span>用时</span></div><div><b>0%</b><span>探索度</span></div><div><b>0</b><span>邮票</span></div><div><b>0</b><span>探索值</span></div><div><b>0</b><span>勋章（枚）</span></div></div>${err}${inc}<div class="xcx-smap" style="background-image:url(assets/gameplay/map-9914601-dark.jpg)"><button class="btn" data-state="passport">${I('route', 14)}查看漫游数据</button></div></div><div class="xcx-cta">${btn('分享', { state: 'share' })}<button class="xcx-minor" data-push="roam-history">漫游记录</button></div></div>${share}</div>`;
  }

  const MAP = new Set(['map', 'paused', 'pace', 'pace-far', 'pace-done', 'pace-err', 'pace-sources', 'nearby', 'event', 'event-paused', 'footprint', 'prompt', 'visit', 'visit-ok', 'multi', 'shops', 'shops-error', 'live', 'map-slow', 'idle', 'map-recover', 'offline', 'more', 'settings', 'clear', 'topic', 'checkin', 'rules', 'runner', 'place-card', 'pin-count', 'reward', 'hold', 'cam', 'search']);
  const SETTLE = new Set(['arrive', 'arrive-err', 'arrive-incomplete', 'share']);

  function render({ state }) {
    if (MAP.has(state)) return mapScreen(state);
    if (SETTLE.has(state)) return settle(state);
    return intro(state || 'normal');
  }

  function stickDock(root) {
    const tb = document.getElementById('tabbar');
    const box = root.querySelector('.xcxr');
    const map = box && (box.classList.contains('is-map') || box.classList.contains('is-settle'));
    const live = [...document.querySelectorAll('#stack > .screen')].filter((x) => !x.classList.contains('leave') && !x.classList.contains('out')).pop();
    if (live !== root) return; // owner-1219f R4: only while the 漫游 root is the top screen (deep links push on top of it)
    if (tb) { tb.classList.add('mp-off'); tb.classList.toggle('hide', !!map); }
  }
  function bind(root) {
    const box = root.querySelector('.xcxr');
    stickDock(root);
    requestAnimationFrame(() => stickDock(root));
    setTimeout(() => stickDock(root), 0);
    root.querySelectorAll('[data-pane="roamseg"] button').forEach((b) => b.addEventListener('click', () => { if (box) box.classList.toggle('pp-on', b.dataset.p === '1'); }));
    const sc = root.querySelector('.xcx-cards');
    const dots = root.querySelectorAll('.xcx-dot');
    if (sc && dots.length) {
      const idx = +(sc.dataset.card || 0);
      // ui-1 A1: one ticket per stop (238 + 10 gap); at the end of the row the last dot lights
      const step = () => { const w = sc.querySelector('.u1-tk'); return w ? w.offsetWidth + 10 : 248; };
      const jump = () => { if (idx) sc.scrollLeft = idx * step(); };
      jump(); requestAnimationFrame(jump);
      const ctl = root.querySelector('.u1-dots');
      let lit = idx;
      sc.addEventListener('scroll', () => {
        const end = sc.scrollLeft >= sc.scrollWidth - sc.clientWidth - 4; const i = end ? dots.length - 1 : Math.round(sc.scrollLeft / step());
        lit = Math.max(0, Math.min(dots.length - 1, i));
        dots.forEach((d, n) => d.classList.toggle('on', n === lit));
        if (ctl) { ctl.setAttribute('aria-valuenow', String(lit + 1)); ctl.setAttribute('aria-valuetext', L(`第 ${lit + 1} 张，共 ${dots.length} 张`, `Ticket ${lit + 1} of ${dots.length}`)); }
      }, { passive: true });
      // page control: tap left / right of the lit dot, or arrow keys, move one ticket (the app's TabView page dots)
      const go = (t) => { t = Math.max(0, Math.min(dots.length - 1, t)); if (t === lit) return; sc.scrollTo({ left: t * step(), behavior: document.getElementById('phone').classList.contains('reduce-motion') ? 'auto' : 'smooth' }); if (P.haptic) P.haptic('light'); };
      if (ctl) {
        ctl.addEventListener('click', (e) => { const d = dots[lit].getBoundingClientRect(); go(lit + (e.clientX < d.left + d.width / 2 ? -1 : 1)); });
        ctl.addEventListener('keydown', (e) => { const t = { ArrowLeft: lit - 1, ArrowDown: lit - 1, ArrowRight: lit + 1, ArrowUp: lit + 1 }[e.key]; if (t === undefined) return; e.preventDefault(); go(t); });
      }
    }
  }

  const states = ['normal', 'passport', 'passport-loading', 'passport-error', 'passport-no-stamps', 'app-store', 'loading', 'empty', 'error', 'city', 'fold', 'locate', 'denied', 'no-permission', 'loc-error', 'recover', 'signed-out', 'continue', 'teams-live', 'card-map', 'card-teams', 'entry-activity', 'entry-joined', 'entry-team', 'entry-place', 'entry-sources', 'tasks', 'map', 'paused', 'hold', 'pace', 'pace-far', 'pace-done', 'pace-err', 'pace-sources', 'nearby', 'event', 'event-paused', 'footprint', 'prompt', 'visit', 'visit-ok', 'multi', 'shops', 'shops-error', 'live', 'map-slow', 'idle', 'map-recover', 'offline', 'pin-count', 'search', 'cam', 'more', 'settings', 'clear', 'rules', 'topic', 'checkin', 'runner', 'place-card', 'reward', 'arrive', 'arrive-err', 'arrive-incomplete', 'share'];
  Object.assign(P.stateNames, {
    passport: '漫游护照', 'passport-loading': '护照读取中', 'passport-error': '护照读取失败', 'passport-no-stamps': '护照 · 没有印章数据', 'app-store': 'App Store 版（三张票根）', city: '本城推荐', fold: '卡片带收起', locate: '未开启定位', 'loc-error': '需要定位', recover: '上次漫游需要确认', continue: '继续漫游', 'teams-live': '有队伍在组队', 'card-map': '打开地图', 'card-teams': '我的队伍', 'entry-activity': '活动弹层', 'entry-joined': '已报名的活动', 'entry-team': '队伍弹层', 'entry-place': '地点弹层', 'entry-sources': '资料来源', tasks: '官方活动任务', paused: '已暂停', hold: '长按结束', pace: '地点卡', 'pace-far': '靠近后确认', 'pace-done': '已到达', 'pace-err': '确认失败', 'pace-sources': '资料来源', nearby: '附近商家', event: '官方活动', 'event-paused': '活动暂停', footprint: '足迹边缘', prompt: '漫游提示', visit: '正在打卡', 'visit-ok': '打卡成功', multi: '附近的人', shops: '商家横滑', 'shops-error': '商家读取失败', live: '地图上的活动', 'map-slow': '地图加载失败', idle: '原地停留', 'map-recover': '点亮未确认', 'pin-count': '附近点数', search: '输入地址', cam: '取景', more: '更多', settings: '设置', clear: '清空缓存', rules: '怎么玩', topic: '主题', checkin: '打卡之后', runner: '别人的漫游', 'place-card': '图钉地点卡', reward: '首次发现', arrive: '结算', 'arrive-err': '结果未保存', 'arrive-incomplete': '记录不完整', share: '分享足迹',
  });

  // ui-1 roam-tab: English for the strings this change added (i18n.js is shared; pages extend window.__EN)
  Object.assign(window.__EN = window.__EN || {}, {
    '5 条步行路线': '5 walking routes', '走到店门口就能买': 'Walk to the door to buy', '冬季 · 老城': 'Winter · Old Town',
    '走过的街 · 6 条走完 · 圈住 2 块': 'Streets walked · 6 finished · 2 enclosed', '附近 2 支队伍在组队': '2 teams forming nearby',
    '护照 · 没有印章数据': 'Passport · no stamp data', 'App Store 版（三张票根）': 'App Store build (three tickets)',
  });

  const def = P.pages.roam;
  def.__r4 = true; // ui-1: black, white and grey only — no warm palette pass on the 漫游 tab HTML
  def.states = states;
  def.refs = { normal: 'xcx/roam__start', passport: 'xcx/roam__passport' };
  def.nav = false;
  def.large = false;
  def.bg = '';
  def.render = render;
  def.bind = (root, ctx) => { bind(root, ctx); P.ui1.greyDOM(root); };
})(window.Proto);
