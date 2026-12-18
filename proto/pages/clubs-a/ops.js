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

  /* 报名名册。theme-merchant。没有搜索；退款不在这一行，点进核销详情。 */
  const ex = (r) => Math.round(r * 402 / 750);
  const memberOf = (name) => (A.members.find((m) => m.name === name) || A.members[5]);
  const REGS = [
    { name: '阿柚', kind: 'done', text: '已核销' },
    { name: 'Kiki', kind: 'done', text: '已核销' },
    { name: '夜猫子', kind: 'pending', text: '待核销' },
    { name: '小满', kind: 'pending', text: '待核销' },
    { name: '城瘾玩家', kind: 'unknown', text: '—' },
  ];
  if (typeof document !== 'undefined' && !document.getElementById('cen-css')) {
    const st = document.createElement('style');
    st.id = 'cen-css';
    st.textContent = `
.screen[data-page="club-enroll"]{background:#F3F4F4;color:#000}
.screen[data-page="club-enroll"]>.amb{display:none}
.phone:has(#stack>.screen:last-child[data-page="club-enroll"]) .status{color:#000}
.screen[data-page="club-enroll"]>.nav{color:#000;background:#F3F4F4}
.screen[data-page="club-enroll"]>.nav .glass-btn{color:#000!important;background:transparent!important;border:0!important;box-shadow:none!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important}
.screen[data-page="club-enroll"]>.nav::before,.screen[data-page="club-enroll"].scrolled>.nav::before{background:#F3F4F4!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important;-webkit-mask-image:none!important;mask-image:none!important}
.screen[data-page="club-enroll"].scrolled>.nav::after{display:none!important}
.cen{padding-bottom:48px}
.cen-title{margin:${ex(48)}px 0 ${ex(16)}px;padding:0 ${ex(32)}px;font:800 ${ex(58)}px/1.22 -apple-system,BlinkMacSystemFont,sans-serif}
.cen-sub{padding:${ex(8)}px ${ex(32)}px ${ex(20)}px;color:#6B6B6B;font:400 ${ex(24)}px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.cen-list{padding:0 ${ex(32)}px}
.cen-team{background:#fff;border-radius:${ex(32)}px;margin-bottom:${ex(24)}px;overflow:hidden}
.cen-hd{display:flex;align-items:center;width:100%;border:0;background:#fff;color:#000;padding:${ex(32)}px;text-align:left}
.cen-cover{width:${ex(200)}px;height:${ex(200)}px;border-radius:${ex(16)}px;object-fit:cover;background:#f8fafc;flex:none}
.cen-main{flex:1;min-width:0;padding:0 ${ex(24)}px}
.cen-main b{display:block;overflow:hidden;white-space:nowrap;text-overflow:ellipsis;font:600 ${ex(36)}px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.cen-main span{display:block;margin-top:${ex(12)}px;overflow:hidden;white-space:nowrap;text-overflow:ellipsis;color:#6B6B6B;font:400 ${ex(28)}px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.cen-arrow{flex:none;color:#6F6F6F;transform:rotate(90deg)}
.cen-arrow.open{transform:rotate(-90deg)}
.cen-bd{padding:0 ${ex(32)}px ${ex(8)}px;border-top:1px solid #E8E8E8}
.cen-sum{padding:${ex(16)}px 0;color:#6B6B6B;font:400 ${ex(26)}px/1.4 -apple-system,BlinkMacSystemFont,sans-serif}
.cen-money{padding:${ex(16)}px 0;border-bottom:1px solid #E8E8E8}
.cen-money .lb{font:500 ${ex(28)}px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.cen-money .tag{margin-left:${ex(16)}px;color:#6B6B6B;font:400 ${ex(22)}px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.cen-nums{display:flex;flex-wrap:wrap;gap:${ex(8)}px ${ex(24)}px;margin-top:${ex(8)}px;color:#404040;font:400 ${ex(22)}px/1.3 -apple-system,BlinkMacSystemFont,sans-serif;font-variant-numeric:tabular-nums}
.cen-nums .net{color:#000;font-weight:600}
.cen-ticket{padding:${ex(24)}px 0;border-bottom:1px solid #E8E8E8}
.cen-ticket:last-child{border-bottom:0}
.cen-top{display:flex;align-items:center;justify-content:space-between;gap:8px}
.cen-top b{font:500 ${ex(28)}px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.cen-top em{font:600 ${ex(28)}px/1.2 -apple-system,BlinkMacSystemFont,sans-serif;font-style:normal;font-variant-numeric:tabular-nums}
.cen-reg{display:flex;align-items:center;justify-content:space-between;min-height:${ex(88)}px;margin-top:${ex(16)}px}
.cen-reg .l{display:flex;align-items:center;gap:${ex(14)}px;flex:1;min-width:0;border:0;background:none;color:#404040;padding:0;text-align:left;font:400 ${ex(24)}px/1.2 -apple-system,BlinkMacSystemFont,sans-serif}
.cen-reg img{width:${ex(56)}px;height:${ex(56)}px;border-radius:50%;object-fit:cover;background:#f8fafc}
.cen-ck{border:0;background:none;font:400 ${ex(22)}px/1 -apple-system,BlinkMacSystemFont,sans-serif;color:#6B6B6B}
.cen-ck.done{color:#0B7A57}
.cen-ck.pending{color:#96610A}
.cen-empty{padding:${ex(16)}px 0;color:#6B6B6B;font:500 ${ex(22)}px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.cen-float{position:absolute;left:50%;top:108px;transform:translateX(-50%);z-index:5;padding:${ex(8)}px ${ex(24)}px;border-radius:999px;background:#fff;color:#6B6B6B;font:400 ${ex(22)}px/1.3 -apple-system,BlinkMacSystemFont,sans-serif;white-space:nowrap}
.cen-ierr{display:flex;align-items:center;gap:8px;margin:0 ${ex(32)}px ${ex(24)}px;color:#000}
.cen-ierr .tx{flex:1;min-width:0}
.cen-ierr b{display:block;font:600 ${ex(28)}px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.cen-ierr span{display:block;margin-top:2px;color:#6B6B6B;font:400 ${ex(22)}px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.cen-ierr button{border:0;background:none;color:#000;font:600 ${ex(26)}px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.cen-gate{padding:36px ${ex(32)}px 0;text-align:center}
.cen-gate b{display:block;font:600 ${ex(28)}px/1.4 -apple-system,BlinkMacSystemFont,sans-serif}
.cen-gate.lg b{font:800 ${ex(36)}px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.cen-gate p{margin:8px 0 0;color:#6B6B6B;font:400 ${ex(22)}px/1.45 -apple-system,BlinkMacSystemFont,sans-serif}
.cen-gate button{margin-top:12px;height:${ex(88)}px;padding:0 ${ex(48)}px;border:0;border-radius:999px;background:#000;color:#fff;font:600 ${ex(24)}px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.cen-sk{display:flex;flex-direction:column;gap:12px;padding:${ex(24)}px ${ex(32)}px}
.cen-sk i{display:block;height:72px;border-radius:12px;background:#ECEFF3}
.cen-mask{position:absolute;inset:0;background:rgba(0,0,0,.56);z-index:30}
.cen-sheet{position:absolute;left:0;right:0;bottom:0;z-index:31;background:#fff;border-radius:24px 24px 0 0;padding:28px 22px 36px;text-align:center}
.cen-sheet .mark{width:48px;height:48px;margin:0 auto 12px;border-radius:50%;border:2px solid #000;display:flex;align-items:center;justify-content:center;font:700 22px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.cen-sheet b{display:block;font:700 18px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.cen-sheet p{margin:10px 0 0;color:#404040;font:400 14px/1.5 -apple-system,BlinkMacSystemFont,sans-serif}
`;
    document.head.appendChild(st);
  }

  function regRow(r, i) {
    const m = memberOf(r.name);
    const go = `data-push="club-checkin" data-params='${esc(JSON.stringify({ registrationId: String(i + 1) }))}' data-pstate="${r.kind === 'done' ? 'normal' : 'pending'}"`;
    return `<div class="cen-reg"><button class="l" type="button" ${go} aria-label="查看 ${esc(r.name)} 的报名与退款"><img src="${esc(m.avatar)}" alt="">${esc(r.name)}</button><button class="cen-ck ${r.kind}" type="button" ${go} aria-label="查看 ${esc(r.name)} 的核销详情">${esc(r.text)}</button></div>`;
  }
  function teamHead(team, open) {
    return `<button class="cen-hd" type="button" data-en="${team.key}" aria-expanded="${open ? 'true' : 'false'}" aria-label="${open ? '收起' : '展开'} ${esc(team.name)} 报名详情"><img class="cen-cover" src="${esc(team.img)}" alt=""><div class="cen-main"><b>${esc(team.name)}</b><span>${esc(team.date)} · 已报名 ${team.count} 人</span></div><span class="cen-arrow${open ? ' open' : ''}">${I('chev', 16)}</span></button>`;
  }
  function moneyBlock() {
    return `<div class="cen-money"><div class="lb">08-09 19:00 场</div><div class="cen-nums"><span>实收 ¥408</span><span>已退 ¥68</span><span class="net">实收减退款 ¥340</span></div></div>
      <div class="cen-money"><div class="lb">08-10 20:00 场<span class="tag">已取消</span></div><div class="cen-nums"><span>实收 ¥0</span><span>已退 ¥0</span><span class="net">实收减退款 ¥0</span></div></div>`;
  }
  function roster() {
    return `${moneyBlock()}<div class="cen-ticket"><div class="cen-top"><b>单人票</b><em>5 / 20</em></div>${REGS.map(regRow).join('')}</div><div class="cen-ticket"><div class="cen-top"><b>成员票</b><em>1 / 4</em></div>${regRow({ name: '老周', kind: 'done', text: '已核销' }, 6)}</div>`;
  }
  const TEAMS = [
    { key: '0', name: '外滩夜行档案', date: '2026-08-09', count: 6, img: 'assets/fe-night.jpg' },
    { key: '1', name: '寻宝猎人 · 豫园篇', date: '2026-12-14', count: 12, img: 'assets/treasure-hunter.jpg' },
  ];

  P.page({
    id: 'club-enroll', title: '报名名册', area: '俱乐部', route: '/pages/club/enroll/index',
    large: false,
    states: ['normal', 'open', 'no-tickets', 'detail-loading', 'detail-error', 'detail-net', 'loading', 'perm-error', 'perm-net', 'denied', 'no-club', 'teams-error', 'teams-net', 'empty', 'refreshing', 'stale', 'stale-net'],
    refs: { normal: 'C48-club-enroll-content', empty: 'C49-club-enroll-empty', denied: 'C50-club-enroll-noperm' },
    nav: () => ({ title: '' }),
    render: ({ state, params }) => {
      const club = A.club(params).name;
      const title = '<h1 class="cen-title">报名名册</h1>';
      if (state === 'loading') return `<div class="cen">${title}<div class="cen-sk" role="status"><i></i><i></i><i></i><div class="cen-empty">正在确认报名名册查看权限</div></div></div>`;
      if (state === 'perm-error') return `<div class="cen">${title}<div class="cen-gate"><b>暂时无法确认查看权限</b><p>俱乐部权限数据暂时不可用</p><button data-state="normal">重新检查</button></div></div>`;
      if (state === 'perm-net') return `<div class="cen">${title}<div class="cen-gate"><b>网络连接失败</b><p>暂时无法确认查看权限</p><button data-state="normal">重新检查</button></div></div>`;
      if (state === 'denied' || state === 'no-club') {
        const denyTitle = state === 'no-club' ? '还没有可管理的俱乐部' : '没有权限查看报名名册';
        const denySub = state === 'no-club' ? '成为俱乐部主理人后，可在这里查看报名名册' : '仅主理人或管理员可查看报名名册';
        return `<div class="cen">${title}</div><div class="cen-mask" data-back></div><div class="cen-sheet" role="alertdialog" aria-label="${esc(denyTitle)}"><div class="mark">i</div><b>${esc(denyTitle)}</b><p>${esc(denySub)}</p></div>`;
      }
      if (state === 'empty') return `<div class="cen">${title}<div class="cen-gate lg"><b>还没有城市定向团</b><p>${esc(club)}</p><button data-back>返回</button></div></div>`;
      const sub = `<div class="cen-sub">${esc(club)} · ${state === 'teams-error' || state === 'teams-net' ? 0 : TEAMS.length} 个团</div>`;
      const float = state === 'refreshing' ? '<div class="cen-float" role="status">正在更新报名名册…</div>' : '';
      const stale = state === 'stale' || state === 'stale-net'
        ? `<div class="cen-ierr">${I('info', 18)}<div class="tx"><b>报名名册暂未更新</b><span>${state === 'stale-net' ? '报名名册更新失败，请检查网络后重试' : '报名名册更新失败，当前展示上次内容'}</span></div><button data-state="normal">重试更新</button></div>`
        : '';
      if (state === 'teams-error') return `<div class="cen">${title}${sub}<div class="cen-gate"><b>报名名册加载失败</b><button data-state="normal">重新加载</button></div></div>`;
      if (state === 'teams-net') return `<div class="cen">${title}${sub}<div class="cen-gate"><b>网络连接失败</b><button data-state="normal">重新加载</button></div></div>`;
      const openKey = state === 'no-tickets' ? '1' : (state === 'normal' || state === 'refreshing' || state === 'stale' || state === 'stale-net' ? '' : '0');
      const bodyOf = (team) => {
        if (team.key !== openKey) return '';
        if (state === 'detail-loading') return `<div class="cen-bd"><div class="cen-sk"><i></i><i></i><div class="cen-empty">正在加载报名详情</div></div></div>`;
        if (state === 'detail-error') return `<div class="cen-bd"><div class="cen-gate"><b>报名详情加载失败</b><button data-state="open">重试</button></div></div>`;
        if (state === 'detail-net') return `<div class="cen-bd"><div class="cen-gate"><b>网络连接失败</b><button data-state="open">重试</button></div></div>`;
        if (team.key === '1') return `<div class="cen-bd"><div class="cen-sum">已支付 12 人 · 可退款 12 人</div><div class="cen-money"><div class="lb">12-14 14:00 场</div><div class="cen-nums"><span>实收 ¥1056</span><span>已退 ¥0</span><span class="net">实收减退款 ¥1056</span></div></div><div class="cen-empty">该团暂无票种</div></div>`;
        return `<div class="cen-bd"><div class="cen-sum">已支付 5 人 · 可退款 3 人 · 截止 2026-08-09 18:00</div>${roster()}</div>`;
      };
      const list = `<div class="cen-list">${TEAMS.map((t) => `<div class="cen-team">${teamHead(t, t.key === openKey)}${bodyOf(t)}</div>`).join('')}</div>`;
      return `<div class="cen">${title}${sub}${stale}${list}</div>${float}`;
    },
    bind(el) {
      el.querySelectorAll('[data-en]').forEach((node) => {
        node.addEventListener('click', (ev) => {
          ev.stopPropagation();
          const key = node.getAttribute('data-en');
          const open = node.getAttribute('aria-expanded') === 'true';
          if (open) P.nav.setState('normal');
          else P.nav.setState(key === '1' ? 'no-tickets' : 'open');
        });
      });
    },
  });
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
  const gcx = (r) => Math.round(r * 402 / 750);
  const gcCss = document.createElement('style');
  gcCss.textContent = `
.screen[data-page="club-group-code"]{background:#F3F4F4;color:#000}
.screen[data-page="club-group-code"]>.amb{display:none}
.screen[data-page="club-group-code"]>.nav{color:#000;background:#F3F4F4}
.screen[data-page="club-group-code"]>.nav .glass-btn{color:#000!important;background:transparent!important;border:0!important;box-shadow:none!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important}
.screen[data-page="club-group-code"]>.nav::before,.screen[data-page="club-group-code"].scrolled>.nav::before{background:#F3F4F4!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important;-webkit-mask-image:none!important;mask-image:none!important;bottom:0!important}
.screen[data-page="club-group-code"].scrolled>.nav::after{display:none!important}
.phone:has(#stack>.screen:last-child[data-page="club-group-code"]) .status{color:#000}
.screen[data-page="club-group-code"]>.lt{margin:${gcx(48)}px ${gcx(32)}px ${gcx(16)}px!important;color:#000!important;font:${gcx(58)}px/1.22 var(--sysd)!important;font-weight:800!important;letter-spacing:0!important;width:auto;max-width:none}
.screen[data-page="club-group-code"] .gc-item{display:flex;align-items:center;justify-content:space-between;gap:${gcx(16)}px;margin:${gcx(24)}px ${gcx(32)}px 0;padding:${gcx(32)}px ${gcx(24)}px;border:0;border-radius:${gcx(16)}px;background:#EEEEEE;color:#000;font-size:${gcx(28)}px;text-align:left;cursor:pointer}
.screen[data-page="club-group-code"] .gc-miss{margin:${gcx(48)}px ${gcx(32)}px 0;color:#000;font-size:${gcx(28)}px;font-weight:600;text-align:center}
.screen[data-page="club-group-code"] .gc-manage{display:flex;align-items:center;justify-content:space-between;min-height:${gcx(88)}px;margin:${gcx(32)}px ${gcx(32)}px 0;padding:0 ${gcx(32)}px;border:0;border-radius:999px;background:#000;color:#fff;font-size:${gcx(28)}px;cursor:pointer}
.screen[data-page="club-group-code"] .state-box,.screen[data-page="club-group-code"] .state-box b{color:#000}
.screen[data-page="club-group-code"] .state-box p{color:#404040}
.screen[data-page="club-group-code"] .state-box{background:transparent;border-color:#E8E8E8}
.screen[data-page="club-group-code"] .state-box .ico{background:#E6E6E6;color:#000}
.screen[data-page="club-group-code"] .btn.primary{background:#000;color:#fff}
.screen[data-page="club-group-code"] .gc-mask{position:absolute;inset:0;z-index:30;background:rgba(0,0,0,.50)}
.screen[data-page="club-group-code"] .gc-sheet{position:absolute;left:${gcx(24)}px;right:${gcx(24)}px;bottom:${gcx(24)}px;z-index:31;display:flex;flex-direction:column;border-radius:24px;background:rgba(44,44,46,.98);color:#fff;box-shadow:inset 0 1px 0 rgba(255,255,255,.18),0 -12px 40px rgba(0,0,0,.55)}
.screen[data-page="club-group-code"] .gc-head{display:flex;align-items:center;gap:${gcx(16)}px;padding:${gcx(16)}px ${gcx(32)}px ${gcx(8)}px}
.screen[data-page="club-group-code"] .gc-head b{flex:1;min-width:0;overflow:hidden;color:#fff;font-size:${gcx(36)}px;font-weight:700;line-height:1.3;text-overflow:ellipsis;white-space:nowrap}
.screen[data-page="club-group-code"] .gc-x{flex:none;width:${gcx(88)}px;height:${gcx(88)}px;border:0;background:transparent;color:rgba(255,255,255,.70);cursor:pointer}
.screen[data-page="club-group-code"] .gc-card{display:flex;flex-direction:column;align-items:center;gap:${gcx(28)}px;padding:0 ${gcx(40)}px ${gcx(48)}px}
.screen[data-page="club-group-code"] .gc-qr{width:${gcx(518)}px;height:${gcx(516)}px;max-width:100%;display:flex;align-items:center;justify-content:center;border-radius:${gcx(24)}px;background:#F8F8F8;overflow:hidden}
.screen[data-page="club-group-code"] .gc-qr.ph{background:#3A3A3C;color:rgba(255,255,255,.62);font-size:${gcx(24)}px}
.screen[data-page="club-group-code"] .gc-name{color:#fff;font-size:${gcx(28)}px;font-weight:500;text-align:center}
.screen[data-page="club-group-code"] .gc-save{width:${gcx(88)}px;height:${gcx(88)}px;border:0;border-radius:999px;background:transparent;color:#fff;cursor:pointer}
.screen[data-page="club-group-code"] .gc-err{display:flex;flex-direction:column;align-items:center;gap:${gcx(32)}px;width:100%;padding:${gcx(64)}px ${gcx(32)}px}
.screen[data-page="club-group-code"] .gc-err p{margin:0;color:rgba(255,255,255,.80);font-size:${gcx(28)}px;line-height:1.5;text-align:center}
.screen[data-page="club-group-code"] .gc-retry{min-height:${gcx(64)}px;padding:0 ${gcx(32)}px;border:0;border-radius:999px;background:#3A3A3C;color:#4C86FF;font-size:${gcx(24)}px;cursor:pointer}
`;
  document.head.appendChild(gcCss);
  const SESSIONS = [['s1', '外滩夜行档案 · 8月9日 19:00'], ['s2', '外滩夜行档案 · 8月10日 20:00']];
  const GC_ERR = {
    error: '团码暂时没能生成，请稍后重试',
    'error-net': '网络异常，请重试',
    'error-qr': '团码二维码生成失败，请稍后重试',
    'error-fail': '出码失败',
    'error-pick': '请选择具体场次',
    'error-load': '场次加载失败',
    'error-none': '暂无可出示团码的场次',
  };
  P.page({
    id: 'club-group-code', title: '团核销码', area: '俱乐部', route: '/pages/club/group-code/index',
    states: ['normal', 'selecting', 'empty', 'invalid', 'no-permission', 'ready', 'loading', 'error', 'error-net', 'error-qr', 'error-fail', 'error-pick', 'error-load', 'error-none'],
    refs: { normal: 'C51-club-groupcode' },
    nav: { title: '', left: `<button class="glass-btn plain" aria-label="返回" data-back>${P.icon('back', 21)}</button>` },
    large: false,
    render: ({ state, params }) => {
      const head = (t) => `<div class="lt clubs-a-title">${esc(t)}</div>`;
      if (state === 'normal' || state === 'selecting') {
        return `${head('选择场次')}${SESSIONS.map(([, n]) => `<button type="button" class="gc-item" data-ca="pick" data-n="${esc(n)}">${esc(n)}${I('chev', gcx(32))}</button>`).join('')}`;
      }
      if (state === 'empty') return `${head('选择场次')}${ui.empty({ icon: 'calendar', title: '暂无可带队的场次' })}`;
      if (state === 'invalid') return `${head('团核销码')}<div class="gc-miss">缺少路线或场次信息</div><button type="button" class="gc-manage" ${at({ push: 'club-detail', pstate: 'owner' })}><span>进入俱乐部管理</span>${I('chev', gcx(32))}</button>`;
      if (state === 'no-permission') return `${head('团核销码')}${ui.empty({ icon: 'lock', title: '当前身份不能出码', action: { label: '进入俱乐部管理', on: { push: 'club-detail', pstate: 'owner' } } })}`;
      const name = (params && params.name) || '本团';
      const err = GC_ERR[state];
      const body = err
        ? `<div class="gc-err"><p>${esc(err)}</p><button type="button" class="gc-retry" data-ca="retry" aria-label="重新出码">重试</button></div>`
        : `<div class="gc-qr${state === 'loading' ? ' ph' : ''}" data-qr>${state === 'loading' ? '生成中' : A.qr(name)}</div>`;
      const save = state === 'ready' ? `<button type="button" class="gc-save" data-ca="save" aria-label="保存游戏码到相册，可打印后贴在节点"><svg width="${gcx(48)}" height="${gcx(48)}" viewBox="0 0 24 24" aria-hidden="true"><path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="M12 4v10M8 10l4 4 4-4M5 19h14"/></svg></button>` : '';
      return `<div class="gc-mask" data-back aria-label="关闭当前面板"></div><div class="gc-sheet" role="dialog" aria-label="活动核验团码"><div class="gc-head"><b>活动核验团码</b><button type="button" class="gc-x" data-back aria-label="关闭活动核验团码">${I('xmark', gcx(44))}</button></div><div class="gc-card">${body}<div class="gc-name">${esc(name)}</div>${save}</div></div>`;
    },
    bind: (root, ctx) => {
      A.mount(root, null, {}, () => '', {
        pick: (el) => { if (ctx.params) ctx.params.name = el.dataset.n; P.nav.setState('ready'); },
        save: () => P.toast('已存到相册，可打印后贴在节点'),
        retry: () => {
          P.nav.setState('loading');
          setTimeout(() => {
            const top = document.querySelector('#stack>.screen:last-child');
            if (top && top.dataset.page === 'club-group-code') P.nav.setState('ready');
          }, 700);
        },
      });
    },
  });

  /* =============================== 俱乐部勋章 =============================== */
  const bdx = (r) => Math.round(r * 402 / 750);
  const bdCss = document.createElement('style');
  bdCss.textContent = `
.screen[data-page="club-badges"]{background:#F3F4F4;color:#000;padding-bottom:${bdx(64)}px}
.screen[data-page="club-badges"]>.amb{display:none}
.screen[data-page="club-badges"]>.nav{color:#000;background:#F3F4F4}
.screen[data-page="club-badges"]>.nav .glass-btn{color:#000!important;background:transparent!important;border:0!important;box-shadow:none!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important}
.screen[data-page="club-badges"]>.nav::before,.screen[data-page="club-badges"].scrolled>.nav::before{background:#F3F4F4!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important;-webkit-mask-image:none!important;mask-image:none!important;bottom:0!important}
.screen[data-page="club-badges"].scrolled>.nav::after{display:none!important}
.phone:has(#stack>.screen:last-child[data-page="club-badges"]) .status{color:#000}
.screen[data-page="club-badges"]>.lt{margin:${bdx(48)}px ${bdx(32)}px 0!important;color:#000!important;font:${bdx(58)}px/1.22 var(--sysd)!important;font-weight:800!important;letter-spacing:0!important;width:auto;max-width:none}
.screen[data-page="club-badges"] .bd-sub{margin:${bdx(8)}px ${bdx(32)}px ${bdx(16)}px;color:#6B6B6B;font-size:${bdx(28)}px;line-height:1.6}
.screen[data-page="club-badges"] .bd-sec{margin:${bdx(48)}px ${bdx(32)}px 0}
.screen[data-page="club-badges"] .bd-sub+.bd-sec,.screen[data-page="club-badges"] .bd-sub+.bd-float+.bd-sec{margin-top:0}
.screen[data-page="club-badges"] .bd-h{display:block;color:#000;font-size:${bdx(28)}px;font-weight:700}
.screen[data-page="club-badges"] .bd-card{margin-top:${bdx(32)}px;padding:0 ${bdx(28)}px;border-radius:${bdx(32)}px;background:#fff}
.screen[data-page="club-badges"] .bd-row{position:relative;display:flex;align-items:center;gap:${bdx(24)}px;padding:${bdx(24)}px 0}
.screen[data-page="club-badges"] .bd-row+.bd-row::before{content:"";position:absolute;top:0;left:${bdx(112)}px;right:0;border-top:1px solid #E8E8E8}
.screen[data-page="club-badges"] .bd-ico{flex:none;width:${bdx(88)}px;height:${bdx(88)}px;display:flex;align-items:center;justify-content:center;border-radius:${bdx(24)}px;background:#fff;color:#33363C}
.screen[data-page="club-badges"] .bd-tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:${bdx(8)}px}
.screen[data-page="club-badges"] .bd-tx b{overflow:hidden;color:#000;font-size:${bdx(28)}px;font-weight:400;text-overflow:ellipsis;white-space:nowrap}
.screen[data-page="club-badges"] .bd-tx span{display:-webkit-box;overflow:hidden;-webkit-box-orient:vertical;-webkit-line-clamp:2;color:#6B6B6B;font-size:${bdx(22)}px;line-height:1.5}
.screen[data-page="club-badges"] .bd-grant{flex:none;min-width:${bdx(88)}px;min-height:${bdx(88)}px;padding:0 0 0 ${bdx(20)}px;border:0;background:transparent;color:#33363C;font-size:${bdx(24)}px;font-weight:700;cursor:pointer}
.screen[data-page="club-badges"] .bd-grant.off{opacity:.45;pointer-events:none}
.screen[data-page="club-badges"] .bd-btn{width:100%;min-height:${bdx(88)}px;border:0;border-radius:${bdx(24)}px;background:#000;color:#fff;font-size:${bdx(28)}px;font-weight:700;cursor:pointer}
.screen[data-page="club-badges"] .bd-float{position:absolute;left:50%;top:108px;z-index:4;transform:translateX(-50%);padding:${bdx(8)}px ${bdx(24)}px;border-radius:999px;background:#fff;color:#6B6B6B;font-size:${bdx(22)}px;white-space:nowrap}
.screen[data-page="club-badges"] .bd-inline{display:flex;flex-wrap:wrap;align-items:center;gap:${bdx(24)}px;min-height:${bdx(88)}px;padding:${bdx(16)}px ${bdx(24)}px;box-sizing:border-box;border-radius:${bdx(24)}px;background:rgba(37,99,235,.10);color:#000}
.screen[data-page="club-badges"] .bd-inline>i{flex:none;width:${bdx(48)}px;height:${bdx(48)}px;display:flex;align-items:center;justify-content:center;color:#2563EB}
.screen[data-page="club-badges"] .bd-icopy{flex:1 1 auto;min-width:${bdx(240)}px}
.screen[data-page="club-badges"] .bd-icopy b{display:block;font-size:${bdx(28)}px;font-weight:600}
.screen[data-page="club-badges"] .bd-icopy span{display:block;margin-top:${bdx(8)}px;color:#404040;font-size:${bdx(22)}px;font-weight:400;line-height:1.6}
.screen[data-page="club-badges"] .bd-iact{flex:none;min-width:${bdx(144)}px;height:${bdx(88)}px;padding:0 ${bdx(24)}px;border:0;border-radius:999px;background:transparent;color:#000;font-size:${bdx(24)}px;font-weight:600;cursor:pointer}
.screen[data-page="club-badges"] .bd-sk{padding:${bdx(24)}px ${bdx(32)}px}
.screen[data-page="club-badges"] .bd-sk i{display:block;height:${bdx(88)}px;margin-bottom:${bdx(16)}px;border-radius:${bdx(16)}px;background:#ECEFF3}
.screen[data-page="club-badges"] .state-box,.screen[data-page="club-badges"] .state-box b{color:#000}
.screen[data-page="club-badges"] .state-box p{color:#404040}
.screen[data-page="club-badges"] .state-box{background:transparent;border-color:#E8E8E8}
.screen[data-page="club-badges"] .state-box .ico{background:#E6E6E6;color:#000}
.screen[data-page="club-badges"] .btn.primary{background:#000;color:#fff}
`;
  document.head.appendChild(bdCss);
  const BADGES = [
    { n: '开荒元老', d: '俱乐部最早的 10 位成员' },
    { n: '夜行十次', d: '参加满 10 次外滩夜行' },
    { n: '最佳 NPC', d: '在活动里扮演 NPC 获得好评' },
  ];
  const NAME_MAX = 120;
  const DESC_MAX = 255;
  const UNKNOWN_SUB = '列表里还没看到这枚勋章。可下拉刷新再确认；确认确实没建成后，点「我已确认」再提交';
  const bdLen = (s) => Array.from(String(s || '')).length;
  const bdInline = (title, sub, action, ca) => `<div class="bd-inline" role="alert"><i aria-hidden="true">${I('info', bdx(36))}</i><div class="bd-icopy"><b>${esc(title)}</b><span>${esc(sub)}</span></div>${action ? `<button type="button" class="bd-iact" ${ca}>${esc(action)}</button>` : ''}</div>`;
  const badgeRow = (b, owner, granting) => `<div class="bd-row"><span class="bd-ico" aria-hidden="true">${I('star', bdx(40))}</span><div class="bd-tx"><b>${esc(b.n)}</b>${b.d ? `<span>${esc(b.d)}</span>` : ''}</div>${owner ? `<button type="button" class="bd-grant${granting ? ' off' : ''}" data-ca="grant" data-n="${esc(b.n)}" aria-label="把 ${esc(b.n)} 颁给成员"${granting ? ' aria-disabled="true"' : ''}>颁发</button>` : ''}</div>`;
  const sheetNote = (title, sub, action, ca) => `<div role="alert" data-note style="display:flex;flex-wrap:wrap;align-items:center;gap:12px;min-height:47px;margin:0 16px 12px;padding:8px 12px;border-radius:13px;background:rgba(37,99,235,.18);color:#fff"><span style="color:#7CB3FF;display:flex">${I('info', 18)}</span><div style="flex:1;min-width:140px"><b style="display:block;font-size:15px;font-weight:600">${esc(title)}</b>${sub ? `<span style="display:block;margin-top:4px;color:#C7C7C7;font-size:12px;line-height:1.5">${esc(sub)}</span>` : ''}</div>${action ? `<button type="button" ${ca} style="min-width:72px;height:44px;border:0;background:transparent;color:#fff;font-size:13px;font-weight:600;cursor:pointer">${esc(action)}</button>` : ''}</div>`;
  P.page({
    id: 'club-badges', title: '俱乐部勋章', area: '俱乐部', route: '/pages/club/badges/index',
    states: ['normal', 'member', 'empty', 'member-empty', 'loading', 'missing-param', 'error', 'network-error', 'refreshing', 'refresh-error', 'submitted-unseen', 'granting', 'create-unknown', 'create-failed', 'members-loading', 'members-error', 'members-offline', 'members-empty'],
    nav: { title: '', left: `<button class="glass-btn plain" aria-label="返回" data-back>${P.icon('back', 21)}</button>` },
    large: false,
    render: ({ state, params }) => {
      const cl = A.club(params);
      const head = `<div class="lt clubs-a-title">俱乐部勋章</div>${cl.name ? `<div class="bd-sub">${esc(cl.name)}</div>` : ''}`;
      if (state === 'loading') return head + `<div class="bd-sk" role="status" aria-label="正在读取俱乐部勋章">${'<i></i>'.repeat(4)}</div>`;
      if (state === 'missing-param') return head + ui.empty({ icon: 'info', title: '链接已失效', action: { label: '返回', on: { back: '' } } });
      if (state === 'network-error') return head + ui.error({ icon: 'wifioff', title: '勋章列表没加载成功', detail: '检查网络连接后重试', label: '重新加载' });
      if (state === 'error') return head + ui.error({ icon: 'info', title: '勋章列表没加载成功', detail: '勋章列表暂时没读到', label: '重新加载' });
      const owner = state !== 'member' && state !== 'member-empty';
      const empty = state === 'empty' || state === 'member-empty';
      const granting = state === 'granting';
      const float = state === 'refreshing' ? '<div class="bd-float" role="status">正在确认勋章列表…</div>' : '';
      const refreshSub = state === 'submitted-unseen' ? '新勋章已提交，但列表里暂时没看到，稍后下拉刷新确认' : (state === 'refresh-error' ? '勋章列表暂时没读到' : '');
      const err = refreshSub ? bdInline('列表没刷新成功', refreshSub, '重新加载', 'data-ca="reload"') : '';
      const create = owner ? `<div class="bd-sec"><button type="button" class="bd-btn" data-ca="create">创建勋章</button></div>` : '';
      const list = empty ? '' : `<div class="bd-sec"><b class="bd-h" data-btitle>全部勋章 · ${BADGES.length} 枚</b><div class="bd-card" data-blist>${BADGES.map((b) => badgeRow(b, owner, granting)).join('')}</div></div>`;
      const blank = empty ? ui.empty({ icon: 'medal', title: '还没有俱乐部勋章' }) : '';
      return `${head}${float}${err}${create}${blank}${list}`;
    },
    bind: (root, ctx) => {
      const sheetKind = { 'create-unknown': 'unknown', 'create-failed': 'failed', 'members-loading': 'loading', 'members-error': 'error', 'members-offline': 'offline', 'members-empty': 'empty' }[ctx.state];
      if (!sheetKind) P.closeOverlays();
      if (['loading', 'missing-param', 'error', 'network-error'].includes(ctx.state)) return;
      const q = (sel) => document.querySelector('.sheet.on ' + sel);
      const paintCount = (key, max) => {
        const input = q(`[data-casf="${key}"]`);
        const c = q(`[data-bc="${key}"]`);
        if (!input || !c) return;
        const n = bdLen(input.value);
        c.textContent = n + '/' + max;
        c.style.color = n > max ? '#D0323B' : '';
      };
      const showFieldErr = (key, text) => {
        const el = q(`[data-berr="${key}"]`);
        if (el) el.textContent = text || '';
      };
      const createSheet = (mode) => A.openSheet(`<h4>创建勋章</h4>
        <div class="field" style="margin:0 16px 16px"><label style="display:flex;align-items:center;gap:6px">勋章名 <span style="color:#D0323B">*</span><span data-bc="bn" style="margin-left:auto">0/${NAME_MAX}</span></label><input data-casf="bn" placeholder="例如：开荒元老" aria-label="勋章名，必填"><div class="hint"><span data-berr="bn" style="color:#D0323B"></span></div></div>
        <div class="field" style="margin:0 16px 16px"><label style="display:flex;align-items:center">说明（选填）<span data-bc="bd" style="margin-left:auto">0/${DESC_MAX}</span></label><textarea data-casf="bd" placeholder="这枚勋章颁给谁、为什么" aria-label="说明（选填）" style="min-height:88px"></textarea><div class="hint"><span data-berr="bd" style="color:#D0323B"></span></div></div>
        <div data-cerr>${mode === 'unknown' ? sheetNote('创建结果未确认', UNKNOWN_SUB, '我已确认', 'data-cas="ack"') : (mode === 'failed' ? sheetNote('勋章没有创建', '勋章没有创建成功', '', '') : '')}</div>
        <div class="pad"><button class="btn primary" data-cas="create"${mode === 'unknown' ? ' aria-disabled="true" style="opacity:.45"' : ''}>创建</button></div>`, {
        input: (t) => {
          const key = t.dataset.casf === 'bd' ? 'bd' : 'bn';
          paintCount(key, key === 'bn' ? NAME_MAX : DESC_MAX);
          showFieldErr(key, '');
        },
        ack: () => {
          const box = q('[data-cerr]');
          if (box) box.innerHTML = '';
          const b = q('[data-cas="create"]');
          if (b) { b.removeAttribute('aria-disabled'); b.style.opacity = ''; }
        },
        create: (b) => {
          if (b.getAttribute('aria-disabled') === 'true') { P.toast('先核对上次的创建结果'); return; }
          const name = (q('[data-casf="bn"]').value || '').trim();
          const desc = (q('[data-casf="bd"]').value || '').trim();
          const ne = !name ? '请填写勋章名' : (bdLen(name) > NAME_MAX ? '勋章名最多 120 个字' : '');
          const de = bdLen(desc) > DESC_MAX ? '说明最多 255 个字' : '';
          showFieldErr('bn', ne);
          showFieldErr('bd', de);
          if (ne || de) return;
          A.busy(b, 700, () => {
            P.closeOverlays();
            const row = badgeRow({ n: name, d: desc }, true, false);
            let list = root.querySelector('[data-blist]');
            if (!list) {
              const blank = root.querySelector('.state-box');
              if (blank) blank.remove();
              const host = root.querySelector('.bd-sec');
              if (host) host.insertAdjacentHTML('afterend', `<div class="bd-sec"><b class="bd-h" data-btitle></b><div class="bd-card" data-blist></div></div>`);
              list = root.querySelector('[data-blist]');
            }
            if (!list) return;
            list.insertAdjacentHTML('afterbegin', row);
            const title = root.querySelector('[data-btitle]');
            if (title) title.textContent = '全部勋章 · ' + list.querySelectorAll('.bd-row').length + ' 枚';
          });
        },
      });
      const grantName = { current: '开荒元老' };
      const openGrant = (name, mode) => {
        grantName.current = name || '开荒元老';
        let body = '';
        if (mode === 'loading') body = `<div class="pad" role="status" aria-label="正在读取成员名单">${'<div class="sk" style="height:44px;margin:0 8px 8px;border-radius:10px"></div>'.repeat(3)}</div>`;
        else if (mode === 'error') body = sheetNote('成员名单没加载成功', '成员名单暂时没读到', '重新加载', 'data-cas="mreload"');
        else if (mode === 'offline') body = sheetNote('成员名单没加载成功', '网络没连上，检查后重试', '重新加载', 'data-cas="mreload"');
        else if (mode === 'empty') body = `<div class="state-box" style="margin:8px 16px"><b>暂无成员</b></div>`;
        else body = `<div class="group">${A.members.map((m) => `<div class="cell" data-cas="g" data-m="${esc(m.name)}" aria-label="颁给 ${esc(m.name)}"><img class="avatar" src="${m.avatar}" width="${bdx(72)}" height="${bdx(72)}" alt=""><div class="tx"><b>${esc(m.name)}</b></div>${m.role === 'owner' ? '<span class="val">主理人</span>' : ''}</div>`).join('')}</div>`;
        A.openSheet(`<h4>颁给谁？</h4><div class="small muted" style="margin:-6px 20px 12px">勋章：${esc(grantName.current)}</div>${body}<div style="height:12px"></div>`, {
          mreload: () => openGrant(grantName.current, 'ready'),
          g: (el) => {
            const member = el.dataset.m;
            const badge = grantName.current;
            P.closeOverlays();
            setTimeout(() => A.confirm({ title: '把「' + badge + '」颁给 ' + member + '？', msg: '颁发后对方会拿到这枚俱乐部勋章。', ok: '颁发勋章' }, () => P.toast('勋章已颁发')), 320);
          },
        }, true);
      };
      A.mount(root, null, {}, () => '', {
        create: () => createSheet(''),
        reload: (el) => { const bar = el.closest('.bd-inline'); if (bar) bar.remove(); },
        grant: (el) => openGrant(el.dataset.n, 'ready'),
      });
      if (sheetKind === 'unknown' || sheetKind === 'failed') setTimeout(() => { if (document.body.contains(root)) createSheet(sheetKind); }, 40);
      else if (sheetKind) setTimeout(() => { if (document.body.contains(root)) openGrant('开荒元老', sheetKind); }, 40);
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
