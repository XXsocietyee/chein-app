/* Lane proto-channel · shared module: lane CSS, the messaging store, the chat engine (send / scripted reply /
   long-press menu / attachments / voice), the image viewer, custom actions and small runtime wrappers around the
   core 频道 and 俱乐部 roots (unread badges, created/left channels, newly published posts).
   Loaded before the other pages/channel/*.js files (underscore sorts first). */
(function (P) {
  'use strict';
  const { ui, esc } = P;
  const I = P.icon;
  const img = (n) => 'assets/' + n;
  const CH = (P.chan = {});

  /* ---------------- icons this lane adds ---------------- */
  Object.assign(P.icons, {
    mic: '<rect x="9" y="3" width="6" height="11" rx="3" fill="currentColor"/><path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M5.5 11a6.5 6.5 0 0 0 13 0M12 17.5V21"/>',
    image: '<rect x="3" y="4.5" width="18" height="15" rx="3" fill="none" stroke="currentColor" stroke-width="2"/><circle cx="8.5" cy="9.5" r="1.8" fill="currentColor"/><path fill="currentColor" d="m4 18 5-5 3 3 3-4 5 6z"/>',
    keyboard: '<rect x="2.5" y="6" width="19" height="12" rx="2.5" fill="none" stroke="currentColor" stroke-width="2"/><path stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M6 10h.01M9.3 10h.01M12.6 10h.01M16 10h.01M7.5 14h9"/>',
    reply: '<path fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" d="M9.5 6 4 11.5 9.5 17M4.5 11.5H14a6 6 0 0 1 6 6v1"/>',
    copy: '<rect x="8" y="8" width="12" height="12" rx="2.5" fill="none" stroke="currentColor" stroke-width="2"/><path fill="none" stroke="currentColor" stroke-width="2" d="M16 5.5V5a1.5 1.5 0 0 0-1.5-1.5h-9A1.5 1.5 0 0 0 4 5v9.5A1.5 1.5 0 0 0 5.5 16H6"/>',
    undo: '<path fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" d="M8 5 4 9l4 4M4.5 9H14a5.5 5.5 0 0 1 0 11H9"/>',
    comment: '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round" d="M12 4c4.7 0 8.5 3.1 8.5 7s-3.8 7-8.5 7c-.9 0-1.7-.1-2.5-.3L5 19.5l1.1-3.6C4.6 14.6 3.5 12.9 3.5 11c0-3.9 3.8-7 8.5-7z"/>',
    'heart-o': '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round" d="M12 19.8s-7.5-4.4-7.5-10.2A4.2 4.2 0 0 1 12 7a4.2 4.2 0 0 1 7.5 2.6c0 5.8-7.5 10.2-7.5 10.2z"/>',
    'star-o': '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round" d="m12 3.8 2.5 5.1 5.6.8-4 4 .9 5.6-5-2.6-5 2.6.9-5.6-4-4 5.6-.8z"/>',
    'bell-slash': '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" d="M6 16v-5a6 6 0 0 1 9.5-4.9M18 11v5l1.5 2H8M10 20.5h4M3.5 3.5l17 17"/>',
    send: '<path fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round" d="M12 19V5M6 11l6-6 6 6"/>',
    hash: '<path stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M9.5 4 8 20M16 4l-1.5 16M4.5 9h16M3.5 15h16"/>',
    globe: '<circle cx="12" cy="12" r="9" fill="none" stroke="currentColor" stroke-width="1.9"/><path fill="none" stroke="currentColor" stroke-width="1.6" d="M3 12h18M12 3c2.6 2.6 3.8 5.6 3.8 9s-1.2 6.4-3.8 9c-2.6-2.6-3.8-5.6-3.8-9S9.4 5.6 12 3z"/>',
    draft: '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round" d="M6 3.5h8.5L19 8v12.5H6zM14 3.5V8.5h5M9 13h7M9 16.5h5"/>',
    megaphone: '<path fill="currentColor" d="M3 10v4a1 1 0 0 0 1 1h2l1.5 5h2.5l-1.4-5H9l9 4.5V5.5L9 10H4a1 1 0 0 0-1 1z"/><path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" d="M20.5 10v4"/>',
    smile: '<circle cx="12" cy="12" r="9" fill="none" stroke="currentColor" stroke-width="1.9"/><circle cx="9" cy="10" r="1.2" fill="currentColor"/><circle cx="15" cy="10" r="1.2" fill="currentColor"/><path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" d="M8.5 14.2a4.2 4.2 0 0 0 7 0"/>',
    'person-plus': '<circle cx="10" cy="8" r="3.8" fill="currentColor"/><path fill="currentColor" d="M3 20c.7-3.8 3.5-6 7-6s6.3 2.2 7 6z"/><path stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M19 7v6M16 10h6"/>',
    minus: '<path stroke="currentColor" stroke-width="2.4" stroke-linecap="round" d="M5 12h14"/>',
    door: '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round" d="M13 3.5H6.5v17H13M10.5 12H21M17.5 8.5 21 12l-3.5 3.5"/>',
  });

  /* ---------------- extra state names ---------------- */
  Object.assign(P.stateNames, {
    'long-value': '长文本', 'no-media': '无媒体', keyboard: '键盘弹起', blocked: '已拉黑', system: '系统通知', missing: '缺参数',
    gone: '链接失效', muted: '已免打扰', owner: '群主视角', banned: '被禁言', 'comments-empty': '无评论', 'comments-error': '评论加载失败',
    edit: '编辑', outbox: '发件箱', 'refresh-error': '刷新失败', voice: '语音输入', following: '已关注', readonly: '只读频道',
    'load-more': '加载更早', invites: '有邀请', 'not-member': '未加入',
  });

  /* ---------------- lane CSS ---------------- */
  const css = `
.channel-hero{position:sticky;top:106px;z-index:19;text-align:center;font:700 17px var(--sysd);padding:0 0 18px;margin-top:-8px;background:linear-gradient(rgba(10,10,11,.0),rgba(10,10,11,0));transition:background .25s}
.screen.scrolled .channel-hero{background:linear-gradient(rgba(14,14,16,.78) 40%,rgba(14,14,16,0));-webkit-backdrop-filter:blur(20px);backdrop-filter:blur(20px);-webkit-mask-image:linear-gradient(#000 60%,transparent);mask-image:linear-gradient(#000 60%,transparent)}
.channel-hero small{display:block;font:500 12px var(--sys);color:var(--ink3);margin-top:2px}
.channel-wrap{min-height:calc(100% - 106px);display:flex;flex-direction:column}
.channel-msgs{flex:1;padding:4px 14px 14px}
.channel-loadmore{display:block;margin:6px auto 10px;background:none;border:0;color:var(--link);font:13px var(--sys);cursor:pointer;padding:6px 10px}
.channel-loadmore.busy{color:var(--ink3);pointer-events:none}
.channel-time{text-align:center;color:var(--ink3);font-size:12px;margin:16px 0 6px}
.channel-sysline{text-align:center;color:var(--ink3);font-size:12px;margin:10px auto;max-width:80%}
.channel-sysline button{background:none;border:0;color:var(--link);font:inherit;cursor:pointer;padding:0 0 0 4px}
.channel-row{display:flex;gap:9px;margin:12px 0;align-items:flex-start;position:relative}
.channel-row.me{justify-content:flex-end}
.channel-row .av{width:34px;height:34px;border-radius:50%;object-fit:cover;flex:0 0 auto;cursor:pointer;background:var(--raised);display:grid;place-items:center;font:700 13px var(--sysd);color:#fff;border:.5px solid var(--line)}
.channel-col{display:flex;flex-direction:column;max-width:257px;min-width:0}
.channel-row.me .channel-col{align-items:flex-end}
.channel-who{font-size:12px;color:var(--ink3);margin:0 2px 4px}
.channel-who b{color:var(--ink2);font-weight:600}
.channel-role{font:600 12px var(--sys);padding:1px 5px;border-radius:5px;background:rgba(255,159,10,.18);color:#FFB340;margin-left:4px}
.channel-bubble{padding:10px 13px;border-radius:4px 15px 15px 15px;background:var(--raised);font-size:15px;line-height:1.45;word-break:break-word;white-space:pre-wrap;cursor:default;user-select:none;-webkit-user-select:none;transition:transform .25s var(--spring),filter .2s;position:relative;touch-action:manipulation}
.channel-row.me .channel-bubble{border-radius:15px 4px 15px 15px;background:#F8F8F8;color:#0A0A0A}
.channel-bubble.pressing{transform:scale(.96);filter:brightness(1.2)}
.channel-bubble.img{padding:0;overflow:hidden;background:var(--elev);cursor:zoom-in}
.channel-bubble.img img{display:block;width:180px;height:auto;max-height:240px;object-fit:cover}
.channel-bubble .up{position:absolute;inset:0;background:rgba(0,0,0,.45);display:grid;place-items:center;color:#fff;font:600 13px var(--sys)}
.channel-bubble .mention{color:var(--link);font-weight:600}
.channel-row.me .channel-bubble .mention{color:#0060DF}
.channel-quote{font-size:12px;color:var(--ink3);background:rgba(255,255,255,.06);border-left:2px solid var(--strong);border-radius:8px;padding:5px 8px;margin:0 0 5px;max-width:257px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;cursor:pointer}
.channel-reacts{display:flex;gap:4px;margin-top:4px}
.channel-reacts span{font-size:12px;background:var(--elev);border:.5px solid var(--line);border-radius:100px;padding:1px 7px;cursor:pointer;animation:channel-pop .35s var(--spring)}
.channel-reacts span.mine{border-color:var(--link);background:rgba(10,132,255,.16)}
.channel-state{align-self:center;margin:0 2px;flex:0 0 auto}
.channel-spin{width:16px;height:16px;border-radius:50%;border:2px solid var(--ink3);border-right-color:transparent;animation:spin .8s linear infinite;display:block}
.channel-fail{background:none;border:0;color:var(--red);cursor:pointer;padding:4px;display:grid}
.channel-read{font-size:12px;color:var(--ink3);margin:3px 2px 0}
.channel-send-in{animation:channel-send .5s var(--spring) both;transform-origin:100% 100%}
.channel-recv-in{animation:channel-recv .45s var(--spring) both;transform-origin:0 0}
@keyframes channel-send{from{opacity:0;transform:translate(24px,28px) scale(.55)}to{opacity:1;transform:none}}
@keyframes channel-recv{from{opacity:0;transform:translateY(10px) scale(.8)}to{opacity:1;transform:none}}
@keyframes channel-pop{from{transform:scale(.4);opacity:0}to{transform:none;opacity:1}}
.channel-typing{display:inline-flex;gap:4px;padding:13px 14px;border-radius:4px 15px 15px 15px;background:var(--raised)}
.channel-typing i{width:7px;height:7px;border-radius:50%;background:var(--ink3);animation:channel-dot 1.2s infinite ease-in-out}
.channel-typing i:nth-child(2){animation-delay:.15s}.channel-typing i:nth-child(3){animation-delay:.3s}
@keyframes channel-dot{0%,60%,100%{transform:translateY(0);opacity:.5}30%{transform:translateY(-5px);opacity:1}}
.channel-card{width:240px;border-radius:16px;background:var(--elev);border:.5px solid var(--line);overflow:hidden;cursor:pointer;transition:transform .2s var(--spring)}
.channel-card:active{transform:scale(.97)}
.channel-card .cv{height:120px;background:center/cover var(--raised);position:relative}
.channel-card .flag{position:absolute;left:10px;top:10px}
.channel-card .bd{padding:10px 12px;display:flex;gap:10px;align-items:center}
.channel-card .bd b{display:block;font:600 15px var(--sysd)}
.channel-card .bd span{display:block;font-size:12px;color:var(--ink3);margin-top:2px}
.channel-card .ft{border-top:.5px solid var(--line);padding:9px 12px;font-size:13px;color:var(--ink2)}
.channel-card .pinic{width:36px;height:36px;border-radius:8px;background:rgba(10,132,255,.18);color:#64A8FF;display:grid;place-items:center;flex:0 0 auto}
.channel-voice{display:flex;align-items:center;gap:8px;min-width:92px;cursor:pointer}
.channel-voice .bars{display:flex;gap:2px;align-items:center;height:16px}
.channel-voice .bars i{width:3px;border-radius:2px;background:currentColor;opacity:.8}
.channel-voice.playing .bars i{animation:channel-bar .6s infinite ease-in-out alternate}
.channel-voice .bars i:nth-child(2n){animation-delay:.2s}.channel-voice .bars i:nth-child(3n){animation-delay:.4s}
@keyframes channel-bar{from{transform:scaleY(.35)}to{transform:scaleY(1)}}
.channel-unplayed{width:7px;height:7px;border-radius:50%;background:var(--red);align-self:center}
.channel-notice{display:flex;gap:12px;padding:16px 16px;border-bottom:.5px solid var(--line);cursor:pointer}
.channel-notice .ic{width:54px;height:54px;border-radius:50%;background:var(--raised);display:grid;place-items:center;flex:0 0 auto}
.channel-notice .tp{display:flex;justify-content:space-between;gap:8px;margin-bottom:4px}
.channel-notice .tp b{font:600 15px var(--sysd)}.channel-notice .tp span{font-size:12px;color:var(--ink3)}
.channel-notice p{margin:0;font-size:13px;color:var(--ink2);display:-webkit-box;-webkit-line-clamp:3;-webkit-box-orient:vertical;overflow:hidden}
.channel-notice.open p{-webkit-line-clamp:unset;display:block}
.channel-notice .btns{display:flex;gap:8px;margin-top:10px}
.channel-entry{display:flex;align-items:center;gap:8px;margin:4px 16px 8px;padding:14px 16px;border-radius:12px;background:var(--elev);cursor:pointer}
.channel-entry b{flex:1;font-weight:500}
.channel-composer{position:sticky;bottom:0;z-index:18;background:var(--surface);border-top:.5px solid var(--strong);padding:8px 12px 30px}
.channel-composer .bar{display:flex;gap:8px;align-items:flex-end}
.channel-cbtn{width:42px;height:42px;border-radius:22px;border:0;background:var(--raised);color:var(--ink);display:grid;place-items:center;cursor:pointer;flex:0 0 auto;transition:transform .2s var(--spring)}
.channel-cbtn:active{transform:scale(.88)}
.channel-cbtn.rot svg{transform:rotate(45deg)}
.channel-cbtn svg{transition:transform .3s var(--spring)}
.channel-field{flex:1;min-width:0;min-height:42px;border-radius:22px;background:var(--elev);border:.5px solid var(--line);display:flex;align-items:flex-end;padding:3px 3px 3px 14px}
.channel-field textarea{flex:1;min-width:0;width:0;background:none;border:0;outline:none;color:var(--ink);font:15px/1.35 var(--sys);resize:none;padding:8px 0;max-height:110px;min-height:22px;height:36px}
.channel-field textarea::placeholder{color:var(--ph)}
.channel-sendbtn{width:36px;height:36px;border-radius:16px;border:0;background:var(--strong);color:var(--ink3);display:grid;place-items:center;cursor:pointer;flex:0 0 auto;transition:background .2s,color .2s,transform .2s var(--spring)}
.channel-sendbtn.on{background:#F8F8F8;color:#0A0A0A}
.channel-sendbtn:active{transform:scale(.85)}
.channel-hold{flex:1;height:42px;border-radius:22px;border:0;background:var(--elev);color:var(--ink);font:600 15px var(--sys);cursor:pointer;user-select:none;-webkit-user-select:none;touch-action:none}
.channel-hold.rec{background:var(--strong)}
.channel-replybar{display:flex;align-items:center;gap:8px;margin:0 2px 8px;padding:8px 10px;border-radius:12px;background:var(--elev);font-size:13px;color:var(--ink2);animation:channel-recv .3s var(--spring)}
.channel-replybar span{flex:1;min-width:0;overflow:hidden;white-space:nowrap;text-overflow:ellipsis}
.channel-replybar button{background:none;border:0;color:var(--ink3);cursor:pointer;display:grid}
.channel-tip{text-align:center;font-size:13px;color:var(--ink3);padding:12px 8px 2px}
.channel-tip button{background:none;border:0;color:var(--link);font:inherit;cursor:pointer}
.channel-kb{margin:10px -12px -30px;background:#2b2b2e;padding:8px 4px 30px;display:flex;flex-direction:column;gap:9px}
.channel-kb div{display:flex;gap:5px;justify-content:center}
.channel-kb button{height:42px;min-width:32px;flex:0 1 34px;border-radius:8px;border:0;background:#6b6b6f;color:#fff;font:400 20px var(--sys);cursor:pointer}
.channel-kb button.w{flex:0 1 52px;background:#47474a;font-size:13px}.channel-kb button.sp{flex:1 1 auto;max-width:190px;font-size:15px}
.channel-kb button:active{background:#9a9a9e}
.channel-kb button.kb-send{background:#47474a;color:rgba(255,255,255,.45);transition:background .15s,color .15s}
.channel-kb button.kb-send.on{background:#F8F8F8;color:#0A0A0A}
.channel-pinned{position:sticky;top:106px;z-index:19;display:flex;gap:10px;align-items:center;margin:0 12px 6px;padding:10px 12px;border-radius:12px;background:var(--glass-strong);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);border:.5px solid var(--glass-edge);cursor:pointer;font-size:13px}
.channel-pinned .tx{flex:1;min-width:0}.channel-pinned .tx b{display:block;font-size:12px;color:var(--orange)}
.channel-pinned .tx span{display:block;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;color:var(--ink2)}
.channel-ctx{position:absolute;inset:0;z-index:72;background:rgba(0,0,0,.35);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);opacity:0;transition:opacity .22s}
.channel-ctx.on{opacity:1}
.channel-ctx .clone{position:absolute;transition:transform .35s var(--spring);pointer-events:none}
.channel-ctx.on .clone{transform:scale(1.04)}
.channel-ctx .reacts{position:absolute;display:flex;gap:2px;padding:6px 8px;border-radius:100px;background:var(--glass-strong);border:.5px solid var(--glass-edge);transform:scale(.6);opacity:0;transition:transform .35s var(--spring),opacity .2s}
.channel-ctx .reacts button{width:38px;height:38px;border:0;background:none;font-size:20px;cursor:pointer;border-radius:16px;transition:transform .2s var(--spring)}
.channel-ctx .reacts button:active{transform:scale(1.3)}
.channel-ctx .menu{position:absolute;width:236px;border-radius:16px;overflow:hidden;background:var(--glass-strong);border:.5px solid var(--glass-edge);transform:scale(.6);opacity:0;transition:transform .35s var(--spring),opacity .2s}
.channel-ctx.on .menu,.channel-ctx.on .reacts{transform:none;opacity:1}
.channel-ctx .menu button{display:flex;width:100%;align-items:center;justify-content:space-between;height:46px;padding:0 16px;border:0;background:none;color:var(--ink);font:400 15px var(--sys);cursor:pointer}
.channel-ctx .menu button+button{border-top:.5px solid var(--line)}
.channel-ctx .menu button:active{background:rgba(255,255,255,.08)}
.channel-ctx .menu button.destructive{color:var(--red)}
.sheet.cover .channel-viewer.in-cover{z-index:0}
.channel-viewer{position:absolute;inset:0;z-index:80;background:#000;display:flex;flex-direction:column;opacity:0;transition:opacity .25s}
.channel-viewer.on{opacity:1}
.channel-viewer .top{height:106px;padding:54px 16px 0;display:flex;align-items:center;justify-content:space-between}
.channel-viewer .stage{flex:1;display:flex;overflow-x:auto;scroll-snap-type:x mandatory;scrollbar-width:none}
.channel-viewer .stage::-webkit-scrollbar{display:none}
.channel-viewer .stage div{flex:0 0 100%;scroll-snap-align:center;display:grid;place-items:center}
.channel-viewer .stage img{max-width:100%;max-height:100%;transform:scale(.9);transition:transform .35s var(--spring)}
.channel-viewer.on .stage img{transform:none}
.channel-viewer .foot{height:110px;display:flex;justify-content:center;gap:12px;align-items:flex-start;padding-top:12px}
.channel-rec{position:absolute;left:50%;top:42%;z-index:75;transform:translate(-50%,-50%) scale(.8);opacity:0;pointer-events:none;width:180px;padding:22px 16px;border-radius:28px;background:var(--glass-strong);backdrop-filter:blur(30px);-webkit-backdrop-filter:blur(30px);border:.5px solid var(--glass-edge);text-align:center;transition:transform .3s var(--spring),opacity .2s}
.channel-rec.on{opacity:1;transform:translate(-50%,-50%)}
.channel-rec .wave{display:flex;gap:3px;justify-content:center;align-items:center;height:40px;margin-bottom:10px}
.channel-rec .wave i{width:4px;height:100%;border-radius:2px;background:var(--green);animation:channel-bar .5s infinite ease-in-out alternate}
.channel-rec .wave i:nth-child(2n){animation-delay:.15s}.channel-rec .wave i:nth-child(3n){animation-delay:.3s}
.channel-rec b{display:block;font:600 20px var(--mono)}.channel-rec span{font-size:12px;color:var(--ink2)}
.channel-rec.cancel .wave i{background:var(--red)}
.channel-conv{position:relative;overflow:hidden}
.channel-conv .acts{position:absolute;top:0;right:0;bottom:0;display:flex}
.channel-conv .acts button{width:72px;border:0;color:#fff;font:500 12px var(--sys);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;cursor:pointer}
.channel-conv .acts .r{background:#0A84FF}.channel-conv .acts .m{background:#5E5CE6}.channel-conv .acts .d{background:var(--red)}
.channel-conv .row{position:relative;z-index:1;background:var(--bg);display:flex;gap:12px;align-items:center;padding:14px 16px;cursor:pointer;transition:transform .35s var(--spring);touch-action:pan-y;user-select:none;-webkit-user-select:none}
.channel-conv .row.drag{transition:none}
.channel-conv .row:active{background:#0d0d0f}
.channel-conv .avw{width:60px;height:60px;border-radius:50%;flex:0 0 auto;display:grid;place-items:center;background:var(--raised);border:.5px solid var(--line);overflow:hidden;font:700 20px var(--sysd);color:#fff}
.channel-conv .avw img{width:100%;height:100%;object-fit:cover}
.channel-conv .tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:4px}
.channel-conv .tp{display:flex;align-items:center;gap:6px}
.channel-conv .tp b{font:700 17px var(--sysd);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.channel-conv .tp .t{margin-left:auto;font-size:13px;color:var(--ink3);flex:0 0 auto}
.channel-conv .bt{display:flex;align-items:center;gap:8px}
.channel-conv .bt .pv{flex:1;min-width:0;font-size:15px;color:var(--ink3);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.channel-conv .badge.muted{background:var(--strong)}
.channel-tag{font:600 12px var(--sys);padding:1px 6px;border-radius:5px;background:rgba(10,132,255,.18);color:#64A8FF;flex:0 0 auto}
.channel-tag.wait{background:rgba(255,159,10,.16);color:#FFB340}.channel-tag.ok{background:rgba(48,209,88,.16);color:#5BE584}.channel-tag.no{background:rgba(255,69,58,.16);color:#FF6961}
.channel-insert{animation:channel-insert .5s var(--spring) both}
@keyframes channel-insert{from{opacity:0;transform:translateY(-14px) scale(.96)}to{opacity:1;transform:none}}
.channel-out{transition:transform .3s var(--ease),opacity .3s,max-height .35s .1s var(--ease);opacity:0;transform:translateX(-40px);max-height:0!important}
.channel-refresh{display:flex;gap:6px;align-items:center;justify-content:center;font-size:13px;color:var(--ink2);padding:6px 0 10px}
/* post detail */
.channel-ph{display:flex;align-items:center;gap:10px;padding:4px 13px 0}
.channel-ph img{width:43px;height:43px;border-radius:50%;object-fit:cover;cursor:pointer}
.channel-ph .mid{flex:1;min-width:0}
.channel-ph .mid b{display:block;font:600 15px var(--sysd)}.channel-ph .mid span{font-size:13px;color:var(--ink3)}
.channel-follow{height:30px;min-width:62px;padding:0 14px;border-radius:16px;border:1px solid rgba(255,255,255,.35);background:none;color:var(--ink);font:600 13px var(--sys);cursor:pointer;transition:transform .2s var(--spring),background .2s}
.channel-follow:active{transform:scale(.94)}
.channel-follow.on{border-color:transparent;background:rgba(255,255,255,.1);color:var(--ink2)}
.channel-more{width:44px;height:44px;border:0;background:none;color:var(--ink);display:grid;place-items:center;cursor:pointer}
.channel-pbody{padding:8px 16px 0 69px;display:flex;flex-direction:column;gap:11px}
.channel-ptext{font-size:15px;line-height:1.55;white-space:pre-wrap;word-break:break-word}
.channel-media{display:flex;gap:8px;overflow-x:auto;scrollbar-width:none;margin-right:-16px;padding-right:16px}
.channel-media::-webkit-scrollbar{display:none}
.channel-media img{height:161px;width:auto;min-width:120px;max-width:260px;border-radius:12px;object-fit:cover;cursor:zoom-in;flex:0 0 auto;transition:transform .2s var(--spring)}
.channel-media img:only-child{width:100%;max-width:none}
.channel-media img:active{transform:scale(.97)}
.channel-acts{display:flex;gap:17px;align-items:center;padding:2px 0 14px}
.channel-act{display:flex;gap:4px;align-items:center;background:none;border:0;color:var(--ink2);font:13px var(--sys);cursor:pointer;padding:6px 0;transition:transform .2s var(--spring)}
.channel-act:active{transform:scale(.88)}
.channel-act svg{width:22px;height:22px}
.channel-act.on.like{color:var(--red)}.channel-act.on.fav{color:var(--ink)}
.channel-act.burst svg{animation:channel-burst .45s var(--spring)}
@keyframes channel-burst{0%{transform:scale(1)}40%{transform:scale(1.45)}100%{transform:scale(1)}}
.channel-cmts{border-top:.5px solid var(--line);padding:6px 0 0}
.channel-cmt{display:flex;gap:10px;padding:12px 16px}
.channel-cmt .av{position:relative;flex:0 0 auto}
.channel-cmt .av img{width:34px;height:34px;border-radius:50%;object-fit:cover;cursor:pointer}
.channel-cmt .lav{width:34px;height:34px;border-radius:50%;display:grid;place-items:center;font:700 13px var(--sysd);color:#fff;cursor:pointer}
.channel-cmt .av button{position:absolute;right:-3px;bottom:-3px;width:16px;height:16px;border-radius:8px;border:1.5px solid var(--bg);background:#F8F8F8;color:#000;display:grid;place-items:center;padding:0;cursor:pointer}
.channel-cmt .av button svg{width:10px;height:10px}
.channel-cmt .bd{flex:1;min-width:0}
.channel-cmt .hd{display:flex;justify-content:space-between;font-size:13px}
.channel-cmt .hd b{font-weight:600}.channel-cmt .hd span{color:var(--ink3);font-size:12px}
.channel-cmt p{margin:4px 0 6px;font-size:13px;color:var(--ink2);white-space:pre-wrap}
.channel-cmt .ln{display:flex;gap:18px;align-items:center}
.channel-cmt .ln button{background:none;border:0;color:var(--ink3);font:12px var(--sys);display:flex;gap:3px;align-items:center;cursor:pointer;padding:2px 0}
.channel-cmt .ln button svg{width:17px;height:17px}
.channel-cmt .ln button.on{color:var(--red)}
.channel-cmt .sub{margin:8px 0 0;padding:8px 10px;border-radius:8px;background:var(--surface2);font-size:13px;color:var(--ink2)}
.channel-cmt .sub b{color:var(--ink);font-weight:600}
.channel-cmt.del p{color:var(--ink3);font-style:italic}
.channel-cbar{position:sticky;bottom:0;z-index:18;display:flex;gap:10px;align-items:center;padding:10px 16px 30px;background:var(--bg);border-top:.5px solid var(--line)}
.channel-cbar img{width:34px;height:34px;border-radius:50%;object-fit:cover}
.channel-cbar .in{flex:1;height:40px;border-radius:22px;background:var(--elev);display:flex;align-items:center;padding:0 4px 0 14px}
.channel-cbar input{flex:1;background:none;border:0;outline:none;color:var(--ink);font:15px var(--sys);min-width:0}
.channel-cbar input::placeholder{color:var(--ph)}
.channel-cbar .sendp{height:32px;padding:0 12px;border-radius:16px;border:0;background:#F8F8F8;color:#0A0A0A;font:600 13px var(--sys);cursor:pointer;display:none}
.channel-cbar .in.has .sendp{display:block;animation:channel-pop .3s var(--spring)}
.channel-cbar .sendp.busy{opacity:.5}
/* compose */
.channel-cmp-bar{display:flex;align-items:center;justify-content:space-between;padding:54px 16px 0;height:106px;position:sticky;top:0;background:var(--bg);z-index:20;border-bottom:.5px solid var(--line)}
.channel-cmp-bar b{font:600 17px var(--sysd)}
.channel-cmp-bar .l{background:none;border:0;color:var(--ink);font:400 15px var(--sys);cursor:pointer;min-width:60px;text-align:left;padding:10px 0}
.channel-editor{display:flex;gap:12px;padding:14px 16px 0}
.channel-rail{display:flex;flex-direction:column;align-items:center;gap:6px}
.channel-rail img{width:43px;height:43px;border-radius:50%;object-fit:cover}
.channel-rail i{flex:1;width:2px;border-radius:1px;background:var(--strong);min-height:30px}
.channel-ecol{flex:1;min-width:0;display:flex;flex-direction:column;gap:10px}
.channel-ecol>b{font:600 15px var(--sysd)}
.channel-ecol textarea{background:none;border:0;outline:none;color:var(--ink);font:15px/1.5 var(--sys);resize:none;min-height:96px;padding:0}
.channel-ecol textarea::placeholder{color:var(--ph)}
.channel-pics{display:flex;gap:8px;overflow-x:auto;scrollbar-width:none}
.channel-pic{position:relative;flex:0 0 auto;animation:channel-pop .35s var(--spring)}
.channel-pic img{width:104px;height:138px;border-radius:12px;object-fit:cover;display:block;cursor:zoom-in}
.channel-x{position:absolute;right:5px;top:5px;width:22px;height:22px;border-radius:12px;border:0;background:rgba(0,0,0,.6);color:#fff;display:grid;place-items:center;cursor:pointer;padding:0}
.channel-x svg{width:11px;height:11px}
.channel-chips{display:flex;flex-wrap:wrap;gap:6px}
.channel-chip{display:inline-flex;align-items:center;gap:5px;height:30px;padding:0 6px 0 10px;border-radius:16px;background:var(--elev);border:.5px solid var(--line);font-size:13px;cursor:pointer;animation:channel-pop .3s var(--spring)}
.channel-chip svg{width:15px;height:15px}
.channel-chip .cx{width:20px;height:20px;border:0;border-radius:8px;background:none;color:var(--ink3);display:grid;place-items:center;cursor:pointer;padding:0}
.channel-tools{display:flex;gap:22px;color:var(--ink3);padding:4px 0}
.channel-tools button{background:none;border:0;color:var(--ink3);cursor:pointer;padding:4px;display:grid;transition:transform .2s var(--spring),color .2s}
.channel-tools button:active{transform:scale(.85);color:var(--ink)}
.channel-tools svg{width:23px;height:23px}
.channel-cmp-foot{position:sticky;bottom:0;display:flex;align-items:center;gap:10px;padding:12px 16px 30px;background:var(--bg);border-top:.5px solid var(--line);margin-top:24px}
.channel-cmp-foot img{width:30px;height:30px;border-radius:50%}
.channel-cmp-foot .cnt{font-size:12px;color:var(--ink3);font-variant-numeric:tabular-nums}
.channel-cmp-foot .vis{display:flex;align-items:center;gap:4px;height:30px;padding:0 10px;border-radius:16px;background:var(--elev);border:0;color:var(--ink2);font:13px var(--sys);cursor:pointer}
.channel-pub{margin-left:auto;height:36px;min-width:71px;padding:0 18px;border-radius:16px;border:0;background:#F8F8F8;color:#0A0A0A;font:600 15px var(--sys);cursor:pointer;transition:opacity .2s,transform .2s var(--spring);display:inline-flex;align-items:center;justify-content:center;gap:6px}
.channel-pub:active{transform:scale(.94)}
.channel-pub.off{opacity:.35;pointer-events:none}
.channel-pub.busy{pointer-events:none}.channel-pub.busy::after{content:"";width:14px;height:14px;border-radius:50%;border:2px solid currentColor;border-right-color:transparent;animation:spin .8s linear infinite}
/* profile */
.channel-pf-hero{position:absolute;left:0;right:0;top:0;height:420px;background:center/cover;filter:blur(10px) brightness(.55);transform:scaleY(1.1);z-index:0}
.channel-pf-fade{position:absolute;left:0;right:0;top:230px;height:240px;background:linear-gradient(rgba(0,0,0,0),var(--bg));z-index:0}
.channel-pf{position:relative;z-index:1}
.channel-pf .id{display:flex;gap:14px;align-items:center;padding:4px 20px 0}
.channel-pf .ring{position:relative;width:71px;height:71px;border-radius:50%;padding:2px;background:linear-gradient(135deg,#F8F8F8,#3B3B3D);cursor:pointer;flex:0 0 auto}
.channel-pf .ring img{width:100%;height:100%;border-radius:50%;object-fit:cover;border:2px solid var(--bg)}
.channel-pf .ring i{position:absolute;right:2px;bottom:2px;width:14px;height:14px;border-radius:8px;background:var(--green);border:2.5px solid var(--bg)}
.channel-pf .ring i.off{background:var(--ink3)}
.channel-pf .nm b{display:block;font:700 20px var(--sysd)}
.channel-pf .nm span{display:block;font:600 13px var(--sys);color:var(--ink2);margin-top:2px}
.channel-pf .nm small{display:flex;gap:4px;align-items:center;font-size:12px;margin-top:4px}
.channel-pf .stats{display:flex;margin:22px 20px 18px}
.channel-pf .stats>div{flex:1;text-align:center;cursor:pointer}
.channel-pf .stats>div+div{border-left:.5px solid rgba(255,255,255,.25)}
.channel-pf .stats b{display:block;font:700 17px var(--sysd)}.channel-pf .stats span{font-size:12px;color:var(--ink2)}
.channel-pf .acts{display:flex;gap:10px;padding:0 16px 20px}
.channel-pf .acts .btn.primary{flex:1;height:46px}
.channel-pf .acts .btn.primary.on{background:rgba(255,255,255,.12);color:var(--ink)}
.channel-pf .acts .sq{width:46px;height:46px;border-radius:12px;border:0;background:rgba(255,255,255,.8);color:#000;display:grid;place-items:center;cursor:pointer;flex:0 0 auto}
/* channel info */
.channel-ihead{display:flex;flex-direction:column;align-items:center;gap:6px;padding:0 16px 18px;text-align:center}
.channel-ihead .big{width:86px;height:86px;border-radius:28px;display:grid;place-items:center;font:700 34px var(--sysd);cursor:pointer;color:#fff}
.channel-ihead b{font:700 20px var(--sysd)}.channel-ihead span{font-size:13px;color:var(--ink3)}
.channel-qacts{display:flex;gap:10px;margin:0 20px 4px}
.channel-qacts button{flex:1;height:64px;border-radius:16px;border:0;background:var(--r3-card,var(--elev));color:var(--ink);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;font:500 12px var(--sys);cursor:pointer;transition:transform .2s var(--spring)}
.channel-qacts button:active{transform:scale(.95)}
.channel-qacts button.on{color:var(--r3-accent,var(--orange))}
.channel-members{display:grid;grid-template-columns:repeat(5,1fr);gap:14px 6px;padding:14px 12px}
.channel-members>div{display:flex;flex-direction:column;align-items:center;gap:5px;font-size:12px;color:var(--ink2);cursor:pointer;min-width:0;position:relative}
.channel-members>div span{max-width:100%;overflow:hidden;white-space:nowrap;text-overflow:ellipsis}
.channel-members .mav{width:46px;height:46px;border-radius:50%;display:grid;place-items:center;font:700 17px var(--sysd);color:#fff;background:var(--raised);overflow:hidden}
.channel-members .mav img{width:100%;height:100%;object-fit:cover}
.channel-members .mav.dash{border:1.5px dashed var(--strong);background:none;color:var(--ink2)}
.channel-members .crown{position:absolute;top:-4px;right:6px;font-size:12px;background:var(--orange);color:#000;border-radius:5px;padding:0 3px;font-weight:700}
.channel-pick{display:flex;align-items:center;gap:12px;padding:10px 16px;cursor:pointer}
.channel-pick .ck{width:24px;height:24px;border-radius:12px;border:1.5px solid var(--strong);display:grid;place-items:center;flex:0 0 auto;transition:background .2s,border-color .2s}
.channel-pick.on .ck{background:var(--link);border-color:var(--link)}
.channel-pick .ck svg{width:14px;height:14px;opacity:0;transform:scale(.4);transition:transform .3s var(--spring),opacity .2s}
.channel-pick.on .ck svg{opacity:1;transform:none}
.channel-pick .mav{width:40px;height:40px;border-radius:50%;display:grid;place-items:center;font:700 15px var(--sysd);color:#fff;flex:0 0 auto;overflow:hidden}
.channel-pick .mav img{width:100%;height:100%;object-fit:cover}
.channel-pick .tx{flex:1;min-width:0}.channel-pick .tx b{display:block;font-weight:500}.channel-pick .tx span{font-size:12px;color:var(--ink3)}
.channel-selrow{display:flex;gap:8px;overflow-x:auto;padding:4px 16px 10px;scrollbar-width:none;min-height:8px}
.channel-selrow .mav{width:38px;height:38px;border-radius:50%;display:grid;place-items:center;font:700 13px var(--sysd);color:#fff;flex:0 0 auto;animation:channel-pop .3s var(--spring);cursor:pointer;overflow:hidden}
.channel-selrow .mav img{width:100%;height:100%;object-fit:cover}
.channel-colors{display:flex;gap:10px;justify-content:center;padding:4px 0 14px}
.channel-colors button{width:30px;height:30px;border-radius:16px;border:2px solid transparent;cursor:pointer;transition:transform .2s var(--spring)}
.channel-colors button.sel{border-color:#fff;transform:scale(1.12)}
.channel-done{display:flex;flex-direction:column;align-items:center;text-align:center;gap:10px;padding:40px 24px}
.channel-done .ok{width:76px;height:76px;border-radius:38px;background:rgba(48,209,88,.18);color:var(--green);display:grid;place-items:center;animation:channel-pop .5s var(--spring)}
.channel-done b{font:700 20px var(--sysd)}.channel-done p{margin:0;color:var(--ink2)}
.channel-sheet-list{max-height:360px;overflow-y:auto}
.channel-srow{display:flex;gap:12px;align-items:center;padding:10px 16px;cursor:pointer}
.channel-srow:active{background:rgba(255,255,255,.06)}
.channel-srow img{width:64px;height:44px;border-radius:8px;object-fit:cover}
.channel-srow .tx{flex:1;min-width:0}.channel-srow b{display:block;font-weight:500}.channel-srow span{font-size:12px;color:var(--ink3)}
.channel-emojis{display:grid;grid-template-columns:repeat(8,1fr);gap:4px;padding:0 12px}
.channel-emojis button{height:40px;border:0;background:none;font-size:24px;cursor:pointer;border-radius:8px}
.channel-emojis button:active{background:rgba(255,255,255,.1)}
`;
  const st = document.createElement('style');
  st.id = 'channel-css';
  st.textContent = css;
  document.head.appendChild(st);

  /* ---------------- people & store ---------------- */
  const ME = 'me';
  CH.people = {
    me: { name: P.data.me.name, avatar: P.data.me.avatar },
    you: { name: '阿柚', color: '#C2185B', letter: '柚', level: 'Lv.4 城市摄影师', city: '上海', bio: '用胶片记住每一条街。', following: 88, fans: 412, posts: ['p2'] },
    lin: { name: '林野', color: '#2F5E3A', letter: '野', level: 'Lv.3 城市漫游者', city: '上海', bio: '今天沿着街区找到了一处新的城市细节。', following: 23, fans: 57, posts: [] },
    bei: { name: '小北', color: '#3A4C7A', letter: '北', level: 'Lv.2 城市探索者', city: '杭州', bio: '', following: 5, fans: 9, posts: [] },
    host: { name: '群主·老陈', color: '#8D5A2B', letter: '陈', level: 'Lv.6 俱乐部主理人', city: '上海', bio: '外滩夜行俱乐部主理人。', following: 120, fans: 980, posts: [] },
    mo: { name: '墨墨', color: '#5E5CE6', letter: '墨', level: 'Lv.1 城市探索者', city: '上海', bio: '', following: 3, fans: 2, posts: [] },
    hub: { name: '城瘾Hub', avatar: img('channel/d_profile.jpg'), level: '官方账号', city: '上海', bio: '城瘾官方。', following: 0, fans: 12000, posts: [] },
  };
  const person = (k) => CH.people[k] || { name: k, color: '#555', letter: String(k).slice(0, 1) };
  CH.person = person;
  CH.avatarHtml = (k, cls) => {
    const p = person(k);
    if (k === ME || p.avatar) return `<img class="${cls || 'av'}" src="${p.avatar || P.data.me.avatar}" alt="${esc(p.name)}"${k !== ME ? ` data-chanact="profile" data-chanarg='"${k}"'` : ''}>`;
    return `<span class="${cls || 'av'}" style="background:${p.color}" role="img" aria-label="${esc(p.name)}" data-chanact="profile" data-chanarg='"${k}"'>${esc(p.letter)}</span>`;
  };

  let seq = 1000;
  const mid = () => 'm' + seq++;
  const t = (s) => s; // time label passthrough
  CH.convs = {
    // ---- IM (subpackageB/pages/im) ----
    sys: { id: 'sys', kind: 'im', sys: true, name: '城瘾小助手', unread: 2, time: '10:02', msgs: [
      { id: mid(), from: 'sys', type: 'notice', time: '12月10日 18:20', text: '你报名的「外滩夜行」将于 12月12日 19:30 开始，请提前 15 分钟到老码头集合。活动开始前 2 小时会推送最新集合点，届时请留意消息。' },
      { id: mid(), from: 'sys', type: 'notice', time: '12月11日 09:12', text: '你举报的帖文「城市夜跑路线」已处理：内容已被隐藏。感谢你帮助维护社区秩序。' },
      { id: mid(), from: 'sys', type: 'card', time: '12月11日 10:02', card: { title: '报名成功', sub: '外滩夜行 · 12月12日 19:30', meta: '票已放进票夹', btn: '查看详情', push: 'ticket-wallet' } },
    ] },
    you: { id: 'you', kind: 'im', peer: 'you', name: '阿柚', unread: 2, time: '21:04', msgs: [
      { id: mid(), from: 'you', type: 'text', time: '昨天 20:11', text: '周六的苏州河胶片计划你去吗？' },
      { id: mid(), from: ME, type: 'text', text: '去！第二站我想换个机位。', read: true },
      { id: mid(), from: 'you', type: 'route', topic: 't2' },
      { id: mid(), from: 'you', type: 'text', time: '21:04', text: '这是路线，四个镜头点都标好了' },
      { id: mid(), from: 'you', type: 'location', name: '四行仓库', addr: '上海市静安区光复路 1 号' },
    ], replies: ['好呀，那我们 14:00 在四行仓库门口见', '记得带一卷 400 度的胶卷 📷', '我把第三站的参考照片也发你', '收到～'] },
    lin: { id: 'lin', kind: 'im', peer: 'lin', name: '林野', unread: 0, time: '昨天', msgs: [
      { id: mid(), from: 'lin', type: 'text', time: '昨天 18:30', text: '今天沿着街区找到了一处新的城市细节。' },
      { id: mid(), from: ME, type: 'image', src: img('shanghai-slice.jpg'), read: true },
      { id: mid(), from: 'lin', type: 'text', text: '这个角度绝了' },
    ], replies: ['下次一起去走走？', '哈哈好的', '👍'] },
    hubdm: { id: 'hubdm', kind: 'im', peer: 'hub', official: true, name: '城瘾官方', unread: 1, time: '周一', msgs: [
      { id: mid(), from: 'hub', type: 'text', time: '周一 12:00', text: '新的城市主题「高温末日逃生」上线了，来试试吧！' },
      { id: mid(), from: 'hub', type: 'route', topic: 't3' },
    ], replies: ['感谢反馈，我们会尽快处理。'] },
    bei: { id: 'bei', kind: 'im', peer: 'bei', name: '小北', unread: 4, muted: true, time: '12月8日', msgs: [
      { id: mid(), from: 'bei', type: 'text', time: '12月8日 09:00', text: '杭州有类似的路线吗？' },
      { id: mid(), from: 'bei', type: 'voice', dur: 6, unplayed: true },
    ], replies: ['那我先自己探探路', '好的谢谢！'] },
    // ---- Channels (app-only) ----
    c1: { id: 'c1', kind: 'channel', name: '外滩夜行俱乐部', letter: '夜', color: '#2F5E3A', club: 'c1', unread: 3, time: '21:04', role: 'member',
      members: ['host', 'you', 'lin', 'bei', 'mo', ME], notice: '今晚 19:30 老码头集合，迟到 10 分钟以上视为自动放弃。请带好身份证与充电宝。', msgs: [
        { id: mid(), from: 'host', type: 'text', time: '今天 18:02', text: '各位今晚的外滩夜行照常，天气不错 🌙' },
        { id: mid(), from: 'lin', type: 'text', text: '收到，我带两位朋友', reacts: { '👍': ['host', 'you'] } },
        { id: mid(), from: 'host', type: 'location', name: '老码头', addr: '上海市黄浦区中山南路 505 号' },
        { id: mid(), from: 'you', type: 'image', src: img('fe-night.jpg') },
        { id: mid(), from: 'host', type: 'text', time: '21:04', text: '群主：今晚 19:30 老码头集合 @探索者 记得带上次的通关卡' },
      ], replies: [['host', '好的，到了在群里报个到'], ['you', '我已经在路上了 🏃'], ['lin', '+1'], ['mo', '第一次参加，请多关照！']] },
    c2: { id: 'c2', kind: 'channel', name: '苏州河摄影社', letter: '摄', color: '#3A4C7A', club: 'c2', unread: 0, time: '昨天', role: 'owner',
      members: [ME, 'you', 'lin', 'mo'], notice: '', msgs: [
        { id: mid(), from: 'you', type: 'text', time: '昨天 16:40', text: '第二站的照片已上传' },
        { id: mid(), from: 'you', type: 'image', src: img('shanghai-slice.jpg') },
      ], replies: [['you', '社长周末见！'], ['mo', '学到了']] },
    c3: { id: 'c3', kind: 'channel', name: '圣诞颂歌 · 城市夜游', letter: '圣', color: '#7A3A3A', unread: 1, time: '周一', role: 'member',
      members: ['host', 'you', 'mo', ME], notice: '活动线索每晚 20:00 更新。', msgs: [
        { id: mid(), from: 'host', type: 'card', time: '周一 20:00', card: { title: '活动通知：线索更新', sub: '第 3 条线索已解锁', meta: '前往豫园寻找第 3 棵圣诞树', btn: '查看详情', push: 'xmas-intro' } },
      ], replies: [['you', '找到了！在九曲桥边上'], ['host', '大家注意安全']] },
    c4: { id: 'c4', kind: 'channel', name: '城瘾官方', letter: '印', color: '#555', unread: 0, time: '12月8日', role: 'member', readonly: true,
      members: ['hub', ME], notice: '', msgs: [
        { id: mid(), from: 'hub', type: 'text', time: '12月8日 12:00', text: '新的城市主题上线了' },
        { id: mid(), from: 'hub', type: 'route', topic: 't3' },
      ], replies: [] },
  };
  CH.channelByName = (name) => Object.values(CH.convs).find((c) => c.kind === 'channel' && c.name === name);
  CH.conv = (params, kind) => {
    const p = params || {};
    if (p.id && CH.convs[p.id]) return CH.convs[p.id];
    if (p.name) { const c = Object.values(CH.convs).find((x) => x.name === p.name && (!kind || x.kind === kind)); if (c) return c; }
    if (p.peer) { const c = Object.values(CH.convs).find((x) => x.peer === p.peer); if (c) return c; const pp = person(p.peer); const nc = { id: 'dm-' + p.peer, kind: 'im', peer: p.peer, name: pp.name, unread: 0, time: '刚刚', msgs: [], replies: ['你好呀', '好的'] }; CH.convs[nc.id] = nc; return nc; }
    return kind === 'channel' ? CH.convs.c1 : CH.convs.you;
  };
  CH.olderMsgs = (c) => [
    { id: mid(), from: c.peer || (c.members || ['host'])[0], type: 'text', time: '12月1日 10:20', text: '（更早的消息）上次说的那家小笼包在哪儿？' },
    { id: mid(), from: ME, type: 'text', text: '豫园南翔，排队半小时起 😂', read: true },
  ];
  CH.topic = (id) => P.data.topics.find((x) => x.id === id) || P.data.topics[0];
  CH.preview = (c) => {
    const m = c.msgs[c.msgs.length - 1];
    if (!m) return '还没有消息';
    const pre = c.kind === 'channel' && m.from !== ME && m.from !== 'sys' ? person(m.from).name + '：' : '';
    const body = { text: m.text, image: '[图片]', voice: '[语音]', location: '[位置] ' + (m.name || ''), route: '[路线] ' + (m.topic ? CH.topic(m.topic).title : ''), signup: '[报名卡]', card: '[系统卡片] ' + (m.card ? m.card.title : ''), notice: m.text, recalled: (m.from === ME ? '你' : person(m.from).name) + '撤回了一条消息' }[m.type] || '';
    return pre + body;
  };
  CH.totalUnread = (kind) => Object.values(CH.convs).filter((c) => c.kind === kind && !c.hidden && !c.left).reduce((n, c) => n + (c.muted ? 0 : c.unread), 0);
  CH.markRead = (c) => { c.unread = 0; CH.syncBadges(); };
  CH.syncBadges = (scope) => {
    const sc = scope || document;
    sc.querySelectorAll('[data-chan-badge]').forEach((b) => {
      const c = CH.convs[b.dataset.chanBadge];
      if (!c) return;
      b.hidden = !c.unread;
      b.textContent = c.unread > 99 ? '99+' : c.unread;
      b.classList.toggle('muted', !!c.muted);
    });
    sc.querySelectorAll('[data-chan-total]').forEach((b) => { const n = CH.totalUnread(b.dataset.chanTotal); b.textContent = n ? ' ' + n : ''; });
    sc.querySelectorAll('[data-chan-preview]').forEach((s) => { const c = CH.convs[s.dataset.chanPreview]; if (c) s.textContent = CH.preview(c); });
  };

  /* ---------------- custom actions (data-chanact / data-chanarg) ---------------- */
  CH.acts = {};
  CH.act = (name, arg) => ui.attrs({ chanact: name, chanarg: arg === undefined ? '' : arg });
  CH.top = () => { const s = [...document.querySelectorAll('#stack .screen:not(.leave)')]; return s[s.length - 1]; };
  CH.suppress = false;
  const phone = document.getElementById('phone');
  document.addEventListener('click', (e) => {
    if (!phone.contains(e.target)) return;
    if (CH.suppress) { CH.suppress = false; e.stopPropagation(); e.preventDefault(); return; }
    const el = e.target.closest('[data-chanact]');
    if (!el) return;
    e.stopPropagation(); e.preventDefault();
    const inOv = !!el.closest('.sheet,.asheet,.dialog');
    if (inOv && !('keep' in el.dataset)) P.closeOverlays();
    let arg = el.dataset.chanarg;
    try { arg = arg === '' || arg == null ? null : JSON.parse(arg); } catch (_) { /* plain string */ }
    const fn = CH.acts[el.dataset.chanact];
    if (fn) { try { fn(arg, el, CH.top(), inOv); } catch (err) { console.error(err); } }
    else P.toast('未定义的动作：' + el.dataset.chanact);
  }, true);
  // scroll a screen so el is centred — never Element.scrollIntoView (it also scrolls the clipped phone frame)
  CH.scrollToEl = (root, el, block) => { if (!root || !el) return; const y = el.getBoundingClientRect().top - root.getBoundingClientRect().top + root.scrollTop; root.scrollTo({ top: block === 'start' ? y - 120 : y - root.clientHeight / 2, behavior: 'smooth' }); };
  CH.later = (inOv, fn) => setTimeout(fn, inOv ? 330 : 0);
  CH.curState = () => (location.hash.match(/state=([\w-]+)/) || [])[1] || 'normal';

  CH.acts.profile = (k) => { if (k && k !== ME) P.nav.push('friend-profile', { id: k }); };
  CH.acts.reportReason = (arg) => P.openActionSheet({ title: '选择举报原因', items: ['广告或营销骚扰', '色情低俗或违法内容', '诈骗或虚假信息', '辱骂或人身攻击', '其他问题'].map((r) => ({ t: r, chanact: 'reportDone', chanarg: arg || '' })) });
  CH.acts.reportOpen = (arg, el, top, inOv) => CH.later(inOv, () => CH.acts.reportReason(arg));
  CH.acts.reportDone = () => P.toast('举报已提交，我们会尽快处理');
  CH.acts.close = () => P.closeOverlays();

  /* ---------------- image viewer ---------------- */
  // 12-19 pop-up audit: the photo viewer is the kit's E full-screen cover (P.openSheet cover, round × top left);
  // it was a custom overlay appended to the phone. Content and gestures unchanged.
  let VW = { srcs: [], start: 0 };
  P.sheets = P.sheets || {};
  P.sheets['ch-viewer'] = () => { const srcs = VW.srcs, start = VW.start; return { cover: true, html: `<div class="channel-viewer in-cover" role="dialog" aria-label="查看大图"><div class="top"><span style="width:44px"></span><span class="small muted" data-n>${(start || 0) + 1} / ${srcs.length}</span><button class="glass-btn" data-more aria-label="更多">${I('ellipsis', 20)}</button></div><div class="stage">${srcs.map((s) => `<div><img src="${s}" alt=""></div>`).join('')}</div><div class="foot"><button class="btn secondary small" data-save>${I('down', 16)}保存图片</button><button class="btn secondary small" data-fwd>${I('share', 16)}转发</button></div></div>` }; };
  CH.viewer = (srcs, start) => {
    VW = { srcs, start: start || 0 };
    P.openSheet('ch-viewer');
    const v = document.querySelector('#sheet .channel-viewer'); if (!v) return;
    const stage = v.querySelector('.stage');
    requestAnimationFrame(() => { stage.scrollLeft = (start || 0) * stage.clientWidth; v.classList.add('on'); });
    stage.addEventListener('scroll', () => { v.querySelector('[data-n]').textContent = `${Math.round(stage.scrollLeft / stage.clientWidth) + 1} / ${srcs.length}`; });
  };
  document.addEventListener('click', (e) => {
    const v = e.target.closest('#sheet .channel-viewer'); if (!v) return;
    if (e.target.closest('[data-save]')) { e.stopPropagation(); return P.toast('已保存到相册'); }
    if (e.target.closest('[data-fwd]')) { e.stopPropagation(); P.closeOverlays(); return setTimeout(() => P.openSheet('share'), 280); }
    if (e.target.closest('[data-more]')) { e.stopPropagation(); return P.openActionSheet({ items: [{ t: '保存图片', toast: '已保存到相册' }, { t: '识别图中二维码', toast: '未识别到二维码' }, { t: '举报', chanact: 'reportOpen' }] }); }
    if (e.target.tagName === 'IMG' || e.target.closest('.stage')) P.closeOverlays();
  });

  /* ---------------- chat engine (im-chat + channel-chat) ---------------- */
  const REACTS = ['❤️', '👍', '😂', '😮', '😢', '🔥'];
  CH.emojis = ['😀', '😂', '🥹', '😍', '😎', '🤔', '😮', '😢', '👍', '👏', '🙏', '🔥', '🎉', '❤️', '🌙', '📷', '🏃', '🗺️', '📍', '🍜', '☕️', '🎄', '✨', '💪'];
  function fmtMention(s) { return esc(s).replace(/@([^\s@]+)/g, '<span class="mention">@$1</span>'); }
  function bubbleInner(c, m) {
    if (m.type === 'image') return `<img src="${m.src}" alt="图片">${m.progress != null && m.progress < 100 ? `<div class="up">${m.progress}%</div>` : ''}`;
    if (m.type === 'voice') { const w = Math.min(60 + m.dur * 6, 200); return `<div class="channel-voice" style="min-width:${w}px">${I('mic', 16)}<span class="bars">${[6, 12, 9, 15, 7, 11, 5].map((h) => `<i style="height:${h}px"></i>`).join('')}</span><span class="small">${m.dur}″</span></div>`; }
    return fmtMention(m.text || '');
  }
  function cardHtml(c, m) {
    if (m.type === 'location') return `<div class="channel-card" ${CH.act('navTo', { name: m.name, addr: m.addr })} data-mid="${m.id}" role="button" aria-label="导航到${esc(m.name)}"><div class="bd"><span class="pinic">${I('pin', 20)}</span><div><b>${esc(m.name)}</b><span>${esc(m.addr || '')}</span></div></div><div class="ft">导航过去</div></div>`;
    if (m.type === 'route' || m.type === 'signup') {
      const tp = CH.topic(m.topic);
      return `<div class="channel-card" ${CH.act('openRoute', { id: tp.id, signup: m.type === 'signup' })} data-mid="${m.id}" role="button" aria-label="查看路线或报名详情"><div class="cv" style="background-image:url(${tp.img})">${m.type === 'signup' ? '<span class="chip green flag">报名成功</span>' : ''}</div><div class="bd"><div><b>${esc(tp.title)}</b><span>${(3 + tp.price / 20).toFixed(1)} km · ${4 + (tp.price % 4)} 个点</span></div></div></div>`;
    }
    return '';
  }
  CH.msgHtml = (c, m, opts) => {
    const o = opts || {};
    const anim = o.anim ? (m.from === ME ? ' channel-send-in' : ' channel-recv-in') : '';
    let html = m.time && !o.noTime ? `<div class="channel-time">${esc(m.time)}</div>` : '';
    if (m.type === 'recalled') return html + `<div class="channel-sysline" data-mid="${m.id}">${m.from === ME ? '你' : esc(person(m.from).name)}撤回了一条消息${m.from === ME && m.text ? `<button ${CH.act('reedit', m.id)}>重新编辑</button>` : ''}</div>`;
    if (m.type === 'sysline') return html + `<div class="channel-sysline">${esc(m.text)}</div>`;
    if (m.type === 'notice') return `<div class="channel-notice${anim}" ${CH.act('noticeToggle')} role="button" aria-label="城瘾小助手"><span class="ic">${I('bell', 24)}</span><div style="flex:1;min-width:0"><div class="tp"><b>城瘾小助手</b><span>${esc(m.time || '')}</span></div><p>${esc(m.text)}</p></div></div>`;
    if (m.type === 'card') {
      const k = m.card;
      return html + `<div class="card gap8${anim}" style="margin:8px ${c.sys ? '16px' : '0'};border:.5px solid var(--line)" ${CH.act('cardOpen', k.push)} role="button"><div class="row"><span class="glass-btn" style="width:36px;height:36px;min-width:36px;padding:0">${I('info', 18)}</span><div style="flex:1"><b>${esc(k.title)}</b><div class="small faint">${esc(k.sub)}</div></div></div>${k.meta ? `<div class="small muted">${esc(k.meta)}</div>` : ''}<button class="btn secondary small" style="width:100%" ${CH.act('cardOpen', k.push)}>${esc(k.btn || '查看详情')}</button></div>`;
    }
    const me = m.from === ME;
    const isCard = ['location', 'route', 'signup'].includes(m.type);
    const quote = m.replyTo ? (() => { const q = c.msgs.find((x) => x.id === m.replyTo); return q ? `<div class="channel-quote" ${CH.act('jumpTo', q.id)}>${esc(q.from === ME ? '我' : person(q.from).name)}：${esc(CH.previewMsg(q))}</div>` : ''; })() : '';
    const who = !me ? `<div class="channel-who"><b>${esc(person(m.from).name)}</b>${c.kind === 'channel' && m.from === 'host' ? '<span class="channel-role">群主</span>' : ''}${m.wtime ? ' · ' + esc(m.wtime) : ''}</div>` : '';
    const body = isCard ? cardHtml(c, m) : `<div class="channel-bubble${m.type === 'image' ? ' img' : ''}" data-mid="${m.id}" tabindex="0" ${m.type === 'image' ? CH.act('viewImg', m.id) : m.type === 'voice' ? CH.act('playVoice', m.id) : ''}>${bubbleInner(c, m)}</div>`;
    const reacts = m.reacts && Object.keys(m.reacts).length ? `<div class="channel-reacts">${Object.entries(m.reacts).map(([e, ws]) => `<span class="${ws.includes(ME) ? 'mine' : ''}" ${CH.act('react', { id: m.id, e })} role="button" aria-label="${e} ${ws.length}">${e} ${ws.length}</span>`).join('')}</div>` : '';
    const state = me ? (m.sending ? '<span class="channel-state"><i class="channel-spin" aria-label="发送中"></i></span>' : m.failed ? `<span class="channel-state"><button class="channel-fail" ${CH.act('resend', m.id)} aria-label="发送失败，点此重试">${I('warn', 20)}</button></span>` : '') : '';
    const unplayed = !me && m.type === 'voice' && m.unplayed ? '<span class="channel-unplayed" aria-label="未播放"></span>' : '';
    const read = me && o.last && !m.sending && !m.failed && c.kind === 'im' && !c.sys ? `<div class="channel-read">${m.read ? '已读' : '已送达'}</div>` : '';
    return html + `<div class="channel-row${me ? ' me' : ''}${anim}" data-row="${m.id}">${me ? state : CH.avatarHtml(m.from)}<div class="channel-col">${who}${quote}${body}${reacts}${read}</div>${unplayed}</div>`;
  };
  CH.previewMsg = (m) => ({ text: m.text, image: '[图片]', voice: '[语音]', location: '[位置]', route: '[路线]', signup: '[报名卡]' }[m.type] || '');
  CH.msgsHtml = (c) => {
    const lastMine = [...c.msgs].reverse().find((m) => m.from === ME);
    return c.msgs.map((m) => CH.msgHtml(c, m, { last: m === lastMine })).join('');
  };

  /* chat session bound to the current screen */
  CH.session = null;
  function scrollBottom(root, smooth) { if (!root) return; root.scrollTo({ top: root.scrollHeight, behavior: smooth ? 'smooth' : 'auto' }); }
  CH.scrollBottom = scrollBottom;
  function rerenderMsg(S, m) {
    const box = S.root.querySelector('.channel-msgs');
    const lastMine = [...S.c.msgs].reverse().find((x) => x.from === ME);
    const old = box.querySelector(`[data-row="${m.id}"]`) || box.querySelector(`.channel-sysline[data-mid="${m.id}"]`);
    if (!old) return;
    const tmp = document.createElement('div');
    tmp.innerHTML = CH.msgHtml(S.c, m, { last: m === lastMine, noTime: true });
    old.replaceWith(...tmp.childNodes);
  }
  function refreshReadMarks(S) {
    S.root.querySelectorAll('.channel-read').forEach((r) => r.remove());
    const lastMine = [...S.c.msgs].reverse().find((x) => x.from === ME);
    if (lastMine) rerenderMsg(S, lastMine);
  }
  function appendMsg(S, m, anim) {
    const box = S.root.querySelector('.channel-msgs');
    const empty = box.querySelector('.state-box'); if (empty) empty.remove();
    S.c.msgs.push(m);
    const tmp = document.createElement('div');
    tmp.innerHTML = CH.msgHtml(S.c, m, { anim, last: m.from === ME });
    const typing = box.querySelector('[data-typing]');
    [...tmp.childNodes].forEach((n) => box.insertBefore(n, typing || null));
    if (m.from === ME) refreshReadMarks(S);
    scrollBottom(S.root, true);
    CH.syncBadges();
  }
  CH.appendMsg = appendMsg;
  function showTyping(S, who) {
    const box = S.root.querySelector('.channel-msgs');
    if (box.querySelector('[data-typing]')) return;
    const d = document.createElement('div');
    d.className = 'channel-row channel-recv-in';
    d.dataset.typing = who;
    if (S.c.kind === 'channel') { d.className = 'dc-typing channel-recv-in'; d.innerHTML = `<span class="dc-dots" aria-hidden="true"><i></i><i></i><i></i></span><span><b>${esc(person(who).name)}</b> 正在输入…</span>`; box.appendChild(d); scrollBottom(S.root, true); return; }
    d.innerHTML = `${CH.avatarHtml(who)}<div class="channel-col">${S.c.kind === 'channel' ? `<div class="channel-who"><b>${esc(person(who).name)}</b> 正在输入…</div>` : ''}<div class="channel-typing" aria-label="对方正在输入"><i></i><i></i><i></i></div></div>`;
    box.appendChild(d);
    const hero = S.root.querySelector('.channel-hero small');
    if (hero && S.c.kind === 'im') { hero.dataset.was = hero.textContent; hero.textContent = '对方正在输入…'; }
    scrollBottom(S.root, true);
  }
  function hideTyping(S) {
    const d = S.root.querySelector('[data-typing]'); if (d) d.remove();
    const hero = S.root.querySelector('.channel-hero small');
    if (hero && hero.dataset.was != null) { hero.textContent = hero.dataset.was; delete hero.dataset.was; }
  }
  function scriptReply(S) {
    const c = S.c;
    if (c.sys || c.readonly || S.state === 'blocked' || S.state === 'offline' || S.state === 'failed') return;
    const list = c.replies || [];
    if (!list.length) return;
    const pick = list[(c.ri = ((c.ri || 0) % list.length) + 1) - 1];
    const who = Array.isArray(pick) ? pick[0] : c.peer;
    const text = Array.isArray(pick) ? pick[1] : pick;
    clearTimeout(S.rt1); clearTimeout(S.rt2);
    S.rt1 = setTimeout(() => {
      if (!S.root.isConnected) return;
      c.msgs.forEach((x) => { if (x.from === ME) x.read = true; });
      refreshReadMarks(S);
      showTyping(S, who);
      S.rt2 = setTimeout(() => {
        if (!S.root.isConnected) { c.msgs.push({ id: mid(), from: who, type: 'text', text }); c.unread += 1; CH.syncBadges(); return; }
        hideTyping(S);
        appendMsg(S, { id: mid(), from: who, type: 'text', text }, true);
      }, 1100);
    }, 650);
  }
  function deliver(S, m) {
    m.sending = true;
    appendMsg(S, m, true);
    const willFail = S.state === 'failed' || S.state === 'offline';
    setTimeout(() => {
      m.sending = false;
      if (willFail) { m.failed = true; rerenderMsg(S, m); P.toast(S.state === 'offline' ? '网络未连接，消息发送失败' : '发送失败，点红色图标重试'); return; }
      if (m.type === 'image') {
        m.progress = 0;
        const tick = () => { m.progress = Math.min(100, m.progress + 25); rerenderMsg(S, m); if (m.progress < 100) setTimeout(tick, 180); else scriptReply(S); };
        tick();
        return;
      }
      rerenderMsg(S, m);
      scriptReply(S);
    }, 420);
  }
  CH.send = (S, m) => {
    if (S.reply) { m.replyTo = S.reply; S.reply = null; const rb = S.root.querySelector('.channel-replybar'); if (rb) rb.remove(); }
    m.id = mid(); m.from = ME;
    if (!S.c.msgs.length || S.c.msgs[S.c.msgs.length - 1].time !== '刚刚') m.time = S.c.msgs.some((x) => x.time === '刚刚') ? undefined : '刚刚';
    S.c.time = '刚刚';
    deliver(S, m);
  };

  CH.bindChat = (root, ctx, c) => {
    const S = { root, c, state: ctx.state, reply: null };
    CH.session = S;
    CH.markRead(c);
    requestAnimationFrame(() => scrollBottom(root));
    const ta = root.querySelector('.channel-field textarea');
    const sendBtn = root.querySelector('.channel-sendbtn');
    const sync = () => {
      if (!ta) return;
      sendBtn.classList.toggle('on', !!ta.value.trim());
      const ks = root.querySelector('.channel-kb .kb-send'); if (ks) { ks.classList.toggle('on', !!ta.value.trim()); ks.setAttribute('aria-disabled', String(!ta.value.trim())); }
      ta.style.height = 'auto'; ta.style.height = Math.min(ta.scrollHeight, 110) + 'px';
    };
    if (ta) {
      ta.addEventListener('input', sync);
      ta.addEventListener('keydown', (e) => { if (e.key === 'Enter' && !e.shiftKey && !e.isComposing) { e.preventDefault(); doSend(); } });
      sendBtn.addEventListener('click', () => doSend());
      // keyboard state shows a half-typed reply, so the 发送 key (same action as the composer ↑) has something to send
      if (ctx.state === 'keyboard') { if (!ta.value) { ta.value = '好的，19:30 老码头见'; } sync(); setTimeout(() => ta.focus(), 450); }
    }
    function doSend() {
      const v = ta.value.trim();
      if (!v) { ta.focus(); return; }
      ta.value = ''; sync();
      CH.send(S, { type: 'text', text: v });
    }
    S.doSend = doSend; S.ta = ta; S.sync = sync;
    // fake keyboard keys type into the field
    root.querySelectorAll('.channel-kb button').forEach((k) => k.addEventListener('click', (e) => {
      e.stopPropagation();
      const v = k.dataset.k;
      if (v === 'send') { if (!ta.value.trim()) { if (P.haptic) P.haptic('warning'); return; } return doSend(); }
      if (v === 'del') ta.value = ta.value.slice(0, -1); else ta.value += v;
      sync();
    }));
    // long-press context menu on bubbles and cards
    let timer = null; let start = null; let target = null;
    const cancel = () => { clearTimeout(timer); timer = null; if (target) target.classList.remove('pressing'); target = null; };
    root.addEventListener('pointerdown', (e) => {
      const b = e.target.closest('.channel-bubble,.channel-card');
      if (!b || !b.dataset.mid) return;
      target = b; start = [e.clientX, e.clientY];
      b.classList.add('pressing');
      timer = setTimeout(() => { const el = target; cancel(); CH.suppress = true; setTimeout(() => { CH.suppress = false; }, 600); openCtx(S, el); }, 480);
    });
    root.addEventListener('pointermove', (e) => { if (timer && start && Math.hypot(e.clientX - start[0], e.clientY - start[1]) > 8) cancel(); });
    ['pointerup', 'pointercancel', 'pointerleave'].forEach((ev) => root.addEventListener(ev, () => { if (timer) cancel(); }));
    root.addEventListener('contextmenu', (e) => { const b = e.target.closest('.channel-bubble,.channel-card'); if (b && b.dataset.mid) { e.preventDefault(); openCtx(S, b); } });
    root.addEventListener('keydown', (e) => { const b = e.target.closest('.channel-bubble'); if (b && (e.key === 'ContextMenu' || (e.shiftKey && e.key === 'F10'))) { e.preventDefault(); openCtx(S, b); } });
    // voice hold-to-talk
    const hold = root.querySelector('.channel-hold');
    if (hold) bindHold(S, hold);
    return S;
  };

  function bindHold(S, hold) {
    let rec = null; let t0 = 0; let iv = null; let y0 = 0; let cancelMode = false;
    const down = (e) => {
      e.preventDefault();
      hold.classList.add('rec'); hold.textContent = '松开 发送';
      t0 = Date.now(); y0 = e.clientY; cancelMode = false;
      rec = document.createElement('div'); rec.className = 'channel-rec';
      rec.innerHTML = `<div class="wave">${'<i></i>'.repeat(9)}</div><b data-s>0:00</b><span data-h>上滑取消发送</span>`;
      const r0 = rec;
      phone.appendChild(r0); requestAnimationFrame(() => r0.classList.add('on'));
      clearInterval(iv);
      iv = setInterval(() => { const s = Math.floor((Date.now() - t0) / 1000); r0.querySelector('[data-s]').textContent = '0:' + String(s).padStart(2, '0'); }, 200);
      document.addEventListener('pointermove', move); document.addEventListener('pointerup', up, { once: true });
    };
    const move = (e) => { cancelMode = y0 - e.clientY > 60; if (rec) { rec.classList.toggle('cancel', cancelMode); rec.querySelector('[data-h]').textContent = cancelMode ? '松开手指，取消发送' : '上滑取消发送'; } };
    const up = () => {
      document.removeEventListener('pointermove', move);
      clearInterval(iv); hold.classList.remove('rec'); hold.textContent = '按住 说话';
      const dur = Math.max(1, Math.round((Date.now() - t0) / 1000));
      if (rec) { const r = rec; r.classList.remove('on'); setTimeout(() => r.remove(), 250); rec = null; }
      if (cancelMode) return P.toast('已取消发送');
      if (Date.now() - t0 < 600) return P.toast('说话时间太短');
      CH.send(S, { type: 'voice', dur });
    };
    hold.addEventListener('pointerdown', down);
    hold.addEventListener('click', (e) => e.stopPropagation());
  }

  function openCtx(S, el0) {
    // the row may have been re-rendered (read receipt / reply) while the finger was down
    const el = el0.isConnected ? el0 : S.root.querySelector(`[data-mid="${el0.dataset.mid}"]`);
    if (!el) return;
    const m = S.c.msgs.find((x) => x.id === el.dataset.mid);
    if (!m) return;
    const me = m.from === ME;
    const pr = phone.getBoundingClientRect();
    const r = el.getBoundingClientRect();
    const ov = document.createElement('div');
    ov.className = 'channel-ctx';
    ov.setAttribute('role', 'menu');
    const items = [];
    if (m.type === 'text') items.push(['copy', '复制', 'copy']);
    items.push(['reply', '回复', 'reply']);
    items.push(['forward', '转发', 'share']);
    if (m.type === 'image') items.push(['save', '保存图片', 'down']);
    if (me) items.push(['recall', '撤回', 'undo']);
    if (me) items.push(['delete', '删除', 'trash', true]);
    else items.push(['report', '举报', 'warn', true]);
    const clone = el.cloneNode(true);
    clone.classList.remove('pressing');
    const cw = r.width; const ch = r.height;
    let top = r.top - pr.top;
    const menuH = items.length * 46; const total = 54 + ch + 10 + menuH;
    const maxTop = pr.height - 40 - total + 54;
    if (top > maxTop) top = Math.max(110, maxTop);
    if (top < 110) top = 110;
    const left = r.left - pr.left;
    const right = pr.width - (r.left - pr.left) - cw;
    ov.innerHTML = `<div class="reacts" style="top:${top - 54}px;${me ? `right:${Math.max(8, right)}px` : `left:${Math.max(8, left)}px`}">${REACTS.map((e) => `<button data-react="${e}" aria-label="回应 ${e}">${e}</button>`).join('')}</div><div class="menu" style="top:${top + ch + 10}px;${me ? `right:${Math.max(8, right)}px;transform-origin:top right` : `left:${Math.max(8, left)}px;transform-origin:top left`}">${items.map(([k, t, ic, d]) => `<button data-k="${k}" class="${d ? 'destructive' : ''}" role="menuitem">${t}${I(ic, 18)}</button>`).join('')}</div>`;
    clone.style.cssText = `top:${top}px;left:${left}px;width:${cw}px;height:${ch}px;margin:0`;
    clone.classList.add('clone');
    ov.appendChild(clone);
    phone.appendChild(ov);
    requestAnimationFrame(() => ov.classList.add('on'));
    const close = () => { ov.classList.remove('on'); setTimeout(() => ov.remove(), 230); };
    ov.addEventListener('click', (e) => {
      e.stopPropagation();
      const rb = e.target.closest('[data-react]');
      const it = e.target.closest('[data-k]');
      close();
      if (rb) return CH.toggleReact(S, m, rb.dataset.react);
      if (!it) return;
      const k = it.dataset.k;
      if (k === 'copy') { try { navigator.clipboard && navigator.clipboard.writeText(m.text); } catch (_) { /* ignore */ } P.toast('已复制'); }
      if (k === 'reply') CH.startReply(S, m);
      if (k === 'forward') setTimeout(() => P.openSheet('chanForward'), 260);
      if (k === 'save') P.toast('已保存到相册');
      if (k === 'recall') { m.type = m.type === 'text' ? 'recalled' : 'recalled'; rerenderMsg(S, m); P.toast('已撤回'); CH.syncBadges(); }
      if (k === 'delete') setTimeout(() => P.openDialog({ title: '删除这条消息？', msg: '只会从你的设备上删除，对方仍能看到。', ok: '删除', danger: true, then: { chanact: 'delMsg', chanarg: m.id } }), 240);
      if (k === 'report') setTimeout(() => CH.acts.reportReason(m.id), 240);
    });
  }
  CH.toggleReact = (S, m, e) => {
    m.reacts = m.reacts || {};
    const ws = m.reacts[e] || (m.reacts[e] = []);
    const i = ws.indexOf(ME);
    if (i >= 0) ws.splice(i, 1); else ws.push(ME);
    if (!ws.length) delete m.reacts[e];
    rerenderMsg(S, m);
  };
  CH.startReply = (S, m) => {
    S.reply = m.id;
    const comp = S.root.querySelector('.channel-composer');
    if (!comp) return;
    let rb = comp.querySelector('.channel-replybar');
    if (!rb) { rb = document.createElement('div'); rb.className = 'channel-replybar'; comp.insertBefore(rb, comp.firstChild); }
    rb.innerHTML = `${I('reply', 16)}<span>回复 ${esc(m.from === ME ? '我' : person(m.from).name)}：${esc(CH.previewMsg(m))}</span><button aria-label="取消回复" data-x>${I('xmark', 14)}</button>`;
    rb.querySelector('[data-x]').addEventListener('click', (e) => { e.stopPropagation(); S.reply = null; rb.remove(); });
    if (S.ta) S.ta.focus();
  };

  /* chat actions */
  const sess = () => CH.session && CH.session.root.isConnected ? CH.session : null;
  CH.acts.viewImg = (id) => { const S = sess(); if (!S) return; const imgs = S.c.msgs.filter((m) => m.type === 'image'); CH.viewer(imgs.map((m) => m.src), Math.max(0, imgs.findIndex((m) => m.id === id))); };
  CH.acts.playVoice = (id, el) => {
    const S = sess(); if (!S) return;
    const m = S.c.msgs.find((x) => x.id === id); if (!m) return;
    const v = el.querySelector('.channel-voice');
    if (v.classList.contains('playing')) { v.classList.remove('playing'); return; }
    S.root.querySelectorAll('.channel-voice.playing').forEach((x) => x.classList.remove('playing'));
    v.classList.add('playing');
    if (m.unplayed) { m.unplayed = false; const row = el.closest('.channel-row'); const d = row && row.querySelector('.channel-unplayed'); if (d) d.remove(); }
    setTimeout(() => v.classList.remove('playing'), Math.min(m.dur, 8) * 1000);
  };
  CH.acts.navTo = (a) => P.openActionSheet({ title: a.name + ' · ' + (a.addr || ''), items: [{ t: '在地图中查看', push: 'roam-map' }, { t: 'Apple 地图', toast: '正在打开 Apple 地图' }, { t: '高德地图', toast: '正在打开高德地图' }, { t: '腾讯地图', toast: '正在打开腾讯地图' }, { t: '复制地址', toast: '地址已复制' }] });
  CH.acts.openRoute = (a) => (a.signup ? P.nav.push('ticket-wallet') : P.nav.push('topic-detail', { id: a.id }));
  CH.acts.cardOpen = (page) => P.nav.push(page || 'notifications');
  CH.acts.noticeToggle = (a, el) => el.classList.toggle('open');
  CH.acts.react = (a) => { const S = sess(); if (!S) return; const m = S.c.msgs.find((x) => x.id === a.id); if (m) CH.toggleReact(S, m, a.e); };
  CH.acts.jumpTo = (id) => { const S = sess(); if (!S) return; const r = S.root.querySelector(`[data-row="${id}"]`); if (r) { CH.scrollToEl(S.root, r); const b = r.querySelector('.channel-bubble,.channel-card'); if (b) { b.classList.add('pressing'); setTimeout(() => b.classList.remove('pressing'), 500); } } else P.toast('原消息已不在当前列表'); };
  CH.acts.resend = (id) => P.openActionSheet({ title: '这条消息没有发送成功', items: [{ t: '重新发送', chanact: 'resendGo', chanarg: id }, { t: '删除', destructive: true, chanact: 'delMsg', chanarg: id }] });
  CH.acts.resendGo = (id) => {
    const S = sess(); if (!S) return;
    const m = S.c.msgs.find((x) => x.id === id); if (!m) return;
    if (S.state === 'failed' || S.state === 'offline') { S.state = 'normal'; }
    m.failed = false; m.sending = true; rerenderMsg(S, m);
    setTimeout(() => { m.sending = false; rerenderMsg(S, m); P.toast('已重新发送'); scriptReply(S); }, 700);
  };
  CH.acts.delMsg = (id) => {
    const S = sess(); if (!S) return;
    const i = S.c.msgs.findIndex((x) => x.id === id); if (i < 0) return;
    S.c.msgs.splice(i, 1);
    const r = S.root.querySelector(`[data-row="${id}"]`);
    if (r) { r.style.maxHeight = r.offsetHeight + 'px'; r.classList.add('channel-out'); setTimeout(() => r.remove(), 450); }
    CH.syncBadges();
  };
  CH.acts.reedit = (id) => { const S = sess(); if (!S) return; const m = S.c.msgs.find((x) => x.id === id); if (m && S.ta) { S.ta.value = m.text; S.sync(); S.ta.focus(); } };
  CH.acts.loadMore = (a, el) => {
    const S = sess(); if (!S) return;
    el.classList.add('busy'); el.textContent = '正在加载更早消息';
    setTimeout(() => {
      if (S.state === 'load-more') { el.outerHTML = `<div class="banner err" style="margin:6px 0 10px">${I('warn', 16)}更早消息没有加载 <button class="link" style="margin-left:auto" ${CH.act('loadMoreRetry')}>重试</button></div>`; return; }
      const older = CH.olderMsgs(S.c);
      S.c.msgs.unshift(...older);
      const box = S.root.querySelector('.channel-msgs');
      const h0 = S.root.scrollHeight;
      const tmp = document.createElement('div');
      tmp.innerHTML = older.map((m) => CH.msgHtml(S.c, m, {})).join('');
      el.remove();
      [...tmp.childNodes].reverse().forEach((n) => box.insertBefore(n, box.firstChild));
      S.root.scrollTop += S.root.scrollHeight - h0;
      S.c.noMore = true;
    }, 800);
  };
  CH.acts.loadMoreRetry = (a, el) => { const S = sess(); if (!S) return; S.state = 'normal'; const b = el.closest('.banner'); const btn = document.createElement('button'); btn.className = 'channel-loadmore'; btn.setAttribute('data-chanact', 'loadMore'); btn.setAttribute('data-chanarg', ''); btn.textContent = '加载更早消息'; b.replaceWith(btn); btn.click(); };
  CH.acts.plus = (a, el) => {
    el.classList.add('rot'); setTimeout(() => el.classList.remove('rot'), 400);
    P.openActionSheet({ title: '发送', items: [{ t: '图片', chanact: 'attach', chanarg: 'image' }, { t: '拍摄', chanact: 'attach', chanarg: 'camera' }, { t: '位置', chanact: 'attach', chanarg: 'location' }, { t: '路线', chanact: 'attach', chanarg: 'route' }, { t: '语音', chanact: 'attach', chanarg: 'voice' }] });
  };
  CH.acts.attach = (k, el, top, inOv) => {
    const S = sess(); if (!S) return;
    const pics = ['fe-night.jpg', 'shanghai-slice.jpg', 'city-camera.jpg', 'flavor-tour.jpg', 'treasure-hunter.jpg'];
    if (k === 'image' || k === 'camera') return CH.later(inOv, () => P.openSheet('chanPhotos'));
    if (k === 'location') return CH.later(inOv, () => P.openSheet('chanLocation'));
    if (k === 'route') return CH.later(inOv, () => { if (CH.curState().indexOf('routes-') !== 0) CH.routeMode = ''; P.openSheet('chanRoutes'); });
    if (k === 'voice') return CH.acts.voiceMode(true);
    if (k === 'pic') CH.send(S, { type: 'image', src: img(pics[el.dataset.i || 0] || pics[0]) });
  };
  CH.acts.sendPhoto = (i) => { const S = sess(); if (!S) return; const pics = ['fe-night.jpg', 'shanghai-slice.jpg', 'city-camera.jpg', 'flavor-tour.jpg', 'treasure-hunter.jpg', 'heat-escape.jpg']; CH.send(S, { type: 'image', src: img(pics[i] || pics[0]) }); };
  CH.acts.sendLocation = (a) => { const S = sess(); if (S) CH.send(S, { type: 'location', name: a.name, addr: a.addr }); };
  CH.acts.sendRoute = (id) => { const S = sess(); if (S) CH.send(S, { type: 'route', topic: id }); };
  CH.acts.voiceMode = (on) => {
    const S = sess(); if (!S) return;
    const bar = S.root.querySelector('.channel-composer .bar'); if (!bar) return;
    const field = bar.querySelector('.channel-field'); let hold = bar.querySelector('.channel-hold');
    const vbtn = bar.querySelector('[data-chanact="voiceMode"]');
    if (on === true || (on == null && !hold)) {
      field.hidden = true;
      if (!hold) { hold = document.createElement('button'); hold.className = 'channel-hold'; hold.textContent = '按住 说话'; hold.setAttribute('aria-label', '按住说话，松开发送'); field.after(hold); bindHold(S, hold); }
      hold.hidden = false;
      if (vbtn) { vbtn.innerHTML = I('keyboard', 20); vbtn.setAttribute('aria-label', '切换到键盘'); vbtn.dataset.chanarg = 'false'; }
    } else {
      field.hidden = false; if (hold) hold.remove();
      if (vbtn) { vbtn.innerHTML = I('mic', 20); vbtn.setAttribute('aria-label', '切换到语音'); vbtn.dataset.chanarg = ''; }
      if (S.ta) S.ta.focus();
    }
  };
  CH.acts.emoji = () => P.openSheet('chanEmoji');
  CH.acts.insertEmoji = (e) => { const S = sess(); if (S && S.ta) { S.ta.value += e; S.sync(); } };

  /* composer markup shared by both chat pages */
  CH.composer = (state, opts) => {
    const o = opts || {};
    if (o.readonly) return `<div class="channel-composer"><div class="channel-tip">${esc(o.readonly)}</div></div>`;
    if (state === 'blocked') return `<div class="channel-composer"><div class="channel-tip">你已拉黑对方，无法发送消息 <button ${CH.act('unblock')}>解除拉黑</button></div></div>`;
    if (state === 'banned') return `<div class="channel-composer"><div class="channel-tip">你已被管理员禁言至 今天 23:59 <button data-push="appeal">申诉</button></div></div>`;
    if (['loading', 'error', 'missing', 'ended', 'no-permission', 'not-member'].includes(state)) return `<div class="channel-composer"><div class="bar" style="opacity:.45;pointer-events:none"><span class="channel-cbtn">${I('plus', 20)}</span><div class="channel-field"><textarea disabled placeholder="会话不可用" aria-label="会话不可用"></textarea><span class="channel-sendbtn">${I('send', 16)}</span></div></div></div>`;
    const voice = state === 'voice';
    const kb = state === 'keyboard' ? `<div class="channel-kb" aria-label="键盘">${['qwertyuiop', 'asdfghjkl', 'zxcvbnm'].map((r, i) => `<div>${i === 2 ? '<button class="w" data-k="">⇧</button>' : ''}${[...r].map((k) => `<button data-k="${k}">${k}</button>`).join('')}${i === 2 ? '<button class="w" data-k="del" aria-label="删除">⌫</button>' : ''}</div>`).join('')}<div><button class="w" data-k="">123</button><button class="w" data-k="😀">😀</button><button class="sp" data-k=" ">空格</button><button class="w kb-send" data-k="send">发送</button></div></div>` : '';
    return `<div class="channel-composer">${o.mentionBar || ''}<div class="bar"><button class="channel-cbtn" ${CH.act('plus')} aria-label="添加图片、位置或路线">${I('plus', 20)}</button><button class="channel-cbtn" ${CH.act('voiceMode', voice ? false : '')} aria-label="${voice ? '切换到键盘' : '切换到语音'}">${I(voice ? 'keyboard' : 'mic', 20)}</button><div class="channel-field"${voice ? ' hidden' : ''}><textarea rows="1" placeholder="${esc(o.placeholder || '发消息…')}" aria-label="消息内容"></textarea><button class="channel-cbtn" style="width:36px;height:36px;background:none" ${CH.act('emoji')} aria-label="表情">${I('smile', 20)}</button><button class="channel-sendbtn" aria-label="发送">${I('send', 16)}</button></div>${voice ? '<button class="channel-hold" aria-label="按住说话，松开发送">按住 说话</button>' : ''}</div>${kb}</div>`;
  };

  /* sheets shared by both chat pages */
  CH.chatSheets = {
    chanPhotos: () => `<h4>选择图片</h4><div style="display:grid;grid-template-columns:repeat(3,1fr);gap:4px;padding:0 12px">${['fe-night.jpg', 'shanghai-slice.jpg', 'city-camera.jpg', 'flavor-tour.jpg', 'treasure-hunter.jpg', 'heat-escape.jpg'].map((n, i) => `<button style="border:0;padding:0;background:none;cursor:pointer;aspect-ratio:1;border-radius:8px;overflow:hidden" ${CH.act('sendPhoto', i)} aria-label="发送第 ${i + 1} 张"><img src="${img(n)}" alt="" style="width:100%;height:100%;object-fit:cover"></button>`).join('')}</div><div class="pad" style="margin-top:14px"><button class="btn secondary" ${CH.act('cameraShot')}>${I('camera', 18)}拍摄</button></div>`,
    chanLocation: () => `<h4>发送位置</h4><div class="searchf" style="margin-bottom:10px">${I('search', 16)}<input placeholder="搜索地点" aria-label="搜索地点" data-chan-filter=".channel-srow"></div><div class="channel-sheet-list">${[['我的位置', '上海市黄浦区中山东一路 · 精确到 15 米'], ['老码头', '上海市黄浦区中山南路 505 号'], ['四行仓库', '上海市静安区光复路 1 号'], ['豫园', '上海市黄浦区福佑路 168 号'], ['武康大楼', '上海市徐汇区淮海中路 1850 号']].map(([n, a]) => `<div class="channel-srow" ${CH.act('sendLocation', { name: n, addr: a })} role="button"><span class="channel-card" style="width:44px;height:44px;border-radius:12px;display:grid;place-items:center;flex:0 0 auto;background:rgba(10,132,255,.18);color:#64A8FF;border:0">${I('pin', 20)}</span><div class="tx"><b>${n}</b><span>${a}</span></div></div>`).join('')}</div>`,
    chanRoutes: () => {
      const head = `<h4>选择路线</h4><div class="searchf" style="margin-bottom:10px">${I('search', 16)}<input placeholder="搜索路线" aria-label="搜索路线" data-chan-filter=".channel-srow"></div>`;
      if (CH.routeMode === 'loading') return head + P.ui.skeleton('list');
      if (CH.routeMode === 'error') return head + `<div class="banner err" style="margin:8px 16px">路线没有加载 <button class="link" ${CH.act('routeRetry')}>重试</button></div>`;
      return head + `<div class="channel-sheet-list">${P.data.topics.map((tp) => `<div class="channel-srow" ${CH.act('sendRoute', tp.id)} role="button"><img src="${tp.img}" alt=""><div class="tx"><b>${tp.title}</b><span>${(3 + tp.price / 20).toFixed(1)} km · ${4 + (tp.price % 4)} 个点</span></div></div>`).join('')}<div class="state-box" data-chan-none hidden style="margin:10px 16px;padding:20px"><b style="font-size:15px">没有找到路线</b><p>换个关键词试试</p></div></div>`;
    },
    reviewLog: () => {
      const mode = CH.reviewMode || 'ready';
      const detail = mode === 'loading'
        ? '<p role="status">正在读取当前审核记录…</p>'
        : mode === 'error'
          ? `<div class="banner err">审核记录没有加载<p class="small" style="margin:6px 0 0">网络异常，审核记录没有加载</p><button class="link" ${CH.act('reviewRetry')}>重试</button></div>`
          : '<p>当前审核状态：审核未通过</p><p>今天 09:12 提交审核</p><p>今天 09:40 审核未通过：含广告</p>';
      return `<h4>生成时记录</h4><div class="pad"><p style="margin-top:0">你提交的内容未通过审核</p><p>原因：含广告</p><p>联系客服并提供任务编号</p><div class="group-title" style="margin:12px 0 8px">当前审核记录</div>${detail}</div>`;
    },
    chanEmoji: () => `<h4>表情</h4><div class="channel-emojis">${CH.emojis.map((e) => `<button data-keep ${CH.act('insertEmoji', e)} aria-label="${e}">${e}</button>`).join('')}</div><div class="pad" style="margin-top:12px"><button class="btn primary" data-close>完成</button></div>`,
    chanForward: () => `<h4>转发给</h4><div class="channel-sheet-list">${Object.values(CH.convs).filter((c) => !c.sys && !c.hidden && !c.left && !c.readonly).map((c) => `<div class="channel-pick" ${CH.act('forwardTo', c.id)} role="button"><span class="mav" style="background:${c.color || person(c.peer).color || '#555'}">${c.peer && person(c.peer).avatar ? `<img src="${person(c.peer).avatar}" alt="">` : esc(c.letter || person(c.peer).letter || c.name[0])}</span><div class="tx"><b>${esc(c.name)}</b><span>${c.kind === 'channel' ? '频道 · ' + (c.members || []).length + ' 人' : '私信'}</span></div>${I('chev', 14)}</div>`).join('')}</div>`,
  };
  CH.acts.cameraShot = () => { P.toast('拍摄完成'); setTimeout(() => CH.acts.sendPhoto(2), 400); };
  CH.acts.forwardTo = (id) => { const c = CH.convs[id]; P.toast('已转发给 ' + (c ? c.name : '')); };
  CH.acts.unblock = () => P.openDialog({ title: '解除拉黑？', msg: '解除后可以继续和对方聊天。', ok: '解除拉黑', then: { state: 'normal' } });
  CH.acts.openReview = () => { CH.reviewMode = CH.reviewMode || 'ready'; P.openSheet('reviewLog'); };
  CH.acts.reviewRetry = () => { CH.reviewMode = 'ready'; setTimeout(() => P.openSheet('reviewLog'), 340); };
  CH.acts.routeRetry = () => { CH.routeMode = ''; setTimeout(() => P.openSheet('chanRoutes'), 340); };

  // live filtering inside sheets
  document.addEventListener('input', (e) => {
    const f = e.target.closest('[data-chan-filter]');
    if (!f) return;
    const scope = f.closest('.sheet,.screen') || document;
    const q = f.value.trim().toLowerCase();
    let n = 0;
    scope.querySelectorAll(f.dataset.chanFilter).forEach((r) => { const hit = !q || r.textContent.toLowerCase().includes(q); r.hidden = !hit; if (hit) n++; });
    const none = scope.querySelector('[data-chan-none]'); if (none) none.hidden = n > 0;
  });

  /* ---------------- wrappers around the core roots (runtime only; pages/core untouched) ---------------- */
  // 频道 root: live unread badges / previews from the store, created channels appear, left channels disappear, search filters.
  function wrapBind(id, extra) {
    const def = P.pages[id];
    if (!def) return;
    const orig = def.bind;
    def.bind = function (root, ctx) { if (orig) orig(root, ctx); try { extra(root, ctx); } catch (e) { console.error(e); } };
  }
  CH.wrapCore = () => {
    // 频道 root is owned by pages/channel/discord.js (Discord-style server rail + channel list); live badges re-render there.
    // 帖文 feed (post-feed, split out of the 俱乐部 root): freshly published post lands at the top with an insert animation;
    // posts without media drop the empty media block.
    wrapBind('post-feed', (root) => {
      root.querySelectorAll('[data-push="post-detail"]').forEach((card) => {
        let p = {}; try { p = JSON.parse(card.dataset.params || '{}'); } catch (_) { /* ignore */ }
        const post = P.data.posts.find((x) => x.id === p.id);
        if (post && !post.img) { const m = card.querySelector('.pcard'); if (m) m.remove(); }
        if (post && post.mine) { const a = card.querySelector('img.avatar'); if (a) a.src = P.data.me.avatar; }
        if (post && post.id === CH.justPosted) { card.classList.add('channel-insert'); CH.justPosted = null; }
      });
    });
  };
  // run after every page module registered (manifest loads files sequentially; Proto.start runs last)
  const start = P.start;
  P.start = function () { CH.wrapCore(); return start.apply(this, arguments); };
})(window.Proto);
