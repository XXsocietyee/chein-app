/* studio2-games · 给章节加一个游戏 (ui2-1222). New page id, opened from the story editor.
   Spec: handoff/ui2-1222/r2-phones.html section #gp, phone 1 pick · phone 2 write.
   1 pick: a tall sheet over the editor. Search on top, a black stage, then six groups of icons. Tapping an icon puts the
     game on the stage; five of them can be played there at once. Search matches the name and the hint, not the group.
   2 write: 写内容 / 试一下. The form is built from ten row types; each of the 42 games lists its rows and limits as data.
   States: normal (pick), group, search, none, write, dup, nook, few, try, solved, loading, error. */
(function (P) {
  'use strict';
  const ID = 'studio2-games';
  const esc = P.esc;
  const reduce = () => { try { return matchMedia('(prefers-reduced-motion: reduce)').matches; } catch (e) { return false; } };

  Object.assign(P.stateNames, { group: '换一组', search: '搜索 · 有结果', none: '搜索 · 没有', write: '写内容', dup: '写错 · 重复', nook: '写错 · 没有对的', few: '写错 · 太少', try: '试一下', solved: '试一下 · 排对了' });
  P.parents[ID] = 'studio2-editor';

  /* ---------------- icons (spec symbol sheet) ---------------- */
  const PATHS = {
    back: '<path d="M15 5l-7 7 7 7"/>', x: '<path d="M6 6l12 12M18 6L6 18"/>', check: '<path d="M5 12.5l4.5 4.5L19 7"/>',
    plus: '<path d="M12 5v14M5 12h14"/>', grip: '<path d="M5 9h14M5 15h14"/>', sea: '<circle cx="11" cy="11" r="6.5"/><path d="M16 16l4 4"/>',
    minus: '<path d="M5 12h14"/>', warn: '<path d="M12 4l9 16H3z"/><path d="M12 10v4M12 17h.01"/>', swap: '<path d="M4 9h14l-3.5-3.5M20 15H6l3.5 3.5"/>',
  };
  const ic = (n) => `<svg class="i" viewBox="0 0 24 24" aria-hidden="true">${PATHS[n] || ''}</svg>`;
  const svg = (d) => `<svg class="i" viewBox="0 0 24 24" aria-hidden="true"><path d="${d}"/></svg>`;

  /* ---------------- the 42 games: [id, name, hint, icon] in six groups (verbatim from the spec) ---------------- */
  const GM = [['随机与计时', [['coinFlip', '抛硬币', '', 'M12 3a9 9 0 100 18 9 9 0 000-18zM9.5 9.5h5M12 9.5V16'], ['diceRoll', '掷骰子', '', 'M7 4h10a3 3 0 013 3v10a3 3 0 01-3 3H7a3 3 0 01-3-3V7a3 3 0 013-3zM9 9h.01M15 15h.01M15 9h.01M9 15h.01'], ['reaction', '反应挑战', '', 'M13 3L5 14h6l-1 7 8-11h-6z'], ['ballShake', '摇动挑战', '摇够次数就过关', 'M8 5h8v14H8zM4.5 9v6M19.5 9v6'], ['quietHold', '静止保持', '拿稳几秒，不要动', 'M12 3v18M7 8v8M17 8v8M3 11v2M21 11v2'], ['countdown', '倒计时', '时间到之前按下去', 'M7 3h10M7 21h10M8 3c0 5 8 5 8 9s-8 4-8 9M16 3c0 5-8 5-8 9s8 4 8 9'], ['stopwatch', '秒表', '凭感觉停在指定的秒数', 'M12 6a7.5 7.5 0 100 15 7.5 7.5 0 000-15zM12 10v4M10 3h4'], ['random', '随机抽取', '从你写的几项里抽一个', 'M4 8h3c5 0 5 8 10 8h3M17 13l3 3-3 3M4 16h3M14 8h6M17 5l3 3-3 3']]],
    ['问答与剧情', [['qa', '知识问答', '2 到 8 个选项，一个对的', 'M5 5h14v10H11l-4 4v-4H5zM9 10h6'], ['branch', '剧情分支', '每个选择有自己的结果', 'M12 21v-7M12 14c0-4-6-3-6-9M12 14c0-4 6-3 6-9M3.5 7.5L6 5l2.5 2.5M15.5 7.5L18 5l2.5 2.5'], ['trueFalse', '判断题', '真的还是假的', 'M4 12l3 3 5-6M15 9l5 6M20 9l-5 6'], ['typeIn', '输入短答', '打出一样的字才算对', 'M4 7h16v10H4zM8 10v4M12 14h4'], ['estimate', '数字估算', '猜一个数，差一点也算', 'M5 17V9M9.5 17v-5M14 17V7M18.5 17v-3M3 20h18'], ['predict', '结果预测', '猜猜接下来会怎样', 'M12 4a7 7 0 00-4 12.7V19h8v-2.3A7 7 0 0012 4zM10 22h4'], ['blindTaste', '盲猜风味', '看线索，猜味道', 'M6 4h12l-1.5 7a4.6 4.6 0 01-9 0zM12 15v5M8.5 20h7'], ['profile', '偏好画像', '选你喜欢的，给一段话', 'M12 4a4 4 0 100 8 4 4 0 000-8zM5 20c0-4 3-6 7-6s7 2 7 6'], ['note', '封存短笺', '写一张，只有自己看', 'M4 6h16v12H4zM4 7l8 6 8-6'], ['diyName', '自由命名', '给它起个名字', 'M4 20l1-4L16.5 4.5l3 3L8 19z'], ['musicCorner', '音乐角', '听一段，认出来', 'M9 18V6l10-2v12M9 18a2.5 2.5 0 11-5 0 2.5 2.5 0 015 0zM19 16a2.5 2.5 0 11-5 0 2.5 2.5 0 015 0z']]],
    ['排序、配对与交换', [['sort', '顺序排列', '', 'M8 5v14M5 16l3 3 3-3M14 7h6M14 12h5M14 17h3'], ['match', '左右配对', '左边连右边', 'M5 6h.01M5 12h.01M5 18h.01M19 6h.01M19 12h.01M19 18h.01M7 6l10 6M7 12l10-6M7 18h10'], ['classify', '双组分类', '每样东西放进一组', 'M4 5h7v14H4zM13 5h7v14h-7z'], ['compare', '比较双选', '挑出符合的两项', 'M4 18V9h6v9zM14 18V5h6v13z'], ['pricePair', '价格配对', '找出对的两个价签', 'M4 12V5h7l9 9-7 7zM8 9h.01'], ['silentOrder', '默契排序', '不说话，一起排好', 'M5 7h9M5 12h14M5 17h6'], ['barter', '物品交换', '用一件换一件', 'M4 9h14l-3.5-3.5M20 15H6l3.5 3.5']]],
    ['图像与文字', [['scratchCard', '刮刮卡', '', 'M4 6h16v12H4zM7 14l4-5 3 4 3-4'], ['jigsaw', '九宫格拼图', '把九块拼回去', 'M4 4h16v16H4zM4 9.3h16M4 14.6h16M9.3 4v16M14.6 4v16'], ['bingo', '九宫格连线', '连成三格就过关', 'M5 5h.01M12 5h.01M19 5h.01M5 12h.01M19 12h.01M5 19h.01M12 19h.01M5 5l14 14'], ['hiddenObject', '寻找目标', '在一堆里找到它', 'M11 4.5a6.5 6.5 0 100 13 6.5 6.5 0 000-13zM16 16l4 4M11 9v4M9 11h4'], ['imageGuess', '看图猜物', '看一眼，说是什么', 'M4 5h16v14H4zM4 16l5-5 4 4 2-2 5 5'], ['hangman', '猜字拼词', '一个字一个字猜', 'M5 6h4v5H5zM15 6h4v5h-4zM10 13h4v5h-4z']]],
    ['探索与档案', [['scan', '扫指定码', '扫到贴在现场的码', 'M4 8V5.5A1.5 1.5 0 015.5 4H8M16 4h2.5A1.5 1.5 0 0120 5.5V8M20 16v2.5a1.5 1.5 0 01-1.5 1.5H16M8 20H5.5A1.5 1.5 0 014 18.5V16M7 12h10'], ['walk', '距离探索', '走够 10 到 300 米', 'M12 21s-6.5-5.7-6.5-11a6.5 6.5 0 0113 0c0 5.3-6.5 11-6.5 11zM12 8v4'], ['photoCheck', '图像识别', '拍到指定的东西', 'M4 8h3l1.5-2.5h7L17 8h3v11H4zM12 10a3.2 3.2 0 100 6.4 3.2 3.2 0 000-6.4z'], ['compass', '方向探索', '转到对的方向', 'M12 3a9 9 0 100 18 9 9 0 000-18zM15.5 8.5l-2 5-5 2 2-5z'], ['steps', '步数', '走够 5 到 300 步', 'M8 4c2 0 3 2 3 5s-1 4-3 4-2.5-2-2.5-4.5S6.5 4 8 4zM16 9c2 0 2.5 2 2.5 4.5S17.5 18 16 18s-3-1-3-4 1-5 3-5zM7 16h2.5M14.5 21H17']]],
    ['创作与时段', [['timeWindow', '限时开放', '只在这段时间能答', 'M12 4a8 8 0 100 16 8 8 0 000-16zM12 8v4l3 2'], ['slowTask', '慢动作任务', '慢慢做，做满几秒', 'M4 16c4 0 4-8 8-8s4 8 8 8'], ['shout', '发声挑战', '喊出来，或者点四下', 'M5 10v4h3l5 4V6l-5 4zM16.5 9a4 4 0 010 6M19 6.5a8 8 0 010 11'], ['mixer', '声音混合', '推到对的位置', 'M6 4v16M12 4v16M18 4v16M4 15h4M10 8h4M16 13h4'], ['dailySign', '每日签到', '来一次，盖一次', 'M5 6h14v14H5zM5 10h14M9 4v4M15 4v4M9.5 15l2 2 3.5-4']]]];
  const ALL = GM.flatMap(([h, a]) => a.map((x) => ({ id: x[0], name: x[1], hint: x[2], icon: x[3], group: h })));
  const byId = (id) => ALL.find((g) => g.id === id);

  /* ---------------- row types and limits per game (data, not 42 screens) ----------------
     question{need} · answer{min,max,pool?,code?} · options{min,max,ok,fixed?,out?,off?} · order{min,max}
     pairs{min,max,level?,pick?} · groups{min,max} · number{min,max} (tolerance, unit) · count{min,max,unit,def,choices?}
     window · picture · none. Limits follow the studio engine (StudioKitRules.parse): every option, item and label
     is one line of at most 80 characters with no "|". */
  const Q = { t: 'question', need: true };
  const Qo = { t: 'question', need: false };
  const cnt = (min, max, unit, def) => ({ t: 'count', min, max, unit, def });
  const opt = (min, max, ok, fixed) => ({ t: 'options', min, max, ok, fixed });
  const OUT = (min, max) => ({ t: 'options', min, max, ok: 0, out: true }); // each choice has its own result line
  const OFF = { t: 'options', min: 2, max: 2, ok: 1, off: true }; // 到不了现场也能过关
  const PIC = { t: 'picture' };
  const ROWS = {
    coinFlip: [{ t: 'none' }], diceRoll: [{ t: 'none' }],
    reaction: [Qo, cnt(300, 10000, '毫秒', 1000)], ballShake: [Qo, cnt(3, 24, '次', 10)], quietHold: [Qo, cnt(2, 15, '秒', 5)],
    countdown: [Qo, cnt(3, 30, '秒', 10)], stopwatch: [Qo, cnt(2, 30, '秒', 5)], random: [Qo, opt(2, 8, 0)],
    qa: [Q, opt(2, 8, 1)], branch: [Q, OUT(2, 4)], trueFalse: [Q, opt(2, 2, 1, ['对', '错'])], typeIn: [Q, { t: 'answer', min: 1, max: 20 }],
    estimate: [Q, { t: 'number', min: 0, max: 999999 }], predict: [Q, opt(2, 8, 1)], blindTaste: [Q, opt(2, 6, 1)], profile: [Q, OUT(2, 6)],
    note: [Q], diyName: [Q], musicCorner: [Q, opt(3, 8, 1)],
    sort: [Q, { t: 'order', min: 2, max: 8 }], match: [Q, { t: 'pairs', min: 2, max: 4 }], classify: [Q, { t: 'groups', min: 2, max: 8 }],
    compare: [Q, opt(3, 8, 2)], pricePair: [Q, opt(3, 8, 2)], silentOrder: [Q, { t: 'order', min: 2, max: 8 }], barter: [Q, { t: 'pairs', min: 2, max: 4, pick: true }],
    scratchCard: [{ t: 'answer', min: 1, max: 16 }], jigsaw: [PIC], bingo: [Qo, opt(9, 9, 0)], hiddenObject: [Q, opt(3, 8, 1)],
    imageGuess: [Q, PIC, opt(2, 6, 1)], hangman: [Qo, { t: 'answer', min: 2, max: 8, pool: { min: 5, max: 16 } }],
    scan: [{ t: 'answer', min: 3, max: 24, code: 'CHEIN-' }, OFF], walk: [Qo, cnt(10, 300, '米', 50), OFF],
    photoCheck: [Q, { t: 'count', min: 0, max: 2, unit: '', def: 0, choices: ['矩形', '文字', '条码'] }, OFF],
    compass: [Qo, cnt(0, 359, '度', 90), OFF], steps: [Qo, cnt(5, 300, '步', 30), OFF],
    timeWindow: [Q, { t: 'window' }, OFF], slowTask: [Q, cnt(2, 30, '秒', 8)], shout: [Qo], mixer: [Qo, { t: 'pairs', min: 2, max: 4, level: true }], dailySign: [{ t: 'none' }],
  };
  /* the ten built-in pictures for 九宫格拼图 and 看图猜物 */
  const PICS = [
    ['moon', '月亮', 'M20 14.5A8 8 0 119.5 4a6.5 6.5 0 0010.5 10.5z'],
    ['sun', '太阳', 'M12 8a4 4 0 100 8 4 4 0 000-8zM12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4'],
    ['star', '星星', 'M12 3l2.8 5.7 6.2.9-4.5 4.4 1.1 6.2L12 17.3l-5.6 2.9 1.1-6.2L3 9.6l6.2-.9z'],
    ['leaf', '叶子', 'M5 19C5 10 10 5 20 4c-1 10-6 15-15 15zM5 19l8-8'],
    ['key', '钥匙', 'M8 11a4 4 0 100 8 4 4 0 000-8zM11 13l9-9M17 7l2 2M15 9l2 2'],
    ['boat', '帆船', 'M3 16h18l-2.5 4h-13zM12 3v13M12 4l6 9h-6'],
    ['bird', '鸟', 'M4 13c3 0 5-2 6-5 1-2 3-3 5-3s3 1 3.5 2.5L21 8l-2.5 1c0 5-4 9-9 9H4l3-3c-2 0-3-1-3-2z'],
    ['clock', '时钟', 'M12 3a9 9 0 100 18 9 9 0 000-18zM12 7v5l3 2'],
    ['door', '门', 'M6 21V4a1 1 0 011-1h10a1 1 0 011 1v17M3 21h18M14.5 12h.01'],
    ['bell', '铃铛', 'M6 16v-5a6 6 0 0112 0v5l1.5 2h-15zM10 20a2 2 0 004 0'],
  ];
  P.studio2Games = { ALL, ROWS, PICS }; // read-only, for the review panel and tests

  /* ---------------- content (in memory for this tab) ---------------- */
  const blank = (id) => {
    const c = { q: '' };
    ROWS[id].forEach((r) => {
      if (r.t === 'answer') { c.answer = ''; if (r.pool) c.pool = ''; }
      if (r.t === 'options') { c.opts = r.fixed ? r.fixed.slice() : Array(r.min).fill(''); c.ok = []; if (r.out) c.outs = Array(r.min).fill(''); }
      if (r.t === 'order') c.order = ['', ''];
      if (r.t === 'pairs') { c.pairs = [['', r.level ? 1 : ''], ['', r.level ? 2 : '']]; if (r.pick) c.ok = []; }
      if (r.t === 'groups') c.groups = [{ n: '', items: [''] }, { n: '', items: [''] }];
      if (r.t === 'number') { c.num = ''; c.tol = ''; c.unit = ''; }
      if (r.t === 'count') c.count = r.def;
      if (r.t === 'window') { c.from = '09:00'; c.to = '18:00'; }
      if (r.t === 'picture') c.pic = '';
    });
    return c;
  };
  const SORT0 = () => ({ q: '从北往南，把它们排好。', order: ['外白渡桥', '外滩源 33 号', '和平饭店', '海关大楼'] });
  const M = { cur: 'diceRoll', game: 'sort', search: '', content: { sort: SORT0() }, show: false };
  const content = (id) => (M.content[id] = M.content[id] || blank(id));

  /* ---------------- validation (one function per row type) ---------------- */
  const trim = (s) => String(s == null ? '' : s).trim();
  const dupIn = (a) => { const s = a.map(trim).filter(Boolean); return new Set(s).size !== s.length; };
  // one line, at most n characters, no "|" (the engine's field separator)
  const badText = (s, n = 80) => [...trim(s)].length > n || /[|\n\r\u0000-\u001f\u007f]/.test(String(s == null ? '' : s));
  const TEXT80 = '每项最多 80 字，不能有 | 或换行';
  const V = {
    question: (r, c) => (r.need && !trim(c.q) ? '写一个问题' : ''),
    answer: (r, c) => {
      if (r.code) {
        const s = trim(c.answer).toUpperCase();
        if (!s) return '写码的结尾';
        if (!/^[A-Z0-9]+$/.test(s) || s.length < r.min || s.length > r.max) return `结尾 ${r.min} 到 ${r.max} 个字母或数字`;
        return '';
      }
      const a = [...trim(c.answer)];
      if (!a.length) return '写答案';
      if (a.length < r.min || a.length > r.max) return `答案 ${r.min} 到 ${r.max} 个字`;
      if (badText(c.answer)) return TEXT80;
      if (r.pool) {
        const p = [...trim(c.pool).replace(/[\s,，、]/g, '')];
        if (new Set(p).size !== p.length) return '备选字有重复';
        if (p.length < r.pool.min || p.length > r.pool.max) return `备选字 ${r.pool.min} 到 ${r.pool.max} 个`;
        if (p.includes('|')) return TEXT80;
        if (a.some((ch) => !p.includes(ch))) return '备选字里要有答案的每个字';
      }
      return '';
    },
    options: (r, c) => {
      const o = c.opts || [];
      if (o.some((x) => !trim(x))) return '有空的项';
      if (o.length < r.min) return `至少 ${r.min} 项`;
      if (o.length > r.max) return `最多 ${r.max} 项`;
      if (o.some((x) => badText(x))) return TEXT80;
      if (dupIn(o)) return '有重复的项';
      if (r.out) {
        const outs = c.outs || [];
        if (outs.length !== o.length || outs.some((x) => !trim(x))) return '每个选择都要写选了之后';
        if (outs.some((x) => badText(x, 300))) return '选了之后最多 300 字，不能有 | 或换行';
      }
      if (r.off && trim(c.answer)) { const code = trim(c.answer).toUpperCase(); if (o.some((x) => x.toUpperCase().includes(code))) return '选项里不能有码'; }
      const k = (c.ok || []).filter((i) => i < o.length).length;
      if (r.ok === 1 && k !== 1) return k ? '只能有一个对的' : '还没选对的一项';
      if (r.ok === 2 && k !== 2) return '选两个对的';
      return '';
    },
    order: (r, c) => {
      const o = (c.order || []).map(trim).filter(Boolean);
      if (o.length < r.min) return `至少 ${r.min} 项`;
      if (o.length > r.max) return `最多 ${r.max} 项`;
      if ((c.order || []).some((x) => badText(x))) return TEXT80;
      if (dupIn(o)) return '有重复的项';
      return '';
    },
    pairs: (r, c) => {
      const p = c.pairs || [];
      if (p.length < r.min) return `至少 ${r.min} ${r.pick ? '行' : '对'}`;
      if (p.length > r.max) return `最多 ${r.max} ${r.pick ? '行' : '对'}`;
      if (p.some(([a, b]) => !trim(a) || (!r.level && !trim(b)))) return r.pick ? '两边每行都要写' : '每对两边都要写';
      if (r.level && p.some(([, b]) => !(b >= 0 && b <= 3))) return '位置 0 到 3';
      if (p.some(([a, b]) => badText(a) || (!r.level && badText(b)))) return TEXT80;
      // the engine needs every text unique across both columns
      if (r.level ? dupIn(p.map((x) => x[0])) : dupIn(p.map((x) => x[0]).concat(p.map((x) => x[1])))) return '有重复的项';
      if (r.pick) { const k = c.ok || []; if (!(k.length === 2 && k[0] >= 0 && k[0] < p.length && k[1] >= 0 && k[1] < p.length)) return '两边各标一个对的'; }
      return '';
    },
    groups: (r, c) => {
      const g = c.groups || [];
      if (g.some((x) => !trim(x.n))) return '两组都要起名';
      const items = g.map((x) => x.items.map(trim).filter(Boolean));
      if (items.some((x) => !x.length)) return '两组都要放东西';
      const n = items[0].length + items[1].length;
      if (n < r.min || n > r.max) return `一共 ${r.min} 到 ${r.max} 样`;
      if (g.some((x) => badText(x.n) || x.items.some((t) => badText(t)))) return TEXT80;
      if (dupIn(items.flat())) return '有重复的项';
      return '';
    },
    number: (r, c) => {
      const n = trim(c.num); const t = trim(c.tol);
      if (n === '' || !/^(0|[1-9]\d*)$/.test(n)) return '写一个整数';
      if (+n < r.min || +n > r.max) return `${r.min} 到 ${r.max}`;
      if (t !== '' && (!/^(0|[1-9]\d*)$/.test(t) || +t > r.max)) return '误差写一个整数';
      if (!trim(c.unit)) return '写单位';
      if (badText(c.unit)) return TEXT80;
      return '';
    },
    count: (r, c) => (!(Number.isInteger(+c.count) && +c.count >= r.min && +c.count <= r.max) ? `${r.min} 到 ${r.max} ${r.unit}` : ''),
    // the window may run past midnight; only the same start and end is wrong
    window: (r, c) => (!c.from || !c.to ? '写开始和结束' : c.to === c.from ? '开始和结束不能相同' : ''),
    picture: (r, c) => (PICS.some((x) => x[0] === c.pic) ? '' : '选一张图'),
    none: () => '',
  };
  const errors = (id, c) => ROWS[id].map((r) => ({ t: r.t, e: V[r.t](r, c) })).filter((x) => x.e);
  P.studio2Games.validate = (id, c) => errors(id, c).map((x) => x.e);

  /* shuffle that never returns the solved order when there are 2 or more different rows */
  const shuffle = (a) => {
    const s = a.slice();
    for (let i = s.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [s[i], s[j]] = [s[j], s[i]]; }
    if (new Set(a).size > 1 && s.join('\u0001') === a.join('\u0001')) s.push(s.shift()); // a rotation differs unless all rows are equal
    return s;
  };
  P.studio2Games.shuffle = shuffle;
  const search = (q) => { q = trim(q); return GM.map(([h, a]) => [h, a.filter((x) => !q || x[1].includes(q) || x[2].includes(q))]).filter((x) => x[1].length); };
  P.studio2Games.search = search;

  /* ---------------- styles (every rule under .studio2-games) ---------------- */
  const CSS = `
.phone:has(.studio2-games-scr:not(.under):not(.leave)) .status{color:#111}
.phone:has(.studio2-games-scr:not(.under):not(.leave)) .status svg{filter:invert(1) brightness(.1)}
.studio2-games-scr{background:#fff!important;overflow:hidden!important}
.studio2-games{position:absolute;inset:0;color:#111;font:14px/1.5 -apple-system,BlinkMacSystemFont,"PingFang SC","Helvetica Neue",sans-serif;-webkit-font-smoothing:antialiased;overflow:hidden;background:#fff}
.studio2-games svg.i{width:20px;height:20px;stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
.studio2-games button{font:inherit;-webkit-tap-highlight-color:transparent;transition:transform .16s cubic-bezier(.2,.8,.2,1)}
.studio2-games button:active{transform:scale(.97)}
.studio2-games :focus-visible{outline:2px solid #000;outline-offset:2px}
.studio2-games .g-stg :focus-visible{outline-color:#fff}
.studio2-games .g-rb{width:38px;height:38px;border-radius:50%;background:#fff;color:#111;display:flex;align-items:center;justify-content:center;box-shadow:0 1px 2px rgba(0,0,0,.05),0 6px 18px rgba(0,0,0,.07);border:0;padding:0;cursor:pointer;flex:0 0 auto}
.studio2-games .g-rb.k{background:#000;color:#fff}
.studio2-games .g-rb svg.i{width:19px;height:19px}
/* pick sheet */
.studio2-games .g-bhd{position:absolute;inset:0;background:#cfd0d0}
.studio2-games .g-shp{position:absolute;left:0;right:0;top:54px;bottom:0;background:#f3f4f4;border-radius:32px 32px 0 0;overflow:hidden;display:flex;flex-direction:column}
.studio2-games.g-in .g-shp{animation:g-up .42s cubic-bezier(.2,.9,.25,1) both}
@keyframes g-up{from{transform:translateY(100%)}to{transform:none}}
.studio2-games .g-hx{display:flex;align-items:center;gap:10px;padding:14px 14px 0}
.studio2-games .g-hx .g-rb{box-shadow:none;background:#e6e7e7;width:40px;height:40px}
.studio2-games .g-sea{flex:1;height:40px;border-radius:20px;background:#fff;display:flex;align-items:center;gap:8px;padding:0 13px;color:#8a8a8a}
.studio2-games .g-sea input{border:0;background:none;outline:none;font:15.5px/1 -apple-system,"PingFang SC",sans-serif;color:#111;width:100%;min-width:0}
.studio2-games .g-sea input::-webkit-search-cancel-button{display:none}
.studio2-games .g-sea svg.i{width:17px;height:17px}
.studio2-games .g-sea .g-clr{border:0;background:#c7c7c9;color:#fff;width:18px;height:18px;border-radius:50%;padding:0;display:none;align-items:center;justify-content:center;cursor:pointer;flex:0 0 auto}
.studio2-games .g-sea .g-clr svg.i{width:11px;height:11px;stroke-width:2.6}
.studio2-games .g-sea.has .g-clr{display:flex}
.studio2-games .g-stg{margin:12px 14px 0;background:#111;color:#fff;border-radius:28px;height:258px;position:relative;overflow:hidden;flex:0 0 auto}
.studio2-games .g-pa{position:absolute;inset:0 0 62px;display:flex;align-items:center;justify-content:center;user-select:none;-webkit-user-select:none}
.studio2-games .g-nm{position:absolute;left:18px;right:12px;bottom:12px;display:flex;align-items:center;justify-content:space-between}
.studio2-games .g-nm b{font-size:21px;font-weight:700;letter-spacing:-.01em}
.studio2-games .g-nm button{border:0;height:40px;border-radius:20px;background:#fff;color:#000;font-weight:600;font-size:15px;padding:0 18px;cursor:pointer}
.studio2-games .g-gl{flex:1;overflow-y:auto;scrollbar-width:none;padding:6px 14px 30px}
.studio2-games .g-gl::-webkit-scrollbar{display:none}
.studio2-games .g-gl h5{font-size:15px;font-weight:700;padding:14px 4px 9px;margin:0}
.studio2-games .g-gd{display:grid;grid-template-columns:repeat(4,1fr);gap:12px 8px}
.studio2-games .g-gd button{border:0;background:none;color:#111;padding:0;font-size:11.5px;line-height:1.3;display:flex;flex-direction:column;align-items:center;gap:6px;cursor:pointer}
.studio2-games .g-gd span{width:60px;height:60px;border-radius:18px;background:#fff;display:flex;align-items:center;justify-content:center;transition:background .2s,color .2s}
.studio2-games .g-gd span svg.i{width:26px;height:26px;stroke-width:1.6}
.studio2-games .g-gd button.on span{background:#111;color:#fff}
.studio2-games .g-gd button.on{font-weight:700}
.studio2-games .g-non{color:#8a8a8a;font-size:15px;text-align:center;padding:40px 0}
/* playable previews */
.studio2-games .g-coin{width:118px;height:118px;position:relative;transform-style:preserve-3d;transition:transform 1.1s cubic-bezier(.2,.7,.2,1);cursor:pointer;border:0;background:none;padding:0}
.studio2-games .g-med{position:absolute;inset:0;border-radius:50%;display:flex;align-items:center;justify-content:center;font-weight:800;color:#2f3236;font-size:44px;backface-visibility:hidden;-webkit-backface-visibility:hidden;background:radial-gradient(circle at 32% 26%,#fff 0,#e9ebee 18%,#b9bdc3 46%,#8e939a 62%,#d6d9dd 78%,#73787f 100%);box-shadow:inset 0 0 0 2px rgba(255,255,255,.55),inset 0 -6px 14px rgba(0,0,0,.35),0 8px 22px rgba(0,0,0,.55)}
.studio2-games .g-med:before{content:"";position:absolute;inset:9%;border-radius:50%;border:1.5px solid rgba(60,64,70,.45);box-shadow:inset 0 1px 0 rgba(255,255,255,.7)}
.studio2-games .g-med span{text-shadow:0 1px 0 rgba(255,255,255,.75),0 -1px 0 rgba(0,0,0,.25);font-family:"Songti SC","STSong",serif;position:relative}
.studio2-games .g-med:last-child{transform:rotateX(180deg)}
.studio2-games .g-cubew{perspective:600px;border:0;background:none;padding:30px;cursor:pointer}
.studio2-games .g-cube{width:84px;height:84px;position:relative;transform-style:preserve-3d;transition:transform 1.2s cubic-bezier(.2,.75,.2,1)}
.studio2-games .g-cube i{position:absolute;inset:0;border-radius:15px;background:linear-gradient(145deg,#fff,#dcdee1);display:grid;grid-template:repeat(3,1fr)/repeat(3,1fr);padding:13px;box-shadow:inset 0 0 0 1px rgba(0,0,0,.08)}
.studio2-games .g-cube i u{width:14px;height:14px;border-radius:50%;background:#111;place-self:center}
.studio2-games .g-scrh{position:relative;width:236px;height:128px;border-radius:20px;background:#fff;color:#111;display:flex;align-items:center;justify-content:center;font:600 19px/1.4 "Songti SC","STSong",serif;text-align:center}
.studio2-games .g-scrh canvas{position:absolute;inset:0;width:100%;height:100%;border-radius:20px;cursor:grab;touch-action:none}
.studio2-games .g-srt{width:232px}
.studio2-games .g-srt .g-it{height:42px;border-radius:14px;background:#2a2a2d;display:flex;align-items:center;justify-content:space-between;padding:0 14px;font-size:15px;font-weight:600;margin-bottom:6px;cursor:grab;touch-action:none;transition:background .3s,color .3s}
.studio2-games .g-srt.ok .g-it{background:#fff;color:#000}
.studio2-games .g-it.drag{z-index:5;position:relative;box-shadow:0 12px 30px rgba(0,0,0,.35)}
.studio2-games .g-rea{width:100%;height:100%;border:0;background:#1b1b1d;color:#fff;font-size:20px;font-weight:700;cursor:pointer;transition:background .05s,color .05s}
.studio2-games .g-rea:active{transform:none}
.studio2-games .g-rea.go{background:#fff;color:#000}
.studio2-games .g-bigi{display:flex;flex-direction:column;align-items:center;gap:14px;color:#fff;text-align:center;font-size:14.5px;padding:0 34px}
.studio2-games .g-bigi svg.i{width:74px;height:74px;stroke-width:1.1}
/* write */
.studio2-games .g-scroll{position:absolute;inset:0;overflow-y:auto;scrollbar-width:none;background:#f3f4f4}
.studio2-games .g-scroll::-webkit-scrollbar{display:none}
.studio2-games .g-in2{padding:54px 14px 40px}
.studio2-games .g-hd1{display:flex;align-items:center;justify-content:space-between;gap:10px;padding:4px 0 0}
.studio2-games .g-sgm{display:flex;background:#e6e7e7;border-radius:19px;padding:3px;height:38px;position:relative}
.studio2-games .g-sgm button{border:0;background:none;color:#6b6b6b;font-size:13.5px;font-weight:600;padding:0 13px;border-radius:16px;position:relative;z-index:1;cursor:pointer;white-space:nowrap}
.studio2-games .g-sgm button.on{color:#111}
.studio2-games .g-sgm i{position:absolute;top:3px;bottom:3px;left:0;border-radius:16px;background:#fff;box-shadow:0 1px 3px rgba(0,0,0,.12);transition:transform .34s cubic-bezier(.2,.9,.25,1.08),width .34s cubic-bezier(.2,.9,.25,1.08)}
.studio2-games .g-H{font-size:33px;font-weight:800;letter-spacing:-.015em;line-height:1.14;padding:16px 4px 0}
.studio2-games .g-S{color:#7a7a7a;font-size:13.5px;padding:4px 4px 16px;font-variant-numeric:tabular-nums}
.studio2-games .g-qi{background:#fff;border-radius:24px;padding:16px 18px;font-size:20px;font-weight:700;line-height:1.4;outline:none;margin-top:4px;min-height:60px}
.studio2-games .g-qi.sm{font-size:16.5px;font-weight:600;min-height:0}
.studio2-games [data-ph]:empty:before{content:attr(data-ph);color:#b3b3b3;pointer-events:none}
.studio2-games .g-lst{background:#fff;border-radius:24px;padding:4px 0;margin-top:10px}
.studio2-games .g-lst .g-it{display:grid;grid-template-columns:50px 1fr 44px;align-items:center;min-height:54px;font-size:16.5px;font-weight:600;background:#fff;border-radius:16px}
.studio2-games .g-lst .g-n{width:26px;height:26px;border-radius:50%;background:#111;color:#fff;font-size:12.5px;display:flex;align-items:center;justify-content:center;margin-left:14px;font-variant-numeric:tabular-nums;border:0;padding:0;transition:background .3s,color .3s,box-shadow .3s}
.studio2-games .g-lst .g-t{outline:none;padding:12px 0;min-width:0;overflow-wrap:anywhere}
.studio2-games .g-lst .g-g{color:#b5b5b5;cursor:grab;touch-action:none;height:44px;width:44px;display:flex;align-items:center;justify-content:center;border:0;background:none;padding:0}
.studio2-games .g-lst .g-g:active{transform:none}
.studio2-games .g-lst.try .g-n{background:#fff;color:#111;box-shadow:inset 0 0 0 1.5px #c6c6c6}
.studio2-games .g-lst.good .g-n{background:#111;color:#fff;box-shadow:none}
.studio2-games .g-lst.try .g-it,.studio2-games .g-lst.try .g-g{cursor:grab}
.studio2-games .g-lst .g-o{width:26px;height:26px;border-radius:50%;margin-left:14px;border:0;padding:0;background:#fff;box-shadow:inset 0 0 0 1.5px #c6c6c6;color:#fff;display:flex;align-items:center;justify-content:center;cursor:pointer;position:relative}
.studio2-games .g-lst .g-o:after{content:"";position:absolute;inset:-9px}
.studio2-games .g-lst .g-o svg.i{width:15px;height:15px;stroke-width:2.4;opacity:0}
.studio2-games .g-lst .g-o.on{background:#111;box-shadow:none}
.studio2-games .g-lst .g-o.on svg.i{opacity:1}
.studio2-games .g-lst .g-o.no{cursor:default;background:#111;color:#fff;font-size:12.5px;font-weight:600;box-shadow:none}
.studio2-games .g-lst .g-o.no:after{display:none}
.studio2-games .g-lst .g-del{color:#b5b5b5}
.studio2-games .g-lst .g-pr{display:grid;grid-template-columns:1fr 22px 1fr 44px;align-items:center;min-height:54px;padding-left:16px;font-size:16px;font-weight:600}
.studio2-games .g-lst .g-pr .g-t{padding:12px 0}
.studio2-games .g-lst .g-pr svg.i{width:16px;height:16px;color:#b5b5b5}
.studio2-games .g-lv{display:flex;gap:4px}
.studio2-games .g-lv button{width:30px;height:30px;border-radius:9px;border:0;background:#efefef;color:#6b6b6b;font-weight:600;cursor:pointer;padding:0}
.studio2-games .g-lv button.on{background:#111;color:#fff}
.studio2-games .g-lst.err,.studio2-games .g-qi.err,.studio2-games .g-card.err{box-shadow:inset 0 0 0 1.5px #111}
.studio2-games .g-it.dupe .g-t{text-decoration:underline wavy #8a8a8a;text-underline-offset:5px}
.studio2-games .g-em{display:flex;align-items:center;gap:6px;font-size:13px;font-weight:600;color:#111;padding:8px 6px 0}
.studio2-games .g-em svg.i{width:15px;height:15px}
.studio2-games .g-addr{display:flex;align-items:center;gap:10px;height:52px;padding:0 14px;margin-top:10px;background:#fff;border-radius:20px;font-size:15.5px;font-weight:600;border:0;width:100%;color:#111;cursor:pointer}
.studio2-games .g-card{background:#fff;border-radius:24px;padding:14px 18px;margin-top:10px}
.studio2-games .g-card label{display:block;color:#7a7a7a;font-size:12.5px;font-weight:600;margin-bottom:4px}
.studio2-games .g-card input{border:0;outline:none;background:none;font:600 20px/1.3 -apple-system,"PingFang SC",sans-serif;color:#111;width:100%;padding:4px 0}
.studio2-games .g-card input::placeholder{color:#b3b3b3}
.studio2-games .g-two{display:grid;grid-template-columns:1fr 1fr;gap:10px}
.studio2-games .g-two .g-card{margin-top:10px}
.studio2-games .g-stp{display:flex;align-items:center;justify-content:space-between;gap:10px}
.studio2-games .g-stp b{font-size:34px;font-weight:700;letter-spacing:-.02em;font-variant-numeric:tabular-nums}
.studio2-games .g-stp b small{font-size:15px;color:#7a7a7a;font-weight:600;margin-left:4px}
.studio2-games .g-stp .g-rb{box-shadow:none;background:#efefef;width:44px;height:44px}
.studio2-games .g-card input[type=range]{-webkit-appearance:none;appearance:none;height:4px;border-radius:2px;background:#e6e7e7;margin:16px 0 6px;padding:0}
.studio2-games .g-card input[type=range]::-webkit-slider-thumb{-webkit-appearance:none;width:28px;height:28px;border-radius:50%;background:#fff;box-shadow:0 1px 4px rgba(0,0,0,.25),0 0 0 .5px rgba(0,0,0,.08)}
.studio2-games .g-card input[type=range]::-moz-range-thumb{width:28px;height:28px;border-radius:50%;background:#fff;border:0;box-shadow:0 1px 4px rgba(0,0,0,.25)}
.studio2-games .g-rng{display:flex;justify-content:space-between;color:#9a9a9a;font-size:12px;font-variant-numeric:tabular-nums}
.studio2-games .g-gh{display:flex;align-items:center;gap:8px;padding:12px 16px 4px;font-size:13px;font-weight:700;color:#7a7a7a}
.studio2-games .g-gh .g-t{outline:none;color:#111;font-size:15px}
.studio2-games .g-nb{background:#fff;border-radius:24px;padding:22px 18px;margin-top:10px;color:#7a7a7a;font-size:15px;text-align:center}
.studio2-games .g-tst{background:#111;color:#fff;border-radius:28px;height:258px;position:relative;overflow:hidden;margin-top:10px}
.studio2-games .g-tst .g-pa{inset:0}
.studio2-games .g-ans{display:flex;gap:8px;margin-top:10px}
.studio2-games .g-ans .g-card{flex:1;margin:0}
.studio2-games .g-kb{height:52px;border-radius:26px;background:#000;color:#fff;font-weight:600;font-size:16.5px;display:flex;align-items:center;justify-content:center;gap:7px;border:0;padding:0 22px;cursor:pointer}
.studio2-games .g-lst.try .g-it.hit .g-n,.studio2-games .g-lst.try .g-it.hit .g-o{background:#111;color:#fff;box-shadow:none}
.studio2-games .g-lst.try .g-it.miss{opacity:.45}
/* engine rows: off-site answer, outcomes, code, choice, pictures, barter */
.studio2-games .g-lb{font-size:13px;font-weight:700;color:#7a7a7a;padding:16px 6px 0}
.studio2-games .g-oc{padding:0 16px 10px 64px;margin-top:-6px}
.studio2-games .g-oc .g-t{display:block;outline:none;font-size:14px;font-weight:500;color:#555;border-left:2px solid #e6e7e7;padding:2px 0 2px 10px;overflow-wrap:anywhere}
.studio2-games .g-code{display:flex;align-items:center;gap:2px;min-width:0}
.studio2-games .g-code b{font:600 20px/1.3 ui-monospace,Menlo,monospace;color:#7a7a7a;flex:0 0 auto}
.studio2-games .g-code input{font-family:ui-monospace,Menlo,monospace;text-transform:uppercase;min-width:0}
.studio2-games .g-chs{display:flex;background:#efefef;border-radius:14px;padding:3px;gap:3px;margin-top:6px}
.studio2-games .g-chs button{flex:1;min-width:0;border:0;background:none;height:38px;border-radius:11px;font-weight:600;color:#6b6b6b;cursor:pointer}
.studio2-games .g-chs button.on{background:#111;color:#fff}
.studio2-games .g-pics{display:flex;gap:4px;margin-top:8px}
.studio2-games .g-pics button{flex:1 1 0;min-width:0;max-width:44px;aspect-ratio:1;border:0;border-radius:10px;background:#efefef;color:#111;display:flex;align-items:center;justify-content:center;padding:0;cursor:pointer}
.studio2-games .g-pics button svg.i{width:62%;height:62%}
.studio2-games .g-pics button.on{background:#111;color:#fff}
.studio2-games .g-lst .g-pr.pick{grid-template-columns:44px minmax(0,1fr) 18px minmax(0,1fr) 44px 36px;padding-left:0}
.studio2-games .g-lst .g-pr.pick .g-o{margin-left:9px}
.studio2-games .g-lst .g-pr.pick.try{grid-template-columns:minmax(0,1fr) 22px minmax(0,1fr);padding:4px 10px;gap:0}
.studio2-games .g-ph{display:grid;grid-template-columns:1fr 1fr;padding:12px 16px 0 52px}
.studio2-games .g-lst.try .g-ph{padding-left:16px}
.studio2-games .g-tb{border:0;background:none;color:inherit;font:inherit;text-align:left;cursor:pointer;min-height:44px;padding:0 8px;border-radius:12px;overflow-wrap:anywhere}
.studio2-games .g-lst .g-it.g-tb{width:100%;padding:0}
.studio2-games .g-pr .g-tb.on{background:#111;color:#fff}
.studio2-games .g-o.no.g-hol{background:#fff;color:#111;box-shadow:inset 0 0 0 1.5px #c6c6c6}
.studio2-games .g-ans .g-card{display:flex;align-items:center;gap:6px;min-width:0}
.studio2-games .g-un{color:#7a7a7a;font-size:15px;font-weight:600;flex:0 0 auto}
.studio2-games .g-two>.g-card{min-width:0}
.studio2-games .g-card input{min-width:0}
/* loading · error */
.studio2-games .g-sk{background:#e6e7e7;border-radius:12px;position:relative;overflow:hidden}
.studio2-games .g-sk:after{content:"";position:absolute;inset:0;background:linear-gradient(100deg,transparent 20%,rgba(255,255,255,.6) 50%,transparent 80%);animation:g-sh 1.3s linear infinite;transform:translateX(-100%)}
@keyframes g-sh{to{transform:translateX(100%)}}
.studio2-games .g-skg{display:grid;grid-template-columns:repeat(4,1fr);gap:12px 8px;padding:20px 14px}
.studio2-games .g-skg i{width:60px;height:60px;border-radius:18px;justify-self:center}
.studio2-games .g-er{flex:1;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:6px;padding:0 40px 80px;text-align:center}
.studio2-games .g-er .g-ib{width:56px;height:56px;border-radius:50%;background:#fff;display:flex;align-items:center;justify-content:center;margin-bottom:8px}
.studio2-games .g-er b{font-size:18px}
.studio2-games .g-er p{color:#7a7a7a;font-size:14px;margin:0 0 14px}
@media (prefers-reduced-motion: reduce){
.studio2-games *,.studio2-games *:before,.studio2-games *:after{transition:none!important;animation:none!important}
}`;
  if (!document.getElementById('studio2-games-css')) { const st = document.createElement('style'); st.id = 'studio2-games-css'; st.textContent = CSS; document.head.appendChild(st); }

  /* ---------------- drag to reorder (pointer), as in the spec; arrows on the handle for keyboard and VoiceOver ---------------- */
  function sortable(L, handle, done) {
    let d = null; let y0 = 0;
    L.addEventListener('pointerdown', (e) => { const h = e.target.closest(handle); if (!h || !L.contains(h)) return; d = h.closest('.g-it'); y0 = e.clientY; d.classList.add('drag'); try { d.setPointerCapture(e.pointerId); } catch (er) { /* synthetic event */ } e.preventDefault(); });
    L.addEventListener('pointermove', (e) => {
      if (!d) return;
      const k = L.getBoundingClientRect().height / (L.offsetHeight || 1) || 1;
      let dy = (e.clientY - y0) / k;
      const sw = (n) => { const a = d.offsetTop; const o = n.offsetTop; if (n.offsetTop > d.offsetTop) n.after(d); else n.before(d); const s = d.offsetTop - a; y0 += s * k; dy -= s; if (n.animate && !reduce()) n.animate([{ transform: `translateY(${o - n.offsetTop}px)` }, { transform: 'none' }], { duration: 240, easing: 'cubic-bezier(.2,.8,.2,1)' }); };
      const nx = d.nextElementSibling; const pv = d.previousElementSibling;
      if (nx && nx.matches('.g-it') && dy > nx.offsetHeight / 2) sw(nx); else if (pv && pv.matches('.g-it') && dy < -pv.offsetHeight / 2) sw(pv);
      d.style.transform = `translateY(${dy}px)`;
    });
    const up = () => { if (!d) return; const n = d; const t = n.style.transform; d = null; n.classList.remove('drag'); n.style.transform = ''; if (n.animate && !reduce()) n.animate([{ transform: t || 'none' }, { transform: 'none' }], { duration: 280, easing: 'cubic-bezier(.2,.9,.25,1.1)' }); if (done) done(); };
    L.addEventListener('pointerup', up); L.addEventListener('pointercancel', up);
    L.addEventListener('keydown', (e) => {
      const h = e.target.closest(handle); if (!h || (e.key !== 'ArrowUp' && e.key !== 'ArrowDown')) return;
      const it = h.closest('.g-it'); const n = e.key === 'ArrowUp' ? it.previousElementSibling : it.nextElementSibling;
      if (!n || !n.matches('.g-it')) return; e.preventDefault();
      if (e.key === 'ArrowUp') n.before(it); else n.after(it);
      h.focus(); if (done) done();
    });
  }

  /* ---------------- stage: five playable previews, the rest icon + hint (ported from the spec) ---------------- */
  let timer = 0;
  const PLAY = {
    coinFlip(pa) {
      pa.innerHTML = '<button class="g-coin" aria-label="抛硬币"><span class="g-med"><span>城</span></span><span class="g-med"><span>瘾</span></span></button>';
      let r = 0; const c = pa.querySelector('.g-coin');
      c.onclick = () => { r += 360 * 4 + (Math.random() > 0.5 ? 180 : 0); c.style.transform = `rotateX(${r}deg)`; };
      timer = setTimeout(() => c.isConnected && c.click(), 350);
    },
    diceRoll(pa) {
      const dot = { 1: [5], 2: [1, 9], 3: [1, 5, 9], 4: [1, 3, 7, 9], 5: [1, 3, 5, 7, 9], 6: [1, 3, 4, 6, 7, 9] };
      const f = [['1', 'translateZ(42px)'], ['6', 'rotateY(180deg) translateZ(42px)'], ['3', 'rotateY(90deg) translateZ(42px)'], ['4', 'rotateY(-90deg) translateZ(42px)'], ['2', 'rotateX(90deg) translateZ(42px)'], ['5', 'rotateX(-90deg) translateZ(42px)']];
      pa.innerHTML = '<button class="g-cubew" aria-label="掷骰子"><div class="g-cube">' + f.map(([n, t]) => `<i style="transform:${t}">${[1, 2, 3, 4, 5, 6, 7, 8, 9].map((k) => (dot[n].includes(k) ? `<u style="grid-area:${Math.ceil(k / 3)}/${((k - 1) % 3) + 1}"></u>` : '')).join('')}</i>`).join('') + '</div></button>';
      const c = pa.querySelector('.g-cube'); let x = -24; let y = 28; c.style.transform = `rotateX(${x}deg) rotateY(${y}deg)`;
      const w = pa.querySelector('.g-cubew');
      w.onclick = () => { x = -24 + 360 * (1 + Math.floor(Math.random() * 2)) + 90 * Math.floor(Math.random() * 4); y = 28 + 360 * (1 + Math.floor(Math.random() * 2)) + 90 * Math.floor(Math.random() * 4); c.style.transform = `rotateX(${x}deg) rotateY(${y}deg)`; };
      timer = setTimeout(() => c.isConnected && w.click(), 350);
    },
    reaction(pa) {
      pa.innerHTML = '<button class="g-rea">点一下开始</button>';
      const b = pa.querySelector('.g-rea'); let s = 0; let t = 0;
      b.onpointerdown = () => {
        if (s === 0 || s === 3) { s = 1; b.className = 'g-rea'; b.textContent = '等它变白'; timer = setTimeout(() => { s = 2; t = performance.now(); b.className = 'g-rea go'; b.textContent = '点！'; }, 900 + Math.random() * 1600); }
        else if (s === 1) { clearTimeout(timer); s = 3; b.textContent = '太早了，再来'; }
        else if (s === 2) { s = 3; b.className = 'g-rea'; b.textContent = Math.round(performance.now() - t) + ' 毫秒'; }
      };
      b.onkeydown = (e) => { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); b.onpointerdown(); } };
    },
    scratchCard(pa, text) {
      pa.innerHTML = `<div class="g-scrh">${esc(text || '信在邮筒里')}<canvas width="472" height="256" role="img" aria-label="刮开"></canvas></div>`;
      const c = pa.querySelector('canvas'); const g = c.getContext('2d');
      const k = g.createLinearGradient(0, 0, 472, 256); k.addColorStop(0, '#c9ccd1'); k.addColorStop(0.45, '#eceef0'); k.addColorStop(1, '#a9adb3');
      g.fillStyle = k; g.fillRect(0, 0, 472, 256); g.fillStyle = 'rgba(0,0,0,.35)'; g.font = '600 30px -apple-system,PingFang SC'; g.textAlign = 'center'; g.fillText('刮开看看', 236, 138);
      g.globalCompositeOperation = 'destination-out'; g.lineWidth = 62; g.lineCap = 'round';
      let d = 0; let n = 0;
      const p = (e) => { const r = c.getBoundingClientRect(); return [((e.clientX - r.left) * 472) / r.width, ((e.clientY - r.top) * 256) / r.height]; };
      const clear = () => { c.style.transition = 'opacity .4s'; c.style.opacity = 0; c.style.pointerEvents = 'none'; };
      c.onpointerdown = (e) => { d = 1; try { c.setPointerCapture(e.pointerId); } catch (er) { /* synthetic */ } g.beginPath(); g.moveTo(...p(e)); };
      c.onpointermove = (e) => { if (!d) return; g.lineTo(...p(e)); g.stroke(); g.beginPath(); g.moveTo(...p(e)); if (++n % 8 === 0) { const a = g.getImageData(0, 0, 472, 256).data; let q = 0; for (let i = 3; i < a.length; i += 160) if (!a[i]) q++; if (q / (a.length / 160) > 0.6) clear(); } };
      c.onpointerup = () => { d = 0; };
      c.ondblclick = clear; // tap alternative: double tap reveals
    },
    sort(pa) {
      const A = ['清晨', '中午', '傍晚']; const s = ['傍晚', '清晨', '中午'];
      pa.innerHTML = '<div class="g-srt" role="list" aria-label="拖动排序">' + s.map((x) => `<div class="g-it" role="listitem" tabindex="0" aria-label="${x}，上下方向键移动"><span>${x}</span>${ic('grip')}</div>`).join('') + '</div>';
      const L = pa.querySelector('.g-srt');
      sortable(L, '.g-it', () => L.classList.toggle('ok', [...L.querySelectorAll('.g-it')].map((x) => x.textContent).join() === A.join()));
    },
  };
  const stage = (pa, id, text) => {
    clearTimeout(timer);
    const g = byId(id);
    if (PLAY[id]) PLAY[id](pa, text);
    else pa.innerHTML = `<div class="g-bigi">${svg(g.icon)}<span>${esc(g.hint)}</span></div>`;
  };

  /* ---------------- render: pick ---------------- */
  const gridHTML = (q) => {
    const r = search(q);
    return r.length ? r.map(([h, a]) => `<h5>${esc(h)}</h5><div class="g-gd">${a.map((x) => `<button data-g="${x[0]}" aria-pressed="${x[0] === M.cur}"${x[0] === M.cur ? ' class="on"' : ''}><span>${svg(x[3])}</span>${esc(x[1])}</button>`).join('')}</div>`).join('') : '<div class="g-non">没有这个游戏</div>';
  };
  function pickHTML(state) {
    if (state === 'search') M.search = '排';
    else if (state === 'none') M.search = '滑雪';
    else if (state === 'group') { M.search = ''; M.cur = 'scratchCard'; }
    else if (state === 'loading' || state === 'error') M.search = '';
    else if (state === 'normal' && M.fresh !== false) { M.search = ''; M.cur = 'diceRoll'; }
    M.fresh = false;
    const g = byId(M.cur);
    const head = `<div class="g-hx"><label class="g-sea${M.search ? ' has' : ''}">${ic('sea')}<input type="search" enterkeyhint="search" placeholder="搜游戏，比如「排」" aria-label="搜游戏" value="${esc(M.search)}"><button class="g-clr" data-gx="clear" aria-label="清除">${ic('x')}</button></label><button class="g-rb" data-gx="close" aria-label="关闭">${ic('x')}</button></div>`;
    if (state === 'loading') return `<div class="g-bhd"></div><div class="g-shp" role="status" aria-label="加载中">${head.replace('<input', '<input disabled')}<div class="g-stg g-sk" style="background:#d9dada"></div><div class="g-skg">${'<i class="g-sk"></i>'.repeat(12)}</div></div>`;
    if (state === 'error') return `<div class="g-bhd"></div><div class="g-shp">${head.replace('<input', '<input disabled')}<div class="g-er" role="alert"><div class="g-ib">${ic('warn')}</div><b>游戏列表打不开</b><p>章节没有改动</p><button class="g-kb" data-gx="retry">重试</button></div></div>`;
    return `<div class="g-bhd"></div><div class="g-shp" role="dialog" aria-label="加一个游戏">${head}
      <div class="g-stg" aria-label="舞台"><div class="g-pa"></div><div class="g-nm"><b>${esc(g.name)}</b><button data-gx="add">加入</button></div></div>
      <div class="g-gl">${gridHTML(M.search)}</div></div>`;
  }

  /* ---------------- render: write / try ---------------- */
  const LEAD = {
    order: ['按正确的顺序写，玩家看到时会打乱。', '拖到你认为对的顺序。', '排对了。'],
    options1: ['点圆圈标出对的一项。', '点你认为对的一项。', '答对了。'],
    options2: ['点圆圈标出对的两项。', '点你认为对的两项。', '答对了。'],
    options0: ['每行写一项。', '点一项看看。', ''],
    answer: ['玩家要打出一样的字。', '打出答案。', '答对了。'],
    number: ['写准确的数、允许的误差和单位。', '猜一个数。', '在误差里，算对。'],
    out: ['每个选择写一句选了之后的结果。', '点一项，看它的结果。', ''],
    pick: ['两边各标一个对的。', '两边各点一个。', '换对了。'],
    code: ['写贴在现场的码。', '打出码的结尾。', '答对了。'],
  };
  const mainRow = (id) => ROWS[id].find((r) => r.t !== 'question') || ROWS[id][0];
  const leadKey = (id) => { const r = mainRow(id); return r.t === 'options' ? (r.out ? 'out' : 'options' + r.ok) : r.t === 'pairs' && r.pick ? 'pick' : r.t === 'answer' && r.code ? 'code' : r.t; };
  const lead = (id, k) => { const L = LEAD[leadKey(id)]; return L ? L[k] : (k === 0 ? byId(id).hint : ''); };

  const errLine = (e) => (e ? `<div class="g-em" role="alert">${ic('warn')}${esc(e)}</div>` : '');
  function rowsHTML(id, c, show) {
    const errs = show ? errors(id, c) : [];
    const E = (t) => (errs.find((x) => x.t === t) || {}).e || '';
    return ROWS[id].map((r) => {
      const e = E(r.t);
      if (r.t === 'question') return `<div class="g-qi${r.need ? '' : ' sm'}${e ? ' err' : ''}" contenteditable="true" spellcheck="false" role="textbox" data-f="q" data-ph="${r.need ? '写下问题' : '说明（可不写）'}" aria-label="问题">${esc(c.q)}</div>${errLine(e)}`;
      if (r.t === 'none') return '<div class="g-nb">这个游戏不用写内容</div>';
      if (r.t === 'answer' && r.code) return `<div class="g-card${e ? ' err' : ''}"><label>码 · ${r.min}–${r.max} 个字母或数字</label><div class="g-code"><b aria-hidden="true">${esc(r.code)}</b><input data-f="answer" maxlength="${r.max}" value="${esc(c.answer)}" placeholder="ABC123" autocomplete="off" autocapitalize="characters" spellcheck="false" aria-label="码的结尾，前面是 ${esc(r.code)}"></div></div>${errLine(e)}`;
      if (r.t === 'answer') return `<div class="g-card${e ? ' err' : ''}"><label>${id === 'scratchCard' ? '刮开后的字' : '答案'} · ${r.min}–${r.max} 字</label><input data-f="answer" maxlength="${r.max}" value="${esc(c.answer)}" placeholder="写答案" autocomplete="off"></div>${r.pool ? `<div class="g-card"><label>备选字 · ${r.pool.min}–${r.pool.max} 个，不重复</label><input data-f="pool" value="${esc(c.pool)}" placeholder="比如：邮差梧桐老周信" autocomplete="off"></div>` : ''}${errLine(e)}`;
      if (r.t === 'options') {
        const dupes = new Set(); const seen = new Set(); c.opts.forEach((x) => { const k = trim(x); if (k && seen.has(k)) dupes.add(k); seen.add(k); });
        const rows = c.opts.map((t, i) => {
          const mark = r.ok ? `<button class="g-o${c.ok.includes(i) ? ' on' : ''}" data-ok="${i}" aria-label="对的一项" aria-pressed="${c.ok.includes(i)}">${ic('check')}</button>` : `<span class="g-o no" aria-hidden="true">${i + 1}</span>`;
          const del = r.fixed || c.opts.length <= r.min ? '<span></span>' : `<button class="g-g g-del" data-del="${i}" aria-label="删掉第 ${i + 1} 项">${ic('minus')}</button>`;
          const out = r.out ? `<div class="g-oc"><span class="g-t" contenteditable="true" spellcheck="false" role="textbox" data-f="out" data-i="${i}" data-ph="选了之后 · 必填" aria-label="第 ${i + 1} 项选了之后">${esc((c.outs || [])[i] || '')}</span></div>` : '';
          return `<div class="g-it${show && dupes.has(trim(t)) ? ' dupe' : ''}">${mark}<span class="g-t" ${r.fixed ? '' : 'contenteditable="true" spellcheck="false" role="textbox"'} data-f="opt" data-i="${i}" data-ph="${r.out ? `选择 ${i + 1}` : `第 ${i + 1} 项`}" aria-label="第 ${i + 1} 项">${esc(t)}</span>${del}</div>${out}`;
        }).join('');
        return `${r.off ? '<div class="g-lb">到不了现场也能过关</div>' : ''}<div class="g-lst${e ? ' err' : ''}" data-l="opts">${rows}</div>${errLine(e)}${!r.fixed && c.opts.length < r.max ? `<button class="g-addr" data-add="opts">${ic('plus')}加一项</button>` : ''}`;
      }
      if (r.t === 'order') {
        const dupes = new Set(); const seen = new Set(); c.order.forEach((x) => { const k = trim(x); if (k && seen.has(k)) dupes.add(k); seen.add(k); });
        const rows = c.order.map((t, i) => `<div class="g-it${show && dupes.has(trim(t)) ? ' dupe' : ''}"><span class="g-n">${i + 1}</span><span class="g-t" contenteditable="true" spellcheck="false" role="textbox" data-f="ord" data-ph="第 ${i + 1} 项" aria-label="第 ${i + 1} 项">${esc(t)}</span><button class="g-g" data-grip aria-label="移动第 ${i + 1} 项，上下方向键排序">${ic('grip')}</button></div>`).join('');
        return `<div class="g-lst${e ? ' err' : ''}" data-l="order">${rows}</div>${errLine(e)}${c.order.length < r.max ? `<button class="g-addr" data-add="order">${ic('plus')}加一项</button>` : ''}`;
      }
      if (r.t === 'pairs' && r.pick) {
        const k = c.ok || [];
        const mk = (side, i) => `<button class="g-o${k[side] === i ? ' on' : ''}" data-px="${side}" data-i="${i}" aria-label="${side ? '能换的' : '你有的'}第 ${i + 1} 项是对的" aria-pressed="${k[side] === i}">${ic('check')}</button>`;
        const rows = c.pairs.map(([a, b], i) => `<div class="g-pr pick">${mk(0, i)}<span class="g-t" contenteditable="true" spellcheck="false" role="textbox" data-f="pa" data-i="${i}" data-ph="你有的" aria-label="你有的第 ${i + 1} 项">${esc(a)}</span>${ic('swap')}<span class="g-t" contenteditable="true" spellcheck="false" role="textbox" data-f="pb" data-i="${i}" data-ph="能换的" aria-label="能换的第 ${i + 1} 项">${esc(b)}</span>${mk(1, i)}${c.pairs.length > r.min ? `<button class="g-g g-del" data-delp="${i}" aria-label="删掉第 ${i + 1} 行">${ic('minus')}</button>` : '<span></span>'}</div>`).join('');
        return `<div class="g-lst${e ? ' err' : ''}"><div class="g-gh g-ph"><span>你有的</span><span>能换的</span></div>${rows}</div>${errLine(e)}${c.pairs.length < r.max ? `<button class="g-addr" data-add="pairs">${ic('plus')}加一行</button>` : ''}`;
      }
      if (r.t === 'pairs') {
        const rows = c.pairs.map(([a, b], i) => `<div class="g-pr"><span class="g-t" contenteditable="true" spellcheck="false" role="textbox" data-f="pa" data-i="${i}" data-ph="${r.level ? '音轨' : '左边'}" aria-label="第 ${i + 1} 对 左边">${esc(a)}</span>${ic('swap')}${r.level ? `<span class="g-lv" role="radiogroup" aria-label="位置">${[0, 1, 2, 3].map((v) => `<button role="radio" data-lv="${i}" data-v="${v}" aria-checked="${b === v}"${b === v ? ' class="on"' : ''}>${v}</button>`).join('')}</span>` : `<span class="g-t" contenteditable="true" spellcheck="false" role="textbox" data-f="pb" data-i="${i}" data-ph="右边" aria-label="第 ${i + 1} 对 右边">${esc(b)}</span>`}${c.pairs.length > r.min ? `<button class="g-g g-del" data-delp="${i}" aria-label="删掉第 ${i + 1} 对">${ic('minus')}</button>` : '<span></span>'}</div>`).join('');
        return `<div class="g-lst${e ? ' err' : ''}">${rows}</div>${errLine(e)}${c.pairs.length < r.max ? `<button class="g-addr" data-add="pairs">${ic('plus')}加一对</button>` : ''}`;
      }
      if (r.t === 'groups') {
        const total = c.groups.reduce((n, x) => n + x.items.length, 0);
        return c.groups.map((gr, k) => `<div class="g-lst${e ? ' err' : ''}"><div class="g-gh">${k ? '第二组' : '第一组'} · <span class="g-t" contenteditable="true" spellcheck="false" role="textbox" data-f="gn" data-k="${k}" data-ph="组名" aria-label="${k ? '第二组' : '第一组'}组名">${esc(gr.n)}</span></div>${gr.items.map((t, i) => `<div class="g-it"><span class="g-o no" aria-hidden="true">${i + 1}</span><span class="g-t" contenteditable="true" spellcheck="false" role="textbox" data-f="gi" data-k="${k}" data-i="${i}" data-ph="放进这组的东西" aria-label="${k ? '第二组' : '第一组'}第 ${i + 1} 样">${esc(t)}</span><span></span></div>`).join('')}</div>${total < r.max ? `<button class="g-addr" data-add="grp" data-k="${k}">${ic('plus')}加到${k ? '第二组' : '第一组'}</button>` : ''}`).join('') + errLine(e);
      }
      if (r.t === 'number') return `<div class="g-two"><div class="g-card${e ? ' err' : ''}"><label>准确的数</label><input data-f="num" inputmode="numeric" value="${esc(c.num)}" placeholder="0"></div><div class="g-card"><label>误差 ±</label><input data-f="tol" inputmode="numeric" value="${esc(c.tol)}" placeholder="0"></div></div><div class="g-card${e ? ' err' : ''}"><label>单位</label><input data-f="unit" maxlength="80" value="${esc(c.unit)}" placeholder="比如：分钟" autocomplete="off"></div>${errLine(e)}`;
      if (r.t === 'count' && r.choices) return `<div class="g-card${e ? ' err' : ''}"><label>照片里要有</label><div class="g-chs" role="radiogroup" aria-label="照片里要有">${r.choices.map((t, v) => `<button role="radio" data-ch="${v}" aria-checked="${c.count === v}"${c.count === v ? ' class="on"' : ''}>${esc(t)}</button>`).join('')}</div></div>${errLine(e)}`;
      if (r.t === 'picture') return `<div class="g-card${e ? ' err' : ''}"><label>选一张图</label><div class="g-pics" role="radiogroup" aria-label="选一张图">${PICS.map(([k, n, d]) => `<button role="radio" data-pic="${k}" aria-label="${n}" aria-checked="${c.pic === k}"${c.pic === k ? ' class="on"' : ''}>${svg(d)}</button>`).join('')}</div></div>${errLine(e)}`;
      if (r.t === 'count') {
        const step = r.max - r.min > 1000 ? 100 : 1;
        return `<div class="g-card${e ? ' err' : ''}"><div class="g-stp"><button class="g-rb" data-cs="-${step}" aria-label="减少">${ic('minus')}</button><b><span data-cv>${c.count}</span><small>${esc(r.unit)}</small></b><button class="g-rb" data-cs="${step}" aria-label="增加">${ic('plus')}</button></div><input type="range" min="${r.min}" max="${r.max}" step="${step}" value="${c.count}" data-f="count" aria-label="${esc(r.unit)}"><div class="g-rng"><span>${r.min}</span><span>${r.max} ${esc(r.unit)}</span></div></div>${errLine(e)}`;
      }
      if (r.t === 'window') return `<div class="g-two"><div class="g-card${e ? ' err' : ''}"><label>开始</label><input type="time" data-f="from" value="${esc(c.from)}"></div><div class="g-card${e ? ' err' : ''}"><label>结束</label><input type="time" data-f="to" value="${esc(c.to)}"></div></div>${errLine(e)}`;
      return '';
    }).join('');
  }

  function tryHTML(id, c, solved) {
    const r = mainRow(id);
    const off = ROWS[id].find((x) => x.off);
    const q = trim(c.q) ? `<div class="g-qi" aria-live="polite">${esc(c.q)}</div>` : '';
    const optsTry = (o) => `<div class="g-lst try" data-l="tryo">${c.opts.map((t, i) => `<button class="g-it g-tb" data-pick="${i}"><span class="g-o no g-hol">${i + 1}</span><span class="g-t">${esc(t || '—')}</span><span></span></button>`).join('')}</div>`;
    const pic = PICS.find((x) => x[0] === c.pic);
    const picStage = pic ? `<div class="g-tst"><div class="g-pa"><div class="g-bigi">${svg(pic[2])}<span>${esc(pic[1])}</span></div></div></div>` : '';
    let main;
    if (r.t === 'order') {
      const A = c.order.map(trim).filter(Boolean);
      const s = solved ? A : (M.shuf && M.shuf.join('\u0001') !== A.join('\u0001') && M.shuf.slice().sort().join() === A.slice().sort().join() ? M.shuf : (M.shuf = shuffle(A)));
      main = `<div class="g-lst try${solved ? ' good' : ''}" data-l="try">${s.map((t, i) => `<div class="g-it" tabindex="-1"><span class="g-n">${i + 1}</span><span class="g-t">${esc(t)}</span><button class="g-g" data-grip aria-label="移动 ${esc(t)}，上下方向键排序">${ic('grip')}</button></div>`).join('')}</div>`;
    } else if (r.t === 'options' && !r.off && (r.ok || r.out)) main = optsTry(r);
    else if (r.t === 'picture') {
      const o = ROWS[id].find((x) => x.t === 'options');
      main = picStage + (o ? optsTry(o) : '');
    } else if (r.t === 'pairs' && r.pick) {
      main = `<div class="g-lst try" data-l="tryp"><div class="g-gh g-ph"><span>你有的</span><span>能换的</span></div>${c.pairs.map(([a, b], i) => `<div class="g-pr pick try"><button class="g-tb" data-tp="0" data-i="${i}">${esc(a || '—')}</button>${ic('swap')}<button class="g-tb" data-tp="1" data-i="${i}">${esc(b || '—')}</button></div>`).join('')}</div>`;
    } else if (r.t === 'answer' && r.code) main = `<div class="g-ans"><div class="g-card"><div class="g-code"><b aria-hidden="true">${esc(r.code)}</b><input data-f="guess" placeholder="码的结尾" autocomplete="off" autocapitalize="characters" aria-label="码的结尾"></div></div><button class="g-kb" data-gx="guess">试试</button></div>`;
    else if (r.t === 'answer' && id !== 'scratchCard') main = `<div class="g-ans"><div class="g-card"><input data-f="guess" placeholder="打出答案" autocomplete="off" aria-label="答案"></div><button class="g-kb" data-gx="guess">试试</button></div>`;
    else if (r.t === 'number') main = `<div class="g-ans"><div class="g-card"><input data-f="guess" inputmode="numeric" placeholder="0" aria-label="猜一个数">${trim(c.unit) ? `<small class="g-un">${esc(c.unit)}</small>` : ''}</div><button class="g-kb" data-gx="guess">试试</button></div>`;
    else main = `<div class="g-tst"><div class="g-pa" data-stage></div></div>`;
    const alt = off ? `<div class="g-lb">到不了现场也能过关</div>${optsTry(off)}` : '';
    return q + main + alt;
  }

  function writeHTML(state) {
    const id = M.game; const g = byId(id); const c = content(id);
    const t = state === 'try' || state === 'solved';
    const segs = `<div class="g-sgm" role="tablist" aria-label="模式"><i></i><button role="tab" data-v="write" aria-selected="${!t}"${t ? '' : ' class="on"'}>写内容</button><button role="tab" data-v="try" aria-selected="${t}"${t ? ' class="on"' : ''}>试一下</button></div>`;
    const ld = t ? lead(id, state === 'solved' ? 2 : 1) : lead(id, 0);
    return `<div class="g-scroll"><div class="g-in2">
      <div class="g-hd1"><button class="g-rb" data-gx="back" aria-label="返回">${ic('back')}</button>${segs}<button class="g-rb k" data-gx="done" aria-label="完成">${ic('check')}</button></div>
      <div class="g-H">${esc(g.name)}</div><div class="g-S" data-lead aria-live="polite">${esc(ld)}</div>
      <div data-body>${t ? tryHTML(id, c, state === 'solved') : rowsHTML(id, c, M.show)}</div>
    </div></div>`;
  }

  /* ---------------- the page ---------------- */
  P.page({
    id: ID, title: '加一个游戏', area: '主题工作室 · studio2', route: null,
    states: ['normal', 'group', 'search', 'none', 'write', 'dup', 'nook', 'few', 'try', 'solved', 'loading', 'error'],
    refs: {},
    nav: false, tabbar: false,
    render: ({ state, params }) => {
      // opened from the editor's game block ({ ch, game }): start on 写内容 of that game, with what was written last time
      if (params && params.game && byId(params.game) && !params._g) { params._g = 1; M.game = params.game; M.cur = params.game; M.fresh = false; M.search = ''; M.show = false; M.shuf = null; M.view = 'write'; }
      if (M.view && state === 'normal') state = M.view; else M.view = null;
      const pick = ['normal', 'group', 'search', 'none', 'loading', 'error'].includes(state);
      if (!pick) {
        // review panel entry points for the three mistakes: a fresh form that shows its error
        if (M.seeded && !['dup', 'nook', 'few'].includes(state) && errors(M.game, content(M.game)).length) { M.content.sort = SORT0(); M.game = 'sort'; M.show = false; } // leave a review-panel mistake behind
        M.seeded = ['dup', 'nook', 'few'].includes(state);
        if (state === 'dup') { M.game = 'sort'; M.content.sort = { q: '从北往南，把它们排好。', order: ['外白渡桥', '外滩源 33 号', '外白渡桥', '海关大楼'] }; M.show = true; }
        else if (state === 'nook') { M.game = 'qa'; M.content.qa = { q: '海关大楼的钟，三点会敲几下？', opts: ['一下', '三下', '十二下'], ok: [] }; M.show = true; }
        else if (state === 'few') { M.game = 'sort'; M.content.sort = { q: '从北往南，把它们排好。', order: ['外白渡桥'] }; M.show = true; }
        else if (state === 'solved' && mainRow(M.game).t !== 'order') M.game = 'sort';
        if (state === 'solved' && errors('sort', content('sort')).length) M.content.sort = SORT0();
      }
      return `<div class="studio2-games${pick && state === 'normal' && !M.opened ? ' g-in' : ''}" data-g-root>${pick ? pickHTML(state) : writeHTML(state)}</div>`;
    },
    bind: (screen, ctx) => {
      screen.classList.add('studio2-games-scr');
      M.opened = true;
      const root = screen.querySelector('[data-g-root]');
      if (!root) return;
      const st = M.view || ctx.state;
      M.view = null;
      if (root.querySelector('.g-shp')) bindPick(root, st); else bindWrite(root, st);
    },
  });

  const leave = () => { clearTimeout(timer); const s = P.nav.stack(); M.fresh = true; M.opened = false; if (s.length > 1) P.nav.pop(); else P.nav.open('studio2-editor', {}); };

  function bindPick(root, state) {
    const pa = root.querySelector('.g-pa'); const gl = root.querySelector('.g-gl'); const inp = root.querySelector('input'); const sea = root.querySelector('.g-sea');
    root.addEventListener('click', (e) => {
      const b = e.target.closest('[data-gx]');
      if (b) {
        const a = b.dataset.gx;
        if (a === 'close') leave();
        else if (a === 'retry') P.nav.setState('normal');
        else if (a === 'clear') { inp.value = ''; inp.focus(); list(''); }
        else if (a === 'add') { clearTimeout(timer); M.game = M.cur; M.show = false; M.shuf = null; P.nav.setState('write'); }
        return;
      }
      const g = e.target.closest('[data-g]');
      if (g) pick(g.dataset.g);
    });
    if (!pa) return;
    const nm = root.querySelector('.g-nm b');
    function pick(id) {
      M.cur = id; nm.textContent = byId(id).name; stage(pa, id);
      gl.querySelectorAll('[data-g]').forEach((x) => { const on = x.dataset.g === id; x.classList.toggle('on', on); x.setAttribute('aria-pressed', on); });
    }
    function list(q) { M.search = q; sea.classList.toggle('has', !!q); gl.innerHTML = gridHTML(q); gl.scrollTop = 0; }
    inp.addEventListener('input', (e) => { if (!e.isComposing) list(inp.value.trim()); });
    inp.addEventListener('compositionend', () => list(inp.value.trim()));
    inp.addEventListener('keydown', (e) => { if (e.key === 'Escape') { inp.value = ''; list(''); } if (e.key === 'Enter' && !e.isComposing) { const f = gl.querySelector('[data-g]'); if (f) pick(f.dataset.g); inp.blur(); } });
    stage(pa, M.cur);
    if (state === 'group') requestAnimationFrame(() => { const h = [...gl.querySelectorAll('h5')].find((x) => x.textContent === byId(M.cur).group); if (h) gl.scrollTop = h.getBoundingClientRect().top - gl.getBoundingClientRect().top + gl.scrollTop - 4; });
    if (state === 'search' || state === 'none') setTimeout(() => { try { inp.focus({ preventScroll: true }); inp.setSelectionRange(inp.value.length, inp.value.length); } catch (er) { /* hidden */ } }, 60);
  }

  function bindWrite(root, state) {
    const id = M.game; const c = content(id); const body = root.querySelector('[data-body]'); const ld = root.querySelector('[data-lead]');
    const trying = state === 'try' || state === 'solved';
    // segmented: the white block slides to the chosen item
    const sg = root.querySelector('.g-sgm'); const blk = sg.querySelector('i');
    const place = (b, an) => { if (!an) blk.style.transition = 'none'; blk.style.width = b.offsetWidth + 'px'; blk.style.transform = `translateX(${b.offsetLeft}px)`; if (!an) { void blk.offsetWidth; blk.style.transition = ''; } };
    requestAnimationFrame(() => place(sg.querySelector('.on')));
    sg.addEventListener('click', (e) => {
      const b = e.target.closest('button'); if (!b || b.classList.contains('on')) return;
      sg.querySelectorAll('button').forEach((x) => { const on = x === b; x.classList.toggle('on', on); x.setAttribute('aria-selected', on); });
      place(b, true); readAll(); M.shuf = null;
      setTimeout(() => P.nav.setState(b.dataset.v === 'try' ? 'try' : 'write'), reduce() ? 0 : 200);
    });
    const R = (t) => ROWS[id].find((r) => r.t === t);
    // read the form into the content
    function readAll() {
      if (trying) return;
      const q = body.querySelector('[data-f=q]'); if (q) c.q = q.textContent.trim();
      if (R('order')) c.order = [...body.querySelectorAll('[data-f=ord]')].map((x) => x.textContent.trim());
      if (R('options') && !R('options').fixed) c.opts = [...body.querySelectorAll('[data-f=opt]')].map((x) => x.textContent.trim());
      if (R('options') && R('options').out) c.outs = [...body.querySelectorAll('[data-f=out]')].map((x) => x.textContent.trim());
      if (R('pairs')) body.querySelectorAll('[data-f=pa]').forEach((x) => { c.pairs[+x.dataset.i][0] = x.textContent.trim(); });
      if (R('pairs') && !R('pairs').level) body.querySelectorAll('[data-f=pb]').forEach((x) => { c.pairs[+x.dataset.i][1] = x.textContent.trim(); });
      if (R('groups')) { body.querySelectorAll('[data-f=gn]').forEach((x) => { c.groups[+x.dataset.k].n = x.textContent.trim(); }); body.querySelectorAll('[data-f=gi]').forEach((x) => { c.groups[+x.dataset.k].items[+x.dataset.i] = x.textContent.trim(); }); }
      ['answer', 'pool', 'num', 'tol', 'unit', 'from', 'to'].forEach((f) => { const n = body.querySelector(`[data-f=${f}]`); if (n) c[f] = n.value; });
      const cn = body.querySelector('[data-f=count]'); if (cn) c.count = +cn.value;
    }
    // scroll only this page's own scroller so the first error sits in view (never the phone frame)
    function toErr() { const f = body.querySelector('.g-em'); const sc = root.querySelector('.g-scroll'); if (!f || !sc) return; const y = f.getBoundingClientRect().top - sc.getBoundingClientRect().top + sc.scrollTop - sc.clientHeight / 2; if (y > 0) sc.scrollTo({ top: y, behavior: reduce() ? 'auto' : 'smooth' }); }
    const redraw = (focus) => { body.innerHTML = rowsHTML(id, c, M.show); bindRows(); if (focus) { const n = body.querySelectorAll(focus); const t = n[n.length - 1]; if (t) { t.focus({ preventScroll: true }); const sc = root.querySelector('.g-scroll'); const r = t.getBoundingClientRect(); const v = sc.getBoundingClientRect(); if (r.bottom > v.bottom - 80) sc.scrollTop += r.bottom - v.bottom + 120; } } };
    root.addEventListener('click', (e) => {
      const b = e.target.closest('[data-gx]'); if (!b) return;
      const a = b.dataset.gx;
      if (a === 'back') { readAll(); M.show = false; P.nav.setState('normal'); }
      else if (a === 'done') {
        readAll();
        const er = errors(id, c);
        if (er.length) {
          M.show = true;
          if (trying) { P.nav.setState('write'); return; }
          redraw(); toErr();
          return;
        }
        if (R('answer') && R('answer').code) c.answer = trim(c.answer).toUpperCase();
        M.show = false; M.pick = { game: id, question: c.q, content: JSON.parse(JSON.stringify(c)) };
        // the editor puts a block at the caret, or replaces the block it was opened from
        document.dispatchEvent(new CustomEvent('studio2-game:saved', { detail: { game: id, name: byId(id).name, line: c.q, content: M.pick.content } }));
        leave(); setTimeout(() => P.toast(`已加入「${byId(id).name}」`), 60);
      } else if (a === 'guess') {
        const v = trim(body.querySelector('[data-f=guess]').value);
        const r = mainRow(id); let ok;
        if (r.t === 'number') ok = /^\d+$/.test(v) && Math.abs(+v - +c.num) <= (+c.tol || 0);
        else if (r.code) ok = v.toUpperCase() === trim(c.answer).toUpperCase() && v !== '';
        else ok = v === trim(c.answer);
        ld.textContent = ok ? lead(id, 2) : '不对，再试试';
      }
    });
    if (trying) return bindTry(root, body, ld, id, c, state);
    function bindRows() {
      const L = body.querySelector('[data-l=order]');
      if (L) sortable(L, '[data-grip]', () => { readAll(); body.querySelectorAll('[data-l=order] .g-n').forEach((n, i) => { n.textContent = i + 1; }); body.querySelectorAll('[data-l=order] [data-grip]').forEach((n, i) => n.setAttribute('aria-label', `移动第 ${i + 1} 项，上下方向键排序`)); if (M.show) { readAll(); redraw(); } });
      const cn = body.querySelector('[data-f=count]');
      if (cn) cn.addEventListener('input', () => { body.querySelector('[data-cv]').textContent = cn.value; c.count = +cn.value; });
    }
    bindRows();
    body.addEventListener('click', (e) => {
      const ad = e.target.closest('[data-add]');
      if (ad) {
        readAll();
        const k = ad.dataset.add;
        if (k === 'order') { c.order.push(''); redraw('[data-f=ord]'); }
        else if (k === 'opts') { c.opts.push(''); if (c.outs) c.outs.push(''); redraw('[data-f=opt]'); }
        else if (k === 'pairs') { c.pairs.push(['', R('pairs').level ? 0 : '']); redraw('[data-f=pa]'); }
        else if (k === 'grp') { c.groups[+ad.dataset.k].items.push(''); redraw(`[data-f=gi][data-k="${ad.dataset.k}"]`); }
        return;
      }
      const ok = e.target.closest('[data-ok]');
      if (ok) { readAll(); const i = +ok.dataset.ok; const r = R('options'); if (r.ok === 1) c.ok = c.ok.includes(i) ? [] : [i]; else c.ok = c.ok.includes(i) ? c.ok.filter((x) => x !== i) : c.ok.concat(i).slice(-r.ok); redraw(); return; }
      const dl = e.target.closest('[data-del]');
      if (dl) { readAll(); const i = +dl.dataset.del; c.opts.splice(i, 1); if (c.outs) c.outs.splice(i, 1); c.ok = c.ok.filter((x) => x !== i).map((x) => (x > i ? x - 1 : x)); redraw(); return; }
      const dp = e.target.closest('[data-delp]');
      if (dp) {
        readAll(); const i = +dp.dataset.delp; c.pairs.splice(i, 1);
        if (R('pairs').pick && c.ok) c.ok = c.ok.map((x) => (x === i ? -1 : x > i ? x - 1 : x));
        redraw(); return;
      }
      const px = e.target.closest('[data-px]'); // barter: one right item on each side
      if (px) { readAll(); const side = +px.dataset.px; const i = +px.dataset.i; const k = (c.ok || []).slice(0, 2); while (k.length < 2) k.push(-1); k[side] = k[side] === i ? -1 : i; c.ok = k; redraw(); return; }
      const ch = e.target.closest('[data-ch]');
      if (ch) { readAll(); c.count = +ch.dataset.ch; redraw(); return; }
      const pc = e.target.closest('[data-pic]');
      if (pc) { readAll(); c.pic = c.pic === pc.dataset.pic ? '' : pc.dataset.pic; redraw(); return; }
      const lv = e.target.closest('[data-lv]');
      if (lv) { readAll(); c.pairs[+lv.dataset.lv][1] = +lv.dataset.v; redraw(); return; }
      const cs = e.target.closest('[data-cs]');
      if (cs) { readAll(); const r = R('count'); c.count = Math.max(r.min, Math.min(r.max, (+c.count || r.min) + +cs.dataset.cs)); redraw(); }
    });
    // Return in a list row adds the next row (until the limit); Backspace in an empty row removes it
    body.addEventListener('keydown', (e) => {
      const t = e.target.closest('[data-f]'); if (!t || e.isComposing) return;
      const f = t.dataset.f;
      if (e.key === 'Enter' && t.isContentEditable) {
        e.preventDefault();
        const nx = body.querySelector(`[data-add="${f === 'ord' ? 'order' : f === 'opt' ? 'opts' : f === 'pa' || f === 'pb' ? 'pairs' : ''}"]`);
        if (f === 'q') { const n = body.querySelector('[contenteditable=true]:not([data-f=q]), input'); if (n) n.focus(); }
        else if (nx) nx.click();
      }
      if (e.key === 'Backspace' && !t.textContent && (f === 'ord' || f === 'opt')) {
        readAll(); const arr = f === 'ord' ? c.order : c.opts; const all = [...body.querySelectorAll(`[data-f=${f}]`)]; const i = all.indexOf(t);
        if (arr.length > 1 && !(f === 'opt' && arr.length <= R('options').min)) { e.preventDefault(); arr.splice(i, 1); if (f === 'opt') { c.ok = c.ok.filter((x) => x !== i).map((x) => (x > i ? x - 1 : x)); if (c.outs) c.outs.splice(i, 1); } redraw(); const n = body.querySelectorAll(`[data-f=${f}]`)[Math.max(0, i - 1)]; if (n) { n.focus(); const s = getSelection(); s.selectAllChildren(n); s.collapseToEnd(); } }
      }
    });
    // live: errors clear as soon as the form is right
    body.addEventListener('input', () => { if (!M.show) return; clearTimeout(body._t); body._t = setTimeout(() => { readAll(); if (!errors(id, c).length) { M.show = false; redraw(); } }, 500); });
    if (state === 'dup' || state === 'nook' || state === 'few') setTimeout(toErr, 30);
  }

  function bindTry(root, body, ld, id, c, state) {
    const r = mainRow(id);
    const L = body.querySelector('[data-l=try]');
    if (L) {
      const A = c.order.map(trim).filter(Boolean);
      sortable(L, '[data-grip]', () => {
        const now = [...L.querySelectorAll('.g-t')].map((x) => x.textContent);
        M.shuf = now;
        const ok = now.join('\u0001') === A.join('\u0001');
        L.classList.toggle('good', ok);
        ld.textContent = lead(id, ok ? 2 : 1);
      });
      return;
    }
    const O = body.querySelector('[data-l=tryo]');
    if (O) {
      const orow = ROWS[id].find((x) => x.t === 'options'); const got = new Set();
      O.addEventListener('click', (e) => {
        const b = e.target.closest('[data-pick]'); if (!b) return;
        const i = +b.dataset.pick;
        if (orow.out) { O.querySelectorAll('[data-pick]').forEach((x) => x.classList.toggle('hit', x === b)); ld.textContent = trim((c.outs || [])[i]) || '—'; return; }
        if (!orow.ok) { O.querySelectorAll('[data-pick]').forEach((x) => x.classList.toggle('hit', x === b)); return; }
        if (c.ok.includes(i)) { b.classList.add('hit'); got.add(i); if (got.size >= orow.ok) ld.textContent = '答对了。'; }
        else { b.classList.add('miss'); ld.textContent = '不对，再试试'; }
      });
    }
    const T = body.querySelector('[data-l=tryp]');
    if (T) {
      const sel = [-1, -1];
      T.addEventListener('click', (e) => {
        const b = e.target.closest('[data-tp]'); if (!b) return;
        const side = +b.dataset.tp; sel[side] = +b.dataset.i;
        T.querySelectorAll(`[data-tp="${side}"]`).forEach((x) => x.classList.toggle('on', x === b));
        if (sel[0] >= 0 && sel[1] >= 0) ld.textContent = sel[0] === (c.ok || [])[0] && sel[1] === (c.ok || [])[1] ? lead(id, 2) : '不对，再试试';
      });
    }
    const pa = body.querySelector('[data-stage]');
    if (pa) stage(pa, id, id === 'scratchCard' ? trim(c.answer) : '');
    const g = body.querySelector('[data-f=guess]');
    if (g) g.addEventListener('keydown', (e) => { if (e.key === 'Enter' && !e.isComposing) root.querySelector('[data-gx=guess]').click(); });
  }
})(window.Proto);
