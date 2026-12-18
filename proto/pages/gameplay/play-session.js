/* gameplay · /pages/play/index — the play runtime (city mode「城市定向」 story stream + free mode「自由探索」 card pack).
   Screens ported from the game prototype (core.js brief/flyover/top bar, stop.js stop sheet, panel tools, finale.js) with
   the mini-program's copy and states (empty mask variants, route banners, finish sheet). A per-session state object S keeps
   progress so answering a stop really marks it done, fills the backpack and moves the chapter on. */
(function (P) {
  'use strict';
  const GP = P.gp; const ui = P.ui; const esc = P.esc; const I = P.icon;
  const S = (GP.S = { done: {}, points: 0, items: [], ci: 0, hints: 0, pack: false, run: true, cur: null, results: {} });
  const ITEMS = ['🍡 一块桂花糕', '📮 旧明信片', '🐾 猫爪贴纸', '🍵 一杯热茶', '🔑 铜钥匙', '🎫 老电影票', '🌿 梧桐叶书签', '📷 胶片一卷'];
  const th = () => GP.theme();
  const allStops = () => GP.stops(th());
  const lookWrap = (inner, extra) => `<div class="${GP.lookClass()}" style="${GP.lookStyle()};--gp-cover:url(${th().cover})${extra || ''}">${inner}</div>`;
  const doneCount = () => allStops().filter((s) => S.done[s.id]).length;
  const playable = () => th().chapters.filter((c) => !c.end);

  GP.onKitDone = (root, o) => {
    const top = GP.top();
    if (!S.cur || S.done[S.cur] || !top || top.dataset.page !== 'play-session' || !root.closest('#sheet')) return;
    S.done[S.cur] = true; S.points += (o && o.points) || 30;
    const tries = +root.dataset.tries || 1;
    S.results[S.cur] = root.dataset.kit === 'branch' ? '已选择' : tries > 1 ? '解开 · 第 ' + tries + ' 次' : '解开';
    if (tries <= 1 && root.dataset.kit !== 'branch') S.items.push(ITEMS[S.items.length % ITEMS.length]);
  };
  GP.onKitContinue = () => {
    P.closeOverlays();
    const top = GP.top(); if (!top || top.dataset.page !== 'play-session') { P.toast('已记在你的收藏里'); return; }
    const last = S.items[S.items.length - 1];
    setTimeout(() => { P.nav.setState('normal'); if (last && S._lastToast !== last) { S._lastToast = last; P.toast('背包 +1 · ' + last.split(' ')[1]); } }, 260);
  };


  /* ---------- mini-program pages/play/index (2026-12-17 owner: rebuild exactly as the mini-program) ----------
     normal = 章节内容全屏态 .chfull (B12: 罗盘 · 进度药丸 · 主题名 · 章名 / 右上 ⋯ / 正文 / 屏底「边走边听」)
     free   = 自由探索卡包 (B13) → free-dealt 六宫格
     task-* = 基础任务半屏 .gp2 (F42–F46), adv-* = cy-advanced-game (F47–F50) */
  const MPD = { topic: '城市定向', chapter: '复兴路微路线 · 梧桐与老洋房', done: 1, total: 1, k: '城市探索', line: '城市线索已点亮',
    freeTopic: '自由探索 · 城市附近发现', freeDesc: '沿城市线索重新发现熟悉街区' };
  const PCX_CSS = `
.pcx{position:absolute;inset:0;background:#000;color:#fff;overflow:hidden;font-family:var(--sys)}
.pcx button{font-family:inherit}
.pcx-dust{position:absolute;inset:0;pointer-events:none}
.pcx-dust i{position:absolute;border-radius:50%;background:#fff}
.pcx-t{position:absolute;left:105px;right:105px;top:50px;z-index:5;line-height:40px;text-align:center;font-size:14px;font-weight:700;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.pcx-hd{position:absolute;left:0;right:0;top:100px;z-index:4;display:flex;align-items:flex-start;gap:12px;padding:0 16px}
.pcx-cmp{flex:none;position:relative;width:44px;height:44px;border-radius:50%;border:0;background:#1C1C1E;color:#C7C7C7;font-size:11px;font-weight:700;display:flex;align-items:center;justify-content:center;cursor:pointer}
.pcx-cmp i{position:absolute;top:6px;right:7px;width:5px;height:5px;border-radius:50%;background:#fff}
.pcx-hud{flex:1;min-width:0;display:flex;align-items:center;padding-top:10px}
.pcx-gp{position:relative;height:24px;padding:0 9px;display:inline-flex;align-items:center;border-radius:999px;overflow:hidden;background:#F2F2F0;color:#000;font-size:11px;font-weight:700}
.pcx-gp i{position:absolute;left:0;right:0;bottom:0;height:3px;background:#000;transform-origin:left}
.pcx-acts{flex:none;display:flex;align-items:center;gap:8px}
.pcx-act{width:44px;height:44px;border-radius:50%;border:0;background:#1C1C1E;color:#fff;display:flex;align-items:center;justify-content:center;cursor:pointer}
.pcx-body{position:absolute;left:32px;right:32px;top:31%;z-index:2;text-align:center;cursor:pointer}
.pcx-k{font-size:11px;line-height:1.4;color:rgba(255,255,255,.62);letter-spacing:.04em}
.pcx-ln{margin-top:8px;font-size:17px;line-height:1.95;color:#fff}
.pcx-walk{position:absolute;left:50%;bottom:58px;z-index:7;transform:translateX(-50%);height:44px;min-width:44px;padding:0 16px;box-sizing:border-box;display:flex;align-items:center;justify-content:center;gap:8px;border:0;border-radius:999px;background:#2C2C2E;color:#fff;font-size:15px;font-weight:600;cursor:pointer;white-space:nowrap}
.pcx-top{position:absolute;left:14px;right:14px;top:156px;z-index:8;display:flex;flex-direction:column;gap:8px}
.pcx-lead{display:flex;align-items:center;justify-content:space-between;gap:8px;min-height:44px;padding:0 14px;border-radius:16px;background:rgba(28,28,30,.86);-webkit-backdrop-filter:blur(20px);backdrop-filter:blur(20px);border:0;color:#C7C7C7;font-size:12px;text-align:left;width:100%;box-sizing:border-box}
.pcx-lead .l{display:flex;align-items:center;gap:6px;min-width:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.pcx-lead .d{flex:none;width:7px;height:7px;border-radius:50%;background:#fff;box-shadow:0 0 7px #fff}
.pcx-lead .w{flex:none;font-size:11px;color:#A8A8A8}
.pcx-lead.retry{justify-content:center;gap:4px;color:#fff;cursor:pointer}
.pcx-coupon{display:flex;align-items:center;gap:10px;padding:12px 14px;border-radius:16px;border:.5px solid rgba(255,255,255,.18);background:rgba(20,20,22,.92);color:#fff;text-align:left;width:100%;cursor:pointer}
.pcx-coupon b{font-size:15px;font-weight:800}.pcx-coupon .c{flex:1}.pcx-coupon .c1{font-size:14px}.pcx-coupon .c2{font-size:12px;color:#A8A8A8;margin-top:2px}
.pcx-empty{position:absolute;inset:0;z-index:20;display:flex;align-items:center;justify-content:center;background:rgba(13,13,13,.94)}
.pcx-empty-card{width:280px;padding:32px 24px;border-radius:20px;background:#1C1C1E;text-align:center;box-sizing:border-box}
.pcx-empty-txt{font-size:14px;line-height:1.6;color:#fff}
.pcx-btn{display:flex;align-items:center;justify-content:center;width:100%;min-height:44px;border:0;border-radius:12px;font-size:15px;font-weight:600;cursor:pointer;background:#F2F2F0;color:#0A0A0A}
.pcx-btn.sec{background:rgba(255,255,255,.1);color:#fff}
.pcx-btn[disabled]{background:rgba(255,255,255,.08);color:rgba(255,255,255,.38);cursor:default}
/* story-map(罗盘 → 大地图) */
.pcx-map{position:absolute;inset:0;z-index:9;background:#0b0d12}
.pcx-map-back{position:absolute;left:16px;top:100px;z-index:3;height:44px;padding:0 16px 0 10px;display:flex;align-items:center;gap:4px;border:0;border-radius:999px;background:rgba(28,28,30,.9);color:#fff;font-size:14px;font-weight:600;cursor:pointer}
.pcx-map-card{position:absolute;left:16px;right:16px;bottom:40px;z-index:3;display:flex;align-items:center;gap:12px;padding:16px;border-radius:20px;background:rgba(28,28,30,.94)}
.pcx-map-card .c{flex:1;min-width:0}.pcx-map-card .k{display:block;font-size:12px;color:#A8A8A8}.pcx-map-card .t{display:block;margin-top:4px;font-size:17px;font-weight:700}
.pcx-map-card .go{flex:none;height:40px;padding:0 16px;border:0;border-radius:999px;background:#F2F2F0;color:#0A0A0A;font-size:14px;font-weight:700;cursor:pointer}
/* cy-walk-mode 边走边听 */
.pcx-wk{position:absolute;inset:0;z-index:12;display:flex;flex-direction:column;padding:0 23px 61px;box-sizing:border-box;background:#08090B;color:#F4F3EE}
.pcx-wk-top{display:flex;align-items:center;justify-content:space-between;gap:10px;min-height:44px;padding-top:100px}
.pcx-wk-ttl{flex:1;text-align:center;font-size:12.5px;font-weight:600;letter-spacing:.08em;color:rgba(244,243,238,.7)}
.pcx-wk-sp{flex:none;width:69px}
.pcx-wk-b{min-width:44px;min-height:44px;padding:0 14px;box-sizing:border-box;display:flex;align-items:center;justify-content:center;border:0;border-radius:22px;font-size:13.5px;font-weight:600;color:#F4F3EE;background:rgba(255,255,255,.1);cursor:pointer}
.pcx-wk-mid{flex:1;display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center}
.pcx-wk-arrow{width:92px;height:92px;margin-bottom:16px;transform:rotate(28deg)}
.pcx-wk-arrow i{display:block;width:100%;height:100%;background:#F4F3EE;clip-path:polygon(50% 8%,84% 84%,50% 66%,16% 84%)}
.pcx-wk-m{font-size:81px;font-weight:700;line-height:1;letter-spacing:-.02em;font-variant-numeric:tabular-nums}
.pcx-wk-u{margin-left:6px;font-size:19px;font-weight:600;color:rgba(244,243,238,.7)}
.pcx-wk-nt{margin-top:14px;font-size:19px;font-weight:700;line-height:1.35}
.pcx-wk-turn{margin-top:6px;font-size:14.5px;line-height:1.4;color:rgba(244,243,238,.72)}
.pcx-wk-ctl{display:flex;justify-content:center;gap:21px}.pcx-wk-ctl .pcx-wk-b{min-width:73px;height:46px;border-radius:23px}
/* 基础任务半屏 .gp2 */
.pcx-mask{position:absolute;inset:0;z-index:30;background:rgba(0,0,0,.55)}
.pcx-gp2{position:absolute;left:0;right:0;bottom:0;z-index:31;height:80%;display:flex;flex-direction:column;box-sizing:border-box;border-radius:20px 20px 0 0;background:#0B0B0D;box-shadow:0 -.5px 0 rgba(255,255,255,.1)}
.pcx-gp2-grab{flex:none;width:38px;height:6px;border-radius:3px;background:#8E8E93;margin:12px auto 4px}
.pcx-gp2-head{flex:none;display:flex;align-items:center;padding:0 16px 4px}
.pcx-gp2-title{flex:1;min-width:0;font-size:18px;font-weight:700;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.pcx-gp2-acts{display:flex;align-items:center;gap:8px}
.pcx-clue{padding:5px 11px;border-radius:999px;background:rgba(255,255,255,.08);border:.5px solid rgba(255,255,255,.14);color:#fff;font-size:11px;font-weight:600;cursor:pointer}
.pcx-gp2-x{width:44px;height:44px;display:flex;align-items:center;justify-content:center;border:0;background:none;color:#fff;cursor:pointer}
.pcx-gp2-scroll{flex:1;min-height:0;overflow-y:auto;scrollbar-width:none}
.pcx-card{margin:8px 16px 0;border-radius:16px;background:#121318;padding:19px;box-shadow:0 1px 2px rgba(0,0,0,.3)}
.pcx-q{display:block;font-size:17px;line-height:1.6;font-weight:600;color:#fff}
.pcx-qimg{display:block;margin-top:16px;width:100%;border-radius:12px}
.pcx-input{display:block;margin-top:19px;width:100%;height:52px;box-sizing:border-box;border:0;border-radius:12px;background:#1E2028;color:#fff;font-size:15.5px;padding:0 16px;outline:none;transition:box-shadow .2s}
.pcx-input.wrong{box-shadow:0 0 0 1.5px #EF4444}
.pcx-input::placeholder{color:#6A7282}
.pcx-opts{margin-top:16px;display:flex;flex-direction:column;gap:8px}
.pcx-opt{display:flex;align-items:center;gap:12px;min-height:52px;border:0;border-radius:12px;background:#1E2028;padding:0 16px;text-align:left;cursor:pointer}
.pcx-opt .k{flex:none;font-size:15.5px;font-weight:700;color:#99A1AF}.pcx-opt .v{flex:1;font-size:14.5px;color:#fff}
.pcx-opt.on{background:#fff}.pcx-opt.on .k,.pcx-opt.on .v{color:#0A0A0A}
.pcx-scan{margin-top:19px;height:140px;border-radius:12px;border:1px dashed #3A3D46;display:flex;align-items:center;justify-content:center;color:#6A7282}
.pcx-photo{margin-top:19px;height:160px;border-radius:12px;border:1px dashed #3A3D46;display:flex;flex-direction:column;gap:8px;align-items:center;justify-content:center;color:#99A1AF;font-size:13.5px;cursor:pointer}
.pcx-fb{margin-top:12px;font-size:13.5px;color:#F75707}
.pcx-right{margin-top:12px;display:flex;align-items:center;gap:6px;font-size:16px;font-weight:700;color:#4ADE80}
.pcx-hint{margin-top:8px;font-size:12.5px;color:#B7B7B7}
.pcx-cap{margin-top:9px;text-align:center;font-size:12px;color:#A8A8A8}
.pcx-ctl{margin-top:16px;display:flex;justify-content:space-between;gap:8px}
.pcx-ctl button{border:0;background:none;padding:0;color:#6A7282;font-size:12.5px;text-decoration:underline;text-align:left;cursor:pointer;line-height:1.5}
.pcx-ctl .ref{font-size:11px;color:#99A1AF}
.pcx-pmeta{margin-bottom:8px;font-size:10px;letter-spacing:2px;color:#8E8E93}
.pcx-popts{display:flex;flex-direction:column;gap:8px;margin-top:16px}
.pcx-popt{display:flex;align-items:center;gap:10px;min-height:44px;padding:0 12px;border:.5px solid rgba(255,255,255,.22);border-radius:10px;background:rgba(255,255,255,.04);color:#fff;font-size:14px;text-align:left;cursor:pointer}
.pcx-popt span{flex:1}.pcx-popt.on{border:1.5px solid #fff;background:rgba(255,255,255,.16)}
.pcx-spacer{height:100px}
.pcx-ctaw{position:relative;flex:none;padding:8px 16px 40px}
.pcx-ctaw::before{content:"";position:absolute;left:0;right:0;top:-32px;height:32px;pointer-events:none;background:linear-gradient(180deg,transparent,#0B0B0D)}
.pcx-cta{display:flex;align-items:center;justify-content:center;width:100%;height:54px;border:0;border-radius:999px;background:#fff;color:#0A0A0A;font-size:16px;font-weight:700;cursor:pointer}
/* cy-advanced-game */
.pcx-agm{position:absolute;inset:0;z-index:30;background:rgba(0,0,0,.4);-webkit-backdrop-filter:blur(2px);backdrop-filter:blur(2px)}
.pcx-ag{position:absolute;left:0;right:0;bottom:0;z-index:31;height:80%;border-radius:20px 20px 0 0;background:rgba(30,26,28,.58);-webkit-backdrop-filter:blur(28px) saturate(1.2);backdrop-filter:blur(28px) saturate(1.2);box-shadow:inset 0 .5px 0 rgba(255,255,255,.16);overflow:hidden;color:#fff}
.pcx-ag-grab{width:36px;height:4px;border-radius:2px;background:rgba(255,255,255,.25);margin:8px auto}
.pcx-ag-head{display:flex;justify-content:space-between;align-items:center;padding:6px 16px 12px}
.pcx-ag-title{font-size:19px;font-weight:800;margin-top:3px}
.pcx-ag-x{width:32px;height:32px;border-radius:50%;border:0;background:rgba(255,255,255,.14);color:#fff;display:flex;align-items:center;justify-content:center;cursor:pointer}
.pcx-ag-scroll{height:calc(100% - 105px);padding:0 14px;box-sizing:border-box;overflow-y:auto;scrollbar-width:none}
.pcx-ag-meta{display:flex;gap:6px;flex-wrap:wrap;margin-bottom:10px}
.pcx-ag-meta span{padding:4px 8px;border-radius:999px;background:rgba(0,0,0,.32);font-size:11px}
.pcx-agc{background:rgba(255,255,255,.07);border:.5px solid rgba(255,255,255,.1);border-radius:12px;padding:14px;margin-bottom:10px}
.pcx-agc-t{display:block;font-size:16px;font-weight:800}
.pcx-agc-s{display:block;color:rgba(255,255,255,.78);font-size:12px;margin:5px 0 9px;line-height:1.6}
.pcx-agc-row{display:flex;align-items:center;justify-content:space-between}
.pcx-agd,.pcx-ago{padding:10px;border-radius:8px;background:rgba(10,10,12,.72);margin:6px 0;display:flex;justify-content:space-between;align-items:center}
.pcx-agd .c{display:flex;flex-direction:column;gap:4px;color:rgba(255,255,255,.78);font-size:12px}.pcx-agd b{color:#fff;font-weight:700}
.pcx-ago{width:100%;box-sizing:border-box;border:1px solid rgba(255,255,255,.16);color:#fff;font-size:12px;cursor:pointer;text-align:left}
.pcx-agm-row{display:flex;align-items:center;gap:7px;flex-wrap:wrap;padding:7px 0;border-bottom:.5px solid rgba(255,255,255,.1)}
.pcx-agm-row:last-of-type{border-bottom:0}
.pcx-agm-row img{width:26px;height:26px;border-radius:50%}.pcx-agm-row .n{flex:1;font-size:12px}
.pcx-agr{width:100%;display:flex;gap:5px;flex-wrap:wrap}
.pcx-agr span{padding:4px 8px;border-radius:999px;background:rgba(255,255,255,.1);color:rgba(255,255,255,.78);font-size:11px;cursor:pointer}
.pcx-agr span.on{background:#fff;color:#0A0A0A}
.pcx-agk{display:flex;align-items:center;gap:7px;padding:7px 0;font-size:12px}.pcx-agk .n{flex:1}
.pcx-ag-ref{border:0;background:none;color:rgba(255,255,255,.78);font-size:12px;cursor:pointer;padding:0}
.pcx-ag .pcx-btn{margin-top:6px}
.pcx-ag-foot{position:absolute;left:0;right:0;bottom:0;padding:10px 14px 30px;border-top:.5px solid rgba(255,255,255,.08);transition:transform .25s,opacity .25s}
.pcx-ag-foot.off{transform:translateY(100%);opacity:0;pointer-events:none}
.pcx-ag-foot .pcx-btn{height:44px;border-radius:12px;font-weight:600}
/* 自由探索 · 卡包 */
.pcx-fx{position:absolute;inset:0;overflow-y:auto;scrollbar-width:none;background:#0A0A0B}
.pcx-fxbg{position:absolute;inset:0;pointer-events:none;overflow:hidden;background:#B4482A}
.pcx-fxbg i{position:absolute;left:-10%;top:-10%;width:120%;height:120%;background:radial-gradient(ellipse 58% 34% at 50% 52%,#08070a 0%,rgba(8,7,10,.92) 46%,rgba(8,7,10,0) 100%),linear-gradient(180deg,#B5492A,#A8452A 60%,#97391f);filter:blur(4px)}
.pcx-fxbg b{position:absolute;inset:0;background:linear-gradient(180deg,rgba(255,255,255,.08) 0%,rgba(255,255,255,.02) 10%,rgba(255,255,255,0) 22%),linear-gradient(180deg,rgba(10,13,19,.62) 0%,rgba(10,13,19,.70) 30%,rgba(10,13,19,.80) 60%,rgba(10,13,19,.88) 100%);transition:opacity .6s}
.pcx-fxbg.pack b{opacity:.18}
.pcx-back{position:absolute;left:16px;top:50px;z-index:22;width:44px;height:44px;border-radius:50%;border:0;background:rgba(255,255,255,.14);color:#fff;display:flex;align-items:center;justify-content:center;cursor:pointer}
.pcx-packwrap{position:absolute;inset:0;z-index:20;display:flex;align-items:center;justify-content:center;cursor:pointer;border:0;background:none;padding:0}
.pcx-pack{position:relative;width:212px;height:370px;transform:rotate(-3.4deg);transform-origin:50% 62%;transition:transform .2s}
.pcx-packwrap:active .pcx-pack{transform:rotate(-1deg) scale(1.03)}
.pcx-pack.burst{animation:pcxSink .6s cubic-bezier(.45,0,.75,.55) forwards}
@keyframes pcxSink{0%{transform:rotate(-1.5deg) scale(1.08)}100%{transform:rotate(-1.5deg) scale(.6) translateY(80px);opacity:0}}
.pcx-pack img{position:absolute;left:0;top:0;width:100%;height:100%;filter:drop-shadow(0 26px 40px rgba(0,0,0,.62))}
.pcx-pack-t{position:absolute;left:26px;right:20px;top:98px;font-size:37px;font-weight:800;line-height:.98;letter-spacing:-1px;color:#0A0A0A;word-break:break-all;text-align:left}
.pcx-pass{position:relative;z-index:1;padding:16px 16px 12px}
.pcx-claim{margin-top:8px;font-size:22px;font-weight:700;line-height:1.3}
.pcx-sub{margin-top:8px;font-size:11px;line-height:1.6;color:#C7C7C7}
.pcx-prow{margin-top:16px;display:flex;align-items:center;gap:12px}
.pcx-ring{position:relative;flex:none;width:74px;height:74px}
.pcx-ring svg{position:absolute;inset:0}
.pcx-ring .c{position:absolute;left:0;right:0;top:50%;transform:translateY(-50%);display:flex;flex-direction:column;align-items:center}
.pcx-ring .n{font-size:17px;font-weight:700;line-height:1}.pcx-ring .l{margin-top:2px;font-size:9px;color:#A8A8A8}
.pcx-meta{flex:1;min-width:0;display:flex;flex-direction:column;gap:5px;font-size:11px;line-height:1.4;color:#A8A8A8}
.pcx-lhd{position:relative;z-index:1;display:flex;align-items:baseline;padding:0 16px 8px}
.pcx-lhd b{font-size:13.5px;font-weight:700}
.pcx-lhd button{margin:-11px 0 -11px auto;width:44px;height:44px;display:flex;align-items:center;justify-content:center;border:0;background:none;color:#C7C7C7;cursor:pointer}
.pcx-grid{position:relative;z-index:1;padding:0 16px 18px;display:flex;flex-wrap:wrap;gap:11px}
.pcx-tile{position:relative;width:calc((100% - 11px) / 2);height:134px;overflow:hidden;border-radius:16px;background:#1C1C1E center/cover;border:0;padding:0;cursor:pointer;text-align:left;animation:pcxDeal .5s cubic-bezier(.2,.8,.2,1) both}
@keyframes pcxDeal{from{opacity:0;transform:translateY(40px) scale(.8) rotate(-6deg)}}
.pcx-tile .sh{position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.05) 30%,rgba(0,0,0,.72))}
.pcx-tile .tags{position:absolute;left:11px;top:11px;right:11px;display:flex;flex-direction:column;align-items:flex-start;gap:4px}
.pcx-tile .chap{padding:3px 8px;border-radius:999px;background:rgba(0,0,0,.45);font-size:10px;color:#fff}
.pcx-tile .biz{display:flex;align-items:center;gap:5px;font-size:10px;color:#fff}
.pcx-tile .biz i{width:5px;height:5px;border-radius:50%;background:#34C759}.pcx-tile .biz i.soon{background:#FF9F0A}.pcx-tile .biz i.closed{background:#8E8E93}
.pcx-tile .c{position:absolute;left:0;right:0;bottom:0;padding:11px}
.pcx-tile .n{display:block;font-size:13.5px;font-weight:700;color:#fff}.pcx-tile .p{display:block;margin-top:4px;font-size:10px;color:rgba(255,255,255,.64)}
.pcx-tile.done{filter:grayscale(1) brightness(.72)}
.pcx-tile.locked{opacity:.55}
.pcx-tile .lock{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;font-size:11px;color:#fff;background:rgba(0,0,0,.35)}
/* tools-sheet 行(proto-rows.wxss) */
.pcx-tools{padding:0 20px;color:#fff}
.pcx-kick{margin:4px 0 12px;font-size:12px;font-weight:600;letter-spacing:.08em;color:rgba(255,255,255,.55)}
.pcx-tc{display:flex;align-items:center;gap:13px;margin:0 0 8px;padding:12px 14px;min-height:58px;box-sizing:border-box;border-radius:18px;background:rgba(127,127,127,.12)}
.pcx-tc[role=button],.pcx-tr[role=button]{cursor:pointer}
.pcx-tc .c,.pcx-tr .c{flex:1;min-width:0}
.pcx-tc b,.pcx-tr b{display:block;font-size:14.5px;font-weight:600;line-height:1.35}
.pcx-tr b{font-weight:500}
.pcx-tc small,.pcx-tr small{display:block;margin-top:2px;font-size:12px;line-height:1.45;color:rgba(255,255,255,.55)}
.pcx-h2{margin:14px 0 8px;font-size:20px;font-weight:700;line-height:1.38}
.pcx-tr{display:flex;align-items:center;gap:13px;padding:13px 0;min-height:46px;box-sizing:border-box;border-top:.5px solid rgba(127,127,127,.18)}
.pcx-tr .v{font-size:12px;color:rgba(255,255,255,.55)}
.pcx-tr .arr{flex:none;width:15px;height:15px;opacity:.45;background:currentColor;-webkit-mask:url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'%3E%3Cpath d='M9 5l7 7-7 7' fill='none' stroke='%23000' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'/%3E%3C/svg%3E") center/100% 100% no-repeat;mask:url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'%3E%3Cpath d='M9 5l7 7-7 7' fill='none' stroke='%23000' stroke-width='2.2' stroke-linecap='round' stroke-linejoin='round'/%3E%3C/svg%3E") center/100% 100% no-repeat}
.pcx-sw{flex:none;position:relative;width:50px;height:31px;border-radius:16px;background:rgba(127,127,127,.35);transition:background .25s;cursor:pointer}
.pcx-sw.on{background:#34C759}
.pcx-sw i{position:absolute;top:3px;left:3px;width:25px;height:25px;border-radius:50%;background:#fff;box-shadow:0 2px 6px rgba(0,0,0,.25);transition:transform .32s cubic-bezier(.3,1.5,.4,1)}
.pcx-sw.on i{transform:translateX(19px)}
.pcx-js{position:absolute;left:0;right:0;bottom:0;z-index:31;max-height:88%;overflow-y:auto;border-radius:28px 28px 0 0;background:#151517;color:#fff}
.pcx-js-x{position:absolute;right:16px;top:16px;width:29px;height:29px;border:0;background:none;color:#fff;display:flex;align-items:center;justify-content:center;cursor:pointer}
.pcx-js-body{padding:12px 16px 46px}
.pcx-js-name{margin-top:19px;font-size:20px;font-weight:700}
.pcx-js-meta{margin-top:8px;font-size:12px;color:#8A93A0}
.pcx-jkv{display:flex;align-items:center;padding:12px 0;border-bottom:1px solid rgba(255,255,255,.07)}
.pcx-jkv[role=button]{cursor:pointer}
.pcx-jkv .k{flex:none;width:62px;font-size:11.5px;color:#8A93A0;white-space:nowrap}
.pcx-jkv .c{flex:1;min-width:0;display:flex;flex-direction:column;margin-left:12px}
.pcx-jkv .t{font-size:13.5px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.pcx-jkv .s{margin-top:2px;font-size:10.5px;color:#6A7282;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.pcx-jkv .arr{flex:none;margin-left:8px;width:10px;height:15px;opacity:.45;border:solid currentColor;border-width:2px 2px 0 0;transform:scale(.6) rotate(45deg)}
.pcx-jkv.locked{opacity:.42}
.pcx-kick{text-align:center}
@media (prefers-reduced-motion:reduce){.pcx-tile,.pcx-pack.burst{animation:none}}
`;
  if (!document.getElementById('pcx-css')) { const st = document.createElement('style'); st.id = 'pcx-css'; st.textContent = PCX_CSS; document.head.appendChild(st); }
  const IC = {
    map: '<svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round" aria-hidden="true"><path d="M3 6.5 9 4l6 2.5L21 4v13.5L15 20l-6-2.5L3 20z"/><path d="M9 4v13.5M15 6.5V20"/></svg>',
    more: '<svg width="16" height="16" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><circle cx="5" cy="12" r="2"/><circle cx="12" cy="12" r="2"/><circle cx="19" cy="12" r="2"/></svg>',
    close: '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><path d="M6 6l12 12M18 6 6 18"/></svg>',
    closeSm: '<svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" aria-hidden="true"><path d="M6 6l12 12M18 6 6 18"/></svg>',
    scan: '<svg width="44" height="44" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linecap="round" aria-hidden="true"><path d="M4 8V6a2 2 0 0 1 2-2h2M16 4h2a2 2 0 0 1 2 2v2M20 16v2a2 2 0 0 1-2 2h-2M8 20H6a2 2 0 0 1-2-2v-2M4 12h16"/></svg>',
    check: '<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" aria-hidden="true"><circle cx="12" cy="12" r="9"/><path d="m8 12.5 2.6 2.5L16 9.5" stroke-linecap="round" stroke-linejoin="round"/></svg>',
  };
  // 远景粒子(.fx-story__dust 画布的静态替身):固定种子,每次渲染位置一致
  const dust = (() => { let s = 7; const r = () => ((s = (s * 9301 + 49297) % 233280) / 233280); let h = ''; for (let i = 0; i < 64; i++) { const z = r(); h += `<i style="left:${(r() * 100).toFixed(1)}%;top:${(r() * 100).toFixed(1)}%;width:${z > 0.85 ? 2.5 : 1.5}px;height:${z > 0.85 ? 2.5 : 1.5}px;opacity:${(0.12 + r() * 0.35).toFixed(2)}"></i>`; } return `<div class="pcx-dust" aria-hidden="true">${h}</div>`; })();

  /* 章节内容全屏态(故事流)。banner = 顶部栈(带领行进条 / 重试条 / 券 toast) */
  function chfull(banner, hideWalk) {
    return `<div class="pcx" data-pcx="story">${dust}
      <div class="pcx-t">${esc(MPD.topic)} · ${esc(MPD.chapter)}</div>
      <div class="pcx-hd">
        <button class="pcx-cmp" data-state="map" aria-label="罗盘，轻点切到地图">N<i></i></button>
        <div class="pcx-hud"><span class="pcx-gp" aria-label="第 ${MPD.done} / ${MPD.total} 站">${MPD.done}/${MPD.total}<i style="transform:scaleX(${MPD.done / MPD.total})"></i></span></div>
        <div class="pcx-acts"><button class="pcx-act" data-sheet="tools" aria-label="游玩工具">${IC.more}</button></div>
      </div>
      ${banner ? `<div class="pcx-top">${banner}</div>` : ''}
      <div class="pcx-body" data-toast="已读到这一段的末尾" role="button" tabindex="0"><div class="pcx-k">${esc(MPD.k)}</div><div class="pcx-ln">${esc(MPD.line)}</div></div>
      ${hideWalk ? '' : `<button class="pcx-walk" data-state="walk" aria-label="边走边听">${IC.map}<span>边走边听</span></button>`}
    </div>`;
  }
  /* 旅程手记(半屏 + 一行行 .jkv;未点亮的站不给展开入口) */
  const jsheet = () => `<div class="pcx-mask" style="background:rgba(0,0,0,.62)" data-state="normal" aria-label="合上旅程手记"></div><div class="pcx-js" role="dialog" aria-label="旅程手记"><div class="pcx-gp2-grab" style="width:38px;height:4px;margin:10px auto 16px"></div><button class="pcx-js-x" data-state="normal" aria-label="合上旅程手记">${IC.closeSm}</button>
    <div class="pcx-js-body"><div class="pcx-js-name">旅程手记</div><div class="pcx-js-meta">${esc(MPD.chapter)}</div>
    ${[['第 1 站', '复兴西路口', '梧桐树下的第一块门牌，铜牌上刻着 1932。', false], ['未到', '武康路口老洋房', '', true]].map(([k, t, sub, lock]) => `<div class="pcx-jkv${lock ? ' locked' : ''}"${lock ? '' : ' role="button" tabindex="0" data-state="story" aria-label="展开' + k + '"'}><span class="k">${k}</span><span class="c"><span class="t">${t}</span>${sub ? `<span class="s">${sub}</span>` : ''}</span>${lock ? '' : '<span class="arr" aria-hidden="true"></span>'}</div>`).join('')}</div></div>`;
  /* .play-empty 兜底幕布 */
  const mask = (tip, btns) => `<div class="pcx">${dust}<div class="pcx-empty"><div class="pcx-empty-card"><div class="pcx-empty-txt">${esc(tip)}</div>${btns.map(([t, on, sec], i) => `<button class="pcx-btn${sec ? ' sec' : ''}" style="margin-top:${i ? 12 : 20}px"${GP.a(on)}>${esc(t)}</button>`).join('')}</div></div></div>`;

  /* 罗盘小地图 → 大地图 .story-map */
  const storyMap = () => `<div class="pcx-map">${GP.map({ img: 'assets/gameplay/map-9914601-dark.jpg', pins: GP.routePins, done: 0, streets: false, ps: 0.6, me: { x: GP.routePins[0].x - 3, y: GP.routePins[0].y + 2 } })}
    <button class="pcx-map-back" data-state="normal" aria-label="收起地图，回到故事">${I('back', 18)}<span>回到故事</span></button>
    <div class="pcx-map-card"><div class="c"><span class="k">第一章 · 下一站 · 320 m</span><span class="t">武康路口老洋房</span></div><button class="go" data-gp="tn-open" data-tn="story" aria-label="用微信地图导航到武康路口老洋房">导航去这里</button></div></div>`;

  /* cy-walk-mode 边走边听 */
  const walk = () => `<div class="pcx-wk"><div class="pcx-wk-top"><button class="pcx-wk-b" data-state="normal">看全文</button><span class="pcx-wk-ttl">第一章 · 边走边听</span><span class="pcx-wk-sp"></span></div>
    <div class="pcx-wk-mid"><div class="pcx-wk-arrow" aria-hidden="true"><i></i></div><div><span class="pcx-wk-m">320</span><span class="pcx-wk-u">米</span></div><div class="pcx-wk-nt">下一站 · 武康路口老洋房</div><div class="pcx-wk-turn">步行约 5 分钟</div></div>
    <div class="pcx-wk-ctl"><button class="pcx-wk-b" data-gp="tn-open" data-tn="story">导航</button><button class="pcx-wk-b" data-state="task-text">我已到达</button></div></div>`;

  /* 基础任务半屏 .gp2(vm 1 文字 / 2 拍照 / 3 选项 / 4 扫码 / 6 偏好题组) */
  const TASKS = {
    'task-text': { title: '门牌线索', cta: '提交', body: () => `<span class="pcx-q">铜牌上写着哪一年?</span><img class="pcx-qimg" src="assets/xcx/route_city_cover.jpg" alt="题目配图" data-sheet="lightbox"><input class="pcx-input" data-pcx-in value="1932" placeholder="把你找到的字填在这里" aria-label="答案"><div data-pcx-fb></div><div class="pcx-hint">提示 1 · 留意入口右侧</div><div class="pcx-cap">当前最高 90 解谜分</div>
      <div class="pcx-ctl"><button data-pcx-hint>看提示（2/2）</button><button data-dialog='${esc(JSON.stringify({ title: '揭示答案？', msg: '这一站记为「看了答案」，解谜分减半。', ok: '揭示答案', then: { toast: '答案：1932' } }))}'>实在解不出，揭示答案</button><button class="ref" data-sheet="lightbox">现场被围挡/找不到？查看实景参考图继续</button></div>` },
    'task-photo': { title: '城市颜色采样', cta: '重新拍摄', ctaAttr: 'data-toast="已重新拍摄"', body: () => '<span class="pcx-q">拍一张能代表此刻心情的城市细节</span>' },
    'task-choice': { title: '街区观察', cta: '提交', body: () => `<span class="pcx-q">这座建筑最接近哪种风格?</span><img class="pcx-qimg" src="assets/xcx/route_city_cover.jpg" alt="题目配图" data-sheet="lightbox"><div class="pcx-opts">${[['A', '装饰艺术'], ['B', '现代主义'], ['C', '新古典主义']].map(([k, v], i) => `<button class="pcx-opt${i ? '' : ' on'}" data-pcx-opt="${k}"><span class="k">${k}</span><span class="v">${v}</span></button>`).join('')}</div><div data-pcx-fb></div>
      <div class="pcx-ctl"><button data-pcx-hint>看提示（1/2）</button><button class="ref" data-sheet="lightbox">现场被围挡/找不到？查看实景参考图继续</button></div>` },
    'task-scan': { title: '现场暗号', cta: '扫码', ctaAttr: 'data-busy data-busy-then=\'{"toast":"已扫到现场二维码"}\'', body: () => `<span class="pcx-q">扫描现场的二维码</span><div class="pcx-scan">${IC.scan}</div>` },
    'task-pref': { title: '今天想怎样探索?', cta: '下一题', ctaAttr: 'data-pcx-next', body: () => `<div class="pcx-pmeta">装机校准 1 / 2</div><span class="pcx-q">你更喜欢哪种节奏?</span><div class="pcx-popts">${['慢慢看细节', '连续完成挑战'].map((t, i) => `<button class="pcx-popt${i ? '' : ' on'}" data-pcx-popt><span>${t}</span>${i ? '' : IC.check}</button>`).join('')}</div>` },
  };
  const gp2 = (st) => { const t = TASKS[st]; return `<div class="pcx-mask" data-state="normal" aria-label="关闭任务"></div><div class="pcx-gp2" role="dialog" aria-label="${esc(t.title)}"><div class="pcx-gp2-grab"></div>
    <div class="pcx-gp2-head"><span class="pcx-gp2-title">${esc(t.title)}</span><div class="pcx-gp2-acts"><button class="pcx-clue" data-sheet="cluebook" aria-label="打开线索册">线索册</button><button class="pcx-gp2-x" data-state="normal" aria-label="关闭任务">${IC.close}</button></div></div>
    <div class="pcx-gp2-scroll"><div class="pcx-card">${t.body()}</div><div class="pcx-spacer"></div></div>
    <div class="pcx-ctaw"><button class="pcx-cta" ${t.ctaAttr || 'data-pcx-submit'}>${esc(t.cta)}</button></div></div>`; };

  /* cy-advanced-game(高级玩法面板),压在自由探索卡包页上 */
  const ADV = {
    'adv-random': { title: '城市随机卡', meta: ['进行中', '得分 40'], ready: true, body: () => `<div class="pcx-agc"><span class="pcx-agc-t">随机卡</span><span class="pcx-agc-s">已翻开 2 / 2</span>${[['行动', '去找一扇蓝色的门'], ['加成', '和同行者交换一个发现']].map(([l, c]) => `<div class="pcx-agd"><div class="c"><b>${l}</b><span>${c}</span></div></div>`).join('')}<button class="pcx-btn" disabled>翻开一张</button></div>` },
    'adv-branch': { title: '钟楼分支剧情', meta: ['进行中', '得分 20'], ready: false, body: () => `<div class="pcx-agc"><span class="pcx-agc-t">钟声之后</span><span class="pcx-agc-s">旧钟楼传来第三声回响，你决定从哪条巷子继续？</span>${[['沿河岸追光', 10], ['进旧街找门牌', 20]].map(([l, s]) => `<button class="pcx-ago" data-pcx-choose="${s}"><span>${l}</span><span>+${s}</span></button>`).join('')}</div>` },
    'adv-multi': { title: '三人城市协作', meta: ['进行中', '得分 60'], ready: false, body: () => `<div class="pcx-agc"><span class="pcx-agc-t">多人协作</span><span class="pcx-agc-s" style="margin-bottom:0">已完成 1 / 3 轮</span><span class="pcx-agc-s" data-pcx-role>我的角色：待分配</span>${['林野', '阿青', '我'].map((n) => `<div class="pcx-agm-row"><img src="assets/xcx/d_profile.png" alt=""><span class="n">${n}</span><div class="pcx-agr">${['侦察员', '记录员'].map((r) => `<span role="button" tabindex="0" data-pcx-assign="${r}" data-who="${n}">${r}</span>`).join('')}</div></div>`).join('')}<button class="pcx-btn" style="margin-top:10px" data-busy data-busy-then='{"toast":"已完成本轮 · 2 / 3"}'>完成我的当前轮次</button></div>` },
    'adv-board': { title: '街区积分赛', meta: ['进行中', '得分 120'], ready: true, body: () => `<div class="pcx-agc"><div class="pcx-agc-row"><span class="pcx-agc-t">排行榜</span><button class="pcx-ag-ref" data-busy data-busy-then='{"toast":"榜单已刷新"}'>刷新</button></div><div style="margin-top:6px">${[[1, '河岸记录者', 1280], [2, '街巷观察员', 1160], [3, '我', 980]].map(([r, n, v]) => `<div class="pcx-agk"><span>${r}</span><span class="n">${n}</span><span>${v}</span></div>`).join('')}</div></div>` },
  };
  const adv = (st) => { const a = ADV[st]; return `<div class="pcx-agm" data-state="free" aria-label="关闭高级玩法"></div><div class="pcx-ag" role="dialog" aria-label="${esc(a.title)}"><div class="pcx-ag-grab"></div>
    <div class="pcx-ag-head"><span class="pcx-ag-title">${esc(a.title)}</span><button class="pcx-ag-x" data-state="free" aria-label="关闭高级玩法">${IC.closeSm}</button></div>
    <div class="pcx-ag-scroll"><div class="pcx-ag-meta">${a.meta.map((m) => `<span>${m}</span>`).join('')}</div>${a.body()}<div style="height:75px"></div></div>
    <div class="pcx-ag-foot${a.ready ? '' : ' off'}" data-pcx-foot><button class="pcx-btn" data-state="free">继续基础任务</button></div></div>`; };

  function flight() {
    const t = th();
    return `<div class="gameplay-full" style="background:#0b0d12">${GP.map({ img: 'assets/gameplay/map-9914601-dark.jpg', pins: GP.routePins, done: GP.routePins.length - 2, streets: false, color: '#F2E6CF', ps: 0.6 })}<span class="gameplay-pill" style="position:absolute;top:64px;left:50%;transform:translateX(-50%)">${allStops().length} / ${allStops().length} 关</span><span class="gameplay-sub" style="position:absolute;right:12px;bottom:8px;font-size:12px">© OpenStreetMap 贡献者</span>
      <div class="gameplay-card gameplay-rise" style="position:absolute;left:16px;right:16px;bottom:40px;background:rgba(22,22,26,.92);backdrop-filter:blur(20px);animation-delay:1.6s"><div class="gameplay-k" style="text-align:center">${esc(t.city)} · 一条步行路线</div><div class="gameplay-h2" style="text-align:center">${esc(t.name)}</div><div class="gameplay-stats" style="justify-content:space-around">${GP.stat(t.km, '公里')}${GP.stat(t.mins, '分钟')}${GP.stat(allStops().length, '站')}${GP.stat(allStops().length - 1, '个玩法')}</div>
      ${playable().map((c, i) => `<div class="between" style="padding:7px 0;font-size:13px"><span><span class="gameplay-pill" style="height:22px;width:22px;padding:0;justify-content:center;margin-right:8px">${GP.cn(i + 1)}</span>${esc(c.name)}</span><span class="gameplay-sub">${GP.chapterStops(t, i).length} 站</span></div>`).join('')}
      <button class="btn primary" style="margin-top:12px" data-state="gate">进入第一章</button></div></div>`;
  }
  function gate() {
    const t = th(); const c = t.chapters[S.ci] || t.chapters[0];
    return `<div class="gameplay-full gameplay-flip" style="display:grid;place-items:center;padding:24px" data-gp="gate-open"><div class="in gameplay-rise" style="width:100%"><div class="gameplay-card" style="padding:0;overflow:hidden;cursor:pointer"><div style="height:280px;background:url(assets/gameplay/ch-${c.id}.jpg) center/cover,#222"></div><div style="padding:20px"><div class="gameplay-k">${S.ci === 0 ? '序章' : '第' + GP.cn(S.ci + 1) + '章'}</div><div class="gameplay-h1">${esc(c.name)}</div><p class="gameplay-sub" style="font-size:13px;line-height:1.6">${esc(c.desc)}</p><div class="gameplay-sub" style="text-align:center;margin-top:12px">轻点翻开这一章</div></div></div></div></div>`;
  }
  function story() {
    const s = allStops().find((x) => x.id === S.story) || allStops()[0];
    return lookWrap(`<div class="gameplay-full" style="display:grid;align-items:end;padding:16px 16px 36px"><div style="position:absolute;inset:0;background:url(assets/gameplay/ch-9914611.jpg) center/cover;opacity:.25"></div><div class="gameplay-card gameplay-rise" style="background:var(--gp-bg);border:1px solid rgba(255,255,255,.1)"><button class="gameplay-sheetx" data-state="normal" aria-label="关闭">${I('xmark', 14)}</button><div class="gameplay-k">第 ${s.num} 站 · 故事</div><div class="gameplay-h2">${esc(s.name)}</div><p class="gameplay-p" style="font-size:15px">${esc(s.story)}</p><p class="gameplay-p" style="font-size:15px;opacity:.8">${esc(s.pass)}</p><button class="btn primary" data-state="normal">回到故事</button></div></div>`);
  }
  function finish(ended) {
    const t = th(); const d = doneCount() || (ended ? 5 : allStops().length); const all = !ended;
    const today = new Date(); const wk = '日一二三四五六'[today.getDay()];
    return `<div style="background:#000;min-height:100%;padding-bottom:30px"><div class="gameplay-hud" style="background:none"><button class="glass-btn" data-back aria-label="返回">${I('back', 21)}</button><span class="t"></span><button class="glass-btn" data-sheet="share" aria-label="分享">${I('share', 19)}</button></div>
      <div class="pad"><div style="height:220px;border-radius:22px;overflow:hidden;position:relative">${GP.map({ img: 'assets/gameplay/map-9914601-dark.jpg', pins: GP.routePins, done: all ? 7 : d - 1, streets: false })}</div><div class="row" style="margin:10px 0"><button class="btn secondary" data-toast="已保存到相册">保存图片</button><button class="btn primary" data-sheet="share">分享</button></div>
      <div class="gameplay-sub">${today.getMonth() + 1}月${today.getDate()}日 周${wk} · ${esc(t.name)}</div><div class="between" style="align-items:flex-end"><div class="gameplay-h1" style="font-size:28px">${all ? esc(t.name) : '步高里牌楼下的重逢'}</div><span class="gameplay-pill ${all ? 'white' : ''}">${all ? '已通关' : '已结束'}</span></div>
      <div style="display:grid;grid-template-columns:1.4fr 1fr 1fr;gap:6px;margin:22px 0;align-items:end"><div><b style="font:italic 800 96px/0.9 var(--cond)" class="gameplay-count" data-to="${d}">0</b><div class="gameplay-sub">点亮站点</div></div><div>${GP.stat('1:42', '用时')}${GP.stat(t.km + ' km', '距离')}</div><div>${GP.stat(S.points || 480, '解谜分')}<span class="gameplay-sub">个人最佳 520</span></div></div>
      <div class="gameplay-card" style="background:#1C1C1E;margin-bottom:12px"><div class="gameplay-k">本局结局</div><div class="gameplay-h2">结局 · 今天不用猫主持</div><p class="gameplay-sub" style="font-size:13px;line-height:1.6;margin:0">四点二十，门楼底下不用胖猫当借口，她笑盈盈地把三位街坊请来碰了杯热茶。</p></div>
      <div class="gameplay-k" style="margin:18px 0 6px">他们怎么看你</div>${[['周伯', '“顺路的人，都是好邻居。”'], ['林眠', '“第四十八页，我画你。”'], ['小苏', '“下周四你还值班吗？”']].map(([n, q]) => `<div class="gameplay-kv"><b>${n}</b><span>${q}</span></div>`).join('')}
      <div class="gameplay-k" style="margin:18px 0 6px">每一站</div>${allStops().map((s) => `<div class="gameplay-kv"><span>第 ${s.num} 站 · ${esc(s.name)}</span><b>${S.done[s.id] ? esc(S.results[s.id] || '解开') : all ? '解开' : '跳过'}</b></div>`).join('')}
      <div class="gameplay-k" style="margin:18px 0 6px">城市探索</div><div class="gameplay-card"><div class="between"><b>探索值 +${(S.points || 480) / 10}</b><span class="gameplay-sub">再完成 2 个到 5 个主题</span></div><div class="gameplay-progress" style="margin-top:10px"><i style="width:60%"></i></div></div>
      ${ui.group([{ icon: 'book', title: '回看旅程手记', on: { state: 'journal' } }, { icon: 'medal', title: '本局成绩', sub: '暂列第 3 名', on: { push: 'orient-score' } }, { icon: 'star', title: '我的游玩记录', on: { push: 'order-list' } }, { icon: 'route', title: '再玩一次', on: { dialog: { title: '再玩一次？', msg: '会开启新的一局，这一局的记录保留在游玩记录里。', ok: '开始新一局', then: { state: 'intro' } } } }]).replace('class="group"', 'class="group" style="margin:16px 0"')}
      <div class="gameplay-k" style="margin:18px 0 6px">附近下一程</div><div class="gameplay-card gameplay-tap" style="display:flex;gap:12px" data-push="topic-detail" data-params='{"id":"t2"}'><div style="width:84px;height:84px;border-radius:12px;background:url(assets/gameplay/cover-9913601.jpg) center/cover;flex:0 0 auto"></div><div style="flex:1"><b>七封信</b><div class="gameplay-sub">上海 · 纸本 · 100 分钟</div><div class="between" style="margin-top:12px"><b>¥49</b><span class="gameplay-pill white">查看票价并购票</span></div></div></div></div>
      <div class="gameplay-dock" style="--gp-bg:#000">${all ? '<button class="btn primary" data-gp="settle">查看成绩</button><button class="btn" style="background:none;color:#fff" data-back>继续</button>' : '<button class="btn primary" data-back>继续</button>'}</div></div>`;
  }
  /* 自由探索(mode 2)首屏:开包前屏上只有一个包 + 返回;开包后通行证头 + 「探索节点」六宫格 */
  const FX_TILES = [
    { n: '一只猫咖啡', p: '手冲一杯 · 店猫陪坐', img: 'ch-9914611', chap: '第一章', open: '营业中', st: '', done: true },
    { n: '慎成里面包房', p: '下午茶套餐 · 葱油卷', img: 'ch-9914612', chap: '第二章', open: '营业中', st: '' },
    { n: '嘉澜庭花店', p: '一束小花 · 第 48 页', img: 'ch-9914613', chap: '第三章', open: '即将打烊', st: 'soon' },
    { n: '永嘉路照相馆', p: '一张老照片明信片', img: 'cover-9914301', chap: '第四章', open: '营业中', st: '' },
    { n: '老洋房茶室', p: '一壶单丛 · 花园位', img: 'cover-9914001', chap: '第五章', open: '休息中', st: 'closed' },
    { n: '步高里书店', p: '旧书换书 · 一枚书签', img: 'cover-9913601', chap: '第六章', locked: true },
  ];
  function free(dealt) {
    const bg = `<div class="pcx-fxbg${dealt ? '' : ' pack'}" aria-hidden="true"><i></i><b></b></div>`;
    if (!dealt) {
      return `<div class="pcx-fx" style="overflow:hidden">${bg}<button class="pcx-back" data-back aria-label="返回">${I('back', 20)}</button>
        <button class="pcx-packwrap" data-gp="pcx-pack" aria-label="打开卡包"><div class="pcx-pack"><img src="assets/xcx/pack-foil.png" alt=""><div class="pcx-pack-t">${esc(MPD.freeTopic)}</div></div></button></div>`;
    }
    const done = FX_TILES.filter((t) => t.done).length; const total = FX_TILES.length;
    const seg = 360 / total; const r = 32; const C = 2 * Math.PI * r;
    const arcs = FX_TILES.map((t, i) => `<circle cx="37" cy="37" r="${r}" fill="none" stroke="${i < done ? '#fff' : 'rgba(255,255,255,.18)'}" stroke-width="5" stroke-dasharray="${(C * (seg - 8)) / 360} ${C}" transform="rotate(${-90 + i * seg + 4} 37 37)"/>`).join('');
    return `<div class="pcx-fx">${bg}<div style="height:100px"></div>
      <div class="pcx-pass"><div class="pcx-claim">${esc(MPD.freeTopic)}</div><div class="pcx-sub">${esc(MPD.freeDesc)}</div>
        <div class="pcx-prow"><div class="pcx-ring"><svg viewBox="0 0 74 74" aria-hidden="true">${arcs}</svg><div class="c"><span class="n">${done}/${total}</span><span class="l">已完成</span></div></div>
        <div class="pcx-meta"><span>${playable().length} 章 · ${total} 家商家</span></div></div></div>
      <div class="pcx-lhd"><b>探索节点</b><button data-sheet="tools" aria-label="游玩工具">${IC.more}</button></div>
      <div class="pcx-grid">${FX_TILES.map((t, i) => `<button class="pcx-tile${t.done ? ' done' : ''}${t.locked ? ' locked' : ''}" style="background-image:url(assets/gameplay/${t.img}.jpg);animation-delay:${i * 0.07}s" ${t.locked ? `data-toast="前路未知 · 走近后解锁"` : t.done ? `data-toast="${esc(t.n)} · 已体验"` : `data-push="play-merchant"`} aria-label="${esc(t.n)}"><span class="sh"></span>${t.locked ? `<span class="lock">${I('lock', 14)}<span>前路未知</span></span>` : `<span class="tags"><span class="chap">${t.chap}</span>${t.done ? '' : `<span class="biz"><i class="${t.st}"></i>${t.open}</span>`}</span>`}<span class="c"><span class="n">${esc(t.n)}</span><span class="p">${esc(t.p)}</span></span></button>`).join('')}</div></div>`;
  }

  P.page({
    id: 'play-session', title: '游玩', area: '玩法', route: '/pages/play/index',
    states: ['normal', 'loading', 'free', 'free-dealt', 'map', 'walk', 'task-text', 'task-photo', 'task-choice', 'task-scan', 'task-pref', 'adv-random', 'adv-branch', 'adv-multi', 'adv-board', 'journal', 'story', 'success', 'ended', 'gate', 'hold', 'flight', 'lead', 'lead-follow', 'lead-ended', 'lead-retry', 'coupon', 'offline', 'face-down', 'face-down-on', 'face-down-done', 'chapter-video', 'board-empty', 'clues-empty', 'team-consent', 'missing-param', 'need-pass', 'signed-out', 'error', 'signup', 'empty', 'nav', 'nav-arrive', 'nav-reroute', 'nav-weak', 'nav-paused'],
    refs: { normal: 'B12-play-classic', free: 'B13-play-free', 'task-text': 'F42-game-text-answer', 'task-photo': 'F43-game-photo-proof', 'task-choice': 'F44-game-choice-answer', 'task-scan': 'F45-game-qr-scan', 'task-pref': 'F46-game-preference-quiz', 'adv-random': 'F47-advanced-random', 'adv-branch': 'F48-advanced-branch', 'adv-multi': 'F49-advanced-multiplayer', 'adv-board': 'F50-advanced-leaderboard' },
    nav: false,
    sheets: {
      /* tools-sheet(游玩工具,proto-sheet kicker「游玩工具」):圆角卡行 → 主题名 → 普通行 → 设置 · 回到主题列表 */
      tools: (ctx) => {
        const freeMode = /^(free|adv-)/.test((ctx && ctx.state) || '');
        const card = (t, s, on, sw) => `<div class="pcx-tc"${on ? ' role="button" tabindex="0"' + GP.a(on) : ''}><div class="c"><b>${t}</b>${s ? `<small>${s}</small>` : ''}</div>${sw ? `<span class="pcx-sw${sw === 'on' ? ' on' : ''}" role="switch" tabindex="0" data-toggle aria-label="${t}"><i></i></span>` : ''}</div>`;
        const row = (t, s, on, v, noArr) => `<div class="pcx-tr" role="button" tabindex="0"${on ? GP.a(on) : ''}><div class="c"><b>${t}</b>${s ? `<small>${s}</small>` : ''}</div>${v ? `<span class="v">${v}</span>` : ''}${noArr ? '' : '<span class="arr" aria-hidden="true"></span>'}</div>`;
        const cards = freeMode
          ? card('切换章节', `共 ${playable().length} 章`, { sheet: 'chapters' }) + card('旅程手记', '', { state: 'journal' }) + card('我的权益', `${FX_TILES.length} 家 · 已核销 1 家`, { push: 'free-explore' }) + card('入场码', '', { sheet: 'qr' }) + card('自动记录足迹', '走过的路会画进通关卡', null, 'on')
          : card(S.run ? '暂停这一局' : '开始这一局', '长按结束这一局', { toast: S.run ? '已暂停' : '已开始' }) + card('旅程手记', '', { state: 'journal' }) + card('入场码', '', { sheet: 'qr' }) + card('自动记录足迹', '走过的路线会画进通关卡', null, 'on') + card('到点提醒', '走到节点自动提示', null, 'on') + card('同行者榜', '', { sheet: 'board' });
        const rows = freeMode ? '' : row('本局读数', `章节 1 · 已完成 ${MPD.done} · 还有游戏 0`, null, '', true).replace(' role="button" tabindex="0"', '') + row('扫码到达', '到站后扫现场的码', { state: 'task-scan' });
        return `<div class="pcx-tools"><div class="pcx-kick">游玩工具</div>${cards}<div class="pcx-h2">${esc(freeMode ? MPD.freeTopic : MPD.topic)}</div>${rows}${row('设置', '动态效果 · 字号 · 语音', { sheet: 'settings' })}${row('回到主题列表', '', { dialog: { title: '回到主题列表？', msg: '进度会保存在这一站，回来时从这里继续。', cancel: '留在故事里', ok: '回到主题', then: { back: '' } } })}<div style="height:20px"></div></div>`;
      },
      settings: () => `<div class="pcx-tools"><div class="pcx-kick">设置</div><div class="pcx-h2">游玩设置</div>${[['动态效果', '章节开场与背景动画', true], ['大字号', '阅读文字放大一档', false], ['角色语音', '开口说话', false], ['背景音乐', '主题配乐', true]].map(([t, s2, on]) => `<div class="pcx-tr"><div class="c"><b>${t}</b><small>${s2}</small></div><span class="pcx-sw${on ? ' on' : ''}" role="switch" tabindex="0" data-toggle aria-label="${t}"><i></i></span></div>`).join('')}<div style="height:20px"></div></div>`,
      bag: () => { const cap = 9; const it = S.items; return `<h4>背包</h4><div class="pad"><div class="row" style="justify-content:space-around;margin-bottom:12px">${GP.stat('♥ 5', '生命值')}${GP.stat('✦ ' + (10 + it.length), '体力')}${GP.stat('★ 3', '幸运')}</div><p class="gameplay-sub">每走完一站，会发一件这一站的东西。 · 已用 ${it.length} / ${cap} 格</p>${ui.seg(['物品', '线索', '任务'], 0, 'bag')}<div style="height:12px"></div>${ui.pane('bag', 0, it.length ? `<div class="gameplay-bag">${it.map((x, i) => `<div data-asheet='${esc(JSON.stringify({ title: x, items: [{ t: '使用', toast: '用掉了 ' + x.split(' ')[1] + ' · 体力 +1' }, { t: '收着', toast: '收好了' }, { t: '丢弃', destructive: true, dialog: { title: '丢掉 ' + x.split(' ')[1] + '？', danger: true, ok: '丢弃', then: { toast: '已丢弃' } } }] }))}' role="button" aria-label="${esc(x)}">${x.split(' ')[0]}</div>`).join('')}${'<div class="empty"></div>'.repeat(Math.max(0, cap - it.length))}</div>` : `<div class="gameplay-bag">${'<div class="empty"></div>'.repeat(6)}</div><div style="text-align:center;margin:16px 0"><b>背包还是空的</b><p class="gameplay-sub">一次答对的站会送你一件东西：吃的能回体力，护身符涨幸运。</p></div>`)}${ui.pane('bag', 1, `<div class="gameplay-card" style="margin-bottom:8px">墙上的三张启事 · 同一只猫</div><div class="gameplay-card">周伯的扇面 · 和右边那张一个笔路</div>`)}${ui.pane('bag', 2, `<div class="gameplay-kv"><span>找到白袜团长</span><b>进行中</b></div><div class="gameplay-kv"><span>拍下三张启事</span><b>${doneCount() ? '已完成' : '未完成'}</b></div>`)}<div style="height:24px"></div></div>`; },
      stop: () => {
        const s = Object.assign({ id: S.cur }, th().nodes[S.cur]);
        if (S.arrived !== S.cur) return `<h4 style="text-align:left;padding:0 20px">第 ${s.num} 站 · 就在前方</h4><div class="pad"><div class="gameplay-h2">${esc(s.name)}</div><div class="gameplay-sub">${esc(s.addr)}</div><p class="gameplay-p" style="font-size:15px;margin-top:10px">${esc(s.story)}</p><div class="row" style="gap:16px;margin-bottom:14px;font-size:13px"><button class="link" style="background:none;border:0;color:var(--link);cursor:pointer" data-gp="tn-open" data-tn="story" data-id="${s.id}">开始导航</button><button class="link" style="background:none;border:0;color:var(--link);cursor:pointer" data-gp="lock-walk">锁屏走过去</button><button class="link" style="background:none;border:0;color:var(--link);cursor:pointer" data-toast="AR 箭头：前方 120 米右转">AR 箭头</button><button class="link" style="background:none;border:0;color:var(--link);cursor:pointer" data-gp="scan-arrive">扫码到达</button></div><div class="row"><button class="btn secondary" data-close>还在路上</button><button class="btn primary" data-gp="arrive">我到了</button></div><div style="height:24px"></div></div>`;
        return { html: `<div class="pad" style="padding-top:6px"><div class="gameplay-k">第 ${s.num} 站 · ${esc(s.name)}</div>${GP.nodeKit(s)}<div style="height:24px"></div></div>`, full: true };
      },
      qr: () => `<h4>入场码</h4><div class="pad" style="text-align:center"><div class="gameplay-sub">优惠券</div><div style="font:800 40px var(--sysd)">入场</div><div class="gameplay-sub">凭码核销</div><div class="gameplay-qr">${I('qr', 160)}</div><div class="gameplay-sub">第 1 席 · 5 分钟内有效</div><div style="margin:12px 0"><b>一只猫咖啡</b><div class="gameplay-sub">永嘉路 291 弄 · 合作商家</div></div><button class="btn primary" data-busy data-busy-then='{"toast":"商家已核销"}'>现在核销！</button><button class="btn" style="background:none;color:var(--ink2);height:44px" data-toast="已切换席位">重新选择席位</button><div style="height:16px"></div></div>`,
      guide: () => `<h4>出发前</h4><div class="pad"><div class="row" style="align-items:flex-start"><div style="width:56px;height:56px;border-radius:50%;background:#F2E6CF;color:#111;display:grid;place-items:center;font:700 20px var(--sys);flex:0 0 auto">猫</div><div class="gameplay-card" style="flex:1"><b>白袜团长</b><p style="margin:6px 0 0;line-height:1.6">喵。我在三条街各有一个饭碗。今天你值班，我带路。走慢一点，红砖墙会说话。</p></div></div><input class="gameplay-input" style="margin-top:14px" placeholder="和白袜团长说话…" aria-label="说话" data-gp-chat><div class="row" style="margin-top:10px"><button class="btn secondary" data-toast="正在播放 · AI 合成语音">播放</button><button class="btn primary" data-close>出发</button></div><div style="height:24px"></div></div>`,
      chapters: () => `<h4>跳到哪一章？</h4><div class="pad">${playable().map((c, i) => `<button class="gameplay-opt${i === S.ci ? ' sel' : ''}" data-gp="jump-chapter" data-ci="${i}"><span class="o">${GP.cn(i + 1)}</span>${esc(c.name)}</button>`).join('')}<div style="height:20px"></div></div>`,
      cast: () => `<h4>人物表</h4><div class="pad">${[['周伯', '慎成里住了四十年，折扇', '“顺路就是顺路。”'], ['林眠', '画夹里四十七页都是它', '“它答应过要来的。”'], ['小苏', '每天来送猫粮', '“我只是路过。”'], ['白袜团长', '三条街的胖猫', '喵。']].map(([n, d, q]) => `<div class="gameplay-kv"><div><b>${n}</b><div class="gameplay-sub">${d}</div></div><span>${q}</span></div>`).join('')}<div style="height:24px"></div></div>`,
      hints: () => { const s = S.cur && th().nodes[S.cur]; return `<h4>提示</h4><div class="pad">${s ? s.hints.map((h, i) => `<div class="gameplay-hint">提示 ${i + 1}　${esc(h)}</div>`).join('') : '<p class="gameplay-sub" style="text-align:center">没有进行中的站</p>'}<div style="height:24px"></div></div>`; },
      clues: () => `<h4>本局线索</h4><div class="pad"><div class="gameplay-card" style="margin-bottom:8px"><div class="gameplay-k">我的身份</div><b>值班的新邻居</b><div class="gameplay-sub">状态更新于 14:18</div></div>${allStops().filter((s) => S.done[s.id]).map((s) => `<div class="gameplay-kv"><span>${esc(s.name)}</span><b>${esc(S.results[s.id])}</b></div>`).join('') || '<p class="gameplay-sub">还没有线索 · 拍下的照片和站点给的线索会收在这里。</p>'}<div style="height:24px"></div></div>`,
      peers: () => `<h4>同路的人</h4><div class="pad">${[['林野', '第 2 名', '3 站'], ['阿青', '第 4 名', '2 站']].map(([n, r, s]) => `<div class="gameplay-kv"><b>${n}</b><span>${r} · ${s}</span><button class="btn secondary small" data-push="im-chat" data-params='{"id":"${n}"}'>打个招呼</button></div>`).join('')}<div style="height:24px"></div></div>`,
      record: () => `<h4>我的游玩记录</h4><div class="pad">${[['用时', '0:42'], ['站数', doneCount() + ' / ' + allStops().length], ['答题', S.points + ' 解谜分'], ['用掉提示', S.hints + ' 次']].map(([k, v]) => `<div class="gameplay-kv"><span>${k}</span><b>${v}</b></div>`).join('')}<div style="height:24px"></div></div>`,
      music: () => `<h4>背景音乐</h4><div class="pad"><div class="gameplay-card row"><div style="width:52px;height:52px;border-radius:12px;background:url(${th().cover}) center/cover"></div><div style="flex:1"><b>${esc(th().name)} · 主题曲</b><div class="gameplay-progress" style="margin-top:8px"><i style="width:35%"></i></div></div><button class="glass-btn" data-toggle="正在播放" aria-label="播放">${I('play', 18)}</button></div><div style="height:12px"></div>${ui.group([{ title: '环境声', toggle: true }, { title: '旁白', toggle: false }])}<div style="height:24px"></div></div>`,
      evidence: () => `<h4>证据卡</h4><div class="pad"><div style="height:220px;border-radius:16px;background:url(assets/gameplay/ch-9914611.jpg) center/cover"></div><p class="gameplay-p" style="margin-top:12px">墙上的三张启事：炭笔「急寻团长」、水彩「寻找模特」、毛笔「领导失联」。画的是同一只猫。</p><button class="btn primary" data-close data-toast="已收进本局线索">收进线索</button><div style="height:20px"></div></div>`,
      lightbox: () => ({ html: `<div class="pad"><div style="height:520px;border-radius:16px;background:url(assets/gameplay/ch-9914611.jpg) center/contain no-repeat #000"></div><button class="btn secondary" style="margin-top:12px" data-close>关闭</button></div>`, full: true }),
      share: () => `<h4>分享</h4><div class="pad"><div class="gameplay-card" style="text-align:center"><div class="gameplay-k">通关</div><div class="gameplay-h2">收下白袜团长的小鱼干签</div><div style="height:200px;border-radius:12px;background:url(${th().cover}) center/cover;margin:10px 0"></div><b>${esc(th().name)}</b><div class="gameplay-sub">上海 · 8 站 · ${th().km} 公里</div></div><div class="row" style="margin-top:12px"><button class="btn secondary" data-toast="已保存到相册">存到相册</button><button class="btn primary" data-push="channel-chat" data-params='{"share":"play"}'>发到频道</button></div><div style="height:20px"></div></div>`,
      mappop: () => ({ html: `<div class="pad"><div class="gameplay-k">导航 · 第 1 站</div><div class="gameplay-h2">201 米后到达</div><div class="gameplay-sub">永嘉路红砖街角</div><div style="height:420px;border-radius:22px;overflow:hidden;margin:12px 0">${GP.map({ img: 'assets/gameplay/map-9914601-dark.jpg', pins: GP.routePins, done: doneCount() - 1, streets: false, ps: 0.7, me: { x: 78, y: 30 } })}</div><button class="btn primary" data-close>好的</button></div>`, full: true }),
      board: () => `<h4>同行者榜</h4><div class="pad" style="text-align:center"><b>这一场还没人上榜，你走一关就是第一名</b><div style="height:16px"></div><button class="btn secondary" data-close>关闭</button></div>`,
      cluebook: () => `<h4>线索册</h4><div class="pad" style="text-align:center"><p class="gameplay-sub">暂无线索，推进剧情后线索会沉淀在这里</p><button class="btn secondary" data-sheet="bag">背包</button><button class="btn" style="background:none;color:var(--ink2);height:44px" data-close>收起线索册</button></div>`,
      consent: () => `<h4>同场路线</h4><div class="pad"><div class="between" style="margin:8px 0 18px"><b>让同场队伍看到我的路线</b><button class="btn secondary small" data-toggle aria-label="让同场队伍看到我的路线">开</button></div><button class="btn primary" data-busy data-busy-then='{"state":"normal","toast":"已开始"}'>开始</button><div style="height:12px"></div></div>`,
    },
    render: ({ state }) => {
      if (state === 'nav' || (state && state.indexOf('nav-') === 0)) return GP.turnNav.view('story', state);
      if (state === 'loading') return `<div class="pcx" style="overflow:auto"><div style="padding-top:110px">${ui.skeleton('detail')}</div></div>`;
      // .play-empty:emptyKind missing / needPass / auth / error / signup / empty
      if (state === 'missing-param') return mask('链接已失效', [['返回活动详情', { back: '' }]]);
      if (state === 'need-pass') return mask('请先购买自玩通行证后再开始', [['获取通行证', { push: 'topic-pricing', params: '{"id":"t1"}' }]]);
      if (state === 'signed-out') return mask('登录已过期，请重新登录', [['重新登录', { push: 'login' }]]);
      if (state === 'error') return mask('加载失败，请重试', [['重新加载', { busy: '', 'busy-then': { state: 'normal' } }], ['返回活动详情', { back: '' }, true]]);
      if (state === 'signup') return mask('你还没有报名这个场次', [['去报名', { push: 'activity-detail', params: '{"id":"a1"}' }]]);
      if (state === 'empty') return mask('路线配置中', [['返回', { back: '' }, true]]);
      if (state === 'flight') return flight();
      if (state === 'gate') return lookWrap(gate());
      if (state === 'hold') return lookWrap(`<div class="gameplay-full" style="display:grid;place-items:center;text-align:center"><div><div class="gameplay-h1" style="letter-spacing:.08em">等待放行</div><div class="row" style="justify-content:center;gap:8px;margin:14px 0">${[0, 1, 2].map((i) => `<i style="width:8px;height:8px;border-radius:50%;background:currentColor;animation:gameplay-beat 1.2s ${i * 0.2}s infinite"></i>`).join('')}</div><p class="gameplay-sub">队长放行下一章后会自动打开</p></div></div>`);
      if (state === 'journal') return chfull('', true) + jsheet();
      if (state === 'story') return story();
      if (state === 'success') return finish(false);
      if (state === 'ended') return finish(true);
      if (state === 'free') return free(false);
      if (state === 'free-dealt') return free(true);
      if (ADV[state]) return free(false) + adv(state);
      if (state === 'map') return chfull('', true) + storyMap();
      if (state === 'walk') return chfull('', true) + walk();
      if (TASKS[state]) return `<div class="pcx"></div>` + gp2(state); // screen=='gamePlay' 时 .chfull 隐藏,半屏下面只剩黑底
      // 顶部栈:带领行进条 / 网络重试条 / 券 toast(hud.topBanner 同一槽位只出一个)
      const banner = {
        'lead-ended': `<div class="pcx-lead"><span class="l"><i class="d"></i>本场已结束 · 你完成了 ${MPD.done}/${MPD.total} 站</span></div>`,
        lead: `<div class="pcx-lead"><span class="l"><i class="d"></i>到场 4/6 人 · ${esc(MPD.chapter)}</span><span class="w">队长带领中 · 工具在更多</span></div>`,
        'lead-follow': `<div class="pcx-lead"><span class="l"><i class="d"></i>到场 4/6 人 · ${esc(MPD.chapter)}</span><span class="w">队长带队中</span></div>`,
        'lead-retry': `<button class="pcx-lead retry" data-busy data-busy-then='{"state":"normal"}' aria-label="重新加载当前状态">${I('warn', 14)}<span>网络状态暂未刷新 · 点击重试</span></button>`,
        coupon: `<button class="pcx-coupon" data-push="coupon-wallet"><b>券</b><span class="c"><span class="c1" style="display:block">已放入卡券包</span><span class="c2" style="display:block">到店有礼 · 点击查看</span></span>${I('chev', 14)}</button>`,
      }[state] || '';
      const ritual = state === 'face-down' || state === 'face-down-on' || state === 'face-down-done' ? `<div style="position:absolute;inset:0;z-index:40;background:rgba(0,0,0,.72);display:grid;place-items:center;padding:28px"><div class="card" style="width:100%;text-align:center;padding:28px 20px"><div class="gameplay-k">三十秒留白仪式</div><div style="font:800 56px var(--sysd);margin:8px 0">${state === 'face-down-done' ? '完成' : state === 'face-down-on' ? '24s' : '30s'}</div><p class="gameplay-sub">${state === 'face-down-done' ? '此刻已被轻轻接住，继续回到故事' : state === 'face-down-on' ? '静默凝视中，请保持片刻宁静…' : '将手机正面朝下静置 30 秒，听听此刻的街道'}</p>${state === 'face-down' ? '<button class="btn primary" data-state="face-down-on">静默凝视 30 秒</button>' : ''}${state === 'face-down-done' ? '<button class="btn primary" data-state="normal">继续</button>' : '<button class="btn" style="background:none;color:var(--ink2);height:44px" data-state="normal">先收起</button>'}</div></div>` : '';
      const film = state === 'chapter-video' ? `<div style="position:absolute;inset:0;z-index:40;background:#000" role="button" aria-label="跳过视频"><button class="btn secondary" style="position:absolute;top:70px;right:16px;width:auto;padding:0 16px" data-state="normal">跳过</button><button class="btn secondary" style="position:absolute;right:16px;bottom:40px;width:auto;padding:0 16px" data-toast="已开声音">开声音</button></div>` : '';
      return chfull(banner) + ritual + film;
    },
    bind: (root, { state }) => {
      if (state === 'nav' || (state && state.indexOf('nav-') === 0)) { GP.turnNav.mount(root, 'story', state); return; }
      if (state === 'offline') setTimeout(() => { if (root.isConnected) P.toast('路线状态暂未同步，请稍后重试'); }, 200);
      if (state === 'board-empty') setTimeout(() => { if (root.isConnected) P.openSheet('board'); }, 80);
      if (state === 'clues-empty') setTimeout(() => { if (root.isConnected) P.openSheet('cluebook'); }, 80);
      if (state === 'team-consent') setTimeout(() => { if (root.isConnected) P.openSheet('consent'); }, 80);
      if (state === 'success' || state === 'ended') { const c = root.querySelector('.gameplay-count'); if (c) GP.countUp(c, +c.dataset.to, 1200); }
      // 基础任务:选项单选 / 偏好题单选 / 提交判定(答错在题卡里写一次,不弹 toast)
      root.querySelectorAll('[data-pcx-opt]').forEach((b) => b.addEventListener('click', () => { root.querySelectorAll('[data-pcx-opt]').forEach((x) => x.classList.toggle('on', x === b)); const fb = root.querySelector('[data-pcx-fb]'); if (fb) fb.innerHTML = ''; }));
      root.querySelectorAll('[data-pcx-popt]').forEach((b) => b.addEventListener('click', () => { root.querySelectorAll('[data-pcx-popt]').forEach((x) => { const on = x === b; x.classList.toggle('on', on); const ic = x.querySelector('svg'); if (on && !ic) x.insertAdjacentHTML('beforeend', IC.check); if (!on && ic) ic.remove(); }); }));
      const sub = root.querySelector('[data-pcx-submit]');
      if (sub) sub.addEventListener('click', () => {
        const fb = root.querySelector('[data-pcx-fb]'); const inp = root.querySelector('[data-pcx-in]'); const opt = root.querySelector('[data-pcx-opt].on');
        const ok = inp ? inp.value.trim() === '1932' : !!(opt && opt.dataset.pcxOpt === 'A');
        if (inp) inp.classList.toggle('wrong', !ok);
        if (fb) fb.innerHTML = ok ? `<div class="pcx-right">${IC.check}<span>对了</span></div>` : '<div class="pcx-fb">再看看现场，答案就在附近</div>';
        if (ok) { sub.textContent = '继续'; setTimeout(() => { sub.dataset.state = 'normal'; }, 0); }
      });
      const hint = root.querySelector('[data-pcx-hint]');
      if (hint) hint.addEventListener('click', () => { const h = root.querySelector('.pcx-hint'); const t = '提示 2 · 年份刻在铜牌最下面一行'; if (h) h.insertAdjacentHTML('afterend', `<div class="pcx-hint">${t}</div>`); else hint.closest('.pcx-ctl').insertAdjacentHTML('beforebegin', `<div class="pcx-hint">提示 1 · 留意入口右侧</div>`); hint.remove(); });
      const nx = root.querySelector('[data-pcx-next]');
      if (nx) nx.addEventListener('click', () => { const card = root.querySelector('.pcx-card'); if (nx.dataset.step === '2') { P.toast('已生成你的探索建议'); P.nav.setState('normal'); return; } nx.dataset.step = '2'; card.innerHTML = `<div class="pcx-pmeta">装机校准 2 / 2</div><span class="pcx-q">今天想走多远？</span><div class="pcx-popts">${['1 公里以内', '2–3 公里'].map((t, i) => `<button class="pcx-popt${i ? '' : ' on'}" data-pcx-popt><span>${t}</span>${i ? '' : IC.check}</button>`).join('')}</div>`; nx.textContent = '生成我的结果'; card.querySelectorAll('[data-pcx-popt]').forEach((b) => b.addEventListener('click', () => card.querySelectorAll('[data-pcx-popt]').forEach((x) => { const on = x === b; x.classList.toggle('on', on); const ic = x.querySelector('svg'); if (on && !ic) x.insertAdjacentHTML('beforeend', IC.check); if (!on && ic) ic.remove(); }))); });
      // 高级玩法:分支选择后底栏升起「继续基础任务」;多人协作分配角色
      root.querySelectorAll('[data-pcx-choose]').forEach((b) => b.addEventListener('click', () => { const card = b.closest('.pcx-agc'); card.insertAdjacentHTML('beforeend', '<div class="pcx-ago" style="color:#4ADE80;border:0">这一段剧情已抵达终点</div>'); card.querySelectorAll('[data-pcx-choose]').forEach((x) => { x.disabled = true; x.style.opacity = x === b ? '1' : '.4'; }); const m = root.querySelector('.pcx-ag-meta span:last-child'); if (m) m.textContent = '得分 ' + (20 + +b.dataset.pcxChoose); const f = root.querySelector('[data-pcx-foot]'); if (f) f.classList.remove('off'); }));
      root.querySelectorAll('[data-pcx-assign]').forEach((b) => b.addEventListener('click', () => { b.parentElement.querySelectorAll('span').forEach((x) => x.classList.toggle('on', x === b)); if (b.dataset.who === '我') { const r = root.querySelector('[data-pcx-role]'); if (r) r.textContent = '我的角色：' + b.dataset.pcxAssign; } }));
    },
  });
  GP.on('pcx-pack', (el) => { const pk = el.querySelector('.pcx-pack'); if (pk) pk.classList.add('burst'); GP.haptic(); setTimeout(() => P.nav.setState('free-dealt'), GP.reduced() ? 50 : 600); });

  GP.on('open-stop', (el, e) => { if (e.target.closest('[data-gp="how-to"],[data-gp="map-popup"],[data-gp="tn-open"]')) return; S.cur = el.dataset.id; S.arrived = el.dataset.id; P.openSheet('stop'); });
  GP.on('how-to', (el) => { S.cur = el.dataset.id; S.arrived = null; P.openSheet('stop'); });
  GP.on('map-popup', () => P.openSheet('mappop'));
  GP.on('arrive', () => { S.arrived = S.cur; P.closeOverlays(); setTimeout(() => P.openSheet('stop'), 320); });
  GP.on('scan-arrive', () => { P.closeOverlays(); P.toast('已扫到这一站的二维码'); const nx = allStops().find((s) => !S.done[s.id]); if (nx) { S.cur = nx.id; S.arrived = nx.id; setTimeout(() => P.openSheet('stop'), 600); } });
  GP.on('lock-walk', () => { P.closeOverlays(); P.toast('锁屏走过去 · 到达时轻敲手腕'); setTimeout(() => { S.arrived = S.cur; P.openSheet('stop'); }, 1400); });
  GP.on('next-chapter', () => { S.ci = Math.min(S.ci + 1, playable().length - 1); GP.turnNav.key = 'story'; GP.turnNav.patch = null; GP.turnNav._armed = { page: 'play-session', state: 'normal', pop: false }; P.nav.setState('nav'); });
  GP.on('leg-start', () => P.nav.setState('gate'));
  GP.on('gate-open', (el) => { el.classList.add('on'); setTimeout(() => P.nav.setState('normal'), GP.reduced() ? 50 : 520); });
  GP.on('jump-chapter', (el) => { S.ci = +el.dataset.ci; P.closeOverlays(); setTimeout(() => P.nav.setState('gate'), 300); });
  GP.on('open-story', (el) => { S.story = el.dataset.id; P.nav.setState('story'); });
  GP.on('released', () => { P.toast('队长已放行下一章'); setTimeout(() => P.nav.setState('gate'), 500); });
  GP.on('settle', () => P.nav.push('orient-score'));
  GP.on('pack-open', (el) => { el.classList.add('burst'); GP.haptic(); setTimeout(() => { S.pack = true; P.nav.setState('free'); }, GP.reduced() ? 50 : 600); });
  document.addEventListener('keydown', (e) => { if (e.key === 'Enter' && e.target.matches('[data-gp-chat]') && e.target.value.trim()) { const v = e.target.value.trim(); e.target.value = ''; e.target.insertAdjacentHTML('beforebegin', `<div class="gameplay-card gameplay-rise" style="margin-top:8px;text-align:right">${esc(v)}</div><div class="gameplay-card gameplay-rise" style="margin-top:6px">喵。往前走两个路口，红砖墙后面就是。</div>`); } });

  /* ---------- kit gallery (/pages/play/index?mock=1 shots F42–F105) ---------- */
  const kitStates = GP.KIT_ORDER;
  P.page({
    id: 'play-kit', title: '玩法', area: '玩法', route: '/pages/play/index?mock=1',
    states: kitStates, refs: Object.fromEntries(kitStates.filter((k) => GP.kits[k].ref && !/^F(4[2-9]|50)-/.test(GP.kits[k].ref)).map((k) => [k, GP.kits[k].ref])),
    nav: { title: '玩法 · 全部', right: [{ icon: 'filter', label: '切换玩法', on: { sheet: 'all' } }] },
    sheets: { all: () => `<h4>玩法 · ${kitStates.length} 种</h4><div class="pad">${['问答', '推理', '互动', '挑战', '决定', '营销'].map((c) => `<div class="gameplay-k" style="margin:12px 0 6px">${c}</div><div class="row" style="flex-wrap:wrap;gap:6px">${kitStates.filter((k) => GP.kits[k].cat === c).map((k) => `<button class="btn secondary small" data-state="${k}">${GP.kits[k].name}</button>`).join('')}</div>`).join('')}<div style="height:24px"></div></div>` },
    render: ({ state }) => {
      const k = GP.kits[state] || GP.kits.qa;
      const i = kitStates.indexOf(state in GP.kits ? state : 'qa');
      return lookWrap(`<div class="gameplay-wrap" style="padding-top:8px"><div class="gameplay-card" style="background:rgba(40,40,44,.55);backdrop-filter:blur(20px)">${k.render()}</div><div class="row" style="margin-top:14px"><button class="btn secondary" data-state="${kitStates[(i + kitStates.length - 1) % kitStates.length]}">‹ 上一种</button><button class="btn secondary" data-state="${kitStates[(i + 1) % kitStates.length]}">下一种 ›</button></div><p class="gameplay-sub" style="text-align:center">${k.cat} · ${k.name} · ${i + 1}/${kitStates.length}</p></div>`);
    },
  });
})(window.Proto);
