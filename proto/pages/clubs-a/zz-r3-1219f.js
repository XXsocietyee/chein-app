/* clubs-a · R3 restyle (owner round 4, 12-19f) — direction A · 朱印 on every clubs-a page.
   Player pages (club-detail, club-members, club-mine) are warm-paper dark; club-operator pages (apply, create, edit,
   enroll, join requests, roles, group code, badges, notify, transfer, AI plan) are warm-paper light (R3 kit tokens).
   This file only fixes what the kit cannot reach from its own scope on these pages:
   - the framework's ambient layer (.amb, dark gradient behind every page) → the page colour;
   - proto.css `.screen .group{background:rgba(28,28,30,.92)!important}` → the A card colour;
   - field / control fills that were drawn for dark only. */
(function (P) {
  'use strict';
  /* owner-1219g: one palette — operator pages join the dark (home / settings) set; LIGHT keeps a sentinel id */
  const DARK = ['club-detail', 'club-members', 'club-mine', 'club-apply', 'club-create', 'club-edit', 'club-enroll', 'club-join-requests', 'club-roles', 'club-group-code',
    'club-badges', 'club-notify', 'club-transfer', 'club-ai-plan'];
  const LIGHT = ['__fk-none__'];
  const S = (ids) => `.screen:is(${ids.map((i) => `[data-page="${i}"]`).join(',')})`;
  const SA = S(DARK.concat(LIGHT)); const SL = S(LIGHT); const SD = S(DARK);
  const top = (sel) => sel.replace(/\)$/, '):not(.under):not(.leave)');
  const PL = `#phone:has(${top(SL)})`; const PD = `#phone:has(${top(SD)})`;
  const css = `
#phone ${SA} .amb>i{background:var(--bg)!important}
#phone ${SA} .amb>i.img::after{background:linear-gradient(180deg,transparent 0%,color-mix(in srgb,var(--bg) 55%,transparent) 38%,var(--bg) 78%)}
#phone ${SL} .amb>i>b{opacity:.0}
#phone ${SA} .group{background:var(--r3-card)!important}
#phone ${SA} .field input,#phone ${SA} .field textarea,#phone ${SA} .field select{background:var(--r3-card)!important;color:var(--ink)}
#phone ${SA} .field input::placeholder,#phone ${SA} .field textarea::placeholder{color:var(--ph)}
#phone ${SA} .clubs-a-title{margin-top:6px;margin-bottom:18px}
#phone ${SA} .lt{max-width:calc(100% - 40px)}
#phone ${SA} .clubs-a-req{display:inline;margin-left:3px}
#phone ${SA} .cell .tx b .clubs-a-req,#phone ${SA} .cell .tx b+.clubs-a-req{display:inline}
#phone ${SA} .clubs-a-sub{font-size:15px;color:var(--ink3);margin-top:-10px}
#phone ${SA} .clubs-a-bottom{background:linear-gradient(color-mix(in srgb,var(--bg) 0%,transparent),var(--bg) 35%)}
#phone ${SL} .cell .val{color:var(--ink2)}
#phone ${SL} .btn.primary[aria-disabled="true"],#phone ${SL} .btn.primary[disabled]{background:var(--strong);color:var(--ink3);opacity:1}
/* rows: 64–72 pt, 20 pt margins (DESIGN-STANDARD §2, §4 every list page) */
#phone ${SA} .clubs-a-member{min-height:68px;padding:12px 20px}
#phone ${SA} .clubs-a-member img{width:44px;height:44px}
#phone ${SA} .clubs-a-clubrow{min-height:84px}
#phone ${SA} .clubs-a-req-card{padding:16px 16px}
#phone ${SA} .clubs-a-badge{min-height:72px;padding:12px 16px}
#phone ${SA} .clubs-a-badge .md{width:44px;height:44px}
#phone ${SA} .clubs-a-team .hd{min-height:72px;padding:14px 16px}
/* light: inline-blue action pills from the dark build read as iOS buttons on paper */
#phone ${SL} .clubs-a-mini{background:var(--r3-fill);color:var(--ink)}
#phone ${SL} .clubs-a-mini.pri{background:var(--r3-pri-bg);color:var(--r3-pri-fg)}
/* single-choice / multi-choice lists read as one inset-grouped list with a trailing check (iOS selection list) */
#phone ${SA} .clubs-a-opt{border:0;border-radius:0;margin:0 20px;min-height:56px;padding:14px 16px;background:var(--r3-card);position:relative}
#phone ${SA} .clubs-a-opt:not(.clubs-a-opt + .clubs-a-opt){border-top-left-radius:20px;border-top-right-radius:20px}
#phone ${SA} .clubs-a-opt:not(:has(+ .clubs-a-opt)){border-bottom-left-radius:20px;border-bottom-right-radius:20px}
#phone ${SA} .clubs-a-opt + .clubs-a-opt{margin-top:0}
#phone ${SA} .clubs-a-opt + .clubs-a-opt::before{content:"";position:absolute;top:0;left:16px;right:0;border-top:.5px solid var(--line)}
#phone ${SA} .clubs-a-opt b{font-weight:500}
#phone ${SA} .clubs-a-opt.on{border:0}
#phone ${SA} .clubs-a-radio{border:0;background:none!important}
#phone ${SA} .clubs-a-opt.on .clubs-a-radio::after{width:13px;height:7px;border-radius:0;background:none;border-left:2.5px solid var(--r3-accent);border-bottom:2.5px solid var(--r3-accent);transform:translateY(-2px) rotate(-45deg)}
#phone ${SA} .clubs-a-check{border-color:var(--ink3);border-radius:50%}
#phone ${SA} .clubs-a-opt.on .clubs-a-check{background:var(--r3-accent);border-color:var(--r3-accent);color:#fff}
#phone ${SA} .clubs-a-chips{margin:0 20px}
#phone ${SA} .clubs-a-chips button{background:var(--r3-card);border-color:var(--line)}
#phone ${SA} .clubs-a-chips button img{filter:none}
#phone ${SD} .clubs-a-chips button img{filter:invert(1)}
#phone ${SA} .clubs-a-chips button.on img{filter:${'none'}}
#phone ${SL} .clubs-a-chips button.on img{filter:invert(1)}
#phone ${SA} .clubs-a-aud button{border-color:var(--line);background:var(--r3-card)}
#phone ${SA} .clubs-a-aud{margin:0 20px 6px}
#phone ${SA} .clubs-a-chips button.on,#phone ${SA} .clubs-a-aud button.on{background:var(--r3-pri-bg);color:var(--r3-pri-fg);border-color:transparent}
#phone ${SA} .clubs-a-tabs{margin:28px 20px 16px}
#phone ${SA} .clubs-a-tabs .seg{margin:0}
#phone ${SA} .clubs-a-now{padding:18px}
#phone ${SA} .clubs-a-now .t{font-size:22px}
#phone ${SA} .clubs-a-stats div{border-radius:16px;padding:14px 4px}
#phone ${SA} .clubs-a-code .qr{box-shadow:0 0 0 .5px var(--line)}
/* empty / error / no-permission tiles and skeletons follow the A tokens (c7 kit draws them for dark only) */
#phone ${SA} .state-box .ico{background:var(--r3-card)!important;color:var(--ink);box-shadow:inset 0 0 0 .5px var(--line),0 8px 24px rgba(31,26,21,.08)}
#phone ${SA} .state-box .ico::before,#phone ${SA} .state-box .ico::after{border-color:var(--line)}
#phone ${SA} .sk{background:var(--raised)!important}
#phone ${SA} .state-box p{color:var(--ink3)}
/* sheets presented over these pages: light paper over operator pages, warm dark over player pages */
${PL} .sheet{background:rgba(250,246,238,.95)!important;color:var(--ink)}
${PL} .sheet .group,${PL} .sheet .card,${PL} .sheet .cell{color:var(--ink)}
${PL} .sheet .group{background:#FFFDF8!important}
${PL} .sheet .ios-sh .ios-x{background:rgba(31,26,21,.07);border-color:rgba(31,26,21,.08)}
${PL} .sheet .ios-sh .ios-ok{background:var(--r3-pri-bg);color:var(--r3-pri-fg);box-shadow:none}
${PD} .sheet{background:rgba(35,29,23,.92)!important}
${PD} .sheet .group{background:var(--r3-card)!important}
${PD} .sheet .ios-sh .ios-ok{background:var(--r3-pri-bg);color:var(--r3-pri-fg);box-shadow:none}
#phone ${SA} input[type=radio],#phone ${SA} input[type=checkbox]{accent-color:var(--r3-accent)}
`;
  const st = document.createElement('style'); st.id = 'clubs-a-r3-1219f'; st.textContent = css; document.head.appendChild(st);
  if (window.__EN) Object.assign(window.__EN, {
    '逐笔处理后才能解散': 'Settle each item before dissolving', '网络未连接 · 显示缓存': 'Offline · showing cached data', '你已不是管理员': 'You are no longer an admin',
    '仅本场有效': 'This session only', '收入与结算账户一并转交': 'Income and payout account transfer too', '需加入满 30 天并实名': 'Member for 30+ days and verified',
    '等待阿柚确认': 'Waiting for 阿柚', '48 小时内有效': 'Valid for 48 hours', '阿柚确认后生效': 'Takes effect when 阿柚 accepts',
    '12 月 8 日解散 · 频道只读': 'Dissolved Dec 8 · channel read-only', '阿柚未实名，换一位成员': '阿柚 is not verified — pick someone else',
    '仅主理人和管理员可审核': 'Only the owner and admins can review', '未能通过「小满」，请重试': 'Couldn\u2019t approve 小满 — try again', '仅主理人可转让': 'Only the owner can transfer',
    '想法已保留': 'Your idea is saved', '封禁 7 天内不能发帖与报名': 'Suspended members can\u2019t post or sign up for 7 days', '商家与主理人不能共用一个账号': 'A merchant account can\u2019t also be a club owner',
    '临时封禁 7 天': 'Suspend for 7 days', '移出俱乐部': 'Remove from club', '查看主页': 'View profile', '发消息': 'Message',
    '发布主题': 'Publish a topic', '未保存的草稿': 'Unsaved draft', '放弃草稿': 'Discard draft', '公开加入 · 保留 4 个名额': 'Open to join · 4 seats held', '邀请商家': 'Invite merchants', '等待商家回应': 'Waiting for merchant', '商家已接受': 'Merchant accepted',
  });
})(window.Proto);
