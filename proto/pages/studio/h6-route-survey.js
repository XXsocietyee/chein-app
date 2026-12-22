/* studio · H6 · 路线与实测 (studio-route-survey)
   Source: App/StudioRouteSurvey.swift (form: 可达路线 picker, 出发时刻, 全程目标分钟, summary + 风险/待核 disclosure,
   逐场 rows, 保存本机记录, 导出全部路线核对清单), StudioRouteSurveyRecord.swift (rows, checks, weather, ±20 % rule,
   measuredAt / reviewThrough, checklist export), StudioRouteSurveyMap.swift (opt-in Apple 地图步行估算: consent toggle,
   搜索起点 / 终点, 按所选两点估算步行, 取消请求). Added for review: a live 实走采样 mode with the dark map. */
(function (P) {
  'use strict';
  const S6 = P.st6; const esc = P.esc; const I = (n, s) => P.icon(n, s || 18); const ui = P.ui;
  const ID = 'studio-route-survey';
  const STATES = ['normal', 'loading', 'empty', 'error', 'offline', 'location-denied', 'walking', 'in-range', 'over-target', 'conflict', 'hazard', 'stale', 'saved'];
  const sv = () => { const c = S6.ctx[ID] || {}; if (!S6.sv || S6.svState !== c.state) { S6.sv = S6.preset(c.state); S6.svState = c.state; } return S6.sv; };
  const rowLabel = (row) => (row.leg ? `第 ${row.from} → ${row.n} 场步行` : `第 ${row.n} 场 · ${S6.st(row.n).name}`);
  const keysOf = (row) => (row.leg ? S6.CHECKS.leg : row.field ? S6.CHECKS.station : S6.CHECKS.archive);
  const devPill = (walk, plan) => {
    const d = S6.dev(walk, plan);
    if (d == null) return S6.pill('未实测', 'mute');
    return S6.pill(`${d > 0 ? '+' : ''}${d}%`, Math.abs(d) <= 20 ? 'ok' : 'warn');
  };
  const progress = (row, v) => { const ks = keysOf(row); const n = ks.filter((k) => v.checks[k[0]] === 'y').length; const bad = ks.some((k) => v.checks[k[0]] === 'n'); return { n, of: ks.length, bad }; };

  /* ---------- summary card ---------- */
  const summary = (s, r) => {
    const goal = r.goal || 0; const max = Math.max(goal * 1.5, (r.total || 0) * 1.1, 1);
    const pct = (v) => Math.min(100, Math.max(0, v / max * 100)).toFixed(1);
    const within = r.total != null && goal && Math.abs(r.total - goal) * 5 <= goal;
    const status = r.risks.length ? S6.pill('存在冲突', 'bad') : r.pending.length ? S6.pill('待核实', 'warn') : S6.pill('样本齐全 · 仍需复核', 'ok');
    return `<div class="st6-card">
      <div style="display:flex;justify-content:space-between;align-items:center">${status}<span style="font:400 12px var(--sys);color:var(--ink3)">仅作自查</span></div>
      <div class="st6-kv"><div><b>${r.total != null ? r.total : '—'}</b><span>实测分钟</span></div><div><b>${goal || '—'}</b><span>目标分钟</span></div><div><b>${r.dist != null ? (r.dist / 1000).toFixed(2) : '—'}</b><span>站间公里</span></div></div>
      ${goal ? `<div class="st6-band" role="img" aria-label="目标 ${goal} 分钟，±20% 为 ${Math.round(goal * 0.8)}–${Math.round(goal * 1.2)} 分钟">
        <div class="tr"></div><div class="ok" style="left:${pct(goal * 0.8)}%;width:${(pct(goal * 1.2) - pct(goal * 0.8)).toFixed(1)}%"></div><div class="tg" style="left:${pct(goal)}%"></div>
        ${r.total != null ? `<div class="mk${within ? '' : ' warn'}" style="left:${pct(r.total)}%"></div>` : ''}</div>
      <div class="st6-band-l"><span>0</span><span>±20% · ${Math.round(goal * 0.8)}–${Math.round(goal * 1.2)} 分</span><span>${Math.round(max)}</span></div>` : ''}
      ${S6.disc(`风险 ${r.risks.length} · 待核 ${r.pending.length}`, `<ul>${r.risks.map((x) => `<li class="r"><i></i>${esc(x)}</li>`).join('')}${r.pending.map((x) => `<li class="p"><i></i>${esc(x)}</li>`).join('')}${!r.risks.length && !r.pending.length ? '<li><i></i>没有风险或待核项</li>' : ''}</ul>`, r.risks.length > 0)}
      ${S6.disc('逐场到离与来源', `<ul>${r.details.map((x) => `<li><i></i>${esc(x)}</li>`).join('')}</ul>`)}
    </div>`;
  };

  /* ---------- rows ---------- */
  const rowsHtml = (s) => {
    const path = S6.paths[s.path];
    return `<div class="st6-list rise">${S6.rows(path).map((row) => {
      const v = s.samples[row.id] || { checks: {} }; const pg = progress(row, v);
      const sub = row.leg
        ? `计划 ${row.plan} 分 · ${v.min != null ? '实测 ' + v.min + ' 分' : '未实测'}${v.m != null ? ' · ' + v.m + ' 米' : ''}`
        : row.archive ? `仅查档 · 计划 ${row.plan} 分${v.min != null ? ' · 试玩 ' + v.min + ' 分' : ''}` : `现场候选 · 计划 ${row.plan} 分${v.min != null ? ' · 实测 ' + v.min + ' 分' : ''}`;
      const ck = `<span style="font:500 12px var(--sys);color:${pg.bad ? '#FF6961' : pg.n === pg.of ? '#5BE584' : 'var(--ink3)'}">${pg.n}/${pg.of} 项</span>`;
      const no = row.leg ? `<span class="no leg">${I('st6-walk', 18)}</span>` : `<span class="no${row.field ? ' fd' : ''}">${row.archive ? I('st6-doc', 16) : row.n}</span>`;
      const walkingHere = s.walking && s.walking.at === row.id;
      return `<button type="button" class="st6-row" data-st6="rs-open" data-row="${esc(row.id)}" aria-label="${esc(rowLabel(row))}">${no}<div class="tx"><b>${esc(row.leg ? `第 ${row.from} → ${row.n} 场步行` : S6.st(row.n).name)}</b><span>${esc(sub)}</span></div><div class="rt">${walkingHere ? S6.pill('采样中', 'info') : devPill(v.min, row.plan)}${ck}</div>${I('chev', 14).replace('<svg', '<svg class="chev"')}</button>`;
    }).join('')}</div>`;
  };

  /* ---------- map + live sampling ---------- */
  const mapHtml = (s, state) => {
    const path = S6.paths[s.path];
    const pts = path.numbers.map((n) => S6.st(n)).filter((x) => x.kind === 'field').map((x) => ({ n: x.n, x: x.x, y: x.y, done: !!(s.samples[x.n] && s.samples[x.n].measured), on: { st6: 'rs-open', row: String(x.n) }, label: `第 ${x.n} 场 ${x.name}` }));
    const denied = state === 'location-denied';
    const walked = s.walking ? 0.62 : (Object.keys(s.samples).filter((k) => s.samples[k].measured).length / Math.max(1, S6.rows(path).length));
    const me = s.walking && !denied ? [48, 37] : null;
    const btns = `<div class="st6-mapbtns"><button type="button" class="st6-gbtn" data-sheet="rs-layers" aria-label="图层">${I('map', 18)}</button><button type="button" class="st6-gbtn" ${denied ? 'data-dialog=\'{"title":"未开启定位","msg":"实走采样可手动计时，开启定位后可显示你在路线上的位置。","ok":"去设置","then":{"toast":"已打开系统设置"}}\'' : 'data-toast="已回到当前位置"'} aria-label="定位">${I(denied ? 'st6-locoff' : 'compass', 18)}</button></div>`;
    const chip = `${I('route', 12)}${esc(path.title)} · ${pts.length} 处现场`;
    return S6.map({ pts, route: path.route, walked, me, btns, chip: s.walking ? null : chip });
  };
  const liveHtml = (s, state) => {
    if (!s.walking) return '';
    const row = S6.rows(S6.paths[s.path]).find((r) => r.id === s.walking.at);
    const t = s.walking.elapsed;
    return `<div class="st6-h">实走采样</div><div class="st6-live"><span class="st6-dot" aria-hidden="true"></span><div class="tx"><b>${esc(row ? rowLabel(row) : '')}</b>${state === 'location-denied' ? '定位未开启 · 手动计时' : '计时中 · 停稳后再记录'}</div><span class="big" data-st6-clock>${String(Math.floor(t / 60)).padStart(2, '0')}:${String(t % 60).padStart(2, '0')}</span></div>
      <div class="st6-btns"><button type="button" class="st6-btn" data-st6="rs-pause">${I('st6-timer', 18)}<span data-st6-pl>暂停</span></button><button type="button" class="st6-btn pri" data-st6="rs-arrive">${I('flag', 18)}到达下一场</button></div>
      <div class="st6-btns" style="margin-top:10px"><button type="button" class="st6-btn" data-dialog='{"title":"结束实走采样？","msg":"已记录的分钟会写入对应场次，未到达的场次保持待核。","ok":"结束","then":{"state":"normal","toast":"已结束采样"}}'>结束采样</button><button type="button" class="st6-btn" data-dialog='{"title":"停止实走，改查档？","msg":"现场关闭、过街危险或天气恶劣时停止实走。本场改为查档版继续。","ok":"改查档","then":{"state":"hazard","toast":"已切换到查档版"}}'>${I('st6-doc', 16)}改查档</button></div>`;
  };

  const body = (ctx) => {
    const state = ctx.state;
    if (state === 'loading') return `<div class="st6" data-st6-root><div class="st6-map st6-sk"></div><div style="height:16px"></div>${ui.skeleton('list')}</div>`;
    if (state === 'error') return `<div class="st6" data-st6-root>${ui.error({ title: '无法读取此次草稿核对单', detail: '请检查草稿和本机存储。' })}</div>`;
    if (state === 'empty') return `<div class="st6" data-st6-root>${ui.empty({ icon: 'route', title: '没有现场候选', detail: '无法判断实地可达性。全部场次都是查档时不需要实走。', action: { label: '去站点绑定', on: { push: 'studio-site-binding' } } })}</div>`;
    const s = sv(); const r = S6.report(s);
    const banners = [
      state === 'offline' ? S6.offline() : '',
      state === 'location-denied' ? S6.banner('st6-locoff', '定位未开启 · 仍可手动计时', 'warn', { t: '去设置', on: { toast: '已打开系统设置' } }) : '',
      s.msg ? S6.banner('check', esc(s.msg), 'ok') : '',
      state === 'hazard' ? S6.banner('warn', '第 2 → 4 场步行有天气危险 · 本段改走查档版', 'bad', { t: '查看查档版', on: { push: 'studio-site-view', pstate: 'archive' } }) : '',
      state === 'stale' ? S6.banner('st6-timer', '第 1 场已到复核期 · 请重新实测', 'warn', { t: '去实测', on: { st6: 'rs-open', row: '1' } }) : '',
      state === 'conflict' ? S6.banner('clock', '第 4 场停留超出开放时段', 'bad', { t: '调整', on: { st6: 'rs-open', row: '4' } }) : '',
    ].join('');
    return `<div class="st6" data-st6-root>
      ${banners}
      ${mapHtml(s, state)}
      <div class="st6-legend"><span><i style="background:#30D158"></i>已实测</span><span><i style="background:#FF453A"></i>待实测</span><span><i style="background:#0A84FF"></i>已走路段</span></div>
      ${liveHtml(s, state)}
      <div class="st6-h">可达路线</div>
      <div class="st6-seg" role="tablist">${S6.paths.map((p, i) => `<button type="button" role="tab" class="${i === s.path ? 'sel' : ''}" data-st6="rs-path" data-i="${i}" aria-selected="${i === s.path}">${esc(p.title.split(' · ')[0])}</button>`).join('')}</div>
      <div class="st6-list" style="margin-top:12px">
        <div class="st6-num"><span class="tx">出发时刻</span><input inputmode="numeric" maxlength="4" value="${esc(s.start)}" placeholder="未知" data-st6-in="rs-num" data-k="start" aria-label="出发时刻"></div>
        <div class="st6-num"><span class="tx">全程目标分钟</span><input inputmode="numeric" maxlength="4" value="${esc(s.goal)}" placeholder="未知" data-st6-in="rs-num" data-k="goal" aria-label="全程目标分钟"></div>
      </div>
      <div class="group-foot">四位时刻，如 0930、2400 · 不计去程和返程</div>
      <div class="st6-h">核对</div>
      ${summary(s, r)}
      <div class="st6-h"><span>按行程填写</span>${s.walking ? '' : `<button type="button" data-st6="rs-walk">${state === 'location-denied' ? '手动计时' : '开始实走采样'}</button>`}</div>
      ${rowsHtml(s)}
      <div class="group-foot">停稳后记录 · 现场关闭、过街危险或天气恶劣时改查档</div>
      <div class="st6-btns"><button type="button" class="st6-btn pri" data-st6="rs-save">保存本机记录</button></div>
      <div class="st6-btns" style="margin-top:10px"><button type="button" class="st6-btn" data-sheet="rs-export" data-full>${I('share', 18)}导出全部路线核对清单</button></div>
      <div class="group-foot" style="margin-bottom:24px">清单只列场号、测量数值与核对项 · 改稿后需重新采样</div>
    </div>`;
  };

  /* ---------- sheets ---------- */
  const stationSheet = (ctx) => {
    const s = sv(); const id = S6.openRow; const path = S6.paths[s.path];
    const row = S6.rows(path).find((x) => x.id === id) || S6.rows(path)[0];
    const v = s.samples[row.id] || (s.samples[row.id] = { checks: {}, weather: '待核' });
    const keys = keysOf(row);
    const tri = (k) => { const cur = v.checks[k] || 'u'; return `<div class="st6-tri" role="radiogroup">${[['y', '是'], ['n', '否'], ['u', '待核']].map(([c, t]) => `<button type="button" class="${c}${cur === c ? ' sel' : ''}" role="radio" aria-checked="${cur === c}" data-st6="rs-check" data-k="${k}" data-v="${c}">${t}</button>`).join('')}</div>`; };
    const step = (k, val, unit) => `<div class="st6-step"><button type="button" data-st6="rs-step" data-k="${k}" data-d="-1" aria-label="减少">−</button><b>${val == null ? '—' : val}</b><button type="button" data-st6="rs-step" data-k="${k}" data-d="1" aria-label="增加">+</button></div>`;
    const d = S6.dev(v.min, row.plan);
    const canMark = v.min != null && (!row.leg || v.m != null);
    const est = row.leg ? `<div class="st6-h">可选 · Apple 地图步行估算</div><div class="st6-list">
        <div class="st6-ck"><div class="tx">两处均为公共地标<span>同意后向 Apple 地图发送所选地标查询和步行请求</span></div><button type="button" class="toggle${S6.estOk ? ' on' : ''}" data-st6="rs-estok" aria-label="同意估算"></button></div>
        ${S6.estOk ? `<button type="button" class="st6-row" data-push="studio-place-search" data-params='{"mode":"leg","q":"${esc(S6.st(row.from).name)}"}'><span class="no">${I('fk-search', 16)}</span><div class="tx"><b>搜索起点</b><span>${esc(S6.st(row.from).name)}</span></div>${I('chev', 14).replace('<svg', '<svg class="chev"')}</button>
        <button type="button" class="st6-row" data-push="studio-place-search" data-params='{"mode":"leg","q":"${esc(S6.st(row.n).name)}"}'><span class="no">${I('fk-search', 16)}</span><div class="tx"><b>搜索终点</b><span>${esc(S6.st(row.n).name)}</span></div>${I('chev', 14).replace('<svg', '<svg class="chev"')}</button>
        <div style="padding:12px 16px"><button type="button" class="st6-btn sm" data-st6="rs-est" style="width:100%">按所选两点估算步行</button></div>
        ${v.est ? `<div class="st6-ck"><div class="tx">Apple 地图估计 ${v.est.m} 米 · ${v.est.min} 分钟<span>手填数据优先</span></div><button type="button" class="st6-btn sm" data-st6="rs-useest">填入</button></div>` : ''}` : ''}
      </div>` : '';
    return `<div class="st6-sheet" data-st6-sheet="rs-station"><h4>${esc(rowLabel(row))}</h4>
      ${row.archive ? S6.banner('st6-doc', '仅查档 · 改为实地需先替换绑定并复测', 'info', { t: '站点绑定', on: { push: 'studio-site-binding' } }) : ''}
      <div class="st6-h">计时</div><div class="st6-list">
        <div class="st6-num"><span class="tx">计划</span><b style="font:600 16px var(--sysd)">${row.plan} 分</b></div>
        <div class="st6-num"><span class="tx">${row.leg ? '步行分钟' : row.field ? '停留或游玩分钟' : '试玩分钟'}</span>${step('min', v.min)}</div>
        ${row.leg ? `<div class="st6-num"><span class="tx">步行米数</span><input inputmode="numeric" maxlength="6" value="${v.m == null ? '' : v.m}" placeholder="未知" data-st6-in="rs-m" aria-label="步行米数"></div>` : ''}
        <div class="st6-num"><span class="tx">计划 vs 实测</span>${d == null ? S6.pill('未实测', 'mute') : S6.pill(`${d > 0 ? '+' : ''}${d}% · ${Math.abs(d) <= 20 ? '±20% 内' : '超出 ±20%'}`, Math.abs(d) <= 20 ? 'ok' : 'warn')}</div>
      </div>
      ${row.field ? `<div class="st6-h">开放时间</div><div class="st6-list">
        <div class="st6-num"><span class="tx">开放</span><input inputmode="numeric" maxlength="4" value="${esc(v.opens || '')}" placeholder="未知" data-st6-in="rs-hours" data-k="opens" aria-label="开放"></div>
        <div class="st6-num"><span class="tx">闭场</span><input inputmode="numeric" maxlength="4" value="${esc(v.closes || '')}" placeholder="未知" data-st6-in="rs-hours" data-k="closes" aria-label="闭场"></div>
      </div>
      <div class="st6-h">照片</div><div class="st6-list"><div class="st6-photo"><button type="button" class="ph${v.checks.photo === 'y' ? ' has' : ''}" data-st6="rs-photo" aria-label="拍照">${I('camera', 22)}</button><div style="flex:1;font:400 13px/1.4 var(--sys);color:var(--ink3);align-self:center">${v.checks.photo === 'y' ? '已核对视角 · 照片只存本机' : '拍一张与题面同视角的照片'}</div></div></div>
      <div class="st6-h">安全替代出口</div><div class="st6-list"><div class="st6-num"><span class="tx" style="flex:0 0 auto">${I('st6-exit', 18)}</span><input style="flex:1;width:auto;text-align:left;padding:0 10px;font:400 15px var(--sys)" value="${esc(v.exit || '')}" placeholder="如：东侧台阶下至步道" data-st6-in="rs-exit" aria-label="安全替代出口"></div></div>` : ''}
      ${row.field || row.leg ? `<div class="st6-h">实测环境</div><div class="st6-list"><div class="st6-chips">${S6.WEATHER.map((w) => `<button type="button" class="st6-chip${(v.weather || '待核') === w ? ' sel' : ''}${w === '有危险' ? ' bad' : ''}" data-st6="rs-weather" data-v="${w}">${w}</button>`).join('')}</div></div>` : ''}
      ${est}
      <div class="st6-h">核对清单</div><div class="st6-list">${keys.map((k) => `<div class="st6-ck"><div class="tx">${esc(k[1])}${k[2] ? `<span>${esc(k[2])}</span>` : ''}</div>${tri(k[0])}</div>`).join('')}</div>
      <div class="st6-h">实测标记</div><div class="st6-list">${v.measured ? `<div class="st6-num"><span class="tx">采样时间</span><span class="st6-pill">${esc(v.measured)}</span></div><div class="st6-num"><span class="tx">复核期限</span><button type="button" class="st6-pill${v.staleFlag ? ' warn' : ''}" style="border:0;cursor:pointer" data-asheet='{"title":"复核期限","items":[{"t":"7 天后","toast":"复核期限 · 7 天后"},{"t":"30 天后","toast":"复核期限 · 30 天后"},{"t":"90 天后","toast":"复核期限 · 90 天后"}]}'>${esc(v.review || '未填')}</button></div><button type="button" class="st6-row" data-st6="rs-unmark" style="color:#FF6961"><div class="tx"><b style="color:#FF6961">撤销实测标记</b></div></button>` : `<div style="padding:12px 16px"><button type="button" class="st6-btn pri" style="width:100%" data-st6="rs-mark"${canMark ? '' : ' disabled'}>${row.field || row.leg ? '确认本人现场实测' : '确认本人试玩计时'}</button></div>`}</div>
      ${v.measured && !v.review ? '<div class="group-foot">请指定复核期限，未填按待核处理</div>' : ''}
      <div class="st6-btns"><button type="button" class="st6-btn pri" data-close>完成</button></div></div>`;
  };

  P.page({
    id: ID, title: '路线与实测', area: '主题工作室', route: null, states: STATES,
    nav: { title: '路线与实测', right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '站点绑定', push: 'studio-site-binding' }, { t: '预览玩家查档版', push: 'studio-site-view', pstate: 'archive' }, { t: '清空本版记录', destructive: true, dialog: { title: '清空本版记录？', msg: '只删除本机采样，不改变发布状态。', ok: '清空', danger: true, then: { state: 'normal', toast: '已清空' } } }] } } }] },
    st6Body: body,
    render: (ctx) => { S6.ctx[ID] = ctx; return body(ctx); },
    bind: (root, ctx) => {
      S6.ctx[ID] = ctx;
      clearInterval(S6.rsTimer);
      const s = sv();
      if (s.walking) {
        S6.rsTimer = setInterval(() => {
          if (!root.isConnected) { clearInterval(S6.rsTimer); return; }
          if (S6.rsPaused) return;
          s.walking.elapsed += 1; const c = root.querySelector('[data-st6-clock]');
          if (c) c.textContent = String(Math.floor(s.walking.elapsed / 60)).padStart(2, '0') + ':' + String(s.walking.elapsed % 60).padStart(2, '0');
        }, 1000);
      }
    },
    sheets: {
      'rs-station': stationSheet,
      'rs-export': () => `<div class="st6-sheet" data-st6-sheet="rs-export"><h4>路线核对清单</h4><div class="st6-mono">${esc(S6.checklist(sv()))}</div><div class="st6-btns"><button type="button" class="st6-btn pri" data-busy data-busy-then='{"toast":"已导出 route-checklist.txt"}'>${I('share', 18)}存储到文件</button></div><div class="st6-btns" style="margin-top:10px"><button type="button" class="st6-btn" data-toast="清单未导出，请检查存储空间">模拟导出失败</button></div></div>`,
      'rs-layers': () => `<div class="st6-sheet"><h4>地图图层</h4><div class="st6-list">${[['路线', 1], ['现场场次', 1], ['已走路段', 1], ['街道名', 0]].map(([t, on]) => `<div class="st6-ck"><div class="tx">${t}</div><button type="button" class="toggle${on ? ' on' : ''}" data-toggle aria-label="${t}"></button></div>`).join('')}</div></div>`,
    },
  });

  /* ---------- actions ---------- */
  const openRow = (id) => { S6.openRow = id; P.openSheet('rs-station', true); };
  const touch = (v) => { v.measured = null; v.review = null; const s = sv(); s.msg = '记录已修改，请保存。'; };
  const sample = () => { const s = sv(); const v = s.samples[S6.openRow] || (s.samples[S6.openRow] = { checks: {}, weather: '待核' }); return v; };
  const both = () => { S6.refreshSheet(); S6.refresh(); };
  S6.act('rs-open', (el) => openRow(el.dataset.row));
  S6.act('rs-path', (el) => { sv().path = +el.dataset.i; S6.refresh(); });
  S6.act('rs-num', (el) => { const s = sv(); const v = el.value.replace(/\D/g, '').slice(0, 4); s[el.dataset.k] = v; el.value = v; s.msg = '记录已修改，请保存。'; S6.refresh(); });
  S6.act('rs-step', (el) => { const v = sample(); const row = S6.rows(S6.paths[sv().path]).find((x) => x.id === S6.openRow); v.min = Math.max(1, Math.min(1440, (v.min == null ? row.plan : v.min) + (+el.dataset.d))); touch(v); both(); });
  S6.act('rs-m', (el) => { const v = sample(); const n = parseInt(el.value.replace(/\D/g, ''), 10); v.m = n > 0 && n <= 999999 ? n : null; touch(v); both(); });
  S6.act('rs-hours', (el) => { const v = sample(); const t = el.value.replace(/\D/g, '').slice(0, 4); v[el.dataset.k] = t; touch(v); both(); if (t && S6.clock(t) == null) P.toast('四位时刻，如 0930'); });
  S6.act('rs-exit', (el) => { const v = sample(); v.exit = el.value.slice(0, 60); v.checks.exit = v.exit ? (v.checks.exit === 'n' ? 'n' : 'y') : 'u'; touch(v); both(); });
  S6.act('rs-weather', (el) => { const v = sample(); v.weather = el.dataset.v; touch(v); both(); if (el.dataset.v === '有危险') P.toast('改走替代方案'); });
  S6.act('rs-check', (el) => { const v = sample(); v.checks = Object.assign({}, v.checks, { [el.dataset.k]: el.dataset.v }); touch(v); both(); });
  S6.act('rs-photo', () => { const v = sample(); v.checks = Object.assign({}, v.checks, { photo: 'y' }); touch(v); both(); P.toast('照片已核对 · 只存本机'); });
  S6.act('rs-mark', () => { const v = sample(); v.measured = '12月21日'; v.review = '1月21日'; v.staleFlag = false; both(); P.toast('已确认本人实测'); });
  S6.act('rs-unmark', () => { const v = sample(); v.measured = null; v.review = null; both(); });
  S6.act('rs-estok', () => { S6.estOk = !S6.estOk; if (!S6.estOk) { const v = sample(); v.est = null; } S6.refreshSheet(); });
  S6.act('rs-est', (el) => { el.classList.add('busy'); setTimeout(() => { const v = sample(); const row = S6.rows(S6.paths[sv().path]).find((x) => x.id === S6.openRow); v.est = { m: row.m + 20, min: row.plan }; S6.refreshSheet(); }, 900); });
  S6.act('rs-useest', () => { const v = sample(); v.min = v.est.min; v.m = v.est.m; touch(v); both(); P.toast('已填入估算 · 仍需实走'); });
  S6.act('rs-save', (el) => { el.classList.add('busy'); setTimeout(() => { const s = sv(); s.msg = '已保存本版草稿的记录。'; S6.refresh(); }, 700); });
  S6.act('rs-walk', () => { const s = sv(); const st = S6.ctx[ID].state; s.walking = { at: (S6.rows(S6.paths[s.path]).find((r) => !(s.samples[r.id] || {}).measured) || {}).id || '1', elapsed: 0 }; S6.rsPaused = false; if (st === 'location-denied') S6.refresh(); else P.nav.setState('walking'); });
  S6.act('rs-pause', (el) => { S6.rsPaused = !S6.rsPaused; const l = el.querySelector('[data-st6-pl]'); if (l) l.textContent = S6.rsPaused ? '继续' : '暂停'; });
  S6.act('rs-arrive', () => {
    const s = sv(); const rows = S6.rows(S6.paths[s.path]); const i = rows.findIndex((r) => r.id === s.walking.at);
    const cur = rows[i]; const v = s.samples[cur.id] || (s.samples[cur.id] = { checks: {}, weather: '待核' });
    v.min = Math.max(1, Math.round(s.walking.elapsed / 60)); v.measured = '12月21日'; v.review = '1月21日';
    const next = rows[i + 1];
    if (next) { s.walking = { at: next.id, elapsed: 0 }; P.toast(`已记录 ${v.min} 分 · 下一段：${next.leg ? '步行' : S6.st(next.n).name}`); S6.refresh(); }
    else { s.walking = null; P.toast('全部场次已采样'); S6.refresh(); }
  });
})(window.Proto);
