/* studio · H6 (wave-1224) — shared kit for 主题工作室 site / route pages:
   studio-route-survey · studio-site-binding · studio-place-search · studio-site-view.
   Functions, fields and states follow App/StudioRouteSurvey(+Map, +Record).swift, StudioSiteBindingSurvey.swift,
   StudioSiteBindingView.swift and StudioSiteView.swift on feature/questify-city-play-1220. All sample content is
   invented (fictional stations, neutral clues); nothing is taken from story files. Scoped classes: .st6-*. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const I = (n, s) => P.icon(n, s || 18);
  const S6 = (P.st6 = P.st6 || {});

  Object.assign(P.stateNames, {
    'location-denied': '定位未授权', walking: '实走采样中', 'in-range': '±20% 内', 'over-target': '超出 ±20%',
    conflict: '时段冲突', hazard: '天气危险', stale: '已到复核期', saved: '已保存',
    candidate: '候选待核验', verified: '已核验', closed: '今日闭场', disabled: '已停用', 'archive-only': '仅查档',
    survey: '申请实地勘验', 'version-conflict': '站点版本有变', idle: '未输入', 'too-short': '少于两个字',
    blocked: '含个人信息', confirm: '确认地点', field: '现场观察', archive: '查档', mismatch: '和记录不符',
    solved: '线索已核对', searching: '搜索中', 'map-failed': '地图不可用', incomplete: '场景未补齐',
  });
  Object.assign(P.icons, {
    'st6-walk': '<circle cx="13" cy="4.2" r="2" fill="currentColor"/><path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="m9.5 21 2-6.5L14 17v4M8 11.5l2.5-3.5 3 .5 2 3.5 2.5 1M11.5 14.5l1-5.5"/>',
    'st6-doc': '<path fill="currentColor" d="M6 2.5h8l4.5 4.5v13a1.5 1.5 0 0 1-1.5 1.5H6A1.5 1.5 0 0 1 4.5 20V4A1.5 1.5 0 0 1 6 2.5m7.5 1.8V8h3.7zM8 12v1.6h8V12zm0 3.6v1.6h6v-1.6z"/>',
    'st6-eye': '<path fill="none" stroke="currentColor" stroke-width="1.9" d="M2.5 12S6 5.5 12 5.5 21.5 12 21.5 12 18 18.5 12 18.5 2.5 12 2.5 12z"/><circle cx="12" cy="12" r="3" fill="currentColor"/>',
    'st6-exit': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="M10 4H5.5A1.5 1.5 0 0 0 4 5.5v13A1.5 1.5 0 0 0 5.5 20H10M15 8l4 4-4 4M19 12H9"/>',
    'st6-timer': '<circle cx="12" cy="13" r="7.5" fill="none" stroke="currentColor" stroke-width="2"/><path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M12 9.5V13l2.5 2M9.5 2.5h5"/>',
    'st6-locoff': '<path fill="currentColor" d="M20.5 3.5 3.5 10.6l7 2.1 2.1 7z" opacity=".45"/><path stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M4 4l16 16"/>',
    'st6-ret': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="M9 14 4 9l5-5M4 9h10.5a5.5 5.5 0 0 1 0 11H11"/>',
  });

  /* ---------------- styles ---------------- */
  if (!document.getElementById('st6-style')) {
    const st = document.createElement('style');
    st.id = 'st6-style';
    st.textContent = `
.st6{padding-bottom:40px}
.st6 *{box-sizing:border-box}
.st6-pad{padding:0 16px}
.st6-gap{display:flex;flex-direction:column;gap:12px}
.st6-h{margin:24px 16px 8px;font:600 13px var(--sys);color:var(--ink2);display:flex;justify-content:space-between;align-items:center}
.st6-h button{border:0;background:none;color:var(--link);font:500 13px var(--sys);cursor:pointer;padding:0}
.st6-card{margin:0 16px;padding:16px;border-radius:20px;background:var(--elev)}
.st6-press{transition:transform .22s var(--spring)}.st6-press:active{transform:scale(.96)}
.st6-pill{display:inline-flex;align-items:center;gap:5px;height:24px;padding:0 10px;border-radius:12px;font:600 12px/1 var(--sys);white-space:nowrap;background:var(--raised);color:var(--ink)}
.st6-pill i{width:6px;height:6px;border-radius:50%;background:currentColor}
.st6-pill.ok{background:rgba(48,209,88,.16);color:#5BE584}.st6-pill.warn{background:rgba(255,159,10,.16);color:#FFB340}
.st6-pill.bad{background:rgba(255,69,58,.16);color:#FF6961}.st6-pill.info{background:rgba(100,168,255,.16);color:#8CBDFF}
.st6-pill.mute{color:var(--ink2)}
.st6-row{display:flex;align-items:center;gap:12px;padding:12px 16px;min-height:56px;cursor:pointer;position:relative;width:100%;border:0;background:none;color:inherit;font:inherit;text-align:left}
.st6-row+.st6-row::before{content:"";position:absolute;top:0;left:60px;right:0;border-top:.5px solid var(--line)}
.st6-row:active{background:rgba(255,255,255,.05)}
.st6-row .no{width:32px;height:32px;border-radius:50%;display:grid;place-items:center;flex:0 0 auto;font:700 14px var(--sysd);background:var(--raised);color:var(--ink)}
.st6-row .no.fd{background:#F2EBDF;color:#15110D}.st6-row .no.leg{background:none;color:var(--ink3)}
.st6-row .tx{flex:1;min-width:0}.st6-row .tx b{display:block;font:500 16px/1.3 var(--sys);color:var(--ink)}
.st6-row .tx span{display:block;margin-top:2px;font:400 13px/1.35 var(--sys);color:var(--ink3)}
.st6-row .rt{display:flex;flex-direction:column;align-items:flex-end;gap:4px;flex:0 0 auto}
.st6-row .chev{opacity:.45;flex:0 0 auto}
.st6-list{margin:0 16px;border-radius:20px;background:var(--elev);overflow:hidden}
.st6-list.rise>*{animation:st6rise .45s var(--spring) both}
.st6-list.rise>*:nth-child(2){animation-delay:.04s}.st6-list.rise>*:nth-child(3){animation-delay:.08s}.st6-list.rise>*:nth-child(4){animation-delay:.12s}.st6-list.rise>*:nth-child(5){animation-delay:.16s}.st6-list.rise>*:nth-child(n+6){animation-delay:.2s}
@keyframes st6rise{from{opacity:0;transform:translateY(10px)}}
.st6-kv{display:grid;grid-template-columns:repeat(3,1fr);margin-top:14px}
.st6-kv div+div{box-shadow:inset .5px 0 0 var(--line);padding-left:14px}
.st6-kv b{display:block;font:700 22px/1.1 var(--sysd);font-variant-numeric:tabular-nums;color:var(--ink)}
.st6-kv span{display:block;margin-top:3px;font:400 12px var(--sys);color:var(--ink3)}
.st6-band{position:relative;height:28px;margin-top:16px}
.st6-band .tr{position:absolute;left:0;right:0;top:11px;height:6px;border-radius:3px;background:var(--raised)}
.st6-band .ok{position:absolute;top:11px;height:6px;background:rgba(48,209,88,.45);border-radius:3px}
.st6-band .tg{position:absolute;top:6px;width:2px;height:16px;margin-left:-1px;background:var(--ink2);border-radius:1px}
.st6-band .mk{position:absolute;top:4px;width:20px;height:20px;margin-left:-10px;border-radius:50%;background:#F2EBDF;border:3px solid var(--elev);transition:left .6s var(--spring)}
.st6-band .mk.warn{background:#FFB340}
.st6-band-l{display:flex;justify-content:space-between;font:400 11px var(--sys);color:var(--ink3);font-variant-numeric:tabular-nums}
.st6-disc{margin-top:12px;border-top:.5px solid var(--line)}
.st6-disc>button{display:flex;align-items:center;justify-content:space-between;width:100%;padding:12px 0 0;border:0;background:none;color:var(--ink);font:500 15px var(--sys);cursor:pointer}
.st6-disc>button svg{transition:transform .3s var(--spring)}.st6-disc.on>button svg{transform:rotate(90deg)}
.st6-disc .bd{display:none;padding-top:8px}.st6-disc.on .bd{display:block;animation:st6rise .35s var(--spring) both}
.st6-disc li{list-style:none;padding:6px 0;font:400 13px/1.4 var(--sys);color:var(--ink2);display:flex;gap:8px}
.st6-disc li i{width:6px;height:6px;border-radius:50%;margin-top:6px;flex:0 0 auto;background:var(--ink3)}
.st6-disc li.r i{background:#FF6961}.st6-disc li.p i{background:#FFB340}
.st6-disc ul{margin:0;padding:0}
.st6-banner{display:flex;align-items:center;gap:10px;margin:0 16px 12px;padding:12px 14px;border-radius:18px;background:var(--elev);font:400 13px/1.35 var(--sys);color:var(--ink)}
.st6-banner .tx{flex:1;min-width:0}
.st6-banner.warn{background:rgba(255,159,10,.12)}.st6-banner.bad{background:rgba(255,69,58,.12)}.st6-banner.ok{background:rgba(48,209,88,.12)}
.st6-banner button{border:0;border-radius:14px;height:28px;padding:0 12px;background:var(--raised);color:var(--ink);font:600 13px var(--sys);cursor:pointer;flex:0 0 auto}
.st6-btns{display:flex;gap:10px;margin:16px 16px 0}
.st6-btn{flex:1;height:50px;border:0;border-radius:25px;font:600 16px var(--sys);display:inline-flex;align-items:center;justify-content:center;gap:6px;cursor:pointer;background:var(--raised);color:var(--ink);transition:transform .22s var(--spring),opacity .2s}
.st6-btn:active{transform:scale(.96)}.st6-btn.pri{background:#F2EBDF;color:#15110D}
.st6-btn[disabled]{opacity:.4;pointer-events:none}.st6-btn.sm{flex:0 0 auto;height:34px;padding:0 14px;font-size:14px;border-radius:17px}
.st6-btn.busy{pointer-events:none}.st6-btn.busy::after{content:"";width:16px;height:16px;border-radius:50%;border:2px solid currentColor;border-right-color:transparent;animation:spin .8s linear infinite}
/* map */
.st6-map{position:relative;height:250px;margin:0 16px;border-radius:22px;overflow:hidden;background:#16181d}
.st6-map.tall{height:330px;margin:0;border-radius:0}
.st6-map>svg{position:absolute;inset:0;width:100%;height:100%}
.st6-map .rt{fill:none;stroke:#0A84FF;stroke-width:7;stroke-linecap:round;stroke-linejoin:round}
.st6-map .rt.plan{stroke:rgba(10,132,255,.35);stroke-dasharray:2 12}
.st6-map .rt.walk{stroke-dasharray:1000;transition:stroke-dashoffset 1s var(--ease)}
.st6-pin{position:absolute;transform:translate(-50%,-50%);width:30px;height:30px;border-radius:50%;border:3px solid #fff;display:grid;place-items:center;font:700 13px var(--sysd);background:#FF453A;color:#fff;box-shadow:0 4px 12px rgba(0,0,0,.45);cursor:pointer;padding:0;animation:st6drop .55s var(--spring) both;transition:transform .3s var(--spring)}
.st6-pin.done{background:#30D158}.st6-pin.sel{transform:translate(-50%,-50%) scale(1.25)}
.st6-pin.place{width:38px;height:38px;border-radius:50% 50% 50% 4px;transform:translate(-50%,-100%) rotate(-45deg);background:#F8F8F8;color:#000;border:0}
.st6-pin.place>*{transform:rotate(45deg)}.st6-pin.place.sel{background:#FF453A;color:#fff;transform:translate(-50%,-100%) rotate(-45deg) scale(1.15)}
@keyframes st6drop{from{opacity:0;margin-top:-30px}}
.st6-me{position:absolute;width:18px;height:18px;margin:-9px;border-radius:50%;background:#0A84FF;border:3px solid #fff;animation:st6pulse 2s infinite;transition:left 1s var(--ease),top 1s var(--ease)}
@keyframes st6pulse{0%{box-shadow:0 0 0 0 rgba(10,132,255,.5)}70%{box-shadow:0 0 0 22px rgba(10,132,255,0)}100%{box-shadow:0 0 0 0 rgba(10,132,255,0)}}
.st6-mapbtns{position:absolute;right:10px;top:10px;display:flex;flex-direction:column;gap:8px}
.st6-gbtn{width:40px;height:40px;border-radius:20px;border:.5px solid var(--glass-edge,rgba(255,255,255,.18));background:var(--glass-strong,rgba(40,40,40,.7));backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);color:var(--ink);display:grid;place-items:center;cursor:pointer;transition:transform .2s var(--spring)}
.st6-gbtn:active{transform:scale(.92)}
.st6-mapchip{position:absolute;left:10px;bottom:10px;display:inline-flex;align-items:center;gap:6px;height:30px;padding:0 12px;border-radius:15px;background:rgba(0,0,0,.6);backdrop-filter:blur(16px);-webkit-backdrop-filter:blur(16px);color:#fff;font:500 12px var(--sys)}
.st6-legend{display:flex;gap:14px;margin:8px 20px 0;font:400 12px var(--sys);color:var(--ink3)}
.st6-legend span{display:inline-flex;align-items:center;gap:6px}.st6-legend i{width:10px;height:10px;border-radius:50%}
/* two equal paths */
.st6-paths{display:grid;grid-template-columns:1fr 1fr;gap:10px;margin:0 16px}
.st6-path{position:relative;padding:14px;border-radius:20px;background:var(--elev);border:1.5px solid transparent;text-align:left;color:inherit;font:inherit;cursor:pointer;display:flex;flex-direction:column;gap:6px;min-height:118px;transition:transform .22s var(--spring),border-color .25s}
.st6-path:active{transform:scale(.96)}
.st6-path .ic{width:36px;height:36px;border-radius:12px;display:grid;place-items:center;background:var(--raised);color:var(--ink)}
.st6-path b{font:600 16px var(--sys);color:var(--ink)}
.st6-path span{font:400 12px/1.35 var(--sys);color:var(--ink3)}
.st6-path.live{border-color:rgba(242,235,223,.55)}
.st6-path.live .ic{background:#F2EBDF;color:#15110D}
.st6-path.off{opacity:.55}
.st6-path .tag{position:absolute;right:12px;top:12px}
/* segmented (local) */
.st6-seg{display:flex;padding:3px;border-radius:20px;background:var(--fk-sys,rgba(118,118,128,.24));margin:0 16px;position:relative}
.st6-seg button{flex:1;height:34px;border:0;border-radius:17px;background:none;color:var(--ink2);font:600 14px var(--sys);cursor:pointer;transition:background .3s var(--spring),color .2s}
.st6-seg button.sel{background:#F2EBDF;color:#15110D}
.st6-tri{display:flex;padding:2px;border-radius:15px;background:var(--fk-sys,rgba(118,118,128,.24));flex:0 0 auto}
.st6-tri button{height:28px;min-width:40px;padding:0 8px;border:0;border-radius:13px;background:none;color:var(--ink2);font:600 12px var(--sys);cursor:pointer;transition:background .25s var(--spring),color .2s}
.st6-tri button.sel.y{background:#30D158;color:#06210F}.st6-tri button.sel.n{background:#FF453A;color:#fff}.st6-tri button.sel.u{background:var(--raised);color:var(--ink)}
.st6-ck{display:flex;align-items:center;gap:12px;padding:10px 16px;min-height:52px;position:relative}
.st6-ck+.st6-ck::before{content:"";position:absolute;top:0;left:16px;right:0;border-top:.5px solid var(--line)}
.st6-ck .tx{flex:1;min-width:0;font:400 15px/1.3 var(--sys);color:var(--ink)}
.st6-ck .tx span{display:block;font-size:12px;color:var(--ink3);margin-top:2px}
.st6-num{display:flex;align-items:center;gap:12px;padding:10px 16px;min-height:52px;position:relative}
.st6-num+.st6-num::before,.st6-ck+.st6-num::before,.st6-num+.st6-ck::before{content:"";position:absolute;top:0;left:16px;right:0;border-top:.5px solid var(--line)}
.st6-num .tx{flex:1;font:400 15px var(--sys);color:var(--ink)}
.st6-num input{width:84px;height:34px;border:0;border-radius:10px;background:var(--raised);color:var(--ink);font:600 16px var(--sysd);text-align:center;font-variant-numeric:tabular-nums;outline:none}
.st6-num input:focus{box-shadow:0 0 0 2px rgba(242,235,223,.5)}
.st6-step{display:flex;align-items:center;border-radius:10px;background:var(--raised);overflow:hidden}
.st6-step button{width:40px;height:34px;border:0;background:none;color:var(--ink);font:500 20px var(--sys);cursor:pointer}
.st6-step button:active{background:rgba(255,255,255,.08)}
.st6-step b{min-width:44px;text-align:center;font:600 16px var(--sysd);font-variant-numeric:tabular-nums}
.st6-chips{display:flex;flex-wrap:wrap;gap:8px;padding:12px 16px}
.st6-chip{height:32px;padding:0 13px;border-radius:16px;border:0;background:var(--raised);color:var(--ink);font:500 13px var(--sys);cursor:pointer;display:inline-flex;align-items:center;gap:6px;transition:transform .2s var(--spring),background .2s}
.st6-chip:active{transform:scale(.94)}.st6-chip.sel{background:#F2EBDF;color:#15110D}.st6-chip.bad.sel{background:#FF453A;color:#fff}
.st6-chip .x{opacity:.6}
.st6-photo{display:flex;gap:10px;padding:10px 16px}
.st6-photo .ph{width:64px;height:64px;border-radius:14px;background:linear-gradient(135deg,#3A3128,#231D17);display:grid;place-items:center;color:var(--ink3);flex:0 0 auto;border:0;cursor:pointer}
.st6-photo .ph.has{background:linear-gradient(160deg,#4b5563 0%,#2b2f36 55%,#1d3550 100%);color:#fff}
.st6-mono{margin:0 16px;padding:14px;border-radius:16px;background:#0f0c09;color:var(--ink2);font:400 12px/1.6 ui-monospace,Menlo,monospace;white-space:pre-wrap;max-height:340px;overflow:auto}
.st6-live{display:flex;align-items:center;gap:12px;margin:0 16px;padding:14px 16px;border-radius:20px;background:var(--elev)}
.st6-live .big{font:700 34px/1 var(--sysd);font-variant-numeric:tabular-nums;color:var(--ink)}
.st6-live .tx{flex:1;font:400 13px/1.4 var(--sys);color:var(--ink3)}
.st6-live .tx b{display:block;font:600 15px var(--sys);color:var(--ink)}
.st6-dot{width:8px;height:8px;border-radius:50%;background:#FF453A;animation:st6blink 1.2s infinite}
@keyframes st6blink{50%{opacity:.25}}
.st6-res{display:flex;align-items:center;gap:12px;padding:12px 16px;min-height:62px;position:relative;cursor:pointer;width:100%;border:0;background:none;color:inherit;font:inherit;text-align:left}
.st6-res+.st6-res::before{content:"";position:absolute;top:0;left:62px;right:0;border-top:.5px solid var(--line)}
.st6-res:active{background:rgba(255,255,255,.05)}
.st6-res .pi{width:34px;height:34px;border-radius:50%;display:grid;place-items:center;flex:0 0 auto;color:#fff}
.st6-res .tx{flex:1;min-width:0}.st6-res .tx b{display:block;font:500 16px var(--sys);color:var(--ink)}
.st6-res .tx span{display:block;margin-top:2px;font:400 13px var(--sys);color:var(--ink3);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.st6-res mark{background:none;color:var(--ink);font-weight:700}
.st6-res.sel{background:rgba(242,235,223,.06)}
.st6-search{display:flex;align-items:center;gap:8px;margin:0 16px;height:44px;padding:0 14px;border-radius:22px;background:var(--fk-sys,rgba(118,118,128,.24));color:var(--ink3)}
.st6-search input{flex:1;min-width:0;border:0;background:none;outline:none;color:var(--ink);font:400 16px var(--sys)}
.st6-search button{border:0;background:none;color:var(--ink3);padding:0;cursor:pointer;display:grid;place-items:center}
.st6-sk{border-radius:12px;background:linear-gradient(90deg,var(--raised) 0%,var(--strong,#3A3128) 50%,var(--raised) 100%);background-size:200% 100%;animation:st6shim 1.3s linear infinite}
@keyframes st6shim{to{background-position:-200% 0}}
.st6-confirm{margin:0 16px;padding:18px;border-radius:24px;background:var(--elev);animation:st6rise .45s var(--spring) both}
.st6-confirm h3{margin:0;font:700 22px/1.25 var(--sysd);color:var(--ink)}
.st6-confirm p{margin:4px 0 0;font:400 14px/1.4 var(--sys);color:var(--ink2)}
.st6-ans{display:flex;gap:10px;margin:14px 16px 0}
.st6-ans input{flex:1;min-width:0;height:52px;border:0;border-radius:26px;padding:0 20px;background:var(--fk-fill,#231D17);color:var(--ink);font:400 16px var(--sys);outline:none}
.st6-ans input:focus{background:var(--fk-fill-f,#2E261F)}
.st6-ans.err input{background:var(--fk-fill-e,#3A1714)}
.st6-arch{margin:0 16px;padding:18px;border-radius:20px;background:#efe6d4;color:#2a2219;position:relative;overflow:hidden}
.st6-arch h5{margin:0 0 6px;font:700 13px var(--sys);letter-spacing:.6px;color:#7a5e3a}
.st6-arch p{margin:0;font:400 15px/1.6 "Songti SC","STSong",serif}
.st6-arch .fig{margin-top:12px;height:120px;border-radius:12px;background:#e2d6bf;display:grid;place-items:center}
.st6-done{display:grid;place-items:center;text-align:center;gap:8px;padding:28px 16px}
.st6-done .ring{width:84px;height:84px;border-radius:50%;display:grid;place-items:center;background:rgba(48,209,88,.16);color:#5BE584;animation:st6pop .6s var(--spring) both}
@keyframes st6pop{from{transform:scale(.4);opacity:0}}
.st6-done b{font:700 22px var(--sysd);color:var(--ink)}.st6-done span{font:400 14px var(--sys);color:var(--ink3)}
.st6-sheet .st6-list{margin:0}
.st6-sheet .st6-h{margin:18px 4px 8px}
.st6-sheet .st6-btns{margin:16px 0 0}
.st6-sheet .st6-banner{margin:0 0 12px}
.st6-sheet .st6-mono{margin:0}
.st6-sheet .st6-map{margin:0}
.st6-sheet{padding:0 16px 24px}
.st6-tabs{display:flex;gap:8px;overflow-x:auto;padding:0 16px 2px;scrollbar-width:none}
.st6-tabs::-webkit-scrollbar{display:none}
.st6-tab{flex:0 0 auto;height:36px;padding:0 14px;border-radius:18px;border:0;background:var(--elev);color:var(--ink);font:500 14px var(--sys);cursor:pointer;display:inline-flex;align-items:center;gap:6px;transition:transform .2s var(--spring),background .2s}
.st6-tab:active{transform:scale(.95)}.st6-tab.sel{background:#F2EBDF;color:#15110D}
.st6-tab.dis{color:var(--ink3);cursor:default}
.st6-fk{display:flex;flex-direction:column;gap:12px;margin:0 16px}
@media (prefers-reduced-motion: reduce){.st6 *,.st6-sheet *{animation:none!important;transition:none!important}}
`;
    document.head.appendChild(st);
  }

  /* ---------------- dark Apple-Maps-style base (SVG, no tiles, no network) ---------------- */
  // coordinates are % of the map box; streets / water / parks are drawn in a 400×300 viewBox
  S6.base = () => `<svg viewBox="0 0 400 300" preserveAspectRatio="xMidYMid slice" aria-hidden="true">
    <rect width="400" height="300" fill="#16181d"/>
    <path d="M0 214 C80 196 150 236 220 226 S340 188 400 204 L400 238 C340 222 300 260 220 256 S80 230 0 250z" fill="#1d3550"/>
    <ellipse cx="96" cy="96" rx="46" ry="30" fill="#1c2d22"/><ellipse cx="318" cy="62" rx="34" ry="22" fill="#1c2d22"/>
    <g stroke="#2a2d34" stroke-width="7" fill="none" stroke-linecap="round"><path d="M0 40H400M0 150H400M0 288H400M60 0V300M170 0V300M280 0V300M360 0V300"/><path d="M0 120 L400 20M20 300 L250 0"/></g>
    <g stroke="#3a3e47" stroke-width="11" fill="none" stroke-linecap="round"><path d="M0 180 C120 168 240 196 400 162"/><path d="M226 0 C232 90 214 180 236 300"/></g>
    <g fill="#6d717b" font-size="10" font-family="PingFang SC,-apple-system,sans-serif"><text x="250" y="222">滨江</text><text x="70" y="100">梧桐公园</text><text x="10" y="176">长街</text><text x="236" y="34" transform="rotate(84 236 34)">钟楼路</text><text x="300" y="146">邮政街</text></g></svg>`;
  // o: { pts:[{x,y,n,done,sel,on}], route:[[x,y]...], walked:0..1, plan:bool, me:[x,y]|null, cls, chip, btns }
  S6.map = (o) => {
    const pts = o.route || [];
    const d = pts.length ? 'M' + pts.map((p) => (p[0] * 4).toFixed(1) + ' ' + (p[1] * 3).toFixed(1)).join(' L') : '';
    const walked = o.walked == null ? 1 : o.walked;
    const route = d ? `<svg viewBox="0 0 400 300" preserveAspectRatio="xMidYMid slice" aria-hidden="true" style="pointer-events:none"><path class="rt plan" d="${d}"/><path class="rt walk" d="${d}" pathLength="1000" style="stroke-dashoffset:${Math.round(1000 * (1 - walked))}"/></svg>` : '';
    const pins = (o.pts || []).map((p, i) => `<button type="button" class="st6-pin${p.place ? ' place' : ''}${p.done ? ' done' : ''}${p.sel ? ' sel' : ''}" style="left:${p.x}%;top:${p.y}%;animation-delay:${0.06 * i}s"${p.on ? P.ui.attrs(p.on) : ''} aria-label="${esc(p.label || ('第 ' + p.n + ' 场'))}">${p.place ? `<span>${I('pin', 16)}</span>` : `<span>${esc(String(p.n))}</span>`}</button>`).join('');
    const me = o.me ? `<span class="st6-me" style="left:${o.me[0]}%;top:${o.me[1]}%" aria-label="我的位置"></span>` : '';
    return `<div class="st6-map ${o.cls || ''}">${S6.base()}${route}${pins}${me}${o.btns || ''}${o.chip ? `<span class="st6-mapchip">${o.chip}</span>` : ''}</div>`;
  };

  /* ---------------- sample data (invented) ---------------- */
  S6.story = { title: '钟声与旧邮路', version: 3 };
  // stations: kind field = 现场候选, archive = 仅查档 (no position)
  S6.stations = [
    { n: 1, name: '滨江钟楼', kind: 'field', plan: 15, x: 62, y: 66, addr: '滨江路 18 号（东侧广场）' },
    { n: 2, name: '旧邮局门廊', kind: 'field', plan: 12, x: 74, y: 44, addr: '邮政街 7 号' },
    { n: 3, name: '码头旧照档案', kind: 'archive', plan: 8 },
    { n: 4, name: '梧桐街口书报亭', kind: 'field', plan: 10, x: 30, y: 30, addr: '长街与梧桐路交叉口' },
    { n: 5, name: '航运旧报档案', kind: 'archive', plan: 10 },
  ];
  S6.st = (n) => S6.stations.find((s) => s.n === n);
  S6.paths = [
    { id: 'a', title: '主线 · 钟楼起步', numbers: [1, 2, 3, 4], legs: { '1-2': { plan: 9, m: 620 }, '2-4': { plan: 7, m: 480 } }, route: [[62, 66], [66, 52], [74, 44], [52, 36], [30, 30]] },
    { id: 'b', title: '雨天线 · 档案优先', numbers: [1, 3, 5, 4], legs: { '1-4': { plan: 13, m: 900 } }, route: [[62, 66], [48, 50], [30, 30]] },
  ];
  // rows like StudioRouteSurveyRecord.rows(path): a walk leg is inserted before each field station after the first
  S6.rows = (path) => {
    const rows = []; let last = null;
    path.numbers.forEach((n) => {
      const s = S6.st(n); const site = s.kind === 'field';
      if (site && last != null) rows.push({ id: last + '-' + n, from: last, n, leg: true, plan: (path.legs[last + '-' + n] || {}).plan || 8, m: (path.legs[last + '-' + n] || {}).m || 500 });
      rows.push({ id: String(n), n, field: site, archive: !site, plan: s.plan });
      if (site) last = n;
    });
    return rows;
  };
  S6.CHECKS = {
    station: [
      ['object', '实物仍在原处', '观察对象长期固定、未被遮挡'],
      ['photo', '有效照片已核对', '视角与题面一致'],
      ['access', '公共通行与使用许可'],
      ['buffer', '与住宅间距至少 40 米'],
      ['stay', '有安全停留区，不影响通行'],
      ['exit', '安全替代出口', '天气变化时可安全退出'],
      ['mobility', '行动不便者可达'],
      ['offline', '无需定位或网络也能继续'],
      ['fallback', '查档替代已走通'],
    ],
    leg: [['access', '公共通行与使用许可'], ['crossing', '绕行及过街已核实'], ['mobility', '行动不便者可达'], ['exit', '天气变化时可安全退出'], ['fallback', '查档或离线替代已走通']],
    archive: [['offline', '无需定位或网络也能继续'], ['fallback', '查档内容可独立完成']],
  };
  S6.WEATHER = ['待核', '晴或阴', '雨雪', '高温', '室内', '有危险'];
  const allYes = (keys) => keys.reduce((o, k) => { o[k[0]] = 'y'; return o; }, {});

  /* survey sample for one state (preset → mutable copy kept until state changes) */
  S6.preset = (state) => {
    const st = allYes(S6.CHECKS.station), lg = allYes(S6.CHECKS.leg), ar = allYes(S6.CHECKS.archive);
    const s = {
      start: '1400', goal: '70', path: 0, saved: false, msg: '',
      samples: {
        1: { min: 17, opens: '0800', closes: '2200', weather: '晴或阴', checks: Object.assign({}, st), measured: '12月20日', review: '1月20日', exit: '东侧台阶下至滨江步道' },
        '1-2': { min: 10, m: 640, weather: '晴或阴', checks: Object.assign({}, lg), measured: '12月20日', review: '1月20日' },
        2: { min: 11, opens: '0900', closes: '1800', weather: '晴或阴', checks: Object.assign({}, st, { photo: 'u', buffer: 'u' }), measured: null, review: null, exit: '' },
        3: { min: 8, checks: Object.assign({}, ar), measured: '12月20日', review: '1月20日' },
        '2-4': { min: null, m: null, weather: '待核', checks: {}, measured: null, review: null, est: null },
        4: { min: null, opens: '', closes: '', weather: '待核', checks: {}, measured: null, review: null, exit: '' },
      },
    };
    const done = (k, extra) => Object.assign(s.samples[k], { measured: '12月20日', review: '1月20日' }, extra || {});
    if (['in-range', 'over-target', 'conflict', 'hazard', 'stale', 'saved'].indexOf(state) >= 0) {
      done(2, { checks: Object.assign({}, st), exit: '门廊北侧走廊回到邮政街' });
      done('2-4', { min: 8, m: 500, weather: '晴或阴', checks: Object.assign({}, lg) });
      done(4, { min: 11, opens: '0700', closes: '2100', weather: '晴或阴', checks: Object.assign({}, st), exit: '梧桐路人行道，远离车道' });
    }
    if (state === 'over-target') { s.samples[2].min = 22; s.samples['2-4'].min = 14; }
    if (state === 'conflict') { s.samples[4].closes = '1430'; }
    if (state === 'hazard') { s.samples['2-4'].weather = '有危险'; s.samples['2-4'].checks.exit = 'n'; }
    if (state === 'stale') { s.samples[1].review = '12月15日'; s.samples[1].staleFlag = true; }
    if (state === 'saved') { s.saved = true; s.msg = '已保存本版草稿的记录。'; }
    if (state === 'walking' || state === 'location-denied') { s.walking = { at: '2-4', elapsed: 31 * 60 + 12 }; }
    return s;
  };
  const clock = (v) => { if (!/^\d{4}$/.test(v || '')) return null; const h = +v.slice(0, 2), m = +v.slice(2); if (v === '2400') return 1440; return h < 24 && m < 60 ? h * 60 + m : null; };
  S6.clock = clock;
  S6.hm = (m) => (m == null ? '未知' : String(Math.floor(m / 60) % 24).padStart(2, '0') + ':' + String(m % 60).padStart(2, '0'));
  S6.dev = (walk, plan) => (walk == null || !plan ? null : Math.round((walk - plan) / plan * 100));
  // StudioRouteSurveyRecord.report: totals, risks, pending
  S6.report = (s) => {
    const path = S6.paths[s.path]; const rows = S6.rows(path);
    const r = { total: 0, plan: 0, dist: 0, risks: [], pending: [], details: [] };
    let t = clock(s.start); if (t == null) r.pending.push('出发时刻未知');
    rows.forEach((row) => {
      const v = s.samples[row.id] || { checks: {} };
      const label = row.leg ? `第 ${row.from} → ${row.n} 场步行` : `第 ${row.n} 场`;
      const keys = row.leg ? S6.CHECKS.leg : row.field ? S6.CHECKS.station : S6.CHECKS.archive;
      const arr = t;
      r.plan += row.plan;
      if (v.min != null) { r.total = r.total == null ? null : r.total + v.min; t = t == null ? null : t + v.min; } else { r.total = null; t = null; r.pending.push(label + '时长未知'); }
      if (row.leg) { if (v.m != null) r.dist = r.dist == null ? null : r.dist + v.m; else { r.dist = null; r.pending.push(label + '距离未知'); } }
      if (!v.measured) r.pending.push(label + '缺实测');
      if (v.staleFlag) r.pending.push(label + '已到复核期');
      if (row.field) {
        const o = clock(v.opens), c = clock(v.closes);
        if (o != null && c != null && arr != null && t != null) { if (arr < o || t > c) r.risks.push(label + '停留超出开放时段'); } else r.pending.push(label + '时段待核');
      }
      if ((row.field || row.leg) && v.weather === '有危险') r.risks.push(label + '有天气危险，改走替代方案');
      if ((row.field || row.leg) && (!v.weather || v.weather === '待核')) r.pending.push(label + '缺天气记录');
      keys.forEach((k) => { if (v.checks[k[0]] === 'n') r.risks.push(label + '未满足 · ' + k[1]); });
      if (keys.some((k) => !v.checks[k[0]] || v.checks[k[0]] === 'u')) r.pending.push(label + '有未核对项目');
      const dv = S6.dev(v.min, row.plan);
      if (dv != null && Math.abs(dv) > 20) r.risks.push(label + `实测偏离计划 ${dv > 0 ? '+' : ''}${dv}%`);
      r.details.push(`${label}　${v.measured ? (row.field || row.leg ? '作者实地自报' : '作者试玩自报') : '作者预估或未填'}　${S6.hm(arr)}–${S6.hm(t)}　${v.min != null ? v.min + ' 分钟' : '时长未知'}`);
    });
    const goal = +s.goal || null;
    if (goal && r.total != null && Math.abs(r.total - goal) * 5 > goal) r.risks.push('总时长超出目标 ±20%');
    if (!goal) r.pending.push('目标时长未知');
    r.status = r.risks.length ? '存在冲突' : r.pending.length ? '待核实' : '自报样本齐全，仍需复核';
    r.goal = goal;
    return r;
  };
  S6.checklist = (s) => {
    const lines = ['作者自查，非审核结论。仅计首站至末站间步行和各场时长，未计住所往返。缺项待核。', `起始 ${S6.hm(clock(s.start))}　目标 ${s.goal ? s.goal + ' 分钟' : '未知'}`];
    S6.paths.forEach((p, i) => { const r = S6.report(Object.assign({}, s, { path: i })); lines.push('', p.title, `${r.status} · ${r.total != null ? r.total + ' 分钟' : '总时长未知'} · ${r.dist != null ? '站间 ' + r.dist + ' 米' : '站间距离未知'}`); r.risks.concat(r.pending).forEach((x) => lines.push(x)); r.details.forEach((x) => lines.push(x)); });
    return lines.join('\n');
  };

  /* ---------------- site binding sample ---------------- */
  S6.cities = [['SH', '上海'], ['HZ', '杭州'], ['SZ', '苏州'], ['HK', '香港']];
  S6.places = [
    { id: 301, name: '滨江钟楼', addr: '上海市 · 滨江路 18 号', kind: '地标', x: 62, y: 66, tone: '#FF9F0A' },
    { id: 302, name: '滨江钟楼东广场', addr: '上海市 · 滨江路 20 号', kind: '广场', x: 70, y: 70, tone: '#30D158' },
    { id: 303, name: '钟楼路公交站', addr: '上海市 · 钟楼路近长街', kind: '交通', x: 56, y: 56, tone: '#64A8FF' },
    { id: 304, name: '滨江钟楼观景台', addr: '上海市 · 滨江步道 3 号入口', kind: '观景点', x: 78, y: 76, tone: '#BF5AF2' },
    { id: 305, name: '钟楼旧影陈列室', addr: '上海市 · 邮政街 9 号 2 层', kind: '展馆', x: 80, y: 40, tone: '#FF6961' },
    { id: 311, name: '旧邮局门廊', addr: '上海市 · 邮政街 7 号', kind: '地标', x: 74, y: 44, tone: '#FF9F0A' },
    { id: 312, name: '旧邮局邮政博物馆', addr: '上海市 · 邮政街 5 号', kind: '展馆', x: 68, y: 40, tone: '#FF6961' },
    { id: 321, name: '梧桐街口书报亭', addr: '上海市 · 长街与梧桐路交叉口', kind: '地标', x: 30, y: 30, tone: '#FF9F0A' },
    { id: 322, name: '梧桐公园南门', addr: '上海市 · 梧桐路 2 号', kind: '公园', x: 24, y: 36, tone: '#30D158' },
  ];
  S6.photos = [
    { id: 1042, v: 2, date: '12月18日 15:20' }, { id: 1037, v: 1, date: '12月12日 10:05' }, { id: 1011, v: 3, date: '11月29日 16:40' },
  ];
  S6.bind = { place: 301, city: 'SH', obs: '东侧广场花坛外沿，面向钟面', alt: '钟楼旧影陈列室（室内，无台阶入口）', opens: '08:00', closes: '22:00', closed: ['2027-01-01', '2027-01-28'], survey: false, photo: null };

  /* ---------------- live behaviour (delegated; works in page and sheets) ---------------- */
  S6.top = () => { const l = [...document.querySelectorAll('#stack > .screen')].filter((x) => !x.classList.contains('leave')); return l[l.length - 1]; };
  S6.refresh = () => {
    const scr = S6.top(); if (!scr) return;
    const def = P.pages[scr.dataset.page]; const host = scr.querySelector('[data-st6-root]');
    if (!def || !def.st6Body || !host) return;
    const y = scr.scrollTop; host.outerHTML = def.st6Body(S6.ctx[scr.dataset.page]); scr.scrollTop = y;
    const nh = scr.querySelector('[data-st6-root]'); if (nh && P.fk && P.fk.bind && nh.querySelector('.fk-f,.fk-tg')) P.fk.bind(nh);
  };
  S6.ctx = {};
  S6.refreshSheet = () => {
    const sh = document.querySelector('#sheet [data-st6-sheet]'); if (!sh) return;
    const scr = S6.top(); const def = scr && P.pages[scr.dataset.page]; const fn = def && def.sheets && def.sheets[sh.dataset.st6Sheet];
    if (!fn) return; const tmp = document.createElement('div'); tmp.innerHTML = fn(S6.ctx[scr.dataset.page]); const n = tmp.querySelector('[data-st6-sheet]');
    if (n) sh.innerHTML = n.innerHTML;
  };
  S6.acts = {};
  S6.act = (name, fn) => { S6.acts[name] = fn; };
  if (!S6.wired) {
    S6.wired = true;
    document.addEventListener('click', (e) => {
      const el = e.target.closest('[data-st6]'); if (!el) return;
      const fn = S6.acts[el.dataset.st6]; if (!fn) return;
      e.preventDefault(); fn(el, e);
    });
    document.addEventListener('change', (e) => {
      const el = e.target.closest('[data-st6-in]'); if (!el) return;
      const fn = S6.acts[el.dataset.st6In]; if (fn) fn(el, e);
    });
    document.addEventListener('input', (e) => {
      const el = e.target.closest('[data-st6-live]'); if (!el) return;
      const fn = S6.acts[el.dataset.st6Live]; if (fn) fn(el, e);
    });
  }
  // generic disclosure group
  S6.act('disc', (el) => { const d = el.closest('.st6-disc'); if (d) d.classList.toggle('on'); });
  S6.disc = (title, body, open) => `<div class="st6-disc${open ? ' on' : ''}"><button type="button" data-st6="disc" aria-expanded="${!!open}">${esc(title)}${I('chev', 14)}</button><div class="bd">${body}</div></div>`;
  S6.pill = (t, k) => `<span class="st6-pill ${k || ''}"><i></i>${esc(t)}</span>`;
  S6.banner = (icon, t, k, btn) => `<div class="st6-banner ${k || ''}">${I(icon, 18)}<div class="tx">${t}</div>${btn ? `<button type="button"${P.ui.attrs(btn.on)}>${esc(btn.t)}</button>` : ''}</div>`;
  S6.offline = () => S6.banner('wifioff', '网络未连接 · 显示上次缓存', 'warn', { t: '重试', on: { busy: '', 'busy-then': { state: 'normal' } } });
})(window.Proto);
