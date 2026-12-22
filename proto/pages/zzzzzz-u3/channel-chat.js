/* u3 · 12-22 · channel-chat (群聊) and im-chat (one person) — one file, one look.
   Replaces the old pages from proto/pages/channel/chat.js (+ the Discord skin in discord.js) with the approved drawing
   handoff/u3/channel-chat.html: glass top bar (back · pill · picture), one pinned message, white bubbles for me and
   #1c1c1e bubbles for others, place / route / photo / poll cards, ring → check sending state, long-press menu with a
   blurred background, ＋ sheet 发送 (图片 位置 路线 投票), read-only line and slow-mode countdown.
   Keeps the ids, routes, incoming links and every old state except `voice`. Sample people and messages are prototype
   data only. Everything is scoped under .screen[data-page="channel-chat"|"im-chat"] with the u3- prefix. */
(function (P) {
  'use strict';
  const { ui, esc } = P;
  const CH = P.chan;
  if (!CH || !P.pages['channel-chat'] || !P.pages['im-chat']) return;
  const ME = 'me';
  const A = (n) => 'assets/' + n;
  const SC = '.screen:is([data-page="channel-chat"],[data-page="im-chat"])';

  /* ---------------- icons (from handoff/u3/_kit.html, ids prefixed so other u3 pages cannot collide) ---------------- */
  const SYM = {
    back: '<path d="M15 5l-7 7 7 7"/>', chev: '<path d="M9 5l7 7-7 7"/>', plus: '<path d="M12 5v14M5 12h14"/>', up: '<path d="M12 19V5M6 11l6-6 6 6"/>',
    check: '<path d="M5 12.5l4.5 4.5L19 7.5"/>', reply: '<path d="M10 6L4 11.5 10 17v-3.5c5 0 8 1 10 4.5 0-6-4-9.5-10-9.5z"/>',
    copy: '<rect x="8" y="8" width="11" height="12" rx="2.5"/><path d="M5 16V6.5A2.5 2.5 0 0 1 7.5 4H15"/>', thumb: '<path d="M9 4h6l-1 6 3 3.5H7L10 10z"/><path d="M12 13.5V21"/>',
    undo: '<path d="M8 5L4 9l4 4"/><path d="M4 9h10a5.5 5.5 0 0 1 0 11h-3"/>', flag: '<path d="M6 21V4h11l-2.5 4L17 12H6"/>',
    pen: '<path d="M12 20H5V5h8"/><path d="M19 4.5a2 2 0 0 1 .5 3L12 15l-3.5.8.8-3.5L17 4.5a1.6 1.6 0 0 1 2 0z"/>', x: '<path d="M6 6l12 12M18 6L6 18"/>',
    photo: '<rect x="4" y="5" width="16" height="14" rx="3"/><path d="M5 17l4.5-4.5 3 3 2.5-2.5 4 4"/><circle cx="15.5" cy="9" r="1.2"/>',
    pin: '<path d="M12 21s7-6.2 7-11.5A7 7 0 0 0 5 9.5C5 14.8 12 21 12 21z"/><circle cx="12" cy="9.5" r="2.5"/>',
    route: '<circle cx="6" cy="18" r="2.2"/><circle cx="18" cy="6" r="2.2"/><path d="M8.2 18H15a3 3 0 0 0 0-6H9a3 3 0 0 1 0-6h6.8"/>',
    poll: '<path d="M6 19v-7M12 19V5M18 19v-4" stroke-width="2.6"/>', belloff: '<path d="M6 16V11a6 6 0 0 1 9-5.2M18 10v6l1.5 2H8"/><path d="M10 20.5a2 2 0 0 0 4 0M4 4l16 16"/>',
    search: '<circle cx="11" cy="11" r="6.5"/><path d="M16 16l4.5 4.5"/>', clock: '<circle cx="12" cy="12" r="8"/><path d="M12 7.5V12l3 2"/>',
    warn: '<path d="M12 8v5M12 16.5h.01"/><circle cx="12" cy="12" r="8.5"/>', stop: '<rect x="6.5" y="6.5" width="11" height="11" rx="2.5"/>', bang: '<circle cx="12" cy="12" r="9" fill="currentColor" stroke="none"/><path d="M12 7.5v5.5M12 16.3v.2" stroke="#000" stroke-width="2.4"/>',
  };
  if (!document.getElementById('u3cc-sprite')) {
    const s = document.createElement('div');
    s.id = 'u3cc-sprite';
    s.innerHTML = `<svg width="0" height="0" style="position:absolute" aria-hidden="true">${Object.entries(SYM).map(([k, v]) => `<symbol id="u3cc-${k}" viewBox="0 0 24 24">${v}</symbol>`).join('')}</svg>`;
    document.body.appendChild(s);
  }
  const ic = (k, z, cls) => `<svg class="u3-i${cls ? ' ' + cls : ''}" style="width:${z}px;height:${z}px" aria-hidden="true"><use href="#u3cc-${k}"/></svg>`;

  /* ---------------- CSS (only the _kit.html rules this page uses, scoped) ---------------- */
  if (!document.getElementById('u3-channel-chat-css')) {
    const st = document.createElement('style');
    st.id = 'u3-channel-chat-css';
    const R = (sel, body) => sel.split(',').map((x) => `${SC} ${x.trim()}`).join(',') + `{${body}}`;
    st.textContent = [
      `${SC}{background:#000;overflow:hidden}`,
      R('.u3-cc', 'position:absolute;inset:0;background:#000;color:#fff;font-family:-apple-system,BlinkMacSystemFont,"PingFang SC","Helvetica Neue",sans-serif;-webkit-font-smoothing:antialiased;overflow:hidden'),
      R('.u3-i', 'stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto;display:block'),
      R('.u3-scroll', 'position:absolute;inset:0;overflow-y:auto;overflow-x:hidden;scrollbar-width:none;overscroll-behavior:contain;transition:padding-bottom .35s cubic-bezier(.2,.8,.2,1)'),
      R('.u3-scroll::-webkit-scrollbar', 'display:none'),
      R('.u3-av', 'border-radius:50%;object-fit:cover;flex:0 0 auto;display:block'),
      R('.u3-ini', 'border-radius:50%;background:#2c2c2e;color:#fff;font-weight:600;display:flex;align-items:center;justify-content:center;flex:0 0 auto'),
      R('.u3-c', 'border:0;padding:0;font:inherit;cursor:pointer;border-radius:50%;background:rgba(44,44,46,.72);-webkit-backdrop-filter:blur(18px);backdrop-filter:blur(18px);display:flex;align-items:center;justify-content:center;color:#fff;flex:0 0 auto;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14)'),
      R('.u3-c.w', 'background:#fff;color:#000'),
      R('.u3-c.cd', 'background:#3a3a3c;color:#fff;width:auto!important;min-width:44px;padding:0 10px;border-radius:16px;font-size:13px;font-weight:600;font-variant-numeric:tabular-nums'),
      R('button.u3-c:active,.u3-act:active,.u3-pill:active', 'transform:scale(.96)'),
      /* top bar */
      R('.u3-ch', 'position:absolute;left:0;right:0;top:0;padding:54px 14px 26px;display:flex;align-items:center;justify-content:space-between;gap:10px;z-index:7;background:linear-gradient(180deg,#000 80%,rgba(0,0,0,0));pointer-events:none'),
      R('.u3-ch>*', 'pointer-events:auto'),
      R('.u3-pill', 'border:0;font:inherit;color:#fff;cursor:pointer;min-width:0;max-width:62%;height:44px;border-radius:22px;padding:0 20px;background:rgba(44,44,46,.78);-webkit-backdrop-filter:blur(20px);backdrop-filter:blur(20px);text-align:center;display:flex;flex-direction:column;justify-content:center;line-height:1.2;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14)'),
      R('.u3-pill b', 'font-size:15px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis'),
      R('.u3-pill small', 'font-size:11.5px;color:#aeaeb2;display:flex;align-items:center;justify-content:center;gap:3px;white-space:nowrap'),
      R('.u3-ch .pic', 'border:0;padding:0;background:none;cursor:pointer;border-radius:50%'),
      R('.u3-ch .pic.none', 'cursor:default'),
      /* pinned */
      R('.u3-pinb', 'position:absolute;left:14px;right:14px;top:106px;z-index:7;background:rgba(44,44,46,.82);-webkit-backdrop-filter:blur(20px);backdrop-filter:blur(20px);border-radius:22px;padding:8px 8px 8px 16px;display:flex;align-items:center;gap:10px;font-size:14px;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14);min-height:50px'),
      R('.u3-pinb .tx', 'flex:1;min-width:0;cursor:pointer;background:none;border:0;padding:0;font:inherit;color:inherit;text-align:left'),
      R('.u3-pinb b', 'display:block;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis'),
      R('.u3-run', 'border:0;font:inherit;font-size:15px;color:inherit;min-height:44px;padding:0 16px;cursor:pointer;text-align:left'),
      R('.u3-run b', 'flex:1'),
      R('.u3-pinb small', 'color:#aeaeb2;font-size:12.5px'),
      R('.u3-act', 'border:0;font:inherit;cursor:pointer;height:32px;border-radius:16px;padding:0 14px;font-size:13.5px;font-weight:600;background:#fff;color:#000;display:flex;align-items:center;flex:0 0 auto'),
      R('.u3-act.g', 'background:#48484a;color:#fff'),
      /* messages */
      R('.u3-ms', 'padding:114px 12px 96px;display:flex;flex-direction:column;gap:3px;min-height:100%;justify-content:flex-end'),
      R('.u3-cc.pinned .u3-ms', 'padding-top:168px'),
      R('.u3-m', 'display:flex;gap:8px;align-items:flex-end;max-width:86%;position:relative'),
      R('.u3-m.me', 'align-self:flex-end;flex-direction:row-reverse'),
      R('.u3-m .col', 'display:flex;flex-direction:column;min-width:0;align-items:flex-start'),
      R('.u3-m.me .col', 'align-items:flex-end'),
      R('.u3-b', 'background:#1c1c1e;border-radius:18px;padding:7px 12px 8px;font-size:15.5px;line-height:1.35;min-width:0;overflow-wrap:anywhere;-webkit-user-select:none;user-select:none;cursor:default;transition:transform .2s'),
      R('.u3-m.me .u3-b', 'background:#fff;color:#000'),
      R('.u3-b .nm', 'display:block;font-size:12.5px;font-weight:600;color:#aeaeb2;margin-bottom:1px'),
      R('.u3-nm2', 'display:block;font-size:12.5px;font-weight:600;color:#aeaeb2;margin:0 0 3px 12px'),
      R('.u3-b time', 'font-size:10.5px;color:#8e8e93;margin-left:8px;float:right;margin-top:6px;display:inline-flex;gap:3px;align-items:center;font-variant-numeric:tabular-nums'),
      R('.u3-m.me time', 'color:#6c6c70'),
      R('.u3-m.t .u3-b', 'border-bottom-left-radius:6px'),
      R('.u3-m.me.t .u3-b', 'border-bottom-left-radius:18px;border-bottom-right-radius:6px'),
      R('.u3-m .sp', 'width:30px;flex:0 0 auto'),
      R('.u3-tm', 'align-self:center;color:#8e8e93;font-size:12px;padding:12px 0 8px'),
      R('.u3-sys', 'align-self:center;color:#8e8e93;font-size:12.5px;padding:6px 16px;text-align:center;max-width:88%'),
      R('.u3-sys button', 'border:0;background:none;color:#fff;font:inherit;font-weight:600;cursor:pointer;margin-left:6px;padding:0'),
      R('.u3-ring', 'width:9px;height:9px;border-radius:50%;border:1.5px solid currentColor;border-top-color:transparent;display:inline-block;animation:u3ccSpin .8s linear infinite'),
      R('.u3-m.queued .u3-ring', 'animation:none;border-top-color:currentColor;opacity:.7'),
      R('.u3-fail', 'border:0;background:none;padding:0;color:#ff6961;cursor:pointer;align-self:center;width:28px;height:28px;display:flex;align-items:center;justify-content:center'),
      R('.u3-q', 'display:block;border-left:2px solid #8e8e93;background:rgba(255,255,255,.07);border-radius:4px 8px 8px 4px;padding:3px 8px;margin:2px 0 4px;font-size:13px;line-height:1.3;cursor:pointer;max-width:100%;white-space:nowrap;overflow:hidden;text-overflow:ellipsis'),
      R('.u3-m.me .u3-q', 'background:rgba(0,0,0,.06);border-left-color:#000'),
      R('.u3-q b', 'font-weight:600;margin-right:4px'),
      R('.u3-ed', 'font-style:normal'),
      /* cards */
      R('.u3-mapc', 'width:min(69vw,277px);width:277px;max-width:100%;border-radius:18px;overflow:hidden;background:#1c1c1e;cursor:pointer;-webkit-user-select:none;user-select:none'),
      R('.u3-m.t .u3-mapc', 'border-bottom-left-radius:6px'),
      R('.u3-m.me.t .u3-mapc', 'border-bottom-left-radius:18px;border-bottom-right-radius:6px'),
      R('.u3-mapc .mp', `height:130px;background:url(${A('gameplay/map-9914601-dark.jpg')}) center/160%;filter:grayscale(1) brightness(1.5) contrast(1.1)`),
      R('.u3-mapc .cv', 'height:130px;background-size:cover;background-position:center'),
      R('.u3-mapc .wrapm', 'position:relative'),
      R('.u3-mapc .dot', 'position:absolute;left:50%;top:50%;margin:-9px;width:18px;height:18px;border-radius:50%;background:#fff;border:4px solid #000;box-shadow:0 0 0 2px #fff'),
      R('.u3-mapc .ft', 'display:flex;align-items:center;padding:9px 12px;gap:8px;font-size:14.5px;font-weight:600'),
      R('.u3-mapc .ft>div', 'min-width:0'),
      R('.u3-mapc small', 'display:block;font-weight:400;color:#8e8e93;font-size:12px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis'),
      R('.u3-mapc .ft .go', 'margin-left:auto;color:#636366'),
      R('.u3-ph', 'display:block;width:277px;max-width:100%;max-height:300px;object-fit:cover;border-radius:18px;cursor:zoom-in;background:#1c1c1e;-webkit-user-select:none;user-select:none;-webkit-user-drag:none'),
      R('.u3-m.t .u3-ph', 'border-bottom-left-radius:6px'),
      R('.u3-m.me.t .u3-ph', 'border-bottom-left-radius:18px;border-bottom-right-radius:6px'),
      R('.u3-phw', 'position:relative'),
      R('.u3-phw time', 'position:absolute;right:8px;bottom:8px;font-size:10.5px;color:#fff;background:rgba(0,0,0,.45);border-radius:9px;padding:1px 7px;display:inline-flex;gap:3px;align-items:center'),
      R('.u3-poll', 'width:310px;max-width:100%'),
      R('.u3-poll h5', 'font-size:15.5px;font-weight:600;margin:0 0 8px'),
      R('.u3-opt', 'position:relative;height:36px;border-radius:12px;background:#2c2c2e;margin-top:6px;overflow:hidden;display:flex;align-items:center;padding:0 12px;font-size:14px;cursor:pointer;width:100%;border:0;font-family:inherit;color:#fff;text-align:left'),
      R('.u3-m.me .u3-opt', 'background:#e5e5ea;color:#000'),
      R('.u3-opt i', 'position:absolute;left:0;top:0;bottom:0;width:0;background:#48484a;transition:width .7s cubic-bezier(.2,.8,.2,1)'),
      R('.u3-m.me .u3-opt i', 'background:#c7c7cc'),
      R('.u3-opt span', 'position:relative;flex:1'),
      R('.u3-opt em', 'position:relative;font-style:normal;color:#aeaeb2;font-variant-numeric:tabular-nums;opacity:0;transition:opacity .3s .2s'),
      R('.u3-poll.v em', 'opacity:1'),
      R('.u3-opt.on i', 'background:#fff'),
      R('.u3-m.me .u3-opt.on i', 'background:#000'),
      R('.u3-opt.on span,.u3-opt.on em', 'mix-blend-mode:difference;color:#fff'),
      R('.u3-poll .pf', 'font-size:12px;color:#8e8e93;margin-top:8px;display:flex;justify-content:space-between'),
      R('.u3-scard', 'width:300px;max-width:100%;background:#1c1c1e;border-radius:18px;padding:12px 14px;display:flex;flex-direction:column;gap:6px;cursor:pointer'),
      R('.u3-scard b', 'font-size:15.5px'),
      R('.u3-scard small', 'color:#8e8e93;font-size:13px'),
      R('.u3-entry', 'align-self:stretch;margin:0 0 10px;border:0;font:inherit;color:#fff;background:#1c1c1e;border-radius:18px;min-height:50px;padding:0 16px;display:flex;align-items:center;gap:10px;font-size:16px;cursor:pointer'),
      R('.u3-entry .n', 'margin-left:auto;min-width:20px;height:20px;border-radius:10px;background:#fff;color:#000;font-size:12px;font-weight:600;display:inline-flex;align-items:center;justify-content:center;padding:0 6px'),
      R('.u3-more', 'align-self:center;border:0;background:none;color:#8e8e93;font:inherit;font-size:13px;padding:10px 14px;cursor:pointer'),
      R('.u3-more.busy', 'pointer-events:none'),
      R('.u3-more.err', 'color:#8e8e93'),
      R('.u3-more.err b', 'color:#fff;font-weight:600;margin-left:6px'),
      /* states */
      R('.u3-state', 'position:absolute;left:24px;right:24px;top:50%;transform:translateY(-50%);display:flex;flex-direction:column;align-items:center;text-align:center;gap:6px'),
      R('.u3-state b', 'font-size:17px;font-weight:600'),
      R('.u3-state p', 'color:#8e8e93;font-size:15px;margin:0'),
      R('.u3-state .u3-act', 'margin-top:12px;height:44px;border-radius:22px;padding:0 22px;font-size:15px'),
      R('.u3-skel', 'padding:120px 12px 100px;display:flex;flex-direction:column;gap:8px'),
      R('.u3-skel i', 'display:block;height:38px;border-radius:18px'),
      /* composer */
      R('.u3-fade', 'position:absolute;left:0;right:0;bottom:0;height:120px;background:linear-gradient(180deg,rgba(0,0,0,0),#000 78%);z-index:6;pointer-events:none;transition:bottom .35s cubic-bezier(.2,.8,.2,1)'),
      R('.u3-comp', 'position:absolute;left:12px;right:12px;bottom:28px;display:flex;gap:8px;z-index:8;align-items:flex-end;transition:bottom .35s cubic-bezier(.2,.8,.2,1)'),
      R('.u3-sf', 'flex:1;min-width:0;min-height:44px;border-radius:22px;background:rgba(44,44,46,.78);-webkit-backdrop-filter:blur(20px);backdrop-filter:blur(20px);display:flex;align-items:flex-end;gap:8px;padding:6px 6px 6px 16px;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14)'),
      R('.u3-sf textarea', 'flex:1;min-width:0;border:0;outline:0;background:none;color:#fff;font:inherit;font-size:16px;line-height:21px;resize:none;padding:5.5px 0;height:32px;max-height:110px;caret-color:#fff'),
      R('.u3-sf textarea::placeholder', 'color:#aeaeb2'),
      R('.u3-rb', 'position:absolute;left:12px;right:12px;z-index:8;display:flex;align-items:center;gap:10px;padding:8px 8px 8px 14px;border-radius:18px;background:rgba(44,44,46,.82);-webkit-backdrop-filter:blur(20px);backdrop-filter:blur(20px);font-size:13.5px;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14);transition:bottom .35s cubic-bezier(.2,.8,.2,1)'),
      R('.u3-rb .tx', 'flex:1;min-width:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;color:#aeaeb2'),
      R('.u3-rb .tx b', 'color:#fff;font-weight:600;margin-right:6px'),
      R('.u3-ro', 'position:absolute;left:12px;right:12px;bottom:28px;min-height:44px;z-index:8;display:flex;align-items:center;justify-content:center;gap:10px;color:#8e8e93;font-size:15px;text-align:center'),
      R('.u3-ro button', 'border:0;background:none;color:#fff;font:inherit;font-weight:600;cursor:pointer;padding:10px 4px'),
      R('.u3-kb', 'position:absolute;left:0;right:0;bottom:0;height:291px;background:rgba(30,30,32,.96);z-index:9;padding:8px 3px 40px;display:flex;flex-direction:column;gap:11px'),
      R('.u3-kb div', 'display:flex;gap:6px;justify-content:center'),
      R('.u3-kb button', 'border:0;font:inherit;height:42px;flex:0 0 33px;border-radius:8px;background:#5a5a5e;color:#fff;font-size:20px;cursor:pointer'),
      R('.u3-kb button.w', 'flex:0 0 44px;background:#3a3a3c;font-size:15px'),
      R('.u3-kb button.sp', 'flex:1 1 auto;font-size:15px'),
      R('.u3-kb button.go', 'flex:0 0 88px;background:#fff;color:#000;font-size:15px;font-weight:600'),
      /* long press */
      R('.u3-blur', 'position:absolute;inset:0;z-index:10;background:rgba(0,0,0,.45);-webkit-backdrop-filter:blur(16px);backdrop-filter:blur(16px);animation:u3ccFade .25s both'),
      R('.u3-pop', 'position:absolute;z-index:11;left:12px;right:12px;display:flex;flex-direction:column'),
      R('.u3-pop .u3-m', 'pointer-events:none'),
      R('.u3-pop.me', 'align-items:flex-end'),
      R('.u3-menu', 'width:220px;border-radius:26px;background:rgba(44,44,46,.92);padding:8px 0;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.16),0 20px 50px rgba(0,0,0,.5);animation:u3ccMenu .42s cubic-bezier(.2,.9,.25,1.12) both;transform-origin:0 0'),
      R('.u3-pop.me .u3-menu', 'transform-origin:100% 0'),
      R('.u3-pop.up .u3-menu', 'transform-origin:0 100%'),
      R('.u3-pop.me.up .u3-menu', 'transform-origin:100% 100%'),
      R('.u3-menu button', 'border:0;background:none;color:#fff;font:inherit;width:100%;display:flex;align-items:center;gap:14px;height:44px;padding:0 18px;font-size:16px;cursor:pointer;text-align:left'),
      R('.u3-menu button:active', 'background:rgba(255,255,255,.08)'),
      R('.u3-menu hr', 'border:0;height:.5px;background:#48484a;margin:6px 18px'),
      R('.u3-menu .r', 'color:#ff6961'),
      /* im-chat in the mini-program layout (handoff/u3b/im-list.html phone 3: b-chh, b-ms, b-m, b-w, b-bb, b-rc, b-inp) */
      R('.u3-bchh', 'position:absolute;left:0;right:0;top:0;padding:54px 12px 10px;background:#000;z-index:7;border-bottom:.5px solid #2c2c2e'),
      R('.u3-bchh .t', 'display:flex;justify-content:space-between;align-items:center'),
      R('.u3-bchh .p', 'border:0;font:inherit;color:#fff;cursor:pointer;height:28px;padding:0 12px;border-radius:14px;background:#2c2c2e;font-size:13px;font-weight:700;display:flex;align-items:center;position:relative'),
      R('.u3-bchh .p:before', 'content:"";position:absolute;inset:-8px -4px'),
      R('.u3-bchh h4', 'text-align:center;font-size:17px;font-weight:700;margin:2px 0 0;line-height:1.3'),
      R('.u3-bchh h4 button', 'border:0;background:none;color:#fff;font:inherit;padding:0 8px;cursor:pointer;max-width:80%;white-space:nowrap;overflow:hidden;text-overflow:ellipsis'),
      R('.u3-bchh h4 i', 'font-style:normal;font-size:11px;font-weight:600;color:#8e8e93;border:.5px solid #48484a;border-radius:5px;padding:0 4px;margin-left:6px;vertical-align:2px'),
      R('.u3-bchh .sub', 'display:block;text-align:center;color:#8e8e93;font-size:12px;margin-top:1px'),
      R('.u3-bms', 'padding:142px 16px 100px;display:flex;flex-direction:column;gap:12px;min-height:100%;justify-content:flex-end'),
      R('.u3-bm', 'display:flex;gap:8px;align-items:flex-start;position:relative'),
      R('.u3-bm.me', 'justify-content:flex-end'),
      R('.u3-bm .pf', 'border:0;padding:0;background:none;cursor:pointer;border-radius:50%;flex:0 0 auto'),
      R('.u3-bw', 'display:flex;flex-direction:column;align-items:flex-start;max-width:282px;min-width:0'),
      R('.u3-bm.me .u3-bw', 'align-items:flex-end'),
      R('.u3-bw>small', 'font-size:12px;color:#8e8e93;margin:0 4px 4px;display:inline-flex;align-items:center;gap:5px;font-variant-numeric:tabular-nums'),
      R('.u3-bbb', 'background:#1c1c1e;padding:10px 12px;border-radius:4px 14px 14px 14px;font-size:15px;line-height:1.5;overflow-wrap:anywhere;-webkit-user-select:none;user-select:none;cursor:default;transition:transform .2s'),
      R('.u3-bm.me .u3-bbb', 'background:#fff;color:#000;border-radius:14px 4px 14px 14px'),
      R('.u3-bbb .u3-ed', 'color:#8e8e93;font-size:12px;margin-left:6px'),
      R('.u3-bm .u3-fail', 'align-self:flex-end;margin-bottom:6px'),
      R('.u3-brc', 'width:260px;max-width:100%;border-radius:16px;overflow:hidden;background:#1c1c1e;cursor:pointer;-webkit-user-select:none;user-select:none;transition:transform .2s;text-align:left'),
      R('.u3-brc .im', 'aspect-ratio:16/9;background-size:cover;background-position:center;position:relative'),
      R('.u3-brc .bx', 'padding:10px 12px 12px'),
      R('.u3-brc .bx b', 'display:block;font-size:16px;font-weight:700;line-height:1.3'),
      R('.u3-brc small', 'display:block;color:#8e8e93;font-size:13px;margin:2px 0 0'),
      R('.u3-brc .ft', 'border-top:.5px solid #38383a;min-height:44px;display:flex;align-items:center;gap:6px;padding:0 12px;font-size:13.5px;font-weight:700;width:100%;background:none;border-left:0;border-right:0;border-bottom:0;color:#fff;font-family:inherit;cursor:pointer'),
      R('.u3-brc .lr', 'display:flex;gap:10px;align-items:center;padding:12px'),
      R('.u3-brc .lr b', 'font-size:16px;font-weight:700'),
      R('.u3-brc .ok', 'position:absolute;left:0;right:0;bottom:0;height:30px;background:rgba(0,0,0,.62);-webkit-backdrop-filter:blur(10px);backdrop-filter:blur(10px);display:flex;align-items:center;gap:6px;padding:0 12px;font-size:13px;font-weight:700'),
      R('.u3-bimg', 'display:block;max-width:220px;max-height:280px;border-radius:4px 14px 14px 14px;object-fit:cover;cursor:zoom-in;background:#1c1c1e;-webkit-user-select:none;user-select:none;-webkit-user-drag:none'),
      R('.u3-bm.me .u3-bimg', 'border-radius:14px 4px 14px 14px'),
      R('.u3-binp', 'position:absolute;left:0;right:0;bottom:0;background:#000;border-top:.5px solid #2c2c2e;padding:8px 16px 30px;display:flex;gap:8px;align-items:flex-end;z-index:8'),
      R('.u3-binp .pl', 'border:0;color:#fff;cursor:pointer;width:44px;height:44px;border-radius:50%;background:#1c1c1e;display:flex;align-items:center;justify-content:center;flex:0 0 auto'),
      R('.u3-binp .fi', 'flex:1;min-width:0;min-height:44px;border-radius:14px;background:#1c1c1e;display:flex;align-items:flex-end;justify-content:space-between;gap:6px;padding:4px 4px 4px 14px'),
      R('.u3-binp textarea', 'flex:1;min-width:0;border:0;outline:0;background:none;color:#fff;font:inherit;font-size:15px;line-height:21px;resize:none;padding:7.5px 0;height:36px;max-height:110px;caret-color:#fff'),
      R('.u3-binp textarea::placeholder', 'color:#8e8e93'),
      R('.u3-binp .sd', 'border:0;cursor:pointer;width:36px;height:36px;border-radius:50%;background:#2c2c2e;color:#8e8e93;display:flex;align-items:center;justify-content:center;flex:0 0 auto;transition:background .2s,color .2s'),
      R('.u3-binp .sd.on', 'background:#fff;color:#000'),
      R('.u3-bro', 'position:absolute;left:0;right:0;bottom:0;background:#000;border-top:.5px solid #2c2c2e;min-height:52px;padding:8px 16px 30px;display:flex;align-items:center;justify-content:center;gap:10px;color:#8e8e93;font-size:15px;text-align:center;z-index:8'),
      R('.u3-bro button', 'border:0;background:none;color:#fff;font:inherit;font-weight:600;cursor:pointer;padding:10px 4px'),
      R('.u3-cc.im .u3-kb', 'z-index:9'),
      R('.u3-cc.im .u3-rb', 'left:16px;right:16px'),
      R('.u3-cc.im .u3-skel', 'padding:150px 16px 100px;gap:14px'),
      R('.u3-skrow', 'display:flex;gap:8px;align-items:flex-start'),
      R('.u3-skrow.me', 'justify-content:flex-end'),
      R('.u3-skrow .a', 'width:32px;height:32px;border-radius:50%;flex:0 0 auto'),
      /* picture states (handoff/u3b/chat-photos.html phone 3: b-ph, b-gone) */
      R('.u3-bph', 'width:230px;height:164px;max-width:100%;border-radius:18px;overflow:hidden;position:relative;background:#1c1c1e center/cover;-webkit-user-select:none;user-select:none'),
      R('.u3-bph:after', 'content:"";position:absolute;inset:0;background:rgba(0,0,0,.35)'),
      R('.u3-bph .fz', 'position:absolute;inset:-12px;background-size:cover;background-position:center;filter:blur(12px) grayscale(.5)'),
      R('.u3-bph>span', 'position:absolute;inset:0;z-index:2;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:7px;font-size:13px;font-weight:600;color:#fff;text-align:center;padding:0 10px'),
      R('.u3-bph .rg', 'width:38px;height:38px;border-radius:50%;border:3px solid rgba(255,255,255,.3);border-top-color:#fff;animation:u3ccSpin .9s linear infinite'),
      R('.u3-bgone', 'min-height:40px;border-radius:14px;box-shadow:inset 0 0 0 1px #38383a;color:#8e8e93;font-size:14px;display:flex;align-items:center;gap:7px;padding:8px 13px;-webkit-user-select:none;user-select:none'),
      /* poll: closed look (handoff/u3b/poll.html phone 2) */
      R('.u3-poll.end .u3-opt', 'cursor:default'),
      R('.u3-poll.end .u3-opt i', 'background:#3a3a3c'),
      R('.u3-poll.end .u3-opt.on i', 'background:#fff'),
      R('.u3-m.me .u3-poll.end .u3-opt i', 'background:#d1d1d6'),
      R('.u3-m.me .u3-poll.end .u3-opt.on i', 'background:#000'),
      /* flash after a jump: 0.6 s; with Reduce Motion a 1 s outline */
      R('.u3-flash .u3-bbb,.u3-flash .u3-brc,.u3-flash .u3-bimg,.u3-flash .u3-bph,.u3-flash .u3-bgone,.u3-flash .u3-poll,.u3-flash .u3-scard', 'animation:u3ccFlash .6s ease both'),
      R('.u3-flash-o .u3-b,.u3-flash-o .u3-mapc,.u3-flash-o .u3-ph,.u3-flash-o .u3-bbb,.u3-flash-o .u3-brc,.u3-flash-o .u3-bimg,.u3-flash-o .u3-bph,.u3-flash-o .u3-bgone,.u3-flash-o .u3-scard', 'outline:2px solid #fff;outline-offset:2px'),
      /* motion */
      R('.u3-in','animation:u3ccRise .5s cubic-bezier(.3,1.3,.5,1) both'),
      R('.u3-flash .u3-b,.u3-flash .u3-mapc,.u3-flash .u3-ph', 'animation:u3ccFlash .6s ease both'),
      `@keyframes u3ccRise{0%{transform:translateY(12px);opacity:0}40%{opacity:1}100%{transform:none;opacity:1}}`,
      `@keyframes u3ccFade{from{opacity:0}to{opacity:1}}`,
      `@keyframes u3ccMenu{0%{transform:scale(.4);opacity:0}100%{transform:none;opacity:1}}`,
      `@keyframes u3ccSpin{to{transform:rotate(360deg)}}`,
      `@keyframes u3ccFlash{0%,100%{filter:none}30%{filter:brightness(1.9)}}`,
      `.reduce-motion ${SC} .u3-in,.reduce-motion ${SC} .u3-menu{animation:u3ccFade .2s both}`,
      `.reduce-motion ${SC} .u3-opt i,.reduce-motion ${SC} .u3-comp,.reduce-motion ${SC} .u3-fade,.reduce-motion ${SC} .u3-rb,.reduce-motion ${SC} .u3-scroll{transition:none}`,
      `.reduce-motion ${SC} .u3-ring{animation:none;border-top-color:currentColor}`,
      `.reduce-motion ${SC} .u3-bph .rg{animation:none;border-top-color:#fff}`,
      `.reduce-motion ${SC} [class*="u3-flash"] *{animation:none!important}`,
      `@media (prefers-reduced-motion:reduce){${SC} .u3-in,${SC} .u3-menu{animation:u3ccFade .2s both}${SC} .u3-opt i{transition:none}}`,
    ].join('\n');
    document.head.appendChild(st);
  }

  /* ---------------- sample people (prototype only) ---------------- */
  const PEOPLE = {
    zhou: { name: '老周', av: A('member/memoji-3.webp') },
    lin: { name: '林野', av: A('member/memoji-1.webp') },
    you: { name: '阿柚', av: A('member/memoji-2.webp') },
    bei: { name: '小北' }, mo: { name: '墨墨' }, host: { name: '老陈' }, xu: { name: '许言' }, sys: { name: '城瘾小助手' },
  };
  const who = (k) => {
    if (k === ME) return { name: '我', av: P.data.me.avatar };
    const p = PEOPLE[k] || {}; const o = CH.people[k] || {};
    return { name: p.name || o.name || String(k), av: p.av || o.avatar || '' };
  };
  const avatar = (k, z, extra) => {
    const p = who(k);
    return p.av ? `<img class="u3-av" src="${p.av}" alt="" style="width:${z}px;height:${z}px"${extra || ''}>`
      : `<span class="u3-ini" style="width:${z}px;height:${z}px;font-size:${Math.round(z * 0.42)}px"${extra || ''} aria-hidden="true">${esc(p.name.slice(0, 1))}</span>`;
  };

  /* ---------------- view model ---------------- */
  let seq = 1;
  const nid = () => 'u3m' + seq++;
  const clock = () => { const d = new Date(); return d.getHours() + ':' + String(d.getMinutes()).padStart(2, '0'); };
  /* prototype: every v1 switch on (native keeps them off outside DEBUG). search = 查找聊天记录, requests = waiting for a 私信请求 */
  const CAP = { edit: true, recall: true, pin: true, slow: true, search: true, requests: true };
  const ROUTE_BUND = { title: '外滩夜行', sub: '2.1 km · 5 个点', img: A('fe-night.jpg'), go: { push: 'activity-detail', params: { id: 'a1' } } };

  function drawingChat() {
    const ms = [
      { id: nid(), day: '今天 17:40', from: 'zhou', kind: 'text', text: '19:30 老码头集合', time: '17:40' },
      { id: nid(), from: 'zhou', kind: 'route', route: ROUTE_BUND, time: '17:40' },
      { id: nid(), from: 'you', kind: 'photo', src: A('fe-night.jpg'), time: '17:52' },
      { id: nid(), day: '今天 18:02', from: 'zhou', kind: 'text', text: '各位今晚照常，天气不错', time: '18:02' },
      { id: nid(), from: 'zhou', kind: 'place', name: '老码头', addr: '中山南路 505 号', time: '18:02' },
      { id: nid(), from: 'lin', kind: 'text', text: '收到，我带两位朋友', time: '18:05' },
      { id: nid(), from: ME, kind: 'text', text: '手电筒我多带了一个', time: '18:06', st: 'sent' },
      { id: nid(), from: ME, kind: 'text', text: '谁没有可以找我', time: '18:06', st: 'sent' },
      { id: nid(), from: 'lin', kind: 'poll', time: '18:08', poll: { q: '结束以后去哪？', opts: [{ t: '生煎', n: 7 }, { t: '便利店坐着', n: 3 }, { t: '直接回家', n: 2 }], mine: null } },
    ];
    return { name: '外滩夜行', msgs: ms, pinned: { id: ms[0].id, title: '19:30 老码头集合', by: '老周', act: '路线', go: ROUTE_BUND.go }, members: 23, admin: true, slow: 30,
      roster: ['zhou', 'lin', 'you', 'bei', 'mo'], replies: [['zhou', '好的，到了在群里报个到'], ['lin', '+1'], ['you', '我已经在路上了']], older: [
        { day: '昨天 21:30', from: 'zhou', kind: 'text', text: '明晚外滩夜行，名额还剩 6 个', time: '21:30' },
        { from: 'you', kind: 'text', text: '我报了！', time: '21:32' },
      ] };
  }
  /* other conversations come from the shared store (proto/pages/channel/_shared.js) and keep their own data */
  function fromStore(c) {
    let last = '';
    const out = [];
    (c.msgs || []).forEach((m) => {
      const hm = m.time && /(\d{1,2}:\d{2})$/.exec(m.time); if (hm) last = hm[1];
      const base = { id: m.id, from: m.from, time: last, day: m.time && m.time !== last ? m.time : (m.time || undefined), st: m.from === ME ? 'sent' : undefined, src: m };
      if (m.type === 'text') out.push(Object.assign(base, { kind: 'text', text: m.text }));
      else if (m.type === 'image') out.push(Object.assign(base, { kind: 'photo', src: m.src }));
      else if (m.type === 'location') out.push(Object.assign(base, { kind: 'place', name: m.name, addr: m.addr }));
      else if (m.type === 'route' || m.type === 'signup') { const tp = CH.topic(m.topic); out.push(Object.assign(base, { kind: 'route', route: { title: tp.title, sub: `${(3 + tp.price / 20).toFixed(1)} km · ${4 + (tp.price % 4)} 个点`, img: tp.img, signup: m.type === 'signup', go: m.type === 'signup' ? { push: 'ticket-wallet' } : { push: 'topic-detail', params: { id: tp.id } } } })); }
      else if (m.type === 'notice') out.push(Object.assign(base, { kind: 'text', from: 'sys', text: m.text, time: last }));
      else if (m.type === 'card') out.push(Object.assign(base, { kind: 'scard', from: 'sys', card: m.card }));
      else if (m.type === 'voice') out.push(Object.assign(base, { kind: 'text', text: '[语音] ' + m.dur + '″' }));
      else if (m.type === 'recalled') out.push(Object.assign(base, { kind: 'recalled' }));
      else if (m.type === 'sysline') out.push(Object.assign(base, { kind: 'sys', text: m.text }));
      else if (m.type === 'invite') out.push(Object.assign(base, { kind: 'invite' }));
    });
    return out;
  }
  /* the one-to-one drawing (handoff/u3b/im-list.html phone 3) */
  function drawingIm(c) {
    return { name: '阿柚', msgs: [
      { id: 'u3you1', from: 'you', kind: 'text', text: '周六的苏州河胶片计划你去吗？', time: '20:11' },
      { id: 'u3you2', from: ME, kind: 'text', text: '去！第二站我想换个机位。', time: '20:12', st: 'sent' },
      { id: 'u3you3', from: 'you', kind: 'route', route: { title: '苏州河胶片计划', sub: '5.5 km · 5 个点', img: A('shanghai-slice.jpg'), go: { push: 'topic-detail', params: { id: 't2' } } }, time: '20:15' },
      { id: 'u3you4', from: 'you', kind: 'place', name: '四行仓库', addr: '光复路 1 号', time: '21:04' },
    ], members: 0, roster: [], replies: c.replies || [], older: CH.olderMsgs(c).map((m) => ({ kind: 'text', from: m.from, text: m.text, time: '10:20', day: m.time, st: m.from === ME ? 'sent' : undefined })) };
  }
  /* sample rows for the new states (handoff/u3b/chat-photos.html phone 3, send-to-chat.html phone 2, poll.html phone 2) */
  const EVENT = { title: '外滩夜行', line: '12月26日 周六 19:30 · 老码头', img: A('club_apply_hero.jpg'), go: { push: 'activity-detail', params: { id: 'a1' } } };
  const CLUB = { title: '外滩夜行俱乐部', line: '上海 · 86 人', img: A('fe-night.jpg'), go: { push: 'club-detail', params: { id: 'c1' } } };
  const photoRows = (other) => [
    { id: nid(), day: '今天 20:14', from: ME, kind: 'photo', src: A('gameplay/cover-9914401.jpg'), time: '20:14', st: 'sending', hold: true },
    { id: nid(), from: ME, kind: 'photo', src: A('gameplay/xm-sh.jpg'), time: '20:14', st: 'sent', ph: 'review' },
    { id: nid(), from: ME, kind: 'photo', src: A('midlife-day.jpg'), time: '20:15', st: 'sent', ph: 'rejected' },
    { id: nid(), from: other, kind: 'photo', src: A('fe-night.jpg'), time: '20:16', ph: 'review' }, // under review: the others see nothing yet
    { id: nid(), from: other, kind: 'photo', time: '20:18', ph: 'removed' },
    { id: nid(), from: other, kind: 'text', text: '这张光真好', time: '20:20' },
  ];
  const cardRows = (other) => [
    { id: nid(), day: '今天 19:02', from: ME, kind: 'route', route: { title: '老建筑年份线索', sub: '3.2 km · 6 个点', img: A('midlife-day.jpg'), go: { push: 'topic-detail', params: { id: 't1' } } }, time: '19:02', st: 'sent' },
    { id: nid(), from: ME, kind: 'text', text: '周六走这条？', time: '19:02', st: 'sent' },
    { id: nid(), from: other, kind: 'event', card: EVENT, time: '19:04' },
    { id: nid(), from: other, kind: 'club', card: CLUB, time: '19:04' },
    { id: nid(), from: other, kind: 'unknown', time: '19:05' },
  ];
  const VIEWS = {};
  const OWN_VIEW = ['empty', 'team', 'photo-states', 'cards', 'pending', 'poll-closed'];
  function baseView(c, isGroup, state) {
    if (state === 'empty') return { msgs: [], members: isGroup ? (c.id === 'c1' ? 23 : (c.members || []).length) : 0, admin: c.role === 'owner' || c.role === 'admin' || c.id === 'c1', roster: (c.members || []).filter((k) => k !== ME), replies: c.replies || [] };
    if (isGroup && c.id === 'c1') return drawingChat();
    if (!isGroup && c.id === 'you') return drawingIm(c);
    return { msgs: fromStore(c), members: isGroup ? (c.members || []).length : 0, admin: c.role === 'owner' || c.role === 'admin', roster: (c.members || []).filter((k) => k !== ME), replies: c.replies || [], slow: 30,
      pinned: isGroup && c.notice ? { id: null, title: c.notice, by: who((c.members || [])[0]).name, act: '', go: null } : null, older: CH.olderMsgs(c).map((m) => ({ kind: 'text', from: m.from, text: m.text, time: '10:20', day: m.time, st: m.from === ME ? 'sent' : undefined })) };
  }
  function viewFor(c, isGroup, state) {
    const key = c.id + (OWN_VIEW.includes(state) ? ':' + state : '');
    if (VIEWS[key]) return VIEWS[key];
    const v = baseView(c, isGroup, state);
    const other = isGroup ? (c.id === 'c1' ? 'zhou' : (c.members || []).find((k) => k !== ME) || 'host') : c.peer;
    if (state === 'team') { // a team's own chat: three people, no admin tools, nothing about the game's clues
      Object.assign(v, { name: '外滩夜行 2 队', members: 3, admin: false, pinned: null, older: [], slow: 0, roster: ['zhou', 'lin'], replies: [['zhou', '好，马上到']] });
      v.msgs = [
        { id: nid(), day: '今天 19:24', from: 'zhou', kind: 'text', text: '我们三个都到了，可以开始', time: '19:24' },
        { id: nid(), from: ME, kind: 'text', text: '好，我来看路', time: '19:25', st: 'sent' },
        { id: nid(), from: 'lin', kind: 'text', text: '走慢一点，我想多拍几张', time: '19:31' },
      ];
    }
    if (state === 'photo-states') { v.msgs = photoRows(other); v.older = []; v.pinned = null; }
    if (state === 'cards') { v.msgs = cardRows(other); v.older = []; v.pinned = null; }
    if (state === 'pending') { v.msgs = [{ id: nid(), from: ME, kind: 'text', text: '你好，我也常去苏州河拍照，周六一起走吗？', time: '15:20', st: 'sent' }]; v.older = []; v.replies = []; }
    if (state === 'poll-closed') {
      const pm = v.msgs.find((m) => m.kind === 'poll');
      if (pm) {
        pm.poll.opts.forEach((o, i) => { o.n = [8, 3, 2][i] || 0; }); pm.poll.closed = true;
        v.msgs = v.msgs.filter((m) => m.from === ME || m === pm).filter((m, i, a) => !(m.from === ME && a[i - 1] && a[i - 1].from === ME)); // the drawing keeps my first line
        v.msgs = v.msgs.map((m, i) => Object.assign({}, m, { day: i ? undefined : '今天 18:02' }));
        v.msgs.push({ id: nid(), kind: 'sys', text: '林野结束了投票' }, { id: nid(), from: 'zhou', kind: 'text', text: '那就生煎，走完直接去', time: '20:52' });
      }
      v.pinned = null; v.older = [];
    }
    VIEWS[key] = v;
    return v;
  }
  /* a person who has not accepted my 私信请求 yet */
  function convFor(ctx, group) {
    const c0 = group ? CH.conv(ctx.params, 'channel') : CH.conv(ctx.params);
    if (group) return c0;
    if (ctx.state === 'system' || c0.sys) return CH.convs.sys;
    if (ctx.state === 'pending') return CH.convs['dm-xu'] || (CH.convs['dm-xu'] = { id: 'dm-xu', kind: 'im', peer: 'xu', name: '许言', unread: 0, time: '15:20', msgs: [], replies: [], hidden: true });
    return c0;
  }

  /* ---------------- rendering ---------------- */
  const GROUP_STATES_HIDE_PIN = ['loading', 'error', 'not-member', 'empty', 'signed-out'];
  function timeHtml(S, m) {
    const ed = m.edited ? '<em class="u3-ed">已编辑</em>' : '';
    let mark = '';
    if (m.from === ME) {
      if (m.st === 'sending' || m.st === 'queued') mark = '<i class="u3-ring" role="img" aria-label="发送中"></i>';
      else if (m.st === 'sent') mark = `<span role="img" aria-label="已发送" style="display:inline-flex">${ic('check', 11)}</span>`; // no 已读: the server does not say who has read a message
    }
    return m.time || mark ? `<time>${ed}${esc(m.time || '')}${mark}</time>` : '';
  }
  function quoteHtml(S, m) {
    if (!m.replyTo) return '';
    const q = S.v.msgs.find((x) => x.id === m.replyTo);
    if (!q) return '';
    return `<span class="u3-q" data-u3cc="jump" data-u3ca="${q.id}" role="button"><b>${esc(who(q.from).name)}</b>${esc(previewOf(q))}</span>`;
  }
  const previewOf = (m) => ({ text: m.text, photo: '[图片]', place: '[位置] ' + (m.name || ''), route: '[路线] ' + (m.route ? m.route.title : ''), poll: '[投票] ' + (m.poll ? m.poll.q : ''), scard: m.card ? m.card.title : '', event: '[活动] ' + (m.card ? m.card.title : ''), club: '[俱乐部] ' + (m.card ? m.card.title : ''), unknown: '[消息]' }[m.kind] || '');
  function pollHtml(S, m, nm) {
    const p = m.poll;
    if (!p.closed && p.deadlineAt && Date.now() > p.deadlineAt) p.closed = true;
    const total = p.opts.reduce((n, o) => n + o.n, 0); const share = total || 1;
    const closed = !!p.closed; const voted = p.mine != null || closed;
    const max = Math.max(0, ...p.opts.map((o) => o.n));
    const on = (i) => (closed ? max > 0 && p.opts[i].n === max : p.mine === i);
    const tm = m.time ? `<span>${esc(m.time)}</span>` : '';
    const foot = closed ? `<div class="pf"><span>已截止 · ${total} 人投票</span>${tm}</div>`
      : voted || p.dl ? `<div class="pf"><span>${voted ? total + ' 人投票' : ''}${voted && p.dl ? ' · ' : ''}${p.dl ? esc(p.dl) + ' 截止' : ''}</span>${tm}</div>` : '';
    return `<div class="u3-b u3-poll${voted ? ' v' : ''}${closed ? ' end' : ''}" data-mid="${m.id}" data-u3-poll>${nm ? `<span class="nm">${esc(nm)} · 投票</span>` : ''}${quoteHtml(S, m)}<h5>${esc(p.q)}</h5>${p.opts.map((o, i) => `<button class="u3-opt${on(i) ? ' on' : ''}" data-u3cc="vote" data-u3ca="${m.id}:${i}" aria-label="${esc(o.t)}${voted ? '，' + o.n + ' 票' : ''}" aria-pressed="${p.mine === i}"${closed ? ' aria-disabled="true"' : ''}><i style="width:${voted ? Math.round(o.n / share * 100) : 0}%"></i><span>${esc(o.t)}</span><em>${o.n}</em></button>`).join('')}${foot}</div>`;
  }
  /* picture states: sending (ring), under review (sender only, blurred), not approved (sender), removed (others) */
  const hiddenForMe = (m) => m.kind === 'photo' && m.from !== ME && (m.ph === 'review' || m.ph === 'rejected');
  function photoStateHtml(m) {
    const mine = m.from === ME;
    if (m.ph === 'removed') return `<div class="u3-bgone" data-mid="${m.id}" tabindex="0">${ic('photo', 17)}图片已移除</div>`;
    if (m.ph === 'rejected' && mine) return `<div class="u3-bgone" data-mid="${m.id}" tabindex="0">${ic('warn', 17)}这张没有通过审核</div>`;
    if (m.ph === 'review' && mine) return `<div class="u3-bph" data-mid="${m.id}" tabindex="0"><div class="fz" style="background-image:url(${m.src})"></div><span>${ic('clock', 24)}审核中，只有你能看到</span></div>`;
    if (mine && (m.st === 'sending' || m.st === 'queued')) return `<div class="u3-bph" data-mid="${m.id}" style="background-image:url(${m.src})"><span><i class="rg" role="img" aria-label="发送中"></i></span></div>`;
    return null;
  }
  /* event and club cards (send-to-chat phone 2); price and places left are loaded on the page, never printed here */
  const goAttr = (g) => `data-u3cc="go" data-u3ca='${esc(JSON.stringify(g || {}))}'`;
  function cardHtml(m) {
    const k = m.card || {};
    if (m.kind === 'event') return `<div class="u3-brc" data-mid="${m.id}" ${goAttr(k.go)} role="button" tabindex="0" aria-label="活动：${esc(k.title)}，${esc(k.line)}"><div class="im" style="background-image:url(${k.img})"></div><div class="bx"><b>${esc(k.title)}</b><small>${esc(k.line)}</small></div></div>`;
    if (m.kind === 'club') return `<div class="u3-brc" data-mid="${m.id}" ${goAttr(k.go)} role="button" tabindex="0" aria-label="俱乐部：${esc(k.title)}，${esc(k.line)}"><div class="lr"><img class="u3-av" src="${k.img}" alt="" style="width:48px;height:48px"><div><b>${esc(k.title)}</b><small>${esc(k.line)}</small></div></div></div>`;
    return `<div class="u3-bgone" data-mid="${m.id}" tabindex="0">请更新后查看</div>`;
  }
  function bodyHtml(S, m, nm) {
    const nmTag = nm ? `<span class="nm">${esc(nm)}</span>` : '';
    const nm2 = nm ? `<span class="u3-nm2">${esc(nm)}</span>` : '';
    if (m.kind === 'photo') { const st = photoStateHtml(m); if (st != null) return nm2 + st; }
    if (['event', 'club', 'unknown'].includes(m.kind)) return nm2 + cardHtml(m);
    if (m.kind === 'text') return `<div class="u3-b" data-mid="${m.id}" tabindex="0">${nmTag}${quoteHtml(S, m)}${esc(m.text).replace(/@([^\s@]+)/g, '<b>@$1</b>')}${timeHtml(S, m)}</div>`;
    if (m.kind === 'place') return `${nm2}<div class="u3-mapc" data-mid="${m.id}" data-u3cc="place" data-u3ca="${m.id}" role="button" tabindex="0" aria-label="位置：${esc(m.name)}，${esc(m.addr || '')}"><div class="wrapm"><div class="mp"></div><span class="dot"></span></div><div class="ft"><div>${esc(m.name)}<small>${esc(m.addr || '')}</small></div><span class="go">${ic('chev', 16)}</span></div></div>`;
    if (m.kind === 'route') return `${nm2}<div class="u3-mapc" data-mid="${m.id}" data-u3cc="route" data-u3ca="${m.id}" role="button" tabindex="0" aria-label="路线：${esc(m.route.title)}"><div class="cv" style="background-image:url(${m.route.img})"></div><div class="ft">${ic('route', 18)}<div>${esc(m.route.title)}<small>${esc(m.route.sub)}</small></div><span class="go">${ic('chev', 16)}</span></div></div>`;
    if (m.kind === 'photo') return `${nm2}<div class="u3-phw"><img class="u3-ph" data-mid="${m.id}" src="${m.src}" alt="图片" data-u3cc="photo" data-u3ca="${m.id}" role="button" tabindex="0">${timeHtml(S, m)}</div>`;
    if (m.kind === 'poll') return pollHtml(S, m, nm);
    if (m.kind === 'scard') { const k = m.card; return `<div class="u3-scard" data-mid="${m.id}" data-u3cc="go" data-u3ca='${esc(JSON.stringify({ push: k.push || 'notifications' }))}' role="button"><b>${esc(k.title)}</b><small>${esc(k.sub || '')}${k.meta ? ' · ' + esc(k.meta) : ''}</small><span class="u3-act g" style="align-self:flex-start;margin-top:4px">${esc(k.btn || '查看详情')}</span></div>`; }
    if (m.kind === 'invite') { const tmp = document.createElement('div'); tmp.innerHTML = CH.msgHtml(S.c, m.src, { noTime: true }); const card = tmp.querySelector('.ivA-chat'); return card ? card.outerHTML : ''; }
    return '';
  }
  function rowsHtml(S, list, animId) {
    if (!S.group) return imRowsHtml(S, list, animId);
    const ms = (list || S.v.msgs).filter((m) => !hiddenForMe(m));
    let html = '';
    ms.forEach((m, i) => {
      if (m.day) html += `<div class="u3-tm">${esc(m.day)}</div>`;
      if (m.kind === 'sys') { html += `<div class="u3-sys" data-row="${m.id}">${esc(m.text)}</div>`; return; }
      if (m.kind === 'recalled') { html += `<div class="u3-sys" data-row="${m.id}">${m.from === ME ? '你' : esc(who(m.from).name)}撤回了一条消息${m.from === ME && m.text ? `<button data-u3cc="reedit" data-u3ca="${m.id}">重新编辑</button>` : ''}</div>`; return; }
      const prev = ms[i - 1]; const next = ms[i + 1];
      const runBreak = (a, b) => !a || !b || a.from !== b.from || !!b.day || ['sys', 'recalled'].includes(a.kind) || ['sys', 'recalled'].includes(b.kind);
      const first = runBreak(prev, m); const last = runBreak(m, next);
      const mine = m.from === ME;
      const showSide = S.group && !mine;
      const nm = showSide && first && m.from !== 'sys' ? who(m.from).name : '';
      const side = showSide ? (last ? `<button class="u3-pf" style="border:0;padding:0;background:none;cursor:pointer;border-radius:50%" data-u3cc="profile" data-u3ca="${esc(m.from)}" aria-label="${esc(who(m.from).name)}">${avatar(m.from, 30)}</button>` : '<span class="sp"></span>') : '';
      const fail = mine && m.st === 'failed' ? `<button class="u3-fail" data-u3cc="failed" data-u3ca="${m.id}" aria-label="没有发出，点按重新发送">${ic('bang', 20)}</button>` : '';
      const cls = `u3-m${mine ? ' me' : ''}${last ? ' t' : ''}${m.st === 'queued' ? ' queued' : ''}${m.id === animId ? ' u3-in' : ''}`;
      html += `<div class="${cls}" data-row="${m.id}">${side}<div class="col">${bodyHtml(S, m, nm)}</div>${fail}</div>`;
    });
    return html;
  }
  /* ---- im-chat: the mini-program layout (picture + name · time above every message of theirs, time above mine) ---- */
  function imBodyHtml(S, m) {
    const mine = m.from === ME;
    if (m.kind === 'photo') { const st = photoStateHtml(m); if (st != null) return st; return `<img class="u3-bimg" data-mid="${m.id}" src="${m.src}" alt="图片" data-u3cc="photo" data-u3ca="${m.id}" role="button" tabindex="0">`; }
    if (['event', 'club', 'unknown'].includes(m.kind)) return cardHtml(m);
    if (m.kind === 'text') return `<div class="u3-bbb" data-mid="${m.id}" tabindex="0">${quoteHtml(S, m)}${esc(m.text)}${m.edited ? '<em class="u3-ed">已编辑</em>' : ''}</div>`;
    if (m.kind === 'route') { const r = m.route; return `<div class="u3-brc" data-mid="${m.id}" data-u3cc="route" data-u3ca="${m.id}" role="button" tabindex="0" aria-label="${r.signup ? '报名成功，' : '主题：'}${esc(r.title)}，${esc(r.sub)}"><div class="im" style="background-image:url(${r.img})">${r.signup ? `<div class="ok">${ic('check', 15)}报名成功</div>` : ''}</div><div class="bx"><b>${esc(r.title)}</b><small>${esc(r.sub)}</small></div></div>`; }
    if (m.kind === 'place') return `<div class="u3-brc" data-mid="${m.id}" role="group" aria-label="位置：${esc(m.name)}"><div class="lr" data-u3cc="place" data-u3ca="${m.id}" role="button" tabindex="0" aria-label="${esc(m.name)}，${esc(m.addr || '')}">${ic('pin', 26)}<div><b>${esc(m.name)}</b><small>${esc(m.addr || '')}</small></div></div><button class="ft" data-u3cc="nav" data-u3ca="${m.id}">导航过去</button></div>`;
    if (m.kind === 'scard') { const k = m.card; return `<div class="u3-brc" data-mid="${m.id}" ${goAttr({ push: k.push || 'notifications' })} role="button" tabindex="0"><div class="bx"><b>${esc(k.title)}</b><small>${esc(k.sub || '')}${k.meta ? ' · ' + esc(k.meta) : ''}</small></div><div class="ft">${esc(k.btn || '查看详情')}</div></div>`; }
    if (m.kind === 'poll') return pollHtml(S, m, '');
    if (m.kind === 'invite') return bodyHtml(S, m, '');
    return mine ? '' : cardHtml({ id: m.id, kind: 'unknown' });
  }
  function imRowsHtml(S, list, animId) {
    const ms = (list || S.v.msgs).filter((m) => !hiddenForMe(m));
    let html = '';
    ms.forEach((m) => {
      const dayOnly = m.day ? String(m.day).replace(/\s*\d{1,2}:\d{2}$/, '') : '';
      if (dayOnly && dayOnly !== '今天') html += `<div class="u3-tm" style="align-self:center">${esc(dayOnly)}</div>`;
      if (m.kind === 'sys') { html += `<div class="u3-sys" data-row="${m.id}">${esc(m.text)}</div>`; return; }
      if (m.kind === 'recalled') { html += `<div class="u3-sys" data-row="${m.id}">${m.from === ME ? '你' : esc(who(m.from).name)}撤回了一条消息${m.from === ME && m.text ? `<button data-u3cc="reedit" data-u3ca="${m.id}">重新编辑</button>` : ''}</div>`; return; }
      const mine = m.from === ME;
      const ring = mine && m.kind !== 'photo' && (m.st === 'sending' || m.st === 'queued') ? '<i class="u3-ring" role="img" aria-label="发送中"></i>' : '';
      const meta = mine ? `${ring}${esc(m.time || '')}` : `${esc(who(m.from).name)}${m.time ? ' · ' + esc(m.time) : ''}`;
      const pic = mine ? '' : m.from === 'sys' ? avatar('sys', 32) : `<button class="pf" data-u3cc="profile" data-u3ca="${esc(m.from)}" aria-label="${esc(who(m.from).name)}的主页">${avatar(m.from, 32)}</button>`;
      const fail = mine && m.st === 'failed' ? `<button class="u3-fail" data-u3cc="failed" data-u3ca="${m.id}" aria-label="没有发出，点按重新发送">${ic('bang', 20)}</button>` : '';
      html += `<div class="u3-bm${mine ? ' me' : ''}${m.st === 'queued' ? ' queued' : ''}${m.id === animId ? ' u3-in' : ''}" data-row="${m.id}">${pic}${fail}<div class="u3-bw"><small>${meta}</small>${imBodyHtml(S, m)}</div></div>`;
    });
    return html;
  }
  function imHeadHtml(S) {
    const { c, state } = S;
    const name = c.sys ? '城瘾小助手' : (S.v.name || c.name);
    const sub = state === 'offline' ? '等待网络…' : '';
    const noConv = ['missing', 'no-permission'].includes(state);
    const nameEl = c.sys || noConv ? `<span>${esc(noConv ? '' : name)}</span>` : `<button data-u3cc="profile" data-u3ca="${esc(c.peer)}" aria-label="${esc(name)}，查看主页">${esc(name)}</button>`;
    return `<div class="u3-bchh"><div class="t"><button class="u3-c" style="width:40px;height:40px" data-back aria-label="返回">${ic('back', 20)}</button>${noConv ? '' : '<button class="p" data-u3cc="more" aria-haspopup="menu">更多</button>'}</div><h4 role="heading" aria-level="1">${nameEl}${c.official ? '<i>官方</i>' : ''}</h4><span class="sub" data-u3-sub${sub ? '' : ' hidden'}>${sub}</span></div>`;
  }
  function imComposerHtml(S) {
    const { c, state } = S;
    const ro = c.sys ? '城瘾小助手不接收回复' : state === 'ended' ? '这个组局已结束' : state === 'pending' && CAP.requests ? '对方接受后才能继续聊' : '';
    if (ro) return `<div class="u3-bro" role="note">${esc(ro)}</div>`;
    if (state === 'blocked') return `<div class="u3-bro" role="note">不可回复<button data-u3cc="unblock">解除拉黑</button></div>`;
    if (['loading', 'error', 'missing', 'no-permission'].includes(state)) return '';
    return `<div class="u3-binp"><button class="pl" data-u3cc="plus" aria-label="发送图片、位置或路线">${ic('plus', 22)}</button><div class="fi"><textarea data-u3-ta rows="1" placeholder="发消息…" aria-label="消息"></textarea><button class="sd" data-u3-send aria-label="发送">${ic('up', 18)}</button></div></div>${kbHtml(state)}`;
  }
  const kbHtml = (state) => (state === 'keyboard' ? `<div class="u3-kb" aria-hidden="true">${['qwertyuiop', 'asdfghjkl', 'zxcvbnm'].map((r, i) => `<div>${i === 2 ? '<button class="w" data-k="">⇧</button>' : ''}${[...r].map((k) => `<button data-k="${k}">${k}</button>`).join('')}${i === 2 ? '<button class="w" data-k="del">⌫</button>' : ''}</div>`).join('')}<div><button class="w" data-k="">123</button><button class="sp" data-k=" ">空格</button><button class="go" data-k="send">发送</button></div></div>` : '');
  function headHtml(S) {
    const { c, group, state } = S;
    const back = `<button class="u3-c" style="width:44px;height:44px" data-back aria-label="返回">${ic('back', 22)}</button>`;
    if (c.sys) return `<div class="u3-ch">${back}<div class="u3-pill" role="heading" aria-level="1"><b>城瘾小助手</b></div><span class="u3-ini" style="width:44px;height:44px;font-size:18px" aria-hidden="true">城</span></div>`;
    const sub = state === 'offline' ? '等待网络…' : group ? `${(c.muted || state === 'muted') ? ic('belloff', 11) : ''}${S.v.members} 人` : state === 'blocked' ? '已拉黑' : '';
    const go = group ? `data-push="channel-info"${state === 'team' ? ' data-pstate="team"' : ''} data-params='${esc(JSON.stringify({ id: c.id }))}'` : `data-u3cc="profile" data-u3ca="${esc(c.peer)}"`;
    const pic = group ? (c.id === 'c1' ? `<img class="u3-av" src="${A('club_apply_hero.jpg')}" alt="" style="width:44px;height:44px">` : `<span class="u3-ini" style="width:44px;height:44px;font-size:18px">${esc(c.letter || c.name.slice(0, 1))}</span>`) : avatar(c.peer, 44);
    return `<div class="u3-ch">${back}<button class="u3-pill" ${go} aria-label="${esc(S.v.name || c.name)}${group ? `，${S.v.members} 人，查看群信息` : '，查看主页'}"><b>${esc(S.v.name || c.name)}</b>${sub ? `<small data-u3-sub>${sub}</small>` : '<small data-u3-sub hidden></small>'}</button><button class="pic" ${go} aria-label="${group ? '群信息' : '主页'}">${pic}</button></div>`;
  }
  function pinHtml(S) {
    const p = S.v.pinned;
    if (S.group && S.state === 'team') return `<button class="u3-pinb u3-run" data-push="orient-world">${ic('flag', 18)}<b>进入本场</b>${ic('chev', 14)}</button>`; // hidden while playTogether is off
    if (!S.group || !p || GROUP_STATES_HIDE_PIN.includes(S.state)) return '';
    return `<div class="u3-pinb">${ic('thumb', 18)}<button class="tx" data-u3cc="jump" data-u3ca="${p.id || ''}" aria-label="置顶消息：${esc(p.title)}"><b>${esc(p.title)}</b><small>${esc(p.by)}置顶</small></button>${p.act && p.go ? `<button class="u3-act g" data-u3cc="go" data-u3ca='${esc(JSON.stringify(p.go))}'>${esc(p.act)}</button>` : ''}</div>`;
  }
  function roLine(S) {
    const { c, state, group } = S;
    if (c.sys) return '城瘾小助手不接收回复';
    if (state === 'ended') return '队伍已结束，聊天只读';
    if (group && (state === 'readonly' || c.readonly)) return '只有管理员能发言';
    return '';
  }
  function composerHtml(S) {
    const { state } = S;
    const ro = roLine(S);
    if (ro) return `<div class="u3-ro" role="note">${esc(ro)}</div>`;
    if (state === 'banned') return `<div class="u3-ro" role="note">你已被禁言到今天 23:59<button data-push="appeal">申诉</button></div>`;
    if (state === 'blocked') return `<div class="u3-ro" role="note">你已拉黑对方<button data-chanact="unblock" data-chanarg="">解除拉黑</button></div>`;
    if (['loading', 'error', 'missing', 'no-permission', 'not-member'].includes(state)) return '';
    const slow = S.slowLeft > 0;
    const kb = kbHtml(state);
    return `<div class="u3-fade"></div><div class="u3-comp"><button class="u3-c" style="width:44px;height:44px" data-u3cc="plus" aria-label="发送图片、位置${S.group ? '、路线或投票' : '或路线'}">${ic('plus', 22)}</button><div class="u3-sf"><textarea data-u3-ta rows="1" placeholder="发消息…" aria-label="消息"></textarea><button class="u3-c ${slow ? 'cd' : 'w'}" style="width:32px;height:32px" data-u3-send aria-label="${slow ? '慢速模式，' + S.slowLeft + ' 秒后可以发送' : '发送'}">${slow ? fmtLeft(S.slowLeft) : ic('up', 17)}</button></div></div>${kb}`;
  }
  const fmtLeft = (s) => Math.floor(s / 60) + ':' + String(s % 60).padStart(2, '0');
  function stateBody(S) {
    const { state, c } = S;
    const box = (t, p, act) => `<div class="u3-state" role="status"><b>${esc(t)}</b>${p ? `<p>${esc(p)}</p>` : ''}${act || ''}</div>`;
    if (state === 'loading' && !S.group) return `<div class="u3-skel" aria-label="正在加载" role="status">${[[0, 58], [1, 44], [0, 70], [0, 40], [1, 52]].map(([r, w]) => `<div class="u3-skrow${r ? ' me' : ''}">${r ? '' : '<i class="sk a"></i>'}<i class="sk" style="display:block;height:42px;border-radius:14px;width:${w}%"></i></div>`).join('')}</div>`;
    if (state === 'loading') return `<div class="u3-skel" aria-label="正在加载" role="status">${[[0, 62], [0, 48], [1, 54], [0, 70], [1, 40], [0, 58]].map(([r, w]) => `<i class="sk" style="width:${w}%;${r ? 'align-self:flex-end' : ''}"></i>`).join('')}</div>`;
    if (state === 'error') return box('消息加载失败', '', '<button class="u3-act" data-state="normal">重试</button>');
    if (state === 'missing') return box('找不到这个会话', '链接可能已经失效');
    if (state === 'no-permission') return box('这个会话无法打开', '对方已注销或会话已失效');
    if (state === 'not-member') return box('加入俱乐部后可查看群聊', '', `<button class="u3-act" data-push="club-detail" data-params='${esc(JSON.stringify({ id: c.club || 'c1' }))}'>去加入俱乐部</button>`);
    if (!S.v.msgs.length) return box('还没有消息', S.group ? '发第一条消息吧' : '打个招呼吧', `<button class="u3-act" data-u3cc="hello">打个招呼</button>`);
    return '';
  }
  function render(ctx, group) {
    const { state } = ctx;
    if (state === 'signed-out') return ui.signedOut(group ? { detail: '登录后查看俱乐部群聊和消息' } : undefined);
    const c = convFor(ctx, group);
    const sys = !group && !!c.sys;
    const v = viewFor(c, group, state);
    const S = { c, v, group, state, slowLeft: 0 };
    if (state === 'slow') S.slowLeft = v.slowLeft != null ? v.slowLeft : 24;
    const empty = stateBody(S);
    const showList = !['loading', 'error', 'missing', 'no-permission', 'not-member'].includes(state);
    const entry = sys ? '<button class="u3-entry" data-push="report-list" aria-label="我的举报，1 条新进度">我的举报<span class="n">1</span></button>' : '';
    const review = ['review', 'review-loading', 'review-error'].includes(state) || sys ? '<div class="u3-scard" data-u3cc="review" role="button" style="align-self:center;margin-top:10px"><b>审核未通过</b><small>你提交的内容未通过审核</small><span class="u3-act g" style="align-self:flex-start;margin-top:4px">查看生成时记录</span></div>' : '';
    const more = showList && v.msgs.length && v.older && v.older.length ? '<button class="u3-more" data-u3cc="older">加载更早消息</button>' : '';
    const list = showList && v.msgs.length ? `<div class="${group ? 'u3-ms' : 'u3-bms'}" data-u3-ms aria-live="polite">${more}${entry}${rowsHtml(S)}${review}</div>` : '';
    const pinned = pinHtml(S);
    return `<div class="u3-cc${group ? '' : ' im'}${pinned ? ' pinned' : ''}" data-u3cc-root><div class="u3-scroll" data-u3-scroll>${list}</div>${empty}${group ? headHtml(S) : imHeadHtml(S)}${pinned}${group ? composerHtml(S) : imComposerHtml(S)}</div>`;
  }

  /* ---------------- live behaviour ---------------- */
  let SESSION = null;
  const live = () => (SESSION && SESSION.root.isConnected ? SESSION : null);
  function bind(root, ctx, group) {
    if (ctx.state === 'signed-out') return;
    const c = convFor(ctx, group);
    const v = viewFor(c, group, ctx.state);
    const S = { root, c, v, group, state: ctx.state, reply: null, edit: null, slowLeft: ctx.state === 'slow' ? (v.slowLeft != null ? v.slowLeft : 24) : 0 };
    SESSION = S;
    CH.markRead(c);
    S.cc = root.querySelector('[data-u3cc-root]');
    S.sc = root.querySelector('[data-u3-scroll]');
    S.ta = root.querySelector('[data-u3-ta]');
    S.sendBtn = root.querySelector('[data-u3-send]');
    if (!S.cc) return;
    const toEnd = (smooth) => { if (S.sc) S.sc.scrollTo({ top: S.sc.scrollHeight, behavior: smooth ? 'smooth' : 'auto' }); };
    S.toEnd = toEnd;
    /* opened from a search result (param msg) or the 跳到消息 state: scroll to it and flash it once instead of the end */
    const jumpTo = (ctx.params && ctx.params.msg) || (ctx.state === 'jump' && v.msgs.length ? (v.msgs.find((m) => m.kind === 'route') || v.msgs[0]).id : null);
    requestAnimationFrame(() => toEnd(false));
    if (jumpTo) setTimeout(() => { if (root.isConnected) flash(S, jumpTo); }, 450);
    /* photos and map tiles change the height after they load: stay at the newest message unless the person scrolled */
    let touched = false;
    if (S.sc) ['wheel', 'touchstart', 'pointerdown'].forEach((ev) => S.sc.addEventListener(ev, () => { touched = true; }, { passive: true, once: true }));
    S.cc.querySelectorAll('img').forEach((im) => { if (!im.complete) im.addEventListener('load', () => { if (!touched && !jumpTo) toEnd(false); }, { once: true }); });
    [120, 400].forEach((t) => setTimeout(() => { if (!touched && root.isConnected) toEnd(false); }, t));
    /* queued messages from an offline visit go out when the chat opens online */
    if (ctx.state !== 'offline') v.msgs.filter((m) => m.st === 'queued').forEach((m) => { m.st = 'sending'; setTimeout(() => { m.st = 'sent'; redraw(S, m); }, 700); });
    /* on a direct load the page is not attached yet and redraw() would skip: vote on the next frame */
    if (ctx.state === 'poll-voted') requestAnimationFrame(() => { const pm = v.msgs.find((m) => m.kind === 'poll'); if (pm && pm.poll.mine == null) { pm.poll.mine = 0; pm.poll.opts[0].n += 1; } if (pm) redraw(S, pm); });
    layout(S);
    requestAnimationFrame(() => { if (root.isConnected) layout(S); });
    if (S.ta) {
      const minH = group ? 32 : 36;
      const sync = () => { S.ta.style.height = minH + 'px'; const h = S.ta.scrollHeight; S.ta.style.height = (h ? Math.max(minH, Math.min(h, 110)) : minH) + 'px'; if (!group && S.sendBtn) S.sendBtn.classList.toggle('on', !!S.ta.value.trim()); layout(S); };
      S.sync = sync;
      S.ta.addEventListener('input', (e) => { sync(); if (S.group && e.data === '@') P.openSheet('u3ccMention'); });
      S.ta.addEventListener('keydown', (e) => { if (e.key === 'Enter' && !e.shiftKey && !e.isComposing) { e.preventDefault(); doSend(S); } });
      S.sendBtn.addEventListener('click', () => doSend(S));
      if (ctx.state === 'keyboard') { S.ta.value = '好的，19:30 老码头见'; requestAnimationFrame(sync); setTimeout(() => { sync(); S.ta.focus(); }, 400); }
      root.querySelectorAll('.u3-kb button').forEach((k) => k.addEventListener('click', (e) => {
        e.stopPropagation(); const key = k.dataset.k;
        if (key === 'send') return doSend(S);
        if (key === 'del') S.ta.value = S.ta.value.slice(0, -1); else S.ta.value += key;
        sync();
      }));
    }
    if (S.slowLeft > 0) tickSlow(S);
    /* long press → menu (pointer hold 450 ms, right click, or the context-menu key) */
    let timer = null; let start = null; let target = null;
    const cancel = () => { clearTimeout(timer); timer = null; if (target) target.style.transform = ''; target = null; };
    S.cc.addEventListener('pointerdown', (e) => {
      const b = e.target.closest('[data-mid]');
      if (!b || e.target.closest('.u3-pop,.u3-opt')) return;
      target = b; start = [e.clientX, e.clientY];
      timer = setTimeout(() => { const el = target; cancel(); S.suppress = Date.now(); openMenu(S, el.dataset.mid); }, 450);
      setTimeout(() => { if (target === b && timer) b.style.transform = 'scale(.97)'; }, 120);
    });
    S.cc.addEventListener('pointermove', (e) => { if (timer && start && Math.hypot(e.clientX - start[0], e.clientY - start[1]) > 8) cancel(); });
    ['pointerup', 'pointercancel', 'pointerleave'].forEach((ev) => S.cc.addEventListener(ev, () => { if (timer) cancel(); }));
    S.cc.addEventListener('contextmenu', (e) => { const b = e.target.closest('[data-mid]'); if (b) { e.preventDefault(); openMenu(S, b.dataset.mid); } });
    S.cc.addEventListener('keydown', (e) => { const b = e.target.closest('[data-mid]'); if (b && (e.key === 'ContextMenu' || (e.shiftKey && e.key === 'F10'))) { e.preventDefault(); openMenu(S, b.dataset.mid, true); } });
    /* older messages: near the top they load by themselves, and the scroll position holds */
    if (S.sc) S.sc.addEventListener('scroll', () => { if (S.sc.scrollTop < 30) { const b = S.cc.querySelector('.u3-more:not(.busy):not(.err)'); if (b) loadOlder(S, b); } }, { passive: true });
    /* incoming entry points */
    const review = { review: 'ready', 'review-loading': 'loading', 'review-error': 'error' }[ctx.state];
    if (review) { CH.reviewMode = review; setTimeout(() => { if (root.isConnected) P.openSheet('reviewLog'); }, 400); } else if (ctx.state === 'system') CH.reviewMode = 'ready';
    if (ctx.state === 'routes-loading' || ctx.state === 'routes-error') { S.routeMode = ctx.state === 'routes-loading' ? 'loading' : 'error'; setTimeout(() => { if (root.isConnected) P.openSheet('u3ccRoutes'); }, 400); }
    if (ctx.state === 'menu') setTimeout(() => { if (!root.isConnected) return; const m = v.msgs.find((x) => x.from !== ME && x.kind === 'text' && x.text === '收到，我带两位朋友') || [...v.msgs].reverse().find((x) => x.from !== ME && x.kind === 'text'); if (m) openMenu(S, m.id); }, 450);
  }
  /* composer height, reply bar and keyboard move the list together */
  function layout(S) {
    const kb = S.cc.querySelector('.u3-kb'); const rb = S.cc.querySelector('.u3-rb'); const ms = S.cc.querySelector('[data-u3-ms]');
    const kbH = kb ? (kb.offsetHeight || 291) : 0;
    const atEnd = S.sc && S.sc.scrollHeight - S.sc.scrollTop - S.sc.clientHeight < 40;
    if (!S.group) {
      const bar = S.cc.querySelector('.u3-binp,.u3-bro');
      if (bar) { bar.style.bottom = kbH + 'px'; bar.style.paddingBottom = kb ? '8px' : ''; }
      const bh = bar ? bar.offsetHeight : 0;
      if (rb) rb.style.bottom = (kbH + bh + 8) + 'px';
      if (ms) ms.style.paddingBottom = (kbH + bh + 16 + (rb ? rb.offsetHeight + 8 : 0)) + 'px';
      if (atEnd && S.toEnd) S.toEnd(false);
      return;
    }
    const comp = S.cc.querySelector('.u3-comp'); const fade = S.cc.querySelector('.u3-fade');
    const base = kb ? kbH + 8 : 28;
    if (comp) comp.style.bottom = base + 'px';
    if (fade) fade.style.bottom = kbH + 'px';
    const ch = comp ? (comp.offsetHeight || 44) : 44;
    if (rb) rb.style.bottom = (base + ch + 8) + 'px';
    if (ms) ms.style.paddingBottom = (base + ch + 24 + (rb ? rb.offsetHeight + 8 : 0)) + 'px';
    if (atEnd && S.toEnd) S.toEnd(false);
  }
  function redraw(S, m) {
    if (!S.root.isConnected) return;
    const old = S.cc.querySelector(`[data-row="${m.id}"]`);
    if (!old) return;
    const i = S.v.msgs.indexOf(m);
    const slice = S.v.msgs.slice(Math.max(0, i - 1), i + 2);
    const tmp = document.createElement('div');
    tmp.innerHTML = rowsHtml(S, slice);
    const fresh = [...tmp.querySelectorAll('[data-row]')];
    fresh.forEach((n) => { const o = S.cc.querySelector(`[data-row="${n.dataset.row}"]`); if (o) o.replaceWith(n); });
  }
  function appendRow(S, m) {
    const box = S.cc.querySelector('[data-u3-ms]');
    if (!box) { P.nav.setState(S.state === 'empty' ? 'normal' : S.state); return; }
    const prev = S.v.msgs[S.v.msgs.length - 2];
    const tmp = document.createElement('div');
    tmp.innerHTML = rowsHtml(S, prev ? [Object.assign({}, prev, { day: undefined }), m] : [m], m.id);
    const nodes = [...tmp.childNodes];
    if (prev) { const p = nodes.find((n) => n.dataset && n.dataset.row === prev.id); const o = box.querySelector(`[data-row="${prev.id}"]`); if (p && o) { o.replaceWith(p); nodes.splice(nodes.indexOf(p), 1); } }
    const review = box.querySelector(':scope > .u3-scard[data-u3cc="review"]');
    nodes.forEach((n) => box.insertBefore(n, review || null));
    S.toEnd(true);
  }
  function push(S, m) {
    S.v.msgs.push(m);
    appendRow(S, m);
  }
  function doSend(S) {
    if (!S.ta) return;
    const text = S.ta.value.trim();
    if (S.slowLeft > 0) { if (P.haptic) P.haptic('warning'); P.toast(`还要等 ${S.slowLeft} 秒`); return; }
    if (!text) { S.ta.focus(); return; }
    S.ta.value = ''; S.sync();
    if (S.edit) {
      const m = S.v.msgs.find((x) => x.id === S.edit);
      if (m) { m.text = text; m.edited = true; redraw(S, m); }
      clearBar(S); P.haptic && P.haptic('light'); return;
    }
    sendMsg(S, { kind: 'text', text });
  }
  function sendMsg(S, m0) {
    const m = Object.assign({ id: nid(), from: ME, time: clock(), st: 'sending' }, m0);
    if (S.reply) { m.replyTo = S.reply; clearBar(S); }
    if (S.group && !S.v.msgs.some((x) => x.day === '刚刚')) m.day = '刚刚';
    if (P.haptic) P.haptic('light');
    push(S, m);
    /* the shared store keeps the last message for the list page */
    S.c.msgs.push({ id: m.id, from: ME, type: m.kind === 'photo' ? 'image' : m.kind === 'place' ? 'location' : 'text', text: m.text || previewOf(m), src: m.src, name: m.name, addr: m.addr });
    S.c.time = '刚刚'; CH.syncBadges();
    if (S.state === 'offline') { m.st = 'queued'; redraw(S, m); return; }
    setTimeout(() => {
      if (S.state === 'failed') { m.st = 'failed'; redraw(S, m); if (P.haptic) P.haptic('error'); return; }
      m.st = 'sent';
      if (m.kind === 'photo') { m.ph = 'review'; setTimeout(() => { m.ph = undefined; redraw(S, m); }, 2600); } // 审核中 until the check passes
      redraw(S, m); afterSent(S);
    }, m.kind === 'photo' ? 900 : 500);
    if (S.group && S.v.slow && (S.state === 'slow')) { S.slowLeft = S.v.slow; tickSlow(S); }
  }
  function afterSent(S) {
    if (S.c.sys || S.state === 'blocked' || S.state === 'offline' || S.state === 'failed') return;
    const list = S.v.replies || [];
    if (!list.length) return;
    const pick = list[(S.v.ri = ((S.v.ri || 0) % list.length) + 1) - 1];
    const from = Array.isArray(pick) ? pick[0] : S.c.peer; const text = Array.isArray(pick) ? pick[1] : pick;
    clearTimeout(S.rt1);
    // no 正在输入… line: the server does not send one
    S.rt1 = setTimeout(() => {
      if (!S.root.isConnected) return;
      push(S, { id: nid(), from, kind: 'text', text, time: clock() });
    }, 1800);
  }
  function tickSlow(S) {
    clearInterval(S.slowIv);
    const paint = () => {
      const b = S.sendBtn; if (!b || !b.isConnected) { clearInterval(S.slowIv); return; }
      if (S.slowLeft > 0) { b.className = 'u3-c cd'; b.innerHTML = fmtLeft(S.slowLeft); b.setAttribute('aria-label', `慢速模式，${S.slowLeft} 秒后可以发送`); }
      else { b.className = 'u3-c w'; b.innerHTML = ic('up', 17); b.setAttribute('aria-label', '发送'); clearInterval(S.slowIv); }
    };
    paint();
    S.slowIv = setInterval(() => { S.slowLeft = Math.max(0, S.slowLeft - 1); S.v.slowLeft = S.slowLeft; paint(); }, 1000);
  }
  function setBar(S, kind, m) {
    clearBar(S, true);
    const rb = document.createElement('div'); rb.className = 'u3-rb';
    rb.innerHTML = `${ic(kind === 'edit' ? 'pen' : 'reply', 18)}<div class="tx"><b>${kind === 'edit' ? '编辑' : '回复 ' + esc(who(m.from).name)}</b>${esc(previewOf(m))}</div><button class="u3-c" style="width:30px;height:30px;background:#3a3a3c" aria-label="${kind === 'edit' ? '取消编辑' : '取消回复'}">${ic('x', 14)}</button>`;
    rb.querySelector('button').addEventListener('click', (e) => { e.stopPropagation(); if (S.edit && S.ta) { S.ta.value = ''; S.sync(); } clearBar(S); });
    S.cc.appendChild(rb);
    if (kind === 'edit') { S.edit = m.id; S.ta.value = m.text; } else S.reply = m.id;
    S.sync(); S.ta.focus();
  }
  function clearBar(S, keep) {
    const rb = S.cc.querySelector('.u3-rb'); if (rb) rb.remove();
    S.reply = null; S.edit = null;
    if (!keep && S.sync) S.sync();
  }
  const reduceMotion = () => { const ph = document.getElementById('phone'); return !!(ph && ph.classList.contains('reduce-motion')) || !!(window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches); };
  /* scroll to a message and flash it once: 0.6 s; with Reduce Motion no movement and a 1 s outline */
  function flash(S, id) {
    const r = id && S.cc.querySelector(`[data-row="${id}"]`);
    if (!r) { if (id) P.toast('原消息已不在当前列表'); return; }
    const rm = reduceMotion();
    const y = r.getBoundingClientRect().top - S.sc.getBoundingClientRect().top + S.sc.scrollTop - S.sc.clientHeight / 2 + r.offsetHeight / 2;
    S.sc.scrollTo({ top: y, behavior: rm ? 'auto' : 'smooth' });
    const cls = rm ? 'u3-flash-o' : 'u3-flash';
    r.classList.remove('u3-flash', 'u3-flash-o'); void r.offsetWidth;
    setTimeout(() => { r.classList.add(cls); setTimeout(() => r.classList.remove(cls), rm ? 1000 : 650); }, rm ? 0 : 350);
  }
  function loadOlder(S, btn) {
    btn.classList.add('busy'); btn.textContent = '正在加载…';
    setTimeout(() => {
      if (!S.root.isConnected) return;
      if (S.state === 'load-more' && !S.olderRetried) { btn.classList.remove('busy'); btn.classList.add('err'); btn.innerHTML = '更早消息没有加载<b>重试</b>'; return; }
      const older = (S.v.older || []).map((m) => Object.assign({ id: nid() }, m));
      S.v.older = [];
      const h0 = S.sc.scrollHeight; const y0 = S.sc.scrollTop;
      const firstDay = S.v.msgs[0];
      S.v.msgs.unshift(...older);
      const tmp = document.createElement('div');
      tmp.innerHTML = rowsHtml(S, older.concat(firstDay ? [firstDay] : []));
      const nodes = [...tmp.childNodes];
      if (firstDay) { const fresh = nodes.find((n) => n.dataset && n.dataset.row === firstDay.id); if (fresh) nodes.splice(nodes.indexOf(fresh), 1); const tmDup = nodes[nodes.length - 1]; if (firstDay.day && tmDup && tmDup.classList && tmDup.classList.contains('u3-tm')) nodes.pop(); }
      btn.after(...nodes); btn.remove();
      S.sc.scrollTop = y0 + (S.sc.scrollHeight - h0); // the view does not jump
    }, 700);
  }

  /* long-press menu: the page blurs, the message stays where it was, the menu opens under (or over) it */
  function openMenu(S, id, byKey) {
    const m = S.v.msgs.find((x) => x.id === id);
    if (!m || S.cc.querySelector('.u3-blur')) return;
    const row = S.cc.querySelector(`[data-row="${id}"]`);
    if (!row) return;
    const mine = m.from === ME;
    const pinnedThis = S.v.pinned && S.v.pinned.id === id;
    const items = [['reply', '回复', 'reply']];
    if (m.kind === 'text' || m.kind === 'place') items.push(['copy', '复制', 'copy']);
    if (S.group && S.v.admin && CAP.pin) items.push(['pin', pinnedThis ? '取消置顶' : '置顶', 'thumb']);
    if (mine && m.kind === 'text' && CAP.edit && m.st === 'sent') items.push(['edit', '编辑', 'pen']);
    if (mine && m.kind === 'poll' && !m.poll.closed && m.st !== 'sending') items.push(['closePoll', '结束投票', 'stop']);
    const tail = mine ? (CAP.recall && m.st !== 'failed' ? ['recall', '撤回', 'undo'] : null) : (m.from !== 'sys' ? ['report', '举报', 'flag'] : null);
    if (P.haptic) P.haptic('medium');
    const blur = document.createElement('div'); blur.className = 'u3-blur';
    const pop = document.createElement('div'); pop.className = 'u3-pop' + (mine ? ' me' : ''); pop.setAttribute('role', 'menu'); pop.setAttribute('aria-label', '消息操作');
    const clone = row.cloneNode(true); clone.classList.remove('u3-in', 'u3-flash'); clone.querySelectorAll('[data-u3cc],[tabindex]').forEach((n) => { n.removeAttribute('data-u3cc'); n.removeAttribute('tabindex'); });
    const lift = mine ? 0 : S.group ? 38 : 40;
    const menu = `<div class="u3-menu" style="${lift ? `margin-left:${lift}px` : ''}">${items.map(([k, t, i]) => `<button role="menuitem" data-k="${k}">${ic(i, 20)}${t}</button>`).join('')}${tail ? `<hr><button role="menuitem" class="r" data-k="${tail[0]}">${ic(tail[2], 20)}${tail[1]}</button>` : ''}</div>`;
    const cr = S.cc.getBoundingClientRect(); const rr = row.getBoundingClientRect();
    const menuH = items.length * 44 + (tail ? 57 : 0) + 16;
    let top = rr.top - cr.top; let up = false;
    const room = cr.height - 30;
    if (top + rr.height + 10 + menuH > room) { if (top - menuH - 10 > 60) up = true; else top = Math.max(60, room - rr.height - 10 - menuH); }
    pop.style.top = up ? (top - menuH - 10) + 'px' : top + 'px';
    if (up) pop.classList.add('up');
    pop.innerHTML = up ? menu + '<div style="height:10px"></div>' : '';
    pop.appendChild(clone);
    if (!up) pop.insertAdjacentHTML('beforeend', '<div style="height:10px"></div>' + menu);
    const close = () => { blur.remove(); pop.remove(); };
    blur.addEventListener('click', (e) => { e.stopPropagation(); close(); });
    pop.addEventListener('click', (e) => {
      e.stopPropagation();
      const b = e.target.closest('[data-k]');
      if (!b) { close(); return; }
      close();
      menuAct(S, m, b.dataset.k);
    });
    S.cc.append(blur, pop);
    const f = pop.querySelector('[data-k]'); if (f && byKey) f.focus({ preventScroll: true });
    pop.addEventListener('keydown', (e) => { if (e.key === 'Escape') close(); });
  }
  function menuAct(S, m, k) {
    if (k === 'reply') { if (S.ta) setBar(S, 'reply', m); else P.toast('这里不能回复'); }
    if (k === 'copy') { const t = m.kind === 'place' ? m.name + ' ' + (m.addr || '') : m.text; try { navigator.clipboard && navigator.clipboard.writeText(t); } catch (_) { /* ignore */ } P.toast('已复制'); }
    if (k === 'pin') {
      if (S.v.pinned && S.v.pinned.id === m.id) { S.v.pinned = null; P.toast('已取消置顶'); }
      else { S.v.pinned = { id: m.id, title: previewOf(m), by: m.from === ME ? '我' : '我', act: m.kind === 'route' ? '路线' : m.kind === 'place' ? '位置' : '', go: m.kind === 'route' ? m.route.go : m.kind === 'place' ? { push: 'poi-detail', params: { name: m.name } } : null }; P.toast('已置顶'); }
      repaintPin(S);
    }
    if (k === 'edit') setBar(S, 'edit', m);
    if (k === 'recall') { m.kind = 'recalled'; redraw(S, m); P.toast('已撤回'); }
    if (k === 'closePoll') setTimeout(() => P.openDialog({ title: '结束投票？', msg: '结束以后大家就不能再投了。', ok: '结束投票', then: { u3cc: 'closePollOk', u3ca: m.id } }), 120);
    if (k === 'report') setTimeout(() => CH.acts.reportReason(m.id), 120);
  }
  function repaintPin(S) {
    const old = S.cc.querySelector('.u3-pinb'); if (old) old.remove();
    const tmp = document.createElement('div'); tmp.innerHTML = pinHtml(S);
    const nw = tmp.firstElementChild;
    const head = S.cc.querySelector('.u3-ch');
    if (nw) head.after(nw);
    S.cc.classList.toggle('pinned', !!nw);
  }

  /* one delegated listener for data-u3cc in the screen and in this page's sheets */
  const phone = document.getElementById('phone');
  document.addEventListener('click', (e) => {
    const S = live();
    if (!S || !phone || !phone.contains(e.target)) return;
    if (S.suppress && Date.now() - S.suppress < 500 && S.cc.contains(e.target)) { S.suppress = 0; e.stopPropagation(); e.preventDefault(); return; }
    const el = e.target.closest('[data-u3cc]');
    if (!el) return;
    if (!el.closest('[data-u3cc-root]') && !el.closest('.sheet,.asheet,#sheet,#asheet,#dialog')) return;
    e.stopPropagation(); e.preventDefault();
    const inSheet = !!el.closest('.sheet,.asheet,#sheet,#asheet,#dialog');
    const a = el.dataset.u3ca;
    const k = el.dataset.u3cc;
    const later = (fn) => { if (inSheet) { P.closeOverlays(); setTimeout(fn, 330); } else fn(); };
    const find = (id) => S.v.msgs.find((x) => x.id === id);
    if (k === 'plus') { P.openSheet('u3ccSend'); return; }
    if (k === 'pick') { later(() => P.openSheet({ photo: 'u3ccPhotos', place: 'u3ccPlaces', route: 'u3ccRoutes', poll: 'u3ccPoll' }[a])); return; }
    if (k === 'sendPhoto') { P.closeOverlays(); setTimeout(() => sendMsg(S, { kind: 'photo', src: A(a) }), 260); return; }
    if (k === 'sendPlace') { const [n, ad] = a.split('|'); P.closeOverlays(); setTimeout(() => sendMsg(S, { kind: 'place', name: n, addr: ad }), 260); return; }
    if (k === 'sendRoute') { const tp = CH.topic(a); P.closeOverlays(); setTimeout(() => sendMsg(S, { kind: 'route', route: { title: tp.title, sub: `${(3 + tp.price / 20).toFixed(1)} km · ${4 + (tp.price % 4)} 个点`, img: tp.img, go: { push: 'topic-detail', params: { id: tp.id } } } }), 260); return; }
    if (k === 'routeRetry') { S.routeMode = ''; later(() => P.openSheet('u3ccRoutes')); return; }
    if (k === 'pollAdd') { const box = el.closest('.sheet').querySelector('[data-u3-opts]'); const n = box.children.length; if (n >= POLL_MAX) return; box.insertAdjacentHTML('beforeend', optRow(n + 1)); pollRenumber(el.closest('.sheet')); box.lastElementChild.querySelector('input').focus(); return; }
    if (k === 'pollDel') { const sh = el.closest('.sheet'); const box = sh.querySelector('[data-u3-opts]'); if (box.children.length <= 2) return; el.closest('[data-u3-opt]').remove(); pollRenumber(sh); return; }
    if (k === 'pollDl') { pollPick(el.closest('.sheet'), a, el); return; }
    if (k === 'pollSend') {
      const sh = el.closest('.sheet'); const qEl = sh.querySelector('[data-u3-q]'); const q = qEl.value.trim().slice(0, 200);
      const opts = [...sh.querySelectorAll('[data-u3-opts] input')].map((x) => x.value.trim().slice(0, 100)).filter(Boolean);
      if (!q) { qEl.focus(); P.toast('写一个问题'); return; }
      if (opts.length < 2) { P.toast('至少两个选项'); return; }
      if (new Set(opts).size !== opts.length) { P.toast('有两个选项一样'); return; }
      const dl = sh.dataset.u3Dl ? +sh.dataset.u3Dl : null;
      if (dl && dl <= Date.now()) { P.toast('截止时间要晚于现在'); return; }
      P.closeOverlays(); setTimeout(() => sendMsg(S, { kind: 'poll', poll: { q, opts: opts.map((t) => ({ t, n: 0 })), mine: null, closed: false, deadlineAt: dl, dl: dl ? dlLabel(dl) : '' } }), 260); return;
    }
    if (k === 'closePollOk') { P.closeOverlays(); const m = find(a); if (!m || m.poll.closed) return; m.poll.closed = true; redraw(S, m); push(S, { id: nid(), kind: 'sys', text: (m.from === ME ? '你' : who(m.from).name) + '结束了投票' }); if (P.haptic) P.haptic('success'); return; }
    if (k === 'mention') { P.closeOverlays(); if (S.ta) { S.ta.value = S.ta.value.replace(/@?$/, '@' + a + ' '); S.sync(); setTimeout(() => S.ta.focus(), 300); } return; }
    if (k === 'resend') { const m = find(a); P.closeOverlays(); if (!m) return; if (S.state === 'failed') S.state = 'normal'; m.st = 'sending'; redraw(S, m); setTimeout(() => { m.st = 'sent'; redraw(S, m); afterSent(S); }, 700); return; }
    if (k === 'delete') { const i = S.v.msgs.findIndex((x) => x.id === a); P.closeOverlays(); if (i < 0) return; S.v.msgs.splice(i, 1); const r = S.cc.querySelector(`[data-row="${a}"]`); if (r) r.remove(); return; }
    if (k === 'failed') { P.openActionSheet({ title: '这条消息没有发出', items: [{ t: '重新发送', u3cc: 'resend', u3ca: a }, { t: '删除', destructive: true, u3cc: 'delete', u3ca: a }] }); return; }
    if (k === 'vote') {
      const [id, ix] = a.split(':'); const m = find(id); if (!m) return; const p = m.poll; const i = +ix;
      if (p.closed || (p.deadlineAt && Date.now() > p.deadlineAt)) { if (!p.closed) { p.closed = true; redraw(S, m); } return; }
      if (p.mine === i) return;
      if (p.mine != null) p.opts[p.mine].n -= 1;
      p.opts[i].n += 1; const first = p.mine == null; p.mine = i;
      const box = el.closest('[data-u3-poll]'); const total = p.opts.reduce((n, o) => n + o.n, 0) || 1;
      box.classList.add('v');
      box.querySelectorAll('.u3-opt').forEach((o, j) => { o.classList.toggle('on', j === i); o.setAttribute('aria-pressed', String(j === i)); o.querySelector('i').style.width = Math.round(p.opts[j].n / total * 100) + '%'; o.querySelector('em').textContent = p.opts[j].n; o.setAttribute('aria-label', `${p.opts[j].t}，${p.opts[j].n} 票`); });
      let pf = box.querySelector('.pf'); if (!pf) { box.insertAdjacentHTML('beforeend', '<div class="pf"><span></span></div>'); pf = box.querySelector('.pf'); }
      pf.firstElementChild.textContent = total + ' 人投票' + (p.dl ? ' · ' + p.dl + ' 截止' : '');
      if (P.haptic) P.haptic(first ? 'success' : 'selection');
      return;
    }
    if (k === 'jump') { flash(S, a); return; }
    if (k === 'go') { let g = {}; try { g = JSON.parse(a); } catch (_) { /* ignore */ } if (g.push) P.nav.push(g.push, g.params || {}); return; }
    if (k === 'place') { const m = find(a); if (m) P.nav.push('poi-detail', { name: m.name }); return; }
    if (k === 'route') { const m = find(a); if (m && m.route.go) P.nav.push(m.route.go.push, m.route.go.params || {}); return; }
    if (k === 'photo') {
      if (P.pages['chat-photos']) { P.nav.push('chat-photos', { id: S.c.id, msg: a }); return; } // the shared viewer, once it lands
      const ph = S.v.msgs.filter((x) => x.kind === 'photo' && !x.ph && x.src); CH.viewer(ph.map((x) => x.src), Math.max(0, ph.findIndex((x) => x.id === a))); return;
    }
    if (k === 'more') { openMore(S); return; }
    if (k === 'mute') { P.closeOverlays(); S.c.muted = !S.c.muted; CH.syncBadges(); P.toast(S.c.muted ? '已开启免打扰' : '已关闭免打扰'); return; }
    if (k === 'search') { later(() => P.openSheet('u3ccSearch')); return; }
    if (k === 'jumpTo') { later(() => flash(S, a)); return; }
    if (k === 'unblock') { P.closeOverlays(); P.toast('已解除拉黑'); P.nav.setState('normal'); return; }
    if (k === 'nav') { const m = find(a); if (!m) return; P.openActionSheet({ title: '导航到' + m.name, items: [{ t: '苹果地图', toast: '正在打开苹果地图' }, { t: '高德地图', toast: '正在打开高德地图' }, { t: '百度地图', toast: '正在打开百度地图' }] }); return; }
    if (k === 'profile') { if (a && a !== ME && a !== 'sys') P.nav.push('friend-profile', { id: a }); return; }
    if (k === 'older') { if (el.classList.contains('err')) { S.olderRetried = true; el.classList.remove('err'); } loadOlder(S, el); return; }
    if (k === 'hello') { if (S.ta) { sendMsg(S, { kind: 'text', text: S.group ? '大家好' : '你好' }); } return; }
    if (k === 'reedit') { const m = find(a); if (m && S.ta) { S.ta.value = m.text; S.sync(); S.ta.focus(); } return; }
    if (k === 'review') { CH.reviewMode = CH.reviewMode || 'ready'; P.openSheet('reviewLog'); return; }
  }, true);

  /* ---------------- sheets ---------------- */
  const INPUT = 'width:100%;height:44px;border-radius:22px;border:0;background:#2c2c2e;color:#fff;font:inherit;font-size:16px;padding:0 16px;margin-top:8px;outline:0';
  const tile = (k, icn, t) => `<button data-u3cc="pick" data-u3ca="${k}" style="border:0;background:#2c2c2e;color:#fff;font:inherit;border-radius:20px;height:86px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:8px;font-size:14px;cursor:pointer"><svg width="26" height="26" viewBox="0 0 24 24" aria-hidden="true" style="stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round"><use href="#u3cc-${icn}"/></svg>${t}</button>`;
  const PICS = ['fe-night.jpg', 'shanghai-slice.jpg', 'midlife-day.jpg', 'treasure-hunter.jpg', 'club_apply_hero.jpg', 'gameplay/xm-sh.jpg'];
  const PLACES = [['我的位置', '中山东一路 · 精确到 15 米'], ['老码头', '中山南路 505 号'], ['四行仓库', '光复路 1 号'], ['豫园', '福佑路 168 号'], ['武康大楼', '淮海中路 1850 号']];
  /* poll form (handoff/u3b/poll.html phone 1): 2 to 10 options, question ≤ 200, option ≤ 100, deadline */
  const POLL_MAX = 10;
  const GLASS = 'border:0;padding:0;font:inherit;cursor:pointer;border-radius:50%;background:rgba(44,44,46,.72);display:flex;align-items:center;justify-content:center;color:#fff;flex:0 0 auto;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14);';
  const CHIP = 'border:0;font:inherit;color:#fff;height:36px;padding:0 15px;border-radius:18px;background:#2c2c2e;font-size:14.5px;display:flex;align-items:center;flex:0 0 auto;cursor:pointer;transition:background .2s,color .2s;';
  const CHIP_ON = 'background:#fff;color:#000;font-weight:600;';
  const icS = (k, z) => `<svg width="${z}" height="${z}" viewBox="0 0 24 24" aria-hidden="true" style="stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto"><use href="#u3cc-${k}"/></svg>`;
  const optRow = (n) => `<div data-u3-opt style="margin:8px 16px 0;height:50px;border-radius:16px;background:#2c2c2e;display:flex;align-items:center;padding:0 6px 0 16px;gap:10px"><input maxlength="100" placeholder="选项 ${n}" aria-label="选项 ${n}，最多 100 字" style="flex:1;min-width:0;border:0;outline:0;background:none;color:#fff;font:inherit;font-size:16px"><button data-u3cc="pollDel" aria-label="删掉选项 ${n}" style="border:0;background:none;color:#8e8e93;width:44px;height:44px;display:flex;align-items:center;justify-content:center;cursor:pointer${n <= 2 ? ';visibility:hidden' : ''}">${icS('x', 16)}</button></div>`;
  const tonight = () => { const d = new Date(); d.setHours(22, 0, 0, 0); return d; };
  const DL_CHIPS = () => [['none', '不限'], ['1h', '1 小时后'], ['22', Date.now() < tonight().getTime() ? '今晚 22:00' : '明晚 22:00'], ['pick', '自己选']];
  const two = (n) => String(n).padStart(2, '0');
  const dlLabel = (ms) => { const d = new Date(ms); const now = new Date(); const hm = d.getHours() + ':' + two(d.getMinutes()); if (d.toDateString() === now.toDateString()) return hm; const tm = new Date(now); tm.setDate(now.getDate() + 1); return (d.toDateString() === tm.toDateString() ? '明天 ' : `${d.getMonth() + 1}月${d.getDate()}日 `) + hm; };
  function pollRenumber(sh) {
    const rows = [...sh.querySelectorAll('[data-u3-opt]')];
    rows.forEach((r, i) => { const inp = r.querySelector('input'); inp.placeholder = '选项 ' + (i + 1); inp.setAttribute('aria-label', `选项 ${i + 1}，最多 100 字`); const x = r.querySelector('button'); x.setAttribute('aria-label', '删掉选项 ' + (i + 1)); x.style.visibility = rows.length <= 2 ? 'hidden' : ''; });
    const add = sh.querySelector('[data-u3cc="pollAdd"]'); if (add) add.hidden = rows.length >= POLL_MAX; // ＋ 加一个选项 disappears at 10
  }
  function pollMark(sh, chip) {
    sh.querySelectorAll('[data-u3cc="pollDl"]').forEach((c) => { const on = c === chip; c.setAttribute('style', CHIP + (on ? CHIP_ON : '')); c.setAttribute('aria-checked', String(on)); });
  }
  function pollPick(sh, k, chip) {
    if (k === 'pick') {
      const inp = sh.querySelector('[data-u3-dl]'); const now = new Date(Date.now() + 60000);
      inp.min = `${now.getFullYear()}-${two(now.getMonth() + 1)}-${two(now.getDate())}T${two(now.getHours())}:${two(now.getMinutes())}`;
      try { inp.showPicker(); } catch (_) { inp.focus(); inp.click(); } // the system date picker
      return;
    }
    const t = k === 'none' ? null : k === '1h' ? Date.now() + 3600e3 : (() => { const d = tonight(); if (d.getTime() <= Date.now()) d.setDate(d.getDate() + 1); return d.getTime(); })();
    if (t) sh.dataset.u3Dl = String(t); else delete sh.dataset.u3Dl;
    const own = sh.querySelector('[data-u3ca="pick"]'); if (own) own.textContent = '自己选';
    pollMark(sh, chip);
    if (P.haptic) P.haptic('selection');
  }
  document.addEventListener('input', (e) => { const q = e.target.closest && e.target.closest('[data-u3-q]'); if (q) { q.style.height = 'auto'; q.style.height = q.scrollHeight + 'px'; } }, true);
  document.addEventListener('change', (e) => {
    const inp = e.target.closest && e.target.closest('[data-u3-dl]'); if (!inp) return;
    const sh = inp.closest('.sheet'); if (!sh) return;
    const t = inp.value ? new Date(inp.value).getTime() : NaN;
    if (!(t > Date.now())) { P.toast('截止时间要晚于现在'); return; } // must be in the future
    sh.dataset.u3Dl = String(t);
    const chip = sh.querySelector('[data-u3ca="pick"]'); chip.textContent = dlLabel(t); pollMark(sh, chip);
  }, true);
  /* 更多 on the one-to-one chat: 免打扰, 查找聊天记录 (switch), 举报, 拉黑 */
  function openMore(S) {
    const c = S.c;
    const items = [{ t: c.muted ? '恢复提醒' : '免打扰', u3cc: 'mute' }];
    if (CAP.search && S.v.msgs.length) items.push({ t: '查找聊天记录', u3cc: 'search' });
    if (c.sys) items.push({ t: '隐藏会话', dialog: { title: '隐藏这个会话？', msg: '有新消息时会重新出现。', ok: '隐藏', then: { chanact: 'hideConv', chanarg: c.id } } });
    else {
      items.push({ t: '举报', push: 'report' });
      items.push(S.state === 'blocked' ? { t: '解除拉黑', u3cc: 'unblock' } : { t: '拉黑', destructive: true, dialog: { title: '拉黑' + (S.v.name || c.name) + '？', msg: '拉黑后对方不能再给你发消息。', ok: '拉黑', danger: true, then: { state: 'blocked' } } });
    }
    P.openActionSheet({ items });
  }
  const sheets = {
    u3ccSend: () => { const S = live(); const g = S && S.group; return (`<h4>发送</h4><div style="display:grid;grid-template-columns:repeat(${g ? 4 : 3},1fr);gap:10px;padding:4px 16px 20px">${tile('photo', 'photo', '图片')}${tile('place', 'pin', '位置')}${tile('route', 'route', '路线')}${g ? tile('poll', 'poll', '投票') : ''}</div>`); },
    u3ccPhotos: () => `<h4>图片</h4><div style="display:grid;grid-template-columns:repeat(3,1fr);gap:4px;padding:0 12px 16px">${PICS.map((n, i) => `<button data-u3cc="sendPhoto" data-u3ca="${n}" aria-label="发送第 ${i + 1} 张" style="border:0;padding:0;background:none;cursor:pointer;aspect-ratio:1;border-radius:8px;overflow:hidden"><img src="${A(n)}" alt="" style="width:100%;height:100%;object-fit:cover"></button>`).join('')}</div>`,
    u3ccPlaces: () => `<h4>位置</h4><div class="searchf" style="margin-bottom:10px">${P.icon('search', 16)}<input placeholder="搜索地点" aria-label="搜索地点" data-chan-filter=".u3cc-row"></div><div class="group">${PLACES.map(([n, a]) => `<div class="cell u3cc-row" data-u3cc="sendPlace" data-u3ca="${esc(n + '|' + a)}" role="button"><div class="tx"><b>${n}</b><span>${a}</span></div></div>`).join('')}</div><div class="state-box" data-chan-none hidden style="margin:10px 16px;padding:20px"><b style="font-size:15px">没有找到地点</b></div>`,
    u3ccRoutes: () => {
      const S = live(); const mode = S && S.routeMode;
      const head = `<h4>路线</h4><div class="searchf" style="margin-bottom:10px">${P.icon('search', 16)}<input placeholder="搜索路线" aria-label="搜索路线" data-chan-filter=".u3cc-row"></div>`;
      if (mode === 'loading') return head + ui.skeleton('list');
      if (mode === 'error') return head + `<div style="text-align:center;padding:30px 16px;color:#8e8e93">路线没有加载<div style="margin-top:12px"><button class="btn secondary small" data-u3cc="routeRetry">重试</button></div></div>`;
      return head + `<div class="group">${P.data.topics.map((tp) => `<div class="cell u3cc-row" data-u3cc="sendRoute" data-u3ca="${tp.id}" role="button" style="min-height:64px"><img src="${tp.img}" alt="" style="width:44px;height:44px;border-radius:10px;object-fit:cover;margin-right:12px"><div class="tx"><b>${esc(tp.title)}</b><span>${(3 + tp.price / 20).toFixed(1)} km · ${4 + (tp.price % 4)} 个点</span></div></div>`).join('')}</div><div class="state-box" data-chan-none hidden style="margin:10px 16px;padding:20px"><b style="font-size:15px">没有找到路线</b></div>`;
    },
    u3ccPoll: () => `<div style="display:flex;align-items:center;justify-content:space-between;padding:6px 16px 0"><button class="u3-c" data-close aria-label="取消" style="${GLASS}width:36px;height:36px">${icS('x', 18)}</button><b style="font-size:17px;font-weight:600">投票</b><button data-u3cc="pollSend" aria-label="发送投票" style="${GLASS}width:44px;height:44px;background:#fff;color:#000">${icS('up', 22)}</button></div>
      <textarea data-u3-q rows="1" maxlength="200" placeholder="问题" aria-label="问题，最多 200 字" style="display:block;width:calc(100% - 40px);margin:20px 20px 6px;border:0;outline:0;background:none;color:#fff;font:inherit;font-size:24px;font-weight:700;line-height:1.3;resize:none;padding:0;caret-color:#fff"></textarea>
      <div data-u3-opts>${optRow(1)}${optRow(2)}</div>
      <button data-u3cc="pollAdd" style="display:flex;align-items:center;gap:10px;width:calc(100% - 32px);margin:8px 16px 0;height:50px;border-radius:16px;border:0;background:none;box-shadow:inset 0 0 0 1px #48484a;color:#aeaeb2;font:inherit;font-size:16px;padding:0 16px;cursor:pointer">${icS('plus', 18)}加一个选项</button>
      <div style="padding:24px 20px 0;color:#8e8e93;font-size:13px">什么时候截止</div>
      <div role="radiogroup" aria-label="什么时候截止" style="display:flex;gap:8px;padding:10px 16px 0;overflow-x:auto;scrollbar-width:none">${DL_CHIPS().map(([k, t], n) => `<button role="radio" aria-checked="${n === 0}" data-u3cc="pollDl" data-u3ca="${k}" style="${CHIP}${n === 0 ? CHIP_ON : ''}">${t}</button>`).join('')}</div>
      <input type="datetime-local" data-u3-dl aria-label="选截止时间" tabindex="-1" style="position:absolute;width:1px;height:1px;opacity:0;pointer-events:none;left:50%;bottom:40px">
      <div style="height:28px"></div>`,
    u3ccSearch: () => { const S = live(); const rows = S ? S.v.msgs.filter((m) => m.kind === 'text' && !['sys', 'recalled'].includes(m.kind)) : []; return `<h4>查找聊天记录</h4><div class="searchf" style="margin-bottom:10px">${P.icon('search', 16)}<input placeholder="搜索" aria-label="搜索聊天记录" data-chan-filter=".u3cc-row"></div><div class="group">${rows.map((m) => `<div class="cell u3cc-row" data-u3cc="jumpTo" data-u3ca="${m.id}" role="button"><div class="tx"><b>${esc(m.from === ME ? '我' : who(m.from).name)}${m.time ? ' · ' + esc(m.time) : ''}</b><span>${esc(m.text)}</span></div></div>`).join('')}</div><div class="state-box" data-chan-none${rows.length ? ' hidden' : ''} style="margin:10px 16px;padding:20px"><b style="font-size:15px">没有找到相关记录</b></div>`; },
    u3ccMention: () => { const S = live(); const ks = (S && S.v.roster) || []; return `<h4>提醒谁</h4><div class="group">${(S && S.v.admin ? [['所有人', null]] : []).concat(ks.map((k) => [who(k).name, k])).map(([n, k]) => `<div class="cell" data-u3cc="mention" data-u3ca="${esc(n)}" role="button" style="min-height:56px">${k ? avatar(k, 36, ' style="margin-right:12px"').replace('class="u3-av"', 'style="width:36px;height:36px;border-radius:50%;object-fit:cover;margin-right:12px"').replace('class="u3-ini"', 'style="width:36px;height:36px;border-radius:50%;background:#3a3a3c;color:#fff;font-weight:600;display:flex;align-items:center;justify-content:center;margin-right:12px;font-size:15px"') : '<span style="width:36px;height:36px;border-radius:50%;background:#3a3a3c;color:#fff;display:flex;align-items:center;justify-content:center;margin-right:12px;font-weight:600">@</span>'}<div class="tx"><b>${esc(n)}</b></div></div>`).join('')}</div>`; },
    reviewLog: CH.chatSheets.reviewLog,
  };

  /* ---------------- replace the two old pages (same ids, routes and incoming links) ---------------- */
  Object.assign(P.stateNames, { team: '队伍群聊', 'poll-voted': '已投票', menu: '长按菜单', slow: '慢速模式', 'poll-closed': '投票已截止', 'photo-states': '图片状态', cards: '活动和俱乐部卡', jump: '跳到搜索结果', pending: '等对方接受' });
  const without = (arr, x) => arr.filter((s) => s !== x);
  const ccStates = without(P.pages['channel-chat'].states, 'voice').concat(['team', 'poll-voted', 'poll-closed', 'menu', 'slow', 'photo-states', 'cards', 'jump']);
  const imStates = without(P.pages['im-chat'].states, 'voice').concat(['menu', 'pending', 'photo-states', 'cards', 'jump']);
  Object.assign(P.pages['channel-chat'], {
    title: '群聊', large: false, states: ccStates, nav: false, sheets,
    render: (ctx) => render(ctx, true),
    bind: (root, ctx) => bind(root, ctx, true),
  });
  Object.assign(P.pages['im-chat'], {
    title: '聊天', large: false, states: imStates, nav: false, sheets,
    render: (ctx) => render(ctx, false),
    bind: (root, ctx) => bind(root, ctx, false),
  });
  Object.assign(window.__EN || {}, {
    '进入本场': 'Go to the game', '等待网络…': 'Waiting for network…', '只有管理员能发言': 'Only admins can post', '队伍已结束，聊天只读': 'The team has finished. Chat is read-only',
    '发消息…': 'Message…', '回复': 'Reply', '复制': 'Copy', '置顶': 'Pin', '取消置顶': 'Unpin', '编辑': 'Edit', '撤回': 'Unsend', '举报': 'Report',
    '发送': 'Send', '图片': 'Photo', '位置': 'Location', '路线': 'Route', '投票': 'Poll', '这条消息没有发出': "This message wasn't sent", '重新发送': 'Send again',
    '加载更早消息': 'Load earlier messages', '更早消息没有加载': "Earlier messages didn't load", '提醒谁': 'Mention', '所有人': 'Everyone', '已置顶': 'Pinned', '已撤回': 'Unsent',
    '你已被禁言到今天 23:59': "You can't post until 23:59 today", '你已拉黑对方': 'You blocked this person', '还没有消息': 'No messages yet', '打个招呼': 'Say hi',
  });
})(window.Proto);
