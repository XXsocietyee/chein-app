/* studio · H1 · studio-home 我的工作室 — drafts, in review, published, seasons; create (+).
   Based on: LocalStoryStudioView.swift (本机创作: drafts, editions v·当前, 试玩/继续试玩, 恢复版本, 只用玩法和路线新建,
   导出, 删除主题, 已隔离旧稿, 导入, 读取失败), LocalStoryStudio.swift (StudioProject / editions / writing issues),
   StudioVaultView.swift (送审: 待审核 / 已退回 / 已撤回, 撤回送审; 已审版本, 项目默认邀请码, 设为默认, 已下架),
   StudioSeasonPanel.swift (本周地点挑战 + 本人记录, 异议: 先后次序 / 参与资格), CreatorStudioMount.swift
   (entry only when the creator grant answers; CreatorStudioIssueView: 登录 / 不可用 / 重试). */
(function (P) {
  'use strict';
  const S = P.studioH1;
  const esc = P.esc;
  const I = P.icon;
  const at = (o) => P.ui.attrs(o);

  const createSheet = { title: '新建主题', items: [{ t: '从一句想法开始', push: 'studio-idea' }, { t: '用玩法模板新建', push: 'studio-new' }, { t: '导入草稿文件', sheet: 'import' }] };
  const moreSheet = { items: [{ t: '公开作品', push: 'studio-directory' }, { t: '我的作品举报', sheet: 'reports' }, { t: '导入草稿文件', sheet: 'import' }] };

  const draftRow = (d) => S.row({
    cover: [d.title, d.style], title: esc(d.title),
    sub: `${S.styleName(d.style)} · ${d.scenes} 场 · ${d.routes === 2 ? '两条路线' : '一条路线'}`,
    sub2: d.issue ? `<span style="color:var(--warn)">${esc(d.issue)}</span>` : d.source ? `改编自 ${esc(d.source)}` : d.versions.length ? `v${d.versions[0].v} 当前${d.diff ? ' · 草稿有改动' : ''}` : `未存试玩版 · ${esc(d.edited)}`,
    on: { sheet: 'draft-' + d.id }, label: d.title,
  });
  const reviewRow = (r) => S.row({ cover: [r.title, r.style], title: `${esc(r.title)} · 第 ${r.v} 版`, sub: esc(r.at), value: S.dot(S.REVIEW[r.status][0], S.REVIEW[r.status][1]), on: { sheet: 'review-' + r.id } });
  const pubRow = (p) => S.row({ cover: [p.title, p.style], title: `${esc(p.title)} · 第 ${p.v} 版`, sub: p.listed ? `本周 ${p.rooms} 个房间开局 · 完成 ${p.done}` : '默认码暂停新开局', value: p.listed ? S.dot('在架', 'ok') : S.dot('已下架', 'bad'), on: { sheet: 'pub-' + p.id } });

  const createTiles = () => `<div class="sth-hm-new">
      <button class="sth-hm-tile sth-in" data-push="studio-idea"><span class="ic" style="--t:#B8281F">${I('sth-wand', 22)}</span><b>一句想法</b><span>本机整理成故事</span></button>
      <button class="sth-hm-tile sth-in" style="animation-delay:.05s" data-push="studio-new"><span class="ic" style="--t:#1F6E5A">${I('sth-grid', 22)}</span><b>玩法模板</b><span>选玩法和路线</span></button>
    </div>`;

  const paneDrafts = (o) => {
    const rows = S.drafts.map(draftRow).join('');
    return `${S.sec('草稿', { more: { sheet: 'import' }, moreLabel: '导入' })}<div class="sth-list">${rows}</div>
      ${S.list([{ icon: 'lock', tint: '#5A4E42', title: '已隔离的旧稿', sub: '1 份 · 含私有音视频引用', value: '1', on: { sheet: 'isolated' } }], { title: '本机' })}
      <div class="sth-gf">草稿只在这台设备上</div>`;
  };
  const paneReview = () => `${S.sec('审核中')}<div class="sth-list">${S.review.map(reviewRow).join('')}</div><div class="sth-gf">送审和通过审核都不会自动上架</div>`;
  const panePublished = () => `${S.sec('已发布')}<div class="sth-list">${S.published.map(pubRow).join('')}</div>
    ${S.list([{ icon: 'sth-cloud', tint: '#33415C', title: '云端版本', value: '3', on: { push: 'studio-vault' } }, { icon: 'chart', tint: '#7A5E0E', title: '工作室数据', on: { push: 'studio-data' } }])}`;
  const paneSeasons = (empty) => {
    const z = S.season;
    if (empty) return `${S.sec('本周地点挑战')}${S.cuv({ icon: 'pin', title: '本周暂无符合条件的地点', action: { label: '刷新', on: { busy: '', 'busy-then': { state: 'tab-seasons' } }, primary: false } })}`;
    const site = (s) => ({ icon: 'pin', tint: s.state === 'applied' ? '#1F6E5A' : '#B8281F', title: `${esc(s.label)}`, sub: `${esc(s.story)} · 第 ${s.scene} 场`,
      btn: s.state === 'applied' ? { t: `第 ${s.rank} 位`, off: true } : { t: '申请', on: { dialog: { title: `申请「${s.label}」本周挑战？`, msg: '本人本周只能在此地点申请一次。', ok: '确认提交', then: { toast: '已提交 · 按服务器收到的顺序记录' } } } } });
    const rec = (r) => ({ title: `${esc(r.label)} · 第 ${r.rank} 位`, sub: esc(r.date), value: r.appeal ? S.dot(S.APPEAL[r.appeal][0], S.APPEAL[r.appeal][1]) : null,
      on: r.appeal ? { toast: S.APPEAL[r.appeal][0] } : { asheet: { title: '对这条记录提出异议', msg: '每条记录只能提出一次异议', items: [{ t: '先后次序', dialog: { title: '提交「先后次序」异议？', msg: `${r.date} · ${r.label}。人工复核不会改变原始次序。`, ok: '确认提交', then: { toast: '已提交，待人工复核' } } }, { t: '参与资格', dialog: { title: '提交「参与资格」异议？', msg: `${r.date} · ${r.label}。人工复核不会改变原始次序。`, ok: '确认提交', then: { toast: '已提交，待人工复核' } } }] } } });
    return `<div class="sth-hm-week sth-in"><span class="k">本周地点挑战</span><b>${esc(z.week)}</b><span class="m">每周一 00:00 更新 · 虚拟挑战</span></div>
      ${S.list(z.sites.map(site), { title: '本周地点' })}
      ${S.list(z.records.map(rec), { title: '我的记录' })}
      <div style="margin-top:12px">${S.list([{ title: '加载更早记录', icon: 'sth-history', tint: '#5A4E42', on: { busy: '', 'busy-then': { toast: '没有更早的记录了' } } }])}</div>`;
  };

  P.page({
    id: 'studio-home', title: '我的工作室', area: '主题工作室', route: null, parent: 'me',
    states: ['normal', 'tab-review', 'tab-published', 'tab-seasons', 'empty', 'loading', 'error', 'offline', 'signed-out', 'no-permission', 'unreadable', 'import-failed'],
    nav: (ctx) => (/signed-out|no-permission|loading/.test(ctx.state) ? {} : { right: [{ icon: 'ellipsis', label: '更多', on: { asheet: moreSheet } }, { icon: 'plus', label: '新建主题', on: { asheet: createSheet } }] }),
    render: ({ state, ui }) => {
      if (state === 'signed-out') return S.cuv({ icon: 'person', title: '登录后使用工作室', action: { label: '登录', on: { push: 'login' } } });
      if (state === 'no-permission') return S.cuv({ icon: 'lock', title: '工作室暂未对你开放', detail: '创作权限开通后这里会出现', action: { label: '返回', on: { back: '' }, primary: false } });
      if (state === 'loading') return `<div class="sth-hm-new">${'<div class="sk" style="flex:1;height:112px;border-radius:20px"></div>'.repeat(2)}</div><div style="margin:20px 16px 0"><div class="sk" style="height:32px;border-radius:9px"></div></div><div style="height:24px"></div>${S.skel(3)}`;
      if (state === 'error') return S.cuv({ icon: 'warn', title: '工作室暂时不可用', action: { label: '重试', on: { busy: '', 'busy-then': { state: 'normal' } }, primary: false } });
      if (state === 'unreadable') return `${S.cuv({ icon: 'lock', title: '本机草稿暂时无法读取', detail: '原文件已保留。解锁设备后重新打开。', action: { label: '重新读取', on: { busy: '', 'busy-then': { state: 'normal' } }, primary: false } })}`;
      if (state === 'empty') return `${createTiles()}${S.cuv({ icon: 'pencil', title: '还没有主题', detail: '从一句想法或一个玩法模板开始', alt: { label: '浏览公开作品', on: { push: 'studio-directory' } } })}`;
      const sel = { 'tab-review': 1, 'tab-published': 2, 'tab-seasons': 3 }[state] || 0;
      const off = state === 'offline' ? S.banner('wifioff', '离线 · 本机草稿可编辑，审核和发布状态为上次读取', 'warn') : '';
      return `${off}${createTiles()}<div class="sth-hm-seg">${ui.seg([`草稿 ${S.drafts.length}`, `审核中 ${S.review.length}`, `已发布 ${S.published.length}`, '赛季'], sel, 'sth-hm', 'segmented')}</div>
        ${ui.pane('sth-hm', 0, paneDrafts(), sel)}${ui.pane('sth-hm', 1, paneReview(), sel)}${ui.pane('sth-hm', 2, panePublished(), sel)}${ui.pane('sth-hm', 3, paneSeasons(false), sel)}<div class="sth-sp"></div>`;
    },
    bind: (root, ctx) => {
      if (ctx.state === 'import-failed') setTimeout(() => { if (root.isConnected) P.openDialog({ title: '文件无法导入', msg: '请核对主题格式、场景与分支。', ok: '好', cancel: false, icon: 'warn' }); }, 380);
    },
    sheets: {},
  });
  const def = P.pages['studio-home'];

  /* ---------- draft sheet: a project with its editions ---------- */
  S.drafts.forEach((d) => {
    def.sheets['draft-' + d.id] = () => {
      const eds = d.versions.length ? d.versions.map((e) => S.row({
        title: `v${e.v}${e.current ? ' · 当前' : ''}`, sub: e.current && d.diff ? `草稿相对本版 · ${esc(d.diff)}` : e.current ? '与草稿相同' : '较早的试玩版',
        btn: { t: e.current && d.resume ? '继续试玩' : '试玩', off: !!d.issue, on: { push: 'studio-play', params: { id: d.id, v: e.v } } },
      })).join('') : S.row({ title: '还没有试玩版', sub: '在编辑器里「保存为本机试玩版」', chev: false });
      const restore = d.versions.filter((e) => !e.current).map((e) => ({ icon: 'sth-history', tint: '#5A4E42', title: `恢复 v${e.v}`, on: { dialog: { title: `恢复 v${e.v} 并替换当前草稿？`, msg: '已有试玩版本和各自的书签都会保留。', ok: '恢复为当前版', then: { toast: `已恢复 v${e.v}` } } } }));
      return { title: d.title, tall: true, html: `<div class="sth-pad"><div class="sth-dr-hd">${S.cover(d.title, d.style, { z: 72 })}<div><span>${S.styleName(d.style)} · ${d.scenes} 场 · ${d.routes === 2 ? '两条路线' : '一条路线'}</span><div class="sth-chips" style="margin-top:8px">${d.games.slice(0, 4).map((g) => `<span class="sth-chip">${esc(S.gameName(g))}</span>`).join('')}${d.games.length > 4 ? `<span class="sth-chip">+${d.games.length - 4}</span>` : ''}</div></div></div></div>
        ${d.issue ? `<div style="margin-top:14px">${S.banner('warn', d.issue + ' · 修正后另存新版', 'warn')}</div>` : ''}
        ${d.source ? `<div class="sth-gt">改编来源</div>${S.list([{ icon: 'sth-branch', tint: '#33415C', title: esc(d.source), chev: false }])}` : ''}
        <div class="sth-gt">试玩版</div>${`<div class="sth-list">${eds}</div>`}
        <div class="sth-gt">操作</div>${S.list([
          { icon: 'pencil', tint: '#B8281F', title: '编辑草稿', on: { push: 'studio-editor', params: { id: d.id } } },
          ...restore,
          ...(d.source ? [] : [{ icon: 'sth-branch', tint: '#1F6E5A', title: '只用玩法和路线新建', on: { push: 'studio-new', params: { from: d.id }, pstate: 'adapt' } }]),
          { icon: 'sth-cloud', tint: '#33415C', title: '上传到云端并送审', on: d.versions.length ? { push: 'studio-vault', params: { id: d.id } } : { toast: '先保存一个本机试玩版' } },
          ...(d.source ? [] : [{ icon: 'sth-export', tint: '#5A4E42', title: '导出文件', sub: '含答案，仅自己保存', on: d.issue ? { toast: '先修正草稿再导出' } : { dialog: { title: '导出含答案的文件？', msg: '文件里有每一场的答案。只发给你信任的人。', ok: '导出', then: { toast: '已存到「文件」' } } } }]),
        ])}
        <div style="margin-top:12px">${S.list([{ title: '删除主题', ds: true, chev: false, on: { dialog: { title: '清除全部本机版本和书签？', msg: `「${d.title}」的草稿、${d.versions.length} 个试玩版和书签都会删除。`, ok: '删除主题', danger: true, then: { toast: '已删除' } } } }])}</div><div class="sth-sp"></div>` };
    };
  });
  /* ---------- review / published sheets ---------- */
  S.review.forEach((r) => {
    def.sheets['review-' + r.id] = () => {
      const st = S.REVIEW[r.status];
      const steps = [['已上传云端', true], ['已送审', r.status !== 'none'], [r.status === 'pending' ? '审核中' : st[0], r.status !== 'pending']];
      const act = r.status === 'pending' ? S.dock(`<button class="btn secondary danger-text" data-dialog='${esc(JSON.stringify({ title: '撤回这次送审？', msg: `第 ${r.v} 版会回到未送审。`, ok: '撤回送审', danger: true, then: { toast: '已撤回' } }))}'>撤回送审</button>`)
        : S.dock(`<button class="btn primary" data-push="studio-editor" data-params='${esc(JSON.stringify({ title: r.title }))}'>修改后另存新版</button>`);
      return { title: `${r.title} · 第 ${r.v} 版`, html: `<div class="sth-pad"><div class="sth-rv-st">${S.dot(st[0], st[1])}<span>${esc(r.at)}</span></div></div>
        <div class="sth-steps">${steps.map((s, i) => `<div class="${s[1] ? 'on' : ''}${i === steps.length - 1 && r.status === 'pending' ? ' now' : ''}"><i></i><b>${esc(s[0])}</b></div>`).join('')}</div>
        ${r.reason ? `${S.list([{ icon: 'info', tint: '#9A3A2E', title: '退回原因', sub: esc(r.reason), chev: false }])}` : ''}${act}` };
    };
  });
  S.published.forEach((p) => {
    def.sheets['pub-' + p.id] = () => ({ title: `${p.title} · 第 ${p.v} 版`, tall: true, html: `
      ${p.listed ? '' : S.banner('warn', '默认版本已下架，默认码暂停新开局', 'warn')}
      <div class="sth-pub-stats"><div><b>${p.rooms}</b><span>本周开局房间</span></div><div><b>${esc(p.done)}</b><span>完成比例</span></div><div><b>${p.scenes}</b><span>场</span></div></div>
      <div class="sth-gt">邀请码</div>${S.list([
        { icon: 'sth-copy', tint: '#B8281F', title: '复制本版邀请码', sub: `始终指向第 ${p.v} 版`, chev: false, on: p.listed ? { toast: '已复制本版邀请码' } : { toast: '本版已下架' } },
        { icon: 'sth-copy', tint: '#33415C', title: '复制项目默认邀请码', sub: p.def ? `项目默认 · 第 ${p.v} 版` : '此项目尚未指定默认版本', chev: false, on: p.listed ? { toast: '已复制项目默认邀请码' } : { toast: '默认码暂停新开局' } }])}
      <div class="sth-gt">版本</div>${S.list([
        { icon: 'flag', tint: '#1F6E5A', title: '设为项目默认版本', value: p.def ? '已是默认' : null, on: p.def ? { toast: '已是项目默认版本' } : { dialog: { title: '确认变更默认版本？', msg: `项目默认邀请码将用于第 ${p.v} 版的新开局。已开始的队伍和单版本邀请码不受影响。`, ok: '确认变更', then: { toast: '已变更' } } } },
        { icon: 'sth-history', tint: '#5A4E42', title: '公开版本变更', on: { sheet: 'history' } },
        { icon: 'chart', tint: '#7A5E0E', title: '本版数据', on: { push: 'studio-data', params: { id: p.id } } }])}<div class="sth-sp"></div>` });
  });
  def.sheets.history = () => ({ title: '公开版本变更', tall: true, html: `${S.list([
    { title: '修订 6 · 第 3 版', sub: '设为项目默认 · 12月19日', chev: false }, { title: '修订 5 · 第 3 版', sub: '上架 · 12月18日', chev: false },
    { title: '修订 4 · 第 2 版', sub: '下架 · 12月18日', chev: false }, { title: '修订 2 · 第 2 版', sub: '上架 · 12月10日', chev: false }])}
    <div style="margin-top:12px">${S.list([{ icon: 'sth-history', tint: '#5A4E42', title: '查看更早的记录', on: { busy: '', 'busy-then': { toast: '没有更早的记录了' } } }])}</div>` });
  def.sheets.isolated = () => ({ title: '已隔离的旧稿', html: `${S.banner('lock', '原稿和书签仍在本机')}${S.list([{ icon: 'sth-doc', tint: '#5A4E42', title: '第 1 份旧稿', sub: '另存时只保留玩法结构和来源', btn: { t: '另存空结构', on: { toast: '已另存为新草稿' } } }])}` });
  def.sheets.import = () => ({ title: '导入草稿文件', html: `${S.list([
    { icon: 'sth-import', tint: '#33415C', title: '从「文件」选取', sub: '.json 主题文件', on: { busy: '', 'busy-then': { toast: '已导入为新草稿' } } },
    { icon: 'warn', tint: '#9A3A2E', title: '格式不对的文件', sub: '看导入失败的样子', on: { state: 'import-failed' } }])}` });
  def.sheets.reports = () => ({ title: '我的作品举报', tall: true, html: `${S.list([
    { title: '夜市寻味记 · 内容不当', sub: '目录修订 4 · 单号尾码 9F2A61C0', value: S.dot(S.REPORT_STATUS.pending[0], S.REPORT_STATUS.pending[1]), chev: false },
    { title: '早班渡轮 · 无法游玩', sub: '目录修订 2 · 单号尾码 03BD77E1', value: S.dot(S.REPORT_STATUS.dismissed[0], S.REPORT_STATUS.dismissed[1]), chev: false }])}
    <div style="margin-top:12px">${S.list([{ icon: 'sth-history', tint: '#5A4E42', title: '刷新举报记录', on: { busy: '', 'busy-then': { toast: '已是最新' } } }])}</div>` });

  const css = document.createElement('style');
  css.textContent = `
.sth-hm-new{display:flex;gap:12px;margin:4px 16px 0}
.sth-hm-tile{flex:1;min-width:0;display:flex;flex-direction:column;align-items:flex-start;gap:2px;padding:16px;border:0;border-radius:20px;background:var(--a1-card,var(--elev));color:var(--ink);text-align:left;cursor:pointer;transition:transform .25s var(--spring)}
.sth-hm-tile:active{transform:scale(.96)}
.sth-hm-tile .ic{width:40px;height:40px;border-radius:12px;display:grid;place-items:center;background:var(--t);color:#fff;margin-bottom:10px}
.sth-hm-tile b{font:600 17px/22px var(--sys)}
.sth-hm-tile span:last-child{font:400 13px/18px var(--sys);color:var(--ink2)}
.sth-hm-seg{margin:20px 16px 0}
.sth-hm-week{margin:24px 16px 0;padding:18px;border-radius:20px;background:radial-gradient(120% 90% at 100% 0%,rgba(184,40,31,.22),rgba(184,40,31,0) 60%),var(--a1-card,var(--elev))}
.sth-hm-week .k{display:block;font:500 13px var(--sys);color:var(--ink2)}
.sth-hm-week b{display:block;margin:4px 0 2px;font:700 24px/1.2 var(--sysd);color:var(--ink)}
.sth-hm-week .m{font:400 13px var(--sys);color:var(--ink3)}
.sth-dr-hd{display:flex;gap:14px;align-items:flex-start}
.sth-dr-hd b{display:block;font:700 20px/1.25 var(--sysd);color:var(--ink)}
.sth-dr-hd>div>span{display:block;margin-top:3px;font:400 14px var(--sys);color:var(--ink2)}
.sth-rv-st{display:flex;align-items:center;justify-content:space-between;font:400 14px var(--sys);color:var(--ink3)}
.sth-steps{margin:16px 16px 16px;display:flex;flex-direction:column;gap:0}
.sth-steps>div{position:relative;display:flex;align-items:center;gap:12px;height:40px;color:var(--ink3);font:400 15px var(--sys)}
.sth-steps>div i{width:10px;height:10px;border-radius:50%;background:var(--raised);box-shadow:0 0 0 3px var(--bg)}
.sth-steps>div+div::before{content:"";position:absolute;left:4.5px;top:-20px;height:20px;width:1px;background:var(--line)}
.sth-steps>div.on{color:var(--ink)}.sth-steps>div.on i{background:var(--jade,#5FC2A4)}
.sth-steps>div.now i{background:var(--warn,#F0A24A);animation:sth-pulse 1.6s ease-in-out infinite}
@keyframes sth-pulse{50%{box-shadow:0 0 0 3px var(--bg),0 0 0 7px rgba(240,162,74,.25)}}
.danger-text{color:#FF6961!important}
.sth-pub-stats{display:grid;grid-template-columns:repeat(3,1fr);padding:16px 0;border-radius:20px;background:var(--a1-card,var(--elev))}
.sth-pub-stats>div{padding:0 16px}.sth-pub-stats>div+div{box-shadow:inset .5px 0 0 var(--line)}
.sth-pub-stats b{display:block;font:800 30px/36px var(--sysd);font-variant-numeric:tabular-nums;color:var(--ink)}
.sth-pub-stats span{display:block;margin-top:2px;font:400 12px var(--sys);color:var(--ink2)}
`;
  document.head.appendChild(css);
  if (!P.icons.chart) P.icons.chart = '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" d="M4 19.5h16M6.5 16l4-5 3 3 4.5-6.5"/>';

  if (P.review) {
    P.review['studio-home'] = { kind: 'new', status: 'pending', date: '12-21', note: '主题工作室 · 我的工作室：一句想法 / 玩法模板两个入口，草稿 · 审核中 · 已发布 · 赛季四段；草稿弹层含试玩版、恢复、改编、送审、导出、删除' };
  }
})(window.Proto);
