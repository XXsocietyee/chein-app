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

  /* 俱乐部结算。theme-merchant。金额是服务端原文；提现只弹客服说明，不发起打款。 */
  const sx = (r) => Math.round(r * 402 / 750);
  const TOPICS = [
    { name: '外滩建筑线索', amount: '¥6,240.00', original: '¥6,500.00', adj: '-¥260.00', net: '¥6,240.00', arrived: '已到账 8月28日', paid: '实付 ¥7,800.00', status: 'settled', amountStatus: 'verified' },
    { name: '苏州河夜航', amount: '¥6,240.00', original: '¥6,240.00', adj: '¥0.00', net: '¥6,240.00', arrived: '结算中', paid: '实付 ¥7,800.00', status: 'pending', amountStatus: 'verified' },
  ];
  const TOPIC_BAD = [
    { name: '外滩建筑线索', amount: '', original: '¥6,500.00', adj: '-¥260.00', net: '¥6,240.00', arrived: '入账金额待核验', paid: '实付金额待核验', status: 'settled', amountStatus: 'unverified' },
    { name: '已撤销的夜航', amount: '¥0.00', original: '¥1,200.00', adj: '-¥1,200.00', net: '¥0.00', arrived: '已作废', paid: '实付 ¥0.00', status: 'void', amountStatus: 'verified' },
  ];
  const SESSION = { name: '外滩夜行 · 霓虹拾光 · 8月31日场', net: '¥2,816.00', date: '8月31日 14:00', gross: '¥3,072.00', feeLabel: '平台服务费 6%', fee: '¥184.32', merchant: '¥71.68', payee: '收款人 · 主理人本人' };
  if (typeof document !== 'undefined' && !document.getElementById('cset-css')) {
    const st = document.createElement('style');
    st.id = 'cset-css';
    st.textContent = `
.screen[data-page="club-settlement"]{background:#F3F4F4;color:#000}
.screen[data-page="club-settlement"]>.amb{display:none}
.phone:has(#stack>.screen:last-child[data-page="club-settlement"]) .status{color:#000}
.screen[data-page="club-settlement"]>.nav{color:#000;background:#F3F4F4}
.screen[data-page="club-settlement"]>.nav .glass-btn{color:#000!important;background:transparent!important;border:0!important;box-shadow:none!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important}
.screen[data-page="club-settlement"]>.nav::before,.screen[data-page="club-settlement"].scrolled>.nav::before{background:#F3F4F4!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important;-webkit-mask-image:none!important;mask-image:none!important}
.screen[data-page="club-settlement"].scrolled>.nav::after{display:none!important}
.cset{padding-bottom:${sx(96) + 28}px}
.cset-title{margin:${sx(48)}px 0 ${sx(16)}px;padding:0 ${sx(32)}px;font:800 ${sx(58)}px/1.22 -apple-system,BlinkMacSystemFont,sans-serif}
.cset-sec{margin:${sx(32)}px ${sx(32)}px 0}
.cset-title + .cset-sec{margin-top:0}
.cset-h{display:block;margin-bottom:${sx(20)}px;color:#404040;font:400 ${sx(24)}px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.cset-card{padding:${sx(32)}px;border-radius:${sx(24)}px;background:#fff}
.cset-card + .cset-card{margin-top:${sx(24)}px}
.cset-label{display:block;color:#6B6B6B;font:400 ${sx(22)}px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.cset-amt{display:block;margin-top:${sx(20)}px;font:800 ${sx(64)}px/1.1 -apple-system,BlinkMacSystemFont,sans-serif;font-variant-numeric:tabular-nums}
.cset-cta{margin-top:${sx(32)}px}
.cset-cta button{width:100%;height:${sx(88)}px;border:0;border-radius:999px;background:#000;color:#fff;font:600 ${sx(28)}px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.cset-gate button{height:${sx(88)}px;padding:0 ${sx(48)}px;border:0;border-radius:999px;background:#000;color:#fff;font:600 ${sx(24)}px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.cset-cta button.off{background:#f8fafc;color:#6F6F6F}
.cset-hint{display:block;margin-top:${sx(16)}px;color:#6B6B6B;font:400 ${sx(20)}px/1.3 -apple-system,BlinkMacSystemFont,sans-serif;text-align:center}
.cset-name{font:800 ${sx(32)}px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.cset-row{display:flex;align-items:center;justify-content:space-between;gap:8px}
.cset-meta{flex:1;min-width:0;display:flex;flex-direction:column;gap:${sx(8)}px;margin-top:${sx(20)}px;color:#6B6B6B;font:400 ${sx(20)}px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.cset-body{display:flex;align-items:center;gap:6px}
.cset-chip{flex:none;height:${sx(44)}px;padding:0 ${sx(12)}px;border-radius:999px;color:#6B6B6B;font:700 ${sx(20)}px/${sx(44)}px -apple-system,BlinkMacSystemFont,sans-serif}
.cset-chip.ok{background:rgba(11,122,87,.10);color:#0B7A57}
.cset-link{display:flex;align-items:center;justify-content:space-between;width:100%;border:0;background:#fff;color:#000;padding:${sx(32)}px;border-radius:${sx(24)}px;text-align:left}
.cset-lg{margin-bottom:${sx(48)}px;padding:${sx(32)}px;border-radius:${sx(32)}px;background:#fff}
.cset-lg .hd{display:flex;justify-content:space-between;gap:8px;font:600 ${sx(28)}px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.cset-lg .sub,.cset-lg .cap,.cset-lg .empty{display:block;color:#6B6B6B;font:400 ${sx(22)}px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.cset-lg .sub{margin-top:${sx(8)}px}
.cset-stats{display:flex;gap:${sx(24)}px;margin:${sx(32)}px 0}
.cset-stats b{display:block;margin-top:${sx(8)}px;font:600 ${sx(28)}px/1.2 -apple-system,BlinkMacSystemFont,sans-serif;font-variant-numeric:tabular-nums}
.cset-line{display:flex;align-items:center;gap:${sx(24)}px;padding:${sx(24)}px 0;border-top:1px solid #E8E8E8}
.cset-line .m{flex:1;min-width:0}
.cset-line .m b{display:block;font:400 ${sx(28)}px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.cset-line .amt{font:600 ${sx(28)}px/1.2 -apple-system,BlinkMacSystemFont,sans-serif;font-variant-numeric:tabular-nums}
.cset-support{display:flex;align-items:center;gap:${sx(24)}px;margin-top:${sx(24)}px;padding-top:${sx(24)}px;border-top:1px solid #E8E8E8}
.cset-support span{flex:1;color:#6B6B6B;font:400 ${sx(22)}px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.cset-pill{flex:none;height:${sx(64)}px;padding:0 ${sx(24)}px;border-radius:999px;border:1px solid #E8E8E8;background:#fff;color:#000;font:400 ${sx(22)}px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.cset-range{display:flex;align-items:center;flex-wrap:wrap;gap:${sx(16)}px;margin-top:${sx(24)}px}
.cset-range .grow{margin-left:auto}
.cset-clear{border:0;background:none;color:#6B6B6B;font:400 ${sx(22)}px/1 -apple-system,BlinkMacSystemFont,sans-serif;height:${sx(64)}px}
.cset-fs{display:flex;flex-direction:column;gap:${sx(16)}px;padding:${sx(24)}px ${sx(32)}px;border-radius:${sx(24)}px;background:#EEEEEE}
.cset-fs .r{display:flex;align-items:center;justify-content:space-between;gap:8px}
.cset-fs .l{color:#6B6B6B;font:400 ${sx(24)}px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.cset-fs .a{color:#000;font:600 ${sx(24)}px/1.2 -apple-system,BlinkMacSystemFont,sans-serif;font-variant-numeric:tabular-nums}
.cset-fs .a.strong{font-weight:700}
.cset-fs .retry{border:0;background:none;color:#000;font:600 ${sx(24)}px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.cset-ierr{display:flex;align-items:center;gap:10px;padding:${sx(16)}px 0}
.cset-ierr b{flex:1;font:600 ${sx(28)}px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.cset-ierr button{border:0;background:none;color:#000;font:600 ${sx(28)}px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.cset-badge{display:inline-flex;align-items:center;height:${sx(40)}px;padding:0 ${sx(18)}px;border-radius:999px;font:500 ${sx(24)}px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.cset-badge.warn{color:#96610A;background:rgba(150,97,10,.12)}
.cset-badge.ok{color:#0B7A57;background:rgba(11,122,87,.10)}
.cset-side{display:flex;flex-direction:column;align-items:flex-end;gap:${sx(16)}px}
.cset-ghead{display:flex;align-items:center;gap:${sx(24)}px;padding-top:${sx(24)}px;border-top:1px solid #E8E8E8}
.cset-ghead .m{flex:1;min-width:0}
.cset-ghead b{font:600 ${sx(28)}px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.cset-gate{padding:48px ${sx(32)}px 0;text-align:center}
.cset-gate b{display:block;font:600 ${sx(28)}px/1.4 -apple-system,BlinkMacSystemFont,sans-serif}
.cset-gate.lg b{font:800 ${sx(36)}px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.cset-chev{display:flex;color:#6B6B6B}
.cset-gate p{margin:8px 0 0;color:#6B6B6B;font:400 ${sx(26)}px/1.45 -apple-system,BlinkMacSystemFont,sans-serif}
.cset-gate button{margin-top:16px}
.cset-sk{display:flex;flex-direction:column;gap:12px}
.cset-sk i{display:block;height:72px;border-radius:12px;background:#ECEFF3}
.cset-mask{position:absolute;inset:0;background:rgba(0,0,0,.56);z-index:30}
.cset-modal{position:absolute;left:28px;right:28px;top:22%;z-index:31;background:#fff;color:#000;border-radius:16px;padding:22px 18px 16px}
.cset-modal b{display:block;text-align:center;font:700 17px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.cset-modal p{margin:10px 0 0;text-align:center;color:#404040;font:400 14px/1.5 -apple-system,BlinkMacSystemFont,sans-serif}
.cset-modal input{width:100%;box-sizing:border-box;margin-top:12px;height:44px;border:1px solid #E8E8E8;border-radius:10px;padding:0 12px;background:#fff;color:#000;font:400 15px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.cset-modal .err{color:#D0323B;text-align:left}
.cset-modal .acts{display:flex;gap:8px;margin-top:16px}
.cset-modal .acts button,.cset-modal .ok{flex:1;height:44px;border:0;border-radius:999px;background:#000;color:#fff;font:600 15px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.cset-modal .acts button.ghost{background:#EEEEEE;color:#000}
.cset-modal .contact{display:block;width:100%;margin-top:12px;height:40px;border-radius:999px;border:1px solid #E8E8E8;background:#fff;color:#000;font:600 14px/1 -apple-system,BlinkMacSystemFont,sans-serif}
`;
    document.head.appendChild(st);
  }

  function chip(t) {
    if (t.status === 'void') return '<span class="cset-chip">已作废</span>';
    if (t.status === 'pending') return '<span class="cset-chip">待入账</span>';
    if (t.amountStatus === 'unverified') return '<span class="cset-chip">待核验</span>';
    return '<span class="cset-chip ok">已入账</span>';
  }
  function topicCard(t) {
    const amount = t.amountStatus === 'unverified' ? '待核验' : t.amount;
    const paid = (t.status === 'void' || t.amountStatus !== 'verified') ? `<span>${esc(t.paid)}</span>` : '';
    return `<div class="cset-card"><div class="cset-row"><b class="cset-name">${esc(t.name)}</b><b class="cset-name">${esc(amount)}</b></div><div class="cset-body"><div class="cset-meta"><span>原始应结 ${esc(t.original)}</span><span>已执行调整 ${esc(t.adj)}</span><span>核算净额 ${esc(t.net)}</span><span>${esc(t.arrived)}</span>${paid}</div>${chip(t)}<span class="cset-chev">${I('chev', 13)}</span></div></div>`;
  }
  function sessionCard(personal) {
    const mid = personal ? '' : `<span>销售额 ${esc(SESSION.gross)}</span><span>${esc(SESSION.feeLabel)} ${esc(SESSION.fee)}</span>${SESSION.merchant ? `<span>商家核销费 ${esc(SESSION.merchant)}</span>` : ''}`;
    return `<div class="cset-card"><div class="cset-row"><b class="cset-name">${esc(SESSION.name)}</b><b class="cset-name">${esc(SESSION.net)}</b></div><div class="cset-meta"><span>${esc(SESSION.date)}</span>${mid}<span>${esc(SESSION.payee)}</span></div></div>`;
  }
  function ledger(mode) {
    if (mode === 'hide') return '';
    const head = `<div class="hd"><span>商家计酬</span>${mode === 'error' ? '' : '<span class="cap">2 人次</span>'}</div><span class="sub">俱乐部直接付款</span>`;
    if (mode === 'error') return `<div class="cset-lg">${head}<div class="cset-ierr">${I('info', 18)}<b>计酬账目暂未取回</b><button data-state="normal">重试</button></div></div>`;
    if (mode === 'loading') return `<div class="cset-lg">${head}<div class="cset-sk"><i></i></div></div>`;
    return `<div class="cset-lg">${head}<div class="cset-stats"><div><span class="cap">待结清</span><b>¥45</b></div><div><span class="cap">已结清</span><b>¥90</b></div><div><span class="cap">待退回</span><b>¥0</b></div></div>
      <div class="cset-line"><div class="m"><b>核销 #20831</b><span class="cap">8月31日 14:02 · 已结清</span><span class="cap">记录编号 CL-0831-07</span><span class="cap">凭证 CY083101</span></div><span class="amt">¥45</span></div>
      <div class="cset-line"><div class="m"><b>核销 #20817</b><span class="cap">8月30日 19:40 · 待结清</span><span class="cap">记录编号 CL-0830-02</span><span class="cap">凭证 CY083044</span></div><span class="amt">¥45</span></div>
      <div class="cset-support"><span>有疑问请联系客服</span><button class="cset-pill" type="button">联系客服</button></div></div>`;
  }
  function fe(mode, ranged) {
    if (mode === 'hide') return '';
    const dates = ranged
      ? `<button class="cset-pill" type="button">2026-08-01</button><button class="cset-pill" type="button">2026-08-31</button><button class="cset-clear" type="button" data-state="normal" aria-label="清除日期范围">清除</button>`
      : `<button class="cset-pill" type="button">开始日期</button><button class="cset-pill" type="button">结束日期</button>`;
    const range = `<div class="cset-range">${dates}<button class="cset-pill grow" type="button" data-dialog='${esc(JSON.stringify({ title: '对账表已生成', msg: 'fe-reference.csv', ok: '发送到微信', cancel: '取消', then: { toast: '已复制对账表内容' } }))}' aria-label="导出对账表">导出</button></div>`;
    const head = `<div class="hd"><span>自由探索结算（参考）</span></div><span class="sub">参考金额，平台不代收代付，由主办方与店铺线下结款</span>${range}`;
    if (mode === 'error') return `<div class="cset-lg">${head}<div class="cset-ierr">${I('info', 18)}<b>参考结算暂未取回</b><button data-state="normal">重试</button></div></div>`;
    return `<div class="cset-lg">${head}<div class="cset-stats"><div><span class="cap">待线下结款</span><b>¥128</b></div><div><span class="cap">已线下结清</span><b>¥64</b></div></div>
      <div class="cset-ghead"><div class="m"><b>外滩夜行 · 老码头</b><span class="cap">主办方：外滩信号台 · 核销 3 人次</span></div><button class="cset-pill" type="button" data-state="settle" aria-label="本场标记已线下结清">标记已结清</button></div>
      <div class="cset-line"><div class="m"><b>霓虹段 · 和平饭店</b><span class="cap">权益核销 · 2 人次</span><div style="margin-top:6px"><span class="cset-badge warn">待线下结款</span></div></div><div class="cset-side"><span class="amt">¥86</span></div></div></div>`;
  }
  function funds(mode) {
    if (mode === 'off') return '';
    if (mode === 'error') return `<div class="cset-fs"><div class="r"><span class="l">未到账金额暂时取不到</span><button class="retry" type="button" data-state="normal" aria-label="重新加载未到账金额">重试</button></div></div>`;
    const rows = mode === 'zero-none'
      ? `<div class="r"><span class="l">可提现</span><span class="a strong">¥0</span></div>`
      : `<div class="r"><span class="l">待结算（活动未结束）</span><span class="a">¥3072</span></div><div class="r"><span class="l">客诉期中 · 9月6日可提现</span><span class="a">¥640</span></div><div class="r"><span class="l">客诉处理中</span><span class="a">¥1280</span></div><div class="r"><span class="l">可提现</span><span class="a strong">${mode === 'zero' ? '¥0' : '¥8128'}</span></div>`;
    const note = mode === 'unknown' ? '<span class="l">部分金额待结算</span>' : '';
    return `<div class="cset-fs">${rows}${note}</div>`;
  }
  function overlay(state) {
    if (state === 'withdraw') return `<div class="cset-mask" data-state="normal"></div><div class="cset-modal" role="dialog" aria-label="联系平台客服提现"><b>联系平台客服提现</b><p>请在小程序客服会话里确认金额。平台不直接打款。</p><button class="contact" type="button">联系客服</button><div class="acts"><button class="ok" type="button" data-state="normal">知道了</button></div></div>`;
    if (state === 'settle') return `<div class="cset-mask" data-state="normal"></div><div class="cset-modal" role="dialog" aria-label="标记已线下结清？"><b>标记已线下结清？</b><input id="cset-voucher" placeholder="转账凭证号（选填）" aria-label="转账凭证号（选填）" maxlength="140"><p class="err" id="cset-verr" hidden></p><div class="acts"><button class="ghost" type="button" data-state="normal">取消</button><button type="button" data-td="settle">标记已结清</button></div></div>`;
    return '';
  }

  P.page({
    id: 'club-settlement', title: '俱乐部结算', area: '俱乐部 · 主理人', route: '/pages/club/settlement/index',
    large: false,
    states: ['normal', 'admin', 'personal', 'zero', 'zero-none', 'unknown', 'empty', 'clubs', 'loading', 'error', 'network-error', 'missing-param', 'unverified', 'ledger-error', 'fe-error', 'funds-error', 'ranged', 'export-failed', 'withdraw', 'settle'],
    refs: { normal: 'F58-club-settlement-ready' },
    nav: () => ({ title: '' }),
    render: ({ state }) => {
      const title = '<h1 class="cset-title">俱乐部结算</h1>';
      if (state === 'loading') return `<div class="cset">${title}<div class="cset-sec"><div class="cset-sk" role="status"><i></i><i></i><i></i></div></div></div>`;
      if (state === 'missing-param') return `<div class="cset">${title}<div class="cset-gate lg">${I('info', 28)}<b>链接已失效</b><button data-back>返回</button></div></div>`;
      if (state === 'network-error') return `<div class="cset">${title}<div class="cset-gate"><b>网络连接失败</b><p>网络没有连上</p><button data-state="normal">重新加载</button></div></div>`;
      if (state === 'error') return `<div class="cset">${title}<div class="cset-gate"><b>结算数据暂不可用</b><p>结算数据需要重新加载</p><button data-state="normal">重新加载</button></div></div>`;
      if (state === 'clubs') {
        const rows = (P.data.clubs || []).map((c) => `<button class="cset-link" type="button" data-state="normal"><span class="cset-name">${esc(c.name)}</span><span class="cset-chev">${I('chev', 13)}</span></button>`).join('');
        return `<div class="cset">${title}<div class="cset-sec" style="display:flex;flex-direction:column;gap:${sx(24)}px">${rows}</div></div>`;
      }
      const owner = state !== 'admin' && state !== 'personal';
      const personal = state === 'personal';
      const showFunds = owner || personal;
      const led = !owner ? '' : (state === 'ledger-error' ? ledger('error') : ledger('ready'));
      const feHtml = fe(state === 'fe-error' ? 'error' : state === 'empty' ? 'hide' : 'ready', state === 'ranged');
      const fundsHtml = !showFunds ? '' : funds(state === 'funds-error' ? 'error' : state === 'zero' ? 'zero' : state === 'zero-none' ? 'zero-none' : state === 'unknown' ? 'unknown' : 'ready');
      const payout = owner ? `<div class="cset-sec"><button class="cset-link" type="button" data-push="club-payout" aria-label="个人收款"><span class="cset-name">个人收款</span><span class="cset-chev">${I('chev', 13)}</span></button></div>` : '';
      const blocks = `${led ? `<div class="cset-sec">${led}</div>` : ''}${feHtml ? `<div class="cset-sec">${feHtml}</div>` : ''}${fundsHtml ? `<div class="cset-sec">${fundsHtml}</div>` : ''}${payout}`;
      if (state === 'empty') return `<div class="cset">${title}${blocks}<div class="cset-gate"><b>还没有平台分润记录</b></div></div>`;
      const topics = state === 'unverified' ? TOPIC_BAD : TOPICS;
      const unverifiedNote = state === 'unverified' ? '<span class="cset-label">1 笔已结算记录缺少入账证据，合计待核验</span>' : '';
      const amount = state === 'unverified' ? '金额待核验' : '¥12,480.00';
      let withdraw = 'positive';
      let hint = '';
      let toast = '';
      if (state === 'zero') { withdraw = 'zero'; hint = '客诉期结束后可提现'; toast = hint; }
      else if (state === 'zero-none') { withdraw = 'zero'; toast = '当前没有可提现余额'; }
      else if (state === 'unknown' || state === 'funds-error') { withdraw = 'unknown'; toast = '可提现余额还在确认'; }
      else if (state === 'admin') { withdraw = 'unknown'; hint = '仅主理人可发起提现'; toast = hint; }
      else if (state === 'personal') { withdraw = 'positive'; }
      const cta = withdraw === 'positive'
        ? `<button type="button" data-state="withdraw" aria-label="联系平台客服提现">联系平台客服提现</button>`
        : `<button class="off" type="button" data-toast="${esc(toast)}" aria-label="联系平台客服提现，${withdraw === 'zero' ? '当前可提现为 0' : '可提现余额待确认'}">联系平台客服提现</button>`;
      const base = state === 'withdraw' || state === 'settle' ? 'normal' : state;
      const body = `${title}${blocks}
        <div class="cset-sec"><div class="cset-card"><span class="cset-label">已入账分润</span><span class="cset-amt">${esc(amount)}</span>${unverifiedNote}</div><div class="cset-cta">${cta}</div>${hint ? `<span class="cset-hint">${esc(hint)}</span>` : ''}</div>
        <div class="cset-sec"><span class="cset-h">各场次结算</span>${sessionCard(personal || base === 'personal')}</div>
        <div class="cset-sec"><span class="cset-h">各主题结算</span>${topics.map(topicCard).join('')}</div>`;
      return `<div class="cset">${body}</div>${overlay(state)}`;
    },
    bind(el, ctx) {
      if (ctx.state === 'export-failed') setTimeout(() => { if (el.isConnected) P.toast('导出失败，请重试'); }, 280);
      el.querySelectorAll('[data-td]').forEach((node) => {
        node.addEventListener('click', (ev) => {
          ev.stopPropagation();
          if (node.getAttribute('data-td') !== 'settle') return;
          const input = el.querySelector('#cset-voucher');
          const err = el.querySelector('#cset-verr');
          const v = input ? input.value.trim() : '';
          if (v.length > 64) {
            if (err) { err.hidden = false; err.textContent = '凭证号最多 64 字'; }
            return;
          }
          P.nav.setState('normal');
          P.toast('已标记结清');
        });
      });
    },
  });
  /* 个人收款。theme-merchant。只展示服务端状态；绑定先确认，解除走危险确认。 */
  const pr = (r) => Math.round(r * 402 / 750);
  if (typeof document !== 'undefined' && !document.getElementById('cpr-css')) {
    const st = document.createElement('style');
    st.id = 'cpr-css';
    st.textContent = `
.screen[data-page="club-payout"]{background:#F3F4F4;color:#000}
.screen[data-page="club-payout"]>.amb{display:none}
.phone:has(#stack>.screen:last-child[data-page="club-payout"]) .status{color:#000}
.screen[data-page="club-payout"]>.nav{color:#000;background:#F3F4F4}
.screen[data-page="club-payout"]>.nav .glass-btn{color:#000!important;background:transparent!important;border:0!important;box-shadow:none!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important}
.screen[data-page="club-payout"]>.nav::before,.screen[data-page="club-payout"].scrolled>.nav::before{background:#F3F4F4!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important;-webkit-mask-image:none!important;mask-image:none!important}
.screen[data-page="club-payout"].scrolled>.nav::after{display:none!important}
.cpr{padding:0 ${pr(32)}px ${pr(96)+28}px}
.cpr-title{margin:${pr(48)}px 0 ${pr(16)}px;font:800 ${pr(58)}px/1.22 -apple-system,BlinkMacSystemFont,sans-serif}
.cpr-card{border-radius:${pr(24)}px;background:#fff;overflow:hidden}
.cpr-row{min-height:${pr(88)}px;padding:0 ${pr(32)}px;display:flex;align-items:center;justify-content:space-between;gap:12px}
.cpr-row span{color:#404040;font:400 ${pr(28)}px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.cpr-row b{font:700 ${pr(28)}px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.cpr-row b.ok{color:#0B7A57}
.cpr-row b.warn{color:#96610A}
.cpr-act{margin-top:${pr(32)}px}
.cpr-act button{width:100%;height:${pr(88)}px;border:0;border-radius:999px;font:600 ${pr(28)}px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.cpr-act .pri{background:#000;color:#fff}
.cpr-act .sec{background:#EEEEEE;color:#000}
.cpr-act .pri.busy{color:transparent}
.cpr-gate{padding:48px 8px 0;text-align:center}
.cpr-gate b{display:block;font:800 ${pr(36)}px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.cpr-gate p{margin:8px 0 0;color:#6B6B6B;font:400 ${pr(26)}px/1.45 -apple-system,BlinkMacSystemFont,sans-serif}
.cpr-gate button{margin-top:14px;height:${pr(88)}px;padding:0 ${pr(40)}px;border:0;border-radius:999px;background:#000;color:#fff;font:600 ${pr(24)}px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.cpr-sk i{display:block;height:64px;margin-bottom:12px;border-radius:12px;background:#ECEFF3}
.cpr-mask{position:absolute;inset:0;background:rgba(0,0,0,.56);z-index:30}
.cpr-sheet{position:absolute;left:0;right:0;bottom:0;z-index:31;background:#fff;border-radius:24px 24px 0 0;padding:22px 18px 28px}
.cpr-sheet b{display:block;font:700 18px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.cpr-sheet p{margin:10px 0 0;color:#404040;font:400 14px/1.5 -apple-system,BlinkMacSystemFont,sans-serif}
.cpr-sheet .row{display:flex;gap:8px;align-items:flex-start;margin-top:14px;color:#404040;font:400 14px/1.45 -apple-system,BlinkMacSystemFont,sans-serif}
.cpr-sheet .acts{display:flex;flex-direction:column;gap:8px;margin-top:18px}
.cpr-sheet button{height:48px;border:0;border-radius:999px;font:600 16px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.cpr-sheet .go{background:#D0323B;color:#fff}
.cpr-sheet .no{background:#EEEEEE;color:#000}
`;
    document.head.appendChild(st);
  }
  const BIND = { title: '绑定个人收款', msg: '收入将分账到你本人的微信，绑定后可随时解除。', ok: '同意并绑定', cancel: '取消', then: { state: 'binding' } };

  P.page({
    id: 'club-payout', title: '个人收款', area: '俱乐部 · 主理人', route: '/pages/club/payout-receiver/index',
    large: false,
    states: ['normal', 'bound', 'bound-wait', 'paused', 'binding', 'bind-failed', 'login-failed', 'unbind', 'unbind-failed', 'loading', 'error', 'error-net', 'error-clubs', 'missing', 'no-club'],
    refs: { missing: 'F315-club-payout-receiver-missing-param' },
    nav: () => ({ title: '' }),
    render: ({ state }) => {
      const title = '<h1 class="cpr-title">个人收款</h1>';
      if (state === 'loading') return `<div class="cpr">${title}<div class="cpr-sk" role="status"><i></i><i></i></div></div>`;
      if (state === 'error' || state === 'error-net' || state === 'error-clubs') {
        const sub = state === 'error-net' ? '网络异常，请重试' : state === 'error-clubs' ? '俱乐部信息加载失败' : '个人收款状态暂不可用';
        return `<div class="cpr">${title}<div class="cpr-gate"><b>个人收款加载失败</b><p>${sub}</p><button data-state="normal">重新加载</button></div></div>`;
      }
      if (state === 'missing') return `<div class="cpr">${title}<div class="cpr-gate">${I('warn', 28)}<b>没有找到这个俱乐部</b><button data-back>返回</button></div></div>`;
      if (state === 'no-club') return `<div class="cpr">${title}<div class="cpr-gate"><b>还没有自己的俱乐部</b><button data-push="club-create">创建俱乐部</button></div></div>`;
      const paused = state === 'paused';
      const bound = state === 'bound' || state === 'bound-wait' || paused;
      const tone = state === 'bound' || state === 'bound-wait' ? 'ok' : paused ? 'warn' : '';
      const label = state === 'bound' || state === 'bound-wait' ? '已绑定' : paused ? '已暂停' : '未绑定';
      const showPay = state !== 'bound';
      const rows = `<div class="cpr-row" aria-label="状态，${label}"><span>状态</span><b class="${tone}">${label}</b></div>`
        + (paused ? '<div class="cpr-row" aria-label="原因，绑定尚未确认"><span>原因</span><b>绑定尚未确认</b></div>' : '')
        + (showPay ? '<div class="cpr-row" aria-label="收款，平台开通后开始"><span>收款</span><b>平台开通后开始</b></div>' : '');
      const busy = state === 'binding';
      let acts = '';
      if (!bound) acts += `<div class="cpr-act"><button class="pri${busy ? ' busy' : ''}" type="button" ${busy ? 'disabled' : `data-dialog='${esc(JSON.stringify(BIND))}'`}>${busy ? '' : '同意并绑定'}</button></div>`;
      else if (paused) acts += `<div class="cpr-act"><button class="pri${busy ? ' busy' : ''}" type="button" ${busy ? 'disabled' : `data-dialog='${esc(JSON.stringify(BIND))}'`}>重新绑定</button></div>`;
      if (bound) acts += `<div class="cpr-act"><button class="sec" type="button" data-state="unbind">解除绑定</button></div>`;
      const sheet = state === 'unbind' || state === 'unbind-failed'
        ? `<div class="cpr-mask" data-state="${state === 'unbind-failed' ? 'bound' : 'bound'}"></div><div class="cpr-sheet" role="dialog" aria-label="解除个人收款？"><b>解除个人收款？</b><div class="row">${I('warn', 16)}<span>解除后新的俱乐部收入会暂停，重新绑定后继续</span></div>${state === 'unbind-failed' ? '<p>解除失败，请重试</p>' : ''}<div class="acts"><button class="go" type="button" data-td="unbind">解除绑定</button><button class="no" type="button" data-state="bound">取消</button></div></div>`
        : '';
      return `<div class="cpr">${title}<div class="cpr-card">${rows}</div>${acts}</div>${sheet}`;
    },
    bind(el, ctx) {
      el.querySelectorAll('[data-td="unbind"]').forEach((node) => {
        node.addEventListener('click', (ev) => { ev.stopPropagation(); P.nav.setState('normal'); P.toast('已解除绑定'); });
      });
      if (ctx.state === 'binding') setTimeout(() => { if (el.isConnected) { P.nav.setState('bound'); P.toast('已绑定'); } }, 900);
      if (ctx.state === 'bind-failed') setTimeout(() => { if (el.isConnected) P.toast('绑定失败，请重试'); }, 280);
      if (ctx.state === 'login-failed') setTimeout(() => { if (el.isConnected) P.toast('微信登录失败，请重试'); }, 280);
    },
  });
})(window.Proto);
