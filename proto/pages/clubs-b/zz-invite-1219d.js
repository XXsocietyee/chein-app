/* clubs-b · 组队邀请 (12-19 owner round 3, handoff/DESIGN-STANDARD-1219.md §4).
   1. Received invitation — a centred card (never a page), from a notification, the 组队邀请 list or the roam map:
      inviter avatar large + name + 邀请你加入, the inviter's message as a quote bubble, team / topic cover, chapter,
      date-time, members n/4, club (→ club-detail), primary 加入 (white) + 婉拒, expiry caption.
      References: Runbuds "Let's run" invite, Finch goal-buddy invite (FROM + message bubble), Discord server invite card,
      ChatGPT "Alex invited you" sheet.
   2. Send invitations — D sheet that advances in place (× leading, same spot on every step; back chevron next to it on step 2; no step pills):
      pick people (search + suggested, Strava find-friends), invitee profile as a layered C sheet, then session + chapter,
      personal message ≤ 50 chars and a live preview of what the invitee sees.
   3. 组队邀请 page (F) — 收到 / 发出; sent rows show 待回复 / 已加入 / 已婉拒 / 已过期 as dot + word, 撤回 on pending rows.
   Mini-program words (XXsocietyee/chengyin chengyinhub-xcx, read-only): pages/team/join (接受邀请并加入, 队伍已满,
   队伍已结束, 去买这一场的票, 仅邀请 / 公开招募, 邀请到期 → team-seats.js 「… 到期」 / 邀请已失效), pages/team/detail
   (邀请队友, 队伍邀请码), pages/coop/invite (邀请语, 已选 n). The personal message, chapter choice, preview, invitee
   profile and the sent list are new (the mini-program shares a link / code only). */
(function (P) {
  'use strict';
  const esc = P.esc;
  const I = P.icon;
  const L = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh);
  const T = (pair) => L(pair[0], pair[1]);
  const AV = (n) => (n.indexOf('/') >= 0 ? n : 'assets/clubs-b/' + n);

  const TEAM = { name: ['三队 · 苏河', 'Team 3 · Suhe'], topic: ['外滩夜行 · 霓虹拾光', 'Bund Night Walk · Neon'], cover: 'assets/fe-night.jpg', seats: 4,
    members: ['memoji-2.webp', 'memoji-1.webp', 'assets/avatar.jpg'] };
  const SESSIONS = [
    { id: 'x1', d: ['12月20日 周六', 'Sat, Dec 20'], t: '19:30', where: ['外白渡桥北', 'Garden Bridge north'] },
    { id: 'x2', d: ['12月21日 周日', 'Sun, Dec 21'], t: '14:00', where: ['外白渡桥北', 'Garden Bridge north'] },
    { id: 'x3', d: ['12月27日 周六', 'Sat, Dec 27'], t: '19:30', where: ['苏河湾', 'Suhe Bay'] },
  ];
  const CHAPTERS = [['第一章 · 外白渡桥', 'Ch. 1 · Garden Bridge'], ['第二章 · 苏河夜航', 'Ch. 2 · Suhe by night'], ['第三章 · 天后宫', 'Ch. 3 · Tianhou Temple']];
  const PEOPLE = [
    { id: 'u1', n: ['小满', 'Xiaoman'], av: 'memoji-3.webp', plays: 23, km: 64, together: 3, clubs: ['c1', 'c2'], city: ['上海 · 虹口', 'Shanghai · Hongkou'], sug: true },
    { id: 'u2', n: ['Kiki', 'Kiki'], av: 'assets/treasure-hunter.jpg', plays: 11, km: 31, together: 2, clubs: ['c1'], city: ['上海 · 黄浦', 'Shanghai · Huangpu'], sug: true },
    { id: 'u3', n: ['周屿', 'Zhou Yu'], av: 'assets/city-camera.jpg', plays: 37, km: 102, together: 1, clubs: ['c2'], city: ['上海 · 静安', 'Shanghai · Jing’an'], sug: true },
    { id: 'u4', n: ['许棠', 'Xu Tang'], av: 'assets/flavor-tour.jpg', plays: 8, km: 19, together: 0, clubs: ['c1'], city: ['上海 · 徐汇', 'Shanghai · Xuhui'] },
    { id: 'u5', n: ['夜猫子', 'Night Owl'], av: 'assets/fe-night.jpg', plays: 15, km: 40, together: 0, clubs: ['c1'], city: ['上海 · 普陀', 'Shanghai · Putuo'] },
    { id: 'u6', n: ['Leo', 'Leo'], av: 'd_profile.webp', plays: 4, km: 9, together: 0, clubs: ['c1'], city: ['上海 · 浦东', 'Shanghai · Pudong'] },
  ];
  const CLUBS = { c1: { n: ['外滩夜行俱乐部', 'Bund Night Walk Club'], logo: 'assets/fe-night.jpg', m: 26 }, c2: { n: ['苏州河摄影社', 'Suzhou Creek Photo Club'], logo: 'assets/shanghai-slice.jpg', m: 58 } };
  const OPEN_SEATS = TEAM.seats - TEAM.members.length + 1; // 2/4 → leader + one member; two open seats
  const personOf = (id) => PEOPLE.find((x) => x.id === id);

  // received (to me) and sent (by me)
  const RECEIVED = [
    { id: 'r1', from: { n: ['林夏', 'Lin Xia'], av: 'memoji-2.webp' }, msg: ['周六晚上一起走外滩，缺一个会拍照的！', 'Walking the Bund Saturday night — we need a photographer!'], session: 0, chapter: 1, st: 'pending', exp: ['23 小时后过期', 'Expires in 23 h'], when: ['10 分钟前', '10 min ago'] },
    { id: 'r2', from: { n: ['老周', 'Lao Zhou'], av: 'assets/city-camera.jpg' }, msg: ['', ''], session: 2, chapter: 2, st: 'expired', exp: ['已过期', 'Expired'], when: ['12月12日', 'Dec 12'] },
  ];
  const SENT = [
    { id: 's1', to: 'u1', session: 0, chapter: 1, st: 'pending', when: ['2 小时前', '2 h ago'] },
    { id: 's2', to: 'u3', session: 0, chapter: 1, st: 'pending', when: ['昨天', 'Yesterday'] },
    { id: 's3', to: 'u2', session: 0, chapter: 1, st: 'joined', when: ['昨天', 'Yesterday'] },
    { id: 's4', to: 'u4', session: 1, chapter: 0, st: 'declined', when: ['12月14日', 'Dec 14'] },
    { id: 's5', to: 'u5', session: 2, chapter: 2, st: 'expired', when: ['12月10日', 'Dec 10'] },
  ];
  const SENT_ST = { pending: [['待回复', 'Pending'], '#FF9F0A'], joined: [['已加入', 'Joined'], '#30D158'], declined: [['已婉拒', 'Declined'], '#8E8E93'], expired: [['已过期', 'Expired'], '#636366'], withdrawn: [['已撤回', 'Withdrawn'], '#636366'] };
  const dot = (c, w) => P.c7.badge(c, w); // §7 · kobra Badge (dot + word)
  const when = (s) => `${T(SESSIONS[s].d)} ${SESSIONS[s].t}`;

  /* ---------- the invitation card (shared by the received card and the sender's preview) ---------- */
  function inviteBody(o) {
    const s = SESSIONS[o.session];
    const filled = TEAM.members.length + (o.joined ? 1 : 0);
    // §7 · bencho Avatar group (empty seats dashed; spreads on press — transitions.dev Avatar group hover)
    const avs = P.c7.avatars(TEAM.members.map(AV).concat(o.joined ? [AV('assets/avatar.jpg')] : []), { max: 4, size: 26, empty: Math.max(0, TEAM.seats - filled), rim: 'var(--sheet-bg,#1C1C1E)' });
    const club = CLUBS.c1;
    return `<div class="ivx-from">${o.kicker ? `<span class="ivx-k">${esc(o.kicker)}</span>` : ''}<img class="ivx-big" src="${AV(o.from.av)}" alt=""><b>${esc(T(o.from.n))}</b><span>${L('邀请你加入', 'invited you to join')}</span></div>
      ${T(o.msg) ? `<div class="ivx-quote">${esc(T(o.msg))}</div>` : ''}
      <div class="ivx-team"${o.preview ? '' : ' data-push="team-detail"'} role="${o.preview ? 'img' : 'button'}"><img src="${TEAM.cover}" alt=""><div class="ivx-tt"><b>${esc(T(TEAM.name))}</b><span>${esc(T(TEAM.topic))}</span></div></div>
      <div class="ivx-facts"><div><span>${L('场次', 'Session')}</span><b>${esc(T(s.d))} ${s.t}</b></div><div><span>${L('章节', 'Chapter')}</span><b>${esc(T(CHAPTERS[o.chapter]))}</b></div><div><span>${L('队员', 'Team')}</span><b class="ivx-avs">${avs}<em>${filled}/${TEAM.seats}</em></b></div></div>
      <button type="button" class="ivx-club"${o.preview ? ' tabindex="-1"' : ' data-push="club-detail" data-params=\'{"id":"c1"}\''}><img src="${club.logo}" alt=""><span>${esc(T(club.n))}</span>${I('chev', 13)}</button>`;
  }

  P.sheets.teamInviteCard = () => {
    const r = RECEIVED.find((x) => x.id === (P.__ivxR || 'r1')) || RECEIVED[0];
    const joined = r.st === 'joined';
    const dead = r.st === 'expired' || r.st === 'full';
    const acts = joined
      ? `<button type="button" class="btn primary" data-push="team-detail">${L('查看队伍', 'View team')}</button>`
      : dead ? `<button type="button" class="btn secondary" disabled aria-disabled="true">${r.st === 'full' ? L('队伍已满', 'Team is full') : L('邀请已失效', 'Invitation expired')}</button>`
        : r.st === 'ticket' ? `<button type="button" class="btn primary" data-push="topic-detail">${L('去买这一场的票', 'Get a ticket for this session')}</button><button type="button" class="btn ivx-ghost" data-ivx="decline">${L('婉拒', 'Decline')}</button>`
          // §7 · affectui Decision Card — two equal actions, primary trailing (iOS order)
          : `<div class="ivx-pair"><button type="button" class="btn ivx-no" data-ivx="decline">${L('婉拒', 'Decline')}</button><button type="button" class="btn primary" data-ivx="accept">${L('加入', 'Join')}</button></div>`;
    const cap = joined ? L('你已加入 · 开局前可在队伍里退出', 'You’re in · you can leave before it starts') : r.st === 'ticket' ? L('加入前需要这一场的票', 'You need a ticket for this session') : T(r.exp);
    return { pop: true, html: `<div class="ivx c7-pop" data-ivx-card>${inviteBody({ kicker: L(`组队邀请 · ${T(r.when)}`, `Team invite · ${T(r.when)}`), from: r.from, msg: r.msg, session: r.session, chapter: r.chapter, joined })}<div class="ivx-acts">${acts}</div><p class="ivx-cap">${esc(cap)}</p></div>` };
  };

  /* ---------- send flow (D, advances in place) ---------- */
  const SD = { step: 1, sel: [], q: '', session: 0, chapter: 1, msg: '' };
  P.__ivxSD = SD;
  const hd = (title, back) => `<div class="ivs-hd"><span class="ivs-lead"><button type="button" class="ivs-x" data-close aria-label="关闭">${I('xmark', 16)}</button>${back ? `<button type="button" class="ivs-b" data-ivs="back" aria-label="${esc(L('返回', 'Back'))}">${I('back', 18)}</button>` : ''}</span><b>${esc(title)}</b><span></span></div>`;
  function personRow(x) {
    const on = SD.sel.includes(x.id);
    const full = !on && SD.sel.length >= OPEN_SEATS;
    const sub = x.together ? L(`一起玩过 ${x.together} 次 · ${CLUBS[x.clubs[0]].n[0]}`, `Played together ${x.together}× · ${CLUBS[x.clubs[0]].n[1]}`) : L(`${x.plays} 场 · ${CLUBS[x.clubs[0]].n[0]}`, `${x.plays} plays · ${CLUBS[x.clubs[0]].n[1]}`);
    return `<div class="ivs-p${full ? ' off' : ''}" data-ivs-name="${esc(x.n.join(' '))}"><button type="button" class="ivs-av" data-ivs="profile" data-id="${x.id}" aria-label="${esc(L(`查看${x.n[0]}的主页`, `Open ${x.n[1]}’s profile`))}"><img src="${AV(x.av)}" alt=""></button><button type="button" class="ivs-pick" data-ivs="toggle" data-id="${x.id}" role="checkbox" aria-checked="${on}"${full ? ' aria-disabled="true"' : ''}><span class="tx"><b>${esc(T(x.n))}</b><span>${esc(sub)}</span></span><span class="ivs-ck${on ? ' on' : ''}">${on ? I('check', 14) : ''}</span></button></div>`;
  }
  P.sheets.teamInviteSend = () => {
    if (SD.step === 1) {
      const chosen = SD.sel.length ? `<div class="ivs-chosen">${SD.sel.map((id) => { const x = personOf(id); return `<button type="button" data-ivs="toggle" data-id="${id}" aria-label="${esc(L(`取消选择${x.n[0]}`, `Remove ${x.n[1]}`))}"><img src="${AV(x.av)}" alt=""><span>${esc(T(x.n))}</span><i>${I('xmark', 10)}</i></button>`; }).join('')}</div>` : '';
      const sug = PEOPLE.filter((x) => x.sug).map(personRow).join('');
      const rest = PEOPLE.filter((x) => !x.sug).map(personRow).join('');
      const body = `${hd(L('邀请队友', 'Invite teammates'))}
        <div class="ivs-q">${I('search', 16)}<input type="search" data-no-dirty data-ivs-q value="${esc(SD.q)}" placeholder="${esc(L('搜索昵称', 'Search by name'))}" aria-label="${esc(L('搜索昵称', 'Search by name'))}"></div>
        <p class="ivs-seat">${esc(L(`${T(TEAM.name)} · 还剩 ${OPEN_SEATS - SD.sel.length} 个空位`, `${T(TEAM.name)} · ${OPEN_SEATS - SD.sel.length} open seat${OPEN_SEATS - SD.sel.length === 1 ? '' : 's'}`))}</p>
        ${chosen}
        <div class="ivs-lab">${L('推荐', 'Suggested')}</div><div class="ivs-g">${sug}</div>
        <div class="ivs-lab">${L('俱乐部成员', 'Club members')}</div><div class="ivs-g">${rest}</div>
        <button type="button" class="ivs-share" data-ivs="share">${I('share', 18)}<span>${L('分享邀请链接', 'Share invite link')}</span>${I('chev', 13)}</button>`;
      const n = SD.sel.length;
      return { tall: true, html: `<div class="ivs-root">${body}</div><div class="dock-legal"><button type="button" class="btn primary" data-ivs="next"${n ? '' : ' disabled aria-disabled="true"'}>${n ? L(`下一步 · ${n} 人`, `Next · ${n}`) : L('下一步', 'Next')}</button></div>` };
    }
    const sess = SESSIONS.map((s, i) => `<button type="button" class="ivs-opt" role="radio" aria-checked="${SD.session === i}" data-ivs="session" data-i="${i}"><span class="tx"><b>${esc(T(s.d))} ${s.t}</b><span>${esc(T(s.where))}</span></span><span class="ivs-rd${SD.session === i ? ' on' : ''}"></span></button>`).join('');
    const chap = `<div class="ivs-seg" role="radiogroup">${CHAPTERS.map((c, i) => `<button type="button" role="radio" aria-checked="${SD.chapter === i}" class="${SD.chapter === i ? 'on' : ''}" data-ivs="chapter" data-i="${i}">${esc(L(['第一章', '第二章', '第三章'][i], ['Ch. 1', 'Ch. 2', 'Ch. 3'][i]))}</button>`).join('')}</div><p class="ivs-sub">${esc(T(CHAPTERS[SD.chapter]))}</p>`;
    const to = SD.sel.map(personOf);
    const toLine = `<div class="ivs-to">${to.map((x) => `<img src="${AV(x.av)}" alt="">`).join('')}<span>${esc(L(`发给 ${to.map((x) => x.n[0]).join('、')}`, `To ${to.map((x) => x.n[1]).join(', ')}`))}</span></div>`;
    const msg = `<div class="ivs-msg"><textarea data-ivs-msg maxlength="50" rows="2" placeholder="${esc(L('说一句话（可选）', 'Add a note (optional)'))}" aria-label="${esc(L('留言', 'Message'))}">${esc(SD.msg)}</textarea><span data-ivs-cnt>${SD.msg.length}/50</span></div>`;
    const prev = `<div class="ivs-prev" data-ivs-prev aria-label="${esc(L('对方看到的邀请', 'What they’ll see'))}">${inviteBody({ from: { n: ['阿柚', 'Ayou'], av: 'memoji-1.webp' }, msg: [SD.msg, SD.msg], session: SD.session, chapter: SD.chapter, preview: true })}</div>`;
    const body = `${hd(L('邀请设置', 'Invitation'), true)}${toLine}<div class="ivs-lab">${L('场次', 'Session')}</div><div class="ivs-g">${sess}</div><div class="ivs-lab">${L('章节', 'Chapter')}</div>${chap}<div class="ivs-lab">${L('留言', 'Message')}</div>${msg}<div class="ivs-lab">${L('对方看到的', 'They’ll see')}</div>${prev}`;
    return { tall: true, html: `<div class="ivs-root">${body}</div><div class="dock-legal"><button type="button" class="btn primary" data-ivs="send">${esc(L(`发送邀请 · ${to.length} 人`, `Send · ${to.length}`))}</button></div>` };
  };
  P.sheets.inviteeProfile = () => {
    const x = personOf(P.__ivxWho || 'u1');
    const on = SD.sel.includes(x.id);
    const full = !on && SD.sel.length >= OPEN_SEATS;
    const clubs = x.clubs.map((c) => `<button type="button" class="ivp-club" data-push="club-detail" data-params='{"id":"${c}"}'><img src="${CLUBS[c].logo}" alt=""><span class="tx"><b>${esc(T(CLUBS[c].n))}</b><span>${esc(L(`${CLUBS[c].m} 位成员`, `${CLUBS[c].m} members`))}</span></span>${I('chev', 13)}</button>`).join('');
    return { tall: true, title: '', html: `<div class="ivp"><img class="ivp-av" src="${AV(x.av)}" alt=""><b class="ivp-n">${esc(T(x.n))}</b><span class="ivp-c">${esc(T(x.city))}</span>
      <div class="ivp-stats"><div><b>${x.plays}</b><span>${L('场', 'Plays')}</span></div><div><b>${x.km}</b><span>${L('公里', 'km')}</span></div><div><b>${x.together}</b><span>${L('一起玩过', 'Together')}</span></div></div>
      <div class="ivs-lab">${L('俱乐部', 'Clubs')}</div><div class="ivs-g">${clubs}</div>
      <button type="button" class="ivp-home" data-push="user-profile" data-params='{"id":"${x.id}"}'>${L('查看完整主页', 'View full profile')}${I('chev', 13)}</button></div>
      <div class="dock-legal"><button type="button" class="btn ${on ? 'secondary' : 'primary'}" data-ivs="pick-close" data-id="${x.id}"${full ? ' disabled aria-disabled="true"' : ''}>${full ? L('没有空位了', 'No seats left') : on ? L('取消选择', 'Remove') : L('选为队友', 'Add to invite')}</button></div>` };
  };

  function repaint() {
    const el = document.getElementById('sheet');
    if (!el || !el.classList.contains('on') || !el.querySelector('.ivs-root')) { P.openSheet('teamInviteSend'); return; }
    const res = P.sheets.teamInviteSend();
    const tmp = document.createElement('div'); tmp.innerHTML = res.html;
    el.querySelector('.ivs-root').replaceWith(tmp.querySelector('.ivs-root'));
    const d0 = el.querySelector(':scope > .dock-legal'); const d1 = tmp.querySelector('.dock-legal');
    if (d1) { if (d0) d0.replaceWith(d1); else el.appendChild(d1); }
    if (P.ui && P.ui.initControls) P.ui.initControls(el);
  }
  const scrollTop = () => { const el = document.getElementById('sheet'); const sc = el && (el.querySelector('.dock-scroll') || el); if (sc) sc.scrollTop = 0; };
  P.openTeamInvite = () => { SD.step = 1; SD.sel = []; SD.q = ''; SD.msg = ''; P.openSheet('teamInviteSend'); };
  // the old share-only sheet name keeps working: every 邀请队友 button now opens the send flow
  P.sheets.teamInvite = () => { SD.step = 1; SD.sel = []; SD.q = ''; SD.msg = ''; return P.sheets.teamInviteSend(); };

  document.addEventListener('click', (e) => {
    const t = e.target.closest('[data-ivs],[data-ivx]');
    if (!t || !document.getElementById('phone').contains(t)) return;
    const a = t.dataset.ivs || t.dataset.ivx;
    if (t.getAttribute('aria-disabled') === 'true' && a !== 'profile') return;
    if (a === 'toggle') { const id = t.dataset.id; const i = SD.sel.indexOf(id); if (i >= 0) SD.sel.splice(i, 1); else if (SD.sel.length < OPEN_SEATS) SD.sel.push(id); P.haptic && P.haptic('selection'); repaint(); }
    else if (a === 'profile') { P.__ivxWho = t.dataset.id; P.openSheet('inviteeProfile'); }
    else if (a === 'pick-close') { const id = t.dataset.id; const i = SD.sel.indexOf(id); if (i >= 0) SD.sel.splice(i, 1); else if (SD.sel.length < OPEN_SEATS) SD.sel.push(id); P.closeTop(); setTimeout(repaint, 320); }
    else if (a === 'next') { if (!SD.sel.length) return; SD.step = 2; repaint(); scrollTop(); }
    else if (a === 'back') { SD.step = 1; repaint(); scrollTop(); }
    else if (a === 'session') { SD.session = +t.dataset.i; P.haptic && P.haptic('selection'); repaint(); }
    else if (a === 'chapter') { SD.chapter = +t.dataset.i; P.haptic && P.haptic('selection'); repaint(); }
    else if (a === 'share') { P.closeOverlays(); setTimeout(() => P.openSheet('share'), 280); }
    else if (a === 'send') {
      const n = SD.sel.length;
      SD.sel.forEach((id) => SENT.unshift({ id: 's' + Date.now() + id, to: id, session: SD.session, chapter: SD.chapter, st: 'pending', when: ['刚刚', 'Just now'] }));
      P.closeOverlays(); P.haptic && P.haptic('success');
      P.toast(L(`已发出 ${n} 份邀请`, `${n} invitation${n > 1 ? 's' : ''} sent`));
      const top = document.querySelector('#stack .screen:last-child');
      if (top && top.dataset.page === 'team-invites') setTimeout(() => P.nav.setState('sent'), 60);
    }
    else if (a === 'accept') {
      const r = RECEIVED.find((x) => x.id === (P.__ivxR || 'r1')); if (r) r.st = 'joined';
      t.disabled = true; t.textContent = L('加入中…', 'Joining…');
      // §7 · transitions.dev Success check — the card confirms in place before it closes
      const card = t.closest('[data-ivx-card]');
      setTimeout(() => { if (card) { card.insertAdjacentHTML('beforeend', `<div class="ivx-ok"><svg viewBox="0 0 52 52" width="64" height="64" aria-hidden="true"><circle cx="26" cy="26" r="24" fill="#30D158"/><path d="M15 27l7 7 15-16" fill="none" stroke="#000" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/></svg><b>${esc(L(`已加入「${TEAM.name[0]}」`, `Joined ${TEAM.name[1]}`))}</b></div>`); P.haptic && P.haptic('success'); } }, 450);
      setTimeout(() => { P.closeOverlays(); P.haptic && P.haptic('success'); setTimeout(() => P.openSheet('teamInviteCard'), 320); }, 1300);
    }
    else if (a === 'decline') {
      const r = RECEIVED.find((x) => x.id === (P.__ivxR || 'r1')); if (r) r.st = 'declined';
      P.closeOverlays(); P.toast(L('已婉拒', 'Declined'));
      const top = document.querySelector('#stack .screen:last-child');
      if (top && top.dataset.page === 'team-invites') setTimeout(() => P.nav.setState('normal'), 60);
    }
    else if (a === 'open') { P.__ivxR = t.dataset.id; P.openSheet('teamInviteCard'); }
    else if (a === 'withdraw') { P.__ivxW = t.dataset.id; const x = personOf((SENT.find((s) => s.id === t.dataset.id) || {}).to) || PEOPLE[0]; P.openDialog({ title: L(`撤回给${x.n[0]}的邀请？`, `Withdraw the invite to ${x.n[1]}?`), msg: L('对方将无法再加入', 'They won’t be able to join with it'), ok: L('撤回', 'Withdraw'), danger: true, alert: true, then: { ivxw: '1' } }); }
  });
  // A alert OK → withdraw (the framework passes unknown then-keys through as data attributes on the OK button)
  document.addEventListener('click', (e) => {
    const ok = e.target.closest('[data-ivxw]'); if (!ok) return;
    const s = SENT.find((x) => x.id === P.__ivxW); if (s) { s.st = 'withdrawn'; s.when = ['刚刚', 'Just now']; }
    setTimeout(() => { P.closeOverlays(); P.toast(L('已撤回', 'Withdrawn')); P.nav.setState('sent'); }, 30);
  });
  document.addEventListener('input', (e) => {
    const q = e.target.closest && e.target.closest('[data-ivs-q]');
    if (q) { SD.q = q.value; const k = q.value.trim().toLowerCase(); document.querySelectorAll('#sheet .ivs-p').forEach((r) => { r.hidden = !!k && !r.dataset.ivsName.toLowerCase().includes(k); }); return; }
    const m = e.target.closest && e.target.closest('[data-ivs-msg]');
    if (m) {
      SD.msg = m.value.slice(0, 50);
      const c = document.querySelector('#sheet [data-ivs-cnt]'); if (c) c.textContent = `${SD.msg.length}/50`;
      const pv = document.querySelector('#sheet [data-ivs-prev]');
      if (pv) { const q0 = pv.querySelector('.ivx-quote'); if (SD.msg) { if (q0) q0.textContent = SD.msg; else pv.querySelector('.ivx-from').insertAdjacentHTML('afterend', `<div class="ivx-quote">${esc(SD.msg)}</div>`); } else if (q0) q0.remove(); }
    }
  });

  /* ---------- 组队邀请 page (F) ---------- */
  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, { sent: P.stateNames.sent || '发出的', card: '收到的邀请卡', 'card-joined': '已加入', 'card-expired': '邀请已失效', 'card-full': '队伍已满', 'card-ticket': '需要先买票', send: '邀请队友', 'send-2': '邀请设置', profile: '对方主页' });
  P.page({
    id: 'team-invites', title: '组队邀请', area: '队伍', route: null,
    states: ['normal', 'sent', 'card', 'card-joined', 'card-expired', 'card-full', 'card-ticket', 'send', 'send-2', 'profile', 'loading', 'empty', 'error'],
    nav: () => ({ title: L('组队邀请', 'Team invites'), right: [{ icon: 'plus', label: L('邀请队友', 'Invite teammates'), on: { sheet: 'teamInvite' } }] }),
    render: ({ state, ui, params }) => {
      if (state === 'loading') return ui.skeleton('list');
      if (state === 'error') return ui.error({ title: L('没能加载邀请', 'Couldn’t load invites'), detail: L('检查网络后重试', 'Check your connection'), label: L('重试', 'Retry'), on: { state: 'normal' } });
      const sel = state === 'sent' || (params && params.tab === 1) ? 1 : 0;
      const seg = `<div class="ivl-seg">${ui.seg([L('收到', 'Received'), L('发出', 'Sent')], sel, 'ivl')}</div>`;
      if (state === 'empty') return seg + ui.empty({ icon: 'people', title: L('还没有组队邀请', 'No invites yet'), action: { label: L('邀请队友', 'Invite teammates'), on: { sheet: 'teamInvite' } } });
      const rec = RECEIVED.map((r) => {
        const st = r.st === 'pending' ? dot('#0A84FF', L('新邀请', 'New')) : r.st === 'joined' ? dot('#30D158', L('已加入', 'Joined')) : r.st === 'declined' ? dot('#8E8E93', L('已婉拒', 'Declined')) : dot('#636366', L('已过期', 'Expired'));
        // §7 · kobra Item + Badge
        return `<button type="button" class="c7-item ivl-it" data-ivx="open" data-id="${r.id}"><img class="c7-im" src="${AV(r.from.av)}" alt=""><span class="c7-it"><b>${esc(L(`${r.from.n[0]} 邀请你加入`, `${r.from.n[1]} invited you`))}</b><span><span class="c7-isub">${esc(`${T(TEAM.name)} · ${when(r.session)}`)}</span></span></span><span class="rt">${st}<small>${esc(T(r.when))}</small></span></button>`;
      }).join('');
      const sent = SENT.map((s) => {
        const x = personOf(s.to); const [w, c] = SENT_ST[s.st];
        return `<div class="ivl-row"><button type="button" class="ivl-av" data-ivs="profile" data-id="${x.id}" aria-label="${esc(T(x.n))}"><img src="${AV(x.av)}" alt=""></button><span class="tx"><b>${esc(T(x.n))}</b><span>${dot(c, T(w))}<em>·</em>${esc(`${when(s.session)}`)}</span></span>${s.st === 'pending' ? `<button type="button" class="ivl-wd" data-ivx="withdraw" data-id="${s.id}">${L('撤回', 'Withdraw')}</button>` : `<small class="ivl-t">${esc(T(s.when))}</small>`}</div>`;
      }).join('');
      return `${seg}${ui.pane('ivl', 0, `<div class="ivl-list c7-list">${rec}</div>`, sel)}${ui.pane('ivl', 1, `<div class="ivl-list">${sent}</div>`, sel)}`;
    },
    bind: (root, ctx) => {
      const s = ctx.state;
      const open = (fn) => setTimeout(() => { if (root.isConnected) fn(); }, 160);
      if (s.indexOf('card') === 0) { const r = RECEIVED[0]; r.st = { card: 'pending', 'card-joined': 'joined', 'card-expired': 'expired', 'card-full': 'full', 'card-ticket': 'ticket' }[s]; P.__ivxR = 'r1'; open(() => P.openSheet('teamInviteCard')); }
      if (s === 'send') open(() => P.openTeamInvite());
      if (s === 'send-2' || s === 'profile') open(() => { SD.step = s === 'send-2' ? 2 : 1; SD.sel = s === 'send-2' ? ['u1', 'u2'] : ['u1']; SD.msg = s === 'send-2' ? '周六晚上一起走外滩！' : ''; P.openSheet('teamInviteSend'); if (s === 'profile') setTimeout(() => { P.__ivxWho = 'u3'; P.openSheet('inviteeProfile'); }, 450); });
    },
  });

  /* ---------- entries: notification, roam map, team-detail ---------- */
  function entries() {
    const td = P.pages['team-detail'];
    if (td && td.render) {
      const r0 = td.render;
      td.render = (ctx) => String(r0(ctx)).replace(/(<button class="btn primary" style="flex:1\.4" data-sheet="teamInvite">邀请队友<\/button>[\s\S]*?<\/div>)/, `$1<button type="button" class="ivs-rec" data-push="team-invites" data-params='{"tab":1}'><span>${L('已发出的邀请', 'Sent invites')}</span><span class="v">${L('2 待回复', '2 pending')}${I('chev', 13)}</span></button>`);
    }
    const roam = P.pages.roam;
    if (roam && roam.render) {
      const r0 = roam.render; const b0 = roam.bind;
      if (roam.states && !roam.states.includes('team-invite')) roam.states.push('team-invite');
      P.stateNames['team-invite'] = '地图上的组队邀请';
      roam.render = (ctx) => (ctx.state === 'team-invite' ? String(r0(Object.assign({}, ctx, { state: 'normal' }))) + `<button type="button" class="ivm-pin" data-ivx="open" data-id="r1"><img src="${AV('memoji-2.webp')}" alt=""><span class="tx"><b>${L('林夏邀请你组队', 'Lin Xia invited you')}</b><span>${esc(`${T(TEAM.name)} · ${when(0)}`)}</span></span>${I('chev', 13)}</button>` : r0(ctx));
      roam.bind = (root, ctx) => { if (b0) b0(root, ctx); };
    }
  }
  const start0 = P.start;
  P.start = function () { try { entries(); } catch (e) { console.error(e); } return start0.apply(this, arguments); };

  const st = document.createElement('style');
  st.textContent = `
/* received card */
.ivx{display:flex;flex-direction:column;padding:28px 20px 18px;text-align:left;color:var(--ink)}
.ivx-from{display:flex;flex-direction:column;align-items:center;gap:4px;text-align:center}
.ivx-big{width:80px;height:80px;border-radius:50%;object-fit:cover;background:#2C2C2E;margin-bottom:8px;box-shadow:0 0 0 3px rgba(255,255,255,.08)}
.ivx-from b{font:700 22px var(--sysd)}
.ivx-from span{font-size:15px;color:var(--ink2)}
.ivx-quote{position:relative;align-self:center;max-width:90%;margin:14px 0 4px;padding:10px 14px;border-radius:18px;background:#2C2C2E;font-size:15px;line-height:1.4;color:var(--ink)}
.ivx-quote::before{content:"";position:absolute;left:50%;top:-6px;width:12px;height:12px;background:#2C2C2E;transform:translateX(-50%) rotate(45deg);border-radius:2px}
.ivx-team{position:relative;margin-top:16px;height:112px;border-radius:18px;overflow:hidden;cursor:pointer}
.ivx-team img{width:100%;height:100%;object-fit:cover;display:block}
.ivx-team::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0) 30%,rgba(0,0,0,.72))}
.ivx-tt{position:absolute;left:14px;right:14px;bottom:12px;z-index:1;display:flex;flex-direction:column;gap:2px}
.ivx-tt b{font:700 18px var(--sysd);color:#fff}.ivx-tt span{font-size:13px;color:rgba(255,255,255,.8)}
.ivx-facts{display:flex;flex-direction:column;margin-top:6px}
.ivx-facts>div{display:flex;align-items:center;justify-content:space-between;gap:12px;min-height:44px;box-shadow:inset 0 -.5px 0 rgba(255,255,255,.1)}
.ivx-facts span{font-size:15px;color:var(--ink3,#8E8E93)}
.ivx-facts b{font:500 15px var(--sys);text-align:right}
.ivx-avs{display:inline-flex;align-items:center}
.ivx-avs img,.ivx-avs i{width:24px;height:24px;border-radius:50%;object-fit:cover;margin-left:-6px;border:2px solid var(--sheet-bg,#1C1C1E);background:#2C2C2E}
.ivx-avs img:first-child{margin-left:0}
.ivx-avs i{border:1.5px dashed #636366;width:20px;height:20px;background:none}
.ivx-avs img.me{box-shadow:0 0 0 2px #30D158}
.ivx-avs em{font-style:normal;margin-left:8px;font-variant-numeric:tabular-nums}
.ivx-club{display:flex;align-items:center;gap:10px;width:100%;min-height:48px;padding:0;border:0;background:none;color:inherit;font:500 15px var(--sys);cursor:pointer;text-align:left}
.ivx-club img{width:28px;height:28px;border-radius:8px;object-fit:cover}
.ivx-club span{flex:1}.ivx-club svg{color:#636366}
.ivx-acts{display:flex;flex-direction:column;gap:10px;margin-top:18px}
.ivx-pair{display:grid;grid-template-columns:1fr 1fr;gap:10px}
.ivx-pair .btn{height:52px;width:100%;margin:0}
.ivx-no{background:rgba(255,255,255,.12);color:var(--ink)}
.ivx-k{font:600 12px var(--sys);letter-spacing:.3px;color:var(--ink3);margin-bottom:12px}
.ivx{position:relative}
.ivx-ok{position:absolute;inset:0;z-index:5;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:14px;background:rgba(28,28,30,.92);-webkit-backdrop-filter:blur(12px);backdrop-filter:blur(12px);border-radius:inherit;animation:c7-rise .3s both}
.ivx-ok svg circle{transform-box:fill-box;transform-origin:center;animation:c7-pop .45s var(--spring)}
.ivx-ok svg path{stroke-dasharray:40;stroke-dashoffset:40;animation:c7-draw .4s .2s ease-out forwards}
.ivx-ok b{font:700 20px var(--sysd)}
.ivl-it .c7-im{border-radius:50%}
.ivl-it .rt{flex:0 0 auto;display:flex;flex-direction:column;align-items:flex-end;gap:4px}
.ivl-it .rt small{font-size:13px;color:var(--ink3)}
.ivx-avs .c7-avs{margin-right:0}
.ivx-ghost{height:48px;width:100%;background:none;color:var(--ink2)}
.ivx-cap{margin:6px 0 0;text-align:center;font-size:13px;color:var(--ink3,#8E8E93)}
/* send flow */
.ivs-root{padding:0 20px 24px;color:var(--ink);text-align:left}
.ivs-hd{position:sticky;top:0;z-index:5;display:grid;grid-template-columns:88px 1fr 88px;align-items:center;height:64px;margin:0 -20px 8px;padding:8px 16px 0;background:inherit}
.sheet.tall .ivs-hd{background:rgba(28,28,30,.94);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px)}
.ivs-hd b{text-align:center;font:600 17px var(--sysd)}
.ivs-lead{display:flex;gap:8px}
.ivs-x{width:40px;height:40px;min-width:40px;border-radius:22px;padding:0;border:.5px solid rgba(255,255,255,.16);background:rgba(120,120,128,.28);backdrop-filter:blur(20px) saturate(170%);-webkit-backdrop-filter:blur(20px) saturate(170%);box-shadow:inset 0 1px 0 rgba(255,255,255,.12),0 4px 14px rgba(0,0,0,.25);color:#fff;display:grid;place-items:center;cursor:pointer}
.ivs-b{width:40px;height:40px;border-radius:20px;border:.5px solid rgba(255,255,255,.16);background:rgba(120,120,128,.28);color:#fff;display:grid;place-items:center;cursor:pointer}
.ivs-q{display:flex;align-items:center;gap:8px;height:40px;padding:0 12px;border-radius:12px;background:rgba(118,118,128,.24);color:var(--ink3,#8E8E93)}
.ivs-q input{flex:1;min-width:0;border:0;background:none;color:var(--ink);font:400 17px var(--sys);outline:none}
.ivs-seat{margin:12px 0 0;font-size:14px;color:var(--ink3,#8E8E93)}
.ivs-chosen{display:flex;gap:14px;margin-top:16px;overflow-x:auto;scrollbar-width:none}
.ivs-chosen button{position:relative;display:flex;flex-direction:column;align-items:center;gap:6px;border:0;background:none;color:var(--ink2);font:500 13px var(--sys);cursor:pointer;padding:0}
.ivs-chosen img{width:52px;height:52px;border-radius:50%;object-fit:cover}
.ivs-chosen i{position:absolute;right:-2px;top:-2px;width:20px;height:20px;border-radius:50%;background:#3A3A3C;display:grid;place-items:center;color:#fff;border:2px solid #1C1C1E}
.ivs-lab{margin:28px 0 10px;font:600 20px var(--sysd)}
.ivs-g{border-radius:18px;background:#2C2C2E;overflow:hidden}
.sheet:not(.tall) .ivs-g{background:#2C2C2E}
.ivs-p{display:flex;align-items:center;gap:0;padding-left:16px}
.ivs-p+.ivs-p,.ivs-opt+.ivs-opt,.ivp-club+.ivp-club{box-shadow:inset 0 .5px 0 rgba(255,255,255,.1)}
.ivs-p.off{opacity:.45}
.ivs-av{flex:0 0 auto;width:44px;height:44px;padding:0;border:0;border-radius:50%;background:none;cursor:pointer}
.ivs-av img{width:44px;height:44px;border-radius:50%;object-fit:cover;display:block}
.ivs-pick,.ivs-opt{flex:1;min-width:0;display:flex;align-items:center;gap:12px;min-height:68px;padding:10px 16px 10px 14px;border:0;background:none;color:inherit;text-align:left;font:inherit;cursor:pointer}
.ivs-opt{width:100%;padding-left:16px}
.ivs-pick .tx,.ivs-opt .tx,.ivp-club .tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:3px}
.ivs-pick .tx b,.ivs-opt .tx b,.ivp-club .tx b{font:600 16px var(--sys)}
.ivs-pick .tx span,.ivs-opt .tx span,.ivp-club .tx span{font-size:14px;color:var(--ink3,#8E8E93);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.ivs-ck{flex:0 0 auto;width:26px;height:26px;border-radius:50%;border:2px solid #636366;display:grid;place-items:center;color:#000;transition:all .2s var(--spring)}
.ivs-ck.on{background:#F8F8F8;border-color:#F8F8F8}
.ivs-rd{flex:0 0 auto;width:24px;height:24px;border-radius:50%;border:2px solid #636366}
.ivs-rd.on{border:7px solid #F8F8F8}
.ivs-share{display:flex;align-items:center;gap:12px;width:100%;min-height:56px;margin-top:28px;padding:0 16px;border:0;border-radius:18px;background:#2C2C2E;color:var(--ink);font:500 16px var(--sys);cursor:pointer}
.ivs-share span{flex:1;text-align:left}.ivs-share svg:last-child{color:#636366}
.ivs-to{display:flex;align-items:center;gap:0;margin-top:4px}
.ivs-to img{width:32px;height:32px;border-radius:50%;object-fit:cover;margin-left:-8px;border:2px solid #1C1C1E}.ivs-to img:first-child{margin-left:0}
.ivs-to span{margin-left:10px;font-size:15px;color:var(--ink2)}
.ivs-seg{display:grid;grid-template-columns:repeat(3,1fr);gap:4px;padding:3px;border-radius:12px;background:rgba(118,118,128,.24)}
.ivs-seg button{height:36px;border:0;border-radius:9px;background:none;color:var(--ink);font:500 15px var(--sys);cursor:pointer}
.ivs-seg button.on{background:#636366}
.ivs-sub{margin:10px 0 0;font-size:14px;color:var(--ink3,#8E8E93)}
.ivs-msg{position:relative;border-radius:18px;background:#2C2C2E;padding:14px 16px 28px}
.ivs-msg textarea{width:100%;border:0;background:none;color:var(--ink);font:400 16px/1.4 var(--sys);resize:none;outline:none;min-height:46px}
.ivs-msg span{position:absolute;right:16px;bottom:10px;font-size:13px;color:var(--ink3,#8E8E93);font-variant-numeric:tabular-nums}
.ivs-prev{border-radius:24px;background:#121214;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.12);padding:22px 18px 8px;pointer-events:none}
.ivs-prev .ivx-big{width:64px;height:64px}
.ivs-prev .ivx-quote{background:#2C2C2E}
.ivs-rec{display:flex;align-items:center;justify-content:space-between;width:calc(100% - 32px);min-height:52px;margin:12px 16px 0;padding:0 16px;border:0;border-radius:16px;background:rgba(255,255,255,.06);color:var(--ink);font:500 15px var(--sys);cursor:pointer}
.ivs-rec .v{display:inline-flex;align-items:center;gap:6px;color:var(--ink3,#8E8E93)}
/* invitee profile */
.ivp{display:flex;flex-direction:column;align-items:center;padding:8px 20px 24px;color:var(--ink)}
.ivp-av{width:88px;height:88px;border-radius:50%;object-fit:cover;background:#2C2C2E}
.ivp-n{margin-top:12px;font:700 24px var(--sysd)}
.ivp-c{margin-top:4px;font-size:15px;color:var(--ink3,#8E8E93)}
.ivp-stats{display:grid;grid-template-columns:repeat(3,1fr);width:100%;margin-top:24px}
.ivp-stats div{display:flex;flex-direction:column;align-items:center;gap:4px}
.ivp-stats b{font:700 28px/1 var(--sysd);font-variant-numeric:tabular-nums}
.ivp-stats span{font-size:13px;color:var(--ink3,#8E8E93)}
.ivp .ivs-lab{align-self:stretch}
.ivp .ivs-g{align-self:stretch}
.ivp-club{display:flex;align-items:center;gap:12px;width:100%;min-height:64px;padding:0 16px;border:0;background:none;color:inherit;text-align:left;font:inherit;cursor:pointer}
.ivp-club img{width:40px;height:40px;border-radius:10px;object-fit:cover}
.ivp-club>svg,.ivp-home svg{color:#636366}
.ivp-home{display:flex;align-items:center;gap:6px;margin-top:20px;border:0;background:none;color:#0A84FF;font:400 16px var(--sys);cursor:pointer}
/* list page */
.ivl-seg{margin:0 20px 20px}
.ivl-list{display:flex;flex-direction:column;margin:0 20px 32px;border-radius:20px;background:#1C1C1E;overflow:hidden}
.ivl-row{display:flex;align-items:center;gap:14px;width:100%;min-height:72px;padding:12px 16px;border:0;background:none;color:inherit;text-align:left;font:inherit;cursor:pointer;box-sizing:border-box}
.ivl-row+.ivl-row{box-shadow:inset 0 .5px 0 rgba(255,255,255,.1)}
.ivl-row>img,.ivl-av img{width:44px;height:44px;border-radius:50%;object-fit:cover;flex:0 0 auto;display:block}
.ivl-av{padding:0;border:0;background:none;border-radius:50%;cursor:pointer;flex:0 0 auto}
.ivl-row .tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:4px}
.ivl-row .tx b{font:600 16px var(--sys);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.ivl-row .tx>span{display:flex;align-items:center;gap:6px;font-size:14px;color:var(--ink3,#8E8E93);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.ivl-row .tx em{font-style:normal;color:#636366}
.ivl-row .rt{flex:0 0 auto;display:flex;flex-direction:column;align-items:flex-end;gap:4px;font-size:14px}
.ivl-row .rt small,.ivl-t{font-size:13px;color:var(--ink3,#8E8E93);flex:0 0 auto}
.ivl-wd{flex:0 0 auto;height:32px;padding:0 14px;border:0;border-radius:16px;background:rgba(255,255,255,.1);color:var(--ink);font:600 14px var(--sys);cursor:pointer}
.ivx-dot{display:inline-flex;align-items:center;gap:6px;white-space:nowrap;color:var(--ink2)}
.ivx-dot i{width:8px;height:8px;border-radius:50%;flex:0 0 auto}
/* roam map entry */
.ivm-pin{position:absolute;left:20px;right:20px;top:372px;z-index:30;display:flex;align-items:center;gap:12px;min-height:64px;padding:10px 14px;border:.5px solid rgba(255,255,255,.16);border-radius:22px;background:rgba(30,30,32,.72);backdrop-filter:blur(24px) saturate(170%);-webkit-backdrop-filter:blur(24px) saturate(170%);color:#fff;text-align:left;font:inherit;cursor:pointer;box-shadow:0 10px 30px rgba(0,0,0,.35)}
.ivm-pin img{width:40px;height:40px;border-radius:50%;object-fit:cover}
.ivm-pin .tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:2px}
.ivm-pin .tx b{font:600 15px var(--sys)}.ivm-pin .tx span{font-size:13px;color:rgba(255,255,255,.7);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.ivm-pin>svg{color:rgba(255,255,255,.6)}
`;
  document.head.appendChild(st);
})(window.Proto);
