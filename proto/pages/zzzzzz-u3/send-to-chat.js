/* u3 · send-to-chat (发给朋友), 12-22.
   Spec: handoff/u3b/send-to-chat.md + send-to-chat.html phone 1 (proto/u3-spec-1222). Phone 2 (how it arrives) is the chat lane's.
   One sheet that every share button opens: the item as a picture card on top, the last eight chats as 62 pt pictures
   (tap to pick, tap again to let go, at most nine), search for friends and groups, then the mini-program's own share
   targets (微信好友 · 朋友圈 · 复制链接 · 生成海报 · 更多), one optional line (≤ 200) and one send button.
   - `P.sheets.share` is replaced here, so every existing data-sheet="share" / {sheet:'share'} opens this sheet. Share
     sheets inside games and export pages keep the old sheet (see KEEP_OLD); pages with their own `sheets.share`
     (play-session, roam tools) are not touched because a page's own sheet wins.
   - Also a page id `send-to-chat` (present: 'sheet') so other pages can push it with an item:
     P.nav.push('send-to-chat', {kind:'theme'|'event'|'club'|'route'|'photo', id, title, line, picture}) and so every state
     has a link: #/send-to-chat?state=<state>.
   - Sending (prototype only): one send per chat, each with its own client id; a failed chat keeps its client id for
     retry. Sample: 林野's first send does not go through so the retry path can be tried; everything else is sent.
   Sample people are prototype data only. CSS is scoped under `.u3-stc` (the sheet is not a .screen) with prefix u3-. */
(function (P) {
  'use strict';
  const ID = 'send-to-chat';
  const esc = P.esc || ((s) => String(s == null ? '' : s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c])));
  const A = (n) => (P.img ? P.img(n) : 'assets/' + n);
  const MAX = 9;
  const MAXLEN = 200;
  const OLD_SHARE = P.sheets && P.sheets.share;

  /* ---------------- icons (kit sprite, line style) ---------------- */
  const SV = {
    x: '<path d="M6 6l12 12M18 6L6 18"/>',
    search: '<circle cx="11" cy="11" r="6.5"/><path d="M16 16l4.5 4.5"/>',
    chat: '<path d="M5 5h14v11h-7l-4 4v-4H5z"/>',
    photo: '<rect x="4" y="5" width="16" height="14" rx="3"/><path d="M5 17l4.5-4.5 3 3 2.5-2.5 4 4"/><circle cx="15.5" cy="9" r="1.2"/>',
    link: '<path d="M10 14a4 4 0 0 0 5.7 0l3-3A4 4 0 0 0 13 5.3l-1 1"/><path d="M14 10a4 4 0 0 0-5.7 0l-3 3A4 4 0 0 0 11 18.7l1-1"/>',
    qr: '<rect x="4" y="4" width="6" height="6" rx="1"/><rect x="14" y="4" width="6" height="6" rx="1"/><rect x="4" y="14" width="6" height="6" rx="1"/><path d="M14 14h2.5v2.5M20 14v.01M14 20h.01M17.5 20H20v-2.5"/>',
    share: '<path d="M12 15V4M8 7.5L12 3.8l4 3.7"/><path d="M7 11H5.5v9h13v-9H17"/>',
    warn: '<path d="M12 8v5M12 16.5h.01"/><circle cx="12" cy="12" r="8.5"/>',
    wifi: '<path d="M4 9.5a12 12 0 0 1 16 0M7 12.8a7.5 7.5 0 0 1 10 0M10 16a3 3 0 0 1 4 0M12 19h.01M4 4l16 16"/>',
  };
  const ic = (k, s) => `<svg class="u3-i" width="${s || 20}" height="${s || 20}" viewBox="0 0 24 24" aria-hidden="true">${SV[k]}</svg>`;

  /* ---------------- CSS: only the _kit.html rules used, scoped ---------------- */
  if (!document.getElementById('u3-stc-css')) {
    const R = (sel, body) => sel.split(',').map((x) => `.u3-stc ${x.trim()}`).join(',') + `{${body}}`;
    const st = document.createElement('style');
    st.id = 'u3-stc-css';
    st.textContent = [
      /* the sheet frame: proto's tall sheet (#1c1c1e, 38 px top corners) — this body fills it and pins its own footer */
      '.sheet.tall[data-sheet-name="share"],.sheet.tall[data-sheet-name="__page:send-to-chat"]{overflow:hidden!important;padding:0!important}',
      '.u3-stc{position:absolute;inset:0;display:flex;flex-direction:column;background:#1c1c1e;color:#fff;font-family:-apple-system,BlinkMacSystemFont,"PingFang SC","Helvetica Neue",sans-serif;-webkit-font-smoothing:antialiased;text-align:left}',
      /* 文字大小 (review panel): the sheet scales like the pages do */
      '.phone.ts-big .u3-stc>*{zoom:var(--ts)}',
      R('button', 'font:inherit;color:inherit;border:0;background:none;padding:0;margin:0;cursor:pointer;-webkit-tap-highlight-color:transparent'),
      R('.u3-i', 'stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto;display:block'),
      R('.u3-body', 'flex:1;min-height:0;overflow-y:auto;overflow-x:hidden;scrollbar-width:none;overscroll-behavior:contain;padding-bottom:16px'),
      R('.u3-body::-webkit-scrollbar', 'display:none'),
      /* header: ✕ · 发给朋友 · search */
      R('.u3-sh', 'display:grid;grid-template-columns:44px 1fr 44px;align-items:center;padding:19px 14px 0;flex:0 0 auto'),
      R('.u3-sh b', 'text-align:center;font-size:17px;font-weight:600'),
      R('.u3-hit,.u3-cancel,.u3-msg .rt,.b-fg button', 'background:none!important;box-shadow:none!important;border:0!important;outline-offset:2px'),
      /* proto.css gives every sheet ✕ one 40 px glass look; the drawing's ✕ is the kit's 36 px circle in a 44 pt target */
      '.sheet .u3-stc .u3-hit[data-close][aria-label]{width:44px!important;height:44px!important;min-width:44px!important;border:0!important;background:none!important;box-shadow:none!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important;display:flex!important}',
      '.sheet .u3-stc .u3-hit[data-close][aria-label] svg{width:18px!important;height:18px!important}',
      R('.u3-hit', 'width:44px;height:44px;display:flex;align-items:center;justify-content:center'),
      R('.u3-c', 'border-radius:50%;background:rgba(44,44,46,.72);display:flex;align-items:center;justify-content:center;color:#fff;flex:0 0 auto;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14)'),
      R('.u3-hit:active .u3-c', 'transform:scale(.96)'),
      /* search mode */
      R('.u3-srch', 'display:flex;align-items:center;gap:10px;padding:19px 16px 0;flex:0 0 auto'),
      R('.u3-sf', 'flex:1;height:44px;border-radius:22px;background:#2c2c2e;display:flex;align-items:center;gap:8px;padding:0 14px;color:#8e8e93'),
      R('.u3-sf input', 'flex:1;min-width:0;height:44px;border:0;background:none;color:#fff;font:inherit;font-size:16px;outline:none;padding:0'),
      R('.u3-sf input::placeholder', 'color:#8e8e93'),
      R('.u3-cancel', 'font-size:16px;min-height:44px;padding:0 2px'),
      /* the item */
      R('.b-pc', 'margin:12px 16px 0;aspect-ratio:288/158;max-height:220px;border-radius:26px;background:#2c2c2e center/cover no-repeat;position:relative;overflow:hidden;flex:0 0 auto'),
      R('.b-pc:after', 'content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0) 25%,rgba(0,0,0,.9))'),
      R('.b-pc.ph:after', 'display:none'),
      R('.b-pc div', 'position:absolute;left:16px;right:16px;bottom:13px;z-index:2;font-size:19px;font-weight:700;line-height:1.25;overflow:hidden;text-overflow:ellipsis'),
      R('.b-pc small', 'display:block;font-size:13px;font-weight:400;color:#d1d1d6;white-space:nowrap;overflow:hidden;text-overflow:ellipsis'),
      /* people */
      R('.b-fg', 'display:grid;grid-template-columns:repeat(4,1fr);gap:16px 4px;padding:18px 12px 8px'),
      R('.b-fg button', 'display:flex;flex-direction:column;align-items:center;gap:6px;font-size:12.5px;color:#d1d1d6;position:relative;min-width:0;min-height:44px'),
      R('.b-fg .nm', 'max-width:100%;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;line-height:1.25'),
      R('.u3-av', 'width:62px;height:62px;border-radius:50%;object-fit:cover;flex:0 0 auto;display:block;transition:transform .3s cubic-bezier(.2,.9,.25,1.2),box-shadow .2s'),
      R('.u3-ini', 'background:#3a3a3c;color:#fff;font-weight:600;font-size:24px;display:flex;align-items:center;justify-content:center'),
      R('.b-fg .on .u3-av', 'transform:scale(.88);box-shadow:0 0 0 3px #1c1c1e,0 0 0 5px #fff'),
      R('.b-fg button:after', 'content:"";position:absolute;right:calc(50% - 34px);top:40px;width:22px;height:22px;border-radius:50%;background:#fff url("data:image/svg+xml,%3Csvg xmlns=\'http://www.w3.org/2000/svg\' viewBox=\'0 0 24 24\' fill=\'none\' stroke=\'%23000\' stroke-width=\'3\' stroke-linecap=\'round\'%3E%3Cpath d=\'M6 12.5l4 4L18 8\'/%3E%3C/svg%3E") center/16px no-repeat;transform:scale(0);opacity:0;transition:transform .35s cubic-bezier(.2,.9,.25,1.3),opacity .15s'),
      R('.b-fg .on:after', 'transform:scale(1);opacity:1'),
      R('.b-fg[aria-disabled="true"] button', 'pointer-events:none'),
      R('.u3-none', 'padding:28px 16px 18px;text-align:center;color:#8e8e93;font-size:15px'),
      R('.u3-find', 'margin:18px 16px 6px;width:calc(100% - 32px);height:44px;border-radius:22px;background:#2c2c2e;display:flex;align-items:center;justify-content:center;gap:8px;font-size:15px;font-weight:600'),
      /* the mini-program's targets */
      R('.b-ot', 'display:flex;gap:8px;padding:8px 16px 0;overflow-x:auto;scrollbar-width:none'),
      R('.b-ot::-webkit-scrollbar', 'display:none'),
      R('.b-ot button', 'flex:0 0 auto;padding:0 15px;height:44px;border-radius:22px;background:#2c2c2e;display:flex;align-items:center;justify-content:center;gap:8px;font-size:14.5px;font-weight:600'),
      R('.b-ot button:active,.u3-find:active', 'transform:scale(.96)'),
      /* footer */
      R('.b-sf', 'flex:0 0 auto;background:#1c1c1e;border-top:.5px solid #38383a;padding:10px 16px calc(var(--safe-b,20px) + 6px)'),
      R('.u3-msg', 'display:flex;align-items:center;gap:8px;min-height:36px;margin:-2px 0 8px;font-size:14px;color:#8e8e93'),
      R('.u3-msg b', 'flex:1;font-weight:400;min-width:0'),
      R('.u3-msg .rt', 'color:#fff;font-weight:600;min-height:44px;padding:0 4px;margin:-4px 0'),
      R('.u3-in', 'display:block;width:100%;margin:0 0 10px;height:42px;border-radius:21px;background:#2c2c2e;border:0;padding:0 14px;color:#fff;font:inherit;font-size:16px;outline:none'),
      R('.u3-in::placeholder', 'color:#8e8e93'),
      R('.wbtn', 'width:100%;height:52px;border-radius:26px;background:#fff;color:#000;font-weight:600;font-size:16px;display:flex;align-items:center;justify-content:center;gap:8px;transition:opacity .2s,transform .2s'),
      R('.wbtn .t', 'white-space:nowrap;overflow:hidden;text-overflow:ellipsis;max-width:100%'),
      R('.wbtn:active', 'transform:scale(.97)'),
      R('.wbtn[aria-disabled="true"]', 'opacity:.4;pointer-events:none'),
      R('.wbtn.busy', 'pointer-events:none'),
      R('.u3-spin', 'width:18px;height:18px;border-radius:50%;border:2px solid rgba(0,0,0,.2);border-top-color:#000;animation:u3stc-ro .8s linear infinite;box-sizing:border-box;display:block;flex:0 0 auto'),
      '@keyframes u3stc-ro{to{transform:rotate(360deg)}}',
      /* 已发送 · 打开聊天 (below the island) */
      '.u3-stc-done{position:absolute;left:50%;top:58px;transform:translate(-50%,-14px);opacity:0;z-index:90;display:flex;align-items:center;gap:14px;padding:0 8px 0 18px;min-height:48px;border-radius:24px;background:#2c2c2e;color:#fff;font-size:15px;font-weight:600;box-shadow:0 10px 30px rgba(0,0,0,.45);transition:transform .45s cubic-bezier(.2,.9,.25,1.15),opacity .2s;white-space:nowrap;pointer-events:none;font-family:-apple-system,BlinkMacSystemFont,"PingFang SC",sans-serif}',
      '.u3-stc-done.on{transform:translate(-50%,0);opacity:1;pointer-events:auto}',
      '.u3-stc-done button{font:inherit;font-size:15px;font-weight:600;border:0;background:#fff;color:#000;border-radius:18px;min-height:36px;padding:0 14px;cursor:pointer}',
    ].join('\n');
    document.head.appendChild(st);
  }

  /* ---------------- sample data (prototype only) ---------------- */
  // the last eight chats, newest first (drawing order)
  const RECENT = [
    { id: 'u-ayou', name: '阿柚', av: 'member/memoji-2.webp' },
    { id: 'g-waitan', name: '外滩夜行', av: 'club_apply_hero.jpg', group: true },
    { id: 'u-linye', name: '林野', av: 'member/memoji-1.webp', flaky: true },
    { id: 'u-laozhou', name: '老周', av: 'member/memoji-3.webp' },
    { id: 'u-xiaobei', name: '小北', ini: '北' },
    { id: 'g-weekend', name: '周末小队', av: 'midlife-day.jpg', group: true },
    { id: 'u-linxia', name: '林夏', ini: '夏' },
    { id: 'u-momo', name: '墨墨', ini: '墨' },
  ];
  // more friends and groups that search finds; `requestsOnly` people only accept message requests and are never listed
  const MORE = [
    { id: 'u-ajie', name: '阿杰', ini: '杰' },
    { id: 'u-xiaolin', name: '小林', av: 'member/avatar-default.webp' },
    { id: 'g-suzhouhe', name: '苏州河摄影社', av: 'shanghai-slice.jpg', group: true },
    { id: 'u-linmu', name: '林木', ini: '木', requestsOnly: true },
  ];
  const ALL = RECENT.concat(MORE);
  const byId = (id) => ALL.find((c) => c.id === id);

  /* the item from the page that opened the sheet (params win; else the page's own sample data) */
  const KIND_OF = {
    'topic-detail': 'theme', 'template-detail': 'theme', 'club-topic-detail': 'theme', 'studio-catalog-detail': 'theme', 'project-detail': 'theme',
    'info-detail': 'theme', 'topic-merchant-info': 'theme', 'topic-pricing': 'theme',
    'activity-detail': 'event', 'official-detail': 'event', 'dc-event': 'event', 'club-events': 'event',
    'club-detail': 'club', 'club-members': 'club', 'club-roles': 'club', 'club-transfer': 'club', 'club-badges': 'club', 'club-governance': 'club',
    'official-route': 'route', 'official-routes': 'route', 'roam-record': 'route',
    'chat-photos': 'photo', 'post-detail': 'photo',
  };
  // games and export pages keep the old share sheet (nothing from inside a game leaves the game)
  const KEEP_OLD = /^(play-|game-|xmas|monopoly|city-fog|orienteering|poi-challenge|free-explore|roam-session|roam-passport|stamp-|journey-report|impact-|crew-diary|review-o3|studio-completion|tools-|theme-picker|theme-editor)|recap|export|poster/;
  function keepOld(id) {
    const d = id && P.pages[id];
    return !!(d && (KEEP_OLD.test(id) || /玩法|游戏/.test(d.area || '')));
  }
  const D = P.data || {};
  const pick = (list, id) => (list || []).find((x) => x.id === id) || (list || [])[0];
  function itemFor(pageId, params) {
    const p = params || {};
    const kind = p.kind || KIND_OF[pageId] || 'link';
    const base = { kind, id: p.id || '' };
    if (p.title || p.picture || p.photo) return Object.assign(base, { title: p.title || (kind === 'photo' ? '照片' : ''), line: p.line || '', picture: p.picture || p.photo || '' });
    if (kind === 'theme') {
      if (p.id && D.topics) { const t = pick(D.topics, p.id); if (t) return Object.assign(base, { id: t.id, title: t.title, line: t.meta + ' · 上海', picture: t.img }); }
      return Object.assign(base, { id: 'sample-theme', title: '老建筑年份线索', line: '6 站 · 3.2 公里 · 上海', picture: A('midlife-day.jpg') });
    }
    if (kind === 'route') return Object.assign(base, { id: p.id || 'sample-route', title: '老建筑年份线索', line: '6 站 · 3.2 公里 · 上海', picture: A('midlife-day.jpg') });
    if (kind === 'event') {
      if (p.id && D.activities) { const a = pick(D.activities, p.id); if (a) return Object.assign(base, { id: a.id, title: a.title, line: a.when + ' · ' + a.where.split(' · ')[0], picture: a.img }); }
      return Object.assign(base, { id: 'sample-event', title: '外滩夜行', line: '12月26日 周六 19:30 · 老码头', picture: A('club_apply_hero.jpg') });
    }
    if (kind === 'club') {
      if (p.id && D.clubs) { const c = pick(D.clubs, p.id); if (c) return Object.assign(base, { id: c.id, title: c.name, line: c.city + ' · ' + c.members + ' 人', picture: c.img }); }
      return Object.assign(base, { id: 'sample-club', title: '外滩夜行俱乐部', line: '上海 · 86 人', picture: A('fe-night.jpg') });
    }
    if (kind === 'photo') return Object.assign(base, { title: '照片', line: '', picture: A('shanghai-slice.jpg') });
    // any other page: its title and a link, sent as a text line
    const d = P.pages[pageId];
    return Object.assign(base, { kind: 'link', id: pageId || '', title: (d && d.title) || '城印', line: '', picture: '' });
  }
  // what the server receives per kind: theme/route = card `route`; event/club = card once the server accepts it, else text + link
  const SERVER_TAKES = { event: false, club: false };
  function payloadFor(item, text) {
    if (item.kind === 'theme' || item.kind === 'route') return { type: 'card', card: 'route', topicId: item.id, text };
    if (item.kind === 'photo') return { type: 'image', url: item.picture, text };
    if (SERVER_TAKES[item.kind]) return { type: 'card', card: item.kind, id: item.id, text };
    return { type: 'text', text: [text, item.title + ' ' + 'https://chein.example/s/' + item.kind + '/' + item.id].filter(Boolean).join('\n') };
  }

  /* ---------------- state (one open sheet at a time) ---------------- */
  let S = null;
  let lastLog = [];
  let seq = 0;
  const cid = () => 'c-' + Date.now().toString(36) + '-' + (++seq);
  function fresh(state, item) {
    const s = {
      state: state || 'normal', item, picked: [], q: '', searching: false, sending: false, failed: [], cids: {}, sentLog: [],
      signedIn: D.account !== false, offline: !!(document.getElementById('phone') && document.getElementById('phone').classList.contains('offline')),
      chats: RECENT.slice(), text: '',
    };
    // review states
    if (state === 'picked-one') s.picked = ['u-ayou'];
    if (state === 'picked-several' || state === 'sending' || state === 'part-failed') s.picked = ['u-ayou', 'g-waitan', 'u-linye'];
    if (state === 'searching') { s.searching = true; s.q = '林'; }
    if (state === 'no-result') { s.searching = true; s.q = '老码头'; }
    if (state === 'sending') s.sending = true;
    if (state === 'part-failed') { s.picked = ['u-linye']; s.failed = ['u-linye']; s.cids['u-linye'] = cid(); s.text = '周六走这条？'; }
    if (state === 'signed-out') s.signedIn = false;
    if (state === 'no-chats') s.chats = [];
    if (state === 'offline') s.offline = true;
    return s;
  }

  /* ---------------- render ---------------- */
  const avatar = (c) => (c.av ? `<img class="u3-av" src="${esc(A(c.av))}" alt="">` : `<span class="u3-av u3-ini" aria-hidden="true">${esc(c.ini || c.name.slice(-1))}</span>`);
  function cardHtml(it) {
    if (!it.picture) return `<div class="b-pc" role="img" aria-label="${esc(it.title)}"><div>${esc(it.title)}${it.line ? `<small>${esc(it.line)}</small>` : ''}</div></div>`;
    if (it.kind === 'photo') return `<div class="b-pc ph" role="img" aria-label="照片" style="background-image:url('${esc(it.picture)}')"></div>`;
    return `<div class="b-pc" role="img" aria-label="${esc(it.title + (it.line ? '，' + it.line : ''))}" style="background-image:url('${esc(it.picture)}')"><div>${esc(it.title)}${it.line ? `<small>${esc(it.line)}</small>` : ''}</div></div>`;
  }
  function personBtn(c) {
    const on = S.picked.includes(c.id);
    const bad = S.failed.includes(c.id);
    return `<button class="${on ? 'on' : ''}${bad ? ' bad' : ''}" data-stc="pick" data-cid="${esc(c.id)}" aria-pressed="${on}" aria-label="${esc(c.name)}${c.group ? '，群聊' : ''}">${avatar(c)}<span class="nm">${esc(c.name)}</span></button>`;
  }
  function results() {
    const q = S.q.trim();
    if (!q) return S.chats;
    return ALL.filter((c) => !c.requestsOnly && c.name.includes(q));
  }
  function peopleHtml() {
    if (!S.signedIn) return '';
    if (S.searching) {
      const r = results();
      if (!r.length) return `<div class="u3-none" role="status">没有找到「${esc(S.q.trim())}」</div>`;
      return `<div class="b-fg" role="group" aria-label="搜索结果"${S.sending ? ' aria-disabled="true"' : ''}>${r.map(personBtn).join('')}</div>`;
    }
    if (!S.chats.length) {
      const extra = S.picked.map(byId).filter(Boolean);
      return (extra.length ? `<div class="b-fg" role="group" aria-label="已选">${extra.map(personBtn).join('')}</div>` : '') + `<button class="u3-find" data-stc="search">${ic('search', 18)}搜索朋友</button>`;
    }
    // picked people found by search stay visible after the search closes
    const shown = S.chats.slice(0, 8);
    const extra = S.picked.filter((id) => !shown.some((c) => c.id === id)).map(byId).filter(Boolean);
    return `<div class="b-fg" role="group" aria-label="最近的聊天"${S.sending ? ' aria-disabled="true"' : ''}>${extra.concat(shown).map(personBtn).join('')}</div>`;
  }
  const TARGETS = [['chat', '微信好友'], ['photo', '朋友圈'], ['link', '复制链接'], ['qr', '生成海报'], ['share', '更多']];
  const otHtml = () => `<div class="b-ot" role="group" aria-label="其他方式">${TARGETS.map(([k, t]) => `<button data-stc="target" data-t="${t}">${ic(k, 18)}${t}</button>`).join('')}</div>`;
  function headHtml() {
    if (S.searching) {
      return `<div class="u3-srch"><label class="u3-sf">${ic('search', 18)}<input type="search" data-stc-q data-no-dirty value="${esc(S.q)}" placeholder="搜索朋友和群聊" aria-label="搜索朋友和群聊" enterkeyhint="search"></label><button class="u3-cancel" data-stc="search-off">取消</button></div>`;
    }
    return `<div class="u3-sh"><button class="u3-hit" data-close aria-label="关闭"><span class="u3-c" style="width:36px;height:36px">${ic('x', 18)}</span></button><b>发给朋友</b>${S.signedIn ? `<button class="u3-hit" data-stc="search" aria-label="搜索"><span class="u3-c" style="width:36px;height:36px">${ic('search', 22)}</span></button>` : '<span></span>'}</div>`;
  }
  function label() {
    const n = S.picked.length;
    if (!n) return '选一个聊天';
    if (n === 1) { const c = byId(S.picked[0]); return '发给' + (c ? c.name : ''); }
    return '发给 ' + n + ' 个聊天';
  }
  function msgHtml() {
    if (S.offline) return `<div class="u3-msg" role="status">${ic('wifi', 18)}<b>网络未连接</b></div>`;
    if (S.failed.length && !S.sending) {
      const names = S.failed.map(byId).filter(Boolean).map((c) => c.name);
      const who = names.length > 2 ? names.slice(0, 2).join('、') + ' 等 ' + names.length + ' 个聊天' : names.join('、');
      return `<div class="u3-msg" role="alert">${ic('warn', 18)}<b>没有发给${esc(who)}</b><button class="rt" data-stc="retry">重试</button></div>`;
    }
    return '';
  }
  function footHtml() {
    if (!S.signedIn) return '';
    const off = !S.picked.length || S.offline;
    const btn = S.sending
      ? `<button class="wbtn busy" aria-label="正在发送" aria-busy="true"><span class="u3-spin"></span><span class="t">正在发送</span></button>`
      : `<button class="wbtn" data-stc="send" aria-disabled="${off}"><span class="t">${esc(label())}</span></button>`;
    return `<div class="b-sf">${msgHtml()}<input class="u3-in" data-stc-text maxlength="${MAXLEN}" value="${esc(S.text)}" placeholder="加一句话" aria-label="加一句话"${S.sending ? ' disabled' : ''}>${btn}</div>`;
  }
  function bodyHtml() {
    return `${headHtml()}<div class="u3-body">${S.searching ? '' : cardHtml(S.item)}${peopleHtml()}${S.searching ? '' : otHtml()}</div>${footHtml()}`;
  }
  function html() { return `<div class="u3-stc" data-stc-root data-close-own data-stc-state="${esc(S.state)}">${bodyHtml()}</div>`; }

  /* re-render in place, keeping focus in the search field / message */
  function paint(focusQ) {
    const root = document.querySelector('.sheet [data-stc-root]'); if (!root) return;
    const ae = document.activeElement;
    const wasText = ae && ae.matches && ae.matches('[data-stc-text]');
    const caret = wasText ? ae.selectionStart : null;
    root.innerHTML = bodyHtml();
    if (focusQ) { const q = root.querySelector('[data-stc-q]'); if (q) { q.focus(); q.setSelectionRange(q.value.length, q.value.length); } }
    if (wasText) { const t = root.querySelector('[data-stc-text]'); if (t && !t.disabled) { t.focus(); try { t.setSelectionRange(caret, caret); } catch (e) { /* noop */ } } }
  }

  /* ---------------- actions ---------------- */
  function toggle(id) {
    if (S.sending) return;
    const i = S.picked.indexOf(id);
    if (i >= 0) { S.picked.splice(i, 1); S.failed = S.failed.filter((x) => x !== id); delete S.cids[id]; }
    else {
      if (S.picked.length >= MAX) { P.toast('最多选 9 个聊天'); return; }
      S.picked.push(id);
    }
    if (P.haptic) P.haptic('selection');
    // only the tapped tile changes so its spring runs (no re-render of the grid)
    const root = document.querySelector('.sheet [data-stc-root]');
    const b = root && root.querySelector(`[data-stc="pick"][data-cid="${id}"]`);
    if (b) { b.classList.toggle('on', S.picked.includes(id)); b.classList.toggle('bad', S.failed.includes(id)); b.setAttribute('aria-pressed', String(S.picked.includes(id))); }
    const ft = root && root.querySelector('.b-sf');
    if (ft) { const tmp = document.createElement('div'); tmp.innerHTML = footHtml(); const t = ft.querySelector('[data-stc-text]'); const nb = tmp.firstElementChild; const nt = nb.querySelector('[data-stc-text]'); if (t && nt) nt.replaceWith(t); ft.replaceWith(nb); }
  }
  // one send per chat; the client id is made once per chat and kept for every retry
  function sendOne(id) {
    if (!S.cids[id]) S.cids[id] = cid();
    const c = byId(id);
    const body = Object.assign({ conversation: id, clientId: S.cids[id] }, payloadFor(S.item, S.text.trim()));
    S.sentLog.push(body);
    return new Promise((res) => setTimeout(() => {
      if (c && c.flaky && !c.retried) { c.retried = true; res({ id, ok: false }); return; }
      res({ id, ok: true });
    }, 650 + Math.random() * 350));
  }
  function send(only) {
    if (S.sending || S.offline || !S.picked.length) return;
    const targets = only || S.picked.slice();
    S.sending = true; S.failed = []; paint();
    Promise.all(targets.map(sendOne)).then((rs) => {
      S.sending = false;
      const bad = rs.filter((r) => !r.ok).map((r) => r.id);
      const good = rs.filter((r) => r.ok).map((r) => r.id);
      if (!bad.length) { done(good); return; }
      // stay open: the failed ones stay picked (same client ids), the sent ones are let go
      S.picked = S.picked.filter((x) => bad.includes(x)); S.failed = bad;
      if (P.haptic) P.haptic('warning');
      paint();
    });
  }
  function done(ids) {
    if (P.haptic) P.haptic('success');
    const first = ids.length === 1 ? byId(ids[0]) : null;
    if (P.closeOverlays) P.closeOverlays();
    lastLog = S.sentLog.slice();
    S = null;
    const phone = document.getElementById('phone') || document.body;
    let t = phone.querySelector('.u3-stc-done');
    if (!t) { t = document.createElement('div'); t.className = 'u3-stc-done'; t.setAttribute('role', 'status'); phone.appendChild(t); }
    t.innerHTML = `已发送<button data-stc-open>打开聊天</button>`;
    t.querySelector('[data-stc-open]').onclick = () => {
      t.classList.remove('on');
      if (first && !first.group && P.pages['im-chat']) P.nav.push('im-chat', { id: first.id, name: first.name });
      else if (first) P.nav.push('channel-chat', { id: first.id, name: first.name });
      else P.nav.push(P.pages['im-list'] ? 'im-list' : 'channel');
    };
    requestAnimationFrame(() => t.classList.add('on'));
    clearTimeout(t._h); t._h = setTimeout(() => t.classList.remove('on'), 4000);
  }
  function target(t) {
    const link = 'https://chein.example/s/' + S.item.kind + '/' + (S.item.id || '');
    if (t === '复制链接') { try { if (navigator.clipboard) navigator.clipboard.writeText(link).catch(() => {}); } catch (e) { /* noop */ } P.toast('已复制链接'); return; }
    if (t === '微信好友') { P.toast('打开微信…'); return; }
    if (t === '朋友圈') { P.toast('打开微信朋友圈…'); return; }
    if (t === '生成海报') { P.toast('海报已生成，长按可保存'); return; }
    if (t === '更多') { P.toast('打开系统分享'); }
  }

  /* one delegated handler: works for both ways the sheet opens (P.sheets.share and the send-to-chat page) */
  if (!window.__u3stc) {
    window.__u3stc = true;
    document.addEventListener('click', (e) => {
      const el = e.target.closest('.sheet [data-stc]'); if (!el || !S) return;
      const k = el.dataset.stc;
      if (k === 'pick') toggle(el.dataset.cid);
      else if (k === 'search') { S.searching = true; S.q = ''; paint(true); }
      else if (k === 'search-off') { S.searching = false; S.q = ''; paint(); }
      else if (k === 'send') { if (el.getAttribute('aria-disabled') !== 'true') send(); }
      else if (k === 'retry') send(S.failed.slice());
      else if (k === 'target') target(el.dataset.t);
    });
    document.addEventListener('input', (e) => {
      if (!S) return;
      if (e.target.matches('.sheet [data-stc-q]')) { S.q = e.target.value; const root = e.target.closest('[data-stc-root]'); const body = root && root.querySelector('.u3-body'); if (body) body.innerHTML = peopleHtml(); }
      else if (e.target.matches('.sheet [data-stc-text]')) S.text = e.target.value.slice(0, MAXLEN);
    });
    document.addEventListener('keydown', (e) => {
      if (!S || e.key !== 'Enter') return;
      if (e.target.matches('.sheet [data-stc-text]')) { e.preventDefault(); send(); }
    });
  }

  /* ---------------- wiring ---------------- */
  const topId = () => { const h = P.parseHash ? P.parseHash(location.hash) : null; return h ? h.id : ''; };
  /* without params the card shows what the page behind shows: its title and its first large picture */
  function fromScreen(item) {
    const scr = [...document.querySelectorAll('.stack .screen')].pop(); if (!scr) return item;
    const h = scr.querySelector('h1, h2') || scr.querySelector('.nav .t');
    const title = h ? h.textContent.replace(/\s+/g, ' ').trim() : '';
    // keep the sample line only when the page itself says it
    const txt = scr.innerText || '';
    const line = item.line && txt.includes(item.line.split(' · ')[0]) ? item.line : '';
    if (!title || title === item.title) return Object.assign({}, item, { line });
    let pic = '';
    const big = [...scr.querySelectorAll('img')].find((im) => im.getBoundingClientRect().width >= 160);
    if (big) pic = big.currentSrc || big.src;
    if (!pic) {
      const bg = [...scr.querySelectorAll('[style*="background"]')].map((el) => (el.getAttribute('style').match(/url\((['"]?)([^'")]+)\1\)/) || [])[2]).find(Boolean);
      if (bg) pic = bg;
    }
    return Object.assign({}, item, { title: title.slice(0, 40), line, picture: item.kind === 'link' ? pic : (pic || item.picture) });
  }
  P.sheets.share = function (ctx) {
    const id = topId();
    if (keepOld(id) && OLD_SHARE) return OLD_SHARE(ctx);
    const p = (ctx && ctx.params) || {};
    const base = itemFor(id, p);
    S = fresh('normal', p.title || p.id ? base : fromScreen(base));
    return { tall: true, html: html() };
  };
  // exposed for other lanes' pages and for the native mapping notes
  P.sendToChat = { itemFor, payloadFor, recent: RECENT, keepOld, log: () => (S ? S.sentLog.slice() : lastLog.slice()) };

  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, {
    'picked-one': '选了一个', 'picked-several': '选了几个', searching: '搜索中', 'no-result': '没有结果', sending: '发送中',
    'part-failed': '部分没发出', 'no-chats': '还没有聊天',
  });
  P.page({
    id: ID,
    title: '发给朋友',
    area: '频道与消息',
    route: null,
    present: 'sheet',
    sheetOpts: { title: '', tall: true },
    states: ['normal', 'picked-one', 'picked-several', 'searching', 'no-result', 'sending', 'part-failed', 'signed-out', 'no-chats', 'offline'],
    nav: { title: '' },
    render: (ctx) => {
      const p = (ctx && ctx.params) || {};
      const from = p.from && P.pages[p.from] ? p.from : (p.kind ? '' : 'topic-detail');
      S = fresh(ctx.state, itemFor(from, p));
      return html();
    },
  });
  P.parents = P.parents || {};
  P.parents[ID] = 'topic-detail';
})(window.Proto);
