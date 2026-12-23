/* u3 · 群投票 (chat-poll), new section, 12-22. The approved pages have no poll, so this is a page of its own: the approved
   channel (channel-chat: header, rows, composer) drawn unchanged, with one poll message in it, and the form as a sheet.
   Parts used: the approved embed (.channel-card in a .dc-msg row: 4 px bar, small type line, title, footer action), the
   approved sheet frame (h4 + ✕) and the approved form kit (P.fk.field / area / btn). New here: one option row.
   Structure from real apps: Discord (rows that fill up, one tap votes), WhatsApp (circle in front of every option),
   GroupMe (votes and closing time under the question, 结束投票 for the person who asked), Instagram (card in a group chat).
   - One vote each, final (the server takes no change). Counts show after voting or when the poll has ended.
   - Circles only while a tap votes. Voted or ended: no circles, only your own check before the count.
   - The chosen option has a filled check and a white outline, never colour alone; the text stays white on every bar.
   - Ended: the option with the most votes is bold with the brighter bar.
   Server: api/im/poll/{create,vote,close,result}: 2 to 10 options, question ≤ 200, option ≤ 100. */
(function (P) {
  'use strict';
  const CH = P && P.chan;
  const chat = P && P.pages && P.pages['channel-chat'];
  if (!CH || !chat || !P.fk) return;
  const { esc } = P;
  const I = P.icon;
  const ID = 'chat-poll';
  const CONV = 'u3-poll';
  const FK = P.fk;
  const MAX = 10;

  if (!document.getElementById('u3-poll-css')) {
    const st = document.createElement('style');
    st.id = 'u3-poll-css';
    st.textContent = `
.dc-msg .channel-card.dc-poll{width:280px;max-width:100%;cursor:default}
.dc-msg .channel-card.dc-poll:active{transform:none}
.dc-poll .bd{display:block;padding:6px 12px 12px}
.dc-poll .bd b{font-weight:600;line-height:1.35}
.dc-po{position:relative;display:flex;align-items:center;gap:10px;width:100%;min-height:44px;margin-top:8px;padding:8px 12px;border:0;border-radius:8px;background:rgba(255,255,255,.07);color:var(--ink);font:400 15px/1.3 var(--sys);text-align:left;overflow:hidden;cursor:pointer;transition:transform .2s var(--spring)}
.dc-po:active{transform:scale(.98)}
.dc-po>*{position:relative}
.dc-po .bar{position:absolute;left:0;top:0;bottom:0;width:0;background:rgba(255,255,255,.12);transition:width .45s var(--spring)}
.dc-po .ck{width:20px;height:20px;border-radius:50%;box-shadow:inset 0 0 0 1.5px var(--ink3);flex:0 0 auto;display:grid;place-items:center;color:transparent}
.dc-po .ck svg{width:12px;height:12px}
.dc-poll .bd .dc-po .t{flex:1;min-width:0;display:block;margin:0;font:inherit;color:inherit}
.dc-po em{font-style:normal;font-variant-numeric:tabular-nums;color:var(--ink2);opacity:0;transition:opacity .2s}
.dc-poll.v .dc-po em{opacity:1}
.dc-po.on{box-shadow:inset 0 0 0 1.5px #F8F8F8}
.dc-po.on .ck{background:#F8F8F8;box-shadow:none;color:#0A0A0A}
.dc-po.on em{color:var(--ink)}
.dc-poll.v .dc-po{cursor:default}
.dc-poll.v .dc-po:active{transform:none}
.dc-poll.v .dc-po:not(.on) .ck{display:none}
.dc-poll.v .dc-po .ck{order:1}
.dc-poll.v .dc-po em{order:2}
.dc-poll.end .dc-po.top{font-weight:600}
.dc-poll.end .dc-po.top .bar{background:rgba(255,255,255,.26)}
.dc-poll.end .dc-po.top em{color:var(--ink)}
.dc-poll .ft{display:block;width:100%;min-height:44px;border:0;border-top:.5px solid var(--line);background:none;text-align:left;font-family:var(--sys);cursor:pointer}
.u3-pf{--fk-fill:var(--raised);--fk-fill-f:var(--strong);--fk-dis:var(--raised);--fk-on-dis:var(--ink3);display:flex;flex-direction:column;gap:12px;padding:0 16px 8px}
.u3-pf .fk-f.ta textarea{min-height:22px!important}
.u3-pf .u3-pr{position:relative}
.u3-pf .u3-pr.rm .fk-f{padding-right:52px}
.u3-pf .u3-rm{position:absolute;right:7px;top:7px;width:44px;height:44px;border:0;background:none;color:var(--ink3);display:grid;place-items:center;cursor:pointer}
.u3-pf .u3-add{display:flex;align-items:center;justify-content:center;gap:8px;min-height:44px;border:0;background:none;color:var(--ink);font:600 15px var(--sys);cursor:pointer}
.u3-pf .fk-btn{margin-top:12px}
.u3-dl{position:relative;display:flex;align-items:center;min-height:58px;padding:0 20px;border-radius:29px;background:var(--fk-fill);font:400 17px var(--sys);color:var(--ink)}
.u3-dl b{flex:1;font-weight:400}
.u3-dl>button{display:flex;align-items:center;gap:6px;min-height:44px;border:0;background:none;color:var(--ink2);font:inherit;cursor:pointer;padding:0}
.u3-dl>button svg{width:12px;height:12px;opacity:.7}
.u3-dl .mn{position:absolute;right:8px;bottom:52px;z-index:3;width:210px;padding:6px 0;border-radius:22px;background:rgba(58,58,60,.96);box-shadow:0 12px 40px rgba(0,0,0,.5);transform-origin:100% 100%;transition:transform .3s var(--spring),opacity .15s}
.u3-dl .mn:not(.on){transform:scale(.7);opacity:0;pointer-events:none}
.u3-dl .mn button{display:flex;align-items:center;gap:10px;width:100%;min-height:44px;padding:0 16px;border:0;background:none;color:var(--ink);font:400 17px var(--sys);text-align:left;cursor:pointer}
.u3-dl .mn button svg{width:15px;height:15px;opacity:0}
.u3-dl .mn button.sel svg{opacity:1}
#phone.reduce-motion .dc-po,#phone.reduce-motion .dc-po .bar{transition:none}
@media (prefers-reduced-motion:reduce){.dc-po,.dc-po .bar{transition:none}}
`;
    document.head.appendChild(st);
  }

  /* ---------------- sample (prototype only) ---------------- */
  const POLL = { q: '走完去哪吃？', dl: '今天 22:00', opts: [{ t: '生煎', n: 6 }, { t: '面馆', n: 3 }, { t: '江边咖啡馆', n: 2 }] };
  function poll(state) {
    const p = { q: POLL.q, dl: POLL.dl, opts: POLL.opts.map((o) => ({ ...o })), mine: null, closed: false, own: state === 'own' };
    if (state !== 'normal') { p.mine = 1; p.opts[1].n += 1; }
    if (state === 'closed') p.closed = true;
    return p;
  }
  function conv(state) {
    const c1 = CH.convs.c1;
    const own = state === 'own';
    const msgs = [
      { id: 'u3p1', from: 'host', type: 'text', time: '今天 18:02', text: '各位今晚的外滩夜行照常，天气不错 🌙' },
      { id: 'u3p2', from: 'lin', type: 'text', text: '收到，我带两位朋友' },
    ];
    if (!['new', 'filled'].includes(state)) msgs.push({ id: 'u3p3', from: own ? 'me' : 'lin', type: 'poll', time: '18:20', poll: poll(state) });
    // Hidden from every list: it exists for this page only.
    return (CH.convs[CONV] = Object.assign({}, c1, { id: CONV, server: 'c1', unread: 0, hidden: true, sub: false, chName: '闲聊', msgs, replies: [] }));
  }

  /* ---------------- the card ---------------- */
  const total = (p) => p.opts.reduce((n, o) => n + o.n, 0);
  const seen = (p) => p.mine != null || p.closed;
  const share = (p, i) => (seen(p) && total(p) ? Math.round((p.opts[i].n / total(p)) * 100) : 0);
  const DL_EN = { '今天 22:00': 'today 22:00', '今天 19:20': 'today 19:20', '明天 12:00': 'tomorrow 12:00' };
  function meta(p) {
    const en = P.lang && P.lang() === 'en'; const n = total(p);
    const votes = en ? `${n} ${n === 1 ? 'vote' : 'votes'}` : `${n} 人投票`;
    if (p.closed) return en ? `Closed · ${votes}` : `已截止 · ${votes}`;
    const dl = p.dl ? (en ? `Closes ${DL_EN[p.dl] || p.dl}` : `${p.dl} 截止`) : '';
    return [seen(p) ? votes : '', dl].filter(Boolean).join(' · ');
  }
  const top = (p, i) => p.closed && p.opts[i].n > 0 && p.opts[i].n === Math.max(...p.opts.map((o) => o.n));
  function cardHtml(m) {
    const p = m.poll;
    return `<div class="channel-card dc-poll${seen(p) ? ' v' : ''}${p.closed ? ' end' : ''}" style="--acc:#F8F8F8" data-mid="${m.id}" role="group" aria-label="投票"><div class="dc-embed-t">投票</div><div class="bd"><b>${esc(p.q)}</b><span class="m">${esc(meta(p))}</span>${p.opts.map((o, i) => `<button type="button" class="dc-po${p.mine === i ? ' on' : ''}${top(p, i) ? ' top' : ''}" ${seen(p) ? 'aria-disabled="true"' : CH.act('pollVote', { id: m.id, i })} aria-pressed="${p.mine === i}" aria-label="${esc(o.t)}${seen(p) ? `，${o.n} 票` : ''}"><i class="bar" style="width:${share(p, i)}%"></i><i class="ck">${I('check', 12)}</i><span class="t">${esc(o.t)}</span><em>${o.n}</em></button>`).join('')}</div>${p.own && !p.closed ? `<button type="button" class="ft" ${CH.act('pollEnd', m.id)}>结束投票</button>` : ''}</div>`;
  }
  const base = CH.msgHtml;
  CH.msgHtml = (c, m, o) => {
    if (!m || m.type !== 'poll') return base(c, m, o);
    m.type = 'text'; // the approved row draws the header; only its text is replaced by the card
    const html = base(c, m, o);
    m.type = 'poll';
    return html.replace(new RegExp(`<div class="channel-bubble" data-mid="${m.id}"[^>]*>[\\s\\S]*?</div>`), () => cardHtml(m));
  };

  const find = (id) => { const S = CH.session; return S && S.c.msgs.find((m) => m.id === id); };
  /* in place, so the bars grow from where they are */
  function update(m) {
    const p = m.poll;
    const box = CH.session.root.querySelector(`.dc-poll[data-mid="${m.id}"]`); if (!box) return;
    if (p.closed) { box.outerHTML = cardHtml(m); return; }
    box.classList.toggle('v', seen(p));
    box.querySelector('.m').textContent = meta(p);
    box.querySelectorAll('.dc-po').forEach((b, i) => {
      b.classList.toggle('on', p.mine === i); b.setAttribute('aria-pressed', String(p.mine === i));
      if (seen(p)) { b.setAttribute('aria-disabled', 'true'); b.removeAttribute('data-chanact'); b.removeAttribute('data-chanarg'); }
      b.setAttribute('aria-label', `${p.opts[i].t}，${p.opts[i].n} 票`);
      b.querySelector('.bar').style.width = share(p, i) + '%'; b.querySelector('em').textContent = p.opts[i].n;
    });
  }
  CH.acts.pollVote = (a) => {
    const m = find(a.id); if (!m || m.poll.closed || m.poll.mine != null) return;
    const p = m.poll;
    p.mine = a.i; p.opts[a.i].n += 1; update(m);
  };
  CH.acts.pollEnd = (id) => P.openDialog({ title: '结束投票？', msg: '结束后不能再投票。', ok: '结束投票', then: { chanact: 'pollEndOk', chanarg: id } });
  CH.acts.pollEndOk = (id) => { const m = find(id); if (m) { m.poll.closed = true; update(m); } };

  /* ---------------- the form ---------------- */
  const DL = ['不限', '1 小时后', '今晚 22:00', '自选时间'];
  const row = (n, v, rm) => `<div class="u3-pr${rm ? ' rm' : ''}">${FK.field({ k: 'o' + n, label: `选项 ${n}`, value: v || '', noTail: true })}${rm ? `<button type="button" class="u3-rm" data-keep ${CH.act('pollDrop', n)} aria-label="删除选项 ${n}">${I('trash', 16)}</button>` : ''}</div>`;
  const rows = (vals) => vals.map((v, i) => row(i + 1, v, vals.length > 2)).join('');
  const closes = (n) => `<div class="u3-dl"><b>截止时间</b><button type="button" data-u3-dl="${n}" aria-haspopup="menu"><span>${DL[n]}</span>${I('down', 12)}</button><div class="mn" role="menu">${DL.map((t, i) => `<button type="button" role="menuitemradio" aria-checked="${i === n}" class="${i === n ? 'sel' : ''}" data-u3-pick="${i}">${I('check', 15)}${t}</button>`).join('')}</div></div>`;
  const vals = (box) => [...box.querySelectorAll('.u3-pr input')].map((i) => i.value);
  function form(state) {
    const full = state === 'filled';
    return `<h4>投票</h4><div class="u3-pf">${FK.area({ k: 'q', label: '问题', rows: 1, value: full ? POLL.q : '', noTail: true })}<div class="u3-pf" style="padding:0" data-u3-opts>${rows(full ? POLL.opts.map((o) => o.t) : ['', ''])}</div><button type="button" class="u3-add" data-keep ${CH.act('pollAdd')}>${I('plus', 16)}添加选项</button>${closes(full ? 2 : 0)}<button type="button" class="fk-btn pri" data-keep ${CH.act('pollSend')}${full ? '' : ' aria-disabled="true"'}><span>发送</span></button></div>`;
  }
  const box = () => document.querySelector('#sheet .u3-pf');
  function ready(b) {
    const v = vals(b).map((x) => x.trim()).filter(Boolean);
    return !!b.querySelector('textarea').value.trim() && v.length >= 2 && new Set(v).size === v.length;
  }
  const sync = (b) => { const s = b.querySelector('.fk-btn.pri'); if (ready(b)) s.removeAttribute('aria-disabled'); else s.setAttribute('aria-disabled', 'true'); };
  document.addEventListener('input', (e) => {
    const f = e.target.closest('#sheet .u3-pf .fk-f'); if (!f) return;
    f.classList.toggle('has', !!e.target.value); sync(box());
  });
  ['focusin', 'focusout'].forEach((n) => document.addEventListener(n, (e) => { const f = e.target.closest && e.target.closest('#sheet .u3-pf .fk-f'); if (f) f.classList.toggle('foc', n === 'focusin'); }));
  document.addEventListener('click', (e) => {
    const d = document.querySelector('#sheet .u3-dl'); if (!d) return;
    const pick = e.target.closest('[data-u3-pick]'); const mn = d.querySelector('.mn');
    if (pick) {
      const open = d.querySelector('[data-u3-dl]'); open.dataset.u3Dl = pick.dataset.u3Pick; open.querySelector('span').textContent = DL[+pick.dataset.u3Pick];
      mn.querySelectorAll('button').forEach((x) => { x.classList.toggle('sel', x === pick); x.setAttribute('aria-checked', String(x === pick)); });
    }
    mn.classList.toggle('on', !!e.target.closest('[data-u3-dl]') && !mn.classList.contains('on'));
  });
  const redraw = (list, focus) => { const o = box().querySelector('[data-u3-opts]'); o.innerHTML = rows(list); box().querySelector('.u3-add').hidden = list.length >= MAX; if (focus) o.querySelector('.u3-pr:last-child input').focus(); sync(box()); };
  CH.acts.pollAdd = () => { const l = vals(box()); if (l.length < MAX) redraw(l.concat(''), true); };
  CH.acts.pollDrop = (n) => { const l = vals(box()); if (l.length > 2) redraw(l.filter((_, i) => i !== n - 1)); };
  CH.acts.pollNew = () => setTimeout(() => P.openSheet('pollNew'), 280);
  CH.acts.pollSend = () => {
    const b = box(); if (!b || !ready(b)) return;
    const i = +b.querySelector('[data-u3-dl]').dataset.u3Dl;
    const p = { q: b.querySelector('textarea').value.trim(), opts: vals(b).map((x) => x.trim()).filter(Boolean).map((t) => ({ t, n: 0 })), dl: ['', '今天 19:20', '今天 22:00', '明天 12:00'][i], mine: null, closed: false, own: true };
    P.closeOverlays(); CH.send(CH.session, { type: 'poll', poll: p });
  };
  const plus = CH.acts.plus;
  CH.acts.plus = (a, el) => {
    if (!CH.session || CH.session.c.id !== CONV) return plus(a, el);
    P.openActionSheet({ title: '发送', items: [{ t: '图片', chanact: 'attach', chanarg: 'image' }, { t: '路线', chanact: 'attach', chanarg: 'route' }, { t: '投票', chanact: 'pollNew' }] });
  };

  /* ---------------- page ---------------- */
  let shown = 'normal';
  const inside = (ctx) => Object.assign({}, ctx, { state: 'normal', params: { id: CONV } });
  Object.assign(P.stateNames, { voted: '已投票', own: '我发起的', closed: '已截止', new: '新投票', filled: '填好' });
  P.page({
    id: ID, title: '群投票', area: chat.area, route: null, large: false,
    states: ['normal', 'voted', 'own', 'closed', 'new', 'filled'],
    nav: (ctx) => { if (!CH.convs[CONV]) conv(ctx.state); return chat.nav(inside(ctx)); },
    sheets: Object.assign({}, chat.sheets, { pollNew: () => form(shown) }),
    render: (ctx) => { conv(ctx.state); return chat.render(inside(ctx)).replace(/<div class="channel-pinned"[\s\S]*?<\/svg><\/div>/, ''); },
    bind: (r, ctx) => {
      chat.bind(r, inside(ctx));
      shown = ctx.state === 'filled' ? 'filled' : 'new';
      // filled: the form holds text, so closing it asks first, as after typing
      if (['new', 'filled'].includes(ctx.state)) setTimeout(() => { P.openSheet('pollNew'); const sh = document.getElementById('sheet'); if (ctx.state === 'filled' && sh) sh.dataset.dirty = '1'; }, 450);
    },
  });

  if (window.__EN) Object.assign(window.__EN, {
    '群投票': 'Group poll', '投票': 'Poll', '结束投票': 'End poll', '结束投票？': 'End this poll?', '结束后不能再投票。': 'No one can vote after it ends.', '问题': 'Question', '添加选项': 'Add option',
    '截止时间': 'Closes', '不限': 'No limit', '1 小时后': 'In 1 hour', '今晚 22:00': 'Tonight 22:00', '自选时间': 'Pick a time', '走完去哪吃？': 'Where do we eat after?', '生煎': 'Pan-fried buns', '面馆': 'Noodle place',
    '江边咖啡馆': 'Riverside café', '今天 22:00 截止': 'Closes today 22:00', '已截止 · 12 人投票': 'Closed · 12 votes', '12 人投票 · 今天 22:00 截止': '12 votes · Closes today 22:00',
    '已投票': 'Voted', '我发起的': 'Started by me', '新投票': 'New poll', '填好': 'Filled in',
  });
  if (window.__EN) for (let n = 1; n <= MAX; n++) Object.assign(window.__EN, { [`选项 ${n}`]: `Option ${n}`, [`删除选项 ${n}`]: `Remove option ${n}` });
})(window.Proto);
