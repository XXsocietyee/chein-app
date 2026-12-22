/* ui-1 · 12-22 · 登录密码 (chein-app #848). Drawn only with the approved form kit P.fk (zzzzz-forms-1219g).
   1. login          password-offered: the approved phone page with a text button 密码登录 beside its help line (only when the
                     server offers it); password-empty · password · password-error · password-locked · password-loading.
                     The approved states of the page are unchanged.
   2. login-password 设置 → 登录密码: SMS code + new password, 保存 docked. States normal · filled · code-error · too-simple · saving
   3. settings       the row 登录密码 (states password-set · password-unset). The other settings states stay as approved.
   References (names and links only): Klook mobbin.com/screens/f6554a7f-e6fe-48e3-9612-adba91d69b28 and Muse
   mobbin.com/screens/b3ae1d22-ec5c-473d-8d7e-203ba484a82b (switch as a text button under the field), Lightyear
   mobbin.com/screens/7a9902ee-11b8-45ad-8cac-5544a0330b37 (floating label + eye), Venmo
   mobbin.com/screens/552e3ff3-cf85-40f7-8ecf-d3e2b6706630 (new password, docked Save, other devices signed out). */
(function (P) {
  'use strict';
  const FK = P.fk; if (!FK) return;
  const F = FK.field;
  Object.assign(P.icons, {
    'lp-eye': '<path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" d="M2.2 12S5.8 5.3 12 5.3 21.8 12 21.8 12 18.2 18.7 12 18.7 2.2 12 2.2 12z"/><circle cx="12" cy="12" r="3.1" fill="none" stroke="currentColor" stroke-width="1.8"/>',
    'lp-eye-off': '<path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" d="M2.2 12S5.8 5.3 12 5.3 21.8 12 21.8 12 18.2 18.7 12 18.7 2.2 12 2.2 12z"/><circle cx="12" cy="12" r="3.1" fill="none" stroke="currentColor" stroke-width="1.8"/><path stroke="currentColor" stroke-width="1.8" stroke-linecap="round" d="M4.6 3.8 19.4 20.2"/>',
    'lp-key': '<path fill="currentColor" fill-rule="evenodd" d="M15.4 2.4a6.2 6.2 0 0 0-5.9 8.1L2.9 17a1 1 0 0 0-.3.7v2.9c0 .6.4 1 1 1h3.2c.5 0 1-.4 1-1v-1.5h1.6c.5 0 1-.4 1-1v-1.6h1.4a1 1 0 0 0 .7-.3l1-1A6.2 6.2 0 1 0 15.4 2.4m1.5 6.5a1.8 1.8 0 1 1 0-3.6 1.8 1.8 0 0 1 0 3.6"/>',
  });
  window.__EN = Object.assign(window.__EN || {}, {
    '密码登录': 'Password Sign-In', '验证码登录': 'Code Sign-In', '密码': 'Password', '显示密码': 'Show Password', '隐藏密码': 'Hide Password',
    '手机号或密码错误': 'Incorrect phone number or password', '尝试次数过多，请 10 分钟后重试': 'Too many attempts. Try again in 10 minutes.',
    '忘记密码': 'Forgot password', '通过验证码登录后，可在「设置 · 登录密码」中重新设置。': 'Sign in with a code, then set a new one in Settings · Password.',
    '登录密码': 'Password', '已设置': 'Set', '未设置': 'Not Set', '短信验证码': 'SMS verification code', '新密码': 'New Password', '至少 8 位': 'At least 8 characters',
    '验证码错误或已过期': 'Incorrect or expired code', '密码至少 8 位，不能过于简单': 'Use at least 8 characters and avoid common passwords',
    '保存后，其他设备将退出登录': 'Saving signs out your other devices', '密码已保存，其他设备已退出登录': 'Password saved. Other devices signed out.',
  });

  const style = document.createElement('style');
  style.textContent = `
.lp-g{position:relative}
.lp-g .fk-m,.lp-g .fk-h{margin-right:112px}
.lp-g.en .fk-m,.lp-g.en .fk-h{margin-right:140px}
.lp-g.bare{min-height:88px}
.lp-sw{position:absolute;top:51px;right:8px;height:44px;padding:0 12px;border:0;background:none;color:var(--ink);font:600 15px var(--sys);cursor:pointer}
.lp-sw:active,.lp-eye:active{opacity:.6}
.lp-eye{flex:0 0 auto;width:44px;height:44px;margin-right:-12px;border:0;padding:0;background:none;color:var(--ink2);display:grid;place-items:center;cursor:pointer}
.lp-eye svg{width:22px;height:22px}
.lp-c .fk-f{width:calc(100% - 124px)}
.lp-get{position:absolute;top:0;right:0;width:116px;height:58px;border:0;border-radius:29px;background:var(--fk-sec);color:var(--ink);font:600 14px var(--sys);cursor:pointer;font-variant-numeric:tabular-nums}
.lp-get:active{transform:scale(.97)}
.lp-get[disabled]{color:var(--ink3);transform:none}
#phone #stack .screen[data-page="login-password"] .fk .lt{margin-left:0!important;margin-right:0!important}`;
  document.head.appendChild(style);

  /* the kit field with a hidden value and an eye in place of the clear button */
  const secret = (o) => F(o).replace('<input type="text"', '<input type="password"')
    .replace(/<button class="fk-x"[\s\S]*?<\/button>/, `<button class="lp-eye" type="button" data-lp-eye aria-label="显示密码">${P.icon('lp-eye', 22)}</button>`);
  const withSwitch = (html, text, to, bare) => `<div class="fk-grp lp-g${bare ? ' bare' : ''}${P.lang && P.lang() === 'en' ? ' en' : ''}">${html}<button class="lp-sw" type="button" data-lp-to="${to}">${text}</button></div>`;

  let phone = ''; // typed on one side, kept on the other
  const bind = (root) => {
    const i = root.querySelector('[data-fk="phone"] input');
    if (i && phone && !i.value) { i.value = phone; i.dispatchEvent(new Event('input')); }
    root.querySelectorAll('[data-lp-to]').forEach((b) => b.addEventListener('click', () => { phone = i ? i.value : ''; if (P.haptic) P.haptic('selection'); P.nav.setState(b.dataset.lpTo); }));
    root.querySelectorAll('[data-lp-eye]').forEach((b) => {
      b.addEventListener('mousedown', (e) => e.preventDefault());
      b.addEventListener('click', (e) => {
        e.preventDefault(); e.stopPropagation();
        const f = b.closest('.fk-f').querySelector('input'); const show = f.type === 'password'; f.type = show ? 'text' : 'password';
        b.innerHTML = P.icon(show ? 'lp-eye-off' : 'lp-eye', 22); b.setAttribute('aria-label', P.t ? P.t(show ? '隐藏密码' : '显示密码') : (show ? '隐藏密码' : '显示密码'));
      });
    });
  };

  /* ---------- 1 · login: the approved phone page + the password way ---------- */
  const passwordSpec = (code, kind) => ({
    title: code.title, sub: code.sub, glow: true, legal: code.legal, sec: code.sec, bind,
    help: { title: '忘记密码', body: '通过验证码登录后，可在「设置 · 登录密码」中重新设置。' },
    body: (st) => [
      code.body(Object.assign({}, st, { error: false, focus: false }))[0],
      F({ k: 'phone', label: '手机号', pre: '+86', re: 'phone', req: 1, value: st.v('138 0000 0000') }),
      withSwitch(secret({ k: 'password', label: '密码', req: 1, value: kind === 'wrong' ? '' : st.v('sample-text'), error: kind === 'wrong' ? '手机号或密码错误' : kind === 'locked' ? '尝试次数过多，请 10 分钟后重试' : '' }), '验证码登录', 'password-offered', true),
    ],
    pri: { t: '登录', then: { toast: '已登录', back: true } },
  });
  const wrap0 = FK.wrap;
  FK.wrap = (id, spec, o) => {
    if (id === 'login') {
      // the approved states stay as they are; the page with the button is a state of its own (the server offers it or not)
      const offered = Object.assign({}, spec, { bind, body: (st) => { const b = spec.body(st); b[1] = withSwitch(b[1], '密码登录', 'password-empty'); return b; } });
      o.extra = Object.assign({}, o.extra, {
        'password-offered': { spec: offered, as: 'f-empty' },
        'password-empty': { spec: passwordSpec(spec), as: 'f-empty' }, password: { spec: passwordSpec(spec), as: 'f-filled' },
        'password-error': { spec: passwordSpec(spec, 'wrong'), as: 'f-error' }, 'password-locked': { spec: passwordSpec(spec, 'locked'), as: 'f-error' },
        'password-loading': { spec: passwordSpec(spec), as: 'f-loading' },
      });
    }
    return wrap0(id, spec, o);
  };

  /* ---------- 2 · 设置 → 登录密码 ---------- */
  P.page({ id: 'login-password', title: '登录密码', area: '我的', route: '', parent: 'settings', states: ['normal'], nav: { title: '' }, render: () => '' });
  P.parents['login-password'] = 'settings';
  const setSpec = (kind) => ({
    title: '登录密码', sub: '+86 138 **** 0000',
    body: (st) => [
      `<div class="fk-grp lp-g lp-c">${F({ k: 'code', label: '短信验证码', re: 'digits', min: 6, max: undefined, msg: '验证码错误或已过期', req: 1, value: kind === 'code' ? '' : st.v('482913', '48'), focus: st.focus, error: kind === 'code' ? '验证码错误或已过期' : '' }).replace('<input type="text"', '<input type="text" maxlength="6"')}<button class="lp-get" type="button" data-lp-get>${st.empty ? '获取验证码' : '重新获取'}</button></div>`,
      secret({ k: 'new', label: '新密码', req: 1, min: 8, msg: '密码至少 8 位，不能过于简单', help: '至少 8 位', value: kind === 'simple' ? '1234' : st.v('sample-text'), error: kind === 'simple' ? '密码至少 8 位，不能过于简单' : '' }),
    ],
    pri: { t: '保存', then: { toast: '密码已保存，其他设备已退出登录', back: true } },
    legal: '保存后，其他设备将退出登录',
    bind: (root) => {
      bind(root);
      root.querySelectorAll('[data-lp-get]').forEach((b) => b.addEventListener('click', () => {
        let s = 60; b.disabled = true; P.toast('验证码已发送'); const f = root.querySelector('[data-fk="code"] input'); if (f) f.focus();
        const tick = () => { if (!b.isConnected) return; if (s <= 0) { b.disabled = false; b.textContent = P.t ? P.t('重新获取') : '重新获取'; return; } b.textContent = `${s}s`; s -= 1; setTimeout(tick, 1000); }; tick();
      }));
    },
  });

  /* ---------- 3 · the row in 设置 ---------- */
  const settings = () => {
    const def = P.pages.settings; if (!def) return;
    const own = { 'password-set': '已设置', 'password-unset': '未设置' }; const r0 = def.render;
    Object.keys(own).forEach((s) => { if (def.states.indexOf(s) < 0) def.states.push(s); });
    def.render = (ctx) => {
      const html = r0(ctx); if (!own[ctx.state]) return html;
      const t = document.createElement('template'); t.innerHTML = html;
      const at = [...t.content.querySelectorAll('.cell')].find((c) => /隐私与定位|Privacy & location/.test(c.textContent));
      if (at) at.insertAdjacentHTML('afterend', P.ui.cell({ tint: '#8E8E93', icon: 'lp-key', title: '登录密码', value: own[ctx.state], on: { push: 'login-password' } }));
      return t.innerHTML;
    };
  };

  const start0 = P.start;
  P.start = function () {
    try {
      settings();
      wrap0('login-password', setSpec(), { map: { normal: 'f-empty' }, extra: {
        filled: { spec: setSpec(), as: 'f-filled' }, 'code-error': { spec: setSpec('code'), as: 'f-error' },
        'too-simple': { spec: setSpec('simple'), as: 'f-error' }, saving: { spec: setSpec(), as: 'f-loading' } } });
    } catch (e) { console.error(e); }
    return start0.apply(this, arguments);
  };
})(window.Proto);
