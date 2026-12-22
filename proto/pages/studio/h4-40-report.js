/* studio-report · studio-report-list · studio-takedown · studio-appeal — report / takedown / appeal flow.
   Swift: StudioDirectory (StudioReleaseReport reasons UNSAFE_SITE 地点安全风险 / INAPPROPRIATE 内容不当 / PRIVACY 隐私风险 /
   RIGHTS 权利争议 / BROKEN 无法游玩; statuses PENDING 待独立复核 / DISMISSED 已驳回 / REVOKED 已撤销该版公开许可 /
   STALE 原发行已失效，已归档; one report per version per person — "此版本已有其他原因的举报"), StudioDirectoryBrowser
   (StudioReleaseReportForm 举报此公开版本 · 确认提交举报 · 按原编号重试 · 查看本人处理结果; StudioReleaseReportHistory 我的作品举报,
   目录修订 N · 单号尾码), StudioPublicPanel (revoked → possibleAppeal; appeal is a re-apply under the same grant, handled by
   another reviewer; 申诉已通过 → 请手动重新上架，旧目录记录不会自动恢复). Sample content is invented. */
(function (P) {
  'use strict';
  const H = P.sth4; const esc = P.esc; const A = P.a1; const I = H.I; const at = H.attrs;

  /* ---------- the report sheet (opened from a catalog page / the play menu) ---------- */
  H.reportSheet = (inPage) => ({ tall: true, title: '举报此版本', sub: '旧邮局的信 · 第 3 版', html: `<div class="sth4-lab">原因</div>
    <div class="a1-list" role="radiogroup">${H.reasons.map(([k, t, d], i) => `<div class="sth4-ci" role="radio" aria-checked="false" data-h4-reason="${k}"><span class="mk"></span><div class="tx"><b>${t}</b><span>${d}</span></div></div>`).join('')}</div>
    <div class="sth4-lab">场次（选填）</div>${H.chips(['不确定', '第 1 场', '第 2 场', '第 3 场', '第 4 场', '第 5 场', '第 6 场'], 0, 'scene')}
    ${(inPage ? H.dock : H.sdock)(`<button class="btn primary danger dim" aria-disabled="true" data-h4-need="reason" data-h4-why="请选择一个原因"${at(inPage ? { state: 'submitting' } : { push: 'studio-report', pstate: 'submitting' })}>提交举报</button>`, '作者看不到你的身份。恶意举报会影响账号信誉。每个版本每人只能举报一次。')}` });
  document.addEventListener('click', (e) => {
    const r = e.target.closest('[data-h4-reason]'); if (!r) return;
    r.parentElement.querySelectorAll('[data-h4-reason]').forEach((x) => { const on = x === r; x.classList.toggle('ok', on); x.setAttribute('aria-checked', String(on)); x.querySelector('.mk').innerHTML = on ? I('check', 14) : ''; });
    const sh = r.closest('.sheet, .screen'); const b = sh && sh.querySelector('[data-h4-need="reason"]');
    if (b) { b.classList.remove('dim'); b.setAttribute('aria-disabled', 'false'); }
  });
  ['studio-catalog-detail', 'studio-takedown'].forEach((id) => { if (P.pages[id]) { P.pages[id].sheets = P.pages[id].sheets || {}; P.pages[id].sheets.report = () => H.reportSheet(); } });
  if (P.pages['studio-catalog-detail']) {
    const nav = P.pages['studio-catalog-detail'].nav;
    nav.right[1].on.asheet.items[0] = { t: '举报此版本', sheet: 'report' };
  }

  P.page({
    id: 'studio-report', title: '举报', area: '主题工作室 · 举报', route: null,
    states: ['normal', 'submitting', 'success', 'duplicate', 'unknown', 'error', 'offline', 'signed-out'],
    nav: { title: '举报' },
    sheets: { report: () => H.reportSheet() },
    render: ({ state, ui }) => {
      if (state === 'signed-out') return `<div class="sth4">${A.signedOut({ detail: '登录后才能举报' })}</div>`;
      if (state === 'submitting') return `<div class="sth4">${H.res('wait', '正在提交举报', '请勿离开本页')}</div>`;
      if (state === 'success') return `<div class="sth4">${H.res('ok', '举报已提交', '待独立复核 · 单号尾码 9C41E0B2<br>处理后会通知你。')}${H.dock(H.btn('知道了', { back: '' }) + H.btn('查看本人处理结果', { push: 'studio-report-list' }, 'secondary'))}</div>`;
      if (state === 'duplicate') return `<div class="sth4">${H.res('info', '你已举报过这个版本', '此版本已有你以其他原因提交的举报，以下为原记录。')}${H.kv([['原因', '无法游玩'], ['状态', '待独立复核', 'warn'], ['单号尾码', '4D07A1E3']])}${H.dock(H.btn('知道了', { back: '' }) + H.btn('查看我的举报', { push: 'studio-report-list' }, 'secondary'))}</div>`;
      if (state === 'unknown') return `<div class="sth4">${H.res('warn', '提交结果未知', '网络中断。重试会沿用原单号，不会重复举报。')}${H.dock(H.btn('按原编号重试', { busy: '', 'busy-then': { state: 'success' } }) + H.btn('查看本人处理结果', { push: 'studio-report-list' }, 'secondary'))}</div>`;
      if (state === 'error') return `<div class="sth4">${H.res('bad', '没有提交成功', '这个版本已下架或已变化，请刷新后再试。')}${H.dock(H.btn('返回', { back: '' }) + H.btn('重试', { state: 'normal' }, 'secondary'))}</div>`;
      return `<div class="sth4">${state === 'offline' ? ui.offline() : ''}${H.storyCard()}${H.reportSheet(true).html}</div>`;
    },
    bind: (root, { state }) => { if (state === 'submitting') setTimeout(() => { if (root.isConnected) P.nav.setState('success'); }, 1100); },
  });

  P.page({
    id: 'studio-report-list', title: '我的举报', area: '主题工作室 · 举报', route: null,
    states: ['normal', 'loading', 'empty', 'error', 'signed-out'],
    nav: { title: '' },
    render: ({ state, ui }) => {
      const head = H.head('我的举报');
      if (state === 'signed-out') return `<div class="sth4">${head}${A.signedOut({ detail: '登录后查看举报进度' })}</div>`;
      if (state === 'loading') return `<div class="sth4">${head}${A.skel('rows', 4)}</div>`;
      if (state === 'error') return `<div class="sth4">${head}${A.error({ title: '未能核对结果' })}</div>`;
      if (state === 'empty') return `<div class="sth4">${head}${A.cuv({ icon: 'flag', title: '尚无举报记录', detail: '' })}</div>`;
      const rows = [
        ['雨停之前 · 第 3 版', '地点安全风险', '待独立复核', 'warn', '12月21日'],
        ['巷口那家面馆 · 第 1 版', '无法游玩', '已撤销该版公开许可', 'ok', '12月18日'],
        ['午后的胶片 · 第 1 版', '权利争议', '已驳回', 'off', '12月10日'],
        ['一天里的三扇门 · 第 1 版', '内容不当', '原发行已失效，已归档', 'off', '11月30日'],
      ];
      return `<div class="sth4">${head}${ui.seg(['全部', '处理中', '已完成'], 0, null, 'segmented').replace('class="seg', 'style="margin:12px 16px 0" class="seg')}
        <div class="a1-list" style="margin-top:12px">${rows.map(([t, r, s, tone, d], i) => `<div class="a1-row"${at({ sheet: 'detail' })} data-h4-ri="${i}"><div class="tx"><b>${t}</b><span>${r} · ${d}</span>${A.dot(s, tone)}</div>${P.icon('chev', 13).replace('<svg', '<svg class="cv"')}</div>`).join('')}</div>
        <div class="sth4-gf">每次处理后会通知你。举报人身份不会告诉作者。</div>
        <div class="sth4-btns"><button class="btn secondary" data-busy data-busy-then='{"toast":"没有更早的记录"}'>继续查看</button></div></div>`;
    },
    sheets: {
      detail: () => ({ medium: true, title: '举报详情', html: `${H.kv([['作品', '雨停之前 · 第 3 版'], ['原因', '地点安全风险'], ['状态', '待独立复核', 'warn'], ['目录修订', '4'], ['单号尾码', '9C41E0B2'], ['提交时间', '12月21日 08:40']])}<div class="sth4-btns"><button class="btn secondary" data-busy data-busy-then='{"toast":"状态未变化"}'>刷新结果</button></div>` }),
    },
    bind: (root, { state }) => { if (state === 'loading') setTimeout(() => { if (root.isConnected) P.nav.setState('normal'); }, 1200); },
  });

  /* ---------- author side: takedown notice ---------- */
  P.page({
    id: 'studio-takedown', title: '下架通知', area: '主题工作室 · 举报', route: null,
    states: ['normal', 'appeal', 'upheld', 'denied', 'loading', 'error'],
    nav: { title: '' },
    render: ({ state }) => {
      const head = H.head('下架通知');
      if (state === 'loading') return `<div class="sth4">${head}${A.skel('rows', 4)}</div>`;
      if (state === 'error') return `<div class="sth4">${head}${A.error({ title: '通知没有加载出来' })}</div>`;
      const s = H.story;
      const kv = H.kv([['作品', `${esc(s.title)} · 第 ${s.version} 版`], ['原因', '地点安全风险'], ['涉及场次', '第 3 场'], ['生效时间', '12月21日 11:30'], ['原公开范围', 'CN-310101 · 25%']]);
      const effects = `<div class="sth4-gt">影响</div><div class="a1-list">${[['停止目录展示', 'xmark'], ['进行中的队伍可以玩完本局', 'people'], ['其他版本不受影响', 'check']].map(([t, ic]) => A.row({ icon: ic, title: t, dense: 1, chev: false })).join('')}</div>`;
      const note = `<div class="sth4-gt">审核员说明</div><div class="sth4-banner" style="margin-top:0"><div><span>第 3 场位于施工围挡内，玩家需要翻越护栏。</span></div></div>`;
      if (state === 'appeal') return `<div class="sth4">${head}<div class="sth4-banner warn">${I('clock', 20)}<div><b>申诉处理中</b><span>由其他审核员处理 · 12月21日 14:02 提交</span></div></div>${kv}${note}${H.dock(H.btn('查看申诉', { push: 'studio-appeal', pstate: 'success' }, 'secondary'))}</div>`;
      if (state === 'upheld') return `<div class="sth4">${head}<div class="sth4-banner ok">${I('check', 20)}<div><b>申诉已通过</b><span>请手动重新上架，旧目录记录不会自动恢复。</span></div></div>${kv}${H.dock(H.btn('重新上架', { push: 'studio-publish', pstate: 'approved' }) + H.btn('稍后再说', { back: '' }, 'secondary'))}</div>`;
      if (state === 'denied') return `<div class="sth4">${head}<div class="sth4-banner bad">${I('xmark', 20)}<div><b>维持原决定</b><span>申诉审核员认为第 3 场仍不安全。</span></div></div>${kv}${H.dock(H.btn('修改后提交新版', { push: 'studio-editor' }) + H.btn('返回', { back: '' }, 'secondary'))}</div>`;
      return `<div class="sth4">${head}<div class="sth4-banner bad">${I('flag', 20)}<div><b>公开许可已撤销</b><span>举报经复核成立，本版已下架。</span></div></div>${kv}${note}${effects}
        ${H.dock(H.btn('申诉', { push: 'studio-appeal' }) + H.btn('修改后提交新版', { push: 'studio-editor' }, 'secondary'), '申诉由原审核员以外的人处理，原举报记录保留。查看 <a data-push="legal">公开目录规则</a>')}</div>`;
    },
    bind: (root, { state }) => { if (state === 'loading') setTimeout(() => { if (root.isConnected) P.nav.setState('normal'); }, 1200); },
  });

  /* ---------- author side: appeal form + outcomes ---------- */
  P.page({
    id: 'studio-appeal', title: '申诉', area: '主题工作室 · 举报', route: null,
    states: ['normal', 'filled', 'error', 'submitting', 'success', 'upheld', 'denied', 'withdrawn', 'unknown', 'offline'],
    nav: ({ state }) => ({ title: '', right: state === 'success' ? [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '撤回申诉', destructive: true, dialog: { title: '撤回申诉？', msg: '撤回后原决定生效，不能再次申诉这一单。', ok: '撤回', danger: true, then: { state: 'withdrawn' } } }] } } }] : [] }),
    render: ({ state, ui }) => {
      const head = H.head('申诉');
      if (state === 'submitting') return `<div class="sth4">${H.res('wait', '正在提交申诉', '请勿离开本页')}</div>`;
      if (state === 'success') return `<div class="sth4">${H.res('info', '申诉处理中', '由其他审核员处理，通常 1–3 个工作日。')}${H.kv([['申诉单', '#20455'], ['关联审核单', '#20418'], ['提交版本', '第 4 版'], ['提交时间', '12月21日 14:02']])}${H.dock(H.btn('知道了', { back: '' }) + H.btn('刷新状态', { busy: '', 'busy-then': { toast: '状态未变化 · 处理中' } }, 'secondary'))}</div>`;
      if (state === 'upheld') return `<div class="sth4">${H.res('ok', '申诉已通过', '请手动重新上架，旧目录记录不会自动恢复。')}${H.dock(H.btn('重新上架', { push: 'studio-publish', pstate: 'approved' }) + H.btn('稍后再说', { back: '' }, 'secondary'))}</div>`;
      if (state === 'denied') return `<div class="sth4">${H.res('bad', '维持原决定', '第 3 场仍要求进入施工区域。')}${H.kv([['申诉单', '#20455'], ['处理时间', '12月23日 10:15']])}${H.dock(H.btn('修改后提交新版', { push: 'studio-editor' }) + H.btn('返回', { back: '' }, 'secondary'))}</div>`;
      if (state === 'withdrawn') return `<div class="sth4">${H.res('info', '已撤回申诉', '原决定生效。可以修改后提交新版。')}${H.dock(H.btn('修改后提交新版', { push: 'studio-editor' }) + H.btn('返回', { back: '' }, 'secondary'))}</div>`;
      if (state === 'unknown') return `<div class="sth4">${H.res('warn', '提交结果未知', '重试会沿用原编号，不会重复申诉。')}${H.dock(H.btn('按原编号重试', { busy: '', 'busy-then': { state: 'success' } }) + H.btn('只查询结果', { busy: '', 'busy-then': { state: 'success', toast: '已核实 · 处理中' } }, 'secondary'))}</div>`;
      const filled = state === 'filled' || state === 'error';
      const err = state === 'error';
      return `<div class="sth4">${state === 'offline' ? ui.offline() : ''}${head}
        <div class="sth4-gt">申诉对象</div>${H.kv([['关联审核单', '#20418'], ['原决定', '撤销公开许可', 'bad'], ['原因', '地点安全风险']])}
        <div class="sth4-lab">用哪个版本申诉</div>${H.chips(['第 3 版（未修改）', '第 4 版（已修改）'], filled ? 1 : 0, 'ver')}
        <div class="sth4-lab">改了什么</div>${H.area('changed', '改动', 300, filled ? '把第 3 场挪到街心花园正门，全程不经过施工区。' : '', '写清楚改了哪一场、怎么改的')}
        <div class="sth4-lab">申诉理由</div>${H.area('why', '理由', 300, filled ? (err ? '详见 www.example.com' : '新位置在公共广场，白天和晚上都有照明。') : '', '1–300 字，不含链接或联系方式')}
        ${err ? '<p class="sth4-err">请移除链接、联系方式或私信原文</p>' : ''}
        <div style="height:14px"></div>${H.check('truth', '以上内容真实，并已按审核意见修改', filled && !err)}
        ${H.dock(`<button class="btn primary${filled && !err ? '' : ' dim'}" aria-disabled="${!(filled && !err)}" data-h4-need="changed,why,truth" data-h4-why="${err ? '请先修改申诉理由' : '请填写改动和理由，并勾选确认'}"${at({ dialog: { title: '提交申诉？', msg: '申诉会分给其他审核员。每一单只能申诉一次。', ok: '提交', then: { state: 'submitting' } } })}>提交申诉</button>`, '提交即表示你同意 <a data-push="legal">申诉规则</a>。申诉期间本版保持下架。')}</div>`;
    },
    bind: (root, { state }) => { if (state === 'submitting') setTimeout(() => { if (root.isConnected) P.nav.setState('success'); }, 1100); },
  });
})(window.Proto);
