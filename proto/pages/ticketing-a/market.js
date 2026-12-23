/* ticketing-a: 通行证 market (/subpackageMember/market/*) and the key reveal (/subpackagePass/reveal).
   Copy follows market-view.js / platform-pass.js; the reveal plays the mini-program's baked key frames. */
(function (P) {
  'use strict';
  const A = P.ticketingA;
  const { ui, esc } = P;
  const I = P.icon;
  const on = A.on;
  const M = (A.market = { plan: 'MONTH', agreed: false, forGift: false, kind: 0, active: false });

  const products = [
    { id: 'm1', kind: '城市包', city: '上海', name: '河畔咖啡', validity: '城市探索', cover: 3, seats: '城市探索', price: '¥69.00', points: 690, topics: ['外滩夜行档案', '苏州河胶片计划', '街头寻味猎人'] },
    { id: 'm2', kind: '时限通票', city: '上海', name: '外滩夜行 7 日通票', validity: '首次游玩起 7 天内有效', cover: 5, seats: '', price: '¥99.00', points: 990, topics: ['外滩夜行档案', '城市相机', '高温末日逃生', '中年的一天', '反预制人生实验'], gift: true },
    { id: 'm3', kind: '团体票', city: '上海', name: '寻宝猎人 · 4 人团', validity: '购买后 30 天内有效', cover: 1, seats: '4 人', price: '¥268.00', topics: ['反预制人生实验'] },
  ];
  A.marketProducts = products;
  const prod = (id) => products.find((p) => p.id === id) || products[0];

  /* ====================== 通行证 (市场首页) ====================== */
  P.page({
    id: 'market', title: '通行证（已退役）', area: '票务 · 通行证', route: '/subpackageMember/market/passes/index',
    states: ['normal', 'loading', 'error', 'empty', 'signed-out'],
    refs: { normal: 'F304-market-passes-normal' },
    nav: { title: '', right: [{ icon: 'qr', label: '兑换码', on: { push: 'market-gift', params: { mode: 'code' } } }] },
    render: ({ state }) => {
      if (state === 'signed-out') return `<div class="lt">通行证（已退役）</div>${ui.signedOut({ detail: '登录后查看可购买的通行证和你的订单' })}`;
      const bal = `<div class="ticketing-a-bal"${on({ push: 'points-history' })} aria-label="积分 ${A.points}，查看积分记录"><div><small>积分</small><b>${A.points}</b></div><span>积分记录${I('chev', 13)}</span></div>`;
      const body = (pane) => {
        if (state === 'loading') return ui.skeleton('list');
        if (state === 'error') return ui.error({ title: '加载失败' });
        if (pane === 0) {
          if (state === 'empty') return ui.empty({ icon: 'ticket', title: '暂无在售通行证' });
          return `<div class="ticketing-a-mk member"${on({ push: 'market-membership' })} aria-label="通行证"><b>通行证</b><span>${M.active ? '已开通 · 剩余 18 天' : '城瘾30天通行证 · 首发价'}</span>${I('chev', 14)}</div>
            ${products.map((p, i) => `<div class="ticketing-a-mk" style="animation-delay:${i * 60}ms"${on({ push: 'market-pass', params: { id: p.id } })} aria-label="${esc(p.name)}"><div class="hd"><span>${esc(p.kind)}</span><span>${esc(p.city)}</span></div><b>${esc(p.name)}</b><div class="mt">${esc(p.validity)}</div><div class="ft"><span>${P.lang() === 'en' ? `${p.cover} ${p.cover === 1 ? 'work' : 'works'} included` : `含 ${p.cover} 个作品`}${p.seats ? ' · ' + esc(p.seats) : ''}</span><b>${esc(p.price)}</b></div></div>`).join('')}
            <div class="group" style="margin-top:4px">${ui.cell({ title: '游戏主题库', on: { push: 'market-library' } })}${ui.cell({ title: '兑换码', on: { push: 'market-gift', params: { mode: 'code' } } })}</div>`;
        }
        if (pane === 1) {
          if (state === 'empty') return ui.empty({ icon: 'tray', title: '还没有通行证订单' });
          return `<div class="group">${[['城瘾30天通行证', '已购买 · 首次游玩时开始计算有效期', '¥19.90', '12月2日', 'paid'], ['外滩夜行 7 日通票', '待支付', '¥99.00', '12月10日', 'pending'], ['河畔咖啡', '退款审核中', '¥69.00', '11月28日', 'refunding'], ['寻宝猎人 · 4 人团', '已退款', '¥268.00', '11月3日', 'refunded']].map(([n, s, amt, t, st]) => `<div class="cell"${on({ push: 'market-pass-order', params: { no: st }, pstate: st === 'paid' ? 'normal' : st })}><div class="tx"><b>${n}</b><span>${s}</span></div><div style="text-align:right"><div class="num">${amt}</div><div class="tiny faint">${t}</div></div></div>`).join('')}</div>`;
        }
        if (state === 'empty') return ui.empty({ icon: 'gift', title: '还没有礼品记录' });
        return `<div class="group-title">我送出的</div><div class="group">${ui.cell({ title: '外滩夜行 7 日通票', sub: '待领取 · 领取前你和对方都不能游玩', value: '12月9日', on: { asheet: { title: '外滩夜行 7 日通票', items: [{ t: '再次发给好友', sheet: 'share' }, { t: '撤销礼品', destructive: true, dialog: { title: '撤销这份礼品？', msg: '撤销后通行证退回给你。', ok: '撤销', danger: true, then: { toast: '已撤销 · 退回给你' } } }] } } })}${ui.cell({ title: '河畔咖啡', sub: '已领取', value: '11月20日', on: { toast: '好友已领取' } })}</div>
          <div class="group-title">我领取的</div><div class="group">${ui.cell({ title: '城市相机通票', sub: '已领取', value: '11月11日', on: { push: 'market-library' } })}</div>`;
      };
      return `<div class="lt">通行证（已退役）</div>${state === 'loading' || state === 'error' ? '' : bal}${ui.seg(['可购买', '我的订单', '礼品'], 0, 'mkt')}<div style="height:14px"></div>${[0, 1, 2].map((i) => ui.pane('mkt', i, body(i))).join('')}`;
    },
  });

  /* ====================== 通行证详情 ====================== */
  function passBar(state, p) {
    if (state === 'error') return '';
    if (state === 'signed-out') return `<button class="btn primary"${on({ push: 'login' })}>购买</button>`;
    if (state === 'checkout') return `<button class="btn primary"${on({ push: 'checkout', params: { id: p.id } })}>去报名</button><div class="tiny faint" style="text-align:center">该商品需在活动报名中购买</div>`;
    if (state === 'unavailable') return `<button class="btn primary" disabled>暂不可购买</button><div class="tiny faint" style="text-align:center">当前设备暂不支持开通</div>`;
    if (state === 'requote') return `<div class="tiny" style="text-align:center;color:#FFB340">报价暂不可用</div><button class="btn primary" data-busy data-busy-then='{"state":"normal"}'>重试</button>`;
    const gift = M.forGift || state === 'gift';
    return `<button class="btn primary" data-ta="pass-buy" data-ta-mode="cash" data-ta-id="${p.id}">支付 ${esc(p.price)}</button>${p.points ? `<button class="btn secondary" data-ta="pass-buy" data-ta-mode="points" data-ta-id="${p.id}">${p.points} 积分兑换${A.points < p.points ? '（积分不足）' : ''}</button>` : ''}${gift ? '<div class="tiny faint" style="text-align:center">买好后发给好友，好友领取后才能游玩</div>' : ''}`;
  }
  P.page({
    id: 'market-pass', title: '通行证详情（已退役）', area: '票务 · 通行证', route: '/subpackageMember/market/pass/index',
    states: ['normal', 'gift', 'signed-out', 'unavailable', 'requote', 'checkout', 'loading', 'error', 'missing-param'],
    refs: { 'missing-param': 'F305-market-pass-missing-param' },
    nav: { title: '' },
    sheets: {
      giftDone: () => `<h4>礼品已买好</h4><div class="ticketing-a-sheet"><div class="sub">领取前你和好友都不能游玩</div><div class="ticketing-a-pass" style="animation:none">${'<small>GIFT PASS</small><b>外滩夜行 7 日通票</b><span class="tiny">待好友领取</span>'}</div><button class="btn primary" data-sheet="share">${I('share', 18)}发给好友</button><button class="btn secondary" style="margin-top:10px" data-dialog='${esc(JSON.stringify({ title: '礼品还没发给好友', msg: '离开后无法再次发送领取链接', ok: '仍要离开', cancel: '去发送', then: { push: 'market' } }))}'>稍后再发</button></div>`,
    },
    render: ({ state, params }) => {
      if (state === 'loading') return `<div class="pad gap12"><div class="sk" style="height:160px"></div><div class="sk" style="height:180px"></div></div>`;
      if (state === 'error') return ui.error({ title: '加载失败', label: '重试' });
      if (state === 'missing-param') return ui.empty({ icon: 'warn', title: '商品不存在或已下架', action: { label: '返回', on: { back: '' } } });
      const p = prod(params.id);
      M.forGift = state === 'gift';
      const gift = M.forGift;
      return `<div class="lt" style="font-size:28px">${esc(p.name)}</div>
        <div class="ticketing-a-pass${state === 'unavailable' ? ' locked' : ''}"><small>${esc(p.kind)}</small><div><b>${esc(p.name)}</b><div class="tiny" style="opacity:.75">${esc(p.city)} · ${esc(p.validity)}</div></div></div>
        <div class="ticketing-a-sec" style="margin-top:6px"><div class="ticketing-a-rows">
          <div class="ticketing-a-row">类型<b>${esc(p.kind)}</b></div><div class="ticketing-a-row">城市<b>${esc(p.city)}</b></div><div class="ticketing-a-row">有效期<b>${esc(p.validity)}</b></div>
          ${p.seats && /人/.test(p.seats) ? `<div class="ticketing-a-row">包含人数<b>${esc(p.seats)}</b></div>` : ''}<div class="ticketing-a-row">使用人<b>${gift ? '领取礼品的好友' : '你本人'}</b></div></div></div>
        <div class="ticketing-a-sec"><h3>可游玩作品</h3><div class="ticketing-a-rows">${p.topics.map((t, i) => `<div class="ticketing-a-row"${on({ push: 'topic-detail', params: { id: 't' + ((i % 6) + 1) } })}><span style="color:var(--ink)">${esc(t)}</span>${I('chev', 13).replace('<svg', '<svg class="chev"')}</div>`).join('')}</div></div>
        ${p.gift ? `<div style="margin:18px 0 0">${ui.seg(['自己用', '送给好友'], gift ? 1 : 0).replace('data-seg', 'data-seg data-ta-seg="gift"')}</div>` : ''}
        ${state === 'signed-out' || state === 'unavailable' ? '' : `<div class="ticketing-a-sec"><h3>结算</h3><div class="ticketing-a-rows"><div class="ticketing-a-row">价格<b>${esc(p.price)}</b></div><div class="ticketing-a-row">现金<b>${esc(p.price)}</b></div>${p.points ? `<div class="ticketing-a-row">积分兑换<b>${p.points} 积分</b></div>` : ''}</div></div>`}
        <div style="height:18px"></div><div class="ticketing-a-pay">${passBar(state, p)}</div>`;
    },
    bind: (root) => {
      const seg = root.querySelector('[data-ta-seg="gift"]');
      if (seg) seg.addEventListener('click', (e) => { const b = e.target.closest('button'); if (!b) return; M.forGift = b.dataset.p === '1'; setTimeout(() => A.flowState(M.forGift ? 'gift' : 'normal'), 320); });
    },
  });
  function unlockOverlay(root, p, gift) {
    const box = document.createElement('div');
    box.className = 'ticketing-a-unlock';
    box.style.top = root.scrollTop + 'px';
    box.innerHTML = `<div class="ticketing-a-pass"><small>${esc(p.kind)}</small><b>${esc(p.name)}</b></div><ol>${(gift ? ['付款成功', '礼品已生成', '等待好友领取'] : ['付款成功', '通行证已解锁', `${p.cover} 个作品可随时开玩`]).map((t, i) => `<li style="animation-delay:${600 + i * 350}ms">${I('check', 14)}${t}</li>`).join('')}</ol>`;
    root.appendChild(box);
    root.style.overflow = 'hidden';
    return box;
  }
  Object.assign(A.actions, {
    'pass-buy': (el) => {
      const p = prod(el.dataset.taId);
      if (el.dataset.taMode === 'points' && A.points < p.points) return P.openDialog({ title: '积分不足', msg: `需要 ${p.points} 积分，你现在有 ${A.points} 积分。`, cancel: '知道了', ok: '查看积分记录', then: { push: 'points-history' } });
      el.classList.add('busy'); el.textContent = '';
      const gift = M.forGift;
      setTimeout(() => {
        const root = A.screens('market-pass');
        if (!root) return;
        const box = unlockOverlay(root, p, gift);
        setTimeout(() => {
          box.remove(); root.style.overflow = '';
          if (el.dataset.taMode === 'points') A.points -= p.points;
          if (gift) { P.openSheet('giftDone'); A.flowState('gift'); } else P.nav.push('pass-reveal', {}, 'active');
        }, 2300);
      }, 900);
    },
  });

  /* ====================== 通行证订单 ====================== */
  P.page({
    id: 'market-pass-order', title: '通行证订单（已退役）', area: '票务 · 通行证', route: '/subpackageMember/market/pass-order/index',
    states: ['normal', 'pending', 'refund-form', 'refunding', 'refunded', 'refund-rejected', 'loading', 'error', 'missing-param', 'signed-out'],
    refs: { 'missing-param': 'F316-market-pass-order-missing-param' },
    nav: { title: '' },
    render: ({ state }) => {
      const head = '<div class="lt">通行证订单（已退役）</div>';
      if (state === 'loading') return head + ui.skeleton('list');
      if (state === 'missing-param') return head + ui.empty({ icon: 'warn', title: '缺少订单信息', action: { label: '返回', on: { back: '' } } });
      if (state === 'error') return head + ui.error({ title: '加载失败' });
      /* State gap (account area): opened from a payment notice or order link after the session expired. */
      if (state === 'signed-out') return head + ui.signedOut({ title: '登录后查看订单', detail: '登录购买通行证的账号，查看订单和退款进度' });
      const st = { normal: '已购买 · 首次游玩时开始计算有效期', pending: '待付款', 'refund-form': '已购买', refunding: '已购买', refunded: '已退款', 'refund-rejected': '已购买' }[state];
      const refund = { refunding: '退款审核中', refunded: '已退款', 'refund-rejected': '退款申请未通过' }[state];
      const rows = [`<div class="ticketing-a-row"><span style="color:var(--ink)">城瘾30天通行证<br><span class="tiny faint">月卡 · 30 天</span></span><b>¥19.90</b></div>`, `<div class="ticketing-a-row">订单状态<b>${st}</b></div>`];
      if (refund) rows.push(`<div class="ticketing-a-row">退款进度<b>${refund}</b></div>`);
      if (state === 'refunded') rows.push('<div class="ticketing-a-row">退款金额<b>¥19.90</b></div><div class="ticketing-a-row">退款时间<b>12月11日 10:24</b></div>');
      if (state === 'refund-rejected') rows.push(`<div class="ticketing-a-row">未通过原因<b>已开始游玩的通行证不支持退款</b></div><div class="ticketing-a-row"${on({ push: 'im-chat', params: { name: '城瘾小助手' } })}>申请复核<b>联系城瘾小助手${I('chev', 13)}</b></div>`);
      if (state !== 'pending') rows.push('<div class="ticketing-a-row">有效期至<b>2027年1月1日</b></div><div class="ticketing-a-row">支付时间<b>12月2日 21:03</b></div>');
      rows.push(`<div class="ticketing-a-row"${on({ toast: '订单号已复制' })}>订单号<b>复制订单号</b></div>`);
      let acts = '';
      if (state === 'pending') acts = `<div class="banner">${I('clock', 16)}订单将在 14:32 后关闭</div><div class="pad gap12" style="display:flex;flex-direction:column"><button class="btn primary" data-busy data-busy-then='{"push":"pass-reveal","pstate":"active"}'>继续付款</button><button class="btn secondary"${on({ dialog: { title: '取消这笔订单？', ok: '取消订单', cancel: '再想想', danger: true, then: { back: '' } } })}>取消订单</button></div>`;
      else if (state === 'normal') acts = `<div class="pad"><button class="btn secondary" data-state="refund-form">申请退款</button></div>`;
      else if (state === 'refund-form') acts = `<div class="ticketing-a-sec" style="margin-bottom:12px"><div class="ticketing-a-rows"><div class="ticketing-a-row">续费<b>不自动续费</b></div><div class="ticketing-a-row">退款规则<b>退款为整单</b></div></div></div>
        <div class="field"><label>退款原因</label><textarea maxlength="200" placeholder="请填写退款原因" data-ta-input="refund-reason" aria-label="退款原因"></textarea><div class="hint"><span id="ta-refund-note"></span><span id="ta-refund-count">0/200</span></div></div>
        <div class="pad gap12" style="display:flex;flex-direction:column"><button class="btn primary" data-ta="refund-submit">提交申请</button><button class="btn secondary" data-state="normal">取消</button></div>`;
      else if (state === 'refunding') acts = `<div class="pad"><button class="btn secondary"${on({ push: 'im-chat', params: { name: '城瘾小助手' } })}>联系城瘾小助手</button></div>`;
      return `${head}<div class="ticketing-a-rows" style="margin:0 16px 16px">${rows.join('')}</div>${acts}`;
    },
  });
  Object.assign(A.actions, {
    'input:refund-reason': (el) => { document.getElementById('ta-refund-count').textContent = el.value.length + '/200'; document.getElementById('ta-refund-note').textContent = ''; el.closest('.field').classList.remove('err'); },
    'refund-submit': (el) => {
      const ta = document.querySelector('[data-ta-input="refund-reason"]');
      if (!ta.value.trim()) { ta.closest('.field').classList.add('err'); document.getElementById('ta-refund-note').textContent = '请填写退款原因'; return; }
      el.classList.add('busy'); el.textContent = '';
      setTimeout(() => { A.flowState('refunding'); P.toast('退款申请已提交'); }, 900);
    },
  });

  /* ====================== 城瘾30天通行证 ====================== */
  P.page({
    id: 'market-membership', title: '城瘾30天通行证（已退役）', area: '票务 · 通行证', route: '/subpackageMember/market/membership/index',
    states: ['normal', 'active', 'not-open', 'merchant', 'loading', 'error'],
    refs: { 'not-open': 'F307-market-membership-normal' },
    nav: { title: '城瘾30天通行证（已退役）', clear: true },
    render: ({ state }) => {
      if (state === 'loading') return ui.skeleton('list');
      if (state === 'error') return ui.error({ title: '加载失败' });
      if (state === 'merchant') return ui.empty({ icon: 'lock', title: '商家账号没有通行证' });
      if (state === 'not-open') return ui.empty({ icon: 'clock', title: '通行证暂未开放' });
      const active = state === 'active';
      const plans = [{ code: 'MONTH', price: '首发价 ¥19.90', line: '30天·不自动续费' }, { code: 'YEAR', price: '¥168.00', line: '城瘾通行证 · 365 天', best: true }];
      const sel = plans.find((p) => p.code === M.plan);
      return `<div class="ticketing-a-pp"><div><small>城瘾30天通行证</small><b>${active ? '已开通' : '未开通'}</b>${active ? '<div class="k">有效期至 12月29日</div><div style="display:flex;gap:6px;margin-top:8px"><span class="chip">月卡</span><span class="chip">同行可用</span></div>' : ''}
          ${active ? '<div class="ticketing-a-prog"><div class="bar"><i style="width:60%"></i></div><div class="tiny faint" style="margin-top:6px">剩余 18 天 / 共 30 天</div></div>' : ''}</div><div class="ticketing-a-gk" aria-hidden="true"></div></div>
        <div class="group" style="margin-top:14px">${ui.cell({ icon: 'flag', tint: '#3A2A0C', title: '查看包含主题', sub: '12 个主题', on: { push: 'market-library' } })}</div>
        <div class="ticketing-a-plans" role="radiogroup">${plans.map((p) => `<div class="ticketing-a-plan${p.code === M.plan ? ' on' : ''}" data-ta="plan" data-ta-code="${p.code}" role="radio" aria-checked="${p.code === M.plan}">${p.best ? '<i>最划算</i>' : ''}<b>${p.price}</b><span>${p.line}</span></div>`).join('')}</div>
        <div class="group" style="margin-top:14px">${[['有效期', M.plan === 'MONTH' ? '30 天' : '365 天'], ['可玩主题', '12 个主题'], ['适用范围', '本人及同行 1 人'], ['续费', '不自动续费'], ['退款规则', '退款为整单']].map(([k, v]) => ui.cell({ title: v, sub: k, chev: false, on: { toast: k + '：' + v } })).join('')}</div>
        <div style="height:16px"></div>
        <div class="ticketing-a-pay"><button class="ticketing-a-consent" data-ta="agree" role="checkbox" aria-checked="${M.agreed}"><span class="ticketing-a-radio${M.agreed ? ' on' : ''}"></span>已阅读并同意购买须知：不自动续费、退款为整单</button>
          <button class="ticketing-a-pill" data-ta="member-buy">${active ? '续买30天 ' : '开通通行证 '}${sel.price.replace('首发价 ', '')}</button></div>`;
    },
  });
  Object.assign(A.actions, {
    plan: (el) => { M.plan = el.dataset.taCode; A.flowState(A.state()); },
    agree: (el) => { M.agreed = !M.agreed; el.setAttribute('aria-checked', String(M.agreed)); el.querySelector('.ticketing-a-radio').classList.toggle('on', M.agreed); el.classList.remove('alert'); },
    'member-buy': (el) => {
      if (!M.agreed) { const c = el.parentNode.querySelector('.ticketing-a-consent'); c.classList.remove('alert'); void c.offsetWidth; c.classList.add('alert'); return P.toast('请先阅读并同意购买须知'); }
      el.classList.add('busy'); el.textContent = '处理中…';
      setTimeout(() => { M.active = true; P.nav.push('pass-reveal', {}, 'active'); }, 1000);
    },
  });

  /* ====================== 游戏主题库 ====================== */
  const lib = [
    { id: 't1', title: '外滩夜行计划', city: '上海', kind: 1, free: true, data: '城市探索 · 5 个节点', tags: ['城市定向'], img: 'fe-night.jpg' },
    { id: 't2', title: '苏州河胶片计划', city: '上海', kind: 2, free: true, data: '拍照 · 4 个镜头', tags: ['自由探索'], img: 'shanghai-slice.jpg' },
    { id: 't3', title: '高温末日逃生', city: '上海', kind: 1, free: false, data: '生存逃脱 · 6 小时', tags: ['城市定向'], img: 'heat-escape.jpg' },
    { id: 't1', title: '街头寻味猎人', city: '上海', kind: 2, free: true, data: '美食 · 4 小时', tags: ['自由探索'], img: 'flavor-tour.jpg' },
  ];
  P.page({
    id: 'market-library', title: '游戏主题库（已退役）', area: '票务 · 通行证', route: '/subpackageMember/market/library/index',
    states: ['normal', 'loading', 'empty', 'error'],
    refs: { normal: 'F308-market-library-normal' },
    nav: { title: '' },
    render: ({ state }) => {
      const head = `<div class="lt">游戏主题库（已退役）</div>${ui.seg(['全部', '城市定向', '自由探索'], M.kind, 'lib')}<div style="height:14px"></div>`;
      if (state === 'loading') return head + ui.skeleton('cards');
      if (state === 'error') return head + ui.error({ title: '主题库暂未加载', detail: '网络异常，请重试' });
      const cards = (k) => { const l = state === 'empty' ? [] : lib.filter((x) => !k || x.kind === k); return l.length ? l.map((x, i) => `<div class="ticketing-a-lib" style="background-image:url(assets/${x.img});animation-delay:${i * 60}ms"${on({ push: 'topic-detail', params: { id: x.id } })} aria-label="查看主题：${esc(x.title)}"><div class="tp"><span class="lg">城</span>${x.free ? '<span class="chip green">¥0 可玩</span>' : ''}<span style="margin-left:auto" class="tiny">${I('pin', 12)} ${x.city}</span></div><div class="bt"><b>${esc(x.title)}</b><span>${esc(x.data)}</span><div class="between" style="margin-top:6px"><span>${x.tags.map((t) => `<span class="chip">${t}</span>`).join(' ')}</span>${I('chev', 14)}</div></div></div>`).join('') : ui.empty({ icon: 'flag', title: '这一类还没有主题' }); };
      return head + [0, 1, 2].map((k) => ui.pane('lib', k, cards(k), M.kind)).join('');
    },
  });

  /* ====================== 领取礼品 / 兑换码 ====================== */
  P.page({
    id: 'market-gift', title: '领取礼品（已退役）', area: '票务 · 通行证', route: '/subpackageMember/market/gift/index',
    states: ['normal', 'claimed', 'failed', 'unknown', 'code', 'missing-param'],
    refs: { 'missing-param': 'F306-market-gift-missing-param' },
    nav: (ctx) => ({ title: ctx.state === 'code' || ctx.params.mode === 'code' ? '兑换码' : '领取礼品' }),
    render: ({ state, params }) => {
      if (state === 'missing-param') return ui.empty({ icon: 'warn', title: '链接已失效', action: { label: '返回', on: { back: '' } } });
      const code = state === 'code' || params.mode === 'code';
      const cls = state === 'claimed' ? ' done' : state === 'failed' ? ' off' : '';
      const title = code ? (state === 'claimed' ? '兑换成功' : state === 'failed' ? '兑换码无效或已使用' : '输入兑换码') : state === 'claimed' ? '已领取' : state === 'failed' ? '礼品领取码已过期' : '好友送你一份通行证';
      let bar;
      if (state === 'failed') bar = `<button class="btn secondary"${on(code ? { state: 'code' } : { back: '' })}>${code ? '重新输入' : '返回'}</button>`;
      else if (state === 'claimed') bar = `<button class="btn primary"${on(code ? { push: 'market-library' } : { push: 'market-pass-order', params: { no: 'gift' } })}>${code ? '去玩' : '查看'}</button>`;
      else if (code) bar = `<input class="ticketing-a-input" placeholder="输入兑换码" maxlength="64" data-ta-input="code" aria-label="兑换码" style="text-align:center;font-size:17px;letter-spacing:.1em"><button class="btn primary" data-ta="gift-claim" data-ta-mode="code" aria-disabled="true" style="opacity:.45">兑换</button>`;
      else bar = `${state === 'unknown' ? '<div class="tiny faint" style="text-align:center">还在确认结果，再点一次看看</div>' : '<div class="tiny faint" style="text-align:center">外滩夜行 7 日通票 · 来自 阿柚</div>'}<button class="btn primary" data-ta="gift-claim">领取</button>`;
      return `<div class="ticketing-a-gift${cls}"><div class="bd">${I(state === 'claimed' ? 'check' : 'gift', 56)}</div><b>${title}</b>${!code && state === 'normal' ? '<span class="small muted">领取后首次游玩时开始计算有效期</span>' : ''}</div>
        <div class="pad gap12" style="display:flex;flex-direction:column;margin-top:40px">${bar}</div>`;
    },
  });
  Object.assign(A.actions, {
    'input:code': (el) => { const b = el.parentNode.querySelector('[data-ta="gift-claim"]'); if (el.value.trim()) { b.removeAttribute('aria-disabled'); b.style.opacity = ''; } else { b.setAttribute('aria-disabled', 'true'); b.style.opacity = '.45'; } },
    'gift-claim': (el) => {
      if (el.getAttribute('aria-disabled') === 'true') return P.toast('请输入兑换码');
      const v = ((el.parentNode.querySelector('input') || {}).value || '').trim().toUpperCase();
      el.classList.add('busy'); el.textContent = '';
      setTimeout(() => {
        if (el.dataset.taMode === 'code') A.flowState(/^CY/.test(v) ? 'claimed' : 'failed');
        else A.flowState('claimed');
        P.toast(el.dataset.taMode === 'code' ? (/^CY/.test(v) ? '兑换成功' : '兑换码无效') : '领取成功');
      }, 900);
    },
  });

  /* ====================== 钥匙开场 ====================== */
  const R = { timers: [] };
  const frame = (k, i) => `assets/ticketing-a/key/${k}-${String(i).padStart(2, '0')}.webp`;
  // preload so the sequence never flashes
  const pre = [];
  ['intro', 'idle'].forEach((k) => { for (let i = 0; i < (k === 'intro' ? 28 : 24); i++) { const im = new Image(); im.dataset.src = frame(k, i); pre.push(im); } });
  function play(root, state) {
    R.timers.forEach(clearTimeout); clearInterval(R.iv);
    pre.forEach((im) => { if (!im.src) im.src = im.dataset.src; });
    const ky = root.querySelector('.ticketing-a-ky');
    const img = root.querySelector('.ticketing-a-ky .stage img');
    const reduced = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    const show = (sel) => { const n = ky.querySelector(sel); if (n) n.classList.add('on'); };
    const finish = () => { clearInterval(R.iv); ky.classList.add('g'); ['.eb', '.h', '.p', '.go'].forEach(show); ky.querySelector('.skip').classList.remove('on'); idle(); };
    function idle() { let i = 0; clearInterval(R.iv); if (reduced) { img.src = frame('idle', 0); return; } R.iv = setInterval(() => { if (!document.contains(img)) return clearInterval(R.iv); img.src = frame('idle', i++ % 24); }, 125); }
    R.finish = finish;
    if (reduced || state === 'active') return finish();
    let i = 0;
    R.iv = setInterval(() => { if (!document.contains(img)) return clearInterval(R.iv); if (i >= 28) { clearInterval(R.iv); return idle(); } img.src = frame('intro', i++); }, 166);
    const at = (ms, fn) => R.timers.push(setTimeout(() => { if (document.contains(ky)) fn(); }, ms));
    at(600, () => show('.skip'));
    at(3000, () => ky.classList.add('g'));
    at(3400, () => show('.eb')); at(3550, () => show('.h')); at(3750, () => show('.p')); at(4050, () => { show('.go'); ky.querySelector('.skip').classList.remove('on'); });
  }
  P.page({
    id: 'pass-reveal', title: '通行证开场（已退役）', area: '票务 · 通行证', route: '/subpackagePass/reveal/index',
    states: ['normal', 'active', 'merchant'],
    refs: { normal: 'F314-pass-reveal-normal' },
    nav: (ctx) => (ctx.state === 'merchant' ? { title: '' } : { title: '', clear: true }),
    render: ({ state }) => {
      if (state === 'merchant') return ui.empty({ icon: 'lock', title: '商家账号没有通行证' });
      const copy = state === 'active' ? { eb: '通行证 · 已开通', h: '12 个主题，全部可玩', p: '到 12月29日', btn: '进入可玩主题库', go: { push: 'market-library' } } : { eb: '通 行 证', h: '赢取你的钥匙', p: '持证期间，主题库里的城市定向随时开玩。', btn: '开始', go: { push: 'market-membership' } };
      return `<div class="ticketing-a-ky"><div class="stage" aria-hidden="true"><img src="${frame(state === 'active' ? 'idle' : 'intro', 0)}" alt=""></div><div class="grad" aria-hidden="true"></div>
        <button class="skip" data-ta="ky-skip" aria-label="跳过">跳过</button>
        <div class="txt"><span class="eb in">${copy.eb}</span><span class="h in">${copy.h}</span>${copy.p ? `<span class="p in">${copy.p}</span>` : ''}<button class="go in"${on(copy.go)}>${copy.btn}</button></div></div>`;
    },
    bind: (root, ctx) => { if (ctx.state !== 'merchant') setTimeout(() => play(root, ctx.state), 60); },
  });
  A.actions['ky-skip'] = () => { R.timers.forEach(clearTimeout); if (R.finish) R.finish(); };
})(window.Proto);
