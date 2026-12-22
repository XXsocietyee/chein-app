/* studio-review-queue · studio-review-detail — 审核台 for platform reviewers (TEST 审核员 / operators).
   The Swift code treats reviewers as platform staff (StudioPublicPanel: "申诉由其他审核员处理", operator revocation vs
   author withdrawal; StudioVaultView: the full copy incl. answers goes to TEST 审核人员; StudioCrewPhrasePanel:
   "提交给 TEST 审核员"; StudioSiteBindingView: 获授权的审核员核对; StudioTrialPanel: 审核结论 / 未通过原因 / 独立评审),
   so this is the light merchant / staff surface. Queue kinds follow StudioDirectory: 公开再审 (StudioPublicReview),
   申诉 (appealOf), 举报 (StudioReleaseReport: 待独立复核 → 驳回 / 撤销该版公开许可). There is no reviewer UI in Swift yet —
   decisions are server-side; this page designs the client for them. Sample content is invented; answers are masked. */
(function (P) {
  'use strict';
  const H = P.sth4; const esc = P.esc; const A = P.a1; const I = H.I; const at = H.attrs;
  const LM = (A && A.lightMark) || '<i class="a1-light-mark" hidden></i>';

  const Q = {
    review: [
      { id: 's1', t: '旧邮局的信', by: '纸灯工作室', v: 3, sc: 6, wait: '9 小时', tone: 'ok', img: 'assets/fe-night.jpg', tag: '公开再审' },
      { id: 's2', t: '雨停之前', by: '纸灯工作室', v: 4, sc: 7, wait: '1 天', tone: 'warn', img: 'assets/city-camera.jpg', tag: '公开再审' },
      { id: 's3', t: '午后的胶片', by: '慢门', v: 1, sc: 4, wait: '2 天', tone: 'red', img: 'assets/shanghai-slice.jpg', tag: '改编作品' },
    ],
    appeal: [{ id: 'a1', t: '一天里的三扇门', by: '阿梧', v: 2, sc: 5, wait: '5 小时', tone: 'ok', img: 'assets/midlife-day.jpg', tag: '申诉 · 原单 #20377' }],
    report: [
      { id: 'r1', t: '巷口那家面馆', by: '小满', v: 1, sc: 3, wait: '3 小时', tone: 'ok', img: 'assets/flavor-tour.jpg', tag: '举报 · 地点安全风险 ×3' },
      { id: 'r2', t: '雨停之前', by: '纸灯工作室', v: 3, sc: 7, wait: '1 天', tone: 'warn', img: 'assets/city-camera.jpg', tag: '举报 · 无法游玩' },
    ],
    done: [
      { id: 'd1', t: '旧邮局的信', by: '纸灯工作室', v: 2, sc: 6, wait: '12月12日', tone: 'warn', img: 'assets/fe-night.jpg', tag: '退回修改' },
      { id: 'd2', t: '一天里的三扇门', by: '阿梧', v: 1, sc: 5, wait: '12月9日', tone: 'red', img: 'assets/midlife-day.jpg', tag: '已拒绝' },
      { id: 'd3', t: '巷口那家面馆', by: '小满', v: 1, sc: 3, wait: '12月6日', tone: 'ok', img: 'assets/flavor-tour.jpg', tag: '已通过' },
    ],
  };
  const row = (q, kind) => `<div class="sth4-q" role="button"${at({ push: 'studio-review-detail', params: { id: q.id }, pstate: kind === 'appeal' ? 'appeal' : kind === 'report' ? 'report' : kind === 'done' ? (q.tag === '已通过' ? 'decided-approved' : 'decided-changes') : 'normal' })}><img src="${q.img}" alt=""><div class="tx"><b>${esc(q.t)}</b><span>${esc(q.by)} · 第 ${q.v} 版 · ${q.sc} 场</span>${A.dot(q.tag, kind === 'done' ? q.tone : kind === 'report' ? 'red' : kind === 'appeal' ? 'warn' : 'off')}</div><div class="side">${kind === 'done' ? esc(q.wait) : `等待<br>${A.dot(q.wait, q.tone)}`}</div></div>`;
  const list = (kind) => Q[kind].length ? `<div class="a1-list" style="margin-top:12px">${Q[kind].map((q) => row(q, kind)).join('')}</div>` : '';

  P.page({
    id: 'studio-review-queue', title: '审核台', area: '主题工作室 · 审核', route: null,
    states: ['normal', 'loading', 'empty', 'error', 'offline', 'no-permission'],
    nav: { title: '', right: [{ icon: 'filter', label: '筛选', on: { sheet: 'filter' } }] },
    sheets: {
      filter: () => ({ medium: true, title: '筛选', html: `<div class="sth4-lab">排序</div>${H.chips(['等待最久', '最新提交', '场数最多'], 0, 'sort')}<div class="sth4-lab">地区</div>${H.chips(['全部', '上海', '其他'], 0, 'region')}<div class="sth4-btns"><button class="btn primary" data-close data-toast="已应用筛选">完成</button></div>` }),
    },
    render: ({ state, ui }) => {
      const head = `${LM}${H.head('审核台')}`;
      if (state === 'no-permission') return `<div class="sth4 sth4-light">${head}${A.cuv({ icon: 'lock', title: '仅限获授权的审核员', detail: '你的账号没有审核权限', action: { label: '返回', on: { back: '' } } })}</div>`;
      if (state === 'error') return `<div class="sth4 sth4-light">${head}${A.error({ title: '审核队列没有加载出来' })}</div>`;
      const seg = `<div class="sth4-seg">${ui.seg(['公开再审 3', '申诉 1', '举报 2', '已处理'], 0, 'rq', 'segmented')}</div>`;
      if (state === 'loading') return `<div class="sth4 sth4-light">${head}${seg}<div style="height:12px"></div>${A.skel('rows', 4)}</div>`;
      if (state === 'empty') return `<div class="sth4 sth4-light">${head}<div class="sth4-seg">${ui.seg(['公开再审', '申诉', '举报', '已处理'], 0, 'rq', 'segmented')}</div>${ui.pane('rq', 0, A.cuv({ icon: 'tray', title: '队列已清空', detail: '新的提交会出现在这里', action: { label: '刷新', on: { busy: '', 'busy-then': { toast: '暂无新提交' } }, primary: false } }))}${[1, 2, 3].map((i) => ui.pane('rq', i, A.cuv({ icon: 'tray', title: '没有待处理的单', detail: '' }))).join('')}</div>`;
      const stats = A.stats([{ v: '6', l: '待处理' }, { v: '1.2', u: '天', l: '平均等待' }, { v: '14', l: '本周已处理' }]);
      return `<div class="sth4 sth4-light">${head}${state === 'offline' ? ui.offline() : ''}<div style="margin:12px 16px 0">${stats}</div>${seg}
        ${ui.pane('rq', 0, list('review') + '<div class="sth4-gf">同一作者的作品不会分给你。超过 2 天显示红点。</div>')}
        ${ui.pane('rq', 1, list('appeal') + '<div class="sth4-gf">申诉由原审核员以外的人处理。原举报和审核记录保留。</div>')}
        ${ui.pane('rq', 2, list('report') + '<div class="sth4-gf">同一版本的多条举报合并为一单。</div>')}
        ${ui.pane('rq', 3, list('done'))}</div>`;
    },
    bind: (root, { state }) => { if (state === 'loading') setTimeout(() => { if (root.isConnected) P.nav.setState('normal'); }, 1200); },
  });

  /* ---------------- detail: one submission ---------------- */
  const COMMENT_SEED = { 2: '台阶在早高峰人很多，建议把集合点挪到旁边的空地。' };
  const stationCard = (s, o) => {
    const c = o.comments[s.n];
    return `<div class="sth4-st" data-h4-st="${s.n}"><div class="sth4-sth"><span class="no">${s.n}</span><div class="tx"><b>${esc(s.t)}</b><span>${esc(s.place)} · ${esc(s.kind)}</span></div>${o.readonly ? (c ? '<span class="sth4-pill warn">有意见</span>' : '') : `<button class="cm${c ? ' has' : ''}"${at({ sheet: 'comment' })} data-h4-cm="${s.n}">${I('pencil', 14)}${c ? '已写意见' : '写意见'}</button>`}</div>
      <div class="sth4-mask" role="button" tabindex="0" data-h4-reveal>${I('lock', 13)} 答案与提示已遮盖 · 点按查看</div>
      ${c ? `<div class="sth4-cmt"><em>你的意见</em>${esc(c)}</div>` : ''}</div>`;
  };
  let draftComments = Object.assign({}, COMMENT_SEED);

  P.page({
    id: 'studio-review-detail', title: '审核', area: '主题工作室 · 审核', route: null,
    states: ['normal', 'report', 'appeal', 'claimed', 'submitting', 'conflict', 'decided-approved', 'decided-changes', 'loading', 'error', 'offline'],
    nav: ({ state }) => ({ title: '', right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [
      { t: '查看作者其他提交', toast: '已打开作者提交记录' },
      { t: '放回队列', dialog: { title: '放回队列？', msg: '你写的意见会保留在草稿里。', ok: '放回', then: { back: '' } } },
      state === 'report' ? { t: '撤销该版公开许可', destructive: true, sheet: 'revoke' } : { t: '拒绝', destructive: true, sheet: 'reject' },
    ] } } }] }),
    sheets: {
      comment: (ctx) => {
        const n = (ctx.params && ctx.params.n) || (P.sth4.lastN || 1); const s = H.stations[n - 1] || H.stations[0];
        return { tall: true, title: `第 ${s.n} 场 · ${s.t}`, html: `<div class="sth4-lab">类型</div>${H.chips(['安全', '隐私', '内容', '可玩性', '文字'], 0, 'ctype')}
          <div class="sth4-lab">意见</div>${H.area('cmt', '给作者的意见', 300, draftComments[s.n] || '', '说清楚问题和建议怎么改')}
          <div class="sth4-gf">只写现象和建议，不要写联系方式或链接。作者能看到全部内容。</div>
          ${H.sdock(`<button class="btn primary" data-h4-savecmt="${s.n}">保存意见</button>${draftComments[s.n] ? `<button class="btn line danger" data-h4-delcmt="${s.n}">删除意见</button>` : ''}`)}` };
      },
      changes: () => {
        const n = Object.keys(draftComments).length;
        return { tall: true, title: '退回修改', html: `<div class="sth4-gt" style="margin-top:4px">站点意见 · ${n}</div><div class="a1-list">${Object.keys(draftComments).map((k) => `<div class="a1-row dn" style="cursor:default"><div class="tx"><b>第 ${k} 场 · ${esc(H.stations[k - 1].t)}</b><span>${esc(draftComments[k])}</span></div></div>`).join('') || '<div class="a1-row dn"><div class="tx"><span>还没有站点意见</span></div></div>'}</div>
          <div class="sth4-lab">总体意见</div>${H.area('overall', '总体意见', 300, '故事完整，路线顺畅。两处安全问题改完即可通过。', '')}
          ${H.sdock(`<button class="btn primary"${at({ dialog: { title: '退回给作者？', msg: `作者会收到 ${n} 条站点意见和总体意见。`, ok: '退回', then: { state: 'decided-changes', toast: '已退回修改' } } })}>退回修改</button>`, '退回不影响作者已公开的旧版本。')}` };
      },
      reject: () => ({ tall: true, title: '拒绝', html: `<div class="sth4-banner bad">${I('warn', 20)}<div><b>拒绝后作者可以申诉</b><span>申诉会分给其他审核员。轻微问题请用「退回修改」。</span></div></div>
        <div class="sth4-lab">原因</div>${H.chips(['地点安全风险', '内容不当', '隐私风险', '权利争议', '无法游玩'], 0, 'rj')}
        <div class="sth4-lab">说明</div>${H.area('rjtext', '给作者的说明', 200, '', '1–200 字')}
        ${H.sdock(`<button class="btn primary danger dim" aria-disabled="true" data-h4-need="rjtext" data-h4-why="请写至少 5 个字的说明"${at({ dialog: { title: '拒绝本版？', msg: '作者会收到原因和说明。', ok: '拒绝', danger: true, then: { state: 'decided-changes', toast: '已拒绝' } } })}>拒绝</button>`)}` }),
      revoke: () => ({ tall: true, title: '撤销公开许可', html: `<div class="sth4-banner bad">${I('flag', 20)}<div><b>本版将立即停止目录展示</b><span>进行中的队伍可以玩完本局。作者可以申诉。</span></div></div>
        <div class="sth4-lab">成立的举报原因</div>${H.chips(['地点安全风险', '内容不当', '隐私风险', '权利争议', '无法游玩'], 0, 'rv')}
        <div class="sth4-lab">通知作者</div>${H.area('rvtext', '说明', 200, '第 3 场位于施工围挡内，玩家需要翻越护栏。', '1–200 字')}
        ${H.sdock(`<button class="btn primary danger"${at({ dialog: { title: '撤销该版公开许可？', msg: '举报人和作者都会收到处理结果。', ok: '撤销', danger: true, then: { state: 'decided-changes', toast: '已撤销公开许可' } } })}>撤销公开许可</button>`, '撤销记录会写入公开版本变更记录。')}` }),
    },
    render: ({ state, ui }) => {
      const s = H.story;
      if (state === 'loading') return `<div class="sth4 sth4-light">${LM}${A.skel('rows', 1)}<div style="height:16px"></div>${A.skel('cards', 2)}</div>`;
      if (state === 'error') return `<div class="sth4 sth4-light">${LM}${A.error({ title: '提交没有加载出来' })}</div>`;
      if (state === 'claimed') return `<div class="sth4 sth4-light">${LM}${H.storyCard()}${H.res('info', '另一位审核员正在处理', '审核员 B 于 10:12 领取。你可以只读查看。', H.btn('只读查看', { state: 'decided-changes' }, 'primary') + H.btn('返回队列', { back: '' }, 'secondary'))}</div>`;
      if (state === 'submitting') return `<div class="sth4 sth4-light">${LM}${H.res('wait', '正在提交审核结论', '请勿离开本页')}</div>`;
      if (state === 'conflict') return `<div class="sth4 sth4-light">${LM}${H.storyCard()}${H.res('warn', '状态已变化', '作者在你审核时撤回了申请。你的意见已保留为草稿。', H.btn('返回队列', { back: '' }, 'primary') + H.btn('刷新', { busy: '', 'busy-then': { toast: '已撤回 · 无需处理' } }, 'secondary'))}</div>`;
      const ro = state === 'decided-approved' || state === 'decided-changes';
      const comments = state === 'decided-approved' ? {} : draftComments;
      let banner = '';
      if (state === 'appeal') banner = `<div class="sth4-banner warn">${I('flag', 20)}<div><b>申诉 · 原单 #20377</b><span>原结论：拒绝 · 隐私风险。作者已把第 4 场改到公共广场。</span><div class="act"><button class="btn secondary small"${at({ toast: '已打开原审核单' })}>查看原审核单</button></div></div></div>`;
      if (state === 'report') banner = `<div class="sth4-banner bad">${I('flag', 20)}<div><b>3 条举报 · 地点安全风险</b><span>集中在第 3 场。最早一条 12月21日 08:40。</span><div class="act"><button class="btn secondary small"${at({ sheet: 'reports' })}>查看举报</button></div></div></div>`;
      if (state === 'decided-approved') banner = `<div class="sth4-banner ok">${I('check', 20)}<div><b>已通过</b><span>审核员 A · 12月21日 11:30</span></div></div>`;
      if (state === 'decided-changes') banner = `<div class="sth4-banner warn">${I('pencil', 20)}<div><b>已退回修改</b><span>审核员 A · 12月21日 11:30 · 等待作者提交新版</span></div></div>`;
      const facts = H.kv([['作者', esc(s.author)], ['提交', s.submitted], ['版本', `第 ${s.version} 版 · 上次通过第 2 版`], ['地区', 'CN-310101'], ['路线模拟', '4 条 · 已走通', 'ok']]);
      const seg = `<div class="sth4-seg" style="margin-top:20px">${ui.seg(['站点', '信息', '记录'], 0, 'rd', 'segmented')}</div>`;
      const stations = `<div style="height:12px"></div>${H.stations.map((x) => stationCard(x, { comments, readonly: ro })).join('')}`;
      const info = `<div style="height:12px"></div>${facts}<div class="sth4-gt">与上次通过版本相比</div>${H.kv([['改动场次', '第 2、6 场'], ['新增素材', '2 张图片']])}<div class="sth4-gt">作者确认</div>${H.kv([['素材授权', '已确认', 'ok'], ['隐私审核', '已确认', 'ok']])}`;
      const log = `<div class="a1-list" style="margin-top:12px">${[['12月21日 10:05', '审核员 A 领取'], ['12月20日 21:14', '作者提交第 3 版'], ['12月12日', '第 2 版退回修改 · 2 条意见']].map(([d, t]) => `<div class="a1-row dn" style="cursor:default"><div class="tx"><b>${t}</b><span>${d}</span></div></div>`).join('')}</div>`;
      const n = Object.keys(comments).length;
      const dock = ro ? H.dock(H.btn('返回队列', { back: '' }, 'secondary'))
        : state === 'report' ? H.dock(`<button class="btn primary danger"${at({ sheet: 'revoke' })}>撤销公开许可</button><button class="btn secondary"${at({ dialog: { title: '驳回举报？', msg: '本版继续公开。举报人会收到「已驳回」。', ok: '驳回', then: { state: 'decided-approved', toast: '已驳回举报' } } })}>驳回举报</button>`)
          : H.dock(`<button class="btn primary"${at({ dialog: { title: state === 'appeal' ? '申诉成立并通过？' : '通过本版？', msg: n ? `你还有 ${n} 条站点意见，通过后作为建议发给作者。` : '作者可以随后公开上架。', ok: '通过', then: { state: 'submitting' } } })}>通过</button><button class="btn secondary" data-h4-changes${at({ sheet: 'changes' })}>退回修改${n ? ' · ' + n : ''}</button>`);
      return `<div class="sth4 sth4-light">${LM}${state === 'offline' ? ui.offline() : ''}${H.head(state === 'report' ? '举报复核' : state === 'appeal' ? '申诉复核' : '审核单 #20418')}${H.storyCard({ status: A.dot(state === 'report' ? '举报复核' : state === 'appeal' ? '申诉' : '公开再审', state === 'report' ? 'red' : 'warn') })}${banner}${seg}${ui.pane('rd', 0, stations)}${ui.pane('rd', 1, info)}${ui.pane('rd', 2, log)}${dock}</div>`;
    },
    bind: (root, { state }) => {
      if (state === 'loading') setTimeout(() => { if (root.isConnected) P.nav.setState('normal'); }, 1200);
      if (state === 'submitting') setTimeout(() => { if (root.isConnected) { P.nav.setState('decided-approved'); P.toast('已通过 · 已通知作者'); } }, 1100);
      root.addEventListener('click', (e) => {
        const r = e.target.closest('[data-h4-reveal]');
        if (r) { r.classList.toggle('open'); r.innerHTML = r.classList.contains('open') ? `${I('lock', 13)} 示例答案：「邮筒编号」· 提示 2 条（审核专用，玩家看不到）` : `${I('lock', 13)} 答案与提示已遮盖 · 点按查看`; }
        const c = e.target.closest('[data-h4-cm]'); if (c) P.sth4.lastN = +c.getAttribute('data-h4-cm');
      });
    },
  });
  P.sheets = P.sheets || {};
  /* the reports list of one version (shared sheet name so the detail page can open it) */
  const reportsSheet = () => ({ tall: true, title: '举报 · 3 条', html: `<div class="a1-list" style="margin-top:4px">${[
    ['地点安全风险', '第 3 场在施工围挡内', '12月21日 08:40'], ['地点安全风险', '需要翻护栏', '12月21日 09:12'], ['地点安全风险', '夜里没有灯', '12月21日 10:30'],
  ].map(([r, t, d]) => `<div class="a1-row dn" style="cursor:default"><div class="tx"><b>${r}</b><span>${t} · ${d}</span></div></div>`).join('')}</div><div class="sth4-gf">举报人身份对作者和其他审核员不可见。</div>` });
  P.pages['studio-review-detail'].sheets.reports = reportsSheet;

  /* comment save / delete (sheet buttons) */
  document.addEventListener('click', (e) => {
    const sv = e.target.closest('[data-h4-savecmt]'); const dl = e.target.closest('[data-h4-delcmt]');
    if (!sv && !dl) return;
    const n = +(sv || dl).getAttribute(sv ? 'data-h4-savecmt' : 'data-h4-delcmt');
    if (sv) { const ta = sv.closest('.sheet').querySelector('[data-h4-count="cmt"]'); const v = ta ? ta.value.trim() : ''; if (v.length < 5) { P.toast('请写至少 5 个字'); return; } draftComments[n] = v; }
    else delete draftComments[n];
    P.closeOverlays();
    setTimeout(() => { if (P.nav && P.nav.setState) { const st = P.nav.stack(); P.nav.setState(st.length ? st[st.length - 1].state : 'normal'); }; P.toast(sv ? '已保存意见' : '已删除意见'); }, 260);
  });
})(window.Proto);
