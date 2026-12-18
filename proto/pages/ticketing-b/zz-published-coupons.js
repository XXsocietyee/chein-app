/* 优惠券 · /subpackageMember/coupon/coupon
   Published coupon batches: list, detail sheet, stop. */
(function (P) {
  'use strict';
  const { ui, esc } = P;
  const I = P.icon;
  const A = ui.attrs;
  if (typeof document !== 'undefined' && !document.getElementById('xm-pc')) {
    const st = document.createElement('style');
    st.id = 'xm-pc';
    st.textContent = `
.xm-pc{margin:0 16px 10px;padding:12px 12px 12px;background:#1C1C1E;border-radius:16px;cursor:pointer}
.xm-pc .nm{font:700 18px var(--sysd);display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden}
.xm-pc .time,.xm-pc .st{display:inline-flex;align-items:center;min-height:20px;margin-top:4px;padding:0 10px;border-radius:100px;background:#2A2A2C;font-size:12px;color:var(--ink)}
.xm-pc .st{color:#C7C7C7}
.xm-pc .st.danger{background:rgba(229,72,77,.16);color:#E5484D}
.xm-pc .ly{display:flex;align-items:center;gap:8px;margin-top:10px}
.xm-pc .desc{flex:1;min-width:0;font:700 12px var(--sys);white-space:nowrap;overflow:hidden;text-overflow:ellipsis;color:var(--ink2)}
.xm-pc .rt{width:80px;flex:none;text-align:right}
.xm-pc .ty{font-size:14px;text-align:center;margin-bottom:4px}
.xm-pc .kc{font:700 14px var(--sys)}
.xm-pc .kc b{margin-right:4px}
.xm-sum{display:flex;gap:10px;margin:0 16px 10px}
.xm-sum div{flex:1;background:#1C1C1E;border-radius:16px;padding:14px 16px}
.xm-sum span{display:block;font-size:12px;color:#C7C7C7}
.xm-sum b{display:block;margin-top:4px;font:700 28px var(--sysd)}
.screen[data-page="published-coupons"]{background:#000}
.screen[data-page="published-coupons"]>.lt{margin-top:24px!important;margin-bottom:8px!important;font:800 29px/1.22 var(--sysd)!important}
.xm-pc-fill{min-height:calc(100% - 168px);display:flex}
.xm-pc-fill>.xm-gate{flex:1;justify-content:center}
.xm-gate{display:flex;flex-direction:column;align-items:center;text-align:center;padding:24px 16px;color:#F8F8F8}
.xm-gate.lg .xm-ic{width:120px;height:90px;display:flex;align-items:center;justify-content:center;color:#A8A8A8;margin-bottom:12px}
.xm-gate.lg .xm-ic svg{width:32px;height:32px}
.xm-gate.lg b{font:600 18px/1.3 var(--sys);color:#F8F8F8}
.xm-gate .xm-cta{margin-top:12px;height:44px;width:auto;padding:0 16px;font:600 12px var(--sys)}
.xm-sk{padding:12px 16px}
.xm-sk-row{display:flex;align-items:center;gap:12px;padding:12px 0;border-bottom:1px solid rgba(255,255,255,.08)}
.xm-sk-av{width:44px;height:44px;border-radius:50%;background:#191919;flex:none}
.xm-sk-main{flex:1;min-width:0}
.xm-sk-line{height:14px;border-radius:4px;background:#191919}
.xm-sk-line+.xm-sk-line{margin-top:8px;width:80%}
.xm-sk-line:first-child{width:50%}
`;
    document.head.appendChild(st);
  }
  const PC = { id: 'c1', stopped: false };
  const BASE = [
    { id: 'c1', name: '到店立减10元', type: '满减券', status: '进行中', danger: false, desc: '满 50 元可用', start: '2026.12.01 00:00', end: '2026.12.31 23:59', got: 18, total: 50, code: 'CY-BATCH-8816', stop: true },
    { id: 'c2', name: '外滩夜行咖啡券', type: '兑换券', status: '已结束', danger: false, desc: '未填写说明', start: '2026.11.01 00:00', end: '2026.11.30 23:59', got: 40, total: 40, code: '—', stop: false },
    { id: 'c3', name: '新客立减', type: '满减券', status: '已失效', danger: true, desc: '平台已手动失效', start: '2026.10.01 00:00', end: '2026.12.01 23:59', got: 6, total: 20, code: 'CY-BATCH-7702', stop: false },
  ];
  function list() {
    return BASE.map((c) => (PC.stopped && c.id === 'c1' ? Object.assign({}, c, { status: '已停发', danger: true, stop: false }) : c));
  }
  function cur() { return list().find((c) => c.id === PC.id) || list()[0]; }
  function card(c) {
    const remain = Math.max(c.total - c.got, 0);
    const badge = c.status !== '进行中' ? `<div class="st${c.danger ? ' danger' : ''}">${esc(c.status)}</div>` : '';
    return `<div class="xm-pc" data-pc="${c.id}" data-sheet="detail" role="button" aria-label="${esc(c.name)}，${esc(c.status)}">
      <div class="nm">${esc(c.name)}</div>
      <div class="time">${esc(c.start)} – ${esc(c.end)}</div>
      ${badge}
      <div class="ly"><div class="desc">${esc(c.desc || '未填写说明')}</div><div class="rt"><div class="ty">${esc(c.type)}</div><div class="kc"><b>${remain}</b>库存数</div></div></div>
    </div>`;
  }
  P.page({
    id: 'published-coupons', title: '优惠券', area: '票夹与券', route: '/subpackageMember/coupon/coupon',
    states: ['normal', 'merchant', 'loading', 'empty', 'error', 'bad-response', 'signed-out', 'denied', 'denied-merchant', 'stopped', 'stop-failed', 'stop-unknown', 'detail'],
    nav: { title: '优惠券' },
    sheets: {
      detail: () => {
        const c = cur();
        const stop = c.stop ? `<button class="btn danger"${A({ dialog: { title: '停发「' + c.name + '」？', msg: '停发后这张券不能再被领取、发放，已领到的券不受影响。还没领的人再也领不到；已领到的券照常可用、可核销。此操作不可撤销，停发后无法恢复继续发放。', ok: '停发该券', danger: true, cancel: '取消', then: { state: 'stopped', toast: '已停发「' + c.name + '」' } } })}>停发该券</button><div class="tiny faint" style="text-align:center;margin-top:8px">停发后不可领取，已领券仍可用</div>` : '';
        return `<h4>优惠券详情</h4><div class="pad"><div class="row" style="gap:8px;align-items:center">${I('gift', 28)}<b style="font:700 18px var(--sysd)">${esc(c.name)}</b></div>
          <div class="small muted" style="margin-top:8px">${esc(c.type)} · ${esc(c.status)}</div>
          <p style="margin:12px 0">${esc(c.desc === '—' ? '未填写说明' : c.desc)}</p>
          <div class="tiny faint">有效期（北京时间）</div><div>${esc(c.start)}</div><div>至 ${esc(c.end)}</div>
          <div style="display:flex;justify-content:space-between;gap:8px;margin-top:12px;padding:12px;border-radius:12px;background:#2A2A2C;font-size:12px"><span>已领取 ${c.got} / ${c.total}</span><span>剩余 ${Math.max(c.total - c.got, 0)}</span></div>
          ${c.code !== '—' ? `<div class="tiny faint" style="margin-top:12px">发布批次券码</div><div style="font:600 16px var(--sys);word-break:break-all">${esc(c.code)}</div>` : ''}
          ${stop ? `<div style="margin-top:16px">${stop}</div>` : ''}</div>`;
      },
    },
    render: ({ state }) => {
      if (state === 'loading') return `<div class="xm-sk" role="status" aria-label="加载中">${'<div class="xm-sk-row"><i class="xm-sk-av"></i><div class="xm-sk-main"><i class="xm-sk-line"></i><i class="xm-sk-line"></i></div></div>'.repeat(3)}</div>`;
      if (state === 'signed-out') return ui.error({ title: '优惠券加载失败', detail: '请先登录', label: '重试' });
      if (state === 'denied' || state === 'denied-merchant') {
        const merchant = state === 'denied-merchant';
        return `<div class="xm-pc-fill"><div class="xm-gate lg"><span class="xm-ic"><svg viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M9.23047 9H7.2002C6.08009 9 5.51962 9 5.0918 9.21799C4.71547 9.40973 4.40973 9.71547 4.21799 10.0918C4 10.5196 4 11.0801 4 12.2002V17.8002C4 18.9203 4 19.4801 4.21799 19.9079C4.40973 20.2842 4.71547 20.5905 5.0918 20.7822C5.5192 21 6.07902 21 7.19694 21H16.8031C17.921 21 18.48 21 18.9074 20.7822C19.2837 20.5905 19.5905 20.2842 19.7822 19.9079C20 19.4805 20 18.9215 20 17.8036V12.1969C20 11.079 20 10.5192 19.7822 10.0918C19.5905 9.71547 19.2837 9.40973 18.9074 9.21799C18.4796 9 17.9203 9 16.8002 9H14.7689M9.23047 9H14.7689M9.23047 9C9.10302 9 9 8.89668 9 8.76923V6C9 4.34315 10.3431 3 12 3C13.6569 3 15 4.34315 15 6V8.76923C15 8.89668 14.8964 9 14.7689 9" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg></span><b>当前身份不能查看优惠券</b><button class="btn primary xm-cta"${A(merchant ? { back: '' } : { push: 'coupon-wallet' })}>${merchant ? '返回' : '查看我的优惠券'}</button></div></div>`;
      }
      if (state === 'error') return ui.error({ title: '优惠券加载失败', detail: '网络异常，请重试', label: '重试' });
      if (state === 'bad-response') return ui.error({ title: '优惠券加载失败', detail: '服务返回异常，请稍后再试', label: '重试' });
      if (state === 'empty') return ui.empty({ icon: 'gift', title: '还没有优惠券' });
      if (state === 'stopped') PC.stopped = true;
      const rows = list();
      const banner = state === 'stop-failed' ? `<div class="banner err">${I('warn', 16)}停发失败，请稍后重试</div>`
        : state === 'stop-unknown' ? `<div class="banner">${I('warn', 16)}停发结果待确认，已刷新列表</div>` : '';
      const summary = state === 'merchant' ? `<div class="xm-sum"><div><span>累计领取</span><b>86</b></div><div><span>累计核销</span><b>41</b></div></div>` : '';
      return `${summary}${banner}${rows.map(card).join('')}`;
    },
    bind: (root, ctx) => {
      if (ctx.state === 'stopped') PC.stopped = true;
      root.addEventListener('pointerdown', (e) => {
        const el = e.target.closest('[data-pc]');
        if (el) PC.id = el.dataset.pc;
      });
      if (ctx.state === 'detail') setTimeout(() => { if (root.isConnected) P.openSheet('detail'); }, 380);
    },
  });
})(window.Proto);
