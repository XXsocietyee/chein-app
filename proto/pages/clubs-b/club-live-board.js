/* clubs-b · 队伍与答题 (club-live-board) — 12-19 owner review round 2, item 5.
   The leader / director checks every team's and member's status (未出发 / 进行中 / 已到站 / 完成, current stop), sees
   team and member positions on the dark route map, and reads the answers per stop or per member (answer, correct or
   not, time, tries).
   Mini-program basis (read-only, XXsocietyee/chengyin chengyinhub-xcx):
   - team status words: pages/club/topic-detail/director.js teamView (PREPARING 未出发 / RUNNING 进行中 / COMPLETED 已完成),
     progress "n/m 节点", stuck node; the owner's 已到站 is added for "standing at a stop, not yet submitted";
   - 队伍位置 n/m and 到场 n/m 人 (pages/play/index.wxml leadbar + tools row, ApiClubLeadController team-progress);
   - answers: pages/play/index.wxml done-stop cards ("你的答案 …，答案 …"), pages/club/topic-story 查看答案
     ("答案只给主办方和这一站的接待方看"); there is NO per-member answer list or live member map in the mini-program —
     those two views are new here (drawn on the prototype's real-map approach: GP.map + the baked dark map).
   Privacy: positions only while the session is running, only for members of this session, only for players who agreed
   before starting (行踪轨迹 = sensitive personal information under PIPL, separate consent, can be turned off); after the
   session ends no position is shown or kept. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const I = P.icon;
  const L = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh);
  const T = (pair) => L(pair[0], pair[1]);

  const STOPS = [
    { n: ['外白渡桥', 'Garden Bridge'], q: ['桥上第几根灯柱是新换的？', 'Which lamp post on the bridge is new?'], a: ['第 7 根', 'The 7th'], wrong: ['第 6 根', 'The 6th'] },
    { n: ['礼查饭店', 'Astor House'], q: ['门厅里的钟停在几点？', 'What time is the lobby clock stopped at?'], a: ['10:15', '10:15'], wrong: ['10:05', '10:05'] },
    { n: ['上海大厦', 'Broadway Mansions'], q: ['拍一张大厦和桥同框的照片', 'Take a photo of the mansion with the bridge'], a: null, photo: true },
    { n: ['邮政大楼', 'Post Office Building'], q: ['钟楼上的雕像一共有几座？', 'How many statues are on the clock tower?'], a: ['6 座', '6'], wrong: ['5 座', '5'] },
    { n: ['四行仓库', 'Sihang Warehouse'], q: ['弹孔最多的那面墙朝哪个方向？', 'Which wall has the most bullet holes?'], a: ['西面', 'West'], wrong: ['东面', 'East'] },
    { n: ['乍浦路桥', 'Zhapu Road Bridge'], q: ['站在桥上能看到几座老桥？', 'How many old bridges can you see from here?'], a: ['3 座', '3'], wrong: ['2 座', '2'] },
    { n: ['苏河湾', 'Suhe Bay'], q: ['终点：写一句今晚的话', 'Finish: write one line about tonight'], a: null, free: true },
  ];
  // the route of 一猫三主 baked onto the dark map (gameplay/_common.js GP.routePins), first 7 pins
  const PINS = [{ x: 82, y: 22 }, { x: 70, y: 26 }, { x: 58, y: 34 }, { x: 46, y: 41 }, { x: 46, y: 55 }, { x: 52, y: 68 }, { x: 66, y: 74 }];
  const ST = {
    notyet: [['未出发', 'Not started'], '#8E8E93'],
    moving: [['进行中', 'On the way'], '#0A84FF'],
    arrived: [['已到站', 'At a stop'], '#D58300'],
    done: [['完成', 'Finished'], '#12B886'],
  };
  const TEAMS = [
    { id: 't1', name: ['一队 · 梧桐', 'Team 1 · Plane Tree'], st: 'done', done: 7, at: 6, pos: { x: 67, y: 76 }, upd: '14:29',
      mem: [['林夏', 'Lin Xia', true], ['周屿', 'Zhou Yu'], ['许棠', 'Xu Tang']] },
    { id: 't2', name: ['二队 · 霓虹', 'Team 2 · Neon'], st: 'arrived', done: 3, at: 3, pos: { x: 47, y: 43 }, upd: '14:31',
      mem: [['阿柚', 'Ayou', true], ['Kiki', 'Kiki'], ['小满', 'Xiaoman'], ['Momo', 'Momo']] },
    { id: 't3', name: ['三队 · 苏河', 'Team 3 · Suhe'], st: 'moving', done: 2, at: 2, pos: { x: 63, y: 31 }, upd: '14:31',
      mem: [['老周', 'Lao Zhou', true], ['林小满', 'Lin Xiaoman'], ['阿KEN', 'A-Ken', false, true], ['小鹿', 'Xiaolu'], ['Leo', 'Leo']] },
    { id: 't4', name: ['四队 · 夜灯', 'Team 4 · Night Lamp'], st: 'notyet', done: 0, at: 0, pos: { x: 86, y: 18 }, upd: '14:30',
      mem: [['豆豆', 'Doudou', true], ['夜猫子', 'Night Owl'], ['周一一', 'Zhou Yiyi'], ['阿哲', 'A-Zhe']] },
  ];
  const S = { sel: 't3', stop: 1, mem: ['t3', 1], filter: 'all' };

  const teamOf = (id) => TEAMS.find((t) => t.id === id);
  const stopName = (i) => L(`第 ${i + 1} 站 · ${STOPS[i].n[0]}`, `Stop ${i + 1} · ${STOPS[i].n[1]}`);
  const where = (t) => {
    if (t.st === 'done') return L('7 站全部完成 · 已到终点', 'All 7 stops done · at the finish');
    if (t.st === 'notyet') return L('在集合点 · 还没出发', 'At the meeting point · not started');
    if (t.st === 'arrived') return L(`在${stopName(t.at)} · 正在答题`, `At ${stopName(t.at)} · answering`);
    return L(`去往${stopName(t.at)} · 约 4 分钟`, `Heading to ${stopName(t.at)} · about 4 min`);
  };
  const hm = (base, add) => { const m = base + add; return `${Math.floor(m / 60)}:${String(m % 60).padStart(2, '0')}`; };
  // one member's record for stop si, or null when the team has not answered it yet
  function rec(t, mi, si) {
    const S0 = STOPS[si];
    if (t.st === 'arrived' && si === t.at && mi === 1) return { ans: T(S0.wrong || ['—', '—']), ok: false, t: hm(14 * 60 + 30, 0), tries: 1, open: true };
    if (si >= t.done) return null;
    const time = hm(13 * 60 + 12 + TEAMS.indexOf(t) * 3, si * 11 + mi);
    if (S0.photo) return { ans: L('已提交照片', 'Photo sent'), ok: null, t: time, tries: 1, photo: true };
    if (S0.free) return { ans: L(['「桥上的灯一盏盏亮了」', '「走慢一点也没关系」', '「下次还来」'][mi % 3], ['“The bridge lamps came on one by one”', '“No rush tonight”', '“Coming back again”'][mi % 3]), ok: null, t: time, tries: 1 };
    if ((mi + si + TEAMS.indexOf(t)) % 7 === 5) return { ans: T(S0.wrong), ok: false, t: time, tries: 2 };
    if ((mi + si) % 5 === 3) return { ans: T(S0.a), ok: true, t: time, tries: 2 };
    return { ans: T(S0.a), ok: true, t: time, tries: 1 };
  }
  const mark = (r) => (!r ? `<span class="clb-mk none">${L('未答', 'Not yet')}</span>` : r.ok === true ? `<span class="clb-mk ok">${I('check', 13)}${L('正确', 'Correct')}</span>` : r.ok === false ? `<span class="clb-mk bad">${I('xmark', 12)}${r.open ? L('答错 · 可再答', 'Wrong · can retry') : L('错误', 'Wrong')}</span>` : `<span class="clb-mk sub">${L('已提交', 'Sent')}</span>`);
  // 12-19 v4 align: the same 队伍进度 matrix as team-detail (P.teamMatrix in clubs-b/team.js); a node counts as done for a
  // member once they arrived and their answer was not wrong (photo / free answers count) — members[].doneTaskIds
  const matrix = (t, hl, note) => (P.teamMatrix ? P.teamMatrix({ tasks: STOPS.map((x) => T(x.n)), ratio: 0.5, hl, note,
    members: t.mem.map((m, mi) => ({ name: T(m), tags: [m[2] ? '队长' : '队员'], done: STOPS.map((_, si) => si).filter((si) => { const r = rec(t, mi, si); return r && r.ok !== false; }) })) }) : '');
  const pill = (st) => `<span class="clb-pill" style="--c:${ST[st][1]}">${esc(T(ST[st][0]))}</span>`;
  const av = (name) => `<span class="clb-av" aria-hidden="true">${esc(name.slice(0, 1))}</span>`;

  /* ---------- 队伍 ---------- */
  function teamsPane(ended) {
    const counts = Object.keys(ST).map((k) => [k, TEAMS.filter((t) => t.st === k).length]);
    const chips = `<div class="clb-chips" role="radiogroup" aria-label="${esc(L('按状态筛选', 'Filter by status'))}">${[['all', L('全部', 'All'), TEAMS.length]].concat(counts.map(([k, n]) => [k, T(ST[k][0]), n])).map(([k, t, n]) => `<button type="button" role="radio" aria-checked="${S.filter === k}" class="${S.filter === k ? 'on' : ''}" data-clb-f="${k}">${esc(t)} ${n}</button>`).join('')}</div>`;
    const cards = TEAMS.map((t) => {
      const st = ended ? (t.st === 'done' ? 'done' : t.st) : t.st;
      const members = t.mem.map((m, mi) => {
        const last = [...Array(STOPS.length).keys()].map((si) => rec(t, mi, si)).filter(Boolean).pop();
        const loc = ended ? L('本场已结束，不显示位置', 'Session ended — no location') : m[3] ? L('未共享位置', 'Location not shared') : L(`位置 ${t.upd}`, `Location ${t.upd}`);
        return `<button type="button" class="clb-mrow" data-clb-mem='["${t.id}",${mi}]' aria-label="${esc(L(`查看${m[0]}的答题记录`, `Open ${m[1]}’s answers`))}">${av(T(m))}<span class="tx"><b>${esc(T(m))}${m[2] ? `<small>${L('队长', 'Leader')}</small>` : ''}</b><span>${esc(last ? L(`最近一题 ${last.t}`, `Last answer ${last.t}`) : L('还没答题', 'No answers yet'))} · <em class="${m[3] && !ended ? 'off' : ''}">${esc(loc)}</em></span></span>${I('chev', 14)}</button>`;
      }).join('');
      return `<div class="clb-team" data-st="${st}"${S.filter !== 'all' && S.filter !== st ? ' hidden' : ''}>
        <div class="clb-th"><b>${esc(T(t.name))}</b>${pill(st)}</div>
        <p class="clb-where">${esc(ended && t.st !== 'done' ? L(`停在${stopName(Math.max(t.done - 1, 0))}`, `Stopped at ${stopName(Math.max(t.done - 1, 0))}`) : where(t))}</p>
        <div class="clb-prog" role="img" aria-label="${esc(L(`完成 ${t.done} / 7 站`, `${t.done} of 7 stops done`))}">${STOPS.map((_, i) => `<i class="${i < t.done ? 'on' : i === t.at && t.st !== 'done' && t.st !== 'notyet' ? 'cur' : ''}"></i>`).join('')}<span>${t.done}/7</span></div>
        <details class="clb-mems"><summary>${esc(L(`${t.mem.length} 位成员 · 队伍进度`, `${t.mem.length} members · team progress`))}</summary><div class="clb-mx">${matrix(t, -1, false)}</div>${members}</details>
        <div class="clb-acts">${ended ? '' : `<button type="button" class="clb-btn" data-clb-go="map" data-clb-team="${t.id}">${I('pin', 14)}${L('在地图上看', 'See on map')}</button>`}<button type="button" class="clb-btn" data-clb-go="answers" data-clb-ans-team="${t.id}">${I('check', 14)}${L('看答题', 'Answers')}</button></div>
      </div>`;
    }).join('');
    return `${chips}<div class="clb-list" data-clb-teams>${cards}</div>`;
  }

  /* ---------- 地图 ---------- */
  function mapBox() {
    const GP = P.gp;
    const sel = teamOf(S.sel);
    const marks = TEAMS.map((t, i) => {
      const on = t.id === S.sel;
      const dots = on ? t.mem.map((m, mi) => (m[3] ? '' : `<circle cx="${(t.pos.x + [-3, 3, -2, 2, 0][mi % 5] * 1.2) * 4}" cy="${(t.pos.y + [3, 3, -3, -3, 5][mi % 5] * 1.2) * 4}" r="4.5" fill="#fff" stroke="${ST[t.st][1]}" stroke-width="2.5"/>`)).join('') : '';
      return `<g class="clb-tm${on ? ' on' : ''}" data-clb-team="${t.id}" role="button" tabindex="0" aria-label="${esc(T(t.name) + '，' + T(ST[t.st][0]))}">${dots}<circle cx="${t.pos.x * 4}" cy="${t.pos.y * 4}" r="${on ? 17 : 14}" fill="${ST[t.st][1]}" stroke="#fff" stroke-width="${on ? 3 : 2}"/><text x="${t.pos.x * 4}" y="${t.pos.y * 4 + 5}" text-anchor="middle">${i + 1}</text></g>`;
    }).join('');
    const map = GP && GP.map ? GP.map({ img: 'assets/gameplay/map-9914601-dark.jpg', pins: PINS, done: -1, streets: false, ps: 0.62, extra: marks, label: L('本场队伍位置地图', 'Map of team positions') }) : '';
    const shared = sel.mem.filter((m) => !m[3]).length;
    const card = `<div class="clb-mcard"><div class="clb-th"><b>${esc(T(sel.name))}</b>${pill(sel.st)}</div><p class="clb-where">${esc(where(sel))}</p><p class="clb-fine">${esc(L(`${shared} 人共享位置${sel.mem.length - shared ? ` · ${sel.mem.length - shared} 人未共享` : ''} · 更新于 ${sel.upd}`, `${shared} sharing location${sel.mem.length - shared ? ` · ${sel.mem.length - shared} not sharing` : ''} · updated ${sel.upd}`))}</p><div class="clb-acts"><button type="button" class="clb-btn" data-clb-go="answers" data-clb-ans-team="${sel.id}">${I('check', 14)}${L('看答题', 'Answers')}</button><button type="button" class="clb-btn" data-clb-memopen='["${sel.id}",0]'>${I('people', 14)}${L('成员', 'Members')}</button></div></div>`;
    const chips = `<div class="clb-chips" role="radiogroup" aria-label="${esc(L('选择队伍', 'Pick a team'))}">${TEAMS.map((t, i) => `<button type="button" role="radio" aria-checked="${t.id === S.sel}" class="${t.id === S.sel ? 'on' : ''}" data-clb-team="${t.id}"><i style="background:${ST[t.st][1]}">${i + 1}</i>${esc(T(t.name).split(' · ')[0])}</button>`).join('')}</div>`;
    return `<div class="clb-map">${map}<span class="clb-live"><i></i>${L('实时 · 每 15 秒更新', 'Live · every 15 s')}</span></div>${chips}${card}`;
  }
  function mapPane(ended) {
    if (ended) return `<div class="clb-map off"><div class="clb-off">${I('lock', 26)}<b>${L('本场已结束，不再显示位置', 'The session has ended — positions are no longer shown')}</b><span>${L('位置只在本场进行中显示，结束后不保留。队伍状态和答题记录还能看。', 'Positions show only while the session runs and are not kept afterwards. Team status and answers stay available.')}</span></div></div>`;
    return `<div data-clb-mapbox>${mapBox()}</div><p class="clb-priv">${I('lock', 13)}${L('只在本场进行中显示，只给本场的导演和队长看；玩家出发前单独同意后才显示，随时可以关。', 'Shown only while this session runs, only to its director and leaders, and only for players who agreed before starting — they can turn it off any time.')}</p>`;
  }

  /* ---------- 答题 ---------- */
  function ansBox() {
    const si = S.stop; const S0 = STOPS[si];
    let n = 0; let ok = 0; let bad = 0; let wait = 0;
    const groups = TEAMS.map((t) => {
      const rows = t.mem.map((m, mi) => {
        const r = rec(t, mi, si);
        if (!r) { wait++; return ''; }
        n++; if (r.ok === true) ok++; if (r.ok === false) bad++;
        return `<button type="button" class="clb-arow" data-clb-mem='["${t.id}",${mi}]'>${av(T(m))}<span class="tx"><b>${esc(T(m))}</b><span>${esc(r.ans)}</span></span><span class="rt">${mark(r)}<small>${esc(r.t)}${r.tries > 1 ? ' · ' + L(`第 ${r.tries} 次`, `try ${r.tries}`) : ''}</small></span></button>`;
      }).join('');
      if (!rows) return `<div class="clb-ag" data-team="${t.id}"><div class="clb-agh">${esc(T(t.name))}<span>${esc(t.st === 'notyet' ? L('还没出发', 'Not started') : L('还没到这一站', 'Not here yet'))}</span></div></div>`;
      return `<div class="clb-ag" data-team="${t.id}"><div class="clb-agh">${esc(T(t.name))}</div>${rows}</div>`;
    }).join('');
    const answer = S0.photo ? L('拍照打卡 · 无答案', 'Photo check-in · no answer') : S0.free ? L('自由回答 · 无标准答案', 'Free answer · no fixed answer') : T(S0.a);
    return `<div class="clb-q"><small>${esc(stopName(si))}</small><b>${esc(T(S0.q))}</b><span>${L('答案', 'Answer')}：${esc(answer)}</span></div>
      <div class="clb-sum"><div><b>${n}</b><span>${L('已答', 'Answered')}</span></div><div><b class="ok">${ok}</b><span>${L('答对', 'Correct')}</span></div><div><b class="bad">${bad}</b><span>${L('答错', 'Wrong')}</span></div><div><b>${wait}</b><span>${L('未到', 'Not here')}</span></div></div>
      ${groups}`;
  }
  function ansPane() {
    const chips = `<div class="clb-chips scroll" role="radiogroup" aria-label="${esc(L('选择站点', 'Pick a stop'))}">${STOPS.map((s, i) => `<button type="button" role="radio" aria-checked="${i === S.stop}" class="${i === S.stop ? 'on' : ''}" data-clb-stop="${i}">${esc(L(`第 ${i + 1} 站`, `Stop ${i + 1}`))}</button>`).join('')}</div>`;
    return `${chips}<div data-clb-ans>${ansBox()}</div><p class="clb-priv">${I('lock', 13)}${L('答案只给主办方和这一站的接待方看，用于现场判定玩家能否通过。玩家只看得到自己的答题。', 'Answers are visible only to the host and this stop’s partner, to judge on site. Players see only their own answers.')}</p>`;
  }

  /* ---------- member sheet (D) ---------- */
  function memberSheet(ctx) {
    const [tid, mi] = S.mem; const t = teamOf(tid); const m = t.mem[mi];
    const ended = ctx && ctx.state === 'ended';
    const rows = STOPS.map((s, si) => {
      const r = rec(t, mi, si);
      return `<div class="clb-srow"><span class="no${r ? ' on' : ''}">${si + 1}</span><div class="tx"><b>${esc(T(s.n))}</b><span>${esc(r ? `${L('答', 'Answer')}：${r.ans}` : (si === t.at && t.st !== 'done' ? where(t) : L('还没到这一站', 'Not reached yet')))}</span>${r && r.ok === false && !s.photo ? `<span class="dim">${L('答案', 'Answer')}：${esc(T(s.a))}</span>` : ''}</div><span class="rt">${mark(r)}${r ? `<small>${esc(r.t)}${r.tries > 1 ? ' · ' + L(`第 ${r.tries} 次`, `try ${r.tries}`) : ''}</small>` : ''}</span></div>`;
    }).join('');
    const loc = ended ? L('本场已结束，不再显示位置', 'Session ended — no location shown') : m[3] ? L('未共享位置：出发前没有同意「让导演和队长看到我的位置」', 'Not shared: did not agree to “let the director and leaders see my location” before starting') : L(`${where(t)} · 更新于 ${t.upd}`, `${where(t)} · updated ${t.upd}`);
    const answered = STOPS.map((_, si) => rec(t, mi, si)).filter(Boolean);
    const right = answered.filter((r) => r.ok === true).length;
    return {
      tall: true, title: T(m), sub: T(t.name) + (m[2] ? ' · ' + L('队长', 'Leader') : ''),
      html: `<div class="clb-sheet"><div class="clb-sum"><div><b>${t.done}/7</b><span>${L('完成站点', 'Stops done')}</span></div><div><b class="ok">${right}</b><span>${L('答对', 'Correct')}</span></div><div><b>${answered.length - right}</b><span>${L('答错 / 无答案', 'Wrong / open')}</span></div></div>
        <div class="clb-lab">${L('状态与位置', 'Status and location')}</div><div class="clb-card"><div class="clb-srow"><div class="tx"><b>${esc(T(ST[t.st][0]))}</b><span>${esc(loc)}</span></div>${pill(t.st)}</div></div>
        <div class="clb-lab">${L('队伍进度', 'Team progress')}</div><div class="clb-card clb-mx">${matrix(t, mi)}</div>
        <div class="clb-lab">${L('答题记录', 'Answer record')}</div><div class="clb-card">${rows}</div>
        <p class="clb-priv">${I('lock', 13)}${L('只给本场的导演和队长看。成员退出本场后，这里不再显示他的位置。', 'Only this session’s director and leaders see this. Once a member leaves the session, their location is no longer shown.')}</p></div>`,
    };
  }

  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, { map: P.stateNames.map || '地图', answers: P.stateNames.answers || '答题', member: P.stateNames.member || '成员答题记录' });

  P.page({
    id: 'club-live-board', title: '队伍与答题', area: '俱乐部 · 主理人', route: null,
    states: ['normal', 'map', 'answers', 'member', 'ended', 'loading', 'empty', 'error', 'no-permission'],
    nav: () => ({ title: L('队伍与答题', 'Teams & answers'), right: [{ icon: 'refresh', label: L('刷新', 'Refresh'), on: { toast: L('已刷新 · 14:32', 'Refreshed · 14:32') } }] }),
    sheets: { member: memberSheet },
    render: ({ state, ui }) => {
      if (state === 'loading') return ui.skeleton('list');
      if (state === 'error') return ui.error({ title: L('队伍状态没读到', 'Could not load the teams'), detail: L('网络开小差了，稍后再试', 'Network trouble — try again'), label: L('重试', 'Retry'), on: { state: 'normal' } });
      if (state === 'empty') return ui.empty({ icon: 'people', title: L('还没有队伍出发', 'No team has started yet'), detail: L('玩家在集合点签到、组好队后，这里显示每队的状态、位置和答题。', 'Once players check in and form teams, each team’s status, position and answers show here.') });
      if (state === 'no-permission') return ui.empty({ icon: 'lock', title: L('只有本场的导演和队长能看', 'Only this session’s director and leaders can see this'), detail: L('队伍位置和答题记录只给本场负责的人看。', 'Team positions and answers are only for the people running this session.') });
      const ended = state === 'ended';
      const sel = state === 'map' ? 1 : state === 'answers' ? 2 : 0;
      const head = `<div class="clb-head"><span class="clb-dot${ended ? ' end' : ''}"></span><b>${esc(L('外滩夜行 · 霓虹拾光', 'Bund Night Walk · Neon'))}</b><span>${ended ? L('已结束 · 20:46', 'Ended · 20:46') : L('进行中 · 到场 16/18 人', 'Running · 16/18 here')}</span></div>`;
      return `<div class="clb">${head}<div class="clb-seg">${ui.seg([L('队伍', 'Teams'), L('地图', 'Map'), L('答题', 'Answers')], sel, 'clb')}</div>${ui.pane('clb', 0, teamsPane(ended), sel)}${ui.pane('clb', 1, mapPane(ended), sel)}${ui.pane('clb', 2, ansPane(), sel)}<div style="height:32px"></div></div>`;
    },
    bind: (root, ctx) => {
      const segTo = (i) => { const b = root.querySelectorAll('.clb-seg [data-seg] button')[i]; if (b) b.click(); };
      const repaintMap = () => { const box = root.querySelector('[data-clb-mapbox]'); if (box) box.innerHTML = mapBox(); };
      const repaintAns = () => { const box = root.querySelector('[data-clb-ans]'); if (box) box.innerHTML = ansBox(); root.querySelectorAll('[data-clb-stop]').forEach((b) => { const on = +b.dataset.clbStop === S.stop; b.classList.toggle('on', on); b.setAttribute('aria-checked', String(on)); }); };
      const openMem = (v) => { try { S.mem = JSON.parse(v); } catch (_) { return; } P.openSheet('member'); };
      root.addEventListener('click', (e) => {
        const f = e.target.closest('[data-clb-f]');
        if (f) { S.filter = f.dataset.clbF; root.querySelectorAll('[data-clb-f]').forEach((b) => { const on = b === f; b.classList.toggle('on', on); b.setAttribute('aria-checked', String(on)); }); root.querySelectorAll('.clb-team').forEach((c) => { c.hidden = S.filter !== 'all' && c.dataset.st !== S.filter; }); P.haptic && P.haptic('selection'); return; }
        const go = e.target.closest('[data-clb-go]');
        if (go) {
          if (go.dataset.clbTeam) { S.sel = go.dataset.clbTeam; repaintMap(); }
          if (go.dataset.clbAnsTeam) { const t = teamOf(go.dataset.clbAnsTeam); S.stop = Math.max(0, Math.min(t.done - 1 < 0 ? 0 : t.done - 1, STOPS.length - 1)); repaintAns(); }
          segTo(go.dataset.clbGo === 'map' ? 1 : 2);
          if (go.dataset.clbAnsTeam) setTimeout(() => { const g = root.querySelector(`.clb-ag[data-team="${go.dataset.clbAnsTeam}"]`); if (g) g.scrollIntoView({ block: 'start', behavior: 'smooth' }); }, 60);
          return;
        }
        const tm = e.target.closest('[data-clb-team]');
        if (tm) { S.sel = tm.dataset.clbTeam; P.haptic && P.haptic('selection'); repaintMap(); return; }
        const sp = e.target.closest('[data-clb-stop]');
        if (sp) { S.stop = +sp.dataset.clbStop; P.haptic && P.haptic('selection'); repaintAns(); return; }
        const mm = e.target.closest('[data-clb-mem],[data-clb-memopen]');
        if (mm) openMem(mm.dataset.clbMem || mm.dataset.clbMemopen);
      });
      root.addEventListener('keydown', (e) => { if ((e.key === 'Enter' || e.key === ' ') && e.target.matches && e.target.matches('g[data-clb-team]')) { e.preventDefault(); S.sel = e.target.dataset.clbTeam; repaintMap(); } });
      if (ctx.state === 'member') setTimeout(() => { if (root.isConnected) { S.mem = ['t3', 1]; P.openSheet('member'); } }, 120);
    },
  });

  const st = document.createElement('style');
  st.textContent = `
.clb{--card:#1C1C1E;--raised:#2A2A2C;--ink3:#919191;--ok:#12B886;--bad:#E5484D;color:var(--ink)}
.clb-head{display:flex;align-items:center;gap:8px;flex-wrap:wrap;margin:0 16px 12px;font-size:14px;color:var(--ink3)}
.clb-head b{color:var(--ink);font:600 15px var(--sys)}
.clb-dot{width:8px;height:8px;border-radius:50%;background:#12B886;box-shadow:0 0 0 4px rgba(18,184,134,.2)}.clb-dot.end{background:#8E8E93;box-shadow:none}
.clb-seg{margin:0 16px 14px}
.clb-chips{display:flex;flex-wrap:wrap;gap:8px;margin:0 16px 12px}
.clb-chips.scroll{flex-wrap:nowrap;overflow-x:auto;scrollbar-width:none;margin:0 0 12px;padding:0 16px}.clb-chips.scroll::-webkit-scrollbar{display:none}
.clb-chips button{flex:0 0 auto;display:inline-flex;align-items:center;gap:6px;height:32px;padding:0 13px;border:0;border-radius:16px;background:#2C2C2E;color:var(--ink2);font:500 13px var(--sys);cursor:pointer}
.clb-chips button.on{background:#F8F8F8;color:#0A0A0A}
.clb-chips i{width:16px;height:16px;border-radius:50%;display:inline-grid;place-items:center;font:700 10px var(--sys);font-style:normal;color:#fff}
.clb-list{display:flex;flex-direction:column;gap:10px;margin:0 16px}
.clb-team,.clb-mcard{padding:14px;border-radius:18px;background:var(--card)}
.clb-th{display:flex;align-items:center;justify-content:space-between;gap:10px}.clb-th b{font:700 16px var(--sysd);min-width:0}
.clb-pill{flex:0 0 auto;padding:3px 10px;border-radius:10px;background:color-mix(in srgb,var(--c) 20%,transparent);color:var(--c);font:600 12px/18px var(--sys)}
.clb-where{margin:6px 0 10px;font-size:14px;color:var(--ink2)}
.clb-fine{margin:-4px 0 10px;font-size:12px;color:var(--ink3)}
.clb-prog{display:flex;align-items:center;gap:4px}.clb-prog i{flex:1;height:6px;border-radius:3px;background:#3A3A3C}.clb-prog i.on{background:#12B886}.clb-prog i.cur{background:#0A84FF}
.clb-prog span{margin-left:6px;font:600 12px var(--sys);color:var(--ink3);font-variant-numeric:tabular-nums}
.clb-mems{margin-top:10px}.clb-mems summary{cursor:pointer;font-size:13px;color:var(--ink3);padding:4px 0;list-style:none}.clb-mems summary::before{content:"▸ ";}.clb-mems[open] summary::before{content:"▾ "}
.clb-mrow,.clb-arow{display:flex;align-items:center;gap:10px;width:100%;padding:9px 0;border:0;background:none;color:inherit;text-align:left;font:inherit;cursor:pointer}
.clb-mrow+.clb-mrow,.clb-arow+.clb-arow{box-shadow:inset 0 1px 0 #2C2C2E}
.clb-mrow>svg{color:#636366;flex:0 0 auto}
.clb-av{flex:0 0 auto;width:34px;height:34px;border-radius:50%;background:#2C2C2E;display:grid;place-items:center;font:600 14px var(--sys);color:var(--ink2)}
.clb-mrow .tx,.clb-arow .tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:1px}
.clb-mrow .tx b,.clb-arow .tx b{font-size:15px;font-weight:600}.clb-mrow .tx b small{margin-left:6px;font-size:11px;font-weight:500;color:#FFD60A}
.clb-mrow .tx span,.clb-arow .tx span{font-size:12.5px;color:var(--ink3);overflow:hidden;text-overflow:ellipsis}
.clb-mrow em{font-style:normal}.clb-mrow em.off{color:#D58300}
.clb-acts{display:flex;gap:8px;margin-top:10px;flex-wrap:wrap}
.clb-btn{display:inline-flex;align-items:center;gap:5px;height:32px;padding:0 12px;border:0;border-radius:16px;background:#2C2C2E;color:var(--ink);font:500 13px var(--sys);cursor:pointer}
.clb-map{position:relative;margin:0 16px 12px;height:330px;border-radius:22px;overflow:hidden;background:#101318}
.clb-map .gameplay-map{width:100%;height:100%;display:block}
.clb-map .gameplay-pin text{font-size:11px}
.clb-tm{cursor:pointer}.clb-tm text{font:700 14px var(--sys);fill:#fff;pointer-events:none}.clb-tm:not(.on){opacity:.85}
.clb-live{position:absolute;left:10px;top:10px;display:flex;align-items:center;gap:6px;padding:5px 10px;border-radius:12px;background:rgba(0,0,0,.6);font-size:12px;color:#fff;backdrop-filter:blur(12px);-webkit-backdrop-filter:blur(12px)}
.clb-live i{width:7px;height:7px;border-radius:50%;background:#30D158;animation:clb-pulse 1.6s infinite}
@keyframes clb-pulse{50%{opacity:.35}}
.clb-mcard{margin:0 16px}
.clb-map.off{display:grid;place-items:center;height:260px;background:#141416}
.clb-off{display:flex;flex-direction:column;align-items:center;gap:8px;padding:24px;text-align:center;color:var(--ink3)}.clb-off b{color:var(--ink);font-size:16px}.clb-off span{font-size:13px;line-height:1.5}
.clb-priv{display:flex;gap:6px;margin:14px 16px 0;font-size:12px;line-height:1.5;color:var(--ink3)}.clb-priv svg{flex:0 0 auto;margin-top:2px}
.clb-q{margin:0 16px 10px;padding:14px;border-radius:18px;background:var(--card);display:flex;flex-direction:column;gap:4px}
.clb-q small{font-size:12px;color:var(--ink3)}.clb-q b{font:700 16px/1.4 var(--sysd)}.clb-q span{font-size:13px;color:#12B886}
.clb-sum{display:grid;grid-template-columns:repeat(auto-fit,minmax(0,1fr));gap:8px;margin:0 16px 12px}
.clb-sum div{padding:10px 6px;border-radius:14px;background:var(--card);text-align:center}.clb-sum b{display:block;font:700 20px var(--sysd);font-variant-numeric:tabular-nums}.clb-sum b.ok{color:#12B886}.clb-sum b.bad{color:#E5484D}
.clb-sum span{font-size:12px;color:var(--ink3)}
.clb-ag{margin:0 16px 10px;padding:4px 14px;border-radius:18px;background:var(--card)}
.clb-agh{display:flex;justify-content:space-between;gap:8px;padding:10px 0 4px;font:600 13px var(--sys);color:var(--ink2)}.clb-agh span{font-weight:400;color:var(--ink3)}
.clb-ag .clb-agh:only-child{padding-bottom:10px}
.clb-arow .rt,.clb-srow .rt{flex:0 0 auto;display:flex;flex-direction:column;align-items:flex-end;gap:2px}.clb-arow .rt small,.clb-srow .rt small{font-size:11.5px;color:var(--ink3);font-variant-numeric:tabular-nums}
.clb-mk{display:inline-flex;align-items:center;gap:3px;font:600 12.5px var(--sys)}.clb-mk.ok{color:#12B886}.clb-mk.bad{color:#E5484D}.clb-mk.sub{color:var(--ink2)}.clb-mk.none{color:var(--ink3);font-weight:400}
.clb-sheet .clb-sum{margin:4px 16px 4px}.clb-sheet .clb-sum div{background:#2A2A2C}
.clb-lab{margin:18px 16px 8px;font-size:12px;color:var(--ink3)}
.clb-card{margin:0 16px;padding:0 14px;border-radius:16px;background:#2A2A2C}
.clb-srow{display:flex;align-items:center;gap:10px;padding:11px 0}.clb-srow+.clb-srow{box-shadow:inset 0 1px 0 #3A3A3C}
.clb-srow .no{flex:0 0 auto;width:24px;height:24px;border-radius:7px;background:#3A3A3C;display:grid;place-items:center;font:700 12px var(--sys);color:var(--ink3)}.clb-srow .no.on{background:#12B886;color:#fff}
.clb-srow .tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:2px}.clb-srow .tx b{font-size:15px;font-weight:600}.clb-srow .tx span{font-size:12.5px;color:var(--ink3)}.clb-srow .tx span.dim{color:#12B886}
.clb-sheet .clb-priv{margin-bottom:16px}
.clb-mx{padding:10px 0 12px}.clb-card.clb-mx{padding:12px 14px}.clb-mems .clb-mx{box-shadow:inset 0 -1px 0 #2C2C2E}
@media (prefers-reduced-motion:reduce){.clb-live i{animation:none}}
`;
  document.head.appendChild(st);
})(window.Proto);
