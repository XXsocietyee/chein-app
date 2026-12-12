/* ticketing-b · optimisation pass (gap report #4, #5 refund, #14, #25; ADA accessibility)
   - withdraw-apply follows the mini-program policy (utils/withdraw-cs.js, 2026-11-26): withdrawals are handled by
     platform customer service offline — no bank form, no submit; the page shows balances and opens the CS layer.
   - refund: "50%-refund" confirm state for the 24-hour window.
   - ticket wallet: companion seats (seats friends gave you), squad-pass invite, "按主题查看" → topic-tickets.
   - ticket-detail: real Apple Wallet pass preview sheet. */
(function (P) {
  'use strict';
  const { ui, esc } = P;
  const I = P.icon;
  const at = P.ui.attrs;
  const B = P.ticketingB || {};
  const money = B.money || ((n) => '¥' + Number(n || 0).toFixed(2));

  const css = document.createElement('style');
  css.textContent = `
.ob-bal{margin:4px 16px 14px;padding:18px;border-radius:22px;background:linear-gradient(135deg,rgba(10,132,255,.28),rgba(94,92,230,.22));display:flex;flex-direction:column;gap:6px}
.ob-bal small{color:var(--ink2);font-size:13px}.ob-bal b{font:700 34px var(--sysd);font-variant-numeric:tabular-nums}
.ob-bal .split{display:flex;gap:18px;margin-top:6px;font-size:13px;color:var(--ink2)}.ob-bal .split b{font-size:16px;display:block;color:var(--ink)}
.ob-steps{margin:0 16px;display:flex;flex-direction:column;gap:0}
.ob-steps div{display:flex;gap:12px;padding:10px 0}
.ob-steps i{width:26px;height:26px;border-radius:13px;background:rgba(255,255,255,.12);display:grid;place-items:center;font:700 13px var(--sys);font-style:normal;flex:0 0 auto}
.ob-steps p{margin:0;font-size:14.5px;line-height:1.45}.ob-steps span{display:block;font-size:12.5px;color:var(--ink3)}
.ob-seats{margin:0 16px 14px;padding:14px;border-radius:18px;background:rgba(255,255,255,.07);display:flex;flex-direction:column;gap:10px}
.ob-seats .hd{display:flex;justify-content:space-between;align-items:center}
.ob-seats .hd b{font:700 16px var(--sysd)}
.ob-seat{display:flex;gap:12px;align-items:center}
.ob-seat img{width:40px;height:40px;border-radius:50%;object-fit:cover}
.ob-seat .tx{flex:1;min-width:0}.ob-seat .tx b{display:block;font-size:15px}.ob-seat .tx span{font-size:12.5px;color:var(--ink3)}
.ob-pass{margin:4px 16px 14px;border-radius:18px;overflow:hidden;background:#1E2A2A;color:#fff;box-shadow:0 18px 40px rgba(0,0,0,.45)}
.ob-pass .top{display:flex;justify-content:space-between;align-items:center;padding:14px 16px 6px;font:600 13px var(--sys)}
.ob-pass .top b{font:700 15px var(--sysd)}
.ob-pass .ttl{padding:4px 16px 10px;font:700 24px var(--sysd)}
.ob-pass .f{display:grid;grid-template-columns:1fr 1fr 1fr;gap:6px;padding:0 16px 12px}
.ob-pass .f small{display:block;font-size:12px;letter-spacing:.06em;text-transform:uppercase;color:rgba(255,255,255,.6)}
.ob-pass .f b{font:600 15px var(--sys)}
.ob-pass .qr{margin:6px auto 16px;width:150px;height:150px;border-radius:12px;background:#fff;color:#000;display:grid;place-items:center}
.ob-addwallet{display:flex;align-items:center;justify-content:center;gap:8px;height:52px;margin:0 16px;border-radius:14px;background:#000;color:#fff;border:1px solid rgba(255,255,255,.35);font:600 16px var(--sys);cursor:pointer;width:calc(100% - 32px)}
.ob-pills{display:flex;gap:8px;justify-content:center;margin:8px 16px 0;position:relative;z-index:3}
.ob-pill{display:inline-flex;align-items:center;gap:6px;min-height:44px;padding:0 14px;border-radius:22px;border:.5px solid rgba(255,255,255,.14);background:rgba(255,255,255,.08);white-space:nowrap;color:var(--ink);font:500 13px var(--sys);cursor:pointer}
.ob-pill b{min-width:20px;height:20px;border-radius:10px;background:#FF453A;color:#fff;font-size:12px;display:inline-grid;place-items:center}
.ob-pills-wl{position:static;margin:12px 16px 4px;flex-wrap:wrap}
/* ticket-detail tools: icon over label, never wraps (AUDIT-2 P1 #21) */
.ticketing-b-tools{display:flex;gap:10px}
.ticketing-b-tools .glass-btn{flex:1 1 0;min-width:0;flex-direction:column;height:auto;min-height:60px;padding:8px 6px;gap:4px;border-radius:16px;font-size:12px;line-height:1.15;white-space:normal;text-align:center;background:rgba(255,255,255,.08);backdrop-filter:none;-webkit-backdrop-filter:none}
/* order-list: short actions that don't wrap, 44 pt targets (AUDIT-2 P1 #22) */
.ticketing-b-ob .acts{display:flex;gap:8px;flex:0 0 auto}
.ticketing-b-ob .acts button{white-space:nowrap;min-height:36px;padding:0 14px;position:relative}
.ticketing-b-ob .acts button::after{content:"";position:absolute;inset:-4px -2px}
.ticketing-b-ob .bot{gap:10px}
.ticketing-b-ob .amt{white-space:nowrap}
/* Wallet pass: "已入场" flip (AUDIT-2 P2 #4) */
.ob-flip{perspective:1200px;margin:4px 16px 14px}
.ob-flip .in{position:relative;transition:transform .7s cubic-bezier(.3,1.2,.5,1);transform-style:preserve-3d}
.ob-flip.done .in{transform:rotateY(180deg)}
.ob-flip .ob-pass{margin:0;backface-visibility:hidden;-webkit-backface-visibility:hidden}
.ob-flip .back{position:absolute;inset:0;transform:rotateY(180deg);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:8px;background:#14321F}
.ob-flip .back .ok{width:72px;height:72px;border-radius:36px;background:#30D158;color:#06210f;display:grid;place-items:center}
.ob-flip .back b{font:700 24px var(--sysd)}.ob-flip .back span{font-size:14px;color:rgba(255,255,255,.75)}
@media (prefers-reduced-motion:reduce){.ob-flip .in{transition:none}.ob-flip.done .ob-pass:not(.back){opacity:0}}
.phone.reduce-motion .ob-flip .in{transition:none}
.ob-half{margin:0 16px 14px;padding:16px;border-radius:18px;background:rgba(255,159,10,.12);display:flex;flex-direction:column;gap:8px}
.ob-half .row{justify-content:space-between}.ob-half b{font-variant-numeric:tabular-nums}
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
        <div class="opt-note" style="margin:0 16px 14px;padding:12px 14px;border-radius:14px;background:rgba(255,255,255,.06);display:flex;gap:10px;font-size:13.5px;line-height:1.45">${I('info', 16)}<div>提现由<b>平台客服</b>线下处理，不在 App 内提交，也不需要填写银行卡。</div></div>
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

  /* ---------------- refund: 50% window ---------------- */
  const rf = P.pages.refund;
  if (rf) {
    const r0 = rf.render; const b0 = rf.bind;
    if (!rf.states.includes('half')) rf.states = rf.states.concat(['half']);
    Object.assign(P.stateNames, { half: '退一半确认' });
    rf.render = (ctx) => {
      if (ctx.state !== 'half') return r0(ctx);
      return `<div class="lt">取消并退款</div><div class="ob-half" role="group" aria-label="退款金额"><div class="row"><span>实付</span><b>${money(39)}</b></div><div class="row"><span>开场前 24 小时内取消 · 退 50%</span><b style="color:#FFB340">${money(19.5)}</b></div><div class="row"><span>手续费</span><b>${money(19.5)}</b></div></div>
        <div class="group-foot" style="margin:0 32px 14px">距离开场不到 24 小时，按活动规则只能退一半。确认后名额会立即释放。</div>
        <div style="height:140px"></div><div class="cta"><button class="btn secondary" data-back>再想想</button><button class="btn primary" style="background:#FF9F0A;color:#000" ${at({ dialog: { title: `确认退 ${money(19.5)}？`, msg: '另一半作为手续费不予退还。', ok: '确认退款', danger: true, then: { state: 'success' } } })}>退 ${money(19.5)}</button></div>`;
    };
    rf.bind = (root, ctx) => { if (b0 && ctx.state !== 'half') b0(root, ctx); };
  }

  /* ---------------- companion seats + squad invite ---------------- */
  const SEATS = [
    { id: 's1', from: '林野', avatar: 'assets/member/memoji-1.webp', act: '外滩夜行 · 12月12日 19:30', status: 'pending' },
    { id: 's2', from: '阿柚', avatar: 'assets/member/memoji-2.webp', act: '老建筑年份线索 · 12月14日 14:00', status: 'claimed' },
  ];
  P.sheets = P.sheets || {};
  P.sheets['squad-invite'] = () => `<h4>邀请同行好友</h4><div class="pad gap12"><p class="muted" style="margin:0">双人票还有 <b style="color:var(--ink)">1 个空座位</b>。发给好友后，TA 领取就能用自己的手机入场。</p>
    <div class="group">${['阿柚', '老周', 'Kiki'].map((n, i) => P.ui.cell({ title: n, sub: ['常一起走', '俱乐部成员', '共同关注 3 人'][i], on: { toast: `已发送给 ${n}` } })).join('')}</div>
    <button class="btn primary" data-toast="邀请链接已复制">复制邀请链接</button></div>`;
  P.sheets.seats = () => `<h4>同行座位</h4><section class="ob-seats" aria-label="同行座位" style="background:none;padding:0 0 8px">${SEATS.map((s) => `<div class="ob-seat"><img src="${s.avatar}" alt=""><div class="tx"><b>${esc(s.from)} 送你一个座位</b><span>${esc(s.act)}</span></div>${s.status === 'pending' ? `<button class="btn primary small" ${at({ sheet: 'seat-claim' })}>领取</button>` : '<span class="chip green">已领取</span>'}</div>`).join('')}<button class="btn secondary" ${at({ sheet: 'squad-invite' })}>${I('people', 16)}邀请同行好友</button></section>`;
  P.sheets['seat-claim'] = () => `<h4>领取同行座位</h4><div class="pad gap12" style="text-align:center"><img src="assets/member/memoji-1.webp" alt="" style="width:64px;height:64px;border-radius:50%;margin:0 auto"><b style="font:700 18px var(--sysd)">林野送你一个座位</b><p class="muted" style="margin:0">外滩夜行 · 12月12日 19:30 · 老码头集合</p><button class="btn primary" data-busy data-busy-then='{"toast":"已领取，票已放进票夹"}'>领取座位</button><button class="btn secondary" data-toast="已婉拒，座位退回给林野">婉拒</button></div>`;
  const tw = P.pages['ticket-wallet'];
  if (tw) {
    const b0 = tw.bind;
    tw.bind = (root, ctx) => {
      if (b0) b0(root, ctx);
      if (ctx.state !== 'normal') return;
      const html = `<div class="ob-pills ob-pills-wl"><button class="ob-pill" ${at({ sheet: 'seats' })} aria-label="同行座位，1 个待领取">${I('people', 14)}同行座位 <b>1</b></button><button class="ob-pill" ${at({ sheet: 'squad-invite' })}>${I('people', 14)}邀请同行</button><button class="ob-pill" ${at({ push: 'topic-tickets' })}>按主题查看 ›</button></div>`;
      const w = root.querySelector('.ticketing-b-wl'); if (w) w.insertAdjacentHTML('afterend', html);
    };
  }

  /* ---------------- Apple Wallet pass preview ---------------- */
  P.sheets['wallet-pass'] = () => `<h4>添加到 Apple 钱包</h4><div class="ob-flip" data-ob-flip><div class="in"><div class="ob-pass" role="img" aria-label="外滩夜行入场票，${P.fmtDate ? P.fmtDate('2026-12-12 19:30', { style: 'mdt' }) : '12月12日 19:30'}，老码头，标准票，座位 A2"><div class="top"><b>城瘾 CHEIN</b><span>${P.fmtDate ? P.fmtDate('2026-12-12', { style: 'md' }) : '12月12日'}</span></div><div class="ttl">外滩夜行</div><div class="f"><div><small>集合</small><b>19:30</b></div><div><small>地点</small><b>老码头</b></div><div><small>票种</small><b>标准票</b></div></div><div class="qr">${I('qr', 120)}</div></div><div class="ob-pass back" role="img" aria-label="已入场，19:31，入口 A"><span class="ok">${I('check', 40)}</span><b>已入场</b><span>19:31 · 老码头 入口 A</span><span>祝你玩得开心</span></div></div></div><p class="muted small" style="margin:0 24px 14px;text-align:center">到集合点附近时，票会出现在锁屏上；开场前 1 小时提醒你。</p><button class="ob-addwallet" data-busy data-busy-then='{"toast":"已添加到 Apple 钱包"}'>${I('ticket', 18)}添加到 Apple 钱包</button><button class="btn secondary" style="width:calc(100% - 32px);margin:10px 16px 0" data-ob-checkin aria-pressed="false">模拟：扫码入场</button><div style="height:10px"></div>`;
  document.addEventListener('click', (e) => {
    const b = e.target.closest('[data-ob-checkin]'); if (!b) return;
    const f = b.closest('.sheet') && b.closest('.sheet').querySelector('[data-ob-flip]'); if (!f) return;
    const on = f.classList.toggle('done'); b.setAttribute('aria-pressed', String(on)); b.textContent = on ? '撤销入场（演示）' : '模拟：扫码入场';
    if (on) (window.Proto && window.Proto.haptic ? window.Proto.haptic('rigid') : 0);
  });
  if (B.act) B.act('pr-wallet', () => P.openSheet('wallet-pass'));
})(window.Proto);
if (window.Proto.__dtWrap) window.Proto.__dtWrap('ticketing-b');
