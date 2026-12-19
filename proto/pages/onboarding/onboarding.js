/* Lane B · First run (ADA-GAP #9) — launch → first stamp in under a minute, ≤ 4 taps.
   onb-hero      the player's city under fog (P.mist over the roam map), wordmark, promise, one white 开始.
   onb-location  honest permission priming: why "While Using" matters, why "Always" is optional, live fog preview.
                 继续 → mock iOS system location alert (the ONE place the native alert look is right) with 精确 toggle.
                 states: allowed / reduced (精确位置 off → what still works + 打开精确位置) / denied (manual city, no GPS).
   onb-stamp     "stamp where you stand": district chip, press-and-hold seal (0.9 s ring) → P.seal ceremony →
                 passport with 1 stamp → 去漫游 lands on roam › 漫游护照.
   onb-account   review-only demo of the deferred-login card.
   P.requireAccount(actionLabel, then) — Revolut-style "保存你的印章" card; resumes `then` after sign-in.
   P.resumePending() — call after the full login page succeeds to resume the action that asked for an account.
   Entry: ?onboard (P.start wrapper below) or the review panel (area 新手引导).
   Taps launch → first stamp: 开始 · 继续 · 使用 App 时允许 · hold the seal = 4. */
(function (P) {
  'use strict';
  const esc = P.esc; const I = P.icon;
  const MAP = 'assets/gameplay/map-9914601-dark.jpg';
  const phone = () => document.getElementById('phone');
  const reduce = () => (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches) || !!(phone() && phone().classList.contains('reduce-motion'));
  const en = () => P.lang && P.lang() === 'en';
  // Haptics (no UI sound, owner rule). Native: UIImpactFeedbackGenerator / .sensoryFeedback; web: vibrate where available.
  const buzz = (p) => { { try { (window.Proto && window.Proto.haptic ? window.Proto.haptic((Array.isArray(p) ? 'success' : (p >= 20 ? 'rigid' : p >= 12 ? 'medium' : 'light'))) : 0); } catch (_) { /* no haptics on web */ } } };

  /* first-run session state (prototype only) */
  const FR = P.data.firstRun = P.data.firstRun || { precise: true, grant: null, autoNext: false, district: null };
  const DISTRICTS = [
    { d: '徐汇', area: '衡复风貌区', g: '徐' }, { d: '黄浦', area: '外滩', g: '黄' }, { d: '静安', area: '张园', g: '静' },
    { d: '长宁', area: '新华路', g: '长' }, { d: '虹口', area: '北外滩', g: '虹' }, { d: '浦东', area: '陆家嘴', g: '浦' },
  ];
  const here = () => FR.district || DISTRICTS[0];

  const st = document.createElement('style');
  st.textContent = `
/* owner-1219f R1 · direction A 朱印: warm paper-black canvas, cinnabar seal, serif moment titles, no step-pill row */
.screen[data-page^="onb-"]{background:#15110D}
.onb-full,.screen[data-page^="onb-"] .onb-full{background:#15110D;color:#F2EBDF}
.screen[data-page^="onb-"] .onb-steps{display:none!important}
.screen[data-page^="onb-"] .onb-page{background:radial-gradient(120% 60% at 50% 0%,#2A1F17 0%,#15110D 62%)!important;color:#F2EBDF}
.screen[data-page^="onb-"] .onb-shade{background:linear-gradient(180deg,rgba(21,17,13,.55) 0%,rgba(21,17,13,0) 18%,rgba(21,17,13,0) 42%,rgba(21,17,13,.82) 66%,#15110D 86%)!important}
.screen[data-page^="onb-"] .onb-acts{background:linear-gradient(rgba(21,17,13,0),#15110D 28%)!important}
.screen[data-page^="onb-"] .onb-h1,.screen[data-page^="onb-"] .onb-h2{font-family:var(--a1-serif,serif);font-weight:900;letter-spacing:.5px}
.screen[data-page^="onb-"] .onb-sub{color:#D8CFC2;font-size:17px}
.screen[data-page^="onb-"] .btn.primary{background:#F2EBDF;color:#15110D}
.screen[data-page^="onb-"] .btn.secondary{background:rgba(242,235,223,.08);border:0;color:#F2EBDF}
.screen[data-page^="onb-"] .onb-why .ic.blue{background:rgba(184,40,31,.22);color:#FF6F61}
.screen[data-page^="onb-"] .onb-why em.rec{background:rgba(184,40,31,.24);color:#FF8A7F}
.screen[data-page^="onb-"] .onb-why span{font-size:15px;color:#B3A797}
.screen[data-page^="onb-"] .onb-why b{font-size:17px}
.screen[data-page^="onb-"] .onb-list{background:#231D17;border-radius:20px}
.screen[data-page^="onb-"] .onb-prev{background:#1E1813;box-shadow:inset 0 0 0 .5px rgba(242,235,223,.12)}
.screen[data-page^="onb-"] .onb-loc,.screen[data-page^="onb-"] .onb-city{background:rgba(35,29,23,.72)}
.screen[data-page^="onb-"] .onb-chips button{background:rgba(242,235,223,.1);color:#F2EBDF}
.screen[data-page^="onb-"] .onb-chips button.sel,.screen[data-page^="onb-"] .onb-chips button[aria-pressed="true"]{background:#F2EBDF;color:#15110D}
.onb-acct .onb-acct-badge .ink{background:#B8281F!important;color:#FFF3EA!important;font-family:var(--a1-serif,serif)!important}
.onb-full{position:absolute;left:0;right:0;top:0;min-height:100%;overflow:hidden;background:#0B0D12;color:#fff}
.onb-world{position:absolute;inset:0;isolation:isolate;overflow:hidden}
.onb-mapimg{position:absolute;inset:0;background:center 40%/cover no-repeat;filter:brightness(1.55) contrast(1.12) saturate(.9);z-index:0}
.onb-world.nomist::after{content:"";position:absolute;inset:0;z-index:2;background:radial-gradient(circle at 52% 40%,rgba(150,160,180,.35),rgba(120,130,150,.82) 40%)}
.onb-shade{position:absolute;inset:0;z-index:3;pointer-events:none;background:linear-gradient(180deg,rgba(11,13,18,.55) 0%,rgba(11,13,18,0) 18%,rgba(11,13,18,0) 42%,rgba(11,13,18,.82) 66%,#0B0D12 86%)}
.onb-me{position:absolute;z-index:3;width:16px;height:16px;margin:-8px 0 0 -8px;border-radius:50%;background:#fff;box-shadow:0 0 0 4px #0A84FF,0 2px 10px rgba(0,0,0,.5)}
.onb-me::after{content:"";position:absolute;inset:-14px;border-radius:50%;background:rgba(10,132,255,.28);animation:onbPulse 2.2s cubic-bezier(.2,.8,.2,1) infinite}
@keyframes onbPulse{0%{transform:scale(.4);opacity:1}100%{transform:scale(1.6);opacity:0}}
.onb-rise{animation:onbRise .8s var(--spring) both;animation-delay:calc(var(--i,0) * 70ms + 120ms)}
@keyframes onbRise{from{opacity:0;transform:translateY(22px)}to{opacity:1;transform:none}}
.onb-top{position:absolute;z-index:6;left:16px;right:16px;top:58px;height:44px;display:flex;align-items:center;justify-content:space-between}
.onb-steps{display:flex;gap:6px;position:absolute;left:50%;transform:translateX(-50%)}
.onb-steps i{width:22px;height:4px;border-radius:2px;background:rgba(255,255,255,.22);transition:background .3s}
.onb-steps i.on{background:#fff}
.onb-cta{height:52px;width:100%;font:600 17px var(--sys)}
.onb-acts{position:sticky;bottom:0;z-index:3;padding:14px 0 26px;margin:0 -20px -34px;padding-left:20px;padding-right:20px;background:linear-gradient(rgba(11,13,18,0),#0B0D12 28%)}
/* a new player has no active run: the island stays a plain pill during first run */
.phone:has(#stack>.screen[data-page^="onb-"]:last-child) .island{width:124px!important;height:36px!important;top:11px!important;border-radius:22px!important}
.phone:has(#stack>.screen[data-page^="onb-"]:last-child) .island>*{display:none!important}
.onb-fine{margin:12px 0 0;text-align:center;font-size:13px;color:rgba(255,255,255,.7)}
/* hero */
.onb-hero{height:100%}
.onb-signin{position:absolute;z-index:6;right:16px;top:58px;padding:0 16px;font:600 15px var(--sys)}
.onb-hero-c{position:absolute;z-index:5;left:24px;right:24px;bottom:42px}
.onb-brand{display:flex;align-items:center;gap:10px;margin-bottom:22px}
.onb-brand b{font:800 24px/1 var(--sysd);letter-spacing:2px}
.onb-brand span{font:700 13px/1 var(--cond,var(--sysd));letter-spacing:3px;color:rgba(255,255,255,.7);padding-top:6px}
.onb-city{display:inline-flex;align-items:center;gap:6px;height:30px;padding:0 12px;border-radius:16px;background:rgba(255,255,255,.12);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);font:600 13px var(--sys);margin-bottom:14px}
.onb-h1{font:800 40px/1.12 var(--sysd);letter-spacing:.5px;margin:0 0 12px}
.onb-sub{font:400 15px/1.5 var(--sys);color:rgba(255,255,255,.8);margin:0 0 28px}
/* location */
.onb-page{position:relative;z-index:1;padding:116px 20px 34px;min-height:100%;box-sizing:border-box;background:radial-gradient(120% 60% at 50% 0%,#1A2233 0%,#0B0D12 62%)}
.onb-h2{font:800 34px/1.18 var(--sysd);margin:0 0 10px}
.onb-page .onb-sub{margin-bottom:18px;font-size:15px}
/* AUDIT-5 P1-19: on onb-location the whole argument (incl. 始终 · 可选) fits above the sticky CTA at rest */
.screen[data-page="onb-location"] .onb-prev{height:150px!important}
.screen[data-page="onb-location"] .onb-why{gap:10px;margin:14px 0 18px}
.screen[data-page="onb-location"] .onb-list{margin-bottom:18px}
.screen[data-page="onb-location"] .onb-page{padding-bottom:64px}
.onb-review{margin-top:28px;padding-top:16px;border-top:.5px solid rgba(255,255,255,.1)}
.onb-review .row{display:flex;gap:8px;flex-wrap:wrap;margin-top:10px}
.onb-prev{position:relative;height:200px;border-radius:28px;overflow:hidden;isolation:isolate;background:#151820;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.12)}
.onb-prev .onb-me{width:12px;height:12px;margin:-6px 0 0 -6px;box-shadow:0 0 0 3px #0A84FF,0 2px 8px rgba(0,0,0,.5)}
.onb-prev .onb-me.walk{transition:left .08s linear,top .08s linear}
.onb-prev .onb-me::after{inset:-10px}
.onb-tag{position:absolute;z-index:4;left:12px;top:12px;height:28px;padding:0 11px;border-radius:12px;background:rgba(16,16,20,.66);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);display:inline-flex;align-items:center;gap:6px;font:600 12px var(--sys)}
.onb-tag.ok{color:#7FE0A0}
.onb-acc{position:absolute;z-index:3;width:150px;height:150px;margin:-75px 0 0 -75px;border-radius:50%;background:rgba(10,132,255,.16);box-shadow:inset 0 0 0 1.5px rgba(10,132,255,.55)}
.onb-why{margin:18px 0 22px;display:flex;flex-direction:column;gap:14px}
.onb-why>div{display:flex;gap:12px;align-items:flex-start}
.onb-why .ic{flex:0 0 36px;height:36px;border-radius:12px;display:grid;place-items:center;background:rgba(255,255,255,.08)}
.onb-why .ic.blue{background:rgba(10,132,255,.18);color:#5EA8FF}
.onb-why b{display:flex;align-items:center;gap:8px;font:600 15px var(--sysd);margin-bottom:3px}
.onb-why em{font:600 12px var(--sys);font-style:normal;padding:2px 8px;border-radius:8px;background:rgba(255,255,255,.12);color:rgba(255,255,255,.85)}
.onb-why em.rec{background:rgba(10,132,255,.22);color:#8EC2FF}
.onb-why span{font-size:13px;line-height:1.45;color:rgba(255,255,255,.72)}
.onb-list{list-style:none;margin:16px 0 22px;padding:14px 16px;border-radius:22px;background:rgba(255,255,255,.06);display:flex;flex-direction:column;gap:11px}
.onb-list li{display:flex;gap:10px;align-items:flex-start;font-size:15px;line-height:1.4}
.onb-list li i{flex:0 0 22px;height:22px;border-radius:12px;display:grid;place-items:center;margin-top:-1px}
.onb-list li.y i{background:rgba(48,209,88,.2);color:#5BE08A}
.onb-list li.n{color:rgba(255,255,255,.62)}
.onb-list li.n i{background:rgba(255,255,255,.1);color:rgba(255,255,255,.6)}
.onb-acts{display:flex;flex-direction:column;gap:10px}
.onb-ok{display:flex;align-items:center;gap:10px;padding:14px 16px;border-radius:16px;background:rgba(48,209,88,.12);margin:16px 0 22px;font:600 15px var(--sys)}
.onb-ok i{width:28px;height:28px;border-radius:12px;background:#30D158;color:#06210F;display:grid;place-items:center;flex:0 0 28px}
.onb-ok small{display:block;font:400 13px var(--sys);color:rgba(255,255,255,.7);margin-top:2px}
/* mock iOS system alert (native look on purpose) */
.onb-sys{position:absolute;inset:0;z-index:40;display:grid;place-items:center}
.onb-sys-dim{position:absolute;inset:0;background:rgba(0,0,0,.42);animation:onbFade .25s ease both}
.onb-sys-card{position:relative;width:300px;border-radius:34px;padding:22px 16px 16px;text-align:center;background:rgba(44,44,48,.82);backdrop-filter:blur(30px) saturate(180%);-webkit-backdrop-filter:blur(30px) saturate(180%);box-shadow:inset 0 .5px 0 rgba(255,255,255,.18),0 20px 60px rgba(0,0,0,.5);animation:onbAlert .42s cubic-bezier(.3,1.3,.5,1) both}
@keyframes onbAlert{from{opacity:0;transform:scale(1.12)}to{opacity:1;transform:none}}
@keyframes onbFade{from{opacity:0}}
.onb-sys-card>b{display:block;font:600 17px/1.3 var(--sysd);margin:0 6px 6px}
.onb-sys-card>p{margin:0 6px 14px;font:400 13px/1.4 var(--sys);color:rgba(255,255,255,.86)}
.onb-sys-map{position:relative;height:132px;border-radius:22px;overflow:hidden;background:center/cover no-repeat;margin-bottom:12px}
.onb-sys-map::before{content:"";position:absolute;inset:0;background:rgba(0,0,0,.08)}
.onb-sys-map .pin{position:absolute;left:50%;top:54%;width:14px;height:14px;margin:-7px 0 0 -7px;border-radius:50%;background:#0A84FF;box-shadow:0 0 0 3px #fff}
.onb-sys-map .area{position:absolute;left:50%;top:54%;width:112px;height:112px;margin:-56px 0 0 -56px;border-radius:50%;background:rgba(10,132,255,.22);box-shadow:inset 0 0 0 1.5px rgba(10,132,255,.7);opacity:0;transform:scale(.4);transition:opacity .25s,transform .45s var(--spring)}
.onb-sys-map.approx .area{opacity:1;transform:none}.onb-sys-map.approx .pin{opacity:0}
.onb-sys-precise{position:absolute;left:8px;top:8px;height:30px;padding:0 10px 0 8px;border:0;border-radius:16px;background:rgba(30,30,34,.78);backdrop-filter:blur(6px);-webkit-backdrop-filter:blur(6px);color:#fff;font:600 13px var(--sys);display:inline-flex;align-items:center;gap:5px;cursor:pointer}
.onb-sys-precise::before{content:"";width:0;height:0;border-left:5px solid transparent;border-right:5px solid transparent;border-bottom:10px solid #4DA3FF;transform:rotate(35deg)}
.onb-sys-precise[aria-pressed="false"]::before{border-bottom-color:rgba(255,255,255,.55)}
.onb-sys-precise::after{content:"";position:absolute;inset:-7px 0}
.onb-sys-btns{display:flex;flex-direction:column;gap:8px}
.onb-sys-btns button{height:48px;border:0;border-radius:22px;background:rgba(120,120,128,.26);color:#4DA3FF;font:400 17px var(--sys);cursor:pointer;transition:background .15s}
.onb-sys-btns button:active{background:rgba(120,120,128,.45)}
.onb-sys-btns button.b{font-weight:600}
/* stamp */
.onb-stamp{height:100%}
.onb-stamp-c{position:absolute;z-index:5;left:24px;right:24px;top:118px}
.onb-loc{display:inline-flex;align-items:center;gap:8px;min-height:36px;padding:4px 14px 4px 10px;border-radius:16px;background:rgba(16,16,20,.62);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);margin-bottom:16px}
.onb-loc b{font:600 15px var(--sys)}.onb-loc small{font-size:12px;color:rgba(255,255,255,.7)}
.onb-loc .dot{width:8px;height:8px;border-radius:4px;background:#30D158;box-shadow:0 0 0 3px rgba(48,209,88,.25)}
.onb-loc.approx .dot{background:#FFD60A;box-shadow:0 0 0 3px rgba(255,214,10,.25)}
.onb-loc.manual .dot{background:rgba(255,255,255,.6);box-shadow:none}
.onb-chips{display:flex;gap:8px;overflow-x:auto;margin:0 -24px 14px;padding:2px 24px;scrollbar-width:none}
.onb-chips::-webkit-scrollbar{display:none}
.onb-chips button{flex:0 0 auto;min-height:44px;padding:0 16px;border-radius:22px;border:0;background:rgba(255,255,255,.1);color:rgba(255,255,255,.85);font:600 13px var(--sys);cursor:pointer;transition:background .2s,color .2s,transform .2s var(--spring)}
.onb-chips button.sel{background:#F8F8F8;color:#0A0A0A}
.onb-chips button:active{transform:scale(.95)}
.onb-holdwrap{position:absolute;z-index:5;left:0;right:0;bottom:64px;display:flex;flex-direction:column;align-items:center;gap:16px}
.onb-hold{position:relative;width:176px;height:176px;border:0;border-radius:50%;padding:0;background:transparent;cursor:pointer;touch-action:none;-webkit-user-select:none;user-select:none;transition:transform .35s var(--spring)}
.onb-hold.holding{transform:scale(.94)}
.onb-hold svg.ring{position:absolute;inset:0;transform:rotate(-90deg)}
.onb-hold .arc{transition:stroke-dashoffset .45s var(--spring)}
.onb-hold.holding .arc{transition:none}
.onb-hold .face{position:absolute;inset:16px;border-radius:50%;background:rgba(239,230,210,.1);backdrop-filter:blur(6px);-webkit-backdrop-filter:blur(6px);box-shadow:inset 0 0 0 1.5px rgba(239,230,210,.35);display:grid;place-items:center}
.onb-hold .ghost{width:84px;height:84px;border-radius:18px 21px 16px 22px / 21px 16px 22px 18px;border:2.5px dashed rgba(200,16,46,.75);display:grid;place-items:center;color:rgba(239,230,210,.82);font:900 44px/1 "Songti SC","STSong","Noto Serif SC",serif;background:rgba(200,16,46,calc(var(--p,0) * .85));transition:background .1s}
.onb-hold-hint{font:600 15px var(--sys);color:rgba(255,255,255,.86);min-height:20px;display:flex;align-items:center;gap:8px}
.onb-hold-hint.nudge{animation:onbNudge .4s cubic-bezier(.3,1.4,.5,1)}
@keyframes onbNudge{0%,100%{transform:none}30%{transform:translateX(-5px)}60%{transform:translateX(4px)}}
/* done: passport with 1 stamp */
.onb-done{position:absolute;z-index:5;left:20px;right:20px;bottom:36px}
.onb-pass{position:relative;border-radius:22px;padding:16px 16px 14px;color:#2A1E14;background:#efe6d2;background-image:radial-gradient(rgba(120,90,50,.10) 1px,transparent 1.4px),radial-gradient(rgba(120,90,50,.07) 1px,transparent 1.2px);background-size:7px 7px,11px 11px;box-shadow:0 18px 50px rgba(0,0,0,.5);margin-bottom:22px;transform:rotate(-1.2deg)}
.onb-pass .hd{display:flex;justify-content:space-between;align-items:baseline;margin-bottom:12px}
.onb-pass .hd b{font:800 17px var(--sysd);letter-spacing:2px}
.onb-pass .hd span{font:600 12px var(--sys);color:rgba(42,30,20,.75);letter-spacing:1px}
.onb-pass .grid{display:grid;grid-template-columns:repeat(4,1fr);gap:8px}
.onb-pass .slot{aspect-ratio:1;border-radius:12px;border:1.5px dashed rgba(120,90,50,.35);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:2px;font:600 12px var(--sys);color:rgba(42,30,20,.55)}
.onb-pass .slot.got{border:0}
.onb-pass .ink{width:58px;height:58px;border-radius:12px 14px 11px 15px / 14px 11px 15px 12px;background:#C8102E;box-shadow:inset 0 0 0 3px #efe6d2,inset 0 0 0 5px #C8102E,inset 0 0 10px rgba(80,0,10,.45);display:grid;place-items:center;color:#efe6d2;font:900 28px/1 "Songti SC","STSong","Noto Serif SC",serif;transform:rotate(-4deg)}
.onb-pass .ink.land{animation:onbLand .62s cubic-bezier(.3,1.45,.5,1) both .15s}
@keyframes onbLand{from{opacity:0;transform:scale(1.7) rotate(-14deg)}to{opacity:1;transform:rotate(-4deg)}}
.onb-pass .ft{margin-top:12px;font:600 13px var(--sys);color:rgba(42,30,20,.8);display:flex;justify-content:space-between}
.onb-note{margin:14px 6px 0;text-align:center;font-size:13px;line-height:1.45;color:rgba(255,255,255,.72)}
/* deferred login card (Revolut style, in #asheet) */
.onb-acct .rv-p{margin-bottom:8px}
.onb-acct-badge{display:flex;justify-content:center;align-items:center;gap:10px;margin:6px 0 12px}
.onb-acct-badge .ink{width:46px;height:46px;border-radius:10px 12px 9px 13px / 12px 9px 13px 10px;background:#C8102E;box-shadow:inset 0 0 0 3px #2C2C2F,inset 0 0 0 5px #C8102E;display:grid;place-items:center;color:#efe6d2;font:900 24px/1 "Songti SC","STSong",serif;transform:rotate(-6deg)}
.onb-acct-badge small{font:600 13px var(--sys);color:var(--ink2);text-align:left;line-height:1.35}
.onb-acct .rv-btn{display:flex;align-items:center;justify-content:center;gap:8px}
.onb-acct .rv-btn.busy{pointer-events:none;opacity:.7}
.onb-acct .legal{margin:12px 4px 0;font-size:12px;color:var(--ink3,rgba(255,255,255,.6))}
/* reduced motion: no rise / pulse / overshoot — opacity only */
.phone.reduce-motion .onb-rise,.phone.reduce-motion .onb-sys-card,.phone.reduce-motion .onb-pass .ink.land{animation-name:onbFade!important}
.phone.reduce-motion .onb-me::after{animation:none;opacity:.5}
.phone.reduce-motion .onb-hold.holding{transform:none}
@media (prefers-reduced-motion:reduce){.onb-rise,.onb-sys-card,.onb-pass .ink.land{animation-name:onbFade!important}.onb-me::after{animation:none;opacity:.5}.onb-hold.holding{transform:none}.onb-hold .arc{transition:stroke-dashoffset .2s linear}}
`;
  document.head.appendChild(st);

  /* ---------- helpers ---------- */
  const ready = (root, sel, fn) => { const go = (n) => { const h = root.querySelector(sel); if (root.isConnected && h && h.clientWidth) { try { fn(h); } catch (e) { console.error(e); } } else if (n < 40) setTimeout(() => go(n + 1), 50); }; setTimeout(() => go(0), 0); };
  const hideDock = (root) => { const f = () => { if (root.isConnected) document.getElementById('tabbar').classList.add('hide'); }; requestAnimationFrame(f); setTimeout(f, 80); setTimeout(f, 450); };
  const mist = (host, opts) => { if (!P.mist) { host.classList.add('nomist'); return null; } return P.mist(host, Object.assign({ noRing: true }, opts || {})); };
  const steps = (n) => `<div class="onb-steps" role="img" aria-label="${en() ? `Step ${n} of 3` : `第 ${n} 步，共 3 步`}">${[1, 2, 3].map((k) => `<i class="${k <= n ? 'on' : ''}"></i>`).join('')}</div>`;
  const topBar = (n) => `<div class="onb-top"><button class="glass-btn" data-back aria-label="返回">${I('back', 21)}</button>${steps(n)}<span style="width:44px"></span></div>`;
  const world = (extra) => `<div class="onb-world" data-onb-world><i class="onb-mapimg" style="background-image:url(${MAP})"></i>${extra || ''}</div><div class="onb-shade"></div>`;
  const li = (ok, t) => `<li class="${ok ? 'y' : 'n'}"><i aria-hidden="true">${I(ok ? 'check' : 'xmark', 13)}</i><span><span class="sr-only" style="position:absolute;width:1px;height:1px;overflow:hidden;clip:rect(0 0 0 0)">${ok ? '可以：' : '暂时不行：'}</span>${t}</span></li>`;
  const ring = (r) => { // reveal a soft disc of fog around (x, y)
    if (!r.m) return; const { x, y, rad } = r; const n = Math.max(6, Math.round(rad / 9));
    for (let k = 0; k < n; k++) { const a = (k / n) * Math.PI * 2; r.m.reveal(x + Math.cos(a) * rad * 0.55, y + Math.sin(a) * rad * 0.55, r.instant); }
    r.m.reveal(x, y, true);
  };
  const smooth = (W, H, pts, steps0) => { const out = []; for (let s = 0; s < pts.length - 1; s++) { const [x0, y0] = pts[s], [x1, y1] = pts[s + 1]; for (let k = 0; k < steps0; k++) { const t = k / steps0; out.push([(x0 + (x1 - x0) * t) * W + Math.sin((s * steps0 + k) * 0.6) * 2.5, (y0 + (y1 - y0) * t) * H]); } } return out; };

  /* live preview: a dot walks a short path and the fog lifts behind it; loops while the page is on screen */
  function walkPreview(host, mode) {
    const W = host.clientWidth, H = host.clientHeight;
    const me = host.querySelector('.onb-me');
    const path = smooth(W, H, [[0.14, 0.8], [0.28, 0.64], [0.44, 0.6], [0.55, 0.44], [0.7, 0.38], [0.86, 0.22]], 11);
    if (mode === 'loc-denied') { mist(host); if (me) me.style.display = 'none'; return; }
    if (mode === 'loc-reduced') { // district-level: one big soft clearing, no street trail
      const m = mist(host, { radius: 64 }); const cx = W * 0.52, cy = H * 0.5;
      if (me) { me.style.left = cx + 'px'; me.style.top = cy + 'px'; }
      if (m) setTimeout(() => ring({ m, x: cx, y: cy, rad: 60, instant: reduce() }), reduce() ? 0 : 300);
      return;
    }
    if (reduce()) { // static: the walked path is already clear
      mist(host, { radius: 30, points: () => path });
      const [lx, ly] = path[path.length - 1]; if (me) { me.style.left = lx + 'px'; me.style.top = ly + 'px'; }
      return;
    }
    let m = null; let i = 0; let t = null;
    const loop = () => {
      if (!host.isConnected) { clearTimeout(t); return; }
      if (i === 0) { if (m) { m.stop(); m.canvas.remove(); } m = mist(host, { radius: 30, before: me }); if (!m) return; }
      const [x, y] = path[i]; if (me) { me.style.left = x + 'px'; me.style.top = y + 'px'; } m.reveal(x, y);
      i++; if (i >= path.length) { i = 0; t = setTimeout(loop, 1600); return; }
      t = setTimeout(loop, 80);
    };
    if (me) { me.classList.add('walk'); me.style.left = path[0][0] + 'px'; me.style.top = path[0][1] + 'px'; }
    t = setTimeout(loop, 450);
  }

  /* ---------- 1 · hero ---------- */
  P.page({
    id: 'onb-hero', title: '欢迎', area: '新手引导', route: null, nav: false, large: false, dockHide: true,
    states: ['normal'],
    render: () => `<div class="onb-full onb-hero">${world('<span class="onb-me" style="left:52%;top:38%"></span>')}
      <button class="glass-btn onb-signin" data-push="login">已有账号</button>
      <div class="onb-hero-c">
        <div class="onb-brand onb-rise" style="--i:0">${I('logo', 30)}<b translate="no">城瘾</b><span translate="no">CHEIN</span></div>
        <div class="onb-city onb-rise" style="--i:1">${I('pin', 14)}上海 · 316 格迷雾，一格都还没拨开</div>
        <h1 class="onb-h1 onb-rise" style="--i:2">你的城市，<br>还在雾里。</h1>
        <p class="onb-sub onb-rise" style="--i:3">走到哪里，就在哪里盖一枚印。</p>
        <div class="onb-rise" style="--i:4"><button class="btn primary onb-cta" data-push="onb-location">开始</button></div>
        <p class="onb-fine onb-rise" style="--i:5">不用注册，30 秒盖下第一枚印</p>
      </div></div>`,
    bind: (root) => { P.data.account = false; // first run = a new, unsigned player
      hideDock(root);
      FR.autoNext = false;
      ready(root, '[data-onb-world]', (host) => {
        const me = host.querySelector('.onb-me'); const W = host.clientWidth, H = host.clientHeight;
        const m = mist(host, { radius: 40, before: me });
        // a small promise: the fog thins right where you are, then the rest of the city waits
        if (m) setTimeout(() => ring({ m, x: W * 0.52, y: H * 0.38, rad: 44, instant: reduce() }), reduce() ? 0 : 1100);
      });
    },
  });

  /* ---------- 2 · location priming ---------- */
  const sysAlert = (mode) => {
    if (mode === 'loc-precise') {
      return `<div class="onb-sys" role="alertdialog" aria-modal="true" aria-label="“城瘾”想使用你的精确位置"><div class="onb-sys-dim"></div><div class="onb-sys-card">
        <b>“城瘾”想使用你的精确位置</b><p>到站打卡需要知道你已经走到了门口。仅在这次使用 App 期间有效。</p>
        <div class="onb-sys-btns"><button data-onb-perm="precise-once">允许一次</button><button data-onb-perm="precise-no">不允许</button></div></div></div>`;
    }
    return `<div class="onb-sys" role="alertdialog" aria-modal="true" aria-label="允许“城瘾”使用你的位置吗？"><div class="onb-sys-dim"></div><div class="onb-sys-card">
      <b>允许“城瘾”使用你的位置吗？</b><p>打开城瘾时，用于点亮你走过的街道，并在你到站时盖印。</p>
      <div class="onb-sys-map${FR.precise ? '' : ' approx'}" style="background-image:url(${MAP})"><button class="onb-sys-precise" data-onb-precise aria-pressed="${FR.precise}">${FR.precise ? '精确：开' : '精确：关'}</button><i class="area"></i><i class="pin"></i></div>
      <div class="onb-sys-btns"><button data-onb-perm="once">允许一次</button><button data-onb-perm="app" class="b">使用 App 时允许</button><button data-onb-perm="deny">不允许</button></div></div></div>`;
  };
  P.page({
    id: 'onb-location', title: '开启定位', area: '新手引导', route: null, nav: false, large: false, dockHide: true,
    states: ['normal', 'loc-alert', 'loc-allowed', 'loc-reduced', 'loc-precise', 'loc-denied'],
    render: ({ state: raw }) => {
      const state = raw === 'loc-precise' ? 'loc-reduced' : raw; // the precise ask sits over the reduced screen
      const prevMode = state === 'loc-denied' ? 'loc-denied' : state === 'loc-reduced' ? 'loc-reduced' : 'walk';
      const tag = state === 'loc-denied' ? `<span class="onb-tag">${I('lock', 13)}未开启定位</span>`
        : state === 'loc-reduced' ? `<span class="onb-tag">${I('pin', 13)}大致位置 · 约 1.6 公里范围</span>`
        : state === 'loc-allowed' ? `<span class="onb-tag ok">${I('check', 13)}定位已开启</span>`
        : `<span class="onb-tag">${I('sparkle', 13)}预览：边走边散的雾</span>`;
      const prev = `<div class="onb-prev onb-rise" style="--i:1" data-onb-prev data-mode="${prevMode}" role="img" aria-label="${state === 'loc-denied' ? '地图仍在雾中' : '预览：你走过的街道上，雾慢慢散开'}"><i class="onb-mapimg" style="background-image:url(${MAP})"></i>${state === 'loc-reduced' ? '<i class="onb-acc" style="left:52%;top:50%"></i>' : ''}<span class="onb-me"></span>${tag}</div>`;
      let body;
      if (state === 'loc-allowed') {
        const once = FR.grant === 'once';
        body = `<h1 class="onb-h2 onb-rise">雾，开始散了</h1><p class="onb-sub onb-rise" style="--i:1">在你站的地方，盖第一枚印。</p>${prev}
          <div class="onb-ok onb-rise" style="--i:2" role="status"><i aria-hidden="true">${I('check', 16)}</i><div>${once ? '已允许 · 仅这一次' : '已允许 · 使用 App 期间'}<small>${once ? '下次打开城瘾时，系统会再问你一次。' : '精确位置已开启，街道会沿着你的脚步亮起来。'}</small></div></div>
          <div class="onb-acts onb-rise" style="--i:3"><button class="btn primary onb-cta" data-push="onb-stamp">盖第一枚印</button></div>`;
      } else if (state === 'loc-reduced') {
        body = `<h1 class="onb-h2 onb-rise">你开启的是大致位置</h1><p class="onb-sub onb-rise" style="--i:1">照样能玩，少数玩法要精确位置。</p>${prev}
          <ul class="onb-list onb-rise" style="--i:2">${li(true, '盖下你所在街区的印章')}${li(true, '按街区粗略点亮迷雾')}${li(true, '浏览附近的主题和活动')}${li(false, '沿着你走过的街道点亮迷雾')}${li(false, '到站打卡（要知道你走到了门口）')}</ul>
          <div class="onb-acts onb-rise" style="--i:3"><button class="btn primary onb-cta" data-state="loc-precise">打开精确位置</button><button class="btn secondary" data-push="onb-stamp" data-pstate="stamp-approx">先用大致位置继续</button></div>`;
      } else if (state === 'loc-denied') {
        body = `<h1 class="onb-h2 onb-rise">不开定位，也能玩</h1><p class="onb-sub onb-rise" style="--i:1">随时可在设置里打开。</p>${prev}
          <ul class="onb-list onb-rise" style="--i:2">${li(true, '选一座城市，在地图上自由漫游')}${li(true, '浏览主题、活动和俱乐部')}${li(true, '选你现在所在的区，盖一枚起点印')}${li(false, '边走边点亮迷雾、到站打卡')}</ul>
          <div class="onb-acts onb-rise" style="--i:3"><button class="btn primary onb-cta" data-push="onb-stamp" data-pstate="stamp-manual">选择所在区域</button><button class="btn secondary" data-onb-settings>去设置开启</button></div>`;
      } else {
        body = `<h1 class="onb-h2 onb-rise">让雾跟着你散开</h1><p class="onb-sub onb-rise" style="--i:1">用来点亮你走过的街道。</p>${prev}
          <div class="onb-why onb-rise" style="--i:2">
            <div><span class="ic blue" aria-hidden="true">${I('pin', 18)}</span><div><b>使用 App 期间<em class="rec">推荐</em></b><span>点亮街道、到站盖印</span></div></div>
            <div><span class="ic" aria-hidden="true">${I('route', 18)}</span><div><b>始终<em>可选</em></b><span>开启后台漫游记录时才问</span></div></div>
            <div><span class="ic" aria-hidden="true">${I('lock', 18)}</span><div><b>只用来玩</b><span>不出售、不做广告</span></div></div>
          </div>
          <div class="onb-acts onb-rise" style="--i:3"><button class="btn primary onb-cta" data-state="loc-alert">继续</button><button class="btn secondary" data-state="loc-denied">先不开定位</button></div>`;
      }
      return `<div class="onb-page">${topBar(2)}${body}</div>${raw === 'loc-alert' || raw === 'loc-precise' ? sysAlert(raw) : ''}`;
    },
    bind: (root, ctx) => {
      hideDock(root);
      const modal = ctx.state === 'loc-alert' || ctx.state === 'loc-precise';
      if (modal) { root.style.overflow = 'hidden'; requestAnimationFrame(() => { root.scrollTop = 0; const b = root.querySelector('.onb-sys-btns button.b, .onb-sys-btns button'); if (b) b.focus({ preventScroll: true }); }); }
      ready(root, '[data-onb-prev]', (host) => walkPreview(host, host.dataset.mode));
      root.addEventListener('click', (e) => {
        const pr = e.target.closest('[data-onb-precise]');
        if (pr) { // the 精确 toggle on the system alert
          FR.precise = !FR.precise; buzz(6);
          pr.setAttribute('aria-pressed', String(FR.precise)); pr.textContent = FR.precise ? '精确：开' : '精确：关';
          pr.closest('.onb-sys-map').classList.toggle('approx', !FR.precise);
          return;
        }
        const pb = e.target.closest('[data-onb-perm]');
        if (pb) {
          const k = pb.dataset.onbPerm; buzz(10);
          if (k === 'deny' || k === 'precise-no') { FR.grant = k === 'deny' ? 'denied' : FR.grant; P.nav.setState(k === 'deny' ? 'loc-denied' : 'loc-reduced'); return; }
          if (k === 'precise-once') FR.precise = true;
          FR.grant = k === 'app' ? 'app' : k === 'once' ? 'once' : FR.grant || 'app';
          FR.autoNext = true;
          P.nav.setState(FR.precise ? 'loc-allowed' : 'loc-reduced');
          return;
        }
        if (e.target.closest('[data-onb-settings]')) P.toast('将打开「设置 › 城瘾 › 位置」');
      });
      // after a real grant, move on by itself — the 4th tap is the stamp, not another 继续
      if (ctx.state === 'loc-allowed' && FR.autoNext) {
        FR.autoNext = false;
        setTimeout(() => { const top = document.querySelector('#stack > .screen:last-child'); if (top === root || (top && top.dataset.page === 'onb-location' && root.isConnected)) P.nav.push('onb-stamp'); }, reduce() ? 900 : 1300);
      }
    },
  });

  /* ---------- 3 · first stamp ---------- */
  function bindHold(btn, onDone) {
    const arc = btn.querySelector('.arc'); const hint = btn.parentElement.querySelector('.onb-hold-hint');
    const DUR = 900; let t0 = 0; let raf = 0; let done = false; let p = 0;
    const set = (v) => { p = v; arc.style.strokeDashoffset = String(100 - v * 100); btn.style.setProperty('--p', String(v)); };
    const fire = () => { if (done) return; done = true; btn.classList.remove('holding'); set(1); buzz([14, 24, 18]); /* haptic: .success */ onDone(); };
    const tick = () => { const v = Math.min(1, (performance.now() - t0) / DUR); set(v); if (v < 1) raf = requestAnimationFrame(tick); else fire(); };
    btn.addEventListener('pointerdown', (e) => {
      if (done) return; e.preventDefault(); try { btn.setPointerCapture(e.pointerId); } catch (_) { /* ok */ }
      t0 = performance.now(); btn.classList.add('holding'); buzz(8); /* haptic: .impact(.light) on press, ring fills */
      raf = requestAnimationFrame(tick);
    });
    const stop = () => {
      if (done || !btn.classList.contains('holding')) return;
      cancelAnimationFrame(raf); btn.classList.remove('holding');
      if (p > 0.04) { hint.textContent = en() ? 'Hold a little longer' : '再按久一点'; hint.classList.remove('nudge'); void hint.offsetWidth; hint.classList.add('nudge'); }
      set(0); // ring springs back (CSS transition on stroke-dashoffset)
    };
    ['pointerup', 'pointercancel', 'lostpointercapture'].forEach((ev) => btn.addEventListener(ev, stop));
    // keyboard / VoiceOver activation (click with no pointer) stamps directly — holding is not required for assistive tech
    btn.addEventListener('click', (e) => { if (e.detail === 0) fire(); });
    btn.addEventListener('contextmenu', (e) => e.preventDefault());
  }
  P.page({
    id: 'onb-stamp', title: '第一枚印', area: '新手引导', route: null, nav: false, large: false, dockHide: true,
    states: ['normal', 'stamp-approx', 'stamp-manual', 'stamp-done'],
    render: ({ state }) => {
      const d = here();
      if (state === 'stamp-done') {
        const rest = ['黄浦', '静安', '长宁', '虹口', '普陀', '杨浦', '浦东'].filter((x) => x !== d.d).slice(0, 7);
        return `<div class="onb-full onb-stamp">${world()}
          <div class="onb-done">
            <div class="onb-pass onb-rise" role="img" aria-label="${en() ? `Roam passport: 1 stamp, ${P.t ? P.t(d.d) : d.d}` : `漫游护照：1 枚印章，${d.d}`}">
              <div class="hd"><b>漫游护照</b><span translate="no">SHANGHAI · No.0001</span></div>
              <div class="grid"><div class="slot got"><div class="ink land" translate="no">${esc(d.g)}</div></div>${rest.map((x) => `<div class="slot">${esc(x)}</div>`).join('')}</div>
              <div class="ft"><span>1 枚印章</span><span>上海 1 / 16 区</span></div>
            </div>
            <h1 class="onb-h2 onb-rise" style="--i:1">第一枚，盖好了。</h1>
            <p class="onb-sub onb-rise" style="--i:2;margin-bottom:22px">${en() ? `A little of ${P.t ? P.t(d.d) : d.d}'s fog has lifted.` : `${esc(d.d)}的雾散开了一小块。`}</p>
            <div class="onb-rise" style="--i:3;display:flex;flex-direction:column;gap:10px"><button class="btn primary onb-cta" data-tab="roam" data-onb-finish>去漫游</button><button class="btn secondary" data-push="onb-account">保存到账号</button></div>
            <p class="onb-note onb-rise" style="--i:4">印章先存在这台手机上。稍后注册也可以，换手机不会丢。</p>
          </div></div>`;
      }
      const loc = state === 'stamp-manual' ? `<div class="onb-loc manual"><span class="dot"></span><b>${esc(d.d)} · ${esc(d.area)}</b><small>手动选择</small></div>
          <div class="onb-chips" role="radiogroup" aria-label="选择你现在所在的区">${DISTRICTS.map((x) => `<button role="radio" aria-checked="${x.d === d.d}" class="${x.d === d.d ? 'sel' : ''}" data-onb-dist="${x.d}">${esc(x.d)}</button>`).join('')}</div>`
        : state === 'stamp-approx' ? `<div class="onb-loc approx"><span class="dot"></span><b>${en() ? `Near ${esc(P.t ? P.t(d.d) : d.d)}` : `${esc(d.d)}区附近`}</b><small>大致位置 · 约 1.6 公里</small></div>`
        : `<div class="onb-loc"><span class="dot"></span><b>${esc(d.d)} · ${esc(d.area)}</b><small>精确定位 · ±12 米</small></div>`;
      const title = state === 'stamp-manual' ? '从这里开始，<br>盖下第一枚印' : '在你站的地方，<br>盖下第一枚印';
      const sub = state === 'stamp-manual' ? '这是一枚起点印，不需要定位。开启定位后，走过的街道会自己亮起来。'
        : state === 'stamp-approx' ? '大致位置就够了：这一枚属于你所在的整个街区。'
        : '不用走路。这一枚，属于你此刻所在的街区。';
      const label = en() ? `Hold to stamp: ${P.t ? P.t(d.d) : d.d}` : `按住盖印：${d.d}`;
      return `<div class="onb-full onb-stamp">${world(state === 'stamp-manual' ? '' : '<span class="onb-me" style="left:50%;top:69%"></span>')}${topBar(3)}
        <div class="onb-stamp-c"><div class="onb-rise">${loc}</div><h1 class="onb-h2 onb-rise" style="--i:1">${title}</h1><p class="onb-sub onb-rise" style="--i:2;font-size:15px">${sub}</p></div>
        <div class="onb-holdwrap onb-rise" style="--i:3">
          <button class="onb-hold" data-onb-hold aria-label="${esc(label)}"><svg class="ring" viewBox="0 0 100 100" aria-hidden="true"><circle cx="50" cy="50" r="47" fill="none" stroke="rgba(255,255,255,.16)" stroke-width="3"/><circle class="arc" cx="50" cy="50" r="47" fill="none" stroke="#C8102E" stroke-width="4" stroke-linecap="round" pathLength="100" stroke-dasharray="100" stroke-dashoffset="100"/></svg><span class="face"><span class="ghost" translate="no">${esc(d.g)}</span></span></button>
          <span class="onb-hold-hint" aria-hidden="true">按住 1 秒，盖下这一枚</span>
        </div></div>`;
    },
    bind: (root, ctx) => {
      hideDock(root);
      let m = null; let W = 0; let H = 0;
      ready(root, '[data-onb-world]', (host) => {
        W = host.clientWidth; H = host.clientHeight;
        const me = host.querySelector('.onb-me');
        if (ctx.state === 'stamp-done') { m = mist(host, { radius: 52 }); if (m) ring({ m, x: W * 0.5, y: H * 0.3, rad: 120, instant: true }); return; }
        m = mist(host, { radius: ctx.state === 'stamp-approx' ? 60 : 42, before: me || undefined });
        if (m && ctx.state !== 'stamp-manual') setTimeout(() => ring({ m, x: W * 0.5, y: H * 0.69, rad: ctx.state === 'stamp-approx' ? 70 : 46, instant: reduce() }), reduce() ? 0 : 500);
      });
      root.addEventListener('click', (e) => {
        const c = e.target.closest('[data-onb-dist]'); if (!c) return;
        FR.district = DISTRICTS.find((x) => x.d === c.dataset.onbDist) || DISTRICTS[0]; buzz(6); /* haptic: .selection */
        root.querySelectorAll('[data-onb-dist]').forEach((b) => { const on = b === c; b.classList.toggle('sel', on); b.setAttribute('aria-checked', String(on)); });
        const d = here(); const lb = root.querySelector('.onb-loc b'); if (lb) lb.textContent = `${d.d} · ${d.area}`;
        const g = root.querySelector('.onb-hold .ghost'); if (g) g.textContent = d.g;
        const hb = root.querySelector('[data-onb-hold]'); if (hb) hb.setAttribute('aria-label', en() ? `Hold to stamp: ${P.t ? P.t(d.d) : d.d}` : `按住盖印：${d.d}`);
      });
      const hold = root.querySelector('[data-onb-hold]');
      if (hold) bindHold(hold, () => {
        const d = here();
        // the fog bursts open around the seal, then the shared 落印 ceremony plays
        if (m && W) ring({ m, x: W * 0.5, y: H * 0.69, rad: 110, instant: false });
        P.data.sealCount = 0; // a new player: the ceremony's chip reads "漫游护照 1 枚"
        const sub = ctx.state === 'stamp-manual' ? `${d.d} · 起点印` : `${d.d} · ${d.area}`;
        const go = () => { if (root.isConnected) P.nav.setState('stamp-done'); };
        if (P.seal) setTimeout(() => P.seal({ glyph: d.g, title: '第一枚印', sub, label: '城瘾' }).then(go), reduce() ? 0 : 160);
        else setTimeout(go, 400);
      });
      const fin = root.querySelector('[data-onb-finish]');
      if (fin) fin.addEventListener('click', () => {
        // runs before the global data-tab handler: the passport now belongs to a brand-new player with 1 stamp
        const PP = P.roamPassportData; if (PP) { PP.stamps = 1; PP.summary = { trips: 0, shops: 0, days: 1, distanceM: 0 }; }
        P.data.sealCount = Math.max(1, P.data.sealCount || 0);
        P.data.firstRun.done = true;
        setTimeout(() => { const b = [...document.querySelectorAll('.screen[data-page="roam"] [data-seg] button')].find((x) => /漫游护照|Passport/i.test(x.textContent)); if (b) b.click(); }, 380);
      });
    },
  });

  /* ---------- 4 · deferred login ---------- */
  let pending = null;
  P.resumePending = function () { const f = pending; pending = null; if (typeof f === 'function') setTimeout(f, 280); };
  P.requireAccount = function (actionLabel, then) {
    if (P.data.account) { if (typeof then === 'function') then(); return; }
    pending = then || null;
    const as = document.getElementById('asheet'); const scrim = document.getElementById('scrim');
    const d = here(); const n = Math.max(1, P.data.sealCount || 1);
    const label = actionLabel || '保存印章';
    const msg = en()
      ? `Sign in to ${P.t ? P.t(label) : label}; your stamps move to your account.`
      : `登录后接着${label}，印章存进账号。`;
    const badge = en() ? `${n} stamp${n > 1 ? 's' : ''} on this phone<br>Not backed up yet` : `这台手机上有 ${n} 枚印章<br>还没有备份`;
    as.innerHTML = `<div class="rv-card onb-acct" role="dialog" aria-modal="true" aria-labelledby="onb-acct-t"><span class="rv-grab"></span>
      <div class="onb-acct-badge"><span class="ink" translate="no" aria-hidden="true">${esc(d.g)}</span><small>${badge}</small></div>
      <b class="rv-t" id="onb-acct-t">保存你的印章</b><p class="rv-p">${esc(msg)}</p>
      <p class="legal-pin">继续即表示同意城瘾的 <button class="link" data-push="legal">用户协议</button> 和 <button class="link" data-push="legal">隐私政策</button></p>
      <div class="rv-acts"><button class="rv-btn pri" data-onb-acct="apple"><svg width="17" height="17" viewBox="0 0 24 24" aria-hidden="true"><path fill="currentColor" d="M16.4 12.6c0-2.6 2.1-3.8 2.2-3.9-1.2-1.8-3.1-2-3.7-2-1.6-.2-3.1.9-3.9.9-.8 0-2-.9-3.4-.9-1.7 0-3.3 1-4.2 2.6-1.8 3.1-.5 7.7 1.3 10.2.9 1.2 1.9 2.6 3.2 2.6 1.3-.1 1.8-.8 3.3-.8 1.6 0 2 .8 3.4.8 1.4 0 2.3-1.3 3.1-2.5 1-1.4 1.4-2.8 1.4-2.9 0 0-2.7-1-2.7-4.1zM13.9 5c.7-.9 1.2-2 1-3.2-1 0-2.3.7-3 1.6-.7.8-1.3 2-1.1 3.1 1.2.1 2.3-.6 3.1-1.5z"/></svg>通过 Apple 继续</button>
        <button class="rv-btn sec" data-onb-acct="wechat">微信登录</button><button class="rv-btn sec" data-onb-acct="phone">手机号登录</button><button class="rv-btn sec" data-close>以后再说</button></div></div>`;
    scrim.classList.add('on'); requestAnimationFrame(() => as.classList.add('on'));
    buzz(6);
  };
  document.addEventListener('click', (e) => {
    const b = e.target.closest('[data-onb-acct]'); if (!b) return;
    e.stopPropagation();
    const k = b.dataset.onbAcct;
    if (k === 'phone') { P.closeOverlays(); setTimeout(() => P.nav.push('login'), 250); return; } // login page should call P.resumePending() on success
    b.classList.add('busy'); b.setAttribute('aria-busy', 'true');
    setTimeout(() => {
      P.data.account = true; P.closeOverlays(); buzz([10, 30, 14]); /* haptic: .success */
      P.toast(k === 'apple' ? '已通过 Apple 登录 · 印章已保存' : '已通过微信登录 · 印章已保存');
      P.resumePending();
    }, 900);
  }, true);

  /* review-only page: shows the deferred-login card for each trigger */
  const DEMO = { save: '保存印章', post: '发布帖文', buy: '购买门票' };
  P.page({
    id: 'onb-account', title: '延迟登录', area: '新手引导', route: null, dockHide: true,
    states: ['normal', 'acct-save', 'acct-post', 'acct-buy'],
    nav: { title: '' },
    // AUDIT-5 P1-19: the normal state is the player moment itself (save your first stamp) and opens straight on the account sheet;
    // the other two triggers stay reachable as a small secondary review row
    render: () => `<div class="onb-page" style="padding-top:12px;background:none"><h1 class="onb-h2">保存你的印章</h1><p class="onb-sub">登录后存进账号，换手机不丢。</p>
      <div class="onb-acts" style="position:static;margin:18px 0 0;padding:0;background:none"><button class="btn primary onb-cta" data-onb-demo="save">登录并保存</button><button class="btn secondary" data-back>以后再说</button></div>
      <div class="onb-review"><div class="tiny muted">审阅：其他需要登录的时刻</div><div class="row">${Object.entries(DEMO).filter(([k]) => k !== 'save').map(([k, t]) => `<button class="btn small secondary" data-onb-demo="${k}">${t}</button>`).join('')}</div></div></div>`,
    bind: (root, ctx) => {
      const open = (k) => { P.data.account = false; P.data.sealCount = Math.max(1, P.data.sealCount || 1); P.requireAccount(DEMO[k], () => P.toast(k === 'save' ? '印章已保存到账号' : k === 'post' ? '帖文已发布' : '已进入下单')); };
      root.addEventListener('click', (e) => { const b = e.target.closest('[data-onb-demo]'); if (b) open(b.dataset.onbDemo); });
      const k0 = ctx.state === 'normal' ? 'save' : String(ctx.state).replace('acct-', ''); if (DEMO[k0]) setTimeout(() => { if (root.isConnected) open(k0); }, 450);
    },
  });

  /* ---------- entry + review panel ---------- */
  P.stateNames = P.stateNames || {};
  const NAMES = { 'loc-alert': '系统定位弹窗', 'loc-allowed': '已允许定位', 'loc-reduced': '大致位置', 'loc-precise': '请求精确位置', 'loc-denied': '已拒绝定位', 'stamp-approx': '大致位置盖印', 'stamp-manual': '手动选择区域', 'stamp-done': '护照 · 1 枚印', 'acct-save': '保存时', 'acct-post': '发帖时', 'acct-buy': '购买时' };
  Object.keys(NAMES).forEach((k) => { if (!P.stateNames[k]) P.stateNames[k] = NAMES[k]; });
  const s0 = P.start;
  P.start = function () {
    const r = s0.apply(this, arguments);
    if (/[?&]onboard\b/.test(location.search)) setTimeout(() => P.nav.push('onb-hero'), 300);
    return r;
  };
})(window.Proto);
