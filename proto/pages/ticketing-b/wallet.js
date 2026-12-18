/* ticketing-b · 积分明细 (points-history), 提现记录 (tixianjilu → scene-member-withdraw-history), 提现申请 (tixian). */
(function (P) {
  const B = P.ticketingB;
  const { ui } = P;
  const I = P.icon;
  const esc = P.esc;

  /* ======================= 积分明细 points-history ======================= */
  if (typeof document !== 'undefined' && !document.getElementById('xm-ph')) {
    const st = document.createElement('style');
    st.id = 'xm-ph';
    st.textContent = `
.xm-ph{padding:0 16px 32px}
.xm-ph .chips{margin:0;padding:4px 0}
.xm-ph-g{margin-top:24px}
.xm-ph-m{padding-bottom:8px;font:700 12px var(--sys);color:#C7C7C7}
.xm-ph-card{background:#1C1C1E;border:1px solid rgba(255,255,255,.08);border-radius:16px;overflow:hidden}
.xm-ph-row{display:flex;align-items:flex-start;gap:12px;padding:12px 16px}
.xm-ph-row+.xm-ph-row{border-top:1px solid rgba(255,255,255,.08)}
.xm-ph-row .main{flex:1;min-width:0;display:flex;flex-direction:column;gap:2px}
.xm-ph-row .main b{font:400 14px/1.4 var(--sys);font-weight:400}
.xm-ph-row .side{flex:none;display:flex;flex-direction:column;align-items:flex-end;gap:2px}
.xm-ph-row .side b{font:700 14px/1.4 var(--sys);font-variant-numeric:tabular-nums;color:#F8F8F8}
.xm-ph-row .main span,.xm-ph-row .side span{font-size:12px;color:#C7C7C7;font-variant-numeric:tabular-nums}
.xm-ph-more{display:block;width:100%;margin:0;padding:16px 0;border:0;background:none;text-align:center;color:#C7C7C7;font:400 14px var(--sys);cursor:pointer}
.xm-ph-more.end{cursor:default}
.xm-ph-sk{display:flex;flex-direction:column;gap:12px;padding-top:12px}`;
    document.head.appendChild(st);
  }
  const FILTERS = ['全部', '获得', '使用'];
  const phRow = ([reason, time, delta, after]) => {
    const text = delta > 0 ? `+${delta}` : String(delta);
    const bal = after == null || after === '' ? '' : `<span>余额 ${after}</span>`;
    return `<div class="xm-ph-row" data-delta="${delta}"><div class="main"><b>${esc(reason)}</b><span>${esc(time)}</span></div><div class="side"><b>${text}</b>${bal}</div></div>`;
  };
  const phGroup = (g) => `<section class="xm-ph-g" data-pg><div class="xm-ph-m">${esc(g.m)}</div><div class="xm-ph-card">${g.rows.map(phRow).join('')}</div></section>`;
  const phChips = (sel) => `<div class="chips" data-ph-tabs>${FILTERS.map((t, i) => `<button type="button" class="${i === sel ? 'sel' : ''}" data-p="${i}">${esc(t)}</button>`).join('')}</div>`;
  const phEmptyTitle = (f) => (f === 1 ? '还没有获得积分的记录' : '还没有使用积分的记录');
  P.page({
    id: 'points-history', title: '积分明细', area: '积分与提现', route: '/subpackageMember/points-history/index',
    states: ['normal', 'loading', 'empty', 'error', 'signed-out', 'income-empty', 'expense-empty', 'more', 'end', 'refresh-fail'],
    nav: { title: '积分明细' },
    render: ({ state }) => {
      if (state === 'signed-out') return ui.signedOut({ title: '登录后查看', detail: ' ' });
      if (state === 'loading') return `<div class="xm-ph-sk">${'<div class="sk" style="height:64px"></div>'.repeat(3)}</div>`;
      if (state === 'error') return ui.error({ title: '积分明细加载失败', detail: ' ', label: '重试' });
      if (state === 'empty') return ui.empty({ title: '还没有积分记录' });
      if (state === 'income-empty' || state === 'expense-empty') {
        const f = state === 'income-empty' ? 1 : 2;
        return `<div class="xm-ph">${phChips(f)}${ui.empty({ title: phEmptyTitle(f) })}</div>`;
      }
      const groups = state === 'more' ? B.points : B.points.concat([B.pointsMore]);
      const foot = state === 'more'
        ? '<button type="button" class="xm-ph-more" data-tb="ph-more">加载更多</button>'
        : state === 'end' ? '<div class="xm-ph-more end">已经到底了</div>' : '';
      return `<div class="xm-ph">${phChips(0)}<div data-plist>${groups.map(phGroup).join('')}</div><div data-pempty hidden></div>${foot}</div>`;
    },
    bind: (root, ctx) => {
      if (ctx.state === 'refresh-fail') P.toast('刷新失败，稍后再试');
      const tabs = root.querySelector('[data-ph-tabs]');
      if (!tabs) return;
      const apply = (f) => {
        tabs.querySelectorAll('button').forEach((b) => b.classList.toggle('sel', Number(b.dataset.p) === f));
        const groups = root.querySelectorAll('[data-pg]');
        if (!groups.length) return;
        let n = 0;
        groups.forEach((g) => {
          let k = 0;
          g.querySelectorAll('[data-delta]').forEach((r) => {
            const d = Number(r.dataset.delta);
            const on = f === 0 || (f === 1 && d > 0) || (f === 2 && d < 0);
            r.hidden = !on;
            if (on) k += 1;
          });
          g.hidden = k === 0;
          n += k;
        });
        const em = root.querySelector('[data-pempty]');
        const foot = root.querySelector('.xm-ph-more');
        if (em) {
          em.hidden = n > 0;
          em.innerHTML = n ? '' : ui.empty({ title: phEmptyTitle(f) });
        }
        if (foot) foot.hidden = n === 0;
      };
      tabs.querySelectorAll('button').forEach((b) => b.addEventListener('click', () => apply(Number(b.dataset.p))));
      B.act('ph-more', (el) => {
        const box = root.querySelector('[data-plist]');
        if (!box || box.querySelector('[data-ph-added]')) return;
        const wrap = document.createElement('div');
        wrap.innerHTML = phGroup(B.pointsMore);
        const g = wrap.firstElementChild;
        g.dataset.phAdded = '1';
        box.appendChild(g);
        el.remove();
        const f = Number((tabs.querySelector('button.sel') || {}).dataset && tabs.querySelector('button.sel').dataset.p) || 0;
        apply(f);
      });
    },
  });

  /* ======================= 提现记录 withdraw-history ======================= */
  if (typeof document !== 'undefined' && !document.getElementById('xm-wd')) {
    const st = document.createElement('style');
    st.id = 'xm-wd';
    st.textContent = `
.xm-wd{padding:0 16px 16px}
.xm-wd-card{background:#141416;border-radius:16px;padding:8px;overflow:hidden}
.xm-wd-li{display:flex;justify-content:space-between;align-items:center;gap:12px;min-height:68px;padding:12px;box-sizing:border-box}
.xm-wd-li+.xm-wd-li{margin-top:4px}
.xm-wd-li .l{flex:1;min-width:0}
.xm-wd-li .l b{display:block;margin-bottom:3px;color:#F8F8F8;font:400 14px/1.3 var(--sys)}
.xm-wd-li .l span{display:block;color:#C7C7C7;font-size:12px}
.xm-wd-li .r{max-width:150px;text-align:right}
.xm-wd-li .r b{display:block;color:#F8F8F8;font:700 18px/1.2 var(--sys);font-variant-numeric:tabular-nums}
.xm-wd-st{display:block;margin-top:2px;font-size:12px;color:#C7C7C7}
.xm-wd-st.warn{color:#D58300}
.xm-wd-st.ok{color:#22C55E}
.xm-wd-st.err{color:#E5484D}
.xm-wd-more{display:flex;align-items:center;justify-content:center;width:100%;min-height:44px;margin:0;border:0;background:none;color:#F8F8F8;font:600 12px var(--sys);cursor:pointer}
.xm-wd-fail{display:flex;flex-direction:column;align-items:center;gap:12px;padding:16px 0 8px}
.xm-wd-fail b{font:600 14px var(--sys)}
.xm-wd-sk{display:flex;flex-direction:column;gap:8px;padding:0 16px}`;
    document.head.appendChild(st);
  }
  const MORE = [{ id: 'x5', time: '2026-10-15 10:02', amount: 260, status: 1 }, { id: 'x6', time: '2026-09-30 21:47', amount: 150, status: 1 }];
  const wdYuan = (n) => {
    const cents = Math.round(Number(n) * 100);
    if (!Number.isFinite(cents) || cents < 0) return '—';
    if (cents === 0) return '¥0';
    const text = cents % 100 === 0 ? String(cents / 100) : cents % 10 === 0 ? (cents / 100).toFixed(1) : (cents / 100).toFixed(2);
    return `−¥${text}`;
  };
  const wrow = (w) => {
    const [t, tone] = B.withdrawStatus[w.status] || ['状态待确认', ''];
    return `<div class="xm-wd-li"><div class="l"><b>提现到银行卡</b><span>${esc(w.time)}</span></div><div class="r"><b>${wdYuan(w.amount)}</b><span class="xm-wd-st ${tone}">${esc(t)}</span></div></div>`;
  };
  const wdMore = '<button type="button" class="xm-wd-more" data-tb="wh-more">加载更多</button>';
  P.page({
    id: 'withdraw-history', title: '提现记录', area: '积分与提现', route: '/subpackageMember/tixianjilu/tixianjilu',
    states: ['normal', 'loading', 'empty', 'error', 'more', 'more-error', 'signed-out', 'no-permission'],
    nav: { title: '提现记录' },
    render: ({ state }) => {
      if (state === 'signed-out') return ui.error({ icon: 'person', title: '登录后查看提现记录', detail: ' ', label: '登录', on: { push: 'login' } });
      if (state === 'no-permission') return ui.error({ title: '当前身份不能查看提现记录', detail: ' ', label: '重试' });
      if (state === 'loading') return `<div class="xm-wd-sk">${'<div class="sk" style="height:68px"></div>'.repeat(4)}</div>`;
      if (state === 'error') return ui.error({ title: '提现记录加载失败', detail: ' ', label: '重试' });
      if (state === 'empty') return ui.empty({ title: '还没有发起提现' });
      const tail = state === 'normal' ? '' : wdMore;
      const fail = state === 'more-error' ? '<div class="xm-wd-fail"><b>更多提现记录加载失败</b><button class="btn primary" data-busy data-busy-then=\'{"state":"more"}\'>重试</button></div>' : '';
      return `<div class="xm-wd"><div class="xm-wd-card" data-wlist>${B.withdrawals.map(wrow).join('')}</div>${tail}${fail}</div>`;
    },
    bind: (root) => {
      B.act('wh-more', (el) => {
        const box = root.querySelector('[data-wlist]');
        if (!box || box.querySelector('[data-wd-added]')) return;
        MORE.forEach((w) => {
          const d = document.createElement('div');
          d.innerHTML = wrow(w);
          d.firstElementChild.dataset.wdAdded = '1';
          box.appendChild(d.firstElementChild);
        });
        el.remove();
      });
    },
  });

  /* ======================= 提现申请 withdraw-apply (tixian) ======================= */
  const WA = { amount: '', card: 0 };
  const CARDS = [['招商银行', '6621'], ['工商银行', '0937']];
  const BAL = 1268.4;
  P.page({
    id: 'withdraw-apply', title: '提现', area: '积分与提现', route: '/subpackageMember/tixian/tixian',
    states: ['normal', 'loading', 'error', 'empty', 'submitting', 'success', 'failed', 'signed-out'],
    nav: { title: '提现', right: [{ text: '记录', label: '提现记录', on: { push: 'withdraw-history' } }] },
    sheets: {
      card: () => `<h4>选择到账银行卡</h4><div class="group">${CARDS.map(([b, n], i) => `<div class="ticketing-b-tcell sel" data-tb="wa-card" data-i="${i}" role="radio" aria-checked="${WA.card === i}"><span class="glass-btn" style="width:36px;height:36px;min-width:36px;padding:0">${I('tb-card', 18)}</span><div class="tx"><b>${b}</b><span>储蓄卡 · 尾号 ${n}</span></div>${WA.card === i ? I('check', 18).replace('<svg', '<svg class="ck"') : ''}</div>`).join('')}<div class="ticketing-b-tcell sel" data-dialog='{"title":"添加银行卡","msg":"需要完成实名认证，并绑定本人名下的储蓄卡","ok":"去添加","then":{"toast":"已打开银行卡绑定"}}'><span class="glass-btn" style="width:36px;height:36px;min-width:36px;padding:0">${I('plus', 18)}</span><div class="tx"><b>添加银行卡</b><span>仅支持本人储蓄卡</span></div></div></div>`,
      stages: () => `<h4>资金阶段说明</h4><div class="pad gap12 small muted"><p style="margin:0"><b style="color:var(--ink)">待结算</b> · 活动结束后 7 天内为售后期，收益暂不可提现。</p><p style="margin:0"><b style="color:var(--ink)">可提现</b> · 售后期结束自动转入，可随时提现。</p><p style="margin:0"><b style="color:var(--ink)">提现中</b> · 平台审核 + 银行处理，通常 1–3 个工作日。</p><p style="margin:0"><b style="color:var(--ink)">已到账</b> · 失败时金额全部退回可提现余额。</p><button class="btn primary" data-close>知道了</button></div>`,
    },
    render: ({ state }) => {
      if (state === 'signed-out') return ui.signedOut({ title: '登录后提现', detail: '登录后查看你的可提现收益' });
      if (state === 'loading') return `<div class="pad gap12"><div class="sk" style="height:120px;border-radius:22px"></div><div class="sk" style="height:110px"></div><div class="sk" style="height:60px"></div></div>`;
      if (state === 'error') return ui.error({ title: '收益信息加载失败' });
      if (state === 'success') return `<div class="ticketing-b-result"><span class="ring">${I('check', 44)}</span><b>提现申请已提交</b><p>${B.money(Number(WA.amount) || 320)} 将转入${CARDS[WA.card][0]}（${CARDS[WA.card][1]}），预计 1–3 个工作日到账</p></div><div class="pad gap12"><button class="btn primary" data-push="withdraw-history">查看提现记录</button><button class="btn secondary" data-back>完成</button></div>`;
      if (state === 'failed') return `<div class="ticketing-b-result"><span class="ring err">${I('xmark', 36)}</span><b>提现未提交</b><p>银行卡户名与实名信息不一致，金额没有被扣除</p></div><div class="pad gap12"><button class="btn primary" data-state="normal">换一张卡重试</button><button class="btn secondary" data-sheet="cs">联系客服</button></div>`;
      const bal = state === 'empty' ? 0 : BAL;
      const sub = state === 'submitting';
      return `<div class="ticketing-b-bal"><span>可提现（元）</span><b>${bal.toFixed(2)}</b><div class="row2"><span>待结算 ¥356.00</span><span>提现中 ¥320.00</span></div></div>
        <div class="ticketing-b-sec">提现金额</div>
        <div class="ticketing-b-amt"><div class="in"><i>¥</i><input data-wa inputmode="decimal" placeholder="0.00" value="${esc(WA.amount)}"${bal ? '' : ' disabled'}${sub ? ' disabled' : ''} aria-label="提现金额"></div><div class="hint" data-wah><span>${bal ? '单笔最低 ¥10.00' : '暂无可提现余额'}</span>${bal ? '<button class="link small" data-tb="wa-all">全部提现</button>' : ''}</div></div>
        <div class="ticketing-b-sec">到账银行卡</div>
        <div class="group">${ui.cell({ icon: 'tb-card', title: `${CARDS[WA.card][0]}（${CARDS[WA.card][1]}）`, sub: '储蓄卡 · 预计 1–3 个工作日到账', on: { sheet: 'card' } })}</div>
        <div class="ticketing-b-sec">资金阶段</div>
        <div class="ticketing-b-stage" data-sheet="stages" style="cursor:pointer"><div class="on">待结算</div><div class="on">可提现</div><div>提现中</div><div>已到账</div></div>
        <div class="group-foot">手续费 ¥0.00 · 每月前 3 次免费。<button class="link small" data-sheet="stages">了解资金阶段</button></div>
        <div class="ticketing-b-foot"><button class="btn primary${sub ? ' busy' : ''}" data-tb="wa-submit" disabled>${sub ? '' : '提交提现'}</button></div>`;
    },
    bind: (root, ctx) => {
      if (ctx.state === 'submitting') { setTimeout(() => { if (B.alive(root)) P.nav.setState('success'); }, 1200); return; }
      const inp = root.querySelector('[data-wa]'); if (!inp) return;
      const btn = root.querySelector('[data-tb="wa-submit"]');
      const bal = ctx.state === 'empty' ? 0 : BAL;
      const sync = () => {
        const v = Number(WA.amount);
        const h = root.querySelector('[data-wah]');
        const err = WA.amount && (v > bal ? '超出可提现余额' : v < 10 ? '单笔最低 ¥10.00' : '');
        h.classList.toggle('err', !!err);
        h.firstElementChild.textContent = err || (bal ? '单笔最低 ¥10.00' : '暂无可提现余额');
        btn.disabled = !WA.amount || !!err || !bal;
      };
      inp.addEventListener('input', () => { inp.value = inp.value.replace(/[^\d.]/g, '').replace(/^(\d*\.\d{0,2}).*$/, '$1'); WA.amount = inp.value; sync(); });
      B.act('wa-all', () => { WA.amount = bal.toFixed(2); inp.value = WA.amount; sync(); });
      B.act('wa-card', (el) => { WA.card = Number(el.dataset.i); P.closeOverlays(); P.nav.setState(ctx.state); });
      B.act('wa-submit', () => P.openDialog({ title: `提现 ${B.money(WA.amount)}？`, msg: `转入${CARDS[WA.card][0]}（${CARDS[WA.card][1]}），手续费 ¥0.00`, ok: '确认提现', then: { state: 'submitting' } }));
      sync();
    },
  });
  P.pages['withdraw-apply'].sheets.cs = B.csSheet;
})(window.Proto);
