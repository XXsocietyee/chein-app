/* u3 · 消息 (im-list) with 通知 (notifications) beside it — hand-off handoff/u3/im-list.md (12-22).
   Two large titles side by side (消息 · 通知) with unread counts; tap a title or swipe sideways, content follows the finger.
   消息: up to three pinned chats as 82 pt circles (a new message pops out of the avatar), the 私信请求 row when there are
   requests, then one flat list by time. Swipe left: 标已读 / 静音 / 删除; long press: 置顶 / 静音 / 删除. Pins live on the device.
   通知: 今天 / 这周 / 更早, one line + one grey line, at most one button (加入 / 路线 / 回关) or one picture.
   Bottom: search field + round 写消息 button (im-new). Replaces the old tabbed im-list and the notifications page in place
   (same ids, routes and incoming links); the 12-12 redirect of both ids to the 频道 panel is lifted for these two ids. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const CH = P.chan || { acts: {} };
  const ID = 'im-list';
  const en = () => !!(P.lang && P.lang() === 'en');
  const T = (zh, e) => (en() ? e : zh);
  const A = (n) => `assets/${n}`;
  const IMG = { p21: A('club_apply_hero.jpg'), m1: A('member/memoji-1.webp'), m2: A('member/memoji-2.webp'), m3: A('member/memoji-3.webp'),
    p16: A('midlife-day.jpg'), p13: A('shanghai-slice.jpg'), p8: A('gameplay/cover-9914401.jpg') };
  const SVG = {
    tray: '<path d="M4 13l2.500-8h11L20 13v6H4z"/><path d="M4 13h5l1 2.500h4L15 13h5"/>',
    check: '<path d="M5 12.500l4.500 4.500L19 7.500"/>',
    belloff: '<path d="M6 16V11a6 6 0 0 1 9-5.200M18 10v6l1.500 2H8"/><path d="M10 20.500a2 2 0 0 0 4 0M4 4l16 16"/>',
    bell: '<path d="M6 16V11a6 6 0 0 1 12 0v5l1.500 2h-15z"/><path d="M10 20.500a2 2 0 0 0 4 0"/>',
    x: '<path d="M6 6l12 12M18 6L6 18"/>',
    search: '<circle cx="11" cy="11" r="6.500"/><path d="M16 16l4.500 4.500"/>',
    pen: '<path d="M12 20H5V5h8"/><path d="M19 4.500a2 2 0 0 1 .5 3L12 15l-3.500.8.8-3.500L17 4.500a1.600 1.600 0 0 1 2 0z"/>',
    more: '<path d="M5 12h.01M12 12h.01M19 12h.01" stroke-width="3.200"/>',
    wifi: '<path d="M2 8.500a15 15 0 0 1 20 0M5.500 12a10 10 0 0 1 13 0M9 15.500a5 5 0 0 1 6 0"/><path d="M12 19h.01" stroke-width="3"/><path d="M3 3l18 18"/>',
  };
  const ic = (k, s) => `<svg class="u3-i" viewBox="0 0 24 24" style="width:${s}px;height:${s}px" aria-hidden="true">${SVG[k]}</svg>`;

  /* ---------------- sample data (prototype only; the release build reads the IM endpoints) ---------------- */
  const CONVS = [
    { id: 'bund', name: '外滩夜行', en: 'Bund Night Walk', img: IMG.p21, last: '今晚带手电筒', lastEn: 'Bring a torch tonight', t: '21:20', at: 9, unread: 2, team: 1, go: { push: 'channel-chat', params: { id: 'c1' } } },
    { id: 'street', name: '街头寻味猎人', en: 'Street Food Hunters', img: IMG.p13, last: '老周：四行仓库那家关门了，换一家', lastEn: 'Lao Zhou: the place at Sihang is closed, let’s switch', t: '21:04', at: 8, unread: 2, team: 1, go: { push: 'channel-chat', params: { name: '街头寻味猎人' } } },
    { id: 'you', name: '阿柚', en: 'Ayou', img: IMG.m2, last: '周日的照片发你了', lastEn: 'Sent you Sunday’s photos', t: '20:58', at: 7, unread: 0, go: { push: 'im-chat', params: { id: 'you' } } },
    { id: 'weekend', name: '周末小队', en: 'Weekend Crew', img: IMG.p16, last: '周日还去吗', lastEn: 'Still on for Sunday?', t: '20:31', at: 6, unread: 1, muted: 1, team: 1, go: { push: 'channel-chat', params: { name: '周末小队' } } },
    { id: 'lin', name: '林野', en: 'Lin Ye', img: IMG.m1, last: '这个角度绝了', lastEn: 'This angle is perfect', t: '昨天', tEn: 'Yesterday', at: 5, unread: 0, go: { push: 'im-chat', params: { id: 'lin' } } },
    { id: 'zhou', name: '老周', en: 'Lao Zhou', img: IMG.m3, last: '位置 · 老码头', lastEn: 'Location · Old Wharf', t: '周日', tEn: 'Sun', at: 4, unread: 0, go: { push: 'im-chat', params: { peer: 'host' } } },
    { id: 'sys', name: '城瘾小助手', en: 'Chein Helper', ini: '城瘾', last: '报名成功 · 外滩夜行', lastEn: 'You’re in · Bund Night Walk', t: '周日', tEn: 'Sun', at: 3, unread: 1, go: { push: 'im-chat', params: { id: 'sys' } } },
    { id: 'ride', name: '苏州河骑行', en: 'Suzhou Creek Ride', img: IMG.p8, last: '队伍已结束，聊天只读', lastEn: 'Team ended · read only', t: '12月8日', tEn: 'Dec 8', at: 2, unread: 0, ended: 1, team: 1, go: { push: 'channel-chat', params: { name: '苏州河骑行' }, pstate: 'ended' } },
  ];
  const REQ = { names: '许言、陈默和另外 1 人', namesEn: 'Xu Yan, Chen Mo and 1 other', n: 3 };
  const NOTES = [
    // 今天
    { id: 'n1', g: 0, unread: 1, av: IMG.m1, html: () => T('<b>林野</b> 邀请你组队', '<b>Lin Ye</b> invited you to a team'), sub: () => T('周末小队 · 12 分钟前', 'Weekend Crew · 12 min ago'), btn: 'join', open: { sheet: 'teamInviteCard' } },
    { id: 'n2', g: 0, unread: 1, av: IMG.p21, sq: 1, html: () => T('<b>外滩夜行</b> 今晚 19:30', '<b>Bund Night Walk</b> tonight 19:30'), sub: () => T('老码头集合 · 2 小时前', 'Meet at the Old Wharf · 2 h ago'), btn: 'route', open: { push: 'ticket-detail', params: { id: 'k1' } } },
    // 这周
    { id: 'n3', g: 1, av: IMG.m2, html: () => T('<b>阿柚</b> 关注了你', '<b>Ayou</b> followed you'), sub: () => T('周五', 'Fri'), btn: 'follow', open: { push: 'friend-profile', params: { id: 'you' } } },
    { id: 'n4', g: 1, med: '外', html: () => T('盖到了 <b>外滩</b> 的印章', 'Collected the <b>Bund</b> stamp'), sub: () => T('周四', 'Thu'), th: IMG.p8, open: { push: 'city-stamp' } },
    { id: 'n5', g: 1, av: IMG.m3, html: () => T('<b>老周</b> 评论了你的帖文', '<b>Lao Zhou</b> commented on your post'), sub: () => T('「那条弄堂现在还能进吗」 · 周四', '“Can you still get into that lane?” · Thu'), th: IMG.p13, open: { push: 'square', params: { id: 'p1' } } },
    { id: 'n6', g: 1, av: IMG.m2, html: () => T('<b>阿柚</b> 赞了你的帖文', '<b>Ayou</b> liked your post'), sub: () => T('周四', 'Thu'), th: IMG.p21, open: { push: 'square', params: { id: 'p1' } } },
    { id: 'n7', g: 1, ini: '夜', html: () => T('<b>群主</b> 在 #闲聊 提到了你', '<b>Host</b> mentioned you in #chat'), sub: () => T('外滩夜行俱乐部 · 周三', 'Bund Night Club · Wed'), open: { push: 'channel-chat', params: { id: 'c1' } } },
    { id: 'n8', g: 1, ini: '夜', html: () => T('<b>外滩夜行俱乐部</b> 通过了你的申请', '<b>Bund Night Club</b> accepted you'), sub: () => T('周三', 'Wed'), open: { push: 'club-detail', params: { id: 'c1' } } },
    { id: 'n9', g: 1, ini: '夜', invite: 1, html: () => T('<b>外滩夜行俱乐部</b> 邀请你合作', '<b>Bund Night Club</b> invited you to collaborate'), sub: () => T('外滩夜行 · 周二', 'Bund Night Walk · Tue'), open: { invite: 'iv1' } },
    // 更早
    { id: 'n10', g: 2, icon: 'check', html: () => T('退款 <b>¥39</b> 已到账', 'Refund of <b>¥39</b> received'), sub: () => T('高温末日逃生 · 12月9日', 'Heatwave Escape · Dec 9'), open: { push: 'order-list' } },
    { id: 'n11', g: 2, icon: 'bell', html: () => T('<b>商家入驻</b> 审核中', '<b>Merchant application</b> in review'), sub: () => T('河畔咖啡 · 12月8日', 'Riverside Café · Dec 8'), open: { push: 'merchant-intro', pstate: 'applied' } },
    { id: 'n12', g: 2, ini: '城', html: () => T('<b>城瘾官方</b> 上新了苏州河胶片计划', '<b>Chein</b> launched Suzhou Creek Film'), sub: () => T('12月8日', 'Dec 8'), open: { push: 'topic-detail', params: { id: 't2' } } },
    { id: 'n13', g: 2, icon: 'bell', html: () => T('<b>圣诞颂歌</b> 12月15日开放报名', '<b>Christmas Carols</b> opens Dec 15'), sub: () => T('12月7日', 'Dec 7'), open: { push: 'activity-list' } },
  ];
  const DAYS = () => [T('今天', 'Today'), T('这周', 'This week'), T('更早', 'Earlier')];

  // page-local state that survives re-draws within the session
  const S = { sel: 0, q: '', gone: {}, read: {}, mute: {}, joined: {}, followed: {}, noteGone: {}, noteRead: {}, seen: {}, extra: {} };
  const PIN_KEY = 'u3-im-pins';
  const pins = {
    get() { try { const v = JSON.parse(localStorage.getItem(PIN_KEY) || 'null'); if (Array.isArray(v)) return v.filter((id) => CONVS.some((c) => c.id === id)).slice(0, 3); } catch (e) { /* storage blocked */ } return S.pins || ['bund', 'you', 'weekend']; },
    set(v) { S.pins = v.slice(0, 3); try { localStorage.setItem(PIN_KEY, JSON.stringify(S.pins)); } catch (e) { /* storage blocked: keep in memory */ } },
  };
  const conv = (id) => CONVS.find((c) => c.id === id);
  const nm = (c) => (en() ? c.en : c.name);
  const unreadOf = (c) => (S.read[c.id] ? 0 : c.unread + (S.extra[c.id] ? 1 : 0));
  const muted = (c) => (c.id in S.mute ? S.mute[c.id] : !!c.muted);
  const lastOf = (c) => (S.extra[c.id] ? S.extra[c.id].text : en() ? c.lastEn : c.last);
  const msgTotal = () => CONVS.filter((c) => !S.gone[c.id] && !muted(c)).reduce((n, c) => n + unreadOf(c), 0);
  const notes = (st) => (st === 'empty' ? [] : NOTES.filter((n) => !S.noteGone[n.id]));
  const noteTotal = (st) => notes(st).filter((n) => n.unread && !S.noteRead[n.id]).length;

  /* ---------------- pieces ---------------- */
  const av = (c, s) => (c.img ? `<img class="u3-av" src="${c.img}" alt="" style="width:${s}px;height:${s}px">`
    : `<span class="u3-av u3-ini u3-w" style="width:${s}px;height:${s}px;font-size:${Math.round(s * 0.3)}px" aria-hidden="true">${esc(c.ini)}</span>`);
  const count = (n, grey) => (n ? `<span class="u3-n${grey ? ' m' : ''}">${n > 99 ? '99+' : n}</span>` : '');
  function pinCell(c) {
    const n = unreadOf(c); const m = muted(c);
    const say = n ? `<span class="say${m ? ' g' : ''}${S.seen['p:' + c.id + ':' + n] ? ' seen' : ''}" data-u3-say="${c.id}:${n}">${esc(lastOf(c))}</span>` : '';
    const lab = `${nm(c)}${n ? T(`，${n} 条未读`, `, ${n} unread`) : ''}，${lastOf(c)}`;
    return `<button class="u3-pin" data-u3-open="${c.id}" data-u3-lp="${c.id}" aria-label="${esc(lab)}">${say}${av(c, 82)}<span class="nm">${esc(nm(c))}</span></button>`;
  }
  function row(c) {
    const n = unreadOf(c); const m = muted(c);
    const lab = `${nm(c)}，${lastOf(c)}，${en() ? c.tEn || c.t : c.t}${n ? T(`，${n} 条未读`, `, ${n} unread`) : ''}${m ? T('，已静音', ', muted') : ''}`;
    return `<div class="u3-sw" data-u3-item="${c.id}"><div class="acts" aria-hidden="true"><button tabindex="-1" data-u3-act="read" data-id="${c.id}">${ic('check', 19)}${T('标已读', 'Read')}</button><button tabindex="-1" data-u3-act="mute" data-id="${c.id}">${ic(m ? 'bell' : 'belloff', 19)}${m ? T('取消静音', 'Unmute') : T('静音', 'Mute')}</button><button tabindex="-1" class="d" data-u3-act="del" data-id="${c.id}">${ic('x', 19)}${T('删除', 'Delete')}</button></div>
      <div class="u3-row" role="button" tabindex="0" data-u3-open="${c.id}" data-u3-lp="${c.id}" aria-label="${esc(lab)}">${av(c, 50)}<div class="tx"><b><span class="t">${esc(nm(c))}</span><em>${esc(en() ? c.tEn || c.t : c.t)}</em></b><p><span>${esc(lastOf(c))}</span>${count(n, m)}</p></div></div></div>`;
  }
  const reqRow = () => `<div class="u3-row u3-req" role="button" tabindex="0" data-u3-req aria-label="${esc(T(`私信请求，${REQ.n} 个，${REQ.names}`, `Message requests, ${REQ.n}, ${REQ.namesEn}`))}"><span class="u3-c" style="width:50px;height:50px;background:#1c1c1e">${ic('tray', 23)}</span><div class="tx"><b><span class="t">${T('私信请求', 'Message requests')}</span><em></em></b><p><span>${esc(en() ? REQ.namesEn : REQ.names)}</span><span class="u3-n m">${REQ.n}</span></p></div></div>`;
  const box = (title, btn, on) => `<div class="u3-state"><b>${esc(title)}</b>${btn ? `<button class="u3-pill"${P.ui.attrs(on)}>${esc(btn)}</button>` : ''}</div>`;
  const banner = (txt, retry) => `<div class="u3-ban" role="status">${ic('wifi', 17)}<span>${esc(txt)}</span>${retry ? `<button data-u3-retry>${T('重试', 'Retry')}</button>` : ''}</div>`;
  const skelRows = (k, s) => Array.from({ length: k }, () => `<div class="u3-row u3-sk"><i style="width:${s}px;height:${s}px;border-radius:50%"></i><div class="tx"><i style="width:42%;height:14px"></i><i style="width:76%;height:12px;margin-top:8px"></i></div></div>`).join('');

  function msgPane(st) {
    if (st === 'loading') return `<div class="u3-pins" aria-hidden="true">${'<div><i class="u3-skc" style="width:82px;height:82px"></i><i class="u3-skc" style="width:44px;height:11px;border-radius:6px"></i></div>'.repeat(3)}</div>${skelRows(6, 50)}`;
    if (st === 'error') return box(T('加载失败', 'Couldn’t load'), T('重试', 'Retry'), { busy: '', busyThen: JSON.stringify({ state: 'normal' }) });
    if (st === 'empty') return box(T('还没有消息', 'No messages yet'), T('去发现找人', 'Find people'), { tab: 'clubs' });
    const pinned = pins.get().map(conv).filter((c) => c && !S.gone[c.id]);
    const list = CONVS.filter((c) => !S.gone[c.id] && !pinned.includes(c)).sort((a, b) => b.at - a.at);
    const req = st !== 'no-requests';
    const top = st === 'refresh-error' ? banner(T('没刷新成功', 'Couldn’t refresh'), 1) : st === 'offline' ? banner(T('没有网络', 'Offline')) : '';
    return `${top}${pinned.length ? `<div class="u3-pins" data-u3-pins>${pinned.map(pinCell).join('')}</div>` : '<div style="height:10px"></div>'}
      <div data-u3-list>${req ? reqRow() : ''}${list.map(row).join('')}</div><p class="u3-none" data-u3-none hidden>${T('没有找到', 'No results')}</p>`;
  }
  function noteBtn(n) {
    if (n.btn === 'join') return S.joined[n.id] ? `<button class="u3-act g" data-u3-nb="joined" data-id="${n.id}">${T('已加入', 'Joined')}</button>` : `<button class="u3-act" data-u3-nb="join" data-id="${n.id}">${T('加入', 'Join')}</button>`;
    if (n.btn === 'route') return `<button class="u3-act g" data-u3-nb="route" data-id="${n.id}">${T('路线', 'Route')}</button>`;
    if (n.btn === 'follow') return S.followed[n.id] ? `<button class="u3-act g" data-u3-nb="followed" data-id="${n.id}">${T('已回关', 'Following')}</button>` : `<button class="u3-act g" data-u3-nb="follow" data-id="${n.id}">${T('回关', 'Follow back')}</button>`;
    return n.th ? `<img class="u3-th" src="${n.th}" alt="">` : '';
  }
  function noteRow(n) {
    const lead = n.av ? `<img class="u3-av" src="${n.av}" alt="" style="width:44px;height:44px${n.sq ? ';border-radius:12px' : ''}">`
      : n.med ? `<span class="u3-med" style="width:44px;height:44px;font-size:19px" aria-hidden="true"><span>${esc(n.med)}</span></span>`
        : n.ini ? `<span class="u3-av u3-ini" style="width:44px;height:44px;font-size:17px" aria-hidden="true">${esc(n.ini)}</span>`
          : `<span class="u3-c" style="width:44px;height:44px">${ic(n.icon, 21)}</span>`;
    const txt = n.html(); const plain = txt.replace(/<[^>]+>/g, '');
    return `<div class="u3-nt${n.unread && !S.noteRead[n.id] ? ' un' : ''}" data-u3-note="${n.id}"><button class="u3-ntb" data-u3-nopen="${n.id}" data-u3-nlp="${n.id}" aria-label="${esc(plain + '，' + n.sub())}">${lead}<span class="tx">${txt}<small>${esc(n.sub())}</small></span></button>${noteBtn(n)}</div>`;
  }
  function notePane(st, merchant) {
    if (st === 'loading') return `<div class="u3-day"><i class="u3-skc" style="width:40px;height:12px;border-radius:6px;display:block"></i></div>${skelRows(7, 44)}`;
    if (st === 'error') return box(T('加载失败', 'Couldn’t load'), T('重试', 'Retry'), { busy: '', busyThen: JSON.stringify({ state: 'normal' }) });
    const list = notes(st);
    if (!list.length) return box(T('还没有通知', 'No notifications yet'), T('去逛逛', 'Explore'), { tab: 'home' });
    const top = st === 'offline' ? banner(T('没有网络', 'Offline')) : st === 'invite-error' ? banner(T('邀请没读到', 'Couldn’t load invites'), 1) : '';
    const alert = merchant ? (() => {
      const on = st === 'alert-on'; const un = st === 'alert-unsupported';
      return `<div class="u3-cell"><span class="tx">${T('邀约提醒', 'Invite alerts')}${un ? `<small>${T('系统通知已关闭', 'Notifications are off in Settings')}</small>` : ''}</span>${un ? `<button class="u3-act g" data-u3-settings>${T('去设置', 'Settings')}</button>` : `<button class="u3-tg${on ? ' on' : ''}" role="switch" aria-checked="${on}" aria-label="${T('邀约提醒', 'Invite alerts')}" data-u3-alert></button>`}</div>`;
    })() : '';
    const g = [0, 1, 2].map((k) => { const r = list.filter((n) => n.g === k); return r.length ? `<div class="u3-day">${DAYS()[k]}</div>${r.map(noteRow).join('')}` : ''; }).join('');
    return `${top}${alert}<div data-u3-notes>${g}</div><p class="u3-none" data-u3-nnone hidden>${T('没有找到', 'No results')}</p>`;
  }

  const MSG_STATES = ['normal', 'loading', 'empty', 'error', 'signed-out', 'refresh-error', 'offline', 'merchant', 'invite-error', 'alert-on', 'alert-off', 'alert-unsupported', 'no-requests', 'incoming', 'pins-full', 'swiped'];
  const NOTE_STATES = ['normal', 'loading', 'empty', 'error', 'signed-out', 'offline', 'invite'];
  const MERCHANT = { merchant: 1, 'invite-error': 1, 'alert-on': 1, 'alert-off': 1, 'alert-unsupported': 1 };

  function view(ctx, notifPage) {
    const st = ctx.state;
    if (st === 'signed-out') return `<div class="u3-wrap" data-sw="1"><div class="u3-ttl"><span class="on">${T('消息', 'Messages')}</span><span>${T('通知', 'Notifications')}</span></div>${box(T('登录后查看消息', 'Sign in to see messages'), T('登录', 'Sign in'), { push: 'login' })}</div>`;
    const sel = notifPage || MERCHANT[st] ? 1 : (ctx.params && ctx.params.tab === 'notifications' ? 1 : 0);
    S.sel = sel;
    const mSt = notifPage ? (st === 'offline' ? 'offline' : 'normal') : st;
    const nSt = notifPage ? (st === 'invite' ? 'normal' : st) : (MERCHANT[st] ? st : st === 'offline' ? 'offline' : 'normal');
    const mt = /loading|error|empty/.test(mSt) ? 0 : msgTotal(); const ntot = nSt === 'loading' || nSt === 'error' ? 0 : noteTotal(nSt);
    const sup = (n, k) => `<sup data-u3-count="${k}" aria-hidden="true">${n || ''}</sup>`;
    return `<div class="u3-wrap" data-sw="1" data-u3-sel="${sel}" data-u3-st="${esc(st)}">
      <div class="u3-ttl" role="tablist"><button role="tab" data-u3-tab="0" aria-selected="${sel === 0}" class="${sel === 0 ? 'on' : ''}" aria-label="${T('消息', 'Messages')}${mt ? T(`，${mt} 条未读`, `, ${mt} unread`) : ''}">${T('消息', 'Messages')}${sup(mt, 'm')}</button><button role="tab" data-u3-tab="1" aria-selected="${sel === 1}" class="${sel === 1 ? 'on' : ''}" aria-label="${T('通知', 'Notifications')}${ntot ? T(`，${ntot} 条未读`, `, ${ntot} unread`) : ''}">${T('通知', 'Notifications')}${sup(ntot, 'n')}</button></div>
      <div class="u3-pager" data-u3-pager><div class="u3-track" data-u3-track style="transform:translateX(${-sel * 100}%)">
        <section class="u3-pane${sel === 0 ? '' : ' off'}" role="tabpanel" data-u3-pane="0" data-st="${esc(mSt)}">${msgPane(mSt)}</section>
        <section class="u3-pane${sel === 1 ? '' : ' off'}" role="tabpanel" data-u3-pane="1" data-st="${esc(nSt)}">${notePane(nSt, !!MERCHANT[st])}</section>
      </div></div>
      <div class="u3-dock"><label class="u3-sf">${ic('search', 19)}<input type="search" data-u3-q placeholder="${T('搜索', 'Search')}" aria-label="${T('搜索', 'Search')}" value="${esc(S.q)}" enterkeyhint="search"></label><button class="u3-c u3-pen" style="width:46px;height:46px" data-push="im-new" aria-label="${T('写消息', 'New message')}">${ic('pen', 23)}</button></div>
    </div>`;
  }

  /* ---------------- behaviour ---------------- */
  const top = () => (CH.top ? CH.top() : document.querySelector('#stack .screen:last-child'));
  const root = () => { const t = top(); return t && t.querySelector('.u3-wrap[data-u3-sel]') ? t : null; };
  const reduce = () => { const ph = document.getElementById('phone'); return (ph && ph.classList.contains('reduce-motion')) || (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches); };
  const eat = () => { CH.suppress = true; setTimeout(() => { CH.suppress = false; }, 60); };
  const OFF = [72, 72, 74]; const ON = [255, 255, 255];
  const mix = (p) => `rgb(${OFF.map((o, i) => Math.round(o + (ON[i] - o) * p)).join(',')})`;

  function roll(el, n) {
    if (!el) return; const cur = el.textContent; const nxt = n ? String(n) : '';
    if (cur === nxt) return;
    if (reduce() || !el.animate) { el.textContent = nxt; return; }
    const up = (+nxt || 0) > (+cur || 0);
    el.animate([{ transform: 'translateY(0)', opacity: 1 }, { transform: `translateY(${up ? -8 : 8}px)`, opacity: 0 }], { duration: 140, easing: 'ease-in' }).onfinish = () => {
      el.textContent = nxt; el.animate([{ transform: `translateY(${up ? 8 : -8}px)`, opacity: 0 }, { transform: 'none', opacity: 1 }], { duration: 220, easing: 'cubic-bezier(.2,.9,.3,1.2)' });
    };
  }
  function syncCounts(r) {
    const w = r.querySelector('.u3-wrap'); const mp = r.querySelector('[data-u3-pane="0"]'); const np = r.querySelector('[data-u3-pane="1"]');
    const mOk = mp && !/loading|error|empty/.test(mp.dataset.st); const nOk = np && !/loading|error/.test(np.dataset.st);
    const m = mOk ? msgTotal() : 0; const n = nOk ? noteTotal(np.dataset.st) : 0;
    roll(r.querySelector('[data-u3-count="m"]'), m); roll(r.querySelector('[data-u3-count="n"]'), n);
    const tb = w.querySelectorAll('[data-u3-tab]');
    tb[0].setAttribute('aria-label', T('消息', 'Messages') + (m ? T(`，${m} 条未读`, `, ${m} unread`) : ''));
    tb[1].setAttribute('aria-label', T('通知', 'Notifications') + (n ? T(`，${n} 条未读`, `, ${n} unread`) : ''));
  }
  // re-draw one pane in place (keeps scroll, the pager position and the search text)
  function redraw(which) {
    const r = root(); if (!r) return;
    const pane = r.querySelector(`[data-u3-pane="${which}"]`); if (!pane) return;
    const st = pane.dataset.st; const w = r.querySelector('.u3-wrap');
    pane.innerHTML = which === 0 ? msgPane(st) : notePane(st, !!MERCHANT[w.dataset.u3St]);
    bindPane(r, which); filter(r); syncCounts(r);
  }

  function setSel(r, sel, animate) {
    const w = r.querySelector('.u3-wrap'); const tr = r.querySelector('[data-u3-track]');
    S.sel = sel; w.dataset.u3Sel = sel;
    const panes = r.querySelectorAll('[data-u3-pane]'); panes.forEach((p) => p.classList.remove('off'));
    tr.style.transition = animate && !reduce() ? 'transform .42s cubic-bezier(.2,.85,.25,1)' : 'none';
    tr.style.transform = `translateX(${-sel * 100}%)`;
    if (reduce() && animate) { const p = panes[sel]; p.animate && p.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 220 }); }
    w.querySelectorAll('[data-u3-tab]').forEach((b, i) => { b.classList.toggle('on', i === sel); b.style.color = ''; b.setAttribute('aria-selected', String(i === sel)); });
    clearTimeout(r._u3t); r._u3t = setTimeout(() => { panes.forEach((p, i) => p.classList.toggle('off', i !== sel)); }, animate && !reduce() ? 430 : 0);
    if (P.haptic && animate) P.haptic('selection');
  }

  function bindPager(r) {
    const pager = r.querySelector('[data-u3-pager]'); const tr = r.querySelector('[data-u3-track]'); const w = r.querySelector('.u3-wrap');
    if (!pager) return;
    const tabs = w.querySelectorAll('[data-u3-tab]');
    tabs.forEach((b, i) => b.addEventListener('click', () => { if (S.sel !== i) setSel(r, i, true); else r.scrollTo({ top: 0, behavior: 'smooth' }); }));
    let g = null;
    pager.addEventListener('pointerdown', (e) => {
      if (S.sel === 0 && e.target.closest('.u3-sw')) return; // a chat row: its own swipe wins
      if (e.target.closest('input,.u3-tg')) return;
      g = { x: e.clientX, y: e.clientY, dx: 0, on: false, t: e.timeStamp, W: pager.clientWidth };
    });
    pager.addEventListener('pointermove', (e) => {
      if (!g) return; const dx = e.clientX - g.x; const dy = e.clientY - g.y;
      if (!g.on) { if (Math.abs(dx) > 10 && Math.abs(dx) > Math.abs(dy) * 1.3) { g.on = true; pager.setPointerCapture(e.pointerId); r.querySelectorAll('[data-u3-pane]').forEach((p) => p.classList.remove('off')); tr.style.transition = 'none'; clearTimeout(r._u3lp); } else { if (Math.abs(dy) > 10) g = null; return; } }
      let x = -S.sel * g.W + dx; if (x > 0) x *= 0.3; if (x < -g.W) x = -g.W + (x + g.W) * 0.3;
      g.dx = dx; g.v = dx / Math.max(1, e.timeStamp - g.t);
      tr.style.transform = `translateX(${x}px)`;
      const p = Math.min(1, Math.max(0, -x / g.W)); tabs[0].style.color = mix(1 - p); tabs[1].style.color = mix(p);
    });
    const end = () => {
      if (!g) return; const s = g; g = null; if (!s.on) return; eat();
      let to = S.sel; if (s.dx < -s.W * 0.3 || (s.dx < -30 && s.v < -0.5)) to = 1; else if (s.dx > s.W * 0.3 || (s.dx > 30 && s.v > 0.5)) to = 0;
      setSel(r, to, true);
    };
    pager.addEventListener('pointerup', end); pager.addEventListener('pointercancel', end);
  }

  // long press = the context menu (action sheet in the prototype)
  function longPress(el, fn) {
    let t = null; let x = 0; let y = 0;
    el.addEventListener('pointerdown', (e) => { x = e.clientX; y = e.clientY; clearTimeout(t); t = setTimeout(() => { t = null; el._lp = Date.now(); fn(); }, 480); });
    const stop = () => { clearTimeout(t); t = null; };
    el.addEventListener('pointermove', (e) => { if (Math.abs(e.clientX - x) > 8 || Math.abs(e.clientY - y) > 8) stop(); });
    el.addEventListener('pointerup', stop); el.addEventListener('pointercancel', stop); el.addEventListener('pointerleave', stop);
    el.addEventListener('contextmenu', (e) => { e.preventDefault(); stop(); el._lp = Date.now(); fn(); });
    el.addEventListener('click', (e) => { if (el._lp && Date.now() - el._lp < 900) { e.stopPropagation(); e.preventDefault(); } }, true);
  }
  const W_ACTS = 198;
  function closeRows(r, except) { r.querySelectorAll('.u3-sw .u3-row').forEach((x) => { if (x !== except && x._off) { x._off = 0; x.style.transform = ''; x.parentNode.classList.remove('open', 'full'); } }); }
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
      if (!s.on) { if (s.base) { rowEl._off = 0; rowEl.style.transform = ''; item.classList.remove('open'); eat(); } return; }
      eat();
      if (s.full) { rowEl._off = 0; rowEl.style.transform = ''; item.classList.remove('full'); askDelete(id); return; }
      rowEl._off = s.dx < -70 ? -W_ACTS : 0; rowEl.style.transform = rowEl._off ? `translateX(${rowEl._off}px)` : '';
      if (!rowEl._off) setTimeout(() => { if (!rowEl._off) item.classList.remove('open'); }, 380);
    };
    rowEl.addEventListener('pointerup', end); rowEl.addEventListener('pointercancel', end);
    rowEl.addEventListener('keydown', (e) => { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); rowEl.click(); } });
  }

  function openConv(id) {
    const c = conv(id); if (!c) return;
    if (unreadOf(c)) { S.read[id] = true; delete S.extra[id]; setTimeout(() => redraw(0), 400); }
    P.run(c.go);
  }
  function askDelete(id) {
    const c = conv(id);
    P.openDialog({ title: T('删除这个聊天？', 'Delete this chat?'), msg: T('聊天记录会从这台设备上删除。', 'The history is removed from this device.'), ok: T('删除', 'Delete'), danger: true, then: { chanact: 'u3ImDelGo', chanarg: id } });
    return c;
  }
  CH.acts.u3ImDelGo = (id) => {
    const r = root(); const el = r && r.querySelector(`[data-u3-item="${id}"], .u3-pin[data-u3-open="${id}"]`);
    const done = () => { S.gone[id] = true; pins.set(pins.get().filter((x) => x !== id)); redraw(0); };
    if (el && !reduce()) { el.style.maxHeight = el.offsetHeight + 'px'; el.classList.add('u3-out'); setTimeout(done, 320); } else done();
    P.toast(T('已删除', 'Deleted'));
  };
  CH.acts.u3ImRead = (id) => { S.read[id] = true; delete S.extra[id]; redraw(0); };
  CH.acts.u3ImMute = (id) => { const c = conv(id); S.mute[id] = !muted(c); redraw(0); P.toast(muted(c) ? T('已静音', 'Muted') : T('已取消静音', 'Unmuted')); };
  CH.acts.u3ImPin = (id) => {
    const cur = pins.get();
    if (cur.includes(id)) { pins.set(cur.filter((x) => x !== id)); redraw(0); return; }
    if (cur.length < 3) { pins.set(cur.concat([id])); redraw(0); return; }
    P.openActionSheet({ title: T('最多置顶 3 个，替换哪一个？', 'Up to 3 pins. Replace which one?'), items: cur.map((x) => ({ t: nm(conv(x)), chanact: 'u3ImPinSwap', chanarg: { out: x, in: id } })) });
  };
  CH.acts.u3ImPinSwap = (a) => { pins.set(pins.get().map((x) => (x === a.out ? a.in : x))); redraw(0); };
  function convMenu(id) {
    const c = conv(id); const pinned = pins.get().includes(id);
    P.openActionSheet({ title: nm(c), items: [
      { t: pinned ? T('取消置顶', 'Unpin') : T('置顶', 'Pin'), chanact: 'u3ImPin', chanarg: id },
      { t: muted(c) ? T('取消静音', 'Unmute') : T('静音', 'Mute'), chanact: 'u3ImMute', chanarg: id },
      { t: T('删除', 'Delete'), destructive: true, chanact: 'u3ImDelAsk', chanarg: id },
    ] });
  }
  CH.acts.u3ImDelAsk = (id) => setTimeout(() => askDelete(id), 330);
  CH.acts.u3NoteRead = (id) => { S.noteRead[id] = true; redraw(1); };
  CH.acts.u3NoteDel = (id) => { const r = root(); const el = r && r.querySelector(`[data-u3-note="${id}"]`); const done = () => { S.noteGone[id] = true; redraw(1); }; if (el && !reduce()) { el.style.maxHeight = el.offsetHeight + 'px'; el.classList.add('u3-out'); setTimeout(done, 320); } else done(); P.toast(T('已删除', 'Deleted')); };
  CH.acts.u3ReadAll = () => { CONVS.forEach((c) => { S.read[c.id] = true; delete S.extra[c.id]; }); NOTES.forEach((n) => { S.noteRead[n.id] = true; }); redraw(0); redraw(1); P.toast(T('已全部标为已读', 'All marked as read')); };

  function openNote(id) {
    const n = NOTES.find((x) => x.id === id); if (!n) return;
    if (n.unread && !S.noteRead[id]) { S.noteRead[id] = true; setTimeout(() => redraw(1), 400); }
    if (n.open.invite) { CH.curInvite = { id: n.open.invite, box: 'in' }; P.openSheet('invite'); return; }
    P.run(n.open);
  }
  function noteButton(kind, id) {
    const n = NOTES.find((x) => x.id === id);
    if (kind === 'join') { S.joined[id] = true; S.noteRead[id] = true; redraw(1); if (P.haptic) P.haptic('success'); P.toast(T('已加入周末小队', 'Joined Weekend Crew')); return; }
    if (kind === 'joined') return P.run({ push: 'team-detail' });
    if (kind === 'route') { S.noteRead[id] = true; redraw(1); return P.run({ push: 'roam-map' }); }
    if (kind === 'follow') { S.followed[id] = true; redraw(1); return; }
    if (kind === 'followed') return P.run(n.open);
  }

  function filter(r) {
    const q = S.q.trim().toLowerCase(); const w = r.querySelector('.u3-wrap'); if (!w) return;
    w.classList.toggle('q', !!q);
    let hit = 0;
    r.querySelectorAll('[data-u3-list] > .u3-sw').forEach((el) => { const show = !q || el.textContent.toLowerCase().includes(q); el.hidden = !show; if (show) hit++; });
    const none = r.querySelector('[data-u3-none]'); if (none) none.hidden = !q || !!hit;
    let nh = 0;
    r.querySelectorAll('[data-u3-notes] > .u3-nt').forEach((el) => { const show = !q || el.textContent.toLowerCase().includes(q); el.hidden = !show; if (show) nh++; });
    r.querySelectorAll('[data-u3-notes] > .u3-day').forEach((d) => { let s = d.nextElementSibling; let any = false; while (s && !s.classList.contains('u3-day')) { if (!s.hidden) any = true; s = s.nextElementSibling; } d.hidden = !any; });
    const nn = r.querySelector('[data-u3-nnone]'); if (nn) nn.hidden = !q || !!nh;
  }

  function popBubbles(r) {
    r.querySelectorAll('[data-u3-say]').forEach((b, i) => {
      const k = 'p:' + b.dataset.u3Say.replace(':', ':'); const key = 'p:' + b.dataset.u3Say;
      if (S.seen[key] || b.classList.contains('seen')) return; S.seen[key] = true; void k;
      if (reduce() || !b.animate) { b.animate && b.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 250, delay: 300 + i * 150, fill: 'backwards' }); return; }
      // spring ≈ response .4 / damping .7: overshoots once, settles by .6 s
      b.animate([{ transform: 'translateX(-50%) translateY(14px) scale(.5)', opacity: 0 }, { transform: 'translateX(-50%) translateY(-2px) scale(1.06)', opacity: 1, offset: 0.6 }, { transform: 'translateX(-50%) translateY(0) scale(1)', opacity: 1 }], { duration: 600, delay: 450 + i * 250, easing: 'cubic-bezier(.2,.9,.3,1.1)', fill: 'backwards' });
    });
  }

  function bindPane(r, which) {
    const pane = r.querySelector(`[data-u3-pane="${which}"]`); if (!pane) return;
    if (which === 0) {
      pane.querySelectorAll('[data-u3-open]').forEach((el) => {
        el.addEventListener('click', (e) => { if (CH.suppress) return; e.stopPropagation(); openConv(el.dataset.u3Open); });
        longPress(el, () => convMenu(el.dataset.u3Lp));
      });
      pane.querySelectorAll('.u3-sw > .u3-row').forEach((el) => bindRow(r, el));
      pane.querySelectorAll('[data-u3-act]').forEach((b) => b.addEventListener('click', (e) => {
        e.stopPropagation(); const id = b.dataset.id; const k = b.dataset.u3Act; closeRows(r);
        if (k === 'read') CH.acts.u3ImRead(id); else if (k === 'mute') CH.acts.u3ImMute(id); else askDelete(id);
      }));
      const req = pane.querySelector('[data-u3-req]');
      if (req) { req.addEventListener('click', () => P.run({ push: 'im-requests' })); req.addEventListener('keydown', (e) => { if (e.key === 'Enter') req.click(); }); }
      popBubbles(r);
    } else {
      pane.querySelectorAll('[data-u3-nopen]').forEach((el) => {
        el.addEventListener('click', (e) => { e.stopPropagation(); openNote(el.dataset.u3Nopen); });
        longPress(el, () => { const id = el.dataset.u3Nlp; P.openActionSheet({ items: [{ t: T('标为已读', 'Mark as read'), chanact: 'u3NoteRead', chanarg: id }, { t: T('删除', 'Delete'), destructive: true, chanact: 'u3NoteDel', chanarg: id }] }); });
      });
      pane.querySelectorAll('[data-u3-nb]').forEach((b) => b.addEventListener('click', (e) => { e.stopPropagation(); noteButton(b.dataset.u3Nb, b.dataset.id); }));
      const tg = pane.querySelector('[data-u3-alert]');
      if (tg) tg.addEventListener('click', () => { const on = !tg.classList.contains('on'); P.nav.setState(on ? 'alert-on' : 'alert-off'); P.toast(on ? T('已开启邀约提醒', 'Invite alerts on') : T('已关闭邀约提醒', 'Invite alerts off')); });
      const gs = pane.querySelector('[data-u3-settings]'); if (gs) gs.addEventListener('click', () => P.run({ push: 'notify-settings' }));
    }
    pane.querySelectorAll('[data-u3-retry]').forEach((b) => b.addEventListener('click', () => {
      const ban = b.closest('.u3-ban'); b.disabled = true; b.textContent = '…';
      setTimeout(() => { if (ban) ban.remove(); P.nav.setState(MERCHANT[r.querySelector('.u3-wrap').dataset.u3St] ? 'merchant' : 'normal'); }, 800);
    }));
  }

  function bind(r, ctx) {
    if (!r.querySelector('.u3-wrap[data-u3-sel]')) return;
    bindPager(r); bindPane(r, 0); bindPane(r, 1);
    const q = r.querySelector('[data-u3-q]');
    if (q) { q.addEventListener('input', () => { S.q = q.value; filter(r); }); q.addEventListener('keydown', (e) => { if (e.key === 'Escape') { q.value = ''; S.q = ''; filter(r); q.blur(); } }); }
    filter(r);
    r.addEventListener('pointerdown', (e) => { if (!e.target.closest('.u3-sw')) closeRows(r); });
    const st = ctx.state;
    if (st === 'incoming') setTimeout(() => { if (!r.isConnected) return; S.extra.you = { text: T('到老码头了吗', 'At the Old Wharf yet?') }; S.read.you = false; redraw(0); }, 1400);
    if (st === 'pins-full') setTimeout(() => { if (r.isConnected) CH.acts.u3ImPin('lin'); }, 700);
    if (st === 'swiped') setTimeout(() => { const row0 = r.querySelector('[data-u3-item="street"] > .u3-row'); if (!row0) return; row0.parentNode.classList.add('open'); row0._off = -W_ACTS; row0.style.transform = `translateX(${-W_ACTS}px)`; }, 500);
  }

  /* ---------------- page definitions (same ids, routes and incoming links) ---------------- */
  const MORE = () => ({ items: [
    { t: T('全部标为已读', 'Mark all as read'), chanact: 'u3ReadAll' },
    { t: T('消息通知设置', 'Notification settings'), push: 'notify-settings' },
    { t: T('私信与帖文隐私', 'Message privacy'), push: 'social-privacy' },
    { t: T('黑名单', 'Blocked'), push: 'blocked-users' },
    { t: T('我的举报', 'My reports'), push: 'report-list' },
  ] });
  const nav = (ctx) => ({ clear: true, title: '', right: ctx.state === 'signed-out' ? [] : [{ icon: 'ellipsis', label: T('更多', 'More'), on: { asheet: MORE() } }] });
  const im = P.pages[ID];
  const common = { large: false, tabbar: false, dockHide: true, _imNew: true, _z: true, nav };
  if (im) {
    Object.assign(im, common, { title: '消息', states: MSG_STATES, render: (ctx) => view(ctx, false), bind });
    im.sheets = Object.assign({}, im.sheets || {});
  } else {
    P.page(Object.assign({ id: ID, title: '消息', area: '频道与消息', route: '/subpackageB/pages/im/list/index', states: MSG_STATES, render: (ctx) => view(ctx, false), bind }, common));
    P.parents[ID] = 'channel';
  }
  const nt = P.pages.notifications;
  if (nt) Object.assign(nt, common, { title: '通知', states: NOTE_STATES, render: (ctx) => view(ctx, true), bind, sheets: Object.assign({}, nt.sheets || {}, { invite: im && im.sheets && im.sheets.invite }) });
  // the merchant invitation sheet (合作邀请) stays: notifications needs it too
  if (nt && !(im && im.sheets && im.sheets.invite)) delete nt.sheets.invite;
  if (P.stateNames) Object.assign(P.stateNames, { 'no-requests': '没有私信请求', incoming: '新消息冒泡', 'pins-full': '置顶已满', swiped: '左滑露出操作' });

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

  /* ---------------- CSS (scoped to the two screens) ---------------- */
  const S0 = '#stack .screen:is([data-page="im-list"],[data-page="notifications"])';
  const css = `
${S0}{background:#000!important;--bg:#000}
${S0}>.amb{display:none}
${S0}>.nav .glass-btn,${S0}>.nav .glass-btn.plain{width:44px;min-width:44px;padding:0;background:rgba(44,44,46,.72);border:0;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14);color:#fff}
${S0}>.nav::before{display:none}
${S0} .u3-wrap{min-height:768px;display:flex;flex-direction:column;color:#fff;font-family:var(--sys)}
${S0} .u3-i{stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
${S0} .u3-av{border-radius:50%;object-fit:cover;flex:0 0 auto;display:block}
${S0} .u3-ini{background:#2c2c2e;color:#fff;font-weight:600;display:flex;align-items:center;justify-content:center}
${S0} .u3-ini.u3-w{background:#fff;color:#000}
${S0} .u3-c{border-radius:50%;background:rgba(44,44,46,.72);-webkit-backdrop-filter:blur(18px);backdrop-filter:blur(18px);display:flex;align-items:center;justify-content:center;color:#fff;flex:0 0 auto;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14);border:0;padding:0}
${S0} .u3-ttl{display:flex;gap:16px;padding:10px 18px 4px}
${S0} .u3-ttl button{background:none;border:0;padding:0;font:700 30px/1.2 var(--sysd);letter-spacing:-.01em;color:#48484a;cursor:pointer;transition:color .3s;min-height:44px}
${S0} .u3-ttl button.on,${S0} .u3-ttl span.on{color:#fff}
${S0} .u3-ttl span{font:700 30px/1.2 var(--sysd);color:#48484a}
${S0} .u3-ttl sup{display:inline-block;font-size:12px;font-weight:600;color:#8e8e93;margin-left:3px;vertical-align:14px;letter-spacing:0;min-width:7px}
${S0} .u3-pager{overflow:hidden;touch-action:pan-y;flex:1}
${S0} .u3-track{display:flex;align-items:flex-start;will-change:transform}
${S0} .u3-pane{flex:0 0 100%;min-width:0}
${S0} .u3-pane.off{height:0;overflow:hidden;visibility:hidden}
${S0} .u3-pins{display:grid;grid-template-columns:repeat(3,1fr);padding:34px 10px 8px}
${S0} .u3-pins>div{display:flex;flex-direction:column;align-items:center;gap:7px}
${S0} .u3-pin{display:flex;flex-direction:column;align-items:center;position:relative;font-size:12.5px;color:#d1d1d6;gap:7px;background:none;border:0;padding:0;cursor:pointer;font-family:inherit;max-width:100%;transition:transform .2s var(--spring)}
${S0} .u3-pin:active{transform:scale(.96)}
${S0} .u3-pin .nm{max-width:100%;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
${S0} .u3-pin .say{position:absolute;top:-22px;left:50%;transform:translateX(-50%);max-width:96px;background:#fff;color:#000;border-radius:14px;padding:5px 10px;font-size:12px;line-height:1.25;z-index:2;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
${S0} .u3-pin .say.g{background:#2c2c2e;color:#fff}
${S0} .u3-row{display:flex;gap:12px;align-items:center;padding:9px 18px;background:#000;position:relative;cursor:pointer;touch-action:pan-y;user-select:none;-webkit-user-select:none}
${S0} .u3-row:active{background:#1c1c1e}
${S0} .u3-row .tx{flex:1;min-width:0;border-bottom:.5px solid #2c2c2e;padding-bottom:11px;margin-bottom:-9px}
${S0} [data-u3-list]>:last-child .u3-row .tx,${S0} [data-u3-list]>.u3-row:last-child .tx{border-bottom:0}
${S0} .u3-row b{font-size:16px;font-weight:600;display:flex;justify-content:space-between;align-items:baseline;gap:8px}
${S0} .u3-row b .t{min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
${S0} .u3-row b em{font-style:normal;font-weight:400;font-size:12.5px;color:#8e8e93;flex:0 0 auto}
${S0} .u3-row p{color:#8e8e93;font-size:14px;margin:1px 0 0;display:flex;gap:8px;align-items:center}
${S0} .u3-row p span:first-child{flex:1;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
${S0} .u3-n{min-width:20px;height:20px;border-radius:10px;background:#fff;color:#000;font-size:12px;font-weight:600;display:inline-flex;align-items:center;justify-content:center;padding:0 6px;flex:0 0 auto}
${S0} .u3-n.m{background:#3a3a3c;color:#c7c7cc}
${S0} .u3-sw{position:relative;overflow:hidden;max-height:200px;transition:max-height .3s ease,opacity .24s ease}
${S0} .u3-sw .acts{position:absolute;right:0;top:0;bottom:0;display:flex;visibility:hidden}
${S0} .u3-sw.open .acts{visibility:visible}
${S0} .u3-sw .acts button{width:66px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;font:11.5px var(--sys);background:#3a3a3c;color:#fff;border:0;padding:0;cursor:pointer;transition:width .25s ease}
${S0} .u3-sw .acts button:nth-child(2){background:#58585c}
${S0} .u3-sw .acts button.d{background:#ff6961}
${S0} .u3-sw.full .acts button:not(.d){width:0;overflow:hidden}
${S0} .u3-sw.full .acts button.d{width:100vw;max-width:402px;align-items:flex-end;padding-right:22px}
${S0} .u3-sw .u3-row{transition:transform .38s cubic-bezier(.2,.8,.2,1),background .15s}
${S0} .u3-sw .u3-row.drag{transition:background .15s}
${S0} .u3-out{max-height:0!important;opacity:0}
${S0} .u3-pin.u3-out{opacity:0;transform:scale(.6)}
${S0} .u3-dock{position:sticky;bottom:26px;margin:auto 16px 0;display:flex;gap:10px;z-index:9;padding-top:20px}
${S0} .u3-dock::before{content:"";position:absolute;left:-16px;right:-16px;bottom:-26px;height:120px;background:linear-gradient(180deg,rgba(0,0,0,0),#000 78%);z-index:-1;pointer-events:none}
${S0} .u3-sf{flex:1;height:46px;border-radius:23px;background:rgba(44,44,46,.78);-webkit-backdrop-filter:blur(20px);backdrop-filter:blur(20px);display:flex;align-items:center;gap:8px;padding:0 16px;color:#aeaeb2;font-size:16px;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14);cursor:text}
${S0} .u3-sf input{flex:1;min-width:0;background:none;border:0;outline:0;color:#fff;font:16px var(--sys);padding:0}
${S0} .u3-sf input::placeholder{color:#aeaeb2}
${S0} .u3-sf input::-webkit-search-cancel-button{filter:invert(1) brightness(.7)}
${S0} .u3-pen{cursor:pointer}
${S0} .u3-wrap.q .u3-pins,${S0} .u3-wrap.q .u3-req{display:none}
${S0} .u3-none{color:#8e8e93;text-align:center;font-size:15px;padding:40px 16px}
${S0} .u3-day{color:#8e8e93;font-size:13.5px;font-weight:600;padding:20px 18px 4px}
${S0} .u3-pane[data-u3-pane="1"]>:first-child.u3-day,${S0} [data-u3-notes]>.u3-day:first-child{padding-top:14px}
${S0} .u3-nt{display:flex;gap:12px;padding:11px 18px;align-items:center;font-size:14.5px;line-height:1.35;max-height:200px;transition:max-height .3s ease,opacity .24s ease}
${S0} .u3-ntb{flex:1;min-width:0;display:flex;gap:12px;align-items:center;background:none;border:0;padding:0;color:#fff;font:inherit;text-align:left;cursor:pointer;user-select:none;-webkit-user-select:none}
${S0} .u3-ntb .tx{flex:1;min-width:0}
${S0} .u3-nt small{color:#8e8e93;font-size:12.5px;display:block;margin-top:1px}
${S0} .u3-nt b{font-weight:600}
${S0} .u3-act{height:32px;border-radius:16px;padding:0 14px;font:600 13.5px var(--sys);background:#fff;color:#000;display:flex;align-items:center;flex:0 0 auto;border:0;cursor:pointer;position:relative;transition:transform .2s var(--spring),background .2s,color .2s}
${S0} .u3-act::after{content:"";position:absolute;inset:-6px -2px}
${S0} .u3-act:active{transform:scale(.96)}
${S0} .u3-act.g{background:#2c2c2e;color:#fff}
${S0} .u3-th{width:44px;height:44px;border-radius:10px;object-fit:cover;flex:0 0 auto}
${S0} .u3-med{border-radius:50%;position:relative;display:flex;align-items:center;justify-content:center;font-weight:800;color:#2f3236;flex:0 0 auto;background:radial-gradient(circle at 32% 26%,#fff 0,#e9ebee 18%,#b9bdc3 46%,#8e939a 62%,#d6d9dd 78%,#73787f 100%);box-shadow:inset 0 0 0 2px rgba(255,255,255,.55),inset 0 -6px 14px rgba(0,0,0,.35),0 8px 22px rgba(0,0,0,.55)}
${S0} .u3-med:before{content:"";position:absolute;inset:9%;border-radius:50%;border:1.5px solid rgba(60,64,70,.45);box-shadow:inset 0 1px 0 rgba(255,255,255,.7)}
${S0} .u3-med span{text-shadow:0 1px 0 rgba(255,255,255,.75),0 -1px 0 rgba(0,0,0,.25);font-family:"Songti SC","STSong",serif;position:relative}
${S0} .u3-cell{display:flex;align-items:center;gap:12px;margin:12px 16px 2px;padding:10px 16px;min-height:52px;border-radius:14px;background:#1c1c1e;font-size:16px}
${S0} .u3-cell .tx{flex:1}
${S0} .u3-cell small{display:block;color:#8e8e93;font-size:13px;margin-top:1px}
${S0} .u3-tg{width:51px;height:31px;border-radius:16px;background:#39393d;border:0;position:relative;cursor:pointer;flex:0 0 auto;transition:background .25s}
${S0} .u3-tg::after{content:"";position:absolute;top:2px;left:2px;width:27px;height:27px;border-radius:50%;background:#fff;transition:transform .3s var(--spring)}
${S0} .u3-tg.on{background:#fff}
${S0} .u3-tg.on::after{transform:translateX(20px);background:#000}
${S0} .u3-ban{display:flex;align-items:center;gap:8px;margin:12px 16px 0;padding:10px 14px;border-radius:14px;background:#1c1c1e;color:#c7c7cc;font-size:14px}
${S0} .u3-ban span{flex:1}
${S0} .u3-ban button{background:none;border:0;color:#fff;font:600 14px var(--sys);cursor:pointer;padding:6px 2px;min-height:32px}
${S0} .u3-state{display:flex;flex-direction:column;align-items:center;gap:16px;padding:150px 32px 40px;text-align:center}
${S0} .u3-state b{font-size:17px;font-weight:600}
${S0} .u3-pill{height:44px;border-radius:22px;padding:0 22px;background:#fff;color:#000;border:0;font:600 16px var(--sys);cursor:pointer}
${S0} .u3-pill.busy{opacity:.6}
${S0} .u3-sk i,${S0} .u3-skc{display:block;background:#1c1c1e;border-radius:6px;}
${S0} .u3-skc{border-radius:50%}
${S0} .u3-sk .tx{border-bottom-color:#1c1c1e}
@keyframes u3sk{0%,100%{opacity:1}50%{opacity:.55}}
${S0} [hidden]{display:none!important}
.phone.reduce-motion ${S0} .u3-sk i,.phone.reduce-motion ${S0} .u3-skc{animation:none}
@media (prefers-reduced-motion:reduce){${S0} .u3-sk i,${S0} .u3-skc{animation:none}${S0} .u3-sw .u3-row{transition:background .15s}}
html[lang="en"] ${S0} .u3-ttl button{font-size:26px}
`;
  const st = document.createElement('style'); st.id = 'u3-im-list'; st.textContent = css; document.head.appendChild(st);
})(window.Proto);
