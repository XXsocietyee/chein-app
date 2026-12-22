/* 手机号绑定 / Phone linking (handoff/ACCOUNT-LINK-STORYBOARD-1222.md, approved 12-22).
   One engine for the app frames 6–11 and the mini-program frames 1–5:
   - P.link        what this device knows (number, joining, answers of the simulated server) and the step-by-step flow
   - P.phoneForm   the sign-in form's phone and code steps (native L01SignInForm). use: 'link' | 'signin'
   Hosts (profile-edit, topic-detail checkout) register themselves in P.link.hosts.
   Only the masked number is ever shown for the other account. Texts carry both languages: L(zh, en). */
(function (P) {
  'use strict';
  const phone = document.getElementById('phone');
  const sheetEl = document.getElementById('sheet');
  const esc = P.esc;
  const L = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh);
  const SAMPLE = '13800008001';
  const reduced = () => phone.classList.contains('reduce-motion') || (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches);
  const mask = (n) => n.slice(0, 3) + '****' + n.slice(-4);
  const group = (n) => [n.slice(0, 3), n.slice(3, 7), n.slice(7)].filter(Boolean).join(' ');

  /* ---------------- texts (storyboard, exact) ---------------- */
  const T = {
    linkPhone: () => L('绑定手机号', 'Link a phone number'),
    joinTitle: () => L('合并到一个账号？', 'Join into one account?'),
    joinApp: (m) => L(`${m} 已有一个城瘾账号。两个账号会合并成一个：有内容的账号保留，空账号停用。`, `${m} already has an account. The two become one: the account with content is kept, the empty one is closed.`),
    joinMp: (m) => L(`${m} 已有一个城瘾账号。验证短信后，两个账号合并成一个：有内容的账号保留，空账号停用。`, `${m} already has an account. After an SMS code, the two become one: the account with content is kept, the empty one is closed.`),
    join: () => L('合并账号', 'Join accounts'),
    /* One title and message for 'both have content' and 'frozen or conflicting': the screen never says which case it is. */
    review: () => L('这个号码需要客服处理', 'Support needs to look at this number'),
    reviewMsg: (pay) => (pay
      ? L('先付款，合并交给客服，两边都会保留。', 'Pay now; support will join the accounts. Both are kept.')
      : L('合并交给客服，两边都会保留。', 'Support will join the accounts. Both are kept.')),
    payOn: () => L('继续支付', 'Continue to pay'),
    support: () => L('联系客服', 'Contact support'),
    cancel: () => L('取消', 'Cancel'),
    gotIt: () => L('知道了', 'Got it'),
    getCode: () => L('获取验证码', 'Get code'),
    enterCode: () => L('输入验证码', 'Enter the code'),
    wrong: () => L('验证码错误或已过期', 'The code is wrong or has expired.'),
    tooMany: () => L('试了太多次，请 5 分钟后再试', 'Too many tries. Try again in 5 minutes.'),
    daily: () => L('今日验证码发送次数已达上限，请明天再试。', 'You\u2019ve reached today\u2019s limit for verification codes. Try again tomorrow.'),
    offline: () => L('网络错误，请重试', 'Network error. Try again.'),
    expired: () => L('确认已过期，请重新验证手机号', 'This took too long. Confirm your number again.'),
    linked: () => L('已绑定手机号', 'Phone number linked'),
    joining: () => L('合并处理中', 'Joining accounts'),
    owned: () => L('已购买本主题', 'Already purchased'),
    keepPlaying: () => L('继续游玩', 'Keep playing'),
  };

  /* ---------------- state + simulated server ----------------
     kase = what the server answers for the number that was just proven:
     free | emptyOther | thisEmpty | both | frozen | expired. The review panel sets it. */
  const S = P.link = {
    T, L, mask, group, SAMPLE, reduced,
    kase: 'thisEmpty', offline: false, daily: false, owned: false,
    phone: '', orderPhone: '', joining: false, tries: 0, lockedUntil: 0,
    agreed: true, hosts: {}, form: null,
    reset(o) { Object.assign(S, { kase: 'thisEmpty', offline: false, daily: false, owned: false, phone: '', orderPhone: '', joining: false, tries: 0, lockedUntil: 0, agreed: true }, o || {}); S.changed(); },
    changed() { if (S.onChange) S.onChange(); },
    locked: () => Date.now() < S.lockedUntil,
    /* The number is proven. → {ok, switched} | {ask:'join'} | {ask:'support', frozen} */
    answer() {
      if (S.kase === 'free') return { ok: true, switched: false };
      if (S.kase === 'both') return { ask: 'support' };
      if (S.kase === 'frozen') return { ask: 'support', frozen: true };
      return { ask: 'join' };
    },
    /* any 6 digits pass; 000000 is a wrong code */
    checkCode(code) {
      if (S.offline) return T.offline();
      if (S.locked()) return T.tooMany();
      if (code === '000000' || code.length < 6) {
        S.tries += 1;
        if (S.tries >= 5) { S.lockedUntil = Date.now() + 5 * 60000; return T.tooMany(); }
        return T.wrong();
      }
      S.tries = 0; return '';
    },
    settle(number, switched) { S.phone = number; S.orderPhone = ''; S.joining = false; if (switched) S.switched = true; S.changed(); },
  };

  /* ---------------- look: prototype tokens only (black, white, grey; red for errors) ---------------- */
  const st = document.createElement('style'); st.id = 'phone-link-css';
  st.textContent = `
.lk{position:absolute;inset:0;display:flex;flex-direction:column;color:var(--ink);text-align:left}
.lk-bar{flex:none;display:flex;align-items:center;justify-content:space-between;min-height:44px;margin:20px 16px 0}
.lk-bar button{height:44px;min-width:44px;border:0;border-radius:22px;background:rgba(120,120,128,.28);color:var(--ink);font:600 var(--fs-17) var(--sys);display:grid;place-items:center;padding:0;cursor:pointer;transition:transform .2s var(--spring)}
.lk-bar button.tx{padding:0 16px}.lk-bar button:active{transform:scale(.94)}
.lk-bar svg{width:21px;height:21px}
.lk-body{flex:1;min-height:0;overflow-y:auto;scrollbar-width:none;padding:10px 16px 0}
.lk-t{margin:0 0 6px;font:700 var(--fs-34)/1.15 var(--sysd)}
.lk-s{margin:0 0 22px;font-size:var(--fs-15);color:var(--ink2);font-variant-numeric:tabular-nums}
.lk-f{width:100%;min-height:58px;margin:0 0 12px;padding:0 20px;border:0;border-radius:29px;background:rgba(255,255,255,.08);color:var(--ink);display:flex;align-items:center;gap:12px;text-align:left;font:var(--fs-17) var(--sys);transition:background .2s}
.lk-f .tx{flex:1;min-width:0}.lk-f small{display:block;font-size:var(--fs-13);line-height:1.3;color:var(--ink3)}
.lk-f b{display:block;font-weight:400;line-height:1.35;font-variant-numeric:tabular-nums}.lk-f em{font-style:normal;color:var(--ink3);font-size:var(--fs-15)}
button.lk-f{cursor:pointer}.lk-f.on{background:rgba(255,255,255,.14)}.lk-f.bad,.lk-otp.bad i{background:rgba(255,69,58,.2)}
.lk-f .ph{color:var(--ink3)}
.lk-car{display:inline-block;width:2px;height:20px;margin-left:2px;vertical-align:-3px;background:var(--ink);animation:lk-blink 1.1s steps(1) infinite}
@keyframes lk-blink{50%{opacity:0}}
.phone.reduce-motion .lk-car{animation:none!important}
.lk-err{margin:0 4px 12px;font-size:var(--fs-15);line-height:1.4;color:#FF6961}
.lk-err:empty{display:none}
.lk-otp{display:flex;align-items:center;gap:8px;margin:0 0 12px}
.lk-otp i{flex:1;height:58px;border-radius:18px;background:rgba(255,255,255,.08);display:grid;place-items:center;font:600 var(--fs-24) var(--sysd);font-style:normal;transition:background .2s}
.lk-otp i.cur{background:rgba(255,255,255,.14);box-shadow:inset 0 0 0 1.5px var(--ink2)}
.lk-otp.bad i{color:#FF6961}
.lk-otp u{width:14px;height:2px;border-radius:1px;background:var(--ink3)}
.lk-re{display:flex;align-items:center;justify-content:space-between;min-height:44px;padding:0 4px;font-size:var(--fs-15);color:var(--ink2)}
.lk-re button{min-height:44px;border:0;background:none;padding:0;font:var(--fs-15) var(--sys);color:var(--ink);cursor:pointer;font-variant-numeric:tabular-nums}
.lk-re button[disabled]{opacity:1;color:var(--ph);cursor:default}
.lk-dock{flex:none;display:flex;flex-direction:column;gap:10px;padding:14px 16px 14px}
.lk-dock:last-child{padding-bottom:34px}
.lk-btn{height:54px;border:0;border-radius:var(--r-pill);background:#F8F8F8;color:#0A0A0A;font:600 var(--fs-17) var(--sys);cursor:pointer;display:grid;place-items:center;transition:transform .18s var(--spring)}
.lk-btn:active{transform:scale(.97)}
.lk-btn.two{background:rgba(255,255,255,.12);color:var(--ink)}
.lk-btn[disabled]{opacity:1;background:rgba(255,255,255,.08);color:var(--ph);cursor:default;transform:none}
.lk-btn.busy{pointer-events:none;font-size:0}
.lk-btn.busy::after,.lk-spin{content:"";width:18px;height:18px;border-radius:50%;border:2px solid currentColor;border-right-color:transparent;animation:spin .8s linear infinite}
.lk-legal{margin:0;text-align:center;font-size:var(--fs-12);color:var(--ink3)}
.lk-legal button{min-height:44px;padding:0 2px;border:0;background:none;color:var(--ink2);font:inherit;text-decoration:underline;cursor:pointer}
.kpad{flex:none;display:grid;grid-template-columns:repeat(3,1fr);gap:7px 6px;padding:7px 6px 40px;background:#2B2B2D}
.kpad button{height:47px;border:0;border-radius:9px;background:#6B6B6E;color:#fff;font:400 25px var(--sysd);display:grid;place-items:center;cursor:pointer;padding:0;touch-action:manipulation}
.kpad button:active{background:#8A8A8D}.kpad .del{background:none}.kpad .del:active{background:rgba(255,255,255,.12)}.kpad .del svg{width:27px;height:27px}
/* hosts */
.sheet:has(.lk-mount){overflow:hidden;padding:0}
.sheet:has(.lk-mount)>.grab{position:absolute;left:0;right:0;top:0;margin:0;z-index:3}
.lk-mount{position:absolute;inset:0}
.lk-push{position:absolute;left:0;right:0;z-index:6;background:#1C1C1F;transform:translateX(100%);transition:transform .34s cubic-bezier(.2,.85,.25,1);border-radius:var(--r-sheet) var(--r-sheet) 0 0;overflow:hidden}
.lk-push.in{transform:none}
.sheet.lk-hold{overflow:hidden}
.screen .lk-page{position:absolute;inset:44px 0 0}
/* a decision over a sheet dims the sheet too, and has no outline */
.phone:has(.sheet.on [data-lk-scope]):has(.dialog.on,.asheet.on) .scrim{z-index:62}
.phone:has(.sheet.on [data-lk-scope]) :is(.dialog,.asheet){z-index:63}
.dialog.lkd{border:0!important}.dialog.lkd p{text-wrap:pretty}
.phone:has(#stack>.screen[data-page^="mp-"]:last-child) .tabbar{visibility:hidden}
.dialog .val{display:block;margin:2px 0 10px;font:700 var(--fs-24) var(--sysd);font-variant-numeric:tabular-nums}
.sheet:has([data-lk-scope]){border:0}
.lk-ckhd{position:relative;display:grid;place-items:center;min-height:44px;margin:0 60px 12px;font:600 var(--fs-17) var(--sysd)}
.sheet .lk-ckhd .sh-x{left:auto;right:-46px;top:2px}
.sheet .lk-ckhd .sh-x::after{content:"";position:absolute;inset:-4px}
/* privacy half sheet (App/UsageConsentGateView.swift) */
.phone:has(.sheet.on .lk-gate) .scrim{pointer-events:none}
.sheet:has(.lk-gate)>.grab,.sheet:has(.lk-gate)>.sh-x{display:none}
.lk-gate{padding:16px 16px 6px;text-align:left}
.lk-gate .ic{width:44px;height:44px;border-radius:50%;background:var(--raised);display:grid;place-items:center}
.lk-gate h3{margin:12px 0 16px;font:700 var(--fs-28)/1.2 var(--sysd)}
.lk-gate ul{margin:0 0 6px;padding:16px;border-radius:var(--r-16);background:var(--elev);list-style:none;display:grid;gap:12px;font-size:var(--fs-15);line-height:1.4}
.lk-gate li{display:flex;gap:10px}.lk-gate li::before{content:"";flex:none;width:8px;height:8px;margin-top:6px;border-radius:50%;background:var(--ink2)}
.lk-gate .lk-legal{text-align:left;font-size:var(--fs-13)}
.lk-gate .lk-btn{width:100%}.lk-gate .no{width:100%;min-height:48px;margin-top:4px;border:0;background:none;color:var(--ink2);font:600 var(--fs-17) var(--sys);cursor:pointer}
@media (prefers-reduced-motion:reduce){.lk-push{transition:none!important}.lk-car{animation:none!important}}
.phone.reduce-motion .lk-push{transition:none!important}
`;
  document.head.appendChild(st);

  const DEL = '<svg viewBox="0 0 24 24" aria-hidden="true"><path fill="none" stroke="currentColor" stroke-width="1.7" stroke-linejoin="round" stroke-linecap="round" d="M8.6 5.5H20a1.5 1.5 0 0 1 1.5 1.5v10a1.5 1.5 0 0 1-1.5 1.5H8.6L2.8 12zM11.5 9.3l5.4 5.4m0-5.4-5.4 5.4"/></svg>';
  /* the system number keyboard, drawn */
  P.kpad = () => `<div class="kpad" role="group" aria-label="${L('数字键盘', 'Number keyboard')}">${[1, 2, 3, 4, 5, 6, 7, 8, 9].map((n) => `<button data-key="${n}">${n}</button>`).join('')}<span></span><button data-key="0">0</button><button class="del" data-key="del" aria-label="${L('删除', 'Delete')}">${DEL}</button></div>`;

  /* ---------------- P.phoneForm: phone step → code step ---------------- */
  P.phoneForm = function (box, o) {
    const signin = o.use === 'signin';
    const f = Object.assign({ step: 'phone', phone: '', code: '', err: '', focus: false, busy: false, resendAt: 0 }, o.start || {});
    let live = true, tick = 0;
    const left = () => Math.max(0, Math.ceil((f.resendAt - Date.now()) / 1000));
    const field = () => {
      const v = group(f.phone); const car = f.focus ? '<span class="lk-car"></span>' : '';
      const lab = L('手机号', 'Phone number');
      return `<button class="lk-f${f.focus ? ' on' : ''}${f.err ? ' bad' : ''}" data-lkf="focus" aria-label="${lab}${v ? ' ' + v : ''}"><span class="tx">${v || f.focus ? `<small>${lab}</small><b>${v}${car}</b>` : `<b class="ph">${lab}</b>`}</span></button>`;
    };
    const boxes = () => { const c = Math.min(f.code.length, 5); const b = (i) => `<i class="${!f.err && !f.busy && !S.locked() && i === c && f.code.length < 6 ? 'cur' : ''}">${f.code[i] || ''}</i>`;
      return `<div class="lk-otp${f.err ? ' bad' : ''}" role="img" aria-label="${L('6 位验证码', '6-digit code')} ${f.code}">${b(0)}${b(1)}${b(2)}<u></u>${b(3)}${b(4)}${b(5)}</div>`; };
    const resend = () => { const n = left(); const off = n > 0 || S.locked(); return `<button data-lkf="resend"${off ? ' disabled' : ''}>${L('重新发送', 'Resend')}${n && !S.locked() ? ` 00:${String(n).padStart(2, '0')}` : ''}</button>`; };
    const draw = () => {
      if (!live) return;
      const code = f.step === 'code';
      const lead = o.host === 'sheet' && !signin
        ? `<button class="tx" data-lkf="back">${T.cancel()}</button>`
        : (o.host !== 'sheet' || code) ? `<button data-lkf="back" aria-label="${L('返回', 'Back')}">${P.icon('back', 21)}</button>` : '<span></span>';
      const trail = signin && o.host === 'sheet' ? `<button data-lkf="close" aria-label="${L('关闭', 'Close')}">${P.icon('xmark', 17)}</button>` : '';
      const title = code ? T.enterCode() : signin ? L('登录城瘾', 'Sign in to Chein') : L('绑定手机号', 'Link your phone');
      const sub = code ? `${L('已发送到', 'Sent to')} +86 ${group(f.phone)}` : signin ? L('同步票夹、俱乐部和印章', 'Sync your wallet, clubs and stamps') : L('用于支付和找回账号', 'For payment and account recovery');
      const body = code
        ? `${boxes()}<div class="lk-err" role="alert">${esc(f.err)}</div><div class="lk-re"><span>${L('没收到？', 'Didn\u2019t get it?')}</span>${resend()}</div>`
        : `<div class="lk-f"><span class="tx"><small>${L('国家或地区', 'Country or region')}</small><b>${L('中国大陆', 'Mainland China')}</b></span><em>+86</em></div>${field()}<div class="lk-err" role="alert">${esc(f.err)}</div>`;
      const dock = code
        ? `<button class="lk-btn${f.busy ? ' busy' : ''}" data-lkf="submit"${f.code.length < 6 || S.locked() || f.err ? ' disabled' : ''}>${signin ? L('登录', 'Sign in') : L('绑定', 'Link')}</button><button class="lk-btn two" data-lkf="change">${L('更换手机号', 'Change number')}</button>`
        : `<button class="lk-btn${f.busy ? ' busy' : ''}" data-lkf="get"${/^1\d{10}$/.test(f.phone) ? '' : ' disabled'}>${T.getCode()}</button>${signin ? `<button class="lk-btn two" data-lkf="apple">${L('通过 Apple 登录', 'Sign in with Apple')}</button><p class="lk-legal">${L('继续即表示你同意', 'By continuing you agree to the')} <button data-lkf="legal">${L('用户协议', 'User Agreement')}</button> ${L('和', 'and')} <button data-lkf="legal">${L('隐私政策', 'Privacy Policy')}</button></p>` : ''}`;
      box.innerHTML = `<div class="lk" data-lk-scope><div class="lk-bar">${lead}${trail}</div><div class="lk-body"><h2 class="lk-t">${title}</h2><p class="lk-s">${sub}</p>${body}</div><div class="lk-dock">${dock}</div>${f.focus ? P.kpad() : ''}</div>`;
    };
    const clock = () => { clearInterval(tick); tick = setInterval(() => { if (!live || !box.isConnected) { api.destroy(); return; } const r = box.querySelector('.lk-re button'); if (r) { const t = document.createElement('div'); t.innerHTML = resend(); if (t.firstChild.outerHTML !== r.outerHTML) r.replaceWith(t.firstChild); } }, 500); };
    const toCode = () => { Object.assign(f, { step: 'code', code: '', err: '', focus: true, busy: false, resendAt: Date.now() + 60000 }); draw(); };
    const send = (then) => { f.busy = true; draw(); setTimeout(() => { if (!live) return; f.busy = false; f.err = S.offline ? T.offline() : S.daily ? T.daily() : ''; if (f.err) draw(); else then(); }, 700); };
    const submit = () => {
      if (f.busy || S.locked()) return; f.busy = true; draw();
      setTimeout(() => {
        if (!live) return; f.busy = false; f.err = S.checkCode(f.code); draw();
        if (f.err) { P.haptic && P.haptic('error'); return; }
        o.onProven(f.phone);
      }, 700);
    };
    const key = (k) => {
      if (f.busy || !f.focus) return;
      if (f.step === 'phone') { f.err = ''; f.phone = k === 'del' ? f.phone.slice(0, -1) : (f.phone + k).slice(0, 11); draw(); return; }
      if (S.locked()) return;
      const had = f.err; f.err = '';
      if (k === 'del') f.code = f.code.slice(0, -1); else f.code = had && f.code.length === 6 ? k : (f.code + k).slice(0, 6);
      draw(); if (k !== 'del' && f.code.length === 6) submit();
    };
    const back = () => { if (f.step === 'code') { Object.assign(f, { step: 'phone', code: '', err: '', focus: false, busy: false }); draw(); } else o.onBack(); };
    const act = {
      focus: () => { f.focus = true; draw(); }, back, change: back, close: () => o.onBack(), submit,
      get: () => { f.focus = false; draw(); api.confirm(); }, resend: () => send(toCode),
      apple: () => o.onProven(''), legal: () => P.toast(L('已在浏览器中打开', 'Opened in the browser')),
    };
    const onClick = (e) => {
      const k = e.target.closest('[data-key]'); if (k) { key(k.dataset.key); return; }
      const b = e.target.closest('[data-lkf]'); if (b && !b.disabled && act[b.dataset.lkf]) act[b.dataset.lkf]();
    };
    const onKey = (e) => { if (!live || !box.isConnected || document.querySelector('.dialog.on,.asheet.on') || /INPUT|TEXTAREA/.test((document.activeElement || {}).tagName || '')) return; if (/^\d$/.test(e.key)) key(e.key); else if (e.key === 'Backspace') key('del'); };
    box.addEventListener('click', onClick); document.addEventListener('keydown', onKey);
    const api = {
      f, draw,
      confirm: () => dialog({ title: L('把验证码发到这个号码？', 'Send the code to this number?'), value: '+86 ' + group(f.phone), msg: L('我们会发送一条短信验证码，可能产生运营商短信费用。', 'We\u2019ll send a text with a code; carrier fees may apply.'), ok: L('确认', 'Confirm'), cancel: L('返回', 'Go back') }, () => send(toCode)),
      destroy: () => { live = false; clearInterval(tick); box.removeEventListener('click', onClick); document.removeEventListener('keydown', onKey); },
    };
    S.form = api; draw(); clock();
    return api;
  };

  /* ---------------- alerts: the existing dialog; buttons call back ---------------- */
  let cb = {};
  function dialog(cfg, ok, cancel, more) {
    cb = { ok, cancel, more };
    P.openDialog({ title: cfg.title, msg: cfg.msg, value: cfg.value, ok: cfg.ok, cancel: cfg.cancel || T.cancel(), cls: 'lkd', then: { lkd: 'ok' }, cancelOn: { lkd: 'cancel' }, more: cfg.more ? [{ t: cfg.more, on: { lkd: 'more' } }] : null });
  }
  S.dialog = dialog;
  document.getElementById('dialog').addEventListener('click', (e) => {
    const b = e.target.closest('[data-lkd]'); if (!b) return;
    const fn = cb[b.dataset.lkd]; P.closeTop(); if (fn) fn();
  });

  /* ---------------- flow: frames 7 → 8 → 9 / 10 / 11 ---------------- */
  function proven(host) {
    return (number) => {
      const a = S.answer();
      if (a.ok) { finish(host, number, false); return; }
      if (a.ask === 'join') askJoin(host, number); else askSupport(host, number, a.frozen);
    };
  }
  function finish(host, number, switched) { S.settle(number, switched); host.done({ switched }); P.haptic && P.haptic('success'); P.toast(T.linked()); }
  function askJoin(host, number) {
    dialog({ title: T.joinTitle(), msg: T.joinApp(mask(number)), ok: T.join() }, () => {
      if (S.offline) { P.toast(T.offline()); return; }
      if (S.kase === 'expired') { host.close(); P.toast(T.expired()); return; }
      finish(host, number, S.kase === 'thisEmpty');
    }, () => host.close());
  }
  function askSupport(host, number, frozen) {
    const support = () => { S.joining = true; S.changed(); host.close(); setTimeout(() => host.contact(), 380); };
    const cfg = { title: T.review(), msg: T.reviewMsg(host.pays) };
    if (host.pays) dialog(Object.assign(cfg, { ok: T.payOn(), more: T.support() }), () => { S.orderPhone = number; S.changed(); host.close(true); }, () => host.close(), support);
    else dialog(Object.assign(cfg, { ok: T.support() }), support, () => host.close());
  }
  S.askJoin = askJoin; S.askSupport = askSupport;

  /* 联系我们 menu (settings → 联系我们), opened from the alert */
  S.contactMenu = () => P.openActionSheet({ title: L('客服时间 9:00–21:00', 'Support hours 9:00–21:00'), items: [
    { t: L('在线客服', 'Live support'), lk: 'chat' }, { t: L('拨打 152 2902 0419', 'Call 152 2902 0419'), lk: 'call' }, { t: L('复制客服邮箱', 'Copy support email'), lk: 'mail' }] });

  /* host helpers */
  P.sheets = P.sheets || {};
  P.sheets['phone-link'] = () => ({ html: '<div class="lk-mount" data-close-own data-lk-scope></div>', full: true });
  /* from a page: a standard sheet */
  S.openSheet = (host, start, use) => {
    P.openSheet('phone-link');
    const box = sheetEl.querySelector('.lk-mount');
    return P.phoneForm(box, { use: use || 'link', host: 'sheet', start, onBack: () => host.close(), onProven: use === 'signin' ? host.signedIn : proven(host) });
  };
  /* from checkout, already a sheet: pushed inside it */
  S.pushIn = (host, start, instant) => {
    const old = sheetEl.querySelector('.lk-push'); if (old) old.remove();
    const p = document.createElement('div'); p.className = 'lk-push'; p.style.top = sheetEl.scrollTop + 'px'; p.style.height = sheetEl.clientHeight + 'px';
    sheetEl.classList.add('lk-hold'); sheetEl.appendChild(p);
    if (instant || reduced()) p.classList.add('in'); else requestAnimationFrame(() => requestAnimationFrame(() => p.classList.add('in')));
    return P.phoneForm(p, { use: 'link', host: 'push', start, onBack: () => host.close(), onProven: proven(host) });
  };
  S.popIn = () => {
    const p = sheetEl.querySelector('.lk-push'); sheetEl.classList.remove('lk-hold'); if (!p) return;
    p.classList.remove('in'); if (S.form) S.form.destroy(); setTimeout(() => p.remove(), reduced() ? 0 : 340);
  };
  new MutationObserver(() => { if (!sheetEl.querySelector('.lk-push')) sheetEl.classList.remove('lk-hold'); }).observe(sheetEl, { childList: true });
  // the pushed form and the consent sheet are not dragged like the sheet itself
  sheetEl.addEventListener('pointerdown', (e) => { if (e.target.closest('.lk-push,.lk-gate')) e.stopPropagation(); }, true);

  /* opened chat: coming back returns to the same checkout */
  let returnTo = null;
  new MutationObserver(() => { if (returnTo && !document.querySelector('#stack>.screen[data-page="im-chat"]:not(.leave)')) { const f = returnTo; returnTo = null; f(); } }).observe(document.getElementById('stack'), { childList: true, subtree: false, attributes: true, attributeFilter: ['class'] });

  document.addEventListener('click', (e) => {
    const b = e.target.closest('[data-lk]'); if (!b || !phone.contains(b)) return;
    const a = b.dataset.lk; const over = b.closest('.asheet,.dialog');
    if (over) P.closeTop();
    if (a === 'open') { const h = S.hosts[b.dataset.host]; if (h) setTimeout(() => h.open(), over ? 320 : 0); }
    else if (a === 'chat') { const h = sheetEl.classList.contains('on') && S.hosts.checkout; P.closeOverlays(); setTimeout(() => { P.nav.push('im-chat', { name: '城瘾客服' }); if (h && P.pages['im-chat']) returnTo = () => h.show(); }, 300); }
    else if (a === 'call') P.toast(L('正在呼叫…', 'Calling…'));
    else if (a === 'mail') P.toast(L('已复制', 'Copied'));
    else if (a === 'agree') { S.agreed = true; P.closeOverlays(); if (S.afterAgree) { const f = S.afterAgree; S.afterAgree = null; setTimeout(f, 320); } }
    else if (a === 'decline') { S.agreed = false; S.afterAgree = null; P.closeOverlays(); }
    else if (a === 'legal') P.toast(L('已在浏览器中打开', 'Opened in the browser'));
    else if (a === 'signin') { if (S.agreed) P.nav.push('login'); else S.askConsent(() => P.nav.push('login')); }
  });

  /* ---------------- companion A (app): the privacy half sheet ---------------- */
  P.sheets['usage-consent'] = () => ({ fit: true, html: `<div class="lk-gate" data-close-own data-lk-scope><span class="ic">${P.icon('lock', 20)}</span><h3>${L('隐私保护', 'Privacy protection')}</h3><ul><li>${L('仅在你使用对应功能时收集必要信息', 'We only collect what a feature needs, when you use it.')}</li><li>${L('位置用于首页城市、附近内容、到点打卡、现场玩法和漫游记录；只有你开启共享，其他玩家才能看到', 'Location is used for your home city, nearby results, check-ins, on-site play and roam records. Other players see it only if you turn on sharing.')}</li><li>${L('可随时在「设置 · 隐私与定位」中撤回授权', 'You can withdraw this any time in Settings · Privacy and location.')}</li></ul><p class="lk-legal">${L('继续即表示同意', 'Continuing means you agree')} <button data-lk="legal">${L('《用户服务协议》', 'Terms of Service')}</button> <button data-lk="legal">${L('《隐私保护指引》', 'Privacy Policy')}</button></p><button class="lk-btn" data-lk="agree">${L('同意并继续', 'Agree and continue')}</button><button class="no" data-lk="decline">${L('暂不同意', 'Not now')}</button></div>` });
  S.askConsent = (then) => { S.afterAgree = then || null; P.openSheet('usage-consent'); };

  /* ---------------- companion B (app): sign-in expired while typing ---------------- */
  S.askExpired = (page) => dialog({ title: L('登录已过期', 'Session expired'), msg: L('填写的内容还在', 'What you typed is still here.'), ok: L('重新登录', 'Sign in again'), cancel: L('先逛一逛', 'Browse first') },
    () => { const h = { close: () => P.closeOverlays(), signedIn: () => { page.expired = false; P.closeOverlays(); } }; setTimeout(() => S.openSheet(h, {}, 'signin'), 320); },
    () => P.nav.switchTab('home', { state: 'signed-out' }));

  /* ---------------- review states shared by both hosts ----------------
     'link-*' states of profile-edit and topic-detail. run(host, state) puts the frame on screen. */
  const N = P.stateNames = P.stateNames || {};
  const STATES = {
    'link-start': ['6 未绑定', () => S.reset(), 0],
    'link-phone': ['7 填号码', () => S.reset(), { step: 'phone' }],
    'link-phone-filled': ['7 已填号码', () => S.reset(), { step: 'phone', phone: SAMPLE, focus: true }],
    'link-confirm': ['7 发送确认', () => S.reset(), { step: 'phone', phone: SAMPLE }, (h, api) => api.confirm()],
    'link-phone-daily': ['7 今日上限', () => S.reset({ daily: true }), { step: 'phone', phone: SAMPLE, err: 'daily' }],
    'link-code': ['8 填验证码', () => S.reset(), { step: 'code', code: '48' }],
    'link-code-wrong': ['8 验证码错误', () => S.reset({ tries: 1 }), { step: 'code', code: '000000', err: 'wrong' }],
    'link-code-locked': ['8 次数太多', () => S.reset({ tries: 5, lockedUntil: Date.now() + 300000 }), { step: 'code', code: '000000', err: 'tooMany' }],
    'link-code-daily': ['8 今日上限', () => S.reset({ daily: true }), { step: 'code', err: 'daily', wait: 0 }],
    'link-code-offline': ['8 没有网络', () => S.reset({ offline: true }), { step: 'code', code: '482913', err: 'offline' }],
    'link-done': ['9 已绑定', () => S.reset({ kase: 'free', phone: SAMPLE }), 0, () => P.toast(T.linked())],
    'link-done-empty': ['9 空账号已并入', () => S.reset({ kase: 'emptyOther', phone: SAMPLE }), 0, () => P.toast(T.linked())],
    'link-done-switched': ['9 换到原账号', () => S.reset({ kase: 'thisEmpty', phone: SAMPLE, switched: true }), 0, () => P.toast(T.linked())],
    'link-owned': ['9 已购买本主题', () => S.reset({ kase: 'thisEmpty', phone: SAMPLE, owned: true, switched: true }), 0],
    'link-join': ['10 合并？本账号为空', () => S.reset({ kase: 'thisEmpty' }), { step: 'code', code: '482913' }, (h) => askJoin(h, SAMPLE)],
    'link-join-empty': ['10 合并？对方为空', () => S.reset({ kase: 'emptyOther' }), { step: 'code', code: '482913' }, (h) => askJoin(h, SAMPLE)],
    'link-expired': ['10 确认已过期', () => S.reset({ kase: 'expired' }), 0, () => P.toast(T.expired())],
    'link-both': ['11 两边都有内容', () => S.reset({ kase: 'both' }), { step: 'code', code: '482913' }, (h) => askSupport(h, SAMPLE)],
    'link-frozen': ['11 需要客服', () => S.reset({ kase: 'frozen' }), { step: 'code', code: '482913' }, (h) => askSupport(h, SAMPLE, true)],
    'link-joining': ['合并处理中', () => S.reset({ kase: 'both', joining: true }), 0],
    'link-cancelled': ['取消后', () => S.reset(), 0],
  };
  Object.keys(STATES).forEach((k) => { N[k] = STATES[k][0]; });
  Object.assign(N, { 'session-expired': 'B 登录过期', phone: '号码', code: '验证码' });
  S.states = (skip) => Object.keys(STATES).filter((k) => !(skip || []).includes(k));
  /* called from the page's render (prepare) and bind (show); a re-render of the same entry does not replay it */
  S.prepare = (ctx) => { const s = STATES[ctx.state]; if (s && ctx.params.__lk !== ctx.state) { s[1](); return true; } return false; };
  S.run = (ctx, hostName) => {
    const s = STATES[ctx.state];
    if (!s) { ctx.params.__lk = ''; return; }
    if (ctx.params.__lk === ctx.state) return; ctx.params.__lk = ctx.state;
    const h = S.hosts[hostName]; const want = ctx.params;
    setTimeout(() => {
      if (want.__lk !== ctx.state) return;
      if (h.show) h.show(ctx.state);
      let api = null;
      if (s[2]) { const g = Object.assign({ phone: SAMPLE, focus: s[2].step === 'code', resendAt: Date.now() + (s[2].wait === 0 ? 0 : 56000) }, s[2]); if (s[2].step === 'phone' && !s[2].phone) g.phone = ''; if (g.err) g.err = T[g.err](); api = h.open(g, true); }
      if (s[3]) setTimeout(() => s[3](h, api), 420);
    }, 60);
  };
})(window.Proto);
