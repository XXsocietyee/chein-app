/* ticketing-b · 我的订单 (subpackageMember/order → scene-member-order-history), 订单详情 (orderinfo → scene-member-order-detail),
   取消并退款 (order.cancel-refund flow: reasons + amounts + confirm + result). */
(function (P) {
  const B = P.ticketingB;
  const { ui } = P;
  const I = P.icon;
  const A = ui.attrs;
  const esc = P.esc;
  const S = B.orderStatus;

  const TABS = [['全部', null], ['待支付', 'pending_payment'], ['未开始', 'not_started'], ['进行中', 'in_progress'], ['已完成', 'completed'], ['退款中', 'refunding'], ['退款成功', 'refunded'], ['不可退款', 'non_refundable'], ['人工售后', 'manual_refund']];
  const OL = { tab: 0 };
  const modeCls = (m) => (m === '自由探索' ? ' green' : m === '活动' ? ' plain' : '');

  /* ---------- actions shared by list + detail ---------- */
  function rerender() { const top = B.top(); if (top) P.nav.setState(top.__tbState || currentState()); }
  function currentState() { const h = location.hash.match(/state=([\w-]+)/); return h ? h[1] : 'normal'; }
  B.act('order-cancel', (el, d) => { const o = B.order(d.id); o.status = 'cancelled'; setTimeout(rerender, 60); });
  B.act('order-cancel-free', (el, d) => { const o = B.order(d.id); o.status = 'cancelled'; setTimeout(rerender, 60); });
  B.act('order-pay', (el, d) => {
    const o = B.order(d.id);
    if (el.classList.contains('busy')) return;
    el.classList.add('busy');
    const label = el.textContent; el.textContent = '支付中...';
    setTimeout(() => {
      el.classList.remove('busy'); el.textContent = label;
      o.status = 'not_started';
      rerender();
      P.openDialog({ title: '支付成功', msg: '票已放入票夹，可随时出示入场码', ok: '去票夹', cancel: '留在本页', then: { push: 'ticket-wallet' } });
    }, 1100);
  });
  const cancelDialog = (o) => ({
    title: '取消这个待支付订单？', msg: '订单关闭，不再保留名额。此操作不可撤销，需要时请重新下单。', ok: '取消订单', danger: true, cancel: '再想想',
    then: { tb: 'order-cancel', id: o.id, toast: '已取消' },
  });
  const freeDialog = (o) => ({
    title: '取消报名？', msg: '本单未收取费用，取消后报名资格失效。名额释放，需要时请重新报名；此操作不可撤销，取消后这张票作废。', ok: '取消报名', danger: true, cancel: '再想想',
    then: { tb: 'order-cancel-free', id: o.id, toast: '已取消报名' },
  });

  /* ======================= 我的订单 order-list ======================= */
  function orderCard(o) {
    const s = S[o.status];
    let acts = '';
    if (o.status === 'pending_payment') acts = `<button${A({ dialog: cancelDialog(o) })} aria-label="取消订单">取消</button><button class="pri" data-tb="order-pay" data-id="${o.id}" aria-label="去支付">去支付</button>`;
    else if (o.status === 'not_started' || o.status === 'in_progress') {
      acts = (o.status === 'not_started' ? (o.free ? `<button${A({ dialog: freeDialog(o) })} aria-label="取消报名">取消</button>` : `<button${A({ push: 'refund', params: { id: o.id } })} aria-label="取消并退款">退款</button>`) : '')
        + `<button${A({ push: 'order-detail', params: { id: o.id } })} aria-label="查看详情">详情</button>`;
    } else if (o.status === 'manual_refund') acts = `<button${A({ push: 'order-detail', params: { id: o.id } })} aria-label="查看处理进度">进度</button>`;
    else if (o.status === 'refunding' || o.status === 'refunded') acts = `<button${A({ push: 'order-detail', params: { id: o.id } })} aria-label="查看退款详情">退款详情</button>`;
    else acts = `<button${A({ push: 'order-detail', params: { id: o.id } })} aria-label="查看详情">详情</button>`;
    const amtLabel = o.status === 'pending_payment' ? '待付款' : '实付款';
    return `<div class="ticketing-b-ob ticketing-b-ins" data-ob="${o.id}"${A({ push: 'order-detail', params: { id: o.id } })}>
      <div class="con"><div class="tu" style="background-image:url(${o.img})"></div><div class="inf">
        <div class="head"><span class="mode${modeCls(o.mode)}">${esc(o.mode)}</span><span class="st ticketing-b-tone-${s.tone}">${s.text}</span></div>
        <div class="name">${esc(o.title)}</div>
        <div class="time">${I('clock', 12)}${esc(o.when)}</div>
        ${o.addr ? `<div class="addr"${A({ asheet: B.mapSheet(o.addr) })} role="button" aria-label="在地图中打开 ${esc(o.addr)}">${I('pin', 12)}${esc(o.addr)}</div>` : ''}
      </div></div>
      <div class="bot"><span class="amt">${amtLabel}：<b>${B.money0(B.paid(o) - o.pointYuan)}</b></span><span class="acts">${acts}</span></div></div>`;
  }
  P.page({
    id: 'order-list', title: '我的订单', area: '订单与退款', route: '/subpackageMember/order/order',
    states: ['normal', 'loading', 'empty', 'error', 'partial', 'signed-out', 'no-permission'],
    refs: { normal: 'D04-order-card-fix', empty: 'D01-order-empty', loading: 'D05-order-loading' },
    nav: { title: '', right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '我的发票', push: 'invoice-list' }, { t: '优惠券', push: 'coupon-wallet' }, { t: '票夹', push: 'ticket-wallet' }, { t: '联系客服', sheet: 'cs' }] } } }] },
    sheets: { cs: B.csSheet },
    render: ({ state }) => {
      const head = `<div class="ticketing-b-lt">我的订单</div>`;
      const chips = ui.chips(TABS.map((t) => t[0]), state === 'normal' || state === 'partial' ? OL.tab : 0);
      if (state === 'signed-out') return head + chips + ui.signedOut({ title: '登录后查看订单', detail: '登录后同步你的报名与购票记录' });
      if (state === 'no-permission') return head + ui.noPermission({ title: '当前身份不能查看订单', detail: '商家身份没有游玩订单，切换到玩家身份后查看', action: { label: '去我的项目', on: { push: 'my-projects' } } });
      if (state === 'loading') return head + chips + '<div style="height:14px"></div>' + ui.skeleton('list');
      if (state === 'error') return head + chips + ui.error({ title: '订单加载失败', detail: '网络开小差了，请稍后重试' });
      if (state === 'empty') return head + chips + ui.empty({ icon: 'ticket', title: '还没有城市路线订单', detail: '报名活动或购买主题后，订单会出现在这里', action: { label: '去发现城市路线', on: { push: 'topic-list' } } });
      return `${head}${chips}<div style="height:14px"></div>
        ${state === 'partial' ? `<div class="banner err">${I('warn', 16)}订单刷新失败<button class="link" style="margin-left:auto" data-busy data-busy-then='{"state":"normal"}'>重试</button></div>` : ''}
        <div data-olist>${B.orders.map(orderCard).join('')}</div>
        <div data-oempty hidden>${ui.empty({ icon: 'tray', title: '当前筛选暂无订单', action: { label: '查看全部订单', primary: false, on: { tb: 'ol-all' } } })}</div>
        <div class="ticketing-b-endnote" data-oend>没有更多订单了</div>`;
    },
    bind: (root, ctx) => {
      root.__tbState = ctx.state;
      const chips = root.querySelector('.chips');
      if (!chips) return;
      const apply = (i) => {
        OL.tab = i;
        const key = TABS[i][1]; let n = 0;
        root.querySelectorAll('[data-ob]').forEach((c) => { const on = !key || B.order(c.dataset.ob).status === key; c.hidden = !on; if (on) n++; });
        const em = root.querySelector('[data-oempty]'); if (em) em.hidden = n > 0;
        const end = root.querySelector('[data-oend]'); if (end) end.hidden = n === 0;
      };
      chips.querySelectorAll('button').forEach((b, i) => b.addEventListener('click', () => {
        if (ctx.state === 'loading' || ctx.state === 'error') { P.toast('加载完成后可筛选'); return; }
        if (ctx.state !== 'normal' && ctx.state !== 'partial') { P.toast('登录后可筛选订单'); return; }
        apply(i);
      }));
      B.act('ol-all', () => chips.querySelector('button').click());
      if (ctx.state === 'normal' || ctx.state === 'partial') apply(OL.tab);
    },
  });

  /* ======================= 订单详情 order-detail ======================= */
  const STATE_TO_STATUS = { pending: 'pending_payment', 'in-progress': 'in_progress', done: 'completed', refunding: 'refunding', refunded: 'refunded', closed: 'cancelled', 'non-refundable': 'non_refundable', manual: 'manual_refund' };
  function timeline(o, st) {
    const paid = !['pending_payment', 'cancelled'].includes(st);
    const rows = [['订单已创建', '12月10日 19:00', 'done']];
    if (!paid) { rows.push(st === 'cancelled' ? ['订单已取消', '12月10日 19:12', 'done'] : ['等待支付', '剩余 14:32', 'current']); return rows; }
    rows.push([o.free ? '免费报名成功' : '付款成功', '12月10日 19:01', 'done']);
    if (st === 'in_progress' || st === 'completed') rows.push(['首次扫码成功', '12月12日 19:31', 'done']);
    if (st === 'refunding' || st === 'refunded') { rows.push(['提交退款申请', '12月11日 09:20', 'done']); rows.push([st === 'refunded' ? '退款成功' : '正在退款', st === 'refunded' ? '12月11日 15:02' : '预计 1–3 个工作日', st === 'refunded' ? 'done' : 'current']); return rows; }
    if (st === 'manual_refund') { rows.push(['申请人工售后', '11月29日 10:02', 'done']); rows.push(['客服核对中', '', 'current']); return rows; }
    if (st === 'completed') rows.push(['完成路线', '12月12日 21:18', 'done']);
    else if (st === 'in_progress') rows.push(['完成路线', '', 'todo']);
    else rows.push(['开场 · 出示入场码', '12月12日 19:30', 'todo']);
    return rows;
  }
  const row = (k, v, on, cls) => `<div class="ticketing-b-row${on ? ' tap' : ''}${cls ? ' ' + cls : ''}"${on ? A(on) : ''}><span>${k}</span><span>${v}</span></div>`;
  const DT = { invite: false, consent: 'idle', follow: false, join: false };

  P.page({
    id: 'order-detail', title: '订单详情', area: '订单与退款', route: '/subpackageMember/orderinfo/orderinfo',
    states: ['normal', 'pending', 'in-progress', 'done', 'expired', 'refunding', 'refunded', 'closed', 'non-refundable', 'manual', 'loading', 'error', 'signed-out', 'missing-param'],
    nav: (ctx) => { const o = B.order(ctx.params.id); return { title: '', clear: true, right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '复制订单号', tb: 'copy', text: o.no, label: '订单号已复制' }, { t: '查看票夹', push: 'ticket-wallet' }, { t: '联系客服', sheet: 'cs' }] } } }] }; },
    sheets: {
      cs: B.csSheet,
      team: (ctx) => `<h4>队伍人数</h4><div class="pad small muted" style="margin:-6px 0 10px;text-align:center">选好人数后会立即建队，${DT.invite ? '仅邀请的人可加入' : '同场次玩家都能申请加入'}</div>${[2, 3, 4, 6].map((n) => `<div class="opt"${A({ push: 'team-create', params: { size: n, order: ctx.params.id || 'o1' } })}><span class="ic">${I('people', 20)}</span><div><b>${n} 人队</b><span>${n === 2 ? '适合约会、双人搭档' : n === 6 ? '最多 6 人，适合团建' : '推荐人数'}</span></div></div>`).join('')}`,
      seats: (ctx) => { const o = B.order(ctx.params.id); return `<h4>同行席位 · ${o.qty} 人票</h4><div class="group">${ui.cell({ icon: 'person', title: '我（探索者）', sub: '已领取 · 本人', chev: false, on: { toast: '本人席位' } })}${ui.cell({ icon: 'person', title: '席位 2', sub: '待领取 · 发给同伴后对方即可入场', on: { sheet: 'share' } })}</div><div class="pad" style="margin-top:14px"><button class="btn primary" data-sheet="share">${I('share', 16)}把席位发给同伴</button></div>`; },
      stamp: () => `<h4>探店图鉴</h4><div class="pad gap12" style="text-align:center"><div class="muted small">集齐 5 枚印章，解锁「外滩夜行」限定徽章</div><button class="btn primary" data-push="badges">查看徽章墙</button></div>`,
    },
    render: ({ state, params }) => {
      const o = B.order(params.id || 'o1');
      if (state === 'loading') return `<div style="margin-top:-106px">${ui.skeleton('detail')}</div>`;
      if (state === 'error') return ui.error({ title: '订单暂不可查看', detail: '网络异常，请稍后重试', label: '重试' });
      if (state === 'signed-out') return ui.signedOut({ title: '订单暂不可查看', detail: '登录后查看这笔订单' });
      /* State gap (account area): a stale link, a deleted order, or an order that belongs to another account. */
      if (state === 'missing-param') return ui.empty({ icon: 'search', title: '找不到这笔订单', detail: '链接已失效，或这笔订单不属于当前账号', action: { label: '查看我的订单', on: { push: 'order-list' } } });
      const st = state === 'expired' ? 'completed' : (STATE_TO_STATUS[state] || o.status);
      const s = S[st];
      const paid = !['pending_payment', 'cancelled'].includes(st);
      const total = B.paid(o); const wechat = total - o.pointYuan;
      const tone = s.tone === 'mute' ? '' : s.tone;
      const refundRows = (st === 'refunding' || st === 'refunded' || st === 'manual_refund');
      const invoice = st === 'refunded' || st === 'cancelled' || st === 'pending_payment' || o.free ? null
        : st === 'refunding' ? 'paused' : st === 'completed' ? 'issued' : 'can';
      const sec = (t) => `<div class="ticketing-b-sec">${t}</div>`;
      let h = `<div class="ticketing-b-hero" style="background-image:url(${o.img})"><div class="tx">
          <div class="amt">${B.money(st === 'pending_payment' ? wechat : wechat)}</div><div class="tt" data-hero-title>${esc(o.title)}</div><div class="wh">${esc(o.when)}</div>
          <span class="ticketing-b-pill ${tone}">${s.text}</span></div></div>`;
      h += `<div class="ticketing-b-notice"><div class="h"><b>${s.title}</b><span class="ticketing-b-tone-${s.tone} small">${s.text}</span></div><p>${s.sub}</p></div>`;
      h += sec('订单明细') + `<div class="ticketing-b-rows">${row('订单号', `${o.no}`, { tb: 'copy', text: o.no, label: '订单号已复制' })}${row('票种', `${esc(o.ticket)} × ${o.qty}`)}${row('日期与时间', esc(o.when))}${o.addr ? row('集合点', `${esc(o.addr)} <span class="lnk">· 查看</span>`, { asheet: B.mapSheet(o.addr) }) : ''}</div>`;
      h += sec(o.free ? '费用明细' : '支付明细') + `<div class="ticketing-b-rows">${row('票价', `${B.money(o.price)} × ${o.qty}`)}${o.pointYuan ? row(`积分抵扣（${o.points} 积分）`, '-' + B.money(o.pointYuan), { push: 'points-history' }) : ''}${o.free ? '' : row(paid ? '微信实付' : '微信待付', B.money(wechat))}${row('合计', B.money(wechat), null, 'total')}${st === 'refunded' ? row('退款', B.money(wechat)) : ''}</div>`;
      if (refundRows) {
        const stage = st === 'refunded' ? ['已到账', 'ok'] : st === 'manual_refund' ? ['客服核对中', 'mute'] : ['平台审核中', 'warn'];
        h += sec(st === 'manual_refund' ? '售后进度' : '退款进度') + `<div class="ticketing-b-rows">${row('进度', `<span class="ticketing-b-tone-${stage[1]}">${stage[0]}</span>`)}${row('申请时间', st === 'manual_refund' ? '11月29日 10:02' : '12月11日 09:20')}${row('退款原因', esc(o.reason || '场次临时取消'))}${row('退款金额', B.money(wechat) + (o.points ? ` + ${o.points} 积分` : ''))}${row('退回方式', '原路退回微信零钱')}</div>`;
      }
      if (paid && o.team && (st === 'not_started' || st === 'in_progress')) {
        h += sec('和队友一起出发') + `<div class="ticketing-b-rows"><div class="ticketing-b-row" style="display:block;color:var(--ink2);font-size:13px">组队与否不影响活动举行，也不改变订单与退款规则。${st === 'in_progress' ? '<br>场次已开始，只能建仅邀请队伍。' : ''}</div>
          ${st === 'in_progress' ? '' : `<div class="ticketing-b-row"><span style="color:var(--ink)">仅邀请可加入</span><button class="toggle${DT.invite ? ' on' : ''}" data-tb="od-invite" aria-label="仅邀请可加入" aria-pressed="${DT.invite}"></button></div>`}
          ${row('<span style="color:var(--ink)">叫上队友</span>', I('chev', 14), { sheet: 'team' })}</div>`;
      }
      h += sec('订单进度') + `<div class="ticketing-b-tl">${timeline(o, st).map(([t, tm, c]) => `<div class="st ${c}"><span class="dot"></span><div><div class="tt">${t}</div>${tm ? `<div class="tm">${tm}</div>` : ''}</div></div>`).join('')}</div>`;
      if (st === 'completed' || st === 'in_progress') {
        const cs = DT.consent;
        h += sec('商家消息') + `<div class="ticketing-b-rows"><div class="ticketing-b-check${cs === 'saved' || cs === 'saving' ? ' on' : ''}" data-tb="od-consent" role="checkbox" aria-checked="${cs === 'saved'}"><span class="bx">${cs === 'saved' || cs === 'saving' ? I('check', 14) : ''}</span><span>接收「${esc(o.org)}」的活动消息（站内消息，可随时在设置里退订）</span></div>
          ${cs === 'saving' ? '<div class="ticketing-b-row small muted">正在保存…</div>' : cs === 'saved' ? `<div class="ticketing-b-row small"><span class="ticketing-b-tone-ok">已同意，可在设置里随时退订</span><button class="link small" data-push="settings">去设置</button></div>` : ''}</div>`;
      }
      if (paid) h += sec(o.free ? '报名信息' : '支付信息') + `<div class="ticketing-b-rows">${row(o.free ? '报名时间' : '支付时间', '2026-12-10 19:01:22')}${o.free ? '' : row('支付方式', o.pointYuan ? '微信支付 + 积分' : '微信支付')}${o.free ? '' : row('微信交易单号', '4200002613202612' + o.id.slice(1) + '7781', { tb: 'copy', text: '4200002613202612' + o.id.slice(1) + '7781', label: '交易单号已复制' })}</div>`;
      if (paid && o.qty > 1 && ['not_started', 'in_progress'].includes(st)) h += sec('同行席位') + `<div class="ticketing-b-rows">${row('管理席位', `<span class="lnk">${o.qty} 人票</span>`, { sheet: 'seats' })}</div>`;
      if (invoice) {
        const label = { can: '未申请', paused: '退款核对中', issued: '已开具' }[invoice];
        h += sec('发票') + `<div class="ticketing-b-rows">${row('开票状态', label)}${invoice === 'issued' ? row('发票号', '26312000000041183572', { tb: 'copy', text: '26312000000041183572', label: '发票号已复制' }) : ''}${invoice === 'can' ? row('申请开票', '<span class="lnk">去申请</span>', { push: 'invoice-apply', params: { order: o.id } }) : row('发票申请', '<span class="lnk">查看申请</span>', { push: 'invoice-detail', params: { id: invoice === 'issued' ? 'i2' : 'i5' } })}</div>`;
      }
      h += sec('报名人信息') + `<div class="ticketing-b-rows">${row('姓名', '探索者', { push: 'address-list' })}${row('手机', '138****0000')}${row('报名日期', '12月10日')}</div>`;
      if (paid || st === 'non_refundable') {
        h += sec('凭证与有效期') + `<div class="ticketing-b-rows">${o.qty > 1 && /亲子/.test(o.ticket) ? row('亲子票', '1 大 1 小同享') : ''}${st === 'in_progress' || st === 'completed' ? row('核销时间', '12月12日 19:31') : ''}${row(o.mode === '自由探索' ? '可玩至' : '权益到期', o.mode === '自由探索' ? '12月26日 23:59' : '12月12日 23:59')}${state === 'expired' ? row('票夹', '已过期，票夹不再显示') : st === 'completed' ? row('票夹', '已通关，仍可查看记录') : ''}</div>`;
      }
      if (st === 'completed' || st === 'in_progress') {
        h += sec('权益明细') + `<div class="ticketing-b-rows">${[['第一章 · 老码头', '已核销'], ['第二章 · 外白渡桥', st === 'completed' ? '已核销' : '未开始'], ['第三章 · 和平饭店', st === 'completed' ? '已核销' : '未开始']].map(([a, b]) => row(a, `<span class="${b === '已核销' ? 'ticketing-b-tone-ok' : 'ticketing-b-tone-mute'}">${b}</span>`, { push: 'poi-detail', params: { name: a } })).join('')}</div>`;
      }
      if (st === 'completed') {
        h += sec('探店图鉴') + `<div class="ticketing-b-stamps">${[['老码头咖啡', 1], ['外白渡桥', 1], ['和平饭店', 1], ['光陆大楼', 1], ['滇池路书店', 0], ['益丰外滩源', 0]].map(([n, on]) => `<button class="${on ? 'on' : ''}" data-sheet="stamp">${I(on ? 'star' : 'lock', 18)}<b>${n}</b>${on ? '已收集' : '未收集'}</button>`).join('')}</div><div class="ticketing-b-endnote" style="margin:8px 0 0">已收集 4/6</div>`;
        h += sec('通关奖励') + `<div class="ticketing-b-rows">${row(`${I('tb-coin', 16)} 城瘾积分`, '<span class="ticketing-b-tone-ok">+120</span>', { push: 'points-history' })}${row(`${I('medal', 16)} 「夜行者」徽章`, '已发放', { push: 'badges' })}${row(`${I('gift', 16)} 老码头咖啡 · 到店立减10元`, '已放入优惠券', { push: 'coupon-wallet' })}</div>`;
        h += sec('下次再来') + `<div class="ticketing-b-rows"><div class="ticketing-b-row"><span style="color:var(--ink)">${esc(o.org)}</span><span class="row" style="gap:8px"><button class="btn small ${DT.follow ? 'secondary' : 'primary'}" data-tb="od-follow">${DT.follow ? '已关注' : '关注主办俱乐部'}</button><button class="btn small secondary"${A({ push: 'club-apply', params: { club: o.org } })}>加入俱乐部</button></span></div>${row('下一期 · 12月26日 外滩夜行（跨年场）', '<span class="lnk">去看看</span>', { push: 'activity-detail', params: { id: 'a1' } })}</div>`;
      }
      h += sec(o.free ? '报名与客服' : '退款与客服') + `<div class="ticketing-b-rows"><div class="ticketing-b-row" style="display:block;font-size:13px">${st === 'non_refundable' ? '已过退款截止时间（开场前 24 小时），不可自助退款。' : o.free ? '本单未收取费用。如需咨询报名安排，请联系客服。' : '开场前 24 小时（12月11日 19:30）前可申请全额退款，现金原路退回、积分返还账户。'}<div class="small faint" style="margin-top:6px">主办方：${esc(o.org)}</div></div></div>`;
      let danger = '';
      if (st === 'pending_payment') danger = `<button class="btn danger"${A({ dialog: cancelDialog(o) })}>取消订单</button>`;
      else if (st === 'not_started') danger = o.free ? `<button class="btn danger"${A({ dialog: freeDialog(o) })}>取消报名</button>` : `<button class="btn danger"${A({ push: 'refund', params: { id: o.id } })}>取消并退款</button>`;
      else if (st === 'non_refundable') danger = `<button class="btn secondary"${A({ push: 'refund', params: { id: o.id }, pstate: 'closed' })}>申请人工售后</button>`;
      h += `<div class="ticketing-b-sec2">${danger}<div class="pair"><button class="btn secondary" data-sheet="cs">联系客服</button><button class="btn secondary" data-tb="copy" data-text="${o.no}" data-label="订单号已复制">复制订单号</button></div></div>`;
      let cta = '';
      if (st === 'pending_payment') cta = `<button class="btn primary" data-tb="order-pay" data-id="${o.id}">去支付 ${B.money(wechat)}</button>`;
      else if (st === 'completed') cta = `<button class="btn primary"${A({ push: 'roam-history', params: { order: o.id } })}>查看记录</button>`;
      else if (st === 'not_started' || st === 'in_progress') cta = `<button class="btn primary" data-push="ticket-wallet">${I('ticket', 17)}查看票夹</button>`;
      else if (st === 'refunding' || st === 'refunded' || st === 'cancelled') cta = `<button class="btn secondary"${A({ push: 'activity-detail', params: { id: 'a1' } })}>再次报名</button>`;
      return h + (cta ? `<div class="ticketing-b-foot">${cta}</div>` : '<div style="height:40px"></div>');
    },
    bind: (root, ctx) => {
      root.__tbState = ctx.state;
      B.act('od-invite', (el) => { DT.invite = !DT.invite; el.classList.toggle('on', DT.invite); el.setAttribute('aria-pressed', String(DT.invite)); P.toast(DT.invite ? '接下来建的队伍仅邀请可加入' : '接下来建的队伍公开可申请'); });
      B.act('od-consent', () => {
        if (DT.consent === 'saving') return;
        if (DT.consent === 'saved') { DT.consent = 'idle'; P.toast('已退订商家消息'); P.nav.setState(ctx.state); return; }
        DT.consent = 'saving'; P.nav.setState(ctx.state);
        setTimeout(() => { DT.consent = 'saved'; const top = B.top(); if (top && top.dataset.page === 'order-detail') P.nav.setState(top.__tbState || 'normal'); }, 800);
      });
      B.act('od-follow', (el) => { DT.follow = !DT.follow; el.textContent = DT.follow ? '已关注' : '关注主办俱乐部'; el.classList.toggle('primary', !DT.follow); el.classList.toggle('secondary', DT.follow); P.toast(DT.follow ? '已关注主办俱乐部' : '已取消关注'); });
    },
  });

  /* ======================= 取消并退款 refund ======================= */
  const REASONS = ['行程有变，去不了了', '买错场次或票种', '天气原因', '同伴无法参加', '活动内容与预期不符', '其他原因'];
  const RF = { reason: -1, qty: 0, note: '' };
  function refundCalc(o, qty) {
    const per = o.price; const gross = per * qty;
    const pointsBack = Math.round(o.points * qty / o.qty);
    const pointYuan = Math.round(o.pointYuan * qty / o.qty * 100) / 100;
    return { gross, fee: 0, pointsBack, cash: gross - pointYuan };
  }
  P.page({
    id: 'refund', title: '取消并退款', area: '订单与退款', route: '/subpackageMember/orderinfo/orderinfo',
    states: ['normal', 'submitting', 'success', 'failed', 'closed', 'loading', 'error', 'signed-out'],
    nav: { title: '取消并退款' },
    sheets: { cs: B.csSheet, rules: () => `<h4>退款规则</h4><div class="pad gap12 small muted"><p style="margin:0">· 开场前 24 小时前申请：全额退款，无手续费。</p><p style="margin:0">· 开场前 24 小时内：不可自助退款，可申请人工售后。</p><p style="margin:0">· 积分抵扣部分按比例返还积分账户；现金原路退回，1–3 个工作日到账。</p><p style="margin:0">· 已领取同行席位的同伴会同时失去游玩资格。</p><button class="btn primary" data-close>知道了</button></div>` },
    render: ({ state, params }) => {
      const o = B.order(params.id || 'o1');
      if (!RF.qty || RF.qty > o.qty || RF.id !== o.id) { RF.qty = o.qty; RF.id = o.id; RF.reason = -1; RF.note = ''; }
      const c = refundCalc(o, RF.qty);
      const summary = `<div class="lrow"${A({ push: 'order-detail', params: { id: o.id } })}><img src="${o.img}" alt=""><div class="tx"><b>${esc(o.title)}</b><div class="s">${esc(o.ticket)} × ${o.qty} · ${esc(o.when)}</div><div class="m">实付 ${B.money(B.paid(o) - o.pointYuan)}${o.points ? ` + ${o.points} 积分` : ''}</div></div></div>`;
      if (state === 'loading') return ui.skeleton('list');
      /* State gaps (account area): the refund quote did not load; the session expired before the form opened. */
      if (state === 'error') return ui.error({ title: '退款信息加载失败', detail: '没拿到这笔订单的可退金额，钱没有变动，请稍后重试' });
      if (state === 'signed-out') return ui.signedOut({ title: '登录后申请退款', detail: '登录下单的账号，才能为这笔订单申请退款' });
      if (state === 'success') {
        return `<div class="ticketing-b-result"><span class="ring">${I('check', 44)}</span><b>退款申请已提交</b><p>预计退回 ${B.money(c.cash)}${c.pointsBack ? ` 和 ${c.pointsBack} 积分` : ''}，平台审核通过后 1–3 个工作日原路到账</p></div>
          <div class="ticketing-b-tl"><div class="st done"><span class="dot"></span><div><div class="tt">提交退款申请</div><div class="tm">刚刚 · ${esc(REASONS[Math.max(RF.reason, 0)])}</div></div></div><div class="st current"><span class="dot"></span><div><div class="tt">平台审核</div><div class="tm">通常 2 小时内</div></div></div><div class="st todo"><span class="dot"></span><div><div class="tt">原路退回微信</div></div></div></div>
          <div class="pad gap12" style="margin-top:24px"><button class="btn primary"${A({ push: 'order-detail', params: { id: o.id }, pstate: 'refunding' })}>查看退款进度</button><button class="btn secondary" data-push="ticket-wallet">返回票夹</button></div>`;
      }
      if (state === 'failed') {
        return `<div class="ticketing-b-result"><span class="ring err">${I('xmark', 36)}</span><b>退款申请未提交</b><p>订单状态已变化，请刷新后重试。钱没有被扣，也没有重复提交。</p></div>
          <div class="pad gap12"><button class="btn primary" data-busy data-busy-then='{"state":"normal"}'>刷新后重试</button><button class="btn secondary" data-sheet="cs">联系客服</button></div>`;
      }
      if (state === 'closed') {
        return `<div class="banner">${I('warn', 16)}已过退款截止时间（开场前 24 小时）</div>${summary}
          ${ui.empty({ icon: 'lock', title: '这单不能自助退款', detail: '如遇特殊情况（场次取消、身体不适等），可申请人工售后，客服会在 24 小时内联系你', action: { label: '申请人工售后', on: { dialog: { title: '申请人工售后？', msg: '客服会核对订单情况，处理结果通过站内消息通知你。', ok: '提交申请', then: { toast: '已提交人工售后，客服会在 24 小时内联系你' } } } } })}
          <div class="pad"><button class="btn secondary" data-sheet="cs">联系客服</button></div>`;
      }
      const sub = state === 'submitting';
      return `${summary}
        ${o.qty > 1 ? `<div class="ticketing-b-sec">退几张</div><div class="ticketing-b-rows"><div class="ticketing-b-row"><span style="color:var(--ink)">退款张数 <b class="num" data-rq>${RF.qty}</b> / ${o.qty}</span><span class="stepper"><button data-tb="rf-qty" data-d="-1" aria-label="少退一张">−</button><button data-tb="rf-qty" data-d="1" aria-label="多退一张">+</button></span></div></div><div class="group-foot">部分退款后，剩余的票仍可在票夹使用</div>` : ''}
        <div class="ticketing-b-sec">退款原因</div>
        <div class="ticketing-b-rows" role="radiogroup" aria-label="退款原因">${REASONS.map((r, i) => `<div class="ticketing-b-radio${RF.reason === i ? ' on' : ''}" data-tb="rf-reason" data-i="${i}" role="radio" aria-checked="${RF.reason === i}">${I(RF.reason === i ? 'tb-radio-on' : 'tb-radio', 22)}<span>${r}</span></div>`).join('')}</div>
        <div class="ticketing-b-ta" data-rnote${RF.reason === REASONS.length - 1 ? '' : ' hidden'}><textarea maxlength="200" placeholder="说说遇到了什么问题（选填）" aria-label="补充说明">${esc(RF.note)}</textarea><div class="cnt"><span data-rcnt>${RF.note.length}</span>/200</div></div>
        <div class="ticketing-b-sec">退款金额</div>
        <div class="ticketing-b-rows">${row('退票金额', `<span data-rg>${B.money(c.gross)}</span>`)}${row('退款手续费', '<span class="ticketing-b-tone-ok">¥0.00 · 开场前 24 小时外免手续费</span>')}${o.points ? row('积分返还', `<span data-rp>${c.pointsBack}</span> 积分`) : ''}${row('预计退回微信', `<span data-rc>${B.money(c.cash)}</span>`, null, 'total')}</div>
        <div class="group-foot">现金原路退回，审核通过后 1–3 个工作日到账。<button class="link small" data-sheet="rules">退款规则</button></div>
        <div class="ticketing-b-sec">取消后</div>
        <div class="ticketing-b-conseq"><div>${I('calendar', 15)}名额释放，错过后需要重新报名</div>${o.qty > 1 ? `<div>${I('warn', 15)}已领取同行席位的同伴会同时失去游玩资格</div>` : ''}<div>${I('warn', 15)}此操作不可撤销</div></div>
        <div class="ticketing-b-foot"><button class="btn danger${sub ? ' busy' : ''}" data-tb="rf-submit"${RF.reason < 0 && !sub ? ' disabled' : ''}>${sub ? '' : '提交退款申请'}</button></div>
        <button class="ticketing-b-dev" style="margin-bottom:30px" data-state="failed">模拟：提交失败</button>`;
    },
    bind: (root, ctx) => {
      const o = B.order(ctx.params.id || 'o1');
      if (ctx.state === 'submitting') { setTimeout(() => { if (B.alive(root)) { o.status = 'refunding'; o.reason = REASONS[Math.max(RF.reason, 0)]; P.nav.setState('success'); } }, 1400); return; }
      if (ctx.state !== 'normal') return;
      const btn = root.querySelector('[data-tb="rf-submit"]');
      const upd = () => {
        const c = refundCalc(o, RF.qty);
        const set = (sel, v) => { const e = root.querySelector(sel); if (e) e.textContent = v; };
        set('[data-rq]', RF.qty); set('[data-rg]', B.money(c.gross)); set('[data-rc]', B.money(c.cash)); set('[data-rp]', c.pointsBack);
      };
      B.act('rf-qty', (el) => { const n = RF.qty + Number(el.dataset.d); if (n < 1 || n > o.qty) { P.toast(n < 1 ? '至少退 1 张' : `最多退 ${o.qty} 张`); return; } RF.qty = n; upd(); });
      B.act('rf-reason', (el) => {
        RF.reason = Number(el.dataset.i);
        root.querySelectorAll('.ticketing-b-radio').forEach((r, i) => { const on = i === RF.reason; r.classList.toggle('on', on); r.setAttribute('aria-checked', String(on)); r.querySelector('svg').outerHTML = I(on ? 'tb-radio-on' : 'tb-radio', 22); });
        root.querySelector('[data-rnote]').hidden = RF.reason !== REASONS.length - 1;
        btn.disabled = false;
      });
      const ta = root.querySelector('textarea');
      ta.addEventListener('input', () => { RF.note = ta.value; root.querySelector('[data-rcnt]').textContent = ta.value.length; });
      B.act('rf-submit', () => {
        if (RF.reason < 0) { P.toast('请选择退款原因'); return; }
        const c = refundCalc(o, RF.qty);
        P.openDialog({ title: '取消报名？', msg: `取消后报名资格失效，现金退款 ${B.money(c.cash)}${c.pointsBack ? `、返还 ${c.pointsBack} 积分` : ''}，按本单实际支付记录处理。开场前 24 小时内不可退款。`, ok: '确认退款', danger: true, cancel: '再想想', then: { state: 'submitting' } });
      });
    },
  });
})(window.Proto);
