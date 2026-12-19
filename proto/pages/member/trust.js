/* Member lane — trust & community pages: report (report-sheet flow), report-list (report-mine),
   report-detail, complaint, appeal (appeal-mine), invite (myinvite). */
(function (P) {
  const { ui } = P;
  const M = P.member;
  const I = P.icon;
  const esc = P.esc;
  const A = ui.attrs;
  const S = M.store;
  const res = (kind, title, sub, btns) => `<div class="member-res"><span class="big ${kind}">${kind === 'wait' ? '<span class="member-spin"></span>' : I(kind === 'ok' ? 'check' : 'warn', 30)}</span><b>${esc(title)}</b>${sub ? `<p>${sub}</p>` : ''}</div>${btns ? `<div class="pad gap8" style="margin-top:14px">${btns}</div>` : ''}`;

  /* ============ report · subpackageMember/components/cy/report-sheet (举报流程) ============ */
  P.page({
    id: 'report', title: '举报', area: '我的', route: null,
    states: ['normal', 'form', 'loading', 'load-failed', 'submitting', 'success', 'failed', 'unknown'],
    nav: ({ params }) => ({ title: '举报' + (params.target || '') }),
    render: ({ state, params }) => {
      const target = params.target || '内容';
      const r = M.reportReasons.find((x) => x.t === S.report.reason);
      if (state === 'loading') return res('wait', '正在读取举报原因');
      if (state === 'load-failed') return res('bad', '暂时无法举报', '举报原因没有加载出来，请检查网络', `<button class="btn primary" data-busy data-busy-then='{"state":"normal"}'>重试</button><button class="btn secondary" data-back>取消</button>`);
      if (state === 'submitting') return res('wait', '正在提交举报', '请勿离开本页');
      if (state === 'success') return res('ok', '举报已提交', '受理编号 RP20261211-0231。处理进度会通过系统消息通知你。', `<button class="btn primary" data-back>知道了</button><button class="btn secondary" data-push="report-list">查看我的举报</button>`);
      if (state === 'failed') return res('bad', '举报没有提交成功', '说明里包含无法识别的内容，请修改后再试', `<button class="btn primary" data-state="form">返回修改</button><button class="btn secondary" data-back>取消</button>`);
      if (state === 'unknown') return res('bad', '提交结果未知', '网络中断，暂时无法确认是否已提交。再试一次不会重复提交。', `<button class="btn primary" data-state="submitting">再试一次</button><button class="btn secondary" data-back>稍后再说</button>`);
      if (state === 'form') {
        const reason = r || M.reportReasons[2];
        return `<div class="subtitle" style="margin-top:4px">举报原因：<b style="color:var(--ink)">${esc(reason.t)}</b></div>${reason.note ? `<div class="banner">${I('warn', 16)}${esc(reason.note)}</div>` : ''}
          <div class="field"><label>具体说明 <span style="color:var(--red)">*</span></label><textarea id="m-rp-t" maxlength="300" placeholder="写一下具体发生了什么，便于平台核实" data-mcount="m-rp-c" data-minput="rpText">${esc(S.report.text)}</textarea><div class="hint"><span id="m-rp-h">至少 5 个字</span><span id="m-rp-c">${S.report.text.length}/300</span></div></div>
          <div class="pad"><div class="member-grid3" style="margin-bottom:8px"><button class="member-tile add" data-mact="rpShot">${I('camera', 20)}<span>添加截图</span></button></div><div class="tiny faint">被举报方看不到你的身份。</div></div>
          <div style="height:100px"></div><div class="cta"><button class="btn secondary" data-state="normal">换个原因</button><button class="btn primary" id="m-rp-ok" data-mact="rpSubmit">提交举报</button></div>`;
      }
      return `<div class="subtitle" style="margin-top:4px">你正在举报这个${esc(target)}，请选择原因</div><div class="group">${M.reportReasons.map((x) => `<div class="member-opt${S.report.reason === x.t ? ' on' : ''}" role="radio" aria-checked="${S.report.reason === x.t}" data-mact="rpPick" data-v="${esc(x.t)}" style="margin:0;border-radius:0"><div><span>${esc(x.t)}</span>${x.d ? `<small>${esc(x.d)}</small>` : ''}</div><span class="ck">${I('check', 18)}</span></div>`).join('')}</div>
        <div class="group-foot">恶意举报会影响你的账号信誉</div><div style="height:100px"></div><div class="cta"><button class="btn primary" id="m-rp-next" ${S.report.reason ? '' : 'disabled'} data-state="form">下一步</button></div>`;
    },
    bind: (root, { state }) => {
      if (state === 'submitting') setTimeout(() => { if (root.isConnected) P.nav.setState('success'); }, 1100);
      if (state === 'loading') setTimeout(() => { if (root.isConnected) P.nav.setState('normal'); }, 1200);
      const t = root.querySelector('#m-rp-t'); if (t) M.inp.rpText(t);
    },
  });
  Object.assign(M.act, {
    rpPick: (el) => { S.report.reason = el.dataset.v; el.parentElement.querySelectorAll('.member-opt').forEach((o) => { o.classList.toggle('on', o === el); o.setAttribute('aria-checked', String(o === el)); }); const n = document.querySelector('.screen:last-child #m-rp-next'); if (n) n.disabled = false; },
    rpShot: (el) => { const g = el.parentElement; if (g.children.length >= 4) { P.toast('最多 3 张截图'); return; } el.insertAdjacentHTML('beforebegin', `<div class="member-tile"><img src="assets/fe-night.jpg" alt=""><button class="x" data-mact="rpShotDel" aria-label="删除截图">${I('xmark', 12)}</button></div>`); },
    rpShotDel: (el) => el.parentElement.remove(),
    rpSubmit: () => { const t = document.querySelector('.screen:last-child #m-rp-t'); if (!t || t.value.trim().length < 5) { const h = document.getElementById('m-rp-h'); if (h) { h.style.color = '#FF6961'; h.textContent = '请至少写 5 个字说明'; } t.parentElement.classList.add('err'); return; } S.report.text = t.value; P.nav.setState('submitting'); },
  });
  M.inp.rpText = (el) => { S.report.text = el.value; const b = document.getElementById('m-rp-ok'); el.parentElement.classList.remove('err'); const h = document.getElementById('m-rp-h'); if (h) { h.style.color = ''; h.textContent = el.value.trim().length >= 5 ? '描述清晰会更快处理' : '至少 5 个字'; } if (b) b.classList.toggle('dim', el.value.trim().length < 5); };

  /* ============ report-list · /subpackageMember/report-mine/index ============ */
  P.page({
    id: 'report-list', title: '我的举报', area: '我的', route: '/subpackageMember/report-mine/index',
    states: ['normal', 'loading', 'empty', 'error', 'signed-out'],
    nav: { title: '' },
    render: ({ state }) => {
      const head = '<div class="lt">我的举报</div>';
      if (state === 'signed-out') return head + ui.signedOut({ detail: '登录后查看举报进度' });
      if (state === 'loading') return head + ui.skeleton('list');
      if (state === 'error') return head + ui.error({ title: '举报记录加载失败' });
      if (state === 'empty') return head + ui.empty({ icon: 'm-shield', title: '还没有举报记录', detail: '在帖文、用户或活动的「更多」里可以举报' });
      const all = M.reports.concat(M.reportMoreLoaded ? M.moreReports : []);
      const row = (r) => `<div class="member-row" data-push="report-detail"${A({ params: { id: r.id } })} data-decided="${r.decided ? 1 : 0}"><div class="main"><div class="between"><b>${esc(r.target)} · ${esc(r.reason)}</b>${M.tag(r.stage, r.tone)}</div><span>${esc(r.created)}</span>${r.eta ? `<span>${esc(r.eta)}</span>` : ''}</div>${I('chev', 14)}</div>`;
      return `${head}${ui.seg(['全部', '处理中', '已有结论'], 0, 'rl')}<div style="height:14px"></div>
        ${[0, 1, 2].map((i) => { const rows = all.filter((r) => i === 0 || (i === 1 ? !r.decided : r.decided)); return ui.pane('rl', i, rows.length ? `<div class="group">${rows.map(row).join('')}</div>${i === 0 && !M.reportMoreLoaded ? '<button class="member-lnk" data-mact="rlMore">加载更多</button>' : '<div class="member-end">已经到底了</div>'}` : ui.empty({ icon: 'tray', title: i === 2 ? '还没有已出结论的举报' : '没有处理中的举报' })); }).join('')}`;
    },
  });
  M.act.rlMore = (el) => { el.textContent = '正在加载…'; setTimeout(() => { M.reportMoreLoaded = true; M.rerender(); }, 800); };

  /* ============ report-detail · /subpackageMember/report-detail/index ============ */
  P.page({
    id: 'report-detail', title: '举报进度', area: '我的', route: '/subpackageMember/report-detail/index',
    states: ['normal', 'appealing', 'investigating', 'loading', 'missing-param', 'no-permission', 'error', 'no-timeline', 'appeal-fail', 'appeal-unknown'],
    nav: { title: '' },
    sheets: {
      appealForm: () => `<h4>提交申诉</h4><div class="pad"><textarea class="member-ta" id="m-ap-t" maxlength="300" placeholder="说明你对处理结论的异议和相关事实" data-mcount="m-ap-c">${esc(M.appealDraft || '')}</textarea><div class="member-count" id="m-ap-c">${(M.appealDraft || '').length}/300</div><div class="member-hint err" id="m-ap-h"></div><div style="height:10px"></div><button class="btn primary" data-mact="apNext">下一步</button></div>`,
      appealConfirm: () => `<h4>确认提交申诉</h4><div class="pad"><p class="muted small" style="margin:0">提交后举报会进入「申诉中」，申诉说明提交后不能修改。</p><div class="member-quote">${esc(M.appealDraft || '')}</div><div class="row"><button class="btn secondary" data-sheet="appealForm">返回修改</button><button class="btn primary" data-mact="apSubmit" data-keep>确认提交</button></div></div>`,
      appealBusy: () => `<h4>提交申诉</h4>${res('wait', '正在提交申诉…')}<div class="pad"><button class="btn primary busy">提交中</button></div>`,
      appealOk: () => `<h4>申诉已受理</h4>${res('ok', '申诉已受理', '受理编号 AP-0931。平台会重新调查，结果会更新在举报进度里。', '<button class="btn primary" data-state="appealing">知道了</button>')}`,
      appealFail: () => `<h4>申诉没有提交成功</h4><div class="pad"><p style="margin-top:0">申诉没有提交成功，请稍后再试</p><button class="btn primary" data-close>知道了</button></div>`,
      appealUnknown: () => `<h4>还没确认申诉是否提交</h4><div class="pad"><p style="margin-top:0">网络异常，暂时没读到申诉记录。再试一次不会重复提交。</p><div class="row"><button class="btn secondary" data-close>稍后再看</button><button class="btn primary" data-mact="apRetry">再试一次</button></div></div>`,
    },
    render: ({ state, params }) => {
      const head = '<div class="lt">举报进度</div>';
      if (state === 'loading') return head + ui.skeleton('cards');
      if (state === 'missing-param') return head + ui.empty({ icon: 'warn', title: '链接已失效', action: { label: '返回', on: { back: '' } } });
      if (state === 'no-permission') return head + ui.noPermission({ title: '暂时不能查看这条举报', detail: '仅举报人可查看' });
      if (state === 'error') return head + ui.error({ title: '举报进度加载失败', detail: '服务暂时不可用' });
      let r = M.reports.concat(M.moreReports).find((x) => x.id === params.id) || M.reports[0];
      if (state === 'investigating') r = M.reports[1];
      const appealing = state === 'appealing';
      const stage = appealing ? '申诉中' : r.stage, tone = appealing ? 'orange' : r.tone;
      const nodes = state === 'no-timeline' ? [] : [['举报已提交', r.created]].concat(r.stage === '已受理' || r.stage === '调查中' || r.decided ? [['进入「已受理」', r.created.replace(/\d\d:\d\d$/, '22:30')]] : []).concat(r.stage === '调查中' || r.decided ? [['进入「调查中」', '2026-12-09 10:00']] : []).concat(r.decided ? [['进入「' + r.stage + '」', '2026-12-05 18:20']] : []).concat(appealing ? [['已提交申诉', '刚刚']] : []);
      return `${head}<div class="member-card"><div class="between" style="margin-bottom:6px"><h4 style="margin:0">${esc(r.target)} · ${esc(r.reason)}</h4>${M.tag(stage, tone)}</div><p>${appealing ? '申诉已受理，平台会重新调查' : esc(r.hint)}</p><div class="tiny faint">提交于 ${esc(r.created)}</div>${r.eta && !appealing ? `<div class="tiny faint">${esc(r.eta)}</div>` : ''}<div class="tiny" style="color:var(--green);margin-top:8px">${I('lock', 12)} 被举报方看不到你的身份和举报内容</div></div>
        ${r.decision ? `<div class="group-title">处理结论</div><div class="member-card"><p style="margin:0;color:var(--ink)">${esc(r.decision)}</p></div>` : ''}
        ${r.desc ? `<div class="group-title">你的举报说明</div><div class="member-card"><p style="margin:0">${esc(r.desc)}</p></div>` : ''}
        <div class="group-title">处理进度</div><div class="member-card">${nodes.length ? `<div class="member-tl">${nodes.map((n, i) => `<div class="n${i === nodes.length - 1 ? ' cur' : ''}"><b>${esc(n[0])}</b><span>${esc(n[1])}</span></div>`).join('')}</div>` : '<p class="small muted" style="margin:0">暂时还没有进度记录</p>'}</div>
        <div class="pad" style="margin-top:6px">${r.appealable && !appealing ? '<button class="btn secondary" data-sheet="appealForm">提交申诉</button>' : appealing ? '<div class="small muted" style="text-align:center">申诉已受理，复核结果会更新在这里</div>' : ''}</div>
        <button class="member-lnk" data-push="report-list">查看我的全部举报</button><div style="height:30px"></div>`;
    },
    bind: (root, { state }) => {
      if (state === 'appeal-fail') setTimeout(() => { if (root.isConnected) P.openSheet('appealFail'); }, 380);
      if (state === 'appeal-unknown') setTimeout(() => { if (root.isConnected) P.openSheet('appealUnknown'); }, 380);
    },
  });
  Object.assign(M.act, {
    apNext: () => { const t = document.getElementById('m-ap-t'); M.appealDraft = t.value.trim(); if (M.appealDraft.length < 10) { document.getElementById('m-ap-h').textContent = '请至少写 10 个字说明异议'; return; } P.closeOverlays(); setTimeout(() => P.openSheet('appealConfirm'), 320); },
    apSubmit: () => { P.openSheet('appealBusy'); setTimeout(() => P.openSheet('appealOk'), 1100); },
    apRetry: () => { P.openSheet('appealBusy'); setTimeout(() => P.openSheet('appealOk'), 1100); },
  });

  /* ============ complaint · /subpackageMember/complaint/index ============ */
  const TOPICS = ['外滩夜行 · 12月6日', '街头寻味猎人 · 11月30日', '苏州河胶片计划 · 11月18日'];
  const TYPES = ['服务与履约', '费用与退款', '安全与纠纷', '虚假宣传', '其他'];
  P.page({
    id: 'complaint', title: '投诉与建议', area: '我的', route: '/subpackageMember/complaint/index',
    states: ['normal', 'success', 'submitting', 'failed', 'loading', 'empty', 'error', 'signed-out', 'no-permission'],
    nav: { title: '' },
    sheets: {
      topic: () => `<h4>选择投诉活动</h4>${TOPICS.map((t, i) => `<div class="member-opt${S.complaint.topic === i ? ' on' : ''}" role="radio" data-mact="cpPick" data-k="topic" data-i="${i}">${esc(t)}<span class="ck">${I('check', 18)}</span></div>`).join('')}<div style="height:10px"></div>`,
      type: () => `<h4>选择投诉类型</h4>${TYPES.map((t, i) => `<div class="member-opt${S.complaint.type === i ? ' on' : ''}" role="radio" data-mact="cpPick" data-k="type" data-i="${i}">${esc(t)}<span class="ck">${I('check', 18)}</span></div>`).join('')}<div style="height:10px"></div>`,
    },
    render: ({ state }) => {
      const head = '<div class="lt">投诉与建议</div>';
      if (state === 'signed-out') return head + ui.signedOut({ title: '登录后发起投诉与查看进展', detail: ' ' });
      if (state === 'no-permission') return head + ui.noPermission({ title: '当前身份不能发起投诉', detail: '商家身份请在商家后台联系平台', action: { label: '重试', on: { busy: '', 'busy-then': { state: 'normal' } } } });
      if (state === 'loading') return head + `<div class="pad gap12">${'<div class="sk" style="height:70px"></div>'.repeat(4)}</div><div class="tiny faint" style="text-align:center;margin-top:10px">正在加载可投诉的活动</div>`;
      if (state === 'error') return head + ui.error({ title: '可投诉活动加载失败' });
      const C = S.complaint;
      const history = `<div class="sec"><h3 style="font-size:17px">我的处理进展</h3><button class="link" data-busy data-busy-then='{"toast":"进展已刷新"}'>${I('m-refresh', 14)} 刷新进展</button></div><div class="group">${C.history.map((h) => `<div class="member-row"${A({ asheet: { title: h.topicName, items: [{ t: '复制处理说明', toast: '已复制' }, { t: '对处理结果不满意，继续投诉', state: 'normal' }] } })}><div class="main"><div class="between"><b>${esc(h.topicName)}</b>${M.tag(h.statusText, h.statusText === '已处理' ? 'green' : 'orange')}</div><span style="color:var(--ink2)">${esc(h.reason)}</span>${h.handleNote ? `<span>处理说明：${esc(h.handleNote)}</span>` : ''}</div></div>`).join('')}</div><div style="height:40px"></div>`;
      if (state === 'empty') return head + ui.empty({ icon: 'ticket', title: '暂无可投诉的活动', detail: '参加过的活动结束后 30 天内可以投诉' }) + history;
      if (state === 'success') return head + res('ok', '投诉已提交', '平台会在 3 个工作日内处理，结果会出现在下方进展里') + `<div class="pad" style="margin-top:14px"><button class="btn secondary" data-mact="cpNew">再提一条</button></div>` + history;
      const ready = C.topic >= 0 && C.reason.trim().length > 0;
      return `${head}${state === 'failed' ? `<div class="banner err">${I('warn', 16)}投诉没有提交：网络超时 <button class="link" data-state="submitting" style="margin-left:auto">重试</button></div>` : ''}
        <div class="group-title">投诉活动 <span style="color:var(--red)">*</span></div><div class="group">${ui.cell({ title: C.topic >= 0 ? TOPICS[C.topic] : '请选择要投诉的活动', on: { sheet: 'topic' } })}</div>
        <div class="group-title">投诉类型</div><div class="group">${ui.cell({ title: C.type >= 0 ? TYPES[C.type] : '请选择投诉类型（可选）', on: { sheet: 'type' } })}</div>
        <div class="field" style="margin-top:22px"><label>投诉内容 <span style="color:var(--red)">*</span></label><textarea id="m-cp-r" maxlength="500" placeholder="请详细描述遇到的问题…" data-mcount="m-cp-c" data-minput="cpReason">${esc(C.reason)}</textarea><div class="hint"><span></span><span id="m-cp-c">${C.reason.length}/500</span></div></div>
        <div class="field"><label>联系方式</label><input id="m-cp-ct" maxlength="50" placeholder="手机号/微信（可选）" value="${esc(C.contact)}" data-minput="cpContact"></div>
        <div class="pad"><button class="btn primary${state === 'submitting' ? ' busy' : ''}" id="m-cp-ok" ${ready ? '' : 'disabled'} data-mact="cpSubmit">${state === 'submitting' ? '' : '提交投诉'}</button></div>${history}`;
    },
    bind: (root, { state }) => { if (state === 'submitting') setTimeout(() => { if (root.isConnected) M.act.cpDone(); }, 1100); },
  });
  Object.assign(M.act, {
    cpPick: (el) => { S.complaint[el.dataset.k] = +el.dataset.i; P.closeOverlays(); M.rerender(M.curState() === 'failed' ? 'failed' : 'normal'); },
    cpSubmit: () => P.nav.setState('submitting'),
    cpDone: () => { const C = S.complaint; C.history.unshift({ id: 'h' + Date.now(), topicName: TOPICS[C.topic].split(' · ')[0], statusText: '待处理', reason: C.reason, handleNote: '' }); C.topic = -1; C.type = -1; C.reason = ''; C.contact = ''; P.nav.setState('success'); },
    cpNew: () => P.nav.setState('normal'),
  });
  M.inp.cpReason = (el) => { S.complaint.reason = el.value; const b = document.getElementById('m-cp-ok'); if (b) b.disabled = !(S.complaint.topic >= 0 && el.value.trim()); };
  M.inp.cpContact = (el) => { S.complaint.contact = el.value; };

  /* ============ appeal · /subpackageMember/appeal-mine/index ============ */
  // 12-19 v4: the arrival appeal (play_arrive_guard, 移动速度异常) is listed here too; the mini-program list has only 计分申诉 / 成绩争议
  if (M.appeals && !M.appeals.some((a) => a.id === 'pa')) M.appeals.splice(1, 0, { id: 'pa', title: '到达申诉 · 第 3 站', en: ['Arrival appeal · stop 3', 'Bund Night Walk · Dec 10'], sub: '外滩夜行 · 12月10日', decided: false, push: 'play-arrive', pstate: 'appeal-sent' });
  P.page({
    id: 'appeal', title: '我的申诉', area: '我的', route: '/subpackageMember/appeal-mine/index',
    states: ['normal', 'loading', 'empty', 'error', 'signed-out', 'restricted'],
    nav: { title: '' },
    sheets: { rep: () => `<h4>账号信誉</h4><div class="group">${ui.cell({ icon: 'check', title: '正常', sub: '可以组队和报名赛事', chev: false })}${ui.cell({ icon: 'lock', title: '受限', sub: '暂时不能申请公开招募队伍和报名赛事', chev: false })}</div><div class="group-foot">信誉由近期举报结论、爽约和计分争议综合决定</div><div class="pad" style="margin-top:14px"><button class="btn secondary" data-close>知道了</button></div>` },
    render: ({ state }) => {
      const head = '<div class="lt">我的申诉</div>';
      if (state === 'signed-out') return head + ui.signedOut({ title: '登录后查看申诉', detail: ' ' });
      const rep = `<div class="group">${M.rcell({ icon: 'm-shield', title: '账号信誉', right: state === 'restricted' ? M.tag('受限', '') : M.tag('正常', 'green'), on: { sheet: 'rep' } })}</div><div style="height:16px"></div>`;
      if (state === 'loading') return head + rep + ui.skeleton('list');
      if (state === 'error') return head + rep + ui.error({ title: '申诉记录加载失败' });
      if (state === 'empty') return head + rep + ui.empty({ icon: 'm-shield', title: '还没有申诉记录', detail: '对计分或成绩有异议时，可以在本局计分页申诉' });
      // §7 · kobra Item + Badge (dot + word) — status before the one-line subtitle, hairline dividers
      const row = (a) => P.c7.item({ on: Object.assign({ push: a.push || 'orient-score' }, a.push ? { pstate: a.pstate } : { params: { session: a.session } }), title: a.en && P.lang() === 'en' ? a.en[0] : a.title,
        badge: a.decided ? [a.result === '已采纳' ? '#30D158' : '#8E8E93', a.result || '已有结论'] : ['#FF9F0A', '处理中'], sub: a.en && P.lang() === 'en' ? a.en[1] : a.sub });
      return `${head}${rep}${ui.seg(['全部', '处理中', '已有结论'], 0, 'apl')}<div style="height:14px"></div>${[0, 1, 2].map((i) => { const rows = M.appeals.filter((a) => i === 0 || (i === 1 ? !a.decided : a.decided)); return ui.pane('apl', i, rows.length ? `<div class="c7-list" style="margin:0 16px">${rows.map(row).join('')}</div><div class="member-end">已经到底了</div>` : ui.empty({ icon: 'tray', title: i === 2 ? '还没有已有结论的申诉' : '没有处理中的申诉' })); }).join('')}`;
    },
  });

  /* ============ invite · /subpackageMember/myinvite/myinvite ============ */
  const invStatus = (x, sync) => (x.mute ? (sync ? '已加入 · 奖励发放中' : '已加入 · 首购待完成') : (sync ? '已加入 · 奖励发放中' : '首购奖励已到账'));
  const invReward = (x, sync) => (x.mute || sync ? (sync ? '发放中' : '待解锁') : `${x.r} 积分`);
  const invTime = (x) => (x.t === '时间待同步' ? '邀请时间暂未记录' : x.t);
  P.page({
    id: 'invite', title: '邀请记录', area: '我的', route: '/subpackageMember/myinvite/myinvite',
    states: ['normal', 'loading', 'empty', 'error', 'no-permission', 'pending-sync', 'signed-out'],
    nav: { title: '邀请记录' },
    render: ({ state }) => {
      if (state === 'signed-out') return ui.error({ icon: 'person', title: '登录后查看邀请记录', detail: ' ', label: '登录', on: { push: 'login' } });
      if (state === 'no-permission') return ui.error({ title: '当前身份不能查看邀请记录', detail: ' ', label: '重试' });
      if (state === 'loading') return `<div class="pad gap12">${'<div class="sk" style="height:64px"></div>'.repeat(4)}</div>`;
      if (state === 'error') return ui.error({ title: '邀请记录加载失败', detail: ' ', label: '重试' });
      if (state === 'empty') return ui.artEmpty({ title: '还没有人接受你的邀请', fill: true, lg: true });
      const sync = state === 'pending-sync';
      const groups = M.invites.concat(M.inviteMore ? [M.moreInvites] : []);
      const people = groups.reduce((n, g) => n + g.items.length, 0);
      const earned = sync ? 0 : groups.reduce((n, g) => n + g.items.filter((x) => !x.mute).length, 0);
      const stack = groups.flatMap((g) => g.items).slice(0, 4);
      const latest = groups[0] && groups[0].items[0];
      return `<div class="member-inv"><div class="between"><span class="small muted">首购奖励积分</span>${sync ? '' : '<span class="chip">1280</span>'}</div><div class="v">${sync ? '<span style="font-size:28px;color:var(--ink3)">待同步</span>' : '+360'}</div><div class="row"><span class="member-stack">${stack.map((x) => `<img src="${x.a}" alt="">`).join('')}</span><span class="small muted">已邀请 ${people} 人${sync ? '' : ` · 已到账 ${earned} 人`}</span></div></div>
        ${sync || !latest ? '' : `<div class="member-earn"><div class="member-scan"><img src="${latest.a}" alt=""><span class="beam"></span><span class="ok">${I('check', 13)}</span></div><div style="flex:1"><b style="font:700 17px var(--sysd)">+120 积分</b><div class="small muted">${esc(latest.n)} · 首购奖励已到账</div></div><span class="tiny faint">12月9日</span></div>`}
        ${groups.map((g) => {
          const got = g.items.filter((x) => !x.mute).length;
          const total = sync || !got ? `${g.items.length} 人` : g.reward;
          return `<div class="member-month"><span>${g.label}</span><span>${total}</span></div><div class="group">${g.items.map((x) => `<div class="member-row"><img src="${x.a}" alt="" style="width:40px;height:40px;border-radius:50%"><div class="main"><b>${esc(x.n)}</b><span>${esc(invTime(x))}</span><span>${esc(invStatus(x, sync))}</span></div><span class="member-pill${x.mute || sync ? ' mute' : ''}">${esc(invReward(x, sync))}</span></div>`).join('')}</div>`;
        }).join('')}
        ${M.inviteMore ? '' : '<button class="member-lnk" data-mact="invMore">加载更多</button>'}<div style="height:30px"></div>`;
    },
  });
  M.act.invMore = (el) => { el.textContent = '正在加载…'; setTimeout(() => { if (Math.random() < 0.35 && !M.invFailedOnce) { M.invFailedOnce = true; el.textContent = '没加载出来 · 重试'; return; } M.inviteMore = true; M.rerender(); }, 800); };
})(window.Proto);
