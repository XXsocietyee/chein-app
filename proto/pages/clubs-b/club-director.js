/* clubs-b · 活动导演台. The mini-program folded this console into topic-detail (director.js + cy-club-director-*).
   This page is the host view: teams, the node each team is on, hints / unlock / broadcast, pause / end.
   Pop-ups follow the mini-program: centred confirm (P.openDialog), half/full sheets, toast. No UI sound. */
(function (P) {
  'use strict';
  const B = P.clubsB;
  const { ui } = P;
  const esc = P.esc;
  const I = P.icon;

  const TEAMS = {
    ready: [
      ['霓虹一队', '未出发', '0/7 节点', '4/4 人已签到'],
      ['夜航小分队', '未出发', '0/7 节点', '3/4 人已签到'],
    ],
    live: [
      ['霓虹一队', '进行中', '4/7 节点', '当前节点 外白渡桥 · 二级提示'],
      ['夜航小分队', '进行中', '3/7 节点', '当前节点 外滩观景平台 · 一级提示'],
      ['江边慢慢走', '受阻', '1/7 节点', '当前节点 和平饭店门廊 · 待确认'],
    ],
  };
  const STATIONS = [['和平饭店门廊', '就绪', 'ok'], ['外滩观景平台', '进行中', 'ok'], ['外白渡桥', '已暂停', 'warn']];
  let boardOn = true;
  let chapter = 0;
  let prepared = false;

  function ask(cfg, done) {
    P.haptic(cfg.danger ? 'warning' : 'medium');
    P.openDialog({ title: cfg.title, msg: cfg.msg, ok: cfg.ok, cancel: cfg.cancel || '取消', danger: !!cfg.danger, icon: cfg.danger ? 'warn' : '', then: { close: '' } });
    setTimeout(() => {
      const btn = document.querySelector('#dialog .rv-btn.pri');
      if (btn) btn.addEventListener('click', () => done(), { once: true });
    }, 40);
  }

  function teamRows(key) {
    return (TEAMS[key] || TEAMS.live).map(([n, st, prog, node]) => B.row({ title: n, sub: prog + ' · ' + node, value: st, tone: st === '受阻' || st === '已暂停' ? 'warn' : (st === '进行中' ? 'ok' : ''), on: { sheet: 'teams' } })).join('');
  }

  P.page({
    id: 'club-director', title: '活动导演台', area: '俱乐部 · 主理人', route: '/pages/club/topic-detail/index (导演台)',
    states: ['not-started', 'live', 'paused', 'ended', 'no-permission', 'offline'],
    nav: { title: '' },
    sheets: {
      teams: () => `<h4>队伍进度</h4><div class="clubs-b-card raised">${[['霓虹一队', '第二章 · 第 4 站', '卡点节点 外白渡桥 · 提示层级 2'], ['夜航小分队', '第一章 · 第 3 站', '最近有效事件 2 分钟前'], ['江边慢慢走', '第一章 · 第 1 站', '提示层级 待确认']].map(([n, a, b]) => B.row({ title: n, sub: a + ' · ' + b, on: { toast: n + ' · ' + a } })).join('')}</div><div class="group-title">队伍协作</div><div class="clubs-b-card raised">${B.row({ title: '霓虹一队 → 全场：「第二站门口排队较长」', sub: '19:52' })}</div><div style="height:16px"></div>`,
      unlock: () => `<h4>手动放行章节</h4><div class="clubs-b-sheet-list">${['第二章 · 霓虹段', '第三章 · 江边终点'].map((c, i) => `<button class="${chapter === i ? 'on' : ''}"${B.cb('dirChapter', i)}><span class="tx">${c}${i === 0 ? '<br><small class="faint">2 队已完成本章，在等放行</small>' : '<br><small class="faint">还没有队伍完成本章</small>'}</span><span class="mk">${chapter === i ? '已选' : '选择'}</span></button>`).join('')}</div><label class="clubs-b-field-l">现场原因（选填）</label><textarea class="clubs-b-ta" style="margin-top:0;background:rgba(255,255,255,.08);min-height:70px" placeholder="写明放行原因" maxlength="200"></textarea><div class="clubs-b-hint">玩家进度与发放状态保持不变</div><div class="pad" style="margin-top:12px"><button class="btn primary"${B.cb('dirUnlock')}>放行</button></div>`,
      roles: () => `<h4>角色分配</h4><div class="group-title">选择成员</div><div class="clubs-b-sheet-list">${['林夏', '阿柚', '周一一'].map((n, i) => `<button class="${i === 0 ? 'on' : ''}"${B.cb('dirPick', n)} data-keep>${B.mark(n)}<span class="tx">${n}</span><span class="mk">${i === 0 ? '已选' : '选择'}</span></button>`).join('')}</div><div class="group-title">分配角色</div>${ui.chips(['侦探', '记录员', '向导', '摄影师'])}<div class="pad" style="margin-top:16px"><button class="btn primary"${B.cb('dirRole')}>确认分配</button></div>`,
      incidents: () => `<h4>现场事件</h4><div class="clubs-b-sheet-list">${[['霓虹一队 · 第 4 站', '商家临时闭店，玩家无法核验'], ['夜航小分队 · 第 3 站', '玩家申请跳过本题']].map(([a, b]) => `<button${B.cb('dirIncident', a)}><span class="tx">${a}<br><small class="faint">${b}</small></span><span class="mk">选择</span></button>`).join('')}</div><div class="group-title">处理方式</div><div class="clubs-b-sheet-list">${['启用备用方案', '记为保底完成', '暂不处理，继续观察', '暂停本站'].map((m) => `<button${B.cb('dirMode', m)}><span class="tx">${m}</span><span class="mk">选择</span></button>`).join('')}</div><div class="pad" style="margin-top:12px"><button class="btn primary" disabled>确认处理</button></div>`,
      broadcast: () => `<h4>定向广播</h4><div class="pad"><div class="small" style="margin-bottom:8px">发给 <b>24</b> 人</div><div class="seg" data-seg style="margin:0 0 12px"><span class="thumb"></span><button class="sel">全部玩家</button><button>定向队伍</button><button>定向角色</button></div><div class="group-title" style="margin:0 0 8px">范围</div></div><label class="clubs-b-field-l">内容 <i>*</i><em data-bcn>0/50</em></label><textarea class="clubs-b-ta" style="background:rgba(255,255,255,.08)" maxlength="50" placeholder="写点什么，比如：第 3 站临时排队，先去第 4 站" data-bccount></textarea><div class="pad" style="margin-top:14px"><button class="btn primary"${B.cb('dirBroadcast')}>发送</button></div>`,
      pauseStation: () => `<h4>暂停本站</h4><p class="pad muted small" style="margin:-6px 0 6px;text-align:center">这一站没有已批准的备用方案：玩家会看到本站暂停和预计恢复时间，不会被引导到其他节点。</p><label class="clubs-b-field-l">暂停原因 <i>*</i></label><textarea class="clubs-b-ta" style="background:rgba(255,255,255,.08)" maxlength="200" placeholder="暂停原因（至少 2 个字，会同步给商家与玩家）"></textarea><div class="pad row" style="margin-top:14px"><button class="btn secondary" data-close>再想想</button><button class="btn danger"${B.cb('dirPauseStation')}>确认暂停</button></div>`,
    },
    render: ({ state, params }) => {
      if (state === 'no-permission') return `${B.pt('活动导演台')}${ui.noPermission({ title: '当前身份不能主持这场活动', detail: '只有主理人和本场管理员能打开导演台', action: { label: '返回俱乐部', on: { push: 'club-detail', params: { id: (params && params.clubId) || 'c1' }, pstate: 'normal' } } })}`;
      const off = state === 'offline';
      const paused = state === 'paused';
      const live = state === 'live' || paused;
      const ended = state === 'ended';
      const dis = off ? ' disabled aria-disabled="true"' : '';
      const head = `${B.pt('活动导演台')}<div class="pad" style="margin-top:-6px"><b style="font:700 20px var(--sysd)">寻宝猎人 · 豫园篇</b><div class="small faint" style="margin-top:4px">今天 14:00 · ${ended ? '已结束' : paused ? '已暂停' : state === 'not-started' ? '待开局' : off ? '网络未连接' : '进行中'}</div></div>`;
      if (ended) {
        return `${head}<div class="clubs-b-sec"><span>活动复盘</span><button class="clubs-b-mini"${B.cb('dirCopy')}>复制复盘数据</button></div>
          <div class="clubs-b-stat3">${[['24', '参与玩家'], ['6', '完赛队伍'], ['1:14', '平均用时']].map(([n, l]) => `<div><b>${n}</b><span>${l}</span></div>`).join('')}</div>
          <div class="group-title">节点完成</div><div class="clubs-b-card">${[['和平饭店门廊', '24/24'], ['外滩观景平台', '22/24'], ['外白渡桥', '19/24']].map(([n, v]) => B.row({ title: n, value: v })).join('')}</div>
          <div class="group-title">榜单</div><div class="clubs-b-card">${[['1', '霓虹一队', '01:12:08'], ['2', '夜航小分队', '01:20:44']].map(([r, n, v]) => B.row({ title: r + '  ' + n, value: v })).join('')}</div><div style="height:24px"></div>`;
      }
      const banner = off ? `<div class="banner err" role="status" style="margin-top:12px">${I('wifioff', 16)}网络未连接。现场操作先记在纸上，恢复网络后再导入。</div>` : paused ? `<div class="banner" role="status" style="margin-top:12px">${I('info', 16)}本局已暂停。玩家不能继续提交。</div>` : '';
      const pills = [['手动放行', 'unlock'], ['队伍进度', 'teams'], ['角色分配', 'roles'], ['现场事件', 'incidents'], ['定向广播', 'broadcast'], ['暂停本站', 'pauseStation']];
      let body;
      if (state === 'not-started') {
        body = `${B.sec('准备总览')}<div class="group-title" style="margin-top:0">节点状态 · 6/7 站就绪</div><div class="clubs-b-card">${STATIONS.map(([n, v, tone]) => B.row({ title: n, value: v, tone })).join('')}</div>
          <div class="group-title">队伍进度 · 3 支队伍已签到</div><div class="clubs-b-card">${teamRows('ready')}</div>
          <div class="clubs-b-note warn">外白渡桥的商家还没确认承接，开始前请联系商家</div>`;
      } else {
        body = `${B.sec('队伍')}<div class="clubs-b-card">${teamRows('live')}</div>
          <div class="row pad" style="flex-wrap:wrap;gap:8px;margin-top:14px">${pills.map(([l, s]) => `<button class="clubs-b-mini" data-sheet="${s}"${dis}>${l}</button>`).join('')}</div>
          <div class="clubs-b-sec"><span>排行榜</span><button class="clubs-b-mini"${dis ? '' : B.cb('dirBoard')}>${boardOn ? '隐藏榜单' : '显示榜单'}</button></div>
          <div class="clubs-b-card" style="${boardOn ? '' : 'opacity:.4'}">${[['1', '霓虹一队', '6/7 站 · 01:12:08'], ['2', '夜航小分队', '5/7 站 · 01:20:44'], ['3', '江边慢慢走', '3/7 站 · 00:58:10']].map(([r, n, v]) => `<div class="clubs-b-row static"><b style="width:22px;font:800 17px var(--sysd);font-style:italic">${r}</b><div class="tx"><b>${n}</b></div><span class="v">${v}</span></div>`).join('')}</div>
          ${boardOn ? '' : '<div class="clubs-b-note">榜单已对玩家隐藏</div>'}`;
      }
      let cta = '';
      if (state === 'not-started') {
        cta = `<div class="clubs-b-cta"><button class="btn secondary"${B.cb('dirPrepare')}${dis}>开始准备</button><button class="btn primary"${B.cb('dirStart')}${dis}>确认开局</button></div>`;
      } else if (off) {
        cta = `<div class="clubs-b-cta"><button class="btn primary"${B.cb('dirOffline')}>开始离线记录</button></div>`;
      } else if (paused) {
        cta = `<div class="clubs-b-cta"><button class="btn primary"${B.cb('dirResume')}>恢复本局</button><button class="btn danger"${B.cb('dirEnd')}>结束活动</button></div>`;
      } else {
        cta = `<div class="clubs-b-cta"><button class="btn secondary"${B.cb('dirPauseRun')}>暂停本局</button><button class="btn danger"${B.cb('dirEnd')}>结束活动</button></div>`;
      }
      // In flow, not sticky: a stuck bar covers the leaderboard on the first screen.
      return head + banner + body + cta.replace('class="clubs-b-cta"', 'class="clubs-b-cta" style="position:static"');
    },
  });

  B.fn.dirChapter = (i) => { chapter = i; P.openSheet('unlock'); };
  B.fn.dirPick = (n) => P.toast('已选择 ' + n);
  B.fn.dirUnlock = () => { P.closeOverlays(); P.haptic('success'); P.toast('已放行 · 全部队伍可进入下一章'); };
  B.fn.dirRole = () => { P.closeOverlays(); P.haptic('success'); P.toast('已分配：林夏 · 侦探'); };
  B.fn.dirIncident = (a) => P.toast('已选择 ' + a);
  B.fn.dirMode = (m) => {
    if (m === '暂停本站') { P.openSheet('pauseStation'); return; }
    P.toast('已选择 ' + m);
  };
  B.fn.dirBroadcast = () => {
    const t = B.sheetText();
    if (!t) { P.toast('先写广播内容'); return; }
    if (t.length > 50) { P.toast('最多 50 字'); return; }
    P.closeOverlays(); P.haptic('success'); P.toast('已发送给 24 人');
  };
  B.fn.dirPauseStation = () => {
    const t = B.sheetText();
    if (!t || t.length < 2) { P.toast('请填写暂停原因（至少 2 个字）'); return; }
    P.closeOverlays(); P.haptic('warning'); P.toast('外白渡桥已暂停');
  };
  B.fn.dirPrepare = () => ask({ title: '进入准备', msg: '进入后将开始收集节点和队伍的就绪状态。', ok: '开始准备' }, () => { prepared = true; P.toast('已进入准备'); });
  B.fn.dirStart = () => {
    if (!prepared) { P.haptic('warning'); P.toast('还不能开始：外白渡桥的商家还没确认'); return; }
    ask({ title: '确认开局', msg: '开局后玩家将按当前角色和节点状态进入活动。', ok: '开始活动' }, () => { prepared = false; P.nav.setState('live'); P.toast('活动已开始'); });
  };
  B.fn.dirPauseRun = () => ask({ title: '确认暂停本局', msg: '将按本局规则核验并应用本次操作。请确认现场凭证与输入准确。', ok: '确认提交' }, () => { P.nav.setState('paused'); P.toast('本局已暂停'); });
  B.fn.dirResume = () => ask({ title: '确认恢复本局', msg: '将按本局规则核验并应用本次操作。请确认现场凭证与输入准确。', ok: '确认提交' }, () => { P.nav.setState('live'); P.toast('本局已继续'); });
  B.fn.dirEnd = () => ask({ title: '结束这场活动？', msg: '结束后不能再核销、不能再改队伍与角色；已产生的结算事实会保留。此操作不可撤销。', ok: '结束活动', cancel: '再想想', danger: true }, () => { P.nav.setState('ended'); P.toast('活动已结束'); });
  B.fn.dirBoard = () => ask({
    title: boardOn ? '隐藏榜单' : '显示榜单',
    msg: boardOn ? '隐藏后玩家将暂时看不到榜单。' : '确认对玩家显示当前榜单？',
    ok: '确认',
  }, () => { boardOn = !boardOn; B.rr(); P.toast(boardOn ? '榜单已对玩家显示' : '榜单已对玩家隐藏'); });
  B.fn.dirOffline = () => ask({ title: '开始离线记录', msg: '先记下当前进度，现场操作写在纸上。恢复网络后先暂停本局，再导入纸质记录。', ok: '开始记录', cancel: '暂不开始' }, () => P.toast('已开始离线记录'));
  B.fn.dirCopy = () => { B.copy('参与玩家 24\n完赛队伍 6\n平均用时 1:14', '复盘数据已复制'); P.haptic('success'); };

  document.addEventListener('input', (e) => {
    const t = e.target.closest('[data-bccount]');
    if (!t) return;
    const n = document.querySelector('[data-bcn]');
    if (n) n.textContent = t.value.length + '/50';
  });
})(window.Proto);
