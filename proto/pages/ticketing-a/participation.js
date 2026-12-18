/* ticketing-a: 我的参与 (mycanyu) and 参与详情 (mycanyuinfo → scene-member-participation-detail). */
(function (P) {
  'use strict';
  const A = P.ticketingA;
  const { ui, esc } = P;
  const I = P.icon;
  const on = A.on;

  const records = [
    { id: 'r1', name: '城市夜行', state: '进行中', tab: 2, date: '08.01 – 08.31', type: '城市定向', addr: '外滩观景平台', img: 'fe-night.jpg', verify: '已核销', voucher: true, desc: '沿江完成城市线索' },
    { id: 'r2', name: '寻宝猎人', state: '未开始', tab: 1, date: '12.14 10:00', type: '城市定向', addr: '豫园 · 九曲桥', img: 'treasure-hunter.jpg', verify: '待核销', voucher: true, desc: '' },
    { id: 'r3', name: '城市相机漫步', state: '已完成', tab: 3, date: '11.23', type: '拍照玩法', addr: '武康路', img: 'city-camera.jpg', verify: '', voucher: false, desc: '' },
    { id: 'r4', name: '苏州河胶片计划', state: '已完成', tab: 3, date: '11.02', type: '自由探索', addr: '苏州河', img: 'shanghai-slice.jpg', verify: '', voucher: false, desc: '' },
  ];
  A.records = records;

  if (typeof document !== 'undefined' && !document.getElementById('xm-cy')) {
    const st = document.createElement('style');
    st.id = 'xm-cy';
    st.textContent = `
.xm-cy-ref{position:sticky;top:8px;z-index:2;margin:0 auto 8px;width:fit-content;padding:6px 12px;border-radius:100px;background:#2A2A2C;font-size:12px;color:#F8F8F8}
.xm-cy{position:relative;display:flex;justify-content:flex-end;min-height:168px;margin:0 16px 24px;border-radius:16px;background:#1C1C1E;overflow:hidden;cursor:pointer}
.xm-cy img{position:absolute;left:0;top:0;width:216px;height:100%;object-fit:cover}
.xm-cy .tx{position:relative;width:168px;margin:16px 18px 16px 0;padding:12px;box-sizing:border-box}
.xm-cy .st{display:inline-flex;align-items:center;min-height:20px;margin-bottom:4px;padding:0 8px;border-radius:6px;background:#2A2A2C;font:700 12px var(--sys)}
.xm-cy b{display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden;font:700 18px/1.25 var(--sysd)}
.xm-cy .m{display:flex;align-items:center;gap:4px;margin-top:6px;color:#C7C7C7;font-size:12px}
.xm-cy .gh{margin-top:8px;height:32px;padding:0 10px;border-radius:100px;border:1px solid rgba(255,255,255,.24);background:transparent;color:#F8F8F8;font:600 12px var(--sys);cursor:pointer}
.xm-pd-top{display:flex;align-items:flex-start;justify-content:space-between;gap:8px;margin:16px}
.xm-pd-top b{flex:1;min-width:0;font:700 28px/1.15 var(--sysd)}
.xm-pd-badge{flex:none;width:126px;min-height:24px;padding:4px;box-sizing:border-box;border-radius:8px;background:#F8F8F8;color:#0A0A0A;text-align:center;font:700 12px/1.4 var(--sys)}
.xm-pd-badge.warn{background:#D58300}
.xm-pd-card{margin:0 16px 16px;padding:16px;border-radius:16px;background:#1C1C1E;box-shadow:inset 0 1px 0 rgba(255,255,255,.08)}
.xm-pd-card .row{display:flex;gap:12px}
.xm-pd-card img.cv{width:72px;height:72px;object-fit:cover;border-radius:12px;flex:none}
.xm-pd-card .tags{display:flex;flex-wrap:wrap;gap:6px}
.xm-pd-card .tag{display:inline-flex;min-height:20px;align-items:center;padding:0 8px;border-radius:6px;background:#2A2A2C;font:700 12px var(--sys)}
.xm-pd-card .ds{margin-top:8px;color:#C7C7C7;font-size:14px;line-height:1.4}
.xm-pd-line{display:flex;justify-content:space-between;gap:12px;margin-top:12px;font-size:12px;color:#C7C7C7}
.xm-pd-line b{color:#F8F8F8;font-weight:600}
.xm-pd-link{margin:0 16px 12px;padding:16px;border-radius:16px;background:#1C1C1E;color:#F8F8F8;font:600 16px var(--sys);cursor:pointer}
.xm-pd-stats{display:flex;gap:12px;margin:0 16px 16px}
.xm-pd-stats div{flex:1;padding:12px;border-radius:16px;background:#1C1C1E}
.xm-pd-stats span{display:block;color:#A8A8A8;font-size:12px}
.xm-pd-stats b{font:700 28px var(--sysd)}
.xm-pd-tpl{margin:0 16px 16px;border-radius:16px;overflow:hidden;background:#1C1C1E;cursor:pointer}
.xm-pd-tpl img{display:block;width:100%;height:120px;object-fit:cover}
.xm-pd-tpl .nm{display:flex;align-items:center;justify-content:space-between;padding:12px 16px;font:600 16px var(--sys)}
.xm-pd-rule{display:flex;gap:10px;margin:0 16px 16px;color:#C7C7C7;font-size:14px;line-height:1.5}
.xm-pd-bar{display:flex;flex-direction:column;gap:8px;padding:8px 16px 28px}
.xm-pd-cancel,.xm-pd-contact{height:44px;border-radius:8px;background:transparent;font:600 14px var(--sys);cursor:pointer}
.xm-pd-cancel{border:1px solid #E5484D;color:#E5484D}
.xm-pd-contact{border:1px solid #C7C7C7;color:#F8F8F8}
`;
    document.head.appendChild(st);
  }

  function card(r) {
    return `<div class="xm-cy"${on({ push: 'participation-detail', params: { id: r.id } })}>
      <img src="assets/${r.img}" alt="">
      <div class="tx"><span class="st">${esc(r.state)}</span><b>${esc(r.name)}</b>
        ${r.date ? `<span class="m">${I('calendar', 12)}${esc(r.date)}</span>` : ''}
        <span class="m">${I('pin', 12)}${esc(r.type)} · ${esc(r.addr)}</span>
        ${r.verify ? `<span class="st" style="margin-top:6px">${esc(r.verify)}</span>` : ''}
        ${r.voucher ? `<button class="gh"${on({ push: 'ticket-wallet', params: { focusId: r.id } })}>查看报名凭证</button>` : ''}
      </div></div>`;
  }

  P.page({
    id: 'participation-list', title: '我的参与', area: '票务 · 参与', route: '/subpackageMember/mycanyu/mycanyu',
    states: ['normal', 'loading', 'empty', 'filter-empty', 'refreshing', 'error', 'signed-out'],
    nav: { title: '我的参与' },
    render: ({ state }) => {
      const tabs = ui.seg(['全部', '未开始', '进行中', '已完成'], state === 'filter-empty' ? 1 : 0, 'cy');
      if (state === 'signed-out') return ui.signedOut({ title: '登录后查看', detail: ' ' });
      if (state === 'loading') return tabs + ui.skeleton('list');
      if (state === 'error') return tabs + ui.error({ title: '参与记录没能打开', detail: ' ', label: '重试' });
      if (state === 'empty') return tabs + ui.empty({ icon: 'flag', title: '暂无参与记录', action: null });
      if (state === 'filter-empty') return tabs + ui.empty({ icon: 'flag', title: '当前筛选暂无参与记录', action: null });
      const banner = state === 'refreshing' ? '<div class="xm-cy-ref" role="status">正在更新参与记录…</div>' : '';
      const list = (tab) => records.filter((r) => !tab || r.tab === tab).map(card).join('');
      return `${banner}${tabs}<div style="height:12px"></div>${[0, 1, 2, 3].map((t) => ui.pane('cy', t, list(t))).join('')}`;
    },
  });

  const cancelDlg = {
    title: '取消报名？',
    msg: '取消后报名资格失效，现金退款和积分返还按本单实际支付记录处理。可免费取消至 2026-12-11 19:30。名额释放，错过后需要重新报名。已领取同行席位的同伴会同时失去游玩资格。此操作不可撤销，取消后这张票作废。',
    ok: '取消并退款', cancel: '取消', danger: true,
    then: { toast: '取消请求已受理，请刷新订单查看结果' },
  };

  function foot(id, kind) {
    const scan = kind === 'host' ? '<button class="btn primary" data-toast="正在打开扫码">核验扫码</button>' : '';
    const play = `<button class="btn primary"${on({ push: 'play-session', params: { id } })}>开始游戏</button>`;
    const extra = kind === 'cancel'
      ? `<button class="xm-pd-cancel"${on({ dialog: cancelDlg })}>取消参与</button>`
      : kind === 'modify'
        ? `<button class="btn primary"${on({ push: 'topic-merchant-apply', params: { id, mode: '1' } })}>去修改</button>`
        : '<button class="xm-pd-contact" data-toast="正在打开客服">联系客服</button>';
    return `<div class="xm-pd-bar">${scan}${play}${extra}</div>`;
  }

  P.page({
    id: 'participation-detail', title: '参与详情', area: '票务 · 参与', route: '/subpackageMember/mycanyuinfo/mycanyuinfo',
    states: ['normal', 'completed', 'soon', 'cancel', 'modify', 'host', 'links', 'entry-error', 'loading', 'error', 'missing-param'],
    nav: { title: '参与详情' },
    render: ({ state, params }) => {
      if (state === 'missing-param') return ui.empty({ icon: 'info', title: '链接已失效', action: { label: '返回', on: { back: '' } } });
      if (state === 'loading') return '<div class="state-box"><b>参与详情加载中</b></div>';
      if (state === 'error') return ui.error({ title: '参与详情没能打开', detail: ' ', label: '重试' });
      const r = records.find((x) => x.id === params.id) || records[0];
      const done = state === 'completed';
      const soon = state === 'soon';
      const badge = soon
        ? '<span class="xm-pd-badge warn">距离路线开始还剩2天</span>'
        : `<span class="xm-pd-badge">${esc(r.date)}</span>`;
      const status = done ? '已完成' : (state === 'cancel' || soon ? '未开始' : r.state);
      const lines = soon
        ? '<div class="xm-pd-line"><span>最终分配节点</span><b>外滩观景平台</b></div><div class="xm-pd-line"><span>接待时间</span><b>每日 10:00–18:00</b></div>'
        : '';
      const links = (state === 'links' || state === 'entry-error')
        ? `<div class="xm-pd-link"${on({ push: 'free-explore' })}>自由探索权益</div><div class="xm-pd-link"${on({ push: 'character' })}>我的角色卡</div><div class="xm-pd-link"${on({ push: 'orient-score' })}>定向成绩</div>`
        : '';
      const entryErr = state === 'entry-error' ? ui.error({ title: '角色卡与成绩入口暂不可用', detail: ' ', label: '重新加载' }) : '';
      const stats = state === 'host'
        ? '<div class="xm-pd-stats"><div><span>待核销</span><b>3</b><span>人</span></div><div><span>已核销/总订单</span><b>12/15</b><span>人</span></div></div>'
        : '';
      const tpl = state === 'host' || state === 'normal'
        ? `<div class="xm-pd-tpl"${on({ push: 'template-detail', params: { id: 't1' } })}><img src="assets/${r.img}" alt=""><div class="nm"><span>${esc(r.name)}</span>${I('chev', 14)}</div></div>`
        : '';
      const rules = (state === 'soon' || state === 'cancel')
        ? `<div class="xm-pd-rule">${I('info', 18)}<span>退出与暂停规则：场次开始前 3 天可申请退出，开始后不能退出或暂停，紧急情况请联系客服。</span></div>`
        : '';
      return `<div class="xm-pd-top"><b>${esc(r.name)}</b>${badge}</div>
        <div class="xm-pd-card"><div class="row"><img class="cv" src="assets/${r.img}" alt=""><div><div class="tags"><span class="tag">${esc(r.type)}</span><span class="tag">${esc(status)}</span></div>${r.desc ? `<div class="ds">${esc(r.desc)}</div>` : ''}</div></div>${lines}</div>
        ${links}${entryErr}${stats}${tpl}${rules}${foot(r.id, state)}`;
    },
  });
})(window.Proto);
