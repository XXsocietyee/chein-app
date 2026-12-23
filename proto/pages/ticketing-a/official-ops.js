/* G1 audit: official activity inbox, mine, and organizer console.
   Copy is verbatim from pages/activity/official-{inbox,mine,organizer}. */
(function (P) {
  'use strict';
  const { ui, esc } = P;
  const I = P.icon;
  if (typeof document !== 'undefined' && !document.getElementById('xm-official')) {
    const s = document.createElement('style');
    s.id = 'xm-official';
    s.textContent = `
.xm-oi{padding:0 16px 16px}
.xm-oi-sync{min-height:44px;display:flex;align-items:center;color:var(--ink2);font-size:11px}
.xm-oi-card{margin-bottom:12px;padding:16px;border-radius:16px;background:var(--elev)}
.xm-oi-head{display:flex;gap:10px;align-items:flex-start;justify-content:space-between}
.xm-oi-event{display:block;font-size:16px;font-weight:700}
.xm-oi-meta{display:block;margin-top:4px;font-size:11px;color:var(--ink3)}
.xm-oi-status{flex:none;padding:4px 8px;border-radius:8px;background:var(--surface2);color:var(--ink2);font-size:11px}
.xm-oi-note,.xm-oi-sum,.xm-oi-paused{display:block;margin-top:8px;font-size:12px;line-height:1.6;color:var(--ink2)}
.xm-oi-paused{color:var(--ink)}
.xm-oi-scope{display:flex;flex-wrap:wrap;justify-content:space-between;gap:8px;margin-top:10px;padding:8px;border-radius:12px;background:var(--surface2);color:var(--ink2);font-size:11px}
.xm-oi-actions{display:flex;gap:8px;margin-top:12px}
.xm-oi-actions .btn{min-height:44px;font-size:12px;font-weight:700}
.xm-oi-wait{display:block;margin-top:6px;color:var(--ink2);font-size:11px;text-align:center}
.xm-om{padding:0 16px}
.xm-om-sec{margin:16px 0 10px;font-size:14px;font-weight:800}
.xm-om-card{margin-bottom:12px;padding:12px;border-radius:16px;background:var(--elev)}
.xm-om-row{display:flex;justify-content:space-between;align-items:center;gap:8px}
.xm-om-t{flex:1;font-size:16px;font-weight:700}
.xm-om-sub,.xm-om-stat{display:block;margin-top:8px;padding:8px;border-radius:12px;background:var(--raised);color:var(--ink2);font-size:12px}
.xm-om-stat{font-weight:600}
.xm-om-link{min-height:44px;display:flex;align-items:center;margin-top:8px;padding:0 8px;border-radius:12px;background:var(--raised);color:var(--ink);font-size:12px;font-weight:600;border:0;width:100%;text-align:left;cursor:pointer}
.xm-oo{padding:0 16px 28px}
.xm-oo-card{margin-bottom:12px;padding:16px;border-radius:16px;background:var(--elev)}
.xm-oo-sec{margin:16px 0 8px;font-size:14px;font-weight:800}
.xm-oo-title{font-size:16px;font-weight:700}
.xm-oo-meta,.xm-oo-hint{display:block;margin-top:6px;color:var(--ink2);font-size:12px;line-height:1.5}
.xm-oo-item{display:block;margin-top:4px;color:var(--ink2);font-size:12px}
.xm-oo-item.block{color:var(--red)}
.xm-oo-chip{display:inline-flex;align-items:center;min-height:32px;margin:6px 6px 0 0;padding:0 10px;border-radius:999px;background:var(--raised);color:var(--ink2);border:0;font-size:12px;cursor:pointer}
.xm-oo-chip.on,.xm-oo-chip.sel{background:#F8F8F8;color:#0A0A0A}
.xm-oo textarea{width:100%;min-height:72px;margin-top:8px;border-radius:12px;border:0;background:var(--strong);color:var(--ink);padding:10px;font:inherit}
.screen[data-page="official-inbox"],.screen[data-page="official-mine"],.screen[data-page="official-organizer"]{background:#000}
.screen[data-page="official-inbox"]>.lt,.screen[data-page="official-mine"]>.lt,.screen[data-page="official-organizer"]>.lt{margin-top:24px!important;margin-bottom:8px!important;font:800 29px/1.22 var(--sysd)!important}
.xm-fill{min-height:calc(100% - 168px);display:flex}
.xm-fill>.xm-gate{flex:1;justify-content:center}
.xm-gate{display:flex;flex-direction:column;align-items:center;text-align:center;padding:24px 16px;color:#F8F8F8}
.xm-gate .xm-ic{width:80px;height:60px;display:flex;align-items:center;justify-content:center;color:#A8A8A8;margin-bottom:12px}
.xm-gate.lg .xm-ic{width:120px;height:90px}
.xm-gate .xm-ic svg{width:24px;height:24px}
.xm-gate.lg .xm-ic svg{width:32px;height:32px}
.xm-gate b{font:600 14px/1.4 var(--sys);color:#F8F8F8}
.xm-gate.lg b{font-size:18px;line-height:1.3}
.xm-gate .xm-sub{margin-top:4px;font-size:11px;line-height:1.4;color:#A8A8A8}
.xm-gate.lg .xm-sub{margin-top:8px;font-size:14px}
.xm-gate .xm-cta{margin-top:12px;height:44px;width:auto;padding:0 16px;font:600 12px var(--sys)}
.xm-gate .xm-cta.retry{padding:0 24px}
.xm-spin{width:24px;height:24px;margin-bottom:12px;border:2px solid #A8A8A8;border-top-color:transparent;border-radius:50%;animation:spin .8s linear infinite}
.xm-art{position:relative;width:260px;height:250px;margin-bottom:12px}
.xm-art .bg{position:absolute;left:.03%;top:0;width:99.94%;height:99.94%;object-fit:contain}
.xm-art .fg{position:absolute;left:21.17%;top:14%;width:57.8%;height:72%;object-fit:contain}
`;
    document.head.appendChild(s);
  }

  const ROLE_NOTE = {
    ORGANIZER: '对整场活动负责，发布、暂停和恢复由主办操作。',
    CO_ORGANIZER: '与主办方共同承办本场活动，按下方职责范围履约。',
    FULFILLMENT_MERCHANT: '以商家身份在指定范围和时段内提供履约服务。',
  };
  const GLYPH = {
    lock: '<svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M9.23047 9H7.2002C6.08009 9 5.51962 9 5.0918 9.21799C4.71547 9.40973 4.40973 9.71547 4.21799 10.0918C4 10.5196 4 11.0801 4 12.2002V17.8002C4 18.9203 4 19.4801 4.21799 19.9079C4.40973 20.2842 4.71547 20.5905 5.0918 20.7822C5.5192 21 6.07902 21 7.19694 21H16.8031C17.921 21 18.48 21 18.9074 20.7822C19.2837 20.5905 19.5905 20.2842 19.7822 19.9079C20 19.4805 20 18.9215 20 17.8036V12.1969C20 11.079 20 10.5192 19.7822 10.0918C19.5905 9.71547 19.2837 9.40973 18.9074 9.21799C18.4796 9 17.9203 9 16.8002 9H14.7689M9.23047 9H14.7689M9.23047 9C9.10302 9 9 8.89668 9 8.76923V6C9 4.34315 10.3431 3 12 3C13.6569 3 15 4.34315 15 6V8.76923C15 8.89668 14.8964 9 14.7689 9" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>',
    info: '<svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M12 11V16M12 21C7.02944 21 3 16.9706 3 12C3 7.02944 7.02944 3 12 3C16.9706 3 21 7.02944 21 12C21 16.9706 16.9706 21 12 21ZM12.0498 8V8.1L11.9502 8.1002V8H12.0498Z" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>',
  };
  function gate(o) {
    const ic = o.art
      ? '<div class="xm-art" aria-hidden="true"><img class="bg" src="assets/topic-template/empty_state_bg.svg" alt=""><img class="fg" src="assets/topic-template/empty_state_figure.svg" alt=""></div>'
      : o.spin
        ? '<i class="xm-spin" aria-hidden="true"></i>'
        : o.icon
          ? `<span class="xm-ic">${GLYPH[o.icon]}</span>`
          : '';
    const sub = o.sub ? `<span class="xm-sub">${esc(o.sub)}</span>` : '';
    const btn = o.action ? `<button class="btn primary xm-cta${o.retry ? ' retry' : ''}"${ui.attrs(o.action)}>${esc(o.label)}</button>` : '';
    const inner = `<div class="xm-gate${o.lg ? ' lg' : ''}">${ic}<b>${esc(o.title)}</b>${sub}${btn}</div>`;
    return o.fill ? `<div class="xm-fill">${inner}</div>` : inner;
  }
  const INVITES = [
    { id: 'p1', title: '外滩夜行档案', city: '上海', role: 'CO_ORGANIZER', roleLabel: '协办方', status: 'INVITED', statusLabel: '待你确认', scope: '本场整体职责', window: '12月1日 09:00 — 12月31日 22:00', capacity: '承接名额 2', summary: '沿外滩负责夜间接待与集合点签到。', paused: '' },
    { id: 'p2', title: '苏州河胶片计划', city: '全国', role: 'FULFILLMENT_MERCHANT', roleLabel: '商家履约', status: 'ACCEPTED', statusLabel: '已接受', scope: '指定节点职责', window: '未限定服务时段', capacity: '', summary: '在指定节点提供到店履约。', paused: '本场活动已暂停，恢复前以主办通知为准。' },
    { id: 'p3', title: '城市相机 · 秋日限定', city: '上海', role: 'ORGANIZER', roleLabel: '主办方', status: 'ACTIVE', statusLabel: '履约中', scope: '本场整体职责', window: '10月1日 10:00 — 11月15日 18:00', capacity: '', summary: '', paused: '' },
  ];

  function inviteCard(it, mode) {
    const busy = mode === 'submitting' && it.id === 'p1';
    const err = mode === 'action-error' && it.id === 'p1';
    const invited = it.status === 'INVITED';
    const organizer = it.role === 'ORGANIZER' && (it.status === 'ACCEPTED' || it.status === 'ACTIVE');
    let actions = '';
    if (invited) {
      actions = `<div class="xm-oi-actions">
        <button class="btn secondary${busy ? ' busy' : ''}" data-oi="decline" data-id="${it.id}"${busy ? ' disabled' : ''}>${busy ? '正在拒绝…' : '拒绝'}</button>
        <button class="btn primary${busy ? ' busy' : ''}" data-oi="accept" data-id="${it.id}"${busy ? ' disabled' : ''}>${busy ? '正在接受…' : '接受职责'}</button>
      </div>${busy ? '<span class="xm-oi-wait">正在提交，请稍候</span>' : ''}`;
    } else if (organizer) {
      actions = '<span class="xm-oi-sum">要换主办，先邀请对方接受，再由你转交</span>';
    } else {
      actions = `<div class="xm-oi-actions"><button class="btn secondary" data-oi="withdraw" data-id="${it.id}">退出本场职责</button></div>`;
    }
    return `<div class="xm-oi-card">
      <div class="xm-oi-head"><div><span class="xm-oi-event">${esc(it.title)}</span><span class="xm-oi-meta">${esc(it.city)} · ${esc(it.roleLabel)}</span></div><span class="xm-oi-status">${esc(it.statusLabel)}</span></div>
      <span class="xm-oi-note">${esc(it.roleLabel)}：${esc(ROLE_NOTE[it.role] || '')}</span>
      <div class="xm-oi-scope"><span>${esc(it.scope)}</span><span>${esc(it.window)}</span>${it.capacity ? `<span>${esc(it.capacity)}</span>` : ''}</div>
      ${it.paused ? `<span class="xm-oi-paused">${esc(it.paused)}</span>` : ''}
      ${it.summary ? `<span class="xm-oi-sum">${esc(it.summary)}</span>` : ''}
      ${err ? `<div class="banner err" style="margin-top:8px">${I('warn', 16)}<span style="flex:1">这次操作没有完成</span><button class="link" data-oi="retry" data-id="${it.id}">重试</button></div><div class="tiny muted">网络异常，请重试</div>` : ''}
      ${actions}
    </div>`;
  }

  P.page({
    id: 'official-inbox', title: '官方活动邀约', area: '票务 · 活动', route: '/pages/activity/official-inbox/index',
    states: ['normal', 'loading', 'error', 'empty', 'signed-out', 'refreshing', 'submitting', 'action-error'],
    render: ({ state }) => {
      if (state === 'loading') return ui.skeleton('list');
      if (state === 'error') return ui.error({ title: '邀约加载失败', detail: '网络异常，请重试' });
      if (state === 'empty') return gate({ fill: true, art: true, lg: true, title: '暂无待处理的活动职责' });
      if (state === 'signed-out') return ui.signedOut({ title: '登录后查看', detail: '' });
      const list = (state === 'submitting' || state === 'action-error' ? INVITES.slice(0, 1) : INVITES).map((it) => inviteCard(it, state)).join('');
      return `<div class="xm-oi">${state === 'refreshing' ? '<div class="xm-oi-sync" role="status">正在同步最新邀约…</div>' : ''}${list}</div>`;
    },
    bind: (root) => {
      root.addEventListener('click', (e) => {
        const b = e.target.closest('[data-oi]'); if (!b) return;
        const it = INVITES.find((x) => x.id === b.dataset.id) || INVITES[0];
        const action = b.dataset.oi === 'retry' ? 'accept' : b.dataset.oi;
        if (it.role === 'ORGANIZER' && action === 'withdraw') { P.toast('主办需先完成转交才能退出'); return; }
        const isAccept = action === 'accept';
        const organizerInvite = it.role === 'ORGANIZER';
        const title = isAccept ? (organizerInvite ? '接受主办邀约' : '接受本场职责') : (action === 'decline' ? '拒绝本场邀约' : '退出本场职责');
        const msg = organizerInvite
          ? (isAccept ? '接受后会成为本场唯一主办，或成为已接受的候任主办等待受控转交。' : '拒绝会保留在活动审计中。')
          : (isAccept ? '接受后会计入活动履约覆盖。' : '该决定会留在活动审计中，并重新计算履约缺口。');
        P.openDialog({
          title, msg, ok: isAccept ? '确认接受' : '确认', danger: !isAccept,
          then: { toast: isAccept ? '已接受' : '已更新', state: 'normal' },
        });
      });
    },
  });

  const EVENTS = [
    { id: 'oe1', title: '外滩夜行档案', city: '上海', category: '城市探索', st: '报名中', v2: true },
    { id: 'oe2', title: '苏州河胶片计划', city: '全国', category: '', st: '草稿', v2: false },
  ];
  const CASTS = [
    { id: 'b1', title: '夜行集合提醒', mode: '立即发送', aud: '已报名玩家', city: '上海', st: '已发送', reach: '站内已入库 128 · 订阅渠道受理 40 · 明确拒绝 3 · 未提交 12 · 可恢复 6 · 结果不明 1 · 历史待核 0 · 频控未发 2；不代表已读', recover: true },
    { id: 'b2', title: '胶片计划开场', mode: '定时发送', aud: '关注用户', city: '上海', st: '待发送', reach: '站内触达 0 人', recover: false },
  ];

  P.page({
    id: 'official-mine', title: '我发布的', area: '票务 · 活动', route: '/pages/activity/official-mine/index',
    states: ['normal', 'loading', 'error', 'no-permission', 'empty', 'refreshing', 'recover-error', 'stats'],
    render: ({ state }) => {
      if (state === 'loading') return ui.skeleton('list');
      if (state === 'no-permission') return gate({ lg: true, icon: 'lock', title: '无官方发布权限', label: '返回', action: { back: '' } });
      if (state === 'error') return ui.error({ title: '发布记录加载失败' });
      const events = state === 'empty' ? [] : EVENTS;
      const casts = state === 'empty' ? [] : CASTS;
      const ev = events.length
        ? events.map((e) => `<div class="xm-om-card" data-push="official-detail" data-params='{"id":"${e.id}"}' role="button" aria-label="查看${esc(e.title)}详情，${esc(e.st)}">
            <div class="xm-om-row"><span class="xm-om-t">${esc(e.title)}</span><span class="xm-oi-status">${esc(e.st)}</span></div>
            <span class="xm-om-sub">${esc(e.city)}${e.category ? ' · ' + esc(e.category) : ''}</span>
            ${e.v2 ? `<button class="xm-om-link" data-push="official-organizer" data-params='{"id":"${e.id}"}' aria-label="打开${esc(e.title)}的主办控制台">主办控制台 · 发布 / 暂停 / 恢复</button>` : ''}</div>`).join('')
        : ui.empty({ icon: 'calendar', title: '还没发过活动' });
      const bc = casts.length
        ? casts.map((c, i) => `<div class="xm-om-card" data-om="stats" data-i="${i}" role="button" aria-label="查看${esc(c.title)}的触达与点击复盘">
          <div class="xm-om-row"><span class="xm-om-t">${esc(c.title)}</span><span class="xm-oi-status">${esc(c.st)}</span></div>
          <span class="xm-om-sub">${esc(c.mode)} · 发给 ${esc(c.aud)} · ${esc(c.city)}</span>
          <div class="xm-om-stat" data-om-reach>${esc(c.reach)}</div>
          ${c.recover ? `<button class="btn secondary" style="margin-top:8px" data-om="recover" data-i="${i}">安全恢复原投递</button>${state === 'recover-error' && i === 0 ? '<div class="banner err" style="margin-top:8px"><b>这次恢复没有完成</b></div>' : ''}` : ''}</div>`).join('')
        : ui.empty({ icon: 'bell', title: '还没发过通知' });
      return `<div class="xm-om">${state === 'refreshing' ? '<div class="xm-oi-sync" role="status">正在更新发布记录…</div>' : ''}
        <div class="xm-om-sec">我发起的活动 · ${events.length}</div>${ev}
        <div class="xm-om-sec">我发的通知 · ${casts.length}</div>${bc}<div style="height:32px"></div></div>`;
    },
    bind: (root) => {
      root.addEventListener('click', (e) => {
        const b = e.target.closest('[data-om]'); if (!b) return;
        e.stopPropagation();
        if (b.dataset.om === 'recover') {
          P.openDialog({
            title: '安全恢复原投递',
            msg: '只会按原收件人恢复，结果不明或历史待核的不会重发。',
            ok: '确定',
            then: { state: 'stats' },
          });
          return;
        }
        const c = CASTS[+b.dataset.i] || CASTS[0];
        const foot = b.querySelector('[data-om-reach]');
        if (foot) {
          foot.textContent = '正在读取复盘…';
          setTimeout(() => { if (foot.isConnected) foot.textContent = c.reach; }, 600);
        }
      });
    },
  });

  const PAUSE = [
    ['reason', '暂停原因', ['天气或安全原因', '场地或合作商家临时不可用', '活动内容或任务需要修正']],
    ['impactScope', '影响范围', ['全部已报名玩家', '部分节点或任务', '尚未报名的玩家']],
    ['alternativePlan', '替代方案', ['恢复后按原计划继续', '改期，时间另行通知', '暂无替代方案，恢复前不开放']],
    ['notificationPlan', '通知策略', ['站内通知全部已报名玩家', '主办方另行发布公告', '影响较小，暂不单独通知']],
  ];
  const CONFIRM = {
    schedule: {
      title: '发布「外滩夜行档案」？',
      msg: '通过发布检查后对报名可见，按设定的报名与开始时间自动推进。任务、绑定点位与履约需求一并生效。排期后活动详情对玩家可见；之后需要停下只能用暂停。此操作不可撤销，发布后无法退回草稿。',
      ok: '发布活动', danger: true,
      doneTitle: '活动已发布', doneText: '已按平台最新记录刷新。',
    },
    pause: {
      title: '暂停「外滩夜行档案」？',
      msg: '暂停后玩家侧显示活动已暂停，通知策略记为待执行。暂停期间不能报名、到达证据不计入、承接方不能变更履约；原定结束时间不变。填写的通知策略不会自动群发，状态记为「待执行」，需要按策略另行通知。',
      ok: '暂停活动', danger: true,
      doneTitle: '活动已暂停', doneText: '已按平台最新记录刷新。',
    },
    resume: {
      title: '恢复「外滩夜行档案」？',
      msg: '平台会先重新做发布检查，不通过会拒绝恢复并给出原因。恢复后活动按当前时间回到对应阶段。如果活动已过结束时间，会转入待结算而不是恢复运行。',
      ok: '恢复活动', danger: false,
      doneTitle: '活动已恢复', doneText: '已按平台最新记录刷新。',
    },
  };

  function pauseForm(showError) {
    return PAUSE.map(([key, label, presets]) => `<div style="margin-top:14px"><div class="xm-oo-meta" style="margin-top:0">${label}</div><div>${presets.map((p) => `<button type="button" class="xm-oo-chip" data-oo-key="${key}" data-oo-preset="${esc(p)}">${esc(p)}</button>`).join('')}</div><textarea data-oo-extra="${key}" maxlength="200" placeholder="补充说明（没有合适选项时必填）" aria-label="${label}补充说明"></textarea></div>`).join('')
      + (showError ? '<div class="banner err" style="margin-top:10px"><b>还不能提交</b><div>暂停的原因、影响范围、替代方案和通知策略都要选一项或写几句</div></div>' : '');
  }

  P.page({
    id: 'official-organizer', title: '主办控制台', area: '票务 · 活动', route: '/pages/activity/official-organizer/index',
    states: ['ready', 'loading', 'missing', 'denied', 'error', 'account', 'blocked', 'unknown', 'paused', 'form-error', 'submitting', 'success', 'recovery'],
    sheets: {
      privacy: () => `<h4>隐私保护</h4><div class="pad"><div class="small">仅在你使用对应功能时收集必要信息</div><div class="small" style="margin-top:8px">可随时在「设置 · 隐私与定位」中撤回授权</div></div><div class="dock-legal"><p class="legal-pin">继续即表示同意 <button class="link" data-push="legal">《用户服务协议》</button> <button class="link" data-push="legal">《隐私保护指引》</button></p><button class="btn primary" data-toast="已同意并继续" data-close>同意并继续</button><button class="btn secondary" data-close>暂不同意</button></div>`,
    },
    render: ({ state }) => {
      if (state === 'loading') return gate({ spin: true, title: '正在确认主办身份' });
      if (state === 'missing') return gate({ icon: 'info', title: '链接已失效', label: '返回', action: { back: '' } });
      if (state === 'denied') return gate({ icon: 'lock', title: '只有本场主办方可以使用控制台', sub: '只有本场主办方可以使用控制台', label: '返回', action: { back: '' } });
      if (state === 'error') return gate({ title: '控制台加载失败', sub: '网络没连上，请重试', label: '重试', retry: true, action: { state: 'ready' } });
      if (state === 'account') return ui.error({ title: '控制台加载失败', detail: '账号状态已变化，请重新加载' });
      const paused = state === 'paused';
      const published = paused || state === 'success';
      const head = `<div class="xm-oo-card"><div class="xm-om-row"><span class="xm-oo-title">外滩夜行档案</span><span class="xm-oi-status">${paused ? '已暂停' : '正常运行'}</span></div><span class="xm-oo-meta">生命周期：${paused ? '已暂停' : published ? '已排期' : '草稿'}</span>${paused ? '<span class="xm-oo-meta">暂停原因：天气或安全原因</span>' : ''}</div>`;
      const recovery = state === 'recovery' ? `<div class="xm-oo-card" role="status"><span class="xm-oo-title">发布活动</span><span class="xm-oo-meta">原请求结果待确认；输入已保留，请查询或按原请求重试</span><button class="link" data-toast="请求号已复制">复制请求号</button><div class="gap8" style="margin-top:10px"><button class="btn secondary" data-oo="query">查询原请求</button><button class="btn secondary" data-oo="retry-cmd">按原输入重试</button><button class="btn secondary" data-oo="cancel-cmd">终止尚未执行的请求</button></div><span class="xm-oo-hint">终止只针对未执行的原请求；已经提交的业务不会撤销。</span></div>` : '';
      const success = state === 'success' ? '<div class="xm-oo-card" role="status"><span class="xm-oo-title">活动已发布</span><span class="xm-oo-meta">已按平台最新记录刷新。</span></div>' : '';
      let check = '<div class="small">通过发布检查后对报名可见。</div><div class="small" style="margin-top:6px">发布检查已通过。</div>';
      let scheduleDisabled = false;
      let scheduleHint = '';
      if (state === 'blocked') {
        check = '<div class="small">通过发布检查后对报名可见。</div><div class="small" style="margin-top:6px">发布检查未通过，需先处理：</div><div class="banner err" style="margin-top:8px">缺少任务</div>';
        scheduleDisabled = true;
      } else if (state === 'unknown') {
        check = '<div class="small">发布检查结果加载失败，请下拉刷新后再试。</div>';
        scheduleDisabled = true;
        scheduleHint = '活动状态加载失败，请刷新后再操作';
      } else if (paused || state === 'success') {
        scheduleHint = '活动已发布，只有草稿需要发布';
        scheduleDisabled = true;
      }
      const scheduleBtn = `<button class="btn primary${state === 'submitting' ? ' busy' : ''}" data-oo="schedule"${scheduleDisabled ? ' disabled aria-disabled="true"' : ''}>${state === 'submitting' ? '' : '发布活动'}</button>${scheduleHint ? `<div class="tiny muted" style="margin-top:8px">${scheduleHint}</div>` : ''}`;
      const pauseBlock = paused
        ? `<div class="xm-oo-meta" style="margin-top:0">风险处理说明</div><textarea id="oo-resume" maxlength="200" placeholder="说明暂停原因已如何处理" aria-label="风险处理说明"></textarea><div style="margin-top:12px"><button class="btn primary" data-oo="resume">恢复活动</button></div>`
        : `${pauseForm(state === 'form-error')}<div style="margin-top:12px"><button class="btn danger" data-oo="pause">暂停活动</button></div>`;
      const attend = `<div class="xm-oo-sec">赛事联络与到场签到</div><div class="xm-oo-card">
        <span class="xm-oo-meta" style="margin-top:0">主办值班 · 活动当天</span>
        <span class="xm-oo-meta">签到窗口：尚未配置（北京时间）</span>
        <span class="xm-oo-hint">拨号不代表已接听或救援已受理；不上传你的位置。保险不是参与必要条件。</span>
        <div class="xm-oo-meta">我已确认以上岗位电话可公开，并负责其有效性</div>
        <button class="btn secondary" style="margin-top:8px" data-toast="已保存联系与签到配置">保存联系与签到配置</button>
        <input aria-label="完整签到码" placeholder="完整签到码（不是号码布）" style="width:100%;margin-top:8px;min-height:44px;border:0;border-radius:12px;background:var(--strong);color:var(--ink);padding:0 12px">
        <div class="xm-oi-actions"><button class="btn secondary" data-sheet="privacy">扫描候选码</button><button class="btn secondary" data-toast="请使用完整的本场签到码，不是号码布或核销码">核验到场签到</button></div>
      </div>`;
      return `<div class="xm-oo">${recovery}${head}${success}
        <div class="xm-oo-sec">发布活动</div><div class="xm-oo-card">${check}<div style="margin-top:12px">${scheduleBtn}</div></div>
        <div class="xm-oo-sec">暂停与恢复</div><div class="xm-oo-card">${pauseBlock}</div>
        ${attend}</div>`;
    },
    bind: (root, ctx) => {
      const picked = {};
      root.addEventListener('click', (e) => {
        const pre = e.target.closest('[data-oo-preset]');
        if (pre) {
          const key = pre.dataset.ooKey;
          const on = pre.classList.toggle('sel');
          root.querySelectorAll(`[data-oo-key="${key}"]`).forEach((n) => { if (n !== pre) n.classList.remove('sel'); });
          picked[key] = on ? pre.dataset.ooPreset : '';
          return;
        }
        const b = e.target.closest('[data-oo]'); if (!b || b.disabled) return;
        const action = b.dataset.oo;
        if (action === 'query') { P.toast('已查询原请求'); return; }
        if (action === 'retry-cmd') { P.toast('已按原输入重试'); return; }
        if (action === 'cancel-cmd') { P.toast('已终止尚未执行的请求'); return; }
        if (action === 'schedule' && (ctx.state === 'blocked' || ctx.state === 'unknown')) {
          P.toast(ctx.state === 'blocked' ? '发布检查未通过，先处理阻塞项' : '发布检查加载失败，请先刷新');
          return;
        }
        if (action === 'pause') {
          const missing = PAUSE.some(([key]) => {
            const extra = (root.querySelector(`[data-oo-extra="${key}"]`) || {}).value || '';
            return !(picked[key] || extra.trim());
          });
          if (missing) { P.toast('暂停的原因、影响范围、替代方案和通知策略都要选一项或写几句'); return; }
        }
        if (action === 'resume') {
          const reason = ((root.querySelector('#oo-resume') || {}).value || '').trim();
          if (!reason) { P.toast('恢复必须填写风险处理说明'); return; }
        }
        const c = CONFIRM[action]; if (!c) return;
        P.openDialog({
          title: c.title, msg: c.msg, ok: c.ok, danger: c.danger, icon: c.danger ? 'warn' : 'ok',
          then: { state: action === 'pause' ? 'paused' : action === 'resume' ? 'ready' : 'success', toast: c.doneTitle },
        });
      });
    },
  });
})(window.Proto);
