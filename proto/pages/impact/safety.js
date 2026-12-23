/* Lane C · ADA-GAP #20 — night-walk safety + nearby privacy.
   safety-share   : one-tap "share my live route with a friend" (page + global sheet 'safety-share').
                    While sharing, an iOS-style location capsule sits behind the status-bar clock; tap it to manage / stop.
   privacy-nearby : nearby presence is opt-in, fuzzed ~200 m, who can see you, hide at night, report / block explained.
   Exports: P.safety.openShare(), P.safety.button(opts) → HTML for a glass 「安全」 button (place in roam-session controls),
            P.safety.stop(), P.safety.state.
   Native: live location via the server; haptics annotated (success on start, warning on stop).
   Class prefix: sfy- */
(function (P) {
  'use strict';
  const ui = P.ui; const esc = P.esc; const I = P.icon; const A = ui.attrs;
  const en = () => P.lang() === 'en';
  const phone = document.getElementById('phone');

  // icons this lane needs (added to the shared registry under its own names)
  Object.assign(P.icons, {
    'sfy-shield': '<path fill="currentColor" d="M12 2.2 4.5 5v6.1c0 4.9 3.2 9.2 7.5 10.7 4.3-1.5 7.5-5.8 7.5-10.7V5zm-1.2 13.6-3.5-3.5 1.4-1.4 2.1 2.1 4.6-4.6 1.4 1.4z"/>',
    'sfy-arrow': '<path fill="currentColor" d="M20.5 3.5 3.6 10.6c-.8.3-.7 1.4.1 1.6l6.6 1.5 1.5 6.6c.2.8 1.3.9 1.6.1z"/>',
    'sfy-battery': '<rect x="2.5" y="7" width="17" height="10" rx="2.6" fill="none" stroke="currentColor" stroke-width="1.8"/><rect x="4.6" y="9.1" width="9.5" height="5.8" rx="1.2" fill="currentColor"/><path fill="currentColor" d="M20.8 10.2h.6c.5 0 .9.4.9.9v1.8c0 .5-.4.9-.9.9h-.6z"/>',
    'sfy-eyeoff': '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" d="M3 3l18 18M10.6 6.1A9.9 9.9 0 0 1 12 6c5 0 8.5 4.2 9.5 6-.5.9-1.6 2.4-3.1 3.7M6.5 7.6C4.6 8.9 3.2 10.8 2.5 12c1 1.8 4.5 6 9.5 6 1.6 0 3-.4 4.3-1.1M9.9 10a3 3 0 0 0 4.1 4.1"/>',
    'sfy-block': '<circle cx="12" cy="12" r="8.6" fill="none" stroke="currentColor" stroke-width="2"/><path stroke="currentColor" stroke-width="2" d="M6 6l12 12"/>',
    'sfy-flag': '<path fill="currentColor" d="M5 3h2v18H5zM8 4h11l-2.5 4.5L19 13H8z"/>',
  });

  /* ---------------- state ---------------- */
  const CONTACTS = [
    { id: 'you', n: '阿柚', s: '外滩夜行俱乐部', a: 'assets/member/memoji-2.webp' },
    { id: 'lin', n: '林野', s: '常一起走', a: 'assets/member/memoji-1.webp' },
    { id: 'mom', n: '妈妈', s: '紧急联系人', init: '妈', c: '#B5577B' },
    { id: 'host', n: '老周', s: '俱乐部主理人', a: 'assets/member/memoji-3.webp' },
  ];
  const DUR = () => (en() ? ['Until I arrive', '1 hour', 'Until I stop'] : ['到达终点', '1 小时', '直到我关闭']);
  const S = { pick: 'you', dur: 0, see: { route: true, battery: true, eta: true }, sharing: null };
  const contact = (id) => CONTACTS.find((c) => c.id === id) || CONTACTS[0];
  const dest = () => (P.play && P.play.active && P.play.active.next) || '外滩源';
  const avatar = (c, size) => c.a ? `<img src="${c.a}" alt="" width="${size}" height="${size}">` : `<span class="ini" style="background:${c.c}">${esc(c.init)}</span>`;

  /* ---------------- styles ---------------- */
  Object.assign(window.__EN = window.__EN || {}, {
    '分享实时路线': 'Share live route', '分享给': 'Share with', '共享多久': 'Duration', '对方能看到': 'They can see', '始终包含': 'Always on',
    '开始共享': 'Start sharing', '结束后 24 小时内删除路线': 'Route deleted within 24 h after', '紧急情况': 'Emergency', '拨打 110': 'Call 110',
    '通话时，实时路线继续分享给已选的朋友。': 'During the call, your live route keeps sharing with the friends you chose.', '更多': 'More', '添加联系人': 'Add a contact',
    '还没有可以分享的好友': 'No friends to share with yet', '对方会立刻看不到你的位置。': 'They will stop seeing your location right away.', '后结束': ' ',
    '默认不出现在「附近的局」': 'Hidden from Nearby games by default', '你看到的': 'You see', '别人看到的': 'Others see', '范围随机偏移 · 每 15 分钟更新': 'Randomly offset · updates every 15 min',
    '没有人': 'Nobody', '互相关注的好友': 'Mutual follows', '同俱乐部成员': 'Club members', '任何时间': 'Any time', '拉黑与举报规则': 'Block and report rules',
    '附近': 'Nearby', '对方看不到你': 'They can\'t see you', '帖文与组局': 'Posts and games', '对方看不到': 'Hidden from them', '私信': 'Messages', '对方不能私信你': 'They can\'t message you',
    '通知': 'Notice', '对方不会收到': 'They aren\'t notified', '入口': 'Where', '主页、消息或附近的局里长按': 'Long-press on a profile, message or Nearby game', '处理': 'Handled', '24 小时内': 'Within 24 hours',
    '匿名': 'Anonymous', '对方看不到是谁举报': 'They don\'t see who reported', '直接拨打 110': 'Call 110 directly', '实时路线': 'Live route', '手机电量': 'Battery', '预计到达时间': 'ETA', '预计到达': 'ETA',
    '我已安全到达': 'I\'m safe', '延长 30 分钟': 'Extend 30 min', '停止共享': 'Stop sharing', '分钟后结束': 'min left', '2 分钟前看过': 'Viewed 2 min ago',
  });
  const css = `
/* R5 owner-1219f · direction A (dark). Tokens live on .sfy so the global sheet keeps them over any page. */
.sfy{--sfy-ok:#5FC2A4;--paper:#15110D;--card:#231D17;--card2:#2E261F;--ink:#F2EBDF;--ink2:#B3A797;--ink3:#948878;--accent:#FF6F61;--seal:#B8281F;--on-seal:#FFF3EA;--gold:#D9B54A;--line:rgba(242,235,223,.10);color:var(--ink)}
.sfy .group{margin:0 20px;background:var(--card)!important;border-radius:26px}
.sfy .cell{min-height:56px;padding:12px 18px}
.sfy .cell+.cell::before{left:18px;border-color:var(--line)}.sfy .cell.icon+.cell.icon::before{left:60px}
.sfy .cell .tx span,.sfy .cell .val{color:var(--ink2)}
.sfy .cell .ic{background:#3A3129}
.sfy .group-title,.sfy-lab{margin:28px 36px 8px;font:400 13px var(--sys);color:var(--ink2)}
.sfy .group-foot{margin:8px 36px 0;color:var(--ink3)}
.sfy .btn.primary{background:#FFF7EE;color:#1F1A15}
.sfy .btn.secondary{background:rgba(242,235,223,.08);border-color:rgba(242,235,223,.12)}
.sfy .btn.danger{background:rgba(255,105,97,.14);color:#FF8A7F}
.sfy .seg{margin:0 20px;height:36px;padding:2px;border-radius:10px;background:rgba(242,235,223,.08)}
.sfy .seg button{height:32px;border-radius:8px;font:600 14px var(--sys);color:var(--ink2)}.sfy .seg button.sel{color:var(--ink)}
.sfy .seg .thumb{top:2px;bottom:2px;border-radius:8px;background:#4A3F35}
.sfy-head{display:flex;align-items:center;gap:14px;padding:4px 20px 0}
.sfy-head .badge{width:52px;height:52px;border-radius:16px;display:grid;place-items:center;background:#1F6E5A;color:#E6FFF6;flex:0 0 auto}
.sfy-head b{font:700 22px/1.25 var(--sysd)}
.sfy-people{display:flex;gap:14px;overflow-x:auto;padding:4px 20px 6px;scrollbar-width:none}
.sfy-people::-webkit-scrollbar{display:none}
.sfy-p{flex:0 0 auto;width:66px;display:flex;flex-direction:column;align-items:center;gap:6px;background:none;border:0;color:var(--ink);cursor:pointer;padding:0;font:500 13px var(--sys)}
.sfy-p .av{position:relative;width:62px;height:62px;border-radius:50%;padding:3px;box-shadow:inset 0 0 0 2px transparent;transition:box-shadow .25s}
.sfy-p .av img,.sfy-p .av .ini{width:56px;height:56px;border-radius:50%;object-fit:cover;display:grid;place-items:center;background:#3A3129;font:700 20px var(--sysd);color:#fff}
.sfy-p.sel .av{box-shadow:inset 0 0 0 2px var(--ink)}
.sfy-p .av .ck{position:absolute;right:-2px;bottom:-2px;width:22px;height:22px;border-radius:50%;background:var(--ink);color:#1F1A15;display:grid;place-items:center;opacity:0;transform:scale(.4);transition:transform .3s var(--spring),opacity .2s;box-shadow:0 0 0 2px var(--paper)}
.sfy-p.sel .av .ck{opacity:1;transform:none}
.sfy-p small{font:400 12px var(--sys);color:var(--ink3);white-space:nowrap;max-width:72px;overflow:hidden;text-overflow:ellipsis}
.sfy-p.more .av{display:grid;place-items:center;background:var(--card)}
.sfy-durnote{margin:8px 36px 0;font:400 13px var(--sys);color:var(--ink3);min-height:18px}
.sfy-lock{font:500 13px var(--sys);color:var(--ink3);display:flex;align-items:center;gap:4px}
.sfy-prev{margin:0 20px;display:flex;gap:10px;align-items:flex-end}
.sfy-prev .ava img,.sfy-prev .ava .ini{width:32px;height:32px;border-radius:50%;object-fit:cover;display:grid;place-items:center;font:700 13px var(--sysd);color:#fff}
.sfy-prev .r5-quote{flex:1}
.sfy-act{padding:22px 20px 0;display:flex;flex-direction:column;gap:10px}
.sfy-cap{margin:10px 36px 0;font:400 13px var(--sys);color:var(--ink3);text-align:center}
.sfy-btn{gap:6px!important;padding:0 14px!important;font:600 15px var(--sys);color:var(--ink)}
.sfy-btn svg{width:19px!important;height:19px!important}
.sfy-btn.icon{padding:0!important}
.sfy-btn.on{background:rgba(95,194,164,.28)!important;color:#8FE3C9;box-shadow:inset 0 0 0 .5px rgba(95,194,164,.6)}
/* live capsule behind the clock (iOS "location in use" pattern) */
.sfy-live{position:absolute;top:14px;left:27px;height:27px;width:82px;border-radius:12px;background:#0A84FF;z-index:88;border:0;padding:0;cursor:pointer;opacity:0;transform:scale(.6);pointer-events:none;transition:transform .45s var(--spring),opacity .2s}
.sfy-live::before{content:"";position:absolute;inset:-9px -6px}
.sfy-live.on{opacity:1;transform:none;pointer-events:auto}
.sfy-live svg{position:absolute;right:7px;top:7px;width:13px;height:13px;color:#fff}
/* manage (sharing) */
.sfy-live-card{margin:4px 20px 0;padding:18px;border-radius:26px;background:var(--card)}
.sfy-live-card .top{display:flex;align-items:center;gap:12px}
.sfy-live-card .top img,.sfy-live-card .top .ini{width:48px;height:48px;border-radius:50%;object-fit:cover;display:grid;place-items:center;font:700 17px var(--sysd);color:#fff}
.sfy-live-card .top b{display:block;font:600 17px var(--sys)}
.sfy-live-card .top span{font:400 14px var(--sys);color:var(--ink2)}
.sfy-left{margin-top:16px;font:800 56px/1 var(--sysd);letter-spacing:-2px;font-variant-numeric:tabular-nums}
.sfy-left small{font:500 15px var(--sys);letter-spacing:0;color:var(--ink2);margin-left:8px}
.sfy-chips{display:flex;gap:16px;flex-wrap:wrap;margin-top:14px}
/* privacy-nearby */
.sfy-intro{margin:-8px 20px 16px;font:400 15px var(--sys);color:var(--ink2)}
.sfy-fuzz{margin:0 20px;display:grid;grid-template-columns:1fr 1fr;gap:8px}
.sfy-fz{position:relative;aspect-ratio:1/1.08;border-radius:22px;overflow:hidden;background:#0d1320 url(assets/gameplay/map-9914601-dark.jpg) 46% 52%/260%;filter:sepia(.25)}
.sfy-fz::after{content:"";position:absolute;inset:0;background:radial-gradient(90% 80% at 50% 45%,transparent 30%,rgba(21,17,13,.6))}
.sfy-fz .cap{position:absolute;left:12px;right:12px;bottom:10px;z-index:2}
.sfy-fz .cap b{display:block;font:600 14px var(--sys)}
.sfy-pin{position:absolute;left:50%;top:42%;width:16px;height:16px;margin:-8px;border-radius:50%;background:#0A84FF;border:3px solid #fff;box-shadow:0 0 0 8px rgba(10,132,255,.22),0 2px 6px rgba(0,0,0,.5);z-index:1}
.sfy-zone{position:absolute;left:58%;top:36%;width:104px;height:104px;margin:-52px;border-radius:50%;background:radial-gradient(circle,rgba(217,181,74,.36),rgba(217,181,74,.1) 62%,rgba(217,181,74,0) 72%);border:1.5px dashed rgba(217,181,74,.75);z-index:1;transition:opacity .3s,transform .4s var(--spring)}
.sfy-zone i{position:absolute;left:50%;top:50%;transform:translate(-50%,-50%);font:600 12px var(--sys);font-style:normal;color:#F3DC97;white-space:nowrap}
.sfy-fz .ghost{position:absolute;left:50%;top:42%;width:10px;height:10px;margin:-5px;border-radius:50%;border:1.5px dashed rgba(255,255,255,.35);z-index:1}
.sfy-fz .hide{position:absolute;inset:0;z-index:3;display:none;flex-direction:column;align-items:center;justify-content:center;gap:8px;background:rgba(21,17,13,.7);font:600 14px var(--sys);color:var(--ink2);text-align:center;padding:0 12px}
.sfy-fuzz.none .sfy-fz.them .hide{display:flex}
.sfy-fuzz.none .sfy-zone{opacity:0;transform:scale(.4)}
.sfy-scale{position:absolute;right:12px;top:12px;z-index:2;font:600 12px var(--sys);color:var(--ink2);display:flex;flex-direction:column;align-items:flex-end;gap:3px}
.sfy-scale i{display:block;width:52px;height:5px;border:1.5px solid rgba(255,255,255,.6);border-top:0}
.sfy-who .cell .sfy-ck{color:var(--accent);opacity:0;transition:opacity .2s;display:flex}
.sfy-who .cell.on .sfy-ck{opacity:1}
`;
  const st = document.createElement('style'); st.id = 'sfy-style'; st.textContent = css; document.head.appendChild(st);

  /* ---------------- live capsule ---------------- */
  const live = document.createElement('button');
  live.className = 'sfy-live'; live.setAttribute('aria-label', '正在共享实时路线，点按管理'); live.dataset.sheet = 'safety-share';
  live.innerHTML = I('sfy-arrow', 13);
  if (phone) phone.appendChild(live);
  const sync = () => {
    live.classList.toggle('on', !!S.sharing);
    document.querySelectorAll('.sfy-btn').forEach((b) => b.classList.toggle('on', !!S.sharing));
  };

  /* ---------------- builders ---------------- */
  const durNote = (i) => i === 0 ? (en() ? `Ends automatically when you reach ${dest() === '外滩源' ? 'the Bund Origin' : dest()}` : `到达${dest()}后自动结束`) : i === 1 ? (en() ? 'Ends automatically after 1 hour' : '1 小时后自动结束') : (en() ? "Keeps sharing until you turn it off — we'll remind you every hour" : '一直共享，直到你关闭；每过 1 小时会提醒你一次');
  const previewMsg = () => {
    const c = contact(S.pick); const parts = [];
    if (en()) {
      parts.push(`Explorer is walking at night and shared their live route with you.`);
      if (S.see.eta) parts.push('Expected at the Bund Origin around 21:40.');
      if (S.see.battery) parts.push('Battery 64%.');
      return { to: c.n, text: parts.join(' ') };
    }
    parts.push('探索者 正在夜行，和你共享了实时路线。');
    if (S.see.eta) parts.push(`预计 21:40 到达${dest()}。`);
    if (S.see.battery) parts.push('手机电量 64%。');
    return { to: c.n, text: parts.join('') };
  };
  const seeRow = (k, ic, t, sub, locked) => `<div class="cell icon"><span class="ic">${I(ic, 18)}</span><div class="tx"><b>${t}</b>${sub ? `<span>${sub}</span>` : ''}</div>${locked ? `<span class="sfy-lock">${I('lock', 12)}始终包含</span>` : `<button class="toggle${S.see[k] ? ' on' : ''}" data-sfy-see="${k}" aria-label="${t}" aria-pressed="${S.see[k]}"></button>`}</div>`;
  const shareForm = (noContacts) => {
    const pv = previewMsg(); const c = contact(S.pick);
    return `<div class="sfy">
      <div class="sfy-head"><span class="badge">${I('sfy-shield', 28)}</span><b>分享实时路线</b></div>
      <div class="sfy-lab">分享给</div>
      ${noContacts ? `<div class="group">${ui.cell({ icon: 'plus', title: '添加联系人', sub: '还没有可以分享的好友', on: { push: 'im-new' } })}</div>`
        : `<div class="sfy-people" role="radiogroup" aria-label="分享给">${CONTACTS.map((x) => `<button class="sfy-p${x.id === S.pick ? ' sel' : ''}" role="radio" aria-checked="${x.id === S.pick}" data-sfy-pick="${x.id}"><span class="av">${avatar(x, 56)}<span class="ck">${I('check', 13)}</span></span>${esc(x.n)}<small>${esc(x.s)}</small></button>`).join('')}<button class="sfy-p more" data-push="im-new"><span class="av">${I('plus', 22)}</span>更多<small>通讯录</small></button></div>`}
      <div class="sfy-lab">共享多久</div>
      ${ui.seg(DUR(), S.dur, null, 'segmented').replace('data-seg', 'data-seg data-sfy-dur')}
      <div class="sfy-durnote" data-sfy-durnote>${esc(durNote(S.dur))}</div>
      <div class="sfy-lab">对方能看到</div>
      <div class="group sfy-see">${seeRow('route', 'route', '实时路线', '', true)}${seeRow('battery', 'sfy-battery', '手机电量', '')}${seeRow('eta', 'clock', '预计到达时间', '')}</div>
      ${noContacts ? '' : `<div class="sfy-lab" data-sfy-to>${esc(en() ? `${pv.to} will receive` : `${pv.to} 会收到`)}</div><div class="sfy-prev" aria-live="polite"><span class="ava">${avatar(c, 32)}</span><figure class="r5-quote"><blockquote data-sfy-msg>${esc(pv.text)}</blockquote></figure></div>`}
      <div class="sfy-act"><button class="btn primary" data-sfy-start${noContacts ? ' disabled' : ''}>${I('sfy-arrow', 18)}开始共享</button></div>
      <div class="sfy-cap">结束后 24 小时内删除路线</div>
      ${sosHtml()}<div style="height:18px"></div></div>`;
  };
  const sosHtml = () => `<div class="sfy-lab">紧急情况</div><div class="group">${ui.cell({ icon: 'phone', title: '拨打 110', destructive: true, chev: false, on: { dialog: { title: '拨打 110？', msg: '通话时，实时路线继续分享给已选的朋友。', ok: '拨打 110', danger: true, then: { toast: '正在呼叫 110' } } } })}</div>`;
  const remain = () => {
    const sh = S.sharing; if (!sh) return '';
    if (sh.dur === 0) return en() ? `<span style="font-size:30px;letter-spacing:-.5px">Until you arrive</span>` : `<span style="font-size:30px;letter-spacing:-.5px">到达${esc(dest())}</span><small>后结束</small>`;
    if (sh.dur === 2) return en() ? '<span style="font-size:30px;letter-spacing:-.5px">Until you stop</span>' : '<span style="font-size:30px;letter-spacing:-.5px">直到你关闭</span>';
    const left = Math.max(0, Math.ceil((sh.ends - Date.now()) / 60000));
    return `<span data-sfy-left>${left}</span><small>${en() ? 'min left' : '分钟后结束'}</small>`;
  };
  const manage = () => {
    const sh = S.sharing; const c = contact(sh.who);
    const chips = [['route', '实时路线'], ['battery', '手机电量'], ['eta', '预计到达']].filter(([k]) => k === 'route' || sh.see[k]).map(([, t]) => P.r5.badge('#5FC2A4', t)).join('');
    return `<div class="sfy"><div class="sfy-live-card"><div class="top">${avatar(c, 48)}<div><b>${esc(en() ? `Sharing with ${c.n}` : `正在与${c.n}共享`)}</b><span>${esc(en() ? 'Viewed 2 min ago' : '2 分钟前看过')}</span></div></div>
        <div class="sfy-left">${remain()}</div><div class="sfy-chips">${chips}</div></div>
      <div class="sfy-act">
        <button class="btn primary" data-sfy-arrived>${I('check', 18)}我已安全到达</button>
        ${sh.dur === 1 ? '<button class="btn secondary" data-sfy-extend>延长 30 分钟</button>' : ''}
        <button class="btn danger" data-dialog='${esc(JSON.stringify({ title: '停止共享？', msg: '对方会立刻看不到你的位置。', ok: '停止共享', danger: true, then: { sfystop: '' } }))}'>停止共享</button>
      </div>${sosHtml()}<div style="height:18px"></div></div>`;
  };
  const sheetHtml = () => (S.sharing ? manage() : shareForm(false));

  P.sheets = P.sheets || {};
  P.sheets['safety-share'] = () => ({ html: `<h4>${S.sharing ? '共享中' : '夜行安全'}</h4>${sheetHtml()}`, full: true });

  /* ---------------- actions ---------------- */
  const vib = (p) => { try { (window.Proto && window.Proto.haptic ? window.Proto.haptic((Array.isArray(p) ? 'success' : (p >= 20 ? 'rigid' : p >= 12 ? 'medium' : 'light'))) : 0); } catch (_) { /* native: UINotificationFeedbackGenerator */ } };
  const start = (btn) => {
    if (btn) { btn.classList.add('busy'); btn.innerHTML = ''; }
    setTimeout(() => {
      const c = contact(S.pick);
      S.sharing = { who: c.id, dur: S.dur, see: Object.assign({}, S.see), at: Date.now(), ends: Date.now() + 60 * 60000 };
      sync(); vib([12, 40, 18]); // haptic: success
      const onSheet = !!(btn && btn.closest('.sheet'));
      if (onSheet) P.closeOverlays(); else P.nav.setState('sharing');
      if (P.island && P.island.notify) P.island.notify({ app: '夜行安全', avatar: c.a || 'assets/member/memoji-2.webp', title: en() ? `Sharing your live route with ${c.n}` : `正在与${c.n}共享实时路线`, body: en() ? 'Tap the blue pill by the clock to manage or stop' : '点按时间旁的蓝色胶囊可以管理或停止', open: { push: 'safety-share' } });
      else P.toast(en() ? `Sharing with ${c.n}` : `已开始与${c.n}共享`);
    }, 700);
  };
  const stop = (msg) => {
    if (!S.sharing) return; const c = contact(S.sharing.who); S.sharing = null; sync(); vib(20);
    P.toast(msg || (en() ? `Stopped sharing with ${c.n}` : `已停止与${c.n}共享`));
    const top = phone && phone.querySelector('.screen[data-page="safety-share"]:last-child'); if (top) P.nav.setState('normal');
  };
  document.addEventListener('click', (e) => {
    const t = e.target;
    const pick = t.closest('[data-sfy-pick]');
    if (pick) {
      S.pick = pick.dataset.sfyPick; const root = pick.closest('.sfy');
      root.querySelectorAll('[data-sfy-pick]').forEach((b) => { const on = b === pick; b.classList.toggle('sel', on); b.setAttribute('aria-checked', String(on)); });
      updPreview(root); vib(6); return;
    }
    const see = t.closest('[data-sfy-see]');
    if (see) { e.stopPropagation(); const k = see.dataset.sfySee; S.see[k] = !S.see[k]; see.classList.toggle('on', S.see[k]); see.setAttribute('aria-pressed', String(S.see[k])); updPreview(see.closest('.sfy')); return; }
    const dur = t.closest('[data-sfy-dur] button[data-p]');
    if (dur) { S.dur = +dur.dataset.p; const n = dur.closest('.sfy').querySelector('[data-sfy-durnote]'); if (n) n.textContent = durNote(S.dur); return; }
    if (t.closest('[data-sfy-start]')) { start(t.closest('[data-sfy-start]')); return; }
    if (t.closest('[data-sfy-arrived]')) { const c = S.sharing && contact(S.sharing.who); P.closeOverlays(); stop(c ? (en() ? `Told ${c.n} you got there safely` : `已告诉${c.n}：你安全到达了`) : ''); return; }
    if (t.closest('[data-sfy-extend]')) { if (S.sharing) { S.sharing.ends += 30 * 60000; const l = document.querySelector('[data-sfy-left]'); if (l) l.textContent = String(Math.ceil((S.sharing.ends - Date.now()) / 60000)); P.toast(en() ? 'Extended by 30 minutes' : '已延长 30 分钟'); } return; }
    if (t.closest('[data-sfystop]')) { P.closeOverlays(); stop(); }
  });
  function updPreview(root) {
    if (!root) return; const pv = previewMsg();
    const to = root.querySelector('[data-sfy-to]'); const m = root.querySelector('[data-sfy-msg]'); const av = root.querySelector('.sfy-prev .ava');
    if (to) to.textContent = en() ? `${pv.to} will receive` : `${pv.to} 会收到`;
    if (m) m.textContent = pv.text;
    if (av) av.innerHTML = avatar(contact(S.pick), 32);
  }
  setInterval(() => { // countdown + auto-end for "1 小时"
    const sh = S.sharing; if (!sh) return;
    if (sh.dur === 1 && Date.now() >= sh.ends) { stop(en() ? 'Sharing ended after 1 hour' : '已共享满 1 小时，自动结束'); return; }
    const l = document.querySelector('[data-sfy-left]'); if (l) l.textContent = String(Math.max(0, Math.ceil((sh.ends - Date.now()) / 60000)));
  }, 5000);

  P.safety = {
    get state() { return S; },
    openShare() { P.openSheet('safety-share'); },
    stop() { stop(); },
    // glass 「安全」 button for roam-session controls; opts.compact → icon-only (44×44) for the side column
    button(opts) {
      const o = opts || {};
      return `<button class="glass-btn sfy-btn${o.compact ? ' icon' : ''}${S.sharing ? ' on' : ''}" data-sheet="safety-share" aria-label="${esc('安全 · 分享实时路线')}">${I('sfy-shield', 19)}${o.compact ? '' : '<span>安全</span>'}</button>`;
    },
  };

  /* ---------------- safety-share page ---------------- */
  P.page({
    id: 'safety-share', title: '夜行安全', area: '我的', route: null,
    states: ['normal', 'sharing', 'no-contacts'],
    render: ({ state }) => {
      if (state === 'sharing' && !S.sharing) { S.sharing = { who: S.pick, dur: 1, see: Object.assign({}, S.see), at: Date.now(), ends: Date.now() + 58 * 60000 }; setTimeout(sync, 0); }
      if (state !== 'sharing' && S.sharing && state === 'normal') return manage() + footLinks();
      return (state === 'sharing' ? manage() : shareForm(state === 'no-contacts')) + footLinks();
    },
    bind: () => sync(),
  });
  const footLinks = () => `<div class="sfy"><div class="sfy-lab">更多</div><div class="group">${ui.cell({ icon: 'sfy-eyeoff', title: '附近可见与位置模糊', on: { push: 'privacy-nearby' } })}${ui.cell({ icon: 'sfy-block', title: '黑名单', on: { push: 'blocked-users' } })}${ui.cell({ icon: 'sfy-flag', title: '我的举报', on: { push: 'report-list' } })}</div></div><div style="height:120px"></div>`;

  /* ---------------- privacy-nearby ---------------- */
  const PV = { who: 0, night: true, roamHide: false };
  const WHO = [['没有人'], ['互相关注的好友'], ['同俱乐部成员']];
  P.page({
    id: 'privacy-nearby', title: '附近可见', area: '我的', route: null,
    states: ['normal', 'visible', 'signed-out'],
    render: ({ state }) => {
      if (state === 'signed-out') return ui.signedOut({ detail: '登录后管理谁能在附近看到你' });
      if (state === 'visible' && PV.who === 0) PV.who = 1;
      if (state === 'normal' && PV._st !== 'normal') PV.who = 0;
      PV._st = state;
      return `<div class="sfy">
        <div class="sfy-intro">默认不出现在「附近的局」</div>
        <div class="sfy-fuzz${PV.who === 0 ? ' none' : ''}" data-sfy-fuzz>
          <div class="sfy-fz"><span class="sfy-pin"></span><div class="cap"><b>你看到的</b></div></div>
          <div class="sfy-fz them"><span class="sfy-scale">200 m<i></i></span><span class="ghost"></span><span class="sfy-zone"><i>约 200 米</i></span><div class="cap"><b>别人看到的</b></div><div class="hide">${I('sfy-eyeoff', 24)}没有人能看到你</div></div>
        </div>
        <div class="group-foot" style="margin:10px 36px 0">范围随机偏移 · 每 15 分钟更新</div>
        <div class="group-title">谁可以在附近看到我</div>
        <div class="group sfy-who" role="radiogroup" aria-label="谁可以在附近看到我">${WHO.map(([t], i) => `<div class="cell${PV.who === i ? ' on' : ''}" role="radio" aria-checked="${PV.who === i}" tabindex="0" data-sfy-who="${i}"><div class="tx"><b>${t}</b></div><span class="sfy-ck">${I('check', 18)}</span></div>`).join('')}</div>
        <div class="group-title">夜间</div>
        <div class="group">
          <div class="cell"><div class="tx"><b>夜里漫游时隐藏我</b><span>21:00 – 06:00</span></div><button class="toggle${PV.night ? ' on' : ''}" data-sfy-pv="night" aria-label="夜里漫游时隐藏我" aria-pressed="${PV.night}"></button></div>
          <div class="cell"><div class="tx"><b>漫游时一律隐藏</b><span>任何时间</span></div><button class="toggle${PV.roamHide ? ' on' : ''}" data-sfy-pv="roamHide" aria-label="漫游时一律隐藏" aria-pressed="${PV.roamHide}"></button></div>
          ${ui.cell({ icon: 'sfy-shield', title: '分享实时路线给朋友', on: { push: 'safety-share' } })}
        </div>
        <div class="group-title">举报与拉黑</div>
        <div class="group">${ui.cell({ icon: 'sfy-block', title: '黑名单', on: { push: 'blocked-users' } })}${ui.cell({ icon: 'sfy-flag', title: '我的举报', on: { push: 'report-list' } })}${ui.cell({ icon: 'info', title: '拉黑与举报规则', on: { sheet: 'sfy-rules' } })}</div>
        <div style="height:120px"></div></div>`;
    },
    sheets: {
      'sfy-rules': () => `<h4>拉黑与举报规则</h4><div class="sfy" style="padding-bottom:24px"><div class="sfy-lab" style="margin-top:8px">拉黑</div>${P.r5.kv([['附近', '对方看不到你'], ['帖文与组局', '对方看不到'], ['私信', '对方不能私信你'], ['通知', '对方不会收到']])}<div class="sfy-lab">举报</div>${P.r5.kv([['入口', '主页、消息或附近的局里长按'], ['处理', '24 小时内'], ['匿名', '对方看不到是谁举报'], ['紧急情况', '直接拨打 110']])}</div>`,
    },
    bind: (root) => {
      const fuzz = root.querySelector('[data-sfy-fuzz]');
      const pickWho = (cell) => {
        PV.who = +cell.dataset.sfyWho;
        root.querySelectorAll('[data-sfy-who]').forEach((c) => { const on = c === cell; c.classList.toggle('on', on); c.setAttribute('aria-checked', String(on)); });
        if (fuzz) fuzz.classList.toggle('none', PV.who === 0);
        vib(6); P.toast(PV.who === 0 ? (en() ? 'Nobody nearby can see you' : '附近没有人能看到你') : (en() ? `Visible to: ${['', 'Mutual follows', 'Club members'][PV.who]} · about 200 m` : `${WHO[PV.who][0]}可以看到你 · 约 200 米范围`));
      };
      root.querySelectorAll('[data-sfy-who]').forEach((c) => {
        c.addEventListener('click', () => pickWho(c));
        c.addEventListener('keydown', (e) => { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); pickWho(c); } });
      });
      root.querySelectorAll('[data-sfy-pv]').forEach((b) => b.addEventListener('click', (e) => {
        e.stopPropagation(); const k = b.dataset.sfyPv; PV[k] = !PV[k]; b.classList.toggle('on', PV[k]); b.setAttribute('aria-pressed', String(PV[k]));
        P.toast(PV[k] ? (en() ? 'On' : '已开启') : (en() ? 'Off' : '已关闭'));
      }));
    },
  });
})(window.Proto);
