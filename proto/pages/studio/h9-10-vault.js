/* studio-vault · studio-vault-version — the author's archive (StudioVault.swift, StudioVaultView.swift).
   Cloud works (≤ 3 works, ≤ 6 versions each, 1 MB total, 512 KB per script, 48 writes per custody period, custody
   expiry), local frozen versions to upload, and exports (a cloud version taken back as a new local draft).
   Per version: review status, take back as new draft, set as cloud current. Per work: delete (blocked while a version
   is under review). Locked items: a version under review, a full quota, an adapted frozen copy (keeps its source). */
(function (P) {
  'use strict';
  const H = P.h9, esc = P.esc, I = P.icon, at = H.at, R = P.r5;

  const WORKS = [
    { id: 'w1', title: '雾港来信', scenes: 6, cur: 3, vers: [
      { n: 3, when: '12月20日 22:14', kb: 148, review: 'pending' },
      { n: 2, when: '12月16日 19:02', kb: 141, review: 'approved' },
      { n: 1, when: '12月11日 09:40', kb: 120, review: 'rejected' }] },
    { id: 'w2', title: '旧城钟表铺', scenes: 4, cur: 1, adapted: true, vers: [
      { n: 2, when: '12月19日 15:31', kb: 96 },
      { n: 1, when: '12月18日 10:05', kb: 90 }] },
  ];
  const FROZEN = [
    { id: 'f1', title: '雾港来信', n: 4, when: '今天 09:12', kb: 152 },
    { id: 'f2', title: '夜航小站', n: 1, when: '昨天 21:47', kb: 64 },
    { id: 'f3', title: '旧城钟表铺', n: 3, when: '12月20日', kb: 98, adapted: true },
  ];
  const EXPORTS = [
    { title: '雾港来信', n: 2, when: '12月17日 08:30' },
    { title: '旧城钟表铺', n: 1, when: '12月18日 10:20' },
  ];
  const REVIEW = { pending: ['wait', '待审核'], approved: ['ok', '审核通过'], rejected: ['bad', '已退回'], withdrawn: ['off', '已撤回'] };

  const verRow = (w, v, opt) => {
    const cur = v.n === w.cur;
    const lockd = v.review === 'pending';
    const items = [{ t: '送审与状态', push: 'studio-vault-version', params: { w: w.id, n: v.n }, pstate: v.review || 'unsubmitted' },
      { t: '取回为新草稿', dialog: { title: `取回第 ${v.n} 版？`, msg: '另存到本机，不覆盖已有草稿。', ok: '取回', then: { busy: '', toast: '已另存为本机新草稿' } } }];
    if (!cur) items.push({ t: '设为云端当前版本', dialog: { title: `恢复云端第 ${v.n} 版？`, msg: `《${w.title}》的其他版本会保留。`, ok: '恢复', then: { toast: `第 ${v.n} 版已设为当前` } } });
    const rv = v.review ? REVIEW[v.review] : null;
    return `<button type="button" class="h9-ver${cur ? ' cur' : ''}"${opt.off ? ' disabled' : at({ asheet: { title: `《${w.title}》第 ${v.n} 版`, items } })} aria-label="第 ${v.n} 版${cur ? ' 当前' : ''}${rv ? ' ' + rv[1] : ''}">
      <span class="n">${v.n}</span><span class="t"><b>第 ${v.n} 版${cur ? ' · 当前' : ''}</b><span>${esc(v.when)} · ${v.kb} KB</span></span>
      ${rv ? R.badge(R.tone[rv[0]], rv[1]) : ''}${lockd ? `<span class="lk" aria-label="审核中，已锁定">${I('lock', 15)}</span>` : ''}${I('chev', 13).replace('<svg', '<svg class="r5-chev"')}</button>`;
  };
  const delDialog = (w) => (w.vers.some((v) => v.review === 'pending')
    ? { title: '先撤回待审申请', msg: `《${w.title}》第 3 版正在审核，撤回后才能删除。`, ok: '去撤回', then: { push: 'studio-vault-version', params: { w: w.id, n: 3 }, pstate: 'pending' } }
    : { title: '永久删除云端作品？', msg: `清除《${w.title}》全部 ${w.vers.length} 个云端版本。本机草稿和送审副本保留，已发布版本不会下架。`, ok: '永久删除', danger: true, then: { toast: '已删除云端作品' } });
  const work = (w, opt) => `<section class="h9-work" data-h9-work="${w.id}">
    <div class="h9-work-h"><b>${esc(w.title)}</b><button type="button" aria-label="更多"${opt.off ? ' disabled' : at({ asheet: { title: w.title, items: [
      { t: '追加一个冻结版', sheet: 'upload' }, { t: '已审版本', toast: '已审版本 2 个' }, { t: '删除云端作品', destructive: true, dialog: delDialog(w) }] } })}>${I('ellipsis', 18)}</button></div>
    <div class="h9-work-meta">${H.chip('st-cloud', `${w.vers.length} / 6 版`)}${H.chip('route', `${w.scenes} 场`)}${w.adapted ? H.chip('st-branch', '改编作品', 'warn') : ''}</div>
    ${w.vers.map((v) => verRow(w, v, opt)).join('')}
    ${w.vers.length < 6 ? `<button type="button" class="h9-add"${opt.off ? ' aria-disabled="true"' : at({ sheet: 'upload' })}>${I('plus', 16)}追加冻结版</button>` : `<div class="h9-add" aria-disabled="true">${I('lock', 15)}已满 6 版</div>`}
  </section>`;

  const meters = (o) => `<div class="h9-meters">${H.meter('作品', o.works, 3)}${H.meter('写入次数', o.writes, 48)}${H.meter('容量', o.kb, 1024, 'KB')}</div>`;
  const frozenList = (off, quota) => R.list(FROZEN.map((f) => ({
    icon: 'st-snow', tint: '#3A3129', title: `${f.title} · 本机第 ${f.n} 版`, sub: `${f.when} · ${f.kb} KB${f.adapted ? ' · 改编来源已保留' : ''}`,
    on: off ? null : { asheet: { title: `${f.title} · 本机第 ${f.n} 版`, items: [
      quota ? { t: '上传为新作品（已满 3 个）', dialog: { title: '云端已满 3 个作品', msg: '删除一个云端作品，或追加到已有作品。', ok: '知道了', cancel: false } }
        : { t: '上传为新作品', dialog: { title: '上传至云端？', msg: `《${f.title}》本机第 ${f.n} 版另存为新作品，包含完整剧情、答案及提示。请勿上传个人信息。`, ok: '上传', then: { state: 'normal', toast: '已核对云端版本' } } },
      { t: '追加到已有作品', sheet: 'upload' }] } },
  })), { foot: '冻结后才能上传' });
  const exportList = () => R.list(EXPORTS.map((e) => ({ icon: 'download', tint: '#3A3129', title: `${e.title} · 云端第 ${e.n} 版`, sub: `取回为新草稿 · ${e.when}`, on: { toast: '已在本机创作中打开' } })));
  P.icons.download = P.icons.download || '<path fill="currentColor" d="M11 3h2v9.2l3.3-3.3 1.4 1.4L12 16l-5.7-5.7 1.4-1.4 3.3 3.3zM4 18h16v2H4z"/>';

  P.page({
    id: 'studio-vault', title: '作品保管库', area: H.AREA, route: null, parent: 'me',
    states: ['normal', 'loading', 'empty', 'error', 'offline', 'quota', 'conflict', 'unconfirmed', 'expired', 'account-changed'],
    nav: { title: '作品保管库', right: [{ icon: 'plus', label: '上传冻结版', on: { sheet: 'upload' } }] },
    sheets: {
      upload: () => ({ medium: true, html: `<h4>上传冻结版</h4><div class="pad gap12">
        <div class="h9-opts" data-h9-radio>${FROZEN.map((f, i) => `<button type="button" class="h9-opt${i ? '' : ' on'}" role="radio" aria-checked="${!i}"><span class="rd"></span><b>${esc(f.title)} · 本机第 ${f.n} 版</b><small class="muted">${f.kb} KB</small></button>`).join('')}</div>
        <div class="h9-opts" data-h9-radio style="margin-top:8px">${['另存为新作品', '追加到《雾港来信》第 4 版'].map((t, i) => `<button type="button" class="h9-opt${i ? '' : ' on'}" role="radio" aria-checked="${!i}"><span class="rd"></span><b>${t}</b></button>`).join('')}</div>
        <button class="btn primary" data-busy data-busy-then='{"close":"","toast":"已上传 · 已核对云端版本"}'>上传</button>
        <p class="faint" style="margin:0;font-size:13px;text-align:center">含完整剧情、答案及提示 · 请勿上传个人信息</p></div>` }),
    },
    render: ({ state, ui }) => {
      if (state === 'loading') return `<div class="h9-head"><h2>作品保管库</h2></div>${H.skel(4)}`;
      if (state === 'error') return ui.error({ title: '暂时无法确认云端状态', detail: '本机内容未变化', label: '刷新' });
      if (state === 'account-changed') return ui.noPermission({ title: '账号已变化', detail: '请重新打开保管库', action: { label: '返回', on: { back: '' } } });
      if (state === 'empty') return `<div class="h9-head"><h2>作品保管库</h2><div class="row">${H.chip('clock', '保管至 1月20日')}</div></div>${meters({ works: 0, writes: 0, kb: 0 })}
        ${R.empty({ icon: 'st-archive', title: '云端还没有作品', sub: '先在本机冻结可试玩版本', action: { t: '上传冻结版', on: { sheet: 'upload' } } })}
        ${R.sec('本机冻结版')}${frozenList(false, false)}<div class="r5-gap"></div>`;
      if (state === 'expired') return `<div class="h9-head"><h2>作品保管库</h2><div class="row">${H.chip('clock', '保管已于 12月20日 结束', 'bad')}</div></div>
        ${H.note({ tone: 'bad', icon: 'lock', t: '临时保管已结束', sub: '云端版本已清除 · 已发布版本不受影响' })}
        ${R.sec('导出记录')}${exportList()}${R.sec('本机冻结版')}${frozenList(true, false)}<div class="r5-gap"></div>`;
      const off = state === 'offline';
      const quota = state === 'quota';
      const works = quota ? WORKS.concat([{ id: 'w3', title: '夜航小站', scenes: 3, cur: 1, vers: [{ n: 1, when: '今天 08:02', kb: 64 }] }]) : WORKS;
      const banner = off ? H.offline() : state === 'conflict' ? H.conflict() : state === 'unconfirmed' ? H.unconfirmed({ busy: '', 'busy-then': { state: 'normal', toast: '已核对云端版本' } }) : quota ? H.note({ tone: 'warn', icon: 'lock', t: '已满 3 个作品', sub: '删除一个作品后可新建' }) : '';
      const seg = ui.seg(['云端', '冻结版', '导出'], 0, 'vault');
      return `<div class="h9-head"><h2>作品保管库</h2><div class="row">${H.chip('clock', '保管至 1月20日 23:59')}${H.chip('st-cloud', `${works.length} / 3 作品`, quota ? 'warn' : '')}</div></div>
        ${banner}${meters({ works: works.length, writes: quota ? 31 : 7, kb: quota ? 612 : 548 })}
        <div style="height:20px"></div>${seg}<div style="height:14px"></div>
        ${ui.pane('vault', 0, works.map((w) => work(w, { off })).join('') + (quota ? `<div class="h9-add" aria-disabled="true" style="margin:0 16px;background:var(--card);border-radius:20px">${I('lock', 15)}新建作品 · 已满 3 个</div>` : ''))}
        ${ui.pane('vault', 1, frozenList(off, quota))}
        ${ui.pane('vault', 2, exportList())}
        <div class="r5-gap"></div>`;
    },
  });

  /* -------- version: review status -------- */
  P.page({
    id: 'studio-vault-version', title: '第 3 版', area: H.AREA, route: null, parent: 'studio-vault',
    states: ['unsubmitted', 'pending', 'approved', 'rejected', 'withdrawn', 'loading', 'error', 'offline', 'unconfirmed'],
    nav: { title: '《雾港来信》第 3 版' },
    render: ({ state, ui }) => {
      if (state === 'loading') return H.skel(3);
      if (state === 'error') return ui.error({ title: '审核状态读取失败', label: '刷新', on: { busy: '', 'busy-then': { state: 'pending' } } });
      const st = state === 'offline' || state === 'unconfirmed' || !(REVIEW[state] || state === 'unsubmitted') ? 'pending' : state;
      const rv = REVIEW[st];
      const head = `<div class="h9-head"><h2>云端第 3 版</h2><div class="row">${rv ? R.badge(R.tone[rv[0]], rv[1]) : R.badge(R.tone.off, '未送审')}${H.chip('route', '6 场')}${H.chip('st-cloud', '148 KB')}</div></div>`;
      const banner = state === 'offline' ? H.offline() : state === 'unconfirmed' ? H.unconfirmed({ busy: '', 'busy-then': { state: 'pending', toast: '已回读审核状态' } }) : '';
      const steps = [
        { t: '冻结并上传', sub: '12月20日 22:14', st: 'done' },
        { t: '送审', sub: st === 'unsubmitted' ? '' : '12月20日 22:20', st: st === 'unsubmitted' ? 'todo' : 'done' },
        { t: st === 'rejected' ? '已退回' : st === 'withdrawn' ? '已撤回' : '审核', sub: st === 'pending' ? '通常 1–3 个工作日' : st === 'approved' ? '12月21日 10:02' : st === 'rejected' ? '12月21日 11:40' : st === 'withdrawn' ? '12月21日 09:15' : '', st: st === 'pending' ? 'run' : st === 'approved' ? 'done' : st === 'rejected' ? 'fail' : st === 'withdrawn' ? 'fail' : 'todo' },
        { t: '可发布给受邀队长', st: st === 'approved' ? 'done' : 'todo' },
      ];
      const kv = R.kv([['作品', '雾港来信'], ['云端版本', '第 3 版 · 当前'], ['场数', '6'], ['保存时间', '12月20日 22:14'], ['大小', '148 KB']]);
      const fb = st === 'rejected' ? `${R.sec('审核说明')}<div class="r5-card"><p style="margin:0;font-size:15px;line-height:1.5">第 4 场提示与答案重复，请修改后另存新版再送审。</p></div>` : '';
      const cta = st === 'unsubmitted' ? R.cta('提交审核', { dialog: { title: '确认送审？', msg: '审核通过不会自动公开。', ok: '送审', then: { state: 'pending', toast: '已送审' } } })
        : st === 'pending' ? (state === 'offline' ? R.cta('撤回送审', null, { disabled: true }) : H.dangerCta('撤回送审', { dialog: { title: '确认撤回？', msg: '撤回后需另存新版再送审。', ok: '撤回', danger: true, then: { state: 'withdrawn', toast: '已撤回送审' } } }))
          : st === 'approved' ? R.cta('已审版本管理', { toast: '已审版本 2 个' }, { second: { t: '取回为新草稿', on: { toast: '已另存为本机新草稿' } }, two: true })
            : R.cta('取回为新草稿', { dialog: { title: '取回第 3 版？', msg: '另存到本机，不覆盖已有草稿。', ok: '取回', then: { toast: '已另存为本机新草稿' } } });
      return `${head}${banner}<div style="height:18px"></div>${R.tl(steps)}${fb}${R.sec('版本')}${kv}${cta}`;
    },
  });
})(window.Proto);
