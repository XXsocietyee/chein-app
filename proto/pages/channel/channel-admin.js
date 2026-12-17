/* Lane proto-channel · channel-create (新建群聊) and channel-info (频道信息). App-only (no mini-program route). */
(function (P) {
  'use strict';
  const { ui, esc } = P;
  const I = P.icon;
  const CH = P.chan;
  const COLORS = ['#2F5E3A', '#3A4C7A', '#7A3A3A', '#8D5A2B', '#5E5CE6', '#C2185B', '#555'];
  const FRIENDS = ['you', 'lin', 'bei', 'host', 'mo'];
  const mav = (k) => { const p = CH.person(k); return p.avatar ? `<img src="${p.avatar}" alt="">` : esc(p.letter); };
  const mbg = (k) => (CH.person(k).avatar ? 'var(--raised)' : CH.person(k).color);

  /* ---------------- channel-create ---------------- */
  CH.draft = { name: '', color: COLORS[0], picks: [], club: '', review: false, pub: true };
  P.page({
    id: 'channel-create', title: '新建群聊', area: '频道与消息', route: null,
    states: ['normal', 'empty', 'submitting', 'success', 'failed', 'signed-out'],
    nav: { title: '新建群聊', right: [{ text: '创建', label: '创建', on: { chanact: 'createGo' } }] },
    sheets: {
      clubPick: () => `<h4>关联俱乐部</h4><div class="channel-sheet-list">${[{ id: '', name: '不关联', city: '只作为普通群聊' }].concat(P.data.clubs).map((c) => `<div class="channel-pick${CH.draft.club === c.id ? ' on' : ''}" ${CH.act('pickClub', c.id)} role="button"><span class="ck">${I('check', 14)}</span><div class="tx"><b>${esc(c.name)}</b><span>${esc(c.city)}${c.members ? ' · ' + c.members + ' 位成员' : ''}</span></div></div>`).join('')}</div>`,
    },
    render: ({ state }) => {
      if (state === 'signed-out') return ui.signedOut({ detail: '登录后创建群聊' });
      if (state === 'success') {
        const c = CH.convs[CH.lastCreated] || CH.convs.c2;
        return `<div class="channel-done"><span class="ok">${I('check', 40)}</span><b>群聊已创建</b><p>「${esc(c.name)}」· ${(c.members || []).length} 位成员</p><div class="gap8" style="width:100%;margin-top:16px"><button class="btn primary" ${CH.act('enterCreated', c.id)}>进入群聊</button><button class="btn secondary" data-sheet="share">邀请更多人</button><button class="btn secondary" data-tab="channel">回到频道</button></div></div>`;
      }
      const d = CH.draft;
      const busy = state === 'submitting';
      const friends = state === 'empty'
        ? ui.empty({ icon: 'person-plus', title: '还没有可以邀请的好友', detail: '先去关注一些玩家，或创建后分享邀请链接', action: { label: '去发现找人', on: { tab: 'clubs' } } })
        : `<div class="searchf" style="margin-bottom:6px">${I('search', 16)}<input placeholder="搜索好友" aria-label="搜索好友" data-chan-filter=".channel-pick[data-k]"></div><div class="channel-selrow" data-sel>${d.picks.map((k) => `<span class="mav" style="background:${mbg(k)}" ${CH.act('togglePick', k)} role="button" aria-label="移除${esc(CH.person(k).name)}">${mav(k)}</span>`).join('')}</div><div class="group">${FRIENDS.map((k) => `<div class="channel-pick${d.picks.includes(k) ? ' on' : ''}" data-k="${k}" ${CH.act('togglePick', k)} role="checkbox" aria-checked="${d.picks.includes(k)}"><span class="ck">${I('check', 14)}</span><span class="mav" style="background:${mbg(k)}">${mav(k)}</span><div class="tx"><b>${esc(CH.person(k).name)}</b><span>${esc(CH.person(k).level || '')}</span></div></div>`).join('')}<div class="state-box" data-chan-none hidden style="margin:10px 16px;padding:20px"><b style="font-size:15px">没有找到这位好友</b></div></div>`;
      return `${state === 'failed' ? `<div class="banner err">${I('warn', 16)}创建失败：群名称包含敏感词，请修改后重试</div>` : ''}
        <div class="channel-ihead"><span class="big" data-big style="background:${d.color}" ${CH.act('cycleColor')} role="button" aria-label="更换群头像颜色">${esc((d.name || '群').slice(0, 1))}</span></div>
        <div class="channel-colors" role="radiogroup" aria-label="群头像颜色">${COLORS.map((c) => `<button class="${c === d.color ? 'sel' : ''}" data-c="${c}" style="background:${c}" ${CH.act('pickColor', c)} aria-label="颜色 ${c}"></button>`).join('')}</div>
        <div class="field${state === 'failed' ? ' err' : ''}"><label>群名称</label><input data-cname maxlength="20" placeholder="例如：周末城市漫游小队" value="${esc(d.name || (state === 'failed' ? '免费送票群' : ''))}"><div class="hint"><span data-cerr>${state === 'failed' ? '请换一个群名称' : '2–20 个字'}</span><span data-ccount>${(d.name || '').length}/20</span></div></div>
        ${ui.group([{ icon: 'people', title: '关联俱乐部', value: (P.data.clubs.find((c) => c.id === d.club) || { name: '不关联' }).name, on: { sheet: 'clubPick' } }, { icon: 'lock', title: '入群需要审核', toggle: d.review }, { icon: 'globe', title: '允许通过链接加入', toggle: d.pub }], '', '关联俱乐部后，俱乐部成员可以在「频道」里直接找到这个群聊。')}
        <div class="group-title">邀请成员 · 已选 <span data-pcount>${d.picks.length}</span></div>
        ${friends}
        <div class="cta"><button class="btn primary${busy ? ' busy' : ''}" ${CH.act('createGo')}>${busy ? '' : '创建'}</button></div>`;
    },
    bind: (root, ctx) => {
      const inp = root.querySelector('[data-cname]');
      if (!inp) return;
      inp.addEventListener('input', () => {
        CH.draft.name = inp.value;
        root.querySelector('[data-ccount]').textContent = inp.value.length + '/20';
        root.querySelector('[data-big]').textContent = (inp.value || '群').slice(0, 1);
        inp.closest('.field').classList.remove('err');
        root.querySelector('[data-cerr]').textContent = '2–20 个字';
      });
      if (ctx.state === 'submitting') setTimeout(() => { if (root.isConnected) CH.acts.createFinish(); }, 1200);
    },
  });
  CH.acts.togglePick = (k) => {
    const d = CH.draft; const i = d.picks.indexOf(k);
    if (i >= 0) d.picks.splice(i, 1); else d.picks.push(k);
    const top = CH.top();
    top.querySelectorAll(`.channel-pick[data-k="${k}"]`).forEach((r) => { r.classList.toggle('on', i < 0); r.setAttribute('aria-checked', String(i < 0)); });
    const sel = top.querySelector('[data-sel]');
    if (sel) sel.innerHTML = d.picks.map((x) => `<span class="mav" style="background:${mbg(x)}" ${CH.act('togglePick', x)} role="button" aria-label="移除${esc(CH.person(x).name)}">${mav(x)}</span>`).join('');
    const pc = top.querySelector('[data-pcount]'); if (pc) pc.textContent = d.picks.length;
  };
  CH.acts.pickColor = (c) => { CH.draft.color = c; const top = CH.top(); top.querySelector('[data-big]').style.background = c; top.querySelectorAll('.channel-colors button').forEach((b) => b.classList.toggle('sel', b.dataset.c === c)); };
  CH.acts.cycleColor = () => { const i = (COLORS.indexOf(CH.draft.color) + 1) % COLORS.length; CH.acts.pickColor(COLORS[i]); };
  CH.acts.pickClub = (id) => { CH.draft.club = id; const top = CH.top(); const v = top.querySelector('.group .cell .val'); if (v) v.textContent = (P.data.clubs.find((c) => c.id === id) || { name: '不关联' }).name; };
  CH.acts.createGo = () => {
    const top = CH.top();
    const inp = top.querySelector('[data-cname]');
    if (!inp) return;
    const name = inp.value.trim();
    if (name.length < 2) { inp.closest('.field').classList.add('err'); top.querySelector('[data-cerr]').textContent = '请填写 2–20 个字的群名称'; inp.focus(); P.toast('请先填写群名称'); return; }
    if (/免费|送票|代购/.test(name)) { CH.draft.name = name; P.nav.setState('failed'); return; }
    CH.draft.name = name;
    const btn = top.querySelector('.cta .btn'); btn.classList.add('busy'); btn.textContent = '';
    setTimeout(() => CH.acts.createFinish(), 1100);
  };
  CH.acts.createFinish = () => {
    const d = CH.draft;
    const id = 'n' + Date.now().toString(36);
    const name = d.name || '周末城市漫游小队';
    CH.convs[id] = { id, kind: 'channel', created: true, name, letter: name.slice(0, 1), color: d.color, club: d.club, unread: 0, time: '刚刚', role: 'owner', members: ['me'].concat(d.picks.length ? d.picks : ['you']), notice: '', msgs: [{ id: id + '-s', type: 'sysline', from: 'sys', time: '刚刚', text: `你创建了群聊，并邀请了 ${(d.picks.length ? d.picks : ['you']).map((k) => CH.person(k).name).join('、')}` }], replies: [['you', '来了来了 🙌'], ['lin', '这个群名不错'], ['mo', '大家好！']] };
    CH.lastCreated = id;
    CH.draft = { name: '', color: COLORS[0], picks: [], club: '', review: false, pub: true };
    P.nav.setState('success');
  };
  CH.acts.enterCreated = (id) => { P.nav.pop(); setTimeout(() => P.nav.push('channel-chat', { id }), 120); };

  /* ---------------- channel-info ---------------- */
  P.page({
    id: 'channel-info', title: '频道信息', area: '频道与消息', route: null,
    states: ['normal', 'owner', 'loading', 'error', 'no-permission', 'signed-out'],
    nav: { title: '频道信息' },
    sheets: {
      notice: (ctx) => {
        const c = CH.conv(ctx.params, 'channel');
        const owner = ctx.state === 'owner' || c.role === 'owner';
        return owner
          ? `<h4>置顶公告</h4><div class="field"><textarea data-notice-in placeholder="写一条所有成员都会看到的公告" maxlength="200">${esc(c.notice || '')}</textarea><div class="hint"><span>发布后会在频道顶部置顶</span></div></div><div class="pad row"><button class="btn secondary" ${CH.act('noticeSave', { id: c.id, clear: true })}>撤下公告</button><button class="btn primary" ${CH.act('noticeSave', { id: c.id })}>发布</button></div>`
          : `<h4>置顶公告</h4><div class="pad gap12"><div class="small faint">群主·老陈 · 今天 17:40</div><div style="font-size:15px;line-height:1.6">${esc(c.notice || '暂无公告')}</div><button class="btn secondary" data-close>知道了</button></div>`;
      },
      rename: (ctx) => { const c = CH.conv(ctx.params, 'channel'); return `<h4>修改频道名称</h4><div class="field"><input data-rename maxlength="20" value="${esc(c.name)}"></div><div class="pad"><button class="btn primary" ${CH.act('renameSave', c.id)}>保存</button></div>`; },
      nick: () => `<h4>我在本频道的昵称</h4><div class="field"><input data-nick maxlength="16" value="${esc(P.data.me.name)}"><div class="hint"><span>只在这个频道里显示</span></div></div><div class="pad"><button class="btn primary" ${CH.act('nickSave')}>保存</button></div>`,
      history: () => `<h4>查找聊天记录</h4><div class="searchf" style="margin-bottom:10px">${I('search', 16)}<input placeholder="搜索" aria-label="搜索聊天记录" data-chan-filter=".channel-srow"></div><div class="chips" style="margin-bottom:8px">${['全部', '图片', '位置', '路线', '语音'].map((t, i) => `<button class="${i ? '' : 'sel'}" data-keep ${CH.act('historyFilter', t)}>${t}</button>`).join('')}</div><div class="channel-sheet-list" data-hist>${histRows('全部')}</div>`,
      members: (ctx) => { const c = CH.conv(ctx.params, 'channel'); const owner = ctx.state === 'owner' || c.role === 'owner'; return `<h4>全部成员 · ${c.members.length}</h4><div class="searchf" style="margin-bottom:8px">${I('search', 16)}<input placeholder="搜索成员" aria-label="搜索成员" data-chan-filter=".channel-pick"></div><div class="channel-sheet-list">${c.members.map((k) => `<div class="channel-pick" ${k === 'me' ? '' : CH.act('memberMenu', { k, id: c.id, owner })} role="button"><span class="mav" style="background:${k === 'me' ? 'var(--raised)' : mbg(k)}">${k === 'me' ? `<img src="${P.data.me.avatar}" alt="">` : mav(k)}</span><div class="tx"><b>${esc(CH.person(k).name)}${k === 'me' ? '（我）' : ''}</b><span>${(k === 'host' && !owner) || (k === 'me' && owner) ? '群主' : '成员'}</span></div></div>`).join('')}</div>`; },
      invite: (ctx) => { const c = CH.conv(ctx.params, 'channel'); return `<h4>邀请成员</h4><div class="channel-sheet-list">${FRIENDS.filter((k) => !c.members.includes(k)).map((k) => `<div class="channel-pick" ${CH.act('inviteMember', { k, id: c.id })} role="button"><span class="mav" style="background:${mbg(k)}">${mav(k)}</span><div class="tx"><b>${esc(CH.person(k).name)}</b><span>${esc(CH.person(k).level || '')}</span></div><span class="btn secondary small">邀请</span></div>`).join('') || '<div class="small faint" style="text-align:center;padding:16px">好友都已经在频道里了</div>'}</div><div class="pad" style="margin-top:10px"><button class="btn secondary" data-sheet="share">${I('share', 18)}分享邀请链接</button></div>`; },
    },
    render: (ctx) => {
      const { state, params } = ctx;
      if (state === 'loading') return ui.skeleton('profile');
      if (state === 'error') return ui.error({ title: '频道信息加载失败' });
      if (state === 'no-permission') return ui.noPermission({ title: '你已不在这个频道', detail: '被移出或频道已解散' });
      /* State gap (account area): the session expired while the channel stayed open; members and settings need sign-in. */
      if (state === 'signed-out') return ui.signedOut({ title: '登录后查看', detail: '登录后查看俱乐部频道和消息' });
      const c = CH.conv(params, 'channel');
      const owner = state === 'owner' || c.role === 'owner';
      const shown = c.members.slice(0, owner ? 8 : 9);
      const ps = JSON.stringify({ id: c.id });
      return `<div class="channel-ihead"><span class="big" style="background:${c.color}" ${owner ? 'data-sheet="rename"' : ''} role="img" aria-label="${esc(c.name)}">${esc(c.letter || c.name[0])}</span><b data-cn>${esc(c.name)}</b><span>${c.members.length} 位成员${c.club ? ' · 俱乐部频道' : ''}</span></div>
        <div class="channel-qacts"><button data-back>${I('bubble', 20)}发消息</button><button class="${c.muted ? 'on' : ''}" ${CH.act('infoMute', c.id)} data-qmute>${I(c.muted ? 'bell-slash' : 'bell', 20)}<span>${c.muted ? '已免打扰' : '免打扰'}</span></button><button data-sheet="history">${I('search', 20)}查找记录</button><button data-sheet="share">${I('share', 20)}分享</button></div>
        <div class="group-title">成员</div><div class="group"><div class="channel-members">${shown.map((k) => `<div ${k === 'me' ? 'data-tab="me"' : CH.act('memberMenu', { k, id: c.id, owner })} role="button" aria-label="${esc(CH.person(k).name)}">${(k === 'host' && !owner) || (k === 'me' && owner) ? '<span class="crown">主</span>' : ''}<span class="mav" style="background:${k === 'me' ? 'var(--raised)' : mbg(k)}">${k === 'me' ? `<img src="${P.data.me.avatar}" alt="">` : mav(k)}</span><span>${esc(k === 'me' ? '我' : CH.person(k).name)}</span></div>`).join('')}<div data-sheet="invite" role="button" aria-label="邀请成员"><span class="mav dash">${I('plus', 20)}</span><span>邀请</span></div>${owner ? `<div data-sheet="members" role="button" aria-label="移除成员"><span class="mav dash">${I('minus', 20)}</span><span>移除</span></div>` : ''}</div>${ui.cell({ title: '查看全部成员', value: c.members.length + ' 人', on: { sheet: 'members' } })}</div>
        ${ui.group([{ title: '频道名称', value: c.name, on: owner ? { sheet: 'rename' } : { toast: '只有群主可以修改名称' } }, { title: '置顶公告', sub: c.notice || '暂无公告', on: { sheet: 'notice' } }, { title: '我在本频道的昵称', value: P.data.me.name, on: { sheet: 'nick' } }].concat(c.club ? [{ title: '所属俱乐部', value: (P.data.clubs.find((x) => x.id === c.club) || {}).name || '', on: { push: 'club-detail', params: ps.replace(c.id, c.club) } }] : []), '频道')}
        <div class="group-title">通知</div><div class="group"><div class="cell"><div class="tx"><b>消息免打扰</b><span>开启后仍会收到 @我 和公告</span></div><button class="toggle${c.muted ? ' on' : ''}" ${CH.act('infoMute', c.id)} data-tmute aria-label="消息免打扰"></button></div><div class="cell"><div class="tx"><b>置顶频道</b></div><button class="toggle${c.pinned ? ' on' : ''}" data-toggle="已置顶" aria-label="置顶频道"></button></div><div class="cell"><div class="tx"><b>显示成员昵称</b></div><button class="toggle on" data-toggle="已显示昵称" aria-label="显示成员昵称"></button></div></div>
        ${owner ? `<div class="group-title">管理</div>${ui.group([{ icon: 'lock', title: '入群需要审核', toggle: false }, { icon: 'megaphone', title: '仅群主和管理员可以发言', toggle: !!c.readonly }, { icon: 'people', title: '入群申请', value: '2', on: { push: 'club-join-requests' } }, { icon: 'star', title: '设置管理员', on: { sheet: 'members' } }])}` : ''}
        <div style="height:22px"></div>${ui.group([{ title: '清空聊天记录', destructive: true, chev: false, on: { dialog: { title: '清空聊天记录？', msg: '只会清空你设备上的记录。', ok: '清空', danger: true, then: { chanact: 'clearHistory', chanarg: c.id } } } }, { title: '举报', chev: false, on: { push: 'report' } }, owner ? { title: '解散频道', destructive: true, chev: false, on: { dialog: { title: '解散「' + c.name + '」？', msg: '解散后所有成员都会被移出，聊天记录不可恢复。', ok: '解散', danger: true, then: { chanact: 'leaveChannel', chanarg: c.id } } } } : { title: '退出频道', destructive: true, chev: false, on: { dialog: { title: '退出「' + c.name + '」？', msg: '退出后将不再接收这个频道的消息。', ok: '退出', danger: true, then: { chanact: 'leaveChannel', chanarg: c.id } } } }])}<div style="height:40px"></div>`;
    },
  });
  const histRows = (f) => {
    const c = (CH.session && CH.session.c) || CH.convs.c1;
    const map = { 全部: null, 图片: 'image', 位置: 'location', 路线: 'route', 语音: 'voice' };
    const list = c.msgs.filter((m) => (map[f] ? m.type === map[f] : ['text', 'image', 'location', 'route', 'voice'].includes(m.type)));
    if (!list.length) return '<div class="small faint" style="text-align:center;padding:16px">没有相关记录</div>';
    return list.map((m) => `<div class="channel-srow" ${CH.act('histJump', m.id)} role="button">${m.type === 'image' ? `<img src="${m.src}" alt="">` : ''}<div class="tx"><b>${esc(m.from === 'me' ? '我' : CH.person(m.from).name)}</b><span>${esc(m.type === 'text' ? m.text : CH.previewMsg(m) + (m.name ? ' ' + m.name : ''))}</span></div></div>`).join('');
  };
  CH.acts.historyFilter = (f, el) => { const sh = el.closest('.sheet'); sh.querySelectorAll('.chips button').forEach((b) => b.classList.toggle('sel', b === el)); sh.querySelector('[data-hist]').innerHTML = histRows(f); };
  CH.acts.histJump = (id) => { P.nav.pop(); setTimeout(() => CH.acts.jumpTo(id), 460); };
  CH.acts.infoMute = (id) => {
    const c = CH.convs[id]; c.muted = !c.muted;
    const top = CH.top();
    const q = top.querySelector('[data-qmute]'); if (q) { q.classList.toggle('on', c.muted); q.innerHTML = `${I(c.muted ? 'bell-slash' : 'bell', 20)}<span>${c.muted ? '已免打扰' : '免打扰'}</span>`; }
    const tg = top.querySelector('[data-tmute]'); if (tg) tg.classList.toggle('on', c.muted);
    CH.syncBadges();
    P.toast(c.muted ? '已开启免打扰' : '已关闭免打扰');
  };
  CH.acts.noticeSave = (a) => {
    const c = CH.convs[a.id];
    const v = (document.querySelector('[data-notice-in]') || {}).value || '';
    c.notice = a.clear ? '' : v.trim();
    const sub = [...CH.top().querySelectorAll('.cell')].find((x) => x.textContent.includes('置顶公告'));
    if (sub) sub.querySelector('.tx span').textContent = c.notice || '暂无公告';
    if (!a.clear && c.notice) c.msgs.push({ id: 'nt' + Date.now(), type: 'sysline', from: 'sys', text: '你发布了新的置顶公告' });
    P.toast(a.clear ? '公告已撤下' : '公告已发布，已通知全体成员');
  };
  CH.acts.renameSave = (id) => {
    const c = CH.convs[id]; const v = (document.querySelector('[data-rename]') || {}).value || '';
    if (v.trim().length < 2) return P.toast('名称至少 2 个字');
    c.name = v.trim(); c.letter = c.name[0];
    const top = CH.top(); top.querySelector('[data-cn]').textContent = c.name; top.querySelector('.channel-ihead .big').textContent = c.letter;
    const cell = [...top.querySelectorAll('.cell')].find((x) => x.textContent.includes('频道名称')); if (cell) cell.querySelector('.val').textContent = c.name;
    P.toast('已修改频道名称');
  };
  CH.acts.nickSave = () => { const v = (document.querySelector('[data-nick]') || {}).value || ''; const cell = [...CH.top().querySelectorAll('.cell')].find((x) => x.textContent.includes('昵称')); if (cell) cell.querySelector('.val').textContent = v.trim() || P.data.me.name; P.toast('已保存'); };
  CH.acts.memberMenu = (a, el, top, inOv) => CH.later(inOv, () => P.openActionSheet({ title: CH.person(a.k).name, items: [{ t: '查看主页', chanact: 'profile', chanarg: a.k }, { t: '发私信', push: 'im-chat', params: { peer: a.k } }, { t: '@ TA', chanact: 'mentionFromInfo', chanarg: a.k }].concat(a.owner ? [{ t: '设为管理员', toast: '已设为管理员' }, { t: '禁言 1 小时', toast: '已禁言 1 小时' }, { t: '移出频道', destructive: true, dialog: { title: '把 ' + CH.person(a.k).name + ' 移出频道？', ok: '移出', danger: true, then: { chanact: 'removeMember', chanarg: a } } }] : [{ t: '举报', chanact: 'reportOpen' }]) }));
  CH.acts.mentionFromInfo = (k) => { P.nav.pop(); setTimeout(() => CH.acts.mention(CH.person(k).name), 460); };
  CH.acts.removeMember = (a) => {
    const c = CH.convs[a.id]; c.members = c.members.filter((x) => x !== a.k);
    c.msgs.push({ id: 'rm' + Date.now(), type: 'sysline', from: 'sys', text: `你把 ${CH.person(a.k).name} 移出了频道` });
    P.nav.setState(CH.curState());
    P.toast('已移出');
  };
  CH.acts.inviteMember = (a) => {
    const c = CH.convs[a.id]; if (!c.members.includes(a.k)) c.members.push(a.k);
    c.msgs.push({ id: 'iv' + Date.now(), type: 'sysline', from: 'sys', text: `你邀请 ${CH.person(a.k).name} 加入了频道` });
    P.nav.setState(CH.curState());
    P.toast('已邀请 ' + CH.person(a.k).name);
  };
  CH.acts.clearHistory = (id) => { CH.convs[id].msgs = []; CH.convs[id].noMore = true; P.toast('已清空聊天记录'); };
  CH.acts.leaveChannel = (id) => { CH.convs[id].left = true; P.toast('已退出「' + CH.convs[id].name + '」'); P.nav.switchTab('channel'); };
})(window.Proto);
