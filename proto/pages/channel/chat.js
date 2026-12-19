/* Lane proto-channel · im-chat (/subpackageB/pages/im/chat/index) and channel-chat (app-only club channel).
   Both run on the chat engine in _shared.js: send + send animation, scripted reply with typing dots after ~1 s,
   long-press bubble menu (copy / reply / forward / recall / delete / report + reactions), attachments via an
   action sheet (image / camera / location / route / voice), hold-to-talk voice, unread cleared on open. */
(function (P) {
  'use strict';
  const { ui, esc } = P;
  const I = P.icon;
  const CH = P.chan;

  const loading = () => `<div class="gap12" style="padding:8px 14px">${[70, 52, 80, 44].map((w, i) => `<div class="row" style="${i % 2 ? 'justify-content:flex-end' : ''}">${i % 2 ? '' : '<div class="sk" style="width:34px;height:34px;border-radius:50%"></div>'}<div class="sk" style="height:${i === 2 ? 120 : 40}px;width:${w}%;border-radius:16px"></div></div>`).join('')}</div>`;

  /* ---------------- im-chat ---------------- */
  P.page({
    id: 'im-chat', large: false, title: '聊天', area: '频道与消息', route: '/subpackageB/pages/im/chat/index',
    states: ['normal', 'loading', 'empty', 'error', 'missing', 'ended', 'no-permission', 'blocked', 'failed', 'offline', 'keyboard', 'voice', 'load-more', 'system', 'signed-out', 'review', 'review-loading', 'review-error', 'routes-loading', 'routes-error'],
    refs: {},
    nav: (ctx) => {
      const c = CH.conv(ctx.params);
      const sys = ctx.state === 'system' || c.sys;
      if (sys) return { title: '城瘾小助手', right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { title: '更多', items: [{ t: '隐藏会话', dialog: { title: '隐藏这个会话？', msg: '有新消息时会重新出现在消息列表。', ok: '隐藏', danger: true, then: { chanact: 'hideConv', chanarg: 'sys' } } }] } } }] };
      const blockT = ctx.state === 'blocked' ? { t: '解除拉黑', chanact: 'unblock' } : { t: '拉黑', destructive: true, dialog: { title: '拉黑' + c.name + '？', msg: '拉黑后，对方将无法给你发消息，也看不到你的动态。', ok: '拉黑', danger: true, then: { state: 'blocked' } } };
      return { title: '', right: [{ icon: 'person', label: '查看主页', on: { chanact: 'profile', chanarg: c.peer } }, { icon: 'ellipsis', label: '更多', on: { asheet: { title: '更多', items: [{ t: '查看对方主页', chanact: 'profile', chanarg: c.peer }, { t: '查找聊天记录', sheet: 'chanSearch' }, { t: c.muted ? '恢复提醒' : '消息免打扰', chanact: 'muteConv', chanarg: c.id }, { t: '举报这条消息', chanact: 'reportOpen' }, { t: '举报对方', push: 'report' }, blockT, { t: '隐藏会话', destructive: true, dialog: { title: '隐藏这个会话？', msg: '有新消息时会重新出现在消息列表。', ok: '隐藏', danger: true, then: { chanact: 'hideConv', chanarg: c.id } } }] } } }] };
    },
    sheets: Object.assign({}, CH.chatSheets, {
      chanSearch: () => `<h4>查找聊天记录</h4><div class="searchf" style="margin-bottom:10px">${I('search', 16)}<input placeholder="搜索" aria-label="搜索聊天记录" data-chan-filter=".channel-srow"></div><div class="channel-sheet-list">${(CH.session ? CH.session.c.msgs : []).filter((m) => m.type === 'text').map((m) => `<div class="channel-srow" ${CH.act('jumpTo', m.id)} role="button"><div class="tx"><b>${esc(m.from === 'me' ? '我' : CH.person(m.from).name)}</b><span>${esc(m.text)}</span></div></div>`).join('')}<div class="state-box" data-chan-none hidden style="margin:10px 16px;padding:20px"><b style="font-size:15px">没有找到相关记录</b></div></div>`,
    }),
    render: (ctx) => {
      const { state, params } = ctx;
      const c = CH.conv(params);
      const sys = state === 'system' || c.sys;
      const sc = sys ? CH.convs.sys : c;
      /* State gap (account area): a message push or shared link opened while signed out; no composer until login. */
      if (state === 'signed-out') return ui.signedOut();
      let body;
      if (state === 'loading') body = loading();
      else if (state === 'missing') body = ui.empty({ icon: 'warn', title: '找不到这个会话' });
      else if (state === 'ended') body = ui.empty({ icon: 'flag', title: '这个组局已结束' });
      else if (state === 'no-permission') body = ui.empty({ icon: 'lock', title: '这个会话无法打开', detail: '对方已注销或会话已失效' });
      else if (state === 'error') body = ui.error({ title: '消息加载失败', detail: '网络开小差了，请稍后重试' });
      else if (state === 'empty') body = ui.empty({ icon: 'bubble', title: '还没有消息', detail: '打个招呼吧' });
      else if (sys) body = `<div class="channel-entry" data-push="report-list" role="button" aria-label="我的举报，1 条新进度"><b>我的举报</b><span class="badge">1</span>${I('chev', 14)}</div>${sc.msgs.map((m) => CH.msgHtml(sc, m, {})).join('')}<div class="card" style="margin:12px"><b>审核未通过</b><p class="small muted">你提交的内容未通过审核</p><button class="btn secondary" ${CH.act('openReview')}>查看生成时记录</button></div>`;
      else body = `${c.noMore ? '' : `<button class="channel-loadmore" ${CH.act('loadMore')}>加载更早消息</button>`}${CH.msgsHtml(c)}`;
      if (['review', 'review-loading', 'review-error'].includes(state) && !sys) body += `<div class="card" style="margin:12px"><b>审核未通过</b><p class="small muted">你提交的内容未通过审核</p><button class="btn secondary" ${CH.act('openReview')}>查看生成时记录</button></div>`;
      const offline = state === 'offline' ? ui.offline() : '';
      const hero = sys ? '' : `<div class="channel-hero" data-chanact="profile" data-chanarg='"${esc(c.peer)}"' role="button">${esc(c.name)}${c.official ? ' <span class="channel-tag">官方</span>' : ''}<small>${state === 'blocked' ? '已拉黑' : state === 'offline' ? '未连接' : '在线'}</small></div>`;
      const comp = sys ? CH.composer(state, { readonly: '城瘾小助手不接收回复' }) : CH.composer(state === 'empty' ? 'normal' : state, {});
      return `${hero}<div class="channel-wrap">${offline}<div class="channel-msgs" aria-live="polite">${body}</div>${comp}</div>`;
    },
    bind: (root, ctx) => {
      const c = CH.conv(ctx.params);
      const sys = ctx.state === 'system' || c.sys;
      const review = { review: 'ready', 'review-loading': 'loading', 'review-error': 'error' }[ctx.state];
      if (review) { CH.reviewMode = review; setTimeout(() => { if (root.isConnected) P.openSheet('reviewLog'); }, 400); }
      else if (ctx.state === 'system') CH.reviewMode = 'ready';
      if (ctx.state === 'routes-loading' || ctx.state === 'routes-error') {
        CH.routeMode = ctx.state === 'routes-loading' ? 'loading' : 'error';
        setTimeout(() => { if (root.isConnected) P.openSheet('chanRoutes'); }, 400);
      } else CH.routeMode = '';
      if (ctx.state === 'empty') { CH.bindChat(root, ctx, { id: 'tmp', kind: 'im', peer: c.peer, name: c.name, msgs: [], replies: c.replies, unread: 0 }); return; }
      CH.bindChat(root, ctx, sys ? CH.convs.sys : c);
    },
  });

  CH.acts.hideConv = (id) => { const c = CH.convs[id]; if (c) c.hidden = true; P.nav.pop(); P.toast('已隐藏会话'); setTimeout(() => { const r = document.querySelector(`[data-conv="${id}"]`); if (r) { r.style.maxHeight = r.offsetHeight + 'px'; r.classList.add('channel-out'); } }, 300); };
  CH.acts.muteConv = (id) => { const c = CH.convs[id]; if (!c) return; c.muted = !c.muted; CH.syncBadges(); P.toast(c.muted ? '已开启免打扰' : '已关闭免打扰'); };

  /* ---------------- channel-chat ---------------- */
  P.page({
    id: 'channel-chat', title: '频道', area: '频道与消息', route: null,
    states: ['normal', 'loading', 'empty', 'error', 'muted', 'readonly', 'banned', 'not-member', 'ended', 'failed', 'offline', 'keyboard', 'voice', 'signed-out'],
    nav: (ctx) => {
      const c = CH.conv(ctx.params, 'channel');
      return { title: c.name, right: [{ icon: 'info', label: '频道信息', on: { push: 'channel-info', params: JSON.stringify({ id: c.id }) } }] };
    },
    sheets: Object.assign({}, CH.chatSheets, {
      chanNotice: (ctx) => { const c = CH.conv(ctx.params, 'channel'); return `<h4>频道公告</h4><div class="pad gap12"><div class="small faint">群主·老陈 · 今天 17:40 发布</div><div style="font-size:15px;line-height:1.6">${esc(c.notice)}</div><div class="row"><button class="btn secondary" data-close>知道了</button>${c.role === 'owner' ? `<button class="btn primary" data-push="channel-info" data-params='${esc(JSON.stringify({ id: c.id }))}'>编辑</button>` : ''}</div></div>`; },
      chanMention: (ctx) => { const c = CH.conv(ctx.params, 'channel'); return `<h4>选择提醒的人</h4><div class="channel-sheet-list">${['all'].concat((c.members || []).filter((k) => k !== 'me')).map((k) => `<div class="channel-pick" ${CH.act('mention', k === 'all' ? '所有人' : CH.person(k).name)} role="button"><span class="mav" style="background:${k === 'all' ? '#0A84FF' : CH.person(k).color || '#555'}">${k === 'all' ? '@' : CH.person(k).avatar ? `<img src="${CH.person(k).avatar}" alt="">` : esc(CH.person(k).letter)}</span><div class="tx"><b>${k === 'all' ? '所有人' : esc(CH.person(k).name)}</b>${k === 'all' ? '<span>仅群主和管理员可用</span>' : ''}</div></div>`).join('')}</div>`; },
    }),
    render: (ctx) => {
      const { state, params } = ctx;
      if (state === 'signed-out') return ui.signedOut({ detail: '登录后查看俱乐部频道和消息' });
      const c = CH.conv(params, 'channel');
      let body;
      if (state === 'loading') body = loading();
      else if (state === 'error') body = ui.error({ title: '频道消息加载失败' });
      else if (state === 'not-member') body = ui.noPermission({ title: '加入俱乐部后可查看频道', detail: '这个频道只对俱乐部成员开放', action: { label: '去加入俱乐部', on: { push: 'club-detail', params: JSON.stringify({ id: c.club || 'c1' }) } } });
      else if (state === 'empty') body = `<div class="channel-sysline">你创建了频道「${esc(c.name)}」</div>${ui.empty({ icon: 'bubble', title: '频道刚刚建好', detail: '发第一条消息，和大家打个招呼吧', action: { label: '👋 打个招呼', on: { chanact: 'hello' } } })}`;
      else body = `<div class="channel-sysline">${(c.members || []).length} 位成员 · 欢迎来到「${esc(c.name)}」</div>${CH.msgsHtml(c)}${state === 'ended' ? '<div class="channel-sysline">活动已结束，频道已归档</div>' : ''}`;
      const pinned = c.notice && !['loading', 'error', 'not-member', 'empty'].includes(state) ? `<div class="channel-pinned" data-sheet="chanNotice" role="button" aria-label="频道公告">${I('megaphone', 18)}<div class="tx"><b>置顶公告</b><span>${esc(c.notice)}</span></div>${I('chev', 14)}</div>` : '';
      const muted = (state === 'muted' || c.muted) ? `<div class="banner info" style="margin:0 12px 6px">${I('bell-slash', 16)}已开启消息免打扰 <button class="link" style="margin-left:auto" ${CH.act('muteConv', c.id)}>恢复提醒</button></div>` : '';
      const offline = state === 'offline' ? ui.offline() : '';
      const ro = state === 'readonly' || c.readonly ? '仅群主和管理员可以发言' : state === 'ended' ? '频道已归档，不能再发送消息' : '';
      const mentionBar = '';
      return `${pinned}${muted}<div class="channel-wrap">${offline}<div class="channel-msgs" aria-live="polite">${body}</div>${CH.composer(state === 'empty' || state === 'muted' ? 'normal' : state, { readonly: ro, placeholder: '发消息，@ 提醒成员', mentionBar })}</div>`;
    },
    bind: (root, ctx) => {
      if (ctx.state === 'signed-out') return;
      const c = CH.conv(ctx.params, 'channel');
      if (ctx.state === 'muted') c.muted = true;
      const S = CH.bindChat(root, ctx, ctx.state === 'empty' ? Object.assign({}, c, { msgs: [] }) : c);
      // typing "@" opens the member picker
      if (S.ta) S.ta.addEventListener('input', (e) => { if (e.data === '@') P.openSheet('chanMention'); });
    },
  });
  CH.acts.mention = (name) => { const S = CH.session; if (!S || !S.ta) return; S.ta.value = S.ta.value.replace(/@?$/, '@' + name + ' '); S.sync(); S.ta.focus(); };
  CH.acts.hello = () => { const S = CH.session; if (S) CH.send(S, { type: 'text', text: '大家好 👋' }); };
  /* R3 owner-1219f: Telegram chat frame — neutral 'load earlier' link, bubbles on direction A tokens */
  if (!document.getElementById('r3-chat-1219f')) {
    const st = document.createElement('style'); st.id = 'r3-chat-1219f';
    st.textContent = `
.screen:is([data-page="im-chat"],[data-page="channel-chat"]) .channel-loadmore{color:var(--ink3);font-weight:500}
`;
    document.head.appendChild(st);
  }
  Object.assign(window.__EN || {}, { '找不到这个会话': "Can't find this chat" });
})(window.Proto);
