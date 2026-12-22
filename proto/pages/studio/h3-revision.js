/* studio · H3 · 版本 (studio-revision) and 版本对照 (studio-revision-compare).
   Based on App/StudioRevisionPanel.swift (取回与续作: 另存本机新草稿, 追加新版并重新送审, 送审结果待核实, 409 / 429),
   App/LocalStoryStudioView.swift (projectSection: editions list, 试玩 / 继续试玩, 恢复版本 + confirm, 查看本版试玩记录,
   只用玩法和路线新建主题, 导出 JSON; editor: 保存为本机试玩版 = freeze, 对照已冻结的版本 = differentSteps) and
   StudioRevisionDiff (新增 / 移除 / 修改 / 移动, 标题已改, 风格已改). Sample content is invented. */
(function (P) {
  'use strict';
  const H = P.sth3; const esc = P.esc; const ic = P.icon; const A = P.ui.attrs;

  const REMOTE_STATES = ['submitted', 'pending-verify', 'conflict', 'rate-limited', 'identical', 'version-limit'];

  function versionMenu(v) {
    const items = [
      { t: v.bookmark ? `继续试玩 · 第 ${v.bookmark} 场` : '试玩', push: 'studio-trial', params: { v: v.v } },
      { t: '与草稿对照', push: 'studio-revision-compare', params: { a: v.v, b: 'draft' } },
      { t: '查看本版试玩记录', push: 'studio-performance', params: { v: v.v } },
    ];
    if (!v.current) items.push({ t: '恢复版本', dialog: { title: '恢复此版本并替换当前草稿？', msg: '已有试玩版本和各自的书签都会保留。', ok: '恢复为当前版', then: { state: 'restored' } } });
    items.push({ t: '只用玩法和路线新建主题', toast: '已新建空白主题 · 保留玩法和路线' });
    items.push({ t: '导出 JSON（含谜底）', dialog: { title: '导出含谜底的 JSON？', msg: '文件包含完整剧本和解谜规则。', ok: '导出', then: { toast: '已导出 v' + v.v } } });
    return { title: `v${v.v} · ${v.at}`, items };
  }

  function versionRow(v, state) {
    const repair = v.repair && state === 'repair';
    const current = state === 'restored' ? v.v === 3 : v.current;
    const sub = repair ? `<span class="warn">${esc(v.repair)}</span>` : `<span>${v.scenes} 场 · ${v.routes} 条路线 · ${esc(v.at)}${v.bookmark ? ` · 书签第 ${v.bookmark} 场` : v.done ? ' · 已通关' : ''}</span>`;
    return `<div class="sth3-row" role="button" tabindex="0"${A({ asheet: versionMenu(v) })} style="cursor:pointer">
      <span class="sth3-num">v${v.v}</span>
      <div class="tx"><b>${esc(H.STORY)}${current ? H.pill('当前', 'acc') : ''}${repair ? H.pill('需修正', 'warn') : ''}</b>${sub}</div>
      <button class="sth3-play" aria-label="试玩 v${v.v}"${repair ? ' disabled' : ''}${A({ push: 'studio-trial', params: { v: v.v } })}>${ic('play', 14)}</button>
    </div>`;
  }

  function draftCard(state) {
    if (state === 'frozen') {
      return `<div class="sth3-card sth3-pad sth3-in">
        <div class="sth3-draft-h"><span class="sth3-ic acc">${ic('sth3-snow', 18)}</span><div><b>已冻结为 v5</b><span>草稿与 v5 一致</span></div></div>
        <div class="sth3-btns">${H.btn('试玩 v5', { push: 'studio-trial', params: { v: 5 } })}${H.btn('编辑草稿', { toast: '打开编辑主题' }, 'secondary')}</div>
      </div>`;
    }
    return `<div class="sth3-card sth3-pad">
      <div class="sth3-draft-h"><span class="sth3-ic">${ic('pencil', 16)}</span><div><b>草稿</b><span>相对 v4 · 12-21 22:05 编辑</span></div>
        <button class="sth3-x-link"${A({ push: 'studio-revision-compare', params: { a: 4, b: 'draft' } })}>${ic('sth3-compare', 18)}<em>对照</em></button></div>
      <div class="sth3-chips">${H.pill('修改 2', 'modified')}${H.pill('移动 1', 'moved')}${H.pill('标题未改')}${H.pill('风格未改')}</div>
      <div class="sth3-btns">
        <button class="btn primary sth3-btn"${A({ dialog: { title: '保存为本机试玩版 v5？', msg: '冻结后这一版不再改动，可随时试玩、对照或恢复。', ok: '冻结', then: { state: 'frozen' } } })}>${ic('sth3-snow', 16)} 冻结为 v5</button>
        ${H.btn('预览草稿', { push: 'studio-trial', params: { v: 'draft' } }, 'secondary')}
      </div>
    </div>`;
  }

  function localPane(state) {
    if (state === 'empty') {
      return draftCard('normal') + H.sec('已冻结的版本') + `<div class="sth3-card">${P.ui.empty({ icon: 'sth3-snow', title: '还没有冻结的版本', detail: '冻结草稿后可试玩和对照' })}</div>`;
    }
    const list = state === 'frozen' ? [{ v: 5, at: '12-21 22:10', scenes: 7, routes: 2, current: true }].concat(H.VERSIONS.map((v) => Object.assign({}, v, { current: false }))) : H.VERSIONS;
    const top = state === 'restored' ? H.banner('sth3-restore', '已恢复 v3 为当前草稿', 'ok', { label: '撤销', on: { state: 'normal' } })
      : state === 'repair' ? H.banner('warn', 'v2 需在草稿中修正后另存新版', 'warn') : '';
    return top + draftCard(state) + H.sec('已冻结的版本', `<button${A({ push: 'studio-revision-compare', params: { a: 3, b: 4 } })}>对照两版</button>`)
      + `<div class="sth3-card">${list.map((v) => versionRow(v, state)).join('')}</div>`
      + `<div class="sth3-foot">每个版本保留各自的试玩书签</div>`;
  }

  function remoteRows() {
    return `<div class="sth3-card">
      <div class="sth3-row" role="button" style="cursor:pointer"${A({ asheet: { title: '送审第 2 版', items: [{ t: '查看审核状态', toast: '审核中 · 已等待 1 天' }, { t: 'TEST 证据审核汇总', push: 'studio-trial-summary' }] } })}><span class="sth3-num">2</span><div class="tx"><b>送审第 2 版${H.pill('审核中', 'warn')}</b><span>12-19 送审 · 摘要 3f9a0c21e7b4</span></div>${ic('chev', 14).replace('<svg', '<svg class="chev"')}</div>
      <div class="sth3-row" role="button" style="cursor:pointer"${A({ asheet: { title: '送审第 1 版', items: [{ t: '查看审核状态', toast: '已通过 · 12-14' }, { t: 'TEST 证据审核汇总', push: 'studio-trial-summary', params: { v: 1 } }] } })}><span class="sth3-num">1</span><div class="tx"><b>送审第 1 版${H.pill('已通过', 'ok')}</b><span>12-13 送审 · 摘要 81d2e94b0a6c</span></div>${ic('chev', 14).replace('<svg', '<svg class="chev"')}</div>
    </div>`;
  }

  function remotePane(state) {
    if (state === 'signed-out') return P.ui.signedOut({ title: '登录后查看送审版本', detail: '送审记录保存在你的账号里' });
    if (state === 'no-permission') return P.ui.noPermission({ title: '没有送审资格', detail: '先申请个人公开发布资格', action: { label: '去申请', on: { toast: '打开个人公开发布资格' } } });
    let notice = '';
    let actions = '';
    const recover = { label: '另存本机新草稿', on: { dialog: { title: '另存一份到这台设备？', msg: '会保存完整剧本和解谜规则。能使用本机的人可以打开。已有草稿会保留。', ok: '另存', then: { toast: '已另存为本机草稿' } } } };
    if (state === 'pending-verify') {
      notice = H.banner('warn', '上次送审结果待核实', 'warn');
      actions = `<div class="sth3-card">
        <button class="sth3-row"${A({ busy: '', 'busy-then': { state: 'submitted' } })}><span class="sth3-ic">${ic('search', 16)}</span><div class="tx"><b>只查询结果</b></div></button>
        <button class="sth3-row"${A({ busy: '', 'busy-then': { state: 'submitted' } })}><span class="sth3-ic">${ic('sth3-restore', 16)}</span><div class="tx"><b>用原请求重试</b></div></button></div>`;
    } else if (state === 'submitted') {
      notice = H.banner('sth3-seal', '已查回第 3 版 · 审核状态请刷新送审记录', 'ok', { label: '刷新', on: { busy: '', 'busy-then': { toast: '第 3 版 · 审核中' } } });
    } else {
      if (state === 'conflict') notice = H.banner('warn', '版本已变化 · 请回到保管库和送审记录核对', 'warn', { label: '核对', on: { state: 'normal' } });
      if (state === 'rate-limited') notice = H.banner('clock', '操作过于频繁，请稍后再试', 'warn');
      if (state === 'identical') notice = H.banner('info', '原稿与所选版本完全相同', '');
      if (state === 'version-limit') notice = H.banner('lock', '已达 6 版上限 · 不能再追加', 'warn');
      const off = state === 'version-limit' || state === 'rate-limited';
      actions = `<div class="sth3-card">
        <button class="sth3-row${off ? ' dis' : ''}"${off ? '' : A({ sheet: 'append', full: '' })}><span class="sth3-ic acc">${ic('plus', 16)}</span><div class="tx"><b>追加新版并重新送审</b><span>作为第 3 版 · 旧版继续保留</span></div>${ic('chev', 14).replace('<svg', '<svg class="chev"')}</button>
      </div>`;
    }
    return notice + H.sec('送审记录') + remoteRows() + H.sec('续作') + actions
      + `<div class="sth3-card" style="margin-top:10px"><button class="sth3-row"${A({ dialog: recover.on.dialog })}><span class="sth3-ic">${ic('tray', 16)}</span><div class="tx"><b>${recover.label}</b><span>从送审第 2 版取回</span></div></button>
         <button class="sth3-row"${A({ push: 'studio-trial-summary' })}><span class="sth3-ic">${ic('sth3-seal', 16)}</span><div class="tx"><b>TEST 证据审核汇总</b></div>${ic('chev', 14).replace('<svg', '<svg class="chev"')}</button></div>`;
  }

  if (!document.getElementById('sth3-rev-style')) {
    const st = document.createElement('style');
    st.id = 'sth3-rev-style';
    st.textContent = `
.sth3-draft-h{display:flex;align-items:center;gap:12px}
.sth3-draft-h>div{flex:1;min-width:0}
.sth3-draft-h b{display:block;font:600 17px/22px var(--sys)}
.sth3-draft-h span{display:block;margin-top:2px;font:400 13px/18px var(--sys);color:var(--ink3)}
.sth3-x-link{display:flex;flex-direction:column;align-items:center;gap:2px;border:0;background:none;color:var(--ink2);cursor:pointer;padding:0}
.sth3-x-link em{font:500 11px/1 var(--sys);font-style:normal}
.sth3-chips{display:flex;flex-wrap:wrap;gap:6px;margin-top:12px}.sth3-chips .sth3-pill{margin-left:0}
.sth3-btn svg{vertical-align:-3px}
.sth3-radio{flex:0 0 auto;width:22px;height:22px;border-radius:50%;display:grid;place-items:center;box-shadow:inset 0 0 0 1.5px var(--ink3);color:#fff}
.sth3-radio svg{opacity:0;transform:scale(.4);transition:transform .35s var(--spring),opacity .2s}
.sth3-row.sel .sth3-radio{background:var(--accent);box-shadow:none}.sth3-row.sel .sth3-radio svg{opacity:1;transform:none}
/* compare */
.sth3-cmp-h{display:flex;align-items:center;justify-content:center;gap:10px;margin:2px 0 12px}
.sth3-cmp-h .arr{color:var(--ink3)}
.sth3-cmp-sum{display:flex;flex-wrap:wrap;gap:6px;justify-content:center;margin-bottom:14px}.sth3-cmp-sum .sth3-pill{margin-left:0}
.sth3-cmp-cols{display:grid;grid-template-columns:1fr 1fr;gap:8px;margin:0 0 6px;font:600 12px/16px var(--sys);color:var(--ink3);text-align:center}
.sth3-cmp-row{display:grid;grid-template-columns:1fr 1fr;gap:8px;width:100%;padding:0;border:0;background:none;color:inherit;font:inherit;text-align:left;cursor:pointer;margin-bottom:8px;transition:transform .3s var(--spring)}
.sth3-cmp-row:active{transform:scale(.98)}
.sth3-cmp-cell{position:relative;box-sizing:border-box;min-height:66px;padding:10px 12px 10px 14px;border-radius:14px;background:var(--elev);overflow:hidden}
.sth3-cmp-cell b{display:block;font:600 14px/19px var(--sys)}
.sth3-cmp-cell span{display:block;margin-top:3px;font:400 12px/16px var(--sys);color:var(--ink3)}
.sth3-cmp-cell.void{background:transparent;box-shadow:inset 0 0 0 1px var(--line);display:grid;place-items:center;color:var(--ink3);font:400 12px/1 var(--sys)}
.sth3-cmp-row[data-k] .sth3-cmp-cell:not(.void)::before{content:"";position:absolute;left:0;top:0;bottom:0;width:4px;background:var(--hl)}
.sth3-cmp-row[data-k] .sth3-cmp-cell:not(.void){background:color-mix(in srgb,var(--hl) 12%,var(--elev))}
.sth3-cmp-row[data-k="modified"]{--hl:#FF9F0A}.sth3-cmp-row[data-k="added"]{--hl:#5FC2A4}.sth3-cmp-row[data-k="removed"]{--hl:#FF6961}.sth3-cmp-row[data-k="moved"]{--hl:#64AAFF}
.sth3-cmp-tag{position:absolute;right:8px;top:8px}
.sth3 .sth3-cmp-only .sth3-cmp-row:not([data-k]){display:none}
.sth3-dock{position:sticky;bottom:0;z-index:5;margin:0 -16px;padding:14px 16px 30px;background:linear-gradient(transparent,var(--bg) 22px)}
.sth3-dock .sth3-btn{margin-top:0}
.sth3-fd{display:grid;grid-template-columns:72px 1fr 1fr;gap:8px;padding:12px 16px;font:400 14px/19px var(--sys)}
.sth3-fd+.sth3-fd{box-shadow:inset 0 .5px 0 var(--line)}
.sth3-fd em{font-style:normal;color:var(--ink3)}
.sth3-fd s{color:var(--ink3)}
.sth3-fd b{font-weight:600;color:var(--ink)}
`;
    document.head.appendChild(st);
  }

  P.page({
    id: 'studio-revision',
    title: '版本',
    area: '主题工作室',
    route: null,
    states: ['normal', 'loading', 'empty', 'error', 'offline', 'frozen', 'restored', 'repair', 'signed-out', 'no-permission',
      'submitted', 'pending-verify', 'conflict', 'rate-limited', 'identical', 'version-limit'],
    nav: {
      title: '版本',
      right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [
        { t: '导出 JSON（含谜底）', dialog: { title: '导出含谜底的 JSON？', msg: '文件包含完整剧本和解谜规则。', ok: '导出', then: { toast: '已导出草稿' } } },
        { t: '节奏与性能', push: 'studio-performance' },
        { t: '我的通关凭证', push: 'studio-completion' },
        { t: '清除全部本机版本和书签', destructive: true, dialog: { title: '清除全部本机版本和书签？', msg: '草稿、冻结版本和书签都会删除，不能恢复。', ok: '删除主题', danger: true, then: { state: 'empty' } } },
      ] } } }],
    },
    sheets: {
      append: () => ({
        title: '追加送审',
        tall: true,
        html: `<div class="sth3" style="padding-bottom:24px">
          <div class="sth3-sec"><b>当前保管库</b><button${A({ busy: '', 'busy-then': { toast: '已读取保管库' }, keep: '' })}>重新读取</button></div>
          <div class="sth3-card" data-sth3-pick>
            <button class="sth3-row sel" data-pick="a" data-digest="摘要 c41e77a0b912"><span class="sth3-ic">${ic('plus-doc', 16)}</span><div class="tx"><b>${esc(H.STORY)}</b><span>云稿第 4 版 · 摘要 c41e77a0b912</span></div><span class="sth3-radio">${ic('check', 13)}</span></button>
            <button class="sth3-row" data-pick="b" data-digest="摘要 07bd5513fe20"><span class="sth3-ic">${ic('plus-doc', 16)}</span><div class="tx"><b>${esc(H.STORY)} · 雨夜版</b><span>云稿第 2 版 · 摘要 07bd5513fe20</span></div><span class="sth3-radio">${ic('check', 13)}</span></button>
          </div>
          <div class="sth3-sec"><b>新稿</b></div>
          <div class="sth3-card">
            <div class="sth3-row"><div class="tx"><b>《${esc(H.STORY)}》</b><span data-sth3-digest>摘要 c41e77a0b912</span></div><span class="v">第 3 版</span></div>
          </div>
          <div class="sth3-foot">新版本需要单独授权上架，旧版继续保留</div>
          <button class="btn primary sth3-btn"${A({ dialog: { title: '确认追加送审版？', msg: `将《${H.STORY}》的完整云稿作为《${H.STORY}》第 3 版送审。新版本需要单独授权上架，旧版继续保留。`, ok: '追加送审', then: { state: 'submitted' } } })}>核对并送审</button>
        </div>`,
      }),
    },
    render: ({ state, ui }) => {
      if (state === 'loading') return `<div class="sth3">${ui.seg(['本机', '送审'], 0)}<div class="sk" style="height:150px;border-radius:20px"></div><div style="height:30px"></div>${ui.skeleton('list')}</div>`;
      if (state === 'error') return `<div class="sth3">${ui.error({ title: '版本读取失败', detail: '本机草稿未改动' })}</div>`;
      const remoteFirst = REMOTE_STATES.includes(state) || state === 'signed-out' || state === 'no-permission';
      const sel = remoteFirst ? 1 : 0;
      return `<div class="sth3">${state === 'offline' ? ui.offline() : ''}
        ${ui.seg(['本机', '送审'], sel, 'sth3rev')}
        ${ui.pane('sth3rev', 0, localPane(state), sel)}
        ${ui.pane('sth3rev', 1, state === 'offline' ? H.banner('wifioff', '离线时不能送审', 'warn') + remoteRows() : remotePane(state), sel)}
      </div>`;
    },
  });
  H.review('studio-revision', '版本：本机冻结版本列表（试玩 / 对照 / 恢复 / 试玩记录 / 导出）、冻结草稿、送审记录与追加送审、待核实 / 409 / 429 / 相同 / 6 版上限');

  /* ---------------- compare ---------------- */
  const label = (x) => (x === 'draft' ? '草稿' : 'v' + x);
  function pickMenu(side, params) {
    const opts = [4, 3, 2, 1].map((v) => ({ t: 'v' + v, push: 'studio-revision-compare', params: Object.assign({}, params, { [side]: v }) }));
    if (side === 'b') opts.unshift({ t: '草稿', push: 'studio-revision-compare', params: Object.assign({}, params, { b: 'draft' }) });
    return { title: side === 'a' ? '左侧版本' : '右侧版本', items: opts };
  }

  P.page({
    id: 'studio-revision-compare',
    title: '对照',
    area: '主题工作室',
    route: null,
    large: false,
    states: ['normal', 'loading', 'error', 'identical', 'only-one'],
    nav: { title: '对照' },
    render: ({ state, params, ui }) => {
      const a = params.a || 3; const b = params.b || 4;
      if (state === 'loading') return `<div class="sth3"><div class="sk" style="height:34px;width:60%;margin:4px auto 14px;border-radius:17px"></div>${'<div class="sk" style="height:66px;border-radius:14px;margin-bottom:8px"></div>'.repeat(6)}</div>`;
      if (state === 'error') return `<div class="sth3">${ui.error({ title: '无法读取所选版本' })}</div>`;
      if (state === 'only-one') return `<div class="sth3">${ui.empty({ icon: 'sth3-compare', title: '只有一个冻结版本', detail: '再冻结一版后可对照', action: { label: '返回版本', on: { back: '' } } })}</div>`;
      const key = state === 'identical' ? '' : (b === 'draft' ? a + '-draft' : Math.min(a, b) + '-' + Math.max(a, b));
      const diff = (state === 'identical' || a === b) ? {} : (H.DIFF[key] || H.DIFF['3-4']);
      const counts = {}; Object.values(diff).forEach((k) => { counts[k] = (counts[k] || 0) + 1; });
      const sum = Object.keys(counts).length
        ? Object.keys(H.DIFF_LABEL).filter((k) => counts[k]).map((k) => H.pill(`${H.DIFF_LABEL[k]} ${counts[k]}`, k)).join('') + H.pill('标题未改') + H.pill('风格未改')
        : H.pill('逐场玩法和路线一致', 'ok');
      const rows = H.STATIONS.map((s) => {
        const k = diff[s.key];
        const left = k === 'added' ? '<div class="sth3-cmp-cell void">无</div>'
          : `<div class="sth3-cmp-cell"><b>${s.n} ${esc(s.name)}</b><span>${esc(k === 'modified' && s.key === 's3' ? '输入数字' : s.game)} · ${esc(s.route)}${k === 'moved' ? ' · 原第 5 场' : ''}</span></div>`;
        const right = k === 'removed' ? '<div class="sth3-cmp-cell void">已移除</div>'
          : `<div class="sth3-cmp-cell"><b>${s.n} ${esc(s.name)}</b><span>${esc(s.game)} · ${esc(s.route)}</span>${k ? `<span class="sth3-cmp-tag">${H.pill(H.DIFF_LABEL[k], k)}</span>` : ''}</div>`;
        return `<button class="sth3-cmp-row"${k ? ` data-k="${k}"` : ''}${A({ sheet: 'cmp-' + (k ? s.key : 'same') })}>${left}${right}</button>`;
      }).join('');
      const p = { a, b };
      return `<div class="sth3">
        <div class="sth3-cmp-h">${H.menuBtn(label(a), pickMenu('a', p))}<span class="arr">${ic('chev', 14)}</span>${H.menuBtn(label(b), pickMenu('b', p))}</div>
        <div class="sth3-cmp-sum">${sum}</div>
        ${ui.seg(['全部场次', '仅看变化'], 0)}
        <div class="sth3-cmp-cols"><span>${label(a)}</span><span>${label(b)}</span></div>
        <div data-sth3-cmp>${rows}</div>
        <div class="sth3-dock">${b === 'draft'
          ? `<button class="btn primary sth3-btn"${A({ dialog: { title: `恢复 ${label(a)} 并替换当前草稿？`, msg: '已有试玩版本和各自的书签都会保留。', ok: '恢复为当前版', then: { back: '' } } })}>恢复 ${label(a)}</button>`
          : `<button class="btn primary sth3-btn"${A({ push: 'studio-trial', params: { v: b } })}>试玩 ${label(b)}</button>`}</div>
      </div>`;
    },
    bind: (root) => {
      const seg = root.querySelector('.sth3 .seg');
      const box = root.querySelector('[data-sth3-cmp]');
      if (seg && box) seg.addEventListener('click', (e) => { const b = e.target.closest('button[data-p]'); if (b) box.classList.toggle('sth3-cmp-only', b.dataset.p === '1'); });
    },
  });
  // one field-diff sheet per station
  const cmpDef = P.pages['studio-revision-compare'];
  cmpDef.sheets = {};
  H.STATIONS.forEach((s) => {
    cmpDef.sheets['cmp-' + s.key] = () => ({
      title: `第 ${s.n} 场 · ${s.name}`,
      html: `<div class="sth3" style="padding-bottom:20px"><div class="sth3-card">
        <div class="sth3-fd"><em></em><em>旧</em><em>新</em></div>
        ${(H.FIELD_DIFF[s.key] || [['玩法', s.game, s.game]]).map(([f, o, n]) => `<div class="sth3-fd"><em>${esc(f)}</em><s>${esc(o)}</s><b>${esc(n)}</b></div>`).join('')}
      </div>
      <div class="sth3-btns">${H.btn('编辑本场', { toast: '打开编辑场景 · 第 ' + s.n + ' 场' }, 'secondary')}${H.btn('从这一场试玩', { push: 'studio-trial', params: { v: 'draft', at: s.key } })}</div></div>`,
    });
  });
  cmpDef.sheets['cmp-same'] = () => ({ title: '这一场没有变化', html: `<div class="sth3" style="padding-bottom:20px">${H.banner('check', '玩法、路线和文案一致', 'ok')}<button class="btn secondary sth3-btn" data-close>好</button></div>` });
  H.review('studio-revision-compare', '对照：两版并排，变化场次按 修改 / 新增 / 移除 / 移动 高亮，仅看变化，逐项字段对照，恢复');
})(window.Proto);
