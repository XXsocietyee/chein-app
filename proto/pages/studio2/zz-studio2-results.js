/* studio2-results · 试玩结果和复测: how groups got through a story, one thing to change, and the next version compared.
   Spec: handoff/ui2-1222/r2-phones.html §rs (1 results · 2 chapter sheet · 3 before and after).
   One black road runs down the card; its width at each chapter is the share of groups that passed it (most · about half ·
   few). A pending chapter (fewer than 5 groups) is a dotted line, never a thin road, and the word is always on the right.
   Numbers are ranges only (R2-RULES § Numbers): no counts, no percentages, no average time, one closed week at a time.
   The engine below (E) is ported 1:1 to CheinUI/Sources/L18Publish/Studio2ResultsModel.swift. New page id. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const PG = 'studio2-results';

  Object.assign(P.stateNames, {
    v1: '第 1 版 · 全部待积累', v3: '第 3 版', sheet: '章节面板', compare: '对比 · 到了目标', 'compare-miss': '对比 · 还没到目标',
    'compare-pending': '对比 · 待积累', loading: '加载中', error: '读取失败', closed: '还没开放', unpublished: '没有上线的版本',
  });
  P.parents[PG] = 'studio2-works';

  /* ---------------- engine (ported 1:1 to Swift) ---------------- */
  const E = {};
  /* group ranges the server gives: lt5 is "fewer than 5", which is always pending */
  E.GROUPS = { lt5: '不到 5 组', g5: '5–9 组', g10: '10–24 组', g25: '25–99 组', g100: '100 组以上' };
  /* share ranges: pending · none · few (<40%) · half (40–69%) · most (≥70%) */
  E.RANK = { none: 0, few: 1, half: 2, most: 3 };
  /* noData: a self-reported fact (left midway, second hint) that no group chose to report. Never ranked or compared. */
  E.WORD = { pending: '待积累', noData: '没人说', none: '没有', few: '少数', half: '一半左右', most: '多数' };
  E.STEPS = { pending: 0, noData: 0, none: 0, few: 1, half: 2, most: 3 };
  E.WIDTH = { pending: 0, noData: 0, none: 3, few: 9, half: 25, most: 46 }; // road width in the 92 pt column; 0 = dotted only
  E.readable = (s) => s !== 'pending' && s in E.RANK;
  E.groupsPending = (g) => !g || g === 'lt5';
  /* a chapter's pass share is pending when the server says so, or when the whole week started with fewer than 5 groups */
  E.passed = (week, i) => (E.groupsPending(week.started) ? 'pending' : week.chapters[i].passed);
  E.fact = (week, i, k) => (E.groupsPending(week.started) ? 'pending' : week.chapters[i][k]);
  /* null when the chapter's game cannot be answered wrong (a sealed note, a coin flip): the row is left out */
  E.wrong = (week, i) => (week.chapters[i].wrong === null ? null : E.fact(week, i, 'wrong'));
  /* 走完 is the share of the started groups that finished */
  E.finished = (week) => (E.groupsPending(week.started) ? 'pending' : week.finished);
  /* the week starts Monday 00:00 UTC (08:00 in China); the dates are shown as they are */
  /* headline: the chapter with the lowest share · two equal lowest · nothing readable yet */
  E.headline = (week, n) => {
    const idx = []; for (let i = 0; i < n; i++) if (E.readable(E.passed(week, i))) idx.push(i);
    if (!idx.length) return { kind: 'unknown' };
    const lo = Math.min(...idx.map((i) => E.RANK[E.passed(week, i)]));
    const at = idx.filter((i) => E.RANK[E.passed(week, i)] === lo);
    if (lo === E.RANK.most) return { kind: 'even' };
    if (at.length === 1) return { kind: 'stuck', chapters: at };
    if (at.length === 2) return { kind: 'pair', chapters: at };
    return { kind: 'unknown' };
  };
  E.headlineText = (h, n) => {
    if (h.kind === 'stuck') return `卡在第 ${h.chapters[0] + 1} 章`;
    if (h.kind === 'pair') {
      const [a, b] = h.chapters;
      if (b === a + 1 && b === n - 1) return '后两章难一点';
      if (a === 0 && b === 1) return '前两章难一点';
      return `第 ${a + 1}、${b + 1} 章难一点`;
    }
    if (h.kind === 'even') return '每一章都走得通';
    return '还看不出来';
  };
  /* a closed week, Monday to Sunday: 12月7日–13日 · 11月30日–12月6日 */
  E.weekText = (mon) => {
    const a = new Date(mon + 'T00:00:00'), b = new Date(a.getTime() + 6 * 864e5);
    return `${a.getMonth() + 1}月${a.getDate()}日–${b.getMonth() === a.getMonth() ? '' : b.getMonth() + 1 + '月'}${b.getDate()}日`;
  };
  E.subline = (week) => (E.groupsPending(week.started) ? '开局不到 5 组 · ' : '') + E.weekText(week.monday);
  /* before and after: different ranges are the only basis for a comparison */
  E.compare = (before, after, goal) => {
    if (!E.readable(before) || !E.readable(after)) return 'pending';
    if (E.RANK[after] === E.RANK[before]) return 'same';
    if (E.RANK[after] > E.RANK[before] && E.RANK[after] >= E.RANK[goal]) return 'reached';
    return 'notReached';
  };
  P.s2results = E;

  /* ---------------- sample reads (review only; the native page never ships these outside DEBUG) ---------------- */
  const CH = [
    { id: 'c1', title: '外滩源', q: '海关大楼的钟，三点会敲几下？' },
    { id: 'c2', title: '钟楼下', q: '钟面上少了哪一个数字？' },
    { id: 'c3', title: '靠窗的位子', q: '窗边留着的票根，是几点的？' },
    { id: 'c4', title: '外白渡桥', q: '桥上一共有几盏灯？' },
  ];
  const c = (passed, wrong, slow, left, deepHint) => ({ passed, wrong: wrong === null ? null : wrong || 'pending', slow: slow || 'pending', left: left || 'pending', deepHint: deepHint || 'pending' });
  const WEEKS = {
    1: { monday: '2026-11-30', started: 'lt5', finished: 'pending', chapters: [c('pending'), c('pending'), c('pending'), c('pending')] },
    2: { monday: '2026-12-07', started: 'g10', finished: 'pending', chapters: [c('most', 'few', 'few', 'noData', 'noData'), c('most', 'few', 'few', 'noData', 'noData'), c('few', 'half', 'half', 'few', 'noData'), c('pending')] },
    /* chapter 1 is a sealed note: nobody can answer it wrong, so it sends no wrong value */
    3: { monday: '2026-12-14', started: 'g25', finished: 'few', chapters: [c('most', null, 'few', 'noData', 'none'), c('most', 'few', 'few', 'noData', 'few'), c('half', 'few', 'few', 'few', 'few'), c('half', 'few', 'few', 'noData', 'noData')] },
  };
  const PLAN = { chapter: 2, from: 2, to: 3, change: '提示', before: '再看看桌上。', after: '票根压在杯子下面，时间印在右上角。', goal: 'half' };
  const planFor = (state) => {
    if (state === 'compare-miss') return Object.assign({}, PLAN, { goal: 'most' });
    if (state === 'compare-pending') return Object.assign({}, PLAN, { pendingAfter: true });
    return PLAN;
  };
  const ROW = (state) => ({ v1: 1, v3: 3 })[state] || 2;

  /* ---------------- styles (spec §rs, scoped) ---------------- */
  const css = `
.phone:has(.${PG}-scr:not(.under):not(.leave):not(.out)) .status{color:#111}
.phone:has(.${PG}-scr:not(.under):not(.leave):not(.out)) .status svg{filter:invert(1) brightness(.1)}
.screen.${PG}-scr{background:#f3f4f4}
.${PG}{min-height:100%;background:#f3f4f4;color:#111;font-family:var(--sys);padding:54px 14px 40px;position:relative;display:flex;flex-direction:column}
.${PG} button{font:inherit;-webkit-tap-highlight-color:transparent;transition:transform .16s cubic-bezier(.2,.8,.2,1)}
.${PG} button:active{transform:scale(.97)}
.${PG} :focus-visible{outline:2px solid #000;outline-offset:2px}
.${PG} svg.i{width:20px;height:20px;fill:none;stroke:currentColor;stroke-width:2;stroke-linecap:round;stroke-linejoin:round}
.${PG} .rb{width:38px;height:38px;border-radius:50%;background:#fff;color:#111;display:flex;align-items:center;justify-content:center;box-shadow:0 1px 2px rgba(0,0,0,.05),0 6px 18px rgba(0,0,0,.07);border:0;padding:0;cursor:pointer;flex:0 0 auto}
.${PG} .rb svg.i{width:19px;height:19px}
.${PG} .kb{height:52px;border-radius:26px;background:#000;color:#fff;font-weight:600;font-size:16.5px;display:flex;align-items:center;justify-content:center;gap:7px;border:0;width:100%;cursor:pointer}
.${PG} .kb.w{background:#fff;color:#111}
.${PG} .kb.off,.${PG} .kb:disabled{background:#dcdddd;color:#8a8a8a;cursor:default}
.${PG} .hd1{display:flex;align-items:center;justify-content:space-between;gap:10px;padding:4px 0 0}
.${PG} .H{font-size:33px;font-weight:800;letter-spacing:-.015em;line-height:1.14;padding:16px 4px 0}
.${PG} .S{color:#7a7a7a;font-size:13.5px;padding:4px 4px 16px;font-variant-numeric:tabular-nums}
.${PG} .sgm{display:flex;background:#e6e7e7;border-radius:19px;padding:3px;height:38px;position:relative}
.${PG} .sgm button{border:0;background:none;color:#6b6b6b;font-size:13.5px;font-weight:600;padding:0 13px;border-radius:16px;position:relative;z-index:1;cursor:pointer;white-space:nowrap}
.${PG} .sgm button[aria-checked="true"]{color:#111}
.${PG} .sgm i{position:absolute;top:3px;bottom:3px;left:0;border-radius:16px;background:#fff;box-shadow:0 1px 3px rgba(0,0,0,.12);transition:transform .34s cubic-bezier(.2,.9,.25,1.08),width .34s cubic-bezier(.2,.9,.25,1.08)}
.${PG} .crd{background:#fff;border-radius:26px;position:relative;overflow:hidden}
.${PG} .crd svg.str{position:absolute;left:0;top:0;width:92px;height:100%}
.${PG} .cr0{display:flex;align-items:center;min-height:52px;padding:0 18px 0 92px;font-size:13.5px;color:#7a7a7a;justify-content:space-between;position:relative}
.${PG} .cr0 b{color:#111;font-weight:600;font-variant-numeric:tabular-nums}
.${PG} .cr0 b.na{color:#a2a2a2;font-weight:400}
.${PG} .cr{display:grid;grid-template-columns:92px 1fr auto;align-items:center;width:100%;min-height:94px;border:0;background:none;color:#111;text-align:left;padding:0 18px 0 0;cursor:pointer;position:relative}
.${PG} .cr .d{width:26px;height:26px;border-radius:50%;background:#fff;color:#111;font-size:12.5px;font-weight:700;display:flex;align-items:center;justify-content:center;margin:0 auto;box-shadow:0 0 0 1.5px #111;position:relative;z-index:2;font-variant-numeric:tabular-nums}
.${PG} .cr b{display:block;font-size:16.5px;font-weight:600;line-height:1.3}
.${PG} .cr em{font-style:normal;font-size:15px;font-weight:600;color:#6b6b6b}
.${PG} .cr.lo em{font-size:19px;font-weight:800;color:#111;letter-spacing:-.01em}
.${PG} .cr.na em{font-weight:400;color:#a2a2a2;font-size:14px}
.${PG} .cr.lo b{font-weight:800}
.${PG} .ft{color:#8a8a8a;font-size:12px;padding:12px 6px 0}
.${PG} .pl{display:flex;align-items:center;gap:12px;width:100%;margin-top:10px;background:#fff;border:0;border-radius:22px;padding:14px 16px 14px 18px;color:#111;text-align:left;cursor:pointer;font-size:15px;font-weight:600}
.${PG} .pl small{display:block;color:#8a8a8a;font-weight:400;font-size:12.5px;margin-top:2px}
.${PG} .pl svg.i{margin-left:auto;width:16px;height:16px;color:#8a8a8a}
.${PG}-dim{position:absolute;inset:0;background:rgba(0,0,0,.28);z-index:18;opacity:0;pointer-events:none;transition:opacity .28s;border:0;width:100%}
.${PG}-shx{position:absolute;left:8px;right:8px;bottom:8px;border-radius:32px 32px 36px 36px;background:#fff;color:#111;z-index:19;padding:16px;transform:translateY(108%);visibility:hidden;transition:transform .42s cubic-bezier(.2,.9,.25,1),visibility 0s .42s;font-family:var(--sys);max-height:calc(100% - 70px);overflow-y:auto}
.${PG}-op .${PG}-dim{opacity:1;pointer-events:auto}
.${PG}-op .${PG}-shx{transform:none;visibility:visible;transition:transform .42s cubic-bezier(.2,.9,.25,1)}
.${PG}-shx button{font:inherit;-webkit-tap-highlight-color:transparent;transition:transform .16s cubic-bezier(.2,.8,.2,1)}
.${PG}-shx button:active{transform:scale(.97)}
.${PG}-shx :focus-visible{outline:2px solid #000;outline-offset:2px}
.${PG}-shx [tabindex="-1"]:focus{outline:none}
.${PG}-shx svg.i{width:19px;height:19px;fill:none;stroke:currentColor;stroke-width:2;stroke-linecap:round;stroke-linejoin:round}
.${PG}-shx .hx{display:flex;align-items:center;justify-content:space-between;gap:10px}
.${PG}-shx .hx b{font-size:20px;font-weight:700;letter-spacing:-.01em}
.${PG}-shx .rb{width:34px;height:34px;border-radius:50%;background:#efefef;color:#111;border:0;display:flex;align-items:center;justify-content:center;padding:0;cursor:pointer;flex:0 0 auto}
.${PG}-shx .qz{background:#f3f4f4;border-radius:18px;padding:12px 14px;margin-top:12px;font-size:16px;font-weight:600;line-height:1.45}
.${PG}-shx .qz small{display:block;font-weight:400;color:#8a8a8a;font-size:12.5px}
.${PG}-shx .fc{margin:14px 0 0}
.${PG}-shx .fc .r{display:grid;grid-template-columns:1fr 60px 66px;align-items:center;gap:10px;min-height:44px;font-size:15px;white-space:nowrap}
.${PG}-shx .fc .r+.r{border-top:1px solid #ededed}
.${PG}-shx .fc .r em{font-style:normal;text-align:right;font-size:13.5px;font-weight:600}
.${PG}-shx .fc .r.na em{color:#a2a2a2;font-weight:400}
.${PG} .mt3,.${PG}-shx .mt3{display:flex;gap:2px}
.${PG} .mt3 i,.${PG}-shx .mt3 i{flex:1;height:8px;background:#e4e5e5}
.${PG} .mt3 i:first-child,.${PG}-shx .mt3 i:first-child{border-radius:4px 0 0 4px}
.${PG} .mt3 i:last-child,.${PG}-shx .mt3 i:last-child{border-radius:0 4px 4px 0}
.${PG} .mt3 i.f,.${PG}-shx .mt3 i.f{background:#111}
.${PG}-shx .lab{font-size:15px;font-weight:700;margin-top:16px}
.${PG}-shx .said{font-size:12.5px;color:#8a8a8a;margin-top:12px}
.${PG}-shx .said+.fc{margin-top:2px}
.${PG}-shx .one{display:grid;grid-template-columns:repeat(4,1fr);gap:8px;margin:10px 0 14px}
.${PG}-shx .one button{border:0;background:#f0f1f1;color:#111;border-radius:16px;height:66px;font-size:13.5px;font-weight:600;cursor:pointer;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:5px}
.${PG}-shx .one button[aria-checked="true"]{background:#111;color:#fff}
.${PG}-shx .kb{height:52px;border-radius:26px;background:#000;color:#fff;font-weight:600;font-size:16.5px;display:flex;align-items:center;justify-content:center;border:0;width:100%;cursor:pointer}
.${PG}-shx .kb:disabled{background:#dcdddd;color:#8a8a8a;cursor:default}
.${PG} .dif{background:#fff;border-radius:26px;padding:18px 18px 20px}
.${PG} .dif .o{font-family:"Songti SC","STSong",serif;font-size:18px;color:#9a9a9a;text-decoration:line-through;text-decoration-thickness:1px}
.${PG} .dif .n{font-family:"Songti SC","STSong",serif;font-size:25px;line-height:1.45;color:#000;margin-top:8px;font-weight:600}
.${PG} .dif .k{font-size:12.5px;color:#8a8a8a;margin-bottom:8px;display:flex;justify-content:space-between}
.${PG} .vs{background:#fff;border-radius:26px;margin-top:10px;padding:8px 18px}
.${PG} .vs .r{display:grid;grid-template-columns:56px 1fr auto;align-items:center;gap:12px;min-height:58px;font-size:14px;color:#6b6b6b}
.${PG} .vs .r+.r{border-top:1px solid #ededed}
.${PG} .vs .r b{font-size:19px;font-weight:800;color:#111;min-width:78px;text-align:right}
.${PG} .vs .r:first-child b{color:#8a8a8a;font-weight:600;font-size:16px}
.${PG} .vs .r b.na{color:#a2a2a2;font-weight:400;font-size:15px}
.${PG} .vs .r:first-child .mt3 i.f{background:#8f8f8f}
.${PG} .vs .r .mt3 i{height:14px}
.${PG} .vs .mt3 i:first-child{border-radius:7px 0 0 7px}
.${PG} .vs .mt3 i:last-child{border-radius:0 7px 7px 0}
.${PG} .vs .r .mt3 i.f{animation:${PG}-gx .7s cubic-bezier(.2,.8,.2,1) both;transform-origin:0 50%}
@keyframes ${PG}-gx{from{transform:scaleX(0)}}
.${PG} .tgt{display:flex;align-items:center;gap:12px;background:#111;color:#fff;border-radius:22px;padding:14px 18px;margin-top:10px;font-size:16px;font-weight:600}
.${PG} .tgt.g{background:#fff;color:#111}
.${PG} .tgt span{width:26px;height:26px;border-radius:50%;background:#fff;color:#000;display:flex;align-items:center;justify-content:center;flex:0 0 auto}
.${PG} .tgt.g span{background:#efefef}
.${PG} .tgt span svg.i{width:16px;height:16px;stroke-width:2.4}
.${PG} .tgt small{display:block;color:#a9a9ad;font-weight:400;font-size:12.5px}
.${PG} .tgt.g small{color:#8a8a8a}
.${PG} .btm{position:sticky;bottom:0;margin:auto -14px -40px;padding:34px 14px 22px;background:linear-gradient(180deg,rgba(243,244,244,0),#f3f4f4 34%);z-index:9;display:flex;gap:8px}
.${PG} .btm .kb.w{flex:0 0 122px}
.${PG} .${PG}-sk i{display:block;background:#e6e7e7;border-radius:14px;margin-top:10px;animation:${PG}-sh 1.2s ease-in-out infinite alternate}
@keyframes ${PG}-sh{from{opacity:.55}to{opacity:1}}
.${PG} .er{text-align:center;padding:120px 20px 0}
.${PG} .er b{display:block;font-size:22px;font-weight:800}
.${PG} .er p{color:#7a7a7a;font-size:14.5px;margin:8px 0 22px}
.${PG} .er .kb{width:auto;display:inline-flex;padding:0 28px}
@media (prefers-reduced-motion:reduce){.${PG} .vs .r .mt3 i.f,.${PG} .${PG}-sk i{animation:none}.${PG}-shx,.${PG}-dim,.${PG} .sgm i{transition:none!important}}
`;
  { const st = document.createElement('style'); st.textContent = css; document.head.appendChild(st); }

  const SYM = {
    back: '<path d="M15 5l-7 7 7 7"/>', x: '<path d="M6 6l12 12M18 6L6 18"/>', check: '<path d="M5 12.5l4.5 4.5L19 7"/>', chev: '<path d="M9 5l7 7-7 7"/>',
    quiz: '<circle cx="12" cy="12" r="9"/><path d="M9.5 9.7a2.5 2.5 0 015 0c0 2-2.5 2-2.5 4M12 17h.01"/>',
    clue: '<path d="M9 18h6M10 21h4M12 3a6 6 0 00-3.8 10.6c.8.7 1.3 1.4 1.3 2.4h5c0-1 .5-1.7 1.3-2.4A6 6 0 0012 3z"/>',
    pin: '<path d="M12 21s-6.5-5.7-6.5-11a6.5 6.5 0 0113 0c0 5.3-6.5 11-6.5 11z"/><circle cx="12" cy="10" r="2.3"/>',
    game: '<rect x="4" y="4" width="16" height="16" rx="4"/><path d="M9 9h.01M15 15h.01M12 12h.01"/>',
    dash: '<path d="M6 12h12"/>', clock: '<circle cx="12" cy="12" r="8"/><path d="M12 8v4l2.5 1.5"/>',
  };
  const ic = (n) => `<svg class="i" viewBox="0 0 24 24" aria-hidden="true">${SYM[n]}</svg>`;
  const reduce = () => matchMedia('(prefers-reduced-motion:reduce)').matches;
  const meter = (s) => `<div class="mt3" aria-hidden="true">${[1, 2, 3].map((x) => `<i class="${x <= E.STEPS[s] ? 'f' : ''}"></i>`).join('')}</div>`;
  const back = `<button class="rb" data-back aria-label="返回">${ic('back')}</button>`;
  const seg = (v) => `<div class="sgm" role="radiogroup" aria-label="版本"><i></i>${[1, 2, 3].map((n) => `<button role="radio" data-v="${n}" aria-checked="${n === v}">第 ${n} 版</button>`).join('')}</div>`;

  /* ---------------- views ---------------- */
  function resultsHTML(v) {
    return `<div class="hd1">${back}${seg(v)}</div><div class="H" aria-live="polite"></div><div class="S"></div>
      <div class="crd"><svg class="str" viewBox="0 0 92 100" preserveAspectRatio="none" aria-hidden="true"><path class="dl" stroke="#bdbdbd" stroke-width="2" stroke-dasharray="3 5" fill="none" vector-effect="non-scaling-stroke"/><path class="b" fill="#111"/></svg>
      <div class="cr0" data-r="s"><span>开局</span><b class="a"></b></div>${CH.map((ch, i) => `<button class="cr" data-i="${i}"><span class="d" aria-hidden="true">${i + 1}</span><span><b>${esc(ch.title)}</b></span><em></em></button>`).join('')}<div class="cr0" data-r="z"><span>走完</span><b class="z"></b></div></div>
      <div class="plw"></div>
      <div class="ft">路越宽，走过这一章的队伍越多。</div>`;
  }
  function sheetHTML(week, i) {
    const row = (t, s) => `<div class="r${E.readable(s) && s !== 'none' ? '' : ' na'}" role="group" aria-label="${t}，${E.WORD[s]}"><span>${t}</span>${meter(s)}<em>${E.WORD[s]}</em></div>`;
    const wr = E.wrong(week, i);
    return `<div class="hx"><b id="${PG}-sht" tabindex="-1">第 ${i + 1} 章 · ${esc(CH[i].title)}</b><button class="rb cl" aria-label="关闭">${ic('x')}</button></div>
      <div class="qz"><small>谜题</small>${esc(CH[i].q)}</div>
      <div class="fc">${wr === null ? '' : row('答错过', wr)}${row('停了 2 分钟以上', E.fact(week, i, 'slow'))}</div>
      <div class="said">愿意告诉你的组里</div>
      <div class="fc">${row('中途离开', E.fact(week, i, 'left'))}${row('看过第二条提示', E.fact(week, i, 'deepHint'))}</div>
      <div class="lab" id="${PG}-one">只改一处</div>
      <div class="one" role="radiogroup" aria-labelledby="${PG}-one">${[['quiz', '问题'], ['clue', '提示'], ['pin', '地点'], ['game', '玩法']].map(([a, b]) => `<button role="radio" data-o="${b}" aria-checked="false">${ic(a)}${b}</button>`).join('')}</div>
      <button class="kb go" disabled>选一处来改</button>`;
  }
  function compareHTML(state) {
    const p = planFor(state), n = p.chapter, b = WEEKS[p.from], a = WEEKS[p.to];
    const sb = E.passed(b, n), sa = p.pendingAfter ? 'pending' : E.passed(a, n);
    const v = E.compare(sb, sa, p.goal);
    const H0 = { reached: `第 ${n + 1} 章好走了`, notReached: `第 ${n + 1} 章好走一点了`, same: `第 ${n + 1} 章两版一样`, pending: `第 ${n + 1} 章还在积累` }[v];
    const head = v === 'notReached' /* worse is still not reached */ && E.RANK[sa] < E.RANK[sb] ? `第 ${n + 1} 章更难了` : H0;
    const row = (ver, s) => `<div class="r" role="group" aria-label="第 ${ver} 版，${E.WORD[s]}"><span>第 ${ver} 版</span>${meter(s)}<b class="${E.readable(s) ? '' : 'na'}">${E.WORD[s]}</b></div>`;
    const goal = `<small>目标：${E.WORD[p.goal]}的队伍走过</small>`;
    const tgt = {
      reached: `<div class="tgt" role="status"><span>${ic('check')}</span><div>到了定下的目标${goal}</div></div>`,
      notReached: `<div class="tgt g" role="status"><span>${ic('dash')}</span><div>还没到目标${goal}</div></div>`,
      same: `<div class="tgt g" role="status"><span>${ic('dash')}</span><div>两版在同一档，比不出来${goal}</div></div>`,
      pending: `<div class="tgt g" role="status"><span>${ic('clock')}</span><div>第 ${sa === 'pending' ? p.to : p.from} 版待积累，先不比${goal}</div></div>`,
    }[v];
    const btm = v === 'pending'
      ? `<div class="btm"><button class="kb w" data-a="again">再改一次</button><button class="kb" data-back>先等等</button></div>`
      : `<div class="btm"><button class="kb w" data-a="again">再改一次</button><button class="kb" data-a="keep">就用这一版</button></div>`;
    return `<div class="hd1">${back}</div><div class="H">${head}</div><div class="S">${esc(CH[n].title)} · 只改了${p.change}</div>
      <div class="dif"><div class="k"><span>${p.change}</span><span>其他三章原文没动</span></div><div class="o"><span class="sr" style="position:absolute;width:1px;height:1px;overflow:hidden;clip:rect(0 0 0 0)">原来：</span>${esc(p.before)}</div><div class="n"><span class="sr" style="position:absolute;width:1px;height:1px;overflow:hidden;clip:rect(0 0 0 0)">现在：</span>${esc(p.after)}</div></div>
      <div class="vs">${row(p.from, sb)}${row(p.to, sa)}</div>${tgt}<div style="height:22px;flex:0 0 auto"></div>${btm}`;
  }
  const one = (t, line, btn) => `<div class="hd1">${back}</div><div class="er" role="alert"><b>${t}</b><p>${line}</p>${btn}</div>`;

  /* ---------------- road ---------------- */
  /* stops: [y, width] pairs down the column; widths ease between rows with cubic curves (spec strand) */
  function strand(stops, H) {
    const cx = 46; let l = '', r = '';
    stops.forEach(([y, q], i) => { const x = cx - q / 2; if (!i) l = `M${x} ${y}`; else { const [a, b] = stops[i - 1], m = (a + y) / 2; l += `C${cx - b / 2} ${m} ${x} ${m} ${x} ${y}`; } });
    for (let i = stops.length - 1; i >= 0; i--) { const [y, q] = stops[i], x = cx + q / 2; if (i === stops.length - 1) r += `L${x} ${y}`; else { const [a, b] = stops[i + 1], m = (a + y) / 2; r += `C${cx + b / 2} ${m} ${x} ${m} ${x} ${y}`; } }
    return l + r + 'Z';
  }

  P.page({
    id: PG, title: '试玩结果', area: '主题工作室 · studio2', route: null,
    states: ['normal', 'v1', 'v3', 'sheet', 'compare', 'compare-miss', 'compare-pending', 'loading', 'error', 'closed', 'unpublished'],
    refs: {},
    nav: false, tabbar: false, large: false,
    render: ({ state }) => {
      let body;
      if (state === 'loading') body = `<div class="hd1">${back}</div><div class="${PG}-sk" role="status" aria-label="加载中"><i style="height:38px;width:62%;margin-top:18px"></i><i style="height:16px;width:40%"></i><i style="height:520px;border-radius:26px;margin-top:18px"></i></div>`;
      else if (state === 'error') body = one('读不到结果', '网络或服务出了问题', '<button class="kb" data-state="normal">重试</button>');
      else if (state === 'closed') body = one('试玩结果还没开放', '开放后，这里会按周显示', '<button class="kb" data-back>返回</button>');
      else if (state === 'unpublished') body = one('还没有上线的版本', '上线一周后才有结果', '<button class="kb" data-push="studio2-publish">去发布</button>');
      else if (state.indexOf('compare') === 0) body = compareHTML(state);
      else body = resultsHTML(ROW(state));
      return `<div class="${PG}" data-rs>${body}</div>`;
    },
    bind: (screen, { state }) => {
      screen.classList.add(PG + '-scr');
      const root = screen.querySelector('[data-rs]'); if (!root) return;
      const $ = (s, r) => (r || root).querySelector(s), $$ = (s, r) => [...(r || root).querySelectorAll(s)];

      if (state.indexOf('compare') === 0) {
        root.addEventListener('click', (e) => {
          const a = e.target.closest('[data-a]'); if (!a) return;
          const p = planFor(state);
          if (a.dataset.a === 'again') P.nav.push('studio2-editor', { draftID: 'd1', chapterID: CH[p.chapter].id, ch: p.chapter + 1, focus: 'clue' });
          if (a.dataset.a === 'keep') { a.disabled = true; a.textContent = '已定下'; P.haptic && P.haptic('success'); P.toast(`第 ${p.to} 版定下了`); }
        });
        return;
      }
      if (!$('.crd')) return;

      /* the in-screen sheet: a dim layer and the panel, appended to the screen so they sit over the page */
      const dim = document.createElement('button'); dim.className = PG + '-dim'; dim.tabIndex = -1; dim.setAttribute('aria-label', '关闭');
      const sh = document.createElement('div'); sh.className = PG + '-shx'; sh.setAttribute('role', 'dialog'); sh.setAttribute('aria-modal', 'true'); sh.setAttribute('aria-labelledby', PG + '-sht');
      screen.append(dim, sh);
      let cur = ROW(state), w = null, raf = 0, from = null;
      const week = () => WEEKS[cur];

      /* segmented: the white block slides to the chosen version */
      const sg = $('.sgm'), knob = $('i', sg);
      const slide = (anim) => { const b = $('[aria-checked="true"]', sg); if (!anim) knob.style.transition = 'none'; knob.style.width = b.offsetWidth + 'px'; knob.style.transform = `translateX(${b.offsetLeft}px)`; if (!anim) { void knob.offsetWidth; knob.style.transition = ''; } };

      const targets = () => { const d = week(); return [E.groupsPending(d.started) ? 0 : 46, ...CH.map((_, i) => E.WIDTH[E.passed(d, i)]), Math.min(E.WIDTH[E.finished(d)], E.WIDTH[E.passed(d, CH.length - 1)] || E.WIDTH[E.finished(d)])]; };
      const draw = (wv) => {
        const crd = $('.crd'), H = crd.offsetHeight, rows = $$('.cr', crd), s0 = $('[data-r="s"]'), z = $('[data-r="z"]');
        const st = [[0, wv[0]], [s0.offsetHeight - 14, wv[0]]];
        rows.forEach((r, i) => { const y = r.offsetTop + r.offsetHeight / 2; st.push([y - 15, wv[i + 1]], [y + 15, wv[i + 1]]); });
        st.push([z.offsetTop + 14, wv[5]], [H, wv[5]]);
        const svg = $('svg.str'); svg.setAttribute('viewBox', `0 0 92 ${H}`);
        $('.dl', svg).setAttribute('d', `M46 0V${H}`); $('.b', svg).setAttribute('d', strand(st, H));
      };
      const set = (v, anim) => {
        cur = v; const d = week(), n = CH.length;
        $$('[data-v]', sg).forEach((b) => b.setAttribute('aria-checked', String(+b.dataset.v === v)));
        slide(anim);
        $('.H').textContent = E.headlineText(E.headline(d, n), n);
        $('.S').textContent = E.subline(d);
        const a = $('.a'), z = $('.z');
        a.textContent = E.GROUPS[d.started]; a.classList.toggle('na', E.groupsPending(d.started));
        z.textContent = E.WORD[E.finished(d)]; z.classList.toggle('na', !E.readable(E.finished(d)));
        const h = E.headline(d, n), lows = h.kind === 'stuck' || h.kind === 'pair' ? h.chapters : [];
        $$('.cr').forEach((b, i) => {
          const s = E.passed(d, i);
          b.classList.toggle('lo', lows.includes(i)); b.classList.toggle('na', !E.readable(s));
          $('em', b).textContent = E.WORD[s];
          b.setAttribute('aria-label', `第 ${i + 1} 章 ${CH[i].title}，${E.readable(s) ? E.WORD[s] + '队伍走过' : '待积累'}`);
        });
        /* the re-test plan for this version: a row to its comparison */
        const plw = $('.plw');
        plw.innerHTML = v === PLAN.to ? `<button class="pl" data-cmp><div>第 ${PLAN.chapter + 1} 章只改了${PLAN.change}<small>和第 ${PLAN.from} 版比</small></div>${ic('chev')}</button>` : '';
        const t = targets(); from = w ? w.slice() : t.map(() => 0); cancelAnimationFrame(raf);
        if (!anim || reduce() || !w) { w = t; draw(w); return; }
        const t0 = performance.now();
        const f = (now) => { const k = Math.min(1, (now - t0) / 520), q = 1 - Math.pow(1 - k, 3); w = from.map((x, i) => x + (t[i] - x) * q); draw(w); if (k < 1) raf = requestAnimationFrame(f); };
        raf = requestAnimationFrame(f);
      };

      let opener = null;
      const close = () => { screen.classList.remove(PG + '-op'); if (opener && opener.isConnected) opener.focus({ preventScroll: true }); opener = null; };
      const show = (i, by) => {
        opener = by || null; sh.innerHTML = sheetHTML(week(), i); sh.dataset.i = i; screen.classList.add(PG + '-op');
        setTimeout(() => { const t = document.getElementById(PG + '-sht'); t && t.focus({ preventScroll: true }); }, reduce() ? 0 : 60);
      };

      root.addEventListener('click', (e) => {
        const v = e.target.closest('[data-v]'); if (v && +v.dataset.v !== cur) { close(); set(+v.dataset.v, true); P.haptic && P.haptic('selection'); return; }
        const r = e.target.closest('.cr'); if (r) { show(+r.dataset.i, r); return; }
        if (e.target.closest('[data-cmp]')) P.nav.push(PG, {}, 'compare');
      });
      sg.addEventListener('keydown', (e) => {
        if (e.key !== 'ArrowRight' && e.key !== 'ArrowLeft') return; e.preventDefault();
        const n = Math.max(1, Math.min(3, cur + (e.key === 'ArrowRight' ? 1 : -1))); if (n !== cur) { set(n, true); $(`[data-v="${n}"]`, sg).focus(); }
      });
      dim.addEventListener('click', close);
      sh.addEventListener('click', (e) => {
        if (e.target.closest('.cl')) { close(); return; }
        const o = e.target.closest('[data-o]');
        if (o) { $$('[data-o]', sh).forEach((x) => x.setAttribute('aria-checked', String(x === o))); const g = $('.go', sh); g.disabled = false; g.textContent = '去改' + o.dataset.o; P.haptic && P.haptic('selection'); return; }
        const g = e.target.closest('.go');
        if (g && !g.disabled) {
          const i = +sh.dataset.i, pick = ($('[aria-checked="true"]', sh) || {}).dataset;
          const focus = { 问题: 'question', 提示: 'clue', 地点: 'place', 玩法: 'game' }[pick && pick.o];
          close(); P.nav.push('studio2-editor', { draftID: 'd1', chapterID: CH[i].id, ch: i + 1, focus });
        }
      });
      sh.addEventListener('keydown', (e) => { if (e.key === 'Escape') close(); });

      requestAnimationFrame(() => { set(cur, false); if (state === 'sheet') show(2); });
      if (window.ResizeObserver) new ResizeObserver(() => w && draw(w)).observe($('.crd'));
    },
  });
})(window.Proto);
