/* u3b · 消息 (im-list) back to the mini-program layout — hand-off handoff/u3b/im-list.md (12-22).
   Nav: system back · centred 消息 · write button (im-new). Under it three equal tabs 收件箱 / 发件箱 / 通知 (unread number after 通知).
   收件箱: 私信请求 row (only with requests) → received co-operation invitations → conversations by last message.
   Swipe left on a conversation: 标已读 · 免打扰 (恢复提醒 when muted) · 移除 (asks first; not leaving the group). 发件箱: invitations I sent.
   通知: what the old notifications page showed, grouped 今天 / 这周 / 更早, one picture or 回关 on the right.
   Replaces the old tabbed im-list and the notifications page in place (same ids, routes and incoming links); the old notifications
   page opens on the 通知 tab. The 12-12 redirect of both ids to the 频道 panel stays lifted for these two ids. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const CH = P.chan || { acts: {} };
  const ID = 'im-list';
  const en = () => !!(P.lang && P.lang() === 'en');
  const T = (zh, e) => (en() ? e : zh);
  const A = (n) => `assets/${n}`;
  const IMG = { p21: A('club_apply_hero.jpg'), m1: A('member/memoji-1.webp'), m2: A('member/memoji-2.webp'), m3: A('member/memoji-3.webp'),
    p12: A('fe-night.jpg'), p8: A('gameplay/cover-9914401.jpg'), p16: A('midlife-day.jpg'), p13: A('shanghai-slice.jpg') };
  const SVG = {
    tray: '<path d="M4 13l2.500-8h11L20 13v6H4z"/><path d="M4 13h5l1 2.500h4L15 13h5"/>',
    hand: '<path d="M7 12l3-3 2 2 4-4M4 16l4 4h5l7-7-4-4"/>',
    ticket: '<path d="M4 7h16v3.500a1.800 1.800 0 0 0 0 3.500V17H4v-3a1.800 1.800 0 0 0 0-3.500z"/><path d="M14 7v10" stroke-dasharray="1.500 2.500"/>',
    check: '<path d="M5 12.500l4.500 4.500L19 7.500"/>',
    belloff: '<path d="M6 16V11a6 6 0 0 1 9-5.200M18 10v6l1.500 2H8"/><path d="M10 20.500a2 2 0 0 0 4 0M4 4l16 16"/>',
    bell: '<path d="M6 16V11a6 6 0 0 1 12 0v5l1.500 2h-15z"/><path d="M10 20.500a2 2 0 0 0 4 0"/>',
    trash: '<path d="M5 7h14M9.500 7V4.500h5V7M7 7l1 13h8l1-13"/>',
    store: '<path d="M4 9l1.500-4h13L20 9M4 9h16v2a2.500 2.500 0 0 1-5 0 2.500 2.500 0 0 1-6 0 2.500 2.500 0 0 1-5 0zM5.500 13v6h13v-6"/>',
    wifi: '<path d="M2 8.500a15 15 0 0 1 20 0M5.500 12a10 10 0 0 1 13 0M9 15.500a5 5 0 0 1 6 0"/><path d="M12 19h.01" stroke-width="3"/><path d="M3 3l18 18"/>',
    lock: '<rect x="5" y="10.500" width="14" height="9.500" rx="2"/><path d="M8.500 10.500V8a3.500 3.500 0 0 1 7 0v2.500"/>',
  };
  const ic = (k, s) => `<svg class="u3-i" viewBox="0 0 24 24" style="width:${s}px;height:${s}px" aria-hidden="true">${SVG[k]}</svg>`;
  // the drawing's stroked pen for the nav button (the shared 'pencil' is filled)
  if (P.icons && !P.icons['u3-pen']) P.icons['u3-pen'] = '<g fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M12 20H5V5h8"/><path d="M19 4.5a2 2 0 0 1 .5 3L12 15l-3.5.8.8-3.5L17 4.5a1.6 1.6 0 0 1 2 0z"/></g>';

  /* ---------------- sample data (prototype only; the release build reads the IM endpoints) ---------------- */
  const CONVS = [
    { id: 'you', name: '阿柚', en: 'Ayou', img: IMG.m2, last: '这是路线，四个镜头点都标好了', lastEn: 'Here’s the route, all four photo spots marked', t: '21:04', at: 9, unread: 2, go: { push: 'im-chat', params: { id: 'you' } } },
    { id: 'bund', name: '外滩夜行', en: 'Bund Night Walk', img: IMG.p21, last: '老周：19:30 老码头集合', lastEn: 'Lao Zhou: meet 19:30 at the Old Wharf', t: '20:40', at: 8, unread: 5, go: { push: 'channel-chat', params: { id: 'c1' } } },
    { id: 'sys', name: '城瘾小助手', en: 'Chein Helper', ini: '城瘾', official: 1, last: '报名成功 · 外滩夜行', lastEn: 'You’re in · Bund Night Walk', t: '周日', tEn: 'Sun', at: 7, unread: 1, go: { push: 'im-chat', params: { id: 'sys' } } },
    { id: 'lin', name: '林野', en: 'Lin Ye', img: IMG.m1, last: '这个角度绝了', lastEn: 'This angle is perfect', t: '周六', tEn: 'Sat', at: 6, unread: 4, muted: 1, go: { push: 'im-chat', params: { id: 'lin' } } },
    { id: 'zhou', name: '老周', en: 'Lao Zhou', img: IMG.m3, last: '[位置] 老码头', lastEn: '[Location] Old Wharf', t: '周五', tEn: 'Fri', at: 5, unread: 0, go: { push: 'im-chat', params: { peer: 'host' } } },
    { id: 'momo', name: '墨墨', en: 'Momo', ini: '墨', last: '好的，周六见', lastEn: 'OK, see you Saturday', t: '12月12日', tEn: 'Dec 12', at: 4, unread: 0, go: { push: 'im-chat', params: { id: 'momo' } } },
    { id: 'ride', name: '苏州河骑行', en: 'Suzhou Creek Ride', img: IMG.p8, last: '队伍已结束，聊天只读', lastEn: 'Team ended · read only', t: '12月8日', tEn: 'Dec 8', at: 3, unread: 0, go: { push: 'channel-chat', params: { name: '苏州河骑行' }, pstate: 'ended' } },
  ];
  const REQ = { names: '许言、陈默和另外 1 人', namesEn: 'Xu Yan, Chen Mo and 1 other', n: 3 };
  const STATUS = { wait: ['待确认', 'Pending'], waitOut: ['待回复', 'Awaiting reply'], ok: ['已接受', 'Accepted'], no: ['已拒绝', 'Declined'], old: ['已过期', 'Expired'] };
  const INV = {
    in: [{ id: 'u3iv1', from: '弄堂咖啡', fromEn: 'Lane Café', topic: '苏州河胶片计划', topicEn: 'Suzhou Creek Film', st: 'wait', t: '昨天', tEn: 'Yesterday', msg: '想请你做第 2 站的店，一起把这条线跑起来。', img: IMG.p8 }],
    out: [
      { id: 'u3iv2', from: '夜航书店', fromEn: 'Night Ferry Books', topic: '老建筑年份线索', topicEn: 'Old Building Dates', st: 'waitOut', t: '12月18日', tEn: 'Dec 18', img: IMG.p13 },
      { id: 'u3iv3', from: '弄堂咖啡', fromEn: 'Lane Café', topic: '苏州河胶片计划', topicEn: 'Suzhou Creek Film', st: 'ok', t: '12月9日', tEn: 'Dec 9', img: IMG.p8 },
      { id: 'u3iv4', from: '寻味城市小队', fromEn: 'City Taste Crew', topic: '街头寻味猎人', topicEn: 'Street Food Hunters', st: 'no', t: '11月30日', tEn: 'Nov 30', img: IMG.p13 },
      { id: 'u3iv5', from: '河畔咖啡', fromEn: 'Riverside Café', topic: '外滩夜行', topicEn: 'Bund Night Walk', st: 'old', t: '11月12日', tEn: 'Nov 12', img: IMG.p21 },
    ],
  };
  const NOTES = [
    // 今天
    { id: 'n1', g: 0, unread: 1, av: IMG.m1, html: () => T('<b>林野</b> 报名了外滩夜行', '<b>Lin Ye</b> joined Bund Night Walk'), sub: () => '18:20', th: IMG.p21, open: { push: 'activity-detail', params: { id: 'a1' } } },
    { id: 'n2', g: 0, unread: 1, av: IMG.m2, html: () => T('<b>阿柚</b> 和另外 3 人赞了你的照片', '<b>Ayou</b> and 3 others liked your photo'), sub: () => '16:02', th: IMG.p8, open: { push: 'square', params: { id: 'p1' } } },
    { id: 'n3', g: 0, ini: '墨', html: () => T('<b>墨墨</b> 关注了你', '<b>Momo</b> followed you'), sub: () => '11:30', btn: 'follow', open: { push: 'friend-profile', params: { name: '墨墨' } } },
    // 这周
    { id: 'n4', g: 1, icon: 'ticket', html: () => T('<b>退款已到账</b> ¥48', '<b>Refund received</b> ¥48'), sub: () => T('周五 · 外滩夜行', 'Fri · Bund Night Walk'), open: { push: 'order-list' } },
    { id: 'n5', g: 1, av: IMG.m3, html: () => T('<b>老周</b> 回复了你：雨天也走', '<b>Lao Zhou</b> replied: we go even if it rains'), sub: () => T('周四', 'Thu'), th: IMG.p12, open: { push: 'square', params: { id: 'p1' } } },
    // 更早
    { id: 'n6', g: 2, ini: '林', html: () => T('<b>林夏</b> 邀请你加入三队 · 苏河', '<b>Lin Xia</b> invited you to Team 3 · Suzhou Creek'), sub: () => T('12月10日', 'Dec 10'), open: { sheet: 'teamInviteCard' } },
    { id: 'n7', g: 2, ini: '夜', html: () => T('<b>外滩夜行俱乐部</b> 通过了你的加入申请', '<b>Bund Night Club</b> accepted you'), sub: () => T('12月9日', 'Dec 9'), open: { push: 'club-detail', params: { id: 'c1' } } },
    { id: 'n8', g: 2, icon: 'store', html: () => T('<b>商家入驻</b> 审核中', '<b>Merchant application</b> in review'), sub: () => T('12月8日 · 河畔咖啡', 'Dec 8 · Riverside Café'), open: { push: 'merchant-intro', pstate: 'applied' } },
    { id: 'n9', g: 2, ini: '城', html: () => T('<b>城瘾官方</b> 上新了苏州河胶片计划', '<b>Chein</b> launched Suzhou Creek Film'), sub: () => T('12月8日', 'Dec 8'), th: IMG.p16, open: { push: 'topic-detail', params: { id: 't2' } } },
  ];
  const DAYS = () => [T('今天', 'Today'), T('这周', 'This week'), T('更早', 'Earlier')];
  const TABS = () => [T('收件箱', 'Inbox'), T('发件箱', 'Sent'), T('通知', 'Notifications')];

  // page-local state that survives re-draws within the session
  const S = { sel: 0, gone: {}, read: {}, mute: {}, followed: {}, noteGone: {}, noteRead: {}, extra: {}, inv: {} };
  const conv = (id) => CONVS.find((c) => c.id === id);
  const nm = (c) => (en() ? c.en : c.name);
  const unreadOf = (c) => (S.read[c.id] ? 0 : c.unread + (S.extra[c.id] ? 1 : 0));
  const muted = (c) => (c.id in S.mute ? S.mute[c.id] : !!c.muted);
  const lastOf = (c) => (S.extra[c.id] ? S.extra[c.id].text : en() ? c.lastEn : c.last);
  const atOf = (c) => (S.extra[c.id] ? 99 : c.at);
  const tOf = (c) => (S.extra[c.id] ? S.extra[c.id].t : en() ? c.tEn || c.t : c.t);
  const notes = (st) => (/empty/.test(st) ? [] : NOTES.filter((n) => !S.noteGone[n.id]));
  const noteTotal = (st) => notes(st).filter((n) => n.unread && !S.noteRead[n.id]).length;
  const invSt = (v) => S.inv[v.id] || v.st;

  /* ---------------- pieces ---------------- */
  const av = (c, s) => (c.img ? `<img class="u3-av" src="${c.img}" alt="" style="width:${s}px;height:${s}px">`
    : `<span class="b-ic${c.official ? ' w' : ' u3-ini'}" style="width:${s}px;height:${s}px" aria-hidden="true">${esc(c.ini)}</span>`);
  const count = (n, grey) => (n ? `<span class="u3-n${grey ? ' m' : ''}">${n > 99 ? '99+' : n}</span>` : '');
  function row(c) {
    const n = unreadOf(c); const m = muted(c);
    const lab = `${nm(c)}${c.official ? T('，官方', ', official') : ''}，${lastOf(c)}，${tOf(c)}${n ? T(`，${n} 条未读`, `, ${n} unread`) : ''}${m ? T('，免打扰', ', muted') : ''}`;
    return `<div class="u3-sw" data-u3-item="${c.id}"><div class="acts"><button tabindex="-1" data-u3-act="read" data-id="${c.id}">${ic('check', 18)}${T('标已读', 'Read')}</button><button tabindex="-1" data-u3-act="mute" data-id="${c.id}">${ic(m ? 'bell' : 'belloff', 18)}${m ? T('恢复提醒', 'Unmute') : T('免打扰', 'Mute')}</button><button tabindex="-1" class="d" data-u3-act="del" data-id="${c.id}">${ic('trash', 18)}${T('移除', 'Remove')}</button></div>
      <div class="u3-row" role="button" tabindex="0" data-u3-open="${c.id}" aria-label="${esc(lab)}" aria-describedby="u3-im-swipe-hint">${av(c, 56)}<div class="tx"><b><span class="t"><span class="nm">${esc(nm(c))}</span>${c.official ? `<i>${T('官方', 'Official')}</i>` : ''}${m ? `<span class="mu">${ic('belloff', 14)}</span>` : ''}</span><em>${esc(tOf(c))}</em></b><p><span>${esc(lastOf(c))}</span>${count(n, m)}</p></div></div></div>`;
  }
  const reqRow = () => `<div class="u3-row" role="button" tabindex="0" data-u3-req aria-label="${esc(T(`私信请求，${REQ.n} 个，${REQ.names}`, `Message requests, ${REQ.n}, ${REQ.namesEn}`))}"><span class="b-ic">${ic('tray', 24)}</span><div class="tx"><b><span class="t"><span class="nm">${T('私信请求', 'Message requests')}</span></span><em></em></b><p><span>${esc(en() ? REQ.namesEn : REQ.names)}</span>${count(REQ.n)}</p></div></div>`;
  function invRow(v, box) {
    const s = STATUS[invSt(v)]; const lab = T(s[0], s[1]);
    const line = box === 'in' ? T('邀请你合作', 'Invited you to collaborate') : T('你发出的邀请', 'Your invitation');
    const topic = en() ? v.topicEn : v.topic; const from = en() ? v.fromEn : v.from; const t = en() ? v.tEn : v.t;
    return `<div class="u3-row" role="button" tabindex="0" data-u3-inv="${v.id}" data-box="${box}" aria-label="${esc(`${from}，${lab}，${line} · ${topic}，${t}`)}"><span class="b-ic">${ic('hand', 24)}</span><div class="tx"><b><span class="t"><span class="nm">${esc(from)}</span><i>${esc(lab)}</i></span><em>${esc(t)}</em></b><p><span>${esc(line)} · ${esc(topic)}</span></p></div></div>`;
  }
  const box = (title, btn, on) => `<div class="u3-state"><b>${esc(title)}</b>${btn ? `<button class="u3-pill"${P.ui.attrs(on)}>${esc(btn)}</button>` : ''}</div>`;
  const banner = (txt, retry, k) => `<div class="u3-ban" role="status">${ic('wifi', 17)}<span>${esc(txt)}</span>${retry ? `<button data-u3-retry="${k || 'normal'}">${T('重试', 'Retry')}</button>` : ''}</div>`;
  const skelRows = (k, s) => `<div aria-hidden="true">${Array.from({ length: k }, () => `<div class="u3-row u3-sk"><i style="width:${s}px;height:${s}px;border-radius:50%"></i><div class="tx"><i style="width:42%;height:15px"></i><i style="width:76%;height:13px;margin-top:9px"></i></div></div>`).join('')}</div>`;

  const MERCH = { merchant: 1, 'invite-error': 1, 'alert-on': 1, 'alert-off': 1, 'alert-unsupported': 1 };
  function merchantCard(st) {
    const on = st === 'alert-on'; const un = st === 'alert-unsupported';
    const note = { 'alert-on': T('已开启', 'On'), 'alert-off': T('未开启', 'Off'), 'alert-unsupported': T('系统通知已关闭', 'Notifications are off in Settings') }[st];
    return `<div class="u3-grp"><div class="u3-cell"><span class="tx">${T('邀约提醒', 'Invite alerts')}${note ? `<small>${note}</small>` : ''}</span>${un ? `<button class="u3-act g" data-u3-settings>${T('去设置', 'Settings')}</button>` : `<button class="u3-tg${on ? ' on' : ''}" role="switch" aria-checked="${on}" aria-label="${T('邀约提醒', 'Invite alerts')}" data-u3-alert></button>`}</div>
      <button class="u3-cell" data-u3-predict><span class="tx">${T('预测待答', 'Predictions to answer')}<small>${T('待公布答案', 'Answers not out yet')}</small></span>${P.icon('chev', 14)}</button></div>`;
  }
  function inboxPane(st) {
    if (st === 'empty') return box(T('还没有消息', 'No messages yet'), T('去发现找人', 'Find people'), { tab: 'clubs' });
    const top = st === 'refresh-error' ? banner(T('没刷新成功', 'Couldn’t refresh'), 1)
      : st === 'offline' ? banner(T('没有网络', 'You’re offline'))
        : st === 'invite-error' ? banner(T('邀请没读到', 'Couldn’t load invitations'), 1, 'merchant') : '';
    const list = CONVS.filter((c) => !S.gone[c.id]).sort((a, b) => atOf(b) - atOf(a));
    const inv = st === 'invite-error' ? '' : INV.in.map((v) => invRow(v, 'in')).join('');
    return `${top}${MERCH[st] ? merchantCard(st) : ''}<div class="b-conv" data-u3-list>${st === 'no-requests' ? '' : reqRow()}${inv}${list.map(row).join('')}</div>`;
  }
  function sentPane(st) {
    if (st === 'empty-outbox') return box(T('还没有发出的邀请', 'No invitations sent yet'));
    const top = st === 'offline' ? banner(T('没有网络', 'You’re offline')) : '';
    return `${top}<div class="b-conv">${INV.out.map((v) => invRow(v, 'out')).join('')}</div>`;
  }
  function noteRow(n) {
    const lead = n.av ? `<img class="u3-av" src="${n.av}" alt="" style="width:44px;height:44px">`
      : n.ini ? `<span class="u3-av u3-ini" style="width:44px;height:44px;font-size:17px" aria-hidden="true">${esc(n.ini)}</span>`
        : `<span class="b-ic" style="width:44px;height:44px">${ic(n.icon, 22)}</span>`;
    const right = n.btn === 'follow'
      ? (S.followed[n.id] ? `<button class="u3-act g" data-u3-follow="${n.id}" aria-pressed="true">${T('已回关', 'Following')}</button>` : `<button class="u3-act g" data-u3-follow="${n.id}" aria-pressed="false">${T('回关', 'Follow back')}</button>`)
      : n.th ? `<img class="u3-th" src="${n.th}" alt="">` : '';
    const txt = n.html(); const plain = txt.replace(/<[^>]+>/g, '');
    const un = n.unread && !S.noteRead[n.id];
    return `<div class="u3-nt" data-u3-note="${n.id}"><button class="u3-ntb" data-u3-nopen="${n.id}" aria-label="${esc(plain + '，' + n.sub() + (un ? T('，未读', ', unread') : ''))}">${lead}<span class="tx">${txt}<small>${esc(n.sub())}</small></span></button>${right}</div>`;
  }
  function notePane(st) {
    if (st === 'empty-notices') return box(T('还没有通知', 'No notifications yet'), T('去逛逛', 'Explore'), { tab: 'home' });
    const list = notes(st);
    if (!list.length) return box(T('还没有通知', 'No notifications yet'));
    const top = st === 'offline' ? banner(T('没有网络', 'You’re offline')) : st === 'refresh-error' ? banner(T('没刷新成功', 'Couldn’t refresh'), 1) : '';
    const g = [0, 1, 2].map((k) => { const r = list.filter((n) => n.g === k); return r.length ? `<div class="u3-day" role="heading" aria-level="2">${DAYS()[k]}</div>${r.map(noteRow).join('')}` : ''; }).join('');
    return `${top}<div data-u3-notes>${g}</div>`;
  }
  const PANE = [inboxPane, sentPane, notePane];

  // which tab a state opens on; the old notifications page always opens on 通知
  const SEL = { outbox: 1, 'empty-outbox': 1, notices: 2, 'empty-notices': 2 };
  function view(ctx, notifPage) {
    const st = ctx.state;
    if (st === 'signed-out') return `<div class="u3-wrap" data-sw="1" data-u3-st="signed-out"><div class="u3-state">${ic('lock', 34)}<b>${T('登录后查看消息', 'Sign in to see your messages')}</b><button class="u3-pill" data-push="login">${T('登录', 'Sign in')}</button></div></div>`;
    const sel = notifPage ? 2 : (SEL[st] != null ? SEL[st] : ctx.params && ctx.params.tab === 'notifications' ? 2 : 0);
    S.sel = sel;
    const pst = notifPage && st === 'empty' ? 'empty-notices' : st;
    const nt = /loading|^error/.test(pst) ? 0 : noteTotal(pst);
    const tabs = `<div class="b-tabs" role="tablist" aria-label="${T('消息', 'Messages')}">${TABS().map((t, i) => `<button role="tab" id="u3-im-tab-${i}" aria-controls="u3-im-pane-${i}" data-u3-tab="${i}" aria-selected="${sel === i}" class="${sel === i ? 'on' : ''}"${i === 2 && nt ? ` aria-label="${esc(t + T(`，${nt} 条未读`, `, ${nt} unread`))}"` : ''}>${esc(t)}${i === 2 ? `<sup data-u3-count aria-hidden="true">${nt || ''}</sup>` : ''}</button>`).join('')}</div>`;
    let body;
    if (pst === 'loading') body = [0, 1, 2].map((i) => `<section class="b-pane${sel === i ? ' on' : ''}" id="u3-im-pane-${i}" role="tabpanel" aria-labelledby="u3-im-tab-${i}" aria-busy="true">${skelRows(6, i === 2 ? 44 : 56)}</section>`).join('');
    else if (pst === 'error') body = [0, 1, 2].map((i) => `<section class="b-pane${sel === i ? ' on' : ''}" id="u3-im-pane-${i}" role="tabpanel" aria-labelledby="u3-im-tab-${i}">${`<div class="u3-state"><b>${T('加载失败', 'Couldn’t load')}</b><button class="u3-pill" data-u3-retry="normal">${T('重试', 'Retry')}</button></div>`}</section>`).join('');
    else body = PANE.map((f, i) => `<section class="b-pane${sel === i ? ' on' : ''}" id="u3-im-pane-${i}" role="tabpanel" aria-labelledby="u3-im-tab-${i}" data-st="${esc(pst)}">${f(pst)}</section>`).join('');
    return `<div class="u3-wrap" data-sw="1" data-u3-st="${esc(st)}" data-u3-sel="${sel}">${tabs}${body}<span id="u3-im-swipe-hint" hidden>${T('左滑可标已读、免打扰或移除', 'Swipe left to mark read, mute or remove')}</span></div>`;
  }

  /* ---------------- behaviour ---------------- */
  const top = () => (CH.top ? CH.top() : document.querySelector('#stack .screen:last-child'));
  const root = () => { const t = top(); return t && t.querySelector('.u3-wrap[data-u3-sel]') ? t : null; };
  const reduce = () => { const ph = document.getElementById('phone'); return (ph && ph.classList.contains('reduce-motion')) || (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches); };
  const eat = () => { CH.suppress = true; setTimeout(() => { CH.suppress = false; }, 60); };

  function syncCount(r) {
    const p = r.querySelector('#u3-im-pane-2'); const sup = r.querySelector('[data-u3-count]'); if (!p || !sup || !p.dataset.st) return;
    const n = noteTotal(p.dataset.st); sup.textContent = n || '';
    const tb = r.querySelector('[data-u3-tab="2"]'); if (n) tb.setAttribute('aria-label', TABS()[2] + T(`，${n} 条未读`, `, ${n} unread`)); else tb.removeAttribute('aria-label');
  }
  // re-draw one pane in place (keeps scroll and the selected tab)
  function redraw(which) {
    const r = root(); if (!r) return;
    const pane = r.querySelector(`#u3-im-pane-${which}`); if (!pane || !pane.dataset.st) return;
    pane.innerHTML = PANE[which](pane.dataset.st);
    bindPane(r, which); syncCount(r);
  }

  function setSel(r, sel) {
    const w = r.querySelector('.u3-wrap'); if (S.sel === sel) { r.scrollTo({ top: 0, behavior: reduce() ? 'auto' : 'smooth' }); return; }
    S.sel = sel; w.dataset.u3Sel = sel; closeRows(r);
    w.querySelectorAll('[data-u3-tab]').forEach((b, i) => { b.classList.toggle('on', i === sel); b.setAttribute('aria-selected', String(i === sel)); });
    w.querySelectorAll('.b-pane').forEach((p, i) => p.classList.toggle('on', i === sel));
    if (P.haptic) P.haptic('light');
  }

  const W_ACTS = 180;
  function closeRows(r, except) { r.querySelectorAll('.u3-sw .u3-row').forEach((x) => { if (x !== except && x._off) { x._off = 0; x.style.transform = ''; const it = x.parentNode; setTimeout(() => { if (!x._off) it.classList.remove('open'); }, 380); } }); }
  function bindRow(r, rowEl) {
    const item = rowEl.parentNode; const id = item.dataset.u3Item;
    let g = null;
    rowEl.addEventListener('pointerdown', (e) => { closeRows(r, rowEl); g = { x: e.clientX, y: e.clientY, base: rowEl._off || 0, dx: 0, on: false, full: false }; });
    rowEl.addEventListener('pointermove', (e) => {
      if (!g) return; const dx = e.clientX - g.x; const dy = e.clientY - g.y;
      if (!g.on) { if (Math.abs(dx) > 10 && Math.abs(dx) > Math.abs(dy) * 1.3) { g.on = true; rowEl.setPointerCapture(e.pointerId); rowEl.classList.add('drag'); item.classList.add('open'); } else { if (Math.abs(dy) > 10) g = null; return; } }
      let x = g.base + dx; if (x > 0) x *= 0.2;
      const FULL = -rowEl.clientWidth * 0.62;
      const full = x < FULL; if (full !== g.full) { g.full = full; item.classList.toggle('full', full); if (full && P.haptic) P.haptic('light'); }
      g.dx = x; rowEl.style.transform = `translateX(${x}px)`;
    });
    const end = () => {
      if (!g) return; const s = g; g = null; rowEl.classList.remove('drag');
      if (!s.on) { if (s.base) { rowEl._off = 0; rowEl.style.transform = ''; setTimeout(() => { if (!rowEl._off) item.classList.remove('open'); }, 380); eat(); } return; }
      eat();
      if (s.full) { rowEl._off = 0; rowEl.style.transform = ''; item.classList.remove('full'); setTimeout(() => { if (!rowEl._off) item.classList.remove('open'); }, 380); askDelete(id); return; }
      rowEl._off = s.dx < -70 ? -W_ACTS : 0; rowEl.style.transform = rowEl._off ? `translateX(${rowEl._off}px)` : '';
      if (!rowEl._off) setTimeout(() => { if (!rowEl._off) item.classList.remove('open'); }, 380);
    };
    rowEl.addEventListener('pointerup', end); rowEl.addEventListener('pointercancel', end);
    rowEl.addEventListener('keydown', (e) => {
      if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); rowEl.click(); }
      // keyboard: arrow left opens the actions (the system list exposes them as VoiceOver actions)
      if (e.key === 'ArrowLeft') { item.classList.add('open'); rowEl._off = -W_ACTS; rowEl.style.transform = `translateX(${-W_ACTS}px)`; item.querySelectorAll('.acts button').forEach((b) => { b.tabIndex = 0; }); item.querySelector('.acts button').focus(); }
      if (e.key === 'ArrowRight' || e.key === 'Escape') closeRows(r);
    });
  }

  function openConv(id) {
    const c = conv(id); if (!c) return;
    if (unreadOf(c)) { S.read[id] = true; delete S.extra[id]; setTimeout(() => redraw(0), 400); }
    P.run(c.go);
  }
  function askDelete(id) {
    P.openDialog({ title: T('从列表里移除？', 'Remove from your list?'), msg: T('只从你的列表里移除，有新消息时会再出现。', 'It leaves your list only and comes back with the next message.'), ok: T('移除', 'Remove'), danger: true, then: { chanact: 'u3ImDelGo', chanarg: id } });
  }
  CH.acts.u3ImDelGo = (id) => {
    const r = root(); const el = r && r.querySelector(`[data-u3-item="${id}"]`);
    const done = () => { S.gone[id] = true; redraw(0); };
    if (el && !reduce()) { el.style.maxHeight = el.offsetHeight + 'px'; requestAnimationFrame(() => el.classList.add('u3-out')); setTimeout(done, 320); } else done();
    P.toast(T('已移除', 'Removed'));
  };
  CH.acts.u3ImRead = (id) => { S.read[id] = true; delete S.extra[id]; redraw(0); P.toast(T('已标为已读', 'Marked as read')); };
  CH.acts.u3ImMute = (id) => { const c = conv(id); S.mute[id] = !muted(c); redraw(0); P.toast(muted(c) ? T('已开启免打扰', 'Muted') : T('已恢复提醒', 'Unmuted')); };
  CH.acts.u3NoteRead = (id) => { S.noteRead[id] = true; redraw(2); };
  CH.acts.u3NoteDel = (id) => { const r = root(); const el = r && r.querySelector(`[data-u3-note="${id}"]`); const done = () => { S.noteGone[id] = true; redraw(2); }; if (el && !reduce()) { el.style.maxHeight = el.offsetHeight + 'px'; requestAnimationFrame(() => el.classList.add('u3-out')); setTimeout(done, 320); } else done(); P.toast(T('已删除', 'Deleted')); };
  CH.acts.u3InvAnswer = (a) => {
    S.inv[a.id] = a.ok ? 'ok' : 'no'; if (P.closeOverlays) P.closeOverlays(); redraw(0);
    if (P.haptic) P.haptic(a.ok ? 'success' : 'light');
    P.toast(a.ok ? T('已接受合作', 'Accepted') : T('已拒绝邀请', 'Declined'));
  };

  function openNote(id) {
    const n = NOTES.find((x) => x.id === id); if (!n) return;
    if (n.unread && !S.noteRead[id]) { S.noteRead[id] = true; setTimeout(() => redraw(2), 400); }
    if (n.open.sheet) { P.__ivxR = 'r1'; P.openSheet(n.open.sheet); return; }
    P.run(n.open);
  }
  // long press on a notification = its context menu (标为已读 / 删除), as the old page's ⋯ on each row
  function longPress(el, fn) {
    let t = null; let x = 0; let y = 0;
    el.addEventListener('pointerdown', (e) => { x = e.clientX; y = e.clientY; clearTimeout(t); t = setTimeout(() => { t = null; el._lp = Date.now(); fn(); }, 480); });
    const stop = () => { clearTimeout(t); t = null; };
    el.addEventListener('pointermove', (e) => { if (Math.abs(e.clientX - x) > 8 || Math.abs(e.clientY - y) > 8) stop(); });
    el.addEventListener('pointerup', stop); el.addEventListener('pointercancel', stop); el.addEventListener('pointerleave', stop);
    el.addEventListener('contextmenu', (e) => { e.preventDefault(); stop(); el._lp = Date.now(); fn(); });
    el.addEventListener('click', (e) => { if (el._lp && Date.now() - el._lp < 900) { e.stopPropagation(); e.preventDefault(); } }, true);
  }

  function bindPane(r, which) {
    const pane = r.querySelector(`#u3-im-pane-${which}`); if (!pane) return;
    const key = (el) => el.addEventListener('keydown', (e) => { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); el.click(); } });
    pane.querySelectorAll('[data-u3-open]').forEach((el) => el.addEventListener('click', (e) => { if (CH.suppress) return; e.stopPropagation(); openConv(el.dataset.u3Open); }));
    pane.querySelectorAll('.u3-sw > .u3-row').forEach((el) => bindRow(r, el));
    pane.querySelectorAll('[data-u3-act]').forEach((b) => b.addEventListener('click', (e) => {
      e.stopPropagation(); const id = b.dataset.id; const k = b.dataset.u3Act; closeRows(r);
      if (k === 'read') CH.acts.u3ImRead(id); else if (k === 'mute') CH.acts.u3ImMute(id); else askDelete(id);
    }));
    pane.querySelectorAll('[data-u3-req]').forEach((el) => { el.addEventListener('click', () => (P.pages['im-requests'] ? P.run({ push: 'im-requests' }) : P.toast(T('私信请求页在另一条分支', 'Requests page is on another branch')))); key(el); });
    pane.querySelectorAll('[data-u3-inv]').forEach((el) => { el.addEventListener('click', () => { CH.curInvite = { id: el.dataset.u3Inv, box: el.dataset.box }; P.openSheet('u3Invite'); }); key(el); });
    pane.querySelectorAll('[data-u3-nopen]').forEach((el) => {
      el.addEventListener('click', (e) => { e.stopPropagation(); openNote(el.dataset.u3Nopen); });
      longPress(el, () => { const id = el.dataset.u3Nopen; P.openActionSheet({ items: [{ t: T('标为已读', 'Mark as read'), chanact: 'u3NoteRead', chanarg: id }, { t: T('删除', 'Delete'), destructive: true, chanact: 'u3NoteDel', chanarg: id }] }); });
    });
    pane.querySelectorAll('[data-u3-follow]').forEach((b) => b.addEventListener('click', (e) => {
      e.stopPropagation(); const id = b.dataset.u3Follow;
      if (S.followed[id]) { P.run(NOTES.find((x) => x.id === id).open); return; }
      S.followed[id] = true; redraw(2); if (P.haptic) P.haptic('light'); P.toast(T('已回关', 'Following'));
    }));
    const tg = pane.querySelector('[data-u3-alert]');
    if (tg) tg.addEventListener('click', () => { const on = !tg.classList.contains('on'); P.nav.setState(on ? 'alert-on' : 'alert-off'); P.toast(on ? T('已开启邀约提醒', 'Invite alerts on') : T('已关闭邀约提醒', 'Invite alerts off')); });
    const gs = pane.querySelector('[data-u3-settings]'); if (gs) gs.addEventListener('click', () => P.run({ push: 'notify-settings' }));
    const pd = pane.querySelector('[data-u3-predict]'); if (pd) pd.addEventListener('click', () => P.toast(T('预测待答在主办工具里', 'Predictions live in the host tools')));
    pane.querySelectorAll('[data-u3-retry]').forEach((b) => b.addEventListener('click', () => {
      const ban = b.closest('.u3-ban'); b.disabled = true; b.textContent = '…';
      setTimeout(() => { if (ban) ban.remove(); P.nav.setState(b.dataset.u3Retry); }, 800);
    }));
  }

  function bind(r, ctx) {
    const w = r.querySelector('.u3-wrap[data-u3-sel]'); if (!w) return;
    w.querySelectorAll('[data-u3-tab]').forEach((b, i) => b.addEventListener('click', () => setSel(r, i)));
    // arrow keys move between tabs, as a segmented control
    w.querySelector('.b-tabs').addEventListener('keydown', (e) => { const d = e.key === 'ArrowRight' ? 1 : e.key === 'ArrowLeft' ? -1 : 0; if (!d) return; const i = (S.sel + d + 3) % 3; setSel(r, i); w.querySelector(`[data-u3-tab="${i}"]`).focus(); });
    [0, 1, 2].forEach((i) => bindPane(r, i));
    r.addEventListener('pointerdown', (e) => { if (!e.target.closest('.u3-sw')) closeRows(r); });
    const st = ctx.state;
    if (st === 'incoming') setTimeout(() => { if (!r.isConnected) return; S.extra.lin = { text: T('到老码头了吗', 'At the Old Wharf yet?'), t: '21:12' }; S.read.lin = false; redraw(0); }, 1400);
    if (st === 'swiped') setTimeout(() => { if (!r.isConnected) return; const row0 = r.querySelector('[data-u3-item="you"] > .u3-row'); if (!row0) return; row0.parentNode.classList.add('open'); row0._off = -W_ACTS; row0.style.transform = `translateX(${-W_ACTS}px)`; }, 500);
  }

  /* ---------------- 合作邀请 sheet (accept / decline a received one; read-only for sent ones) ---------------- */
  function inviteSheet() {
    const a = CH.curInvite || { id: 'u3iv1', box: 'in' };
    const v = (INV[a.box] || INV.in).find((x) => x.id === a.id) || INV.in[0];
    const s = STATUS[invSt(v)]; const pend = a.box === 'in' && invSt(v) === 'wait';
    const from = en() ? v.fromEn : v.from; const topic = en() ? v.topicEn : v.topic;
    return `<h4>${T('合作邀请', 'Collaboration invite')}</h4><div class="pad gap12"><div class="row"><b>${esc(from)}</b><span class="small muted">${esc(T(s[0], s[1]))} · ${esc(en() ? v.tEn : v.t)}</span></div>
      <div class="pcard" style="height:150px;background-image:url(${v.img})" data-push="topic-detail" data-params='{"id":"t2"}' role="button" aria-label="${esc(T('查看主题 ', 'Open theme ') + topic)}"><div class="cap"><b>${esc(topic)}</b></div></div>
      ${v.msg ? `<div class="card small">${esc(v.msg)}</div>` : ''}
      ${pend ? `<div class="row"><button class="btn secondary" data-chanact="u3InvAnswer" data-chanarg='{"id":"${v.id}","ok":false}'>${T('拒绝', 'Decline')}</button><button class="btn primary" data-chanact="u3InvAnswer" data-chanarg='{"id":"${v.id}","ok":true}'>${T('接受合作', 'Accept')}</button></div>` : ''}</div>`;
  }

  /* ---------------- page definitions (same ids, routes and incoming links) ---------------- */
  const nav = (ctx) => ({ title: T('消息', 'Messages'), right: ctx.state === 'signed-out' ? [] : [{ icon: 'u3-pen', label: T('写消息', 'New message'), on: { push: 'im-new' } }] });
  const MSG_STATES = ['normal', 'outbox', 'notices', 'loading', 'empty', 'empty-outbox', 'empty-notices', 'error', 'signed-out', 'refresh-error', 'offline', 'no-requests', 'incoming', 'swiped', 'merchant', 'invite-error', 'alert-on', 'alert-off', 'alert-unsupported'];
  const NOTE_STATES = ['normal', 'loading', 'empty', 'error', 'signed-out', 'offline'];
  const common = { large: false, tabbar: false, dockHide: true, _imNew: true, _z: true, nav };
  const im = P.pages[ID];
  if (im) {
    Object.assign(im, common, { title: '消息', states: MSG_STATES, render: (ctx) => view(ctx, false), bind });
    im.sheets = Object.assign({}, im.sheets || {}, { u3Invite: inviteSheet });
  } else {
    P.page(Object.assign({ id: ID, title: '消息', area: '频道与消息', route: '/subpackageB/pages/im/list/index', states: MSG_STATES, render: (ctx) => view(ctx, false), bind, sheets: { u3Invite: inviteSheet } }, common));
    P.parents[ID] = 'channel';
  }
  const ntp = P.pages.notifications;
  if (ntp) Object.assign(ntp, common, { title: '通知', states: NOTE_STATES, render: (ctx) => view(ctx, true), bind, sheets: Object.assign({}, ntp.sheets || {}, { u3Invite: inviteSheet }) });
  if (P.stateNames) Object.assign(P.stateNames, { outbox: '发件箱', notices: '通知', 'empty-outbox': '发件箱为空', 'empty-notices': '通知为空', 'no-requests': '没有私信请求', incoming: '新消息', swiped: '左滑露出操作' });

  /* lift the 12-12 redirect (zz-messages.js) for these two ids: they open this page again. P.run uses the router directly. */
  const REDIR = { 'im-list': 1, notifications: 1 };
  const pushW = P.nav.push;
  P.nav.push = function (id, params, state) { if (REDIR[id]) return P.run({ push: id, params: JSON.stringify(params || {}), pstate: state || 'normal' }); return pushW.apply(this, arguments); };
  window.addEventListener('click', (e) => {
    const b = e.target.closest && e.target.closest('[data-push]'); const ph = document.getElementById('phone');
    if (!b || !REDIR[b.dataset.push] || !ph || !ph.contains(b)) return;
    e.stopPropagation(); e.preventDefault();
    if (b.closest('.sheet,.asheet,.dialog') && P.closeOverlays) P.closeOverlays();
    P.run({ push: b.dataset.push, params: b.dataset.params || '{}', pstate: b.dataset.pstate || 'normal' });
  }, true);

  /* ---------------- CSS (scoped to the two screens; rules taken from handoff/u3b/_kit.html) ---------------- */
  const S0 = '#stack .screen:is([data-page="im-list"],[data-page="notifications"])';
  const css = `
${S0}{background:#000!important;--bg:#000}
${S0}>.amb{display:none}
${S0}>.nav .glass-btn,${S0}>.nav .glass-btn.plain{width:44px;min-width:44px;height:44px;padding:0;justify-content:center;background:rgba(44,44,46,.72)!important;border:0;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14);color:#fff}
${S0}>.nav .t{font-size:17px;font-weight:600;color:#fff;opacity:1!important;transform:none!important}
${S0} .u3-wrap{min-height:760px;color:#fff;font-family:var(--sys);padding-bottom:40px}
${S0} .u3-i{stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
${S0} .u3-av{border-radius:50%;object-fit:cover;flex:0 0 auto;display:block}
${S0} .u3-ini{background:#2c2c2e;color:#fff;font-weight:600;display:flex;align-items:center;justify-content:center}
${S0} .b-tabs{display:flex;margin:12px 16px 6px;background:#1c1c1e;border-radius:20px;padding:3px;position:relative}
${S0} .b-tabs button{flex:1;min-width:0;height:34px;display:flex;align-items:center;justify-content:center;gap:5px;font:14.5px var(--sys);color:#aeaeb2;border-radius:17px;cursor:pointer;transition:background .25s,color .25s;background:none;border:0;padding:0;position:relative}
${S0} .b-tabs button::after{content:"";position:absolute;inset:-5px 0}
${S0} .b-tabs button.on{background:#3a3a3c;color:#fff;font-weight:600}
${S0} .b-tabs sup{font-size:11px;font-weight:600;color:#8e8e93;vertical-align:0;line-height:1}
${S0} .b-tabs sup:empty{display:none}
${S0} .b-pane{display:none}
${S0} .b-pane.on{display:block;animation:u3bfade .3s cubic-bezier(.2,.8,.2,1)}
@keyframes u3bfade{from{opacity:0;transform:translateY(8px)}to{opacity:1;transform:none}}
${S0} .u3-row{display:flex;gap:12px;align-items:center;padding:16px;background:#000;position:relative;cursor:pointer;touch-action:pan-y;user-select:none;-webkit-user-select:none}
${S0} .u3-row:active{background:#1c1c1e}
${S0} .u3-row .tx{flex:1;min-width:0}
${S0} .u3-row b{font-size:16px;font-weight:700;display:flex;justify-content:space-between;align-items:baseline;gap:8px}
${S0} .u3-row b .t{min-width:0;display:flex;align-items:center}
${S0} .u3-row b .nm{min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
${S0} .u3-row b i{font-style:normal;font-size:11px;font-weight:600;color:#c7c7cc;background:#2c2c2e;border-radius:5px;padding:2px 6px;margin-left:6px;flex:0 0 auto}
${S0} .u3-row b .mu{color:#8e8e93;margin-left:5px;display:inline-flex}
${S0} .u3-row b em{font-style:normal;font-weight:400;font-size:12.5px;color:#8e8e93;flex:0 0 auto}
${S0} .u3-row p{color:#8e8e93;font-size:14.5px;margin:4px 0 0;display:flex;gap:8px;align-items:center}
${S0} .u3-row p span:first-child{flex:1;min-width:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
${S0} .b-ic{width:56px;height:56px;border-radius:50%;background:#1c1c1e;display:flex;align-items:center;justify-content:center;flex:0 0 auto;color:#fff;font-weight:600;font-size:20px}
${S0} .b-ic.u3-ini{background:#2c2c2e}
${S0} .b-ic.w{background:#fff;color:#000;font-size:15px;font-weight:700}
${S0} .u3-n{min-width:20px;height:20px;border-radius:10px;background:#fff;color:#000;font-size:12px;font-weight:600;display:inline-flex;align-items:center;justify-content:center;padding:0 6px;flex:0 0 auto}
${S0} .u3-n.m{background:#3a3a3c;color:#c7c7cc}
${S0} .u3-sw{position:relative;overflow:hidden;max-height:200px;transition:max-height .3s ease,opacity .24s ease}
${S0} .u3-sw .acts{position:absolute;right:0;top:0;bottom:0;display:flex;visibility:hidden}
${S0} .u3-sw.open .acts{visibility:visible}
${S0} .u3-sw .acts button{width:60px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;font:12px var(--sys);background:#3a3a3c;color:#fff;border:0;padding:0;cursor:pointer;transition:width .25s ease}
${S0} .u3-sw .acts button+button{border-left:.5px solid #545458}
${S0} .u3-sw .acts button:nth-child(2){background:#58585c}
${S0} .u3-sw .acts button.d{background:#ff6961}
${S0} .u3-sw.full .acts button:not(.d){width:0;overflow:hidden;border:0}
${S0} .u3-sw.full .acts button.d{width:100vw;max-width:402px;align-items:flex-end;padding-right:22px}
${S0} .u3-sw .u3-row{transition:transform .38s cubic-bezier(.2,.8,.2,1),background .15s}
${S0} .u3-sw .u3-row.drag{transition:background .15s}
${S0} .u3-out{max-height:0!important;opacity:0}
${S0} .u3-day{color:#8e8e93;font-size:13.5px;font-weight:600;padding:20px 18px 4px}
${S0} [data-u3-notes]>.u3-day:first-child{padding-top:14px}
${S0} .u3-nt{display:flex;gap:12px;padding:11px 18px;align-items:center;font-size:14.5px;line-height:1.35;max-height:200px;transition:max-height .3s ease,opacity .24s ease}
${S0} .u3-ntb{flex:1;min-width:0;display:flex;gap:12px;align-items:center;background:none;border:0;padding:0;color:#fff;font:inherit;text-align:left;cursor:pointer;user-select:none;-webkit-user-select:none;min-height:44px}
${S0} .u3-ntb .tx{flex:1;min-width:0}
${S0} .u3-nt small{color:#8e8e93;font-size:12.5px;display:block;margin-top:1px}
${S0} .u3-nt b{font-weight:600}
${S0} .u3-act{height:32px;border-radius:16px;padding:0 14px;font:600 13.5px var(--sys);background:#fff;color:#000;display:flex;align-items:center;flex:0 0 auto;border:0;cursor:pointer;position:relative;transition:transform .2s var(--spring),background .2s,color .2s}
${S0} .u3-act::after{content:"";position:absolute;inset:-6px -2px}
${S0} .u3-act:active{transform:scale(.96)}
${S0} .u3-act.g{background:#2c2c2e;color:#fff}
${S0} .u3-th{width:44px;height:44px;border-radius:10px;object-fit:cover;flex:0 0 auto}
${S0} .u3-grp{margin:12px 16px 4px;border-radius:14px;background:#1c1c1e;overflow:hidden}
${S0} .u3-cell{display:flex;align-items:center;gap:12px;padding:10px 16px;min-height:52px;font:16px var(--sys);color:#fff;background:none;border:0;width:100%;text-align:left;cursor:pointer}
${S0} .u3-cell+.u3-cell{border-top:.5px solid #38383a}
${S0} .u3-cell .tx{flex:1}
${S0} .u3-cell small{display:block;color:#8e8e93;font-size:13px;margin-top:1px}
${S0} .u3-cell svg{color:#8e8e93}
${S0} .u3-tg{width:51px;height:31px;border-radius:16px;background:#39393d;border:0;position:relative;cursor:pointer;flex:0 0 auto;transition:background .25s}
${S0} .u3-tg::after{content:"";position:absolute;top:2px;left:2px;width:27px;height:27px;border-radius:50%;background:#fff;transition:transform .3s var(--spring)}
${S0} .u3-tg.on{background:#fff}
${S0} .u3-tg.on::after{transform:translateX(20px);background:#000}
${S0} .u3-ban{display:flex;align-items:center;gap:8px;margin:10px 16px 2px;padding:10px 14px;border-radius:14px;background:#1c1c1e;color:#c7c7cc;font-size:14px}
${S0} .u3-ban span{flex:1}
${S0} .u3-ban button{background:none;border:0;color:#fff;font:600 14px var(--sys);cursor:pointer;padding:6px 2px;min-height:44px}
${S0} .u3-state{display:flex;flex-direction:column;align-items:center;gap:16px;padding:150px 32px 40px;text-align:center;color:#fff}
${S0} .u3-state>.u3-i{color:#8e8e93}
${S0} .u3-state b{font-size:17px;font-weight:600}
${S0} .u3-pill{height:44px;border-radius:22px;padding:0 22px;background:#fff;color:#000;border:0;font:600 16px var(--sys);cursor:pointer}
${S0} .u3-pill.busy{opacity:.6}
${S0} .u3-sk{cursor:default}
${S0} .u3-sk i{display:block;background:#1c1c1e;border-radius:6px}
${S0} [hidden]{display:none!important}
#phone:has(#stack>.screen:is([data-page="im-list"],[data-page="notifications"]):last-child) .dock-plus{display:none}
.phone.reduce-motion ${S0} .b-pane.on{animation:u3bfade-r .25s ease}
.phone.reduce-motion ${S0} .u3-sw .u3-row{transition:background .15s}
@keyframes u3bfade-r{from{opacity:0}to{opacity:1}}
@media (prefers-reduced-motion:reduce){${S0} .b-pane.on{animation:u3bfade-r .25s ease}${S0} .u3-sw .u3-row{transition:background .15s}}
`;
  const st = document.createElement('style'); st.id = 'u3-im-list'; st.textContent = css; document.head.appendChild(st);
})(window.Proto);
