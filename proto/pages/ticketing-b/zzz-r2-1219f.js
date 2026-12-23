/* R2 owner-1219f page rebuilds — ticketing-b (handoff/PROTO-FULL-PASS-1219.md lane R2, brief R2-BRIEF).
   Pages: order-list, order-detail, refund, ticket-wallet, ticket-detail, coupon-wallet, coupon-detail, points-history,
   withdraw-history, withdraw-apply, published-coupons, invoice-list, invoice-apply, invoice-detail, invoice-titles,
   invoice-title-edit. Before/after + §7 sources: handoff/r2-1219f/ticketing-b.md.
   Owner 12-19: orders are read-only in the app plus 申请退款 under the 24-hour rule; 提现 shows amounts and the
   counterpart's WeChat contact, no money moves in the app.
   S pages use the kit's system parts only (R.list/R.row/R.kv, segmented control, dot + word, R.cta). Tickets and coupon
   codes are H: bencho Ticket (P.c7.ticket) + kobra QR (P.c7.qr), A 朱印 stamp covers, a seal once used / checked. */
(function (P) {
  'use strict';
  const R = P.r2;
  const B = P.ticketingB;
  if (!R || !B || !P.c7) return;
  const T = R.T;
  const C = R.C;
  const esc = P.esc;
  const at = P.ui.attrs;
  const I = (n, s) => P.icon(n, s);
  const en = () => P.lang && P.lang() === 'en';

  /* English dates, same rule as ticketing-b/0-dt.js (its wrap sat on the renders replaced here) */
  const fd = (html) => html.replace(/(\d{1,2})月(\d{1,2})日(\s*周[一二三四五六日])?(\s*\d{1,2}:\d{2})?/g, (m, mo, d, w, t) => {
    const iso = '2026-' + String(mo).padStart(2, '0') + '-' + String(d).padStart(2, '0') + (t ? ' ' + t.trim() : '');
    try { return P.fmtDate(iso, { style: t ? 'mdt' : w ? 'mdw' : 'md' }); } catch (_) { return m; }
  });
  function rebuild(id, o) {
    const d = P.pages[id]; if (!d) return;
    d.render = function (ctx) { const h = o.render.call(this, ctx); return en() && P.fmtDate && typeof h === 'string' ? fd(h) : h; };
    if (o.bind !== undefined) d.bind = o.bind;
    if (o.nav !== undefined) d.nav = o.nav;
    if (o.large !== undefined) d.large = o.large;
    if (o.sheets) d.sheets = Object.assign({}, d.sheets || {}, o.sheets);
  }

  /* ---------- small shared parts ---------- */
  const big = (v, label, o) => `<div class="tb2-big${o && o.cls ? ' ' + o.cls : ''}"><b>${P.c7.roll(v)}</b><span>${label}</span></div>`;
  const vcol = (amount, dot) => `<span class="tb2-vc">${amount != null ? `<b>${amount}</b>` : ''}${dot || ''}</span>`;
  const mh = (t) => `<div class="tb2-mh">${esc(t)}</div>`;
  const foot = (html, o) => `<p class="tb2-foot${o && o.err ? ' err' : ''}${o && o.cls ? ' ' + o.cls : ''}"${o && o.attr ? o.attr : ''}>${html}</p>`;
  const banner = (text, action) => `<div class="tb2-banner" role="alert">${I('warn', 16)}<span>${esc(text)}</span>${action || ''}</div>`;
  const retry = (label, then) => `<button type="button" class="tb2-link" data-busy data-busy-then='${esc(JSON.stringify(then || { state: 'normal' }))}'>${esc(label || T('重试', 'Retry'))}</button>`;
  const pad = '<div class="r2-pad"></div>';
  const noPerm = (t) => R.empty({ icon: 'lock', title: t, sub: T('请联系管理员开通', 'Ask an admin for access') });
  const createdOf = (o, plus) => {
    if (o.created) return o.created;
    const n = String(o.no || ''); if (!/^CY\d{12}/.test(n)) return '12月10日 19:00';
    const mm = String(Number(n.slice(12, 14)) + (plus || 0)).padStart(2, '0');
    return `${Number(n.slice(6, 8))}月${Number(n.slice(8, 10))}日 ${n.slice(10, 12)}:${mm}`;
  };
  const csAction = { sheet: 'tb2-cs' };
  const CLUB = { 外滩夜行俱乐部: 'c1', 苏州河摄影社: 'c2', 寻味城市小队: 'c3' };
  const orgRow = (org, label) => [label || T('主办方', 'Host'), esc(org), CLUB[org] ? { push: 'club-detail', params: { id: CLUB[org] } } : null];

  /* customer service: one sheet for every page here (kobra Item rows) */
  P.sheets['tb2-cs'] = () => `<h4>${T('联系客服', 'Contact support')}</h4>${R.list([
    { icon: 'bubble', title: T('在线客服', 'Chat with support'), sub: T('9:00–21:00 · 约 2 分钟回复', '9:00–21:00 · replies in ~2 min'), on: { push: 'channel-chat', params: { name: '城瘾客服' } } },
    { icon: 'phone', title: T('电话客服', 'Call support'), sub: '400-820-1234', on: { dialog: { title: T('拨打 400-820-1234？', 'Call 400-820-1234?'), ok: T('呼叫', 'Call'), then: { toast: T('正在呼叫', 'Calling') } } } },
    { icon: 'pencil', title: T('投诉与建议', 'Feedback'), on: { push: 'complaint' } },
  ])}<div class="r2-pad"></div>`;

  /* ======================= orders data ======================= */
  const shot = (id, title, when, addr, img, created) => ({ id, title, mode: '城市定向', img, when, addr, status: 'completed', price: 0, qty: 1, points: 0, pointYuan: 0, no: id === 'c96' ? 'T20261217C0FF0096' : 'T2026' + id.toUpperCase(), ticket: '免费票', org: '城瘾Hub', free: true, pass: true, created });
  const SHOT = {
    c96: shot('c96', '圣诞颂歌', '可玩至 1月3日', 'JAKC 静安嘉里中心店北二门（静安区南京西路1515号）', 'assets/gameplay/cover-9914601.jpg', '12月17日 23:12'),
    c97: shot('c97', '南京路上的四座高峰', '可玩至 1月23日', '上海市黄浦区南京东路—南京西路', 'assets/gameplay/xm-sh-peninsula.jpg', '12月6日 15:40'),
    c98: shot('c98', '海上方舟', '可玩至 1月23日', '上海市虹口区提篮桥', 'assets/gameplay/xm-sh.jpg', '12月6日 15:38'),
    c99: shot('c99', '预制人生 · 第一站', '09.27 – 10.04 23:59', '上海市黄浦区人民大道100号', 'assets/gameplay/xm-sh-rockbund.jpg', '9月27日 10:05'),
  };
  const ord = (id) => SHOT[id] || B.orders.find((o) => o.id === id);
  const MONTHS = [[T('12月', 'December'), ['c96', 'o2', 'o7', 'o1', 'o3', 'o8', 'o5', 'c97', 'c98']], [T('11月', 'November'), ['o9', 'o4', 'o6']], [T('9月', 'September'), ['c99']]];
  const OS = {
    pending_payment: [T('待支付', 'Unpaid'), C.warn],
    not_started: [T('未开始', 'Upcoming'), 'var(--r2-gold)'],
    in_progress: [T('进行中', 'In progress'), C.live],
    completed: [T('已完成', 'Completed'), C.ok],
    refunding: [T('退款中', 'Refunding'), C.warn],
    refunded: [T('已退款', 'Refunded'), C.idle],
    cancelled: [T('已取消', 'Cancelled'), C.idle],
    expired: [T('已关闭', 'Closed'), C.idle],
    non_refundable: [T('不可退款', 'Non-refundable'), 'var(--r2-gold)'],
    manual_refund: [T('人工售后', 'With support'), C.warn],
  };
  const OSK = (k) => { const s = OS[k] || OS.completed; return R.dot(s[1], s[0], { live: k === 'in_progress' }); };
  const FILTER = [null, ['pending_payment', 'not_started', 'in_progress', 'non_refundable'], ['completed'], ['refunding', 'refunded', 'manual_refund', 'cancelled', 'expired']];
  const paidOf = (o) => B.paid(o) - o.pointYuan;
  const price = (o) => (o.free || !paidOf(o) ? T('免费', 'Free') : B.money0(paidOf(o)));

  /* ======================= order-list · 我的订单 (S) ======================= */
  const OL = { seg: 0 };
  const olRow = (o) => R.row({
    img: o.img, title: esc(o.title),
    sub: esc(o.when),
    value: vcol(price(o), OSK(o.status)),
    on: { push: 'order-detail', params: { id: o.id } }, cls: 'tb2-orow', aria: o.title,
  }).replace('class="r2-row', `data-ok="${o.status}" class="r2-row`);
  rebuild('order-list', {
    nav: () => ({ title: T('我的订单', 'Orders'), right: [{ icon: 'doc', label: T('发票', 'Invoices'), on: { push: 'invoice-list' } }] }),
    render: ({ state }) => {
      const live = state === 'normal' || state === 'partial';
      const seg = P.ui.seg([T('全部', 'All'), T('进行中', 'Active'), T('已完成', 'Done'), T('售后', 'Refunds')], live ? OL.seg : 0);
      if (state === 'signed-out') return R.signedOut();
      if (state === 'no-permission') return noPerm(T('当前身份不能查看订单', 'This account can’t see orders'));
      if (state === 'loading') return seg + '<div class="r2-pad"></div>' + R.skeleton('list');
      if (state === 'error') return seg + R.error({ title: T('订单没有加载出来', 'Couldn’t load orders') });
      if (state === 'empty') return R.empty({ icon: 'ticket', title: T('还没有订单', 'No orders yet'), sub: T('报名的路线和活动会出现在这里', 'Routes and events you join show up here'), action: [T('去发现', 'Explore'), { push: 'topic-list' }] });
      const groups = MONTHS.map(([m, ids]) => `<section class="tb2-grp" data-grp>${mh(m)}${R.list(ids.map(ord).filter(Boolean).map(olRow))}</section>`).join('');
      return `${seg}${state === 'partial' ? banner(T('订单没刷新，显示的是上次结果', 'Not refreshed — showing last results'), retry()) : ''}
        <div data-olist>${groups}</div><div data-oempty hidden>${R.empty({ icon: 'tray', title: T('这里没有订单', 'Nothing here') })}</div>${pad}`;
    },
    bind: (root, ctx) => {
      root.__tbState = ctx.state;
      const seg = root.querySelector('[data-seg]');
      if (!seg || !root.querySelector('[data-olist]')) return;
      const apply = (i) => {
        OL.seg = i; const keys = FILTER[i]; let n = 0;
        root.querySelectorAll('[data-grp]').forEach((g) => {
          let k = 0;
          g.querySelectorAll('[data-ok]').forEach((r) => { const on = !keys || keys.indexOf(r.dataset.ok) >= 0; r.hidden = !on; if (on) k++; });
          g.hidden = !k; n += k;
        });
        const em = root.querySelector('[data-oempty]'); if (em) em.hidden = n > 0;
      };
      seg.querySelectorAll('button').forEach((b) => b.addEventListener('click', () => apply(Number(b.dataset.p))));
      apply(OL.seg);
    },
  });

  /* ======================= order-detail · 订单详情 (S) ======================= */
  const STATE_ORDER = { pending: 'o2', paying: 'o2', free: 'o7', 'in-progress': 'o3', done: 'o5', refunding: 'o4', refunded: 'o6', manual: 'o9', 'non-refundable': 'o8', closed: 'o1', expired: 'o2', 'wallet-expired': 'o5' };
  const STATE_KEY = { pending: 'pending_payment', paying: 'pending_payment', expired: 'expired', 'in-progress': 'in_progress', done: 'completed', 'wallet-expired': 'completed', refunding: 'refunding', refunded: 'refunded', closed: 'cancelled', 'non-refundable': 'non_refundable', manual: 'manual_refund' };
  const RULE = T('开场前 24 小时以前可在 App 内申请退款，审核通过后现金原路退回微信，积分返还到账户，通常 1–3 个工作日到账。\n开场前 24 小时内不可自助退款，如有问题请联系客服。\n退款后名额释放；已领取同行席位的同伴会同时失去游玩资格。',
    'You can request a refund in the app until 24 hours before the start. Once approved, cash goes back to WeChat and points return to your account, usually within 1–3 business days.\nWithin 24 hours of the start, refunds go through support.\nA refund releases the place; companions holding shared seats lose access too.');
  const ticketFor = (o) => B.tickets.find((t) => t.order === o.id);
  function odModel(state, params) {
    let o; let key;
    if (state === 'normal' || !STATE_ORDER[state] && !STATE_KEY[state]) {
      o = (params && params.id && ord(params.id)) || (state === 'normal' ? SHOT.c96 : B.orders[0]);
      key = o.status;
      if (state !== 'normal' && !(params && params.id)) { o = B.orders[0]; key = 'not_started'; }
    } else { o = ord(STATE_ORDER[state]); key = STATE_KEY[state] || 'not_started'; }
    const free = state === 'free' || !!o.free;
    const paid = ['pending_payment', 'cancelled', 'expired'].indexOf(key) < 0;
    return { o, key, free, paid, pass: state === 'wallet-expired' || !!o.pass, verified: state === 'done', scan: ['in-progress', 'done', 'wallet-expired'].indexOf(state) >= 0 };
  }
  function odSteps(m, state) {
    const k = m.key;
    const s = [{ st: 'done', t: T('订单已创建', 'Order placed'), meta: createdOf(m.o) }];
    if (!m.paid) {
      if (k === 'cancelled' || k === 'expired') s.push({ st: 'done', t: T('订单已关闭', 'Order closed'), meta: createdOf(m.o, 15) });
      else s.push({ st: 'run', t: state === 'paying' ? T('支付确认中', 'Confirming payment') : T('等待支付', 'Awaiting payment'), sub: T('在小程序内完成支付', 'Pay in the mini-program') });
      return s;
    }
    s.push({ st: 'done', t: m.free ? T('报名成功', 'Signed up') : T('付款成功', 'Paid'), meta: createdOf(m.o, 1) });
    const w0 = String(m.o.when || '').split(' – ');
    if (m.scan) s.push({ st: 'done', t: T('首次扫码', 'First check-in'), meta: /^\d/.test(w0[0]) ? w0[0] : '12月12日 19:31' });
    if (k === 'refunding') return s.concat([{ st: 'done', t: T('申请退款', 'Refund requested'), meta: '12月11日 09:20' }, { st: 'run', t: T('平台审核中', 'Under review'), sub: T('1–3 个工作日', '1–3 business days') }, { st: 'todo', t: T('原路退回', 'Refunded to WeChat') }]);
    if (k === 'refunded') return s.concat([{ st: 'done', t: T('申请退款', 'Refund requested'), meta: '11月19日 10:02' }, { st: 'done', t: T('已原路退回', 'Refunded to WeChat'), meta: '11月20日 15:02' }]);
    if (k === 'manual_refund') return s.concat([{ st: 'warn', t: T('客服核对中', 'Support is reviewing'), sub: T('结果会发到站内消息', 'You’ll get a message') }]);
    if (m.verified) return s.concat([{ st: 'done', t: T('全部核销', 'All stops checked'), meta: /^\d/.test(w0[0]) ? w0[0].split(' ')[0] + ' ' + (w0[1] || '') : '12月12日 21:02' }]);
    if (k === 'completed') return s.concat([{ st: 'done', t: T('已完成', 'Completed'), meta: '12月17日 23:40' }]);
    if (k === 'in_progress') return s.concat([{ st: 'run', t: T('游玩中 · 已核销 1/3', 'Playing · 1/3 checked') }]);
    return s.concat([{ st: 'todo', t: T('到集合点开场', 'Start at the meeting point'), meta: (m.o.when || '').split(' ')[0] }]);
  }
  rebuild('order-detail', {
    large: false,
    nav: ({ state }) => {
      if (['loading', 'error', 'failed', 'denied', 'signed-out', 'missing-param'].indexOf(state) >= 0) return { title: T('订单详情', 'Order') };
      return { title: T('订单详情', 'Order'), right: [{ icon: 'ellipsis', label: T('更多', 'More'), on: { asheet: { items: [{ t: T('联系客服', 'Contact support'), sheet: 'tb2-cs' }, { t: T('复制订单号', 'Copy order number'), toast: T('已复制订单号', 'Order number copied') }] } } }] };
    },
    render: ({ state, params }) => {
      if (state === 'loading') return R.skeleton('detail');
      if (state === 'error') return R.error({ title: T('订单没有加载出来', 'Couldn’t load this order') });
      if (state === 'failed') return R.error({ icon: 'clock', title: T('订单暂时读不到', 'Order not available yet'), sub: T('稍后再试', 'Try again in a moment') });
      if (state === 'denied') return R.empty({ icon: 'lock', title: T('无权查看这笔订单', 'You can’t view this order'), sub: T('请用下单账号登录', 'Sign in with the account that placed it'), action: [T('切换账号', 'Switch account'), { push: 'login' }] });
      if (state === 'signed-out') return R.signedOut();
      if (state === 'missing-param') return R.empty({ icon: 'info', title: T('订单链接已失效', 'This order link has expired'), action: [T('查看全部订单', 'All orders'), { back: '' }] });
      const m = odModel(state, params); const o = m.o; const k = m.key;
      const wechat = m.free ? 0 : paidOf(o);
      const tk = ticketFor(o);
      const line = {
        pending_payment: state === 'paying' ? T('支付结果确认中', 'Confirming payment') : T('12月10日 19:15 前在小程序支付', 'Pay in the mini-program by 19:15'),
        not_started: m.free ? T('免费报名 · 开场前可取消', 'Free · cancel before the start') : T('可申请退款至 12月11日 19:30', 'Refundable until 12月11日 19:30'),
        in_progress: T('已核销 1/3 家', '1 of 3 stops checked'),
        completed: m.pass && state === 'wallet-expired' ? T('已过期，票夹不再显示', 'Expired — removed from tickets') : T('本次路线已结束', 'This route has ended'),
        refunding: T('退款审核中 · 1–3 个工作日', 'Refund under review · 1–3 days'),
        refunded: T('已原路退回微信', 'Refunded to WeChat'),
        cancelled: T('订单已关闭', 'Order closed'), expired: T('超时未支付，订单已关闭', 'Not paid in time — closed'),
        non_refundable: T('开场前 24 小时内，不可自助退款', 'Within 24 h of start — no self refund'),
        manual_refund: T('客服核对中，结果发到站内消息', 'Support is reviewing'),
      }[k];
      let h = '';
      if (state === 'stale') h += banner(T('没刷新成功，显示的是之前的订单', 'Not refreshed — showing the last copy'), retry());
      // header: cover in the row (S: imagery in rows), status dot + word, one focal number
      h += `<header class="tb2-oh">
          <img class="tb2-oh-img" src="${esc(o.img)}" alt="">
          <div class="tb2-oh-t"><span class="tb2-kick">${esc(o.mode)}${o.org ? ' · ' + esc(o.org) : ''}</span><h1 data-hero-title>${esc(o.title)}</h1><span>${esc(state === 'wallet-expired' ? '可玩至 12月26日 23:59' : o.when)}</span></div>
        </header>
        <div class="tb2-ost">${OSK(state === 'paying' ? 'pending_payment' : k)}<span>${esc(line || '')}</span></div>`;
      const stats = [{ v: m.free ? '¥0' : B.money0(k === 'pending_payment' || k === 'expired' ? B.paid(o) - o.pointYuan : wechat), l: m.free ? T('免费报名', 'Free') : k === 'pending_payment' ? T('待付', 'To pay') : !m.paid ? T('订单金额', 'Order total') : k === 'refunded' ? T('已退回', 'Refunded') : T('实付', 'Paid') }, { v: String(o.qty), l: T('张票', o.qty > 1 ? 'tickets' : 'ticket') }];
      if (o.points && !m.free) stats.push({ v: String(o.points), l: k === 'refunded' ? T('积分返还', 'points back') : T('积分抵扣', 'points used') });
      h += `<div class="tb2-stats">${R.stats(stats, { cols: 3 })}</div>`;
      // progress (affectui · Workflow Run Timeline)
      h += R.sec(T('进度', 'Progress')) + `<div class="tb2-tl">${P.c7.timeline(odSteps(m, state))}</div>`;
      // entitlements as seals for routes being played / done (A signature)
      if (state === 'in-progress' || state === 'done') {
        const n = m.verified ? 3 : 1;
        const names = ['老码头', '外白渡桥', '和平饭店'];
        h += R.sec(T('探店图鉴', 'Stops'), `${n}/3`) + `<div class="r2-list tb2-sealrow">${names.map((x, i) => `<div>${R.seal(x[0], { z: 46, off: i >= n, rot: [-6, 4, -3][i], cls: i < n && m.verified && i === 2 ? 'stamp-in' : '' })}<span>${esc(x)}</span></div>`).join('')}</div>`
          + R.kv([[T('通关奖励', 'Finish reward'), m.verified ? '<span class="tb2-plus">+120 ' + T('积分', 'pts') + '</span>' : T('走完 3 家店后发放', 'After all 3 stops')]], { cls: 'tb2-gap' });
      }
      // order
      h += R.sec(T('订单', 'Order')) + R.kv([
        [T('订单号', 'Order no.'), `<span class="tb2-mono">${esc(o.no)}</span>`, { toast: T('已复制订单号', 'Order number copied') }],
        [T('票种', 'Ticket'), `${esc(o.ticket || '')} × ${o.qty}`],
        m.pass ? null : [T('时间', 'Time'), esc(o.when)],
        o.addr ? [T('集合点', 'Meeting point'), esc(state === 'expired' ? T('待主办方补充', 'To be confirmed') : o.addr), state === 'expired' ? null : { asheet: B.mapSheet(o.addr) }] : null,
        orgRow(o.org),
        tk && ['refunding', 'refunded', 'cancelled', 'expired', 'pending_payment'].indexOf(k) < 0 && state !== 'wallet-expired' ? [T('票', 'Ticket'), T('入场码', 'Entry code'), { push: 'ticket-detail', params: { id: tk.id } }] : null,
      ]);
      // payment
      if (m.paid || k === 'pending_payment') {
        h += R.sec(m.free ? T('报名', 'Sign-up') : T('支付', 'Payment')) + R.kv(m.free ? [
          [T('费用', 'Price'), '¥0'], [T('报名时间', 'Signed up'), esc(createdOf(o, 1))], [T('支付方式', 'Method'), T('无需支付', 'None')],
        ] : [
          [T('票价', 'Price'), `${B.money(o.price)} × ${o.qty}`],
          o.pointYuan ? [T('积分抵扣', 'Points'), '−' + B.money(o.pointYuan)] : null,
          [k === 'pending_payment' ? T('微信待付', 'WeChat due') : T('微信实付', 'WeChat paid'), `<span class="tb2-strong">${B.money(B.paid(o) - o.pointYuan)}</span>`],
          m.paid ? [T('支付时间', 'Paid at'), esc(createdOf(o, 1))] : null,
          m.paid ? [T('交易单号', 'Transaction'), '<span class="tb2-mono">4200002613202612107781</span>'] : null,
        ]);
      }
      if (k === 'refunding' || k === 'refunded') {
        h += R.sec(T('退款', 'Refund')) + R.kv([
          [T('退款金额', 'Amount'), `<span class="tb2-strong">${B.money(wechat)}</span>`],
          o.points ? [T('积分返还', 'Points back'), String(o.points)] : null,
          o.reason ? [T('原因', 'Reason'), esc(o.reason)] : null,
        ]);
      }
      if (k === 'manual_refund') h += R.sec(T('售后', 'Support')) + R.list([{ icon: 'bubble', title: T('查看处理进度', 'See progress'), sub: T('客服核对中', 'Support is reviewing'), on: csAction }]);
      // team (not an order change) — only for routes not yet finished
      const teamOn = !m.free && (k === 'not_started' || k === 'in_progress') && o.mode !== '自由探索';
      if (teamOn) h += R.sec(T('组队', 'Team')) + R.list([{ icon: 'person-plus', title: T('叫上队友', 'Invite teammates'), sub: k === 'in_progress' ? T('已开场，仅邀请可加入', 'Started — invite only') : T('组队不影响退款规则', 'Teams don’t change refunds'), on: { push: 'team-create' } }]);
      if (m.paid && o.qty > 1 && (k === 'not_started' || k === 'in_progress')) h += R.list([{ icon: 'people', title: T('同行席位', 'Shared seats'), value: T(`${o.qty} 人票`, `${o.qty} seats`), on: { push: 'journey-seats' } }], { cls: 'tb2-gap' });
      // messages consent (kobra Form: toggle row + footer validation)
      const consentOn = m.paid && ['refunding', 'refunded', 'cancelled', 'expired'].indexOf(k) < 0;
      if (consentOn) {
        const failed = state === 'consent-failed';
        h += R.sec(T('消息', 'Messages')) + `<div class="r2-list"><div class="r2-row"><span class="r2-rt"><b>${T('接收活动消息', 'Event messages')}</b><span>${esc(o.org)}</span></span><button type="button" class="toggle tb2-tg${failed ? ' on' : ''}" data-tb="tb2-consent" aria-label="${T('接收活动消息', 'Event messages')}" aria-pressed="${failed}"></button></div></div>`
          + foot(failed ? `${T('没有保存成功', 'Not saved')} <button type="button" class="tb2-link" data-tb="tb2-consent-retry">${T('重试', 'Retry')}</button>` : '', { err: failed, attr: ' data-cmsg' });
      }
      // invoice
      if (m.paid && !m.free && ['refunded', 'cancelled', 'expired'].indexOf(k) < 0) {
        const inv = state === 'invoice-ing' ? 'ing' : state === 'invoice-blocked' ? 'blocked' : (state === 'done' || state === 'wallet-expired') ? 'issued' : k === 'refunding' ? 'paused' : 'can';
        const IV = { can: [T('未申请', 'Not requested'), C.idle], ing: [T('开具中', 'Issuing'), C.warn], issued: [T('已开具', 'Issued'), C.ok], paused: [T('退款核对中', 'On hold'), C.warn], blocked: [T('暂不可申请', 'Not available'), C.idle] }[inv];
        h += R.sec(T('发票', 'Invoice')) + R.kv([
          [T('开票状态', 'Status'), R.dot(IV[1], IV[0])],
          inv === 'issued' ? [T('发票号', 'Invoice no.'), '<span class="tb2-mono">26312000000041183572</span>'] : null,
          inv === 'can' ? [T('申请开票', 'Request invoice'), '', { push: 'invoice-apply', params: { order: o.id } }] : null,
          inv === 'ing' || inv === 'issued' ? [T('开票申请', 'Request'), T('查看', 'View'), { push: 'invoice-detail', params: { id: inv === 'issued' ? 'i2' : 'i1' } }] : null,
        ]) + (inv === 'blocked' ? foot(T('开票单位开通后可申请', 'Opens once the issuer is set up')) : '');
      }
      if (m.paid) h += R.sec(T('报名人', 'Attendee')) + R.kv([[T('姓名', 'Name'), '探索者'], [T('手机', 'Phone'), '138****0000']]);
      if (state === 'done') h += R.sec(T('下次再来', 'Next time')) + R.list([{ img: 'assets/fe-night.jpg', title: '外滩夜行（跨年场）', sub: T('12-26 开场', 'Starts Dec 26'), on: { push: 'activity-detail', params: { id: 'a1' } } }]);
      h += R.note(RULE, T('退款规则', 'Refund rules'));
      // one primary action (owner: read-only + 申请退款 under the 24-hour rule)
      const entry = tk ? R.btn(T('入场码', 'Entry code'), { push: 'ticket-detail', params: { id: tk.id } }, { icon: 'qr' }) : R.btn(T('入场码', 'Entry code'), { push: 'ticket-detail', params: { order: o.id } }, { icon: 'qr' });
      let cta = '';
      if (state === 'cancelling') cta = R.cta(entry, R.btn(T('退款处理中', 'Processing'), null, { kind: 'glass', disabled: true }));
      else if (k === 'not_started' && m.free) cta = R.cta(entry, R.btn(T('取消报名', 'Cancel'), { push: 'refund', params: { id: o.id }, pstate: 'free' }, { kind: 'glass' }));
      else if (k === 'not_started') cta = R.cta(entry, R.btn(T('申请退款', 'Refund'), { push: 'refund', params: { id: o.id } }, { kind: 'glass' }));
      else if (k === 'in_progress' || k === 'non_refundable') cta = R.cta(entry);
      else if (k === 'completed' && state !== 'wallet-expired') cta = R.cta(R.btn(T('查看记录', 'See your run'), { push: 'roam-history' }));
      else if (k === 'manual_refund') cta = R.cta(R.btn(T('联系客服', 'Contact support'), csAction));
      return h + (cta || pad + pad);
    },
    bind: (root, ctx) => {
      root.__tbState = ctx.state;
      const msg = root.querySelector('[data-cmsg]');
      const save = () => {
        if (!msg) return;
        msg.className = 'tb2-foot'; msg.textContent = T('正在保存…', 'Saving…');
        setTimeout(() => { if (msg.isConnected) msg.textContent = T('已开启，可在设置里退订', 'On — turn off in Settings'); }, 600);
      };
      B.act('tb2-consent', (el) => { const on = el.classList.toggle('on'); el.setAttribute('aria-pressed', String(on)); if (on) save(); else if (msg) msg.textContent = ''; });
      B.act('tb2-consent-retry', save);
    },
  });

  /* ======================= refund · 申请退款 (S form, 24-hour rule) ======================= */
  const RF = { why: 0 };
  const WHY = [T('行程有变', 'Change of plans'), T('买错场次或票种', 'Wrong session or ticket'), T('天气原因', 'Weather'), T('其他', 'Other')];
  rebuild('refund', {
    large: false,
    nav: ({ state }) => ({ title: state === 'free' ? T('取消报名', 'Cancel sign-up') : T('申请退款', 'Request refund') }),
    render: ({ state, params }) => {
      const o = ord((params && params.id) || (state === 'free' ? 'o7' : state === 'unpaid' ? 'o2' : 'o1')) || B.orders[0];
      if (state === 'unpaid') return R.empty({ icon: 'clock', title: T('这笔订单还没付款', 'This order isn’t paid'), sub: T('超时未付会自动关闭', 'Unpaid orders close on their own'), action: [T('查看订单', 'View order'), { back: '' }] });
      const free = state === 'free' || o.free;
      const busy = state === 'submitting';
      const head = R.list([{ img: o.img, title: esc(o.title), sub: esc(o.when), value: vcol(price(o)) }]);
      const amount = free ? '' : R.sec(T('退回', 'You get back')) + `<div class="tb2-stats">${R.stats([{ v: B.money0(paidOf(o)), l: T('原路退回微信', 'to WeChat') }].concat(o.points ? [{ v: String(o.points), l: T('积分返还', 'points back') }] : []), { cols: 2 })}</div>`;
      const reasons = R.sec(T('原因', 'Reason')) + `<div class="r2-list" role="radiogroup">${WHY.map((w, i) => `<button type="button" class="r2-row tap tb2-pick${RF.why === i ? ' on' : ''}" data-tb="tb2-why" data-i="${i}" role="radio" aria-checked="${RF.why === i}"${busy ? ' disabled' : ''}><span class="r2-rt"><b>${esc(w)}</b></span>${I('check', 18)}</button>`).join('')}</div>`;
      const ok = free ? T('取消报名', 'Cancel sign-up') : T('申请退款', 'Request refund');
      const dlg = { title: free ? T('取消报名？', 'Cancel sign-up?') : T('申请退款？', 'Request a refund?'), msg: T('名额会释放，提交后不可撤销', 'Your place is released. This can’t be undone.'), ok, danger: true, cancel: T('再想想', 'Not now'), then: { state: 'submitting' } };
      return `${R.sec(T('订单', 'Order'))}${head}${amount}${reasons}${foot(T('开场 24 小时前可申请', 'Until 24 h before the start'))}${R.note(RULE, T('退款规则', 'Refund rules'))}
        ${R.cta(busy ? `<button class="r2-btn primary" disabled>${T('提交中…', 'Submitting…')}</button>` : R.btn(ok, { dialog: dlg }))}`;
    },
    bind: (root, ctx) => {
      B.act('tb2-why', (b) => {
        if (b.disabled) return;
        RF.why = Number(b.dataset.i);
        root.querySelectorAll('[data-tb="tb2-why"]').forEach((x) => { const on = x === b; x.classList.toggle('on', on); x.setAttribute('aria-checked', String(on)); });
      });
      if (ctx.state === 'submitting') {
        const id = (ctx.params && ctx.params.id) || 'o1';
        setTimeout(() => {
          if (!B.alive(root)) return;
          const o = B.orders.find((x) => x.id === id);
          if (o) o.status = o.free ? 'cancelled' : 'refunding';
          P.toast(o && o.free ? T('已取消报名', 'Sign-up cancelled') : T('退款申请已提交', 'Refund requested'));
          P.nav.pop();
        }, 1800);
      }
    },
  });

  /* ======================= ticket-wallet · 票夹 (H: stamp tickets, flip to the code) ======================= */
  const W = { cur: 0, flipped: false, qr: 'idle', seed: 1 };
  const tkSub = (t) => {
    if (t.locked) return R.dot(t.tag === '退款中' ? C.warn : 'var(--r2-gold)', t.tag === '退款中' ? T('退款中', 'Refunding') : T('12月20日开场', 'Starts 12月20日'));
    if (t.completed) return R.dot(C.ok, T('已通关', 'Finished'));
    return R.dot(C.live, t.expiry ? esc(t.expiry) : T('可使用', 'Ready'));
  };
  function wCard(t, i) {
    const img = t.img || 'assets/city-camera.jpg';
    const front = `<div class="tb2-face tb2-front${t.locked ? ' locked' : ''}">
        ${R.stamp(img, { cls: 'tb2-wst', alt: t.title })}
        <div class="tb2-wt"><span class="tb2-kick">${esc(t.type)}</span><b>${esc(t.title)}</b>${tkSub(t)}</div>
        ${t.completed ? R.seal('通', { z: 52, rot: -9, cls: 'tb2-wseal' }) : ''}
      </div>`;
    const stubSeal = `<div class="tb2-sealstub">${R.seal('通', { z: 84, rot: -8 })}<b>${T('已通关', 'Finished')}</b><span>12月12日 21:02</span></div>`;
    const back = t.locked ? '' : `<div class="tb2-face tb2-back">${P.c7.ticket({
      kicker: esc(t.type), title: t.title, sub: esc(t.expiry || (t.completed ? T('已通关', 'Finished') : '')),
      stub: t.completed ? stubSeal : `<div class="tb2-stub" data-qr></div>`,
      cls: 'tb2-tk',
    })}<div class="tb2-backbar"><button type="button" class="tb2-link" data-push="order-detail" data-params='${esc(JSON.stringify({ id: t.order }))}'>${T('订单', 'Order')}</button><button type="button" class="tb2-link" data-push="ticket-detail" data-params='${esc(JSON.stringify({ id: t.id }))}'>${I('qr', 15)}${T('全屏', 'Full screen')}</button></div></div>`;
    return `<div class="tb2-wc" data-i="${i}" role="button" tabindex="0" aria-label="${esc(t.title)}"><div class="tb2-flip">${front}${back}</div></div>`;
  }
  rebuild('ticket-wallet', {
    nav: () => ({ title: T('票夹', 'Tickets'), right: [{ icon: 'list', label: T('订单', 'Orders'), on: { push: 'order-list' } }] }),
    render: ({ state }) => {
      const list = B.tickets;
      if (state === 'loading' || state === 'focus-loading') return `<div class="tb2-wsk" aria-busy="true"><i class="r2-sk"></i>${state === 'focus-loading' ? `<span>${T('正在找到这张票', 'Finding your ticket')}</span>` : ''}</div>`;
      if (state === 'error') return R.error({ title: T('票夹没有打开', 'Couldn’t open tickets') });
      if (state === 'focus-missing') return R.empty({ icon: 'ticket', title: T('没找到这张票', 'Ticket not found'), sub: T('回到参与记录再试一次', 'Try again from your activity'), action: [T('重试', 'Try again'), { state: 'normal' }] });
      if (state === 'signed-out') return R.signedOut();
      if (state === 'empty') return R.empty({ seal: '票', title: T('还没有票', 'No tickets yet'), sub: T('在小程序报名后会出现在这里', 'Tickets from the mini-program show up here'), action: [T('去发现', 'Explore'), { tab: 'home' }] });
      if (state === 'locked') { W.cur = list.findIndex((t) => t.locked); W.flipped = false; }
      else if (state === 'flipped') { W.cur = 0; W.flipped = true; W.qr = 'ready'; }
      else if (state === 'qr-error') { W.cur = 1; W.flipped = true; W.qr = 'error'; }
      else { W.flipped = false; W.qr = 'idle'; }
      return `<div class="tb2-wl"><div class="tb2-deck" data-deck>${list.map(wCard).join('')}</div>
        <div class="tb2-wcount" data-count aria-hidden="true"></div>
        <div data-team></div>
        ${R.cta(`<button class="r2-btn primary" data-tb="tb2-wstart">${I('play', 16)}<span data-lbl>${T('开始游戏', 'Start')}</span></button>`)}</div>`;
    },
    bind: (root) => {
      const deck = root.querySelector('[data-deck]');
      if (!deck) return;
      const list = B.tickets;
      const cards = [].slice.call(deck.querySelectorAll('.tb2-wc'));
      const start = root.querySelector('[data-tb="tb2-wstart"]');
      const cta = start && start.closest('.r2-cta');
      const count = root.querySelector('[data-count]');
      const team = root.querySelector('[data-team]');
      W.cur = Math.max(0, Math.min(W.cur, list.length - 1));
      const step = () => (cards[1] ? cards[1].offsetLeft - cards[0].offsetLeft : 314);
      function drawQr() {
        const t = list[W.cur]; const box = cards[W.cur] && cards[W.cur].querySelector('[data-qr]');
        if (!box || !t) return;
        if (W.qr === 'loading') box.innerHTML = `<div class="tb2-qrph"><i class="r2-sk"></i></div><span class="tb2-cap">${T('生成中…', 'Generating…')}</span>`;
        else if (W.qr === 'error') box.innerHTML = `<div class="tb2-qrph err">${I('warn', 26)}<b>${T('入场码没生成', 'Code didn’t load')}</b><button type="button" class="r2-btn tinted" data-tb="tb2-wqr">${T('重新生成', 'Try again')}</button></div>`;
        else if (W.qr === 'ready') box.innerHTML = `<span class="c7-qr-wrap">${P.c7.qr(t.id + W.seed, { size: 160, label: T('入场码', 'Entry code') })}</span><span class="tb2-cap">${T('出示给工作人员扫码', 'Show this at the entrance')}</span>`;
        else box.innerHTML = '';
      }
      function layout() {
        const t = list[W.cur];
        cards.forEach((c, i) => {
          c.classList.toggle('c', i === W.cur);
          c.classList.toggle('flipped', i === W.cur && W.flipped);
          c.setAttribute('aria-hidden', String(W.flipped && i !== W.cur));
        });
        deck.classList.toggle('flipped', W.flipped);
        if (count) count.textContent = `${W.cur + 1} / ${list.length}`;
        if (team) team.innerHTML = t.team && !W.flipped ? R.list([{ icon: 'people', title: esc(t.team.title), sub: T('我的队伍', 'My team'), value: esc(t.team.n), on: { push: 'team-detail', params: { title: t.team.title } } }]) : '';
        if (cta) cta.hidden = !!(t.locked || t.noGame);
        if (start) {
          start.querySelector('[data-lbl]').textContent = t.completed ? T('查看记录', 'See your run') : T('开始游戏', 'Start');
          start.setAttribute('aria-label', (t.completed ? T('查看记录', 'See your run') : T('开始游戏', 'Start')) + '：' + t.title);
        }
        drawQr();
      }
      function go(i, smooth) {
        if (i < 0 || i >= list.length) return;
        if (i !== W.cur) { W.cur = i; W.flipped = false; W.qr = 'idle'; layout(); }
        deck.scrollTo({ left: i * step(), behavior: smooth ? 'smooth' : 'auto' });
      }
      function flip() {
        const t = list[W.cur];
        if (t.locked) { P.toast(t.tag === '退款中' ? T('退款中的票不能使用', 'Refunding — can’t be used') : T('开场后可用', 'Usable once it starts')); return; }
        W.flipped = !W.flipped;
        if (W.flipped && !t.completed) {
          W.qr = 'loading'; layout();
          clearTimeout(W.qt); W.qt = setTimeout(() => { if (B.alive(root) && W.flipped && W.qr === 'loading') { W.qr = 'ready'; drawQr(); } }, 650);
        } else { if (!W.flipped) W.qr = 'idle'; layout(); }
        if (W.flipped && t.completed) { const s = cards[W.cur].querySelector('.tb2-sealstub .r2-seal'); if (s) { s.classList.remove('stamp-in'); void s.offsetWidth; s.classList.add('stamp-in'); } }
      }
      let raf = 0;
      deck.addEventListener('scroll', () => {
        if (W.flipped) return;
        cancelAnimationFrame(raf);
        raf = requestAnimationFrame(() => { const i = Math.round(deck.scrollLeft / step()); if (i !== W.cur && i >= 0 && i < list.length) { W.cur = i; W.qr = 'idle'; layout(); } });
      }, { passive: true });
      deck.addEventListener('click', (e) => {
        if (e.target.closest('[data-push],[data-tb]')) return;
        const c = e.target.closest('.tb2-wc'); if (!c) return;
        const i = Number(c.dataset.i);
        if (i === W.cur) flip(); else if (!W.flipped) go(i, true);
      });
      deck.addEventListener('keydown', (e) => {
        if (e.key === 'ArrowRight' && !W.flipped) go(W.cur + 1, true);
        else if (e.key === 'ArrowLeft' && !W.flipped) go(W.cur - 1, true);
        else if ((e.key === 'Enter' || e.key === ' ') && e.target.classList.contains('c')) { e.preventDefault(); flip(); }
      });
      B.act('tb2-wqr', () => { W.qr = 'loading'; drawQr(); setTimeout(() => { if (B.alive(root)) { W.qr = 'ready'; W.seed++; drawQr(); } }, 700); });
      B.act('tb2-wstart', () => {
        const t = list[W.cur];
        if (t.completed) { P.nav.push('roam-history', { id: t.id }); return; }
        P.nav.push('play-session', { id: t.id, title: t.title });
      });
      layout();
      requestAnimationFrame(() => { deck.scrollLeft = W.cur * step(); });
    },
  });

  /* ======================= ticket-detail · 入场码 (H: bencho Ticket + kobra QR, seal once used) ======================= */
  const TD = { seed: 1 };
  function tdTicket(params) {
    const p = params || {};
    let t = B.tickets.find((x) => x.id === p.id);
    if (!t && p.order) {
      t = B.tickets.find((x) => x.order === p.order);
      if (!t) { const o = ord(p.order) || B.orders[0]; t = { id: 'o-' + o.id, title: o.title, type: o.mode, sub: o.when, img: o.img, order: o.id }; }
    }
    return t || B.tickets[1];
  }
  rebuild('ticket-detail', {
    large: false,
    nav: () => ({ title: T('入场码', 'Entry code') }),
    render: ({ params }) => {
      const t = tdTicket(params);
      const o = ord(t.order) || {};
      const rows = [[T('票种', 'Ticket'), esc(o.ticket || t.type)], [T('有效期', 'Valid'), esc(t.expiry || o.when || '')]];
      const stub = t.completed
        ? `<div class="tb2-sealstub">${R.seal('通', { z: 96, rot: -8, cls: 'stamp-in' })}<b>${T('已通关', 'Finished')}</b><span>12月12日 21:02</span></div>`
        : t.locked
          ? `<div class="tb2-sealstub">${R.seal(t.tag === '退款中' ? '退' : '未', { z: 84, off: true })}<b>${t.tag === '退款中' ? T('退款中，不能使用', 'Refunding — not usable') : T('开场后可用', 'Usable once it starts')}</b></div>`
          : `<div class="tb2-stub big" data-qr><span class="c7-qr-wrap">${P.c7.qr(t.id + TD.seed, { size: 208, label: T('入场码', 'Entry code') })}</span><span class="tb2-cap">${T('出示给工作人员扫码', 'Show this at the entrance')}</span></div>`;
      return `<div class="tb2-td">${R.stamp(t.img || 'assets/city-camera.jpg', { cls: 'tb2-tdst', alt: t.title })}${P.c7.ticket({ kicker: esc(t.type) + (o.org ? ' · ' + esc(o.org) : ''), title: t.title, sub: esc(o.when || t.sub || ''), rows, stub, cls: 'tb2-tk' })}</div>
        ${t.completed || t.locked ? '' : `<div class="tb2-cd"><span data-cd>${T('60 秒后自动刷新', 'Refreshes in 60 s')}</span>${R.bar(60, 60, { cls: 'tb2-cdbar' })}</div>`}
        ${R.list([{ icon: 'doc', title: T('订单', 'Order'), sub: esc(o.no || ''), on: { push: 'order-detail', params: { id: t.order } } }], { cls: 'tb2-gap' })}${pad}${pad}`;
    },
    bind: (root, ctx) => {
      const t = tdTicket(ctx.params);
      const box = root.querySelector('[data-qr]'); const cd = root.querySelector('[data-cd]'); const bar = root.querySelector('.tb2-cdbar i');
      if (!box || !cd) return;
      let left = 60;
      const h = setInterval(() => {
        if (!B.alive(root)) { clearInterval(h); return; }
        left -= 1;
        if (left <= 0) { TD.seed++; const w = box.querySelector('.c7-qr-wrap'); if (w) w.innerHTML = P.c7.qr(t.id + TD.seed, { size: 208 }); left = 60; }
        cd.textContent = T(`${left} 秒后自动刷新`, `Refreshes in ${left} s`);
        if (bar) bar.style.setProperty('--w', (left / 60) * 100 + '%');
      }, 1000);
    },
  });

  /* ======================= coupon-wallet · 优惠券 (S list) ======================= */
  const CW = { seg: 0 };
  const CPS = (c) => (c.status === 0 ? (c.notStarted ? [T('未开始', 'Not yet'), 'var(--r2-gold)'] : [T('待使用', 'Ready'), C.live]) : c.status === 1 ? [T('已使用', 'Used'), C.idle] : c.status === 2 ? [T('已过期', 'Expired'), C.idle] : [T('已失效', 'Void'), C.bad]);
  const cpState = (c) => (c.status === 0 ? (c.notStarted ? 'not-started' : 'normal') : c.status === 1 ? 'used' : c.status === 2 ? 'expired' : 'unavailable');
  const cpMatch = (c, s) => s === 0 || (s === 1 && c.status === 0) || (s === 2 && c.status === 1) || (s === 3 && c.status >= 2);
  rebuild('coupon-wallet', {
    nav: () => ({ title: T('优惠券', 'Coupons') }),
    render: ({ state }) => {
      const seg = P.ui.seg([T('全部', 'All'), T('待使用', 'Ready'), T('已使用', 'Used'), T('已过期', 'Expired')], state === 'normal' ? CW.seg : 0);
      if (state === 'signed-out') return R.signedOut();
      if (state === 'no-permission') return noPerm(T('当前身份不能查看这些优惠券', 'This account can’t see these coupons'));
      if (state === 'loading') return seg + '<div class="r2-pad"></div>' + R.skeleton('list');
      if (state === 'error') return seg + R.error({ title: T('优惠券没有加载出来', 'Couldn’t load coupons') });
      if (state === 'empty') return seg + R.empty({ seal: '券', title: T('还没有优惠券', 'No coupons yet'), sub: T('通关和探店会得到商家券', 'Finish routes to earn shop coupons') });
      const rows = B.coupons.map((c) => {
        const s = CPS(c);
        return R.row({ icon: 'gift', tint: c.status === 0 ? 'var(--r2-accent)' : 'var(--r2-ink3)', title: esc(c.name), sub: esc(c.merchant), value: vcol(null, R.dot(s[1], s[0])), on: { push: 'coupon-detail', params: { id: c.id, name: c.name }, pstate: cpState(c) } }).replace('class="r2-row', `data-cp="${c.id}" class="r2-row`);
      });
      return `${seg}<div class="r2-pad"></div><div data-cplist>${R.list(rows)}</div><div data-cpempty hidden>${R.empty({ icon: 'tray', title: T('这里没有优惠券', 'Nothing here') })}</div>${pad}`;
    },
    bind: (root, ctx) => {
      if (ctx.state !== 'normal') return;
      const seg = root.querySelector('[data-seg]'); if (!seg) return;
      const apply = (s) => {
        CW.seg = s; let n = 0;
        root.querySelectorAll('[data-cp]').forEach((r) => { const c = B.coupons.find((x) => x.id === r.dataset.cp); const on = cpMatch(c, s); r.hidden = !on; if (on) n++; });
        const list = root.querySelector('[data-cplist]'); if (list) list.hidden = !n;
        const em = root.querySelector('[data-cpempty]'); if (em) em.hidden = n > 0;
      };
      seg.querySelectorAll('button').forEach((b) => b.addEventListener('click', () => apply(Number(b.dataset.p))));
      apply(CW.seg);
    },
  });

  /* ======================= coupon-detail · 核销码 (H: bencho Ticket + kobra QR, seal once used) ======================= */
  const CQ = { seed: 1, hop: false };
  function cqCoupon(state, params) {
    if (state === 'not-started') return B.coupons[1];
    if (state === 'used') return B.coupons[2];
    if (state === 'expired') return B.coupons[3];
    if (state === 'unavailable') return B.coupons[4];
    return B.coupons.find((x) => x.id === (params && params.id)) || B.coupons[0];
  }
  rebuild('coupon-detail', {
    large: false,
    nav: ({ state }) => ({ title: ['used', 'expired', 'unavailable'].indexOf(state) >= 0 ? T('优惠券', 'Coupon') : T('核销码', 'Coupon code') }),
    render: ({ state, params }) => {
      if (state === 'not-mine') return R.empty({ icon: 'lock', title: T('这张券不在你的券包里', 'This coupon isn’t yours'), action: [T('我的优惠券', 'My coupons'), { back: '' }] });
      if (state === 'missing-param') return R.empty({ icon: 'info', title: T('链接已失效', 'This link has expired'), action: [T('我的优惠券', 'My coupons'), { back: '' }] });
      if (state === 'login-pending') return R.empty({ icon: 'person', title: T('登录状态待确认', 'Confirm your sign-in'), action: [T('登录', 'Sign in'), { push: 'login' }] });
      if (state === 'revoked') return R.empty({ seal: '撤', title: T('优惠券已撤销', 'Coupon withdrawn'), sub: T('商家已撤回这张券', 'The shop withdrew this coupon') });
      if (state === 'disabled') return R.empty({ icon: 'qr', title: T('核销码暂不可用', 'Code unavailable'), sub: T('请联系客服', 'Contact support'), action: [T('联系客服', 'Contact support'), csAction] });
      const c = cqCoupon(state, params);
      const until = /有效期至\s*(.+)$/.exec(c.date);
      const rows = [until ? [T('有效期', 'Valid until'), esc(until[1])] : null, [T('券号', 'Code'), 'CQ-' + c.id.toUpperCase() + '-0921']].filter(Boolean);
      let stub;
      if (state === 'used') stub = `<div class="tb2-sealstub">${R.seal('核', { z: 96, rot: -8, cls: 'stamp-in' })}<b>${T('已核销', 'Redeemed')}</b><span>12月9日 20:41</span></div>`;
      else if (state === 'expired' || state === 'unavailable') stub = `<div class="tb2-sealstub">${R.seal(state === 'expired' ? '期' : '废', { z: 84, off: true })}<b>${state === 'expired' ? T('已过期', 'Expired') : T('已失效', 'Void')}</b><span>${state === 'expired' ? T('12月1日到期', 'Ended 12月1日') : T('平台已停用这张券', 'Voided by the platform')}</span></div>`;
      else if (state === 'not-started') stub = `<div class="tb2-sealstub">${I('clock', 40)}<b>${T('还没到可用时间', 'Not usable yet')}</b><span>${T('12月15日 10:00 起', 'From 12月15日 10:00')}</span></div>`;
      else if (state === 'loading') stub = `<div class="tb2-stub big"><div class="tb2-qrph lg"><i class="r2-sk"></i></div><span class="tb2-cap">${T('生成中…', 'Generating…')}</span></div>`;
      else if (state === 'error') stub = `<div class="tb2-stub big"><div class="tb2-qrph lg err">${I('warn', 28)}<b>${T('核销码没加载出来', 'Code didn’t load')}</b><button type="button" class="r2-btn tinted" data-tb="tb2-cqretry">${T('重试', 'Try again')}</button></div></div>`;
      else stub = `<div class="tb2-stub big" data-cq><span class="c7-qr-wrap">${P.c7.qr(c.id + CQ.seed, { size: 208, label: T('核销码', 'Coupon code') })}</span><span class="tb2-cap">${T('出示给店员扫码', 'Show this to the staff')}</span></div>`;
      const live = state === 'normal' || state === 'poll-error';
      const dim = state === 'expired' || state === 'unavailable';
      return `${state === 'poll-error' ? banner(T('核销状态暂未更新', 'Redemption status not updated'), retry(T('刷新', 'Refresh'), { state: 'normal' })) : ''}
        <div class="tb2-td">${P.c7.ticket({ kicker: esc(c.merchant), title: c.name, sub: esc(c.desc), rows, stub, cls: 'tb2-tk' + (dim ? ' dim' : '') })}</div>
        ${live ? `<div class="tb2-cd"><span data-cd>${T('60 秒后自动刷新', 'Refreshes in 60 s')}</span>${R.bar(60, 60, { cls: 'tb2-cdbar' })}${R.btn(T('刷新', 'Refresh'), { tb: 'tb2-cqrefresh' }, { kind: 'tinted', icon: 'refresh' })}</div>` : ''}
        ${c.shop ? R.list([{ icon: 'pin', title: esc(c.shop.split(' · ')[0]), sub: esc(c.shop.split(' · ')[1] || ''), on: { asheet: B.mapSheet(c.shop) } }], { cls: 'tb2-gap' }) : ''}
        ${pad}${pad}`;
    },
    bind: (root, ctx) => {
      const c = cqCoupon(ctx.state, ctx.params);
      const box = root.querySelector('[data-cq] .c7-qr-wrap'); const cd = root.querySelector('[data-cd]'); const bar = root.querySelector('.tb2-cdbar i');
      let left = 60;
      const paint = () => { if (cd) cd.textContent = T(`${left} 秒后自动刷新`, `Refreshes in ${left} s`); if (bar) bar.style.setProperty('--w', (left / 60) * 100 + '%'); };
      const draw = () => { if (box) box.innerHTML = P.c7.qr(c.id + CQ.seed, { size: 208 }); };
      if (box && cd) {
        const h = setInterval(() => { if (!B.alive(root)) { clearInterval(h); return; } left -= 1; if (left <= 0) { CQ.seed++; draw(); left = 60; } paint(); }, 1000);
      }
      B.act('tb2-cqrefresh', () => { if (!box) { CQ.hop = true; P.nav.setState('loading'); return; } CQ.seed++; draw(); left = 60; paint(); });
      B.act('tb2-cqretry', () => { CQ.hop = true; P.nav.setState('loading'); });
      if (ctx.state === 'loading' && CQ.hop) { CQ.hop = false; setTimeout(() => { if (B.alive(root)) P.nav.setState('normal'); }, 700); }
    },
  });

  /* ======================= points-history · 积分明细 (S) ======================= */
  const PH = { seg: 0 };
  const phRow = (r) => `<div class="r2-row" data-delta="${r[2]}"><span class="r2-rt"><b>${esc(r[0])}</b><span>${esc(r[1])}</span></span><span class="tb2-vc"><b class="${r[2] > 0 ? 'tb2-plus' : ''}">${r[2] > 0 ? '+' + r[2] : r[2]}</b><span class="tb2-cap">${T('余额', 'Bal.')} ${r[3]}</span></span></div>`;
  rebuild('points-history', {
    nav: () => ({ title: T('积分明细', 'Points') }),
    render: ({ state }) => {
      if (state === 'signed-out') return R.signedOut();
      if (state === 'loading') return R.skeleton('list');
      if (state === 'error') return R.error({ title: T('积分明细没有加载出来', 'Couldn’t load points') });
      if (state === 'empty') return R.empty({ seal: '分', title: T('还没有积分记录', 'No points yet'), sub: T('打卡和通关都会得到积分', 'Check-ins and finishes earn points') });
      const sel = state === 'income' || state === 'income-empty' ? 1 : state === 'expense-empty' ? 2 : 0;
      const seg = P.ui.seg([T('全部', 'All'), T('获得', 'Earned'), T('使用', 'Spent')], state === 'normal' ? PH.seg : sel);
      const head = big('1,240', T('当前积分', 'Points balance')) + seg;
      if (state === 'income-empty' || state === 'expense-empty') return head + R.empty({ icon: 'tray', title: state === 'income-empty' ? T('还没有获得记录', 'Nothing earned yet') : T('还没有使用记录', 'Nothing spent yet') });
      const tail = state === 'more' ? `<button type="button" class="r2-btn plain tb2-more" data-tb="tb2-phmore">${T('加载更多', 'Load more')}</button>`
        : state === 'end' ? `<div class="tb2-end">${T('没有更早的记录了', 'That’s everything')}</div>` : '';
      return `${state === 'refresh-fail' ? banner(T('刷新失败，显示的是上次结果', 'Couldn’t refresh — showing last results'), retry()) : ''}${head}
        <div data-plist>${B.points.map((g) => `<section data-pg>${mh(g.m)}<div class="r2-list">${g.rows.map(phRow).join('')}</div></section>`).join('')}</div><div data-pempty hidden></div>${tail}${pad}`;
    },
    bind: (root, ctx) => {
      const seg = root.querySelector('[data-seg]');
      const groups = root.querySelectorAll('[data-pg]');
      B.act('tb2-phmore', (el) => { if (!el.isConnected) return; const d = document.createElement('div'); d.className = 'tb2-end'; d.textContent = T('没有更早的记录了', 'That’s everything'); el.replaceWith(d); });
      if (!seg || !groups.length) return;
      const apply = (f) => {
        if (ctx.state === 'normal') PH.seg = f;
        let n = 0;
        groups.forEach((g) => { let k = 0; g.querySelectorAll('[data-delta]').forEach((r) => { const d = Number(r.dataset.delta); const on = f === 0 || (f === 1 && d > 0) || (f === 2 && d < 0); r.hidden = !on; if (on) k++; }); g.hidden = !k; n += k; });
        const em = root.querySelector('[data-pempty]');
        if (em) { em.hidden = n > 0; em.innerHTML = n ? '' : R.empty({ icon: 'tray', title: f === 1 ? T('还没有获得记录', 'Nothing earned yet') : T('还没有使用记录', 'Nothing spent yet') }); }
        const m = root.querySelector('.tb2-more,.tb2-end'); if (m) m.hidden = !n;
      };
      seg.querySelectorAll('button').forEach((b) => b.addEventListener('click', () => apply(Number(b.dataset.p))));
      apply(ctx.state === 'normal' ? PH.seg : ctx.state === 'income' ? 1 : 0);
    },
  });

  /* ======================= withdraw-history · 提现记录 (S) ======================= */
  const WD_MORE = [{ id: 'x5', time: '2026-10-15 10:02', amount: 260, status: 1 }, { id: 'x6', time: '2026-09-30 21:47', amount: 150, status: 1 }];
  const WDS = [[T('处理中', 'Processing'), C.warn], [T('已到账', 'Paid out'), C.ok], [T('未成功 · 已退回', 'Failed · returned'), C.bad]];
  const wdRow = (w) => { const s = WDS[w.status] || [T('待确认', 'Pending'), C.idle]; return R.row({ icon: 'ta-wechat', tint: '#30D158', title: T('提现到微信', 'Paid to WeChat'), sub: esc(`${Number(w.time.slice(5, 7))}月${Number(w.time.slice(8, 10))}日 ${w.time.slice(11)}`), value: vcol(B.money0(w.amount), R.dot(s[1], s[0])) }); };
  rebuild('withdraw-history', {
    nav: () => ({ title: T('提现记录', 'Withdrawals') }),
    render: ({ state }) => {
      if (state === 'signed-out') return R.signedOut();
      if (state === 'no-permission') return noPerm(T('当前身份不能查看提现记录', 'This account can’t see withdrawals'));
      if (state === 'loading') return R.skeleton('list');
      if (state === 'error') return R.error({ title: T('提现记录没有加载出来', 'Couldn’t load withdrawals') });
      if (state === 'empty') return R.empty({ icon: 'tb-wallet', title: T('还没有提现记录', 'No withdrawals yet'), action: [T('去提现', 'Withdraw'), { back: '' }] });
      const tail = state === 'more' ? `<button type="button" class="r2-btn plain tb2-more" data-tb="tb2-whmore">${T('加载更多', 'Load more')}</button>`
        : state === 'more-error' ? foot(`${T('更早的记录没有加载出来', 'Couldn’t load older records')} ${retry(T('重试', 'Retry'), { state: 'more' })}`, { err: true, cls: 'tb2-center' }) : '';
      return `<div class="tb2-stats">${R.stats([{ v: '¥2,108', l: T('累计到账', 'Paid out') }, { v: '¥320', l: T('处理中', 'Processing') }], { cols: 2 })}</div>
        ${mh(T('全部记录', 'All records'))}<div class="r2-list" data-wlist>${B.withdrawals.map(wdRow).join('')}</div>${tail}${pad}`;
    },
    bind: () => {
      B.act('tb2-whmore', (el) => { const box = document.querySelector('.stack>.screen:last-child [data-wlist]') || null; const list = box || (el.closest('.screen') && el.closest('.screen').querySelector('[data-wlist]')); if (list) list.insertAdjacentHTML('beforeend', WD_MORE.map(wdRow).join('')); el.remove(); });
    },
  });

  /* ======================= withdraw-apply · 提现 (owner #5: amounts + counterpart WeChat, no money moves) ======================= */
  const WX = 'chein-kefu';
  const wdCs = () => `<h4>${T('添加客服微信', 'Add support on WeChat')}</h4><div class="tb2-wxs">
      <span class="c7-qr-wrap">${P.c7.qr('wechat-' + WX, { size: 168, label: T('客服微信二维码', 'Support WeChat QR') })}</span>
      <b>${T('城瘾客服', 'Chein support')}</b><span>${T('微信号', 'WeChat ID')} ${WX}</span></div>
    ${R.list([{ icon: 'tb-copy', title: T('复制微信号', 'Copy WeChat ID'), on: { tb: 'copy', text: WX, label: T('已复制微信号', 'WeChat ID copied') }, chev: false }, { icon: 'bubble', title: T('在 App 内留言', 'Message in the app'), on: { push: 'channel-chat', params: { name: '城瘾客服' } } }])}<div class="r2-pad"></div>`;
  rebuild('withdraw-apply', {
    nav: () => ({ title: T('提现', 'Withdraw'), right: [{ icon: 'clock', label: T('提现记录', 'Withdrawals'), on: { push: 'withdraw-history' } }] }),
    sheets: { 'wd-cs': wdCs },
    render: ({ state }) => {
      if (state === 'signed-out') return R.signedOut();
      if (state === 'loading') return R.skeleton('detail');
      if (state === 'error') return R.error({ title: T('收益没有加载出来', 'Couldn’t load earnings') });
      if (state === 'empty') return big('¥0.00', T('可提现', 'Available')) + R.empty({ icon: 'tb-wallet', title: T('暂无可提现收益', 'Nothing to withdraw yet'), sub: T('活动结束 7 天后可提现', 'Available 7 days after an event') });
      return `${big('¥320.00', T('可提现', 'Available'))}
        <div class="tb2-stats">${R.stats([{ v: '¥128.50', l: T('待结算', 'Settling') }, { v: '¥1,688', l: T('累计收益', 'Total earned') }], { cols: 2 })}</div>
        ${R.sec(T('提现方式', 'How to withdraw'))}
        ${R.list([{ icon: 'ta-wechat', tint: '#30D158', title: T('城瘾客服', 'Chein support'), sub: `${T('微信号', 'WeChat ID')} ${WX}`, value: `<span class="tb2-link">${T('复制', 'Copy')}</span>`, on: { tb: 'copy', text: WX, label: T('已复制微信号', 'WeChat ID copied') }, chev: false }])}
        <div class="tb2-tl tb2-gap">${P.c7.timeline([
          { st: 'todo', t: T('添加客服微信', 'Add support on WeChat') },
          { st: 'todo', t: T('核对金额与实名', 'Confirm amount and name') },
          { st: 'todo', t: T('客服转账到你的微信', 'Support pays you on WeChat'), sub: T('App 内不发生转账', 'No money moves in the app') },
        ], { numbers: true })}</div>
        ${R.note(T('待结算：活动结束后 7 天内为售后期，收益暂不可提现。\n可提现：售后期结束自动转入。\n提现中：客服核对后线下转账，通常 1–3 个工作日。\n未成功时金额全部退回可提现余额。', 'Settling: the 7 days after an event are the after-sales window.\nAvailable: moves over automatically after that.\nProcessing: support pays you after checking, usually within 1–3 business days.\nIf it fails, the full amount returns to your balance.'), T('资金阶段', 'Money stages'))}
        ${R.cta(R.btn(T('联系客服提现', 'Withdraw via support'), { sheet: 'wd-cs' }))}`;
    },
    bind: (root, ctx) => { if (ctx.state === 'cs') setTimeout(() => { if (B.alive(root)) P.openSheet('wd-cs'); }, 350); },
  });

  /* ======================= published-coupons · 发布的优惠券 (S; merchant states light via the kit) ======================= */
  const PC = { id: 'c1', stopped: false };
  const PCB = [
    { id: 'c1', name: '到店立减10元', type: '满减券', status: 'on', desc: '满 50 元可用', start: '12月1日 00:00', end: '12月31日 23:59', got: 18, total: 50, code: 'CY-BATCH-8816', stop: true },
    { id: 'c2', name: '外滩夜行咖啡券', type: '兑换券', status: 'end', desc: '', start: '11月1日 00:00', end: '11月30日 23:59', got: 40, total: 40, code: '', stop: false },
    { id: 'c3', name: '新客立减', type: '满减券', status: 'void', desc: '平台已手动失效', start: '10月1日 00:00', end: '12月1日 23:59', got: 6, total: 20, code: 'CY-BATCH-7702', stop: false },
  ];
  const PCS = { on: [T('发放中', 'Live'), C.live], end: [T('已结束', 'Ended'), C.idle], void: [T('已失效', 'Void'), C.bad], stopped: [T('已停发', 'Stopped'), C.bad] };
  const pcList = () => PCB.map((c) => (PC.stopped && c.id === 'c1' ? Object.assign({}, c, { status: 'stopped', stop: false }) : c));
  const pcCur = () => pcList().find((c) => c.id === PC.id) || pcList()[0];
  rebuild('published-coupons', {
    nav: () => ({ title: T('发布的优惠券', 'Published coupons') }),
    sheets: {
      detail: () => {
        const c = pcCur(); const s = PCS[c.status];
        const stopDlg = { title: T(`停发「${c.name}」？`, `Stop “${c.name}”?`), msg: T('没领的人不能再领，已领的券照常可用。不可恢复。', 'No one new can claim it; claimed coupons still work. Can’t be undone.'), ok: T('停发', 'Stop'), danger: true, cancel: T('取消', 'Cancel'), then: { state: 'stopped', toast: T('已停发', 'Stopped') } };
        return `<h4>${esc(c.name)}</h4><div class="tb2-pcs">${R.dot(s[1], s[0])}<span>${esc(c.type)}</span></div>
          <div class="tb2-stats">${R.stats([{ v: String(c.got), l: T('已领取', 'Claimed') }, { v: String(Math.max(c.total - c.got, 0)), l: T('剩余', 'Left') }], { cols: 2 })}</div>
          <div class="tb2-barw">${R.bar(c.got, c.total)}</div>
          ${R.kv([[T('说明', 'Details'), esc(c.desc || T('未填写', 'None'))], [T('开始', 'Starts'), esc(c.start)], [T('结束', 'Ends'), esc(c.end)], c.code ? [T('批次券码', 'Batch code'), `<span class="tb2-mono">${esc(c.code)}</span>`, { tb: 'copy', text: c.code, label: T('已复制', 'Copied') }] : null])}
          ${c.stop ? `<div class="r2-list tb2-gap"><button type="button" class="r2-row tap tb2-danger"${at({ dialog: stopDlg })}><span class="r2-rt"><b>${T('停发这张券', 'Stop this coupon')}</b></span></button></div>${foot(T('停发后已领的券仍可用', 'Claimed coupons still work'))}` : ''}<div class="r2-pad"></div>`;
      },
    },
    render: ({ state }) => {
      if (state === 'loading') return R.skeleton('list');
      if (state === 'signed-out') return R.signedOut();
      if (state === 'denied') return noPerm(T('当前身份不能查看发布的券', 'This account can’t see published coupons')).replace(/data-back=''/, `data-push='coupon-wallet'`).replace(T('返回', 'Go back'), T('我的优惠券', 'My coupons'));
      if (state === 'denied-merchant') return R.empty({ icon: 'lock', title: T('当前身份不能查看', 'No access with this account'), sub: T('用商家账号登录后查看', 'Sign in with the shop account'), action: [T('切换账号', 'Switch account'), { push: 'login' }] });
      if (state === 'error') return R.error({ title: T('优惠券没有加载出来', 'Couldn’t load coupons') });
      if (state === 'bad-response') return R.error({ icon: 'warn', title: T('服务返回异常', 'Something went wrong'), sub: T('稍后再试', 'Try again later') });
      if (state === 'empty') return R.empty({ seal: '券', title: T('还没有发布优惠券', 'No coupons published'), sub: T('在小程序商家后台发布', 'Publish from the mini-program') });
      if (state === 'stopped') PC.stopped = true;
      const top = state === 'stop-failed' ? banner(T('停发没有成功，稍后再试', 'Couldn’t stop it — try again later'))
        : state === 'stop-unknown' ? banner(T('停发结果待确认，已刷新列表', 'Stop result pending — list refreshed')) : '';
      const sum = state === 'merchant' ? `<div class="tb2-stats">${R.stats([{ v: '86', l: T('累计领取', 'Claimed') }, { v: '41', l: T('累计核销', 'Redeemed') }, { v: '48%', l: T('核销率', 'Redeem rate'), raw: true }], { cols: 3 })}</div>` : '';
      const rows = pcList().map((c) => { const s = PCS[c.status]; return R.row({ icon: 'gift', tint: c.status === 'on' ? 'var(--r2-accent)' : 'var(--r2-ink3)', title: esc(c.name), sub: esc(`${c.type} · ${T('已领', 'claimed')} ${c.got}/${c.total}`), value: vcol(null, R.dot(s[1], s[0])), on: { sheet: 'detail' } }).replace('class="r2-row', `data-pc="${c.id}" class="r2-row`); });
      return `${top}${sum}${mh(T('全部批次', 'All batches'))}${R.list(rows)}${pad}`;
    },
    bind: (root, ctx) => {
      if (ctx.state === 'stopped') PC.stopped = true;
      root.addEventListener('pointerdown', (e) => { const el = e.target.closest && e.target.closest('[data-pc]'); if (el) PC.id = el.dataset.pc; });
      root.addEventListener('click', (e) => { const el = e.target.closest && e.target.closest('[data-pc]'); if (el) PC.id = el.dataset.pc; }, true);
      if (ctx.state === 'detail') setTimeout(() => { if (root.isConnected) P.openSheet('detail'); }, 380);
    },
  });

  /* ======================= invoices ======================= */
  const ttl = (id) => B.titles.find((t) => t.id === id) || B.titles[0];
  const IVS = { ing: [T('开具中', 'Issuing'), C.warn], paused: [T('退款核对中', 'On hold'), C.warn], issued: [T('已开具', 'Issued'), C.ok], rejected: [T('已驳回', 'Rejected'), C.bad], cancelled: [T('已撤回', 'Withdrawn'), C.idle] };
  const IV_TABS = [null, ['ing', 'paused'], ['issued'], ['rejected'], ['cancelled']];
  const IVL = { seg: 0 };
  const recovery = (title, sub, label, then) => `<div class="r2-list tb2-rec"><div class="r2-row"><span class="r2-lead ic" style="--t:${C.warn}">${I('warn', 20)}</span><span class="r2-rt"><b>${esc(title)}</b><span>${esc(sub)}</span></span>${retry(label, then)}</div></div>`;
  const ivRow = (inv) => {
    const t = ttl(inv.title); const s = IVS[inv.key] || IVS.ing;
    return R.row({ icon: 'tb-doc', tint: t.type === 'COMPANY' ? 'var(--r2-gold)' : 'var(--r2-jade)', title: esc(t.name), sub: esc(`${t.type === 'COMPANY' ? T('单位', 'Company') : T('个人', 'Personal')} · ${inv.created}`), value: vcol(B.money0(inv.total), R.dot(s[1], s[0])), on: { push: 'invoice-detail', params: { id: inv.id } } }).replace('class="r2-row', `data-iv="${inv.id}" data-key="${inv.key}" class="r2-row`);
  };
  const ivCta = R.cta(R.btn(T('申请开票', 'Request invoice'), { push: 'invoice-apply' }));

  /* invoice-list · 我的发票 (S) */
  rebuild('invoice-list', {
    nav: () => ({ title: T('我的发票', 'Invoices'), right: [{ text: T('抬头', 'Titles'), label: T('发票抬头', 'Invoice titles'), on: { push: 'invoice-titles' } }] }),
    render: ({ state }) => {
      if (state === 'signed-out') return R.signedOut();
      if (state === 'unavailable') return R.empty({ icon: 'lock', title: T('发票功能暂未开放', 'Invoices aren’t available yet') });
      const seg = P.ui.seg([T('全部', 'All'), T('处理中', 'Open'), T('已开具', 'Issued'), T('已驳回', 'Rejected'), T('已撤回', 'Withdrawn')], state === 'filter-empty' ? 1 : state === 'normal' ? IVL.seg : 0);
      if (state === 'loading') return seg + '<div class="r2-pad"></div>' + R.skeleton('list');
      if (state === 'error') return seg + R.error({ title: T('发票记录没有加载出来', 'Couldn’t load invoices') });
      if (state === 'empty') return R.empty({ icon: 'tb-doc', title: T('还没有发票', 'No invoices yet'), sub: T('已付款的订单可以申请', 'Request one for a paid order') }) + ivCta;
      if (state === 'filter-empty') return seg + R.empty({ icon: 'tray', title: T('没有处理中的发票', 'No open invoices') }) + ivCta;
      const rec = state === 'unknown' ? recovery(T('上次申请结果未确认', 'Last request unconfirmed'), T('确认前请勿重复提交', 'Don’t submit again yet'), T('查询', 'Check'))
        : state === 'notfound' ? recovery(T('暂未查到这次申请', 'Request not found yet'), T('稍后再查或联系客服', 'Check later or contact support'), T('再查', 'Check again')) : '';
      return `${seg}${rec}<div class="r2-pad"></div><div data-ivlist>${R.list(B.invoices.map(ivRow))}</div><div data-ivempty hidden>${R.empty({ icon: 'tray', title: T('这里没有发票', 'Nothing here') })}</div>${ivCta}`;
    },
    bind: (root, ctx) => {
      const seg = root.querySelector('[data-seg]'); const rows = root.querySelectorAll('[data-iv]');
      if (!seg || !rows.length) return;
      const apply = (i) => {
        if (ctx.state === 'normal') IVL.seg = i;
        const keys = IV_TABS[i]; let n = 0;
        rows.forEach((r) => { const on = !keys || keys.indexOf(r.dataset.key) >= 0; r.hidden = !on; if (on) n++; });
        const l = root.querySelector('[data-ivlist]'); if (l) l.hidden = !n;
        const em = root.querySelector('[data-ivempty]'); if (em) em.hidden = n > 0;
      };
      seg.querySelectorAll('button').forEach((b) => b.addEventListener('click', () => apply(Number(b.dataset.p))));
      apply(ctx.state === 'normal' ? IVL.seg : 0);
    },
  });

  /* invoice-apply · 申请开票 (S form: kobra Form → inset-grouped rows, multi-select, footer validation) */
  const GROUPS = [
    { id: 'g1', name: '外滩夜行俱乐部', rows: [{ id: 'o1', name: '外滩夜行 · 成人票', amount: 126 }] },
    { id: 'g2', name: '城瘾官方', rows: [{ id: 'o5', name: '中年的一天 · 成人票', amount: 39 }, { id: 'o3x', name: '街头寻味猎人 · 单人票', amount: 39 }, { id: 'o10', name: '城市相机 · 胶片包', amount: 25 }] },
    { id: 'g3', name: '', blocked: true, rows: [{ id: 'o4', name: '高温末日逃生 · 成人票', amount: 59 }] },
  ];
  const AP = { title: 'h1', sel: {}, issuer: null };
  const apTotals = () => { let n = 0; let t = 0; GROUPS.forEach((g) => g.rows.forEach((r) => { if (AP.sel[r.id]) { n++; t += r.amount; } })); return { n, t }; };
  const apBack = () => { P.nav.pop(); setTimeout(() => { const top = B.top(); if (!top || top.dataset.page !== 'invoice-list') P.nav.push('invoice-list'); }, 40); };
  rebuild('invoice-apply', {
    large: false,
    nav: () => ({ title: T('申请开票', 'Request invoice') }),
    sheets: {
      pick: () => `<h4>${T('发票抬头', 'Invoice title')}</h4>${B.titles.length ? `<div class="r2-list" role="radiogroup">${B.titles.map((t) => `<button type="button" class="r2-row tap tb2-pick${AP.title === t.id ? ' on' : ''}" data-tb="tb2-aptitle" data-id="${t.id}" role="radio" aria-checked="${AP.title === t.id}"><span class="r2-rt"><b>${esc(t.name)}</b><span>${esc(B.titleLine(t))}</span></span>${I('check', 18)}</button>`).join('')}</div>` : R.empty({ icon: 'tb-doc', title: T('还没有发票抬头', 'No titles yet') })}
        ${R.list([{ icon: 'pencil', title: T('管理发票抬头', 'Manage titles'), on: { push: 'invoice-titles' } }], { cls: 'tb2-gap' })}<div class="r2-pad"></div>`,
    },
    render: ({ state, params }) => {
      if (state === 'signed-out') return R.signedOut();
      if (state === 'unavailable') return R.empty({ icon: 'lock', title: T('发票功能暂未开放', 'Invoices aren’t available yet') });
      if (state === 'loading') return R.skeleton('list');
      if (state === 'error') return R.error({ title: T('开票信息没有加载出来', 'Couldn’t load invoice details') });
      if (params && params.order && !Object.keys(AP.sel).length) { AP.sel[params.order === 'o1' ? 'o1' : params.order] = true; AP.issuer = 'g1'; }
      const t = state === 'no-title' ? null : ttl(AP.title);
      const titleBlock = R.sec(T('抬头', 'Title')) + (t
        ? R.list([{ icon: 'tb-doc', tint: t.type === 'COMPANY' ? 'var(--r2-gold)' : 'var(--r2-jade)', title: esc(t.name), sub: esc(B.titleLine(t)), on: { sheet: 'pick' } }])
        : R.list([{ icon: 'plus', title: T('新增发票抬头', 'Add a title'), on: { push: 'invoice-title-edit' } }]) + foot(T('先添加一个抬头', 'Add a title first'), { err: true }));
      const chosen = Object.keys(AP.sel).some((k) => AP.sel[k]);
      const groups = state === 'empty' ? R.sec(T('订单', 'Orders')) + R.empty({ icon: 'tray', title: T('暂无可开票订单', 'No orders to invoice') }) : GROUPS.map((g) => {
        const all = !g.blocked && (!chosen || AP.issuer === g.id);
        return R.sec(g.blocked ? T('暂不可申请', 'Not available') : g.name, all ? `<button type="button" data-tb="tb2-apall" data-g="${g.id}">${T('全选', 'Select all')}</button>` : '')
          + `<div class="r2-list${g.blocked ? ' tb2-blocked' : ''}">${g.rows.map((r) => `<button type="button" class="r2-row tap tb2-sel${AP.sel[r.id] ? ' on' : ''}" data-tb="tb2-aprow" data-id="${r.id}" data-g="${g.id}" role="checkbox" aria-checked="${!!AP.sel[r.id]}"><span class="tb2-box">${I('check', 14)}</span><span class="r2-rt"><b>${esc(r.name)}</b></span><span class="r2-val"><b>${B.money0(r.amount)}</b></span></button>`).join('')}</div>`
          + (g.blocked ? foot(T('开票单位开通后可申请', 'Opens once the issuer is set up')) : '');
      }).join('');
      const tot = apTotals();
      const lock = state === 'max' || state === 'failed' || state === 'unknown';
      const err = state === 'max' ? [T('一次最多合并 50 笔订单', 'Up to 50 orders per request'), T('重新选择', 'Reselect'), 'tb2-apreset']
        : state === 'failed' ? [T('订单有变化，申请未提交', 'Orders changed — not submitted'), T('重新选择', 'Reselect'), 'tb2-apreset']
          : state === 'unknown' ? [T('申请结果未确认，请勿重复提交', 'Result unconfirmed — don’t resubmit'), T('查询结果', 'Check'), 'tb2-apquery'] : null;
      const sum = state === 'empty' ? '' : R.sec(T('开票金额', 'Amount')) + R.kv([[T('已选订单', 'Orders'), `<span data-apn>${tot.n}</span>`], [T('合计', 'Total'), `<span class="tb2-strong" data-apt>${B.money0(tot.t)}</span>`]])
        + foot(T('同一开票单位的订单可合并', 'Orders from one issuer can be combined'));
      const busy = state === 'submitting';
      const top = err ? banner(err[0], `<button type="button" class="tb2-link" data-tb="${err[2]}">${esc(err[1])}</button>`) : '';
      return `${top}${titleBlock}${groups}${sum}${R.cta(busy ? `<button class="r2-btn primary" disabled>${T('提交中…', 'Submitting…')}</button>` : `<button class="r2-btn primary" data-tb="tb2-apsubmit"${lock || !t || !tot.n ? ' disabled' : ''}>${T('提交申请', 'Submit')}</button>`)}`;
    },
    bind: (root, ctx) => {
      if (ctx.state === 'submitting') { setTimeout(() => { if (B.alive(root)) { P.toast(T('已提交开票申请', 'Invoice requested')); apBack(); } }, 1800); return; }
      const sync = () => {
        const x = apTotals(); const chosen = x.n > 0;
        const a = root.querySelector('[data-apn]'); if (a) a.textContent = x.n;
        const b = root.querySelector('[data-apt]'); if (b) b.textContent = B.money0(x.t);
        root.querySelectorAll('[data-tb="tb2-apall"]').forEach((btn) => { btn.hidden = chosen && AP.issuer !== btn.dataset.g; });
        root.querySelectorAll('[data-tb="tb2-aprow"]').forEach((r) => { const on = !!AP.sel[r.dataset.id]; r.classList.toggle('on', on); r.setAttribute('aria-checked', String(on)); });
        const btn = root.querySelector('[data-tb="tb2-apsubmit"]');
        if (btn) btn.disabled = !x.n || ctx.state === 'no-title' || ['max', 'failed', 'unknown'].indexOf(ctx.state) >= 0;
      };
      B.act('tb2-aprow', (el) => {
        const g = el.dataset.g;
        if (g === 'g3') { P.toast(T('开票单位开通后可申请', 'Opens once the issuer is set up')); return; }
        const any = Object.keys(AP.sel).some((k) => AP.sel[k]);
        if (AP.issuer && AP.issuer !== g && any) { P.toast(T('不同开票单位需分开申请', 'Different issuers need separate requests')); return; }
        AP.sel[el.dataset.id] = !AP.sel[el.dataset.id]; AP.issuer = Object.keys(AP.sel).some((k) => AP.sel[k]) ? g : null; sync();
      });
      B.act('tb2-apall', (el) => {
        const g = GROUPS.find((x) => x.id === el.dataset.g); if (!g || g.blocked) return;
        const allOn = g.rows.every((r) => AP.sel[r.id]);
        g.rows.forEach((r) => { AP.sel[r.id] = !allOn; }); AP.issuer = allOn ? null : g.id; sync();
      });
      B.act('tb2-aptitle', (el) => { AP.title = el.dataset.id; P.closeOverlays(); P.nav.setState(ctx.state === 'no-title' ? 'normal' : ctx.state); });
      B.act('tb2-apreset', () => { AP.sel = {}; AP.issuer = null; P.nav.setState('normal'); });
      B.act('tb2-apquery', () => apBack());
      B.act('tb2-apsubmit', () => { if (!apTotals().n || ctx.state === 'no-title') return; P.nav.setState('submitting'); });
      sync();
    },
  });

  /* invoice-detail · 发票详情 (S) */
  const ID_KEY = { issued: 'issued', rejected: 'rejected', paused: 'paused', cancelled: 'cancelled' };
  rebuild('invoice-detail', {
    large: false,
    nav: () => ({ title: T('发票详情', 'Invoice') }),
    render: ({ state, params }) => {
      if (state === 'missing-param') return R.empty({ icon: 'info', title: T('链接已失效', 'This link has expired'), action: [T('我的发票', 'Invoices'), { back: '' }] });
      if (state === 'signed-out') return R.signedOut();
      if (state === 'unavailable') return R.empty({ icon: 'lock', title: T('发票功能暂未开放', 'Invoices aren’t available yet') });
      if (state === 'loading') return R.skeleton('detail');
      if (state === 'error') return R.error({ title: T('发票申请没有加载出来', 'Couldn’t load this invoice') });
      const base = B.invoices.find((x) => x.id === (params && params.id)) || B.invoices[0];
      const key = ID_KEY[state] || base.key;
      const inv = Object.assign({}, base, key === 'issued' && !base.invoiceNo ? { invoiceNo: '26312000000041183572', issued: '12月11日 10:22' } : {}, key === 'rejected' && !base.reason ? { reason: '抬头名称与付款人信息不一致，请核对后重新申请' } : {});
      const t = ttl(inv.title);
      const pend = state === 'cancel-pending';
      const s = pend ? [T('撤回待确认', 'Withdrawal pending'), C.warn] : IVS[key];
      const line = pend ? T('撤回结果还没确认', 'Waiting for confirmation') : { ing: T('开票单位处理中', 'The issuer is preparing it'), paused: T('订单退款中，开票暂停', 'Paused while a refund runs'), issued: T('已发送到你的邮箱', 'Sent to your email'), rejected: T('请核对后重新申请', 'Check and request again'), cancelled: T('订单可重新申请开票', 'You can request again') }[key];
      const steps = [{ st: 'done', t: T('提交申请', 'Requested'), meta: inv.created }];
      if (key === 'cancelled' || pend) steps.push({ st: pend ? 'run' : 'done', t: T('撤回申请', 'Withdrawn') });
      else if (key === 'rejected') steps.push({ st: 'fail', t: T('已驳回', 'Rejected'), meta: '11月27日 10:30' });
      else if (key === 'paused') steps.push({ st: 'warn', t: T('退款核对中', 'On hold for a refund') }, { st: 'todo', t: T('开具发票', 'Issued') });
      else if (key === 'issued') steps.push({ st: 'done', t: T('开具发票', 'Issued'), meta: inv.issued });
      else steps.push({ st: 'run', t: T('开具中', 'Issuing') }, { st: 'todo', t: T('开具发票', 'Issued') });
      const submitted = key === 'ing' && base.status === 'SUBMITTED' && !pend;
      const withdraw = { title: T('撤回发票申请？', 'Withdraw this request?'), msg: T('撤回后，订单可重新申请开票。', 'You can request an invoice for these orders again.'), ok: T('撤回', 'Withdraw'), danger: true, cancel: T('取消', 'Cancel'), then: { tb: 'iv-withdraw', id: inv.id } };
      return `${pend ? banner(T('撤回结果未确认', 'Withdrawal not confirmed'), retry(T('刷新', 'Refresh'), { state: 'cancelled' })) : ''}
        ${big(B.money0(inv.total), T('开票金额', 'Invoice amount'))}
        <div class="tb2-ost">${R.dot(s[1], s[0])}<span>${esc(line || '')}</span></div>
        ${R.sec(T('进度', 'Progress'))}<div class="tb2-tl">${P.c7.timeline(steps)}</div>
        ${R.sec(T('发票', 'Invoice'))}${R.kv([key === 'rejected' && !pend && inv.reason ? [T('驳回原因', 'Reason'), esc(inv.reason)] : null, [T('抬头', 'Title'), esc(t.name)], [T('类型', 'Type'), t.type === 'COMPANY' ? T('单位', 'Company') : T('个人', 'Personal')], t.masked ? [T('税号', 'Tax ID'), `<span class="tb2-mono">${esc(t.masked)}</span>`] : null, orgRow(inv.issuer, T('开票单位', 'Issuer')), key === 'issued' ? [T('发票号', 'Invoice no.'), `<span class="tb2-mono">${esc(inv.invoiceNo)}</span>`, { tb: 'copy', text: inv.invoiceNo, label: T('已复制发票号', 'Invoice number copied') }] : null])}
        ${R.sec(T('订单', 'Orders'), `${inv.orders.length}`)}${R.kv(inv.orders.map((o) => [o.t, B.money0(o.a)]))}
        ${submitted ? `<div class="r2-list tb2-gap"><button type="button" class="r2-row tap tb2-danger"${at({ dialog: withdraw })}><span class="r2-rt"><b>${T('撤回申请', 'Withdraw request')}</b></span></button></div>` : ''}
        ${R.list([{ icon: 'bubble', title: T('联系客服', 'Contact support'), on: csAction }], { cls: 'tb2-gap' })}
        ${key === 'rejected' && !pend ? R.cta(R.btn(T('重新申请', 'Request again'), { push: 'invoice-apply' })) : pad + pad}`;
    },
    bind: (root, ctx) => { root.__tbState = ctx.state; },
  });

  /* invoice-titles · 发票抬头 (S) */
  B.act('tb2-ttdel', (el, d) => { const i = B.titles.findIndex((t) => t.id === d.id); if (i >= 0) B.titles.splice(i, 1); P.toast(T('已删除', 'Deleted')); setTimeout(() => { const top = B.top(); if (top && top.dataset.page === 'invoice-title-edit') P.nav.pop(); setTimeout(() => { const t2 = B.top(); if (t2 && t2.dataset.page === 'invoice-titles') P.nav.setState('normal'); }, 450); }, 60); });
  rebuild('invoice-titles', {
    nav: () => ({ title: T('发票抬头', 'Invoice titles') }),
    render: ({ state }) => {
      if (state === 'signed-out') return R.signedOut();
      if (state === 'unavailable') return R.empty({ icon: 'lock', title: T('发票功能暂未开放', 'Invoices aren’t available yet') });
      if (state === 'loading') return R.skeleton('list');
      if (state === 'error') return R.error({ title: T('发票抬头没有加载出来', 'Couldn’t load titles') });
      const lock = state === 'unknown';
      const add = R.cta(`<button class="r2-btn primary"${lock ? ' disabled' : ''} data-push="invoice-title-edit">${I('plus', 18)}${T('新增抬头', 'Add title')}</button>`);
      if (state === 'empty' || !B.titles.length) return R.empty({ icon: 'tb-doc', title: T('还没有发票抬头', 'No invoice titles'), sub: T('单位或个人都可以', 'Company or personal') }) + add;
      const rec = lock ? recovery(T('上次保存结果未确认', 'Last save unconfirmed'), T('确认前请勿修改', 'Don’t edit yet'), T('查询', 'Check')) : '';
      const rows = B.titles.map((t) => R.row({ icon: 'tb-doc', tint: t.type === 'COMPANY' ? 'var(--r2-gold)' : 'var(--r2-jade)', title: esc(t.name), sub: esc([t.type === 'COMPANY' ? T('单位', 'Company') : T('个人', 'Personal'), t.masked].filter(Boolean).join(' · ')), value: t.def ? `<span class="tb2-tag">${T('默认', 'Default')}</span>` : null, on: lock ? null : { push: 'invoice-title-edit', params: { id: t.id }, pstate: 'edit' } }));
      return `${rec}<div class="r2-pad"></div>${R.list(rows)}${foot(T('轻点编辑或删除', 'Tap to edit or delete'))}${add}`;
    },
    bind: null,
  });

  /* invoice-title-edit · 新增 / 编辑抬头 (S form: label + field rows, footer validation, no bordered inputs) */
  const TE = {};
  const teBack = () => { P.nav.pop(); setTimeout(() => { const top = B.top(); if (top && top.dataset.page === 'invoice-titles') P.nav.setState('normal'); else P.nav.push('invoice-titles'); }, 450); };
  rebuild('invoice-title-edit', {
    large: false,
    nav: ({ state, params }) => ({ title: state === 'edit' || (params && params.id && state !== 'normal') ? T('编辑抬头', 'Edit title') : T('新增抬头', 'New title') }),
    render: ({ state, params }) => {
      if (state === 'signed-out') return R.signedOut();
      if (state === 'unavailable') return R.empty({ icon: 'lock', title: T('发票功能暂未开放', 'Invoices aren’t available yet') });
      if (state === 'loading') return R.skeleton('list');
      if (state === 'error') return R.error({ title: T('发票抬头没有加载出来', 'Couldn’t load this title') });
      const editing = state === 'edit' || !!(params && params.id && state !== 'normal');
      const src = editing ? ttl((params && params.id) || 'h1') : null;
      const key = (editing ? 'e' : 'n') + ((params && params.id) || '');
      if (TE.key !== key) { TE.key = key; TE.id = src ? src.id : ''; TE.type = src ? src.type : 'COMPANY'; TE.name = src ? src.name : ''; TE.tax = ''; TE.def = src ? !!src.def : !B.titles.length; }
      const lock = state === 'submitting' || state === 'unknown';
      const co = TE.type === 'COMPANY';
      const ferr = state === 'failed' ? T('请重新填写完整税号，不能使用掩码', 'Enter the full tax ID, not the masked one') : '';
      return `<div class="tb2-form">
        ${R.sec(T('类型', 'Type'))}${P.ui.seg([T('单位', 'Company'), T('个人', 'Personal')], co ? 0 : 1)}
        ${R.sec(T('抬头', 'Title'))}<div class="r2-list r2-kv">
          <label class="r2-kvr tb2-in"><span>${T('名称', 'Name')}</span><input data-te="name" type="text" maxlength="100" placeholder="${co ? T('与营业执照一致', 'As on the business licence') : T('个人姓名', 'Your name')}" value="${esc(TE.name)}"${lock ? ' disabled' : ''}></label>
          <label class="r2-kvr tb2-in" data-taxf${co ? '' : ' hidden'}><span>${T('税号', 'Tax ID')}</span><input data-te="tax" type="text" maxlength="20" autocapitalize="characters" placeholder="${editing ? T('重新填写完整税号', 'Re-enter the full ID') : T('15–20 位', '15–20 characters')}" value="${esc(TE.tax)}"${lock ? ' disabled' : ''}></label>
        </div>${foot(ferr || (co ? (editing ? T('已保存的税号不显示', 'Saved tax IDs stay hidden') : T('统一社会信用代码', 'Unified social credit code')) : ''), { err: !!ferr, attr: ' data-tefoot' })}
        <div class="r2-list tb2-gap"><div class="r2-row"><span class="r2-rt"><b>${T('设为默认', 'Use as default')}</b></span><button type="button" class="toggle tb2-tg${TE.def ? ' on' : ''}" data-tb="tb2-tedef" aria-label="${T('设为默认', 'Use as default')}" aria-pressed="${TE.def}"${lock ? ' disabled' : ''}></button></div></div>
        ${state === 'unknown' ? recovery(T('保存结果未确认', 'Save unconfirmed'), T('确认前请勿重复保存', 'Don’t save again yet'), T('查询', 'Check')) : ''}
        ${editing && !lock ? `<div class="r2-list tb2-gap"><button type="button" class="r2-row tap tb2-danger"${at({ dialog: { title: T('删除这个抬头？', 'Delete this title?'), msg: T('已提交的申请不受影响。', 'Requests already sent aren’t affected.'), ok: T('删除', 'Delete'), danger: true, cancel: T('取消', 'Cancel'), then: { tb: 'tb2-ttdel', id: TE.id } } })}><span class="r2-rt"><b>${T('删除抬头', 'Delete title')}</b></span></button></div>` : ''}
        </div>${R.cta(state === 'submitting' ? `<button class="r2-btn primary" disabled>${T('保存中…', 'Saving…')}</button>` : `<button class="r2-btn primary" data-tb="tb2-tesave"${lock ? ' disabled' : ''}>${T('保存', 'Save')}</button>`)}`;
    },
    bind: (root, ctx) => {
      if (ctx.state === 'submitting') {
        setTimeout(() => {
          if (!B.alive(root)) return;
          const src = TE.id && B.titles.find((t) => t.id === TE.id);
          const masked = TE.tax ? TE.tax.slice(0, 4) + '********' + TE.tax.slice(-4) : (src && src.masked);
          if (TE.def) B.titles.forEach((t) => { t.def = false; });
          const v = { type: TE.type, name: (TE.name || '').trim(), masked: TE.type === 'COMPANY' ? masked : undefined, def: TE.def };
          if (src) Object.assign(src, v); else B.titles.push(Object.assign({ id: 'h' + Date.now() }, v));
          TE.key = null; P.toast(T('已保存', 'Saved')); teBack();
        }, 1800);
        return;
      }
      const ft = root.querySelector('[data-tefoot]');
      const err = (msg) => { if (ft) { ft.className = 'tb2-foot err'; ft.textContent = msg; } };
      root.querySelectorAll('[data-te]').forEach((inp) => inp.addEventListener('input', () => {
        if (inp.dataset.te === 'tax') { inp.value = inp.value.toUpperCase().replace(/[^0-9A-Z]/g, '').slice(0, 20); TE.tax = inp.value; } else TE.name = inp.value;
        if (ft && ft.classList.contains('err')) { ft.className = 'tb2-foot'; ft.textContent = ''; }
      }));
      root.querySelectorAll('[data-seg] button').forEach((b) => b.addEventListener('click', () => {
        if (ctx.state === 'unknown') return;
        TE.type = b.dataset.p === '0' ? 'COMPANY' : 'PERSONAL';
        if (TE.type !== 'COMPANY') TE.tax = '';
        const tax = root.querySelector('[data-taxf]'); if (tax) tax.hidden = TE.type !== 'COMPANY';
        if (ft && !ft.classList.contains('err')) ft.textContent = TE.type === 'COMPANY' ? T('统一社会信用代码', 'Unified social credit code') : '';
      }));
      B.act('tb2-tedef', (tog) => { if (tog.disabled) return; TE.def = !TE.def; tog.classList.toggle('on', TE.def); tog.setAttribute('aria-pressed', String(TE.def)); });
      B.act('tb2-tesave', () => {
        if (ctx.state === 'unknown') return;
        const n = (TE.name || '').trim();
        if (!n || n.length > 100) { err(T('请填写抬头名称', 'Enter a name')); return; }
        if (TE.type === 'COMPANY' && !/^[0-9A-Z]{15,20}$/.test(TE.tax)) { err(T('请填写完整税号（15–20 位）', 'Enter the full tax ID (15–20)')); return; }
        P.nav.setState('submitting');
      });
    },
  });

  /* ---------- styles (scoped tb2-, on top of the R2 kit) ---------- */
  const css = `
.phone:has(.stack>.screen:last-child>.r2-mark) .sheet{--r2-card:var(--elev);--r2-paper:transparent;--r2-ink:var(--ink);--r2-ink2:var(--ink2);--r2-ink3:var(--ink3);--r2-line:var(--line);--r2-accent:var(--link);--r2-btn:var(--ink);--r2-on-btn:var(--elev);--r2-seal:#B8281F;--r2-on-seal:#FFF3EA;--r2-jade:#5FC2A4;--r2-gold:#D9B54A;--r2-red:#FF6961}
.phone:has(.stack>.screen:last-child>.r2-mark[data-s=light]) .sheet{--r2-seal:#B3202C;--r2-jade:#1F6E5A;--r2-gold:#7A5E0E;--r2-red:#C4282F}
.tb2-vc{display:flex;flex-direction:column;align-items:flex-end;gap:4px;text-align:right}
.tb2-vc>b{font:600 17px var(--sys);color:var(--r2-ink);font-variant-numeric:tabular-nums}
.tb2-vc .tb2-cap{font:400 13px var(--sys);color:var(--r2-ink2)}
.tb2-mh{margin:28px 24px 8px;font:600 13px var(--sys);color:var(--r2-ink2);letter-spacing:.2px}
.screen:has(>.r2-mark) .seg+.r2-pad{height:4px}
.tb2-grp:first-child .tb2-mh{margin-top:20px}
.tb2-foot{margin:8px 24px 0;font:400 13px/1.4 var(--sys);color:var(--r2-ink3);min-height:0}
.tb2-foot:empty{display:none}
.tb2-foot.err{color:var(--r2-red)}
.tb2-foot.tb2-center{text-align:center;margin-top:16px}
.tb2-link{all:unset;cursor:pointer;color:var(--r2-accent);font:500 15px var(--sys);display:inline-flex;align-items:center;gap:4px;white-space:nowrap}
.tb2-foot .tb2-link{font-size:13px;margin-left:4px}
.tb2-banner{display:flex;align-items:center;gap:10px;margin:4px 20px 12px;padding:12px 16px;border-radius:16px;background:color-mix(in srgb,#FF9F0A 14%,var(--r2-card));font:400 15px var(--sys);color:var(--r2-ink)}
.tb2-banner>svg{color:#FF9F0A;flex:0 0 auto}.tb2-banner>span{flex:1;min-width:0}
.tb2-rec{margin-top:4px}.tb2-rec .tb2-link{font-size:15px}
.tb2-gap{margin-top:16px}
.tb2-mono{font-variant-numeric:tabular-nums;letter-spacing:.2px}
.tb2-strong{color:var(--r2-ink);font-weight:600}
.tb2-plus{color:var(--r2-jade)!important}
.tb2-tag{font:600 13px var(--sys);color:var(--r2-accent)}
.tb2-stats{margin:12px 0 6px}
.screen:is([data-page=order-list],[data-page=coupon-wallet],[data-page=invoice-list],[data-page=invoice-titles],[data-page=withdraw-history],[data-page=published-coupons],[data-page=invoice-apply]) .r2-rt>*{white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.tb2-cd .r2-btn{margin-top:6px}
.tb2-big{display:flex;flex-direction:column;gap:6px;margin:4px 20px 22px}
.tb2-big b{font:700 44px/1 var(--sysd);font-variant-numeric:tabular-nums;color:var(--r2-ink);letter-spacing:-.5px}
.tb2-big>span{font:400 15px var(--sys);color:var(--r2-ink2)}
.tb2-kick{display:block;font:600 13px var(--sys);color:var(--r2-ink2);letter-spacing:.2px}
.tb2-cap{font:400 13px var(--sys);color:var(--r2-ink2)}
.tb2-more{display:flex;margin:12px auto 0}
.tb2-end{text-align:center;margin:18px 0 0;font:400 13px var(--sys);color:var(--r2-ink3)}
/* order detail header */
.tb2-oh{display:flex;gap:16px;align-items:center;margin:4px 20px 0}
.tb2-oh-img{width:84px;height:84px;border-radius:16px;object-fit:cover;flex:0 0 auto}
.tb2-oh-t{display:flex;flex-direction:column;gap:4px;min-width:0}
.tb2-oh-t h1{margin:0;font:700 24px/1.2 var(--sysd);color:var(--r2-ink)}
.tb2-oh-t>span:last-child{font:400 15px var(--sys);color:var(--r2-ink2)}
.tb2-ost{display:flex;align-items:center;gap:10px;margin:18px 20px 22px;font:400 15px var(--sys);color:var(--r2-ink2)}
.tb2-ost .r2-dot{font-size:15px;color:var(--r2-ink);font-weight:600}
.tb2-tl{margin:0 20px}
.tb2-tl.tb2-gap{margin-top:16px}
.screen:has(>.r2-mark)>.lt+.r2-mark+.tb2-stats,.screen:has(>.r2-mark)>.r2-mark+.tb2-stats{margin-top:4px}
.screen:has(>.r2-mark) .tb2-tl .c7-tl.card{border-radius:22px}
.tb2-sealrow{display:grid;grid-template-columns:repeat(3,1fr);padding:18px 8px 14px;gap:8px}
.tb2-sealrow>div{display:flex;flex-direction:column;align-items:center;gap:10px}
.tb2-sealrow>div>span{font:400 13px var(--sys);color:var(--r2-ink2)}
/* forms */
.tb2-pick svg,.tb2-sel .tb2-box svg{opacity:0;transition:opacity .2s}
.tb2-pick svg{color:var(--r2-accent)}
.tb2-pick.on svg{opacity:1}
.tb2-pick[disabled]{opacity:.5}
.tb2-box{width:24px;height:24px;border-radius:50%;box-shadow:inset 0 0 0 1.5px var(--r2-ink3);display:grid;place-items:center;flex:0 0 auto;transition:background .2s,box-shadow .2s}
.tb2-sel.on .tb2-box{background:var(--r2-accent);box-shadow:none;color:var(--r2-on-btn)}
.tb2-sel.on .tb2-box svg{opacity:1}
.tb2-blocked{opacity:.5}
.r2-sec-r button{all:unset;cursor:pointer;color:var(--r2-accent)}
.r2-row .toggle.tb2-tg{pointer-events:auto}
.tb2-in{cursor:text}
.tb2-in>span{width:64px}
.tb2-in input{flex:1;min-width:0;border:0;background:transparent;color:var(--r2-ink);font:400 17px var(--sys);text-align:right;outline:none;padding:0}
.tb2-in input::placeholder{color:var(--r2-ink3)}
.tb2-in[hidden]{display:none!important}
.tb2-danger b{color:var(--r2-red)!important;font-weight:400!important}
.tb2-danger .r2-rt{align-items:center}
/* tickets: wallet deck (bencho Ticket face + A stamp cover), flip to the code */
.tb2-wl{padding-top:4px}
.tb2-deck{display:flex;gap:14px;overflow-x:auto;overflow-y:hidden;scroll-snap-type:x mandatory;padding:8px 51px 12px;scrollbar-width:none;perspective:1200px;-webkit-overflow-scrolling:touch}
.tb2-deck::-webkit-scrollbar{display:none}
.tb2-deck.flipped{overflow-x:hidden}
.tb2-wc{flex:0 0 300px;height:432px;scroll-snap-align:center;position:relative;transition:transform .45s cubic-bezier(.3,1.2,.5,1),opacity .3s;cursor:pointer;outline-offset:6px}
.tb2-wc:not(.c){transform:scale(.92);opacity:.5}
.tb2-deck.flipped .tb2-wc:not(.c){opacity:0;pointer-events:none}
.tb2-flip{position:absolute;inset:0;transform-style:preserve-3d;transition:transform .62s cubic-bezier(.2,.9,.25,1.08)}
.tb2-wc.flipped .tb2-flip{transform:rotateY(180deg)}
.tb2-face{position:absolute;inset:0;-webkit-backface-visibility:hidden;backface-visibility:hidden;border-radius:24px;overflow:hidden}
.tb2-front{background:var(--r2-card);display:flex;flex-direction:column;padding:18px 18px 20px;box-shadow:0 18px 40px rgba(0,0,0,.35)}
.tb2-front::before,.tb2-front::after{content:"";position:absolute;top:287px;width:22px;height:22px;border-radius:50%;background:var(--r2-paper)}
.tb2-front::before{left:-11px}.tb2-front::after{right:-11px}
.tb2-front.locked .r2-stamp{filter:grayscale(1) brightness(.7)}
.tb2-wst img{aspect-ratio:1/1!important}
.tb2-orow .r2-rt>span{white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.tb2-wst{margin:0 auto;width:100%}
.tb2-wt{display:flex;flex-direction:column;gap:6px;margin-top:16px;padding-top:16px;border-top:1.5px dashed var(--r2-line)}
.tb2-wt b{font:700 22px/1.2 var(--sysd);color:var(--r2-ink);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.tb2-wseal{position:absolute!important;right:24px;top:236px;box-shadow:0 6px 14px rgba(0,0,0,.35)}
.tb2-back{transform:rotateY(180deg);display:flex;flex-direction:column;background:var(--r2-card)}
.tb2-back .c7-tk{flex:1;border-radius:0;background:transparent!important}
.tb2-backbar{display:flex;justify-content:space-between;padding:0 22px 16px}
.tb2-backbar .tb2-link{font-size:15px}
.tb2-stub{display:flex;flex-direction:column;align-items:center;gap:10px;min-height:206px;justify-content:center}
.tb2-stub.big{min-height:250px}
.tb2-qrph{width:188px;height:188px;border-radius:18px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:10px;text-align:center;color:var(--r2-ink2)}
.tb2-qrph.lg{width:236px;height:236px}
.tb2-qrph>.r2-sk{width:100%;height:100%;border-radius:18px}
.tb2-qrph.err{background:color-mix(in srgb,var(--r2-ink) 6%,transparent);padding:16px;box-sizing:border-box}
.tb2-qrph.err b{font:600 15px var(--sys);color:var(--r2-ink)}
.tb2-qrph.err svg{color:#FF9F0A}
.tb2-sealstub{display:flex;flex-direction:column;align-items:center;gap:10px;min-height:206px;justify-content:center;text-align:center}
.tb2-sealstub b{font:600 17px var(--sys);color:var(--r2-ink);margin-top:6px}
.tb2-sealstub>span{font:400 13px var(--sys);color:var(--r2-ink2)}
.tb2-sealstub>svg{color:var(--r2-ink2)}
.tb2-wcount{text-align:center;font:500 13px var(--sys);color:var(--r2-ink3);font-variant-numeric:tabular-nums;margin:6px 0 4px}
.tb2-wl [data-team] .r2-list{margin-top:10px}
.tb2-wl .r2-cta{margin-top:14px}
.tb2-wl .r2-cta[hidden]{display:none}
.tb2-wsk{padding:16px 51px 0;display:flex;flex-direction:column;align-items:center;gap:14px}
.tb2-wsk .r2-sk{width:300px;height:432px;border-radius:24px}
.tb2-wsk span{font:400 13px var(--sys);color:var(--r2-ink2)}
/* ticket / coupon code page */
.tb2-td{margin:4px 20px 0;position:relative}
.tb2-tdst{width:60%!important;margin:0 auto -38px;position:relative;z-index:1;transform:rotate(-2deg)}
.tb2-tdst img{aspect-ratio:16/10!important}
.tb2-td .c7-tk{padding-top:30px}
.tb2-td .c7-tk:not(:has(+ *)){}
.tb2-tk.dim .c7-tk-main{opacity:.6}
.tb2-td .c7-tk-main{padding-top:24px}
.tb2-cd{display:flex;flex-direction:column;align-items:center;gap:8px;margin:14px 20px 0;font:400 13px var(--sys);color:var(--r2-ink2);font-variant-numeric:tabular-nums}
.tb2-cdbar{width:120px;height:4px}
.tb2-wxs{display:flex;flex-direction:column;align-items:center;gap:6px;padding:4px 20px 20px;text-align:center}
.tb2-wxs b{font:700 20px var(--sysd);margin-top:10px}
.tb2-wxs>span:last-child{font:400 15px var(--sys);color:var(--ink2)}
.tb2-pcs{display:flex;gap:10px;align-items:center;margin:0 20px 18px;font:400 15px var(--sys);color:var(--ink2)}
.tb2-barw{margin:16px 20px 18px}
.reduce-motion .tb2-flip{transition:opacity .2s}
`;
  if (!document.getElementById('tb2-r2-css')) { const st = document.createElement('style'); st.id = 'tb2-r2-css'; st.textContent = css; document.head.appendChild(st); }
})(window.Proto);

/* R2: ticket-detail is a real 入场码 page now (was a redirect to the wallet), so it no longer needs lane N's alias. */
(function (P) { 'use strict'; if (P.aliases && P.aliases['ticket-detail'] === 'ticket-wallet') delete P.aliases['ticket-detail']; })(window.Proto);
