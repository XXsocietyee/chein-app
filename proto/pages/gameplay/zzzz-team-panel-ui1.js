/* gameplay · 队伍面板 — ui-1 lane team-panel (design/ui1-1222 ui1-roam/index.html, phones B1 队伍面板 and B2 收到队友的话).
   The theme-world game (城市定向) already has theme choice, Dynamic Island navigation, pause, chapters, journal, vouchers,
   track recording and arrival alerts, so the app no longer draws 开始导航, its own turn-by-turn, the 广播 pill or the 更多
   tools over it. What the owner asked for on 12-19 and the game lacks moves into ONE round 队伍 button (bottom left) and
   ONE sheet: 队伍广播 (rules unchanged, zz-team-broadcast.js), 队伍位置 (the member row), 联系主办 / 联系商家, 同行者榜, and
   按住结束这一局 (3 s). Without a team the sheet has only 联系商家 (when a number exists) and the hold.
   Review states on play-session (names kept from the 12-19 lanes so the native catalog needs no change):
     normal        队伍 button over the game
     menu          B1 · the sheet with a team
     menu-free     no team (also what a signed-out or solo player sees): 联系商家 + hold to end
     broadcast     the sheet with the message field focused
     broadcast-off the director switched player broadcasts off: field greyed with the reason
     team-broadcast B2 · a teammate's message above the button for 6 s (light haptic)
     contact       the sheet + the dial confirmation
     holding       the sheet with the hold 55 % filled
     team-pos / board / board-empty / station  open their sheets (zzz-1219c-play-menu.js)
   The panel reads nothing of its own, so it has no loading / error state; the game page keeps the page states. */
(function (P) {
  'use strict';
  const GP = (P.gp = P.gp || {});
  const esc = P.esc;
  const I = P.icon;
  const L = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh);
  const PAGES = /^(play-session|orienteering|orient-world)$/;
  const HOLD_MS = 3000;
  const SHOW_MS = 6000;
  const hashState = () => (location.hash.match(/[?&]state=([\w-]+)/) || [])[1] || 'normal';
  const top = () => document.querySelector('#stack > .screen:last-child');
  const pageState = () => { const t = top(); return t && t.dataset.page === 'play-session' ? hashState() : 'normal'; };
  const sheetEl = () => document.getElementById('sheet');

  /* review data (the prototype's sample session: 三队 · 苏河, the B1 phone) */
  const TEAM = {
    name: () => L('三队 · 苏河', 'Team 3 · Suhe'),
    mates: [
      { n: () => L('阿柚', 'Ayou'), at: true },
      { n: () => L('老周', 'Lao Zhou'), at: true },
      { n: () => L('小南', 'Xiaonan'), at: true },
      { n: () => L('我', 'Me'), at: true, me: true },
      { n: () => L('陈', 'Chen'), at: false, m: 210 },
    ],
    stop: 1,
    rank: 2,
  };
  const CONTACT = {
    club: { label: () => L('联系主办', 'Contact the host'), name: () => L('外滩夜行俱乐部', 'Bund Night Walk club'), phone: '021 6321 0419' },
    merchant: { label: () => L('联系商家', 'Contact the shop'), name: () => L('一只猫咖啡', 'One Cat Café'), phone: '021 6431 2291' },
  };
  const MSG = { who: () => L('阿柚', 'Ayou'), text: () => L('我们到了，在亮灯的窗下面', 'We’re here, under the lit window') };
  const QUICK = [['等等我，马上到', 'Wait for me, almost there'], ['我们到了', 'We’re here'], ['这一题有人会吗？', 'Anyone know this one?']];

  /* icons drawn on the B1 / B2 phones */
  P.icons['tp-team'] = '<g fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"><circle cx="9" cy="8.5" r="3.5"/><path d="M2.5 19.5c.6-3.6 3.2-5.5 6.5-5.5s5.9 1.9 6.5 5.5M16 5.3a3.3 3.3 0 010 6.4M18.2 14.5c1.9.8 3 2.5 3.3 5"/></g>';
  P.icons['tp-up'] = '<path d="M12 19V5.5M6 11l6-6 6 6" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>';
  P.icons['tp-phone'] = '<path d="M6 3.5h3l1.5 4.5-2 1.5a12 12 0 006 6l1.5-2 4.5 1.5v3a2 2 0 01-2 2A15.5 15.5 0 014 5.5a2 2 0 012-2z" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/>';
  P.icons['tp-bars'] = '<path d="M5 20v-7h4v7M10 20V5h4v15M15 20v-10h4v10" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/>';

  const TP = (GP.teamPanel = { unread: 0, hold: null });
  const solo = () => pageState() === 'menu-free' || P.teamPanelSolo === true;
  const bc = () => GP.teamBc || { BC: { left: 5, text: '', to: 'team', allAt: 0 }, MAX: 50, TO: { team: { n: 5 }, all: { n: 18 } }, allLocked: () => false };
  const bcOff = () => pageState() === 'broadcast-off' || P.teamBcAllowed === false;
  // the B1 phone shows 柚 / 周 / 南 for 阿柚 / 老周 / 小南: the last character in Chinese, the first letter in English
  const initial = (s) => { const c = Array.from(s || ''); return (P.lang && P.lang() === 'en' ? c[0] : c[c.length - 1]) || ''; };

  function summary() {
    const here = TEAM.mates.filter((m) => m.at).length; const away = TEAM.mates.length - here;
    return away ? L(`${here} 人到了第 ${TEAM.stop} 站，${away} 人在路上`, `${here} at stop ${TEAM.stop}, ${away} on the way`) : L(`全队到了第 ${TEAM.stop} 站`, `Everyone is at stop ${TEAM.stop}`);
  }

  const mate = (m) => `<button type="button" class="tp-mate${m.at ? '' : ' away'}" data-tp-pos aria-label="${esc(m.n() + '，' + (m.at ? L(`已到第 ${TEAM.stop} 站`, `at stop ${TEAM.stop}`) : L(`还有 ${m.m} 米`, `${m.m} m away`)))}"><i${m.me ? ' class="me"' : ''}>${m.me ? '' : esc(initial(m.n()))}</i><span>${m.at ? esc(m.n()) : esc(L(`${m.m} 米`, `${m.m} m`))}</span></button>`;

  function field() {
    const B = bc(); const S = B.BC; const off = bcOff(); const none = S.left <= 0;
    const reason = off ? L('导演关掉了队员广播', 'The director turned player broadcasts off') : none ? L('本场的广播次数用完了', 'No broadcasts left in this session') : '';
    const dis = off || none;
    return `<div class="tp-bc${dis ? ' off' : ''}" data-tp-bc>
      <input type="text" maxlength="${B.MAX}" data-tp-text data-no-dirty${dis ? ' disabled' : ''} value="${esc(dis ? '' : S.text)}" placeholder="${esc(reason || L('对全队说一句…', 'Say something to the team…'))}" aria-label="${esc(L('队伍广播', 'Team broadcast'))}">
      <span class="tp-count" data-tp-count${S.text && !dis ? '' : ' hidden'}>${S.text.length}/${B.MAX}</span>
      <button type="button" class="tp-send" data-tp-send${dis || !S.text.trim() ? ' disabled aria-disabled="true"' : ''} aria-label="${esc(L('发送给我的队伍，按住可选本场全部', 'Send to my team; hold to choose the whole session'))}">${I('tp-up', 20)}</button></div>
      ${dis ? '' : `<div class="tp-qk">${QUICK.map((q) => `<button type="button" data-tp-q="${esc(L(q[0], q[1]))}">${esc(L(q[0], q[1]))}</button>`).join('')}</div>`}`;
  }

  function contactRow() {
    const c = solo() ? CONTACT.merchant : CONTACT.club;
    if (!c.phone) return '';
    return `<button type="button" class="r" data-tp-call="${solo() ? 'merchant' : 'club'}">${I('tp-phone', 20)}<span>${esc(c.label())}</span><em></em><u aria-hidden="true">›</u></button>`;
  }

  function panel() {
    const team = !solo();
    const head = team ? `<div class="tp-h"><button type="button" class="tp-x" data-close aria-label="${esc(L('关闭', 'Close'))}">${I('xmark', 16)}</button><div><b>${esc(TEAM.name())}</b><small>${esc(summary())}</small></div><i class="tp-sp"></i></div>`
      : `<div class="tp-h"><button type="button" class="tp-x" data-close aria-label="${esc(L('关闭', 'Close'))}">${I('xmark', 16)}</button><div><b>${esc(L('城市定向', 'City Orienteering'))}</b></div><i class="tp-sp"></i></div>`;
    const rows = team ? `${contactRow()}<button type="button" class="r" data-tp-board>${I('tp-bars', 20)}<span>${esc(L('同行者榜', 'Leaderboard'))}</span><em>${esc(L(`第 ${TEAM.rank} 名`, `No. ${TEAM.rank}`))}</em><u aria-hidden="true">›</u></button>` : contactRow();
    const holdPct = pageState() === 'holding' ? ' style="--tp-fill:55%"' : '';
    return `<div class="tp" data-tp>${head}
      ${team ? `<div class="tp-row" role="group" aria-label="${esc(L('队伍位置', 'Team positions'))}">${TEAM.mates.map(mate).join('')}</div>${field()}` : ''}
      ${rows ? `<div class="tp-gl">${rows}</div>` : ''}
      <button type="button" class="tp-hold${holdPct ? ' mid' : ''}" data-tp-hold${holdPct} aria-label="${esc(L('按住 3 秒结束这一局', 'Hold for 3 seconds to end this run'))}"><i aria-hidden="true"></i><span>${esc(L('按住结束这一局', 'Hold to end this run'))}</span></button>
      <div style="height:18px"></div></div>`;
  }
  P.sheets = P.sheets || {};
  P.sheets.teamPanel = () => ({ medium: true, html: panel() });

  /* B2: a received message, 6 s above the button, tap opens the sheet */
  function showMessage(wrap) {
    const old = wrap.querySelector('.tp-msg'); if (old) old.remove();
    TP.unread = 1; paintBadge(wrap);
    wrap.insertAdjacentHTML('beforeend', `<button type="button" class="tp-msg" data-tp-open role="status" aria-label="${esc(MSG.who() + '：' + MSG.text())}"><i>${esc(initial(MSG.who()))}</i><div><b>${esc(MSG.who())}</b><span>${esc(MSG.text())}</span></div></button>`);
    P.haptic && P.haptic('light');
    const el = wrap.querySelector('.tp-msg');
    clearTimeout(TP.msgT);
    TP.msgT = setTimeout(() => { if (el.isConnected) { el.classList.add('out'); setTimeout(() => el.remove(), GP.reduced && GP.reduced() ? 0 : 260); } }, SHOW_MS);
  }
  function paintBadge(wrap) {
    const b = wrap.querySelector('.tp-btn'); if (!b) return;
    const em = b.querySelector('em');
    if (TP.unread > 0) { if (em) em.textContent = String(TP.unread); else b.insertAdjacentHTML('beforeend', `<em>${TP.unread}</em>`); b.setAttribute('aria-label', L(`队伍，${TP.unread} 条新消息`, `Team, ${TP.unread} new message`)); }
    else { if (em) em.remove(); b.setAttribute('aria-label', L('队伍', 'Team')); }
  }
  function openPanel() {
    TP.unread = 0;
    const t = top(); const wrap = t && t.querySelector('.gm-wrap'); if (wrap) { paintBadge(wrap); const m = wrap.querySelector('.tp-msg'); if (m) m.remove(); }
    P.haptic && P.haptic('selection');
    P.openSheet('teamPanel');
    if (pageState() === 'broadcast') setTimeout(() => { const i = sheetEl().querySelector('[data-tp-text]'); if (i && !i.disabled) i.focus(); }, 320);
  }

  function decorate() {
    const t = top();
    if (!t || !PAGES.test(t.dataset.page || '')) return;
    const wrap = t.querySelector('.gm-wrap'); if (!wrap) return;
    const st = pageState();
    if (!wrap.querySelector('.tp-btn')) {
      wrap.insertAdjacentHTML('beforeend', `<button type="button" class="tp-btn" data-tp-open aria-label="${esc(L('队伍', 'Team'))}">${I('tp-team', 22)}</button>`);
      paintBadge(wrap);
    }
    if (wrap.dataset.tpState === st) return;
    wrap.dataset.tpState = st;
    if (st === 'team-broadcast') setTimeout(() => { if (wrap.isConnected) showMessage(wrap); }, 300);
    if (/^(menu|menu-free|broadcast|broadcast-off|contact|holding)$/.test(st)) setTimeout(() => {
      if (!t.isConnected || sheetEl().classList.contains('on')) return;
      openPanel();
      if (st === 'contact') setTimeout(() => call('club'), 350);
    }, 300);
  }
  const stackEl = document.getElementById('stack');
  if (stackEl) new MutationObserver(() => setTimeout(decorate, 40)).observe(stackEl, { childList: true });
  window.addEventListener('hashchange', () => setTimeout(decorate, 70));

  /* 联系主办 / 联系商家: dial only, the number is not shown (mini-program /api/play/contact) */
  function call(kind) {
    const c = CONTACT[kind] || CONTACT.club;
    P.openDialog({ title: c.label(), msg: L(`拨打「${c.name()}」的电话？拨号不代表已接听或救援已受理；不上传你的位置。`, `Call ${c.name()}? Dialling does not mean the call was answered or that help is on the way. Your location is not uploaded.`), ok: L('拨打', 'Call'), then: { toast: L('正在呼叫…', 'Calling…') } });
  }

  /* 队伍广播: same rules as zz-team-broadcast.js (50 characters, 5 per player and session, 本场全部 once per 10 min) */
  function send(to) {
    const B = bc(); const S = B.BC; const text = S.text.trim();
    if (!text || S.left <= 0 || bcOff()) return;
    if (to === 'all' && B.allLocked()) { P.toast(L('10 分钟后可再发给本场', 'Session again in 10 min')); return; }
    S.left = Math.max(0, S.left - 1); if (to === 'all') S.allAt = Date.now();
    const n = (B.TO[to] || B.TO.team).n;
    S.text = '';
    P.haptic && P.haptic('success');
    P.toast(L(`已发出 · ${n} 人`, `Sent · ${n} people`));
    repaint();
  }
  function chooseTarget() {
    const B = bc(); const lock = B.allLocked();
    P.openActionSheet({ title: L('发给', 'Send to'), items: [
      { t: L(`我的队伍 · ${B.TO.team.n} 人`, `My team · ${B.TO.team.n} people`), 'tp-to': 'team' },
      lock ? { t: L('本场全部 · 10 分钟后可再发', 'Whole session · again in 10 min'), toast: L('10 分钟后可再发给本场', 'Session again in 10 min') } : { t: L(`本场全部 · ${B.TO.all.n} 人`, `Whole session · ${B.TO.all.n} people`), 'tp-to': 'all' },
    ] });
  }
  function repaint() {
    const sh = sheetEl(); const box = sh && sh.querySelector('[data-tp]'); if (!box) return;
    const tmp = document.createElement('div'); tmp.innerHTML = panel(); box.replaceWith(tmp.firstElementChild);
  }
  const sync = () => {
    const sh = sheetEl(); if (!sh) return; const B = bc();
    const b = sh.querySelector('[data-tp-send]'); const c = sh.querySelector('[data-tp-count]');
    const ok = !!B.BC.text.trim(); if (b) { b.disabled = !ok; b.setAttribute('aria-disabled', String(!ok)); }
    if (c) { c.hidden = !B.BC.text; c.textContent = `${B.BC.text.length}/${B.MAX}`; }
  };

  document.addEventListener('click', (e) => {
    const to = e.target.closest && e.target.closest('[data-tp-to]');
    if (to) { e.stopPropagation(); P.closeOverlays(); setTimeout(() => { send(to.dataset.tpTo); }, 0); return; }
    const en = e.target.closest && e.target.closest('[data-tp-end]');
    if (en) { e.stopPropagation(); endRun(); return; }
    const o = e.target.closest && e.target.closest('[data-tp-open]');
    if (o) { e.preventDefault(); openPanel(); return; }
    const sh = sheetEl(); if (!sh || !sh.contains(e.target)) return;
    if (e.target.closest('[data-tp-pos]')) { P.closeOverlays(); setTimeout(() => P.openSheet('teamPos'), 320); return; }
    if (e.target.closest('[data-tp-board]')) { P.closeOverlays(); setTimeout(() => P.openSheet('board'), 320); return; }
    const c = e.target.closest('[data-tp-call]'); if (c) { call(c.dataset.tpCall); return; }
    const q = e.target.closest('[data-tp-q]');
    if (q) { const B = bc(); B.BC.text = q.dataset.tpQ.slice(0, B.MAX); const i = sh.querySelector('[data-tp-text]'); if (i) i.value = B.BC.text; sync(); P.haptic && P.haptic('selection'); return; }
    const s = e.target.closest('[data-tp-send]');
    if (s && !s.disabled) { if (TP.longSent) { TP.longSent = false; return; } send('team'); }
  });
  document.addEventListener('input', (e) => {
    const i = e.target.closest && e.target.closest('[data-tp-text]'); if (!i) return;
    const B = bc(); B.BC.text = i.value.slice(0, B.MAX); sync();
  });
  document.addEventListener('keydown', (e) => {
    const i = e.target.closest && e.target.closest('[data-tp-text]');
    if (i && e.key === 'Enter') { e.preventDefault(); send('team'); return; }
    const h = e.target.closest && e.target.closest('[data-tp-hold]');
    if (h && (e.key === 'Enter' || e.key === ' ')) { e.preventDefault(); confirmEnd(); }
  });

  /* long press on send → choose 本场全部; hold-to-end fills white over 3 s, letting go cancels */
  document.addEventListener('pointerdown', (e) => {
    const s = e.target.closest && e.target.closest('[data-tp-send]');
    if (s && !s.disabled) { clearTimeout(TP.longT); TP.longT = setTimeout(() => { TP.longSent = true; P.haptic && P.haptic('medium'); chooseTarget(); }, 500); return; }
    const h = e.target.closest && e.target.closest('[data-tp-hold]'); if (!h) return;
    e.preventDefault();
    cancelHold();
    const reduce = GP.reduced && GP.reduced();
    h.classList.remove('mid'); h.style.removeProperty('--tp-fill');
    h.classList.toggle('rm', !!reduce);
    h.classList.add('on');
    P.haptic && P.haptic('light');
    TP.hold = { el: h, t: setTimeout(endRun, HOLD_MS) };
  });
  const cancelHold = () => { if (!TP.hold) return; clearTimeout(TP.hold.t); TP.hold.el.classList.remove('on'); TP.hold = null; };
  ['pointerup', 'pointercancel', 'pointerleave'].forEach((k) => document.addEventListener(k, (e) => {
    clearTimeout(TP.longT);
    if (TP.hold && (k !== 'pointerleave' || e.target === TP.hold.el)) cancelHold();
  }, true));
  function endRun() {
    TP.hold = null;
    P.haptic && P.haptic('heavy');
    P.closeOverlays(); P.toast(L('已结束这一局', 'Run ended'));
    if (P.play && P.play.finish && P.play.active) P.play.finish();
    // play-recap is retired (ui-1 run-report): the run's report is journey-report
    setTimeout(() => P.nav.push('journey-report', {}), 350);
  }
  // keyboard / switch / VoiceOver users: activating the hold asks once instead of holding
  function confirmEnd() {
    P.openDialog({ title: L('结束这一局？', 'End this run?'), msg: L('进度会保存在这一站。', 'Progress is kept at this stop.'), ok: L('结束', 'End'), danger: true, then: { 'tp-end': '1' } });
  }

  const st = document.createElement('style');
  st.textContent = `
.tp-btn{position:absolute;left:14px;bottom:26px;z-index:7;width:48px;height:48px;border-radius:50%;border:0;background:#1C1C1E;color:#fff;display:grid;place-items:center;cursor:pointer;transition:transform .2s var(--spring)}
.tp-btn:active{transform:scale(.94)}
.tp-btn em{position:absolute;right:-2px;top:-3px;min-width:19px;height:19px;padding:0 4px;box-sizing:border-box;border-radius:10px;background:#fff;color:#000;font:700 11.5px/15px var(--sys);font-style:normal;display:flex;align-items:center;justify-content:center;border:2px solid #000}
.tp-msg{position:absolute;left:12px;right:12px;bottom:92px;z-index:7;display:flex;gap:11px;align-items:center;padding:11px 14px 11px 11px;border:0;border-radius:22px;background:#1C1C1E;color:#fff;text-align:left;font:inherit;cursor:pointer;box-shadow:0 12px 34px rgba(0,0,0,.5);animation:tpIn .32s var(--spring) both}
.tp-msg.out{animation:tpOut .26s ease-in both}
.tp-msg i{flex:0 0 auto;width:40px;height:40px;border-radius:50%;background:#3A3A3C;display:grid;place-items:center;font:600 16px var(--sys);font-style:normal}
.tp-msg b{display:block;font:600 14px var(--sys)}.tp-msg span{display:block;font-size:13.5px;line-height:1.35;color:#D1D1D6}
@keyframes tpIn{from{opacity:0;transform:translateY(14px)}}@keyframes tpOut{to{opacity:0;transform:translateY(10px)}}
@media (prefers-reduced-motion:reduce){.tp-msg,.tp-msg.out{animation:none}}
.sheet:has([data-tp]){background:#161618}
.tp{padding:2px 0 0;color:#fff}
.tp-h{display:flex;justify-content:space-between;align-items:flex-start;gap:12px;padding:10px 16px 0}
.tp-h b{display:block;font:700 21px/1.25 var(--sys);letter-spacing:-.01em}.tp-h small{display:block;font-size:12.5px;color:#98989D;margin-top:1px}
.tp-h>div{flex:1;min-width:0;text-align:center}.tp-sp{flex:0 0 34px}
.tp-x{flex:0 0 auto;width:44px;height:44px;margin:-5px 0 0 -5px;border:0;border-radius:50%;background:transparent;color:#fff;display:grid;place-items:center;cursor:pointer;position:relative}
.tp-x::before{content:"";position:absolute;inset:5px;border-radius:50%;background:#2C2C2E}.tp-x svg{position:relative}
.tp-row{display:flex;justify-content:space-between;gap:4px;padding:14px 18px 0}
.tp-mate{display:flex;flex-direction:column;align-items:center;min-width:44px;padding:0;border:0;background:none;color:#fff;font:400 11.5px var(--sys);text-align:center;cursor:pointer}
.tp-mate i{width:48px;height:48px;border-radius:50%;background:#3A3A3C;display:grid;place-items:center;font:600 18px var(--sys);font-style:normal;margin-bottom:5px;box-shadow:0 0 0 2px #161618,0 0 0 4px #fff}
.tp-mate i.me{background:url(assets/avatar.jpg) center/cover #3A3A3C}
.tp-mate.away{color:#98989D}.tp-mate.away i{color:#98989D;box-shadow:0 0 0 2px #161618,0 0 0 4px #48484A}
.tp-bc{margin:16px 16px 0;min-height:46px;border-radius:23px;background:#2C2C2E;display:flex;align-items:center;gap:6px;padding:0 5px 0 16px}
.tp-bc input{flex:1;min-width:0;height:44px;border:0;background:none;color:#fff;font:400 14.5px var(--sys);outline:none}
.tp-bc input::placeholder{color:#98989D}
.tp-bc.off{opacity:.55}
.tp-count{font-size:12px;color:#98989D;font-variant-numeric:tabular-nums}
.tp-send{flex:0 0 auto;width:36px;height:36px;border:0;border-radius:50%;background:#fff;color:#000;display:grid;place-items:center;cursor:pointer;position:relative;touch-action:none;-webkit-user-select:none;user-select:none}
.tp-send::after{content:"";position:absolute;inset:-4px}
.tp-send:disabled{background:#48484A;color:#98989D;cursor:default}
.tp-qk{display:flex;gap:7px;padding:9px 16px 0;overflow-x:auto;scrollbar-width:none}.tp-qk::-webkit-scrollbar{display:none}
.tp-qk button{flex:0 0 auto;min-height:30px;border:0;border-radius:99px;background:#232326;color:#fff;font:400 12.5px var(--sys);padding:6px 12px;cursor:pointer;position:relative}
.tp-qk button::after{content:"";position:absolute;inset:-7px 0}
.tp-gl{margin:12px 16px 0;background:#232326;border-radius:16px;overflow:hidden}
.tp-gl .r{display:flex;align-items:center;gap:11px;width:100%;min-height:48px;padding:12px 14px;border:0;border-top:1px solid #2C2C2E;background:none;color:#fff;font:400 15px var(--sys);text-align:left;cursor:pointer}
.tp-gl .r:first-child{border-top:0}
.tp-gl .r em{margin-left:auto;font-style:normal;color:#98989D;font-variant-numeric:tabular-nums}
.tp-gl .r u{text-decoration:none;color:#636366;margin-left:-4px}
.tp-hold{display:flex;align-items:center;justify-content:center;width:calc(100% - 32px);margin:12px 16px 0;min-height:50px;border:0;border-radius:25px;background:#232326;position:relative;overflow:hidden;font:600 15.5px var(--sys);color:#fff;cursor:pointer;-webkit-user-select:none;user-select:none;touch-action:none}
.tp-hold i{position:absolute;inset:0;background:#fff;clip-path:inset(0 100% 0 0);transition:clip-path .25s ease-out}
.tp-hold span{position:relative;color:#fff;mix-blend-mode:difference}
.tp-hold.on i{clip-path:inset(0 0 0 0);transition:clip-path 3s linear}
.tp-hold.on.rm i{transition:none}
.tp-hold.mid i{clip-path:inset(0 calc(100% - var(--tp-fill)) 0 0);transition:none}
`;
  document.head.appendChild(st);
})(window.Proto);
