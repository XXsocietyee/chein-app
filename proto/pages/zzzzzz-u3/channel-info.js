/* u3 · channel-info (频道信息) with channel-manage (管理), 12-22.
   Spec: handoff/u3/channel-info.md + channel-info.html (proto/u3-spec-1222). Replaces the channel-info page of
   proto/pages/channel/channel-admin.js (same id, area, route, incoming links) and adds the pushed admin page
   channel-manage, which also takes over the old dc-channel-settings rows (慢速模式). */
(function (P) {
  'use strict';
  const { esc } = P;
  const CH = P.chan;
  const ui = P.ui;
  const A = (n) => P.img(n);
  const J = (o) => esc(JSON.stringify(o));

  /* ---------------- icons (kit sprite, line style) ---------------- */
  const SV = {
    belloff: '<path d="M6 16V11a6 6 0 0 1 9-5.2M18 10v6l1.5 2H8"/><path d="M10 20.5a2 2 0 0 0 4 0M4 4l16 16"/>',
    bell: '<path d="M6 16V11a6 6 0 0 1 12 0v5l1.5 2h-15z"/><path d="M10 20.5a2 2 0 0 0 4 0"/>',
    search: '<circle cx="11" cy="11" r="6.5"/><path d="M16 16l4.5 4.5"/>',
    thumb: '<path d="M9 4h6l-1 6 3 3.5H7L10 10z"/><path d="M12 13.5V21"/>',
    people: '<circle cx="9" cy="8.5" r="3.2"/><path d="M3 19c.6-3.5 3-5.2 6-5.2s5.4 1.7 6 5.2"/><path d="M15.5 5.7a3 3 0 0 1 0 5.6M17.5 14.2c2 .6 3.1 2.2 3.5 4.8"/>',
    chev: '<path d="M9 5l7 7-7 7"/>',
    plus: '<path d="M12 5v14M5 12h14"/>',
    check: '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
    more: '<path d="M5 12h.01M12 12h.01M19 12h.01" stroke-width="3.2"/>',
    share: '<path d="M12 15V4M8 7.5L12 3.8l4 3.7"/><path d="M7 11H5.5v9h13v-9H17"/>',
  };
  const ic = (k, s) => `<svg class="u3-i" width="${s || 20}" height="${s || 20}" viewBox="0 0 24 24" aria-hidden="true">${SV[k]}</svg>`;
  P.icons.u3share = P.icons.u3share || SV.share.replace(/<path /g, '<path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" ');

  /* ---------------- sample people (prototype only) ---------------- */
  const PPL = [
    ['u3-lin', '林野', 'member/memoji-1.webp'], ['u3-zhou', '老周', 'member/memoji-3.webp'], ['u3-you', '阿柚', 'member/memoji-2.webp'],
    ['u3-man', '小满', 'member/avatar-default.webp'], ['u3-bei', '北北'], ['u3-xu', '许诺'], ['u3-mo', '墨墨'], ['u3-chen', '陈一'],
    ['u3-xia', '夏夏'], ['u3-fang', '方圆'], ['u3-an', '安安'], ['u3-bai', '白鹭'], ['u3-cheng', '程程'], ['u3-dong', '冬青'],
    ['u3-er', '二木'], ['u3-gao', '高远'], ['u3-he', '何夕'], ['u3-jiang', '江南'], ['u3-ke', '可乐'], ['u3-lu', '鹿鸣'],
    ['u3-mi', '米粒'], ['u3-nan', '南风'],
  ];
  PPL.forEach(([k, name, av]) => {
    if (!CH.people[k]) CH.people[k] = { name, avatar: av ? A(av) : '', color: '#2c2c2e', letter: name[0], level: '外滩夜行俱乐部', city: '上海', bio: '', following: 0, fans: 0, posts: [] };
  });
  const PHOTOS = ['fe-night.jpg', 'gameplay/cover-9914401.jpg', 'shanghai-slice.jpg', 'gameplay/xm-sh.jpg', 'gameplay/cover-9913601.jpg',
    'gameplay/cover-9914301.jpg', 'gameplay/cover-9915101.jpg', 'midlife-day.jpg', 'treasure-hunter.jpg'].map(A);
  const ROSTER = PPL.map((x) => x[0]).slice(0, 10).concat(['me']).concat(PPL.map((x) => x[0]).slice(10));

  /* one record per channel; the drawn group is c1 */
  CH.u3ci = CH.u3ci || {};
  const rec = (params) => {
    const c = CH.conv(params, 'channel');
    if (!CH.u3ci[c.id]) {
      const drawn = c.id === 'c1';
      const club = (P.data.clubs || []).find((x) => x.id === c.club);
      CH.u3ci[c.id] = drawn ? {
        id: c.id, name: '外滩夜行', club: 'c1', clubName: '外滩夜行俱乐部', hub: A('club_apply_hero.jpg'), roster: ROSTER.slice(), count: 23,
        notice: '19:30 老码头集合，穿好走的鞋。下雨改到周日。', photos: 48, owner: 'u3-zhou', admins: ['u3-zhou', 'u3-lin'],
        notify: 'all', pinned: false, slow: 2, adminOnly: !!c.readonly, approve: true, requests: 2,
      } : {
        id: c.id, name: c.name, club: c.club || '', clubName: club ? club.name : '', hub: '', letter: c.letter || c.name[0], roster: (c.members || []).slice(), count: (c.members || []).length,
        notice: c.notice || '', photos: (c.msgs || []).filter((m) => m.type === 'image').length, owner: c.role === 'owner' ? 'me' : ((c.members || []).find((k) => k !== 'me') || 'me'), admins: [c.role === 'owner' ? 'me' : ((c.members || []).find((k) => k !== 'me') || 'me')],
        notify: c.muted ? 'off' : 'all', pinned: !!c.pinned, slow: 0, adminOnly: !!c.readonly, approve: false, requests: 0,
      };
    }
    return CH.u3ci[c.id];
  };
  const SMALL = { roster: ['u3-zhou', 'u3-lin', 'me'], count: 3, photos: 6 };
  // a team's own chat: leaving the chat is not leaving the team, so there is no 退出群聊 and no 管理 here; both live on team-detail
  const TEAM = { team: true, name: '外滩夜行 2 队', club: '', clubName: '', notice: '' };
  const view = (ctx) => {
    const r = rec(ctx.params);
    if (ctx.state === 'team') return Object.assign({}, r, SMALL, TEAM, { admins: ['u3-zhou'] });
    return ctx.state === 'small-group' ? Object.assign({}, r, SMALL, { admins: r.admins.filter((k) => SMALL.roster.includes(k)) }) : r;
  };
  const roleOf = (ctx, r) => {
    if (r.team) return 'member';
    if (ctx.state === 'owner') return 'owner';
    if (ctx.state === 'admin') return 'admin';
    if (ctx.state === 'normal' || ctx.state === 'small-group') {
      if (r.owner === 'me') return 'owner';
      return r.admins.includes('me') ? 'admin' : 'member';
    }
    return 'member';
  };
  const who = (k) => (k === 'me' ? { name: P.data.me.name, avatar: P.data.me.avatar } : CH.person(k));
  const face = (k, s, extra) => {
    const p = who(k);
    const fs = Math.round(s * 0.39);
    return p.avatar ? `<img class="u3-av" src="${p.avatar}" alt="" style="width:${s}px;height:${s}px${extra || ''}">`
      : `<span class="u3-av u3-ini" style="width:${s}px;height:${s}px;font-size:${fs}px${extra || ''}">${esc((p.letter || p.name || '?').slice(0, 1))}</span>`;
  };
  const NOTIFY = { all: '全部', mention: '只在 @ 我时', off: '关闭' };

  /* ---------------- the cluster: fixed slots from the drawing (320 pt board), by size ---------------- */
  // [x, y, size] on the 320-wide drawing; hub centre is (160, 132). Order = recency rank (most recent = largest).
  const SLOTS = [[236, 142, 66], [34, 52, 62], [222, 40, 58], [18, 152, 54], [74, 206, 46], [92, 14, 44], [190, 212, 42], [178, 8, 38], [6, 112, 32], [290, 112, 30]];
  // small groups: hand-picked slots so the faces sit around the photo, never bunched on one side; six and up fill in order
  const FEW = { 1: [0], 2: [0, 1], 3: [0, 1, 4], 4: [0, 1, 2, 4], 5: [0, 1, 2, 3, 6] };
  const cluster = (r) => {
    const people = r.roster.slice(0, 10);
    const slots = FEW[people.length] || SLOTS.map((_, i) => i);
    const hub = r.hub ? `<img class="hub" src="${r.hub}" alt="">` : `<span class="hub u3-ini">${esc(r.letter || r.name[0])}</span>`;
    const label = `成员，${r.count} 人`;
    return `<div class="u3-orb u3-hero" role="group" aria-label="${esc(label)}" data-u3-orb>${hub}${people.map((k, n) => {
      const [x, y, s] = SLOTS[slots[n]];
      const dx = ((x + s / 2 - 160) * 1.16).toFixed(1); // spread to the 402 pt screen, same proportions
      const dur = (6 + ((n * 7) % 6) * 0.5).toFixed(1); const del = (-(n * 1.37) % 8.5).toFixed(2);
      return `<button class="f" style="left:calc(50% + ${dx}px - ${s / 2}px);top:${y}px;--d:${dur}s;--dl:${del}s;--i:${n}" data-chanact="u3ciProfile" data-chanarg='${J(k)}' aria-label="${esc(who(k).name)}"><i>${face(k, s)}</i></button>`;
    }).join('')}</div>
    <div class="u3-strip-ax" role="group" aria-label="${esc(label)}">${people.map((k) => `<button data-chanact="u3ciProfile" data-chanarg='${J(k)}' aria-label="${esc(who(k).name)}">${face(k, 56)}</button>`).join('')}</div>`;
  };

  /* ---------------- channel-info ---------------- */
  const CSS = `
  /* u3 look: black, white and grey only (overrides the shared 12-19 palette for these two pages and their pop-ups) */
  #phone #stack .screen.screen:is([data-page="channel-info"],[data-page="channel-manage"]):not(.u3-none){--bg:#000;--surface:#000;--surface2:#1c1c1e;--elev:#1c1c1e;--raised:#2c2c2e;--strong:#3a3a3c;--ink:#fff;--ink2:#8e8e93;--ink3:#8e8e93;--ph:#8e8e93;--line:#38383a;--link:#fff;--accent:#fff;--red:#ff6961;--glass:rgba(44,44,46,.72);--glass-strong:rgba(28,28,30,.92);--glass-edge:rgba(255,255,255,.14);--r3-card:#1c1c1e;--r3-press:#2c2c2e;--r3-pri-bg:#fff;--r3-pri-fg:#000;--fk-fill:#2c2c2e;--fk-fill-f:#3a3a3c;--fk-pri:#fff;--fk-on-pri:#000;--fk-sec:#2c2c2e;--fk-dis:#2c2c2e;--fk-on-dis:#8e8e93;--fk-sys:rgba(118,118,128,.24);--fk-sys2:rgba(118,118,128,.32);--fk-glass:rgba(44,44,46,.72);--fk-sk1:#1c1c1e;--fk-sk2:#2c2c2e;--fk-clear-x:#2c2c2e;--fk-sheet:#1c1c1e;background:#000;color:#fff;color-scheme:dark}
  #phone.phone:has(#stack > .screen:is([data-page="channel-info"],[data-page="channel-manage"]):not(.under):not(.leave)){--bg:#000;--surface:#000;--surface2:#1c1c1e;--elev:#1c1c1e;--raised:#2c2c2e;--strong:#3a3a3c;--ink:#fff;--ink2:#8e8e93;--ink3:#8e8e93;--ph:#8e8e93;--line:#38383a;--link:#fff;--accent:#fff;--red:#ff6961;--glass:rgba(44,44,46,.72);--glass-strong:rgba(28,28,30,.92);--glass-edge:rgba(255,255,255,.14);--r3-card:#1c1c1e;--r3-press:#2c2c2e;--r3-pri-bg:#fff;--r3-pri-fg:#000;--fk-fill:#2c2c2e;--fk-fill-f:#3a3a3c;--fk-pri:#fff;--fk-on-pri:#000;--fk-sec:#2c2c2e;--fk-dis:#2c2c2e;--fk-on-dis:#8e8e93;--fk-sys:rgba(118,118,128,.24);--fk-sys2:rgba(118,118,128,.32);--fk-glass:rgba(44,44,46,.72);--fk-sk1:#1c1c1e;--fk-sk2:#2c2c2e;--fk-clear-x:#2c2c2e;--fk-sheet:#1c1c1e}
  #phone.phone:has(#stack > .screen:is([data-page="channel-info"],[data-page="channel-manage"]):not(.under):not(.leave)) :is(.sheet,.sheet.tall,.sheet.full){background:#1c1c1e!important;color:#fff}
  #phone.phone:has(#stack > .screen:is([data-page="channel-info"],[data-page="channel-manage"]):not(.under):not(.leave)) .sheet.tall.collapsed>.tall-hd{background:rgba(28,28,30,.92)}
  #phone.phone:has(#stack > .screen:is([data-page="channel-info"],[data-page="channel-manage"]):not(.under):not(.leave)) :is(.sheet,.asheet) .sh-x{background:rgba(118,118,128,.32)!important}
  #phone #stack .screen.screen:is([data-page="channel-info"],[data-page="channel-manage"])>.nav .glass-btn{background:rgba(44,44,46,.72)!important;color:#fff!important;border:0!important;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14)!important}
  #phone #stack .screen.screen:is([data-page="channel-info"],[data-page="channel-manage"]).scrolled>.nav::before{background:linear-gradient(rgba(0,0,0,.78),rgba(0,0,0,.4) 70%,rgba(0,0,0,0))}
  .screen[data-page="channel-info"] .amb,.screen[data-page="channel-manage"] .amb{display:none}
  .screen[data-page="channel-info"] .u3-i,.screen[data-page="channel-manage"] .u3-i,.sheet[data-sheet-name^="u3ci"] .u3-i{stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
  .screen[data-page="channel-info"] .u3-av,.screen[data-page="channel-manage"] .u3-av,.sheet[data-sheet-name^="u3ci"] .u3-av{border-radius:50%;object-fit:cover;flex:0 0 auto;display:block}
  .screen[data-page="channel-info"] .u3-ini,.screen[data-page="channel-manage"] .u3-ini,.sheet[data-sheet-name^="u3ci"] .u3-ini{background:#2c2c2e;color:#fff;font-weight:600;display:flex;align-items:center;justify-content:center}
  .screen[data-page="channel-info"]>.nav{height:92px;padding-top:50px}
  .screen[data-page="channel-info"]>.nav .t{top:50px;line-height:44px}
  .screen[data-page="channel-info"]>.nav .glass-btn{min-width:44px;height:44px;border-radius:22px;padding:0 12px;background:rgba(44,44,46,.72);border:0;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14)}
  .screen[data-page="channel-info"]>.nav .glass-btn.plain{background:rgba(44,44,46,.72)}
  .screen[data-page="channel-manage"]>.nav{height:92px;padding-top:50px}
  .screen[data-page="channel-manage"]>.nav .t{top:50px;line-height:44px}
  .screen[data-page="channel-manage"]>.nav .glass-btn{background:rgba(44,44,46,.72);border:0;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14)}
  .screen[data-page="channel-info"] .u3-orb{position:relative;height:262px;margin-top:-6px}
  .screen[data-page="channel-info"] .u3-orb i{font-style:normal}
  .screen[data-page="channel-info"] .u3-orb .hub{position:absolute;left:50%;top:70px;margin-left:-62px;width:124px;height:124px;border-radius:50%;object-fit:cover;box-shadow:0 0 0 5px #000,0 0 0 6px #3a3a3c;font-size:46px}
  .screen[data-page="channel-info"] .u3-orb .f{position:absolute;padding:0;border:0;background:none;cursor:pointer;border-radius:50%;animation:u3ci-out .6s cubic-bezier(.2,.9,.3,1.18) calc(var(--i) * 30ms) both}
  .screen[data-page="channel-info"] .u3-orb .f i{display:block;animation:u3ci-fl var(--d) ease-in-out var(--dl) infinite}
  .screen[data-page="channel-info"] .u3-orb .f:active i{transform:scale(.92)}
  @keyframes u3ci-fl{0%,100%{transform:translateY(0)}50%{transform:translateY(-6px)}}
  @keyframes u3ci-out{0%{transform:translate(var(--fx,0),var(--fy,0)) scale(.3);opacity:0}100%{transform:none;opacity:1}}
  .screen[data-page="channel-info"] .u3-strip-ax{display:none;gap:10px;overflow-x:auto;padding:8px 16px 4px;scrollbar-width:none}
  .screen[data-page="channel-info"] .u3-strip-ax button{border:0;background:none;padding:0;flex:0 0 auto;cursor:pointer}
  #phone.ts-big .screen[data-page="channel-info"] .u3-orb .f{display:none}
  #phone.ts-big .screen[data-page="channel-info"] .u3-orb{height:150px;margin-top:-20px}
  #phone.ts-big .screen[data-page="channel-info"] .u3-orb .hub{top:10px}
  #phone.ts-big .screen[data-page="channel-info"] .u3-strip-ax{display:flex}
  .reduce-motion .screen[data-page="channel-info"] .u3-orb .f{animation:u3ci-fade .3s ease both}
  .reduce-motion .screen[data-page="channel-info"] .u3-orb .f i{animation:none}
  @keyframes u3ci-fade{from{opacity:0}to{opacity:1}}
  @media (prefers-reduced-motion:reduce){.screen[data-page="channel-info"] .u3-orb .f{animation:u3ci-fade .3s ease both}.screen[data-page="channel-info"] .u3-orb .f i{animation:none}}
  .screen[data-page="channel-info"] .u3-nm{text-align:center;font-size:25px;font-weight:700;letter-spacing:-.01em;padding:0 20px}
  .screen[data-page="channel-info"] .u3-nm small{display:block;font-size:14px;font-weight:400;color:#8e8e93;letter-spacing:0;margin-top:2px}
  .screen[data-page="channel-info"] .u3-nm small button{all:unset;cursor:pointer;color:#8e8e93}
  .screen[data-page="channel-info"] .u3-qa{display:grid;grid-template-columns:repeat(4,1fr);gap:8px;padding:18px 16px 0}
  .screen[data-page="channel-info"] .u3-qa button{all:unset;box-sizing:border-box;cursor:pointer;background:#1c1c1e;border-radius:16px;min-height:62px;padding:8px 2px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;font-size:12px;text-align:center;color:#fff;transition:transform .2s var(--spring),background .2s}
  .screen[data-page="channel-info"] .u3-qa button:active{transform:scale(.96)}
  .screen[data-page="channel-info"] .u3-qa button[aria-pressed="true"]{background:#fff;color:#000}
  .screen[data-page="channel-info"] .u3-g,.screen[data-page="channel-manage"] .u3-g{margin:14px 16px 0;background:#1c1c1e;border-radius:20px;overflow:hidden}
  .screen[data-page="channel-info"] .u3-g .r,.screen[data-page="channel-manage"] .u3-g .r{all:unset;box-sizing:border-box;width:100%;cursor:pointer;display:flex;align-items:center;gap:12px;min-height:50px;padding:8px 16px;font-size:16px;position:relative;color:#fff}
  .screen[data-page="channel-info"] .u3-g .r:active,.screen[data-page="channel-manage"] .u3-g .r:active{background:#2c2c2e}
  .screen[data-page="channel-info"] .u3-g .r+.r:before,.screen[data-page="channel-manage"] .u3-g .r+.r:before{content:"";position:absolute;left:16px;right:0;top:0;height:.5px;background:#38383a}
  .screen[data-page="channel-info"] .u3-g .r em,.screen[data-page="channel-manage"] .u3-g .r em{margin-left:auto;font-style:normal;color:#8e8e93;font-size:15px;display:flex;align-items:center;gap:4px}
  .screen[data-page="channel-info"] .u3-g .r.red,.screen[data-page="channel-manage"] .u3-g .r.red{color:#ff6961}
  .screen[data-page="channel-info"] .u3-g .nt{display:block;padding:12px 16px}
  .screen[data-page="channel-info"] .u3-g .nt b{font-weight:600;display:block}
  .screen[data-page="channel-info"] .u3-g .nt small{display:block;font-size:14.5px;color:#d1d1d6;margin-top:2px;line-height:1.35}
  .screen[data-page="channel-info"] .u3-strip{display:flex;gap:4px;overflow-x:auto;padding:0 16px 14px;scrollbar-width:none}
  .screen[data-page="channel-info"] .u3-strip::-webkit-scrollbar{display:none}
  .screen[data-page="channel-info"] .u3-strip button{all:unset;cursor:pointer;flex:0 0 auto}
  .screen[data-page="channel-info"] .u3-strip img{width:84px;height:84px;object-fit:cover;border-radius:10px;display:block}
  .screen[data-page="channel-info"] .u3-menu-wrap{position:absolute;inset:0;z-index:40;background:rgba(0,0,0,.45);-webkit-backdrop-filter:blur(16px);backdrop-filter:blur(16px);animation:u3ci-fade .2s both}
  .screen[data-page="channel-info"] .u3-menu{position:absolute;width:236px;border-radius:26px;background:rgba(44,44,46,.94);padding:8px 0;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.16),0 20px 50px rgba(0,0,0,.5);animation:u3ci-menu .42s cubic-bezier(.2,.9,.25,1.12) both;transform-origin:20% 0}
  .reduce-motion .screen[data-page="channel-info"] .u3-menu{animation:u3ci-fade .2s both}
  @keyframes u3ci-menu{0%{transform:scale(.4);opacity:0}100%{transform:none;opacity:1}}
  .screen[data-page="channel-info"] .u3-menu b{display:block;font-size:13px;font-weight:400;color:#8e8e93;padding:4px 18px 6px}
  .screen[data-page="channel-info"] .u3-menu button{all:unset;box-sizing:border-box;width:100%;cursor:pointer;display:flex;align-items:center;gap:12px;min-height:44px;padding:0 18px;font-size:16px;color:#fff}
  .screen[data-page="channel-info"] .u3-menu button:active{background:rgba(255,255,255,.08)}
  .screen[data-page="channel-info"] .u3-menu button .ck{width:20px;display:flex}
  .screen[data-page="channel-info"] .u3-sk{background:#1c1c1e;border-radius:12px;animation:u3ci-pulse 1.2s ease-in-out infinite}
  .reduce-motion .screen[data-page="channel-info"] .u3-sk{animation:none}
  @keyframes u3ci-pulse{50%{opacity:.55}}
  .screen[data-page="channel-manage"] .u3-gh{color:#8e8e93;font-size:13.5px;padding:22px 32px 0;margin-bottom:-6px}
  .screen[data-page="channel-manage"] .u3-st{padding:4px 16px 16px}
  .screen[data-page="channel-manage"] .u3-st [data-v]{font-size:16px;padding-top:12px}
  .screen[data-page="channel-manage"] .u3-st .tr{height:6px;border-radius:3px;background:#3a3a3c;position:relative;margin:14px 10px 0;cursor:pointer;touch-action:none}
  .screen[data-page="channel-manage"] .u3-st .tr:after{content:"";position:absolute;left:-10px;right:-10px;top:-19px;bottom:-19px}
  .screen[data-page="channel-manage"] .u3-st .tr i{position:absolute;left:0;top:0;bottom:0;background:#fff;border-radius:3px;transition:width .3s cubic-bezier(.2,.9,.25,1.1)}
  .screen[data-page="channel-manage"] .u3-st .tr u{position:absolute;top:-10px;width:26px;height:26px;margin-left:-13px;border-radius:50%;background:#fff;box-shadow:0 3px 10px rgba(0,0,0,.5);transition:left .3s cubic-bezier(.2,.9,.25,1.1);z-index:1}
  .screen[data-page="channel-manage"] .u3-st .tr.drag i,.screen[data-page="channel-manage"] .u3-st .tr.drag u{transition:none}
  .screen[data-page="channel-manage"] .u3-st .lb{display:flex;justify-content:space-between;font-size:12px;color:#8e8e93;margin-top:16px}
  .screen[data-page="channel-manage"] .u3-st .lb button{all:unset;cursor:pointer;width:36px;text-align:center;white-space:nowrap;padding:6px 0;margin:-6px 0}
  .screen[data-page="channel-manage"] .u3-st .lb button.on{color:#fff;font-weight:600}
  .screen[data-page="channel-manage"] .u3-tg{all:unset;margin-left:auto;width:50px;height:30px;border-radius:15px;background:#3a3a3c;position:relative;flex:0 0 auto;cursor:pointer;transition:background .25s}
  .screen[data-page="channel-manage"] .u3-tg:after{content:"";position:absolute;left:2px;top:2px;width:26px;height:26px;border-radius:50%;background:#fff;transition:transform .3s cubic-bezier(.2,.9,.25,1.1)}
  .screen[data-page="channel-manage"] .u3-tg[aria-checked="true"]{background:#fff}
  .screen[data-page="channel-manage"] .u3-tg[aria-checked="true"]:after{transform:translateX(20px);background:#000}
  .screen[data-page="channel-manage"] .u3-n{min-width:20px;height:20px;border-radius:10px;background:#fff;color:#000;font-size:12px;font-weight:600;display:inline-flex;align-items:center;justify-content:center;padding:0 6px}
  .screen[data-page="channel-manage"] .u3-c{width:34px;height:34px;border-radius:50%;background:#3a3a3c;display:flex;align-items:center;justify-content:center;color:#fff;flex:0 0 auto}
  .screen[data-page="channel-manage"] .u3-g .r.add{color:#aeaeb2}
  .sheet[data-sheet-name^="u3ci"] .u3-ml{padding:4px 0 24px}
  .sheet[data-sheet-name^="u3ci"] .u3-mr{display:flex;align-items:center;gap:12px;padding:8px 16px;min-height:56px;cursor:pointer;-webkit-user-select:none;user-select:none;-webkit-touch-callout:none}
  .sheet[data-sheet-name^="u3ci"] .u3-mr:active{background:rgba(255,255,255,.05)}
  .sheet[data-sheet-name^="u3ci"] .u3-mr .tx{flex:1;min-width:0;display:flex;flex-direction:column}
  .sheet[data-sheet-name^="u3ci"] .u3-mr .tx b{font-size:16px;font-weight:500}
  .sheet[data-sheet-name^="u3ci"] .u3-mr .tx span{font-size:13px;color:#8e8e93}
  .sheet[data-sheet-name^="u3ci"] .u3-mr .mo{all:unset;cursor:pointer;width:44px;height:44px;display:flex;align-items:center;justify-content:center;color:#8e8e93;margin-right:-10px}
  .sheet[data-sheet-name^="u3ci"] .u3-mr .ad{all:unset;cursor:pointer;height:32px;border-radius:16px;padding:0 14px;font-size:13.5px;font-weight:600;background:#fff;color:#000;display:flex;align-items:center}
  .sheet[data-sheet-name^="u3ci"] .u3-mr .ad[disabled]{background:#3a3a3c;color:#8e8e93}
  .sheet[data-sheet-name^="u3ci"] .u3-pg{display:grid;grid-template-columns:repeat(3,1fr);gap:3px;padding:6px 16px 24px}
  .sheet[data-sheet-name^="u3ci"] .u3-pg button{all:unset;cursor:pointer;aspect-ratio:1;border-radius:8px;overflow:hidden}
  .sheet[data-sheet-name^="u3ci"] .u3-pg img{width:100%;height:100%;object-fit:cover;display:block}
  .sheet[data-sheet-name^="u3ci"] .u3-none{text-align:center;color:#8e8e93;padding:28px 16px;font-size:15px}
  .sheet[data-sheet-name^="u3ci"] .u3-hrow{display:flex;gap:12px;align-items:center;padding:10px 16px;cursor:pointer}
  .sheet[data-sheet-name^="u3ci"] .u3-hrow img{width:52px;height:52px;border-radius:10px;object-fit:cover}
  .sheet[data-sheet-name^="u3ci"] .u3-hrow .tx{flex:1;min-width:0}
  .sheet[data-sheet-name^="u3ci"] .u3-hrow b{display:block;font-size:15px;font-weight:600}
  .sheet[data-sheet-name^="u3ci"] .u3-hrow span{display:block;color:#aeaeb2;font-size:14px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
  `;
  { const st = document.createElement('style'); st.id = 'u3-channel-info'; st.textContent = CSS; document.head.appendChild(st); }

  const skeleton = () => `<div aria-busy="true" aria-label="正在加载"><div style="height:262px;margin-top:-6px;position:relative"><span class="u3-sk" style="position:absolute;left:50%;top:70px;margin-left:-62px;width:124px;height:124px;border-radius:50%"></span>${SLOTS.slice(0, 6).map(([x, y, s]) => `<span class="u3-sk" style="position:absolute;left:calc(50% + ${((x + s / 2 - 160) * 1.16).toFixed(1)}px - ${s / 2}px);top:${y}px;width:${s}px;height:${s}px;border-radius:50%"></span>`).join('')}</div>
    <div class="u3-sk" style="width:120px;height:26px;margin:0 auto"></div><div class="u3-sk" style="width:170px;height:14px;margin:8px auto 0"></div>
    <div class="u3-qa">${[0, 1, 2, 3].map(() => '<span class="u3-sk" style="height:62px;border-radius:16px"></span>').join('')}</div>
    <div class="u3-sk" style="margin:14px 16px 0;height:74px;border-radius:20px"></div><div class="u3-sk" style="margin:14px 16px 0;height:148px;border-radius:20px"></div></div>`;

  const info = P.pages['channel-info'];
  Object.assign(info, {
    states: ['normal', 'admin', 'owner', 'small-group', 'team', 'loading', 'error', 'no-permission', 'signed-out'],
    large: false,
    nav: (ctx) => {
      const ok = !['loading', 'error', 'no-permission', 'signed-out'].includes(ctx.state);
      const r = ok ? view(ctx) : null;
      const role = r ? roleOf(ctx, r) : 'member';
      return {
        title: '', clear: true,
        right: ok ? (role !== 'member' ? [{ text: '管理', label: '管理', on: { push: 'channel-manage', params: JSON.stringify({ id: r.id }), pstate: role === 'owner' ? 'owner' : 'normal' } }] : [])
          .concat(r.team ? [] : [{ icon: 'u3share', label: '分享', on: { sheet: 'share' } }]) : [], // a team's chat has no public link
      };
    },
    sheets: {
      u3ciMembers: (ctx) => {
        const r = view(ctx); const role = roleOf(ctx, r);
        return { tall: true, title: `成员 · ${r.count}`, html: `<div class="searchf" style="margin:0 16px 8px">${P.icon('search', 16)}<input type="search" placeholder="搜索成员" aria-label="搜索成员" data-u3-q></div>
          <div class="u3-ml" data-u3-list>${r.roster.map((k) => memberRow(r, k, role)).join('')}<div class="u3-none" data-u3-none hidden>没有找到这个人</div></div>` };
      },
      u3ciSearch: (ctx) => {
        const r = view(ctx);
        return { tall: true, title: '搜索', html: `<div class="searchf" style="margin:0 16px 8px">${P.icon('search', 16)}<input type="search" placeholder="搜索聊天记录" aria-label="搜索聊天记录" data-u3-hq></div>
          <div style="padding:0 16px 8px">${ui.seg(['全部', '图片', '位置', '路线'], 0)}</div><div data-u3-hist>${histRows(r, 0, '')}</div>` };
      },
      u3ciPhotos: (ctx) => {
        const r = view(ctx);
        const n = Math.min(r.photos, 24);
        return { tall: true, title: `照片 · ${r.photos}`, html: n ? `<div class="u3-pg">${Array.from({ length: n }, (_, i) => `<button data-chanact="u3ciPhoto" data-chanarg='${J(i)}' aria-label="照片 ${i + 1}"><img src="${PHOTOS[i % PHOTOS.length]}" alt="" loading="lazy"></button>`).join('')}</div>` : '<div class="u3-none">还没有照片</div>' };
      },
      u3ciNotice: (ctx) => {
        const r = view(ctx);
        return { medium: true, html: `<h4>公告</h4><div class="pad gap12"><div style="font-size:16px;line-height:1.55">${esc(r.notice)}</div><button class="btn secondary" data-close>好</button></div>` };
      },
    },
    render: (ctx) => {
      const { state } = ctx;
      if (state === 'loading') return skeleton();
      if (state === 'error') return ui.error({ title: '没能打开群资料', detail: '网络开小差了，稍后再试' });
      if (state === 'no-permission') return ui.noPermission({ title: '你已不在这个群', detail: '被移出或群已解散' });
      if (state === 'signed-out') return ui.signedOut({ title: '登录后查看', detail: '登录后查看群资料和成员' });
      const r = view(ctx); const role = roleOf(ctx, r);
      CH.u3ciCur = r.id; CH.u3ciCtx = { state: ctx.state, params: ctx.params };
      const ps = { id: r.id };
      const muted = r.notify !== 'all';
      const sub = r.team ? `${r.count} 人 · 队伍` : r.clubName ? `${r.count} 人 · <button data-push="club-detail" data-params='${J({ id: r.club })}'>${esc(r.clubName)}</button>` : `${r.count} 人`;
      return `${cluster(r)}
        <div class="u3-nm"><span data-hero-title>${esc(r.name)}</span><small>${sub}</small></div>
        <div class="u3-qa">
          <button data-chanact="u3ciMuteMenu" data-chanarg='${J(ps)}' aria-pressed="${muted}" aria-haspopup="menu" aria-label="静音，${NOTIFY[r.notify]}" data-u3-mute>${ic(r.notify === 'mention' ? 'bell' : 'belloff', 20)}<span>${r.notify === 'off' ? '已静音' : r.notify === 'mention' ? '只在 @ 我时' : '静音'}</span></button>
          <button data-sheet="u3ciSearch">${ic('search', 20)}<span>搜索</span></button>
          <button data-chanact="u3ciPin" data-chanarg='${J(ps)}' aria-pressed="${r.pinned}">${ic('thumb', 20)}<span>${r.pinned ? '已置顶' : '置顶'}</span></button>
          <button data-sheet="u3ciMembers">${ic('people', 20)}<span>成员</span></button>
        </div>
        ${r.team ? `<div class="u3-g"><button class="r" data-push="team-detail">队伍详情<em>${ic('chev', 14)}</em></button></div>` : ''}
        ${r.notice ? `<div class="u3-g"><button class="r nt" data-sheet="u3ciNotice"><b>公告</b><small>${esc(r.notice)}</small></button></div>` : ''}
        <div class="u3-g"><button class="r" data-sheet="u3ciPhotos">照片<em>${r.photos} ${ic('chev', 14)}</em></button>${r.photos ? `<div class="u3-strip">${PHOTOS.slice(0, Math.min(r.photos, 6)).map((src, i) => `<button data-sheet="u3ciPhotos" aria-label="照片 ${i + 1}"><img src="${src}" alt=""></button>`).join('')}</div>` : ''}</div>
        <div class="u3-g"><button class="r red" data-push="report">举报</button>${role === 'owner' || r.team ? '' : `<button class="r red" data-chanact="u3ciLeave" data-chanarg='${J(ps)}'>退出群聊</button>`}</div>
        <div style="height:40px"></div>`;
    },
    bind: (root, ctx) => {
      const orb = root.querySelector('[data-u3-orb]');
      if (orb) {
        // spread out from the picture: each person starts at the hub centre
        const hub = orb.querySelector('.hub'); const hr = hub.getBoundingClientRect();
        orb.querySelectorAll('.f').forEach((f) => { const b = f.getBoundingClientRect(); f.style.setProperty('--fx', (hr.left + hr.width / 2 - b.left - b.width / 2) + 'px'); f.style.setProperty('--fy', (hr.top + hr.height / 2 - b.top - b.height / 2) + 'px'); });
      }
    },
  });
  const memberRow = (r, k, role) => {
    const p = who(k);
    const tag = k === r.owner ? (r.team ? '队长' : '群主') : r.admins.includes(k) ? '管理员' : '';
    const canManage = role !== 'member' && k !== 'me' && k !== r.owner && !(role === 'admin' && r.admins.includes(k));
    return `<div class="u3-mr" data-name="${esc(p.name)}" data-u3-k="${esc(k)}" ${k === 'me' ? 'data-tab="me"' : `data-chanact="profile" data-chanarg='${J(k)}'`} role="button" tabindex="0">${face(k, 40)}<div class="tx"><b>${esc(p.name)}${k === 'me' ? '（我）' : ''}</b>${tag ? `<span>${tag}</span>` : ''}</div>${canManage ? `<button class="mo" aria-label="管理 ${esc(p.name)}" data-chanact="u3ciMemberMenu" data-chanarg='${J({ id: r.id, k })}'>${ic('more', 20)}</button>` : ''}</div>`;
  };
  const HIST = [
    { t: 'text', who: 'u3-zhou', text: '19:30 老码头集合，穿好走的鞋。' },
    { t: 'image', who: 'u3-you', img: PHOTOS[0], text: '[图片]' },
    { t: 'location', who: 'u3-zhou', text: '[位置] 老码头 · 中山南路 505 号' },
    { t: 'route', who: 'u3-lin', text: '[路线] 外滩夜行 · 6 站' },
    { t: 'text', who: 'u3-lin', text: '下雨的话改到周日，大家看群公告。' },
    { t: 'image', who: 'u3-man', img: PHOTOS[2], text: '[图片]' },
  ];
  const histRows = (r, f, q) => {
    const types = [null, 'image', 'location', 'route'];
    const list = HIST.filter((m) => (!types[f] || m.t === types[f]) && (!q || (m.text + who(m.who).name).includes(q)));
    if (!list.length) return '<div class="u3-none">没有找到相关记录</div>';
    return list.map((m) => `<div class="u3-hrow" data-chanact="u3ciJump" role="button">${m.img ? `<img src="${m.img}" alt="">` : face(m.who, 40)}<div class="tx"><b>${esc(who(m.who).name)}</b><span>${esc(m.text)}</span></div></div>`).join('');
  };

  /* sheet behaviour (search filters, long press) — sheets are rendered outside the screen */
  const sheetEl = document.getElementById('sheet');
  sheetEl.addEventListener('input', (e) => {
    const q = e.target.closest('[data-u3-q]');
    if (q) {
      const v = q.value.trim(); let n = 0;
      sheetEl.querySelectorAll('[data-u3-list] .u3-mr').forEach((row) => { const hit = !v || row.dataset.name.includes(v); row.hidden = !hit; if (hit) n++; });
      const none = sheetEl.querySelector('[data-u3-none]'); if (none) none.hidden = n > 0;
    }
    const hq = e.target.closest('[data-u3-hq]');
    if (hq) paintHist();
  });
  const paintHist = () => {
    const box = sheetEl.querySelector('[data-u3-hist]'); if (!box) return;
    const sel = sheetEl.querySelector('[data-seg] button.sel'); const f = sel ? +sel.dataset.p : 0;
    const q = (sheetEl.querySelector('[data-u3-hq]') || {}).value || '';
    const r = CH.u3ci[CH.u3ciCur] || rec({});
    box.innerHTML = histRows(r, f, q.trim());
  };
  sheetEl.addEventListener('click', (e) => { if (e.target.closest('[data-u3-hist]') === null && e.target.closest('[data-seg] button') && sheetEl.dataset.sheetName === 'u3ciSearch') setTimeout(paintHist, 0); });
  // long press on a member (admins): the same menu as the ⋯ button
  let lp = null;
  sheetEl.addEventListener('pointerdown', (e) => {
    const row = e.target.closest('.u3-mr[data-u3-k]'); if (!row || e.target.closest('button')) return;
    const mo = row.querySelector('.mo'); if (!mo) return;
    lp = setTimeout(() => { lp = 'fired'; P.haptic && P.haptic('medium'); CH.suppress = true; CH.acts.u3ciMemberMenu(JSON.parse(mo.dataset.chanarg), mo, CH.top(), true); setTimeout(() => { CH.suppress = false; }, 600); }, 480);
  });
  ['pointerup', 'pointercancel', 'pointerleave'].forEach((ev) => sheetEl.addEventListener(ev, () => { if (lp && lp !== 'fired') clearTimeout(lp); lp = null; }));
  sheetEl.addEventListener('contextmenu', (e) => { if (e.target.closest('.u3-mr[data-u3-k]')) e.preventDefault(); });

  const repaint = () => P.nav.setState(CH.curState());

  /* ---------------- actions ---------------- */
  CH.acts.u3ciMuteMenu = (a, el, top) => {
    const r = CH.u3ci[a.id]; if (!r) return;
    const wrap = document.createElement('div'); wrap.className = 'u3-menu-wrap'; wrap.setAttribute('role', 'presentation');
    const y = el.offsetTop + el.offsetHeight + 8; const x = Math.max(16, el.offsetLeft);
    wrap.innerHTML = `<div class="u3-menu" role="menu" aria-label="通知" style="top:${y}px;left:${x}px"><b>通知</b>${Object.keys(NOTIFY).map((k) => `<button role="menuitemradio" aria-checked="${r.notify === k}" data-k="${k}"><span class="ck">${r.notify === k ? ic('check', 18) : ''}</span>${NOTIFY[k]}</button>`).join('')}</div>`;
    const scroller = el.closest('.screen');
    wrap.style.top = scroller.scrollTop + 'px'; wrap.style.height = scroller.clientHeight + 'px'; wrap.style.bottom = 'auto';
    wrap.querySelector('.u3-menu').style.top = (y - scroller.scrollTop) + 'px';
    scroller.appendChild(wrap); scroller.style.overflowY = 'hidden';
    const close = () => { wrap.remove(); scroller.style.overflowY = ''; };
    wrap.addEventListener('click', (e) => {
      e.stopPropagation();
      const b = e.target.closest('button[data-k]');
      if (b) {
        r.notify = b.dataset.k; P.haptic && P.haptic('selection');
        const c = CH.convs[a.id]; if (c) { c.muted = r.notify !== 'all'; CH.syncBadges(); }
        close(); repaint();
        P.toast({ all: '全部消息都会通知你', mention: '只在有人 @ 你时通知', off: '已静音' }[r.notify]);
        return;
      }
      close();
    });
    setTimeout(() => { const f = wrap.querySelector('button[aria-checked="true"]'); if (f) f.focus(); }, 50);
  };
  CH.acts.u3ciProfile = (k) => { if (k === 'me') P.nav.switchTab('me'); else P.nav.push('friend-profile', { id: k }); };
  CH.acts.u3ciPin = (a) => { const r = CH.u3ci[a.id]; r.pinned = !r.pinned; const c = CH.convs[a.id]; if (c) c.pinned = r.pinned; P.haptic && P.haptic('selection'); repaint(); P.toast(r.pinned ? '已置顶' : '已取消置顶'); };
  CH.acts.u3ciLeave = (a) => { const r = CH.u3ci[a.id]; P.openDialog({ title: `退出「${r.name}」？`, msg: '退出后不再收到这个群的消息。', ok: '退出', danger: true, then: { chanact: 'u3ciLeft', chanarg: JSON.stringify(a.id) } }); };
  CH.acts.u3ciLeft = (id) => { const c = CH.convs[id]; if (c) c.left = true; P.toast(`已退出「${(CH.u3ci[id] || {}).name || ''}」`); P.nav.switchTab('channel'); };
  CH.acts.u3ciDissolve = (a) => { const r = CH.u3ci[a.id]; P.openDialog({ title: `解散「${r.name}」？`, msg: '所有成员都会被移出，聊天记录不能恢复。', ok: '解散', danger: true, then: { chanact: 'u3ciDissolved', chanarg: JSON.stringify(a.id) } }); };
  CH.acts.u3ciDissolved = (id) => { const c = CH.convs[id]; if (c) c.left = true; P.toast(`已解散「${(CH.u3ci[id] || {}).name || ''}」`); P.nav.switchTab('channel'); };
  CH.acts.u3ciMemberMenu = (a, el, top, inOv) => {
    const r = CH.u3ci[a.id]; const p = who(a.k);
    const adm = r.admins.includes(a.k);
    CH.later(inOv, () => P.openActionSheet({ title: p.name, items: [
      { t: '查看资料', chanact: 'profile', chanarg: JSON.stringify(a.k) },
      { t: '发消息', push: 'im-chat', params: JSON.stringify({ peer: a.k }) },
      adm ? { t: '取消管理员', chanact: 'u3ciUnAdmin', chanarg: JSON.stringify(a) } : { t: '设为管理员', chanact: 'u3ciAddAdmin', chanarg: JSON.stringify(a) },
      { t: '移出', destructive: true, dialog: { title: `把 ${p.name} 移出群？`, ok: '移出', danger: true, then: { chanact: 'u3ciRemove', chanarg: JSON.stringify(a) } } },
    ] }));
  };
  CH.acts.u3ciAddAdmin = (a, el) => {
    const r = CH.u3ci[a.id]; if (!r.admins.includes(a.k)) r.admins.push(a.k);
    if (el && el.classList.contains('ad')) { el.disabled = true; el.textContent = '已是管理员'; }
    P.toast(`${who(a.k).name} 已是管理员`); repaintUnder();
  };
  CH.acts.u3ciUnAdmin = (a) => { const r = CH.u3ci[a.id]; r.admins = r.admins.filter((k) => k !== a.k); P.toast(`已取消 ${who(a.k).name} 的管理员`); repaintUnder(); };
  CH.acts.u3ciRemove = (a) => { const r = CH.u3ci[a.id]; r.roster = r.roster.filter((k) => k !== a.k); r.admins = r.admins.filter((k) => k !== a.k); r.count = Math.max(1, r.count - 1); P.toast(`已把 ${who(a.k).name} 移出`); repaint(); };
  /* the info page under 管理 shows the same record: refresh it in place so Back lands on current data */
  const refreshInfo = () => {
    const el = document.querySelector('#stack .screen[data-page="channel-info"]'); const c = CH.u3ciCtx;
    if (!el || !c) return;
    const body = info.render(Object.assign({ P, ui, data: P.data, icon: P.icon, esc }, c));
    [...el.children].forEach((n) => { if (!n.classList.contains('nav') && !n.classList.contains('amb')) n.remove(); });
    el.insertAdjacentHTML('beforeend', body);
    el.querySelectorAll('.u3-orb .f').forEach((f) => { f.style.animation = 'none'; });
  };
  const repaintUnder = () => { const t = CH.top(); if (t && t.dataset.page === 'channel-manage') { repaint(); refreshInfo(); } };
  CH.acts.u3ciPhoto = () => { P.closeOverlays(); P.nav.pop(); setTimeout(() => P.toast('已定位到这张照片'), 460); };
  CH.acts.u3ciJump = () => { P.closeOverlays(); P.nav.pop(); setTimeout(() => P.toast('已定位到这条消息'), 460); };

  /* ---------------- channel-manage (管理, admins only) ---------------- */
  const STOPS = ['关', '10 秒', '30 秒', '1 分', '5 分'];
  const slowLine = (n) => (n ? `每人每 ${STOPS[n]}发一条` : '大家可以随时发');
  P.page({
    id: 'channel-manage', title: '管理', area: '频道与消息', route: null, large: false,
    states: ['normal', 'owner', 'loading', 'error', 'no-permission'],
    nav: { title: '管理' },
    sheets: {
      u3ciPick: (ctx) => {
        const r = view(ctx);
        return { tall: true, title: '添加管理员', html: `<div class="searchf" style="margin:0 16px 8px">${P.icon('search', 16)}<input type="search" placeholder="搜索成员" aria-label="搜索成员" data-u3-q></div>
          <div class="u3-ml" data-u3-list>${r.roster.filter((k) => k !== 'me').map((k) => { const adm = r.admins.includes(k); return `<div class="u3-mr" data-name="${esc(who(k).name)}">${face(k, 40)}<div class="tx"><b>${esc(who(k).name)}</b></div><button class="ad"${adm ? ' disabled' : ''} data-chanact="u3ciAddAdmin" data-chanarg='${J({ id: r.id, k })}'>${adm ? '已是管理员' : '添加'}</button></div>`; }).join('')}<div class="u3-none" data-u3-none hidden>没有找到这个人</div></div>` };
      },
      u3ciRename: (ctx) => { const r = rec(ctx.params); return `<h4>名称</h4><div class="field"><input data-u3-name maxlength="20" value="${esc(r.name)}" aria-label="群名称"></div><div class="pad"><button class="btn primary" data-chanact="u3ciRenameSave" data-chanarg='${J({ id: r.id })}'>保存</button></div>`; },
      u3ciNoticeEdit: (ctx) => { const r = rec(ctx.params); return { tall: true, title: '公告', html: `<div class="field"><textarea data-u3-notice maxlength="200" placeholder="写给所有成员" aria-label="公告">${esc(r.notice)}</textarea></div><div class="pad gap8">${r.notice ? `<button class="btn secondary" data-chanact="u3ciNoticeSave" data-chanarg='${J({ id: r.id, clear: true })}'>撤下</button>` : ''}<button class="btn primary" data-chanact="u3ciNoticeSave" data-chanarg='${J({ id: r.id })}'>发布</button></div>` }; },
    },
    render: (ctx) => {
      const { state } = ctx;
      if (state === 'loading') return `<div aria-busy="true" aria-label="正在加载">${[148, 150, 100, 150].map((h) => `<div class="u3-sk" style="margin:34px 16px 0;height:${h}px;border-radius:20px;background:#1c1c1e"></div>`).join('')}</div>`;
      if (state === 'error') return ui.error({ title: '没能打开管理', detail: '网络开小差了，稍后再试' });
      if (state === 'no-permission') return ui.noPermission({ title: '只有管理员能打开', detail: '你现在不是这个群的管理员' });
      const r = rec(ctx.params);
      const owner = state === 'owner' || r.owner === 'me';
      const ps = { id: r.id };
      const tg = (key, label) => `<div class="r" role="presentation">${label}<button class="u3-tg" role="switch" aria-checked="${!!r[key]}" aria-label="${label}" data-chanact="u3ciToggle" data-chanarg='${J({ id: r.id, key })}'></button></div>`;
      return `<div class="u3-gh">慢速模式</div>
        <div class="u3-g"><div class="u3-st" data-u3-slow data-id="${esc(r.id)}"><div data-v aria-live="polite">${slowLine(r.slow)}</div>
          <div class="tr" role="slider" tabindex="0" aria-label="慢速模式" aria-valuemin="0" aria-valuemax="4" aria-valuenow="${r.slow}" aria-valuetext="${STOPS[r.slow]}"><i style="width:${r.slow * 25}%"></i><u style="left:${r.slow * 25}%"></u></div>
          <div class="lb">${STOPS.map((s, i) => `<button class="${i === r.slow ? 'on' : ''}" data-n="${i}" aria-label="慢速模式 ${s}">${s}</button>`).join('')}</div></div></div>
        <div class="u3-gh">发言和加入</div>
        <div class="u3-g">${tg('adminOnly', '只有管理员能发言')}${tg('approve', '加入需要同意')}<button class="r" data-push="club-join-requests">加入申请<em>${r.requests ? `<span class="u3-n">${r.requests}</span>` : ''}${ic('chev', 14)}</em></button></div>
        <div class="u3-gh">群资料</div>
        <div class="u3-g"><button class="r" data-sheet="u3ciRename">名称<em>${esc(r.name)} ${ic('chev', 14)}</em></button><button class="r" data-sheet="u3ciNoticeEdit">公告<em>${r.notice ? '已发布' : '未发布'} ${ic('chev', 14)}</em></button></div>
        <div class="u3-gh">管理员</div>
        <div class="u3-g">${r.admins.map((k) => `<button class="r" ${owner && k !== r.owner && k !== 'me' ? `data-chanact="u3ciAdminRow" data-chanarg='${J({ id: r.id, k })}'` : k === 'me' ? 'data-tab="me"' : `data-chanact="profile" data-chanarg='${J(k)}'`}>${face(k, 34)}${esc(who(k).name)}<em>${k === r.owner ? '群主' : '管理员'}</em></button>`).join('')}<button class="r add" data-chanact="u3ciPickAdmin" data-chanarg='${J(ps)}'><span class="u3-c">${ic('plus', 17)}</span>添加管理员</button></div>
        ${owner ? `<div class="u3-g" style="margin-top:28px"><button class="r red" data-chanact="u3ciDissolve" data-chanarg='${J(ps)}'>解散群聊</button></div>` : ''}
        <div style="height:40px"></div>`;
    },
    bind: (root) => {
      const bk = root.querySelector(':scope > .nav [data-back]'); if (bk) bk.classList.remove('plain');
      const s = root.querySelector('[data-u3-slow]'); if (!s) return;
      const r = CH.u3ci[s.dataset.id];
      const T = s.querySelector('.tr'); const V = s.querySelector('[data-v]'); const L = [...s.querySelectorAll('.lb button')];
      const set = (n, quiet) => {
        if (n === r.slow && !quiet) return;
        r.slow = n;
        L.forEach((l, k) => l.classList.toggle('on', k === n));
        T.children[0].style.width = n * 25 + '%'; T.children[1].style.left = n * 25 + '%';
        T.setAttribute('aria-valuenow', n); T.setAttribute('aria-valuetext', STOPS[n]);
        V.textContent = slowLine(n);
        if (!quiet && P.haptic) P.haptic('selection');
      };
      const at = (e) => { const b = T.getBoundingClientRect(); return Math.max(0, Math.min(4, Math.round((e.clientX - b.left) / b.width * 4))); };
      let on = false;
      L.forEach((l, k) => l.addEventListener('click', () => set(k)));
      T.addEventListener('pointerdown', (e) => { on = true; T.setPointerCapture(e.pointerId); T.classList.add('drag'); set(at(e)); });
      T.addEventListener('pointermove', (e) => { if (on) set(at(e)); });
      const end = () => { on = false; T.classList.remove('drag'); };
      T.addEventListener('pointerup', end); T.addEventListener('pointercancel', end);
      T.addEventListener('keydown', (e) => { if (e.key === 'ArrowRight' || e.key === 'ArrowUp') { set(Math.min(4, r.slow + 1)); e.preventDefault(); } if (e.key === 'ArrowLeft' || e.key === 'ArrowDown') { set(Math.max(0, r.slow - 1)); e.preventDefault(); } });
    },
  });
  P.parents['channel-manage'] = 'channel-info';
  if (P.entryLabels) P.entryLabels['channel-manage'] = ['频道信息 · 右上角管理', 'Channel info · Manage'];

  CH.acts.u3ciToggle = (a, el) => {
    const r = CH.u3ci[a.id]; r[a.key] = !r[a.key];
    el.setAttribute('aria-checked', String(r[a.key]));
    P.haptic && P.haptic('selection');
    if (a.key === 'adminOnly') { const c = CH.convs[a.id]; if (c) c.readonly = r.adminOnly; }
  };
  CH.acts.u3ciPickAdmin = () => P.openSheet('u3ciPick');
  CH.acts.u3ciAdminRow = (a) => P.openActionSheet({ title: who(a.k).name, items: [{ t: '查看资料', chanact: 'profile', chanarg: JSON.stringify(a.k) }, { t: '取消管理员', destructive: true, chanact: 'u3ciUnAdmin', chanarg: JSON.stringify(a) }] });
  CH.acts.u3ciRenameSave = (a) => {
    const v = ((document.querySelector('[data-u3-name]') || {}).value || '').trim();
    if (v.length < 2) { P.toast('名称至少 2 个字'); return; }
    CH.u3ci[a.id].name = v; const c = CH.convs[a.id]; if (c && a.id !== 'c1') { c.name = v; c.letter = v[0]; }
    P.toast('已改名'); repaint(); refreshInfo();
  };
  CH.acts.u3ciNoticeSave = (a) => {
    const r = CH.u3ci[a.id];
    const v = ((document.querySelector('[data-u3-notice]') || {}).value || '').trim();
    if (!a.clear && !v) { P.toast('先写点什么'); return; }
    r.notice = a.clear ? '' : v;
    const c = CH.convs[a.id]; if (c) c.notice = r.notice;
    P.toast(a.clear ? '公告已撤下' : '公告已发布'); repaint(); refreshInfo();
  };
})(window.Proto);
