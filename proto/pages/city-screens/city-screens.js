/* city-screens · 消息 · 故事 · 宠物 (City Orienteering as three screens; ui-1 12-22, phones A1 A2 in design/ui1-1222
   ui1-citygame, lane city-messages). Opens on Story. Story is the owner's finished page in a frame, unchanged
   (games/world, read only). Messages and Pet swipe anywhere; Story only from its 16 pt edges, so the game's maps,
   dice, pictures and pet keep their drags. The bar does not move between screens: Close leading, the segmented
   control in the middle, the channel button trailing (only while the channel is available).
   Messages (this lane): in a team the strip (faces, 我们队 · 3 人, time left; opens the channel), the team's own chat
   and the quick phrases the server's catalogue returns, sent to the whole team; chips wrap, no sideways row.
   No team: 还没有队伍 + 找人一起玩. Switch off: only the recent conversations; a tap opens im-chat. Signed out: sign in.
   Pet: lane city-pet's page (`city-pet`, mounted through Proto.cityPet). Channel: lane city-channel's page
   (`city-channel`), opened as a full-height sheet when it is registered; until then the framework says it is missing.
   Native: App/CheinCityScreens.swift, App/CheinCityMessages*.swift (#763). */
(function (P) {
  'use strict';
  const esc = P.esc; const I = P.icon;
  const t = (zh) => (P.t ? P.t(zh) : zh);
  const W = () => (document.querySelector('.csx') || {}).clientWidth || 390;

  const SCREENS = ['消息', '故事', '宠物'];
  const GAME = 'games/world/index.html?v=30';
  // sample team (prototype only): the server's count, and only the faces the presence answer returned
  const TEAM = { count: 3, faces: [['树', ''], ['木', 'b'], ['我', 'me']], minutes: 102 };
  const CHAT = [
    { sys: '木木 加入了队伍' },
    { who: '阿树', av: '树', c: '', text: '我到路口了，慢慢来。' },
    { me: true, text: '还有五分钟，等我一起读。' },
    { who: '木木', av: '木', c: 'b', text: '好，我先去买水。' },
    { sig: '阿树 送给你一颗感谢星' },
  ];
  const PHRASES = ['准备好了', '等我一下', '我到了', '需要帮忙'];
  const RECENT = [
    { id: 4101, name: '阿树', at: 25, unread: 2 },
    { id: 4102, name: '周末城市散步群', at: 180, unread: 0 },
    { id: 4103, name: '城瘾小助手', at: 1440, unread: 0 },
  ];
  // per visit (prototype memory): the draft and the sent lines survive Story and back
  const V = { draft: '', sent: [], screen: 1 };

  const CSS = `
.csx{position:absolute;inset:0;overflow:hidden;background:#000;color:#fff}
.csx-bar{position:absolute;left:0;right:0;top:0;z-index:20;display:grid;grid-template-columns:44px 1fr 44px;align-items:center;padding:54px 12px 0;pointer-events:none}
.csx-bar>*{pointer-events:auto}
.csx-x,.csx-ch{width:44px;height:44px;border:0;background:none;color:#fff;display:grid;place-items:center;cursor:pointer;position:relative;padding:0}
.csx-x i,.csx-ch i{width:34px;height:34px;border-radius:50%;background:#1c1c1e;display:grid;place-items:center}
.csx-ch u{position:absolute;right:2px;top:2px;min-width:17px;height:17px;border-radius:9px;background:#fff;color:#000;font:700 11px/17px var(--sys);text-decoration:none;padding:0 4px;text-align:center}
.csx-ch svg{width:20px;height:20px;stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round}
.csx-sg{justify-self:center;display:flex;position:relative;width:210px;height:36px;border-radius:18px;background:rgba(118,118,128,.26);padding:3px;font:600 14px var(--sys)}
.csx-sg i{position:absolute;left:3px;top:3px;width:calc((100% - 6px)/3);height:30px;border-radius:15px;background:#5b5b60;transition:transform .42s cubic-bezier(.2,.9,.25,1)}
.csx-sg button{flex:1;z-index:1;border:0;background:none;color:#fff;font:inherit;cursor:pointer;min-height:30px}
.csx-pgr{position:absolute;inset:0;overflow:hidden;touch-action:pan-y}
.csx-tk{position:absolute;top:0;bottom:0;left:0;display:flex;transition:transform .42s cubic-bezier(.2,.9,.25,1)}
.reduce-motion .csx-tk,.reduce-motion .csx-sg i{transition:none!important}
@media(prefers-reduced-motion:reduce){.csx-tk,.csx-sg i{transition:none!important}}
.csx-pg{height:100%;position:relative;overflow:hidden;flex:0 0 auto}
.csx-story{position:absolute;left:0;right:0;top:104px;bottom:0;background:#0b0b0e}
.csx-story iframe{width:100%;height:100%;border:0;display:block}
.csx-edge{position:absolute;top:104px;bottom:0;width:16px;z-index:4}.csx-edge.l{left:0}.csx-edge.r{right:0}
.csx-paused{position:absolute;left:50%;top:112px;transform:translateX(-50%);z-index:5;font:500 12px var(--sys);color:#98989d;background:rgba(0,0,0,.6);border-radius:10px;padding:3px 10px;display:none}
.csx-notice{position:absolute;left:0;right:0;top:104px;z-index:19;pointer-events:none}.csx-notice>*{pointer-events:auto}
/* messages */
.csm{position:absolute;inset:0;display:flex;flex-direction:column;padding-top:104px}
.csm-tmh{display:flex;align-items:center;gap:12px;padding:6px 16px 8px;min-height:44px;border:0;background:none;color:#fff;text-align:left;width:100%;font:inherit;cursor:pointer}
.csm-tmh.plain{cursor:default}
.csm-stk{display:flex;flex:none}.csm-stk .av{margin-right:-5px;box-shadow:0 0 0 2.5px #000}
.csm .av{border-radius:50%;background:linear-gradient(160deg,#6b6b70,#3a3a3c);display:flex;align-items:center;justify-content:center;font-weight:600;color:#fff;width:30px;height:30px;font-size:13px;flex:0 0 auto}
.csm .av.b{background:linear-gradient(160deg,#8e8e93,#545458)}.csm .av.me{background:#fff;color:#000}.csm .av.lg{width:40px;height:40px;font-size:16px}
.csm-tmh b{font-size:16px;font-weight:700;display:block}.csm-tmh small{font-size:13px;color:#98989d;display:block;font-variant-numeric:tabular-nums}
.csm-tmh .chev{margin-left:auto;color:#636366}
.csm-cht{flex:1;min-height:0;overflow-y:auto;padding:6px 14px 8px;display:flex;flex-direction:column;gap:6px;scrollbar-width:none}
.csm-cht>:first-child{margin-top:auto}
.csm-cht .sys{align-self:center;font-size:12.5px;color:#98989d;padding:6px 0}
.csm-cht .m{display:flex;gap:8px;align-items:flex-end;max-width:82%}.csm-cht .m p{margin:0;background:#232326;border-radius:20px;padding:10px 14px;font-size:16px;line-height:1.35;word-break:break-word}
.csm-cht .m.me{align-self:flex-end}.csm-cht .m.me p{background:#fff;color:#000}
.csm-cht .nm{font-size:12px;color:#98989d;margin:6px 0 -2px 38px}
.csm-cht .sig{align-self:flex-start;margin-left:38px;display:flex;align-items:center;gap:8px;border:1px solid #323236;border-radius:18px;padding:8px 13px;font-size:14px}
.csm-qk{padding:0 14px 6px}
.csm-qk small{display:block;font-size:12px;color:#98989d;margin:0 0 2px}
.csm-qk .row2{display:flex;flex-wrap:wrap;gap:0 8px}
.csm-qk button{min-height:44px;border:0;background:none;padding:4px 0;color:#fff;font:500 14px var(--sys);cursor:pointer}
.csm-qk button span{display:inline-flex;align-items:center;min-height:36px;padding:0 14px;border-radius:18px;background:#1c1c1e}
.csm-qk button:active span{background:#3a3a3c}
.csm-qk button[disabled]{opacity:.5}
.csm-qk .fail{font-size:12.5px;color:#98989d;margin-top:2px}
.csm-cmp{margin:0 14px calc(26px + env(safe-area-inset-bottom));min-height:44px;border-radius:22px;background:#1c1c1e;display:flex;align-items:center;padding:0 6px 0 16px;gap:6px}
.csm-cmp input{flex:1;min-width:0;background:none;border:0;color:#fff;font:16px var(--sys);outline:none;min-height:44px}
.csm-cmp input::placeholder{color:#98989d}
.csm-cmp button{width:44px;height:44px;border:0;background:none;display:grid;place-items:center;cursor:pointer;padding:0}
.csm-cmp button i{width:32px;height:32px;border-radius:50%;background:#3a3a3c;display:grid;place-items:center;color:#fff}
.csm-cmp button svg{width:17px;height:17px;stroke:currentColor;fill:none;stroke-width:1.9;stroke-linecap:round;stroke-linejoin:round}
.csm-scroll{flex:1;min-height:0;overflow-y:auto;padding-bottom:40px;scrollbar-width:none}
.csm-head{padding:16px 16px 0}.csm-head h3{margin:0;font:700 20px/1.3 var(--sys)}
.csm-head .btn{width:100%;margin-top:12px}
.csm-sec{font:600 17px var(--sys);padding:24px 16px 6px;margin:0}
.csm-row{display:flex;align-items:center;gap:12px;width:100%;min-height:56px;padding:8px 16px;border:0;background:none;color:#fff;text-align:left;font:inherit;cursor:pointer}
.csm-row:active{background:#161618}
.csm-row b{display:block;font-size:16px;font-weight:600}.csm-row small{display:block;font-size:13px;color:#98989d}
.csm-row .dot{margin-left:auto;width:8px;height:8px;border-radius:50%;background:#fff;flex:none}
.csm-line{font-size:14px;color:#98989d;padding:20px 16px 0;margin:0}
.csm .state-box{padding-top:60px}
.csx-petwrap{position:absolute;inset:0;overflow-y:auto;padding-top:98px;background:#000;scrollbar-width:none}.csx-petwrap>.cpet{min-height:100%}
.csx-petph{position:absolute;inset:104px 0 0;display:grid;place-items:center;color:#98989d;font-size:14px}
`;
  if (!document.getElementById('csx-css')) { const st = document.createElement('style'); st.id = 'csx-css'; st.textContent = CSS; document.head.appendChild(st); }

  const PEOPLE = '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="9" cy="8" r="3.5"/><path d="M2.5 19c.6-3.6 3-5.5 6.5-5.5s5.9 1.9 6.5 5.5"/><path d="M15.5 4.9a3.5 3.5 0 010 6.2M18 14.2c2 .8 3.2 2.4 3.6 4.8"/></svg>';
  const UP = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 19V5M6 11l6-6 6 6"/></svg>';
  const en = () => P.lang && P.lang() === 'en';

  /* which state the 消息 screen shows (same order as CheinCityMessagesRules.state) */
  const TEAM_STATES = ['normal', 'messages', 'no-phrases', 'phrase-failed'];
  const NO_CHANNEL = ['switch-off', 'no-conversations', 'signed-out', 'loading', 'error'];
  const channelOn = (state) => NO_CHANNEL.indexOf(state) < 0;
  const channelPage = () => !!P.pages['city-channel'];
  // the channel as a full-height sheet when lane city-channel registered it; otherwise the framework's "missing" toast
  const openChannelAttr = () => (channelPage() ? `data-sheet="__page:city-channel" data-full` : `data-push="city-channel"`);

  function timeLeft(m) {
    const h = Math.floor(m / 60), r = m % 60;
    if (en()) return h ? (r ? `${h} h ${r} min left` : `${h} h left`) : `${m} min left`;
    return h ? (r ? `还剩 ${h} 小时 ${r} 分` : `还剩 ${h} 小时`) : `还剩 ${m} 分`;
  }

  function strip() {
    const faces = TEAM.faces.map(([l, c]) => `<div class="av ${c}" aria-hidden="true">${esc(l)}</div>`).join('');
    const label = `${t('我们队')} · ${TEAM.count} ${en() ? '' : '人'}`.trim();
    return `<button class="csm-tmh" ${openChannelAttr()} aria-label="${esc(label + '，' + timeLeft(TEAM.minutes))}" aria-describedby="csm-hint">
      <div class="csm-stk">${faces}</div><div><b>${esc(label)}</b><small data-left>${esc(timeLeft(TEAM.minutes))}</small></div>
      <span class="chev">${I('chevron', 18)}</span></button><span id="csm-hint" hidden>${esc(t('打开频道'))}</span>`;
  }

  function chat() {
    const rows = CHAT.map((c) => {
      if (c.sys) return `<div class="sys">${esc(t(c.sys))}</div>`;
      if (c.sig) return `<div class="sig">${I('star', 16)}${esc(t(c.sig))}</div>`;
      if (c.me) return `<div class="m me"><p>${esc(t(c.text))}</p></div>`;
      return `<div class="nm">${esc(t(c.who))}</div><div class="m"><div class="av ${c.c}" aria-hidden="true">${esc(c.av)}</div><p>${esc(t(c.text))}</p></div>`;
    }).join('') + V.sent.map((s) => `<div class="m me"><p>${esc(s)}</p></div>`).join('');
    return `<div class="csm-cht" role="log" aria-label="${esc(t('队伍聊天'))}">${rows}</div>`;
  }

  function phrases(state) {
    if (state === 'no-phrases') return ''; // the catalogue answered 404 or nothing: the row is left out
    return `<div class="csm-qk"><small aria-hidden="true">${esc(t('发给全队'))}</small><div class="row2">${PHRASES.map((p) =>
      `<button data-phrase="${esc(p)}" aria-describedby="csm-to"><span>${esc(t(p))}</span></button>`).join('')}</div>
      ${state === 'phrase-failed' ? `<p class="fail">${esc(t('没有发出去，再点一次'))}</p>` : ''}<span id="csm-to" hidden>${esc(t('发给全队'))}</span></div>`;
  }

  function recent(state) {
    if (state === 'loading') return P.ui.skeleton('list');
    if (state === 'no-conversations') return `<p class="csm-line">${esc(t('还没有对话'))}</p>`;
    return `<h4 class="csm-sec">${esc(t('最近的对话'))}</h4>` + RECENT.map((r) => {
      const when = P.fmtDate ? P.fmtDate(new Date(Date.now() - r.at * 60000), { style: 'rel' }) : '';
      return `<button class="csm-row" data-push="im-chat" data-params='${esc(JSON.stringify({ conversation: String(r.id) }))}'>
        <div class="av lg" aria-hidden="true">${esc(r.name.slice(0, 1))}</div><div><b>${esc(t(r.name))}</b><small>${esc(when)}</small></div>
        ${r.unread ? `<span class="dot" role="img" aria-label="${esc(t('有未读消息'))}"></span>` : ''}</button>`;
    }).join('');
  }

  function messages(state) {
    if (state === 'signed-out') return `<div class="csm">${P.ui.signedOut({ title: '登录后查看消息', detail: ' ' })}</div>`;
    if (state === 'error') return `<div class="csm">${P.ui.error({ title: '对话没有读到', detail: ' ' })}</div>`;
    if (TEAM_STATES.indexOf(state) >= 0) {
      return `<div class="csm">${strip()}${chat()}${phrases(state)}
        <div class="csm-cmp"><input data-draft placeholder="${esc(t('发给全队'))}" aria-label="${esc(t('发给全队'))}" value="${esc(V.draft)}">
        <button data-send aria-label="${esc(t('发送'))}"><i>${UP}</i></button></div></div>`;
    }
    const head = state === 'no-team' || state === 'team-ended'
      ? `<div class="csm-head"><h3>${esc(t(state === 'team-ended' ? '这支队伍已经结束' : '还没有队伍'))}</h3>
         <button class="btn primary" ${openChannelAttr()}>${esc(t('找人一起玩'))}</button></div>` : '';
    return `<div class="csm"><div class="csm-scroll">${head}${recent(state)}</div></div>`;
  }

  function pet() {
    if (P.cityPet && P.cityPet.body) return `<div class="csx-petwrap">${P.cityPet.body('normal')}</div>`;
    return `<div class="csx-petph"><button class="btn secondary" data-push="city-pet">${esc(t('宠物'))}</button></div>`;
  }

  function startScreen(state, params) {
    if (params && params.screen) return Math.max(0, SCREENS.indexOf(params.screen));
    if (state === 'pet') return 2;
    return state === 'normal' ? 1 : 0; // a visit opens on Story; the review states open on 消息
  }

  function render({ state, params }) {
    V.screen = startScreen(state, params);
    const chan = channelOn(state)
      ? (P.cityChannel && P.cityChannel.button ? P.cityChannel.button() : `<button class="csx-ch" ${openChannelAttr()} aria-label="${esc(t('局内频道'))}"><i>${PEOPLE}</i><u aria-hidden="true">4</u></button>`)
      : '<span></span>';
    const notice = channelOn(state) && P.cityChannel && P.cityChannel.notice ? `<div class="csx-notice">${P.cityChannel.notice()}</div>` : '';
    return `<div class="csx">
      <div class="csx-bar"><button class="csx-x" data-back aria-label="${esc(t('关闭'))}"><i>${I('xmark', 16)}</i></button>
        <div class="csx-sg" role="tablist" aria-label="${esc(t('城市定向'))}"><i></i>${SCREENS.map((s, i) => `<button role="tab" data-go="${i}" aria-selected="${i === V.screen}">${esc(t(s))}</button>`).join('')}</div>${chan}</div>
      ${notice}
      <div class="csx-pgr"><div class="csx-tk">
        <div class="csx-pg" data-pg="0">${messages(state === 'pet' ? 'normal' : state)}</div>
        <div class="csx-pg" data-pg="1"><div class="csx-story"><iframe src="${GAME}" title="${esc(t('城市定向'))}" allow="autoplay; fullscreen; clipboard-write" loading="eager"></iframe></div>
          <div class="csx-edge l" data-edge></div><div class="csx-edge r" data-edge></div><div class="csx-paused" aria-hidden="true">${esc(t('已暂停'))}</div></div>
        <div class="csx-pg" data-pg="2">${pet()}</div>
      </div></div></div>`;
  }

  function bind(root, ctx) {
    const box = root.querySelector('.csx'); const tk = root.querySelector('.csx-tk'); const sg = root.querySelector('.csx-sg');
    if (!box || !tk || !sg) return;
    const thumb = sg.querySelector('i'); const tabs = [...sg.querySelectorAll('[data-go]')];
    const size = () => { const w = W(); tk.style.width = (w * 3) + 'px'; tk.querySelectorAll('.csx-pg').forEach((p) => { p.style.width = w + 'px'; }); return w; };
    let cur = V.screen;
    const paused = root.querySelector('.csx-paused');
    function place(x, animate) {
      const w = size(); const tr = animate ? '' : 'none';
      tk.style.transition = tr; thumb.style.transition = tr;
      tk.style.transform = `translateX(${x}px)`;
      thumb.style.transform = `translateX(${(-x / w) * (sg.clientWidth - 6) / 3}px)`;
    }
    function go(n, animate) {
      const before = cur; cur = Math.max(0, Math.min(2, n)); V.screen = cur;
      place(-cur * size(), animate !== false);
      tabs.forEach((b, i) => b.setAttribute('aria-selected', String(i === cur)));
      // the game pauses behind the other screens and goes on when Story is back (the frame itself is unchanged)
      if (paused) paused.style.display = cur === 1 ? 'none' : 'block';
      if (before !== cur && P.haptic) P.haptic('selection');
    }
    requestAnimationFrame(() => go(cur, false));
    addEventListener('resize', () => go(cur, false));
    tabs.forEach((b, i) => b.addEventListener('click', () => go(i)));

    // swipe: Messages and Pet anywhere, Story only from the edge strips; text fields and chips never start one
    let d = null;
    box.addEventListener('pointerdown', (e) => {
      if (e.target.closest('input,textarea,.csx-bar,.csm-qk,.csx-notice')) return;
      if (cur === 1 && !e.target.closest('[data-edge]')) return;
      d = { x: e.clientX, y: e.clientY, m: 0, t: Date.now(), on: false, id: e.pointerId };
      // over Story the moves would go to the game's frame: the edge strip keeps them (it has nothing to click)
      if (cur === 1) { try { box.setPointerCapture(e.pointerId); } catch (x) { /* older engines */ } }
    });
    box.addEventListener('pointermove', (e) => {
      if (!d) return;
      const dx = e.clientX - d.x, dy = e.clientY - d.y;
      if (!d.on) {
        if (Math.abs(dx) < 8 || Math.abs(dx) < Math.abs(dy)) { if (Math.abs(dy) > 10) d = null; return; }
        d.on = true; try { box.setPointerCapture(d.id); } catch (x) { /* older engines */ }
      }
      d.m = dx; const w = size(); let b = -cur * w + dx;
      if (b > 0) b *= 0.35; if (b < -2 * w) b = -2 * w + (b + 2 * w) * 0.35;
      place(b, false);
    });
    const end = () => {
      if (!d) return; const on = d.on; const v = d.m / (Date.now() - d.t + 1); let n = cur;
      if (on) { if (d.m > 90 || v > 0.5) n--; if (d.m < -90 || v < -0.5) n++; }
      d = null; if (on) go(n);
    };
    box.addEventListener('pointerup', end); box.addEventListener('pointercancel', end);

    // 消息: quick phrases to the whole team (light haptic), the composer, the draft kept for this visit
    const log = root.querySelector('.csm-cht');
    const say = (text) => {
      if (!log || !text) return;
      V.sent.push(text);
      const m = document.createElement('div'); m.className = 'm me'; m.innerHTML = '<p></p>'; m.firstChild.textContent = text;
      log.appendChild(m); log.scrollTop = log.scrollHeight;
      P.haptic && P.haptic('light');
    };
    if (log) requestAnimationFrame(() => { log.scrollTop = log.scrollHeight; });
    root.querySelectorAll('[data-phrase]').forEach((b) => b.addEventListener('click', () => {
      if (ctx.state === 'phrase-failed') { P.haptic && P.haptic('light'); P.nav.setState('messages'); return; } // the same request again
      b.disabled = true; say(t(b.dataset.phrase)); setTimeout(() => { b.disabled = false; }, 600);
    }));
    const input = root.querySelector('[data-draft]');
    if (input) {
      input.addEventListener('input', () => { V.draft = input.value; });
      const send = () => { const v = input.value.trim(); if (!v) return; say(v); input.value = ''; V.draft = ''; };
      input.addEventListener('keydown', (e) => { if (e.key === 'Enter') send(); });
      const sb = root.querySelector('[data-send]'); if (sb) sb.addEventListener('click', send);
    }
    // the pet screen: lane city-pet's own behaviour
    const petRoot = root.querySelector('.csx-petwrap');
    if (petRoot && P.cityPet && P.cityPet.bind) { try { P.cityPet.bind(petRoot, { state: 'normal', params: {} }); } catch (e) { console.error(e); } }
    if (P.cityChannel && P.cityChannel.bind) { try { P.cityChannel.bind(root, ctx); } catch (e) { console.error(e); } }
  }

  P.page({
    id: 'city-screens', title: '城市定向', area: '玩法', route: null,
    states: ['normal', 'messages', 'no-phrases', 'phrase-failed', 'no-team', 'team-ended', 'switch-off', 'no-conversations', 'loading', 'error', 'signed-out', 'pet'],
    nav: false, large: false, dockHide: true,
    render, bind,
  });
  if (P.parents) P.parents['city-screens'] = 'orienteering';
  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, {
    messages: P.stateNames.messages || '消息 · 在队里', 'no-phrases': P.stateNames['no-phrases'] || '没有快捷短句', 'phrase-failed': P.stateNames['phrase-failed'] || '短句没发出去',
    'no-team': P.stateNames['no-team'] || '还没有队伍', 'team-ended': P.stateNames['team-ended'] || '队伍已结束', 'switch-off': P.stateNames['switch-off'] || '开关关闭',
    'no-conversations': P.stateNames['no-conversations'] || '没有对话', pet: P.stateNames.pet || '宠物',
  });
  if (!P.icons.star) P.icons.star = '<path fill="none" stroke="currentColor" stroke-width="1.7" stroke-linejoin="round" d="M12 4l2.4 5 5.5.7-4 3.8 1 5.5L12 16.3 7.1 19l1-5.5-4-3.8 5.5-.7z"/>';
  if (!P.icons.chevron) P.icons.chevron = '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="M9 6l6 6-6 6"/>';

  Object.assign(window.__EN = window.__EN || {}, {
    '城市定向': 'City Orienteering', '消息': 'Messages', '故事': 'Story', '宠物': 'Pet', '关闭': 'Close', '局内频道': 'In-game channel',
    '我们队': 'Our team', '打开频道': 'Opens the channel', '队伍聊天': 'Team chat', '发给全队': 'To the whole team', '发送': 'Send',
    '准备好了': 'Ready', '等我一下': 'Wait for me', '我到了': 'I’m here', '需要帮忙': 'Need help', '没有发出去，再点一次': 'Not sent. Tap it again.',
    '还没有队伍': 'No team yet', '这支队伍已经结束': 'This team has ended', '找人一起玩': 'Find people to play with',
    '最近的对话': 'Recent conversations', '还没有对话': 'No conversations yet', '有未读消息': 'Unread messages',
    '登录后查看消息': 'Log in to view messages', '对话没有读到': 'Couldn’t load your conversations', '已暂停': 'Paused',
    '木木 加入了队伍': 'Mumu joined the team', '阿树': 'A-Shu', '木木': 'Mumu', '我到路口了，慢慢来。': 'I’m at the corner, take your time.',
    '还有五分钟，等我一起读。': 'Five more minutes, wait for me to read it together.', '好，我先去买水。': 'OK, I’ll grab some water first.',
    '阿树 送给你一颗感谢星': 'A-Shu sent you a thank-you star', '周末城市散步群': 'Weekend city walks', '城瘾小助手': 'Chein Assistant',
  });
})(window.Proto);
