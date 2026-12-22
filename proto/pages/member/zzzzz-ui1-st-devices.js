/* ui-1 · lane st-devices (design/ui1-1222 · ui1-settings phone B1) — 登录的设备, page id `signed-in-devices`.
   App-only page (the mini-program has none). Opened from 设置 → 隐私与消息 → 登录的设备; that row belongs to lane
   st-update, so this file only registers the page (parent: settings) and does not touch the settings root.
   Server contract (backend draft, not live): POST /api/session/devices/list → devices[] (this phone first):
   deviceId, deviceName, clientType APP | MINI_PROGRAM | UNKNOWN, system, signedInAt, lastActiveAt (to the hour), current.
   POST /api/session/devices/revoke {deviceId} → revoked 1; POST /api/session/devices/revoke-others → revoked n.
   Errors: SESSION_DEVICE_NOT_FOUND → read the list again; SESSION_DEVICES_RATE_LIMITED (429) → one short line.
   Rules from the brief: several mini-program sessions are one row with a count; its 退出 signs out each of them one
   after the other and stops at the first error with an honest line (how many are left). No location. Times: hours,
   昨天, then the date. Unknown name: 未知设备. The drawn phone is decoration; the text next to it is one element.
   Confirmations are the system confirmation dialog (B action sheet here), not red: red is only for errors.
   data-native notes: page = push (system back, edge swipe), list = native list skinned as the design's cards,
   退出 = button per row (no hidden swipe), confirm = confirmationDialog, toast = status line. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const en = () => (P.lang && P.lang() === 'en');
  const L = (zh, e) => (en() ? e : zh);
  const A = (n) => 'assets/member/st-devices/' + n;

  /* ---------------- sample list (prototype only; the app reads the server) ---------------- */
  const NOW = new Date(2026, 11, 22, 18, 0);
  const H = 3600 * 1000;
  const sample = () => [
    { deviceId: 'd-this', deviceName: 'iPhone 17', clientType: 'APP', system: 'iOS 27.0', signedInAt: new Date(2026, 11, 2, 9), lastActiveAt: NOW, current: true },
    { deviceId: 'd-15', deviceName: 'iPhone 15', clientType: 'APP', system: 'iOS 26.2', signedInAt: new Date(2026, 10, 20, 9), lastActiveAt: new Date(NOW - 3 * H), current: false },
    { deviceId: 'mp-1', deviceName: null, clientType: 'MINI_PROGRAM', system: null, signedInAt: null, lastActiveAt: new Date(2026, 11, 21, 20), current: false },
    { deviceId: 'mp-2', deviceName: null, clientType: 'MINI_PROGRAM', system: null, signedInAt: null, lastActiveAt: new Date(2026, 11, 19, 12), current: false },
    { deviceId: 'mp-3', deviceName: null, clientType: 'MINI_PROGRAM', system: null, signedInAt: null, lastActiveAt: new Date(2026, 11, 10, 12), current: false },
    { deviceId: 'd-x', deviceName: null, clientType: 'UNKNOWN', system: null, signedInAt: null, lastActiveAt: new Date(2026, 11, 1, 12), current: false },
  ];

  /* ---------------- pure helpers (same rules as the native SignedInDevicesModel) ---------------- */
  // hours, 昨天, then the date (with the year when it is not this year). lastActiveAt comes to the hour.
  function when(d) {
    if (!d) return '';
    const h = Math.floor((NOW - d) / H);
    const day = (x) => new Date(x.getFullYear(), x.getMonth(), x.getDate()).getTime();
    const days = Math.round((day(NOW) - day(d)) / (24 * H));
    if (h < 1) return L('1 小时内', 'Within the hour');
    if (days === 0) return L(`${h} 小时前`, `${h} h ago`);
    if (days === 1) return L('昨天', 'Yesterday');
    return dateText(d);
  }
  function dateText(d) {
    const M = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    const y = d.getFullYear() !== NOW.getFullYear();
    return en() ? `${M[d.getMonth()]} ${d.getDate()}${y ? ', ' + d.getFullYear() : ''}` : `${y ? d.getFullYear() + '年' : ''}${d.getMonth() + 1}月${d.getDate()}日`;
  }
  // this phone first; every MINI_PROGRAM session becomes one row with a count and the latest activity
  function group(list) {
    const cur = list.find((x) => x.current) || null;
    const out = []; let mp = null;
    list.filter((x) => !x.current).forEach((x) => {
      if (x.clientType === 'MINI_PROGRAM') {
        if (!mp) { mp = { key: 'mp', kind: 'mp', ids: [], last: null }; out.push(mp); }
        mp.ids.push(x.deviceId); if (!mp.last || (x.lastActiveAt && x.lastActiveAt > mp.last)) mp.last = x.lastActiveAt;
      } else out.push({ key: x.deviceId, kind: x.deviceName ? 'app' : 'unknown', ids: [x.deviceId], name: x.deviceName, last: x.lastActiveAt });
    });
    return { cur, rows: out };
  }
  const rowName = (r) => (r.kind === 'mp' ? L('微信小程序', 'WeChat mini program') : r.name || L('未知设备', 'Unknown device'));
  const rowSub = (r) => {
    const t = when(r.last);
    if (r.kind === 'mp' && r.ids.length > 1) return [L(`${r.ids.length} 次登录`, `${r.ids.length} sign-ins`), t].filter(Boolean).join(' · ');
    return t;
  };

  /* ---------------- icons (copied from the design) ---------------- */
  const SV = (p) => `<svg class="i" viewBox="0 0 24 24" aria-hidden="true">${p}</svg>`;
  const IC = {
    app: SV('<rect x="6.5" y="2.5" width="11" height="19" rx="2.8"/><path d="M10.5 5h3"/>'),
    mp: SV('<rect x="4" y="4" width="6.5" height="6.5" rx="2"/><rect x="13.5" y="4" width="6.5" height="6.5" rx="2"/><rect x="4" y="13.5" width="6.5" height="6.5" rx="2"/><circle cx="16.75" cy="16.75" r="3.25"/>'),
    unknown: SV('<rect x="6.5" y="2.5" width="11" height="19" rx="2.8"/><path d="M10.3 10a1.8 1.8 0 113 1.3c-.7.6-1.3 1-1.3 1.9M12 16v.1"/>'),
  };

  /* ---------------- CSS (from ui1-settings/index.html · B1; scoped to this page) ---------------- */
  const S = '#phone .screen[data-page="signed-in-devices"]';
  const css = `
${S}{background:#000!important;color:#fff;--ink:#fff;--ink2:#98989d;--accent:#fff;--bg:#000}
${S}>.amb{display:none}
${S} .lt{font:700 30px/1.15 var(--sysd);letter-spacing:-.01em;margin:6px 18px 0}
${S} .sd1-me{display:flex;align-items:center;gap:20px;padding:16px 22px 6px}
${S} .sd1-ph{width:82px;height:168px;border-radius:21px;border:2.5px solid #d1d1d6;position:relative;overflow:hidden;flex:0 0 auto;background:#111 url(${A('fe-night.jpg')}) center/cover}
${S} .sd1-ph:before{content:"";position:absolute;left:50%;top:7px;width:25px;height:7px;margin-left:-12.5px;border-radius:4px;background:#000}
${S} .sd1-me b{font:700 25px/1.15 var(--sysd);letter-spacing:-.01em;display:block}
${S} .sd1-me span{color:#98989d;font-size:14px;display:block;margin-top:5px}
${S} .sd1-me span+span{margin-top:1px}
${S} .sd1-me em{font-style:normal;display:inline-flex;align-items:center;gap:6px;font-size:13px;font-weight:600;margin-top:12px}
${S} .sd1-me em:before{content:"";width:8px;height:8px;border-radius:50%;background:#fff}
${S} .sd1-gt{font-size:13px;color:#98989d;font-weight:600;padding:20px 20px 0}
${S} .sd1-gl{margin:12px 16px 0;background:#1c1c1e;border-radius:18px;overflow:hidden}
${S} .sd1-r{display:flex;align-items:center;gap:12px;padding:11px 14px;border-top:1px solid #2c2c2e;font-size:15.5px;min-height:52px;max-height:120px;overflow:hidden;transition:opacity .25s,max-height .35s cubic-bezier(.2,.9,.25,1),padding .35s,min-height .35s}
${S} .sd1-r:first-child{border:0}
${S} .sd1-r>svg.i{width:20px;height:20px;stroke:#d1d1d6;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
${S} .sd1-r .tx{flex:1;min-width:0}
${S} .sd1-r small{display:block;color:#98989d;font-size:12.5px;line-height:1.35;margin-top:1px}
${S} .sd1-r.gone{opacity:0;max-height:0;min-height:0;padding-top:0;padding-bottom:0;border-top-width:0}
${S} .sd1-cp{all:unset;box-sizing:border-box;margin-left:auto;min-height:44px;display:flex;align-items:center;cursor:pointer;flex:0 0 auto}
${S} .sd1-cp span{height:32px;padding:0 14px;border-radius:16px;background:#2c2c2e;font-size:14px;font-weight:600;display:flex;align-items:center}
${S} .sd1-cp:active span{transform:scale(.96)}
${S} .sd1-cp[aria-busy="true"] span{opacity:.5}
${S} .sd1-foot{padding:28px 16px 30px}
${S} .sd1-all{all:unset;box-sizing:border-box;width:100%;min-height:52px;border-radius:26px;background:#1c1c1e;color:#fff;font-weight:600;font-size:16px;display:flex;align-items:center;justify-content:center;cursor:pointer;text-align:center;padding:0 16px}
${S} .sd1-all:active{transform:scale(.96)}
${S} .sd1-line{margin:14px 16px 0;padding:12px 14px;border-radius:14px;background:#1c1c1e;color:#d1d1d6;font-size:14px;line-height:1.4}
${S} .sd1-line.err{color:#FF453A}
${S} .sd1-line button{all:unset;cursor:pointer;color:#fff;font-weight:600;margin-left:8px;min-height:44px;display:inline-flex;align-items:center}
${S} .sd1-mid{min-height:420px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:12px;text-align:center;padding:0 28px;color:#98989d}
${S} .sd1-mid b{color:#fff;font:700 20px var(--sysd)}
${S} .sd1-mid button{all:unset;cursor:pointer;min-height:44px;padding:0 26px;border-radius:22px;background:#fff;color:#000;font-weight:600;display:flex;align-items:center}
${S} .sd1-sk{background:#1c1c1e;border-radius:18px;margin:12px 16px 0;height:156px}
${S} .sd1-sk.me{height:168px;width:82px;border-radius:21px;margin:16px 22px 6px}
@media (prefers-reduced-motion:reduce){${S} .sd1-r{transition:none}}
`;
  if (!document.getElementById('sd1-css')) { const st = document.createElement('style'); st.id = 'sd1-css'; st.textContent = css; document.head.appendChild(st); }

  Object.assign(window.__EN = window.__EN || {}, { '登录的设备': 'Signed-in devices', '其他设备': 'Other devices', '这台手机': 'This phone' });
  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, { 'rate-limited': '操作太频繁', 'mp-partial': '小程序只退出了一部分', 'not-found': '设备已不在列表', unavailable: '服务端没有这个功能', 'only-this': '只有这台手机' });

  /* ---------------- page ---------------- */
  let list = sample(); let lastState = null;
  P.page({
    id: 'signed-in-devices', title: '登录的设备', area: '我的', route: null, parent: 'settings',
    states: ['normal', 'loading', 'only-this', 'error', 'signed-out', 'rate-limited', 'mp-partial', 'not-found', 'unavailable'],
    nav: { title: '' },
    render: ({ state }) => {
      if (state !== lastState) { list = state === 'only-this' ? sample().slice(0, 1) : sample(); lastState = state; }
      const title = `<div class="lt">${esc(L('登录的设备', 'Signed-in devices'))}</div>`;
      if (state === 'loading') return `${title}<div aria-busy="true"><div class="sk sd1-sk me"></div><div class="sk sd1-sk"></div></div>`;
      if (state === 'signed-out') return `${title}<div class="sd1-mid"><b>${esc(L('登录后查看登录的设备', 'Sign in to see your devices'))}</b><button data-push="login">${esc(L('登录', 'Sign in'))}</button></div>`;
      if (state === 'error') return `${title}<div class="sd1-mid"><b>${esc(L('设备列表暂未加载', "Couldn't load your devices"))}</b><button data-sd="retry">${esc(L('重试', 'Retry'))}</button></div>`;
      // the server has no device list: the settings row is hidden; a deep link lands here and says so plainly (not an error)
      if (state === 'unavailable') return `${title}<div class="sd1-mid"><b>${esc(L('暂时不能查看登录的设备', "Signed-in devices aren't available yet"))}</b></div>`;
      const g = group(list);
      const me = g.cur ? (() => {
        const lines = [g.cur.deviceName || L('未知设备', 'Unknown device'), g.cur.system, g.cur.signedInAt ? L(`${dateText(g.cur.signedInAt)}登录`, `Signed in ${dateText(g.cur.signedInAt)}`) : null, L('这台手机', 'This phone')].filter(Boolean);
        return `<div class="sd1-me" role="group" aria-label="${esc(lines.join('，'))}"><div class="sd1-ph" aria-hidden="true" data-native="decoration"></div><div aria-hidden="true"><b>${esc(lines[0])}</b>${g.cur.system ? `<span>${esc(g.cur.system)}</span>` : ''}${g.cur.signedInAt ? `<span>${esc(lines[2])}</span>` : ''}<em>${esc(L('这台手机', 'This phone'))}</em></div></div>`;
      })() : '';
      const line = state === 'rate-limited' ? `<div class="sd1-line" role="status">${esc(L('操作太频繁，请稍后再试', 'Too many tries. Try again in a minute.'))}</div>` : '';
      const rows = g.rows.map((r) => `<div class="sd1-r" data-key="${esc(r.key)}">${IC[r.kind]}<div class="tx">${esc(rowName(r))}${rowSub(r) ? `<small>${esc(rowSub(r))}</small>` : ''}</div><button class="sd1-cp" type="button" data-sd="ask" data-key="${esc(r.key)}" data-native="button → confirmationDialog" aria-label="${esc(L('退出 ', 'Sign out of ') + rowName(r))}"><span>${esc(L('退出', 'Sign out'))}</span></button></div>`).join('');
      const others = g.rows.length ? `<div class="sd1-gt" role="heading" aria-level="2">${esc(L('其他设备', 'Other devices'))}</div><div class="sd1-gl" data-native="list (skinned)">${rows}</div><div class="sd1-foot"><button class="sd1-all" type="button" data-sd="all" data-native="button → confirmationDialog">${esc(L('退出其他全部设备', 'Sign out of all other devices'))}</button></div>` : '<div style="height:40px"></div>';
      return `${title}${me}${line}${others}`;
    },
    bind: (root, ctx) => {
      const state = ctx.state;
      const rerender = () => P.nav.setState(state); // same state: the list keeps what was signed out
      const collapse = (keys, done) => {
        keys.forEach((k) => { const el = root.querySelector(`.sd1-r[data-key="${k}"]`); if (el) el.classList.add('gone'); });
        setTimeout(done, matchMedia('(prefers-reduced-motion: reduce)').matches ? 0 : 360);
      };
      const remove = (ids) => { list = list.filter((x) => !ids.includes(x.deviceId)); };
      const run = (r) => {
        const btn = root.querySelector(`.sd1-cp[data-key="${r.key}"]`); if (btn) btn.setAttribute('aria-busy', 'true');
        setTimeout(() => {
          if (state === 'not-found') { // the server no longer knows this device: read the list again, no error
            remove(r.ids); P.toast(L('列表已更新', 'List updated')); rerender(); return;
          }
          if (state === 'rate-limited') { if (btn) btn.removeAttribute('aria-busy'); P.toast(L('操作太频繁，请稍后再试', 'Too many tries. Try again in a minute.')); return; }
          if (state === 'mp-partial' && r.kind === 'mp') { // one by one, stop at the first error and say how many are left
            const ok = r.ids.slice(0, 1); remove(ok); const left = r.ids.length - ok.length;
            if (P.haptic) P.haptic('warning');
            P.toast(L(`还有 ${left} 个小程序登录没有退出，请重试`, `${left} mini-program sign-in${left > 1 ? 's' : ''} still active. Try again.`));
            rerender(); return;
          }
          if (P.haptic) P.haptic('success');
          collapse([r.key], () => { remove(r.ids); rerender(); });
        }, 600);
      };
      root.addEventListener('click', (e) => {
        const b = e.target.closest('[data-sd]'); if (!b) return;
        const g = group(list);
        if (b.dataset.sd === 'retry') { P.nav.setState('loading'); setTimeout(() => P.nav.setState('normal'), 700); return; }
        if (b.dataset.sd === 'ask') {
          const r = g.rows.find((x) => x.key === b.dataset.key); if (!r) return;
          P.openActionSheet({ title: L(`退出 ${rowName(r)}？`, `Sign out of ${rowName(r)}?`), msg: r.kind === 'mp' && r.ids.length > 1 ? L(`${r.ids.length} 个小程序登录都会退出。`, `All ${r.ids.length} mini-program sign-ins will end.`) : '', items: [{ t: L('退出', 'Sign out'), close: '' }] });
          setTimeout(() => { const ok = document.querySelector('#asheet .rv-btn.pri, #asheet .rv-btn:not(.sec)'); if (ok) ok.addEventListener('click', () => run(r), { once: true }); }, 0);
          return;
        }
        if (b.dataset.sd === 'all') {
          P.openActionSheet({ title: L('其他设备都要重新登录。', 'Other devices will need to sign in again.'), items: [{ t: L('退出', 'Sign out'), close: '' }] });
          setTimeout(() => {
            const ok = document.querySelector('#asheet .rv-btn.pri, #asheet .rv-btn:not(.sec)');
            if (ok) ok.addEventListener('click', () => {
              b.setAttribute('aria-busy', 'true');
              setTimeout(() => {
                if (state === 'rate-limited') { b.removeAttribute('aria-busy'); P.toast(L('操作太频繁，请稍后再试', 'Too many tries. Try again in a minute.')); return; }
                if (P.haptic) P.haptic('success');
                const n = list.filter((x) => !x.current).length;
                collapse(g.rows.map((x) => x.key), () => { list = list.filter((x) => x.current); P.toast(L(`已退出 ${n} 个登录`, `Signed out of ${n} sign-in${n > 1 ? 's' : ''}`)); rerender(); });
              }, 700);
            }, { once: true });
          }, 0);
        }
      });
    },
  });
})(window.Proto);
