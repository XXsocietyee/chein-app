/* Lane proto-channel · im-list (/subpackageB/pages/im/list/index) — 消息: 收件箱 / 发件箱 tabs, conversation rows
   with swipe-left actions (标已读 / 免打扰 / 删除), player-view 合作邀请 rows, live unread badges. */
(function (P) {
  'use strict';
  const { ui, esc } = P;
  const I = P.icon;
  const CH = P.chan;

  CH.invites = {
    in: [{ id: 'iv1', from: '外滩夜行俱乐部', topic: '外滩夜行', status: '待确认', tone: 'wait', time: '今天', msg: '想邀请你作为第 3 站的 NPC，一起把这条线跑起来。', date: '12月20日' }],
    out: [{ id: 'iv2', from: '苏州河摄影社', topic: '苏州河胶片计划', status: '已接受', tone: 'ok', time: '12月6日', msg: '一起办一场胶片夜拍吧。', date: '12月27日' }, { id: 'iv3', from: '寻味城市小队', topic: '街头寻味猎人', status: '已拒绝', tone: 'no', time: '11月30日', msg: '', date: '12月2日' }],
  };

  const TONE = { wait: 'warn', ok: 'ok', no: 'off' };
  const convRow = (c, i) => {
    const p = c.peer ? CH.person(c.peer) : null;
    const av = c.sys ? `<span class="avw">${I('bell', 26)}</span>` : p && p.avatar ? `<span class="avw"><img src="${p.avatar}" alt=""></span>` : `<span class="avw" style="background:${p ? p.color : '#555'}">${esc(p ? p.letter : c.name[0])}</span>`;
    return `<div class="channel-conv" data-conv="${c.id}" style="animation-delay:${Math.min(i, 5) * 40}ms">
      <div class="acts" aria-hidden="true"><button class="r" ${CH.act('rowRead', c.id)} aria-label="标记会话为已读">${I('check', 20)}标已读</button><button class="m" ${CH.act('rowMute', c.id)} aria-label="${c.muted ? '恢复会话提醒' : '开启会话免打扰'}">${I('bell', 20)}${c.muted ? '恢复提醒' : '免打扰'}</button><button class="d" ${CH.act('rowDel', c.id)} aria-label="删除会话">${I('trash', 20)}删除</button></div>
      <div class="row" ${CH.act('openConv', c.id)} role="button" tabindex="0" aria-label="打开${esc(c.name)}的会话">${av}<div class="tx"><div class="tp"><b>${esc(c.name)}</b>${c.official ? '<span class="channel-tag">官方</span>' : ''}${c.muted ? `<span class="faint" aria-label="已开启免打扰">${I('bell-slash', 14)}</span>` : ''}<span class="t">${esc(c.time)}</span></div><div class="bt"><span class="pv" data-chan-preview="${c.id}">${esc(CH.preview(c))}</span><span class="badge${c.muted ? ' muted' : ''}" data-chan-badge="${c.id}"${c.unread ? '' : ' hidden'}>${c.unread}</span></div></div></div></div>`;
  };
  const inviteRow = (v, box) => `<div class="channel-conv"><div class="row" ${CH.act('openInvite', { id: v.id, box })} role="button" aria-label="合作邀请：${esc(v.from)}，${esc(v.status)}"><span class="avw">${I('people', 26)}</span><div class="tx"><div class="tp"><b>${esc(v.from)}</b>${P.r3.dot(TONE[v.tone] || 'off', v.status)}<span class="t">${esc(v.time)}</span></div><div class="bt"><span class="pv">${box === 'in' ? '邀请你合作' : '你发出的邀请'} · ${esc(v.topic)}</span></div></div></div></div>`;

  // swipe-left reveals the row actions
  function bindSwipe(root, row) {
    const W = 216;
    {
        let x0 = null; let y0 = 0; let base = 0; let dx = 0; let moved = false;
        row.addEventListener('pointerdown', (e) => { x0 = e.clientX; y0 = e.clientY; base = row._off || 0; moved = false; dx = 0; });
        row.addEventListener('pointermove', (e) => {
          if (x0 == null) return;
          dx = e.clientX - x0;
          if (!moved && Math.abs(dx) > 8 && Math.abs(dx) > Math.abs(e.clientY - y0)) { moved = true; row.classList.add('drag'); root.querySelectorAll('.channel-conv .row').forEach((r) => { if (r !== row && r._off) { r._off = 0; r.style.transform = ''; } }); }
          if (moved) row.style.transform = `translateX(${Math.max(-W - 30, Math.min(0, base + dx))}px)`;
        });
        const end = () => {
          if (x0 == null) return;
          x0 = null;
          if (moved) { row.classList.remove('drag'); row._off = base + dx < -60 ? -W : 0; row.style.transform = row._off ? `translateX(${row._off}px)` : ''; CH.suppress = true; setTimeout(() => { CH.suppress = false; }, 50); }
          else if (base) { row._off = 0; row.style.transform = ''; CH.suppress = true; setTimeout(() => { CH.suppress = false; }, 50); }
        };
        row.addEventListener('pointerup', end); row.addEventListener('pointerleave', end); row.addEventListener('pointercancel', end);
        row.addEventListener('keydown', (e) => { if (e.key === 'Enter') row.click(); });
      }
  }

  P.page({
    id: 'im-list', title: '消息', area: '频道与消息', route: '/subpackageB/pages/im/list/index',
    states: ['normal', 'loading', 'empty', 'error', 'signed-out', 'refresh-error', 'offline', 'outbox', 'merchant', 'invite-error', 'alert-on', 'alert-off', 'alert-unsupported'],
    refs: {},
    nav: { title: '消息', right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '全部标为已读', chanact: 'readAll' }, { t: '刷新', chanact: 'refreshList' }, { t: '消息通知设置', push: 'settings' }, { t: '我的举报', push: 'report-list' }] } } }] },
    sheets: {
      invite: () => {
        const a = CH.curInvite || { id: 'iv1', box: 'in' };
        const v = CH.invites[a.box].find((x) => x.id === a.id) || CH.invites.in[0];
        const pend = a.box === 'in' && v.status === '待确认';
        return `<h4>合作邀请</h4><div class="pad gap12"><div class="row"><span class="channel-tag ${v.tone}">${esc(v.status)}</span><span class="small muted">${a.box === 'in' ? '来自' : '发给'} ${esc(v.from)}</span></div><div class="pcard" style="height:150px;background-image:url(${(P.data.topics.find((t) => v.topic.includes(t.title.slice(0, 2))) || P.data.activities[0]).img || 'assets/fe-night.jpg'})" data-push="topic-detail" data-params='{"id":"${(P.data.topics.find((t) => v.topic.includes(t.title.slice(0, 2))) || P.data.topics[0]).id}"}' aria-label="查看主题 ${esc(v.topic)}"><div class="cap"><span class="small">${esc(v.date)} 起</span><b>${esc(v.topic)}</b></div></div>${v.msg ? `<div class="card small">${esc(v.msg)}</div>` : '<div class="small faint">分成 7:3 · 承接第 3 站 · 有效期 48 小时</div>'}${pend ? `<div class="row"><button class="btn secondary" ${CH.act('inviteAnswer', { id: v.id, ok: false })}>拒绝</button><button class="btn primary" ${CH.act('inviteAnswer', { id: v.id, ok: true })}>接受合作</button></div>` : ``}</div>`;
      },
    },
    render: ({ state }) => {
      if (state === 'signed-out') return ui.empty({ icon: 'lock', title: '登录后查看消息', action: { label: '登录', on: { push: 'login' } } });
      const sel = state === 'outbox' ? 1 : 0;
      const tabs = `<div class="seg cyt cyt-segmented" data-seg data-pane="imtab" style="margin-bottom:12px"><span class="thumb"></span><button class="${sel === 0 ? 'sel' : ''}" data-p="0">收件箱<span data-chan-total="im">${CH.totalUnread('im') ? ' ' + CH.totalUnread('im') : ''}</span></button><button class="${sel === 1 ? 'sel' : ''}" data-p="1">发件箱</button></div>`;
      if (state === 'loading') return tabs + ui.skeleton('list').replace(/width:112px;height:70px/g, 'width:60px;height:60px;border-radius:50%');
      if (state === 'error') return tabs + ui.error({ title: '加载失败', detail: '消息加载失败，请重试' });
      const merchant = ['merchant', 'alert-on', 'alert-off', 'alert-unsupported'].includes(state);
      const alertOn = state === 'alert-on';
      const alertNote = { 'alert-on': '已开启邀约提醒', 'alert-off': '未开启邀约提醒', 'alert-unsupported': '当前微信版本不支持邀约提醒' }[state] || '';
      const strip = merchant ? `<div class="group-title" style="margin-top:8px">协作邀请</div><div class="group"><div class="cell"><div class="tx"><b>邀约提醒</b>${alertNote ? `<span>${alertNote}</span>` : ''}</div><button class="toggle${alertOn ? ' on' : ''}" ${CH.act('inviteAlert', { on: alertOn ? 0 : 1 })} aria-label="邀约提醒" aria-pressed="${alertOn}"></button></div><div class="cell" ${CH.act('openInvite', { id: 'iv1', box: 'in' })} role="button"><div class="tx"><b>外滩夜行</b><span>外滩夜行俱乐部</span></div>${P.r3.dot('warn', '待确认')}${I('chev', 14).replace('<svg', '<svg class="chev"')}</div></div><div style="height:12px"></div>` : '';
      const predict = merchant ? `<div class="group" style="margin-bottom:8px"><div class="cell" data-toast="预测待答在主办工具里" role="button"><div class="tx"><b>预测待答</b><span>待公布答案</span></div>${I('chev', 14)}</div></div>` : '';
      const inviteErr = state === 'invite-error' ? `<div class="banner err">${I('warn', 16)}邀请暂时没读到 <button class="link" style="margin-left:auto" ${CH.act('retryInvites')}>重试</button></div>` : '';
      const convs = Object.values(CH.convs).filter((c) => c.kind === 'im' && !c.hidden);
      const inbox = state === 'empty'
        ? ui.empty({ icon: 'bubble', title: '还没有消息', action: { label: '去发现找人', on: { tab: 'clubs' } } })
        : `${state === 'refresh-error' ? `<div class="banner err">${I('wifioff', 16)}没刷新成功，显示的是之前的消息 <button class="link" style="margin-left:auto" ${CH.act('refreshList')}>重试</button></div>` : ''}${inviteErr}${state === 'offline' ? ui.offline() : ''}<div data-chan-refresh></div>${strip}${predict}${merchant ? '' : CH.invites.in.map((v) => inviteRow(v, 'in')).join('')}${convs.map(convRow).join('')}<div style="height:40px"></div>`;
      const outbox = state === 'empty' ? ui.empty({ icon: 'tray', title: '还没有发出的邀请' }) : CH.invites.out.map((v) => inviteRow(v, 'out')).join('');
      return tabs + ui.pane('imtab', 0, inbox, sel) + ui.pane('imtab', 1, outbox, sel);
    },
    bind: (root) => {
      root.querySelectorAll('.channel-conv[data-conv] .row').forEach((row) => bindSwipe(root, row));
      CH.syncBadges(root);
    },
  });

  const closeRow = (id) => { const r = document.querySelector(`[data-conv="${id}"] .row`); if (r) { r._off = 0; r.style.transform = ''; } };
  CH.acts.openConv = (id) => P.nav.push('im-chat', { id });
  CH.acts.rowRead = (id) => { closeRow(id); CH.markRead(CH.convs[id]); P.toast('已标为已读'); };
  CH.acts.rowMute = (id, el) => {
    const c = CH.convs[id]; c.muted = !c.muted; closeRow(id);
    const wrap = document.querySelector(`[data-conv="${id}"]`);
    if (wrap) { const tmp = document.createElement('div'); tmp.innerHTML = convRow(c, 0); const nr = tmp.firstElementChild; wrap.replaceWith(nr); bindSwipe(CH.top(), nr.querySelector('.row')); }
    P.toast(c.muted ? '已开启免打扰' : '已关闭免打扰');
  };
  CH.acts.rowDel = (id) => P.openDialog({ title: '删除这个会话？', msg: '删除后聊天记录将从你的设备上清除，无法恢复。', ok: '删除', danger: true, then: { chanact: 'rowDelGo', chanarg: id } });
  CH.acts.rowDelGo = (id) => {
    CH.convs[id].hidden = true;
    const r = document.querySelector(`[data-conv="${id}"]`);
    if (r) { r.style.maxHeight = r.offsetHeight + 'px'; requestAnimationFrame(() => r.classList.add('channel-out')); setTimeout(() => r.remove(), 450); }
    CH.syncBadges(); P.toast('已删除');
  };
  CH.acts.readAll = () => { Object.values(CH.convs).filter((c) => c.kind === 'im').forEach((c) => { c.unread = 0; }); CH.syncBadges(); P.toast('已全部标为已读'); };
  CH.acts.refreshList = () => {
    const top = CH.top();
    const slot = top && top.querySelector('[data-chan-refresh]');
    if (!slot) return P.nav.setState('normal');
    const ban = top.querySelector('.banner.err'); if (ban) ban.remove();
    slot.innerHTML = `<div class="channel-refresh">${I('clock', 16)}正在刷新消息</div>`;
    top.scrollTo({ top: 0, behavior: 'smooth' });
    setTimeout(() => { slot.innerHTML = ''; P.toast('已是最新'); }, 900);
  };
  CH.acts.openInvite = (a) => { CH.curInvite = a; P.openSheet('invite'); };
  CH.acts.inviteAlert = (a) => {
    const on = String(a.on) !== '0';
    P.toast(on ? '已开启邀约提醒' : '未开启邀约提醒');
    P.nav.setState(on ? 'alert-on' : 'alert-off');
  };
  CH.acts.retryInvites = () => { P.toast('邀请暂时没读到'); P.nav.setState('normal'); };
  CH.acts.inviteAnswer = (a) => {
    const v = CH.invites.in.find((x) => x.id === a.id); if (!v) return;
    v.status = a.ok ? '已接受' : '已拒绝'; v.tone = a.ok ? 'ok' : 'no';
    P.toast(a.ok ? '已接受合作，主办方会收到通知' : '已拒绝邀请');
    const top = CH.top();
    const row = top && top.querySelector(`[data-chanarg*='"${a.id}"']`);
    if (row) { const tag = row.querySelector('.r3-dot'); if (tag) { tag.outerHTML = P.r3.dot(TONE[v.tone] || 'off', v.status); } }
  };
  /* R3 owner-1219f: Telegram chat list — 54 pt avatars, separators inset to the text, press state on tokens */
  if (!document.getElementById('r3-imlist-1219f')) {
    const st = document.createElement('style'); st.id = 'r3-imlist-1219f';
    st.textContent = `
.screen[data-page="im-list"] .channel-conv .row{padding:10px 20px;min-height:76px;gap:14px}
.screen[data-page="im-list"] .channel-conv .row:active{background:var(--r3-press)}
.screen[data-page="im-list"] .channel-conv .avw{width:54px;height:54px;border:0}
.screen[data-page="im-list"] .channel-conv+.channel-conv .row::before{content:"";position:absolute;top:0;left:88px;right:0;border-top:.5px solid var(--line)}
.screen[data-page="im-list"] .channel-conv .tx .tp b{font-size:16px}
.screen[data-page="im-list"] .channel-conv .r3-dot{font-size:12px;margin-left:6px}
.screen[data-page="im-list"] .channel-tag{background:none!important;color:var(--r3-accent)!important;padding:0!important;font-weight:600}
`;
    document.head.appendChild(st);
  }
})(window.Proto);
