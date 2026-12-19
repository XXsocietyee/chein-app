/* Member lane — play records & growth: character, orient-score, badges (badge-wall), badge-3d,
   growth (growthcenter), leaderboard, video-bounty. */
(function (P) {
  const { ui } = P;
  const M = P.member;
  const I = P.icon;
  const esc = P.esc;
  const A = ui.attrs;
  const S = M.store;
  const R = P.r5;
  const L = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh);
  // R5 owner-1219f (direction A): local parts for this file
  if (!document.getElementById('r5-growth-css')) {
    const st = document.createElement('style'); st.id = 'r5-growth-css';
    st.textContent = `
.g5-big{display:flex;align-items:baseline;gap:6px;padding:4px 20px 0}
.g5-big b{font:800 88px/1 var(--sysd);letter-spacing:-2px;font-variant-numeric:tabular-nums;color:var(--ink)}
.g5-big small{font:600 17px var(--sys);color:var(--ink2)}
.g5-kick{display:flex;align-items:center;gap:8px;padding:0 20px;font:600 13px var(--sys);color:var(--accent)}
.g5-kick button{all:unset;cursor:pointer}
.g5-meter{display:flex;flex-direction:column;gap:10px;padding:16px 18px;position:relative}
.g5-meter+.g5-meter::before{content:"";position:absolute;top:0;left:18px;right:0;border-top:.5px solid var(--line)}
.g5-meter .h{display:flex;justify-content:space-between;font-size:17px}.g5-meter .h b{font-weight:600}.g5-meter .h span{color:var(--ink2);font-variant-numeric:tabular-nums}
.g5-bar{height:6px;border-radius:3px;background:rgba(242,235,223,.1);overflow:hidden}.g5-bar i{display:block;height:100%;border-radius:3px;background:var(--accent);transform-origin:left;animation:g5grow .8s var(--ease) both}
@keyframes g5grow{from{transform:scaleX(0)}}
.g5-delta{font:700 17px var(--sysd);font-variant-numeric:tabular-nums}.g5-delta.up{color:var(--jade)}.g5-delta.dn{color:#FF8A7F}
.g5-mini{all:unset;cursor:pointer;font:600 14px var(--sys);color:var(--accent);padding:10px 0 10px 8px}
.g5-mini.off{color:var(--ink3);cursor:default}
.g5-acts{display:flex;justify-content:center;gap:28px;margin:22px 20px 0}
.g5-acts button{all:unset;cursor:pointer;color:var(--ink2);font-size:15px;min-height:44px}
.g5-grid{display:grid;grid-template-columns:repeat(3,1fr);gap:22px 8px;padding:6px 20px 0}
.g5-medal{all:unset;cursor:pointer;display:flex;flex-direction:column;align-items:center;gap:8px;text-align:center;min-width:0}
.g5-medal b{font:600 15px var(--sys);color:var(--ink);margin-top:4px}.g5-medal span{font-size:12px;color:var(--ink2);max-width:100%;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.g5-medal.locked b{color:var(--ink2)}
.g5-medal:active .r5-seal{transform:scale(.94) rotate(var(--r))}
.g5-prog{display:flex;align-items:center;gap:18px;padding:18px 20px 4px}
.g5-prog .t b{display:block;font:700 30px var(--sysd);font-variant-numeric:tabular-nums}.g5-prog .t span{color:var(--ink2);font-size:15px}
.g5-res{display:flex;flex-direction:column;align-items:center;gap:10px;padding:4px 20px 18px;text-align:center}
.g5-pod{display:grid;grid-template-columns:1fr 1.2fr 1fr;align-items:end;gap:8px;padding:22px 20px 6px}
.g5-pod button{all:unset;cursor:pointer;display:flex;flex-direction:column;align-items:center;gap:6px;text-align:center;min-width:0}
.g5-pod .av{width:var(--s);height:var(--s);border-radius:50%;display:grid;place-items:center;color:#fff;font:700 calc(var(--s) * .38) var(--sysd);position:relative}
.g5-pod .av .r5-seal{position:absolute;right:-4px;bottom:-4px}
.g5-pod b{font:600 15px var(--sys);max-width:100%;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.g5-pod span{font-size:13px;color:var(--ink2);font-variant-numeric:tabular-nums}
.g5-no{width:26px;text-align:center;font:700 17px var(--sysd);color:var(--ink2);flex:0 0 auto;font-variant-numeric:tabular-nums}
.g5-av{width:44px;height:44px;border-radius:50%;display:grid;place-items:center;color:#fff;font:700 17px var(--sysd);flex:0 0 auto}
.g5-me{margin-top:12px}.g5-me .r5-item{box-shadow:inset 0 0 0 1.5px rgba(255,111,97,.45);border-radius:26px}
.g5-lbbar{display:flex;flex-direction:column;gap:10px}
.g5-person{display:flex;align-items:center;gap:14px;padding:4px 20px 0}
.g5-person img{width:56px;height:56px;border-radius:50%;object-fit:cover}
.g5-person b{font:700 20px var(--sysd)}.g5-person span{display:block;color:var(--ink2);font-size:14px}
.r5a .member-chipsel button{background:var(--card);color:var(--ink2);border:0}.r5a .member-chipsel button.on{background:var(--ink);color:#1F1A15}
.r5a .member-in,.r5a .member-ta,.r5a-sheet .member-in,.r5a-sheet .member-ta{background:var(--card);border:0;border-radius:14px}
`;
    document.head.appendChild(st);
  }

  /* ============ character · /subpackageMember/character/index ============ */
  const ATTRS = [
    { k: 'stamina', label: '体力', icon: 'm-bolt', color: '#30D158', v: 72, min: 0, max: 100, type: 'bar', scope: '每局重置', desc: '走路、爬楼和夜间任务会消耗体力，补给点可以恢复。' },
    { k: 'courage', label: '勇气', icon: 'star', color: '#FFD60A', v: 3, min: 0, max: 5, type: 'stars', scope: '同主题跨局保留', level: '胆大心细', desc: '决定你能否进入「夜行」支线。' },
    { k: 'clue', label: '线索', icon: 'search', color: '#64A8FF', v: 7, min: 0, max: 20, type: 'number', scope: '每局重置', desc: '解谜时可以用线索换取提示。' },
  ];
  P.page({
    id: 'character', title: '我的角色卡', area: '我的', route: '/subpackageMember/character/index',
    states: ['normal', 'running', 'template', 'loading', 'missing-param', 'signed-out', 'session-changed', 'no-permission', 'unavailable', 'upgrade', 'error'],
    refs: { 'missing-param': 'D12a-character-missing' },
    nav: { title: '', right: [{ icon: 'info', label: '说明', on: { sheet: 'charHelp' } }] },
    // class H: system frame + Form; content = attribute meters (affectui · Usage Meter / bencho · Progress ticks → ProgressView / Gauge)
    sheets: {
      charHelp: () => `<h4>${L('角色卡', 'Character card')}</h4>${R.list([
        { icon: 'm-bolt', tint: '#1F6E5A', title: L('属性随你的选择变化', 'Attributes change with your choices') },
        { icon: 'flag', tint: '#B8281F', title: L('影响支线与结局', 'They unlock branches and endings') },
      ], { cls: 'plain' })}<div style="height:24px"></div>`,
      attr: () => { const a = ATTRS.find((x) => x.k === M.attrK) || ATTRS[0]; return `<h4>${a.label}</h4>${R.stats([{ v: String(a.v), unit: '/ ' + a.max, l: L('当前', 'Now'), raw: true }])}<div class="r5-gap" style="height:16px"></div>${R.kv([[L('保留范围', 'Kept'), a.scope], [L('作用', 'Effect'), a.desc]])}<div style="height:24px"></div>`; },
    },
    render: ({ state }) => {
      const head = `<div class="lt">${L('我的角色卡', 'My character')}</div>`;
      const retry = { label: L('重新加载', 'Reload'), on: { busy: '', 'busy-then': { state: 'normal' } } };
      const box = { loading: () => ui.skeleton('detail'), 'missing-param': () => ui.empty({ icon: 'warn', title: L('链接已失效', 'Link expired'), action: { label: L('返回', 'Back'), on: { back: '' } } }), 'signed-out': () => ui.signedOut({ title: L('登录后查看角色卡', 'Sign in to see your card'), detail: ' ' }).replace('>登录<', `>${L('微信登录', 'Sign in with WeChat')}<`), 'session-changed': () => ui.noPermission({ title: L('登录状态已变更', 'Signed-in account changed'), detail: ' ', action: retry }), 'no-permission': () => ui.noPermission({ title: L('无权查看角色卡', 'You can’t view this card'), detail: L('只能查看自己参与的主题', 'Only topics you played'), action: retry }), unavailable: () => ui.empty({ icon: 'lock', title: L('主题已下架', 'Topic unavailable') }), upgrade: () => ui.empty({ icon: 'warn', title: L('请更新到最新版本', 'Update the app') }), error: () => ui.error({ title: L('角色卡没有加载出来', 'Couldn’t load the card'), label: L('重新加载', 'Reload') }) };
      if (box[state]) return head + box[state]();
      const tpl = state === 'template', run = state === 'running';
      const val = (a) => (tpl ? (a.type === 'stars' ? 1 : a.type === 'bar' ? 100 : 0) : a.v);
      const status = run ? R.badge(R.tone.run, L('本局进行中', 'In play')) : tpl ? R.badge(R.tone.off, L('尚未建卡', 'Not created')) : R.badge(R.tone.ok, L('已建立', 'Created'));
      const hero = `<div class="g5-kick"><button data-push="topic-detail">${L('外滩夜行计划', 'Bund Night Walk')}</button></div><div style="padding:2px 20px 0">${status}</div>
        ${R.stats(ATTRS.map((a) => ({ v: String(val(a)), unit: '/' + a.max, l: a.label, raw: true, on: { mact: 'attr', k: a.k } })), { cols: 3 })}`;
      const meters = `<div class="r5-gt">${L('属性', 'Attributes')}</div><div class="r5-list">${ATTRS.map((a) => { const v = val(a); const pct = Math.round((v - a.min) / (a.max - a.min) * 100);
        return `<button class="r5-item g5-meter" style="display:flex;align-items:stretch" data-mact="attr" data-k="${a.k}"><span class="h"><b>${a.label}</b><span>${v} / ${a.max}</span></span>${a.type === 'stars' ? P.c7.ticks(v, a.max, { label: `${v}/${a.max}` }) : `<span class="g5-bar"><i style="width:${pct}%"></i></span>`}<span class="r5-badge" style="--c:${a.color}"><i></i>${a.scope}</span></button>`; }).join('')}</div>`;
      const story = tpl ? '' : `<div class="r5-gt">${L('本局', 'This run')}</div><div class="r5-list">
          <div class="g5-meter"><span class="h"><b>${L('动量', 'Momentum')}</b><span>${run ? 4 : 2} / 6</span></span>${P.c7.ticks(run ? 4 : 2, 6)}</div>
          <div class="g5-meter"><span class="h"><b>${L('午夜钟声', 'Midnight bell')}</b><span>${run ? 3 : 1} / 4</span></span>${P.c7.ticks(run ? 3 : 1, 4)}</div></div>
        ${R.list([{ seal: '眼', title: L('老城区的眼睛', 'Eyes of the old town'), sub: L('侧面 · 记得每条弄堂的近路', 'Trait · knows every shortcut') }, { seal: '船', title: L('欠了船夫一个人情', 'A favour from the boatman'), sub: L('本局特质 · 码头节点免费过关一次', 'Run trait · one free pass at the docks') }], { title: L('特质', 'Traits') })}`;
      return `${head}${hero}${tpl ? R.cta(L('开始游戏并建卡', 'Play and create card'), { push: 'play-session' }) : ''}${meters}${story}
        <div class="g5-acts"><button data-busy data-busy-then='{"toast":"角色卡已刷新"}'>${L('刷新角色卡', 'Refresh card')}</button></div><div style="height:60px"></div>`;
    },
  });
  M.act.attr = (el) => { M.attrK = el.dataset.k; P.openSheet('attr'); };

  /* ============ orient-score · /subpackageMember/orient-score/index ============ */
  P.page({
    id: 'orient-score', title: '本局计分', area: '我的', route: '/subpackageMember/orient-score/index',
    states: ['normal', 'settled', 'public', 'disputed', 'final', 'choosing', 'pending', 'loading', 'empty', 'missing-param', 'no-permission', 'error', 'board-empty', 'board-error'],
    nav: { title: '' },
    sheets: {
      review: () => { const f = M.osForm || {}; return `<h4>${f.kind === 'DISPUTE' ? '成绩争议' : '计分申诉'}</h4><div class="pad">${f.entry ? R.kv([[L('计分', 'Entry'), esc(f.entry)]], { plain: true }) + '<div style="height:10px"></div>' : ''}${f.kind === 'APPEAL' && !f.entry ? '<label class="small muted">漏记任务的节点编号 *</label><input class="member-in" id="m-os-node" inputmode="numeric" maxlength="19" placeholder="例如 3" style="margin:6px 0 12px">' : ''}<label class="small muted">理由 *</label><textarea class="member-ta" id="m-os-r" maxlength="500" placeholder="说明你的理由" data-mcount="m-os-c" style="margin-top:6px"></textarea><div class="member-count" id="m-os-c">0/500</div><div class="member-hint err" id="m-os-h"></div><div style="height:10px"></div><button class="btn primary" data-mact="osSubmit">提交</button></div>`; },
    },
    // class H: NRC activity detail — one big number, breakdown grid, result chain as a timeline (affectui · Workflow Run
    // Timeline → List rows with state symbols), board rows 68 pt with tappable people (kobra · Item → NavigationLink rows)
    render: ({ state }) => {
      const head = `<div class="lt">${L('本局计分', 'Score')}</div>`;
      const retry = { label: L('重新读取', 'Reload'), on: { busy: '', 'busy-then': { state: 'normal' } } };
      if (state === 'loading') return head + ui.skeleton('detail');
      if (state === 'missing-param') return head + ui.empty({ icon: 'warn', title: L('链接已失效', 'Link expired'), action: { label: L('返回', 'Back'), on: { back: '' } } });
      if (state === 'no-permission') return head + ui.noPermission({ title: L('请登录本人账号', 'Sign in with your own account'), detail: ' ', action: retry });
      if (state === 'empty') return head + R.empty({ seal: '局', title: L('还没有对局', 'No runs yet'), sub: L('完成一局定向后再来', 'Finish a run first'), action: { t: L('去漫游', 'Explore'), on: { tab: 'roam' } } });
      if (state === 'error') return head + ui.error({ title: L('计分没有加载出来', 'Couldn’t load the score'), label: L('重新读取', 'Reload') });
      if (state === 'choosing') return `${head}${R.list([['外滩夜行 · 进行中', 'Bund Night Walk · in play', '12月10日 19:32', 'Dec 10, 19:32', 's1', 'run'], ['外滩夜行 · 已结束', 'Bund Night Walk · ended', '12月6日 19:30', 'Dec 6, 19:30', 's0', 'ok']].map(([zh, en, t, te, id, tone]) => ({ seal: '局', title: L(zh, en), badge: [tone, tone === 'run' ? L('进行中', 'In play') : L('已结束', 'Ended')], sub: L(t, te), on: { state: 'normal', mact: 'osPick', id } })), { title: L('选择对局', 'Choose a run') })}`;
      // 12-19 v4 results chain: 结算 → 公示 → 争议 → 我的申诉 (公示期内名次写「暂列」)
      const chainState = state === 'final' ? 'final' : state === 'disputed' || S.osDispute ? 'disputed' : state === 'public' || state === 'settled' || S.osSettled ? 'public' : 'settle';
      if (state === 'public' || state === 'disputed' || state === 'final') S.osSettled = true;
      const settled = state === 'settled' || S.osSettled;
      const cur = { settle: 0, public: 1, disputed: 2, final: 3 }[chainState];
      const stOf = (i) => (i < cur || chainState === 'final' ? 'done' : i === cur ? 'run' : 'todo');
      const chain = `${R.sec(L('成绩流程', 'Result'), cur ? { t: L('我的申诉', 'My appeals'), on: { push: 'appeal' } } : null)}${R.tl([
        { st: stOf(0), g: '算', t: L('结算', 'Settle'), sub: chainState === 'settle' ? L('还有 1 项任务在审核', '1 task still in review') : '', meta: settled ? '12-10 21:05' : '' },
        { st: stOf(1), g: '示', t: L('公示', 'Public notice'), sub: chainState === 'public' ? L('暂列第 2 名', 'Provisional rank 2') : '', meta: L('截止 12-13 21:05', 'until 12-13 21:05') },
        { st: chainState === 'disputed' ? 'run' : chainState === 'final' ? 'done' : 'todo', g: '议', t: L('争议', 'Dispute'), sub: chainState === 'disputed' ? L('复核中，名次暂列', 'In review · rank provisional') : chainState === 'final' ? L('已采纳 · 补记 +10', 'Accepted · +10 added') : '' },
        { st: chainState === 'final' ? 'done' : 'todo', g: '终', t: L('最终名次', 'Final rank'), sub: chainState === 'final' ? L('第 2 名', 'Rank 2') : '' },
      ])}`;
      const appeals = (S.osAppeals || []);
      const tl = [['到点打卡', 'Check-in', '+20', '老码头', 'Old Pier', '19:41'], ['谜题解答', 'Puzzle', '+30', '外白渡桥', 'Garden Bridge', '20:02'], ['照片任务', 'Photo task', '+15', '邮政大楼', 'Post Office', '20:25'], ['超时', 'Over time', '-5', '第 3 站', 'Stop 3', '20:31']];
      const hero = `<div class="g5-kick"><button data-push="topic-detail">${L('外滩夜行 · 12月10日', 'Bund Night Walk · Dec 10')}</button></div>
        <div class="g5-big"><b>${P.c7.roll('60')}</b><small>${L('分', 'pts')}</small></div><div style="padding:6px 20px 0">${settled ? R.badge(R.tone.ok, chainState === 'final' ? L('最终', 'Final') : L('已结算 · 暂列第 2', 'Settled · provisional 2nd')) : R.badge(R.tone.run, L('进行中', 'In play'))}</div>
        ${R.stats([{ v: '+20', l: L('打卡', 'Check-in'), raw: true }, { v: '+30', l: L('解谜', 'Puzzles'), raw: true }, { v: '+15', l: L('任务', 'Tasks'), raw: true }, { v: '−5', l: L('时间', 'Time'), raw: true }], { cols: 4 })}`;
      const pending = state === 'pending' ? `<div class="r5-gt">${L('同步任务', 'Sync')}</div>${R.list([
        { icon: 'clock', tint: '#7A5E0E', title: L('上一步还在确认中', 'Last step still confirming'), badge: ['wait', L('确认中', 'Confirming')] },
        { icon: 'check', tint: '#1F6E5A', title: L('查看结果', 'Check result'), on: { busy: '', 'busy-then': { state: 'normal', toast: '已确认：同步完成' } } },
        { icon: 'm-refresh', tint: '#4A3F35', title: L('继续同步', 'Continue sync'), on: { dialog: { title: '接着同步刚才的任务', msg: '已经算过的分不会重复计。', ok: '继续同步', then: { state: 'normal', toast: '同步完成' } } } },
        { icon: 'person', tint: '#4A3F35', title: L('请人工核对', 'Ask for a manual check'), on: { dialog: { title: '提交人工核对', msg: '交给计分审核人员核对，不会重放原操作。', ok: '确认提交', then: { toast: '已登记人工核对' } } } },
      ])}` : '';
      const result = settled ? `${R.sec(L('结算', 'Settlement'))}${R.kv([[L('积分', 'Points'), '+60'], [L('探索值', 'Explore'), '+120'], [L('结算时间', 'Settled'), '2026-12-10 21:05']])}` : '';
      const board = `${R.sec(L('本场榜单', 'Leaderboard'), { t: L('完整榜单', 'Full board'), on: { push: 'leaderboard' } })}${state === 'board-error' ? R.empty({ icon: 'wifioff', title: L('榜单没加载出来', 'Couldn’t load the board'), action: { t: L('重试', 'Retry'), on: { mact: 'osBoard' } } }) : state === 'board-empty' ? R.empty({ icon: 'm-trophy', title: L('本场暂无成绩', 'No results yet') }) : M.osBoard ? `<div class="r5-list">${[['1', '城市漫游者', 'City Rover', '城', '#5B7BE8', 88, '1:12:04'], ['2', '我', 'Me', '我', '#B8281F', 60, '1:31:40', 1], ['3', '街巷观察员', 'Lane Watcher', '街', '#3FA27A', 52, '1:40:11']].map(([r, n, ne, g, c, sc, t, me]) => `<button class="r5-item"${me ? ' style="background:rgba(255,111,97,.08)"' : ''} data-push="${me ? 'user-profile' : 'user-profile'}"${A({ params: { id: me ? 'self' : 'u' + r } })}><span class="g5-no">${r}</span><span class="g5-av" style="background:${c}">${L(g, ne[0])}</span><span class="r5-it"><b>${L(n, ne)}</b><span class="r5-is">${t}</span></span><span class="r5-iv">${sc}</span>${I('chev', 13).replace('<svg', '<svg class="r5-chev"')}</button>`).join('')}</div><div class="r5-gf">${chainState === 'final' ? L('最终名次', 'Final rank') : L('公示期内名次为暂列', 'Ranks are provisional during notice')}</div>` : `<div class="r5-list">${R.item({ icon: 'm-trophy', tint: '#7A5E0E', title: L('看本场榜单', 'See this run’s board'), on: { mact: 'osBoard' } })}</div>`}`;
      const timeline = `${R.sec(L('计分明细', 'Score log'), { t: L('申诉漏记', 'Missing task'), on: { mact: 'osAppeal' } })}<div class="r5-list">${tl.map(([d, de, delta, w, we, at], i) => `<div class="r5-item"><span class="g5-delta ${delta[0] === '-' ? 'dn' : 'up'}" style="width:40px">${delta.replace('-', '−')}</span><span class="r5-it"><b>${L(d, de)}</b><span class="r5-is">${L(w, we)} · ${at}</span></span>${appeals.includes(i) ? R.badge(R.tone.wait, L('申诉中', 'Appealing')) : `<button class="g5-mini" data-mact="osAppeal" data-i="${i}" data-entry="${esc(d + ' ' + delta)}">${L('申诉', 'Appeal')}</button>`}</div>`).join('')}</div>`;
      const disputeRow = chainState === 'final' ? { icon: 'flag', tint: '#1F6E5A', title: L('成绩争议', 'Result dispute'), badge: ['ok', L('已采纳', 'Accepted')], on: { push: 'appeal' } }
        : !settled ? { icon: 'flag', tint: '#4A3F35', title: L('成绩争议', 'Result dispute'), sub: L('公示期内可提出', 'During public notice') }
          : S.osDispute || state === 'disputed' ? { icon: 'flag', tint: '#7A5E0E', title: L('成绩争议', 'Result dispute'), badge: ['wait', L('处理中', 'In review')], sub: S.osDispute || L('第 3 站照片任务未计分', 'Stop 3 photo not scored'), on: { push: 'appeal' } }
            : { icon: 'flag', tint: '#B8281F', title: L('提出成绩争议', 'Dispute the result'), sub: L('截止 12-13 21:05', 'Until 12-13 21:05'), on: { mact: 'osDispute' } };
      const reviews = `<div class="r5-gt">${L('申诉与争议', 'Appeals and disputes')}</div><div class="r5-list">${R.item({ icon: 'warn', tint: appeals.length ? '#7A5E0E' : '#4A3F35', title: L('计分申诉', 'Score appeals'), badge: appeals.length ? ['wait', L(`${appeals.length} 条处理中`, `${appeals.length} in review`)] : null, sub: appeals.length ? '' : L('暂无', 'None'), on: appeals.length ? { push: 'appeal' } : null })}${R.item(disputeRow)}</div>`;
      const settle = settled ? '' : R.cta(L('结算本局', 'Settle this run'), { dialog: { title: '结算本局成绩', msg: '按已记录的成绩结算。', ok: '确认提交', then: { mact: 'osSettle' } } }, { two: true, second: { t: L('同步任务', 'Sync tasks'), on: { dialog: { title: '同步已通过任务', msg: '已结算的对局不再入账。', ok: '确认提交', then: { state: 'pending' } } } } });
      return `${head}${hero}${pending}${chain}${result}${board}${timeline}${reviews}
        <div class="g5-acts"><button data-busy data-busy-then='{"toast":"计分已刷新"}'>${L('刷新', 'Refresh')}</button><button data-state="choosing">${L('其他对局', 'Other runs')}</button></div>${settle}<div style="height:${settled ? 60 : 20}px"></div>`;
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
    osCommit: () => { if (M.osForm.kind === 'DISPUTE') { S.osDispute = M.osReason; if (M.appeals && !M.appeals.some((a) => a.id === 'pd')) M.appeals.unshift({ id: 'pd', title: '成绩争议', en: ['Result dispute', 'Bund Night Walk · Dec 10'], sub: '外滩夜行 · 12月10日', decided: false, session: 's1' }); setTimeout(() => P.nav.setState('disputed'), 40); return; } else S.osAppeals = (S.osAppeals || []).concat([M.osForm.i != null && M.osForm.i !== undefined ? +M.osForm.i : 99]); setTimeout(() => M.rerender(), 40); },
  });

  const RAR = { '普通': ['off', 'Common'], '稀有': ['info', 'Rare'], '史诗': ['wait', 'Epic'], '限定': ['run', 'Limited'] };
  const rarB = (r) => R.badge(R.tone[(RAR[r] || RAR['普通'])[0]], L(r, (RAR[r] || RAR['普通'])[1]));
  const sealOf = (b, z, i) => R.seal(b.g, { z, rot: [-5, 3, -2, 6][(i || 0) % 4], off: !!b.locked, gold: !b.locked && b.rar !== '普通', drop: !b.locked, i });
  /* ============ badges · /subpackageP3/pages/badge-wall/index/index ============ */
  P.page({
    id: 'badges', title: '收集册', area: '我的', route: '/subpackageP3/pages/badge-wall/index/index',
    states: ['normal', 'empty', 'loading', 'error', 'partial', 'signed-out'],
    refs: { normal: 'B66-badge-wall-webgl-real', empty: 'B67-badge-wall-empty' },
    nav: { title: '', clear: true, right: [{ icon: 'share', label: '分享', on: { sheet: 'share' } }] },
    // class H: seal art grid (A signature: every badge is a seal; rare+ in gold), stamp-drop motion (transitions.dev ·
    // Number pop-in → seal drop, DESIGN-DIRECTION §6 "stamp" spring); progress = one ring (bencho · Arc ring → Gauge)
    sheets: {
      badge: () => { const b = M.curBadge || M.badges[0].items[0]; return `<div class="g5-res">${sealOf(b, 112, 0)}<h1 class="r5-moment" style="font-size:28px;margin-top:8px">${esc(b.n)}</h1>${rarB(b.rar)}<p class="r5-sub">${esc(b.desc)}</p></div>${R.kv([[L('获得时间', 'Earned'), b.locked ? L('未点亮', 'Locked') : b.t], [b.locked ? L('如何点亮', 'How to earn') : L('获得条件', 'Condition'), esc(b.cond)]])}<div class="pad gap8" style="margin-top:18px">${b.locked ? `<button class="btn primary" data-close data-tab="roam">${L('去点亮', 'Go earn it')}</button>` : `<button class="btn primary" data-close data-push="badge-3d"${A({ params: { n: b.n } })}>${L('查看 3D 徽章', 'View in 3D')}</button><button class="btn secondary" data-sheet="share">${L('分享', 'Share')}</button>`}</div><div style="height:20px"></div>`; },
    },
    render: ({ state }) => {
      const head = `<div class="lt">${L('收集册', 'Collection')}</div>${ui.seg([L('勋章', 'Badges'), L('邮票', 'Stamps'), L('藏品', 'Items')], 0, 'alb')}`;
      if (state === 'signed-out') return head + ui.error({ icon: 'person', title: L('登录后查看勋章', 'Sign in to see your badges'), detail: ' ', label: L('登录', 'Sign in'), on: { push: 'login' } });
      const medal = (() => {
        if (state === 'loading') return `<div style="height:20px"></div><div class="g5-grid">${'<div class="g5-medal"><div class="sk" style="width:72px;height:72px;border-radius:10px"></div><div class="sk" style="width:56px;height:14px"></div></div>'.repeat(6)}</div>`;
        if (state === 'error') return ui.error({ title: L('勋章没有加载出来', 'Couldn’t load badges') });
        if (state === 'partial') return ui.error({ title: L('部分勋章没有加载出来', 'Some badges didn’t load') });
        if (state === 'empty') return R.empty({ seal: '场', title: L('还没有勋章', 'No badges yet'), sub: L('第一次打卡点亮「开始在场」', 'Your first check-in earns one'), action: { t: L('去探索', 'Explore'), on: { tab: 'roam' } } });
        const all = M.badges.flatMap((g) => g.items); const n = all.filter((b) => !b.locked).length;
        let idx = 0;
        return `<div class="g5-prog">${P.c7.ring(n, all.length, { color: '#FF6F61', r: 30, sw: 7, label: String(n) })}<span class="t"><b>${n} / ${all.length}</b><span>${L('已点亮', 'earned')}</span></span></div>
          ${M.badges.map((g) => `${R.sec(L(g.group, { 城市探索: 'City', 社交与俱乐部: 'Social and clubs', 节日限定: 'Seasonal' }[g.group] || g.group))}<div class="g5-grid">${g.items.map((b) => `<button class="g5-medal${b.locked ? ' locked' : ''}" data-mact="badge" data-n="${esc(b.n)}" aria-label="${esc(b.n)}">${sealOf(b, 72, idx++)}<b>${esc(b.n)}</b><span>${b.locked ? esc(b.cond) : esc(b.t)}</span></button>`).join('')}</div>`).join('')}<div style="height:60px"></div>`;
      })();
      return `${head}${ui.pane('alb', 0, medal)}${ui.pane('alb', 1, `<div class="r5-gap"></div>${R.list([{ seal: '邮', title: L('城市邮票', 'City stamps'), sub: L('6 枚 · 上海 4 · 杭州 1 · 苏州 1', '6 · Shanghai 4 · Hangzhou 1 · Suzhou 1'), on: { push: 'city-stamp' } }])}`)}${ui.pane('alb', 2, `<div class="r5-gap"></div>${R.list([{ seal: '藏', title: L('藏品', 'Items'), sub: L('3 件 · 铜钥匙 · 胶片盒 · 夜行灯', '3 · brass key · film tin · night lamp'), on: { push: 'roam-passport' } }])}`)}`;
    },
  });
  M.act.badge = (el) => { M.curBadge = M.badges.flatMap((g) => g.items).find((b) => b.n === el.dataset.n); P.openSheet('badge'); };

  /* ============ badge-3d · /subpackageP3/pages/badge-3d/index ============ */
  P.page({
    id: 'badge-3d', title: '徽章', area: '我的', route: '/subpackageP3/pages/badge-3d/index',
    states: ['normal', 'loading', 'fallback', 'missing-param'],
    nav: { title: '徽章', right: [{ icon: 'share', label: '分享', on: { sheet: 'share' } }] },
    // class C (3D collectible, RealityKit in native) inside system chrome: name in the A display face, two actions
    render: ({ state, params }) => {
      if (state === 'missing-param') return ui.empty({ icon: 'warn', title: L('链接已失效', 'Link expired'), action: { label: L('返回', 'Back'), on: { back: '' } } });
      const b = M.badges.flatMap((g) => g.items).find((x) => x.n === params.n) || M.badges[0].items[2];
      const status = state === 'loading' ? L('正在准备', 'Preparing…') : state === 'fallback' ? L('静态预览', 'Still preview') : L('拖动转动', 'Drag to turn');
      return `<div class="member-3d${state === 'fallback' ? ' fallback' : ''}" data-b3d>${state === 'loading' ? '<span class="member-spin"></span>' : `<div class="coin"><div class="face" translate="no" data-no-tr>${b.g}</div><div class="face back">${esc(b.n)}<br>${esc(b.t || '')}</div></div>`}</div>
        <div class="g5-res"><h1 class="r5-moment">${esc(b.n)}</h1><span>${rarB(b.rar)} <span class="r5-badge" style="--c:transparent">${esc(b.t || L('未点亮', 'Locked'))}</span></span><span class="r5-gf" style="margin:4px 0 0">${status}</span></div>
        <div class="r5-cta two" style="position:static;background:none"><button class="btn secondary" data-mact="b3dFlip">${L('翻面', 'Flip')}</button><button class="btn primary" data-sheet="share">${L('分享', 'Share')}</button></div>`;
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

  /* ============ growth · /subpackageP3/pages/growthcenter/index/index ============
     No growth screenshot was captured. Layout and copy follow growthcenter/index.wxml.
     normal/empty are the new-player shell (score 0, footprint hidden, no badges).
     The account's real score, rank, and badge rows were not in any shot, so they are not invented. */
  if (!document.getElementById('gc-xcx-css')) {
    const st = document.createElement('style'); st.id = 'gc-xcx-css';
    st.textContent = '.gc-card{display:flex;align-items:center;justify-content:space-between;margin:0 16px;min-height:48px;gap:12px}.gc-person{display:flex;align-items:center;gap:12px;min-width:0}.gc-person img{width:48px;height:48px;border-radius:999px;object-fit:cover;background:#2c2c2e}.gc-line{display:flex;align-items:center;gap:8px}.gc-score{font:600 36px/48px var(--sysd);font-variant-numeric:tabular-nums}.gc-line small{color:var(--ink2);font-size:14px;font-weight:400}.gc-sk{width:92px;height:42px;border-radius:8px;background:#2c2c2e}.gc-rank{display:flex;align-items:center;justify-content:space-between;width:calc(100% - 32px);margin:16px 16px 0;height:48px;padding:0 16px;border:0;border-radius:16px;background:#1c1c1e;color:inherit;font:400 14px var(--sys);cursor:pointer}.gc-rank em{font-style:normal;display:flex;align-items:center;gap:4px;color:var(--ink2);font-size:12px}.gc-sec{display:flex;align-items:center;justify-content:space-between;margin:32px 16px 12px;min-height:26px}.gc-sec h3{margin:0;font:700 18px/26px var(--sysd)}.gc-box{margin:0 16px;border-radius:16px;background:#1c1c1e;overflow:hidden}.gc-row{display:flex;align-items:center;justify-content:space-between;height:44px;padding:0 16px}.gc-row span{color:var(--ink2);font-size:14px}.gc-row b{font:600 20px/26px var(--sysd);font-variant-numeric:tabular-nums}.gc-row i{display:block;height:10px;border-radius:4px;background:#2c2c2e}.gc-row i:first-child{width:70px}.gc-row i:last-child{width:48px}.gc-empty{margin:0 16px;padding:16px;border-radius:16px;background:#1c1c1e;display:flex;flex-direction:column;align-items:flex-start;gap:12px}.gc-empty .hd{display:flex;align-items:center;gap:8px;font:500 14px/22px var(--sys)}.gc-bsk{height:44px;margin:16px;border-radius:8px;background:#2c2c2e}';
    document.head.appendChild(st);
  }
  const GC_STATS = ['探索值', '徽章', '完成主题', '累计距离'];
  P.page({
    id: 'growth', title: '成长中心', area: '我的', route: '/subpackageP3/pages/growthcenter/index/index',
    states: ['normal', 'loading', 'empty', 'error', 'signed-out', 'no-permission'],
    refs: {},
    nav: { title: '' },
    // class H: NRC profile summary — one big number (score), stats grid, board row, badges (empty = ContentUnavailableView)
    render: ({ state }) => {
      const head = `<div class="lt">${L('成长中心', 'Growth')}</div>`;
      if (state === 'signed-out') return head + ui.signedOut({ title: L('登录后查看成长记录', 'Sign in to see your growth'), detail: ' ' });
      if (state === 'no-permission') return head + ui.noPermission({ title: L('当前身份不能查看', 'Not available for this account'), detail: ' ', action: { label: L('刷新', 'Refresh'), on: { busy: '', 'busy-then': { state: 'normal' } } } });
      const ld = state === 'loading', er = state === 'error';
      const big = ld ? '<div class="sk" style="width:120px;height:80px;margin:4px 20px 0"></div>' : `<div class="g5-big"><b>${er ? '—' : P.c7.roll('0')}</b><small>${L('积分', 'points')}</small></div>`;
      const person = `<button class="g5-person" style="all:unset;cursor:pointer;display:flex;align-items:center;gap:14px;padding:0 20px" data-push="user-profile"${A({ params: { id: 'self' } })}><img src="assets/avatar.jpg" alt=""><span><b>${L('阿柚', 'Ayou')}</b><span>${L('新玩家', 'New player')}</span></span></button>`;
      const stats = ld ? `<div class="r5-stats" style="--cols:4">${GC_STATS.map(() => '<div class="r5-stat"><div class="sk" style="height:30px;width:40px"></div><div class="sk" style="height:12px;width:48px;margin-top:6px"></div></div>').join('')}</div>`
        : R.stats([{ v: er ? '—' : '0', l: L('探索值', 'Explore'), raw: true }, { v: er ? '—' : '0', l: L('徽章', 'Badges'), raw: true, on: { push: 'badges' } }, { v: er ? '—' : '0', l: L('完成主题', 'Topics'), raw: true }, { v: er ? '—' : '0', unit: 'km', l: L('累计距离', 'Distance'), raw: true }], { cols: 4 });
      const board = `<div class="r5-gap"></div>${R.list([{ icon: 'm-trophy', tint: '#7A5E0E', title: L('总积分榜', 'Points board'), sub: ld || er ? '' : L('完成一局即可上榜', 'Finish a run to join'), on: { push: 'leaderboard' } }])}`;
      const badges = `${R.sec(L('我的徽章', 'My badges'), { t: L('收集册', 'Collection'), on: { push: 'badges' } })}${ld ? '<div class="pad"><div class="sk" style="height:120px;border-radius:26px"></div></div>' : er ? R.empty({ icon: 'wifioff', title: L('成长数据没有加载出来', 'Couldn’t load your growth'), action: { t: L('重试', 'Retry'), on: { busy: '', 'busy-then': { state: 'error' } } } }) : R.empty({ seal: '场', title: L('还没有点亮徽章', 'No badges yet'), action: { t: L('去探索', 'Explore'), on: { tab: 'home' } } })}`;
      return `${head}${person}${big}${stats}${board}${badges}<div style="height:60px"></div>`;
    },
  });

  /* ============ leaderboard · /subpackageP3/pages/growthcenter/leaderboard/index ============ */
  P.page({
    id: 'leaderboard', title: '完整排行榜', area: '我的', route: '/subpackageP3/pages/growthcenter/leaderboard/index',
    states: ['normal', 'total', 'loading', 'empty', 'error', 'error-net', 'error-incomplete', 'no-permission'],
    refs: { normal: 'B71-leaderboard-week', total: 'B72-leaderboard-all', empty: 'B74-leaderboard-empty', error: 'B75-leaderboard-error' },
    nav: { title: '' },
    // class H: Picker(.segmented) 周榜/总榜 + filter chips (kobra · Filter Chips → Toggle .button), podium of three
    // (affectui · Stat Card), rows 68 pt → NavigationLink to the person (kobra · Item), my row pinned
    render: ({ state }) => {
      const total = state === 'total';
      const head = `<div class="lt">${L('排行榜', 'Leaderboard')}</div><div class="g5-lbbar"><div class="seg" data-seg><span class="thumb"></span><button class="${total ? '' : 'sel'}" data-state="normal">${L('周榜', 'Week')}</button><button class="${total ? 'sel' : ''}" data-state="total">${L('总榜', 'All time')}</button></div><div class="chips"><button class="${M.lbExp ? '' : 'sel'}" data-mact="lbMetric" data-v="0">${L('积分', 'Points')}</button><button class="${M.lbExp ? 'sel' : ''}" data-mact="lbMetric" data-v="1">${L('成长', 'Growth')}</button></div></div>`;
      const reload = L('重新加载', 'Reload');
      if (state === 'loading') return head + `<div class="g5-pod">${'<div style="display:flex;flex-direction:column;align-items:center;gap:8px"><div class="sk" style="width:64px;height:64px;border-radius:50%"></div><div class="sk" style="width:60px;height:12px"></div></div>'.repeat(3)}</div>${ui.skeleton('list')}`;
      if (state === 'empty') return head + R.empty({ icon: 'm-trophy', title: L('还没有人上榜', 'No one here yet'), sub: L('完成一次探索即可上榜', 'Finish a run to join'), action: { t: L('去探索', 'Explore'), on: { tab: 'roam' } } });
      if (state === 'error') return head + ui.error({ title: L('排行榜没有加载出来', 'Couldn’t load the board'), detail: ' ', label: reload });
      if (state === 'error-net') return head + ui.error({ title: L('网络异常', 'No connection'), detail: L('检查网络后重试', 'Check your connection'), label: reload });
      if (state === 'error-incomplete') return head + ui.error({ title: L('排行榜没有加载完', 'Board didn’t finish loading'), detail: ' ', label: reload });
      if (state === 'no-permission') return head + ui.noPermission({ title: L('当前内容无法查看', 'Not available'), detail: ' ', action: { label: L('返回', 'Back'), on: { back: '' } } });
      const B = M.board[total ? 'total' : 'week']; const unit = M.lbExp ? 'EXP' : L('分', 'pts');
      const EN = { 城市漫游者: 'City Rover', 街巷观察员: 'Lane Watcher', 黄昏骑行者: 'Dusk Rider', 河岸记录者: 'Riverbank Notes', 夜行地图册: 'Night Atlas', 一颗橙: 'An Orange', 阿柚: 'Ayou' };
      const nm = (n) => L(n, EN[n] || n); const gl = (r) => L(r[1], (EN[r[0]] || r[0])[0]);
      const rows = B.point.map((r) => [r[0], r[1], r[2], M.lbExp ? Math.round(r[3] * 1.7) : r[3]]);
      const fmt = (n) => n.toLocaleString('en-US');
      const pod = [rows[1], rows[0], rows[2]].map((r, i) => { const rk = [2, 1, 3][i]; const sz = rk === 1 ? 84 : 64; return `<button data-push="user-profile"${A({ params: { id: 'u' + (rk + 2) } })}><span class="av" style="--s:${sz}px;background:${r[2]}">${gl(r)}${R.seal(String(rk), { z: rk === 1 ? 28 : 24, rot: -6, gold: rk === 1 })}</span><b>${esc(nm(r[0]))}</b><span>${fmt(r[3])} ${unit}</span></button>`; }).join('');
      const row = (no, r, on, me) => `<button class="r5-item" data-push="${on}"${A({ params: { id: me ? 'self' : 'u5' } })}><span class="g5-no"${me ? ' style="color:var(--accent)"' : ''}>${no}</span><span class="g5-av" style="background:${r[2]}">${me ? L('我', 'Me') : gl(r)}</span><span class="r5-it"><b>${me ? L('我', 'Me') : esc(nm(r[0]))}</b></span><span class="r5-iv">${fmt(r[3])} ${unit}</span>${I('chev', 13).replace('<svg', '<svg class="r5-chev"')}</button>`;
      return `${head}<div class="g5-pod">${pod}</div><div class="r5-gap" style="height:16px"></div><div class="r5-list">${rows.slice(3).map((r, i) => row(i + 4, r, 'user-profile')).join('')}</div>
        <div class="r5-list g5-me">${row(B.me[0], ['', '', '#B8281F', M.lbExp ? Math.round(B.me[1] * 1.7) : B.me[1]], 'growth', true)}</div><div style="height:60px"></div>`;
    },
  });
  M.act.lbMetric = (el) => { M.lbExp = el.dataset.v === '1'; M.rerender(); };

  /* ============ video-bounty · /subpackageA/pages/video-bounty/index ============ */
  const PLATFORMS = [['tiktok', 'TikTok', /tiktok\.com\/.+\/video\/\d+/], ['reels', 'Instagram Reels', /instagram\.com\/reels?\/[\w-]+/], ['youtube', 'YouTube', /(youtube\.com\/(watch\?v=|shorts\/)|youtu\.be\/)[\w-]+/]];
  const SUBS0 = [{ id: 'v1', p: 'TikTok', st: '已通过', url: 'https://www.tiktok.com/@cy/video/7312', win: '统计窗口 2026.12.01 – 2026.12.31', cancel: false }, { id: 'v2', p: 'YouTube', st: '未通过', url: 'https://youtube.com/shorts/aB3k', note: '视频未出现主题打卡点', appeal: true }, { id: 'v3', p: 'Instagram Reels', st: '审核中', url: 'https://instagram.com/reel/Cx9', cancel: true }];
  P.page({
    id: 'video-bounty', title: '视频悬赏', area: '我的', route: '/subpackageA/pages/video-bounty/index',
    states: ['normal', 'missing-param', 'submitting', 'loading', 'empty', 'error', 'signed-out', 'invalid', 'submit-error', 'appeal'],
    refs: { 'missing-param': 'F300-video-bounty-missing-param', error: 'F300-video-bounty-missing-param' },
    nav: { title: '', right: [{ icon: 'info', label: '规则', on: { sheet: 'vbRules' } }] },
    sheets: {
      vbRules: () => `<h4>${L('规则', 'Rules')}</h4>${R.list([
        { icon: 'm-video', tint: '#B8281F', title: L('公开发布主题路线短视频', 'Post a public short of the route') },
        { icon: 'm-link', tint: '#4A3F35', title: L('提交视频页链接', 'Submit the video page link') },
        { icon: 'm-trophy', tint: '#7A5E0E', title: L('按统计窗口内有效播放计', 'Paid on valid plays in the window') },
        { icon: 'm-dice', tint: '#1F6E5A', title: L('多平台同一视频填同一分组', 'Same video on several platforms: same group') },
      ], { cls: 'plain' })}<div style="height:24px"></div>`,
      vbAppeal: () => `<h4>申诉</h4><div class="pad"><textarea class="member-ta" id="m-vb-appeal" maxlength="200" placeholder="说明理由" aria-label="说明理由"></textarea><div class="member-hint err" id="m-vb-appeal-h" hidden>请填写申诉说明</div><div style="height:12px"></div><button class="btn primary" data-mact="vbAppealSend">提交</button></div>`,
    },
    render: ({ state }) => {
      // hidden in v1 (OWNER-DECISIONS-1219 #8); kept reachable for review, light A restyle only
      const head = `<div class="lt">${L('视频悬赏', 'Video bounty')}</div>`;
      if (state === 'signed-out') return head + ui.signedOut({ detail: L('登录后投稿', 'Sign in to submit') });
      if (!S.bounty.subs) S.bounty.subs = SUBS0.slice();
      const campaign = state !== 'missing-param';
      const form = campaign ? `<div class="r5-card"><div class="between"><b style="font:600 17px var(--sys)">外滩夜行 · 12 月视频征集</b>${R.badge(R.tone.ok, L('进行中', 'Open'))}</div>${R.stats([{ v: '¥8', l: L('每千次有效播放', 'per 1,000 plays'), raw: true }, { v: '¥400', l: L('单条上限', 'cap per video'), raw: true }], { cols: 2 })}<div style="height:14px"></div>
          <div class="member-chipsel" style="padding:0;margin-bottom:12px">${PLATFORMS.map(([k, l]) => `<button class="${S.bounty.platform === k ? 'on' : ''}" data-mact="vbPlat" data-v="${k}">${l}</button>`).join('')}</div>
          <input class="member-in" id="m-vb-url" placeholder="视频页链接" maxlength="512" data-minput="vbUrl" inputmode="url" value=""><div class="member-hint${state === 'invalid' || state === 'submit-error' ? ' err' : ''}" id="m-vb-h">${state === 'invalid' ? '请填写视频链接' : state === 'submit-error' ? '结果待确认，请刷新' : '只支持 https 公开链接'}</div>
          <input class="member-in" id="m-vb-g" placeholder="原视频分组（选填）" maxlength="64" style="margin-top:10px">
          <div style="height:12px"></div><button class="btn primary${state === 'submitting' ? ' busy' : ''}" id="m-vb-ok" disabled data-mact="vbSubmit">${state === 'submitting' ? '' : '提交投稿'}</button></div>` : '';
      const subs = state === 'loading' ? ui.skeleton('list') : state === 'error' ? ui.error({ title: '读取失败' }) : state === 'empty' || !S.bounty.subs.length ? ui.empty({ icon: 'm-video', title: '还没有投稿' })
        : `<div class="group">${S.bounty.subs.map((s) => `<div class="member-row" style="cursor:default"><div class="main"><b>${esc(s.p)} <span style="margin-left:6px">${R.badge(R.tone[{ 已通过: 'ok', 未通过: 'bad', 审核中: 'wait', 已提交: 'wait', 申诉中: 'wait', 已取消: 'off' }[s.st] || 'off'], s.st)}</span></b><span style="word-break:break-all"><button class="link small" data-toast="已复制链接">${esc(s.url)}</button></span>${s.win ? `<span>${esc(s.win)}</span>` : ''}${s.note ? `<span>${esc(s.note)}</span>` : ''}</div><div class="gap8">${s.appeal ? `<button class="btn secondary small" data-mact="vbAppealOpen" data-id="${esc(s.id)}">申诉</button>` : ''}${s.cancel ? `<button class="btn danger small" style="height:34px;width:auto;padding:0 14px" data-dialog='${esc(JSON.stringify({ title: '取消投稿', msg: '取消后这条投稿不再参与悬赏', danger: true, ok: '取消投稿', cancel: '保留', then: { mact: 'vbCancel', id: s.id, toast: '已取消' } }))}'>取消投稿</button>` : ''}</div></div>`).join('')}</div>`;
      const acc = state === 'loading' ? ui.skeleton('list') : state === 'error' ? ui.error({ title: '读取失败' }) : state === 'empty' ? ui.empty({ icon: 'tray', title: '还没有应计记录' })
        : `<div class="group">${[['¥96.00', '12,040', '12,040', '已入账'], ['¥18.40', '2,300', '5,120', '统计中']].map(([a, v, g, s]) => `<div class="member-row" data-push="points-history"><div class="main"><b>${a}</b><span>有效播放 ${v} · 同组合计 ${g}</span></div><span class="small muted">${s}</span></div>`).join('')}</div>`;
      return `${head}${form}<div class="r5-gap"></div>${ui.seg([L('我的投稿', 'My videos'), L('播放与应计', 'Plays and earnings')], 0, 'vb')}<div style="height:14px"></div>${ui.pane('vb', 0, subs)}${ui.pane('vb', 1, acc)}<div style="height:40px"></div>`;
    },
    bind: (root, { state }) => {
      if (state === 'submitting') setTimeout(() => { if (root.isConnected) { S.bounty.subs.unshift({ id: 'v' + Date.now(), p: (PLATFORMS.find((p) => p[0] === S.bounty.platform) || PLATFORMS[0])[1], st: '已提交', url: M.vbUrl || 'https://www.tiktok.com/@me/video/1', cancel: true }); P.nav.setState('normal'); P.toast('投稿已提交，等待审核'); } }, 1100);
      if (state === 'appeal') setTimeout(() => { if (root.isConnected) { S.bounty.appealId = (S.bounty.subs.find((s) => s.appeal) || S.bounty.subs[1] || {}).id; P.openSheet('vbAppeal'); } }, 400);
    },
  });
  M.inp.vbUrl = (el) => {
    const v = el.value.trim(); const h = document.getElementById('m-vb-h'); const b = document.getElementById('m-vb-ok');
    const plat = PLATFORMS.find((p) => p[0] === S.bounty.platform);
    let err = '', ok = false;
    if (!v) err = '';
    else if (!/^https:\/\//.test(v)) err = '只支持 https 公开链接';
    else if (S.bounty.subs.some((s) => s.url === v)) err = '这条视频已经投过稿';
    else if (!PLATFORMS.some((p) => p[2].test(v))) err = /tiktok|instagram|youtu/.test(v) ? '请填写视频页链接，不是主页链接' : '只支持 TikTok、Instagram Reels、YouTube';
    else if (!plat[2].test(v)) err = '链接与所选平台不一致';
    else ok = true;
    el.classList.toggle('err', !!err); h.className = 'member-hint' + (err ? ' err' : ok ? ' ok' : ''); h.textContent = err || (ok ? '链接可以提交' : '只支持 https 公开链接');
    if (b) b.disabled = !ok;
  };
  Object.assign(M.act, {
    vbPlat: (el) => { S.bounty.platform = el.dataset.v; el.parentElement.querySelectorAll('button').forEach((b) => b.classList.toggle('on', b === el)); const u = document.getElementById('m-vb-url'); if (u) M.inp.vbUrl(u); },
    vbSubmit: () => { M.vbUrl = document.getElementById('m-vb-url').value.trim(); P.nav.setState('submitting'); },
    vbCancel: (el) => { const s = S.bounty.subs.find((x) => x.id === el.dataset.id); if (s) { s.st = '已取消'; s.cancel = false; } setTimeout(() => M.rerender(), 40); },
    vbAppealOpen: (el) => { S.bounty.appealId = el.dataset.id; P.openSheet('vbAppeal'); },
    vbAppealSend: () => {
      const ta = document.getElementById('m-vb-appeal');
      const h = document.getElementById('m-vb-appeal-h');
      if (!ta || !ta.value.trim()) { if (h) h.hidden = false; return; }
      const s = (S.bounty.subs || []).find((x) => x.id === S.bounty.appealId);
      P.closeOverlays();
      if (s) { s.st = '申诉中'; s.appeal = false; }
      P.toast('已提交申诉');
      setTimeout(() => M.rerender(), 40);
    },
  });
  const IDS = ['character', 'orient-score', 'badges', 'badge-3d', 'growth', 'leaderboard', 'video-bounty'];
  // seal glyphs are content (DESIGN-DIRECTION §4), never machine-translated
  const noTr = (h) => (typeof h === 'string' ? h.replace(/<span class="r5-seal/g, '<span translate="no" data-no-tr class="r5-seal') : h);
  IDS.forEach((id) => { const d = P.pages[id]; if (!d) return; const r = d.render; d.render = (c) => noTr(r(c));
    Object.keys(d.sheets || {}).forEach((k) => { const f = d.sheets[k]; d.sheets[k] = (c) => { const x = f(c); return x && x.html ? Object.assign({}, x, { html: noTr(x.html) }) : noTr(x); }; }); });
})(window.Proto);
