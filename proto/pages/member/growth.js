/* Member lane — play records & growth: character, orient-score, badges (badge-wall), badge-3d,
   growth (growthcenter), leaderboard, video-bounty. */
(function (P) {
  const { ui } = P;
  const M = P.member;
  const I = P.icon;
  const esc = P.esc;
  const A = ui.attrs;
  const S = M.store;

  /* ============ character · /subpackageMember/character/index ============ */
  /* MP: subpackageMember/character — 标题「我的角色卡」;ready/template:头卡(本人角色卡|角色模板 + mono 标签 + 定义说明)→ 每个属性一张卡
     (图标 + 名称 + 数值 / 进度条 / 星 / 保留范围 · 范围 / 等级)→ RPG 卡(动量 / 时钟 / 侧面 / 本局特质)→ 刷新角色卡;
     其余状态一律 cy-empty(kind 图标 + 标题 + 按钮)。无可见属性 = 「链接已失效 · 返回」。 */
  if (!document.getElementById('ch-css')) {
    const st = document.createElement('style'); st.id = 'ch-css';
    st.textContent = `
.screen[data-page="character"]{background:#000}.screen[data-page="character"]>.amb{display:none}
.ch{padding:16px 16px 32px;color:#F8F8F8}
.ch-card{background:#1C1C1E;border-radius:16px;padding:16px;box-shadow:inset 0 .5px 0 rgba(255,255,255,.08)}
.ch-sec{margin-top:16px}
.ch-hd{display:flex;align-items:center;justify-content:space-between;gap:12px}
.ch-t{font:400 16px var(--sys);overflow-wrap:anywhere}
.ch-at{display:flex;align-items:center;gap:8px;min-width:0}
.ch-v{font:400 18px var(--sys);font-variant-numeric:tabular-nums;flex-shrink:0}
.ch-note{display:block;color:#C7C7C7;font:400 14px var(--sys);margin-top:8px;overflow-wrap:anywhere}
.ch-meta{display:flex;justify-content:space-between;flex-wrap:wrap;gap:8px;margin-top:12px;color:#C7C7C7;font:400 11px var(--sys)}
.ch-meter{height:8px;margin-top:12px;border-radius:999px;background:#48484A;overflow:hidden}.ch-meter i{display:block;height:100%;background:#F8F8F8}
.ch-stars{display:flex;flex-wrap:wrap;gap:4px;margin-top:12px;color:rgba(255,255,255,.4)}.ch-stars .on{color:#F8F8F8}
.ch-tag{flex:none;padding:2px 8px;border-radius:999px;background:#141416;color:#A8A8A8;font:500 11px var(--sys);white-space:nowrap}
.ch-btn{width:100%;height:44px;border-radius:999px;border:0;background:rgba(255,255,255,.1);color:#F8F8F8;font:600 14px var(--sys);cursor:pointer}
.ch-empty{display:flex;flex-direction:column;align-items:center;justify-content:center;padding:24px 16px;text-align:center}
.ch-empty .g{width:80px;height:60px;display:flex;align-items:center;justify-content:center;color:#A8A8A8;margin-bottom:18px}
.ch-empty b{font:600 14px var(--sys);color:#F8F8F8}
.ch-empty button{margin-top:20px;padding:0 16px;height:38px;border-radius:999px;border:0;background:#fff;color:#0A0A0A;font:500 12px var(--sys);cursor:pointer}
.ch-spin{width:24px;height:24px;margin:0 0 12px;border:2px solid #A8A8A8;border-top-color:transparent;border-radius:50%;animation:chSpin .8s linear infinite}
@keyframes chSpin{to{transform:rotate(360deg)}}
`;
    document.head.appendChild(st);
  }
  const ATTRS = [
    { k: 'stamina', label: '体力', icon: 'm-bolt', color: '#30D158', v: 72, min: 0, max: 100, type: 'bar', scope: '每局重置' },
    { k: 'courage', label: '勇气', icon: 'star', color: '#FFD60A', v: 3, min: 0, max: 5, type: 'stars', scope: '同主题跨局保留', level: '胆大心细' },
    { k: 'clue', label: '线索', icon: 'search', color: '#64A8FF', v: 7, min: 0, max: 20, type: 'number', scope: '每局重置' },
  ];
  const CH_BOX = {
    loading: ['', '正在读取角色卡', ''],
    'missing-param': ['info', '链接已失效', '返回'],
    'no-attrs': ['info', '链接已失效', '返回'],
    'signed-out': ['lock', '登录后查看本人角色卡', '微信登录'],
    'no-permission': ['lock', '无权查看角色卡', '重新加载'],
    unavailable: ['info', '暂时无法查看该主题', ''],
    'session-changed': ['lock', '登录状态已变更', '重新加载'],
    upgrade: ['clock', '请更新小程序', ''],
    error: ['info', '角色卡暂时无法读取', '重新加载'],
  };
  P.page({
    id: 'character', title: '我的角色卡', area: '我的', route: '/subpackageMember/character/index',
    states: ['normal', 'running', 'template', 'legacy', 'no-attrs', 'loading', 'missing-param', 'signed-out', 'session-changed', 'no-permission', 'unavailable', 'upgrade', 'error'],
    refs: { 'missing-param': 'D12a-character-missing', 'no-attrs': 'D12a-character-missing' },
    nav: { title: '' },
    render: ({ state }) => {
      const head = '<div class="lt">我的角色卡</div>';
      const box = CH_BOX[state];
      if (box) {
        const [g, t, cta] = box;
        const on = cta === '返回' ? { back: '' } : cta === '微信登录' ? { push: 'login' } : { busy: '', 'busy-then': { state: 'normal' } };
        return `${head}<div class="ch"><div class="ch-empty" role="status">${g ? `<span class="g">${I(g, 24)}</span>` : '<span class="ch-spin"></span>'}<b>${t}</b>${cta ? `<button${A(on)}>${cta}</button>` : ''}</div></div>`;
      }
      const tpl = state === 'template', run = state === 'running';
      const note = tpl ? '以下为角色模板的初始属性，尚未创建角色' : run ? '属性定义已随本局冻结' : state === 'legacy' ? '旧局未保存完整配置，当前展示可能随主题更新' : '属性以当前已保存的记录为准';
      const attr = (a) => { const v = tpl ? a.min : a.v; const pct = Math.round((v - a.min) / (a.max - a.min) * 100);
        return `<div class="ch-sec"><div class="ch-card"><div class="ch-hd"><span class="ch-at"><span style="color:${a.color};display:flex">${I(a.icon, 16)}</span><span class="ch-t">${a.label}</span></span><span class="ch-v">${v}</span></div>${a.type === 'bar' ? `<div class="ch-meter" aria-label="${a.label} ${v}，范围 ${a.min} 到 ${a.max}"><i style="width:${pct}%;background:${a.color}"></i></div>` : ''}${a.type === 'stars' ? `<div class="ch-stars" aria-label="${a.label} ${v} / ${a.max}">${Array.from({ length: a.max }, (_, i) => `<span${i < v ? ` class="on" style="color:${a.color}"` : ''}>${I('star', 16)}</span>`).join('')}</div>` : ''}<div class="ch-meta"><span>${a.scope}</span><span>范围 ${a.min}–${a.max}</span></div>${a.level && !tpl ? `<span class="ch-note">${a.level}</span>` : ''}</div></div>`; };
      const rpg = tpl ? '' : `<div class="ch-sec"><div class="ch-card"><div class="ch-hd"><span class="ch-t">动量</span><span class="ch-v">${run ? 4 : 2} / 6</span></div>
        <div class="ch-sec"><div class="ch-hd"><span>午夜钟声</span><span>${run ? 3 : 1} / 4</span></div><div class="ch-meter"><i style="width:${run ? 75 : 25}%"></i></div></div>
        <div class="ch-sec"><div class="ch-hd"><span class="ch-t">老城区的眼睛</span><span class="ch-tag">侧面</span></div><span class="ch-note">你记得每一条弄堂的近路。</span></div>
        <div class="ch-sec"><div class="ch-hd"><span class="ch-t">欠了船夫一个人情</span><span class="ch-tag">本局特质</span></div><span class="ch-note">在码头相关节点可以免费过关一次。</span></div></div></div>`;
      return `${head}<div class="ch"><div class="ch-card"><div class="ch-hd"><span class="ch-t">${tpl ? '角色模板' : '本人角色卡'}</span><span class="ch-tag">${run ? '本局进行中' : tpl ? '尚未建卡' : '已建立'}</span></div><span class="ch-note">${note}</span></div>
        ${ATTRS.map(attr).join('')}${rpg}
        <div class="ch-sec"><button class="ch-btn" data-busy data-busy-then='{"state":"${state}"}'>刷新角色卡</button></div></div>`;
    },
  });

  /* ============ orient-score · /subpackageMember/orient-score/index ============ */
  P.page({
    id: 'orient-score', title: '本局计分', area: '我的', route: '/subpackageMember/orient-score/index',
    states: ['normal', 'settled', 'choosing', 'pending', 'loading', 'empty', 'missing-param', 'no-permission', 'error', 'board-empty', 'board-error'],
    nav: { title: '' },
    sheets: {
      review: () => { const f = M.osForm || {}; return `<h4>${f.kind === 'DISPUTE' ? '成绩争议' : '计分申诉'}</h4><div class="pad">${f.entry ? '<div class="small muted" style="margin-bottom:10px">申诉这一条计分：' + esc(f.entry) + '</div>' : ''}${f.kind === 'APPEAL' && !f.entry ? '<label class="small muted">漏记任务的节点编号 *</label><input class="member-in" id="m-os-node" inputmode="numeric" maxlength="19" placeholder="例如 3" style="margin:6px 0 12px">' : ''}<label class="small muted">理由 *</label><textarea class="member-ta" id="m-os-r" maxlength="500" placeholder="说明你的理由" data-mcount="m-os-c" style="margin-top:6px"></textarea><div class="member-count" id="m-os-c">0/500</div><div class="member-hint err" id="m-os-h"></div><div style="height:10px"></div><button class="btn primary" data-mact="osSubmit">提交</button></div>`; },
    },
    render: ({ state }) => {
      const head = '<div class="lt">本局计分</div>';
      if (state === 'loading') return head + `<div class="state-box"><span class="member-spin"></span><b>计分加载中</b></div>`;
      if (state === 'missing-param') return head + ui.empty({ icon: 'warn', title: '链接已失效', action: { label: '返回', on: { back: '' } } });
      if (state === 'no-permission') return head + ui.noPermission({ title: '请登录本人账号查看对局', detail: ' ', action: { label: '重新读取', on: { busy: '', 'busy-then': { state: 'normal' } } } });
      if (state === 'empty') return head + ui.empty({ icon: 'flag', title: '没有可查看的本人对局', detail: '完成一局定向后再来看看' });
      if (state === 'error') return head + ui.error({ title: '计分没有加载出来', label: '重新读取' });
      if (state === 'choosing') return `${head}<div class="member-card"><h4>选择要查看的本人对局</h4>${[['外滩夜行 · 进行中', '12月10日 19:32 开始', 's1'], ['外滩夜行 · 已结束', '12月6日 19:30 开始', 's0']].map(([p, t, id]) => `<div class="member-kv" style="align-items:center"><span><b style="display:block">${p}</b><span class="tiny faint" style="font-weight:400">${t}</span></span><button class="btn secondary small" data-state="normal" data-mact="osPick" data-id="${id}">查看此局计分</button></div>`).join('')}</div>`;
      const settled = state === 'settled' || S.osSettled;
      const appeals = (S.osAppeals || []);
      const tl = [['到点打卡', '+20', 20, '第 1 个节点 · 老码头', '19:41'], ['谜题解答', '+30', 50, '第 2 个节点 · 外白渡桥', '20:02'], ['照片任务', '+15', 65, '第 3 个节点 · 邮政大楼', '20:25'], ['超时', '-5', 60, '第 3 个节点 · 超出建议时间', '20:31']];
      return `${head}<div class="member-card"><div class="small muted">本局计分 · ${settled ? '已结束' : '进行中'}</div><div class="member-score">60</div>${[['打卡', 20], ['解谜', 30], ['任务', 15], ['时间', -5]].map(([k, v]) => `<div class="member-kv"><span>${k}</span><span>${v > 0 ? '+' : ''}${v}</span></div>`).join('')}</div>
        ${state === 'pending' ? `<div class="member-card"><p style="color:var(--ink)">上一步还在确认中</p><div class="tiny faint" style="margin-bottom:10px">同步任务</div><div class="row"><button class="btn secondary small" data-busy data-busy-then='{"state":"normal","toast":"已确认：同步完成"}'>查看结果</button><button class="btn secondary small" data-dialog='{"title":"提交历史操作人工核对","msg":"将本局历史待办交给计分审核人员核对。登记不会重放原操作，也不会解除原待办。","ok":"确认提交","then":{"toast":"已登记人工核对"}}'>请人工核对</button><button class="btn secondary small" data-dialog='{"title":"接着同步刚才的任务","msg":"已经算过的分不会重复计。确认结果前，先不能做新的操作。","ok":"继续同步","then":{"state":"normal","toast":"同步完成"}}'>继续同步</button></div></div>` : ''}
        <div class="member-card"><h4>结算结果</h4>${settled ? '<p style="color:var(--ink);margin-bottom:2px">本局已结算 · 60</p><p style="margin-bottom:2px">积分 60 · 探索值 120</p><div class="tiny faint">2026-12-10 21:05</div>' : `<p>本局还没结算</p><div class="gap8"><button class="btn secondary" data-dialog='${esc(JSON.stringify({ title: '同步已通过任务', msg: '将本局已通过任务同步入账，已结算的对局不再入账。', ok: '确认提交', then: { state: 'pending' } }))}'>同步已通过任务</button><div class="tiny faint">还有 1 项任务在审核</div><button class="btn primary" data-dialog='${esc(JSON.stringify({ title: '结算本局成绩', msg: '按本局已记录的成绩结算，积分与探索值以结算结果为准。', ok: '确认提交', then: { mact: 'osSettle' } }))}'>结算本局</button></div>`}</div>
        <div class="member-card"><h4>本场榜单</h4>${state === 'board-error' ? '<p class="small" style="margin:0 0 10px">榜单没加载出来，再点一次试试</p><button class="btn secondary" data-mact="osBoard">再点一次</button>' : state === 'board-empty' ? '<p class="small" style="margin:0">本场暂无成绩</p>' : M.osBoard ? [['1', '参赛玩家', 88, '1:12:04'], ['2', '本人', 60, '1:31:40', 1], ['3', '参赛玩家', 52, '1:40:11']].map(([r, n, s, t, me]) => `<div class="member-kv"${me ? ' style="color:var(--green)"' : ''}><span>${r} · ${n}</span><span>${s} · ${t}</span></div>`).join('') + '<div class="small" style="margin-top:8px">本人名次 2 · 60 · 1:31:40</div>' : '<button class="btn secondary" data-mact="osBoard">看本场榜单</button>'}</div>
        <div class="member-card"><h4>计分时间线</h4>${tl.map(([d, delta, run, why, at], i) => `<div style="padding:10px 0;border-top:.5px solid var(--line)"><div class="between"><b>${d}</b><b class="num" style="color:${delta[0] === '-' ? '#FF6961' : 'var(--green)'}">${delta}</b></div><div class="tiny faint">累计 ${run} · ${why} · ${at}</div>${appeals.includes(i) ? '<span class="tiny" style="color:var(--orange)">申诉处理中</span>' : `<button class="link small" data-mact="osAppeal" data-i="${i}" data-entry="${esc(d + ' ' + delta)}">申诉这一条</button>`}</div>`).join('')}<button class="btn secondary" style="margin-top:8px" data-mact="osAppeal">申诉漏记任务</button></div>
        <div class="member-card"><h4>计分申诉</h4>${appeals.length ? appeals.map(() => '<div class="member-kv"><span>处理中</span><span class="small muted" style="font-weight:400">已提交，等待复核</span></div>').join('') : '<p class="small" style="margin:0">暂无计分申诉</p>'}</div>
        <div class="member-card"><h4>成绩争议</h4><div class="tiny faint">争议提交截止时间：2026-12-13 21:05</div>${S.osDispute ? '<div class="member-kv"><span>处理中</span><span class="small muted" style="font-weight:400">' + esc(S.osDispute) + '</span></div>' : '<p class="small" style="margin:6px 0 10px">暂无成绩争议</p><button class="btn secondary" data-mact="osDispute">提出成绩争议</button>'}</div>
        <div class="pad gap8"><button class="link" data-busy data-busy-then='{"toast":"计分已刷新"}' style="text-align:center">刷新计分</button><button class="link" data-state="choosing" style="text-align:center">选择其他对局</button></div><div style="height:40px"></div>`;
    },
  });
  Object.assign(M.act, {
    osPick: () => P.toast('已切换对局'),
    osSettle: () => { S.osSettled = true; setTimeout(() => { M.confetti(); P.nav.setState('settled'); P.toast('本局已结算 · 积分 +60'); }, 60); },
    osBoard: (el) => M.busy(el, 900, () => { M.osBoard = true; if (M.curState() === 'board-error' || M.curState() === 'board-empty') P.nav.setState('normal'); else M.rerender(); }),
    osAppeal: (el) => { M.osForm = { kind: 'APPEAL', entry: el.dataset.entry || '', i: el.dataset.i }; P.openSheet('review'); },
    osDispute: () => { M.osForm = { kind: 'DISPUTE' }; P.openSheet('review'); },
    osSubmit: () => {
      const r = document.getElementById('m-os-r').value.trim(); const n = document.getElementById('m-os-node');
      const h = document.getElementById('m-os-h');
      if (n && !/^\d+$/.test(n.value.trim())) { h.textContent = '请填写节点编号'; return; }
      if (r.length < 5) { h.textContent = '理由至少 5 个字'; return; }
      P.closeOverlays();
      setTimeout(() => P.openDialog({ title: M.osForm.kind === 'DISPUTE' ? '提交成绩争议' : '提交计分申诉', msg: '提交后进入平台复核，提交成功不代表已采纳。\n' + r, ok: '确认提交', then: { mact: 'osCommit', toast: '已提交，等待复核' } }), 320);
      M.osReason = r;
    },
    osCommit: () => { if (M.osForm.kind === 'DISPUTE') S.osDispute = M.osReason; else S.osAppeals = (S.osAppeals || []).concat([M.osForm.i != null && M.osForm.i !== undefined ? +M.osForm.i : 99]); setTimeout(() => M.rerender(), 40); },
  });

  /* ============ badges · /subpackageP3/pages/badge-wall/index/index ============ */
  P.page({
    id: 'badges', title: '收集册', area: '我的', route: '/subpackageP3/pages/badge-wall/index/index',
    states: ['normal', 'empty', 'loading', 'error', 'partial', 'signed-out'],
    refs: { normal: 'B66-badge-wall-webgl-real', empty: 'B67-badge-wall-empty' },
    nav: { title: '', clear: true, right: [{ icon: 'share', label: '分享', on: { sheet: 'share' } }] },
    sheets: {
      badge: () => { const b = M.curBadge || M.badges[0].items[0]; return `<div class="member-res"><div class="member-medal${b.locked ? ' locked' : ''}" style="animation:member-pop .5s var(--spring)"><div class="m" style="width:120px;height:120px;border-radius:34px"><div class="g" style="background:${b.c};width:80px;height:80px;font-size:34px">${b.g}</div></div></div><b style="margin-top:6px">${esc(b.n)}</b><span class="chip ${b.rar === '稀有' ? 'blue' : b.rar === '史诗' ? 'orange' : b.rar === '限定' ? 'red' : ''}">${b.rar}</span><p>${esc(b.desc)}</p></div><div class="group">${ui.cell({ title: '获得时间', value: b.locked ? '未点亮' : b.t, chev: false })}${ui.cell({ title: b.locked ? '如何点亮' : '获得条件', value: b.cond, chev: false })}</div><div class="pad gap8" style="margin-top:14px">${b.locked ? '<button class="btn primary" data-close data-tab="roam">去点亮</button>' : `<button class="btn primary" data-close data-push="badge-3d"${A({ params: { n: b.n } })}>查看 3D 徽章 ${I('chev', 14)}</button><button class="btn secondary" data-sheet="share">分享徽章</button>`}</div>`; },
    },
    render: ({ state }) => {
      const head = `<div class="lt">收集册</div>${ui.seg(['勋章', '邮票', '藏品'], 0, 'alb')}`;
      if (state === 'signed-out') return head + ui.error({ icon: 'person', title: '登录后查看我的勋章', detail: ' ', label: '登录', on: { push: 'login' } });
      const medal = (() => {
        if (state === 'loading') return `<div style="height:16px"></div>${ui.skeleton('list')}<div class="tiny faint" style="text-align:center">正在加载勋章</div>`;
        if (state === 'error') return ui.error({ title: '勋章数据没有到达' });
        if (state === 'partial') return ui.error({ title: '部分勋章数据未到达，当前结果不完整' });
        if (state === 'empty') return `<div style="height:10px"></div>${M.ring(0, 0)}${ui.empty({ icon: 'star', title: '还没有点亮勋章', detail: '完成第一次打卡就能点亮「开始在场」', action: { label: '去探索', on: { tab: 'roam' } } })}`;
        const all = M.badges.flatMap((g) => g.items); const n = all.filter((b) => !b.locked).length;
        let idx = 0;
        return `${M.ring(n, all.length)}${M.badges.map((g) => `<div class="member-gtitle">${g.group}</div><div class="member-bgrid">${g.items.map((b) => `<div class="member-medal${b.locked ? ' locked' : ''}" data-mact="badge" data-n="${esc(b.n)}" style="animation-delay:${(idx++) * 40}ms"><div class="m"><div class="g" translate="no" data-no-tr style="background:${b.c}">${b.locked ? I('lock', 22) : b.g}</div></div><b>${esc(b.n)}</b><span>${b.locked ? esc(b.cond) : esc(b.t)}</span></div>`).join('')}</div>`).join('')}<div style="height:40px"></div>`;
      })();
      return `${head}${ui.pane('alb', 0, medal)}${ui.pane('alb', 1, `<div style="height:16px"></div><div class="member-card" data-push="city-stamp" style="cursor:pointer"><h4>城市邮票 · 6 枚</h4><p>上海 4 · 杭州 1 · 苏州 1</p><button class="btn secondary small">打开邮票册 ${I('chev', 12)}</button></div>`)}${ui.pane('alb', 2, `<div style="height:16px"></div><div class="member-card" data-push="roam-passport" style="cursor:pointer"><h4>藏品 · 3 件</h4><p>旧码头铜钥匙 · 胶片盒 · 夜行灯</p><button class="btn secondary small">查看藏品 ${I('chev', 12)}</button></div>`)}`;
    },
  });
  M.act.badge = (el) => { M.curBadge = M.badges.flatMap((g) => g.items).find((b) => b.n === el.dataset.n); P.openSheet('badge'); };

  /* ============ badge-3d · /subpackageP3/pages/badge-3d/index ============ */
  P.page({
    id: 'badge-3d', title: '徽章', area: '我的', route: '/subpackageP3/pages/badge-3d/index',
    states: ['normal', 'loading', 'fallback', 'missing-param'],
    nav: { title: '徽章', right: [{ icon: 'share', label: '分享', on: { sheet: 'share' } }] },
    render: ({ state, params }) => {
      if (state === 'missing-param') return ui.empty({ icon: 'warn', title: '链接已失效', action: { label: '返回', on: { back: '' } } });
      const b = M.badges.flatMap((g) => g.items).find((x) => x.n === params.n) || M.badges[0].items[2];
      const status = state === 'loading' ? '正在准备 3D 徽章…' : state === 'fallback' ? '静态预览' : '拖动可以转动徽章';
      return `<div class="member-3d${state === 'fallback' ? ' fallback' : ''}" data-b3d>${state === 'loading' ? '<span class="member-spin"></span>' : `<div class="coin"><div class="face" translate="no" data-no-tr>${b.g}</div><div class="face back">${esc(b.n)}<br>${esc(b.t || '')}</div></div>`}</div>
        <div style="text-align:center"><b style="font:700 24px var(--sysd)">${esc(b.n)}</b><div class="small muted" style="margin-top:4px">${esc(b.rar)} · ${esc(b.t || '未点亮')}</div><div class="tiny faint" style="margin-top:14px">${status}</div></div>
        <div class="pad row" style="margin-top:26px"><button class="btn secondary" data-mact="b3dFlip">翻面</button><button class="btn primary" data-sheet="share">分享</button></div>`;
    },
    bind: (root, { state }) => {
      const st = root.querySelector('[data-b3d]'); const coin = st && st.querySelector('.coin'); if (!coin) return;
      if (state === 'loading') return;
      let ry = 0, drag = null;
      M.b3d = { flip: () => { st.classList.add('drag'); ry += 180; coin.style.transition = 'transform .7s var(--spring)'; coin.style.transform = `rotateY(${ry}deg)`; } };
      st.addEventListener('pointerdown', (e) => { drag = e.clientX; st.classList.add('drag'); coin.style.transition = 'none'; st.setPointerCapture(e.pointerId); });
      st.addEventListener('pointermove', (e) => { if (drag == null) return; ry += (e.clientX - drag) * 0.8; drag = e.clientX; coin.style.transform = `rotateY(${ry}deg)`; });
      const end = () => { drag = null; };
      st.addEventListener('pointerup', end); st.addEventListener('pointercancel', end);
    },
  });
  M.act.b3dFlip = () => { if (M.b3d) M.b3d.flip(); };

  /* ============ growth · /subpackageP3/pages/growthcenter/index/index ============ */
  P.page({
    id: 'growth', title: '成长中心', area: '我的', route: '/subpackageP3/pages/growthcenter/index/index',
    states: ['normal', 'celebrate', 'loading', 'empty', 'error', 'signed-out', 'no-permission'],
    refs: { normal: 'B68-growth-normal', celebrate: 'B68-growth-normal' },
    nav: { title: '' },
    sheets: { stat: () => `<h4>${esc(M.statName || '探索值')}</h4><div class="pad"><p class="muted" style="margin-top:0">${esc({ 探索值: '完成打卡、任务和主题都会获得探索值，用于升级。', 徽章: '在城市里完成特定挑战会点亮徽章。', 完成路线: '完整走完一条主题路线即计入。', 探索距离: '漫游与主题中记录的步行距离。' }[M.statName] || '')}</p><button class="btn primary" data-close ${M.statName === '徽章' ? 'data-push="badges"' : ''}>${M.statName === '徽章' ? '查看徽章' : '知道了'}</button></div>` },
    render: ({ state }) => {
      const head = '<div class="lt">成长中心</div>';
      if (state === 'signed-out') return head + ui.signedOut({ title: '登录后查看成长记录', detail: ' ' });
      if (state === 'no-permission') return head + ui.noPermission({ title: '当前身份不能查看成长记录', detail: ' ', action: { label: '刷新', on: { busy: '', 'busy-then': { state: 'normal' } } } });
      const empty = state === 'empty';
      const sum = `<div class="member-sum"><img src="${S.profile.avatar}" alt=""><b style="font:700 17px var(--sysd)">${esc(S.profile.name)}</b><span class="pts">${state === 'loading' ? '<span class="sk" style="display:inline-block;width:80px;height:30px"></span>' : empty ? 0 : 450}<small>积分</small></span></div>
        <div class="group">${ui.cell({ title: empty ? '总积分榜' : '总积分榜 · 第 2 名', value: '查看榜单', on: { push: 'leaderboard' } })}</div>`;
      const stats = [['探索值', '1,280', ''], ['徽章', '6', '枚'], ['完成路线', '3', '条'], ['探索距离', '42.6', 'km']];
      const foot = state === 'loading' ? `<div class="group">${stats.map(() => '<div style="display:flex;padding:16px"><div class="sk" style="height:16px;width:30%"></div><div class="sk" style="height:16px;width:20%;margin-left:auto"></div></div>').join('')}</div>`
        : `<div class="group">${stats.map(([k, v, u]) => `<div class="cell" data-mact="gstat" data-k="${k}"><div class="tx"><b>${k}</b></div><span style="font:700 20px var(--sysd)" class="num">${state === 'error' ? '—' : v}</span><span class="tiny faint" style="width:18px">${u}</span></div>`).join('')}</div>`;
      const badges = state === 'loading' ? '<div class="pad"><div class="sk" style="height:70px"></div></div>' : state === 'error' ? `<div class="member-card" style="text-align:center"><p>成长数据没有加载出来</p><button class="btn secondary small" data-busy data-busy-then='{"state":"normal"}'>重试</button></div>`
        : empty ? `<div class="member-card" style="text-align:center"><span style="color:var(--ink3)">${I('star', 32)}</span><p>还没有点亮任何徽章</p><button class="btn primary" data-tab="roam">去探索</button></div>`
        : `<div class="group">${M.badges[0].items.filter((b) => !b.locked).map((b) => `<div class="cell" data-mact="badge" data-n="${esc(b.n)}"><span class="ic" style="background:${b.c};color:#1a1a1a;font-weight:800;width:40px;height:40px;border-radius:12px">${b.g}</span><div class="tx"><b>${esc(b.n)}</b><span>${esc(b.t)}</span></div>${I('chev', 14).replace('<svg', '<svg class="chev"')}</div>`).join('')}${ui.cell({ title: '查看全部徽章', on: { push: 'badges' } })}</div>`;
      return `${head}${sum}${empty ? '' : `<div class="sec"><h3>我的足迹</h3><span class="small muted">Lv.6 城市探索者</span></div>${foot}`}<div class="sec"><h3>我的徽章</h3><span class="small muted">${empty ? 0 : 3}</span></div>${badges}
        ${state === 'celebrate' ? `<div class="banner info member-celebrate-card" style="margin-top:16px">${I('sparkle', 16)}新徽章「夜行者」已点亮！</div>` : ''}<div style="height:40px"></div>`;
    },
    bind: (root, { state }) => { if (state === 'celebrate') setTimeout(() => M.confetti(), 300); },
  });
  M.act.gstat = (el) => { M.statName = el.dataset.k; P.openSheet('stat'); };
  // growth badge rows open the same detail sheet as the badge wall
  P.pages.growth.sheets.badge = P.pages.badges.sheets.badge;

  /* ============ leaderboard · /subpackageP3/pages/growthcenter/leaderboard/index ============ */
  P.page({
    id: 'leaderboard', title: '完整排行榜', area: '我的', route: '/subpackageP3/pages/growthcenter/leaderboard/index',
    states: ['normal', 'total', 'loading', 'empty', 'error', 'error-net', 'error-incomplete', 'no-permission'],
    refs: { normal: 'B71-leaderboard-week', total: 'B72-leaderboard-all', empty: 'B74-leaderboard-empty', error: 'B75-leaderboard-error' },
    nav: { title: '' },
    render: ({ state }) => {
      const total = state === 'total';
      const head = `<div class="lt">完整排行榜</div><div class="row" style="margin:0 16px"><div class="seg" style="margin:0;flex:0 0 140px" data-seg><span class="thumb"></span><button class="${total ? '' : 'sel'}" data-state="normal">周榜</button><button class="${total ? 'sel' : ''}" data-state="total">总榜</button></div><span style="flex:1"></span><div class="chips" style="padding:0"><button class="${M.lbExp ? '' : 'sel'}" data-mact="lbMetric" data-v="0">积分榜</button><button class="${M.lbExp ? 'sel' : ''}" data-mact="lbMetric" data-v="1">成长榜</button></div></div>`;
      if (state === 'loading') return head + `<div class="pad" style="margin-top:20px"><div class="sk" style="height:150px"></div></div>${ui.skeleton('list')}`;
      if (state === 'empty') return head + ui.empty({ icon: 'm-trophy', title: '这张榜还没有人上榜', detail: '完成一次城市探索即可累计' + (M.lbExp ? 'EXP' : '积分'), action: { label: '去探索', on: { tab: 'roam' } } });
      if (state === 'error') return head + ui.error({ title: '排行榜加载失败', detail: ' ', label: '重新加载' });
      if (state === 'error-net') return head + ui.error({ title: '排行榜加载失败', detail: '网络异常，请检查连接后重试', label: '重新加载' });
      if (state === 'error-incomplete') return head + ui.error({ title: '排行榜加载失败', detail: '排行榜加载没有完成，请重试', label: '重新加载' });
      if (state === 'no-permission') return head + ui.noPermission({ title: '当前内容无法查看', detail: ' ', action: { label: '返回', on: { back: '' } } });
      const B = M.board[total ? 'total' : 'week']; const unit = M.lbExp ? 'EXP' : '积分';
      const rows = B.point.map((r) => [r[0], r[1], r[2], M.lbExp ? Math.round(r[3] * 1.7) : r[3]]);
      const fmt = (n) => n.toLocaleString('en-US');
      const pod = [rows[1], rows[0], rows[2]].map((r, i) => { const rk = [2, 1, 3][i]; const sz = rk === 1 ? 74 : 58; return `<div class="p" data-push="user-profile"${A({ params: { id: 'u' + (rk + 2) } })}>${rk === 1 ? `<span style="color:#E8C55A">${I('star', 18)}</span>` : ''}<div class="av" style="width:${sz}px;height:${sz}px;background:${r[2]}">${r[1]}<i>${rk}</i></div><b>${esc(r[0])}</b><span>${fmt(r[3])} ${unit}</span></div>`; }).join('');
      return `${head}<div class="member-podium">${pod}</div>${rows.slice(3).map((r, i) => `<div class="member-rank" style="animation-delay:${i * 50}ms" data-push="user-profile"${A({ params: { id: 'u5' } })}><span class="no">${i + 4}</span><span class="av" style="background:${r[2]}">${r[1]}</span><span class="nm">${esc(r[0])}</span><span class="sc">${fmt(r[3])} ${unit}</span></div>`).join('')}
        <div class="member-rank me" data-push="growth"><span class="no">${B.me[0]}</span><span class="av" style="background:#E8A23A">我</span><span class="nm">我 <span class="chip orange" style="margin-left:4px">我</span></span><span class="sc" style="color:#FFB340">${fmt(M.lbExp ? Math.round(B.me[1] * 1.7) : B.me[1])} ${unit}</span></div><div style="height:30px"></div>`;
    },
  });
  M.act.lbMetric = (el) => { M.lbExp = el.dataset.v === '1'; M.rerender(); };

  /* ============ video-bounty · /subpackageA/pages/video-bounty/index ============ */
  /* MP: subpackageA/pages/video-bounty — 标题「视频悬赏」;活动链接(campaignKey + topicId)才出现:平台胶囊 + 投稿卡(视频页链接 / 原视频分组 / 提交投稿);
     然后胶囊「我的投稿 / 播放与应计」+ 列表(骨架 / 读取失败·重试 / 空态插画 / 分组行)。未登录 = cy-access-gate「登录后查看」。 */
  if (!document.getElementById('vb-css')) {
    const st = document.createElement('style'); st.id = 'vb-css';
    st.textContent = `
.screen[data-page="video-bounty"]{background:#000}.screen[data-page="video-bounty"]>.amb{display:none}
.vb{display:flex;flex-direction:column;gap:12px;padding:0 16px 32px;color:#F8F8F8}
.vb-tabs{display:flex;gap:8px;padding:7px 0;overflow-x:auto;scrollbar-width:none}
.vb-tab{flex:none;padding:7px 14px;border-radius:999px;border:0;background:#1C1C1E;color:#F8F8F8;font:400 12px var(--sys);cursor:pointer;white-space:nowrap}
.vb-tab.on{background:#F8F8F8;color:#0A0A0A;font-weight:500}
.vb-form{display:flex;flex-direction:column;gap:12px;padding:16px;background:#0A0A0B;border:.5px solid rgba(255,255,255,.08);border-radius:16px}
.vb-input{min-height:44px;padding:0 12px;border-radius:12px;background:#1C1C1E;border:.5px solid transparent;font:400 14px var(--sys);color:#F8F8F8;outline:none}
.vb-input::placeholder{color:#9E9E9E}
.vb-ferr{font:400 11px var(--sys);color:#E5484D}
.vb-ierr{display:flex;align-items:center;gap:12px;min-height:44px;padding:8px 12px;box-sizing:border-box;border-radius:12px;background:rgba(76,134,255,.14);font:600 14px var(--sys)}
.vb-ierr span{color:#6C9BFF;display:flex}
.vb-btn{height:44px;border-radius:999px;border:0;background:#fff;color:#0A0A0A;font:600 16px var(--sys);cursor:pointer}
.vb-btn.busy{opacity:.6}
.vb-group{background:#0A0A0B;border:.5px solid rgba(255,255,255,.08);border-radius:16px;overflow:hidden}
.vb-row{display:flex;align-items:flex-start;gap:12px;min-height:44px;box-sizing:border-box;padding:12px 16px;border-bottom:.5px solid rgba(255,255,255,.08)}
.vb-row:last-child{border-bottom:0}
.vb-main{flex:1;min-width:0;display:flex;flex-direction:column;gap:2px}
.vb-main b{font:600 14px var(--sys)}
.vb-sub{font:400 11px var(--sys);color:#C7C7C7}
.vb-url{overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.vb-acts{flex:none;display:flex;flex-direction:column;align-items:flex-end}
.vb-act{min-height:44px;line-height:44px;padding:0 8px;border:0;background:none;font:400 14px var(--sys);color:#F8F8F8;cursor:pointer}
.vb-act.danger{color:#E5484D}
.vb-state{display:flex;flex-direction:column;align-items:center;justify-content:center;padding:24px 16px;text-align:center}
.vb-state b{font:600 14px var(--sys);color:#F8F8F8}
.vb-state button{margin-top:12px;padding:0 24px;height:44px;border-radius:999px;border:0;background:#fff;color:#0A0A0A;font:600 12px var(--sys);cursor:pointer}
.vb-art{position:relative;width:180px;height:173px;margin-bottom:12px}
.vb-art img{position:absolute}.vb-art .bg{left:0;top:0;width:100%;height:100%}.vb-art .fg{left:21.17%;top:14%;width:57.8%;height:72%}
.vb-gate{display:flex;flex-direction:column;align-items:center;justify-content:center;min-height:560px;padding:0 16px;text-align:center}
.vb-gate .g{width:120px;height:90px;display:flex;align-items:center;justify-content:center;color:#A8A8A8;margin-bottom:12px}
.vb-gate b{font:600 18px var(--sys)}
.vb-gate button{margin-top:12px;padding:0 16px;height:44px;border-radius:999px;border:0;background:#fff;color:#0A0A0A;font:600 12px var(--sys);cursor:pointer}
`;
    document.head.appendChild(st);
  }
  const PLATFORMS = [['tiktok', 'TikTok'], ['reels', 'Instagram Reels'], ['youtube', 'YouTube']];
  const SUBS0 = [
    { id: 'v1', p: 'TikTok', st: '已通过', url: 'https://www.tiktok.com/@cy/video/7312', win: '统计至 2026.12.31' },
    { id: 'v2', p: 'YouTube', st: '未通过', url: 'https://youtube.com/shorts/aB3k', note: '视频未出现主题打卡点', appeal: true, cancel: true },
    { id: 'v3', p: 'Instagram Reels', st: '审核中', url: 'https://instagram.com/reel/Cx9', cancel: true },
  ];
  const ACC0 = [['¥96.00', '12040', '12040'], ['¥18.40', '2300', '5120']];
  const VB = { tab: 0, platform: '', url: '', group: '' };
  const vbArt = (t) => `<div class="vb-state" style="padding:32px 0"><div class="vb-art"><img class="bg" src="assets/xcx/empty_state_bg.svg" alt=""><img class="fg" src="assets/xcx/empty_state_figure.svg" alt=""></div><b>${t}</b></div>`;
  P.page({
    id: 'video-bounty', title: '视频悬赏', area: '我的', route: '/subpackageA/pages/video-bounty/index',
    states: ['normal', 'missing-param', 'campaign', 'no-platform', 'no-url', 'submitting', 'submit-error', 'loading', 'empty', 'error', 'signed-out', 'appeal'],
    refs: { 'missing-param': 'F300-video-bounty-missing-param', error: 'F300-video-bounty-missing-param' },
    nav: { title: '' },
    render: ({ state }) => {
      if (state === 'signed-out') return `<div class="vb-gate" role="alert"><span class="g">${I('lock', 32)}</span><b>登录后查看</b><button data-push="login">登录</button></div>`;
      const head = '<div class="lt">视频悬赏</div>';
      if (!S.bounty.vbSubs) S.bounty.vbSubs = SUBS0.map((s) => Object.assign({}, s));
      const campaign = ['campaign', 'no-platform', 'no-url', 'submitting', 'submit-error'].includes(state);
      const form = campaign ? `<div class="vb-tabs" role="tablist">${PLATFORMS.map(([k, l]) => `<button class="vb-tab${VB.platform === k ? ' on' : ''}" role="tab" aria-selected="${VB.platform === k}" data-mact="vbPlat" data-v="${k}">${l}</button>`).join('')}</div>
        ${state === 'no-platform' ? '<div class="vb-ferr" role="alert">请选择平台</div>' : ''}
        <div class="vb-form"><input class="vb-input" id="m-vb-url" placeholder="视频页链接" maxlength="512" data-minput="vbUrl" value="${esc(VB.url)}">${state === 'no-url' ? '<div class="vb-ferr" role="alert">请填写视频链接</div>' : ''}
          <input class="vb-input" id="m-vb-g" placeholder="原视频分组（选填）" maxlength="64" data-minput="vbGroup" value="${esc(VB.group)}">
          ${state === 'submit-error' ? `<div class="vb-ierr" role="alert"><span>${I('info', 18)}</span>链接与所选平台不一致</div>` : ''}
          <button class="vb-btn${state === 'submitting' ? ' busy' : ''}" data-mact="vbSubmit"${state === 'submitting' ? ' disabled' : ''}>提交投稿</button></div>` : '';
      const tabs = `<div class="vb-tabs" role="tablist">${['我的投稿', '播放与应计'].map((l, i) => `<button class="vb-tab${VB.tab === i ? ' on' : ''}" role="tab" aria-selected="${VB.tab === i}" data-mact="vbTab" data-i="${i}">${l}</button>`).join('')}</div>`;
      const failed = state === 'error' || state === 'missing-param';
      let list;
      if (state === 'loading') list = `<div class="gap12">${'<div class="row" style="gap:12px"><div class="sk" style="width:56px;height:56px;border-radius:12px"></div><div class="gap8" style="flex:1"><div class="sk" style="height:14px;width:70%"></div><div class="sk" style="height:11px;width:45%"></div></div></div>'.repeat(2)}</div>`;
      else if (failed) list = `<div class="vb-state" role="alert"><b>读取失败</b><button data-busy data-busy-then='{"state":"normal"}'>重试</button></div>`;
      else if (VB.tab === 0) list = state === 'empty' || !S.bounty.vbSubs.length ? vbArt('还没有投稿') : `<div class="vb-group">${S.bounty.vbSubs.map((s) => `<div class="vb-row"><div class="vb-main"><b>${esc(s.p)} · ${esc(s.st)}</b>${s.url ? `<span class="vb-sub vb-url">${esc(s.url)}</span>` : ''}${s.win ? `<span class="vb-sub">${esc(s.win)}</span>` : ''}${s.note ? `<span class="vb-sub">${esc(s.note)}</span>` : ''}</div><div class="vb-acts">${s.appeal ? `<button class="vb-act" data-mact="vbAppealOpen" data-id="${esc(s.id)}">申诉</button>` : ''}${s.cancel ? `<button class="vb-act danger"${A({ dialog: { title: '取消投稿', msg: '取消后这条投稿不再参与悬赏', danger: true, ok: '取消投稿', cancel: '保留', then: { mact: 'vbCancel', id: s.id } } })}>取消投稿</button>` : ''}</div></div>`).join('')}</div>`;
      else list = state === 'empty' ? vbArt('还没有应计记录') : `<div class="vb-group">${ACC0.map(([a, v, g]) => `<div class="vb-row"><div class="vb-main"><b>${a}</b><span class="vb-sub">有效播放 ${v} · 同组合计 ${g}</span></div><span class="vb-sub">已记录（未开放兑付）</span></div>`).join('')}</div>`;
      return `${head}<div class="vb">${form}${tabs}${list}</div>`;
    },
    sheets: {
      vbAppeal: () => `<h4>申诉</h4><div class="pad"><textarea class="member-ta" id="m-vb-appeal" maxlength="200" placeholder="说明理由" aria-label="说明理由"></textarea><div class="member-hint err" id="m-vb-appeal-h" hidden>请填写申诉说明</div><div style="height:12px"></div><button class="btn primary" data-mact="vbAppealSend">提交</button></div>`,
    },
    bind: (root, { state }) => {
      if (state === 'submitting') setTimeout(() => { if (root.isConnected) { S.bounty.vbSubs.unshift({ id: 'v' + Date.now(), p: (PLATFORMS.find((p) => p[0] === VB.platform) || PLATFORMS[0])[1], st: '已提交', url: VB.url, cancel: true, appeal: false }); VB.platform = ''; VB.url = ''; VB.group = ''; VB.tab = 0; P.nav.setState('campaign'); P.toast('已提交'); } }, 1100);
      if (state === 'appeal') setTimeout(() => { if (root.isConnected) { S.bounty.appealId = (S.bounty.vbSubs.find((s) => s.appeal) || {}).id; P.openSheet('vbAppeal'); } }, 400);
    },
  });
  M.inp.vbUrl = (el) => { VB.url = el.value; };
  M.inp.vbGroup = (el) => { VB.group = el.value; };
  Object.assign(M.act, {
    vbTab: (el) => { VB.tab = +el.dataset.i; M.rerender(); },
    vbPlat: (el) => { VB.platform = el.dataset.v; const s = M.curState(); M.rerender(s === 'no-platform' ? 'campaign' : s); },
    vbSubmit: () => { if (!VB.platform) return P.nav.setState('no-platform'); if (!VB.url.trim()) return P.nav.setState('no-url'); P.nav.setState('submitting'); },
    vbCancel: (el) => { const s = S.bounty.vbSubs.find((x) => x.id === el.dataset.id); if (s) { s.st = '已取消'; s.cancel = false; s.appeal = false; } P.closeOverlays(); P.toast('已取消'); setTimeout(() => M.rerender(), 40); },
    vbAppealOpen: (el) => { S.bounty.appealId = el.dataset.id; P.openSheet('vbAppeal'); },
    vbAppealSend: () => {
      const ta = document.getElementById('m-vb-appeal');
      const h = document.getElementById('m-vb-appeal-h');
      if (!ta || !ta.value.trim()) { if (h) h.hidden = false; return; }
      const s = (S.bounty.vbSubs || []).find((x) => x.id === S.bounty.appealId);
      P.closeOverlays();
      if (s) { s.st = '申诉中'; s.appeal = false; s.note = ''; }
      P.toast('已提交申诉');
      setTimeout(() => M.rerender(), 40);
    },
  });
})(window.Proto);
