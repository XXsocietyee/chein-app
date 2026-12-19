/* Member lane · 未成年模式 / 监护授权 — 12-19 owner v4 alignment (cloud-1219 proto-v4-align, lane F6).
   NEW: neither the prototype nor the mini-program has an age gate or a guardian flow. The mini-program's 用户服务协议 §十
   says 「城瘾暂不面向未成年人提供注册和使用服务」 and pages/topic/index/index.js only notes that 未成年夜间 rules run on the
   server (/api/orient/safety/check, a neutral one-line refusal). The owner's v4 prototype (2026-10-27) asks instead for:
   age from the birth date (unknown ≠ adult) → 未满 18 周岁 goes to the guardian flow, not a dead end → the guardian
   generates an invite code (needs the child's birth date) → the child confirms and sees what is authorised (姓名 + 手机号,
   used for sign-up) → both see the active record. Checkout (下单付款) needs no guardian authorisation.
   Pages: age-gate (after login), minor-mode (settings → 未成年模式 hub), guardian-auth (guardian + child sides). */
(function (P) {
  'use strict';
  const { ui } = P;
  const esc = P.esc;
  const I = P.icon;
  const L = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh);
  const TODAY = [2026, 12, 19];
  const MN = (P.minor = P.minor || { birth: [2010, 6, 15], child: [2011, 3, 8], childName: '小柚', code: 'K7Q2M9' });
  const age = (b) => { let a = TODAY[0] - b[0]; if (TODAY[1] < b[1] || (TODAY[1] === b[1] && TODAY[2] < b[2])) a -= 1; return a; };
  const fmt = (b) => L(`${b[0]}年${b[1]}月${b[2]}日`, `${b[0]}-${String(b[1]).padStart(2, '0')}-${String(b[2]).padStart(2, '0')}`);
  const ageLine = (b) => { const a = age(b); return a >= 18 ? L(`${a} 周岁 · 已满 18 周岁`, `${a} years old · 18 or over`) : L(`${a} 周岁 · 未满 18 周岁`, `${a} years old · under 18`); };
  const until18 = (b) => fmt([b[0] + 18, b[1], b[2]]);
  const J = (o) => esc(JSON.stringify(o));

  /* styles (scoped .mn-) — R5 owner-1219f: the wheel sits inside an inset-grouped Form row (DatePicker .wheel),
     rows are LabeledContent, status is dot + word; rules live behind a 规则 row (sheet), not as grey paragraphs. */
  if (!document.getElementById('mn-1219c-css')) {
    const st = document.createElement('style'); st.id = 'mn-1219c-css';
    st.textContent = `
.mn-form{margin:0 20px;background:var(--card,#231D17);border-radius:26px;overflow:hidden}
.mn-wheel{display:flex;height:216px;position:relative;margin:0 8px;-webkit-mask-image:linear-gradient(transparent,#000 30%,#000 70%,transparent);mask-image:linear-gradient(transparent,#000 30%,#000 70%,transparent)}
.mn-wheel::before{content:"";position:absolute;left:0;right:0;top:90px;height:36px;border-radius:10px;background:rgba(242,235,223,.09);pointer-events:none}
.mn-wcol{flex:1;overflow-y:auto;scroll-snap-type:y mandatory;padding:90px 0;scrollbar-width:none;overscroll-behavior:contain}
.mn-wcol::-webkit-scrollbar{display:none}
.mn-wcol>div{height:36px;line-height:36px;text-align:center;font:400 21px var(--sys);color:var(--ink3);scroll-snap-align:start;cursor:pointer}
.mn-wcol>div.on{color:var(--ink)}
.mn-frow{display:flex;align-items:center;justify-content:space-between;gap:12px;min-height:56px;padding:12px 18px;position:relative;font-size:17px}
.mn-frow+.mn-frow::before,.mn-wheel+.mn-frow::before{content:"";position:absolute;top:0;left:18px;right:0;border-top:.5px solid var(--line)}
.mn-frow>span:first-child{color:var(--ink)}.mn-frow>span:last-child{color:var(--ink2);text-align:right}
.mn-frow input{flex:1;min-width:0;background:none;border:0;outline:none;color:var(--ink2);font:400 17px var(--sys);text-align:right}
.mn-age.minor{color:#E8B65A!important}
.mn-otp{margin:12px 20px 0}.mn-otp-h{margin:14px 0 0;font-size:13px;color:var(--ink3);text-align:center}.mn-otp-h.err{color:#FF8A7F}
.mn-code-c7{display:grid;grid-template-columns:repeat(6,1fr);gap:8px;margin:2px 0 6px}
.mn-codecard{margin:0 20px;background:var(--card,#231D17);border-radius:26px;padding:22px 18px 14px;display:flex;flex-direction:column;gap:6px}
.mn-codecard .c7-oc{font:700 28px var(--sysd);height:58px}
.mn-res{display:flex;flex-direction:column;align-items:center;text-align:center;gap:10px;padding:18px 20px 8px}
.mn-res .r5-moment{font-size:28px}
.mn-who{display:flex;flex-direction:column;align-items:center;gap:8px;padding:8px 20px 4px;text-align:center}
.mn-who .av{width:76px;height:76px;border-radius:50%;display:grid;place-items:center;background:#3A3129;color:var(--ink);font:700 30px var(--sysd)}
.mn-who b{font:700 22px var(--sysd)}.mn-who span{color:var(--ink2);font-size:15px}
.mn-seg{margin:0 20px!important}
.mn-pad-dock{height:200px}
.r5a .dock-legal .btn.line{border-color:rgba(242,235,223,.18);color:var(--ink)}
`;
    document.head.appendChild(st);
  }

  const wheel = (key, b) => {
    const col = (k, from, to, sel, unit) => { let h = ''; for (let v = from; v <= to; v++) h += `<div data-v="${v}"${v === sel ? ' class="on"' : ''}>${v}${unit}</div>`; return `<div class="mn-wcol" data-mn-col="${k}" aria-label="${esc(k)}">${h}</div>`; };
    return `<div class="mn-wheel" data-mn-wheel="${key}" role="group" aria-label="${esc(L('出生日期', 'Date of birth'))}">${col('y', 1950, 2026, b[0], L('年', ''))}${col('m', 1, 12, b[1], L('月', ''))}${col('d', 1, 31, b[2], L('日', ''))}</div>`;
  };
  /* wire a wheel: snap to the stored value, read selection on scroll end, call onChange([y,m,d]) */
  const bindWheel = (root, key, store, onChange) => {
    const w = root.querySelector(`[data-mn-wheel="${key}"]`); if (!w) return;
    const cols = { y: 0, m: 1, d: 2 };
    w.querySelectorAll('.mn-wcol').forEach((c) => {
      const rows = [...c.children]; const i0 = cols[c.dataset.mnCol];
      const on = c.querySelector('.on') || rows[0];
      requestAnimationFrame(() => { c.scrollTop = on.offsetTop - 90; });
      let tm;
      c.addEventListener('scroll', () => { clearTimeout(tm); tm = setTimeout(() => { const i = Math.max(0, Math.min(rows.length - 1, Math.round(c.scrollTop / 36))); rows.forEach((r, k) => r.classList.toggle('on', k === i)); store[i0] = +rows[i].dataset.v; onChange(store); }, 80); });
      rows.forEach((r) => r.addEventListener('click', () => c.scrollTo({ top: r.offsetTop - 90, behavior: 'smooth' })));
    });
  };
  const R = P.r5;
  // §7 · kobra Item (dot + word), NATIVE §2 LabeledContent / Label rows — what the guardian authorises, as rows not prose
  const authList = (title) => R.list([
    { icon: 'person', tint: '#1F6E5A', title: L('姓名', 'Name'), sub: L('用于报名', 'For sign-up') },
    { icon: 'phone', tint: '#1F6E5A', title: L('手机号', 'Phone number'), sub: L('用于报名', 'For sign-up') },
    { icon: 'lock', tint: '#4A3F35', title: L('不包括', 'Not included'), sub: L('位置、照片、聊天、付款', 'Location, photos, chats, payment') },
  ], { title });
  // policy text lives behind a 规则 row → sheet (DESIGN-STANDARD §1)
  const rulesRow = () => `<div class="r5-gap"></div>${R.list([{ icon: 'info', tint: '#4A3F35', title: L('规则', 'Rules'), on: { sheet: 'rules' } }])}`;
  const RULES = () => [
    [L('按出生日期算年龄', 'Age comes from the date of birth'), L('没有出生日期不按成年人处理', 'No date of birth = not treated as adult')],
    [L('未满 18 岁报名需授权一次', 'Under 18: authorise once to sign up'), L('姓名 + 手机号，仅用于报名', 'Name + phone, for sign-up only')],
    [L('下单付款不需要授权', 'Checkout needs no authorisation'), ''],
    [L('满 18 周岁当天自动结束', 'Ends on the 18th birthday'), ''],
    [L('夜间等规则由服务端检查', 'Night-time rules are checked by the server'), L('不符合时只提示一句', 'One-line notice when they apply')],
  ];
  const rulesSheet = () => `<h4>${L('规则', 'Rules')}</h4>${R.list(RULES().map(([t, sub]) => ({ icon: 'check', tint: '#4A3F35', title: t, sub })), { cls: 'plain' })}<div style="height:24px"></div>`;
  const statusRow = (k, tone, word) => `<div class="mn-frow"><span>${k}</span><span>${R.badge(R.tone[tone], word)}</span></div>`;
  const kvRow = (k, v, cls) => `<div class="mn-frow"><span>${k}</span><span${cls ? ` class="${cls}"` : ''}>${v}</span></div>`;
  const dock = (inner) => `<div class="mn-pad-dock"></div><div class="dock-legal">${inner}</div>`;

  /* ============ age-gate · after login (new) ============ class S (NATIVE-RULES §0: age gate = system Form) */
  P.page({
    id: 'age-gate', title: '确认年龄', area: '我的', route: null,
    states: ['normal', 'adult', 'minor', 'unknown', 'submitting', 'error'],
    nav: { title: '' },
    sheets: { rules: rulesSheet },
    render: ({ state }) => {
      const head = `<div class="lt">${L('你的生日', 'Your birthday')}</div><div class="subtitle">${L('决定报名是否需要监护人授权', 'Decides if sign-up needs a guardian')}</div>`;
      if (state === 'adult') {
        const b = age(MN.birth) >= 18 ? MN.birth : [2000, 5, 1];
        return `<div class="mn-res">${R.seal('成', { z: 72, rot: -5, jade: true, drop: true })}<h1 class="r5-moment">${L('已满 18 周岁', '18 or over')}</h1><p class="r5-sub">${L('可以直接报名、下单和组队', 'Sign up, check out and join teams directly')}</p></div>
          <div class="r5-gap"></div><div class="mn-form">${kvRow(L('出生日期', 'Date of birth'), fmt(b))}${kvRow(L('年龄', 'Age'), L(`${age(b)} 周岁`, `${age(b)}`))}</div>
          ${dock(`<button class="btn primary" data-tab="me">${L('完成', 'Done')}</button><button class="btn line" data-state="normal">${L('改出生日期', 'Change date of birth')}</button>`)}`;
      }
      if (state === 'minor') {
        const b = age(MN.birth) < 18 ? MN.birth : [2010, 6, 15];
        return `<div class="mn-res">${R.seal('少', { z: 72, rot: 4, drop: true })}<h1 class="r5-moment">${L('未满 18 周岁', 'Under 18')}</h1><p class="r5-sub">${L('报名前请监护人授权一次', 'A guardian authorises once before sign-up')}</p></div>
          <div class="r5-gap"></div><div class="mn-form">${kvRow(L('年龄', 'Age'), L(`${age(b)} 周岁`, `${age(b)} years old`))}${statusRow(L('浏览、收藏、下单', 'Browse, save, check out'), 'ok', L('可以', 'Allowed'))}${statusRow(L('报名活动', 'Event sign-up'), 'wait', L('需授权', 'Needs authorisation'))}</div>
          ${authList(L('监护人会授权', 'What the guardian authorises'))}
          ${R.sec(L('怎么授权', 'How it works'))}${R.tl([
            { st: 'todo', t: L('监护人生成邀请码', 'Guardian creates a code'), sub: L('设置 → 未成年模式 → 我是监护人', 'Settings → Minor mode → I’m a guardian') },
            { st: 'todo', t: L('你输入邀请码并确认', 'You enter it and confirm') },
            { st: 'todo', t: L('双方都能看到授权记录', 'Both see the record') },
          ])}${rulesRow()}
          ${dock(`<button class="btn primary" data-push="guardian-auth" data-pstate="child-enter">${L('我已拿到邀请码', 'I have an invite code')}</button><button class="btn secondary" data-asheet='${J({ title: L('发给监护人', 'Send to your guardian'), items: [{ t: L('发给微信好友', 'Send to a WeChat friend'), toast: L('已打开微信', 'WeChat opened') }, { t: L('复制说明', 'Copy instructions'), toast: L('已复制', 'Copied') }] })}'>${L('请监护人授权', 'Ask a guardian')}</button><button class="btn line" data-tab="home">${L('先逛逛', 'Browse for now')}</button>`)}`;
      }
      if (state === 'unknown') return `<div class="mn-res">${R.seal('?', { z: 72, off: true })}<h1 class="r5-moment">${L('还没确认年龄', 'Age not confirmed')}</h1><p class="r5-sub">${L('不按成年人处理', 'Not treated as an adult')}</p></div>
        <div class="r5-gap"></div><div class="mn-form">${statusRow(L('浏览、下单', 'Browse, check out'), 'ok', L('可以', 'Allowed'))}${statusRow(L('报名活动', 'Event sign-up'), 'wait', L('先填出生日期', 'Add date of birth first'))}</div>${rulesRow()}
        ${dock(`<button class="btn primary" data-state="normal">${L('填写出生日期', 'Add date of birth')}</button><button class="btn line" data-tab="home">${L('先逛逛', 'Browse for now')}</button>`)}`;
      const busy = state === 'submitting';
      const minor = age(MN.birth) < 18;
      return `${head}${state === 'error' ? `<div class="banner err">${I('wifioff', 16)}<span>${L('没保存成功，请重试', 'Couldn’t save. Please try again')}</span></div>` : ''}
        <div class="group-title">${L('出生日期', 'Date of birth')}</div><div class="mn-form">${wheel('me', MN.birth)}<div class="mn-frow"><span>${L('年龄', 'Age')}</span><span class="mn-age${minor ? ' minor' : ''}" data-mn-age aria-live="polite">${ageLine(MN.birth)}</span></div></div>
        <div class="group-foot">${L('仅用于计算年龄，不对外展示', 'Only used for your age, never shown')}</div>${dock(`<button class="btn primary${busy ? ' busy' : ''}" data-mn-confirm data-busy data-busy-then='${J({ state: minor ? 'minor' : 'adult' })}'>${busy ? '' : L('确认', 'Confirm')}</button><button class="btn line" data-state="unknown">${L('暂不填写', 'Not now')}</button>`)}`;
    },
    bind: (root, { state }) => {
      if (state !== 'normal' && state !== 'error') return;
      bindWheel(root, 'me', MN.birth, (b) => {
        const el = root.querySelector('[data-mn-age]'); if (el) { el.textContent = ageLine(b); el.classList.toggle('minor', age(b) < 18); }
        const btn = root.querySelector('[data-mn-confirm]'); if (btn) btn.dataset.busyThen = JSON.stringify({ state: age(b) >= 18 ? 'adult' : 'minor' });
      });
    },
  });

  /* ============ minor-mode · settings → 未成年模式 (new) ============ class S (Settings sub-page, inset-grouped Form) */
  P.page({
    id: 'minor-mode', title: '未成年模式', area: '我的', route: null,
    states: ['normal', 'minor', 'minor-none', 'unknown', 'loading'],
    nav: { title: '' },
    sheets: { rules: rulesSheet },
    render: ({ state }) => {
      const head = `<div class="lt">${L('未成年模式', 'Minor mode')}</div>`;
      if (state === 'loading') return head + ui.skeleton('list');
      let me;
      if (state === 'minor') me = R.list([
        { icon: 'person', tint: '#B8281F', title: L('授权中', 'Authorised'), badge: ['ok', L('生效', 'Active')], sub: L(`${age(MN.child)} 周岁`, `${age(MN.child)} years old`), chev: false },
        { icon: 'people', tint: '#1F6E5A', title: L('监护人', 'Guardian'), sub: L('王** · 父母', 'Wang** · parent'), on: { push: 'guardian-auth', pstate: 'child-active' } },
      ], { title: L('我', 'Me') });
      else if (state === 'minor-none') me = R.list([
        { icon: 'person', tint: '#B8281F', title: L('未满 18 周岁', 'Under 18'), badge: ['wait', L('报名前需授权', 'Needed to sign up')] },
        { icon: 'qr', tint: '#1F6E5A', title: L('输入邀请码', 'Enter invite code'), on: { push: 'guardian-auth', pstate: 'child-enter' } },
      ], { title: L('我', 'Me') });
      else if (state === 'unknown') me = R.list([
        { icon: 'person', tint: '#4A3F35', title: L('还没确认年龄', 'Age not confirmed'), badge: ['off', L('不按成年人处理', 'Not treated as adult')] },
        { icon: 'calendar', tint: '#1F6E5A', title: L('填写出生日期', 'Add date of birth'), on: { push: 'age-gate' } },
      ], { title: L('我', 'Me') });
      else me = R.list([
        { icon: 'person', tint: '#4A3F35', title: L('已满 18 周岁', '18 or over'), badge: ['off', L('未开启', 'Off')] },
        { icon: 'calendar', tint: '#1F6E5A', title: L('改出生日期', 'Change date of birth'), on: { push: 'age-gate' } },
      ], { title: L('我', 'Me') });
      const guardian = R.list([
        { icon: 'people', tint: '#B8281F', title: L('我是监护人', 'I’m a guardian'), sub: L('生成邀请码、查看、撤销', 'Create a code, view, revoke'), on: { push: 'guardian-auth', pstate: 'guardian' } },
        { icon: 'check', tint: '#1F6E5A', title: L('我授权的孩子', 'Children I authorised'), value: '1', on: { push: 'guardian-auth', pstate: 'guardian-active' } },
      ], { title: L('监护人', 'Guardian') });
      return `${head}${me}${guardian}${rulesRow()}<div style="height:60px"></div>`;
    },
  });

  /* ============ guardian-auth · guardian + child sides (new) ============ class S (forms; steps advance in place) */
  const record = (who) => `<div class="mn-who">${R.seal('护', { z: 64, rot: -4, drop: true })}<b>${esc(L(MN.childName, 'Xiaoyou'))}</b><span>${R.badge(R.tone.ok, L('授权中', 'Active'))}</span></div>
    <div class="group-title">${L('授权记录', 'Record')}</div><div class="mn-form">
      ${kvRow(L('年龄', 'Age'), L(`${age(MN.child)} 周岁`, `${age(MN.child)} years old`))}
      ${kvRow(L('出生日期', 'Date of birth'), fmt(MN.child))}
      ${kvRow(L('监护人', 'Guardian'), who === 'guardian' ? L('你 · 父母', 'You · parent') : L('王** · 父母', 'Wang** · parent'))}
      ${kvRow(L('生效', 'Since'), L('12月19日 12:06', 'Dec 19, 12:06'))}
      ${kvRow(L('自动结束', 'Ends'), until18(MN.child))}</div>
    ${authList(L('授权内容', 'What is authorised'))}${rulesRow()}`;
  P.page({
    id: 'guardian-auth', title: '监护授权', area: '我的', route: null,
    states: ['guardian', 'guardian-code', 'guardian-active', 'child-enter', 'code-invalid', 'child-confirm', 'child-active', 'revoked', 'loading', 'signed-out'],
    nav: { title: '' },
    sheets: { rules: rulesSheet },
    render: ({ state }) => {
      const head = (t, s) => `<div class="lt">${t}</div>${s ? `<div class="subtitle">${s}</div>` : ''}`;
      if (state === 'loading') return head(L('监护授权', 'Guardian authorisation')) + ui.skeleton('detail');
      if (state === 'signed-out') return head(L('监护授权', 'Guardian authorisation')) + ui.signedOut({ detail: L('登录后生成或输入邀请码', 'Sign in to create or enter a code') });
      if (state === 'guardian') {
        const ok = age(MN.child) < 18;
        return `${head(L('为孩子授权', 'Authorise your child'), L('孩子输入并确认后生效', 'Takes effect once your child confirms'))}
          <div class="mn-form"><label class="mn-frow"><span>${L('称呼', 'Name')}</span><input data-mn-name value="${esc(L(MN.childName, 'Xiaoyou'))}" maxlength="12" aria-label="${esc(L('孩子的称呼', 'Child’s name'))}"></label></div>
          <div class="group-title">${L('孩子的出生日期', 'Child’s date of birth')}</div><div class="mn-form">${wheel('child', MN.child)}<div class="mn-frow"><span>${L('年龄', 'Age')}</span><span class="mn-age${ok ? ' minor' : ''}" data-mn-cage aria-live="polite">${ok ? ageLine(MN.child) : L(`${age(MN.child)} 周岁 · 不需要授权`, `${age(MN.child)} · no authorisation needed`)}</span></div></div>
          <div class="group-title">${L('关系', 'Relationship')}</div><div class="seg cyt cyt-segmented mn-seg" data-seg role="radiogroup"><span class="thumb"></span><button class="sel" role="radio" aria-checked="true" data-mn-rel>${L('父母', 'Parent')}</button><button role="radio" aria-checked="false" data-mn-rel>${L('其他监护人', 'Other guardian')}</button></div>
          ${authList(L('孩子确认后，你授权', 'Once confirmed, you authorise'))}${rulesRow()}
          ${dock(`<button class="btn primary" data-mn-gen data-busy data-busy-then='${J({ state: 'guardian-code' })}'${ok ? '' : ' disabled aria-disabled="true"'}>${L('生成邀请码', 'Create invite code')}</button>`)}`;
      }
      if (state === 'guardian-code') return `${head(L('邀请码', 'Invite code'), L('孩子在未成年模式里输入', 'Your child enters it in Minor mode'))}
        <div class="mn-codecard"><div class="mn-code-c7" aria-label="${esc(L('邀请码', 'Invite code'))}">${String(MN.code).split('').map((c) => `<span class="c7-oc fill">${c}</span>`).join('')}</div><div class="r5-gf" style="margin:6px 0 0;text-align:center">${L('24 小时内有效 · 只能用一次', 'Valid 24 hours · single use')}</div></div>
        <div class="r5-gap"></div><div class="mn-form">${kvRow(L('孩子', 'Child'), `${esc(L(MN.childName, 'Xiaoyou'))} · ${fmt(MN.child)}`)}${statusRow(L('状态', 'Status'), 'wait', L('等待孩子确认', 'Waiting for your child'))}</div>
        <div class="r5-gap"></div>${R.list([
          { icon: 'share', tint: '#B8281F', title: L('发给孩子', 'Send to your child'), on: { asheet: { title: L('发给孩子', 'Send to your child'), items: [{ t: L('发给微信好友', 'Send to a WeChat friend'), toast: L('已打开微信', 'WeChat opened') }, { t: L('复制邀请码', 'Copy code'), toast: L('已复制', 'Copied') }] } } },
          { icon: 'clock', tint: '#4A3F35', title: L('重新生成', 'Create a new code'), sub: L('旧码会失效', 'The old code stops working'), on: { toast: L('已重新生成', 'New code created') } },
          { icon: 'check', tint: '#1F6E5A', title: L('孩子已确认', 'Child confirmed'), on: { state: 'guardian-active' } },
        ])}<div style="height:60px"></div>`;
      if (state === 'guardian-active') return `${head(L('授权记录', 'Authorisation record'))}${record('guardian')}
        ${dock(`<button class="btn danger" data-dialog='${J({ title: L('撤销监护授权？', 'Revoke the authorisation?'), msg: L('孩子报名需要重新授权；已报名的活动和订单不受影响。', 'Your child will need a new authorisation to sign up. Existing sign-ups and orders are not affected.'), ok: L('撤销', 'Revoke'), danger: true, then: { state: 'revoked' } })}'>${L('撤销授权', 'Revoke')}</button>`)}`;
      if (state === 'child-enter' || state === 'code-invalid') {
        const bad = state === 'code-invalid';
        // §7 · kobra Input OTP / affectui OTP Input — six cells, caret on the active cell, shake + red on an invalid code
        return `${head(L('输入邀请码', 'Enter invite code'), L('监护人发给你的 6 位码', 'The 6-character code from your guardian'))}
          <div class="mn-otp">${P.c7.otp(6, { mode: 'text', value: bad ? 'K7Q2M0' : '', error: bad, label: L('邀请码', 'Invite code') })}<p class="mn-otp-h${bad ? ' err' : ''}">${bad ? L('邀请码无效或已过期', 'Invalid or expired code') : L('24 小时内有效', 'Valid for 24 hours')}</p></div>
          ${dock(`<button class="btn primary" data-busy data-busy-then='${J({ state: 'child-confirm' })}'>${L('下一步', 'Next')}</button><button class="link small" data-state="code-invalid">${L('邀请码不对', 'Wrong code')}</button>`)}`;
      }
      // child-confirm — reads like an invitation: who is asking (Approval Card / Permission Request, affectui)
      if (state === 'child-confirm') return `<div class="mn-who" style="padding-top:12px"><span class="av">${L('王', 'W')}</span><b>${L('王** 想为你授权', 'Wang** wants to authorise you')}</b><span>${L('父母 · 138****0000', 'Parent · 138****0000')}</span></div>
        <div class="r5-gap"></div><div class="mn-form">${kvRow(L('你的出生日期', 'Your date of birth'), fmt(MN.child))}${kvRow(L('年龄', 'Age'), L(`${age(MN.child)} 周岁`, `${age(MN.child)}`))}</div>
        ${authList(L('授权内容', 'What is authorised'))}${rulesRow()}
        ${dock(`<button class="btn primary" data-busy data-busy-then='${J({ state: 'child-active' })}'>${L('确认授权', 'Confirm')}</button><button class="btn line" data-dialog='${J({ title: L('不是你的监护人？', 'Not your guardian?'), msg: L('这个邀请码不会生效。请让监护人重新生成。', 'This code won’t be used. Ask your guardian for a new one.'), ok: L('不确认', 'Don’t confirm'), danger: true, then: { state: 'child-enter' } })}'>${L('不是我的监护人', 'Not my guardian')}</button>`)}`;
      if (state === 'child-active') return `${head(L('授权记录', 'Authorisation record'))}${record('child')}
        ${dock(`<button class="btn primary" data-tab="home">${L('去逛逛活动', 'Browse events')}</button>`)}`;
      // revoked
      return `<div class="mn-who" style="padding-top:12px">${R.seal('护', { z: 64, off: true })}<b>${L('授权已撤销', 'Authorisation revoked')}</b><span>${R.badge(R.tone.off, L('已撤销', 'Revoked'))}</span></div>
        <div class="r5-gap"></div><div class="mn-form">${kvRow(L('未成年人', 'Minor'), esc(L(MN.childName, 'Xiaoyou')))}${kvRow(L('撤销时间', 'Revoked'), L('12月19日 12:20', 'Dec 19, 12:20'))}${statusRow(L('已报名的活动和订单', 'Existing sign-ups and orders'), 'ok', L('不受影响', 'Not affected'))}</div>
        ${dock(`<button class="btn primary" data-state="guardian">${L('重新生成邀请码', 'Create a new code')}</button>`)}`;
    },
    bind: (root, { state }) => {
      if (state === 'guardian') {
        bindWheel(root, 'child', MN.child, (b) => {
          const ok = age(b) < 18; const el = root.querySelector('[data-mn-cage]');
          if (el) { el.textContent = ok ? ageLine(b) : L(`${age(b)} 周岁 · 不需要授权`, `${age(b)} · no authorisation needed`); el.classList.toggle('minor', ok); }
          const g = root.querySelector('[data-mn-gen]'); if (g) { g.disabled = !ok; g.setAttribute('aria-disabled', String(!ok)); }
        });
        const nm = root.querySelector('[data-mn-name]'); if (nm) nm.addEventListener('input', () => { MN.childName = nm.value.trim() || '小柚'; });
        root.querySelectorAll('[data-mn-rel]').forEach((b) => b.addEventListener('click', () => root.querySelectorAll('[data-mn-rel]').forEach((x) => { const on = x === b; x.classList.toggle('on', on); x.setAttribute('aria-checked', String(on)); })));
      }
      const ci = root.querySelector('[data-mn-code]'); if (ci) ci.addEventListener('input', () => { ci.value = ci.value.toUpperCase().replace(/[^A-Z0-9]/g, ''); });
    },
  });
  const IDS = ['age-gate', 'minor-mode', 'guardian-auth'];
  // seal glyphs are content (DESIGN-DIRECTION §4), never machine-translated
  const noTr = (h) => (typeof h === 'string' ? h.replace(/<span class="r5-seal/g, '<span translate="no" data-no-tr class="r5-seal') : h);
  IDS.forEach((id) => { const d = P.pages[id]; if (!d) return; const r = d.render; d.render = (c) => noTr(r(c));
    Object.keys(d.sheets || {}).forEach((k) => { const f = d.sheets[k]; d.sheets[k] = (c) => { const x = f(c); return x && x.html ? Object.assign({}, x, { html: noTr(x.html) }) : noTr(x); }; }); });
})(window.Proto);
