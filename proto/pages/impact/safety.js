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
  const css = `
.sfy{--sfy-ok:#30D158}
.sfy-head{display:flex;flex-direction:column;align-items:center;text-align:center;padding:6px 24px 8px}
.sfy-head .badge{width:64px;height:64px;border-radius:20px;display:grid;place-items:center;background:linear-gradient(160deg,#2c3a55,#141a26);box-shadow:inset 0 0 0 .5px rgba(255,255,255,.18);color:#fff;margin-bottom:12px}
.sfy-head b{font:700 22px/1.25 var(--sysd);letter-spacing:-.2px}
.sfy-head p{margin:6px 0 0;font:400 15px/1.45 var(--sys);color:var(--ink2)}
.sfy-lab{margin:20px 20px 8px;font:600 13px var(--sys);color:var(--ink3)}
.sfy-people{display:flex;gap:14px;overflow-x:auto;padding:4px 20px 6px;scrollbar-width:none}
.sfy-people::-webkit-scrollbar{display:none}
.sfy-p{flex:0 0 auto;width:64px;display:flex;flex-direction:column;align-items:center;gap:6px;background:none;border:0;color:var(--ink);cursor:pointer;padding:0;font:500 13px var(--sys)}
.sfy-p .av{position:relative;width:60px;height:60px;border-radius:50%;padding:3px;box-shadow:inset 0 0 0 2px transparent;transition:box-shadow .25s}
.sfy-p .av img,.sfy-p .av .ini{width:54px;height:54px;border-radius:50%;object-fit:cover;display:grid;place-items:center;background:#3a3a3e;font:700 20px var(--sysd);color:#fff}
.sfy-p.sel .av{box-shadow:inset 0 0 0 2px #fff}
.sfy-p .av .ck{position:absolute;right:-2px;bottom:-2px;width:22px;height:22px;border-radius:50%;background:#fff;color:#000;display:grid;place-items:center;opacity:0;transform:scale(.4);transition:transform .3s var(--spring),opacity .2s;box-shadow:0 0 0 2px #1d1d20}
.sfy-p.sel .av .ck{opacity:1;transform:none}
.sfy-p small{font:400 12px var(--sys);color:var(--ink3);white-space:nowrap;max-width:72px;overflow:hidden;text-overflow:ellipsis}
.sfy-p.more .av{display:grid;place-items:center;background:rgba(255,255,255,.08)}
.sfy-seg{margin:0 16px}
.sfy-durnote{margin:8px 20px 0;font:400 13px var(--sys);color:var(--ink3);min-height:18px}
.sfy-see .cell .ic{background:rgba(255,255,255,.1)}
.sfy-lock{font:500 12px var(--sys);color:var(--ink3);display:flex;align-items:center;gap:4px}
.sfy-bubble{margin:16px 16px 0;padding:14px;border-radius:18px;background:rgba(255,255,255,.05);display:flex;gap:10px}
.sfy-bubble .ava img,.sfy-bubble .ava .ini{width:32px;height:32px;border-radius:50%;object-fit:cover;display:grid;place-items:center;font:700 13px var(--sysd);color:#fff}
.sfy-bubble small{display:block;font:500 12px var(--sys);color:var(--ink3);margin-bottom:4px}
.sfy-bubble .msg{padding:10px 12px;border-radius:4px 16px 16px 16px;background:#2a2a2e;font:400 14px/1.45 var(--sys)}
.sfy-foot{margin:12px 20px 0;font:400 12px/1.5 var(--sys);color:var(--ink3);text-align:center}
.sfy-act{padding:18px 16px 26px;display:flex;flex-direction:column;gap:10px}
.sfy-btn{gap:6px!important;padding:0 14px!important;font:600 15px var(--sys);color:var(--ink)}
.sfy-btn svg{width:19px!important;height:19px!important}
.sfy-btn.icon{padding:0!important}
.sfy-btn.on{background:rgba(48,209,88,.28)!important;color:#7CF29B;box-shadow:inset 0 0 0 .5px rgba(48,209,88,.6)}
/* live capsule behind the clock (iOS "location in use" pattern) */
.sfy-live{position:absolute;top:14px;left:27px;height:27px;width:82px;border-radius:14px;background:#0A84FF;z-index:88;border:0;padding:0;cursor:pointer;opacity:0;transform:scale(.6);pointer-events:none;transition:transform .45s var(--spring),opacity .2s;box-shadow:0 0 0 0 rgba(10,132,255,.5)}
.sfy-live::before{content:"";position:absolute;inset:-9px -6px}
.sfy-live.on{opacity:1;transform:none;pointer-events:auto;animation:sfyPulse 2.4s ease-out infinite}
.sfy-live svg{position:absolute;right:7px;top:7px;width:13px;height:13px;color:#fff}
@keyframes sfyPulse{0%{box-shadow:0 0 0 0 rgba(10,132,255,.5)}70%,100%{box-shadow:0 0 0 8px rgba(10,132,255,0)}}
.phone.reduce-motion .sfy-live.on{animation:none}
@media (prefers-reduced-motion: reduce){.sfy-live.on{animation:none}}
/* manage (sharing) */
.sfy-live-card{margin:4px 16px 0;padding:18px;border-radius:24px;background:linear-gradient(160deg,rgba(48,209,88,.16),rgba(48,209,88,.03));border:.5px solid rgba(48,209,88,.35)}
.sfy-live-card .top{display:flex;align-items:center;gap:12px}
.sfy-live-card .top img,.sfy-live-card .top .ini{width:48px;height:48px;border-radius:50%;object-fit:cover;display:grid;place-items:center;font:700 18px var(--sysd);color:#fff}
.sfy-live-card .top b{display:block;font:700 18px var(--sysd)}
.sfy-live-card .top span{font:400 13px var(--sys);color:var(--ink2)}
.sfy-dot{display:inline-block;width:8px;height:8px;border-radius:50%;background:var(--sfy-ok);margin-right:6px;vertical-align:1px;box-shadow:0 0 0 3px rgba(48,209,88,.25)}
.sfy-left{margin-top:14px;font:800 40px var(--sysd);letter-spacing:-1.5px;font-variant-numeric:tabular-nums}
.sfy-left small{font:500 14px var(--sys);letter-spacing:0;color:var(--ink2);margin-left:6px}
.sfy-chips{display:flex;gap:6px;flex-wrap:wrap;margin-top:12px}
.sfy-chips span{display:inline-flex;align-items:center;gap:5px;font:500 12px var(--sys);padding:6px 10px;border-radius:100px;background:rgba(255,255,255,.1)}
.sfy-chips svg{width:13px;height:13px}
.sfy-sos{margin:16px 16px 0;padding:14px 16px;border-radius:18px;background:rgba(255,69,58,.1);display:flex;align-items:center;gap:12px}
.sfy-sos div{flex:1;font:400 13px/1.4 var(--sys);color:var(--ink2)}
.sfy-sos b{display:block;font:600 15px var(--sys);color:#FF8A80}
.sfy-sos button{height:44px;padding:0 16px;border-radius:100px;border:0;background:#FF453A;color:#fff;font:600 15px var(--sys);cursor:pointer}
/* privacy-nearby */
.sfy-fuzz{margin:6px 16px 0;display:grid;grid-template-columns:1fr 1fr;gap:8px}
.sfy-fz{position:relative;aspect-ratio:1/1.08;border-radius:22px;overflow:hidden;background:#0d1320 url(assets/gameplay/map-9914601-dark.jpg) 46% 52%/260%;transition:filter .3s}
.sfy-fz::after{content:"";position:absolute;inset:0;background:radial-gradient(90% 80% at 50% 45%,transparent 30%,rgba(10,10,11,.6))}
.sfy-fz .cap{position:absolute;left:12px;right:12px;bottom:10px;z-index:2}
.sfy-fz .cap b{display:block;font:600 14px var(--sys)}
.sfy-fz .cap span{font:400 12px var(--sys);color:var(--ink2)}
.sfy-pin{position:absolute;left:50%;top:42%;width:16px;height:16px;margin:-8px;border-radius:50%;background:#0A84FF;border:3px solid #fff;box-shadow:0 0 0 8px rgba(10,132,255,.22),0 2px 6px rgba(0,0,0,.5);z-index:1}
.sfy-zone{position:absolute;left:58%;top:36%;width:104px;height:104px;margin:-52px;border-radius:50%;background:radial-gradient(circle,rgba(255,184,107,.38),rgba(255,184,107,.12) 62%,rgba(255,184,107,0) 72%);border:1.5px dashed rgba(255,184,107,.7);z-index:1;transition:opacity .3s,transform .4s var(--spring)}
.sfy-zone i{position:absolute;left:50%;top:50%;transform:translate(-50%,-50%);font:600 12px var(--sys);font-style:normal;color:#FFD3A1;white-space:nowrap}
.sfy-fz .ghost{position:absolute;left:50%;top:42%;width:10px;height:10px;margin:-5px;border-radius:50%;border:1.5px dashed rgba(255,255,255,.35);z-index:1}
.sfy-fz .hide{position:absolute;inset:0;z-index:3;display:none;flex-direction:column;align-items:center;justify-content:center;gap:8px;background:rgba(10,10,11,.62);backdrop-filter:blur(6px);-webkit-backdrop-filter:blur(6px);font:600 14px var(--sys);color:var(--ink2);text-align:center;padding:0 12px}
.sfy-fuzz.none .sfy-fz.them .hide{display:flex}
.sfy-fuzz.none .sfy-zone{opacity:0;transform:scale(.4)}
.sfy-scale{position:absolute;right:12px;top:12px;z-index:2;font:600 12px var(--sys);color:var(--ink2);display:flex;flex-direction:column;align-items:flex-end;gap:3px}
.sfy-scale i{display:block;width:52px;height:5px;border:1.5px solid rgba(255,255,255,.6);border-top:0}
.sfy-who .cell{min-height:56px}
.sfy-radio{width:24px;height:24px;border-radius:50%;box-shadow:inset 0 0 0 2px rgba(255,255,255,.3);flex:0 0 auto;display:grid;place-items:center;transition:box-shadow .2s}
.sfy-radio::after{content:"";width:12px;height:12px;border-radius:50%;background:#fff;transform:scale(0);transition:transform .3s var(--spring)}
.sfy-who .cell.on .sfy-radio{box-shadow:inset 0 0 0 2px #fff}
.sfy-who .cell.on .sfy-radio::after{transform:none}
.sfy-rb{display:grid;grid-template-columns:1fr 1fr;gap:8px;margin:0 16px}
.sfy-rb>div{padding:16px 14px;border-radius:20px;background:var(--elev)}
.sfy-rb .ic{width:36px;height:36px;border-radius:12px;display:grid;place-items:center;margin-bottom:10px}
.sfy-rb b{display:block;font:700 16px var(--sysd);margin-bottom:4px}
.sfy-rb p{margin:0;font:400 13px/1.45 var(--sys);color:var(--ink2)}
.sfy-rb ul{margin:8px 0 0;padding:0 0 0 16px;font:400 13px/1.5 var(--sys);color:var(--ink2)}
.sfy-intro{margin:-2px 16px 14px;font:400 16px/1.45 ui-serif,"New York","Songti SC",Georgia,serif;color:var(--ink2)}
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
  const seeRow = (k, ic, t, sub, locked) => `<div class="cell icon"><span class="ic">${I(ic, 18)}</span><div class="tx"><b>${t}</b><span>${sub}</span></div>${locked ? `<span class="sfy-lock">${I('lock', 12)}始终包含</span>` : `<button class="toggle${S.see[k] ? ' on' : ''}" data-sfy-see="${k}" aria-label="${t}" aria-pressed="${S.see[k]}"></button>`}</div>`;
  const shareForm = (noContacts) => {
    const pv = previewMsg(); const c = contact(S.pick);
    return `<div class="sfy">
      <div class="sfy-head"><span class="badge">${I('sfy-shield', 30)}</span><b>把实时路线分享给朋友</b><p>夜里走路时，让一个信任的人知道你在哪。只有对方能看到，结束后立刻停止。</p></div>
      <div class="sfy-lab">分享给</div>
      ${noContacts ? `<div class="imp-note" style="margin:0 16px">${esc('还没有可以分享的好友。加一位好友，或设置一位紧急联系人。')}</div><div style="padding:10px 16px 0"><button class="btn secondary" data-push="im-new">添加联系人</button></div>`
        : `<div class="sfy-people" role="radiogroup" aria-label="分享给">${CONTACTS.map((x) => `<button class="sfy-p${x.id === S.pick ? ' sel' : ''}" role="radio" aria-checked="${x.id === S.pick}" data-sfy-pick="${x.id}"><span class="av">${avatar(x, 54)}<span class="ck">${I('check', 13)}</span></span>${esc(x.n)}<small>${esc(x.s)}</small></button>`).join('')}<button class="sfy-p more" data-push="im-new"><span class="av">${I('plus', 22)}</span>更多<small>通讯录</small></button></div>`}
      <div class="sfy-lab">共享多久</div>
      <div class="sfy-seg">${ui.seg(DUR(), S.dur, null, 'segmented').replace('data-seg', 'data-seg data-sfy-dur')}</div>
      <div class="sfy-durnote" data-sfy-durnote>${esc(durNote(S.dur))}</div>
      <div class="sfy-lab">对方能看到</div>
      <div class="group sfy-see">${seeRow('route', 'route', '实时路线', '你走过的路和现在的位置', true)}${seeRow('battery', 'sfy-battery', '手机电量', '电量低于 15% 时也会提醒对方')}${seeRow('eta', 'clock', '预计到达时间', '按你的步速估算')}</div>
      ${noContacts ? '' : `<div class="sfy-bubble" aria-live="polite"><span class="ava">${avatar(c, 32)}</span><div style="flex:1"><small data-sfy-to>${esc(en() ? `${pv.to} will receive` : `${pv.to} 会收到`)}</small><div class="msg" data-sfy-msg>${esc(pv.text)}</div></div></div>`}
      <div class="sfy-act"><button class="btn primary" data-sfy-start${noContacts ? ' disabled' : ''}>${I('sfy-arrow', 18)}开始共享</button></div>
      <div class="sfy-foot" style="margin-top:-8px">城瘾不会把你的位置给其他任何人。共享结束后，这段路线 24 小时内从服务器删除。</div>
      ${sosHtml()}<div style="height:18px"></div></div>`;
  };
  const sosHtml = () => `<div class="sfy-sos"><div><b>遇到危险</b>请先报警，再告诉朋友。</div><button data-dialog='${esc(JSON.stringify({ title: '拨打 110？', msg: '将用电话拨打 110。通话时，你的实时路线会继续分享给已选的朋友。', ok: '拨打 110', danger: true, then: { toast: '正在呼叫 110（演示）' } }))}'>拨打 110</button></div>`;
  const remain = () => {
    const sh = S.sharing; if (!sh) return '';
    if (sh.dur === 0) return en() ? `<span style="font-size:26px">Until you arrive</span><small>${dest() === '外滩源' ? 'the Bund Origin' : esc(dest())}</small>` : `<span style="font-size:26px">到达${esc(dest())}</span><small>后自动结束</small>`;
    if (sh.dur === 2) return en() ? '<span style="font-size:26px">Until you stop</span>' : '<span style="font-size:26px">直到你关闭</span>';
    const left = Math.max(0, Math.ceil((sh.ends - Date.now()) / 60000));
    return `<span data-sfy-left>${left}</span><small>${en() ? 'min left' : '分钟后结束'}</small>`;
  };
  const manage = () => {
    const sh = S.sharing; const c = contact(sh.who);
    const chips = [['route', 'route', '实时路线'], ['battery', 'sfy-battery', '手机电量'], ['eta', 'clock', '预计到达']].filter(([k]) => k === 'route' || sh.see[k]).map(([, ic, t]) => `<span>${I(ic, 13)}${t}</span>`).join('');
    return `<div class="sfy"><div class="sfy-live-card"><div class="top">${avatar(c, 48)}<div><b><span class="sfy-dot"></span>${esc(en() ? `Sharing with ${c.n}` : `正在与${c.n}共享`)}</b><span>${esc(en() ? `${c.n} viewed your route 2 min ago` : `${c.n} 2 分钟前看过你的路线`)}</span></div></div>
        <div class="sfy-left">${remain()}</div><div class="sfy-chips">${chips}</div></div>
      <div class="sfy-act">
        <button class="btn primary" data-sfy-arrived>${I('check', 18)}我已安全到达</button>
        ${sh.dur === 1 ? '<button class="btn secondary" data-sfy-extend>延长 30 分钟</button>' : ''}
        <button class="btn danger" data-dialog='${esc(JSON.stringify({ title: '停止共享？', msg: '对方会立刻看不到你的位置，并收到一条「已停止共享」的通知。', ok: '停止共享', danger: true, then: { sfystop: '' } }))}'>停止共享</button>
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
    const to = root.querySelector('[data-sfy-to]'); const m = root.querySelector('[data-sfy-msg]'); const av = root.querySelector('.sfy-bubble .ava');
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
  const footLinks = () => `<div class="group" style="margin-top:8px">${ui.cell({ icon: 'sfy-eyeoff', title: '附近可见与位置模糊', on: { push: 'privacy-nearby' } })}${ui.cell({ icon: 'sfy-block', title: '黑名单', on: { push: 'blocked-users' } })}${ui.cell({ icon: 'sfy-flag', title: '我的举报', on: { push: 'report-list' } })}</div><div style="height:120px"></div>`;

  /* ---------------- privacy-nearby ---------------- */
  const PV = { who: 0, night: true, roamHide: false };
  const WHO = [['没有人', '默认。附近的局里不会出现你'], ['好友', '只有互相关注的好友能看到你在附近'], ['俱乐部成员', '同一个俱乐部的成员能看到你在附近']];
  P.page({
    id: 'privacy-nearby', title: '附近可见', area: '我的', route: null,
    states: ['normal', 'visible', 'signed-out'],
    render: ({ state }) => {
      if (state === 'signed-out') return ui.signedOut({ detail: '登录后管理谁能在附近看到你' });
      if (state === 'visible' && PV.who === 0) PV.who = 1;
      if (state === 'normal' && PV._st !== 'normal') PV.who = 0;
      PV._st = state;
      return `<div class="sfy">
        <div class="sfy-intro">「附近的局」能帮你找到一起走的人。是否出现在里面，由你决定，默认不出现。</div>
        <div class="sfy-fuzz${PV.who === 0 ? ' none' : ''}" data-sfy-fuzz>
          <div class="sfy-fz"><span class="sfy-pin"></span><div class="cap"><b>你的真实位置</b><span>只有你自己能看到</span></div></div>
          <div class="sfy-fz them"><span class="sfy-scale">200 m<i></i></span><span class="ghost"></span><span class="sfy-zone"><i>约 200 米</i></span><div class="cap"><b>别人看到的</b><span>一个模糊范围</span></div><div class="hide">${I('sfy-eyeoff', 24)}没有人能看到你</div></div>
        </div>
        <div class="group-foot" style="margin:10px 20px 0">别人只能看到一个约 200 米的范围，圆心还会随机偏移，看不出你在哪栋楼；位置每 15 分钟才更新一次，看不出你往哪走。</div>
        <div class="group-title">谁可以在附近看到我</div>
        <div class="group sfy-who" role="radiogroup" aria-label="谁可以在附近看到我">${WHO.map(([t, s], i) => `<div class="cell${PV.who === i ? ' on' : ''}" role="radio" aria-checked="${PV.who === i}" tabindex="0" data-sfy-who="${i}"><div class="tx"><b>${t}</b><span>${s}</span></div><span class="sfy-radio"></span></div>`).join('')}</div>
        <div class="group-title">夜间</div>
        <div class="group">
          <div class="cell"><div class="tx"><b>夜里漫游时隐藏我</b><span>每晚 21:00 – 次日 06:00 开始漫游后，附近的人看不到你</span></div><button class="toggle${PV.night ? ' on' : ''}" data-sfy-pv="night" aria-label="夜里漫游时隐藏我" aria-pressed="${PV.night}"></button></div>
          <div class="cell"><div class="tx"><b>漫游时一律隐藏</b><span>只要在漫游，任何时间都不出现在附近</span></div><button class="toggle${PV.roamHide ? ' on' : ''}" data-sfy-pv="roamHide" aria-label="漫游时一律隐藏" aria-pressed="${PV.roamHide}"></button></div>
          ${ui.cell({ icon: 'sfy-shield', title: '分享实时路线给朋友', sub: '只给你选的人看，和「附近」无关', on: { push: 'safety-share' } })}
        </div>
        <div class="group-title">举报与拉黑</div>
        <div class="sfy-rb">
          <div><span class="ic" style="background:rgba(255,255,255,.1)">${I('sfy-block', 20)}</span><b>拉黑</b><p>对方马上看不到你：</p><ul><li>不出现在对方的「附近」</li><li>看不到你的帖文和组局</li><li>不能私信你</li></ul><p style="margin-top:8px">对方不会收到通知。</p></div>
          <div><span class="ic" style="background:rgba(255,69,58,.16);color:#FF6961">${I('sfy-flag', 20)}</span><b>举报</b><p>在对方主页、消息或「附近的局」里长按即可举报。</p><ul><li>在 24 小时内处理</li><li>对方看不到是谁举报的</li><li>可以同时拉黑</li></ul><p style="margin-top:8px">紧急情况请直接拨打 110。</p></div>
        </div>
        <div class="group" style="margin-top:12px">${ui.cell({ icon: 'sfy-block', title: '黑名单', on: { push: 'blocked-users' } })}${ui.cell({ icon: 'sfy-flag', title: '我的举报', on: { push: 'report-list' } })}</div>
        <div style="height:120px"></div></div>`;
    },
    bind: (root) => {
      const fuzz = root.querySelector('[data-sfy-fuzz]');
      const pickWho = (cell) => {
        PV.who = +cell.dataset.sfyWho;
        root.querySelectorAll('[data-sfy-who]').forEach((c) => { const on = c === cell; c.classList.toggle('on', on); c.setAttribute('aria-checked', String(on)); });
        if (fuzz) fuzz.classList.toggle('none', PV.who === 0);
        vib(6); P.toast(PV.who === 0 ? (en() ? 'Nobody nearby can see you' : '附近没有人能看到你') : (en() ? `Visible to: ${['', 'Friends', 'Club members'][PV.who]} · about 200 m` : `${WHO[PV.who][0]}可以看到你 · 约 200 米范围`));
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
