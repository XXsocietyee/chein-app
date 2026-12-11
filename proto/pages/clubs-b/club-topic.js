/* clubs-b · 俱乐部主办主题运营控台 (topic-detail, incl. the absorbed director console) and 剧情与玩法 (topic-story).
   Sources: chengyinhub-xcx/pages/club/topic-detail (index.wxml/js, director.js), pages/club/topic-story. */
(function (P) {
  'use strict';
  const B = P.clubsB;
  const { ui } = P;
  const esc = P.esc;
  const I = P.icon;
  const T = B.topic;

  /* ======================= club-topic-detail ======================= */
  const STATES = {
    reviewing: { text: '审核中', primary: '等待审核中', disabled: true, verify: false, reject: false, sessions: false, dot: 'var(--orange)' },
    rejected: { text: '未通过', primary: '修改并重新提交', verify: false, reject: true, sessions: true, dot: 'var(--red)', on: { push: 'publish-topic' } },
    confirmed: { text: '已确认', primary: '开始准备', verify: false, sessions: true, dot: 'var(--link)', on: { busy: '', 'busy-then': { state: 'preparing', toast: '已进入准备' } } },
    preparing: { text: '准备中', primary: '开始活动', verify: false, sessions: true, dot: 'var(--orange)', on: { dialog: { title: '开始这场活动？', msg: '开始后玩家可以签到并进入第一章，商家可以核销。', ok: '开始活动', then: { state: 'normal', toast: '活动已开始' } } } },
    normal: { text: '进行中', primary: '结束活动', verify: true, sessions: true, dot: 'var(--green)', on: { sheet: 'endSession' } },
    selfrun: { text: '进行中', primary: '去核销', verify: true, sessions: true, dot: 'var(--green)', on: { sheet: 'scan' } },
    ended: { text: '已结束', primary: '查看结算报告', verify: true, sessions: true, dot: 'var(--ink3)', on: { push: 'club-settlement' } },
  };
  const TD = { setting: { coopOpen: true, pinned: false, memberOnly: false }, board: true, custFilter: 0, chapter: 0, incident: -1, mode: -1, endTopic: false };
  const SESS = [['12月13日 周六 19:30', '林夏 负责 · 已报 8 人', '还有 2 天', '每周'], ['12月20日 周六 19:30', '主理人 负责 · 已报 0 人', '还有 9 天', '每周']];
  const CUSTOMERS = [['林夏', '12月13日 19:30 场', '138****5621', '已核销', 'ok', '核销 14:08'], ['阿柚', '12月13日 19:30 场', '139****0218', '待核销', 'warn', ''], ['周一一', '12月13日 19:30 场', '无号码查看权限', '已接洽', 'warn', ''], ['Momo', '12月20日 19:30 场', '186****3321', '待核销', 'warn', '']];
  const CHIPS = ['全部', '待核销', '已接洽', '已核销'];
  const RULES = [
    ['退出俱乐部', [['主理人不能直接退出', '要先在成员治理里转让主理人，或解散俱乐部。'], ['退出会一并终止会籍', '会一并处理未到期的会籍：列出已取消的期数、被拦下的账单、待审条数与不可退条数。'], ['群聊清理与退出一起完成', '群聊权限没清理干净就不会退出，不会出现「退了但群还在」。', 'warn']]],
    ['退出队伍', [['最后一人退出 = 队伍解散', '同时关闭队伍群聊。'], ['队长退出会自动移交', '移交给最早加入的其他在队成员，并通知他已成为队长。'], ['不在队里就退不了', '只有当前在队的成员能退出。']]],
    ['退出以后的钱', [['已核销不退', '已核销的报名不可退款；自由探索是唯一例外，需人工核实，请联系客服。', 'danger'], ['过了时点不退', '城市定向按集合时间、自由探索按主题有效期、活动按开始时间，各有一个截止时点。'], ['进了履约窗不退', '已进入履约窗的报名不可退款。'], ['算不出来 ≠ 不该退', '退款截止时间缺失时转人工核实，不由系统自行决定。', 'warn']]],
    ['暂停一个节点', [['原因和预计恢复时间都必填', '两个都要填，否则提交不了。'], ['必须绑一个已批准的备用方案', '不能直接指定备用节点。'], ['暂停期间这一站停摆', '玩家提交不了，商家也核验不了。'], ['「保底完成」是自动的', '节点暂停并绑好备用方案后，玩家到达备用节点会自动记为保底完成', 'warn']]],
    ['取消一整场', [['会下架本场、处理退款并终止候补', '取消原因 2–255 字必填，会随通知一起发给已报名的人。', 'danger']]],
  ];
  const tone = (t) => t === 'danger' ? 'var(--red)' : t === 'warn' ? 'var(--orange)' : 'var(--ink)';
  const toggleRow = (title, key) => `<div class="clubs-b-row static"><div class="tx"><b>${title}</b></div><button class="toggle${TD.setting[key] ? ' on' : ''}"${B.cb('tdToggle', key)} aria-label="${title}" aria-pressed="${TD.setting[key]}"></button></div>`;

  P.page({
    id: 'club-topic-detail', title: '活动详情', area: '俱乐部 · 主理人', route: '/pages/club/topic-detail/index',
    states: ['normal', 'reviewing', 'rejected', 'confirmed', 'preparing', 'selfrun', 'ended', 'loading', 'error', 'missing-param'],
    refs: { normal: 'F56-club-topic-detail-running' },
    nav: ({ state }) => ({ title: '', clear: !['loading', 'error', 'missing-param'].includes(state), right: [{ icon: 'share', label: '分享', on: { sheet: 'share' } }] }),
    sheets: {
      more: ({ state }) => ({ full: true, html: `<h4>更多</h4><div class="clubs-b-card raised">${B.row({ title: '剧情与玩法', on: { push: 'club-topic-story', params: { topicId: '9' } } })}${state === 'selfrun' ? B.row({ title: '结束活动', on: { sheet: 'endSession' } }) : ''}${B.row({ title: '核销记录', on: { push: 'club-checkin' } })}${B.row({ title: '场次管理', on: { push: 'club-event-ops' } })}${B.row({ title: '退出与暂停规则', on: { sheet: 'rules' } })}</div>
        <div class="pad" style="margin:18px 0 8px"><b style="font:600 17px var(--sysd)">${esc(T.name)}</b> <span class="clubs-b-badge ok">已上架</span></div>
        <div class="clubs-b-card raised">${B.row({ title: '编辑主题内容', on: { push: 'project-edit' } })}${B.row({ title: '确认终价', on: { push: 'topic-pricing' } })}${B.row({ title: '承接审核', on: { push: 'project-detail' } })}</div>
        <div class="group-title">开放商家对接</div><div class="clubs-b-card raised">${toggleRow('开放商家承接', 'coopOpen')}${[['第一章 · 外滩起点', '巷屿咖啡 已承接'], ['第二章 · 霓虹段', '待招商'], ['第三章 · 江边终点', '和平饭店 已承接']].map(([t, v]) => B.row({ title: t, value: v, tone: v === '待招商' ? 'warn' : '', on: { toast: t + ' · ' + v } })).join('')}</div>
        <div class="group-title">在俱乐部页的展示</div><div class="clubs-b-card raised">${toggleRow('置顶在俱乐部主页', 'pinned')}${toggleRow('只对成员可见', 'memberOnly')}</div>
        <div class="clubs-b-card raised" style="margin-top:14px">${B.row({ title: '结束主题', sub: '未核销票原价退回', danger: true, on: { sheet: 'endTopic' } })}</div>
        <div class="clubs-b-hint">已核销订单转平台处理</div><div style="height:20px"></div>` }),
      merchants: () => `<h4>商家</h4><div class="clubs-b-card raised">${[['巷屿咖啡', '第 1 站 · 和平饭店门廊', '138****2201'], ['和平饭店', '第 7 站 · 外滩观景平台', '']].map(([n, s, p]) => `<div class="clubs-b-member">${B.mark(n)}<div class="tx"><b>${n}</b><span>${s}</span><span>${p || '商家未公开联系方式'}</span></div>${p ? `<button class="clubs-b-mini"${B.cb('copyPhone', p)} aria-label="复制 ${n} 的手机号">复制</button>` : ''}</div>`).join('')}</div><div style="height:12px"></div>`,
      customers: () => {
        const rows = CUSTOMERS.filter((c) => !TD.custFilter || c[3] === CHIPS[TD.custFilter]);
        return { full: true, html: `<h4>报名参与者</h4><div class="row pad" style="gap:14px;margin-bottom:10px"><span class="small">已售 24</span><span class="small" style="color:var(--orange)">待核销 11</span><span class="small" style="color:var(--green)">已核销 13</span></div>
          <div class="chips" style="margin-bottom:10px">${CHIPS.map((c, i) => `<button class="${i === TD.custFilter ? 'sel' : ''}"${B.cb('tdCustFilter', i)} aria-label="只看${c}">${c}</button>`).join('')}</div>
          <div class="clubs-b-card raised">${rows.length ? rows.map(([n, t, p, s, c, v]) => `<div class="clubs-b-member">${B.mark(n)}<div class="tx"><b>${n}</b><span>${t}</span><span>${p}</span></div>${p.includes('*') ? `<button class="clubs-b-call"${B.at({ asheet: B.phoneSheet(n, p) })} aria-label="拨打 ${n} 的电话">${I('handset', 17)}</button>` : ''}<div style="text-align:right"><span class="clubs-b-badge ${c}">${s}</span>${v ? `<div class="tiny faint" style="margin-top:3px">${v}</div>` : ''}</div></div>`).join('') : '<div style="padding:22px;text-align:center" class="small muted">这一档还没有人<br><span class="tiny faint">换个筛选试试</span></div>'}</div>
          <div class="clubs-b-card raised" style="margin-top:12px">${B.row({ title: '定向广播', on: { sheet: 'broadcast' } })}</div>
          <div class="group-title">按参与日期 · 报名人数</div><div class="clubs-b-card raised">${[['12月13日', '8 人'], ['12月20日', '0 人'], ['12月6日', '16 人']].map(([d, n]) => B.row({ title: d, value: n, on: { toast: d + ' · ' + n } })).join('')}</div><div style="height:16px"></div>` };
      },
      broadcast: () => `<h4>定向广播</h4><div class="pad">${`<div class="seg" data-seg style="margin:0 0 12px"><span class="thumb"></span><button class="sel">全部玩家</button><button>按队伍</button><button>指定的人</button></div>`}<div class="small faint" style="margin-bottom:8px">将发送给 24 人</div></div><textarea class="clubs-b-ta" style="background:rgba(255,255,255,.08)" maxlength="200" placeholder="写给玩家的现场通知，例如：集合点改到外滩信号台北侧"></textarea><div class="pad" style="margin-top:14px"><button class="btn primary"${B.cb('tdBroadcast')}>发送给 24 人</button></div>`,
      rules: () => ({ full: true, html: `<h4>退出与暂停规则</h4>${RULES.map(([t, rows]) => `<div class="group-title">${t}</div><div class="clubs-b-card raised">${rows.map(([a, b, c]) => `<div class="clubs-b-row static" style="align-items:flex-start"><div class="tx"><b style="color:${tone(c)}">${a}</b><span style="white-space:normal">${b}</span></div></div>`).join('')}</div>`).join('')}<div style="height:24px"></div>` }),
      endSession: () => B.dangerSheet({ title: '结束这场活动？', content: '结束后不能再核销、不能再改队伍与角色；已产生的结算事实会保留。此操作不可撤销。', rows: [], confirm: '结束活动', on: { busy: '', 'busy-then': { state: 'ended', toast: '活动已结束' } } }),
      endTopic: () => B.dangerSheet({ title: `结束「${T.name}」？`, rows: [['ticket', '主题下架停售，未核销的票原价退回'], ['info', '已核销订单转平台处理'], ['warn', '此操作不可撤销']], confirm: '结束主题', on: { busy: '', 'busy-then': { state: 'ended', toast: '主题已结束 · 退款处理中' } } }),
      scan: () => `<h4>扫码核销</h4><div class="pad gap12" style="align-items:center;text-align:center"><div style="width:220px;height:220px;border-radius:24px;border:2px solid rgba(255,255,255,.4);display:grid;place-items:center;position:relative;overflow:hidden"><div style="position:absolute;left:10%;right:10%;height:2px;background:var(--green);box-shadow:0 0 12px var(--green);animation:clubs-b-scan 1.8s ease-in-out infinite alternate"></div>${I('qr', 90)}</div><span class="small muted">对准玩家票夹里的核销码</span><button class="btn primary" data-push="club-checkin">模拟扫到：林夏 · 标准单人票</button><button class="btn secondary" data-toast="已打开输码核销">手动输入核销码</button></div><style>@keyframes clubs-b-scan{from{top:12%}to{top:86%}}</style>`,
      opsTime: () => B.wheelSheet('修改集合时间', [{ items: ['12月13日', '12月14日', '12月15日'], sel: 0 }, { items: ['18', '19', '20', '21'], sel: 1 }, { items: ['00', '15', '30', '45'], sel: 2 }], 'tdOpsTime'),
      unlock: () => `<h4>手动放行章节</h4><div class="clubs-b-sheet-list">${['第二章 · 霓虹段', '第三章 · 江边终点'].map((c, i) => `<button class="${TD.chapter === i ? 'on' : ''}"${B.cb('tdChapter', i)}><span class="tx">${c}</span><span class="mk">${TD.chapter === i ? '已选' : '选择'}</span></button>`).join('')}</div><label class="clubs-b-field-l">现场原因（选填）</label><textarea class="clubs-b-ta" style="margin-top:0;background:rgba(255,255,255,.08);min-height:70px" placeholder="写明放行原因" maxlength="200"></textarea><div class="clubs-b-hint">玩家进度与发放状态保持不变</div><div class="pad" style="margin-top:12px"><button class="btn primary" data-busy data-busy-then='{"toast":"已放行 · 全部队伍可进入下一章"}'>放行</button></div>`,
      teams: () => `<h4>队伍进度</h4><div class="clubs-b-card raised">${[['霓虹一队', '第二章 · 第 4 站', '卡点节点 外白渡桥 · 提示层级 2'], ['夜航小分队', '第一章 · 第 3 站', '最近有效事件 2 分钟前'], ['江边慢慢走', '第一章 · 第 1 站', '提示层级 待确认']].map(([n, a, b]) => B.row({ title: n, sub: a + ' · ' + b, on: { toast: n + ' · ' + a } })).join('')}</div><div class="group-title">队伍协作</div><div class="clubs-b-card raised">${B.row({ title: '霓虹一队 → 全场：「第二站门口排队较长」', sub: '19:52' })}</div><div style="height:16px"></div>`,
      roles: () => `<h4>角色分配</h4><div class="group-title">选择成员</div><div class="clubs-b-sheet-list">${['林夏', '阿柚', '周一一'].map((n, i) => `<button class="${i === 0 ? 'on' : ''}" data-toast="已选择 ${n}" data-keep>${B.mark(n)}<span class="tx">${n}</span><span class="mk">${i === 0 ? '已选' : '选择'}</span></button>`).join('')}</div><div class="group-title">分配角色</div>${P.ui.chips(['侦探', '记录员', '向导', '摄影师'])}<div class="pad" style="margin-top:16px"><button class="btn primary" data-busy data-busy-then='{"toast":"已分配：林夏 · 侦探"}'>确认分配</button></div>`,
      incidents: () => `<h4>现场事件</h4><div class="clubs-b-sheet-list">${[['霓虹一队 · 第 4 站', '商家临时闭店，玩家无法核验'], ['夜航小分队 · 第 3 站', '玩家申请跳过本题']].map(([a, b], i) => `<button class="${TD.incident === i ? 'on' : ''}"${B.cb('tdIncident', i)}><span class="tx">${a}<br><small class="faint">${b}</small></span><span class="mk">${TD.incident === i ? '已选' : '选择'}</span></button>`).join('')}</div><div class="group-title">处理方式</div><div class="clubs-b-sheet-list">${['启用备用方案', '记为保底完成', '暂不处理，继续观察'].map((m, i) => `<button class="${TD.mode === i ? 'on' : ''}"${B.cb('tdMode', i)}><span class="tx">${m}</span><span class="mk">${TD.mode === i ? '已选' : '选择'}</span></button>`).join('')}</div><div class="pad" style="margin-top:12px"><button class="btn primary"${TD.incident < 0 || TD.mode < 0 ? ' disabled' : ''} data-busy data-busy-then='{"toast":"现场事件已处理"}'>确认处理</button></div>`,
    },
    render: ({ state }) => {
      if (state === 'loading') return `<div style="height:8px"></div>${B.loading('正在加载活动详情', 'detail')}`;
      if (state === 'error') return ui.error({ title: '活动无法打开', detail: '网络开小差了，请稍后重试', label: '重新加载' });
      if (state === 'missing-param') return B.missing('链接已失效');
      const S = STATES[state];
      const qa = [['bag', '商家', { sheet: 'merchants' }], ['people', '报名参与者', { sheet: 'customers' }], ['qr', '团码', { push: 'club-group-code' }], ['ellipsis', '更多', { sheet: 'more' }]];
      let html = `<div style="position:relative;margin-top:-106px">
          <div style="height:258px;background:url(${T.cover}) center/cover;position:relative"><div style="position:absolute;inset:0;background:linear-gradient(rgba(0,0,0,.25),rgba(0,0,0,.1) 40%,#000)"></div>
            <img src="${B.img('mer1.jpg')}" alt="承接商家" style="position:absolute;left:16px;bottom:-30px;width:68px;height:68px;border-radius:50%;object-fit:cover;box-shadow:0 0 0 3px #000,0 0 0 4px rgba(255,255,255,.3)">
            <span style="position:absolute;right:16px;bottom:14px;display:inline-flex;align-items:center;gap:6px;padding:5px 12px;border-radius:100px;background:rgba(0,0,0,.6);backdrop-filter:blur(10px);font:600 13px var(--sys)" role="status" aria-label="活动状态 ${S.text}"><i style="width:7px;height:7px;border-radius:50%;background:${S.dot}"></i>${S.text}</span></div>
          <div class="pad" style="margin-top:42px"><b style="font:700 23px var(--sysd)">${esc(T.name)}</b>
            <div class="row small faint" style="margin-top:6px;gap:14px"><span class="row" style="gap:4px">${I('calendar', 14)}${T.dateRange}</span><span class="row" style="gap:4px">${I('clock', 14)}${T.verifyMode}</span></div>
            <div class="row" style="gap:8px;margin-top:10px">${T.chips.map((c) => `<span class="chip" style="background:none;border:.5px solid rgba(255,255,255,.25);height:28px;padding:0 12px" role="button" tabindex="0" data-toast="${c}">${c}</span>`).join('')}</div></div>
          <div style="display:flex;justify-content:space-around;margin:22px 8px 4px" role="navigation" aria-label="活动快捷入口">${qa.map(([ic, l, on]) => `<button style="background:none;border:0;cursor:pointer;display:flex;flex-direction:column;align-items:center;gap:8px;width:90px"${B.at(on)} aria-label="${l}"><span class="glass-btn" style="width:56px;height:56px;border-radius:28px;pointer-events:none">${I(ic, 22)}</span><span class="small">${l}</span></button>`).join('')}</div>
        </div>`;
      if (S.reject) html += `<div class="banner err" style="margin-top:18px;flex-direction:column;align-items:flex-start;gap:4px" role="alert"><b>未通过原因</b><span>第二章的集合点位于施工区域，请更换到可安全聚集的地点后重新提交。</span></div>`;
      if (S.verify) html += `${B.sec('核销', '<button class="link" data-push="club-checkin" aria-label="打开核销台账">台账 ' + B.chev() + '</button>')}<div class="clubs-b-stat3">${[[13, '待核销'], [11, '我已核销'], [24, '本场总人数']].map(([n, l]) => `<div role="button" tabindex="0" data-sheet="customers"><b>${n}</b><span>${l}</span></div>`).join('')}</div>`;
      html += `${B.sec('主题')}<div class="clubs-b-card" style="cursor:pointer" data-push="club-topic-story" data-params='{"topicId":"9"}' role="button" aria-label="打开剧情与玩法"><div style="height:120px;background:url(${T.cover}) center/cover"></div><div style="padding:14px 16px"><b style="font:600 17px var(--sysd)">${esc(T.name)}</b><div class="small faint" style="margin:3px 0 10px">${T.structure}</div><div class="row" style="gap:6px"><span class="clubs-b-badge ok">剧情已写</span><span class="clubs-b-badge">7 站已配置</span></div><div class="row small muted" style="margin-top:12px;justify-content:flex-end;gap:2px">打开剧情与玩法 ${I('chev', 13)}</div></div></div>`;
      if (S.sessions) html += `${B.sec('接下来', '<button class="link" data-push="club-event-ops" aria-label="管理场次">管理场次 ' + B.chev() + '</button>')}<div class="clubs-b-card" style="padding:6px 16px">${SESS.map(([w, who, eta, k]) => `<div class="row" style="align-items:flex-start;padding:10px 0;cursor:pointer" data-push="club-event-ops" role="button" tabindex="0"><i style="width:8px;height:8px;border-radius:50%;background:var(--green);margin-top:7px;flex:0 0 auto"></i><div style="flex:1"><b style="font:500 15px var(--sys)">${w}</b><div class="small faint">${who}</div><div class="tiny" style="color:var(--green)">${eta}</div></div><span class="clubs-b-badge">${k}</span></div>`).join('')}</div>`;
      else html += `<div class="clubs-b-note" style="margin-top:18px">暂无场次 · 审核通过后可以在「场次管理」里开场</div>`;
      // director console (absorbed into this page)
      if (state === 'preparing') {
        html += `${B.sec('准备总览')}<div class="group-title" style="margin-top:0">节点状态 · 6/7 站已就绪</div><div class="clubs-b-card">${[['和平饭店门廊', '已就绪', 'ok'], ['外滩观景平台', '已就绪', 'ok'], ['外白渡桥', '商家未确认', 'warn']].map(([n, v, c]) => B.row({ title: n, value: v, tone: c, on: { toast: n + ' · ' + v } })).join('')}</div>
          <div class="group-title">队伍进度 · 3 支队伍已签到</div><div class="clubs-b-card">${[['霓虹一队', '4/4 人已签到'], ['夜航小分队', '3/4 人已签到']].map(([n, v]) => B.row({ title: n, value: v, on: { sheet: 'teams' } })).join('')}</div>
          <div class="clubs-b-note warn">外白渡桥的商家还没确认承接，开始前请联系商家</div><div class="clubs-b-card" style="margin-top:10px">${B.row({ title: '联系商家', on: { sheet: 'merchants' } })}</div>`;
      }
      if (state === 'normal' || state === 'selfrun') {
        html += `<div class="clubs-b-card" style="margin-top:18px">${B.row({ title: '集合时间', sub: '12月13日 周六 19:30 · 外滩信号台', value: '修改', on: { sheet: 'opsTime' } })}</div>
          <div class="row pad" style="flex-wrap:wrap;gap:8px;margin-top:14px">${[['手动放行', 'unlock'], ['队伍进度', 'teams'], ['角色分配', 'roles'], ['现场事件', 'incidents'], ['定向广播', 'broadcast']].map(([l, s]) => `<button class="clubs-b-mini" data-sheet="${s}">${l}</button>`).join('')}</div>
          <div class="clubs-b-sec"><span>排行榜</span><button class="clubs-b-mini"${B.cb('tdBoard')} aria-label="调整排行榜可见性">${TD.board ? '隐藏榜单' : '显示榜单'}</button></div>
          <div class="clubs-b-card" style="${TD.board ? '' : 'opacity:.4'}">${[['1', '霓虹一队', '6/7 站 · 01:12:08'], ['2', '夜航小分队', '5/7 站 · 01:20:44'], ['3', '江边慢慢走', '3/7 站 · 00:58:10']].map(([r, n, v]) => `<div class="clubs-b-row" data-sheet="teams" role="button" tabindex="0"><b style="width:22px;font:800 18px var(--sysd);font-style:italic">${r}</b><div class="tx"><b>${n}</b></div><span class="v">${v}</span></div>`).join('')}</div>
          ${TD.board ? '' : '<div class="clubs-b-note">榜单已对玩家隐藏</div>'}`;
      }
      if (state === 'ended') {
        html += `<div class="clubs-b-sec"><span>活动复盘</span><button class="clubs-b-mini" data-busy data-busy-then='{"toast":"复盘数据已复制"}'>复制复盘数据</button></div>
          <div class="clubs-b-stat3">${[['24', '参与玩家'], ['6', '完赛队伍'], ['1:14', '平均用时']].map(([n, l]) => `<div role="button" tabindex="0" data-toast="${l} ${n}"><b>${n}</b><span>${l}</span></div>`).join('')}</div>
          <div class="group-title">节点完成</div><div class="clubs-b-card">${[['和平饭店门廊', '24/24'], ['外滩观景平台', '22/24'], ['外白渡桥', '19/24']].map(([n, v]) => B.row({ title: n, value: v, on: { toast: n + ' 完成 ' + v } })).join('')}</div>
          <div class="group-title">榜单</div><div class="clubs-b-card">${[['1', '霓虹一队', '01:12:08'], ['2', '夜航小分队', '01:20:44']].map(([r, n, v]) => B.row({ title: `${r}  ${n}`, value: v, on: { toast: n } })).join('')}</div>`;
      }
      if (state === 'confirmed') html += `<div class="clubs-b-note" style="margin-top:14px">暂未开售 · 开始准备后玩家可以看到集合信息</div>`;
      const cta = S.disabled ? `<button class="btn primary" disabled aria-disabled="true">${S.primary}</button>` : `<button class="btn primary"${B.at(S.on)}>${S.primary}</button>`;
      html += `<div style="height:40px"></div><div class="cta" style="flex-direction:column;gap:8px"><button class="link small row" style="justify-content:center;color:var(--ink2);gap:4px" data-sheet="rules" aria-label="查看退出与暂停规则">${I('info', 14)}退出与暂停规则 ${I('chev', 12)}</button>${cta}</div>`;
      return html;
    },
  });
  B.fn.tdToggle = (k, el) => { TD.setting[k] = !TD.setting[k]; el.classList.toggle('on', TD.setting[k]); el.setAttribute('aria-pressed', TD.setting[k]); P.toast(TD.setting[k] ? '已开启' : '已关闭'); };
  B.fn.tdCustFilter = (i) => { TD.custFilter = i; P.openSheet('customers'); };
  B.fn.copyPhone = (p) => B.copy(p, '手机号已复制');
  B.fn.tdBroadcast = () => { const t = B.sheetText(); if (!t) { P.toast('先写广播内容'); return; } P.closeOverlays(); P.toast('已发送给 24 人'); };
  B.fn.tdBoard = () => { TD.board = !TD.board; B.rr(); P.toast(TD.board ? '榜单已对玩家显示' : '榜单已对玩家隐藏'); };
  B.fn.tdOpsTime = () => { const v = B.wheelValues(); P.toast(`集合时间已改为 ${v[0]} ${v[1]}:${v[2]}`); };
  B.fn.tdChapter = (i) => { TD.chapter = i; P.openSheet('unlock'); };
  B.fn.tdIncident = (i) => { TD.incident = i; P.openSheet('incidents'); };
  B.fn.tdMode = (i) => { TD.mode = i; P.openSheet('incidents'); };

  /* ======================= club-topic-story (剧情与玩法) ======================= */
  const CHAPTERS = [
    { title: '第一章 · 外滩起点', meta: '2 站 · 约 40 分钟', story: '1937 年的夏夜，外滩的霓虹第一次熄灭。你在和平饭店门廊捡到一张褪色的船票，背面写着一行字：「灯亮之前，去江边找第七个人。」门童说这张票属于一位再也没回来的摄影师，他的相机还挂在观景平台的栏杆上。沿着他留下的胶片，你要在今晚把外滩的光一盏盏找回来。', stops: [{ seq: 1, time: '5 分钟', name: '和平饭店门廊', addr: '中山东一路 20 号', walk: '' }, { seq: 2, time: '12 分钟', name: '外滩观景平台', addr: '中山东一路 · 近南京东路', walk: '步行 3 分钟到达' }], plays: [{ title: '褪色的船票', badge: '文字答案', meta: '第 1 站 和平饭店门廊 · 10 分钟 · 难度2', ans: true, img: 'assets/fe-night.jpg' }, { title: '栏杆上的相机', badge: '拍照打卡 · 无答案', meta: '第 2 站 外滩观景平台 · 8 分钟', ans: false, img: 'assets/city-camera.jpg' }] },
    { title: '第二章 · 霓虹段', meta: '3 站 · 约 60 分钟', story: '', stops: [{ seq: 1, time: '15 分钟', name: '外白渡桥', addr: '', walk: '' }, { seq: 2, time: '10 分钟', name: '上海大厦', addr: '北苏州路 20 号', walk: '步行 6 分钟到达' }], plays: [] },
    { title: '第三章 · 江边终点', meta: '未开放 · 待招商', story: '', stops: [], plays: [] },
  ];
  const TS = { chapter: 0, expanded: false, answer: null, answerState: 'ready' };
  P.page({
    id: 'club-topic-story', title: '剧情与玩法', area: '俱乐部 · 主理人', route: '/pages/club/topic-story/index',
    states: ['normal', 'play', 'empty', 'loading', 'error', 'missing-param'],
    refs: { normal: 'F57-club-topic-story-route' },
    nav: { title: '剧情与玩法' },
    sheets: {
      answer: () => {
        const p = TS.answer || {};
        let body;
        if (TS.answerState === 'loading') body = '<div class="clubs-b-hint" role="status">正在取答案…</div>';
        else if (TS.answerState === 'error') body = B.inlineErr({ net: true, title: '答案没取到', sub: '答案暂时取不到，请稍后再试', action: '重试' }).replace('<button class="clubs-b-mini"', `<button class="clubs-b-mini"${B.cb('tsAnswer', p.idx)}`);
        else body = `<div class="group-title" style="margin-top:4px">题面</div><div class="clubs-b-card raised small" style="padding:14px 16px">船票背面的日期，对应门廊哪一块铜牌？</div>
          <div class="group-title">答案</div><div class="clubs-b-card raised" style="padding:14px 16px;color:var(--green);font:700 20px var(--sysd)">1929</div>
          <div class="group-title">提示</div><div class="clubs-b-card raised gap8" style="padding:14px 16px"><span class="small">1 · 看门廊左侧的铜牌</span><span class="small">2 · 数字和饭店建成年份有关</span></div>
          <div class="group-title">玩家答错时的反馈</div><div class="clubs-b-card raised small muted" style="padding:14px 16px">再看看门廊左边，铜牌上的年份和船票上的不一样。</div>
          <div class="banner" style="margin-top:14px">答案只给主办方和这一站的接待方看，用于现场判定玩家能否通过。玩家端看不到这一段。</div>`;
        return `<h4>答案</h4><div class="pad small faint" style="text-align:center;margin:-8px 0 8px">${esc(p.title || '')}</div>${body}<div style="height:12px"></div>`;
      },
    },
    render: ({ state }) => {
      if (state === 'missing-param') return ui.empty({ icon: 'warn', title: '链接已失效', detail: '缺少主题信息，请从俱乐部页面重新进入', action: { label: '返回', primary: false, on: { back: '' } } });
      const tabSel = state === 'play' ? 1 : 0;
      const tabs = ui.seg(['路线', '玩法'], tabSel, 'story');
      const aigc = '<div class="pad" style="margin:10px 0 0"><span class="chip">AI 生成</span></div>';
      if (state === 'loading') return tabs + B.loading('正在加载剧情与玩法');
      if (state === 'error') return tabs + ui.error({ title: '剧情与玩法无法打开', detail: '剧情与玩法加载失败，请重试', label: '重试' });
      const chapters = state === 'empty' ? [] : CHAPTERS;
      const route = chapters.length ? chapters.map((c) => `<div style="margin:20px 16px 0"><b style="font:700 19px var(--sysd)">${esc(c.title)}</b><div class="small faint" style="margin-top:2px">${esc(c.meta)}</div></div>
        ${c.stops.length ? `<div style="position:relative;margin:12px 16px 0;padding-left:34px"><div style="position:absolute;left:12px;top:14px;bottom:30px;border-left:1.5px solid rgba(255,255,255,.18)"></div>${c.stops.map((s) => `${s.walk ? `<div class="tiny faint" style="margin:10px 0 8px">${s.walk}</div>` : ''}<div style="position:relative;margin-bottom:4px"><span style="position:absolute;left:-34px;top:10px;width:24px;height:24px;border-radius:50%;background:var(--raised);display:grid;place-items:center;font:600 12px var(--sys)">${s.seq}</span>
          <div class="clubs-b-card" style="margin:0;display:flex;gap:12px;padding:10px;cursor:pointer" role="button" tabindex="0" data-toast="${esc(s.name)}"><div style="width:110px;height:80px;border-radius:10px;background:var(--raised);display:grid;place-items:center;color:var(--ink3);flex:0 0 auto" aria-label="${esc(s.name)} 暂无图片">${I('camera', 22)}</div><div style="flex:1;min-width:0;display:flex;flex-direction:column;justify-content:space-between"><div><span class="tiny faint">${s.time}</span><b style="display:block;font:600 16px var(--sysd)">${esc(s.name)}</b></div>${s.addr ? `<button class="link small row" style="gap:4px;color:var(--ink2);text-align:left" data-asheet='${esc(JSON.stringify({ title: s.name + ' · ' + s.addr, items: [{ t: '在地图中查看', push: 'roam-map' }, { t: '复制地址', toast: '地址已复制' }] }))}'>${I('pin', 13)}${esc(s.addr)}</button>` : `<span class="small faint row" style="gap:4px">${I('pin', 13)}未填写地址</span>`}</div></div></div>`).join('')}</div>` : '<div class="clubs-b-card" style="margin-top:12px;padding:18px;text-align:center"><span class="small muted">这一章还没有节点</span></div>'}`).join('') : ui.empty({ icon: 'route', title: '暂无路线' });
      const ch = chapters[TS.chapter] || chapters[0];
      const play = !ch ? ui.empty({ icon: 'route', title: '暂无路线' }) : `<div class="chips" style="margin-top:12px">${chapters.map((c, i) => `<button class="${i === TS.chapter ? 'sel' : ''}"${B.cb('tsChapter', i)} aria-label="切换到${esc(c.title)}">${esc(c.title)}</button>`).join('')}</div>
        <div class="clubs-b-sec"><span>本章剧情</span><small>${esc(ch.title)}</small></div>
        <div class="clubs-b-card raised" style="padding:14px 16px">${ch.story ? `<div class="small muted" style="line-height:1.7;${TS.expanded ? '' : 'display:-webkit-box;-webkit-line-clamp:4;-webkit-box-orient:vertical;overflow:hidden'}">${esc(ch.story)}</div><button class="link small" style="color:var(--ink);margin-top:8px;font-weight:500"${B.cb('tsExpand')} aria-label="${TS.expanded ? '收起本章剧情' : '展开本章剧情全文'}">${TS.expanded ? '收起 ▴' : '展开全文 ▾'}</button>` : '<span class="small faint">这一章还没有写剧情。</span>'}</div>
        <div class="clubs-b-sec"><span>本章玩法</span><small>${ch.plays.length} 个</small></div>
        ${ch.plays.length ? `<div class="gap12">${ch.plays.map((p, i) => `<div class="pcard" style="margin:0 16px;height:266px;background-image:url(${p.img});cursor:default"><span class="chip" style="position:absolute;top:12px;left:12px;z-index:1;background:rgba(0,0,0,.55)">${esc(p.badge)}</span><span style="position:absolute;top:10px;right:14px;z-index:1;font:800 30px var(--sysd);font-style:italic;opacity:.85">${i + 1}</span><div class="cap"><b>${esc(p.title)}</b><span>${esc(p.meta)}</span><div class="row" style="margin-top:10px;gap:8px"><button class="btn ${p.ans ? 'secondary' : 'primary'} small" data-push="template-detail" data-params='{"id":"t1"}' aria-label="查看${esc(p.title)}的模板介绍">看看模板</button>${p.ans ? `<button class="btn primary small"${B.cb('tsAnswer', i)} aria-label="查看${esc(p.title)}的答案">查看答案</button>` : ''}</div></div></div>`).join('')}</div>` : ui.empty({ icon: 'sparkle', title: '这一章还没有玩法' })}`;
      return `${tabs}${chapters.length ? aigc : ''}${ui.pane('story', 0, route, tabSel)}${ui.pane('story', 1, play, tabSel)}<div class="spacer"></div><div class="spacer"></div>`;
    },
  });
  B.fn.tsChapter = (i) => { TS.chapter = i; TS.expanded = false; B.rr('play'); };
  B.fn.tsExpand = () => { TS.expanded = !TS.expanded; B.rr('play'); };
  B.fn.tsAnswer = (i) => {
    const ch = CHAPTERS[TS.chapter]; const p = ch.plays[i] || ch.plays[0];
    TS.answer = { title: p.title, idx: i }; TS.answerState = 'loading'; P.openSheet('answer');
    TS.tries = (TS.tries || 0) + 1;
    setTimeout(() => { TS.answerState = TS.tries === 2 ? 'error' : 'ready'; P.openSheet('answer'); }, 700);
  };
})(window.Proto);
