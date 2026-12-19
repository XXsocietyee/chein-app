/* ticketing-b · 发票: 我的发票 (invoice), 申请开票 (invoice-apply), 发票详情 (invoice-detail), 发票抬头 (invoice-titles),
   新增与编辑发票抬头 (invoice-title-edit). Copy is verbatim from subpackageMember/invoice*. */
(function (P) {
  const B = P.ticketingB;
  const { ui } = P;
  const I = P.icon;
  const A = ui.attrs;
  const esc = P.esc;
  const title = (id) => B.titles.find((t) => t.id === id) || B.titles[0];
  const withdrawDialog = (inv) => ({ title: '撤回发票申请', msg: '撤回后，订单可重新申请开票。', ok: '撤回申请', danger: true, cancel: '取消', then: { tb: 'iv-withdraw', id: inv.id } });
  B.act('iv-withdraw', (el, d) => {
    const inv = B.invoices.find((x) => x.id === d.id); if (!inv) return;
    inv.status = 'CANCELLED'; inv.key = 'cancelled';
    setTimeout(() => { const top = B.top(); if (top) P.nav.setState(top.__tbState === 'cancel-pending' ? 'normal' : (top.__tbState || 'normal')); }, 60);
  });

  /* ======================= 我的发票 invoice-list ======================= */
  if (typeof document !== 'undefined' && !document.getElementById('xm-iv')) {
    const st = document.createElement('style');
    st.id = 'xm-iv';
    st.textContent = `
.xm-iv{padding:0 16px 24px}
.xm-iv .chips{margin:0 0 12px;padding:4px 0}
.xm-iv-rec{margin:0 0 12px;padding:12px 14px;border-radius:16px;background:#1C1C1E;display:flex;flex-direction:column;gap:4px}
.xm-iv-rec b{font:600 14px var(--sys)}
.xm-iv-rec span{color:#C7C7C7;font-size:12px}
.xm-iv-rec button{align-self:flex-start;margin-top:6px;padding:0;border:0;background:none;color:#F8F8F8;font:600 14px var(--sys);cursor:pointer}
.xm-iv-list{margin:0 0 24px}.xm-iv-it .c7-im.ic{color:var(--ink)}
.xm-iv-card{margin:0 0 24px;padding:12px;border-radius:16px;background:#1C1C1E;border:1px solid rgba(255,255,255,.08);cursor:pointer}
.xm-iv-top{display:flex;align-items:center;justify-content:space-between;height:40px;margin-bottom:12px;border-bottom:1px solid rgba(255,255,255,.08);font-size:12px}
.xm-iv-top .k{color:#C7C7C7;font-weight:500}
.xm-iv-st{height:24px;line-height:24px;padding:0 8px;border-radius:12px;background:#0A0A0B;font-weight:700}
.xm-iv-st.ing{color:#4C86FF}.xm-iv-st.paused{color:#F59F00}.xm-iv-st.issued{color:#C7C7C7}.xm-iv-st.rejected{color:#22C55E}.xm-iv-st.cancelled{color:#C7C7C7}
.xm-iv-mode{display:flex;align-items:center;gap:5px;min-width:0}
.xm-iv-tag{flex:none;height:17px;line-height:17px;padding:0 6px;border-radius:100px;background:#2A2A2C;color:#4C86FF;font:800 12px var(--sys)}
.xm-iv-tag.green{color:#22C55E}
.xm-iv-no{color:#C7C7C7;font-size:12px}
.xm-iv-name{margin-top:6px;color:#F8F8F8;font:700 18px/1.3 var(--sys)}
.xm-iv-ln{display:flex;align-items:center;gap:4px;margin-top:6px;color:#C7C7C7;font-size:12px}
.xm-iv-bot{display:flex;align-items:center;justify-content:space-between;margin-top:16px;padding-top:12px;border-top:1px solid rgba(255,255,255,.08)}
.xm-iv-amt{color:#C7C7C7;font-size:12px}.xm-iv-amt b{color:#fff;font:700 20px var(--sys)}
.xm-iv-acts{display:flex;align-items:center}
.xm-iv-acts button{height:28px;margin-left:8px;padding:0 12px;border-radius:16px;font:500 12px var(--sys);cursor:pointer}
.xm-iv-acts .ghost{border:1px solid rgba(255,255,255,.24);background:transparent;color:#C7C7C7}
.xm-iv-acts .go{border:0;background:#F8F8F8;color:#0A0A0A}
.xm-iv-sk{display:flex;flex-direction:column;gap:12px;padding:0 16px}`;
    document.head.appendChild(st);
  }
  const TABS = [['全部', null], ['处理中', ['ing', 'paused']], ['已开具', ['issued']], ['已驳回', ['rejected']], ['已撤回', ['cancelled']]];
  const ivChips = (sel) => `<div class="chips" data-iv-tabs>${TABS.map((t, i) => `<button type="button" class="${i === sel ? 'sel' : ''}" data-p="${i}">${esc(t[0])}</button>`).join('')}</div>`;
  const ivFoot = '<div class="ticketing-b-foot"><button class="btn secondary" data-push="invoice-titles">管理抬头</button><button class="btn primary" data-push="invoice-apply">申请开票</button></div>';
  // §7 · kobra Item + Badge (dot + word): 抬头 as the title, status · 单位/个人 · date as one line, amount trailing;
  // withdraw stays on the detail page (one action per row). affectui Card: hairline dividers, 72 pt rows.
  const IVC = { ing: '#FF9F0A', paused: '#FF9F0A', issued: '#30D158', rejected: '#FF453A', cancelled: '#8E8E93' };
  function invCard(inv) {
    const t = title(inv.title);
    const personal = t.type !== 'COMPANY';
    return P.c7.item({ cls: 'xm-iv-it', data: ` data-iv="${inv.id}" data-key="${inv.key}"`, on: { push: 'invoice-detail', params: { id: inv.id } }, icon: 'tb-doc', tint: personal ? 'rgba(48,209,88,.16)' : 'rgba(10,132,255,.16)',
      title: t.name, badge: [IVC[inv.key] || '#8E8E93', B.invoiceStatus[inv.key]], sub: `${personal ? '个人' : '单位'} · ${inv.created}`, value: B.money0(inv.total) });
  }

  const ivRecovery = (state) => (state === 'unknown'
    ? '<div class="xm-iv-rec"><b>上次的开票申请结果未确认</b><span>确认前请勿重复提交</span><button type="button" data-busy data-busy-then=\'{"state":"normal"}\'>查询结果</button></div>'
    : state === 'notfound'
      ? '<div class="xm-iv-rec"><b>暂未查到这次申请</b><span>请稍后再查，或联系客服</span><button type="button" data-busy data-busy-then=\'{"state":"normal"}\'>再查一次</button></div>'
      : '');
  P.page({
    id: 'invoice-list', title: '我的发票', area: '发票', route: '/subpackageMember/invoice/index',
    states: ['normal', 'loading', 'empty', 'filter-empty', 'error', 'signed-out', 'unavailable', 'unknown', 'notfound'],
    nav: { title: '我的发票' },
    render: ({ state }) => {
      if (state === 'signed-out') return ui.empty({ icon: 'lock', title: '登录后查看发票', action: { label: '微信登录', on: { push: 'login' } } });
      if (state === 'unavailable') return ui.empty({ icon: 'lock', title: '发票功能暂未开放' });
      if (state === 'loading') return `<div class="xm-iv-sk">${'<div class="sk" style="height:148px"></div>'.repeat(3)}</div>`;
      if (state === 'error') return ui.error({ title: '发票记录加载失败', detail: ' ', label: '重试' });
      if (state === 'empty') return ui.empty({ title: '还没有发票申请' }) + ivFoot;
      if (state === 'filter-empty') return `<div class="xm-iv">${ivChips(1)}${ui.empty({ title: '当前筛选暂无发票申请' })}</div>${ivFoot}`;
      return `<div class="xm-iv">${ivChips(0)}${ivRecovery(state)}<div data-ivlist class="c7-list xm-iv-list">${B.invoices.map(invCard).join('')}</div><div data-ivempty hidden></div></div>${ivFoot}`;
    },
    bind: (root) => {
      const tabs = root.querySelector('[data-iv-tabs]');
      const cards = root.querySelectorAll('[data-iv]');
      if (!tabs || !cards.length) return;
      const apply = (i) => {
        tabs.querySelectorAll('button').forEach((b) => b.classList.toggle('sel', Number(b.dataset.p) === i));
        const keys = TABS[i][1];
        let n = 0;
        cards.forEach((c) => {
          const on = !keys || keys.includes(c.dataset.key);
          c.hidden = !on;
          if (on) n += 1;
        });
        const em = root.querySelector('[data-ivempty]');
        if (!em) return;
        em.hidden = n > 0;
        em.innerHTML = n ? '' : ui.empty({ title: '当前筛选暂无发票申请' });
      };
      tabs.querySelectorAll('button').forEach((b) => b.addEventListener('click', () => apply(Number(b.dataset.p))));
    },
  });

  /* ======================= 申请开票 invoice-apply ======================= */
  if (typeof document !== 'undefined' && !document.getElementById('xm-ap')) {
    const st = document.createElement('style');
    st.id = 'xm-ap';
    st.textContent = `
.xm-ap{padding:8px 16px 24px}
.xm-ap-set{display:flex;align-items:center;justify-content:space-between;min-height:44px;font:600 16px var(--sys);cursor:pointer}
.xm-ap-title{margin:0 0 8px;padding:12px;border-radius:16px;background:#1C1C1E;cursor:pointer}
.xm-ap-title b{display:block;font:600 16px var(--sys)}
.xm-ap-title span{display:block;margin-top:4px;color:#C7C7C7;font-size:12px}`;
    document.head.appendChild(st);
  }
  const GROUPS = [
    { id: 'g1', name: '外滩夜行俱乐部', rows: [{ id: 'o1', name: '外滩夜行 · 成人票', amount: 126 }] },
    { id: 'g2', name: '城瘾官方', rows: [{ id: 'o5', name: '中年的一天 · 成人票', amount: 39 }, { id: 'o3x', name: '街头寻味猎人 · 单人票', amount: 39 }, { id: 'o10', name: '城市相机 · 胶片包', amount: 25 }] },
    { id: 'g3', name: '', blocked: true, rows: [{ id: 'o4', name: '高温末日逃生 · 成人票', amount: 59 }] },
  ];
  const AP = { title: 'h1', sel: {}, issuer: null };
  function apTotals() { let n = 0; let t = 0; GROUPS.forEach((g) => g.rows.forEach((r) => { if (AP.sel[r.id]) { n++; t += r.amount; } })); return { n, t }; }
  const apBack = () => {
    P.nav.pop();
    setTimeout(() => { const top = B.top(); if (!top || top.dataset.page !== 'invoice-list') P.nav.push('invoice-list'); }, 40);
  };
  P.page({
    id: 'invoice-apply', title: '申请开票', area: '发票', route: '/subpackageMember/invoice-apply/index',
    states: ['normal', 'loading', 'error', 'signed-out', 'unavailable', 'no-title', 'empty', 'submitting', 'failed', 'max', 'unknown'],
    large: false,
    nav: { title: '申请开票' },
    sheets: {
      pick: () => ({ html: `<h4>选择发票抬头</h4>${B.titles.length ? `<div class="group">${B.titles.map((t) => `<div class="ticketing-b-tcell sel" data-tb="ap-title" data-id="${t.id}" role="radio" aria-checked="${AP.title === t.id}"><div class="tx"><b>${esc(t.name)}</b><span>${esc(B.titleLine(t))}</span></div>${AP.title === t.id ? I('check', 18).replace('<svg', '<svg class="ck"') : ''}</div>`).join('')}</div>` : ui.empty({ title: '还没有发票抬头' })}<div class="pad" style="margin-top:16px"><button class="btn primary" data-push="invoice-titles">管理发票抬头</button></div>` }),
    },
    render: ({ state, params }) => {
      if (state === 'signed-out') return ui.empty({ icon: 'lock', title: '登录后申请开票', action: { label: '微信登录', on: { push: 'login' } } });
      if (state === 'unavailable') return ui.empty({ icon: 'lock', title: '发票功能暂未开放' });
      if (state === 'loading') return `<div class="pad gap12"><div class="sk" style="height:84px"></div><div class="sk" style="height:200px"></div></div>`;
      if (state === 'error') return ui.error({ title: '开票信息加载失败', detail: ' ', label: '重试' });
      if (params.order && !Object.keys(AP.sel).length) { AP.sel.o1 = true; AP.issuer = 'g1'; }
      const t = state === 'no-title' ? null : title(AP.title);
      const titleBlock = t
        ? `<div class="xm-ap-title" data-sheet="pick"><b>${esc(t.name)}</b><span>${esc(B.titleLine(t))}</span></div>`
        : '<div class="xm-iv-rec"><b>还没有发票抬头</b><button type="button" data-push="invoice-title-edit">新增抬头</button></div>';
      const chosen = Object.values(AP.sel).some(Boolean);
      const groups = state === 'empty' ? ui.empty({ title: '暂无可开票订单' }) : GROUPS.map((g) => {
        const showAll = !g.blocked && (!chosen || AP.issuer === g.id);
        return `<div class="ticketing-b-grph"><span>${g.blocked ? '暂不可申请' : '开票单位 · ' + esc(g.name)}</span>${showAll ? `<button type="button" data-tb="ap-all" data-g="${g.id}">全选本单位</button>` : ''}</div>
          <div class="ticketing-b-rows">${g.rows.map((r) => `<div class="ticketing-b-pick${AP.sel[r.id] ? ' on' : ''}${g.blocked ? ' blocked' : ''}" data-tb="ap-row" data-id="${r.id}" data-g="${g.id}" role="checkbox" aria-checked="${!!AP.sel[r.id]}">${I(AP.sel[r.id] ? 'tb-radio-on' : 'tb-radio', 22)}<span class="nm">${esc(r.name)}</span><span class="am">${B.money0(r.amount)}</span></div>`).join('')}</div>`;
      }).join('');
      const { n, total } = (() => { const x = apTotals(); return { n: x.n, total: x.t }; })();
      const locked = state === 'max' || state === 'failed' || state === 'unknown';
      const err = state === 'max' ? '<div class="xm-iv-rec"><b>一次最多合并 50 笔订单</b><button type="button" data-tb="ap-reset">重新选择</button></div>'
        : state === 'failed' ? '<div class="xm-iv-rec"><b>申请未提交</b><span>订单有变化，请重新选择</span><button type="button" data-tb="ap-reset">重新选择</button></div>'
        : state === 'unknown' ? '<div class="xm-iv-rec"><b>这次申请结果未确认</b><span>确认前请勿重复提交</span><button type="button" data-tb="ap-query">查询结果</button></div>' : '';
      const amount = state === 'empty' ? '' : `<div class="ticketing-b-sec">开票金额</div><div class="ticketing-b-rows"><div class="ticketing-b-row"><span>已选订单</span><span data-apn>${n} 笔</span></div><div class="ticketing-b-row total"><span>总计</span><span data-apt>${B.money0(total)}</span></div></div>`;
      return `<div class="xm-ap"><div class="xm-ap-set" data-sheet="pick"><span>发票抬头</span>${I('chev', 16)}</div>${titleBlock}${groups}${amount}${err}</div>
        <div class="ticketing-b-foot"><button class="btn primary${state === 'submitting' ? ' busy' : ''}" data-tb="ap-submit"${(locked || !t || !n) && state !== 'submitting' ? ' disabled' : ''}>${state === 'submitting' ? '' : '提交申请'}</button></div>`;
    },
    bind: (root, ctx) => {
      if (ctx.state === 'submitting') { setTimeout(() => { if (B.alive(root)) apBack(); }, 800); return; }
      const sync = () => {
        const { n, t } = apTotals();
        const a = root.querySelector('[data-apn]'); if (a) a.textContent = n + ' 笔';
        const b = root.querySelector('[data-apt]'); if (b) b.textContent = B.money0(t);
        const chosen = Object.values(AP.sel).some(Boolean);
        root.querySelectorAll('[data-tb="ap-all"]').forEach((btn) => { btn.hidden = chosen && AP.issuer !== btn.dataset.g; });
        root.querySelectorAll('[data-tb="ap-row"]').forEach((r) => { const on = !!AP.sel[r.dataset.id]; r.classList.toggle('on', on); r.setAttribute('aria-checked', String(on)); const svg = r.querySelector('svg'); if (svg) svg.outerHTML = I(on ? 'tb-radio-on' : 'tb-radio', 22); });
        const btn = root.querySelector('[data-tb="ap-submit"]');
        if (btn) btn.disabled = !n || ctx.state === 'no-title' || ['max', 'failed', 'unknown'].includes(ctx.state);
      };
      B.act('ap-row', (el) => {
        const g = el.dataset.g;
        if (g === 'g3') { P.toast('开票单位开通后可申请'); return; }
        if (AP.issuer && AP.issuer !== g && Object.values(AP.sel).some(Boolean)) { P.toast('不同开票单位需分开申请'); return; }
        AP.sel[el.dataset.id] = !AP.sel[el.dataset.id]; AP.issuer = Object.values(AP.sel).some(Boolean) ? g : null; sync();
      });
      B.act('ap-all', (el) => {
        const g = GROUPS.find((x) => x.id === el.dataset.g);
        if (!g || g.blocked) return;
        if (AP.issuer && AP.issuer !== g.id && Object.values(AP.sel).some(Boolean)) { P.toast('不同开票单位需分开申请'); return; }
        const allOn = g.rows.every((r) => AP.sel[r.id]);
        g.rows.forEach((r) => { AP.sel[r.id] = !allOn; }); AP.issuer = allOn ? null : g.id; sync();
      });
      B.act('ap-title', (el) => { AP.title = el.dataset.id; P.closeOverlays(); P.nav.setState(ctx.state === 'no-title' ? 'normal' : ctx.state); });
      B.act('ap-reset', () => { AP.sel = {}; AP.issuer = null; P.nav.setState('normal'); });
      B.act('ap-query', () => apBack());
      B.act('ap-submit', () => { if (!apTotals().n || ctx.state === 'no-title') return; P.nav.setState('submitting'); });
      sync();
    },
  });

  /* ======================= 发票详情 invoice-detail ======================= */
  if (typeof document !== 'undefined' && !document.getElementById('xm-id')) {
    const st = document.createElement('style');
    st.id = 'xm-id';
    st.textContent = `
.xm-id{padding:0 16px 24px}
.xm-id-note{margin-top:16px;padding:14px 16px;border-radius:20px;background:#1C1C1E}
.xm-id-note .h{display:flex;align-items:center;gap:12px}
.xm-id-note b{flex:1;font:600 14px var(--sys)}
.xm-id-note .tag{font:600 12px var(--sys);color:#A8A8A8}
.xm-id-note .tag.warn{color:#D58300}.xm-id-note .tag.ok{color:#22C55E}.xm-id-note .tag.info{color:#4C86FF}
.xm-id-note p{margin:8px 0 0;color:#A8A8A8;font-size:12px}
.xm-id-sec{margin:24px 0 12px;font:600 17px var(--sys)}
.xm-id-card{padding:0 16px;border-radius:20px;background:#1C1C1E}
.xm-id-row{display:flex;align-items:flex-start;gap:12px;padding:14px 0;border-bottom:1px solid rgba(255,255,255,.08)}
.xm-id-row:last-child{border-bottom:0}
.xm-id-row .k{flex:none;color:#A8A8A8;font:500 12px var(--sys)}
.xm-id-row .v{flex:1;min-width:0;text-align:right;color:#F8F8F8;font:500 12px var(--sys);word-break:break-all}
.xm-id-row.total .k{color:#F8F8F8;font-weight:600;font-size:12px}
.xm-id-row.total .v{font:600 17px var(--sys)}
.xm-id-acts{display:flex;flex-direction:column;gap:8px;margin:16px 0 12px}
.xm-id-acts button{height:32px;border-radius:12px;font:600 12px var(--sys);cursor:pointer}
.xm-id-acts .danger{color:#E5484D;background:transparent;border:1px solid #E5484D}
.xm-id-acts .solid{color:#0A0A0A;background:#F8F8F8;border:0}`;
    document.head.appendChild(st);
  }
  const STATE_KEY = { issued: 'issued', rejected: 'rejected', paused: 'paused', cancelled: 'cancelled' };
  const NOTICE = {
    ing: ['发票开具中', '开具中', 'info'],
    issued: ['发票已开具', '已开具', 'ok'],
    rejected: ['申请被驳回', '已驳回', ''],
    paused: ['开票已暂停', '退款核对中', 'warn'],
    cancelled: ['申请已撤回', '已撤回', ''],
  };
  P.page({
    id: 'invoice-detail', title: '发票详情', area: '发票', route: '/subpackageMember/invoice-detail/index',
    states: ['normal', 'issued', 'rejected', 'paused', 'cancelled', 'cancel-pending', 'loading', 'error', 'signed-out', 'unavailable', 'missing-param'],
    nav: { title: '发票详情' },
    render: ({ state, params }) => {
      if (state === 'missing-param') return ui.empty({ icon: 'info', title: '链接已失效', action: { label: '返回', on: { back: '' } } });
      if (state === 'signed-out') return ui.empty({ icon: 'lock', title: '登录后查看发票', action: { label: '微信登录', on: { push: 'login' } } });
      if (state === 'unavailable') return ui.empty({ icon: 'lock', title: '发票功能暂未开放' });
      if (state === 'loading') return `<div class="pad gap12"><div class="sk" style="height:72px"></div><div class="sk" style="height:160px"></div></div>`;
      if (state === 'error') return ui.error({ title: '发票申请加载失败', detail: ' ', label: '重试' });
      const base = B.invoices.find((x) => x.id === params.id) || B.invoices[0];
      const key = STATE_KEY[state] || base.key;
      const inv = Object.assign({}, base, key === 'issued' && !base.invoiceNo ? { invoiceNo: '26312000000041183572', issued: '12月11日 10:22' } : {}, key === 'rejected' && !base.reason ? { reason: '抬头名称与付款人信息不一致，请核对后重新申请' } : {});
      const t = title(inv.title);
      const pend = state === 'cancel-pending';
      const banner = pend ? ['撤回结果未确认', '待确认', 'warn'] : NOTICE[key];
      const row = (k, v, total) => `<div class="xm-id-row${total ? ' total' : ''}"><span class="k">${k}</span><span class="v">${v}</span></div>`;
      const submitted = (key === 'ing' ? base.status : inv.status) === 'SUBMITTED' && key === 'ing' && !pend;
      return `<div class="xm-id"><div class="xm-id-note"><div class="h"><b>${banner[0]}</b><span class="tag ${banner[2]}">${banner[1]}</span></div>${key === 'rejected' && !pend && inv.reason ? `<p>驳回原因：${esc(inv.reason)}</p>` : ''}</div>
        <div class="xm-id-sec">发票信息</div><div class="xm-id-card">${row('发票抬头', esc(t.name))}${row('抬头类型', t.type === 'COMPANY' ? '单位' : '个人')}${t.masked ? row('税号', esc(t.masked)) : ''}${row('开票单位', esc(inv.issuer))}${key === 'issued' && inv.invoiceNo ? row('发票号', esc(inv.invoiceNo)) : ''}${key === 'issued' && inv.issued ? row('开具时间', esc(inv.issued)) : ''}</div>
        <div class="xm-id-sec">包含订单</div><div class="xm-id-card">${inv.orders.map((o) => row(esc(o.t), B.money0(o.a))).join('')}${row('开票金额', B.money0(inv.total), true)}</div>
        <div class="xm-id-acts">
          ${submitted ? `<button type="button" class="danger"${A({ dialog: withdrawDialog(inv) })}>撤回申请</button>` : ''}
          ${key === 'rejected' && !pend ? '<button type="button" class="solid" data-push="invoice-apply">重新申请</button>' : ''}
          ${pend ? '<button type="button" class="solid" data-busy data-busy-then=\'{"state":"cancelled"}\'>刷新</button>' : ''}
          <button type="button" class="solid" data-toast="正在打开客服">联系客服</button>
        </div></div>`;
    },
    bind: (root, ctx) => { root.__tbState = ctx.state; },
  });

  /* ======================= 发票抬头 invoice-titles ======================= */
  if (typeof document !== 'undefined' && !document.getElementById('xm-tt')) {
    const st = document.createElement('style');
    st.id = 'xm-tt';
    st.textContent = `
.xm-tt{padding:0 16px 16px}
.xm-tt-li{display:flex;align-items:center;gap:12px;padding:14px 0;border-bottom:1px solid rgba(255,255,255,.08)}
.xm-tt-li .tx{flex:1;min-width:0}
.xm-tt-li b{display:block;font:600 16px var(--sys)}
.xm-tt-li .sub{display:block;margin-top:4px;color:#C7C7C7;font-size:12px}
.xm-tt-li .ed{border:0;background:none;color:#F8F8F8;font:600 14px var(--sys);cursor:pointer}
.xm-tt-li .ed:disabled{opacity:.4;cursor:default}
.xm-tt-li .del{width:32px;height:32px;padding:0;border:0;background:none;color:#C7C7C7;cursor:pointer}`;
    document.head.appendChild(st);
  }
  P.page({
    id: 'invoice-titles', title: '发票抬头', area: '发票', route: '/subpackageMember/invoice-titles/index',
    states: ['normal', 'loading', 'empty', 'error', 'signed-out', 'unavailable', 'unknown'],
    nav: { title: '发票抬头' },
    render: ({ state }) => {
      if (state === 'signed-out') return ui.empty({ icon: 'lock', title: '登录后管理发票抬头', action: { label: '微信登录', on: { push: 'login' } } });
      if (state === 'unavailable') return ui.empty({ icon: 'lock', title: '发票功能暂未开放' });
      const pend = state === 'unknown' ? '<div class="xm-iv-rec"><b>上次保存结果未确认</b><span>确认前请勿修改抬头</span><button type="button" data-busy data-busy-then=\'{"state":"normal"}\'>查询结果</button></div>' : '';
      const foot = `<div class="ticketing-b-foot"><button class="btn primary"${state === 'unknown' ? ' disabled' : ''} data-push="invoice-title-edit">新增发票抬头</button></div>`;
      if (state === 'loading') return `<div class="xm-iv-sk">${'<div class="sk" style="height:64px"></div>'.repeat(3)}</div>`;
      if (state === 'error') return ui.error({ title: '发票抬头加载失败', detail: ' ', label: '重试' });
      if (state === 'empty' || !B.titles.length) return `<div class="xm-tt">${pend}</div>` + ui.empty({ title: '还没有发票抬头' }) + foot;
      const lock = state === 'unknown' ? ' disabled' : '';
      return `<div class="xm-tt">${pend}${B.titles.map((t) => `<div class="xm-tt-li" data-tt="${t.id}"><div class="tx"><b>${esc(t.name)}</b><span class="sub">${esc(B.titleLine(t))}</span></div><button type="button" class="ed"${lock}${A({ push: 'invoice-title-edit', params: { id: t.id }, pstate: 'edit' })}>编辑</button><button type="button" class="del" aria-label="删除${esc(t.name)}"${A({ dialog: { title: '删除发票抬头', msg: '删除后不影响已提交的申请。', ok: '删除', danger: true, cancel: '取消', then: { tb: 'tt-del', id: t.id } } })}>${I('xmark', 16)}</button></div>`).join('')}</div>${foot}`;
    },
    bind: (root, ctx) => {
      B.act('tt-del', (el, d) => {
        const i = B.titles.findIndex((t) => t.id === d.id);
        if (i >= 0) B.titles.splice(i, 1);
        if (B.alive(root)) P.nav.setState(ctx.state);
      });
    },
  });

  /* ======================= 新增与编辑发票抬头 invoice-title-edit ======================= */
  if (typeof document !== 'undefined' && !document.getElementById('xm-te')) {
    const st = document.createElement('style');
    st.id = 'xm-te';
    st.textContent = `
.xm-te{padding:0 16px 24px}
.xm-te-li{display:flex;align-items:center;gap:12px;min-height:52px;border-bottom:1px solid rgba(255,255,255,.08)}
.xm-te-li .k{flex:none;width:88px;font-size:14px}
.xm-te-li .k i{color:#E5484D;font-style:normal}
.xm-te-li .v{flex:1;min-width:0}
.xm-te-li input{width:100%;border:0;background:transparent;color:#F8F8F8;font:400 14px var(--sys);outline:none}
.xm-te-li .seg{margin:8px 0}`;
    document.head.appendChild(st);
  }
  const TE = {};
  const teBack = () => {
    P.nav.pop();
    setTimeout(() => {
      const top = B.top();
      if (top && top.dataset.page === 'invoice-titles') P.nav.setState('normal');
      else P.nav.push('invoice-titles');
    }, 450);
  };
  P.page({
    id: 'invoice-title-edit', title: '发票抬头', area: '发票', route: '/subpackageMember/invoice-title-edit/index',
    states: ['normal', 'edit', 'loading', 'error', 'signed-out', 'unavailable', 'submitting', 'failed', 'unknown'],
    nav: { title: '发票抬头' },
    render: ({ state, params }) => {
      if (state === 'signed-out') return ui.empty({ icon: 'lock', title: '登录后管理发票抬头', action: { label: '微信登录', on: { push: 'login' } } });
      if (state === 'unavailable') return ui.empty({ icon: 'lock', title: '发票功能暂未开放' });
      if (state === 'loading') return `<div class="pad gap12"><div class="sk" style="height:120px"></div><div class="sk" style="height:120px"></div></div>`;
      if (state === 'error') return ui.error({ title: '发票抬头加载失败', detail: ' ', label: '重试' });
      const editing = state === 'edit' || (params.id && state !== 'normal');
      const src = editing ? title(params.id || 'h1') : null;
      const teKey = (editing ? 'e' : 'n') + (params.id || '');
      if (TE.key !== teKey) { TE.key = teKey; TE.id = src ? src.id : ''; TE.type = src ? src.type : 'COMPANY'; TE.name = src ? src.name : ''; TE.tax = ''; TE.def = src ? !!src.def : !B.titles.length; }
      const lock = state === 'submitting' || state === 'unknown';
      const company = TE.type === 'COMPANY';
      const err = state === 'unknown'
        ? '<div class="xm-iv-rec"><b>保存结果未确认</b><span>确认前请勿重复保存</span><button type="button" data-tb="te-query">查询结果</button></div>'
        : state === 'failed'
          ? '<div class="xm-iv-rec"><b>发票抬头未保存</b><span>请重新填写完整税号，不能使用掩码</span><button type="button" data-tb="te-save">重试</button></div>'
          : '<div class="xm-iv-rec" data-te-err hidden><b>发票抬头未保存</b><span></span><button type="button" data-tb="te-save">重试</button></div>';
      if (!document.getElementById('xm-te-c7')) { const st = document.createElement('style'); st.id = 'xm-te-c7'; st.textContent = '.xm-te .c7-field{margin:0 0 20px}.xm-te{padding:8px 20px 0}.xm-te-def{border-radius:14px;background:#1C1C1E;padding:0 16px;min-height:56px}'; document.head.appendChild(st); }
      return `<div class="xm-te">
        <!-- §7 · kobra Form / Input, affectui Form Field: label above, filled field with focus ring, helper line; type = iOS segmented control -->
        <div class="c7-field"><label>抬头类型<i>*</i></label>${ui.seg(['单位', '个人'], company ? 0 : 1)}</div>
        <div class="c7-field"><label for="te-name">抬头名称<i>*</i></label><div class="c7-box"><input id="te-name" class="c7-in" data-te="name" type="text" maxlength="100" placeholder="${company ? '与营业执照一致' : '个人姓名'}" value="${esc(TE.name)}"${lock ? ' disabled' : ''}></div><div class="c7-help"><span></span><span class="c7-cnt">${TE.name.length}/100</span></div></div>
        <div class="c7-field" data-taxf${company ? '' : ' hidden'}><label for="te-tax">税号<i>*</i></label><div class="c7-box"><input id="te-tax" class="c7-in" data-te="tax" type="text" maxlength="20" autocapitalize="characters" placeholder="${editing ? '重新填写完整税号' : '15–20 位'}" value="${esc(TE.tax)}"${lock ? ' disabled' : ''}></div><div class="c7-help"><span>${editing ? '已保存的税号不显示，请重新填写' : '统一社会信用代码'}</span><span class="c7-cnt">${TE.tax.length}/20</span></div></div>
        <div class="xm-te-li xm-te-def"><div class="k">设为默认</div><div class="v" style="display:flex;justify-content:flex-end"><button type="button" class="toggle${TE.def ? ' on' : ''}" data-tb="te-def" aria-label="设为默认" aria-pressed="${TE.def}"${lock ? ' disabled' : ''}></button></div></div>
        ${err}</div>
        <div class="ticketing-b-foot"><button class="btn primary${state === 'submitting' ? ' busy' : ''}" data-tb="te-save"${lock ? ' disabled' : ''}>${state === 'submitting' ? '' : '保存'}</button></div>`;
    },
    bind: (root, ctx) => {
      if (ctx.state === 'submitting') {
        setTimeout(() => {
          if (!B.alive(root)) return;
          const src = TE.id && B.titles.find((t) => t.id === TE.id);
          const masked = TE.tax ? TE.tax.slice(0, 4) + '********' + TE.tax.slice(-4) : '';
          if (TE.def) B.titles.forEach((t) => { t.def = false; });
          if (src) Object.assign(src, { type: TE.type, name: TE.name.trim(), masked: TE.type === 'COMPANY' ? masked : undefined, def: TE.def });
          else B.titles.push({ id: 'h' + Date.now(), type: TE.type, name: TE.name.trim(), masked: TE.type === 'COMPANY' ? masked : undefined, def: TE.def });
          TE.key = null;
          teBack();
        }, 800);
        return;
      }
      const btn = root.querySelector('.ticketing-b-foot [data-tb="te-save"]');
      if (!btn) return;
      const taxOk = () => TE.type !== 'COMPANY' || /^[0-9A-Z]{15,20}$/.test(TE.tax);
      const nameOk = () => { const n = TE.name.trim(); return n.length > 0 && n.length <= 100; };
      const showErr = (sub) => {
        const box = root.querySelector('[data-te-err]');
        if (!box) return;
        box.hidden = false;
        const s = box.querySelector('span');
        if (s) s.textContent = sub;
      };
      const sync = () => { btn.disabled = ctx.state === 'unknown' || ctx.state === 'submitting'; };
      root.querySelectorAll('[data-te]').forEach((inp) => inp.addEventListener('input', () => {
        if (inp.dataset.te === 'tax') { inp.value = inp.value.toUpperCase().replace(/[^0-9A-Z]/g, '').slice(0, 20); TE.tax = inp.value; }
        else TE.name = inp.value;
        sync();
      }));
      root.querySelectorAll('[data-seg] button').forEach((b) => b.addEventListener('click', () => {
        if (ctx.state === 'unknown') return;
        TE.type = b.dataset.p === '0' ? 'COMPANY' : 'PERSONAL';
        if (TE.type !== 'COMPANY') TE.tax = '';
        const tax = root.querySelector('[data-taxf]');
        if (tax) tax.hidden = TE.type !== 'COMPANY';
        sync();
      }));
      B.act('te-def', (el) => { if (el.disabled) return; TE.def = !TE.def; el.classList.toggle('on', TE.def); el.setAttribute('aria-pressed', String(TE.def)); });
      B.act('te-save', () => {
        if (ctx.state === 'unknown') return;
        if (!nameOk()) { const f = root.querySelector('#te-name'); if (f) f.closest('.c7-field').classList.add('err'); showErr('请填写有效的抬头名称（最多100字）'); return; }
        if (!taxOk()) { const f = root.querySelector('#te-tax'); if (f) f.closest('.c7-field').classList.add('err'); showErr('请重新填写完整税号，不能使用掩码'); return; }
        P.nav.setState('submitting');
      });
      B.act('te-query', () => teBack());
      sync();
    },
  });
})(window.Proto);
