/* English mode polish (html[lang="en"] only). Runs after proto.js's dictionary translation:
   1. CSS: layout fixes for longer English strings, no duplicated decorative English subtitles, calmer letter-spacing.
   2. Text pass: numbers + Chinese measure words ("6 站" → "6 stops"), ordinals ("第 3 章"), 万 counts, CJK punctuation
      left inside English sentences, "·" spacing, and singular/plural agreement ("1 members" → "1 member").
   3. Small glossary overrides that depend on where a word sits (tab labels, page titles).
   Chinese mode is untouched: every rule checks the current language first. */
(function (P) {
  'use strict';
  // proto.js stamps <html lang="en"> right before its first translation pass, so this also means "translation has started"
  const isEn = () => document.documentElement.lang === 'en';

  /* ---------------- 1. CSS ---------------- */
  const css = `
html[lang="en"] .hm i{display:none}
html[lang="en"] .home-search-head .home-search-en{display:none}
html[lang="en"] .pf-game .en{display:none}
html[lang="en"] .hm b{letter-spacing:-.2px}
html[lang="en"] .lt{letter-spacing:-.4px}
html[lang="en"] .tabbar .ti span{white-space:nowrap;letter-spacing:-.1px}
html[lang="en"] .seg button,html[lang="en"] .seg>*{white-space:nowrap;min-width:0}
html[lang="en"] .chip{white-space:nowrap}
html[lang="en"] .seg:has(>button:nth-of-type(4)) button .lb{font-size:.92em;letter-spacing:-.2px}
html[lang="en"] .seg:has(>button:nth-of-type(5)) button .lb{font-size:.86em;letter-spacing:-.3px}
html[lang="en"] .btn{white-space:normal;text-wrap:balance;line-height:1.15;text-align:center}
html[lang="en"] .btn.small{white-space:nowrap}
html[lang="en"] .nav .t{left:64px;right:64px}
html[lang="en"] .sec h3{min-width:0}
html[lang="en"] .sec h3 span{white-space:nowrap}
html[lang="en"] .cap b,html[lang="en"] .ticket .body b{text-wrap:balance}
html[lang="en"] .topic-template-tpd-place,html[lang="en"] .topic-template-tpd-cover .ty{letter-spacing:.3px}
html[lang="en"] .gp-rp-card .hd small,html[lang="en"] .gp-seal .ink small,html[lang="en"] .tt-dc .hd small{letter-spacing:.06em}
html[lang="en"] .ticketing-b-wt span,html[lang="en"] .ticketing-b-wt em,html[lang="en"] .ticketing-b-count{letter-spacing:.2px}
html[lang="en"] .en-ls{letter-spacing:.02em!important}
html[lang="en"] .pf-active b,html[lang="en"] .pf-active span{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;display:block}
html[lang="en"] .pf-game .last{min-width:0}
html[lang="en"] [class*="-step"] span,html[lang="en"] [class*="steps"] span{hyphens:manual}
`;
  const st = document.createElement('style'); st.id = 'zz-en-style'; st.textContent = css; document.head.appendChild(st);

  /* ---------------- 2. text pass ---------------- */
  const N = '(\\d+(?:\\.\\d+)?(?:\\s*[-–~]\\s*\\d+(?:\\.\\d+)?)?)';
  const one = (n) => /^1(\.0)?$/.test(String(n).trim());
  const pl = (n, s, p) => `${String(n).replace(/\s*[-–~]\s*/, '–')} ${one(n) ? s : (p || s + 's')}`;
  const MON = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  const MONRE = '(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)';
  const wan = (n) => { const v = parseFloat(n) * 10000; return v >= 1e6 ? (v / 1e6).toFixed(v >= 1e7 ? 0 : 1).replace(/\.0$/, '') + 'M' : (v / 1000).toFixed(v >= 1e5 ? 0 : 1).replace(/\.0$/, '') + 'K'; };
  const R = [
    // big counts
    [new RegExp('(\\d+(?:\\.\\d+)?)\\s*万', 'g'), (m, n) => wan(n)],
    // ordinals
    [/第\s*(\d+)\s*章/g, 'Chapter $1'], [/第\s*(\d+)\s*站/g, 'Stop $1'], [/第\s*(\d+)\s*版/g, 'Version $1'], [/第\s*(\d+)\s*(?:季|赛季)/g, 'Season $1'],
    [/第\s*(\d+)\s*(?:名|位)/g, '#$1'], [/(?:全场|Overall)\s*第\s*(\d+)/g, '#$1 overall'], [/第\s*(\d+)\s*次/g, 'attempt $1'], [/第\s*(\d+)\s*天/g, 'Day $1'],
    [/第\s*(\d+)\s*(?:关|轮)/g, 'Round $1'], [/第\s*(\d+)\s*(?=\s|$|·)/g, 'No. $1'],
    // dates leftovers
    [new RegExp('(\\d{4})\\s*年\\s*' + MONRE, 'g'), '$2 $1'], [new RegExp(MONRE + '\\s*(\\d{1,2})\\s*起', 'g'), 'from $1 $2'],
    [new RegExp(MONRE + '\\s*(\\d{1,2})\\s*(?:到期|过期)', 'g'), 'expires $1 $2'], [new RegExp(MONRE + '\\s*(\\d{1,2})\\s*截止', 'g'), 'closes $1 $2'],
    [new RegExp(MONRE + '\\s*(\\d{1,2})\\s*前', 'g'), 'by $1 $2'], [new RegExp(MONRE + '\\s*(\\d{1,2})\\s+(Mon|Tue|Wed|Thu|Fri|Sat|Sun)\\b', 'g'), '$3, $1 $2'],
    [/(\d{1,2}:\d{2})\s*场/g, '$1'], [/^(\d{1,2})\s*日$/g, '$1'], [/(\d{4})\s*年(?=\s|$|的|·|，|,)/g, '$1'],
    [/(\d+)\s*天内过期/g, (m, n) => `expires in ${pl(n, 'day')}`], [/(\d+)\s*天内/g, (m, n) => `within ${pl(n, 'day')}`],
    [/(\d+)\s*(?:min|分钟)\s*内/g, 'within $1 min'], [/(\d+)\s*(?:m|米)\s*内/g, 'within $1 m'],
    [/(\d+)\s*h\s*(\d+)\s*分/g, '$1 h $2 min'],
    [/(\d+)\s*(?:米|m)\s*后/g, 'in $1 m'],
    // prices
    [/(¥\s?[\d.,]+)\s*起/g, 'from $1'], [/(¥\s?[\d.,]+)\s*From\b/g, 'from $1'], [/(¥\s?[\d.,]+)\s*\/\s*人/g, '$1/person'],
    [/约\s*(?=[\d¥~])/g, 'about '], [/^about /, 'About '], [/(^|·\s*)约$/g, '$1about'],
    // ages
    [new RegExp(N + '\\s*岁及以上', 'g'), 'ages $1+'], [new RegExp(N + '\\s*岁', 'g'), (m, n) => (/[-–~]/.test(n) ? `ages ${n.replace(/\s*[-–~]\s*/, '–')}` : `age ${n}`)],
    // measure words
    [new RegExp(N + '\\s*/\\s*' + N + '\\s*(?:站|stops?)', 'g'), (m, a, b) => `${a}/${b} ${one(b) ? 'stop' : 'stops'}`],
    [new RegExp(N + '\\s*/\\s*' + N + '\\s*人已签到', 'g'), '$1/$2 checked in'],
    [new RegExp(N + '\\s*/\\s*' + N + '\\s*(?:个)?(?:节点|nodes)', 'g'), '$1/$2 stops'],
    [new RegExp(N + '\\s*个月', 'g'), (m, n) => pl(n, 'month')],
    [new RegExp(N + '\\s*站', 'g'), (m, n) => pl(n, 'stop')], [new RegExp(N + '\\s*章', 'g'), (m, n) => pl(n, 'chapter')],
    [new RegExp(N + '\\s*人', 'g'), (m, n) => pl(n, 'person', 'people')], [new RegExp(N + '\\s*位(?=$|\\s|·)', 'g'), (m, n) => pl(n, 'person', 'people')],
    [new RegExp(N + '\\s*(?:次)', 'g'), (m, n) => pl(n, 'time')], [new RegExp(N + '\\s*场', 'g'), (m, n) => pl(n, 'event')],
    [new RegExp(N + '\\s*天', 'g'), (m, n) => pl(n, 'day')], [new RegExp(N + '\\s*周', 'g'), (m, n) => pl(n, 'week')],
    [new RegExp(N + '\\s*年', 'g'), (m, n) => pl(n, 'year')], [new RegExp(N + '\\s*小时', 'g'), '$1 h'],
    [new RegExp(N + '\\s*秒', 'g'), '$1s'], [new RegExp(N + '\\s*盏', 'g'), (m, n) => pl(n, 'lamp')],
    [new RegExp(N + '\\s*步', 'g'), (m, n) => pl(n, 'step')], [new RegExp(N + '\\s*项', 'g'), (m, n) => pl(n, 'item')],
    [new RegExp(N + '\\s*枚\\s*(?:章|印章|[Ss]tamps?)', 'g'), (m, n) => pl(n, 'stamp')], [new RegExp(N + '\\s*家', 'g'), (m, n) => pl(n, 'shop')],
    [new RegExp(N + '\\s*座城', 'g'), (m, n) => pl(n, 'city', 'cities')], [new RegExp(N + '\\s*棵(?:\\s*Christmas\\s*树|圣诞树)?', 'g'), (m, n) => pl(n, 'tree')],
    [/Christmas\s*树/g, 'Christmas trees'],
    [new RegExp(N + '\\s*条对话', 'g'), (m, n) => pl(n, 'message')], [new RegExp(N + '\\s*个?(?:节点|nodes?)', 'g'), (m, n) => pl(n, 'stop')],
    [new RegExp('(\\d\\.\\d)\\s*分', 'g'), '$1 ★'], [new RegExp(N + '\\s*分(?!钟)', 'g'), (m, n) => `${n} pts`],
    [new RegExp(N + '\\s*(?:个|枚|张|份|条|位)(?=\\s|$|[A-Za-z·,])', 'g'), '$1'], [new RegExp(N + '\\s*(?:米)', 'g'), '$1 m'],
    // English-side wording from the dictionary
    [new RegExp(N + '\\s*枚\\s*Chein', 'g'), (m, n) => `${n} Chein ${one(n) ? 'stamp' : 'stamps'}`],
    [/(\d+ chapters?),?\s+(\d+ stops?)/g, '$1 · $2'],
    [/^(\s*)(from|expires|closes|ages|age|within|by|about|in) (?=[\d¥A-Z])/, (m, sp, w) => sp + w[0].toUpperCase() + w.slice(1) + ' '],
    [/(\d) -(year|digit|day|minute)/g, '$1-$2'], [/(\d+(?:\.\d+)?) km\s*多/g, '$1+ km'],
    [/再\s*([\d,]+)\s*XP to next level/g, '$1 XP to next level'], [/Keep exploring\s*(\d+)\s*days?/g, '$1-day streak'], [/^(\d+)\s+[Oo]nline\b/, '$1 online'], [/^Message # /, 'Message #'],
    [/(^|[^\d.])(\d{1,2})\.(\d{1,2})\s+(\d{1,2}:\d{2})/g, (m, pre, mo, d, t) => (+mo >= 1 && +mo <= 12 && +d >= 1 && +d <= 31 ? `${pre}${MON[mo - 1]} ${+d}, ${t}` : m)],
    [/(\d{1,2}:\d{2})\s+[-–]\s+(\d{1,2}:\d{2})/g, '$1–$2'],
    [/(\d)\s+h\b(?!\s*\d)/g, '$1h'], [/\b(\d+) times\b/g, (m, n) => (n === '1' ? 'once' : n === '2' ? 'twice' : m)],
  ];
  // glossary consistency across the 11k-entry dictionary (English side)
  const GLOSS = [
    [/\b[Tt]ickets [Ww]allet\b/g, 'Tickets'], [/\bclub managers?\b/g, (m) => (m.endsWith('s') ? 'club hosts' : 'club host')], [/\b[Cc]lub manager\b/g, 'Club host'],
    [/\bLog in\b/g, 'Sign in'], [/\blog in\b/g, 'sign in'], [/\bLogged in\b/g, 'Signed in'], [/\blogged in\b/g, 'signed in'], [/\bLog out\b/g, 'Sign out'], [/\blog out\b/g, 'sign out'],
    [/\bCodex\b/g, 'Collection'], [/\bStart Roam\b/g, 'Start roaming'], [/\bCity Coins\b/g, 'Coins'], [/\bcity coins\b/g, 'coins'],
    [/\bFree explore\b/g, 'Free Explore'], [/\bCity orienteering\b/g, 'City Orienteering'], [/\bcity orienteering\b/g, 'City Orienteering'], [/\bCity monopoly\b/g, 'City Monopoly'], [/\bRoam passport\b/g, 'Roam Passport'],
    [/\bAyou\b/g, 'A-You'], [/\bEXP\b/g, 'XP'], [/\bClub Manager\b/g, 'Club Host'], [/\bLevel-up XP\b/g, 'XP to next level'], [/\bMine is empty\b/g, 'Nothing here yet'], [/\bJoined by me\b/g, 'Joined'],
  ];
  // singular agreement for "1 <plural>"
  const PLURAL = 'members|groups|upcoming groups|games|stops|chapters|events|items|tickets|posts|stamps|reviews|nodes|shops|days|weeks|people|players|comments|likes|replies|photos|stores|cities|trees|lamps|steps|orders|coupons|friends|followers|badges|seals|cards|clubs|themes|templates|routes|spots|places|messages|votes|views|tasks|teams|rounds|points|pts|times|hours|minutes|results|versions|sessions|applications|requests|participants|signups|sign-ups|spots left|seats|entries|years|months|merchants|channels|attendees'.split('|');
  const singular = { people: 'person', 'upcoming groups': 'upcoming group', 'spots left': 'spot left', replies: 'reply', cities: 'city', entries: 'entry', pts: 'pt', times: 'time' };
  const PL_RE = new RegExp('(^|[^\\d.,/])1\\s+(' + PLURAL.join('|') + ')\\b', 'g');
  const fixPlural = (s) => s.replace(PL_RE, (m, pre, w) => `${pre}1 ${singular[w] || w.replace(/ies$/, 'y').replace(/s$/, '')}`);

  const CJK = /[一-鿿]/;
  const PUNCT = [[/，\s*/g, ', '], [/。\s*/g, '. '], [/；\s*/g, '; '], [/：\s*/g, ': '], [/、\s*/g, ', '], [/！\s*/g, '! '], [/？\s*/g, '? '],
    [/「\s*/g, '“'], [/\s*」/g, '”'], [/『\s*/g, '“'], [/\s*』/g, '”'], [/（\s*/g, ' ('], [/\s*）/g, ')'], [/《\s*/g, '“'], [/\s*》/g, '”'], [/～/g, '~']];
  // nodes that are only one glyph but still have a clear English rendering
  const GLYPH = { 例: 'Example', 起: 'from', 约: 'about', 含: 'incl.', 场: 'session', 张: '', 份: '', 枚: '', 再: '', 个: '', 位: '' };

  function fixText(v) {
    if (!v || !/\S/.test(v)) return v;
    const t = v.trim();
    if (Object.prototype.hasOwnProperty.call(GLYPH, t)) return v.replace(t, GLYPH[t]);
    if (/^(online|pts)$/.test(t)) return v.replace(t, t === 'online' ? 'Online' : t);
    let s = v;
    const hadCjk = CJK.test(s);
    if (hadCjk || /\d/.test(s)) for (const [re, to] of R) { re.lastIndex = 0; s = s.replace(re, to); }
    const latin = (s.match(/[A-Za-z]/g) || []).length;
    if (latin >= 2 && !CJK.test(s)) for (const [re, to] of PUNCT) s = s.replace(re, to);
    if (latin >= 2) {
      // proto.js re-translates any node that still has CJK and strips the space before "·"; only space it out once the
      // node is fully English, otherwise the two observers would undo each other forever
      if (!CJK.test(s)) s = s.replace(/([^\s·])·/g, '$1 ·').replace(/·(?=[^\s·])/g, '· ');
      for (const [re, to] of GLOSS) s = s.replace(re, to);
      s = s.replace(/\bin (\d+) s\b/g, 'in $1s').replace(/(^|[\s(])"([^"\n]{1,60})"(?=[\s,.;:!?)]|$)/g, '$1“$2”');
      s = fixPlural(s);
      s = s.replace(/ {2,}/g, ' ').replace(/\s+([,.;:!?)])/g, '$1').replace(/\(\s+/g, '(');
      s = s.replace(/ \. /g, '. ').replace(/(^|[^.])\.\.(?!\.)/g, '$1.').replace(/,\s*\./g, '.');
      // keep the node's own leading/trailing whitespace, drop what the rewrite added
      const lead = /^\s/.test(v) ? v.match(/^\s+/)[0] : ''; const tail = /\s$/.test(v) ? v.match(/\s+$/)[0] : '';
      s = lead + s.trim() + tail;
    }
    return s;
  }
  P.enFix = fixText;

  /* Whole strings that start with a number: merge.py drops dictionary keys that begin with a digit, so these are keyed
     by the original Chinese (MutationObserver oldValue) and swapped in after proto.js has rewritten the node. */
  const EXACT = {
    '3 公里多，穿运动鞋。线索设计很用心。': '3+ km. Wear sneakers — the clues are really well made.',
    '1930 年的红瓦牌楼至今稳稳立在梧桐树影里。': 'The 1930 red-tile archway still stands in the shade of the plane trees.',
    '1937 年的一个清晨，城里的钟楼一夜之间停摆。七十年后，有人在老建筑的门牌、窗棂和奠基石上留下了一串年份。\n\n你会收到第一张线索卡：从思南路出发，读懂每一栋房子开口说的那一年。': "One morning in 1937, the city's clock tower stopped overnight. Seventy years later, someone left a trail of years on the door plates, window frames, and cornerstones of old buildings.\n\nYou'll get the first clue card: start on Sinan Road and read the year each house tells you.",
    '15 天内常来一次，它就一直是你的。': 'Visit at least once every 15 days and it stays yours.',
    '3–14 岁可用家庭票；15 岁及以上请买标准票。核销时可能会核对年龄。': 'Ages 3–14 can use a family ticket; ages 15 and up need a standard ticket. Age may be checked at entry.',
    '7 天没人来，租金减半；15 天没人来，店会被收回。': 'No visitors for 7 days halves the rent; after 15 days, the shop is taken back.',
    '12 公里慢骑，中途在四行仓库停留拍照，自备头盔。': '12 km easy ride with a photo stop at the Sihang Warehouse. Bring your own helmet.',
    '19:50 在老码头 3 号门集合，等齐了一起开第四章。': "Meet at Old Dock Gate 3 at 19:50; once everyone's here, we start Chapter 4 together.",
    '15 分钟内走到外白渡桥并打卡，奖励 ✦50 和一枚"桥"字印。距离 640 m，步行约 9 分钟。': 'Walk to Waibaidu Bridge and check in within 15 min for ✦50 and a “Bridge” seal. 640 m away, about a 9-minute walk.',
    '60 秒内找到三个红色邮筒': 'Find three red mailboxes in 60 seconds',
    '60 秒猜出招牌。': 'Guess the sign in 60 seconds.',
    '90 秒找细节': 'Spot the detail in 90 seconds',
    '5 个检查点，60 分钟，越快越高分': '5 checkpoints, 60 minutes — the faster, the higher your score',
    '2–4 人接力，故事走向由你们决定。': '2–4 players take turns — you decide where the story goes.',
    '70 分以上算完成。换个角度避开反光试试。': '70 points or more counts. Try another angle to avoid glare.',
    '70 分以上就算完成这一站': '70 points or more clears this stop',
    '300 米内，精度放宽最多 200 米': 'Within 300 m; accuracy relaxed by up to 200 m',
    '1 年前的今天，你在外滩': 'A year ago today, you were on the Bund',
    '2 人同玩一张票': '2 people share one ticket',
    '6 家里体验了 4 家 · 集到 4 枚印章': 'Visited 4 of 6 shops · 4 stamps collected',
    '10 座城 · 88 棵圣诞树 · 一个狄更斯的圣诞故事': '10 cities · 88 Christmas trees · one Dickens Christmas story',
    '11 座城的圣诞树': "Christmas trees in 11 cities",
    '+64 城币 · 声望 +3 · 新占 1 店': '+64 Coins · Reputation +3 · 1 new shop',
    '12 人已报名 · 不可编辑': "12 signed up · can't edit",
    '1 张未核销的报名': '1 unredeemed sign-up',
    '7 天无人到访': 'No visitors for 7 days',
    '20场以上': '20+ events',
  };
  const EXACT_T = {}; Object.keys(EXACT).forEach((k) => { EXACT_T[k.trim()] = EXACT[k]; });

  /* ---------------- 3. context overrides ---------------- */
  // [selector, exact current text, replacement]
  const CTX = [
    ['.tabbar [data-tab="clubs"] span', 'Club', 'Clubs'],
    ['.screen[data-page="clubs"] .lt', 'Club', 'Clubs'], ['.screen[data-page="clubs"] .nav .t', 'Club', 'Clubs'],
    ['.screen[data-page="me"] .seg *', 'Mine', 'Profile'], ['.screen[data-page="me"] .seg *', 'Overview', 'Profile'],
  ];

  let busy = false;
  /* Loop guard: some page modules re-render text when they see a mutation. If one keeps restoring what this file
     rewrites, the two would ping-pong forever and freeze the page. Each element may be rewritten a few times per
     second at most; after that it is left as proto.js translated it. */
  const hits = new WeakMap();
  let passSeen = new Set();
  const canTouch = (el) => { if (!el) return false; const now = Date.now(); const h = hits.get(el) || { n: 0, t: now }; if (passSeen.has(el)) return h.n < 5; passSeen.add(el); if (now - h.t > 1000) { h.n = 0; h.t = now; } h.n++; hits.set(el, h); if (h.n === 5) console.warn('[zz-en] loop guard: leaving element alone', (el.outerHTML || '').slice(0, 160)); return h.n < 5; };
  const ATTRS = ['placeholder', 'aria-label', 'title'];
  const lsDone = new WeakSet();
  function pass(root) {
    if (!isEn() || !root) return;
    busy = true;
    try {
      if (root.nodeType === 3) root = root.parentNode;
      if (!root || !root.ownerDocument) return;
      const w = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
      let n;
      while ((n = w.nextNode())) {
        const pe = n.parentElement; if (!pe || pe.closest('script,style')) continue;
        const nt = pe.closest('[translate="no"],.notranslate');
        if (nt) {
          // pages/channel/zz-fix.js blanket-marks every single-glyph element translate="no" (meant for avatar initials and
          // seals). Measure words / labels in GLYPH are not decorative, so they still get English unless a seal module
          // marked them explicitly (data-no-tr).
          const t = n.nodeValue.trim();
          if (Object.prototype.hasOwnProperty.call(GLYPH, t) && !nt.closest('[data-no-tr],[data-no-tr-seal],.seal,.stamp,.ink') && nt === pe && canTouch(pe)) n.nodeValue = n.nodeValue.replace(t, GLYPH[t]);
          continue;
        }
        const v = n.nodeValue; let f = fixText(v);
        const prev = n.previousSibling;
        if (prev && prev.nodeType === 1 && /^[A-Za-z“"(]/.test(f) && /[.!?:;,]$/.test(prev.textContent || '')) f = ' ' + f;
        if (f !== v && canTouch(pe)) n.nodeValue = f;
        // decorative letter-spacing reads as S P A C E D  O U T in English: tame it on multi-word Latin labels
        if (!lsDone.has(pe) && /[A-Za-z]{2,}\s+[A-Za-z]{2,}/.test(f)) { lsDone.add(pe); const ls = parseFloat(getComputedStyle(pe).letterSpacing); const fs = parseFloat(getComputedStyle(pe).fontSize); if (ls > 0 && fs && ls / fs > 0.07) pe.classList.add('en-ls'); }
      }
      if (root.querySelectorAll) {
        [root, ...root.querySelectorAll('[placeholder],[aria-label],[title]')].forEach((el) => ATTRS.forEach((a) => { const v = el.getAttribute && el.getAttribute(a); if (v) { const f = fixText(v); if (f !== v && canTouch(el)) el.setAttribute(a, f); } }));
        const scope = root.closest ? (root.closest('.phone') || root) : root;
        CTX.forEach(([sel, from, to]) => scope.querySelectorAll(sel).forEach((el) => { if (el.childElementCount === 0 && el.textContent.trim() === from && canTouch(el)) el.textContent = to; }));
      }
    } finally { busy = false; }
  }
  P.enPass = pass;

  const phone = document.getElementById('phone') || document.body;
  let queued = new Set(); let raf = 0;
  const flush = () => { raf = 0; const q = queued; queued = new Set(); passSeen = new Set(); q.forEach((el) => { if (el && el.isConnected) pass(el); }); };
  new MutationObserver((ms) => {
    if (busy || !isEn()) return;
    ms.forEach((m) => {
      if (m.type === 'characterData') {
        const o = m.oldValue && EXACT_T[m.oldValue.trim()];
        if (o && m.target.nodeValue !== o && canTouch(m.target.parentElement)) { busy = true; m.target.nodeValue = o; busy = false; }
        if (m.target.parentNode) queued.add(m.target.parentNode);
      }
      else if (m.type === 'attributes') queued.add(m.target);
      else m.addedNodes.forEach((x) => queued.add(x.nodeType === 3 ? x.parentNode : x));
    });
    // run in the same task after proto.js's own observer has translated, but before paint
    if (!raf) { raf = 1; Promise.resolve().then(flush); }
  }).observe(phone, { subtree: true, childList: true, characterData: true, characterDataOldValue: true, attributes: true, attributeFilter: ATTRS });
  // first full pass once the app has started and translated
  const kick = () => setTimeout(() => pass(phone), 60);
  if (document.readyState === 'complete') kick(); else window.addEventListener('load', kick);
  setTimeout(() => pass(phone), 1500);
})(window.Proto);
