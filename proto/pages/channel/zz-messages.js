/* Lane M · 消息 (owner 12-12): "Private Messages should be consolidated into a single Messages section — no separate tabs
   (unlike the mini-program). All inboxes and outboxes are contained within this Messages section."
   The chat-bubble at the top of the 频道 server rail opens ONE continuous list, newest first: DMs (incl. 城瘾小助手 /
   城瘾官方), system notices (tickets, refunds, club approvals, activity reminders, merchant review), interactions (likes,
   comments, @mentions, follows), invitations received, and everything you sent (invites + messages, with delivery state).
   No tabs, no segmented control, no filter chips. Swipe a row left for actions; long-press for the full action list.
   The old tabbed inbox (im-list) and the 通知 page stay registered but are no longer reachable from the app: every push /
   data-push to them lands on 频道 with this panel selected (DC.openMessages). */
(function (P) {
  'use strict';
  const { ui, esc } = P;
  const I = P.icon;
  const CH = P.chan;
  const DC = CH.dc;
  const ME = 'me';
  const phone = document.getElementById('phone');
  const en = () => P.lang && P.lang() === 'en';

  /* ---------------- clock (fixtures are pinned to Fri 2026-12-11 21:30, Shanghai) ---------------- */
  const D = (mo, d, h, mi) => new Date(2026, mo - 1, d, h, mi).getTime();
  const MIN = 60000;
  const NOW = D(12, 11, 21, 30);
  const T0 = Date.now();
  const now = () => NOW + (Date.now() - T0);
  const pad = (n) => (n < 10 ? '0' : '') + n;
  const day0 = (t) => { const x = new Date(t); return new Date(x.getFullYear(), x.getMonth(), x.getDate()).getTime(); };
  function tl(ts) {
    const n = now(); const diff = n - ts;
    if (diff < MIN) return en() ? 'Just now' : '刚刚';
    if (diff < 60 * MIN) { const m = Math.round(diff / MIN); return en() ? `${m} min ago` : `${m} 分钟前`; }
    const d = new Date(ts); const dd = Math.round((day0(n) - day0(ts)) / 86400000);
    if (dd === 0) return `${pad(d.getHours())}:${pad(d.getMinutes())}`;
    if (dd === 1) return en() ? 'Yesterday' : '昨天';
    if (dd < 7) return en() ? ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][d.getDay()] : '周' + '日一二三四五六'[d.getDay()];
    return en() ? `${['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.getMonth()]} ${d.getDate()}` : `${d.getMonth() + 1}月${d.getDate()}日`;
  }

  /* ---------------- data ---------------- */
  // last-activity time of each DM; a conversation you just wrote in jumps to the top
  const CONV_AT = { sys: D(12, 11, 10, 2), you: D(12, 11, 21, 4), lin: D(12, 10, 18, 31), hubdm: D(12, 7, 12, 0), bei: D(12, 8, 9, 0) };
  const baseLen = {}; const bumped = {};
  function convAt(c) {
    if (!(c.id in baseLen)) baseLen[c.id] = c.msgs.length;
    if (c.msgs.length > baseLen[c.id] && !bumped[c.id]) bumped[c.id] = now();
    return bumped[c.id] || CONV_AT[c.id] || (c.time === '刚刚' ? now() : D(12, 1, 9, 0));
  }
  // kind 'act' = interaction (someone did something to you), 'sys' = notice
  const NOTES = [
    { id: 'n1', kind: 'act', who: 'you', ic: 'heart', tint: '#FF375F', unread: true, at: NOW - 2 * MIN, title: '阿柚 赞了你的帖文', body: '外滩夜行：第三个线索在老码头', go: { push: 'square', params: { id: 'p1' } } },
    { id: 'n2', kind: 'act', who: 'lin', ic: 'bubble', tint: '#0A84FF', unread: true, at: NOW - 18 * MIN, title: '林野 评论了你的帖文', body: '「第三个线索我也找到了！老码头那家咖啡店门口。」', go: { push: 'square', params: { id: 'p1' } } },
    { id: 'n3', kind: 'sys', ic: 'ticket', tint: '#30D158', unread: true, at: NOW - 62 * MIN, title: '外滩夜行 明晚 19:30 开始', body: '请提前 15 分钟到老码头集合，电子票已在票夹里。', go: { push: 'ticket-detail', params: { id: 'k1' } } },
    { id: 'n9', kind: 'act', who: 'host', ic: 'at', tint: '#5E5CE6', unread: true, at: D(12, 11, 21, 3), title: '群主 在 #闲聊 提到了你', body: '今晚 19:30 老码头集合 @探索者 记得带上次的通关卡', go: { push: 'channel-chat', params: { id: 'c1' } } },
    { id: 'n10', kind: 'sys', ic: 'bag', tint: '#FF9F0A', unread: false, at: D(12, 10, 16, 20), title: '退款已到账 ¥68', body: '苏州河胶片计划 · 已原路退回微信支付', go: { push: 'order-list' } },
    { id: 'n4', kind: 'act', who: 'bei', ic: 'person-plus', tint: '#7B5BD6', unread: false, at: D(12, 10, 12, 40), title: '小北 关注了你', body: '来自 苏州河摄影社', go: { push: 'friend-profile', params: { id: 'bei' } } },
    { id: 'n5', kind: 'sys', ic: 'people', tint: '#2F5E3A', unread: false, at: D(12, 10, 9, 15), title: '外滩夜行俱乐部 通过了你的加入申请', body: '现在可以在频道里和成员聊天、报名近期团了。', go: { push: 'club-detail', params: { id: 'c1' } } },
    { id: 'n7', kind: 'sys', ic: 'store', tint: '#636366', unread: false, at: D(12, 8, 11, 0), title: '商家入驻申请 审核中', body: '河畔咖啡 · 资料初审预计 1–3 个工作日。', go: { push: 'merchant-intro', pstate: 'applied' } },
    { id: 'n6', kind: 'sys', ic: 'calendar', tint: '#B3141D', unread: false, at: D(12, 7, 20, 0), title: '圣诞颂歌 · 城市夜游 即将开放报名', body: '12月15日 10:00 开放报名，先收藏不错过。', go: { push: 'activity-list' } },
  ];
  // things you sent (besides collaboration invites, which live in CH.invites.out)
  const ST = {
    sending: ['发送中', 'msgx-st'], delivered: ['已送达', 'msgx-st'], read: ['已读', 'msgx-st'], pending: ['待接受', 'channel-tag wait'],
    failed: ['发送失败', 'channel-tag no'], recalled: ['已撤回', 'msgx-st'],
  };
  const SENT = [
    { id: 's1', to: 'you', at: D(12, 11, 20, 48), st: 'read', pv: '组队邀请 · 苏州河胶片计划 · 周六 14:00', go: { push: 'im-chat', params: { id: 'you' } } },
    { id: 's2', to: 'lin', at: D(12, 11, 15, 10), st: 'pending', pv: '服务器邀请 · 外滩夜行俱乐部 · 48 小时内有效',
      sheet: { title: '服务器邀请 · 外滩夜行俱乐部', msg: '林野还没有接受，邀请 48 小时内有效。' } },
    { id: 's3', to: 'bei', at: D(12, 9, 22, 5), st: 'failed', pv: '杭州的路线我整理好了，发你看看', go: { push: 'im-chat', params: { id: 'bei' } } },
  ];
  const IV_AT = { iv1: D(12, 11, 14, 30), iv2: D(12, 6, 19, 20), iv3: D(11, 30, 11, 0) };
  const gone = {};
  const invites = () => CH.invites || { in: [], out: [] };
  const pendingIn = () => invites().in.filter((v) => v.status === '待确认' && !gone[v.id]);

  function items() {
    const out = [];
    Object.values(CH.convs).filter((c) => c.kind === 'im' && !c.hidden).forEach((c) => out.push({ key: 'c:' + c.id, type: 'conv', c, at: convAt(c) }));
    NOTES.filter((n) => !gone[n.id]).forEach((n) => out.push({ key: 'n:' + n.id, type: 'note', n, at: n.at }));
    invites().in.filter((v) => !gone[v.id]).forEach((v) => out.push({ key: 'i:' + v.id, type: 'invite', v, at: IV_AT[v.id] || now() }));
    invites().out.filter((v) => !gone[v.id]).forEach((v) => out.push({ key: 'o:' + v.id, type: 'outvite', v, at: IV_AT[v.id] || now() }));
    SENT.filter((s) => !gone[s.id]).forEach((s) => out.push({ key: 's:' + s.id, type: 'sent', s, at: s.at }));
    return out.sort((a, b) => b.at - a.at);
  }
  const find = (key) => items().find((x) => x.key === key);

  // the rail badge on the Messages icon counts everything unread in here, not just DMs
  const totalUnread = CH.totalUnread;
  CH.totalUnread = (kind) => totalUnread(kind) + (kind === 'im' ? NOTES.filter((n) => n.unread && !gone[n.id]).length + pendingIn().length : 0);

  /* ---------------- rows ---------------- */
  const cap = (n) => (n > 99 ? '99+' : String(n));
  const pav = (k) => (DC.dcav ? DC.dcav(k) : CH.avatarHtml(k, 'dcav')).replace(/ data-chanact="profile" data-chanarg='[^']*'/, '');
  const kb = (ic, tint) => `<i class="msgx-kb" style="background:${tint}">${I(ic, 11)}</i>`;
  const clubAv = (name) => `<span class="dcav" style="background:${(CH.channelByName && CH.channelByName(name) || {}).color || '#3A4C7A'}">${esc(name[0])}</span>`;
  const btn = (cls, ic, t, act, key) => `<button class="${cls}" ${CH.act(act, key)} tabindex="-1">${I(ic, 18)}<span>${t}</span></button>`;

  function rowParts(it) {
    const k = it.key;
    if (it.type === 'conv') {
      const c = it.c; const last = c.msgs[c.msgs.length - 1]; const mine = last && last.from === ME;
      return {
        av: c.sys ? `<span class="msgx-ic" style="background:var(--raised)">${I('bell', 20)}</span>` : pav(c.peer),
        title: esc(c.name), tag: (c.official ? '<span class="channel-tag">官方</span>' : '') + (c.muted ? `<span class="faint msgx-mute" aria-label="已开启免打扰">${I('bell-slash', 13)}</span>` : ''),
        pv: (mine ? '<span class="msgx-me">你：</span>' : '') + `<span>${esc(CH.preview(c))}</span>`,
        right: c.unread ? `<em class="mb${c.muted ? ' mute' : ''}">${cap(c.unread)}</em>` : mine && last.read ? '<span class="msgx-st">已读</span>' : '',
        unread: !!c.unread,
        acts: [btn('r', 'check', '标已读', 'msgxRead', k), btn('m', c.muted ? 'bell' : 'bell-slash', c.muted ? '恢复提醒' : '免打扰', 'msgxMute', k), btn('d', 'trash', '删除', 'msgxDel', k)],
      };
    }
    if (it.type === 'note') {
      const n = it.n;
      return {
        av: n.kind === 'act' ? pav(n.who) + kb(n.ic, n.tint) : `<span class="msgx-ic" style="background:${n.tint}">${I(n.ic, 20)}</span>`,
        title: esc(n.title), tag: n.kind === 'sys' ? '<span class="msgx-tag">系统</span>' : '',
        pv: `<span>${esc(n.body)}</span>`, right: n.unread ? '<i class="msgx-dot" aria-label="未读"></i>' : '', unread: n.unread,
        acts: [btn('r', 'check', '标已读', 'msgxRead', k), btn('d', 'trash', '删除', 'msgxDel', k)],
      };
    }
    if (it.type === 'invite') {
      const v = it.v; const pend = v.status === '待确认';
      return {
        av: clubAv(v.from) + kb('people', '#FF9F0A'), title: esc(v.from), tag: '<span class="msgx-tag">邀请</span>',
        pv: `<span>邀请你合作</span> · <span>${esc(v.topic)}</span>`, right: `<span class="channel-tag ${v.tone}">${esc(v.status)}</span>`, unread: pend,
        acts: pend ? [btn('n', 'xmark', '拒绝', 'msgxDecline', k), btn('r', 'check', '接受', 'msgxAccept', k)] : [btn('d', 'trash', '删除', 'msgxDel', k)],
      };
    }
    const out = `<span class="msgx-tag out">${I('send', 11)}已发送</span>`;
    if (it.type === 'outvite') {
      const v = it.v;
      return {
        av: clubAv(v.from) + kb('send', '#48484A'), title: esc(v.from), tag: out,
        pv: `<span>合作邀请</span> · <span>${esc(v.topic)}</span>`, right: `<span class="channel-tag ${v.tone}">${esc(v.status)}</span>`, unread: false,
        acts: [btn('d', 'trash', '删除', 'msgxDel', k)],
      };
    }
    const s = it.s; const [st, cls] = ST[s.st];
    const acts = [];
    if (s.st === 'pending') acts.push(btn('m', 'undo', '撤回', 'msgxRecall', k));
    if (s.st === 'failed') acts.push(btn('r', 'refresh', '重发', 'msgxResend', k));
    acts.push(btn('d', 'trash', '删除', 'msgxDel', k));
    return {
      av: pav(s.to) + kb('send', '#48484A'), title: esc(CH.person(s.to).name), tag: out,
      pv: `<span>${esc(s.pv)}</span>`, right: `<span class="${cls}">${s.st === 'failed' ? I('warn', 12) : ''}${st}</span>`, unread: false, acts,
    };
  }
  function row(it, i) {
    const r = rowParts(it);
    return `<div class="msgx-item" data-sw="1" data-msgx="${esc(it.key)}" data-w="${r.acts.length * 72}" style="--d:${Math.min(i, 8) * 28}ms"><div class="msgx-acts" aria-hidden="true">${r.acts.join('')}</div><div class="msgx-row${r.unread ? ' unread' : ''}" ${CH.act('msgxOpen', it.key)} role="button" tabindex="0" aria-label="${r.title}"><span class="msgx-av">${r.av}</span><div class="tx"><div class="tp"><b>${r.title}</b>${r.tag}<time>${tl(it.at)}</time></div><div class="bt"><span class="pv">${r.pv}</span>${r.right}</div></div></div></div>`;
  }

  /* ---------------- the panel (called from discord.js inner()) ---------------- */
  const MORE = { items: [
    { t: '全部标为已读', chanact: 'msgxReadAll' },
    { t: '消息通知设置', push: 'notify-settings' },
    { t: '私信与帖文隐私', push: 'social-privacy' },
    { t: '黑名单', push: 'blocked-users' },
    { t: '我的举报', push: 'report-list' },
  ] };
  DC.msgPanel = (state) => {
    if (!P.pages['blocked-users']) MORE.items = MORE.items.filter((x) => x.push !== 'blocked-users');
    const list = items();
    return `<div class="dc-ph"><b>消息</b><div class="msgx-hb"><button class="glass-btn" data-push="im-new" aria-label="新消息">${I('pencil', 18)}</button><button class="glass-btn"${ui.attrs({ asheet: MORE })} aria-label="更多">${I('ellipsis', 18)}</button></div></div>
      ${state === 'offline' ? `<div class="banner err" style="margin:8px 12px 0">${I('wifioff', 16)}网络未连接，显示的是缓存内容</div>` : ''}
      <div class="dc-acts" style="padding-top:2px"><div class="searchf">${I('search', 15)}<input placeholder="搜索消息、通知和联系人" aria-label="搜索消息" data-dc-search=".msgx-item"></div></div>
      <div class="msgx-list" role="list" aria-label="消息">${list.length ? list.map(row).join('') : ui.empty({ icon: 'bubble', title: '还没有消息', detail: '私信、通知、互动和你发出的邀请都会出现在这里' })}</div>
      <div class="state-box" data-dc-none hidden style="margin:20px 12px;padding:20px"><b style="font-size:15px">没有找到相关消息</b><p>换个关键词试试</p></div>
      ${list.length ? '<div style="height:32px"></div>' : ''}`;
  };
  const refresh = () => { if (DC.refreshRoot) DC.refreshRoot(); };

  /* ---------------- actions ---------------- */
  const idOf = (key) => String(key).slice(2);
  const go = (o) => P.nav.push(o.push, o.params || {}, o.pstate || 'normal');
  CH.acts.msgxOpen = (key, el, top, inOv) => (inOv ? CH.later(true, () => openItem(key)) : openItem(key));
  function openItem(key) {
    const it = find(key); if (!it) return;
    if (it.type === 'conv') return P.nav.push('im-chat', { id: it.c.id });
    if (it.type === 'note') { it.n.unread = false; refresh(); return setTimeout(() => go(it.n.go), 80); }
    if (it.type === 'invite' || it.type === 'outvite') { CH.curInvite = { id: it.v.id, box: it.type === 'invite' ? 'in' : 'out' }; return P.openSheet('invite'); }
    const s = it.s;
    if (s.st === 'failed') return P.openActionSheet({ title: '这条消息没有发送成功', items: [{ t: '重新发送', chanact: 'msgxResend', chanarg: key }, { t: '打开会话', push: 'im-chat', params: JSON.stringify(s.go.params) }, { t: '删除', destructive: true, chanact: 'msgxDelGo', chanarg: key }] });
    if (s.sheet) return P.openActionSheet({ title: s.sheet.title, msg: s.st === 'pending' ? s.sheet.msg : '', items: s.st === 'pending' ? [{ t: '再提醒一次', toast: '已再次提醒' }, { t: '撤回邀请', destructive: true, chanact: 'msgxRecall', chanarg: key }] : [{ t: '删除记录', destructive: true, chanact: 'msgxDelGo', chanarg: key }] });
    if (s.go) go(s.go);
  }
  CH.acts.msgxRead = (key) => {
    const it = find(key); if (!it) return;
    if (it.type === 'conv') CH.markRead(it.c); else if (it.type === 'note') { it.n.unread = false; refresh(); }
    P.toast('已标为已读');
  };
  CH.acts.msgxMute = (key) => { const it = find(key); if (!it || it.type !== 'conv') return; it.c.muted = !it.c.muted; P.toast(it.c.muted ? '已开启免打扰' : '已关闭免打扰'); CH.syncBadges(); };
  CH.acts.msgxDel = (key, el, top, inOv) => {
    const it = find(key); if (!it) return;
    if (it.type === 'conv') return CH.later(inOv, () => P.openDialog({ title: '删除这个会话？', msg: '删除后聊天记录将从你的设备上清除，无法恢复。', ok: '删除', danger: true, then: { chanact: 'msgxDelGo', chanarg: key } }));
    CH.acts.msgxDelGo(key);
  };
  CH.acts.msgxDelGo = (key) => {
    const it = find(key); if (!it) return;
    const el = document.querySelector(`.msgx-item[data-msgx="${key}"]`);
    const done = () => { if (it.type === 'conv') { it.c.hidden = true; CH.syncBadges(); } else { gone[idOf(key)] = true; refresh(); } };
    if (el) { el.style.maxHeight = el.offsetHeight + 'px'; requestAnimationFrame(() => el.classList.add('out')); setTimeout(done, 340); } else done();
    P.toast('已删除');
  };
  CH.acts.msgxReadAll = () => {
    Object.values(CH.convs).filter((c) => c.kind === 'im').forEach((c) => { c.unread = 0; });
    NOTES.forEach((n) => { n.unread = false; });
    CH.syncBadges(); P.toast('已全部标为已读');
  };
  const answer = (key, ok) => { const it = find(key); if (it && it.type === 'invite' && CH.acts.inviteAnswer) CH.acts.inviteAnswer({ id: it.v.id, ok }); };
  CH.acts.msgxAccept = (key) => answer(key, true);
  CH.acts.msgxDecline = (key) => answer(key, false);
  // the invite sheet's own 接受 / 拒绝 buttons (im-list.js) also refresh this list
  const inviteAnswer = CH.acts.inviteAnswer;
  if (inviteAnswer) CH.acts.inviteAnswer = (a, el, top, inOv) => { inviteAnswer(a, el, top, inOv); refresh(); };
  CH.acts.msgxRecall = (key) => { const it = find(key); if (!it || !it.s) return; it.s.st = 'recalled'; refresh(); P.toast('已撤回邀请'); };
  CH.acts.msgxResend = (key) => {
    const it = find(key); if (!it || !it.s) return;
    it.s.st = 'sending'; it.s.at = now(); refresh();
    setTimeout(() => { it.s.st = 'delivered'; refresh(); P.toast('已发送'); }, 900);
  };
  CH.acts.msgxMore = (key) => {
    const it = find(key); if (!it) return;
    const r = rowParts(it); const a = (t, act, extra) => Object.assign({ t, chanact: act, chanarg: key }, extra || {});
    let list;
    if (it.type === 'conv') list = [a('打开会话', 'msgxOpen'), a('标为已读', 'msgxRead'), a(it.c.muted ? '恢复提醒' : '免打扰', 'msgxMute'), a('删除会话', 'msgxDel', { destructive: true })];
    else if (it.type === 'note') list = [a('查看', 'msgxOpen'), a('标为已读', 'msgxRead')].concat(it.n.kind === 'act' ? [{ t: '查看主页', push: 'friend-profile', params: JSON.stringify({ id: it.n.who }) }] : []).concat([a('删除', 'msgxDel', { destructive: true })]);
    else if (it.type === 'invite') list = it.v.status === '待确认' ? [a('查看邀请', 'msgxOpen'), a('接受合作', 'msgxAccept'), a('拒绝', 'msgxDecline', { destructive: true })] : [a('查看邀请', 'msgxOpen'), a('删除', 'msgxDel', { destructive: true })];
    else if (it.type === 'outvite') list = [a('查看邀请', 'msgxOpen'), a('删除记录', 'msgxDel', { destructive: true })];
    else list = [a('查看', 'msgxOpen')].concat(it.s.st === 'pending' ? [a('撤回邀请', 'msgxRecall')] : []).concat(it.s.st === 'failed' ? [a('重新发送', 'msgxResend')] : []).concat([a('删除记录', 'msgxDel', { destructive: true })]);
    P.openActionSheet({ title: r.title.replace(/&amp;/g, '&'), items: list });
  };

  /* ---------------- swipe (left reveals actions) + long-press (action sheet) — delegated, survives redraws ---------------- */
  const zoom = () => { const r = phone.getBoundingClientRect(); return (r.width / phone.offsetWidth) || 1; };
  const eat = (ms) => { CH.suppress = true; setTimeout(() => { CH.suppress = false; }, ms); };
  function settle(row, to) {
    const item = row.parentNode; row._off = to;
    row.style.transform = to ? `translateX(${to}px)` : '';
    item.classList.toggle('open', !!to);
    if (!to) setTimeout(() => { if (!row._off) item.classList.remove('sw'); }, 340);
  }
  let g = null;
  phone.addEventListener('pointerdown', (e) => {
    const row = e.target.closest('.msgx-row');
    document.querySelectorAll('.msgx-item.open > .msgx-row').forEach((r) => { if (r !== row && !e.target.closest('.msgx-acts')) settle(r, 0); });
    if (!row || e.target.closest('.msgx-acts')) return;
    g = { row, x: e.clientX, y: e.clientY, base: row._off || 0, dx: 0, moved: false, W: +row.parentNode.dataset.w || 144 };
    g.lp = setTimeout(() => { if (!g || g.moved) return; const key = g.row.parentNode.dataset.msgx; g.row.classList.remove('press'); g = null; eat(700); (window.Proto && window.Proto.haptic ? window.Proto.haptic('light') : 0); CH.acts.msgxMore(key); }, 480); // haptic: medium impact
    row.classList.add('press');
  });
  phone.addEventListener('pointermove', (e) => {
    if (!g) return; const z = zoom();
    const dx = (e.clientX - g.x) / z; const dy = (e.clientY - g.y) / z;
    if (!g.moved && (Math.abs(dx) > 8 || Math.abs(dy) > 8)) { clearTimeout(g.lp); g.row.classList.remove('press'); }
    if (!g.moved) { if (Math.abs(dx) > 10 && Math.abs(dx) > Math.abs(dy) * 1.3) { g.moved = true; g.row.classList.add('drag'); g.row.parentNode.classList.add('sw'); } else { if (Math.abs(dy) > 10) { clearTimeout(g.lp); g = null; } return; } }
    let x = g.base + dx; if (x > 0) x *= 0.25; if (x < -g.W) x = -g.W + (x + g.W) * 0.3;
    g.dx = x; g.row.style.transform = `translateX(${x}px)`;
  });
  const end = () => {
    if (!g) return; const s = g; g = null; clearTimeout(s.lp); s.row.classList.remove('press', 'drag');
    if (s.moved) { settle(s.row, s.dx < -s.W * 0.4 ? -s.W : 0); eat(60); } else if (s.base) { settle(s.row, 0); eat(60); }
  };
  phone.addEventListener('pointerup', end); phone.addEventListener('pointercancel', end);
  phone.addEventListener('keydown', (e) => { const r = e.target.closest && e.target.closest('.msgx-row'); if (r && e.key === 'Enter') r.click(); });

  /* ---------------- redirects: the old tabbed inbox + 通知 page now open Messages ---------------- */
  const REDIR = { 'im-list': 1, notifications: 1 };
  DC.openMessages = () => {
    DC.sel = 'dm';
    if (P.closeOverlays) P.closeOverlays();
    P.nav.switchTab('channel');
  };
  const push = P.nav.push;
  P.nav.push = function (id, params, state) { if (REDIR[id] && (state == null || state === 'normal')) return DC.openMessages(); return push.apply(this, arguments); };
  // declarative data-push="im-list|notifications" (bell buttons in roots.js / feed.js, 查看动态 in threads, asheet items…)
  document.addEventListener('click', (e) => {
    const b = e.target.closest && e.target.closest('[data-push]');
    if (!b || !REDIR[b.dataset.push] || !phone.contains(b)) return;
    e.stopPropagation(); e.preventDefault(); DC.openMessages();
  }, true);

  /* ---------------- channel root: the invite sheet lives here now ---------------- */
  const root = P.pages.channel;
  const imList = P.pages['im-list'];
  if (root && imList && imList.sheets && imList.sheets.invite) root.sheets = Object.assign({}, root.sheets, { invite: imList.sheets.invite });
  if (P.stateNames) P.stateNames.dm = '消息面板';

  /* ---------------- CSS ---------------- */
  const css = `
.msgx-hb{display:flex;gap:8px}
.msgx-hb .glass-btn{height:40px;min-width:40px;padding:0 10px}
.msgx-list{padding-top:6px}
.msgx-item{position:relative;margin:1px 8px;border-radius:12px;overflow:hidden;max-height:140px;animation:msgx-in .42s var(--spring) both;animation-delay:var(--d,0ms);transition:max-height .32s ease,opacity .24s ease,margin .32s ease}
.msgx-item.out{max-height:0!important;opacity:0;margin-top:0;margin-bottom:0}
.msgx-item[hidden]{display:none}
@keyframes msgx-in{from{opacity:0;transform:translateY(8px)}to{opacity:1;transform:none}}
.msgx-acts{position:absolute;top:0;right:0;bottom:0;display:flex;visibility:hidden}
.msgx-item.sw .msgx-acts{visibility:visible}
.msgx-acts button{width:72px;border:0;color:#fff;font:600 12px var(--sys);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;cursor:pointer;padding:0}
.msgx-acts .r{background:#0A84FF}.msgx-acts .m{background:#5E5CE6}.msgx-acts .d{background:#D70015}.msgx-acts .n{background:#48484A}
.msgx-row{position:relative;z-index:1;display:flex;align-items:center;gap:11px;padding:9px 8px;min-height:68px;background:var(--r3-card,#18181B);border-radius:12px;cursor:pointer;touch-action:pan-y;transition:transform .34s var(--spring),background .15s}
.msgx-item.sw .msgx-row{border-radius:14px 0 0 14px}
.msgx-row.drag{transition:none}
.msgx-row.press,.msgx-row:active{background:var(--r3-press,#232327)}
.msgx-row:focus-visible{outline:2px solid #64A8FF;outline-offset:-2px}
.msgx-av{position:relative;width:44px;height:44px;flex:0 0 auto}
.msgx-av .dcav,.msgx-av>.msgx-ic{width:44px;height:44px;border-radius:50%;object-fit:cover;display:grid;place-items:center;font:700 15px var(--sysd);color:#fff;overflow:hidden}
.msgx-av>.msgx-ic svg{width:21px;height:21px}
.msgx-kb{position:absolute;right:-3px;bottom:-3px;width:20px;height:20px;border-radius:50%;display:grid;place-items:center;color:#fff;box-shadow:0 0 0 2.5px var(--r3-card,#18181B)}
.msgx-kb svg{width:11px;height:11px}
.msgx-row .tx{flex:1;min-width:0}
.msgx-row .tp{display:flex;align-items:center;gap:6px;min-width:0}
.msgx-row .tp b{font:600 15px/1.3 var(--sys);color:var(--ink);white-space:nowrap;overflow:hidden;text-overflow:ellipsis;min-width:0}
.msgx-row .tp time{margin-left:auto;padding-left:4px;font-size:12px;color:var(--ink3);flex:0 0 auto;font-variant-numeric:tabular-nums}
.msgx-row .bt{display:flex;align-items:center;gap:8px;margin-top:2px}
.msgx-row .pv{flex:1;min-width:0;font-size:13px;line-height:1.35;color:var(--ink3);display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden}
.msgx-row.unread .pv{color:var(--ink2)}
.msgx-me{color:var(--ink2)}
.msgx-mute{display:inline-flex;flex:0 0 auto}
.msgx-dot{width:10px;height:10px;border-radius:50%;background:var(--r3-accent,#0A84FF);flex:0 0 auto}
.msgx-tag{font:600 12px var(--sys);padding:1px 6px;border-radius:5px;background:rgba(255,255,255,.1);color:var(--ink2);flex:0 0 auto;display:inline-flex;gap:3px;align-items:center;white-space:nowrap}
.msgx-tag svg{width:11px;height:11px}
.msgx-st{font:600 12px var(--sys);padding:1px 6px;border-radius:5px;background:rgba(255,255,255,.08);color:var(--ink3);flex:0 0 auto;white-space:nowrap;display:inline-flex;gap:3px;align-items:center}
.msgx-row .bt .channel-tag{display:inline-flex;gap:3px;align-items:center;white-space:nowrap}
.dc .mb.mute{background:var(--strong)}
.msgx-tip{text-align:center;font-size:12px;color:var(--ink3);padding:18px 16px}
.phone.reduce-motion .msgx-item{animation:none}.phone.reduce-motion .msgx-row{transition:background .15s}
@media (prefers-reduced-motion:reduce){.msgx-item{animation:none}.msgx-row{transition:background .15s}}
html[lang="en"] .msgx-row .tp time{font-size:12px}`;
  const st = document.createElement('style'); st.textContent = css; document.head.appendChild(st);
})(window.Proto);
