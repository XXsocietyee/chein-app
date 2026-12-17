/* clubs-a: 主理人申请 (/pages/club/apply), 创建俱乐部 (/pages/club/create), 编辑资料 (/pages/club/edit → scene-club-edit).
   Wizards are model-driven (A.mount): every field validates the way the mini-program does (onNextDisabledTap writes
   the missing-field errors under each field instead of a silent disabled button). */
(function (P) {
  'use strict';
  const A = P.clubsA;
  const { ui, esc } = P;
  const I = P.icon;
  const at = ui.attrs;

  const stepCount = (step) => `<span class="small muted" data-stepcount style="font-variant-numeric:tabular-nums;padding-right:6px">${step ? step + ' / 4' : ''}</span>`;
  const backBtn = `<button class="glass-btn" data-ca="back" aria-label="返回">${I('back', 21)}</button>`;
  const fieldBox = (o) => `<div class="field${o.err ? ' err' : ''}" data-fbox="${o.f}"><label>${esc(o.label)}${o.req ? '<span class="clubs-a-req" aria-hidden="true">*</span>' : ''}</label>${o.area
    ? `<textarea data-f="${o.f}" placeholder="${esc(o.ph)}" maxlength="${o.max || 200}" aria-label="${esc(o.label)}">${esc(o.v || '')}</textarea>`
    : `<input data-f="${o.f}" value="${esc(o.v || '')}" placeholder="${esc(o.ph)}"${o.type ? ` inputmode="${o.type}"` : ''} maxlength="${o.max || 30}" aria-label="${esc(o.label)}${o.req ? '，必填' : ''}">`}${o.hint || o.max ? `<div class="hint"><span>${esc(o.hint || '')}</span>${o.area ? `<span data-cnt="${o.f}">${(o.v || '').length}/${o.max}</span>` : ''}</div>` : ''}<div data-ferr="${o.f}">${A.fieldErr(o.err)}</div></div>`;
  const setErr = (root, f, msg) => { const box = root.querySelector(`[data-fbox="${f}"]`); if (box) box.classList.toggle('err', !!msg); const e = root.querySelector(`[data-ferr="${f}"]`); if (e) e.innerHTML = A.fieldErr(msg); };
  const shell = (body) => `<div data-host>${body || ''}</div>`;

  /* =============================== 主理人申请 =============================== */
  const APPLY_TITLES = ['先认识一下你', '你带过多少场？', '你能自己做哪些？', '有资质就传一份'];
  const EXP = ['没有经验', '1-5场', '5-20场', '20场以上'];
  const CAPS = [['canDesignRoute', '能设计城市路线'], ['canDesignTask', '能设计任务 · 解谜'], ['canNpc', '能带 NPC · 角色'], ['canMerchantCoop', '能与商家联动']];
  function applyModel(state) {
    const m = { mode: 'intro', step: 1, leaderName: '', phone: '', identity: '', coFounders: '', experience: '', maxEventSize: '', avgEventSize: '', caps: {}, hasGuideCert: false, certs: [], errors: {}, submitError: '', failOnce: state === 'failed' };
    const fill = () => Object.assign(m, { leaderName: '阿柚', phone: '138 0000 0000', identity: '户外领队', experience: '5-20场', caps: { canDesignRoute: true, canMerchantCoop: true }, certs: [{ src: 'assets/fe-night.jpg' }] });
    const s = { step1: 1, step2: 2, step3: 3, step4: 4, failed: 4, submitting: 4 }[state];
    if (s) { m.mode = 'form'; m.step = s; if (s > 1) fill(); }
    if (state === 'success') { m.mode = 'done'; fill(); }
    return m;
  }
  function applyCanNext(m) { return m.step === 1 ? !!(m.leaderName.trim() && m.phone.trim()) : m.step === 2 ? !!m.experience : true; }
  function uploadGrid(m) {
    return `<div class="clubs-a-upload">${m.certs.map((c, i) => `<div style="background-image:url(${c.src})" class="${c.up ? 'up' : ''}" role="img" aria-label="资质图 ${i + 1}">${c.fail ? `<span class="fail" data-ca="cert-retry" data-i="${i}" role="button">上传失败<br>点此重试</span>` : ''}${c.up ? '<span class="btn busy" style="position:absolute;inset:0;background:none;color:#fff;z-index:2"></span>' : ''}<button class="x" data-ca="cert-del" data-i="${i}" aria-label="删除">${I('xmark', 12)}</button></div>`).join('')}${m.certs.length < 9 ? `<button data-ca="cert-add" aria-label="添加资质图">${I('plus', 26)}</button>` : ''}</div>`;
  }
  function applyView(m, state) {
    if (m.mode === 'intro') return `<div class="clubs-a-introhero" style="background-image:url(assets/club_apply_hero.jpg)"></div><div class="clubs-a-introbody"><h1>把你带的人，\n变成你的俱乐部</h1><button class="btn primary" data-ca="start">成为主理人</button></div>`;
    if (m.mode === 'done') return `${A.pageTitle('成为主理人')}<div class="clubs-a-status clubs-a-rise"><div class="row"><span class="chip green">${I('check', 12)}已生效</span></div><div class="kv"><span>主理人</span><b>${esc(m.leaderName || '阿柚')}</b></div><div class="kv"><span>可建俱乐部</span><b>最多 2 个</b></div></div>
      <div style="height:320px"></div><div class="clubs-a-bottom"><button class="btn primary" ${at({ push: 'club-create', pstate: 'step1' })}>创建我的俱乐部</button></div>`;
    const e = m.errors;
    let body = '';
    if (m.step === 1) body = fieldBox({ f: 'leaderName', label: '实名/昵称', req: true, ph: '你的称呼', v: m.leaderName, err: e.leaderName })
      + fieldBox({ f: 'phone', label: '联系方式', req: true, ph: '手机号或微信号', v: m.phone, err: e.phone })
      + fieldBox({ f: 'identity', label: '身份说明（选填）', ph: '如 高校社团负责人 / 户外领队', v: m.identity })
      + fieldBox({ f: 'coFounders', label: '联合创始人（选填）', ph: '多人用逗号分隔', v: m.coFounders })
      + '<div class="group-foot" style="margin-top:0">联系方式不对外展示</div>';
    else if (m.step === 2) body = EXP.map((x) => `<div class="clubs-a-opt${m.experience === x ? ' on' : ''}" data-ca="exp" data-v="${x}" role="radio" aria-checked="${m.experience === x}"><b>${x}</b><span class="clubs-a-radio"></span></div>`).join('')
      + `<div style="margin:0 16px">${A.fieldErr(e.experience)}</div><div style="height:12px"></div>`
      + fieldBox({ f: 'maxEventSize', label: '最大带队人数（选填）', ph: '如 50', v: m.maxEventSize, type: 'numeric', max: 5 })
      + fieldBox({ f: 'avgEventSize', label: '平均参与人数（选填）', ph: '如 20', v: m.avgEventSize, type: 'numeric', max: 5 });
    else if (m.step === 3) body = CAPS.map(([k, t]) => `<div class="clubs-a-opt${m.caps[k] ? ' on' : ''}" data-ca="cap" data-k="${k}" role="checkbox" aria-checked="${!!m.caps[k]}"><b>${t}</b><span class="clubs-a-check">${m.caps[k] ? I('check', 14) : ''}</span></div>`).join('')
      + `<div class="clubs-a-count">已选 ${Object.values(m.caps).filter(Boolean).length} 项</div>`;
    else body = `<div class="clubs-a-opt${m.hasGuideCert ? ' on' : ''}" data-ca="cert-toggle" role="switch" aria-checked="${m.hasGuideCert}"><b>持导游 / 旅游资质</b><span class="toggle${m.hasGuideCert ? ' on' : ''}" aria-hidden="true"></span></div>
      <div class="field" style="margin-bottom:8px"><label>资质 / 案例图</label></div>${uploadGrid(m)}<div style="height:16px"></div>
      ${m.submitError ? A.inlineErr('提交没有完成', m.submitError, '重试', 'data-ca="next"') : ''}`;
    const can = applyCanNext(m);
    const last = m.step === 4;
    return `${A.progress(m.step)}${A.pageTitle(APPLY_TITLES[m.step - 1])}<div class="clubs-a-rise" style="min-height:420px">${body}</div>
      <div class="clubs-a-bottom"><button class="btn primary${m.submitting ? ' busy' : ''}" data-ca="next" aria-disabled="${!can || m.submitting}">${m.submitting ? '提交中…' : last ? '成为俱乐部主理人' : '下一步'}</button></div>`;
  }
  P.page({
    id: 'club-apply', title: '成为主理人', area: '俱乐部', route: '/pages/club/apply/index',
    states: ['normal', 'step1', 'step2', 'step3', 'step4', 'submitting', 'failed', 'success', 'status-unconfirmed', 'loading', 'error', 'signed-out', 'merchant', 'merchant-inactive'],
    refs: { step1: 'C38-club-apply-init', success: 'C39-club-apply-done' },
    nav: ({ state }) => ({ title: '', clear: state === 'normal', left: backBtn, right: [stepCount(/step|failed|submitting/.test(state) ? +(state.replace(/\D/g, '') || 4) : 0)] }),
    render: ({ state }) => {
      if (state === 'loading') return ui.skeleton('cards');
      if (state === 'error') return ui.error({ title: '主理人资格未确认', detail: '暂时无法确认当前账号的主理人资格，请重试', label: '重新检查' });
      if (state === 'status-unconfirmed') return `<div class="state-box"><span class="ico">${I('warn', 26)}</span><b>主理人状态未确认</b><button class="btn primary" data-state="success">重新确认</button></div>`;
      if (state === 'signed-out') return `<div class="state-box"><span class="ico">${I('person', 26)}</span><b>登录后申请成为主理人</b><button class="btn primary" data-push="login">登录</button></div>`;
      if (state === 'merchant') return `<div class="state-box"><span class="ico">${I('lock', 26)}</span><b>这个账号已经是商家</b><p>一个账号不能同时是商家和俱乐部主理人，切换到商家端继续经营</p><button class="btn primary" data-push="merchant-intro">切换到商家端</button><button class="btn secondary" data-back>返回</button></div>`;
      if (state === 'merchant-inactive') return `<div class="state-box"><span class="ico">${I('lock', 26)}</span><b>这个账号已经是商家</b><p>这个账号有商家入驻记录，一个账号不能同时是商家和俱乐部主理人</p><button class="btn primary" data-push="merchant-intro">查看商家入驻</button><button class="btn secondary" data-back>返回</button></div>`;
      return shell();
    },
    bind: (root, ctx) => {
      if (!root.querySelector('[data-host]')) { root.addEventListener('click', (e) => { if (e.target.closest('[data-ca="back"]')) P.nav.pop(); }); return; }
      const m = applyModel(ctx.state);
      const syncNav = () => { const s = root.querySelector('[data-stepcount]'); if (s) s.textContent = m.mode === 'form' ? m.step + ' / 4' : ''; root.querySelector('.nav').classList.toggle('clear', m.mode === 'intro'); };
      let draw;
      const redraw = () => { draw(); syncNav(); root.scrollTop = 0; };
      const go = (step) => { m.step = step; m.errors = {}; redraw(); };
      draw = A.mount(root, '[data-host]', m, (mm) => applyView(mm, ctx.state), {
        back: () => { if (m.mode === 'form' && m.step > 1) go(m.step - 1); else if (m.mode === 'form') { m.mode = 'intro'; redraw(); } else P.nav.pop(); },
        start: () => { m.mode = 'form'; redraw(); },
        exp: (el) => { m.experience = el.dataset.v; m.errors.experience = ''; draw(); },
        cap: (el) => { m.caps[el.dataset.k] = !m.caps[el.dataset.k]; draw(); },
        'cert-toggle': () => { m.hasGuideCert = !m.hasGuideCert; draw(); },
        'cert-add': () => {
          const pool = ['assets/fe-night.jpg', 'assets/city-camera.jpg', 'assets/treasure-hunter.jpg', 'assets/flavor-tour.jpg'];
          const c = { src: pool[m.certs.length % pool.length], up: true }; m.certs.push(c); draw();
          setTimeout(() => { c.up = false; if (m.certs.length === 3) c.fail = true; draw(); }, 900);
        },
        'cert-retry': (el) => { const c = m.certs[+el.dataset.i]; c.fail = false; c.up = true; draw(); setTimeout(() => { c.up = false; draw(); }, 800); },
        'cert-del': (el) => { m.certs.splice(+el.dataset.i, 1); draw(); },
        next: () => {
          if (m.submitting) return;
          if (!applyCanNext(m)) {
            if (m.step === 1) { m.errors.leaderName = m.leaderName.trim() ? '' : '请填写称呼'; m.errors.phone = m.phone.trim() ? '' : '请填写联系方式'; }
            if (m.step === 2) m.errors.experience = '请选择你带过多少场';
            draw(); return;
          }
          if (m.step < 4) return go(m.step + 1);
          if (m.certs.some((c) => c.up)) return;
          if (m.leaderName.trim() === '商家') { P.toast('商家账号不能申请主理人'); return; }
          m.submitting = true; m.submitError = ''; draw();
          setTimeout(() => {
            m.submitting = false;
            if (m.failOnce) { m.failOnce = false; m.submitError = '网络异常，请检查连接后重试'; draw(); return; }
            m.mode = 'done'; redraw(); P.toast('已成为俱乐部主理人');
          }, 1200);
        },
      }, (t) => {
        m[t.dataset.f] = t.value; m.errors[t.dataset.f] = ''; setErr(root, t.dataset.f, '');
        const b = root.querySelector('[data-ca="next"].btn'); if (b) b.setAttribute('aria-disabled', String(!applyCanNext(m)));
      });
      if (ctx.state === 'submitting') root.querySelector('[data-ca="next"].btn').click();
      syncNav();
    },
  });

  /* =============================== 创建俱乐部 =============================== */
  const TYPES = ['校园社团', '旅行组织', '兴趣社群', '商业活动组织方', '内容创作团队', '其他'];
  const DIRS = [['轻社交', 'coffee'], ['深度社交', 'voice'], ['RPG体验', 'game-handle'], ['城市定向', 'footprints'], ['解谜路线', 'dices'], ['沉浸式剧情', 'drama'], ['运动路线', 'sport'], ['艺术体验', 'platte'], ['美食体验', 'noodles'], ['主题聚会', 'music']];
  const CREATE_Q = ['选择你的俱乐部类型', '哪些最符合你的活动方向？', '完善俱乐部资料', '你的俱乐部在哪座城市？'];
  const TAKEN = ['外滩夜行俱乐部', '苏州河摄影社'];
  function createModel(state) {
    const m = { mode: 'intro', step: 1, clubType: '', prefs: [], name: '', description: '', cover: '', logo: '', city: '', keywords: '', style: '', nameError: '', typeError: '', cityError: '', submitError: '', nameTaken: false, review: state === 'review' };
    const s = { step1: 1, step2: 2, step3: 3, step4: 4, 'name-taken': 4 }[state];
    if (s) { m.mode = 'form'; m.step = s; }
    if (s > 1) Object.assign(m, { clubType: '兴趣社群', prefs: ['城市定向', '解谜路线'] });
    if (s > 2) Object.assign(m, { name: state === 'name-taken' ? '外滩夜行俱乐部' : '北外滩夜走团', description: '周末夜里一起走一条新路线', cover: 'assets/fe-night.jpg', logo: 'assets/city-camera.jpg' });
    if (state === 'name-taken') Object.assign(m, { city: '上海', failTaken: true });
    if (state === 'submit-failed') { m.mode = 'form'; m.step = 4; Object.assign(m, { clubType: '兴趣社群', prefs: ['城市定向', '解谜路线'], name: '北外滩夜走团', description: '周末夜里一起走一条新路线', cover: 'assets/fe-night.jpg', logo: 'assets/city-camera.jpg', city: '上海', submitError: '创建没有完成，请稍后重试' }); }
    if (state === 'success' || state === 'review') { m.mode = 'done'; Object.assign(m, { name: '北外滩夜走团', city: '上海' }); }
    return m;
  }
  const createCan = (m) => m.step === 1 ? !!m.clubType : m.step === 2 ? true : m.step === 3 ? !!(m.name.trim() && !m.nameError) : !!m.city.trim();
  const dirty = (m) => !!(m.clubType || m.name || m.logo || m.cover || m.description || m.city || m.keywords || m.style || m.prefs.length);
  function createView(m) {
    if (m.mode === 'intro') return `<div style="position:relative;height:470px;margin-top:-106px;border-radius:0 0 28px 28px;overflow:hidden"><div class="clubs-a-introhero" style="background-image:url(assets/club_apply_hero.jpg)"></div></div><div class="pad clubs-a-rise" style="margin-top:28px"><p class="muted" style="margin:0 0 6px">召集同好，带大家去走城市主题</p><h1 style="font:800 28px var(--sysd);margin:0 0 22px">建一个俱乐部</h1><button class="btn primary" data-ca="start">开始创建</button></div>`;
    if (m.mode === 'done') return `<div class="state-box clubs-a-rise" style="margin-top:120px"><span class="ico" style="background:rgba(48,209,88,.16);color:var(--green)">${I('check', 28)}</span><b>${m.review ? '已重新提交，等待审核' : '俱乐部已创建'}</b><p>${esc(m.name)} · ${esc(m.city)}</p><button class="btn primary" ${at({ push: 'club-detail', params: { id: 'c1' }, pstate: 'owner' })}>进入俱乐部管理</button></div>`;
    let body = '';
    if (m.step === 1) body = TYPES.map((t) => `<div class="clubs-a-opt${m.clubType === t ? ' on' : ''}" data-ca="type" data-v="${t}" role="radio" aria-checked="${m.clubType === t}"><b>${t}</b><span class="clubs-a-radio"></span></div>`).join('') + `<div style="margin:0 16px">${A.fieldErr(m.typeError)}</div>`;
    else if (m.step === 2) body = `<div class="clubs-a-chips">${DIRS.map(([t, ic]) => `<button class="${m.prefs.includes(t) ? 'on' : ''}" data-ca="dir" data-v="${t}" role="checkbox" aria-checked="${m.prefs.includes(t)}"><img src="${A.img('tags/' + ic + '.svg')}" alt="">${t}</button>`).join('')}</div><div class="clubs-a-count" aria-live="polite">已选 ${m.prefs.length} / 3</div>`;
    else if (m.step === 3) body = `<div class="clubs-a-imgs"><button class="cv${m.cover ? ' has' : ''}" data-ca="pick" data-k="cover" style="${m.cover ? `background-image:url(${m.cover})` : ''}" aria-label="选择俱乐部封面">${I('plus', 20)}封面 · 16:9 横图</button><button class="lg${m.logo ? ' has' : ''}" data-ca="pick" data-k="logo" style="${m.logo ? `background-image:url(${m.logo})` : ''}" aria-label="选择俱乐部Logo">${I('plus', 18)}Logo 1:1</button></div>`
      + fieldBox({ f: 'name', label: '俱乐部名称', req: true, ph: '给你的俱乐部起个名字', v: m.name, err: m.nameError })
      + fieldBox({ f: 'description', label: '一句话介绍（选填）', ph: '用一句话说清你的俱乐部是做什么的', v: m.description, area: true, max: 200 });
    else body = fieldBox({ f: 'city', label: '城市', req: true, ph: '如 上海', v: m.city, err: m.cityError, max: 20 })
      + `<div class="chips" style="margin:-4px 0 12px">${['上海', '北京', '杭州', '苏州', '成都'].map((c) => `<button data-ca="city" data-v="${c}">${c}</button>`).join('')}</div>`
      + fieldBox({ f: 'keywords', label: '核心关键词（选填）', ph: '逗号分隔，如 徒步，摄影', v: m.keywords, max: 60 })
      + fieldBox({ f: 'style', label: '风格/调性（选填）', ph: '如 沉浸剧情', v: m.style });
    return `${A.progress(m.step)}<div class="lt clubs-a-rise" style="font-size:28px;margin-bottom:18px">${CREATE_Q[m.step - 1]}</div>
      ${m.submitError ? A.inlineErr('创建没有完成', m.submitError, m.nameTaken ? '去改名称' : '重试', 'data-ca="retry"') : ''}
      <div class="clubs-a-rise" style="min-height:440px">${body}</div>
      <div class="clubs-a-bottom"><button class="btn primary${m.submitting ? ' busy' : ''}" data-ca="next" aria-disabled="${!createCan(m)}">${m.submitting ? '' : m.step < 4 ? '下一步' : '创建俱乐部'}</button></div>`;
  }
  P.page({
    id: 'club-create', title: '创建俱乐部', area: '俱乐部', route: '/pages/club/create/index',
    states: ['normal', 'step1', 'step2', 'step3', 'step4', 'name-taken', 'submit-failed', 'success', 'review', 'loading', 'error', 'redirecting', 'signed-out', 'no-permission', 'limit'],
    refs: { normal: 'C40-club-create-s1', step1: 'C40-club-create-s1', step2: 'C41-club-create-s2' },
    nav: ({ state }) => ({ title: '', left: backBtn, right: [stepCount(/^step/.test(state) ? +state.slice(4) : state === 'name-taken' ? 4 : 0)] }),
    render: ({ state }) => {
      if (state === 'loading') return `<div class="state-box"><span class="btn busy" style="background:none;color:var(--ink)"></span><b>正在确认创建资格</b></div>`;
      if (state === 'error') return `<div class="state-box"><span class="ico">${I('warn', 26)}</span><b>创建资格未确认</b><p>暂时无法确认主理人资格，请重新检查</p><button class="btn primary" data-busy data-busy-then='{"state":"normal"}'>重新检查</button><button class="btn secondary" data-back>返回上一页</button></div>`;
      if (state === 'redirecting') return `<div class="state-box" role="status"><span class="btn busy" style="background:none;color:var(--ink)"></span><b>正在前往主理人申请</b><p>即将打开申请页</p></div>`;
      if (state === 'signed-out') return `<div class="state-box"><span class="ico">${I('person', 26)}</span><b>登录后创建俱乐部</b><button class="btn primary" data-push="login">登录</button></div>`;
      if (state === 'no-permission') return `<div class="state-box"><span class="ico">${I('lock', 26)}</span><b>请先成为俱乐部主理人</b><p>申请通过后即可创建与管理俱乐部</p><button class="btn primary" data-push="club-apply">前往申请</button><button class="btn secondary" data-back>返回上一页</button></div>`;
      if (state === 'limit') return `<div class="state-box"><span class="ico">${I('tray', 26)}</span><b>已达创建上限</b><p>每位主理人最多创建 2 个俱乐部</p><button class="btn primary" ${at({ push: 'club-detail', pstate: 'owner' })}>管理我的俱乐部</button><button class="btn secondary" data-back>返回上一页</button></div>`;
      return shell();
    },
    bind: (root, ctx) => {
      if (ctx.state === 'redirecting') setTimeout(() => { if (root.isConnected) P.nav.push('club-apply'); }, 900);
      if (!root.querySelector('[data-host]')) { root.addEventListener('click', (e) => { if (e.target.closest('[data-ca="back"]')) P.nav.pop(); }); return; }
      const m = createModel(ctx.state);
      const syncNav = () => { const s = root.querySelector('[data-stepcount]'); if (s) s.textContent = m.mode === 'form' ? m.step + ' / 4' : ''; };
      let draw;
      const redraw = () => { draw(); syncNav(); root.scrollTop = 0; };
      const checkName = () => { const n = m.name.trim(); m.nameError = TAKEN.includes(n) ? '俱乐部名称已被使用，请换一个' : ''; setErr(root, 'name', m.nameError); };
      const submit = () => {
        m.submitting = true; m.submitError = ''; draw();
        setTimeout(() => {
          m.submitting = false;
          if (TAKEN.includes(m.name.trim())) { m.submitError = '俱乐部名称已被使用，请换一个'; m.nameTaken = true; draw(); return; }
          m.mode = 'done'; redraw();
        }, 1100);
      };
      draw = A.mount(root, '[data-host]', m, createView, {
        back: () => {
          if (m.mode === 'form' && m.step > 1) { m.step--; return redraw(); }
          if (m.mode !== 'done' && dirty(m)) return A.confirm({ title: '放弃创建俱乐部？', msg: '已填写的信息和上传的图片不会保留。', ok: '放弃', cancel: '继续填写', danger: true }, () => P.nav.pop());
          P.nav.pop();
        },
        start: () => { m.mode = 'form'; redraw(); },
        type: (el) => { m.clubType = m.clubType === el.dataset.v ? '' : el.dataset.v; m.typeError = ''; draw(); },
        dir: (el) => {
          const v = el.dataset.v; const i = m.prefs.indexOf(v);
          if (i >= 0) m.prefs.splice(i, 1);
          else if (m.prefs.length >= 3) { P.toast('最多选 3 个'); el.classList.remove('shake'); void el.offsetWidth; el.classList.add('shake'); return; } else m.prefs.push(v);
          draw();
        },
        pick: (el) => A.openSheet(`<h4>${el.dataset.k === 'cover' ? '选择封面' : '选择 Logo'}</h4><div class="hscroll" style="padding-bottom:12px">${['fe-night', 'city-camera', 'shanghai-slice', 'treasure-hunter', 'flavor-tour'].map((n) => `<button data-cas="img" data-src="assets/${n}.jpg" style="width:${el.dataset.k === 'cover' ? 150 : 90}px;height:90px;border-radius:12px;border:0;background:url(assets/${n}.jpg) center/cover;cursor:pointer" aria-label="${n}"></button>`).join('')}</div><div class="pad gap8"><button class="btn secondary" data-cas="img" data-src="assets/home-bg.jpg">${I('camera', 18)}拍摄</button></div>`, {
          img: (b) => { m[el.dataset.k] = b.dataset.src; P.closeOverlays(); draw(); },
        }),
        city: (el) => { m.city = el.dataset.v; m.cityError = ''; draw(); },
        retry: () => { if (m.nameTaken) { m.step = 3; m.submitError = ''; m.nameTaken = false; checkName(); return redraw(); } submit(); },
        next: () => {
          if (m.submitting) return;
          if (m.step === 3) checkName();
          if (!createCan(m)) {
            if (m.step === 1) m.typeError = '请选择俱乐部类型';
            if (m.step === 3 && !m.name.trim()) m.nameError = '请给俱乐部起个名字';
            if (m.step === 4) m.cityError = '请填写所在城市';
            draw(); return;
          }
          if (m.step < 4) { m.step++; return redraw(); }
          submit();
        },
      }, (t) => {
        const f = t.dataset.f; m[f] = t.value;
        if (f === 'name') { m.nameError = ''; setErr(root, 'name', ''); if (m.nameTaken) { m.nameTaken = false; } }
        if (f === 'city') { m.cityError = ''; setErr(root, 'city', ''); }
        const c = root.querySelector(`[data-cnt="${f}"]`); if (c) c.textContent = t.value.length + '/' + (f === 'description' ? '200' : '60');
        const b = root.querySelector('[data-ca="next"].btn'); if (b) b.setAttribute('aria-disabled', String(!createCan(m)));
      });
      root.addEventListener('focusout', (e) => { if (e.target.matches && e.target.matches('[data-f="name"]')) { checkName(); const b = root.querySelector('[data-ca="next"].btn'); if (b) b.setAttribute('aria-disabled', String(!createCan(m))); } });
      syncNav();
    },
  });

  /* =============================== 编辑资料 =============================== */
  const DISSOLVE_ITEMS = [['外滩夜行档案 · 12月12日场', '6 笔报名未结束 · ¥408.00', '去退款'], ['老码头咖啡 · 合作分润', '待商家确认 · ¥120.00', '去处理']];
  P.page({
    id: 'club-edit', title: '编辑资料', area: '俱乐部', route: '/pages/club/edit/index',
    states: ['normal', 'draft', 'save-failed', 'dissolve', 'loading', 'error', 'offline', 'no-permission', 'missing-param', 'gate-login', 'gate-deny'],
    
    nav: { title: '', left: backBtn },
    render: ({ state, params }) => {
      const cl = A.club(params);
      if (state === 'loading') return A.pageTitle('编辑资料') + `<div role="status" aria-label="正在读取俱乐部资料">${ui.skeleton('detail')}</div>`;
      if (state === 'missing-param') return ui.empty({ icon: 'warn', title: '链接已失效', action: { label: '返回', primary: false, on: { back: '' } } });
      if (state === 'gate-login') return `<div class="state-box"><span class="ico">${I('person', 26)}</span><b>登录后查看</b><p>请登录后查看俱乐部信息</p><button class="btn primary" data-push="login">登录</button></div>`;
      if (state === 'gate-deny') return `<div class="state-box"><span class="ico">${I('lock', 26)}</span><b>暂时不能查看</b><p>当前身份不能进入该俱乐部</p></div>`;
      if (state === 'no-permission') return A.pageTitle('编辑资料') + ui.noPermission({ title: '暂无编辑权限', detail: '只有该俱乐部主理人或管理员可以编辑资料，请返回俱乐部页', action: { label: '返回俱乐部', on: { back: '' } } });
      if (state === 'error') return A.pageTitle('编辑资料') + ui.error({ title: '编辑资料没能打开', detail: '资料加载失败，请重试', label: '重新加载' });
      if (state === 'offline') return A.pageTitle('编辑资料') + ui.error({ icon: 'wifioff', title: '网络连接失败', detail: '网络异常，请重试', label: '重新加载' });
      const g = (t) => `<div class="group-title">${t}</div>`;
      const row = (f, label, v, ph, req) => `<div class="cell" style="cursor:text"><div class="tx" style="flex:0 0 72px"><b>${label}${req ? '<span class="clubs-a-req">*</span>' : ''}</b></div><input data-f="${f}" value="${esc(v)}" placeholder="${esc(ph)}" aria-label="${label}" style="flex:1;background:none;border:0;color:var(--ink);font:15px var(--sys);outline:none;text-align:right;min-width:0"></div>`;
      return `${A.pageTitle('编辑资料')}
        ${state === 'draft' ? `<div class="banner info" data-draft>${I('info', 16)}<span style="flex:1">本机有一份未保存的草稿（12月10日 22:41）</span></div><div class="row pad" data-draft style="gap:8px;margin:-4px 0 10px"><button class="btn secondary small" data-ca="draft-restore">恢复草稿</button><button class="btn secondary small" data-ca="draft-drop">放弃本机草稿，读取当前资料</button></div>` : ''}
        ${g('俱乐部形象')}<div class="clubs-a-imgs" style="margin-top:0"><button class="lg has" data-ca="pick" data-k="logo" style="background-image:url(${cl.logo || A.img('d_logo.png')})" aria-label="更换俱乐部头像"></button><button class="cv has" data-ca="pick" data-k="cover" style="background-image:url(${cl.cover || A.img('club_cover_default.jpg')})" aria-label="更换俱乐部封面"></button></div>
        <div class="row" style="margin:-8px 16px 0;gap:10px;color:var(--ink3);font-size:12px"><span style="width:${A.px(260)}px;text-align:center">头像</span><span style="flex:1;text-align:center">封面</span></div>
        ${g('基础信息')}<div class="group">${row('name', '名称', cl.name, '俱乐部名称', true)}${row('city', '城市', cl.city, '所在城市', true)}${row('keywords', '关键词', '城市探索、解谜', '如：城市探索、解谜（选填）')}${row('style', '风格', '轻松', '如：轻松、沉浸、硬核（选填）')}</div>
        <div data-ferr="name" style="margin:0 20px"></div>
        <div class="field" style="margin-top:12px"><label>俱乐部介绍</label><textarea data-f="intro" maxlength="200" placeholder="简单介绍你的俱乐部，以及你希望创造怎样的活动体验。" aria-label="俱乐部介绍，最多 200 字">${esc(cl.intro)}</textarea><div class="hint"><span></span><span data-cnt="intro">${cl.intro.length}/200</span></div></div>
        ${g('定位')}<div class="group"><div class="cell" data-ca="type"><div class="tx"><b>俱乐部类型</b></div><span class="val" data-v="type">${esc(cl.type)}</span>${I('chev', 14).replace('<svg', '<svg class="chev"')}</div><div class="cell" data-ca="prefs"><div class="tx"><b>活动倾向</b></div><span class="val" data-v="prefs">城市定向、解谜路线</span>${I('chev', 14).replace('<svg', '<svg class="chev"')}</div></div>
        ${g('会员经营配置')}<div class="group"><div class="cell" style="cursor:default"><div class="tx"><b>当前：公开加入 · 成员保留 4 个名额</b><span>仅主理人可设置</span></div></div>${ui.cell({ title: '成员优先报名', toggle: true })}${ui.cell({ title: '入会需要审批', toggle: cl.joinPolicy === 1 })}
          <div class="cell" style="cursor:default"><div class="tx"><b>成员保留名额</b></div><span class="val" data-quota>4 个</span><div class="stepper" style="margin-left:8px"><button data-ca="quota" data-d="-1" aria-label="减少">−</button><button data-ca="quota" data-d="1" aria-label="增加">+</button></div></div></div>
        <div class="group-foot">只有主理人能改经营配置</div>
        ${g('危险操作')}<div class="group"><div class="cell destructive" data-ca="dissolve"><div class="tx"><b>解散俱乐部</b><span>成员将失去俱乐部与群聊入口，已报名不会自动退款。</span></div></div></div>
        <div style="height:24px"></div>
        <div data-saveerr>${state === 'save-failed' ? A.inlineErr('保存失败', '网络异常，请重试', '重新保存', 'data-ca="save"') + '<div class="pad" style="margin-top:8px"><button class="btn secondary" data-ca="save-stay">继续编辑</button></div>' : ''}</div>
        <div class="clubs-a-bottom"><button class="btn primary" data-ca="save" aria-disabled="${state === 'save-failed' ? 'false' : 'true'}">保存修改</button></div>`;
    },
    bind: (root, ctx) => {
      if (ctx.state === 'gate-deny') setTimeout(() => { if (root.isConnected) P.nav.pop(); }, 2000);
      const st = { dirty: ctx.state === 'save-failed', quota: 4, failOnce: ctx.state === 'save-failed' };
      const cl = A.club(ctx.params);
      const mark = () => { st.dirty = true; const b = root.querySelector('[data-ca="save"].btn'); if (b) b.setAttribute('aria-disabled', 'false'); };
      root.querySelectorAll('.toggle').forEach((t) => t.addEventListener('click', mark));
      const dissolveSheet = () => A.openSheet(`<h4>解散前待处理</h4><div class="small muted" style="margin:-6px 20px 12px;text-align:center">这些资金事实即使原合作或主题已隐藏也会保留。逐笔处理、系统确认终态后才能解散。</div>
        <div class="group">${DISSOLVE_ITEMS.map(([t, s, a], i) => `<div class="cell" data-row="${i}"><div class="tx"><b>${t}</b><span data-s>${s}</span></div><button class="clubs-a-mini pri" data-cas="handle" data-i="${i}" aria-label="${a}：${t}">${a}</button></div>`).join('')}</div>
        <div class="pad gap8" style="margin-top:14px"><button class="btn danger" data-cas="dissolve" aria-disabled="true" style="opacity:.4">解散俱乐部</button><button class="btn secondary" data-cas="transfer">改为转让主理人</button></div>`, {
        handle: (b) => A.busy(b, 800, () => { b.outerHTML = `<span class="chip green">${I('check', 11)}已处理</span>`; const left = document.querySelectorAll('#sheet [data-cas="handle"]').length; const d = document.querySelector('#sheet [data-cas="dissolve"]'); if (!left && d) { d.style.opacity = 1; d.setAttribute('aria-disabled', 'false'); } }),
        dissolve: (b) => {
          if (b.getAttribute('aria-disabled') === 'true') {
            P.openDialog({ title: '暂时不能解散', msg: '解散条件未通过', ok: '返回检查', cancel: false, icon: 'warn' });
            return;
          }
          A.busy(b, 1000, () => {
            P.closeOverlays();
            P.toast('俱乐部已解散');
            P.openDialog({ title: '俱乐部已解散', msg: '成员已收到通知。未结事项仍需在合作中心逐笔处理。', ok: '完成', cancel: false, icon: 'ok', then: { tab: 'clubs' } });
          });
        },
        transfer: () => { P.closeOverlays(); P.nav.push('club-governance', { clubId: cl.id, tab: 'transfer' }); },
      }, true);
      A.mount(root, null, {}, () => '', {
        back: () => { if (st.dirty) return A.confirm({ title: '放弃本轮修改', ok: '确认放弃', cancel: '继续编辑', danger: true }, () => P.nav.pop()); P.nav.pop(); },
        'draft-restore': () => { root.querySelectorAll('[data-draft]').forEach((d) => d.remove()); const n = root.querySelector('[data-f="name"]'); n.value = '外滩夜行俱乐部 · 冬季'; mark(); P.toast('已恢复草稿'); },
        'draft-drop': () => { root.querySelectorAll('[data-draft]').forEach((d) => d.remove()); P.toast('已读取当前资料'); },
        'save-stay': () => { const e = root.querySelector('[data-saveerr]'); if (e) e.innerHTML = ''; },
        pick: (el) => A.openSheet(`<h4>${el.dataset.k === 'cover' ? '更换封面' : '更换头像'}</h4><div class="hscroll" style="padding-bottom:12px">${['fe-night', 'city-camera', 'shanghai-slice', 'treasure-hunter', 'flavor-tour'].map((n) => `<button data-cas="img" data-src="assets/${n}.jpg" style="width:110px;height:90px;border-radius:12px;border:0;background:url(assets/${n}.jpg) center/cover;cursor:pointer" aria-label="${n}"></button>`).join('')}</div>`, {
          img: (b) => { el.style.backgroundImage = `url(${b.dataset.src})`; P.closeOverlays(); mark(); },
        }),
        type: () => A.openSheet(`<h4>俱乐部类型</h4><div class="group">${TYPES.map((t) => `<div class="cell" data-cas="pick" data-v="${t}" aria-label="俱乐部类型：${t}"><div class="tx"><b>${t}</b></div>${root.querySelector('[data-v="type"]').textContent === t ? I('check', 18) : ''}</div>`).join('')}</div><div style="height:12px"></div>`, {
          pick: (b) => { root.querySelector('[data-v="type"]').textContent = b.dataset.v; P.closeOverlays(); mark(); },
        }),
        prefs: () => {
          const sel = root.querySelector('[data-v="prefs"]').textContent.split('、').filter((x) => x && x !== '未选择');
          A.openSheet(`<h4>活动倾向</h4><div class="clubs-a-chips">${DIRS.map(([t, ic]) => `<button class="${sel.includes(t) ? 'on' : ''}" data-cas="t" data-v="${t}"><img src="${A.img('tags/' + ic + '.svg')}" alt="">${t}</button>`).join('')}</div><div class="clubs-a-count" data-pc>已选 ${sel.length} 个</div><div class="pad"><button class="btn primary" data-cas="apply">应用</button></div>`, {
            t: (b) => { const v = b.dataset.v; const i = sel.indexOf(v); if (i >= 0) sel.splice(i, 1); else if (sel.length >= 3) { P.toast('最多选 3 个'); return; } else sel.push(v); b.classList.toggle('on', sel.includes(v)); document.querySelector('[data-pc]').textContent = '已选 ' + sel.length + ' 个'; },
            apply: () => { root.querySelector('[data-v="prefs"]').textContent = sel.join('、') || '未选择'; P.closeOverlays(); mark(); },
          });
        },
        quota: (el) => { st.quota = Math.max(0, Math.min(20, st.quota + +el.dataset.d)); root.querySelector('[data-quota]').textContent = st.quota + ' 个'; mark(); },
        dissolve: () => A.confirm({ title: '解散「' + cl.name + '」？', msg: '成员将失去俱乐部与群聊入口，已报名不会自动退款。解散前需要先处理完所有资金。', ok: '检查解散条件', danger: true }, () => setTimeout(dissolveSheet, 320)),
        save: (el) => {
          if (el.closest('.clubs-a-ierr')) el = root.querySelector('[data-ca="save"].btn');
          if (!st.dirty) { P.toast('还没有修改'); return; }
          const n = root.querySelector('[data-f="name"]').value.trim(); const c = root.querySelector('[data-f="city"]').value.trim();
          if (!n || !c) { root.querySelector('[data-ferr="name"]').innerHTML = A.fieldErr(!n ? '请填写俱乐部名称' : '请填写所在城市'); return; }
          A.busy(el, 900, () => {
            if (st.failOnce) { st.failOnce = false; root.querySelector('[data-saveerr]').innerHTML = A.inlineErr('保存失败', '网络异常，修改仍保留在本页，请重试', '重试', 'data-ca="save"'); return; }
            root.querySelector('[data-saveerr]').innerHTML = ''; st.dirty = false; el.setAttribute('aria-disabled', 'true'); P.toast('已保存');
          });
        },
      }, (t) => { mark(); if (t.dataset.f === 'name') root.querySelector('[data-ferr="name"]').innerHTML = ''; const c = root.querySelector(`[data-cnt="${t.dataset.f}"]`); if (c) c.textContent = t.value.length + '/200'; });
      if (ctx.state === 'dissolve') setTimeout(dissolveSheet, 400);
    },
  });
})(window.Proto);
