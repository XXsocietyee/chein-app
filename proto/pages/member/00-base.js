/* Member lane — shared base: lane CSS (.member-*), extra icons, sample data, local store and small
   delegated behaviours (row toggles, char counters, mact actions). Loaded before the other member files. */
(function (P) {
  const M = (P.member = P.member || {});
  const img = (n) => 'assets/member/' + n;
  M.img = img;

  /* ---------------- icons (prefixed m- so they never collide with other lanes) ---------------- */
  Object.assign(P.icons, {
    'm-image': '<rect x="3" y="4.5" width="18" height="15" rx="2.5" fill="none" stroke="currentColor" stroke-width="2"/><circle cx="8.5" cy="9.5" r="1.8" fill="currentColor"/><path fill="currentColor" d="m4 18 5-5.5 3.5 3.5 3-3L20 17.5V18z"/>',
    'm-globe': '<circle cx="12" cy="12" r="9" fill="none" stroke="currentColor" stroke-width="2"/><path fill="none" stroke="currentColor" stroke-width="1.8" d="M3 12h18M12 3c2.6 2.6 3.8 5.6 3.8 9s-1.2 6.4-3.8 9c-2.6-2.6-3.8-5.6-3.8-9S9.4 5.6 12 3z"/>',
    'm-shield': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round" d="M12 3 4.5 6v5.5c0 4.5 3.2 8 7.5 9.5 4.3-1.5 7.5-5 7.5-9.5V6z"/><path stroke="currentColor" stroke-width="2.2" stroke-linecap="round" d="M12 8.5v4.5M12 16v.1"/>',
    'm-megaphone': '<path fill="currentColor" d="M3 10v4a1 1 0 0 0 1 1h2l2 5h2.5l-1.6-5H10l8 4V5l-8 4H4a1 1 0 0 0-1 1"/><path stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M21 10v4"/>',
    'm-doc': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round" d="M6 3h8l4 4v14H6z"/><path stroke="currentColor" stroke-width="1.8" stroke-linecap="round" d="M9 11h6M9 14.5h6M9 18h4"/>',
    'm-headset': '<path fill="none" stroke="currentColor" stroke-width="2" d="M4 14v-2a8 8 0 0 1 16 0v2"/><rect x="3" y="13" width="4.5" height="7" rx="2" fill="currentColor"/><rect x="16.5" y="13" width="4.5" height="7" rx="2" fill="currentColor"/>',
    'm-userx': '<circle cx="10" cy="8" r="4" fill="currentColor"/><path fill="currentColor" d="M2.5 20.5c.8-4 3.8-6.2 7.5-6.2 1.6 0 3 .4 4.2 1.1-.9 1.4-1 3.4-.2 5.1z"/><path stroke="currentColor" stroke-width="2.2" stroke-linecap="round" d="m16.5 15.5 5 5M21.5 15.5l-5 5"/>',
    'm-logout': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="M14 4H6a1 1 0 0 0-1 1v14a1 1 0 0 0 1 1h8M10 12h11M17.5 8.5 21 12l-3.5 3.5"/>',
    'm-store': '<path fill="currentColor" d="M4 4h16l1.5 5a3 3 0 0 1-5 2.2 3 3 0 0 1-4.5 0 3 3 0 0 1-4.5 0A3 3 0 0 1 2.5 9zM5 13.2a4.6 4.6 0 0 0 1.5.3V20h11v-6.5a4.6 4.6 0 0 0 1.5-.3V21H5z"/>',
    'm-moon': '<path fill="currentColor" d="M14.5 3a8.5 8.5 0 1 0 6.5 13.8A7.5 7.5 0 0 1 14.5 3"/>',
    'm-bolt': '<path fill="currentColor" d="M13 2 4 14h7l-1 8 9-12h-7z"/>',
    'm-video': '<rect x="2.5" y="6" width="13.5" height="12" rx="2.5" fill="currentColor"/><path fill="currentColor" d="m17.5 10.5 4-2.5v8l-4-2.5z"/>',
    'm-link': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1M14 10a4 4 0 0 0-5.7 0l-3 3a4 4 0 0 0 5.7 5.7l1-1"/>',
    'm-refresh': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="M20 11a8 8 0 1 0-2.3 5.7M20 4v7h-7"/>',
    'm-trophy': '<path fill="currentColor" d="M7 3h10v2h3v3a4 4 0 0 1-4 4h-.3A5 5 0 0 1 13 14.9V18h3v3H8v-3h3v-3.1A5 5 0 0 1 8.3 12H8a4 4 0 0 1-4-4V5h3zm0 4H6v1a2 2 0 0 0 1 1.7zm10 0v2.7A2 2 0 0 0 18 8V7z"/>',
    'm-dice': '<rect x="3.5" y="3.5" width="17" height="17" rx="4" fill="none" stroke="currentColor" stroke-width="2"/><circle cx="8.5" cy="8.5" r="1.5" fill="currentColor"/><circle cx="15.5" cy="15.5" r="1.5" fill="currentColor"/><circle cx="12" cy="12" r="1.5" fill="currentColor"/>',
    'm-sms': '<path fill="currentColor" d="M4 4h16a1 1 0 0 1 1 1v11a1 1 0 0 1-1 1H9l-5 4V5a1 1 0 0 1 1-1z"/>',
    'm-check-circle': '<circle cx="12" cy="12" r="9.5" fill="currentColor"/><path fill="none" stroke="#000" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" d="m7.5 12.3 3 3 6-6.3"/>',
  });

  /* ---------------- lane CSS ---------------- */
  const css = `
  .member-hero{position:relative;height:250px;margin-top:-106px;overflow:hidden}
  .member-hero img.bg{position:absolute;inset:-20px;width:calc(100% + 40px);height:calc(100% + 40px);object-fit:cover;filter:blur(2px) brightness(.62) saturate(1.1);-webkit-mask-image:linear-gradient(#000 45%,transparent);mask-image:linear-gradient(#000 45%,transparent)}
  .member-hero::after{content:"";position:absolute;inset:0;background:linear-gradient(rgba(0,0,0,.25),rgba(0,0,0,.05) 60%,rgba(0,0,0,0))}
  .member-head{position:relative;margin-top:-140px;display:flex;flex-direction:column;align-items:center;gap:8px;z-index:2;padding-bottom:18px}
  .member-ava{position:relative;width:111px;height:111px;border-radius:50%;cursor:pointer;transition:transform .2s var(--spring)}
  .member-ava:active{transform:scale(.96)}
  .member-ava img{width:111px;height:111px;border-radius:50%;object-fit:cover;background:#F5D9A8;box-shadow:0 0 0 3px rgba(255,255,255,.12)}
  .member-ava .dot{position:absolute;left:50%;bottom:-8px;transform:translateX(-50%);width:28px;height:28px;border-radius:50%;background:#F8F8F8;color:#0A0A0A;display:grid;place-items:center;box-shadow:0 2px 6px rgba(0,0,0,.4)}
  .member-ava.uploading::after{content:"";position:absolute;inset:-5px;border-radius:50%;border:3px solid var(--green);border-right-color:transparent;animation:spin 1s linear infinite}
  .member-name{font:700 20px var(--sysd);margin-top:8px}
  .member-review{font-size:12px;color:var(--orange)}
  .member-bgbtn{display:inline-flex;gap:5px;align-items:center;font-size:12px;color:var(--ink2);background:rgba(255,255,255,.08);border:0;border-radius:100px;padding:5px 11px;cursor:pointer}
  .member-thumbs{display:flex;gap:4px}.member-thumbs img{width:30px;height:30px;border-radius:8px;object-fit:cover}
  .member-pchips{display:flex;gap:4px;flex-wrap:wrap;justify-content:flex-end}.member-pchips span{font-size:12px;padding:2px 8px;border-radius:100px;background:rgba(255,255,255,.12);color:var(--ink2)}
  .cell .member-rv{display:flex;align-items:center;gap:6px;color:var(--ink3);font-size:15px;max-width:60%;overflow:hidden}
  .cell .member-rv.empty{color:var(--ph)}
  .member-intro{display:block;font-size:13px;color:var(--ink2);margin-top:4px;white-space:normal}
  .member-ta{width:100%;min-height:150px;border:0;border-radius:16px;background:rgba(255,255,255,.07);color:var(--ink);font:15px/1.5 var(--sys);padding:14px;resize:none;outline:none}
  .member-ta:focus{background:rgba(255,255,255,.11)}
  .member-in{width:100%;height:50px;border:0;border-radius:12px;background:rgba(255,255,255,.07);color:var(--ink);font:15px var(--sys);padding:0 14px;outline:none}
  .member-in:focus{background:rgba(255,255,255,.11)}
  .member-in.err{background:rgba(255,69,58,.18)}
  .member-count{text-align:right;font-size:12px;color:var(--ink3);margin-top:6px}
  .member-hint{font-size:12px;margin:6px 4px 0;color:var(--ink3)}.member-hint.err{color:#FF6961}.member-hint.ok{color:#5BE584}
  .member-grid3{display:grid;grid-template-columns:repeat(3,1fr);gap:8px}
  .member-tile{position:relative;aspect-ratio:1;border-radius:12px;overflow:hidden;background:rgba(255,255,255,.07);display:grid;place-items:center;cursor:pointer;border:0;color:var(--ink2);font-size:12px;animation:member-in .35s var(--spring)}
  .member-tile img{width:100%;height:100%;object-fit:cover}
  .member-tile .x{position:absolute;top:5px;right:5px;width:24px;height:24px;border-radius:50%;background:rgba(0,0,0,.6);display:grid;place-items:center;border:0;color:#fff;cursor:pointer}
  .member-tile.add{flex-direction:column;gap:4px;display:flex;align-items:center;justify-content:center;border:1px dashed rgba(255,255,255,.2)}
  .member-opt{display:flex;align-items:center;gap:12px;padding:14px 16px;margin:0 8px;border-radius:12px;cursor:pointer;font-size:15px}
  .member-opt:active{background:rgba(255,255,255,.08)}
  .member-opt .ck{margin-left:auto;color:var(--link);opacity:0}.member-opt.on .ck{opacity:1}
  .member-opt small{display:block;color:var(--ink3);font-size:12px}
  .member-cbox{display:flex;align-items:flex-start;gap:10px;cursor:pointer;font-size:13px;color:var(--ink2);margin:14px 16px}
  .member-cbox i{width:22px;height:22px;border-radius:50%;border:1.5px solid rgba(255,255,255,.35);flex:0 0 auto;display:grid;place-items:center;transition:background .2s,border-color .2s}
  .member-cbox.on i{background:var(--link);border-color:var(--link)}
  .member-cbox.on i::after{content:"";width:9px;height:5px;border:2px solid #fff;border-top:0;border-right:0;transform:rotate(-45deg) translate(1px,-1px)}
  .member-sel{display:flex;gap:6px;overflow-x:auto;scrollbar-width:none;padding:0 16px}
  .member-chipsel{display:flex;flex-wrap:wrap;gap:8px;padding:0 16px}
  .member-chipsel button{height:36px;padding:0 14px;border-radius:100px;border:.5px solid rgba(255,255,255,.14);background:rgba(255,255,255,.08);color:var(--ink);font:500 13px var(--sys);cursor:pointer;transition:background .2s,transform .2s var(--spring)}
  .member-chipsel button:active{transform:scale(.96)}
  .member-chipsel button.on{background:#F8F8F8;color:#0A0A0A}
  .member-sugg{display:flex;flex-wrap:wrap;gap:8px;margin-top:10px}
  .member-sugg button{border:0;border-radius:100px;padding:6px 12px;background:rgba(10,132,255,.18);color:#64A8FF;font:500 13px var(--sys);cursor:pointer}
  .member-row{display:flex;align-items:center;gap:12px;padding:14px 16px;cursor:pointer;position:relative;animation:member-in .35s var(--spring) both}
  .member-row:active{background:rgba(255,255,255,.05)}
  .member-row+.member-row::before{content:"";position:absolute;top:0;left:16px;right:0;border-top:.5px solid var(--line)}
  .member-row .main{flex:1;min-width:0}
  .member-row .main b{display:block;font:500 15px var(--sys)}
  .member-row .main span{display:block;font-size:13px;color:var(--ink3);margin-top:2px}
  .member-row.leaving{animation:member-out .3s ease forwards}
  @keyframes member-in{from{opacity:0;transform:translateY(8px) scale(.98)}to{opacity:1;transform:none}}
  @keyframes member-out{to{opacity:0;transform:translateX(-40px);height:0;padding:0}}
  .member-x{width:30px;height:30px;border-radius:50%;border:0;background:rgba(255,255,255,.08);color:var(--ink2);display:grid;place-items:center;cursor:pointer;flex:0 0 auto}
  .member-x svg{width:14px;height:14px}
  .member-doc{margin:0 16px;padding-bottom:40px}
  .member-doc .intro{font-size:15px;line-height:1.75;color:var(--ink2);margin:0 0 18px}
  .member-doc h5{font:700 17px var(--sysd);margin:0;display:flex;justify-content:space-between;align-items:center;cursor:pointer;padding:12px 0}
  .member-doc h5 svg{transition:transform .3s var(--spring);opacity:.5}
  .member-doc .member-docsec.closed h5 svg{transform:rotate(-90deg)}
  .member-doc .member-docsec p{margin:0 0 8px;font-size:15px;line-height:1.75;color:var(--ink2);white-space:pre-line}
  .member-doc .member-docsec.closed p{display:none}
  .member-doc .meta{font-size:12px;color:var(--ink3);margin-top:24px;text-align:center}
  .member-card{margin:0 16px 12px;background:var(--elev);border-radius:22px;padding:18px 16px}
  .member-card h4{margin:0 0 6px;font:700 17px var(--sysd)}
  .member-card p{margin:0 0 10px;color:var(--ink2);font-size:15px;line-height:1.6}
  .member-card .danger{color:#FF6961}
  .member-codes{display:flex;gap:8px;align-items:center;margin:10px 0}
  .member-tl{position:relative;padding-left:22px;margin:4px 0}
  .member-tl .n{position:relative;padding:0 0 16px}
  .member-tl .n::before{content:"";position:absolute;left:-18px;top:5px;width:10px;height:10px;border-radius:50%;background:var(--strong)}
  .member-tl .n::after{content:"";position:absolute;left:-14px;top:17px;bottom:-3px;border-left:2px solid var(--raised)}
  .member-tl .n:last-child::after{display:none}
  .member-tl .n.cur::before{background:var(--link);box-shadow:0 0 0 4px rgba(10,132,255,.22)}
  .member-tl .n b{display:block;font-size:15px;font-weight:600}.member-tl .n span{font-size:12px;color:var(--ink3)}
  .member-quote{border-left:3px solid var(--strong);padding:8px 12px;color:var(--ink2);margin:10px 0;background:rgba(255,255,255,.04);border-radius:0 10px 10px 0;font-size:13px}
  .member-res{display:flex;flex-direction:column;align-items:center;text-align:center;gap:8px;padding:10px 20px 4px}
  .member-res .big{width:64px;height:64px;border-radius:50%;display:grid;place-items:center;animation:member-pop .5s var(--spring)}
  .member-res .big.ok{background:rgba(48,209,88,.18);color:var(--green)}.member-res .big.bad{background:rgba(255,69,58,.16);color:#FF6961}.member-res .big.wait{background:rgba(255,255,255,.08)}
  .member-res b{font:700 20px var(--sysd)}.member-res p{margin:0 0 6px;color:var(--ink2);font-size:13px}
  @keyframes member-pop{from{transform:scale(.4);opacity:0}to{transform:none;opacity:1}}
  .member-spin{width:28px;height:28px;border-radius:50%;border:3px solid var(--ink2);border-right-color:transparent;animation:spin .8s linear infinite}
  .member-inv{margin:0 16px 14px;border-radius:22px;padding:20px;background:radial-gradient(120% 120% at 0 0,#2b2350,#141416 70%);position:relative;overflow:hidden}
  .member-inv .v{font:800 46px/1.1 var(--cond);letter-spacing:.5px;margin:6px 0 10px}
  .member-stack{display:flex}.member-stack img{width:30px;height:30px;border-radius:50%;border:2px solid #141416;margin-left:-8px;background:#333}.member-stack img:first-child{margin-left:0}
  .member-earn{display:flex;align-items:center;gap:14px;margin:0 16px 18px;padding:14px;border-radius:22px;background:var(--elev);cursor:pointer}
  .member-scan{position:relative;width:52px;height:52px;flex:0 0 auto}
  .member-scan img{width:52px;height:52px;border-radius:50%}
  .member-scan .beam{position:absolute;left:0;right:0;height:3px;background:linear-gradient(90deg,transparent,var(--green),transparent);top:0;animation:member-beam 1.4s ease-in-out 2}
  .member-scan .ok{position:absolute;right:-4px;bottom:-4px;width:22px;height:22px;border-radius:50%;background:var(--green);color:#000;display:grid;place-items:center;animation:member-pop .5s 2.6s var(--spring) both}
  @keyframes member-beam{0%{top:0}50%{top:49px}100%{top:0}}
  .member-month{display:flex;justify-content:space-between;margin:18px 32px 8px;font-size:13px;color:var(--ink3)}
  .member-pill{font:600 13px var(--sys);padding:4px 10px;border-radius:100px;background:rgba(48,209,88,.16);color:#5BE584;white-space:nowrap}
  .member-pill.mute{background:rgba(255,255,255,.08);color:var(--ink2)}
  .member-meter{height:8px;border-radius:4px;background:rgba(255,255,255,.1);overflow:hidden;margin:10px 0 8px}
  .member-meter i{display:block;height:100%;border-radius:4px;background:var(--green);transition:width .6s var(--spring)}
  .member-stars{display:flex;gap:4px;margin:8px 0}.member-stars svg{width:20px;height:20px;color:rgba(255,255,255,.18)}.member-stars .on{color:var(--yellow)}
  .member-meta{display:flex;justify-content:space-between;font-size:12px;color:var(--ink3)}
  .member-score{font:800 56px/1 var(--cond);margin:8px 0 14px}
  .member-kv{display:flex;justify-content:space-between;padding:9px 0;border-top:.5px solid var(--line);font-size:15px}
  .member-kv span:last-child{font-variant-numeric:tabular-nums;font-weight:600}
  .member-ring{position:relative;width:96px;height:96px;margin:6px 16px 18px;border-radius:50%;display:grid;place-items:center;text-align:center}
  .member-ring svg{position:absolute;inset:0;transform:rotate(-90deg)}
  .member-ring b{font:800 28px/1 var(--cond)}.member-ring small{display:block;font-size:12px;color:var(--ink3)}
  .member-ring circle.fg{transition:stroke-dashoffset 1s var(--spring)}
  .member-bgrid{display:grid;grid-template-columns:repeat(3,1fr);gap:16px 10px;padding:0 16px}
  .member-medal{display:flex;flex-direction:column;align-items:center;gap:6px;cursor:pointer;text-align:center;animation:member-in .4s var(--spring) both}
  .member-medal .m{width:92px;height:92px;border-radius:28px;display:grid;place-items:center;background:linear-gradient(145deg,#2a2f4a,#14172a);box-shadow:inset 0 1px 0 rgba(255,255,255,.12),0 8px 20px rgba(0,0,0,.4);transition:transform .25s var(--spring)}
  .member-medal:active .m{transform:scale(.94)}
  .member-medal .m .g{width:60px;height:60px;border-radius:50%;display:grid;place-items:center;font:800 24px var(--sysd);color:#1a1a1a;box-shadow:inset 0 -3px 0 rgba(0,0,0,.25),0 0 0 3px rgba(255,255,255,.25)}
  .member-medal.locked .m{background:rgba(255,255,255,.05);box-shadow:none}
  .member-medal.locked .m .g{background:rgba(255,255,255,.08)!important;color:var(--ink3);box-shadow:none}
  .member-medal b{font-size:13px;font-weight:600}.member-medal span{font-size:12px;color:var(--ink3);max-width:100px}
  .member-gtitle{margin:22px 16px 12px;font:700 15px var(--sysd);color:var(--ink2)}
  .member-3d{height:360px;display:grid;place-items:center;perspective:900px;cursor:grab;touch-action:none}
  .member-3d .coin{width:210px;height:210px;border-radius:50%;position:relative;transform-style:preserve-3d;animation:member-spin 6s linear infinite}
  .member-3d.drag .coin{animation:none}
  .member-3d .face{position:absolute;inset:0;border-radius:50%;display:grid;place-items:center;backface-visibility:hidden;font:800 76px var(--sysd);color:#3a2a00;background:radial-gradient(circle at 35% 30%,#fff3b0,#e6b84a 45%,#a77a1c);box-shadow:inset 0 0 0 10px rgba(255,255,255,.25),inset 0 -10px 20px rgba(0,0,0,.25)}
  .member-3d .face.back{transform:rotateY(180deg);font-size:20px}
  .member-3d.fallback .coin{animation:none}
  @keyframes member-spin{to{transform:rotateY(360deg)}}
  .member-podium{display:flex;justify-content:center;align-items:flex-end;gap:14px;margin:16px 16px 8px}
  .member-podium .p{display:flex;flex-direction:column;align-items:center;gap:4px;cursor:pointer;width:96px;text-align:center}
  .member-podium .av{position:relative;border-radius:50%;display:grid;place-items:center;font:800 24px var(--sysd);color:#fff;box-shadow:0 0 0 3px #E8C55A}
  .member-podium .av i{position:absolute;bottom:-8px;left:50%;transform:translateX(-50%);width:20px;height:20px;border-radius:50%;background:#E8C55A;color:#000;font:700 12px/20px var(--sys);font-style:normal}
  .member-podium b{font-size:13px;margin-top:8px}.member-podium span{font-size:12px;color:var(--ink3)}
  .member-rank{display:flex;align-items:center;gap:12px;padding:12px 16px;cursor:pointer;animation:member-in .35s var(--spring) both}
  .member-rank:active{background:rgba(255,255,255,.05)}
  .member-rank .no{width:22px;color:var(--ink3);font:600 15px var(--sys);text-align:center}
  .member-rank .av{width:36px;height:36px;border-radius:50%;display:grid;place-items:center;font:700 15px var(--sysd);color:#fff;flex:0 0 auto}
  .member-rank .nm{flex:1;font-weight:600}
  .member-rank .sc{color:var(--ink2);font-variant-numeric:tabular-nums}
  .member-rank.me{margin:8px 16px;border-radius:16px;background:var(--elev);position:sticky;bottom:12px}
  .member-crop{position:absolute;inset:0;background:#000;display:flex;flex-direction:column}
  .member-crop .stage{flex:1;position:relative;overflow:hidden;touch-action:none;cursor:grab;display:grid;place-items:center}
  .member-crop .stage img{position:absolute;left:50%;top:50%;width:520px;max-width:none;transform-origin:center;user-select:none;-webkit-user-drag:none;pointer-events:none}
  .member-crop .stage.settle img{transition:transform .35s var(--spring)}
  .member-crop .frame{position:relative;width:300px;height:300px;box-shadow:0 0 0 2000px rgba(0,0,0,.6);border:1px solid rgba(255,255,255,.8);pointer-events:none;z-index:2}
  .member-crop .frame.round{border-radius:50%}
  .member-crop .frame .gv,.member-crop .frame .gh{position:absolute;border-color:rgba(255,255,255,.3);border-style:solid;border-width:0}
  .member-crop .frame .gv{left:33.3%;right:33.3%;top:0;bottom:0;border-left-width:1px;border-right-width:1px}
  .member-crop .frame .gh{top:33.3%;bottom:33.3%;left:0;right:0;border-top-width:1px;border-bottom-width:1px}
  .member-crop .bar{display:flex;justify-content:space-between;align-items:center;padding:16px 22px 40px;gap:12px}
  .member-crop .bar button{background:none;border:0;color:var(--ink);font:600 17px var(--sys);cursor:pointer;padding:10px}
  .member-crop .bar .ok{background:#F8F8F8;color:#0A0A0A;border-radius:100px;padding:10px 22px}
  .member-crop .title{padding:62px 0 10px;text-align:center;font:600 17px var(--sysd)}
  .member-crop .zoom{position:absolute;left:0;right:0;bottom:12px;display:flex;justify-content:center;z-index:3}
  .member-celebrate{position:absolute;inset:0;pointer-events:none;overflow:hidden;z-index:40}
  .member-celebrate i{position:absolute;top:-10px;width:8px;height:14px;border-radius:2px;animation:member-fall 1.8s ease-in forwards}
  @keyframes member-fall{to{transform:translateY(900px) rotate(540deg);opacity:.2}}
  .member-sum{display:flex;align-items:center;gap:12px;margin:6px 16px 14px}
  .member-sum img{width:44px;height:44px;border-radius:50%;background:#F5D9A8}
  .member-sum .pts{margin-left:auto;font:800 34px/1 var(--cond)}.member-sum .pts small{font:500 13px var(--sys);color:var(--ink3);margin-left:4px}
  .member-urow{display:flex;align-items:center;gap:12px;padding:10px 16px;cursor:pointer}
  .member-urow:active{background:rgba(255,255,255,.05)}
  .member-urow img{width:46px;height:46px;border-radius:50%;object-fit:cover;background:#333}
  .member-urow .tx{flex:1;min-width:0;border-bottom:.5px solid var(--line);padding-bottom:10px;display:flex;align-items:center;gap:10px}
  .member-urow .tx div{flex:1;min-width:0}
  .member-urow b{display:block;font-weight:600}.member-urow span{font-size:12px;color:var(--ink3)}
  .member-fbtn{height:32px;padding:0 14px;border-radius:100px;border:0;background:#F8F8F8;color:#0A0A0A;font:600 13px var(--sys);cursor:pointer;flex:0 0 auto;transition:transform .2s var(--spring)}
  .member-fbtn:active{transform:scale(.94)}
  .member-fbtn.on{background:rgba(255,255,255,.1);color:var(--ink)}
  .member-fbtn.busy{pointer-events:none;opacity:.6}
  .member-ptop{display:flex;flex-direction:column;align-items:center;text-align:center;gap:6px;margin:0 16px 16px}
  .member-ptop img{width:96px;height:96px;border-radius:50%;object-fit:cover;background:#F5D9A8;box-shadow:0 0 0 2px var(--purple)}
  .member-about{display:flex;flex-direction:column;align-items:center;gap:6px;margin:10px 0 24px}
  .member-about img{width:80px;height:80px;border-radius:22px;background:#F8F8F8;padding:12px;cursor:pointer}
  .member-attr{margin:22px 16px 8px;font-size:12px;color:var(--ink3);line-height:1.6}
  .member-attr b{display:block;color:var(--ink2);font-weight:600;margin-top:12px}
  .member-attr button{color:var(--link);background:none;border:0;font:inherit;cursor:pointer;padding:0}
  .member-lnk{display:block;width:100%;text-align:center;margin:14px 0;color:var(--link);background:none;border:0;font:15px var(--sys);cursor:pointer}
  .member-end{text-align:center;color:var(--ink3);font-size:12px;padding:16px}
  .member-media{display:flex;gap:12px;align-items:center;padding:12px 16px;position:relative}
  .member-media+.member-media::before{content:"";position:absolute;top:0;left:16px;right:0;border-top:.5px solid var(--line)}
  .member-media .th{width:54px;height:54px;border-radius:8px;object-fit:cover;background:#222;flex:0 0 auto;display:grid;place-items:center;color:var(--ink3)}
  .member-media .acts{display:flex;gap:6px;flex-wrap:wrap;margin-top:8px}
  .member-celebrate-card{animation:member-pop .6s var(--spring)}
  @media (prefers-reduced-motion:reduce){.member-3d .coin{animation:none}.member-scan .beam{animation:none}}
  `;
  if (!document.getElementById('member-style')) {
    const st = document.createElement('style'); st.id = 'member-style'; st.textContent = css; document.head.appendChild(st);
  }

  /* ---------------- local store (survives re-render, so edits stick) ---------------- */
  M.store = {
    lang: 'zh',
    toggles: { notifyActivity: true, notifyClub: true, notifyOrder: true, notifySystem: false, notifySound: true, homeCity: true, nearby: false },
    profile: { name: '城瘾玩家', intro: '', phone: '', pics: [], wechat: '', prefs: ['城市探索'], avatar: 'assets/avatar.jpg', hero: img('profile-hero.jpg'), avatarReview: false },
    addresses: [{ id: 'a1', name: '林野', phone: '13800008001' }, { id: 'a2', name: '周小满', phone: '13912345678' }],
    following: {},
    report: { reason: '', text: '' },
    complaint: { topic: -1, type: -1, reason: '', contact: '', history: [{ id: 'h1', topicName: '外滩夜行', statusText: '已处理', reason: '集合点临时变更没有提前通知。', handleNote: '已提醒俱乐部主理人提前 24 小时发布变更通知。' }] },
    bounty: { platform: 'tiktok', subs: null },
    deregCode: '', roamWithdrawn: false, aiRecords: null, mediaMore: false,
  };
  M.profileStats = { following: 12, fans: 34 };

  M.docs = {"service":{"title":"用户服务协议","version":"v2.2","updatedAt":"2026-08-12","intro":"欢迎使用城瘾。本协议由西安吾令文化传媒有限公司（以下简称“我们”）与城瘾用户共同订立。请在注册、登录或使用服务前仔细阅读并充分理解本协议。","sections":[{"h":"一、协议主体与生效","p":"城瘾由西安吾令文化传媒有限公司运营，注册地址为陕西省西安市高新区锦业路1号绿地领海B座6层604室A043号。本协议自2026年8月12日起生效。本协议在你明确选择同意后对你生效。"},{"h":"二、账号注册与安全","p":"你应使用真实、合法、有效的信息注册账号，并妥善保管登录凭证。不得出借、转让账号，不得利用账号实施违法、侵权、欺诈或扰乱平台秩序的行为。因你未妥善保管账号造成的损失，由你依法承担相应责任；因平台原因造成的损失，平台依法承担责任。"},{"h":"三、服务内容","p":"城瘾提供城市探索、城市定向、主题与活动、地点打卡、俱乐部、商家合作、社区内容、订单及页面实际展示的其他功能。具体服务内容、开放范围、费用和规则以相应页面为准。我们可以因业务调整、维护或安全需要依法变更服务，并通过合理方式通知。"},{"h":"四、用户行为与内容管理","p":"你对上传、发布和使用的文字、图片等内容负责，并应确保拥有相应权利。不得发布违法违规、侵权、虚假、欺诈、危害人身安全或扰乱平台秩序的内容。我们可以依法对违规内容采取限制展示、删除、限制账号功能或终止服务等措施；你可以通过平台投诉渠道提出申诉。"},{"h":"五、人工智能辅助功能","p":"部分创作或漫游功能可能提供人工智能辅助。人工智能生成内容可能不准确、不完整或不适合直接使用，你应在发布或据此行动前自行审查。不得利用相关功能生成或传播违法、侵权、危险或虚假内容。涉及个人信息的处理规则以《小程序用户隐私保护指引》为准。"},{"h":"六、交易、支付与退款","p":"涉及付费服务时，商品或服务内容、价格、履约方式、退款条件及预计到账时间以订单页和具体业务规则为准。你应在支付前核对订单信息。平台不会通过本协议排除或限制消费者依法享有的权利；退款、提现或结算中的款项应先处理完毕再申请注销。"},{"h":"七、个人信息与位置权限","p":"我们依照《小程序用户隐私保护指引》处理个人信息。位置权限仅在你主动使用地图、附近地点、到点打卡或轨迹相关功能时申请；不使用相关功能时不会在后台持续采集。你可以拒绝或在系统设置中撤回授权，但依赖位置的功能可能无法使用。"},{"h":"八、知识产权","p":"城瘾软件、界面、商标及平台内容的相关权利归我们或合法权利人所有。为提供、维护、展示和推广你所使用的服务，你授予我们对你发布内容的非独占、可撤回（法律另有规定或为履行已发生交易所必需的除外）、必要范围内的使用许可；该许可不改变你对内容依法享有的权利。"},{"h":"九、线下活动与责任边界","p":"城市探索和线下活动可能受天气、道路、场地、第三方服务等因素影响。你应结合自身健康状况、现场提示和交通规则审慎参与。因不可抗力或第三方原因影响服务时，我们将依法协助处理，但本条不免除平台因故意、重大过失或法律规定不得免除的责任。"},{"h":"十、未成年人规则","p":"城瘾暂不面向未成年人提供注册和使用服务。未满十八周岁的用户请勿注册、登录或使用城瘾；如我们发现账号使用者为未成年人，将依法停止提供服务并处理相关信息。"},{"h":"十一、账号注销","p":"你可以按照页面提示申请注销。申请前需处理账户余额、在途提现、进行中订单或退款、未核销报名以及商家或俱乐部身份。提交申请后进入七日冷静期，冷静期内可以撤销；冷静期届满且再次校验无阻断事项后，系统执行注销与匿名化。具体后果见《账号注销须知》。"},{"h":"十二、法律适用与争议解决","p":"本协议适用中华人民共和国法律。发生争议时，双方应优先协商解决；协商不成的，任何一方可以依法向有管辖权的人民法院提起诉讼。"},{"h":"十三、联系我们","p":"运营主体：西安吾令文化传媒有限公司；注册地址：陕西省西安市高新区锦业路1号绿地领海B座6层604室A043号；客服电话：15229020419。"}]},"deregister":{"title":"账号注销须知","version":"v2.1","updatedAt":"2026-08-12","intro":"账号注销属于不可逆操作。请在申请前确认已理解注销条件、七日冷静期和注销后果。","sections":[{"h":"一、注销条件","p":"出现以下任一情形时暂不能注销，请先处理后再申请：\n1. 账户存在未处理余额；\n2. 存在处理中的微信零钱提现或待审核的银行卡提现；\n3. 存在进行中的订单、退款或未核销的有效报名；\n4. 持有商家或俱乐部身份，需先解除身份并处理相关业务；\n5. 法律法规规定的其他暂不能注销情形。"},{"h":"二、申请与七日冷静期","p":"你可以在「设置 - 账号注销」完成前置校验、阅读确认和短信验证后提交申请。申请提交后进入七日冷静期，冷静期内账号功能受限，你可以撤销注销申请。冷静期届满时系统会再次校验资金、订单、报名和身份状态；如出现新的阻断事项，将停止注销并恢复账号，避免未处理权益或资金损失。"},{"h":"三、注销后果","p":"注销执行完成后，原账号无法恢复，登录凭证失效，昵称、手机号、头像等可识别个人信息将被删除或匿名化；同一微信账号再次使用城瘾时将按新用户处理，原账号资料、内容、权益和历史关系不保证恢复。"},{"h":"四、依法保留的数据","p":"对于法律法规要求留存，或为处理交易、退款、对账、安全审计和争议所必需的记录，我们将在法定或必要期限内隔离保存，并限制其用途和访问权限；保存期限届满后依法删除或匿名化。"},{"h":"五、撤销与申诉","p":"七日冷静期内可从注销页面撤销申请。若注销校验、资金处理或个人信息处理存在疑问，请联系西安吾令文化传媒有限公司，客服电话：15229020419。"}]}};

  M.prefOptions = ['城市探索', '美食寻味', '夜游', '摄影', '历史人文', '解谜推理', '亲子', '户外徒步', '约会'];
  M.reportReasons = [
    { t: '违法违规', d: '涉及违法犯罪、违禁品等' },
    { t: '色情低俗', d: '' },
    { t: '欺诈或虚假信息', d: '虚假活动、诱导付款、冒充官方' },
    { t: '骚扰或人身攻击', d: '辱骂、威胁、恶意骚扰' },
    { t: '侵犯权益', d: '侵犯肖像、隐私、著作权' },
    { t: '危害人身安全', d: '线下活动存在安全隐患', note: '如遇紧急危险，请先拨打 110 报警。' },
    { t: '其他', d: '' },
  ];
  M.reports = [
    { id: 'r9', target: '帖文举报', reason: '欺诈或虚假信息', stage: '已处理', tone: 'green', hint: '平台已给出处理结论', created: '2026-12-02 21:14', decided: true, appealable: true, decision: '经核实，该帖文含有误导性付款信息，已删除并对发布者限制发帖 7 天。', desc: '帖子里让大家私下转账报名，说是官方活动。' },
    { id: 'r8', target: '用户举报', reason: '骚扰或人身攻击', stage: '调查中', tone: 'orange', hint: '平台正在调查相关事实', created: '2026-12-08 10:02', eta: '预计 12月12日 18:00 前给出结论', decided: false, desc: '在频道里反复私信辱骂。' },
    { id: 'r7', target: '活动举报', reason: '危害人身安全', stage: '已受理', tone: 'blue', hint: '平台已受理，等待调查', created: '2026-12-10 08:40', eta: '预计 12月13日 12:00 前给出结论', decided: false, desc: '路线经过施工路段，没有任何提示。' },
    { id: 'r6', target: '俱乐部举报', reason: '其他', stage: '已关闭', tone: '', hint: '本次举报已关闭', created: '2026-11-21 16:30', decided: true, decision: '举报内容与平台规则无关，已关闭。', desc: '俱乐部名称与我的俱乐部重名。' },
  ];
  M.moreReports = [
    { id: 'r5', target: '评论举报', reason: '色情低俗', stage: '已处理', tone: 'green', hint: '平台已给出处理结论', created: '2026-11-03 22:10', decided: true, decision: '评论已删除。', desc: '' },
  ];
  M.appeals = [
    { id: 'p1', title: '计分申诉 · 第 3 个节点', sub: '外滩夜行 · 12月6日', decided: false, session: 's1' },
    { id: 'p2', title: '成绩争议', sub: '街头寻味猎人 · 11月30日', decided: true, result: '已采纳', session: 's2' },
    { id: 'p3', title: '计分申诉 · 第 1 个节点', sub: '苏州河胶片计划 · 11月18日', decided: true, result: '未采纳', session: 's3' },
  ];
  M.invites = [
    { label: '2026年12月', reward: '+240 积分', items: [{ n: '阿柚', a: img('memoji-1.webp'), t: '12月9日 20:14', s: '首购奖励已到账', r: '+120' }, { n: '老周', a: img('memoji-2.webp'), t: '12月3日 11:02', s: '首购奖励已到账', r: '+120' }] },
    { label: '2026年11月', reward: '+120 积分', items: [{ n: '一颗橙', a: img('memoji-3.webp'), t: '11月27日 09:40', s: '首购奖励已到账', r: '+120' }, { n: '城瘾玩家5823', a: img('avatar-default.webp'), t: '11月20日 18:31', s: '已注册，待首次购买', r: '待首购', mute: true }] },
  ];
  M.moreInvites = { label: '2026年10月', reward: '+0 积分', items: [{ n: '小林', a: img('avatar-default.webp'), t: '时间待同步', s: '已注册，待首次购买', r: '待首购', mute: true }] };
  M.people = [
    { id: 'u2', name: '阿柚', a: img('memoji-1.webp'), sub: 'Lv.4 · 苏州河摄影社', mutual: true },
    { id: 'u3', name: '老周', a: img('memoji-2.webp'), sub: 'Lv.3 · 外滩夜行俱乐部', mutual: false },
    { id: 'u4', name: '一颗橙', a: img('memoji-3.webp'), sub: 'Lv.2 · 上海', mutual: true },
    { id: 'u5', name: '河岸记录者', a: 'assets/avatar.jpg', sub: 'Lv.6 · 本周 +320 EXP', mutual: false },
    { id: 'u6', name: '夜行地图册', a: img('avatar-default.webp'), sub: 'Lv.5 · 上海', mutual: false },
  ];
  M.badges = [
    { group: '城市探索', items: [
      { n: '开始在场', g: '场', c: '#E8C55A', t: '2026.08.18', rar: '普通', desc: '第一次在城市里完成打卡。', cond: '完成任意一次打卡' },
      { n: '初探', g: '初', c: '#7FD1AE', t: '2026.08.18', rar: '普通', desc: '完成第一个城市主题。', cond: '完成 1 个主题' },
      { n: '夜行者', g: '夜', c: '#8FA8FF', t: '2026.11.02', rar: '稀有', desc: '在 20:00 后完成一条完整路线。', cond: '夜间完成 1 条路线', enamel: true },
      { n: '十街区', g: '十', c: '#E8C55A', locked: true, rar: '稀有', desc: '点亮同一座城市的 10 个街区。', cond: '再点亮 3 个街区' },
    ] },
    { group: '社交与俱乐部', items: [
      { n: '同行', g: '同', c: '#F49AC1', t: '2026.09.10', rar: '普通', desc: '和朋友一起完成一次组队。', cond: '完成 1 次组队' },
      { n: '主理人', g: '主', c: '#FFB340', locked: true, rar: '史诗', desc: '创建俱乐部并完成第一场活动。', cond: '成为俱乐部主理人' },
    ] },
    { group: '节日限定', items: [
      { n: '圣诞颂歌', g: '圣', c: '#FF6961', locked: true, rar: '限定', desc: '在 12 月完成圣诞颂歌城市夜游。', cond: '12月31日前完成圣诞颂歌' },
    ] },
  ];
  M.board = {
    week: { point: [['城市漫游者', '城', '#5B7BE8', 1280], ['街巷观察员', '街', '#3FA27A', 1160], ['黄昏骑行者', '黄', '#8A5BD6', 980], ['河岸记录者', '河', '#8A6BE8', 860], ['夜行地图册', '夜', '#4AA3C8', 720], ['一颗橙', '橙', '#E08A3A', 690], ['阿柚', '柚', '#C4527A', 610]], me: [8, 540] },
    total: { point: [['夜行地图册', '夜', '#4AA3C8', 12840], ['城市漫游者', '城', '#5B7BE8', 11200], ['阿柚', '柚', '#C4527A', 9930], ['街巷观察员', '街', '#3FA27A', 9020], ['黄昏骑行者', '黄', '#8A5BD6', 8110], ['河岸记录者', '河', '#8A6BE8', 7600]], me: [2, 11200] },
  };

  /* ---------------- helpers ---------------- */
  const esc = P.esc;
  M.L = (zh, en) => (M.store.lang === 'en' && en ? en : zh);
  M.curState = () => { const m = location.hash.match(/state=([\w-]+)/); return m ? m[1] : 'normal'; };
  M.rerender = (state) => P.nav.setState(state || M.curState());
  M.tag = (text, tone) => `<span class="chip${tone ? ' ' + tone : ''}">${esc(text)}</span>`;
  /* toggle cell: the whole row flips the switch; key persists in M.store.toggles */
  M.tcell = (o) => {
    const on = o.key ? !!M.store.toggles[o.key] : !!o.on;
    return `<div class="cell${o.icon ? ' icon' : ''} member-trow">${o.icon ? `<span class="ic"${o.tint ? ` style="background:${o.tint}"` : ''}>${P.icon(o.icon, 18)}</span>` : ''}<div class="tx"><b>${esc(o.title)}</b>${o.sub ? `<span>${esc(o.sub)}</span>` : ''}</div><button class="toggle${on ? ' on' : ''}" data-mact="tog" ${o.key ? `data-key="${o.key}"` : ''} data-on="${esc(o.onText || '已开启')}" data-off="${esc(o.offText || '已关闭')}" aria-pressed="${on}" aria-label="${esc(o.title)}"></button></div>`;
  };
  /* a row of the native kind with arbitrary right-side html */
  M.rcell = (o) => `<div class="cell${o.icon ? ' icon' : ''}"${P.ui.attrs(o.on)}${o.mact ? ` data-mact="${o.mact}"` : ''}>${o.icon ? `<span class="ic">${P.icon(o.icon, 18)}</span>` : ''}<div class="tx"><b>${esc(o.title)}</b>${o.sub ? `<span>${esc(o.sub)}</span>` : ''}${o.below || ''}</div>${o.right || ''}${o.chev === false ? '' : P.icon('chev', 14).replace('<svg', '<svg class="chev"')}</div>`;
  M.busy = (el, ms, fn) => { if (!el || el.classList.contains('busy')) return; el.classList.add('busy'); const label = el.innerHTML; if (el.classList.contains('btn')) el.dataset.label = label; setTimeout(() => { el.classList.remove('busy'); fn(); }, ms || 900); };
  M.confetti = (host) => {
    const box = document.createElement('div'); box.className = 'member-celebrate';
    const colors = ['#FFD60A', '#30D158', '#0A84FF', '#FF453A', '#BF5AF2', '#fff'];
    for (let i = 0; i < 36; i++) { const c = document.createElement('i'); c.style.left = Math.random() * 100 + '%'; c.style.background = colors[i % colors.length]; c.style.animationDelay = Math.random() * 0.5 + 's'; box.appendChild(c); }
    (host || document.getElementById('phone')).appendChild(box); setTimeout(() => box.remove(), 2600);
  };
  M.ring = (n, total) => { const r = 44, C = 2 * Math.PI * r; const off = C * (1 - (total ? n / total : 0)); return `<div class="member-ring"><svg viewBox="0 0 96 96" width="96" height="96"><circle cx="48" cy="48" r="${r}" fill="none" stroke="rgba(255,255,255,.1)" stroke-width="5"/><circle class="fg" cx="48" cy="48" r="${r}" fill="none" stroke="#E8C55A" stroke-width="5" stroke-linecap="round" stroke-dasharray="${C}" stroke-dashoffset="${C}" data-off="${off}"/></svg><div><b>${n}</b><small>${P.lang() === 'en' ? `of ${total}` : `共 ${total}`}</small></div></div>`; };

  /* ---------------- delegated behaviour ---------------- */
  M.act = M.act || {};
  M.inp = M.inp || {};
  M.act.tog = (el) => {
    el.classList.toggle('on'); const on = el.classList.contains('on'); el.setAttribute('aria-pressed', String(on));
    if (el.dataset.key) M.store.toggles[el.dataset.key] = on;
    P.toast(on ? el.dataset.on : el.dataset.off);
  };
  M.act.cbox = (el) => { el.classList.toggle('on'); el.setAttribute('aria-checked', String(el.classList.contains('on'))); el.dispatchEvent(new CustomEvent('member-change', { bubbles: true })); };
  document.addEventListener('click', (e) => {
    const phone = document.getElementById('phone'); if (!phone || !phone.contains(e.target)) return;
    const row = e.target.closest('.member-trow');
    if (row && !e.target.closest('.toggle')) { const t = row.querySelector('.toggle'); if (t) M.act.tog(t); return; }
    const t = e.target.closest('[data-mact]'); if (!t) return;
    const fn = M.act[t.dataset.mact]; if (fn) fn(t, e);
  });
  document.addEventListener('input', (e) => {
    const el = e.target; if (!el || !el.dataset) return;
    if (el.dataset.mcount) { const c = document.getElementById(el.dataset.mcount); if (c) c.textContent = el.value.length + '/' + el.maxLength; }
    const fn = el.dataset.minput && M.inp[el.dataset.minput]; if (fn) fn(el, e);
  });
  /* rings animate in once rendered */
  const ringObs = new MutationObserver(() => { document.querySelectorAll('.member-ring circle.fg[data-off]').forEach((c) => { const off = c.dataset.off; c.removeAttribute('data-off'); requestAnimationFrame(() => requestAnimationFrame(() => { c.style.strokeDashoffset = off; })); }); });
  const stackEl = document.getElementById('stack'); if (stackEl) ringObs.observe(stackEl, { childList: true, subtree: true });
})(window.Proto);
