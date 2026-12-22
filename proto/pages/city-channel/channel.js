/* ui-1 lane city-channel · page `city-channel` (design/ui1-1222, ui1-citygame C1 to C5; BRIEF-5).
   City Orienteering's own channel: who else is in this game now, invites, and the team of up to four. Opens as a
   full-height sheet over the game, Close leading. Never 在线: "也在这局" only for people the presence answer returned;
   nobody's place, distance, station or progress is shown. Sample people only (prototype); no server is called.
   States: normal (C2), ask (C1, once per game), alone (C3, the normal case), invite (C4, the pill over the game),
   team (C5), list (VoiceOver / largest text: a plain list), loading, error, offline, signed-out. */
(function (P) {
  'use strict';
  if (!P || !P.page) return;
  const esc = P.esc || ((s) => String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c])));
  const ID = 'city-channel';
  const S = `.screen[data-page="${ID}"]`;
  const A = 'assets/city-channel/';
  const ICON = {
    x: '<path d="M6 6l12 12M18 6L6 18"/>',
    more: '<path d="M5 12h.01M12 12h.01M19 12h.01" stroke-width="3"/>',
    check: '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
    plus: '<path d="M12 5v14M5 12h14"/>',
    people: '<circle cx="9" cy="8" r="3.5"/><path d="M2.5 19c.6-3.6 3-5.5 6.5-5.5s5.9 1.9 6.5 5.5"/><path d="M15.5 4.9a3.5 3.5 0 010 6.2M18 14.2c2 .8 3.2 2.4 3.6 4.8"/>',
    warn: '<path d="M12 4l9 16H3z"/><path d="M12 10v4.5M12 17.2v.3"/>',
    wifi: '<path d="M2.5 9a14 14 0 0 1 19 0M5.5 12.3a9.5 9.5 0 0 1 13 0M8.6 15.6a5 5 0 0 1 6.8 0"/><path d="M12 19h.01" stroke-width="3"/><path d="M4 4l16 16"/>',
    person: '<circle cx="12" cy="8" r="4"/><path d="M4 20c1-4 4-6 8-6s7 2 8 6"/>',
  };
  const ic = (k, s) => `<svg class="cc-i" width="${s}" height="${s}" viewBox="0 0 24 24" aria-hidden="true">${ICON[k]}</svg>`;

  /* ---- sample (prototype only): what one presence answer could return ---- */
  const PEOPLE = [
    { ref: 's', n: '阿树', r: 'FRIEND', inv: 'CAN_INVITE', c: '' },
    { ref: 'm', n: '木木', r: 'FRIEND', inv: 'CAN_INVITE', c: 'b' },
    { ref: 'k', n: 'Kiki', r: 'CLUB', inv: 'CAN_INVITE', c: 'c' },
    { ref: 'n', n: '南风', r: 'NONE', inv: 'CAN_INVITE', c: 'd' },
    { ref: 'q', n: '青禾', r: 'NONE', inv: 'UNAVAILABLE', c: 'b' },
  ];
  const REL = { FRIEND: '朋友', CLUB: '同一个俱乐部', NONE: '也在玩这局', TEAM: '队友' };
  const ORDER = { FRIEND: 1, CLUB: 2, NONE: 3 };
  /* fixed slots from the middle of the circle (the phone's C2 places): nobody jumps when the list is read again */
  const SLOTS = [[-86, -78], [86, -92], [-96, 70], [94, 62], [0, -132], [0, 128], [-140, -6], [140, -14]];
  const SEATS = [[0, 92], [-98, -23], [98, -23], [0, -103]];
  const ALPHA = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';
  const normCode = (v) => { const k = String(v || '').toUpperCase().replace(/[\s\-_·]/g, ''); return k.length === 10 && [...k].every((ch) => ALPHA.includes(ch)) ? k : null; };

  let M = null; // the visit's model, kept while the page is open
  let keep = false;
  const seed = (state) => ({
    view: ({ ask: 'people', alone: 'alone', team: 'team', list: 'list', invite: 'game' })[state] || 'people',
    offline: state === 'offline-kept',
    asked: state !== 'ask', visible: true, sel: 's', sent: {}, gone: {},
    team: state === 'team' ? { leader: true, count: 3, code: '7K2M9QX4HB', mins: 102 } : null,
    invites: state === 'invite' ? [{ id: 41, n: '木木', c: 'b', mins: 10 }] : [],
    pill: state === 'invite', joinCode: false, codeErr: false, accepted: null, confirm: null, menu: null, more: false,
  });
  const people = () => PEOPLE.filter((p) => !M.gone[p.ref]).map((p, i) => ({ p, i })).sort((a, b) => (ORDER[a.p.r] - ORDER[b.p.r]) || a.i - b.i).map((x) => x.p);

  const av = (name, c, cls) => `<span class="cc-av ${c || ''} ${cls || ''}" aria-hidden="true">${esc(String(name).slice(0, 1))}</span>`;
  const bar = (right) => `<div class="cc-tb"><button class="cc-x" data-cc="close" aria-label="关闭">${ic('x', 16)}</button><b class="cc-tt">这局的频道</b>${right || '<span class="cc-sp"></span>'}</div>`;
  const moreBtn = '<button class="cc-x" data-cc="more" aria-label="更多">' + ic('more', 18) + '</button>';

  /* the connection dropped after the list was on screen: the list stays, one line says so (cleared by the next good read) */
  const offLine = () => M.offline ? '<p class="cc-off" role="status">网络未连接，这是断网前看到的 <button class="cc-u sm" data-cc="reread">重试</button></p>' : '';

  function inviteRows() {
    if (!M.invites.length) return '';
    return `<div class="cc-invs">${M.invites.map((v) => invPill(v, false)).join('')}</div>`;
  }
  function invPill(v, floating) {
    return `<div class="cc-inv${floating ? ' fl' : ''}" data-inv="${v.id}"><span class="cc-av ${v.c}" aria-hidden="true">${esc(v.n.slice(0, 1))}</span>
      <div class="cc-invt"><b>${esc(v.n)}邀请你一起玩</b><small>${v.mins} 分钟内有效</small></div>
      <div class="cc-bt"><button class="n" data-cc="decline" data-id="${v.id}" aria-label="不了">${ic('x', 18)}</button><button class="y" data-cc="accept" data-id="${v.id}" aria-label="接受">${ic('check', 18)}</button></div></div>`;
  }

  function orbit(list) {
    return `<div class="cc-orb"><div class="cc-cc" style="background-image:url(${A}cat0.png)"></div>${list.map((p, i) => {
      const [x, y] = SLOTS[i % SLOTS.length];
      return `<button class="cc-fc${M.sel === p.ref ? ' on' : ''}" style="left:calc(50% + ${x}px);top:${170 + y}px;animation-delay:${-1.2 * i}s" data-cc="pick" data-ref="${p.ref}" aria-label="${esc(p.n)}，${REL[p.r]}">${av(p.n, p.c)}<small>${esc(p.n)}</small></button>`;
    }).join('')}</div>`;
  }

  function inviteBtn(p) {
    if (p.inv === 'UNAVAILABLE') return '';
    const s = M.sent[p.ref];
    if (s === 'sent') return `<div class="cc-btn sent" aria-live="polite">已邀请 · 10 分钟内有效</div>`;
    if (s === 'expired') return `<button class="cc-btn" data-cc="invite" data-ref="${p.ref}">再邀请一次</button>`;
    return `<button class="cc-btn" data-cc="invite" data-ref="${p.ref}" aria-label="邀请${esc(p.n)}一起玩">邀请一起玩</button>`;
  }

  function selCard(list) {
    const p = list.find((x) => x.ref === M.sel);
    if (!p) return '<div class="cc-hint">点一个人，再邀请</div>';
    const s = M.sent[p.ref];
    return `<div class="cc-sel"><div class="r">${av(p.n, p.c)}<div><b>${esc(p.n)}</b><small>${REL[p.r]}${s === 'expired' ? ' · 已过期' : ''}</small></div>
      ${s === 'sent' ? `<button class="cc-u" data-cc="withdraw" data-ref="${p.ref}">撤回</button>` : ''}
      <button class="cc-x sm" data-cc="person" data-ref="${p.ref}" aria-label="更多">${ic('more', 16)}</button></div>${inviteBtn(p)}</div>`;
  }

  const visSwitch = () => `<label class="cc-vis">别人看得到我<button class="cc-sw${M.visible ? ' on' : ''}" role="switch" aria-checked="${M.visible}" data-cc="vis" aria-label="别人看得到我"></button></label>`;

  function seatsOrbit(team, pose, mates) {
    const count = team ? team.count : 1;
    const out = [];
    for (let i = 0; i < 4; i++) {
      const [x, y] = SEATS[i];
      const pos = `left:calc(50% + ${x}px);top:${145 + y}px`;
      if (i === 0) out.push(`<div class="cc-fc still" style="${pos}">${av('我', '', 'me')}</div>`);
      else if (i < count) { const m = mates[i - 1]; out.push(m
        ? `<button class="cc-fc" style="${pos};animation-delay:${-1.7 * i}s" data-cc="person" data-ref="${m.ref}" aria-label="${esc(m.n)}，队友">${av(m.n, m.c)}<small>${esc(m.n)}</small></button>`
        : `<div class="cc-fc" style="${pos};animation-delay:${-1.7 * i}s" aria-label="队友">${av('', 'c')}</div>`); }
      else out.push(`<div class="cc-fc still e" style="${pos}" aria-label="空位"><span class="cc-av">${ic('plus', 22)}</span></div>`);
    }
    return `<div class="cc-orb seats"><div class="cc-cc" style="background-image:url(${A}cat${pose}.png)"></div>${out.join('')}</div>`;
  }

  function codeCard(code) {
    return `<div class="cc-cod"><small>邀请码</small><b aria-label="${[...code].join(' ')}">${code}</b></div>`;
  }

  function joinCard() {
    return `<div class="cc-join" role="dialog" aria-label="我有邀请码"><b>我有邀请码</b><input class="cc-in" data-cc-in maxlength="20" autocomplete="off" autocapitalize="characters" spellcheck="false" placeholder="10 位邀请码" aria-label="10 位邀请码">
      ${M.codeErr ? '<p class="cc-err" role="alert">这个邀请码用不了</p>' : ''}
      <div class="cc-row"><button class="cc-btn grey" data-cc="join-cancel">取消</button><button class="cc-btn" data-cc="join">加入</button></div></div>`;
  }

  /* an alert with its own action, for the questions whose answer changes this page (拉黑, 离开队伍, accept while in a team) */
  function confirmCard() {
    const c = M.confirm;
    if (!c) return '';
    return `<div class="cc-shd"></div><div class="cc-alert" role="alertdialog" aria-modal="true" aria-label="${esc(c.title)}"><b>${esc(c.title)}</b>${c.msg ? `<p>${esc(c.msg)}</p>` : ''}
      <div class="cc-row"><button class="cc-btn grey" data-cc="confirm-no">取消</button><button class="cc-btn danger" data-cc="confirm-yes">${esc(c.ok)}</button></div></div>`;
  }

  /* long press or ⋯ on a person: 拉黑, 举报. 查看资料 is left out: a personRef is not a member id */
  function menuCard() {
    const p = M.menu && PEOPLE.find((x) => x.ref === M.menu);
    if (!p) return '';
    return `<div class="cc-shd" data-cc="menu-close"></div><div class="cc-menu" role="menu" aria-label="${esc(p.n)}"><div class="h">${av(p.n, p.c)}<b>${esc(p.n)}</b></div>
      <button class="cc-mi danger" role="menuitem" data-cc="menu-block">拉黑</button><button class="cc-mi" role="menuitem" data-cc="menu-report">举报</button><button class="cc-mi strong" data-cc="menu-close">取消</button></div>`;
  }

  /* ⋯ in a team: 发给朋友 (leader, room left, the code is no longer on screen) and 离开队伍 */
  function moreCard() {
    if (!M.more || !M.team) return '';
    const t = M.team;
    return `<div class="cc-shd" data-cc="menu-close"></div><div class="cc-menu" role="menu" aria-label="更多">${t.leader && t.count > 1 && t.count < 4 ? '<button class="cc-mi top" role="menuitem" data-cc="team-share">发给朋友</button>' : ''}<button class="cc-mi danger last" role="menuitem" data-cc="team-leave">离开队伍</button><button class="cc-mi strong" data-cc="menu-close">取消</button></div>`;
  }

  function view() {
    return body() + menuCard() + moreCard() + confirmCard();
  }

  function body() {
    const list = people();
    if (M.view === 'game') return gameView();
    if (M.view === 'team') {
      const t = M.team;
      const mates = PEOPLE.filter((p) => p.ref === 's' || p.ref === 'm');
      const also = list.filter((p) => !mates.includes(p));
      const h = Math.floor(t.mins / 60), mm = t.mins % 60;
      return bar(moreBtn) + `<div class="cc-scroll"><div class="cc-big"><h4>我们队</h4><p>${t.count} / 4 · 还剩 ${h ? `${h} 小时 ${mm} 分` : `${mm} 分钟`}</p></div>${inviteRows()}
        ${seatsOrbit(t, 1, mates)}
        ${t.leader && t.count < 4 && t.count === 1 ? codeCard(t.code) : ''}
        ${also.length ? `<div class="cc-also"><h6>也在这局</h6><div class="l">${also.map((p) => `<div class="cc-af"><button class="cc-afb" data-cc="person" data-ref="${p.ref}" aria-label="${esc(p.n)}">${av(p.n, p.c)}</button>${p.inv === 'CAN_INVITE' && t.count < 4 && !M.sent[p.ref] ? `<button class="cc-plus" data-cc="invite" data-ref="${p.ref}" aria-label="邀请${esc(p.n)}">${ic('plus', 14)}</button>` : ''}<span>${esc(p.n)}</span>${M.sent[p.ref] === 'sent' ? '<em>已邀请</em>' : ''}</div>`).join('')}</div></div>` : ''}
        </div><div class="cc-btm">${t.leader && t.count === 1 ? '<button class="cc-btn" data-cc="share">发给朋友</button>' : ''}${t.count > 1 || !t.leader ? '<button class="cc-btn" data-cc="chat">去聊天</button>' : ''}</div>`;
    }
    if (M.view === 'alone' || !list.length) {
      return bar(moreBtn) + `<div class="cc-scroll"><div class="cc-big"><h4>现在只有你</h4><p>叫上最多 3 个朋友</p></div>${inviteRows()}${seatsOrbit(null, 3, [])}</div>
        <div class="cc-btm"><button class="cc-btn" data-cc="create">创建队伍</button><button class="cc-tbtn" data-cc="have-code">我有邀请码</button></div>${M.joinCode ? '<div class="cc-shd"></div>' + joinCard() : ''}`;
    }
    if (M.view === 'list') {
      return bar(moreBtn) + `<div class="cc-scroll"><div class="cc-big"><h4>也在这局</h4><p>${list.length} 人</p></div>${inviteRows()}<ul class="cc-list">${list.map((p) => `<li>${av(p.n, p.c)}<div><b>${esc(p.n)}</b><small>${REL[p.r]}</small></div>${M.sent[p.ref] === 'sent' ? '<span class="cc-sm">已邀请</span><button class="cc-u" data-cc="withdraw" data-ref="' + p.ref + '">撤回</button>' : (p.inv === 'CAN_INVITE' ? `<button class="cc-btn sm" data-cc="invite" data-ref="${p.ref}" aria-label="邀请${esc(p.n)}一起玩">邀请</button>` : '')}<button class="cc-x sm" data-cc="person" data-ref="${p.ref}" aria-label="更多">${ic('more', 16)}</button></li>`).join('')}</ul></div>
        <div class="cc-btm">${visSwitch()}</div>`;
    }
    return bar(moreBtn) + `<div class="cc-scroll"><div class="cc-big"><h4>也在这局</h4><p>${list.length} 人</p></div>${offLine()}${inviteRows()}${orbit(list)}</div>
      <div class="cc-btm">${selCard(list)}${visSwitch()}</div>${!M.asked ? ask() : ''}`;
  }

  function ask() {
    return `<div class="cc-shd blur"></div><div class="cc-mdl" role="dialog" aria-modal="true" aria-label="让这局里的人看到你？">${av('我', '', 'me big')}<div class="n">小满</div><h4>让这局里的人<br>看到你？</h4><p>只有头像和昵称，随时能关。</p>
      <button class="cc-btn" data-cc="ask-yes">让他们看到我</button><button class="cc-btn grey" data-cc="ask-no">先不用</button></div>`;
  }

  /* C4: the pill lies under the bar over all three screens of the game; here over Story */
  function gameView() {
    const badge = M.invites.length;
    return `<div class="cc-game"><div class="cc-gtb"><button class="cc-x" data-back aria-label="关闭">${ic('x', 16)}</button>
      <div class="cc-seg" role="tablist" aria-label="屏幕"><i></i><span role="tab">消息</span><span role="tab" aria-selected="true">故事</span><span role="tab">宠物</span></div>
      <button class="cc-x cc-ch" data-cc="open" aria-label="这局的频道${badge ? '，' + badge : ''}">${ic('people', 18)}${badge && !M.pill ? `<u>${badge}</u>` : ''}</button></div>
      <div class="cc-stg"></div>
      ${M.pill && M.invites[0] ? invPill(M.invites[0], true) : ''}
      ${M.accepted ? `<div class="cc-inv fl ok" role="status"><span class="cc-av me">${ic('check', 18)}</span><div class="cc-invt"><b>你在${esc(M.accepted)}的队里了</b><small>故事停在刚才的地方</small></div></div>` : ''}</div>`;
  }

  function states(state) {
    const box = (icon, title, detail, btn, on) => bar() + `<div class="cc-state">${ic(icon, 40)}<b>${title}</b>${detail ? `<p>${detail}</p>` : ''}${btn ? `<button class="cc-btn" ${on}>${btn}</button>` : ''}</div>`;
    if (state === 'loading') return bar() + `<div class="cc-scroll"><div class="cc-big"><h4 class="sk w1"></h4><p class="sk w2"></p></div><div class="cc-orb"><div class="cc-cc dim" style="background-image:url(${A}cat0.png)"></div>${SLOTS.slice(0, 4).map(([x, y]) => `<span class="cc-fc still sk-av" style="left:calc(50% + ${x}px);top:${170 + y}px"></span>`).join('')}</div><p class="cc-load" role="status">正在看谁也在这局</p></div>`;
    if (state === 'error') return box('warn', '没读出来', '稍后再试', '重试', 'data-busy data-busy-then=\'{"state":"normal"}\'');
    if (state === 'offline') return box('wifi', '网络未连接', '上次看到的人可能已经走了，所以先不显示。', '重试', 'data-busy data-busy-then=\'{"state":"normal"}\'');
    if (state === 'signed-out') return box('person', '登录后才能一起玩', '看谁也在这局、组队和邀请，都要先登录。登录后回到这里。', '登录', 'data-push="login"');
    return null;
  }

  function draw(root) {
    const host = root.querySelector('[data-cc-root]');
    if (host) host.innerHTML = view();
  }

  function bind(root, ctx) {
    const host = root.querySelector('[data-cc-root]');
    if (!host) return;
    let pillTimer = null;
    const armPill = () => { clearTimeout(pillTimer); if (M.pill) pillTimer = setTimeout(() => { if (!host.isConnected || !M) return; M.pill = false; draw(root); }, 8000); };
    armPill();
    const haptic = (k) => { if (P.haptic) P.haptic(k || 'light'); };
    const person = (ref) => PEOPLE.find((p) => p.ref === ref);
    const openPerson = (ref) => { M.menu = ref; draw(root); };
    const report = () => P.openActionSheet({ title: '举报原因', items: ['骚扰或辱骂', '广告或引流', '色情低俗', '冒充他人', '其他'].map((t) => ({ t, toast: '已收到举报，我们会处理' })) });
    const share = () => P.openActionSheet({ title: '发给朋友', msg: `来城瘾和我一起玩「城市定向」，邀请码 ${M.team.code}`, items: [{ t: '微信', toast: '已打开系统分享' }, { t: '信息', toast: '已打开系统分享' }, { t: '拷贝', toast: '已拷贝' }] });
    const ask2 = (title, msg, ok, act) => { M.confirm = { title, msg, ok, act }; draw(root); };
    const askBlock = (p) => ask2(`拉黑${p.n}？`, '拉黑后，你们两边都看不到对方。', '拉黑', () => {
      M.gone[p.ref] = 1; if (M.sel === p.ref) M.sel = null; delete M.sent[p.ref]; P.toast('已拉黑');
    });
    host.addEventListener('click', (e) => {
      const b = e.target.closest('[data-cc]');
      if (!b) return;
      const k = b.dataset.cc, ref = b.dataset.ref;
      if (k === 'close') { P.nav.pop(); return; }
      if (k === 'reread') { b.classList.add('busy'); setTimeout(() => { M.offline = false; draw(root); }, 600); return; }
      if (k === 'pick') { M.sel = ref; draw(root); return; }
      if (k === 'invite') { M.sent[ref] = 'sent'; haptic(); draw(root); P.toast('已邀请，10 分钟内有效'); return; }
      if (k === 'withdraw') { delete M.sent[ref]; draw(root); return; }
      if (k === 'vis') { M.visible = !M.visible; draw(root); P.toast(M.visible ? '别人看得到你了' : '别人看不到你了'); return; }
      if (k === 'ask-yes' || k === 'ask-no') { M.asked = true; M.visible = k === 'ask-yes'; draw(root); return; }
      if (k === 'person') { openPerson(ref); return; }
      if (k === 'menu-close') { M.menu = null; M.more = false; draw(root); return; }
      if (k === 'team-share') { M.more = false; draw(root); share(); return; }
      if (k === 'team-leave') { M.more = false; const t = M.team;
        ask2('离开队伍？', t.leader ? '你是队长，你离开后队伍就结束了，大家都会离开。' : '离开后不能再用原来的邀请码回来。队长离开时队伍也会结束。', '离开', () => { M.team = null; M.view = 'alone'; P.toast('已离开队伍'); }); return; }
      if (k === 'menu-block') { const p = person(M.menu); M.menu = null; askBlock(p); return; }
      if (k === 'menu-report') { M.menu = null; draw(root); report(); return; }
      if (k === 'confirm-no') { M.confirm = null; draw(root); return; }
      if (k === 'confirm-yes') { const a = M.confirm && M.confirm.act; M.confirm = null; if (a) a(); draw(root); return; }
      if (k === 'create') { b.classList.add('busy'); setTimeout(() => { M.team = { leader: true, count: 1, code: '7K2M9QX4HB', mins: 120 }; M.view = 'team'; haptic(); draw(root); }, 600); return; }
      if (k === 'have-code') { M.joinCode = true; M.codeErr = false; draw(root); const i = host.querySelector('[data-cc-in]'); if (i) i.focus(); return; }
      if (k === 'join-cancel') { M.joinCode = false; draw(root); return; }
      if (k === 'join') {
        const i = host.querySelector('[data-cc-in]'); const code = normCode(i && i.value);
        if (!code) { M.codeErr = true; const v = i ? i.value : ''; draw(root); const j = host.querySelector('[data-cc-in]'); if (j) { j.value = v; j.focus(); } return; }
        M.joinCode = false; M.team = { leader: false, count: 2, code: null, mins: 90 }; M.view = 'team'; haptic(); draw(root); P.toast('你在队里了'); return;
      }
      if (k === 'share') { share(); return; }
      if (k === 'chat') { P.toast('去「消息」屏的队伍聊天'); return; }
      if (k === 'more') {
        const items = [];
        if (M.team) { M.more = true; draw(root); return; }
        else { items.push({ t: '创建队伍', toast: '点下面的「创建队伍」' }); items.push({ t: '我有邀请码', toast: '点下面的「我有邀请码」' }); }
        items.push({ t: M.visible ? '别人看得到我：开' : '别人看得到我：关', toast: '在「也在这局」底部可以随时改' });
        P.openActionSheet({ items });
        return;
      }
      if (k === 'open') { M.pill = false; M.view = M.team ? 'team' : 'people'; draw(root); return; }
      if (k === 'decline') { M.invites = M.invites.filter((v) => String(v.id) !== b.dataset.id); M.pill = false; haptic(); draw(root); return; }
      if (k === 'accept') {
        const v = M.invites.find((x) => String(x.id) === b.dataset.id);
        const go = () => { M.invites = M.invites.filter((x) => x !== v); M.pill = false; M.team = { leader: false, count: 3, code: null, mins: 100 }; haptic('success');
          if (M.view === 'game') { M.accepted = v.n; draw(root); setTimeout(() => { M.accepted = null; draw(root); }, 3000); } else { M.view = 'team'; draw(root); } };
        if (M.team) ask2('先离开现在的队伍？', '接受这个邀请要先离开现在的队伍。你是队长的话，队伍会结束。', '离开并加入', go);
        else go();
      }
    });
    host.addEventListener('keydown', (e) => { if (e.key === 'Enter' && e.target.matches('[data-cc-in]')) { const j = host.querySelector('[data-cc="join"]'); if (j) j.click(); } });
    // long press on a face = 拉黑 / 举报 (the same as its ⋯ button)
    let hold = null;
    host.addEventListener('pointerdown', (e) => { const f = e.target.closest('.cc-fc[data-ref],.cc-af,.cc-list li'); if (!f) return; const inner = f.querySelector('[data-ref]'); const ref = f.dataset.ref || (inner && inner.dataset.ref); if (!ref) return; hold = setTimeout(() => { openPerson(ref); hold = null; }, 550); });
    ['pointerup', 'pointercancel', 'pointerleave'].forEach((t) => host.addEventListener(t, () => { clearTimeout(hold); hold = null; }));

  }

  P.page({
    id: ID, title: '这局的频道', area: (P.pages && P.pages.orienteering && P.pages.orienteering.area) || '玩法', route: null,
    states: ['normal', 'ask', 'alone', 'invite', 'team', 'list', 'loading', 'error', 'offline', 'offline-kept', 'signed-out'],
    nav: false, large: false,
    render: ({ state }) => {
      const s = states(state);
      if (s) { M = null; return `<div class="cc-wrap">${s}</div>`; }
      if (!keep || !M) M = seed(state);
      keep = false;
      return `<div class="cc-wrap" data-cc-root>${view()}</div>`;
    },
    bind,
  });
  P.parents = P.parents || {};
  if (!Object.prototype.hasOwnProperty.call(P.parents, ID)) P.parents[ID] = 'orienteering';
  P.stateNames = P.stateNames || {};
  Object.entries({ ask: '第一次问（C1）', alone: '只有你（C3）', invite: '有人邀请你（C4）', team: '有队了（C5）', list: '旁白 / 大字号列表', 'offline-kept': '断网，列表保留' })
    .forEach(([k, v]) => { if (!P.stateNames[k]) P.stateNames[k] = v; });

  const EN = window.__EN = window.__EN || {};
  Object.entries({
    这局的频道: "This game's channel", 也在这局: 'Also in this game', 朋友: 'Friend', 同一个俱乐部: 'Same club', 也在玩这局: 'Playing this game too', 队友: 'Teammate',
    邀请一起玩: 'Invite to play', '已邀请 · 10 分钟内有效': 'Invited · valid for 10 min', 撤回: 'Withdraw', 已过期: 'Expired', 再邀请一次: 'Invite again',
    别人看得到我: 'Others can see me', '点一个人，再邀请': 'Tap a person, then invite', 现在只有你: 'Only you right now', '叫上最多 3 个朋友': 'Bring up to 3 friends',
    创建队伍: 'Start a team', 邀请码: 'Invite code', 发给朋友: 'Send to a friend', 我有邀请码: 'I have a code', '10 位邀请码': '10-character code', 加入: 'Join', 取消: 'Cancel',
    这个邀请码用不了: "This code doesn't work", 我们队: 'Our team', 去聊天: 'Go to chat', 离开队伍: 'Leave team', '离开队伍？': 'Leave the team?', 离开: 'Leave',
    '你是队长，你离开后队伍就结束了，大家都会离开。': 'You lead this team. When you leave, the team ends for everyone.',
    '离开后不能再用原来的邀请码回来。队长离开时队伍也会结束。': "You can't come back with the old code. The team also ends when its leader leaves.",
    让他们看到我: 'Let them see me', 先不用: 'Not now', '只有头像和昵称，随时能关。': 'Only your picture and nickname. You can turn it off any time.',
    '10 分钟内有效': 'Valid for 10 min', 接受: 'Accept', 不了: 'Decline', 故事停在刚才的地方: 'Your story waits where you left it',
    '先离开现在的队伍？': 'Leave your current team first?', 离开并加入: 'Leave and join', '接受这个邀请要先离开现在的队伍。你是队长的话，队伍会结束。': 'To accept, you leave your current team. If you lead it, the team ends.',
    拉黑: 'Block', 举报: 'Report', 举报原因: 'Reason for the report', '拉黑后，你们两边都看不到对方。': 'After blocking, neither of you sees the other.', 已拉黑: 'Blocked',
    骚扰或辱骂: 'Harassment', 广告或引流: 'Spam', 色情低俗: 'Sexual content', 冒充他人: 'Impersonation', 其他: 'Something else', '已收到举报，我们会处理': "Report received. We'll look into it",
    正在看谁也在这局: 'Looking for who else is in this game', 没读出来: "Couldn't load this", 稍后再试: 'Try again in a moment', 重试: 'Retry', 网络未连接: 'No connection',
    '上次看到的人可能已经走了，所以先不显示。': 'The people you saw last may have left, so they are not shown.', 登录后才能一起玩: 'Sign in to play together',
    '看谁也在这局、组队和邀请，都要先登录。登录后回到这里。': 'Sign in to see who is here, team up and invite. You come back here after.', 登录: 'Sign in',
    '已邀请，10 分钟内有效': 'Invited, valid for 10 min', 别人看得到你了: 'Others can see you now', 别人看不到你了: "Others can't see you now", 你在队里了: "You're in the team",
    已打开系统分享: 'Opened the share sheet', 已拷贝: 'Copied', '去「消息」屏的队伍聊天': 'Opens the team chat on the Messages screen', 消息: 'Messages', 故事: 'Story', 宠物: 'Pet', 关闭: 'Close', 更多: 'More', 空位: 'Open seat', 已邀请: 'Invited', 邀请: 'Invite',
    '第一次问（C1）': 'Asked once (C1)', '只有你（C3）': 'Only you (C3)', '有人邀请你（C4）': 'An invite (C4)', '有队了（C5）': 'In a team (C5)', '旁白 / 大字号列表': 'VoiceOver / large text list', '断网，列表保留': 'Offline, list kept', '网络未连接，这是断网前看到的': 'No connection. This is what you saw before it dropped',
  }).forEach(([k, v]) => { if (!EN[k]) EN[k] = v; });

  const css = `
${S}{background:#000;color:#fff}
${S} .cc-wrap{position:relative;min-height:100%;background:#000;color:#fff;font-size:15px;display:flex;flex-direction:column}
${S} .cc-i{fill:none;stroke:currentColor;stroke-width:2.2;stroke-linecap:round;stroke-linejoin:round}
${S} .cc-tb{position:sticky;top:0;z-index:20;display:grid;grid-template-columns:44px 1fr 44px;align-items:center;padding:54px 12px 4px;background:#000}
${S} .cc-tt{text-align:center;font-size:17px;font-weight:600}
${S} .cc-x{all:unset;cursor:pointer;width:44px;height:44px;display:flex;align-items:center;justify-content:center;position:relative}
${S} .cc-x:before{content:"";position:absolute;width:34px;height:34px;border-radius:50%;background:#1c1c1e;z-index:-1}
${S} .cc-x.sm:before{width:30px;height:30px;background:#2c2c2e}
${S} .cc-x{z-index:0}
${S} .cc-scroll{flex:1;padding-bottom:12px}
${S} .cc-big{padding:6px 20px 0}
${S} .cc-big h4{font-size:34px;font-weight:800;letter-spacing:-.02em;line-height:1.1;margin:0}
${S} .cc-big p{font-size:15px;color:#98989d;margin:3px 0 0;font-variant-numeric:tabular-nums}
${S} .cc-orb{position:relative;height:340px;margin-top:8px}
${S} .cc-orb.seats{height:290px}
${S} .cc-orb:before{content:"";position:absolute;left:50%;top:50%;width:300px;height:300px;margin:-150px;border-radius:50%;background:radial-gradient(circle,#2e2e31 0,#141416 48%,rgba(0,0,0,0) 72%)}
${S} .cc-cc{position:absolute;left:50%;top:50%;width:92px;height:109px;margin:-58px 0 0 -46px;background-size:contain;background-repeat:no-repeat;background-position:center;z-index:2}
${S} .cc-cc.dim{opacity:.4}
${S} .cc-av{border-radius:50%;background:linear-gradient(160deg,#6b6b70,#3a3a3c);display:flex;align-items:center;justify-content:center;font-weight:600;color:#fff;width:42px;height:42px;font-size:17px;flex:0 0 auto}
${S} .cc-av.b{background:linear-gradient(160deg,#8e8e93,#545458)}${S} .cc-av.c{background:linear-gradient(160deg,#55555a,#2a2a2d)}${S} .cc-av.d{background:linear-gradient(160deg,#a5a5aa,#6a6a70)}${S} .cc-av.me{background:#fff;color:#000}
${S} .cc-fc{all:unset;cursor:pointer;position:absolute;width:66px;height:66px;margin:-33px;z-index:3;animation:ccfl 5s ease-in-out infinite}
${S} .cc-fc.still{animation:none;cursor:default}
${S} .cc-fc .cc-av{width:66px;height:66px;font-size:25px;transition:transform .35s cubic-bezier(.2,.9,.3,1.2),box-shadow .2s}
${S} .cc-fc small{position:absolute;left:-20px;right:-20px;top:71px;text-align:center;font-size:13px;color:#d1d1d6;font-weight:500;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
${S} .cc-fc.on .cc-av{transform:scale(1.1);box-shadow:0 0 0 3px #000,0 0 0 6px #fff}
${S} .cc-fc.e .cc-av{background:none;border:1.5px dashed #636366;color:#98989d;box-sizing:border-box}
${S} .cc-fc:focus-visible .cc-av{box-shadow:0 0 0 3px #000,0 0 0 6px #0a84ff}
@keyframes ccfl{0%,100%{transform:translateY(0)}50%{transform:translateY(-6px)}}
${S} .cc-btm{position:sticky;bottom:0;z-index:10;padding:8px 16px 30px;background:linear-gradient(180deg,rgba(0,0,0,0),#000 18px);display:flex;flex-direction:column;gap:4px}
${S} .cc-btn{all:unset;box-sizing:border-box;cursor:pointer;min-height:52px;border-radius:26px;background:#fff;color:#000;font-weight:600;font-size:16px;display:flex;width:100%;align-items:center;justify-content:center;gap:6px;padding:0 18px;text-align:center;transition:transform .2s var(--spring,ease)}
${S} .cc-btn:active{transform:scale(.96)}
${S} .cc-btn.grey{background:#1c1c1e;color:#fff}
${S} .cc-btn.sent{background:#2c2c2e;color:#d1d1d6;cursor:default}
${S} .cc-btn.sm{min-height:44px;font-size:15px;padding:0 14px;width:auto}
${S} .cc-btn.busy{opacity:.6;pointer-events:none}
${S} .cc-tbtn{all:unset;cursor:pointer;min-height:44px;color:#fff;font-weight:600;font-size:15px;display:flex;align-items:center;justify-content:center}
${S} .cc-sel{background:#1c1c1e;border-radius:26px;padding:14px}
${S} .cc-sel .r{display:flex;align-items:center;gap:12px;margin-bottom:12px;padding:0 4px}
${S} .cc-sel b{font-size:17px;font-weight:600;display:block}
${S} .cc-sel small{font-size:13.5px;color:#98989d}
${S} .cc-sel .r>div{flex:1;min-width:0}
${S} .cc-u{all:unset;cursor:pointer;font-size:15px;font-weight:600;color:#fff;min-height:44px;min-width:44px;display:flex;align-items:center;justify-content:center}
${S} .cc-hint{color:#98989d;text-align:center;min-height:44px;display:flex;align-items:center;justify-content:center;font-size:14px}
${S} .cc-vis{display:flex;align-items:center;min-height:44px;padding:0 4px;font-size:15px}
${S} .cc-sw{all:unset;cursor:pointer;margin-left:auto;width:51px;height:31px;border-radius:16px;background:#39393d;position:relative;flex:0 0 auto;transition:background .2s}
${S} .cc-sw:after{content:"";position:absolute;left:2px;top:2px;width:27px;height:27px;border-radius:50%;background:#fff;transition:transform .28s cubic-bezier(.2,.9,.25,1.1)}
${S} .cc-sw.on{background:#fff}${S} .cc-sw.on:after{transform:translateX(20px);background:#000}
${S} .cc-cod{margin:4px 16px 0;background:#1c1c1e;border-radius:26px;padding:18px 18px 16px;text-align:center}
${S} .cc-cod small{font-size:13.5px;color:#98989d}
${S} .cc-cod b{display:block;font-size:31px;font-weight:700;letter-spacing:.05em;font-variant-numeric:tabular-nums;margin:6px 0 2px;font-family:"SF Mono",ui-monospace,Menlo,monospace;user-select:all;word-break:break-all}
${S} .cc-also{padding:16px 20px 0}
${S} .cc-also h6{font-size:17px;font-weight:700;margin:0 0 10px}
${S} .cc-also .l{display:flex;flex-wrap:wrap;gap:22px}
${S} .cc-af{position:relative;display:flex;flex-direction:column;align-items:center;font-size:12.5px;color:#d1d1d6;width:56px}
${S} .cc-af .cc-av{width:50px;height:50px;font-size:19px;margin-bottom:5px}
${S} .cc-af em{font-style:normal;font-size:11px;color:#98989d}
${S} .cc-plus{all:unset;cursor:pointer;position:absolute;right:-24px;top:24px;z-index:2;width:44px;height:44px;display:flex;align-items:center;justify-content:center}
${S} .cc-plus:before{content:"";position:absolute;width:20px;height:20px;border-radius:50%;background:#fff}
${S} .cc-plus .cc-i{position:relative;color:#000;stroke-width:3}
${S} .cc-list{list-style:none;margin:14px 0 0;padding:0 20px}
${S} .cc-list li{display:flex;align-items:center;gap:12px;padding:8px 0;border-bottom:.5px solid #2c2c2e}
${S} .cc-list li>div{flex:1;min-width:0}
${S} .cc-list b{display:block;font-size:17px}${S} .cc-list small{color:#98989d;font-size:14px}
${S} .cc-sm{color:#98989d;font-size:14px}
${S} .cc-invs{padding:14px 12px 0;display:flex;flex-direction:column;gap:8px}
${S} .cc-inv{min-height:66px;box-sizing:border-box;border-radius:33px;background:#2c2c2e;display:flex;align-items:center;gap:11px;padding:9px 8px 9px 11px}
${S} .cc-inv.fl{position:absolute;left:12px;right:12px;top:104px;z-index:22;box-shadow:0 16px 40px rgba(0,0,0,.7);animation:ccin .45s cubic-bezier(.3,.9,.3,1)}
${S} .cc-inv .cc-av{width:44px;height:44px;font-size:18px}
${S} .cc-invt{flex:1;min-width:0}
${S} .cc-invt b{font-size:15.5px;font-weight:600;display:block}
${S} .cc-invt small{font-size:13px;color:#b9b9be}
${S} .cc-bt{display:flex;gap:4px}
${S} .cc-bt button{all:unset;cursor:pointer;width:44px;height:44px;display:flex;align-items:center;justify-content:center;position:relative}
${S} .cc-bt button:before{content:"";position:absolute;width:40px;height:40px;border-radius:50%;background:#48484a}
${S} .cc-bt button.y:before{background:#fff}
${S} .cc-bt .cc-i{position:relative;stroke-width:2.4}${S} .cc-bt .y .cc-i{color:#000}
@keyframes ccin{from{transform:translateY(-120px);opacity:0}to{transform:none;opacity:1}}
${S} .cc-shd{position:absolute;inset:0;background:rgba(0,0,0,.62);z-index:30}
${S} .cc-shd.blur{-webkit-backdrop-filter:blur(3px);backdrop-filter:blur(3px)}
${S} .cc-mdl{position:absolute;left:16px;right:16px;top:178px;background:#1c1c1e;border-radius:34px;z-index:31;padding:26px 18px 18px;text-align:center;box-shadow:0 30px 80px rgba(0,0,0,.7);display:flex;flex-direction:column;align-items:stretch}
${S} .cc-mdl .cc-av.big{width:84px;height:84px;font-size:32px;margin:0 auto;box-shadow:0 0 0 5px #1c1c1e,0 0 0 7px #636366}
${S} .cc-mdl .n{font-size:15px;color:#d1d1d6;margin-top:14px;font-weight:600}
${S} .cc-mdl h4{font-size:24px;font-weight:700;letter-spacing:-.01em;line-height:1.22;margin:18px 8px 8px}
${S} .cc-mdl p{font-size:15px;color:#a1a1a6;margin:0 0 20px;line-height:1.45}
${S} .cc-mdl .grey{background:#2c2c2e;margin-top:10px}
${S} .cc-join{position:absolute;left:16px;right:16px;top:200px;z-index:31;background:#1c1c1e;border-radius:26px;padding:20px 16px 16px;display:flex;flex-direction:column;gap:12px}
${S} .cc-join b{font-size:17px;text-align:center}
${S} .cc-in{all:unset;box-sizing:border-box;height:52px;border-radius:14px;background:#2c2c2e;padding:0 14px;font-size:20px;letter-spacing:.08em;font-family:"SF Mono",ui-monospace,Menlo,monospace;text-transform:uppercase;color:#fff}
${S} .cc-err{color:#ff453a;font-size:14px;margin:-4px 4px 0}
${S} .cc-row{display:grid;grid-template-columns:1fr 1fr;gap:10px}
${S} .cc-state{flex:1;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:10px;padding:0 32px 80px;text-align:center;color:#d1d1d6}
${S} .cc-state b{font-size:20px;color:#fff}${S} .cc-state p{margin:0 0 10px;color:#98989d;line-height:1.45}
${S} .cc-state .cc-btn{align-self:stretch}
${S} .cc-load{text-align:center;color:#98989d;font-size:14px}
${S} .sk{background:#1c1c1e;border-radius:8px;height:36px;animation:ccsk 1.4s ease-in-out infinite}${S} .sk.w1{width:60%}${S} .sk.w2{width:30%;height:16px;margin-top:8px}
${S} .sk-av{border-radius:50%;background:#1c1c1e;animation:ccsk 1.4s ease-in-out infinite}
@keyframes ccsk{0%,100%{opacity:1}50%{opacity:.45}}
${S} .cc-alert{position:absolute;left:28px;right:28px;top:250px;z-index:33;background:#2c2c2e;border-radius:26px;padding:20px 16px 16px;text-align:center;display:flex;flex-direction:column;gap:8px}
${S} .cc-alert b{font-size:17px}${S} .cc-alert p{margin:0 0 8px;color:#d1d1d6;font-size:14px;line-height:1.4}
${S} .cc-btn.danger{background:#fff;color:#ff453a}
${S} .cc-menu{position:absolute;left:8px;right:8px;bottom:30px;z-index:32;display:flex;flex-direction:column;gap:2px;animation:ccup .35s cubic-bezier(.3,.9,.3,1)}
${S} .cc-menu .h{display:flex;align-items:center;gap:10px;background:#2c2c2e;border-radius:18px 18px 4px 4px;padding:12px 16px}
${S} .cc-mi{all:unset;cursor:pointer;min-height:56px;background:#2c2c2e;display:flex;align-items:center;justify-content:center;font-size:18px;color:#fff}
${S} .cc-mi.danger{color:#ff453a}${S} .cc-mi:nth-of-type(2),${S} .cc-mi.last{border-radius:4px 4px 18px 18px}${S} .cc-mi.top{border-radius:18px 18px 4px 4px}${S} .cc-mi.top+.cc-mi.last{border-radius:4px 4px 18px 18px}${S} .cc-mi.last:first-child{border-radius:18px}
${S} .cc-mi.strong{margin-top:8px;border-radius:18px;font-weight:600}
@keyframes ccup{from{transform:translateY(40px);opacity:0}to{transform:none;opacity:1}}
${S} .cc-off{margin:8px 20px 0;color:#d1d1d6;font-size:13px;display:flex;align-items:center;gap:6px}
${S} .cc-u.sm{font-size:13px;min-height:44px;min-width:44px}
${S} .cc-afb{all:unset;cursor:pointer;display:flex;min-width:50px;min-height:50px;border-radius:50%}
${S} .cc-afb:focus-visible{box-shadow:0 0 0 3px #0a84ff}
/* C4: over the game */
${S} .cc-game{position:relative;flex:1;min-height:760px;background:#0b0b0e;overflow:hidden}
${S} .cc-gtb{position:absolute;left:0;right:0;top:0;z-index:20;display:flex;align-items:center;justify-content:space-between;padding:54px 10px 6px;background:#161618}
${S} .cc-seg{display:flex;position:relative;width:192px;height:36px;border-radius:18px;background:rgba(118,118,128,.26);padding:3px;box-sizing:border-box;font-size:14px;font-weight:600}
${S} .cc-seg i{position:absolute;left:65px;top:3px;width:62px;height:30px;border-radius:15px;background:#5b5b60}
${S} .cc-seg span{flex:1;z-index:1;display:flex;align-items:center;justify-content:center}
${S} .cc-ch u{position:absolute;right:2px;top:2px;min-width:17px;height:17px;border-radius:9px;background:#fff;color:#000;font-size:11px;font-weight:700;text-decoration:none;display:flex;align-items:center;justify-content:center;padding:0 4px;box-sizing:border-box}
${S} .cc-stg{position:absolute;left:0;right:0;top:100px;bottom:0;background:url(${A}story.jpg) top center/100% auto no-repeat}
${S} .cc-inv.ok .cc-av.me .cc-i{color:#000}
@media (prefers-reduced-motion:reduce){${S} .cc-menu,${S} .cc-fc,${S} .cc-inv.fl,${S} .sk,${S} .sk-av{animation:none}${S} .cc-fc .cc-av,${S} .cc-sw:after{transition:none}}
.reduce-motion ${S} .cc-fc,.reduce-motion ${S} .cc-inv.fl,.reduce-motion ${S} .sk{animation:none}
`;
  const st = document.createElement('style'); st.dataset.cc = ID; st.textContent = css; document.head.appendChild(st);
})(window.Proto);
