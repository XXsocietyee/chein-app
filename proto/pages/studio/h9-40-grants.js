/* Adaptation licences and publishing eligibility
   (StudioAdaptation.swift, StudioAdaptationView.swift, StudioPublisherGrant.swift, StudioPublisherGrantView.swift).
   studio-grants          my licences: per published version, allow others to adopt its empty structure (play types,
                          route, style — never script, answers or assets) for free. Turning it off stops new
                          adoptions; projects already adopted keep their source and rewrite rights. An adapted work
                          cannot be licensed again (locked). Tab 2: structures I adopted, with their source credit.
   studio-adapt-browse    public structures by six-digit city code (blank = nationwide).
   studio-adapt-source    source credit + licence, structure outline, adopt to a new local draft (anonymous source).
   studio-publisher       personal free public-publishing eligibility: none · pending · active (30 days) · rejected ·
                          withdrawn · revoked · expired, plus "identity not registered". A licence needs it active. */
(function (P) {
  'use strict';
  const H = P.h9, esc = P.esc, I = P.icon, at = H.at, R = P.r5;

  const MINE = [
    { id: 'g1', title: '雾港来信', v: 2, scenes: 6, on: true, adopted: 4 },
    { id: 'g2', title: '夜航小站', v: 1, scenes: 3, on: false, adopted: 1 },
    { id: 'g3', title: '旧城钟表铺', v: 1, scenes: 4, locked: true },
  ];
  const ADOPTED = [
    { title: '未命名草稿', src: '匿名作者 · 作品 #A3F1 · V2 · R5', when: '12月19日' },
    { title: '旧城钟表铺', src: '匿名作者 · 作品 #7C0D · V1 · R2', when: '12月18日' },
  ];
  const offDialog = (g) => ({ title: '关闭本版改编许可？', msg: `《${g.title}》第 ${g.v} 版停止新采用。已采用的 ${g.adopted} 个项目保留来源和改写权。`, ok: '关闭', danger: true, then: { state: 'revoked', toast: '已核对本版改编许可' } });
  const onDialog = (g) => ({ title: '允许免费改编本版结构？', msg: '只提供玩法、路线和风格，不提供剧本、答案或素材。改编作品保留本版来源。', ok: '允许', then: { state: 'normal', toast: '已核对本版改编许可' } });

  const grantRow = (g, o) => {
    if (g.locked) return R.item({ icon: 'lock', tint: '#3A3129', title: `${g.title} · 第 ${g.v} 版`, sub: '改编作品不能再次授权', on: { push: 'studio-adapt-source', pstate: 'adapted-work' } });
    const on = o.revoked && g.id === 'g1' ? false : g.on;
    const blocked = o.noGrant || o.off;
    return `<div class="r5-item"><span class="r5-im ic" style="--t:${on ? '#1F6E5A' : '#3A3129'}">${I('st-grant', 20)}</span><span class="r5-it"><b>${esc(g.title)} · 第 ${g.v} 版</b><span class="r5-is">${R.badge(on ? R.tone.ok : R.tone.off, on ? '允许改编' : '已关闭')}<em>·</em>采用 ${g.adopted} 次</span></span>
      <button class="toggle${on ? ' on' : ''}" aria-label="允许改编《${esc(g.title)}》"${blocked ? ' disabled' : at({ dialog: on ? offDialog(g) : onDialog(g) })}></button></div>`;
  };

  P.page({
    id: 'studio-grants', title: '改编许可', area: H.AREA, route: null, parent: 'me',
    states: ['normal', 'revoked', 'no-grant', 'loading', 'empty', 'error', 'offline', 'unconfirmed'],
    nav: { title: '改编许可', right: [{ icon: 'search', label: '公开结构', on: { push: 'studio-adapt-browse' } }] },
    render: ({ state, ui }) => {
      if (state === 'loading') return `<div class="h9-head"><h2>改编许可</h2></div>${H.skel(3)}`;
      if (state === 'error') return ui.error({ title: '无法读取改编许可', label: '重新读取' });
      const off = state === 'offline';
      const noGrant = state === 'no-grant';
      const banner = off ? H.offline() : state === 'unconfirmed' ? H.unconfirmed({ busy: '', 'busy-then': { state: 'normal', toast: '已核对本版改编许可' } })
        : noGrant ? H.note({ tone: 'warn', icon: 'lock', t: '公开发布资格未生效', sub: '资格生效后才能授权', act: { t: '查看资格', on: { push: 'studio-publisher', pstate: 'expired' } } })
          : state === 'revoked' ? H.note({ tone: 'ok', icon: 'check', t: '《雾港来信》第 2 版已关闭', sub: '新采用已停止 · 已采用的 4 个项目保留来源' }) : '';
      const mine = state === 'empty' ? R.empty({ icon: 'st-grant', title: '还没有可授权的版本', sub: '审核通过并发布后可授权' })
        : `<div class="r5-list">${MINE.map((g) => grantRow(g, { revoked: state === 'revoked', noGrant, off })).join('')}</div><div class="r5-gf">只提供空结构 · 不含剧本、答案、素材</div>`;
      const adopted = `${R.list(ADOPTED.map((a) => ({ icon: 'st-branch', tint: '#5B4A2E', title: a.title, sub: `${a.src}`, value: esc(a.when), on: { push: 'studio-adapt-source', pstate: 'adopted' } })))}<div class="r5-gf">来源随作品保留</div>
        <div class="r5-gap"></div><div style="display:flex;justify-content:center"><button type="button" class="btn secondary small"${at({ push: 'studio-adapt-browse' })}>浏览公开结构</button></div>`;
      return `<div class="h9-head"><h2>改编许可</h2><div class="row">${H.chip('gift', '免费')}${H.chip('st-badge', noGrant ? '资格已到期' : '发布资格 · 生效中', noGrant ? 'bad' : 'ok')}</div></div>${banner}
        <div style="height:20px"></div>${ui.seg(['我授权的', '我采用的'], 0, 'grants')}<div style="height:14px"></div>
        ${ui.pane('grants', 0, mine)}${ui.pane('grants', 1, adopted)}
        ${R.sec('发布资格')}${R.list([{ icon: 'st-badge', tint: noGrant ? '#3A3129' : '#1F6E5A', title: '个人公开发布资格', sub: noGrant ? '已到期' : '1月19日 到期', on: { push: 'studio-publisher', pstate: noGrant ? 'expired' : 'active' } }])}
        <div class="r5-gap"></div>`;
    },
  });

  const PUBLIC = [
    { id: 'p1', title: '作品 #A3F1', v: 2, scenes: 6, city: '310000', src: '' },
    { id: 'p2', title: '作品 #5B22', v: 1, scenes: 4, city: '310000', src: '改编来源 #7C0D · V1' },
    { id: 'p3', title: '作品 #9E07', v: 3, scenes: 5, city: '330100', src: '' },
  ];
  P.page({
    id: 'studio-adapt-browse', title: '公开结构', area: H.AREA, route: null, parent: 'studio-grants',
    states: ['normal', 'loading', 'empty', 'error', 'offline'],
    nav: { title: '公开结构' },
    render: ({ state, ui }) => {
      const search = `<label class="h9-search">${I('search', 16)}<input inputmode="numeric" maxlength="6" placeholder="城市代码（六位，留空看全国）" aria-label="城市代码" data-h9-city></label>`;
      if (state === 'loading') return `${search}${H.skel(4)}`;
      if (state === 'error') return `${search}${ui.error({ title: '无法读取公开作品', label: '重新加载' })}`;
      if (state === 'empty') return `${search}${R.empty({ icon: 'st-grant', title: '暂无可见作品', action: { t: '看全国作品', on: { state: 'normal' } } })}`;
      return `${state === 'offline' ? H.offline() : ''}${search}<div style="height:12px"></div>
        ${P.ui.chips(['全国', '310000', '330100'], 0)}
        <div style="height:8px"></div><div class="r5-list" data-h9-pub>${PUBLIC.map((p) => R.item({ icon: 'st-grant', tint: '#3A3129', title: p.title, sub: `第 ${p.v} 版 · ${p.scenes} 场 · 免费${p.src ? ' · ' + p.src : ''}`, on: { push: 'studio-adapt-source', params: { id: p.id } } }).replace('class="r5-item', `data-city="${p.city}" class="r5-item`)).join('')}</div>
        <div class="r5-gap"></div><div style="display:flex;justify-content:center"><button type="button" class="btn secondary small"${at({ busy: '', 'busy-then': { toast: '没有更多作品' } })}>继续查看</button></div><div class="r5-gap"></div>`;
    },
    bind: (root) => {
      const filter = (code) => root.querySelectorAll('[data-city]').forEach((r) => { r.hidden = !!code && r.dataset.city !== code; });
      root.addEventListener('click', (e) => {
        const c = e.target.closest('.chips button'); if (!c) return;
        root.querySelectorAll('.chips button').forEach((x) => x.classList.toggle('sel', x === c));
        filter(c.textContent === '全国' ? '' : c.textContent);
      });
      const inp = root.querySelector('[data-h9-city]');
      if (inp) inp.addEventListener('input', () => { inp.value = inp.value.replace(/\D/g, '').slice(0, 6); filter(inp.value.length === 6 ? inp.value : ''); });
    },
  });

  const LAYOUT = [['路线', '室内'], ['点按', '队伍频道'], ['两位队员分别作答', '屏幕'], ['选择路线', '地图'], ['查档', '本地规则'], ['手动选择', '屏幕']];
  P.page({
    id: 'studio-adapt-source', title: '来源和改编许可', area: H.AREA, route: null, parent: 'studio-adapt-browse',
    states: ['normal', 'licence-off', 'adopted', 'adapted-work', 'loading', 'error', 'offline', 'unconfirmed'],
    nav: { title: '作品 #A3F1' },
    render: ({ state, ui }) => {
      if (state === 'loading') return H.skel(4);
      if (state === 'error') return ui.error({ title: '无法核对本版来源或许可', label: '重新读取' });
      const licOff = state === 'licence-off';
      const banner = state === 'offline' ? H.offline() : state === 'unconfirmed' ? H.unconfirmed({ busy: '', 'busy-then': { state: 'adopted', toast: '已保存空结构' } })
        : licOff ? H.note({ tone: 'bad', icon: 'lock', t: '本版未开启改编许可', sub: '作者已关闭 · 不能新采用' })
          : state === 'adopted' ? H.note({ tone: 'ok', icon: 'check', t: '已保存空结构', sub: '在本机创作中编辑未命名草稿', act: { t: '去编辑', on: { toast: '已打开未命名草稿' } } })
            : state === 'adapted-work' ? H.note({ tone: 'warn', icon: 'lock', t: '改编作品不能再次授权', sub: '可以自己改写，不能开放给别人采用' }) : '';
      const head = `<div class="h9-head"><h2>作品 #A3F1</h2><div class="row">${licOff ? H.badge('off', '许可已关闭') : H.badge('ok', '允许免费改编')}${H.chip('route', '6 场')}${H.chip('gift', '免费')}</div></div>`;
      const credit = R.kv([['作者', '匿名'], ['作品编号', 'A3F1-…-90B2'], ['版本', 'V2'], ['许可修订', 'R5'], ['改编来源', state === 'adapted-work' ? '#7C0D · V1 · R2' : '原创']]);
      const outline = `<ol class="h9-struct" style="padding:0">${LAYOUT.map(([g, d], i) => `<li><span class="n">${i + 1}</span><b>${esc(g)}</b><span>${esc(d)}</span><i class="blank" aria-label="内容留空"></i></li>`).join('')}</ol>`;
      const cta = state === 'adopted' ? R.cta('去编辑草稿', { toast: '已打开未命名草稿' }, { foot: '来源已保留' })
        : licOff || state === 'adapted-work' ? R.cta('采用到本机新草稿', null, { disabled: true, foot: licOff ? '许可关闭后不能新采用' : '这是你的改编作品' })
          : R.cta('采用到本机新草稿', { dialog: { title: '确认本版改编操作？', msg: '空结构存为本机新草稿，保留匿名来源。内容和素材需自行填写。', ok: '采用', then: { state: 'adopted', toast: '已保存空结构' } } }, state === 'offline' ? { disabled: true } : { foot: '不含剧本、答案或素材' });
      return `${banner}${head}${R.sec('来源')}${credit}${R.sec('结构', { t: '玩法与设备', on: { toast: '6 种玩法 · 需要定位和相机' } })}${outline}
        ${R.sec('许可')}${R.list([{ icon: 'check', tint: '#1F6E5A', title: '玩法、路线、风格', sub: '可采用' }, { icon: 'xmark', tint: '#3A3129', title: '剧本、答案、素材', sub: '不提供' }, { icon: 'st-branch', tint: '#3A3129', title: '来源', sub: '改编作品保留本版来源' }])}
        ${cta}`;
    },
  });

  /* ---------- publishing eligibility ---------- */
  const PUB = {
    none: ['off', '尚未申请'], pending: ['wait', '审核中'], active: ['ok', '已生效'], rejected: ['bad', '未通过'],
    withdrawn: ['off', '已撤回申请'], revoked: ['bad', '已撤销'], expired: ['off', '已到期'], unregistered: ['wait', '发布者登记未确认'],
  };
  P.page({
    id: 'studio-publisher', title: '公开发布资格', area: H.AREA, route: null, parent: 'studio-grants',
    states: ['none', 'pending', 'active', 'rejected', 'withdrawn', 'revoked', 'expired', 'unregistered', 'loading', 'error', 'offline', 'unconfirmed'],
    nav: { title: '公开发布资格' },
    render: ({ state, ui }) => {
      if (state === 'loading') return H.skel(3);
      if (state === 'error') return ui.error({ title: '状态未能核实', label: '刷新本人资格', on: { busy: '', 'busy-then': { state: 'active' } } });
      const off = state === 'offline';
      const st = off || state === 'unconfirmed' ? 'pending' : PUB[state] ? state : 'active';
      const p = PUB[st];
      const banner = off ? H.offline() : state === 'unconfirmed' ? H.unconfirmed({ busy: '', 'busy-then': { state: 'pending', toast: '已回读最新资格状态' } }) : '';
      const head = `<div class="h9-head"><h2>个人公开发布资格</h2><div class="row">${R.badge(R.tone[p[0]], p[1])}${H.chip('gift', '仅免费作品')}${H.chip('clock', '有效期 30 天')}</div></div>`;
      const kv = [];
      if (st !== 'none' && st !== 'unregistered') kv.push(['申请时间', '12月20日 10:30']);
      if (['active', 'expired', 'revoked'].includes(st)) kv.push(['原定到期', '1月19日 10:30']);
      if (st === 'rejected') kv.push(['审核说明', '作者简介需补充']);
      const steps = R.tl([
        { t: '发布者身份登记', st: st === 'unregistered' ? 'run' : 'done', sub: st === 'unregistered' ? '未确认' : '已登记' },
        { t: '申请资格', st: st === 'none' || st === 'unregistered' ? 'todo' : 'done' },
        { t: '审核', st: st === 'pending' ? 'run' : st === 'rejected' ? 'fail' : st === 'withdrawn' ? 'fail' : ['active', 'expired', 'revoked'].includes(st) ? 'done' : 'todo' },
        { t: '逐个作品审核和发布', st: st === 'active' ? 'run' : 'todo' },
      ]);
      const lost = ['revoked', 'expired'].includes(st) ? H.note({ tone: 'warn', icon: 'lock', t: '原授权作品不会自动恢复', sub: '新改编许可已暂停' }) : '';
      const apply = { dialog: { title: '确认提交申请？', msg: '使用本人已登记的发布者身份。通过后有效 30 天，不会发布作品。', ok: '提交', then: { state: 'pending', toast: '已回读最新资格状态' } } };
      const cta = off ? R.cta('刷新本人资格', null, { disabled: true })
        : st === 'unregistered' ? R.cta('前往身份登记', { toast: '打开身份登记' }, { foot: '完成后刷新本人资格' })
          : st === 'pending' ? H.dangerCta('撤回申请', { dialog: { title: '撤回待审核申请？', ok: '撤回', danger: true, then: { state: 'withdrawn', toast: '已撤回申请' } } })
            : st === 'active' ? H.dangerCta('主动放弃资格', { dialog: { title: '放弃生效中的资格？', msg: '不再支持公开发布。重新申请通过也不会自动恢复原授权作品。', ok: '放弃', danger: true, then: { state: 'revoked', toast: '已放弃资格' } } })
              : R.cta(st === 'none' ? '申请发布资格' : '重新申请发布资格', apply, { foot: '同意仅在免费公开发布，并承担原创与内容安全责任' });
      return `${banner}${head}<div style="height:18px"></div>${lost}${kv.length ? `<div style="height:14px"></div>${R.kv(kv)}` : ''}${R.sec('流程')}${steps}${cta}`;
    },
  });
})(window.Proto);
