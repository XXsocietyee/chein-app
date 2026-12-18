/* ticketing-a: 结算 (/pages/activity/baoming/baoming), 支付结果 (app result page after the result sheet),
   参与人信息 (/pages/address/address?mode=participant). The purchase works end to end: ticket type sheet,
   quantity stepper → live total, participants sheet, coupon picker, promo code, points, consent, payment
   sheet (busy → success / failed / pending), sold out → waitlist → offered, closed, already signed up. */
(function (P) {
  'use strict';
  const A = P.ticketingA;
  const S = A.store;
  const { ui, esc } = P;
  const I = P.icon;
  const on = A.on;
  const chev = () => I('chev', 13).replace('<svg', '<svg class="chev"');
  const MAX_PER_ORDER = 5;
  const CO = (A.co = { state: 'normal', key: '', wl: 'none', tried: false, lastTotal: null, result: 'loading' });

  function defaults(state, params) {
    A.resetStore({ aid: params.aid || 'a1', tid: params.tid || 'std' });
    CO.wl = state === 'waitlist' ? 'waiting' : state === 'offered' ? 'offered' : 'none';
    CO.tried = false;
    if (state === 'unchecked') S.consent = false;
    if (state === 'no-participant') { S.picked = []; CO.tried = true; }
    if (state === 'free') { S.aid = 'a2'; S.tid = 'free'; }
    if (['sold-out', 'waitlist', 'offered'].includes(state)) S.tid = 'stu';
    if (state === 'closed') S.tid = 'early';
    if (state === 'submit-failed' || state === 'failed') S.qty = 1;
  }
  const maxQty = () => { const t = A.ticket(); return Math.max(1, Math.min(MAX_PER_ORDER, t.left || 1)); };
  const soldOut = (state) => ['sold-out', 'waitlist', 'offered'].includes(state);

  function ctaInfo(state) {
    const q = A.quote();
    if (state === 'closed') return { text: '报名已截止', off: true, disabled: true };
    if (state === 'already') return { text: '暂不可报名', off: true, act: { toast: '你已报名这场活动' } };
    if (soldOut(state) && CO.wl !== 'offered') return { text: { none: '等待候补名额', waiting: '候补排队中', left: '已退出候补' }[CO.wl] || '等待候补名额', off: true, act: { toast: '本票种已满，可先加入候补' } };
    if (state === 'paying') return { text: '', busy: true };
    if (S.picked.length < A.need()) return { text: '请选择参与人信息', off: true, ta: 'pp-open' };
    if (!S.consent) return { text: '请先勾选信息共享同意', off: true, ta: 'consent-alert' };
    return { text: q.total > 0 ? '付款' : '确认报名', ta: 'pay' };
  }

  function participantsBlock(state) {
    const need = A.need();
    if (state === 'participant-error') return `<div class="ticketing-a-ierr err">${I('warn', 18)}<div class="tx"><b>参与人信息加载失败</b><span>网络异常，请稍后重试</span></div><button data-busy data-busy-then='{"state":"normal"}'>重试</button></div>`;
    const picked = S.picked.map((id) => A.participants.find((p) => p.id === id)).filter(Boolean);
    const list = picked.length ? `<div class="ticketing-a-plist">${picked.map((p) => `<div class="ticketing-a-pchip" data-ta="pp-open">${esc(p.name)}<span>${esc(p.phone)}</span></div>`).join('')}</div>` : '';
    const err = CO.tried && picked.length < need ? `<div class="ticketing-a-ierr err">${I('info', 18)}<div class="tx"><b>${need > 1 ? `本单需要 ${need} 位参与人，还差 ${need - picked.length} 位` : '请选择参与人信息'}</b></div><button data-ta="pp-open">去选择</button></div>` : '';
    return list + err;
  }

  function feeBlock(state) {
    const a = A.act(S.aid);
    const q = A.quote();
    const t = q.t;
    const many = a.tickets.length > 1 && CO.wl !== 'offered';
    const mq = maxQty();
    const c = A.coupons.find((x) => x.id === S.coupon);
    const usable = A.coupons.filter((x) => A.couponUsable(x, q.sub)).length;
    const rows = [];
    rows.push(`<div class="ticketing-a-row"${many ? ' data-ta="tk-sheet" aria-label="切换票种，当前 ' + esc(t.name) + '"' : ''}>${esc(t.name)}<b>${t.price ? A.money(t.price) : '免费'}${many ? chev() : ''}</b></div>`);
    rows.push(`<div class="ticketing-a-row">数量${t.seats ? `<span class="tiny faint" style="margin-right:auto;margin-left:6px">每份 ${t.seats} 人</span>` : ''}<span class="ticketing-a-stepper" role="group" aria-label="数量"><button data-ta="qty" data-ta-d="-1" aria-label="减少"${S.qty <= 1 ? ' aria-disabled="true"' : ''}>${I('ta-minus', 16)}</button><output aria-live="polite">${S.qty}</output><button data-ta="qty" data-ta-d="1" aria-label="增加"${S.qty >= mq ? ' aria-disabled="true"' : ''}>${I('plus', 16)}</button></span></div>`);
    rows.push(`<div class="ticketing-a-row">截止日期<b>${esc(t.deadline)}</b></div>`);
    if (t.price > 0) {
      rows.push(`<div class="ticketing-a-row">订单金额<b>${A.money(q.sub)}</b></div>`);
      rows.push(`<div class="ticketing-a-row" data-ta="cpn-sheet" aria-label="选择优惠券">优惠券<b>${c ? `<span class="minus">-${A.money(q.coupon)}</span>` : `<span class="off">${usable ? usable + ' 张可用' : '暂无可用'}</span>`}${chev()}</b></div>`);
      if (S.promo) rows.push(`<div class="ticketing-a-row">优惠码 ${esc(S.promo)}<b class="minus">-${A.money(q.promo)}</b></div>`);
      rows.push(`<div class="ticketing-a-row" data-ta="points" role="switch" aria-checked="${S.usePoints}">积分抵扣${S.usePoints ? `（抵扣积分${q.pointsUsed}）` : `<span class="tiny faint" style="margin-right:auto;margin-left:6px">可用 ${A.points} 积分</span>`}<b><span class="minus">-${A.money2(q.pointsMoney)}</span><span class="ticketing-a-radio${S.usePoints ? ' on' : ''}"></span></b></div>`);
    }
    rows.push(`<div class="ticketing-a-row total">总计<b class="ta-total">${A.money(q.total)}</b></div>`);
    return `<div class="ticketing-a-sec"><h3>费用明细</h3><div class="ticketing-a-rows">${rows.join('')}</div></div>`;
  }

  function waitlistBlock(state) {
    if (!soldOut(state)) return '';
    let inner;
    if (CO.wl === 'offered') inner = `<div class="st ok">名额已为你保留</div><p>请在 <b class="ta-count">15:00</b> 内完成报名；下单后以支付结果为准。</p><button class="ticketing-a-link" data-ta="wl-giveup">放弃名额</button>`;
    else if (CO.wl === 'waiting') inner = `<div class="st">候补排队中</div><p>有名额时系统会按加入顺序保留，请稍后回来刷新。你目前排在第 2 位。</p><div class="links"><button class="ticketing-a-link" data-ta="wl-refresh">刷新状态</button><button class="ticketing-a-link" data-ta="wl-leave">退出候补</button></div>`;
    else if (CO.wl === 'left') inner = `<div class="st">已退出候补</div><p>本票种仍已满，如仍需参加可重新加入候补。</p><button class="btn secondary" data-ta="wl-join">重新加入候补</button>`;
    else inner = `<div class="st">本票种已满</div><p>加入后按先到先得顺序候补；名额保留有时限。</p><button class="btn secondary" data-ta="wl-join">加入候补</button>`;
    return `<div class="ticketing-a-wl"><h3>候补状态</h3>${inner}</div>`;
  }

  function promoBlock() {
    const t = A.ticket();
    if (!(t.price > 0)) return '';
    let inner;
    if (S.promo) inner = `<div class="ticketing-a-applied"><span class="seal">${I('check', 16)}</span><div class="tx"><b>${esc(S.promo)} 已生效</b><span>立减 ¥8</span></div><button class="glass-btn" style="width:32px;height:32px" data-ta="promo-clear" aria-label="清除优惠码">${I('xmark', 14)}</button></div>`;
    else inner = `<div class="ticketing-a-row">优惠码<span class="ticketing-a-promo"><input data-ta-input="promo" value="${esc(S.promoDraft)}" placeholder="输入优惠码" maxlength="32" aria-label="输入优惠码"${S.promoBusy ? ' disabled' : ''}><button class="btn ${S.promoBusy ? 'secondary' : 'primary'} small" style="width:auto;height:32px" data-ta="promo-apply">${S.promoBusy ? '核验中…' : '使用'}</button></span></div>${S.promoErr ? `<div class="tiny" style="color:#FF6961;padding:0 16px 12px">${esc(S.promoErr)}</div>` : ''}`;
    return `<div class="ticketing-a-sec"><h3>优惠码</h3><div class="ticketing-a-rows">${inner}</div><div class="tiny faint" style="margin:6px 4px 0">可试用优惠码 CHEIN8</div></div>`;
  }

  function payBar(state) {
    const q = A.quote();
    const c = ctaInfo(state);
    const roll = CO.lastTotal !== null && CO.lastTotal !== q.total;
    CO.lastTotal = q.total;
    const err = state === 'submit-failed' ? `<div class="ticketing-a-ierr" style="margin:0">${I('info', 18)}<div class="tx"><b>这次报名还没完成</b><span>报名服务暂时不可用，请稍后重试</span></div><button data-ta="pay">重新提交</button></div>`
      : state === 'already' ? `<div class="ticketing-a-ierr" style="margin:0">${I('info', 18)}<div class="tx"><b>暂不可报名</b><span>你已有该票种报名，请从报名订单继续处理</span></div><button${on({ push: 'order-detail', params: { id: 'o1' } })}>查看订单</button></div>` : '';
    const btnAttrs = c.busy ? ' class="btn primary busy"' : c.disabled ? ' class="btn primary" disabled' : ` class="btn primary"${c.off ? ' aria-disabled="true"' : ''}${c.ta ? ` data-ta="${c.ta}"` : on(c.act || {})}`;
    return `<div class="dock-legal ticketing-a-pay">${err}
      <button class="ticketing-a-consent legal-pin" data-ta="consent" role="checkbox" aria-checked="${S.consent}"><span class="ticketing-a-radio${S.consent ? ' on' : ''}"></span>同意将姓名、手机号提供给主办方，用于报名核验</button>
      <div class="ticketing-a-payrow"><div class="ticketing-a-sum"><b class="${roll ? 'roll' : ''}">${A.money(q.total)}</b><span>合计${q.coupon + q.promo + q.pointsMoney > 0 ? ` · 已省 ${A.money(q.coupon + q.promo + q.pointsMoney)}` : ''}</span></div><button${btnAttrs}>${esc(c.text)}</button></div>${state === 'closed' ? '<div class="ticketing-a-closed">报名已截止，看看其它场次吧</div>' : ''}</div>`;
  }

  function coBody(state) {
    const a = A.act(S.aid);
    const signed = state === 'already' ? `<div class="ticketing-a-signed"${on({ push: 'participation-list' })} aria-label="你已报名这场活动，点击查看我的报名"><span>你已报名这场活动</span><b>查看我的报名</b></div>` : '';
    const closed = state === 'closed' ? ui.empty({ icon: 'clock', title: '报名已截止', detail: '这一场的报名时间已经过了' }) : '';
    return `${signed}
      <div class="ticketing-a-pt" data-ta="pp-open"><span>参与人信息<i aria-hidden="true">*</i><em class="ticketing-a-reqt">必填</em></span><span class="r">${S.picked.length}/${A.need()}${I('chev', 14)}</span></div>
      ${participantsBlock(state)}
      <div class="ticketing-a-sec"><h3>活动信息</h3><div class="ticketing-a-act"${on({ asheet: { title: a.address, items: [{ t: '在地图中打开', push: 'roam-map' }, { t: '复制地址', toast: '地址已复制' }] } })} aria-label="在地图中打开 ${esc(a.address)}"><img src="${a.img}" alt=""><div><b>${esc(a.name)}</b><span>${esc(a.dateShort)}</span><span>${I('pin', 11)} 集合点 · ${esc(a.meeting)}</span></div></div></div>
      ${closed}
      ${state === 'closed' ? '' : feeBlock(state)}
      <div class="ticketing-a-sec"><h3>包含内容</h3><div class="ticketing-a-rows"><div class="ticketing-a-row">线索卡<b>每人 1 套</b></div><div class="ticketing-a-row">终点热饮<b>每人 1 杯</b></div><div class="ticketing-a-row">入场方式<b>出示票夹入场码</b></div></div></div>
      <div class="ticketing-a-sec"><h3>退款规则</h3><div class="ticketing-a-rows"><div class="ticketing-a-row">集合前 24 小时以上<b>全额退</b></div><div class="ticketing-a-row">集合前 24 小时内<b>退 50%</b></div><div class="ticketing-a-row">开始后<b>不退</b></div></div></div>
      ${waitlistBlock(state)}
      ${state === 'closed' || soldOut(state) && CO.wl !== 'offered' ? '' : promoBlock()}
      <div style="height:16px"></div>
      ${payBar(state)}`;
  }

  A.refreshCo = () => {
    const root = A.screens('checkout');
    const box = root && root.querySelector('[data-ta-root]');
    if (box) box.innerHTML = coBody(CO.state);
  };

  /* ---------- sheets ---------- */
  function ppSheet() {
    const need = A.need();
    const rows = A.participants.length ? A.participants.map((p) => `<div class="ticketing-a-opt${S.picked.includes(p.id) ? ' on' : ''}" data-ta="pp-tick" data-ta-id="${p.id}" role="checkbox" aria-checked="${S.picked.includes(p.id)}"><div class="tx"><b>${esc(p.name)}</b><span>${esc(p.phone)}</span></div><span class="ticketing-a-radio${S.picked.includes(p.id) ? ' on' : ''}"></span></div>`).join('')
      : ui.empty({ icon: 'person', title: '还没有参与人信息', action: { label: '新增参与人信息', on: { push: 'participant-pick', params: { add: 1 } } } });
    return `<h4>选择参与人信息</h4><div class="ticketing-a-sheet"><div class="sub">本单需要 ${need} 位参与人 · 已选 ${S.picked.length}</div>${rows}
      <div class="gap8" style="display:flex;flex-direction:column;margin-top:10px"><button class="btn primary" data-ta="pp-done">完成</button><button class="btn secondary"${on({ push: 'participant-pick' })}>管理参与人信息</button></div></div>`;
  }
  const sheets = {
    participants: () => ppSheet(),
    tickets: () => {
      const a = A.act(S.aid);
      return `<h4>选择票种</h4><div class="ticketing-a-sheet">${a.tickets.map((t) => { const off = t.left <= 0 || t.passed; return `<div class="ticketing-a-opt${t.id === S.tid ? ' on' : ''}${off ? ' off' : ''}" data-ta="tk-set" data-ta-id="${t.id}" role="radio" aria-checked="${t.id === S.tid}"><div class="tx"><b>${esc(t.name)}</b><span>${t.passed ? '该场次已过' : t.left > 0 ? `${esc(t.date)} · 剩余 ${t.left} 张` : '已售罄'}</span></div><span class="amt">${t.price ? A.money(t.price) : '免费'}</span></div>`; }).join('')}</div>`;
    },
    coupons: () => {
      const q = A.quote();
      const card = (c) => {
        const ok = A.couponUsable(c, q.sub);
        const why = c.expired ? '已过期' : c.id === 'c3' && S.aid !== 'a1' ? '不适用于本活动' : q.sub < (c.min || 0) ? `未满足使用门槛（满 ${c.min} 可用）` : '';
        return `<div class="ticketing-a-cpn${ok ? '' : ' off'}" data-ta="cpn-set" data-ta-id="${c.id}" role="radio" aria-checked="${S.coupon === c.id}"><div class="v"><b>${c.rate ? c.rate * 10 + '折' : '¥' + c.off}</b><small>${c.min ? `满 ${c.min} 可用` : '无门槛'}</small></div><div class="tx"><b>${esc(c.name)}</b><span>${esc(c.scope)}</span><span class="${why ? 'why' : ''}">${why || esc(c.until)}</span></div><div class="r">${ok ? `<span class="ticketing-a-radio${S.coupon === c.id ? ' on' : ''}"></span>` : ''}</div></div>`;
      };
      const usable = A.coupons.filter((c) => A.couponUsable(c, q.sub));
      const unusable = A.coupons.filter((c) => !A.couponUsable(c, q.sub));
      return `<h4>选择优惠券</h4><div class="ticketing-a-sheet"><div class="ticketing-a-opt${S.coupon ? '' : ' on'}" data-ta="cpn-set" data-ta-id=""><div class="tx"><b>不使用优惠券</b></div><span class="ticketing-a-radio${S.coupon ? '' : ' on'}"></span></div>
        <div class="group-title" style="margin:14px 4px 8px">可用（${usable.length}）</div>${usable.map(card).join('')}
        <div class="group-title" style="margin:14px 4px 8px">不可用（${unusable.length}）</div>${unusable.map(card).join('')}
        <button class="btn secondary" style="margin-top:8px"${on({ push: 'coupon-wallet' })}>查看我的优惠券</button></div>`;
    },
    pay: () => {
      const q = A.quote();
      const a = A.act(S.aid);
      return `<h4>确认付款</h4><div class="ticketing-a-paysheet"><div class="amt">${A.money2(q.total)}</div><div class="who">${esc(a.name)} · ${esc(q.t.name)} × ${S.qty}</div>
        <div class="ticketing-a-rows" style="background:rgba(255,255,255,.06)">
          <div class="ticketing-a-row" data-ta="pay-method" data-ta-id="wx">${I('ta-wechat', 22)}<span style="flex:1;color:var(--ink)">微信支付</span><span class="ticketing-a-radio ${A.payMethod !== 'apple' ? 'on' : ''}"></span></div>
          <div class="ticketing-a-row" data-ta="pay-method" data-ta-id="apple">${I('ta-apple', 22)}<span style="flex:1;color:var(--ink)">Apple Pay</span><span class="ticketing-a-radio ${A.payMethod === 'apple' ? 'on' : ''}"></span></div></div>
        <button class="btn primary" data-ta="pay-go">确认支付 ${A.money2(q.total)}</button>
        <div class="sim"><button data-ta="pay-fail">模拟：支付失败</button><button data-ta="pay-unknown">模拟：结果待确认</button><button data-ta="pay-cancel">取消支付</button></div></div>`;
    },
    result: () => resultHtml(CO.result),
  };
  function resultHtml(kind) {
    if (kind === 'ok') return `<div class="ticketing-a-result"><span class="ticketing-a-ring ok">${I('check', 38)}</span><b>${A.quote().total > 0 ? '支付成功' : '报名成功'}</b><p>${A.quote().total > 0 ? '票已放入票夹，可随时出示入场码' : '票已放入票夹，出发前 30 分钟到集合点核验'}</p><span class="pill">订单号 CY20261211${String(1000 + S.qty)}</span></div>`;
    if (kind === 'fail') return `<div class="ticketing-a-result"><span class="ticketing-a-ring bad">${I('xmark', 34)}</span><b>这笔没有付成功</b><p>未扣款，可重试</p><button class="btn secondary small" style="margin-top:8px" data-close>知道了</button></div>`;
    return `<div class="ticketing-a-result"><span class="ticketing-a-ring spin"></span><b>确认支付结果</b><p>正在确认支付</p></div>`;
  }
  function showResult(kind) {
    CO.result = kind;
    const sh = A.sheetEl();
    if (sh.classList.contains('on')) { sh.innerHTML = '<div class="grab"></div>' + resultHtml(kind); } else P.openSheet('result');
  }

  P.page({
    id: 'checkout', title: '结算', area: '票务 · 购买', route: '/pages/activity/baoming/baoming',
    states: ['normal', 'unchecked', 'no-participant', 'participant-error', 'free', 'loading', 'error', 'submit-failed', 'paying', 'failed', 'pending', 'nonrefundable', 'sold-out', 'waitlist', 'offered', 'closed', 'already', 'gate', 'missing-param'],
    refs: { normal: 'B26-baoming-price', unchecked: 'B22-baoming-unchecked', 'submit-failed': 'B23-baoming-submitfail', loading: 'B25-baoming-skeleton' },
    nav: { title: '结算' },
    sheets,
    render: ({ state, params }) => {
      const key = state + '|' + JSON.stringify(params);
      if (!A.keep && CO.key !== key) defaults(state, params);
      CO.key = key; CO.state = state; CO.lastTotal = null;
      if (state === 'missing-param') return ui.empty({ icon: 'warn', title: '链接缺少活动信息', action: { label: '返回', on: { back: '' } } });
      if (state === 'loading') return `<div class="pad gap12"><div class="sk" style="height:120px"></div><div class="sk" style="height:16px;width:60%"></div><div class="sk" style="height:150px"></div><div class="sk" style="height:16px;width:40%"></div></div><div class="ticketing-a-pay" style="position:absolute;left:0;right:0;bottom:0"><div class="sk" style="height:20px;width:70%"></div><button class="btn primary" aria-disabled="true" aria-label="正在加载" style="background:#1C1C1E"></button></div>`;
      if (state === 'error') return ui.error({ title: '活动信息加载失败', detail: '网络异常，请检查网络后重试' });
      if (state === 'gate') return ui.empty({ icon: 'lock', title: '仅俱乐部成员可报名', detail: '入会后可报名', action: { label: '去加入俱乐部', on: { push: 'club-detail', params: { id: 'c1' } } } });
      return `<div class="ticketing-a-co" data-ta-root>${coBody(state)}</div>`;
    },
    bind: (root, ctx) => {
      if (ctx.state === 'paying') setTimeout(() => { CO.result = 'loading'; P.openSheet('result'); }, 380);
      if (ctx.state === 'failed') setTimeout(() => showResult('fail'), 380);
      if (ctx.state === 'pending') setTimeout(() => pendingDialog(), 380);
      if (ctx.state === 'offered') {
        let left = 15 * 60;
        const tick = setInterval(() => {
          const el = root.querySelector('.ta-count');
          if (!document.contains(root)) return clearInterval(tick);
          left = Math.max(0, left - 1);
          if (el) el.textContent = `${String(Math.floor(left / 60)).padStart(2, '0')}:${String(left % 60).padStart(2, '0')}`;
        }, 1000);
      }
    },
  });

  function pendingDialog() {
    P.openDialog({ title: '支付结果待确认', msg: '请勿重复支付，稍后到订单中查看结果', ok: '查看订单', cancel: '知道了', then: { push: 'order-detail', params: { id: 'o1' } } });
  }
  function goSuccess() {
    const q = A.quote();
    P.closeOverlays();
    setTimeout(() => P.nav.push('checkout-success', { aid: S.aid, tid: S.tid, qty: S.qty, total: q.total }, q.total > 0 ? 'normal' : 'free'), 260);
  }

  /* ---------- actions ---------- */
  Object.assign(A.actions, {
    qty: (el) => {
      const d = +el.dataset.taD;
      const mq = maxQty();
      const t = A.ticket();
      if (d < 0 && S.qty <= 1) return P.toast('至少 1 张');
      if (d > 0 && S.qty >= mq) return P.toast(t.left && t.left < MAX_PER_ORDER ? `仅剩 ${t.left} 张` : `每单最多 ${MAX_PER_ORDER} 张`);
      S.qty += d;
      if (S.picked.length > A.need()) S.picked = S.picked.slice(0, A.need());
      if (S.coupon && !A.couponUsable(A.coupons.find((c) => c.id === S.coupon), A.quote().sub)) { S.coupon = null; P.toast('优惠券不再满足门槛，已取消使用'); }
      A.refreshCo();
    },
    'pp-open': () => P.openSheet('participants'),
    'pp-tick': (el) => {
      const id = el.dataset.taId;
      const need = A.need();
      if (S.picked.includes(id)) S.picked = S.picked.filter((x) => x !== id);
      else if (need === 1) S.picked = [id];
      else if (S.picked.length >= need) return P.toast(`本单最多选择 ${need} 位参与人`);
      else S.picked = S.picked.concat(id);
      const sh = A.sheetEl();
      if (sh.classList.contains('on')) sh.innerHTML = '<div class="grab"></div>' + ppSheet();
      A.refreshCo();
      A.refreshPick && A.refreshPick();
    },
    'pp-done': () => {
      P.closeOverlays();
      if (S.picked.length < A.need()) { CO.tried = true; A.refreshCo(); P.toast(`还差 ${A.need() - S.picked.length} 位参与人`); }
    },
    'tk-sheet': () => P.openSheet('tickets'),
    'tk-set': (el) => {
      const t = A.act(S.aid).tickets.find((x) => x.id === el.dataset.taId);
      if (t.passed) return P.toast('该场次已过');
      if (t.left <= 0) return P.toast('该票种已售罄');
      S.tid = t.id; S.qty = Math.min(S.qty, maxQty());
      if (S.picked.length > A.need()) S.picked = S.picked.slice(0, A.need());
      P.closeOverlays(); A.refreshCo(); P.toast('已切换为' + t.name);
    },
    'cpn-sheet': () => P.openSheet('coupons'),
    'cpn-set': (el) => {
      const id = el.dataset.taId;
      const c = A.coupons.find((x) => x.id === id);
      if (c && !A.couponUsable(c, A.quote().sub)) return P.toast(c.expired ? '优惠券已过期' : '暂不满足使用条件');
      S.coupon = id || null;
      P.closeOverlays(); A.refreshCo();
      if (c) P.toast(`已使用「${c.name}」`);
    },
    points: () => { S.usePoints = !S.usePoints; A.refreshCo(); },
    consent: () => { S.consent = !S.consent; A.refreshCo(); },
    'consent-alert': () => {
      const c = A.screens('checkout').querySelector('.ticketing-a-consent');
      c.classList.remove('alert'); void c.offsetWidth; c.classList.add('alert');
      P.toast('请先勾选信息共享同意');
    },
    'input:promo': (el) => { S.promoDraft = el.value; },
    'promo-apply': (el) => {
      const code = (S.promoDraft || '').trim().toUpperCase();
      if (!code) return P.toast('请输入优惠码');
      S.promoBusy = true; S.promoErr = ''; A.refreshCo();
      setTimeout(() => {
        S.promoBusy = false;
        if (/^CHEIN/.test(code)) { S.promo = code; P.toast('优惠码已生效'); } else S.promoErr = '优惠码无效或已过期';
        A.refreshCo();
      }, 850);
    },
    'promo-clear': () => { S.promo = ''; S.promoDraft = ''; A.refreshCo(); },
    pay: (el) => {
      if (S.picked.length < A.need()) { CO.tried = true; A.refreshCo(); return A.actions['pp-open'](); }
      if (!S.consent) return A.actions['consent-alert']();
      if (CO.state === 'nonrefundable' && !CO.confirmed) {
        return P.openDialog({ title: '本单不可退', msg: '该场次已开始，支付后不可退款。确认继续下单？', ok: '继续下单', cancel: '再想想', then: { 'ta-then': 'nonref-ok' } });
      }
      const q = A.quote();
      if (q.total <= 0) {
        el.classList.add('busy'); el.textContent = '';
        CO.result = 'loading'; P.openSheet('result');
        setTimeout(() => { showResult('ok'); setTimeout(goSuccess, 1100); }, 1000);
        return;
      }
      P.openSheet('pay');
    },
    'nonref-ok': () => { CO.confirmed = true; P.openSheet('pay'); },
    'pay-method': (el) => { A.payMethod = el.dataset.taId; el.parentNode.querySelectorAll('.ticketing-a-radio').forEach((r) => r.classList.toggle('on', r.parentNode === el)); },
    'pay-go': () => { const go = () => { showResult('loading'); setTimeout(() => { showResult('ok'); setTimeout(goSuccess, 1200); }, 1400); }; if (P.requireAccount) P.requireAccount('购买门票', go); else go(); },
    'pay-fail': () => { showResult('loading'); setTimeout(() => { showResult('fail'); setTimeout(() => { P.closeOverlays(); A.flowState('submit-failed'); }, 1600); }, 1100); },
    'pay-unknown': () => { showResult('loading'); setTimeout(() => { P.closeOverlays(); setTimeout(pendingDialog, 320); }, 1300); },
    'pay-cancel': () => { P.closeOverlays(); P.toast('您已取消支付'); },
    'wl-join': (el) => { el.classList.add('busy'); el.textContent = ''; setTimeout(() => { CO.wl = 'waiting'; A.flowState('waitlist'); P.toast('已加入候补'); }, 900); },
    'wl-refresh': (el) => { el.textContent = '刷新中…'; setTimeout(() => { CO.wl = 'offered'; A.flowState('offered'); P.toast('有名额了，已为你保留'); }, 900); },
    'wl-leave': () => P.openDialog({ title: '退出候补？', msg: '退出后需要重新排队。', ok: '退出候补', danger: true, then: { 'ta-then': 'wl-left' } }),
    'wl-left': () => { CO.wl = 'left'; A.flowState('sold-out'); P.toast('已退出候补'); },
    'wl-giveup': () => P.openDialog({ title: '放弃保留的名额？', msg: '名额会让给下一位候补玩家。', ok: '放弃名额', danger: true, then: { 'ta-then': 'wl-left' } }),
  });

  /* ====================== 支付结果 ====================== */
  P.page({
    id: 'checkout-success', title: '支付成功', area: '票务 · 购买', route: null,
    states: ['normal', 'free'],
    nav: { title: '', left: '<span></span>', right: [{ text: '完成', label: '完成', on: { tab: 'home' } }] },
    render: ({ state, params }) => {
      const a = A.act(params.aid || 'a1');
      const t = a.tickets.find((x) => x.id === params.tid) || a.tickets[0];
      const qty = params.qty || 1;
      const total = params.total != null ? params.total : t.price * qty;
      const free = state === 'free' || total <= 0;
      const colors = ['#F2CF63', '#30D158', '#0A84FF', '#FF453A', '#BF5AF2', '#fff'];
      const conf = Array.from({ length: 28 }, (_, i) => `<i style="left:${8 + (i * 31) % 84}%;background:${colors[i % 6]};--dx:${((i * 47) % 120) - 60}px;animation-delay:${(i % 7) * 60}ms"></i>`).join('');
      const pnames = (A.store.picked.length ? A.store.picked : ['p1']).map((id) => (A.participants.find((p) => p.id === id) || {}).name).filter(Boolean).join('、');
      return `<div class="ticketing-a-confetti" aria-hidden="true">${conf}</div>
        <div class="ticketing-a-ok"><span class="ticketing-a-ring ok">${I('check', 44)}</span><b>${free ? '报名成功' : '支付成功'}</b><p>${free ? '票已放入票夹，出发前 30 分钟到集合点核验' : '票已放入票夹，可随时出示入场码'}</p></div>
        <div class="ticketing-a-stub"${on({ push: 'ticket-detail', params: { id: 'k1' } })} aria-label="查看入场码"><img src="${a.img}" alt=""><div class="tx"><b>${esc(a.name)}</b><span>${esc(t.name)} × ${qty}</span><span>${esc(a.dateShort)} · ${esc(a.meeting)}</span></div><div class="qr">${I('qr', 40)}</div></div>
        <div class="group-title">订单信息</div>
        <div class="group">${ui.cell({ title: '订单号', value: 'CY2026121110' + qty, on: { toast: '订单号已复制' }, chev: false })}${ui.cell({ title: free ? '费用' : '实付金额', value: free ? '免费' : A.money2(total), chev: false, on: { push: 'order-detail', params: { id: 'o1' } } })}${ui.cell({ title: '参与人', value: pnames, on: { push: 'participant-pick' } })}${ui.cell({ title: '集合点', value: a.meeting, on: { push: 'roam-map' } })}</div>
        <div class="pad gap12" style="margin-top:22px;display:flex;flex-direction:column">
          <button class="btn primary"${on({ push: 'ticket-wallet' })}>${I('ticket', 18)}查看票夹</button>
          <button class="btn secondary"${on({ push: 'team-create' })}>${I('people', 18)}和队友一起出发</button>
          <div class="row" style="gap:10px"><button class="btn secondary" data-toast="已添加到日历">${I('calendar', 18)}添加到日历</button><button class="btn secondary"${on({ push: 'order-detail', params: { id: 'o1' } })}>查看订单</button></div>
          <button class="btn secondary" data-sheet="share">${I('share', 18)}分享给朋友</button>
        </div><div style="height:30px"></div>`;
    },
  });

  /* ====================== 参与人信息 ====================== */
  const PV = { edit: null, err: {} };
  function pickBody(state) {
    if (state === 'loading') return ui.skeleton('list');
    if (state === 'error') return ui.error({ title: '参与人信息加载失败' });
    if (state === 'empty' || !A.participants.length) return ui.empty({ icon: 'person', title: '还没有参与人信息', detail: '报名活动需要参与人的姓名和手机号', action: { label: '新增参与人信息', on: { 'ta-then': 'pk-add' } } }).replace('data-ta-then', 'data-ta');
    const need = A.need();
    const full = need > 1 && S.picked.length >= need;
    return `${full ? `<div class="banner info">${I('info', 16)}已选满 ${need} 位参与人，取消一位后可换人</div>` : `<div class="group-foot" style="margin:0 32px 8px">本单需要 ${need} 位参与人 · 已选 ${S.picked.length}</div>`}
      <div class="group">${A.participants.map((p, i) => `<div class="ticketing-a-prow" style="animation-delay:${i * 40}ms" data-ta="pp-tick" data-ta-id="${p.id}" role="checkbox" aria-checked="${S.picked.includes(p.id)}"><span class="ticketing-a-radio${S.picked.includes(p.id) ? ' on' : ''}"></span><div class="tx"><b>${esc(p.name)}</b><span>${esc(p.phone)}</span></div><button class="ed" data-ta="pk-edit" data-ta-id="${p.id}" aria-label="编辑${esc(p.name)}">${I('pencil', 16)}</button></div>`).join('')}</div>
      <div class="pad" style="margin-top:14px"><button class="btn secondary" data-ta="pk-add">${I('plus', 18)}新增参与人信息</button></div>
      <div class="group-foot">参与人信息仅用于报名核验，只会提供给你报名的活动主办方。</div>
      <div class="cta" style="margin-top:20px"><button class="btn primary" data-ta="pk-confirm">确认（已选 ${S.picked.length}/${need}）</button></div>`;
  }
  A.refreshPick = () => { const r = A.screens('participant-pick'); const b = r && r.querySelector('[data-ta-pick]'); if (b) b.innerHTML = pickBody(A.state()); };
  function formSheet() {
    const p = A.participants.find((x) => x.id === PV.edit) || { name: '', phone: '' };
    const f = (k, label, v, ph, extra) => `<div class="field${PV.err[k] ? ' err' : ''}" style="margin:0 0 12px"><label>${label}</label><input id="ta-pk-${k}" value="${esc(v)}" placeholder="${ph}" ${extra || ''}><div class="hint">${PV.err[k] ? esc(PV.err[k]) : '&nbsp;'}</div></div>`;
    return `<h4>${PV.edit ? '编辑参与人' : '新增参与人'}</h4><div class="ticketing-a-sheet">${f('name', '姓名', p.name, '与证件一致的姓名', 'maxlength="20"')}${f('phone', '手机号', p.phone, '11 位手机号', 'inputmode="tel" maxlength="11"')}
      <button class="btn primary" data-ta="pk-save">保存</button>${PV.edit ? '<button class="btn danger" style="margin-top:10px" data-ta="pk-del">删除参与人</button>' : ''}</div>`;
  }
  P.page({
    id: 'participant-pick', title: '参与人信息', area: '票务 · 购买', route: '/pages/address/address?mode=participant',
    states: ['normal', 'max', 'empty', 'loading', 'error'],
    nav: { title: '参与人信息', right: [{ icon: 'plus', label: '新增', on: { 'ta-then': 'pk-add' } }] },
    sheets: { pkform: () => formSheet() },
    render: ({ state, params }) => {
      if (state === 'max') { A.store.qty = Math.max(A.store.qty, 2); S.picked = A.participants.slice(0, A.need()).map((p) => p.id); }
      if (params.add && !PV.autoAdd) { PV.autoAdd = true; setTimeout(() => A.actions['pk-add'](), 420); }
      return `<div data-ta-pick>${pickBody(state)}</div>`;
    },
  });
  Object.assign(A.actions, {
    'pk-add': () => { PV.edit = null; PV.err = {}; P.openSheet('pkform'); },
    'pk-edit': (el, e) => { e.stopPropagation(); PV.edit = el.dataset.taId; PV.err = {}; P.openSheet('pkform'); },
    'pk-save': () => {
      const name = document.getElementById('ta-pk-name').value.trim();
      const phone = document.getElementById('ta-pk-phone').value.replace(/\s/g, '');
      PV.err = {};
      if (!name) PV.err.name = '请填写姓名';
      if (!/^1\d{10}$/.test(phone)) PV.err.phone = '请输入 11 位手机号';
      if (PV.err.name || PV.err.phone) { A.sheetEl().innerHTML = '<div class="grab"></div>' + formSheet(); document.getElementById('ta-pk-name').value = name; document.getElementById('ta-pk-phone').value = phone; return; }
      if (PV.edit) Object.assign(A.participants.find((x) => x.id === PV.edit), { name, phone });
      else { const id = 'p' + Date.now(); A.participants.push({ id, name, phone }); if (S.picked.length < A.need()) S.picked.push(id); }
      P.closeOverlays(); P.toast(PV.edit ? '已保存' : '已新增参与人');
      if (A.state() === 'empty') A.flowState('normal'); else A.refreshPick();
      A.refreshCo();
    },
    'pk-del': () => P.openDialog({ title: '删除这位参与人？', msg: '删除后不影响已完成的报名。', ok: '删除', danger: true, then: { 'ta-then': 'pk-del-go' } }),
    'pk-del-go': () => { const i = A.participants.findIndex((x) => x.id === PV.edit); if (i >= 0) A.participants.splice(i, 1); S.picked = S.picked.filter((x) => x !== PV.edit); A.refreshPick(); A.refreshCo(); P.toast('已删除'); },
    'pk-confirm': () => {
      if (S.picked.length < A.need()) return P.toast(`还差 ${A.need() - S.picked.length} 位参与人`);
      P.nav.pop(); setTimeout(A.refreshCo, 50);
    },
  });
})(window.Proto);
