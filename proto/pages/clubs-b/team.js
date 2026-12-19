/* clubs-b · teams: 发起组队 (team-create, app-only — MP builds teams from the order's「和队友一起出发」card),
   队伍详情 (team-detail), 加入队伍 (team-join), 我的队伍 (my-teams).
   Sources: chengyinhub-xcx/pages/team/{detail,join}, subpackageRoam/my-teams, subpackageMember/.../scene-member-order-detail,
   utils/danger-actions.js (team.* confirm copy). */
(function (P) {
  'use strict';
  const B = P.clubsB;
  const { ui } = P;
  const esc = P.esc;
  const I = P.icon;
  const AV = B.AV;

  /* shared team store so create → detail → my-teams stay consistent */
  const TM = {
    code: 'TEAM-7K3Q-9M',
    title: '探索者的队伍',
    max: 4,
    members: [{ id: 1, name: '探索者', avatar: 'assets/avatar.jpg', role: 1 }, { id: 2, name: '林夏', avatar: AV[0], role: 0 }],
    applicants: [{ id: 7, name: '阿柚', avatar: AV[1], sub: '持本场票 · 12 分钟前申请 · 48 分钟后失效', msg: '“我一个人，想找队伍一起走”' }, { id: 8, name: '周一一', avatar: AV[2], sub: '持本场票 · 2 小时前申请 · 22 小时后失效', msg: '' }],
    publicJoin: true,
    copied: false,
    pill: 0,
    createMax: 4, inviteOnly: false, activity: 0,
  };
  B.team = TM;
  const L = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh);

  /* ===== 队伍进度 matrix (12-19 v4 align) — shared by team-detail and club-live-board (P.teamMatrix).
     Mini-program pages/team/detail: /api/orient/team/detail → tasks[], members[].doneTaskIds, threshold {ratio, activeCount, required},
     summary.teamDoneCount; foot row 「完成」 or 「completedCount/required」. Owner v4: required = ceil(ratio × 在岗人数);
     every /api/play/arrive adds the node to that member's doneTaskIds. Only 在岗 members count. */
  P.teamMatrix = (o) => {
    const tasks = o.tasks || []; const mem = o.members || [];
    const active = mem.filter((m) => m.active !== false);
    const ratio = typeof o.ratio === 'number' ? o.ratio : 0.5;
    const req = active.length ? Math.max(1, Math.ceil(ratio * active.length)) : 0;
    const cnt = tasks.map((_, ti) => active.filter((m) => (m.done || []).indexOf(ti) >= 0).length);
    const teamDone = cnt.map((c) => req > 0 && c >= req);
    const doneN = teamDone.filter(Boolean).length;
    const tag = (m) => (m.tags || []).map((t) => `<small class="tmx-tag${t === '我' ? ' me' : t === '队长' ? ' lead' : ''}">${t === '我' ? L('我', 'Me') : t === '队长' ? L('队长', 'Leader') : L('队员', 'Member')}</small>`).join('');
    const head = `<tr><th scope="col"><span class="sr">${L('成员', 'Member')}</span></th>${tasks.map((t, i) => `<th scope="col" title="${esc(t)}" aria-label="${esc(L(`第 ${i + 1} 个节点 ${t}`, `Node ${i + 1} ${t}`))}"><i>${i + 1}</i></th>`).join('')}</tr>`;
    const rows = mem.map((m, mi) => `<tr class="${m.active === false ? 'off' : ''}${o.hl === mi ? ' hl' : ''}"><th scope="row"><b>${esc(m.name)}</b>${tag(m)}${m.active === false ? `<small class="tmx-tag off">${L('不在岗', 'Away')}</small>` : ''}</th>${tasks.map((t, ti) => { const on = (m.done || []).indexOf(ti) >= 0; return `<td><i class="tmx-dot${on ? ' on' : ''}${o.fresh && o.fresh[0] === mi && o.fresh[1] === ti ? ' fresh' : ''}" role="img" aria-label="${esc(m.name + ' · ' + t + ' · ' + (on ? L('已完成', 'Done') : L('未完成', 'Not done')))}"></i></td>`; }).join('')}</tr>`).join('');
    const foot = `<tr class="ft"><th scope="row">${L('全队', 'Team')}</th>${tasks.map((_, ti) => `<td class="${teamDone[ti] ? 'ok' : ''}">${teamDone[ti] ? L('完成', 'Done') : `${cnt[ti]}/${req}`}</td>`).join('')}</tr>`;
    return `<div class="tmx"><div class="tmx-sum"><b>${L(`全队已完成 ${doneN} / ${tasks.length} 个节点`, `Team finished ${doneN} / ${tasks.length} nodes`)}</b><span class="tmx-rule">${L(`当前在岗 ${active.length} 人，每项需 ${req} 人完成`, `${active.length} on duty now · each node needs ${req} to finish`)}</span></div>
      <table class="tmx-t">${head}${rows}${foot}</table>
      <div class="tmx-legend">${tasks.map((t, i) => `<span><i>${i + 1}</i>${esc(t)}</span>`).join('')}</div>
      <div class="tmx-key"><span><i class="tmx-dot on"></i>${L('已完成', 'Done')}</span><span><i class="tmx-dot"></i>${L('未完成', 'Not done')}</span></div>
      ${o.note === false ? '' : `<p class="tmx-note">${L(`每次扫码到达（/api/play/arrive）都会把这个节点记进该成员的已完成（members[].doneTaskIds）。每项需完成人数 = 在岗人数 × ${Math.round(ratio * 100)}%，向上取整；不在岗的成员不计入。`, `Each scan-to-arrive (/api/play/arrive) adds the node to that member’s done list (members[].doneTaskIds). People needed per node = members on duty × ${Math.round(ratio * 100)}%, rounded up; members who are away do not count.`)}</p>`}${o.extra || ''}</div>`;
  };
  P.teamMatrix.stats = (o) => { const a = o.members.filter((m) => m.active !== false); const req = a.length ? Math.max(1, Math.ceil((o.ratio || 0.5) * a.length)) : 0; return o.tasks.filter((_, ti) => req && a.filter((m) => (m.done || []).indexOf(ti) >= 0).length >= req).length; };
  if (!document.getElementById('tmx-css')) {
    const st0 = document.createElement('style'); st0.id = 'tmx-css';
    st0.textContent = '.tmx{display:flex;flex-direction:column;gap:10px}.tmx-sum{display:flex;flex-direction:column;gap:2px}.tmx-sum b{font:700 15px var(--sysd)}.tmx-rule{font-size:12.5px;color:var(--ink2,#c7c7cc)}'
      + '.tmx-t{width:100%;border-collapse:collapse;table-layout:fixed;font-size:12px}.tmx-t th,.tmx-t td{padding:6px 0;text-align:center;font-weight:400}.tmx-t th:first-child{width:96px;text-align:left;padding-right:4px;overflow:hidden}'
      + '.tmx-t th:first-child b{display:block;font:600 13px var(--sys);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.tmx-t thead th,.tmx-t tr:first-child th{color:var(--ink3,#919191)}'
      + '.tmx-t tr:first-child th i{display:inline-grid;place-items:center;width:20px;height:20px;border-radius:6px;background:rgba(255,255,255,.08);font:600 11px var(--sys);font-style:normal}'
      + '.tmx-t tr+tr{box-shadow:inset 0 1px 0 rgba(255,255,255,.06)}.tmx-t tr.off{opacity:.55}.tmx-t tr.hl{background:rgba(10,132,255,.12)}.tmx-t tr.ft td{font:600 11.5px var(--sys);color:var(--ink3,#919191)}.tmx-t tr.ft td.ok{color:#30D158}.tmx-t tr.ft th{color:var(--ink3,#919191);font-size:12px}'
      + '.tmx-dot{display:inline-block;width:12px;height:12px;border-radius:50%;background:rgba(255,255,255,.15);vertical-align:middle}.tmx-dot.on{background:#30D158}.tmx-dot.fresh{animation:tmx-pop .6s var(--spring,ease)}@keyframes tmx-pop{0%{transform:scale(.2)}60%{transform:scale(1.35)}100%{transform:scale(1)}}'
      + '.tmx-tag{display:inline-block;margin:2px 4px 0 0;padding:0 5px;border-radius:5px;background:rgba(255,255,255,.1);font:500 10.5px/16px var(--sys);color:var(--ink2,#c7c7cc)}.tmx-tag.lead{background:rgba(255,214,10,.18);color:#FFD60A}.tmx-tag.me{background:rgba(10,132,255,.22);color:#64B5FF}.tmx-tag.off{background:rgba(213,131,0,.18);color:#FF9F0A}'
      + '.tmx-legend{display:flex;flex-wrap:wrap;gap:4px 10px;font-size:11.5px;color:var(--ink3,#919191)}.tmx-legend i{font-style:normal;font-weight:600;margin-right:3px;color:var(--ink2,#c7c7cc)}.tmx-key{display:flex;gap:14px;font-size:11.5px;color:var(--ink3,#919191)}.tmx-key span{display:inline-flex;align-items:center;gap:5px}'
      + '.tmx-note{margin:0;font-size:11.5px;line-height:1.5;color:var(--ink3,#919191)}.tmx .sr{position:absolute;width:1px;height:1px;overflow:hidden;clip:rect(0 0 0 0)}.tmx-demo{align-self:flex-start;border:0;background:none;padding:0;color:var(--link,#64B5FF);font:500 12.5px var(--sys);cursor:pointer}'
      + '.td-note{margin:10px 16px 0;font-size:12px;line-height:1.5;color:var(--ink3,#919191);text-align:center}.td-note button{border:0;background:none;padding:0;color:var(--link,#64B5FF);font:inherit;cursor:pointer}'
      + '@media (prefers-reduced-motion:reduce){.tmx-dot.fresh{animation:none}}';
    document.head.appendChild(st0);
  }
  /* team-detail board data: 8 nodes, 4 members, 周一一 不在岗 → 3 在岗, ratio 50% → 每项需 2 人 */
  const BOARD = {
    tasks: [['外滩源', 'Bund Origin'], ['外白渡桥', 'Garden Bridge'], ['礼查饭店', 'Astor House'], ['上海大厦', 'Broadway Mansions'], ['邮政大楼', 'Post Office'], ['四行仓库', 'Sihang Warehouse'], ['乍浦路桥', 'Zhapu Rd Bridge'], ['苏河湾', 'Suhe Bay']],
    ratio: 0.5,
    done: { 1: [0, 1, 2, 3], 2: [0, 1, 2], 3: [0, 1], 4: [0] },
    away: { 4: true },
    fresh: null,
  };
  TM.board = BOARD;
  const TEAM_STATUS = ['招募中', '已满员', '进行中', '已结束', '已解散'];

  /* ======================= team-create ======================= */
  const MY_TICKETS = [{ t: '外滩夜行 · 霓虹拾光', sub: '12月13日 周六 19:30 · 标准单人票', started: false }, { t: '街头寻味猎人', sub: '12月14日 10:00 · 已开场', started: true }];
  P.page({
    id: 'team-create', title: '发起组队', area: '队伍', route: null,
    states: ['normal', 'started', 'submitting', 'success', 'error', 'no-ticket', 'signed-out'],
    nav: { title: '发起组队' },
    sheets: {
      activity: () => B.pickSheet('为哪一场组队', MY_TICKETS.map((x) => ({ t: x.t, sub: x.sub })), TM.activity, 'tcActivity'),
      size: () => `<h4>叫上队友</h4><div class="clubs-b-sheet-list">${[2, 3, 4].map((n) => `<button class="${TM.createMax === n ? 'on' : ''}"${B.cb('tcSize', n)} data-close><span class="tx">${n} 人队伍</span><span class="mk">${TM.createMax === n ? '已选' : '选择'}</span></button>`).join('')}</div><div class="clubs-b-hint">选好人数后立即建队</div>`,
    },
    render: ({ state }) => {
      if (state === 'signed-out') return ui.signedOut({ detail: '登录后和朋友组队出发' });
      if (state === 'no-ticket') return ui.empty({ icon: 'ticket', title: '还没有可以组队的场次', detail: '买好一场活动的票，再叫上队友', action: { label: '去看看活动', on: { push: 'activity-list' } } });
      if (state === 'success') {
        return `<div class="state-box clubs-b-ins" style="margin-top:20px"><span class="ico" style="background:rgba(48,209,88,.18);color:#5BE584">${I('check', 26)}</span><b>队伍已创建</b><p>${TM.createMax} 人队伍 · ${TM.inviteOnly ? '仅邀请' : '公开招募'}。把邀请码发给队友，他们就能加入。</p></div>
          <div class="clubs-b-card" style="padding:16px"><div class="small faint">你的队伍邀请码</div><div class="between" style="margin-top:6px"><b style="font:700 24px var(--mono);letter-spacing:1px" class="num">${TM.code}</b><button class="clubs-b-copy"${B.cb('teamCopy')} aria-label="复制邀请码">复制</button></div></div>
          <div class="clubs-b-cta"><button class="btn primary" data-sheet="teamInvite">${I('share', 18)}邀请队友</button><button class="btn secondary" data-push="team-detail" data-params='{"teamId":"31"}'>进入队伍</button></div>`;
      }
      const tk = MY_TICKETS[state === 'started' ? 1 : TM.activity];
      const started = state === 'started' || tk.started;
      const busy = state === 'submitting';
      return `<div class="lt" style="font-size:28px">和队友一起出发</div><div class="subtitle">组队与否不影响活动举行，也不改变订单与退款规则。</div>
        <div class="group-title">场次</div><div class="clubs-b-card">${B.row({ title: tk.t, sub: tk.sub, on: { sheet: 'activity' } })}</div>
        <div class="group-title">加入方式</div><div class="clubs-b-card">${started ? '<div class="clubs-b-row static"><div class="tx"><b>仅邀请可加入</b><span>场次已开始，只能建仅邀请队伍。</span></div><span class="v">已锁定</span></div>' : `<div class="clubs-b-row static"><div class="tx"><b>仅邀请可加入</b><span>${TM.inviteOnly ? '只有拿到邀请码的人能加入' : '默认公开：附近持本场票的玩家可以申请'}</span></div><button class="toggle${TM.inviteOnly ? ' on' : ''}"${B.cb('tcInvite')} aria-label="仅邀请可加入" aria-pressed="${TM.inviteOnly}"></button></div>`}
          ${B.row({ title: '叫上队友', value: `${TM.createMax} 人队伍`, on: { sheet: 'size' } })}</div>
        <div class="group-foot">建队这一刻选的公开 / 仅邀请，之后队长可以在队伍详情里随时切换。</div>
        ${state === 'error' ? B.inlineErr({ title: '创建队伍失败，请稍后重试', sub: '网络异常，请稍后重试', action: '重试', on: { state: 'submitting' } }) : ''}
        <div class="clubs-b-cta"><button class="btn primary${busy ? ' busy' : ''}"${busy ? ' disabled' : ' data-state="submitting"'}>${busy ? '' : `创建 ${TM.createMax} 人队伍`}</button></div>`;
    },
    bind: (root, { state }) => {
      if (state === 'submitting') setTimeout(() => { if (root.isConnected) P.nav.setState('success'); }, 1100);
    },
  });
  B.fn.tcActivity = (i) => { TM.activity = i; B.rr(MY_TICKETS[i].started ? 'started' : 'normal'); };
  B.fn.tcSize = (n) => { TM.createMax = n; B.rr(); setTimeout(() => P.toast(`${n} 人队伍 · 准备创建`), 50); };
  B.fn.tcInvite = () => { TM.inviteOnly = !TM.inviteOnly; B.rr(); };
  B.fn.teamCopy = (_, el) => {
    B.copy(TM.code, '邀请码已复制');
    if (el) { el.classList.add('done'); el.innerHTML = I('check', 13) + '已复制'; setTimeout(() => { el.classList.remove('done'); el.textContent = '复制'; }, 1800); }
  };
  P.sheets = P.sheets || {};
  P.sheets.teamInvite = () => `<h4>邀请队友</h4><div class="clubs-b-card raised" style="overflow:hidden"><div style="height:120px;background:url(assets/fe-night.jpg) center/cover"></div><div style="padding:14px 16px"><b>来和我一起组队出发</b><div class="small faint">外滩夜行 · 霓虹拾光 · 12月13日 19:30</div><div class="between" style="margin-top:10px"><span class="small">加入码 <b class="num" style="font-family:var(--mono)">${TM.code}</b></span><button class="clubs-b-copy"${B.cb('teamCopy')}>复制</button></div></div></div><div class="hscroll" style="margin-top:14px">${[['bubble', '微信好友', 'data-toast="正在打开微信…"'], ['share', '复制链接', 'data-toast="已复制链接"'], ['camera', '生成海报', `data-poster='{"kind":"team","title":"来和我一起组队出发"}'`]].map(([ic, t, act]) => `<button class="gap8" style="width:80px;align-items:center;background:none;border:0;cursor:pointer;color:var(--ink)" ${act}><span class="glass-btn" style="width:56px;height:56px;border-radius:16px">${I(ic, 24)}</span><span class="tiny muted">${t}</span></button>`).join('')}</div>`;

  /* ======================= team-detail ======================= */
  P.page({
    id: 'team-detail', title: '队伍详情', area: '队伍', route: '/pages/team/detail/index',
    // removed / disbanded: state gap (owner review pending) — a member opens a team they no longer belong to.
    states: ['normal', 'member', 'visitor', 'full', 'running', 'running-member', 'ended', 'refreshing', 'applicants-error', 'board-error', 'loading', 'error', 'no-permission', 'missing-param', 'removed', 'disbanded', 'stale', 'board-empty'],
    nav: ({ state }) => ({ title: '', right: ['loading', 'error', 'missing-param', 'no-permission', 'removed', 'disbanded'].includes(state) ? [] : [{ icon: 'share', label: '分享', on: { sheet: 'teamInvite' } }] }),
    sheets: {
      qr: () => `<h4>队伍二维码</h4><div class="pad gap12" style="align-items:center;text-align:center"><div style="width:200px;height:200px;border-radius:22px;background:#fff;display:grid;place-items:center;color:#000" aria-label="队伍小程序码">${I('qr', 150)}</div><span class="tiny faint">长按保存，或让队友直接扫码</span><button class="clubs-b-card raised" style="margin:0;width:100%;border:0;color:var(--ink);display:flex;align-items:center;justify-content:space-between;padding:14px 16px;cursor:pointer"${B.cb('teamCopy')} aria-label="复制加入码 ${TM.code}"><span class="small faint">加入码</span><b class="num" style="font-family:var(--mono)">${TM.code}</b><span class="small" style="color:var(--link)">复制</span></button></div>`,
      quit: ({ state }) => state === 'normal'
        ? B.dangerSheet({ title: '退出并移交队长？', content: '退队不会同步退票，你的票仍然有效。', rows: [['person', '你会失去队伍群聊入口'], ['people', '队长会移交给最早加入的队员；只剩你一人时队伍直接解散'], ['warn', '此操作不可撤销']], confirm: '退出队伍', on: { busy: '', 'busy-then': { push: 'my-teams', toast: '已退出队伍' } } })
        : B.dangerSheet({ title: '退出这支队伍？', content: '退队不会同步退票，你的票仍然有效。', rows: [['person', '你会失去队伍群聊入口']], confirm: '退出队伍', on: { busy: '', 'busy-then': { push: 'my-teams', toast: '已退出队伍' } } }),
      disband: () => B.dangerSheet({ title: '解散这支队伍？', rows: [['people', '全部队员会被移出队伍，队伍群聊同时关闭'], ['ticket', '不会触发任何退款；队员各自的票仍然有效，需要自己去核销'], ['warn', '此操作不可撤销，队伍与聊天记录无法恢复']], confirm: '解散队伍', on: { busy: '', 'busy-then': { push: 'my-teams', toast: '队伍已解散 · 队员已收到通知' } }, alt: { text: '改为退出队伍', hint: '队长会移交给最早加入的队员，队伍留着', on: { sheet: 'quit' } } }),
      kick: () => { const m = TM.members.find((x) => x.id === TM.kickId) || {}; return B.dangerSheet({ title: `把「${m.name || '这名队员'}」移出队伍？`, rows: [['bell', '对方会收到站内通知，并失去队伍群聊入口'], ['ticket', '移出不同步退票，对方的票仍然有效'], ['warn', '此操作不可撤销；被移出的人不能用邀请码回来，也不能再次申请加入']], confirm: '移出队员', cb: 'tdKick' }); },
      reject: () => { const a = TM.applicants.find((x) => x.id === TM.rejectId) || {}; return B.dangerSheet({ title: `拒绝「${a.name || '这位玩家'}」的申请？`, rows: [['bell', '对方会在「我的队伍」里看到「未通过」'], ['warn', '此操作不可撤销；对方不能再申请加入这支队伍']], confirm: '拒绝申请', cb: 'tdReject' }); },
      report: () => `<h4>举报队伍</h4><div class="clubs-b-sheet-list">${['队名或头像违规', '现场骚扰或辱骂', '冒用他人身份', '其他'].map((r) => `<button data-close data-toast="已提交举报 · 平台会尽快处理"><span class="tx">${r}</span>${I('chev', 14)}</button>`).join('')}</div><div class="pad" style="margin-top:8px"><button class="btn secondary" data-push="report">填写详细举报</button></div>`,
    },
    render: ({ state }) => {
      const head = `<div class="clubs-b-pt" style="margin-bottom:6px">队伍详情</div>`;
      if (state === 'loading') return head + B.loading('正在加载队伍详情', 'detail');
      if (state === 'missing-param') return head + ui.empty({ icon: 'warn', title: '队伍链接不完整', detail: '请从邀请或我的队伍重新进入', action: { label: '返回上一页', primary: false, on: { back: '' } } });
      if (state === 'no-permission') return head + ui.noPermission({ title: '当前队伍无法查看', detail: '', action: { label: '返回上一页', on: { back: '' } } });
      if (state === 'error') return head + ui.error({ title: '网络没连上', detail: '检查网络连接后重试', label: '重新加载' });
      if (state === 'removed') return head + `<div class="state-box"><span class="ico">${I('person', 26)}</span><b>你已被移出这支队伍</b><p>队长把你移出了队伍。你的票仍然有效，可以加入别的队伍或自己发起组队。</p><button class="btn primary" data-push="my-teams">回到我的队伍</button></div>`;
      if (state === 'disbanded') return head + `<div class="state-box"><span class="ico">${I('people', 26)}</span><b>队伍已解散</b><p>队长解散了这支队伍，队伍群聊已关闭。你的票仍然有效，需要自己去核销。</p><button class="btn primary" data-push="my-teams">回到我的队伍</button></div>`;
      const leader = ['normal', 'full', 'running', 'refreshing', 'applicants-error', 'board-error', 'ended', 'stale', 'board-empty'].includes(state);
      const joined = state !== 'visitor';
      const status = state === 'full' ? 1 : state === 'running' || state === 'running-member' || state === 'board-error' || state === 'board-empty' ? 2 : state === 'ended' ? 3 : 0;
      const meId = leader ? 1 : 2; // leader views: 探索者 is me; member views: 林夏 is me
      const members = state === 'full' || status >= 2 ? TM.members.concat([{ id: 3, name: '阿柚', avatar: AV[1], role: 0 }, { id: 4, name: '周一一', avatar: AV[2], role: 0 }]).slice(0, TM.max) : TM.members;
      const open = Math.max(0, TM.max - members.length);
      let html = head;
      if (state === 'refreshing') html += '<div class="clubs-b-hint" style="margin:0 16px 8px;text-align:left" role="status">正在确认队伍状态…</div>';
      // G5 audit: detail/index.js keeps the last confirmed snapshot when a refresh fails
      if (state === 'stale') html += `<div style="margin:0 0 8px">${B.inlineErr({ title: '队伍状态暂未更新', sub: '已保留上次确认的队伍信息', action: '重试', on: { busy: '', 'busy-then': { state: 'normal' } }, net: true })}</div>`;
      html += `<div class="pad"><span class="clubs-b-badge ${status < 2 ? 'ok' : ''}">${TEAM_STATUS[status]}</span><div style="font:700 20px var(--sysd);margin-top:8px">${esc(TM.title)}</div>${leader && status === 0 ? '' : `<div class="small faint">${TM.publicJoin ? '公开招募' : '仅邀请'}</div>`}
        <div class="row" style="gap:28px;margin-top:12px"><div><b style="font:700 17px var(--sysd)">${members.length}/${TM.max}</b><div class="tiny faint">当前成员</div></div><div><b style="font:700 17px var(--sysd)">12月13日 19:30</b><div class="tiny faint">场次开始</div></div></div></div>`;
      // seats
      // 12-19d: seats as tappable people (name under each avatar, 队长 as a caption, not an overlay badge); counts as a 3-column stat grid; expiry as one caption
      html += `<div class="clubs-b-card tdx-seats"><div class="tdx-row">${members.map((m, i) => `<button type="button" class="tdx-seat clubs-b-ins" style="animation-delay:${i * 70}ms" data-push="user-profile" data-params='{"name":"${esc(m.name)}"}'><img class="avatar" src="${m.avatar}" width="52" height="52" alt=""><b>${esc(m.name)}</b><small>${m.role === 1 ? '队长' : '队员'}</small></button>`).join('')}${Array.from({ length: open }, (_, i) => `<button type="button" class="tdx-seat clubs-b-ins" style="animation-delay:${(members.length + i) * 70}ms" data-sheet="teamInvite" aria-label="邀请队友补位"><span class="tdx-open">${I('plus', 20)}</span><b>空位</b><small>邀请</small></button>`).join('')}</div>
        ${P.c7.stat([{ v: members.length, l: '持有效票' }, { v: TM.applicants.length, l: '待审申请' }, { v: open, l: '还可加入', meter: members.length / 4 }], { cls: 'tdx-c7' })}<!-- §7 · affectui Stat Card + bencho Rolling counter --><p class="tdx-cap">${I('clock', 12)}邀请 3 天后失效</p></div>`;
      // invite pill
      if (joined && status === 0) {
        html += TM.pill
          ? `<div class="clubs-b-card clubs-b-ins" style="margin-top:12px;padding:14px 16px"><button class="link small faint" style="color:var(--ink3)"${B.cb('tdPill', 0)} aria-label="收起邀请码">你的队伍邀请码</button><div class="between" style="margin-top:6px"><b class="num" style="font:700 20px var(--mono);letter-spacing:1px;user-select:all">${TM.code}</b><button class="clubs-b-copy"${B.cb('teamCopy')} aria-label="复制邀请码">复制</button></div></div>`
          : `<button class="clubs-b-card" style="margin-top:12px;width:calc(100% - 32px);border:0;color:var(--ink);display:flex;align-items:center;justify-content:space-between;padding:14px 16px;cursor:pointer"${B.cb('tdPill', 1)} aria-label="展开队伍邀请码"><span>队伍邀请码已生成</span>${I('chev', 16)}</button>`;
      }
      if (status === 0) html += `<div class="row pad" style="margin-top:14px"><button class="btn primary" style="flex:1.4" data-sheet="teamInvite">邀请队友</button>${joined ? '<button class="btn secondary" style="flex:1" data-sheet="qr" aria-label="队伍二维码与加入码">二维码</button>' : '<button class="btn secondary" style="flex:1" data-push="team-join" aria-label="加入队伍">加入队伍</button>'}</div>`;
      if (leader && status === 0) html += `<div class="clubs-b-card" style="margin-top:14px"><div class="clubs-b-row static"><div class="tx"><b>公开招募</b><span>${TM.publicJoin ? '附近持本场票的玩家可以申请加入' : '只有拿到邀请码的人能加入'}</span></div><button class="toggle${TM.publicJoin ? ' on' : ''}"${B.cb('tdPublic')} aria-label="公开招募" aria-pressed="${TM.publicJoin}"></button></div></div>`;
      // applicants
      if (leader && status === 0) {
        html += `<div class="group-title">入队申请${TM.applicants.length ? ' · ' + TM.applicants.length : ''}</div>`;
        if (state === 'applicants-error') html += B.inlineErr({ title: '入队申请没读到', action: '重试', on: { state: 'normal' } });
        else html += `<div class="clubs-b-card">${TM.applicants.length ? TM.applicants.map((a) => `<div class="clubs-b-member clubs-b-ins" data-aid="${a.id}"><img class="avatar" src="${a.avatar}" width="38" height="38" alt=""><div class="tx"><b>${esc(a.name)}</b><span>${esc(a.sub)}</span>${a.msg ? `<span>${esc(a.msg)}</span>` : ''}</div><button class="clubs-b-mini danger"${B.cb('tdAskReject', a.id)} aria-label="拒绝 ${esc(a.name)}">拒绝</button><button class="clubs-b-mini pri"${B.cb('tdApprove', a.id)} aria-label="同意 ${esc(a.name)}"${open ? '' : ' disabled'}>同意</button></div>`).join('') : '<div class="clubs-b-member"><div class="tx"><span>暂无申请</span></div></div>'}</div>`;
      }
      // members
      html += `<div class="group-title">队伍成员</div><div class="clubs-b-card">${members.map((m) => `<div class="clubs-b-member" data-mid="${m.id}"><img class="avatar" src="${m.avatar}" width="38" height="38" alt=""><div class="tx" style="cursor:pointer" data-push="friend-profile" data-params='{"name":"${esc(m.name)}"}' role="button"><b>${esc(m.name)}</b><span class="row" style="gap:4px"><span class="tmx-tag${m.role === 1 ? ' lead' : ''}">${m.role === 1 ? '队长' : '队员'}</span>${m.id === meId ? `<span class="tmx-tag me">${L('我', 'Me')}</span>` : ''}${status === 2 && BOARD.away[m.id] ? `<span class="tmx-tag off">${L('不在岗', 'Away')}</span>` : ''}</span></div>${leader && m.role !== 1 && status < 2 ? `<button class="clubs-b-mini danger"${B.cb('tdAskKick', m.id)} aria-label="移出队员 ${esc(m.name)}">移出</button>` : ''}</div>`).join('')}</div>`;
      // orient board
      if (status >= 2) {
        html += '<div class="group-title">队伍进度</div>';
        if (state === 'board-error') html += B.inlineErr({ title: '队伍进度加载失败', action: '重试', on: { state: 'running' } });
        else if (state === 'board-empty') html += '<div class="clubs-b-card" style="padding:14px 16px"><span class="small faint">暂无节点</span></div><div class="group-title">本场队伍排名</div><div class="clubs-b-card" style="padding:14px 16px"><span class="small faint">暂无队伍排名</span></div>';
        else {
          const tasks = BOARD.tasks.map((t) => L(t[0], t[1]));
          const mm = members.map((m) => ({ name: m.name, tags: [m.role === 1 ? '队长' : '队员'].concat(m.id === meId ? ['我'] : []), active: status === 3 ? true : !BOARD.away[m.id], done: status === 3 ? tasks.map((_, k) => k) : (BOARD.done[m.id] || []) }));
          const fr = BOARD.fresh ? [members.findIndex((m) => m.id === BOARD.fresh[0]), BOARD.fresh[1]] : null;
          const demo = '';
          html += `<div class="clubs-b-card" style="padding:14px 16px" data-tmx>${P.teamMatrix({ tasks, members: mm, ratio: BOARD.ratio, hl: members.findIndex((m) => m.id === meId), fresh: fr, extra: demo })}</div>`;
          BOARD.fresh = null;
          const mine = status === 3 ? 8 : P.teamMatrix.stats({ tasks, members: mm, ratio: BOARD.ratio });
          const ranks = [['霓虹一队', 5, false], [esc(TM.title) + ' · ' + L('我的队伍', 'my team'), mine, true], ['江边慢慢走', 1, false]].sort((a, b) => b[1] - a[1]);
          html += `<div class="group-title">本场队伍排名</div><div class="clubs-b-card">${ranks.map(([n, v, me], k) => `<div class="clubs-b-row" role="button" tabindex="0" data-toast="${esc(n.replace(/<[^>]+>/g, ''))}"${me ? ' style="background:rgba(10,132,255,.08)"' : ''}><b style="width:20px;font:800 17px var(--sysd);font-style:italic">${k + 1}</b><div class="tx"><b>${n}</b></div><span class="v">${v} / ${tasks.length}</span></div>`).join('')}</div>`;
        }
      }
      if (joined && status < 2) html += `<div class="row pad" style="margin-top:22px"><button class="btn secondary" data-sheet="quit" aria-label="${leader ? '退出并移交队长' : '退出队伍'}">${leader ? '退出并移交队长' : '退出队伍'}</button>${leader ? '<button class="btn danger" data-sheet="disband">解散队伍</button>' : ''}</div>`;
      if (!leader) html += `<div style="text-align:center;margin-top:18px"><button class="link small" style="color:var(--ink3)" data-sheet="report" aria-label="举报这支队伍">举报队伍</button></div>`;
      if (joined) html += `<p class="td-note">${L('退队不退款，退票请到订单', 'Leaving the team is not a refund — refunds are in Orders')} · <button data-push="order-list">${L('去订单', 'Orders')}</button></p>`;
      if (status === 2) html += `<div class="clubs-b-cta"><button class="btn primary" data-push="play-session">回到游戏</button></div>`;
      return html + '<div class="spacer"></div><div class="spacer"></div>';
    },
    bind: (root, { state }) => { if (state === 'refreshing') setTimeout(() => { if (root.isConnected) P.nav.setState('normal'); }, 1500); },
  });
  B.fn.tdPill = (v) => { TM.pill = v; B.rr(); };
  // /api/play/arrive → members[].doneTaskIds gets the node; the matrix and 全队 row recompute (required = ceil(ratio × 在岗))
  B.fn.tdArrive = () => { const d = BOARD.done[2] || (BOARD.done[2] = []); if (d.indexOf(3) < 0) d.push(3); BOARD.fresh = [2, 3]; B.rr(); P.toast(L('林夏到达上海大厦 · 全队完成这个节点', 'Lin Xia arrived at Broadway Mansions · the team finished this node')); };
  B.fn.tdPublic = () => { TM.publicJoin = !TM.publicJoin; B.rr(); P.toast(TM.publicJoin ? '已开启公开招募' : '已改为仅邀请'); };
  B.fn.tdApprove = (id, el) => {
    const i = TM.applicants.findIndex((a) => a.id === id); if (i < 0) return;
    el.classList.add('busy'); el.textContent = '';
    setTimeout(() => { const [a] = TM.applicants.splice(i, 1); TM.members.push({ id: a.id, name: a.name, avatar: a.avatar, role: 0 }); B.rr(); P.toast(`已同意 ${a.name} 入队`); }, 600);
  };
  B.fn.tdAskReject = (id) => { TM.rejectId = id; P.openSheet('reject'); };
  B.fn.tdReject = () => {
    P.closeOverlays();
    const row = document.querySelector(`#stack .screen:last-child [data-aid="${TM.rejectId}"]`); if (row) row.classList.add('clubs-b-out');
    setTimeout(() => { TM.applicants = TM.applicants.filter((a) => a.id !== TM.rejectId); B.rr(); P.toast('已拒绝 · 这条申请已处理'); }, 380);
  };
  B.fn.tdAskKick = (id) => { TM.kickId = id; P.openSheet('kick'); };
  B.fn.tdKick = () => {
    P.closeOverlays();
    const row = document.querySelector(`#stack .screen:last-child [data-mid="${TM.kickId}"]`); if (row) row.classList.add('clubs-b-out');
    setTimeout(() => { TM.members = TM.members.filter((m) => m.id !== TM.kickId); B.rr(); P.toast('队员已移出 · 对方已收到站内通知'); }, 380);
  };

  /* ======================= team-join ======================= */
  P.page({
    id: 'team-join', title: '加入队伍', area: '队伍', route: '/pages/team/join/index',
    states: ['normal', 'code-entry', 'code-error', 'joining', 'joined', 'ticket-required', 'join-error', 'full', 'ended', 'loading', 'error', 'expired', 'missing-param', 'invite-expired', 'legacy-link', 'denied', 'stale', 'under-review', 'not-public', 'applied'],
    nav: { title: '' },
    render: ({ state }) => {
      const head = `<div class="clubs-b-pt" style="margin-bottom:6px">加入队伍</div>`;
      if (state === 'loading') return head + B.loading('正在读取队伍邀请', 'detail');
      if (state === 'missing-param') return head + ui.empty({ icon: 'warn', title: '邀请链接不完整', detail: '请从队长分享的邀请重新进入', action: { label: '返回上一页', primary: false, on: { back: '' } } });
      if (state === 'expired') return head + ui.empty({ icon: 'clock', title: '邀请已失效', detail: '请让队长重新分享', action: { label: '返回上一页', primary: false, on: { back: '' } } });
      if (state === 'error') return head + ui.error({ title: '网络没连上', detail: '检查网络连接后重试', label: '重新加载' });
      /* G5 audit: join/index.js — legacy ?teamId links, auth-denied invite, invite-expired blocker. */
      if (state === 'legacy-link') return head + ui.empty({ icon: 'warn', title: '邀请链接已升级', detail: '请从队长分享的邀请重新进入', action: { label: '返回上一页', primary: false, on: { back: '' } } });
      if (state === 'denied') return head + ui.noPermission({ title: '当前邀请无法查看', detail: ' ', action: { label: '返回上一页', on: { back: '' } } });
      if (state === 'invite-expired') return head + ui.empty({ icon: 'clock', title: '邀请已过期', detail: '请让队长重新分享', action: { label: '返回上一页', primary: false, on: { back: '' } } });
      if (state === 'code-entry' || state === 'code-error') {
        const err = state === 'code-error';
        return `${head}<div class="field${err ? ' err' : ''}" style="margin-top:12px"><label>加入码</label><input id="clubs-b-join-code" maxlength="40" placeholder="粘贴队长给的加入码" value="${err ? 'TEAM-0000' : ''}" aria-label="加入码" autocomplete="off"><div class="hint">${err ? '加入码不对，检查一下再输' : '加入码在队长分享的邀请卡片上'}</div></div>
          <div class="row pad"><button class="btn secondary small" data-toast="已从剪贴板粘贴"${B.cb('tjPaste')}>粘贴</button></div>
          <div class="clubs-b-cta"><button class="btn primary" id="clubs-b-join-next"${err ? '' : ' disabled'}${B.cb('tjNext')} aria-label="用加入码查找队伍">下一步</button></div>`;
      }
      const joined = state === 'joined';
      // G5 audit: utils/team-seats.js BLOCKER_TEXT — 队伍审核中 / 队伍不公开招募 / 申请审核中 disable the join pill.
      const blocker = { 'under-review': '队伍审核中', 'not-public': '队伍不公开招募', applied: '申请审核中' }[state];
      const status = state === 'full' ? 1 : state === 'ended' ? 3 : 0;
      const seats = state === 'full' ? 4 : joined ? 3 : 2;
      let cta;
      if (joined) cta = `<button class="btn primary" data-push="team-detail" data-pstate="member" aria-label="查看已加入的队伍">查看队伍</button>`;
      else if (blocker) cta = `<button class="btn secondary" disabled aria-disabled="true">${blocker}</button>`;
      else if (state === 'ticket-required') cta = `<button class="btn primary" data-push="activity-detail" data-params='{"id":"a1"}'>去买这一场的票</button>`;
      else if (status === 0) cta = `<button class="btn primary${state === 'joining' ? ' busy' : ''}"${state === 'joining' || state === 'join-error' ? ' disabled' : ' data-state="joining"'} aria-label="接受邀请并加入">${state === 'joining' ? '加入中…' : '接受邀请并加入'}</button>`;
      else cta = `<button class="btn secondary" disabled aria-disabled="true">${status === 1 ? '队伍已满' : '队伍已结束'}</button>`;
      const hint = state === 'stale' ? B.inlineErr({ title: '邀请状态暂未更新', sub: '已保留上次确认的邀请信息', action: '重试', on: { busy: '', 'busy-then': { state: 'normal' } }, net: true }) : blocker ? `<div class="clubs-b-note warn" style="text-align:center">${blocker}</div>` : state === 'join-error' ? B.inlineErr({ title: '暂时不能加入这支队伍', sub: '你的申请已被拒绝', action: '返回', on: { back: '' } }) : state === 'ticket-required' ? '<div class="clubs-b-note warn" style="text-align:center">需要先买这一场的票</div>' : '';
      return `${head}<div class="pad" style="margin-top:4px"><b style="font:700 20px var(--sysd)">${esc(TM.title)}</b></div>
        <div class="clubs-b-card" style="margin-top:14px;padding:18px 16px"><div class="row" style="gap:10px;justify-content:center">${Array.from({ length: 4 }, (_, i) => `<span class="clubs-b-ins" style="width:52px;height:52px;border-radius:50%;display:grid;place-items:center;animation-delay:${i * 70}ms;${i < seats ? 'background:rgba(255,255,255,.14);color:var(--ink)' : 'border:1.5px dashed rgba(255,255,255,.3);color:var(--ink3)'}">${I(i < seats ? 'person' : 'plus', 20)}</span>`).join('')}</div>
          <div class="row" style="justify-content:space-around;margin-top:16px;text-align:center"><div><b style="font:700 17px var(--sysd)">${seats}/4</b><div class="tiny faint">当前成员</div></div><div><b style="font:700 17px var(--sysd)">${TM.publicJoin ? '公开招募' : '仅邀请'}</b><div class="tiny faint">加入方式</div></div></div>
          <div class="row small faint" style="justify-content:center;margin-top:12px;gap:4px">${I('clock', 14)}邀请 3 天后失效</div></div>
        <div style="margin-top:22px">${hint}<div class="pad" style="margin-top:10px">${cta}</div></div>`;
    },
    bind: (root, { state }) => {
      if (state === 'joining') setTimeout(() => { if (root.isConnected) { P.nav.setState('joined'); P.toast('已加入队伍'); } }, 1100);
      const inp = root.querySelector('#clubs-b-join-code'); const nx = root.querySelector('#clubs-b-join-next');
      if (inp && nx) inp.addEventListener('input', () => { nx.disabled = !inp.value.trim(); });
    },
  });
  B.fn.tjPaste = () => { const i = document.querySelector('#stack .screen:last-child #clubs-b-join-code'); if (i) { i.value = TM.code; i.dispatchEvent(new Event('input')); } };
  B.fn.tjNext = () => {
    const i = document.querySelector('#stack .screen:last-child #clubs-b-join-code'); const v = i ? i.value.trim().toUpperCase() : '';
    if (!v) return;
    P.toast('正在查找队伍…');
    setTimeout(() => B.rr(v === TM.code ? 'normal' : 'code-error'), 700);
  };

  /* ======================= my-teams ======================= */
  const MT = {
    tab: 0,
    groups: [
      ['lead', '我带的队', [{ id: 31, name: '探索者的队伍', sub: '12月13日 19:30 开始', badge: '队长', tone: 'lead', members: '已组 2/4', pending: '2 条入队申请', act: ['进入队伍', 'enter'] }]],
      ['ok', '已通过', [{ id: 32, name: '一起出发的玩家队伍', sub: '10/20 10:00 开始', badge: '已通过', tone: 'ok', members: '已组 2/4', act: ['进入队伍', 'enter'] }]],
      ['wait', '审核中', [{ id: 33, name: '夜航小分队', sub: '苏州河夜航', badge: '审核中', tone: 'warn', members: '已组 3/4', act: ['撤回申请', 'withdraw'] }]],
      ['bad', '未通过', [{ id: 34, name: '江边慢慢走', sub: '不能再申请这支队伍', badge: '未通过', tone: 'danger', members: '已组 4/4', act: ['看附近队伍', 'nearby'] }]],
    ],
    filter: '',
    // 本场招募 (MP T-31 lobby: /api/orient/team/lobby; full teams not listed; joined → 已加入 · 进入队伍, others 可申请 · 申请加入)
    scope: ['外滩夜行 · 霓虹拾光 · 12月13日 19:30', 'Bund Night Walk · Neon · Dec 13 19:30'],
    lobby: [{ id: 31, name: '探索者的队伍', sub: '队长 探索者', members: '已组 2/4', start: '19:30', joined: true },
      { id: 41, name: '霓虹一队', sub: '队长 小鹿', members: '已组 3/4', start: '19:30' },
      { id: 42, name: '老码头寻宝团', sub: '队长 Momo', members: '已组 1/4', start: '19:40' }],
    nearby: [{ id: 41, name: '霓虹一队', sub: '队长 小鹿', members: '已组 2/4 · 1.2 km', badge: '可申请' }, { id: 42, name: '老码头寻宝团', sub: '队长 Momo', members: '已组 3/4 · 2.6 km', badge: '可申请' }],
  };
  const faces = (n) => `<span style="position:relative;width:46px;height:46px;flex:0 0 auto">${AV.slice(0, Math.min(3, n)).map((a, i) => `<img src="${a}" alt="" style="position:absolute;width:${n > 1 ? 30 : 46}px;height:${n > 1 ? 30 : 46}px;border-radius:50%;border:2px solid var(--elev);left:${[0, 16, 6][i]}px;top:${[0, 8, 16][i]}px">`).join('')}</span>`;
  const card = (r, gi, i) => `<div class="clubs-b-card clubs-b-ins" style="padding:14px 16px;margin-bottom:12px;cursor:pointer;animation-delay:${i * 60}ms"${B.cb('mtOpen', [r.act[1], r.id, gi])} role="button" aria-label="${esc(r.name)}，${esc(r.badge)}" data-rid="${r.id}">
      <div class="row" style="gap:12px">${faces(r.members.includes('/4') ? Number(r.members.match(/(\d)\//)[1]) : 2)}<div style="flex:1;min-width:0"><b style="font:700 15px var(--sysd)">${esc(r.name)}</b><div class="small faint">${esc(r.sub)}</div></div><span class="clubs-b-badge ${r.tone || ''}">${esc(r.badge)}</span></div>
      <div class="between" style="margin-top:12px"><span class="small faint">${esc(r.members)}${r.pending ? ` · <span style="color:var(--orange)">${esc(r.pending)}</span>` : ''}</span>${r.act ? `<button class="clubs-b-mini${r.act[1] === 'enter' ? ' pri' : ''}"${B.cb('mtAct', [r.act[1], r.id])} aria-label="${r.act[0]}">${r.act[0]}</button>` : `<span class="small" style="color:var(--link)">在地图上看</span>`}</div></div>`;
  if (!document.getElementById('mt-xcx-css')) {
    const st = document.createElement('style');
    st.id = 'mt-xcx-css';
    st.textContent = '.mt-stats{display:flex;margin:0 16px 4px;gap:6px}.mt-stats button{flex:1;display:flex;flex-direction:column;align-items:flex-start;padding:6px 8px;border:0;border-radius:12px;background:transparent;color:inherit;text-align:left;cursor:pointer}.mt-stats button b{font:900 28px var(--sysd);font-style:italic}.mt-stats button span{font-size:13px;color:var(--ink3,#919191)}.mt-stats button.on{background:#2C2C2E}.mt-stats button.on span{color:var(--ink,#fff)}.mt-seg{display:flex;margin:18px 16px 0;padding:3px;border-radius:12px;background:#1C1C1E}.mt-seg button{flex:1;height:38px;border:0;border-radius:8px;background:transparent;color:#8E8E93;font:600 15px var(--sys);cursor:pointer}.mt-seg button.on{background:#48484A;color:#fff}.mt-err{display:block;width:calc(100% - 32px);margin:16px;padding:14px;border:0;border-radius:12px;background:rgba(248,113,113,.14);color:#F87171;font-size:13px;text-align:center;cursor:pointer}.mt-state{padding:28px 20px;text-align:center;font-size:12px;color:var(--ink2)}.mt-empty{display:flex;flex-direction:column;align-items:center;padding:32px 32px 0;text-align:center}.mt-empty b{font:700 19px var(--sysd)}.mt-empty .btn{margin-top:18px;width:auto;padding:0 22px}';
    document.head.appendChild(st);
  }
  P.page({
    id: 'my-teams', title: '我的队伍', area: '队伍', route: '/subpackageRoam/my-teams/index',
    states: ['normal', 'open', 'nearby', 'empty', 'rows', 'loading', 'error', 'signed-out', 'nearby-loading', 'nearby-error', 'nearby-empty', 'nearby-rows', 'session-empty', 'rows-ok', 'rows-wait', 'rows-lead', 'rows-bad', 'recruit', 'recruit-loading', 'recruit-error', 'recruit-empty', 'recruit-guest'],
    refs: { normal: 'xcx/subpackageRoam-my-teams__normal', open: 'xcx/subpackageRoam-my-teams__open', error: 'xcx/subpackageRoam-my-teams__error__sim', 'signed-out': 'xcx/subpackageRoam-my-teams__guest__sim' },
    nav: { title: '', right: ['<button class="glass-btn" data-push="team-join" data-pstate="code-entry" aria-label="输入加入码">加入码</button>', `<button class="glass-btn" data-push="roam-nearby" aria-label="打开地图找队伍">${P.icon('map', 16)}地图</button>`] },
    render: ({ state, params }) => {
      // topic-detail「查看本场全部队伍 ›」pushes {tab:'recruit'} → the second tab is 本场招募 (MP lobby mode)
      const lobby = (params && params.tab === 'recruit') || state.startsWith('recruit');
      if (lobby && state === 'normal') state = 'recruit';
      const recruitTab = state.startsWith('recruit');
      const nearbyTab = recruitTab || state === 'open' || state.startsWith('nearby') || state === 'session-empty';
      const guest = state === 'signed-out';
      const fk = { 'rows-ok': 'ok', 'rows-wait': 'wait', 'rows-lead': 'lead', 'rows-bad': 'bad' }[state] || '';
      const showRows = state === 'rows' || !!fk;
      const groups = showRows ? MT.groups.filter((g) => g[2].length && (!fk || g[0] === fk)) : [];
      const count = (k) => (MT.groups.find((g) => g[0] === k) || [0, 0, []])[2].length;
      const stats = [['已通过', count('ok')], ['审核中', count('wait')], ['带队', count('lead')], ['未通过', count('bad')]];
      let html = `<div class="clubs-b-pt" style="font-weight:800">我的队伍</div>`;
      // 12-19 v4: the four counts are tabs — tap one to show only that group, tap it again for all
      const sk = ['ok', 'wait', 'lead', 'bad'];
      if (showRows && stats.some((s) => s[1])) html += `<div class="mt-stats" role="tablist" aria-label="${L('按状态看队伍', 'Teams by status')}">${stats.map(([k, v], i) => `<button role="tab" aria-selected="${fk === sk[i]}" class="${fk === sk[i] ? 'on' : ''}"${B.cb('mtTab', fk === sk[i] ? 'rows' : 'rows-' + sk[i])}><b>${v}</b><span>${k}</span></button>`).join('')}</div>`;
      const openCount = state === 'nearby-rows' ? MT.nearby.length : state === 'recruit' || state === 'recruit-guest' ? MT.lobby.length : 0;
      html += `<div class="mt-seg" role="tablist"><button class="${nearbyTab ? '' : 'on'}" role="tab" aria-selected="${!nearbyTab}"${B.cb('mtTab', lobby ? 'rows' : 'normal')}>我的</button><button class="${nearbyTab ? 'on' : ''}" role="tab" aria-selected="${nearbyTab}"${B.cb('mtTab', lobby ? 'recruit' : 'open')}>${lobby ? '本场招募' : '附近招募'}${openCount ? ' · ' + openCount : ''}</button></div>`;
      if (!nearbyTab) {
        if (guest) html += `<div class="mt-empty" style="gap:16px;padding-top:48px">${I('lock', 22)}<b>登录后查看</b><button class="btn primary" data-push="login">登录</button></div>`;
        else if (state === 'loading') html += ui.skeleton('list');
        else if (state === 'error') html += `<button class="mt-err" data-busy data-busy-then='{"state":"normal"}' aria-label="队伍获取失败，轻点重试">队伍获取失败 · 轻点重试</button>`;
        else if (!groups.length) html += `<div class="mt-empty"><b>还没有队伍</b><button class="btn primary" data-push="roam-nearby">去地图找队伍</button></div>`;
        else html += groups.map(([k, t, rows]) => `<div class="clubs-b-sec"><span>${t}</span></div><div>${rows.map((r, i) => card(r, k, i)).join('')}</div>`).join('').replace(/<div><div class="clubs-b-card/g, '<div style="margin:0"><div class="clubs-b-card');
      } else if (recruitTab) {
        html += `<div class="clubs-b-sec"><span>${L(MT.scope[0], MT.scope[1])}</span></div>`;
        if (state === 'recruit-loading') html += '<div class="mt-state" role="status">正在加载…</div>';
        else if (state === 'recruit-error') html += `<button class="mt-err" data-busy data-busy-then='{"state":"recruit"}' aria-label="加载失败，轻点重试">加载失败 · 轻点重试</button>`;
        else if (state === 'recruit-empty') html += '<div class="mt-state">本场暂无招募中的队伍</div>';
        else {
          const rows = MT.lobby.map((r) => (guest || state === 'recruit-guest') && r.joined ? Object.assign({}, r, { joined: false }) : r);
          html += `<div style="margin-top:4px">${rows.map((r, i) => { const badge = r.joined ? '已加入' : r.applied ? '已申请' : '可申请'; return `<div class="clubs-b-card clubs-b-ins" style="padding:14px 16px;margin-bottom:12px;cursor:pointer;animation-delay:${i * 60}ms"${B.cb('mtLobby', r.id)} role="button" aria-label="${esc(r.name)}，${badge}"><div class="row" style="gap:12px">${faces(Number(r.members.match(/(\d)\//)[1]))}<div style="flex:1;min-width:0"><b style="font:700 15px var(--sysd)">${esc(r.name)}</b><div class="small faint">${esc(r.sub)} · ${L(r.start + ' 出发', 'starts ' + r.start)}</div></div><span class="clubs-b-badge ${r.joined ? 'ok' : r.applied ? 'warn' : ''}">${badge}</span></div><div class="between" style="margin-top:12px"><span class="small faint">${esc(r.members)}</span><span class="small" style="color:var(--link)">${r.joined ? '进入队伍' : r.applied ? '申请审核中' : '申请加入'}</span></div></div>`; }).join('')}</div>
            <p class="td-note" style="margin-top:2px">${L('满员的队伍不列出。申请后队长同意才算加入。', 'Full teams are not listed. You join once the leader accepts.')}</p>`;
        }
      } else if (state === 'nearby-loading') html += '<div class="mt-state" role="status">正在找附近的队伍…</div>';
      else if (state === 'nearby-error') html += `<button class="mt-err" data-dialog='${esc(JSON.stringify({ title: '允许城瘾使用你的位置？', msg: '用于查找附近招募中的队伍', ok: '允许', then: { state: 'open' } }))}' aria-label="需要定位才能看附近的队伍，轻点重试">需要定位才能看附近的队伍 · 轻点重试</button>`;
      else if (state === 'session-empty') html += '<div class="mt-state">本场暂无招募中的队伍</div>';
      else if (state === 'nearby-rows') html += `<div style="margin-top:14px">${MT.nearby.map((r, i) => `<div class="clubs-b-card clubs-b-ins" style="padding:14px 16px;margin-bottom:12px;cursor:pointer;animation-delay:${i * 60}ms"${B.cb('mtApply', r.id)} role="button" aria-label="${esc(r.name)}，${esc(r.badge)}"><div class="row" style="gap:12px">${faces(2)}<div style="flex:1"><b style="font:700 15px var(--sysd)">${esc(r.name)}</b><div class="small faint">${esc(r.sub)}</div></div><span class="clubs-b-badge ${r.badge === '已申请' ? 'warn' : ''}">${esc(r.badge)}</span></div><div class="between" style="margin-top:12px"><span class="small faint">${esc(r.members)}</span><button class="link small" data-push="roam-nearby" aria-label="在地图上看">在地图上看</button></div></div>`).join('')}</div>`;
      else html += '<div class="mt-state">附近暂时没有在招募的队伍</div>';
      return html + '<div class="spacer"></div>';
    },
  });
  B.fn.mtTab = (s) => { if (B.top().state === s) return; setTimeout(() => B.rr(s), 260); };
  B.fn.mtOpen = ([act, id, gi]) => {
    if (act === 'nearby') { P.nav.push('roam-map'); return; }
    P.nav.push('team-detail', { teamId: id }, gi === 'lead' ? 'normal' : act === 'withdraw' ? 'visitor' : 'member');
  };
  B.fn.mtAct = ([act, id]) => {
    if (act === 'enter') { P.nav.push('team-detail', { teamId: id }, id === 31 ? 'normal' : 'member'); return; }
    if (act === 'nearby') { B.rr('nearby'); return; }
    P.openDialog({ title: '撤回申请？', msg: '撤回后可以重新申请。', ok: '撤回', cancel: '不撤回', danger: true, then: { toast: '已撤回申请' } });
    const okBtn = document.querySelector('#dialog .rv-btn.pri, #dialog .btn.danger');
    if (okBtn) okBtn.addEventListener('click', () => { const g = MT.groups.find((x) => x[0] === 'wait'); g[2] = g[2].filter((r) => r.id !== id); setTimeout(() => B.rr(), 350); }, { once: true });
  };
  B.fn.mtLobby = (id) => {
    const r = MT.lobby.find((x) => x.id === id); if (!r) return;
    const st = B.top().state;
    if (r.joined && st !== 'recruit-guest') { P.nav.push('team-detail', { teamId: id }, 'normal'); return; }
    if (st === 'recruit-guest') { P.nav.push('login'); return; } // MP: ensureLoginFor('team') before applying
    if (r.applied) { P.toast('申请审核中'); return; }
    P.openDialog({ title: '申请加入这支队伍？', msg: '队长同意后会通知你。', ok: '申请', then: { toast: '已申请 · 队长同意后会通知你' } });
    const okBtn = document.querySelector('#dialog .rv-btn.pri, #dialog .btn.primary');
    if (okBtn) okBtn.addEventListener('click', () => { r.applied = true; setTimeout(() => B.rr(), 350); }, { once: true });
  };
  B.fn.mtApply = (id, el, e) => {
    if (e.target.closest('[data-push]')) return;
    const r = MT.nearby.find((x) => x.id === id); if (!r) return;
    if (r.badge === '已申请') { P.toast('申请审核中'); return; }
    P.openDialog({ title: '申请加入这支队伍？', msg: '队长同意后会通知你。', ok: '申请', then: { toast: '已申请 · 队长同意后会通知你' } });
    const okBtn = document.querySelector('#dialog .rv-btn.pri, #dialog .btn.primary');
    if (okBtn) okBtn.addEventListener('click', () => { r.badge = '已申请'; setTimeout(() => B.rr(), 350); }, { once: true });
  };

  (function () { const st = document.createElement('style'); st.textContent = `
.tdx-seats{margin-top:16px;padding:20px 16px 16px}
.tdx-row{display:grid;grid-template-columns:repeat(4,1fr);gap:8px}
.tdx-seat{display:flex;flex-direction:column;align-items:center;gap:6px;border:0;background:none;color:var(--ink);font:inherit;cursor:pointer;padding:0;min-width:0}
.tdx-seat img,.tdx-open{width:52px;height:52px;border-radius:50%;object-fit:cover}
.tdx-open{display:grid;place-items:center;border:1.5px dashed rgba(255,255,255,.3);color:var(--ink3);box-sizing:border-box}
.tdx-seat b{font:600 14px var(--sys);max-width:100%;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.tdx-seat small{font-size:12px;color:var(--ink3);line-height:1}
.tdx-seat:first-child small{color:#FFD60A}
.tdx-c7.c7-stats{margin:20px 0 0;padding-top:16px;box-shadow:inset 0 .5px 0 rgba(255,255,255,.1)}
.tdx-c7 .c7-sv{font-size:26px}
.tdx-stats{display:grid;grid-template-columns:repeat(3,1fr);margin-top:20px;padding-top:16px;box-shadow:inset 0 .5px 0 rgba(255,255,255,.1)}
.tdx-stats div{display:flex;flex-direction:column;gap:2px}
.tdx-stats b{font:700 22px var(--sysd);font-variant-numeric:tabular-nums}
.tdx-stats span{font-size:13px;color:var(--ink3)}
.tdx-cap{display:flex;align-items:center;gap:6px;margin:14px 0 0;font-size:13px;color:var(--ink3)}
`; document.head.appendChild(st); })();
})(window.Proto);
