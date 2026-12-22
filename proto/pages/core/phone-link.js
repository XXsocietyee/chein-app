/* 手机号绑定 / Phone linking (handoff/ACCOUNT-LINK-STORYBOARD-1222.md, approved 12-22).
   One engine for the app frames 6–11 and the mini-program frames 1–5:
   - P.link        what this device knows (number, joining, answers of the simulated server) and the step-by-step flow
   - P.phoneForm   number → confirm card → code, drawn with the approved login form (form kit P.fk). use: 'link' | 'signin'
   Hosts (profile-edit, topic-detail checkout) register themselves in P.link.hosts.
   The approved pages only change in their link-* states and after a tap on the phone row.
   Only the masked number is ever shown for the other account. Texts carry both languages: L(zh, en). */
(function (P) {
  'use strict';
  const phone = document.getElementById('phone');
  const sheetEl = document.getElementById('sheet');
  const esc = P.esc;
  const L = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh);
  const SAMPLE = '13800008001';
  const FK = () => P.fk; // the kit loads after this file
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
    agreed: true, framed: false, hosts: {}, form: null,
    reset(o) { Object.assign(S, { kase: 'thisEmpty', offline: false, daily: false, owned: false, phone: '', orderPhone: '', joining: false, tries: 0, lockedUntil: 0, agreed: true, expired: false }, o || {}); S.changed(); },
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
    settle(number, switched) { S.phone = number; S.orderPhone = ''; S.joining = false; S.framed = false; S.changed(); },
  };

  /* ---------------- look: prototype tokens only (black, white, grey; red for errors) ---------------- */
  const st = document.createElement('style'); st.id = 'phone-link-css';
  st.textContent = `
/* neutral palette of the linking form; the confirm card sits outside it and takes the colours only while the form is open */
.lk,.lk-push,.phone:has(.sheet.on .lk)>.fk-ov{--bg:#1C1C1E;--ink:#FFFFFF;--ink2:#AEAEB2;--ink3:#AEAEB2;--ph:#AEAEB2;--accent:#FFFFFF;--fk-fill:#2C2C2E;--fk-fill-f:#3A3A3C;--fk-fill-e:#3A1714;--fk-err:#FF6961;--fk-pri:#FFFFFF;--fk-on-pri:#000000;--fk-sec:#2C2C2E;--fk-dis:#3A3A3C;--fk-on-dis:#AEAEB2;--fk-glass:#1C1C1E;--fk-clear-x:#3A3A3C;--fk-info-x:#1C1C1E}
.phone:has(.sheet.on .lk)>.fk-kb{background:#2B2B2D}
.phone:has(.sheet.on .lk)>.fk-kb .k:not(.e){background:#6B6B6E;color:#FFFFFF}
.lk{position:absolute;inset:0;display:flex;flex-direction:column;overflow-y:auto;scrollbar-width:none;background:var(--bg);color:var(--ink);text-align:left}
.lk::-webkit-scrollbar{display:none}
.lk-bar{flex:none;display:flex;align-items:center;min-height:44px;margin:20px 16px 8px}
.lk-bar button{height:44px;min-width:44px;border:0;border-radius:22px;background:var(--fk-sec);color:var(--ink);font:600 17px var(--sys);display:grid;place-items:center;padding:0;cursor:pointer}
.lk-bar button.tx{padding:0 16px}
.lk-bar svg{width:21px;height:21px}
.lk>.fk{flex:1 0 auto}
.lk .fk .lt{padding:0}
.lk .fk-f.fixed{cursor:default;opacity:1}.lk .fk-f.fixed .fk-cv{display:none}
.lk .fk-otp input:disabled{opacity:1;-webkit-text-fill-color:currentColor}
.lk .fk-rs button{min-height:44px;opacity:1}
.lk.fk-kbup .fk-dock{bottom:291px}
.lk.fk-kbup>.fk{padding-bottom:291px}
.phone:has(.sheet.on .lk)>.fk-kb{z-index:61;transition:transform .32s var(--spring),filter .25s}
.phone:has(.sheet.on .lk):has(.dialog.on,.asheet.on)>.fk-kb{filter:brightness(.55)}
.phone:has(.sheet.on .lk)>.fk-kb .k{cursor:pointer}
/* the mini-program dialog's caret and number keyboard */
.lk-car{display:inline-block;width:2px;height:20px;margin-left:2px;vertical-align:-3px;background:#F8F8F8;animation:lk-blink 1.1s steps(1) infinite}
@keyframes lk-blink{50%{opacity:0}}
.phone.reduce-motion .lk-car{animation:none!important}
.kpad{flex:none;display:grid;grid-template-columns:repeat(3,1fr);gap:7px 6px;padding:7px 6px 40px;background:#2B2B2D}
.kpad button{height:47px;border:0;border-radius:9px;background:#6B6B6E;color:#fff;font:400 25px var(--sysd);display:grid;place-items:center;cursor:pointer;padding:0;touch-action:manipulation}
.kpad button:active{background:#8A8A8D}.kpad .del{background:none}.kpad .del:active{background:rgba(255,255,255,.12)}.kpad .del svg{width:27px;height:27px}
/* hosts */
.c7-toast.lk-say{width:max-content;max-width:300px;padding-top:10px;padding-bottom:10px}.c7-toast.lk-say>span{white-space:normal}
.dialog:has([data-lkd]) p{text-wrap:pretty}
.sheet:has(.lk-mount){overflow:hidden;padding:0!important}
.sheet:has(.lk-mount)>.grab,.lk-push .grab{display:block!important;position:absolute;left:50%;top:6px;transform:translateX(-50%);margin:0!important;padding:0!important;width:36px!important;height:5px!important;border-radius:3px;background:rgba(255,255,255,.3)!important;z-index:3}
.sheet:has(.lk-mount)>.grab::before,.sheet:has(.lk-mount)>.grab::after,.lk-push .grab::before,.lk-push .grab::after{display:none!important}
.lk-mount{position:absolute;inset:0;animation:none!important;border-radius:38px 38px 0 0;overflow:hidden}
.lk-push{position:absolute;left:0;right:0;top:0;bottom:0;z-index:8;background:var(--bg);transform:translateX(100%);transition:transform .34s cubic-bezier(.2,.85,.25,1);border-radius:38px 38px 0 0;overflow:hidden}
.lk-push.in{transform:none}
.sheet.lk-hold{overflow:hidden}
.phone:has(#stack>.screen[data-page^="mp-"]:last-child) .tabbar{visibility:hidden}
@media (prefers-reduced-motion:reduce){.lk-push{transition:none!important}.lk-car{animation:none!important}}
.phone.reduce-motion .lk-push{transition:none!important}
`;
  document.head.appendChild(st);

  const DEL = '<svg viewBox="0 0 24 24" aria-hidden="true"><path fill="none" stroke="currentColor" stroke-width="1.7" stroke-linejoin="round" stroke-linecap="round" d="M8.6 5.5H20a1.5 1.5 0 0 1 1.5 1.5v10a1.5 1.5 0 0 1-1.5 1.5H8.6L2.8 12zM11.5 9.3l5.4 5.4m0-5.4-5.4 5.4"/></svg>';
  /* the system number keyboard, drawn */
  P.kpad = () => `<div class="kpad" role="group" aria-label="${L('数字键盘', 'Number keyboard')}">${[1, 2, 3, 4, 5, 6, 7, 8, 9].map((n) => `<button data-key="${n}">${n}</button>`).join('')}<span></span><button data-key="0">0</button><button class="del" data-key="del" aria-label="${L('删除', 'Delete')}">${DEL}</button></div>`;

  /* ---------------- P.phoneForm: phone step → code step ----------------
     Fields, code boxes, dock, confirm card and keyboard are the kit's, laid out like the approved login page. */
  P.phoneForm = function (box, o) {
    const signin = o.use === 'signin'; const K = FK(); const login = K.forms.login;
    const f = Object.assign({ step: 'phone', phone: '', code: '', err: '', focus: false, busy: false, resendAt: 0 }, o.start || {});
    let live = true; let lk = null;
    const left = () => Math.max(0, Math.ceil((f.resendAt - Date.now()) / 1000));
    const specs = {
      phone: () => ({
        title: signin ? login.title : L('绑定手机号', 'Link your phone'), sub: signin ? login.sub : L('用于支付和找回账号', 'For payment and account recovery'),
        body: () => [
          K.pick({ k: 'cc', label: '国家或地区', value: '中国大陆', code: '+86', noTail: true }),
          K.field({ k: 'phone', label: '手机号', pre: '+86', re: 'phone', req: 1, value: group(f.phone), focus: f.focus, error: f.err }),
        ],
        pri: { t: T.getCode() }, sec: signin ? { t: login.sec.t, on: { lkf: 'apple' } } : null, legal: signin ? login.legal : '',
      }),
      code: () => ({
        title: T.enterCode(), sub: `${L('已发送到', 'Sent to')} +86 ${group(f.phone)}`,
        body: () => [K.otp({ k: 'code', value: f.code, focus: f.focus, error: f.err, hint: '没收到？', wait: S.locked() ? 0 : left() })],
        pri: { t: signin ? '登录' : L('绑定', 'Link') }, sec: { t: '更换手机号', on: { lkf: 'change' } },
      }),
    };
    const draw = () => {
      if (!live) return;
      const code = f.step === 'code'; const done = code ? f.code.length === 6 : /^1\d{10}$/.test(f.phone);
      const lead = o.host === 'sheet' && !(signin && code) ? `<button class="tx" data-lkf="back">${T.cancel()}</button>` : `<button data-lkf="back" aria-label="${L('返回', 'Back')}">${P.icon('back', 21)}</button>`;
      box.innerHTML = `${o.host === 'push' ? '<span class="grab" aria-hidden="true"></span>' : ''}<div class="lk" data-no-dirty data-lk-step="${f.step}"><div class="lk-bar">${lead}</div>${K.form(specs[f.step](), f.busy ? 'f-loading' : f.err ? 'f-error' : done ? 'f-filled' : 'f-empty')}</div>`;
      lk = box.querySelector('.lk');
      const cc = lk.querySelector('[data-fk="cc"]'); if (cc) { cc.classList.add('fixed'); cc.disabled = true; } // its list would be a sheet over a sheet
      const otp = lk.querySelector('[data-fk-otp]'); if (otp) otp.dataset.auto = 'off'; // the sixth digit runs submit() below
      if (S.locked() && code) { otp.querySelectorAll('input').forEach((i) => { i.disabled = true; }); lk.querySelector('[data-fk-resend]').disabled = true; }
      K.bind(lk);
      if (f.focus && !f.busy) { const i = lk.querySelector('[data-fk-autofocus]'); if (i) i.focus({ preventScroll: true });
        // a field that was just replaced still hides the kit's keyboard 60 ms after its blur: show it again
        const at = lk; setTimeout(() => { const e = document.activeElement; if (live && at === lk && lk.contains(e) && e.matches('input')) e.dispatchEvent(new FocusEvent('focus')); }, 100);
      } else K.kbHide(lk);
    };
    const toCode = () => { Object.assign(f, { step: 'code', code: '', err: '', focus: true, busy: false, resendAt: Date.now() + 60000 }); draw(); };
    const send = () => { f.busy = true; f.focus = false; draw(); setTimeout(() => { if (!live) return; f.busy = false; f.err = S.offline ? T.offline() : S.daily ? T.daily() : ''; if (f.err) draw(); else toCode(); }, 700); };
    const submit = () => {
      if (f.busy || S.locked() || f.code.length < 6) return; f.busy = true; f.focus = false; draw();
      setTimeout(() => {
        if (!live) return; f.busy = false; f.err = S.checkCode(f.code); draw();
        if (f.err) { P.haptic && P.haptic('error'); return; }
        o.onProven(f.phone);
      }, 700);
    };
    const back = () => { if (f.step === 'code') { Object.assign(f, { step: 'phone', code: '', err: '', focus: false, busy: false }); draw(); } else o.onBack(); };
    const confirm = () => { f.focus = false; draw(); const c = login.pri.confirm; K.openConfirm({ title: c.title, value: '+86 ' + group(f.phone), flag: c.flag, legal: c.legal, ok: c.ok, cancel: c.cancel }, () => { if (live) send(); }); };
    const act = { back, change: back, apple: () => o.onProven('') };
    const stop = (e) => { e.preventDefault(); e.stopPropagation(); };
    const onClick = (e) => {
      if (f.busy) { stop(e); return; }
      const a = e.target.closest('[data-lkf]'); if (a) { stop(e); act[a.dataset.lkf](); return; }
      if (e.target.closest('.fk-legal a')) { stop(e); P.toast('已在浏览器中打开'); return; }
      const r = e.target.closest('[data-fk-resend]'); if (r) { stop(e); if (!r.disabled) send(); return; }
      const b = e.target.closest('[data-fk-submit]'); if (!b) return;
      stop(e);
      if (b.getAttribute('aria-disabled') === 'true') { if (f.step === 'phone') K.submit(b, lk); } // the kit shows what is missing
      else if (f.step === 'code') submit(); else confirm();
    };
    const onInput = () => {
      if (f.step === 'phone') { f.phone = lk.querySelector('[data-fk="phone"] input').value.replace(/\D/g, ''); f.err = ''; return; }
      f.code = [...lk.querySelectorAll('[data-fk-otp] input')].map((i) => i.value).join(''); f.err = '';
      if (f.code.length === 6) { const c = f.code; setTimeout(() => { if (live && f.step === 'code' && f.code === c) submit(); }, 250); }
    };
    // after a wrong code the next tap on the boxes starts over
    const onFocus = (e) => {
      const otp = f.step === 'code' && f.err && f.code && e.target.closest('[data-fk-otp]'); if (!otp) return;
      f.code = ''; f.err = ''; const ins = [...otp.querySelectorAll('input')]; ins.forEach((i) => { i.value = ''; });
      otp.classList.remove('err'); otp.nextElementSibling.classList.remove('on'); ins[0].focus();
    };
    const hold = (e) => { if (e.target.closest('button') && !e.target.closest('.fk-x')) e.preventDefault(); }; // a button does not take the keyboard away
    box.addEventListener('click', onClick, true); box.addEventListener('input', onInput); box.addEventListener('focusin', onFocus); box.addEventListener('mousedown', hold);
    const api = {
      f, draw, confirm,
      destroy: () => { if (!live) return; live = false; K.kbHide(lk); box.removeEventListener('click', onClick, true); box.removeEventListener('input', onInput); box.removeEventListener('focusin', onFocus); box.removeEventListener('mousedown', hold); if (S.form === api) S.form = null; },
    };
    if (S.form) S.form.destroy();
    S.form = api; draw();
    return api;
  };
  /* the kit's drawn number keyboard types into the linking form */
  const drawnKey = (e) => { const k = e.target.closest('.fk-kb .k'); const i = document.activeElement; return k && i && i.matches('.lk input') ? [k.textContent, i] : null; };
  document.addEventListener('mousedown', (e) => { if (drawnKey(e)) e.preventDefault(); });
  document.addEventListener('click', (e) => {
    const h = drawnKey(e); if (!h) return; const [k, i] = h; const otp = i.closest('[data-fk-otp]');
    if (/\d/.test(k)) i.value = otp ? k : i.value + k;
    else if (k === '⌫') { if (otp && !i.value) { i.dispatchEvent(new KeyboardEvent('keydown', { key: 'Backspace', bubbles: true })); const n = document.activeElement; n.dispatchEvent(new Event('input', { bubbles: true })); return; } i.value = i.value.slice(0, -1); } else return;
    i.dispatchEvent(new Event('input', { bubbles: true }));
  });

  /* ---------------- alerts: the existing dialog; buttons call back ---------------- */
  let cb = {};
  const dialogEl = document.getElementById('dialog');
  function dialog(cfg, ok, cancel, more) {
    cb = { ok, cancel, more };
    P.openDialog({ title: cfg.title, msg: cfg.msg, ok: cfg.ok, cancel: cfg.cancel || T.cancel(), alert: true, then: { lkd: 'ok' }, alt: cfg.more ? { t: cfg.more, on: { lkd: 'more' } } : null });
  }
  S.dialog = dialog;
  dialogEl.addEventListener('click', (e) => {
    if (!dialogEl.querySelector('[data-lkd]')) return;
    const b = e.target.closest('[data-lkd],[data-close]'); if (!b) return;
    e.stopPropagation(); const fn = cb[b.dataset.lkd || 'cancel']; P.closeTop(); if (fn) fn();
  });

  /* a toast that may take two lines (the English one does not fit on one) */
  const say = (t) => { P.toast(t); const l = document.querySelectorAll('.c7-toast'); if (l.length) l[l.length - 1].classList.add('lk-say'); };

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
      if (S.kase === 'expired') { host.close(); say(T.expired()); return; }
      finish(host, number, S.kase === 'thisEmpty');
    }, () => host.close());
  }
  function askSupport(host, number, frozen) {
    const support = () => { S.joining = true; S.framed = false; S.changed(); host.close(); setTimeout(() => host.contact(), 380); };
    const cfg = { title: T.review(), msg: T.reviewMsg(host.pays) };
    if (host.pays) dialog(Object.assign(cfg, { ok: T.payOn(), more: T.support() }), () => { S.orderPhone = number; S.changed(); host.close(true); }, () => host.close(), support);
    else dialog(Object.assign(cfg, { ok: T.support() }), support, () => host.close());
  }
  S.askJoin = askJoin; S.askSupport = askSupport;

  /* 联系我们 menu (settings → 联系我们), opened from the alert */
  S.contactMenu = () => P.openActionSheet({ title: L('客服时间 9:00–21:00', 'Support hours 9:00–21:00'), items: [
    { t: L('在线客服', 'Live support'), lk: 'chat' }, { t: L('拨打 152 2902 0419', 'Call 152 2902 0419'), lk: 'call' }, { t: L('复制客服邮箱', 'Copy support email'), lk: 'mail' }] });

  /* host helpers (data.js has already filled P.sheets) */
  P.sheets['phone-link'] = () => ({ html: '<div class="lk-mount" data-close-own></div>', full: true });
  /* from a page: a standard sheet */
  S.openSheet = (host, start, use) => {
    P.openSheet('phone-link');
    const box = sheetEl.querySelector('.lk-mount');
    return P.phoneForm(box, { use: use || 'link', host: 'sheet', start, onBack: () => host.close(), onProven: use === 'signin' ? host.signedIn : proven(host) });
  };
  /* from checkout, already a sheet: pushed inside it */
  S.pushIn = (host, start, instant) => {
    const old = sheetEl.querySelector('.lk-push'); if (old) old.remove();
    const p = document.createElement('div'); p.className = 'lk-push';
    sheetEl.classList.add('lk-hold'); sheetEl.appendChild(p);
    if (instant || reduced()) p.classList.add('in'); else requestAnimationFrame(() => requestAnimationFrame(() => p.classList.add('in')));
    return P.phoneForm(p, { use: 'link', host: 'push', start, onBack: () => host.close(), onProven: proven(host) });
  };
  S.popIn = () => {
    const p = sheetEl.querySelector('.lk-push'); sheetEl.classList.remove('lk-hold'); if (!p) return;
    p.classList.remove('in'); if (S.form) S.form.destroy(); setTimeout(() => p.remove(), reduced() ? 0 : 340);
  };
  new MutationObserver(() => {
    if (sheetEl.classList.contains('lk-hold') && !sheetEl.querySelector('.lk-push')) sheetEl.classList.remove('lk-hold');
    if (S.form && (!sheetEl.classList.contains('on') || !sheetEl.querySelector('.lk')) && S.formShown) { S.form.destroy(); S.formShown = false; } else if (S.form && sheetEl.classList.contains('on')) S.formShown = true;
  }).observe(sheetEl, { childList: true, attributes: true, attributeFilter: ['class'] });
  // the pushed form is not dragged like the sheet itself
  sheetEl.addEventListener('pointerdown', (e) => { if (e.target.closest('.lk-push')) e.stopPropagation(); }, true);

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
  });

  /* ---------------- companion B (app): sign-in expired while typing ----------------
     Shown over the approved participant form, from the frame list only. */
  S.askExpired = () => { S.expired = true; dialog({ title: L('登录已过期', 'Session expired'), msg: L('填写的内容还在', 'What you typed is still here.'), ok: L('重新登录', 'Sign in again'), cancel: L('先逛一逛', 'Browse first') },
    () => { const h = { close: () => P.closeOverlays(), signedIn: () => { S.expired = false; P.closeOverlays(); } }; setTimeout(() => S.openSheet(h, {}, 'signin'), 320); },
    () => { S.expired = false; P.nav.switchTab('home', { state: 'signed-out' }); }); };
  document.addEventListener('click', (e) => { if (S.expired && e.target.closest('.screen[data-page="address-edit"] [data-fk-submit]')) { e.stopPropagation(); e.preventDefault(); S.askExpired(); } }, true);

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
    'link-done-switched': ['9 换到原账号', () => S.reset({ kase: 'thisEmpty', phone: SAMPLE }), 0, () => P.toast(T.linked())],
    'link-owned': ['9 已购买本主题', () => S.reset({ kase: 'thisEmpty', phone: SAMPLE, owned: true }), 0],
    'link-join': ['10 合并？本账号为空', () => S.reset({ kase: 'thisEmpty' }), { step: 'code', code: '482913' }, (h) => askJoin(h, SAMPLE)],
    'link-join-empty': ['10 合并？对方为空', () => S.reset({ kase: 'emptyOther' }), { step: 'code', code: '482913' }, (h) => askJoin(h, SAMPLE)],
    'link-expired': ['10 确认已过期', () => S.reset({ kase: 'expired' }), 0, () => say(T.expired())],
    'link-both': ['11 两边都有内容', () => S.reset({ kase: 'both' }), { step: 'code', code: '482913' }, (h) => askSupport(h, SAMPLE)],
    'link-frozen': ['11 需要客服', () => S.reset({ kase: 'frozen' }), { step: 'code', code: '482913' }, (h) => askSupport(h, SAMPLE, true)],
    'link-joining': ['合并处理中', () => S.reset({ kase: 'both', joining: true }), 0],
    'link-cancelled': ['取消后', () => S.reset(), 0],
  };
  Object.keys(STATES).forEach((k) => { N[k] = STATES[k][0]; });
  S.states = (skip) => Object.keys(STATES).filter((k) => !(skip || []).includes(k));
  /* prepare runs before the page's render, run after its bind; a re-render of the same entry does not replay it.
     A number that only a frame put there does not leak into the resting pages. */
  S.prepare = (ctx) => {
    const s = STATES[ctx.state];
    if (s) { if (ctx.params.__lk !== ctx.state) { s[1](); S.framed = true; } return; }
    if (S.framed && !S.keep) { Object.assign(S, { phone: '', orderPhone: '', joining: false, owned: false, framed: false }); S.changed(); }
  };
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
    }, 420); // after the last screen has left: that hides the kit's keyboard
  };

  /* the two app pages get the link-* states; their own states stay as they are */
  const start0 = P.start;
  P.start = function () {
    [['profile-edit', 'profile', ['link-owned']], ['topic-detail', 'checkout', ['link-joining']]].forEach(([id, host, skip]) => {
      const def = P.pages[id]; if (!def) return; const r0 = def.render; const b0 = def.bind;
      def.states = def.states.concat(S.states(skip));
      def.render = function (ctx) { S.prepare(ctx); return r0.call(this, ctx); };
      def.bind = function (root, ctx) { if (b0) b0.call(this, root, ctx); S.run(ctx, host); };
    });
    return start0.apply(this, arguments);
  };
})(window.Proto);
