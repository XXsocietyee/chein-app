/* st-update (ui-1 12-22) — design design/ui1-1222 ui1-settings D1 「需要更新」 and the two settings rows (D2, in settings.js).
   app-update: the server answers 426 (or business code 426). A full-screen cover over the whole app, no close button,
   one action 去 App Store 更新. It waits while a walk is on screen (the walk and its track stay on the phone) and goes
   away by itself after the next request that succeeds. Native: CheinUI L15Account/L15AppUpdateGate.swift.
   Review helpers: Proto.appUpdate.raise() / .clear() / .hold(on) simulate the three signals. */
(function (P) {
  const L = (zh, en) => (P.member && P.member.L ? P.member.L(zh, en) : zh);
  Object.assign(window.__EN = window.__EN || {}, {
    '更新后': 'Update to', '继续玩': 'keep playing', '这个版本不能用了': 'This version no longer works',
    '去 App Store 更新': 'Update on the App Store', '正在打开 App Store': 'Opening the App Store',
    '登录的设备': 'Signed-in devices', '客服记录': 'Support requests',
  });
  Object.assign(P.icons, {
    'stu-phone': '<rect x="6.5" y="2.5" width="11" height="19" rx="2.8" fill="none" stroke="currentColor" stroke-width="2"/><path d="M10.5 5h3" stroke="currentColor" stroke-width="2" stroke-linecap="round"/>',
    'stu-tray': '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round" d="M3.5 13.5 6 5h12l2.5 8.5V19a1.5 1.5 0 0 1-1.5 1.5H5A1.5 1.5 0 0 1 3.5 19z"/><path fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round" d="M3.5 13.5h5a3.5 3.5 0 0 0 7 0h5"/>',
  });
  if (!document.getElementById('stu-css')) {
    const st = document.createElement('style'); st.id = 'stu-css';
    // D1 .ub / .ut / .foot: photo full bleed, text block 24 from the sides and 122 above the bottom, white 52 pt button.
    st.textContent = `
#phone .stu{position:absolute;inset:0;background:#000 url(assets/fe-night.jpg) center/cover;color:#fff;display:flex;flex-direction:column;justify-content:flex-end;overflow-y:auto}
#phone .stu .stu-t{padding:0 24px 40px}
#phone .stu .stu-t b{display:block;font:800 36px/1.12 var(--sysd);letter-spacing:-.02em}
#phone .stu .stu-t span{display:block;font-size:16px;color:#d1d1d6;margin-top:8px}
#phone .stu .stu-f{padding:0 16px 30px}
#phone .stu .stu-f .btn{width:100%;height:52px;border-radius:26px;background:#fff;color:#000;font:600 16px var(--sys)}
@media (prefers-contrast: more){#phone .stu:before{content:"";position:absolute;inset:0;background:rgba(0,0,0,.55);pointer-events:none}#phone .stu>*{position:relative}}
`;
    document.head.appendChild(st);
  }

  P.page({
    id: 'app-update', title: '需要更新', area: '我的', route: null, nav: false, large: false, dockHide: true,
    states: ['normal'],
    render: () => `<div class="stu" data-native="cover.full (own window above sheets, no close, interactiveDismissDisabled)" role="dialog" aria-modal="true">
      <div class="stu-t" role="heading" aria-level="1"><b>${L('更新后', 'Update to')}<br>${L('继续玩', 'keep playing')}</b><span>${L('这个版本不能用了', 'This version no longer works')}</span></div>
      <div class="stu-f"><button class="btn primary" data-native="button.primary · opens the App Store page" data-toast="${L('正在打开 App Store', 'Opening the App Store')}">${L('去 App Store 更新', 'Update on the App Store')}</button></div></div>`,
  });

  /* The rule the native gate follows: shown once after a 426, never while a walk is on screen, gone after a success. */
  const gate = { required: false, holds: 0, shown: false };
  const sync = () => {
    const want = gate.required && gate.holds === 0;
    if (want && !gate.shown) { gate.shown = true; P.nav.push('app-update'); }
    else if (!want && gate.shown) { gate.shown = false; P.nav.pop(); }
  };
  P.appUpdate = {
    raise: () => { gate.required = true; sync(); },
    clear: () => { gate.required = false; sync(); },
    hold: (on) => { gate.holds = Math.max(0, gate.holds + (on ? 1 : -1)); sync(); },
  };
})(window.Proto);
