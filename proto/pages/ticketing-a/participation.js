/* ticketing-a: 我的参与 (/subpackageMember/mycanyu/mycanyu) and 参与详情 (/subpackageMember/mycanyuinfo/mycanyuinfo). */
(function (P) {
  'use strict';
  const A = P.ticketingA;
  const { ui, esc } = P;
  const I = P.icon;
  const on = A.on;

  const records = [
    { id: 'r1', aid: 'a1', name: '城市夜行 · 建筑线索', state: '进行中', kind: 'green', tab: 2, date: '08.01 – 08.31', type: '城市定向', addr: '外滩观景平台', img: 'fe-night.jpg', verify: '已核销', voucher: true },
    { id: 'r2', aid: 'a3', name: '寻宝猎人', state: '未开始', kind: 'blue', tab: 1, date: '12.14 10:00', type: '城市定向', addr: '豫园 · 九曲桥', img: 'treasure-hunter.jpg', verify: '待核销', voucher: true },
    { id: 'r3', aid: 'a2', name: '城市相机漫步', state: '已完成', kind: 'gray', tab: 3, date: '11.23', type: '拍照玩法', addr: '武康路', img: 'city-camera.jpg', verify: '', voucher: false },
    { id: 'r4', aid: 'a1', name: '苏州河胶片计划', state: '已完成', kind: 'gray', tab: 3, date: '11.02', type: '自由探索', addr: '苏州河', img: 'shanghai-slice.jpg', verify: '', voucher: false },
  ];
  A.records = records;

  P.page({
    id: 'participation-list', title: '我的参与', area: '票务 · 参与', route: '/subpackageMember/mycanyu/mycanyu',
    states: ['normal', 'loading', 'empty', 'error', 'privacy', 'signed-out'],
    refs: { normal: 'D08-mycanyu-card-fix', empty: 'D09-mycanyu-empty', privacy: 'D10-mycanyu-fail' },
    nav: { title: '' },
    sheets: {
      privacy: () => `<h4>${I('lock', 16)} 隐私保护</h4><div class="ticketing-a-sheet"><div class="card gap8" style="background:rgba(255,255,255,.06);font-size:13px;color:var(--ink2);display:flex;flex-direction:column"><span>• 仅在你使用对应功能时收集必要信息</span><span>• 可随时在「设置 · 隐私与定位」中撤回授权</span></div>
        <div class="tiny faint" style="margin:12px 4px">继续即表示同意 <button class="link tiny"${on({ push: 'legal' })}>《用户服务协议》</button><button class="link tiny"${on({ push: 'privacy' })}>《隐私保护指引》</button></div>
        <button class="btn primary" data-state="normal">同意并继续</button><button class="btn secondary" style="margin-top:10px"${on({ back: '' })}>暂不同意</button></div>`,
    },
    render: ({ state }) => {
      const head = `<div class="lt">我的参与</div>`;
      if (state === 'signed-out') return head + ui.signedOut({ detail: '登录后查看你参与过的活动' });
      const list = (tab) => {
        if (state === 'loading') return ui.skeleton('list');
        if (state === 'error') return ui.error({ title: '参与记录没能打开', detail: '网络异常，请稍后重试' });
        const l = state === 'empty' ? [] : records.filter((r) => !tab || r.tab === tab);
        if (!l.length) return ui.empty({ icon: 'flag', title: tab ? '当前筛选暂无参与记录' : '暂无参与记录', action: { label: '去看看活动', on: { push: 'activity-list' } } });
        return l.map((r, i) => `<div class="ticketing-a-pc" style="animation-delay:${i * 60}ms"${on({ push: 'participation-detail', params: { id: r.id } })}><img src="assets/${r.img}" alt=""><div class="tx">${A.badge(r.state, r.kind)}<b>${esc(r.name)}</b><span class="m">${I('calendar', 12)}${esc(r.date)}</span><span class="m">${I('pin', 12)}${esc(r.type)} · ${esc(r.addr)}</span>${r.verify ? A.badge(r.verify, 'gray') : ''}${r.voucher ? `<button class="btn secondary small" style="height:30px;margin-top:2px"${on({ push: 'ticket-detail', params: { id: 'k1' } })}>查看报名凭证</button>` : ''}</div></div>`).join('');
      };
      return `${head}${ui.seg(['全部', '未开始', '进行中', '已完成'], 0, 'cy')}<div style="height:14px"></div>${[0, 1, 2, 3].map((t) => ui.pane('cy', t, list(t))).join('')}`;
    },
    bind: (root, ctx) => { if (ctx.state === 'privacy') setTimeout(() => P.openSheet('privacy'), 380); },
  });

  P.page({
    id: 'participation-detail', title: '参与详情', area: '票务 · 参与', route: '/subpackageMember/mycanyuinfo/mycanyuinfo',
    states: ['normal', 'completed', 'loading', 'error', 'missing-param', 'signed-out'],
    refs: { normal: 'D11-mycanyuinfo-content', 'missing-param': 'D12-mycanyuinfo-missing' },
    nav: { title: '' },
    render: ({ state, params }) => {
      const head = '<div class="lt">参与详情</div>';
      if (state === 'missing-param') return head + ui.empty({ icon: 'warn', title: '缺少参与记录', detail: '这条链接不完整', action: { label: '返回我的参与', on: { back: '' } } });
      if (state === 'loading') return head + ui.skeleton('detail');
      /* State gap (account area): a reminder or shared link opened while signed out. */
      if (state === 'signed-out') return head + ui.signedOut({ title: '登录后查看参与详情', detail: '登录报名的账号，查看核销码、队伍和成绩' });
      if (state === 'error') return head + ui.error({ title: '参与详情加载失败' });
      const r = records.find((x) => x.id === params.id) || records[0];
      const done = state === 'completed';
      return `${head}<div class="between" style="margin:0 16px 16px"><b style="font:700 24px var(--sysd)">${esc(r.name.split(' · ')[0])}</b><span class="chip" style="background:#F8F8F8;color:#000">${esc(r.date)}</span></div>
        <div class="card" style="margin:0 16px"${on({ push: 'activity-detail', params: { id: r.aid } })}><div class="row" style="gap:8px">${A.badge('经典定向', 'blue')}<span class="small">${done ? '已完成' : '进行中'}</span></div><div style="margin:10px 0 12px">沿江完成城市线索</div>
          <div class="ticketing-a-prog"><div class="bar"><i style="width:${done ? 100 : 40}%;background:${done ? 'var(--green)' : '#F8F8F8'}"></i></div><div class="tiny faint" style="margin-top:6px">${done ? '5 / 5 个节点 · 用时 1 小时 48 分' : '2 / 5 个节点'}</div></div></div>
        <div class="group" style="margin-top:16px">${ui.cell({ icon: 'route', title: '城市线索', sub: done ? '全部线索已解锁' : '已解锁 2 条', on: { push: 'roam-session' } })}${ui.cell({ icon: 'ticket', title: '报名凭证', sub: '标准票 × 1', on: { push: 'ticket-detail', params: { id: 'k1' } } })}${ui.cell({ icon: 'bag', title: '订单详情', on: { push: 'order-detail', params: { id: 'o1' } } })}${done ? ui.cell({ icon: 'medal', title: '获得的徽章', sub: '外滩夜行 · 夜行者', on: { push: 'badges' } }) : ''}</div>
        <div style="height:24px"></div>
        <div class="ticketing-a-bar">${done ? `<button class="btn secondary" style="flex:1"${on({ push: 'activity-detail', params: { id: r.aid } })}>写评价</button><button class="btn primary" data-sheet="share">分享成绩</button>` : `<button class="btn primary"${on({ push: 'play-session', params: { id: r.id } })}>开始游戏</button>`}</div>`;
    },
  });
})(window.Proto);
