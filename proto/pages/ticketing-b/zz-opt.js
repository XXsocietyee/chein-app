/* ticketing-b · withdraw-apply follows the mini-program policy (utils/withdraw-cs.js, 2026-11-26): withdrawals are handled by
   platform customer service offline — no bank form, no submit; the page shows balances and opens the CS layer.
   Refund confirm and the ticket wallet stay as rebuilt from the mini-program. No half-refund screen, companion seats, or Apple Wallet pass. */
(function (P) {
  'use strict';
  const { ui } = P;
  const I = P.icon;
  const at = P.ui.attrs;
  const B = P.ticketingB || {};
  const money = B.money || ((n) => '¥' + Number(n || 0).toFixed(2));

  const css = document.createElement('style');
  css.textContent = `
.ob-bal{margin:4px 16px 14px;padding:18px;border-radius:22px;background:linear-gradient(135deg,rgba(10,132,255,.28),rgba(94,92,230,.22));display:flex;flex-direction:column;gap:6px}
.ob-bal small{color:var(--ink2);font-size:13px}.ob-bal b{font:700 34px var(--sysd);font-variant-numeric:tabular-nums}
.ob-bal .split{display:flex;gap:18px;margin-top:6px;font-size:13px;color:var(--ink2)}.ob-bal .split b{font-size:15px;display:block;color:var(--ink)}
.ob-steps{margin:0 16px;display:flex;flex-direction:column;gap:0}
.ob-steps div{display:flex;gap:12px;padding:10px 0}
.ob-steps i{width:26px;height:26px;border-radius:12px;background:rgba(255,255,255,.12);display:grid;place-items:center;font:700 13px var(--sys);font-style:normal;flex:0 0 auto}
.ob-steps p{margin:0;font-size:15px;line-height:1.45}.ob-steps span{display:block;font-size:12px;color:var(--ink3)}
/* order-list: short actions that don't wrap, 44 pt targets (AUDIT-2 P1 #22) */
.ticketing-b-ob .acts{display:flex;gap:8px;flex:0 0 auto}
.ticketing-b-ob .acts button{white-space:nowrap;min-height:36px;padding:0 14px;position:relative}
.ticketing-b-ob .acts button::after{content:"";position:absolute;inset:-4px -2px}
.ticketing-b-ob .bot{gap:10px}
.ticketing-b-ob .amt{white-space:nowrap}
`;
  document.head.appendChild(css);

  /* ---------------- withdraw-apply → customer-service layer ---------------- */
  const wa = P.pages['withdraw-apply'];
  if (wa) {
    wa.states = ['normal', 'cs', 'loading', 'error', 'empty', 'signed-out'];
    Object.assign(P.stateNames || (P.stateNames = {}), { cs: '客服提现说明' });
    wa.sheets = Object.assign({}, wa.sheets, {
      'wd-cs': () => `<h4>联系平台客服提现</h4><div class="pad gap12"><p class="muted" style="margin:0;line-height:1.55">请在客服会话里确认金额。<b style="color:var(--ink)">平台不直接打款</b>，客服核对后会线下处理。</p><button class="btn primary" ${at({ push: 'channel-chat', params: { name: '城瘾客服' } })}>打开客服会话</button><button class="btn secondary" data-close>知道了</button></div>`,
    });
    wa.render = ({ state }) => {
      if (state === 'signed-out') return ui.signedOut({ title: '登录后查看收益', detail: '登录后可以查看可提现收益' });
      if (state === 'loading') return `<div class="pad gap12"><div class="sk" style="height:130px;border-radius:22px"></div><div class="sk" style="height:160px"></div></div>`;
      if (state === 'error') return ui.error({ title: '收益信息加载失败' });
      if (state === 'empty') return ui.empty({ icon: 'tray', title: '暂无可提现收益', detail: '活动结束 7 天售后期过后，收益会变为可提现。' });
      return `<div class="ob-bal" role="group" aria-label="收益余额"><small>可提现收益</small><b>${money(320)}</b><div class="split"><div>待结算<b>${money(128.5)}</b></div><div>累计收益<b>${money(1688)}</b></div></div></div>
        <div class="opt-note" style="margin:0 16px 14px;padding:12px 14px;border-radius:12px;background:rgba(255,255,255,.06);display:flex;gap:10px;font-size:13px;line-height:1.45">${I('info', 16)}<div>提现由<b>平台客服</b>线下处理，不在 App 内提交，也不需要填写银行卡。</div></div>
        <div class="group-title">怎么提现</div>
        <div class="ob-steps">
          <div><i>1</i><p>打开客服会话<span>在「城瘾客服」里说明要提现</span></p></div>
          <div><i>2</i><p>和客服确认金额<span>客服会核对可提现收益与实名信息</span></p></div>
          <div><i>3</i><p>客服线下处理<span>处理进度可在「提现记录」查看</span></p></div>
        </div>
        <div class="group" style="margin-top:14px">${P.ui.cell({ icon: 'clock', title: '提现记录', on: { push: 'withdraw-history' } })}${P.ui.cell({ icon: 'info', title: '资金阶段说明', on: { sheet: 'stages' } })}</div>
        <div style="height:120px"></div>
        <div class="cta"><button class="btn primary" ${at({ sheet: 'wd-cs' })}>联系客服提现</button></div>`;
    };
    const b0 = wa.bind;
    wa.bind = (root, ctx) => { if (b0) try { b0(root, ctx); } catch (_) { /* old bind expected the bank form */ } if (ctx.state === 'cs') setTimeout(() => P.openSheet('wd-cs'), 350); };
  }

})(window.Proto);
if (window.Proto.__dtWrap) window.Proto.__dtWrap('ticketing-b');
