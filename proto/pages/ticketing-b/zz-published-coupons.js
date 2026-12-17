/* 我发布的优惠券 · /subpackageMember/coupon/coupon
   Player-published and merchant-scoped coupon batches: list, detail sheet, stop. */
(function (P) {
  'use strict';
  const { ui, esc } = P;
  const I = P.icon;
  const A = ui.attrs;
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
    const badge = c.status !== '进行中' ? `<span class="ticketing-b-pill ${c.danger ? 'err' : ''}">${esc(c.status)}</span>` : '';
    return `<div class="ticketing-b-cp${c.stop ? ' usable' : ' dim'}" data-pc="${c.id}" data-sheet="detail" role="button" aria-label="${esc(c.name)}，${esc(c.status)}">
      <div class="hd"><b>${esc(c.name)}</b>${badge}</div>
      <div class="desc">${esc(c.desc)}</div>
      <div class="ft"><span>${esc(c.start)} – ${esc(c.end)}</span><span>${esc(c.type)} · ${Math.max(c.total - c.got, 0)}库存数</span></div>
    </div>`;
  }
  P.page({
    id: 'published-coupons', title: '我发布的优惠券', area: '票夹与券', route: '/subpackageMember/coupon/coupon',
    states: ['normal', 'merchant', 'loading', 'empty', 'error', 'bad-response', 'signed-out', 'denied', 'denied-merchant', 'stopped', 'stop-failed', 'stop-unknown', 'detail'],
    nav: { title: '' },
    sheets: {
      detail: () => {
        const c = cur();
        const stop = c.stop ? `<button class="btn danger" data-dialog='${esc(JSON.stringify({ title: '停发「' + c.name + '」？', msg: '停发后这张券不能再被领取、发放，已领到的券不受影响。还没领的人再也领不到；已领到的券照常可用、可核销。此操作不可撤销，停发后无法恢复继续发放。', ok: '停发该券', danger: true, cancel: '取消', then: { state: 'stopped', toast: '已停发「' + c.name + '」' } }))}'>停发该券</button><div class="tiny faint" style="text-align:center;margin-top:8px">停发后不可领取，已领券仍可用</div>` : '';
        return `<h4>优惠券详情</h4><div class="pad" style="text-align:center"><div style="margin-bottom:8px">${I('gift', 36)}</div><b style="font:700 20px var(--sysd)">${esc(c.name)}</b><div class="small muted" style="margin-top:6px">${esc(c.type)} · ${esc(c.status)}</div><p class="muted">${esc(c.desc === '—' ? '未填写说明' : c.desc)}</p></div>
          <div class="ticketing-b-rows"><div class="ticketing-b-row"><span>有效期（北京时间）</span><span>${esc(c.start)}<br>至 ${esc(c.end)}</span></div><div class="ticketing-b-row"><span>已领取</span><span>${c.got} / ${c.total}</span></div><div class="ticketing-b-row"><span>剩余</span><span>${Math.max(c.total - c.got, 0)}</span></div>${c.code !== '—' ? `<div class="ticketing-b-row"><span>发布批次券码</span><span>${esc(c.code)}</span></div>` : ''}</div>
          <div class="pad" style="margin-top:14px">${stop}<button class="btn secondary" data-close>关闭</button></div>`;
      },
    },
    render: ({ state }) => {
      const head = '<div class="ticketing-b-lt">优惠券</div>';
      if (state === 'loading') return head + ui.skeleton('list');
      if (state === 'signed-out') return head + ui.error({ title: '优惠券加载失败', detail: '请先登录', label: '微信登录', on: { push: 'login' } });
      if (state === 'denied') return head + ui.noPermission({ title: '当前身份不能查看优惠券', detail: ' ', action: { label: '查看我的优惠券', on: { push: 'coupon-wallet' } } });
      if (state === 'denied-merchant') return head + ui.noPermission({ title: '当前身份不能查看优惠券', detail: ' ', action: { label: '返回', on: { back: '' } } });
      if (state === 'error') return head + ui.error({ title: '优惠券加载失败', detail: '网络异常，请重试' });
      if (state === 'bad-response') return head + ui.error({ title: '优惠券加载失败', detail: '服务返回异常，请稍后再试' });
      if (state === 'empty') return head + ui.empty({ icon: 'gift', title: '还没有优惠券' });
      if (state === 'stopped') PC.stopped = true;
      const rows = list();
      const banner = state === 'stop-failed' ? `<div class="banner err">${I('warn', 16)}停发失败，请稍后重试</div>`
        : state === 'stop-unknown' ? `<div class="banner">${I('warn', 16)}停发结果待确认，已刷新列表</div>` : '';
      const summary = state === 'merchant' ? `<div class="pad" style="display:flex;gap:12px;padding-bottom:0"><div class="card" style="flex:1;margin:0"><div class="tiny faint">累计领取</div><b style="font:700 28px var(--cond)">86</b></div><div class="card" style="flex:1;margin:0"><div class="tiny faint">累计核销</div><b style="font:700 28px var(--cond)">41</b></div></div>` : '';
      return `${head}${summary}${banner}<div style="height:14px"></div>${rows.map(card).join('')}<div style="height:24px"></div>`;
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
