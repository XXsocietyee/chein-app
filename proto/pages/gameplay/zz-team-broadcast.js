/* gameplay · 队伍广播 for players — 12-19 owner review round 2, item 4 ("players, not only the leader / director, can
   broadcast a message to their team / session").
   Mini-program basis (read-only): the in-play tools sheet (pages/play/index.wxml tools-sheet, 队长 rows on top) and
   leadBroadcast() in pages/play/index.js — cyModal 「队长广播」, placeholder 「对全队说一句…」, POST /api/club/lead/broadcast,
   the text is pinned for everyone and shown in the story flow as 「队长：…」. The server (ApiClubLeadController
   /broadcast) allows ONLY the leader ("只有队长可以广播"), max 200 characters, WeChat content check. The director's
   定向广播 (project-host broadcastSheet: 发给 n 人, 50 characters, 已发出 / 会收到 / 这次没发 / 今天还能发 n 条) stays as it is.
   There is no player broadcast in the mini-program — this entry is new. Its limits are this design's choice, modelled on
   the two above: 50 characters, to 我的队伍 or 本场全部, 5 per player per session, 本场全部 at most once every 10 minutes,
   the director can turn 队员广播 off (club-director 更多 → 现场 → 允许队员广播), content check as for the leader. */
(function (P) {
  'use strict';
  const GP = (P.gp = P.gp || {});
  const esc = P.esc;
  const I = P.icon;
  const L = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh);
  const MAX = 50;
  const LIMIT = 5;
  const BC = { to: 'team', text: '', left: 4, sent: null, allAt: 0 };
  const TO = {
    team: { n: 5, label: () => L('我的队伍', 'My team'), sub: () => L('三队 · 苏河 · 5 人', 'Team 3 · Suhe · 5 people') },
    all: { n: 18, label: () => L('本场全部', 'Whole session'), sub: () => L('4 队 · 18 人', '4 teams · 18 people') },
  };
  const QUICK = [['我们到第 3 站了', 'We reached stop 3'], ['等等我，马上到', 'Wait for me, almost there'], ['这一题有人会吗？', 'Anyone know this one?'], ['先去下一站，回头再补', 'Go on to the next stop, we’ll come back']];
  const allLocked = () => BC.allAt && Date.now() - BC.allAt < 10 * 60 * 1000;

  /* row on top of the tools sheet (the mini-program puts the team rows first) */
  GP.teamBcRow = (ctx) => {
    const off = (ctx && ctx.state === 'broadcast-off') || P.teamBcAllowed === false;
    if (off) return `<div class="group tbc-row"><div class="cell tbc-off" aria-disabled="true"><span class="ic" style="background:#3A3A3C">${I('bubble', 17)}</span><div class="tx"><b>${L('队伍广播', 'Team broadcast')}</b><span>${L('导演关掉了队员广播，现在只有导演和队长能发', 'The director turned player broadcasts off — only the director and leaders can send now')}</span></div></div></div><div style="height:12px"></div>`;
    return `${P.ui.group([{ icon: 'bubble', tint: '#0A84FF', title: L('队伍广播', 'Team broadcast'), sub: BC.left > 0 ? L(`对你的队伍或本场说一句 · 还能发 ${BC.left} 条`, `Say something to your team or the session · ${BC.left} left`) : L('本场的广播次数用完了', 'No broadcasts left in this session'), on: BC.left > 0 ? { sheet: 'teamBc' } : { toast: L('本场的广播次数用完了', 'No broadcasts left in this session') } }])}<div style="height:12px"></div>`;
  };

  function compose() {
    const lock = allLocked();
    if (lock && BC.to === 'all') BC.to = 'team';
    const chip = (k) => { const o = TO[k]; const dis = k === 'all' && lock; return `<button type="button" role="radio" aria-checked="${BC.to === k}" class="tbc-to${BC.to === k ? ' on' : ''}" data-tbc-to="${k}"${dis ? ' disabled aria-disabled="true"' : ''}><b>${esc(o.label())}</b><span>${esc(dis ? L('10 分钟后可再发给本场', 'Session again in 10 min') : o.sub())}</span></button>`; };
    return `<div class="tbc" data-tbc>
      <div class="tbc-lab">${L('发给', 'Send to')}</div><div class="tbc-tos" role="radiogroup" aria-label="${esc(L('发给', 'Send to'))}">${chip('team')}${chip('all')}</div>
      <div class="tbc-lab">${L('内容', 'Message')}</div>
      <div class="tbc-field"><textarea maxlength="${MAX}" data-tbc-text data-no-dirty placeholder="${esc(L('对全队说一句…', 'Say something to everyone…'))}" aria-label="${esc(L('广播内容', 'Broadcast message'))}">${esc(BC.text)}</textarea><span class="tbc-count" data-tbc-count>${BC.text.length}/${MAX}</span></div>
      <div class="tbc-quick">${QUICK.map((q) => `<button type="button" data-tbc-q="${esc(L(q[0], q[1]))}">${esc(L(q[0], q[1]))}</button>`).join('')}</div>
      <div class="group tbc-facts"><div class="cell"><div class="tx"><b>${L('本场还能发', 'Left this session')}</b></div><span class="val">${L(`${BC.left} 条`, `${BC.left}`)}</span></div><div class="cell"><div class="tx"><b>${L('会收到', 'Will reach')}</b></div><span class="val" data-tbc-n>${L(`${TO[BC.to].n} 人`, `${TO[BC.to].n} people`)}</span></div></div>
      <p class="tbc-note">${L(`每人每场最多 ${LIMIT} 条，发给本场全部每 10 分钟 1 条。广播会置顶在收到的人的游玩页，导演都看得到，也可以关掉队员广播。内容会经过安全检查。`, `Up to ${LIMIT} per player per session; to the whole session at most once every 10 minutes. A broadcast is pinned on the receivers’ play screen. The director sees every broadcast and can turn player broadcasts off. Messages go through a content check.`)}</p>
      <div class="dock-legal"><button type="button" class="btn primary" data-tbc-send${BC.text.trim() ? '' : ' disabled aria-disabled="true"'}>${L('发送', 'Send')}</button></div></div>`;
  }
  function sentView() {
    const s = BC.sent;
    return `<div class="tbc" data-tbc><div class="tbc-sent"><span class="ok">${I('check', 26)}</span><b>${L('已发出', 'Sent')}</b><span>${L(`${s.n} 人`, `${s.n} people`)}</span></div>
      <div class="group tbc-facts"><div class="cell"><div class="tx"><b>${L('会收到', 'Will reach')}</b></div><span class="val">${L(`${s.n} 人`, `${s.n} people`)}</span></div><div class="cell"><div class="tx"><b>${L('这次没发', 'Not sent to')}</b></div><span class="val">${L('0 人', '0 people')}</span></div><div class="cell"><div class="tx"><b>${L('本场还能发', 'Left this session')}</b></div><span class="val">${L(`${BC.left} 条`, `${BC.left}`)}</span></div></div>
      <div class="tbc-quote">${esc(s.text)}</div>
      <div class="dock-legal"><button type="button" class="btn primary" data-close>${L('完成', 'Done')}</button></div></div>`;
  }
  P.sheets = P.sheets || {};
  P.sheets.teamBc = () => GP.teamBcSheet();
  P.sheets.teamBcOff = () => ({ medium: true, html: `<h4>${L('队伍广播', 'Team broadcast')}</h4><div class="tbc"><p class="tbc-note" style="font-size:15px;color:var(--ink2);margin-top:4px">${L('导演关掉了队员广播，现在只有导演和队长能发。需要通知全队时，请找队长。', 'The director turned player broadcasts off — only the director and leaders can send now. Ask your leader to tell the team.')}</p><div class="dock-legal"><button type="button" class="btn primary" data-close>${L('知道了', 'OK')}</button></div></div>` });
  GP.teamBcSheet = () => ({ tall: true, title: L('队伍广播', 'Team broadcast'), sub: L('外滩夜行 · 霓虹拾光 · 你在三队', 'Bund Night Walk · you are in Team 3'), html: BC.sent ? sentView() : compose() });

  /* received broadcast pinned on the play screen (mini-program: the leader's text becomes 「队长：…」 in the story) */
  GP.teamBcBanner = () => `<div class="banner tbc-banner" role="status"><span class="tbc-tag">${L('广播', 'Broadcast')}</span><div class="tx"><b>${L('阿柚 · 二队', 'Ayou · Team 2')}</b><span>${L('我们到邮政大楼了，雕像一共 6 座，后面的队别数错', 'We’re at the Post Office — 6 statues, don’t miscount')}</span></div><button type="button" class="tbc-reply" data-sheet="teamBc">${L('回一句', 'Reply')}</button></div>`;

  /* The prototype's play screen is the owner's embedded game (core/zz-games.js: play-session / orient-world = games/world,
     unchanged), so the old tools sheet above is not reachable there. The entry is drawn by the prototype over the game, like
     its back and 开始导航 buttons: a glass 「队伍广播」 pill. Review states on play-session: broadcast (compose open),
     team-broadcast (a received broadcast pinned on top), broadcast-off (director turned it off: greyed pill + reason). */
  const EXTRA = ['broadcast', 'team-broadcast', 'broadcast-off'];
  const ps = P.pages['play-session'];
  if (ps) {
    let base = ps.states;
    Object.defineProperty(ps, 'states', { configurable: true, enumerable: true, get: () => (base || ['normal']).filter((x) => EXTRA.indexOf(x) < 0).concat(EXTRA), set: (v) => { base = v; } });
  }
  const hashState = () => (location.hash.match(/[?&]state=([\w-]+)/) || [])[1] || 'normal';
  function decorate() {
    const top = document.querySelector('#stack > .screen:last-child');
    if (!top || !/^(play-session|orient-world)$/.test(top.dataset.page || '')) return;
    const wrap = top.querySelector('.gm-wrap'); if (!wrap || wrap.querySelector('.tbc-fab')) return;
    const st = top.dataset.page === 'play-session' ? hashState() : 'normal';
    if (/^nav/.test(st)) return;
    const off = st === 'broadcast-off' || P.teamBcAllowed === false; // the director's 更多 → 现场 → 允许队员广播
    wrap.insertAdjacentHTML('beforeend', `<button type="button" class="glass-btn tbc-fab${off ? ' off' : ''}" data-sheet="${off ? 'teamBcOff' : 'teamBc'}" aria-label="${esc(off ? L('队伍广播（导演已关掉）', 'Team broadcast (turned off by the director)') : L('队伍广播', 'Team broadcast'))}">${I('bubble', 17)}<span>${L('广播', 'Broadcast')}</span></button>`);
    if (st === 'team-broadcast') wrap.insertAdjacentHTML('beforeend', `<div class="tbc-pin">${GP.teamBcBanner()}</div>`);
    if (st === 'broadcast') setTimeout(() => { if (top.isConnected && !sheetEl().classList.contains('on')) P.openSheet('teamBc'); }, 300);
  }
  const stackEl = document.getElementById('stack');
  if (stackEl) new MutationObserver(() => setTimeout(decorate, 30)).observe(stackEl, { childList: true });
  window.addEventListener('hashchange', () => setTimeout(decorate, 60));

  const sheetEl = () => document.getElementById('sheet');
  const paint = () => { const sh = sheetEl(); const box = sh && sh.querySelector('[data-tbc]'); if (!box) return; const tmp = document.createElement('div'); tmp.innerHTML = BC.sent ? sentView() : compose(); const next = tmp.firstElementChild; const d0 = sh.querySelector(':scope > .dock-legal'); box.replaceWith(next); const d1 = next.querySelector('.dock-legal'); if (d1 && d0) d0.replaceWith(d1); else if (d1 && sh.classList.contains('tall')) { d1.classList.add('tall-dock'); sh.appendChild(d1); } };
  const syncSend = () => { const sh = sheetEl(); if (!sh) return; const b = sh.querySelector('[data-tbc-send]'); if (!b) return; const ok = !!BC.text.trim(); b.disabled = !ok; b.setAttribute('aria-disabled', String(!ok)); };
  document.addEventListener('click', (e) => {
    const sh = sheetEl(); if (!sh || !sh.contains(e.target)) return;
    const to = e.target.closest('[data-tbc-to]');
    if (to && !to.disabled) { BC.to = to.dataset.tbcTo; sh.querySelectorAll('[data-tbc-to]').forEach((b) => { const on = b === to; b.classList.toggle('on', on); b.setAttribute('aria-checked', String(on)); }); const n = sh.querySelector('[data-tbc-n]'); if (n) n.textContent = L(`${TO[BC.to].n} 人`, `${TO[BC.to].n} people`); P.haptic && P.haptic('selection'); return; }
    const q = e.target.closest('[data-tbc-q]');
    if (q) { const ta = sh.querySelector('[data-tbc-text]'); BC.text = q.dataset.tbcQ.slice(0, MAX); if (ta) ta.value = BC.text; const c = sh.querySelector('[data-tbc-count]'); if (c) c.textContent = `${BC.text.length}/${MAX}`; syncSend(); return; }
    const send = e.target.closest('[data-tbc-send]');
    if (send && !send.disabled) {
      const text = BC.text.trim(); if (!text) return;
      send.classList.add('busy'); send.disabled = true;
      setTimeout(() => {
        BC.left = Math.max(0, BC.left - 1); if (BC.to === 'all') BC.allAt = Date.now();
        BC.sent = { n: TO[BC.to].n, text }; BC.text = '';
        P.haptic && P.haptic('success'); paint();
      }, 600);
    }
  });
  document.addEventListener('input', (e) => {
    const ta = e.target.closest && e.target.closest('[data-tbc-text]'); if (!ta) return;
    BC.text = ta.value.slice(0, MAX); const c = ta.parentNode.querySelector('[data-tbc-count]'); if (c) c.textContent = `${BC.text.length}/${MAX}`; syncSend();
  });
  // a new compose after the sheet closes
  new MutationObserver(() => { const sh = sheetEl(); if (sh && !sh.classList.contains('on') && BC.sent) BC.sent = null; }).observe(document.getElementById('sheet') || document.body, { attributes: true, attributeFilter: ['class'] });

  const st = document.createElement('style');
  st.textContent = `
.tbc{padding:0 0 12px}
.tbc-lab{margin:14px 16px 8px;font-size:12px;color:var(--ink3)}
.tbc-tos{display:grid;grid-template-columns:1fr 1fr;gap:10px;margin:0 16px}
.tbc-to{display:flex;flex-direction:column;align-items:flex-start;gap:3px;padding:12px 14px;border:1.5px solid transparent;border-radius:16px;background:#2C2C2E;color:var(--ink);text-align:left;font:inherit;cursor:pointer}
.tbc-to b{font:600 15px var(--sys)}.tbc-to span{font-size:12px;color:var(--ink3)}
.tbc-to.on{border-color:#F8F8F8;background:#3A3A3C}
.tbc-to:disabled{opacity:.45;cursor:default}
.tbc-field{position:relative;margin:0 16px}
.tbc-field textarea{box-sizing:border-box;display:block;width:100%;min-height:96px;padding:12px 14px 26px;border:0;border-radius:14px;background:#2C2C2E;color:var(--ink);font:400 16px/1.45 var(--sys);resize:none;outline:none}
.tbc-count{position:absolute;right:12px;bottom:8px;font-size:12px;color:var(--ink3);font-variant-numeric:tabular-nums}
.tbc-quick{display:flex;flex-wrap:wrap;gap:8px;margin:10px 16px 0}
.tbc-quick button{height:30px;padding:0 12px;border:0;border-radius:15px;background:#2C2C2E;color:var(--ink2);font:400 13px var(--sys);cursor:pointer}
.tbc-facts{margin-top:16px}
.tbc-facts .val{color:var(--ink2);font-variant-numeric:tabular-nums}
.tbc-note{margin:10px 16px 0;font-size:12px;line-height:1.5;color:var(--ink3)}
.tbc-sent{display:flex;flex-direction:column;align-items:center;gap:4px;padding:18px 16px 6px}
.tbc-sent .ok{width:52px;height:52px;border-radius:50%;background:#12B886;color:#fff;display:grid;place-items:center;margin-bottom:6px}
.tbc-sent b{font:700 22px var(--sysd)}.tbc-sent>span:last-child{color:var(--ink3)}
.tbc-quote{margin:14px 16px 0;padding:12px 14px;border-left:3px solid #0A84FF;border-radius:6px;background:#2C2C2E;font-size:15px;line-height:1.5}
.tbc-off{opacity:.6}.tbc-off .tx span{white-space:normal}
.tbc-banner{display:flex;align-items:center;gap:10px;margin:0}
.tbc-pin{position:absolute;left:12px;right:12px;top:164px;z-index:6}
.tbc-pin .tbc-banner{padding:10px 12px;border-radius:18px;background:rgba(22,22,26,.86);color:#fff;border:0;box-shadow:0 8px 24px rgba(0,0,0,.4);backdrop-filter:blur(20px) saturate(1.4);-webkit-backdrop-filter:blur(20px) saturate(1.4)}
.tbc-pin .tbc-banner .tx span{color:rgba(255,255,255,.88)}.tbc-pin .tbc-banner .tx b{color:rgba(255,255,255,.65);font-weight:600}
.tbc-fab{position:absolute;left:64px;top:56px;z-index:6;display:inline-flex;align-items:center;gap:6px;width:auto!important;height:44px;padding:0 14px;border-radius:22px;background:rgba(20,20,24,.55);color:#fff;font:600 14px var(--sys)}
.tbc-fab.off{opacity:.55}
.tbc-banner .tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:1px}.tbc-banner .tx b{font-size:13px}.tbc-banner .tx span{font-size:14px;line-height:1.35}
.tbc-tag{flex:0 0 auto;padding:2px 8px;border-radius:8px;background:#0A84FF;color:#fff;font:700 11px/16px var(--sys)}
.tbc-reply{flex:0 0 auto;height:30px;padding:0 12px;border:0;border-radius:15px;background:rgba(255,255,255,.16);color:inherit;font:600 13px var(--sys);cursor:pointer}
`;
  document.head.appendChild(st);
})(window.Proto);
