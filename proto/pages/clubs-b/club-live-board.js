/* clubs-b · 队伍状态 (club-live-board) — 12-19 owner round 3 (handoff/DESIGN-STANDARD-1219.md §4).
   Was 「队伍与答题」 (three tabs: teams / map / answers + a progress matrix). Now one vertical list of team cards and, on
   tap, an E full-screen cover: live map with each member on top, members, then progress per stop with every member's
   answer folded under its stop.
   References: NRC activity detail (map hero + 2–3 column stat grid), Strava activity / group activity (member rows,
   segment list), Uber Eats order tracking (map on top, panel rising over it), boardui.com list-card dashboards.
   Mini-program basis (read-only, XXsocietyee/chengyin chengyinhub-xcx): team status words from
   pages/club/topic-detail/director.js teamView (未出发 / 进行中 / 已完成), progress n/m 节点, 队伍位置 + 到场 n/m 人
   (pages/play/index.wxml leadbar), answers from the done-stop cards. Positions only while the session runs and only
   for players who agreed before starting (PIPL 行踪轨迹 — separate consent). */
(function (P) {
  'use strict';
  const esc = P.esc;
  const I = P.icon;
  const L = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh);
  const T = (pair) => L(pair[0], pair[1]);

  const STOPS = [
    { n: ['外白渡桥', 'Garden Bridge'], a: ['第 7 根', 'The 7th'], wrong: ['第 6 根', 'The 6th'] },
    { n: ['礼查饭店', 'Astor House'], a: ['10:15', '10:15'], wrong: ['10:05', '10:05'] },
    { n: ['上海大厦', 'Broadway Mansions'], a: null, photo: true },
    { n: ['邮政大楼', 'Post Office'], a: ['6 座', '6'], wrong: ['5 座', '5'] },
    { n: ['四行仓库', 'Sihang Warehouse'], a: ['西面', 'West'], wrong: ['东面', 'East'] },
    { n: ['乍浦路桥', 'Zhapu Rd Bridge'], a: ['3 座', '3'], wrong: ['2 座', '2'] },
    { n: ['苏河湾', 'Suhe Bay'], a: ['北岸', 'North bank'], wrong: ['南岸', 'South bank'] },
    { n: ['天后宫', 'Tianhou Temple'], a: null, free: true },
  ];
  const N = STOPS.length;
  // direction A · 朱印: each stop is a seal; the glyph is the first character of the stop (number in English)
  const GLYPHS = () => STOPS.map((s, i) => L(s.n[0][0], String(i + 1)));
  const PINS = [{ x: 82, y: 22 }, { x: 70, y: 26 }, { x: 58, y: 34 }, { x: 46, y: 41 }, { x: 46, y: 55 }, { x: 52, y: 68 }, { x: 66, y: 74 }, { x: 80, y: 66 }];
  const AVS = ['assets/clubs-b/memoji-1.webp', 'assets/clubs-b/memoji-2.webp', 'assets/clubs-b/memoji-3.webp', 'assets/avatar.jpg', 'assets/city-camera.jpg', 'assets/flavor-tour.jpg', 'assets/treasure-hunter.jpg', 'assets/clubs-b/d_profile.webp'];
  const ST = {
    notyet: [['未出发', 'Not started'], 'var(--ink3)'],
    moving: [['在路上', 'On the way'], 'var(--r3-accent)'],
    arrived: [['答题中', 'Answering'], 'var(--orange)'],
    done: [['已完成', 'Finished'], 'var(--green)'],
  };
  // done = stops finished; at = index of the stop they are at / heading to; mins = elapsed minutes; ago = minutes since last position
  const TEAMS = [
    { id: 't2', name: ['二队 · 霓虹', 'Team 2 · Neon'], st: 'arrived', done: 3, at: 3, mins: 72, pos: { x: 47, y: 42 },
      mem: [['阿柚', 'Ayou', 1, 1], ['Kiki', 'Kiki', 0, 2], ['小满', 'Xiaoman', 0, 1], ['Momo', 'Momo', 0, 3]] },
    { id: 't3', name: ['三队 · 苏河', 'Team 3 · Suhe'], st: 'moving', done: 2, at: 2, mins: 64, pos: { x: 62, y: 31 },
      mem: [['老周', 'Lao Zhou', 1, 1], ['林小满', 'Lin Xiaoman', 0, 1], ['阿KEN', 'A-Ken', 0, -1], ['小鹿', 'Xiaolu', 0, 2], ['Leo', 'Leo', 0, 1]] },
    { id: 't1', name: ['一队 · 梧桐', 'Team 1 · Plane Tree'], st: 'done', done: 8, at: 7, mins: 118, pos: { x: 80, y: 66 },
      mem: [['林夏', 'Lin Xia', 1, 4], ['周屿', 'Zhou Yu', 0, 4], ['许棠', 'Xu Tang', 0, 5]] },
    { id: 't4', name: ['四队 · 夜灯', 'Team 4 · Night Lamp'], st: 'notyet', done: 0, at: 0, mins: 0, pos: { x: 88, y: 17 },
      mem: [['豆豆', 'Doudou', 1, 6], ['夜猫子', 'Night Owl', 0, 6], ['周一一', 'Zhou Yiyi', 0, 7], ['阿哲', 'A-Zhe', 0, 8]] },
  ];
  const S = { team: 't2', open: -1 };
  const teamOf = (id) => TEAMS.find((t) => t.id === id) || TEAMS[0];
  const avOf = (t, mi) => AVS[(TEAMS.indexOf(t) * 3 + mi) % AVS.length];
  const stopName = (i) => L(`第 ${i + 1} 站 · ${STOPS[i].n[0]}`, `Stop ${i + 1} · ${STOPS[i].n[1]}`);
  const dur = (m) => (m ? `${Math.floor(m / 60)}:${String(m % 60).padStart(2, '0')}:${String((m * 7) % 60).padStart(2, '0')}` : '—');
  const hm = (m) => `${Math.floor(m / 60)}:${String(m % 60).padStart(2, '0')}`;
  const where = (t) => (t.st === 'done' ? L('已到终点', 'At the finish') : t.st === 'notyet' ? L('集合点', 'Meeting point') : stopName(t.at));
  // one member's answer at stop si (null = not answered yet)
  function rec(t, mi, si) {
    const S0 = STOPS[si];
    if (t.st === 'arrived' && si === t.at) return mi === 1 ? { ans: T(S0.wrong), ok: false, t: hm(14 * 60 + 30) } : null;
    if (si >= t.done) return null;
    const time = hm(13 * 60 + 8 + TEAMS.indexOf(t) * 3 + si * 12 + mi);
    if (S0.photo) return { ans: L('照片', 'Photo'), ok: null, t: time };
    if (S0.free) return { ans: L(['「灯一盏盏亮了」', '「下次还来」', '「走慢一点」'][mi % 3], ['“The lamps came on”', '“Coming back”', '“No rush”'][mi % 3]), ok: null, t: time };
    if ((mi + si + TEAMS.indexOf(t)) % 7 === 5) return { ans: T(S0.wrong), ok: false, t: time };
    return { ans: T(S0.a), ok: true, t: time };
  }
  const correct = (t) => t.mem.reduce((n, _, mi) => n + STOPS.filter((_, si) => { const r = rec(t, mi, si); return r && r.ok === true; }).length, 0);
  const dot = (st, ended) => { const k = ended && st !== 'done' ? null : st; return `<span class="tsb-st"><i style="background:${k ? ST[k][1] : 'var(--ink3)'}"></i>${esc(k ? T(ST[k][0]) : L('未完成', 'Unfinished'))}</span>`; };
  const avStack = (t, max) => `<span class="tsb-avs">${t.mem.slice(0, max).map((m, mi) => `<img src="${avOf(t, mi)}" alt="">`).join('')}${t.mem.length > max ? `<i>+${t.mem.length - max}</i>` : ''}</span>`;
  const bar = (t) => `<div class="tsb-bar" role="img" aria-label="${esc(L(`完成 ${t.done} / ${N} 站`, `${t.done} of ${N} stops`))}"><span style="width:${(t.done / N) * 100}%"></span></div>`;

  /* ---------- list ---------- */
  function list(ended) {
    const moving = TEAMS.filter((t) => t.st === 'moving' || t.st === 'arrived').length;
    const done = TEAMS.filter((t) => t.st === 'done').length;
    // §7 · affectui Stat Card + bencho Rolling counter
    const stats = P.c7.stat([{ v: moving, l: L('在路上', 'Out now'), dot: 'var(--r3-accent)' }, { v: done, l: L('已完成', 'Finished'), dot: 'var(--green)' }, { v: 16, unit: '/18', l: L('到场', 'Checked in'), meter: 16 / 18 }], { cls: 'tsb-c7s' });
    // §7 · affectui Running Now / Agent Fleet card, boardui Agent progress pill badge, bencho Progress ticks + Avatar group
    const cards = TEAMS.map((t) => {
      const live = !ended && (t.st === 'moving' || t.st === 'arrived');
      const k = ended && t.st !== 'done' ? null : t.st;
      const badge = P.c7.badge(k ? ST[k][1] : 'var(--ink3)', k ? T(ST[k][0]) : L('未完成', 'Unfinished'), { pill: true, live });
      return `<button type="button" class="tsb-card${live ? ' live' : ''}" data-tsb-team="${t.id}" aria-label="${esc(T(t.name))}">
        <span class="tsb-r1"><b>${esc(T(t.name))}</b>${badge}</span>
        <span class="tsb-r2">${I('pin', 14)}<span>${esc(ended && t.st !== 'done' ? stopName(Math.max(t.done - 1, 0)) : where(t))}</span><span class="tsb-time"${live ? ` data-tsb-tick="${t.mins * 60 + ((t.mins * 7) % 60)}"` : ''}>${dur(t.mins)}</span></span>
        <span class="tsb-r3">${P.r3.seals(t.done, N, { glyphs: GLYPHS(), cur: live, drop: true, label: L(`完成 ${t.done} / ${N} 站`, `${t.done} of ${N} stops`) })}<span class="tsb-n">${t.done}/${N}</span></span>
        <span class="tsb-r4">${P.c7.avatars(t.mem.map((m, mi) => avOf(t, mi)), { max: 4, size: 28 })}<span class="tsb-sub">${esc(ended ? L(`${t.mem.length} 人`, `${t.mem.length} people`) : t.st === 'notyet' ? L(`${t.mem.length} 人 · 未出发`, `${t.mem.length} people · not started`) : L(`${t.mem.length} 人 · 1 分钟前`, `${t.mem.length} people · 1 min ago`))}</span>${I('chev', 14)}</span>
      </button>`;
    }).join('');
    return `${stats}<div class="tsb-list">${cards}</div>`;
  }

  /* ---------- E cover: one team ---------- */
  function memberPos(t, mi) { const o = [[-3, 3], [3, 3], [-2, -3], [3, -3], [0, 5]][mi % 5]; return { x: t.pos.x + o[0] * 1.6, y: t.pos.y + o[1] * 1.6 }; }
  function mapSvg(t) {
    const GP = P.gp;
    const marks = t.mem.map((m, mi) => {
      if (m[3] < 0) return '';
      const p = memberPos(t, mi); const x = p.x * 4; const y = p.y * 4;
      return `<g class="tsb-mk"><clipPath id="tsbc${mi}"><circle cx="${x}" cy="${y}" r="13"/></clipPath><circle cx="${x}" cy="${y}" r="16" fill="#fff"/><image href="${avOf(t, mi)}" x="${x - 13}" y="${y - 13}" width="26" height="26" clip-path="url(#tsbc${mi})" preserveAspectRatio="xMidYMid slice"/>${m[2] ? `<circle cx="${x + 11}" cy="${y - 11}" r="5" fill="#FFD60A" stroke="#000" stroke-width="1.5"/>` : ''}</g>`;
    }).join('');
    return GP && GP.map ? GP.map({ img: 'assets/gameplay/map-9914601-light.jpg', pins: PINS, done: Math.min(t.done, N) - 1, streets: false, ps: 0.55, extra: marks, label: L('队伍位置', 'Team positions') }) : '';
  }
  function teamCover(ctx) {
    const t = teamOf(S.team);
    const ended = ctx && ctx.state === 'ended';
    const hero = ended
      ? `<div class="tsb-hero off"><span>${I('lock', 22)}</span><b>${L('本场已结束，位置不再显示', 'Session ended — positions hidden')}</b></div>`
      : `<div class="tsb-hero">${mapSvg(t)}<span class="tsb-live"><i></i>${L('实时 · 14:32', 'Live · 14:32')}</span></div>`;
    const ok = correct(t);
    const stats = `<div class="tsb-ring">${P.c7.ring(t.done, N, { r: 30, sw: 8, color: t.st === 'done' ? 'var(--green)' : 'var(--r3-accent)' })}${P.c7.stat([{ v: t.mins ? hm(t.mins) : '—', l: L('用时', 'Time') }, { v: ok, l: L('答对', 'Correct') }], { cls: 'in' })}</div>`; // §7 · bencho Arc ring + affectui Stat Card
    const mem = t.mem.map((m, mi) => {
      const sub = ended ? L('本场已结束', 'Session ended') : m[3] < 0 ? L('未共享位置', 'Location off') : t.st === 'notyet' ? L(`${m[3]} 分钟前 · 集合点`, `${m[3]} min ago · meeting point`) : L(`${m[3]} 分钟前 · ${STOPS[t.at].n[0]}附近`, `${m[3]} min ago · near ${STOPS[t.at].n[1]}`);
      return `<button type="button" class="tsb-row" data-push="user-profile" data-params='{"id":"m${mi}"}' aria-label="${esc(T(m))}"><img class="tsb-av" src="${avOf(t, mi)}" alt=""><span class="tx"><b>${esc(T(m))}${m[2] ? `<em>${L('队长', 'Leader')}</em>` : ''}</b><span${m[3] < 0 && !ended ? ' class="warn"' : ''}>${esc(sub)}</span></span>${I('chev', 14)}</button>`;
    }).join('');
    // §7 · affectui Workflow Run Timeline — one node per stop, each member's answer folded under its stop
    const stops = P.c7.timeline(STOPS.map((s, si) => {
      const recs = t.mem.map((m, mi) => [m, mi, rec(t, mi, si)]);
      const answered = recs.filter((x) => x[2]);
      const right = answered.filter((x) => x[2].ok === true).length;
      const state = si < t.done ? 'done' : si === t.at && t.st !== 'notyet' && t.st !== 'done' ? 'cur' : 'todo';
      const sub = state === 'done' ? (s.photo || s.free ? L(`${answered.length} 人已提交`, `${answered.length} sent`) : L(`${right}/${t.mem.length} 答对`, `${right}/${t.mem.length} correct`))
        : state === 'cur' ? (t.st === 'arrived' ? L('正在答题', 'Answering now') : L('在路上 · 约 4 分钟', 'On the way · ~4 min')) : L('未到', 'Not reached');
      const ans = answered.length ? `<div class="tsb-ans">${recs.map(([m, mi, r]) => `<div class="tsb-arow"><img src="${avOf(t, mi)}" alt=""><b>${esc(T(m))}</b><span class="a">${esc(r ? r.ans : L('未答', '—'))}</span>${r ? (r.ok === true ? `<span class="ok">${I('check', 14)}</span>` : r.ok === false ? `<span class="bad">${I('xmark', 13)}</span>` : '<span class="nil"></span>') : '<span class="nil"></span>'}</div>`).join('')}${s.a ? `<p class="tsb-key">${L('答案', 'Answer')} · ${esc(T(s.a))}</p>` : ''}</div>` : '';
      return { st: state === 'done' ? 'done' : state === 'cur' ? 'run' : 'todo', t: esc(T(s.n)), sub: esc(sub), meta: state === 'done' && answered[0] ? esc(answered[0][2].t) : '', body: ans || null, open: S.open === si };
    }), { numbers: true });
    return {
      cover: true,
      html: `<div class="tsb-cv">${hero}<div class="tsb-panel">
        <div class="tsb-ph"><b>${esc(T(t.name))}</b><span>${dot(t.st, ended)}<span class="tsb-sep">·</span>${esc(ended && t.st !== 'done' ? stopName(Math.max(t.done - 1, 0)) : where(t))}</span></div>
        ${stats}
        <div class="tsb-lab">${L('成员', 'Members')}</div><div class="tsb-group">${mem}</div>
        <div class="tsb-lab">${L('站点', 'Stops')}<button type="button" class="tsb-link" data-push="club-topic-story">${L('路线', 'Route')}</button></div>${stops}
        <p class="tsb-cap" style="margin-top:28px">${I('lock', 12)}${L('仅导演和队长可见', 'Directors and leaders only')}</p>
      </div></div>`,
    };
  }

  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, { team: P.stateNames.team || '队伍详情' });

  P.page({
    id: 'club-live-board', title: '队伍状态', area: '俱乐部 · 主理人', route: null,
    states: ['normal', 'team', 'ended', 'loading', 'empty', 'error', 'no-permission'],
    nav: () => ({ title: L('队伍状态', 'Team status'), right: [{ icon: 'refresh', label: L('刷新', 'Refresh'), on: { toast: L('已更新 · 14:32', 'Updated · 14:32') } }] }),
    sheets: { team: teamCover },
    render: ({ state, ui }) => {
      if (state === 'loading') return ui.skeleton('list');
      if (state === 'error') return ui.error({ title: L('没能加载队伍', 'Couldn’t load teams'), detail: L('检查网络后重试', 'Check your connection'), label: L('重试', 'Retry'), on: { state: 'normal' } });
      if (state === 'empty') return ui.empty({ icon: 'people', title: L('还没有队伍出发', 'No teams yet'), detail: L('组队后显示在这里', 'Teams show up here once formed') });
      if (state === 'no-permission') return ui.empty({ icon: 'lock', title: L('仅导演和队长可见', 'Directors and leaders only'), detail: L('你不是本场的负责人', 'You’re not running this session') });
      const ended = state === 'ended';
      const head = `<div class="tsb-head"><span class="tsb-st"><i style="background:${ended ? 'var(--ink3)' : 'var(--green)'}"${ended ? '' : ' class="live"'}></i>${ended ? L('已结束 · 20:46', 'Ended · 20:46') : L('进行中', 'Live')}</span><button type="button" class="tsb-topic" data-push="club-topic-detail">${esc(L('外滩夜行 · 霓虹拾光', 'Bund Night Walk · Neon'))}${I('chev', 12)}</button></div>`;
      return `<div class="tsb">${head}${list(ended)}</div>`;
    },
    bind: (root, ctx) => {
      // §7 · affectui Running Now: elapsed time ticks every second on live cards
      const tk = setInterval(() => { if (!root.isConnected) { clearInterval(tk); return; } root.querySelectorAll('[data-tsb-tick]').forEach((el) => { const v = +el.dataset.tsbTick + 1; el.dataset.tsbTick = v; el.textContent = `${Math.floor(v / 3600)}:${String(Math.floor(v / 60) % 60).padStart(2, '0')}:${String(v % 60).padStart(2, '0')}`; }); }, 1000);
      root.addEventListener('click', (e) => {
        const c = e.target.closest('[data-tsb-team]');
        if (!c) return;
        S.team = c.dataset.tsbTeam; S.open = -1; P.haptic && P.haptic('light');
        P.c7.expandFrom(c, () => P.openSheet('team', false, true)); // §7 · transitions.dev Card resize
      });
      if (ctx.state === 'team') setTimeout(() => { if (root.isConnected) { S.team = 't2'; S.open = 3; P.openSheet('team', false, true); } }, 150);
    },
  });

  const st = document.createElement('style');
  st.textContent = `
.tsb{padding:0 20px 40px;color:var(--ink)}
.tsb-head{display:flex;align-items:center;gap:10px;margin:-2px 0 20px;font:500 15px var(--sys);color:var(--ink2)}
.tsb-topic{display:inline-flex;align-items:center;gap:4px;border:0;background:none;padding:0;color:var(--ink2);font:inherit;cursor:pointer;min-width:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.tsb-topic svg{flex:0 0 auto;opacity:.6}
.tsb-st{display:inline-flex;align-items:center;gap:6px;white-space:nowrap;color:var(--ink)}
.tsb-st i{width:8px;height:8px;border-radius:50%;flex:0 0 auto}
.tsb-st i.live{animation:tsb-p 1.8s infinite}
@keyframes tsb-p{0%{box-shadow:0 0 0 0 rgba(48,209,88,.5)}70%{box-shadow:0 0 0 7px rgba(48,209,88,0)}100%{box-shadow:0 0 0 0 rgba(48,209,88,0)}}
.tsb-stats{display:grid;grid-template-columns:repeat(3,1fr);gap:12px;margin:0 0 28px}
.tsb-stats div{display:flex;flex-direction:column;gap:4px}
.tsb-stats b{font:700 34px/1 var(--sysd);letter-spacing:-.5px;font-variant-numeric:tabular-nums}
.tsb-stats b small{font-size:20px;font-weight:600;color:var(--ink3,#8E8E93);margin-left:1px}
.tsb-stats span{font-size:13px;color:var(--ink3,#8E8E93)}
.tsb-list{display:flex;flex-direction:column;gap:12px}
.tsb-card{display:flex;flex-direction:column;gap:10px;width:100%;padding:18px;border:0;border-radius:22px;background:var(--r3-card);box-shadow:0 1px 2px rgba(31,26,21,.05),0 0 0 .5px rgba(31,26,21,.05);color:inherit;text-align:left;font:inherit;cursor:pointer;transition:transform .3s var(--spring)}
.tsb-card:active{transform:scale(.98)}
.tsb-r1{display:flex;align-items:baseline;justify-content:space-between;gap:12px}
.tsb-r1 b{font:600 17px var(--sysd);min-width:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.tsb-r1{align-items:center!important}
.tsb-r2>svg{flex:0 0 auto;color:var(--ink3)}
.tsb-r2 .tsb-time{margin-left:auto;flex:0 0 auto;font:600 15px var(--sysd);color:var(--ink)}
.tsb-card.live{box-shadow:0 1px 2px rgba(31,26,21,.05),inset 0 0 0 1px color-mix(in srgb,var(--r3-accent) 30%,transparent)}
.tsb-ring{display:flex;align-items:center;gap:22px;margin:0 0 32px}
.tsb-ring .c7-stats{flex:1;margin:0}
.tsb-cv .c7-tl{margin-bottom:0}
.tsb-cv .c7-tb .tsb-ans{padding:0}
.tsb-c7s .c7-meter{margin-top:2px}
.tsb-time{font:600 17px var(--sysd);font-variant-numeric:tabular-nums;color:var(--ink)}
.tsb-r2{display:flex;align-items:center;gap:6px;font-size:14px;color:var(--ink2);min-width:0;white-space:nowrap}
.tsb-r2>span:last-child{overflow:hidden;text-overflow:ellipsis}
.tsb-sep{color:var(--ink3,#636366)}
.tsb-r3{display:flex;align-items:center;gap:12px;margin-top:4px}.tsb-r3 .r3-seals{flex:1;justify-content:space-between}.tsb-r3 .r3-seal{--s:26px;font-size:13px}
.tsb-bar{flex:1;height:6px;border-radius:3px;background:var(--raised);overflow:hidden}
.tsb-bar span{display:block;height:100%;border-radius:3px;background:var(--green)}
.tsb-n{font:600 14px var(--sys);font-variant-numeric:tabular-nums;color:var(--ink2);min-width:28px;text-align:right}
.tsb-r4{display:flex;align-items:center;gap:10px;margin-top:2px;font-size:14px;color:var(--ink3,#8E8E93)}
.tsb-r4 .tsb-sub{flex:1;min-width:0}
.tsb-r4>svg{color:var(--ink3);opacity:.6;flex:0 0 auto}
.tsb-avs{display:inline-flex;align-items:center}
.tsb-avs img,.tsb-avs i{width:28px;height:28px;border-radius:50%;object-fit:cover;border:2px solid var(--r3-card);margin-left:-8px;background:var(--raised)}
.tsb-avs img:first-child{margin-left:0}
.tsb-avs i{display:grid;place-items:center;font:600 11px var(--sys);font-style:normal;color:var(--ink2)}
/* E cover */
.tsb-cv{min-height:100%;background:var(--bg);color:var(--ink);text-align:left}
.tsb-hero{position:relative;height:400px;background:#E9E3D6;overflow:hidden}
.tsb-hero .gameplay-map{width:100%;height:100%;display:block}
.tsb-hero.off{display:flex;flex-direction:column;align-items:center;justify-content:center;gap:10px;height:260px;color:var(--ink3,#8E8E93);font-size:15px}
.tsb-hero.off b{font-weight:500}
.tsb-live{position:absolute;right:16px;top:62px;display:flex;align-items:center;gap:6px;height:30px;padding:0 12px;border-radius:15px;background:var(--glass);border:.5px solid var(--glass-edge);box-shadow:0 2px 10px rgba(31,26,21,.12);backdrop-filter:blur(16px);-webkit-backdrop-filter:blur(16px);font:500 13px var(--sys);color:var(--ink)}
.tsb-live i{width:7px;height:7px;border-radius:50%;background:var(--green);animation:tsb-p 1.8s infinite}
.tsb-panel{position:relative;margin-top:-28px;padding:24px 20px 48px;border-radius:28px 28px 0 0;background:var(--bg)}
.tsb-ph{display:flex;flex-direction:column;gap:6px;margin-bottom:24px}
.tsb-ph b{font:700 28px/1.15 var(--sysd);letter-spacing:-.3px}
.tsb-ph>span{display:flex;align-items:center;gap:6px;font-size:15px;color:var(--ink2)}
.tsb-stats.in{margin-bottom:32px}
.tsb-lab{display:flex;align-items:center;justify-content:space-between;margin:0 0 10px;font:600 20px var(--sysd)}
.tsb-link{border:0;background:none;padding:0;color:var(--link);font:500 15px var(--sys);cursor:pointer}
.tsb-group{margin-bottom:32px;border-radius:20px;background:var(--r3-card);overflow:hidden}
.tsb-row,.tsb-stop summary,.tsb-stop .sm{display:flex;align-items:center;gap:14px;width:100%;min-height:68px;padding:12px 16px;border:0;background:none;color:inherit;text-align:left;font:inherit;cursor:pointer;list-style:none;box-sizing:border-box}
.tsb-stop summary::-webkit-details-marker{display:none}
.tsb-row+.tsb-row,.tsb-stop+.tsb-stop{box-shadow:inset 0 .5px 0 var(--line)}
.tsb-row>svg,.tsb-stop summary>svg{flex:0 0 auto;color:var(--ink3);opacity:.6;transition:transform .25s var(--spring)}
.tsb-stop[open] summary>svg{transform:rotate(90deg)}
.tsb-av{width:44px;height:44px;border-radius:50%;object-fit:cover;flex:0 0 auto;background:var(--raised)}
.tsb-row .tx,.tsb-stop .tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:3px}
.tsb-row .tx b,.tsb-stop .tx b{font:600 16px var(--sys);display:flex;align-items:center;gap:8px}
.tsb-row .tx b em{font-style:normal;font:600 12px var(--sys);color:var(--r3-on-seal);background:var(--r3-seal);padding:2px 6px;border-radius:4px}
.tsb-row .tx span,.tsb-stop .tx span{font-size:14px;color:var(--ink3,#8E8E93);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.tsb-row .tx span.warn{color:var(--orange)}
.tsb-no{flex:0 0 auto;width:32px;height:32px;border-radius:50%;display:grid;place-items:center;font:600 14px var(--sys);background:#2C2C2E;color:var(--ink3,#8E8E93)}
.tsb-no.done{background:#30D158;color:#000}.tsb-no.cur{background:#0A84FF;color:#fff}
.tsb-ans{padding:0 16px 14px 62px;display:flex;flex-direction:column;gap:2px}
.tsb-arow{display:flex;align-items:center;gap:10px;min-height:40px;font-size:15px}
.tsb-arow img{width:24px;height:24px;border-radius:50%;object-fit:cover}
.tsb-arow b{font-weight:500;width:72px;flex:0 0 auto;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.tsb-arow .a{flex:1;min-width:0;color:var(--ink2);overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.tsb-arow .ok,.tsb-arow .bad,.tsb-arow .nil{width:22px;height:22px;flex:0 0 auto;border-radius:50%;display:grid;place-items:center}
.tsb-arow .ok{background:color-mix(in srgb,var(--green) 16%,transparent);color:var(--green)}.tsb-arow .bad{background:color-mix(in srgb,var(--red) 14%,transparent);color:var(--red)}
.tsb-key{margin:6px 0 0;font-size:13px;color:var(--ink3,#8E8E93)}
.tsb-cap{display:flex;align-items:center;justify-content:center;gap:6px;margin:0;font-size:13px;color:var(--ink3,#8E8E93)}
/* R3 12-19f: §7 kit parts inside the light E cover (outside .screen, so the kit's screen scope does not reach them) */
.tsb-cv .c7-tl.card{background:var(--r3-card)}
.tsb-cv .c7-ts::before{background:var(--line)}
.tsb-cv .c7-ts.done:not(.nx-todo):not(.nx-fail)::before{background:var(--r3-seal)}
.tsb-cv .c7-ts.done.nx-run::before{background:linear-gradient(var(--r3-seal),var(--r3-accent))}
.tsb-cv .c7-tn{background:var(--raised);box-shadow:0 0 0 4px var(--r3-card);border-radius:9px}
.tsb-cv .c7-tn.done{background:var(--r3-seal);color:var(--r3-on-seal)}
.tsb-cv .c7-tn.run{background:none;box-shadow:inset 0 0 0 1.5px var(--r3-accent),0 0 0 4px var(--r3-card)}
.tsb-cv .c7-tn.run::after{border-color:color-mix(in srgb,var(--r3-accent) 30%,transparent);border-top-color:var(--r3-accent)}
.tsb-cv .c7-ts>summary>svg{color:var(--ink3)}
.tsb-cv .c7-ring circle:first-child{stroke:var(--line)}
.tsb-cv .c7-avs{--rim:var(--r3-card)!important}
@media (prefers-reduced-motion:reduce){.tsb-st i.live,.tsb-live i{animation:none}}
`;
  document.head.appendChild(st);
})(window.Proto);
