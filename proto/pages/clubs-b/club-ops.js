/* clubs-b · club host tools I: workbench shell, checkin detail, customers, customer detail, settlement, payout receiver.
   Sources: chengyinhub-xcx/pages/club/{workbench,checkin-detail,customers,customer-detail,settlement,payout-receiver}. */
(function (P) {
  'use strict';
  const B = P.clubsB;
  const { ui } = P;
  const esc = P.esc;
  const I = P.icon;

  /* ======================= club-workbench (legacy redirect shell) =======================
     pages/club/workbench: theme-merchant. loading skeleton, or cy-error + 返回俱乐部.
     wx.redirectTo replaces this page with club detail tab=manage. */
  const px = (r) => Math.round(r * 402 / 750);
  const wbCss = document.createElement('style');
  wbCss.textContent = `
.screen[data-page="club-workbench"]{background:#F3F4F4;color:#000}
.screen[data-page="club-workbench"]>.amb{display:none}
.screen[data-page="club-workbench"]>.nav{color:#000;background:transparent}
.screen[data-page="club-workbench"]>.nav [data-back]{color:#000;background:transparent;border:0;box-shadow:none;backdrop-filter:none;-webkit-backdrop-filter:none}
.phone:has(#stack>.screen:last-child[data-page="club-workbench"]) .status{color:#000}
.cw-title{margin:${px(48)}px ${px(32)}px ${px(16)}px;padding:0;font:${px(58)}px/1.22 var(--sysd);font-weight:800;letter-spacing:0;color:#000}
.cw-sk{display:flex;gap:${px(24)}px;margin:${px(16)}px ${px(32)}px;padding:${px(24)}px;border-radius:${px(24)}px;background:#fff}
.cw-sk i{display:block;border-radius:${px(12)}px;background:#E4E4E4}
.cw-sk .th{width:${px(112)}px;height:${px(112)}px;border-radius:${px(16)}px;flex:none}
.cw-sk .ln{height:${px(28)}px;margin-bottom:${px(16)}px}
.cw-sk .ln.s{width:55%;height:${px(22)}px;margin:0}
.cw-err{display:flex;flex-direction:column;align-items:center;text-align:center;padding:${px(48)}px ${px(32)}px}
.cw-err b{font-size:${px(28)}px;font-weight:600;color:#000}
.cw-err p{margin:${px(8)}px 0 0;font-size:${px(22)}px;line-height:1.4;color:#404040}
.cw-retry{margin-top:${px(24)}px;height:${px(88)}px;padding:0 ${px(48)}px;border:0;border-radius:999px;background:#000;color:#fff;font:600 ${px(24)}px/1 var(--sys);cursor:pointer}
.cw-back{width:fit-content;min-height:${px(88)}px;margin:${px(24)}px auto 0;padding:0 ${px(32)}px;display:flex;align-items:center;justify-content:center;gap:${px(16)}px;border:0;border-radius:999px;background:transparent;color:#404040;font-size:${px(28)}px;cursor:pointer}
`;
  document.head.appendChild(wbCss);
  P.page({
    id: 'club-workbench', title: '俱乐部管理', area: '俱乐部', route: '/pages/club/workbench/index',
    states: ['normal', 'loading', 'error'],
    nav: { title: '' },
    large: false,
    render: ({ state }) => {
      const title = `<h1 class="cw-title">俱乐部管理</h1>`;
      if (state === 'error') {
        return `${title}<div class="cw-err" role="alert"><b>没能进入俱乐部管理</b><p>暂时无法进入俱乐部管理，请重试或返回俱乐部</p><button class="cw-retry" data-state="loading">重试进入</button></div>
          <button class="cw-back" data-back aria-label="返回俱乐部">${I('back', 16)}<span>返回俱乐部</span></button>`;
      }
      return `${title}<div class="cw-sk" role="status" aria-label="正在加载"><i class="th"></i><div style="flex:1"><i class="ln"></i><i class="ln s"></i></div></div>`;
    },
    bind: (root, ctx) => {
      if (ctx.state === 'error' || root.dataset.redirecting) return;
      root.dataset.redirecting = '1';
      const clubId = (ctx.params && (ctx.params.id || ctx.params.clubId)) || 'c1';
      setTimeout(() => {
        if (!root.isConnected || !P.pages['club-detail']) return;
        P.nav.pop();
        setTimeout(() => P.nav.push('club-detail', { id: clubId, tab: 3 }, 'owner'), 80);
      }, 900);
    },
  });

  /* ======================= club-checkin (核销详情) ======================= */
  const ckx = (r) => Math.round(r * 402 / 750);
  const ckCss = document.createElement('style');
  ckCss.textContent = `
.screen[data-page="club-checkin"]{background:#F3F4F4;color:#000;padding-bottom:${ckx(64)}px}
.screen[data-page="club-checkin"]>.amb{display:none}
.screen[data-page="club-checkin"]>.nav{color:#000;background:#F3F4F4}
.screen[data-page="club-checkin"]>.nav .glass-btn{color:#000!important;background:transparent!important;border:0!important;box-shadow:none!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important}
.screen[data-page="club-checkin"]>.nav::before,.screen[data-page="club-checkin"].scrolled>.nav::before{background:#F3F4F4!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important;-webkit-mask-image:none!important;mask-image:none!important;bottom:0!important}
.screen[data-page="club-checkin"].scrolled>.nav::after{display:none!important}
.phone:has(#stack>.screen:last-child[data-page="club-checkin"]) .status{color:#000}
.screen[data-page="club-checkin"] .lt{margin:${ckx(48)}px ${ckx(32)}px ${ckx(16)}px;color:#000!important;font:${ckx(58)}px/1.22 var(--sysd);font-weight:800;letter-spacing:0}
.screen[data-page="club-checkin"] .ck{padding:0 ${ckx(32)}px}
.screen[data-page="club-checkin"] .ck-head{display:flex;align-items:flex-start;gap:${ckx(24)}px;padding:${ckx(24)}px 0 ${ckx(32)}px}
.screen[data-page="club-checkin"] .ck-ava{flex:none;width:${ckx(96)}px;height:${ckx(96)}px;border-radius:999px;object-fit:cover;background:#EAEBEE}
.screen[data-page="club-checkin"] .ck-main{flex:1;min-width:0;display:flex;flex-direction:column;gap:${ckx(6)}px}
.screen[data-page="club-checkin"] .ck-name{font-size:${ckx(24)}px;font-weight:700}
.screen[data-page="club-checkin"] .ck-session{color:#404040;font-size:${ckx(22)}px}
.screen[data-page="club-checkin"] .ck-phone{display:flex;align-items:center;gap:${ckx(16)}px;color:#000;font-size:${ckx(22)}px}
.screen[data-page="club-checkin"] .ck-phone.mask{color:#6B6B6B}
.screen[data-page="club-checkin"] .ck-call{flex:none;width:${ckx(88)}px;height:${ckx(88)}px;border:0;background:transparent;color:#000;display:flex;align-items:center;justify-content:center;padding:0;cursor:pointer}
.screen[data-page="club-checkin"] .ck-side{flex:none;display:flex;flex-direction:column;align-items:flex-end;gap:${ckx(4)}px;text-align:right}
.screen[data-page="club-checkin"] .ck-state{font-size:${ckx(22)}px;font-weight:700}
.screen[data-page="club-checkin"] .ck-state.ok{color:#0B7A57}
.screen[data-page="club-checkin"] .ck-state.warn{color:#96610A}
.screen[data-page="club-checkin"] .ck-state.mute{color:#6B6B6B}
.screen[data-page="club-checkin"] .ck-when{color:#6B6B6B;font-size:${ckx(22)}px}
.screen[data-page="club-checkin"] .ck-card{box-sizing:border-box;padding:${ckx(32)}px;border-radius:${ckx(32)}px;background:#E6E6E6}
.screen[data-page="club-checkin"] .ck-topic{display:flex;gap:${ckx(24)}px}
.screen[data-page="club-checkin"] .ck-cover{flex:none;width:${ckx(234)}px;height:${ckx(160)}px;border-radius:${ckx(24)}px;object-fit:cover;background:#fff}
.screen[data-page="club-checkin"] .ck-topic-main{flex:1;min-width:0;display:flex;flex-direction:column;gap:${ckx(8)}px}
.screen[data-page="club-checkin"] .ck-topic-time,.screen[data-page="club-checkin"] .ck-order{color:#6B6B6B;font-size:${ckx(22)}px}
.screen[data-page="club-checkin"] .ck-topic-name{font-size:${ckx(24)}px;font-weight:700}
.screen[data-page="club-checkin"] .ck-order{word-break:break-all}
.screen[data-page="club-checkin"] .ck-div{height:1px;margin:${ckx(32)}px 0;background:#E8E8E8}
.screen[data-page="club-checkin"] .ck-kv{display:flex;align-items:baseline;justify-content:space-between;gap:${ckx(24)}px;padding:${ckx(16)}px 0}
.screen[data-page="club-checkin"] .ck-k{flex:none;color:#6B6B6B;font-size:${ckx(22)}px}
.screen[data-page="club-checkin"] .ck-v{flex:1;min-width:0;color:#000;font-size:${ckx(22)}px;text-align:right}
.screen[data-page="club-checkin"] .ck-v.amt{font-weight:700}
.screen[data-page="club-checkin"] .ck-v.ok{color:#0B7A57}
.screen[data-page="club-checkin"] .ck-v.mute{color:#6B6B6B;font-weight:400}
.screen[data-page="club-checkin"] .ck-rail{position:relative;display:flex;justify-content:space-between;padding:${ckx(16)}px 0 0}
.screen[data-page="club-checkin"] .ck-line{position:absolute;top:${ckx(18)}px;right:${ckx(40)}px;left:${ckx(40)}px;height:${Math.max(1, ckx(2))}px;background:#E8E8E8}
.screen[data-page="club-checkin"] .ck-step{position:relative;flex:1;display:flex;flex-direction:column;align-items:center;gap:${ckx(16)}px}
.screen[data-page="club-checkin"] .ck-dot{width:${ckx(20)}px;height:${ckx(20)}px;border-radius:999px;background:#fff}
.screen[data-page="club-checkin"] .ck-dot.ok{background:#0B7A57}
.screen[data-page="club-checkin"] .ck-dot.warn{background:#96610A}
.screen[data-page="club-checkin"] .ck-lab{font-size:${ckx(22)}px;text-align:center;color:#6B6B6B}
.screen[data-page="club-checkin"] .ck-lab.ok{color:#0B7A57}
.screen[data-page="club-checkin"] .ck-lab.warn{color:#96610A}
.screen[data-page="club-checkin"] .ck-lab.now{font-weight:700}
.screen[data-page="club-checkin"] .ck-foot{margin-top:${ckx(48)}px}
.screen[data-page="club-checkin"] .ck-refund{margin-top:${ckx(24)}px;min-height:${ckx(88)}px;width:100%;border:0;border-radius:999px;background:#D0323B;color:#000;font-size:${ckx(28)}px;font-weight:700;cursor:pointer}
.screen[data-page="club-checkin"] .ck-refund:disabled{opacity:.45}
.screen[data-page="club-checkin"] .ck-inline{display:flex;flex-wrap:wrap;align-items:center;gap:${ckx(24)}px;min-height:${ckx(88)}px;margin-bottom:${ckx(16)}px;padding:${ckx(16)}px ${ckx(24)}px;box-sizing:border-box;border-radius:${ckx(24)}px;background:rgba(37,99,235,.10);color:#000}
.screen[data-page="club-checkin"] .ck-inline.net{background:rgba(150,97,10,.12)}
.screen[data-page="club-checkin"] .ck-inline b{display:block;font-size:${ckx(28)}px;font-weight:600}
.screen[data-page="club-checkin"] .ck-inline span{display:block;margin-top:${ckx(8)}px;color:#404040;font-size:${ckx(22)}px;font-weight:400}
.screen[data-page="club-checkin"] .ck-inline button{flex:none;min-width:${ckx(144)}px;height:${ckx(88)}px;border:0;border-radius:999px;background:transparent;color:#000;font-size:${ckx(24)}px;font-weight:600;cursor:pointer}
.screen[data-page="club-checkin"] .ck-sk{padding:0 ${ckx(32)}px}
.screen[data-page="club-checkin"] .ck-sk i{display:block;height:${ckx(160)}px;margin-bottom:${ckx(16)}px;border-radius:${ckx(32)}px;background:#ECEFF3}
.screen[data-page="club-checkin"] .state-box,.screen[data-page="club-checkin"] .state-box b{color:#000}
.screen[data-page="club-checkin"] .state-box p{color:#404040}
.screen[data-page="club-checkin"] .btn.primary{background:#000;color:#fff}
`;
  document.head.appendChild(ckCss);
  const CK_RAIL = [['signed', '已报名', 'ok'], ['contacted', '已接洽', 'warn'], ['verified', '已核销', 'ok'], ['reviewed', '已评价', 'ok']];
  const CK = {
    normal: { tone: 'ok', text: '已核销', time: '14:08', step: 2, verify: '08-31 14:08', verifyTone: 'ok', refund: false, phone: '13812345621', call: true },
    pending: { tone: 'warn', text: '待核销', time: '', step: 0, verify: '未核销', verifyTone: '', refund: true, phone: '13812345621', call: true },
    contacted: { tone: 'warn', text: '已接洽', time: '08-30 18:20', step: 1, verify: '未核销', verifyTone: '', refund: true, phone: '13812345621', call: true },
    refunded: { tone: 'mute', text: '已退款', time: '08-30 21:02', step: -1, verify: '—', verifyTone: '', refund: false, amountMute: true, phone: '13812345621', call: true },
    reviewed: { tone: '', text: '已评价', time: '09-01 10:12', step: 3, verify: '08-31 14:08', verifyTone: '', refund: false, phone: '13812345621', call: true },
    masked: { tone: 'ok', text: '已核销', time: '14:08', step: 2, verify: '08-31 14:08', verifyTone: 'ok', refund: false, phone: '无号码查看权限', call: false },
  };
  P.page({
    id: 'club-checkin', title: '核销详情', area: '俱乐部 · 主理人', route: '/pages/club/checkin-detail/index',
    states: ['normal', 'pending', 'contacted', 'refunded', 'reviewed', 'masked', 'refunding', 'refund-failed', 'refund-unknown', 'loading', 'denied', 'missing', 'error'],
    refs: { normal: 'F60-club-checkin-verified', refunded: 'F61-club-checkin-refunded', denied: 'F62-club-checkin-denied' },
    nav: { title: '', left: `<button class="glass-btn plain" aria-label="返回" data-back>${I('back', 21)}</button>` },
    large: false,
    sheets: {
      refund: () => B.dangerSheet({ title: '取消「林夏」的报名？', rows: [['ticket', '原路退还 ¥128.00，对方从本团名册移出。此操作不可撤销。']], confirm: '退款并清退', on: { state: 'refunding' } }),
    },
    render: ({ state }) => {
      const head = `<div class="lt">核销详情</div>`;
      if (state === 'loading') return head + `<div class="ck-sk" role="status" aria-label="正在加载核销详情">${'<i></i>'.repeat(2)}</div>`;
      if (state === 'denied') return head + `<div class="state-box"><span class="ico">${I('warn', 26)}</span><b>核销记录不可见</b><p>当前身份不能查看核销记录</p></div>`;
      if (state === 'missing') return head + ui.empty({ icon: 'info', title: '链接已失效', action: { label: '返回', on: { back: '' } } });
      if (state === 'error') return head + ui.error({ title: '核销凭证加载失败', detail: '网络不稳定，请检查连接后重试', label: '重新加载' });
      const key = ['refunding', 'refund-failed', 'refund-unknown'].includes(state) ? 'pending' : state;
      const d = CK[key];
      const rail = CK_RAIL.map(([, label, tone], i) => {
        const on = d.step >= 0 && i <= d.step;
        const t = on ? tone : '';
        return `<div class="ck-step"><i class="ck-dot${t ? ' ' + t : ''}"></i><span class="ck-lab${t ? ' ' + t : ''}${on && i === d.step ? ' now' : ''}">${label}</span></div>`;
      }).join('');
      const rows = [
        ['票种', '标准单人票 ×1', ''],
        ['下单时间', '08-28 20:16', ''],
        ['实付', '¥128.00', d.amountMute ? 'mute' : 'amt'],
        ['核销时间', d.verify, d.verifyTone],
        ['核销门店', '巷屿咖啡 · 老城店', ''],
        ['操作人', d.step >= 2 ? '阿沐' : '—', ''],
      ];
      let err = '';
      if (state === 'refund-unknown') err = `<div class="ck-inline net" role="alert"><div><b>退款结果待确认</b><span>退款结果未确认，正在刷新这单状态，请勿重复提交</span></div><button type="button" data-state="refunded">重新查询</button></div>`;
      else if (state === 'refund-failed') err = `<div class="ck-inline" role="alert"><div><b>退款没有完成</b><span>退款没有完成，请重试</span></div><button type="button" data-sheet="refund">重试</button></div>`;
      const busy = state === 'refunding' || state === 'refund-unknown';
      const foot = d.refund ? `<div class="ck-foot">${err}<button type="button" class="ck-refund" ${busy ? 'disabled' : 'data-sheet="refund"'} aria-label="清退并退款给 林夏">${state === 'refunding' ? '正在退款…' : '清退并退款'}</button></div>` : '';
      return `${head}<div class="ck"><div class="ck-head"><img class="ck-ava" src="${B.AV[0]}" alt=""><div class="ck-main"><b class="ck-name">林夏</b><span class="ck-session">2026-08-31 14:00</span><div class="ck-phone${d.call ? '' : ' mask'}">${esc(d.phone)}${d.call ? `<button type="button" class="ck-call" aria-label="拨打 林夏 的电话">${I('handset', ckx(32))}</button>` : ''}</div></div><div class="ck-side"><b class="ck-state ${d.tone}">${esc(d.text)}</b>${d.time ? `<span class="ck-when">${esc(d.time)}</span>` : ''}</div></div>
        <div class="ck-card"><div class="ck-topic"><img class="ck-cover" src="assets/fe-night.jpg" alt=""><div class="ck-topic-main"><span class="ck-topic-time">2026-08-31 14:00</span><b class="ck-topic-name">外滩夜行 · 霓虹拾光</b><span class="ck-order">单号 CY083101</span></div></div>
        <div class="ck-div"></div>
        ${rows.map(([k, v, c]) => `<div class="ck-kv"><span class="ck-k">${k}</span><span class="ck-v${c ? ' ' + c : ''}">${esc(v)}</span></div>`).join('')}
        <div class="ck-div"></div>
        <div class="ck-rail" role="list" aria-label="履约轨迹"><div class="ck-line"></div>${rail}</div></div>${foot}</div>`;
    },
    bind: (root, { state }) => {
      if (state === 'refunding') setTimeout(() => { if (root.isConnected) { P.nav.setState('refunded'); P.toast('取消请求已受理，请刷新订单查看结果'); } }, 1300);
    },
  });

  /* ======================= club-customers (客户) =======================
     pages/club/customers: theme-merchant. count, filter chips, search, then rows. */
  const cupx = (r) => Math.round(r * 402 / 750);
  const cuCss = document.createElement('style');
  cuCss.textContent = `
.screen[data-page="club-customers"]{background:#F3F4F4;color:#000}
.screen[data-page="club-customers"]>.amb{display:none}
.screen[data-page="club-customers"]>.nav{color:#000;background:#F3F4F4}
.screen[data-page="club-customers"]>.nav::before,.screen[data-page="club-customers"].scrolled>.nav::before{background:#F3F4F4!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important;-webkit-mask-image:none!important;mask-image:none!important;bottom:0!important}
.screen[data-page="club-customers"].scrolled>.nav::after{display:none!important}
.screen[data-page="club-customers"]>.nav .glass-btn{color:#000!important;background:transparent!important;border:0!important;box-shadow:none!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important}
.phone:has(#stack>.screen:last-child[data-page="club-customers"]) .status{color:#000}
.screen[data-page="club-customers"] .clubs-b-pt{margin:${cupx(48)}px ${cupx(32)}px ${cupx(16)}px;padding:0;font:${cupx(58)}px/1.22 var(--sysd);font-weight:800;letter-spacing:0;color:#000}
.screen[data-page="club-customers"] .cu-count{padding:0 ${cupx(32)}px;font-size:${cupx(24)}px;color:#6F6F6F;font-variant-numeric:tabular-nums}
.screen[data-page="club-customers"] .cu-chips{display:flex;gap:${cupx(20)}px;margin:${cupx(22)}px 0 0;padding:0 ${cupx(32)}px;overflow-x:auto}
.screen[data-page="club-customers"] .cu-chip{flex:none;height:${cupx(68)}px;padding:0 ${cupx(28)}px;border:0;border-radius:999px;background:#fff;color:#000;font:500 ${cupx(24)}px/1 var(--sys);cursor:pointer}
.screen[data-page="club-customers"] .cu-chip.on{background:#000;color:#fff}
.screen[data-page="club-customers"] .cu-search{display:flex;align-items:center;gap:${cupx(16)}px;min-height:${cupx(88)}px;margin:${cupx(14)}px ${cupx(32)}px 0;padding:0 ${cupx(24)}px;border-radius:999px;background:#fff;box-shadow:inset 0 0 0 ${Math.max(1, cupx(2))}px #E8E8E8;color:#6B6B6B}
.screen[data-page="club-customers"] .cu-search.on{background:#EFEFEF}
.screen[data-page="club-customers"] .cu-search:focus-within{box-shadow:inset 0 0 0 ${Math.max(1, cupx(2))}px #DBDBDB}
.screen[data-page="club-customers"] .cu-search input{flex:1;min-width:0;height:${cupx(88)}px;border:0;background:transparent;color:#000;font:${cupx(28)}px/1.4 var(--sys);outline:none}
.screen[data-page="club-customers"] .cu-search input::placeholder{color:#6F6F6F}
.screen[data-page="club-customers"] .cu-clear{width:${cupx(36)}px;height:${cupx(36)}px;border:0;border-radius:999px;background:#DBDBDB;color:#404040;display:flex;align-items:center;justify-content:center;padding:0;cursor:pointer}
.screen[data-page="club-customers"] .cu-list{margin-top:${cupx(32)}px;padding:0 ${cupx(32)}px}
.screen[data-page="club-customers"] .cu-row{display:flex;align-items:flex-start;width:100%;padding:0;cursor:pointer}
.screen[data-page="club-customers"] .cu-ava{flex:none;width:${cupx(80)}px;height:${cupx(80)}px;margin-top:${cupx(8)}px;border-radius:999px;background:#EAEBEE;color:#171717;display:flex;align-items:center;justify-content:center;overflow:hidden;font:700 ${cupx(28)}px/1 var(--sys)}
.screen[data-page="club-customers"] .cu-ava img{width:100%;height:100%;object-fit:cover}
.screen[data-page="club-customers"] .cu-body{flex:1;min-width:0;display:flex;align-items:flex-start;margin-left:${cupx(24)}px;padding:${cupx(8)}px 0 ${cupx(24)}px;border-bottom:${Math.max(1, cupx(2))}px solid #E8E8E8}
.screen[data-page="club-customers"] .cu-row:last-child .cu-body{border-bottom:0}
.screen[data-page="club-customers"] .cu-main{flex:1;min-width:0}
.screen[data-page="club-customers"] .cu-name{display:flex;align-items:center;gap:${cupx(12)}px;min-width:0}
.screen[data-page="club-customers"] .cu-name b{min-width:0;font-size:${cupx(32)}px;font-weight:700;overflow:hidden;white-space:nowrap;text-overflow:ellipsis}
.screen[data-page="club-customers"] .cu-tag{flex:none;padding:${cupx(2)}px ${cupx(8)}px;border-radius:${cupx(16)}px;background:#E6E6E6;color:#6B6B6B;font-size:${cupx(20)}px;font-weight:400}
.screen[data-page="club-customers"] .cu-meta,.screen[data-page="club-customers"] .cu-sub{display:block;margin-top:${cupx(12)}px;font-size:${cupx(24)}px;color:#6F6F6F;overflow:hidden;white-space:nowrap;text-overflow:ellipsis}
.screen[data-page="club-customers"] .cu-chev{flex:none;margin:${cupx(20)}px 0 0 ${cupx(16)}px;color:#6F6F6F}
.screen[data-page="club-customers"] .cu-sk{padding:${cupx(24)}px ${cupx(32)}px}
.screen[data-page="club-customers"] .cu-skrow{display:flex;align-items:center;gap:${cupx(24)}px;padding:${cupx(24)}px 0;border-bottom:1px solid #E8E8E8}
.screen[data-page="club-customers"] .cu-skrow i{display:block;border-radius:${cupx(16)}px;background:#ECEFF3}
.screen[data-page="club-customers"] .cu-skrow .av{width:${cupx(88)}px;height:${cupx(88)}px;border-radius:999px;flex:none}
.screen[data-page="club-customers"] .cu-skrow div{flex:1}
.screen[data-page="club-customers"] .cu-skrow .ln{height:${cupx(28)}px;margin-top:${cupx(16)}px}
.screen[data-page="club-customers"] .cu-skrow .ln:first-child{margin-top:0;width:50%}
.screen[data-page="club-customers"] .cu-skrow .ln.w{width:80%}
.screen[data-page="club-customers"] .state-box,.screen[data-page="club-customers"] .state-box b{color:#000}
.screen[data-page="club-customers"] .state-box p{color:#404040}
.screen[data-page="club-customers"] .btn.primary{background:#000;color:#fff}
`;
  document.head.appendChild(cuCss);
  const CU = { filter: 0, kw: '' };
  const FILTERS = ['全部', '回头客', '新客', '有备注'];
  const custList = (f) => B.customers.filter((c) => {
    if (f.filter === 1 && c.verified < 2) return false;
    if (f.filter === 2 && !c.isNew) return false;
    if (f.filter === 3 && !c.remark) return false;
    if (f.kw && !(c.name + c.remark + c.last).includes(f.kw)) return false;
    return true;
  });
  const custAva = (c) => `<span class="cu-ava">${c.avatar ? `<img src="${esc(c.avatar)}" alt="">` : esc((c.name || '城')[0])}</span>`;
  const custRows = (list) => list.map((c) => `<div class="cu-row" data-push="club-customer-detail" data-params='{"memberId":${c.id}}' role="button" tabindex="0" aria-label="查看客户 ${esc(c.name)}">${custAva(c)}<div class="cu-body"><div class="cu-main"><div class="cu-name"><b>${esc(c.name)}</b>${c.remark ? '<span class="cu-tag">备注</span>' : ''}</div><span class="cu-meta">${esc(B.custMeta(c))}</span>${(c.remark || c.phone) ? `<span class="cu-sub">${esc(c.remark || c.phone)}</span>` : ''}</div><span class="cu-chev" aria-hidden="true">${I('chev', cupx(28))}</span></div></div>`).join('');
  P.page({
    id: 'club-customers', title: '客户', area: '俱乐部 · 主理人', route: '/pages/club/customers/index',
    states: ['normal', 'loading', 'empty', 'no-match', 'error', 'network-error', 'no-permission', 'missing-param'],
    nav: { title: '', left: `<button class="glass-btn plain" aria-label="返回" data-back>${P.icon('back', 21)}</button>` },
    render: ({ state }) => {
      const head = B.pt('客户');
      if (state === 'loading') {
        const row = `<div class="cu-skrow"><i class="av"></i><div><i class="ln"></i><i class="ln w"></i></div></div>`;
        return `${head}<div class="cu-sk" role="status" aria-label="正在加载客户名单">${row.repeat(5)}</div>`;
      }
      if (state === 'missing-param') return head + ui.empty({ icon: 'info', title: '链接已失效', action: { label: '返回', on: { back: '' } } });
      if (state === 'no-permission') return head + ui.empty({ icon: 'lock', title: '当前身份不能查看客户', action: { label: '返回', on: { back: '' } } });
      if (state === 'error') return head + ui.error({ title: '客户名单加载失败', detail: '客户名单暂时不可用', label: '重试加载' });
      if (state === 'network-error') return head + ui.error({ icon: 'wifioff', title: '客户名单加载失败', detail: '检查网络后重新加载客户名单', label: '重试加载' });
      const F = state === 'no-match' ? { filter: 3, kw: '不存在的人' } : CU;
      const none = state === 'empty';
      const list = none ? [] : custList(F);
      const filtered = F.filter !== 0 || !!F.kw;
      const monthNew = list.filter((c) => c.isNew).length;
      const top = `<div class="cu-count">${list.length} 位 · 本月新增 ${monthNew}</div>
        <div class="cu-chips" role="tablist">${FILTERS.map((f, i) => `<button class="cu-chip${i === F.filter ? ' on' : ''}" role="tab" aria-selected="${i === F.filter}" aria-pressed="${i === F.filter}"${B.cb('cuFilter', i)} aria-label="按 ${f} 筛选客户">${f}</button>`).join('')}</div>
        <div class="cu-search${F.kw ? ' on' : ''}">${I('search', cupx(32))}<input id="clubs-b-cu-kw" placeholder="搜索" value="${esc(F.kw)}" aria-label="搜索客户" enterkeyhint="search">${F.kw ? `<button class="cu-clear"${B.cb('cuClear')} aria-label="清除">${I('xmark', 12)}</button>` : ''}</div>`;
      let body;
      if (!list.length && !filtered) body = ui.empty({ icon: 'people', title: '还没有客户' });
      else if (!list.length) body = ui.empty({ icon: 'search', title: '没有符合条件的客户', action: { label: '查看全部客户', on: {} } }).replace('<button class="btn primary"', `<button class="btn primary"${B.cb('cuClear')}`);
      else body = `<div class="cu-list" id="clubs-b-cu-list">${custRows(list)}</div>`;
      return head + top + body + '<div class="spacer"></div>';
    },
    bind: (root) => {
      const kw = root.querySelector('#clubs-b-cu-kw');
      if (!kw) return;
      let tm;
      kw.addEventListener('input', () => { clearTimeout(tm); tm = setTimeout(() => { CU.kw = kw.value.trim(); B.rr(B.top().state === 'no-match' ? 'normal' : undefined); const k2 = document.getElementById('clubs-b-cu-kw'); if (k2) { k2.focus(); k2.setSelectionRange(k2.value.length, k2.value.length); } }, 300); });
    },
  });
  B.fn.cuFilter = (i) => { CU.filter = i; B.rr(B.top().state === 'no-match' ? 'normal' : undefined); };
  B.fn.cuClear = () => { CU.filter = 0; CU.kw = ''; B.rr(B.top().state === 'no-match' || B.top().state === 'empty' ? 'normal' : undefined); };

  /* ======================= club-customer-detail =======================
     pages/club/customer-detail: nav title 客户, page title is the person's name. */
  const cdx = (r) => Math.round(r * 402 / 750);
  const cdCss = document.createElement('style');
  cdCss.textContent = `
.screen[data-page="club-customer-detail"]{background:#F3F4F4;color:#000}
.screen[data-page="club-customer-detail"]>.amb{display:none}
.screen[data-page="club-customer-detail"]>.nav{color:#000;background:#F3F4F4}
.screen[data-page="club-customer-detail"]>.nav::before,.screen[data-page="club-customer-detail"].scrolled>.nav::before{background:#F3F4F4!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important;-webkit-mask-image:none!important;mask-image:none!important;bottom:0!important}
.screen[data-page="club-customer-detail"].scrolled>.nav::after{display:none!important}
.screen[data-page="club-customer-detail"]>.nav .t{color:#000}
.screen[data-page="club-customer-detail"]>.nav .glass-btn{color:#000!important;background:transparent!important;border:0!important;box-shadow:none!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important}
.phone:has(#stack>.screen:last-child[data-page="club-customer-detail"]) .status{color:#000}
.screen[data-page="club-customer-detail"] .cd{padding:0 ${cdx(32)}px ${cdx(48)}px}
.screen[data-page="club-customer-detail"] .cd-head{position:relative;padding-right:${cdx(128)}px}
.screen[data-page="club-customer-detail"] .cd-name{margin:${cdx(48)}px 0 ${cdx(16)}px;font:${cdx(58)}px/1.22 var(--sysd);font-weight:800;letter-spacing:0;color:#000}
.screen[data-page="club-customer-detail"] .cd-ava{position:absolute;right:0;top:${cdx(32)}px;width:${cdx(112)}px;height:${cdx(112)}px;border-radius:999px;background:#EAEBEE;color:#171717;display:flex;align-items:center;justify-content:center;overflow:hidden;font:700 ${cdx(36)}px/1 var(--sys)}
.screen[data-page="club-customer-detail"] .cd-ava img{width:100%;height:100%;object-fit:cover}
.screen[data-page="club-customer-detail"] .cd-last,.screen[data-page="club-customer-detail"] .cd-amt-l,.screen[data-page="club-customer-detail"] .cd-phone{display:block;font-size:${cdx(24)}px;color:#6F6F6F}
.screen[data-page="club-customer-detail"] .cd-amt{margin-top:${cdx(32)}px}
.screen[data-page="club-customer-detail"] .cd-amt b{display:block;margin-top:${cdx(12)}px;font-size:${cdx(64)}px;font-weight:700;line-height:1.1;font-variant-numeric:tabular-nums}
.screen[data-page="club-customer-detail"] .cd-amt b.lock{font-size:${cdx(36)}px;font-weight:700;color:#6F6F6F}
.screen[data-page="club-customer-detail"] .cd-phone-row{display:flex;align-items:center;gap:${cdx(16)}px}
.screen[data-page="club-customer-detail"] .cd-phone{margin-top:${cdx(12)}px}
.screen[data-page="club-customer-detail"] .cd-call{width:${cdx(88)}px;height:${cdx(88)}px;margin-top:${cdx(4)}px;border:0;background:transparent;color:#000;display:flex;align-items:center;justify-content:center;cursor:pointer}
.screen[data-page="club-customer-detail"] .cd-sec{display:block;margin:${cdx(48)}px 0 ${cdx(16)}px;font-size:${cdx(24)}px;font-weight:500;color:#6B6B6B}
.screen[data-page="club-customer-detail"] .cd-secrow{display:flex;align-items:baseline;justify-content:space-between}
.screen[data-page="club-customer-detail"] .cd-secrow .cd-sec{margin-bottom:${cdx(16)}px}
.screen[data-page="club-customer-detail"] .cd-sec.edit{font-size:${cdx(32)}px;color:#000}
.screen[data-page="club-customer-detail"] .cd-cancel{border:0;background:transparent;color:#6B6B6B;font-size:${cdx(28)}px;cursor:pointer}
.screen[data-page="club-customer-detail"] .cd-stats{display:flex;gap:${cdx(20)}px}
.screen[data-page="club-customer-detail"] .cd-stat{flex:1;min-width:0;padding:${cdx(28)}px ${cdx(24)}px;border-radius:${cdx(32)}px;background:#EEEEEE}
.screen[data-page="club-customer-detail"] .cd-stat b{display:block;font-size:${cdx(44)}px;font-weight:700;line-height:1.15;font-variant-numeric:tabular-nums}
.screen[data-page="club-customer-detail"] .cd-stat span{display:block;margin-top:${cdx(8)}px;font-size:${cdx(22)}px;line-height:1.2;color:#6F6F6F}
.screen[data-page="club-customer-detail"] .cd-rec{display:flex;align-items:center;padding:${cdx(24)}px ${cdx(32)}px;border-radius:${cdx(32)}px;background:#fff;cursor:pointer}
.screen[data-page="club-customer-detail"] .cd-rec+.cd-rec{margin-top:${cdx(20)}px}
.screen[data-page="club-customer-detail"] .cd-date{width:${cdx(92)}px;flex:none}
.screen[data-page="club-customer-detail"] .cd-date b{display:block;font-size:${cdx(36)}px;font-weight:700}
.screen[data-page="club-customer-detail"] .cd-date span{display:block;margin-top:${cdx(8)}px;font-size:${cdx(22)}px;color:#6F6F6F}
.screen[data-page="club-customer-detail"] .cd-rec .main{flex:1;min-width:0}
.screen[data-page="club-customer-detail"] .cd-rec .main b{display:block;font-size:${cdx(32)}px;font-weight:500;overflow:hidden;white-space:nowrap;text-overflow:ellipsis}
.screen[data-page="club-customer-detail"] .cd-rec .sub{margin-top:${cdx(12)}px;font-size:${cdx(22)}px}
.screen[data-page="club-customer-detail"] .cd-rec .sub i{font-style:normal;color:#6F6F6F}
.screen[data-page="club-customer-detail"] .cd-rec .ok{color:#0B7A57}
.screen[data-page="club-customer-detail"] .cd-rec .warn{color:#96610A}
.screen[data-page="club-customer-detail"] .cd-rec .bad{color:#D0323B}
.screen[data-page="club-customer-detail"] .cd-rec .chev{flex:none;margin-left:${cdx(16)}px;color:#6F6F6F}
.screen[data-page="club-customer-detail"] .cd-none{padding:${cdx(28)}px;border:1px dashed #DBDBDB;border-radius:${cdx(32)}px;text-align:center;font-size:${cdx(28)}px;font-weight:600}
.screen[data-page="club-customer-detail"] .cd-card{padding:${cdx(24)}px ${cdx(32)}px;border-radius:${cdx(32)}px;background:#fff}
.screen[data-page="club-customer-detail"] .cd-tags{display:flex;flex-wrap:wrap;gap:${cdx(12)}px}
.screen[data-page="club-customer-detail"] .cd-tag{display:inline-flex;align-items:center;gap:${cdx(8)}px;padding:${cdx(8)}px ${cdx(20)}px;border:0;border-radius:${cdx(16)}px;background:#E6E6E6;color:#6B6B6B;font-size:${cdx(22)}px}
.screen[data-page="club-customer-detail"] .cd-foot{display:flex;align-items:center;justify-content:space-between;gap:${cdx(24)}px;margin-top:${cdx(24)}px}
.screen[data-page="club-customer-detail"] .cd-remark{flex:1;min-width:0;font-size:${cdx(22)}px;color:#6B6B6B}
.screen[data-page="club-customer-detail"] .cd-edit{flex:none;height:${cdx(64)}px;padding:0 ${cdx(32)}px;border:0;border-radius:999px;background:#000;color:#fff;font:500 ${cdx(24)}px/1 var(--sys);cursor:pointer}
.screen[data-page="club-customer-detail"] .cd-form{display:flex;align-items:center;gap:${cdx(16)}px;margin-top:${cdx(24)}px}
.screen[data-page="club-customer-detail"] .cd-input,.screen[data-page="club-customer-detail"] .cd-ta{box-sizing:border-box;border:0;border-radius:${cdx(24)}px;background:#E6E6E6;color:#000;font-size:${cdx(28)}px}
.screen[data-page="club-customer-detail"] .cd-input{flex:1;min-width:0;height:${cdx(64)}px;padding:0 ${cdx(24)}px}
.screen[data-page="club-customer-detail"] .cd-input::placeholder,.screen[data-page="club-customer-detail"] .cd-ta::placeholder{color:#6F6F6F}
.screen[data-page="club-customer-detail"] .cd-add{flex:none;height:${cdx(64)}px;padding:0 ${cdx(32)}px;border:0;border-radius:999px;background:#fff;color:#000;font-size:${cdx(24)}px;cursor:pointer}
.screen[data-page="club-customer-detail"] .cd-ta{display:block;width:100%;height:${cdx(160)}px;margin-top:${cdx(24)}px;padding:${cdx(24)}px;resize:none}
.screen[data-page="club-customer-detail"] .cd-card .btn.primary{margin-top:${cdx(24)}px;background:#000;color:#fff}
.screen[data-page="club-customer-detail"] .clubs-b-inline-err{margin:${cdx(16)}px 0 0}
.screen[data-page="club-customer-detail"] .clubs-b-inline-err span{color:#404040}
.screen[data-page="club-customer-detail"] .cd-sk{padding:${cdx(24)}px ${cdx(32)}px}
.screen[data-page="club-customer-detail"] .cd-sk i{display:block;height:${cdx(180)}px;margin-bottom:${cdx(32)}px;border-radius:${cdx(32)}px;background:#ECEFF3}
.screen[data-page="club-customer-detail"] .state-box,.screen[data-page="club-customer-detail"] .state-box b{color:#000}
.screen[data-page="club-customer-detail"] .state-box p{color:#404040}
.screen[data-page="club-customer-detail"] .btn.primary{background:#000;color:#fff}
`;
  document.head.appendChild(cdCss);
  const CD = { editing: false, tags: null, remark: null, draftTags: [], draftRemark: '', err: '' };
  const cdCustomer = (params) => B.customers.find((c) => String(c.id) === String(params.memberId)) || B.customers[0];
  const cdDay = (day) => { const m = /^(\d{2})-(\d{2})$/.exec(day || ''); return m ? `${Number(m[1])}月${Number(m[2])}日` : ''; };
  const CD_RECS = [
    { d: '31', m: '8月', t: '外滩夜行 · 霓虹拾光', s: '已核销', tone: 'ok' },
    { d: '12', m: '8月', t: '苏州河夜航', s: '已退款', tone: 'bad' },
    { d: '28', m: '7月', t: '外滩建筑线索', s: '待核销', tone: 'warn' },
  ];
  P.page({
    id: 'club-customer-detail', title: '客户', area: '俱乐部 · 主理人', route: '/pages/club/customer-detail/index',
    states: ['normal', 'no-amount', 'callable', 'readonly', 'no-records', 'editing', 'save-failed', 'save-unconfirmed', 'loading', 'no-permission', 'refused', 'error', 'network-error'],
    nav: { title: '客户' },
    large: false,
    render: ({ state, params }) => {
      if (state === 'loading') return `<div class="cd-sk" role="status" aria-label="正在加载客户详情">${'<i></i>'.repeat(4)}</div>`;
      if (state === 'no-permission') return ui.empty({ icon: 'lock', title: '当前身份不能查看客户', action: { label: '返回', on: { back: '' } } });
      if (state === 'refused') return ui.empty({ icon: 'info', title: '链接已失效', action: { label: '返回', on: { back: '' } } });
      if (state === 'error' || state === 'network-error') return ui.error({ icon: state === 'network-error' ? 'wifioff' : 'warn', title: '客户详情加载失败', detail: '网络异常，稍后再试一次', label: '重试加载' });
      const c = cdCustomer(params);
      if (CD.id !== c.id) { CD.id = c.id; CD.tags = c.tags.slice(); CD.remark = c.remark; CD.editing = false; }
      const editingState = state === 'editing' || state === 'save-failed' || state === 'save-unconfirmed';
      if (editingState) { if (!CD.editing) { CD.draftTags = CD.tags.slice(); CD.draftRemark = CD.remark; } CD.editing = true; }
      else CD.editing = false;
      CD.err = state === 'save-unconfirmed' ? '网络异常，标签与备注可能没保存成功，请重新打开确认' : state === 'save-failed' ? '标签与备注没保存成功，请重试' : (editingState ? CD.err : '');
      const amountLocked = state === 'no-amount';
      const records = state === 'no-records' ? [] : CD_RECS;
      const phone = state === 'callable' ? '13812345621' : c.phone;
      const callable = /^1\d{10}$/.test(phone);
      const canEdit = state !== 'readonly';
      const day = cdDay(c.day);
      const last = day ? (CD.remark ? `最近互动 ${day} · ${CD.remark}` : `最近互动 ${day}`) : '尚未发生互动';
      const ava = `<span class="cd-ava">${c.avatar ? `<img src="${esc(c.avatar)}" alt="">` : esc((c.name || '城')[0])}</span>`;
      const tag = (t, i, edit) => edit
        ? `<button class="cd-tag" type="button"${B.cb('cdRemoveTag', i)} aria-label="移除标签 ${esc(t)}">${esc(t)}<span class="cd-tag-x">×</span></button>`
        : `<span class="cd-tag">${esc(t)}</span>`;
      const view = !CD.editing
        ? `<div class="cd-card">${CD.tags.length ? `<div class="cd-tags">${CD.tags.map((t, i) => tag(t, i, false)).join('')}</div>` : ''}<div class="cd-foot"><span class="cd-remark">${CD.remark ? '备注：' + esc(CD.remark) : '还没有备注'}</span>${canEdit ? `<button class="cd-edit" type="button"${B.cb('cdEdit')} aria-label="编辑标签与备注">编辑</button>` : ''}</div></div>`
        : `<div class="cd-card">${CD.draftTags.length ? `<div class="cd-tags">${CD.draftTags.map((t, i) => tag(t, i, true)).join('')}</div>` : ''}
            <div class="cd-form"><input id="clubs-b-cd-tag" class="cd-input" maxlength="12" placeholder="加个标签，例如：常客" aria-label="新标签"><button class="cd-add" type="button"${B.cb('cdAddTag')} aria-label="添加标签">添加</button></div>
            <textarea id="clubs-b-cd-remark" class="cd-ta" maxlength="200" placeholder="备注：口味偏好、常带谁、下次要留意什么" aria-label="备注">${esc(CD.draftRemark)}</textarea>
            ${CD.err ? B.inlineErr({ title: '标签与备注没保存成功', sub: CD.err, action: '重试保存', on: { busy: '', 'busy-then': { state: 'normal', toast: '已保存' } } }) : ''}
            <button class="btn primary" id="clubs-b-cd-save" type="button"${B.cb('cdSave')}>保存</button></div>`;
      const recs = records.length
        ? records.map((r) => `<div class="cd-rec" data-push="topic-detail" data-params='{"id":"t1"}' role="button" tabindex="0" aria-label="查看活动 ${esc(r.t)}"><div class="cd-date"><b>${r.d}</b><span>${r.m}</span></div><div class="main"><b>${esc(r.t)}</b><div class="sub"><span class="${r.tone}">${r.s}</span><i> · 查看活动</i></div></div><span class="chev">${I('chev', cdx(28))}</span></div>`).join('')
        : '<div class="cd-none">暂无参与记录</div>';
      return `<div class="cd"><div class="cd-head"><h1 class="cd-name">${esc(c.name)}</h1>${ava}</div>
        <span class="cd-last">${esc(last)}</span>
        <div class="cd-amt"><span class="cd-amt-l">累计实付</span><b class="${amountLocked ? 'lock' : ''}">${amountLocked ? '无查看权限' : '¥1,280.00'}</b></div>
        ${phone ? `<div class="cd-phone-row"><span class="cd-phone">${esc(phone)}</span>${callable ? `<button class="cd-call" type="button"${B.at({ asheet: B.phoneSheet(c.name, phone) })} aria-label="拨打 ${esc(c.name)} 的电话">${I('handset', cdx(32))}</button>` : ''}</div>` : ''}
        <span class="cd-sec">客户概览</span>
        <div class="cd-stats">${[[c.verified, '到店次数'], [c.pending, '待核销'], [1, '已退款']].map(([n, l]) => `<div class="cd-stat"><b>${n}</b><span>${l}</span></div>`).join('')}</div>
        <span class="cd-sec">参与记录</span>
        ${recs}
        <div class="cd-secrow"><span class="cd-sec${CD.editing ? ' edit' : ''}">${CD.editing ? '编辑标签与备注' : '标签与备注'}</span>${CD.editing ? `<button class="cd-cancel" type="button"${B.cb('cdCancel')} aria-label="取消编辑标签与备注">取消</button>` : ''}</div>
        ${view}</div>`;
    },
    bind: (root) => {
      const ta = root.querySelector('#clubs-b-cd-remark');
      if (ta) ta.addEventListener('input', () => { CD.draftRemark = ta.value; const n = root.querySelector('#clubs-b-cd-n'); if (n) n.textContent = ta.value.length; });
      const ti = root.querySelector('#clubs-b-cd-tag');
      if (ti) ti.addEventListener('keydown', (e) => { if (e.key === 'Enter') B.fn.cdAddTag(); });
    },
  });
  B.fn.cdEdit = () => { CD.editing = true; CD.draftTags = CD.tags.slice(); CD.draftRemark = CD.remark; CD.err = ''; B.rr('editing'); };
  B.fn.cdCancel = () => { CD.editing = false; CD.err = ''; B.rr('normal'); };
  B.fn.cdRemoveTag = (i) => { CD.draftTags.splice(i, 1); B.rr(); };
  B.fn.cdAddTag = () => {
    const el = document.getElementById('clubs-b-cd-tag'); const v = el ? el.value.trim() : '';
    if (!v) { P.toast('先输入标签'); return; }
    if (v.length > 12) { P.toast('单个标签最多 12 字'); return; }
    if (CD.draftTags.length >= 8) { P.toast('标签最多 8 个'); return; }
    if (!CD.draftTags.includes(v)) CD.draftTags.push(v);
    B.rr();
    setTimeout(() => { const n = document.getElementById('clubs-b-cd-tag'); if (n) n.focus(); }, 30);
  };
  B.fn.cdSave = (_, el) => {
    if (CD.draftRemark.length > 200) { P.toast('备注最多 200 字'); return; }
    el.classList.add('busy'); el.textContent = '';
    setTimeout(() => { CD.tags = CD.draftTags.slice(); CD.remark = CD.draftRemark.trim(); CD.editing = false; CD.err = ''; B.rr('normal'); P.toast('已保存'); }, 900);
  };

  /* ======================= club-settlement (俱乐部结算) ======================= */
  const topicsS = [
    { name: '外滩建筑线索', amount: '¥6,240.00', lines: ['原始应结 ¥6,500.00', '已执行调整 -¥260.00', '核算净额 ¥6,240.00', '已到账 8月28日'], paid: '实付 ¥7,800.00', chip: '已入账', ok: true },
    { name: '苏州河夜航', amount: '¥6,240.00', lines: ['原始应结 ¥6,240.00', '已执行调整 ¥0.00', '核算净额 ¥6,240.00', '结算中'], paid: '实付 ¥7,800.00', chip: '待入账', ok: false, showPaid: true },
  ];
  const sessionsS = [{ name: '外滩夜行 · 霓虹拾光 · 8月31日场', net: '¥2,816.00', date: '8月31日 14:00', gross: '¥3,072.00', fee: '平台服务费 6%', feeText: '¥184.32', merchant: '¥71.68', payee: '收款人 · 主理人本人' }];
  P.page({
    id: 'club-settlement', title: '俱乐部结算', area: '俱乐部 · 主理人', route: '/pages/club/settlement/index',
    states: ['normal', 'admin', 'zero-balance', 'empty', 'clubs', 'loading', 'error', 'offline', 'missing-param', 'signed-out', 'export-failed'],
    refs: { normal: 'F58-club-settlement-ready' },
    nav: { title: '' },
    sheets: {
      topic: () => `<h4>${esc(topicsS[0].name)} · 主题结算</h4><div class="pad">${[...topicsS[0].lines, topicsS[0].paid, '平台服务费 6%', '入账单号 ST-20260828-0142'].map((l) => `<div class="clubs-b-kv"><span>${esc(l.split(' ')[0])}</span><span>${esc(l.split(' ').slice(1).join(' ') || '—')}</span></div>`).join('')}</div><div class="pad" style="margin-top:12px"><button class="btn secondary" data-toast="对账单已复制">复制对账单</button></div>`,
      session: () => `<h4>本场结算明细</h4><div class="pad">${[['日期', sessionsS[0].date], ['销售额', sessionsS[0].gross], [sessionsS[0].fee, sessionsS[0].feeText], ['商家核销费', sessionsS[0].merchant], ['本场净入', sessionsS[0].net], ['收款', '主理人本人 · 微信']].map(([k, v]) => `<div class="clubs-b-kv"><span>${k}</span><span>${v}</span></div>`).join('')}</div><div class="pad" style="margin-top:12px"><button class="btn secondary" data-push="club-topic-detail" data-params='{"topicId":"9"}'>查看这场活动</button></div>`,
      ledger: () => `<h4>核销 #20831</h4><div class="pad">${[['记录编号', 'CL-0831-07'], ['凭证', 'CY083101'], ['金额', '¥45.00'], ['状态', '已计酬']].map(([k, v]) => `<div class="clubs-b-kv"><span>${k}</span><span>${v}</span></div>`).join('')}</div><div class="pad" style="margin-top:12px"><button class="btn secondary" data-toast="已为你接通客服">有疑问请联系客服</button></div>`,
      settleRef: () => `<h4>标记已线下结清？</h4><div class="field"><label>转账凭证号（选填）</label><input maxlength="80" placeholder="转账凭证号（选填）" aria-label="转账凭证号（选填）" data-ref-voucher></div><div class="pad"><button class="btn primary"${B.cb('settleRef')}>标记已结清</button></div>`,
      stage: () => `<h4>资金阶段</h4><div class="pad small muted gap8"><span>待结算（活动未结束）：活动结束后进入客诉期。</span><span>客诉处理中：客诉期内的金额暂不可提现。</span><span>可提现：可以联系平台客服发起提现。</span></div><div class="pad" style="margin-top:14px"><button class="btn secondary" data-close>知道了</button></div>`,
    },
    render: ({ state }) => {
      const head = B.pt('俱乐部结算');
      if (state === 'loading') return head + B.loading('正在加载结算数据');
      if (state === 'signed-out') return head + ui.signedOut({ title: '登录后查看', detail: '请登录后查看' });
      if (state === 'missing-param') return head + ui.empty({ icon: 'warn', title: '链接已失效', action: { label: '返回', primary: false, on: { back: '' } } });
      if (state === 'error') return head + ui.error({ title: '结算数据暂不可用', detail: '结算数据需要重新加载', label: '重新加载' });
      if (state === 'offline') return head + ui.offline() + ui.error({ icon: 'wifioff', title: '网络连接失败', detail: '网络没有连上', label: '重新加载' });
      if (state === 'clubs') return head + `<div class="group-title" style="margin-top:0">选择要查看结算的俱乐部</div><div class="clubs-b-card">${P.data.clubs.map((c) => B.row({ title: c.name, on: { state: 'normal' } })).join('')}</div>`;
      const owner = state !== 'admin';
      const withdraw = state === 'zero-balance' ? 'zero' : state === 'admin' ? 'unknown' : 'positive';
      const ledger = owner ? `${B.sec('俱乐部直接付款')}<div class="clubs-b-card">${[['核销 #20831', '记录编号 CL-0831-07 · 凭证 CY083101', '¥45.00'], ['核销 #20817', '记录编号 CL-0830-02 · 凭证 CY083044', '¥45.00']].map(([t, s, v]) => B.row({ title: t, sub: s, value: v, on: { sheet: 'ledger' } })).join('')}</div><div class="clubs-b-note">有疑问请联系客服 <button class="link small" data-toast="已为你接通客服">联系客服</button></div>` : '';
      const stages = owner ? `${B.sec('资金', '<button class="link" data-sheet="stage">说明 ' + I('info', 14) + '</button>')}<div class="clubs-b-stat3">${[['¥3,072', '待结算（活动未结束）'], ['¥1,280', '客诉处理中'], [withdraw === 'zero' ? '¥0' : '¥8,128', '可提现']].map(([n, l]) => `<div data-sheet="stage" role="button" tabindex="0"><b style="font-size:20px">${n}</b><span>${l}</span></div>`).join('')}</div>` : '';
      const payout = owner ? `<div style="margin-top:12px">${`<div class="clubs-b-card">${B.row({ title: '个人收款', value: '已绑定', tone: 'ok', on: { push: 'club-payout', params: { clubId: '42' }, pstate: 'bound' } })}</div>`}</div>` : '';
      if (state === 'empty') return head + ledger + stages + payout + ui.empty({ icon: 'tray', title: '还没有平台分润记录', detail: '主题有报名并完成结算后，分润会出现在这里' });
      const hint = withdraw === 'zero' ? '<div class="clubs-b-hint">客诉期结束后可提现</div>' : withdraw === 'unknown' ? '<div class="clubs-b-hint">仅主理人可发起提现</div>' : '';
      const reason = withdraw === 'zero' ? '客诉期结束后可提现' : '仅主理人可发起提现';
      return `${head}${ledger}${stages}${payout}
        <div style="margin-top:14px" class="clubs-b-card"><div style="padding:16px"><div class="small faint">已入账分润</div><div style="font:800 34px var(--sysd);margin-top:10px;font-variant-numeric:tabular-nums">¥12,480.00</div></div></div>
        <div class="pad" style="margin-top:12px"><button class="btn ${withdraw === 'positive' ? 'primary' : 'secondary'}" style="${withdraw === 'positive' ? '' : 'opacity:.45'}" ${withdraw === 'positive' ? `data-dialog='${esc(JSON.stringify({ title: '联系平台客服提现', msg: '可提现 ¥8,128.00。客服会核对收款信息后为你发起提现。', ok: '联系客服', then: { toast: '已为你接通客服' } }))}'` : `data-toast="${reason}"`} aria-label="联系平台客服提现${withdraw === 'zero' ? '，当前可提现为 0' : withdraw === 'unknown' ? '，可提现余额待确认' : ''}">联系平台客服提现</button></div>${hint}
        ${owner ? `${B.sec('各场次结算')}<div class="clubs-b-card">${sessionsS.map((s) => `<div class="clubs-b-row" data-sheet="session" role="button" tabindex="0" style="align-items:flex-start"><div class="tx"><div class="between"><b style="font:600 15px var(--sysd)">${esc(s.name)}</b><b style="font:700 15px var(--sysd)">${s.net}</b></div><span>${s.date}</span><span>销售额 ${s.gross}</span><span>${s.fee} ${s.feeText}</span><span>商家核销费 ${s.merchant}</span><span>${s.payee}</span></div></div>`).join('')}</div>` : ''}
        ${B.sec('各主题结算')}<div class="gap12">${topicsS.map((t) => `<div class="clubs-b-card" style="padding:16px;cursor:pointer" data-sheet="topic" role="button" aria-label="${esc(t.name)} 主题结算"><div class="between"><b style="font:700 17px var(--sysd)">${esc(t.name)}</b><b style="font:700 15px var(--sysd)">${t.amount}</b></div><div class="between" style="align-items:flex-end;margin-top:8px"><div class="small faint gap8" style="gap:3px">${t.lines.map((l) => `<span>${esc(l)}</span>`).join('')}${t.showPaid ? `<span>${t.paid}</span>` : ''}</div><span class="row small"><span class="clubs-b-badge ${t.ok ? 'ok' : 'warn'}">${t.chip}</span>${I('chev', 13)}</span></div></div>`).join('')}</div>
        ${owner ? `${B.sec('自由探索结算（参考）')}<div class="clubs-b-card" style="padding:16px"><p class="small muted" style="margin:0">参考金额，平台不代收代付，由主办方与店铺线下结款</p><div class="between" style="margin-top:12px"><b>外滩夜行 · 老码头</b><span class="small">待线下结款</span></div><div class="row" style="gap:8px;margin-top:14px"><button class="btn secondary" data-sheet="settleRef">标记已结清</button><button class="btn secondary" data-dialog='${esc(JSON.stringify({ title: '对账表已生成', ok: '发送到微信', cancel: '取消', then: { toast: '已复制对账表内容' } }))}'>导出</button></div></div>` : ''}
        <div class="clubs-b-hint" style="margin:16px 16px 0">金额以平台入账记录为准，前端不做计算</div><div class="spacer"></div>`;
    },
    bind: (root, { state }) => {
      if (state === 'export-failed') setTimeout(() => { if (root.isConnected) P.toast('导出失败，请重试'); }, 280);
    },
  });
  B.fn.settleRef = () => {
    const v = ((document.querySelector('[data-ref-voucher]') || {}).value || '').trim();
    if (v.length > 64) { P.toast('凭证号最多 64 字'); return; }
    P.closeOverlays();
    P.toast('已标记结清');
  };

  /* ======================= club-payout (个人收款) ======================= */
  P.page({
    id: 'club-payout', title: '个人收款', area: '俱乐部 · 主理人', route: '/pages/club/payout-receiver/index',
    states: ['normal', 'bound', 'paused', 'binding', 'bind-failed', 'unbind-failed', 'loading', 'error', 'missing-param', 'no-club'],
    refs: { 'missing-param': 'F315-club-payout-receiver-missing-param' },
    nav: { title: '' },
    sheets: {
      unbind: () => B.dangerSheet({ title: '解除个人收款？', rows: [['warn', '解除后新的俱乐部收入会暂停，重新绑定后继续']], confirm: '解除绑定', on: { busy: '', 'busy-then': { state: 'normal', toast: '已解除绑定' } } }),
    },
    render: ({ state }) => {
      const head = B.pt('个人收款');
      if (state === 'loading') return head + B.loading('正在加载个人收款');
      if (state === 'error') return head + ui.error({ title: '个人收款加载失败', detail: '网络异常，请重试', label: '重新加载' });
      if (state === 'missing-param') return head + ui.empty({ icon: 'warn', title: '没有找到这个俱乐部', action: { label: '返回', primary: false, on: { back: '' } } });
      if (state === 'no-club') return head + ui.empty({ icon: 'people', title: '还没有自己的俱乐部', action: { label: '创建俱乐部', on: { push: 'club-create' } } });
      const s = state === 'bound' || state === 'unbind-failed' ? { t: '已绑定', c: 'ok' } : state === 'paused' ? { t: '已暂停', c: 'warn' } : { t: '未绑定', c: '' };
      const rows = [B.row({ title: '状态', value: s.t, tone: s.c })];
      if (state === 'paused') rows.push(B.row({ title: '原因', value: '绑定尚未确认' }));
      rows.push(B.row({ title: '收款', value: '平台开通后开始' }));
      const busy = state === 'binding';
      const bindDlg = { title: '绑定个人收款', msg: '收入将分账到你本人的微信，绑定后可随时解除。', ok: '同意并绑定', then: { state: 'binding' } };
      const act = state === 'bound' ? '' : `<button class="btn primary${busy ? ' busy' : ''}"${busy ? ' disabled' : ` data-dialog='${esc(JSON.stringify(bindDlg))}'`}>${busy ? '' : state === 'paused' ? '重新绑定' : '同意并绑定'}</button>`;
      const unbind = state === 'bound' || state === 'paused' || state === 'unbind-failed' ? '<button class="btn secondary" data-sheet="unbind">解除绑定</button>' : '';
      return `${head}<div class="clubs-b-card">${rows.join('')}</div><div class="clubs-b-cta">${act}${unbind}</div>
        <div class="clubs-b-note" style="margin-top:14px">只认服务端给的绑定状态，不在端上推断资金结果。</div>`;
    },
    bind: (root, { state }) => {
      if (state === 'binding') setTimeout(() => { if (root.isConnected) { P.nav.setState('bound'); P.toast('已绑定'); } }, 1100);
      if (state === 'bind-failed') setTimeout(() => { if (root.isConnected) P.toast('绑定失败，请重试'); }, 300);
      if (state === 'unbind-failed') setTimeout(() => {
        if (!root.isConnected) return;
        P.openDialog({ title: '没能完成', msg: '解除失败，请重试', ok: '重试', cancel: '先不弄了', icon: 'error', then: { close: '' } });
        const ok = document.querySelector('#dialog .acts .rv-btn.pri');
        if (ok) ok.addEventListener('click', () => P.toast('网络异常，请重试'), { once: true });
      }, 300);
    },
  });
})(window.Proto);
