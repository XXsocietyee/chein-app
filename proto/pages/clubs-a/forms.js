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
  const ap = (r) => Math.round(r * 402 / 750);
  if (typeof document !== 'undefined' && !document.getElementById('cap-css')) {
    const st = document.createElement('style');
    st.id = 'cap-css';
    st.textContent = `
.screen[data-page="club-apply"]{background:#000;color:#F8F8F8}
.screen[data-page="club-apply"]>.amb{display:none}
.phone:has(#stack>.screen:last-child[data-page="club-apply"]) .status{color:#F8F8F8}
.screen[data-page="club-apply"]>.nav{color:#F8F8F8;background:#000}
.screen[data-page="club-apply"]>.nav.clear{background:transparent}
.screen[data-page="club-apply"]>.nav .glass-btn{color:#F8F8F8!important;background:transparent!important;border:0!important;box-shadow:none!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important}
.screen[data-page="club-apply"]>.nav::before,.screen[data-page="club-apply"].scrolled>.nav::before{background:#000!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important;-webkit-mask-image:none!important;mask-image:none!important}
.screen[data-page="club-apply"].scrolled>.nav::after{display:none!important}
.screen[data-page="club-apply"] .cap-stepc{font-size:${ap(24)}px;color:#A8A8A8;font-variant-numeric:tabular-nums;padding-right:6px}
.screen[data-page="club-apply"] .cap-intro{position:relative;min-height:620px;display:flex;flex-direction:column;justify-content:space-between;padding:${ap(48)}px ${ap(32)}px ${ap(48)}px;box-sizing:border-box;overflow:hidden}
.screen[data-page="club-apply"] .cap-hero{position:absolute;left:0;right:0;top:${ap(204)}px;bottom:${ap(168)}px;background:#000 center/cover no-repeat;z-index:0}
.screen[data-page="club-apply"] .cap-hero::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,#000 0%,rgba(11,11,13,0) 14%,rgba(11,11,13,0) 84%,#000 100%)}
.screen[data-page="club-apply"] .cap-intro h1{position:relative;z-index:2;margin:${ap(16)}px 0 0;font:800 ${ap(58)}px/1.22 -apple-system,BlinkMacSystemFont,sans-serif;white-space:pre-line}
.screen[data-page="club-apply"] .cap-cta{position:relative;z-index:2}
.screen[data-page="club-apply"] .cap-prog{display:flex;align-items:center;height:${ap(44)}px;gap:${ap(8)}px;padding:0 ${ap(32)}px}
.screen[data-page="club-apply"] .cap-prog i{flex:1;height:${ap(6)}px;border-radius:999px;background:rgba(255,255,255,.08)}
.screen[data-page="club-apply"] .cap-prog i.on{background:#F8F8F8}
.screen[data-page="club-apply"] .cap-title{margin:${ap(48)}px ${ap(32)}px ${ap(16)}px;padding:0;font:800 ${ap(58)}px/1.22 -apple-system,BlinkMacSystemFont,sans-serif}
.screen[data-page="club-apply"] .cap-step{padding:${ap(16)}px ${ap(32)}px 0}
.screen[data-page="club-apply"] .cap-field{padding-top:${ap(48)}px}
.screen[data-page="club-apply"] .cap-field.mt{padding-top:${ap(64)}px}
.screen[data-page="club-apply"] .cap-lab{display:block;font-size:${ap(24)}px;color:#A8A8A8}
.screen[data-page="club-apply"] .cap-lab .req{color:#E5484D;margin-left:${ap(4)}px}
.screen[data-page="club-apply"] .cap-box{margin-top:${ap(20)}px;min-height:${ap(100)}px;display:flex;align-items:center;padding:0 ${ap(28)}px;box-sizing:border-box;background:#1C1C1E;border-radius:${ap(24)}px}
.screen[data-page="club-apply"] .cap-box.on{background:#3B3B3D}
.screen[data-page="club-apply"] .cap-box input{flex:1;width:100%;border:0;background:transparent;color:#F8F8F8;font:${ap(28)}px/1.4 -apple-system,BlinkMacSystemFont,sans-serif;outline:none}
.screen[data-page="club-apply"] .cap-box input::placeholder{color:#A8A8A8}
.screen[data-page="club-apply"] .cap-ferr{margin-top:${ap(8)}px;color:#E5484D;font-size:${ap(22)}px}
.screen[data-page="club-apply"] .cap-opt,.screen[data-page="club-apply"] .cap-row{display:flex;align-items:center;justify-content:space-between;box-sizing:border-box;margin-top:${ap(24)}px;padding:0 ${ap(32)}px;background:#1C1C1E;border-radius:${ap(32)}px;cursor:pointer}
.screen[data-page="club-apply"] .cap-opt:first-child,.screen[data-page="club-apply"] .cap-row:first-child{margin-top:0}
.screen[data-page="club-apply"] .cap-opt{min-height:${ap(96)}px;border:${Math.max(1, ap(3))}px solid transparent}
.screen[data-page="club-apply"] .cap-opt.on{border-color:#F8F8F8}
.screen[data-page="club-apply"] .cap-opt b{font-size:${ap(28)}px;font-weight:400}
.screen[data-page="club-apply"] .cap-opt.on b{font-weight:600}
.screen[data-page="club-apply"] .cap-radio{width:${ap(36)}px;height:${ap(36)}px;border-radius:50%;box-sizing:border-box;border:${Math.max(1, ap(3))}px solid rgba(255,255,255,.08)}
.screen[data-page="club-apply"] .cap-opt.on .cap-radio{background:#F8F8F8;border-color:#F8F8F8}
.screen[data-page="club-apply"] .cap-row{min-height:${ap(126)}px;border:${Math.max(1, ap(2))}px solid transparent}
.screen[data-page="club-apply"] .cap-row.on{background:#3B3B3D;border-color:rgba(255,255,255,.08)}
.screen[data-page="club-apply"] .cap-row b{font-size:${ap(28)}px;font-weight:400}
.screen[data-page="club-apply"] .cap-tick{width:${ap(48)}px;height:${ap(48)}px;border-radius:${ap(16)}px;box-sizing:border-box;border:${Math.max(1, ap(3))}px solid rgba(255,255,255,.08);position:relative}
.screen[data-page="club-apply"] .cap-row.on .cap-tick{background:#F8F8F8;border-color:#F8F8F8}
.screen[data-page="club-apply"] .cap-row.on .cap-tick::after{content:"";position:absolute;left:${ap(15)}px;top:${ap(8)}px;width:${ap(12)}px;height:${ap(22)}px;box-sizing:border-box;border:${Math.max(2, ap(4))}px solid #000;border-top:0;border-left:0;transform:rotate(45deg)}
.screen[data-page="club-apply"] .cap-sw{position:relative;width:${ap(102)}px;height:${ap(62)}px;border-radius:999px;background:rgba(255,255,255,.08);flex:none}
.screen[data-page="club-apply"] .cap-row.on .cap-sw{background:#0E9E73}
.screen[data-page="club-apply"] .cap-sw i{position:absolute;top:${ap(4)}px;left:${ap(4)}px;width:${ap(54)}px;height:${ap(54)}px;border-radius:50%;background:#F8F8F8}
.screen[data-page="club-apply"] .cap-row.on .cap-sw i{transform:translateX(${ap(40)}px)}
.screen[data-page="club-apply"] .cap-hint{padding-top:${ap(48)}px;font-size:${ap(24)}px;color:#A8A8A8;line-height:1.6}
.screen[data-page="club-apply"] .cap-up{display:flex;flex-wrap:wrap;gap:${ap(16)}px;margin-top:${ap(20)}px}
.screen[data-page="club-apply"] .cap-up .pic{position:relative;width:${ap(160)}px;height:${ap(160)}px;border-radius:${ap(16)}px;background:#141416 center/cover}
.screen[data-page="club-apply"] .cap-up .add{width:${ap(160)}px;height:${ap(160)}px;box-sizing:border-box;border:${Math.max(1, ap(2))}px dashed rgba(255,255,255,.16);border-radius:${ap(16)}px;background:#141416;color:#A8A8A8;display:flex;align-items:center;justify-content:center}
.screen[data-page="club-apply"] .cap-up .x{position:absolute;top:-6px;right:-6px;width:22px;height:22px;border:0;border-radius:999px;background:rgba(0,0,0,.55);color:#fff;display:flex;align-items:center;justify-content:center;padding:0}
.screen[data-page="club-apply"] .cap-alert{display:flex;flex-wrap:wrap;align-items:center;gap:${ap(24)}px;min-height:${ap(88)}px;margin:${ap(32)}px 0;padding:${ap(16)}px ${ap(24)}px;border-radius:${ap(24)}px;background:rgba(76,134,255,.14);color:#F8F8F8}
.screen[data-page="club-apply"] .cap-alert.net{background:rgba(213,131,0,.18)}
.screen[data-page="club-apply"] .cap-alert b{display:block;font-size:${ap(28)}px;font-weight:600}
.screen[data-page="club-apply"] .cap-alert p{margin:${ap(8)}px 0 0;color:#C7C7C7;font-size:${ap(22)}px;line-height:1.6}
.screen[data-page="club-apply"] .cap-alert button{min-width:${ap(144)}px;height:${ap(88)}px;border:0;border-radius:999px;background:transparent;color:#F8F8F8;font:600 ${ap(24)}px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.screen[data-page="club-apply"] .cap-bottom{position:sticky;bottom:0;padding:${ap(16)}px ${ap(32)}px ${ap(24)+28}px;background:linear-gradient(180deg,transparent,#000 30%);z-index:15}
.screen[data-page="club-apply"] .cap-bottom .btn.primary{height:${ap(88)}px;border-radius:999px;font:700 ${ap(28)}px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.screen[data-page="club-apply"] .cap-bottom .btn.primary[aria-disabled="true"]{opacity:1!important;color:#9E9E9E!important;background:rgba(255,255,255,.04)!important}
.screen[data-page="club-apply"] .cap-card{margin:0 ${ap(32)}px;padding:${ap(32)}px;border-radius:${ap(32)}px;background:#0A0A0B}
.screen[data-page="club-apply"] .cap-badge{display:inline-flex;padding:${ap(10)}px ${ap(26)}px;border-radius:${ap(16)}px;background:rgba(34,197,94,.14);color:#22C55E;font:700 ${ap(28)}px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.screen[data-page="club-apply"] .cap-kv{display:flex;justify-content:space-between;padding:${ap(16)}px 0;border-top:1px solid rgba(255,255,255,.08);font-size:${ap(28)}px}
.screen[data-page="club-apply"] .cap-kv span{color:#A8A8A8}
.screen[data-page="club-apply"] .cap-kv b{font-weight:500}
.screen[data-page="club-apply"] .cap-gate{min-height:calc(100% - 140px);display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center;padding:24px ${ap(32)}px 40px}
.screen[data-page="club-apply"] .cap-gate b{font-size:${ap(36)}px;font-weight:600}
.screen[data-page="club-apply"] .cap-gate p{margin:${ap(16)}px 0 0;color:#C7C7C7;font-size:${ap(28)}px;line-height:1.6}
.screen[data-page="club-apply"] .cap-gate .btn{margin-top:${ap(24)}px;height:${ap(88)}px;padding:0 ${ap(48)}px;width:auto;border-radius:999px;font:600 ${ap(24)}px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.screen[data-page="club-apply"] .cap-gate .cap-sec{margin-top:${ap(16)}px;min-width:${ap(176)}px;height:${ap(88)}px;border:0;border-radius:999px;background:transparent;color:#C7C7C7;font:600 ${ap(24)}px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.screen[data-page="club-apply"] .cap-sk{padding:${ap(32)}px}
.screen[data-page="club-apply"] .cap-sk i{display:block;height:120px;margin-bottom:12px;border-radius:${ap(32)}px;background:#1C1C1E}
`;
    document.head.appendChild(st);
  }
  const APPLY_TITLES = ['先认识一下你', '你带过多少场？', '你能自己做哪些？', '有资质就传一份'];
  const EXP = ['没有经验', '1-5场', '5-20场', '20场以上'];
  const CAPS = [
    ['canDesignRoute', '能设计城市路线', '能设计城市路线'],
    ['canDesignTask', '能设计任务 · 解谜', '能设计任务或解谜'],
    ['canNpc', '能带 NPC · 角色', '能带NPC或角色'],
    ['canMerchantCoop', '能与商家联动', '能与商家联动'],
  ];
  function applyModel(state) {
    const m = { mode: 'intro', step: 1, leaderName: '', phone: '', identity: '', coFounders: '', experience: '', maxEventSize: '', avgEventSize: '', caps: {}, hasGuideCert: false, certs: [], errors: {}, submitError: '', submitKind: 'data', failOnce: state === 'failed' };
    const fill = () => Object.assign(m, { leaderName: '阿柚', phone: '138 0000 0000', identity: '户外领队', experience: '5-20场', caps: { canDesignRoute: true, canMerchantCoop: true }, certs: [{ src: 'assets/fe-night.jpg' }] });
    const s = { step1: 1, step2: 2, step3: 3, step4: 4, failed: 4, submitting: 4 }[state];
    if (s) { m.mode = 'form'; m.step = s; if (s > 1) fill(); }
    if (state === 'failed') { m.submitError = '网络异常，请检查连接后重试'; m.submitKind = 'network'; }
    if (state === 'success') { m.mode = 'done'; fill(); }
    return m;
  }
  function applyCanNext(m) {
    if (m.step === 1) return !!(m.leaderName.trim() && m.phone.trim());
    if (m.step === 2) return !!m.experience;
    if (m.step === 4) return !m.certs.some((c) => c.up || c.fail);
    return true;
  }
  function applyField(o) {
    const filled = !!(o.v && String(o.v).trim());
    return `<div class="cap-field${o.mt ? ' mt' : ''}" data-fbox="${o.f}"><span class="cap-lab">${esc(o.label)}${o.req ? '<i class="req" aria-hidden="true">*</i>' : ''}</span><div class="cap-box${filled ? ' on' : ''}"><input data-f="${o.f}" value="${esc(o.v || '')}" placeholder="${esc(o.ph)}"${o.type ? ` inputmode="${o.type}"` : ''} maxlength="${o.max || 40}" aria-label="${esc(o.aria || o.label)}${o.req ? '，必填' : ''}"${o.req ? ' aria-required="true"' : ''}></div><div class="cap-ferr" data-ferr="${o.f}">${esc(o.err || '')}</div></div>`;
  }
  function applyUpload(m) {
    return `<div class="cap-up">${m.certs.map((c, i) => `<div class="pic" style="background-image:url(${c.src})" role="img" aria-label="资质图 ${i + 1}">${c.up ? '<span class="btn busy" style="position:absolute;inset:0;background:rgba(0,0,0,.5);color:#fff"></span>' : ''}${c.fail ? `<button class="x" data-ca="cert-retry" data-i="${i}" style="position:static;width:auto;height:auto;background:transparent">上传失败 点此重试</button>` : ''}<button class="x" data-ca="cert-del" data-i="${i}" aria-label="删除">${I('xmark', 12)}</button></div>`).join('')}${m.certs.length < 9 ? `<button class="add" data-ca="cert-add" aria-label="添加资质图">${I('plus', 22)}</button>` : ''}</div>`;
  }
  function applyView(m) {
    if (m.mode === 'intro') return `<div class="cap-intro"><div class="cap-hero" style="background-image:url(assets/club_apply_hero.jpg)" aria-hidden="true"></div><h1>把你带的人，\n变成你的俱乐部</h1><div class="cap-cta"><button class="btn primary" data-ca="start">成为主理人</button></div></div>`;
    if (m.mode === 'done') {
      return `<h1 class="cap-title">成为主理人</h1><div class="cap-card"><span class="cap-badge">已生效</span>${m.leaderName ? `<div class="cap-kv"><span>主理人</span><b>${esc(m.leaderName)}</b></div>` : ''}<div class="cap-kv"><span>可建俱乐部</span><b>最多 2 个</b></div></div><div class="cap-bottom"><button class="btn primary" ${at({ push: 'club-create', pstate: 'normal' })}>创建我的俱乐部</button></div>`;
    }
    const e = m.errors;
    const prog = `<div class="cap-prog" role="status" aria-label="第${m.step}步，共4步，${APPLY_TITLES[m.step - 1]}">${[0, 1, 2, 3].map((i) => `<i class="${i < m.step ? 'on' : ''}"></i>`).join('')}</div>`;
    let body = '';
    if (m.step === 1) {
      body = applyField({ f: 'leaderName', label: '实名/昵称', req: true, ph: '你的称呼', v: m.leaderName, err: e.leaderName, aria: '实名或昵称' })
        + applyField({ f: 'phone', label: '联系方式', req: true, ph: '手机号或微信号', v: m.phone, err: e.phone })
        + applyField({ f: 'identity', label: '身份说明（选填）', ph: '如 高校社团负责人 / 户外领队', v: m.identity })
        + applyField({ f: 'coFounders', label: '联合创始人（选填）', ph: '多人用逗号分隔', v: m.coFounders })
        + '<div class="cap-hint">联系方式不对外展示</div>';
    } else if (m.step === 2) {
      body = EXP.map((x) => `<div class="cap-opt${m.experience === x ? ' on' : ''}" data-ca="exp" data-v="${x}" role="radio" aria-checked="${m.experience === x}" aria-label="${x}"><b>${x}</b><span class="cap-radio" aria-hidden="true"></span></div>`).join('')
        + `<div class="cap-ferr" data-ferr="experience">${esc(e.experience || '')}</div>`
        + applyField({ f: 'maxEventSize', label: '最大带队人数（选填）', ph: '如 50', v: m.maxEventSize, type: 'numeric', max: 5, mt: true })
        + applyField({ f: 'avgEventSize', label: '平均参与人数（选填）', ph: '如 20', v: m.avgEventSize, type: 'numeric', max: 5 });
    } else if (m.step === 3) {
      const n = Object.values(m.caps).filter(Boolean).length;
      body = CAPS.map(([k, t, aria]) => `<div class="cap-row${m.caps[k] ? ' on' : ''}" data-ca="cap" data-k="${k}" role="checkbox" aria-checked="${!!m.caps[k]}" aria-label="${aria}"><b>${t}</b><span class="cap-tick" aria-hidden="true"></span></div>`).join('')
        + `<div class="cap-hint">已选 ${n} 项</div>`;
    } else {
      body = `<div class="cap-row${m.hasGuideCert ? ' on' : ''}" data-ca="cert-toggle" role="switch" aria-checked="${m.hasGuideCert}" aria-label="持导游或旅游资质"><b>持导游 / 旅游资质</b><span class="cap-sw" aria-hidden="true"><i></i></span></div>`
        + `<div class="cap-field mt"><span class="cap-lab">资质 / 案例图</span>${applyUpload(m)}</div>`
        + (m.submitError ? `<div class="cap-alert ${m.submitKind === 'network' ? 'net' : ''}">${I(m.submitKind === 'network' ? 'warn' : 'info', 18)}<div><b>提交没有完成</b><p>${esc(m.submitError)}</p></div><button type="button" data-ca="next">重试</button></div>` : '');
    }
    const can = applyCanNext(m);
    const last = m.step === 4;
    return `${prog}<h1 class="cap-title">${APPLY_TITLES[m.step - 1]}</h1><div class="cap-step">${body}</div><div class="cap-bottom"><button class="btn primary${m.submitting ? ' busy' : ''}" data-ca="next" aria-disabled="${!can || !!m.submitting}">${last ? (m.submitting ? '提交中…' : '成为俱乐部主理人') : '下一步'}</button></div>`;
  }
  P.page({
    id: 'club-apply', title: '成为主理人', area: '俱乐部', route: '/pages/club/apply/index',
    large: false,
    states: ['normal', 'step1', 'step2', 'step3', 'step4', 'submitting', 'failed', 'success', 'done-loading', 'status-unconfirmed', 'loading', 'error', 'signed-out', 'merchant', 'merchant-inactive'],
    refs: { normal: 'C38-club-apply-init', success: 'C39-club-apply-done' },
    nav: ({ state }) => {
      const form = /^(step\d|submitting|failed)$/.test(state);
      const n = state === 'submitting' || state === 'failed' ? 4 : ((state.match(/^step(\d)/) || [])[1] || '');
      return { title: '', clear: state === 'normal', left: backBtn, right: form ? [`<span class="cap-stepc">${n} / 4</span>`] : [] };
    },
    render: ({ state }) => {
      if (state === 'loading') return '<div class="cap-sk" role="status"><i></i><i></i></div>';
      if (state === 'error') return '<div class="cap-gate"><b>主理人资格未确认</b><p>暂时无法确认当前账号的主理人资格，请重试</p><button class="btn primary" data-state="normal">重新检查</button></div>';
      if (state === 'signed-out') return '<div class="cap-gate"><b>登录后申请成为主理人</b><button class="btn primary" data-push="login">登录</button></div>';
      if (state === 'merchant') return '<div class="cap-gate"><b>这个账号已经是商家</b><p>一个账号不能同时是商家和俱乐部主理人，切换到商家端继续经营</p><button class="btn primary" data-push="merchant-intro">切换到商家端</button><button class="cap-sec" data-back>返回</button></div>';
      if (state === 'merchant-inactive') return '<div class="cap-gate"><b>这个账号已经是商家</b><p>这个账号有商家入驻记录，一个账号不能同时是商家和俱乐部主理人</p><button class="btn primary" data-push="merchant-intro">查看商家入驻</button><button class="cap-sec" data-back>返回</button></div>';
      if (state === 'done-loading') return '<h1 class="cap-title">成为主理人</h1><div class="cap-sk" role="status"><i></i></div>';
      if (state === 'status-unconfirmed') return '<h1 class="cap-title">成为主理人</h1><div class="cap-gate"><b>主理人状态未确认</b><button class="btn primary" data-state="success">重新确认</button></div>';
      return shell();
    },
    bind: (root, ctx) => {
      if (!root.querySelector('[data-host]')) { root.addEventListener('click', (e) => { if (e.target.closest('[data-ca="back"]')) P.nav.pop(); }); return; }
      const m = applyModel(ctx.state);
      const syncNav = () => {
        const s = root.querySelector('.cap-stepc');
        if (s) s.textContent = m.mode === 'form' ? m.step + ' / 4' : '';
        const nav = root.querySelector('.nav');
        if (nav) nav.classList.toggle('clear', m.mode === 'intro');
      };
      let draw;
      const redraw = () => { draw(); syncNav(); root.scrollTop = 0; };
      const go = (step) => { m.step = step; m.errors = {}; redraw(); };
      const setFerr = (f, msg) => { const e = root.querySelector(`[data-ferr="${f}"]`); if (e) e.textContent = msg || ''; };
      draw = A.mount(root, '[data-host]', m, () => applyView(m), {
        back: () => { if (m.submitting) return; if (m.mode === 'done') P.nav.pop(); else if (m.mode === 'form' && m.step > 1) go(m.step - 1); else if (m.mode === 'form') { m.mode = 'intro'; redraw(); } else P.nav.pop(); },
        start: () => { m.mode = 'form'; m.step = 1; redraw(); },
        exp: (el) => { m.experience = el.dataset.v; m.errors.experience = ''; draw(); },
        cap: (el) => { m.caps[el.dataset.k] = !m.caps[el.dataset.k]; draw(); },
        'cert-toggle': () => { m.hasGuideCert = !m.hasGuideCert; draw(); },
        'cert-add': () => {
          if (m.certs.some((c) => c.up)) return;
          if (m.certs.length >= 9) { P.toast('最多9张'); return; }
          const pool = ['assets/fe-night.jpg', 'assets/city-camera.jpg', 'assets/treasure-hunter.jpg', 'assets/flavor-tour.jpg'];
          const c = { src: pool[m.certs.length % pool.length], up: true }; m.certs.push(c); draw();
          setTimeout(() => { c.up = false; if (m.certs.length === 3) c.fail = true; draw(); }, 900);
        },
        'cert-retry': (el) => { const c = m.certs[+el.dataset.i]; if (!c) return; c.fail = false; c.up = true; draw(); setTimeout(() => { c.up = false; draw(); }, 800); },
        'cert-del': (el) => { m.certs.splice(+el.dataset.i, 1); draw(); },
        next: () => {
          if (m.submitting) return;
          if (!applyCanNext(m)) {
            if (m.step === 1) { m.errors.leaderName = m.leaderName.trim() ? '' : '请填写称呼'; m.errors.phone = m.phone.trim() ? '' : '请填写联系方式'; }
            if (m.step === 2) m.errors.experience = m.experience ? '' : '请选择你带过多少场';
            draw(); return;
          }
          if (m.step < 4) return go(m.step + 1);
          if (m.leaderName.trim() === '商家') { P.toast('商家账号不能申请主理人'); return; }
          m.submitting = true; m.submitError = ''; draw();
          setTimeout(() => {
            m.submitting = false;
            if (m.failOnce) { m.failOnce = false; m.submitError = '网络异常，请检查连接后重试'; m.submitKind = 'network'; draw(); return; }
            m.mode = 'done'; redraw();
          }, 1200);
        },
      }, (t) => {
        m[t.dataset.f] = t.value; m.errors[t.dataset.f] = ''; setFerr(t.dataset.f, '');
        const box = t.closest('.cap-box'); if (box) box.classList.toggle('on', !!t.value.trim());
        const b = root.querySelector('[data-ca="next"].btn'); if (b) b.setAttribute('aria-disabled', String(!applyCanNext(m)));
      });
      if (ctx.state === 'submitting') { const b = root.querySelector('[data-ca="next"].btn'); if (b) b.click(); }
      syncNav();
    },
  });

  /* =============================== 创建俱乐部 =============================== */
  const cr = (r) => Math.round(r * 402 / 750);
  if (typeof document !== 'undefined' && !document.getElementById('ccr-css')) {
    const st = document.createElement('style');
    st.id = 'ccr-css';
    st.textContent = `
.screen[data-page="club-create"]{background:#F3F4F4;color:#000}
.screen[data-page="club-create"]>.amb{display:none}
.phone:has(#stack>.screen:last-child[data-page="club-create"]) .status{color:#000}
.screen[data-page="club-create"]>.nav{color:#000;background:#F3F4F4}
.screen[data-page="club-create"]>.nav .glass-btn{color:#000!important;background:transparent!important;border:0!important;box-shadow:none!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important}
.screen[data-page="club-create"]>.nav::before,.screen[data-page="club-create"].scrolled>.nav::before{background:#F3F4F4!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important;-webkit-mask-image:none!important;mask-image:none!important}
.screen[data-page="club-create"].scrolled>.nav::after{display:none!important}
.screen[data-page="club-create"] .btn.primary{background:#000;color:#fff;height:${cr(88)}px;border-radius:999px;font:700 ${cr(28)}px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.screen[data-page="club-create"] .ccr-stepc{font-size:${cr(24)}px;color:#6B6B6B;font-variant-numeric:tabular-nums;padding-right:6px}
.screen[data-page="club-create"] .ccr-intro{min-height:620px;display:flex;flex-direction:column;justify-content:flex-end;padding:0 ${cr(32)}px ${cr(48)+20}px;box-sizing:border-box}
.screen[data-page="club-create"] .ccr-intro h1{margin:${cr(16)}px 0 0;font:800 ${cr(58)}px/1.22 -apple-system,BlinkMacSystemFont,sans-serif}
.screen[data-page="club-create"] .ccr-intro .btn{margin-top:${cr(64)}px}
.screen[data-page="club-create"] .ccr-prog{display:flex;gap:${cr(12)}px;margin:${cr(32)}px ${cr(32)}px ${cr(48)}px}
.screen[data-page="club-create"] .ccr-prog i{flex:1;height:${cr(8)}px;border-radius:999px;background:#EEEEEE}
.screen[data-page="club-create"] .ccr-prog i.on{background:#000}
.screen[data-page="club-create"] .ccr-q{margin:0 ${cr(32)}px ${cr(32)}px;font:800 ${cr(58)}px/1.25 -apple-system,BlinkMacSystemFont,sans-serif}
.screen[data-page="club-create"] .ccr-body{padding:0 ${cr(32)}px ${cr(220)}px}
.screen[data-page="club-create"] .ccr-opt{display:flex;align-items:center;justify-content:space-between;padding:${cr(40)}px ${cr(32)}px;margin-bottom:${cr(24)}px;background:rgba(255,255,255,.88);border:1px solid #E8E8E8;border-radius:${cr(24)}px;cursor:pointer}
.screen[data-page="club-create"] .ccr-opt.sel{background:#000;border-color:#000}
.screen[data-page="club-create"] .ccr-opt b{font-size:${cr(28)}px;font-weight:600}
.screen[data-page="club-create"] .ccr-opt.sel b{color:#fff}
.screen[data-page="club-create"] .ccr-radio{width:${cr(40)}px;height:${cr(40)}px;border-radius:50%;border:1px solid #E8E8E8;background:#EEEEEE;box-sizing:border-box;position:relative;flex:none}
.screen[data-page="club-create"] .ccr-opt.sel .ccr-radio{border-color:#fff;background:transparent}
.screen[data-page="club-create"] .ccr-opt.sel .ccr-radio::after{content:"";position:absolute;left:50%;top:50%;width:${cr(16)}px;height:${cr(16)}px;border-radius:50%;background:#fff;transform:translate(-50%,-50%)}
.screen[data-page="club-create"] .ccr-chips{display:flex;flex-wrap:wrap;gap:${cr(24)}px}
.screen[data-page="club-create"] .ccr-chip{min-height:${cr(88)}px;box-sizing:border-box;display:inline-flex;align-items:center;padding:${cr(20)}px ${cr(32)}px;background:rgba(255,255,255,.88);border:1px solid #E8E8E8;border-radius:999px;color:#404040;font-size:${cr(28)}px;cursor:pointer}
.screen[data-page="club-create"] .ccr-chip.on{background:#000;color:#fff;border-color:#000}
.screen[data-page="club-create"] .ccr-chip img{width:${cr(32)}px;height:${cr(32)}px;margin-right:${cr(8)}px}
.screen[data-page="club-create"] .ccr-chip.on img{filter:invert(1)}
.screen[data-page="club-create"] .ccr-count{margin-top:${cr(32)}px;font-size:${cr(24)}px;color:#6B6B6B;font-variant-numeric:tabular-nums}
.screen[data-page="club-create"] .ccr-imgs{position:relative;margin-bottom:${cr(196)+cr(48)}px}
.screen[data-page="club-create"] .ccr-cover{width:100%;aspect-ratio:16/9;border:0;border-radius:${cr(24)}px;background:#EEEEEE center/cover;color:#6B6B6B;display:flex;align-items:center;justify-content:center;gap:${cr(12)}px;font-size:${cr(28)}px}
.screen[data-page="club-create"] .ccr-logo{position:absolute;left:${cr(28)}px;bottom:-${cr(36)}px;width:${cr(132)}px;height:${cr(132)}px;border-radius:${cr(28)}px;border:${cr(6)}px solid #F3F4F4;background:#EEEEEE center/cover;color:#6B6B6B;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:${cr(8)}px;font-size:${cr(22)}px;padding:0}
.screen[data-page="club-create"] .ccr-field{margin-top:${cr(48)}px}
.screen[data-page="club-create"] .ccr-lab{display:block;margin-bottom:${cr(12)}px;font-size:${cr(24)}px;color:#6B6B6B}
.screen[data-page="club-create"] .ccr-lab i{color:#D0323B;margin-left:2px}
.screen[data-page="club-create"] .ccr-in{width:100%;height:${cr(96)}px;box-sizing:border-box;border:0;border-radius:${cr(24)}px;background:#fff;padding:0 ${cr(28)}px;color:#000;font:${cr(28)}px/1.4 -apple-system,BlinkMacSystemFont,sans-serif}
.screen[data-page="club-create"] .ccr-in.on,.screen[data-page="club-create"] textarea.ccr-in.on{background:#E4E4E4}
.screen[data-page="club-create"] textarea.ccr-in{height:${cr(180)}px;padding:${cr(24)}px ${cr(28)}px;resize:none}
.screen[data-page="club-create"] .ccr-in::placeholder{color:#6F6F6F}
.screen[data-page="club-create"] .ccr-ferr{margin-top:${cr(12)}px;color:#D0323B;font-size:${cr(24)}px;line-height:1.6}
.screen[data-page="club-create"] .ccr-alert{display:flex;flex-wrap:wrap;align-items:center;gap:${cr(24)}px;min-height:${cr(88)}px;margin:0 0 ${cr(32)}px;padding:${cr(16)}px ${cr(24)}px;border-radius:${cr(24)}px;background:rgba(37,99,235,.10)}
.screen[data-page="club-create"] .ccr-alert b{display:block;font-size:${cr(28)}px}
.screen[data-page="club-create"] .ccr-alert p{margin:${cr(8)}px 0 0;color:#404040;font-size:${cr(22)}px}
.screen[data-page="club-create"] .ccr-alert button{min-width:${cr(144)}px;height:${cr(88)}px;border:0;border-radius:999px;background:transparent;color:#000;font:600 ${cr(24)}px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.screen[data-page="club-create"] .ccr-bottom{position:sticky;bottom:0;padding:${cr(20)}px ${cr(32)}px ${cr(24)+28}px;background:#fff;box-shadow:0 -4px 12px rgba(0,0,0,.04);z-index:15}
.screen[data-page="club-create"] .ccr-bottom .btn.primary[aria-disabled="true"]{opacity:1!important;background:#f8fafc!important;color:#6F6F6F!important}
.screen[data-page="club-create"] .ccr-gate{min-height:640px;display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center;padding:32px ${cr(32)}px}
.screen[data-page="club-create"] .ccr-gate b{font-size:${cr(36)}px;font-weight:600}
.screen[data-page="club-create"] .ccr-gate p{margin:${cr(16)}px 0 0;color:#404040;font-size:${cr(28)}px;line-height:1.6}
.screen[data-page="club-create"] .ccr-gate .btn{margin-top:${cr(24)}px;width:auto;padding:0 ${cr(48)}px}
.screen[data-page="club-create"] .ccr-gate .sec{margin-top:${cr(16)}px;min-width:${cr(176)}px;height:${cr(88)}px;border:0;background:transparent;color:#404040;font:600 ${cr(24)}px/1 -apple-system,BlinkMacSystemFont,sans-serif}
`;
    document.head.appendChild(st);
  }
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
    if (state === 'name-taken') Object.assign(m, { city: '上海', nameTaken: true, submitError: '俱乐部名称已被使用，请换一个' });
    if (state === 'submit-failed') { m.mode = 'form'; m.step = 4; Object.assign(m, { clubType: '兴趣社群', prefs: ['城市定向', '解谜路线'], name: '北外滩夜走团', description: '周末夜里一起走一条新路线', cover: 'assets/fe-night.jpg', logo: 'assets/city-camera.jpg', city: '上海', submitError: '创建没有完成，请稍后重试' }); }
    if (state === 'success' || state === 'review') { m.mode = 'done'; Object.assign(m, { name: '北外滩夜走团', city: '上海' }); }
    return m;
  }
  const createCan = (m) => m.step === 1 ? !!m.clubType : m.step === 2 ? true : m.step === 3 ? !!(m.name.trim() && !m.nameError) : !!m.city.trim();
  const dirty = (m) => !!(m.clubType || m.name || m.logo || m.cover || m.description || m.city || m.keywords || m.style || m.prefs.length);
  function ccrIn(o) {
    const filled = !!(o.v && String(o.v).trim());
    const lab = o.label ? `<span class="ccr-lab">${esc(o.label)}${o.req ? '<i aria-hidden="true">*</i>' : ''}</span>` : '';
    const control = o.area
      ? `<textarea class="ccr-in${filled ? ' on' : ''}" data-f="${o.f}" placeholder="${esc(o.ph)}" maxlength="${o.max || 30}" aria-label="${esc(o.aria || o.label)}">${esc(o.v || '')}</textarea>`
      : `<input class="ccr-in${filled ? ' on' : ''}" data-f="${o.f}" value="${esc(o.v || '')}" placeholder="${esc(o.ph)}" maxlength="${o.max || 30}" aria-label="${esc(o.aria || o.label)}">`;
    return `<label class="ccr-field">${lab}${control}<div class="ccr-ferr" data-ferr="${o.f}">${esc(o.err || '')}</div></label>`;
  }
  function createView(m) {
    if (m.mode === 'intro') return `<div class="ccr-intro"><h1>建一个俱乐部</h1><button class="btn primary" data-ca="start">开始创建</button></div>`;
    if (m.mode === 'done') return `<div class="ccr-gate"><b>${m.review ? '已重新提交，等待审核' : '俱乐部已创建'}</b><p>${esc(m.name)} · ${esc(m.city)}</p><button class="btn primary" ${at({ push: 'club-detail', params: { id: 'c1' }, pstate: 'owner' })}>进入俱乐部管理</button></div>`;
    let body = '';
    if (m.step === 1) body = TYPES.map((t) => `<div class="ccr-opt${m.clubType === t ? ' sel' : ''}" data-ca="type" data-v="${t}" role="radio" aria-checked="${m.clubType === t}" aria-label="${t}"><b>${t}</b><span class="ccr-radio" aria-hidden="true"></span></div>`).join('') + `<div class="ccr-ferr" data-ferr="type">${esc(m.typeError || '')}</div>`;
    else if (m.step === 2) body = `<div class="ccr-chips">${DIRS.map(([t, ic]) => `<button class="ccr-chip${m.prefs.includes(t) ? ' on' : ''}" data-ca="dir" data-v="${t}" role="checkbox" aria-checked="${m.prefs.includes(t)}" aria-label="${t}"><img src="${A.img('tags/' + ic + '.svg')}" alt="" aria-hidden="true">${t}</button>`).join('')}</div><div class="ccr-count" aria-live="polite">已选 ${m.prefs.length} / 3</div>`;
    else if (m.step === 3) body = `<div class="ccr-imgs"><button class="ccr-cover" data-ca="pick" data-k="cover" style="${m.cover ? `background-image:url(${m.cover})` : ''}" aria-label="选择俱乐部封面">${m.cover ? '' : `${I('plus', 16)}封面 · 16:9 横图`}</button><button class="ccr-logo" data-ca="pick" data-k="logo" style="${m.logo ? `background-image:url(${m.logo})` : ''}" aria-label="选择俱乐部Logo">${m.logo ? '' : `${I('plus', 14)}<span>Logo 1:1</span>`}</button></div>`
      + ccrIn({ f: 'name', label: '俱乐部名称', req: true, ph: '给你的俱乐部起个名字', v: m.name, err: m.nameError, aria: '俱乐部名称，必填', max: 30 })
      + ccrIn({ f: 'description', label: '一句话介绍（选填）', ph: '用一句话说清你的俱乐部是做什么的', v: m.description, area: true, max: 200, aria: '一句话介绍，选填' });
    else body = ccrIn({ f: 'city', label: '城市', req: true, ph: '如 上海', v: m.city, err: m.cityError, max: 20, aria: '所在城市，必填' })
      + ccrIn({ f: 'keywords', label: '核心关键词（选填）', ph: '逗号分隔，如 徒步，摄影', v: m.keywords, max: 60, aria: '核心关键词，选填' })
      + ccrIn({ f: 'style', label: '风格/调性（选填）', ph: '如 沉浸剧情', v: m.style, aria: '风格或调性，选填' });
    const prog = `<div class="ccr-prog" role="status" aria-label="第${m.step}步，共4步">${[0, 1, 2, 3].map((i) => `<i class="${i < m.step ? 'on' : ''}"></i>`).join('')}</div>`;
    const alert = m.submitError ? `<div class="ccr-alert">${I('info', 18)}<div><b>创建没有完成</b><p>${esc(m.submitError)}</p></div><button type="button" data-ca="retry">${m.nameTaken ? '去改名称' : '重试'}</button></div>` : '';
    const can = createCan(m);
    return `${prog}<h1 class="ccr-q">${CREATE_Q[m.step - 1]}</h1><div class="ccr-body">${body}${alert}</div><div class="ccr-bottom"><button class="btn primary${m.submitting ? ' busy' : ''}" data-ca="next" aria-disabled="${!can || !!m.submitting}">${m.step < 4 ? '下一步' : (m.submitting ? '创建中…' : '创建俱乐部')}</button></div>`;
  }
  P.page({
    id: 'club-create', title: '创建俱乐部', area: '俱乐部', route: '/pages/club/create/index',
    large: false,
    states: ['normal', 'step1', 'step2', 'step3', 'step4', 'name-taken', 'submit-failed', 'success', 'review', 'loading', 'error', 'redirecting', 'signed-out', 'no-permission', 'limit'],
    refs: { normal: 'C40-club-create-s1', step1: 'C40-club-create-s1', step2: 'C41-club-create-s2' },
    nav: ({ state }) => {
      const form = /^(step\d|name-taken|submit-failed)$/.test(state);
      const n = state === 'name-taken' || state === 'submit-failed' ? 4 : ((state.match(/^step(\d)/) || [])[1] || '');
      return { title: '', left: backBtn, right: form ? [`<span class="ccr-stepc">${n} / 4</span>`] : [] };
    },
    render: ({ state }) => {
      if (state === 'loading') return '<div class="ccr-gate" role="status"><b>正在确认创建资格</b></div>';
      if (state === 'redirecting') return '<div class="ccr-gate" role="status"><b>正在前往主理人申请</b><p>即将打开申请页</p></div>';
      if (state === 'error') return '<div class="ccr-gate"><b>创建资格未确认</b><p>暂时无法确认主理人资格，请重新检查</p><button class="btn primary" data-state="normal">重新检查</button><button class="sec" data-back>返回上一页</button></div>';
      if (state === 'signed-out') return '<div class="ccr-gate"><b>登录后创建俱乐部</b><button class="btn primary" data-push="login">登录</button></div>';
      if (state === 'no-permission') return '<div class="ccr-gate"><b>请先成为俱乐部主理人</b><p>申请通过后即可创建与管理俱乐部</p><button class="btn primary" data-push="club-apply">前往申请</button><button class="sec" data-back>返回上一页</button></div>';
      if (state === 'limit') return `<div class="ccr-gate"><b>已达创建上限</b><p>每位主理人最多创建 2 个俱乐部</p><button class="btn primary" ${at({ push: 'club-detail', pstate: 'owner' })}>管理我的俱乐部</button><button class="sec" data-back>返回上一页</button></div>`;
      return shell();
    },
    bind: (root, ctx) => {
      if (ctx.state === 'redirecting') setTimeout(() => { if (root.isConnected) P.nav.push('club-apply'); }, 900);
      if (!root.querySelector('[data-host]')) { root.addEventListener('click', (e) => { if (e.target.closest('[data-ca="back"]')) P.nav.pop(); }); return; }
      const m = createModel(ctx.state);
      const syncNav = () => { const s = root.querySelector('.ccr-stepc'); if (s) s.textContent = m.mode === 'form' ? m.step + ' / 4' : ''; };
      const setFerr = (f, msg) => { const e = root.querySelector(`[data-ferr="${f}"]`); if (e) e.textContent = msg || ''; };
      let draw;
      const redraw = () => { draw(); syncNav(); root.scrollTop = 0; };
      const checkName = () => { const n = m.name.trim(); m.nameError = TAKEN.includes(n) ? '俱乐部名称已被使用，请换一个' : ''; setFerr('name', m.nameError); };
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
        if (f === 'name') { m.nameError = ''; setFerr('name', ''); if (m.nameTaken) m.nameTaken = false; }
        if (f === 'city') { m.cityError = ''; setFerr('city', ''); }
        t.classList.toggle('on', !!t.value.trim());
        const c = root.querySelector(`[data-cnt="${f}"]`); if (c) c.textContent = t.value.length + '/' + (f === 'description' ? '200' : '60');
        const b = root.querySelector('[data-ca="next"].btn'); if (b) b.setAttribute('aria-disabled', String(!createCan(m)));
      });
      root.addEventListener('focusout', (e) => { if (e.target.matches && e.target.matches('[data-f="name"]')) { checkName(); const b = root.querySelector('[data-ca="next"].btn'); if (b) b.setAttribute('aria-disabled', String(!createCan(m))); } });
      syncNav();
    },
  });

  /* =============================== 编辑资料 =============================== */
  const ce = (r) => Math.round(r * 402 / 750);
  if (typeof document !== 'undefined' && !document.getElementById('cle-css')) {
    const st = document.createElement('style');
    st.id = 'cle-css';
    st.textContent = `
.screen[data-page="club-edit"]{background:#F3F4F4;color:#000}
.screen[data-page="club-edit"]>.amb{display:none}
.phone:has(#stack>.screen:last-child[data-page="club-edit"]) .status{color:#000}
.screen[data-page="club-edit"]>.nav{color:#000;background:#F3F4F4}
.screen[data-page="club-edit"]>.nav .glass-btn{color:#000!important;background:transparent!important;border:0!important;box-shadow:none!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important}
.screen[data-page="club-edit"]>.nav::before,.screen[data-page="club-edit"].scrolled>.nav::before{background:#F3F4F4!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important;-webkit-mask-image:none!important;mask-image:none!important}
.screen[data-page="club-edit"].scrolled>.nav::after{display:none!important}
.screen[data-page="club-edit"] .btn.primary{background:#000;color:#fff}
.screen[data-page="club-edit"] .cle-title{margin:${ce(48)}px ${ce(32)}px ${ce(16)}px;font:800 ${ce(58)}px/1.22 -apple-system,BlinkMacSystemFont,sans-serif}
.screen[data-page="club-edit"] .cle{padding:0 ${ce(32)}px ${ce(48)}px}
.screen[data-page="club-edit"] .cle-sec{margin:${ce(32)}px 0 ${ce(16)}px;font-size:${ce(24)}px;color:#6B6B6B}
.screen[data-page="club-edit"] .cle-sec.danger{color:#D0323B}
.screen[data-page="club-edit"] .cle-card{background:#fff;border-radius:${ce(32)}px;padding:${ce(8)}px ${ce(32)}px}
.screen[data-page="club-edit"] .cle-row{display:flex;align-items:center;min-height:${ce(104)}px;border-bottom:1px solid #E8E8E8;gap:12px}
.screen[data-page="club-edit"] .cle-row.last{border-bottom:0}
.screen[data-page="club-edit"] .cle-row b{font-size:${ce(32)}px;font-weight:500}
.screen[data-page="club-edit"] .cle-row .req{color:#D0323B;margin-left:2px}
.screen[data-page="club-edit"] .cle-row input{flex:1;min-width:0;border:0;background:transparent;text-align:right;color:#000;font:${ce(28)}px/1.4 -apple-system,BlinkMacSystemFont,sans-serif;outline:none}
.screen[data-page="club-edit"] .cle-row input::placeholder{color:#6B6B6B}
.screen[data-page="club-edit"] .cle-ava{width:${ce(96)}px;height:${ce(96)}px;margin-left:auto;border:0;border-radius:50%;background:#EEEEEE center/cover;padding:0}
.screen[data-page="club-edit"] .cle-cover{width:${ce(160)}px;height:${ce(90)}px;margin-left:auto;border:0;border-radius:${ce(24)}px;background:#EEEEEE center/cover;padding:0}
.screen[data-page="club-edit"] .cle-hint{display:block;font-size:${ce(22)}px;color:#6B6B6B;font-weight:400}
.screen[data-page="club-edit"] .cle-val{margin-left:auto;color:#404040;font-size:${ce(28)}px}
.screen[data-page="club-edit"] .cle-ta{width:100%;min-height:${ce(180)}px;border:0;background:transparent;color:#000;font:${ce(28)}px/1.6 -apple-system,BlinkMacSystemFont,sans-serif;resize:none;outline:none;padding:${ce(16)}px 0}
.screen[data-page="club-edit"] .cle-cnt{text-align:right;color:#6B6B6B;font-size:${ce(22)}px;padding-bottom:${ce(16)}px}
.screen[data-page="club-edit"] .cle-danger{display:flex;flex-direction:column;gap:${ce(16)}px;padding:${ce(28)}px;border-radius:${ce(32)}px;background:rgba(208,50,59,.10)}
.screen[data-page="club-edit"] .cle-danger b{color:#D0323B;font-size:${ce(32)}px}
.screen[data-page="club-edit"] .cle-danger p{margin:0;color:#404040;font-size:${ce(24)}px;line-height:1.6}
.screen[data-page="club-edit"] .cle-danger button{min-height:${ce(88)}px;border:1px solid #D0323B;border-radius:999px;background:transparent;color:#D0323B;font:600 ${ce(24)}px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.screen[data-page="club-edit"] .cle-lock b{display:block;font-size:${ce(32)}px}
.screen[data-page="club-edit"] .cle-lock p{margin:6px 0 0;color:#6B6B6B;font-size:${ce(24)}px}
.screen[data-page="club-edit"] .cle-draft{margin-bottom:${ce(24)}px;padding:${ce(24)}px;border-radius:${ce(24)}px;background:#EEEEEE}
.screen[data-page="club-edit"] .cle-draft p{margin:0 0 10px;font-size:${ce(28)}px;line-height:1.6}
.screen[data-page="club-edit"] .cle-draft .btn{margin-top:8px}
.screen[data-page="club-edit"] .cle-draft .sec{background:#fff}
.screen[data-page="club-edit"] .cle-bottom{position:sticky;bottom:0;margin:0 -${ce(32)}px;padding:${ce(20)}px ${ce(32)}px ${ce(24)+28}px;background:#fff;box-shadow:0 -4px 12px rgba(0,0,0,.04)}
.screen[data-page="club-edit"] .cle-bottom .btn.primary{height:${ce(88)}px;border-radius:999px;font:700 ${ce(28)}px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.screen[data-page="club-edit"] .cle-bottom .btn.primary[aria-disabled="true"]{opacity:1!important;background:#f8fafc!important;color:#6F6F6F!important}
.screen[data-page="club-edit"] .cle-gate{min-height:520px;display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center;padding:24px ${ce(32)}px}
.screen[data-page="club-edit"] .cle-gate b{font-size:${ce(36)}px;font-weight:600}
.screen[data-page="club-edit"] .cle-gate p{margin:8px 0 0;color:#404040;font-size:${ce(28)}px;line-height:1.6}
.screen[data-page="club-edit"] .cle-gate .btn{margin-top:16px;width:auto;padding:0 24px;height:${ce(88)}px;border-radius:999px}
.screen[data-page="club-edit"] .cle-sk i{display:block;height:72px;margin:0 ${ce(32)}px 12px;border-radius:16px;background:#ECEFF3}
.screen[data-page="club-edit"] .cle-err{margin:12px 0;padding:12px;border-radius:12px;background:rgba(208,50,59,.10)}
.screen[data-page="club-edit"] .cle-err b{display:block}
.screen[data-page="club-edit"] .cle-err button{margin-top:8px;height:40px;border:0;border-radius:999px;background:transparent;color:#000;font:600 14px/1 -apple-system,BlinkMacSystemFont,sans-serif}
`;
    document.head.appendChild(st);
  }
  const DISSOLVE_ITEMS = [['外滩夜行档案 · 12月12日场', '6 笔报名未结束 · ¥408.00', '去退款'], ['老码头咖啡 · 合作分润', '待商家确认 · ¥120.00', '去处理']];
  P.page({
    id: 'club-edit', title: '编辑资料', area: '俱乐部', route: '/pages/club/edit/index',
    large: false,
    states: ['normal', 'draft', 'save-failed', 'dissolve', 'admin', 'loading', 'error', 'offline', 'no-permission', 'missing-param', 'gate-login', 'gate-deny'],
    nav: () => ({ title: '', left: backBtn }),
    render: ({ state, params }) => {
      const cl = A.club(params);
      const title = '<h1 class="cle-title">编辑资料</h1>';
      if (state === 'loading') return `${title}<div class="cle-sk" role="status" aria-label="正在读取俱乐部资料"><i></i><i></i><i></i></div>`;
      if (state === 'missing-param') return `${title}<div class="cle-gate"><b>链接已失效</b><button class="btn primary" data-back>返回</button></div>`;
      if (state === 'gate-login') return `<div class="cle-gate"><b>登录后查看</b><p>请登录后查看俱乐部信息</p><button class="btn primary" data-push="login">登录</button></div>`;
      if (state === 'gate-deny') return `<div class="cle-gate"><b>暂时不能查看</b><p>当前身份不能查看这项内容</p></div>`;
      if (state === 'no-permission') return `${title}<div class="cle-gate"><b>暂无编辑权限</b><p>只有该俱乐部主理人或管理员可以编辑资料，请返回俱乐部页</p><button class="btn primary" data-back>返回俱乐部</button></div>`;
      if (state === 'error') return `${title}<div class="cle-gate"><b>编辑资料没能打开</b><p>资料加载失败，请重试</p><button class="btn primary" data-state="normal">重新加载</button></div>`;
      if (state === 'offline') return `${title}<div class="cle-gate"><b>网络连接失败</b><p>网络异常，请重试</p><button class="btn primary" data-state="normal">重新加载</button></div>`;
      const owner = state !== 'admin';
      const row = (f, label, v, ph, req, aria) => `<div class="cle-row"><b>${label}${req ? '<i class="req" aria-hidden="true">*</i>' : ''}</b><input data-f="${f}" value="${esc(v)}" placeholder="${esc(ph)}" aria-label="${esc(aria || label)}"></div>`;
      const ops = owner
        ? `<div class="cle-card"><div class="cle-row"><b>成员优先报名</b><span class="toggle on" role="switch" aria-checked="true" style="margin-left:auto"></span></div><div class="cle-row"><b>入会需要审批</b><span class="toggle${cl.joinPolicy === 1 ? ' on' : ''}" role="switch" aria-checked="${cl.joinPolicy === 1}" style="margin-left:auto"></span></div><div class="cle-row last"><b>成员保留名额</b><input data-f="memberReservedQuota" value="4" inputmode="numeric" aria-label="成员保留名额" style="width:72px;flex:none;margin-left:auto"><span>个</span></div></div>`
        : `<div class="cle-card cle-lock"><b>只有主理人能改经营配置</b><p>仅主理人可设置</p><p>当前：公开加入 · 成员保留 4 个名额</p></div>`;
      return `${title}<div class="cle">
        ${state === 'draft' ? `<div class="cle-draft" data-draft><p>本机有一份未保存的草稿（12月10日 22:41）</p><button class="btn primary" data-ca="draft-restore">恢复草稿</button><button class="btn sec" data-ca="draft-drop">放弃本机草稿，读取当前资料</button></div>` : ''}
        <div class="cle-sec">俱乐部形象</div>
        <div class="cle-card">
          <div class="cle-row"><b>头像</b><button class="cle-ava" data-ca="pick" data-k="logo" style="background-image:url(${cl.logo || A.img('d_logo.png')})" aria-label="更换俱乐部头像"></button></div>
          <div class="cle-row last"><span><b>封面</b><span class="cle-hint">已上传</span></span><button class="cle-cover" data-ca="pick" data-k="cover" style="background-image:url(${cl.cover || A.img('club_cover_default.jpg')})" aria-label="更换俱乐部封面"></button></div>
        </div>
        <div class="cle-sec">基础信息</div>
        <div class="cle-card">${row('name', '名称', cl.name, '俱乐部名称', true, '俱乐部名称，必填')}${row('city', '城市', cl.city, '所在城市', true, '所在城市，必填')}${row('keywords', '关键词', '城市探索、解谜', '如：城市探索、解谜（选填）', false, '俱乐部关键词，选填')}<div class="cle-row last"><b>风格</b><input data-f="style" value="轻松" placeholder="如：轻松、沉浸、硬核（选填）" aria-label="俱乐部风格，选填"></div></div>
        <div data-ferr="name"></div>
        <div class="cle-sec">俱乐部介绍</div>
        <div class="cle-card"><textarea class="cle-ta" data-f="intro" maxlength="200" placeholder="简单介绍你的俱乐部，以及你希望创造怎样的活动体验。" aria-label="俱乐部介绍，最多 200 字">${esc(cl.intro || '')}</textarea><div class="cle-cnt" data-cnt="intro">${(cl.intro || '').length} / 200</div></div>
        <div class="cle-sec">定位</div>
        <div class="cle-card">
          <div class="cle-row" data-ca="type" role="button" aria-label="俱乐部类型，当前 ${esc(cl.type || '未选择')}"><b>俱乐部类型</b><span class="cle-val" data-v="type">${esc(cl.type || '未选择')}</span></div>
          <div class="cle-row last" data-ca="prefs" role="button" aria-label="活动倾向，已选 2 个"><b>活动倾向</b><span class="cle-val" data-v="prefs" data-raw="城市定向、解谜路线">城市定向 +1</span></div>
        </div>
        <div class="cle-sec">会员经营配置</div>
        ${ops}
        ${owner ? `<div class="cle-sec danger">危险操作</div><div class="cle-danger"><b>解散俱乐部</b><p>成员将失去俱乐部与群聊入口，已报名不会自动退款。</p><button type="button" data-ca="dissolve">解散俱乐部</button></div>` : ''}
        <div class="cle-saveerr" data-saveerr>${state === 'save-failed' ? '<div class="cle-err"><b>保存失败</b><p>网络异常，修改仍保留在本页，请重试</p><button type="button" data-ca="save">重新保存</button><button type="button" data-ca="save-stay">继续编辑</button></div>' : ''}</div>
        <div class="cle-bottom"><button class="btn primary" data-ca="save" aria-disabled="${state === 'save-failed' ? 'false' : 'true'}">保存修改</button></div>
      </div>`;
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
          const node = root.querySelector('[data-v="prefs"]');
          const sel = (node.dataset.raw || '').split('、').filter((x) => x && x !== '未选择');
          A.openSheet(`<h4>活动倾向</h4><div class="clubs-a-chips">${DIRS.map(([t, ic]) => `<button class="${sel.includes(t) ? 'on' : ''}" data-cas="t" data-v="${t}"><img src="${A.img('tags/' + ic + '.svg')}" alt="">${t}</button>`).join('')}</div><div class="clubs-a-count" data-pc>已选 ${sel.length} 个</div><div class="pad"><button class="btn primary" data-cas="apply">应用</button></div>`, {
            t: (b) => { const v = b.dataset.v; const i = sel.indexOf(v); if (i >= 0) sel.splice(i, 1); else if (sel.length >= 3) { P.toast('最多选 3 个'); return; } else sel.push(v); b.classList.toggle('on', sel.includes(v)); document.querySelector('[data-pc]').textContent = '已选 ' + sel.length + ' 个'; },
            apply: () => { node.dataset.raw = sel.join('、'); node.textContent = !sel.length ? '未选择' : sel.length === 1 ? sel[0] : `${sel[0]} +${sel.length - 1}`; P.closeOverlays(); mark(); },
          });
        },
        quota: (el) => { st.quota = Math.max(0, Math.min(20, st.quota + +el.dataset.d)); root.querySelector('[data-quota]').textContent = st.quota + ' 个'; mark(); },
        dissolve: () => A.confirm({ title: '解散「' + cl.name + '」？', msg: '成员将失去俱乐部与群聊入口，已报名不会自动退款。解散前需要先处理完所有资金。', ok: '检查解散条件', danger: true }, () => setTimeout(dissolveSheet, 320)),
        save: (el) => {
          if (el.closest('.cle-saveerr')) el = root.querySelector('[data-ca="save"].btn');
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
