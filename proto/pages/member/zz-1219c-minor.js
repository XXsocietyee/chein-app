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

  /* styles (scoped .mn-) */
  if (!document.getElementById('mn-1219c-css')) {
    const st = document.createElement('style'); st.id = 'mn-1219c-css';
    st.textContent = `
.mn-wheel{display:flex;height:216px;position:relative;margin:0 16px 8px;-webkit-mask-image:linear-gradient(transparent,#000 30%,#000 70%,transparent);mask-image:linear-gradient(transparent,#000 30%,#000 70%,transparent)}
.mn-wheel::before{content:"";position:absolute;left:0;right:0;top:90px;height:36px;border-radius:8px;background:rgba(118,118,128,.24);pointer-events:none}
.mn-wcol{flex:1;overflow-y:auto;scroll-snap-type:y mandatory;padding:90px 0;scrollbar-width:none;overscroll-behavior:contain}
.mn-wcol::-webkit-scrollbar{display:none}
.mn-wcol>div{height:36px;line-height:36px;text-align:center;font:400 20px var(--sys);color:var(--ink3);scroll-snap-align:start;cursor:pointer}
.mn-wcol>div.on{color:var(--ink)}
.mn-age{margin:0 16px 14px;text-align:center;font:600 15px var(--sys);color:var(--ink2)}
.mn-age.minor{color:#FFB340}
.mn-card{margin:0 16px 12px;padding:16px;border-radius:var(--r-12,12px);background:var(--elev,#1C1C1E);display:flex;flex-direction:column;gap:10px}
.mn-card h5{margin:0;font:600 17px var(--sys);display:flex;align-items:center;gap:8px}
.mn-row{display:flex;justify-content:space-between;gap:12px;font-size:15px}
.mn-row span:first-child{color:var(--ink2);flex:0 0 auto}.mn-row span:last-child{text-align:right;min-width:0;overflow-wrap:anywhere}
.mn-code{font:700 40px/1.1 var(--sysd);letter-spacing:8px;text-align:center;margin:6px 0 2px}
.mn-code-c7{display:grid;grid-template-columns:repeat(6,1fr);gap:8px;margin:4px 0 10px}.mn-otp{margin:8px 20px 0}.mn-otp-h{margin:12px 0 0;font-size:13px;color:var(--ink3);text-align:center}.mn-otp-h.err{color:#FF453A}
.mn-pill{display:inline-flex;align-items:center;gap:4px;padding:3px 10px;border-radius:999px;font:600 13px var(--sys);background:rgba(48,209,88,.16);color:#30D158}
.mn-pill.wait{background:rgba(255,159,10,.16);color:#FFB340}.mn-pill.off{background:rgba(142,142,147,.2);color:#AEAEB2}
.mn-list{margin:0;padding:0;list-style:none;display:flex;flex-direction:column;gap:8px;font-size:15px}
.mn-list li{display:flex;gap:8px;align-items:flex-start}.mn-list li svg{flex:0 0 auto;margin-top:2px}
.mn-note{margin:0 20px 12px;font-size:13px;color:var(--ink3);line-height:1.45}
.mn-chips{display:flex;gap:8px;margin:0 16px 14px;flex-wrap:wrap}
.mn-chips button{border:0;border-radius:999px;padding:8px 14px;background:rgba(255,255,255,.08);color:var(--ink);font:500 15px var(--sys);cursor:pointer}
.mn-chips button.on{background:#F8F8F8;color:#0A0A0A}
.mn-pad-dock{height:220px}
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
  const authList = () => `<ul class="mn-list">
      <li>${I('check', 16)}<span>${L('姓名 — 用于报名', 'Name — for sign-up')}</span></li>
      <li>${I('check', 16)}<span>${L('手机号 — 用于报名', 'Phone number — for sign-up')}</span></li>
      <li>${I('xmark', 16)}<span class="muted">${L('不包括位置、照片、聊天记录和付款', 'Not included: location, photos, chats or payment')}</span></li></ul>`;
  const ruleNote = () => `<p class="mn-note">${L('下单付款不需要监护授权；报名时才用到授权的姓名和手机号。夜间等平台规则由服务端检查，不符合时只提示一句。', 'Checkout needs no guardian authorisation; the authorised name and phone are only used for sign-up. Night-time and other platform rules are checked by the server, with a one-line notice when they apply.')}</p>`;

  /* ============ age-gate · after login (new) ============ */
  P.page({
    id: 'age-gate', title: '确认年龄', area: '我的', route: null,
    states: ['normal', 'adult', 'minor', 'unknown', 'submitting', 'error'],
    nav: { title: '' },
    render: ({ state }) => {
      const head = `<div class="lt">${L('确认你的年龄', 'Confirm your age')}</div><div class="subtitle">${L('城瘾按出生日期计算年龄，用来决定报名时是否需要监护人授权。', 'CHEIN works out your age from your date of birth. It decides whether sign-up needs a guardian’s authorisation.')}</div>`;
      if (state === 'adult') return `${head}<div class="mn-card"><h5>${I('ok', 20)}${L('已满 18 周岁', '18 or over')}</h5><div class="mn-row"><span>${L('出生日期', 'Date of birth')}</span><span>${(age(MN.birth) >= 18 ? fmt(MN.birth) : fmt([2000, 5, 1]))}</span></div><p class="small muted" style="margin:0">${L('可以直接报名、下单和组队。', 'You can sign up, check out and join teams directly.')}</p></div>
        <div class="mn-pad-dock"></div><div class="dock-legal"><button class="btn primary" data-tab="me">${L('完成', 'Done')}</button><button class="btn line" data-state="normal">${L('改出生日期', 'Change date of birth')}</button></div>`;
      if (state === 'minor') {
        const b = age(MN.birth) < 18 ? MN.birth : [2010, 6, 15];
        return `${head}<div class="mn-card"><h5>${I('info', 20)}${L('未满 18 周岁', 'Under 18')}</h5><div class="mn-row"><span>${L('按出生日期', 'From date of birth')}</span><span>${L(`${age(b)} 周岁`, `${age(b)} years old`)}</span></div>
          <p class="small muted" style="margin:0">${L('你可以继续浏览、收藏和下单。报名活动前，需要监护人授权一次。', 'You can keep browsing, saving and checking out. Before signing up for an event, a guardian needs to authorise once.')}</p></div>
          <div class="group-title">${L('监护人会授权', 'What the guardian authorises')}</div><div class="mn-card">${authList()}</div>
          <div class="group-title">${L('怎么授权', 'How it works')}</div>
          <div class="group">${ui.cell({ icon: 'people', title: L('1 · 监护人生成邀请码', '1 · Guardian creates an invite code'), sub: L('在监护人自己的城瘾：设置 → 未成年模式 → 我是监护人', 'In the guardian’s own CHEIN: Settings → Minor mode → I’m a guardian'), chev: false })}${ui.cell({ icon: 'qr', title: L('2 · 你输入邀请码并确认', '2 · You enter the code and confirm'), sub: L('确认时能看到授权了哪些信息', 'You see exactly what is authorised'), chev: false })}${ui.cell({ icon: 'ok', title: L('3 · 双方都能看到授权记录', '3 · Both of you see the record'), sub: L('监护人可以随时撤销', 'The guardian can revoke it any time'), chev: false })}</div>
          ${ruleNote()}<div class="mn-pad-dock"></div>
          <div class="dock-legal"><button class="btn primary" data-push="guardian-auth" data-pstate="child-enter">${L('我已拿到邀请码', 'I have an invite code')}</button><button class="btn secondary" data-asheet='${J({ title: L('发给监护人', 'Send to your guardian'), items: [{ t: L('发给微信好友', 'Send to a WeChat friend'), toast: L('已打开微信', 'WeChat opened') }, { t: L('复制说明', 'Copy instructions'), toast: L('已复制', 'Copied') }] })}'>${L('请监护人授权', 'Ask a guardian')}</button><button class="btn line" data-tab="home">${L('先逛逛', 'Browse for now')}</button></div>`;
      }
      if (state === 'unknown') return `${head}<div class="mn-card"><h5>${I('warn', 20)}${L('还没确认年龄', 'Age not confirmed')}</h5><p class="small muted" style="margin:0">${L('没有出生日期时，不按成年人处理：可以浏览和下单，报名前需要先填出生日期；未满 18 周岁还要监护人授权。', 'Without a date of birth you are not treated as an adult: you can browse and check out, but need to add your date of birth before signing up — and a guardian’s authorisation if you are under 18.')}</p></div>
        ${ruleNote()}<div class="mn-pad-dock"></div><div class="dock-legal"><button class="btn primary" data-state="normal">${L('填写出生日期', 'Add date of birth')}</button><button class="btn line" data-tab="home">${L('先逛逛', 'Browse for now')}</button></div>`;
      const busy = state === 'submitting';
      return `${head}${state === 'error' ? `<div class="banner err">${I('wifioff', 16)}<span>${L('没保存成功，请重试', 'Couldn’t save. Please try again')}</span></div>` : ''}
        <div class="group-title">${L('出生日期', 'Date of birth')}</div>${wheel('me', MN.birth)}<div class="mn-age${age(MN.birth) < 18 ? ' minor' : ''}" data-mn-age aria-live="polite">${ageLine(MN.birth)}</div>
        <p class="mn-note">${L('只用来计算年龄，不展示给其他人。填错可以在 设置 → 未成年模式 里改。', 'Only used to work out your age, never shown to others. Change it in Settings → Minor mode.')}</p><div class="mn-pad-dock"></div>
        <div class="dock-legal"><button class="btn primary${busy ? ' busy' : ''}" data-mn-confirm data-busy data-busy-then='${J({ state: age(MN.birth) >= 18 ? 'adult' : 'minor' })}'>${busy ? '' : L('确认', 'Confirm')}</button><button class="btn line" data-state="unknown">${L('暂不填写', 'Not now')}</button></div>`;
    },
    bind: (root, { state }) => {
      if (state !== 'normal' && state !== 'error') return;
      bindWheel(root, 'me', MN.birth, (b) => {
        const el = root.querySelector('[data-mn-age]'); if (el) { el.textContent = ageLine(b); el.classList.toggle('minor', age(b) < 18); }
        const btn = root.querySelector('[data-mn-confirm]'); if (btn) btn.dataset.busyThen = JSON.stringify({ state: age(b) >= 18 ? 'adult' : 'minor' });
      });
    },
  });

  /* ============ minor-mode · settings → 未成年模式 (new) ============ */
  P.page({
    id: 'minor-mode', title: '未成年模式', area: '我的', route: null,
    states: ['normal', 'minor', 'minor-none', 'unknown', 'loading'],
    nav: { title: '' },
    render: ({ state }) => {
      const head = `<div class="lt">${L('未成年模式', 'Minor mode')}</div>`;
      if (state === 'loading') return head + ui.skeleton('list');
      const rules = `<div class="group-title">${L('规则', 'Rules')}</div><div class="mn-card"><ul class="mn-list">
        <li>${I('check', 16)}<span>${L('年龄按出生日期计算；没有出生日期时不按成年人处理。', 'Age comes from the date of birth; without one you are not treated as an adult.')}</span></li>
        <li>${I('check', 16)}<span>${L('未满 18 周岁报名活动，需要监护人授权一次（姓名 + 手机号，用于报名）。', 'Under 18, signing up needs a guardian’s authorisation once (name + phone, for sign-up).')}</span></li>
        <li>${I('check', 16)}<span>${L('下单付款不需要监护授权。', 'Checkout needs no guardian authorisation.')}</span></li>
        <li>${I('check', 16)}<span>${L('年满 18 周岁当天，授权自动结束。', 'The authorisation ends on the 18th birthday.')}</span></li></ul></div>`;
      const guardianRow = ui.group([ui.cell({ icon: 'people', title: L('我是监护人', 'I’m a guardian'), sub: L('为孩子生成邀请码、查看和撤销授权', 'Create a code for your child, see or revoke the authorisation'), on: { push: 'guardian-auth', pstate: 'guardian' } }), ui.cell({ icon: 'ok', title: L('我授权的孩子', 'Children I authorised'), value: '1', on: { push: 'guardian-auth', pstate: 'guardian-active' } })], L('监护人', 'Guardian'));
      let me;
      if (state === 'minor') me = `<div class="mn-card"><h5>${L('授权中', 'Authorised')} <span class="mn-pill">${L('生效', 'Active')}</span></h5><div class="mn-row"><span>${L('你的年龄', 'Your age')}</span><span>${L(`${age(MN.child)} 周岁`, `${age(MN.child)} years old`)}</span></div><div class="mn-row"><span>${L('监护人', 'Guardian')}</span><span>${L('王** · 父母', 'Wang** · parent')}</span></div><button class="btn secondary" data-push="guardian-auth" data-pstate="child-active">${L('查看授权记录', 'See the record')}</button></div>`;
      else if (state === 'minor-none') me = `<div class="mn-card"><h5>${L('未满 18 周岁 · 还没有授权', 'Under 18 · not authorised yet')} <span class="mn-pill wait">${L('报名前需要', 'Needed to sign up')}</span></h5><p class="small muted" style="margin:0">${L('请监护人生成邀请码，你输入后确认即可。', 'Ask a guardian to create an invite code, then enter and confirm it.')}</p><button class="btn secondary" data-push="guardian-auth" data-pstate="child-enter">${L('输入邀请码', 'Enter invite code')}</button></div>`;
      else if (state === 'unknown') me = `<div class="mn-card"><h5>${L('还没确认年龄', 'Age not confirmed')} <span class="mn-pill off">${L('不按成年人处理', 'Not treated as adult')}</span></h5><button class="btn secondary" data-push="age-gate">${L('填写出生日期', 'Add date of birth')}</button></div>`;
      else me = `<div class="mn-card"><h5>${L('已满 18 周岁', '18 or over')} <span class="mn-pill off">${L('未开启', 'Off')}</span></h5><p class="small muted" style="margin:0">${L('你不需要未成年模式。如果你是监护人，可以在下面为孩子授权。', 'You don’t need minor mode. If you are a guardian, authorise your child below.')}</p><button class="link small" style="align-self:flex-start" data-push="age-gate">${L('改出生日期', 'Change date of birth')}</button></div>`;
      return `${head}<div class="group-title">${L('我', 'Me')}</div>${me}${guardianRow}${rules}<div style="height:40px"></div>`;
    },
  });

  /* ============ guardian-auth · guardian + child sides (new) ============ */
  const record = (who) => `<div class="mn-card"><h5>${L('监护授权', 'Guardian authorisation')} <span class="mn-pill">${L('授权中', 'Active')}</span></h5>
      <div class="mn-row"><span>${L('未成年人', 'Minor')}</span><span>${esc(L(MN.childName, 'Xiaoyou'))} · ${L(`${age(MN.child)} 周岁`, `${age(MN.child)} years old`)}</span></div>
      <div class="mn-row"><span>${L('出生日期', 'Date of birth')}</span><span>${fmt(MN.child)}</span></div>
      <div class="mn-row"><span>${L('监护人', 'Guardian')}</span><span>${who === 'guardian' ? L('你 · 父母', 'You · parent') : L('王** · 父母 · 138****0000', 'Wang** · parent · 138****0000')}</span></div>
      <div class="mn-row"><span>${L('生效时间', 'Since')}</span><span>${L('2026年12月19日 12:06', '2026-12-19 12:06')}</span></div>
      <div class="mn-row"><span>${L('自动结束', 'Ends')}</span><span>${L(`${until18(MN.child)}（年满 18 周岁）`, `${until18(MN.child)} (18th birthday)`)}</span></div></div>
    <div class="group-title">${L('授权内容', 'What is authorised')}</div><div class="mn-card">${authList()}</div>${ruleNote()}`;
  P.page({
    id: 'guardian-auth', title: '监护授权', area: '我的', route: null,
    states: ['guardian', 'guardian-code', 'guardian-active', 'child-enter', 'code-invalid', 'child-confirm', 'child-active', 'revoked', 'loading', 'signed-out'],
    nav: { title: '' },
    render: ({ state }) => {
      const head = (t, s) => `<div class="lt">${t}</div>${s ? `<div class="subtitle">${s}</div>` : ''}`;
      if (state === 'loading') return head(L('监护授权', 'Guardian authorisation')) + ui.skeleton('detail');
      if (state === 'signed-out') return head(L('监护授权', 'Guardian authorisation')) + ui.signedOut({ detail: L('登录后生成或输入邀请码', 'Sign in to create or enter an invite code') });
      if (state === 'guardian') {
        const ok = age(MN.child) < 18;
        return `${head(L('为孩子授权', 'Authorise your child'), L('生成一个邀请码，孩子在自己的城瘾里输入并确认后生效。', 'Create an invite code. It takes effect once your child enters and confirms it in their own CHEIN.'))}
          <div class="field"><label>${L('孩子的称呼', 'Child’s name')}</label><input data-mn-name value="${esc(L(MN.childName, 'Xiaoyou'))}" maxlength="12" aria-label="${esc(L('孩子的称呼', 'Child’s name'))}"></div>
          <div class="group-title">${L('孩子的出生日期（必填）', 'Child’s date of birth (required)')}</div>${wheel('child', MN.child)}<div class="mn-age${ok ? ' minor' : ''}" data-mn-cage aria-live="polite">${ok ? ageLine(MN.child) : L(`${age(MN.child)} 周岁 · 已满 18 周岁，不需要监护授权`, `${age(MN.child)} · 18 or over, no authorisation needed`)}</div>
          <div class="group-title">${L('你和孩子的关系', 'Your relationship')}</div><div class="mn-chips" role="radiogroup"><button class="on" role="radio" aria-checked="true" data-mn-rel>${L('父母', 'Parent')}</button><button role="radio" aria-checked="false" data-mn-rel>${L('其他监护人', 'Other guardian')}</button></div>
          <div class="group-title">${L('孩子确认后，你授权', 'Once confirmed, you authorise')}</div><div class="mn-card">${authList()}</div>${ruleNote()}<div class="mn-pad-dock"></div>
          <div class="dock-legal"><button class="btn primary" data-mn-gen data-busy data-busy-then='${J({ state: 'guardian-code' })}'${ok ? '' : ' disabled aria-disabled="true"'}>${L('生成邀请码', 'Create invite code')}</button></div>`;
      }
      if (state === 'guardian-code') return `${head(L('邀请码', 'Invite code'), L('发给孩子，在未成年模式里输入', 'Your child enters it in Minor mode'))}
        <div class="mn-card"><div class="mn-code-c7" aria-label="${esc(L('邀请码', 'Invite code'))}">${String(MN.code).split('').map((c) => `<span class="c7-oc fill">${c}</span>`).join('')}</div><div class="tiny faint" style="text-align:center">${L('24 小时内有效 · 只能用一次', 'Valid 24 hours · single use')}</div>
          <div class="mn-row"><span>${L('孩子', 'Child')}</span><span>${esc(L(MN.childName, 'Xiaoyou'))} · ${fmt(MN.child)}</span></div><div class="mn-row"><span>${L('状态', 'Status')}</span><span><span class="mn-pill wait">${L('等待孩子确认', 'Waiting for your child')}</span></span></div></div>
        <div class="group">${ui.cell({ icon: 'share', title: L('发给孩子', 'Send to your child'), on: { asheet: { title: L('发给孩子', 'Send to your child'), items: [{ t: L('发给微信好友', 'Send to a WeChat friend'), toast: L('已打开微信', 'WeChat opened') }, { t: L('复制邀请码', 'Copy code'), toast: L('已复制', 'Copied') }] } } })}${ui.cell({ icon: 'clock', title: L('重新生成', 'Create a new code'), sub: L('旧的邀请码会失效', 'The old code stops working'), on: { toast: L('已重新生成', 'New code created') } })}${ui.cell({ icon: 'ok', title: L('孩子已确认', 'Child confirmed'), on: { state: 'guardian-active' } })}</div><div style="height:40px"></div>`;
      if (state === 'guardian-active') return `${head(L('授权记录', 'Authorisation record'))}${record('guardian')}<div class="mn-pad-dock"></div>
        <div class="dock-legal"><button class="btn danger" data-dialog='${J({ title: L('撤销监护授权？', 'Revoke the authorisation?'), msg: L('撤销后孩子报名活动需要重新授权；已报名的活动和订单不受影响。', 'Your child will need a new authorisation to sign up. Existing sign-ups and orders are not affected.'), ok: L('撤销', 'Revoke'), danger: true, then: { state: 'revoked' } })}'>${L('撤销授权', 'Revoke')}</button></div>`;
      if (state === 'child-enter' || state === 'code-invalid') {
        const bad = state === 'code-invalid';
        // §7 · kobra Input OTP / affectui OTP Input — six cells, caret on the active cell, shake + red on an invalid code
        return `${head(L('输入邀请码', 'Enter invite code'), L('监护人发给你的 6 位码', 'The 6-character code from your guardian'))}
          <div class="mn-otp">${P.c7.otp(6, { mode: 'text', value: bad ? 'K7Q2M0' : '', error: bad, label: L('邀请码', 'Invite code') })}<p class="mn-otp-h${bad ? ' err' : ''}">${bad ? L('邀请码无效或已过期', 'Invalid or expired code') : L('24 小时内有效', 'Valid for 24 hours')}</p></div>
          <div class="mn-pad-dock"></div><div class="dock-legal"><button class="btn primary" data-busy data-busy-then='${J({ state: 'child-confirm' })}'>${L('下一步', 'Next')}</button><button class="link small" data-state="code-invalid">${L('邀请码不对', 'Wrong code')}</button></div>`;
      }
      if (state === 'child-confirm') return `${head(L('确认监护授权', 'Confirm the authorisation'), L('确认后，这位监护人为你报名活动授权。', 'Once you confirm, this guardian authorises your event sign-ups.'))}
        <div class="mn-card"><div class="mn-row"><span>${L('监护人', 'Guardian')}</span><span>${L('王** · 父母', 'Wang** · parent')}</span></div><div class="mn-row"><span>${L('监护人手机', 'Guardian phone')}</span><span>138****0000</span></div><div class="mn-row"><span>${L('你的出生日期', 'Your date of birth')}</span><span>${fmt(MN.child)} · ${L(`${age(MN.child)} 周岁`, `${age(MN.child)}`)}</span></div></div>
        <div class="group-title">${L('授权了这些', 'This is authorised')}</div><div class="mn-card">${authList()}</div>${ruleNote()}<div class="mn-pad-dock"></div>
        <div class="dock-legal"><button class="btn primary" data-busy data-busy-then='${J({ state: 'child-active' })}'>${L('确认授权', 'Confirm')}</button><button class="btn line" data-dialog='${J({ title: L('不是你的监护人？', 'Not your guardian?'), msg: L('这个邀请码不会生效。请让你的监护人重新生成。', 'This code won’t be used. Ask your guardian for a new one.'), ok: L('不确认', 'Don’t confirm'), danger: true, then: { state: 'child-enter' } })}'>${L('不是我的监护人', 'Not my guardian')}</button></div>`;
      if (state === 'child-active') return `${head(L('授权记录', 'Authorisation record'))}${record('child')}<p class="mn-note">${L('授权由监护人管理，监护人可以随时撤销；年满 18 周岁当天自动结束。', 'Your guardian manages this and can revoke it at any time. It ends automatically on your 18th birthday.')}</p>
        <div class="mn-pad-dock"></div><div class="dock-legal"><button class="btn primary" data-tab="home">${L('去逛逛活动', 'Browse events')}</button></div>`;
      // revoked
      return `${head(L('授权已撤销', 'Authorisation revoked'))}<div class="mn-card"><h5>${L('监护授权', 'Guardian authorisation')} <span class="mn-pill off">${L('已撤销', 'Revoked')}</span></h5><div class="mn-row"><span>${L('未成年人', 'Minor')}</span><span>${esc(L(MN.childName, 'Xiaoyou'))}</span></div><div class="mn-row"><span>${L('撤销时间', 'Revoked')}</span><span>${L('2026年12月19日 12:20', '2026-12-19 12:20')}</span></div><p class="small muted" style="margin:0">${L('孩子再报名活动需要重新授权；已报名的活动和订单不受影响。', 'Your child needs a new authorisation to sign up. Existing sign-ups and orders are not affected.')}</p></div>
        <div class="mn-pad-dock"></div><div class="dock-legal"><button class="btn primary" data-state="guardian">${L('重新生成邀请码', 'Create a new code')}</button></div>`;
    },
    bind: (root, { state }) => {
      if (state === 'guardian') {
        bindWheel(root, 'child', MN.child, (b) => {
          const ok = age(b) < 18; const el = root.querySelector('[data-mn-cage]');
          if (el) { el.textContent = ok ? ageLine(b) : L(`${age(b)} 周岁 · 已满 18 周岁，不需要监护授权`, `${age(b)} · 18 or over, no authorisation needed`); el.classList.toggle('minor', ok); }
          const g = root.querySelector('[data-mn-gen]'); if (g) { g.disabled = !ok; g.setAttribute('aria-disabled', String(!ok)); }
        });
        const nm = root.querySelector('[data-mn-name]'); if (nm) nm.addEventListener('input', () => { MN.childName = nm.value.trim() || '小柚'; });
        root.querySelectorAll('[data-mn-rel]').forEach((b) => b.addEventListener('click', () => root.querySelectorAll('[data-mn-rel]').forEach((x) => { const on = x === b; x.classList.toggle('on', on); x.setAttribute('aria-checked', String(on)); })));
      }
      const ci = root.querySelector('[data-mn-code]'); if (ci) ci.addEventListener('input', () => { ci.value = ci.value.toUpperCase().replace(/[^A-Z0-9]/g, ''); });
    },
  });
})(window.Proto);
