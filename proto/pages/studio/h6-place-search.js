/* studio · H6 · 查找公开地点 (studio-place-search)
   Source: StudioSiteBindingView.swift picker (地点城市, 输入公开地名至少两个字, 查找公开地点, 本页没有可选地点, 下一页地点),
   StudioSiteView.swift StudioSiteLookup / StudioSiteSearch (MKLocalSearch pointOfInterest + address, ≤ 5 results whose
   name matches the landmark, never the current location; 步行前往 → openInMaps walking; 地图暂不可用或没有匹配地点),
   StudioRouteSurveyRecord.publicLabel (blocks 我家 / 住址 / 电话 / 微信 / coordinates / links / phone numbers).
   Flow: type → results (list + dark map) → confirm name + address → 用于绑定 or 在苹果地图中打开 (confirmed hand-off). */
(function (P) {
  'use strict';
  const S6 = P.st6; const esc = P.esc; const I = (n, s) => P.icon(n, s || 18); const ui = P.ui;
  const ID = 'studio-place-search';
  const STATES = ['normal', 'idle', 'loading', 'empty', 'error', 'offline', 'location-denied', 'too-short', 'blocked', 'confirm'];
  const BLOCK = /我家|住宅|住址|公寓|宿舍|电话|微信|答案|:\/\/|www\.|[<>@]|1[3-9]\d{9}|\d{1,3}\.\d+\s*[,、\s]\s*\d{1,3}\.\d+/;
  const q0 = (ctx) => {
    const st = ctx.state; const p = ctx.params || {};
    if (st === 'idle') return '';
    if (st === 'too-short') return '钟';
    if (st === 'blocked') return '我家楼下 138 0000 0000';
    if (st === 'empty') return '钟楼东侧第三棵树';
    return p.q || '滨江钟楼';
  };
  const hl = (name, q) => { const i = q ? name.indexOf(q) : -1; return i < 0 ? esc(name) : esc(name.slice(0, i)) + '<mark>' + esc(q) + '</mark>' + esc(name.slice(i + q.length)); };
  const results = (q) => S6.places.filter((p) => q.length >= 2 && (p.name.indexOf(q) >= 0 || q.indexOf(p.name) >= 0 || p.name.indexOf(q.slice(0, 2)) >= 0)).slice(0, 5);
  const modeOf = (ctx) => (ctx.params && ctx.params.mode) || 'walk';

  const confirmCard = (p, mode) => `<div class="st6-confirm" role="dialog" aria-label="确认地点">
      <div style="display:flex;justify-content:space-between;align-items:flex-start;gap:10px"><div style="min-width:0"><h3>${esc(p.name)}</h3><p>${esc(p.addr)}</p></div>${S6.pill(p.kind, 'info')}</div>
      <div style="margin-top:14px">${S6.map({ pts: [{ x: 50, y: 58, place: true, sel: true, label: p.name }], cls: '' }).replace('class="st6-map ', 'style="height:140px;margin:0" class="st6-map ')}</div>
      <div style="margin-top:12px;font:400 13px/1.4 var(--sys);color:var(--ink3)">核对名称与地址是否与题面地标一致</div>
      <div class="st6-btns" style="margin:14px 0 0">${mode === 'bind'
        ? `<button type="button" class="st6-btn pri" data-st6="ps-use" data-id="${p.id}">${I('check', 18)}用于绑定</button>`
        : mode === 'leg' ? `<button type="button" class="st6-btn pri" data-st6="ps-leg" data-id="${p.id}">${I('check', 18)}设为端点</button>`
          : `<button type="button" class="st6-btn pri" data-dialog='${esc(JSON.stringify({ title: '在苹果地图中打开？', msg: '将以步行方式前往「' + p.name + '」。只发送此地点，不发送你的位置。', ok: '打开', then: { toast: '已打开苹果地图 · 步行' } }))}'>${I('st6-walk', 18)}步行前往</button>`}</div>
      <div class="st6-btns" style="margin:10px 0 0">${mode === 'walk' ? '' : `<button type="button" class="st6-btn" data-dialog='${esc(JSON.stringify({ title: '在苹果地图中打开？', msg: '将在苹果地图中显示「' + p.name + '」，用于现场核对。', ok: '打开', then: { toast: '已打开苹果地图' } }))}'>${I('map', 18)}在苹果地图中打开</button>`}<button type="button" class="st6-btn" data-st6="ps-cancel">不是这里</button></div>
    </div>`;

  const body = (ctx) => {
    const state = ctx.state; const mode = modeOf(ctx);
    const q = S6.psQ != null && S6.psFor === state ? S6.psQ : q0(ctx);
    const sel = S6.psSel != null && S6.psFor === state ? S6.psSel : (state === 'confirm' ? 301 : null);
    const city = (S6.cities.find((c) => c[0] === S6.bind.city) || S6.cities[0])[1];
    const searchBar = `<div class="st6-search">${I('fk-search', 18)}<input value="${esc(q)}" placeholder="输入公开地名，至少两个字" enterkeyhint="search" data-st6-in="ps-q" aria-label="搜索地点" autocomplete="off">${q ? `<button type="button" data-st6="ps-clear" aria-label="清除">${I('fk-clear', 18)}</button>` : ''}</div>
      <div style="display:flex;gap:8px;margin:10px 16px 0;align-items:center"><button type="button" class="st6-chip" data-asheet='${esc(JSON.stringify({ title: '地点城市', items: S6.cities.map(([, n]) => ({ t: n, toast: '地点城市 · ' + n })) }))}'>${I('compass', 14)}${esc(city)}${I('down', 12)}</button><span class="st6-chip" style="cursor:default">${I('pin', 14)}地标 · 地址</span><span style="flex:1"></span>${S6.pill(mode === 'bind' ? '站点绑定' : mode === 'leg' ? '步行估算' : '现场前往', 'mute')}</div>`;
    const banners = [
      state === 'offline' ? S6.offline() : '',
      state === 'location-denied' ? S6.banner('st6-locoff', '不使用定位 · 按地名搜索', '', null) : '',
    ].join('');
    let list = '';
    let pins = [];
    if (state === 'loading') list = `<div class="st6-list">${'<div class="st6-res"><span class="pi st6-sk"></span><div class="tx"><div class="st6-sk" style="height:14px;width:60%"></div><div class="st6-sk" style="height:11px;width:80%;margin-top:8px"></div></div></div>'.repeat(4)}</div>`;
    else if (state === 'error') list = ui.error({ title: '地图暂不可用', detail: '可直接观察，或切换查档', label: '重试' });
    else if (state === 'idle') list = `<div class="st6-h">最近</div><div class="st6-list">${['滨江钟楼', '旧邮局门廊', '梧桐街口书报亭'].map((n) => `<button type="button" class="st6-res" data-st6="ps-recent" data-q="${esc(n)}"><span class="pi" style="background:var(--raised);color:var(--ink2)">${I('clock', 16)}</span><div class="tx"><b>${esc(n)}</b></div></button>`).join('')}</div>`;
    else if (state === 'too-short') list = ui.empty({ icon: 'fk-search', title: '至少输入两个字', detail: '只查公共地标简称' });
    else if (state === 'blocked') list = ui.empty({ icon: 'lock', title: '只能查询公共地标', detail: '不能包含住址、电话、微信或经纬度', action: { label: '清除', on: { st6: 'ps-clear' } } });
    else {
      const rs = state === 'empty' || BLOCK.test(q) ? [] : results(q);
      pins = rs.map((p) => ({ x: p.x, y: p.y, place: true, sel: p.id === sel, label: p.name, on: { st6: 'ps-pick', id: String(p.id) } }));
      if (BLOCK.test(q)) list = ui.empty({ icon: 'lock', title: '只能查询公共地标', detail: '不能包含住址、电话、微信或经纬度' });
      else if (q.length < 2) list = ui.empty({ icon: 'fk-search', title: '至少输入两个字', detail: '只查公共地标简称' });
      else if (!rs.length) list = ui.empty({ icon: 'pin', title: '未找到可确认的公共地点', detail: '请核实绑定或手动记录', action: { label: '改用查档版', on: { push: 'studio-site-view', pstate: 'archive' } } });
      else list = `<div class="st6-h"><span>${rs.length} 个地点</span><span>名称需与地标一致</span></div><div class="st6-list rise">${rs.map((p) => `<button type="button" class="st6-res${p.id === sel ? ' sel' : ''}" data-st6="ps-pick" data-id="${p.id}"><span class="pi" style="background:${p.tone}">${I('pin', 16)}</span><div class="tx"><b>${hl(p.name, q)}</b><span>${esc(p.kind)} · ${esc(p.addr)}</span></div>${p.id === sel ? I('check', 18) : I('chev', 14).replace('<svg', '<svg class="chev"')}</button>`).join('')}</div>
        <div class="st6-btns"><button type="button" class="st6-btn" data-busy data-busy-then='{"toast":"本页没有更多地点"}'>下一页地点</button></div>`;
    }
    const picked = sel != null ? S6.places.find((p) => p.id === sel) : null;
    const map = S6.map({ pts: pins, cls: 'tall', btns: `<div class="st6-mapbtns"><button type="button" class="st6-gbtn" data-toast="${state === 'location-denied' ? '定位未开启' : '已显示全部结果'}" aria-label="${state === 'location-denied' ? '定位未开启' : '显示全部'}">${I(state === 'location-denied' ? 'st6-locoff' : 'map', 18)}</button></div>`, chip: pins.length ? `${I('pin', 12)}${pins.length} 个结果` : null });
    return `<div class="st6" data-st6-root>${map}<div style="height:14px"></div>${banners}${searchBar}<div style="height:8px"></div>
      ${picked ? `<div style="height:8px"></div>${confirmCard(picked, mode)}` : ''}
      ${list}<div class="group-foot" style="margin-bottom:24px">Apple 地图结果 · 不读取定位 · 不保存地图数据</div></div>`;
  };

  P.page({
    id: ID, title: '查找公开地点', area: '主题工作室', route: null, states: STATES,
    nav: { title: '查找公开地点', clear: true },
    st6Body: body,
    render: (ctx) => { if (S6.psFor !== ctx.state || S6.psKey !== JSON.stringify(ctx.params || {})) { S6.psQ = null; S6.psSel = null; S6.psFor = ctx.state; S6.psKey = JSON.stringify(ctx.params || {}); } S6.ctx[ID] = ctx; return body(ctx); },
    bind: (root, ctx) => { S6.ctx[ID] = ctx; },
  });

  S6.act('ps-q', (el) => { S6.psQ = el.value.trim().slice(0, 48); S6.psSel = null; S6.psFor = S6.ctx[ID].state; const st = S6.ctx[ID].state; if (['idle', 'too-short', 'blocked', 'empty', 'confirm'].indexOf(st) >= 0) { const v = S6.psQ; P.nav.setState('normal'); S6.psQ = v; S6.psFor = 'normal'; S6.refresh(); return; } S6.refresh(); });
  S6.act('ps-clear', () => { S6.psQ = ''; S6.psSel = null; S6.psFor = S6.ctx[ID].state; S6.refresh(); });
  S6.act('ps-recent', (el) => { P.nav.setState('normal'); S6.psQ = el.dataset.q; S6.psFor = 'normal'; S6.refresh(); });
  S6.act('ps-pick', (el) => { S6.psSel = +el.dataset.id; S6.psFor = S6.ctx[ID].state; if (S6.psQ == null) S6.psQ = q0(S6.ctx[ID]); S6.refresh(); const scr = S6.top(); if (scr) scr.scrollTo({ top: 250, behavior: 'smooth' }); });
  S6.act('ps-cancel', () => { S6.psSel = -1; S6.psFor = S6.ctx[ID].state; if (S6.psQ == null) S6.psQ = q0(S6.ctx[ID]); S6.refresh(); });
  S6.act('ps-use', (el) => { S6.bind.place = +el.dataset.id; P.nav.pop(); setTimeout(() => { S6.refresh(); P.toast('已选地点 · 提交后先用查档版'); }, 650); });
  S6.act('ps-leg', (el) => { const p = S6.places.find((x) => x.id === +el.dataset.id); P.nav.pop(); setTimeout(() => P.toast('端点 · ' + (p ? p.name : '')), 380); });
})(window.Proto);
