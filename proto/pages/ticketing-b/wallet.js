/* ticketing-b · 积分明细 (points-history), 提现记录 (tixianjilu → scene-member-withdraw-history), 提现申请 (tixian). */
(function (P) {
  const B = P.ticketingB;
  const { ui } = P;
  const I = P.icon;
  const A = ui.attrs;
  const esc = P.esc;

  /* ======================= 积分明细 points-history ======================= */
  const PH = { filter: 0, more: false };
  const FILTERS = ['全部', '获得', '使用'];
  const prow = ([reason, time, delta, after]) => `<div class="ticketing-b-pr" data-delta="${delta}" data-sheet="prow" data-tb="ph-pick" data-reason="${esc(reason)}" data-time="${esc(time)}" data-d="${delta}" data-after="${after}">
    <div class="l"><b>${esc(reason)}</b><span>${esc(time)}</span></div><div class="r"><b class="${delta > 0 ? 'plus' : ''}">${delta > 0 ? '+' : ''}${delta}</b><span>余额 ${after}</span></div></div>`;
  const group = (g) => `<div data-pg><div class="ticketing-b-pm">${esc(g.m)}</div><div class="ticketing-b-rows">${g.rows.map(prow).join('')}</div></div>`;
  const PICK = {};
  P.page({
    id: 'points-history', title: '积分明细', area: '积分与提现', route: '/subpackageMember/points-history/index',
    states: ['normal', 'loading', 'empty', 'error', 'signed-out'],
    nav: { title: '', right: [{ icon: 'info', label: '积分规则', on: { sheet: 'rules' } }] },
    sheets: {
      rules: () => `<h4>积分规则</h4><div class="pad gap12 small muted"><p style="margin:0">· 完成城市路线、每日签到、邀请好友都能获得积分。</p><p style="margin:0">· 报名付款时 100 积分抵 1 元，最多抵扣订单金额的 20%。</p><p style="margin:0">· 订单退款时，抵扣的积分原路返还。</p><button class="btn primary" data-push="growth">去成长中心赚积分</button></div>`,
      prow: () => `<h4>积分变动详情</h4><div class="ticketing-b-rows"><div class="ticketing-b-row"><span>事由</span><span>${esc(PICK.reason)}</span></div><div class="ticketing-b-row"><span>时间</span><span>${esc(PICK.time)}</span></div><div class="ticketing-b-row"><span>变动</span><span class="${PICK.d > 0 ? 'ticketing-b-tone-ok' : ''}">${PICK.d > 0 ? '+' : ''}${PICK.d}</span></div><div class="ticketing-b-row"><span>变动后余额</span><span>${PICK.after}</span></div></div><div class="pad" style="margin-top:14px">${/订单|退款/.test(PICK.reason) ? `<button class="btn secondary"${A({ push: 'order-detail', params: { id: /反预制/.test(PICK.reason) ? 'o6' : 'o1' } })}>查看相关订单</button>` : /兑换/.test(PICK.reason) ? '<button class="btn secondary" data-push="coupon-wallet">查看兑换的权益</button>' : '<button class="btn secondary" data-close>好的</button>'}</div>`,
    },
    render: ({ state }) => {
      const head = `<div class="ticketing-b-lt">积分明细</div>`;
      if (state === 'signed-out') return head + ui.signedOut({ title: '登录后查看积分明细', detail: '登录后同步你的积分收支' });
      if (state === 'loading') return head + ui.skeleton('list');
      if (state === 'error') return head + ui.error({ title: '积分明细加载失败' });
      if (state === 'empty') return head + ui.empty({ icon: 'tb-coin', title: '还没有积分记录', detail: '完成一条城市路线就能获得第一笔积分', action: { label: '去赚积分', on: { push: 'growth' } } });
      const groups = B.points.concat(PH.more ? [B.pointsMore] : []);
      return `${head}${ui.seg(FILTERS, PH.filter)}
        <div data-plist>${groups.map(group).join('')}</div>
        <div data-pempty hidden></div>
        ${PH.more ? '<div class="ticketing-b-endnote" data-pend>已经到底了</div>' : '<button class="ticketing-b-more" data-tb="ph-more">加载更多</button>'}`;
    },
    bind: (root, ctx) => {
      const seg = root.querySelector('[data-seg]'); if (!seg) return;
      const apply = (f) => {
        PH.filter = f; let n = 0;
        root.querySelectorAll('[data-pg]').forEach((g) => {
          let k = 0;
          g.querySelectorAll('[data-delta]').forEach((r) => { const d = Number(r.dataset.delta); const on = f === 0 || (f === 1 && d > 0) || (f === 2 && d < 0); r.hidden = !on; if (on) k++; });
          g.hidden = k === 0; n += k;
        });
        const em = root.querySelector('[data-pempty]');
        em.hidden = n > 0;
        em.innerHTML = n ? '' : ui.empty({ icon: 'tb-coin', title: f === 1 ? '还没有获得积分的记录' : '还没有使用积分的记录' });
      };
      seg.querySelectorAll('button').forEach((b) => b.addEventListener('click', () => apply(Number(b.dataset.p))));
      B.act('ph-pick', (el) => { PICK.reason = el.dataset.reason; PICK.time = el.dataset.time; PICK.d = Number(el.dataset.d); PICK.after = el.dataset.after; });
      B.act('ph-more', (el) => {
        el.classList.add('busy'); el.textContent = '加载中…';
        setTimeout(() => {
          if (!B.alive(root)) return;
          PH.more = true;
          const wrap = document.createElement('div'); wrap.innerHTML = group(B.pointsMore);
          const g = wrap.firstElementChild; g.classList.add('ticketing-b-ins');
          root.querySelector('[data-plist]').appendChild(g);
          el.outerHTML = '<div class="ticketing-b-endnote">已经到底了</div>';
          apply(PH.filter);
        }, 800);
      });
      apply(PH.filter);
    },
  });

  /* ======================= 提现记录 withdraw-history ======================= */
  const WH = { more: false, pick: 'x1' };
  const MORE = [{ id: 'x5', time: '2026-10-15 10:02', amount: 260, status: 1 }, { id: 'x6', time: '2026-09-30 21:47', amount: 150, status: 1 }];
  const wrow = (w) => { const [t, tone] = B.withdrawStatus[w.status]; return `<div class="ticketing-b-pr" data-tb="wh-pick" data-id="${w.id}" data-sheet="wd"><div class="l"><b>提现到银行卡</b><span>${esc(w.time)}</span></div><div class="r"><b>${B.money(w.amount)}</b><span class="ticketing-b-tone-${tone}">${t}</span></div></div>`; };
  P.page({
    id: 'withdraw-history', title: '提现记录', area: '积分与提现', route: '/subpackageMember/tixianjilu/tixianjilu',
    states: ['normal', 'loading', 'empty', 'error', 'more-error', 'signed-out', 'no-permission'],
    nav: { title: '', right: [{ icon: 'plus', label: '发起提现', on: { push: 'withdraw-apply' } }] },
    sheets: {
      cs: B.csSheet,
      wd: () => {
        const w = B.withdrawals.concat(MORE).find((x) => x.id === WH.pick) || B.withdrawals[0];
        const [t, tone] = B.withdrawStatus[w.status];
        const stages = [['发起提现', 1], ['平台审核', w.status !== 0 || true], ['银行处理', w.status !== 0], [w.status === 2 ? '已退回余额' : '到账', w.status !== 0]];
        return `<h4>提现详情</h4><div style="text-align:center;margin:-4px 0 14px"><b style="font:700 30px var(--sysd)">${B.money(w.amount)}</b><div class="small ticketing-b-tone-${tone}">${t}</div></div>
          <div class="ticketing-b-stage">${stages.map(([s, on]) => `<div class="${on ? 'on' : ''}">${s}</div>`).join('')}</div><div style="height:14px"></div>
          <div class="ticketing-b-rows"><div class="ticketing-b-row"><span>到账银行卡</span><span>招商银行（6621）</span></div><div class="ticketing-b-row"><span>手续费</span><span>¥0.00</span></div><div class="ticketing-b-row"><span>申请时间</span><span>${esc(w.time)}</span></div><div class="ticketing-b-row tap" data-tb="copy" data-text="TX${w.id.toUpperCase()}20261208" data-label="流水号已复制"><span>流水号</span><span>TX${w.id.toUpperCase()}20261208 ${I('tb-copy', 12)}</span></div></div>
          ${w.status === 2 ? '<div class="group-foot">失败原因：银行卡户名与实名信息不一致，提现金额已全部退回可提现余额</div>' : ''}
          <div class="pad gap8" style="margin-top:16px">${w.status === 2 ? '<button class="btn primary" data-push="withdraw-apply">重新提现</button>' : ''}<button class="btn secondary" data-sheet="cs">对这笔提现有疑问</button></div>`;
      },
    },
    render: ({ state }) => {
      const head = `<div class="ticketing-b-lt">提现记录</div>`;
      if (state === 'signed-out') return head + ui.error({ icon: 'person', title: '登录后查看提现记录', detail: '登录后同步你的收益与提现', label: '登录', on: { push: 'login' } });
      if (state === 'no-permission') return head + ui.noPermission({ title: '当前身份不能查看提现记录', detail: '提现记录仅对有收益的账户开放', action: { label: '重试', on: { busy: '', 'busy-then': { state: 'normal' } } } });
      if (state === 'loading') return head + ui.skeleton('list');
      if (state === 'error') return head + ui.error({ title: '提现记录加载失败' });
      if (state === 'empty') return head + ui.empty({ icon: 'tb-wallet', title: '还没有发起提现', detail: '活动分润与协作收益结算后可以提现到银行卡', action: { label: '去提现', on: { push: 'withdraw-apply' } } });
      const list = B.withdrawals.concat(WH.more ? MORE : []);
      const tail = state === 'more-error'
        ? `<div class="banner err" style="margin-top:12px">${I('warn', 16)}更多提现记录加载失败<button class="link" style="margin-left:auto" data-busy data-busy-then='{"state":"normal"}'>重试</button></div>`
        : WH.more ? '<div class="ticketing-b-endnote">已经到底了</div>' : '<button class="ticketing-b-more" data-tb="wh-more">加载更多</button>';
      return `${head}<div class="ticketing-b-rows" data-wlist>${list.map(wrow).join('')}</div>${tail}`;
    },
    bind: (root) => {
      B.act('wh-pick', (el) => { WH.pick = el.dataset.id; });
      B.act('wh-more', (el) => {
        el.classList.add('busy'); el.textContent = '加载中…';
        setTimeout(() => {
          if (!B.alive(root)) return;
          WH.more = true;
          const box = root.querySelector('[data-wlist]');
          MORE.forEach((w) => { const d = document.createElement('div'); d.innerHTML = wrow(w); const r = d.firstElementChild; r.classList.add('ticketing-b-ins'); box.appendChild(r); });
          el.outerHTML = '<div class="ticketing-b-endnote">已经到底了</div>';
        }, 800);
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
      if (state === 'loading') return `<div class="pad gap12"><div class="sk" style="height:120px;border-radius:20px"></div><div class="sk" style="height:110px"></div><div class="sk" style="height:60px"></div></div>`;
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
