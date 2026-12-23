/* home-search: 成为商家 — rebuilt from the mini-program pages/merchant/apply (owner review 5).
   Flow: full-bleed intro (把你的店 放进玩家的路线里 · 开始入驻 · 认领已有门店) → 4-step wizard
   (基础信息 / 经营信息 / 资质信息 / 预览确认, progress segments + headline + 标 * 的是必填) → 提交成功 with
   review timeline → status mode (审核中 / 未通过 with reason / 已入驻) and the 主理人身份处理 block when the
   account still owns clubs. Native inset-grouped rows; values wrap instead of being cut off. Overrides the
   explainer page that feed.js registered (same id, same place in the page list). */
(function (P) {
  'use strict';
  const { esc, ui } = P;
  const I = P.icon;
  const at = ui.attrs;
  const K = 'mi-';
  const HEAD = ['先认识你的店', '告诉大家怎样找到你', '补齐审核需要的资料', '确认这份入驻信息'];
  const LABEL = ['基础信息', '经营信息', '资质信息', '预览确认'];
  const INDUSTRY = ['咖啡', '茶饮', '餐饮', '烘焙甜品', '酒吧', '书店', '文创', '展览', '买手店', '手作体验', '民宿', '健身'];
  const DAYS = ['一', '二', '三', '四', '五', '六', '日'];
  const PLACES = [['河畔咖啡', '静安区南苏州路 1247 号'], ['河畔咖啡（北苏州路店）', '虹口区北苏州路 400 号'], ['南苏州路 1247 号', '上海市静安区南苏州路']];
  const CONSENT = '同意向城瘾提供真实姓名与身份证号，仅用于发布人身份核验，不对外展示';
  const M = {};
  const blank = () => Object.assign(M, { name: '', industry: [], phone: '', address: '', hours: { days: [0, 1, 2, 3, 4, 5, 6].map((i) => i < 5), start: '09:00', end: '21:00', set: false }, desc: '', license: '', brand: [], realName: '', idCard: '', consent: false, errors: {}, uploading: '' });
  const filled = () => Object.assign(M, { name: '河畔咖啡', industry: ['咖啡', '烘焙甜品'], phone: '138 0000 0000', address: '静安区南苏州路 1247 号（四行仓库对面，河边第二个门）', hours: { days: [true, true, true, true, true, true, true], start: '08:00', end: '22:00', set: true }, desc: '苏州河边的小咖啡馆，二楼能看到整条河湾。玩家到店出示核销码可兑换一杯手冲。', license: 'assets/fe-night.jpg', brand: ['assets/shanghai-slice.jpg', 'assets/flavor-tour.jpg'], realName: '林野', idCard: '310101199001011234', consent: true, errors: {} });
  blank();
  let lastState = '';
  const hoursText = () => {
    if (!M.hours.set) return '';
    const on = M.hours.days.map((v, i) => v ? i : -1).filter((i) => i >= 0);
    const d = on.length === 7 ? '每天' : on.length === 5 && on[4] === 4 && on[0] === 0 ? '周一至周五' : '周' + on.map((i) => DAYS[i]).join('、');
    return `${d} ${M.hours.start}–${M.hours.end}`;
  };
  const stepOf = (s) => ({ step1: 1, step2: 2, step3: 3, step4: 4, submitting: 4, failed: 4 }[s] || 0);
  const canNext = (step) => step === 1 ? !!(M.name.trim() && M.industry.length && /^1\d{10}$/.test(M.phone.replace(/\s/g, '')))
    : step === 2 ? !!(M.address && M.hours.set)
      : step === 3 ? !!M.license
        : step === 4 ? !!(M.realName.trim() && /^\d{17}[\dXx]$/.test(M.idCard) && M.consent) : true;
  const missing = (step) => {
    const e = {};
    if (step === 1) { if (!M.name.trim()) e.name = '请填写店铺名称'; if (!M.industry.length) e.industry = '请选择行业类型'; if (!/^1\d{10}$/.test(M.phone.replace(/\s/g, ''))) e.phone = M.phone ? '手机号格式不对，应为 11 位' : '请填写联系电话'; }
    if (step === 2) { if (!M.address) e.address = '请选择店铺地址'; if (!M.hours.set) e.hours = '请设置经营时间'; }
    if (step === 3 && !M.license) e.license = '请上传营业执照';
    if (step === 4) { if (!M.realName.trim()) e.realName = '请填写真实姓名'; if (!/^\d{17}[\dXx]$/.test(M.idCard)) e.idCard = M.idCard ? '身份证号应为 18 位' : '请填写身份证号'; if (!M.consent) e.consent = '请先勾选同意'; }
    return e;
  };
  const err = (k) => M.errors[k] ? `<div class="${K}err" role="alert">${I('warn', 13)}${esc(M.errors[k])}</div>` : '';
  const req = '<span class="${K}req" role="img" aria-label="必填">*</span>'.replace('${K}', K); // the legend under the header explains *, and VoiceOver hears 必填 (not a colour-only cue)
  const inRow = (k, label, ph, o) => `<label class="${K}row${M.errors[k] ? ' bad' : ''}"><span class="l">${label}${o && o.req === false ? '' : req}</span><input data-mi="${k}" value="${esc(M[k])}" placeholder="${esc(ph)}"${o && o.mode ? ` inputmode="${o.mode}"` : ''}${o && o.max ? ` maxlength="${o.max}"` : ''} aria-label="${esc(label)}${o && o.req === false ? '' : '，必填'}"></label>${err(k)}`;
  const tapRow = (k, label, value, ph, on) => `<div class="${K}row tap${M.errors[k] ? ' bad' : ''}" role="button" tabindex="0"${at(on)}><span class="l">${label}${req}</span><span class="v${value ? '' : ' ph'}">${esc(value || ph)}</span>${I('chev', 14).replace('<svg', '<svg class="chev"')}</div>${err(k)}`;
  const kv = (k, v) => `<div class="${K}kv"><span>${k}</span><b>${esc(v || '—')}</b></div>`;
  const timeline = (rows) => `<div class="${K}tl">${rows.map(([t, s, c], i) => `<div class="${K}tli ${c}${i === rows.length - 1 ? ' last' : ''}"><i></i><div><b>${t}</b><span>${s}</span></div></div>`).join('')}</div>`;
  const css = `
.${K}intro{position:relative;min-height:calc(100% + 0px);margin-top:-106px}
.${K}hero{position:absolute;inset:0;background:center 30%/cover no-repeat;z-index:0}
.${K}hero::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(10,10,11,.55) 0%,rgba(10,10,11,.05) 30%,rgba(10,10,11,.2) 55%,#0A0A0B 92%)}
.${K}intro .t{position:relative;z-index:1;padding:150px 20px 0;font:800 34px/1.25 var(--sysd);white-space:pre-line;animation:rise .6s var(--spring) both}
.${K}intro .foot{position:absolute;left:0;right:0;bottom:0;z-index:2;padding:0 16px 40px;display:flex;flex-direction:column;gap:14px;align-items:center}
.${K}intro .foot .btn{animation:rise .6s .1s var(--spring) both}
.${K}intro .claim{background:none;border:0;color:var(--ink2);font:13px var(--sys);cursor:pointer;padding:8px}
.${K}head{margin:6px 16px 20px}
.${K}meta{display:flex;justify-content:space-between;font:600 13px var(--sys);color:var(--ink2);margin-bottom:10px;font-variant-numeric:tabular-nums}
.${K}prog{display:flex;gap:6px}.${K}prog i{flex:1;height:4px;border-radius:2px;background:rgba(255,255,255,.14);transition:background .4s}.${K}prog i.on{background:#F8F8F8}
.${K}h{font:800 28px/1.25 var(--sysd);margin:22px 0 6px;text-wrap:balance}
.${K}legend{font-size:13px;color:var(--ink3)}
.${K}req{color:#FF6961;margin-left:2px}
.${K}grp{margin:0 16px 8px;border-radius:16px;background:rgba(28,28,30,.72);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);overflow:hidden}
.${K}gt{margin:24px 32px 8px;font-size:13px;color:var(--ink3)}
.${K}row{display:flex;align-items:center;gap:12px;min-height:52px;padding:12px 16px;position:relative;cursor:text}
.${K}row+.${K}row,.${K}err+.${K}row{border-top:.5px solid var(--line)}
.${K}row .l{flex:0 0 84px;font:500 15px var(--sys);color:var(--ink)}
html[lang="en"] .${K}row .l{flex:0 0 auto;min-width:84px;max-width:48%;white-space:nowrap}
.${K}row input{flex:1;min-width:0;background:none;border:0;outline:none;color:var(--ink);font:15px var(--sys);text-align:right;padding:0}
.${K}row input::placeholder{color:var(--ph)}
.${K}row.tap{cursor:pointer}.${K}row.tap:active{background:rgba(255,255,255,.05)}
.${K}row .v{flex:1;min-width:0;text-align:right;font-size:15px;color:var(--ink);line-height:1.35;overflow-wrap:anywhere}
.${K}row .v.ph{color:var(--ph)}
.${K}row .chev{width:14px;height:14px;opacity:.45;flex:0 0 auto}
.${K}row.bad .l{color:#FF6961}
.${K}err{display:flex;gap:6px;align-items:center;padding:0 16px 12px;color:#FF6961;font-size:13px}
.${K}ta{display:block;width:100%;min-height:120px;background:none;border:0;outline:none;color:var(--ink);font:15px/1.5 var(--sys);padding:14px 16px 4px;resize:none;field-sizing:content}
.${K}cnt{text-align:right;padding:0 16px 12px;font-size:12px;color:var(--ink3);font-variant-numeric:tabular-nums}
.${K}up{display:flex;justify-content:space-between;align-items:center;padding:14px 16px;gap:12px}
.${K}box{width:96px;height:96px;border-radius:12px;border:1.5px dashed rgba(255,255,255,.28);display:grid;place-items:center;color:var(--ink2);background:rgba(255,255,255,.04);cursor:pointer;position:relative;overflow:hidden;flex:0 0 auto}
.${K}box img{width:100%;height:100%;object-fit:cover}
.${K}box.busy::after{content:"";position:absolute;inset:0;background:rgba(0,0,0,.45) url() center/22px no-repeat}
.${K}box .spin{position:absolute;width:24px;height:24px;border-radius:50%;border:2px solid #fff;border-right-color:transparent;animation:spin .8s linear infinite}
.${K}imgs{display:grid;grid-template-columns:repeat(3,1fr);gap:10px;padding:14px 16px}
.${K}imgs .${K}box{width:auto;height:auto;aspect-ratio:1}
.${K}kv{display:flex;gap:16px;padding:13px 16px;align-items:flex-start}
.${K}kv+.${K}kv{border-top:.5px solid var(--line)}
.${K}kv span{flex:0 0 72px;color:var(--ink2);font-size:15px}
.${K}kv b{flex:1;font:500 15px/1.45 var(--sys);text-align:right;overflow-wrap:anywhere}
.${K}bare{margin:0 16px}
.${K}bare .${K}row{padding-left:4px;padding-right:4px}
.${K}consent{display:flex;gap:10px;align-items:flex-start;margin:14px 16px 0;font-size:13px;color:var(--ink2);line-height:1.5;cursor:pointer}
.${K}consent i{flex:0 0 20px;height:20px;border-radius:50%;border:1.5px solid rgba(255,255,255,.4);display:grid;place-items:center;margin-top:1px;transition:background .2s,border-color .2s}
.${K}consent.on i{background:#0A84FF;border-color:#0A84FF}
.${K}consent i svg{width:12px;height:12px;color:#fff;opacity:0}.${K}consent.on i svg{opacity:1}
.${K}ok{display:flex;flex-direction:column;align-items:center;gap:14px;margin:30px 16px 26px;text-align:center}
.${K}ok .ring{width:76px;height:76px;border-radius:50%;background:rgba(48,209,88,.16);color:#30D158;display:grid;place-items:center;animation:pop .55s var(--spring) both}
@keyframes pop{from{transform:scale(.4);opacity:0}to{transform:none;opacity:1}}
.${K}ok b{font:800 24px var(--sysd)}
.${K}tl{margin:0 16px;padding:16px;border-radius:16px;background:rgba(28,28,30,.72)}
.${K}tli{display:flex;gap:12px;position:relative;padding-bottom:18px}
.${K}tli.last{padding-bottom:0}
.${K}tli i{flex:0 0 12px;height:12px;border-radius:50%;margin-top:4px;background:rgba(255,255,255,.2);position:relative;z-index:1}
.${K}tli:not(.last)::before{content:"";position:absolute;left:5.5px;top:16px;bottom:0;width:1px;background:rgba(255,255,255,.14)}
.${K}tli.done i{background:#30D158}.${K}tli.cur i{background:#FF9F0A;box-shadow:0 0 0 4px rgba(255,159,10,.2)}.${K}tli.bad i{background:#FF453A}
.${K}tli b{display:block;font:600 15px var(--sys)}.${K}tli span{font-size:13px;color:var(--ink2)}
.${K}stcard{margin:0 16px 12px;padding:16px;border-radius:16px;background:rgba(28,28,30,.72)}
.${K}stcard p{margin:8px 0 12px;color:var(--ink2);font-size:13px;line-height:1.5}
.${K}xfer{margin:0 16px 12px;padding:16px;border-radius:16px;background:rgba(255,159,10,.10);border:.5px solid rgba(255,159,10,.3)}
.${K}xfer b{display:block;font:600 15px var(--sys)}.${K}xfer small{color:var(--ink2)}
.${K}xfer .r{display:flex;align-items:center;justify-content:space-between;gap:10px;margin-top:12px}
.${K}chipset{display:flex;flex-wrap:wrap;gap:10px;padding:0 16px 18px}
.${K}chipset button{height:40px;padding:0 16px;border-radius:100px;border:.5px solid rgba(255,255,255,.16);background:rgba(255,255,255,.06);color:var(--ink);font:500 15px var(--sys);cursor:pointer;transition:background .2s,transform .2s var(--spring)}
.${K}chipset button.on{background:#F8F8F8;color:#0A0A0A;border-color:transparent}
.${K}chipset button:active{transform:scale(.94)}
.${K}days{display:grid;grid-template-columns:repeat(7,1fr);gap:8px;padding:0 16px 18px}
.${K}days button{aspect-ratio:1;border-radius:50%;border:0;background:rgba(255,255,255,.08);color:var(--ink);font:600 15px var(--sys);cursor:pointer}
.${K}days button.on{background:#0A84FF;color:#fff}
.${K}times{display:flex;align-items:center;gap:10px;padding:0 16px 22px}
.${K}times label{flex:1;display:flex;flex-direction:column;gap:6px;font-size:13px;color:var(--ink2)}
.${K}times input{height:48px;border-radius:12px;border:0;background:rgba(118,118,128,.24);color:var(--ink);font:600 17px var(--sys);text-align:center;color-scheme:dark}
`;
  if (!document.getElementById('mi-css')) { const st = document.createElement('style'); st.id = 'mi-css'; st.textContent = css; document.head.appendChild(st); }

  const def = P.pages['merchant-intro'];
  if (!def) return;
  Object.assign(def, {
    title: '成为商家', area: '首页', route: '/pages/merchant/apply/index', large: false,
    states: ['normal', 'step1', 'step2', 'step3', 'step4', 'submitting', 'failed', 'success', 'applied', 'rejected', 'approved', 'has-clubs', 'loading', 'error', 'signed-out'],
    refs: {},
    nav: (ctx) => ctx.state === 'normal' ? { clear: true, title: '' } : { title: ['applied', 'rejected', 'approved'].includes(ctx.state) ? '审核状态' : ctx.state === 'success' ? '提交成功' : '' },
    sheets: {
      'mi-industry': () => `${ui.sheetHead ? ui.sheetHead('行业类型') : '<h4>行业类型</h4>'}<div class="small muted" style="margin:-6px 16px 14px;text-align:center">最多选 5 个，第一个会作为主要类型</div><div class="${K}chipset" data-mi-chips>${INDUSTRY.map((t) => `<button class="${M.industry.includes(t) ? 'on' : ''}" data-mi-ind="${t}" aria-pressed="${M.industry.includes(t)}">${t}</button>`).join('')}</div><div class="cta" style="position:static;background:none"><button class="btn primary" data-mi-act="industry-ok">确定</button></div>`,
      'mi-hours': () => `${ui.sheetHead ? ui.sheetHead('设置经营时间') : '<h4>设置经营时间</h4>'}<div class="${K}gt" style="margin-top:4px">经营日<span class="${K}req">*</span></div><div class="${K}days">${DAYS.map((d, i) => `<button class="${M.hours.days[i] ? 'on' : ''}" data-mi-day="${i}" role="checkbox" aria-checked="${M.hours.days[i]}" aria-label="周${d}">${d}</button>`).join('')}</div><div class="${K}gt" style="margin-top:0">营业时段<span class="${K}req">*</span></div><div class="${K}times"><label>开始时间<input type="time" data-mi-t="start" value="${M.hours.start}"></label><span class="muted" style="margin-top:20px">至</span><label>结束时间<input type="time" data-mi-t="end" value="${M.hours.end}"></label></div><div data-mi-herr></div><div class="cta" style="position:static;background:none"><button class="btn primary" data-mi-act="hours-ok">完成</button></div>`,
      'mi-place': () => `${ui.sheetHead ? ui.sheetHead('选择店铺位置', false) : '<h4>选择店铺位置</h4>'}<div class="searchf" style="margin:0 16px 12px">${I('search', 16)}<input placeholder="搜索地址或店名" aria-label="搜索地址"></div><div class="group" style="margin-bottom:18px">${PLACES.map(([n, a]) => ui.cell({ icon: 'pin', title: n, sub: a, on: { 'mi-place': a } })).join('')}</div>`,
      'mi-claim': () => `${ui.sheetHead ? ui.sheetHead('认领已有门店', false) : '<h4>认领已有门店</h4>'}<div class="searchf" style="margin:0 16px 12px">${I('search', 16)}<input placeholder="搜索门店名称" aria-label="搜索门店"></div><div class="group" style="margin-bottom:10px">${ui.cell({ title: '河畔咖啡', sub: '静安区南苏州路 1247 号 · 已有 128 位玩家到访', on: { dialog: { title: '认领「河畔咖啡」？', msg: '提交后需上传营业执照，审核通过即可管理这家门店。', ok: '去认领', then: { state: 'applied' } } } })}${ui.cell({ title: '梧桐书房', sub: '徐汇区武康路 99 号 · 已有 56 位玩家到访', on: { dialog: { title: '认领「梧桐书房」？', msg: '提交后需上传营业执照，审核通过即可管理这家门店。', ok: '去认领', then: { state: 'applied' } } } })}</div><div class="group-foot" style="margin-bottom:22px">找不到你的店？关闭后点「开始入驻」新建。</div>`,
    },
    render: ({ state }) => {
      if (state !== lastState) { if (state === 'normal' || state === 'step1') { if (!['step2', 'step3', 'step4', 'failed', 'submitting'].includes(lastState) || state === 'normal') blank(); } if (['step2', 'step3', 'step4', 'failed', 'submitting', 'success', 'applied', 'rejected', 'approved', 'has-clubs'].includes(state) && !M.name) filled(); lastState = state; }
      if (state === 'loading') return `<div class="pad gap12" style="margin-top:30px;align-items:center;text-align:center">${'<div class="sk" style="height:52px;width:100%"></div>'.repeat(3)}<div class="small muted">正在确认申请资格</div></div>`;
      if (state === 'error') return ui.error({ title: '暂时无法确认申请状态', detail: '网络没连上，检查后重新检查', label: '重新检查' });
      if (state === 'signed-out') return ui.signedOut({ title: '登录后申请商家入驻', detail: '入驻后你的店会出现在附近玩家的地图和主题里' });
      if (state === 'normal') return `<div class="${K}intro"><div class="${K}hero mi-illu" aria-hidden="true">${P.mInfoIllu ? P.mInfoIllu() : ''}</div><div class="t">把你的店\n放进玩家的路线里</div><div class="foot"><button class="btn primary" data-state="step1">开始入驻</button><button class="claim" data-sheet="mi-claim">门店已在城瘾上线？认领已有门店</button></div></div>`;
      const st = stepOf(state);
      if (st) {
        let body = '';
        if (st === 1) body = `<div class="${K}grp">${inRow('name', '店铺名称', '品牌名称', { max: 30 })}${tapRow('industry', '行业类型', M.industry.join('、'), '选择行业', { sheet: 'mi-industry' })}${inRow('phone', '联系电话', '11位手机号', { mode: 'tel', max: 13 })}</div>`;
        else if (st === 2) body = `<div class="${K}grp">${tapRow('address', '店铺地址', M.address, '点击选择位置', { sheet: 'mi-place' })}${tapRow('hours', '经营时间', hoursText(), '点击设置营业日与时段', { sheet: 'mi-hours' })}</div><div class="${K}gt">店铺介绍</div><div class="${K}grp"><textarea class="${K}ta" data-mi="desc" maxlength="200" placeholder="介绍你的品牌、特色产品或服务，让用户快速了解你。" aria-label="店铺介绍">${esc(M.desc)}</textarea><div class="${K}cnt" data-mi-cnt>${M.desc.length} / 200</div></div>`;
        else if (st === 3) body = `<div class="${K}grp"><div class="${K}up"><span style="font:500 15px var(--sys)">营业执照${req}</span><div class="${K}box" role="button" tabindex="0" aria-label="${M.license ? '营业执照，长按更换或删除' : '上传营业执照，必填'}" data-mi-act="license">${M.uploading === 'license' ? '<span class="spin"></span>' : M.license ? `<img src="${M.license}" alt="营业执照">` : I('plus', 26)}</div></div>${err('license')}</div><div class="group-foot" style="margin:6px 32px 0">请拍摄完整、清晰的营业执照正本或副本，信息需与店铺名称一致。</div>
          <div class="${K}gt">品牌形象图（选填）</div><div class="${K}grp"><div class="${K}imgs">${M.brand.map((s, i) => `<div class="${K}box" role="button" tabindex="0" data-mi-act="brand-edit" data-i="${i}" aria-label="品牌形象图 ${i + 1}"><img src="${s}" alt=""></div>`).join('')}${M.uploading === 'brand' ? `<div class="${K}box"><span class="spin"></span></div>` : ''}${M.brand.length < 6 ? `<div class="${K}box" role="button" tabindex="0" data-mi-act="brand-add" aria-label="添加品牌形象图">${I('plus', 26)}</div>` : ''}</div></div><div class="group-foot" style="margin:6px 32px 0">最多 6 张，会展示在你的据点页顶部。</div>`;
        else body = `<div class="${K}grp">${kv('店铺名称', M.name)}${kv('行业类型', M.industry.join('、'))}${kv('联系电话', M.phone)}${kv('店铺地址', M.address)}${kv('营业时间', hoursText())}${kv('店铺介绍', M.desc)}</div>
          ${M.license ? `<div class="${K}gt">营业执照</div><div class="${K}grp" style="padding:12px"><img src="${M.license}" alt="营业执照" style="width:100%;border-radius:8px;display:block"></div>` : ''}
          ${M.brand.length ? `<div class="${K}gt">品牌形象图</div><div class="${K}grp"><div class="${K}imgs">${M.brand.map((s) => `<div class="${K}box" style="border:0"><img src="${s}" alt=""></div>`).join('')}</div></div>` : ''}
          <div class="${K}gt">经营者实名</div><div class="${K}bare">${inRow('realName', '真实姓名', '与身份证一致', { max: 20 })}${inRow('idCard', '身份证号', '18 位', { max: 18 })}</div>
          ${state === 'failed' ? `<div class="banner err" style="margin:16px 16px 0">${I('warn', 16)}<div><b>申请暂未提交</b><div class="small">网络中断，资料已保留，点「重新提交」再试一次。</div></div></div>` : ''}`;
        const can = canNext(st);
        return `<div class="${K}head"><div class="${K}meta"><span>商家入驻</span><span>${st} / 4</span></div><div class="${K}prog" role="progressbar" aria-valuemin="1" aria-valuemax="4" aria-valuenow="${st}" aria-label="商家入驻，第 ${st} 步，共 4 步，${LABEL[st - 1]}">${[1, 2, 3, 4].map((i) => `<i class="${i <= st ? 'on' : ''}"></i>`).join('')}</div><div class="${K}h">${HEAD[st - 1]}</div>${st < 4 ? `<div class="${K}legend">${P.lang && P.lang() === 'en' ? `<span class="${K}req">*</span> Required` : `标 <span class="${K}req">*</span> 的是必填`}</div>` : ''}</div>
          <div class="rise">${body}</div><div style="height:${st === 1 ? 330 : st === 3 ? 60 : 28}px"></div>
          <div class="${st === 4 ? 'dock-legal' : 'cta'}" style="flex-direction:column;gap:8px">${st === 4 ? `<button class="${K}consent legal-pin${M.consent ? ' on' : ''}" role="checkbox" aria-checked="${M.consent}" tabindex="0" data-mi-act="consent"><i>${I('check', 12)}</i><span>${CONSENT}</span></button>${err('consent')}` : ''}${!can && st < 4 ? `<div class="mi-why" role="note">${I('info', 14)}填完带 <b>*</b> 的项目就能继续</div>` : ''}<button class="btn primary${state === 'submitting' ? ' busy' : ''}" data-mi-act="next" aria-disabled="${!can}" style="${can ? '' : 'opacity:.45'}">${state === 'submitting' ? '' : st === 4 ? (state === 'failed' ? '重新提交' : '提交申请') : '继续'}</button></div>`;
      }
      if (state === 'success') return `<div class="${K}ok" role="status"><span class="ring">${I('check', 38)}</span><b>你的申请已提交</b><div class="small muted">资料初审一般 1–3 个工作日，结果会出现在通知中心</div></div>
        <div class="${K}grp">${kv('店铺名称', M.name)}${kv('联系电话', M.phone)}</div><div style="height:12px"></div>
        ${timeline([['提交申请', '已提交', 'done'], ['资料初审', '审核团队审核中', 'cur'], ['资质核验', '等待上一步完成', ''], ['审核结果', '等待上一步完成', '']])}<div style="height:28px"></div>
        <div class="cta"><button class="btn primary" data-tab="home">返回首页</button></div>`;
      const xfer = state === 'has-clubs' ? `<div class="${K}gt" style="margin-top:8px">主理人身份处理</div><div class="${K}xfer"><b>商家账号生效前，须完成俱乐部移交</b><small>仅已生效的俱乐部可移交</small>${[['外滩夜行俱乐部', '已生效', 'green', true], ['苏州河摄影社', '审核中', 'orange', false]].map(([n, s, c, can]) => `<div class="r"><div><b style="font-size:15px">${n}</b><span class="chip ${c}" style="margin-top:4px">${s}</span></div>${can ? `<button class="btn secondary small" ${at({ push: 'club-detail', params: { id: 'c1' } })}>前往移交</button>` : ''}</div>`).join('')}</div>` : '';
      const s = state === 'has-clubs' ? 'applied' : state;
      const chip = s === 'applied' ? '<span class="chip orange">审核中</span>' : s === 'rejected' ? '<span class="chip red">未通过</span>' : '<span class="chip green">已通过</span>';
      const text = s === 'applied' ? '审核团队正在核对你的资料，结果会通过通知告诉你。' : s === 'rejected' ? '营业执照照片不清晰，无法核对统一社会信用代码。请重新拍摄完整、清晰的执照后再提交。' : '你的店已出现在附近玩家的地图上，日常经营请到城瘾商家端完成。';
      const last = s === 'applied' ? ['审核结果', '等待审核完成', ''] : s === 'rejected' ? ['审核结果', '未通过 · 12月12日 10:20', 'bad'] : ['审核结果', '已通过 · 12月12日 10:20', 'done'];
      const action = s === 'rejected' ? `<button class="btn primary" data-state="step1">重新申请</button>` : s === 'approved' ? `<button class="btn primary" data-dialog='{"title":"打开城瘾商家端？","msg":"经营台在商家端里使用，玩家端只展示你的据点。","ok":"打开","then":{"toast":"正在打开商家端"}}'>进入经营台</button>` : `<button class="btn primary" data-tab="home">回到首页</button>`;
      return `${xfer}<div class="${K}gt" style="margin-top:8px">商家入驻申请</div><div class="${K}stcard"><div class="row">${chip}</div><p>${text}</p></div>
        <div class="${K}grp">${kv('店铺名称', M.name)}${kv('联系电话', M.phone)}${kv('店铺地址', M.address)}</div><div style="height:12px"></div>
        ${timeline([['提交申请', '12月11日 21:04', 'done'], ['资料初审', s === 'applied' ? '审核团队审核中' : '已完成', s === 'applied' ? 'cur' : 'done'], last])}<div style="height:28px"></div><div class="cta">${action}</div>`;
    },
    bind: (root, ctx) => {
      const st = stepOf(ctx.state);
      if (ctx.state === 'submitting') setTimeout(() => root.isConnected && P.nav.setState('success'), 1100);
      root.addEventListener('input', (e) => {
        const k = e.target.dataset.mi; if (!k) return;
        M[k] = e.target.value;
        if (k === 'desc') { const c = root.querySelector('[data-mi-cnt]'); if (c) c.textContent = M.desc.length + ' / 200'; }
        if (M.errors[k]) { delete M.errors[k]; }
        const btn = root.querySelector('[data-mi-act="next"]'); if (btn && st) { const can = canNext(st); btn.setAttribute('aria-disabled', String(!can)); btn.style.opacity = can ? '' : '.45'; }
      });
      const pick = (kind, i) => P.openActionSheet({ title: kind === 'license' ? '营业执照' : '品牌形象图', items: [{ t: '拍照', 'mi-pick': kind, i: i == null ? '' : String(i) }, { t: '从相册选择', 'mi-pick': kind, i: i == null ? '' : String(i) }].concat(i != null || (kind === 'license' && M.license) ? [{ t: '删除', destructive: true, 'mi-del': kind, i: i == null ? '' : String(i) }] : []) });
      root.addEventListener('click', (e) => {
        const b = e.target.closest('[data-mi-act]'); if (!b) return;
        const a = b.dataset.miAct;
        if (a === 'next') {
          if (!canNext(st)) { M.errors = missing(st); P.nav.setState(ctx.state); return; }
          M.errors = {};
          P.nav.setState(st === 4 ? 'submitting' : 'step' + (st + 1));
        }
        if (a === 'consent') { M.consent = !M.consent; delete M.errors.consent; P.nav.setState(ctx.state); }
        if (a === 'license') pick('license', null);
        if (a === 'brand-add') pick('brand', null);
        if (a === 'brand-edit') pick('brand', +b.dataset.i);
      });
    },
  });

  /* sheet + action-sheet actions (global handler: sheets live outside the page root) */
  document.addEventListener('click', (e) => {
    const ind = e.target.closest('[data-mi-ind]');
    if (ind) {
      const t = ind.dataset.miInd; const on = M.industry.includes(t);
      if (!on && M.industry.length >= 5) { P.toast('最多选 5 个'); return; }
      M.industry = on ? M.industry.filter((x) => x !== t) : M.industry.concat(t);
      ind.classList.toggle('on', !on); ind.setAttribute('aria-pressed', String(!on)); return;
    }
    const day = e.target.closest('[data-mi-day]');
    if (day) { const i = +day.dataset.miDay; M.hours.days[i] = !M.hours.days[i]; day.classList.toggle('on', M.hours.days[i]); day.setAttribute('aria-checked', String(M.hours.days[i])); return; }
    const act = e.target.closest('[data-mi-act="industry-ok"],[data-mi-act="hours-ok"]');
    if (act) {
      e.stopPropagation();
      if (act.dataset.miAct === 'hours-ok') {
        const s = document.querySelector('[data-mi-t="start"]'); const en = document.querySelector('[data-mi-t="end"]');
        if (s) M.hours.start = s.value; if (en) M.hours.end = en.value;
        const box = document.querySelector('[data-mi-herr]');
        if (!M.hours.days.some(Boolean)) { if (box) box.innerHTML = `<div class="${K}err">${I('warn', 13)}至少选择一个经营日</div>`; return; }
        if (M.hours.end <= M.hours.start) { if (box) box.innerHTML = `<div class="${K}err">${I('warn', 13)}结束时间需晚于开始时间</div>`; return; }
        M.hours.set = true; delete M.errors.hours;
      } else { delete M.errors.industry; }
      P.closeOverlays(); P.nav.setState(lastState); return;
    }
    const place = e.target.closest('[data-mi-place]');
    if (place) { M.address = place.dataset.miPlace; delete M.errors.address; P.closeOverlays(); P.nav.setState(lastState); return; }
    const pk = e.target.closest('[data-mi-pick]');
    if (pk) {
      const kind = pk.dataset.miPick; const i = pk.dataset.i;
      P.closeOverlays();
      // selection step: show the picked photo after a short upload, never insert instantly
      M.uploading = kind; P.nav.setState(lastState);
      setTimeout(() => {
        const src = ['assets/fe-night.jpg', 'assets/shanghai-slice.jpg', 'assets/flavor-tour.jpg', 'assets/heat-escape.jpg', 'assets/midlife-day.jpg', 'assets/treasure-hunter.jpg'][(M.brand.length + 1) % 6];
        if (kind === 'license') { M.license = 'assets/fe-night.jpg'; delete M.errors.license; }
        else if (i !== '') M.brand[+i] = src; else M.brand.push(src);
        M.uploading = ''; P.nav.setState(lastState); P.toast('已上传');
      }, 900);
      return;
    }
    const del = e.target.closest('[data-mi-del]');
    if (del) { const kind = del.dataset.miDel; if (kind === 'license') M.license = ''; else M.brand.splice(+del.dataset.i, 1); P.closeOverlays(); P.nav.setState(lastState); P.toast('已删除'); }
  });
})(window.Proto);
