/* Review panel entry 'Phone linking': the 11 frames, every case of storyboard section 2 and the two companion moments,
   in storyboard order. Each button jumps straight to the frame, from the checkout or from the profile. */
(function (P) {
  'use strict';
  const S = P.link; const L = S.L; const esc = P.esc;
  let start = 'checkout', cur = '';
  const APP = { checkout: ['topic-detail', { id: 't1' }], profile: ['profile-edit', {}] };
  const MP = { checkout: 'mp-checkout', profile: 'mp-profile' };
  /* [label, [[chip, page | 'app' | 'mp', state, only this start]]] */
  const FRAMES = () => [
    [L('小程序', 'Mini-program')],
    ['1', L('还没绑定', 'Phone missing'), [['', 'mp', 'mp-start'], [L('先点支付', 'Pay first'), 'mp', 'mp-alert', 'checkout']]],
    ['2', L('微信步骤', 'WeChat step'), [['', 'mp', 'mp-wechat']]],
    ['3', L('已绑定', 'Phone linked'), [['', 'mp', 'mp-linked'], [L('换到原账号', 'After a switch'), 'mp', 'mp-switched'], [L('已购买', 'Already purchased'), 'mp', 'mp-owned', 'checkout']]],
    ['4', L('合并到一个账号？', 'Join into one account?'), [['', 'mp', 'mp-join'], [L('验证码', 'Code'), 'mp', 'mp-code']]],
    ['5', L('两个账号都有内容', 'Both have content'), [['', 'mp', 'mp-both'], [L('第一版', 'First build'), 'mp', 'mp-both-first', 'checkout'], [L('合并处理中', 'Joining'), 'mp', 'mp-joining', 'profile']]],
    ['App'],
    ['6', L('起点', 'Start'), [['', 'app', 'link-start']]],
    ['7', L('填号码', 'Enter the number'), [['', 'app', 'link-phone'], [L('已填', 'Filled'), 'app', 'link-phone-filled'], [L('发送确认', 'Confirm'), 'app', 'link-confirm']]],
    ['8', L('填验证码', 'Enter the code'), [['', 'app', 'link-code']]],
    ['9', L('回到原处', 'Back where they were'), [['', 'app', 'link-done'], [L('换到原账号', 'After a switch'), 'app', 'link-done-switched'], [L('已购买', 'Already purchased'), 'app', 'link-owned', 'checkout']]],
    ['10', L('合并到一个账号？', 'Join into one account?'), [['', 'app', 'link-join']]],
    ['11', L('两个账号都有内容', 'Both have content'), [['', 'app', 'link-both'], [L('合并处理中', 'Joining'), 'app', 'link-joining', 'profile']]],
    [L('情况', 'Cases')],
    ['', L('验证码错误或过期', 'Wrong or expired code'), [['8', 'app', 'link-code-wrong'], ['4', 'mp', 'mp-code-wrong']]],
    ['', L('尝试次数过多', 'Too many attempts'), [['8', 'app', 'link-code-locked']]],
    ['', L('今日次数用完', 'Too many codes today'), [['4', 'mp', 'mp-code-daily'], ['7', 'app', 'link-phone-daily'], ['8', 'app', 'link-code-daily']]],
    ['', L('没有网络', 'No connection'), [['2→3', 'mp', 'mp-offline'], ['4', 'mp', 'mp-code-offline'], ['8', 'app', 'link-code-offline']]],
    ['', L('号码没有账号', 'Number is free'), [['3', 'mp', 'mp-linked'], ['9', 'app', 'link-done']]],
    ['', L('号码在空账号上', 'Number on an empty account'), [['4', 'mp', 'mp-join-empty'], ['3', 'mp', 'mp-linked-empty'], ['10', 'app', 'link-join-empty'], ['9', 'app', 'link-done-empty']]],
    ['', L('本账号为空', 'This account empty'), [['4', 'mp', 'mp-join'], ['3', 'mp', 'mp-switched'], ['10', 'app', 'link-join'], ['9', 'app', 'link-done-switched']]],
    ['', L('两边都有内容', 'Both have content'), [['5', 'mp', 'mp-both'], ['11', 'app', 'link-both']]],
    ['', L('确认超过 10 分钟', 'Join waited over 10 minutes'), [['4', 'mp', 'mp-expired'], ['10', 'app', 'link-expired']]],
    ['', L('账号冻结或冲突', 'Frozen or conflicting account'), [['5', 'mp', 'mp-frozen'], ['11', 'app', 'link-frozen']]],
    ['', L('取消', 'Cancel'), [['1', 'mp', 'mp-cancelled'], ['2', 'mp', 'mp-declined'], ['6', 'app', 'link-cancelled']]],
    [L('另外两处', 'Companion moments')],
    ['A', L('暂不同意隐私协议', 'Said no to the privacy agreement'), [[L('小程序', 'Mini-program'), 'mp-home', 'mp-gate'], [L('再次打开', 'Next launch'), 'mp-home', 'mp-guest'], ['App', 'home', 'privacy'], [L('再次打开', 'Next launch'), 'home', 'signed-out']]],
    ['B', L('登录过期', 'Sign-in expired'), [[L('小程序', 'Mini-program'), 'mp-checkout', 'mp-signin'], ['App', 'address-edit', 'f-filled']]],
  ];
  const KASES = () => [['free', L('没有账号', 'Free')], ['emptyOther', L('空账号', 'Empty account')], ['thisEmpty', L('有内容，本账号为空', 'Has content, this one empty')], ['both', L('两边都有内容', 'Both have content')], ['frozen', L('冻结或冲突', 'Frozen or conflict')], ['expired', L('确认超时', 'Join expired')]];

  S.go = (page, state, from) => {
    if (from) start = from;
    P.closeOverlays();
    S.agreed = true;
    const root = document.getElementById('toast'); if (root) root.classList.remove('show'); document.querySelectorAll('.c7-toasts>*').forEach((x) => x.remove());
    S.expired = false;
    if (page === 'home') P.nav.switchTab('home', { state });
    else {
      const app = page === 'app'; const id = app ? APP[start][0] : page === 'mp' ? MP[start] : page;
      if (id === 'mp-home') P.nav.switchTab(id, { state }); else P.nav.switchTab(id.startsWith('mp-') ? 'mp-home' : id === 'topic-detail' ? 'home' : 'me');
      if (id !== 'mp-home') P.nav.push(id, app ? Object.assign({}, APP[start][1]) : {}, state);
      if (id === 'address-edit') setTimeout(() => { if (cur === page + '/' + state) S.askExpired(); }, 600);
    }
    cur = page + '/' + state; draw();
    if (innerWidth <= 820) document.getElementById('phone').scrollIntoView({ block: 'start', behavior: S.reduced() ? 'auto' : 'smooth' });
  };

  const st = document.createElement('style');
  st.textContent = `
.pl{color:#C7C7C7}.pl .hd{margin:14px 0 4px;font:600 13px var(--sys);color:#F8F8F8}
.pl .rw{display:grid;grid-template-columns:24px 1fr;gap:4px 6px;align-items:center;padding:3px 0}
.pl .rw.c{grid-template-columns:1fr auto}
.pl .rw>i{font:600 13px var(--sys);font-style:normal;color:#A8A8A8;text-align:right;padding-right:2px}
.pl .ch{display:flex;flex-wrap:wrap;gap:6px}
.pl button{min-height:32px;padding:4px 11px;border:0;border-radius:16px;background:#2A2A2E;color:#E4E4E6;font:500 13px var(--sys);cursor:pointer;text-align:left}
.pl button:hover{background:#38383D}.pl button.sel{background:#F8F8F8;color:#000}
.pl .sg{display:grid;grid-template-columns:1fr 1fr;gap:4px;padding:3px;border-radius:18px;background:#1C1C20;margin-top:4px}.pl .sg button{background:none;text-align:center}.pl .sg button.sel{background:#F8F8F8}
.pl button:disabled{opacity:.4;cursor:default}
@media (max-width:820px){.pl button{min-height:44px;min-width:44px;text-align:center;border-radius:22px;padding:4px 14px}.pl .sg{border-radius:25px}}`;
  document.head.appendChild(st);
  const panel = document.querySelector('.panel'); if (!panel) return;
  const box = document.createElement('div'); box.className = 'box pl'; box.id = 'pp-phone-link';
  const after = panel.querySelectorAll('.box')[1]; if (after) after.after(box); else panel.appendChild(box);
  function draw() {
    const chip = ([t, page, state, only], fb) => `<button data-go="${page}|${state}" class="${cur === page + '/' + state ? 'sel' : ''}"${only && only !== start ? ` data-only="${only}"` : ''}>${esc(t || fb)}</button>`;
    box.innerHTML = `<h2>${L('手机号绑定', 'Phone linking')}</h2>
      <div class="hd">${L('从哪里开始', 'Start from')}</div><div class="sg">${[['checkout', L('结算', 'Checkout')], ['profile', L('个人资料', 'Profile')]].map(([k, t]) => `<button data-from="${k}" class="${k === start ? 'sel' : ''}" aria-pressed="${k === start}">${t}</button>`).join('')}</div>
      ${FRAMES().map((r) => (r.length === 1 ? `<div class="hd">${esc(r[0])}</div>` : /[AB]/.test(r[0])
        ? `<div class="rw"><i>${r[0]}</i><span>${esc(r[1])}</span><i></i><div class="ch">${r[2].map((c) => chip(c, r[1])).join('')}</div></div>` : r[0]
        ? `<div class="rw"><i>${r[0]}</i><div class="ch">${r[2].map((c) => chip(c, r[1])).join('')}</div></div>`
        : `<div class="rw c"><span>${esc(r[1])}</span><div class="ch">${r[2].map((c) => chip(c, r[1])).join('')}</div></div>`)).join('')}
      <div class="hd">${L('自己点一遍：这个号码', 'Tap it yourself: this number is')}</div><div class="ch">${KASES().map(([k, t]) => `<button data-kase="${k}" class="${S.kase === k ? 'sel' : ''}" aria-pressed="${S.kase === k}">${esc(t)}</button>`).join('')}</div>
      <div class="ch" style="margin-top:6px"><button data-flag="offline" class="${S.offline ? 'sel' : ''}" aria-pressed="${S.offline}">${L('没有网络', 'No connection')}</button><button data-flag="daily" class="${S.daily ? 'sel' : ''}" aria-pressed="${S.daily}">${L('今日次数用完', 'Daily limit')}</button></div>`;
  }
  box.addEventListener('click', (e) => {
    const b = e.target.closest('button'); if (!b) return; const d = b.dataset;
    if (d.from) { start = d.from; const [p, s] = cur.split('/'); if (p === 'app' || p === 'mp') S.go(p, s); else S.go('app', 'link-start'); return; }
    if (d.kase) { S.kase = d.kase; draw(); return; }
    if (d.flag) { S[d.flag] = !S[d.flag]; draw(); return; }
    if (d.go) { const [p, s] = d.go.split('|'); S.go(p, s, d.only); }
  });
  S.onChange = draw; draw();
  const set0 = P.setLang; P.setLang = (l) => { set0(l); draw(); if (l === 'en' && cur) { const [p, s] = cur.split('/'); S.go(p, s); } };
  // opened or reloaded on a deep link (#/page?state=…): mark the matching button
  const m = location.hash.match(/^#\/([\w-]+)\?state=([\w-]+)/);
  if (m) { const app = Object.keys(APP).find((k) => APP[k][0] === m[1]), mp = Object.keys(MP).find((k) => MP[k] === m[1]); if (app || mp) start = app || mp; cur = (app && /^link-/.test(m[2]) ? 'app' : mp && m[2] !== 'mp-signin' ? 'mp' : m[1]) + '/' + m[2]; draw(); }
})(window.Proto);
