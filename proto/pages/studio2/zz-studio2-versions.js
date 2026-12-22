/* studio2-versions · 版本和审核: every version of a story, put an older one back, read the review note, disagree with it.
   Spec: handoff/ui2-1222/r2-phones.html §vr (1 versions · 2 review note · 3 appeal). The spec's script is ported here.
   One page id, two views: the version list (default) and the review note (params.view = 'note', pushed from the list).
   The engine (E) is the logic the native page ports to Studio2VersionsModel.swift.
   Putting an older version back moves the live mark only; the author's draft is never touched. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const PG = 'studio2-versions';

  Object.assign(P.stateNames, {
    older: '选中旧版', confirm: '换回确认', restored: '换回之后', returned: '被退回（审核意见）', 'note-plain': '意见没有位置',
    'note-moved': '原文已变（只引用）', appeal: '申诉', 'appeal-sent': '申诉已提交', 'appeal-withdrawn': '申诉已撤回',
    'appeal-accepted': '申诉已接受（重新审核）', 'appeal-refused': '申诉没通过',
    'in-review': '审核中', single: '只有一版', loading: '加载中', error: '读取失败', closed: '还没开放',
  });
  P.parents[PG] = 'studio2-publish';

  /* ---------------- engine (ported 1:1 to Studio2VersionsModel.swift) ---------------- */
  const E = {};
  E.REASONS = (live) => [`第 ${live} 版有问题`, '想再比一次', '其他原因'];
  /* the server keeps one default version; the page never derives a second one */
  E.liveOf = (m) => (m.versions.some((v) => v.no === m.live && v.status === 'approved') ? m.live : null);
  E.isLive = (m, v) => E.liveOf(m) === v.no;
  E.badge = (m, v) => (E.isLive(m, v) ? '上线中' : v.status === 'approved' ? '以前的版本' : '没上线');
  /* which bottom button a version gets */
  E.action = (m, v) => {
    if (E.isLive(m, v)) return { k: 'results', t: '看试玩结果' };
    if (v.status === 'returned') return { k: 'note', t: '看审核意见' };
    if (v.status === 'review') return { k: 'waiting', t: '审核中' };
    return { k: 'restore', t: `换回第 ${v.no} 版` };
  };
  E.cp = (t) => Array.from(String(t || '')); // Unicode code points, like Swift's unicodeScalars
  E.notes = (v) => (v.review ? v.review.notes : []);
  E.trail = (m, v) => (E.isLive(m, v) ? '' : v.status === 'returned' ? (E.notes(v).length ? `要改 ${E.notes(v).length} 处` : '被退回') : v.status === 'review' ? '审核中' : v.date);
  E.canRestore = (m, no, reason) => { const v = m.versions.find((x) => x.no === no); return !!(v && v.status === 'approved' && !E.isLive(m, v) && reason != null && reason !== ''); };
  E.restore = (m, no, reason) => { if (!E.canRestore(m, no, reason)) return false; m.prev = m.live; m.live = no; m.lastReason = reason; return true; };
  /* an appeal is 1 to 1000 code points */
  E.APPEAL_MAX = 1000;
  E.appealLen = (t) => E.cp(String(t || '').trim()).length;
  E.appealOK = (t) => { const n = E.appealLen(t); return n >= 1 && n <= E.APPEAL_MAX; };
  /* one appeal per returned version; withdrawing it uses up that chance */
  E.canAppeal = (v) => !!(v && v.status === 'returned' && v.review && v.review.appeal.state === 'none');
  /* a note is {chapter, start, length, quote, text}, one per chapter; start and length count code points.
     'marked': the text there still equals quote · 'moved': it does not (quote shown above, nothing marked) ·
     'loose': no position (the server's one feedback text), shown above the chapters */
  E.place = (n, chapters) => {
    if (n.chapter == null || n.start == null || n.length == null || !chapters[n.chapter]) return 'loose';
    const at = E.cp(chapters[n.chapter].text).slice(n.start, n.start + n.length).join('');
    return n.length > 0 && at === n.quote ? 'marked' : 'moved';
  };
  E.layout = (rv, chapters) => {
    const loose = rv.notes.filter((n) => E.place(n, chapters) === 'loose');
    const per = rv.notes.filter((n) => E.place(n, chapters) !== 'loose');
    const all = chapters.map((c, i) => i);
    return {
      loose,
      shown: per.length ? [...new Set(per.map((n) => n.chapter))].sort((x, y) => x - y) : all,
      quiet: loose.length || !per.length ? [] : all.filter((i) => !per.some((n) => n.chapter === i)),
      at: (i) => per.find((n) => n.chapter === i) || null,
    };
  };
  E.split = (text, n) => { const c = E.cp(text); return [c.slice(0, n.start).join(''), c.slice(n.start, n.start + n.length).join(''), c.slice(n.start + n.length).join('')]; };

  /* ---------------- sample model (original fiction) ---------------- */
  const CH = [
    { title: '外滩源', text: '雨停的时候，你在外滩源 33 号门口捡到一封没有署名的信。' },
    { title: '钟楼下', text: '信封里只有一张旧船票，背面用铅笔写着一行地址。' },
    { title: '靠窗的位子', text: '老板说，那封信是楼上的住客留下的。你翻开登记簿，周德明，四楼 402 室。' },
    { title: '外白渡桥', text: '桥上的风很大。信的最后一行，终于看清了。' },
  ];
  const COVER = { a: 'assets/fe-night.jpg', b: 'assets/gameplay/xm-sh-rockbund.jpg' };
  const Q = '周德明，四楼 402 室。';
  const NOTE = { chapter: 2, start: E.cp(CH[2].text.slice(0, CH[2].text.indexOf(Q))).length, length: E.cp(Q).length, quote: Q, text: '这里像真人的姓名和门牌。换成虚构的，或者删掉。' };
  const AP = '周德明是我编的人物，这栋楼也没有四楼。';
  const build = (state) => {
    const v4 = { no: 4, note: '第 4 章加了桥上的结局', cover: 'a', status: 'returned', date: '12月21日', review: { date: '12月21日', notes: [NOTE], appeal: { state: 'none', text: '' } } };
    const m = {
      live: 3, sel: 3, reason: null, prev: null, sheet: null,
      versions: [v4,
        { no: 3, note: '第 3 章换了提示', cover: 'a', status: 'approved', date: '12月13日' },
        { no: 2, note: '第 2 章加了分支', cover: 'b', status: 'approved', date: '12月6日' },
        { no: 1, note: '第一次上线', cover: 'b', status: 'approved', date: '11月29日' }],
      chapters: CH,
    };
    const ap = v4.review.appeal;
    if (state === 'older' || state === 'confirm') m.sel = 2;
    if (state === 'confirm') m.sheet = 'restore';
    if (state === 'restored') { m.prev = 3; m.live = 2; m.sel = 2; }
    if (state === 'note-plain') v4.review.notes = [{ text: NOTE.text }];
    if (state === 'note-moved') m.chapters = CH.map((c, i) => (i === 2 ? { title: c.title, text: '老板说，那封信是楼上的住客留下的。你翻开登记簿，上面只写着：四楼。' } : c));
    if (state === 'appeal') m.sheet = 'appeal';
    if (state === 'appeal-sent') { ap.state = 'sent'; ap.text = AP; m.sheet = 'sent'; }
    if (state === 'appeal-withdrawn') { ap.state = 'withdrawn'; ap.text = AP; }
    if (state === 'appeal-accepted') { ap.state = 'accepted'; ap.text = AP; v4.status = 'review'; }
    if (state === 'appeal-refused') { ap.state = 'refused'; ap.text = AP; ap.reply = '门牌和真实的楼一样。换一个门牌号就可以。'; }
    if (state === 'in-review') { v4.status = 'review'; delete v4.review; m.sel = 4; }
    if (state === 'single') { m.versions = [{ no: 1, note: '第一次上线', cover: 'b', status: 'approved', date: '12月6日' }]; m.live = 1; m.sel = 1; }
    return m;
  };
  const NOTE_STATES = ['returned', 'note-plain', 'note-moved', 'appeal', 'appeal-sent', 'appeal-withdrawn', 'appeal-accepted', 'appeal-refused'];
  let M = null;
  const modelFor = (state, params) => {
    if (params && params.view === 'note' && M && !NOTE_STATES.includes(state)) return M;
    M = build(state); return M;
  };
  const viewOf = (state, params) => ((params && params.view) || (NOTE_STATES.includes(state) ? 'note' : 'list'));

  /* ---------------- styles (spec §vr .vers / .rvw, scoped) ---------------- */
  const S = '.' + PG;
  const css = `
  .phone:has(.${PG}-scr:not(.under):not(.leave)) .status{color:#111}
  .phone:has(.${PG}-scr:not(.under):not(.leave)) .status svg{filter:invert(1) brightness(.1)}
  .screen.${PG}-scr{background:#f3f4f4!important;overflow:hidden!important}
  .screen.${PG}-scr.nt{background:#fff!important}
  ${S}{position:absolute;inset:0;background:#f3f4f4;color:#111;font:14px/1.5 -apple-system,BlinkMacSystemFont,"PingFang SC","Helvetica Neue",sans-serif}
  ${S}.nt{background:#fff}
  ${S} button{font:inherit;-webkit-tap-highlight-color:transparent;transition:transform .16s cubic-bezier(.2,.8,.2,1)}
  ${S} button:active{transform:scale(.97)}
  ${S} :focus-visible{outline:2px solid #000;outline-offset:2px}
  ${S} svg.i{width:20px;height:20px;stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
  ${S}-sc{position:absolute;inset:0;overflow-y:auto;scrollbar-width:none;padding:54px 14px 120px}
  ${S}-sc::-webkit-scrollbar{display:none}
  ${S} .rb{width:38px;height:38px;border-radius:50%;background:#fff;color:#111;display:flex;align-items:center;justify-content:center;box-shadow:0 1px 2px rgba(0,0,0,.05),0 6px 18px rgba(0,0,0,.07);border:0;padding:0;cursor:pointer;flex:0 0 auto;position:relative}
  ${S} .rb:after{content:"";position:absolute;inset:-3px}
  ${S}.nt .hd1 .rb{background:#f3f4f4;box-shadow:none}
  ${S} .rb svg.i{width:19px;height:19px}
  ${S} .hd1{display:flex;align-items:center;justify-content:space-between;gap:10px;padding:4px 0 0}
  ${S} .H{font-size:33px;font-weight:800;letter-spacing:-.015em;line-height:1.14;padding:16px 4px 0}
  ${S} .S{color:#7a7a7a;font-size:13.5px;padding:4px 4px 4px;font-variant-numeric:tabular-nums}
  ${S} .kb{height:52px;border-radius:26px;background:#000;color:#fff;font-weight:600;font-size:16.5px;display:flex;align-items:center;justify-content:center;gap:7px;border:0;width:100%;cursor:pointer}
  ${S} .kb.off,${S} .kb:disabled{background:#dcdddd;color:#8a8a8a;cursor:default}
  ${S} .tb{border:0;background:none;color:#6b6b6b;font-size:14.5px;height:44px;width:100%;cursor:pointer}
  ${S}-btm{position:absolute;left:0;right:0;bottom:0;padding:34px 14px 28px;background:linear-gradient(180deg,rgba(243,244,244,0),#f3f4f4 34%);z-index:9;display:flex;gap:8px}
  ${S}.nt ${S}-btm{flex-direction:column;gap:2px;background:linear-gradient(180deg,rgba(255,255,255,0),#fff 26%)}
  /* 1 versions */
  ${S} .hero{position:relative;aspect-ratio:292/262;border-radius:28px;overflow:hidden;margin-top:12px;background:#111}
  ${S} .hero .im{position:absolute;inset:0;background-size:cover;background-position:center;transition:opacity .38s,transform .6s cubic-bezier(.2,.8,.2,1);opacity:0;transform:scale(1.06)}
  ${S} .hero .im[data-im="b"]{background-position:center 40%}
  ${S} .hero .im.on{opacity:1;transform:none}
  ${S} .hero:after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0) 35%,rgba(0,0,0,.78))}
  ${S} .hero .t{position:absolute;left:18px;right:18px;bottom:16px;z-index:2;color:#fff}
  ${S} .hero .t b{font-size:32px;font-weight:800;letter-spacing:-.015em;display:block;line-height:1.15}
  ${S} .hero .t small{font-size:13.5px;color:rgba(255,255,255,.82)}
  ${S} .bdg{position:absolute;left:14px;top:14px;z-index:2;background:#fff;color:#000;font-size:12.5px;font-weight:700;border-radius:99px;padding:5px 11px}
  ${S} .bdg.g{background:rgba(0,0,0,.55);color:#fff;backdrop-filter:blur(12px);-webkit-backdrop-filter:blur(12px)}
  ${S} .tl{padding:16px 4px 0}
  ${S} .tl button{display:grid;grid-template-columns:30px 1fr auto;align-items:center;width:100%;min-height:62px;border:0;background:none;color:#111;text-align:left;padding:0;position:relative;cursor:pointer}
  ${S} .tl button i{width:11px;height:11px;border-radius:50%;background:#f3f4f4;box-shadow:0 0 0 2px #b9b9b9;margin-left:5px;position:relative;z-index:2}
  ${S} .tl button.lv i{background:#111;box-shadow:0 0 0 2px #111,0 0 0 6px rgba(0,0,0,.1)}
  ${S} .tl button:not(:last-child):after{content:"";position:absolute;left:10px;top:50%;height:100%;width:1.5px;background:#d3d4d4}
  ${S} .tl b{font-size:16px;font-weight:600;display:block;line-height:1.35}
  ${S} .tl button.on b{font-weight:800}
  ${S} .tl small{font-size:12.5px;color:#8a8a8a}
  ${S} .tl em{font-style:normal;font-size:13px;color:#8a8a8a}
  ${S} .tl em.k{background:#111;color:#fff;border-radius:99px;padding:3px 10px;font-weight:600;font-size:12px}
  /* sheet */
  ${S}-dim{position:absolute;inset:0;background:rgba(0,0,0,.28);z-index:18;opacity:0;pointer-events:none;transition:opacity .28s;border:0;width:100%}
  ${S}-shx{position:absolute;left:8px;right:8px;bottom:8px;border-radius:32px 32px 48px 48px;background:#fff;color:#111;z-index:19;padding:16px;transform:translateY(108%);visibility:hidden;transition:transform .42s cubic-bezier(.2,.9,.25,1),visibility 0s .42s}
  ${S}.op ${S}-dim{opacity:1;pointer-events:auto}
  ${S}.op ${S}-shx{transform:none;visibility:visible;transition:transform .42s cubic-bezier(.2,.9,.25,1)}
  ${S}-shx .hx{display:flex;align-items:center;justify-content:space-between;gap:10px}
  ${S}-shx .hx b{font-size:20px;font-weight:700;letter-spacing:-.01em}
  ${S}-shx .rb{box-shadow:none;background:#efefef;width:34px;height:34px}
  ${S}-shx p{color:#6b6b6b;font-size:14.5px;line-height:1.55;margin-top:6px}
  ${S} .rsn{display:flex;gap:8px;flex-wrap:wrap;margin:14px 0 16px}
  ${S} .rsn button{border:0;background:#f0f1f1;color:#111;border-radius:18px;height:36px;padding:0 14px;font-size:14px;cursor:pointer;position:relative}
  ${S} .rsn button:after{content:"";position:absolute;inset:-4px 0}
  ${S} .rsn button.on{background:#111;color:#fff;font-weight:600}
  /* 2 review note */
  ${S} .pp{font-size:17px;line-height:1.8;color:#8f8f8f;padding:14px 6px 0}
  ${S} .pp h3{font-size:23px;color:#000;letter-spacing:-.01em;margin:0 0 8px;line-height:1.4}
  ${S} mark{background:#111;color:#fff;border-radius:7px;padding:3px 6px;-webkit-box-decoration-break:clone;box-decoration-break:clone;font-weight:600}
  ${S} mark.ok{background:none;color:#111;box-shadow:inset 0 -2px 0 #111;border-radius:0;padding:0 1px}
  ${S} .bub{position:relative;background:#f3f4f4;border-radius:22px;padding:14px 16px;margin:14px 0 0;color:#111;line-height:1.5}
  ${S} .bub:before{content:"";position:absolute;left:34px;top:-7px;width:16px;height:16px;background:#f3f4f4;transform:rotate(45deg);border-radius:4px}
  ${S} .bub.top:before{display:none}
  ${S} .bub b{display:block;font-size:16px;line-height:1.5;font-weight:600}
  ${S} .bub small{color:#8a8a8a;font-size:12.5px;display:block;margin-top:4px}
  ${S} .bub + .bub{margin-top:8px}
  ${S} .bub + .bub:before{display:none}
  ${S} .oth{display:flex;gap:8px;margin-top:16px;padding:0 4px;align-items:center;color:#8a8a8a;font-size:13.5px;flex-wrap:wrap}
  ${S} .oth i{width:24px;height:24px;border-radius:50%;box-shadow:inset 0 0 0 1.5px #cfcfcf;color:#111;font-style:normal;font-size:12px;font-weight:700;display:flex;align-items:center;justify-content:center}
  /* 3 appeal */
  ${S} .apq{font-family:"Songti SC","STSong",serif;font-size:16px;line-height:1.6;color:#6b6b6b;margin-top:10px;padding-left:12px;box-shadow:inset 2px 0 0 #111}
  ${S} .apt{width:100%;min-height:112px;border:0;border-radius:18px;background:#f3f4f4;font:16px/1.55 -apple-system,"PingFang SC",sans-serif;color:#111;padding:12px 14px;margin:14px 0;resize:none;outline:none;display:block;box-sizing:border-box}
  ${S} .apt:focus{box-shadow:0 0 0 2px #111}
  ${S} .done{text-align:center;padding:18px 0 6px}
  ${S} .cnt{display:block;text-align:right;color:#6b6b6b;font-size:12.5px;margin:-8px 4px 10px;min-height:0}
  ${S} .cnt:empty{display:none}
  ${S} .pp .apq{margin:2px 0 10px;font-size:16px}
  ${S}-al{position:absolute;inset:0;z-index:30;display:none;align-items:center;justify-content:center;background:rgba(0,0,0,.28);padding:0 40px}
  ${S}-al.on{display:flex}
  ${S}-al .card{width:100%;max-width:290px;background:#fff;color:#111;border-radius:24px;padding:20px 16px 8px;text-align:center}
  ${S}-al b{display:block;font-size:17px;font-weight:700}
  ${S}-al p{font-size:14px;color:#6b6b6b;margin:4px 0 16px;line-height:1.5}
  ${S} .done svg{width:66px;height:66px;fill:none;stroke:#111;stroke-width:2.4;stroke-linecap:round;stroke-linejoin:round}
  ${S} .done svg path{stroke-dasharray:40;stroke-dashoffset:40;animation:${PG}-ck .5s .12s cubic-bezier(.2,.8,.2,1) forwards}
  ${S} .done b{display:block;font-size:20px;font-weight:700;margin-top:10px}
  ${S} .done p{margin-top:4px}
  @keyframes ${PG}-ck{to{stroke-dashoffset:0}}
  /* loading · error · not open */
  ${S} .vsk i{display:block;border-radius:14px;background:linear-gradient(90deg,#e6e7e7,#eef0f0,#e6e7e7);background-size:200% 100%;animation:${PG}-sh 1.2s linear infinite;margin-top:12px;height:20px}
  @keyframes ${PG}-sh{to{background-position:-200% 0}}
  ${S} .mid{padding:120px 10px 0;text-align:center}
  ${S} .mid b{display:block;font-size:22px;font-weight:700}
  ${S} .mid p{color:#7a7a7a;font-size:14.5px;margin:6px 0 22px}
  ${S} .mid .kb{width:auto;padding:0 28px;margin:0 auto}
  .reduce-motion ${S} *,${S}.rm *{transition:none!important;animation:none!important}
  .reduce-motion ${S} .done svg path,${S}.rm .done svg path{stroke-dashoffset:0}
  @media (prefers-reduced-motion:reduce){${S} *{transition:none!important;animation:none!important}${S} .done svg path{stroke-dashoffset:0}}
  `;
  { const st = document.createElement('style'); st.textContent = css; document.head.appendChild(st); }

  const ic = { back: '<path d="M15 5l-7 7 7 7"/>', x: '<path d="M6 6l12 12M18 6L6 18"/>', bars: '<path d="M5 20V11M12 20V4M19 20v-6"/>' };
  const svg = (n) => `<svg class="i" viewBox="0 0 24 24" aria-hidden="true">${ic[n]}</svg>`;
  const backBtn = `<button class="rb" data-t="back" aria-label="返回">${svg('back')}</button>`;

  /* ---------------- views ---------------- */
  function listView(m) {
    const v = m.versions.find((x) => x.no === m.sel) || m.versions[0];
    const live = E.isLive(m, v), a = E.action(m, v);
    const rows = m.versions.map((x) => {
      const lv = E.isLive(m, x), tr = E.trail(m, x);
      const label = `第 ${x.no} 版，${x.note}，${lv ? '上线中' : tr}`;
      return `<button data-t="row" data-n="${x.no}" class="${lv ? 'lv ' : ''}${x.no === m.sel ? 'on' : ''}" aria-pressed="${x.no === m.sel}" aria-label="${esc(label)}"><i></i><span><b>第 ${x.no} 版</b><small>${esc(x.note)}</small></span>${lv ? '<em class="k">上线中</em>' : `<em>${esc(tr)}</em>`}</button>`;
    }).join('');
    return `<div class="${PG}-sc"><div class="hd1">${backBtn}<button class="rb" data-t="results" aria-label="看试玩结果">${svg('bars')}</button></div>
      <div class="hero" aria-label="第 ${v.no} 版，${E.badge(m, v)}" role="img">${['a', 'b'].map((k) => `<div class="im${v.cover === k ? ' on' : ''}" data-im="${k}" style="background-image:url(${COVER[k]})"></div>`).join('')}<span class="bdg${live ? '' : ' g'}">${E.badge(m, v)}</span><div class="t"><b>第 ${v.no} 版</b><small>${esc(v.note)}</small></div></div>
      <div class="tl" role="list" aria-label="版本，最新的在上面">${rows}</div></div>
      <div class="${PG}-btm"><button class="kb go" data-t="${a.k}"${a.k === 'waiting' ? ' disabled' : ''}>${a.t}</button></div>${sheetFrame(m)}`;
  }
  function restoreSheet(m) {
    const n = m.sel, cur = E.liveOf(m);
    return `<div class="hx"><b id="${PG}-sht">换回第 ${n} 版？</b><button class="rb cl" data-t="close" aria-label="关闭">${svg('x')}</button></div>
      <p>新开局的队伍玩第 ${n} 版。正在玩的队伍继续玩完第 ${cur} 版。</p>
      <div class="rsn" role="radiogroup" aria-label="原因">${E.REASONS(cur).map((r) => `<button role="radio" data-t="reason" data-r="${esc(r)}" class="${m.reason === r ? 'on' : ''}" aria-checked="${m.reason === r}">${esc(r)}</button>`).join('')}</div>
      <button class="kb ok" data-t="ok"${E.canRestore(m, n, m.reason) ? '' : ' disabled'}>${E.canRestore(m, n, m.reason) ? `换回第 ${n} 版` : '选一个原因'}</button>`;
  }
  function appealSheet(m) {
    const v = returned(m), rv = v.review, ap = rv.appeal, L = E.layout(rv, m.chapters), first = L.shown.map(L.at).find(Boolean), q = first ? first.quote : '';
    if (m.sheet === 'sent') return `<div class="hx"><span></span><button class="rb cl" data-t="close" aria-label="关闭">${svg('x')}</button></div><div class="done" role="status"><svg viewBox="0 0 66 66" aria-hidden="true"><circle cx="33" cy="33" r="29"/><path d="M21 34l9 9 16-18"/></svg><b id="${PG}-sht">已提交</b><p>结果会发到你的消息里。</p></div><button class="tb un" data-t="withdraw">撤回申诉</button>`;
    return `<div class="hx"><b id="${PG}-sht">请另一位审核员看</b><button class="rb cl" data-t="close" aria-label="关闭">${svg('x')}</button></div>${q ? `<div class="apq">${esc(q)}</div>` : ''}<textarea class="apt" aria-label="为什么不用改" aria-describedby="${PG}-cnt" placeholder="为什么不用改">${esc(ap.text)}</textarea>${counter(ap.text)}<button class="kb sd1" data-t="send"${E.appealOK(ap.text) ? '' : ' disabled'}>提交</button>`;
  }
  /* shown from 900 code points on; red is not allowed, so over the limit it reads 太长了 */
  function counter(t) {
    const n = E.appealLen(t);
    return `<small class="cnt" id="${PG}-cnt" aria-live="polite">${n >= 900 ? (n > E.APPEAL_MAX ? `太长了 · ${n}/${E.APPEAL_MAX}` : `${n}/${E.APPEAL_MAX}`) : ''}</small>`;
  }
  /* 撤回申诉？ — withdrawing uses up the one appeal */
  const alertHTML = `<div class="${PG}-al" role="alertdialog" aria-modal="true" aria-labelledby="${PG}-alt" aria-describedby="${PG}-alp"><div class="card"><b id="${PG}-alt">撤回申诉？</b><p id="${PG}-alp">撤回后，这一版不能再申诉。</p><button class="kb" data-t="wd-ok">撤回</button><button class="tb" data-t="wd-cancel">取消</button></div></div>`;
  function sheetFrame(m) {
    const body = m.sheet === 'restore' ? restoreSheet(m) : m.sheet ? appealSheet(m) : '';
    return `<button class="${PG}-dim" data-t="close" aria-label="关闭" tabindex="-1"></button><div class="${PG}-shx" role="dialog" aria-modal="true" aria-labelledby="${PG}-sht"${m.sheet ? '' : ' aria-hidden="true"'}>${body}</div>`;
  }
  const returned = (m) => m.versions.find((x) => x.review) || null;
  const note = (m) => { const v = returned(m); return v ? v.review : null; };
  function noteView(m) {
    const v = returned(m);
    if (!v) return midView('没有审核意见', '这一版没有被退回。');
    const rv = v.review, ap = rv.appeal, L = E.layout(rv, m.chapters), count = rv.notes.length;
    const back = ap.state === 'accepted'; // accepted: the version goes back to review, it is not approved
    const H = back ? '已接受，重新审核中' : ap.state === 'refused' ? `还是要改 ${count} 处` : `有 ${count} 处要改`;
    const reply = ap.state === 'refused' && ap.reply ? `<div class="bub"><b>${esc(ap.reply)}</b><small>另一位审核员</small></div>` : '';
    const bubble = (n, top) => `<div class="bub${top ? ' top' : ''}"><b>${esc(n.text)}</b><small>审核员</small></div>${reply}`;
    const chap = (i) => {
      const c = m.chapters[i], n = L.at(i);
      if (!n) return `<div class="pp"><h3>${esc(c.title)}</h3>${esc(c.text)}</div>`;
      if (E.place(n, m.chapters) === 'moved') return `<div class="pp"><h3>${esc(c.title)}</h3><div class="apq" aria-label="审核时的原文：${esc(n.quote)}">${esc(n.quote)}</div><div class="nw">${esc(c.text)}</div>${bubble(n)}</div>`;
      const [x, y, z] = E.split(c.text, n);
      return `<div class="pp"><h3>${esc(c.title)}</h3>${esc(x)}<mark>${esc(y)}</mark>${esc(z)}${bubble(n)}</div>`;
    };
    const tag = { sent: ' · 申诉中', withdrawn: ' · 申诉已撤回', accepted: ' · 重新审核中' }[ap.state] || '';
    const sub = `第 ${v.no} 版 · ${rv.date}审核${tag}`;
    const edit = `<button class="kb" data-t="edit">${L.shown.some(L.at) ? '去改这一句' : '去改'}</button>`;
    let btns = '';
    if (ap.state === 'none') btns = edit + `<button class="tb no" data-t="disagree">我不同意</button>`;
    else if (ap.state === 'sent') btns = edit + `<button class="tb" data-t="sent">申诉已提交</button>`;
    else if (!back) btns = edit; // refused, withdrawn
    return `<div class="${PG}-sc"><div class="hd1">${backBtn}</div>
      <div class="H">${H}</div><div class="S">${sub}</div>
      ${L.loose.map((n) => bubble(n, true)).join('')}
      ${L.shown.map(chap).join('')}
      ${L.quiet.length ? `<div class="oth" aria-label="第 ${L.quiet.map((i) => i + 1).join('、')} 章没有意见">${L.quiet.map((i) => `<i aria-hidden="true">${i + 1}</i>`).join('')}<span aria-hidden="true">没有意见</span></div>` : ''}
      </div>${btns ? `<div class="${PG}-btm">${btns}</div>` : ''}${sheetFrame(m)}${alertHTML}`;
  }
  function midView(t, p, k) {
    return `<div class="${PG}-sc"><div class="hd1">${backBtn}</div><div class="mid"><b>${t}</b><p>${p}</p>${k === 'retry' ? '<button class="kb" data-t="retry">重试</button>' : '<button class="kb" data-t="back">返回</button>'}</div></div>`;
  }
  function loadingView() {
    return `<div class="${PG}-sc" role="progressbar" aria-label="加载中"><div class="hd1">${backBtn}</div><div class="vsk"><i style="height:auto;aspect-ratio:292/262;border-radius:28px"></i><i style="width:60%"></i><i style="width:80%"></i><i style="width:70%"></i><i style="width:75%"></i></div></div>`;
  }
  function view(state, params, m) {
    if (state === 'loading') return loadingView();
    if (state === 'error') return midView('读不到版本', '网络断了，或者服务器没有回应。', 'retry');
    if (state === 'closed') return midView('版本', '这里还没开放。');
    return viewOf(state, params) === 'note' ? noteView(m) : listView(m);
  }

  P.page({
    id: PG, title: '版本', area: '主题工作室', route: null,
    states: ['normal', 'older', 'confirm', 'restored', 'returned', 'note-plain', 'note-moved', 'appeal', 'appeal-sent', 'appeal-withdrawn', 'appeal-accepted', 'appeal-refused', 'in-review', 'single', 'loading', 'error', 'closed'],
    nav: false, tabbar: false, large: false,
    render: ({ state, params }) => {
      const m = modelFor(state, params), nt = viewOf(state, params) === 'note' && !['loading', 'error', 'closed'].includes(state);
      return `<div class="${PG}${nt ? ' nt' : ''}${m.sheet ? ' op' : ''}">${view(state, params, m)}</div>`;
    },
    bind: (root, { state, params }) => {
      const host = root.querySelector('.' + PG); if (!host) return;
      const m = M; let st = state;
      root.classList.add(PG + '-scr'); root.classList.toggle('nt', host.classList.contains('nt'));
      const phone = document.getElementById('phone');
      const reduce = () => (phone && phone.classList.contains('reduce-motion')) || (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches);
      let opener = null;
      const paint = (focus) => {
        const sc = host.querySelector(`.${PG}-sc`), y = sc ? sc.scrollTop : 0;
        host.classList.toggle('op', !!m.sheet);
        host.innerHTML = view(st, params, m);
        const sc2 = host.querySelector(`.${PG}-sc`); if (sc2) sc2.scrollTop = y;
        if (focus) { const el = host.querySelector(focus); if (el) el.focus({ preventScroll: true }); }
      };
      /* open and close the sheet without repainting the page behind it, so the slide-up runs */
      const openSheet = (k, from) => {
        opener = from || null; m.sheet = k;
        const sh = host.querySelector(`.${PG}-shx`);
        sh.innerHTML = k === 'restore' ? restoreSheet(m) : appealSheet(m); sh.removeAttribute('aria-hidden');
        requestAnimationFrame(() => { host.classList.add('op'); const f = sh.querySelector('textarea,[data-t="reason"],[data-t="close"]'); if (f) setTimeout(() => f.focus({ preventScroll: true }), reduce() ? 0 : 200); });
      };
      const repaintSheet = (focus) => { const sh = host.querySelector(`.${PG}-shx`); sh.innerHTML = m.sheet === 'restore' ? restoreSheet(m) : appealSheet(m); if (focus) { const el = sh.querySelector(focus); if (el) el.focus({ preventScroll: true }); } };
      let alertFrom = null;
      const alertIsOpen = () => { const a = host.querySelector(`.${PG}-al`); return !!(a && a.classList.contains('on')); };
      const alertOpen = (from) => { alertFrom = from; const a = host.querySelector(`.${PG}-al`); a.classList.add('on'); a.querySelector('[data-t="wd-cancel"]').focus({ preventScroll: true }); };
      const alertClose = (done) => { const a = host.querySelector(`.${PG}-al`); if (a) a.classList.remove('on'); if (!done && alertFrom && alertFrom.isConnected) alertFrom.focus({ preventScroll: true }); };
      const closeSheet = () => { m.sheet = null; host.classList.remove('op'); const sh = host.querySelector(`.${PG}-shx`); sh.setAttribute('aria-hidden', 'true'); if (opener && opener.isConnected) opener.focus({ preventScroll: true }); };
      host.addEventListener('click', (e) => {
        const b = e.target.closest('[data-t]'); if (!b || b.disabled) return;
        const k = b.dataset.t;
        if (k === 'back') { if (m.sheet) closeSheet(); P.nav.pop(); return; }
        if (k === 'close') { closeSheet(); return; }
        if (k === 'results') { P.nav.push('studio2-results'); return; }
        if (k === 'row') { m.sel = +b.dataset.n; if (st !== 'restored' && st !== 'in-review' && st !== 'single') st = 'normal'; paint(`[data-t="row"][data-n="${m.sel}"]`); return; }
        if (k === 'note') { P.nav.push(PG, { view: 'note' }); return; }
        if (k === 'restore') { m.reason = null; openSheet('restore', b); return; }
        if (k === 'reason') { m.reason = b.dataset.r; repaintSheet(`[data-r="${b.dataset.r}"]`); return; }
        if (k === 'ok') {
          const n = m.sel;
          if (!E.restore(m, n, m.reason)) return;
          closeSheet(); paint(`[data-t="row"][data-n="${n}"]`);
          if (P.haptic) P.haptic('success');
          P.toast(`新开局的队伍玩第 ${n} 版`);
          return;
        }
        if (k === 'edit') {
          const v = returned(m), L = v && E.layout(v.review, m.chapters), n = L && L.shown.map(L.at).find(Boolean);
          P.nav.push('studio2-editor', n ? { chapterID: 'c' + (n.chapter + 1), start: String(n.start), length: String(n.length), quote: n.quote } : {});
          return;
        }
        if (k === 'disagree') { if (!E.canAppeal(returned(m))) return; m.sheet = 'appeal'; openSheet('appeal', b); return; }
        if (k === 'sent') { m.sheet = 'sent'; openSheet('sent', b); return; }
        if (k === 'send') {
          const rv = note(m), t = host.querySelector(`.${PG}-shx .apt`).value;
          if (!E.appealOK(t)) return;
          rv.appeal.text = t; rv.appeal.state = 'sent'; m.sheet = 'sent';
          repaintSheet('[data-t="close"]'); if (P.haptic) P.haptic('success');
          const s = host.querySelector(`.${PG}-sc`); const keep = s ? s.scrollTop : 0;
          // the page behind now reads 申诉中; repaint it under the open sheet
          const fr = document.createElement('div'); fr.innerHTML = noteView(m);
          const sc = host.querySelector(`.${PG}-sc`), bt = host.querySelector(`.${PG}-btm`);
          sc.replaceWith(fr.querySelector(`.${PG}-sc`)); bt.replaceWith(fr.querySelector(`.${PG}-btm`));
          host.querySelector(`.${PG}-sc`).scrollTop = keep;
          return;
        }
        if (k === 'withdraw') { alertOpen(b); return; }
        if (k === 'wd-cancel') { alertClose(); return; }
        if (k === 'wd-ok') {
          const rv = note(m); rv.appeal.state = 'withdrawn'; rv.appeal.text = '';
          alertClose(true); closeSheet(); paint('[data-t="edit"]');
          P.toast('申诉已撤回');
          return;
        }
        if (k === 'retry') { st = 'loading'; paint(); setTimeout(() => { if (!host.isConnected) return; st = 'normal'; Object.assign(m, build('normal')); paint(); }, reduce() ? 300 : 800); return; }
      });
      host.addEventListener('input', (e) => {
        if (!e.target.matches('.apt')) return;
        const rv = note(m); rv.appeal.text = e.target.value;
        const s = host.querySelector('.sd1'); s.disabled = !E.appealOK(e.target.value);
        const c = host.querySelector('.cnt'); if (c) c.outerHTML = counter(e.target.value);
      });
      host.addEventListener('keydown', (e) => {
        if (e.key === 'Escape' && alertIsOpen()) { e.preventDefault(); alertClose(); return; }
        if (e.key === 'Escape' && m.sheet) { e.preventDefault(); closeSheet(); }
        if (e.key === 'Tab' && (m.sheet || alertIsOpen())) { // keep focus inside the open sheet or alert
          const f = [...host.querySelectorAll(alertIsOpen() ? `.${PG}-al button` : `.${PG}-shx button:not([disabled]),.${PG}-shx textarea`)]; if (!f.length) return;
          const i = f.indexOf(document.activeElement);
          if (e.shiftKey && i <= 0) { e.preventDefault(); f[f.length - 1].focus(); } else if (!e.shiftKey && i === f.length - 1) { e.preventDefault(); f[0].focus(); }
        }
      });
    },
  });
  P.s2versions = E; // exposed for the review panel and tests
})(window.Proto);
