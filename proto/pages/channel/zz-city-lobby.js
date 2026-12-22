/* City Orienteering's channel (owner 12-22): the approved 频道 page with the game as its own server.
   Nothing of the approved page changes; this file adds the groups a game needs, drawn with the page's own parts:
   组队 = voice rows with the people inside, 在玩 = the member roster, 动态 = message rows, the invite pill without a map,
   the team sheet = the server sheet. Never a place, distance, station or progress of anybody. */
(function (P) {
  'use strict';
  const { ui, esc } = P;
  const I = P.icon;
  const CH = P.chan;
  const DC = CH && CH.dc;
  if (!DC) return;
  const ME = 'me';
  const AREA = '频道与消息';
  const J = (o) => esc(JSON.stringify(o));

  const css = `
.lb-row{color:var(--ink)}
.dcav.lb-me{transform:scale(1.28) translate(-2%,-4.7%);clip-path:circle(39% at 52% 54.7%)}
.lb-row .av0{width:24px;height:24px}
.dc-ch.lb-mine{background:rgba(255,255,255,.1);color:var(--ink)}
.lb-tm+.dc-vu{margin-bottom:10px}
.lb-mem{display:flex;align-items:center;gap:12px;padding:7px 12px 7px 16px;cursor:pointer}
.lb-mem:active{background:rgba(255,255,255,.06)}
.lb-mem .ava{position:relative;flex:0 0 auto}
.lb-mem .dcav{width:38px;height:38px;border-radius:50%;object-fit:cover;display:grid;place-items:center;font:700 15px var(--sysd);color:#fff}
.lb-mem .ava i{position:absolute;right:-2px;bottom:-2px;width:13px;height:13px;border-radius:50%;background:var(--green);box-shadow:0 0 0 3px #18181b}
.lb-mem .tx{flex:1;min-width:0}
.lb-mem .tx b{display:block;font-size:15px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.lb-mem .tx span{display:block;font-size:12px;color:var(--ink3)}
.lb-inv{height:32px;padding:0 14px;border-radius:16px;border:0;background:rgba(255,255,255,.12);color:var(--ink);font:600 13px var(--sys);cursor:pointer;position:relative}
.lb-inv::after{content:"";position:absolute;inset:-6px}
.lb-inv:active{transform:scale(.95)}
.lb-inv.on{background:none;color:var(--ink3)}
.lb-all{display:flex;align-items:center;justify-content:space-between;width:100%;height:44px;padding:0 16px;border:0;background:none;color:var(--ink2);font:600 13px var(--sys);cursor:pointer}
.lb-all svg{width:13px;height:13px;opacity:.6}
.lb-act{display:flex;align-items:flex-start;gap:10px;padding:7px 14px 7px 16px;font-size:13px;color:var(--ink2);line-height:24px}
.lb-act .dcav{width:24px;height:24px;border-radius:50%;object-fit:cover;display:grid;place-items:center;font:700 12px var(--sysd);color:#fff;flex:0 0 auto}
.lb-act .tx{flex:1;min-width:0}
.lb-act b{color:var(--ink);font-weight:600}
.lb-act time{font-size:12px;color:var(--ink3);flex:0 0 auto}
.lb-ph{display:grid;grid-template-columns:repeat(3,1fr);gap:6px;margin:6px 0 4px}
.lb-ph span{aspect-ratio:1;border-radius:8px;background:center/cover var(--elev);cursor:pointer}
.lb-pill{margin:12px 12px 0}
.lb-pill .dcav{width:30px;height:30px;border-radius:50%;object-fit:cover;display:grid;place-items:center;font:700 13px var(--sysd);color:#fff;flex:0 0 auto}
.lb-pill .two{display:grid;grid-template-columns:1fr 1fr;gap:8px}
.lb-pill .no{height:44px;border-radius:22px;border:0;background:rgba(255,255,255,.1);color:var(--ink);font:600 15px var(--sys);cursor:pointer}
.lb-pill .in{display:flex;margin:2px 0 12px}
.lb-pill .in .dcav{width:34px;height:34px;margin-right:-8px;box-shadow:0 0 0 2px #242428}
.lb-seats{display:grid;grid-template-columns:repeat(4,1fr);gap:8px;margin:4px 0 16px}
.lb-seats div{display:flex;flex-direction:column;align-items:center;gap:6px;font-size:12px;color:var(--ink2);min-width:0}
.lb-seats .dcav{width:56px;height:56px;border-radius:50%;object-fit:cover;display:grid;place-items:center;font:700 20px var(--sysd);color:#fff}
.lb-seats .e{width:56px;height:56px;border-radius:50%;border:1.5px dashed rgba(255,255,255,.28);background:none;color:var(--ink2);display:grid;place-items:center;cursor:pointer}
.lb-seats .new{animation:pop .5s var(--spring)}
.lb-say{display:grid;grid-template-columns:repeat(2,1fr);gap:8px;margin-bottom:12px}
.lb-say button{height:44px;border-radius:12px;border:0;background:rgba(255,255,255,.07);color:var(--ink);font:500 15px var(--sys);cursor:pointer;transition:transform .2s var(--spring),background .2s}
.lb-say button:active{transform:scale(.96)}
.lb-say button.on{background:#F8F8F8;color:#0A0A0A}
.lb-code{font:600 15px ui-monospace,Menlo,monospace;letter-spacing:.06em;color:var(--ink)!important}
.lb-game{position:absolute;inset:0;background:#0a0a0a url(assets/city-channel/story.jpg) center 110px/auto calc(100% - 110px) no-repeat}
.lb-chan{position:absolute;z-index:3;left:14px;bottom:34px;width:48px;height:48px;border-radius:50%;border:0;background:rgba(44,44,48,.92);color:#fff;display:grid;place-items:center;cursor:pointer;transition:transform .25s var(--spring)}
.lb-chan:active{transform:scale(.92)}
.lb-chan em{position:absolute;right:-4px;top:-4px;min-width:18px;height:18px;border-radius:9px;background:#fff;color:#000;font:700 12px/18px var(--sys);font-style:normal;padding:0 5px;text-align:center}
@media (prefers-reduced-motion:reduce){.lb-seats .new{animation:none}}
`;
  const st = document.createElement('style'); st.textContent = css; document.head.appendChild(st);

  /* ---------------- data ---------------- */
  Object.assign(CH.people, {
    shu: { name: '阿树', avatar: 'assets/member/memoji-1.webp', color: '#2F5E3A', letter: '树', level: '', posts: [] },
    mumu: { name: '木木', avatar: 'assets/member/memoji-2.webp', color: '#3A4C7A', letter: '木', level: '', posts: [] },
    kiki: { name: 'Kiki', color: '#5A5A60', letter: 'K', level: '', posts: [] },
    nan: { name: '南风', avatar: 'assets/member/memoji-3.webp', color: '#8D5A2B', letter: '南', level: '', posts: [] },
    qing: { name: '青禾', color: '#3E4B57', letter: '青', level: '', posts: [] },
    chu: { name: '初九', color: '#4A3F57', letter: '初', level: '', posts: [] },
  });
  const REL = { shu: '好友', mumu: '好友', kiki: '同俱乐部' };
  const LB = (DC.lobby = {
    count: 23, quiet: false, hidden: false, invite: null, mine: null, sent: {},
    teams: [{ id: 'shu', by: 'shu', in: ['shu', 'nan'] }, { id: 'kiki', by: 'kiki', in: ['kiki', 'qing', 'chu'] }],
    here: ['shu', 'mumu', 'kiki', 'nan', 'qing', 'chu'],
  });
  const PHOTOS = ['assets/gameplay/ch-9914611.jpg', 'assets/gameplay/ch-9914612.jpg', 'assets/gameplay/ch-9914613.jpg'];
  const city = { id: 'city', kind: 'channel', game: true, name: '城市定向', letter: '定', color: '#1f2226', unread: 0, time: '', role: 'member', members: ['hub', ME], notice: '', msgs: [], replies: [], chName: '闲聊', chType: 'text' };
  const sub = (key, name, type, msgs) => { const id = 'city~' + key; return { id, conv: { id, kind: 'channel', sub: true, hidden: true, server: 'city', name: city.name, chName: name, chType: type, readonly: type === 'announce', color: city.color, letter: city.letter, role: 'member', members: city.members, notice: '', unread: 0, mention: 0, time: '', msgs: msgs || [], replies: [] }, item: { key, name, type, id } }; };
  const notice = sub('notice', '公告', 'announce', [{ id: 'lb1', from: 'hub', type: 'text', time: '12月20日 12:00', text: '新故事「一猫三主」上线' }]);
  const photo = sub('photo', '照片墙', 'text', PHOTOS.map((src, i) => ({ id: 'lbp' + i, from: ['kiki', 'shu', 'mumu'][i], type: 'image', time: i ? undefined : '今天 16:20', src })));
  city.msgs = [{ id: 'lbm1', from: 'mumu', type: 'text', time: '今天 16:02', text: '晚上有人一起吗' }, { id: 'lbm2', from: 'nan', type: 'text', text: '我在，七点后' }];
  city.dcCats = [{ cat: '信息', items: [notice.item] }, { cat: '聊天', items: [{ key: 'main', name: '闲聊', type: 'text', id: 'city' }, photo.item] }];
  const old = Object.assign({}, CH.convs); Object.keys(old).forEach((k) => delete CH.convs[k]);
  Object.assign(CH.convs, { city, [notice.id]: notice.conv, [photo.id]: photo.conv }, old);
  const COVER = 'assets/gameplay/xm-sh-rockbund.jpg';
  const ICON = 'assets/gameplay/ch-9914612.jpg';
  const av = (k) => { const h = DC.dcav(k).replace(/ data-chanact="profile" data-chanarg='[^']*'/, ''); return k === ME ? h.replace(/^<img class="dcav"/, '<img class="dcav lb-me"') : h; };
  const nm = (k) => (k === ME ? (P.lang() === 'en' ? 'You' : '我') : CH.person(k).name);

  /* ---------------- groups ---------------- */
  const cat = (key, name, body, add) => `<section class="dc-cat lb${DC.closed['city:' + key] ? ' closed' : ''}"><div class="dc-cathw"><button class="dc-cath" ${CH.act('dcCat', 'city:' + key)} aria-expanded="${!DC.closed['city:' + key]}">${I('down', 12)}<span>${name}</span></button>${add || ''}</div><div class="lb-bd">${body}</div></section>`;
  const teamName = (k) => (P.lang() === 'en' ? `${nm(k)}’s team` : `${nm(k)}的队伍`);
  const left = () => (P.lang() === 'en' ? '1 h 42 min' : '1 小时 42 分');
  function teams() {
    const m = LB.mine;
    const mine = m ? `<div class="dc-ch unread lb-tm lb-mine" role="button" data-sheet="lb-team">${I('people', 19)}<span class="n">我的队伍</span><span class="ro">${m.length}/4</span></div><div class="dc-vu">${m.map((k) => `<span>${av(k)}${esc(nm(k))}</span>`).join('')}</div>` : '';
    const open = LB.quiet ? '' : LB.teams.map((t) => `<div class="dc-ch unread lb-tm" role="button" ${CH.act('lbAsk', t.id)}>${I('people', 19)}<span class="n">${esc(teamName(t.by))}</span><span class="ro">${t.in.length}/4</span></div><div class="dc-vu">${t.in.map((k) => `<span>${av(k)}${esc(nm(k))}</span>`).join('')}</div>`).join('');
    const make = !m ? `<div class="dc-ch" role="button" ${CH.act('lbCreate')}>${I('plus', 19)}<span class="n">创建队伍</span></div>` : '';
    return cat('team', '组队', mine + open + make, `<button class="dc-catadd" data-asheet='${J({ items: [...(m ? [] : [{ t: '创建队伍', chanact: 'lbCreate' }]), { t: '输入队伍码', sheet: 'lb-code' }] })}' aria-label="创建或加入队伍">${I('plus', 14)}</button>`);
  }
  const personRow = (k) => {
    const inTeam = LB.mine && LB.mine.includes(k);
    const s = LB.sent[k];
    return `<div class="lb-mem" role="button" ${CH.act('lbPerson', k)}><span class="ava">${av(k)}<i></i></span><div class="tx"><b>${esc(nm(k))}</b>${REL[k] ? `<span>${REL[k]}</span>` : ''}</div>${inTeam ? '<span class="tiny faint">队友</span>' : `<button class="lb-inv${s ? ' on' : ''}" ${CH.act(s ? 'lbCancel' : 'lbInvite', k)}>${s ? '已邀请' : '邀请'}</button>`}</div>`;
  };
  function playing() {
    if (LB.quiet) return cat('here', '在玩 · 1', ui.empty({ icon: 'people', title: '暂无其他玩家', action: { label: '邀请好友', on: { sheet: 'lb-invite' } } }));
    return cat('here', `在玩 · ${LB.count}`, LB.here.slice(0, 5).map(personRow).join('') + `<button class="lb-all" data-sheet="lb-here"><span>全部</span>${I('chev', 13)}</button>`);
  }
  function activity() {
    const row = (k, text, time, extra) => `<div class="lb-act">${av(k)}<div class="tx"><b>${esc(nm(k))}</b> <span>${text}</span>${extra || ''}</div><time>${time}</time></div>`;
    const ph = `<div class="lb-ph">${PHOTOS.map((p) => `<span role="button" aria-label="照片" data-push="channel-chat" data-params='${J({ id: photo.id })}' style="background-image:url(${p})"></span>`).join('')}</div>`;
    return cat('act', '动态', (LB.quiet ? '' : row('nan', '加入了队伍', '1 分钟') + row('shu', '创建了队伍', '2 分钟')) + row('kiki', '发布了照片', LB.quiet ? '昨天' : '16:20', ph));
  }
  function invite() {
    const k = LB.invite; if (!k) return '';
    return `<div class="dcx-inv lb-pill${LB.open ? ' open' : ''}" data-lb-inv><button class="pill" ${CH.act('dcxInvOpen', '')}>${av(k)}<div><b>${esc(nm(k))}</b><span>邀请你加入队伍</span></div><i>${I('down', 12)}</i></button>
      <div class="card"><div class="bd"><b>${esc(teamName(k))}</b><span>2/4 · ${left()}</span><div class="in">${[k, 'nan'].map(av).join('')}</div><div class="two"><button class="no" ${CH.act('lbNo', k)}>拒绝</button><button class="acc-btn" ${CH.act('lbYes', k)}>接受</button></div></div></div></div>`;
  }

  /* ---------------- hang the groups into the approved panel ---------------- */
  function decorate(root) {
    const dc = root && root.querySelector('[data-dc]'); if (!dc) return;
    const btn = [...dc.querySelectorAll('.dc-rail .dc-sv')].find((b) => /^"?city"?$/.test(b.getAttribute('data-chanarg') || ''));
    if (btn) btn.querySelector('.ic').innerHTML = `<img src="${ICON}" alt="">`;
    if (DC.sel !== 'city') return;
    const pn = dc.querySelector('.dc-panel'); if (!pn || pn.querySelector('.lb')) return;
    const bn = pn.querySelector('.dc-banner'); if (!bn) return;
    bn.style.backgroundImage = `url(${COVER})`; bn.style.backgroundPosition = 'center 40%';
    bn.querySelector('.dc-sname span').innerHTML = `<i></i>${LB.quiet ? 1 : LB.count} 在玩`;
    bn.querySelector('.dc-sname').setAttribute('data-sheet', 'lb-server');
    const menu = bn.querySelector('.glass-btn[data-asheet]');
    if (menu) menu.setAttribute('data-asheet', JSON.stringify({ items: [{ t: '邀请好友', sheet: 'lb-invite' }, { t: LB.hidden ? '公开显示' : '隐身', chanact: 'lbVisible' }, { t: city.muted ? '恢复通知' : '服务器免打扰', chanact: 'dcMute', chanarg: 'city' }, { t: '全部标为已读', chanact: 'dcReadAll', chanarg: 'city' }] }));
    const inv = pn.querySelector('.dc-hbtns [data-sheet="dc-invite"]'); if (inv) inv.setAttribute('data-sheet', 'lb-invite');
    pn.querySelectorAll('[data-push="dc-channel-create"]').forEach((b) => b.remove()); // members do not manage the game's server
    pn.querySelector('.dc-hbtns').insertAdjacentHTML('afterend', invite());
    const first = pn.querySelector('.dc-cat');
    const html = teams() + playing() + activity();
    if (first) first.insertAdjacentHTML('beforebegin', html); else pn.insertAdjacentHTML('beforeend', html);
  }
  const root = P.pages.channel;
  /* the city server is in the rail only on game-channel; the approved channel page keeps its own servers */
  Object.defineProperty(city, 'left', { get: () => !LB.inGame, set() {}, enumerable: true, configurable: true });
  const render0 = root.render;
  root.render = (ctx) => { LB.inGame = false; if (DC.sel === 'city') DC.sel = LB.prevSel || 'c1'; return render0(ctx); };
  const redraw0 = DC.redraw;
  DC.redraw = (r, anim) => {
    const g = !!(r && r.dataset && r.dataset.page === 'game-channel');
    const swap = !g && DC.sel === 'city'; if (swap) DC.sel = LB.prevSel || 'c1';
    LB.inGame = g;
    try { redraw0(r, anim); decorate(r); } finally { LB.inGame = false; if (swap && DC.sel === (LB.prevSel || 'c1')) DC.sel = 'city'; }
  };
  const refresh0 = DC.refreshRoot;
  DC.refreshRoot = () => { refresh0(); const r = document.querySelector('#stack > .screen[data-page="game-channel"]'); if (r) DC.redraw(r, false); };
  const bind0 = root.bind;
  root.bind = (r, ctx) => { bind0(r, ctx); decorate(r); };
  const refresh = () => DC.refreshRoot();

  Object.assign(P.stateNames, { quiet: '无其他玩家', invited: '收到邀请', team: '已组队', ask: '首次进入' });
  P.page({
    id: 'game-channel', title: '频道', area: AREA, route: null, large: false, nav: false,
    states: ['normal', 'invited', 'team', 'quiet', 'ask'],
    render: ({ state }) => {
      if (DC.sel !== 'city') LB.prevSel = DC.sel; DC.sel = 'city'; LB.hidden = state === 'ask'; LB.quiet = state === 'quiet'; LB.invite = state === 'invited' ? 'shu' : null; LB.open = state === 'invited';
      LB.mine = state === 'team' ? [ME, 'shu', 'nan'] : null; LB.lead = state === 'team';
      LB.teams = state === 'team' ? LB.teams.filter((t) => t.id !== 'shu') : LB.teams;
      LB.inGame = true; let html; try { html = render0({ state: 'normal', params: { sel: 'city', from: 'club' } }); } finally { LB.inGame = false; }
      return html.replace('返回俱乐部', '返回游戏').replace('<span>俱乐部</span></button></div>', '<span>游戏</span></button></div>');
    },
    bind: (r, ctx) => { root.bind(r, Object.assign({}, ctx, { state: 'normal' })); if (ctx.state === 'ask') setTimeout(() => CH.acts.lbAskVisible(), 350); },
  });
  P.parents['game-channel'] = 'roam';

  /* ---------------- actions ---------------- */
  CH.acts.lbAskVisible = () => P.openDialog({ title: '允许其他玩家看到你？', msg: '仅显示头像和昵称', ok: '允许', then: { chanact: 'lbVisible', chanarg: 'on' }, cancel: '不允许' }); // 不允许 keeps LB.hidden (set for state ask)
  CH.acts.lbVisible = (a) => { LB.hidden = a === 'on' ? false : !LB.hidden; P.toast(LB.hidden ? '已隐身' : '已公开显示'); refresh(); };
  CH.acts.lbAsk = (id) => { const t = LB.teams.find((x) => x.id === id); if (!t) return; P.openDialog({ title: P.lang() === 'en' ? `Join ${teamName(t.by)}?` : `加入${teamName(t.by)}？`, msg: t.in.map(nm).join(P.lang() === 'en' ? ', ' : '、'), ok: '加入', then: { chanact: 'lbJoin', chanarg: id } }); };
  CH.acts.lbJoin = (id) => { const t = LB.teams.find((x) => x.id === id); if (!t) return; LB.mine = [ME].concat(t.in); LB.lead = false; LB.teams = LB.teams.filter((x) => x !== t); P.closeOverlays(); refresh(); setTimeout(() => P.openSheet('lb-team'), 380); };
  CH.acts.lbCreate = () => { LB.mine = [ME]; LB.lead = true; P.closeOverlays(); refresh(); setTimeout(() => P.openSheet('lb-team'), 380); };
  CH.acts.lbLeave = () => { LB.mine = null; P.closeOverlays(); P.toast('已离开队伍'); refresh(); };
  CH.acts.lbInvite = (k) => { LB.sent[k] = true; P.haptic && P.haptic('light'); refresh(); };
  CH.acts.lbCancel = (k) => { P.openActionSheet({ title: nm(k), items: [{ t: '撤回邀请', chanact: 'lbUnsend', chanarg: k }] }); };
  CH.acts.lbUnsend = (k) => { delete LB.sent[k]; P.closeOverlays(); refresh(); };
  CH.acts.lbPerson = (k) => { const s = LB.sent[k]; P.openActionSheet({ title: nm(k), items: [...(LB.mine && LB.mine.includes(k) ? [] : [s ? { t: '撤回邀请', chanact: 'lbUnsend', chanarg: k } : { t: '邀请', chanact: 'lbInvite', chanarg: k }]), { t: '举报', push: 'report' }, { t: '拉黑', destructive: true, chanact: 'lbBlock', chanarg: k }] }); };
  CH.acts.lbBlock = (k) => { LB.here = LB.here.filter((x) => x !== k); LB.teams = LB.teams.filter((t) => !t.in.includes(k)); LB.count -= 1; P.closeOverlays(); P.toast('已拉黑'); refresh(); };
  CH.acts.lbYes = (k) => { LB.invite = null; CH.acts.lbJoin(k); };
  CH.acts.lbNo = () => { LB.invite = null; refresh(); };
  CH.acts.lbSay = (i, el) => { el.classList.add('on'); el.disabled = true; P.haptic && P.haptic('light'); setTimeout(() => { el.classList.remove('on'); el.disabled = false; }, 1600); P.toast('已发送给队友'); };

  /* ---------------- sheets ---------------- */
  P.sheets['lb-team'] = () => {
    const m = LB.mine || [ME];
    const seat = (k, i) => (k ? `<div class="${i === m.length - 1 ? 'new' : ''}">${av(k)}<span>${esc(nm(k))}</span></div>` : `<div><button class="e" data-sheet="lb-invite" aria-label="邀请">${I('plus', 20)}</button><span>&nbsp;</span></div>`);
    return { html: `<div class="dcx-sh">
      <div class="hero" style="background-image:url(${COVER})"></div>
      <div class="logo" style="background-image:url(${ICON})"></div>
      <h3>我的队伍</h3>
      <div class="cnt"><span><i style="background:var(--green)"></i>${m.length}/4</span><span>${I('clock', 12)} ${left()}</span></div>
      <div class="lb-seats">${[0, 1, 2, 3].map((i) => seat(m[i], i)).join('')}</div>
      <div class="lb-say">${['准备好了', '等我一下', '我到了', '需要帮忙'].map((t, i) => `<button ${CH.act('lbSay', i)}>${t}</button>`).join('')}</div>
      <div class="dcx-q"><button data-sheet="lb-invite">${I('person-plus')}邀请</button><button data-push="channel-chat" data-params='${J({ id: 'city' })}'>${I('bubble')}队伍频道</button><button data-sheet="share">${I('share')}分享</button></div>
      ${LB.lead ? `<div class="dcx-list"><div class="r" data-toast="已复制" data-keep>${I('hash', 18)}<span class="lb-code">7K2M9QX4HB</span><span class="v">复制</span></div>
      <div class="r">${I('people', 18)}<span>${P.lang() === 'en' ? 'Open team' : '公开队伍'}</span><button class="toggle on" data-toggle="" aria-label="${P.lang() === 'en' ? 'Open team' : '公开队伍'}"></button></div></div>` : ''}
      <div class="dcx-list"><div class="r red" ${ui.attrs({ dialog: { title: '离开队伍？', msg: LB.lead ? '队伍将解散' : '', ok: '离开', danger: true, then: { chanact: 'lbLeave' } } })}>${I('door', 18)}<span>离开队伍</span></div></div>
    </div>` };
  };
  P.sheets['lb-server'] = () => ({ tall: true, html: `<div class="dcx-sh">
      <div class="hero" style="background-image:url(${COVER})"></div>
      <div class="logo" style="background-image:url(${ICON})"></div>
      <h3>城市定向</h3>
      <div class="cnt"><span><i style="background:var(--green)"></i>${LB.quiet ? 1 : LB.count} 在玩</span></div>
      <div class="dcx-q"><button data-sheet="lb-invite">${I('person-plus')}邀请</button><button data-asheet='${J({ title: '通知设置', items: [{ t: '所有消息', toast: '已设为所有消息' }, { t: '仅 @提及', toast: '已设为仅 @提及' }, { t: '无', toast: '已关闭通知' }] })}'>${I('bell')}通知</button><button data-sheet="share">${I('share')}分享</button></div>
      <div class="dcx-list"><div class="r">${I('person', 18)}<span>公开显示</span><button class="toggle${LB.hidden ? '' : ' on'}" ${CH.act('lbVisible')} aria-label="公开显示"></button></div>
      <div class="r" data-push="dc-events" data-params='${J({ id: 'city' })}'>${I('calendar', 18)}<span>活动与日历</span>${I('chev', 13).replace('<svg', '<svg class="chev"')}</div></div></div>` });
  P.sheets['lb-invite'] = () => `<h4>邀请</h4><div class="pad gap12">${['you', 'lin', 'bei', 'mo'].map((k) => `<div class="row" style="gap:12px">${av(k).replace('class="dcav"', 'class="avatar" ').replace('style="', 'style="width:38px;height:38px;display:grid;place-items:center;font-weight:700;border-radius:50%;')}<b style="flex:1">${esc(nm(k))}</b><button class="btn secondary small" data-busy data-busy-then='{"toast":"已邀请"}' data-keep>邀请</button></div>`).join('')}
      <div class="dcx-list" style="margin:4px 0 0"><div class="r" data-sheet="share">${I('share', 18)}<span>分享</span></div></div></div>`;
  P.sheets['lb-code'] = () => `<div class="ios-sh"><button class="ios-x" data-close aria-label="关闭">${I('xmark', 16)}</button><h4>输入队伍码</h4><button class="ios-ok" data-ios-ok data-ios-wired="1" data-lb-ok disabled aria-label="加入" ${CH.act('lbJoin', 'kiki')}>${I('check', 16)}</button></div><div class="pad gap12"><div class="field"><input class="lb-code" maxlength="12" autocapitalize="characters" autocomplete="off" aria-label="队伍码" style="text-align:center;font-size:20px"></div></div>`;
  document.addEventListener('input', (e) => { const i = e.target; if (!i.matches || !i.matches('#sheet input.lb-code')) return; const ok = document.querySelector('#sheet [data-lb-ok]'); if (ok) ok.disabled = !i.value.trim(); });
  document.addEventListener('keydown', (e) => { if (e.key !== 'Enter' || !e.target.matches || !e.target.matches('#sheet input.lb-code')) return; const ok = document.querySelector('#sheet [data-lb-ok]'); if (ok && !ok.disabled) ok.click(); });
  const shEl = document.getElementById('sheet');
  if (shEl) new MutationObserver(() => { if (shEl.dataset.sheetName !== 'lb-code' || !shEl.classList.contains('on')) return; const i = shEl.querySelector('input.lb-code'); if (i && document.activeElement !== i && !i.dataset.f) { i.dataset.f = '1'; setTimeout(() => i.focus({ preventScroll: true }), 60); } }).observe(shEl, { attributes: true, attributeFilter: ['class', 'data-sheet-name'], childList: true });
  P.sheets['lb-here'] = () => ({ tall: true, title: P.lang() === 'en' ? 'Playing' : '在玩', html: `<div style="margin:0 4px">${LB.here.map(personRow).join('')}</div>` });

  /* ---------------- the game, with its two buttons ---------------- */
  P.page({
    id: 'lb-game', title: '城市定向', area: AREA, route: null, large: false, nav: false, states: ['normal'],
    render: () => `<div class="lb-game"><button class="lb-chan" data-push="game-channel" aria-label="频道">${I('people', 22)}<em>${LB.count}</em></button></div>`,
  });
  P.parents['lb-game'] = 'roam';

  Object.assign(window.__EN || {}, {
    '城市定向': 'City Orienteering', '在玩': 'playing', '组队': 'Teams', '动态': 'Activity', '我的队伍': 'My team', '创建队伍': 'Create team', '输入队伍码': 'Enter team code', '创建或加入队伍': 'Create or join a team',
    '同俱乐部': 'Same club', '队友': 'Teammate', '已邀请': 'Invited', '暂无其他玩家': 'No other players', '邀请好友': 'Invite friends', '创建了队伍': 'created a team', '加入了队伍': 'joined a team', '发布了照片': 'posted photos',
    '邀请你加入队伍': 'invited you to a team', '拒绝': 'Decline', '接受': 'Accept', '允许其他玩家看到你？': 'Let other players see you?', '仅显示头像和昵称': 'Only your photo and name', '允许': 'Allow', '不允许': 'Don’t allow',
    '隐身': 'Hide me', '公开显示': 'Show me', '已隐身': 'Hidden', '已公开显示': 'Visible', '撤回邀请': 'Withdraw invite', '准备好了': 'I’m ready', '等我一下': 'Wait for me', '我到了': 'I’m here', '需要帮忙': 'I need help', '已发送给队友': 'Sent',
    '队伍频道': 'Team channel', '公开队伍': 'Open team', '离开队伍': 'Leave team', '离开队伍？': 'Leave team?', '队伍将解散': 'The team will end', '已离开队伍': 'You left the team', '加入': 'Join', '离开': 'Leave', '队伍码': 'Team code', '返回游戏': 'Back to game', '游戏': 'Game', '全部': 'All', '照片墙': 'Photos', '昨天': 'Yesterday', '2 分钟': '2 min', '1 分钟': '1 min', '好友': 'Friend', '我': 'Me',
    '23 在玩': '23 playing', '1 在玩': '1 playing', '23 在玩': '23 playing', '1 在玩': '1 playing', '在玩 · 23': 'Playing · 23', '在玩 · 1': 'Playing · 1', '新故事「一猫三主」上线': 'New story: One Cat, Three Owners', '晚上有人一起吗': 'Anyone up for tonight?', '我在，七点后': 'Me, after seven',
  });
})(window.Proto);
