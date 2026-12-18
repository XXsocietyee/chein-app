/* ticketing-b · 发票: 我的发票 (invoice), 申请开票 (invoice-apply), 发票详情 (invoice-detail), 发票抬头 (invoice-titles),
   新增与编辑发票抬头 (invoice-title-edit). Copy is verbatim from subpackageMember/invoice*. */
(function (P) {
  const B = P.ticketingB;
  const { ui } = P;
  const I = P.icon;
  const A = ui.attrs;
  const esc = P.esc;
  const title = (id) => B.titles.find((t) => t.id === id) || B.titles[0];
  const signed = (t) => ui.signedOut({ title: t, detail: '登录后同步你的开票记录' }).replace('>登录<', '>微信登录<');
  const unavailable = () => ui.empty({ icon: 'lock', title: '发票功能暂未开放', detail: '当前城市或身份暂不支持线上开票', action: { label: '联系客服', primary: false, on: { sheet: 'cs' } } });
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
  function invCard(inv) {
    const t = title(inv.title);
    const personal = t.type !== 'COMPANY';
    return `<div class="xm-iv-card" data-iv="${inv.id}" data-key="${inv.key}"${A({ push: 'invoice-detail', params: { id: inv.id } })}>
      <div class="xm-iv-top"><span class="k">发票申请</span><span class="xm-iv-st ${inv.key}">${B.invoiceStatus[inv.key]}</span></div>
      <div class="xm-iv-mode"><span class="xm-iv-tag${personal ? ' green' : ''}">${personal ? '个人' : '单位'}</span><span class="xm-iv-no">${esc(t.masked || '个人抬头')}</span></div>
      <div class="xm-iv-name">${esc(t.name)}</div>
      <div class="xm-iv-ln">${I('clock', 12)}申请于 ${esc(inv.created)}</div>
      <div class="xm-iv-ln">${I('tb-doc', 12)}${esc(inv.issuer)} · ${inv.orders.length} 笔订单</div>
      <div class="xm-iv-bot"><span class="xm-iv-amt">开票金额：<b>${B.money0(inv.total)}</b></span><span class="xm-iv-acts">${inv.status === 'SUBMITTED' ? `<button type="button" class="ghost"${A({ dialog: withdrawDialog(inv) })}>撤回申请</button>` : ''}<button type="button" class="go"${A({ push: 'invoice-detail', params: { id: inv.id } })}>查看详情</button></span></div></div>`;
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
      return `<div class="xm-iv">${ivChips(0)}${ivRecovery(state)}<div data-ivlist>${B.invoices.map(invCard).join('')}</div><div data-ivempty hidden></div></div>${ivFoot}`;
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
    { id: 'g2', name: '城瘾官方', rows: [{ id: 'o5', name: '中年的一天 · 成人票', amount: 39 }, { id: 'o3x', name: '街头寻味猎人 · 单人通行证', amount: 39 }, { id: 'o10', name: '城市相机 · 胶片包', amount: 25 }] },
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
  const STATE_KEY = { issued: 'issued', rejected: 'rejected', paused: 'paused', cancelled: 'cancelled' };
  P.page({
    id: 'invoice-detail', title: '发票详情', area: '发票', route: '/subpackageMember/invoice-detail/index',
    states: ['normal', 'issued', 'rejected', 'paused', 'cancelled', 'cancel-pending', 'loading', 'error', 'signed-out', 'unavailable', 'missing-param'],
    refs: { 'signed-out': 'D12h-invoice-detail-login' },
    nav: { title: '' },
    sheets: {
      cs: B.csSheet,
      send: () => `<h4>发送电子发票</h4><div class="field"><label>邮箱</label><input type="email" value="tanxz@example.com" aria-label="邮箱"></div><div class="pad"><button class="btn primary" data-busy data-busy-then='{"toast":"已发送到邮箱"}'>发送</button></div>`,
    },
    render: ({ state, params }) => {
      const head = `<div class="ticketing-b-lt">发票详情</div>`;
      if (state === 'missing-param') return head + ui.empty({ icon: 'warn', title: '缺少发票信息', detail: '链接不完整，请从「我的发票」重新打开', action: { label: '返回', on: { back: '' } } });
      if (state === 'signed-out') return head + signed('登录后查看发票');
      if (state === 'unavailable') return head + unavailable();
      if (state === 'loading') return head + `<div class="pad gap12"><div class="sk" style="height:70px"></div><div class="sk" style="height:180px"></div><div class="sk" style="height:120px"></div></div>`;
      if (state === 'error') return head + ui.error({ title: '发票申请加载失败' });
      const base = B.invoices.find((x) => x.id === params.id) || B.invoices[0];
      const key = STATE_KEY[state] || base.key;
      const inv = Object.assign({}, base, key === 'issued' && !base.invoiceNo ? { invoiceNo: '26312000000041183572', issued: '12月11日 10:22' } : {}, key === 'rejected' && !base.reason ? { reason: '抬头名称与付款人信息不一致，请核对后重新申请' } : {});
      const t = title(inv.title);
      const pend = state === 'cancel-pending';
      const banner = pend ? ['撤回结果未确认', '待确认', 'warn'] : { ing: ['发票开具中', '开具中', 'warn'], issued: ['发票已开具', '已开具', 'ok'], rejected: ['申请被驳回', '已驳回', 'err'], paused: ['开票已暂停', '退款核对中', 'warn'], cancelled: ['申请已撤回', '已撤回', 'mute'] }[key];
      const r = (k, v, on) => `<div class="ticketing-b-row${on ? ' tap' : ''}"${on ? A(on) : ''}><span>${k}</span><span>${v}</span></div>`;
      const submitted = key === 'ing' && !pend;
      return `${head}<div class="ticketing-b-notice" style="margin-top:0"><div class="h"><b>${banner[0]}</b><span class="ticketing-b-pill ${banner[2] === 'mute' ? '' : banner[2]}">${banner[1]}</span></div>${key === 'rejected' ? `<p>驳回原因：${esc(inv.reason)}</p>` : key === 'paused' ? '<p>本单有退款在处理，核对完成后继续开票</p>' : pend ? '<p>撤回请求已发出，结果确认前请勿重复操作</p>' : ''}</div>
        <div class="ticketing-b-sec">发票信息</div><div class="ticketing-b-rows">${r('发票抬头', esc(t.name), { push: 'invoice-titles' })}${r('抬头类型', t.type === 'COMPANY' ? '单位' : '个人')}${t.masked ? r('税号', esc(t.masked)) : ''}${r('开票单位', esc(inv.issuer))}${key === 'issued' ? r('发票号', `${inv.invoiceNo} ${I('tb-copy', 12)}`, { tb: 'copy', text: inv.invoiceNo, label: '发票号已复制' }) + r('开具时间', esc(inv.issued)) : ''}</div>
        <div class="ticketing-b-sec">包含订单</div><div class="ticketing-b-rows">${inv.orders.map((o) => r(esc(o.t), B.money0(o.a), { push: 'order-detail', params: { id: 'o1' } })).join('')}<div class="ticketing-b-row total"><span>开票金额</span><span>${B.money0(inv.total)}</span></div></div>
        <div class="ticketing-b-sec2">
          ${key === 'issued' ? `<div class="pair"><button class="btn primary" data-toast="已保存 PDF 到「文件」">${I('tb-doc', 16)}下载 PDF</button><button class="btn secondary" data-sheet="send">发送到邮箱</button></div>` : ''}
          ${submitted ? `<button class="btn danger"${A({ dialog: withdrawDialog(inv) })}>撤回申请</button>` : ''}
          ${key === 'rejected' && !pend ? '<button class="btn primary" data-push="invoice-apply">重新申请</button>' : ''}
          ${pend ? `<button class="btn primary" data-busy data-busy-then='{"state":"cancelled","toast":"已确认撤回"}'>刷新</button>` : ''}
          <button class="btn secondary" data-sheet="cs">联系客服</button></div><div style="height:40px"></div>`;
    },
    bind: (root, ctx) => { root.__tbState = ctx.state; },
  });

  /* ======================= 发票抬头 invoice-titles ======================= */
  P.page({
    id: 'invoice-titles', title: '发票抬头', area: '发票', route: '/subpackageMember/invoice-titles/index',
    states: ['normal', 'loading', 'empty', 'error', 'signed-out', 'unavailable', 'unknown'],
    nav: { title: '' },
    sheets: { cs: B.csSheet },
    render: ({ state }) => {
      const head = `<div class="ticketing-b-lt">发票抬头</div>`;
      if (state === 'signed-out') return head + signed('登录后管理发票抬头');
      if (state === 'unavailable') return head + unavailable();
      const pend = state === 'unknown' ? `<div class="banner">${I('warn', 16)}<span>上次保存结果未确认<br><small>确认前请勿修改抬头</small></span><button class="link" style="margin-left:auto" data-busy data-busy-then='{"state":"normal","toast":"已确认保存"}'>查询结果</button></div>` : '';
      const foot = `<div class="ticketing-b-foot"><button class="btn primary"${state === 'unknown' ? ' disabled' : ''} data-push="invoice-title-edit">新增发票抬头</button></div>`;
      if (state === 'loading') return head + ui.skeleton('list');
      if (state === 'error') return head + ui.error({ title: '发票抬头加载失败' });
      if (state === 'empty' || !B.titles.length) return head + pend + ui.empty({ icon: 'tb-doc', title: '还没有发票抬头', detail: '添加后申请开票时可直接选择' }) + foot;
      return `${head}${pend}<div class="ticketing-b-rows">${B.titles.map((t) => `<div class="ticketing-b-tcell" data-tt="${t.id}"><div class="tx"${A({ push: 'invoice-title-edit', params: { id: t.id }, pstate: 'edit' })}><b>${esc(t.name)}</b><span>${esc(B.titleLine(t))}</span></div><button class="ed"${A({ push: 'invoice-title-edit', params: { id: t.id }, pstate: 'edit' })}>编辑</button><button class="del" aria-label="删除 ${esc(t.name)}"${A({ dialog: { title: '删除发票抬头', msg: '删除后不影响已提交的申请。', ok: '删除', danger: true, cancel: '取消', then: { tb: 'tt-del', id: t.id, toast: '已删除' } } })}>${I('xmark', 15)}</button></div>`).join('')}</div>
        <div class="group-foot">默认抬头会在申请开票时自动选中</div>${foot}`;
    },
    bind: (root, ctx) => {
      B.act('tt-del', (el, d) => {
        const row = root.querySelector(`[data-tt="${d.id}"]`);
        const i = B.titles.findIndex((t) => t.id === d.id);
        if (i >= 0) B.titles.splice(i, 1);
        if (row) { row.classList.add('ticketing-b-out'); setTimeout(() => { if (B.alive(root)) P.nav.setState(ctx.state); }, 320); }
      });
    },
  });

  /* ======================= 新增与编辑发票抬头 invoice-title-edit ======================= */
  const TE = {};
  P.page({
    id: 'invoice-title-edit', title: '发票抬头', area: '发票', route: '/subpackageMember/invoice-title-edit/index',
    states: ['normal', 'edit', 'loading', 'error', 'signed-out', 'unavailable', 'submitting', 'failed', 'unknown'],
    sheets: { cs: B.csSheet },
    nav: (ctx) => ({ title: '', right: ctx.state === 'edit' ? [{ icon: 'trash', label: '删除抬头', on: { dialog: { title: '删除发票抬头', msg: '删除后不影响已提交的申请。', ok: '删除', danger: true, cancel: '取消', then: { tb: 'te-del', id: ctx.params.id || 'h1', toast: '已删除' } } } }] : [] }),
    render: ({ state, params }) => {
      const head = `<div class="ticketing-b-lt">${state === 'edit' || params.id ? '编辑发票抬头' : '新增发票抬头'}</div>`;
      if (state === 'signed-out') return head + signed('登录后管理发票抬头');
      if (state === 'unavailable') return head + unavailable();
      if (state === 'loading') return head + `<div class="pad gap12"><div class="sk" style="height:60px"></div><div class="sk" style="height:60px"></div><div class="sk" style="height:60px"></div></div>`;
      if (state === 'error') return head + ui.error({ title: '发票抬头加载失败' });
      const editing = state === 'edit' || (params.id && state !== 'normal');
      const src = editing ? title(params.id || 'h1') : null;
      const teKey = (editing ? 'e' : 'n') + (params.id || ''); if (TE.key !== teKey) { TE.key = teKey; TE.type = src ? src.type : 'COMPANY'; TE.name = src ? src.name : ''; TE.tax = ''; TE.def = src ? src.def : !B.titles.length; }
      const lock = state === 'submitting' || state === 'unknown';
      const company = TE.type === 'COMPANY';
      return `${head}
        <div class="field"><label>抬头类型 <span class="ticketing-b-tone-err">*</span></label>${ui.seg(['单位', '个人'], company ? 0 : 1)}</div>
        <div class="field"><label>抬头名称 <span class="ticketing-b-tone-err">*</span></label><input data-te="name" type="text" maxlength="100" placeholder="输入抬头名称" value="${esc(TE.name)}"${lock ? ' disabled' : ''}><div class="hint"><span>${company ? '与营业执照上的名称一致' : '填写个人姓名'}</span><span data-tec>${TE.name.length}/100</span></div></div>
        <div class="field" data-taxf${company ? '' : ' hidden'}><label>税号 <span class="ticketing-b-tone-err">*</span></label><input data-te="tax" type="text" maxlength="20" placeholder="${editing ? '重新填写完整税号' : '输入税号'}" value="${esc(TE.tax)}"${lock ? ' disabled' : ''} style="text-transform:uppercase"><div class="hint" data-taxh><span>15、18 或 20 位统一社会信用代码</span></div></div>
        <div class="ticketing-b-rows"><div class="ticketing-b-row"><span style="color:var(--ink)">设为默认</span><button class="toggle${TE.def ? ' on' : ''}" data-tb="te-def" aria-label="设为默认" aria-pressed="${TE.def}"${lock ? ' disabled' : ''}></button></div></div>
        <div style="height:12px"></div>
        ${state === 'unknown' ? `<div class="banner">${I('warn', 16)}<span>保存结果未确认<br><small>确认前请勿重复保存</small></span><button class="link" style="margin-left:auto" data-busy data-busy-then='{"back":"","toast":"已确认保存"}'>查询结果</button></div>` : ''}
        ${state === 'failed' ? `<div class="banner err">${I('warn', 16)}<span>发票抬头未保存<br><small>网络异常，请重试</small></span><button class="link" style="margin-left:auto" data-tb="te-save">重试</button></div>` : ''}
        <div class="ticketing-b-foot"><button class="btn primary${state === 'submitting' ? ' busy' : ''}" data-tb="te-save" disabled>${state === 'submitting' ? '' : '保存'}</button></div>
        <button class="ticketing-b-dev" style="margin-bottom:30px" data-state="failed">模拟：保存失败</button>`;
    },
    bind: (root, ctx) => {
      if (ctx.state === 'submitting') {
        setTimeout(() => {
          if (!B.alive(root)) return;
          const src = ctx.params.id && B.titles.find((t) => t.id === ctx.params.id);
          const masked = TE.tax ? TE.tax.slice(0, 4) + '********' + TE.tax.slice(-4) : (src && src.masked);
          if (TE.def) B.titles.forEach((t) => { t.def = false; });
          if (src) Object.assign(src, { type: TE.type, name: TE.name, masked: TE.type === 'COMPANY' ? masked : undefined, def: TE.def });
          else B.titles.push({ id: 'h' + Date.now(), type: TE.type, name: TE.name, masked: TE.type === 'COMPANY' ? masked : undefined, def: TE.def });
          TE.key = null; P.nav.pop(); P.toast('已保存');
          setTimeout(() => { const top = B.top(); if (top && top.dataset.page === 'invoice-titles') P.nav.setState('normal'); }, 450);
        }, 1000);
        return;
      }
      const btn = root.querySelector('.ticketing-b-foot [data-tb="te-save"]');
      if (!btn) return;
      const taxOk = () => TE.type !== 'COMPANY' || /^[0-9A-Z]{15}$|^[0-9A-Z]{18}$|^[0-9A-Z]{20}$/.test(TE.tax) || (ctx.state === 'edit' && !TE.tax);
      const valid = () => TE.name.trim().length > 0 && taxOk();
      const sync = () => {
        btn.disabled = !valid() || ctx.state === 'unknown';
        const c = root.querySelector('[data-tec]'); if (c) c.textContent = TE.name.length + '/100';
        const hint = root.querySelector('[data-taxh]');
        const f = root.querySelector('[data-taxf]');
        if (hint && f) { const bad = TE.tax && !taxOk(); f.classList.toggle('err', !!bad); hint.innerHTML = `<span>${bad ? '税号格式不正确' : (P.lang() === 'en' ? '15-, 18- or 20-character unified social credit code' : '15、18 或 20 位统一社会信用代码')}</span><span>${TE.tax.length}/20</span>`; }
      };
      root.querySelectorAll('[data-te]').forEach((inp) => inp.addEventListener('input', () => { if (inp.dataset.te === 'tax') { inp.value = inp.value.toUpperCase().replace(/[^0-9A-Z]/g, ''); TE.tax = inp.value; } else TE.name = inp.value; sync(); }));
      root.querySelectorAll('[data-seg] button').forEach((b) => b.addEventListener('click', () => { TE.type = b.dataset.p === '0' ? 'COMPANY' : 'PERSONAL'; root.querySelector('[data-taxf]').hidden = TE.type !== 'COMPANY'; sync(); }));
      B.act('te-def', (el) => { TE.def = !TE.def; el.classList.toggle('on', TE.def); el.setAttribute('aria-pressed', String(TE.def)); });
      B.act('te-save', () => { if (!valid()) { P.toast(TE.name.trim() ? '请填写正确的税号' : '请填写抬头名称'); return; } P.nav.setState('submitting'); });
      B.act('te-del', (el, d) => { const i = B.titles.findIndex((t) => t.id === d.id); if (i >= 0) B.titles.splice(i, 1); P.nav.pop(); setTimeout(() => { const top = B.top(); if (top && top.dataset.page === 'invoice-titles') P.nav.setState('normal'); }, 450); });
      sync();
    },
  });
})(window.Proto);
