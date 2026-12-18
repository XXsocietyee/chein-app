/* clubs-b · 活动导演台.
   The mini-program has no separate director page. The console is the block inside
   pages/club/topic-detail (from 「导演台」, plus the 复盘 whole-page state, the
   director loading / error / empty states, and the cy-club-director-* sheets).
   Copy, order, and controls follow that block. Scoped .cdirect-* rules only. */
(function (P) {
  'use strict';
  const B = P.clubsB;
  const { ui } = P;
  const esc = P.esc;
  const I = P.icon;

  if (!document.getElementById('cdirect-style')) {
    const st = document.createElement('style');
    st.id = 'cdirect-style';
    st.textContent = `
.cdirect-note{margin:0 16px 8px;font-size:12px;line-height:1.5;color:var(--ink3)}
.cdirect-cap{display:block;margin:10px 16px 0;text-align:center;font-size:12px;line-height:1.5;color:var(--ink3)}
.cdirect-cap.warn{color:#FFB340}
.cdirect-block{margin:8px 16px 0}
.cdirect-title{display:block;margin:0 0 10px;font:700 22px/1.25 var(--sysd)}
.cdirect-h{display:block;margin:14px 0 4px;font:700 17px/1.35 var(--sysd)}
.cdirect-sub{display:block;margin:0 0 8px;font-size:12px;color:var(--ink3)}
.cdirect-head{display:flex;align-items:center;justify-content:space-between;gap:8px;margin:18px 16px 8px}
.cdirect-head .cdirect-title{margin:0;font-size:20px}
.cdirect-rows{background:var(--elev);border-radius:16px;overflow:hidden}
.cdirect-rows.raised{background:var(--raised)}
.cdirect-row{display:flex;align-items:center;gap:12px;padding:13px 16px;position:relative;color:inherit;background:none;border:0;width:100%;text-align:left;font:inherit}
.cdirect-row+.cdirect-row{box-shadow:inset 0 .5px 0 var(--line)}
.cdirect-row .tx{flex:1;min-width:0}
.cdirect-row .tx b{display:block;font:500 15px/1.35 var(--sys)}
.cdirect-row .tx span{display:block;margin-top:2px;font-size:12px;line-height:1.4;color:var(--ink3)}
.cdirect-row .v{flex:0 0 auto;font:500 15px/1.3 var(--sys);font-variant-numeric:tabular-nums;color:var(--ink)}
.cdirect-row .v.success{color:var(--green)}.cdirect-row .v.warning{color:#FFB340}.cdirect-row .v.muted{color:var(--ink3)}
.cdirect-row.is-disabled{opacity:.5}
button.cdirect-row{cursor:pointer}button.cdirect-row:active{background:rgba(255,255,255,.06)}
.cdirect-export{min-height:32px;padding:0 12px;border:0;border-radius:100px;background:var(--raised);color:var(--link);font:600 13px var(--sys);cursor:pointer}
.cdirect-export.is-disabled,.cdirect-pill.is-disabled,.cdirect-act.is-disabled{opacity:.45;pointer-events:none}
.cdirect-tools{display:flex;flex-wrap:wrap;gap:8px;margin:0 16px 12px}
.cdirect-ops{display:flex;align-items:center;justify-content:space-between;gap:12px;margin:4px 16px 12px;padding:12px 14px;border-radius:14px;background:var(--elev)}
.cdirect-ops span{display:block;font-size:13px;color:var(--ink2)}
.cdirect-ops b{display:block;margin-top:2px;font:500 15px/1.35 var(--sys);font-variant-numeric:tabular-nums}
.cdirect-unknown{margin:4px 16px 12px;padding:12px 14px;border-radius:14px;background:rgba(255,159,10,.16)}
.cdirect-unknown b{display:block;font:700 15px/1.35 var(--sys);color:#FFB340}
.cdirect-unknown span{display:block;margin-top:4px;font-size:12px;line-height:1.5;color:var(--ink2)}
.cdirect-unknown .row{display:flex;gap:8px;margin-top:10px}
.cdirect-act{min-height:32px;padding:0 12px;border:0;border-radius:100px;background:var(--raised);color:var(--ink);font:600 13px var(--sys);cursor:pointer}
.cdirect-metrics{display:flex;gap:8px;margin:0 0 8px}
.cdirect-metrics div{flex:1;min-width:0;padding:14px 12px;border-radius:14px;background:var(--strong)}
.cdirect-metrics b{display:block;font:700 26px/1.1 var(--sysd);font-variant-numeric:tabular-nums}
.cdirect-metrics i{font-style:normal;margin-left:2px;font:400 12px var(--sys);color:var(--ink2)}
.cdirect-metrics span{display:block;margin-top:4px;font-size:12px;color:var(--ink2)}
.cdirect-k{display:block;margin:16px 0 8px;font:600 12px var(--sys);color:var(--ink3)}
.cdirect-k i{color:var(--red);font-style:normal;margin-left:2px}
.cdirect-chips{display:flex;flex-wrap:wrap;gap:8px}
.cdirect-chip{padding:8px 14px;border:0;border-radius:100px;background:var(--strong);color:var(--ink);font:400 15px var(--sys);cursor:pointer}
.cdirect-chip.is-on{background:#F8F8F8;color:#0A0A0A;font-weight:600}
.cdirect-pill{display:flex;align-items:center;justify-content:center;width:100%;margin-top:16px;min-height:52px;padding:0 16px;border:0;border-radius:100px;background:#F8F8F8;color:#0A0A0A;font:600 17px var(--sys);cursor:pointer}
.cdirect-field{display:flex;flex-direction:column;gap:8px;margin-top:12px}
.cdirect-field label,.cdirect-lab{font:500 13px var(--sys);color:var(--ink2)}
.cdirect-field i{color:var(--red);font-style:normal}
.cdirect-ta,.cdirect-picker{box-sizing:border-box;width:100%;border:0;border-radius:12px;background:var(--raised);color:var(--ink);font:15px/1.5 var(--sys)}
.cdirect-ta{min-height:88px;padding:12px 14px;resize:none}
.cdirect-picker{min-height:48px;padding:0 14px;text-align:left;cursor:pointer}
.cdirect-count{display:block;text-align:right;font-size:12px;color:var(--ink3);font-variant-numeric:tabular-nums}
.cdirect-to{display:flex;align-items:baseline;gap:8px}
.cdirect-to span{font-size:15px;color:var(--ink2)}
.cdirect-to b{font:800 28px/1 var(--sysd);font-variant-numeric:tabular-nums}
.cdirect-strip{display:flex;gap:14px;overflow-x:auto;padding:10px 2px 4px;scrollbar-width:none}
.cdirect-strip::-webkit-scrollbar{display:none}
.cdirect-person{flex:0 0 auto;width:64px;display:flex;flex-direction:column;align-items:center;gap:4px;border:0;background:none;color:inherit;cursor:pointer;padding:0}
.cdirect-av{position:relative;width:56px;height:56px;border-radius:50%;display:grid;place-items:center;background:var(--elev);font:700 18px var(--sysd)}
.cdirect-person.is-on .cdirect-av{box-shadow:0 0 0 2px var(--bg),0 0 0 4px #F8F8F8}
.cdirect-tick{position:absolute;right:-2px;bottom:-2px;width:18px;height:18px;border-radius:50%;background:#F8F8F8;color:#0A0A0A}
.cdirect-tick::after{content:"";position:absolute;left:6px;top:3px;width:4px;height:8px;border:solid #0A0A0A;border-width:0 2px 2px 0;transform:rotate(45deg)}
.cdirect-person em{max-width:64px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;font:600 12px var(--sys);font-style:normal}
.cdirect-person small{font-size:11px;color:var(--ink3)}
.cdirect-bcast{display:flex;align-items:center;gap:8px;margin:8px 16px 0;padding:14px 16px;border-radius:14px;background:none;border:0;border-top:.5px solid var(--line);color:inherit;width:calc(100% - 32px);text-align:left;cursor:pointer}
.cdirect-bcast b{flex:1;font:600 15px var(--sys)}
.cdirect-bcast span{display:block;font-size:12px;color:var(--ink3);font-weight:400}
.cdirect-bcast.is-disabled{opacity:.45;pointer-events:none}
.cdirect-foot{position:sticky;bottom:0;z-index:15;margin-top:12px;padding:8px 16px 28px;background:linear-gradient(rgba(0,0,0,0),var(--bg) 28%);border-top:.5px solid var(--line)}
.cdirect-rules{display:flex;align-items:center;justify-content:center;gap:4px;width:100%;min-height:36px;border:0;background:none;color:var(--ink3);font:400 13px var(--sys);cursor:pointer}
.cdirect-fail{margin:4px 0 0;text-align:center;font-size:12px;line-height:1.4;color:var(--red)}
.cdirect-foot .btn{margin-top:8px}
.cdirect-acts{display:flex;gap:8px;margin-top:14px}
.cdirect-acts .cdirect-pill,.cdirect-acts .cdirect-ghost{flex:1;width:auto;margin-top:0}
.cdirect-ghost{flex:1;min-height:52px;border:0;border-radius:100px;background:var(--raised);color:var(--ink);font:600 17px var(--sys);cursor:pointer}
.dialog .cdirect-ta{margin-top:8px;background:rgba(255,255,255,.08)}
.dialog .cdirect-err{margin:6px 0 0;font-size:12px;color:#FF6961;text-align:left}
`;
    document.head.appendChild(st);
  }

  P.stateNames = P.stateNames || {};
  if (!P.stateNames.running) P.stateNames.running = '进行中';
  if (!P.stateNames.preparing) P.stateNames.preparing = '准备中';
  if (!P.stateNames.network) P.stateNames.network = '网络失败';
  if (!P.stateNames.unknown) P.stateNames.unknown = '结果待确认';

  const ALIAS = {
    live: 'running', normal: 'running', selfrun: 'running', paused: 'running',
    'not-started': 'preparing', offline: 'network', 'no-permission': 'error',
  };

  const ROLES = [
    { id: 'SCOUT', label: '侦探' },
    { id: 'KEEPER', label: '记录员' },
    { id: 'GUIDE', label: '向导' },
    { id: 'PHOTO', label: '摄影师' },
  ];
  const roleLabel = (id) => (ROLES.find((r) => r.id === id) || {}).label || '';

  /* Fixture matches a 经典定向 session (外滩夜行). Generic-play cards stay hidden. */
  const PEOPLE = [
    { id: '21', name: '林夏', teamId: 't1', role: 'SCOUT', confirmed: true },
    { id: '22', name: '阿柚', teamId: 't1', role: '', confirmed: false },
    { id: '23', name: '周一一', teamId: 't2', role: 'KEEPER', confirmed: true },
    { id: '24', name: 'Momo', teamId: 't2', role: 'GUIDE', confirmed: true },
  ];
  const TEAMS = [
    { id: 't1', name: '霓虹一队', memberCount: 2 },
    { id: 't2', name: '夜航小分队', memberCount: 2 },
  ];
  const CHAPTERS = [{ id: 'c2', title: '第二章 · 霓虹段', waiting: 2 }];

  let viewKey = 'running';

  const D = {
    board: true,
    chapter: 0,
    unlockReason: '',
    memberId: '21',
    roleCode: 'SCOUT',
    takeoverId: '',
    takeTarget: 0,
    takeReason: '',
    incident: '',
    mode: '',
    scope: 'ALL',
    picked: ['21', '22', '23', '24'],
    bc: '',
    ops: '12月13日 19:30',
    opsLocked: false,
    export: 'idle',
    startFail: '',
  };

  const RULES = [
    ['退出俱乐部', [
      ['主理人不能直接退出', '要先在成员治理里转让主理人，或解散俱乐部。'],
      ['退出会一并终止会籍', '会一并处理未到期的会籍：列出已取消的期数、被拦下的账单、待审条数与不可退条数，并告诉你打款是否已完成。'],
      ['群聊清理与退出一起完成', '群聊权限没清理干净就不会退出，不会出现「退了但群还在」。'],
    ]],
    ['退出队伍', [
      ['最后一人退出 = 队伍解散', '同时关闭队伍群聊。'],
      ['队长退出会自动移交', '移交给最早加入的其他在队成员，并通知他已成为队长。'],
      ['不在队里就退不了', '只有当前在队的成员能退出。'],
    ]],
    ['退出以后的钱', [
      ['已核销不退', '已核销的报名不可退款；自由探索是唯一例外，需人工核实，请联系客服。'],
      ['过了时点不退', '城市定向按集合时间、自由探索按主题有效期、活动按开始时间，各有一个截止时点。'],
      ['进了履约窗不退', '已进入履约窗的报名不可退款。'],
      ['算不出来 ≠ 不该退', '退款截止时间缺失时转人工核实，不由系统自行决定。'],
    ]],
    ['暂停一个节点', [
      ['原因和预计恢复时间都必填', '两个都要填，否则提交不了。'],
      ['必须绑一个已批准的备用方案', '不能直接指定备用节点。'],
      ['暂停期间这一站停摆', '玩家提交不了，商家也核验不了。'],
      ['暂停只影响本站', '不改变已发放的权益，也不动已经完成的提交。'],
      ['「保底完成」是自动的', '节点暂停并绑好备用方案后，玩家到达备用节点会自动记为保底完成。'],
      ['恢复要过两个服务窗', '活动服务窗和节点服务窗都得在窗内才恢复得了。'],
    ]],
    ['取消一整场', [
      ['会下架本场、处理退款并终止候补', '取消原因 2–255 字必填，会随通知一起发给已报名的人。'],
    ]],
  ];

  function sheetFields() {
    const root = document.getElementById('sheet');
    if (!root) return;
    const bc = root.querySelector('[data-cdirect-bc]');
    if (bc) D.bc = bc.value;
    const reason = root.querySelector('[data-cdirect-reason]');
    if (reason) D.unlockReason = reason.value;
    const take = root.querySelector('[data-cdirect-take]');
    if (take) D.takeReason = take.value;
  }

  function reopen(name) {
    sheetFields();
    P.openSheet(name);
  }

  function rowList(list, surface) {
    if (!list || !list.length) return '';
    const tag = (r) => (r.on ? 'button' : 'div');
    return `<div class="cdirect-rows ${surface || ''}">${list.map((r) => {
      const T = tag(r);
      return `<${T}${T === 'button' ? ' type="button"' : ''} class="cdirect-row${r.disabled ? ' is-disabled' : ''}"${r.on ? B.at(r.on) : ''} role="${r.on ? 'button' : 'group'}"${r.on ? '' : ' tabindex="-1"'}><div class="tx"><b>${esc(r.title)}</b>${r.subtitle ? `<span>${esc(r.subtitle)}</span>` : ''}${(r.details || []).map((d) => `<span>${esc(d.label)}：${esc(d.text)}</span>`).join('')}</div>${r.value ? `<span class="v ${esc(r.valueTone || '')}">${esc(r.value)}</span>` : ''}</${T}>`;
    }).join('')}</div>`;
  }

  function chips(options, value, cb) {
    return `<div class="cdirect-chips">${options.map((o) => `<button type="button" class="cdirect-chip${o.id === value ? ' is-on' : ''}"${B.cb(cb, o.id)}>${esc(o.label)}</button>`).join('')}</div>`;
  }

  function pill(label, o) {
    const dis = o && o.disabled;
    const attr = dis ? ' aria-disabled="true" disabled' : (o && o.cb ? B.cb(o.cb, o.arg) : (o && o.on ? B.at(o.on) : ''));
    return `<button type="button" class="cdirect-pill${dis ? ' is-disabled' : ''}"${attr}>${esc(label)}</button>`;
  }

  function exportBtn(label, o) {
    const dis = o && o.disabled;
    const attr = dis ? ' aria-disabled="true" disabled' : (o && o.cb ? B.cb(o.cb) : (o && o.on ? B.at(o.on) : ''));
    return `<button type="button" class="cdirect-export${dis ? ' is-disabled' : ''}"${o && o.label ? ` aria-label="${esc(o.label)}"` : ''}${attr}>${esc(label)}</button>`;
  }

  function member(id) { return PEOPLE.find((p) => p.id === id); }

  function runningTeams() {
    return [
      { title: '霓虹一队', subtitle: '4/7 节点', value: '进行中' },
      { title: '夜航小分队', subtitle: '3/7 节点', value: '进行中' },
      {
        title: '江边慢慢走', subtitle: '1/7 节点', value: '受阻', valueTone: 'warning',
        details: [
          { label: '卡点节点', text: '外白渡桥' },
          { label: '提示层级', text: '二级提示' },
          { label: '最近有效事件', text: '任务提交 · 未生效 · 2 分钟前' },
        ],
      },
    ];
  }

  function preparingTeams() {
    return [
      { title: '霓虹一队', subtitle: '0/7 节点', value: '未出发' },
      { title: '夜航小分队', subtitle: '0/7 节点', value: '未出发' },
    ];
  }

  function stations() {
    return [
      { title: '和平饭店门廊', value: '就绪', valueTone: 'success' },
      { title: '外滩观景平台', value: '进行中', valueTone: 'success' },
      { title: '外白渡桥', value: '已暂停', valueTone: 'warning' },
    ];
  }

  function boardRows() {
    return [
      { title: '林夏', subtitle: '第 1 名', value: '6 站' },
      { title: '阿柚', subtitle: '第 2 名', value: '5 站' },
      { title: '周一一', subtitle: '第 3 名', value: '3 站' },
    ];
  }

  function incidents() {
    return [
      { id: 'pause:1', kind: 'PAUSED', title: '商家暂停', subtitle: '外白渡桥 · 商家临时闭店，预计 20:00 恢复', plans: [] },
      { id: 'backlog:2', kind: 'BACKLOG', title: '待核验积压', subtitle: '外滩观景平台 · 3 条待商家核验', plans: [] },
      { id: 'backlog:3', kind: 'BACKLOG', title: '待核验积压', subtitle: '和平饭店门廊 · 2 条待商家核验', plans: [{}, {}] },
      { id: 'sub:9', kind: 'PENDING_SUBMIT', title: '待核验提交', subtitle: '队 t1 · 南京东路 提交待核验', plans: [] },
      { id: 'sub:8', kind: 'REJECTED', title: '任务驳回', subtitle: '队 t2 · 外白渡桥 已驳回待重交', plans: [] },
    ];
  }

  function modesFor(row) {
    if (!row) return [];
    if (row.kind === 'PAUSED') return [{ id: 'resume', label: '恢复本站' }];
    if (row.kind === 'BACKLOG') return [{ id: 'pause', label: '暂停本站' }];
    if (row.kind === 'PENDING_SUBMIT') return [{ id: 'reject', label: '驳回重交' }];
    return [];
  }

  function unlockText() {
    const c = CHAPTERS[0];
    return CHAPTERS.length === 1
      ? '放行「' + c.title + '」' + (c.waiting > 0 ? ' · ' + c.waiting + ' 队在等' : '')
      : '手动解锁章节';
  }

  function roster() {
    return PEOPLE.map((p) => ({
      id: p.id,
      teamId: p.teamId,
      roleCode: p.role,
      name: p.name,
      initial: (p.name || '?').slice(0, 1),
      sub: roleLabel(p.role),
    }));
  }

  function groupIds(scope, targetId) {
    return roster().filter((m) => {
      if (scope === 'TEAM') return m.teamId === targetId;
      if (scope === 'ROLE') return m.roleCode === targetId;
      return true;
    }).map((m) => m.id);
  }

  function scopeTargets(scope) {
    if (scope === 'TEAM') return TEAMS.map((t) => ({ id: t.id, title: t.name }));
    if (scope === 'ROLE') return ROLES.filter((r) => PEOPLE.some((p) => p.role === r.id)).map((r) => ({ id: r.id, title: r.label }));
    return [{ id: '', title: '全部在场玩家' }];
  }

  function teamCount(ids) {
    const teams = {};
    roster().forEach((m) => { if (ids.indexOf(m.id) >= 0 && m.teamId) teams[m.teamId] = true; });
    return Object.keys(teams).length;
  }

  function countText() {
    const n = D.picked.length;
    const teams = teamCount(D.picked);
    return n + ' 人' + (teams ? ' · ' + teams + ' 队' : '');
  }

  function sendText() {
    return D.picked.length ? '发送给 ' + D.picked.length + ' 人' : '先选收件人';
  }

  function setScope(scope) {
    D.scope = scope;
    const targets = scopeTargets(scope);
    D.picked = targets.length ? groupIds(scope, targets[0].id) : [];
  }

  function ask(cfg) {
    P.haptic(cfg.danger ? 'warning' : 'medium');
    P.openDialog({
      title: cfg.title, msg: cfg.msg, ok: cfg.ok, cancel: cfg.cancel || '取消', danger: !!cfg.danger,
      then: { cb: cfg.cb },
    });
  }

  function askText(cfg, done) {
    P.haptic(cfg.danger ? 'warning' : 'medium');
    const dialog = document.getElementById('dialog');
    const scrim = document.getElementById('scrim');
    dialog.innerHTML = `<b>${esc(cfg.title)}</b>${cfg.msg ? `<p>${esc(cfg.msg)}</p>` : ''}<textarea class="cdirect-ta" maxlength="200" placeholder="${esc(cfg.placeholder || '')}" aria-label="${esc(cfg.placeholder || cfg.title)}"></textarea><p class="cdirect-err" hidden></p><div class="acts"><button type="button" class="rv-btn pri ${cfg.danger ? 'danger' : ''}" data-ok>${esc(cfg.ok)}</button><button type="button" class="rv-btn" data-close>${esc(cfg.cancel || '再想想')}</button></div>`;
    scrim.classList.add('on');
    requestAnimationFrame(() => dialog.classList.add('on'));
    const err = dialog.querySelector('.cdirect-err');
    dialog.querySelector('[data-ok]').addEventListener('click', () => {
      const v = dialog.querySelector('textarea').value.trim();
      const bad = cfg.validate ? cfg.validate(v) : '';
      if (bad) { err.hidden = false; err.textContent = bad; return; }
      P.closeOverlays();
      done(v);
    });
  }

  function opsCard(locked) {
    const label = D.opsLocked ? '已有报名 · 已锁定' : '修改';
    return `<div class="cdirect-ops"><div><span>集合时间</span><b>${esc(D.ops)}</b></div>${exportBtn(label, { on: D.opsLocked || locked ? null : { sheet: 'ops' }, disabled: D.opsLocked || locked, label: D.opsLocked ? '已有报名，时间地点不可改' : '修改集合时间' })}</div>`;
  }

  function unknownBanner() {
    return `<div class="cdirect-unknown" role="status"><b>结果待确认</b><span>结果待确认，确认前暂停所有操作</span><div class="row"><button type="button" class="cdirect-act"${B.cb('dirReconcile')} aria-label="确认操作最终结果">确认结果</button><button type="button" class="cdirect-act"${B.cb('dirRetry')} aria-label="用原操作编号重试原操作">重试原操作</button></div></div>`;
  }

  function tools(locked) {
    const dis = locked ? { disabled: true } : null;
    const btns = [
      exportBtn(unlockText(), dis || { on: { sheet: 'unlock' }, label: unlockText() }),
      exportBtn('队伍进度', dis || { on: { sheet: 'teams' }, label: '查看队伍进度' }),
      exportBtn('角色分配', dis || { on: { sheet: 'roles' }, label: '分配角色' }),
      exportBtn('现场事件', dis || { on: { sheet: 'incidents' }, label: '处理现场事件' }),
    ];
    return `<div class="cdirect-note">玩家进度与发放状态保持不变</div><div class="cdirect-tools">${btns.join('')}</div>`;
  }

  function boardBlock(locked) {
    const rows = boardRows();
    return `<div class="cdirect-head"><span class="cdirect-title">排行榜</span>${exportBtn(D.board ? '隐藏榜单' : '显示榜单', { cb: locked ? '' : 'dirBoard', disabled: locked, label: '调整排行榜可见性' })}</div>${rows.length ? rowList(rows) : ui.empty({ title: '暂无榜单记录' })}`;
  }

  function broadcastRow(canSend, locked, statusText) {
    if (locked || !canSend) {
      const why = '只有本场进行中才能发送' + (statusText ? '（当前 ' + statusText + '）' : '') + '。';
      return `<div class="cdirect-bcast is-disabled" aria-disabled="true"><div><b>定向广播</b><span>${esc(why)}</span></div></div>`;
    }
    return `<button type="button" class="cdirect-bcast"${B.cb('dirBcOpen')} aria-label="定向广播"><b>定向广播</b>${I('chev', 14)}</button>`;
  }

  function foot(primary, o) {
    const fail = o && o.fail ? `<p class="cdirect-fail">${esc(o.fail)}</p>` : '';
    const btn = o && o.push
      ? `<button class="btn primary" data-push="${esc(o.push)}">${esc(primary)}</button>`
      : `<button class="btn primary"${o && o.disabled ? ' disabled aria-disabled="true"' : B.cb(o && o.cb ? o.cb : 'dirPrimary')}>${esc(primary)}</button>`;
    return `<div class="cdirect-foot"><button type="button" class="cdirect-rules" data-sheet="rules" aria-label="查看退出与暂停规则">${I('info', 14)}退出与暂停规则 ${I('chev', 12)}</button>${fail}${btn}</div>`;
  }

  function readyCard() {
    return `<div class="cdirect-block"><span class="cdirect-title">准备总览</span><span class="cdirect-h">节点状态</span><span class="cdirect-sub">6/7 站就绪</span>${rowList(stations())}<span class="cdirect-h">队伍进度</span><span class="cdirect-sub">准备中</span>${rowList(preparingTeams())}<span class="cdirect-cap warn">还不能开始：外白渡桥待商家接受，没有合作单</span></div>`;
  }

  function recapBlock() {
    const metrics = [['24', '', '参与玩家'], ['6', '', '完赛队伍'], ['1:14', '', '平均用时']];
    const completion = [
      { title: '完赛率', value: '75%' },
      { title: '提示使用', value: '18 次' },
    ];
    const done = [
      { title: '和平饭店门廊', subtitle: '到达 24 人 · 完成 24' },
      { title: '外滩观景平台', subtitle: '到达 22 人 · 完成 20 · 兜底 2' },
      { title: '外白渡桥', subtitle: '到达 19 人 · 完成 17 · 打回 1' },
    ];
    const board = boardRows();
    return `<div class="cdirect-block"><span class="cdirect-title">活动复盘</span><div class="cdirect-metrics">${metrics.map(([n, u, l]) => `<div><b>${esc(n)}${u ? `<i>${esc(u)}</i>` : ''}</b><span>${esc(l)}</span></div>`).join('')}</div><span class="cdirect-h">完成情况</span>${rowList(completion)}<span class="cdirect-h">榜单</span>${board.length ? rowList(board) : ui.empty({ title: '暂无榜单记录' })}<span class="cdirect-h">节点完成</span>${rowList(done)}</div>`;
  }

  function recapHead(locked) {
    return `<div class="cdirect-head"><span></span><span style="display:flex;gap:8px">${exportBtn(D.board ? '隐藏榜单' : '显示榜单', { cb: locked ? '' : 'dirBoard', disabled: locked, label: '调整排行榜可见性' })}${exportBtn(D.export === 'loading' ? '复制中' : '复制复盘数据', { cb: 'dirCopy', disabled: locked || D.export === 'loading', label: '复制复盘数据' })}</span></div>`;
  }

  P.page({
    id: 'club-director',
    title: '活动导演台',
    area: '俱乐部 · 主理人',
    route: '/pages/club/topic-detail/index (导演台)',
    large: false,
    states: ['running', 'preparing', 'ended', 'loading', 'error', 'network', 'empty', 'unknown'],
    nav: { title: '活动导演台' },
    sheets: {
      unlock: () => {
        const rows = CHAPTERS.map((c, i) => ({
          title: c.title,
          subtitle: c.waiting > 0 ? c.waiting + ' 队已完成本章，在等放行' : '还没有队伍完成本章',
          value: i === D.chapter ? '已选' : '',
          valueTone: i === D.chapter ? 'success' : '',
          on: { cb: 'dirChapter', arg: i },
        }));
        return `<h4>${esc(unlockText())}</h4>${rowList(rows, 'raised')}<div class="cdirect-field"><label>现场原因（选填）</label><textarea class="cdirect-ta" data-cdirect-reason maxlength="200" placeholder="写明放行原因">${esc(D.unlockReason)}</textarea></div>${pill('放行', { cb: 'dirUnlock' })}`;
      },
      teams: () => {
        const preparing = viewKey === 'preparing';
        const collab = preparing ? [] : [{ title: '第二站门口排队较长', subtitle: '全部玩家', value: '已确认送达' }];
        return `<h4>队伍进度</h4>${rowList(preparing ? preparingTeams() : runningTeams(), 'raised')}${collab.length ? `<span class="cdirect-k">队伍协作</span>${rowList(collab, 'raised')}` : ''}<div style="height:12px"></div>`;
      },
      roles: () => {
        const cur = member(D.memberId) || PEOPLE[0];
        const rows = PEOPLE.filter((p) => p.teamId === cur.teamId).map((p) => ({
          title: p.name,
          subtitle: p.role ? roleLabel(p.role) : '待分配',
          value: p.role ? roleLabel(p.role) : '待分配',
          valueTone: p.role ? '' : 'muted',
          disabled: p.id === cur.id,
          on: p.id === cur.id ? null : { cb: 'dirMember', arg: p.id },
        }));
        const takes = PEOPLE.filter((p) => p.role && p.confirmed).map((p) => ({
          title: p.name,
          subtitle: roleLabel(p.role),
          on: { cb: 'dirTakeover', arg: p.id },
        }));
        const targets = PEOPLE.filter((p) => p.teamId === cur.teamId && !p.role && p.id !== cur.id);
        const target = targets[D.takeTarget] || targets[0];
        const form = D.takeoverId ? `<div class="cdirect-field"><label>接管给</label><button type="button" class="cdirect-picker"${B.cb('dirTakeTarget')}>${esc(target ? target.name : '选择同队待分配成员')}</button><label>接管原因<i>*</i></label><textarea class="cdirect-ta" data-cdirect-take maxlength="200" placeholder="写明为什么要接管，会进审计记录">${esc(D.takeReason)}</textarea><div class="cdirect-acts"><button type="button" class="cdirect-ghost"${B.cb('dirTakeCancel')} aria-label="取消接管">取消接管</button>${pill('确认接管', { cb: 'dirTakeOk' })}</div></div>` : '';
        return `<h4>${esc(cur.name ? '角色分配 · ' + cur.name : '角色分配')}</h4><span class="cdirect-k">选择成员</span>${rowList(rows, 'raised')}<span class="cdirect-k">分配角色</span>${chips(ROLES, D.roleCode, 'dirRole')}<span class="cdirect-k">角色接管</span>${rowList(takes, 'raised')}${form}${pill('确认分配', { cb: 'dirRoleOk' })}`;
      },
      incidents: () => {
        const list = incidents();
        const sel = list.find((r) => r.id === D.incident) || null;
        const rows = list.map((r) => ({
          title: r.title, subtitle: r.subtitle, value: r.id === D.incident ? '已选' : '', valueTone: r.id === D.incident ? 'success' : '',
          on: { cb: 'dirIncident', arg: r.id },
        }));
        const modes = modesFor(sel);
        return `<h4>现场事件</h4>${rowList(rows, 'raised')}<span class="cdirect-k">处理方式</span>${chips(modes, D.mode, 'dirMode')}${pill('确认处理', { cb: 'dirIncidentOk', disabled: !D.mode })}`;
      },
      broadcast: () => {
        const people = roster();
        const targets = D.scope === 'ALL' ? [] : scopeTargets(D.scope).map((t) => {
          const ids = groupIds(D.scope, t.id);
          const on = ids.length > 0 && ids.every((id) => D.picked.indexOf(id) >= 0);
          return { title: t.title, subtitle: ids.length + ' 人', value: on ? '已选' : '选择', valueTone: on ? 'success' : '', on: { cb: 'dirBcTarget', arg: t.id } };
        });
        const ready = !!D.bc.trim() && D.picked.length > 0;
        return `<h4>定向广播</h4><div class="cdirect-to"><span>发给</span><b>${esc(countText())}</b></div><div class="cdirect-strip">${people.map((p) => `<button type="button" class="cdirect-person${D.picked.indexOf(p.id) >= 0 ? ' is-on' : ''}"${B.cb('dirBcPerson', p.id)} aria-label="${esc(p.name)}"><span class="cdirect-av">${esc(p.initial)}${D.picked.indexOf(p.id) >= 0 ? '<i class="cdirect-tick"></i>' : ''}</span><em>${esc(p.name)}</em>${p.sub ? `<small>${esc(p.sub)}</small>` : ''}</button>`).join('')}</div><span class="cdirect-k">范围</span>${chips([{ id: 'ALL', label: '全部' }, { id: 'TEAM', label: '队伍' }, { id: 'ROLE', label: '角色' }], D.scope, 'dirBcScope')}${targets.length ? rowList(targets, 'raised') : ''}<span class="cdirect-k">内容<i>*</i></span><div class="cdirect-field"><textarea class="cdirect-ta" data-cdirect-bc maxlength="50" placeholder="写点什么，比如：第 3 站临时排队，先去第 4 站">${esc(D.bc)}</textarea><span class="cdirect-count" data-bcn>${D.bc.length}/50</span></div>${pill(sendText(), { cb: 'dirBcSend', disabled: !ready })}`;
      },
      ops: () => `<h4>修改集合时间</h4><div class="cdirect-field"><span class="cdirect-lab">集合日期</span><button type="button" class="cdirect-picker"${B.cb('dirOpsDate')}>${esc(D.ops.split(' ')[0] || '选择日期')}</button><span class="cdirect-lab">集合时间</span><button type="button" class="cdirect-picker"${B.cb('dirOpsTime')}>${esc(D.ops.split(' ')[1] || '选择时间')}</button><div class="cdirect-acts"><button type="button" class="cdirect-ghost" data-close aria-label="取消修改集合时间">取消</button>${pill('保存', { cb: 'dirOpsSave' })}</div></div>`,
      rules: () => `<h4>退出与暂停规则</h4>${RULES.map(([h, rows]) => `<span class="cdirect-k">${esc(h)}</span>${rows.map(([a, b]) => `<p class="cdirect-note" style="margin-top:0">${esc(a)}。${esc(b)}</p>`).join('')}`).join('')}<div style="height:12px"></div>`,
    },
    render: ({ state }) => {
      const key = ALIAS[state] || state;
      viewKey = key;
      if (key === 'loading') return `<div class="pad" style="padding-top:8px">${ui.skeleton('list')}</div>`;
      if (key === 'error') return ui.error({ title: '导演台读取失败', detail: '活动导演台暂时无法打开', label: '重新加载', on: { state: 'running' } });
      if (key === 'network') return ui.error({ title: '网络连接失败', detail: '活动导演台暂时无法打开', label: '重新连接', on: { state: 'running' } });
      if (key === 'empty') return ui.empty({ title: '还没有可管理的活动局', detail: '先从俱乐部管理区开一场，再进入导演台。' });

      const locked = key === 'unknown';
      if (key === 'preparing') {
        return opsCard(locked) + readyCard() + `<div class="cdirect-rows" style="margin:12px 16px 0"><button type="button" class="cdirect-row"${B.cb('dirMerchants')} aria-label="联系商家"><div class="tx"><b>联系商家</b></div>${I('chev', 14)}</button></div>` + tools(locked) + broadcastRow(false, locked, '准备中') + foot('开始活动', { cb: 'dirStart', disabled: locked, fail: D.startFail });
      }
      if (key === 'ended') {
        return (locked ? unknownBanner() : '') + tools(locked) + recapHead(locked) + recapBlock() + foot('查看结算报告', { push: 'club-settlement' });
      }
      return (locked ? unknownBanner() : '') + opsCard(locked) + tools(locked) + boardBlock(locked) + broadcastRow(true, locked, '进行中') + foot('结束活动', { cb: 'dirEnd', disabled: locked });
    },
  });

  B.fn.dirChapter = (i) => { D.chapter = i; reopen('unlock'); };
  B.fn.dirUnlock = () => {
    sheetFields();
    const c = CHAPTERS[D.chapter];
    if (!c) { P.toast('请选择要放行的章节'); return; }
    P.closeOverlays();
    P.haptic('success');
    P.toast('已放行「' + c.title + '」');
    D.unlockReason = '';
  };
  B.fn.dirMember = (id) => {
    const m = member(id);
    if (!m) return;
    D.memberId = id;
    D.roleCode = m.role || ROLES[0].id;
    D.takeoverId = '';
    reopen('roles');
  };
  B.fn.dirRole = (id) => { D.roleCode = id; reopen('roles'); };
  B.fn.dirRoleOk = () => {
    const m = member(D.memberId);
    if (!m) { P.toast('还没有可分角色的成员'); return; }
    if (!D.roleCode) { P.toast('请先选择有效角色'); return; }
    m.role = D.roleCode;
    m.confirmed = true;
    P.closeOverlays();
    P.haptic('success');
    P.toast('已分配：' + m.name + ' · ' + roleLabel(D.roleCode));
  };
  B.fn.dirTakeover = (id) => {
    const m = member(id);
    if (!m || !m.role || !m.confirmed) { P.toast('来源角色待确认'); return; }
    const targets = PEOPLE.filter((p) => p.teamId === m.teamId && !p.role);
    if (!targets.length) { P.toast('同队没有待分配成员'); return; }
    D.memberId = id;
    D.takeoverId = id;
    D.takeTarget = 0;
    D.takeReason = '';
    reopen('roles');
  };
  B.fn.dirTakeTarget = () => {
    const m = member(D.takeoverId);
    const targets = PEOPLE.filter((p) => p.teamId === m.teamId && !p.role);
    if (targets.length < 2) return;
    D.takeTarget = (D.takeTarget + 1) % targets.length;
    reopen('roles');
  };
  B.fn.dirTakeCancel = () => { D.takeoverId = ''; reopen('roles'); };
  B.fn.dirTakeOk = () => {
    sheetFields();
    const src = member(D.takeoverId);
    if (!src) { P.toast('当前不能接管角色'); return; }
    const targets = PEOPLE.filter((p) => p.teamId === src.teamId && !p.role);
    const target = targets[D.takeTarget];
    if (!target || !D.takeReason.trim() || D.takeReason.trim().length > 200) { P.toast('请选同队待分配成员并填写原因'); return; }
    const moved = roleLabel(src.role);
    target.role = src.role;
    target.confirmed = true;
    src.role = '';
    src.confirmed = false;
    D.memberId = target.id;
    D.roleCode = target.role;
    D.takeoverId = '';
    D.takeReason = '';
    P.haptic('success');
    P.toast('已接管：' + target.name + ' · ' + moved);
    P.openSheet('roles');
  };
  B.fn.dirIncident = (id) => {
    D.incident = id;
    const row = incidents().find((r) => r.id === id);
    const modes = modesFor(row);
    if (!modes.some((m) => m.id === D.mode)) D.mode = '';
    reopen('incidents');
  };
  B.fn.dirMode = (id) => { D.mode = id; reopen('incidents'); };
  B.fn.dirIncidentOk = () => {
    const row = incidents().find((r) => r.id === D.incident);
    if (!row) { P.toast('先选一条要处理的事件'); return; }
    if (!D.mode) { P.toast('先选处理方式'); return; }
    if (D.mode === 'resume') {
      P.closeOverlays(); P.haptic('success'); P.toast('外白渡桥已恢复'); D.mode = ''; return;
    }
    if (D.mode === 'reject') {
      P.closeOverlays();
      askText({
        title: '驳回重交', danger: true, ok: '确认驳回', cancel: '再想想',
        placeholder: '驳回原因（至少 2 个字，玩家会看到）',
        validate: (v) => (v.length < 2 ? '请填写驳回原因（至少 2 个字）' : ''),
      }, () => { P.haptic('warning'); P.toast('已驳回，玩家需重交'); D.mode = ''; });
      return;
    }
    if ((row.plans || []).length > 1) { P.toast('有多个备用方案，请到后台指定'); return; }
    const plan = (row.plans || [])[0];
    P.closeOverlays();
    askText({
      title: '暂停本站', danger: true, ok: '确认暂停', cancel: '再想想',
      msg: plan ? '暂停只影响本站，不改变已发放的权益与已完成的提交。' : '这一站没有已批准的备用方案：玩家会看到本站暂停和预计恢复时间，不会被引导到其他节点。',
      placeholder: '暂停原因（至少 2 个字，会同步给商家与玩家）',
      validate: (v) => (v.length < 2 ? '请填写暂停原因（至少 2 个字）' : ''),
    }, () => { P.haptic('warning'); P.toast('外滩观景平台已暂停'); D.mode = ''; });
  };
  B.fn.dirBcOpen = () => {
    D.scope = 'ALL';
    D.picked = PEOPLE.map((p) => p.id);
    P.openSheet('broadcast');
  };
  B.fn.dirBcScope = (id) => { setScope(id); reopen('broadcast'); };
  B.fn.dirBcPerson = (id) => {
    const i = D.picked.indexOf(id);
    D.picked = i >= 0 ? D.picked.filter((x) => x !== id) : D.picked.concat(id);
    reopen('broadcast');
  };
  B.fn.dirBcTarget = (id) => {
    const ids = groupIds(D.scope, id);
    const allOn = ids.length > 0 && ids.every((x) => D.picked.indexOf(x) >= 0);
    D.picked = allOn ? D.picked.filter((x) => ids.indexOf(x) < 0) : D.picked.concat(ids.filter((x) => D.picked.indexOf(x) < 0));
    reopen('broadcast');
  };
  B.fn.dirBcSend = () => {
    sheetFields();
    if (!D.picked.length) { P.toast('接收范围待确认，暂不能发送'); return; }
    if (!D.bc.trim()) { P.toast('请输入广播内容'); return; }
    const n = D.picked.length;
    D.bc = '';
    P.closeOverlays();
    P.haptic('success');
    P.toast('已发送给 ' + n + ' 人');
  };
  B.fn.dirOpsDate = () => {
    const dates = ['12月13日', '12月14日', '12月20日'];
    const time = D.ops.split(' ')[1] || '19:30';
    const cur = D.ops.split(' ')[0];
    D.ops = dates[(dates.indexOf(cur) + 1) % dates.length] + ' ' + time;
    reopen('ops');
  };
  B.fn.dirOpsTime = () => {
    const times = ['19:30', '14:00', '10:00'];
    const date = D.ops.split(' ')[0] || '12月13日';
    const cur = D.ops.split(' ')[1];
    D.ops = date + ' ' + times[(times.indexOf(cur) + 1) % times.length];
    reopen('ops');
  };
  B.fn.dirOpsSave = () => {
    P.closeOverlays();
    P.haptic('success');
    P.toast('集合时间已更新');
    B.rr();
  };
  B.fn.dirMerchants = () => P.toast('已打开承接列表');
  B.fn.dirBoard = () => {
    const visible = !D.board;
    ask({
      title: visible ? '显示榜单' : '隐藏榜单',
      msg: visible ? '确认对玩家显示当前榜单？' : '隐藏后玩家将暂时看不到榜单。',
      ok: '确认', cb: 'dirBoardYes',
    });
  };
  B.fn.dirBoardYes = () => {
    D.board = !D.board;
    P.closeOverlays();
    P.haptic('success');
    P.toast(D.board ? '榜单已对玩家显示' : '榜单已对玩家隐藏');
    B.rr();
  };
  B.fn.dirStart = () => {
    P.haptic('warning');
    P.toast('还不能开始：外白渡桥待商家接受，没有合作单');
  };
  B.fn.dirEnd = () => ask({
    title: '结束这场活动？',
    msg: '结束后不能再核销、不能再改队伍与角色；已产生的结算事实会保留。此操作不可撤销。',
    ok: '结束活动', cancel: '再想想', danger: true, cb: 'dirEndYes',
  });
  B.fn.dirEndYes = () => {
    P.closeOverlays();
    P.haptic('warning');
    P.nav.setState('ended');
    P.toast('活动已结束');
  };
  B.fn.dirCopy = () => {
    if (D.export === 'loading') return;
    D.export = 'loading';
    B.rr();
    setTimeout(() => {
      D.export = 'idle';
      B.copy('{"metrics":[{"label":"参与玩家","value":"24"},{"label":"完赛队伍","value":"6"},{"label":"平均用时","value":"1:14"}]}', '复盘数据已复制');
      P.haptic('success');
      B.rr();
    }, 500);
  };
  B.fn.dirReconcile = () => {
    P.haptic('success');
    P.toast('结果已确认');
    P.nav.setState('running');
  };
  B.fn.dirRetry = () => {
    P.toast('结果待确认，请勿重复操作');
    setTimeout(() => { P.toast('结果已确认'); P.nav.setState('running'); }, 600);
  };

  document.addEventListener('input', (e) => {
    const t = e.target.closest('[data-cdirect-bc]');
    if (!t || !t.closest('#sheet')) return;
    D.bc = t.value;
    const n = t.parentElement && t.parentElement.querySelector('[data-bcn]');
    if (n) n.textContent = t.value.length + '/50';
    const send = document.querySelector('#sheet .cdirect-pill');
    if (send) {
      const ok = !!t.value.trim() && D.picked.length > 0;
      send.classList.toggle('is-disabled', !ok);
      send.disabled = !ok;
      send.setAttribute('aria-disabled', String(!ok));
      send.textContent = sendText();
    }
  });
})(window.Proto);
