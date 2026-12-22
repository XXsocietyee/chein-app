/* studio · H6 · 站点绑定 (studio-site-binding)
   Source: App/StudioSiteBindingView.swift (读取本版现场站点, per-scene status archiveOnly / candidate / reviewed / suspended,
   canVisit + validUntil, 地点城市 picker, 查找公开地点, 已选地点 + address, 公共观察点与安全站位, 无障碍或室内替代方式,
   每日开放 / 关闭时间 HH:mm, 闭场日 YYYY-MM-DD, 追加临时闭场日, 同时申请实地勘验, 提交候选地点核验, 改为仅查档,
   confirm copy, 409 站点版本有变 / 400 请核对 / 404 不可用) and StudioSiteBindingSurvey.swift (本人已审图片 30 天内,
   目录坐标系, 许可依据, 室内替代, 风险说明, 住宅米数 + 依据, 对公众开放 / 长期固定 toggles; survey states
   NONE / PENDING / VERIFIED / RECHECK). When a station is not verified it plays its 查档 version — shown as an equal path. */
(function (P) {
  'use strict';
  const S6 = P.st6; const esc = P.esc; const I = (n, s) => P.icon(n, s || 18); const ui = P.ui;
  const ID = 'studio-site-binding';
  const STATES = ['normal', 'loading', 'empty', 'error', 'offline', 'location-denied', 'candidate', 'verified', 'expired', 'closed', 'disabled', 'archive-only', 'survey', 'submitting', 'version-conflict'];
  // status model per state: mode, canVisit, label, pill kind, why the player gets 查档
  const STATUS = {
    candidate: { label: '候选待核验', kind: 'warn', field: false, why: '候选地点待核验，仅查档', survey: '实地勘验待复核' },
    verified: { label: '已核验', kind: 'ok', field: true, why: '', survey: '实地勘验通过 · 12月20日', until: '2027-01-19 23:59' },
    expired: { label: '核验已过期', kind: 'warn', field: false, why: '核验已过期，仅查档', survey: '需重新核验', until: '2026-12-18 23:59', feedback: '图片超过 30 天，请重新选择合规素材' },
    closed: { label: '今日闭场', kind: 'info', field: false, why: '上次刷新时已闭场，仅查档', survey: '实地勘验通过 · 12月20日', until: '2027-01-19 23:59' },
    disabled: { label: '已停用', kind: 'bad', field: false, why: '已停用，仅查档', survey: '未提交实地勘验', feedback: '入口施工封闭，暂停现场游玩' },
    'archive-only': { label: '仅查档', kind: 'mute', field: false, why: '未绑定现场地点', survey: '未提交实地勘验' },
  };
  const statusOf = (state) => STATUS[state] || (state === 'survey' || state === 'submitting' || state === 'version-conflict' || state === 'normal' || state === 'offline' || state === 'location-denied' ? STATUS.candidate : STATUS.candidate);
  const scene = () => S6.bindScene || 1;
  const fieldScenes = S6.stations;

  const pathsCard = (st) => `<div class="st6-paths">
      <button type="button" class="st6-path${st.field ? ' live' : ' off'}" data-push="studio-site-view" data-pstate="${st.field ? 'field' : 'closed'}" aria-label="预览现场观察">
        <span class="ic">${I('st6-eye', 20)}</span><b>现场观察</b><span>${st.field ? '核验开放时段内可选' : esc(st.why)}</span>
        <span class="tag">${st.field ? S6.pill('可用', 'ok') : S6.pill('暂停', 'mute')}</span></button>
      <button type="button" class="st6-path live" data-push="studio-site-view" data-pstate="archive" aria-label="预览查档版">
        <span class="ic">${I('st6-doc', 20)}</span><b>查档版</b><span>${st.field ? '闭场、雨天或行动不便时' : '玩家现在走这条'}</span>
        <span class="tag">${S6.pill(st.field ? '可用' : '生效中', st.field ? 'ok' : 'info')}</span></button>
    </div>`;

  const body = (ctx) => {
    const state = ctx.state;
    if (state === 'loading') return `<div class="st6" data-st6-root><div class="st6-tabs">${'<span class="st6-sk" style="width:110px;height:36px;border-radius:18px;flex:0 0 auto"></span>'.repeat(3)}</div><div style="height:16px"></div>${ui.skeleton('detail')}</div>`;
    if (state === 'error') return `<div class="st6" data-st6-root>${ui.error({ title: '未能核实本版审核状态', detail: '重新核对后再编辑站点', label: '重新核对' })}</div>`;
    if (state === 'empty') return `<div class="st6" data-st6-root>${ui.empty({ icon: 'st6-doc', title: '本版没有现场站点', detail: '全部场次都是查档版，玩家无需到场。', action: { label: '返回编辑器', on: { back: '' } } })}</div>`;
    const st = statusOf(state); const b = S6.bind; const place = S6.places.find((p) => p.id === b.place);
    if (S6.lastBindState !== state) b.survey = state === 'survey'; S6.lastBindState = state;
    const locked = state === 'submitting'; const surveying = b.survey;
    const sc = S6.st(scene());
    const tabs = `<div class="st6-tabs" role="tablist">${fieldScenes.map((s) => s.kind === 'field'
      ? `<button type="button" class="st6-tab${s.n === scene() ? ' sel' : ''}" role="tab" aria-selected="${s.n === scene()}" data-st6="sb-scene" data-n="${s.n}">第 ${s.n} 场 · ${esc(s.name)}</button>`
      : `<button type="button" class="st6-tab dis" data-toast="第 ${s.n} 场仅查档">${I('st6-doc', 14)}第 ${s.n} 场</button>`).join('')}</div>`;
    const banners = [
      state === 'offline' ? S6.offline() : '',
      state === 'location-denied' ? S6.banner('st6-locoff', '定位未开启 · 绑定不读取定位，可照常提交', '', null) : '',
      state === 'version-conflict' ? S6.banner('warn', '站点版本有变，请先刷新', 'bad', { t: '刷新', on: { busy: '', 'busy-then': { state: 'candidate' } } }) : '',
      state === 'submitting' ? S6.banner('clock', '正在提交 · 审核前先用查档版', '', null) : '',
    ].join('');
    const statusCard = `<div class="st6-card">
      <div style="display:flex;justify-content:space-between;align-items:center;gap:10px"><b style="font:700 20px var(--sysd);color:var(--ink);min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap">${esc(sc.name)}</b>${S6.pill(st.label, st.kind)}</div>
      <div style="margin-top:6px;font:400 13px/1.45 var(--sys);color:var(--ink3)">${esc(st.survey)}${st.until ? ` · 有效至 ${esc(st.until)}` : ''}</div>
      ${st.feedback ? `<div class="st6-banner warn" style="margin:12px 0 0">${I('bubble', 18)}<div class="tx"><b style="font-weight:600">审核反馈</b><br>${esc(st.feedback)}</div></div>` : ''}
      <div style="display:flex;gap:8px;margin-top:12px"><button type="button" class="st6-btn sm" data-busy data-busy-then='{"toast":"站点状态已刷新"}'>${I('refresh', 16)}刷新站点状态</button>${state === 'closed' ? `<button type="button" class="st6-btn sm" data-sheet="sb-closed">闭场日</button>` : ''}</div>
    </div>`;
    const placeBlock = `<div class="st6-h">地点</div><div class="st6-list">
      <button type="button" class="st6-row" data-asheet='${esc(JSON.stringify({ title: '地点城市', items: S6.cities.map(([k, n]) => ({ t: n, toast: '地点城市 · ' + n })) }))}'><span class="no">${I('compass', 16)}</span><div class="tx"><b>地点城市</b><span>目录坐标系 ${b.city === 'HK' ? 'WGS84' : 'GCJ-02'}</span></div><span style="color:var(--ink3);font:400 15px var(--sys)">${esc((S6.cities.find((c) => c[0] === b.city) || [])[1] || '')}</span>${I('chev', 14).replace('<svg', '<svg class="chev"')}</button>
      ${place ? `<button type="button" class="st6-row" data-push="studio-place-search" data-params='{"mode":"bind","q":"${esc(place.name)}"}'><span class="no fd">${I('pin', 16)}</span><div class="tx"><b>${esc(place.name)}</b><span>${esc(place.addr)}</span></div>${I('chev', 14).replace('<svg', '<svg class="chev"')}</button>`
        : `<button type="button" class="st6-row" data-push="studio-place-search" data-params='{"mode":"bind"}'><span class="no">${I('fk-search', 16)}</span><div class="tx"><b>查找公开地点</b><span>输入公开地名，至少两个字</span></div>${I('chev', 14).replace('<svg', '<svg class="chev"')}</button>`}
    </div>
    ${place ? S6.map({ pts: [{ x: place.x, y: place.y, place: true, sel: true, label: place.name, on: { push: 'studio-place-search', params: { mode: 'bind', q: place.name } } }], cls: '', chip: `${I('pin', 12)}${esc(place.name)}` }).replace('class="st6-map ', 'style="height:150px;margin-top:12px" class="st6-map ') : ''}`;
    const F = P.fk && P.fk.field ? P.fk.field : null;
    const fld = (k, label, value, help) => (F ? F({ k, label, value, help, max: 300 }) : `<label class="field"><input value="${esc(value)}" placeholder="${esc(label)}"></label>`);
    const form = `<div class="st6-h">站位与替代</div><div class="st6-fk">
        ${fld('obs', '公共观察点与安全站位', b.obs)}
        ${fld('alt', '无障碍或室内替代方式', b.alt)}
      </div>
      <div class="st6-h">开放时段 · 北京时间</div>
      <div class="st6-list">
        <button type="button" class="st6-row" data-asheet='${esc(JSON.stringify({ title: '每日开放时间', items: ['07:00', '08:00', '09:00', '10:00'].map((t) => ({ t, toast: '开放 ' + t })) }))}'><span class="no">${I('clock', 16)}</span><div class="tx"><b>每日开放</b></div><span style="font:600 16px var(--sysd);color:var(--ink)">${esc(b.opens)}</span>${I('chev', 14).replace('<svg', '<svg class="chev"')}</button>
        <button type="button" class="st6-row" data-asheet='${esc(JSON.stringify({ title: '每日关闭时间', items: ['18:00', '20:00', '22:00', '02:00 · 跨夜'].map((t) => ({ t, toast: '关闭 ' + t })) }))}'><span class="no">${I('moon', 16)}</span><div class="tx"><b>每日关闭</b></div><span style="font:600 16px var(--sysd);color:var(--ink)">${esc(b.closes)}</span>${I('chev', 14).replace('<svg', '<svg class="chev"')}</button>
      </div>
      <div class="group-foot">关闭早于开放即跨夜</div>
      <div class="st6-h"><span>闭场日</span><button type="button" data-sheet="sb-closed">${state === 'verified' || state === 'closed' ? '追加临时闭场日' : '添加'}</button></div>
      <div class="st6-list"><div class="st6-chips">${b.closed.length ? b.closed.map((d) => `<button type="button" class="st6-chip" data-st6="sb-undate" data-d="${d}" aria-label="移除 ${d}">${I('calendar', 14)}${d}<span class="x">${I('xmark', 12)}</span></button>`).join('') : '<span style="font:400 13px var(--sys);color:var(--ink3)">没有闭场日</span>'}</div></div>
      <div class="group-foot">闭场日全天关闭 · 重新提交候选会替换全部日期</div>
      <div class="st6-h">实地勘验</div>
      <div class="st6-fk">${P.fk && P.fk.toggle ? P.fk.toggle({ k: 'survey', label: '同时申请实地勘验', sub: surveying ? '引用本人已审图片' : '只申请基础核验，不获得勘验推荐资格', on: surveying }).replace('data-fk-tg="survey"', 'data-st6="sb-survey" data-fk-tgx="survey"') : ''}</div>
      ${surveying ? surveyForm(b) : ''}
      <div class="group-foot">请勿填写个人位置、联系方式或答案</div>`;
    const dock = `<div class="st6-btns" style="margin-top:22px"><button type="button" class="st6-btn pri${locked ? ' busy' : ''}" ${place ? '' : 'disabled'} data-dialog='${esc(JSON.stringify({ title: surveying ? '提交候选与勘验资料？' : '提交候选地点核验？', msg: surveying ? '将引用本人已审图片供获授权的审核员核对。提交后先仅查档，审核通过前没有勘验资格。' : '提交后先仅查档，审核通过后开放现场观察。', ok: '确认提交', then: { state: 'submitting' } }))}'>${locked ? '' : surveying ? '提交候选与勘验资料' : '提交候选地点核验'}</button></div>
      ${state !== 'archive-only' ? `<div class="st6-btns" style="margin-top:10px"><button type="button" class="st6-btn" data-dialog='${esc(JSON.stringify({ title: '改为仅查档？', msg: '操作后将清除原勘验资料和资格。玩家照常玩查档版。', ok: '改为仅查档', then: { state: 'archive-only' } }))}'>${I('st6-doc', 16)}改为仅查档</button></div>` : ''}
      <div style="height:28px"></div>`;
    return `<div class="st6" data-st6-root>${banners}${tabs}<div style="height:14px"></div>${statusCard}
      <div class="st6-h">玩家路径</div>${pathsCard(st)}
      <div class="group-foot">${st.field ? '两条路径都能完成本场' : '查档版和现场观察同样完成本场'}</div>
      ${placeBlock}${form}${dock}</div>`;
  };
  const surveyForm = (b) => {
    const F = P.fk.field;
    return `<div class="st6-h">本人已审图片 · 30 天内</div><div class="st6-list">${S6.photos.map((p) => `<button type="button" class="st6-row" data-st6="sb-photo" data-id="${p.id}"><span class="no${b.photo === p.id ? ' fd' : ''}">${b.photo === p.id ? I('check', 16) : I('camera', 16)}</span><div class="tx"><b>素材 ${p.id} · 版本 ${p.v}</b><span>${esc(p.date)}</span></div></button>`).join('')}
      <button type="button" class="st6-row" data-busy data-busy-then='{"toast":"本页没有更多图片"}'><span class="no">${I('down', 16)}</span><div class="tx"><b>下一页图片</b></div></button></div>
      <div class="group-foot">不上传照片，不读取定位</div>
      <div class="st6-fk" style="margin-top:12px">
        ${F({ k: 'perm', label: '场地使用许可依据', value: '公共广场，管理处公告允许步行游览', max: 200 })}
        ${F({ k: 'indoor', label: '室内替代方案', value: '钟楼旧影陈列室同主题展板', max: 300 })}
        ${F({ k: 'safety', label: '风险与避险说明', value: '远离江边护栏，雨天改查档', max: 200 })}
        ${F({ k: 'dist', label: '距最近住宅的米数', value: '160', re: 'digits', kb: 'num' })}
        ${F({ k: 'resid', label: '住宅距离核实依据', value: '公开地图量测，现场复核', max: 200 })}
        ${P.fk.toggle({ k: 'pub', label: '我已确认此处对公众开放', on: true })}
        ${P.fk.toggle({ k: 'perm2', label: '我已确认观察对象长期固定', on: true })}
      </div>`;
  };

  P.page({
    id: ID, title: '站点绑定', area: '主题工作室', route: null, states: STATES,
    nav: { title: '站点绑定', right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '路线与实测', push: 'studio-route-survey' }, { t: '预览现场观察', push: 'studio-site-view', pstate: 'field' }, { t: '预览查档版', push: 'studio-site-view', pstate: 'archive' }] } } }] },
    st6Body: body,
    render: (ctx) => { S6.ctx[ID] = ctx; return body(ctx); },
    bind: (root, ctx) => {
      S6.ctx[ID] = ctx;
      const host = root.querySelector('[data-st6-root]'); if (host && P.fk && P.fk.bind) P.fk.bind(host);
      if (ctx.state === 'submitting') setTimeout(() => { if (root.isConnected && P.nav.stack().slice(-1)[0].state === 'submitting') { P.nav.setState('candidate'); P.toast('已提交 · 审核前先用查档版'); } }, 1600);
    },
    sheets: {
      'sb-closed': () => {
        const days = ['2027-01-01', '2027-01-28', '2027-01-29', '2027-02-10', '2027-02-11', '2027-03-08'];
        return `<div class="st6-sheet" data-st6-sheet="sb-closed"><h4>闭场日</h4><div class="st6-list"><div class="st6-chips">${days.map((d) => `<button type="button" class="st6-chip${S6.bind.closed.indexOf(d) >= 0 ? ' sel' : ''}" data-st6="sb-date" data-d="${d}">${d}</button>`).join('')}</div></div><div class="group-foot" style="margin:8px 4px 0">追加闭场日立即生效 · 跨夜场次不延至次日</div><div class="st6-btns"><button type="button" class="st6-btn pri" data-close>完成</button></div></div>`;
      },
    },
  });

  S6.act('sb-scene', (el) => { S6.bindScene = +el.dataset.n; const s = S6.st(S6.bindScene); const pl = S6.places.find((p) => p.name === s.name); S6.bind.place = pl ? pl.id : null; S6.refresh(); });
  S6.act('sb-survey', () => { S6.bind.survey = !S6.bind.survey; if (!S6.bind.survey) S6.bind.photo = null; S6.refresh(); });
  S6.act('sb-photo', (el) => { S6.bind.photo = +el.dataset.id; S6.refresh(); P.toast('已选素材 ' + el.dataset.id); });
  S6.act('sb-undate', (el) => { S6.bind.closed = S6.bind.closed.filter((d) => d !== el.dataset.d); S6.refresh(); });
  S6.act('sb-date', (el) => { const d = el.dataset.d; const c = S6.bind.closed; S6.bind.closed = c.indexOf(d) >= 0 ? c.filter((x) => x !== d) : c.concat(d).sort(); S6.refreshSheet(); S6.refresh(); });
})(window.Proto);
