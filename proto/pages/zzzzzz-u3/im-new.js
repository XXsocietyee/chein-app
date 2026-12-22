/* u3 · 新消息 (im-new), 12-22 redesign. A large sheet over 消息: ✕ leading, title, search field (not focused on open),
   常聊 rail (≤ 8, by last chat), then members by club / team. Typing: 朋友 and club members first, then 其他人 with 发请求.
   发请求 opens a one-text composer in the same sheet (≤ 200 characters, no pictures or links); after sending, the chat
   opens in the waiting state of im-requests. Strangers are capability-gated (state no-requests = gate off).
   Replaces the zz-social.js im-new (same id, area, parent and incoming links). */
(function (P) {
  'use strict';
  if (!P || !P.pages) return;
  const esc = P.esc;
  const ID = 'im-new';
  const S = `.screen[data-page="${ID}"]`;
  const IMG = { m1: 'assets/member/memoji-1.webp', m2: 'assets/member/memoji-2.webp', m3: 'assets/member/memoji-3.webp', m4: 'assets/member/avatar-default.webp' };
  const ICON = {
    x: '<path d="M6 6l12 12M18 6L6 18"/>',
    back: '<path d="M15 5l-7 7 7 7"/>',
    search: '<circle cx="11" cy="11" r="6.5"/><path d="M16 16l4.5 4.5"/>',
    qr: '<rect x="4" y="4" width="6" height="6" rx="1"/><rect x="14" y="4" width="6" height="6" rx="1"/><rect x="4" y="14" width="6" height="6" rx="1"/><path d="M14 14h2.5v2.5M20 14v.01M14 20h.01M17.5 20H20v-2.5"/>',
    check: '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
    people: '<circle cx="9" cy="8.5" r="3.2"/><path d="M3 19c.6-3.5 3-5.2 6-5.2s5.4 1.7 6 5.2"/><path d="M15.5 5.7a3 3 0 0 1 0 5.6M17.5 14.2c2 .6 3.1 2.2 3.5 4.8"/>',
    warn: '<path d="M12 4l9 16H3z"/><path d="M12 10v4.5M12 17.2v.3"/>',
  };
  const ic = (k, s) => `<svg class="u3-i" width="${s}" height="${s}" viewBox="0 0 24 24" aria-hidden="true">${ICON[k]}</svg>`;

  /* ---- sample people (prototype only; the app reads conversations + club members) ---- */
  const OFTEN = [
    { id: 'you', n: '阿柚', img: IMG.m2, sub: '昨天聊过' },
    { id: 'lin', n: '林野', img: IMG.m1, sub: '昨天聊过' },
    { id: 'host', n: '老周', img: IMG.m3, sub: '周三聊过' },
    { id: 'bei', n: '小北', l: '北', sub: '周一聊过' },
    { id: 'xia', n: '林夏', l: '夏', sub: '12月8日聊过' },
  ];
  const GROUPS = [
    { t: '外滩夜行俱乐部', people: [{ id: 'chen', n: '陈默', l: '陈', sub: '昨天聊过' }, { id: 'xu', n: '许言', l: '许', sub: '11月加入' }, { id: 'fang', n: '方圆', l: '方', img: IMG.m4, sub: '上周加入' }] },
    { t: '周末小队', people: [{ id: 'mo', n: '墨墨', l: '墨', sub: '周五聊过' }, { id: 'qiao', n: '乔一', l: '乔', sub: '10月加入' }] },
  ];
  const STRANGERS = [{ id: 'xi', n: '林夕', l: '夕', city: '上海' }, { id: 'yifan', n: '林一凡', l: '一', city: '杭州' }, { id: 'chenyu', n: '陈雨', l: '雨', city: '苏州' }];
  const STATE_Q = { searching: '阿', 'no-result': '小王', stranger: '林', 'no-requests': '林' };
  const MAX = 200;
  const LINK = /(https?:\/\/|www\.|[a-z0-9-]+\.(com|cn|net|org|io|me|top|xyz)\b)/i;

  const letter = (p) => p.l || p.n.slice(0, 1);
  const avatar = (p, s) => p.img ? `<img class="u3-av" src="${p.img}" alt="" style="width:${s}px;height:${s}px">` : `<span class="u3-av u3-ini" aria-hidden="true" style="width:${s}px;height:${s}px;font-size:${Math.round(s * 0.39)}px">${esc(letter(p))}</span>`;

  const row = (p, i) => `<button class="u3-row" data-u3n-pick="${esc(p.id)}" data-u3n-name="${esc(p.n)}" style="--i:${i}" aria-label="给${esc(p.n)}发消息，${esc(p.sub)}">${avatar(p, 44)}<span class="tx"><b>${esc(p.n)}</b><p><span>${esc(p.sub)}</span></p></span></button>`;
  const strangerRow = (p, i) => `<div class="u3-nt" style="--i:${i}">${avatar(p, 44)}<div class="tx"><b>${esc(p.n)}</b><small>${esc(p.city)}</small></div><button class="u3-act g" data-u3n-req="${esc(p.id)}" aria-label="给${esc(p.n)}发请求">发请求</button></div>`;
  const head = (t) => `<div class="u3-day" role="heading" aria-level="2">${esc(t)}</div>`;

  function results(q, gate) {
    const has = (p) => p.n.includes(q);
    const friends = OFTEN.filter(has);
    const clubs = GROUPS.map((g) => ({ t: g.t, people: g.people.filter(has) })).filter((g) => g.people.length);
    const others = gate ? STRANGERS.filter(has) : [];
    if (!friends.length && !clubs.length && !others.length) return `<div class="u3-none" role="status">没有找到「${esc(q)}」</div>`;
    let i = 0;
    return (friends.length ? head('朋友') + friends.map((p) => row(p, i++)).join('') : '')
      + clubs.map((g) => head(g.t) + g.people.map((p) => row(p, i++)).join('')).join('')
      + (others.length ? head('其他人') + others.map((p) => strangerRow(p, i++)).join('') : '');
  }
  const browse = () => `<div class="u3-often" role="list" aria-label="常聊">${OFTEN.slice(0, 8).map((p) => `<button role="listitem" data-u3n-pick="${esc(p.id)}" data-u3n-name="${esc(p.n)}" aria-label="给${esc(p.n)}发消息">${avatar(p, 64)}<span>${esc(p.n)}</span></button>`).join('')}</div>`
    + GROUPS.map((g) => head(g.t) + g.people.map((p) => row(p, 0)).join('')).join('');
  const skeleton = () => `<div class="u3-often u3-sk" aria-hidden="true">${'<div><i class="u3-av" style="width:64px;height:64px"></i><em style="width:34px"></em></div>'.repeat(5)}</div>`
    + `<div class="u3-sk" aria-hidden="true"><em class="h" style="width:96px"></em>${'<div class="r"><i class="u3-av" style="width:44px;height:44px"></i><span><em style="width:72px"></em><em style="width:120px"></em></span></div>'.repeat(5)}</div>`;

  function listBody(state) {
    if (state === 'loading') return skeleton() + '<span class="u3-sr" role="status">正在加载</span>';
    if (state === 'error') return `<div class="u3-state" role="alert">${ic('warn', 30)}<b>联系人没能加载</b><button class="u3-act" data-u3n-retry>重试</button></div>`;
    if (state === 'empty') return `<div class="u3-state">${ic('people', 30)}<b>还没有朋友</b><button class="u3-act" data-u3n-clubs>找俱乐部</button></div>`;
    const q = STATE_Q[state];
    return q ? results(q, state !== 'no-requests') : browse();
  }
  const searchField = (q, off) => `<label class="u3-in">${ic('search', 18)}<input type="search" data-u3n-q value="${esc(q || '')}" placeholder="搜索朋友或俱乐部成员" aria-label="搜索朋友或俱乐部成员" enterkeyhint="search" autocomplete="off"${off ? ' disabled' : ''}><button class="u3-scan" data-u3n-scan aria-label="扫码添加"${q ? ' hidden' : ''}>${ic('qr', 18)}</button><button class="u3-clr" data-u3n-clear aria-label="清除搜索"${q ? '' : ' hidden'}>${ic('x', 12)}</button></label>`;

  function composeBody(state, who) {
    const p = STRANGERS.find((x) => x.id === who) || STRANGERS[0];
    const text = state === 'compose-request' ? '' : '你好，我也常走武康路那条线，想约你周末一起';
    const busy = state === 'sending'; const sent = state === 'sent';
    return `<div class="u3-cp-who">${avatar(p, 64)}<b>${esc(p.n)}</b><small>${esc(p.city)}</small></div>
      <label class="u3-cp-box"><textarea data-u3n-text maxlength="${MAX}" rows="4" placeholder="说点什么" aria-label="给${esc(p.n)}的请求"${busy || sent ? ' readonly' : ''}>${esc(text)}</textarea>
      <span class="u3-cp-meta"><em data-u3n-warn hidden>不能带链接</em><i data-u3n-count>${text.length}/${MAX}</i></span></label>
      <button class="u3-send${busy ? ' busy' : ''}${sent ? ' done' : ''}" data-u3n-send data-u3n-who="${esc(p.id)}"${text ? '' : ' disabled'} aria-live="polite">${sent ? ic('check', 18) + '已发送' : busy ? '<i class="u3-spin" aria-hidden="true"></i><span class="u3-sr">正在发送</span>' : '发送请求'}</button>`;
  }

  const COMPOSE = ['compose-request', 'sending', 'sent'];
  function sheetHtml(state, params) {
    const comp = COMPOSE.includes(state);
    const who = (params && params.who) || 'xi';
    const p = STRANGERS.find((x) => x.id === who) || STRANGERS[0];
    const lead = comp
      ? `<button class="u3-c" data-u3n-back aria-label="返回">${ic('back', 18)}</button>`
      : `<button class="u3-c" data-back aria-label="关闭">${ic('x', 18)}</button>`;
    return `<div class="u3-dim" data-back aria-hidden="true"></div>
      <div class="u3-sheet" role="dialog" aria-modal="true" aria-label="${comp ? '给' + esc(p.n) + '发请求' : '新消息'}" data-u3n-sheet>
        <div class="u3-gb" aria-hidden="true"></div>
        <div class="u3-sh">${lead}<b>${comp ? '发请求' : '新消息'}</b><span></span></div>
        ${comp ? composeBody(state, who) : searchField(STATE_Q[state], state === 'loading') + `<div class="u3-list" data-u3n-list aria-live="polite">${listBody(state)}</div>`}
      </div>`;
  }

  const reduce = () => { const ph = document.getElementById('phone'); return (ph && ph.classList.contains('reduce-motion')) || (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches); };

  function stagger(list) { // result rows fade in, 20 ms apart, at most six
    [...list.querySelectorAll('.u3-row,.u3-nt')].forEach((r, i) => { if (i < 6) { r.style.animationDelay = (i * 20) + 'ms'; r.classList.add('u3-in-fade'); } });
  }

  function openChat(id, name) {
    if (P.haptic) P.haptic('light');
    P.nav.pop();
    setTimeout(() => P.nav.push('im-chat', { id, name }), reduce() ? 0 : 340);
  }

  function bind(root, ctx) {
    const scr = root.closest('.screen') || root;
    const state = ctx.state; const params = ctx.params || {};
    const sheet = scr.querySelector('[data-u3n-sheet]');
    const q = scr.querySelector('[data-u3n-q]'); const list = scr.querySelector('[data-u3n-list]');
    const gate = state !== 'no-requests';
    if (q && list) {
      const scan = scr.querySelector('[data-u3n-scan]'); const clr = scr.querySelector('[data-u3n-clear]');
      const upd = () => {
        const v = q.value.trim();
        list.innerHTML = v ? results(v, gate) : browse();
        scan.hidden = !!v; clr.hidden = !v;
        if (v && !reduce()) stagger(list);
      };
      if (STATE_Q[state]) stagger(list);
      if (!['loading', 'error', 'empty'].includes(state)) q.addEventListener('input', upd);
      clr.addEventListener('click', (e) => { e.preventDefault(); q.value = ''; upd(); q.focus(); if (P.haptic) P.haptic('light'); });
      scan.addEventListener('click', (e) => { e.preventDefault(); P.nav.push('scan-entry'); });
    }
    sheet.addEventListener('click', (e) => {
      const pick = e.target.closest('[data-u3n-pick]');
      if (pick) { openChat(pick.dataset.u3nPick, pick.dataset.u3nName); return; }
      const req = e.target.closest('[data-u3n-req]');
      if (req) { if (P.haptic) P.haptic('light'); const top = P.nav.stack().slice(-1)[0]; if (top) top.params.who = req.dataset.u3nReq; P.nav.setState('compose-request'); return; }
      if (e.target.closest('[data-u3n-back]')) { P.nav.setState('stranger'); return; }
      if (e.target.closest('[data-u3n-retry]')) { P.nav.setState('normal'); return; }
      if (e.target.closest('[data-u3n-clubs]')) { P.nav.switchTab('clubs'); return; }
    });
    // compose: one text, ≤ 200 characters, no links (pictures cannot be attached at all)
    const ta = scr.querySelector('[data-u3n-text]');
    if (ta) {
      const send = scr.querySelector('[data-u3n-send]'); const cnt = scr.querySelector('[data-u3n-count]'); const warn = scr.querySelector('[data-u3n-warn]');
      const check = () => { const v = ta.value; const bad = LINK.test(v); cnt.textContent = v.length + '/' + MAX; warn.hidden = !bad; send.disabled = !v.trim() || bad; };
      ta.addEventListener('input', check);
      ta.addEventListener('paste', (e) => { if (e.clipboardData && [...e.clipboardData.items].some((it) => it.kind === 'file')) { e.preventDefault(); P.toast('只能发文字'); } });
      if (state === 'compose-request') setTimeout(() => { try { ta.focus({ preventScroll: true }); } catch (_) { /* old browsers */ } }, reduce() ? 0 : 380);
      send.addEventListener('click', () => {
        if (send.disabled || state !== 'compose-request') return;
        const who = send.dataset.u3nWho; const p = STRANGERS.find((x) => x.id === who) || STRANGERS[0]; const text = ta.value.trim();
        send.classList.add('busy'); send.innerHTML = '<i class="u3-spin" aria-hidden="true"></i><span class="u3-sr">正在发送</span>'; ta.readOnly = true;
        setTimeout(() => {
          send.classList.remove('busy'); send.classList.add('done'); send.innerHTML = ic('check', 18) + '已发送';
          if (P.haptic) P.haptic('success');
          setTimeout(() => { P.nav.pop(); setTimeout(() => P.nav.push('im-requests', { name: p.n, l: p.l, city: p.city, text, time: '21:10' }, 'waiting'), reduce() ? 0 : 360); }, 520);
        }, 800);
      });
    }
  }

  const def = {
    id: ID, title: '新消息', area: (P.pages[ID] && P.pages[ID].area) || '频道与消息', route: null,
    states: ['normal', 'searching', 'no-result', 'stranger', 'compose-request', 'sending', 'sent', 'empty', 'loading', 'error', 'no-requests'],
    nav: false, large: false, sheets: {},
    render: ({ state, params }) => sheetHtml(state, params),
    bind,
  };
  if (P.pages[ID]) Object.assign(P.pages[ID], def); else P.page(def);

  P.stateNames = P.stateNames || {};
  Object.entries({ searching: '搜索中', 'no-result': '无结果', stranger: '搜到陌生人', 'compose-request': '写请求', sending: '发送中', sent: '已发送', 'no-requests': '请求功能关闭' })
    .forEach(([k, v]) => { if (!P.stateNames[k]) P.stateNames[k] = v; });
  const EN = window.__EN = window.__EN || {};
  Object.entries({ 新消息: 'New message', 搜索朋友或俱乐部成员: 'Search friends or club members', 朋友: 'Friends', 其他人: 'Others', 发请求: 'Send request', 发送请求: 'Send request', 说点什么: 'Say something', 不能带链接: 'No links', 已发送: 'Sent', 联系人没能加载: "Couldn't load contacts", 重试: 'Retry', 还没有朋友: 'No friends yet', 找俱乐部: 'Find a club', 外滩夜行俱乐部: 'Bund Night Walk Club', 周末小队: 'Weekend squad', 昨天聊过: 'Chatted yesterday', '11月加入': 'Joined in Nov', 上周加入: 'Joined last week', 周五聊过: 'Chatted Friday', '10月加入': 'Joined in Oct', '12月8日聊过': 'Chatted Dec 8', 只能发文字: 'Text only' })
    .forEach(([k, v]) => { if (!EN[k]) EN[k] = v; });

  const css = `
#stack > ${S}{background:transparent!important;overflow:hidden}
${S} > .amb{display:none}
${S}.enter,${S}.leave{transform:none}
${S} .u3-i{stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
${S} .u3-dim{position:absolute;inset:0;background:rgba(0,0,0,.42);transition:opacity .35s ease}
${S} .u3-sheet{position:absolute;left:0;right:0;bottom:0;top:62px;background:#1c1c1e;border-radius:38px 38px 0 0;z-index:5;overflow-y:auto;overflow-x:hidden;scrollbar-width:none;color:#fff;transition:transform .5s cubic-bezier(.2,.9,.25,1),opacity .3s;padding-bottom:40px}
${S} .u3-sheet::-webkit-scrollbar{display:none}
${S}.enter .u3-sheet,${S}.leave .u3-sheet{transform:translateY(102%)}
${S}.enter .u3-dim,${S}.leave .u3-dim{opacity:0}
.reduce-motion ${S} .u3-sheet{transition:opacity .25s}
.reduce-motion ${S}.enter .u3-sheet,.reduce-motion ${S}.leave .u3-sheet{transform:none;opacity:0}
@media (prefers-reduced-motion:reduce){${S} .u3-sheet{transition:opacity .25s}${S}.enter .u3-sheet,${S}.leave .u3-sheet{transform:none;opacity:0}}
#stack:has(> ${S}:last-child:not(.leave)) > .screen.under{transform:scale(.94) translateY(8px);filter:brightness(.55);border-radius:38px;overflow:hidden}
${S} .u3-gb{width:36px;height:5px;border-radius:3px;background:#5a5a5e;margin:6px auto 0}
${S} .u3-sh{display:grid;grid-template-columns:44px 1fr 44px;align-items:center;padding:8px 14px 0;position:sticky;top:0;z-index:3;background:#1c1c1e}
${S} .u3-sh b{text-align:center;font-size:17px;font-weight:600}
${S} .u3-c{all:unset;box-sizing:border-box;cursor:pointer;width:44px;height:44px;border-radius:50%;display:flex;align-items:center;justify-content:center;color:#fff;position:relative}
${S} .u3-c::before{content:"";position:absolute;inset:4px;border-radius:50%;background:rgba(58,58,60,.72);box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14);z-index:-1}
${S} .u3-c:active{transform:scale(.94)}
${S} .u3-in{margin:14px 16px 0;height:44px;border-radius:22px;background:#2c2c2e;display:flex;align-items:center;gap:8px;padding:0 4px 0 14px;color:#8e8e93;font-size:16px}
${S} .u3-in input{all:unset;flex:1;min-width:0;color:#fff;font-size:16px;caret-color:#fff;height:44px}
${S} .u3-in input::placeholder{color:#8e8e93}
${S} .u3-in input::-webkit-search-cancel-button{display:none}
${S} .u3-scan,${S} .u3-clr{all:unset;cursor:pointer;width:40px;height:40px;display:flex;align-items:center;justify-content:center;color:#8e8e93;flex:0 0 auto}
${S} .u3-clr .u3-i{width:20px;height:20px;padding:4px;border-radius:50%;background:#636366;color:#1c1c1e;stroke-width:3;box-sizing:border-box}
${S} [hidden]{display:none!important}
${S} .ent-link{text-decoration:none;color:inherit}
${S} .u3-av{border-radius:50%;object-fit:cover;flex:0 0 auto;display:block}
${S} .u3-ini{background:#3a3a3c;color:#fff;font-weight:600;display:flex;align-items:center;justify-content:center}
${S} .u3-often{display:flex;gap:16px;overflow-x:auto;padding:18px 18px 6px;scrollbar-width:none}
${S} .u3-often::-webkit-scrollbar{display:none}
${S} .u3-often button{all:unset;cursor:pointer;display:flex;flex-direction:column;align-items:center;gap:7px;font-size:12.5px;flex:0 0 auto;color:#fff;min-width:64px}
${S} .u3-often button:active .u3-av{transform:scale(.95)}
${S} .u3-day{color:#8e8e93;font-size:13.5px;font-weight:600;padding:20px 18px 4px}
${S} .u3-row{all:unset;box-sizing:border-box;cursor:pointer;width:100%;display:flex;gap:12px;align-items:center;padding:11px 18px;position:relative}
${S} .u3-row:active{background:rgba(255,255,255,.05)}
${S} .u3-row .tx{flex:1;min-width:0}
${S} .u3-row:after{content:"";position:absolute;left:74px;right:18px;bottom:0;height:.5px;background:#38383a}
${S} .u3-row:last-child:after,${S} .u3-row:has(+ .u3-day):after,${S} .u3-row:has(+ .u3-nt):after{display:none}
${S} .u3-row b{font-size:16px;font-weight:600;display:block}
${S} .u3-row p{color:#8e8e93;font-size:14px;margin:1px 0 0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
${S} .u3-nt{display:flex;gap:12px;padding:11px 18px;align-items:center;line-height:1.35}
${S} .u3-nt .tx{flex:1;min-width:0}${S} .u3-nt b{font-size:16px;font-weight:600}${S} .u3-nt small{color:#8e8e93;font-size:12.5px;display:block;margin-top:1px}
${S} .u3-act{all:unset;box-sizing:border-box;cursor:pointer;height:32px;border-radius:16px;padding:0 14px;font-size:13.5px;font-weight:600;background:#fff;color:#000;display:flex;align-items:center;flex:0 0 auto;position:relative}
${S} .u3-act::after{content:"";position:absolute;inset:-6px -2px}
${S} .u3-act.g{background:#3a3a3c;color:#fff}
${S} .u3-act:active{transform:scale(.96)}
${S} .u3-none{color:#8e8e93;font-size:15px;text-align:center;padding:56px 24px}
${S} .u3-state{display:flex;flex-direction:column;align-items:center;gap:12px;padding:72px 24px 0;color:#8e8e93;text-align:center}
${S} .u3-state b{color:#fff;font-size:17px;font-weight:600}
${S} .u3-state .u3-act{margin-top:4px;height:40px;border-radius:20px;padding:0 20px;font-size:15px}
${S} .u3-sk i,${S} .u3-sk em{background:#2c2c2e;display:block}
${S} .u3-sk em{height:10px;border-radius:5px;margin-top:6px}
${S} .u3-often.u3-sk div{display:flex;flex-direction:column;align-items:center;gap:1px}
${S} .u3-sk em.h{margin:26px 18px 6px;height:11px}
${S} .u3-sk .r{display:flex;gap:12px;align-items:center;padding:9px 18px}
${S} .u3-sk .r span{flex:1}
${S} .u3-in-fade{animation:u3nIn .28s ease both}
@keyframes u3nIn{from{opacity:0}to{opacity:1}}
${S} .u3-sr{position:absolute;width:1px;height:1px;overflow:hidden;clip:rect(0 0 0 0)}
${S} .u3-cp-who{display:flex;flex-direction:column;align-items:center;padding:22px 0 0}
${S} .u3-cp-who b{font-size:20px;font-weight:700;margin-top:12px}
${S} .u3-cp-who small{color:#8e8e93;font-size:14px}
${S} .u3-cp-box{display:block;margin:22px 16px 0;background:#2c2c2e;border-radius:20px;padding:12px 16px 10px}
${S} .u3-cp-box textarea{all:unset;display:block;width:100%;box-sizing:border-box;min-height:96px;color:#fff;font-size:16px;line-height:1.45;white-space:pre-wrap;word-break:break-word;caret-color:#fff}
${S} .u3-cp-box textarea::placeholder{color:#8e8e93}
${S} .u3-cp-meta{display:flex;justify-content:space-between;align-items:center;font-size:12.5px;color:#8e8e93;margin-top:6px}
${S} .u3-cp-meta em{font-style:normal;color:#ff6961}${S} .u3-cp-meta i{font-style:normal;margin-left:auto;font-variant-numeric:tabular-nums}
${S} .u3-send{all:unset;box-sizing:border-box;cursor:pointer;display:flex;align-items:center;justify-content:center;gap:6px;margin:18px 16px 0;width:calc(100% - 32px);height:52px;border-radius:26px;background:#fff;color:#000;font-weight:600;font-size:16px;transition:opacity .2s,transform .2s}
${S} .u3-send:disabled{opacity:.35;cursor:default}
${S} .u3-send:not(:disabled):active{transform:scale(.97)}
${S} .u3-spin{width:20px;height:20px;border-radius:50%;border:2.5px solid rgba(0,0,0,.18);border-top-color:#000;animation:u3nSpin .8s linear infinite}
@keyframes u3nSpin{to{transform:rotate(360deg)}}
`;
  const st = document.createElement('style'); st.dataset.u3 = ID; st.textContent = css; document.head.appendChild(st);
})(window.Proto);
