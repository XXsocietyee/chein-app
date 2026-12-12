/* Lane proto-channel · Discord-style 频道 (owner 12-11: "the channel section was designed to resemble Discord").
   Spec from the native work (chein-app docs/worker-reports/w6-clubs-channels-report.md): server rail, collapsible
   categories (text / read-only announcement / voice), per-channel unread + @mention badges (99+ cap; a muted server
   drops out of unread totals but keeps @ badges), 5-minute author bursts, day dividers, reply line, send retry,
   new-message jump pill, role-grouped member roster.
   Overrides the core `channel` root and restyles `channel-chat`; the chat engine in _shared.js stays the engine. */
(function (P) {
  'use strict';
  const { ui, esc } = P;
  const I = P.icon;
  const CH = P.chan;
  const img = (n) => 'assets/' + n;
  const ME = 'me';
  const DC = (CH.dc = { sel: 'c1', closed: {} });

  Object.assign(P.icons, {
    speaker: '<path fill="currentColor" d="M4 9h3.5L12 5v14l-4.5-4H4z"/><path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" d="M15.5 9a4 4 0 0 1 0 6M18 6.5a7.5 7.5 0 0 1 0 11"/>',
  });
  Object.assign(P.stateNames, { dm: '消息面板', mention: '有人@我', offline: '离线' });

  /* ---------------- CSS ---------------- */
  const css = `
.dc{position:absolute;inset:0;display:flex;padding-top:54px}
.dc-rail{width:72px;flex:0 0 72px;overflow-y:auto;scrollbar-width:none;display:flex;flex-direction:column;align-items:center;gap:8px;padding:8px 0 120px}
.dc-rail::-webkit-scrollbar{display:none}
.dc-rail hr{width:32px;border:0;border-top:2px solid rgba(255,255,255,.12);margin:2px 0;flex:0 0 auto}
.dc-sv{position:relative;width:72px;height:48px;border:0;background:none;padding:0;cursor:pointer;display:grid;place-items:center;flex:0 0 auto;color:var(--ink)}
.dc-sv .ic{width:48px;height:48px;border-radius:24px;display:grid;place-items:center;overflow:hidden;background:var(--elev);font:700 18px var(--sysd);color:#fff;transition:border-radius .35s var(--spring),background .2s,transform .2s var(--spring)}
.dc-sv .ic img{width:100%;height:100%;object-fit:cover;display:block}
.dc-sv.sel .ic{border-radius:16px}
.dc-sv:active .ic{transform:translateY(1px) scale(.94)}
.dc-sv.dm .ic{background:var(--raised)}
.dc-sv.dm.sel .ic{background:#F8F8F8;color:#0A0A0A}
.dc-sv.act .ic{background:var(--elev);color:var(--green)}
.dc-sv.muted .ic{opacity:.55}
.dc-sv .pill{position:absolute;left:0;top:50%;width:4px;height:0;margin-top:0;border-radius:0 4px 4px 0;background:#fff;transition:height .35s var(--spring),margin-top .35s var(--spring)}
.dc-sv.unread .pill{height:8px;margin-top:-4px}
.dc-sv.sel .pill{height:40px;margin-top:-20px}
.dc .mb,.dc-chat .mb{min-width:18px;height:18px;border-radius:9px;background:var(--red);color:#fff;font:700 12px/18px var(--sys);text-align:center;padding:0 5px;font-style:normal;display:inline-block}
.dc-sv .mb{position:absolute;right:8px;bottom:-3px;box-shadow:0 0 0 3px #000}
.dc-panel{flex:1;min-width:0;overflow-y:auto;scrollbar-width:none;background:rgba(24,24,27,.86);backdrop-filter:blur(24px) saturate(150%);-webkit-backdrop-filter:blur(24px) saturate(150%);border-radius:22px 0 0 0;border:.5px solid var(--line);border-right:0;border-bottom:0;padding-bottom:124px}
.dc-panel::-webkit-scrollbar{display:none}
.dc-panel.in{animation:dc-in .38s var(--spring)}
@keyframes dc-in{from{opacity:.2;transform:translateX(14px)}to{opacity:1;transform:none}}
.dc-banner{height:128px;background:center/cover var(--raised);position:relative;display:flex;align-items:flex-end;justify-content:space-between;gap:8px;padding:12px 10px 12px 16px;border-radius:22px 0 0 0;overflow:hidden}
.dc-banner::before{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.05),rgba(0,0,0,.72))}
.dc-banner>*{position:relative}
.dc-banner b{display:flex;align-items:center;gap:6px;font:700 19px var(--sysd);text-shadow:0 1px 8px rgba(0,0,0,.5)}
.dc-banner span{font-size:12.5px;color:var(--ink2);display:flex;align-items:center;gap:6px}
.dc-banner span i{width:8px;height:8px;border-radius:50%;background:var(--green);display:inline-block}
.dc-acts{display:flex;gap:8px;align-items:center;padding:12px 12px 2px}
.dc-acts .searchf{margin:0;flex:1;height:34px;font-size:14px}
.dc-acts .glass-btn{min-width:34px;height:34px;padding:0 9px}
.dc-cat{margin-top:12px}
.dc-cath{display:flex;align-items:center;gap:4px;background:none;border:0;color:var(--ink3);font:700 12px var(--sys);letter-spacing:.06em;padding:4px 12px;cursor:pointer;width:100%;text-align:left}
.dc-cath svg{transition:transform .3s var(--spring);width:12px;height:12px}
.dc-cat.closed .dc-cath svg{transform:rotate(-90deg)}
.dc-cat.closed .dc-ch:not(.unread):not(.men),.dc-cat.closed .dc-vu{display:none}
.dc-ch{display:flex;align-items:center;gap:8px;margin:1px 8px;padding:8px 10px;border-radius:9px;color:var(--ink3);cursor:pointer;position:relative;font:500 16px var(--sys)}
.dc-ch svg{width:19px;height:19px;flex:0 0 auto;opacity:.75}
.dc-ch.unread{color:var(--ink);font-weight:600}
.dc-ch.unread svg{opacity:1}
.dc-ch .dot{position:absolute;left:-8px;top:50%;margin-top:-4px;width:4px;height:8px;border-radius:0 4px 4px 0;background:#fff;opacity:0}
.dc-ch.unread .dot{opacity:1}
.dc-ch:active{background:rgba(255,255,255,.08)}
.dc-ch .n{flex:1;min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.dc-ch .ro{font-size:12px;color:var(--ink3);font-weight:500}
.dc-vu{margin:0 8px 6px 46px;display:flex;flex-direction:column;gap:6px}
.dc-vu>span{display:flex;align-items:center;gap:8px;font-size:14px;color:var(--ink2)}
.dc-vu .dcav{width:24px;height:24px;border-radius:50%;object-fit:cover;display:grid;place-items:center;font:700 12px var(--sysd);color:#fff;flex:0 0 auto}
.dc-vu .live{margin-left:auto;font:600 12px var(--sys);color:var(--green)}
.dc-dmrow{display:flex;align-items:center;gap:10px;margin:2px 8px;padding:8px;border-radius:12px;cursor:pointer}
.dc-dmrow:active{background:rgba(255,255,255,.08)}
.dc-dmrow .av,.dc-dmrow .dcav{width:40px;height:40px;border-radius:50%;object-fit:cover;display:grid;place-items:center;font:700 15px var(--sysd);color:#fff;flex:0 0 auto}
.dc-dmrow .tx{flex:1;min-width:0}
.dc-dmrow .tx b{display:block;font-size:15px;font-weight:600}
.dc-dmrow .tx span{display:block;font-size:13px;color:var(--ink3);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.dc-dmrow.read .tx b{color:var(--ink2);font-weight:500}
.dc-ph{display:flex;align-items:center;justify-content:space-between;padding:18px 12px 6px 16px}
.dc-ph b{font:700 20px var(--sysd)}
.dc-sk{background:linear-gradient(90deg,#161618 25%,#222225 37%,#161618 63%);background-size:400% 100%;animation:sk 1.4s ease infinite}
/* chat */
.dc-title{display:flex;flex-direction:column;min-width:0;max-width:200px;cursor:pointer;line-height:1.15}
.dc-title b{display:flex;align-items:center;gap:4px;font:700 17px var(--sysd);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.dc-title b svg{width:17px;height:17px;opacity:.7;flex:0 0 auto}
.dc-title small{font-size:12px;color:var(--ink3);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.dc-chat .channel-msgs{padding:0 0 12px}
.dc-welcome{padding:18px 16px 10px}
.dc-welcome .big{width:64px;height:64px;border-radius:50%;background:var(--raised);display:grid;place-items:center;margin-bottom:10px}
.dc-welcome .big svg{width:34px;height:34px}
.dc-welcome b{display:block;font:700 22px var(--sysd)}
.dc-welcome p{margin:4px 0 0;color:var(--ink3);font-size:14px}
.dc-msg{display:flex;flex-wrap:wrap;gap:0 12px;padding:8px 16px 2px;align-items:flex-start;position:relative}
.dc-msg.grp{padding-top:1px}
.dc-msg>.av{width:40px;height:40px;font-size:16px;border:0}
.dc-gut{width:40px;flex:0 0 40px;font-size:12px;line-height:22px;color:transparent;text-align:right}
.dc-msg.grp:active .dc-gut{color:var(--ink3)}
.dc-col{flex:1;min-width:0}
.dc-hd{display:flex;align-items:baseline;gap:6px;margin-bottom:1px;flex-wrap:wrap}
.dc-hd b{font:600 15.5px var(--sys);cursor:pointer}
.dc-hd time{font-size:12px;color:var(--ink3)}
.dc-tag{font:700 12px var(--sys);padding:1px 5px;border-radius:4px;align-self:center}
.dc-tag.owner{background:rgba(255,159,10,.18);color:#FFB340}.dc-tag.admin{background:rgba(10,132,255,.2);color:#64A8FF}.dc-tag.bot{background:#F8F8F8;color:#0A0A0A}
.dc-msg .channel-bubble{background:none;padding:0;border-radius:6px;font-size:15.5px;line-height:1.45;color:var(--ink)}
.dc-msg .channel-bubble.img{display:inline-block;margin-top:4px;border-radius:10px;overflow:hidden;background:var(--elev)}
.dc-msg .channel-bubble.img img{width:220px;max-height:260px}
.dc-msg .channel-bubble .mention,.dc-mention{background:rgba(10,132,255,.24);color:#9CC8FF;border-radius:4px;padding:0 3px;font-weight:600}
.dc-msg.at{background:rgba(255,214,10,.07);box-shadow:inset 3px 0 0 var(--yellow)}
.dc-msg .channel-voice{display:inline-flex;margin-top:4px;padding:8px 12px;border-radius:10px;background:var(--elev)}
.dc-msg .channel-card{width:auto;max-width:280px;margin-top:6px;border-radius:8px;border:0;border-left:4px solid var(--acc,#0A84FF);background:rgba(255,255,255,.06)}
.dc-msg .channel-card .cv{height:112px}
.dc-embed-t{padding:10px 12px 0;font-size:12px;color:var(--ink3)}
.dc-msg .channel-reacts{gap:6px;margin-top:5px;flex-wrap:wrap}
.dc-msg .channel-reacts span{background:rgba(255,255,255,.07);border:1px solid transparent;border-radius:8px;padding:2px 8px;font-size:13px}
.dc-msg .channel-reacts span.mine{border-color:#64A8FF;background:rgba(10,132,255,.18)}
.dc-msg .channel-reacts .add{color:var(--ink3)}
.dc-st{display:inline-flex;align-items:center;gap:6px;margin-top:3px;font-size:12px;color:var(--ink3)}
.dc-st .channel-fail{padding:0;font-size:12px;display:inline-flex;gap:4px;align-items:center}
.dc-msg.sending .channel-bubble{opacity:.55}
.dc-reply{flex:0 0 100%;display:flex;align-items:center;gap:5px;padding-left:52px;font-size:13px;color:var(--ink3);position:relative;cursor:pointer;white-space:nowrap;overflow:hidden;min-width:0;margin-bottom:3px}
.dc-reply::before{content:"";position:absolute;left:19px;top:9px;width:26px;height:9px;border-left:2px solid var(--strong);border-top:2px solid var(--strong);border-top-left-radius:7px}
.dc-reply b{color:var(--ink2);font-weight:600;flex:0 0 auto}
.dc-reply span{overflow:hidden;text-overflow:ellipsis}
.dc-reply .dcav{width:16px;height:16px;border-radius:50%;object-fit:cover;font-size:12px;display:grid;place-items:center;color:#fff;flex:0 0 auto}
.dc-div{display:flex;align-items:center;gap:8px;margin:16px 16px 4px;color:var(--ink3);font:600 12px var(--sys)}
.dc-div::before,.dc-div::after{content:"";flex:1;border-top:.5px solid var(--line)}
.dc-sys{display:flex;gap:12px;align-items:center;padding:6px 16px;color:var(--ink3);font-size:13.5px}
.dc-sys svg{color:var(--green);flex:0 0 auto;width:18px;height:18px;margin:0 11px}
.dc-typing{display:flex;gap:8px;align-items:center;padding:6px 16px;font-size:12.5px;color:var(--ink2)}
.dc-dots{display:inline-flex;gap:3px}
.dc-dots i{width:6px;height:6px;border-radius:50%;background:var(--ink2);animation:channel-dot 1.2s infinite ease-in-out}
.dc-dots i:nth-child(2){animation-delay:.15s}.dc-dots i:nth-child(3){animation-delay:.3s}
.dc-jump{position:sticky;bottom:96px;align-self:center;z-index:17;margin:-40px auto 8px;height:34px;padding:0 14px;border-radius:17px;border:.5px solid var(--glass-edge);background:var(--glass-strong);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);color:var(--ink);font:600 13px var(--sys);display:flex;align-items:center;gap:6px;cursor:pointer;transition:opacity .2s,transform .3s var(--spring)}
.dc-jump[hidden]{display:flex!important;opacity:0;transform:translateY(12px);pointer-events:none}
.dc-chat .channel-composer{background:rgba(12,12,14,.9);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);border-top:.5px solid var(--line)}
.dc-chat .channel-tip{display:flex;align-items:center;justify-content:center;gap:6px}
.dc-roster .grp{margin:14px 20px 6px;font:700 12px var(--sys);color:var(--ink3);letter-spacing:.05em}
.dc-roster .mem{display:flex;align-items:center;gap:12px;padding:8px 20px;cursor:pointer}
.dc-roster .mem:active{background:rgba(255,255,255,.06)}
.dc-roster .ava{position:relative;flex:0 0 auto}
.dc-roster .ava .av,.dc-roster .ava .dcav{width:38px;height:38px;border-radius:50%;object-fit:cover;display:grid;place-items:center;font:700 15px var(--sysd);color:#fff}
.dc-roster .ava i{position:absolute;right:-2px;bottom:-2px;width:13px;height:13px;border-radius:50%;background:var(--green);box-shadow:0 0 0 3px #1c1c1e}
.dc-roster .ava i.off{background:#6b6b70}
.dc-roster .mem.off{opacity:.55}
.dc-roster .mem b{font-size:15px;font-weight:600}
.dc-roster .mem span{display:block;font-size:12.5px;color:var(--ink3)}
`;
  const st = document.createElement('style');
  st.id = 'channel-dc-css';
  st.textContent = css;
  document.head.appendChild(st);

  /* ---------------- servers & their channels ---------------- */
  let seq = 5000;
  const mid = () => 'd' + seq++;
  const LOOK = {
    c1: { icon: img('fe-night.jpg'), banner: img('fe-night.jpg'), admins: ['lin'] },
    c2: { icon: img('shanghai-slice.jpg'), banner: img('shanghai-slice.jpg'), admins: ['you'] },
    c3: { banner: img('treasure-hunter.jpg'), admins: [] },
    c4: { icon: img('channel/d_profile.jpg'), banner: img('city-camera.jpg'), admins: [], bot: 'hub' },
  };
  // [category, [[key, name, type, extra]]] — key 'main' is the server's own conversation (its existing message store)
  const LAYOUT = {
    c1: [['信息', [['notice', '公告', 'announce'], ['events', '活动通知', 'text', { unread: 2 }]]], ['聊天', [['main', '闲聊', 'text', { mention: 1 }], ['meet', '集合点', 'text', { unread: 1, mention: 1 }], ['photo', '照片墙', 'text']]], ['语音', [['voice', '夜行语音', 'voice', { inVoice: ['host', 'lin'] }]]]],
    c2: [['信息', [['notice', '公告', 'announce']]], ['聊天', [['main', '闲聊', 'text'], ['gear', '器材交流', 'text']]], ['语音', [['voice', '外拍语音', 'voice', { inVoice: [] }]]]],
    c3: [['活动', [['main', '线索广播', 'text'], ['team', '组队大厅', 'text', { unread: 4 }]]], ['语音', [['voice', '夜游语音', 'voice', { inVoice: ['you'] }]]]],
    c4: [['官方', [['main', '公告', 'announce'], ['news', '新主题上线', 'announce']]]],
  };
  const SEED = {
    'c1~notice': [{ from: 'host', type: 'text', time: '12月9日 10:00', text: '📌 俱乐部守则：集合不迟到、拍照先征得同意、离队前在频道里说一声。' }, { from: 'host', type: 'text', text: '本周活动：周五外滩夜行，周日苏州河骑行。报名请看 #活动通知' }],
    'c1~events': [{ from: 'host', type: 'card', time: '今天 17:40', card: { title: '外滩夜行 · 今晚 19:30', sub: '老码头集合 · 已报名 18 人', meta: '活动开始前 2 小时推送最新集合点', btn: '查看活动', push: 'activity-detail' } }, { from: 'host', type: 'route', topic: 't1' }],
    'c1~meet': [{ from: 'host', type: 'location', time: '今天 18:30', name: '老码头', addr: '上海市黄浦区中山南路 505 号' }, { from: 'lin', type: 'text', text: '@探索者 你从哪个口进来？我在 2 号门等' }],
    'c1~photo': [{ from: 'you', type: 'image', time: '昨天 22:10', src: img('shanghai-slice.jpg') }, { from: 'you', type: 'image', src: img('fe-night.jpg') }, { from: 'mo', type: 'text', text: '这组好出片！', reacts: { '🔥': ['host', 'lin'] } }],
    'c2~notice': [{ from: ME, type: 'text', time: '12月1日 09:00', text: '欢迎加入苏州河摄影社。作品请发 #闲聊，器材问题去 #器材交流。' }],
    'c2~gear': [{ from: 'mo', type: 'text', time: '昨天 11:20', text: '新手买什么胶卷比较好？' }, { from: 'you', type: 'text', text: '先试试 400 度的，夜里也够用' }, { from: 'you', type: 'text', text: '别买过期卷就行 😂' }],
    'c3~team': [{ from: 'you', type: 'text', time: '周一 19:40', text: '还差一个人组队，有人吗？' }, { from: 'mo', type: 'text', text: '我我我' }, { from: 'host', type: 'text', text: '组好的队伍记得在活动页确认' }],
    'c4~news': [{ from: 'hub', type: 'route', time: '12月8日 12:00', topic: 't3' }, { from: 'hub', type: 'text', text: '「高温末日逃生」上线，首周报名送限定印章。' }],
  };
  const servers = () => Object.values(CH.convs).filter((c) => c.kind === 'channel' && !c.sub && !c.left);
  CH.subsFor = (c) => {
    if (c.dcCats) return c.dcCats;
    const lay = LAYOUT[c.id] || [['聊天', [['main', '闲聊', 'text']]], ['语音', [['voice', '语音', 'voice', { inVoice: [] }]]]];
    c.dcCats = lay.map(([cat, items]) => ({ cat, items: items.map(([key, name, type, extra]) => {
      const x = extra || {};
      if (type === 'voice') return { key, name, type, inVoice: x.inVoice || [] };
      if (key === 'main') { c.chName = name; c.chType = type; if (type === 'announce') c.readonly = true; if (x.mention && c.unread) c.mention = x.mention; return { key, name, type, id: c.id }; }
      const id = c.id + '~' + key;
      if (!CH.convs[id]) CH.convs[id] = { id, kind: 'channel', sub: true, hidden: true, server: c.id, name: c.name, chName: name, chType: type, readonly: type === 'announce', club: c.club, color: c.color, letter: c.letter, role: c.role, members: c.members, notice: '', unread: x.unread || 0, mention: x.mention || 0, time: c.time, msgs: (SEED[id] || []).map((m) => Object.assign({ id: mid() }, m)), replies: type === 'announce' ? [] : c.replies || [] };
      return { key, name, type, id };
    }) }));
    return c.dcCats;
  };
  CH.server = (c) => (c && c.server ? CH.convs[c.server] : c);
  const subConvs = (c) => CH.subsFor(c).flatMap((g) => g.items.filter((i) => i.id).map((i) => CH.convs[i.id]));
  const cap = (n) => (n > 99 ? '99+' : String(n));
  CH.serverTotals = (c) => { const subs = subConvs(c); return { unread: c.muted ? 0 : subs.reduce((n, s) => n + (s.muted ? 0 : s.unread || 0), 0), mention: subs.reduce((n, s) => n + (s.mention || 0), 0) }; };
  const look = (c) => LOOK[c.id] || { banner: img('clubs-a/club_cover_default.jpg'), admins: [] };
  const online = { host: 1, lin: 1, you: 1, me: 1, hub: 1 };
  CH.roleOf = (c, k) => {
    const s = CH.server(c);
    if (look(s).bot === k) return 'bot';
    if ((k === ME && s.role === 'owner') || (k === 'host' && s.role !== 'owner')) return 'owner';
    if ((look(s).admins || []).includes(k)) return 'admin';
    return 'member';
  };
  const ROLE = { owner: ['群主', '#FFB340'], admin: ['管理员', '#64A8FF'], bot: ['官方', '#F8F8F8'], member: ['', ''] };
  const chIcon = (type, size) => I(type === 'announce' ? 'megaphone' : type === 'voice' ? 'speaker' : 'hash', size || 19);
  const dcav = (k) => CH.avatarHtml(k, 'dcav');
  Object.assign(DC, { look, servers, chIcon, dcav, online, subConvs, cap, ROLE });

  // reading a channel clears its @ too; any badge change re-renders the live 频道 root
  const markRead = CH.markRead;
  CH.markRead = (c) => { if (c) c.mention = 0; markRead(c); };
  const syncBadges = CH.syncBadges;
  CH.syncBadges = (scope) => { syncBadges(scope); if (!scope) DC.refreshRoot(); };

  /* ---------------- 频道 root ---------------- */
  function rail(state) {
    const dmUnread = CH.totalUnread('im');
    const svs = state === 'empty' ? [] : servers();
    const sv = (c) => {
      const t = CH.serverTotals(c); const L = look(c); const sel = DC.sel === c.id;
      return `<button class="dc-sv${sel ? ' sel' : ''}${t.unread ? ' unread' : ''}${c.muted ? ' muted' : ''}" ${CH.act('dcServer', c.id)} aria-label="${esc(c.name)}${t.mention ? `，${t.mention} 条提及` : t.unread ? '，有未读' : ''}" aria-pressed="${sel}"><i class="pill"></i><span class="ic" style="background:${c.color}">${L.icon ? `<img src="${L.icon}" alt="">` : esc(c.letter)}</span>${t.mention ? `<em class="mb">${cap(t.mention)}</em>` : ''}</button>`;
    };
    return `<nav class="dc-rail" aria-label="服务器">
      <button class="dc-sv dm${DC.sel === 'dm' ? ' sel' : ''}${dmUnread ? ' unread' : ''}" ${CH.act('dcServer', 'dm')} aria-label="${P.lang && P.lang() === 'en' ? `Messages${dmUnread ? `, ${dmUnread} unread` : ''}` : `消息${dmUnread ? `，${dmUnread} 条未读` : ''}`}"><i class="pill"></i><span class="ic">${I('bubble', 24)}</span>${dmUnread ? `<em class="mb">${cap(dmUnread)}</em>` : ''}</button>
      <hr>${svs.map(sv).join('')}
      <button class="dc-sv act" data-push="dc-server-create" aria-label="创建或加入服务器"><span class="ic">${I('plus', 22)}</span></button>
      <button class="dc-sv act" data-tab="clubs" aria-label="发现俱乐部"><span class="ic">${I('compass', 22)}</span></button>
    </nav>`;
  }
  function dmPanel() {
    const ims = Object.values(CH.convs).filter((c) => c.kind === 'im' && !c.hidden);
    const row = (c) => {
      const who = c.sys ? null : c.peer;
      const av = c.sys ? `<span class="dcav" style="background:var(--raised)">${I('bell', 20)}</span>` : dcav(who).replace(/ data-chanact="profile" data-chanarg='[^']*'/, '');
      return `<div class="dc-dmrow${c.unread ? '' : ' read'}" data-push="im-chat" data-params='${esc(JSON.stringify({ id: c.id }))}' role="button">${av}<div class="tx"><b>${esc(c.name)}${c.muted ? ` <span class="faint">${I('bell-slash', 12)}</span>` : ''}</b><span>${esc(CH.preview(c))}</span></div>${c.unread ? `<em class="mb"${c.muted ? ' style="background:var(--strong)"' : ''}>${cap(c.unread)}</em>` : `<span class="tiny faint">${esc(c.time)}</span>`}</div>`;
    };
    return `<div class="dc-ph"><b>消息</b><button class="glass-btn" data-push="im-new" aria-label="新消息" style="height:40px;min-width:40px">${I('pencil', 18)}</button></div>
      <div class="dc-acts" style="padding-top:2px"><div class="searchf">${I('search', 15)}<input placeholder="查找或开始对话" aria-label="查找私信" data-dc-search=".dc-dmrow"></div></div>
      <div style="height:8px"></div>${ims.length ? ims.map(row).join('') : ui.empty({ icon: 'bubble', title: '还没有私信', detail: '在俱乐部里认识新朋友吧' })}
      `;
  }
  function serverPanel(c, state) {
    const L = look(c); const members = (c.members || []).length;
    const on = (c.members || []).filter((k) => online[k]).length;
    const menu = { items: [
      ...(c.club ? [{ t: '查看俱乐部主页', push: 'club-detail', params: JSON.stringify({ id: c.club }) }] : []),
      { t: '创建频道', push: 'dc-channel-create', params: JSON.stringify({ id: c.id }) },
      { t: '创建分类', push: 'dc-category-create', params: JSON.stringify({ id: c.id }) },
      { t: '活动与日历', push: 'dc-events', params: JSON.stringify({ id: c.id }) },
      { t: '邀请好友', sheet: 'dc-invite' },
      { t: c.muted ? '恢复通知' : '服务器免打扰', chanact: 'dcMute', chanarg: c.id },
      { t: '全部标为已读', chanact: 'dcReadAll', chanarg: c.id },
      { t: '服务器设置', push: 'channel-info', params: JSON.stringify({ id: c.id }) },
      { t: '通知中心', push: 'dc-notify', params: JSON.stringify({ id: c.id }) },
      { t: '退出服务器', destructive: true, dialog: { title: `退出「${c.name}」？`, msg: '退出后不会再收到这个服务器的消息，可以随时重新加入。', ok: '退出', danger: true, then: { chanact: 'leaveChannel', chanarg: c.id } } },
    ] };
    const chRow = (it) => {
      if (it.type === 'voice') {
        const dlg = { title: `加入「${it.name}」？`, msg: it.inVoice.length ? `${it.inVoice.map((k) => CH.person(k).name).join('、')} 正在语音中` : '现在没有人，开个头吧', ok: '加入语音', then: { toast: '已加入语音频道 · 麦克风已静音' } };
        return `<div class="dc-ch${it.inVoice.length ? ' unread' : ''}${DC.justAdded === c.id + '~' + it.key ? ' dc-new' : ''}" role="button" ${ui.attrs({ dialog: dlg })}>${chIcon('voice')}<span class="n">${esc(it.name)}</span>${it.inVoice.length ? `<span class="ro">${it.inVoice.length} 人</span>` : ''}</div>${it.inVoice.length ? `<div class="dc-vu">${it.inVoice.map((k) => `<span>${dcav(k)}${esc(CH.person(k).name)}${k === it.inVoice[0] ? '<em class="live">● 说话中</em>' : ''}</span>`).join('')}</div>` : ''}`;
      }
      const s = CH.convs[it.id];
      const un = !!s.unread && !s.muted;
      return `<div class="dc-ch${un ? ' unread' : ''}${s.mention ? ' men' : ''}${DC.justAdded === it.id ? ' dc-new' : ''}" role="button" data-push="channel-chat" data-params='${esc(JSON.stringify({ id: it.id }))}' data-dc-name="${esc(it.name)}"><i class="dot"></i>${chIcon(it.type)}<span class="n">${esc(it.name)}</span>${it.type === 'announce' ? `<span class="ro">${I('lock', 12)}</span>` : ''}${s.mention ? `<em class="mb" aria-label="${s.mention} 条提及">${cap(s.mention)}</em>` : ''}</div>`;
    };
    const cats = CH.subsFor(c).map((g, gi) => {
      const k = c.id + ':' + gi; const closed = !!DC.closed[k];
      return `<section class="dc-cat${closed ? ' closed' : ''}"><div class="dc-cathw"><button class="dc-cath" ${CH.act('dcCat', k)} aria-expanded="${!closed}">${I('down', 12)}<span>${esc(g.cat)}</span></button><button class="dc-catadd" data-push="dc-channel-create" data-params='${esc(JSON.stringify({ id: c.id, cat: gi }))}' aria-label="在${esc(g.cat)}中创建频道">${I('plus', 14)}</button></div>${g.items.map(chRow).join('')}</section>`;
    }).join('');
    const evN = (DC.eventsOf ? DC.eventsOf(c.id).length : 0);
    const P1 = (o) => esc(JSON.stringify(o));
    return `<div class="dc-banner" style="background-image:url(${L.banner})"><button class="dc-sname" ${ui.attrs({ sheet: 'dc-server' })} aria-label="服务器信息"><b>${esc(c.name)}${c.muted ? I('bell-slash', 15) : ''}${I('chev', 13)}</b><span><i></i>${on} 在线 · ${members} 位成员</span></button><button class="glass-btn" ${ui.attrs({ asheet: menu })} aria-label="服务器菜单">${I('ellipsis', 20)}</button></div>
      <div class="dc-hbtns">
        <button data-push="dc-search" data-params='${P1({ id: c.id })}'>${I('search', 18)}<span>搜索</span></button>
        <button ${ui.attrs({ sheet: 'dc-invite' })}>${I('person-plus', 18)}<span>邀请</span></button>
        <button data-push="dc-events" data-params='${P1({ id: c.id })}'>${I('calendar', 18)}<span>${evN ? evN + ' 个活动' : '活动'}</span></button>
        ${c.club ? `<button data-push="club-detail" data-params='${P1({ id: c.club })}'>${I('people', 18)}<span>俱乐部</span></button>` : `<button data-push="dc-notify" data-params='${P1({ id: c.id })}'>${I('bell', 18)}<span>通知</span></button>`}
      </div>
      ${DC.boostHtml ? DC.boostHtml(c) : ''}
      ${state === 'offline' ? `<div class="banner err" style="margin:12px 12px 0">${I('wifioff', 16)}网络未连接，显示的是缓存内容</div>` : ''}
      <div class="dc-acts"><div class="searchf">${I('search', 15)}<input placeholder="搜索频道" aria-label="搜索频道" data-dc-search=".dc-ch[data-dc-name]"></div><button class="glass-btn" data-push="dc-channel-create" data-params='${esc(JSON.stringify({ id: c.id }))}' aria-label="创建频道">${I('plus', 18)}</button></div>
      ${cats}
      <div class="state-box" data-dc-none hidden style="margin:20px 12px;padding:20px"><b style="font-size:16px">没有找到频道</b><p>换个关键词试试</p></div>`;
  }
  function inner(state) {
    if (state === 'loading') return `<nav class="dc-rail">${'<span class="dc-sk" style="width:48px;height:48px;border-radius:24px;flex:0 0 auto"></span>'.repeat(5)}</nav><div class="dc-panel"><div class="dc-sk" style="height:128px"></div><div class="gap12" style="padding:16px 14px">${[60, 80, 70, 50, 75, 65].map((w) => `<div class="dc-sk" style="height:18px;width:${w}%;border-radius:8px"></div>`).join('')}</div></div>`;
    if (state === 'dm') DC.sel = 'dm';
    if (state === 'empty' && DC.sel !== 'dm') return rail(state) + `<div class="dc-panel">${ui.empty({ icon: 'people', title: '还没有加入任何服务器', detail: '每个俱乐部都是一个服务器，加入后频道会出现在左侧', action: { label: '去发现俱乐部', on: { tab: 'clubs' } } })}<div class="pad"><button class="btn secondary" data-push="channel-create">${I('plus', 18)}创建频道</button></div></div>`;
    const svs = servers();
    if (DC.sel !== 'dm' && !svs.find((c) => c.id === DC.sel)) DC.sel = svs[0] ? svs[0].id : 'dm';
    const c1 = CH.convs.c1;
    if (state === 'muted' && c1 && !c1.muted) { c1.muted = true; DC.stateMuted = true; } else if (state !== 'muted' && DC.stateMuted && c1) { c1.muted = false; DC.stateMuted = false; }
    const cur = CH.convs[DC.sel];
    return rail(state) + `<div class="dc-panel">${DC.sel === 'dm' || !cur ? (DC.msgPanel ? DC.msgPanel(state) : dmPanel()) : serverPanel(cur, state)}</div>`;
  }
  function bindRoot(root, ctx) {
    root.querySelectorAll('[data-dc-search]').forEach((inp) => inp.addEventListener('input', () => {
      const q = inp.value.trim().toLowerCase(); let n = 0;
      root.querySelectorAll(inp.dataset.dcSearch).forEach((r) => { const hit = !q || r.textContent.toLowerCase().includes(q); r.hidden = !hit; if (hit) n++; });
      root.querySelectorAll('.dc-cat').forEach((g) => { g.hidden = !!q && !g.querySelector('.dc-ch[data-dc-name]:not([hidden])'); });
      const none = root.querySelector('[data-dc-none]'); if (none) none.hidden = n > 0;
    }));
    DC.state = ctx.state;
  }
  DC.redraw = (root, anim) => {
    const dc = root && root.querySelector('[data-dc]'); if (!dc) return;
    const old = dc.querySelector('.dc-panel'); const y = old ? old.scrollTop : 0;
    dc.innerHTML = inner(DC.state || 'normal');
    const pn = dc.querySelector('.dc-panel');
    if (anim) pn.classList.add('in'); else pn.scrollTop = y;
    bindRoot(root, { state: DC.state || 'normal' });
  };
  DC.refreshRoot = () => { const r = document.querySelector('#stack > .screen[data-page="channel"]'); if (r && !['loading', 'signed-out'].includes(DC.state)) DC.redraw(r, false); };
  CH.acts.dcServer = (id, el, top) => { if (DC.state === 'empty' && id !== 'dm') return; DC.sel = id; if (DC.state === 'dm') DC.state = 'normal'; DC.redraw(top, true); };
  CH.acts.dcCat = (k, el) => { DC.closed[k] = !DC.closed[k]; const g = el.closest('.dc-cat'); g.classList.toggle('closed', DC.closed[k]); el.setAttribute('aria-expanded', String(!DC.closed[k])); };
  CH.acts.dcMute = (id) => { const c = CH.convs[id]; if (!c) return; c.muted = !c.muted; P.toast(c.muted ? '已开启免打扰 · @提及仍会提醒' : '已恢复通知'); DC.refreshRoot(); };
  CH.acts.dcReadAll = (id) => { const c = CH.convs[id]; if (!c) return; subConvs(c).forEach((s) => { s.unread = 0; s.mention = 0; }); P.toast('已全部标为已读'); DC.refreshRoot(); };

  const root = P.pages.channel;
  Object.assign(root, {
    title: '频道', area: '核心', route: null, large: false, nav: false,
    states: ['normal', 'dm', 'muted', 'offline', 'loading', 'empty', 'signed-out'],
    refs: {},
    render: ({ state, params }) => {
      if (params && params.sel && P.chan.convs[params.sel]) DC.sel = params.sel;
      DC.state = state;
      if (state === 'signed-out') return `<div style="padding-top:70px">${ui.signedOut({ detail: '登录后查看俱乐部服务器、频道和消息' })}</div>`;
      const back = params && params.from === 'club' ? `<div class="dc-backbar"><button class="glass-btn plain" data-back aria-label="返回俱乐部">${P.icon('back', 22)}<span>俱乐部</span></button></div>` : ''; // owner 12-12: opened from a club → a way back
      return `${back}<div class="dc${back ? ' dc-pushed' : ''}" data-dc>${inner(state)}</div>`;
    },
    bind: (r, ctx) => { if (ctx.state !== 'signed-out' && ctx.state !== 'loading') bindRoot(r, ctx); },
  });
  delete root.sheets;

  /* ---------------- channel-chat: Discord message rendering ---------------- */
  const baseMsg = CH.msgHtml;
  function fmt(s) { return esc(s).replace(/@([^\s@]+)/g, '<span class="mention">@$1</span>'); }
  function timeLabel(c, m, idx, o) {
    if (o.anim && idx === c.msgs.length - 1) return '刚刚';
    for (let i = idx; i >= 0; i--) if (c.msgs[i].time) return c.msgs[i].time;
    return '';
  }
  function embed(c, m) {
    if (m.type === 'location') return `<div class="channel-card" style="--acc:#0A84FF" ${CH.act('navTo', { name: m.name, addr: m.addr })} data-mid="${m.id}" role="button" aria-label="导航到${esc(m.name)}"><div class="dc-embed-t">位置</div><div class="bd"><span class="pinic">${I('pin', 20)}</span><div><b>${esc(m.name)}</b><span>${esc(m.addr || '')}</span></div></div><div class="ft">导航过去 ›</div></div>`;
    if (m.type === 'route' || m.type === 'signup') {
      const tp = CH.topic(m.topic);
      return `<div class="channel-card" style="--acc:#30D158" ${CH.act('openRoute', { id: tp.id, signup: m.type === 'signup' })} data-mid="${m.id}" role="button" aria-label="查看路线"><div class="dc-embed-t">${m.type === 'signup' ? '报名成功' : '城瘾路线'}</div><div class="bd"><div><b>${esc(tp.title)}</b><span>${(3 + tp.price / 20).toFixed(1)} km · ${4 + (tp.price % 4)} 个点</span></div></div><div class="cv" style="background-image:url(${tp.img});margin:0 12px 12px;border-radius:6px"></div></div>`;
    }
    if (m.type === 'card') {
      const k = m.card;
      return `<div class="channel-card" style="--acc:#FF9F0A" ${CH.act('cardOpen', k.push)} data-mid="${m.id}" role="button"><div class="dc-embed-t">活动通知</div><div class="bd"><div><b>${esc(k.title)}</b><span>${esc(k.sub)}</span>${k.meta ? `<span>${esc(k.meta)}</span>` : ''}</div></div><div class="ft">${esc(k.btn || '查看详情')} ›</div></div>`;
    }
    return '';
  }
  const groupable = ['text', 'image', 'voice', 'location', 'route', 'signup', 'card'];
  CH.msgHtml = (c, m, opts) => {
    if (!c || c.kind !== 'channel') return baseMsg(c, m, opts);
    const o = opts || {};
    const idx = c.msgs.indexOf(m);
    const prev = idx > 0 ? c.msgs[idx - 1] : null;
    const anim = o.anim ? ' channel-recv-in' : '';
    const div = m.time && !o.noTime ? `<div class="dc-div"><span>${esc(m.time)}</span></div>` : '';
    if (m.type === 'recalled') return div + `<div class="dc-sys channel-sysline" data-mid="${m.id}">${I('undo', 18)}<span>${m.from === ME ? '你' : esc(CH.person(m.from).name)}撤回了一条消息${m.from === ME && m.text ? ` <button class="link" ${CH.act('reedit', m.id)}>重新编辑</button>` : ''}</span></div>`;
    if (m.type === 'sysline' || m.type === 'notice') return div + `<div class="dc-sys">${I('person-plus', 18)}<span>${esc(m.text)}</span></div>`;
    const grouped = prev && prev.from === m.from && !m.time && !m.replyTo && groupable.includes(prev.type) && groupable.includes(m.type);
    const p = CH.person(m.from);
    const role = CH.roleOf(c, m.from);
    const [tag, color] = ROLE[role];
    const at = m.type === 'text' && /@(探索者|所有人)/.test(m.text || '') && m.from !== ME;
    const reply = m.replyTo ? (() => { const q = c.msgs.find((x) => x.id === m.replyTo); return q ? `<div class="dc-reply" ${CH.act('jumpTo', q.id)}>${dcav(q.from).replace(/ data-chanact="profile" data-chanarg='[^']*'/, '')}<b>${esc(q.from === ME ? P.data.me.name : CH.person(q.from).name)}</b><span>${esc(CH.previewMsg(q))}</span></div>` : ''; })() : '';
    const hd = grouped ? '' : `<div class="dc-hd"><b style="color:${color || 'var(--ink)'}" ${m.from === ME ? '' : CH.act('profile', m.from)}>${esc(m.from === ME ? P.data.me.name : p.name)}</b>${tag ? `<span class="dc-tag ${role}">${tag}</span>` : ''}<time>${esc(timeLabel(c, m, idx, o))}</time></div>`;
    let body;
    if (['location', 'route', 'signup', 'card'].includes(m.type)) body = embed(c, m);
    else if (m.type === 'image') body = `<div class="channel-bubble img" data-mid="${m.id}" tabindex="0" ${CH.act('viewImg', m.id)}><img src="${m.src}" alt="图片">${m.progress != null && m.progress < 100 ? `<div class="up">${m.progress}%</div>` : ''}</div>`;
    else if (m.type === 'voice') body = `<div class="channel-bubble" data-mid="${m.id}" tabindex="0" ${CH.act('playVoice', m.id)}><div class="channel-voice">${I('mic', 16)}<span class="bars">${[6, 12, 9, 15, 7, 11, 5].map((h) => `<i style="height:${h}px"></i>`).join('')}</span><span class="small">${m.dur}″</span>${m.unplayed && m.from !== ME ? '<span class="channel-unplayed" aria-label="未播放"></span>' : ''}</div></div>`;
    else body = `<div class="channel-bubble" data-mid="${m.id}" tabindex="0">${fmt(m.text || '')}</div>`;
    const reacts = m.reacts && Object.keys(m.reacts).length ? `<div class="channel-reacts">${Object.entries(m.reacts).map(([e, ws]) => `<span class="${ws.includes(ME) ? 'mine' : ''}" ${CH.act('react', { id: m.id, e })} role="button" aria-label="${e} ${ws.length}">${e} ${ws.length}</span>`).join('')}</div>` : '';
    const st = m.from === ME ? (m.sending ? '<div class="dc-st"><i class="channel-spin" aria-hidden="true"></i>发送中…</div>' : m.failed ? `<div class="dc-st"><button class="channel-fail" ${CH.act('resend', m.id)}>${I('warn', 14)}发送失败，点此重试</button></div>` : '') : '';
    const gut = grouped ? `<span class="dc-gut">${esc((timeLabel(c, m, idx, o).split(' ').pop()) || '')}</span>` : CH.avatarHtml(m.from);
    return div + `<div class="channel-row dc-msg${grouped ? ' grp' : ''}${at ? ' at' : ''}${m.sending ? ' sending' : ''}${anim}" data-row="${m.id}">${reply}${gut}<div class="dc-col">${hd}${body}${reacts}${st}</div></div>`;
  };

  /* ---------------- channel-chat page ---------------- */
  const chat = P.pages['channel-chat'];
  const baseBind = chat.bind;
  const label = (c) => c.chName || '闲聊';
  const roster = (ctx) => {
    const c = CH.conv(ctx.params, 'channel'); const s = CH.server(c);
    const groups = { owner: [], admin: [], bot: [], member: [] };
    (s.members || []).forEach((k) => groups[CH.roleOf(s, k)].push(k));
    const names = { owner: '群主', admin: '管理员', bot: '官方', member: '成员' };
    return `<h4>成员 · ${(s.members || []).length}</h4><div class="searchf" style="margin:0 16px 4px">${I('search', 16)}<input placeholder="搜索成员" aria-label="搜索成员" data-chan-filter=".dc-roster .mem"></div><div class="dc-roster">${Object.entries(groups).filter(([, ks]) => ks.length).map(([r, ks]) => `<div class="grp">${names[r]} — ${ks.length}</div>${ks.map((k) => `<div class="mem${online[k] ? '' : ' off'}" ${k === ME ? '' : CH.act('profile', k)} role="button"><span class="ava">${dcav(k).replace(/ data-chanact="profile" data-chanarg='[^']*'/, '')}<i class="${online[k] ? '' : 'off'}"></i></span><div><b style="color:${ROLE[r][1] || 'var(--ink)'}">${esc(k === ME ? P.data.me.name + '（我）' : CH.person(k).name)}</b><span>${online[k] ? '在线' : '离线'} · ${esc(CH.person(k).level || P.data.me.level)}</span></div></div>`).join('')}`).join('')}</div>`;
  };
  Object.assign(chat, {
    large: false,
    nav: (ctx) => {
      const c = CH.conv(ctx.params, 'channel'); const s = CH.server(c);
      return { title: '', left: `<button class="glass-btn" data-back aria-label="返回">${I('back', 21)}</button><div class="dc-title" role="button" data-push="dc-channel-settings" data-params='${esc(JSON.stringify({ id: c.id }))}'><b>${chIcon(c.chType || 'text', 17)}${esc(label(c))}</b><small>${esc(s.name)} ›</small></div>`, right: [{ icon: 'search', label: '搜索消息', on: { push: 'dc-search', params: JSON.stringify({ id: s.id }) } }, { icon: 'people', label: '成员', on: { sheet: 'dcRoster' } }, { icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '频道设置', push: 'dc-channel-settings', params: JSON.stringify({ id: c.id }) }, { t: '活动与日历', push: 'dc-events', params: JSON.stringify({ id: s.id }) }].concat(s.club ? [{ t: '查看俱乐部主页', push: 'club-detail', params: JSON.stringify({ id: s.club }) }] : []).concat([{ t: '在当前频道中搜索', sheet: 'chanSearch' }, { t: c.muted ? '恢复通知' : '频道免打扰', chanact: 'dcMute', chanarg: c.id }]) } } }] };
    },
    sheets: Object.assign({}, chat.sheets, {
      dcRoster: roster,
      chanSearch: () => `<h4>搜索 #${esc(CH.session ? label(CH.session.c) : '')}</h4><div class="searchf" style="margin-bottom:10px">${I('search', 16)}<input placeholder="搜索消息" aria-label="搜索消息" data-chan-filter=".channel-srow"></div><div class="channel-sheet-list">${(CH.session ? CH.session.c.msgs : []).filter((m) => m.type === 'text').map((m) => `<div class="channel-srow" ${CH.act('jumpTo', m.id)} role="button"><div class="tx"><b>${esc(m.from === ME ? P.data.me.name : CH.person(m.from).name)}</b><span>${esc(m.text)}</span></div></div>`).join('')}<div class="state-box" data-chan-none hidden style="margin:10px 16px;padding:20px"><b style="font-size:16px">没有找到相关消息</b></div></div>`,
    }),
    render: (ctx) => {
      const { state, params } = ctx;
      if (state === 'signed-out') return ui.signedOut({ detail: '登录后查看俱乐部频道和消息' });
      const c = CH.conv(params, 'channel'); const s = CH.server(c); CH.subsFor(s);
      const name = label(c);
      const welcome = `<div class="dc-welcome"><div class="big">${chIcon(c.chType || 'text', 34)}</div><b>欢迎来到 #${esc(name)}！</b><p>这是「${esc(s.name)}」#${esc(name)} 频道的开始。${c.readonly ? '只有群主和管理员可以在这里发言。' : ''}</p></div>`;
      let body;
      if (state === 'loading') body = `<div class="gap12" style="padding:12px 16px">${[70, 52, 80, 44].map((w) => `<div class="row" style="align-items:flex-start"><div class="sk" style="width:40px;height:40px;border-radius:50%"></div><div class="gap8" style="flex:1"><div class="sk" style="height:14px;width:30%"></div><div class="sk" style="height:16px;width:${w}%"></div></div></div>`).join('')}</div>`;
      else if (state === 'error') body = ui.error({ title: '频道消息加载失败' });
      else if (state === 'not-member') body = ui.noPermission({ title: '加入俱乐部后可查看频道', detail: '这个频道只对俱乐部成员开放', action: { label: '去加入俱乐部', on: { push: 'club-detail', params: JSON.stringify({ id: s.club || 'c1' }) } } });
      else if (state === 'empty') body = welcome + ui.empty({ icon: 'bubble', title: '还没有消息', detail: '发第一条消息，和大家打个招呼吧', action: { label: '👋 打个招呼', on: { chanact: 'hello' } } });
      else body = `${welcome}${CH.msgsHtml(c)}${state === 'ended' ? `<div class="dc-sys">${I('flag', 18)}<span>活动已结束，频道已归档</span></div>` : ''}`;
      const pinned = s.notice && !['loading', 'error', 'not-member', 'empty'].includes(state) && !c.sub ? `<div class="channel-pinned" data-sheet="chanNotice" role="button" aria-label="置顶公告">${I('megaphone', 18)}<div class="tx"><b>置顶公告</b><span>${esc(s.notice)}</span></div>${I('chev', 14)}</div>` : '';
      const muted = (state === 'muted' || c.muted || s.muted) ? `<div class="banner info" style="margin:0 12px 6px">${I('bell-slash', 16)}已开启免打扰，@提及仍会提醒 <button class="link" style="margin-left:auto" ${CH.act('muteConv', c.id)}>恢复提醒</button></div>` : '';
      const offline = state === 'offline' ? ui.offline() : '';
      const ro = state === 'readonly' || c.readonly ? (c.chType === 'announce' ? `<span style="display:flex;flex-direction:column;gap:8px;align-items:center;width:100%"><span>${I('megaphone', 14)} 关注此公告频道，在你的服务器里也能收到更新</span><button class="btn ${c.followed ? 'secondary' : 'primary'} small" style="height:40px;width:100%" ${CH.act('dcFollow', c.id)}>${c.followed ? '已关注' : '关注'}</button></span>` : `${I('lock', 14)}你没有在此频道发言的权限`) : state === 'ended' ? '频道已归档，不能再发送消息' : '';
      const comp = CH.composer(state === 'empty' || state === 'muted' ? 'normal' : state, { readonly: ro ? ' ' : '', placeholder: `发消息到 #${name}` }).replace('<div class="channel-tip"> </div>', `<div class="channel-tip">${ro}</div>`);
      return `${pinned}${muted}<div class="channel-wrap">${offline}<div class="channel-msgs" aria-live="polite">${body}</div><button class="dc-jump" hidden ${CH.act('dcJump')}>${I('down', 14)}跳到最新消息</button>${comp}</div>`;
    },
    bind: (r, ctx) => {
      r.classList.add('dc-chat');
      if (baseBind) baseBind(r, ctx);
      const pill = r.querySelector('.dc-jump');
      if (pill) r.addEventListener('scroll', () => { pill.hidden = r.scrollHeight - r.scrollTop - r.clientHeight < 260; }, { passive: true });
    },
  });
  CH.acts.dcFollow = (id, el) => { const c = CH.convs[id]; if (!c) return; c.followed = !c.followed; el.className = 'btn ' + (c.followed ? 'secondary' : 'primary') + ' small'; el.textContent = c.followed ? '已关注' : '关注'; P.toast(c.followed ? '已关注 · 新公告会同步到你的私信' : '已取消关注'); };
  CH.acts.dcJump = (a, el, top) => CH.scrollBottom(top, true);
})(window.Proto);
