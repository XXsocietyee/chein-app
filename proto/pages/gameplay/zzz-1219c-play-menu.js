/* gameplay · in-play menu, v4 align (owner 12-19, scheduled task proto-v4-align, section owner-1219c).
   The owner's v4 prototypes (2026-10-27) list the play menu as: 扫码到达, 暂停这一局, 长按结束这一局, 队伍位置 3/4, 自动记录足迹,
   到点提醒, 入场码, 旅程手记, 同行者榜, 联系主办 / 联系商家; and a station card with the story text and 「去<下一站> ›」.
   Mini-program basis (read-only, chengyinhub-xcx pages/play/index.wxml tools sheet + utils/play-hud-overlays.js):
   - 联系主办 / 联系商家 is the FIRST row; label from /api/play/contact kind (MERCHANT → 联系商家, else 联系主办); only dial —
     the number is not shown; no number → no row; tap → cyModal 「拨打「<name>」的电话？」 拨打 / 取消 → wx.makePhoneCall.
     Grey note from pages/activity/components/event-attendance: 「拨号不代表已接听或救援已受理；不上传你的位置。」
   - 暂停这一局 / 继续这一局: tap = pause / resume; hold 3 s = end (180 ms before counts as a tap; no extra confirm — the hold
     is the confirmation); while holding the sub reads 「还有 n 站未完成 · 松开取消」.
   - 队伍位置 n/m (lead.arrived / lead.total), not shown in free explore without a leader.
   - 同路的人 → 同行者榜 sheet (score = completed stops, ties: who finished first; empty 「这一场还没人上榜，你走一关就是第一名」).
   The prototype's play screen is the owner's embedded game (core/zz-games.js), so — like round 2's 广播 pill — a glass
   「更多」 pill drawn over the game opens the tools sheet. Review states: menu, menu-free, contact, team-pos, board,
   board-empty, holding, station. */
(function (P) {
  'use strict';
  const GP = (P.gp = P.gp || {});
  const esc = P.esc;
  const I = P.icon;
  const L = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh);
  const S = () => GP.S || {};
  const th = () => GP.theme();
  const stops = () => GP.stops(th());
  const hashState = () => (location.hash.match(/[?&]state=([\w-]+)/) || [])[1] || 'normal';

  /* contact: club topics → the club (主办); free explore → the station merchant (商家) */
  const CONTACT = {
    club: { label: () => L('联系主办', 'Contact the host'), name: () => L('外滩夜行俱乐部', 'Bund Night Walk club'), phone: '021 6321 0419' },
    merchant: { label: () => L('联系商家', 'Contact the shop'), name: () => L('一只猫咖啡', 'One Cat Café'), phone: '021 6431 2291' },
  };
  const isFree = (ctx) => /^(menu-free)$/.test((ctx && ctx.state) || hashState());
  const PM = (GP.pm = { L, isFree, run: true });

  PM.contactGroup = (ctx) => {
    const c = isFree(ctx) ? CONTACT.merchant : CONTACT.club;
    return `<div class="group"><button type="button" class="cell icon pm-call" data-pm-call="${isFree(ctx) ? 'merchant' : 'club'}"><span class="ic" style="background:#12B886">${I('phone', 18)}</span><div class="tx"><b>${esc(c.label())}</b><span>${esc(c.name())}</span></div>${I('chev', 14).replace('<svg', '<svg class="chev"')}</button></div><div class="group-foot">${esc(L('拨号不代表已接听或救援已受理；不上传你的位置。', 'Dialling does not mean the call was answered or that help is on the way. Your location is not uploaded.'))}</div><div style="height:12px"></div>`;
  };
  PM.call = (kind) => {
    const c = CONTACT[kind] || CONTACT.club;
    P.openDialog({ title: c.label(), msg: L(`拨打「${c.name()}」的电话？`, `Call ${c.name()}?`), ok: L('拨打', 'Call'), then: { asheet: { title: c.name(), items: [{ t: L(`呼叫 ${c.phone}`, `Call ${c.phone}`), toast: L('正在呼叫…', 'Calling…') }] } } });
  };

  const left = () => stops().filter((s) => !S().done[s.id]).length;
  const holdSub = (holding) => holding ? (left() > 0 ? L(`还有 ${left()} 站未完成 · 松开取消`, `${left()} stops not done · let go to cancel`) : L('松开取消', 'Let go to cancel'))
    : (PM.run ? L('计时停下，进度保留 · 长按 3 秒结束这一局', 'Stops the clock, keeps progress · hold 3 s to end') : L('计时从暂停处接着走 · 长按 3 秒结束这一局', 'The clock picks up where it stopped · hold 3 s to end'));
  PM.holdRow = (holding) => `<button type="button" class="cell icon pm-hold${holding ? ' holding' : ''}" data-pm-hold aria-label="${esc(PM.run ? L('暂停这一局，长按结束本次', 'Pause this run, hold to end it') : L('继续这一局，长按结束本次', 'Resume this run, hold to end it'))}"><i class="pm-holdbar" aria-hidden="true"></i><span class="ic" style="background:#FF9F0A">${I(PM.run ? 'clock' : 'play', 18)}</span><div class="tx"><b>${esc(PM.run ? L('暂停这一局', 'Pause this run') : L('继续这一局', 'Resume this run'))}</b><span data-pm-holdsub>${esc(holdSub(holding))}</span></div>${I('chev', 14).replace('<svg', '<svg class="chev"')}</button>`;

  /* 队伍位置 — my team on the baked dark map (same approach as club-live-board) */
  const TEAM = [
    { n: () => L('阿柚', 'Ayou'), tag: () => L('队长', 'Leader'), st: 'at', at: 4, t: '14:32', x: 46, y: 41, c: '#30D158' },
    { n: () => L('我', 'Me'), tag: () => L('我', 'Me'), st: 'at', at: 4, t: '14:34', x: 47, y: 43, c: '#0A84FF', me: true },
    { n: () => L('小满', 'Xiaoman'), tag: () => L('队员', 'Member'), st: 'at', at: 4, t: '14:35', x: 45, y: 40, c: '#30D158' },
    { n: () => L('林野', 'Lin Ye'), tag: () => L('队员', 'Member'), st: 'go', at: 4, mins: 3, x: 56, y: 36, c: '#FF9F0A' },
  ];
  const arrived = () => TEAM.filter((m) => m.st === 'at').length;
  PM.teamRow = () => ({ icon: 'people', tint: '#5E5CE6', title: L('队伍位置', 'Team positions'), sub: L('三队 · 苏河 · 第 4 站', 'Team 3 · Suhe · stop 4'), value: `${arrived()}/${TEAM.length}`, on: { sheet: 'teamPos' } });
  const teamPos = () => {
    const pins = GP.routePins.slice(0, 7).map((p, i) => Object.assign({ label: i + 1 }, p));
    const marks = TEAM.filter((m) => !m.me).map((m) => `<g transform="translate(${m.x * 4} ${m.y * 4})"><circle r="9" fill="${m.c}" stroke="#fff" stroke-width="2.5"/><text y="4" text-anchor="middle" font-size="10" font-weight="700" fill="#fff">${esc(m.n().slice(0, 1))}</text></g>`).join('');
    const me = TEAM.find((m) => m.me);
    const map = GP.map({ img: 'assets/gameplay/map-9914601-dark.jpg', pins, done: 2, streets: false, ps: 0.62, extra: marks, me: { x: me.x, y: me.y }, label: L('队伍位置地图', 'Map of team positions') });
    const row = (m) => `<div class="cell"><span class="pm-dot" style="background:${m.c}">${esc(m.n().slice(0, 1))}</span><div class="tx"><b>${esc(m.n())} <i class="pm-tag">${esc(m.tag())}</i></b><span>${m.st === 'at' ? L(`已到第 ${m.at} 站 · ${m.t}`, `At stop ${m.at} · ${m.t}`) : L(`去往第 ${m.at} 站 · 约 ${m.mins} 分钟`, `Heading to stop ${m.at} · about ${m.mins} min`)}</span></div><span class="val">${m.st === 'at' ? L('已到', 'Here') : L('在路上', 'On the way')}</span></div>`;
    return { tall: true, title: L('队伍位置', 'Team positions'), sub: L(`三队 · 苏河 · ${arrived()}/${TEAM.length} 人已到第 4 站`, `Team 3 · Suhe · ${arrived()}/${TEAM.length} at stop 4`),
      html: `<div class="pm-pos"><div class="pm-map">${map}<span class="pm-live">${L('实时 · 每 15 秒更新', 'Live · every 15 s')}</span></div>
      <div class="group-title">${L('我的队伍', 'My team')} · ${arrived()}/${TEAM.length}</div><div class="group">${TEAM.map(row).join('')}</div>
      <div class="group-foot">${esc(L('位置只在本场进行中给队友、队长和导演看，只显示出发前同意共享位置的人；本场结束后不再显示。', 'Positions are shown only while this session runs, only to your team, the leader and the director, and only for people who agreed before starting. Nothing is shown after the session ends.'))}</div>
      <div class="pad"><button type="button" class="btn secondary" data-close>${L('完成', 'Done')}</button></div><div style="height:16px"></div></div>` };
  };

  /* 同行者榜 (mini-program board sheet) */
  const BOARD = [['林野', 'Lin Ye', 6, '0:38'], ['阿青', 'A Qing', 5, '0:35'], ['小满', 'Xiaoman', 5, '0:41'], ['阿柚', 'Ayou', 4, '0:29']];
  const board = (ctx) => {
    const empty = ((ctx && ctx.state) || hashState()) === 'board-empty';
    const rows = empty ? `<p class="pm-empty">${L('这一场还没人上榜，你走一关就是第一名', 'Nobody is on the board yet. Finish one stop to be first.')}</p>`
      : BOARD.map(([zh, en, n, t], i) => `<div class="cell pm-brow${i === 0 ? ' first' : ''}"><span class="pm-rank">${i + 1}</span><div class="tx"><b>${esc(L(zh, en))}</b><span>${L(`${n} 关`, `${n} stops`)} · ${t}</span></div>${i === 0 ? `<span class="pm-crown">${I('star', 16)}</span>` : ''}<button type="button" class="btn secondary small" data-push="im-chat" data-params='${esc(JSON.stringify({ id: zh }))}'>${L('打个招呼', 'Say hi')}</button></div>`).join('');
    return { medium: true, html: `<h4>${L('同行者榜', 'Leaderboard')}</h4><div class="pm-board"><div class="group">${rows}</div>
      <div class="group pm-me"><div class="cell"><span class="pm-rank">${empty ? '—' : 2}</span><div class="tx"><b>${L('我', 'Me')}</b><span>${L(`${empty ? 0 : 5} 关`, `${empty ? 0 : 5} stops`)}${empty ? '' : ' · 0:42'}</span></div></div></div>
      <div class="group-foot">${esc(L('按完成的关数排，同分先完成的人靠前。', 'Ranked by stops completed; on a tie, whoever finished first ranks higher.'))}</div><div style="height:20px"></div></div>` };
  };

  /* station card: story + 去<next> › */
  const station = () => {
    const all = stops();
    const id = PM.station || (all.find((s) => S().done[s.id]) || all[0]).id;
    const i = all.findIndex((s) => s.id === id); const s = all[i] || all[0]; const nx = all[i + 1];
    const res = (S().results || {})[s.id];
    return { medium: true, html: `<h4 style="text-align:left;padding:0 20px">${L(`第 ${s.num} 站 · 已完成`, `Stop ${s.num} · done`)}</h4><div class="pad pm-station"><div class="gameplay-h2">${esc(s.name)}</div><div class="gameplay-sub">${esc(s.addr || '')}</div>
      <p class="gameplay-p" style="font-size:15px;margin-top:10px">${esc(s.story || '')}</p>${res ? `<div class="gameplay-sub">✓ ${esc(res)}</div>` : ''}
      ${nx ? `<button type="button" class="pm-next" data-pm-next="${esc(nx.id)}">${esc(L(`去${nx.name}`, `Go to ${nx.name}`))} ›</button>` : `<button type="button" class="pm-next" data-push="play-recap">${esc(L('去看本局结果', 'See this run’s result'))} ›</button>`}
      <div style="height:20px"></div></div>` };
  };

  const ps = P.pages['play-session'];
  if (ps) {
    ps.sheets = Object.assign(ps.sheets || {}, { teamPos, board, station });
    const EXTRA = ['menu', 'menu-free', 'contact', 'team-pos', 'board', 'board-empty', 'holding', 'station'];
    // wrap whatever getter the 队伍广播 file installed, so both lists of extra states survive zz-games' reset at start
    const desc = Object.getOwnPropertyDescriptor(ps, 'states') || {};
    let base = desc.get ? null : ps.states;
    const getBase = desc.get ? () => desc.get.call(ps) : () => base;
    Object.defineProperty(ps, 'states', { configurable: true, enumerable: true, get: () => (getBase() || ['normal']).filter((x) => EXTRA.indexOf(x) < 0).concat(EXTRA), set: (v) => { if (desc.set) desc.set.call(ps, v); else base = v; } });
  }
  GP.on && GP.on('station', (el) => { PM.station = el.dataset.id; P.openSheet('station'); });

  /* glass 「更多」 pill over the embedded game */
  const sheetEl = () => document.getElementById('sheet');
  function decorate() {
    const top = document.querySelector('#stack > .screen:last-child');
    if (!top || !/^(play-session|orient-world)$/.test(top.dataset.page || '')) return;
    if (top.dataset.page === 'orient-world') { const ow = P.pages['orient-world']; if (ow && ps && !ow._pm) { ow.sheets = Object.assign({}, ps.sheets, ow.sheets || {}); ow._pm = 1; } }
    const wrap = top.querySelector('.gm-wrap'); if (!wrap || wrap.querySelector('.pm-fab')) return;
    const st = top.dataset.page === 'play-session' ? hashState() : 'normal';
    if (/^nav/.test(st)) return;
    wrap.insertAdjacentHTML('beforeend', `<button type="button" class="glass-btn pm-fab" data-sheet="tools" aria-label="${esc(L('更多 · 游玩工具', 'More · play tools'))}">${I('ellipsis', 18)}<span>${L('更多', 'More')}</span></button>`);
    const open = { menu: 'tools', 'menu-free': 'tools', contact: 'tools', holding: 'tools', 'team-pos': 'teamPos', board: 'board', 'board-empty': 'board', station: 'station' }[st];
    if (open) setTimeout(() => {
      if (!top.isConnected || sheetEl().classList.contains('on')) return;
      P.openSheet(open);
      if (st === 'contact') setTimeout(() => PM.call('club'), 350);
      if (st === 'holding') { const r = sheetEl().querySelector('[data-pm-hold]'); if (r) { r.outerHTML = PM.holdRow(true); const b = sheetEl().querySelector('[data-pm-hold] .pm-holdbar'); if (b) b.style.cssText = 'transition:none;transform:scaleX(.55)'; } }
    }, 300);
  }
  const stackEl = document.getElementById('stack');
  if (stackEl) new MutationObserver(() => setTimeout(decorate, 30)).observe(stackEl, { childList: true });
  window.addEventListener('hashchange', () => setTimeout(decorate, 60));

  /* hold-to-end: < 180 ms = tap (pause / resume); hold 3 s = end the run (no extra confirm, as in the mini-program) */
  const HOLD_MS = 3000;
  let hold = null;
  const repaintHold = (holding) => { const r = sheetEl() && sheetEl().querySelector('[data-pm-hold]'); if (r) r.outerHTML = PM.holdRow(holding); };
  const cancel = () => { if (!hold) return; clearTimeout(hold.delay); clearTimeout(hold.timer); const was = hold.started; hold = null; if (was) repaintHold(false); return was; };
  document.addEventListener('pointerdown', (e) => {
    const r = e.target.closest && e.target.closest('[data-pm-hold]'); if (!r) return;
    cancel();
    hold = { started: false, fired: false };
    hold.delay = setTimeout(() => {
      if (!hold) return; hold.started = true; repaintHold(true);
      const bar = sheetEl().querySelector('[data-pm-hold] .pm-holdbar');
      if (bar) { const ms = GP.reduced && GP.reduced() ? 0 : HOLD_MS; bar.style.transition = `transform ${ms}ms linear`; requestAnimationFrame(() => { bar.style.transform = 'scaleX(1)'; }); }
      hold.timer = setTimeout(() => {
        hold.fired = true; P.haptic && P.haptic('heavy');
        P.closeOverlays(); P.toast(L('已结束这一局', 'Run ended'));
        hold = null; setTimeout(() => P.nav.push('play-recap', {}, 'orient'), 350);
      }, HOLD_MS);
    }, 180);
  });
  ['pointerup', 'pointercancel', 'pointerleave'].forEach((t) => document.addEventListener(t, (e) => {
    if (!hold || !(e.target.closest && e.target.closest('[data-pm-hold]'))) return;
    const started = hold.started; const fired = hold.fired; cancel();
    if (t === 'pointerup' && !started && !fired) { PM.run = !PM.run; if (GP.S) GP.S.run = PM.run; repaintHold(false); P.toast(PM.run ? L('已继续', 'Resumed') : L('已暂停 · 计时停下', 'Paused · clock stopped')); }
  }, true));
  document.addEventListener('keydown', (e) => {
    const r = e.target.closest && e.target.closest('[data-pm-hold]'); if (!r || (e.key !== 'Enter' && e.key !== ' ')) return;
    e.preventDefault(); PM.run = !PM.run; if (GP.S) GP.S.run = PM.run; repaintHold(false); P.toast(PM.run ? L('已继续', 'Resumed') : L('已暂停 · 计时停下', 'Paused · clock stopped'));
  });
  document.addEventListener('click', (e) => {
    const c = e.target.closest && e.target.closest('[data-pm-call]');
    if (c) { const k = c.dataset.pmCall; P.closeOverlays(); setTimeout(() => PM.call(k), 320); return; }
    const n = e.target.closest && e.target.closest('[data-pm-next]');
    if (n && GP.S) { GP.S.cur = n.dataset.pmNext; GP.S.arrived = null; P.closeOverlays(); setTimeout(() => P.openSheet('stop'), 320); }
  });

  const st = document.createElement('style');
  st.textContent = `
.pm-fab{position:absolute;left:16px;bottom:34px;z-index:6;display:inline-flex;align-items:center;gap:6px;width:auto!important;height:44px;padding:0 16px;border-radius:22px;background:rgba(20,20,24,.6);color:#fff;font:600 14px var(--sys)}
.pm-call,.pm-hold{width:100%;border:0;background:transparent;color:inherit;font:inherit;text-align:left;cursor:pointer}
.pm-hold{position:relative;overflow:hidden;touch-action:none;-webkit-user-select:none;user-select:none}
.pm-hold{transition:transform .3s var(--spring)}.pm-hold.holding{transform:scale(.98)}/* §7 · bencho Hold to delete: red fill grows under the row while held */
.pm-holdbar{position:absolute;inset:0;background:linear-gradient(90deg,rgba(255,69,58,.2),rgba(255,69,58,.42));transform:scaleX(0);transform-origin:left center;pointer-events:none}
.pm-hold.holding .tx span{color:#FF6961}
.pm-hold>*:not(.pm-holdbar){position:relative}
.pm-pos{padding-bottom:8px}
.pm-map{position:relative;margin:4px 16px 0;height:300px;border-radius:18px;overflow:hidden;background:#101318}
.pm-map svg{display:block;width:100%;height:100%}
.pm-live{position:absolute;left:10px;top:10px;padding:3px 9px;border-radius:10px;background:rgba(18,184,134,.9);color:#fff;font:600 12px var(--sys)}
.pm-dot{flex:0 0 auto;width:30px;height:30px;border-radius:50%;display:grid;place-items:center;color:#fff;font:700 13px var(--sys);margin-right:12px}
.pm-tag{display:inline-block;font-style:normal;vertical-align:1px;margin-left:4px;padding:1px 6px;border-radius:6px;background:#3A3A3C;color:var(--ink2);font:600 11px var(--sys)}
.pm-board .cell{gap:10px}
.pm-rank{flex:0 0 auto;width:26px;text-align:center;font:700 17px var(--sysd);color:var(--ink2);font-variant-numeric:tabular-nums}
.pm-brow.first .pm-rank{color:#FFD60A}
.pm-crown{color:#FFD60A;display:inline-flex}
.pm-me{margin-top:10px}
.pm-empty{margin:0;padding:18px 16px;color:var(--ink3);text-align:center;font-size:14px}
.pm-next{display:inline-flex;align-items:center;gap:4px;margin-top:14px;padding:0;border:0;background:none;color:var(--link);font:600 16px var(--sys);cursor:pointer}
`;
  document.head.appendChild(st);
})(window.Proto);
