/* u3 · topic-records + topic-record (我走过的记录 · 打开一次), 12-22.
   Spec: handoff/u3b/topic-records.md + topic-records.html phones 1 and 2 (proto/u3-spec-1222).
   New pages:
   - topic-records (param id = theme): the theme picture fading into black, theme name, 走过 N 次. An unfinished run sits
     first as the one white card (scene · 还没走完, 接着走, play button) and goes back into the game. Finished runs: scene and
     date, the ending title large, one or two lines of summary; no title from the server → 走完了. More runs load on scroll
     (the app reads 20 a page: GET api/play/theme/history?topicId&beforeSessionId&limit).
   - topic-record (param session): ending title largest, summary, up to three numbers, then what exists of 道具, 勋章, 尾声,
     展品, then 找到过的结局 with a tick, this run's ending marked 这一次. Never how many are left. 再走一次 confirms that
     the old record stays, then POST api/play/theme/replay and into the game. Share → send-to-chat with the theme only (the shared share sheet until that page lands).
   Entry: one row 我走过 N 次 on topic-detail (replaces the old 游玩记录 row; only where that row was shown).
   Motion: the tapped card grows into the record (framework zoom via data-zoom); Reduce Motion: a fade.
   Sample runs are prototype data only. CSS scoped under .screen[data-page="topic-records" | "topic-record"], prefix u3-. */
(function (P) {
  'use strict';
  const { esc } = P;
  const LIST = 'topic-records';
  const ONE = 'topic-record';
  const SC = [`.screen[data-page="${LIST}"]`, `.screen[data-page="${ONE}"]`];
  const PAGE = 20; // the app's page size (PlayExperienceService.themeHistoryPageSize)

  /* ---------------- icons (kit sprite, line style) ---------------- */
  const SV = {
    back: '<path d="M15 5l-7 7 7 7"/>',
    play: '<path d="M8 5.5v13l10.5-6.5z" fill="currentColor" stroke="none"/>',
    share: '<path d="M12 15V4M8 7.5L12 3.8l4 3.7"/><path d="M7 11H5.5v9h13v-9H17"/>',
    check: '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
    warn: '<path d="M12 8v5M12 16.5h.01"/><circle cx="12" cy="12" r="8.5"/>',
    clock: '<circle cx="12" cy="12" r="8"/><path d="M12 7.5V12l3 2"/>',
  };
  const ic = (k, s) => `<svg class="u3-i" width="${s || 22}" height="${s || 22}" viewBox="0 0 24 24" aria-hidden="true">${SV[k]}</svg>`;
  const fs = (n) => `${n}px`; // 大 / 特大 zoom the whole screen (proto.css .ts-big), so sizes stay in pt here

  /* ---------------- CSS (only the _kit.html rules these pages use, scoped) ---------------- */
  if (!document.getElementById('u3-topic-records-css')) {
    const st = document.createElement('style');
    st.id = 'u3-topic-records-css';
    const R = (sel, body) => SC.map((s) => sel.split(',').map((x) => `${s} ${x.trim()}`).join(',')).join(',') + `{${body}}`;
    st.textContent = [
      SC.map((s) => `${s}{background:#000;color:#fff;overflow:hidden}`).join('\n'),
      SC.map((s) => `${s} .amb{display:none}`).join('\n'),
      R('.u3-tr', 'position:absolute;inset:0;background:#000;color:#fff;font-family:-apple-system,BlinkMacSystemFont,"PingFang SC","Helvetica Neue",sans-serif;-webkit-font-smoothing:antialiased;overflow:hidden;font-size:14px;line-height:1.5'),
      R('.u3-i', 'stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto;display:block'),
      R('.u3-scroll', 'position:absolute;inset:0;overflow-y:auto;overflow-x:hidden;scrollbar-width:none;overscroll-behavior:contain;padding-bottom:40px'),
      R('.u3-scroll::-webkit-scrollbar', 'display:none'),
      R('.u3-c', 'border:0;padding:0;font:inherit;cursor:pointer;width:44px;height:44px;border-radius:50%;background:rgba(44,44,46,.72);-webkit-backdrop-filter:blur(18px);backdrop-filter:blur(18px);display:flex;align-items:center;justify-content:center;color:#fff;flex:0 0 auto;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14)'),
      R('button.u3-c:active,.u3-act:active,.b-run:active,.wbtn:active', 'transform:scale(.96)'),
      R('.u3-bar', 'display:flex;align-items:center;justify-content:space-between;padding:56px 16px 0;gap:10px;position:relative;z-index:4'),
      R('.u3-bar.fix', 'position:absolute;left:0;right:0;top:0;padding-bottom:10px;background:linear-gradient(180deg,#000 70%,rgba(0,0,0,0));opacity:0;pointer-events:none;transition:opacity .2s;z-index:6'),
      R('.u3-bar.fix.on', 'opacity:1;pointer-events:auto'),
      R('.u3-bar.fix .t', `position:absolute;left:70px;right:70px;top:56px;line-height:44px;text-align:center;font-size:${fs(17)};font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis`),
      /* header picture (both phones) */
      R('.b-rh', 'position:relative;height:280px;background-color:#1c1c1e;background-position:center;background-size:cover'),
      R('.b-rh .t', 'position:absolute;left:18px;right:18px;bottom:8px'),
      R('.b-rh .t span', `display:block;font-size:${fs(15)};color:#e5e5ea`),
      R('.b-rh .t b', `display:block;font-size:${fs(44)};font-weight:800;letter-spacing:-.02em;line-height:1.05`),
      /* run cards (phone 1) */
      R('.b-run', 'display:block;width:calc(100% - 32px);text-align:left;border:0;font:inherit;color:inherit;cursor:pointer;margin:10px 16px 0;border-radius:24px;background:#1c1c1e;padding:16px 18px;position:relative;transition:transform .2s'),
      R('.b-run em', `font-style:normal;color:#8e8e93;font-size:${fs(13.5)};display:flex;justify-content:space-between;gap:10px`),
      R('.b-run em span:first-child', 'min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap'),
      R('.b-run em span+span', 'flex:0 0 auto'),
      R('.b-run b', `display:block;font-size:${fs(21)};font-weight:700;letter-spacing:-.01em;margin-top:3px`),
      R('.b-run p', `color:#c7c7cc;font-size:${fs(14.5)};line-height:1.45;margin:4px 0 0;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden`),
      R('.b-run.go', 'background:#fff;color:#000;padding-right:72px'),
      R('.b-run.go em', 'color:#6c6c70'),
      R('.b-run.go .u3-c', 'position:absolute;right:16px;top:50%;margin-top:-20px;width:40px;height:40px;background:#000;box-shadow:none;-webkit-backdrop-filter:none;backdrop-filter:none'),
      R('.b-run:focus-visible,.u3-c:focus-visible,.wbtn:focus-visible,.u3-act:focus-visible', 'outline:2px solid #fff;outline-offset:2px'),
      R('.b-run.go:focus-visible', 'outline-color:#8e8e93'),
      /* skeleton, paging, boxes */
      R('.u3-sk', 'margin:10px 16px 0;height:104px;border-radius:24px;background:linear-gradient(90deg,#1c1c1e 0%,#2c2c2e 50%,#1c1c1e 100%) 0 0/200% 100%;animation:u3tr-sh 1.4s ease-in-out infinite'),
      R('.u3-sk.ln', 'height:16px;border-radius:8px;margin:14px 20px 0'),
      '@keyframes u3tr-sh{from{background-position:100% 0}to{background-position:-100% 0}}',
      R('.u3-more', 'display:flex;justify-content:center;align-items:center;gap:8px;padding:18px 16px 6px;min-height:44px;color:#8e8e93;font-size:' + fs(14)),
      R('.u3-more button', 'border:0;background:none;color:#fff;font:inherit;font-weight:600;cursor:pointer;min-height:44px;padding:0 6px'),
      R('.u3-spin', 'width:20px;height:20px;border-radius:50%;border:2px solid rgba(255,255,255,.25);border-top-color:#fff;animation:u3tr-ro .8s linear infinite;box-sizing:border-box;display:block'),
      '@keyframes u3tr-ro{to{transform:rotate(360deg)}}',
      R('.u3-note', `margin:12px 18px 0;font-size:${fs(13)};color:#8e8e93;display:flex;align-items:center;gap:6px`),
      R('.u3-box', `display:flex;flex-direction:column;align-items:center;gap:12px;text-align:center;color:#8e8e93;font-size:${fs(15)};padding:48px 24px 0`),
      R('.u3-box b', `color:#fff;font-size:${fs(17)};font-weight:600`),
      R('.u3-box .av', `width:56px;height:56px;border-radius:50%;background:#2c2c2e;color:#fff;display:flex;align-items:center;justify-content:center;font-size:${fs(22)};font-weight:600`),
      R('.u3-act', `border:0;font:inherit;cursor:pointer;margin-top:6px;min-height:44px;padding:0 26px;border-radius:22px;background:#fff;color:#000;font-size:${fs(15)};font-weight:600;transition:transform .2s`),
      /* one run (phone 2) */
      R('.u3-one .b-rh', 'height:300px'),
      R('.u3-one .u3-scroll', 'padding-bottom:130px'),
      R('.b-end', 'padding:0 20px;margin-top:-34px;position:relative'),
      R('.b-end h2', `font-size:${fs(34)};font-weight:800;letter-spacing:-.02em;line-height:1.1;margin:0`),
      R('.b-end p', `color:#c7c7cc;font-size:${fs(15.5)};line-height:1.5;margin:8px 0 0`),
      R('.b-kv', 'display:grid;grid-template-columns:repeat(3,1fr);margin:18px 20px 0;gap:8px'),
      R('.b-kv b', `display:block;font-size:${fs(26)};font-weight:700`),
      R('.b-kv span', `font-size:${fs(12.5)};color:#8e8e93`),
      R('.b-ke', 'margin:18px 16px 0;display:flex;flex-direction:column;gap:0'),
      R('.b-ke h5', `font-size:${fs(13.5)};color:#8e8e93;font-weight:600;padding:0 4px 4px;margin:0`),
      R('.b-ke div', `display:flex;align-items:center;gap:10px;min-height:44px;font-size:${fs(16)};border-bottom:.5px solid #2c2c2e;padding:0 4px`),
      R('.b-ke div.me', 'font-weight:700'),
      R('.b-ke em', `margin-left:auto;font-style:normal;color:#8e8e93;font-size:${fs(13)};font-weight:400;flex:0 0 auto`),
      R('.b-ke div.ep', 'flex-direction:column;align-items:flex-start;justify-content:center;gap:2px;padding:10px 4px'),
      R('.b-ke div.ep span', `color:#8e8e93;font-size:${fs(14)}`),
      R('.foot', 'position:absolute;left:0;right:0;bottom:0;padding:28px 16px 30px;background:linear-gradient(180deg,rgba(0,0,0,0),#000 32%);display:flex;flex-direction:column;gap:10px;z-index:8'),
      R('.foot p', `margin:0;text-align:center;color:#8e8e93;font-size:${fs(14)}`),
      R('.wbtn', `border:0;font:inherit;cursor:pointer;width:100%;min-height:52px;border-radius:26px;background:#fff;color:#000;font-weight:600;font-size:${fs(16)};display:flex;align-items:center;justify-content:center;gap:8px;transition:transform .2s`),
      R('.wbtn .u3-spin', 'border-color:rgba(0,0,0,.2);border-top-color:#000'),
      R('.wbtn[aria-disabled="true"]', 'cursor:default'),
      /* reduce motion */
      SC.map((s) => `.reduce-motion ${s} .u3-sk{animation:none}`).join('\n'),
    ].join('\n');
    document.head.appendChild(st);
  }

  /* ---------------- sample data (prototype only) ---------------- */
  const COVER = P.img('gameplay/cover-9915101.jpg'); // drawing p11
  const SAMPLE_THEME = { id: 'u3-rain', title: '雨夜末班车', cover: COVER };
  const theme = (params) => {
    const id = params && params.id;
    const t = id && P.data && P.data.tt && P.data.tt.findTopic ? P.data.tt.findTopic(id) : null;
    return t && t.id === id ? { id, title: t.title, cover: t.cover } : SAMPLE_THEME;
  };
  // Drawn runs, newest first. open: true = unfinished (no result). title: null = server sent no title (走完了).
  const DRAWN = [
    { session: 1043, scene: '第二幕 · 码头', open: true },
    { session: 1042, scene: '第三幕 · 终点站', date: '12月12日', title: '末班车没有停', summary: '你把车票留给了她，自己走回了家。' },
    { session: 1037, scene: '第三幕 · 终点站', date: '11月28日', title: '站台上的伞', summary: '雨停以前，没有人回来拿。' },
  ];
  const ENDINGS = ['末班车没有停', '站台上的伞', '桥下的灯'];
  const SCENES = ['第一幕 · 车站', '第二幕 · 码头', '第三幕 · 终点站'];
  // 'many': 27 runs, so the first page (20) is full and one more page loads on scroll.
  const MANY = DRAWN.concat(Array.from({ length: 24 }, (_, i) => {
    const d = new Date(2026, 10, 20 - i * 3);
    const noTitle = i % 7 === 3;
    return {
      session: 1030 - i,
      scene: SCENES[i % 3],
      date: `${d.getMonth() + 1}月${d.getDate()}日`,
      title: noTitle ? null : ENDINGS[(i + 1) % ENDINGS.length],
      summary: noTitle ? '' : ['雨停以前，没有人回来拿。', '你把车票留给了她，自己走回了家。', '最后一盏灯一直亮到天亮，你在桥下等到了那班船，却没有上去。'][i % 3],
    };
  }));
  const RECORD = {
    1042: { title: '末班车没有停', summary: '你把车票留给了她，自己走回了家。', values: [['7', '信任'], ['3', '线索'], ['2', '勋章']], endings: ['末班车没有停', '站台上的伞'] },
    1037: { title: '站台上的伞', summary: '雨停以前，没有人回来拿。', values: [['5', '信任'], ['2', '线索']], endings: ['末班车没有停', '站台上的伞'] },
  };
  const runsFor = (state) => (state === 'many' || state === 'more-error' ? MANY : state === 'only-unfinished' ? DRAWN.slice(0, 1) : DRAWN);

  /* ---------------- topic-records ---------------- */
  const back = `<button class="u3-c" data-back aria-label="返回">${ic('back')}</button>`;
  const head = (T, count, extra) => `<div class="b-rh" style="background-image:linear-gradient(180deg,rgba(0,0,0,.45),rgba(0,0,0,0) 35%,#000 98%),url(${esc(T.cover)})">
      <div class="u3-bar">${back}<span></span></div>
      <div class="t"><span>${esc(T.title)}</span>${count != null ? `<b data-u3-count>${esc(count)}</b>` : ''}</div></div>${extra || ''}`;
  const countText = (n, more) => `走过 ${n}${more ? '+' : ''} 次`;
  function runCard(r, T, state) {
    if (r.open) {
      const on = state === 'offline' ? ' data-toast="没有网络连接"' : ` data-push="play-session" data-params='${esc(JSON.stringify({ topic: T.id, session: r.session }))}'`;
      return `<button class="b-run go"${on} aria-label="${esc(r.scene)}，还没走完，接着走"><em><span>${esc(r.scene)} · 还没走完</span></em><b>接着走</b><span class="u3-c" aria-hidden="true">${ic('play', 20)}</span></button>`;
    }
    const title = r.title || '走完了';
    const params = esc(JSON.stringify({ session: r.session, id: T.id, title: r.title || '' }));
    return `<button class="b-run" data-zoom data-push="${ONE}" data-params='${params}' aria-label="${esc(title)}，${esc(r.scene)}，${esc(r.date)}"><em><span>${esc(r.scene)}</span><span>${esc(r.date)}</span></em><b>${esc(title)}</b>${r.summary ? `<p>${esc(r.summary)}</p>` : ''}</button>`;
  }
  function renderList(ctx) {
    const s = ctx.state;
    const T = theme(ctx.params);
    const fix = `<div class="u3-bar fix" data-u3-fix aria-hidden="true">${back.replace('data-back', 'data-back tabindex="-1"')}<span class="t">${esc(T.title)}</span><span style="width:44px"></span></div>`;
    let body;
    if (s === 'loading') {
      body = head(T, null) + '<div aria-busy="true" aria-label="正在加载"><div class="u3-sk"></div><div class="u3-sk"></div><div class="u3-sk"></div></div>';
    } else if (s === 'error') {
      body = head(T, null) + `<div class="u3-box" role="alert">${ic('warn', 34)}<b>没加载出来</b><button class="u3-act" data-busy data-busy-then='{"state":"normal"}'>重试</button></div>`;
    } else if (s === 'signed-out') {
      body = head(T, null) + '<div class="u3-box"><span class="av" aria-hidden="true">我</span><b>登录后看你走过的记录</b><button class="u3-act" data-push="login">登录</button></div>';
    } else if (s === 'empty') {
      const go = P.parentOf(LIST) === 'topic-detail' && P.nav.stack().length > 1 && P.nav.stack().slice(-2)[0].id === 'topic-detail'
        ? 'data-back' : `data-push="topic-detail" data-params='${esc(JSON.stringify({ id: ctx.params && ctx.params.id }))}'`;
      body = head(T, null) + `<div class="u3-box">${ic('clock', 34)}<b>还没有走过</b><button class="u3-act" ${go}>去看看这个主题</button></div>`;
    } else {
      const all = runsFor(s);
      const shown = all.slice(0, PAGE);
      const more = all.length > shown.length;
      const off = s === 'offline' ? '<p class="u3-note" role="status">没有网络连接 · 这是上次加载的记录</p>' : '';
      const tail = !more || s === 'offline' ? ''
        : s === 'more-error' ? '<div class="u3-more" data-u3-more role="alert">更早的没加载出来<button data-u3tr="retry">重试</button></div>'
          : '<div class="u3-more" data-u3-more><span class="u3-spin" role="progressbar" aria-label="正在加载"></span></div>';
      body = head(T, countText(shown.length, more), off) + `<div data-u3-runs>${shown.map((r) => runCard(r, T, s)).join('')}</div>${tail}`;
    }
    return `<div class="u3-tr"><div class="u3-scroll" data-u3-scroll>${body}</div>${fix}</div>`;
  }

  const reduced = () => { const ph = document.getElementById('phone'); return !!(ph && ph.classList.contains('reduce-motion')) || !!(window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches); };
  const fadeIn = (root) => { if (reduced() && root.animate) requestAnimationFrame(() => root.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 220, easing: 'ease-out' })); };
  const compactBar = (root) => {
    const sc = root.querySelector('[data-u3-scroll]'); const fix = root.querySelector('[data-u3-fix]');
    if (!sc || !fix) return;
    sc.addEventListener('scroll', () => { const on = sc.scrollTop > 230; fix.classList.toggle('on', on); fix.setAttribute('aria-hidden', on ? 'false' : 'true'); }, { passive: true });
  };

  function bindList(root, ctx) {
    compactBar(root);
    const T = theme(ctx.params);
    const sc = root.querySelector('[data-u3-scroll]');
    const all = runsFor(ctx.state);
    let shown = Math.min(PAGE, all.length);
    let loading = false;
    let failed = ctx.state === 'more-error';
    const load = (force) => {
      if (loading || failed || shown >= all.length || ctx.state === 'offline') return;
      if (force !== true && sc.scrollTop + sc.clientHeight < sc.scrollHeight - 300) return;
      loading = true;
      setTimeout(() => {
        if (!root.isConnected) return;
        const from = shown; shown = Math.min(all.length, shown + PAGE);
        root.querySelector('[data-u3-runs]').insertAdjacentHTML('beforeend', all.slice(from, shown).map((r) => runCard(r, T, ctx.state)).join(''));
        const c = root.querySelector('[data-u3-count]'); if (c) c.textContent = countText(shown, shown < all.length);
        if (shown >= all.length) { const m = root.querySelector('[data-u3-more]'); if (m) m.remove(); }
        loading = false;
      }, 700);
    };
    if (sc) sc.addEventListener('scroll', load, { passive: true });
    root.addEventListener('click', (e) => {
      const b = e.target.closest('[data-u3tr="retry"]'); if (!b) return;
      const m = root.querySelector('[data-u3-more]');
      m.removeAttribute('role'); m.innerHTML = '<span class="u3-spin" role="progressbar" aria-label="正在加载"></span>';
      failed = false; load(true);
    });
    fadeIn(root);
  }

  /* ---------------- topic-record ---------------- */
  function renderOne(ctx) {
    const s = ctx.state;
    const T = theme(ctx.params);
    const sid = +(ctx.params && ctx.params.session) || 1042;
    const share = s === 'loading' || s === 'error' ? '<span style="width:44px"></span>'
      : P.pages['send-to-chat'] // the theme only (kind theme), never the ending; the shared share sheet until send-to-chat lands
        ? `<button class="u3-c" data-push="send-to-chat" data-params='${esc(JSON.stringify({ kind: 'theme', id: T.id, title: T.title, picture: T.cover }))}' aria-label="分享这个主题">${ic('share')}</button>`
        : `<button class="u3-c" data-sheet="share" aria-label="分享这个主题">${ic('share')}</button>`;
    const top = `<div class="b-rh" style="background-image:linear-gradient(180deg,rgba(0,0,0,.4),rgba(0,0,0,0) 35%,#000 98%),url(${esc(T.cover)})"><div class="u3-bar">${back}${share}</div></div>`;
    const fix = (title) => `<div class="u3-bar fix" data-u3-fix aria-hidden="true">${back.replace('data-back', 'data-back tabindex="-1"')}<span class="t">${esc(title)}</span><span style="width:44px"></span></div>`;
    if (s === 'loading') {
      return `<div class="u3-tr u3-one"><div class="u3-scroll" aria-busy="true" aria-label="正在加载">${top}<div class="u3-sk ln" style="height:34px;width:62%;margin-top:-34px;position:relative"></div><div class="u3-sk ln" style="width:80%"></div><div class="u3-sk ln" style="width:50%;margin-top:30px"></div><div class="u3-sk ln" style="width:70%"></div></div></div>`;
    }
    if (s === 'error') {
      return `<div class="u3-tr u3-one"><div class="u3-scroll">${top}<div class="u3-box" role="alert" style="padding-top:8px">${ic('warn', 34)}<b>这一次没加载出来</b><button class="u3-act" data-busy data-busy-then='{"state":"normal"}'>重试</button></div></div></div>`;
    }
    let rec;
    if (s === 'untitled') rec = { title: null, summary: '', values: [['4', '信任'], ['1', '线索']], endings: null };
    else rec = Object.assign({}, RECORD[sid] || RECORD[1042]);
    if (s === 'full') {
      rec.items = [['旧车票', 1], ['黑伞', 1], ['硬币', 3]];
      rec.medals = [['守约的人', 1], ['夜行者', 1]];
      rec.epilogues = [['她', '后来她在码头开了一家小店，门口总放着一把伞。']];
      rec.exhibits = ['1998 年的末班车时刻表', '一张没有剪过的车票'];
    }
    const title = rec.title || '走完了';
    const kv = rec.values.length ? `<div class="b-kv">${rec.values.slice(0, 3).map(([v, l]) => `<div><b>${esc(v)}</b><span>${esc(l)}</span></div>`).join('')}</div>` : '';
    const list = (h, rows) => `<div class="b-ke"><h5>${h}</h5>${rows}</div>`;
    const qty = (rows) => rows.map(([n, q]) => `<div><span>${esc(n)}</span><em>×${q}</em></div>`).join('');
    let more = '';
    if (rec.items) more += list('道具', qty(rec.items));
    if (rec.medals) more += list('勋章', qty(rec.medals));
    if (rec.epilogues) more += list('尾声', rec.epilogues.map(([n, l]) => `<div class="ep"><b>${esc(n)}</b><span>${esc(l)}</span></div>`).join(''));
    if (rec.exhibits) more += list('展品', rec.exhibits.map((x) => `<div>${esc(x)}</div>`).join(''));
    const endings = rec.endings ? list('找到过的结局', rec.endings.map((e) => {
      const me = rec.title && e === rec.title;
      return `<div class="${me ? 'me' : ''}"${me ? ` aria-label="${esc(e)}，这一次"` : ''}>${ic('check', 18)}${esc(e)}${me ? '<em aria-hidden="true">这一次</em>' : ''}</div>`;
    }).join('')) : '';
    const dialog = esc(JSON.stringify({ title: '再走一次？', msg: '这一次的记录会一直留着。', ok: '再走一次', then: { state: 'replaying' } }));
    let foot;
    if (s === 'replaying') foot = '<div class="foot"><button class="wbtn" aria-disabled="true" aria-label="正在开始"><span class="u3-spin"></span></button></div>';
    else if (s === 'replay-failed') foot = `<div class="foot"><p role="alert">没能重新开始，稍后再试</p><button class="wbtn" data-dialog='${dialog}'>再走一次</button></div>`;
    else foot = `<div class="foot"><button class="wbtn" data-dialog='${dialog}'>再走一次</button></div>`;
    return `<div class="u3-tr u3-one"><div class="u3-scroll" data-u3-scroll>${top}<div class="b-end"><h2>${esc(title)}</h2>${rec.summary ? `<p>${esc(rec.summary)}</p>` : ''}</div>${kv}${more}${endings}</div>${fix(title)}${foot}</div>`;
  }
  function bindOne(root, ctx) {
    compactBar(root);
    if (ctx.state === 'replaying') {
      // the server's replay answer, then into the game; the prototype waits a moment
      setTimeout(() => {
        const top = [...document.querySelectorAll('#stack > .screen')].pop();
        if (root.isConnected && top === root) { P.nav.setState('normal'); P.nav.push('play-session', { topic: theme(ctx.params).id }); }
      }, 1100);
    }
    fadeIn(root);
  }

  /* ---------------- pages ---------------- */
  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, {
    many: P.stateNames.many || '很多次（翻页）', 'more-error': P.stateNames['more-error'] || '翻页失败', 'only-unfinished': P.stateNames['only-unfinished'] || '只有没走完的',
    full: P.stateNames.full || '有道具勋章尾声展品', untitled: P.stateNames.untitled || '没有结局名', replaying: P.stateNames.replaying || '正在重新开始', 'replay-failed': P.stateNames['replay-failed'] || '重新开始失败',
  });
  P.page({
    id: LIST, title: '走过的记录', area: '主题', route: null, large: false, nav: false, tabbar: false,
    states: ['normal', 'many', 'only-unfinished', 'empty', 'loading', 'error', 'more-error', 'signed-out', 'offline'],
    render: renderList, bind: bindList,
  });
  P.page({
    id: ONE, title: '这一次', area: '主题', route: null, large: false, nav: false, tabbar: false,
    states: ['normal', 'full', 'untitled', 'loading', 'error', 'replaying', 'replay-failed'],
    render: renderOne, bind: bindOne,
  });
  P.parents[LIST] = 'topic-detail';
  P.parents[ONE] = LIST;
  // The forms kit turns every 20 pt side margin into 16; the drawing sets 20 for the ending, numbers and header text.
  if (P.fk && Array.isArray(P.fk.KEEP)) P.fk.KEEP.push(LIST, ONE);

  /* ---------------- entry: 我走过 N 次 on topic-detail ---------------- */
  const td = P.pages['topic-detail'];
  if (td && !td.__u3tr) {
    td.__u3tr = true;
    const r0 = td.render;
    td.render = function (ctx) {
      const html = r0.call(this, ctx);
      if (typeof html !== 'string') return html;
      const params = esc(JSON.stringify({ id: (ctx.params && ctx.params.id) || 't1' }));
      // the old 游玩记录 row (zzz-r2-1219f-a.js) is shown only where a signed-in person may have runs; same places here
      return html.replace(/<button type="button" class="r2-row tap" data-ttopt=["']history["']>[\s\S]*?<\/button>/,
        (m) => m.replace(/ data-ttopt=["']history["']/, ` data-push="${LIST}" data-params='${params}' aria-label="我走过 ${DRAWN.length} 次"`)
          .replace(/<span class="r2-rt">[\s\S]*?<\/span><\/span>/, `<span class="r2-rt"><b>我走过 ${DRAWN.length} 次</b></span>`));
    };
  }

  Object.assign(window.__EN || {}, {
    '走过的记录': 'My runs', '这一次': 'This run', '还没走完': 'not finished', '接着走': 'Continue', '走完了': 'Finished', '返回': 'Back',
    '还没有走过': 'No runs yet', '去看看这个主题': 'See this theme', '没加载出来': "Couldn't load", '重试': 'Try again', '登录后看你走过的记录': 'Sign in to see your runs',
    '登录': 'Sign in', '没有网络连接 · 这是上次加载的记录': 'Offline · showing what was loaded last', '更早的没加载出来': "Older runs didn't load", '没有网络连接': 'No internet connection',
    '找到过的结局': 'Endings found', '道具': 'Items', '勋章': 'Medals', '尾声': 'Epilogue', '展品': 'Exhibits', '再走一次': 'Play again', '再走一次？': 'Play again?',
    '这一次的记录会一直留着。': 'This run stays in your records.', '没能重新开始，稍后再试': "Couldn't start again. Try later.", '这一次没加载出来': "This run didn't load", '分享这个主题': 'Share this theme',
    '很多次（翻页）': 'Many runs (paging)', '翻页失败': 'Next page failed', '只有没走完的': 'Only unfinished', '有道具勋章尾声展品': 'With items, medals, epilogue, exhibits',
    '没有结局名': 'No ending title', '正在重新开始': 'Starting again', '重新开始失败': 'Replay failed',
  });
})(window.Proto);
