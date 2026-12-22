/* studio · H1 · studio-directory 公开作品 — browse free public works by region, open one for the team, adapt, report.
   Based on: StudioDirectoryBrowser.swift (region field → 查看公开作品, cards: 第 N 版 · N 场 · 免费 · 改编来源,
   继续查看 paging, notices: 暂无对本队开放的作品 / 本页没有适用作品 / 无法读取公开作品 / 服务器与当前玩法目录不一致,
   验签公钥未配置 → 暂不能开局, alert 为本队开启这个版本？ 确认开局; StudioReleaseReportForm 举报原因 + 确认提交举报 +
   查看本人处理结果; StudioDirectoryLog 公开版本变更), StudioDirectory.swift (StudioDirectoryPage.Card fields, report
   reasons and statuses, routes browse / history / launch), StudioAdaptationView.swift (改编 entry),
   StudioRemotePreviewChannel.swift (shown to the team leader only). Works listed are invented. */
(function (P) {
  'use strict';
  const S = P.studioH1;
  const esc = P.esc;
  const I = P.icon;
  const at = (o) => P.ui.attrs(o);
  let city = 0;

  const card = (w, i, off) => `<button class="sth-dir-card sth-in${off ? ' off' : ''}" style="animation-delay:${(i % 4) * 0.04}s" data-sheet="work-${w.id}" aria-label="${esc(w.title)}">
      ${S.cover(w.title, w.style, { z: 76, r: 16 })}
      <div class="tx"><b>${esc(w.title)}</b><span>第 ${w.v} 版 · ${w.scenes} 场 · 免费</span>${w.source ? `<span class="src">${I('sth-branch', 12)}改编自 ${esc(w.source)}</span>` : ''}</div>
      ${I('chev', 13).replace('<svg', '<svg class="cv"')}
    </button>`;

  P.page({
    id: 'studio-directory', title: '公开作品', area: '主题工作室', route: null, parent: 'studio-home',
    states: ['normal', 'more', 'loading', 'empty', 'page-empty', 'error', 'catalog-mismatch', 'signing-unavailable', 'not-leader', 'launching', 'offline', 'signed-out'],
    nav: (ctx) => (ctx.state === 'signed-out' ? {} : { right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '我的作品举报', sheet: 'reports' }, { t: '刷新', state: 'loading' }] } } }] }),
    render: ({ state }) => {
      if (state === 'signed-out') return S.cuv({ icon: 'person', title: '登录后查看公开作品', action: { label: '登录', on: { push: 'login' } } });
      const region = `<div class="sth-dir-region"><button class="sth-dir-city" data-sheet="region" aria-label="地区：${esc(S.CITIES[city][0])}">${I('pin', 14)}${esc(S.CITIES[city][0])}${I('down', 12)}</button><span>${state === 'not-leader' ? '只看 · 由队长开局' : '为「周六夜行小队」开局'}</span></div>`;
      if (state === 'loading') return `${region}<div class="sth-dir-list">${'<div class="sth-dir-card"><span class="sk" style="width:76px;height:76px;border-radius:16px;flex:none"></span><div class="tx"><span class="sk" style="display:block;height:16px;width:60%"></span><span class="sk" style="display:block;height:12px;width:40%;margin-top:8px"></span></div></div>'.repeat(4)}</div>`;
      if (state === 'error') return `${region}${S.cuv({ icon: 'wifioff', title: '无法读取公开作品', action: { label: '重新加载', on: { busy: '', 'busy-then': { state: 'normal' } }, primary: false } })}`;
      if (state === 'offline') return `${region}${S.cuv({ icon: 'wifioff', title: '离线', detail: '连上网络后查看公开作品', action: { label: '重试', on: { busy: '', 'busy-then': { state: 'normal' } }, primary: false } })}`;
      if (state === 'catalog-mismatch') return `${region}${S.cuv({ icon: 'warn', title: '玩法目录与服务器不一致', detail: '刷新后再试', action: { label: '刷新', on: { busy: '', 'busy-then': { state: 'normal' } }, primary: false } })}`;
      if (state === 'empty') return `${region}${S.cuv({ icon: 'sth-globe', title: '暂无对本队开放的作品', detail: '换个地区看看', action: { label: '选择地区', on: { sheet: 'region' }, primary: false } })}`;
      const list = state === 'page-empty' ? [] : state === 'more' ? S.directory.concat(S.directoryMore) : S.directory;
      const off = state === 'signing-unavailable';
      const top = off ? S.banner('lock', '当前环境暂不能开局 · 可以浏览和举报', 'warn') : state === 'launching' ? S.banner('sth-hourglass', '正在为本队开局…') : '';
      const body = list.length ? `<div class="sth-dir-list">${list.map((w, i) => card(w, i, false)).join('')}</div>` : S.cuv({ icon: 'tray', title: '本页没有适用作品', detail: '可以继续查看下一页' });
      const more = state === 'more' ? '<div class="sth-gf" style="text-align:center">没有更多了</div>' : `<div class="sth-pad" style="margin-top:16px"><button class="btn secondary" style="width:100%" data-busy data-busy-then='{"state":"more"}'>继续查看</button></div>`;
      return `${top}${region}${body}${more}<div class="sth-sp"></div>`;
    },
    bind: (root, ctx) => {
      if (ctx.state === 'launching') setTimeout(() => { if (root.isConnected) { P.toast('已开局 · 本队按此版本继续'); P.nav.setState('normal'); } }, 1600);
    },
    sheets: {
      region: () => ({ title: '地区', html: `<div class="sth-list">${S.CITIES.map((c, i) => `<div class="sth-row" data-sth-city="${i}">${I('pin', 16).replace('<svg', '<svg style="color:var(--ink3)"')}<div class="tx"><b>${esc(c[0])}</b></div>${i === city ? I('check', 16).replace('<svg', '<svg style="color:var(--link)"') : ''}</div>`).join('')}</div>` }),
      reports: () => P.pages['studio-home'].sheets.reports(),
    },
  });
  const def = P.pages['studio-directory'];

  document.addEventListener('click', (e) => {
    const r = e.target.closest('[data-sth-city]'); if (!r) return;
    city = +r.dataset.sthCity; if (P.closeOverlays) P.closeOverlays();
    setTimeout(() => P.nav.setState(city === 6 ? 'empty' : 'loading'), 200);
    if (city !== 6) setTimeout(() => { const t = P.nav.stack().slice(-1)[0]; if (t && t.id === 'studio-directory' && t.state === 'loading') P.nav.setState('normal'); }, 1300);
  });

  S.directory.concat(S.directoryMore).forEach((w) => {
    def.sheets['work-' + w.id] = (ctx) => {
      const leader = ctx.state !== 'not-leader'; const canLaunch = ctx.state !== 'signing-unavailable';
      const launch = { dialog: { title: '为本队开启这个版本？', msg: `《${w.title}》第 ${w.v} 版。开局后本队按此版本继续，不产生费用。`, ok: '确认开局', then: { state: 'launching' } } };
      const reasons = { title: '举报原因', items: S.REPORT.map(([k, n]) => ({ t: n, dialog: { title: `确认提交举报：${n}？`, msg: `《${w.title}》第 ${w.v} 版`, ok: '确认提交举报', danger: true, then: { toast: '已提交 · 待独立复核' } } })) };
      return { title: w.title, html: `<div class="sth-pad"><div class="sth-dir-hd">${S.cover(w.title, w.style, { z: 88, r: 18 })}<div><span>第 ${w.v} 版 · ${w.scenes} 场 · 免费 · ${esc(w.region)}</span>${w.source ? `<span>改编自 ${esc(w.source)}</span>` : ''}</div></div></div>
        <div class="sth-gt">作品</div>${S.list([
          { icon: 'sth-branch', tint: '#1F6E5A', title: '只用玩法和路线新建', on: { push: 'studio-new', params: { from: w.id }, pstate: 'adapt' } },
          { icon: 'sth-history', tint: '#5A4E42', title: '公开版本变更', on: { sheet: 'history' } },
          { icon: 'sth-flag', tint: '#9A3A2E', title: '举报', on: { asheet: reasons } }])}
        ${S.dock(leader ? `<button class="btn primary${canLaunch ? '' : ' is-off'}"${canLaunch ? at(launch) : ' aria-disabled="true"'}>为本队开局</button>${canLaunch ? '' : '<div class="sth-gf" style="text-align:center;margin:0">当前环境暂不能开局</div>'}` : '<div class="sth-gf" style="text-align:center;margin:0">由队长为本队开局</div>')}` };
    };
  });
  def.sheets.history = () => P.pages['studio-home'].sheets.history();

  const css = document.createElement('style');
  css.textContent = `
.sth-dir-region{display:flex;align-items:center;gap:10px;margin:0 16px 14px}
.sth-dir-region>span{font:400 14px var(--sys);color:var(--ink3);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.sth-dir-city{flex:none;height:36px;padding:0 12px 0 10px;border:0;border-radius:18px;display:inline-flex;align-items:center;gap:6px;background:var(--glass,var(--raised));color:var(--ink);font:600 15px var(--sys);cursor:pointer;box-shadow:inset 0 0 0 .5px var(--glass-edge,var(--line))}
.sth-dir-list{display:flex;flex-direction:column;gap:10px;margin:0 16px}
.sth-dir-card{display:flex;align-items:center;gap:14px;width:100%;padding:10px 14px 10px 10px;border:0;border-radius:20px;background:var(--a1-card,var(--elev));color:var(--ink);text-align:left;cursor:pointer;transition:transform .25s var(--spring)}
.sth-dir-card:active{transform:scale(.97)}
.sth-dir-card .tx{flex:1;min-width:0}
.sth-dir-card .tx b{display:block;font:600 17px/22px var(--sys)}
.sth-dir-card .tx span{display:block;margin-top:3px;font:400 14px var(--sys);color:var(--ink2)}
.sth-dir-card .tx span.src{display:flex;align-items:center;gap:4px;font-size:12px;color:var(--ink3)}
.sth-dir-card .cv{color:var(--ink3);opacity:.7;flex:none}
.sth-dir-hd{display:flex;gap:14px;align-items:center}
.sth-dir-hd b{display:block;font:700 22px/1.25 var(--sysd);color:var(--ink)}
.sth-dir-hd>div>span{display:block;margin-top:3px;font:400 14px var(--sys);color:var(--ink2)}
.sth-dock .btn.is-off,.sheet .btn.is-off{opacity:.4;pointer-events:none}
`;
  document.head.appendChild(css);
  if (P.review) P.review['studio-directory'] = { kind: 'new', status: 'pending', date: '12-21', note: '主题工作室 · 公开作品：按地区看免费公开作品（封面卡），作品弹层：为本队开局（确认）/ 只用玩法和路线新建 / 公开版本变更 / 举报；队长以外只能看' };
})(window.Proto);
