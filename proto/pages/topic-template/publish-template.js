/* topic-template lane · 发布: 创建节点玩法引导 (publish-template), 玩法模板编辑器 (template-editor),
   发布活动三步向导 (publish-activity).
   Mini-program sources: pages/publish/template-intro, pages/publish/temp (+ r5-editor / node-game-catalog),
   pages/publish/activity, pages/publish/components/* (collaborator-picker, choice-sheet, stepper …).
   Live editing state is module-level (ED / AC) so it survives state flips; all custom behaviour is wired through
   one delegated listener on [data-ttact^="pt-"] so it also works inside sheets and dialogs. */
(function (P) {
  'use strict';
  const tt = P.tt;
  const D = P.data.tt;
  const esc = P.esc;
  const I = P.icon;
  const ui = P.ui;
  const C = 'topic-template-pt-';
  const reduceMotion = () => !!(window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches);
  const act = (name, data) => ` data-ttact="pt-${name}"` + (data ? Object.keys(data).map((k) => ` data-${k}="${esc(data[k])}"`).join('') : '');
  const uid = (() => { let n = 0; return (p) => (p || 'r') + (++n) + Date.now().toString(36).slice(-3); })();

  Object.assign(P.icons, {
    image: '<rect x="3" y="4.5" width="18" height="15" rx="2.5" fill="none" stroke="currentColor" stroke-width="2"/><circle cx="9" cy="10" r="1.8" fill="currentColor"/><path fill="currentColor" d="m5 18 4.5-5 3 3 2.5-2.5L19 18z"/>',
    mic: '<rect x="9" y="3" width="6" height="11" rx="3" fill="currentColor"/><path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M5.5 11a6.5 6.5 0 0 0 13 0M12 17.5V21"/>',
    dice: '<rect x="4" y="4" width="16" height="16" rx="4" fill="none" stroke="currentColor" stroke-width="2"/><circle cx="9" cy="9" r="1.5" fill="currentColor"/><circle cx="15" cy="15" r="1.5" fill="currentColor"/><circle cx="12" cy="12" r="1.5" fill="currentColor"/>',
    sort: '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M5 7h14M5 12h10M5 17h6"/>',
    link: '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1M14 10a4 4 0 0 0-5.7 0l-3 3a4 4 0 0 0 5.7 5.7l1-1"/>',
    walk: '<circle cx="13" cy="4.5" r="2" fill="currentColor"/><path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="m9 21 2.5-6 2.5 2.5V21M8 12l2-4.5 4 1 2 3.5 3 1M11.5 15l-1-4"/>',
    music: '<path fill="currentColor" d="M9 17.5V6l11-2.5v11.5a2.5 2.5 0 1 1-2-2.45V8L11 9.6v7.9a2.5 2.5 0 1 1-2-2.45z"/>',
  });

  /* ============================================================ styles */
  tt.css('pubtpl', `
    /* ---- intro (template-intro) ---- */
    .topic-template-pi{position:absolute;inset:0;overflow:hidden;transition:filter .42s cubic-bezier(.5,0,.75,0),transform .42s cubic-bezier(.5,0,.75,0)}
    .topic-template-pi.is-morph{filter:blur(22px);transform:scale(1.08)}
    .topic-template-pi-field{position:absolute;inset:0;z-index:0;touch-action:none;cursor:grab;animation:topic-template-pi-bloom .6s var(--ease) both}
    .topic-template-pi-b{position:absolute;left:0;top:0;border-radius:50%;background:#1C1C1E center/cover no-repeat;will-change:transform;box-shadow:0 6px 18px rgba(0,0,0,.35)}
    .topic-template-pi-rim{position:absolute;top:0;bottom:0;width:46px;z-index:1;pointer-events:none;backdrop-filter:blur(6px) saturate(1.4);-webkit-backdrop-filter:blur(6px) saturate(1.4)}
    .topic-template-pi-rim.l{left:0;background:linear-gradient(90deg,rgba(90,110,255,.22),rgba(70,230,200,.08) 60%,rgba(0,0,0,0))}
    .topic-template-pi-rim.r{right:0;background:linear-gradient(270deg,rgba(90,110,255,.22),rgba(255,70,50,.08) 60%,rgba(0,0,0,0))}
    .topic-template-pi-copy{position:absolute;left:16px;right:120px;top:50%;transform:translateY(-50%);z-index:2;pointer-events:none;animation:topic-template-pi-rise .6s var(--ease) .2s both}
    .topic-template-pi-copy b{display:block;font:800 24px/1.3 var(--sysd)}
    .topic-template-pi-copy span{display:block;margin-top:4px;font:400 24px/1.3 var(--sysd);color:var(--ink2)}
    .topic-template-pi-stage{position:absolute;left:16px;right:16px;top:118px;height:300px;z-index:2;display:flex;flex-direction:column;justify-content:center;gap:12px}
    .topic-template-pi-cta{position:absolute;left:16px;right:16px;bottom:34px;z-index:3;display:flex;flex-direction:column;gap:10px;animation:topic-template-pi-rise .6s var(--ease) .4s both}
    .topic-template-pi-wash{position:absolute;inset:0;z-index:4;pointer-events:none;opacity:0;background:radial-gradient(80% 60% at 50% 40%,rgba(120,90,200,.7),rgba(0,0,0,.55));transition:opacity .42s}
    .topic-template-pi.is-morph .topic-template-pi-wash{opacity:1}
    .topic-template-pi-err{display:flex;gap:10px;align-items:flex-start;padding:12px 14px;border-radius:12px;background:rgba(255,69,58,.14);color:#FF6961;font-size:13px}
    .topic-template-pi-err b{display:block;color:var(--ink);font-size:15px;margin-bottom:2px}
    .topic-template-pi-err .btn{margin-left:auto;flex:0 0 auto}
    @keyframes topic-template-pi-bloom{from{opacity:0}to{opacity:1}}
    @keyframes topic-template-pi-rise{from{opacity:0;transform:translateY(10px)}to{opacity:1;transform:none}}
    .topic-template-pi-copy{animation-name:topic-template-pi-rise2}
    @keyframes topic-template-pi-rise2{from{opacity:0;transform:translateY(calc(-50% + 10px))}to{opacity:1;transform:translateY(-50%)}}

    /* ---- editor (temp) ---- */
    .topic-template-pt-ed{padding-bottom:8px;transition:opacity .25s}
    .topic-template-pt-ed.is-busy .topic-template-pt-main{opacity:.45;pointer-events:none}
    .topic-template-pt-sec{display:flex;align-items:center;justify-content:space-between;margin:22px 20px 8px}
    .topic-template-pt-sec b{font:700 17px var(--sysd)}
    .topic-template-pt-sec .req,.topic-template-pt-req{color:#FF6961;margin-left:2px}
    .topic-template-pt-sec .lnk{background:none;border:0;color:var(--ink2);font:500 13px var(--sys);cursor:pointer;display:inline-flex;align-items:center;gap:4px;padding:4px 0}
    .topic-template-pt-box{margin:0 16px;background:var(--elev);border-radius:16px;padding:14px 16px}
    .topic-template-pt-box+.topic-template-pt-box{margin-top:12px}
    .topic-template-pt-lbl{font:500 13px var(--sys);color:var(--ink2);margin:12px 2px 6px;display:flex;justify-content:space-between;align-items:center}
    .topic-template-pt-lbl:first-child{margin-top:0}
    .topic-template-pt-lbl i{font-style:normal;color:var(--ink3);font-variant-numeric:tabular-nums}
    .topic-template-pt-in,.topic-template-pt-ta{width:100%;background:var(--raised);border:0;border-radius:12px;color:var(--ink);font:15px/1.4 var(--sys);padding:12px 14px;outline:none;transition:background .2s,box-shadow .2s}
    .topic-template-pt-in:focus,.topic-template-pt-ta:focus{background:var(--strong)}
    .topic-template-pt-ta{min-height:84px;resize:none;display:block}
    .topic-template-pt-in::placeholder,.topic-template-pt-ta::placeholder{color:var(--ph)}
    .is-err>.topic-template-pt-in,.is-err>.topic-template-pt-ta,.topic-template-pt-in.is-err{box-shadow:inset 0 0 0 1.5px rgba(255,69,58,.8);background:rgba(255,69,58,.12)}
    .topic-template-pt-errmsg{color:#FF6961;font-size:12px;margin:6px 2px 0;display:flex;gap:4px;align-items:center}
    .topic-template-pt-errmsg svg{width:13px;height:13px}
    .topic-template-pt-row{display:flex;align-items:center;gap:12px;min-height:52px;cursor:pointer;border-radius:12px;transition:background .15s}
    .topic-template-pt-row:active{background:rgba(255,255,255,.05)}
    .topic-template-pt-row+.topic-template-pt-row{border-top:.5px solid var(--line)}
    .topic-template-pt-row .tx{flex:1;min-width:0}
    .topic-template-pt-row .tx b{display:block;font:600 15px var(--sys)}
    .topic-template-pt-row .tx span{display:block;font-size:12px;color:var(--ink3);white-space:nowrap;overflow:hidden;text-overflow:ellipsis;margin-top:1px}
    .topic-template-pt-row .val{color:var(--ink3);font-size:15px;max-width:150px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-pt-row>svg{opacity:.45;flex:0 0 auto}
    .topic-template-pt-pill{display:inline-flex;align-items:center;gap:2px;height:30px;padding:0 12px;border-radius:16px;background:rgba(255,255,255,.1);border:0;color:var(--ink);font:600 13px var(--sys);cursor:pointer;flex:0 0 auto}
    .topic-template-pt-pill svg{width:13px;height:13px}
    .topic-template-pt-gi{width:42px;height:42px;border-radius:12px;display:grid;place-items:center;flex:0 0 auto}
    .topic-template-pt-gi svg{width:22px;height:22px}
    .topic-template-pt-gi.qa{background:rgba(48,209,88,.16);color:#5BE584}.topic-template-pt-gi.logic{background:rgba(10,132,255,.18);color:#64A8FF}
    .topic-template-pt-gi.play{background:rgba(100,210,190,.16);color:#66D9C2}.topic-template-pt-gi.challenge{background:rgba(255,159,10,.16);color:#FFB340}
    .topic-template-pt-gi.plain{background:var(--raised);color:var(--ink2)}
    .topic-template-pt-line{display:flex;align-items:center;justify-content:space-between;gap:12px;min-height:48px}
    .topic-template-pt-line+.topic-template-pt-line,.topic-template-pt-box .topic-template-pt-line+div{border-top:.5px solid var(--line)}
    .topic-template-pt-line>span{font:500 15px var(--sys)}
    .topic-template-pt-line>span small{color:var(--ink3);font-size:12px;display:block;font-weight:400}
    /* hero: cover + name */
    .topic-template-pt-hero{margin:4px 16px 0;background:var(--elev);border-radius:22px;overflow:hidden}
    .topic-template-pt-cover{position:relative;aspect-ratio:16/10;display:grid;place-items:center;cursor:pointer;background:repeating-linear-gradient(135deg,#1f1f22 0 10px,#19191b 10px 20px)}
    .topic-template-pt-cover img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
    .topic-template-pt-cover .plus{width:56px;height:56px;border-radius:50%;background:rgba(255,255,255,.12);display:grid;place-items:center;margin:0 auto 8px}
    .topic-template-pt-cover .c1{font-size:13px;color:var(--ink2);text-align:center}
    .topic-template-pt-cover .x{position:absolute;top:10px;right:10px;z-index:1}
    .topic-template-pt-cover .chg{position:absolute;left:10px;bottom:10px;z-index:1}
    .topic-template-pt-namerow{display:flex;align-items:center;gap:6px;padding:14px 16px 4px}
    .topic-template-pt-namerow input{flex:1;min-width:0;background:none;border:0;outline:none;color:var(--ink);font:700 20px var(--sysd);padding:6px 0}
    .topic-template-pt-namerow input::placeholder{color:var(--ph)}
    .topic-template-pt-namerow i{font-style:normal;color:var(--ink3);font-size:13px;font-variant-numeric:tabular-nums}
    .topic-template-pt-namefoot{padding:0 16px 14px}
    .topic-template-pt-hero.is-err .topic-template-pt-namerow{box-shadow:inset 0 -1.5px 0 rgba(255,69,58,.8)}
    /* modules */
    .topic-template-pt-mod{margin:0 16px 12px;background:var(--elev);border-radius:22px;overflow:hidden;transition:box-shadow .2s}
    .topic-template-pt-mod.is-err{box-shadow:inset 0 0 0 1.5px rgba(255,69,58,.7)}
    .topic-template-pt-box.is-err{box-shadow:inset 0 0 0 1.5px rgba(255,69,58,.7)}
    .topic-template-pt-modhd{display:flex;align-items:center;gap:10px;padding:12px 10px 12px 14px;border-bottom:.5px solid var(--line)}
    .topic-template-pt-modhd .ic{width:34px;height:34px;border-radius:8px;display:grid;place-items:center;flex:0 0 auto;color:#fff}
    .topic-template-pt-modhd .ic svg{width:19px;height:19px}
    .topic-template-pt-modhd .nm{flex:1;min-width:0;cursor:pointer}
    .topic-template-pt-modhd .nm b{display:block;font:600 15px var(--sys)}
    .topic-template-pt-modhd .nm span{display:block;font-size:12px;color:var(--ink3);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-pt-ib{width:32px;height:32px;border-radius:16px;border:0;background:rgba(255,255,255,.08);color:var(--ink);display:grid;place-items:center;cursor:pointer;flex:0 0 auto;transition:transform .18s var(--spring),opacity .2s}
    .topic-template-pt-ib:active{transform:scale(.88)}
    .topic-template-pt-ib svg{width:15px;height:15px}
    .topic-template-pt-ib.del{color:#FF6961}
    .topic-template-pt-ib[disabled]{opacity:.28;pointer-events:none}
    .topic-template-pt-modbd{padding:12px 14px 14px}
    .topic-template-pt-sub{font:600 13px var(--sys);color:var(--ink3);margin:16px 2px 8px;letter-spacing:.02em}
    .topic-template-pt-sub:first-child{margin-top:2px}
    .topic-template-pt-choice{display:flex;align-items:center;gap:10px;margin-bottom:8px}
    .topic-template-pt-radio{width:34px;height:34px;border-radius:50%;border:1.5px solid rgba(255,255,255,.25);background:none;color:var(--ink2);font:600 13px var(--sys);display:grid;place-items:center;cursor:pointer;flex:0 0 auto;transition:background .2s,border-color .2s}
    .topic-template-pt-radio.on{background:var(--green);border-color:var(--green);color:#000}
    .topic-template-pt-radio svg{width:16px;height:16px}
    .topic-template-pt-choice .topic-template-pt-in{flex:1}
    .topic-template-pt-add{display:flex;align-items:center;justify-content:center;gap:6px;height:44px;border-radius:12px;border:1px dashed rgba(255,255,255,.2);background:none;color:var(--ink2);font:500 13px var(--sys);cursor:pointer;width:100%;margin-top:4px}
    .topic-template-pt-add svg{width:15px;height:15px}
    .topic-template-pt-media{display:flex;gap:10px}
    .topic-template-pt-mslot{flex:1;height:76px;border-radius:12px;background:var(--raised);border:0;color:var(--ink2);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;font-size:12px;cursor:pointer;position:relative;overflow:hidden}
    .topic-template-pt-mslot.on{background:rgba(48,209,88,.14);color:#5BE584}
    .topic-template-pt-mslot img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
    .topic-template-pt-grid{display:grid;grid-template-columns:repeat(4,1fr);gap:8px}
    .topic-template-pt-cell{aspect-ratio:1;border-radius:8px;position:relative;overflow:hidden;background:var(--raised)}
    .topic-template-pt-cell img{width:100%;height:100%;object-fit:cover;display:block}
    .topic-template-pt-cell .x{position:absolute;top:4px;right:4px;width:22px;height:22px;border-radius:12px;background:rgba(0,0,0,.6);border:0;color:#fff;display:grid;place-items:center;cursor:pointer}
    .topic-template-pt-cell .x svg{width:11px;height:11px}
    .topic-template-pt-cell.add{border:1px dashed rgba(255,255,255,.22);background:none;color:var(--ink2);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:2px;font-size:12px;cursor:pointer}
    .topic-template-pt-beat{background:var(--raised);border-radius:12px;padding:12px;margin-bottom:10px}
    .topic-template-pt-beat .topic-template-pt-ta,.topic-template-pt-beat .topic-template-pt-in{background:rgba(0,0,0,.28)}
    .topic-template-pt-beathd{display:flex;align-items:center;justify-content:space-between;margin-bottom:8px;font:600 13px var(--sys);color:var(--ink2)}
    .topic-template-pt-beathd .no{display:inline-grid;place-items:center;width:20px;height:20px;border-radius:8px;background:var(--purple);color:#fff;font-size:12px;margin-right:6px}
    .topic-template-pt-fbsteps{display:flex;flex-direction:column;gap:6px;margin-bottom:6px}
    .topic-template-pt-fbsteps div{display:flex;gap:8px;align-items:center;font-size:13px;color:var(--ink2)}
    .topic-template-pt-fbsteps div i{font-style:normal;width:20px;height:20px;border-radius:8px;background:rgba(255,255,255,.1);display:grid;place-items:center;font-size:12px;color:var(--ink);flex:0 0 auto}
    /* rule steps */
    .topic-template-pt-step{display:flex;gap:10px;align-items:flex-start;margin-bottom:10px}
    .topic-template-pt-step .no{width:26px;height:26px;border-radius:12px;background:var(--ink);color:#000;font:700 13px var(--sys);display:grid;place-items:center;flex:0 0 auto;margin-top:10px}
    .topic-template-pt-step .fld{flex:1;min-width:0}
    .topic-template-pt-step .topic-template-pt-ta{min-height:46px;height:46px;padding:11px 12px}
    .topic-template-pt-step .ops{display:flex;flex-direction:column;gap:4px}
    .topic-template-pt-step .ops .topic-template-pt-ib{width:28px;height:28px}
    .topic-template-pt-step .opsr{display:flex;gap:4px;margin-top:8px}
    /* info */
    .topic-template-pt-segb{display:flex;background:rgba(118,118,128,.24);border-radius:8px;padding:2px;gap:2px}
    .topic-template-pt-segb button{flex:1;height:32px;border:0;border-radius:8px;background:none;color:var(--ink);font:500 13px var(--sys);cursor:pointer;transition:background .25s var(--spring)}
    .topic-template-pt-segb button.sel{background:#636366;font-weight:600;box-shadow:0 3px 8px rgba(0,0,0,.25)}
    .topic-template-pt-stp{display:inline-flex;align-items:center;background:rgba(118,118,128,.24);border-radius:8px;overflow:hidden;flex:0 0 auto}
    .topic-template-pt-stp button{width:40px;height:32px;border:0;background:none;color:var(--ink);font-size:20px;cursor:pointer}
    .topic-template-pt-stp button[disabled]{opacity:.3;pointer-events:none}
    .topic-template-pt-stp b{min-width:64px;text-align:center;font:600 13px var(--sys);font-variant-numeric:tabular-nums;border-left:.5px solid var(--line);border-right:.5px solid var(--line);line-height:32px}
    .topic-template-pt-cats{display:flex;flex-wrap:wrap;gap:8px}
    .topic-template-pt-cat{display:inline-flex;align-items:center;gap:6px;height:34px;padding:0 6px 0 10px;border-radius:16px;font:500 13px var(--sys);border:0;cursor:pointer}
    .topic-template-pt-cat img{width:20px;height:20px;object-fit:contain}
    .topic-template-pt-cat .x{width:20px;height:20px;border-radius:8px;background:rgba(0,0,0,.25);display:grid;place-items:center}
    .topic-template-pt-cat .x svg{width:10px;height:10px}
    .topic-template-pt-cat.add{background:none;border:1px dashed rgba(255,255,255,.25);color:var(--ink2);padding:0 12px}
    .topic-template-pt-cat.add svg{width:13px;height:13px}
    .topic-template-pt-fold{cursor:pointer}
    .topic-template-pt-fold .car{transition:transform .3s var(--spring);display:inline-flex}
    .topic-template-pt-fold .car.open{transform:rotate(90deg)}
    .topic-template-pt-addmod{margin:16px 16px 0;height:50px;border-radius:16px;border:1px dashed rgba(255,255,255,.24);background:none;color:var(--ink);font:600 15px var(--sys);display:flex;align-items:center;justify-content:center;gap:6px;cursor:pointer;width:calc(100% - 32px)}
    .topic-template-pt-addmod svg{width:16px;height:16px}
    .topic-template-pt-bar .btn{height:52px;font-size:15px}
    .topic-template-pt-hero-mp{margin-top:22px}
    .topic-template-pt-hero-mp .topic-template-pt-cover{aspect-ratio:1/1}
    .topic-template-pt-namerow textarea{flex:1;min-width:0;background:none;border:0;outline:none;color:var(--ink);font:700 20px/1.3 var(--sysd);padding:6px 0;resize:none;overflow:hidden}
    .topic-template-pt-namerow textarea::placeholder{color:var(--ph)}
    .topic-template-pt-sec .topic-template-pt-pill{height:32px}
    .topic-template-pt-bar .btn.secondary{flex:0 0 auto;padding:0 16px;width:auto}
    .topic-template-pt-banner{margin:4px 16px 10px;padding:12px 14px;border-radius:16px;display:flex;gap:10px;align-items:flex-start;font-size:13px}
    .topic-template-pt-banner svg{flex:0 0 auto;margin-top:1px}
    .topic-template-pt-banner b{display:block;font-size:15px;margin-bottom:2px;color:var(--ink)}
    .topic-template-pt-banner.info{background:rgba(10,132,255,.14);color:#64A8FF}
    .topic-template-pt-banner.err{background:rgba(255,69,58,.14);color:#FF8A80}
    .topic-template-pt-banner.ok{background:rgba(48,209,88,.12);color:#5BE584}
    .topic-template-pt-banner .btn{margin-top:10px}
    .topic-template-pt-badge{height:28px;padding:0 10px;border-radius:12px;background:rgba(255,159,10,.18);color:#FFB340;font:600 12px var(--sys);display:inline-flex;align-items:center;gap:4px}
    .topic-template-pt-res{padding:20px 20px 0;display:flex;flex-direction:column;align-items:center;text-align:center;gap:8px}
    .topic-template-pt-res .big{width:84px;height:84px;border-radius:42px;display:grid;place-items:center;background:rgba(255,159,10,.16);color:#FFB340;margin:18px 0 6px;animation:topic-template-in .5s var(--spring)}
    .topic-template-pt-res .big.ok{background:rgba(48,209,88,.16);color:#5BE584}
    .topic-template-pt-res .big svg{width:40px;height:40px}
    .topic-template-pt-res h2{margin:0;font:700 24px var(--sysd)}
    .topic-template-pt-res p{margin:0;color:var(--ink2);font-size:15px;max-width:30ch}
    .topic-template-pt-sum{display:flex;gap:12px;align-items:center;margin:18px 16px 0;padding:12px;background:var(--elev);border-radius:16px;cursor:pointer;text-align:left}
    .topic-template-pt-sum img{width:72px;height:72px;border-radius:12px;object-fit:cover;flex:0 0 auto;background:var(--raised)}
    .topic-template-pt-sum b{display:block;font:600 15px var(--sysd)}
    .topic-template-pt-sum span{font-size:12px;color:var(--ink3)}
    .topic-template-pt-acts{display:flex;flex-direction:column;gap:10px;margin:22px 16px 30px}
    /* sheets */
    .topic-template-pt-eh{display:flex;align-items:center;justify-content:space-between;padding:0 16px 10px}
    .topic-template-pt-eh b{font:600 17px var(--sysd)}
    .topic-template-pt-eh button{background:none;border:0;color:var(--ink);font:500 15px var(--sys);cursor:pointer;min-width:44px;height:36px}
    .topic-template-pt-eh button.done{font-weight:700;text-align:right}
    .topic-template-pt-gtabs{display:flex;gap:8px;overflow-x:auto;padding:2px 16px 10px;scrollbar-width:none}
    .topic-template-pt-gtabs::-webkit-scrollbar{display:none}
    .topic-template-pt-gtabs button{flex:0 0 auto;height:32px;padding:0 14px;border-radius:16px;border:0;background:rgba(255,255,255,.1);color:var(--ink);font:600 13px var(--sys);cursor:pointer}
    .topic-template-pt-gtabs button.sel{background:#F8F8F8;color:#0A0A0A}
    .topic-template-pt-glist{padding:0 16px}
    .topic-template-pt-grow{display:flex;align-items:center;gap:12px;padding:10px 0;cursor:pointer;border-bottom:.5px solid var(--line)}
    .topic-template-pt-grow .tx{flex:1;min-width:0}
    .topic-template-pt-grow .tx b{display:block;font:600 15px var(--sys)}
    .topic-template-pt-grow .tx span{font-size:12px;color:var(--ink3)}
    .topic-template-pt-grow.off{opacity:.5}
    .topic-template-pt-ck{width:24px;height:24px;border-radius:12px;border:1.5px solid rgba(255,255,255,.3);display:grid;place-items:center;flex:0 0 auto;transition:background .2s}
    .topic-template-pt-ck.on{background:var(--ink);border-color:var(--ink);color:#000}
    .topic-template-pt-ck svg{width:13px;height:13px}
    .topic-template-pt-sfoot{display:flex;align-items:center;gap:10px;padding:12px 16px 0;margin-top:6px;border-top:.5px solid var(--line);font-size:13px;color:var(--ink2)}
    .topic-template-pt-sfoot b{color:var(--ink);font-size:13px;margin-right:8px}
    .topic-template-pt-sfoot .grow{flex:1;min-width:0}
    .topic-template-pt-opt{display:flex;align-items:center;gap:12px;padding:13px 16px;margin:0 8px;border-radius:12px;cursor:pointer}
    .topic-template-pt-opt:active{background:rgba(255,255,255,.08)}
    .topic-template-pt-opt .tx{flex:1;min-width:0}
    .topic-template-pt-opt .tx b{display:block;font:500 15px var(--sys)}
    .topic-template-pt-opt .tx span{font-size:12px;color:var(--ink3)}
    .topic-template-pt-opt .tick{color:var(--link);opacity:0}
    .topic-template-pt-opt.on .tick{opacity:1}
    .topic-template-pt-opt.off{opacity:.45}
    .topic-template-pt-tags{display:flex;flex-wrap:wrap;gap:10px;padding:0 16px}
    .topic-template-pt-tag{display:inline-flex;align-items:center;gap:6px;height:40px;padding:0 14px;border-radius:22px;border:.5px solid rgba(255,255,255,.16);background:rgba(255,255,255,.08);color:var(--ink);font:500 15px var(--sys);cursor:pointer;transition:background .2s}
    .topic-template-pt-tag.on{background:rgba(48,209,88,.16);border-color:rgba(48,209,88,.5);color:#5BE584}
    .topic-template-pt-tag svg{width:16px;height:16px}
    .topic-template-pt-catgrid{display:grid;grid-template-columns:repeat(3,1fr);gap:10px;padding:0 16px}
    .topic-template-pt-catt{border:0;border-radius:16px;padding:12px 6px;display:flex;flex-direction:column;align-items:center;gap:6px;font:500 13px var(--sys);cursor:pointer;position:relative;color:var(--ink);transition:transform .18s var(--spring)}
    .topic-template-pt-catt:active{transform:scale(.95)}
    .topic-template-pt-catt img{width:38px;height:38px;object-fit:contain}
    .topic-template-pt-catt.on{box-shadow:inset 0 0 0 2px currentColor}
    .topic-template-pt-catt .ckm{position:absolute;top:6px;right:6px;width:18px;height:18px;border-radius:8px;background:var(--ink);color:#000;display:grid;place-items:center}
    .topic-template-pt-catt .ckm svg{width:10px;height:10px}
    .topic-template-pt-cp-note{font-size:13px;color:var(--ink3);text-align:center;margin:-6px 16px 12px}
    .topic-template-pt-cpli{display:flex;align-items:center;gap:12px;padding:10px 16px}
    .topic-template-pt-cpli .av{width:40px;height:40px;border-radius:22px;display:grid;place-items:center;font:600 15px var(--sys);color:#fff;flex:0 0 auto;object-fit:cover}
    .topic-template-pt-cpli .tx{flex:1;min-width:0}
    .topic-template-pt-cpli .tx b{display:block;font:500 15px var(--sys)}
    .topic-template-pt-cpli .tx span{font-size:12px;color:var(--ink3)}
    .topic-template-pt-cpli .btn[disabled]{opacity:.45}
    /* preview */
    .topic-template-pt-pv{display:flex;flex-direction:column;min-height:calc(100% - 20px)}
    .topic-template-pt-pvpager{display:flex;gap:4px;padding:0 16px}
    .topic-template-pt-pvpager i{flex:1;height:3px;border-radius:2px;background:rgba(255,255,255,.18);transition:background .3s}
    .topic-template-pt-pvpager i.on{background:var(--ink)}
    .topic-template-pt-pvstep{font-size:12px;color:var(--ink3);padding:8px 16px 0}
    .topic-template-pt-pvbody{flex:1;padding:16px}
    .topic-template-pt-pvcover{border-radius:22px;overflow:hidden;aspect-ratio:16/10;background:var(--raised)}
    .topic-template-pt-pvcover img{width:100%;height:100%;object-fit:cover;display:block}
    .topic-template-pt-pvbadge{display:inline-block;margin-top:16px;padding:4px 10px;border-radius:12px;background:rgba(48,209,88,.16);color:#5BE584;font:600 12px var(--sys)}
    .topic-template-pt-pvt{font:800 24px/1.25 var(--sysd);margin:8px 0 4px}
    .topic-template-pt-pvm{color:var(--ink2);font-size:13px}
    .topic-template-pt-pvd{color:var(--ink2);font-size:15px;margin-top:12px;line-height:1.55}
    .topic-template-pt-pvcard{background:var(--elev);border-radius:22px;padding:18px}
    .topic-template-pt-pvch{display:flex;align-items:center;gap:10px;margin-bottom:12px;color:var(--ink2);font:600 13px var(--sys)}
    .topic-template-pt-pvq{font:700 20px/1.35 var(--sysd);margin-bottom:14px}
    .topic-template-pt-pvc{display:flex;align-items:center;gap:10px;padding:12px 14px;border-radius:12px;background:var(--raised);margin-bottom:8px;cursor:pointer;border:1.5px solid transparent;width:100%;color:var(--ink);font:500 15px var(--sys);text-align:left}
    .topic-template-pt-pvc.on{border-color:var(--ink)}
    .topic-template-pt-pvc i{font-style:normal;width:24px;height:24px;border-radius:12px;background:rgba(255,255,255,.12);display:grid;place-items:center;font:600 12px var(--sys)}
    .topic-template-pt-pvtile{height:140px;border-radius:16px;border:1px dashed rgba(255,255,255,.25);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:8px;color:var(--ink2);cursor:pointer;background:none;width:100%;font:500 15px var(--sys)}
    .topic-template-pt-pvtile svg{width:30px;height:30px}
    .topic-template-pt-pvroll{font:800 64px/1 var(--cond);text-align:center;margin:10px 0;animation:topic-template-in .45s var(--spring)}
    .topic-template-pt-pvwrong{color:#FF6961;font-size:13px;margin-top:10px;display:flex;gap:6px;align-items:center}
    .topic-template-pt-pvhint{margin-top:12px;padding:12px 14px;border-radius:12px;background:rgba(10,132,255,.14);color:#64A8FF;font-size:13px}
    .topic-template-pt-pvsim{display:inline-block;margin-bottom:10px;padding:3px 9px;border-radius:8px;background:rgba(255,255,255,.1);font-size:12px;color:var(--ink2)}
    .topic-template-pt-pvnav{display:flex;align-items:center;justify-content:space-between;padding:10px 24px 6px}
    .topic-template-pt-pvnav span{font:600 13px var(--sys);color:var(--ink2);font-variant-numeric:tabular-nums}
    .topic-template-pt-pvnav .glass-btn[disabled]{opacity:.3;pointer-events:none}
    .topic-template-pt-pvdone{text-align:center;padding-top:30px}
    .topic-template-pt-pvdone .ok{width:96px;height:96px;border-radius:48px;background:rgba(48,209,88,.16);color:#5BE584;display:grid;place-items:center;margin:0 auto 18px;animation:topic-template-in .5s var(--spring)}
    .topic-template-pt-pvdone .ok svg{width:46px;height:46px}
    .topic-template-pt-pvbeat{margin-bottom:22px}
    .topic-template-pt-pvbeat .tg{display:flex;align-items:center;gap:8px;font:600 12px var(--sys);color:var(--ink3);margin-bottom:8px}
    .topic-template-pt-pvbeat .tg::before{content:"";width:18px;height:2px;background:var(--purple);border-radius:1px}
    .topic-template-pt-pvbeat img{width:100%;border-radius:12px;margin-bottom:8px;aspect-ratio:16/10;object-fit:cover}
    .topic-template-pt-pvbeat p{margin:0;font-size:15px;line-height:1.7;color:var(--ink)}
    .topic-template-pt-pvrw{display:flex;align-items:center;gap:14px;padding:16px;border-radius:16px;background:var(--elev);margin-bottom:10px}
    .topic-template-pt-pvrw .l{width:52px;height:52px;border-radius:12px;display:grid;place-items:center;font:700 17px var(--sysd);flex:0 0 auto}
    /* ---- publish activity wizard ---- */
    .topic-template-pa{min-height:calc(100% - 106px);display:flex;flex-direction:column}
    .topic-template-pa>.topic-template-pa-bar{margin-top:auto}
    .topic-template-pa-dots{display:flex;gap:14px;margin:-4px 16px 14px;flex-wrap:wrap}
    .topic-template-pa-dot{display:inline-flex;align-items:center;gap:6px;background:none;border:0;color:var(--ink3);font:500 13px var(--sys);cursor:pointer;padding:4px 0}
    .topic-template-pa-dot i{width:7px;height:7px;border-radius:4px;background:rgba(255,255,255,.25);transition:width .3s var(--spring),background .3s}
    .topic-template-pa-dot.cur{color:var(--ink);font-weight:700}
    .topic-template-pa-dot.cur i{width:18px;background:var(--ink)}
    .topic-template-pa-dot.done{color:var(--ink2)}
    .topic-template-pa-dot.done i{background:var(--green)}
    .topic-template-pa-f{margin:0 16px 14px}
    .topic-template-pa-f>label{display:block;font:600 15px var(--sys);margin:0 2px 8px}
    .topic-template-pa-f>label em{font-style:normal;color:#FF6961;margin-left:2px}
    .topic-template-pa-c{display:flex;align-items:center;gap:10px;min-height:50px;background:var(--elev);border-radius:12px;padding:0 14px;cursor:pointer;transition:box-shadow .2s}
    .topic-template-pa-c input,.topic-template-pa-c textarea{flex:1;min-width:0;background:none;border:0;outline:none;color:var(--ink);font:15px/1.45 var(--sys);padding:13px 0}
    .topic-template-pa-c textarea{min-height:130px;resize:none}
    .topic-template-pa-c input::placeholder,.topic-template-pa-c textarea::placeholder{color:var(--ph)}
    .topic-template-pa-c .ph{color:var(--ph);flex:1}
    .topic-template-pa-c .v{flex:1;color:var(--ink)}
    .topic-template-pa-c>svg{opacity:.5;flex:0 0 auto}
    .topic-template-pa-c:focus-within{box-shadow:inset 0 0 0 1.5px rgba(255,255,255,.35)}
    .topic-template-pa-f.is-err .topic-template-pa-c{box-shadow:inset 0 0 0 1.5px rgba(255,69,58,.8);background:rgba(255,69,58,.1)}
    .topic-template-pa-dates{display:flex;align-items:center;gap:8px;flex:1}
    .topic-template-pa-dates span{flex:1;text-align:center;font-size:15px}
    .topic-template-pa-dates span.ph{color:var(--ph)}
    .topic-template-pa-upl{width:120px;height:120px;border-radius:16px;border:1px dashed rgba(255,255,255,.25);background:none;color:var(--ink2);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:6px;cursor:pointer;font-size:13px;position:relative;overflow:hidden}
    .topic-template-pa-upl img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
    .topic-template-pa-upl .x{position:absolute;top:6px;right:6px;width:24px;height:24px;border-radius:12px;background:rgba(0,0,0,.6);display:grid;place-items:center;color:#fff;z-index:1}
    .topic-template-pa-upl .x svg{width:12px;height:12px}
    .topic-template-pa-tk{margin:0 16px 14px;padding:14px;background:var(--elev);border-radius:16px}
    .topic-template-pa-tkhd{display:flex;justify-content:space-between;align-items:center;margin-bottom:8px;font:600 15px var(--sys)}
    .topic-template-pa-tkrow{display:flex;gap:10px;margin-top:10px}
    .topic-template-pa-tkrow>div{flex:1;min-width:0}
    .topic-template-pa-tkrow small{display:block;font:500 12px var(--sys);color:var(--ink2);margin:0 2px 6px}
    .topic-template-pa-num{display:flex;align-items:center;background:var(--raised);border-radius:12px;overflow:hidden;height:44px}
    .topic-template-pa-num button{width:38px;height:44px;border:0;background:none;color:var(--ink);font-size:20px;cursor:pointer;flex:0 0 auto}
    .topic-template-pa-num input{flex:1;min-width:0;width:100%;background:none;border:0;outline:none;color:var(--ink);font:600 15px var(--sys);text-align:center;font-variant-numeric:tabular-nums}
    .topic-template-pa-tk .topic-template-pt-in{background:var(--raised)}
    .topic-template-pa-tk.is-err{box-shadow:inset 0 0 0 1.5px rgba(255,69,58,.7)}
    .topic-template-pa-co{display:flex;align-items:center;gap:12px;padding:10px 14px}
    .topic-template-pa-co+.topic-template-pa-co{border-top:.5px solid var(--line)}
    .topic-template-pa-co .av{width:36px;height:36px;border-radius:16px;display:grid;place-items:center;font:600 13px var(--sys);color:#fff;flex:0 0 auto;object-fit:cover}
    .topic-template-pa-co b{flex:1;font:500 15px var(--sys)}
    .topic-template-pa-co .own{font-size:12px;color:#FFB340;background:rgba(255,159,10,.16);padding:3px 9px;border-radius:8px}
    .topic-template-pa-review{margin:4px 16px 14px;padding:14px 16px;border-radius:16px;background:rgba(10,132,255,.1);border:.5px solid rgba(10,132,255,.3)}
    .topic-template-pa-review b{display:block;font:600 13px var(--sys);margin-bottom:4px;color:#64A8FF}
    .topic-template-pa-review p{margin:0;font-size:13px;color:var(--ink2);line-height:1.55}
    .topic-template-pa-consent{display:flex;gap:10px;align-items:flex-start;margin:4px 16px 14px;background:none;border:0;color:var(--ink2);font:13px/1.5 var(--sys);text-align:left;cursor:pointer;padding:0}
    .topic-template-pa-consent i{width:22px;height:22px;border-radius:12px;border:1.5px solid rgba(255,255,255,.35);display:grid;place-items:center;flex:0 0 auto;margin-top:-1px}
    .topic-template-pa-consent.on i{background:var(--green);border-color:var(--green);color:#000}
    .topic-template-pa-consent i svg{width:12px;height:12px}
    .topic-template-pa-bar .btn.secondary{flex:0 0 96px}
    .topic-template-pa-bar .btn.primary.is-off{opacity:.45}
    .screen[data-page="publish-activity"]{background:#F3F4F4;color:#000}
    .phone:has(.stack>.screen[data-page="publish-activity"]:last-child) .status{color:#000}
    .screen[data-page="publish-activity"] .lt{color:#000!important;margin-top:20px!important;margin-bottom:8px!important;font:800 29px/1.22 var(--sysd)!important}
    .screen[data-page="publish-activity"] .nav .glass-btn{color:#000;background:transparent;border-color:transparent;backdrop-filter:none;-webkit-backdrop-filter:none}
    .screen[data-page="publish-activity"] .topic-template-pa-dot{color:#6B6B6B;font:400 11px var(--sys)}
    .screen[data-page="publish-activity"] .topic-template-pa-dot i{width:6px;height:6px;background:#DBDBDB}
    .screen[data-page="publish-activity"] .topic-template-pa-dot.cur{color:#000;font-weight:600}
    .screen[data-page="publish-activity"] .topic-template-pa-dot.cur i,.screen[data-page="publish-activity"] .topic-template-pa-dot.done i{width:6px;background:#000}
    .screen[data-page="publish-activity"] .topic-template-pa-f>label{color:#000;font:600 14px var(--sys)}
    .screen[data-page="publish-activity"] .topic-template-pa-f>label em{color:#E5484D}
    .screen[data-page="publish-activity"] .topic-template-pa-c{background:#fff;border:1px solid #E8E8E8;border-radius:8px;box-shadow:none}
    .screen[data-page="publish-activity"] .topic-template-pa-c input,.screen[data-page="publish-activity"] .topic-template-pa-c textarea,.screen[data-page="publish-activity"] .topic-template-pa-c .v{color:#000}
    .screen[data-page="publish-activity"] .topic-template-pa-c .ph,.screen[data-page="publish-activity"] .topic-template-pa-c input::placeholder,.screen[data-page="publish-activity"] .topic-template-pa-c textarea::placeholder{color:#737373}
    .screen[data-page="publish-activity"] .topic-template-bar{background:#F3F4F4;border-top:1px solid #E8E8E8;backdrop-filter:none;-webkit-backdrop-filter:none}
    .screen[data-page="publish-activity"] .topic-template-pa-bar .btn.secondary{flex:0 0 85px;height:44px;background:#EEEEEE;color:#000;border:0}
    .screen[data-page="publish-activity"] .topic-template-pa-bar .btn.primary{height:44px;background:#000;color:#fff}
    .screen[data-page="publish-activity"] .topic-template-pa-bar .btn.primary.is-off{background:#fff;color:#C4C4C4;opacity:1}
    .screen[data-page="publish-activity"] .sk{background:#E4E4E4}
    .topic-template-pa-gate{display:flex;flex-direction:column;align-items:center;text-align:center;padding:72px 16px 24px;color:#000}
    .topic-template-pa-gate b{font:600 14px/1.4 var(--sys);color:#000}
    .topic-template-pa-gate .sub{margin-top:8px;font-size:14px;color:#6B6B6B;line-height:1.4}
    .topic-template-pa-gate .btn{margin-top:12px;height:44px;width:auto;padding:0 22px;background:#000;color:#fff;font:600 15px var(--sys)}
    .topic-template-pa-fill{flex:1;display:flex;min-height:0}
    .topic-template-pa-fill>.topic-template-pa-gate{flex:1;justify-content:center;padding:24px 16px}
    .topic-template-pa-gate.lg b{font-size:18px}
    .screen[data-page="publish-activity"] .topic-template-pa-cover{min-height:88px;padding:12px;align-items:flex-start;justify-content:flex-start}
    .screen[data-page="publish-activity"] .topic-template-pa-plus,.screen[data-page="publish-activity"] .topic-template-pa-thumb{width:80px;height:80px;border-radius:8px;border:1px dashed #C8C8C8;background:#F3F4F4;color:#8A8A8A;display:grid;place-items:center;position:relative;overflow:hidden;padding:0}
    .screen[data-page="publish-activity"] .topic-template-pa-thumb img{width:100%;height:100%;object-fit:cover}
    .screen[data-page="publish-activity"] .topic-template-pa-thumb .x{position:absolute;top:-2px;right:-2px;width:22px;height:22px;border-radius:11px;background:rgba(0,0,0,.55);color:#fff;display:grid;place-items:center}
    .screen[data-page="publish-activity"] .topic-template-pa-co-box{background:#fff;border:1px solid #E8E8E8;border-radius:8px;min-height:72px;display:flex;flex-direction:column;align-items:center;justify-content:center}
    .screen[data-page="publish-activity"] .topic-template-pa-co-box.has{align-items:stretch}
    .screen[data-page="publish-activity"] .topic-template-pa-addmore{width:100%;min-height:44px;background:none;border:0;color:#111;font:400 14px var(--sys);display:flex;align-items:center;justify-content:center;gap:4px}
    .screen[data-page="publish-activity"] .topic-template-pa-co-box.has .topic-template-pa-addmore{border-top:1px solid #E8E8E8}
    .screen[data-page="publish-activity"] .topic-template-pa-tk{margin:0;padding:0;background:none;border-radius:0}
    .screen[data-page="publish-activity"] .topic-template-pa-split{display:flex;gap:10px;margin:0 16px}
    .screen[data-page="publish-activity"] .topic-template-pa-split>.topic-template-pa-f{flex:1;min-width:0;margin-left:0;margin-right:0}
    .screen[data-page="publish-activity"] .topic-template-pa-review{margin:4px 16px 8px;padding:12px 14px;border-radius:12px;background:#F0F0F0;border:0}
    .screen[data-page="publish-activity"] .topic-template-pa-review b{color:#000;font:700 13px var(--sys)}
    .screen[data-page="publish-activity"] .topic-template-pa-review p{color:#6B6B6B;font-size:12px;line-height:1.45}
    .screen[data-page="publish-activity"] .topic-template-pa-addtk{display:flex;align-items:center;justify-content:center;gap:4px;margin:8px auto 18px;height:40px;padding:0 18px;background:#EEEEEE;color:#000;border:0;border-radius:999px;font:600 14px var(--sys)}
    .screen[data-page="publish-activity"] .topic-template-pa-c textarea{min-height:110px}
    .topic-template-pa-tsw{display:flex;align-items:stretch;gap:8px;padding:0 16px 12px}
    .topic-template-pa-tp{flex:1;border-radius:12px;background:rgba(255,255,255,.06);border:1.5px solid transparent;padding:10px 12px;cursor:pointer;text-align:left;color:var(--ink)}
    .topic-template-pa-tp small{display:block;font-size:12px;color:var(--ink3)}
    .topic-template-pa-tp b{font:600 15px var(--sys)}
    .topic-template-pa-tp.on{border-color:var(--ink);background:rgba(255,255,255,.1)}
    .topic-template-pa-tp.lock{opacity:.5}
    .topic-template-pa-wheel{display:flex;gap:4px;padding:0 16px;position:relative}
    .topic-template-pa-wheel::before{content:"";position:absolute;left:16px;right:16px;top:90px;height:40px;border-radius:8px;background:rgba(255,255,255,.1);pointer-events:none}
    .topic-template-pa-col{flex:1;height:220px;overflow-y:auto;scroll-snap-type:y mandatory;scrollbar-width:none;padding:90px 0;position:relative;-webkit-mask:linear-gradient(transparent,#000 30%,#000 70%,transparent);mask:linear-gradient(transparent,#000 30%,#000 70%,transparent)}
    .topic-template-pa-col::-webkit-scrollbar{display:none}
    .topic-template-pa-col.d{flex:1.6}
    .topic-template-pa-col button{display:block;width:100%;height:40px;border:0;background:none;color:var(--ink2);font:500 15px var(--sys);scroll-snap-align:center;cursor:pointer;font-variant-numeric:tabular-nums}
    .topic-template-pa-col button.sel{color:var(--ink);font-weight:600;font-size:17px}
    .topic-template-pa-tl{display:flex;gap:4px;padding:0 16px 6px;font-size:12px;color:var(--ink3)}
    .topic-template-pa-tl span{flex:1;text-align:center}.topic-template-pa-tl span.d{flex:1.6}
    .topic-template-pa-tgrid{display:grid;grid-template-columns:1fr 1fr;gap:10px;padding:0 16px}
    .topic-template-pa-tcard{border-radius:16px;overflow:hidden;background:var(--elev);cursor:pointer;border:2px solid transparent;text-align:left;padding:0;color:var(--ink);position:relative}
    .topic-template-pa-tcard.on{border-color:var(--ink)}
    .topic-template-pa-tcard img{width:100%;aspect-ratio:4/3;object-fit:cover;display:block}
    .topic-template-pa-tcard div{padding:8px 10px 10px}
    .topic-template-pa-tcard b{display:block;font:600 13px var(--sys);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .topic-template-pa-tcard span{font-size:12px;color:var(--ink3)}
    .topic-template-pa-tcard .rv{position:absolute;top:8px;left:8px;font-size:12px;padding:2px 8px;border-radius:8px;background:rgba(255,159,10,.9);color:#000;font-weight:600}
    .topic-template-pa-tcard.rev{opacity:.6}
    .screen[data-page="template-editor"]:has(.tt-fresh-page){background:#F3F4F4;color:#000}
    .screen[data-page="template-editor"]:has(.tt-fresh-page)>.amb{display:none}
    .phone:has(.stack>.screen[data-page="template-editor"]:last-child:has(.tt-fresh-page)) .status{color:#000}
    .screen[data-page="template-editor"]:has(.tt-fresh-page) .nav .t,.screen[data-page="template-editor"]:has(.tt-fresh-page) .glass-btn{color:#000}
    .screen[data-page="template-editor"]:has(.tt-fresh-page) .topic-template-pt-sec b{color:#000;font:700 15px var(--sys)}
    .screen[data-page="template-editor"]:has(.tt-fresh-page) .topic-template-pt-pill{background:transparent;color:#6B6B6B;font-weight:400;height:auto;padding:0}
    .screen[data-page="template-editor"]:has(.tt-fresh-page) .topic-template-pt-box{background:#fff!important;border-radius:12px;color:#000}
    .screen[data-page="template-editor"]:has(.tt-fresh-page) .topic-template-pt-box .topic-template-pt-pill{background:#EEEEEE;color:#000;height:28px;padding:0 10px;border-radius:14px;font-weight:500}
    .screen[data-page="template-editor"]:has(.tt-fresh-page) .topic-template-pt-row .tx b{color:#000}
    #sheet:has([data-pt-sheet="game"]){background:#fff!important;color:#000;backdrop-filter:none!important;-webkit-backdrop-filter:none!important;border-color:#E8E8E8;max-height:78%}
    #sheet:has([data-pt-sheet="game"]) .grab::before{background:#fff!important}
    #sheet:has([data-pt-sheet="game"]) .grab::after{background:#DBDBDB}
    #sheet:has([data-pt-sheet="game"]) .topic-template-pt-eh b,#sheet:has([data-pt-sheet="game"]) .topic-template-pt-eh button{color:#000}
    #sheet:has([data-pt-sheet="game"]) .topic-template-pt-eh button.done{font-weight:600}
    #sheet:has([data-pt-sheet="game"]) .topic-template-pt-gtabs button{background:#F2F2F2;color:#000}
    #sheet:has([data-pt-sheet="game"]) .topic-template-pt-gtabs button.sel{background:#000;color:#fff}
    #sheet:has([data-pt-sheet="game"]) .topic-template-pt-grow{border-bottom-color:#F0F0F0}
    #sheet:has([data-pt-sheet="game"]) .topic-template-pt-grow .tx b{color:#000}
    #sheet:has([data-pt-sheet="game"]) .topic-template-pt-grow .tx span{color:#8A8A8A}
    #sheet:has([data-pt-sheet="game"]) .topic-template-pt-ck{border-color:#D0D0D0}
    #sheet:has([data-pt-sheet="game"]) .topic-template-pt-sfoot{color:#6B6B6B;border-top-color:#F0F0F0}
    #sheet:has([data-pt-sheet="game"]) .topic-template-pt-pill{background:#F2F2F2;color:#000}
    @media (prefers-reduced-motion: reduce){
      .topic-template-pi,.topic-template-pi-field,.topic-template-pi-copy,.topic-template-pi-cta{animation:none!important;transition:none!important}
      .topic-template-pt-res .big,.topic-template-pt-pvroll,.topic-template-pt-pvdone .ok{animation:none}
    }
  `);

  /* ============================================================ shared bits */
  const getP = (o, path) => path.split('.').reduce((a, k) => (a == null ? a : a[k]), o);
  const setP = (o, path, v) => { const ks = path.split('.'); const last = ks.pop(); const t = ks.reduce((a, k) => a[k], o); t[last] = v; };
  const ROOTS = {};
  const setPath = (full, v) => { const i = full.indexOf('.'); setP(ROOTS[full.slice(0, i)](), full.slice(i + 1), v); };
  const getPath = (full) => { const i = full.indexOf('.'); return getP(ROOTS[full.slice(0, i)](), full.slice(i + 1)); };
  const ACTS = {};
  const LIVE = {};
  const screenOf = (id) => [...document.querySelectorAll(`#stack .screen[data-page="${id}"]`)].pop() || null;
  const topIs = (id) => { const s = [...document.querySelectorAll('#stack .screen')].filter((x) => !x.classList.contains('leave')).pop(); return s && s.dataset.page === id ? s : null; };
  /* scroll only the screen (never the phone frame) so overlays below the fold stay hidden */
  function scrollToEl(el) {
    const scr = el && el.closest('.screen'); if (!scr) return;
    const top = el.getBoundingClientRect().top - scr.getBoundingClientRect().top + scr.scrollTop - scr.clientHeight / 2 + el.offsetHeight / 2;
    scr.scrollTo({ top: Math.max(0, top), behavior: reduceMotion() ? 'auto' : 'smooth' });
  }
  const errMsg = (m) => m ? `<div class="${C}errmsg" role="alert">${I('warn', 13)}${esc(m)}</div>` : '';
  const toggleBtn = (on, name, data, label) => `<button class="toggle${on ? ' on' : ''}" role="switch" aria-checked="${on}" aria-label="${esc(label || '')}"${act(name, data)}></button>`;
  const field = (path, val, ph, opts) => {
    const o = opts || {};
    const attrs = ` data-ptf="${path}"${o.max ? ` maxlength="${o.max}"` : ''}${o.num ? ' inputmode="numeric" data-num="1"' : ''}${o.errk ? ` data-errk="${o.errk}"` : ''}${o.live ? ` data-live="${o.live}"` : ''} placeholder="${esc(ph || '')}" aria-label="${esc(o.label || ph || '')}"`;
    return o.ta ? `<textarea class="${C}ta tt5-auto${o.err ? ' is-err' : ''}"${attrs}${o.rows ? ` rows="${o.rows}"` : ''}>${esc(val)}</textarea>` : `<input class="${C}in${o.err ? ' is-err' : ''}" value="${esc(val)}"${attrs}>`;
  };
  const avatarHue = (s) => { let h = 0; for (const ch of String(s)) h = (h * 31 + ch.charCodeAt(0)) % 360; return `hsl(${h} 45% 42%)`; };
  const avatarEl = (p, cls) => p.avatar ? `<img class="${cls}" src="${p.avatar}" alt="">` : `<span class="${cls}" style="background:${avatarHue(p.name)}" aria-hidden="true">${esc(p.name.slice(0, 1))}</span>`;

  document.addEventListener('click', (e) => {
    const el = e.target.closest('[data-ttact^="pt-"]');
    if (!el || el.disabled) return;
    const fn = ACTS[el.dataset.ttact.slice(3)];
    if (fn) { e.preventDefault(); fn(el, e); }
  });
  document.addEventListener('input', (e) => {
    const el = e.target.closest('[data-ptf]');
    if (!el) return;
    let v = el.value;
    if (el.dataset.num) { v = v.replace(/[^\d.]/g, ''); if (v !== el.value) el.value = v; }
    setPath(el.dataset.ptf, v);
    document.querySelectorAll(`[data-ptcount="${el.dataset.ptf}"]`).forEach((c) => { c.textContent = `${v.length}/${c.dataset.max}`; });
    if (el.dataset.errk) {
      const root = ROOTS[el.dataset.ptf.split('.')[0]]();
      if (root.errors) delete root.errors[el.dataset.errk];
      el.classList.remove('is-err');
      const box = el.closest('.is-err'); if (box) { box.classList.remove('is-err'); const m = box.querySelector(`.${C}errmsg`); if (m) m.remove(); }
    }
    if (el.dataset.ptf.startsWith('ed.')) ED.dirty = true;
    if (el.dataset.live && LIVE[el.dataset.live]) LIVE[el.dataset.live](el);
  });

  // the title is an auto-growing textarea (never truncated) but stays one logical line
  document.addEventListener('keydown', (e) => { if (e.key === 'Enter' && e.target.matches && e.target.matches('textarea[data-ptf="ed.title"]')) e.preventDefault(); });

  /* generic choice sheet (MP choice-sheet / cy-dropdown) */
  let CHOICE = { title: '', options: [], value: null, pick: null, back: '' };
  function openChoice(cfg) { CHOICE = cfg; P.openSheet('choice'); }
  const choiceSheet = () => `<div data-pt-sheet="choice"><h4>${esc(CHOICE.title)}</h4>${CHOICE.options.map((o, i) => `<div class="${C}opt${String(o.key) === String(CHOICE.value) ? ' on' : ''}${o.reason ? ' off' : ''}" role="radio" aria-checked="${String(o.key) === String(CHOICE.value)}"${act('choice', { i })}><div class="tx"><b>${esc(o.label)}</b>${o.sub || o.reason ? `<span>${esc(o.reason || o.sub)}</span>` : ''}</div><span class="tick">${I('check', 18)}</span></div>`).join('')}</div>`;
  ACTS.choice = (el) => {
    const o = CHOICE.options[+el.dataset.i];
    if (!o) return;
    if (o.reason) { P.toast(o.reason); return; }
    P.closeOverlays();
    if (CHOICE.pick) CHOICE.pick(o.key, o);
    if (CHOICE.back) setTimeout(() => P.openSheet(CHOICE.back, true), 320);
  };
  function repaintSheet() {
    const w = document.querySelector('#sheet.on [data-pt-sheet]');
    if (w && SHEETS[w.dataset.ptSheet]) w.outerHTML = SHEETS[w.dataset.ptSheet]();
    // 12-19: a tall sheet already carries the kit's header (proto.js adoptHeader); drop the repainted copy of the own one
    const sh = document.getElementById('sheet');
    if (sh && sh.classList.contains('tall') && sh.querySelector('.tall-hd')) sh.querySelectorAll('[data-pt-sheet] > .topic-template-pt-eh').forEach((h) => h.remove());
  }
  const SHEETS = { choice: choiceSheet };

  /* collaborator picker (MP components/collaborator-picker) — shared by editor + activity */
  const PEOPLE = [
    { id: 'u1', name: '阿柚', follow: '互相关注' }, { id: 'u2', name: '小林同学', follow: '已关注' }, { id: 'u3', name: 'Momo', follow: '互相关注' },
    { id: 'u4', name: '城市漫步者', follow: '已关注' }, { id: 'u5', name: '陈一', follow: '粉丝' }, { id: 'u6', name: '老周的相机', follow: '互相关注' },
    { id: 'u7', name: '外滩夜行俱乐部', follow: '已关注', disabled: true },
  ];
  const CP = { q: '', target: 'ed' };
  ROOTS.cp = () => CP;
  function cpList() {
    if (CP.mode === 'error') return `<div class="state-box" style="margin:20px 16px"><span class="ico">${I('warn', 26)}</span><b>合作者列表加载失败</b><button class="btn secondary" data-close>稍后添加</button></div>`;
    if (CP.mode === 'empty') return `<div class="state-box" style="margin:20px 16px"><span class="ico">${I('people', 26)}</span><b>暂无可邀请用户</b><button class="btn secondary" data-close>稍后添加</button></div>`;
    const chosen = CP.target === 'ac' ? AC.collabs : ED.collabs;
    const list = PEOPLE.filter((p) => !CP.q || p.name.toLowerCase().includes(CP.q.toLowerCase()));
    const more = CP.mode === 'more' ? `<div class="banner err" style="margin:8px 16px">更多合作者加载失败 <button class="link" data-close>重试</button></div>` : '';
    if (!list.length) return `<div class="state-box" style="margin:20px 16px"><span class="ico">${I('people', 26)}</span><b>暂无可邀请用户</b><button class="btn secondary" data-close>稍后添加</button></div>`;
    return list.map((p) => {
      const on = chosen.includes(p.id);
      return `<div class="${C}cpli">${avatarEl(p, 'av')}<div class="tx"><b>${esc(p.name)}</b><span>关注：${esc(p.follow)}</span></div>${p.disabled ? '<button class="btn secondary small" disabled data-ttact="pt-noop">无法邀请</button>' : on ? `<button class="btn secondary small"${act('cpinv', { id: p.id })}>已邀请</button>` : `<button class="btn secondary small"${act('cpinv', { id: p.id })}>邀请</button>`}</div>`;
    }).join('') + more;
  }
  SHEETS.collab = () => `<div data-pt-sheet="collab"><h4>选择合作者</h4><p class="${C}cp-note">合作者可编辑内容，不参与结算</p><div class="searchf" style="margin-bottom:8px">${I('search', 16)}<input data-ptf="cp.q" data-live="cp" value="${esc(CP.q)}" placeholder="搜索" aria-label="搜索合作者"></div><div data-pt-cplist>${cpList()}</div></div>`;
  LIVE.cp = () => { const l = document.querySelector('#sheet [data-pt-cplist]'); if (l) l.innerHTML = cpList(); };
  ACTS.noop = () => P.toast('该用户暂时无法邀请');
  ACTS.cpinv = (el) => {
    const list = CP.target === 'ac' ? AC.collabs : ED.collabs;
    const id = el.dataset.id; const i = list.indexOf(id);
    if (i >= 0) { list.splice(i, 1); P.toast('已取消邀请'); } else { list.push(id); P.toast('已邀请'); }
    LIVE.cp();
    if (CP.target === 'ac') paintAC(); else { ED.dirty = true; paintED(); }
  };

  /* ============================================================ 1. publish-template (intro) */
  const INTRO_COVERS = D.games.map((g) => g.cover).concat(['game-city-camera', 'game-music-corner', 'game-midnight-radio', 'game-flavor-stamp', 'game-table-bingo', 'game-coffee-personality'].map(tt.cover));
  const ORB = { N: 8, SLOT: 142, R: 312, DRIFT: 38 / 142, TAU: 0.2, EVERY: 2.65, RMAX: 48, LEVELS: [1, 0.7, 0.85, 1, 1, 0.6], STAG: 0.17, SPAN: 0.49 };
  function orbitCreate(n, R) { const span = n * ORB.SLOT / R; return { n, R, a0: -span / 2, a1: span / 2, P: 0, vel: ORB.DRIFT, kick: 0, kick0: 1, kickDist: 1, since: 1.4, lvl: 0, from: 1, to: 1, pairs: null }; }
  const slotOf = (o, i) => (((o.P + i) % o.n) + o.n) % o.n;
  function orbitSpin(o, k) { o.pairs = []; for (let i = 0; i < o.n; i++) o.pairs.push(Math.floor(slotOf(o, i) / 2)); o.from = o.from + (o.to - o.from) * o.kickDist; o.kick = k; o.kick0 = k; o.kickDist = 0; o.lvl = (o.lvl + 1) % ORB.LEVELS.length; o.to = ORB.LEVELS[o.lvl]; }
  function orbitStep(o, dt, drag) {
    o.since += dt;
    if (!drag && o.since > ORB.EVERY) { o.since = 0; orbitSpin(o, 1 / ORB.TAU); }
    o.kick *= Math.exp(-dt / ORB.TAU);
    if (!drag) o.vel = ORB.DRIFT + o.kick;
    o.P += o.vel * dt;
    o.kickDist = Math.min(1, o.kickDist + (o.kick * dt) / (o.kick0 * ORB.TAU));
  }
  function orbitPlace(o, i, cx, cy) {
    const u = slotOf(o, i); const a = o.a1 - (o.a1 - o.a0) * (u / o.n);
    const pair = o.pairs ? o.pairs[i] : 0;
    const lp = Math.max(0, Math.min(1, (o.kickDist - pair * ORB.STAG) / ORB.SPAN));
    return { u, x: cx + o.R * Math.cos(a), y: cy + o.R * Math.sin(a), r: ORB.RMAX * (o.from + (o.to - o.from) * lp) };
  }
  function startOrbit(root) {
    const field = root.querySelector(`.topic-template-pi-field`);
    if (!field) return;
    const W = 402; const H = 874; const k = W / 390;
    const copyMid = H / 2 / k;
    const R = Math.max(ORB.R, H / k - copyMid + ORB.RMAX * 2);
    let n = Math.ceil(Math.PI * R / ORB.SLOT); if (n % 2) n += 1;
    const cx = 390 + 4 - ORB.RMAX - R; const cy = copyMid;
    const o = orbitCreate(n, R);
    const bubs = []; const img = []; const last = [];
    let next = n % INTRO_COVERS.length;
    for (let i = 0; i < n; i++) {
      const b = document.createElement('div'); b.className = 'topic-template-pi-b';
      img[i] = i % INTRO_COVERS.length; b.style.backgroundImage = `url(${INTRO_COVERS[img[i]]})`;
      field.appendChild(b); bubs.push(b);
    }
    const draw = () => {
      for (let i = 0; i < n; i++) {
        const p = orbitPlace(o, i, cx, cy);
        if (last[i] != null && p.u < last[i] - n / 2) { img[i] = next; next = (next + 1) % INTRO_COVERS.length; bubs[i].style.backgroundImage = `url(${INTRO_COVERS[img[i]]})`; }
        last[i] = p.u;
        const r = p.r * k; const s = r * 2;
        bubs[i].style.width = s + 'px'; bubs[i].style.height = s + 'px';
        bubs[i].style.transform = `translate(${p.x * k - r}px,${p.y * k - r}px)`;
      }
    };
    let drag = null;
    field.addEventListener('pointerdown', (e) => { drag = { y0: e.clientY, y: e.clientY, t: performance.now(), moved: false }; field.setPointerCapture && field.setPointerCapture(e.pointerId); });
    field.addEventListener('pointermove', (e) => {
      if (!drag) return;
      if (Math.abs(e.clientY - drag.y0) > 8) drag.moved = true;
      if (!drag.moved) return;
      const now = performance.now(); const dy = (e.clientY - drag.y) / k; const dts = Math.max(0.008, (now - drag.t) / 1000);
      o.vel = o.vel * 0.4 + 0.6 * (-dy / ORB.SLOT) / dts; drag.y = e.clientY; drag.t = now;
      if (reduceMotion()) { orbitStep(o, dts, true); draw(); }
    });
    const end = () => { if (drag && drag.moved) { const extra = o.vel - ORB.DRIFT; if (extra > 1.5) orbitSpin(o, extra); o.since = 0; } else if (drag) P.toast('上下拖动可以推着转'); drag = null; };
    field.addEventListener('pointerup', end); field.addEventListener('pointercancel', end);
    draw();
    if (reduceMotion()) return;
    let t0 = performance.now();
    const loop = (now) => {
      if (!field.isConnected) return;
      const dt = Math.min(0.05, (now - t0) / 1000); t0 = now;
      const sc = field.closest('.screen');
      if (sc && !sc.classList.contains('under')) { orbitStep(o, dt, !!(drag && drag.moved)); draw(); }
      requestAnimationFrame(loop);
    };
    requestAnimationFrame(loop);
  }
  ACTS.create = (el) => {
    const root = el.closest('.topic-template-pi');
    if (el.classList.contains('busy')) return;
    if (!ED.dirty) ED = freshED();
    el.classList.add('busy');
    const go = () => { el.classList.remove('busy'); P.nav.push('template-editor'); if (root) setTimeout(() => root.classList.remove('is-morph'), 500); };
    if (reduceMotion() || !root) { go(); return; }
    root.classList.add('is-morph');
    setTimeout(go, 420);
  };

  P.page({
    id: 'publish-template', title: '创建节点玩法', area: '发布', route: '/pages/publish/template-intro/index',
    states: ['normal', 'loading', 'error', 'empty', 'failed'],
    refs: { normal: 'B45-template-intro' },
    nav: { title: '', clear: true },
    render: ({ state }) => {
      const showField = state === 'normal' || state === 'failed';
      const stage = state === 'loading'
        ? `<div class="topic-template-pi-stage" aria-busy="true">${'<div class="sk" style="height:80px"></div>'.repeat(3)}</div>`
        : state === 'error'
          ? `<div class="topic-template-pi-stage"><div class="topic-template-pi-err">${I('warn', 18)}<div><b>精选示例暂未加载</b>精选示例加载失败，请重试</div><button class="btn secondary small" data-busy data-busy-then='{"state":"normal"}'>重试</button></div></div>`
          : '';
      const navErr = state === 'failed' ? `<div class="topic-template-pi-err">${I('warn', 18)}<div><b>创建页面没有打开</b>创建页面没有打开，请重试</div><button class="btn secondary small"${act('create')}>重试</button></div>` : '';
      return `<div class="topic-template-pi">
        ${showField ? '<div class="topic-template-pi-field" role="img" aria-label="精选玩法封面" data-ttact="pt-orbit"></div><div class="topic-template-pi-rim l"></div><div class="topic-template-pi-rim r"></div>' : ''}
        ${stage}
        <div class="topic-template-pi-copy"><b>把你玩过的一段路</b><span>做成别人也能走的玩法</span></div>
        <div class="topic-template-pi-cta">${navErr}<button class="btn primary"${act('create')}>开始创建</button></div>
        <div class="topic-template-pi-wash"></div>
      </div>`;
    },
    bind: (root, { state }) => { if (state === 'normal' || state === 'failed') startOrbit(root); },
  });
  ACTS.orbit = () => {};

  /* ============================================================ 2. template-editor (temp) */
  const MODS = {
    finish: { name: '玩法', desc: '选一个玩法，这是节点体验的核心', icon: 'check', tint: '#30A14E' },
    reward: { name: '完成奖励', desc: '优惠券 / 勋章', icon: 'gift', tint: '#D9861A' },
    story: { name: '剧情故事', desc: '到达后的剧情', icon: 'pencil', tint: '#7B5BD6' },
    voice: { name: '语音讲解', desc: '上传一段音频导览', icon: 'play', tint: '#2F7DE1' },
  };
  const MOD_ORDER = ['finish', 'reward', 'story', 'voice'];
  const g = (key, label, sub, icon, extra) => Object.assign({ key, label, sub, icon }, extra || {});
  const GAME_GROUPS = [
    { title: '问答', tint: 'qa', items: [
      g('qaPick', '选项问答', '2-4 个选项里选一个', 'check'), g('qaText', '文字问答', '出一道题，玩家打字作答', 'pencil'),
      g('pricePair', '图片选项', '几张图里挑出正确的那张', 'image'), g('blindTaste', '闭眼盲品', '闭眼尝一口，从几个选项里猜是什么', 'check'),
      g('predict', '到期揭晓', '今天选一个，到期商家给答案', 'flag'), g('qaShot', '拍照打卡', '给一句提示词，玩家拍一张交上来', 'camera'),
      g('photoCheck', '拍照审核', '拍一张，写清要拍到什么，提交后等待判定', 'camera'), g('objectCard', '拍物成卡', '拍下一件东西，生成一张能转着看的藏品卡', 'camera')] },
    { title: '推理', tint: 'logic', items: [
      g('sort', '排序', '把几条按正确顺序排好', 'sort'), g('match', '连线', '两列里一一配对', 'link'),
      g('classify', '分类', '每条归到对的那一类', 'filter'), g('barter', '以物换物', '用手上的东西一步步换到目标', 'route')] },
    { title: '互动', tint: 'play', items: [
      g('coin', '抛硬币', '正反面各配一句，抛完照做', 'coin'), g('dice', '掷骰子', '掷到几就做第几件事', 'dice'),
      g('random', '翻卡', '一副卡池抽一张，翻开就是这一关的任务', 'gift'), g('estimate', '猜数字', '猜一个数，按接近程度分档给分', 'doc'),
      g('hidden', '找东西', '在你上传的图上点中藏起来的目标', 'search'), g('profile', '角色建档', '设置问题，填写角色资料', 'person'),
      g('mixer', '调音台', '听出被静音的那一轨', 'mic'), g('note', '一句留言', '写一句话，留给下一个来这里的人', 'pencil'),
      g('dailySign', '今日城市签', '每天领一支签，领到就算完成', 'pencil'), g('album', '相册', '上传照片，翻阅一段回忆', 'image'),
      g('bingo', '九宫格', '走到一处点亮一格，连成线就换奖', 'filter', { reason: '在主题里配置' })] },
    { title: '挑战', tint: 'challenge', items: [
      g('steps', '计步挑战', '以微信运动同步的步数为准', 'walk'), g('react', '变色就点', '屏幕一变色就点，比谁快', 'star'),
      g('shake', '弹球', '倾斜手机，让球撞够手机边缘的次数', 'play'), g('quiet', '安静挑战', '一直安静到时间到，响一下从头再来', 'heart'),
      g('compass', '罗盘指向', '把手机转向目标方位，对准保持几秒', 'compass'), g('shout', '喊一嗓子', '让这儿的声音够大，连续喊满几秒', 'bell'),
      g('countdown', '倒计时', '一钟油，时间走它就退', 'clock'), g('stopwatch', '精准停表', '盲停在目标秒数上，差多少算多少', 'clock'),
      g('typeIn', '输入挑战', '照着一行字打，超时或打错不算', 'clock'), g('check', 'D20 三档难度', '选简单、中等或困难，按角色属性加值', 'star'),
      g('d20', 'D20 自定难度', '自己定难度 DC 和加值，成败各写一句', 'star')] },
  ];
  const GAMES = {}; GAME_GROUPS.forEach((gr) => gr.items.forEach((it) => { GAMES[it.key] = Object.assign({ tint: gr.tint, group: gr.title }, it); }));
  // owner 12-12: the picker follows the mini-program catalog (utils/publish/node-game-catalog.js BASE_GAMES): tabs 全部/问答/推理/互动/挑战,
  // that exact order, grey icons, no 九宫格 (it lives in the theme editor)
  const MP_ORDER = [['问答', ['qaPick', 'pricePair', 'blindTaste', 'predict', 'qaText', 'qaShot', 'photoCheck', 'objectCard']],
    ['互动', ['coin', 'dice', 'random']], ['挑战', ['check', 'd20']], ['推理', ['sort', 'match', 'classify', 'barter']],
    ['互动', ['estimate', 'hidden', 'profile', 'mixer', 'note', 'dailySign', 'album']],
    ['挑战', ['steps', 'react', 'shake', 'quiet', 'compass', 'shout', 'countdown', 'stopwatch', 'typeIn']]];
  const MP_ALL = []; MP_ORDER.forEach(([cat, keys]) => keys.forEach((k) => { if (GAMES[k]) { GAMES[k].cat = cat; MP_ALL.push(GAMES[k]); } }));
  const PICK_TABS = GAME_GROUPS.map((gr) => ({ title: gr.title, tint: gr.tint, items: gr.items }));
  const PARTICIPATION = [{ key: 'direct', label: '直接参与', sub: '直接开始' }, { key: 'gps', label: '定位到达', sub: '到达节点后开始' }, { key: 'scan', label: '扫码参与', sub: '扫现场码后开始' }];
  const PRESENT = [{ key: 'inline', label: '内嵌故事流' }, { key: 'fullscreen', label: '整屏' }];
  const DIFF = [{ key: 'easy', label: '简单' }, { key: 'medium', label: '中等' }, { key: 'hard', label: '困难' }];
  const ROLL = [{ key: 'normal', label: '普通 · 掷一颗' }, { key: 'advantage', label: '优势 · 两颗取高' }, { key: 'disadvantage', label: '劣势 · 两颗取低' }];
  const QA_TRIES = [{ key: 0, label: '不限次数' }, { key: 1, label: '1 次' }, { key: 2, label: '2 次' }, { key: 3, label: '3 次' }, { key: 5, label: '5 次' }, { key: 10, label: '10 次' }];
  const QA_REVEAL = [{ key: 'no', label: '不亮出答案' }, { key: 'yes', label: '亮出正确答案' }];
  const MEDAL_STYLE = [{ key: 'glow', label: '二维发光' }, { key: 'enamel', label: '3D 珐琅' }];
  const COUPONS = [{ key: 'c1', label: '满 50 减 10', sub: '街角咖啡 · 节点完成奖励' }, { key: 'c2', label: '饮品第二杯半价', sub: '老城茶馆 · 节点完成奖励' }, { key: 'c3', label: '全场 9 折券', sub: '城瘾小铺 · 节点完成奖励' }];
  const TOOLS = [
    { key: 'cost', label: '费用', icon: 'coin', sub: '成功时支付数值或物资，可设任选一组' }, { key: 'reward', label: '奖励', icon: 'gift', sub: '成功时获得物资，可设任选一组' },
    { key: 'clue', label: '线索', icon: 'flag', sub: '成功时获得线索，可设为全场公开' }, { key: 'uses', label: '成功使用次数', icon: 'check', sub: '限制成功次数及归属' },
    { key: 'vote', label: '投票与投入', icon: 'filter', sub: '配置表决方式、方案和投入' }, { key: 'voice', label: '语音讲解', icon: 'play', sub: '上传一段音频导览' },
    { key: 'music', label: '背景音乐', icon: 'music', sub: '玩法进行时循环播放' },
  ];
  const CATS = [['city', '城市探索', '#2F7DE1'], ['culture', '人文历史', '#B0702A'], ['food', '美食烹饪', '#E0573A'], ['coffee', '咖啡茶饮', '#8B5A3C'], ['photo', '摄影打卡', '#7B5BD6'], ['art', '艺术手作', '#D14A8B'],
    ['sport', '运动健身', '#2FA36B'], ['fun', '休闲娱乐', '#E0A21B'], ['family', '亲子家庭', '#E57A44'], ['pet', '萌宠', '#C9822E'], ['stage', '演出剧场', '#A23FC4'], ['travel', '旅行', '#1F9BB8'],
    ['tech', '科技数码', '#3F6FD8'], ['cloth', '穿搭', '#C2477A'], ['biz', '商业', '#5A6B85'], ['world', '城市漫游', '#258F8F'], ['repair', '手工修复', '#7A7F3A'], ['other', '其他', '#6B6B70']];
  const catOf = (k) => CATS.find((c) => c[0] === k) || CATS[CATS.length - 1];
  const catChip = (k, removable) => { const c = catOf(k); return `<button class="${C}cat" style="background:${c[2]}2E;color:${c[2] === '#6B6B70' ? '#C7C7C7' : c[2]}"${removable ? act('catrm', { k }) : act('cats')} aria-label="${removable ? '删除类别 ' : ''}${c[1]}"><img src="${tt.img('cat/' + c[0] + '.png')}" alt="">${c[1]}${removable ? `<span class="x">${I('xmark', 10)}</span>` : ''}</button>`; };

  const rule = (t) => ({ id: uid('s'), t: t || '' });
  const beat = (text, tag, imgs) => ({ id: uid('b'), text: text || '', tag: tag || '', imgs: imgs || [] });
  function freshED() {
    return {
      title: '', cover: '', desc: '', diff: '', people: 4, mins: 30, materials: '', cats: [],
      modules: ['finish', 'reward'], game: '', present: 'inline', join: 'gps', scanReply: false, scanText: '',
      q: '', a: '', opts: [{ id: uid('o'), t: '', ok: false }, { id: uid('o'), t: '', ok: false }], qImg: '', qAudio: false, shot: '',
      dc: 12, bonus: 0, roll: 'normal', tier: 'medium', okText: '', badText: '', heads: '', tails: '', faces: ['', '', '', '', '', ''], cards: ['', ''], guess: '',
      fbPass: false, fbFail: false, fbPassText: '', fbFailText: '',
      rules: [rule('')], beats: [beat()], rwCoupon: false, coupon: '', rwMedal: false, medalImg: '', medalName: '', medalStyle: 'glow',
      voice: '', adv: false, tries: 0, reveal: 'no', hint: false, hint1: '', hint2: '', hint3: '', tools: [], collabs: [],
      errors: {}, dirty: false, from: '', savedAt: '', just: '', sheetMod: 'finish',
    };
  }
  const GAME_FOR = { g1: 'qaShot', g2: 'qaText', g3: 'qaText', g4: 'sort', g5: 'qaShot', g6: 'blindTaste', g7: 'steps', g8: 'qaPick' };
  const CAT_FOR = { 城市探索: 'city', 解谜: 'fun', 互动: 'fun', 拍照: 'photo', 美食: 'food', 团队: 'sport', 剧情: 'stage' };
  function fromGame(gm) {
    const e = freshED();
    e.from = gm.id; e.title = gm.title; e.cover = gm.cover; e.desc = gm.sub.slice(0, 30);
    e.diff = { 简单: 'easy', 中等: 'medium', 困难: 'hard' }[gm.diff] || ''; e.people = parseInt(String(gm.people).split('-').pop(), 10) || 4; e.mins = gm.mins;
    e.cats = [CAT_FOR[gm.cat] || 'other', 'city'].filter((v, i, a) => a.indexOf(v) === i);
    e.game = GAME_FOR[gm.id] || 'qaText'; e.materials = '手机';
    e.q = '这座建筑的门牌上写着哪一年？'; e.a = '1926、一九二六'; e.shot = '在门牌前拍一张，门牌数字要清楚';
    e.opts = [{ id: uid('o'), t: '1926 年', ok: true }, { id: uid('o'), t: '1937 年', ok: false }, { id: uid('o'), t: '1949 年', ok: false }];
    e.rules = [rule('到达节点后，先找到建筑正门的门牌'), rule('按题目提示完成「' + gm.title + '」'), rule('提交答案，拿到下一站的线索')];
    e.fbPass = true; e.fbPassText = '答对了！门牌上的年份就是第一条线索。';
    e.rwMedal = true; e.medalName = '老城探秘者'; e.medalImg = tt.img('3d/star.png');
    return e;
  }
  let ED = freshED();
  ROOTS.ed = () => ED;
  function ensureSample() { if (!ED.title && !ED.dirty) { const keep = ED.from; ED = fromGame(D.findGame('g1')); ED.title = '门牌年份观察'; ED.from = keep || 'sample'; } }

  const gameOf = () => (ED.game ? GAMES[ED.game] : null);
  const hasMod = (k) => ED.modules.includes(k);
  const isQA = () => ['qaText', 'qaPick', 'pricePair', 'blindTaste'].includes(ED.game);
  function feedbackSteps() {
    const k = ED.game;
    const first = k === 'qaPick' ? '玩家从选项里选一个' : k === 'qaShot' || k === 'photoCheck' ? '玩家拍一张照片交上来' : k === 'qaText' ? '玩家打字作答' : k === 'd20' || k === 'check' ? '玩家掷 D20' : k === 'dice' ? '玩家掷骰子' : '玩家完成这一关';
    const once = ['coin', 'dice', 'random', 'note', 'dailySign', 'album', 'profile'].includes(k);
    return once ? [first, '做完就算完成', '玩家看到完成反馈，然后继续'] : [first, '达成就是成功，没达成就是失败', '玩家看到成功或失败的反馈，然后继续'];
  }
  const isOnce = () => ['coin', 'dice', 'random', 'note', 'dailySign', 'album', 'profile'].includes(ED.game);

  function validate(isDraft) {
    const e = {};
    if (!ED.title.trim()) e.title = '请填写玩法标题';
    if (!isDraft) {
      if (!ED.desc.trim()) e.desc = '请填写玩法看点';
      if (!ED.cats.length) e.cats = '请选择至少一个玩法类别';
      if (!ED.rules.some((r) => r.t.trim())) e.rules = '请至少写一步玩法规则';
      if (!hasMod('finish') || !ED.game) e.finish = '请添加「玩法」并选一个玩法，这是节点体验的核心';
      else if (ED.game === 'qaText' && (!ED.q.trim() || !ED.a.trim())) e.finish = '请填写问题和正确答案';
      else if (ED.game === 'qaPick') {
        if (!ED.q.trim()) e.finish = '请填写问题';
        else if (ED.opts.filter((o) => o.t.trim()).length < 2) e.finish = '至少需要 2 个选项';
        else if (!ED.opts.some((o) => o.ok)) e.finish = '请设置正确答案';
      }
      if (hasMod('reward')) {
        if (!ED.rwCoupon && !ED.rwMedal) e.reward = '请至少配置一种奖励';
        else if (ED.rwCoupon && !ED.coupon) e.reward = '请选择优惠券';
        else if (ED.rwMedal && (!ED.medalImg || !ED.medalName.trim())) e.reward = '勋章需同时上传图片和名称';
      }
      if (hasMod('voice') && !ED.voice) e.voice = '请上传音频文件';
      if (hasMod('story') && !ED.beats.some((b) => b.text.trim())) e.story = '请至少写一个时间节点';
    }
    ED.errors = e;
    return e;
  }
  const ERR_ORDER = ['title', 'finish', 'story', 'rules', 'desc', 'cats', 'reward', 'voice'];
  const ERR_NAME = { title: '玩法标题', finish: '玩法', story: '剧情故事', reward: '完成奖励', voice: '语音讲解', rules: '玩法规则', desc: '玩法看点', cats: '玩法类别' };

  function paintED() {
    const scr = screenOf('template-editor');
    if (!scr) return;
    const body = scr.querySelector(`.${C}ed`);
    if (!body) return;
    const st = scr.scrollTop;
    body.outerHTML = editorBody(scr.dataset.ptState || 'normal');
    scr.scrollTop = st;
    if (ED.just) { const j = ED.just; ED.just = ''; const el = scr.querySelector(`[data-ptid="${j}"]`); if (el && el.getBoundingClientRect) { const r = el.getBoundingClientRect(); const sr = scr.getBoundingClientRect(); if (r.bottom > sr.bottom - 80 || r.top < sr.top + 100) scrollToEl(el); } }
    repaintSheet();
  }
  const ins = (id) => (ED.just === id ? ' topic-template-insert' : '');

  function gameRow() {
    const gm = gameOf();
    if (!gm) return `<div class="${C}row" role="button"${act('gamesheet')}><div class="tx"><b>选择玩法</b>${ED.errors.finish ? `<span style="color:#FF6961">${esc(ED.errors.finish)}</span>` : ''}</div><span class="${C}pill">选择${I('chev', 13)}</span></div>`;
    return `<div class="${C}row${ins('game')}" data-ptid="game" role="button"${act('gamesheet')}><span class="${C}gi ${gm.tint}">${I(gm.icon, 22)}</span><div class="tx"><b>${esc(gm.label)}</b><span>${esc(gm.group)} · ${esc(gm.sub)}</span></div><span class="${C}pill">更换</span></div>`;
  }
  function stp(path, val, min, max, step, unit) {
    return `<div class="${C}stp" role="group" aria-label="${esc(unit || '')}"><button aria-label="减少"${val <= min ? ' disabled' : ''}${act('step', { k: path, d: -(step || 1), min, max })}>−</button><b>${esc(val)}${unit ? ' ' + unit : ''}</b><button aria-label="增加"${val >= max ? ' disabled' : ''}${act('step', { k: path, d: step || 1, min, max })}>+</button></div>`;
  }
  function gameSettings(noHead) {
    const k = ED.game; const err = ED.errors.finish;
    if (!k) return '';
    let h = '';
    if (k === 'qaText') {
      h = `<div class="${C}lbl">问题 <span class="${C}req" style="margin-right:auto">*</span></div>${field('ed.q', ED.q, '例如：这座桥建于哪一年？', { errk: 'finish', label: '问题' })}
        <div class="${C}lbl">正确答案 <span class="${C}req" style="margin-right:auto">*</span></div>${field('ed.a', ED.a, '可填多个，用、分隔', { errk: 'finish', label: '正确答案' })}`;
    } else if (k === 'qaPick' || k === 'blindTaste' || k === 'predict') {
      h = `<div class="${C}lbl">问题 <span class="${C}req" style="margin-right:auto">*</span></div>${field('ed.q', ED.q, '例如：石碑上的图案象征什么？', { errk: 'finish', label: '问题' })}
        <div class="${C}lbl">选项 · 点圆圈设为正确答案</div>
        ${ED.opts.map((o, i) => `<div class="${C}choice${ins(o.id)}" data-ptid="${o.id}"><button class="${C}radio${o.ok ? ' on' : ''}" role="radio" aria-checked="${o.ok}" aria-label="设为正确答案 ${'ABCD'[i]}"${act('optok', { i })}>${o.ok ? I('check', 16) : 'ABCD'[i]}</button>${field(`ed.opts.${i}.t`, o.t, '选项 ' + 'ABCD'[i], { errk: 'finish' })}${ED.opts.length > 2 ? `<button class="${C}ib del" aria-label="删除选项 ${'ABCD'[i]}"${act('optrm', { i })}>${I('xmark', 15)}</button>` : ''}</div>`).join('')}
        ${ED.opts.length < 4 ? `<button class="${C}add"${act('optadd')}>${I('plus', 15)}添加选项</button>` : ''}`;
    } else if (k === 'qaShot' || k === 'photoCheck' || k === 'objectCard') {
      h = `<div class="${C}lbl">拍照要求<i data-ptcount="ed.shot" data-max="50">${ED.shot.length}/50</i></div>${field('ed.shot', ED.shot, '告诉玩家要拍什么，例如：与这棵古树合影', { ta: true, max: 50, label: '拍照要求' })}`;
    } else if (k === 'd20') {
      h = `<div class="${C}lbl">标题</div>${field('ed.q', ED.q, '例如 能否找到暗门', { label: '标题' })}
        <div class="${C}line"><span>难度 DC · 1 至 40<span class="${C}req">*</span></span>${stp('ed.dc', ED.dc, 1, 40, 1)}</div>
        <div class="${C}line"><span>加值（−20–20）</span>${stp('ed.bonus', ED.bonus, -20, 20, 1)}</div>
        <div class="${C}row"${act('pick', { what: 'roll' })}><div class="tx"><b>掷骰方式</b></div><span class="val">${esc(ROLL.find((r) => r.key === ED.roll).label)}</span>${I('chev', 14)}</div>
        <div class="${C}lbl">成功结果 <span class="${C}req" style="margin-right:auto">*</span></div>${field('ed.okText', ED.okText, '成功后发生什么', { label: '成功结果' })}
        <div class="${C}lbl">失败结果 <span class="${C}req" style="margin-right:auto">*</span></div>${field('ed.badText', ED.badText, '失败后发生什么，玩家接下来做什么', { label: '失败结果' })}`;
    } else if (k === 'check') {
      h = `<div class="${C}lbl">难度</div><div class="${C}segb" role="radiogroup">${DIFF.map((d) => `<button class="${ED.tier === d.key ? 'sel' : ''}" role="radio" aria-checked="${ED.tier === d.key}"${act('set', { k: 'ed.tier', v: d.key })}>${d.label}</button>`).join('')}</div>
        <div class="${C}lbl">成功结果</div>${field('ed.okText', ED.okText, '成功后发生什么', { label: '成功结果' })}<div class="${C}lbl">失败结果</div>${field('ed.badText', ED.badText, '失败后发生什么，玩家接下来做什么', { label: '失败结果' })}`;
    } else if (k === 'coin') {
      h = `<div class="${C}lbl">一句话</div>${field('ed.q', ED.q, '例如 抛一次，认结果', { label: '一句话' })}<div class="${C}lbl">正面</div>${field('ed.heads', ED.heads, '那就做什么，如 向左走一条街', { label: '正面' })}<div class="${C}lbl">反面</div>${field('ed.tails', ED.tails, '那就做什么，如 向右走一条街', { label: '反面' })}`;
    } else if (k === 'dice') {
      h = `<div class="${C}lbl">标题</div>${field('ed.q', ED.q, '例如 掷到几就做第几件事', { label: '标题' })}<div class="${C}lbl">六个面各写一件事 <span class="${C}req" style="margin-right:auto">*</span></div>${ED.faces.map((f, i) => `<div class="${C}choice"><span class="${C}radio" aria-hidden="true">${i + 1}</span>${field(`ed.faces.${i}`, f, `掷到 ${i + 1} 要做什么`)}</div>`).join('')}`;
    } else if (k === 'random') {
      h = `<div class="${C}lbl">卡池 · 每张卡是一个任务</div>${ED.cards.map((c, i) => `<div class="${C}choice${ins('card' + i)}" data-ptid="card${i}"><span class="${C}radio" aria-hidden="true">${i + 1}</span>${field(`ed.cards.${i}`, c, '这张卡的任务')}${ED.cards.length > 2 ? `<button class="${C}ib del" aria-label="删除第 ${i + 1} 张卡"${act('cardrm', { i })}>${I('xmark', 15)}</button>` : ''}</div>`).join('')}${ED.cards.length < 8 ? `<button class="${C}add"${act('cardadd')}>${I('plus', 15)}添加一张卡</button>` : ''}`;
    } else if (k === 'estimate') {
      h = `<div class="${C}lbl">题目</div>${field('ed.q', ED.q, '例如 这条街一共有多少棵梧桐？', { label: '题目' })}<div class="${C}lbl">正确数值</div>${field('ed.guess', ED.guess, '例如 128', { num: true, label: '正确数值' })}`;
    } else if (k === 'bingo') {
      h = `<div class="${C}lbl" style="margin:0">九宫格在主题编辑页配置</div>`;
    } else {
      h = `<div class="${C}lbl">说明</div>${field('ed.q', ED.q, '告诉玩家这一关要做什么', { label: '说明' })}<p class="small faint" style="margin:8px 2px 0">其余设置按默认配置即可试玩，点「查看预览」看看玩家看到的样子。</p>`;
    }
    const media = ['qaText', 'qaPick'].includes(k) ? `<div class="${C}sub">题干附件</div><div class="${C}media"><button class="${C}mslot${ED.qImg ? ' on' : ''}" aria-label="${ED.qImg ? '删除题干配图' : '上传题干配图'}"${act('qimg')}>${ED.qImg ? `<img src="${ED.qImg}" alt="">` : `${I('image', 22)}配图`}</button><button class="${C}mslot${ED.qAudio ? ' on' : ''}"${act('qaudio')}>${I(ED.qAudio ? 'check' : 'play', 22)}${ED.qAudio ? '已配音频' : '配音'}</button></div>` : '';
    return `${noHead ? '' : `<div class="${C}sub">玩法设置</div>`}<div${err ? ` class="is-err"` : ''}>${h}${errMsg(err && ED.game ? err : '')}</div>${media}`;
  }
  function modBody(k) {
    if (k === 'finish') {
      const gm = gameOf();
      const join = PARTICIPATION.find((p) => p.key === ED.join);
      return `${gameRow()}
        ${gm && ED.game !== 'bingo' && ED.game !== 'album' ? `<div class="${C}row"${act('pick', { what: 'present' })}><div class="tx"><b>呈现方式</b></div><span class="val">${esc(PRESENT.find((p) => p.key === ED.present).label)}</span>${I('chev', 14)}</div>` : ''}
        <div class="${C}sub">参与方式</div>
        <div class="${C}row"${act('pick', { what: 'join' })}><div class="tx"><b>${esc(join.label)}</b><span>${esc(join.sub)}</span></div>${I('chev', 14)}</div>
        ${ED.join === 'scan' ? `<div class="${C}line"><span>扫完回复</span>${toggleBtn(ED.scanReply, 'tog', { k: 'ed.scanReply' }, '扫完回复')}</div>${ED.scanReply ? `<div class="topic-template-insert">${field('ed.scanText', ED.scanText, '例如 欢迎来到老城茶馆', { ta: true, max: 200, label: '扫完回复的内容' })}</div>` : ''}` : ''}
        ${gameSettings()}`;
    }
    if (k === 'story') {
      return `<div data-dnd="pt-beats">${ED.beats.map((b, bi) => `<div class="${C}beat${ins(b.id)}" data-ptid="${b.id}" data-dnd-slot="${bi}" data-dnd-grab><div class="${C}beathd"><span><span class="no">${bi + 1}</span>时间节点</span></div>
        ${field(`ed.beats.${bi}.text`, b.text, '这一刻发生了什么？写下玩家此时读到的片段…', { ta: true, errk: 'story', label: '时间节点内容' })}
        <div style="height:8px"></div>${field(`ed.beats.${bi}.tag`, b.tag, '时刻标签，如「此刻」', { label: '时刻标签' })}
        <div class="${C}lbl" style="margin-top:10px">配图（最多 6 张）<i>${b.imgs.length}/6</i></div>
        <div class="${C}grid" data-dnd="pt-img-${bi}">${b.imgs.map((src, ii) => `<div class="${C}cell" data-dnd-slot="${ii}" data-dnd-grab><img src="${src}" alt="剧情配图 ${ii + 1}，长按拖动"></div>`).join('')}${b.imgs.length < 6 ? `<button class="${C}cell add" aria-label="添加图片"${act('beatimg', { i: bi })}>${I('plus', 16)}加图</button>` : ''}</div></div>`).join('')}
        </div><button class="${C}add"${act('beatadd')}>${I('plus', 15)}添加时间节点 · 延长时间线</button>${errMsg(ED.errors.story)}`;
    }
    if (k === 'reward') {
      const cp = COUPONS.find((c) => c.key === ED.coupon);
      return `<div class="${C}line"><span>优惠券</span>${toggleBtn(ED.rwCoupon, 'tog', { k: 'ed.rwCoupon', clr: 'reward' }, '优惠券')}</div>
        ${ED.rwCoupon ? `<div class="${C}row topic-template-insert"${act('pick', { what: 'coupon' })}><div class="tx"><b>${cp ? esc(cp.label) : '选择优惠券'}</b><span>${cp ? esc(cp.sub) : '从我已发布的券里选，节点完成奖励'}</span></div>${I('chev', 14)}</div>` : ''}
        <div class="${C}line"><span>勋章</span>${toggleBtn(ED.rwMedal, 'tog', { k: 'ed.rwMedal', clr: 'reward' }, '勋章')}</div>
        ${ED.rwMedal ? `<div class="topic-template-insert"><div class="${C}choice" style="margin-top:6px"><button class="${C}mslot${ED.medalImg ? ' on' : ''}" style="flex:0 0 64px;height:64px" aria-label="${ED.medalImg ? '更换勋章图片' : '上传勋章图片'}"${act('medal')}>${ED.medalImg ? `<img src="${ED.medalImg}" alt="" style="object-fit:contain;padding:6px">` : I('plus', 20)}</button>${field('ed.medalName', ED.medalName, '勋章名称，如 老城探秘者', { errk: 'reward', label: '勋章名称' })}</div>
          <div class="${C}row"${act('pick', { what: 'medalStyle' })}><div class="tx"><b>勋章样式</b></div><span class="val">${esc(MEDAL_STYLE.find((m) => m.key === ED.medalStyle).label)}</span>${I('chev', 14)}</div></div>` : ''}
        ${errMsg(ED.errors.reward)}`;
    }
    if (k === 'voice') {
      return ED.voice
        ? `<div class="${C}row"${act('voiceplay')}><span class="${C}gi play">${I('play', 20)}</span><div class="tx"><b>${esc(ED.voice)}</b><span>02:36 · 点按试听</span></div><button class="${C}pill"${act('voice')}>更换</button></div>`
        : `<button class="${C}add"${act('voice')}>${I('mic', 15)}上传音频文件</button>${errMsg(ED.errors.voice)}`;
    }
    return '';
  }
  function modSummary(k) {
    if (k === 'finish') { const gm = gameOf(); return gm ? gm.label + ' · ' + PARTICIPATION.find((p) => p.key === ED.join).label : '未选玩法'; }
    if (k === 'reward') return [ED.rwCoupon ? '优惠券' : '', ED.rwMedal ? '勋章' : ''].filter(Boolean).join(' · ') || '未配置';
    if (k === 'story') return ED.beats.length + ' 个时间节点';
    if (k === 'voice') return ED.voice || '未上传';
    return '';
  }
  /* Editor layout follows the mini-program 1:1 (chengyinhub-xcx pages/publish/temp/index.wxml, owner 2026-11-19 定稿):
     玩法 → 参与方式 → 玩法设置 → 结果反馈 → (剧情故事) → 玩法规则 → 封面 + 名字 → 模板信息 → 高级设置
     (作答规则 / 提示 / 完成奖励 / 互动工具 / 所需材料) → 添加模块; bottom bar 保存草稿 · 查看预览 · 发布玩法.
     Section titles sit outside the cards; modules carry a grey 移除 pill like the MP's cg-sec__act.
     Owner 12-12: the earlier hero-first / draggable-module-card redesign is reverted. */
  const secH = (id, title, o) => {
    o = o || {};
    const right = o.rm ? `<button class="${C}pill"${act('modrm', { k: o.rm })} aria-label="${o.rm === 'finish' ? '移除玩法模块' : '移除' + MODS[o.rm].name}">移除</button>` : (o.right || '');
    return `<div class="${C}sec"${id ? ` id="${id}"` : ''}${o.ptid ? ` data-ptid="${o.ptid}"` : ''}><b>${title}${o.req ? '<span class="req">*</span>' : ''}</b>${right}</div>`;
  };
  function finishSections() {
    const gm = gameOf(); const e = ED.errors;
    const join = PARTICIPATION.find((p) => p.key === ED.join);
    const game = secH('pt-mod-finish', '玩法', { rm: 'finish', ptid: 'mod-finish' })
      + `<div class="${C}box${e.finish && !gm ? ' is-err' : ''}">${gameRow()}
        ${gm && ED.game !== 'bingo' && ED.game !== 'album' ? `<div class="${C}row"${act('pick', { what: 'present' })}><div class="tx"><b>呈现方式</b></div><span class="val">${esc(PRESENT.find((p) => p.key === ED.present).label)}</span>${I('chev', 14)}</div>` : ''}</div>`;
    const joinSec = secH('pt-sec-join', '参与方式')
      + `<div class="${C}box"><div class="${C}row"${act('pick', { what: 'join' })} aria-label="选择参与方式"><div class="tx"><b>${esc(join.label)}</b><span>${esc(join.sub)}</span></div>${I('chev', 14)}</div>
        ${ED.join === 'scan' ? `<div class="${C}line"><span>扫完回复</span>${toggleBtn(ED.scanReply, 'tog', { k: 'ed.scanReply' }, '扫完回复')}</div>${ED.scanReply ? `<div class="topic-template-insert" style="padding-bottom:4px">${field('ed.scanText', ED.scanText, '例如 欢迎来到老城茶馆', { ta: true, max: 200, label: '扫完回复的内容' })}</div>` : ''}` : ''}</div>`;
    const cfg = gm ? secH('pt-sec-cfg', '玩法设置') + `<div class="${C}box">${gameSettings(true)}</div>` : '';
    const fb = ED.game ? secH('pt-sec-fb', '结果反馈') + `<div class="${C}box">
      <div class="${C}fbsteps">${feedbackSteps().map((s, i) => `<div><i>${i + 1}</i>${esc(s)}</div>`).join('')}</div>
      <div class="${C}line"><span>${isOnce() ? '完成反馈' : '成功反馈'}</span>${toggleBtn(ED.fbPass, 'tog', { k: 'ed.fbPass' }, '成功反馈')}</div>
      ${ED.fbPass ? `<div class="topic-template-insert" style="padding-bottom:8px">${field('ed.fbPassText', ED.fbPassText, (isOnce() ? '完成反馈' : '成功反馈') + '的文字', { ta: true, max: 2000 })}</div>` : ''}
      ${isOnce() ? '' : `<div class="${C}line"><span>失败反馈</span>${toggleBtn(ED.fbFail, 'tog', { k: 'ed.fbFail' }, '失败反馈')}</div>${ED.fbFail ? `<div class="topic-template-insert" style="padding-bottom:4px">${field('ed.fbFailText', ED.fbFailText, '失败反馈的文字', { ta: true, max: 2000 })}</div>` : ''}`}
    </div>` : '';
    return game + joinSec + cfg + fb;
  }
  function editorMain(state) {
    const e = ED.errors;
    // modules in moduleList order: 玩法 (+ 参与方式 / 玩法设置 / 结果反馈) and 剧情故事; 完成奖励 + 语音讲解 live under 高级设置 like the MP
    const mods = ED.modules.map((k) => {
      if (k === 'finish') return finishSections();
      if (k === 'story') return secH('pt-mod-story', '剧情故事', { rm: 'story', ptid: 'mod-story' }) + `<div class="${C}box${e.story ? ' is-err' : ''}">${modBody('story')}</div><p class="pt-dnd-hint">长按时间节点可拖动排序，拖到底部删除</p>`;
      return '';
    }).join('');
    const finishErr = !hasMod('finish') && e.finish ? `<div style="margin:12px 16px 0">${errMsg(e.finish)}</div>` : '';
    const rules = `<div class="${C}sec" id="pt-sec-rules"><b>玩法规则<span class="req">*</span></b></div><div class="${C}box${e.rules ? ' is-err' : ''}">
      <div data-dnd="pt-rules">${ED.rules.map((r, i) => `<div class="${C}step${ins(r.id)}" data-ptid="${r.id}" data-dnd-slot="${i}" data-dnd-grab><span class="no">${i + 1}</span><div class="fld">${field(`ed.rules.${i}.t`, r.t, `第 ${i + 1} 步要玩家做什么`, { ta: true, max: 60, errk: 'rules', rows: 1, label: `第 ${i + 1} 步` })}</div></div>`).join('')}</div>
      ${ED.rules.length < 10 ? `<button class="${C}add"${act('ruleadd')}>${I('plus', 15)}添加一步</button>` : ''}${errMsg(e.rules)}</div>
      ${ED.rules.length > 1 ? '<p class="pt-dnd-hint">长按步骤可拖动排序，拖到底部删除</p>' : ''}`;
    const hero = `<div class="${C}hero ${C}hero-mp${e.title ? ' is-err' : ''}" id="pt-sec-title">
      <div class="${C}cover" role="button" aria-label="${ED.cover ? '更换玩法封面' : '上传玩法封面'}"${act('cover')}>${ED.cover ? `<img src="${ED.cover}" alt=""><span class="chg topic-template-pill">${I('camera', 13)} 更换封面</span>` : `<div><div class="plus">${I('plus', 24)}</div><div class="c1">上传玩法封面</div></div>`}</div>
      <div class="${C}namerow"><span class="${C}req">*</span><textarea class="tt5-auto" rows="1" data-ptf="ed.title" data-errk="title" maxlength="20" placeholder="给这个玩法起个名字" aria-label="玩法标题">${esc(ED.title)}</textarea></div>
      <div class="${C}namefoot">${errMsg(e.title)}</div></div>`;
    const info = `<div class="${C}sec" id="pt-sec-info"><b>模板信息</b></div><div class="${C}box">
      <div class="${C}lbl">玩法看点 <span class="${C}req" style="margin-right:auto">*</span><i data-ptcount="ed.desc" data-max="30">${ED.desc.length}/30</i></div>
      <div class="${e.desc ? 'is-err' : ''}">${field('ed.desc', ED.desc, '一句话介绍这个玩法的看点', { ta: true, max: 30, errk: 'desc', label: '玩法看点' })}${errMsg(e.desc)}</div>
      <div class="${C}lbl" id="pt-sec-cats">玩法类别 <span class="${C}req" style="margin-right:auto">*</span></div>
      <div class="${C}cats">${ED.cats.map((k) => catChip(k, true)).join('')}<button class="${C}cat add"${act('cats')}>${I('plus', 13)}添加类别</button></div>${errMsg(e.cats)}
      <div class="${C}line" style="margin-top:12px"><span>先保存为我的玩法<small>发布后进入你的模板库，发布主题时可以直接选用</small></span></div>
    </div>`;
    const tools = ED.tools.map((k) => TOOLS.find((t) => t.key === k)).filter(Boolean);
    const adv = `<div class="${C}sec ${C}fold" id="pt-sec-adv" role="button" aria-expanded="${ED.adv}"${act('adv')}><b>高级设置</b><span class="car${ED.adv ? ' open' : ''}">${I('chev', 15)}</span></div>
      ${ED.adv ? `<div class="topic-template-insert">
        ${isQA() ? `<div class="${C}box"><div class="${C}sub">作答规则</div>
          <div class="${C}row"${act('pick', { what: 'tries' })}><div class="tx"><b>次数上限</b></div><span class="val">${esc(QA_TRIES.find((q) => q.key === ED.tries).label)}</span>${I('chev', 14)}</div>
          <div class="${C}row"${act('pick', { what: 'reveal' })}><div class="tx"><b>次数用完后</b></div><span class="val">${esc(QA_REVEAL.find((q) => q.key === ED.reveal).label)}</span>${I('chev', 14)}</div></div>` : ''}
        ${hasMod('finish') && ED.game ? `<div class="${C}sec"><b>提示</b></div><div class="${C}box"><div class="${C}line"><span>提示<small>玩家卡住时可以看</small></span>${toggleBtn(ED.hint, 'tog', { k: 'ed.hint' }, '提示')}</div>
          ${ED.hint ? `<div class="gap8 topic-template-insert" style="padding-bottom:4px">${field('ed.hint1', ED.hint1, '一级提示，如：留意脚下的石板')}${field('ed.hint2', ED.hint2, '二级提示（可选）')}${field('ed.hint3', ED.hint3, '备用答案，卡住时直接给出')}</div>` : ''}</div>` : ''}
        ${hasMod('reward') ? secH('pt-mod-reward', '完成奖励', { rm: 'reward', ptid: 'mod-reward' }) + `<div class="${C}box${e.reward ? ' is-err' : ''}">${modBody('reward')}</div>` : ''}
        <div class="${C}sec" id="pt-sec-tools"><b>互动工具</b></div><div class="${C}box${e.voice ? ' is-err' : ''}">
          ${tools.map((t) => `<div class="${C}row${ins('tool-' + t.key)}" data-ptid="tool-${t.key}"${t.key === 'voice' ? ' id="pt-mod-voice"' : ''}${act('toolcfg', { k: t.key })}><span class="${C}gi plain">${I(t.icon, 20)}</span><div class="tx"><b>${t.label}</b><span>${esc(t.key === 'voice' ? (ED.voice || '未上传') : t.sub)}</span></div><span class="${C}pill">配置${I('chev', 13)}</span></div>`).join('')}
          <button class="${C}add"${act('toolsheet')}>${I('plus', 15)}添加互动工具</button>${errMsg(e.voice)}</div>
        <div class="${C}box" style="margin-top:12px"><div class="${C}lbl">所需材料</div>${field('ed.materials', ED.materials, '如：手机、笔', { label: '所需材料' })}</div>
      </div>` : ''}`;
    const avail = MOD_ORDER.filter((k) => !hasMod(k));
    const tail = !ED.modules.length
      ? `<div class="state-box" style="margin:16px 16px 0"><span class="ico">${I('tray', 26)}</span><b>还没有添加玩法模块</b><button class="btn primary"${act('addsheet')}>添加模块</button></div>`
      : avail.length ? `<button class="${C}addmod"${act('addsheet')}>${I('plus', 16)}添加模块</button>` : '';
    return `<div class="${C}main" id="pt-sec-mods">${finishErr}${mods}${rules}${hero}${info}${adv}${tail}</div>`;
  }
  function editorBody(state) {
    let top = '';
    if (state === 'draft') top = `<div class="${C}banner info">${I('doc', 18)}<div><b>草稿已保存${ED.savedAt ? ' · ' + esc(ED.savedAt) : ''}</b>可以随时回到模板库继续编辑。</div></div>`;
    if (state === 'rejected') top = `<div class="${C}banner err">${I('warn', 18)}<div style="flex:1"><b>未通过审核</b>封面图包含第三方商标，请替换后重新提交<button class="btn danger small" style="display:flex"${act('publish')}>修改后重新提交</button></div></div>`;
    if (state === 'submitting') top = `<div class="${C}banner info" role="status">${I('clock', 18)}<div><b>正在提交审核…</b>请稍候，内容已保留。</div></div>`;
    const failed = state === 'failed' ? `<div class="${C}banner err" style="margin-top:18px" role="alert">${I('wifioff', 18)}<div style="flex:1"><b>玩法没有发布成功</b>网络暂时不可用，内容已保留，请重试<button class="btn danger small" style="display:flex"${act('publish')}>重试</button></div></div>` : '';
    const busy = state === 'submitting';
    return `<div class="${C}ed${busy ? ' is-busy' : ''}">${top}${editorMain(state)}${failed}
      <div class="topic-template-bar ${C}bar"><button class="btn secondary${ED.saving ? ' busy' : ''}"${busy ? ' disabled' : ''}${act('draft')}>保存草稿</button><button class="btn secondary"${busy ? ' disabled' : ''}${act('preview')}>查看预览</button><button class="btn primary${busy ? ' busy' : ''}"${act('publish')}>${state === 'rejected' ? '重新提交' : '发布玩法'}</button></div></div>`;
  }
  function reviewBody() {
    const cover = ED.cover || tt.cover('game-detail-observation');
    return `<div class="${C}ed"><div class="${C}res"><div class="big">${I('clock', 40)}</div><h2>已提交审核</h2><p>审核通过后进入你的模板库，可以用于新的城市路线。</p></div>
      <div class="${C}sum" role="button"${act('preview')}><img src="${cover}" alt=""><div style="flex:1;min-width:0"><b>${esc(ED.title || '未命名玩法')}</b><span>${[gameOf() ? gameOf().label : '', ED.cats.map((k) => catOf(k)[1]).join('、')].filter(Boolean).join(' · ')}</span><div style="margin-top:6px"><span class="topic-template-pill">${I('clock', 12)} 审核中</span></div></div>${I('chev', 14)}</div>
      <div class="${C}acts"><button class="btn primary" data-push="my-projects" data-params='{"tab":"template"}'>查看我的项目</button><button class="btn secondary"${act('editagain')}>继续编辑</button><button class="btn secondary" data-tab="publish">返回模板库</button></div></div>`;
  }

  /* ---- editor actions ---- */
  const rerender = () => { ED.dirty = true; paintED(); };
  // long-press drag to reorder; drag to the bottom to delete (owner review 5: no ↑/↓ or ✕)
  if (P.tt && P.tt.dnd && !P.tt.__ptDnd) { P.tt.__ptDnd = true; P.tt.dnd.on('pt-', ({ group, from, to, del }) => {
    const mv = (arr) => { const snap = arr.slice(); if (del) { if (group !== 'pt-mods' && arr.length <= 1) { P.toast('至少保留一项'); return; } arr.splice(from, 1); } else { const [x] = arr.splice(from, 1); arr.splice(to, 0, x); } rerender(); return () => { arr.splice(0, arr.length, ...snap); rerender(); }; };
    if (group === 'pt-mods') return mv(ED.modules);
    if (group === 'pt-rules') return mv(ED.rules);
    if (group === 'pt-beats') return mv(ED.beats);
    const m = group.match(/^pt-img-(\d+)$/); if (m && ED.beats[+m[1]]) { const imgs = ED.beats[+m[1]].imgs; const snap = imgs.slice(); if (del) imgs.splice(from, 1); else { const [x] = imgs.splice(from, 1); imgs.splice(to, 0, x); } rerender(); return () => { imgs.splice(0, imgs.length, ...snap); rerender(); }; }
  }); }
  ACTS.set = (el) => { setPath(el.dataset.k, el.dataset.v); if (el.dataset.clr) delete ED.errors[el.dataset.clr]; rerender(); };
  ACTS.tog = (el) => { setPath(el.dataset.k, !getPath(el.dataset.k)); if (el.dataset.clr) delete ED.errors[el.dataset.clr]; rerender(); };
  ACTS.step = (el) => { const v = Math.max(+el.dataset.min, Math.min(+el.dataset.max, (+getPath(el.dataset.k) || 0) + +el.dataset.d)); setPath(el.dataset.k, v); rerender(); };
  ACTS.adv = () => { ED.adv = !ED.adv; paintED(); };
  ACTS.cover = (el, e) => {
    if (e.target.closest('[data-ttact="pt-coverrm"]')) return;
    P.openActionSheet({ title: '玩法封面', items: [{ t: '拍照', ttact: 'pt-coverset', v: 'game-photo-moment' }, { t: '从相册选择', ttact: 'pt-coverset', v: 'game-detail-observation' }, { t: '使用示例封面', ttact: 'pt-coverset', v: 'game-street-puzzle' }] });
  };
  ACTS.coverset = (el) => { P.closeOverlays(); ED.cover = tt.cover(el.dataset.v); P.toast('封面已上传'); rerender(); };
  ACTS.coverrm = (el, e) => { e.stopPropagation(); ED.cover = ''; P.toast('已删除封面'); rerender(); };
  ACTS.qimg = () => { ED.qImg = ED.qImg ? '' : tt.cover('game-detail-observation'); P.toast(ED.qImg ? '题干配图已上传' : '已删除题干配图'); rerender(); };
  ACTS.qaudio = () => { ED.qAudio = !ED.qAudio; P.toast(ED.qAudio ? '题干音频已上传' : '已删除题干音频'); rerender(); };
  ACTS.optok = (el) => { ED.opts.forEach((o, i) => { o.ok = i === +el.dataset.i; }); delete ED.errors.finish; rerender(); };
  ACTS.optadd = () => { if (ED.opts.length >= 4) { P.toast('最多 4 个选项'); return; } const o = { id: uid('o'), t: '', ok: false }; ED.opts.push(o); ED.just = o.id; rerender(); };
  ACTS.optrm = (el) => { if (ED.opts.length <= 2) { P.toast('至少需要 2 个选项'); return; } animateOut(el.closest(`.${C}choice`), () => { ED.opts.splice(+el.dataset.i, 1); rerender(); }); };
  ACTS.cardadd = () => { ED.cards.push(''); ED.just = 'card' + (ED.cards.length - 1); rerender(); };
  ACTS.cardrm = (el) => { animateOut(el.closest(`.${C}choice`), () => { ED.cards.splice(+el.dataset.i, 1); rerender(); }); };
  ACTS.beatadd = () => { const b = beat(); ED.beats.push(b); ED.just = b.id; rerender(); };
  ACTS.beatrm = (el) => {
    const i = +el.dataset.i; const b = ED.beats[i];
    PENDING = () => animateOut(document.querySelector(`[data-ptid="${b.id}"]`), () => { ED.beats.splice(i, 1); rerender(); });
    if (b.text.trim() || b.imgs.length) P.openDialog({ title: '删除这个时间节点？', msg: '这一段的文字和配图会一起删除。', ok: '删除', danger: true, then: { ttact: 'pt-confirm' } }); else ACTS.confirm();
  };
  ACTS.beatimg = (el) => { const b = ED.beats[+el.dataset.i]; const pool = ['topic-old-movie', 'topic-shanghai-slice', 'topic-fe-night', 'topic-midlife-day', 'topic-fe-coffee', 'topic-fe-tea']; if (b.imgs.length >= 6) { P.toast('每个节点最多6张'); return; } b.imgs.push(tt.cover(pool[b.imgs.length % pool.length])); P.toast('已添加图片'); rerender(); };
  ACTS.beatimgrm = (el) => { ED.beats[+el.dataset.i].imgs.splice(+el.dataset.ii, 1); rerender(); };
  ACTS.medal = () => { ED.medalImg = ED.medalImg ? '' : tt.img('3d/star.png'); P.toast(ED.medalImg ? '勋章图片已上传' : '已清除勋章图片'); rerender(); };
  ACTS.voice = (el, e) => { e.stopPropagation(); ED.voice = '老城讲解.mp3'; delete ED.errors.voice; P.toast('已上传音频'); rerender(); };
  ACTS.voiceplay = () => P.toast('正在试听 · 老城讲解.mp3');
  let PENDING = null;
  ACTS.confirm = () => { P.closeOverlays(); const f = PENDING; PENDING = null; if (f) f(); };
  function animateOut(el, done) {
    if (!el || reduceMotion()) { done(); return; }
    el.classList.add('topic-template-out');
    setTimeout(done, 230);
  }
  ACTS.ruleadd = () => { if (ED.rules.length >= 10) { P.toast('最多 10 步'); return; } const r = rule(''); ED.rules.push(r); ED.just = r.id; rerender(); setTimeout(() => { const t = document.querySelector(`[data-ptid="${r.id}"] textarea`); if (t) t.focus({ preventScroll: true }); }, 60); };
  ACTS.rulemv = (el) => { const i = +el.dataset.i; const j = i + +el.dataset.d; if (j < 0 || j >= ED.rules.length) return; const r = ED.rules[i]; ED.rules[i] = ED.rules[j]; ED.rules[j] = r; ED.just = r.id; rerender(); };
  ACTS.rulerm = (el) => {
    const i = +el.dataset.i; const r = ED.rules[i];
    PENDING = () => animateOut(document.querySelector(`[data-ptid="${r.id}"]`), () => { ED.rules.splice(i, 1); P.toast('已删除第 ' + (i + 1) + ' 步'); rerender(); });
    if (r.t.trim()) P.openDialog({ title: `删除第 ${i + 1} 步？`, msg: r.t.slice(0, 40), ok: '删除', danger: true, then: { ttact: 'pt-confirm' } });
    else ACTS.confirm();
  };
  ACTS.modmv = (el) => { const k = el.dataset.k; const i = ED.modules.indexOf(k); const j = i + +el.dataset.d; if (j < 0 || j >= ED.modules.length) return; ED.modules.splice(i, 1); ED.modules.splice(j, 0, k); ED.just = 'mod-' + k; rerender(); };
  ACTS.modrm = (el) => {
    const k = el.dataset.k; const m = MODS[k];
    PENDING = () => {
      P.closeOverlays();
      animateOut(document.querySelector(`[data-ptid="mod-${k}"]`), () => {
        ED.modules = ED.modules.filter((x) => x !== k); delete ED.errors[k];
        if (k === 'finish') { ED.game = ''; } if (k === 'reward') { ED.rwCoupon = false; ED.rwMedal = false; ED.coupon = ''; }
        if (k === 'voice') ED.voice = ''; if (k === 'story') ED.beats = [beat()];
        ED.tools = ED.tools.filter((t) => !(k === 'voice' && t === 'voice'));
        P.toast('移除成功'); rerender();
      });
    };
    P.openDialog({ title: k === 'finish' ? '移除玩法？' : `移除${m.name}？`, msg: k === 'finish' ? '已选的玩法和它的设置会一起清空。' : `「${m.name}」里已填的内容会一起清空。`, ok: '移除', danger: true, then: { ttact: 'pt-confirm' } });
  };
  ACTS.modsheet = (el) => { ED.sheetMod = el.dataset.k; P.openSheet('mod', true); };
  ACTS.moddone = () => { P.closeOverlays(); paintED(); };
  ACTS.addsheet = () => P.openSheet('addmod');
  ACTS.addmod = (el) => {
    const k = el.dataset.k; if (hasMod(k)) return;
    ED.modules.push(k); ED.just = 'mod-' + k;
    if (k === 'reward' || k === 'voice') ED.adv = true; // MP: these two render inside 高级设置
    if (k === 'voice' && !ED.tools.includes('voice')) ED.tools.push('voice');
    P.closeOverlays(); P.toast('已添加「' + MODS[k].name + '」'); rerender();
  };
  /* choice pickers */
  const PICKS = {
    present: () => ({ title: '呈现方式', options: PRESENT, value: ED.present, pick: (k) => { ED.present = k; rerender(); } }),
    join: () => ({ title: '参与方式', options: PARTICIPATION, value: ED.join, pick: (k) => { ED.join = k; rerender(); } }),
    roll: () => ({ title: '掷骰方式', options: ROLL, value: ED.roll, pick: (k) => { ED.roll = k; rerender(); } }),
    tries: () => ({ title: '次数上限', options: QA_TRIES, value: ED.tries, pick: (k) => { ED.tries = k; rerender(); } }),
    reveal: () => ({ title: '次数用完后', options: QA_REVEAL, value: ED.reveal, pick: (k) => { ED.reveal = k; rerender(); } }),
    coupon: () => ({ title: '选择优惠券', options: COUPONS, value: ED.coupon, pick: (k) => { ED.coupon = k; delete ED.errors.reward; P.toast('已选择优惠券'); rerender(); } }),
    medalStyle: () => ({ title: '勋章样式', options: MEDAL_STYLE, value: ED.medalStyle, pick: (k) => { ED.medalStyle = k; rerender(); } }),
  };
  ACTS.pick = (el) => { const inSheet = !!el.closest('#sheet'); const cfg = PICKS[el.dataset.what](); cfg.back = inSheet ? 'mod' : ''; if (inSheet) { P.closeOverlays(); setTimeout(() => openChoice(cfg), 320); } else openChoice(cfg); };
  /* game sheet */
  const GS = { tab: 0, pick: '' };
  ACTS.gamesheet = (el) => {
    const inSheet = !!el.closest('#sheet');
    GS.pick = ED.game;
    const found = PICK_TABS.findIndex((t) => t.items.some((it) => it.key === ED.game));
    GS.tab = ED.game && found >= 0 ? found : 2;
    GS.back = inSheet;
    if (inSheet) { P.closeOverlays(); setTimeout(() => P.openSheet('game'), 320); } else P.openSheet('game');
  };
  SHEETS.game = () => {
    const gr = PICK_TABS[GS.tab] || PICK_TABS[0]; const sel = GS.pick ? GAMES[GS.pick] : null;
    return `<div data-pt-sheet="game"><div class="${C}eh"><button data-close-own${act('gameexit')}>退出</button><b>选择玩法</b><button class="done"${act('gamedone')}>完成</button></div>
      <div class="${C}gtabs" role="tablist">${PICK_TABS.map((x, i) => `<button role="tab" aria-selected="${i === GS.tab}" class="${i === GS.tab ? 'sel' : ''}"${act('gtab', { i })}>${x.title}</button>`).join('')}</div>
      <div class="${C}glist">${gr.items.map((it) => `<div class="${C}grow${it.reason ? ' off' : ''}" role="radio" aria-checked="${GS.pick === it.key}"${it.reason ? '' : ''}${act('gpick', { k: it.key })}><span class="${C}gi ${gr.tint || 'plain'}">${I(it.icon, 22)}</span><div class="tx"><b>${it.label}</b><span>${esc(it.reason || it.sub)}</span></div><span class="${C}ck${GS.pick === it.key ? ' on' : ''}">${GS.pick === it.key ? I('check', 13) : ''}</span></div>`).join('')}</div>
      <div class="${C}sfoot"><div class="grow">${sel ? `<b>${sel.label}</b>${esc(sel.reason || sel.sub)}` : '选一个玩法'}</div><button class="${C}pill"${sel ? act('gprev') : act('gprevnone')}>预览</button></div></div>`;
  };
  ACTS.gtab = (el) => { GS.tab = +el.dataset.i; repaintSheet(); };
  ACTS.gpick = (el) => { const it = GAMES[el.dataset.k]; if (it.reason) { P.toast(it.reason); return; } GS.pick = el.dataset.k; repaintSheet(); };
  ACTS.gameexit = () => { P.closeOverlays(); if (GS.back) setTimeout(() => P.openSheet('mod', true), 320); };
  ACTS.gamedone = () => {
    P.closeOverlays();
    if (GS.pick && GS.pick !== ED.game) { ED.game = GS.pick; ED.just = 'game'; delete ED.errors.finish; P.toast('已选择「' + GAMES[GS.pick].label + '」'); }
    if (!hasMod('finish')) ED.modules.unshift('finish');
    rerender();
    if (GS.back) setTimeout(() => P.openSheet('mod', true), 320);
  };
  ACTS.gprev = () => { P.closeOverlays(); setTimeout(() => openPreview(GS.pick, 'challenge'), 320); };
  ACTS.gprevnone = () => P.toast('选一个玩法');
  /* tools */
  SHEETS.tools = () => `<div data-pt-sheet="tools"><div class="${C}eh"><button class="tt-gx" data-close-own${act('close')} aria-label="关闭">${P.icon('xmark', 17)}</button><b>互动工具</b><button class="tt-gc"${act('close')} aria-label="完成">${P.icon('check', 18)}</button></div>
    <div class="${C}tags">${TOOLS.map((t) => { const on = ED.tools.includes(t.key); return `<button class="${C}tag${on ? ' on' : ''}" role="checkbox" aria-checked="${on}"${act('tooltag', { k: t.key })}>${I(t.icon, 16)}${t.label}${on ? I('check', 14) : ''}</button>`; }).join('')}</div>
    <div class="${C}sfoot"><div class="grow">${ED.game ? '已添加的打勾，再点一次移除' : '请先选择主玩法'}</div></div></div>`;
  ACTS.toolsheet = () => P.openSheet('tools');
  ACTS.close = () => P.closeOverlays();
  ACTS.tooltag = (el) => {
    const k = el.dataset.k;
    if (!ED.game && k !== 'voice' && k !== 'music') { P.toast('请先选择主玩法'); return; }
    const i = ED.tools.indexOf(k);
    if (i >= 0) { ED.tools.splice(i, 1); if (k === 'voice') { ED.modules = ED.modules.filter((x) => x !== 'voice'); ED.voice = ''; } }
    else { ED.tools.push(k); ED.just = 'tool-' + k; if (k === 'voice' && !hasMod('voice')) ED.modules.push('voice'); }
    rerender();
  };
  ACTS.toolcfg = (el) => {
    const t = TOOLS.find((x) => x.key === el.dataset.k);
    if (t.key === 'voice') { ED.sheetMod = 'voice'; P.openSheet('mod', true); return; }
    const selected = ED.tools.includes(t.key);
    P.openDialog({ title: t.label, msg: t.sub + (selected ? ' 当前配置：已添加' : ''), cancel: false, ok: '确定', then: { ttact: 'pt-toolcfg2', k: t.key } });
  };
  ACTS.toolcfg2 = (el) => {
    const t = TOOLS.find((x) => x.key === el.dataset.k);
    if (!t) return;
    P.closeOverlays();
    setTimeout(() => P.openActionSheet({ title: t.label + ' · ' + t.sub, items: [{ t: '编辑' + t.label, toast: '已打开' + t.label + '设置' }, { t: '移除这个工具', destructive: true, ttact: 'pt-toolrm', k: t.key }] }), 320);
  };
  ACTS.toolrm = (el) => { P.closeOverlays(); ED.tools = ED.tools.filter((x) => x !== el.dataset.k); P.toast('已移除'); rerender(); };
  /* categories */
  const CS = { sel: [] };
  ACTS.cats = () => { CS.sel = ED.cats.slice(); P.openSheet('cats'); };
  SHEETS.cats = () => `<div data-pt-sheet="cats"><div class="${C}eh"><button class="tt-gx" data-close-own${act('close')} aria-label="关闭">${P.icon('xmark', 17)}</button><b>选择玩法类别</b><button class="tt-gc"${act('catsdone')} aria-label="完成">${P.icon('check', 18)}</button></div>
    <p class="${C}cp-note">可多选 · 已选 ${CS.sel.length} 个</p>
    <div class="${C}catgrid">${CATS.map((c) => { const on = CS.sel.includes(c[0]); return `<button class="${C}catt${on ? ' on' : ''}" style="background:${c[2]}24;color:${c[2] === '#6B6B70' ? '#C7C7C7' : c[2]}" role="checkbox" aria-checked="${on}"${act('cattog', { k: c[0] })}><img src="${tt.img('cat/' + c[0] + '.png')}" alt="">${c[1]}${on ? `<span class="ckm">${I('check', 10)}</span>` : ''}</button>`; }).join('')}</div></div>`;
  ACTS.cattog = (el) => { const k = el.dataset.k; const i = CS.sel.indexOf(k); if (i >= 0) CS.sel.splice(i, 1); else CS.sel.push(k); repaintSheet(); };
  ACTS.catsdone = () => { ED.cats = CS.sel.slice(); if (ED.cats.length) delete ED.errors.cats; P.closeOverlays(); rerender(); };
  ACTS.catrm = (el) => { ED.cats = ED.cats.filter((k) => k !== el.dataset.k); P.toast('移除成功'); rerender(); };
  ACTS.collab = () => { CP.target = 'ed'; CP.q = ''; P.openSheet('collab'); };
  /* module sheet + add sheet */
  SHEETS.mod = () => {
    const k = ED.sheetMod; const m = MODS[k];
    if (!hasMod(k)) return `<div data-pt-sheet="mod"><div class="${C}eh"><button class="tt-gx" data-close-own${act('moddone')} aria-label="关闭">${P.icon('xmark', 17)}</button><b>${m.name}</b><span style="width:44px"></span></div>${P.ui.empty({ icon: 'tray', title: '这个模块已移除' })}</div>`;
    return `<div data-pt-sheet="mod"><div class="${C}eh"><button class="tt-gx" data-close-own${act('moddone')} aria-label="关闭">${P.icon('xmark', 17)}</button><b>${m.name}</b><button class="tt-gc"${act('moddone')} aria-label="完成">${P.icon('check', 18)}</button></div><div style="padding:0 16px 20px"><p class="small faint" style="margin:0 2px 10px">${esc(m.desc)}</p><div class="${C}box" style="margin:0">${modBody(k)}</div></div></div>`;
  };
  SHEETS.addmod = () => {
    const avail = MOD_ORDER.filter((k) => !hasMod(k));
    return `<div data-pt-sheet="addmod"><div class="${C}eh"><button class="tt-gx" data-close-own${act('close')} aria-label="关闭">${P.icon('xmark', 17)}</button><b>添加模块</b><button class="tt-gc"${act('close')} aria-label="完成">${P.icon('check', 18)}</button></div>
      ${avail.length ? avail.map((k) => `<div class="${C}opt" role="button"${act('addmod', { k })}><span class="${C}gi" style="background:${MODS[k].tint};color:#fff">${I(MODS[k].icon, 20)}</span><div class="tx"><b>${MODS[k].name}</b><span>${MODS[k].desc}</span></div><span class="${C}ib">${I('plus', 15)}</span></div>`).join('') : `<p class="${C}cp-note" style="margin:10px 16px">全部模块已添加</p>`}</div>`;
  };
  /* back with unsaved guard */
  ACTS.back = () => {
    if (!ED.dirty) { P.nav.pop(); return; }
    P.openDialog({ title: '放弃未保存的玩法？', msg: '本次修改尚未保存为草稿。', ok: '放弃', cancel: '继续编辑', danger: true, then: { ttact: 'pt-discard' } });
  };
  ACTS.discard = () => { P.closeOverlays(); ED = freshED(); P.nav.pop(); };
  /* save / publish */
  const hhmm = () => { const d = new Date(); return `今天 ${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`; };
  ACTS.draft = (el) => {
    P.closeOverlays();
    const e = validate(true);
    if (e.title) { paintED(); P.openDialog({ title: '先给玩法起个名字', msg: '保存草稿至少需要玩法标题。', cancel: false, ok: '去填写', then: { ttact: 'pt-goerr' } }); return; }
    const btn = el && el.classList.contains('btn') ? el : document.querySelector(`.${C}bar .btn.secondary`);
    if (btn) btn.classList.add('busy');
    setTimeout(() => {
      if (btn) btn.classList.remove('busy');
      if (!topIs('template-editor')) return;
      ED.savedAt = hhmm(); ED.dirty = false;
      P.toast('模板草稿已保存');
      P.nav.setState('draft');
    }, 900);
  };
  ACTS.goerr = () => {
    P.closeOverlays();
    const first = ERR_ORDER.find((k) => ED.errors[k]);
    if (first === 'reward' || first === 'voice') ED.adv = true; // these live in 高级设置 (MP: scrollToError opens the group first)
    paintED();
    const map = { title: 'pt-sec-title', finish: 'pt-mod-finish', story: 'pt-mod-story', reward: 'pt-mod-reward', voice: 'pt-mod-voice', rules: 'pt-sec-rules', desc: 'pt-sec-info', cats: 'pt-sec-cats' };
    const scr = screenOf('template-editor');
    const target = scr && (scr.querySelector('#' + map[first]) || scr.querySelector('#pt-sec-mods'));
    if (target) scrollToEl(target);
    if (first === 'title') setTimeout(() => { const i = scr && scr.querySelector('[data-ptf="ed.title"]'); if (i) i.focus({ preventScroll: true }); }, 350);
  };
  ACTS.publish = () => {
    P.closeOverlays();
    const e = validate(false);
    const keys = ERR_ORDER.filter((k) => e[k]);
    if (keys.length) {
      paintED();
      P.openDialog({ title: `还有 ${keys.length} 项没填好`, msg: keys.map((k) => ERR_NAME[k]).join('、') + '。' + e[keys[0]], cancel: false, ok: '去填写', then: { ttact: 'pt-goerr' } });
      return;
    }
    ED.flow = true;
    P.nav.setState('submitting');
    setTimeout(() => { const s = topIs('template-editor'); if (s && s.dataset.ptState === 'submitting' && ED.flow) { ED.flow = false; ED.dirty = false; P.nav.setState('review'); } }, 1300);
  };
  ACTS.editagain = () => P.nav.setState('normal');
  /* preview */
  const PV = { i: 0, ans: '', pick: -1, wrong: false, hint: false, done: false, roll: null, game: '', steps: [] };
  ROOTS.pv = () => PV;
  const PV_LABEL = { arrival: '到达节点', story: '剧情', challenge: '点位任务', complete: '任务完成', reward: '获得奖励' };
  function openPreview(gameOverride, start) {
    PV.game = gameOverride || ED.game;
    PV.steps = ['arrival'].concat(hasMod('story') && ED.beats.some((b) => b.text.trim() || b.imgs.length) ? ['story'] : [], hasMod('finish') || gameOverride ? ['challenge'] : [], ['complete'], hasMod('reward') ? ['reward'] : []);
    PV.i = Math.max(0, PV.steps.indexOf(start || 'arrival'));
    resetPvStep();
    P.openSheet('preview', true);
  }
  function resetPvStep() { PV.ans = ''; PV.pick = -1; PV.wrong = false; PV.hint = false; PV.done = false; PV.roll = null; }
  ACTS.preview = () => openPreview('', 'arrival');
  function pvChallenge() {
    const k = PV.game; const gm = GAMES[k];
    if (PV.done) {
      const txt = ED.fbPass && ED.fbPassText ? ED.fbPassText : (PV.roll && PV.roll.text) || '做得好，这一关完成了。';
      return `<div class="${C}pvcard topic-template-insert"><div class="${C}pvch"><span class="${C}gi qa">${I('check', 22)}</span>${isOnce() || ['coin', 'dice', 'random'].includes(k) ? '完成' : '成功'}</div>${PV.roll ? `<div class="${C}pvroll">${esc(PV.roll.big)}</div>` : ''}<div class="${C}pvq" style="font-size:17px">${esc(txt)}</div></div><div style="height:16px"></div><button class="btn primary"${act('pvnext')}>继续故事</button>`;
    }
    if (!gm) return `<div class="${C}pvcard"><div class="${C}pvq">本节点无需验证，点击下方按钮即可完成</div></div><div style="height:16px"></div><button class="btn primary"${act('pvsubmit')}>完成任务</button>`;
    const head = `<div class="${C}pvch"><span class="${C}gi ${gm.tint}">${I(gm.icon, 22)}</span>${gm.label}</div>`;
    const sim = ['qaShot', 'photoCheck', 'objectCard', 'steps', 'react', 'shake', 'quiet', 'compass', 'shout'].includes(k) ? `<span class="${C}pvsim">试玩 · 不计成绩</span>` : '';
    let body = ''; let label = '完成任务';
    if (k === 'qaText') { body = `<input class="${C}in${PV.wrong ? ' is-err' : ''}" data-ptf="pv.ans" value="${esc(PV.ans)}" placeholder="输入你的答案" aria-label="输入你的答案">`; label = '提交答案'; }
    else if (['qaPick', 'blindTaste', 'predict'].includes(k)) { const opts = ED.opts.length ? ED.opts : []; body = opts.map((o, i) => `<button class="${C}pvc${PV.pick === i ? ' on' : ''}" role="radio" aria-checked="${PV.pick === i}"${act('pvpick', { i })}><i>${'ABCD'[i]}</i>${esc(o.t || '选项 ')}</button>`).join(''); label = '提交答案'; }
    else if (['qaShot', 'photoCheck', 'objectCard'].includes(k)) { body = `<button class="${C}pvtile"${act('pvsubmit')}>${I('camera', 30)}拍照上传</button>`; label = '提交照片'; }
    else if (k === 'coin') { body = `<p class="muted" style="margin:0">${esc(ED.q || '抛一次，认结果')}</p>`; label = '抛硬币'; }
    else if (k === 'dice') { body = `<p class="muted" style="margin:0">${esc(ED.q || '掷到几就做第几件事')}</p>`; label = '掷骰子'; }
    else if (k === 'd20' || k === 'check') { body = `<p class="muted" style="margin:0">${k === 'd20' ? `难度 DC ${ED.dc} · 加值 ${ED.bonus >= 0 ? '+' : ''}${ED.bonus}` : '难度 ' + DIFF.find((d) => d.key === ED.tier).label}</p>`; label = '掷 D20'; }
    else if (k === 'random') { body = `<div class="${C}pvtile" style="cursor:default">${I('gift', 30)}卡池 ${ED.cards.length} 张</div>`; label = '翻一张卡'; }
    else if (k === 'estimate') { body = `<input class="${C}in" data-ptf="pv.ans" data-num="1" inputmode="numeric" value="${esc(PV.ans)}" placeholder="猜一个数" aria-label="猜一个数">`; label = '提交'; }
    else body = `<button class="${C}pvtile"${act('pvsubmit')}>${I(gm.icon, 30)}开始${gm.label}</button>`;
    const title = ED.q || (k === 'qaPick' ? '请选择正确答案' : k === 'qaText' ? '请回答下面的问题' : ED.shot || gm.sub);
    return `<div class="${C}pvcard">${sim}${head}<div class="${C}pvq">${esc(title)}</div>${body}${PV.wrong ? `<div class="${C}pvwrong" role="alert">${I('warn', 15)}${ED.fbFail && ED.fbFailText ? esc(ED.fbFailText) : '回答不正确，再试一次'}</div>` : ''}</div>
      ${ED.hint && ED.hint1 && !PV.hint ? `<button class="btn secondary small" style="margin:14px 4px 0;display:flex"${act('pvhint')}>需要提示？</button>` : ''}${PV.hint ? `<div class="${C}pvhint">${esc(ED.hint1)}</div>` : ''}
      <div style="height:16px"></div><button class="btn primary"${act('pvsubmit')}>${label}</button>`;
  }
  SHEETS.preview = () => {
    const st = PV.steps[PV.i]; const n = PV.steps.length;
    const cover = ED.cover || tt.cover('game-detail-observation');
    let panel = '';
    if (st === 'arrival') panel = `<div class="${C}pvcover"><img src="${cover}" alt=""></div><span class="${C}pvbadge">你已抵达</span><div class="${C}pvt">${esc(ED.title || '未命名玩法')}</div><div class="${C}pvm">${esc(gameOf() ? gameOf().label : '未选玩法')}${ED.materials ? ' · 需要 ' + esc(ED.materials) : ''}</div>${ED.desc ? `<div class="${C}pvd">${esc(ED.desc)}</div>` : ''}
      ${ED.rules.some((r) => r.t.trim()) ? `<div class="${C}sub" style="margin-top:20px">玩法规则</div><div class="${C}fbsteps">${ED.rules.filter((r) => r.t.trim()).map((r, i) => `<div><i>${i + 1}</i>${esc(r.t)}</div>`).join('')}</div>` : ''}
      <div style="height:16px"></div><button class="btn primary"${act('pvnext')}>开始任务</button>`;
    else if (st === 'story') panel = ED.beats.map((b, i) => `<div class="${C}pvbeat"><div class="tg">${esc(b.tag || '时间节点 ' + (i + 1))}</div>${b.imgs.map((src) => `<img src="${src}" alt="">`).join('')}<p>${esc(b.text)}</p></div>`).join('') + `<button class="btn primary"${act('pvnext')}>继续</button>`;
    else if (st === 'challenge') panel = pvChallenge();
    else if (st === 'complete') panel = `<div class="${C}pvdone"><div class="ok">${I('check', 46)}</div><div class="${C}pvt">任务完成！</div><p class="muted">你解开了这个节点的秘密</p><div style="height:20px"></div><button class="btn primary"${act('pvnext')}>${hasMod('reward') && (ED.rwCoupon || ED.rwMedal) ? '领取奖励' : '完成'}</button></div>`;
    else if (st === 'reward') {
      const cp = COUPONS.find((c) => c.key === ED.coupon);
      const rows = [ED.rwCoupon && cp ? `<div class="${C}pvrw"><span class="l" style="background:rgba(255,159,10,.18);color:#FFB340">券</span><div><b>${esc(cp.label)}</b><div class="small faint">${esc(cp.sub)}</div></div></div>` : '', ED.rwMedal && ED.medalName ? `<div class="${C}pvrw"><span class="l" style="background:rgba(123,91,214,.2)">${ED.medalImg ? `<img src="${ED.medalImg}" alt="" style="width:40px;height:40px;object-fit:contain">` : '章'}</span><div><b>${esc(ED.medalName)}</b><div class="small faint">${esc(MEDAL_STYLE.find((m) => m.key === ED.medalStyle).label)}勋章</div></div></div>` : ''].join('');
      panel = `<div class="${C}pvt" style="margin-bottom:16px">获得奖励</div>${rows || `<div class="${C}pvrw"><span class="l" style="background:var(--raised)">${I('gift', 22)}</span><div>未配置奖励模块</div></div>`}<div style="height:10px"></div><button class="btn primary"${act('close')}>完成预览</button>`;
    }
    return `<div data-pt-sheet="preview" class="${C}pv"><div class="${C}eh"><button class="tt-gx" data-close-own${act('close')} aria-label="关闭">${P.icon('xmark', 17)}</button><b>玩家视角预览</b><span style="width:44px"></span></div>
      <div class="${C}pvpager">${PV.steps.map((s, i) => `<i class="${i <= PV.i ? 'on' : ''}"></i>`).join('')}</div><div class="${C}pvstep">${PV_LABEL[st]} ${PV.i + 1} / ${n}</div>
      <div class="${C}pvbody">${panel}</div>
      <div class="${C}pvnav"><button class="glass-btn" aria-label="上一步"${PV.i <= 0 ? ' disabled' : ''}${act('pvprev')}>${I('back', 20)}</button><span>${PV.i + 1} / ${n}</span><button class="glass-btn" aria-label="下一步"${PV.i >= n - 1 ? ' disabled' : ''}${act('pvnext')}>${I('chev', 20)}</button></div></div>`;
  };
  ACTS.pvnext = () => { if (PV.i < PV.steps.length - 1) { PV.i++; resetPvStep(); repaintSheet(); const s = document.getElementById('sheet'); if (s) s.scrollTop = 0; } else { P.closeOverlays(); P.toast('预览结束'); } };
  ACTS.pvprev = () => { if (PV.i > 0) { PV.i--; resetPvStep(); repaintSheet(); } };
  ACTS.pvpick = (el) => { PV.pick = +el.dataset.i; PV.wrong = false; repaintSheet(); };
  ACTS.pvhint = () => { PV.hint = true; repaintSheet(); };
  ACTS.pvsubmit = () => {
    const k = PV.game;
    if (k === 'qaText') {
      const answers = ED.a.split(/[、,，]/).map((s) => s.trim()).filter(Boolean);
      if (!PV.ans.trim()) { P.toast('输入你的答案'); return; }
      if (answers.length && !answers.includes(PV.ans.trim())) { PV.wrong = true; repaintSheet(); return; }
    } else if (['qaPick', 'blindTaste', 'predict'].includes(k)) {
      if (PV.pick < 0) { P.toast('请选择一个选项'); return; }
      const ok = ED.opts.findIndex((o) => o.ok);
      if (ok >= 0 && ok !== PV.pick) { PV.wrong = true; repaintSheet(); return; }
    } else if (k === 'coin') { const h = Math.random() < 0.5; PV.roll = { big: h ? '正面' : '反面', text: (h ? ED.heads : ED.tails) || (h ? '正面朝上，照做吧' : '反面朝上，照做吧') }; }
    else if (k === 'dice') { const n = 1 + Math.floor(Math.random() * 6); PV.roll = { big: '⚀⚁⚂⚃⚄⚅'[n - 1] + ' ' + n, text: ED.faces[n - 1] || `掷到 ${n}` }; }
    else if (k === 'd20' || k === 'check') { const r = 1 + Math.floor(Math.random() * 20); const dc = k === 'd20' ? ED.dc : { easy: 8, medium: 12, hard: 16 }[ED.tier]; const tot = r + (k === 'd20' ? ED.bonus : 0); const win = tot >= dc; PV.roll = { big: String(tot), text: win ? (ED.okText || '检定成功') : (ED.badText || '检定失败，换条路试试') }; if (!win) { PV.wrong = false; } }
    else if (k === 'random') { const i = Math.floor(Math.random() * ED.cards.length); PV.roll = { big: '第 ' + (i + 1) + ' 张', text: ED.cards[i] || '这张卡还没写任务' }; }
    else if (k === 'estimate') { if (!PV.ans) { P.toast('猜一个数'); return; } const t = +ED.guess || 0; PV.roll = { big: PV.ans, text: t ? `正确答案 ${t}，差 ${Math.abs(t - +PV.ans)}` : '作者还没设正确数值' }; }
    PV.done = true; PV.wrong = false; repaintSheet();
  };

  P.page({
    id: 'template-editor', title: '编辑玩法模板', area: '发布', route: '/pages/publish/temp/index',
    states: ['normal', 'loading', 'error', 'load-access', 'load-op', 'load-invalid', 'draft', 'submitting', 'review', 'rejected', 'failed', 'signed-out'],
    refs: { normal: 'B52-temp-init' },
    nav: ({ state }) => {
      const fresh = state === 'normal' && !ED.game && !ED.title && !ED.from && !ED.dirty;
      return {
      title: state === 'review' ? '' : '编辑玩法模板',
      left: `<button class="glass-btn plain" aria-label="返回"${state === 'review' || state === 'signed-out' || state === 'loading' || state === 'error' || fresh ? ' data-back' : act('back')}>${I('back', 21)}</button>`,
      right: fresh ? [] : ['normal', 'draft', 'rejected', 'failed'].includes(state) ? [state === 'draft' ? `<span class="${C}badge">${I('doc', 13)}草稿</span>` : '', { icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '查看预览', ttact: 'pt-preview2' }, { t: '保存草稿', ttact: 'pt-draft' }, { t: '分享给合作者', sheet: 'share' }, { t: '放弃编辑', destructive: true, dialog: { title: '放弃未保存的玩法？', msg: '本次修改尚未保存为草稿。', ok: '放弃', danger: true, then: { ttact: 'pt-discard' } } }] } } }] : [],
    }; },
    sheets: { choice: () => SHEETS.choice(), game: () => SHEETS.game(), tools: () => SHEETS.tools(), cats: () => SHEETS.cats(), collab: () => SHEETS.collab(), mod: () => ({ html: SHEETS.mod(), full: true }), addmod: () => SHEETS.addmod(), preview: () => ({ html: SHEETS.preview(), full: true }) },
    render: ({ state, params }) => {
      if (params && params.from && ED.from !== params.from) ED = fromGame(D.findGame(params.from));
      if (['draft', 'rejected', 'failed', 'submitting', 'review'].includes(state)) ensureSample();
      if (state === 'loading') return `<div class="${C}ed">${ui.skeleton('detail')}</div>`;
      if (state === 'error') return `<div class="${C}ed">${ui.error({ title: '玩法详情加载失败', detail: '请重新读取玩法详情', label: '重新加载' })}</div>`;
      if (state === 'load-access') return `<div class="${C}ed">${ui.error({ title: '当前请求无法读取玩法', detail: ' ', label: '重新加载' })}</div>`;
      if (state === 'load-op') return `<div class="${C}ed">${ui.error({ title: '采用尚未确认', detail: ' ', label: '重新加载' })}<div class="pad"><button class="btn secondary" data-push="my-templates">查看我的玩法</button></div></div>`;
      if (state === 'load-invalid') return `<div class="${C}ed">${ui.error({ title: '玩法详情加载失败', detail: '模板编号无效，请返回后重试', label: '重新加载' })}</div>`;
      if (state === 'signed-out') return `<div class="${C}ed"><div class="state-box"><span class="ico">${I('person', 26)}</span><b>登录后编辑玩法模板</b><button class="btn primary" data-push="login">去登录</button></div></div>`;
      if (state === 'review') return reviewBody();
      if (state === 'normal' && !ED.title && !ED.game && !ED.from && !ED.dirty) {
        const join = PARTICIPATION.find((p) => p.key === ED.join) || PARTICIPATION[1];
        return `<div class="${C}ed tt-fresh-page">${secH('pt-mod-finish', '玩法', { rm: 'finish' })}<div class="${C}box">${gameRow()}</div>${secH('', '参与方式')}<div class="${C}box"><div class="${C}row" role="button"${act('pick', { what: 'join' })}><div class="tx"><b>${esc(join.label)}</b></div>${I('chev', 14)}</div></div></div>`;
      }
      return editorBody(state);
    },
    bind: (root, { state }) => {
      root.dataset.ptState = state;
      if (state === 'normal' && !ED.game && !ED.title && !ED.from && !ED.dirty && !root.dataset.gameOpened) {
        root.dataset.gameOpened = '1';
        GS.pick = '';
        GS.tab = 2;
        setTimeout(() => { if (root.isConnected) P.openSheet('game'); }, 60);
      }
    },
  });
  ACTS.preview2 = () => { P.closeOverlays(); setTimeout(() => openPreview('', 'arrival'), 320); };

  /* ============================================================ 3. publish-activity (3-step wizard) */
  const STEPS = [{ key: 'basic', title: '基本信息' }, { key: 'content', title: '活动内容' }, { key: 'ticket', title: '票务与合作' }];
  const STEP_STATE = ['normal', 'step2', 'step3'];
  const ACT_CATS = ['城市漫步', '解谜探案', '美食探店', '摄影外拍', '户外运动', '亲子活动', '文化讲座', '夜游', '手作体验'];
  const POIS = [{ key: '外滩源', label: '外滩源', sub: '黄浦区圆明园路 169 号' }, { key: '武康大楼', label: '武康大楼', sub: '徐汇区淮海中路 1850 号' }, { key: '豫园', label: '豫园', sub: '黄浦区福佑路 168 号' }, { key: '思南公馆', label: '思南公馆', sub: '黄浦区复兴中路 505 号' }, { key: '苏州河 · 四行仓库', label: '苏州河 · 四行仓库', sub: '静安区光复路 1 号' }];
  const ticket = (name, price, stock) => ({ id: uid('t'), name: name || '', price: price == null ? '' : String(price), stock: stock == null ? 0 : stock });
  const freshAC = () => ({ name: '', addr: '', start: null, end: null, cats: [], desc: '', cover: '', tpl: '', collabs: [], tickets: [ticket('', '', 0)], realName: '', idCard: '', consent: false, registered: false, identityRequired: false, errors: {}, dirty: false, just: '' });
  let AC = freshAC();
  ROOTS.ac = () => AC;
  const DAYS = (() => { const out = []; const base = new Date(2026, 11, 11); for (let i = 0; i < 60; i++) { const d = new Date(base.getTime() + i * 86400000); out.push({ y: d.getFullYear(), m: d.getMonth() + 1, d: d.getDate(), w: '日一二三四五六'[d.getDay()] }); } return out; })();
  const HOURS = Array.from({ length: 24 }, (_, i) => i);
  const MINS = Array.from({ length: 12 }, (_, i) => i * 5);
  const pad = (n) => String(n).padStart(2, '0');
  const fmtT = (t) => (t ? `${DAYS[t.di].m}月${DAYS[t.di].d}日 ${pad(HOURS[t.hi])}:${pad(MINS[t.mi])}` : '');
  function sampleAC() {
    if (AC.name || AC.dirty) return;
    AC.name = '外滩夜行 · 周五场'; AC.addr = '外滩源'; AC.start = { di: 7, hi: 19, mi: 6 }; AC.end = { di: 7, hi: 22, mi: 0 }; AC.cats = ['夜游', '城市漫步'];
  }
  function sampleAC2() { sampleAC(); if (!AC.desc && !AC.dirty) { AC.desc = '沿着外滩源走一圈老建筑，每到一处解开一条线索，最后在信号塔下集合合影。'; AC.cover = 'assets/fe-night.jpg'; AC.tpl = 'g1'; } }
  function sampleAC3() { sampleAC2(); if (!AC.tickets[0].name && !AC.dirty) { AC.tickets = [ticket('早鸟票', 68, 20), ticket('双人票', 120, 10)]; AC.registered = true; } }
  function stepErrors(step) {
    const e = {};
    if (step === 0) {
      if (!AC.name.trim()) e.name = '请填写活动标题';
      if (!AC.addr) e.addr = '请填写活动地点';
      if (!AC.start) e.date = '请选择开始日期'; else if (!AC.end) e.date = '请选择结束日期';
      if (!AC.cats.length) e.cats = '请选择至少一个活动类型';
    } else if (step === 1) {
      if (!AC.desc.trim()) e.desc = '请填写活动说明';
      if (!AC.cover) e.cover = '请上传活动封面';
    } else {
      AC.tickets.forEach((t, i) => {
        if (!t.name.trim()) e['tn' + i] = '请填写票单名称';
        if (t.price === '' || isNaN(+t.price) || +t.price < 0) e['tp' + i] = '请填写不小于 0 的有效票价';
        if (!(+t.stock > 0)) e['ts' + i] = '请填写有效的库存数量';
      });
      if (AC.identityRequired && !AC.registered) {
        if (!AC.realName.trim()) e.realName = '请填写真实姓名';
        if (!/^\d{17}[\dXx]$/.test(AC.idCard)) e.idCard = '请填写 18 位身份证号';
        if (!AC.consent) e.consent = '请先同意实名核验说明';
      }
    }
    return e;
  }
  function paintAC() {
    const scr = screenOf('publish-activity'); if (!scr) return;
    const body = scr.querySelector('.topic-template-pa'); if (!body) return;
    const st = scr.scrollTop; body.outerHTML = activityBody(scr.dataset.ptState || 'normal'); scr.scrollTop = st;
    repaintSheet();
  }
  const paF = (key, label, inner, err, opts) => `<div class="topic-template-pa-f${err ? ' is-err' : ''}" id="pa-${key}"><label>${label}${(opts && opts.optional) ? '' : '<em>*</em>'}</label>${inner}${errMsg(err)}</div>`;
  const numBox = (path, val, step, label) => `<div class="topic-template-pa-num"><button aria-label="减少${label}"${act('acnum', { k: path, d: -step })}>−</button><input data-ptf="${path}" data-num="1" inputmode="decimal" value="${esc(val)}" aria-label="${label}"><button aria-label="增加${label}"${act('acnum', { k: path, d: step })}>+</button></div>`;
  function activityForm(step, state) {
    const e = AC.errors;
    if (step === 0) {
      return paF('name', '活动标题', `<div class="topic-template-pa-c"><input data-ptf="ac.name" data-errk="name" maxlength="30" value="${esc(AC.name)}" placeholder="活动标题" aria-label="活动标题"></div>`, e.name)
        + paF('addr', '活动地点', `<div class="topic-template-pa-c" role="button" aria-label="选择活动地点"${act('acaddr')}>${AC.addr ? `<span class="v">${esc(AC.addr)}</span>` : '<span class="ph">选择活动地点</span>'}</div>`, e.addr)
        + paF('date', '活动日期', `<div class="topic-template-pa-c" role="button" aria-label="设置活动时间"${act('actime')}><div class="topic-template-pa-dates"><span class="${AC.start ? '' : 'ph'}">${AC.start ? fmtT(AC.start) : '开始日期'}</span><span class="ph" style="flex:0">-</span><span class="${AC.end ? '' : 'ph'}">${AC.end ? fmtT(AC.end) : '结束日期'}</span></div>${I('calendar', 16)}</div>`, e.date)
        + paF('cats', '活动类型', `<div class="topic-template-pa-c" role="button" aria-label="选择活动类型"${act('accats')}>${AC.cats.length ? `<span class="v">${esc(AC.cats.join('、'))}</span>` : '<span class="ph">请选择活动类型</span>'}${I('chev', 14)}</div>`, e.cats);
    }
    if (step === 1) {
      const tpl = AC.tpl ? D.findGame(AC.tpl) : null;
      return paF('desc', '活动说明', `<div class="topic-template-pa-c"><textarea data-ptf="ac.desc" data-errk="desc" placeholder="活动说明" aria-label="活动说明">${esc(AC.desc)}</textarea></div>`, e.desc)
        + paF('cover', '活动封面', `<div class="topic-template-pa-c topic-template-pa-cover">${AC.cover ? `<button class="topic-template-pa-thumb" aria-label="更换活动封面"${act('accover')}><img src="${AC.cover}" alt=""><span class="x" role="button" aria-label="删除活动封面"${act('accoverrm')}>${I('xmark', 12)}</span></button>` : `<button class="topic-template-pa-plus" aria-label="添加图片"${act('accover')}>${I('plus', 22)}</button>`}</div>`, e.cover)
        + paF('tpl', '选择模板', `<div class="topic-template-pa-c" role="button" aria-label="选择模板"${act('actpl')}>${tpl ? `<img src="${tpl.cover}" alt="" style="width:36px;height:36px;border-radius:8px;object-fit:cover"><span class="v">${esc(tpl.title)}</span>` : '<span class="ph">请选择模板</span>'}${I('chev', 14)}</div>`, '', { optional: true });
    }
    const dateText = AC.start ? fmtT(AC.start) + (AC.end ? ' 至 ' + fmtT(AC.end) : '') : '时间待补充';
    const people = AC.collabs.map((id) => PEOPLE.find((x) => x.id === id)).filter(Boolean);
    return `${paF('co', '合作者', `<div class="topic-template-pa-co-box${people.length ? ' has' : ''}">
        ${people.map((p) => `<div class="topic-template-pa-co topic-template-insert">${avatarEl(p, 'av')}<b>${esc(p.name)}</b><button class="${C}ib del" aria-label="移除合作者 ${esc(p.name)}"${act('acco_rm', { id: p.id })}>${I('xmark', 15)}</button></div>`).join('')}
        <button class="topic-template-pa-addmore"${act('acco')}>${I('plus', 16)}添加合作者</button></div>`, '')}
      ${AC.tickets.map((t, i) => `<div class="${AC.just === t.id ? 'topic-template-insert' : ''}" data-ptid="${t.id}" id="pa-tk${i}">
        ${paF('tn' + i, `票单名称${i + 1}`, `<div class="topic-template-pa-c"><input data-ptf="ac.tickets.${i}.name" data-errk="tn${i}" value="${esc(t.name)}" placeholder="请输入票单名称" aria-label="票单名称${i + 1}"></div>${i > 0 ? `<button class="btn danger small" style="margin-top:8px"${act('actkrm', { i })}>删除</button>` : ''}`, e['tn' + i])}
        <div class="topic-template-pa-split">
          ${paF('tp' + i, '票面价格', `<div class="topic-template-pa-c"><input data-ptf="ac.tickets.${i}.price" inputmode="numeric" value="${esc(t.price)}" placeholder="请输入价格" aria-label="票面价格"></div>`, e['tp' + i])}
          ${paF('ts' + i, '票单库存', `<div class="topic-template-pa-c"><input data-ptf="ac.tickets.${i}.stock" inputmode="numeric" value="${esc(t.stock)}" placeholder="请输入库存" aria-label="票单库存"></div>`, e['ts' + i])}
        </div></div>`).join('')}
      <div class="topic-template-pa-review"><b>${AC.editing ? '修改摘要' : '发布前摘要'}</b><p data-pa-summary>${esc(`${AC.name || '未命名活动'}，${dateText}，地点：${AC.addr || '待选择'}，共 ${AC.tickets.length} 种票单。`)}</p>${AC.editing ? '<p>本次保存只更新上面这些内容，不会改变活动的公开范围。</p>' : ''}</div>
      <button class="topic-template-pa-addtk"${act('actkadd')}>${I('plus', 14)} 添加票单</button>
      ${AC.identityRequired ? `<div class="topic-template-pa-f" style="margin-top:8px"><label style="font-weight:700">发布者实名</label></div>
      ${AC.registered ? `<p class="small" style="margin:0 20px 14px;color:#6B6B6B">已登记。如需变更实名信息，请联系平台客服。</p>` : paF('realName', '真实姓名', `<div class="topic-template-pa-c"><input data-ptf="ac.realName" data-errk="realName" maxlength="20" value="${esc(AC.realName)}" placeholder="与身份证一致" aria-label="真实姓名，必填"></div>`, e.realName)
        + paF('idCard', '身份证号', `<div class="topic-template-pa-c"><input data-ptf="ac.idCard" data-errk="idCard" maxlength="18" value="${esc(AC.idCard)}" placeholder="18 位" aria-label="身份证号，必填"></div>`, e.idCard)
        + `<button class="topic-template-pa-consent${AC.consent ? ' on' : ''}" role="checkbox" aria-checked="${AC.consent}"${act('acconsent')}><i>${AC.consent ? I('check', 12) : ''}</i><span>同意向城瘾提供真实姓名与身份证号，仅用于发布人身份核验，不对外展示</span></button>${e.consent ? `<div style="margin:-8px 16px 14px">${errMsg(e.consent)}</div>` : ''}`}` : ''}
      ${state === 'failed' ? `<div class="${C}banner err" role="alert">${I('warn', 18)}<div style="flex:1"><b>${AC.editing ? '修改没有保存' : '活动尚未发布'}</b>${AC.editing ? '保存失败，请重试' : '发布失败，请重试'}<button class="btn danger small" style="display:flex"${act('acsubmit')}>重试</button></div></div>` : ''}
      ${state === 'net-fail' ? `<div class="${C}banner err" role="alert">${I('warn', 18)}<div style="flex:1"><b>${AC.editing ? '修改没有保存' : '活动尚未发布'}</b>还没确认是否保存成功，再提交一次即可，不会重复保存<button class="btn danger small" style="display:flex"${act('acsubmit')}>重试</button></div></div>` : ''}`;
  }
  function activityBody(state) {
    const pageTitle = AC.editing ? '编辑活动' : '发布活动';
    if (state === 'loading' || state === 'checking') return `<div class="topic-template-pa"><div class="lt">发布活动</div>${ui.skeleton('cards')}</div>`;
    if (state === 'load-error') return `<div class="topic-template-pa"><div class="lt">发布活动</div>${ui.error({ title: '活动加载失败', detail: '活动加载失败，请重试' })}</div>`;
    if (state === 'error') return `<div class="topic-template-pa"><div class="lt">发布活动</div>${ui.error({ title: '暂时无法确认身份', detail: '身份校验失败，请重试' })}</div>`;
    if (state === 'signed-out') return `<div class="topic-template-pa"><div class="lt">发布活动</div><div class="topic-template-pa-gate"><b>登录后发布活动</b><button class="btn primary" data-push="login">去登录</button></div></div>`;
    if (state === 'no-permission') return `<div class="topic-template-pa"><div class="lt">发布活动</div><div class="topic-template-pa-fill"><div class="topic-template-pa-gate lg"><b>暂时不能发布活动</b><span class="sub">发布单场活动需要俱乐部主理人身份。</span><button class="btn primary" data-push="club-apply">申请成为主理人</button></div></div></div>`;
    if (state === 'success' || state === 'updated') {
      const updated = state === 'updated' || AC.editing;
      const meta = (AC.start ? fmtT(AC.start) + ' · ' : '') + AC.tickets.length + ' 个票种';
      return `<div class="topic-template-pa"><div class="lt">${updated ? '编辑活动' : '发布活动'}</div><div class="${C}res"><div class="big ok">${I('check', 40)}</div><h2>${updated ? '活动已更新' : '活动已发布'}</h2><p class="small muted">${esc(meta)}</p><div class="topic-template-pa-done"><button class="btn primary" data-push="my-projects">查看项目</button><button class="btn secondary" data-tab="home">完成</button></div></div></div>`;
    }
    const step = state === 'step2' ? 1 : state === 'step3' || state === 'identity' || state === 'submitting' || state === 'failed' || state === 'editing' || state === 'net-fail' ? 2 : 0;
    const busy = state === 'submitting';
    const canGo = !Object.keys(stepErrors(step)).length;
    return `<div class="topic-template-pa${busy ? ' is-busy' : ''}"><div class="lt">${pageTitle}</div>
      <p class="topic-template-pa-cap" aria-label="第 ${step + 1} 步，共 ${STEPS.length} 步">${step + 1} / ${STEPS.length} · ${STEPS[step].title}</p>
      <div style="${busy ? 'opacity:.5;pointer-events:none' : ''}">${activityForm(step, state)}</div>
      <div class="topic-template-bar topic-template-pa-bar">
        ${step < 2 ? `<button class="btn primary${canGo ? '' : ' is-off'}"${act('acgo', { i: step + 1 })}>下一步</button>` : `<button class="btn primary${busy ? ' busy' : ''}${canGo ? '' : ' is-off'}"${act('acsubmit')}>${AC.editing ? '保存' : '发布'}</button>`}</div></div>`;
  }
  const curStep = () => { const s = screenOf('publish-activity'); const st = s ? s.dataset.ptState : 'normal'; return st === 'step2' ? 1 : (st === 'step3' || st === 'failed' || st === 'submitting') ? 2 : 0; };
  function refreshBar() {
    const scr = screenOf('publish-activity'); if (!scr) return;
    const b = scr.querySelector('.topic-template-pa-bar .btn.primary'); if (!b) return;
    const ok = !Object.keys(stepErrors(curStep())).length; b.classList.toggle('is-off', !ok);
    const sm = scr.querySelector('[data-pa-summary]');
    if (sm) { const dateText = AC.start ? fmtT(AC.start) + (AC.end ? ' 至 ' + fmtT(AC.end) : '') : '时间待补充'; sm.textContent = `${AC.name || '未命名活动'}，${dateText}，地点：${AC.addr || '待选择'}，共 ${AC.tickets.length} 种票单。`; }
  }
  document.addEventListener('input', (e) => { if (e.target.closest && e.target.closest('[data-ptf^="ac."]')) { AC.dirty = true; refreshBar(); } });
  ACTS.acgo = (el) => {
    const to = +el.dataset.i; const from = curStep();
    if (to > from) {
      for (let s = from; s < to; s++) {
        const e = stepErrors(s);
        if (Object.keys(e).length) {
          AC.errors = e;
          if (s !== from) P.nav.setState(STEP_STATE[s]); else paintAC();
          P.toast('请先填写必填项');
          const scr = screenOf('publish-activity'); const first = scr && scr.querySelector('.is-err'); if (first) scrollToEl(first);
          return;
        }
      }
    }
    AC.errors = {};
    P.nav.setState(STEP_STATE[to]);
  };
  ACTS.accancel = () => {
    if (!AC.dirty && !AC.editing) { P.nav.pop(); return; }
    if (AC.editing) {
      P.openDialog({ title: '放弃未保存的修改？', msg: '这次改动不会写回活动。', ok: '放弃', cancel: '继续编辑', danger: true, then: { ttact: 'pt-acdiscard' } });
      return;
    }
    P.openDialog({ title: '放弃未发布的活动？', msg: '已填写的活动内容不会保留。', ok: '放弃', cancel: '继续编辑', danger: true, then: { ttact: 'pt-acdiscard' } });
  };
  ACTS.acdiscard = () => { P.closeOverlays(); AC = freshAC(); P.nav.pop(); };
  ACTS.acaddr = () => openChoice({ title: '选择活动地点', options: POIS, value: AC.addr, pick: (k) => { AC.addr = k; AC.dirty = true; delete AC.errors.addr; paintAC(); } });
  const ACS = { sel: [] };
  ACTS.accats = () => { ACS.sel = AC.cats.slice(); P.openSheet('accats'); };
  SHEETS.accats = () => `<div data-pt-sheet="accats"><div class="${C}eh"><button class="tt-gx" data-close-own${act('close')} aria-label="关闭">${P.icon('xmark', 17)}</button><b>选择活动类型</b><button class="tt-gc"${act('accatsdone')} aria-label="完成">${P.icon('check', 18)}</button></div><p class="${C}cp-note">可多选 · 已选 ${ACS.sel.length} 个</p>
    <div class="${C}tags">${ACT_CATS.map((c) => { const on = ACS.sel.includes(c); return `<button class="${C}tag${on ? ' on' : ''}" role="checkbox" aria-checked="${on}"${act('accattog', { k: c })}>${c}${on ? I('check', 14) : ''}</button>`; }).join('')}</div></div>`;
  ACTS.accattog = (el) => { const k = el.dataset.k; const i = ACS.sel.indexOf(k); if (i >= 0) ACS.sel.splice(i, 1); else ACS.sel.push(k); repaintSheet(); };
  ACTS.accatsdone = () => { AC.cats = ACS.sel.slice(); AC.dirty = true; if (AC.cats.length) delete AC.errors.cats; P.closeOverlays(); paintAC(); };
  ACTS.accover = (el, e) => {
    if (e.target.closest('[data-ttact="pt-accoverrm"]')) return;
    P.openActionSheet({ title: '活动封面', items: [{ t: '拍照', ttact: 'pt-accoverset', v: 'assets/fe-night.jpg' }, { t: '从相册选择', ttact: 'pt-accoverset', v: 'assets/shanghai-slice.jpg' }] });
  };
  ACTS.accoverset = (el) => { P.closeOverlays(); AC.cover = el.dataset.v; AC.dirty = true; delete AC.errors.cover; P.toast('封面已上传'); paintAC(); };
  ACTS.accoverrm = (el, e) => { e.stopPropagation(); AC.cover = ''; P.toast('已删除封面'); paintAC(); };
  const TS = { pick: '', q: '' };
  ROOTS.ts = () => TS;
  ACTS.actpl = () => { TS.pick = AC.tpl; TS.q = ''; P.openSheet('actpl'); };
  const tplList = () => {
    if (TS.mode === 'loading') return ui.skeleton('list');
    if (TS.mode === 'error') return `<div class="state-box" style="margin:10px 16px"><span class="ico">${I('warn', 26)}</span><b>模板加载失败</b><button class="btn secondary"${act('actpl')}>重试</button></div>`;
    const list = TS.mode === 'empty' ? [] : D.games.filter((x) => !TS.q || x.title.includes(TS.q));
    return list.length ? `<div class="topic-template-pa-tgrid">${list.map((x) => { const rev = x.id === 'g8'; return `<button class="topic-template-pa-tcard${TS.pick === x.id ? ' on' : ''}${rev ? ' rev' : ''}" role="radio" aria-checked="${TS.pick === x.id}"${act('actplpick', { id: x.id })}><img src="${x.cover}" alt="">${rev ? '<span class="rv">审核中</span>' : ''}<div><b>${esc(x.title)}</b><span>${esc(x.people)} · ${x.mins}分钟</span></div></button>`; }).join('')}</div>` : `<div class="state-box" style="margin:10px 16px"><span class="ico">${I('tray', 26)}</span><b>还没有可用模板</b><button class="btn primary" data-push="publish-template">创建节点玩法</button></div>`;
  };
  SHEETS.actpl = () => `<div data-pt-sheet="actpl"><h4>我的模板</h4><div class="searchf" style="margin-bottom:12px">${I('search', 16)}<input data-ptf="ts.q" data-live="tpl" value="${esc(TS.q)}" placeholder="搜索关键字" aria-label="搜索模板"></div><div data-pt-tpllist>${tplList()}</div><div style="padding:16px 16px 0"><button class="btn primary"${act('actpldone')}>完成</button></div></div>`;
  LIVE.tpl = () => { const l = document.querySelector('#sheet [data-pt-tpllist]'); if (l) l.innerHTML = tplList(); };
  ACTS.actplpick = (el) => { if (el.dataset.id === 'g8') { P.toast('审核通过后才能选用'); return; } TS.pick = el.dataset.id; LIVE.tpl(); };
  ACTS.actpldone = () => { AC.tpl = TS.pick; AC.dirty = true; P.closeOverlays(); paintAC(); };
  ACTS.acco = () => { CP.target = 'ac'; CP.q = ''; P.openSheet('collab'); };
  ACTS.acco_rm = (el) => { AC.collabs = AC.collabs.filter((x) => x !== el.dataset.id); P.toast('已移除合作者'); paintAC(); };
  ACTS.acnum = (el) => { const cur = +getPath(el.dataset.k) || 0; const v = Math.max(0, cur + +el.dataset.d); setPath(el.dataset.k, String(v)); AC.dirty = true; const m = el.dataset.k.match(/tickets\.(\d+)\.(\w+)/); if (m) delete AC.errors[(m[2] === 'price' ? 'tp' : 'ts') + m[1]]; paintAC(); };
  ACTS.actkadd = () => { const t = ticket('', '', 0); AC.tickets.push(t); AC.just = t.id; paintAC(); AC.just = ''; const el = document.querySelector(`[data-ptid="${t.id}"]`); if (el) scrollToEl(el); };
  ACTS.actkrm = (el) => { const i = +el.dataset.i; const t = AC.tickets[i]; PENDING = () => animateOut(document.querySelector(`[data-ptid="${t.id}"]`), () => { AC.tickets.splice(i, 1); AC.errors = {}; paintAC(); }); P.openDialog({ title: `删除票单${i + 1}？`, msg: t.name ? `「${t.name}」会被删除。` : '这个票单会被删除。', ok: '删除', danger: true, then: { ttact: 'pt-confirm' } }); };
  ACTS.acconsent = () => { AC.consent = !AC.consent; delete AC.errors.consent; paintAC(); };
  ACTS.acsubmit = () => {
    const e = stepErrors(2);
    if (Object.keys(e).length) {
      AC.errors = e; paintAC();
      P.openDialog({ title: '还有必填项没填好', msg: Object.values(e)[0], cancel: false, ok: '去填写', then: { ttact: 'pt-acgoerr' } });
      return;
    }
    AC.flow = true;
    P.nav.setState('submitting');
    setTimeout(() => { const s = topIs('publish-activity'); if (s && s.dataset.ptState === 'submitting' && AC.flow) { AC.flow = false; AC.dirty = false; P.nav.setState('success'); } }, 1300);
  };
  ACTS.acgoerr = () => { P.closeOverlays(); const scr = screenOf('publish-activity'); const f = scr && scr.querySelector('.is-err'); if (f) scrollToEl(f); };
  /* time picker (activity-time-picker) */
  const TP = { active: 'start', start: { di: 0, hi: 19, mi: 6 }, end: { di: 0, hi: 21, mi: 6 }, endUnlocked: false };
  ACTS.actime = () => {
    TP.start = AC.start ? Object.assign({}, AC.start) : { di: 1, hi: 19, mi: 6 };
    TP.end = AC.end ? Object.assign({}, AC.end) : null; TP.endUnlocked = !!AC.end; TP.active = 'start';
    P.openSheet('time'); setTimeout(syncWheels, 40);
  };
  const tpCur = () => (TP.active === 'start' ? TP.start : TP.end);
  SHEETS.time = () => {
    const cur = tpCur();
    const col = (cls, arr, sel, fmt, key) => `<div class="topic-template-pa-col ${cls}" data-ptwheel="${key}" role="listbox">${arr.map((v, i) => `<button class="${i === sel ? 'sel' : ''}" role="option" aria-selected="${i === sel}"${act('tpset', { w: key, i })}>${fmt(v)}</button>`).join('')}</div>`;
    return `<div data-pt-sheet="time"><h4>设置活动时间</h4>
      <div class="topic-template-pa-tsw"><button class="topic-template-pa-tp${TP.active === 'start' ? ' on' : ''}"${act('tpwhich', { w: 'start' })}><small>开始</small><b data-tp-prev="start">${fmtT(TP.start)}</b></button>
        <button class="topic-template-pa-tp${TP.active === 'end' ? ' on' : ''}${TP.endUnlocked ? '' : ' lock'}" aria-disabled="${!TP.endUnlocked}"${act('tpwhich', { w: 'end' })}><small>${TP.endUnlocked ? '结束' : '结束（下一步）'}</small><b data-tp-prev="end">${TP.endUnlocked && TP.end ? fmtT(TP.end) : '下一步后自动建议'}</b></button></div>
      <div class="topic-template-pa-tl"><span class="d">日期</span><span>时</span><span>分</span></div>
      <div class="topic-template-pa-wheel">${col('d', DAYS, cur.di, (d) => `${d.m}月${d.d}日 周${d.w}`, 'di')}${col('', HOURS, cur.hi, (h) => pad(h) + '时', 'hi')}${col('', MINS, cur.mi, (m) => pad(m) + '分', 'mi')}</div>
      <div style="padding:16px 16px 0"><button class="btn primary"${act('tpok')}>${TP.active === 'start' ? '下一步' : '完成'}</button></div></div>`;
  };
  function syncWheels() { document.querySelectorAll('#sheet [data-ptwheel]').forEach((c) => { const cur = tpCur(); c.scrollTop = cur[c.dataset.ptwheel] * 40; }); }
  ACTS.tpset = (el) => { tpCur()[el.dataset.w] = +el.dataset.i; const c = el.parentElement; c.scrollTo({ top: +el.dataset.i * 40, behavior: reduceMotion() ? 'auto' : 'smooth' }); markWheel(c); };
  function markWheel(c) {
    const i = tpCur()[c.dataset.ptwheel];
    c.querySelectorAll('button').forEach((b, j) => { b.classList.toggle('sel', j === i); b.setAttribute('aria-selected', String(j === i)); });
    const p = document.querySelector(`#sheet [data-tp-prev="${TP.active}"]`); if (p) p.textContent = fmtT(tpCur());
  }
  const wheelT = new WeakMap();
  document.addEventListener('scroll', (e) => {
    const c = e.target && e.target.closest ? e.target.closest('[data-ptwheel]') : null; if (!c) return;
    clearTimeout(wheelT.get(c));
    wheelT.set(c, setTimeout(() => { const i = Math.round(c.scrollTop / 40); const max = c.querySelectorAll('button').length - 1; tpCur()[c.dataset.ptwheel] = Math.max(0, Math.min(max, i)); markWheel(c); }, 110));
  }, true);
  ACTS.tpwhich = (el) => { if (el.dataset.w === 'end' && !TP.endUnlocked) { P.toast('请先完成开始时间'); return; } TP.active = el.dataset.w; repaintSheet(); setTimeout(syncWheels, 20); };
  ACTS.tpok = () => {
    if (TP.active === 'start') {
      if (!TP.end || !TP.endUnlocked) { TP.end = { di: TP.start.di, hi: Math.min(23, TP.start.hi + 3), mi: TP.start.mi }; }
      TP.endUnlocked = true; TP.active = 'end'; repaintSheet(); setTimeout(syncWheels, 20); return;
    }
    const k = (t) => t.di * 10000 + t.hi * 100 + t.mi;
    if (k(TP.end) <= k(TP.start)) { P.toast('结束时间要晚于开始时间'); return; }
    AC.start = Object.assign({}, TP.start); AC.end = Object.assign({}, TP.end); AC.dirty = true; delete AC.errors.date;
    P.closeOverlays(); paintAC();
  };

  P.page({
    id: 'publish-activity', title: '发布活动', area: '发布', route: '/pages/publish/activity/index',
    states: ['normal', 'step2', 'step3', 'identity', 'no-permission', 'submitting', 'success', 'updated', 'failed', 'net-fail', 'checking', 'loading', 'load-error', 'error', 'signed-out', 'editing', 'tpl-loading', 'tpl-error', 'tpl-empty', 'collab-error', 'collab-empty', 'collab-more'],
    refs: { normal: 'B53-pubactivity-init', 'no-permission': 'B53-pubactivity-init' },
    nav: ({ state }) => ({ title: '', left: `<button class="glass-btn" aria-label="返回"${state === 'step2' ? act('acgo', { i: 0 }) : ['step3', 'failed', 'editing', 'net-fail'].includes(state) ? act('acgo', { i: 1 }) : state === 'normal' ? act('accancel') : ' data-back'}>${I('back', 21)}</button>` }),
    sheets: { choice: () => SHEETS.choice(), accats: () => SHEETS.accats(), actpl: () => SHEETS.actpl(), collab: () => SHEETS.collab(), time: () => SHEETS.time() },
    render: ({ state, params }) => {
      if (params && params.clubId) {
        const named = (P.clubsA && P.clubsA.club(params)) || null;
        AC.clubId = params.clubId;
        AC.clubName = (named && named.name) || AC.clubName || '';
      }
      AC.identityRequired = state === 'identity';
      if (['submitting', 'failed', 'success', 'editing', 'updated', 'net-fail'].includes(state)) sampleAC3();
      if (state === 'editing') AC.editing = true;
      else if (!['failed', 'net-fail', 'submitting', 'success', 'updated'].includes(state)) AC.editing = false;
      if (state === 'editing') AC.dirty = true;
      if (state === 'step3' || state === 'failed') { /* keep real errors only after a submit attempt */ }
      return activityBody(state);
    },
    bind: (root, { state }) => {
      root.dataset.ptState = state;
      if (state === 'success' || state === 'updated') {
        setTimeout(() => { if (root.isConnected && !root.classList.contains('leave') && root.dataset.ptState === state) P.nav.push('my-projects', { tab: 'activity' }); }, 2000);
      }
      const openTpl = { 'tpl-loading': 'loading', 'tpl-error': 'error', 'tpl-empty': 'empty' }[state];
      const openCp = { 'collab-error': 'error', 'collab-empty': 'empty', 'collab-more': 'more' }[state];
      if (openTpl) { TS.mode = openTpl; setTimeout(() => { if (root.isConnected) P.openSheet('actpl'); }, 400); }
      else TS.mode = '';
      if (openCp) { CP.mode = openCp; CP.target = 'ac'; setTimeout(() => { if (root.isConnected) P.openSheet('collab'); }, 400); }
      else if (!openTpl) CP.mode = '';
    },
  });

  /* pages/publishkit/index：分包占位。误入后 wx.reLaunch 回首页。不画发布界面。 */
  P.page({
    id: 'publishkit', title: '发布', area: '发布', route: '/pages/publishkit/index/index',
    states: ['normal'],
    nav: false,
    render: () => '',
    bind: (root) => {
      setTimeout(() => { if (root.isConnected && !root.classList.contains('leave')) P.nav.switchTab('home'); }, 0);
    },
  });

  (function () { const st = document.createElement('style'); st.textContent = `
/* 12-19d: the light mini-program skin never reached the page (dark backdrop behind it), leaving black labels on black — use the app's dark tokens */
.phone:has(.stack>.screen[data-page="publish-activity"]:last-child) .status{color:#fff!important}
.screen[data-page="publish-activity"]{color:var(--ink)!important}
.screen[data-page="publish-activity"] .lt{color:var(--ink)!important}
.screen[data-page="publish-activity"] .nav .glass-btn{color:#fff!important}
.screen[data-page="publish-activity"] .topic-template-pa-f>label{color:var(--ink)!important;font:600 15px var(--sys)!important}
.screen[data-page="publish-activity"] .topic-template-pa-c{background:#1C1C1E!important;border:0!important;border-radius:16px!important}
.screen[data-page="publish-activity"] .topic-template-pa-c input,.screen[data-page="publish-activity"] .topic-template-pa-c textarea,.screen[data-page="publish-activity"] .topic-template-pa-c .v{color:var(--ink)!important}
.screen[data-page="publish-activity"] .topic-template-bar{background:rgba(0,0,0,.6)!important;border-top:.5px solid rgba(255,255,255,.1)!important;backdrop-filter:blur(20px)!important;-webkit-backdrop-filter:blur(20px)!important}
.screen[data-page="publish-activity"] .topic-template-pa-bar .btn.primary{height:52px!important;background:#F8F8F8!important;color:#0A0A0A!important}
.screen[data-page="publish-activity"] .topic-template-pa-bar .btn.primary.is-off{background:rgba(255,255,255,.12)!important;color:#8E8E93!important}
`; document.head.appendChild(st); })();
  (function () { const st = document.createElement('style'); st.textContent = '.topic-template-pa-cap{margin:0 20px 16px;font:500 14px var(--sys);color:var(--ink3)}.topic-template-pa-done{display:flex;flex-direction:column;gap:10px;width:100%;margin-top:28px}'; document.head.appendChild(st); })();
})(window.Proto);
