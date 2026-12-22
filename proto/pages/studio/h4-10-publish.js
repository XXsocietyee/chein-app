/* studio-publish · 公开申请 — the author's publish application for one approved studio version.
   Swift: StudioPublicPanel (再审 statuses none / pending / approved / rejected / withdrawn / revoked / invalidated, actions
   申请免费公开再审 · 撤回再审申请 · 撤销公开授权 · 公开上架或回滚至本版 · 下架本版, region CN / CN-xxxxxx, rollout 1/10/25/50/100,
   reason 1–200 without links, unknown-result retry with the same request id), StudioPublisherGrant + View (personal
   grant, 30-day validity), StudioVaultView (送审 / 撤回送审, rejected = 已退回请修改), StudioDirectoryLog (变更记录),
   StudioRevisionPanel (追加新版并重新送审). Sample content is invented. */
(function (P) {
  'use strict';
  const H = P.sth4; const esc = P.esc; const A = P.a1; const I = H.I; const at = H.attrs;
  const S = H.story;

  const CHECK = [
    { k: 'title', t: '标题与封面', ok: 1, sub: '旧邮局的信 · 1 张封面' },
    { k: 'intro', t: '作品简介', ok: 1, sub: '86 / 200 字' },
    { k: 'script', t: '剧本已冻结', ok: 1, sub: '第 3 版 · 6 场' },
    { k: 'sites', t: '站点地点绑定', ok: 0, sub: '5 / 6 · 第 6 场未绑定地点' },
    { k: 'route', t: '路线模拟', ok: 1, sub: '4 条路线全部走通' },
    { k: 'safety', t: '安全提示', ok: 0, sub: '夜间站点需填写照明与人流说明' },
    { k: 'grant', t: '个人发布资格', ok: 1, sub: '有效至 1月19日' },
  ];
  const checklist = (allOk) => {
    const rows = CHECK.map((c) => Object.assign({}, c, { ok: allOk ? 1 : c.ok, sub: allOk && !c.ok ? (c.k === 'sites' ? '6 / 6' : '已填写') : c.sub }));
    const done = rows.filter((r) => r.ok).length;
    return `<div class="sth4-gt">发布前检查 · ${done}/${rows.length}</div><div class="a1-list">${rows.map((r) => `<div class="sth4-ci ${r.ok ? 'ok' : 'miss'}" role="button"${at(r.ok ? { toast: '已打开' + r.t } : { push: 'studio-editor', toast: '去补全' + r.t })}><span class="mk">${I(r.ok ? 'check' : 'warn', 14)}</span><div class="tx"><b>${esc(r.t)}</b><span>${esc(r.sub)}</span></div>${P.icon('chev', 13).replace('<svg', '<svg class="cv"')}</div>`).join('')}</div>
      <div class="sth4-meter" aria-hidden="true"><i style="width:${Math.round(done / rows.length * 100)}%"></i></div>`;
  };
  const steps = (cur, bad) => {
    const L = ['草稿', '审核', '通过', '公开'];
    return `<div class="sth4-step" aria-label="进度">${L.map((t, i) => `<div class="${i < cur ? 'done' : i === cur ? (bad ? 'cur bad' : 'cur') : ''}">${t}</div>`).join('')}</div>`;
  };
  const STATUS = {
    normal: ['草稿', 'off'], 'grant-missing': ['未申请', 'off'], 'in-review': ['审核中', 'warn'], 'changes-requested': ['退回修改', 'warn'],
    approved: ['已通过', 'ok'], live: ['已公开', 'ok'], rejected: ['已拒绝', 'red'], withdrawn: ['已撤回', 'off'], revoked: ['已撤销', 'red'], invalidated: ['已失效', 'off'],
  };
  const COMMENTS = [
    { n: 2, t: '褪色的邮戳', c: '台阶在早高峰人很多，建议把集合点挪到旁边的空地。', who: '审核员 A' },
    { n: 6, t: '寄往明天', c: '长椅附近晚上没有路灯，请补充照明说明或改成白天场次。', who: '审核员 A' },
  ];

  P.page({
    id: 'studio-publish', title: '公开申请', area: '主题工作室', route: null,
    states: ['normal', 'grant-missing', 'in-review', 'changes-requested', 'approved', 'live', 'rejected', 'withdrawn', 'revoked', 'invalidated', 'unknown', 'loading', 'error', 'offline', 'no-permission'],
    nav: ({ state }) => ({
      title: '',
      right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [
        { t: '审核记录', sheet: 'history' },
        { t: '公开版本变更记录', sheet: 'log' },
        { t: '我的作品举报', push: 'studio-report-list' },
        state === 'in-review' ? { t: '撤回审核申请', destructive: true, dialog: { title: '撤回审核申请？', msg: '撤回后本次审核终止，再次申请需重新排队。', ok: '撤回', danger: true, then: { state: 'withdrawn' } } }
          : state === 'approved' || state === 'live' ? { t: '撤销公开授权', destructive: true, dialog: { title: '撤销公开授权？', msg: '本版将失去公开资格并停止目录展示。恢复公开需要重新审核。', ok: '撤销', danger: true, then: { state: 'invalidated' } } }
            : { t: '在目录中预览', push: 'studio-catalog-detail' },
      ] } } }],
    }),
    sheets: {
      submit: () => ({ tall: true, title: '提交公开审核', html: `<div class="sth4-pad" style="margin:0 -16px">${H.storyCard()}</div>
        <div class="sth4-gt">送审内容</div>${H.kv([['版本', '第 3 版'], ['剧本场数', '6 场'], ['路线模拟', '4 条 · 已走通', 'ok'], ['费用', '免费']])}
        <div class="sth4-gf">完整剧本、答案和提示只提供给审核员。送审不会公开作品。</div>
        <div class="sth4-lab">确认</div>
        ${H.check('materials', '已取得全部素材授权', false, '图片、音乐、文字均为原创或已获授权')}
        ${H.check('privacy', '已完成隐私审核', false, '不要求拍摄、打听或记录他人信息')}
        ${H.sdock(`<button class="btn primary dim" aria-disabled="true" data-h4-need="materials,privacy" data-h4-why="请先勾选两项确认"${at({ dialog: { title: '提交公开审核？', msg: '提交后等待审核员处理，通常 1–3 个工作日。', ok: '提交', then: { state: 'in-review', toast: '已提交审核' } } })}>提交审核</button>`,
          '提交即表示你同意 <a data-push="legal">创作者发布规范</a>，并对作品原创与内容安全负责。')}` }),
      grant: () => ({ tall: true, title: '个人发布资格', html: `<div class="sth4-banner info">${I('info', 20)}<div><b>先申请资格，再逐个作品审核</b><span>资格通过后有效 30 天，只能免费公开发布。</span></div></div>
        <div class="sth4-gt">发布者身份</div>${H.kv([['身份登记', '已确认', 'ok'], ['账号', '纸灯工作室']])}
        <div class="sth4-lab">确认</div>${H.check('accept', '仅免费公开发布，承担作品原创与内容安全责任', false)}
        ${H.sdock(`<button class="btn primary dim" aria-disabled="true" data-h4-need="accept" data-h4-why="请先勾选确认"${at({ dialog: { title: '申请发布资格？', msg: '使用本人已登记的身份申请。此操作不会发布作品。', ok: '申请', then: { state: 'normal', toast: '资格已生效 · 有效 30 天' } } })}>申请发布资格</button>`, '资格可随时在此页主动放弃。放弃或到期后，已授权的作品不会自动恢复。')}` }),
      golive: () => ({ tall: true, title: '公开上架', html: `<div class="sth4-lab">公开范围</div>${H.chips(['全国', '指定地区'], 1, 'scope')}
        <div style="height:12px"></div>${H.input('地区代码', '310101', '六位数字', { num: 1, max: 6 })}<div class="sth4-gf">310101 · 上海 · 黄浦区。按玩家填写的城市筛选，不读取定位。</div>
        <div class="sth4-lab">队长放量</div>${H.chips(['1%', '10%', '25%', '50%', '100%'], 1, 'rollout')}<div class="sth4-gf">按队长计算。先小范围放量，确认没有问题再扩大。</div>
        <div class="sth4-lab">变更原因</div>${H.area('reason', '原因', 200, '首次公开，先在黄浦区小范围试运行。', '1–200 字，不含链接或联系方式')}
        ${H.sdock(`<button class="btn primary"${at({ dialog: { title: '公开上架本版？', msg: '地区 CN-310101 · 放量 10%\n本版将成为作品当前的公开版本。', ok: '公开上架', then: { state: 'live', toast: '已上架 · 已通过独立读回核实' } } })}>公开上架</button>`, '公开即表示作品遵守 <a data-push="legal">公开目录规则</a>。平台可因举报撤销公开许可。')}` }),
      remove: () => ({ tall: true, title: '下架本版', html: `<div class="sth4-banner warn">${I('warn', 20)}<div><b>下架后停止公开展示</b><span>正在进行中的队伍可以玩完本局。</span></div></div>
        <div class="sth4-lab">变更原因</div>${H.area('rmreason', '原因', 200, '', '1–200 字，不含链接或联系方式')}
        ${H.sdock(`<button class="btn primary danger dim" aria-disabled="true" data-h4-need="rmreason" data-h4-why="请填写至少 5 个字的原因"${at({ dialog: { title: '下架本版？', msg: '下架后可在此页重新上架，无需重新审核。', ok: '下架', danger: true, then: { state: 'approved', toast: '已下架' } } })}>下架本版</button>`, '原因会记入公开版本变更记录。')}` }),
      history: () => ({ tall: true, title: '审核记录', html: `<div class="a1-list" style="margin-top:4px">${[
        ['第 3 版 · 公开审核', '审核中', '12月20日 21:14', 'warn'], ['第 2 版 · 公开审核', '退回修改', '12月12日 · 2 条站点意见', 'warn'], ['第 2 版 · 审核副本', '已通过', '12月10日', 'ok'], ['第 1 版 · 审核副本', '已撤回', '12月2日', 'off'],
      ].map(([t, s, d, tone]) => `<div class="a1-row dn"${at({ toast: '已打开' + t })}><div class="tx"><b>${t}</b><span>${d}</span></div>${A.dot(s, tone)}</div>`).join('')}</div>` }),
      log: () => ({ tall: true, title: '公开版本变更记录', html: `<div class="a1-list" style="margin-top:4px">${[
        ['修订 4 · 第 3 版', 'CN-310101 · 25%', '扩大放量，近一周无举报'], ['修订 3 · 第 3 版', 'CN-310101 · 10%', '首次公开，先在黄浦区试运行'], ['修订 2 · 第 2 版', '已下架', '换成第 3 版前下架旧版'], ['修订 1 · 第 2 版', 'CN · 1%', '内测'],
      ].map(([t, v, r]) => `<div class="a1-row dn" style="cursor:default"><div class="tx"><b>${t}</b><span>${r}</span></div><span class="v">${v}</span></div>`).join('')}</div>
        <div class="sth4-btns"><button class="btn secondary" data-busy data-busy-then='{"toast":"没有更早的记录"}'>查看更早的记录</button></div>` }),
    },
    render: ({ state, ui }) => {
      if (state === 'loading') return `<div class="sth4">${H.head('公开申请')}${A.skel('rows', 1)}<div style="height:20px"></div>${A.skel('rows', 5)}</div>`;
      if (state === 'error') return `<div class="sth4">${H.head('公开申请')}${A.error({ title: '读取失败', detail: '资格、审核和公开版本没有读出来，已有数据未更新' })}</div>`;
      if (state === 'no-permission') return `<div class="sth4">${H.head('公开申请')}${A.cuv({ icon: 'lock', title: '只有作者可以查看', detail: '请切换到作品作者的账号', action: { label: '返回', on: { back: '' } } })}</div>`;
      const st = state === 'offline' ? 'normal' : state;
      const [word, tone] = STATUS[st] || STATUS.normal;
      let top = ''; let body = ''; let dock = '';
      const off = state === 'offline' ? ui.offline() : '';
      if (st === 'normal' || st === 'grant-missing') {
        if (st === 'grant-missing') top = `<div class="sth4-banner warn">${I('lock', 20)}<div><b>还没有个人发布资格</b><span>先申请资格，再提交作品审核。</span><div class="act"><button class="btn primary small"${at({ sheet: 'grant' })}>申请资格</button></div></div></div>`;
        body = checklist(false) + `<div class="sth4-gf">补全 2 项后可以提交。<button class="sth4-link"data-h4-fill>填入示例</button></div>`;
        dock = H.dock(`<button class="btn primary dim" aria-disabled="true" data-h4-need="never" data-h4-why="${st === 'grant-missing' ? '请先申请个人发布资格' : '还有 2 项未完成：站点地点、安全提示'}">提交审核</button><button class="btn secondary"${at({ toast: '已保存草稿' })}>保存草稿</button>`, '送审不会公开作品。通过后由你决定何时上架。');
      } else if (st === 'in-review') {
        top = `<div class="sth4-banner warn">${I('clock', 20)}<div><b>审核中</b><span>12月20日 21:14 提交 · 通常 1–3 个工作日</span></div></div>`;
        body = H.kv([['审核单', '#20418'], ['版本', '第 3 版'], ['排队位置', '第 4 位']]) + checklist(true);
        dock = H.dock(`<button class="btn secondary"${at({ busy: '', 'busy-then': { toast: '状态未变化 · 审核中' } })}>刷新状态</button><button class="btn line danger"${at({ dialog: { title: '撤回审核申请？', msg: '撤回后本次审核终止，再次申请需重新排队。', ok: '撤回', danger: true, then: { state: 'withdrawn' } } })}>撤回申请</button>`);
      } else if (st === 'changes-requested') {
        top = `<div class="sth4-banner warn">${I('pencil', 20)}<div><b>需要修改 2 处</b><span>改完后另存为第 4 版再提交，第 3 版保留。</span></div></div>`;
        body = `<div class="sth4-gt">站点意见</div>${COMMENTS.map((c) => `<div class="sth4-st"><div class="sth4-sth"><span class="no">${c.n}</span><div class="tx"><b>${esc(c.t)}</b><span>${esc(c.who)}</span></div><button class="cm"${at({ push: 'studio-editor', toast: '已打开第 ' + c.n + ' 场' })}>去修改</button></div><div class="sth4-cmt">${esc(c.c)}</div></div>`).join('')}
          <div class="sth4-gt">总体意见</div><div class="sth4-banner" style="margin-top:0"><div><span>故事完整，路线顺畅。两处安全问题改完即可通过。</span></div></div>`;
        dock = H.dock(`<button class="btn primary"${at({ dialog: { title: '追加第 4 版并重新提交？', msg: '用修改后的草稿作为第 4 版送审。第 3 版继续保留。', ok: '提交', then: { state: 'in-review', toast: '已提交第 4 版' } } })}>提交修改后的版本</button><button class="btn secondary"${at({ push: 'studio-editor' })}>打开编辑器</button>`);
      } else if (st === 'approved') {
        top = `<div class="sth4-banner ok">${I('check', 20)}<div><b>审核已通过</b><span>可以公开上架，也可以先留着。</span></div></div>`;
        body = H.kv([['公开版本', '尚未公开'], ['个人资格', '有效至 1月19日', 'ok'], ['受邀上架', '已开启']]) + `<div class="sth4-gt">路线模拟</div>${H.kv([['剧本场数', '6'], ['模拟路线数', '4'], ['累计经过场次', '22'], ['其中合作场次', '5']])}<div class="sth4-gf">系统按路线自动模拟，不代表玩家作答或实地验证。</div>`;
        dock = H.dock(`<button class="btn primary"${at({ sheet: 'golive' })}>公开上架</button><button class="btn secondary"${at({ push: 'studio-catalog-detail' })}>预览目录页</button>`);
      } else if (st === 'live') {
        top = `<div class="sth4-banner ok">${I('check', 20)}<div><b>已公开 · 第 3 版</b><span>上海 · 黄浦区 · 队长放量 25%</span></div></div>`;
        body = `<div class="sth4-gt">当前公开版本</div>${H.kv([['版本归属', '本版'], ['地区', 'CN-310101'], ['放量', '25%'], ['目录可见', '是', 'ok'], ['发布修订号', '4']])}
          <div class="sth4-gt">本周</div>${A.stats([{ v: '38', l: '参与人数', on: { push: 'studio-metrics' } }, { v: '72%', l: '完成比例', on: { push: 'studio-metrics' } }, { v: '待积累', l: '星级', on: { push: 'studio-metrics' } }])}
          <div class="a1-list" style="margin-top:16px">${A.row({ icon: 'route', title: '公开版本变更记录', dense: 1, on: { sheet: 'log' } })}${A.row({ icon: 'flag', title: '我的作品举报', value: '0', dense: 1, on: { push: 'studio-report-list' } })}</div>`;
        dock = H.dock(`<button class="btn primary"${at({ sheet: 'golive' })}>调整范围或放量</button><button class="btn line danger"${at({ sheet: 'remove' })}>下架本版</button>`);
      } else if (st === 'rejected') {
        top = `<div class="sth4-banner bad">${I('xmark', 20)}<div><b>审核未通过</b><span>第 4 场要求玩家进入居民楼道，存在隐私和安全风险。</span></div></div>`;
        body = H.kv([['审核单', '#20418'], ['处理时间', '12月21日 10:02']]) + `<div class="sth4-gf">可以修改后重新申请。认为判断有误，可以申诉，由其他审核员处理。</div>`;
        dock = H.dock(`<button class="btn primary"${at({ push: 'studio-appeal' })}>申诉</button><button class="btn secondary"${at({ push: 'studio-editor' })}>修改后重新申请</button>`);
      } else if (st === 'withdrawn') {
        top = `<div class="sth4-banner info">${I('info', 20)}<div><b>已撤回申请</b><span>自行撤回不会产生申诉。</span></div></div>`;
        body = checklist(true);
        dock = H.dock(`<button class="btn primary"${at({ sheet: 'submit' })}>重新提交审核</button>`, '再次提交需要重新排队。');
      } else if (st === 'revoked') {
        top = `<div class="sth4-banner bad">${I('flag', 20)}<div><b>公开许可已被撤销</b><span>因举报「地点安全风险」成立，本版已停止目录展示。</span><div class="act"><button class="btn secondary small"${at({ push: 'studio-takedown' })}>查看通知</button></div></div></div>`;
        body = H.kv([['公开版本', '已下架', 'bad'], ['原放量', '25%'], ['举报单尾码', '9C41E0B2']]);
        dock = H.dock(`<button class="btn primary"${at({ push: 'studio-appeal' })}>申诉</button><button class="btn secondary"${at({ push: 'studio-editor' })}>修改后提交新版</button>`);
      } else if (st === 'invalidated') {
        top = `<div class="sth4-banner info">${I('info', 20)}<div><b>授权已失效</b><span>个人资格到期或被放弃。重新申请资格后再提交。</span></div></div>`;
        body = H.kv([['个人资格', '已到期', 'bad'], ['公开版本', '已下架']]);
        dock = H.dock(`<button class="btn primary"${at({ sheet: 'grant' })}>重新申请资格</button>`, '新资格不会自动恢复原授权作品。');
      } else if (st === 'unknown') {
        top = `<div class="sth4-banner warn">${I('wifioff', 20)}<div><b>提交结果未知</b><span>网络中断，暂时无法确认是否已提交。重试不会重复提交。</span></div></div>`;
        body = checklist(true);
        dock = H.dock(`<button class="btn primary"${at({ busy: '', 'busy-then': { state: 'in-review', toast: '已核实 · 审核中' } })}>按原编号重试</button><button class="btn secondary"${at({ busy: '', 'busy-then': { state: 'normal', toast: '已读取最新状态 · 未提交' } })}>只查询结果</button>`);
      }
      const cur = { normal: 0, 'grant-missing': 0, 'in-review': 1, 'changes-requested': 1, approved: 2, live: 3, rejected: 1, withdrawn: 0, revoked: 3, invalidated: 2, unknown: 1 }[st];
      const bad = ['rejected', 'revoked', 'changes-requested'].includes(st);
      return `<div class="sth4">${off}${H.head('公开申请')}${H.storyCard({ on: { push: 'studio-editor' }, status: A.dot(word, tone) })}${steps(cur, bad)}${top}${body}${dock}</div>`;
    },
    bind: (root, { state }) => {
      if (state === 'loading') setTimeout(() => { if (root.isConnected) P.nav.setState('normal'); }, 1200);
      const fill = root.querySelector('[data-h4-fill]');
      if (fill) fill.addEventListener('click', () => {
        root.querySelectorAll('.sth4-ci.miss').forEach((r) => { r.classList.remove('miss'); r.classList.add('ok'); r.querySelector('.mk').innerHTML = I('check', 14); r.querySelector('.tx span').textContent = '已完成'; r.setAttribute('data-toast', '已打开'); r.removeAttribute('data-push'); });
        const m = root.querySelector('.sth4-meter i'); if (m) m.style.width = '100%';
        const gt = root.querySelector('.sth4-gt'); if (gt) gt.textContent = '发布前检查 · 7/7';
        const gf = fill.parentElement; fill.remove(); if (gf) gf.textContent = '全部完成，可以提交。'; P.toast('已填入示例');
        const pri = root.querySelector('.sth4-dock .btn.primary');
        if (pri && state !== 'grant-missing') { pri.classList.remove('dim'); pri.removeAttribute('data-h4-need'); pri.setAttribute('aria-disabled', 'false'); pri.setAttribute('data-sheet', 'submit'); }
      });
    },
  });
})(window.Proto);
