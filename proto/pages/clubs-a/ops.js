/* clubs-a: owner/admin tools reached from 俱乐部详情 › 设置 — 报名名册, 入会申请, 角色与权限, 团核销码, 俱乐部勋章, 群发通知 —
   plus the 我的 / 附近 club list from /pages/talent/list (club-mine). Copy is verbatim from the mini-program wxml/js. */
(function (P) {
  'use strict';
  const A = P.clubsA;
  const { ui, esc } = P;
  const I = P.icon;
  const at = ui.attrs;
  const chev = () => I('chev', 14).replace('<svg', '<svg class="chev"');
  const box = (icon, title, sub, btns) => `<div class="state-box"><span class="ico">${I(icon, 26)}</span><b>${esc(title)}</b>${sub ? `<p>${esc(sub)}</p>` : ''}${btns || ''}</div>`;

  /* =============================== 报名名册 =============================== */
  const TEAMS = [
    { id: 't1', name: '外滩夜行档案', date: '2026-08-09', signups: 6, img: A.img('d_frametu.jpg'), summary: '已支付 6 人 · 可退款 4 人 · 截止 08-09 18:00',
      money: [['08-09 19:00 场', '¥408.00', '¥68.00', '¥340.00', false], ['08-10 20:00 场', '¥0.00', '¥0.00', '¥0.00', true]],
      tickets: [{ name: '单人票', n: '5 / 20', regs: [['阿柚', true], ['Kiki', true], ['夜猫子', false], ['小满', false], ['城瘾玩家', false]] }, { name: '成员票', n: '1 / 4', regs: [['老周', true]] }, { name: '早鸟票', n: '0 人', regs: [] }] },
    { id: 't2', name: '寻宝猎人 · 豫园篇', date: '2026-12-14', signups: 12, img: 'assets/treasure-hunter.jpg', summary: '已支付 12 人 · 可退款 12 人', money: [['12-14 14:00 场', '¥1,056.00', '¥0.00', '¥1,056.00', false]], tickets: [] },
  ];
  function teamCard(t, i) {
    return `<div class="clubs-a-team" data-team="${i}" style="animation-delay:${i * 70}ms"><div class="hd" data-ca="team" role="button" aria-expanded="false" aria-label="展开 ${esc(t.name)} 报名详情"><img src="${t.img}" alt=""><div class="mn"><b>${esc(t.name)}</b><span>${t.date} · 已报名 ${t.signups} 人</span></div>${I('chev', 16)}</div><div class="bd" hidden></div></div>`;
  }
  function teamBody(t, fail) {
    if (fail) return `<div class="clubs-a-ierr" style="margin:0 0 8px">${I('warn', 16)}<div><b>报名详情加载失败</b></div><button class="link" data-ca="team-retry">重试</button></div>`;
    return `<div class="small muted" style="margin-bottom:10px">${t.summary}</div>
      ${t.money.map(([l, p, r, n, x]) => `<div class="clubs-a-money"><b>${l}</b>${x ? ' <span class="chip">已取消</span>' : ''}<div class="nums"><span>实收 ${p}</span><span>已退 ${r}</span><span class="net">实收减退款 ${n}</span></div></div>`).join('')}
      ${t.tickets.length ? t.tickets.map((k) => `<div class="clubs-a-ticket"><div class="top"><span>${k.name}</span><span class="muted">${k.n}</span></div>${k.regs.length ? k.regs.map(([n, ok], j) => `<div class="clubs-a-reg"><div class="l" ${at({ push: 'club-checkin', params: { registrationId: String(j + 1) } })} aria-label="查看 ${n} 的报名与退款"><img class="avatar" src="${(A.members.find((m) => m.name === n) || A.members[5]).avatar}" width="30" height="30" alt="">${n}</div><span class="ck${ok ? ' done' : ''}" ${at({ push: 'club-checkin', params: { registrationId: String(j + 1) }, pstate: ok ? 'normal' : 'pending' })} role="button" aria-label="查看 ${n} 的核销详情">${ok ? '已核销' : '待核销'}</span></div>`).join('') : '<div class="faint small" style="padding:6px 0">还没有人报名</div>'}</div>`).join('') : '<div class="faint small" style="text-align:center;padding:10px 0">该团暂无票种</div>'}`;
  }
  P.page({
    id: 'club-enroll', title: '报名名册', area: '俱乐部', route: '/pages/club/enroll/index',
    states: ['normal', 'loading', 'empty', 'no-permission', 'error', 'offline', 'refreshing', 'stale'],
    refs: { normal: 'C48-club-enroll-content', empty: 'C49-club-enroll-empty', 'no-permission': 'C50-club-enroll-noperm' },
    nav: { title: '', right: [{ icon: 'search', label: '搜索报名人', on: { sheet: 'clubs-a-enroll-search' } }] },
    render: ({ state, params }) => {
      const cl = A.club(params);
      const head = A.pageTitle('报名名册');
      if (state === 'loading') return head + ui.skeleton('list');
      if (state === 'no-permission') return head + box('lock', '没有权限查看报名名册', '仅主理人或管理员可查看报名名册', '<button class="btn primary" data-back>返回</button>');
      if (state === 'error') return head + ui.error({ title: '报名名册加载失败', label: '重新加载' });
      if (state === 'offline') return head + ui.error({ icon: 'wifioff', title: '网络连接失败', label: '重新加载' });
      if (state === 'empty') return head + box('flag', '还没有城市定向团', cl.name, '<button class="btn primary" data-back>返回</button>');
      return `${head}<div class="clubs-a-sub" style="margin-top:-6px">${esc(cl.name)} · ${TEAMS.length} 个团</div>
        ${state === 'refreshing' ? `<div class="clubs-a-pill" data-refreshing><span class="btn busy" style="background:none;color:var(--ink2);height:16px;width:16px"></span>正在更新报名名册…</div>` : ''}
        ${state === 'stale' ? `<div data-stale>${A.inlineErr('报名名册暂未更新', '显示的是 3 分钟前的名册', '重试更新', 'data-ca="stale-retry"')}</div>` : ''}
        ${TEAMS.map(teamCard).join('')}`;
    },
    bind: (root, ctx) => {
      if (ctx.state === 'refreshing') setTimeout(() => { const r = root.querySelector('[data-refreshing]'); if (r) r.remove(); }, 1600);
      let failOnce = true;
      A.mount(root, null, {}, () => '', {
        team: (el) => {
          const card = el.closest('.clubs-a-team'); const bd = card.querySelector('.bd'); const t = TEAMS[+card.dataset.team];
          const open = !card.classList.contains('open'); card.classList.toggle('open', open); el.setAttribute('aria-expanded', String(open)); bd.hidden = !open;
          if (open) { bd.innerHTML = '<div class="sk" style="height:60px;margin-bottom:8px"></div><div class="sk" style="height:60px"></div>'; setTimeout(() => { const f = t.id === 't2' && failOnce; if (f) failOnce = false; bd.innerHTML = teamBody(t, f); }, 600); }
        },
        'team-retry': (el) => { const card = el.closest('.clubs-a-team'); const bd = card.querySelector('.bd'); bd.innerHTML = '<div class="sk" style="height:60px"></div>'; setTimeout(() => { bd.innerHTML = teamBody(TEAMS[+card.dataset.team], false); }, 600); },
        'stale-retry': (el) => A.busy(el, 800, () => { root.querySelector('[data-stale]').remove(); P.toast('名册已更新'); }),
      });
    },
  });
  P.sheets['clubs-a-enroll-search'] = () => `<h4>搜索报名人</h4><div class="searchf" style="margin-bottom:12px">${I('search', 15)}<input placeholder="昵称或手机号后四位" aria-label="搜索报名人" autofocus></div><div class="group">${['阿柚', 'Kiki', '夜猫子'].map((n, i) => `<div class="cell" ${at({ push: 'club-checkin', params: { registrationId: String(i + 1) } })}><div class="tx"><b>${n}</b><span>外滩夜行档案 · 单人票</span></div>${chev()}</div>`).join('')}</div><div style="height:12px"></div>`;

  /* =============================== 入会申请 =============================== */
  const REQS = [
    { id: 'r1', name: 'Mia', avatar: 'assets/shanghai-slice.jpg', time: '12月10日 21:04', msg: '朋友推荐来的，想跟一次夜行' },
    { id: 'r2', name: '北风', avatar: 'assets/heat-escape.jpg', time: '12月9日 18:30', msg: '高校社团负责人，想带社员来体验一次。' },
    { id: 'r3', name: '城瘾玩家', avatar: A.img('d_profile.jpg'), time: '12月8日 09:12', msg: '' },
  ];
  P.page({
    id: 'club-join-requests', title: '入会申请', area: '俱乐部', route: '/pages/club/join-requests/index',
    states: ['normal', 'empty', 'loading', 'error', 'offline', 'stale', 'action-failed', 'no-permission'],
    
    nav: { title: '' },
    render: ({ state }) => {
      const head = A.pageTitle('入会申请');
      if (state === 'loading') return head + ui.skeleton('list');
      if (state === 'error') return head + ui.error({ title: '入会申请加载失败', detail: '服务暂时不可用', label: '重新加载' });
      if (state === 'offline') return head + ui.error({ icon: 'wifioff', title: '网络连接失败', detail: '检查网络后重试', label: '重新加载' });
      if (state === 'no-permission') return head + ui.noPermission({ title: '当前身份不能审核入会', detail: '仅主理人或被委派的运营可以处理入会申请', action: { label: '返回', on: { back: '' } } });
      const empty = box('people', '暂无待审申请', '', '<button class="btn secondary" data-back>返回</button>');
      if (state === 'empty') return head + empty;
      return `${head}<div class="clubs-a-sub" style="margin-top:-6px" data-count>${REQS.length} 条待处理</div>
        ${state === 'stale' ? `<div data-stale>${A.inlineErr('入会申请暂未更新', '显示的是上次读取的申请', '重试', 'data-ca="stale-retry"')}</div>` : ''}
        <div data-list>${REQS.map((r, i) => `<div class="clubs-a-req-card clubs-a-insert" data-req="${r.id}" style="animation-delay:${i * 60}ms"><div class="row"><img class="avatar" src="${r.avatar}" width="46" height="46" alt="" ${at({ push: 'friend-profile', params: { name: r.name } })} style="cursor:pointer"><div style="flex:1;min-width:0" ${at({ push: 'friend-profile', params: { name: r.name } })}><b>${esc(r.name)}</b><div class="tiny faint">申请于 ${r.time}</div></div>
          <button class="clubs-a-mini" data-ca="reject" aria-label="拒绝 ${esc(r.name)} 的入会申请">拒绝</button><button class="clubs-a-mini pri" data-ca="approve" aria-label="通过 ${esc(r.name)} 的入会申请">通过</button></div>${r.msg ? `<span class="msg">${esc(r.msg)}</span>` : ''}<div data-aerr></div></div>`).join('')}</div><div data-empty hidden>${empty}</div>`;
    },
    bind: (root, ctx) => {
      let failNext = ctx.state === 'action-failed';
      const left = () => root.querySelectorAll('[data-req]:not(.clubs-a-leaving)').length;
      const act = (el, kind, reason) => {
        const card = el.closest('[data-req]'); const btns = root.querySelectorAll('[data-req] .clubs-a-mini');
        btns.forEach((b) => b.classList.add('busy')); el.textContent = kind === 'approve' ? '正在通过…' : '正在拒绝…';
        setTimeout(() => {
          btns.forEach((b) => b.classList.remove('busy'));
          if (failNext) { failNext = false; el.textContent = kind === 'approve' ? '通过' : '拒绝'; card.querySelector('[data-aerr]').innerHTML = `<div style="margin-top:10px">${A.inlineErr('这次处理没有完成', '网络异常，请重试', '重试', `data-ca="${kind}-retry"`)}</div>`; card.dataset.retryReason = reason || ''; return; }
          card.classList.add('clubs-a-leaving'); P.toast(kind === 'approve' ? '已通过，对方会收到入会通知' : '已拒绝');
          setTimeout(() => { card.remove(); const n = left(); const c = root.querySelector('[data-count]'); if (c) c.textContent = n + ' 条待处理'; if (!n) { root.querySelector('[data-empty]').hidden = false; if (c) c.hidden = true; } }, 420);
        }, 800);
      };
      A.mount(root, null, {}, () => '', {
        approve: (el) => act(el, 'approve'),
        reject: (el) => A.openSheet(`<h4>拒绝入会申请</h4><div class="group">${['本月名额已满', '暂不接收新成员', '申请说明不清楚'].map((t) => `<div class="cell" data-cas="r" data-t="${t}"><div class="tx"><b>${t}</b></div>${chev()}</div>`).join('')}</div><div class="field" style="margin-top:12px"><input data-casf="rr" placeholder="或者写一句原因（选填）" maxlength="40"></div><div class="pad"><button class="btn danger" data-cas="r" data-t="">拒绝</button></div>`, {
          r: (b) => { const v = b.dataset.t || (document.querySelector('[data-casf="rr"]') || {}).value || ''; P.closeOverlays(); act(el, 'reject', v); },
        }),
        'approve-retry': (el) => { const card = el.closest('[data-req]'); card.querySelector('[data-aerr]').innerHTML = ''; act(card.querySelector('[data-ca="approve"]'), 'approve'); },
        'reject-retry': (el) => { const card = el.closest('[data-req]'); card.querySelector('[data-aerr]').innerHTML = ''; act(card.querySelector('[data-ca="reject"]'), 'reject', card.dataset.retryReason); },
        'stale-retry': (el) => A.busy(el, 800, () => { root.querySelector('[data-stale]').remove(); P.toast('已更新'); }),
      });
    },
  });

  /* =============================== 角色与权限 ===============================
     pages/club/roles: theme-merchant. 当前委派, then 分配固定角色. */
  const rpx = (r) => Math.round(r * 402 / 750);
  const rlCss = document.createElement('style');
  rlCss.textContent = `
.screen[data-page="club-roles"]{background:#F3F4F4;color:#000}
.screen[data-page="club-roles"]>.amb{display:none}
.screen[data-page="club-roles"]>.nav{color:#000;background:#F3F4F4}
.screen[data-page="club-roles"]>.nav .glass-btn{color:#000!important;background:transparent!important;border:0!important;box-shadow:none!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important}
.screen[data-page="club-roles"]>.nav::before,.screen[data-page="club-roles"].scrolled>.nav::before{background:#F3F4F4!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important;-webkit-mask-image:none!important;mask-image:none!important;bottom:0!important}
.screen[data-page="club-roles"].scrolled>.nav::after{display:none!important}
.phone:has(#stack>.screen:last-child[data-page="club-roles"]) .status{color:#000}
.screen[data-page="club-roles"] .lt{margin:${rpx(48)}px ${rpx(32)}px ${rpx(16)}px;color:#000;font:${rpx(58)}px/1.22 var(--sysd);font-weight:800;letter-spacing:0}
.screen[data-page="club-roles"] .subtitle{margin:-${rpx(8)}px ${rpx(32)}px ${rpx(16)}px;color:#404040;font-size:${rpx(28)}px}
.screen[data-page="club-roles"] .rl-sec{margin:${rpx(40)}px ${rpx(32)}px 0}
.screen[data-page="club-roles"] .rl-sec:first-of-type{margin-top:0}
.screen[data-page="club-roles"] .rl-sec>b{display:block;font-size:${rpx(28)}px;font-weight:700}
.screen[data-page="club-roles"] .rl-card{margin-top:${rpx(32)}px;padding:0 ${rpx(28)}px;border-radius:${rpx(32)}px;background:#fff}
.screen[data-page="club-roles"] .rl-row{display:flex;align-items:center;gap:${rpx(20)}px;padding:${rpx(26)}px 0}
.screen[data-page="club-roles"] .rl-row+.rl-row{border-top:1px solid #E8E8E8}
.screen[data-page="club-roles"] .rl-tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:${rpx(8)}px}
.screen[data-page="club-roles"] .rl-row>b,.screen[data-page="club-roles"] .rl-tx b{font-size:${rpx(28)}px;font-weight:400;overflow:hidden;white-space:nowrap;text-overflow:ellipsis}
.screen[data-page="club-roles"] .rl-tx span{font-size:${rpx(22)}px;line-height:1.5;color:#6B6B6B}
.screen[data-page="club-roles"] .rl-val{flex:none;font-size:${rpx(24)}px;color:#000}
.screen[data-page="club-roles"] .rl-pick{flex:none;margin-left:auto;font-size:${rpx(24)}px;color:#404040}
.screen[data-page="club-roles"] .rl-chev{flex:none;margin-left:${rpx(8)}px;color:#404040}
.screen[data-page="club-roles"] .rl-revoke{border:0;background:transparent;padding:0;color:#D0323B;font:inherit;cursor:pointer}
.screen[data-page="club-roles"] .rl-cta{margin-top:${rpx(32)}px}
.screen[data-page="club-roles"] .rl-cta .rl-off{opacity:.45}
.screen[data-page="club-roles"] .btn.primary{background:#000;color:#fff}
.screen[data-page="club-roles"] .rl-sk{padding:${rpx(24)}px ${rpx(32)}px}
.screen[data-page="club-roles"] .rl-sk i{display:block;height:${rpx(28)}px;margin:${rpx(28)}px 0;border-radius:${rpx(16)}px;background:#ECEFF3}
.screen[data-page="club-roles"] .state-box,.screen[data-page="club-roles"] .state-box b{color:#000}
.screen[data-page="club-roles"] .state-box p{color:#404040}
.screen[data-page="club-roles"] .rl-row[data-phone]{display:none}
.screen[data-page="club-roles"] .rl-row[data-phone].on{display:flex}
`;
  document.head.appendChild(rlCss);
  const ROLES_CLUB = [['CLUB_CO_OWNER', '联合主理人', '可维护俱乐部资料、成员与活动；不能分配角色'], ['CLUB_OPERATOR', '俱乐部运营', '可管理内容、入会审核与成员通知；活动与现场权限按场次单独委派']];
  const ROLES_EVENT = [['EVENT_LEAD', '活动领队', '仅负责当前场次的现场执行与核销'], ['EVENT_CHECKIN', '活动核销员', '仅负责当前场次核销，不获得成员或财务权限']];
  const roleSummary = (name) => { const row = ROLES_CLUB.concat(ROLES_EVENT).find((r) => r[1] === name); return row ? row[2] : ''; };
  P.page({
    id: 'club-roles', title: '角色与权限', area: '俱乐部', route: '/pages/club/roles/index',
    states: ['normal', 'event-scope', 'empty', 'loading', 'error', 'network-error', 'no-permission', 'missing'],
    nav: { title: '', left: `<button class="glass-btn plain" aria-label="返回" data-back>${P.icon('back', 21)}</button>` },
    large: false,
    render: ({ state }) => {
      const ev = state === 'event-scope';
      const head = A.pageTitle('角色与权限', ev ? '外滩夜行档案 · 12月12日 19:30 场' : '');
      if (state === 'loading') return head + `<div class="rl-sk" role="status" aria-label="正在加载">${'<i></i>'.repeat(4)}</div>`;
      if (state === 'missing') return head + ui.empty({ icon: 'info', title: '链接已失效', action: { label: '返回', on: { back: '' } } });
      if (state === 'no-permission') return head + ui.empty({ icon: 'lock', title: '当前身份不能管理角色', action: { label: '返回', on: { back: '' } } });
      if (state === 'network-error') return head + ui.error({ icon: 'wifioff', title: '网络连接失败', detail: '网络没有连上', label: '重新加载' });
      if (state === 'error') return head + ui.error({ title: '角色管理暂时不可用', detail: '角色权限暂时不可用', label: '重新加载' });
      if (state === 'empty') return head + ui.empty({ icon: 'people', title: '暂无成员' });
      const assigned = ev ? [['Kiki', '活动领队', '']] : [['老周', '俱乐部运营', ''], ['小满', '联合主理人', ' · 至 12-31']];
      const pick = (title, key, label) => `<div class="rl-row" data-ca="${key}" role="button" tabindex="0" aria-label="${label}"><b>${title}</b><span class="rl-pick" data-sel="${key === 'pick-member' ? 'member' : 'role'}">未选择</span><span class="rl-chev">${I('chev', rpx(28))}</span></div>`;
      return `${head}<div class="rl-sec"><b>当前委派</b><div class="rl-card" data-assigned>
          <div class="rl-row"><div class="rl-tx"><b>阿柚</b></div><span class="rl-val">主理人</span></div>
          ${assigned.map(([n, r, exp]) => assignRow(n, r, false, exp)).join('')}</div></div>
        <div class="rl-sec"><b>分配固定角色</b><div class="rl-card">
          ${pick('选择成员', 'pick-member', '选择成员')}
          ${pick('角色', 'pick-role', '选择角色')}
          <div class="rl-row" data-phone data-on="0" data-ca="phone" role="switch" aria-checked="false" aria-label="可见客户手机号"><b>可见客户手机号</b><span class="rl-pick" data-sel="phone">否</span><span class="rl-chev">${I('chev', rpx(28))}</span></div>
        </div><div class="rl-cta"><button class="btn primary rl-off" data-ca="assign">分配</button></div></div>`;
    },
    bind: (root, ctx) => {
      const ev = ctx.state === 'event-scope';
      const roles = ev ? ROLES_EVENT : ROLES_CLUB;
      const sel = { member: '', role: '', code: '' };
      const set = (k, v) => { sel[k] = v; const e = root.querySelector(`[data-sel="${k}"]`); if (e) e.textContent = v || '未选择'; const btn = root.querySelector('[data-ca="assign"]'); if (btn) btn.classList.toggle('rl-off', !(sel.member && sel.role)); };
      const mark = (on) => on ? '已选' : '选择';
      A.mount(root, null, {}, () => '', {
        'pick-member': () => A.openSheet(`<h4>选择成员</h4><div class="group">${A.members.filter((m) => m.role !== 'owner').map((m) => `<div class="cell" data-cas="m" data-n="${esc(m.name)}" aria-label="选择成员 ${esc(m.name)}"><div class="tx"><b>${esc(m.name)}</b></div><span>${mark(sel.member === m.name)}</span></div>`).join('')}</div>`, {
          m: (b) => { set('member', b.dataset.n); P.closeOverlays(); },
        }),
        'pick-role': () => A.openSheet(`<h4>选择角色</h4><div class="group">${roles.map(([k, n, s]) => `<div class="cell" data-cas="r" data-k="${k}" data-n="${n}" aria-label="选择角色 ${n}"><div class="tx"><b>${n}</b><span style="white-space:normal">${s}</span></div><span>${mark(sel.role === n)}</span></div>`).join('')}</div>`, {
          r: (b) => {
            set('role', b.dataset.n); sel.code = b.dataset.k;
            const ph = root.querySelector('[data-phone]');
            ph.classList.toggle('on', b.dataset.k === 'EVENT_CHECKIN');
            ph.dataset.on = '0'; ph.setAttribute('aria-checked', 'false');
            ph.querySelector('[data-sel="phone"]').textContent = '否';
            P.closeOverlays();
          },
        }),
        phone: (el) => {
          const on = el.dataset.on !== '1';
          el.dataset.on = on ? '1' : '0';
          el.setAttribute('aria-checked', on ? 'true' : 'false');
          el.querySelector('[data-sel="phone"]').textContent = on ? '是' : '否';
        },
        assign: (el) => {
          if (!sel.member) { P.toast('先选择一位成员'); return; }
          if (!sel.role) { P.toast('先选择一个角色'); return; }
          A.busy(el, 800, () => {
            root.querySelector('[data-assigned]').insertAdjacentHTML('beforeend', assignRow(sel.member, sel.role, true, ''));
            P.toast('角色已分配');
            set('member', ''); set('role', ''); sel.code = '';
            const ph = root.querySelector('[data-phone]'); ph.classList.remove('on'); ph.dataset.on = '0';
          });
        },
        revoke: (el) => A.confirm({ title: '撤销「' + el.dataset.r + '」？', msg: '撤销后对方立即失去这个范围内的权限。', ok: '撤销角色', danger: true }, () => { const row = el.closest('.rl-row'); row.classList.add('clubs-a-leaving'); setTimeout(() => row.remove(), 400); P.toast('角色已撤销'); }),
      });
    },
  });
  function assignRow(n, r, fresh, exp) {
    return `<div class="rl-row${fresh ? ' clubs-a-insert' : ''}"><div class="rl-tx"><b>${esc(n)}</b><span>${esc(roleSummary(r))}${esc(exp || '')} · <button type="button" class="rl-revoke" data-ca="revoke" data-n="${esc(n)}" data-r="${esc(r)}" aria-label="撤销 ${esc(n)} 的 ${esc(r)}">撤销</button></span></div><span class="rl-val">${esc(r)}</span></div>`;
  }

  /* =============================== 团核销码 =============================== */
  const SESSIONS = [['s1', '08-09 外滩夜行 · 19:00 场'], ['s2', '08-10 外滩夜行 · 20:00 场']];
  P.page({
    id: 'club-group-code', title: '团核销码', area: '俱乐部', route: '/pages/club/group-code/index',
    states: ['normal', 'ready', 'loading', 'error', 'empty', 'invalid', 'no-permission'],
    refs: { normal: 'C51-club-groupcode' },
    nav: ({ state }) => ({ title: '', left: state === 'ready' || state === 'loading' || state === 'error' ? `<button class="glass-btn" data-back aria-label="关闭">${I('xmark', 19)}</button>` : undefined }),
    render: ({ state, params }) => {
      const manage = `<div class="group" style="margin-top:16px">${ui.cell({ title: '进入俱乐部管理', on: { push: 'club-detail', params: { id: (params && params.clubId) || 'c1' }, pstate: 'owner' } })}</div>`;
      if (state === 'normal') return `${A.pageTitle('选择场次')}<div class="group">${SESSIONS.map(([id, n]) => `<div class="cell" style="min-height:56px" data-ca="pick" data-n="${n}"><div class="tx"><b>${n}</b></div>${I('chev', 14)}</div>`).join('')}</div>`;
      if (state === 'empty') return `${A.pageTitle('选择场次')}${box('calendar', '暂无可带队的场次', '在俱乐部管理里发布主题、开一场后再来')}`;
      if (state === 'invalid') return `${A.pageTitle('团核销码')}${box('warn', '缺少路线或场次信息')}${manage}`;
      if (state === 'no-permission') return `${A.pageTitle('团核销码')}${box('lock', '当前身份不能出码', '', `<button class="btn primary" ${at({ push: 'club-detail', pstate: 'owner' })}>进入俱乐部管理</button>`)}`;
      const name = (params && params.name) || SESSIONS[0][1];
      const inner = state === 'loading' ? '<div class="sk" style="width:220px;height:220px;margin:14px auto;border-radius:16px"></div>'
        : state === 'error' ? `<div style="height:220px;display:grid;place-items:center"><div>${I('warn', 28)}<div style="margin:8px 0 12px">出码失败</div><button class="btn secondary small" data-state="ready">重试</button></div></div>`
          : `<div class="qr" data-qr>${A.qr(name + Date.now())}</div><div class="num" data-num>${String(100000 + Math.floor(Math.random() * 899999))}</div><div class="small muted" style="margin-top:8px" data-cd>30s 后自动刷新</div>`;
      return `${A.pageTitle('活动核验团码')}<div class="clubs-a-code clubs-a-rise"><b>${esc(name)} · 团核销码</b><div class="small muted" style="margin-top:4px">合作商家扫码登记</div>${inner}</div>
        ${state === 'ready' ? `<div class="row pad" style="gap:10px;margin-top:16px"><button class="btn secondary" data-ca="save">${I('down', 18)}保存到相册</button><button class="btn secondary" data-ca="refresh">刷新</button></div><div class="group-foot" style="text-align:center">有些玩法要把码打印出来贴在站点上，现场靠纸质码核销</div>` : ''}`;
    },
    bind: (root, ctx) => {
      let left = 30;
      const refresh = () => { const q = root.querySelector('[data-qr]'); if (!q) return; q.classList.add('fade'); setTimeout(() => { q.innerHTML = A.qr(Date.now()); root.querySelector('[data-num]').textContent = String(100000 + Math.floor(Math.random() * 899999)); q.classList.remove('fade'); }, 250); left = 30; };
      if (ctx.state === 'ready') A.interval(root, () => { left -= 1; if (left <= 0) refresh(); const cd = root.querySelector('[data-cd]'); if (cd) cd.textContent = left + 's 后自动刷新'; }, 1000);
      A.mount(root, null, {}, () => '', {
        pick: (el) => { P.nav.pop(); setTimeout(() => P.nav.push('club-group-code', { name: el.dataset.n }, 'ready'), 60); },
        save: (el) => A.confirm({ title: '保存到相册？', msg: '城瘾想把团核销码保存为图片', ok: '保存' }, () => P.toast('已保存到相册')),
        refresh,
      });
    },
  });

  /* =============================== 俱乐部勋章 =============================== */
  const BADGES = [{ n: '开荒元老', d: '俱乐部最早的 10 位成员', c: 8 }, { n: '夜行十次', d: '参加满 10 次外滩夜行', c: 3 }, { n: '最佳 NPC', d: '在活动里扮演 NPC 获得好评', c: 1 }];
  const badgeRow = (b, owner, fresh) => `<div class="clubs-a-badge${fresh ? ' clubs-a-insert' : ''}" data-badge="${esc(b.n)}"><span class="md">${I('medal', 22)}</span><div class="mn"><b>${esc(b.n)}</b><span>${esc(b.d || '')}${b.d ? ' · ' : ''}已颁发 <i data-c style="font-style:normal">${b.c}</i> 人</span></div>${owner ? `<button class="clubs-a-mini pri" data-ca="grant" data-n="${esc(b.n)}" aria-label="把 ${esc(b.n)} 颁给成员">颁发</button>` : ''}</div>`;
  P.page({
    id: 'club-badges', title: '俱乐部勋章', area: '俱乐部', route: '/pages/club/badges/index',
    states: ['normal', 'member', 'empty', 'loading', 'error', 'stale', 'create-unknown'],
    
    nav: { title: '' },
    render: ({ state, params }) => {
      const cl = A.club(params);
      const owner = state !== 'member';
      const head = A.pageTitle('俱乐部勋章', cl.name);
      if (state === 'loading') return head + ui.skeleton('list');
      if (state === 'error') return head + box('warn', '勋章列表没加载成功', '网络开小差了，请稍后重试', '<button class="btn primary" data-busy data-busy-then=\'{"state":"normal"}\'>重新加载</button><button class="btn secondary" data-back>返回</button>');
      const unknown = state === 'create-unknown';
      const create = owner ? `<div class="pad" style="margin-bottom:14px"><button class="btn secondary" data-ca="create"${unknown ? ' aria-disabled="true"' : ''}>${I('plus', 18)}创建勋章</button></div>` : '';
      if (state === 'empty') return head + create + `<div data-blist>${box('medal', '还没有俱乐部勋章', owner ? '创建一枚，颁给为俱乐部出力的成员' : '')}</div>`;
      const unknownBar = unknown ? `<div data-unknown>${A.inlineErr('创建结果未确认', '网络中断，结果未确认，正在刷新列表，确认前不能再次提交', '我已确认', 'data-ca="ack-unknown"')}</div>` : '';
      return `${head}${state === 'stale' ? `<div data-stale>${A.inlineErr('列表没刷新成功', '显示的是上次读取的勋章', '重试', 'data-ca="stale-retry"')}</div>` : ''}${unknownBar}${create}<div class="group-title" data-btitle style="margin-top:0">全部勋章 · ${BADGES.length} 枚</div><div class="group" data-blist>${BADGES.map((b) => badgeRow(b, owner)).join('')}</div>`;
    },
    bind: (root, ctx) => {
      let count = ctx.state === 'empty' ? 0 : BADGES.length;
      let failCreate = true;
      const createSheet = () => A.openSheet(`<h4>创建勋章</h4><div class="field" data-bfield><label>勋章名</label><input data-casf="bn" maxlength="12" placeholder="例如：开荒元老" aria-label="勋章名"><div class="hint"><span data-berr></span><span data-bc>0/12</span></div></div><div class="field"><label>说明（选填）</label><textarea data-casf="bd" maxlength="60" placeholder="这枚勋章颁给谁、为什么" aria-label="说明（选填）" style="min-height:80px"></textarea></div><div data-cerr></div><div class="pad"><button class="btn primary" data-cas="create">创建</button></div>`, {
        input: (t) => { if (t.dataset.casf === 'bn') { document.querySelector('[data-bc]').textContent = t.value.length + '/12'; document.querySelector('[data-bfield]').classList.remove('err'); document.querySelector('[data-berr]').textContent = ''; } },
        create: (b) => {
          const n = document.querySelector('[data-casf="bn"]').value.trim(); const d = document.querySelector('[data-casf="bd"]').value.trim();
          if (!n) { document.querySelector('[data-bfield]').classList.add('err'); document.querySelector('[data-berr]').textContent = '请填写勋章名'; return; }
          if (BADGES.some((x) => x.n === n)) { document.querySelector('[data-bfield]').classList.add('err'); document.querySelector('[data-berr]').textContent = '已有同名勋章'; return; }
          A.busy(b, 900, () => {
            if (failCreate && n.length > 6) { failCreate = false; document.querySelector('[data-cerr]').innerHTML = A.inlineErr('勋章没有创建', '名称超过 6 个字时服务端拒绝了一次，请再试', '', ''); return; }
            P.closeOverlays();
            const list = root.querySelector('[data-blist]');
            if (!count) { list.outerHTML = '<div class="group-title" data-btitle style="margin-top:0"></div><div class="group" data-blist></div>'; }
            count++; root.querySelector('[data-blist]').insertAdjacentHTML('afterbegin', badgeRow({ n, d, c: 0 }, true, true));
            root.querySelector('[data-btitle]').textContent = '全部勋章 · ' + count + ' 枚'; P.toast('勋章已创建');
          });
        },
      });
      A.mount(root, null, {}, () => '', {
        create: (el) => { if (el.getAttribute('aria-disabled') === 'true') { P.toast('先核对上次的创建结果'); return; } createSheet(); },
        'ack-unknown': () => { const u = root.querySelector('[data-unknown]'); if (u) u.remove(); const b = root.querySelector('[data-ca="create"]'); if (b) b.removeAttribute('aria-disabled'); },
        'stale-retry': (el) => A.busy(el, 800, () => { root.querySelector('[data-stale]').remove(); P.toast('已刷新'); }),
        grant: (el) => A.openSheet(`<h4>颁给谁？</h4><div class="small muted" style="margin:-6px 20px 12px;text-align:center">勋章：${esc(el.dataset.n)}</div><div class="group">${A.members.map((m) => `<div class="cell" data-cas="g" data-m="${esc(m.name)}" aria-label="颁给 ${esc(m.name)}"><img class="avatar" src="${m.avatar}" width="32" height="32" alt=""><div class="tx"><b>${esc(m.name)}</b><span>${m.role === 'owner' ? '主理人' : esc(m.join)}</span></div>${chev()}</div>`).join('')}</div><div style="height:12px"></div>`, {
          g: (b) => {
            const member = b.dataset.m; const badge = el.dataset.n;
            P.closeOverlays();
            setTimeout(() => A.confirm({ title: '把「' + badge + '」颁给 ' + member + '？', msg: '颁发后对方会拿到这枚俱乐部勋章。', ok: '颁发勋章' }, () => {
              const c = el.closest('.clubs-a-badge').querySelector('[data-c]'); c.textContent = String(+c.textContent + 1); P.toast('勋章已颁发');
            }), 320);
          },
        }, true),
      });
    },
  });

  /* =============================== 群发通知 =============================== */
  const nx = (r) => Math.round(r * 402 / 750);
  const ntCss = document.createElement('style');
  ntCss.textContent = `
.screen[data-page="club-notify"]{background:#F3F4F4;color:#000;padding-bottom:${nx(64)}px}
.screen[data-page="club-notify"]>.amb{display:none}
.screen[data-page="club-notify"]>.nav{color:#000;background:#F3F4F4}
.screen[data-page="club-notify"]>.nav .glass-btn{color:#000!important;background:transparent!important;border:0!important;box-shadow:none!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important}
.screen[data-page="club-notify"]>.nav::before,.screen[data-page="club-notify"].scrolled>.nav::before{background:#F3F4F4!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important;-webkit-mask-image:none!important;mask-image:none!important;bottom:0!important}
.screen[data-page="club-notify"].scrolled>.nav::after{display:none!important}
.phone:has(#stack>.screen:last-child[data-page="club-notify"]) .status{color:#000}
.screen[data-page="club-notify"] .lt{margin:${nx(48)}px ${nx(32)}px ${nx(16)}px;color:#000!important;font:${nx(58)}px/1.22 var(--sysd);font-weight:800;letter-spacing:0}
.screen[data-page="club-notify"] .nt-sec{margin:${nx(40)}px ${nx(32)}px 0}
.screen[data-page="club-notify"] .lt+.nt-sec{margin-top:0}
.screen[data-page="club-notify"] .nt-h{display:block;color:#000;font-size:${nx(28)}px;font-weight:700}
.screen[data-page="club-notify"] .nt-head{display:flex;align-items:baseline;justify-content:space-between;gap:${nx(20)}px}
.screen[data-page="club-notify"] .nt-card{margin-top:${nx(32)}px;padding:0 ${nx(28)}px;border-radius:${nx(32)}px;background:#fff}
.screen[data-page="club-notify"] .nt-form{padding:${nx(8)}px ${nx(28)}px ${nx(24)}px}
.screen[data-page="club-notify"] .nt-row{display:flex;align-items:center;gap:${nx(20)}px;padding:${nx(26)}px 0;background:transparent;border:0;width:100%;text-align:left;color:#000;font:inherit;cursor:pointer}
.screen[data-page="club-notify"] .nt-row+.nt-row{border-top:1px solid #E8E8E8}
.screen[data-page="club-notify"] .nt-row.off{opacity:.45;pointer-events:none}
.screen[data-page="club-notify"] .nt-tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:${nx(8)}px}
.screen[data-page="club-notify"] .nt-tx b{overflow:hidden;color:#000;font-size:${nx(28)}px;font-weight:400;text-overflow:ellipsis;white-space:nowrap}
.screen[data-page="club-notify"] .nt-tx span{color:#6B6B6B;font-size:${nx(22)}px;font-weight:400;line-height:1.5}
.screen[data-page="club-notify"] .nt-count{flex:none;margin-right:${nx(16)}px;color:#6B6B6B;font-size:${nx(22)}px;font-variant-numeric:tabular-nums}
.screen[data-page="club-notify"] .nt-pick{flex:none;color:#6B6B6B;font-size:${nx(24)}px;font-weight:400;white-space:nowrap}
.screen[data-page="club-notify"] .nt-row.on .nt-pick{color:#33363C;font-weight:700}
.screen[data-page="club-notify"] .nt-lab{display:block;margin:${nx(24)}px 0 ${nx(12)}px;color:#6B6B6B;font-size:${nx(24)}px;font-weight:600}
.screen[data-page="club-notify"] .nt-req{margin-left:${nx(8)}px;color:#D0323B}
.screen[data-page="club-notify"] .nt-in,.screen[data-page="club-notify"] .nt-ta{width:100%;box-sizing:border-box;padding:${nx(20)}px;border:1px solid #E8E8E8;border-radius:${nx(16)}px;background:#f8fafc!important;color:#000!important;font-size:${nx(28)}px;font-family:inherit}
.screen[data-page="club-notify"] .nt-in{height:${nx(84)}px}
.screen[data-page="club-notify"] .nt-ta{height:${nx(240)}px;line-height:1.55;resize:none}
.screen[data-page="club-notify"] .nt-in::placeholder,.screen[data-page="club-notify"] .nt-ta::placeholder{color:#6F6F6F}
.screen[data-page="club-notify"] .nt-ferr{margin-top:${nx(8)}px;color:#D0323B;font-size:${nx(22)}px;font-weight:400}
.screen[data-page="club-notify"] .nt-pcta{margin-top:${nx(24)}px}
.screen[data-page="club-notify"] .nt-prev{display:flex;align-items:center;gap:${nx(12)}px;margin-top:${nx(16)}px;padding:${nx(20)}px;border-radius:${nx(16)}px;background:#f8fafc}
.screen[data-page="club-notify"] .nt-prev>b{color:#33363C;font-size:${nx(32)}px;font-weight:900;font-variant-numeric:tabular-nums}
.screen[data-page="club-notify"] .nt-prev>span{flex:1;color:#6B6B6B;font-size:${nx(22)}px;line-height:1.45}
.screen[data-page="club-notify"] .nt-prev.err{justify-content:space-between}
.screen[data-page="club-notify"] .nt-inline{flex:1;display:flex;flex-wrap:wrap;align-items:center;gap:${nx(24)}px;min-height:${nx(88)}px;padding:${nx(16)}px ${nx(24)}px;box-sizing:border-box;border-radius:${nx(24)}px;background:rgba(37,99,235,.10);color:#000}
.screen[data-page="club-notify"] .nt-inline i{flex:none;width:${nx(48)}px;height:${nx(48)}px;display:flex;align-items:center;justify-content:center;color:#2563EB}
.screen[data-page="club-notify"] .nt-inline b{display:block;font-size:${nx(28)}px;font-weight:600}
.screen[data-page="club-notify"] .nt-inline span{display:block;margin-top:${nx(8)}px;color:#404040;font-size:${nx(22)}px;font-weight:400}
.screen[data-page="club-notify"] .nt-link{flex:none;border:0;background:transparent;color:#33363C;font-size:${nx(22)}px;font-weight:700;cursor:pointer}
.screen[data-page="club-notify"] .nt-val{flex:none;color:#6B6B6B;font-size:${nx(24)}px;font-variant-numeric:tabular-nums;white-space:nowrap}
.screen[data-page="club-notify"] .nt-val.pri{color:#000}
.screen[data-page="club-notify"] .nt-val.ok{color:#0B7A57}
.screen[data-page="club-notify"] .nt-val.bad{color:#D0323B}
.screen[data-page="club-notify"] .nt-retry{margin-top:${nx(24)}px}
.screen[data-page="club-notify"] .nt-send{margin:${nx(40)}px ${nx(32)}px 0}
.screen[data-page="club-notify"] .nt-btn{width:100%;min-height:${nx(88)}px;border:0;border-radius:${nx(24)}px;cursor:pointer}
.screen[data-page="club-notify"] .nt-btn.sec{background:#EEEEEE;color:#000;font-size:${nx(24)}px;font-weight:600}
.screen[data-page="club-notify"] .nt-btn.pri{background:#000;color:#fff;font-size:${nx(28)}px;font-weight:700}
.screen[data-page="club-notify"] .nt-btn.sm{font-size:${nx(24)}px}
.screen[data-page="club-notify"] .nt-sk{padding:${nx(24)}px ${nx(32)}px}
.screen[data-page="club-notify"] .nt-sk i{display:block;height:${nx(72)}px;margin-bottom:${nx(16)}px;border-radius:${nx(16)}px;background:#ECEFF3}
.screen[data-page="club-notify"] .state-box,.screen[data-page="club-notify"] .state-box b{color:#000}
.screen[data-page="club-notify"] .state-box p{color:#404040}
.screen[data-page="club-notify"] .btn.primary{background:#000;color:#fff}
`;
  document.head.appendChild(ntCss);
  const NT_AUD = [
    { v: 'ALL_MEMBERS', l: '全部成员', ev: false, n: 26 },
    { v: 'ADMINS', l: '管理员', ev: false, n: 2 },
    { v: 'REGISTERED', l: '本场已报名', ev: true, n: 6 },
    { v: 'WAITLIST', l: '本场候补', ev: true, n: 0 },
    { v: 'NO_SHOW', l: '本场未到场', ev: true, n: 1 },
    { v: 'INACTIVE', l: '近 90 天未活跃', ev: false, n: 9 },
  ];
  const NT_FILL = { title: '周五集合点改到老码头东门', content: '本周五 19:30 老码头东门集合，记得带充电宝和一件外套，江边风大。' };
  function ntMode(state) {
    const base = { event: false, lock: false, sel: 'ALL_MEMBERS', preview: 'idle', camp: '', fill: false, field: false, sending: false, refreshing: false };
    const map = {
      event: { event: true, sel: 'REGISTERED' },
      'event-locked': { event: true, lock: true },
      preview: { preview: 'ready', fill: true },
      'preview-empty': { event: true, sel: 'WAITLIST', preview: 'empty', fill: true },
      'preview-error': { preview: 'error', fill: true },
      'preview-loading': { preview: 'loading', fill: true },
      'field-error': { field: true },
      delivered: { preview: 'ready', camp: 'done', fill: true },
      partial: { preview: 'ready', camp: 'partial', fill: true },
      processing: { preview: 'ready', camp: 'processing', fill: true },
      sending: { preview: 'ready', fill: true, sending: true },
      refreshing: { preview: 'ready', camp: 'done', fill: true, refreshing: true },
    };
    return Object.assign(base, map[state] || {});
  }
  P.page({
    id: 'club-notify', title: '群发通知', area: '俱乐部', route: '/pages/club/notify/index',
    states: ['normal', 'event', 'event-locked', 'preview', 'preview-empty', 'preview-error', 'preview-loading', 'field-error', 'delivered', 'partial', 'processing', 'sending', 'refreshing', 'loading', 'missing-param', 'no-permission', 'error', 'network-error'],
    nav: { title: '', left: `<button class="glass-btn plain" aria-label="返回" data-back>${P.icon('back', 21)}</button>` },
    large: false,
    render: ({ state }) => {
      const head = A.pageTitle('群发通知');
      if (state === 'loading') return head + `<div class="nt-sk" role="status">${'<i></i>'.repeat(4)}</div>`;
      if (state === 'missing-param') return head + ui.empty({ icon: 'info', title: '链接已失效', action: { label: '返回', on: { back: '' } } });
      if (state === 'no-permission') return head + ui.empty({ icon: 'lock', title: '当前身份不能发通知', action: { label: '返回', on: { back: '' } } });
      if (state === 'network-error') return head + ui.error({ icon: 'wifioff', title: '网络连接失败', detail: '网络没有连上', label: '重新加载' });
      if (state === 'error') return head + ui.error({ title: '通知工具暂时不可用', detail: '通知权限暂时不可用', label: '重新加载' });
      const m = ntMode(state);
      const rows = NT_AUD.filter((a) => m.event || !a.ev).map((a) => {
        const locked = m.lock && a.ev;
        const on = a.v === m.sel;
        return `<button type="button" class="nt-row${on ? ' on' : ''}${locked ? ' off' : ''}" data-ca="aud" data-v="${a.v}" data-n="${a.n}" aria-pressed="${on ? 'true' : 'false'}"><span class="nt-tx"><b>${esc(a.l)}</b>${locked ? '<span>当前角色没有本场通知权限</span>' : ''}</span><span class="nt-count">${a.n} 人</span><span class="nt-pick">${on ? '已选' : '选择'}</span></button>`;
      }).join('');
      const title = m.fill ? NT_FILL.title : '';
      const content = m.fill ? NT_FILL.content : '';
      const ferr = (show, text) => show ? `<div class="nt-ferr" data-ferr>${esc(text)}</div>` : '<div class="nt-ferr" data-ferr hidden></div>';
      let preview = '';
      if (m.preview === 'error') {
        preview = `<div class="nt-prev err" data-preview><div class="nt-inline" role="alert"><i aria-hidden="true">${I('info', nx(36))}</i><div><b>受众预览失败</b><span>受众预览不可用</span></div></div><button type="button" class="nt-link" data-ca="preview">重试</button></div>`;
      } else if (m.preview === 'empty') {
        preview = `<div class="nt-prev" data-preview><b>0 人</b><span>该分群暂无成员</span></div>`;
      } else if (m.preview === 'ready') {
        const n = (NT_AUD.find((a) => a.v === m.sel) || NT_AUD[0]).n;
        preview = `<div class="nt-prev" data-preview data-ready="1"><b>${n} 人</b></div>`;
      } else preview = '<div data-preview hidden></div>';
      const selN = (NT_AUD.find((a) => a.v === m.sel) || NT_AUD[0]).n;
      const camp = ntCamp(m.camp, selN);
      const campHtml = camp ? `<div class="nt-sec" data-camp><div class="nt-head"><b class="nt-h">投递状态</b><button type="button" class="nt-link" data-ca="refresh">${m.refreshing ? '刷新中…' : '刷新'}</button></div><div class="nt-card">${[
        ['状态', camp.status, ''],
        ['总人数', String(camp.total), 'pri'],
        ['已送达站内', String(camp.success), 'ok'],
        ['待投递', String(camp.pending), '', camp.processing ? '投递中' : ''],
        ['失败', String(camp.failed), camp.failed ? 'bad' : ''],
      ].map(([l, v, k, d]) => `<div class="nt-row" style="cursor:default"><span class="nt-tx"><b>${l}</b>${d ? `<span>${d}</span>` : ''}</span><span class="nt-val${k ? ' ' + k : ''}">${v}</span></div>`).join('')}</div>${camp.failed > 0 ? `<div class="nt-retry"><button type="button" class="nt-btn pri sm" data-ca="retry">只重试失败项</button></div>` : ''}</div>` : '';
      return `${head}<div class="nt-sec"><b class="nt-h">选择受众</b><div class="nt-card">${rows}</div></div>
        <div class="nt-sec"><b class="nt-h">内容</b><div class="nt-card nt-form">
          <label class="nt-lab">标题<span class="nt-req" aria-hidden="true">*</span></label>
          <input class="nt-in" data-f="title" maxlength="80" placeholder="例如：周六集合提醒" value="${esc(title)}">
          ${ferr(m.field, '标题需为 1–80 字')}
          <label class="nt-lab">内容<span class="nt-req" aria-hidden="true">*</span></label>
          <textarea class="nt-ta" data-f="content" maxlength="1000" placeholder="写清集合时间、地点与需要准备的物品">${esc(content)}</textarea>
          ${ferr(m.field, '内容需为 1–1000 字')}
        </div>
        <div class="nt-pcta"><button type="button" class="nt-btn sec" data-ca="preview">${m.preview === 'loading' ? '正在预览…' : '预览受众'}</button></div>
        ${preview}</div>${campHtml}
        <div class="nt-send"><button type="button" class="nt-btn pri" data-ca="send">${m.sending ? '正在投递…' : '发送站内通知'}</button></div>`;
    },
    bind: (root, ctx) => {
      const terminal = ['loading', 'missing-param', 'no-permission', 'error', 'network-error'].includes(ctx.state);
      if (terminal) return;
      const st = { previewed: ntMode(ctx.state).preview === 'ready', camp: !!ntMode(ctx.state).camp };
      const fields = () => ({ title: (root.querySelector('[data-f="title"]') || {}).value || '', content: (root.querySelector('[data-f="content"]') || {}).value || '' });
      const showErr = (titleErr, contentErr) => {
        const boxes = root.querySelectorAll('[data-ferr]');
        if (boxes[0]) { boxes[0].hidden = !titleErr; boxes[0].textContent = titleErr || ''; }
        if (boxes[1]) { boxes[1].hidden = !contentErr; boxes[1].textContent = contentErr || ''; }
      };
      const valid = () => {
        const f = fields();
        const te = !f.title.trim() || f.title.trim().length > 80 ? '标题需为 1–80 字' : '';
        const ce = !f.content.trim() || f.content.trim().length > 1000 ? '内容需为 1–1000 字' : '';
        showErr(te, ce);
        return !te && !ce;
      };
      const clearPreview = () => {
        st.previewed = false;
        const p = root.querySelector('[data-preview]');
        if (p) { p.hidden = true; p.innerHTML = ''; p.removeAttribute('data-ready'); }
      };
      const drawPreview = (n) => {
        const p = root.querySelector('[data-preview]');
        if (!p) return;
        p.hidden = false;
        p.className = 'nt-prev';
        if (!n) { p.innerHTML = '<b>0 人</b><span>该分群暂无成员</span>'; p.removeAttribute('data-ready'); st.previewed = false; return; }
        p.innerHTML = `<b>${n} 人</b>`;
        p.setAttribute('data-ready', '1');
        st.previewed = true;
      };
      A.mount(root, null, {}, () => '', {
        aud: (el) => {
          if (el.classList.contains('off') || st.sending) return;
          root.querySelectorAll('.nt-row[data-ca="aud"]').forEach((b) => {
            const on = b === el;
            b.classList.toggle('on', on);
            b.setAttribute('aria-pressed', on ? 'true' : 'false');
            const pick = b.querySelector('.nt-pick');
            if (pick) pick.textContent = on ? '已选' : '选择';
          });
          clearPreview();
        },
        preview: (el) => {
          if (!valid() || el.textContent === '正在预览…' || st.sending) return;
          const row = root.querySelector('.nt-row.on');
          const n = row ? Number(row.dataset.n) : 0;
          const label = el.textContent;
          el.textContent = '正在预览…';
          A.busy(el, 500, () => { el.textContent = el.classList.contains('nt-link') ? '重试' : (label === '正在预览…' ? '预览受众' : label); drawPreview(n); });
        },
        send: (el) => {
          if (!valid() || st.sending) return;
          if (!st.previewed) { const p = root.querySelector('[data-ca="preview"]'); if (p) p.click(); return; }
          st.sending = true;
          el.textContent = '正在投递…';
          A.later(700, () => {
            if (!document.body.contains(root)) return;
            st.sending = false; st.camp = true; el.textContent = '发送站内通知';
            const n = Number((root.querySelector('.nt-row.on') || {}).dataset.n || 0);
            const html = ntCampHtml('done', n, false);
            const old = root.querySelector('[data-camp]');
            if (old) old.outerHTML = html; else root.querySelector('.nt-send').insertAdjacentHTML('beforebegin', html);
            P.toast('站内通知已发送');
          });
        },
        retry: (el) => A.busy(el, 700, () => {
          const vals = root.querySelectorAll('[data-camp] .nt-val');
          if (vals[0]) vals[0].textContent = '已投递完成';
          if (vals[1] && vals[2]) { vals[2].textContent = vals[1].textContent; vals[2].className = 'nt-val ok'; }
          if (vals[3]) vals[3].textContent = '0';
          if (vals[4]) { vals[4].textContent = '0'; vals[4].className = 'nt-val'; }
          if (el.parentNode) el.parentNode.remove();
          P.toast('失败项已重试');
        }),
        refresh: (el) => {
          if (el.dataset.busy) return;
          el.dataset.busy = '1';
          el.textContent = '刷新中…';
          A.later(600, () => { if (document.body.contains(el)) { el.textContent = '刷新'; delete el.dataset.busy; } P.toast('投递状态已更新'); });
        },
      }, (t) => {
        const boxes = root.querySelectorAll('[data-ferr]');
        const i = t.dataset.f === 'content' ? 1 : 0;
        if (boxes[i]) { boxes[i].hidden = true; boxes[i].textContent = ''; }
        clearPreview();
      });
      const bar = root.querySelector('.nav');
      if (bar) bar.addEventListener('click', (e) => {
        if (!e.target.closest('[data-back]')) return;
        const f = fields();
        if (!(f.title.trim() || f.content.trim()) || st.camp) return;
        e.stopPropagation(); e.preventDefault();
        A.confirm({ title: '放弃未发送的通知？', msg: '已填写的标题和正文不会保留。', ok: '放弃', cancel: '继续编辑' }, () => P.nav.pop());
      }, true);
    },
  });
  function ntCamp(kind, total) {
    if (kind === 'done') return { status: '已投递完成', total, success: total, pending: 0, failed: 0, processing: false };
    if (kind === 'partial') return { status: '部分未送达', total, success: Math.max(total - 3, 0), pending: 0, failed: Math.min(3, total), processing: false };
    if (kind === 'processing') return { status: '投递中', total, success: Math.min(4, total), pending: Math.max(total - 4, 0), failed: 0, processing: true };
    return null;
  }
  function ntCampHtml(kind, total, refreshing) {
    const camp = ntCamp(kind, total);
    if (!camp) return '';
    return `<div class="nt-sec" data-camp><div class="nt-head"><b class="nt-h">投递状态</b><button type="button" class="nt-link" data-ca="refresh">${refreshing ? '刷新中…' : '刷新'}</button></div><div class="nt-card">${[
      ['状态', camp.status, ''],
      ['总人数', String(camp.total), 'pri'],
      ['已送达站内', String(camp.success), 'ok'],
      ['待投递', String(camp.pending), '', camp.processing ? '投递中' : ''],
      ['失败', String(camp.failed), camp.failed ? 'bad' : ''],
    ].map(([l, v, k, d]) => `<div class="nt-row" style="cursor:default"><span class="nt-tx"><b>${l}</b>${d ? `<span>${d}</span>` : ''}</span><span class="nt-val${k ? ' ' + k : ''}">${v}</span></div>`).join('')}</div></div>`;
  }


  /* =============================== 我的 / 附近俱乐部 (/pages/talent/list 俱乐部分区) =============================== */
  A.clubs.c4 = { id: 'c4', name: '武康路城市相机', type: '内容创作团队', city: '上海', members: 31, joinPolicy: 0, leader: 'Kiki', cover: 'assets/city-camera.jpg', logo: 'assets/city-camera.jpg', intro: '用一卷胶片记住一座城。每周六下午武康路出发。', welcome: '', topics: 2, pending: 0 };
  const clubRow = (c, i) => `<div class="clubs-a-clubrow" style="animation-delay:${i * 60}ms" ${at({ push: 'club-detail', params: { id: c.id }, pstate: c.mine ? (c.owner ? 'owner' : 'normal') : (c.joinPolicy === 1 ? 'guest-review' : 'guest') })}><img src="${c.logo || A.img('d_logo.png')}" alt=""><div class="mn"><b>${esc(c.name)}</b><span>${esc(c.type)} · ${c.members} 名成员 · ${c.joinPolicy === 1 ? '需审核加入' : '公开加入'}</span></div>${c.owner ? '<span class="chip blue">主理人</span>' : ''}${chev()}</div>`;
  P.page({
    id: 'club-mine', title: '俱乐部', area: '俱乐部', route: '/pages/talent/list/index (俱乐部 › 我的 · 附近)',
    states: ['normal', 'mine-empty', 'nearby-empty', 'loading', 'error', 'signed-out', 'no-permission'],
    refs: { normal: 'A14-talent-mine-content', 'nearby-empty': 'A16-talent-nearby-empty', 'mine-empty': 'A15-talent-nearby-content' },
    nav: { title: '俱乐部', right: [{ icon: 'search', label: '搜索', on: { push: 'search', params: { scope: 'club' } } }, { icon: 'plus', label: '创建俱乐部', on: { push: 'club-create' } }] },
    render: ({ state }) => {
      if (state === 'loading') return ui.skeleton('list');
      if (state === 'signed-out') return ui.signedOut({ title: '登录后查看我的俱乐部', detail: '' });
      if (state === 'no-permission') return ui.noPermission({ title: '当前身份不能查看俱乐部', detail: '商家账号请在商家端查看合作俱乐部', action: { label: '返回', on: { back: '' } } });
      if (state === 'error') return ui.error({ title: '俱乐部列表加载失败', label: '重新加载' });
      const mine = [Object.assign({ mine: true, owner: true }, A.clubs.c1), Object.assign({ mine: true }, A.clubs.c2)];
      const near = [A.clubs.c3, A.clubs.c4];
      return `<div class="row" style="margin:0 16px 14px;gap:10px"><button class="btn secondary small" data-push="club-create">创建俱乐部</button><button class="btn secondary small" data-push="club-apply">成为主理人</button><button class="btn secondary small" ${at({ push: 'market' })}>获取通票</button></div>
        <div class="sec" style="margin-top:6px"><h3>我的</h3></div>${state === 'mine-empty' ? ui.empty({ icon: 'people', title: '还没有俱乐部', detail: '加入一个附近的俱乐部，或者自己建一个', action: { label: '创建俱乐部', on: { push: 'club-create' } } }) : `<div class="group">${mine.map(clubRow).join('')}</div>`}
        <div class="sec"><h3>附近<span>上海</span></h3><button class="link" data-push="city-picker">${I('pin', 14)}切换城市</button></div>${state === 'nearby-empty' ? ui.empty({ icon: 'pin', title: '本城还没有俱乐部', detail: '换个城市看看，或者成为本城第一个主理人', action: { label: '成为主理人', on: { push: 'club-apply' } } }) : `<div class="group">${near.map(clubRow).join('')}</div>`}<div style="height:24px"></div>`;
    },
  });
})(window.Proto);
