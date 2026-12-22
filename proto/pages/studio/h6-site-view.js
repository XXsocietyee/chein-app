/* studio · H6 · 现场场次 (studio-site-view) — what a player sees for one studio site scene.
   Source: App/StudioSiteView.swift — landmark headline; two route buttons 现场观察 / 闭场或室内查档 (field only when the
   landmark is a public query); field: open-hours + safety line and StudioSiteSearch (用苹果地图搜索此地标 → 步行前往 rows →
   openInMaps walking; 地图暂不可用或没有匹配地点。可直接观察，或切换查档。); archive: the evidence text; answer field
   (你的观察结果 / 根据档案填写推断), 核对线索, mismatch copy per route; done(); missing data → 请在场景编辑中补齐地标、档案与答案。
   Both routes are equal ways to finish the scene. Sample clue is invented (answer: 5). */
(function (P) {
  'use strict';
  const S6 = P.st6; const esc = P.esc; const I = (n, s) => P.icon(n, s || 18); const ui = P.ui;
  const ID = 'studio-site-view';
  const STATES = ['normal', 'field', 'archive', 'searching', 'map-failed', 'mismatch', 'solved', 'closed', 'loading', 'error', 'offline', 'location-denied', 'incomplete'];
  const PZ = { landmark: '滨江钟楼', q: '钟楼正面一共有几扇拱窗？', answer: '5' };
  const routeOf = (state) => (S6.svRoute && S6.svFor === state ? S6.svRoute : ({ field: 'field', searching: 'field', 'map-failed': 'field', 'location-denied': 'field', archive: 'archive', closed: 'archive', mismatch: 'field' }[state] || null));

  const body = (ctx) => {
    const state = ctx.state;
    if (state === 'loading') return `<div class="st6" data-st6-root>${ui.skeleton('detail')}</div>`;
    if (state === 'error') return `<div class="st6" data-st6-root>${ui.error({ title: '本场暂时打不开', detail: '可稍后重试，进度已保存' })}</div>`;
    if (state === 'incomplete') return `<div class="st6" data-st6-root>${ui.empty({ icon: 'pencil', title: '请在场景编辑中补齐地标、档案与答案', action: { label: '站点绑定', on: { push: 'studio-site-binding' } } })}</div>`;
    if (state === 'solved') return `<div class="st6" data-st6-root><div class="st6-done"><span class="ring">${I('check', 40)}</span><b>线索已核对</b><span>第 1 场 · ${esc(PZ.landmark)}</span></div><div class="st6-btns"><button type="button" class="st6-btn pri" data-toast="进入第 2 场">继续下一场</button></div><div class="st6-btns" style="margin-top:10px"><button type="button" class="st6-btn" data-state="normal">再看一次</button></div></div>`;
    const route = routeOf(state);
    const closed = state === 'closed';
    const ans = S6.svAns != null && S6.svFor === state ? S6.svAns : (state === 'mismatch' ? '4' : '');
    const mismatch = state === 'mismatch' || (S6.svMis && S6.svFor === state);
    const seg = `<div class="st6-paths">
      <button type="button" class="st6-path${route === 'field' ? ' live' : ''}${closed ? ' off' : ''}" data-st6="sv-route" data-r="field" aria-pressed="${route === 'field'}"${closed ? ' aria-disabled="true"' : ''}>
        <span class="ic">${I('st6-eye', 20)}</span><b>现场观察</b><span>${closed ? '今日闭场' : '到钟楼前看一看'}</span>${closed ? `<span class="tag">${S6.pill('闭场', 'mute')}</span>` : ''}</button>
      <button type="button" class="st6-path${route === 'archive' ? ' live' : ''}" data-st6="sv-route" data-r="archive" aria-pressed="${route === 'archive'}">
        <span class="ic">${I('st6-doc', 20)}</span><b>闭场或室内查档</b><span>在任何地方翻档案</span>${closed ? `<span class="tag">${S6.pill('推荐', 'info')}</span>` : ''}</button></div>`;
    const banners = [
      state === 'offline' ? S6.banner('wifioff', '网络未连接 · 查档版可离线完成', 'warn', { t: '查档', on: { st6: 'sv-route', r: 'archive' } }) : '',
      closed ? S6.banner('moon', '钟楼今日闭场 · 查档版同样完成本场', 'info', null) : '',
    ].join('');
    let detail = '';
    if (route === 'field') {
      const results = state === 'searching' ? `<div class="st6-list"><div class="st6-res"><span class="pi st6-sk"></span><div class="tx"><div class="st6-sk" style="height:14px;width:50%"></div><div class="st6-sk" style="height:11px;width:75%;margin-top:8px"></div></div></div></div>`
        : state === 'map-failed' ? S6.banner('warn', '地图暂不可用或没有匹配地点 · 可直接观察，或切换查档', 'warn', { t: '查档', on: { st6: 'sv-route', r: 'archive' } })
          : S6.svSearched && S6.svFor === state ? `<div class="st6-list rise">${S6.places.slice(0, 2).map((p) => `<button type="button" class="st6-res" data-dialog='${esc(JSON.stringify({ title: '在苹果地图中打开？', msg: '步行前往「' + p.name + '」· ' + p.addr, ok: '打开', then: { toast: '已打开苹果地图 · 步行' } }))}'><span class="pi" style="background:${p.tone}">${I('st6-walk', 16)}</span><div class="tx"><b>步行前往${esc(p.name)}</b><span>${esc(p.addr)}</span></div>${I('chev', 14).replace('<svg', '<svg class="chev"')}</button>`).join('')}</div>` : '';
      detail = `${S6.map({ pts: [{ x: 62, y: 60, place: true, sel: true, label: PZ.landmark }], me: state === 'location-denied' ? null : [44, 74], chip: state === 'location-denied' ? `${I('st6-locoff', 12)}定位未开启` : `${I('st6-walk', 12)}约 6 分钟步行`, btns: `<div class="st6-mapbtns"><button type="button" class="st6-gbtn" ${state === 'location-denied' ? `data-dialog='{"title":"未开启定位","msg":"不开定位也能玩：到了钟楼前直接观察即可。","ok":"去设置","then":{"toast":"已打开系统设置"}}'` : 'data-toast="已回到当前位置"'} aria-label="定位">${I(state === 'location-denied' ? 'st6-locoff' : 'compass', 18)}</button></div>` })}
        <div class="st6-banner" style="margin-top:12px">${I('info', 18)}<div class="tx">开放 08:00–22:00 · 在公共区域停稳后观察</div></div>
        <div class="st6-btns" style="margin-top:0"><button type="button" class="st6-btn" data-st6="sv-search"${state === 'searching' ? ' disabled' : ''}>${I('map', 18)}${state === 'searching' ? '正在搜索…' : '用苹果地图搜索此地标'}</button></div>
        <div style="height:10px"></div>${results}`;
    } else if (route === 'archive') {
      detail = `<div class="st6-arch"><h5>档案 · 1936 年立面测绘</h5><p>钟楼立面左右对称。钟面下方中央是一扇最高的拱窗，两侧各有两扇略矮的拱窗，底层为三开间门洞。</p><div class="fig" aria-hidden="true"><svg width="180" height="96" viewBox="0 0 180 96"><g fill="none" stroke="#7a5e3a" stroke-width="1.6"><rect x="30" y="20" width="120" height="70"/><circle cx="90" cy="12" r="9"/>${[44, 64, 90, 116, 136].map((x, i) => `<path d="M${x - 7} ${i === 2 ? 64 : 60}V${i === 2 ? 34 : 40}a7 7 0 0 1 14 0V${i === 2 ? 64 : 60}"/>`).join('')}<path d="M60 90V74h60v16"/></g></svg></div></div>
        <div class="group-foot">档案和现场同样能找到答案</div>`;
    }
    const ansBlock = route ? `<div class="st6-ans${mismatch ? ' err' : ''}"><input value="${esc(ans)}" placeholder="${route === 'field' ? '你的观察结果' : '根据档案填写推断'}" data-st6-live="sv-ans" aria-label="答案" autocomplete="off" autocapitalize="off" spellcheck="false"></div>
      ${mismatch ? `<div class="group-foot" style="color:#FF6961">${route === 'field' ? '和记录不符。再检查观察位置，或对照档案。' : '和记录不符。再对照问题与档案里的细节。'}</div>` : ''}
      <div class="st6-btns"><button type="button" class="st6-btn pri" data-st6="sv-check"${ans.trim() ? '' : ' disabled'}>核对线索</button></div>` : '';
    return `<div class="st6" data-st6-root>${banners}
      <div class="lt" style="margin-top:4px">${esc(PZ.landmark)}</div>
      <div class="st6-card" style="margin-bottom:14px"><div style="font:400 12px var(--sys);color:var(--ink3)">第 1 场 · 线索</div><div style="margin-top:4px;font:600 17px/1.4 var(--sys);color:var(--ink)">${esc(PZ.q)}</div></div>
      ${seg}${route ? '<div style="height:14px"></div>' : '<div class="group-foot">选一条路径 · 都能完成本场</div>'}${detail}${ansBlock}<div style="height:28px"></div></div>`;
  };

  P.page({
    id: ID, title: '现场场次', area: '主题工作室', route: null, states: STATES,
    nav: { title: '', right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '换查档版', state: 'archive' }, { t: '安全提示', dialog: { title: '安全提示', msg: '现场关闭、过街危险或天气恶劣时，改用查档版。', ok: '知道了' } }, { t: '反馈现场变化', toast: '已记录，作者会复核' }] } } }] },
    st6Body: body,
    render: (ctx) => { if (S6.svFor !== ctx.state) { S6.svRoute = null; S6.svAns = null; S6.svMis = false; S6.svSearched = false; S6.svFor = ctx.state; } S6.ctx[ID] = ctx; return body(ctx); },
    bind: (root, ctx) => { S6.ctx[ID] = ctx; },
  });

  S6.act('sv-route', (el) => {
    const st = S6.ctx[ID].state;
    if (el.dataset.r === 'field' && st === 'closed') { P.toast('今日闭场 · 请用查档版'); return; }
    if (st === 'normal' || st === 'mismatch' || st === 'offline' || st === 'closed' || st === 'field' || st === 'archive' || st === 'location-denied' || st === 'map-failed' || st === 'searching') {
      S6.svRoute = el.dataset.r; S6.svAns = ''; S6.svMis = false; S6.svFor = st; S6.refresh();
    }
  });
  S6.act('sv-ans', (el) => { S6.svAns = el.value; S6.svMis = false; S6.svFor = S6.ctx[ID].state; const b = document.querySelector('#stack [data-st6="sv-check"]'); if (b) b.disabled = !el.value.trim(); const box = el.closest('.st6-ans'); if (box) box.classList.remove('err'); });
  S6.act('sv-search', (el) => { el.classList.add('busy'); setTimeout(() => { S6.svSearched = true; S6.svFor = S6.ctx[ID].state; if (!S6.svRoute) S6.svRoute = 'field'; S6.refresh(); }, 900); });
  S6.act('sv-check', (el) => {
    const v = (S6.svAns != null ? S6.svAns : '').trim().replace(/[扇个\s]/g, '').replace('五', '5');
    if (v === PZ.answer) { el.classList.add('busy'); setTimeout(() => P.nav.setState('solved'), 500); }
    else { S6.svMis = true; S6.svFor = S6.ctx[ID].state; if (!S6.svRoute) S6.svRoute = routeOf(S6.svFor); S6.refresh(); }
  });
})(window.Proto);
