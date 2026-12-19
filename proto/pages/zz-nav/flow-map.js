/* #/flow-map — the app sitemap (owner 12-19 round 4, lane N).
   地图: the seven tab roots as columns; every page sits under the page that presents it (P.parents in proto.js), with
   how it is presented (→ push · ⬒ sheet · ▣ full screen) and where it is entered from. Tapping a node plays its path:
   the tab, then each page pushed in turn, so the stack you end on is the real one and Back walks it home.
   流程: per-feature flows (invitation received / sent, sign up and play, publish, director live board, merchant
   invitation, roam, passport), each step tappable, ▶ plays the whole flow.
   Direction A 朱印, dark (player side). Review-only page: P.parents['flow-map'] = ''. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const L = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh);
  const TABS = [
    ['home', 'home', 'house', '首页', 'Home'], ['roam', 'roam', 'compass', '漫游', 'Roam'], ['clubs', 'clubs', 'people', '俱乐部', 'Clubs'],
    ['posts', 'post-feed', 'bubble', '帖文', 'Posts'], ['publish', 'template', 'plus-doc', '发布', 'Publish'], ['me', 'me', 'person', '我的', 'Me'],
    ['channel', 'channel', 'bubble', '频道', 'Channel'],
  ];
  const KIND = { push: ['→', '推入', 'push'], sheet: ['⬒', '弹层', 'sheet'], cover: ['▣', '全屏', 'full screen'], full: ['▣', '全屏', 'full screen'], tab: ['◉', '标签', 'tab'] };
  const title = (id) => { const d = P.pages[id]; return d ? (d.title || id) : id; };

  if (!document.getElementById('fm-css')) {
    const st = document.createElement('style'); st.id = 'fm-css';
    st.textContent = `
.fm{--fm-paper:#15110D;--fm-card:#231D17;--fm-ink:#F2EBDF;--fm-ink2:#B3A797;--fm-seal:#FF6F61;--fm-fill:#B8281F;--fm-jade:#5FC2A4;--fm-gold:#D9B54A;--fm-line:rgba(242,235,223,.14);color:var(--fm-ink)}
.screen[data-page="flow-map"]{background:#15110D}
.fm-seg{margin:4px 16px 12px}
.fm-legend{display:flex;flex-wrap:wrap;gap:6px 14px;margin:0 16px 14px;font:500 13px/1.3 var(--sys);color:var(--fm-ink2)}
.fm-legend b{color:var(--fm-seal);font-weight:700;margin-right:4px}
.fm-board{display:flex;gap:12px;overflow-x:auto;scroll-snap-type:x mandatory;padding:0 16px 24px;scrollbar-width:none;overscroll-behavior-x:contain}
.fm-board::-webkit-scrollbar{display:none}
.fm-col{flex:0 0 318px;scroll-snap-align:start;scroll-margin-left:16px;background:var(--fm-card);border-radius:22px;padding:14px 12px 10px;align-self:flex-start}
.fm-colhd{display:flex;align-items:center;gap:10px;padding:2px 4px 10px;border-bottom:1px solid var(--fm-line);margin-bottom:6px;width:100%;text-align:left}
.fm-colhd .ic{width:34px;height:34px;border-radius:10px;background:var(--fm-fill);color:#FFF3EA;display:grid;place-items:center;flex:none}
.fm-colhd b{font:700 19px/1.2 var(--sys);flex:1}
.fm-colhd small{font:500 13px var(--sys);color:var(--fm-ink2)}
.fm-node{display:flex;align-items:flex-start;gap:8px;width:100%;text-align:left;padding:8px 6px 8px calc(6px + var(--d) * 14px);border-radius:12px;position:relative;min-height:44px}
.fm-node:active{background:rgba(255,255,255,.06);transform:scale(.98)}
.fm-node::before{content:"";position:absolute;left:calc(var(--d) * 14px - 3px);top:0;bottom:50%;width:8px;border-left:1.5px solid var(--fm-line);border-bottom:1.5px solid var(--fm-line);border-bottom-left-radius:6px;display:var(--rail,block)}
.fm-node .k{flex:none;width:22px;height:22px;border-radius:7px;display:grid;place-items:center;font:700 13px/1 var(--sys);background:rgba(255,111,97,.14);color:var(--fm-seal);margin-top:1px}
.fm-node .k.fm-k-sheet{background:rgba(95,194,164,.14);color:var(--fm-jade)}
.fm-node .k.fm-k-full,.fm-node .k.fm-k-cover{background:rgba(217,181,74,.14);color:var(--fm-gold)}
.fm-node .tx{flex:1;min-width:0}
.fm-node .tx b{display:block;font:600 15px/1.3 var(--sys);color:var(--fm-ink)}
.fm-node .tx span{display:block;font:400 12px/1.35 var(--sys);color:var(--fm-ink2);margin-top:1px}
.fm-node .id{font:500 12px/1.3 ui-monospace,Menlo,monospace;color:var(--fm-ink2);opacity:.7}
.fm-node .sh{flex:none;font:600 12px/22px var(--sys);color:var(--fm-jade)}
.fm-flows{display:flex;flex-direction:column;gap:12px;padding:0 16px 28px}
.fm-flow{background:var(--fm-card);border-radius:22px;padding:16px}
.fm-flow-hd{display:flex;align-items:center;gap:12px;margin-bottom:12px}
.fm-flow-hd .no{width:34px;height:34px;border-radius:50%;background:var(--fm-fill);color:#FFF3EA;display:grid;place-items:center;font:800 15px/1 "Songti SC","Noto Serif SC",serif;flex:none}
.fm-flow-hd b{display:block;font:700 17px/1.25 var(--sys)}
.fm-flow-hd small{display:block;font:400 13px/1.3 var(--sys);color:var(--fm-ink2);margin-top:2px}
.fm-flow-hd .tx{flex:1;min-width:0}
.fm-play{flex:none;height:36px;padding:0 14px;border-radius:18px;background:var(--fm-ink);color:#15110D;font:700 14px/36px var(--sys);display:inline-flex;align-items:center;gap:6px}
.fm-play:active{transform:scale(.96)}
.fm-steps{display:flex;flex-wrap:wrap;align-items:center;gap:6px}
.fm-step{display:inline-flex;align-items:center;gap:5px;min-height:32px;padding:5px 10px;border-radius:10px;background:rgba(242,235,223,.07);font:500 13px/1.25 var(--sys);color:var(--fm-ink);text-align:left}
.fm-step i{font-style:normal;font-weight:700;color:var(--fm-seal)}
.fm-step.fm-k-sheet i{color:var(--fm-jade)}.fm-step.fm-k-notify i{color:var(--fm-gold)}
.fm-step:active{background:rgba(242,235,223,.14)}
.fm-arrow{color:var(--fm-ink2);font-size:12px}
.fm-entry{font:400 12px/1.3 var(--sys);color:var(--fm-ink2);margin:10px 0 0}
.fm-playing{position:absolute;left:50%;bottom:28px;transform:translateX(-50%);z-index:90;background:rgba(35,29,23,.86);-webkit-backdrop-filter:blur(20px);backdrop-filter:blur(20px);color:#F2EBDF;border-radius:20px;padding:9px 16px;font:600 13px/1.3 -apple-system,system-ui,sans-serif;max-width:360px;text-align:center;pointer-events:none;opacity:0;transition:opacity .25s}
.fm-playing.on{opacity:1}
/* the restyle kit skins every <button>; the map draws its own rows */
.fm button{border:0!important;box-shadow:none!important;outline:0;-webkit-appearance:none;appearance:none;margin:0;font-family:inherit}
.fm .fm-node,.fm .fm-colhd{background:transparent!important;color:var(--fm-ink)!important}
.fm .fm-step{background:rgba(242,235,223,.07)!important;color:var(--fm-ink)!important}
.fm .fm-node:active,.fm .fm-step:active{background:rgba(242,235,223,.12)!important}
.fm .fm-play{background:var(--fm-ink)!important;color:#15110D!important}`;
    document.head.appendChild(st);
  }

  /* ---- per-feature flows. step: [kind, target, labelZh?, labelEn?, state?] kind = tab | push | sheet | notify | state
     (state = the page's own pop-up state, e.g. lane I's invitation sheet over its context) ---- */
  const INV = { title: '小满 邀请你加入「三队 · 苏河」', body: '外滩夜行 · 霓虹拾光 · 12月20日 19:30', on: { sheet: 'teamInviteCard' } };
  const INV_EN = { title: 'Xiaoman invited you to Team 3 · Suhe', body: 'Bund Night Walk · Neon · Sat, Dec 20, 19:30', on: { sheet: 'teamInviteCard' } };
  P.flows = [
    { id: 'invite-banner', zh: '收到组队邀请 · 推送横幅', en: 'Team invitation · push banner', entry: ['任意页面上方的推送横幅 → 邀请弹层（在当前页之上）', 'Push banner over any page → invitation sheet over that page'],
      steps: [['tab', 'home'], ['state', 'invite-banner', '推送横幅', 'Push banner']] },
    { id: 'invite-notif', zh: '收到组队邀请 · 通知', en: 'Team invitation · notifications', entry: ['俱乐部 · 铃铛 → 通知行 → 邀请弹层', 'Clubs · bell → notification row → invitation sheet'],
      steps: [['tab', 'clubs'], ['push', 'notifications', '通知 · 邀请行', 'Notifications · invite row', 'invite']] },
    { id: 'invite-chat', zh: '收到组队邀请 · 聊天消息', en: 'Team invitation · chat message', entry: ['频道 · 消息 → 会话 → 点邀请卡', 'Channel · Messages → chat → tap the invitation card'],
      steps: [['tab', 'channel'], ['push', 'im-chat'], ['state', 'invite-open', '邀请弹层', 'Invitation sheet']] },
    { id: 'invite-map', zh: '收到组队邀请 · 地图点位', en: 'Team invitation · map pin', entry: ['城市地图 → 队伍点位 → 邀请弹层', 'City map → team pin → invitation sheet'],
      steps: [['tab', 'home'], ['push', 'topic-detail'], ['push', 'roam-map'], ['state', 'team-invite-open', '邀请弹层', 'Invitation sheet']] },
    { id: 'invite-teams', zh: '收到组队邀请 · 我的队伍', en: 'Team invitation · My teams', entry: ['俱乐部 → 俱乐部详情 → 队伍 → 收到的邀请', 'Clubs → club → Teams → received invitations'],
      steps: [['tab', 'clubs'], ['push', 'club-detail'], ['push', 'my-teams'], ['state', 'invite-open', '邀请弹层', 'Invitation sheet']] },
    { id: 'invite-send', zh: '发出组队邀请', en: 'Send a team invitation', entry: ['队伍详情 工具栏 ＋ / ⋯ → 邀请弹层（选人 → 场次 → 留言）', 'Team detail toolbar + / ⋯ → invite sheet (people → session → message)'],
      steps: [['tab', 'clubs'], ['push', 'club-detail'], ['push', 'my-teams'], ['push', 'team-detail'], ['state', 'invite-send', '邀请队友', 'Invite teammates']] },
    { id: 'signup-play', zh: '报名并开玩', en: 'Sign up and play', entry: ['首页 → 主题详情 → 购票 → 结算 → 支付成功 → 开局', 'Home → topic → tickets → checkout → paid → play'],
      steps: [['tab', 'home'], ['push', 'topic-detail'], ['sheet', 'buy', '选场次', 'Pick a session'], ['push', 'checkout'], ['push', 'checkout-success'], ['push', 'ticket-wallet'], ['push', 'play-session'], ['push', 'play-arrive'], ['push', 'journey-report']] },
    { id: 'post', zh: '发帖', en: 'Publish a post', entry: ['帖文 → ＋ → 发布 → 帖文详情', 'Posts → + → publish → post'],
      steps: [['tab', 'posts'], ['push', 'post-compose'], ['push', 'post-detail']] },
    { id: 'publish', zh: '发布主题 / 模板', en: 'Publish a topic / template', entry: ['帖文 → 发布主题 → 编辑玩法；发布 → 我的模板 → 创建节点玩法', 'Posts → publish topic → editor; Publish → my templates → new'],
      steps: [['tab', 'posts'], ['push', 'publish-topic'], ['push', 'template-editor'], ['tab', 'publish'], ['push', 'my-templates'], ['push', 'publish-template']] },
    { id: 'director', zh: '主理人 · 活动导演台 / 队伍状态', en: 'Club director · live board', entry: ['俱乐部 → 俱乐部详情 ⋯ → 管理 → 导演台 → 队伍状态', 'Clubs → club ⋯ → Manage → Director → Live board'],
      steps: [['tab', 'clubs'], ['push', 'club-detail'], ['push', 'club-workbench'], ['push', 'club-director'], ['push', 'club-live-board']] },
    { id: 'merchant', zh: '商家邀请 / 报名', en: 'Merchant invitation', entry: ['首页 → 主题详情 → 合作商家 → 商家报名；发布（商家）→ 招牌收藏品', 'Home → topic → partners → apply; Publish (merchant) → signature collectible'],
      steps: [['tab', 'home'], ['push', 'topic-detail'], ['push', 'topic-merchant-info'], ['push', 'topic-merchant-apply'], ['tab', 'publish'], ['push', 'sc-merchant-home'], ['push', 'sc-make']] },
    { id: 'roam', zh: '漫游', en: 'Roam', entry: ['漫游 → 继续游戏条 → 开始漫游 → 漫游中 → 本次漫游', 'Roam → resume bar → start → roaming → this roam'],
      steps: [['tab', 'roam'], ['push', 'play-hub'], ['push', 'roam-start'], ['push', 'roam-session'], ['push', 'roam-record']] },
    { id: 'passport', zh: '护照 · 季节印章', en: 'Passport · season stamps', entry: ['漫游 → 季节印章 → 套组 → 盖章 → 集齐奖励；我的 → 漫游护照', 'Roam → stamps → set → stamp → reward; Me → passport'],
      steps: [['tab', 'roam'], ['push', 'passport-sets'], ['push', 'stamp-set'], ['push', 'stamp-earn'], ['push', 'set-reward'], ['tab', 'me'], ['push', 'roam-passport']] },
  ];

  /* ---- player: switches tab, pushes each page (or opens each pop-up) in turn, so the final stack is real ---- */
  let playT = [];
  const phone = document.getElementById('phone');
  const hud = document.createElement('div'); hud.className = 'fm-playing'; phone.appendChild(hud);
  const say = (t) => { hud.textContent = t; hud.classList.add('on'); };
  function stop() { playT.forEach(clearTimeout); playT = []; hud.classList.remove('on'); }
  const sheetExists = (name) => { const st = P.nav.stack(); const top = st[st.length - 1]; const d = top && P.pages[top.id]; return !!((d && d.sheets && d.sheets[name]) || (P.sheets && P.sheets[name])); };
  function runStep(s) {
    const [k, t] = s;
    if (k === 'tab') { P.closeOverlays(); P.nav.switchTab(t); return; }
    if (k === 'push') { P.closeOverlays(); P.nav.push(t, {}, s[4] || 'normal'); return; }
    if (k === 'state') { P.closeOverlays(); P.nav.setState(t); return; }
    if (k === 'sheet') { if (sheetExists(t)) P.openSheet(t); else P.toast(L('弹层待邀请组接入：', 'Sheet pending: ') + t); return; }
    if (k === 'notify') { P.notify(Object.assign({}, L(INV, INV_EN), { on: { sheet: t } })); }
  }
  const stepLabel = (s) => s[2] ? L(s[2], s[3] || s[2]) : s[0] === 'tab' ? L(TABS.find((x) => x[0] === s[1])[3], TABS.find((x) => x[0] === s[1])[4]) : title(s[1]);
  function play(steps, label, upTo) {
    stop(); const list = upTo != null ? steps.slice(0, upTo + 1) : steps;
    // a step can only push from a real stack: start from the tab before the first push if the list doesn't
    if (list[0][0] !== 'tab') list.unshift(['tab', P.tabOf(list[0][1])]);
    let at = 0;
    list.forEach((s, i) => {
      const gap = s[0] === 'sheet' || s[0] === 'notify' || s[0] === 'state' ? 1100 : 720;
      playT.push(setTimeout(() => { say(`${label} · ${i + 1}/${list.length} · ${stepLabel(s)}`); runStep(s); }, at));
      at += gap;
    });
    playT.push(setTimeout(() => hud.classList.remove('on'), at + 1400));
  }
  P.flowMap = { play, stop, playPage: (id) => { const ch = P.chainOf(id); play(ch.map((x, i) => (i ? ['push', x] : ['tab', TABS.find((t) => t[1] === x)[0]])), title(id)); } };

  /* ---- sitemap tree ---- */
  function tree() {
    const ids = [...new Set(P.order)].filter((id) => P.pages[id]);
    const kids = {};
    ids.forEach((id) => { if (P.isRoot(id) || P.parentOf(id) === '' || P.aliases[id]) return; const ch = P.chainOf(id); const p = ch[ch.length - 2]; (kids[p] = kids[p] || []).push(id); });
    return kids;
  }
  function entryOf(id) {
    const e = P.entryLabels[id]; if (e) return L(e[0], e[1]);
    const p = P.parentOf(id); return p ? L('从「' + title(p) + '」', 'From ' + title(p)) : '';
  }
  function node(id, d) {
    const k = P.presentKind(id); const K = KIND[k] || KIND.push; const ns = Object.keys((P.pages[id] && P.pages[id].sheets) || {}).length;
    return `<button class="fm-node" style="--d:${d}${d ? '' : ';--rail:none'}" data-fm-page="${esc(id)}" aria-label="${esc(title(id))}"><span class="k fm-k-${k}" title="${esc(L(K[1], K[2]))}">${K[0]}</span><span class="tx"><b>${esc(title(id))}</b><span>${esc(entryOf(id))} · <em class="id" translate="no">#${esc(id)}</em></span></span>${ns ? `<span class="sh" title="${esc(L('页内弹层', 'sheets on this page'))}">⬒${ns}</span>` : ''}</button>`;
  }
  function column(t, kids) {
    const out = []; const walk = (id, d) => { (kids[id] || []).forEach((c) => { out.push(node(c, d)); walk(c, d + 1); }); };
    walk(t[1], 1);
    return `<section class="fm-col" aria-label="${esc(L(t[3], t[4]))}"><button class="fm-colhd" data-fm-page="${t[1]}"><span class="ic">${P.icon(t[2], 18)}</span><b>${esc(L(t[3], t[4]))}</b><small>${out.length} ${L('页', 'pages')}</small></button>${out.join('')}</section>`;
  }

  P.page({
    id: 'flow-map', title: '流程图', area: '新增 · 12-18 索引', route: null, large: true,
    states: ['normal', 'flows'],
    nav: () => ({ title: L('流程图', 'App map') }),
    render: ({ state }) => {
      const kids = tree();
      const seg = P.ui.seg([L('地图', 'Map'), L('流程', 'Flows')], state === 'flows' ? 1 : 0, 'fm');
      const legend = `<div class="fm-legend"><span><b>→</b>${L('推入页面', 'Push')}</span><span><b style="color:#5FC2A4">⬒</b>${L('弹层（在父页之上）', 'Sheet over its parent')}</span><span><b style="color:#D9B54A">▣</b>${L('全屏', 'Full screen')}</span></div>`;
      const board = `<div class="fm-board">${TABS.map((t) => column(t, kids)).join('')}</div>`;
      const flows = `<div class="fm-flows">${P.flows.map((f, i) => `<article class="fm-flow"><div class="fm-flow-hd"><span class="no">${i + 1}</span><span class="tx"><b>${esc(L(f.zh, f.en))}</b></span><button class="fm-play" data-fm-flow="${f.id}" aria-label="${esc(L('播放流程', 'Play flow'))}">${P.icon('play', 14)}${L('播放', 'Play')}</button></div><div class="fm-steps">${f.steps.map((s, j) => `${j ? '<span class="fm-arrow" aria-hidden="true">›</span>' : ''}<button class="fm-step fm-k-${s[0] === 'state' ? 'sheet' : s[0]}" data-fm-flow="${f.id}" data-fm-upto="${j}"><i>${s[0] === 'sheet' || s[0] === 'state' ? '⬒' : s[0] === 'notify' ? '◔' : s[0] === 'tab' ? '◉' : '→'}</i>${esc(stepLabel(s))}</button>`).join('')}</div><p class="fm-entry">${esc(L(f.entry[0], f.entry[1]))}</p></article>`).join('')}</div>`;
      return `<div class="fm"><div class="fm-seg">${seg}</div>${P.ui.pane('fm', 0, legend + board, state === 'flows' ? 1 : 0)}${P.ui.pane('fm', 1, flows, state === 'flows' ? 1 : 0)}</div>`;
    },
    bind: (el) => {
      el.addEventListener('click', (e) => {
        const n = e.target.closest('[data-fm-page]');
        if (n) { e.stopPropagation(); P.flowMap.playPage(n.dataset.fmPage); return; }
        const f = e.target.closest('[data-fm-flow]');
        if (f) { e.stopPropagation(); const fl = P.flows.find((x) => x.id === f.dataset.fmFlow); play(fl.steps.slice(), L(fl.zh, fl.en), f.dataset.fmUpto != null ? +f.dataset.fmUpto : null); }
      });
    },
  });
})(window.Proto);

/* whats-new owner-1219f rows for lane N */
(function (P) {
  if (!P.wn1219f) return;
  P.wn1219f.add('N', [
    ['每个页面都有真实的上级页面', 'Every page has its real parent',
      '一张父页面表（P.parents，247 页）。深链、审阅面板、whats-new 都按真实路径建栈：例如队伍详情 = 俱乐部 → 俱乐部详情 → 队伍 → 队伍详情，返回逐级回到上级，只有标签页根没有返回。已用 Playwright 验证全部页面（中 / 英）。',
      'One parent table (P.parents, 247 pages). Deep links, the review panel and whats-new build the real stack: team detail = Clubs → club → Teams → team detail, and Back walks up one level at a time; only tab roots have no Back. Verified for every page with Playwright (zh + en).',
      [['team-detail', 'normal'], ['club-live-board', 'normal'], ['invoice-title-edit', 'normal'], ['dc-role-edit', 'normal']]],
    ['流程图：整个 App 的地图', 'App map: where every screen lives',
      '七个标签为列，每个页面挂在进入它的页面下，标出推入 / 弹层 / 全屏和入口；点任一节点会一步步推入真实路径。流程页列出邀请（收 / 发）、报名开玩、发帖、发布、导演台、商家邀请、漫游、护照。',
      'The seven tabs as columns, every page under the page that opens it, marked push / sheet / full screen with its entry; tap a node to play its path step by step. Flows: invitation received / sent, sign up and play, post, publish, director, merchant invitation, roam, passport.',
      [['flow-map', 'normal'], ['flow-map', 'flows']]],
    ['弹层在父页之上打开', 'Pop-ups open over their parent',
      '链接可带 ?sheet=：先建好父页的真实栈，再把弹层盖在上面（例如 我的队伍 · 收到的邀请）。重定向页（入场码 → 票夹、发布入口 → 发布）不再留下空白页或跳回首页。',
      'Links can carry ?sheet=: the parent’s real stack is built first and the pop-up opens over it (e.g. My teams · received invitation). Redirect stubs (entry code → wallet, publish entry → Publish) no longer leave a blank page or jump home.',
      [['my-teams', 'invite-open'], ['team-detail', 'invite-send']]],
  ]);
})(window.Proto);
