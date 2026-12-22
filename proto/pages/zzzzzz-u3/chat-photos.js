/* u3 · chat-photos (照片), 12-22.
   Spec: handoff/u3b/chat-photos.md + chat-photos.html phones 1 and 2 (proto/u3-spec-1222).
   New page: every picture of one chat, grouped by the day it was sent (newest day first; the day's first picture is
   2 × 2, the rest 1 × 1, 2 px gaps, three columns), a full-screen viewer that grows out of the tapped tile and shrinks
   back on close (swipe sideways, pinch, double tap, pull down), and three actions: 存到相册 · 发给朋友 · 在聊天里看.
   Params: id (chat id), optional msg (open the viewer on that message's picture).
   Sample people and pictures are prototype data only. Scoped under .screen[data-page="chat-photos"], prefix u3-. */
(function (P) {
  'use strict';
  const { esc } = P;
  const CH = P.chan;
  const ID = 'chat-photos';
  const SC = `.screen[data-page="${ID}"]`;
  const A = (n) => P.img(n);
  const ME = 'me';

  /* ---------------- icons (kit sprite, line style) ---------------- */
  const SV = {
    back: '<path d="M15 5l-7 7 7 7"/>',
    x: '<path d="M6 6l12 12M18 6L6 18"/>',
    more: '<path d="M5 12h.01M12 12h.01M19 12h.01" stroke-width="3.2"/>',
    save: '<path d="M12 4v11M7.5 11l4.5 4.5 4.5-4.5M5 20h14"/>',
    send: '<path d="M4 12l16-7-6 16-3-7z"/>',
    chat: '<path d="M5 5h14v11h-7l-4 4v-4H5z"/>',
    check: '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
    photo: '<rect x="4" y="5" width="16" height="14" rx="3"/><path d="M5 17l4.5-4.5 3 3 2.5-2.5 4 4"/><circle cx="15.5" cy="9" r="1.2"/>',
    warn: '<path d="M12 8v5M12 16.5h.01"/><circle cx="12" cy="12" r="8.5"/>',
  };
  const ic = (k, s) => `<svg class="u3-i" width="${s || 22}" height="${s || 22}" viewBox="0 0 24 24" aria-hidden="true">${SV[k]}</svg>`;

  /* ---------------- CSS (only the _kit.html rules this page uses, scoped) ---------------- */
  if (!document.getElementById('u3-chat-photos-css')) {
    const st = document.createElement('style');
    st.id = 'u3-chat-photos-css';
    const R = (sel, body) => sel.split(',').map((x) => `${SC} ${x.trim()}`).join(',') + `{${body}}`;
    st.textContent = [
      `${SC}{background:#000;color:#fff;overflow:hidden}`,
      `${SC} .amb{display:none}`,
      R('.u3-cp', 'position:absolute;inset:0;background:#000;color:#fff;font-family:-apple-system,BlinkMacSystemFont,"PingFang SC","Helvetica Neue",sans-serif;-webkit-font-smoothing:antialiased;overflow:hidden'),
      R('.u3-i', 'stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto;display:block'),
      R('.u3-scroll', 'position:absolute;inset:0;overflow-y:auto;overflow-x:hidden;scrollbar-width:none;overscroll-behavior:contain;padding-bottom:40px'),
      R('.u3-scroll::-webkit-scrollbar', 'display:none'),
      R('.u3-c', 'border:0;padding:0;font:inherit;cursor:pointer;width:44px;height:44px;border-radius:50%;background:rgba(44,44,46,.72);-webkit-backdrop-filter:blur(18px);backdrop-filter:blur(18px);display:flex;align-items:center;justify-content:center;color:#fff;flex:0 0 auto;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14)'),
      R('button.u3-c:active,.u3-act:active', 'transform:scale(.96)'),
      /* top bar + title (phone 1) */
      R('.u3-bar', 'display:flex;align-items:center;justify-content:space-between;padding:56px 16px 0;gap:10px;position:relative;z-index:4'),
      R('.u3-bar.fix', 'position:absolute;left:0;right:0;top:0;padding-bottom:10px;background:linear-gradient(180deg,#000 70%,rgba(0,0,0,0));opacity:0;pointer-events:none;transition:opacity .2s;z-index:6'),
      R('.u3-bar.fix.on', 'opacity:1;pointer-events:auto'),
      R('.u3-bar.fix .t', 'position:absolute;left:70px;right:70px;top:56px;line-height:44px;text-align:center;font-size:17px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis'),
      R('.u3-pd', 'padding:18px 14px 8px;font-size:20px;font-weight:700;display:flex;align-items:baseline;gap:8px;margin:0'),
      R('.u3-pd small', 'font-size:13px;font-weight:400;color:#8e8e93'),
      R('.u3-pd.big', 'font-size:30px;padding-top:8px'),
      R('.u3-pd.big small', 'font-size:16px'),
      R('.u3-note', 'padding:0 14px 4px;font-size:13px;color:#8e8e93'),
      /* day mosaic */
      R('.u3-mo', 'display:grid;grid-template-columns:repeat(3,1fr);gap:2px;grid-auto-flow:row dense'),
      R('.u3-mo .t', 'aspect-ratio:1;border:0;padding:0;margin:0;background:#1c1c1e center/cover no-repeat;cursor:pointer;display:block;min-width:0'),
      R('.u3-mo .t.l', 'grid-column:1 / span 2;grid-row:1 / span 2'),
      R('.u3-mo.r .t.l', 'grid-column:2 / span 2'),
      R('.u3-mo .t:focus-visible', 'outline:2px solid #fff;outline-offset:-2px'),
      R('.u3-mo .t.gone', 'visibility:hidden'),
      R('.u3-mo.u3-skg .t', 'cursor:default;background:#1c1c1e'),
      R('.u3-sk-h', 'height:14px;width:130px;border-radius:7px;background:#1c1c1e;margin:22px 14px 12px'),
      R('.u3-more', 'display:flex;justify-content:center;padding:18px 0 6px'),
      R('.u3-spin', 'width:20px;height:20px;border-radius:50%;border:2px solid rgba(255,255,255,.25);border-top-color:#fff;animation:u3cp-ro .8s linear infinite;box-sizing:border-box;display:block'),
      '@keyframes u3cp-ro{to{transform:rotate(360deg)}}',
      /* empty / error */
      R('.u3-box', 'position:absolute;left:24px;right:24px;top:42%;transform:translateY(-50%);display:flex;flex-direction:column;align-items:center;gap:12px;text-align:center;color:#8e8e93;font-size:15px'),
      R('.u3-box b', 'color:#fff;font-size:17px;font-weight:600'),
      R('.u3-act', 'border:0;font:inherit;cursor:pointer;margin-top:6px;min-height:44px;padding:0 26px;border-radius:22px;background:#fff;color:#000;font-size:15px;font-weight:600'),
      /* viewer (phone 2) */
      R('.u3-vw', 'position:absolute;inset:0;z-index:20;visibility:hidden;pointer-events:none'),
      R('.u3-vw.on', 'visibility:visible;pointer-events:auto'),
      R('.u3-vw .bg', 'position:absolute;inset:0;background:#000;opacity:0'),
      R('.u3-vw .ui', 'opacity:0;transition:opacity .2s'),
      R('.u3-vw.shown .ui', 'opacity:1'),
      R('.u3-vw .hd', 'position:absolute;left:14px;right:14px;top:50px;display:flex;justify-content:space-between;align-items:center;gap:10px;text-align:center;font-size:15px;font-weight:600;line-height:1.25;z-index:3'),
      R('.u3-vw .hd>div', 'min-width:0;flex:1'),
      R('.u3-vw .hd small', 'display:block;color:#8e8e93;font-weight:400;font-size:12px'),
      R('.u3-vw .hd .nm', 'display:block;white-space:nowrap;overflow:hidden;text-overflow:ellipsis'),
      R('.u3-stage', 'position:absolute;left:0;right:0;top:112px;bottom:184px;overflow:hidden;touch-action:none;z-index:1'),
      R('.u3-track', 'position:absolute;inset:0;display:flex;will-change:transform'),
      R('.u3-sl', 'flex:0 0 100%;height:100%;overflow:hidden;position:relative'),
      R('.u3-sl .im', 'position:absolute;inset:0;background:#1c1c1e center/cover no-repeat;transform-origin:0 0;will-change:transform'),
      R('.u3-ghost', 'position:absolute;z-index:25;background:#1c1c1e center/cover no-repeat;pointer-events:none'),
      R('.u3-fs', 'position:absolute;left:0;right:0;bottom:104px;height:44px;display:flex;gap:3px;align-items:center;overflow-x:auto;scrollbar-width:none;padding:0 50%;box-sizing:border-box;z-index:2'),
      R('.u3-fs::-webkit-scrollbar', 'display:none'),
      R('.u3-fs button', 'flex:0 0 auto;width:22px;height:40px;border:0;padding:0;border-radius:4px;background:#1c1c1e center/cover no-repeat;opacity:.55;cursor:pointer;transition:width .3s cubic-bezier(.2,.85,.2,1),margin .3s,opacity .3s'),
      R('.u3-fs button.on', 'width:40px;margin:0 6px;opacity:1'),
      R('.u3-va', 'position:absolute;left:24px;right:24px;bottom:28px;display:grid;grid-template-columns:repeat(3,1fr);text-align:center;font-size:12px;color:#d1d1d6;z-index:2'),
      R('.u3-va button', 'border:0;background:none;color:inherit;font:inherit;cursor:pointer;display:flex;flex-direction:column;align-items:center;gap:5px;min-height:44px;padding:4px 0'),
      R('.u3-va button:active', 'opacity:.6'),
      R('.u3-va .ico', 'width:24px;height:24px;display:flex;align-items:center;justify-content:center'),
      R('.u3-va .ico .u3-i', 'width:24px;height:24px'),
      R('.u3-va .ok .u3-i', 'animation:u3cp-pop .35s cubic-bezier(.2,1.4,.4,1) both'),
      '@keyframes u3cp-pop{from{transform:scale(.4);opacity:0}}',
      /* larger text: keep the viewer bars on one line */
      `#phone.ts-big ${SC} .u3-va{left:8px;right:8px}`,
      /* reduce motion: no growing / sliding, only fades */
      `.reduce-motion ${SC} .u3-fs button{transition:opacity .2s}`,
      `.reduce-motion ${SC} .u3-va .ok .u3-i{animation:none}`,
    ].join('\n');
    document.head.appendChild(st);
  }

  /* ---------------- sample data (prototype only) ---------------- */
  // drawing names → existing prototype files (README image map). p1/p14/p17 have no file: mapped to p7/p11/p5.
  const IMG = { p5: 'gameplay/cover-9913601.jpg', p7: 'gameplay/cover-9914301.jpg', p8: 'gameplay/cover-9914401.jpg', p11: 'gameplay/cover-9915101.jpg',
    p12: 'fe-night.jpg', p13: 'shanghai-slice.jpg', p16: 'midlife-day.jpg', p19: 'treasure-hunter.jpg', p20: 'gameplay/xm-sh.jpg', p21: 'club_apply_hero.jpg' };
  const PEOPLE = { 'u3-zhou': '老周', 'u3-lin': '林野', 'u3-you': '阿柚', 'u3-man': '小满', me: '我', 'u3-blocked': '路人甲' };
  const BLOCKED = new Set(['u3-blocked']);
  const WEEK = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];
  // drawn chat c1: 48 visible pictures over five Saturdays (2026), newest first. Per day: [month, day, count, first pictures as drawn]
  const DAYS = [
    [12, 19, 14, ['p21', 'p12', 'p20', 'p11', 'p8', 'p5']],
    [12, 12, 9, ['p16', 'p13', 'p19', 'p11', 'p7', 'p5']],
    [12, 5, 11, ['p8', 'p20', 'p12', 'p21', 'p13']],
    [11, 28, 8, ['p19', 'p7', 'p16']],
    [11, 21, 6, ['p13', 'p5']],
  ];
  const CYCLE = ['p12', 'p20', 'p8', 'p13', 'p16', 'p19', 'p7', 'p5', 'p11', 'p21'];
  const WHO = ['u3-zhou', 'u3-lin', 'u3-you', 'me', 'u3-man'];
  let SEQ = 0;
  function drawnList() {
    const out = [];
    DAYS.forEach(([mo, d, n, head], di) => {
      for (let k = 0; k < n; k += 1) {
        const p = head[k] || CYCLE[(k * 3 + di) % CYCLE.length];
        const mins = 20 * 60 + 14 - k * 7 - di * 11; // newest first inside the day
        const sender = di === 0 && k === 0 ? 'u3-zhou' : WHO[(k + di) % WHO.length];
        out.push({ id: `u3cp-${di}-${k}`, msg: `m-${di}-${k}`, sender, src: A(IMG[p]), y: 2026, mo, d, hh: Math.floor(mins / 60), mm: mins % 60, w: 1080, h: 1440 });
      }
      // never listed: under review, removed, or from someone I blocked
      out.push({ id: `u3cp-${di}-r`, msg: `m-${di}-r`, sender: 'u3-lin', src: A(IMG.p7), y: 2026, mo, d, hh: 9, mm: 1, review: true });
      if (di === 1) out.push({ id: `u3cp-${di}-x`, msg: `m-${di}-x`, sender: 'u3-you', src: A(IMG.p8), y: 2026, mo, d, hh: 9, mm: 2, removed: true });
      if (di === 2) out.push({ id: `u3cp-${di}-b`, msg: `m-${di}-b`, sender: 'u3-blocked', src: A(IMG.p12), y: 2026, mo, d, hh: 9, mm: 3 });
    });
    return out;
  }
  // another chat: build the list from the messages already loaded on the phone (no server list yet → no total)
  function fromMessages(c) {
    const now = new Date(2026, 11, 22, 20, 0);
    return (c.msgs || []).filter((m) => m.type === 'image').reverse().map((m, i) => {
      const t = new Date(now.getTime() - i * 37 * 60000);
      return { id: 'u3cp-' + m.id, msg: m.id, sender: m.from || ME, src: m.src, y: t.getFullYear(), mo: t.getMonth() + 1, d: t.getDate(), hh: t.getHours(), mm: t.getMinutes() };
    });
  }
  const visible = (x) => !x.review && !x.removed && !BLOCKED.has(x.sender);
  const dayKey = (x) => `${x.y}-${x.mo}-${x.d}`;
  const two = (n) => String(n).padStart(2, '0');
  const stamp = (x) => `${x.mo}月${x.d}日 ${two(x.hh)}:${two(x.mm)}`;
  function groupByDay(list) {
    const out = []; const at = {};
    list.forEach((x) => {
      const k = dayKey(x);
      if (!at[k]) { at[k] = { key: k, mo: x.mo, d: x.d, wd: WEEK[new Date(x.y, x.mo - 1, x.d).getDay()], items: [] }; out.push(at[k]); }
      at[k].items.push(x);
    });
    return out;
  }
  const PAGE_DAYS = 3; // days per page from the (future) server list; the rest load as the person scrolls

  /* ---------------- per-screen session ---------------- */
  function model(ctx) {
    const p = ctx.params || {};
    const c = CH && CH.conv ? CH.conv(p, 'channel') : { id: 'c1', msgs: [] };
    const drawn = !p.id || c.id === 'c1';
    const local = ctx.state === 'local' || !drawn;
    let all = (drawn ? drawnList() : fromMessages(c)).filter(visible);
    if (ctx.state === 'one') all = all.slice(0, 1);
    if (ctx.state === 'empty') all = [];
    const days = groupByDay(all);
    const shownDays = ctx.state === 'offline' ? 2 : local ? Math.min(2, days.length) : Math.min(PAGE_DAYS, days.length);
    return { c, chatId: c.id || 'c1', all, days, shownDays, local, total: local ? null : all.length, saved: {}, saving: null, perm: 'unknown', i: 0, open: false, mine: (x) => x.sender === ME };
  }
  const loadedItems = (M) => M.days.slice(0, M.shownDays).reduce((a, d) => a.concat(d.items), []);

  /* ---------------- render ---------------- */
  function tile(x, big, label) {
    return `<button class="t${big ? ' l' : ''}" data-u3cp="open" data-pid="${x.id}" style="background-image:url(${x.src})" aria-label="${esc(label)}"></button>`;
  }
  function dayHtml(day, di, M) {
    const n = M.local ? '' : ` · ${day.items.length} 张`;
    const tiles = day.items.map((x, k) => tile(x, k === 0, `${PEOPLE[x.sender] || ''} 发的照片，${stamp(x)}`)).join('');
    return `<h2 class="u3-pd">${day.mo}月${day.d}日 <small>${day.wd}${n}</small></h2><div class="u3-mo${di % 2 ? ' r' : ''}">${tiles}</div>`;
  }
  function gridHtml(M) {
    return M.days.slice(0, M.shownDays).map((d, i) => dayHtml(d, i, M)).join('');
  }
  function skeleton() {
    const t = (big) => `<i class="t${big ? ' l' : ''}"></i>`;
    const blk = (r) => `<div class="u3-sk-h"></div><div class="u3-mo u3-skg${r ? ' r' : ''}" aria-hidden="true">${t(1)}${t()}${t()}${t()}${t()}${t()}</div>`;
    return blk(0) + blk(1);
  }
  function viewerHtml() {
    return `<div class="u3-vw" data-u3-vw role="dialog" aria-modal="true" aria-label="照片">
      <div class="bg"></div>
      <div class="hd ui"><button class="u3-c" data-u3cp="close" aria-label="关闭">${ic('x')}</button><div aria-live="polite"><span class="nm" data-u3-nm></span><small data-u3-tm></small></div><button class="u3-c" data-u3cp="more" aria-label="更多">${ic('more')}</button></div>
      <div class="u3-stage" data-u3-stage><div class="u3-track" data-u3-track></div></div>
      <div class="u3-fs ui" data-u3-fs aria-label="照片列表"></div>
      <div class="u3-va ui">
        <button data-u3cp="save" aria-label="存到相册"><span class="ico" data-u3-save>${ic('save', 24)}</span>存到相册</button>
        <button data-u3cp="send" aria-label="发给朋友"><span class="ico">${ic('send', 24)}</span>发给朋友</button>
        <button data-u3cp="chat" aria-label="在聊天里看"><span class="ico">${ic('chat', 24)}</span>在聊天里看</button>
      </div>
    </div>`;
  }
  function render(ctx) {
    const s = ctx.state;
    const M = model(ctx);
    const back = `<button class="u3-c" data-back aria-label="返回">${ic('back')}</button>`;
    const count = s === 'loading' || s === 'error' || !M.total ? '' : ` <small>${M.total}</small>`;
    const head = `<div class="u3-bar">${back}<span></span></div><h1 class="u3-pd big">照片${count}</h1>`;
    let body;
    if (s === 'loading') body = `<div class="u3-scroll" aria-busy="true">${head}${skeleton()}</div>`;
    else if (s === 'error') body = `<div class="u3-scroll">${head}</div><div class="u3-box">${ic('warn', 34)}<b>照片没加载出来</b><button class="u3-act" data-u3cp="retry">重试</button></div>`;
    else if (!M.all.length) body = `<div class="u3-scroll">${head}</div><div class="u3-box">${ic('photo', 34)}<b>还没有照片</b></div>`;
    else {
      const off = s === 'offline' ? '<p class="u3-note" role="status">没有网络连接</p>' : '';
      const more = M.shownDays < M.days.length && s !== 'offline' ? '<div class="u3-more" data-u3-more><span class="u3-spin" role="progressbar" aria-label="正在加载"></span></div>' : '';
      body = `<div class="u3-scroll" data-u3-scroll>${head}${off}<div data-u3-grid>${gridHtml(M)}</div>${more}</div>`;
    }
    const fix = `<div class="u3-bar fix" data-u3-fix aria-hidden="true">${back.replace('data-back', 'data-back tabindex="-1"')}<span class="t">照片</span><span style="width:44px"></span></div>`;
    return `<div class="u3-cp">${body}${fix}${viewerHtml()}</div>`;
  }

  /* ---------------- behaviour ---------------- */
  const reduced = () => { const ph = document.getElementById('phone'); return !!(ph && ph.classList.contains('reduce-motion')) || !!(window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches); };
  const haptic = (k) => { if (P.haptic) P.haptic(k); };
  const EASE = 'cubic-bezier(.2,.85,.2,1)';

  function bind(root, ctx) {
    const M = model(ctx);
    const S = { M, root, ctx };
    root.__u3cp = S;
    const scroll = root.querySelector('[data-u3-scroll]');
    const fix = root.querySelector('[data-u3-fix]');
    const vw = root.querySelector('[data-u3-vw]');
    const stage = vw.querySelector('[data-u3-stage]');
    const track = vw.querySelector('[data-u3-track]');
    const strip = vw.querySelector('[data-u3-fs]');
    const items = () => loadedItems(M);
    const anyScroll = root.querySelector('.u3-scroll');

    /* compact bar once the big title scrolls away */
    if (anyScroll) anyScroll.addEventListener('scroll', () => { fix.classList.toggle('on', anyScroll.scrollTop > 70); fix.setAttribute('aria-hidden', anyScroll.scrollTop > 70 ? 'false' : 'true'); }, { passive: true });

    /* paging: load the next days when the person nears the end */
    let loading = false;
    const maybeMore = () => {
      if (!scroll || loading || M.shownDays >= M.days.length || ctx.state === 'offline') return;
      if (scroll.scrollTop + scroll.clientHeight < scroll.scrollHeight - 300) return;
      loading = true;
      setTimeout(() => {
        if (!root.isConnected) return;
        const from = M.shownDays; M.shownDays = Math.min(M.days.length, M.shownDays + 2);
        const grid = root.querySelector('[data-u3-grid]');
        grid.insertAdjacentHTML('beforeend', M.days.slice(from, M.shownDays).map((d, i) => dayHtml(d, from + i, M)).join(''));
        if (M.shownDays >= M.days.length) { const m = root.querySelector('[data-u3-more]'); if (m) m.remove(); }
        if (S.open) buildSlides(); // the viewer list grows too
        loading = false;
        maybeMore();
      }, 700);
    };
    if (scroll) scroll.addEventListener('scroll', maybeMore, { passive: true });

    /* ---- viewer ---- */
    let W = 0; let zoom = { s: 1, x: 0, y: 0 };
    function buildSlides() {
      const list = items();
      track.innerHTML = list.map((x) => `<div class="u3-sl" data-pid="${x.id}"><div class="im" style="background-image:url(${x.src})" role="img" aria-label="${esc(`${PEOPLE[x.sender] || ''} 发的照片`)}"></div></div>`).join('');
      strip.innerHTML = list.map((x, k) => `<button data-u3cp="jump" data-k="${k}" style="background-image:url(${x.src})" aria-label="第 ${k + 1} 张"></button>`).join('');
      place(false);
    }
    const cur = () => items()[S.i];
    const curIm = () => track.children[S.i] && track.children[S.i].querySelector('.im');
    function place(anim) {
      W = stage.clientWidth;
      track.style.transition = anim && !reduced() ? `transform .38s ${EASE}` : 'none';
      track.style.transform = `translateX(${-S.i * W}px)`;
      const x = cur(); if (!x) return;
      vw.querySelector('[data-u3-nm]').textContent = PEOPLE[x.sender] || '';
      vw.querySelector('[data-u3-tm]').textContent = stamp(x);
      [...strip.children].forEach((b, k) => { b.classList.toggle('on', k === S.i); b.setAttribute('aria-current', k === S.i ? 'true' : 'false'); });
      const on = strip.children[S.i];
      // thumbs are 22 wide + 3 gap, the current one 40 + 6 margin each side; computed, not measured, because widths are mid-transition
      if (on) strip.scrollTo({ left: parseFloat(getComputedStyle(strip).paddingLeft) + S.i * 25 + 26 - strip.clientWidth / 2, behavior: anim && !reduced() ? 'smooth' : 'auto' });
      saveIcon();
    }
    function go(k) {
      const n = items().length; k = Math.max(0, Math.min(n - 1, k));
      if (k !== S.i) { resetZoom(true); S.i = k; haptic('light'); }
      place(true);
    }
    const tileOf = (x) => x && root.querySelector(`[data-u3-grid] .t[data-pid="${x.id}"]`);
    function rectIn(el) { const a = el.getBoundingClientRect(); const b = root.getBoundingClientRect(); const z = (root.offsetWidth ? b.width / root.offsetWidth : 1) || 1; return { l: (a.left - b.left) / z, t: (a.top - b.top) / z, w: a.width / z, h: a.height / z }; }
    function ghost(src, from, to, ms, done) {
      const g = document.createElement('div'); g.className = 'u3-ghost'; g.style.backgroundImage = `url(${src})`;
      root.querySelector('.u3-cp').appendChild(g);
      const k = (r) => ({ left: r.l + 'px', top: r.t + 'px', width: r.w + 'px', height: r.h + 'px' });
      const an = g.animate([k(from), k(to)], { duration: ms, easing: EASE, fill: 'forwards' });
      an.onfinish = () => { done && done(); g.remove(); };
      return an;
    }
    function open(k, animate, kb) {
      S.i = k; S.open = true; S.kb = !!kb;
      buildSlides();
      vw.classList.add('on');
      const bg = vw.querySelector('.bg');
      const t = tileOf(cur());
      if (!animate || reduced() || !t) {
        bg.animate([{ opacity: animate ? 0 : 1 }, { opacity: 1 }], { duration: animate ? 220 : 1, fill: 'forwards' });
        vw.classList.add('shown');
        stage.style.opacity = '1';
      } else {
        stage.style.opacity = '0';
        t.classList.add('gone');
        bg.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 300, fill: 'forwards' });
        ghost(cur().src, rectIn(t), rectIn(stage), 420, () => { stage.style.opacity = '1'; t.classList.remove('gone'); });
        setTimeout(() => vw.classList.add('shown'), 160);
      }
      if (kb) setTimeout(() => { const c = vw.querySelector('[data-u3cp="close"]'); if (c) c.focus({ preventScroll: true }); }, 50); // keyboard / VoiceOver: focus moves into the viewer
    }
    function close(fromRect) {
      if (!S.open) return;
      S.open = false;
      const x = cur(); const t = tileOf(x);
      const bg = vw.querySelector('.bg');
      const start = fromRect || rectIn(curIm() || stage);
      vw.classList.remove('shown');
      const end = () => { vw.classList.remove('on'); stage.style.opacity = '1'; resetZoom(false); stage.style.transform = ''; if (t) { t.classList.remove('gone'); if (S.kb) t.focus({ preventScroll: true }); } };
      bg.getAnimations().forEach((a) => a.cancel());
      const bgFrom = parseFloat(bg.style.opacity || '1');
      if (reduced() || !t || !visibleIn(t)) {
        bg.animate([{ opacity: bgFrom }, { opacity: 0 }], { duration: 220, fill: 'forwards' });
        stage.animate([{ opacity: 1, transform: stage.style.transform || 'none' }, { opacity: 0, transform: reduced() ? (stage.style.transform || 'none') : 'scale(.5)' }], { duration: 250, easing: EASE });
        setTimeout(end, 240); return;
      }
      stage.style.opacity = '0'; t.classList.add('gone');
      bg.animate([{ opacity: bgFrom }, { opacity: 0 }], { duration: 320, fill: 'forwards' });
      ghost(x.src, start, rectIn(t), 380, end);
    }
    const visibleIn = (t) => { const r = t.getBoundingClientRect(); const b = root.getBoundingClientRect(); return r.bottom > b.top + 100 && r.top < b.bottom - 40; };
    function resetZoom(anim) {
      zoom = { s: 1, x: 0, y: 0 };
      const im = curIm(); if (!im) return;
      im.style.transition = anim && !reduced() ? `transform .3s ${EASE}` : 'none';
      im.style.transform = '';
    }
    function applyZoom(anim) {
      const im = curIm(); if (!im) return;
      const w = stage.clientWidth; const h = stage.clientHeight;
      zoom.x = Math.min(0, Math.max(w - w * zoom.s, zoom.x)); zoom.y = Math.min(0, Math.max(h - h * zoom.s, zoom.y));
      im.style.transition = anim && !reduced() ? `transform .3s ${EASE}` : 'none';
      im.style.transform = zoom.s === 1 ? '' : `translate(${zoom.x}px,${zoom.y}px) scale(${zoom.s})`;
    }

    /* gestures on the picture: swipe sideways, pinch, double tap, pull down to close */
    const pts = new Map(); let g = null; let lastTap = 0;
    const local = (e) => { const r = stage.getBoundingClientRect(); const z = r.width / stage.clientWidth || 1; return { x: (e.clientX - r.left) / z, y: (e.clientY - r.top) / z }; };
    stage.addEventListener('pointerdown', (e) => {
      stage.setPointerCapture && stage.setPointerCapture(e.pointerId);
      pts.set(e.pointerId, local(e));
      if (pts.size === 2) {
        const [a, b] = [...pts.values()];
        g = { kind: 'pinch', d0: Math.hypot(a.x - b.x, a.y - b.y) || 1, s0: zoom.s, x0: zoom.x, y0: zoom.y, cx: (a.x + b.x) / 2, cy: (a.y + b.y) / 2 };
      } else if (pts.size === 1) {
        const p = local(e); g = { kind: null, x: p.x, y: p.y, t: e.timeStamp, zx: zoom.x, zy: zoom.y, moved: false };
      }
    });
    stage.addEventListener('pointermove', (e) => {
      if (!pts.has(e.pointerId) || !g) return;
      pts.set(e.pointerId, local(e));
      if (g.kind === 'pinch' && pts.size >= 2) {
        const [a, b] = [...pts.values()];
        const s = Math.max(0.8, Math.min(4, g.s0 * (Math.hypot(a.x - b.x, a.y - b.y) / g.d0)));
        // keep the point between the fingers still
        zoom.x = g.cx - (g.cx - g.x0) * (s / g.s0); zoom.y = g.cy - (g.cy - g.y0) * (s / g.s0); zoom.s = s;
        const im = curIm(); if (im) { im.style.transition = 'none'; im.style.transform = `translate(${zoom.x}px,${zoom.y}px) scale(${s})`; }
        return;
      }
      if (pts.size !== 1) return;
      const p = local(e); const dx = p.x - g.x; const dy = p.y - g.y;
      if (!g.kind && Math.hypot(dx, dy) > 8) { g.moved = true; g.kind = zoom.s > 1 ? 'pan' : Math.abs(dx) > Math.abs(dy) ? 'swipe' : dy > 0 ? 'pull' : 'none'; }
      if (g.kind === 'pan') { zoom.x = g.zx + dx; zoom.y = g.zy + dy; applyZoom(false); }
      else if (g.kind === 'swipe') {
        const n = items().length; const edge = (S.i === 0 && dx > 0) || (S.i === n - 1 && dx < 0) ? 0.35 : 1;
        track.style.transition = 'none'; track.style.transform = `translateX(${-S.i * W + dx * edge}px)`;
      } else if (g.kind === 'pull') {
        const y = Math.max(0, dy); const sc = Math.max(0.6, 1 - y / 900);
        stage.style.transform = `translate(${dx * 0.6}px,${y}px) scale(${sc})`;
        const o = String(Math.max(0, 1 - y / 360)); const bg = vw.querySelector('.bg'); bg.getAnimations().forEach((a) => a.cancel()); bg.style.opacity = o;
        vw.querySelectorAll('.ui').forEach((u) => { u.style.opacity = y > 12 ? '0' : ''; });
      }
    });
    const end = (e) => {
      if (!pts.has(e.pointerId)) return;
      pts.delete(e.pointerId);
      if (!g) return;
      if (g.kind === 'pinch') {
        if (pts.size === 0) { if (zoom.s < 1.05) resetZoom(true); else applyZoom(true); g = null; }
        return;
      }
      if (pts.size) return;
      const p = local(e); const dx = p.x - g.x; const dy = p.y - g.y; const dt = Math.max(1, e.timeStamp - g.t);
      if (g.kind === 'swipe') { const v = dx / dt; go(dx < -W * 0.2 || v < -0.45 ? S.i + 1 : dx > W * 0.2 || v > 0.45 ? S.i - 1 : S.i); }
      else if (g.kind === 'pull') {
        vw.querySelectorAll('.ui').forEach((u) => { u.style.opacity = ''; });
        if (dy > 110 || dy / dt > 0.6) { const r = rectIn(stage); const bg = vw.querySelector('.bg'); close(r); bg.style.opacity = ''; }
        else { stage.animate([{ transform: stage.style.transform }, { transform: 'none' }], { duration: reduced() ? 1 : 300, easing: EASE }); stage.style.transform = ''; const bg = vw.querySelector('.bg'); bg.style.opacity = ''; bg.animate([{ opacity: 1 }, { opacity: 1 }], { duration: 1, fill: 'forwards' }); }
      } else if (!g.moved) {
        // double tap toggles 2.5× at the tapped point
        if (e.timeStamp - lastTap < 300) {
          lastTap = 0;
          if (zoom.s > 1) resetZoom(true); else { const s = 2.5; zoom = { s, x: p.x - p.x * s, y: p.y - p.y * s }; applyZoom(true); }
        } else lastTap = e.timeStamp;
      }
      g = null;
    };
    stage.addEventListener('pointerup', end); stage.addEventListener('pointercancel', end);
    stage.addEventListener('dblclick', (e) => e.preventDefault());
    vw.addEventListener('keydown', (e) => {
      if (e.key === 'Escape') { e.preventDefault(); close(); } else if (e.key === 'ArrowRight') go(S.i + 1); else if (e.key === 'ArrowLeft') go(S.i - 1);
    });
    window.addEventListener('resize', () => { if (S.open) place(false); });

    /* save to Photos: add-only permission on first tap, saving → saved tick, denied → 去设置打开 */
    function saveIcon() {
      const box = vw.querySelector('[data-u3-save]'); const btn = box && box.parentElement; const x = cur(); if (!box || !x) return;
      const st = S.M.saving === x.id ? 'saving' : S.M.saved[x.id] ? 'saved' : '';
      box.className = 'ico' + (st === 'saved' ? ' ok' : '');
      box.innerHTML = st === 'saving' ? '<span class="u3-spin" role="progressbar" aria-label="正在存"></span>' : ic(st === 'saved' ? 'check' : 'save', 24);
      btn.setAttribute('aria-label', st === 'saved' ? '已存到相册' : st === 'saving' ? '正在存到相册' : '存到相册');
    }
    S.doSave = (hold) => {
      const x = cur(); if (!x || S.M.saved[x.id] || S.M.saving) return;
      S.M.saving = x.id; saveIcon();
      if (hold) return; // review state "saving" stays on the spinner
      setTimeout(() => { if (S.M.saving !== x.id) return; S.M.saving = null; S.M.saved[x.id] = true; haptic('success'); saveIcon(); }, 900);
    };
    S.denied = () => P.openDialog({ title: '不能存到相册', msg: '请在设置里允许城印添加照片。', ok: '去设置打开', then: { toast: '已打开设置' }, cancel: '取消' });
    S.askSave = () => {
      if (S.M.perm === 'granted') return S.doSave();
      if (S.M.perm === 'denied') return S.denied();
      P.openDialog({ title: '“城印”想添加到你的照片', msg: '用来把聊天里的照片存到相册。', ok: '允许', then: { chanact: 'u3cpPerm', chanarg: 'granted' }, cancel: '不允许', alt: null });
      // the system sheet's "不允许" is the dialog's cancel button: remember it as denied
      setTimeout(() => { const d = document.querySelector('.dialog [data-close]'); if (d) d.addEventListener('click', () => { S.M.perm = 'denied'; }, { once: true }); }, 0);
    };

    /* 撤回 (own picture, behind the recall switch in native): drop it from the grid and the viewer */
    S.recall = () => {
      const x = cur(); if (!x) return;
      M.all = M.all.filter((y) => y.id !== x.id);
      M.days.forEach((d) => { d.items = d.items.filter((y) => y.id !== x.id); });
      M.days = M.days.filter((d) => d.items.length);
      if (M.total != null) M.total -= 1;
      const n = root.querySelector('h1.u3-pd small'); if (n && M.total != null) n.textContent = M.total;
      close();
      setTimeout(() => { const g = root.querySelector('[data-u3-grid]'); if (g) g.innerHTML = gridHtml(M); if (!M.all.length) P.nav.setState('empty'); }, 420);
    };

    root.addEventListener('click', (e) => {
      const el = e.target.closest('[data-u3cp]'); if (!el || !root.contains(el)) return;
      const k = el.dataset.u3cp;
      if (k === 'open') { const list = items(); const i = list.findIndex((x) => x.id === el.dataset.pid); if (i >= 0) open(i, true, e.detail === 0); }
      else if (k === 'close') close();
      else if (k === 'jump') go(+el.dataset.k);
      else if (k === 'retry') { el.innerHTML = '<span class="u3-spin" style="border-top-color:#000;border-color:rgba(0,0,0,.2);border-top-color:#000"></span>'; el.disabled = true; setTimeout(() => P.nav.setState('normal'), 700); }
      else if (k === 'save') S.askSave();
      else if (k === 'send') {
        if (ctx.state === 'offline') { P.toast('没有网络连接'); return; }
        const x = cur(); P.nav.push('send-to-chat', { photo: x.src, from: M.chatId, kind: 'photo' });
      } else if (k === 'chat') { const x = cur(); P.nav.push('channel-chat', { id: M.chatId, msg: x.msg }); }
      else if (k === 'more') {
        const x = cur(); const its = [];
        if (x.sender === ME) its.push({ t: '撤回', destructive: true, chanact: 'u3cpRecall' });
        its.push({ t: '举报', destructive: true, push: 'report' });
        P.openActionSheet({ items: its });
      }
    });

    /* states that open straight into the viewer */
    const s = ctx.state;
    const msg = ctx.params && ctx.params.msg;
    const startAt = msg ? Math.max(0, items().findIndex((x) => x.msg === msg)) : 0;
    // bind runs before the screen is in the document: wait until it has a size
    const whenLaid = (fn, n) => (root.isConnected && root.clientWidth ? fn() : (n || 0) < 60 && requestAnimationFrame(() => whenLaid(fn, (n || 0) + 1)));
    if (['viewer', 'saving', 'saved', 'save-denied'].includes(s) || (msg && items().length)) whenLaid(() => {
      open(startAt, false);
      if (s === 'saving') { S.M.perm = 'granted'; S.doSave(true); }
      if (s === 'saved') { S.M.perm = 'granted'; S.M.saved[cur().id] = true; saveIcon(); }
      if (s === 'save-denied') { S.M.perm = 'denied'; setTimeout(() => root.isConnected && S.denied(), 350); }
    });
  }

  /* dialog / action-sheet buttons live outside the screen */
  const top = () => { const s = [...document.querySelectorAll(`#stack ${SC}:not(.leave)`)]; return s.length ? s[s.length - 1].__u3cp : null; };
  if (CH && CH.acts) {
    CH.acts.u3cpPerm = (v) => { const S = top(); if (!S) return; S.M.perm = v === 'granted' ? 'granted' : 'denied'; if (S.M.perm === 'granted') setTimeout(() => S.doSave(), 250); };
    CH.acts.u3cpRecall = () => {
      P.openDialog({ title: '撤回这张照片？', msg: '群里的人都看不到它了。', ok: '撤回', danger: true, then: { chanact: 'u3cpRecallOk' } });
    };
    CH.acts.u3cpRecallOk = () => { const S = top(); if (S && S.recall) S.recall(); P.toast('已撤回'); };
  }

  /* ---------------- page ---------------- */
  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, { one: P.stateNames.one || '只有一张', viewer: P.stateNames.viewer || '看大图', saving: P.stateNames.saving || '正在存', saved: P.stateNames.saved || '已存到相册', 'save-denied': P.stateNames['save-denied'] || '没有相册权限', local: P.stateNames.local || '无总数（本机消息）' });
  P.page({
    id: ID, title: '照片', area: '频道', route: null, large: false, nav: false, tabbar: false,
    states: ['normal', 'one', 'viewer', 'saving', 'saved', 'save-denied', 'empty', 'loading', 'error', 'offline', 'local'],
    render, bind,
  });
  P.parents[ID] = 'channel-info';

  Object.assign(window.__EN || {}, {
    '照片': 'Photos', '还没有照片': 'No photos yet', '照片没加载出来': "Photos didn't load", '重试': 'Try again', '没有网络连接': 'No internet connection',
    '存到相册': 'Save to Photos', '已存到相册': 'Saved to Photos', '正在存到相册': 'Saving to Photos', '发给朋友': 'Send to a friend', '在聊天里看': 'Show in chat',
    '“城印”想添加到你的照片': '“Chein” would like to add to your Photos', '用来把聊天里的照片存到相册。': 'To save photos from your chats.', '允许': 'Allow', '不允许': "Don't Allow",
    '不能存到相册': "Can't save to Photos", '请在设置里允许城印添加照片。': 'Allow Chein to add photos in Settings.', '去设置打开': 'Open Settings', '已打开设置': 'Settings opened',
    '撤回这张照片？': 'Unsend this photo?', '群里的人都看不到它了。': 'No one in the chat will see it.', '撤回': 'Unsend', '已撤回': 'Unsent', '举报': 'Report',
    '周日': 'Sun', '周一': 'Mon', '周二': 'Tue', '周三': 'Wed', '周四': 'Thu', '周五': 'Fri', '周六': 'Sat', '发的照片': "'s photo", '关闭': 'Close', '更多': 'More', '返回': 'Back',
    '只有一张': 'One photo', '看大图': 'Viewer', '正在存': 'Saving', '没有相册权限': 'Save denied', '无总数（本机消息）': 'No total (loaded messages)',
  });
})(window.Proto);
