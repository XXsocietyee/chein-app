/* u3b · 通知 (push), 12-22. Two new ids, both built as drawn in handoff/u3b/push.html:
   - push-ask: the one-time question. Shown once per account, 0.8 s after a sign-up / purchase success page is quiet:
     a sample of the first real notification drops in at the top and stays, the card asks 开始前叫你一声. 打开通知 opens the
     system's own question; 以后再说 closes. Never shown again by us (not after 以后再说, not after a system refusal), never
     when the system already answered, never in the middle of a game.
   - push-lock: prototype-only lock screen showing what arrives: event start, new message (sender only, never the text),
     refund, someone signed up (organisers), a place from the waiting list. Tap the stack to open it, tap a notification
     to go where it points, press and hold 快开始了 for the meeting-place map with 导航过去 / 打开票.
   New ids: P.page() + P.parents. No other file is touched. */
(function (P) {
  'use strict';
  if (!P || !P.pages) return;
  const esc = P.esc || ((s) => String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c])));
  const ASK = 'push-ask';
  const LOCK = 'push-lock';
  const SA = `.screen[data-page="${ASK}"]`;
  const SL = `.screen[data-page="${LOCK}"]`;
  const IMG = {
    p21: 'assets/club_apply_hero.jpg', p8: 'assets/gameplay/cover-9914401.jpg', map: 'assets/gameplay/map-9914601-dark.jpg',
    m1: 'assets/member/memoji-1.webp', m2: 'assets/member/memoji-2.webp',
  };
  const ICON = {
    torch: '<path d="M8 3h8v4l-2 3v10h-4V10L8 7z"/>',
    cam: '<path d="M4 8h4l1.5-2h5L16 8h4v11H4z"/><circle cx="12" cy="13" r="3.2"/>',
    nav: '<path d="M20 4L4 11l7 2 2 7z"/>',
    ticket: '<path d="M4 7h16v3.5a1.8 1.8 0 0 0 0 3.5V17H4v-3a1.8 1.8 0 0 0 0-3.5z"/><path d="M14 7v10" stroke-dasharray="1.5 2.5"/>',
  };
  const ic = (k, s) => `<svg class="u3p-i" width="${s}" height="${s}" viewBox="0 0 24 24" aria-hidden="true">${ICON[k]}</svg>`;

  /* ---- sample notifications (prototype only; the app gets them from the push sender) ----
     kind = how the app would recognise it from `page` (the payload itself has no kind field). */
  function sample(state) {
    const long = state === 'long-names'; const bare = state === 'no-picture';
    const ev = long ? '苏州河胶片计划 · 冬至夜跑与老厂房摄影特别场' : '外滩夜行';
    const who = long ? '欧阳千山暮雪' : '阿柚';
    const host = long ? '司马长风' : '林野';
    return [
      { kind: 'start', title: `${ev}快开始了`, when: '现在', body: '19:30 · 老码头', thumb: bare ? '' : IMG.p21, go: { push: 'roam-map' } },
      { kind: 'message', title: who, when: '12 分钟前', body: '发来一条新消息', person: bare ? '' : IMG.m2, letter: who.slice(0, 1), go: { push: 'im-chat' } },
      { kind: 'refund', title: '退款已到账', when: '16:40', body: long ? '¥48 · 苏州河胶片计划 · 冬至夜跑与老厂房摄影特别场' : '¥48 · 苏州河胶片计划', go: { push: 'order-detail' } },
      { kind: 'signup', title: `${host}报名了${ev}`, when: '15:21', body: '已报名 18 人', person: bare ? '' : IMG.m1, letter: host.slice(0, 1), go: { push: 'club-enroll' } },
    ];
  }
  const WAIT = { kind: 'waitlist', title: '有位置了', when: '现在', body: '武康路夜读 · 等你确认', go: { push: 'activity-detail' } };

  const appMark = (s) => `<span class="u3p-ai" aria-hidden="true" style="width:${s}px;height:${s}px;font-size:${Math.round(s * 0.47)}px">瘾</span>`;
  function lead(n) {
    if (n.kind === 'message' || n.kind === 'signup') {
      const face = n.person ? `<img class="u3p-av" src="${n.person}" alt="" style="width:38px;height:38px">` : `<span class="u3p-av u3p-ini" style="width:38px;height:38px;font-size:16px">${esc(n.letter)}</span>`;
      return `<span class="u3p-pv" aria-hidden="true">${face}<i>瘾</i></span>`;
    }
    return appMark(38);
  }
  const label = (n) => `${n.title}，${n.body}，${n.when}`;
  const card = (n, i, tag) => `<${tag || 'div'} class="u3p-nf" style="--n:${i}" data-u3p-kind="${n.kind}"${tag === 'button' ? ` type="button" aria-label="${esc(label(n))}"` : ''}>${lead(n)}<span class="tx"><b><span class="t">${esc(n.title)}</span><em>${esc(n.when)}</em></b><span class="p">${esc(n.body)}</span></span>${n.thumb ? `<span class="th" style="background-image:url(${n.thumb})" aria-hidden="true"></span>` : ''}</${tag || 'div'}>`;

  /* ---------------- push-ask ---------------- */
  function askHtml(state) {
    const first = sample(state)[0];
    const none = state === 'ask-denied-before';
    const sys = state === 'system-ask';
    return `<div class="u3p-ok" aria-hidden="true"></div>
      ${none ? '<span class="u3p-sr" role="status">系统已经回答过，不再询问</span>' : `
      <div class="u3p-drop" role="img" aria-label="${esc('通知示例：' + label(first))}">${card(first, 0)}</div>
      <div class="u3p-ask" role="dialog" aria-modal="true" aria-labelledby="u3p-ask-t">
        <h3 id="u3p-ask-t">开始前叫你一声</h3><p>还有退款、报名和新消息。</p>
        <button type="button" class="u3p-wbtn" data-u3p-allow>打开通知</button>
        <button type="button" class="u3p-tb" data-u3p-later>以后再说</button>
      </div>
      <div class="u3p-scrim${sys ? ' on' : ''}" data-u3p-scrim aria-hidden="true"></div>
      <div class="u3p-sys${sys ? ' on' : ''}" data-u3p-sys role="alertdialog" aria-modal="true" aria-labelledby="u3p-sys-t" aria-describedby="u3p-sys-d"${sys ? '' : ' hidden'}>
        <div class="m"><b id="u3p-sys-t">“城瘾”想给你发送通知</b><p id="u3p-sys-d">通知可能包括提醒、声音和图标标记。这些可在“设置”中配置。</p></div>
        <div class="a"><button type="button" data-u3p-sys-no>不允许</button><button type="button" data-u3p-sys-yes>允许</button></div>
      </div>`}`;
  }

  // Asked once per account on this device (prototype: kept in memory for the session).
  const asked = { value: false };
  function bindAsk(root, ctx) {
    const sys = root.querySelector('[data-u3p-sys]'); const scrim = root.querySelector('[data-u3p-scrim]');
    const done = (toast) => { asked.value = true; if (toast) P.toast(toast); setTimeout(() => P.nav.pop(), toast ? 250 : 0); };
    const openSys = () => { if (!sys) return; sys.hidden = false; requestAnimationFrame(() => { sys.classList.add('on'); scrim.classList.add('on'); }); const b = sys.querySelector('[data-u3p-sys-yes]'); b && b.focus(); };
    root.addEventListener('click', (e) => {
      if (e.target.closest('[data-u3p-allow]')) { e.stopPropagation(); openSys(); return; }
      if (e.target.closest('[data-u3p-later]')) { e.stopPropagation(); done(''); return; }
      if (e.target.closest('[data-u3p-sys-yes]')) { e.stopPropagation(); done('已打开通知'); return; }
      if (e.target.closest('[data-u3p-sys-no]')) { e.stopPropagation(); done(''); }
    });
    if (ctx.state === 'system-ask' && sys) { const b = sys.querySelector('[data-u3p-sys-yes]'); b && setTimeout(() => b.focus(), 60); }
  }

  /* ---------------- push-lock ---------------- */
  function lockHtml(state) {
    if (state === 'signed-out') {
      return `<div class="u3p-bg" aria-hidden="true"><div class="u3p-lock"></div></div><div class="u3p-time"><div class="d">12月19日 周六</div><div class="h">18:58</div></div>
        <span class="u3p-sr" role="status">已退出登录，通知和角标已清除</span>${lockButtons()}`;
    }
    const list = state === 'waitlist' ? [WAIT].concat(sample(state)) : sample(state);
    const open = state === 'lock-open' || state === 'waitlist';
    const exp = state === 'expanded';
    const first = list[0];
    return `<div class="u3p-bg" aria-hidden="true"><div class="u3p-lock${exp ? ' blur' : ''}"></div></div>
      ${exp ? '' : '<div class="u3p-time"><div class="d">12月19日 周六</div><div class="h">18:58</div></div>'}
      <div class="u3p-ns${open ? ' o' : ''}" data-u3p-ns role="group" aria-label="通知"${exp ? ' hidden' : ''}>
        ${list.map((n, i) => card(n, i, 'button')).join('')}
        <button type="button" class="u3p-cover" data-u3p-open aria-expanded="${open}" aria-label="${list.length} 条通知，点按展开"${open ? ' hidden' : ''}></button>
      </div>
      ${exp ? `<button type="button" class="u3p-dim" data-u3p-collapse aria-label="关闭"></button>
      <div class="u3p-pop"><div class="u3p-exp" role="dialog" aria-label="${esc(first.title)}">
        <div class="mpw"><div class="mp" aria-hidden="true"></div><div class="mk"><i></i>老码头</div></div>
        <button type="button" class="u3p-nf flat" data-u3p-go="start">${appMark(38)}<span class="tx"><b><span class="t">${esc(first.title)}</span></b><span class="p">${esc(first.body)}</span></span></button>
      </div>
      <div class="u3p-acts" role="group" aria-label="操作">
        <button type="button" data-u3p-navto>导航过去${ic('nav', 20)}</button>
        <button type="button" data-u3p-ticket>打开票${ic('ticket', 20)}</button>
      </div></div>` : ''}
      ${exp ? '' : lockButtons()}`;
  }
  const lockButtons = () => `<div class="u3p-lb"><button type="button" data-u3p-torch aria-label="手电筒">${ic('torch', 22)}</button><button type="button" data-u3p-cam aria-label="相机">${ic('cam', 22)}</button></div>`;

  function layoutStack(ns) {
    const cards = Array.from(ns.querySelectorAll('.u3p-nf'));
    const open = ns.classList.contains('o');
    let y = 0; const gap = 8; const ys = [];
    for (let i = cards.length - 1; i >= 0; i -= 1) { ys[i] = y; y -= cards[i].offsetHeight + gap; }
    cards.forEach((c, i) => {
      c.style.transform = open ? `translateY(${ys[i]}px)` : `translateY(${Math.min(i, 2) * 10}px) scale(${1 - Math.min(i, 2) * 0.05})`;
      c.style.opacity = open ? '1' : String(i > 2 ? 0 : 1 - i * 0.22);
      c.tabIndex = open ? 0 : -1;
      c.setAttribute('aria-hidden', open ? 'false' : 'true');
    });
    const cover = ns.querySelector('[data-u3p-open]'); if (cover) { cover.hidden = open; cover.setAttribute('aria-expanded', String(open)); }
  }

  function bindLock(root, ctx) {
    const ns = root.querySelector('[data-u3p-ns]');
    if (ns && !ns.hidden) { layoutStack(ns); requestAnimationFrame(() => { layoutStack(ns); requestAnimationFrame(() => ns.classList.add('ready')); }); }
    const go = (kind) => {
      const list = (ctx.state === 'waitlist' ? [WAIT] : []).concat(sample(ctx.state));
      const n = list.find((x) => x.kind === kind); if (n) P.run(Object.assign({}, n.go));
    };
    let hold = null; let held = false;
    root.addEventListener('pointerdown', (e) => {
      const c = e.target.closest('.u3p-ns.o .u3p-nf[data-u3p-kind="start"]') || (e.target.closest('[data-u3p-open]') && root.querySelector('.u3p-nf[data-u3p-kind="start"][style*="--n:0"]')); if (!c) return;
      held = false; clearTimeout(hold);
      hold = setTimeout(() => { held = true; P.nav.setState('expanded'); }, 500);
    });
    ['pointerup', 'pointercancel', 'pointerleave'].forEach((t) => root.addEventListener(t, () => clearTimeout(hold)));
    root.addEventListener('contextmenu', (e) => { const c = e.target.closest('.u3p-ns.o .u3p-nf[data-u3p-kind="start"]'); if (c) { e.preventDefault(); clearTimeout(hold); P.nav.setState('expanded'); } });
    root.addEventListener('click', (e) => {
      const t = e.target;
      if (t.closest('[data-u3p-open]')) { e.stopPropagation(); if (held) { held = false; return; } ns.classList.add('o'); layoutStack(ns); if (e.detail === 0) { const f = ns.querySelector('.u3p-nf'); f && f.focus({ preventScroll: true }); } return; }
      const c = t.closest('.u3p-ns.o .u3p-nf');
      if (c) { e.stopPropagation(); if (held) { held = false; return; } go(c.dataset.u3pKind); return; }
      if (t.closest('[data-u3p-go]')) { e.stopPropagation(); go('start'); return; }
      if (t.closest('[data-u3p-collapse]')) { e.stopPropagation(); P.nav.setState('lock-open'); return; }
      if (t.closest('[data-u3p-navto]')) { e.stopPropagation(); P.toast('在地图中打开老码头'); return; }
      if (t.closest('[data-u3p-ticket]')) { e.stopPropagation(); P.run({ push: 'ticket-wallet' }); return; }
      if (t.closest('[data-u3p-torch]')) { e.stopPropagation(); P.toast('手电筒已打开'); return; }
      if (t.closest('[data-u3p-cam]')) { e.stopPropagation(); P.toast('打开相机'); return; }
      if (ns && ns.classList.contains('o') && !t.closest('.u3p-nf')) { ns.classList.remove('o'); layoutStack(ns); }
    });
    root.addEventListener('keydown', (e) => {
      if (e.key === 'Escape' && ctx.state === 'expanded') { e.preventDefault(); P.nav.setState('lock-open'); }
      const c = e.target.closest && e.target.closest('.u3p-nf[data-u3p-kind="start"]');
      if (c && (e.key === 'ContextMenu' || (e.shiftKey && e.key === 'F10'))) { e.preventDefault(); P.nav.setState('expanded'); }
    });
  }

  /* ---------------- registry ---------------- */
  P.page({
    id: ASK, title: '通知询问', area: '通知', route: null,
    states: ['ask', 'system-ask', 'ask-denied-before', 'no-picture', 'long-names'],
    nav: false, large: false, sheets: {},
    render: ({ state }) => askHtml(state),
    bind: bindAsk,
  });
  P.page({
    id: LOCK, title: '锁定屏幕', area: '通知', route: null,
    states: ['lock', 'lock-open', 'expanded', 'waitlist', 'no-picture', 'long-names', 'signed-out'],
    nav: false, large: false, sheets: {},
    render: ({ state }) => lockHtml(state),
    bind: bindLock,
  });
  P.parents[ASK] = 'checkout-success';
  P.parents[LOCK] = '';
  if (P.entryLabels) { P.entryLabels[ASK] = ['报名或购买成功 0.8 秒后，只问一次', '0.8 s after a sign-up or purchase succeeds, asked once']; P.entryLabels[LOCK] = ['只在原型里：锁定屏幕', 'Prototype only: lock screen']; }

  P.stateNames = P.stateNames || {};
  Object.entries({ ask: '询问', 'system-ask': '系统询问框', 'ask-denied-before': '系统已回答（不显示）', 'no-picture': '没有图片', 'long-names': '长名字', lock: '锁屏 · 收起', 'lock-open': '锁屏 · 展开', expanded: '按住 · 地图', waitlist: '候补有位置', 'signed-out': '已退出登录' })
    .forEach(([k, v]) => { if (!P.stateNames[k]) P.stateNames[k] = v; });
  const EN = window.__EN = window.__EN || {};
  Object.entries({
    开始前叫你一声: "We'll ping you before it starts", '还有退款、报名和新消息。': 'Plus refunds, sign-ups and new messages.', 打开通知: 'Turn on notifications', 以后再说: 'Not now',
    '“城瘾”想给你发送通知': '“Chein” Would Like to Send You Notifications', '通知可能包括提醒、声音和图标标记。这些可在“设置”中配置。': 'Notifications may include alerts, sounds and icon badges. These can be configured in Settings.',
    不允许: "Don't Allow", 允许: 'Allow', 已打开通知: 'Notifications on', '系统已经回答过，不再询问': 'The system already answered; we never ask again',
    外滩夜行快开始了: 'Bund Night Walk starts soon', '19:30 · 老码头': '19:30 · Old Wharf', 老码头: 'Old Wharf', 现在: 'now', 阿柚: 'Ayou', 发来一条新消息: 'sent you a new message',
    退款已到账: 'Refund received', '¥48 · 苏州河胶片计划': '¥48 · Suzhou Creek Film Project', 林野报名了外滩夜行: 'Lin Ye signed up for Bund Night Walk', '已报名 18 人': '18 signed up',
    有位置了: "A place opened up", '武康路夜读 · 等你确认': 'Wukang Road Night Reading · confirm your place',
    '苏州河胶片计划 · 冬至夜跑与老厂房摄影特别场快开始了': 'Suzhou Creek Film Project · Winter Solstice Night Run & Old Factory Photo Special starts soon',
    '¥48 · 苏州河胶片计划 · 冬至夜跑与老厂房摄影特别场': '¥48 · Suzhou Creek Film Project · Winter Solstice Night Run & Old Factory Photo Special',
    '司马长风报名了苏州河胶片计划 · 冬至夜跑与老厂房摄影特别场': 'Sima Changfeng signed up for Suzhou Creek Film Project · Winter Solstice Night Run & Old Factory Photo Special',
    欧阳千山暮雪: 'Ouyang Qianshan Muxue', 导航过去: 'Directions', 打开票: 'Open ticket', 在地图中打开老码头: 'Opening Old Wharf in Maps', 手电筒: 'Flashlight', 手电筒已打开: 'Flashlight on', 相机: 'Camera', 打开相机: 'Opening Camera',
    通知: 'Notifications', 通知询问: 'Notification ask', 锁定屏幕: 'Lock screen', '已退出登录，通知和角标已清除': 'Signed out: notifications and badge cleared',
    '4 条通知，点按展开': '4 notifications, tap to expand', '5 条通知，点按展开': '5 notifications, tap to expand', 操作: 'Actions', 关闭: 'Close',
    '通知示例：外滩夜行快开始了，19:30 · 老码头，现在': 'Sample notification: Bund Night Walk starts soon, 19:30 · Old Wharf, now',
  }).forEach(([k, v]) => { if (!EN[k]) EN[k] = v; });

  /* ---------------- CSS (scoped; shared rules taken from u3b/_kit.html) ---------------- */
  const NF = (S) => `
${S} .u3p-i{stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
${S} .u3p-sr{position:absolute;width:1px;height:1px;overflow:hidden;clip:rect(0 0 0 0)}
${S} .u3p-ai{border-radius:9px;background:#000;color:#fff;font-weight:800;display:flex;align-items:center;justify-content:center;flex:0 0 auto;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.22);position:relative}
${S} .u3p-av{border-radius:50%;object-fit:cover;flex:0 0 auto;display:block}
${S} .u3p-ini{background:#2c2c2e;color:#fff;font-weight:600;display:flex;align-items:center;justify-content:center}
${S} .u3p-pv{position:relative;flex:0 0 auto}
${S} .u3p-pv i{position:absolute;right:-3px;bottom:-3px;width:16px;height:16px;border-radius:4.5px;background:#000;color:#fff;font-size:9px;font-weight:800;font-style:normal;display:flex;align-items:center;justify-content:center;box-shadow:0 0 0 1.5px rgba(70,70,74,1)}
${S} .u3p-nf{all:unset;box-sizing:border-box;border-radius:24px;background:rgba(60,60,64,.62);-webkit-backdrop-filter:blur(26px) saturate(1.3);backdrop-filter:blur(26px) saturate(1.3);padding:12px 14px;display:flex;gap:11px;align-items:center;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14);font-size:14.5px;line-height:1.32;color:#fff;text-align:left;width:100%;min-height:44px}
${S} .u3p-nf .tx{flex:1;min-width:0;display:block}
${S} .u3p-nf b{display:flex;justify-content:space-between;gap:8px;font-weight:600;font-size:15px}
${S} .u3p-nf b .t{min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
${S} .u3p-nf b em{font-style:normal;font-weight:400;font-size:12.5px;color:rgba(255,255,255,.62);flex:0 0 auto}
${S} .u3p-nf .p{display:-webkit-box;-webkit-box-orient:vertical;-webkit-line-clamp:4;overflow:hidden;color:rgba(255,255,255,.88);margin-top:1px}
${S} .u3p-nf .th{width:38px;height:38px;border-radius:8px;background-size:cover;background-position:center;flex:0 0 auto}
${S} .u3p-nf:focus-visible{outline:2px solid #fff;outline-offset:2px}
@media (prefers-reduced-transparency:reduce){${S} .u3p-nf{background:#2c2c2e;-webkit-backdrop-filter:none;backdrop-filter:none}}
`;
  const css = NF(SA) + NF(SL) + `
#stack > ${SA},#stack > ${SL}{background:#000;overflow:hidden;color:#fff}
${SA} > .amb,${SL} > .amb{display:none}
/* ask */
${SA} .u3p-ok{position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.2),#000 62%),url(${IMG.p21}) center top/auto 62% no-repeat,#000}
${SA} .u3p-drop{position:absolute;left:12px;right:12px;top:58px;z-index:9;animation:u3pDrop .7s cubic-bezier(.2,.9,.25,1.08) .25s both}
@keyframes u3pDrop{0%{transform:translateY(-150px)}100%{transform:none}}
${SA} .u3p-ask{position:absolute;left:10px;right:10px;bottom:10px;border-radius:38px;background:#1c1c1e;padding:26px 18px 18px;z-index:9;text-align:center;animation:u3pUp .5s cubic-bezier(.2,.9,.25,1) both}
@keyframes u3pUp{0%{transform:translateY(110%)}100%{transform:none}}
${SA} .u3p-ask h3{font-size:24px;font-weight:700;letter-spacing:-.01em;margin:0;line-height:1.25}
${SA} .u3p-ask p{color:#aeaeb2;font-size:15px;margin:6px 0 0;line-height:1.4}
${SA} .u3p-wbtn{all:unset;box-sizing:border-box;cursor:pointer;width:100%;min-height:52px;border-radius:26px;background:#fff;color:#000;font-weight:600;font-size:16px;display:flex;align-items:center;justify-content:center;margin-top:22px;padding:0 16px}
${SA} .u3p-tb{all:unset;box-sizing:border-box;cursor:pointer;width:100%;min-height:44px;display:flex;align-items:center;justify-content:center;font-size:16px;margin-top:4px;color:#c7c7cc}
${SA} .u3p-wbtn:active,${SA} .u3p-tb:active{transform:scale(.96)}
${SA} .u3p-wbtn:focus-visible,${SA} .u3p-tb:focus-visible{outline:2px solid #fff;outline-offset:2px}
${SA} .u3p-scrim{position:absolute;inset:0;background:rgba(0,0,0,.45);z-index:20;opacity:0;pointer-events:none;transition:opacity .25s}
${SA} .u3p-scrim.on{opacity:1;pointer-events:auto}
${SA} .u3p-sys{position:absolute;left:50%;top:50%;width:min(270px,calc(100% - 32px));transform:translate(-50%,-50%) scale(1.1);opacity:0;z-index:21;border-radius:14px;background:rgba(44,44,46,.96);-webkit-backdrop-filter:blur(30px);backdrop-filter:blur(30px);overflow:hidden;text-align:center;transition:transform .3s cubic-bezier(.2,.9,.25,1),opacity .2s}
${SA} .u3p-sys.on{transform:translate(-50%,-50%);opacity:1}
${SA} .u3p-sys .m{padding:19px 16px 16px}
${SA} .u3p-sys .m b{display:block;font-size:17px;font-weight:600;line-height:1.3}
${SA} .u3p-sys .m p{font-size:13px;margin:4px 0 0;line-height:1.35;color:#fff}
${SA} .u3p-sys .a{display:grid;grid-template-columns:1fr 1fr;border-top:.5px solid rgba(255,255,255,.18)}
${SA} .u3p-sys .a button{all:unset;cursor:pointer;min-height:44px;display:flex;align-items:center;justify-content:center;font-size:17px;color:#fff;padding:0 8px}
${SA} .u3p-sys .a button+button{border-left:.5px solid rgba(255,255,255,.18);font-weight:600}
${SA} .u3p-sys .a button:focus-visible{outline:2px solid #fff;outline-offset:-4px}
.reduce-motion ${SA} .u3p-drop,.reduce-motion ${SA} .u3p-ask{animation-name:u3pFade}
@media (prefers-reduced-motion:reduce){${SA} .u3p-drop,${SA} .u3p-ask{animation-name:u3pFade}}
@keyframes u3pFade{0%{opacity:0;transform:none}100%{opacity:1;transform:none}}
/* lock */
${SL} .u3p-bg{position:absolute;inset:0;overflow:hidden}
${SL} .u3p-lock{position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.28),rgba(0,0,0,.05) 40%,rgba(0,0,0,.5)),url(${IMG.p8}) 60% center/cover;transition:filter .35s,transform .35s}
${SL} .u3p-lock.blur{filter:blur(14px) brightness(.6);transform:scale(1.1)}
${SL} .u3p-time{position:absolute;left:0;right:0;top:0;text-align:center;pointer-events:none}
${SL} .u3p-time .d{font-size:16px;font-weight:600;padding-top:74px;opacity:.92}
${SL} .u3p-time .h{font-size:84px;font-weight:600;letter-spacing:-.04em;line-height:1}
${SL} .u3p-ns{position:absolute;left:12px;right:12px;bottom:96px;height:300px;text-align:left}
${SL} .u3p-ns .u3p-nf{position:absolute;left:0;right:0;bottom:0;transform-origin:50% 100%;z-index:calc(9 - var(--n));cursor:pointer}
${SL} .u3p-ns.ready .u3p-nf{transition:transform .55s cubic-bezier(.2,.85,.2,1),opacity .4s}
${SL} .u3p-ns:not(.o) .u3p-nf:not(:first-of-type)>*{opacity:0}
${SL} .u3p-ns .u3p-nf>*{transition:opacity .3s}
${SL} .u3p-cover{all:unset;position:absolute;left:0;right:0;bottom:-24px;height:120px;z-index:12;cursor:pointer;border-radius:24px}
${SL} .u3p-cover:focus-visible{outline:2px solid #fff;outline-offset:2px}
${SL} .u3p-lb{position:absolute;bottom:28px;left:34px;right:34px;display:flex;justify-content:space-between}
${SL} .u3p-lb button{all:unset;cursor:pointer;width:46px;height:46px;border-radius:50%;background:rgba(90,90,94,.6);-webkit-backdrop-filter:blur(20px);backdrop-filter:blur(20px);display:flex;align-items:center;justify-content:center;color:#fff}
${SL} .u3p-lb button:active{transform:scale(.94)}
${SL} .u3p-lb button:focus-visible{outline:2px solid #fff;outline-offset:2px}
${SL} .u3p-dim{all:unset;position:absolute;inset:0;z-index:7;cursor:default}
${SL} .u3p-pop{position:absolute;left:12px;right:12px;top:150px;bottom:12px;z-index:8;overflow-y:auto;scrollbar-width:none;pointer-events:none}
${SL} .u3p-pop>*{pointer-events:auto}
${SL} .u3p-exp{position:relative;border-radius:30px;overflow:hidden;background:rgba(44,44,46,.94);z-index:8;animation:u3pMenu .5s cubic-bezier(.2,.9,.25,1.08) both;transform-origin:50% 0}
${SL} .u3p-exp .mpw{position:relative}
${SL} .u3p-exp .mp{height:210px;background:url(${IMG.map}) center/180%;filter:grayscale(1) brightness(1.7) contrast(1.15)}
${SL} .u3p-exp .mk{position:absolute;left:50%;top:102px;transform:translate(-50%,-50%);z-index:2;text-align:center;font-size:13px;font-weight:600}
${SL} .u3p-exp .mk i{display:block;width:18px;height:18px;margin:0 auto 5px;border-radius:50%;background:#fff;box-shadow:0 0 0 7px rgba(255,255,255,.22)}
${SL} .u3p-exp .u3p-nf.flat{border-radius:0;box-shadow:none;background:none;-webkit-backdrop-filter:none;backdrop-filter:none;padding:14px 16px 16px;cursor:pointer}
${SL} .u3p-acts{position:relative;margin:38px 68px 0 0;border-radius:24px;background:rgba(44,44,46,.94);overflow:hidden;z-index:8;animation:u3pMenu .5s .08s cubic-bezier(.2,.9,.25,1.08) both;transform-origin:0 0}
${SL} .u3p-acts button{all:unset;box-sizing:border-box;cursor:pointer;width:100%;display:flex;align-items:center;justify-content:space-between;min-height:48px;padding:0 18px;font-size:16px;color:#fff}
${SL} .u3p-acts button+button{border-top:.5px solid rgba(255,255,255,.14)}
${SL} .u3p-acts button:active{background:rgba(255,255,255,.08)}
${SL} .u3p-acts button:focus-visible{outline:2px solid #fff;outline-offset:-3px}
@keyframes u3pMenu{0%{transform:scale(.4);opacity:0}100%{transform:none;opacity:1}}
.reduce-motion ${SL} .u3p-exp,.reduce-motion ${SL} .u3p-acts{animation-name:u3pFade}
.reduce-motion ${SL} .u3p-ns.ready .u3p-nf{transition:opacity .25s}
@media (prefers-reduced-motion:reduce){${SL} .u3p-exp,${SL} .u3p-acts{animation-name:u3pFade}${SL} .u3p-ns.ready .u3p-nf{transition:opacity .25s}}
@media (prefers-reduced-transparency:reduce){${SL} .u3p-exp,${SL} .u3p-acts{background:#2c2c2e}${SL} .u3p-lb button{background:#3a3a3c}}
`;
  const st = document.createElement('style'); st.dataset.u3 = 'push'; st.textContent = css; document.head.appendChild(st);
})(window.Proto);
