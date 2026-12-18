/* clubs-b · club host tools II: 活动运营 (event-ops) and 成员治理 / 举报 / 封禁申诉 (governance).
   Sources: chengyinhub-xcx/pages/club/event-ops, pages/club/governance. */
(function (P) {
  'use strict';
  const B = P.clubsB;
  const { ui } = P;
  const esc = P.esc;
  const I = P.icon;

  /* ======================= club-event-ops (活动运营) ======================= */
  const ROSTER_TABS = [['registered', '已报名'], ['waitlist', '候补'], ['arrived', '已到场'], ['noShow', '未到场']];
  const EO = {
    tab: 'registered',
    roster: {
      registered: [{ id: 1, name: '林夏', phone: '138****5621' }, { id: 2, name: '阿柚', phone: '139****0218' }, { id: 3, name: '周一一', phone: '' }],
      waitlist: [{ id: 4, name: 'Momo', state: '候补第 1 位 · 等待空位' }, { id: 5, name: '老陈', state: '已发放名额 · 30 分钟内认领' }],
      arrived: [{ id: 6, name: '小鹿', phone: '186****3321' }],
      noShow: [],
    },
    expanded: null,
    editing: null,
    topics: [{ name: '外滩夜行 · 霓虹拾光', range: '8月2日–8月16日', src: '自有', facts: '票价 ¥128 · 集合点 外滩信号台', tickets: 1 }, { name: '苏州河夜航', range: '9月1日–9月30日', src: '合作', facts: '票价 ¥88 · 集合点 四行仓库', tickets: 2, pay: '这个主题暂不能在线收款，玩家无法在线报名付费场次' }],
    topic: 0,
    rec: 'WEEKLY',
    startDate: '2026-12-13',
    customDates: ['2026-12-13', '2026-12-20'],
    count: '4',
    time: '19:30',
    leads: ['主理人（默认）', '林夏', '阿柚'],
    lead: 0,
    capacity: '',
    waitlist: true,
    offer: '30',
    pickIdx: 0,
  };
  const SERIES = [
    { id: 's1', title: '外滩夜行 · 霓虹拾光 · 每周', from: '12月13日起', waitlist: true, occ: [['12月6日 周六 19:30', '12 人已报名 · 不可编辑', '已锁定', ''], ['12月13日 周六 19:30', '8 人已报名', '可编辑', 'ok'], ['12月20日 周六 19:30', '0 人已报名', '可编辑', 'ok'], ['11月29日 周六 19:30', '已退款 6 单', '本场已取消', 'danger']] },
    { id: 's2', title: '苏州河夜航 · 自定义日期', from: '12月14日起', waitlist: false, occ: [['12月14日 周日 20:00', '3 人已报名', '可编辑', 'ok']] },
  ];
  const REC = [['ONCE', '单次'], ['WEEKLY', '每周'], ['CUSTOM_DATES', '自定义日期']];
  const days = (() => { const out = []; const d0 = new Date(2026, 11, 12); for (let i = 0; i < 60; i++) { const d = new Date(d0.getTime() + i * 864e5); out.push(`${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`); } return out; })();
  const eopx = (r) => Math.round(r * 402 / 750);
  const eoCss = document.createElement('style');
  eoCss.textContent = `
.screen[data-page="club-event-ops"],.screen[data-page="club-director"]{background:#F3F4F4;color:#000}
.screen[data-page="club-event-ops"]>.amb,.screen[data-page="club-director"]>.amb{display:none}
.phone:has(#stack>.screen:last-child[data-page="club-event-ops"]) .status,
.phone:has(#stack>.screen:last-child[data-page="club-director"]) .status{color:#000}
.screen[data-page="club-event-ops"]>.nav,.screen[data-page="club-director"]>.nav{color:#000;background:#F3F4F4}
.screen[data-page="club-event-ops"]>.nav::before,.screen[data-page="club-director"]>.nav::before,.screen[data-page="club-event-ops"].scrolled>.nav::before,.screen[data-page="club-director"].scrolled>.nav::before{background:#F3F4F4!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important;-webkit-mask-image:none!important;mask-image:none!important;bottom:0!important}
.screen[data-page="club-event-ops"].scrolled>.nav::after,.screen[data-page="club-director"].scrolled>.nav::after{display:none!important}
.screen[data-page="club-event-ops"]>.nav .glass-btn,.screen[data-page="club-director"]>.nav .glass-btn{color:#000!important;background:transparent!important;border:0!important;box-shadow:none!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important}
.screen[data-page="club-event-ops"] .clubs-b-pt,.screen[data-page="club-director"] .clubs-b-pt{margin:${eopx(48)}px ${eopx(32)}px ${eopx(16)}px;font:${eopx(58)}px/1.22 var(--sysd);font-weight:800;letter-spacing:0;color:#000}
.screen[data-page="club-event-ops"] .clubs-b-sec,.screen[data-page="club-director"] .clubs-b-sec{margin:${eopx(32)}px ${eopx(32)}px ${eopx(12)}px;font:${eopx(36)}px/1.2 var(--sysd);font-weight:800;color:#000}
.screen[data-page="club-event-ops"] .clubs-b-card,.screen[data-page="club-director"] .clubs-b-card{margin:0 ${eopx(32)}px;background:#fff;border-radius:${eopx(24)}px;color:#000}
.screen[data-page="club-event-ops"] .clubs-b-row,.screen[data-page="club-director"] .clubs-b-row{color:#000}
.screen[data-page="club-event-ops"] .clubs-b-row .tx b,.screen[data-page="club-director"] .clubs-b-row .tx b{font-weight:400;font-size:${eopx(28)}px;color:#000}
.screen[data-page="club-event-ops"] .clubs-b-row .tx span,.screen[data-page="club-director"] .clubs-b-row .tx span,
.screen[data-page="club-event-ops"] .clubs-b-row .v,.screen[data-page="club-director"] .clubs-b-row .v{color:#6B6B6B}
.screen[data-page="club-event-ops"] .clubs-b-row .v.danger,.screen[data-page="club-director"] .clubs-b-row .v.danger{color:#D0323B}
.screen[data-page="club-event-ops"] .clubs-b-row+.clubs-b-row::before,.screen[data-page="club-director"] .clubs-b-row+.clubs-b-row::before,
.screen[data-page="club-event-ops"] .clubs-b-row+.clubs-b-sub::before,.screen[data-page="club-director"] .clubs-b-row+.clubs-b-sub::before,
.screen[data-page="club-event-ops"] .clubs-b-sub+.clubs-b-row::before,.screen[data-page="club-director"] .clubs-b-sub+.clubs-b-row::before{border-top-color:#E8E8E8}
.screen[data-page="club-event-ops"] .clubs-b-note,.screen[data-page="club-director"] .clubs-b-note{color:#6B6B6B}
.screen[data-page="club-event-ops"] .clubs-b-note.warn,.screen[data-page="club-director"] .clubs-b-note.warn{color:#D58300}
.screen[data-page="club-event-ops"] .clubs-b-picker,.screen[data-page="club-director"] .clubs-b-picker,
.screen[data-page="club-event-ops"] .clubs-b-input,.screen[data-page="club-director"] .clubs-b-input{background:#EEEEEE;color:#000;border:1px solid #E8E8E8;border-radius:${eopx(16)}px}
.screen[data-page="club-event-ops"] .eo-opts,.screen[data-page="club-director"] .eo-opts{display:flex;gap:${eopx(12)}px;margin:0 ${eopx(32)}px}
.screen[data-page="club-event-ops"] .eo-opt,.screen[data-page="club-director"] .eo-opt{flex:1;min-height:${eopx(72)}px;border:1px solid #E8E8E8;border-radius:${eopx(16)}px;background:#fff;color:#404040;font-size:${eopx(24)}px;cursor:pointer}
.screen[data-page="club-event-ops"] .eo-opt.on,.screen[data-page="club-director"] .eo-opt.on{border-color:#171717;background:#EAEBEE;color:#171717;font-weight:700}
.screen[data-page="club-event-ops"] .chips,.screen[data-page="club-director"] .chips{margin:0 ${eopx(32)}px ${eopx(24)}px}
.screen[data-page="club-event-ops"] .chips button,.screen[data-page="club-director"] .chips button{background:#fff;color:#404040;border:1px solid #E8E8E8}
.screen[data-page="club-event-ops"] .chips button.sel,.screen[data-page="club-director"] .chips button.sel{background:#171717;color:#fff;border-color:#171717}
.screen[data-page="club-event-ops"] .clubs-b-mark,.screen[data-page="club-director"] .clubs-b-mark{background:#EAEBEE;color:#171717}
.screen[data-page="club-event-ops"] .clubs-b-member .tx b,.screen[data-page="club-director"] .clubs-b-member .tx b{color:#000}
.screen[data-page="club-event-ops"] .clubs-b-call,.screen[data-page="club-director"] .clubs-b-call{background:transparent;color:#000}
.screen[data-page="club-event-ops"] .clubs-b-mini,.screen[data-page="club-director"] .clubs-b-mini{background:#fff;color:#000;border:1px solid #E8E8E8}
.screen[data-page="club-event-ops"] .btn.primary,.screen[data-page="club-director"] .btn.primary{background:#000;color:#fff}
.screen[data-page="club-event-ops"] .clubs-b-cta,.screen[data-page="club-director"] .clubs-b-cta{position:static;background:none;padding:12px 16px 28px}
.screen[data-page="club-event-ops"] .state-box,.screen[data-page="club-director"] .state-box{color:#000}
.screen[data-page="club-event-ops"] .state-box b,.screen[data-page="club-director"] .state-box b{color:#000}
.screen[data-page="club-event-ops"] .state-box p,.screen[data-page="club-director"] .state-box p{color:#404040}
.screen[data-page="club-event-ops"] .toggle,.screen[data-page="club-director"] .toggle{background:#E4E4E4}
.screen[data-page="club-event-ops"] .toggle.on,.screen[data-page="club-director"] .toggle.on{background:#171717}
`;
  document.head.appendChild(eoCss);
  const hh = Array.from({ length: 24 }, (_, i) => String(i).padStart(2, '0'));
  const mm = ['00', '05', '10', '15', '20', '25', '30', '35', '40', '45', '50', '55'];

  P.page({
    id: 'club-event-ops', title: '活动运营', area: '俱乐部', route: '/pages/club/event-ops/index',
    states: ['normal', 'hub', 'editing', 'cancelled', 'cancel-failed', 'cancel-readback', 'roster-error', 'series-error', 'topics-error', 'empty', 'loading', 'error', 'network-error', 'offline', 'no-permission', 'missing-param'],
    nav: { title: '', left: `<button class="glass-btn plain" aria-label="返回" data-back>${P.icon('back', 21)}</button>` },
    sheets: {
      topic: () => B.pickSheet('主题', EO.topics.map((t) => ({ t: `${t.name} · ${t.range} · ${t.src}`, sub: t.facts })), EO.topic, 'eoTopic'),
      lead: () => B.pickSheet('默认负责人', EO.leads.map((t) => ({ t })), EO.lead, 'eoLead'),
      date: () => { const cur = EO.pickIdx < 0 ? EO.startDate : EO.customDates[EO.pickIdx]; return B.wheelSheet('选择日期', [{ items: days, sel: Math.max(0, days.indexOf(cur)) }], 'eoDate'); },
      time: () => { const [h, m] = EO.time.split(':'); return B.wheelSheet('集合时刻', [{ items: hh, sel: hh.indexOf(h) }, { items: mm, sel: Math.max(0, mm.indexOf(m)) }], 'eoTime'); },
      cancel: () => `<h4>取消本场活动</h4><div class="field"><textarea class="clubs-b-ta" maxlength="255" placeholder="请输入取消原因（至少 2 个字）" aria-label="取消原因"></textarea></div><div class="pad" style="margin-top:14px"><button class="btn primary"${B.cb('eoCancelReason')}>确认取消</button></div>`,
    },
    render: ({ state }) => {
      const head = B.pt('活动运营');
      if (state === 'loading') return head + B.loading('正在加载活动运营');
      if (state === 'missing-param') return head + ui.empty({ icon: 'warn', title: '链接已失效', action: { label: '返回', primary: false, on: { back: '' } } });
      if (state === 'no-permission') return head + ui.noPermission({ title: '当前身份不能运营活动', detail: '当前角色没有活动运营或本场核销权限' });
      if (state === 'error') return head + ui.error({ title: '活动运营暂时不可用', detail: '活动权限暂时不可用，请稍后重试', label: '重新加载' });
      if (state === 'offline' || state === 'network-error') return head + ui.error({ icon: 'wifioff', title: '网络连接失败', detail: '网络没有连上', label: '重新加载' });
      const withActivity = state !== 'hub' && state !== 'editing' && state !== 'series-error' && state !== 'topics-error';
      const editing = state === 'editing' ? (EO.editing || 's1') : null;
      let html = head;
      if (withActivity) {
        let cancelRow;
        if (state === 'cancelled') cancelRow = `<div class="clubs-b-row static"><div class="tx"><b>本场已取消</b><span>原因：讲解员临时生病</span><span>退款任务已受理；通知已进入队列</span></div><span class="v danger">本场已取消</span></div>`;
        else if (state === 'cancel-failed') cancelRow = `<div style="padding:4px 0 14px">${B.inlineErr({ title: '本场取消未完成', sub: '取消失败，请稍后重试' })}<div class="pad" style="margin-top:10px"><button class="btn danger" data-sheet="cancel">重试取消本场</button></div></div>`;
        else if (state === 'cancel-readback') cancelRow = `<div style="padding:4px 0 14px">${B.inlineErr({ title: '本场取消未完成', sub: '取消状态刷新失败，请重试' })}<div class="pad" style="margin-top:10px"><button class="btn secondary"${B.cb('eoReadback')}>刷新</button></div></div>`;
        else cancelRow = B.row({ title: '取消本场', on: { sheet: 'cancel' }, chev: false });
        html += `${B.sec('本场管理')}<div class="clubs-b-card">${B.row({ title: '主持小费', value: '暂不可开通' })}${cancelRow}</div>`;
        // roster
        const list = EO.roster[EO.tab];
        const total = EO.roster.registered.length + EO.roster.arrived.length + EO.roster.noShow.length;
        let rosterBody;
        if (state === 'roster-error') rosterBody = B.inlineErr({ title: '名册加载失败', sub: '网络异常，请重试', action: '重试', on: { state: 'normal' } });
        else if (!list.length) rosterBody = `<div class="clubs-b-card" style="padding:22px;text-align:center"><span class="small muted">这一段暂时没有成员</span></div>`;
        else rosterBody = `<div class="clubs-b-card" id="clubs-b-roster">${list.map((m) => `<div class="clubs-b-member clubs-b-ins" data-mid="${m.id}">${B.mark(m.name)}<div class="tx"><b>${esc(m.name)}</b><span>${esc(EO.tab === 'waitlist' ? m.state : m.phone || '未留号码')}</span></div>${m.phone ? `<button class="clubs-b-call"${B.at({ asheet: B.phoneSheet(m.name, m.phone) })} aria-label="拨打 ${esc(m.name)} 的电话">${I('handset', 17)}</button>` : ''}${EO.tab !== 'waitlist' ? `<button class="clubs-b-mini${EO.tab === 'arrived' ? '' : ' pri'}"${B.cb('eoMark', m.id)}${state === 'cancelled' ? ' disabled' : ''}>${EO.tab === 'arrived' ? '更正未到' : '标记到场'}</button>` : ''}</div>`).join('')}</div>`;
        html += `${B.sec(`本场名册${state === 'roster-error' ? '' : ` · ${total} 人`}`)}
          <div class="clubs-b-note warn" style="margin:-2px 16px 10px">签到更正仅限活动开始至结束后 48 小时，本场可更正时段：12月13日 19:30 – 12月15日 22:30</div>
          <div class="chips" role="tablist" style="margin-bottom:10px">${ROSTER_TABS.map(([k, l]) => `<button class="${EO.tab === k ? 'sel' : ''}" role="tab" aria-selected="${EO.tab === k}"${B.cb('eoTab', k)}>${l}${EO.roster[k].length ? ' ' + EO.roster[k].length : ''}</button>`).join('')}</div>${rosterBody}`;
      }
      if (state === 'empty') {
        html += ui.empty({ icon: 'calendar', title: '暂无可开场的主题', action: { label: '发布主题', on: { push: 'publish-topic' } } });
        return html;
      }
      // date list (series)
      let series;
      if (state === 'series-error') series = B.inlineErr({ title: '系列列表加载失败', sub: '系列列表加载失败', action: '重试', on: { state: 'hub' } });
      else series = SERIES.map((s) => `${B.row({ title: s.title, sub: '候补' + (s.waitlist ? '开启' : '关闭'), value: editing === s.id ? '编辑中' : '编辑未来场次', tone: editing === s.id ? 'ok' : '', raw: B.cb('eoEdit', s.id) })}
          <div class="clubs-b-sub" role="button" tabindex="0"${B.cb('eoExpand', s.id)} aria-label="${EO.expanded === s.id ? '收起日期清单' : '展开日期清单'}"><span style="flex:1">日期清单（含已过去与已取消的场次）</span>${I('down', 14).replace('<svg', `<svg style="transition:transform .3s var(--spring);transform:rotate(${EO.expanded === s.id ? 180 : 0}deg)"`)}</div>
          ${EO.expanded === s.id ? `<div class="clubs-b-occ clubs-b-ins">${s.occ.map(([d, m, b, c]) => `<div role="button" tabindex="0" data-toast="${esc(d)} · ${esc(b)}"><div><b>${esc(d)}</b><span>${esc(m)}</span></div><span class="clubs-b-badge ${c}">${esc(b)}</span></div>`).join('')}</div>` : ''}`).join('');
      html += `${B.sec('日期清单')}<div class="clubs-b-card">${state === 'series-error' ? `<div style="padding-bottom:12px">${series}</div>` : series}${B.row({ title: '添加日期', raw: B.cb('eoNew'), right: I('plus', 18), chev: false })}</div>`;
      // form
      const t = EO.topics[EO.topic];
      let form = '';
      if (state === 'topics-error') form += B.inlineErr({ title: '可开场主题加载失败', sub: '网络异常，请重试', action: '重试', on: { state: 'hub' } });
      if (editing) form += `<div class="banner info" style="justify-content:space-between">${I('pencil', 15)}<span style="flex:1">编辑中</span><button class="link"${B.cb('eoExitEdit')}>退出编辑</button></div>`;
      form += `<label class="clubs-b-field-l">主题<i>*</i></label>${editing ? `<div class="clubs-b-picker locked">${esc(t.name)}<small>已锁定</small></div>` : `<button class="clubs-b-picker" data-sheet="topic">${esc(t.name)} · ${t.range} · ${t.src}${I('chev', 14)}</button>`}
        <div class="clubs-b-note">${esc(t.facts)}</div>${t.pay ? `<div class="clubs-b-note warn">${esc(t.pay)}</div>` : ''}
        <label class="clubs-b-field-l">重复方式<i>*</i></label>
        <div class="eo-opts">${REC.map(([k, l]) => `<button class="eo-opt${EO.rec === k ? ' on' : ''}"${B.cb('eoRec', k)} aria-pressed="${EO.rec === k}">${l}</button>`).join('')}</div>`;
      if (EO.rec !== 'CUSTOM_DATES') form += `<label class="clubs-b-field-l">首次日期<i>*</i></label><button class="clubs-b-picker"${B.cb('eoPickDate', -1)}>${EO.startDate}${I('chev', 14)}</button>`;
      if (EO.rec === 'WEEKLY') form += `<label class="clubs-b-field-l">场次数<i>*</i></label><div class="row pad"><input class="clubs-b-input" id="clubs-b-eo-count" style="margin:0;flex:1" inputmode="numeric" value="${esc(EO.count)}" placeholder="1–64" aria-label="场次数"><div class="stepper"><button${B.cb('eoCount', -1)} aria-label="减少">−</button><button${B.cb('eoCount', 1)} aria-label="增加">+</button></div></div>`;
      if (EO.rec === 'CUSTOM_DATES') form += `<label class="clubs-b-field-l">日期清单<i>*</i></label><div class="gap8">${EO.customDates.map((d, i) => `<div class="row pad clubs-b-ins"><button class="clubs-b-picker" style="margin:0;flex:1"${B.cb('eoPickDate', i)}>${d}${I('chev', 14)}</button><button class="clubs-b-mini danger"${EO.customDates.length <= 1 ? ' disabled' : ''}${B.cb('eoRemoveDate', i)} aria-label="移除 ${d}">移除</button></div>`).join('')}</div><div class="pad" style="margin-top:8px"><button class="btn secondary small"${B.cb('eoAddDate')}>${I('plus', 14)}添加日期</button></div>`;
      form += `<label class="clubs-b-field-l">集合时刻<i>*</i><em>集合前 24 小时停止退款</em></label><button class="clubs-b-picker" data-sheet="time">${EO.time}${I('chev', 14)}</button>`;
      if (!editing) form += `<label class="clubs-b-field-l">默认负责人</label><button class="clubs-b-picker" data-sheet="lead">${esc(EO.leads[EO.lead])}${I('chev', 14)}</button>`;
      html += `${B.sec(editing ? '编辑未来场次' : '重复方式')}${form}`;
      if (!editing) {
        html += `${B.sec('容量与候补')}${t.tickets <= 1 ? `<label class="clubs-b-field-l" style="margin-top:4px">容量（可选）</label><input class="clubs-b-input" id="clubs-b-eo-cap" inputmode="numeric" value="${esc(EO.capacity)}" placeholder="沿用票种" aria-label="容量">` : ''}
          <div class="clubs-b-card" style="margin-top:12px"><div class="clubs-b-row static"><div class="tx"><b>满员后开启候补</b></div><button class="toggle${EO.waitlist ? ' on' : ''}"${B.cb('eoWait')} aria-label="满员后开启候补" aria-pressed="${EO.waitlist}"></button></div></div>
          ${EO.waitlist ? `<label class="clubs-b-field-l">候补认领时长<i>*</i><em>${EO.offer ? (Number(EO.offer) % 60 === 0 ? Number(EO.offer) / 60 + ' 小时' : EO.offer + ' 分钟') : ''}</em></label><input class="clubs-b-input" id="clubs-b-eo-offer" inputmode="numeric" value="${esc(EO.offer)}" placeholder="5 分钟 – 1 天" aria-label="候补认领时长（分钟）">` : ''}
          <div class="clubs-b-cta"><button class="btn primary"${B.cb('eoSubmit', 'create')}>创建系列场次</button></div>`;
      } else html += `<div class="clubs-b-cta"><button class="btn primary"${B.cb('eoSubmit', 'update')}>保存未来场次</button></div>`;
      return html + '<div class="spacer"></div><div class="spacer"></div>';
    },
    bind: (root) => {
      const map = { 'clubs-b-eo-count': 'count', 'clubs-b-eo-cap': 'capacity', 'clubs-b-eo-offer': 'offer' };
      Object.keys(map).forEach((id) => { const el = root.querySelector('#' + id); if (el) el.addEventListener('input', () => { EO[map[id]] = el.value.replace(/\D/g, ''); }); });
    },
  });
  const eventOpsPage = P.pages['club-event-ops'];
  P.page(Object.assign({}, eventOpsPage, { id: 'club-director', title: '活动运营', area: '俱乐部', route: '/pages/club/event-ops/index' }));
  B.fn.eoTab = (k) => { EO.tab = k; B.rr(); };
  B.fn.eoMark = (id, el) => {
    const from = EO.tab; const to = from === 'arrived' ? 'noShow' : 'arrived';
    const i = EO.roster[from].findIndex((m) => m.id === id); if (i < 0) return;
    el.classList.add('busy'); el.textContent = '';
    setTimeout(() => {
      const row = el.closest('.clubs-b-member'); if (row) row.classList.add('clubs-b-out');
      setTimeout(() => { const [m] = EO.roster[from].splice(i, 1); EO.roster[to].unshift(m); B.rr(); P.toast(to === 'arrived' ? `已标记 ${m.name} 到场` : `已更正 ${m.name} 为未到`); }, 260);
    }, 500);
  };
  B.fn.eoExpand = (id) => { EO.expanded = EO.expanded === id ? null : id; B.rr(); };
  B.fn.eoEdit = (id) => { EO.editing = id; EO.topic = id === 's2' ? 1 : 0; EO.rec = id === 's2' ? 'CUSTOM_DATES' : 'WEEKLY'; B.rr('editing'); P.toast('已载入系列，修改只影响明天及之后的场次'); };
  B.fn.eoExitEdit = () => { B.rr('hub'); };
  B.fn.eoNew = () => { EO.rec = 'CUSTOM_DATES'; EO.customDates = [days[1]]; B.rr(B.top().state === 'editing' ? 'hub' : undefined); P.toast('已开始新的排期'); };
  B.fn.eoTopic = (i) => { EO.topic = i; B.rr(); };
  B.fn.eoLead = (i) => { EO.lead = i; B.rr(); };
  B.fn.eoRec = (k) => { EO.rec = k; B.rr(); };
  B.fn.eoPickDate = (i) => { EO.pickIdx = i; P.openSheet('date'); };
  B.fn.eoDate = () => { const [v] = B.wheelValues(); if (!v) return; if (EO.pickIdx < 0) EO.startDate = v; else EO.customDates[EO.pickIdx] = v; B.rr(); };
  B.fn.eoTime = () => { const [h, m] = B.wheelValues(); EO.time = `${h}:${m}`; B.rr(); };
  B.fn.eoAddDate = () => { if (EO.customDates.length >= 64) { P.toast('最多 64 个日期'); return; } EO.customDates.push(days[Math.min(days.length - 1, EO.customDates.length * 7)]); B.rr(); };
  B.fn.eoRemoveDate = (i) => { if (EO.customDates.length <= 1) return; EO.customDates.splice(i, 1); B.rr(); };
  B.fn.eoCount = (d) => { const n = Math.max(1, Math.min(64, (Number(EO.count) || 0) + d)); EO.count = String(n); B.rr(); };
  B.fn.eoWait = () => { EO.waitlist = !EO.waitlist; B.rr(); };
  B.fn.eoCancelReason = () => {
    const reason = B.sheetText();
    if (reason.length < 2 || reason.length > 255) { P.toast('取消原因需为 2–255 个字'); return; }
    EO.cancelReason = reason;
    P.closeOverlays();
    setTimeout(() => {
      P.openDialog({ title: '确认取消本场？', msg: '会下架本场、处理退款并终止候补。已核销的部分不退。', ok: '取消本场', cancel: '再想想', danger: true, then: { close: '' } });
      const ok = document.querySelector('#dialog .acts .rv-btn.pri');
      if (ok) ok.addEventListener('click', () => { P.toast('正在提交取消…'); setTimeout(() => B.rr('cancelled'), 700); }, { once: true });
    }, 320);
  };
  B.fn.eoReadback = () => B.rr('cancelled');
  B.fn.eoSubmit = (mode, el) => {
    const n = Number(EO.count);
    if (EO.rec === 'WEEKLY' && !(n >= 1 && n <= 64)) { P.toast('每周场次数需为 1–64'); return; }
    if (EO.capacity && !(Number(EO.capacity) >= 1 && Number(EO.capacity) <= 10000)) { P.toast('容量需为 1–10000'); return; }
    if (EO.waitlist && !(Number(EO.offer) >= 5 && Number(EO.offer) <= 1440)) { P.toast('候补窗口需为 5–1440 分钟'); return; }
    el.classList.add('busy'); el.textContent = mode === 'create' ? '正在创建…' : '正在更新…';
    setTimeout(() => {
      if (mode === 'create') SERIES.unshift({ id: 's' + (SERIES.length + 1), title: `${EO.topics[EO.topic].name} · ${REC.find((r) => r[0] === EO.rec)[1]}`, waitlist: EO.waitlist, occ: [[EO.startDate.slice(5).replace('-', '月') + '日 ' + EO.time, '0 人已报名', '可编辑', 'ok']] });
      B.rr(B.top().state === 'editing' ? 'hub' : undefined); P.toast(mode === 'create' ? '系列场次已创建' : '未来场次已更新');
    }, 1000);
  };

  /* ======================= club-governance (成员治理 / 举报 / 申诉) ======================= */
  const gx = (r) => Math.round(r * 402 / 750);
  const gvCss = document.createElement('style');
  gvCss.textContent = `
.screen[data-page="club-governance"]{background:#F3F4F4;color:#000;padding-bottom:${gx(64)}px}
.screen[data-page="club-governance"]>.amb{display:none}
.screen[data-page="club-governance"]>.nav{color:#000;background:#F3F4F4}
.screen[data-page="club-governance"]>.nav .glass-btn{color:#000!important;background:transparent!important;border:0!important;box-shadow:none!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important}
.screen[data-page="club-governance"]>.nav::before,.screen[data-page="club-governance"].scrolled>.nav::before{background:#F3F4F4!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important;-webkit-mask-image:none!important;mask-image:none!important;bottom:0!important}
.screen[data-page="club-governance"].scrolled>.nav::after{display:none!important}
.phone:has(#stack>.screen:last-child[data-page="club-governance"]) .status{color:#000}
.screen[data-page="club-governance"] .lt{margin:${gx(48)}px ${gx(32)}px ${gx(16)}px;color:#000!important;font:${gx(58)}px/1.22 var(--sysd);font-weight:800;letter-spacing:0}
.screen[data-page="club-governance"] .gv-sec{margin:${gx(40)}px ${gx(32)}px 0}
.screen[data-page="club-governance"] .lt+.gv-sec{margin-top:0}
.screen[data-page="club-governance"] .gv-h{display:block;color:#000;font-size:${gx(28)}px;font-weight:700}
.screen[data-page="club-governance"] .gv-card{margin-top:${gx(32)}px;padding:0 ${gx(28)}px;border-radius:${gx(32)}px;background:#fff}
.screen[data-page="club-governance"] .gv-act{display:flex;flex-direction:column;margin:${gx(40)}px ${gx(32)}px 0;padding:${gx(32)}px;border-radius:${gx(32)}px;background:#fff}
.screen[data-page="club-governance"] .lt+.gv-act{margin-top:0}
.screen[data-page="club-governance"] .gv-act .gv-card{margin-top:${gx(32)}px}
.screen[data-page="club-governance"] .gv-row{display:flex;align-items:center;gap:${gx(20)}px;padding:${gx(26)}px 0;color:#000}
.screen[data-page="club-governance"] .gv-row+.gv-row{border-top:1px solid #E8E8E8}
.screen[data-page="club-governance"] .gv-row.off{opacity:.45}
.screen[data-page="club-governance"] .gv-tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:${gx(8)}px}
.screen[data-page="club-governance"] .gv-row>b,.screen[data-page="club-governance"] .gv-tx b{overflow:hidden;color:#000;font-size:${gx(28)}px;font-weight:400;text-overflow:ellipsis;white-space:nowrap}
.screen[data-page="club-governance"] .gv-tx span,.screen[data-page="club-governance"] .gv-note{color:#6B6B6B;font-size:${gx(22)}px;font-weight:400;line-height:1.45}
.screen[data-page="club-governance"] .gv-note{display:block;margin-top:${gx(16)}px}
.screen[data-page="club-governance"] .gv-side{flex:none;display:flex;flex-direction:column;align-items:flex-end;gap:${gx(8)}px}
.screen[data-page="club-governance"] .gv-val{color:#6B6B6B;font-size:${gx(24)}px;font-variant-numeric:tabular-nums;text-align:right}
.screen[data-page="club-governance"] .gv-val.bad{color:#D0323B}
.screen[data-page="club-governance"] .gv-val.warn{color:#96610A}
.screen[data-page="club-governance"] .gv-unban{border:0;background:transparent;padding:0;color:#000;font-size:${gx(24)}px;font-weight:700;cursor:pointer}
.screen[data-page="club-governance"] .gv-pick{flex:none;margin-left:auto;color:#6B6B6B;font-size:${gx(24)}px}
.screen[data-page="club-governance"] .gv-chev{flex:none;margin-left:${gx(8)}px;color:#6B6B6B;display:flex}
.screen[data-page="club-governance"] .gv-do{flex:none;margin-left:auto;font-size:${gx(24)}px;font-weight:600}
.screen[data-page="club-governance"] .gv-do.bad{color:#D0323B}
.screen[data-page="club-governance"] .gv-do.warn{color:#96610A}
.screen[data-page="club-governance"] .gv-cta{margin-top:${gx(24)}px}
.screen[data-page="club-governance"] .gv-btn{width:100%;min-height:${gx(88)}px;border:0;border-radius:${gx(24)}px;background:#000;color:#fff;font-size:${gx(28)}px;font-weight:700;cursor:pointer}
.screen[data-page="club-governance"] .gv-smempty{padding:${gx(28)}px 0 ${gx(8)}px;text-align:center}
.screen[data-page="club-governance"] .gv-smempty b{display:block;color:#000;font-size:${gx(28)}px;font-weight:600}
.screen[data-page="club-governance"] .gv-smempty span{display:block;margin-top:${gx(8)}px;color:#6B6B6B;font-size:${gx(22)}px}
.screen[data-page="club-governance"] .gv-sk{padding:${gx(24)}px ${gx(32)}px}
.screen[data-page="club-governance"] .gv-sk i{display:block;height:${gx(72)}px;margin-bottom:${gx(16)}px;border-radius:${gx(16)}px;background:#ECEFF3}
.screen[data-page="club-governance"] .state-box,.screen[data-page="club-governance"] .state-box b{color:#000}
.screen[data-page="club-governance"] .state-box p{color:#404040}
.screen[data-page="club-governance"] .btn.primary{background:#000;color:#fff}
`;
  document.head.appendChild(gvCss);
  const GV = {
    bans: [
      { id: 1, name: '夜猫子', src: '俱乐部治理', at: '2026-11-20 14:02', exp: '至 2026-12-20 14:02', status: 'active', canUnban: true },
      { id: 2, name: '不准时的人', src: '平台治理', at: '2026-10-02 09:18', exp: '平台永久封禁', status: 'active', platform: true },
      { id: 3, name: '小番茄', src: '俱乐部治理', at: '2026-09-11 19:40', exp: '至 2026-10-11 19:40', status: 'lifted', note: '已当面道歉，同意解封' },
    ],
    member: -1, dur: 1, transferTo: -1,
    cases: [
      { type: '成员举报', reason: '活动现场多次辱骂其他队员，有群聊截图。', at: '2026-12-02 11:20', status: 'pending' },
      { type: '封禁申诉', reason: '封禁期间未有违规，希望提前解封。', at: '2026-11-18 16:05', status: 'rejected', decision: '证据不足，维持原封禁' },
    ],
  };
  const DUR = ['7 天', '30 天', '90 天'];
  const GV_ST = { active: ['封禁中', 'bad'], expired: ['已到期', ''], lifted: ['已解封', ''], pending: ['平台处理中', 'warn'], approved: ['已支持', ''], rejected: ['未支持', ''] };
  const gvChev = () => `<span class="gv-chev" aria-hidden="true">${I('chev', gx(28))}</span>`;
  P.page({
    id: 'club-governance', title: '成员治理', area: '俱乐部 · 主理人', route: '/pages/club/governance/index',
    states: ['normal', 'admin', 'no-records', 'report', 'report-empty', 'appeal', 'appeal-none', 'appeal-unknown', 'empty', 'loading', 'error', 'network-error', 'no-permission', 'missing-param'],
    nav: { title: '', left: `<button class="glass-btn plain" aria-label="返回" data-back>${I('back', 21)}</button>` },
    large: false,
    sheets: {
      member: () => B.pickSheet('选择成员', B.members.map((m) => ({ t: m.name, avatar: m.avatar })), GV.member, 'gvMember'),
      transfer: () => B.pickSheet('选择成员', B.members.map((m) => ({ t: m.name, avatar: m.avatar })), -1, 'gvTransferPick'),
      dur: () => B.pickSheet('选择期限', DUR.map((t) => ({ t })), GV.dur, 'gvDur'),
      ban: () => B.promptSheet({ title: `确认封禁 ${B.members[GV.member] ? B.members[GV.member].name : ''}`, content: '封禁后对方立即失去成员身份与群聊入口；解封只恢复申请资格，成员身份不会自动恢复。', placeholder: '填写封禁原因（必填）', confirm: '确认封禁', danger: true, cb: 'gvBan' }),
      unban: () => B.promptSheet({ title: `解除 ${(GV.bans.find((b) => b.id === GV.unbanId) || {}).name || ''} 的封禁`, placeholder: '填写复核说明（可选）', confirm: '解除封禁', cb: 'gvUnban' }),
      transferReason: () => B.promptSheet({ title: `转让主理人给 ${B.members[GV.transferTo] ? B.members[GV.transferTo].name : ''}`, placeholder: '填写交接原因（必填）', confirm: '确认转让', danger: true, cb: 'gvTransfer' }),
      report: () => B.promptSheet({ title: '举报这位成员', content: '成员「夜猫子」', placeholder: '说明具体事实（必填）', confirm: '提交平台', cb: 'gvCase' }),
      appeal: () => B.promptSheet({ title: '提交封禁申诉', placeholder: '说明申诉理由与事实（必填）', confirm: '提交平台', cb: 'gvCase' }),
    },
    render: ({ state }) => {
      const title = state.startsWith('report') ? '成员举报' : state.startsWith('appeal') ? '封禁申诉' : '成员治理';
      const head = `<div class="lt">${esc(title)}</div>`;
      if (state === 'loading') return head + `<div class="gv-sk" role="status">${'<i></i>'.repeat(4)}</div>`;
      if (state === 'missing-param') return head + ui.empty({ icon: 'info', title: '链接已失效', action: { label: '返回', on: { back: '' } } });
      if (state === 'no-permission') return head + ui.empty({ icon: 'lock', title: '当前身份不能管理成员', action: { label: '返回', on: { back: '' } } });
      if (state === 'network-error') return head + ui.error({ icon: 'wifioff', title: '网络连接失败', detail: '网络没有连上', label: '重新加载' });
      if (state === 'error') return head + ui.error({ title: '治理功能暂时不可用', detail: '治理权限暂时不可用', label: '重新加载' });
      if (state === 'empty') return head + ui.empty({ icon: 'people', title: '暂无可治理成员' });
      const cases = state === 'report-empty' ? [] : GV.cases;
      const caseBlock = `<div class="gv-sec"><b class="gv-h">我的平台工单</b>${cases.length ? `<div class="gv-card">${cases.map((c) => { const st = GV_ST[c.status] || ['', '']; return `<div class="gv-row"><span class="gv-tx"><b>${esc(c.type)}</b><span>${esc(c.reason)}</span><span>提交于 ${esc(c.at)}</span>${c.decision ? `<span>平台说明：${esc(c.decision)}</span>` : ''}</span><span class="gv-val${st[1] ? ' ' + st[1] : ''}">${esc(st[0])}</span></div>`; }).join('')}</div>` : '<div class="gv-smempty"><b>暂无已提交工单</b></div>'}</div>`;
      if (state.startsWith('report')) {
        return `${head}<div class="gv-act"><b class="gv-h">向平台提交治理举报</b><div class="gv-card"><div class="gv-row"><span class="gv-tx"><b>举报目标</b><span>成员「夜猫子」</span></span></div></div><div class="gv-cta"><button type="button" class="gv-btn" data-sheet="report">填写事实并提交平台</button></div></div>${caseBlock}`;
      }
      if (state.startsWith('appeal')) {
        let body = '';
        if (state === 'appeal-none') body = '<div class="gv-smempty"><b>当前没有可申诉的封禁</b><span>仅限期封禁可申诉</span></div>';
        else if (state === 'appeal-unknown') body = '<span class="gv-note">申诉通过后解封，需重新入会</span><div class="gv-cta"><button type="button" class="gv-btn" data-sheet="appeal">填写理由并提交申诉</button></div>';
        else body = `<div class="gv-card"><div class="gv-row"><span class="gv-tx"><b>封禁中的这条</b><span>俱乐部治理 · 2026-11-20 14:02 · 至 2026-12-20 14:02</span><span>封禁原因：活动中多次无故缺席</span></span></div></div><span class="gv-note">申诉通过后解封，需重新入会</span><div class="gv-cta"><button type="button" class="gv-btn" data-sheet="appeal">填写理由并提交申诉</button></div>`;
        return `${head}<div class="gv-act"><b class="gv-h">对当前有效封禁提出申诉</b>${body}</div>${caseBlock}`;
      }
      const owner = state !== 'admin';
      const bans = state === 'no-records' ? [] : GV.bans;
      const banHtml = bans.length ? `<div class="gv-card">${bans.map((b) => { const st = GV_ST[b.status] || ['', '']; return `<div class="gv-row"><span class="gv-tx"><b>成员「${esc(b.name)}」</b><span>${esc(b.src)} · ${esc(b.at)} · ${esc(b.exp)}${b.status === 'active' && b.platform ? ' · 仅平台可解封' : ''}</span>${b.note ? `<span>解封说明：${esc(b.note)}</span>` : ''}</span><span class="gv-side"><span class="gv-val${st[1] ? ' ' + st[1] : ''}">${esc(st[0])}</span>${b.canUnban ? `<button type="button" class="gv-unban"${B.cb('gvAskUnban', b.id)}>解封</button>` : ''}</span></div>`; }).join('')}</div>` : '<div class="gv-smempty"><b>暂无治理记录</b></div>';
      const m = GV.member >= 0 ? B.members[GV.member] : null;
      return `${head}<div class="gv-sec"><b class="gv-h">治理记录</b>${banHtml}</div>
        <div class="gv-sec"><b class="gv-h">对成员执行</b><div class="gv-card">
          <div class="gv-row" data-sheet="member" role="button" tabindex="0" aria-label="选择成员"><b>选择成员</b><span class="gv-pick">${m ? esc(m.name) : '未选择'}</span>${gvChev()}</div>
          <div class="gv-row" data-sheet="dur" role="button" tabindex="0" aria-label="选择期限"><b>选择期限</b><span class="gv-pick">${esc(DUR[GV.dur] || '未选择')}</span>${gvChev()}</div>
          <div class="gv-row${m ? '' : ' off'}" ${m ? 'data-sheet="ban"' : 'data-toast="先选择一位成员"'} role="button" tabindex="0" aria-disabled="${m ? 'false' : 'true'}"><b>封禁原因</b><span class="gv-do bad">填写原因并封禁</span></div>
          ${owner ? `<div class="gv-row" data-sheet="transfer" role="button" tabindex="0"><span class="gv-tx"><b>转让主理人</b><span>转让后你将失去主理人权限</span></span><span class="gv-do warn">选择成员</span></div>` : ''}
        </div></div>`;
    },
  });
  B.fn.gvMember = (i) => { GV.member = i; B.rr(); };
  B.fn.gvDur = (i) => { GV.dur = i; B.rr(); };
  B.fn.gvBan = () => {
    const reason = B.sheetText(); if (!reason) { P.toast('请填写封禁原因'); return; }
    const m = B.members[GV.member]; P.closeOverlays();
    setTimeout(() => { GV.bans.unshift({ id: Date.now(), name: m.name, src: '俱乐部治理', at: '2026-12-17 18:40', exp: '至 ' + ['2026-12-24 18:40', '2027-01-16 18:40', '2027-03-17 18:40'][GV.dur], status: 'active', canUnban: true }); B.members.splice(GV.member, 1); GV.member = -1; B.rr(); P.toast('已封禁并移出俱乐部'); }, 500);
  };
  B.fn.gvAskUnban = (id) => { GV.unbanId = id; P.openSheet('unban'); };
  B.fn.gvUnban = () => {
    const note = B.sheetText(); P.closeOverlays();
    const b = GV.bans.find((x) => x.id === GV.unbanId);
    setTimeout(() => { if (b) { b.status = 'lifted'; b.canUnban = false; if (note) b.note = note; } B.rr(); P.toast('已解除封禁'); }, 500);
  };
  B.fn.gvTransferPick = (i) => { GV.transferTo = i; setTimeout(() => P.openSheet('transferReason'), 340); };
  B.fn.gvTransfer = () => {
    const r = B.sheetText(); if (!r) { P.toast('请填写交接原因'); return; }
    const m = B.members[GV.transferTo]; P.closeOverlays();
    setTimeout(() => { B.rr('admin'); P.toast('主理人已转让给 ' + (m ? m.name : '这位成员')); }, 500);
  };
  B.fn.gvCase = () => {
    const r = B.sheetText(); if (!r) { P.toast('请填写事实说明'); return; }
    P.closeOverlays();
    const appeal = B.top().state.startsWith('appeal');
    setTimeout(() => { GV.cases.unshift({ type: appeal ? '封禁申诉' : '成员举报', reason: r, at: '2026-12-17 18:40', status: 'pending' }); B.rr(); P.toast('已提交平台处理'); }, 500);
  };

})(window.Proto);
