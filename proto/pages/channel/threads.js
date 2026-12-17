/* Lane proto-channel · Threads rebuild (owner review 3, 2026-12-11). Reference: the owner's Threads dark-mode
   recording (ScreenRecording 17-42-58). One post renderer — P.thread.post — shared by 帖文 (post-feed),
   帖文详情 (post-detail) and the club 帖文 tab (pages/clubs-a/detail.js), so they all look the same.
   Overrides the existing page objects in place (never re-registers an id). Loads after post.js. */
(function (P) {
  'use strict';
  const { ui, esc } = P;
  const CH = P.chan;
  const T = (P.thread = {});

  /* ---------------- icons (Threads outline set) ---------------- */
  const IC = {
    heart: '<path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" d="M12 20s-7.5-4.5-7.5-10.3A4.3 4.3 0 0 1 12 7.2a4.3 4.3 0 0 1 7.5 2.5C19.5 15.5 12 20 12 20z"/>',
    heartF: '<path fill="currentColor" d="M12 20s-7.5-4.5-7.5-10.3A4.3 4.3 0 0 1 12 7.2a4.3 4.3 0 0 1 7.5 2.5C19.5 15.5 12 20 12 20z"/>',
    reply: '<path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" d="M19.6 16.4A8.3 8.3 0 1 0 16.5 19.5L20.5 20.5z"/>',
    repost: '<path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" d="M17.5 3.5 20.5 6.5 17.5 9.5M4.5 11V9.5a3 3 0 0 1 3-3h13M6.5 20.5l-3-3 3-3M19.5 13v1.5a3 3 0 0 1-3 3h-13"/>',
    send: '<path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" d="M21 3.5 9.8 13.2M21 3.5l-6.6 17-4.6-7.3L3 9.6z"/>',
    plus: '<path stroke="currentColor" stroke-width="3" stroke-linecap="round" d="M12 6.5v11M6.5 12h11"/>',
    check: '<path fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round" stroke-linejoin="round" d="m6.5 12.5 3.6 3.6 7.4-8"/>',
    ver: '<path fill="#0A84FF" d="m12 2 2.4 1.8 3-.2.9 2.9 2.5 1.7-1 2.8 1 2.8-2.5 1.7-.9 2.9-3-.2L12 22l-2.4-1.8-3 .2-.9-2.9-2.5-1.7 1-2.8-1-2.8 2.5-1.7.9-2.9 3 .2z"/><path fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="m8.6 12 2.3 2.3 4.5-4.6"/>',
    dots: '<circle cx="5" cy="12" r="1.6" fill="currentColor"/><circle cx="12" cy="12" r="1.6" fill="currentColor"/><circle cx="19" cy="12" r="1.6" fill="currentColor"/>',
    chev: '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="m9.5 6 6 6-6 6"/>',
    down: '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="m6.5 9.5 5.5 5.5 5.5-5.5"/>',
    x: '<path stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M7 7l10 10M17 7 7 17"/>',
    search: '<circle cx="10.5" cy="10.5" r="6" fill="none" stroke="currentColor" stroke-width="2"/><path stroke="currentColor" stroke-width="2" stroke-linecap="round" d="m15 15 4.5 4.5"/>',
    image: '<rect x="3.5" y="4.5" width="17" height="15" rx="3.5" fill="none" stroke="currentColor" stroke-width="1.7"/><circle cx="9" cy="10" r="1.6" fill="currentColor"/><path fill="none" stroke="currentColor" stroke-width="1.7" stroke-linejoin="round" d="m4 17 4.8-4.3 3.4 3 3.3-2.8L20 17"/>',
    sticker: '<path fill="none" stroke="currentColor" stroke-width="1.7" stroke-linejoin="round" d="M20.5 13.5V7a3.5 3.5 0 0 0-3.5-3.5H7A3.5 3.5 0 0 0 3.5 7v10A3.5 3.5 0 0 0 7 20.5h6.5zM13.5 20.5v-3.5a3.5 3.5 0 0 1 3.5-3.5h3.5"/><circle cx="9" cy="9.5" r="1.1" fill="currentColor"/><circle cx="15" cy="9.5" r="1.1" fill="currentColor"/>',
    gif: '<rect x="3.5" y="4.5" width="17" height="15" rx="3.5" fill="none" stroke="currentColor" stroke-width="1.7"/><text x="12" y="15.2" text-anchor="middle" font-size="7.5" font-weight="700" font-family="-apple-system,sans-serif" fill="currentColor">GIF</text>',
    music: '<path fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" d="M9 18V6l10-2v12"/><circle cx="6.5" cy="18" r="2.5" fill="none" stroke="currentColor" stroke-width="1.7"/><circle cx="16.5" cy="16" r="2.5" fill="none" stroke="currentColor" stroke-width="1.7"/>',
    more: '<circle cx="12" cy="12" r="8.5" fill="none" stroke="currentColor" stroke-width="1.7"/><circle cx="8.3" cy="12" r="1.1" fill="currentColor"/><circle cx="12" cy="12" r="1.1" fill="currentColor"/><circle cx="15.7" cy="12" r="1.1" fill="currentColor"/>',
    expand: '<path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" d="M14 4h6v6M20 4l-7 7M10 20H4v-6M4 20l7-7"/>',
    draft: '<path fill="none" stroke="currentColor" stroke-width="1.7" stroke-linejoin="round" d="M6 3.5h8.5L19 8v12.5H6zM14 3.5v5h5M9 13h7M9 16.5h5"/>',
    opts: '<rect x="3.5" y="3.5" width="17" height="17" rx="4" fill="none" stroke="currentColor" stroke-width="1.7"/><path stroke="currentColor" stroke-width="1.7" stroke-linecap="round" d="M9 8v8M15 8v8"/><circle cx="9" cy="14" r="1.6" fill="currentColor"/><circle cx="15" cy="10" r="1.6" fill="currentColor"/>',
    mark: '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M16.6 11.4c-.3-3.3-2.2-5-4.9-5-3 0-4.9 2.2-4.9 5.6s1.9 5.6 5 5.6c2.2 0 3.6-1 4.2-2.6.6-1.7-.3-3.6-2.8-3.6-2 0-3 1-3 2.2 0 1.1.9 1.8 2 1.8 1.6 0 2.6-1.3 2.6-3.4V9"/><path fill="none" stroke="currentColor" stroke-width="2" d="M19.5 12c0 4.4-3 7.8-7.5 7.8S4.5 16.4 4.5 12 7.5 4.2 12 4.2c3.1 0 5.4 1.5 6.6 4"/>',
    bell: '<path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" d="M6 16V11a6 6 0 0 1 12 0v5l1.5 2h-15zM10 20.5h4"/>',
  };
  const sv = (k, n) => `<svg width="${n || 20}" height="${n || 20}" viewBox="0 0 24 24" aria-hidden="true">${IC[k]}</svg>`;
  T.icon = sv;
  const fmt = (n) => (n == null || n === '' ? '' : n >= 10000 ? (n / 10000).toFixed(1).replace(/\.0$/, '') + '万' : n >= 1000 ? n.toLocaleString('en-US') : String(n));
  const at = ui.attrs;

  /* ---------------- CSS ---------------- */
  const css = `
.th2-post{display:flex;gap:10px;padding:12px 16px 10px;position:relative;border-bottom:.5px solid rgba(255,255,255,.09)}
.th2-post:last-child{border-bottom:0}
.th2-av{position:relative;width:36px;height:36px;flex:0 0 36px;cursor:pointer}
.th2-av img,.th2-av .lav{width:36px;height:36px;border-radius:50%;object-fit:cover;display:grid;place-items:center;font:700 13px var(--sysd);color:#fff;background:var(--raised)}
.th2-fl{position:absolute;right:-4px;bottom:-4px;width:18px;height:18px;border-radius:50%;padding:0;border:0;background:#F3F3F3;color:#000;display:grid;place-items:center;box-shadow:0 0 0 2.5px #101012;cursor:pointer;transition:transform .45s var(--el,cubic-bezier(.34,1.36,.5,1)),background .2s,color .2s}
.th2-fl svg{width:10px;height:10px}
.th2-fl.on{background:#0A84FF;color:#fff;transform:rotate(360deg)}
.th2-body{flex:1;min-width:0}
.th2-hd{display:flex;align-items:center;gap:4px;min-height:20px;white-space:nowrap}
.th2-hd b{font:600 15px var(--sys);overflow:hidden;text-overflow:ellipsis;cursor:pointer}
.th2-hd .ver{display:inline-flex;flex:0 0 auto}
.th2-hd .sep{color:var(--ink3);display:inline-flex;flex:0 0 auto}
.th2-hd .tp{font-weight:600;min-width:0}
.th2-hd time{color:var(--ink3);font-size:13px;margin-left:4px;flex:0 0 auto}
.th2-hd .tag{font-size:12px;padding:1px 6px;border-radius:8px;background:rgba(255,159,10,.18);color:#FFB340;flex:0 0 auto}
.th2-hd .sp{flex:1}
.th2-hd .mk,.th2-hd .mo{width:28px;height:28px;margin:-4px -6px -4px 0;border:0;background:none;color:var(--ink2);display:grid;place-items:center;cursor:pointer;border-radius:12px;flex:0 0 auto}
.th2-hd .mk svg{width:17px;height:17px}
/* AUDIT-5 P1-12: 44 pt hit boxes for the post ⋯ and the action row everywhere (visuals unchanged) */
.th2-hd .mk,.th2-hd .mo,.th2-acts button{position:relative}.th2-hd .mk::after,.th2-hd .mo::after{content:"";position:absolute;left:50%;top:50%;width:max(100%,44px);height:max(100%,44px);transform:translate(-50%,-50%)}
.th2-acts button::after{content:"";position:absolute;left:0;right:0;top:50%;height:44px;transform:translateY(-50%)}
.th2-tx{margin:2px 0 0;font:15px/1.45 var(--sys);color:var(--ink);white-space:pre-wrap;word-break:break-word}
.th2-tx.clamp{display:-webkit-box;-webkit-line-clamp:4;-webkit-box-orient:vertical;overflow:hidden}
.th2-tx .tg{color:#4F9DFF}
.th2-media{display:flex;gap:6px;overflow-x:auto;margin:9px -16px 0 0;padding-right:16px;scrollbar-width:none;scroll-snap-type:x proximity;scroll-padding-left:0}
.th2-media::-webkit-scrollbar{display:none}
.th2-play{margin:10px 0 2px;border-radius:12px;border:.5px solid rgba(255,255,255,.12);background:rgba(255,255,255,.05);overflow:hidden}
.th2-play-hd{display:flex;gap:10px;padding:10px;cursor:pointer}
.th2-play-hd img{width:56px;height:56px;border-radius:8px;object-fit:cover;flex:0 0 auto}
.th2-play-hd small{display:block;font:600 12px var(--sys);color:#0A84FF;letter-spacing:.04em}
.th2-play-hd b{display:block;font:600 15px/1.3 var(--sysd)}
.th2-play-hd span{display:block;font-size:12px;color:var(--ink3);margin-top:1px}
.th2-play-acts{display:flex;border-top:.5px solid rgba(255,255,255,.1)}
.th2-play-acts button{flex:1;min-height:44px;border:0;background:none;color:var(--ink);font:600 13px var(--sys);cursor:pointer}
.th2-play-acts button+button{border-left:.5px solid rgba(255,255,255,.1)}
.th2-play-acts button.p{color:#0A84FF}
.th2-media img{height:236px;width:177px;object-fit:cover;border-radius:8px;flex:0 0 auto;scroll-snap-align:start;cursor:pointer;border:.5px solid rgba(255,255,255,.08);background:#1a1a1c;transition:transform .2s}
.th2-media img:active{transform:scale(.98)}
.th2-media.one img{width:calc(100% - 16px);height:auto;max-height:340px;aspect-ratio:4/3}
.th2-link{margin:9px 0 0;border-radius:12px;overflow:hidden;border:.5px solid rgba(255,255,255,.12);background:rgba(28,28,30,.6);cursor:pointer}
.th2-link img{display:block;width:100%;height:220px;object-fit:cover}
.th2-link .ft{padding:9px 12px 10px;font-size:12px;color:var(--ink3)}
.th2-link .ft b{display:block;color:var(--ink);font:500 13px var(--sys);margin-top:2px}
.th2-acts{display:flex;align-items:center;gap:2px;margin:7px 0 0 -8px;color:var(--ink2)}
.th2-acts button{display:inline-flex;align-items:center;gap:4px;height:32px;padding:0 8px;border:0;background:none;border-radius:16px;color:inherit;font:13px var(--sys);font-variant-numeric:tabular-nums;cursor:pointer;transition:background .15s}
.th2-acts button:active{background:rgba(255,255,255,.08)}
.th2-acts svg{width:19px;height:19px}
.th2-acts .lk.on{color:#FF3040}
.th2-acts .lk.on svg{animation:th2-heart .5s cubic-bezier(.34,1.36,.5,1)}
.th2-acts .rp.on{color:#30D158}
.th2-acts .rp.on svg{animation:th2-spin .55s cubic-bezier(.34,1.36,.5,1)}
@keyframes th2-heart{0%{transform:scale(1)}30%{transform:scale(.72)}65%{transform:scale(1.28)}100%{transform:none}}
@keyframes th2-spin{from{transform:rotate(-180deg) scale(.7)}to{transform:none}}
.th2-burst{position:absolute;pointer-events:none;width:86px;height:86px;margin:-43px 0 0 -43px;color:#fff;filter:drop-shadow(0 4px 14px rgba(0,0,0,.45));animation:th2-burst .75s ease-out forwards;z-index:40}
@keyframes th2-burst{0%{transform:scale(.2);opacity:0}25%{transform:scale(1.15);opacity:1}55%{transform:scale(.94);opacity:1}100%{transform:scale(1.35) translateY(-22px);opacity:0}}
.th2-compose{display:flex;gap:10px;align-items:center;padding:6px 16px 12px;border-bottom:.5px solid rgba(255,255,255,.09);cursor:pointer}
.th2-compose img{width:36px;height:36px;border-radius:50%;object-fit:cover}
.th2-compose b{display:block;font:600 15px var(--sys)}
.th2-compose span{display:block;color:var(--ink3);font-size:15px}
.th2-compose:active{background:rgba(255,255,255,.03)}
.th2-rec{padding:12px 0 14px;border-bottom:.5px solid rgba(255,255,255,.09)}
.th2-rec-hd{font:600 13px var(--sys);color:var(--ink3);margin:0 16px 10px}
.th2-rec-row{display:flex;gap:8px;overflow-x:auto;padding:0 16px;scrollbar-width:none;scroll-snap-type:x mandatory;scroll-padding:0 16px}
.th2-rec-row::-webkit-scrollbar{display:none}
.th2-card{flex:0 0 148px;scroll-snap-align:start;position:relative;border-radius:12px;border:.5px solid rgba(255,255,255,.12);background:rgba(28,28,30,.55);padding:16px 10px 10px;text-align:center;transition:transform .35s var(--el,ease),opacity .3s,flex-basis .35s,padding .35s,margin .35s}
.th2-card.out{transform:scale(.8);opacity:0;flex-basis:0;padding:0;margin-left:-8px;border-width:0;overflow:hidden}
.th2-card img{width:72px;height:72px;border-radius:50%;object-fit:cover;display:block;margin:0 auto 8px}
.th2-card b{display:block;font:600 13px var(--sys);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.th2-card p{margin:2px 0 10px;font-size:12px;color:var(--ink3);height:30px;overflow:hidden;line-height:1.3}
.th2-card .x{position:absolute;top:6px;right:6px;width:22px;height:22px;border:0;background:none;color:var(--ink3);display:grid;place-items:center;cursor:pointer;padding:0}
.th2-card .x svg{width:14px;height:14px}
.th2-card .fb{width:100%;height:32px;border:0;border-radius:8px;background:#F3F3F3;color:#000;font:600 13px var(--sys);cursor:pointer;transition:background .2s,color .2s}
.th2-card .fb.on{background:transparent;color:var(--ink2);box-shadow:inset 0 0 0 .5px rgba(255,255,255,.3)}
.th2-fabwrap{position:sticky;top:106px;height:0;z-index:30;pointer-events:none}
.th2-fab{position:absolute;right:16px;top:542px;width:56px;height:56px;border-radius:28px;border:.5px solid rgba(255,255,255,.18);background:rgba(36,36,40,.72);backdrop-filter:blur(20px) saturate(170%);-webkit-backdrop-filter:blur(20px) saturate(170%);color:var(--ink);display:grid;place-items:center;box-shadow:0 10px 28px rgba(0,0,0,.4);cursor:pointer;pointer-events:auto;transform:scale(.4) translateY(30px);opacity:0;transition:transform .5s cubic-bezier(.34,1.36,.5,1),opacity .25s}
.th2-fab svg{width:24px;height:24px}
.th2-fab.on{transform:none;opacity:1}
@media (max-width:460px){.th2-fab{top:calc(100dvh - 332px)}}
.th2-views{position:sticky;top:106px;height:0;z-index:22;pointer-events:none;text-align:center}
.th2-views span{position:absolute;left:0;right:0;top:-19px;font-size:12px;color:var(--ink3)}
.th2-detail>.th2-post{flex-wrap:wrap;border-bottom:0;padding-bottom:4px}
.th2-detail>.th2-post>.th2-body{display:contents}
.th2-detail>.th2-post .th2-hd{flex:1;min-width:0;align-self:center}
.th2-detail>.th2-post .th2-tx,.th2-detail>.th2-post .th2-media,.th2-detail>.th2-post .th2-link,.th2-detail>.th2-post .th2-acts,.th2-detail>.th2-post .th2-cap{flex:0 0 100%}
.th2-detail>.th2-post .th2-tx{font-size:15px;margin-top:4px}
.th2-detail>.th2-post .th2-media{margin-right:-16px}
.th2-detail>.th2-post .th2-media img{height:270px;width:202px}
.th2-cap{font-size:12px;color:var(--ink3);margin-top:8px}
.th2-topic{display:flex;align-items:center;gap:6px;margin:4px 16px 0;padding:12px 0;border-top:.5px solid rgba(255,255,255,.09);border-bottom:.5px solid rgba(255,255,255,.09);font-size:13px;color:var(--ink3);cursor:pointer}
.th2-topic b{color:var(--ink);font-weight:600;display:inline-flex;align-items:center;gap:4px}
.th2-topic svg{width:14px;height:14px}
.th2-sort{display:flex;justify-content:space-between;align-items:center;margin:12px 16px 2px}
.th2-sort button{border:0;background:none;color:var(--ink);font:600 15px var(--sys);display:inline-flex;align-items:center;gap:2px;cursor:pointer;padding:4px 0}
.th2-sort button.r{color:var(--ink3);font:400 13px var(--sys)}
.th2-sort svg{width:15px;height:15px}
.th2-replies .th2-post{padding-top:12px}
.th2-replies .th2-tx{font-size:15px}
.th2-replybar{position:sticky;bottom:14px;z-index:25;margin:12px 12px 0;display:flex;align-items:center;gap:8px;height:48px;padding:0 6px 0 8px;border-radius:22px;background:rgba(38,38,42,.72);backdrop-filter:blur(20px) saturate(170%);-webkit-backdrop-filter:blur(20px) saturate(170%);border:.5px solid rgba(255,255,255,.14);box-shadow:0 10px 30px rgba(0,0,0,.35)}
.th2-replybar img{width:28px;height:28px;border-radius:50%;object-fit:cover}
/* AUDIT-5 P1-21: bottom scroll-edge band behind the floating reply composer (blur + fade, mirrors the top bar) */
.screen[data-page="post-detail"]::after{content:"";display:block;position:sticky;bottom:0;height:110px;margin-top:-110px;z-index:24;pointer-events:none;background:linear-gradient(to top,rgba(14,14,17,.92),rgba(14,14,17,.6) 50%,rgba(14,14,17,0));backdrop-filter:blur(12px);-webkit-backdrop-filter:blur(12px);-webkit-mask-image:linear-gradient(to top,#000 45%,transparent);mask-image:linear-gradient(to top,#000 45%,transparent)}
.th2-replybar input{flex:1;min-width:0;background:none;border:0;outline:none;color:var(--ink);font:15px var(--sys)}
.th2-replybar input::placeholder{color:var(--ink3)}
.th2-replybar button{width:34px;height:34px;border:0;background:none;color:var(--ink2);display:grid;place-items:center;cursor:pointer;border-radius:16px;padding:0}
.th2-replybar button svg{width:21px;height:21px}
.th2-new{animation:th2-in .5s cubic-bezier(.2,.9,.3,1.15) both}
@keyframes th2-in{from{opacity:0;transform:translateY(-10px)}to{opacity:1;transform:none}}
/* compose — slides up like a sheet */
.th2-cmp{min-height:calc(100% - 58px);margin-top:58px;box-shadow:0 -10px 40px rgba(0,0,0,.4);background:rgba(22,22,24,.86);border-radius:26px 26px 0 0;animation:th2-up .5s cubic-bezier(.2,.9,.3,1) both;position:relative}
@keyframes th2-up{from{transform:translateY(60px);opacity:.3}to{transform:none;opacity:1}}
.th2-cbar{display:flex;align-items:center;height:56px;padding:0 10px 0 16px;position:sticky;top:0;z-index:5;background:rgba(22,22,24,.9);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);border-radius:26px 26px 0 0}
.th2-cbar .l{border:0;background:none;color:var(--ink);font:15px var(--sys);cursor:pointer;padding:6px 0;min-width:70px;text-align:left}
.th2-cbar b{flex:1;text-align:center;font:600 15px var(--sysd)}
.th2-cbar .r{display:flex;gap:2px;min-width:70px;justify-content:flex-end}
.th2-cbar .r button{width:34px;height:34px;border:0;background:none;color:var(--ink);display:grid;place-items:center;cursor:pointer;border-radius:16px}
.th2-cbar .r svg{width:22px;height:22px}
.th2-ed{display:flex;gap:10px;padding:10px 16px 0}
.th2-rail{display:flex;flex-direction:column;align-items:center;flex:0 0 36px}
.th2-rail img{width:36px;height:36px;border-radius:50%;object-fit:cover}
.th2-rail i{flex:1;width:2px;min-height:40px;background:rgba(255,255,255,.14);border-radius:1px;margin:6px 0}
.th2-rail img.sm{width:18px;height:18px;opacity:.45}
.th2-ecol{flex:1;min-width:0}
.th2-ecol .who{display:flex;align-items:center;gap:4px;font:600 15px var(--sys)}
.th2-ecol .who button{border:0;background:none;color:var(--ink3);font:400 15px var(--sys);padding:0;cursor:pointer;display:inline-flex;align-items:center;gap:2px}
.th2-ecol .who button.set{color:#4F9DFF;font-weight:500}
.th2-ecol textarea{width:100%;min-height:44px;background:none;border:0;outline:none;resize:none;color:var(--ink);font:15px/1.45 var(--sys);padding:2px 0;margin:0}
.th2-ecol textarea::placeholder{color:var(--ink3)}
.th2-tools{display:flex;gap:4px;margin:6px 0 0 -6px;color:var(--ink3)}
.th2-tools button{width:34px;height:34px;border:0;background:none;color:inherit;display:grid;place-items:center;cursor:pointer;border-radius:16px;padding:0;transition:color .2s,transform .3s cubic-bezier(.34,1.36,.5,1)}
.th2-tools button:active{transform:scale(.85);color:var(--ink)}
.th2-tools svg{width:22px;height:22px}
.th2-add{display:flex;align-items:center;gap:10px;padding:8px 16px 0 25px;color:var(--ink3);font-size:13px;opacity:.6;cursor:pointer}
.th2-cfoot{position:sticky;bottom:0;z-index:5;display:flex;align-items:center;gap:10px;padding:12px 16px 30px;background:linear-gradient(rgba(22,22,24,0),rgba(22,22,24,.95) 30%)}
.th2-cfoot .opt{border:0;background:none;color:var(--ink3);font:13px var(--sys);display:inline-flex;align-items:center;gap:6px;cursor:pointer;padding:0}
.th2-cfoot .opt svg{width:20px;height:20px}
.th2-cfoot .cnt{font-size:12px;color:var(--ink3);margin-left:auto;font-variant-numeric:tabular-nums}
.th2-cfoot .vis{height:32px;padding:0 12px;border-radius:16px;border:.5px solid rgba(255,255,255,.2);background:none;color:var(--ink2);font:13px var(--sys);display:inline-flex;align-items:center;gap:5px;cursor:pointer}
.th2-cfoot .channel-pub{height:36px;min-width:64px;padding:0 18px;border-radius:16px;border:0;background:#F3F3F3;color:#000;font:600 15px var(--sys);cursor:pointer;transition:opacity .2s,transform .2s}
.th2-cfoot .channel-pub.off{opacity:.35;pointer-events:none}
.th2-cfoot .channel-pub:active{transform:scale(.95)}
.th2-ecol .channel-pics{margin:8px 0 0}
/* club 帖文 tab uses the same card */
.clubs-a-feed .th2-post.clubs-a-post{margin:0;padding:12px 16px 10px;border-radius:0;background:none;animation:none}
.clubs-a-feed .th2-post .clubs-a-mod{margin-top:4px}
.clubs-a-feed .th2-post .clubs-a-comments{margin-top:6px}
`;
  if (!document.getElementById('th2-css')) { const s = document.createElement('style'); s.id = 'th2-css'; s.textContent = css; document.head.appendChild(s); }

  /* ---------------- data ---------------- */
  const FACES = ['assets/member/memoji-1.webp', 'assets/member/memoji-2.webp', 'assets/member/memoji-3.webp', 'assets/avatar.jpg'];
  const cov = (n) => 'assets/topic-template/covers/' + n + '.jpg';
  T.seed = [
    { id: 'th-a', who: 'chein.official', ver: true, topic: '城市夜行', when: '23小时', face: 'assets/member/logo.webp', text: '外滩夜行本周更新：第 3 站换到老码头，夜里江面的灯最好看。你还记得第一次走这条线是哪天吗？', imgs: ['assets/fe-night.jpg', 'assets/shanghai-slice.jpg', cov('topic-old-movie')], likes: 2935, comments: 50, reposts: 136, shares: 476 },
    { id: 'th-b', who: 'ayou.film', topic: '苏州河胶片计划', when: '17小时', face: FACES[1], text: 'The morning after', imgs: ['assets/city-camera.jpg'], likes: 1483, comments: 15, reposts: 31, shares: 19 },
    { id: 'th-c', who: 'lin.walks', when: '4小时', play: { kind: 'topic', title: '异常事务局：不存在的坐标', sub: '城市定向 · 3 章 · 约 3 小时', img: cov('topic-anomaly-coordinate'), id: 't5' }, face: FACES[2], text: '研究了半个小时终于把「异常事务局」第二关解开了！提示：看路牌的背面。', imgs: [], likes: 1197, comments: 45, reposts: 3, shares: 18 },
    { id: 'th-d', who: 'chein.market', ver: true, when: '赞助内容', ad: true, face: 'assets/member/logo.webp', text: '城市通行证上线：一张卡解锁 130+ 条城市路线和限定印章。', link: { img: cov('topic-treasure-hunter'), host: '打开应用', title: '城瘾通行证 · 130+ 路线' }, likes: 20, comments: 0, reposts: 0, shares: 0 },
    { id: 'th-e', who: 'mo.hunts', topic: '街头寻味猎人', when: '1天', play: { kind: 'template', title: '招牌菜猜猜看', sub: '玩法模板 · 拍照 + 答题 · 已被改编 38 次', img: cov('game-signature-dish'), id: 'g-dish' }, face: FACES[0], text: '南翔小笼窗口排了 20 分钟，值。下一站去吃葱油拌面 🍜', imgs: ['assets/flavor-tour.jpg', cov('game-signature-dish'), cov('topic-fe-tea')], likes: 4843, comments: 31, reposts: 325, shares: 240 },
  ];
  T.recs = [
    { name: '老周', bio: '外滩夜行俱乐部主理人 · 带队 120 次', img: 'assets/member/memoji-3.webp' },
    { name: 'Kiki', bio: '苏州河摄影社 · 胶片和夜景', img: 'assets/member/memoji-1.webp' },
    { name: '小满', bio: '城市寻宝 / 解谜爱好者', img: 'assets/member/memoji-2.webp' },
    { name: '阿北', bio: '杭州 · 周末城市漫游', img: 'assets/avatar.jpg' },
  ];
  // P.data.posts (incl. ones the player just published) → thread shape
  T.fromData = (p, i) => {
    const mine = p.mine || p.who === P.data.me.name;
    return { id: p.id, who: p.who, mine, topic: p.where && p.where !== '城瘾广场' ? p.where : '', when: (p.when || '').replace(' 小时前', '小时').replace('小时前', '小时'), face: mine ? P.data.me.avatar : FACES[(i + 1) % FACES.length], text: p.text, imgs: p.pics && p.pics.length ? p.pics : (p.img ? [p.img] : []), likes: p.likes || 0, comments: p.comments || 0, reposts: p.reposts || Math.round((p.likes || 0) / 6), shares: p.shares || Math.round((p.likes || 0) / 9), fresh: p.fresh };
  };
  T.all = () => P.data.posts.map(T.fromData).concat(T.seed);
  T.byId = (id) => T.all().find((x) => x.id === id);

  /* ---------------- renderer ---------------- */
  const hashify = (t) => esc(t).replace(/#([^\s#，。！？]+)/g, '<span class="tg">#$1</span>');
  T.post = (p, o) => {
    o = o || {};
    const prof = at({ push: 'friend-profile', params: { name: p.who } });
    const open = o.noOpen ? '' : at({ push: 'post-detail', params: { id: p.id } });
    const av = p.face ? `<img class="avatar" src="${p.face}" alt="${esc(p.who)}">` : `<span class="lav" style="background:${p.color || '#555'}">${esc((p.who || '?')[0])}</span>`;
    const media = p.imgs && p.imgs.length ? `<div class="th2-media${p.imgs.length === 1 ? ' one' : ''}" data-t2="media">${p.imgs.map((m, i) => `<img src="${m}" alt="" data-i="${i}" loading="lazy">`).join('')}</div>` : '';
    const link = p.link ? `<div class="th2-link" data-t2="link" role="link"><img src="${p.link.img}" alt=""><div class="ft">${esc(p.link.host)}<b>${esc(p.link.title)}</b></div></div>` : '';
    const reply = o.replyAttr || 'data-t2="reply"';
    return `<article class="th-post th2-post${o.cls ? ' ' + o.cls : ''}" data-tid="${esc(p.id)}"${o.club ? ` data-post="${esc(p.id)}"` : ''}${o.club ? '' : open}>
      <div class="th2-av" ${prof}>${av}${p.mine || o.reply ? '' : `<button class="th2-fl" data-t2="follow" aria-label="关注 ${esc(p.who)}">${sv('plus')}</button>`}</div>
      <div class="th2-body">
        <div class="th2-hd"><b ${prof}>${esc(p.who)}</b>${p.ver ? `<span class="ver">${sv('ver', 15)}</span>` : ''}${p.topic ? `<span class="sep">${sv('chev', 13)}</span><b class="tp">${esc(p.topic)}</b>` : ''}${p.notice ? '<span class="tag">公告</span>' : ''}<time>${esc(p.when)}</time><span class="sp"></span>${o.reply ? '' : `<button class="mk" data-t2="more" aria-label="更多">${sv(o.club ? 'dots' : 'mark', 17)}</button>`}</div>
        <div class="th2-tx${o.clamp ? ' clamp' : ''}"${o.textAttr ? ' ' + o.textAttr : ''}>${hashify(p.text || '')}</div>
        ${media}${link}${p.play ? T.playCard(p.play) : ''}${o.caption ? `<div class="th2-cap">${esc(o.caption)}</div>` : ''}
        <div class="th2-acts">
          <button class="lk${p.liked ? ' on' : ''}" data-t2="like" data-n="${p.likes || 0}" aria-label="赞">${sv(p.liked ? 'heartF' : 'heart')}<span>${fmt(p.likes)}</span></button>
          <button ${reply} aria-label="回复">${sv('reply')}<span>${fmt(p.comments) || ''}</span></button>
          ${o.reply ? '' : `<button class="rp" data-t2="repost" data-n="${p.reposts || 0}" aria-label="转发">${sv('repost')}<span>${fmt(p.reposts) || ''}</span></button>
          <button data-t2="share" aria-label="分享">${sv('send')}<span>${fmt(p.shares) || ''}</span></button>`}
        </div>
        ${o.extra || ''}
      </div>
    </article>`;
  };
  // play-reference card under a post (mini-program components/cy/feed-play-card): 试玩 / 看看模板 / 改编
  T.playCard = (g) => `<div class="th2-play" role="group" aria-label="${esc((g.kind === 'topic' ? '主题' : '玩法模板') + '：' + g.title)}">
    <div class="th2-play-hd" ${at({ push: g.kind === 'topic' ? 'topic-detail' : 'template-detail', params: { id: g.id } })}><img src="${g.img}" alt=""><div><small>${g.kind === 'topic' ? '主题' : '玩法模板'}</small><b>${esc(g.title)}</b><span>${esc(g.sub)}</span></div></div>
    <div class="th2-play-acts"><button ${at({ push: g.kind === 'topic' ? 'topic-detail' : 'template-detail', params: { id: g.id } })}>试玩</button><button ${at({ push: 'template-detail', params: { id: g.id } })}>看看模板</button><button class="p" ${at({ push: 'publish-topic', params: { from: g.id } })}>改编</button></div></div>`;
  T.recsHtml = () => `<section class="th2-rec"><div class="th2-rec-hd">为你推荐</div><div class="th2-rec-row">${T.recs.map((r) => `<div class="th2-card" ${at({ push: 'friend-profile', params: { name: r.name } })}><button class="x" data-t2="rec-x" aria-label="不感兴趣">${sv('x')}</button><img src="${r.img}" alt=""><b>${esc(r.name)}</b><p>${esc(r.bio)}</p><button class="fb" data-t2="rec-follow">关注</button></div>`).join('')}</div></section>`;
  T.composeRow = (o) => `<div class="th2-compose" ${at({ push: 'post-compose', params: o || {} })} role="button" aria-label="发布帖文"><img src="${P.data.me.avatar}" alt=""><div><b>${esc(P.data.me.name)}</b><span>有什么新鲜事？</span></div></div>`;

  /* ---------------- interactions (shared) ---------------- */
  const setCount = (btn, n) => { const s = btn.querySelector('span'); if (s) s.textContent = fmt(n) || ''; };
  const like = (btn, force) => {
    if (!btn) return;
    if (force && btn.classList.contains('on')) return;
    const on = !btn.classList.contains('on');
    btn.classList.toggle('on', on);
    btn.querySelector('svg').innerHTML = on ? IC.heartF : IC.heart;
    setCount(btn, +btn.dataset.n + (on ? 1 : 0));
  };
  T.bind = (root) => {
    if (!root || root.dataset.th2) return; root.dataset.th2 = '1';
    let tapT = 0; let tapTimer = null;
    root.addEventListener('click', (e) => {
      const t = e.target.closest('[data-t2]'); if (!t || !root.contains(t)) return;
      e.stopPropagation(); e.preventDefault();
      const k = t.dataset.t2; const post = t.closest('.th2-post');
      if (k === 'like') like(t);
      else if (k === 'repost') {
        if (t.classList.contains('on')) { t.classList.remove('on'); setCount(t, +t.dataset.n); P.toast('已取消转发'); return; }
        P.openActionSheet({ items: [{ t: '转发', toast: '已转发' }, { t: '引用', push: 'post-compose' }] });
        t.classList.add('on'); setCount(t, +t.dataset.n + 1);
      } else if (k === 'reply') P.nav.push('post-detail', { id: post && post.dataset.tid });
      else if (k === 'share') P.openSheet('share');
      else if (k === 'more') P.openActionSheet({ items: [{ t: '保存', toast: '已保存' }, { t: '复制链接', toast: '链接已复制' }, { t: '不感兴趣', toast: '将减少此类内容' }, { t: '屏蔽', toast: '已屏蔽' }, { t: '举报', destructive: true, toast: '已提交举报' }] });
      else if (k === 'follow') { const on = t.classList.toggle('on'); t.innerHTML = sv(on ? 'check' : 'plus'); P.toast(on ? '已关注' : '已取消关注'); }
      else if (k === 'link') P.toast('打开应用：城瘾通行证');
      else if (k === 'rec-x') { const c = t.closest('.th2-card'); c.classList.add('out'); setTimeout(() => c.remove(), 380); }
      else if (k === 'rec-follow') { const on = t.classList.toggle('on'); t.textContent = on ? '已关注' : '关注'; }
      else if (k === 'media') {
        const im = e.target.closest('img'); if (!im) return;
        const now = Date.now();
        if (now - tapT < 300) { // double tap → heart burst + like
          clearTimeout(tapTimer); tapT = 0;
          const r = root.getBoundingClientRect();
          const b = document.createElement('div'); b.className = 'th2-burst'; b.innerHTML = sv('heartF', 86);
          b.style.left = (e.clientX - r.left) + 'px'; b.style.top = (e.clientY - r.top + root.scrollTop) + 'px';
          root.appendChild(b); setTimeout(() => b.remove(), 800);
          like(post && post.querySelector('[data-t2="like"]'), true);
          return;
        }
        tapT = now;
        const srcs = [...t.querySelectorAll('img')].map((x) => x.getAttribute('src'));
        tapTimer = setTimeout(() => { if (CH && CH.viewer) CH.viewer(srcs, +im.dataset.i || 0); }, 300);
      }
    }, true);
  };

  /* ---------------- 帖文 feed ---------------- */
  const feed = P.pages['post-feed'];
  if (feed) {
    Object.assign(feed, {
      large: false,
      states: ['normal', 'loading', 'empty', 'error', 'signed-out', 'refreshing'],
      nav: { title: '帖文', right: [{ icon: 'search', label: '搜索', on: { push: 'search' } }] },
      render: ({ state }) => {
        if (state === 'signed-out') return ui.signedOut({ title: '登录后查看帖文', detail: '登录后查看和发布帖文' });
        const fab = `<div class="th2-fabwrap"><button class="th2-fab" ${at({ push: 'post-compose' })} aria-label="发帖">${sv('plus', 24)}</button></div>`;
        const store = `<div class="card" data-push="market" style="margin:12px 16px;padding:14px 16px;display:flex;gap:12px;align-items:center"><div style="flex:1"><b>上海通票</b><div class="small muted">5 个主题</div><div style="margin-top:8px;display:flex;gap:6px;flex-wrap:wrap"><span class="chip">外滩夜行档案</span><span class="chip">城市相机</span><span class="chip">高温末日逃生</span></div></div><div style="text-align:right"><b>¥99.00</b><div class="tiny" style="margin-top:4px">获取通票</div></div></div>`;
        if (state === 'loading') return fab + T.composeRow() + ui.skeleton('list');
        // state gap (create area): the feed request can fail — keep compose reachable, one retry
        if (state === 'error') return fab + T.composeRow() + ui.error({ title: '动态加载失败', detail: '动态加载失败，请重试' });
        if (state === 'empty') return fab + T.composeRow() + ui.empty({ icon: 'bubble', title: '还没有帖文', action: { label: '发帖', on: { push: 'post-compose' } } });
        const list = T.all();
        const fresh = list.filter((p) => p.fresh);
        const rest = list.filter((p) => !p.fresh);
        const ordered = fresh.concat([rest.find((p) => p.id === 'th-a')].filter(Boolean), rest.filter((p) => p.id !== 'th-a'));
        const html = ordered.map((p, i) => T.post(p) + (i === 1 ? T.recsHtml() : '')).join('');
        const refreshing = state === 'refreshing' ? '<div class="banner" style="margin:12px 16px">正在更新帖文</div>' : '';
        return `${fab}${refreshing}${store}${T.composeRow()}${html}<div style="height:24px"></div>`;
      },
      bind: (root, ctx) => {
        T.bind(root);
        const fab = root.querySelector('.th2-fab');
        if (fab) root.addEventListener('scroll', () => fab.classList.toggle('on', root.scrollTop > 160), { passive: true });
        if (ctx.state === 'refreshing') setTimeout(() => { if (root.isConnected) P.nav.setState('normal'); }, 1200);
      },
    });
    P.stateNames = P.stateNames || {};
    if (!P.stateNames.refreshing) P.stateNames.refreshing = '刷新中';
  }

  /* ---------------- 帖文详情 (帖文) ---------------- */
  const det = P.pages['post-detail'];
  if (det) {
    const origRender = det.render; const origBind = det.bind;
    const DELEGATE = ['loading', 'error', 'gone', 'missing', 'closed', 'empty', 'signed-out'];
    const LONGTXT = '周六跟着「苏州河胶片计划」走了一整天，记录一下。\n\n第一站四行仓库：西墙的弹孔在下午三点的斜光里特别清楚，建议 400 度的胶卷，光圈 f/8，站在河对岸往回拍。\n\n第二站沿河往西走到 M50，老厂房和涂鸦很多，路线里标的那家咖啡馆二楼窗边能看到河。\n\n第三站长寿路桥，日落时分桥下的倒影绝了。\n\n终点天已经黑了，河边的灯一盏盏亮起来。最后打卡拿到了限定印章，下次想试试夜间版本！';
    const detPost = (params, state) => {
      const id = params.id || 'th-a';
      let p = T.byId(id);
      let comments = null;
      if (!p && CH.postData) { const d = CH.postData(id); p = T.fromData(d.post, 0); p.imgs = d.pics || p.imgs; }
      if (CH.postData && P.data.posts.find((x) => x.id === id)) comments = CH.postData(id).comments;
      p = Object.assign({}, p || T.seed[0]);
      if (state === 'no-media') p.imgs = [];
      if (state === 'long-value') p.text = LONGTXT;
      return { p, comments };
    };
    const replyOf = (m, i) => {
      if (m.deleted) return '';
      const who = m.who === 'me' ? P.data.me.name : (CH.person ? CH.person(m.who).name : m.who);
      const face = m.who === 'me' ? P.data.me.avatar : (CH.person && CH.person(m.who).avatar) || FACES[i % FACES.length];
      return T.post({ id: m.id, who, face, when: (m.time || '').split(' ').pop(), text: m.text + ((m.subs || []).map((s) => '\n↳ ' + (s.who === 'me' ? P.data.me.name : CH.person(s.who).name) + '：' + s.text).join('')), likes: m.likes || 0, liked: m.liked, comments: (m.subs || []).length, mine: m.who === 'me' }, { reply: true, noOpen: true });
    };
    const SEED_REPLIES = [
      { id: 'r1', who: 'lemira_88', face: FACES[0], when: '2小时', text: '每年都想来一次，这条线越走越喜欢 ❤️', likes: 12 },
      { id: 'r2', who: 'parkera16', face: FACES[2], when: '3小时', text: 'Wow these are amazing', likes: 4 },
      { id: 'r3', who: 'matt.ong', face: FACES[1], when: '5小时', text: '第三张是哪里拍的？', likes: 1 },
    ];
    Object.assign(det, {
      large: false,
      nav: (ctx) => (DELEGATE.includes(ctx.state) ? { title: '' } : { title: P.lang() === 'en' ? 'Post' : '帖文', right: [{ icon: 'bell', label: '通知', on: { toast: '已开启这条帖文的通知' } }, { icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '复制链接', toast: '链接已复制' }, { t: '不感兴趣', toast: '将减少此类内容' }, { t: '举报', destructive: true, toast: '已提交举报' }] } } }] }),
      render: (ctx) => {
        const { state, params } = ctx;
        if (DELEGATE.includes(state)) return origRender(ctx);
        const { p, comments } = detPost(params, state);
        const views = fmt(Math.max(1200, (p.likes || 1) * 28)) + ' 次浏览';
        let replies;
        if (state === 'comments-empty') replies = `<div class="state-box" style="border:0;margin:20px 24px;padding:20px"><b style="font-size:15px">还没有回复</b><p>来做第一个回复的人</p></div>`;
        else if (state === 'comments-error') replies = ui.error({ title: '回复没能加载', on: { busy: '', 'busy-then': { state: 'normal' } } });
        else replies = (comments ? comments.map(replyOf).join('') : SEED_REPLIES.map((r) => T.post(r, { reply: true, noOpen: true })).join(''));
        const topic = p.topic || '城市漫游';
        return `<div class="th2-views"><span>${views}</span></div><div class="th2-detail">
          ${T.post(p, { noOpen: true, caption: p.imgs && p.imgs.length ? topic : '' })}
          <div class="th2-topic" ${at({ push: 'search' })}><b>${sv('search')}${esc(topic)}</b>· ${fmt(5143)} 篇帖文 ${sv('chev')}</div>
          <div class="th2-sort"><button data-t2s="sort">最相关 ${sv('down')}</button><button class="r" ${at({ push: 'notifications' })}>查看动态 ${sv('chev')}</button></div>
          <div class="th2-replies" data-replies>${replies}</div></div>
          <div style="height:30px"></div>
          <div class="th2-replybar"><img src="${P.data.me.avatar}" alt=""><input data-t2-in placeholder="回复 ${esc(p.who)}…" aria-label="添加回复" enterkeyhint="send"><button data-t2s="pic" aria-label="图片">${sv('image')}</button><button data-t2s="gif" aria-label="GIF">${sv('gif')}</button><button ${at({ push: 'post-compose' })} aria-label="展开编辑">${sv('expand')}</button></div>`;
      },
      bind: (root, ctx) => {
        if (DELEGATE.includes(ctx.state)) { if (origBind) origBind(root, ctx); return; }
        T.bind(root);
        const inp = root.querySelector('[data-t2-in]');
        const send = () => {
          const v = inp.value.trim(); if (!v) return;
          const box = root.querySelector('[data-replies]');
          const sb = box.querySelector('.state-box'); if (sb) sb.remove();
          box.insertAdjacentHTML('afterbegin', T.post({ id: 'r' + Date.now(), who: P.data.me.name, face: P.data.me.avatar, when: '刚刚', text: v, likes: 0, comments: 0, mine: true }, { reply: true, noOpen: true, cls: 'th2-new' }));
          inp.value = '';
          const rb = root.querySelector('.th2-detail .th2-post [data-t2="reply"]'); if (rb) { const s = rb.querySelector('span'); s.textContent = fmt((parseInt(s.textContent.replace(/,/g, ''), 10) || 0) + 1); }
          P.toast('已回复');
        };
        inp.addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); send(); } });
        root.addEventListener('click', (e) => {
          const t = e.target.closest('[data-t2s]'); if (!t) return;
          e.stopPropagation();
          const k = t.dataset.t2s;
          if (k === 'sort') P.openActionSheet({ title: '排序方式', items: [{ t: '最相关', toast: '按最相关排序' }, { t: '最新', toast: '按最新排序' }] });
          else if (k === 'pic') P.toast('打开相册');
          else if (k === 'gif') P.toast('搜索 GIF');
        });
      },
    });
  }

  /* ---------------- 新建帖文 (compose) ---------------- */
  const cmp = P.pages['post-compose'];
  if (cmp) {
    const origRender = cmp.render;
    const VIS = ['公开', '仅关注的人', '仅俱乐部成员', '仅自己可见'];
    Object.assign(cmp, {
      large: false,
      title: '新建帖文',
      render: (ctx) => {
        const { state, params } = ctx;
        if (state === 'signed-out' || state === 'success' || state === 'review') return origRender(ctx);
        const editId = params.edit || (state === 'edit' ? 'p1' : null);
        const c = CH.compose;
        if (state === 'draft' && !c.text) Object.assign(c, { text: CH.drafts[0].text, pics: ['assets/fe-night.jpg'], place: '老码头' });
        const text = editId ? (P.data.posts.find((p) => p.id === editId) || { text: '' }).text : c.text;
        const busy = state === 'submitting';
        const can = !!(text.trim() || c.pics.length);
        const club = params.clubId && P.data.clubs ? (P.data.clubs.find((x) => x.id === params.clubId) || {}).name : '';
        const topicLbl = c.topic || c.club || club;
        const pics = c.pics.map((s, i) => `<div class="channel-pic"><img src="${s}" alt="" ${CH.act('cmpView', i)}><button class="channel-x" ${CH.act('cmpPicDel', i)} aria-label="删除这张图片">${P.icon('xmark', 11)}</button></div>`).join('');
        const chip = (ic, v, k) => `<span class="channel-chip" ${CH.act('cmpChip', k)} role="button">${P.icon(ic, 15)}${esc(v)}<button class="cx" ${CH.act('cmpClear', k)} aria-label="清除${esc(v)}">${P.icon('xmark', 10)}</button></span>`;
        const chips = (c.place ? chip('pin', c.place, 'place') : '') + (c.activity ? chip('flag', c.activity, 'activity') : '');
        return `<div class="th2-cmp">
          <div class="th2-cbar"><button class="l" ${CH.act('cmpCancel', !!editId)}>取消</button><b>${editId ? '编辑帖文' : '新建帖文'}</b><span class="r">${editId ? '' : `<button data-sheet="drafts" aria-label="草稿箱">${sv('draft')}</button>`}<button ${at({ asheet: { items: [{ t: '定时发布', toast: '已设置：今天 19:00 发布' }, { t: '添加地点', chanact: 'cmpPlace' }, { t: '关联活动', sheet: 'activity' }, { t: '发到俱乐部', sheet: 'club' }] } })} aria-label="更多">${sv('more')}</button></span></div>
          ${state === 'failed' ? `<div class="banner err" style="margin:6px 16px 0">${P.icon('warn', 16)}发布失败：网络开小差了 <button class="link" style="margin-left:auto" ${CH.act('cmpPublish', editId)}>重试</button></div>` : ''}
          <div class="th2-ed"><div class="th2-rail"><img src="${P.data.me.avatar}" alt=""><i></i><img class="sm" src="${P.data.me.avatar}" alt=""></div>
            <div class="th2-ecol"><div class="who">${esc(P.data.me.name)}${editId ? '' : `<span class="sep" style="color:var(--ink3);display:inline-flex">${sv('chev', 13)}</span><button class="${topicLbl ? 'set' : ''}" data-sheet="topic">${esc(topicLbl || '社群或话题')}</button>`}</div>
              <textarea data-cmp-text maxlength="8000" placeholder="有什么新鲜事？" aria-label="帖文内容">${esc(text)}</textarea>
              ${editId ? '<div class="tiny faint">编辑时只能修改正文</div>' : `<div class="channel-pics" data-cmp-pics>${pics}</div><div class="channel-chips" data-cmp-chips>${chips}</div>
              <div class="th2-tools"><button ${CH.act('cmpAddPic')} aria-label="图片">${sv('image')}</button><button ${CH.act('cmpAddPic')} aria-label="贴纸">${sv('sticker')}</button><button data-toast="搜索 GIF" aria-label="GIF">${sv('gif')}</button><button data-toast="添加音乐" aria-label="音乐">${sv('music')}</button><button ${CH.act('cmpPlace')} aria-label="更多">${sv('more')}</button></div>`}
            </div></div>
          ${editId ? '' : '<div class="th2-add" data-toast="已添加一段帖文">添加到帖文</div>'}
          <div style="height:260px"></div>
          <div class="th2-cfoot channel-cmp-foot"><button class="opt" ${CH.act('cmpVis')}>${sv('opts')}帖子选项</button>${editId ? '' : `<button class="vis" ${CH.act('cmpVis')} aria-label="谁可以看">${P.icon(c.vis === 3 ? 'lock' : 'globe', 14)}<span data-vis>${VIS[c.vis] || '公开'}</span></button>`}<span class="cnt" data-cmp-count>${text.length}/8000</span><button class="channel-pub${can ? '' : ' off'}${busy ? ' busy' : ''}" data-pub ${CH.act('cmpPublish', editId)}>${busy ? '' : editId ? '保存' : '发布'}</button></div>
        </div>`;
      },
    });
  }
})(window.Proto);
