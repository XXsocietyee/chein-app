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
  B.act('order-cancel', (el, d) => { const o = B.order(d.id); o.status = 'cancelled'; P.toast('订单已取消'); setTimeout(rerender, 60); });
  B.act('order-cancel-free', (el, d) => { const o = B.order(d.id); o.status = 'cancelled'; P.toast('报名已取消'); setTimeout(rerender, 60); });
  B.act('order-refund', (el, d) => { const o = B.order(d.id); o.status = 'refunding'; P.toast('取消请求已受理，请刷新订单查看结果'); setTimeout(rerender, 60); });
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
    title: '取消这个待支付订单？', msg: '订单关闭，不再保留名额。此操作不可撤销，需要时请重新下单。', ok: '取消订单', danger: true, cancel: '取消',
    then: { tb: 'order-cancel', id: o.id },
  });
  const freeDialog = (o) => ({
    title: '取消报名？', msg: '本单未收取费用，取消后报名资格失效。名额释放，需要时请重新报名。此操作不可撤销，取消后这张票作废。', ok: '取消报名', danger: true, cancel: '取消',
    then: { tb: 'order-cancel-free', id: o.id },
  });
  const refundDialog = (o) => ({
    title: '取消报名？',
    msg: '取消后报名资格失效，现金退款和积分返还按本单实际支付记录处理。可免费取消至 12月11日 19:30。名额释放，错过后需要重新报名。已领取同行席位的同伴会同时失去游玩资格。此操作不可撤销，取消后这张票作废。',
    ok: '取消并退款', danger: true, cancel: '取消',
    then: { tb: 'order-refund', id: o.id },
  });

  /* ======================= 我的订单 order-list ======================= */
  function orderCard(o) {
    const s = S[o.status];
    let acts = '';
    if (o.status === 'pending_payment') acts = `<button${A({ dialog: cancelDialog(o) })} aria-label="取消订单">取消订单</button><button class="pri" data-tb="order-pay" data-id="${o.id}" aria-label="立即支付">立即支付</button>`;
    else if (o.status === 'not_started' || o.status === 'in_progress') {
      acts = (o.status === 'not_started' ? (o.free ? `<button${A({ dialog: freeDialog(o) })} aria-label="取消报名">取消报名</button>` : `<button${A({ push: 'refund', params: { id: o.id } })} aria-label="取消并退款">取消并退款</button>`) : '')
        + `<button class="pri"${A({ push: 'order-detail', params: { id: o.id } })} aria-label="${o.status === 'manual_refund' ? '查看处理进度' : '查看详情'}">${o.status === 'manual_refund' ? '查看处理进度' : '查看详情'}</button>`;
    } else if (o.status === 'manual_refund') acts = `<button class="pri"${A({ push: 'order-detail', params: { id: o.id } })} aria-label="查看处理进度">查看处理进度</button>`;
    else if (o.status === 'refunding' || o.status === 'refunded') acts = `<button class="pri"${A({ push: 'order-detail', params: { id: o.id } })} aria-label="查看退款详情">查看退款详情</button>`;
    else acts = `<button class="pri"${A({ push: 'order-detail', params: { id: o.id } })} aria-label="查看详情">查看详情</button>`;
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
    nav: { title: '' },
    sheets: { cs: B.csSheet },
    render: ({ state }) => {
      const head = `<div class="ticketing-b-lt">我的订单</div>`;
      const chips = ui.chips(TABS.map((t) => t[0]), state === 'normal' || state === 'partial' ? OL.tab : 0);
      if (state === 'signed-out') return head + ui.error({ icon: 'person', title: '登录后查看订单', detail: ' ', label: '登录', on: { push: 'login' } });
      if (state === 'no-permission') return head + ui.error({ title: '当前身份不能查看订单', detail: ' ', label: '重试' });
      if (state === 'loading') return head + ui.skeleton('list');
      if (state === 'error') return head + ui.error({ title: '订单加载失败', detail: ' ' });
      if (state === 'empty') return head + ui.empty({ icon: 'ticket', title: '还没有城市路线订单', action: { label: '去发现城市路线', on: { push: 'topic-list' } } });
      return `${head}${chips}<div style="height:8px"></div>
        ${state === 'partial' ? `<div class="banner err">${I('warn', 16)}订单刷新失败<button class="link" style="margin-left:auto" data-busy data-busy-then='{"state":"normal"}'>重试</button></div>` : ''}
        <div data-olist>${B.orders.map(orderCard).join('')}</div>
        <div data-oempty hidden>${ui.empty({ icon: 'tray', title: '当前筛选暂无订单' })}</div>`;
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
  /* ======================= 订单详情 order-detail (scene-member-order-detail) ======================= */
  if (typeof document !== 'undefined' && !document.getElementById('xm-od')) {
    const st = document.createElement('style');
    st.id = 'xm-od';
    st.textContent = `
.xm-od-hero{position:relative;height:237px;margin-top:-100px;background:#1C1C1E center/cover no-repeat}
.xm-od-hero::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.25),rgba(0,0,0,.86))}
.xm-od-hero .tx{position:absolute;left:20px;right:20px;bottom:20px;z-index:1;color:#fff}
.xm-od-hero .amt{font:600 40px/46px var(--sysd);font-variant-numeric:tabular-nums}
.xm-od-hero .tt{margin-top:4px;font:600 18px var(--sysd)}
.xm-od-hero .wh{margin-top:4px;font:500 12px var(--sys);color:rgba(255,255,255,.66)}
.xm-od-hero .pill{display:inline-flex;align-items:center;margin-top:8px;min-height:28px;padding:0 10px;border-radius:100px;background:rgba(0,0,0,.55);font:600 12px var(--sys);color:#fff}
.xm-od-hero .pill.warning{color:#D58300}.xm-od-hero .pill.success{color:#22C55E}.xm-od-hero .pill.info{color:#4C86FF}
.xm-od-body{padding:0 16px 24px}
.xm-od-banner{margin:16px 0 0;padding:12px 14px;border-radius:12px;background:#1C1C1E;display:flex;align-items:center;gap:8px;font-size:13px}
.xm-od-banner button{margin-left:auto;border:0;background:none;color:#F8F8F8;font:600 13px var(--sys);cursor:pointer}
.xm-od-notice{margin-top:16px;padding:14px 16px;border-radius:20px;background:#1C1C1E}
.xm-od-notice b,.xm-od-notice .k{font:600 14px var(--sys);color:var(--ink)}
.xm-od-notice .s{display:block;margin-top:8px;font-size:12px;color:#A8A8A8;line-height:1.4}
.xm-od-sec{margin:24px 0 12px;font:600 17px var(--sysd);color:var(--ink)}
.xm-od-card{margin:0 0 12px;padding:0 16px;border-radius:20px;background:#1C1C1E}
.xm-od-card.pad{padding:16px}
.xm-od-row{display:flex;align-items:flex-start;gap:12px;padding:14px 0;border-bottom:.5px solid rgba(255,255,255,.08);font:500 12px var(--sys)}
.xm-od-row:last-child{border-bottom:0}
.xm-od-row .k{flex:none;color:#C7C7C7}
.xm-od-row .v{flex:1;min-width:0;text-align:right;color:var(--ink);word-break:break-all}
.xm-od-row .v.link{color:#4C86FF}
.xm-od-row.total .k{font-weight:600;color:var(--ink)}
.xm-od-row.total .v{font:600 17px var(--sysd)}
.xm-od-row.tap{cursor:pointer}
.xm-od-row .pending{color:#D58300}.xm-od-row .muted{color:#C7C7C7}
.xm-od-card h5{margin:0 0 10px;font:700 14px var(--sys)}
.xm-od-desc{margin:0 0 8px;font-size:12px;color:var(--ink2);line-height:1.45}
.xm-od-linkrow{display:flex;align-items:center;justify-content:space-between;min-height:36px;font:600 12px var(--sys);color:var(--ink)}
.xm-od-linkrow button{border:0;background:none;color:inherit;font:inherit;display:flex;align-items:center;justify-content:space-between;width:100%;padding:6px 0;cursor:pointer}
.xm-od-tl{margin:0 0 12px;padding:16px;border-radius:20px;background:#1C1C1E}
.xm-od-tl .st{display:grid;grid-template-columns:14px 1fr;gap:8px;position:relative;min-height:43px;padding-bottom:8px}
.xm-od-tl .st:last-child{padding-bottom:0}
.xm-od-tl .st::after{content:"";position:absolute;left:5px;top:14px;bottom:-4px;width:2px;background:rgba(255,255,255,.14)}
.xm-od-tl .st:last-child::after{display:none}
.xm-od-tl .dot{width:11px;height:11px;margin-top:2px;border:1.5px solid rgba(255,255,255,.28);border-radius:50%;background:#1C1C1E;position:relative;z-index:1;box-sizing:border-box}
.xm-od-tl .st.done .dot{border-color:var(--ink);background:var(--ink)}
.xm-od-tl .st.current .dot{border-color:var(--ink)}
.xm-od-tl .tt{font:600 12px var(--sys);color:var(--ink)}
.xm-od-tl .tm{font-size:12px;color:#C7C7C7}
.xm-od-check{display:flex;gap:10px;align-items:flex-start;padding:12px 0 4px;font-size:13px;color:var(--ink2);cursor:pointer}
.xm-od-check .bx{width:22px;height:22px;border-radius:8px;border:1.5px solid #A8A8A8;flex:none;display:grid;place-items:center}
.xm-od-check.on .bx{background:#22C55E;border-color:#22C55E;color:#000}
.xm-od-cmsg{font-size:12px;color:#A8A8A8;padding:0 0 10px}
.xm-od-cmsg.ok{color:#22C55E}.xm-od-cmsg.err{color:#E5484D;display:flex;align-items:center;gap:8px}
.xm-od-cmsg button{border:0;background:none;color:#F8F8F8;font:600 12px var(--sys);cursor:pointer}
.xm-od-ent{display:flex;justify-content:space-between;gap:8px;padding:8px 0;border-bottom:.5px solid rgba(255,255,255,.08);font-size:12px}
.xm-od-ent:last-child{border-bottom:0}
.xm-od-ent span{color:#C7C7C7}
.xm-od-stamps{display:flex;flex-wrap:wrap;gap:8px}
.xm-od-stamps div{flex:1 1 40%;min-width:40%;padding:8px;border:1px solid rgba(255,255,255,.14);border-radius:12px;opacity:.55}
.xm-od-stamps div.on{opacity:1;border-color:#F8F8F8}
.xm-od-stamps b{display:block;font:500 12px var(--sys)}
.xm-od-stamps i{display:block;margin-top:4px;font-style:normal;font-size:12px;color:#C7C7C7}
.xm-od-progress{margin-top:8px;font-size:12px;color:#C7C7C7}
.xm-od-award{display:flex;align-items:center;gap:8px;padding:8px 0;border-bottom:.5px solid rgba(255,255,255,.08);font-size:12px}
.xm-od-award:last-child{border-bottom:0}
.xm-od-award b{margin-left:auto;font-weight:500}
.xm-od-revisit{display:flex;gap:8px;margin-top:8px}
.xm-od-revisit button,.xm-od-next{flex:1;height:32px;border:0;border-radius:100px;background:#2A2A2C;color:var(--ink);font:600 12px var(--sys);cursor:pointer}
.xm-od-next{display:block;width:100%;margin-top:8px;text-align:center;line-height:32px;color:#F8F8F8}
.xm-od-next.plain{background:none;color:#C7C7C7;cursor:default}
.xm-od-refund{font:600 12px var(--sys);line-height:1.45}
.xm-od-refund .sub{margin-top:6px;font-weight:400;font-size:12px;color:var(--ink2)}
.xm-od-refund .org{margin-top:8px;font-weight:500}
.xm-od-danger{display:block;width:100%;height:32px;margin:4px 0 12px;border:1px solid #E5484D;border-radius:12px;background:transparent;color:#E5484D;font:600 12px var(--sys);cursor:pointer}
.xm-od-danger:disabled{opacity:.4;cursor:default}
.xm-od-pair{display:flex;gap:12px;margin-top:8px}
.xm-od-pair button{flex:1;height:32px;border:0;border-radius:12px;background:#2A2A2C;color:var(--ink);font:600 12px var(--sys);cursor:pointer}
.xm-od-cta{position:sticky;bottom:0;z-index:2;padding:12px 16px calc(12px + env(safe-area-inset-bottom));background:#0A0A0B}
.xm-od-cta .btn{height:44px}
.xm-od-load{margin-top:100px}
.xm-od-sheet{margin:80px 24px;text-align:center}
.xm-od-sheet .mark{width:48px;height:48px;margin:0 auto 16px;border-radius:50%;border:1.5px solid rgba(255,255,255,.35);position:relative}
.xm-od-sheet .mark::before{content:"";position:absolute;left:22px;top:12px;width:2px;height:14px;background:#F8F8F8;border-radius:1px}
.xm-od-sheet .mark::after{content:"";position:absolute;left:21px;bottom:10px;width:4px;height:4px;border-radius:50%;background:#F8F8F8}
.xm-od-sheet b{display:block;font:600 17px var(--sysd)}
.xm-od-sheet p{margin:10px 0 18px;font-size:13px;color:#A8A8A8}
`;
    document.head.appendChild(st);
  }

  const PILL = {
    pending_payment: ['待支付', 'warning'],
    not_started: ['未开始', 'info'],
    in_progress: ['进行中', 'success'],
    completed: ['已完成', 'success'],
    refunding: ['退款审核中', 'warning'],
    refunded: ['退款成功', 'neutral'],
    cancelled: ['已取消', 'neutral'],
    expired: ['已过期', 'neutral'],
    non_refundable: ['不可退款', 'neutral'],
    manual_refund: ['人工售后', 'neutral'],
  };
  const NOTICE_TITLE = { refunding: '退款申请已提交', refunded: '退款成功', manual_refund: '售后处理进度' };
  const STATE_ORDER = { pending: 'o2', paying: 'o2', free: 'o7', 'in-progress': 'o3', done: 'o5', refunding: 'o4', refunded: 'o6', manual: 'o9', 'non-refundable': 'o8', closed: 'o1', expired: 'o2' };
  const DT = { invite: false };

  function odKey(state) {
    return ({
      pending: 'pending_payment', paying: 'pending_payment', expired: 'expired',
      'in-progress': 'in_progress', done: 'completed', 'wallet-expired': 'completed',
      refunding: 'refunding', refunded: 'refunded', closed: 'cancelled',
      'non-refundable': 'non_refundable', manual: 'manual_refund',
    })[state] || 'not_started';
  }
  function odTimeline(key, opt) {
    const rows = [{ label: '订单已创建', time: '12月10日 19:00', state: 'done' }];
    const paid = !['pending_payment', 'cancelled', 'expired'].includes(key);
    if (!paid) {
      rows.push(key === 'cancelled' ? { label: '订单已取消', time: '', state: 'done' } : { label: '等待支付', time: '', state: 'current' });
      return rows;
    }
    rows.push({ label: opt.free ? '免费报名成功' : '付款成功', time: '12月10日 19:01', state: 'done' });
    if (opt.scan) rows.push({ label: opt.pass ? '开始游玩' : '首次扫码成功', time: '12月12日 19:31', state: 'done' });
    if (key === 'refunding' || key === 'refunded') {
      rows.push({ label: key === 'refunded' ? '退款成功' : '正在退款', time: key === 'refunded' ? '12月11日 15:02' : '', state: key === 'refunded' ? 'done' : 'current' });
      return rows;
    }
    if (opt.pass && !opt.verified && key !== 'manual_refund') return rows;
    rows.push({
      label: opt.verified ? '权益已核销' : (key === 'manual_refund' ? '尚未核销' : (opt.city ? '到集合点开场' : '等待到店核销')),
      time: opt.verified ? '12月12日 19:31' : '',
      state: opt.verified ? 'done' : 'current',
    });
    if (key === 'manual_refund') rows.push({ label: '请查看订单的人工处理进度', time: '', state: 'current' });
    return rows;
  }

  P.page({
    id: 'order-detail', title: '订单详情', area: '订单与退款', route: '/subpackageMember/orderinfo/orderinfo',
    states: ['normal', 'pending', 'paying', 'free', 'in-progress', 'done', 'expired', 'wallet-expired', 'refunding', 'refunded', 'closed', 'cancelling', 'non-refundable', 'manual', 'invoice-ing', 'invoice-blocked', 'consent-failed', 'loading', 'error', 'failed', 'denied', 'signed-out', 'missing-param', 'stale'],
    nav: { title: '', clear: true },
    render: ({ state, params }) => {
      if (state === 'loading') return `<div class="xm-od-load">${ui.empty({ icon: 'clock', title: '订单详情加载中' })}</div>`;
      if (state === 'error') return `<div class="xm-od-load">${ui.error({ title: '网络异常，订单没有读到', detail: ' ', label: '重试' })}</div>`;
      if (state === 'failed') return `<div class="xm-od-load">${ui.error({ title: '订单暂时读不到', detail: ' ', label: '重试' })}</div>`;
      if (state === 'denied' || state === 'signed-out' || state === 'missing-param') {
        const why = state === 'missing-param' ? '订单参数缺失或无效' : (state === 'signed-out' ? '请先登录' : '无权查看这笔订单');
        return `<div class="xm-od-sheet" role="alert"><div class="mark" aria-hidden="true"></div><b>订单暂不可查看</b><p>${why}</p>${state === 'signed-out' ? '<button class="btn primary" data-push="login">登录</button>' : ''}</div>`;
      }
      const forced = STATE_ORDER[state];
      const o = B.order(forced || params.id || 'o1');
      const key = odKey(state);
      const isFree = state === 'free' || (!forced && !!o.free);
      const paid = !['pending_payment', 'cancelled', 'expired'].includes(key);
      const pass = state === 'wallet-expired';
      const city = o.mode !== '自由探索';
      const scan = state === 'in-progress' || state === 'done' || pass;
      const verified = state === 'done';
      const pill = PILL[key];
      const wechat = B.paid(o) - o.pointYuan;
      const heroAmt = isFree ? 0 : wechat;
      const when = pass ? '可玩至 12月26日 23:59' : o.when;
      const hint = {
        pending: '请在 12月10日 19:15 前完成支付', paying: '请在 12月10日 19:15 前完成支付',
        refunding: '退款申请已提交，等待平台审核', refunded: '退款已原路退回',
        manual: '请查看订单的人工处理进度', expired: '订单已关闭，如有疑问请联系客服',
        closed: '订单已关闭，如有疑问请联系客服', done: '本次订单已核销',
        'in-progress': '已核销 1/5 家',
      }[state] || '';
      const title = isFree ? '免费报名成功' : (NOTICE_TITLE[key] || '');
      const showNotice = !!(title || hint);
      const sec = (t) => `<div class="xm-od-sec">${esc(t)}</div>`;
      const card = (inner, pad) => `<div class="xm-od-card${pad ? ' pad' : ''}">${inner}</div>`;
      const row = (k, v, opt) => `<div class="xm-od-row${opt && opt.total ? ' total' : ''}${opt && opt.on ? ' tap' : ''}"${opt && opt.on ? A(opt.on) : ''}><span class="k">${esc(k)}</span><span class="v${opt && opt.link ? ' link' : ''}${opt && opt.tone ? ' ' + opt.tone : ''}">${v}</span></div>`;
      let h = `<div class="xm-od-hero" style="background-image:url(${o.img})"><div class="tx"><div class="amt">${B.money(heroAmt)}</div><div class="tt" data-hero-title>${esc(o.title)}</div><div class="wh">${esc(when)}</div><span class="pill ${pill[1]}">${pill[0]}</span></div></div><div class="xm-od-body">`;
      if (state === 'stale') h += `<div class="xm-od-banner" role="alert">${I('warn', 16)}没刷新成功，显示的是之前的订单<button data-busy data-busy-then='{"state":"normal"}'>重试</button></div>`;
      if (showNotice) h += `<div class="xm-od-notice">${title ? `<b>${esc(title)}</b>` : ''}${hint ? `<p class="${title ? 's' : 'k'}">${esc(hint)}</p>` : ''}</div>`;
      const meetMissing = state === 'expired';
      h += sec('订单明细') + card(
        row('订单号', esc(o.no))
        + row('票种', `${esc(o.ticket)} × ${o.qty}`)
        + (pass ? '' : row('日期与时间', esc(o.when)))
        + (o.addr || meetMissing ? row('集合点', esc(meetMissing ? '集合点待补充 · 坐标待补充' : o.addr) + (meetMissing ? '' : ' · 查看'), { link: !meetMissing, on: { tb: 'od-map', missing: meetMissing ? '1' : '' } }) : '')
      );
      h += sec(isFree ? '费用明细' : '支付明细') + card(
        row('票价', `${B.money(isFree ? 0 : o.price)}${isFree ? '' : ' × ' + o.qty}`)
        + (o.pointYuan && !isFree ? row(`积分抵扣（${o.points} 积分）`, '-' + B.money(o.pointYuan)) : '')
        + (isFree || wechat <= 0 ? '' : row(paid || key === 'refunding' || key === 'refunded' ? '微信实付' : '微信待付', B.money(wechat)))
        + row('合计', B.money(isFree ? 0 : wechat), { total: true })
        + (key === 'refunded' ? row('退款', B.money(wechat)) : '')
      );
      if (key === 'refunding') {
        h += sec('退款进度') + card(row('进度', '退款审核中', { tone: 'pending' }) + row('审核中', B.money(wechat)));
      }
      const teamOn = !isFree && (key === 'not_started' || key === 'in_progress') && o.mode !== '自由探索' && state !== 'expired';
      if (teamOn) {
        const started = key === 'in_progress';
        h += card(`<h5>和队友一起出发</h5><p class="xm-od-desc">组队与否不影响活动举行，也不改变订单与退款规则。</p>${started ? '<p class="xm-od-desc">场次已开始，只能建仅邀请队伍。</p>' : `<div class="xm-od-linkrow"><span>仅邀请可加入</span><button class="toggle${DT.invite ? ' on' : ''}" data-tb="od-invite" aria-label="仅邀请可加入" aria-pressed="${DT.invite}"></button></div>`}<div class="xm-od-linkrow"><button data-tb="od-team" aria-label="叫上队友"><span>叫上队友</span><span>›</span></button></div>`, true);
      }
      const steps = odTimeline(key, { free: isFree, scan, verified, city, pass });
      h += sec('订单进度') + `<div class="xm-od-tl" aria-label="订单进度">${steps.map((s) => `<div class="st ${s.state}"><span class="dot"></span><div><div class="tt">${esc(s.label)}</div>${s.time ? `<div class="tm">${esc(s.time)}</div>` : ''}</div></div>`).join('')}</div>`;
      const consentOn = paid && !['refunding', 'refunded', 'cancelled', 'expired'].includes(key);
      if (consentOn) {
        const failed = state === 'consent-failed';
        h += sec('商家消息') + card(`<div class="xm-od-check${failed ? ' on' : ''}" data-tb="od-consent" role="checkbox" aria-checked="${failed}"><span class="bx">${failed ? I('check', 14) : ''}</span><span>接收「${esc(o.org)}」的活动消息（站内消息，可随时在设置里退订）</span></div><div class="xm-od-cmsg${failed ? ' err' : ''}" data-cmsg>${failed ? '<span>同意没有保存成功，请重试</span><button data-tb="od-retry" aria-label="重试">重试</button>' : ''}</div>`);
      }
      if (paid) {
        h += sec(isFree ? '报名信息' : '支付信息') + card(
          row(isFree ? '报名时间' : '支付时间', '12月10日 19:01')
          + row('支付方式', isFree ? '无需支付（免费报名）' : '微信支付')
          + (isFree ? '' : row('微信交易单号', '4200002613202612107781'))
        );
      }
      if (paid && o.qty > 1 && (key === 'not_started' || key === 'in_progress')) {
        h += sec('同行席位') + card(row('管理席位', `${o.qty} 人票`, { link: true, on: { push: 'journey-seats' } }));
      }
      let invoice = null;
      if (paid && !isFree && !['refunded', 'cancelled', 'expired'].includes(key)) {
        invoice = state === 'invoice-ing' ? 'ing' : state === 'invoice-blocked' ? 'blocked' : state === 'done' || state === 'wallet-expired' ? 'issued' : key === 'refunding' ? 'paused' : 'can';
      }
      if (invoice) {
        const label = { can: '未申请', ing: '开具中', issued: '已开具', paused: '退款核对中', blocked: '暂不可申请' }[invoice];
        h += sec('发票') + card(
          row('开票状态', label)
          + (invoice === 'issued' ? row('发票号', '26312000000041183572') : '')
          + (invoice === 'can' ? row('申请开票', '去申请', { link: true, on: { push: 'invoice-apply', params: { order: o.id } } }) : '')
          + (invoice === 'ing' || invoice === 'issued' ? row('发票申请', '查看申请', { link: true, on: { push: 'invoice-detail', params: { id: invoice === 'issued' ? 'i2' : 'i1' } } }) : '')
        );
      }
      h += sec('报名人信息') + card(row('姓名', '探索者') + row('手机', '138****0000') + row('报名日期', '12月10日'));
      const party = state === 'in-progress';
      const showVoucher = party || verified || scan || pass || paid;
      if (showVoucher && paid) {
        h += sec('凭证与有效期') + card(
          (party ? row('亲子票', '1 大 1 小（儿童 7 岁）') : '')
          + (verified ? row('核销时间', '12月12日 19:31') : '')
          + row(pass ? '可玩至' : '权益到期', pass ? '12月26日 23:59' : '12月12日 23:59')
          + (pass ? row('票夹', '已过期，票夹不再显示') : '')
        );
      }
      if (state === 'in-progress' || state === 'done') {
        h += card(`<h5>权益明细</h5><div class="xm-od-ent"><b>老码头</b><span>已核销</span></div><div class="xm-od-ent"><b>外白渡桥</b><span>${verified ? '已核销' : '未开始'}</span></div>`, true);
        const stamps = [['老码头', '已收集', 1], ['外白渡桥', verified ? '已收集' : '未收集', verified ? 1 : 0], ['和平饭店', '未收集', 0]];
        h += card(`<h5>探店图鉴</h5><div class="xm-od-stamps">${stamps.map(([n, sub, on]) => `<div class="${on ? 'on' : ''}"><b>${n}</b><i>${sub}</i></div>`).join('')}</div><div class="xm-od-progress">已收集 ${verified ? 2 : 1}/3</div>`, true);
        h += card(verified
          ? `<h5>通关奖励</h5><div class="xm-od-award"><span>城瘾积分</span><b>+120</b></div>`
          : `<h5>通关奖励</h5><div class="xm-od-progress">走完全部 3 家店后发放</div>`, true);
      }
      if (state === 'done') {
        h += card(`<h5>下次再来</h5><div class="xm-od-desc" style="color:var(--ink)">${esc(o.org)}</div><div class="xm-od-revisit" data-revisit><button data-tb="od-follow">关注主办俱乐部</button><button data-tb="od-join">加入俱乐部</button></div><div class="xm-od-cmsg" data-joinstate></div><button class="xm-od-next" data-push="activity-detail" data-params='{"id":"a1"}'>外滩夜行（跨年场） · 12-26 开场</button>`, true);
      }
      const refundMain = isFree ? '支付成功后将按订单退款截止时间判断是否可原路退款。'
        : key === 'non_refundable' ? '当前订单不可自助退款'
        : key === 'completed' ? '已核销订单不可退款'
        : key === 'refunded' ? '退款已原路退回'
        : key === 'refunding' ? '退款申请已提交，等待平台审核'
        : key === 'manual_refund' ? '请查看订单的人工处理进度'
        : key === 'cancelled' || key === 'expired' ? '订单已关闭'
        : paid ? '可免费取消至 12月11日 19:30' : '支付成功后将按订单退款截止时间判断是否可原路退款。';
      h += card(`<h5>${isFree ? '报名与客服' : '退款与客服'}</h5><div class="xm-od-refund">${esc(refundMain)}${isFree ? '<div class="sub">本单未收取费用。如需咨询报名安排，请联系客服。</div>' : ''}<div class="org">${o.mode === '自由探索' ? '主理人' : '主办方'}：${esc(o.org)}</div></div>`, true);
      let danger = '';
      if (state === 'cancelling') danger = `<button class="xm-od-danger" disabled aria-disabled="true">处理中</button>`;
      else if (key === 'pending_payment') danger = `<button class="xm-od-danger"${A({ dialog: cancelDialog(o) })}>取消订单</button>`;
      else if (isFree) danger = `<button class="xm-od-danger"${A({ dialog: freeDialog(o) })}>取消报名</button>`;
      else if (key === 'not_started') danger = `<button class="xm-od-danger"${A({ dialog: refundDialog(o) })}>取消并退款</button>`;
      h += `${danger}<div class="xm-od-pair"><button data-tb="od-cs">联系客服</button><button data-tb="copy" data-text="${esc(o.no)}" data-label="已复制订单号">复制订单号</button></div></div>`;
      if (key === 'pending_payment') h += `<div class="xm-od-cta"><button class="btn primary" data-tb="od-pay" data-id="${o.id}">${state === 'paying' ? '支付中...' : '去支付'}</button></div>`;
      else if (state === 'done') h += `<div class="xm-od-cta"><button class="btn primary" data-push="roam-history">查看记录</button></div>`;
      return h;
    },
    bind: (root, ctx) => {
      root.__tbState = ctx.state;
      B.act('od-invite', (el) => { DT.invite = !DT.invite; el.classList.toggle('on', DT.invite); el.setAttribute('aria-pressed', String(DT.invite)); });
      B.act('od-team', () => P.openActionSheet({ title: '队伍人数', items: [2, 3, 4].map((n) => ({ t: n + ' 人队伍', push: 'team-detail' })) }));
      B.act('od-map', (el) => P.toast(el.dataset.missing ? '集合点坐标未配置' : '正在打开地图'));
      B.act('od-cs', () => P.toast('正在打开客服'));
      B.act('od-pay', (el) => {
        if (el.classList.contains('busy')) return;
        el.classList.add('busy'); el.textContent = '支付中...';
        setTimeout(() => { el.classList.remove('busy'); const o = B.order(el.dataset.id); o.status = 'not_started'; P.toast('支付成功'); const top = B.top(); if (top && top.dataset.page === 'order-detail') P.nav.setState('normal'); }, 800);
      });
      B.act('od-consent', (el) => {
        if (el.classList.contains('busy')) return;
        const on = el.classList.toggle('on');
        el.setAttribute('aria-checked', String(on));
        el.querySelector('.bx').innerHTML = on ? I('check', 14) : '';
        const msg = el.parentElement.querySelector('[data-cmsg]');
        if (!msg) return;
        if (!on) { msg.className = 'xm-od-cmsg'; msg.textContent = ''; return; }
        msg.className = 'xm-od-cmsg'; msg.textContent = '正在保存…';
        el.classList.add('busy');
        setTimeout(() => { el.classList.remove('busy'); if (!msg.isConnected) return; msg.className = 'xm-od-cmsg ok'; msg.textContent = '已同意，可在设置里随时退订'; }, 600);
      });
      B.act('od-retry', (el) => {
        const msg = el.closest('[data-cmsg]');
        if (!msg) return;
        msg.className = 'xm-od-cmsg'; msg.textContent = '正在保存…';
        setTimeout(() => { if (!msg.isConnected) return; msg.className = 'xm-od-cmsg ok'; msg.textContent = '已同意，可在设置里随时退订'; }, 600);
      });
      B.act('od-follow', (el) => { el.remove(); });
      B.act('od-join', (el) => { el.remove(); });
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
