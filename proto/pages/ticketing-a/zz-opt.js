/* ticketing-a · optimisation pass (gap report #5, #19; ADA accessibility)
   - checkout follows the mini-program: one ticket per order (no quantity stepper, no coupon picker — the backend
     prices server-side), plus the server-truth states: quote loading, quote refused, price changed, an existing
     unpaid order, payment unavailable, family-ticket ages, club-member discount.
   - participation-detail gets the real on-site / self-service actions: 出示核销码 / 扫场地码, 角色与成绩,
     修改报名信息, 取消报名, 联系客服. */
(function (P) {
  'use strict';
  const { ui, esc } = P;
  const I = P.icon;
  const at = P.ui.attrs;

  const css = document.createElement('style');
  css.textContent = `
/* MP sells one ticket per order: hide the stepper row and the coupon row */
.ticketing-a-co .ticketing-a-row:has(.ticketing-a-stepper),.ticketing-a-co [data-ta="cpn-sheet"]{display:none!important}
.opt-note{margin:0 16px 12px;padding:12px 14px;border-radius:14px;background:rgba(255,255,255,.06);display:flex;gap:10px;align-items:flex-start;font-size:13.5px;line-height:1.45;color:var(--ink2)}
.opt-note svg{flex:0 0 auto;margin-top:1px;color:var(--ink)}
.opt-note b{color:var(--ink)}
.opt-note.warn{background:rgba(255,159,10,.14);color:#FFC46B}.opt-note.warn svg{color:#FFB340}
.opt-note.good{background:rgba(48,209,88,.13);color:#7EE29A}.opt-note.good svg{color:#30D158}
.opt-quote{margin:40px 24px;text-align:center;display:flex;flex-direction:column;align-items:center;gap:12px}
.opt-quote .ring{width:64px;height:64px;border-radius:50%;border:3px solid rgba(255,255,255,.15);border-top-color:#0A84FF;animation:spin 1s linear infinite}
.opt-quote b{font:700 20px var(--sysd)}.opt-quote p{margin:0;color:var(--ink2);max-width:30ch}
.opt-diff{display:flex;align-items:baseline;justify-content:center;gap:12px;font:700 28px var(--sysd);font-variant-numeric:tabular-nums}
.opt-diff s{color:var(--ink3);font-size:20px;font-weight:500}
.opt-ages{margin:0 16px}
.opt-ages .row{justify-content:space-between;padding:12px 16px;background:var(--elev);border-radius:0}
.opt-ages .row:first-child{border-radius:16px 16px 0 0}.opt-ages .row:last-child{border-radius:0 0 16px 16px}
.opt-ages .row+.row{border-top:.5px solid var(--line)}
.opt-ages select{background:rgba(118,118,128,.24);color:var(--ink);border:0;border-radius:9px;height:34px;padding:0 10px;font:15px var(--sys)}
.opt-act{display:grid;grid-template-columns:1fr 1fr;gap:10px;margin:16px}
.opt-act button{display:flex;flex-direction:column;align-items:flex-start;gap:6px;padding:14px;border-radius:16px;border:0;background:rgba(255,255,255,.07);color:var(--ink);font:600 15px var(--sys);text-align:left;cursor:pointer;min-height:86px}
.opt-act button span{font:400 12.5px var(--sys);color:var(--ink3)}
.opt-act button:active{transform:scale(.97)}
.opt-act button.danger{color:#FF6961}
.opt-score{margin:16px;padding:16px;border-radius:18px;background:linear-gradient(135deg,rgba(94,92,230,.35),rgba(10,132,255,.18));display:flex;gap:14px;align-items:center}
.opt-score .av{width:56px;height:56px;border-radius:16px;background:rgba(0,0,0,.35);display:grid;place-items:center;font-size:28px}
.opt-score b{display:block;font:700 18px var(--sysd)}.opt-score span{font-size:13px;color:var(--ink2)}
.opt-code{display:flex;flex-direction:column;align-items:center;gap:12px;padding:4px 16px 8px;text-align:center}
.opt-code .qr{width:210px;height:210px;border-radius:22px;background:#fff;color:#000;display:grid;place-items:center}
.opt-code p{margin:0;color:var(--ink2);font-size:13.5px}
`;
  document.head.appendChild(css);

  /* ---------------- checkout ---------------- */
  const co = P.pages.checkout;
  if (co) {
    const r0 = co.render; const b0 = co.bind;
    const NEW = ['quote', 'quote-refused', 'price-changed', 'pending-order', 'pay-unavailable', 'family', 'member-discount'];
    co.states = co.states.concat(NEW.filter((s) => !co.states.includes(s)));
    Object.assign(P.stateNames || (P.stateNames = {}), { quote: '服务器报价中', 'quote-refused': '报价被拒', 'price-changed': '价格已变', 'pending-order': '已有待支付订单', 'pay-unavailable': '支付暂不可用', family: '家庭票年龄', 'member-discount': '会员优惠' });
    const oneNote = `<div class="opt-note">${I('info', 16)}<div><b>每单 1 张票。</b>和朋友一起去：买「双人票」或付款后在票夹里「邀请同行」，把空座位发给好友。</div></div>`;
    co.render = (ctx) => {
      const s = ctx.state;
      if (s === 'quote') return `<div class="opt-quote" role="status" aria-live="polite"><span class="ring" aria-hidden="true"></span><b>正在确认价格</b><p>价格以服务器为准，含会员价和活动优惠，几秒就好。</p></div>`;
      if (s === 'quote-refused') return ui.empty({ icon: 'warn', title: '这个票种暂时买不了', detail: '活动方刚调整了票种或场次。刷新后会显示最新可买的票。', action: { label: '刷新票种', on: { state: 'normal' } } });
      if (s === 'pay-unavailable') return r0(Object.assign({}, ctx, { state: 'normal' })).replace('<div class="ticketing-a-co" data-ta-root>', `<div class="ticketing-a-co" data-ta-root><div class="opt-note warn" role="alert">${I('warn', 16)}<div><b>支付通道维护中</b>，预计 10 分钟恢复。你的报名信息已保存，恢复后会发通知提醒你回来付款。</div></div>`);
      const base = r0(Object.assign({}, ctx, { state: ['price-changed', 'pending-order', 'family', 'member-discount'].includes(s) ? 'normal' : s }));
      if (!/ticketing-a-co/.test(base)) return base;
      let extra = oneNote;
      if (s === 'member-discount') extra = `<div class="opt-note good">${I('people', 16)}<div><b>外滩夜行俱乐部成员价 · 已减 ¥10</b>。俱乐部活动按成员身份自动计价，无需优惠券。</div></div>` + extra;
      if (s === 'family') extra += `<div class="group-title">家庭票 · 填写孩子年龄</div><div class="opt-ages">${[['孩子 1', 8], ['孩子 2', 5]].map(([n, a], i) => `<div class="row"><span>${n}</span><label class="row" style="gap:8px;background:none;padding:0"><span class="small muted">年龄</span><select aria-label="${n}的年龄" id="age-${i}">${Array.from({ length: 15 }, (_, k) => `<option${k + 1 === a ? ' selected' : ''}>${k + 1} 岁</option>`).join('')}</select></label></div>`).join('')}</div><div class="group-foot">3–14 岁可用家庭票；15 岁及以上请买标准票。核销时可能会核对年龄。</div>`;
      return base.replace('<div class="ticketing-a-co" data-ta-root>', `<div class="ticketing-a-co" data-ta-root>${extra}`);
    };
    co.bind = (root, ctx) => {
      if (b0) b0(root, ctx);
      if (ctx.state === 'quote') setTimeout(() => { if (root.isConnected) P.nav.setState('normal'); }, 1600);
      if (ctx.state === 'price-changed') setTimeout(() => P.openDialog({ title: '价格已更新', msg: '活动方刚调整了价格：¥39 → ¥45。是否按新价格继续？之前填写的信息都保留。', ok: '按 ¥45 继续', cancel: '返回', then: { state: 'normal' } }), 380);
      if (ctx.state === 'pending-order') setTimeout(() => P.openDialog({ title: '你有一笔待支付订单', msg: '「外滩夜行 · 标准票」还有 12 分钟自动取消。同一场次只能保留一笔待支付订单。', ok: '去支付', cancel: '取消旧订单', then: { push: 'order-detail', params: { id: 'o2' } } }), 380);
    };
  }

  /* ---------------- participation-detail ---------------- */
  const pd = P.pages['participation-detail'];
  if (pd) {
    const r0 = pd.render;
    pd.states = pd.states.concat(['cancel-confirm', 'cancelled'].filter((s) => !pd.states.includes(s)));
    Object.assign(P.stateNames, { 'cancel-confirm': '取消报名确认', cancelled: '已取消' });
    pd.sheets = Object.assign({}, pd.sheets, {
      'pd-code': () => `<h4>出示核销码</h4><div class="opt-code"><div class="qr" role="img" aria-label="核销二维码，每 30 秒刷新">${I('qr', 170)}</div><b style="font:700 22px var(--mono);letter-spacing:2px">8264 1937</b><p>给工作人员扫一下即可签到。二维码每 30 秒自动刷新，截图无效。</p><button class="btn secondary" data-toast="已调高屏幕亮度">调高亮度</button></div>`,
      'pd-scan': () => `<h4>扫场地码签到</h4><div class="opt-code"><div class="qr" style="background:#111;color:#fff;border:2px dashed rgba(255,255,255,.4)" role="img" aria-label="相机取景框">${I('camera', 60)}</div><p>对准集合点或站点上的城瘾码。GPS 不准时，扫码一样能签到。</p><button class="btn primary" data-busy data-busy-then='{"toast":"签到成功 · 老码头集合点"}'>模拟扫码</button></div>`,
      'pd-edit': () => `<h4>修改报名信息</h4><div class="group">${ui.cell({ title: '参与人', value: '林野', on: { push: 'participant-pick' } })}${ui.cell({ title: '手机号', value: '138 **** 0000', on: { toast: '已发送验证码' } })}${ui.cell({ title: '场次', value: '12月12日 19:30', on: { toast: '只能改到同价场次' } })}</div><div class="group-foot">开场前 24 小时内不能再修改。修改不影响已付金额。</div><div class="pad" style="margin-top:14px"><button class="btn primary" data-busy data-busy-then='{"toast":"报名信息已更新"}'>保存修改</button></div>`,
    });
    pd.render = (ctx) => {
      const base = r0(Object.assign({}, ctx, { state: ['cancel-confirm', 'cancelled'].includes(ctx.state) ? 'normal' : ctx.state }));
      if (!['normal', 'completed', 'cancel-confirm', 'cancelled'].includes(ctx.state)) return base;
      if (ctx.state === 'cancelled') return `<div class="lt">参与详情</div>${ui.empty({ icon: 'check', title: '已取消报名', detail: '退款 ¥39 将在 1–3 个工作日原路退回，可在订单里查看进度。', action: { label: '查看订单', on: { push: 'order-detail', params: { id: 'o1' } } } })}`;
      const done = ctx.state === 'completed';
      const score = done ? `<div class="opt-score" role="group" aria-label="角色与成绩"><span class="av" aria-hidden="true">🕵️</span><div><b>角色 · 夜行侦探</b><span>用时 1 小时 48 分 · 全场第 12 名 · 获得 5 枚印章</span></div></div>` : '';
      const acts = `<div class="group-title">现场与自助</div><div class="opt-act">
        <button ${at({ sheet: 'pd-code' })} aria-label="出示核销码"><span aria-hidden="true">${I('qr', 22)}</span>出示核销码<span>工作人员扫码签到</span></button>
        <button ${at({ sheet: 'pd-scan' })} aria-label="扫场地码签到">${I('camera', 22)}扫场地码<span>GPS 不准时用</span></button>
        ${done ? `<button ${at({ push: 'character' })}>${I('star', 22)}角色与成绩<span>查看本场表现</span></button>` : `<button ${at({ sheet: 'pd-edit' })}>${I('pencil', 22)}修改报名信息<span>参与人、手机号、场次</span></button>`}
        <button ${at({ sheet: 'cs' })}>${I('bubble', 22)}联系客服<span>工作时间 9:00–21:00</span></button>
        ${done ? '' : `<button class="danger" ${at({ dialog: { title: '取消这次报名？', msg: '开场前 24 小时以上取消可全额退款 ¥39。取消后名额会释放给候补的人。', ok: '取消报名', danger: true, then: { state: 'cancelled' } } })}>${I('trash', 22)}取消报名<span>全额退款</span></button>`}
      </div>`;
      return base.replace('<div style="height:24px"></div>', score + acts + '<div style="height:24px"></div>');
    };
    if (!pd.sheets.cs) pd.sheets.cs = () => `<h4>联系客服</h4><div class="group">${ui.cell({ icon: 'bubble', title: '在线客服', sub: '平均 2 分钟回复', on: { push: 'im-chat', params: { id: 'sys' } } })}${ui.cell({ icon: 'phone', title: '客服电话', sub: '400-820-1314 · 9:00–21:00', on: { toast: '已复制电话号码' } })}</div>`;
    const b0 = pd.bind;
    pd.bind = (root, ctx) => { if (b0) b0(root, ctx); if (ctx.state === 'cancel-confirm') setTimeout(() => root.querySelector('.opt-act .danger') && root.querySelector('.opt-act .danger').click(), 350); };
  }
})(window.Proto);
if (window.Proto.__dtWrap) window.Proto.__dtWrap('ticketing-a');
