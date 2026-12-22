/* studio-catalog · studio-catalog-detail — public catalog of published studio stories (个人免费公开作品).
   Swift: StudioDirectoryBrowser (城市代码 six digits or 全国, 查看公开作品, cards: title · 第 N 版 · N 场 · 免费 · 改编来源,
   继续查看 paging, "暂无对本队开放的作品", signing key missing → 暂不能开局, confirm "为本队开启这个版本？ … 不产生费用"),
   StudioDirectory (StudioDirectoryPage.Card, browse(region, before), launch, report), StudioReleaseReportForm (举报此公开版本),
   StudioAdaptation (改编来源). Sample content is invented. */
(function (P) {
  'use strict';
  const H = P.sth4; const esc = P.esc; const A = P.a1; const I = H.I; const at = H.attrs;
  const card = (w) => `<div class="sth4-card" role="button"${at({ push: 'studio-catalog-detail', params: { id: w.id } })}><div class="im" style="background-image:url(${w.img})">${H.pill('免费')}</div><div class="bd"><b>${esc(w.title)}</b><span>第 ${w.ver} 版 · ${w.scenes} 场 · ${esc(w.region)} · ${esc(w.by)}</span>${w.src ? `<span>${esc(w.src)}</span>` : ''}</div></div>`;
  const CITIES = [['全国', ''], ['上海 · 黄浦区', '310101'], ['上海 · 徐汇区', '310104'], ['上海 · 静安区', '310106'], ['杭州 · 西湖区', '330106'], ['北京 · 东城区', '110101']];

  P.page({
    id: 'studio-catalog', title: '工作室作品', area: '主题工作室', route: null,
    states: ['normal', 'loading', 'empty', 'end-of-list', 'signing-off', 'error', 'offline'],
    nav: { title: '', right: [{ icon: 'search', label: '搜索', on: { sheet: 'city' } }] },
    sheets: {
      city: () => ({ tall: true, title: '地区', html: `<div class="searchf">${P.icon('search', 16)}<input type="search" placeholder="搜索城市或六位地区代码"></div><div class="group">${CITIES.map(([n, c]) => `<div class="cell" data-close data-toast="已切换到${n}"><div class="tx"><b>${n}</b>${c ? `<span>${c}</span>` : '<span>看全国公开作品</span>'}</div></div>`).join('')}</div>` }),
    },
    render: ({ state, ui }) => {
      const head = H.head('工作室作品', '玩家自己做的免费故事');
      const chips = `<div style="margin-top:14px">${H.chips(['上海 · 黄浦区', '全国', '只看改编'], 0, 'region')}</div>`;
      if (state === 'loading') return `<div class="sth4">${head}${chips}${A.skel('cards', 2)}</div>`;
      if (state === 'error') return `<div class="sth4">${head}${A.error({ title: '无法读取公开作品' })}</div>`;
      if (state === 'empty') return `<div class="sth4">${head}${chips}${A.cuv({ icon: 'tray', title: '这里还没有作品', detail: '换个地区看看，或者自己做一个', action: { label: '看全国作品', on: { state: 'normal', toast: '已切换到全国' } } })}<div class="sth4-btns"><button class="btn secondary"${at({ push: 'studio-home' })}>去主题工作室</button></div></div>`;
      const warn = state === 'signing-off' ? `<div class="sth4-banner warn">${I('lock', 20)}<div><b>暂时不能开局</b><span>作品验签没有配置好，可以先浏览。</span></div></div>` : '';
      const items = H.catalog.map(card).join('');
      const more = state === 'end-of-list' ? '<div class="sth4-gf" style="text-align:center;margin:20px 16px">没有更多作品了</div>'
        : `<div class="sth4-btns"><button class="btn secondary" data-busy data-busy-then='{"state":"end-of-list"}'>继续查看</button></div>`;
      return `<div class="sth4">${state === 'offline' ? ui.offline() : ''}${head}${chips}${warn}${items}${more}<div class="sth4-terms" style="margin:18px 24px 0">作品由个人创作者发布，平台审核后公开。<a data-push="studio-report-list">我的举报</a></div></div>`;
    },
    bind: (root, { state }) => { if (state === 'loading') setTimeout(() => { if (root.isConnected) P.nav.setState('normal'); }, 1200); },
  });

  P.page({
    id: 'studio-catalog-detail', title: '作品', area: '主题工作室', route: null,
    states: ['normal', 'signing-off', 'removed', 'loading', 'error', 'offline'],
    nav: { title: '', clear: true, right: [{ icon: 'share', label: '分享', on: { sheet: 'share' } }, { icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '举报此版本', push: 'studio-report' }, { t: '我的举报', push: 'studio-report-list' }] } } }] },
    render: ({ state, params, ui }) => {
      const w = H.catalog.find((x) => x.id === (params && params.id)) || H.catalog[0];
      if (state === 'loading') return `<div class="sth4"><div class="sk" style="height:260px;margin-top:-106px"></div>${A.skel('rows', 3)}</div>`;
      if (state === 'error') return `<div class="sth4">${A.error({ title: '作品没有加载出来' })}</div>`;
      if (state === 'removed') return `<div class="sth4">${H.res('info', '作品已下架', '这个版本已停止公开。已经开局的队伍可以玩完。', H.btn('看看其他作品', { back: '' }, 'primary'))}</div>`;
      const facts = H.kv([['版本', `第 ${w.ver} 版`], ['场数', `${w.scenes} 场`], ['时长', '约 90 分钟'], ['人数', '2–5 人'], ['地区', esc(w.region)], ['费用', '免费', 'ok']]);
      const blocked = state === 'signing-off';
      return `<div class="sth4">${state === 'offline' ? ui.offline() : ''}<div class="sth4-hero" style="background-image:linear-gradient(180deg,rgba(0,0,0,.3),rgba(0,0,0,0) 40%,var(--bg) 96%),url(${w.img})"></div><div class="sth4-h1" data-hero-title>${esc(w.title)}</div>
        <div class="sth4-meta">${H.pill('免费', 'ok')}${H.pill('城市剧情')}${w.src ? H.pill(w.src) : ''}</div>
        <p class="sth4-p">一封寄错了五十年的信，沿老街找到它真正的收信人。适合傍晚出发，全程步行。</p>
        <div class="a1-list" style="margin-top:18px">${A.row({ icon: 'person', title: esc(w.by), sub: '个人创作者 · 3 部作品', dense: 1, on: { toast: '已打开创作者主页' } })}</div>
        <div class="sth4-gt">信息</div>${facts}
        <div class="sth4-gt">安全提示</div><div class="sth4-banner" style="margin-top:0">${I('info', 20)}<div><span>全程在公共街道，过马路请走斑马线。第 6 场在河边，天黑后请结伴。</span></div></div>
        ${blocked ? `<div class="sth4-banner warn">${I('lock', 20)}<div><b>暂时不能开局</b><span>作品验签没有配置好。</span></div></div>` : ''}
        ${H.dock(blocked ? '<button class="btn primary dim" aria-disabled="true" data-h4-need="never" data-h4-why="暂时不能开局">为本队开局</button>'
    : `<button class="btn primary"${at({ dialog: { title: '为本队开启这个版本？', msg: `《${w.title}》第 ${w.ver} 版。开局后本队按此版本继续，不产生费用。`, ok: '开局', then: { push: 'play-session', toast: '已开局' } } })}>为本队开局</button>`,
    '开局即表示你同意 <a data-push="legal">公开作品游玩规则</a>。遇到问题可以 <a data-push="studio-report">举报此版本</a>。')}</div>`;
    },
    bind: (root, { state }) => { if (state === 'loading') setTimeout(() => { if (root.isConnected) P.nav.setState('normal'); }, 1200); },
  });
})(window.Proto);
