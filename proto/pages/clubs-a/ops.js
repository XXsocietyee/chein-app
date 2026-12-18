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
  const AUD = [['ALL_MEMBERS', '全部成员', false, 26], ['ADMINS', '管理员', false, 2], ['REGISTERED', '本场已报名', true, 6], ['WAITLIST', '本场候补', true, 0], ['NO_SHOW', '本场未到场', true, 1], ['INACTIVE', '近 90 天未活跃', false, 9]];
  P.page({
    id: 'club-notify', title: '群发通知', area: '俱乐部', route: '/pages/club/notify/index',
    states: ['normal', 'previewed', 'sending', 'delivered', 'partial-failed', 'loading', 'error', 'offline', 'no-permission'],
    
    nav: { title: '' },
    render: ({ state, params }) => {
      const ev = !!(params && params.activityId);
      const head = A.pageTitle('群发通知', ev ? '外滩夜行档案 · 12月12日 19:30 场' : '');
      if (state === 'loading') return head + ui.skeleton('list');
      if (state === 'no-permission') return head + box('lock', '当前身份不能发通知', '', '<button class="btn primary" data-back>返回</button>');
      if (state === 'offline') return head + ui.error({ icon: 'wifioff', title: '网络连接失败', detail: '检查网络后重试', label: '重新加载' });
      if (state === 'error') return head + ui.error({ title: '通知工具暂时不可用', detail: '服务暂时不可用', label: '重新加载' });
      const filled = state !== 'normal';
      return `${head}<div class="group-title" style="margin-top:4px">选择受众</div><div class="clubs-a-aud">${AUD.map(([k, t, evOnly], i) => `<button class="${i === 0 ? 'on' : ''}" data-ca="aud" data-i="${i}"${evOnly && !ev ? ' disabled title="仅在场次通知里可选"' : ''}>${t}</button>`).join('')}</div>
        ${ev ? '' : '<div class="group-foot" style="margin-top:2px">「本场」三类受众只在场次工具里发通知时可选</div>'}
        <div class="group-title">内容</div>
        <div class="field" data-fbox="title"><label>标题</label><input data-f="title" maxlength="90" placeholder="例如：周六集合提醒" value="${filled ? '周五集合点改到老码头东门' : ''}"><div class="hint"><span data-ferr="title"></span><span data-cnt="title">${filled ? 12 : 0}/80</span></div></div>
        <div class="field" data-fbox="content"><label>内容</label><textarea data-f="content" maxlength="1100" placeholder="写清集合时间、地点与需要准备的物品">${filled ? '本周五 19:30 老码头东门集合，记得带充电宝和一件外套，江边风大。' : ''}</textarea><div class="hint"><span data-ferr="content"></span><span data-cnt="content">${filled ? 32 : 0}/1000</span></div></div>
        <div class="pad" style="margin-bottom:6px"><button class="btn secondary" data-ca="preview">预览受众</button></div><div data-preview>${filled ? previewHtml(26) : ''}</div>
        <div data-deliv>${['delivered', 'partial-failed', 'sending'].includes(state) ? '' : ''}</div>
        <div class="clubs-a-bottom"><button class="btn primary" data-ca="send" aria-disabled="${filled ? 'false' : 'true'}">发送站内通知</button><div class="tiny faint" style="text-align:center;margin-top:8px">站内通知会出现在成员的消息中心；不会发微信订阅消息</div></div>`;
    },
    bind: (root, ctx) => {
      const ev = !!(ctx.params && ctx.params.activityId);
      const st = { aud: 0, previewed: ctx.state !== 'normal', previewFail: true };
      const sendBtn = () => root.querySelector('[data-ca="send"]');
      const invalidate = () => { st.previewed = false; root.querySelector('[data-preview]').innerHTML = ''; sendBtn().setAttribute('aria-disabled', 'true'); };
      const validate = () => {
        const t = root.querySelector('[data-f="title"]').value.trim(); const c = root.querySelector('[data-f="content"]').value.trim();
        const te = !t || t.length > 80 ? '标题需为 1–80 字' : ''; const ce = !c || c.length > 1000 ? '内容需为 1–1000 字' : '';
        [['title', te], ['content', ce]].forEach(([f, e]) => { root.querySelector(`[data-fbox="${f}"]`).classList.toggle('err', !!e); root.querySelector(`[data-ferr="${f}"]`).textContent = e; });
        return !te && !ce;
      };
      const deliver = (fail) => {
        const total = AUD[st.aud][3]; const d = root.querySelector('[data-deliv]');
        sendBtn().setAttribute('aria-disabled', 'true');
        let done = 0; const bad = fail ? 3 : 0;
        const draw = (status) => { d.innerHTML = `<div class="group-title">投递状态</div><div class="clubs-a-status" style="padding:12px 16px"><div class="kv"><span>状态</span><b>${status}</b></div><div class="kv"><span>总人数</span><b>${total} 人</b></div></div><div class="clubs-a-bar"><i style="width:${total ? Math.round((done / total) * 100) : 100}%"></i></div><div class="clubs-a-deliv"><div><b>${done}</b><span>已送达站内</span></div><div><b>${Math.max(0, total - done - (status === '投递中' ? 0 : bad))}</b><span>待投递</span></div><div><b style="color:${bad && status !== '投递中' ? '#FF6961' : 'inherit'}">${status === '投递中' ? 0 : bad}</b><span>失败</span></div></div>${bad && status !== '投递中' ? '<div class="pad"><button class="btn secondary" data-ca="retry-failed">只重试失败项</button></div>' : ''}`; };
        draw('投递中');
        const h = setInterval(() => { done = Math.min(total - bad, done + Math.ceil(total / 6)); draw(done >= total - bad ? (bad ? '部分失败' : '已送达') : '投递中'); if (done >= total - bad) { clearInterval(h); if (!bad) P.toast('已送达 ' + total + ' 人'); } }, 350);
        if (!total) draw('已送达');
      };
      A.mount(root, null, {}, () => '', {
        aud: (el) => { root.querySelectorAll('.clubs-a-aud button').forEach((b) => b.classList.toggle('on', b === el)); st.aud = +el.dataset.i; invalidate(); },
        preview: (el) => {
          if (!validate()) return;
          const p = root.querySelector('[data-preview]'); p.innerHTML = '<div class="sk" style="height:56px;margin:0 16px 10px"></div>';
          A.busy(el, 700, () => {
            if (st.previewFail && ctx.state === 'normal' && st.aud === 5) { st.previewFail = false; p.innerHTML = A.inlineErr('受众预览失败', '受众预览不可用', '重试', 'data-ca="preview"'); return; }
            const n = AUD[st.aud][3]; p.innerHTML = previewHtml(n, AUD[st.aud][1]); st.previewed = n > 0; sendBtn().setAttribute('aria-disabled', String(!st.previewed));
          });
        },
        send: (el) => {
          if (!st.previewed) { if (validate()) P.toast('先预览受众，确认发给多少人'); return; }
          A.confirm({ title: '发送给 ' + AUD[st.aud][3] + ' 人？', msg: '发出后不能撤回', ok: '发送' }, () => deliver(ctx.state === 'partial-failed'));
        },
        'retry-failed': (el) => A.busy(el, 900, () => { const d = root.querySelector('[data-deliv]'); d.querySelector('.clubs-a-deliv div:nth-child(3) b').textContent = '0'; d.querySelector('.clubs-a-deliv div:nth-child(3) b').style.color = ''; d.querySelector('.clubs-a-deliv div:first-child b').textContent = String(AUD[st.aud][3]); d.querySelector('.kv b').textContent = '已送达'; d.querySelector('.clubs-a-bar i').style.width = '100%'; el.parentNode.remove(); P.toast('失败项已重新送达'); }),
      }, (t) => { const f = t.dataset.f; const c = root.querySelector(`[data-cnt="${f}"]`); if (c) c.textContent = t.value.length + (f === 'title' ? '/80' : '/1000'); root.querySelector(`[data-fbox="${f}"]`).classList.remove('err'); root.querySelector(`[data-ferr="${f}"]`).textContent = ''; invalidate(); });
      if (ctx.state === 'sending' || ctx.state === 'delivered' || ctx.state === 'partial-failed') deliver(ctx.state === 'partial-failed');
      if (!ev) root.querySelectorAll('.clubs-a-aud button[disabled]').forEach((b) => b.addEventListener('click', () => P.toast('仅在场次通知里可选')));
      const bar = root.querySelector('.nav');
      if (bar) bar.addEventListener('click', (e) => {
        if (!e.target.closest('[data-back], [aria-label="返回"]')) return;
        const title = (root.querySelector('[data-f="title"]') || {}).value || '';
        const content = (root.querySelector('[data-f="content"]') || {}).value || '';
        if (!(title.trim() || content.trim()) || ['sending', 'delivered', 'partial-failed'].includes(ctx.state)) return;
        e.stopPropagation(); e.preventDefault();
        A.confirm({ title: '放弃未发送的通知？', msg: '已填写的标题和正文不会保留。', ok: '放弃', cancel: '继续编辑', danger: true }, () => P.nav.pop());
      }, true);
    },
  });
  function previewHtml(n, label) {
    return `<div class="clubs-a-status clubs-a-rise" style="padding:12px 16px">${n ? `<div class="kv"><span>${esc(label || '全部成员')}</span><b>${n} 人</b></div><div class="row">${A.members.slice(0, Math.min(n, 6)).map((m) => `<img class="avatar" src="${m.avatar}" width="26" height="26" alt="" style="margin-right:-6px;border:2px solid var(--elev)">`).join('')}</div>` : '<div class="kv"><span>0 人</span><b>该分群暂无成员</b></div>'}</div>`;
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
