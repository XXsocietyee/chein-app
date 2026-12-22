/* studio2-test · 试玩: the author plays their own story before submitting it.
   Spec: handoff/ui2-1222/studio2-phones.html §C (1 full run · 2 after a hint · 3 end report).
   The author sees what a player sees (the mini-program play page on black, white 提交, 线索册, hints, 解谜分).
   Only two things are added: the slim test bar under the status bar and 回到编辑 at the bottom.
   A test run stays on this page: no progress, points, check-ins or location leave it.
   Walking distance comes from zz-studio2-shared.js, the same function as the editor's story flow.
   The phone's position opens nothing: the map shows the way and the distance, and a chapter with a 现场问题 is passed by
   answering it, on the spot or from the material behind 去不了现场. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const PG = 'studio2-test';

  Object.assign(P.stateNames, { gate: '出发前', 'gate-site': '出发前 · 现场问题', away: '去不了现场', duo: '两人谜题', echo: '记得选择', walking: '模拟走过去', quiz: '谜题', wrong: '答错', hint: '看过提示', solved: '答对了', report: '试玩结束', 'report-ways': '试玩结束 · 另一条路没走', 'report-clean': '试玩结束 · 没有要补的', empty: '空故事', loading: '加载中', error: '读取失败' });
  P.parents[PG] = 'studio2-editor';

  /* ---------------- the draft (same shape as Studio2Draft; original fiction) ---------------- */
  const T = (x, s) => ({ text: { style: s || 'body', runs: [{ text: x }] } });
  const draft = (clean, long) => ({
    id: 'd1', title: '雨夜的来信',
    chapters: [
      { id: 'c1', title: '外滩源', place: { name: '外滩源 33 号', address: '中山东一路 33 号', latitude: 31.2428, longitude: 121.4893, radius: 50, x: 448, y: 300 },
        blocks: [{ placeGate: {} }, T('雨停的时候，你在外滩源 33 号门口捡到一封没有署名的信。'), { image: { file: 'rain.jpg', caption: '' } },
          { puzzle: { kind: 'text', question: '海关大楼的钟，三点会敲几下？', answers: ['3', '三', '三下'], options: [], hints: ['站到马路对面，再数一次。', '钟声和时间一样多。'] } }] },
      { id: 'c2', title: '钟楼下', place: { name: '海关大楼', address: '中山东一路 13 号', latitude: 31.2377, longitude: 121.4906, radius: 50, x: 462, y: 650 },
        blocks: [{ placeGate: {} }, T('信封里只有一张旧船票，背面用铅笔写着：中山东一路 13 号。'), { clue: { title: '旧船票', body: '背面：中山东一路 13 号' } },
          { site: { question: '楼顶的大钟有几面？', answers: ['4', '四', '四面'], evidence: '江海关旧照：塔楼东南西北各有一面钟。', hints: ['绕着楼走半圈，数一数钟面。', '东南西北各一面。'] } },
          T('你抬头的时候，钟正好敲响。')].concat(long ? [{ fork: [{ label: '走进咖啡馆', chapterID: 'c3' }, { label: '沿江继续走', chapterID: 'c4' }], meet: 'c5' }] : []) },
      { id: 'c3', title: '靠窗的位子', place: { name: '圆明园路', address: '近北京东路', latitude: 31.2425, longitude: 121.4878, radius: 30, x: 408, y: 352 },
        blocks: [{ placeGate: {} }, T('二楼靠窗的位子上，有人留了一杯还温着的茶。'), { dialogue: { speaker: '服务生', line: '他说你会来的。' } },
          { partners: { question: '他几点离开的？', first: '怀表停在三点整。', second: '账单背面写着：这只表快十分钟。', answers: ['两点五十'], options: ['三点', '两点五十', '三点十分'], hints: ['把两个人看到的合在一起算。'] } }] },
      clean
        ? { id: 'c4', title: '外白渡桥', place: { name: '外白渡桥', address: '中山东一路、北苏州路口', latitude: 31.2449, longitude: 121.4904, radius: 50, x: 492, y: 206 },
          blocks: [{ placeGate: {} }, T('桥上的风很大。信的最后一行，终于看清了：谢谢你走完这一路。')] }
        : { id: 'c4', title: '外白渡桥', place: null, blocks: [T('')] },
    ].concat(long ? [{ id: 'c5', title: '天亮以后', place: { name: '外滩源 33 号', address: '中山东一路 33 号', latitude: 31.2428, longitude: 121.4893, radius: 50, x: 448, y: 300 },
      blocks: [T('天亮了，信封上多了一行字。'), { echo: { source: 'c2', lines: ['「那只表，替我收着。」', '「桥上的风，和那年一样大。」'] } }] }] : []),
  });
  const MEDIA = { 'rain.jpg': 'assets/shanghai-slice.jpg' };

  /* ---------------- engine (ported 1:1 to Studio2TestEngine.swift) ---------------- */
  const E = {};
  E.POINTS = 100; E.HINT_COST = 10; // the play page: 当前最高 100 → 90 after a hint
  E.START = 320; // metres from the simulated start to chapter 1; a test never reads the real location
  E.WALK = 80; // metres a minute
  const FW = (s) => s.replace(/[\uFF01-\uFF5E]/g, (c) => String.fromCharCode(c.charCodeAt(0) - 0xFEE0)).replace(/\u3000/g, ' ');
  E.norm = (s) => FW(String(s || '')).trim().replace(/\s+/g, ' ').toLowerCase();
  E.check = (pz, v) => { const n = E.norm(v); return !!n && pz.answers.some((a) => E.norm(a) === n); };
  E.maxPoints = (hints) => Math.max(0, E.POINTS - E.HINT_COST * hints);
  E.metres = (a, b) => P.s2walk.metres(a, b); // walking metres, shared with the editor's story flow (zz-studio2-shared.js)
  const kind = (b) => Object.keys(b)[0];
  const textOf = (b) => { const k = kind(b); if (k === 'text') return b.text.runs.map((r) => r.text).join(''); if (k === 'dialogue') return b.dialogue.line; if (k === 'clue') return b.clue.body; return ''; };
  /* what the player answers in a chapter: a puzzle, the question on the spot, or the two-player puzzle, in one shape */
  const ASK = ['puzzle', 'site', 'partners'];
  const askAt = (c) => c.blocks.findIndex((x) => ASK.includes(kind(x)));
  E.puzzle = (c) => {
    const b = c.blocks[askAt(c)]; if (!b) return null;
    if (b.site) return { ...b.site, kind: 'text', options: [], site: true };
    if (b.partners) return { ...b.partners, kind: 'choice', duo: true };
    return b.puzzle;
  };
  /* text before the question is the chapter, text after it is the answer to getting it right */
  E.before = (c) => { const i = askAt(c); return i < 0 ? c.blocks : c.blocks.slice(0, i); };
  E.after = (c) => { const i = askAt(c); return i < 0 ? [] : c.blocks.slice(i + 1); };
  E.ways = (d) => P.s2ways(d.chapters.map((c) => { const b = c.blocks.find((x) => kind(x) === 'fork'); return { id: c.id, fork: b ? { to: b.fork.map((o) => o.chapterID), meet: b.meet || '' } : null }; }));
  E.fork = (c) => { const b = c.blocks.find((x) => kind(x) === 'fork'); return b ? b.fork : null; };
  E.hasText = (c) => c.blocks.some((b) => textOf(b).trim());
  E.next = (d, i) => E.ways(d).next(i);
  E.problems = (d) => {
    const seen = new Set(), q = d.chapters.length ? [0] : [];
    while (q.length) { const i = q.shift(); if (seen.has(i)) continue; seen.add(i); E.next(d, i).forEach((j) => q.push(j)); }
    const side = E.ways(d).side;
    return d.chapters.map((c, i) => {
      const p = [], z = E.puzzle(c), f = E.fork(c);
      if (!c.place) p.push('noPlace');
      if (!E.hasText(c)) p.push('noText');
      if (z && !z.question.trim()) p.push('puzzleNoQuestion');
      if (z && z.site && !(z.evidence || '').trim()) p.push('siteNoEvidence');
      if (z && z.duo && !(z.first.trim() && z.second.trim())) p.push('duoNoHalf');
      if (c.blocks.some((b) => b.echo && b.echo.lines.some((x) => !x.trim()))) p.push('echoEmpty');
      if (z && (z.kind === 'text' || z.kind === 'choice') && !z.answers.some((a) => a.trim())) p.push('puzzleNoAnswer');
      if (f && f.some((x) => !x.chapterID || !d.chapters.some((c2) => c2.id === x.chapterID))) p.push('forkNowhere');
      const to = f ? f.map((x) => d.chapters.findIndex((c2) => c2.id === x.chapterID)) : [];
      if (f && !p.includes('forkNowhere') && (to.some((j) => j <= i) || to[0] === to[1])) p.push('forkBack');
      if (f && side[i]) p.push('forkInWay');
      if (!f && side[i] && c.blocks.some((b) => b.echo)) p.push('echoInWay');
      if (!seen.has(i)) p.push('unreachable');
      return { index: i, id: c.id, kinds: p };
    }).filter((x) => x.kinds.length);
  };
  E.LABEL = { noPlace: '没有选地点', noText: '正文没写完', puzzleNoQuestion: '谜题没有问题', puzzleNoAnswer: '谜题没有答案', siteNoEvidence: '去不了的人没有资料看', duoNoHalf: '两人谜题缺一半线索', echoEmpty: '记得选择没写完', forkNowhere: '分支没有去处', forkBack: '两条路要去后面不同的章', forkInWay: '分支里不能再分支', echoInWay: '记得选择要放到会合以后', unreachable: '没有路走到这一章' };
  E.start = (d, at) => { const r = { d, idx: 0, from: null, done: [], how: null, phase: 'gate', dist: 0, input: '', wrongNow: false, shown: false, clues: [], picks: {} }; if (!d.chapters.length) { r.phase = 'empty'; return r; } E.enter(r, at || 0, null); return r; };
  E.blocked = (r, i) => E.problems(r.d).some((p) => p.index === i && p.kinds.some((k) => k !== 'unreachable' && k !== 'noPlace'));
  E.enter = (r, i, fromPlace) => {
    const c = r.d.chapters[i];
    r.idx = i; r.input = ''; r.wrongNow = false; r.shown = false; r.how = { hints: 0, wrong: 0, unchecked: false, picked: null, away: false };
    r.leg = c.place ? (fromPlace ? E.metres(fromPlace, c.place) : E.START) : 0;
    if (E.blocked(r, i)) { r.phase = 'report'; return; }
    r.phase = c.place ? 'gate' : 'story';
    r.dist = r.leg;
  };
  E.arrive = (r) => { r.dist = 0; r.phase = 'story'; r.d.chapters[r.idx].blocks.forEach((b) => { if (kind(b) === 'clue' && !r.clues.some((x) => x.title === b.clue.title)) r.clues.push(b.clue); }); };
  E.away = (r) => { if (r.phase === 'gate') E.arrive(r); r.how.away = true; }; // 去不了现场: the same question, with the material to read
  E.hint = (r) => { const z = E.puzzle(r.d.chapters[r.idx]); if (z && r.how.hints < z.hints.length) r.how.hints += 1; };
  E.submit = (r, v) => { const z = E.puzzle(r.d.chapters[r.idx]); r.input = v; if (E.check(z, v)) { r.wrongNow = false; r.phase = 'solved'; return true; } r.how.wrong += 1; r.wrongNow = true; return false; };
  E.markPassed = (r) => { r.how.unchecked = true; r.phase = 'solved'; };
  E.finish = (r) => { const c = r.d.chapters[r.idx]; const z = E.puzzle(c); r.done = r.done.filter((x) => x.id !== c.id); r.done.push({ id: c.id, index: r.idx, puzzle: !!z, hints: r.how.hints, wrong: r.how.wrong, unchecked: r.how.unchecked, away: r.how.away, points: z && !r.how.unchecked ? E.maxPoints(r.how.hints) : 0, leg: r.leg, minutes: E.minutes(c, r.leg) }); };
  E.go = (r, choice) => { // leave the current chapter: the fork's choice, or the next one
    E.finish(r);
    const c = r.d.chapters[r.idx], f = E.fork(c);
    if (f) r.picks[c.id] = choice;
    const nx = f ? r.d.chapters.findIndex((x) => x.id === (f[choice] || {}).chapterID) : (E.next(r.d, r.idx).concat(-1))[0];
    if (nx < 0 || nx >= r.d.chapters.length) { r.phase = 'report'; return; }
    E.enter(r, nx, c.place || r.from); if (c.place) r.from = c.place;
  };
  E.jump = (r, i) => { const prev = i > 0 ? r.d.chapters.slice(0, i).reverse().find((c) => c.place) : null; E.enter(r, i, prev ? prev.place : null); };
  E.minutes = (c, leg) => Math.max(1, Math.ceil(leg / E.WALK + c.blocks.reduce((n, b) => n + textOf(b).length, 0) / 300 + (E.puzzle(c) ? 3 : 0)));
  E.report = (r) => {
    // the story's walk from its chapters' places: the same number the editor's story flow shows
    return { passed: r.done.length, total: r.d.chapters.length, km: P.s2walk.km(r.d.chapters.map((c) => c.place)), minutes: r.done.reduce((n, x) => n + x.minutes, 0), problems: E.problems(r.d), done: r.done, other: E.other(r) };
  };
  /* one run takes one way at a fork: the chapters of the other way that nobody has walked yet */
  E.other = (r) => { const w = E.ways(r.d).side, bad = new Set(E.problems(r.d).map((p) => p.index)); return r.d.chapters.map((c, i) => i).filter((i) => w[i] && !bad.has(i) && !r.done.some((x) => x.index === i)); };
  E.howText = (x) => (x.away ? '没去现场 · ' : '') + E.how1(x);
  E.how1 = (x) => x.unchecked ? '标记通过 · 未核对' : !x.puzzle ? '没有谜题' : x.hints ? `看了 ${x.hints} 条提示` : x.wrong ? `答错 ${x.wrong} 次` : '一次答对';
  P.s2test = E;

  /* runs for each review state */
  function runFor(state, params) {
    const clean = state === 'report-clean';
    const d = state === 'empty' ? { id: 'd0', title: '', chapters: [] } : draft(clean || state === 'echo' || state === 'report-ways', state === 'echo' || state === 'report-ways');
    const at = Math.max(0, d.chapters.findIndex((c) => c.id === (params && params.chapterID)));
    const r = E.start(d, at);
    if (['loading', 'error', 'empty'].includes(state)) { r.phase = state; return r; }
    if (state === 'walking') r.autoWalk = true;
    if (['quiz', 'wrong', 'solved'].includes(state)) E.arrive(r);
    if (state === 'wrong') E.submit(r, '5');
    if (state === 'solved') E.submit(r, '3');
    if (['gate-site', 'away', 'duo', 'echo'].includes(state)) { E.arrive(r); E.submit(r, '3'); E.go(r); }
    if (state === 'away') E.away(r);
    if (state === 'duo' || state === 'echo') { E.arrive(r); E.submit(r, '4'); E.go(r, 0); E.arrive(r); }
    if (state === 'echo') { E.submit(r, '两点五十'); E.go(r); E.arrive(r); }
    if (state === 'hint') { E.arrive(r); E.submit(r, '3'); E.go(r); E.arrive(r); E.hint(r); r.input = '四面'; }
    if (state === 'report' || state === 'report-ways' || clean) {
      while (r.phase !== 'report') {
        if (r.phase === 'gate') E.arrive(r);
        const z = E.puzzle(r.d.chapters[r.idx]);
        if (z) { if (r.idx === 1) E.hint(r); E.submit(r, z.answers[0]); }
        E.go(r, 0);
      }
    }
    return r;
  }

  /* ---------------- map: the street grid around the Bund, grey on black (from the spec) ---------------- */
  function bund() {
    const c = { land: '#161618', bl: '#202023', st: '#34343a', st2: '#3c3c43', wa: '#0b0b0d', pk: '#1b1c1e', tx: '#8b8b92', hl: '#161618' };
    let s = 7; const R = () => (s = (s * 16807) % 2147483647) / 2147483647; let b = '';
    const X = [-60, 30, 120, 225, 325, 408, 478], Y = [250, 318, 372, 438, 505, 572, 640, 712, 790, 880, 1000, 1080];
    for (let i = 0; i < X.length - 1; i++) for (let j = 0; j < Y.length - 1; j++) { const x = X[i] + 9, y = Y[j] + 8, w = X[i + 1] - X[i] - 18, h = Y[j + 1] - Y[j] - 16; const n = 1 + Math.floor(R() * 3); let u = x; for (let k = 0; k < n; k++) { const ww = w / n - 3; const hh = h * (0.62 + R() * 0.38); b += `<rect x="${u.toFixed(0)}" y="${(y + (R() > 0.5 ? 0 : h - hh)).toFixed(0)}" width="${ww.toFixed(0)}" height="${hh.toFixed(0)}" rx="3"/>`; u += w / n; } }
    for (let i = 0; i < 9; i++) for (let j = 0; j < 4; j++) b += `<rect x="${-50 + i * 62}" y="${-20 + j * 48}" width="${(40 + R() * 14) | 0}" height="${(30 + R() * 9) | 0}" rx="3"/>`;
    const V = (x, w, y1 = 240, y2 = 1080) => `<path d="M${x} ${y1}V${y2}" stroke-width="${w}"/>`, H = (y, w, x2 = 484) => `<path d="M-80 ${y}H${x2}" stroke-width="${w}"/>`;
    const Tx = (t, x, y, r = 0, z = 11) => `<text x="${x}" y="${y}" font-size="${z}" ${r ? `transform="rotate(${r} ${x} ${y})"` : ''}>${t}</text>`, U = (t, x, y, z = 11) => [...t].map((ch, i) => Tx(ch, x, y + i * (z + 2.5), 0, z)).join(''), HH = (t, y, z = 11) => Tx(t, 366, y + 4, 0, z) + Tx(t, 172, y + 4, 0, z);
    return `<svg class="${PG}-m" viewBox="0 0 800 1000" xmlns="http://www.w3.org/2000/svg" style="background:${c.land}" aria-hidden="true"><g fill="${c.bl}">${b}</g>
<path d="M506 -40C540 60 556 140 536 214C520 262 512 300 516 360C520 470 522 640 508 780C500 880 470 980 460 1060H820V-40Z" fill="${c.wa}"/><path d="M-80 176C80 186 220 190 330 200C410 206 470 212 540 208V244C470 246 400 242 330 236C210 228 80 224 -80 214Z" fill="${c.wa}"/>
<path d="M496 262C506 262 512 300 514 344L494 346C490 320 488 280 496 262Z" fill="${c.pk}"/>
<g stroke="${c.st}" fill="none" stroke-linecap="round">${V(120, 13)}${V(225, 8)}${V(325, 8)}${V(408, 6, 250, 440)}${V(30, 7)}${H(318, 6, 470)}${H(372, 8)}${H(438, 6)}${H(505, 13)}${H(572, 7)}${H(640, 7)}${H(712, 8)}${H(790, 7)}${H(880, 20, 478)}
<path d="M-80 248C80 254 300 262 486 262" stroke-width="7"/><path d="M-80 160C100 168 300 178 494 192" stroke-width="7"/><path d="M325 -20V178M225 -20V172M120 -20V168" stroke-width="7"/>
<path d="M488 120L490 262C484 330 482 420 486 520C490 640 488 760 478 880L456 1040" stroke="${c.st2}" stroke-width="18"/></g>
<g fill="${c.tx}" font-family="-apple-system,PingFang SC,sans-serif" font-weight="500" text-anchor="middle" stroke="${c.hl}" stroke-width="3.5" paint-order="stroke">
${HH('北京东路', 372)}${HH('南京东路', 505, 12)}${HH('九江路', 572)}${HH('汉口路', 640)}${HH('福州路', 712)}${HH('广东路', 790)}${HH('延安东路', 880, 12)}${U('河南中路', 120, 410)}${U('四川中路', 325, 400)}${U('四川中路', 325, 745)}${U('江西中路', 225, 400)}${U('圆明园路', 408, 392, 10)}${U('中山东一路', 485, 392)}${U('中山东一路', 487, 720)}${Tx('北苏州路', 400, 190)}${Tx('苏州河', 395, 226, 2, 12)}${Tx('苏州河', 170, 212, 3, 12)}${U('黄浦江', 650, 420, 15)}${Tx('外白渡桥', 541, 196, 0, 10)}</g></svg>`;
  }

  /* ---------------- styles (spec §C .tst, scoped) ---------------- */
  const css = `
  .screen.${PG}-scr{background:#000;overflow:hidden}
  .${PG}{position:absolute;inset:0;background:#000;color:#fff;font-family:var(--sys);--k:1.25625}
  .${PG} button{font-family:inherit;transition:transform .16s cubic-bezier(.2,.8,.2,1);-webkit-tap-highlight-color:transparent}
  .${PG} button:active{transform:scale(.97)}
  .${PG} button:focus-visible,.${PG} [tabindex]:focus-visible{outline:2px solid #fff;outline-offset:2px}
  .${PG}-bar{position:absolute;left:14px;right:14px;top:54px;z-index:12;background:#1c1c1e;border-radius:21px;height:42px;display:flex;align-items:center;gap:10px;padding:0 10px 0 16px}
  .${PG}-bar .t{font-size:13px;font-weight:600;white-space:nowrap}
  .${PG}-bar .t small{color:#8e8e93;font-weight:400;font-size:12px;margin-left:5px}
  .${PG}-stp{margin-left:auto;display:flex;align-items:center;height:42px}
  .${PG}-stp button{border:0;background:none;padding:0 3px;height:42px;min-width:14px;display:flex;align-items:center;cursor:pointer}
  .${PG}-stp button:active{transform:none}
  .${PG}-stp i{display:block;width:8px;height:8px;border-radius:5px;background:#4a4a4d;transition:width .4s cubic-bezier(.2,.9,.25,1.1),background .3s}
  .${PG}-stp .on i{width:26px;background:#fff}.${PG}-stp .ok i{background:#fff}
  .${PG}-mapd{position:absolute;inset:0;overflow:hidden}
  .${PG}-lay{position:absolute;left:0;top:0;width:320px;height:460px;transform:scale(var(--k));transform-origin:0 0}
  .${PG}-m{position:absolute;width:800px;height:1000px}
  .${PG}-mapd:after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.72) 0,rgba(0,0,0,0) 24%,rgba(0,0,0,0) 42%,#000 69%)}
  .${PG}-goal{position:absolute;left:155px;top:240px;width:110px;height:110px;margin:-55px;border-radius:50%;background:rgba(255,255,255,.1);box-shadow:inset 0 0 0 1.5px rgba(255,255,255,.75);transition:box-shadow .3s,background .3s}
  .${PG}-goal:after{content:"";position:absolute;left:50%;top:50%;width:12px;height:12px;margin:-6px;border-radius:50%;background:#fff}
  .${PG}-goal.in{background:rgba(255,255,255,.28);box-shadow:inset 0 0 0 2px #fff,0 0 0 14px rgba(255,255,255,.08)}
  .${PG}-rt{position:absolute;left:0;top:0;width:320px;height:460px;pointer-events:none}
  .${PG}-me{position:absolute;width:26px;height:26px;margin:-13px;border-radius:50%;background:#333 url(assets/avatar.jpg) center/cover;box-shadow:0 0 0 2.5px #fff,0 4px 14px rgba(0,0,0,.5)}
  .${PG}-gt{position:absolute;left:0;right:0;bottom:0;z-index:5;padding:0 20px 112px}
  .${PG}-gt .d{font-size:68px;font-weight:700;letter-spacing:-.045em;line-height:1;font-variant-numeric:tabular-nums}
  .${PG}-gt .d small{font-size:22px;font-weight:600;letter-spacing:0;margin-left:5px;color:#c7c7cc}
  .${PG}-gt h4{font-size:19px;font-weight:700;margin:6px 0 0}
  .${PG}-gt p{color:#a1a1a6;font-size:14px;margin:2px 0 0}
  .${PG}-gt .no{border:0;background:none;color:#fff;font-size:14px;font-weight:600;text-decoration:underline;text-underline-offset:3px;padding:0;height:44px;margin-bottom:-14px;cursor:pointer}
  .${PG}-two{display:grid;grid-template-columns:1fr 1fr;gap:8px;margin:0 0 12px}
  .${PG}-two div{background:#26262a;border-radius:14px;padding:11px 13px;font-size:15px;line-height:1.5;color:#fff}
  .${PG}-two small,.${PG}-ev small{display:block;color:#a1a1a6;font-size:12px;margin-bottom:3px}
  .${PG}-ev{background:#26262a;border-radius:14px;padding:11px 13px;margin:0 0 12px;font-size:15px;line-height:1.55;color:#fff}
  .${PG}-cd .st0.echo{color:#fff}
  .${PG}-dk{position:absolute;left:14px;right:14px;bottom:30px;z-index:11;display:flex;gap:8px}
  .${PG}-dk:before{content:"";position:absolute;left:-14px;right:-14px;top:-44px;bottom:-30px;background:linear-gradient(180deg,rgba(14,14,15,0),#0e0e0f 46%);pointer-events:none}
  .${PG}-dk.bare:before{display:none}
  .${PG}-dk.blk:before{background:linear-gradient(180deg,rgba(0,0,0,0),#000 46%)}
  .${PG}-dk button{height:46px;border-radius:23px;border:0;background:#2c2c2e;color:#fff;position:relative;font-size:14.5px;font-weight:600;display:flex;align-items:center;justify-content:center;gap:6px;padding:0 16px;cursor:pointer;flex:0 0 auto}
  .${PG}-dk button.w{flex:1;background:#fff;color:#000}
  .${PG}-dk button[disabled]{opacity:.5}
  .${PG}-shp{position:absolute;left:0;right:0;top:106px;bottom:0;z-index:6;border-radius:28px 28px 0 0;background:#0e0e0f;padding:0 14px 120px;overflow-y:auto;scrollbar-width:none}
  .${PG}-shp::-webkit-scrollbar{display:none}
  .${PG}-shp .gr{width:34px;height:5px;border-radius:3px;background:#5a5a5e;margin:9px auto 0}
  .${PG}-shp .hh{display:flex;align-items:center;gap:10px;padding:12px 2px}
  .${PG}-shp .hh b{font-size:20px;font-weight:700}
  .${PG}-shp .hh button{margin-left:auto;border:0;color:#fff;background:#1c1c1e;border-radius:99px;font-size:12.5px;font-weight:600;padding:0 12px;height:32px;cursor:pointer}
  .${PG}-cd{background:#17171a;border-radius:20px;padding:15px}
  .${PG}-cd+.${PG}-cd{margin-top:10px}
  .${PG}-cd .st0{color:#b8b8bd;font-size:14.5px;line-height:1.65;margin:0 0 10px}
  .${PG}-cd .st0.heading{color:#fff;font-size:17px;font-weight:700}
  .${PG}-cd .st0.narration{font-style:italic}
  .${PG}-cd .say b{color:#fff;font-weight:600}
  .${PG}-cd .clue{display:flex;gap:10px;align-items:center;background:#26262a;border-radius:12px;padding:10px 12px;margin:0 0 10px;font-size:13.5px;color:#d6d6da}
  .${PG}-cd .clue b{color:#fff}
  .${PG}-cd img{display:block;width:100%;height:148px;border-radius:14px;object-fit:cover;margin:0 0 12px;background:#26262a}
  .${PG}-cd .q{font-size:17.5px;font-weight:700;line-height:1.4;margin:2px 0 12px}
  .${PG} input{width:100%;height:50px;border-radius:14px;border:0;background:#26262a;color:#fff;font:600 17px/1 var(--sys);padding:0 15px;outline:none;box-sizing:border-box}
  .${PG} input:focus{box-shadow:0 0 0 2px #fff}
  .${PG} input::placeholder{color:#7a7a80;font-weight:400}
  .${PG}-bad{color:#fff;font-size:13.5px;font-weight:600;margin-top:9px}
  .${PG}-hn{display:flex;justify-content:space-between;align-items:center;color:#a1a1a6;font-size:13px;margin-top:6px;min-height:32px}
  .${PG}-hn button{border:0;background:none;color:#fff;font-size:13px;font-weight:600;text-decoration:underline;text-underline-offset:3px;padding:0;height:32px;cursor:pointer}
  .${PG}-tip{background:#26262a;border-radius:12px;padding:9px 12px;font-size:13.5px;margin-top:8px;color:#d6d6da}
  .${PG}-opts{display:flex;flex-direction:column;gap:8px}
  .${PG}-opts button{height:48px;border-radius:14px;border:0;background:#26262a;color:#fff;font-size:15.5px;font-weight:600;text-align:left;padding:0 15px;cursor:pointer}
  .${PG}-opts button.sel{box-shadow:inset 0 0 0 2px #fff}
  .${PG}-ans{display:flex;align-items:center;gap:12px}
  .${PG}-ans svg{color:#8e8e93;flex:none}
  .${PG}-ans .tx{flex:1;min-width:0}.${PG}-ans .tx b{display:block;font-size:15px;font-weight:600}.${PG}-ans .tx small{color:#8e8e93;font-size:12.5px}
  .${PG}-ans .tx em{display:block;font-style:normal;font-size:15px;font-weight:600;margin-top:2px}
  .${PG}-ans button{border:0;background:#2c2c2e;color:#fff;border-radius:99px;padding:0 14px;height:34px;font-size:14px;font-weight:600;cursor:pointer}
  .${PG}-okk{text-align:center;padding:18px 0 8px}
  .${PG}-okk svg{width:74px;height:74px}
  .${PG}-okk svg circle,.${PG}-okk svg path{fill:none;stroke:#fff;stroke-width:4;stroke-linecap:round;stroke-linejoin:round}
  .${PG}-okk svg path{stroke-dasharray:60;animation:${PG}-dr .5s .15s cubic-bezier(.2,.8,.2,1) both}
  @keyframes ${PG}-dr{from{stroke-dashoffset:60}to{stroke-dashoffset:0}}
  .${PG}-okk h4{font-size:22px;font-weight:700;margin:10px 0 0}
  .${PG}-okk p{color:#a1a1a6;font-size:14.5px;margin:4px 0 0}.${PG}-okk p span{color:#fff;font-weight:700}
  .${PG}-fk{display:flex;flex-direction:column;gap:8px;margin-top:10px}
  .${PG}-fk button{height:50px;border-radius:25px;border:0;background:#fff;color:#000;font-size:15.5px;font-weight:600;cursor:pointer}
  .${PG}-fk button+button{background:#2c2c2e;color:#fff}
  .${PG}-rep{position:absolute;inset:0;padding:116px 16px 130px;overflow-y:auto;scrollbar-width:none}
  .${PG}-rep::-webkit-scrollbar{display:none}
  .${PG}-rep h3{font-size:34px;font-weight:800;letter-spacing:-.02em;line-height:1.12;margin:0}
  .${PG}-rep .trio{display:grid;grid-template-columns:repeat(3,auto);justify-content:space-between;margin:20px 0 6px;padding:0 2px}
  .${PG}-rep .trio b{display:block;font-size:34px;font-weight:700;letter-spacing:-.03em;line-height:1.1;font-variant-numeric:tabular-nums}
  .${PG}-rep .trio small{color:#8e8e93;font-size:12.5px}
  .${PG}-rep h5{font-size:19px;font-weight:700;margin:26px 2px 10px}
  .${PG}-rep .cc{background:#17171a;border-radius:20px;padding:2px 14px}
  .${PG}-rep .rw{display:grid;grid-template-columns:30px 1fr auto;align-items:center;gap:10px;padding:13px 0}
  .${PG}-rep .rw+.rw{border-top:1px solid #28282b}
  .${PG}-rep .nn{width:28px;height:28px;border-radius:50%;background:#fff;color:#000;font-size:13px;font-weight:700;display:flex;align-items:center;justify-content:center}
  .${PG}-rep .nn.w{background:none;color:#fff;box-shadow:inset 0 0 0 1.5px #6a6a6e}
  .${PG}-rep .rw b{font-size:15.5px;font-weight:600;display:block;line-height:1.3}.${PG}-rep .rw small{color:#8e8e93;font-size:12.5px}
  .${PG}-rep .rw button{border:0;color:#fff;font-size:14px;font-weight:600;background:#2c2c2e;border-radius:99px;padding:0 13px;height:32px;cursor:pointer}
  .${PG}-rep .rw em{font-style:normal;color:#8e8e93;font-size:13px;font-variant-numeric:tabular-nums}
  .${PG}-st{position:absolute;left:0;right:0;top:106px;bottom:0;display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center;padding:0 32px 140px}
  .${PG}-st b{font-size:22px;font-weight:700}.${PG}-st p{color:#a1a1a6;font-size:14.5px;margin:6px 0 0}
  .${PG}-sk{position:absolute;left:14px;right:14px;top:106px}
  .${PG}-sk i{display:block;border-radius:20px;background:linear-gradient(90deg,#17171a 30%,#232327 50%,#17171a 70%);background-size:300% 100%;animation:${PG}-sh 1.4s linear infinite;margin-bottom:10px}
  @keyframes ${PG}-sh{from{background-position:100% 0}to{background-position:-200% 0}}
  .${PG}-clues{padding:0 16px}.${PG}-clues .it{background:rgba(255,255,255,.06);border-radius:14px;padding:12px 14px;margin-top:8px}.${PG}-clues .it b{display:block}.${PG}-clues .it small{color:#a1a1a6}
  .${PG}-sr{position:absolute;width:1px;height:1px;overflow:hidden;clip:rect(0 0 0 0)}
  .reduce-motion .${PG} *{animation:none!important}`;
  { const st = document.createElement('style'); st.textContent = css; document.head.appendChild(st); }

  /* ---------------- view ---------------- */
  const I = (n, s) => P.icon(n, s || 18);
  const SVG = { pen: '<path d="M4 20l1-4L16.5 4.5l3 3L8 19z"/>', walk: '<circle cx="13" cy="4.5" r="1.8"/><path d="M12.5 9L10 14l3.5 2.5L14 21M10 14l-3 6M12.5 9l-4 2v3M12.5 9l2.5 3 3 .8"/>', eye: '<path d="M2.5 12S6 5.5 12 5.5 21.5 12 21.5 12 18 18.5 12 18.5 2.5 12 2.5 12z"/><circle cx="12" cy="12" r="2.8"/>', clue: '<path d="M6 3.5h9l3.5 3.5V20.5H6z"/><path d="M9 11h6M9 15h4"/>' };
  const ic = (n, s) => `<svg width="${s || 18}" height="${s || 18}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${SVG[n]}</svg>`;
  const ZH = ['零', '一', '两', '三', '四', '五', '六', '七', '八', '九', '十'];
  const nameOf = (c, i) => c.title || (c.place && c.place.name) || `第 ${i + 1} 章`;
  const editBtn = `<button data-t="edit">${ic('pen')}回到编辑</button>`;

  function bar(r) {
    const ended = r.phase === 'report';
    const n = r.d.chapters.length;
    const dots = r.d.chapters.map((c, i) => { const ok = r.done.some((x) => x.index === i); const on = !ended && i === r.idx && !['loading', 'error', 'empty'].includes(r.phase); return `<button class="${on ? 'on' : ok ? 'ok' : ''}" data-t="jump" data-i="${i}" aria-label="第 ${i + 1} 章 · ${esc(nameOf(c, i))}${on ? ' · 当前' : ok ? ' · 走过' : ''}"${on ? ' aria-current="step"' : ''}><i></i></button>`; }).join('');
    return `<div class="${PG}-bar" role="toolbar" aria-label="试玩"><span class="t">试玩<small>${ended ? '已结束' : '不计分'}</small></span>${n && !['loading', 'error'].includes(r.phase) ? `<div class="${PG}-stp" aria-label="章节">${dots}</div>` : ''}</div>`;
  }
  function gate(r) {
    const c = r.d.chapters[r.idx], p = c.place;
    const lay = `<div class="${PG}-lay"><div style="position:absolute;left:${155 - p.x}px;top:${240 - p.y}px">${bund()}</div><svg class="${PG}-rt" viewBox="0 0 320 460" aria-hidden="true"><path d="M80 392 C70 340 118 330 126 296 S150 262 155 240" fill="none" stroke="#fff" stroke-width="3" stroke-dasharray="1 8" stroke-linecap="round"/></svg><div class="${PG}-goal"></div><div class="${PG}-me"></div></div>`;
    return `<div class="${PG}-mapd">${lay}</div>
      <div class="${PG}-gt"><div class="d" aria-hidden="true"><span class="${PG}-mt">${r.dist}</span><small>米</small></div><h4>走到${esc(p.name)}</h4><p>${E.puzzle(c) && E.puzzle(c).site ? '到了，回答现场的问题' : '到了往下读'}</p><button class="no" data-t="away">${E.puzzle(c) && E.puzzle(c).site ? '去不了现场' : '不走了，直接读'}</button></div>
      <div class="${PG}-sr" aria-live="polite" data-live>还有 ${r.dist} 米</div>
      <div class="${PG}-dk bare">${editBtn}<button class="w" data-t="go">${ic('walk')}模拟走过去</button></div>`;
  }
  function blocksHtml(list, r) {
    return list.map((b) => {
      const k = Object.keys(b)[0], v = b[k];
      if (k === 'text') { const t = v.runs.map((x) => esc(x.text)).join(''); return t.trim() ? `<p class="st0 ${v.style}">${t}</p>` : ''; }
      if (k === 'dialogue') return `<p class="st0 say"><b>${esc(v.speaker)}</b>：${esc(v.line)}</p>`;
      if (k === 'clue') return `<div class="clue">${ic('clue', 16)}<span><b>${esc(v.title)}</b> · 已放进线索册</span></div>`;
      if (k === 'image') return `<img src="${MEDIA[v.file] || ''}" alt="${esc(v.caption || '')}">`;
      if (k === 'echo') { // only the way that was taken; after a jump past the fork the author sees both
        const n = r.picks[v.source];
        return (n === undefined ? v.lines : [v.lines[n]]).map((x) => `<p class="st0 echo">${esc(x)}</p>`).join('');
      }
      return '';
    }).join('');
  }
  function hintsHtml(z, r) {
    if (!z.hints.length) return `<div class="${PG}-hn"><span></span><span>当前最高 ${E.maxPoints(0)} 解谜分</span></div>`;
    const more = r.how.hints < z.hints.length;
    return `<div class="${PG}-hn">${more ? `<button data-t="tip">${r.how.hints ? '再看一条' : '看提示'}</button>` : '<span>提示看完了</span>'}<span>当前最高 ${E.maxPoints(r.how.hints)} 解谜分</span></div>${z.hints.slice(0, r.how.hints).map((h) => `<div class="${PG}-tip">${esc(h)}</div>`).join('')}`;
  }
  function story(r) {
    const c = r.d.chapters[r.idx], z = E.puzzle(c), f = E.fork(c);
    let card = `<div class="${PG}-cd">${blocksHtml(E.before(c), r)}`, more = '', right;
    if (z && (z.kind === 'text' || z.kind === 'choice')) {
      if (z.duo) card += `<div class="${PG}-two"><div><small>第一个人看到</small>${esc(z.first)}</div><div><small>第二个人看到</small>${esc(z.second)}</div></div>`;
      if (z.site && r.how.away) card += `<div class="${PG}-ev"><small>去不了现场的资料</small>${esc(z.evidence)}</div>`;
      card += `<div class="q">${esc(z.question)}</div>`;
      card += z.kind === 'choice'
        ? `<div class="${PG}-opts" role="radiogroup" aria-label="选项">${z.options.map((o) => `<button role="radio" aria-checked="${r.input === o}" class="${r.input === o ? 'sel' : ''}" data-t="opt" data-v="${esc(o)}">${esc(o)}</button>`).join('')}</div>`
        : `<input aria-label="答案" placeholder="输入答案" autocomplete="off" enterkeyhint="done" value="${esc(r.input)}">`;
      if (r.wrongNow) card += `<div class="${PG}-bad" role="alert">不对，再想想</div>`;
      card += hintsHtml(z, r);
      if (z.site && !r.how.away) card += `<div class="${PG}-hn" style="margin-top:0"><button data-t="away">去不了现场</button></div>`;
      more = `<div class="${PG}-cd ${PG}-ans">${ic('eye', 22)}<div class="tx"><b>答案</b>${r.shown ? `<em>${z.answers.map(esc).join(' · ')}</em>` : '<small>只在试玩时能看</small>'}</div><button data-t="show" aria-expanded="${r.shown}">${r.shown ? '隐藏' : '显示'}</button></div>`;
      right = `<button class="w" data-t="sub">提交</button>`;
    } else if (z) { // photo · scan: cannot be judged in a test
      card += `<div class="q">${esc(z.question)}</div><div class="${PG}-hn"><span>${z.kind === 'photo' ? '拍照' : '扫码'}题试玩时没法判断</span></div>`;
      right = `<button class="w" data-t="mark">标记为通过</button>`;
    } else if (f) {
      more = `<div class="${PG}-fk">${f.map((x, i) => `<button data-t="fork" data-i="${i}">${esc(x.label || '选项 ' + (i + 1))}</button>`).join('')}</div>`;
      right = '';
    } else right = `<button class="w" data-t="next">${E.next(r.d, r.idx).length ? '下一章' : '看结果'}</button>`;
    card += '</div>';
    return `<div class="${PG}-shp"><div class="gr"></div><div class="hh"><b>${esc(nameOf(c, r.idx))}</b><button data-sheet="clues" aria-label="线索册，${r.clues.length} 条">线索册</button></div>${card}${more}</div>
      <div class="${PG}-dk">${editBtn}${right}</div>`;
  }
  function solved(r) {
    const c = r.d.chapters[r.idx], z = E.puzzle(c), f = E.fork(c);
    const said = blocksHtml(E.after(c), r);
    const pts = r.how.unchecked ? '<p>标记通过 · 未核对</p>' : `<p><span>+${E.maxPoints(r.how.hints)}</span> 解谜分</p>`;
    const fork = f ? `<div class="${PG}-fk">${f.map((x, i) => `<button data-t="fork" data-i="${i}">${esc(x.label || '选项 ' + (i + 1))}</button>`).join('')}</div>` : '';
    return `<div class="${PG}-shp"><div class="gr"></div><div class="hh"><b>${esc(nameOf(c, r.idx))}</b><button data-sheet="clues" aria-label="线索册，${r.clues.length} 条">线索册</button></div>
      <div class="${PG}-cd ${PG}-okk" role="status"><svg viewBox="0 0 74 74" aria-hidden="true"><circle cx="37" cy="37" r="32"/><path d="M23 38l10 10 19-21"/></svg><h4>${z ? '答对了' : '读完了'}</h4>${z ? pts : ''}</div>${said ? `<div class="${PG}-cd">${said}</div>` : ''}${fork}</div>
      <div class="${PG}-dk">${editBtn}${f ? '' : `<button class="w" data-t="next">${E.next(r.d, r.idx).length ? '下一章' : '看结果'}</button>`}</div>`;
  }
  function report(r) {
    const R = E.report(r), k = new Set(R.problems.map((p) => p.index)).size;
    const head = k ? `还差${k <= 10 ? ZH[k] : ' ' + k + ' '}章<br>就能提交` : R.other.length ? '还有一条路<br>没走过' : '都走通了<br>可以提交';
    const ways = E.ways(r.d).side;
    const way = R.other.map((i, n) => { const c = r.d.chapters[i], f = E.fork(r.d.chapters[ways[i].fork])[ways[i].way]; const first = n === 0 || ways[R.other[n - 1]].fork !== ways[i].fork; return `<div class="rw"><span class="nn w">${i + 1}</span><div><b>${esc(nameOf(c, i))}</b><small>选「${esc(f.label)}」才会到</small></div>${first ? `<button data-t="way" data-i="${i}" aria-label="去走第 ${i + 1} 章">去走</button>` : ''}</div>`; }).join('');
    const fix = R.problems.map((p) => { const c = r.d.chapters[p.index]; return `<div class="rw"><span class="nn w">${p.index + 1}</span><div><b>${esc(nameOf(c, p.index))}</b><small>${p.kinds.map((x) => E.LABEL[x]).join('，')}</small></div><button data-t="fix" data-id="${esc(c.id)}" aria-label="去补第 ${p.index + 1} 章">去补</button></div>`; }).join('');
    const ok = R.done.map((x) => { const c = r.d.chapters[x.index]; return `<div class="rw"><span class="nn">${x.index + 1}</span><div><b>${esc(nameOf(c, x.index))}</b><small>${E.howText(x)}</small></div><em>${x.minutes} 分钟</em></div>`; }).join('');
    return `<div class="${PG}-rep"><h3>${head}</h3>
      <div class="trio"><div><b>${R.passed} / ${R.total}</b><small>章节走通</small></div><div><b>${R.km}</b><small>公里路线</small></div><div><b>${R.minutes}</b><small>分钟</small></div></div>
      ${fix ? `<h5>要补的</h5><div class="cc">${fix}</div>` : ''}${way ? `<h5>没走过的路</h5><div class="cc">${way}</div>` : ''}${ok ? `<h5>走通的</h5><div class="cc">${ok}</div>` : ''}</div>
      <div class="${PG}-dk blk"><button data-t="re">再玩一遍</button>${k ? '<button class="w" data-t="edit">回到编辑</button>' : R.other.length ? `<button class="w" data-t="way" data-i="${R.other[0]}">走另一条路</button>` : '<button class="w" data-t="publish">去发布</button>'}</div>`;
  }
  function view(r) {
    let body;
    if (r.phase === 'loading') body = `<div class="${PG}-sk" aria-label="加载中" role="progressbar"><i style="height:44px;width:40%"></i><i style="height:260px"></i><i style="height:64px"></i></div><div class="${PG}-dk bare">${editBtn}</div>`;
    else if (r.phase === 'error') body = `<div class="${PG}-st"><b>读不出这份草稿</b><p>草稿还在，重新读一次</p></div><div class="${PG}-dk bare">${editBtn}<button class="w" data-t="retry">重试</button></div>`;
    else if (r.phase === 'empty') body = `<div class="${PG}-st"><b>还没有章节</b><p>写一章再来试玩</p></div><div class="${PG}-dk bare"><button class="w" data-t="edit">${ic('pen')}回到编辑</button></div>`;
    else if (r.phase === 'gate' || r.phase === 'walk') body = gate(r);
    else if (r.phase === 'story') body = story(r);
    else if (r.phase === 'solved') body = solved(r);
    else body = report(r);
    return bar(r) + body;
  }

  /* the live run of the page on screen (the 线索册 sheet reads it) */
  let cur = null;

  P.page({
    id: PG, title: '试玩', area: '主题工作室', route: null,
    states: ['gate', 'gate-site', 'walking', 'quiz', 'wrong', 'hint', 'away', 'duo', 'solved', 'echo', 'report', 'report-ways', 'report-clean', 'empty', 'loading', 'error'],
    refs: { gate: 'B12-play-classic', quiz: 'F42-game-text-answer', wrong: 'F42-game-text-answer', hint: 'F42-game-text-answer', solved: 'F42-game-text-answer' },
    nav: false, tabbar: false, large: false,
    sheets: {
      clues: () => `<h4 style="text-align:center;margin:6px 0 4px">线索册</h4><div class="${PG}-clues">${cur && cur.clues.length ? cur.clues.map((c) => `<div class="it"><b>${esc(c.title)}</b><small>${esc(c.body)}</small></div>`).join('') : '<p style="color:#a1a1a6;text-align:center;margin:18px 0">还没有线索</p>'}</div><div class="pad" style="margin-top:14px"><button class="btn" data-close>好</button></div>`,
    },
    render: ({ state, params }) => { const r = runFor(state === 'normal' ? 'gate' : state, params); return `<div class="${PG}">${view(r)}</div>`; },
    bind: (root, { state, params }) => {
      const host = root.querySelector('.' + PG); if (!host) return;
      root.classList.add(PG + '-scr');
      const r = runFor(state === 'normal' ? 'gate' : state, params); cur = r;
      const phone = document.getElementById('phone');
      const reduce = () => (phone && phone.classList.contains('reduce-motion')) || (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches);
      let busy = false;
      const fit = () => { host.style.setProperty('--k', String((host.clientWidth || 402) / 320)); };
      const place = () => {
        const path = host.querySelector(`.${PG}-rt path`), me = host.querySelector(`.${PG}-me`);
        if (!path || !me) return null;
        const L = path.getTotalLength();
        const pos = (k) => { const p = path.getPointAtLength(L * k); me.style.left = p.x + 'px'; me.style.top = p.y + 'px'; };
        pos(0); return pos;
      };
      const paint = (focus) => {
        host.innerHTML = view(r); fit(); place();
        if (focus) { const el = host.querySelector(focus); if (el) el.focus({ preventScroll: true }); }
      };
      const walk = () => {
        if (busy) return; busy = true; r.phase = 'walk';
        const pos = place(); const mt = host.querySelector(`.${PG}-mt`), goal = host.querySelector(`.${PG}-goal`), live = host.querySelector('[data-live]');
        const c = r.d.chapters[r.idx], from = r.dist, rad = c.place.radius;
        host.querySelectorAll(`.${PG}-dk button`).forEach((b) => { b.disabled = b.dataset.t === 'go'; });
        const end = () => { if (live) live.textContent = `到达${c.place.name}`; setTimeout(() => { busy = false; E.arrive(r); paint(`.${PG}-shp input`); }, reduce() ? 600 : 420); };
        if (reduce()) { pos && pos(1); r.dist = 0; if (mt) mt.textContent = 0; if (goal) goal.classList.add('in'); end(); return; }
        const t0 = performance.now(), D = 1900;
        (function f(t) {
          if (!host.isConnected) return;
          const u = Math.min(1, (t - t0) / D), q = u < 0.5 ? 2 * u * u : 1 - Math.pow(-2 * u + 2, 2) / 2;
          pos && pos(q); r.dist = Math.round(from * (1 - q)); if (mt) mt.textContent = r.dist; if (goal) goal.classList.toggle('in', r.dist <= rad);
          if (u < 1) requestAnimationFrame(f); else end();
        })(t0);
      };
      const shake = () => { const i = host.querySelector(`.${PG}-shp input`); if (i && !reduce() && i.animate) i.animate([{ transform: 'none' }, { transform: 'translateX(-7px)' }, { transform: 'translateX(6px)' }, { transform: 'translateX(-3px)' }, { transform: 'none' }], { duration: 320 }); };
      host.addEventListener('click', (e) => {
        const b = e.target.closest('[data-t]'); if (!b || busy) return;
        const k = b.dataset.t, inp = host.querySelector(`.${PG}-shp input`);
        if (inp) r.input = inp.value;
        if (k === 'edit') { P.nav.pop(); return; }
        if (k === 'publish') { P.nav.push('publish-topic'); return; } // every chapter walks through: on to 发布主题
        if (k === 'go') { walk(); return; }
        if (k === 'away') { E.away(r); paint(`.${PG}-shp input`); return; }
        if (k === 'tip') { E.hint(r); paint(`.${PG}-shp input`); return; }
        if (k === 'show') { r.shown = !r.shown; paint(`[data-t="show"]`); return; }
        if (k === 'opt') { r.input = b.dataset.v; paint(`[data-t="opt"].sel`); return; }
        if (k === 'sub') { if (!r.input.trim()) { P.toast('先写下答案'); return; } const ok = E.submit(r, r.input); paint(ok ? `[data-t="next"],[data-t="fork"]` : `.${PG}-shp input`); if (!ok) shake(); return; }
        if (k === 'mark') { E.markPassed(r); paint(`[data-t="next"]`); return; }
        if (k === 'next') { E.go(r); paint(); return; }
        if (k === 'fork') { E.go(r, +b.dataset.i); paint(); return; }
        if (k === 'jump') { const i = +b.dataset.i; if (r.phase === 'report' || ['loading', 'error', 'empty'].includes(r.phase)) return; E.jump(r, i); paint(`[data-t="jump"][data-i="${i}"]`); return; }
        if (k === 'way') { const i = +b.dataset.i, w = E.ways(r.d).side[i]; r.picks[r.d.chapters[w.fork].id] = w.way; E.jump(r, i); paint(); return; }
        if (k === 're') { const n = E.start(r.d, 0); Object.assign(r, n); paint(); return; }
        if (k === 'retry') { Object.assign(r, { phase: 'loading' }); paint(); setTimeout(() => { if (!host.isConnected) return; const n = E.start(draft(false), 0); Object.assign(r, n); paint(); }, 700); return; }
        if (k === 'fix') { P.nav.push('studio2-editor', { draftID: r.d.id, chapterID: b.dataset.id }); }
      });
      host.addEventListener('keydown', (e) => { if (e.key === 'Enter' && !e.isComposing && e.target.matches('input')) { e.preventDefault(); const s = host.querySelector('[data-t="sub"]'); if (s) s.click(); } });
      paint();
      if (r.autoWalk) setTimeout(walk, 250);
    },
  });
})(window.Proto);
