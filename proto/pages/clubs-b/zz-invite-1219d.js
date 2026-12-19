/* clubs-b · 组队邀请 — lane I, owner round 4 (12-19f, handoff/PROTO-FULL-PASS-1219.md § Team invitation).
   Owner: "The team invitation should appear as a pop-up; there shouldn't be an invite button on the page itself."

   RECEIVED — never a page. One sheet (kit D, `.sheet` + detents, Close in the cancellation position) presented over
   the context the invitation arrives in:
     · push banner over whatever is on screen        home?state=invite-banner
     · 通知 row                                       notifications?state=invite
     · a message in chat (林夏's invitation card)     im-chat?state=invite / invite-open
     · a pin on the roam map                          roam-map?state=team-invite / team-invite-open
     · 我的队伍 → 收到的邀请                            my-teams?state=invites / invite-open / invite-joined / invite-expired / invite-full / invite-ticket
     · a shared link or join code (the old team-join page)  my-teams?state=join-code / join-code-error
   The old standalone pages team-invites and team-join are gone as destinations; their deep links redirect here.

   SENT — starts only from the team's own toolbar (team-detail: + and ⋯ › 已发出的邀请); no 邀请 button in page content.
   One D sheet with its own navigation stack (system back on pushed views, Close only on the root):
     people (search, seat strip, suggested, club members, sent list with 撤回) → invitee profile (push)
     → session / chapter / message / live preview → send.      team-detail?state=invite-send / invite-send-2 / invite-profile / invite-sent

   Direction A · 朱印 (DESIGN-DIRECTION-1219, dark player side): paper / card / ink / cinnabar tokens, the team is a
   perforated postage stamp, joining stamps the topic seal on it (A "team joined" moment, stamp spring + heavy haptic).
   §7 sources: affectui Approval Card / Decision Card, bencho Access request, transitions.dev Modal open/close (received);
   kobra Multi Select / Combobox / Textarea, bencho Assignees / Selection list / Confirm send, affectui Stepper Form
   in place (send); bencho Avatar group, transitions.dev Avatar group hover (seats); kobra Item + Badge (sent rows).
   Mini-program words (XXsocietyee/chengyin chengyinhub-xcx pages/team/join, pages/team/detail, pages/coop/invite):
   接受邀请并加入, 队伍已满, 队伍已结束, 去买这一场的票, 邀请已失效, 邀请队友, 队伍邀请码, 邀请语, 已选 n. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const I = P.icon;
  const L = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh);
  const T = (pair) => L(pair[0], pair[1]);
  const AV = (n) => (n.indexOf('/') >= 0 ? n : 'assets/clubs-b/' + n);
  const hap = (n) => { if (P.haptic) P.haptic(n); };

  /* ---------------- data ---------------- */
  const ME = { n: ['探索者', 'Explorer'], av: 'assets/avatar.jpg' }; // P.data.me
  const TEAM = { name: ['三队 · 苏河', 'Team 3 · Suhe'], topic: ['外滩夜行 · 霓虹拾光', 'Bund Night Walk · Neon'], cover: 'assets/fe-night.jpg', seats: 4, seal: '夜',
    members: [{ n: ['林夏', 'Lin Xia'], av: 'memoji-1.webp', lead: true }, { n: ['周一一', 'Zhou Yiyi'], av: 'memoji-3.webp' }] };
  // the team I lead (team-detail 探索者的队伍) — the one I send invitations for
  const MINE = { name: ['探索者的队伍', 'Explorer’s team'], topic: TEAM.topic, cover: TEAM.cover, seats: 4, seal: '夜', members: [{ n: ['探索者', 'Explorer'], av: 'assets/avatar.jpg', lead: true }, { n: ['林夏', 'Lin Xia'], av: 'memoji-1.webp' }] };
  const SESSIONS = [
    { d: ['12月20日 周六', 'Sat, Dec 20'], t: '19:30', where: ['外白渡桥北', 'Garden Bridge north'] },
    { d: ['12月21日 周日', 'Sun, Dec 21'], t: '14:00', where: ['外白渡桥北', 'Garden Bridge north'] },
    { d: ['12月27日 周六', 'Sat, Dec 27'], t: '19:30', where: ['苏河湾', 'Suhe Bay'] },
  ];
  const SESS_M = [
    { d: ['12月13日 周日', 'Sun, Dec 13'], t: '19:30', where: ['外白渡桥北', 'Garden Bridge north'] },
    { d: ['12月20日 周六', 'Sat, Dec 20'], t: '19:30', where: ['外白渡桥北', 'Garden Bridge north'] },
    { d: ['12月27日 周六', 'Sat, Dec 27'], t: '19:30', where: ['苏河湾', 'Suhe Bay'] },
  ];
  const CHAPTERS = [['第一章 · 外白渡桥', 'Ch. 1 · Garden Bridge'], ['第二章 · 苏河夜航', 'Ch. 2 · Suhe by night'], ['第三章 · 天后宫', 'Ch. 3 · Tianhou Temple']];
  const CLUBS = { c1: { n: ['外滩夜行俱乐部', 'Bund Night Walk Club'], logo: 'assets/fe-night.jpg', m: 26 }, c2: { n: ['苏州河摄影社', 'Suzhou Creek Photo Club'], logo: 'assets/shanghai-slice.jpg', m: 58 } };
  const PEOPLE = [
    { id: 'u1', n: ['小满', 'Xiaoman'], av: 'memoji-2.webp', plays: 23, km: 64, together: 3, clubs: ['c1', 'c2'], city: ['上海 · 虹口', 'Shanghai · Hongkou'], seals: ['外', '滩', '渡', '园'], sug: true },
    { id: 'u2', n: ['Kiki', 'Kiki'], av: 'assets/treasure-hunter.jpg', plays: 11, km: 31, together: 2, clubs: ['c1'], city: ['上海 · 黄浦', 'Shanghai · Huangpu'], seals: ['夜', '湾', '源'], sug: true },
    { id: 'u3', n: ['周屿', 'Zhou Yu'], av: 'assets/city-camera.jpg', plays: 37, km: 102, together: 1, clubs: ['c2'], city: ['上海 · 静安', 'Shanghai · Jing’an'], seals: ['庙', '阁', '楼', '门'], sug: true },
    { id: 'u4', n: ['许棠', 'Xu Tang'], av: 'assets/flavor-tour.jpg', plays: 8, km: 19, together: 0, clubs: ['c1'], city: ['上海 · 徐汇', 'Shanghai · Xuhui'], seals: ['香', '铺'] },
    { id: 'u5', n: ['夜猫子', 'Night Owl'], av: 'assets/fe-night.jpg', plays: 15, km: 40, together: 0, clubs: ['c1'], city: ['上海 · 普陀', 'Shanghai · Putuo'], seals: ['夜', '行'] },
    { id: 'u6', n: ['Leo', 'Leo'], av: 'd_profile.webp', plays: 4, km: 9, together: 0, clubs: ['c1'], city: ['上海 · 浦东', 'Shanghai · Pudong'], seals: ['浜'] },
  ];
  const TEAM0 = TEAM;
  const personOf = (id) => PEOPLE.find((x) => x.id === id) || PEOPLE[0];
  const OPEN_SEATS = MINE.seats - MINE.members.length;
  // the one received invitation, in its variants (st: pending | joined | declined | expired | full | ticket)
  const INV = { from: { n: ['林夏', 'Lin Xia'], av: 'memoji-1.webp' }, msg: ['周六晚上一起走外滩，缺一个会拍照的！', 'Walking the Bund Saturday night — we need a photographer!'], session: 0, chapter: 1, st: 'pending', when: ['10 分钟前', '10 min ago'], exp: ['23 小时后过期', 'Expires in 23 h'] };
  const SENT = [
    { id: 's1', to: 'u1', session: 0, st: 'pending', when: ['2 小时前', '2 h ago'] },
    { id: 's2', to: 'u3', session: 0, st: 'pending', when: ['昨天', 'Yesterday'] },
    { id: 's3', to: 'u2', session: 0, st: 'joined', when: ['昨天', 'Yesterday'] },
    { id: 's4', to: 'u4', session: 1, st: 'declined', when: ['12月14日', 'Dec 14'] },
    { id: 's5', to: 'u5', session: 2, st: 'expired', when: ['12月10日', 'Dec 10'] },
  ];
  const SENT_ST = { pending: [['待回复', 'Pending'], '#FF9F0A'], joined: [['已加入', 'Joined'], '#5FC2A4'], declined: [['已婉拒', 'Declined'], '#8E8E93'], expired: [['已过期', 'Expired'], '#7E7366'], withdrawn: [['已撤回', 'Withdrawn'], '#7E7366'] };
  const dot = (c, w) => `<span class="ivA-dot" style="--c:${c}"><i></i>${esc(w)}</span>`; // §7 kobra Badge (dot + word)
  const when = (s) => `${T(SESSIONS[s].d)} ${SESSIONS[s].t}`;
  P.teamInvite = { INV, SENT, TEAM, open: (st) => openReceived(st) };

  /* ---------------- shared pieces (direction A) ---------------- */
  const seal = (g, o) => { const x = o || {}; return `<span class="ivA-seal${x.cls ? ' ' + x.cls : ''}" style="--z:${x.z || 30}px;--r:${x.r == null ? -6 : x.r}deg" aria-hidden="true"><i>${esc(g)}</i></span>`; };
  // own sheet header (Close leading on the root, system back on pushed views; title centred; trailing optional)
  const head = (title, o) => {
    const x = o || {};
    const lead = x.back ? `<button type="button" class="ivA-hb" data-ivs="back" aria-label="${esc(L('返回', 'Back'))}">${I('back', 18)}</button>` : `<button type="button" class="ivA-hb" data-close aria-label="${esc(L('关闭', 'Close'))}">${I('xmark', 16)}</button>`;
    return `<div class="ivA-hd">${lead}<b>${esc(title)}</b>${x.trail || '<span></span>'}</div>`;
  };
  // the team as a perforated postage stamp (A: covers framed as stamps on warm paper)
  function stamp(o) {
    const TEAM = o.team || TEAM0;
    const joined = o.st === 'joined';
    const dead = o.st === 'expired';
    return `<div class="ivA-stamp${dead ? ' dead' : ''}" ${o.preview ? 'role="img"' : `role="button" tabindex="0" data-ivx="team" aria-label="${esc(T(TEAM.name))}"`}>
      <div class="ivA-perf"><div class="ivA-cov" style="background-image:url(${TEAM.cover})"><span class="ivA-den">${esc(o.den || '')}</span><span class="ivA-ct"><b>${esc(T(TEAM.name))}</b><span>${esc(T(TEAM.topic))}</span></span></div></div>
      ${joined ? seal(TEAM.seal, { z: 46, r: -8, cls: o.anim ? 'land' : 'rest' }) : ''}
      ${dead ? `<span class="ivA-post" aria-hidden="true">${esc(L('已过期', 'EXPIRED'))}</span>` : ''}</div>`;
  }
  // seats: team members + me (or the people being invited) in the empty seats — §7 bencho Avatar group
  function seats(extra, o) {
    const x = o || {}; const tm = x.team || TEAM;
    const filled = tm.members.map((m) => `<img src="${AV(m.av)}" alt="">`).concat(extra.map((s) => `<img class="${x.anim ? 'drop' : ''}" src="${AV(s)}" alt="">`));
    const empty = Math.max(0, tm.seats - filled.length);
    return `<span class="ivA-avs" aria-label="${esc(L(`${filled.length}/${tm.seats} 位队员`, `${filled.length} of ${tm.seats} members`))}">${filled.join('')}${'<u></u>'.repeat(empty)}<em>${filled.length}/${tm.seats}</em></span>`;
  }
  // what the invitee sees — the received sheet body and the sender's preview share it
  function inviteBody(o) {
    const TEAM = o.team || TEAM0;
    const s = (o.sessions || SESSIONS)[o.session];
    const st = o.st || 'pending';
    const meIn = st === 'joined' ? [ME.av] : st === 'full' ? ['memoji-2.webp', 'assets/city-camera.jpg'] : [];
    const msg = T(o.msg);
    return `<div class="ivA-from">
        <button type="button" class="ivA-big"${o.preview ? ' tabindex="-1"' : ' data-push="user-profile" data-params=\'{"name":"林夏"}\''} aria-label="${esc(T(o.from.n))}"><img src="${AV(o.from.av)}" alt=""></button>
        <b>${esc(T(o.from.n))}</b><span>${esc(L(`邀请你加入「${TEAM.name[0]}」`, `invited you to join ${TEAM.name[1]}`))}</span></div>
      ${msg ? `<div class="ivA-quote" data-ivs-q0>${esc(msg)}</div>` : ''}
      ${stamp({ team: TEAM, st, preview: o.preview, anim: o.anim, den: `${s.d[0].replace(/月/, '·').replace(/日.*/, '')} ${s.t}` })}
      <div class="ivA-g ivA-facts">
        <div class="ivA-r"><span>${esc(L('场次', 'Session'))}</span><b>${esc(T(s.d))} ${s.t}</b></div>
        <div class="ivA-r"><span>${esc(L('章节', 'Chapter'))}</span><b>${esc(T(CHAPTERS[o.chapter]))}</b></div>
        <div class="ivA-r"><span>${esc(L('队员', 'Team'))}</span><b data-ivA-seats>${seats(meIn, { anim: o.anim, team: TEAM })}</b></div>
        <button type="button" class="ivA-r ivA-club"${o.preview ? ' tabindex="-1"' : ' data-push="club-detail" data-params=\'{"id":"c1"}\''}><img src="${CLUBS.c1.logo}" alt=""><span class="tx">${esc(T(CLUBS.c1.n))}</span>${I('chev', 13)}</button>
      </div>`;
  }

  /* ---------------- RECEIVED sheet ---------------- */
  let recAnim = false;
  P.sheets.teamInviteCard = () => {
    const st = INV.st;
    const more = `<button type="button" class="ivA-hb" aria-label="${esc(L('更多', 'More'))}" data-asheet='${esc(JSON.stringify({ items: [{ t: L('查看林夏的主页', 'View Lin Xia’s profile'), push: 'user-profile' }, { t: L('不再接收她的邀请', 'Mute invites from her'), toast: L('已静音', 'Muted') }, { t: L('举报', 'Report'), destructive: true, push: 'report' }] }))}'>${I('ellipsis', 18)}</button>`;
    let acts; let cap;
    if (st === 'joined') { acts = `<button type="button" class="btn primary ivA-one" data-ivx="team">${esc(L('查看队伍', 'View team'))}</button>`; cap = L('已加入 · 开局前可在队伍里退出', 'You’re in · you can leave before it starts'); }
    else if (st === 'expired' || st === 'full') { acts = `<button type="button" class="btn secondary ivA-one" disabled aria-disabled="true">${esc(st === 'full' ? L('队伍已满', 'Team is full') : L('邀请已失效', 'Invitation expired'))}</button>`; cap = st === 'full' ? L('你可以在地图上找附近的队伍', 'Find another team on the map') : L('请让林夏重新邀请', 'Ask Lin Xia to invite you again'); }
    else if (st === 'ticket') { acts = `<div class="ivA-pair"><button type="button" class="btn ivA-no" data-ivx="decline">${esc(L('婉拒', 'Decline'))}</button><button type="button" class="btn primary" data-ivx="ticket">${esc(L('去买这一场的票', 'Get a ticket'))}</button></div>`; cap = L('加入前需要这一场的票', 'You need a ticket for this session'); }
    else { acts = `<div class="ivA-pair"><button type="button" class="btn ivA-no" data-ivx="decline">${esc(L('婉拒', 'Decline'))}</button><button type="button" class="btn primary" data-ivx="accept">${esc(L('加入', 'Join'))}</button></div>`; cap = T(INV.exp); }
    const html = `<div class="ivA ivA-rec" data-close-own data-ivx-card>${head(L('组队邀请', 'Team invite'), { trail: more })}
      <div class="ivA-body">${inviteBody({ from: INV.from, msg: INV.msg, session: INV.session, chapter: INV.chapter, when: INV.when, st, anim: recAnim })}</div></div>
      <div class="dock-legal ivA ivA-acts" data-ivx-acts>${acts}<p class="ivA-cap">${esc(`${cap} · ${T(INV.when)}`)}</p></div>`;
    recAnim = false;
    // C: opens at the medium detent over its context (inviter, team stamp and the two answers visible), drags to large
    return { medium: true, html };
  };
  function openReceived(st) {
    if (st) INV.st = st;
    const go = () => P.openSheet('teamInviteCard');
    const sh = document.getElementById('sheet');
    if (sh && sh.classList.contains('on')) { P.closeOverlays(); setTimeout(go, 300); } else go(); // one sheet at a time
  }
  function repaintReceived() {
    const el = document.getElementById('sheet');
    if (!el || !el.querySelector('[data-ivx-card]')) return;
    const tmp = document.createElement('div'); tmp.innerHTML = P.sheets.teamInviteCard().html;
    el.querySelector('[data-ivx-card]').replaceWith(tmp.querySelector('[data-ivx-card]'));
    const d0 = el.querySelector('[data-ivx-acts]'); if (d0) d0.replaceWith(tmp.querySelector('[data-ivx-acts]'));
  }

  /* ---------------- SEND sheet (own navigation stack) ---------------- */
  const SD = { view: 'people', from: 'people', who: 'u1', sel: [], q: '', session: 0, chapter: 1, msg: '', sent: false };
  P.__ivxSD = SD;
  function personRow(x) {
    const on = SD.sel.includes(x.id);
    const full = !on && SD.sel.length >= OPEN_SEATS;
    const sub = x.together ? L(`一起玩过 ${x.together} 次 · ${CLUBS[x.clubs[0]].n[0]}`, `Played together ${x.together}× · ${CLUBS[x.clubs[0]].n[1]}`) : L(`${x.plays} 场 · ${CLUBS[x.clubs[0]].n[0]}`, `${x.plays} plays · ${CLUBS[x.clubs[0]].n[1]}`);
    return `<div class="ivA-p${full ? ' off' : ''}" data-ivs-name="${esc(x.n.join(' '))}"><button type="button" class="ivA-pav" data-ivs="profile" data-id="${x.id}" aria-label="${esc(L(`查看${x.n[0]}的主页`, `Open ${x.n[1]}’s profile`))}"><img src="${AV(x.av)}" alt=""></button><button type="button" class="ivA-pick" data-ivs="toggle" data-id="${x.id}" role="checkbox" aria-checked="${on}"${full ? ' aria-disabled="true"' : ''}><span class="tx"><b>${esc(T(x.n))}</b><span>${esc(sub)}</span></span><span class="ivA-ck${on ? ' on' : ''}">${on ? I('check', 14) : ''}</span></button></div>`;
  }
  function sentRows() {
    return SENT.map((s) => {
      const x = personOf(s.to); const [w, c] = SENT_ST[s.st];
      return `<div class="ivA-sr"><button type="button" class="ivA-pav" data-ivs="profile" data-id="${x.id}" aria-label="${esc(T(x.n))}"><img src="${AV(x.av)}" alt=""></button><span class="tx"><b>${esc(T(x.n))}</b><span>${dot(c, T(w))}<em>·</em>${esc(T(s.when))}</span></span>${s.st === 'pending' ? `<button type="button" class="ivA-wd" data-ivx="withdraw" data-id="${s.id}">${esc(L('撤回', 'Withdraw'))}</button>` : ''}</div>`;
    }).join('');
  }
  const pendingN = () => SENT.filter((s) => s.st === 'pending').length;
  function viewPeople() {
    const chosen = SD.sel.map((id) => personOf(id).av);
    const left = OPEN_SEATS - SD.sel.length;
    const body = `${head(L('邀请队友', 'Invite teammates'))}
      <div class="ivA-body">
      <div class="ivA-search">${I('search', 16)}<input type="search" data-no-dirty data-ivs-q value="${esc(SD.q)}" placeholder="${esc(L('搜索昵称', 'Search by name'))}" aria-label="${esc(L('搜索昵称', 'Search by name'))}"></div>
      <div class="ivA-seatbar"><div class="tx"><b>${esc(T(MINE.name))}</b><span>${esc(left ? L(`还剩 ${left} 个空位`, `${left} open seat${left === 1 ? '' : 's'}`) : L('空位已选满', 'All seats picked'))}</span></div>${seats(chosen, { anim: true, team: MINE })}</div>
      <div class="ivA-lab">${esc(L('推荐', 'Suggested'))}</div><div class="ivA-g">${PEOPLE.filter((x) => x.sug).map(personRow).join('')}</div>
      <div class="ivA-lab">${esc(L('俱乐部成员', 'Club members'))}</div><div class="ivA-g">${PEOPLE.filter((x) => !x.sug).map(personRow).join('')}</div>
      <div class="ivA-lab" id="ivA-sent">${esc(L('已发出', 'Sent'))}<small>${esc(L(`${pendingN()} 待回复`, `${pendingN()} pending`))}</small></div><div class="ivA-g">${sentRows()}</div>
      <div class="ivA-g ivA-gap"><button type="button" class="ivA-r ivA-link" data-ivs="share">${I('share', 18)}<span class="tx">${esc(L('分享邀请链接', 'Share invite link'))}</span>${I('chev', 13)}</button></div>
      </div>`;
    const n = SD.sel.length;
    return { body, dock: `<button type="button" class="btn primary" data-ivs="next"${n ? '' : ' disabled aria-disabled="true"'}>${esc(n ? L(`下一步 · ${n} 人`, `Next · ${n}`) : L('选择队友', 'Pick teammates'))}</button>` };
  }
  function viewDetails() {
    const to = SD.sel.map(personOf);
    const sess = SESS_M.map((s, i) => `<button type="button" class="ivA-r ivA-opt" role="radio" aria-checked="${SD.session === i}" data-ivs="session" data-i="${i}"><span class="tx"><b>${esc(T(s.d))} ${s.t}</b><span>${esc(T(s.where))}</span></span>${SD.session === i ? `<span class="ivA-tick">${I('check', 18)}</span>` : ''}</button>`).join('');
    const seg = `<div class="ivA-seg" role="radiogroup" style="--i:${SD.chapter}"><span class="ivA-thumb"></span>${CHAPTERS.map((c, i) => `<button type="button" role="radio" aria-checked="${SD.chapter === i}" class="${SD.chapter === i ? 'on' : ''}" data-ivs="chapter" data-i="${i}">${esc(L(['第一章', '第二章', '第三章'][i], ['Ch. 1', 'Ch. 2', 'Ch. 3'][i]))}</button>`).join('')}</div><p class="ivA-foot">${esc(T(CHAPTERS[SD.chapter]))}</p>`;
    const body = `${head(L('邀请设置', 'Invitation'), { back: true })}
      <div class="ivA-body">
      <div class="ivA-to">${to.map((x) => `<button type="button" data-ivs="profile" data-id="${x.id}" aria-label="${esc(T(x.n))}"><img src="${AV(x.av)}" alt=""></button>`).join('')}<span>${esc(L(`发给 ${to.map((x) => x.n[0]).join('、')}`, `To ${to.map((x) => x.n[1]).join(', ')}`))}</span></div>
      <div class="ivA-lab">${esc(L('场次', 'Session'))}</div><div class="ivA-g">${sess}</div>
      <div class="ivA-lab">${esc(L('章节', 'Chapter'))}</div>${seg}
      <div class="ivA-lab">${esc(L('留言', 'Message'))}</div><div class="ivA-g ivA-msg"><textarea data-ivs-msg maxlength="50" rows="2" placeholder="${esc(L('说一句话（可选）', 'Add a note (optional)'))}" aria-label="${esc(L('留言', 'Message'))}">${esc(SD.msg)}</textarea></div><p class="ivA-foot ivA-cnt" data-ivs-cnt>${SD.msg.length}/50</p>
      <div class="ivA-lab">${esc(L('对方看到的', 'What they’ll see'))}</div>
      <div class="ivA-prev" data-ivs-prev>${inviteBody({ team: MINE, sessions: SESS_M, from: ME, msg: [SD.msg, SD.msg], session: SD.session, chapter: SD.chapter, preview: true })}<div class="ivA-pair ivA-ghost"><span class="btn ivA-no">${esc(L('婉拒', 'Decline'))}</span><span class="btn primary">${esc(L('加入', 'Join'))}</span></div></div>
      </div>`;
    return { body, dock: `<button type="button" class="btn primary${SD.sent ? ' ivA-sent' : ''}" data-ivs="send">${SD.sent ? `${I('check', 18)} ${esc(L('已发出', 'Sent'))}` : esc(L(`发送邀请 · ${to.length} 人`, `Send · ${to.length}`))}</button>` };
  }
  function viewProfile() {
    const x = personOf(SD.who);
    const on = SD.sel.includes(x.id);
    const full = !on && SD.sel.length >= OPEN_SEATS;
    const clubs = x.clubs.map((c) => `<button type="button" class="ivA-r ivA-club" data-push="club-detail" data-params='{"id":"${c}"}'><img src="${CLUBS[c].logo}" alt=""><span class="tx"><b>${esc(T(CLUBS[c].n))}</b><span>${esc(L(`${CLUBS[c].m} 位成员`, `${CLUBS[c].m} members`))}</span></span>${I('chev', 13)}</button>`).join('');
    const body = `${head('', { back: true })}
      <div class="ivA-body ivA-prof"><img class="ivA-pfav" src="${AV(x.av)}" alt=""><b class="ivA-pn">${esc(T(x.n))}</b><span class="ivA-pc">${esc(T(x.city))}</span>
      <div class="ivA-stats"><div><b>${x.plays}</b><span>${esc(L('场', 'Plays'))}</span></div><div><b>${x.km}</b><span>${esc(L('公里', 'km'))}</span></div><div><b>${x.together}</b><span>${esc(L('一起玩过', 'Together'))}</span></div></div>
      <div class="ivA-lab">${esc(L('最近盖的印', 'Recent seals'))}</div><div class="ivA-seals">${x.seals.map((g, i) => seal(g, { z: 44, r: [-6, 4, -3, 7][i % 4] })).join('')}</div>
      <div class="ivA-lab">${esc(L('俱乐部', 'Clubs'))}</div><div class="ivA-g">${clubs}</div>
      <div class="ivA-g ivA-gap"><button type="button" class="ivA-r ivA-link" data-push="user-profile" data-params='{"id":"${x.id}"}'><span class="tx">${esc(L('查看完整主页', 'View full profile'))}</span>${I('chev', 13)}</button></div></div>`;
    return { body, dock: `<button type="button" class="btn ${on ? 'secondary' : 'primary'}" data-ivs="pick" data-id="${x.id}"${full ? ' disabled aria-disabled="true"' : ''}>${esc(full ? L('没有空位了', 'No seats left') : on ? L('取消选择', 'Remove') : L('选为队友', 'Add to invite'))}</button>` };
  }
  P.sheets.teamInviteSend = () => {
    const v = SD.view === 'details' ? viewDetails() : SD.view === 'profile' ? viewProfile() : viewPeople();
    return { tall: true, html: `<div class="ivA ivA-send" data-close-own data-ivs-root data-view="${SD.view}">${v.body}</div><div class="dock-legal">${v.dock}</div>` };
  };
  const reset = (view) => { Object.assign(SD, { view: view || 'people', from: 'people', sel: [], q: '', msg: '', sent: false }); };
  P.openTeamInvite = () => { reset(); P.openSheet('teamInviteSend'); };
  P.sheets.teamInvite = () => { reset(); return P.sheets.teamInviteSend(); }; // every old 邀请队友 trigger opens the send sheet
  P.sheets.teamInviteSent = () => { reset(); setTimeout(() => { const a = document.querySelector('#sheet #ivA-sent'); const sc = document.querySelector('#sheet .dock-scroll'); if (a && sc) sc.scrollTop = a.getBoundingClientRect().top - sc.getBoundingClientRect().top - 72; }, 420); return P.sheets.teamInviteSend(); };

  function repaintSend(dir) {
    const el = document.getElementById('sheet');
    if (!el || !el.classList.contains('on') || !el.querySelector('[data-ivs-root]')) { P.openSheet('teamInviteSend'); return; }
    const res = P.sheets.teamInviteSend();
    const tmp = document.createElement('div'); tmp.innerHTML = res.html;
    const nr = tmp.querySelector('[data-ivs-root]');
    if (dir) nr.classList.add(dir === 'push' ? 'ivA-in' : 'ivA-out');
    el.querySelector('[data-ivs-root]').replaceWith(nr);
    const d0 = el.querySelector('.dock-legal'); const d1 = tmp.querySelector('.dock-legal');
    if (d0 && d1) d0.replaceWith(d1); else if (d1) el.appendChild(d1);
    if (P.ui && P.ui.initControls) P.ui.initControls(el);
    if (dir) { const sc = el.querySelector('.dock-scroll') || el; sc.scrollTop = 0; }
  }
  const go = (view) => { SD.from = SD.view; SD.view = view; repaintSend('push'); };

  /* ---------------- behaviour ---------------- */
  document.addEventListener('click', (e) => {
    const t = e.target.closest('[data-ivs],[data-ivx]');
    if (!t || !document.getElementById('phone').contains(t)) return;
    const a = t.dataset.ivs || t.dataset.ivx;
    if (t.getAttribute('aria-disabled') === 'true' && a !== 'profile') return;
    if (a === 'toggle') { const id = t.dataset.id; const i = SD.sel.indexOf(id); if (i >= 0) SD.sel.splice(i, 1); else if (SD.sel.length < OPEN_SEATS) SD.sel.push(id); hap('selection'); repaintSend(); }
    else if (a === 'profile') { SD.who = t.dataset.id; go('profile'); }
    else if (a === 'pick') { const id = t.dataset.id; const i = SD.sel.indexOf(id); if (i >= 0) SD.sel.splice(i, 1); else if (SD.sel.length < OPEN_SEATS) SD.sel.push(id); hap('selection'); SD.view = SD.from === 'details' && SD.sel.length ? 'details' : 'people'; repaintSend('pop'); }
    else if (a === 'next') { if (SD.sel.length) go('details'); }
    else if (a === 'back') { SD.view = SD.view === 'profile' ? (SD.from === 'details' ? 'details' : 'people') : 'people'; repaintSend('pop'); }
    else if (a === 'session') { SD.session = +t.dataset.i; hap('selection'); repaintSend(); }
    else if (a === 'chapter') { SD.chapter = +t.dataset.i; hap('selection'); repaintSend(); }
    else if (a === 'share') { P.closeOverlays(); setTimeout(() => P.openSheet('share'), 300); }
    else if (a === 'send') {
      if (SD.sent) return;
      const n = SD.sel.length;
      SD.sel.forEach((id) => SENT.unshift({ id: 's' + Date.now() + id, to: id, session: SD.session, st: 'pending', when: ['刚刚', 'Just now'] }));
      SD.sent = true; hap('success'); repaintSend(); // §7 bencho Confirm send — the pill confirms in place, then the sheet closes
      setTimeout(() => { P.closeOverlays(); P.toast(L(`已发出 ${n} 份邀请`, `${n} invitation${n > 1 ? 's' : ''} sent`)); }, 900);
    }
    else if (a === 'team') { P.closeOverlays(); setTimeout(() => P.nav.push('team-detail', { teamId: 31 }, INV.st === 'joined' ? 'member' : 'visitor'), 280); }
    else if (a === 'ticket') { P.closeOverlays(); setTimeout(() => P.nav.push('activity-detail', { id: 'a1' }), 280); }
    else if (a === 'accept') {
      t.disabled = true; t.classList.add('busy'); t.textContent = '';
      // the seal moment needs the stamp on screen: the sheet goes to the large detent first
      const sh = document.getElementById('sheet'); if (sh) sh.classList.add('large');
      setTimeout(() => {
        INV.st = 'joined'; recAnim = true; repaintReceived();
        hap('heavy'); setTimeout(() => hap('success'), 260); // A · team joined: the topic seal stamps the team stamp
        syncLists();
      }, 520);
    }
    else if (a === 'decline') { INV.st = 'declined'; P.closeOverlays(); P.toast(L('已婉拒', 'Declined')); syncLists(); }
    else if (a === 'withdraw') {
      P.__ivxW = t.dataset.id; const x = personOf((SENT.find((s) => s.id === t.dataset.id) || {}).to);
      P.openDialog({ title: L(`撤回给${x.n[0]}的邀请？`, `Withdraw the invite to ${x.n[1]}?`), msg: L('对方将无法再用它加入', 'They won’t be able to join with it'), ok: L('撤回', 'Withdraw'), danger: true, alert: true, then: { ivxw: '1' } });
    }
    else if (a === 'banner') { hideBanner(); openReceived(); }
    else if (a === 'open') { openReceived(t.dataset.st || (INV.st === 'declined' ? 'pending' : null)); }
  });
  // A alert OK → withdraw, then back to the send sheet (the alert sits over it)
  document.addEventListener('click', (e) => {
    const ok = e.target.closest('[data-ivxw]'); if (!ok) return;
    const s = SENT.find((x) => x.id === P.__ivxW); if (s) { s.st = 'withdrawn'; s.when = ['刚刚', 'Just now']; }
    setTimeout(() => { repaintSend(); P.toast(L('已撤回', 'Withdrawn')); }, 60);
  });
  document.addEventListener('input', (e) => {
    const q = e.target.closest && e.target.closest('[data-ivs-q]');
    if (q) { SD.q = q.value; const k = q.value.trim().toLowerCase(); document.querySelectorAll('#sheet .ivA-p').forEach((r) => { r.hidden = !!k && !r.dataset.ivsName.toLowerCase().includes(k); }); return; }
    const m = e.target.closest && e.target.closest('[data-ivs-msg]');
    if (m) {
      SD.msg = m.value.slice(0, 50);
      const c = document.querySelector('#sheet [data-ivs-cnt]'); if (c) c.textContent = `${SD.msg.length}/50`;
      const pv = document.querySelector('#sheet [data-ivs-prev]');
      if (pv) { const q0 = pv.querySelector('.ivA-quote'); if (SD.msg) { if (q0) q0.textContent = SD.msg; else pv.querySelector('.ivA-from').insertAdjacentHTML('afterend', `<div class="ivA-quote">${esc(SD.msg)}</div>`); } else if (q0) q0.remove(); }
    }
  });
  // keep the context rows (通知, chat card, 我的队伍) in step with the answer
  function syncLists() {
    document.querySelectorAll('[data-ivx-st]').forEach((el) => { el.innerHTML = invStatus(); });
  }
  const invStatus = () => ({ pending: dot('#FF6F61', L('新邀请', 'New')), joined: dot('#5FC2A4', L('已加入', 'Joined')), declined: dot('#8E8E93', L('已婉拒', 'Declined')), expired: dot('#7E7366', L('已过期', 'Expired')), full: dot('#7E7366', L('队伍已满', 'Full')), ticket: dot('#FF9F0A', L('需要票', 'Needs ticket')) }[INV.st] || '');

  /* ---------------- push banner (arrives over whatever is on screen) ---------------- */
  let bannerT = 0;
  function showBanner(keep) {
    const ph = document.getElementById('phone'); if (!ph) return;
    hideBanner(true);
    const b = document.createElement('button'); b.type = 'button'; b.className = 'ivA-ban'; b.dataset.ivx = 'banner';
    b.setAttribute('aria-label', L('通知：林夏邀请你加入三队 · 苏河', 'Notification: Lin Xia invited you to Team 3 · Suhe'));
    b.innerHTML = `<span class="ic"><img src="${AV(INV.from.av)}" alt=""><i>${I('people', 10)}</i></span><span class="tx"><span class="hd"><b>${esc(L('林夏', 'Lin Xia'))}</b><small>${esc(L('现在', 'now'))}</small></span><span class="t1">${esc(L('邀请你加入「三队 · 苏河」', 'Invited you to Team 3 · Suhe'))}</span><span class="t2">${esc(T(INV.msg))}</span></span>`;
    ph.appendChild(b); requestAnimationFrame(() => requestAnimationFrame(() => b.classList.add('on')));
    if (!keep) hap('light');
    let y0 = null;
    b.addEventListener('pointerdown', (e) => { y0 = e.clientY; });
    b.addEventListener('pointerup', (e) => { if (y0 != null && y0 - e.clientY > 24) { e.stopPropagation(); hideBanner(); } y0 = null; });
    if (!keep) bannerT = setTimeout(() => hideBanner(), 6000);
  }
  function hideBanner(now) {
    clearTimeout(bannerT);
    document.querySelectorAll('.ivA-ban').forEach((b) => { if (now) b.remove(); else { b.classList.remove('on'); setTimeout(() => b.remove(), 400); } });
  }
  P.teamInvite.banner = showBanner;

  /* ---------------- join code (was the team-join page) — C sheet, one field ---------------- */
  P.sheets.teamJoinCode = () => {
    const err = P.__ivxCodeErr;
    return `<div class="ivA">${head(L('输入加入码', 'Enter join code'))}<div class="ivA-body"><div class="ivA-g ivA-msg ivA-code"><input data-ivx-code maxlength="40" autocomplete="off" value="${err ? 'TEAM-0000' : ''}" placeholder="${esc(L('粘贴队长给的加入码', 'Paste the leader’s code'))}" aria-label="${esc(L('加入码', 'Join code'))}"></div><p class="ivA-foot${err ? ' err' : ''}">${esc(err ? L('加入码不对，检查一下再试', 'That code didn’t match — check it and try again') : L('也可以直接打开队长分享的链接', 'Or open the link the leader shared'))}</p>
      <div class="ivA-pair ivA-gap"><button type="button" class="btn ivA-no" data-ivx="paste">${esc(L('粘贴', 'Paste'))}</button><button type="button" class="btn primary" data-ivx="code">${esc(L('查找队伍', 'Find team'))}</button></div></div></div>`;
  };
  document.addEventListener('click', (e) => {
    const t = e.target.closest('[data-ivx="paste"],[data-ivx="code"]'); if (!t) return;
    const inp = document.querySelector('#sheet [data-ivx-code]'); if (!inp) return;
    if (t.dataset.ivx === 'paste') { inp.value = 'CY-3SUHE'; hap('selection'); return; }
    const v = inp.value.trim().toUpperCase(); if (!v) return;
    if (v === 'CY-3SUHE') { P.__ivxCodeErr = false; openReceived('pending'); } else { P.__ivxCodeErr = true; P.closeOverlays(); setTimeout(() => P.openSheet('teamJoinCode'), 300); hap('error'); }
  });

  /* ---------------- contexts: wire the entry points into their pages ---------------- */
  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, {
    'invite-banner': '推送：组队邀请', invite: '组队邀请', 'invite-open': '组队邀请 · 已打开', invites: '收到的邀请',
    'invite-joined': '邀请 · 已加入', 'invite-expired': '邀请 · 已失效', 'invite-full': '邀请 · 队伍已满', 'invite-ticket': '邀请 · 需要先买票',
    'join-code': '输入加入码', 'join-code-error': '加入码不对', 'team-invite': '地图上的组队邀请', 'team-invite-open': '地图邀请 · 已打开',
    'invite-send': '邀请队友', 'invite-send-2': '邀请设置', 'invite-profile': '对方主页', 'invite-sent': '已发出的邀请',
  });
  const addStates = (def, arr) => { if (!def) return; def.states = def.states || ['normal']; arr.forEach((s) => { if (!def.states.includes(s)) def.states.push(s); }); };
  const later = (root, fn, ms) => setTimeout(() => { if (root.isConnected) fn(); }, ms || 380);
  const ivRow = () => `<button type="button" class="ivA-row" data-ivx="open"><img src="${AV(INV.from.av)}" alt=""><span class="tx"><b>${esc(L('林夏邀请你加入', 'Lin Xia invited you'))}</b><span>${esc(`${T(TEAM.name)} · ${when(INV.session)}`)}</span></span><span class="rt"><span data-ivx-st>${invStatus()}</span><small>${esc(T(INV.when))}</small></span></button>`;

  function entries() {
    /* home — a push banner arrives over the feed */
    const home = P.pages.home;
    if (home) {
      addStates(home, ['invite-banner']);
      const b0 = home.bind;
      home.bind = (root, ctx) => { if (b0) b0(root, ctx); if (ctx.state === 'invite-banner') { INV.st = 'pending'; later(root, () => showBanner(true), 700); } };
    }
    /* notifications — the row opens the sheet over the list */
    const nt = P.pages.notifications;
    if (nt) {
      addStates(nt, ['invite']);
      const b0 = nt.bind;
      nt.bind = (root, ctx) => { if (b0) b0(root, ctx); if (ctx.state === 'invite') { INV.st = 'pending'; later(root, () => openReceived()); } };
      const r0 = nt.render;
      nt.render = (ctx) => r0(Object.assign({}, ctx, { state: ctx.state === 'invite' ? 'normal' : ctx.state }));
    }
    /* chat — 林夏's message carries the invitation card */
    const CH = P.chan;
    if (CH && CH.convs) {
      CH.people.xia = { name: '林夏', avatar: AV(INV.from.av), level: 'Lv.4 城市漫游者', city: '上海', bio: '外滩夜行俱乐部 · 三队队长', following: 41, fans: 133, posts: [] };
      if (!CH.convs.xia) {
        CH.convs.xia = { id: 'xia', kind: 'im', peer: 'xia', name: '林夏', unread: 1, time: '19:02', msgs: [
          { id: 'xia1', from: 'xia', type: 'text', time: L('昨天 22:10', 'Yesterday 22:10'), text: L('周六那场你有票吗？', 'Got a ticket for Saturday?') },
          { id: 'xia2', from: 'me', type: 'text', text: L('有！第二章那场', 'Yes! The chapter 2 one'), read: true },
          { id: 'xia3', from: 'xia', type: 'invite', time: '19:02' },
        ], replies: [L('那就这么定了！', 'Deal!'), L('周六 19:15 外白渡桥北见', 'See you 19:15 Saturday, Garden Bridge north')] };
      }
      const m0 = CH.msgHtml;
      CH.msgHtml = (c, m, o) => {
        if (m.type !== 'invite') return m0(c, m, o);
        const time = m.time && !(o && o.noTime) ? `<div class="channel-time">${esc(m.time)}</div>` : '';
        // §7 Discord server-invite embed in a chat row: cover strip + team + members + one Join button (opens the sheet)
        return `${time}<div class="channel-row" data-row="${m.id}">${CH.avatarHtml(m.from)}<div class="channel-col"><div class="channel-who"><b>${esc(CH.person(m.from).name)}</b></div>
          <div class="ivA-chat" data-ivx="open" role="button" tabindex="0" aria-label="${esc(L('组队邀请：三队 · 苏河', 'Team invite: Team 3 · Suhe'))}"><div class="cv" style="background-image:url(${TEAM.cover})">${seal(TEAM.seal, { z: 26, r: -6 })}</div>
          <div class="bd"><small>${esc(L('组队邀请', 'TEAM INVITE'))}</small><b>${esc(T(TEAM.name))}</b><span>${esc(`${T(TEAM.topic)} · ${when(INV.session)}`)}</span>
          <div class="ft">${seats(INV.st === 'joined' ? [ME.av] : [])}<span class="go" data-ivx-st>${INV.st === 'pending' ? esc(L('查看', 'View')) : invStatus()}</span></div></div></div></div></div>`;
      };
      const p0 = CH.previewMsg;
      CH.previewMsg = (m) => (m.type === 'invite' ? L('[组队邀请] 三队 · 苏河', '[Team invite] Team 3 · Suhe') : p0(m));
      const im = P.pages['im-chat'];
      if (im) {
        addStates(im, ['invite', 'invite-open']);
        const fix = (ctx) => (ctx.state === 'invite' || ctx.state === 'invite-open' ? Object.assign({}, ctx, { state: 'normal', params: Object.assign({}, ctx.params, { id: 'xia' }), __iv: ctx.state }) : ctx);
        const r0 = im.render; const b0 = im.bind; const n0 = im.nav;
        im.render = (ctx) => r0(fix(ctx));
        if (typeof n0 === 'function') im.nav = (ctx) => n0(fix(ctx));
        im.bind = (root, ctx) => { const c2 = fix(ctx); if (b0) b0(root, c2); if (c2.__iv === 'invite-open') { INV.st = 'pending'; later(root, () => openReceived(), 600); } };
      }
    }
    /* roam map — an avatar pin where the team meets; tap → the sheet over the map */
    const rm = P.pages['roam-map'];
    if (rm) {
      addStates(rm, ['team-invite', 'team-invite-open']);
      const r0 = rm.render; const b0 = rm.bind;
      rm.render = (ctx) => {
        const iv = ctx.state === 'team-invite' || ctx.state === 'team-invite-open';
        const html = String(r0(iv ? Object.assign({}, ctx, { state: 'normal' }) : ctx));
        if (!iv) return html;
        return html + `<button type="button" class="ivA-pin" data-ivx="open" aria-label="${esc(L('林夏邀请你组队 · 外白渡桥北', 'Lin Xia invited you · Garden Bridge north'))}"><span class="av"><img src="${AV(INV.from.av)}" alt="">${seal(TEAM.seal, { z: 20, r: -8, cls: 'mini' })}</span><span class="lb"><b>${esc(L('林夏 · 组队邀请', 'Lin Xia · team invite'))}</b><small>${esc(`${T(SESSIONS[0].where)} · ${SESSIONS[0].t}`)}</small></span></button>`;
      };
      rm.bind = (root, ctx) => {
        const iv = ctx.state === 'team-invite' || ctx.state === 'team-invite-open';
        if (b0) b0(root, iv ? Object.assign({}, ctx, { state: 'normal' }) : ctx);
        if (ctx.state === 'team-invite-open') { INV.st = 'pending'; later(root, () => openReceived(), 600); }
      };
    }
    /* roam root — the old content card entry is gone (the pin lives on the map) */
    const roam = P.pages.roam;
    if (roam && roam.states) roam.states = roam.states.filter((s) => s !== 'team-invite');
    /* my teams — 收到的邀请 on top of 我的; 加入码 in the toolbar opens a sheet */
    const mt = P.pages['my-teams'];
    if (mt) {
      const IVS = ['invites', 'invite-open', 'invite-joined', 'invite-expired', 'invite-full', 'invite-ticket', 'join-code', 'join-code-error'];
      addStates(mt, IVS);
      const r0 = mt.render; const b0 = mt.bind;
      mt.render = (ctx) => {
        const iv = IVS.includes(ctx.state);
        const html = String(r0(iv ? Object.assign({}, ctx, { state: 'rows' }) : ctx));
        const show = iv || ['normal', 'rows', 'empty'].includes(ctx.state);
        if (!show || INV.st === 'declined') return html;
        const sec = `<div class="ivA-mt"><div class="ivA-lab">${esc(L('收到的邀请', 'Invitations'))}</div><div class="ivA-g">${ivRow()}</div></div>`;
        const i = html.search(/<div class="clubs-b-sec">|<div class="mt-empty"/);
        return i >= 0 ? html.slice(0, i) + sec + html.slice(i) : html + sec;
      };
      mt.bind = (root, ctx) => {
        if (b0) b0(root, ctx);
        const st = { 'invite-open': 'pending', 'invite-joined': 'joined', 'invite-expired': 'expired', 'invite-full': 'full', 'invite-ticket': 'ticket' }[ctx.state];
        if (st) later(root, () => openReceived(st));
        if (ctx.state === 'join-code' || ctx.state === 'join-code-error') { P.__ivxCodeErr = ctx.state === 'join-code-error'; later(root, () => P.openSheet('teamJoinCode')); }
        if (ctx.state === 'invites') INV.st = 'pending';
      };
      const n0 = mt.nav;
      const swap = (nv) => Object.assign({}, nv, { right: (nv.right || []).map((r) => (typeof r === 'string' && /data-push="team-join"/.test(r) ? `<button class="glass-btn" data-sheet="teamJoinCode" aria-label="${esc(L('输入加入码', 'Enter join code'))}">${esc(L('加入码', 'Code'))}</button>` : r)) });
      mt.nav = typeof n0 === 'function' ? (ctx) => swap(n0(ctx) || {}) : swap(n0 || {});
    }
    /* team detail — sending starts from the toolbar (+ and ⋯), never from page content */
    const td = P.pages['team-detail'];
    if (td) {
      addStates(td, ['invite-send', 'invite-send-2', 'invite-profile', 'invite-sent']);
      const n0 = td.nav; const r0 = td.render; const b0 = td.bind;
      const base = (s) => (/^invite-/.test(s) ? 'normal' : s);
      td.nav = (ctx) => {
        const nv = (typeof n0 === 'function' ? n0(Object.assign({}, ctx, { state: base(ctx.state) })) : n0) || {};
        const st = base(ctx.state);
        const canInvite = ['normal', 'member', 'refreshing', 'applicants-error', 'stale'].includes(st);
        // outside recruiting, the toolbar share shares the team (it no longer opens an invite flow)
        if (!canInvite) return Object.assign({}, nv, { right: (nv.right || []).map((r) => (r && r.on && r.on.sheet === 'teamInvite' ? Object.assign({}, r, { on: { sheet: 'share' } }) : r)) });
        const more = { icon: 'ellipsis', label: L('更多', 'More'), on: { asheet: { items: [{ t: L('分享队伍', 'Share team'), sheet: 'share' }, { t: L('队伍二维码与加入码', 'Team QR and code'), sheet: 'qr' }, { t: L(`已发出的邀请 · ${pendingN()} 待回复`, `Sent invites · ${pendingN()} pending`), sheet: 'teamInviteSent' }] } } };
        return Object.assign({}, nv, { right: [{ icon: 'plus', label: L('邀请队友', 'Invite teammates'), on: { sheet: 'teamInvite' } }, more] });
      };
      td.render = (ctx) => r0(Object.assign({}, ctx, { state: base(ctx.state) }));
      td.bind = (root, ctx) => {
        if (b0) b0(root, Object.assign({}, ctx, { state: base(ctx.state) }));
        const s = ctx.state;
        if (s === 'invite-send') later(root, () => P.openTeamInvite());
        if (s === 'invite-sent') later(root, () => P.openSheet('teamInviteSent'));
        if (s === 'invite-send-2' || s === 'invite-profile') later(root, () => { reset(s === 'invite-send-2' ? 'details' : 'profile'); SD.sel = s === 'invite-send-2' ? ['u1', 'u2'] : ['u1']; SD.who = 'u3'; SD.msg = s === 'invite-send-2' ? L('周六晚上一起走外滩！', 'Bund walk Saturday night!') : ''; P.openSheet('teamInviteSend'); });
      };
    }
    /* the standalone pages are gone as destinations */
    ['team-invites', 'team-join'].forEach((id) => { delete P.pages[id]; if (P.review) delete P.review[id]; if (Array.isArray(P.order)) { const k = P.order.indexOf(id); if (k >= 0) P.order.splice(k, 1); } });
    /* registry notes (appended; the lanes that own these pages keep their own notes) */
    const NOTE = {
      home: '12-19f 邀请：推送横幅落在当前页上，点开是邀请弹层（invite-banner）',
      notifications: '12-19f 邀请：组队邀请一行打开弹层，列表留在后面（invite）',
      'im-chat': '12-19f 邀请：林夏发来的邀请卡（Discord 邀请卡式），点开是弹层（invite / invite-open）',
      'roam-map': '12-19f 邀请：地图上的头像图钉，点开弹层停在中等高度，图钉仍可见（team-invite / team-invite-open）',
      'my-teams': '12-19f 邀请：「收到的邀请」在我的最上方；加入码改为工具栏弹层；原 team-join / team-invites 的链接都到这里',
      'team-detail': '12-19f 邀请：工具栏 + 发出邀请、⋯ 里分享 / 二维码与加入码 / 已发出的邀请；内容里的邀请按钮、空位邀请、邀请码卡都去掉',
    };
    Object.keys(NOTE).forEach((id) => { if (!P.review || !P.pages[id]) return; const r = P.review[id] = P.review[id] || {}; r.note = (r.note ? r.note + '。' : '') + NOTE[id]; });
    /* whats-new rows for owner-1219f — a shared collector; the section renders here unless whats-new already has the state */
    P.wn1219f = P.wn1219f || [];
    P.wn1219f.push(
      [L('I · 收到的组队邀请 = 弹层，落在它来的地方', 'I · Received invitation = a sheet over where it arrives'), L('不再有邀请页面。推送横幅、通知、聊天里的邀请卡、漫游地图上的头像图钉、我的队伍「收到的邀请」都在原页面上打开同一个弹层（中等高度 → 可拉高，× 在左上，⋯ 在右上）。邀请人大头像 + 留言气泡；队伍是一张带齿孔的邮票（左上角印着场次）；场次 / 章节 / 队员 n/4 / 俱乐部（可点）；婉拒 + 白色加入，按钮钉在底部。加入后「夜」字朱印盖在邮票上，我的头像落进空位。', 'No invitation page. A push banner, the notifications row, an invite card in chat, an avatar pin on the roam map and 我的队伍 › Invitations all open the same sheet over that page (medium → large, Close leading, ⋯ trailing). Inviter avatar + message bubble; the team as a perforated stamp (session printed on it); session / chapter / members n/4 / club (tappable); Decline + white Join pinned at the bottom. Joining stamps the cinnabar 夜 seal on the stamp and drops my avatar into the empty seat.'),
        [['home', 'invite-banner'], ['notifications', 'invite'], ['im-chat', 'invite'], ['roam-map', 'team-invite'], ['my-teams', 'invites'], ['my-teams', 'invite-joined'], ['my-teams', 'invite-expired'], ['my-teams', 'invite-full'], ['my-teams', 'invite-ticket'], ['my-teams', 'join-code']]],
      [L('I · 发出邀请从队伍工具栏开始', 'I · Sending starts from the team toolbar'), L('队伍详情右上 + 打开邀请弹层；⋯ 里是分享队伍、二维码与加入码、已发出的邀请。页面内容里的「邀请队友」「二维码」、空位上的「邀请」和邀请码卡都去掉了。弹层自带导航：选人（搜索、空位条、推荐、俱乐部成员、已发出 + 撤回）→ 点头像看对方主页（场数、公里、一起玩过、最近盖的印、俱乐部）→ 场次、章节、留言 50 字、对方看到的预览 → 发送（按钮原地变成「已发出」再关闭）。', 'Team detail: + opens the invite sheet; ⋯ has share, QR and code, sent invites. 邀请队友 / 二维码 pills, the “invite” empty seats and the invite-code card are gone from content. The sheet has its own stack: people (search, seat strip, suggested, club members, sent + withdraw) → invitee profile (plays, km, together, recent seals, clubs) → session, chapter, 50-char note, live preview → send (the pill confirms in place, then closes).'),
        [['team-detail', 'normal'], ['team-detail', 'invite-send'], ['team-detail', 'invite-profile'], ['team-detail', 'invite-send-2'], ['team-detail', 'invite-sent']]],
    );
    const wn = P.pages['whats-new'];
    if (wn && wn.states && !wn.states.includes('owner-1219f')) {
      wn.states.splice(1, 0, 'owner-1219f');
      P.stateNames['owner-1219f'] = P.stateNames['owner-1219f'] || '12-19 第四轮 · 全面重做';
      const r0 = wn.render;
      wn.render = (ctx) => {
        if (ctx.state !== 'owner-1219f') return r0(ctx);
        const at = (o) => (P.ui && P.ui.attrs ? P.ui.attrs(o) : '');
        return `<div class="wn-sec"><b translate="no">${esc(L('12-19 第四轮 · 每一页重做 + 真实导航', '12-19 round 4 · every page restyled + real navigation'))}</b><small translate="no">handoff/PROTO-INTEGRATED-1218-REPORT.md § owner-1219f</small></div>${P.wn1219f.map(([h, d, links]) => `<div class="wn-row"><div class="wn-h"><b translate="no">${esc(h)}</b></div><p class="wn-fb" translate="no">${esc(d)}</p>${links ? `<div class="wn-sts">${links.map(([id, s]) => `<button class="wn-st"${at({ push: id, pstate: s })} translate="no">#/${esc(id)}?state=${esc(s)}</button>`).join('')}</div>` : ''}</div>`).join('')}<div style="height:60px"></div>`;
      };
    }
  }
  // old deep links land on the context that now presents the sheet
  const REDIRECT = {
    'team-invites': { normal: 'my-teams?state=invites', sent: 'team-detail?state=invite-sent', card: 'my-teams?state=invite-open', 'card-joined': 'my-teams?state=invite-joined', 'card-expired': 'my-teams?state=invite-expired', 'card-full': 'my-teams?state=invite-full', 'card-ticket': 'my-teams?state=invite-ticket', send: 'team-detail?state=invite-send', 'send-2': 'team-detail?state=invite-send-2', profile: 'team-detail?state=invite-profile' },
    'team-join': { normal: 'my-teams?state=invite-open', joined: 'my-teams?state=invite-joined', expired: 'my-teams?state=invite-expired', 'invite-expired': 'my-teams?state=invite-expired', full: 'my-teams?state=invite-full', 'ticket-required': 'my-teams?state=invite-ticket', 'code-entry': 'my-teams?state=join-code', 'code-error': 'my-teams?state=join-code-error' },
  };
  function redirectHash() {
    const m = location.hash.match(/^#\/(team-invites|team-join)(?:\?state=([\w-]+))?/); if (!m) return;
    const to = REDIRECT[m[1]][m[2] || 'normal'] || REDIRECT[m[1]].normal;
    history.replaceState(null, '', location.pathname + location.search + '#/' + to);
  }
  window.addEventListener('hashchange', redirectHash, true);
  const start0 = P.start;
  P.start = function () { try { entries(); redirectHash(); } catch (e) { console.error(e); } return start0.apply(this, arguments); };

  /* ---------------- styles (direction A · 朱印, dark player side) ---------------- */
  const st = document.createElement('style');
  st.id = 'ivA-css';
  st.textContent = `
@font-face{font-family:"IVA Serif";src:url(assets/design-direction/dd-serif.woff2) format("woff2");font-weight:900;font-display:block}
.ivA,.ivA-ban,.ivA-pin,.ivA-chat,.ivA-mt{--pa:#15110D;--pa2:#1B1611;--cd:#231D17;--cd2:#2C251E;--ik:#F2EBDF;--ik2:#B3A797;--ik3:#7E7366;--acc:#FF6F61;--seal:#B8281F;--onseal:#FFF3EA;--ln:rgba(242,235,223,.12);--jade:#5FC2A4;--stampbg:#EFE6D6;--serif:"IVA Serif","DD Serif","Songti SC","Noto Serif SC",serif}
.sheet:has(> .ivA),.sheet:has(.ivA-rec),.sheet:has([data-ivs-root]){background:#1B1611!important}
.sheet:has(.ivA){overflow-x:hidden}
.sheet:has(.ivA-rec) .grab::before,.sheet:has([data-ivs-root]) .grab::before,.sheet:has(> .dock-scroll > .ivA) .grab::before,.sheet:has(> .ivA) .grab::before{background:linear-gradient(#1B1611 40%,rgba(27,22,17,0))!important}
.sheet:has([data-ivs-root]) .dock-legal,.sheet:has(.ivA-rec) .dock-legal{background:linear-gradient(180deg,rgba(27,22,17,0),#1B1611 38%)!important}
.ivA{color:var(--ik);text-align:left;padding-bottom:28px}
.ivA-body{padding:0 20px}
/* header: Close (root) / back (pushed) leading, title centred, optional trailing */
.ivA-hd{position:sticky;top:0;z-index:6;display:grid;grid-template-columns:44px 1fr 44px;align-items:center;gap:8px;height:60px;padding:8px 16px 0;margin-bottom:6px;background:linear-gradient(180deg,#1B1611 70%,rgba(27,22,17,0))}
.ivA-hd>b{text-align:center;font:600 17px var(--sysd);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.ivA-hb{width:44px;height:44px;border-radius:22px;padding:0;border:.5px solid rgba(255,255,255,.14);background:rgba(120,120,128,.26);backdrop-filter:blur(20px) saturate(170%);-webkit-backdrop-filter:blur(20px) saturate(170%);color:var(--ik);display:grid;place-items:center;cursor:pointer;transition:transform .25s var(--spring)}
.ivA-hb:active{transform:scale(.88)}
/* seal */
.ivA-seal{width:var(--z);height:var(--z);border-radius:calc(var(--z) * .12);background:var(--seal);color:var(--onseal);display:inline-grid;place-items:center;transform:rotate(var(--r));position:relative;flex:0 0 auto;box-shadow:0 2px 0 rgba(0,0,0,.18)}
.ivA-seal::after{content:"";position:absolute;inset:calc(var(--z) * .08);border:1px solid currentColor;border-radius:2px;opacity:.55}
.ivA-seal i{font:900 calc(var(--z) * .56)/1 var(--serif);font-style:normal}
/* from + quote (Finch FROM + bubble, ChatGPT "Alex invited you") */
.ivA-from{display:flex;flex-direction:column;align-items:center;gap:4px;text-align:center;padding-top:4px}
.ivA-big{width:76px;height:76px;padding:0;border:0;border-radius:50%;background:var(--cd2);cursor:pointer;margin-bottom:10px;box-shadow:0 0 0 3px var(--pa2),0 0 0 4.5px rgba(255,111,97,.55)}
.ivA-big img{width:100%;height:100%;border-radius:50%;object-fit:cover;display:block}
.ivA-from b{font:700 24px/1.15 var(--sysd)}
.ivA-from>span{font-size:15px;color:var(--ik2)}
.ivA-quote{position:relative;align-self:center;width:fit-content;max-width:84%;text-wrap:balance;margin:14px auto 0;padding:11px 16px;border-radius:20px;background:var(--cd2);font-size:16px;line-height:1.4;text-align:center}
.ivA-quote::before{content:"";position:absolute;left:50%;top:-6px;width:13px;height:13px;background:var(--cd2);transform:translateX(-50%) rotate(45deg);border-radius:2px}
/* team as a perforated stamp */
.ivA-stamp{position:relative;margin:20px 6px 0;transform:rotate(-1.2deg);cursor:pointer;transition:transform .45s var(--spring)}
.ivA-stamp:active{transform:rotate(-1.2deg) scale(.97)}
.ivA-perf{padding:8px;background:var(--stampbg);-webkit-mask:radial-gradient(circle at 50% 50%,transparent 3.6px,#000 4.2px) -5px -5px/10px 10px repeat,linear-gradient(#000 0 0) 5px 5px/calc(100% - 10px) calc(100% - 10px) no-repeat;mask:radial-gradient(circle at 50% 50%,transparent 3.6px,#000 4.2px) -5px -5px/10px 10px repeat,linear-gradient(#000 0 0) 5px 5px/calc(100% - 10px) calc(100% - 10px) no-repeat;filter:drop-shadow(0 8px 18px rgba(0,0,0,.45))}
.ivA-cov{position:relative;height:118px;background:center/cover;overflow:hidden}
.ivA-cov::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0) 35%,rgba(0,0,0,.72))}
.ivA-ct{position:absolute;left:14px;right:60px;bottom:11px;z-index:1;display:flex;flex-direction:column;gap:2px;color:#fff}
.ivA-ct b{font:700 19px var(--sysd)}.ivA-ct span{font-size:13px;opacity:.82}
.ivA-stamp>.ivA-seal{position:absolute;right:10px;bottom:-14px;z-index:2;box-shadow:0 6px 14px rgba(0,0,0,.4)}
.ivA-stamp>.ivA-seal.land{animation:ivA-stamp .52s cubic-bezier(.3,1.45,.5,1) both}
.ivA-stamp>.ivA-seal.land::before{content:"";position:absolute;inset:-6px;border-radius:8px;background:rgba(184,40,31,.35);animation:ivA-bleed .5s .18s ease-out both}
@keyframes ivA-stamp{0%{transform:rotate(-14deg) scale(1.7);opacity:0}55%{opacity:1}100%{transform:rotate(var(--r)) scale(1);opacity:1}}
@keyframes ivA-bleed{from{opacity:.9;transform:scale(.8)}to{opacity:0;transform:scale(1.5)}}
.ivA-stamp.dead .ivA-perf{filter:grayscale(1) brightness(.7) drop-shadow(0 8px 18px rgba(0,0,0,.45))}
.ivA-post{position:absolute;left:50%;top:50%;transform:translate(-50%,-50%) rotate(-12deg);padding:6px 14px;border:2.5px solid rgba(242,235,223,.85);border-radius:10px;font:800 16px var(--sysd);letter-spacing:2px;color:rgba(242,235,223,.92)}
/* facts — inset group, LabeledContent rows */
.ivA-g{border-radius:22px;background:var(--cd);overflow:hidden}
.ivA-facts{margin-top:26px}
.ivA-r{display:flex;align-items:center;justify-content:space-between;gap:12px;width:100%;min-height:50px;padding:0 16px;border:0;background:none;color:inherit;font:inherit;text-align:left;box-sizing:border-box}
.ivA-r+.ivA-r,.ivA-p+.ivA-p,.ivA-sr+.ivA-sr{box-shadow:inset 16px .5px 0 var(--cd),inset 0 .5px 0 var(--ln)}
.ivA-r>span:first-child:not(.tx){font-size:16px;color:var(--ik2)}
.ivA-r>b{font:500 16px var(--sys);text-align:right}
.ivA-club,.ivA-link{cursor:pointer;justify-content:flex-start;min-height:56px}
.ivA-club img{width:30px;height:30px;border-radius:8px;object-fit:cover;flex:0 0 auto}
.ivA-club .tx,.ivA-link .tx{flex:1;min-width:0;font:500 16px var(--sys);display:flex;flex-direction:column;gap:2px}
.ivA-club .tx b{font:600 16px var(--sys)}.ivA-club .tx span{font-size:14px;color:var(--ik3)}
.ivA-club>svg:last-child,.ivA-link>svg:last-child{color:var(--ik3)}
.ivA-link>svg:first-child{color:var(--acc)}
.ivA-avs{display:inline-flex;align-items:center}
.ivA-avs img,.ivA-avs u{width:26px;height:26px;border-radius:50%;object-fit:cover;margin-left:-7px;border:2px solid var(--cd);background:var(--cd2);box-sizing:content-box;flex:0 0 auto}
.ivA-avs>:first-child{margin-left:0}
.ivA-avs u{width:22px;height:22px;border:1.5px dashed var(--ik3);background:none;margin-left:-3px}
.ivA-avs img.drop{animation:ivA-drop .5s cubic-bezier(.3,1.45,.5,1) both}
@keyframes ivA-drop{from{transform:translateY(-14px) scale(.4);opacity:0}to{transform:none;opacity:1}}
.ivA-avs em{font-style:normal;margin-left:10px;font:600 16px var(--sys);font-variant-numeric:tabular-nums}
/* actions — §7 Decision Card: two equal actions, primary trailing */
.ivA-acts.dock-legal{padding:10px 20px 4px}
.ivA-den{position:absolute;left:12px;top:10px;z-index:1;font:900 17px/1 var(--serif);color:#fff;letter-spacing:.5px;text-shadow:0 1px 6px rgba(0,0,0,.5)}
.ivA-pair{display:grid;grid-template-columns:1fr 1fr;gap:12px}
.ivA .btn{height:54px;width:100%;margin:0;border-radius:27px;font:600 17px var(--sys)}
.ivA .btn.primary{background:#F8F3EA;color:#15110D}
.ivA .btn.primary[disabled]{opacity:.35}
.ivA-no{background:rgba(242,235,223,.12);color:var(--ik)}
.ivA .btn.secondary{background:rgba(242,235,223,.1);color:var(--ik2)}
.ivA-cap{margin:12px 0 0;text-align:center;font-size:13px;color:var(--ik3)}
.ivA .btn.busy{position:relative}
.ivA .btn.busy::after{content:"";position:absolute;left:50%;top:50%;width:20px;height:20px;margin:-10px;border-radius:50%;border:2.5px solid rgba(21,17,13,.25);border-top-color:#15110D;animation:ivA-spin .7s linear infinite}
@keyframes ivA-spin{to{transform:rotate(360deg)}}
/* send flow */
.ivA-in{animation:ivA-in .38s cubic-bezier(.2,.9,.25,1) both}.ivA-out{animation:ivA-out .38s cubic-bezier(.2,.9,.25,1) both}
@keyframes ivA-in{from{transform:translateX(36%);opacity:0}to{transform:none;opacity:1}}
@keyframes ivA-out{from{transform:translateX(-24%);opacity:0}to{transform:none;opacity:1}}
.ivA-search{display:flex;align-items:center;gap:8px;height:44px;padding:0 14px;border-radius:22px;background:rgba(118,118,128,.24);color:var(--ik3)}
.ivA-search input{flex:1;min-width:0;border:0;background:none;color:var(--ik);font:400 17px var(--sys);outline:none}
.ivA-seatbar{display:flex;align-items:center;justify-content:space-between;gap:12px;margin-top:18px;padding:16px;border-radius:22px;background:var(--cd)}
.ivA-seatbar .tx{display:flex;flex-direction:column;gap:3px;min-width:0}
.ivA-seatbar .tx b{font:600 17px var(--sys)}.ivA-seatbar .tx span{font-size:14px;color:var(--ik2)}
.ivA-seatbar .ivA-avs img,.ivA-seatbar .ivA-avs u{width:34px;height:34px}.ivA-seatbar .ivA-avs u{width:30px;height:30px}
.ivA-seatbar .ivA-avs em{display:none}
.ivA-lab{display:flex;align-items:baseline;justify-content:space-between;margin:30px 4px 10px;font:700 21px var(--sysd)}
.ivA-lab small{font:500 14px var(--sys);color:var(--ik3)}
.ivA-p{display:flex;align-items:center;padding-left:16px}
.ivA-p.off{opacity:.42}
.ivA-pav{flex:0 0 auto;width:46px;height:46px;padding:0;border:0;border-radius:50%;background:none;cursor:pointer}
.ivA-pav img{width:46px;height:46px;border-radius:50%;object-fit:cover;display:block}
.ivA-pick{flex:1;min-width:0;display:flex;align-items:center;gap:12px;min-height:70px;padding:10px 16px 10px 14px;border:0;background:none;color:inherit;text-align:left;font:inherit;cursor:pointer}
.ivA-pick .tx,.ivA-opt .tx,.ivA-sr .tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:3px}
.ivA-pick .tx b,.ivA-opt .tx b,.ivA-sr .tx b{font:600 16px var(--sys)}
.ivA-pick .tx span,.ivA-opt .tx span{font-size:14px;color:var(--ik3);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.ivA-ck{flex:0 0 auto;width:26px;height:26px;border-radius:50%;border:2px solid var(--ik3);display:grid;place-items:center;color:#15110D;transition:all .25s cubic-bezier(.3,1.45,.5,1)}
.ivA-ck.on{background:var(--acc);border-color:var(--acc);transform:scale(1.06)}
.ivA-sr{display:flex;align-items:center;gap:14px;min-height:70px;padding:10px 16px}
.ivA-sr .tx>span{display:flex;align-items:center;gap:6px;font-size:14px;color:var(--ik3);white-space:nowrap}
.ivA-sr .tx em{font-style:normal}
.ivA-wd{flex:0 0 auto;height:34px;padding:0 16px;border:0;border-radius:17px;background:rgba(242,235,223,.1);color:var(--ik);font:600 14px var(--sys);cursor:pointer}
.ivA-dot{display:inline-flex;align-items:center;gap:6px;white-space:nowrap;color:var(--ik2);font-size:14px}
.ivA-dot i{width:8px;height:8px;border-radius:50%;background:var(--c);flex:0 0 auto}
.ivA-gap{margin-top:28px}
.ivA-to{display:flex;align-items:center;margin-top:6px}
.ivA-to button{padding:0;border:0;background:none;margin-left:-9px;cursor:pointer}.ivA-to button:first-child{margin-left:0}
.ivA-to img{width:36px;height:36px;border-radius:50%;object-fit:cover;border:2px solid #1B1611;display:block}
.ivA-to span{margin-left:12px;font-size:16px;color:var(--ik2)}
.ivA-opt{min-height:64px;cursor:pointer}
.ivA-tick{color:var(--acc);display:grid}
.ivA-seg{position:relative;display:grid;grid-template-columns:repeat(3,1fr);padding:3px;border-radius:14px;background:rgba(118,118,128,.24)}
.ivA-thumb{position:absolute;top:3px;bottom:3px;left:3px;width:calc((100% - 6px) / 3);border-radius:11px;background:#5B5148;transform:translateX(calc(100% * var(--i)));transition:transform .32s cubic-bezier(.3,1.2,.5,1);box-shadow:0 3px 8px rgba(0,0,0,.25)}
.ivA-seg button{position:relative;z-index:1;height:36px;border:0;background:none;color:var(--ik);font:500 15px var(--sys);cursor:pointer}
.ivA-seg button.on{font-weight:600}
.ivA-foot{margin:8px 16px 0;font-size:13px;color:var(--ik3)}
.ivA-foot.err{color:var(--acc)}
.ivA-cnt{text-align:right;font-variant-numeric:tabular-nums}
.ivA-msg{padding:14px 16px}
.ivA-msg textarea,.ivA-msg input{width:100%;border:0;background:none;color:var(--ik);font:400 17px/1.4 var(--sys);resize:none;outline:none;min-height:48px;padding:0}
.ivA-code input{min-height:30px;font:600 20px var(--mono,ui-monospace);letter-spacing:1px}
.ivA-prev{border-radius:30px;background:#15110D;box-shadow:inset 0 0 0 .5px var(--ln),0 18px 40px rgba(0,0,0,.35);padding:24px 16px 18px;pointer-events:none}
.ivA-prev .ivA-big{width:68px;height:68px}
.ivA-prev .ivA-g{background:var(--cd)}
.ivA-ghost{margin-top:20px;opacity:.9}.ivA-ghost .btn{display:grid;place-items:center;height:46px}
.ivA .btn.ivA-sent{background:var(--jade);color:#0E2A22;display:flex;align-items:center;justify-content:center;gap:8px}
.ivA-prof{display:flex;flex-direction:column;align-items:center;text-align:center}
.ivA-prof>.ivA-lab,.ivA-prof>.ivA-g,.ivA-prof>.ivA-seals{align-self:stretch;text-align:left}
.ivA-pfav{width:96px;height:96px;border-radius:50%;object-fit:cover;background:var(--cd2)}
.ivA-pn{margin-top:12px;font:700 26px var(--sysd)}
.ivA-pc{margin-top:4px;font-size:15px;color:var(--ik2)}
.ivA-stats{display:grid;grid-template-columns:repeat(3,1fr);align-self:stretch;margin-top:26px}
.ivA-stats div{display:flex;flex-direction:column;align-items:center;gap:4px}
.ivA-stats b{font:700 30px/1 var(--sysd);font-variant-numeric:tabular-nums}
.ivA-stats span{font-size:13px;color:var(--ik3)}
.ivA-seals{display:flex;gap:14px;padding:18px 16px;border-radius:22px;background:var(--cd)}
/* list row (通知 / 我的队伍) */
.ivA-mt{margin:8px 20px 6px}
.ivA-mt .ivA-lab{margin-top:14px}
.ivA-row{display:flex;align-items:center;gap:14px;width:100%;min-height:72px;padding:12px 16px;border:0;background:none;color:var(--ik);text-align:left;font:inherit;cursor:pointer;box-sizing:border-box}
.ivA-row>img{width:46px;height:46px;border-radius:50%;object-fit:cover;flex:0 0 auto}
.ivA-row .tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:4px}
.ivA-row .tx b{font:600 16px var(--sys)}.ivA-row .tx span{font-size:14px;color:var(--ik3);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.ivA-row .rt{flex:0 0 auto;display:flex;flex-direction:column;align-items:flex-end;gap:4px}
.ivA-row .rt small{font-size:13px;color:var(--ik3)}
/* chat invite (Discord invite embed) */
.ivA-chat{width:250px;border-radius:20px;overflow:hidden;background:var(--cd);box-shadow:inset 0 0 0 .5px var(--ln);cursor:pointer;color:var(--ik);transition:transform .25s var(--spring)}
.ivA-chat:active{transform:scale(.97)}
.ivA-chat .cv{position:relative;height:92px;background:center/cover}
.ivA-chat .cv .ivA-seal{position:absolute;right:12px;bottom:-12px;box-shadow:0 4px 10px rgba(0,0,0,.35)}
.ivA-chat .bd{display:flex;flex-direction:column;gap:3px;padding:14px 14px 12px}
.ivA-chat small{font:700 11px var(--sys);letter-spacing:.6px;color:var(--acc)}
.ivA-chat b{font:700 17px var(--sysd)}
.ivA-chat .bd>span{font-size:13px;color:var(--ik2)}
.ivA-chat .ft{display:flex;align-items:center;justify-content:space-between;margin-top:10px}
.ivA-chat .ivA-avs img,.ivA-chat .ivA-avs u{width:22px;height:22px}.ivA-chat .ivA-avs u{width:18px;height:18px}
.ivA-chat .ivA-avs em{font-size:13px;color:var(--ik2);margin-left:8px}
.ivA-chat .go{display:inline-grid;place-items:center;min-width:64px;height:32px;padding:0 14px;border-radius:16px;background:#F8F3EA;color:#15110D;font:600 14px var(--sys)}
.ivA-chat .go:has(.ivA-dot){background:none;padding:0;min-width:0}
/* roam map pin */
.ivA-pin{position:absolute;left:226px;top:292px;z-index:30;display:flex;flex-direction:column;align-items:center;gap:6px;padding:0;border:0;background:none;cursor:pointer;transform:translate(-50%,-100%);animation:ivA-pinin .6s cubic-bezier(.3,1.45,.5,1) .3s both}
.ivA-pin .av{position:relative;width:54px;height:54px;border-radius:50% 50% 50% 4px;transform:rotate(-45deg);background:#FF6F61;display:grid;place-items:center;box-shadow:0 8px 18px rgba(0,0,0,.45)}
.ivA-pin .av img{width:46px;height:46px;border-radius:50%;object-fit:cover;transform:rotate(45deg)}
.ivA-pin .av .ivA-seal{position:absolute;right:-8px;top:-8px;transform:rotate(37deg)}
.ivA-pin .lb{order:-1;display:flex;flex-direction:column;align-items:center;padding:7px 12px;border-radius:14px;background:rgba(27,22,17,.82);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);border:.5px solid var(--ln);color:var(--ik);white-space:nowrap}
.ivA-pin .lb b{font:600 14px var(--sys)}.ivA-pin .lb small{font-size:12px;color:var(--ik2)}
@keyframes ivA-pinin{from{transform:translate(-50%,-140%) scale(.6);opacity:0}to{transform:translate(-50%,-100%);opacity:1}}
.ivA-pin::after{content:"";position:absolute;left:50%;bottom:-8px;width:18px;height:6px;margin-left:-9px;border-radius:50%;background:rgba(0,0,0,.35);filter:blur(2px)}
/* push banner */
.ivA-ban{position:absolute;left:10px;right:10px;top:8px;z-index:400;display:flex;align-items:center;gap:12px;padding:12px 14px;border:.5px solid rgba(255,255,255,.14);border-radius:26px;background:rgba(40,34,28,.72);backdrop-filter:blur(30px) saturate(180%);-webkit-backdrop-filter:blur(30px) saturate(180%);color:var(--ik);text-align:left;font:inherit;cursor:pointer;box-shadow:0 14px 40px rgba(0,0,0,.45);transform:translateY(-130%);transition:transform .55s cubic-bezier(.3,1.25,.5,1)}
.ivA-ban.on{transform:translateY(46px)}
.ivA-ban .ic{position:relative;flex:0 0 auto;width:40px;height:40px}
.ivA-ban .ic img{width:40px;height:40px;border-radius:50%;object-fit:cover}
.ivA-ban .ic i{position:absolute;right:-3px;bottom:-3px;width:18px;height:18px;border-radius:6px;background:var(--seal);color:#fff;display:grid;place-items:center;border:1.5px solid #28221C}
.ivA-ban .tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:1px}
.ivA-ban .hd{display:flex;justify-content:space-between;align-items:baseline}
.ivA-ban .hd b{font:600 15px var(--sys)}.ivA-ban .hd small{font-size:13px;color:var(--ik2)}
.ivA-ban .t1{font-size:15px}.ivA-ban .t2{font-size:14px;color:var(--ik2);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
@media (prefers-reduced-motion:reduce){.ivA-stamp>.ivA-seal.land,.ivA-avs img.drop,.ivA-in,.ivA-out,.ivA-pin{animation-duration:.01s!important}.ivA-ban{transition-duration:.2s}}
`;
  document.head.appendChild(st);
})(window.Proto);
