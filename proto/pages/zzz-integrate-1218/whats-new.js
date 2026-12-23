/* whats-new-1218 — index of every page added on 12-18 (proto/integrated-1218). First in the review list.
   One row per new page: page, feature, why, which existing page it replaces / extends, where its entry is, and review
   links (#/<id>?state=…) for every state. Below each feature: the open owner questions copied from the lane report.
   Data comes from the review registry (00-review-status.js + 01-review-1218.js), so the table follows the registry. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const at = P.ui.attrs;
  const en = () => P.lang && P.lang() === 'en';
  const T = (zh, e) => (en() ? e : zh);

  // English for the registry lines (01-review-1218.js keeps the Chinese source)
  const EN = {
    'age-gate': ['Age check after sign-in: age from the birth date; 18 or over / under 18 (into guardian authorisation, not a dead end) / not given (unknown is not adult; needed before sign-up)', 'New · the mini-program has no age check (its service agreement §十 excludes minors)', 'login'],
    'minor-mode': ['Minor mode hub: my status, I am a guardian, children I authorised, rules (checkout needs no guardian authorisation; ends at 18)', 'New', 'Settings 未成年模式; age-gate'],
    'guardian-auth': ['Guardian authorisation: guardian enters the child\'s birth date and gets an invite code → child confirms (name + phone for sign-up) → both see the record; guardian can revoke', 'New', 'age-gate under 18; minor-mode'],
    'passport-sets': ['List of seasonal stamp books (limited / always on / ended); extends the stamp album and roam passport, new app page', 'p3-stamp-album · roam passport tab', 'roam passport → 季节印章 tile; card on top of the stamp album'],
    'stamp-set': ['One book of 12 stamps: progress, hidden stamp, merchant colour version; extends the stamp album, new app page', 'p3-stamp-album', 'passport-sets'],
    'stamp-earn': ['Earn a stamp with location + station plate code (free); colour version unlocked in store; extends the city-stamp flow', 'city-stamp (/subpackageRoam/citystamp)', 'stamp-set'],
    'set-reward': ['Completion reward: numbered pin / postcard and pickup code; app only', 'app only', 'stamp-set'],
    'game-recap': ['Story recap of one game (9:16 / 3:4 export removed 12-19); extends the game result page, new app page', 'play-recap', 'play-recap "story recap" button; monthly recap'],
    'crew-diary': ['Weekly city diary of a club / friend squad (footprints need separate consent); app only', 'app only', 'tools-monthly-recap "more recaps"'],
    'sc-merchant-home': ['New "signature collectible" row on the merchant home (invite / review / live / paused); extends the mini-program merchant home', '/pages/merchant/index (not in the prototype)', 'Publish · merchant view (template?state=merchant)'],
    'sc-make': ['Merchant turns a signature object into a collectible: scan or import → details → preview → review; app only', 'app only', 'sc-merchant-home'],
    'sc-find': ['Find and collect the collectible in AR in the shop; app only', 'app only', 'sc-collection / sc-item'],
    'sc-collection': ['My city collection: sticker grid, silhouettes for unfound items, district filter; app only (collection book vs profile row is open)', 'app only (next to collection-book)', '收集册 (collection-book) → row on top'],
    'sc-item': ['Collectible detail: shop, address, collector number, delete the find record; app only', 'app only', 'sc-collection'],
    'club-event': ['One-screen invite page opened from a shared link (the friend may not be a member): Going / open the club; app only, members keep topic detail', 'replaces nothing (members use the topic-detail 新增 block)', 'club-detail → shared invite page'],
    'club-calendar': ['Subscribe to the club calendar (webcal), upcoming / past, each opens the member topic detail; app only', 'app only', 'club-detail → club calendar; topic-detail 新增 block'],
    'meetup-checkin': ['Check in within 200 m of the meeting point → "Attended in person" stamp and medal; extends mini-program club check-in', 'mini-program club/checkin-detail', 'topic-detail 新增 block (club-session)'],
    'pickup-teams': ['Public pick-up teams of 2–4 for one game (backend max 4), verification to join strangers; teams themselves stay on the existing pages', 'team-detail / team-join (not replaced)', 'topic-detail 新增 block (club-session)'],
    'station-reveal': ['显形 station AR settings + 3D model import (GLB / USDZ); extends mini-program publish/temp scan · 显形', 'template-editor (/pages/publish/temp)', 'template-editor → below participation mode'],
    'ar-reveal': ['Player AR reveal: on the ground / on a picture, falls back to an overlay; replaces the playkit scan overlay', '/pages/playkit cy-scan-ar (ar-gate)', 'Scan → 显形 AR'],
    'club-live-board': ['Director / leader view of every team and member: status (not started / on the way / at a stop / finished), current stop, positions on the dark route map, answers per stop and per member; locations only while the session runs, with consent', 'club-director team progress (mini-program topic-detail director teamView; no member answer list there)', 'club-director live tools 队伍与答题; team progress sheet'],
    'popup-rules': ['Spec page for the six pop-up types (HIG) and tall-sheet state variants; prototype reference only', 'prototype only (spec page)', 'review list'],
    'design-direction': ['Initiative A: three visual directions (A Cinnabar passport, B Lit city, C City board), each on the same six screens in light and dark inside one iOS 26 system frame; recommends A with B\'s lit fog as the map layer', 'prototype only (direction review page)', 'review list · 12-18 index'],
  };

  // Open owner questions, copied from each lane report (handoff/*-REPORT.md, "Open questions for the owner")
  const Q = {
    dd: [
      'Pick a direction: A 朱印 (recommended), B 灯火 or C 棋盘. The native build starts tokens and the four moments from the one you pick.',
      'Display face for A: bundle Noto Serif SC / Source Han Serif Black (OFL, about 45 glyphs used for moments in the prototype; a full GB2312 subset is about 4 MB), or only use it in pre-rendered art (seals, share images)?',
      'Primary button: white in dark is confirmed; in light the prototype uses label black. Confirm, or should light use the direction accent?',
    ],
    passport: [
      'US city content: the sets and recaps use Shanghai data in both regions, and only the platform rules switch. Should ?region=us show a US city set (for example a New York winter set)?',
      'Footprint sharing default: the prototype defaults it to on so the diary has content. Given PIPL and the consent rule, the lane recommends opt-in (off until the member turns it on). Please confirm.',
      'Merchant colour version: it is unlocked by "any purchase". Should there be a minimum amount, or a cap (for example one colour version per merchant per season), so it can\'t feel like paying for stamps?',
      'Physical rewards: 500 numbered pins per set, a 14-day hold, and pickup at 3 partner merchants. Who funds and stocks them? Is gifting allowed for the physical item, or only before pickup?',
      'Hidden stamp trigger: "下雪的夜里" needs weather plus time-of-day rules on the server. Is that acceptable, or should hidden stamps use fixed time windows only?',
    ],
    recaps: [
      'Recap copy: the city personality labels (弄堂考古家, 夜行收藏家) need a full label set with rules. Please confirm.',
      'Share sheet height: the share sheet opens at the medium detent, so its last row is below the fold, as on iOS. The native build should use the system UIActivityViewController with our 3:4 image preview as its header.',
    ],
    collectible: [
      'Align the older station how-to: station-reveal\'s how-to sheet still says GLB only and 10 MB. Switch it to the native numbers used here (USDZ, warn at 10 万 / 2048, block at 30 万 / 4096 / 50 MB)?',
      'Merchant price: is making a collectible free for merchants in v1, or part of a paid merchant plan? Nothing is charged in the prototype.',
      'Gifting: should players be able to gift a duplicate or the item itself to a friend? If so, does the recipient count as having found it? Currently there is no gift at all.',
      'Hidden-variant conditions: the prototype uses fixed conditions (after 8 p.m., rainy days, Fridays, shop events). Is any free randomness acceptable (e.g. 1-in-10 per visit)? Left out to stay clear of loot-box rules.',
      '"In the shop" check: one-time GPS geofence, a QR or NFC tag at the counter, or both? A counter code would be fairer indoors, where GPS drifts.',
      'Multiple items per shop and other locations: v1 is "只在本店" with one signature item. Should chains get one item across all branches, or one per branch?',
      'Entry points: should the player collection be a fifth deck in the existing 收藏册 (collection-book), or a row on 我的? (Integration puts a row on top of 收集册 for review; 我的 keeps its pre-12-18 layout.)',
      'The 收 seal in English: keep the 收 glyph in English mode, or should US users see an English stamp?',
      'Review SLA wording: "通常 1 个工作日" is a placeholder.',
    ],
    clubs: [
      'Team size (fixed): team-create now caps teams at 4, the backend default. Should the bet-3 pick-up teams also stay at 4, or should the backend allow 5 for them?',
      'Medium-sheet checkmark: medium sheets with an <h4> title get the framework\'s blue ✓ next to the ×, so some sheets show both ✓ and a white primary pill. Keep it, or hide ✓ when the sheet already has a primary pill?',
      'Verification provider: which provider per region (cn 实名, us ID check), and is one check enough for all pick-up teams?',
      'Entry points: the member path reaches the 新增 block on topic-detail through via=session. Should club-detail also get a marked entry to club-calendar,? (The integration branch adds it, dashed — confirm.)',
      'Leader medal rule: an event counts as "led" with at least 3 check-ins. Is that threshold right?',
      'Invite link for members: when a club member opens a shared link, should it skip the landing and go straight to topic-detail (via=session)? Described, but not drawn as its own state.',
    ],
    ar: [
      'USDZ: convert server-side or in the app? The mini-program only accepts .glb. Options: server conversion (one pipeline, adds a converting state), in-app conversion (needs a library), or store both formats.',
      'On-device Object Capture needs LiDAR. Build an in-app scanner (LiDAR Pro iPhones only), or keep v1 to importing from Camera, Files and scanning apps (current prototype)?',
      'Poly and texture budget: 10MB maximum (from the mini-program), a warning above 10 万 faces, a warning above 2048×2048 textures. Warn or block? Auto-decimate on the server?',
      'Review label: the brief said 审核中, the mini-program uses 待审核 (HOLD). The prototype follows the mini-program; should it be 审核中?',
      'AIGC wording: 暂不接受 "AI 从图片生成" cites the generative-AI filing (备案). Fine to say to creators, or a neutral "第一版只收实物扫描的模型"? How would review detect AI models?',
      'No-camera state: the mini-program falls back to "用微信扫一扫", which the app doesn\'t have. What should the app offer: Settings plus a manual code entry?',
      'Share-sheet target: when a model arrives from another app, only AR-enabled 显形 stations in the current topic are listed. What if the creator has no draft open?',
      'Rights: the how-to and dock carry "上传即表示你有权使用这个模型" plus a trademark / portrait note. Does legal want stronger wording?',
    ],
    popups: [
      'Some wording in the brief does not exist in the mini-program (需要领队 / 无需领队, 名额将满, 随时开始, 官方 badge, 加入俱乐部后报名, 个人发起), so it was not used. New labels for any of these? They need to be added to the mini-program first.',
      'Facts the brief expected that are not on the mini-program player detail (集合时间, merchant contact, store address, recruit deadline). Should the prototype show any of these to players anyway?',
      'The existing page sheets in topic.js, club-topic.js, activity.js, opt-play-arrive.js, play-session.js and opt-play-team.js were not rewired to the shared variant sheet. Replace their contents with the variant sheet?',
      'Close-button position: tall sheets put × top right; medium sheets keep × left, ✓ right. Unify medium sheets to × right as well?',
      '10 single-input sheets (rename, nickname, 输入城瘾码, 提现…) went from full height to medium, per "one-line input". Confirm.',
      'Copy written for the rules page (not from the mini-program): the descriptions of the six types and the 退改规则 card title in the C example.',
    ],
    v4: [
      'Service agreement §十 (mini-program) says 城瘾 does not serve minors; the v4 guardian flow contradicts it. Which wording wins?',
      'Checkout needs no guardian authorisation but sign-up does — please confirm (PIPL: under-14 data needs separate guardian consent).',
      'Team progress rule: ratio 50% (server-side in the mini-program); 不在岗 members are not counted; on club-live-board a wrong answer = node not done. Confirm.',
      'Check-in code refreshes automatically every 30 s (the mini-program only has 更换签到码 by hand). Confirm the interval; may 开局 happen before check-in?',
      'Arrival appeal: 4 reason chips are new (mini-program has free text only); 到达申诉 rows in 我的申诉 need the API to return guard appeals.',
      'Contact host: the mini-program never shows the phone number (only 拨打「name」的电话？). Here a call sheet shows it — may the number appear?',
      'Topic detail: each team row opens 队伍详情 (mini-program: whole card opens 本场招募); keep the signed-out 开局前准备 row?',
    ],
  };

  const ORDER = () => P.reviewBetOrder || Object.keys(P.reviewBets || {});
  const newIds = () => [...new Set(P.order)].filter((id) => P.pages[id] && P.review[id] && P.review[id].kind === 'new' && P.review[id].status === 'pending' && P.review[id].bet);

  function rowHtml(id) {
    const d = P.pages[id]; const r = P.review[id]; const e = EN[id] || [];
    const sts = d.states.map((s, i) => `<button class="wn-st${i ? '' : ' first'}"${at({ push: id, pstate: s })} translate="no">${i ? esc(s) : `#/${esc(id)}?state=${esc(s)}`}</button>`).join('');
    return `<div class="wn-row">
      <div class="wn-h"><b>${esc(d.title || id)}</b><code translate="no">${esc(id)}</code></div>
      <div class="wn-kv"><span>${T('为什么', 'Why')}</span><p translate="no">${esc(T(r.why, e[0] || r.why))}</p></div>
      <div class="wn-kv"><span>${T('替换 / 扩展', 'Replaces / extends')}</span><p translate="no">${esc(T(r.ext, e[1] || r.ext))}</p></div>
      <div class="wn-kv"><span>${T('入口', 'Entry')}</span><p translate="no">${esc(T(r.entry, e[2] || r.entry))}</p></div>
      <div class="wn-kv"><span>${T('审核链接', 'Review links')}</span><div class="wn-sts">${sts}</div></div>
    </div>`;
  }
  function qHtml(k, open) {
    const qs = Q[k] || []; if (!qs.length) return '';
    return `<details class="wn-q"${open ? ' open' : ''}><summary>${T('负责人待答问题', 'Open owner questions')} · ${qs.length}</summary><ol translate="no">${qs.map((q) => `<li>${esc(q)}</li>`).join('')}</ol></details>`;
  }

  P.page({
    id: 'whats-new-1218',
    title: '12-18 新增 · 待审',
    area: '新增 · 12-18 索引',
    route: null,
    states: ['normal', 'owner-1219d', 'owner-1219b', 'owner-1219', 'passport', 'recaps', 'collectible', 'clubs', 'ar', 'popups', 'questions'],
    nav: () => ({ title: T('12-18 新增', 'New on 12-18') }),
    render: ({ state }) => {
      const B = P.reviewBets || {};
      const ids = newIds();
      const keys = ORDER().filter((k) => state === 'normal' || state === 'questions' || state === k);
      const counts = ORDER().map((k) => [k, ids.filter((id) => P.review[id].bet === k).length]);
      const intro = `<p class="wn-intro" translate="no">${T(
        `今天合入 4 条原型分支，共 ${ids.length} 个新页面，全部待你审核。审核模式下每个新页面顶部有「新 · 功能 · 待审」标记；现有页面里新加的入口用橙色虚线框出。点状态按钮直接打开该页该状态。`,
        `Four prototype branches merged today: ${ids.length} new pages, all waiting for your review. In review mode every new page shows a "NEW · feature · pending review" tag at the top, and new entry points in existing pages have an orange dashed outline. Tap a state to open that page in that state.`)}</p>`;
      const chips = `<div class="wn-chips">${[['normal', T('全部', 'All'), ids.length]].concat(counts.map(([k, n]) => [k, T(B[k].zh, B[k].en), n])).concat([['questions', T('待答问题', 'Questions'), Object.values(Q).reduce((n, a) => n + a.length, 0)]]).map(([k, t, n]) => `<button class="${state === k ? 'sel' : ''}"${at({ state: k })} translate="no">${esc(t)} ${n}</button>`).join('')}</div>`;
      const body = keys.map((k) => {
        const rows = ids.filter((id) => P.review[id].bet === k);
        if (!rows.length && !Q[k]) return '';
        const head = `<div class="wn-sec"><b translate="no">${esc(T(B[k].zh, B[k].en))}</b><small translate="no">${esc(B[k].lane)} · ${esc(B[k].report)}</small></div>`;
        if (state === 'questions') return head + qHtml(k, true);
        return head + rows.map(rowHtml).join('') + qHtml(k, state !== 'normal');
      }).join('');
      // 12-19 owner feedback: what changed (handoff/PROTO-INTEGRATED-1218-REPORT.md § 12-19)
      const FB = [
        [T('删掉「创作者 · 迷你模板」', 'Removed "Creators · mini templates"'), T('迷你模板、边走边录、玩法模板（用这个模板）、创作者主页四页和它们的入口都删了。发布、我的、主题详情回到 12-18 以前的样子（已和 popups-tall 逐字比对）。我的城市收藏的入口移到了收集册顶部。', 'mini-template, walk-record, template-fork and creator-page are gone with their entry rows. Publish, Profile and Topic detail are back to their pre-12-18 layout (text compared with popups-tall). The city-collection entry moved to the top of 收集册.'), null],
        [T('删掉 2026 城市年报', 'Removed the 2026 year review'), T('year-review 和月度回顾里的入口都删了。', 'year-review and its row on the monthly recap are gone.'), null],
        [T('季节印章改版', 'Seasonal stamps redesigned'), T('深色、以徽章为主：印章用小程序勋章墙的珐琅徽章画法（enamel-pin.js 渲染）。已盖点亮、未盖暗色剪影、隐藏款「?」、商家彩色版是金色版本、奖励就是那枚编号徽章。印章详情是 D 高弹层。', 'Dark and badge-led: the stamps are the mini-program badge wall\'s enamel pins (rendered with enamel-pin.js). Earned pins lit, not-yet ones dim silhouettes, hidden ones "?", the merchant colour version a gold pin, the reward the numbered pin itself. Stamp detail is a type-D tall sheet.'), [['passport-sets', 'normal'], ['stamp-set', 'normal'], ['stamp-set', 'sheet-merchant'], ['stamp-set', 'sheet-hidden'], ['stamp-earn', 'earned'], ['set-reward', 'normal']]],
        [T('弹层统一', 'Pop-ups standardized'), T('全原型逐个打开每个弹层核对：活动导演台的更多 / 出示团码 / 商家等改用统一的 C / D 弹层（大标题、圆形 ×、父页后退、底部固定按钮），结束主题等危险确认用 A 居中提醒；页面自带的弹层标题栏统一由框架接管；图片查看和发布预览是 E 全屏。清单见 handoff/POPUP-INVENTORY.md。', 'Every pop-up was opened and checked: the director page\'s 更多 / 出示团码 / 商家 and the rest use the shared C / D sheets (large title, round ×, parent recedes, pinned dock); destructive confirms such as 结束主题 are type-A alerts; page-drawn sheet headers are taken over by the kit; photo viewers and the publish preview are E covers. List: handoff/POPUP-INVENTORY.md.'), [['club-director', 'running'], ['popup-rules', 'normal']]],
      ];
      const fb = `<div class="wn-sec"><b translate="no">${T('12-19 负责人反馈 · 已改', '12-19 owner feedback · done')}</b><small translate="no">handoff/PROTO-INTEGRATED-1218-REPORT.md</small></div>${FB.map(([h, d, links]) => `<div class="wn-row"><div class="wn-h"><b translate="no">${esc(h)}</b></div><p class="wn-fb" translate="no">${esc(d)}</p>${links ? `<div class="wn-sts">${links.map(([id, st]) => `<button class="wn-st"${at({ push: id, pstate: st })} translate="no">#/${esc(id)}?state=${esc(st)}</button>`).join('')}</div>` : ''}</div>`).join('')}`;
      // 12-19 owner review round 2 (scheduled task cloud-1219 proto-review-2)
      const FB2 = [
        [T('删掉回顾视频（9:16）', 'Removed the recap video (9:16)'), T('收下收藏品后的「做一段回顾片」页（sc-clip，9:16 视频 / 3:4 卡片）和它的分享面板都删了；收下页、已收下、收藏详情只留「看看我的收藏」。所有 9:16 / 快拍 / 竖版导出都去掉：季节印章和城市日记的分享面板只剩一张 3:4 图片，本局回顾最后一页去掉导出卡片改为「回到本局结果 / 再看一遍」，俱乐部活动分享只剩 3:4 图片。', 'The 做一段回顾片 page after collecting (sc-clip, 9:16 video / 3:4 card) and its share sheet are gone; the collect, already-collected and item pages keep only 看看我的收藏. Every 9:16 / story / vertical export is gone: the stamp and diary share sheets carry one 3:4 image, the last page of the game recap drops its export card for 回到本局结果 / 再看一遍, and the club event share keeps only the 3:4 image.'), [['sc-find', 'collected'], ['sc-find', 'already'], ['sc-item', 'normal'], ['game-recap', 'persona'], ['stamp-set', 'normal'], ['crew-diary', 'normal']]],
        [T('删掉「常客」', 'Removed 常客 (Local Legend)'), T('station-legend 页、据点卡（poi-detail）上的常客一行、注册表、索引行和两条待答问题都删了。', 'The station-legend page, the 常客 row on the station card (poi-detail), its registry entries, index rows and two open questions are gone.'), [['poi-detail', 'normal']]],
        [T('导演台 · 商家改成 D 高弹层 + 邀请商家', 'Director · 商家 is a D tall sheet with 邀请商家'), T('商家弹层改为整屏 D（大标题、圆形 ×、父页后退）。照小程序「招商」抽屉：已招站点 / 待处理申请 / 还没人接，每站「已承接 / 已邀请 / 邀请商家」，收到的申请可确认；新增「定向邀请」记录，状态 已邀请（可撤回，A 提醒）/ 已接受 / 已拒绝（再邀别人）/ 已过期（再邀一次）。底部「邀请商家」叠第二张卡：选商家（附近商家、搜索、招商码、发给好友）→ 选站点 → 邀约承接（这一站的合作方式只读）→ 发出邀约。', 'The 商家 sheet is now a full-height D sheet. Like the mini-program 招商 drawer: 已招站点 / 待处理申请 / 还没人接, each stop taken / invited / 邀请商家, applications can be confirmed; a new 定向邀请 list with invited (withdraw → A alert) / accepted / declined (invite another) / expired (invite again). The docked 邀请商家 stacks a second card: pick merchant (nearby, search, recruit code, send to a friend) → pick stop → 邀约承接 (terms read-only) → 发出邀约.'), [['club-director', 'merchants'], ['club-director', 'merchant-invite'], ['club-director', 'merchant-confirm']]],
        [T('玩家也能广播', 'Players can broadcast'), T('游玩页「更多」最上面加「队伍广播」：发给我的队伍 / 本场全部，50 字，快捷短语，每人每场 5 条、发本场每 10 分钟 1 条，发出后显示 已发出 / 会收到 / 这次没发 / 本场还能发。收到的广播置顶在游玩页（可「回一句」）。导演可在「更多 → 现场 → 允许队员广播」关掉，关掉后入口置灰并写明原因。导演的定向广播不变。小程序只有队长广播（服务端只许队长发），玩家广播是新增。', 'A 队伍广播 row on top of the in-play 更多 sheet: to my team / the whole session, 50 characters, quick phrases, 5 per player per session and the whole session at most every 10 minutes; after sending: 已发出 / 会收到 / 这次没发 / 本场还能发. Received broadcasts are pinned on the play screen (with 回一句). The director can turn it off in 更多 → 现场 → 允许队员广播, then the row is greyed out with the reason. The director\'s 定向广播 is unchanged. The mini-program only has the leader broadcast (server: leader only), so the player broadcast is new.'), [['play-session', 'broadcast'], ['play-session', 'team-broadcast'], ['play-session', 'broadcast-off'], ['club-director', 'running']]],
        [T('新页 · 队伍与答题（导演 / 队长）', 'New · 队伍与答题 (director / leader)'), T('从导演台现场工具「队伍与答题」或队伍进度弹层进入。三段：队伍（未出发 / 进行中 / 已到站 / 完成，当前站，进度，成员和位置）、地图（深色实景路线图上的队伍和成员位置，选队伍看详情）、答题（按站看每人的答案、对错、时间、第几次；点人看他的答题记录 D 弹层）。位置只在本场进行中、只给本场导演和队长看、玩家出发前单独同意，结束后不显示。', 'Opened from the director\'s 队伍与答题 tool or the team progress sheet. Three parts: teams (not started / on the way / at a stop / finished, current stop, progress, members and location), map (team and member positions on the dark route map; pick a team for details), answers (per stop: each member\'s answer, correct or not, time, tries; tap a member for their answer record in a D sheet). Locations show only while the session runs, only to its director and leaders, only for players who agreed before starting, and not after it ends.'), [['club-live-board', 'normal'], ['club-live-board', 'team'], ['club-live-board', 'ended'], ['club-live-board', 'no-permission']]],
      ];
      // 12-19 round 3 (scheduled task cloud-1219 proto-v4-align): aligned with the owner's v4 prototypes (2026-10-27)
      const FB3 = [
        [T('主题详情 · 组队与开局前准备', 'Topic detail · teams and pre-round prep'), T('组队卡每队显示开始时间 · 集合点、3/4、还差 1 人（满员不显示）；已购时点队伍进队伍详情，「查看本场全部队伍 ›」进本场招募。开局前准备行六种状态：加载中 / 加载失败 · 轻点重试 / 夜间 20:00–06:00 开放 / 还有 2 项未勾选 / 已全部勾选 / 未登录；开始游玩先做安全预检。参与品牌（商家 + 俱乐部）原来就有。', 'Team cards show start time · meeting point, 3/4 and places left (hidden when full); a team opens its detail, 查看本场全部队伍 › opens 本场招募. The prep row has six states (loading / error · retry / night 20:00–06:00 / 2 items left / all ticked / signed out); 开始游玩 runs a safety pre-check. 参与品牌 (merchant + club) already existed.'), [['topic-detail', 'applied'], ['topic-detail', 'prep-done'], ['topic-detail', 'prep-night'], ['topic-detail', 'prep-loading'], ['topic-detail', 'prep-error'], ['topic-detail', 'signed-out']]],
        [T('我的队伍 · 状态标签 + 本场招募', 'My teams · status tabs + this session\'s teams'), T('已通过 / 审核中 / 带队 / 未通过 改为可筛选标签；本场招募：已加入 · 进入队伍 / 可申请 · 申请加入（满员不列出）。', 'The four counts filter the list; 本场招募 lists 已加入 · 进入队伍 / 可申请 · 申请加入 (full teams not listed).'), [['my-teams', 'rows-ok'], ['my-teams', 'rows-wait'], ['my-teams', 'recruit'], ['my-teams', 'recruit-guest']]],
        [T('队伍详情 · 队伍进度矩阵', 'Team detail · progress matrix'), T('成员（队长 / 队员 / 我）；每个节点 × 每个人 已完成 / 未完成，「全队已完成 3 / 8 个节点」，规则「当前在岗 3 人，每项需 2 人完成」（需完成人数 = ceil(比例 × 在岗人数)，每次 /api/play/arrive 更新 members[].doneTaskIds）；本场队伍排名；退出队伍 / 举报队伍，灰字「退队不退款，退票请到订单」。导演 / 队长的队伍与答题复用同一个矩阵（另有答题和位置）。', 'Members (leader / member / me); node × member done / not done, 全队已完成 3 / 8, rule 当前在岗 3 人，每项需 2 人完成 (required = ceil(ratio × on-duty), doneTaskIds updated by each /api/play/arrive); session ranking; leave / report with the grey note 退队不退款，退票请到订单. The director / leader 队伍与答题 reuses the same matrix (plus answers and location).'), [['team-detail', 'running'], ['team-detail', 'running-member'], ['team-detail', 'ended'], ['club-live-board', 'normal'], ['club-live-board', 'team']]],
        [T('游玩页 · 更多', 'Play screen · More'), T('游戏上加「更多」入口，照小程序顺序：队伍广播、联系主办 / 联系商家（俱乐部主题拨俱乐部，自由探索拨站点商家；灰字「拨号不代表已接听或救援已受理；不上传你的位置」）、同行者榜、暂停这一局（点按暂停，长按 3 秒结束这一局）、队伍位置 3/4（地图）、旅程手记、入场码、扫码到达、自动记录足迹、到点提醒。站点卡：故事 + 「去<下一站> ›」。', 'A 更多 pill over the game, rows in the mini-program order: broadcast, contact host / shop (club for club topics, station merchant for free explore; grey note), leaderboard, pause (tap) / end (hold 3 s), team positions 3/4 map, journal, entry code, scan to arrive, auto footprints, arrival reminders. Station card: story + 去<next> ›.'), [['play-session', 'menu'], ['play-session', 'menu-free'], ['play-session', 'contact'], ['play-session', 'holding'], ['play-session', 'team-pos'], ['play-session', 'board'], ['play-session', 'station']]],
        [T('活动流程：报名 → 签到 → 开局 → 联系主办', 'Event flow: sign up → check in → start → contact host'), T('官方活动详情加步骤条、集合与联系（联系主办 · 拨打 + 灰字）、到场签到（签到窗口、号码布、每 30 秒自动刷新的签到码、更换签到码）。签到只记录到场，不影响计时、成绩或奖励。', 'Official event detail: step strip, meeting & contact (call host + grey note), check-in (window, bib, check-in code refreshing every 30 s, 更换签到码). Check-in records attendance only — never timing, score or rewards.'), [['official-detail', 'checkin-soon'], ['official-detail', 'checkin-open'], ['official-detail', 'checkin-code'], ['official-detail', 'checked-in'], ['official-detail', 'checkin-closed'], ['official-detail', 'contact-host']]],
        [T('到达被拦与申诉 · 成绩流程', 'Arrival blocked & appeal · result steps'), T('「移动速度异常，本次到达未记录；如有误判可申诉」→ 申诉（原因 + 说明）→ 复核 → 原局重验 / 未通过。成绩：结算 → 公示（暂列）→ 争议 → 我的申诉（账号信誉 正常 / 受限，全部 / 处理中 / 已有结论，原来就有；新加到达申诉一行）。', 'Blocked arrival → appeal (reason + text) → review → re-check in the same run / rejected. Results: settle → public notice (provisional) → dispute → 我的申诉 (account standing and filters already existed; arrival appeals added).'), [['play-arrive', 'blocked'], ['play-arrive', 'appeal-sent'], ['play-arrive', 'reverify'], ['play-arrive', 'rejected'], ['orient-score', 'public'], ['orient-score', 'disputed'], ['orient-score', 'final'], ['appeal', 'normal']]],
        [T('新页 · 未成年模式 / 监护授权', 'New · minor mode / guardian authorisation'), T('登录后确认年龄（出生日期算年龄；未知 ≠ 成年）。未满 18 周岁进监护授权，不再是死路：监护人填孩子出生日期生成邀请码 → 孩子确认（看到授权内容：姓名 + 手机号，用于报名）→ 双方看到授权记录，监护人可撤销。下单付款不需要监护授权。设置里有「未成年模式」入口。', 'After sign-in an age check (age from the birth date; unknown ≠ adult). Under 18 leads into guardian authorisation: the guardian enters the child\'s birth date and gets an invite code → the child confirms (sees what is authorised: name + phone for sign-up) → both see the record; the guardian can revoke. Checkout needs no guardian authorisation. Entry in Settings: 未成年模式.'), [['age-gate', 'normal'], ['age-gate', 'minor'], ['age-gate', 'unknown'], ['guardian-auth', 'guardian'], ['guardian-auth', 'guardian-code'], ['guardian-auth', 'child-confirm'], ['guardian-auth', 'child-active'], ['guardian-auth', 'guardian-active'], ['minor-mode', 'minor']]],
      ];
      // 12-19 round 3 (scheduled task cloud-1219 proto-design-round3): handoff/DESIGN-STANDARD-1219.md — NRC / Strava bar
      const FB4 = [
        // owner-1219e · §7 component catalog (handoff/PROTO-INTEGRATED-1218-REPORT.md § owner-1219e)
        [T('§7 组件 · 队伍状态', '§7 components · team status'), T('队伍卡按 affectui Running Now / Agent Fleet 重做：右上状态药丸（在路上的会呼吸）、计时每秒走、boardui 分段进度（当前段在闪）、bencho 头像组（按住展开）；顶部 Stat Card 大数字滚动出现；点卡片按 transitions.dev Card resize 从卡片放大到 E 全屏；全屏里 bencho 弧形进度环 + 两格大数字，站点改 affectui Workflow Run Timeline（完成 ✓、进行中转圈、未到空心，答案折叠在站下）。', 'Team cards rebuilt from affectui Running Now / Agent Fleet: status pill (live ones pulse), ticking timer, boardui segmented progress, bencho avatar group; stat cards roll in; the card grows into the E cover (transitions.dev Card resize); arc ring + stats; stops as a run timeline.'), [['club-live-board', 'normal'], ['club-live-board', 'team']]],
        [T('§7 组件 · 组队邀请卡 / 列表', '§7 components · invitation card / list'), T('卡片按 affectui Decision Card / bencho Access request：顶部小字「组队邀请 · 10 分钟前」，婉拒 / 加入左右并排（主按钮在右），加入后卡片里画出成功对勾（transitions.dev Success check），打开时缩放 + 去模糊（Modal open）；队员用 bencho 头像组（空位虚线）；列表行改 kobra Item + Badge。', 'Decision Card / Access request layout, side-by-side Decline / Join, success check on join, modal pop-in, bencho avatar group, kobra Item rows.'), [['my-teams', 'invite-open'], ['my-teams', 'invites'], ['team-detail', 'invite-sent']]],
        [T('§7 组件 · 邀请商家卡片', '§7 components · merchant cards'), T('商家改 kobra Product Cards 两列网格：上图（评分角标），名字、距离 · 品类；选中白圈 + 右上对勾；左上 ⓘ 进商家页。', 'kobra Product Cards grid: photo with rating chip, name, distance · category; selected ring + check; ⓘ opens the merchant.'), [['club-director', 'merchant-invite']]],
        [T('§7 组件 · 签到码 / 入场码 / 进度', '§7 components · tickets, codes, progress'), T('我的签到码改 bencho Ticket（票面信息、两侧缺口 + 虚线撕口、票根二维码），二维码改 kobra 圆点码，每次刷新从中心波纹出现，倒计时改一条会缩短的细条；票夹入场码和券码同样用圆点码。活动流程、到达申诉、成绩流程改 bencho Progress tracker（横向，当前步带光圈，颜色随状态）；订单进度改 Workflow Run Timeline。', 'Check-in code as a bencho Ticket with a dot-ripple QR and draining countdown; ticket-wallet and coupon codes use the same QR; event / appeal / result steps as a horizontal progress tracker; order progress as a run timeline.'), [['official-detail', 'checkin-code'], ['official-detail', 'checked-in'], ['play-arrive', 'blocked'], ['orient-score', 'public'], ['order-detail', 'normal']]],
        [T('§7 组件 · 表单 / 列表 / 数字', '§7 components · forms, lists, numbers'), T('监护邀请码改 kobra Input OTP（6 格、光标、错码抖动变红）；发票抬头和到达申诉说明改 kobra Form Field（标签在上、聚焦蓝圈、字数、出错抖动）；我的模板、我的申诉、我的发票改 kobra Item + Badge（圆点 + 字，一行副标题，金额靠右）；队伍详情三格数字改 Stat Card 滚动数字。', 'Guardian code as an OTP input; invoice title and appeal details as form fields; my templates / appeals / invoices as kobra Item + Badge rows; team-detail stats as rolling stat cards.'), [['guardian-auth', 'child-enter'], ['guardian-auth', 'code-invalid'], ['invoice-title-edit', 'normal'], ['appeal', 'normal'], ['invoice-list', 'normal'], ['team-detail', 'normal']]],
        [T('§7 组件 · 全局提示、空状态、加载', '§7 components · toasts, empty, loading'), T('所有提示改 beui Animated Toast Stack：叠成一摞（旧的缩小变淡），成功画对勾、出错红点 + 抖动。所有空状态改 affectui Empty State（圆角图标块 + 两圈淡环，标题 / 一行 / 按钮依次升起）；骨架屏改 transitions.dev Skeleton（扫光）。', 'All toasts use an animated stack (success check draws, errors shake); every empty state follows affectui Empty State; skeletons use a sweeping shimmer.'), [['club-live-board', 'empty'], ['club-live-board', 'loading'], ['appeal', 'empty']]],
        [T('队伍状态（原「队伍与答题」）', 'Team status (was 队伍与答题)'), T('一列队伍卡：队名、用时、状态点 + 字、当前站「第 4 站 · 邮政大楼」、一条进度条 n/8、成员头像。顶部三格大数字（在路上 / 已完成 / 到场）。点卡片 → E 全屏：上方实时地图（每个成员的头像在图上），下方成员（头像、名字、队长、「1 分钟前 · 邮政大楼附近」，点进主页）和每一站的进度，答案收在每站下面。去掉三个分段、筛选条、矩阵和灰色说明。', 'One list of team cards: name, elapsed time, status dot + word, current stop, one progress bar n/8, member avatars; three big numbers on top. Tap → E full screen: live map with every member, members (→ profile), per-stop progress with each member\'s answer folded under its stop. Tabs, filter chips, matrix and grey notes removed.'), [['club-live-board', 'normal'], ['club-live-board', 'team'], ['club-live-board', 'ended']]],
        [T('收到的组队邀请 · 卡片，不是页面', 'Team invitation received · a card, not a page'), T('从通知、组队邀请列表或漫游地图打开：邀请人大头像 + 名字 +「邀请你加入」、留言气泡、队伍封面、场次、章节、队员 3/4、俱乐部（点进俱乐部）、白色「加入」+「婉拒」、底部小字过期时间。另有已加入 / 邀请已失效 / 队伍已满 / 需要先买票。', 'Opened from a notification, the invites list or the roam map: inviter avatar + name + 邀请你加入, message bubble, team cover, session, chapter, members 3/4, club (→ club page), white 加入 + 婉拒, expiry caption. Also joined / expired / full / ticket needed.'), [['my-teams', 'invite-open'], ['my-teams', 'invite-joined'], ['my-teams', 'invite-expired'], ['my-teams', 'invite-full'], ['my-teams', 'invite-ticket'], ['notifications', 'normal'], ['roam-map', 'team-invite']]],
        [T('发出邀请 · 选人、场次、章节、留言、预览', 'Send invitations · people, session, chapter, message, preview'), T('D 高弹层原地两步（× 固定在左上，第 2 步返回在它旁边，没有步骤条）：搜索 + 推荐 + 俱乐部成员，按空位数限制；点头像看对方主页（场数、公里、一起玩过、俱乐部）；第 2 步选场次和章节、50 字留言，下方实时预览对方看到的邀请卡。新页「组队邀请」：收到 / 发出，发出的显示 待回复 / 已加入 / 已婉拒 / 已过期，待回复可撤回。队伍详情加「已发出的邀请」一行。', 'A D sheet with two steps in place (× fixed at the leading edge, back next to it on step 2, no pills): search + suggested + club members, limited by open seats; tap an avatar for their profile; step 2 session, chapter, 50-character note and a live preview. New page 组队邀请: received / sent with 待回复 / 已加入 / 已婉拒 / 已过期 and 撤回. Team detail links to sent invites.'), [['team-detail', 'invite-send'], ['team-detail', 'invite-profile'], ['team-detail', 'invite-send-2'], ['team-detail', 'invite-sent'], ['team-detail', 'normal']]],
        [T('邀请商家', 'Invite a merchant'), T('两步原地切换：商家卡片（照片、名字、评分 · 距离 · 品类，点照片进商家页）→ 邀约设置（站点单选、条款三行键值：合作方式 / 玩家权益 / 有效期至、留言 50 字、发出邀约）。去掉步骤条和底部「上一步」；× 固定在左上，第 2 步返回在它旁边。', 'Two steps in place: merchant cards (photo, name, rating · distance · category; photo → merchant page) → invitation (stop, terms as three key-value rows, 50-character note, send). Step pills and the bottom 上一步 removed; × fixed at the leading edge, back next to it on step 2.'), [['club-director', 'merchant-invite'], ['club-director', 'merchant-confirm'], ['club-director', 'merchants']]],
        [T('我的模板 · 列表留白', 'My templates · list spacing'), T('左右 20、行高 72、状态改为圆点 + 字、副标题一行（未通过原因缩短）。', '20 pt margins, 72 pt rows, status as dot + word, one-line subtitles.'), [['my-templates', 'normal'], ['my-templates', 'imported']]],
        [T('全部弹层 · 关闭固定在同一位置（左上）', 'All sheets · Close in one place (leading edge)'), T('负责人 12-19 更新规则：关闭按 HIG 放在系统取消位（左上），完成在右上，每个弹层同一位置。原来大多数在左上、一部分在右上（居中卡片、全屏覆盖、自带标题栏的 D 高弹层），现在全部在左上；D 高弹层的返回在 × 旁边，菜单在右上。新做的邀请、邀请商家、队伍状态全屏也一样。', 'Owner 12-19 rule update: Close sits in the system cancellation position (leading edge), Done trailing, same place on every sheet. Most sheets had it leading, some trailing (centred cards, full-screen covers, D sheets with their own header); all are leading now; in D sheets a back chevron sits next to it and menus trail.'), [['settings', 'normal'], ['publish-topic', 'normal'], ['club-director', 'merchants'], ['club-live-board', 'team']]],
        [T('去掉内容里的「返回 / 关闭 / 上一步」按钮', 'No 返回 / 关闭 / 上一步 buttons inside content'), T('17 个文件里的底部「关闭」「返回上一页」删掉（× 和左上返回已经有）；只剩「返回」的死胡同状态改成往前走的动作（去首页、去俱乐部、申请成为主理人、回到俱乐部、重试）。发布活动：去掉步骤条（改「1 / 3 · 标题」），去掉底部「上一步」（左上返回退一步），发布成功加「查看项目 / 完成」。', 'Bottom 关闭 / 返回上一页 removed in 17 files; dead-end states now offer a way forward. 发布活动: no step pills, no bottom 上一步 (nav back steps back), success → 查看项目 / 完成.'), [['publish-activity', 'step2'], ['publish-activity', 'success'], ['club-workbench', 'gone'], ['topic-detail', 'missing-param'], ['club-enroll', 'no-permission']]],
        [T('文案 · 标签，不是说明', 'Copy · labels, not explanations'), T('去掉「原型 / 演示 / 模拟」字样（21 个文件）；长段灰字改短标签：开始漫游三张卡、自由探索、俱乐部推广、城市影响、夜行分享、附近的局、季节印章图例、小队周记、黑名单、入会申请、通知设置、AI 策划。', 'Removed 原型 / 演示 / 模拟 from labels and toasts (21 files); long grey paragraphs became short labels across play hub, free explore, club promo, impact, safety, stamps legend, crew diary, blocked users, join requests, notification settings, AI planner.'), [['play-hub', 'normal'], ['fe-play', 'normal'], ['impact-memory', 'normal'], ['safety-share', 'normal'], ['privacy-nearby', 'normal'], ['stamp-set', 'normal'], ['crew-diary', 'normal'], ['blocked-users', 'normal'], ['guardian-auth', 'guardian-code']]],
        [T('实体都能点 · 徽章对齐', 'Entities tappable · badges aligned'), T('俱乐部名、商家名在任何页面以纯文字出现时都能点进对应页面。队伍详情：成员头像可点（名字 + 队长 / 队员写在下面，不再压在头像上），三项数字改成三格大数字，过期时间一行小字。', 'Club and merchant names shown as plain text anywhere open their page. Team detail: member avatars are tappable with name + role below, counts as a three-column grid, expiry as a caption.'), [['team-detail', 'normal'], ['dc-events', 'normal'], ['user-profile', 'normal'], ['journey-report', 'normal']]],
        [T('修复', 'Fixes'), T('体感小游戏默认状态页面上显示了程序报错文字，已修；好友主页有横向滚动，已修。', 'play-sensor showed a raw error text in its default state; friend-profile scrolled sideways. Both fixed.'), [['play-sensor', 'normal'], ['friend-profile', 'normal']]],
      ];
      const fb4 = `<div class="wn-sec"><b translate="no">${T('12-19 第三轮 · 设计标准（NRC / Strava）· 已改', '12-19 round 3 · design standard (NRC / Strava) · done')}</b><small translate="no">handoff/PROTO-INTEGRATED-1218-REPORT.md § owner-1219d</small></div>${FB4.map(([h, d, links]) => `<div class="wn-row"><div class="wn-h"><b translate="no">${esc(h)}</b></div><p class="wn-fb" translate="no">${esc(d)}</p>${links ? `<div class="wn-sts">${links.map(([id, st]) => `<button class="wn-st"${at({ push: id, pstate: st })} translate="no">#/${esc(id)}?state=${esc(st)}</button>`).join('')}</div>` : ''}</div>`).join('')}`;
      const fb3 = `<div class="wn-sec"><b translate="no">${T('12-19 负责人 v4 原型对齐 · 已改', '12-19 aligned with the owner\'s v4 prototypes · done')}</b><small translate="no">handoff/PROTO-INTEGRATED-1218-REPORT.md § owner-1219c</small></div>${FB3.map(([h, d, links]) => `<div class="wn-row"><div class="wn-h"><b translate="no">${esc(h)}</b></div><p class="wn-fb" translate="no">${esc(d)}</p>${links ? `<div class="wn-sts">${links.map(([id, st]) => `<button class="wn-st"${at({ push: id, pstate: st })} translate="no">#/${esc(id)}?state=${esc(st)}</button>`).join('')}</div>` : ''}</div>`).join('')}`;
      const fb2 = `<div class="wn-sec"><b translate="no">${T('12-19 负责人反馈 · 第二轮 · 已改', '12-19 owner feedback · round 2 · done')}</b><small translate="no">handoff/PROTO-INTEGRATED-1218-REPORT.md § 12-19 round 2</small></div>${FB2.map(([h, d, links]) => `<div class="wn-row"><div class="wn-h"><b translate="no">${esc(h)}</b></div><p class="wn-fb" translate="no">${esc(d)}</p>${links ? `<div class="wn-sts">${links.map(([id, st]) => `<button class="wn-st"${at({ push: id, pstate: st })} translate="no">#/${esc(id)}?state=${esc(st)}</button>`).join('')}</div>` : ''}</div>`).join('')}`;
      if (state === 'owner-1219d') return `${fb4}<div style="height:60px"></div>`;
      if (state === 'owner-1219b') return `${fb3}${fb2}<div style="height:60px"></div>`;
      if (state === 'owner-1219') return `${fb}<div style="height:60px"></div>`;
      return `${intro}${fb4}${fb3}${fb2}${fb}${chips}${body}<div style="height:60px"></div>`;
    },
  });
  // first in the list
  P.order = ['whats-new-1218'].concat(P.order.filter((x) => x !== 'whats-new-1218'));

  const st = document.createElement('style');
  st.textContent = `
.wn-intro{margin:4px 16px 12px;color:var(--ink2);font-size:14px;line-height:1.5}
.wn-chips{display:flex;flex-wrap:wrap;gap:6px;margin:0 16px 8px}
.wn-chips button{border:0;border-radius:16px;padding:6px 11px;background:#1C1C1E;color:var(--ink2);font:600 13px var(--sys);cursor:pointer}
.wn-chips button.sel{background:#FF9F0A;color:#000}
.wn-sec{margin:22px 16px 8px;display:flex;flex-direction:column;gap:2px}
.wn-sec b{font:700 19px var(--sysd);color:#FFB340}.wn-sec small{font:11px var(--mono,monospace);color:var(--ink3)}
.wn-row{margin:0 16px 10px;padding:12px 14px;border-radius:18px;background:#1C1C1E;display:flex;flex-direction:column;gap:7px}
.wn-h{display:flex;align-items:baseline;justify-content:space-between;gap:8px}.wn-h b{font:700 16px var(--sysd)}
.wn-h code{font:11px var(--mono,monospace);color:#FFB340;background:rgba(255,159,10,.12);padding:2px 6px;border-radius:6px}
.wn-kv{display:grid;grid-template-columns:76px 1fr;gap:8px;align-items:start}
.wn-kv span{font-size:11.5px;color:var(--ink3);padding-top:2px}.wn-kv p{margin:0;font-size:13px;line-height:1.45;color:var(--ink)}
.wn-sts{display:flex;flex-wrap:wrap;gap:5px}
.wn-st{border:.5px solid #3A3A3C;background:#2C2C2E;color:var(--ink2);border-radius:10px;padding:3px 8px;font:12px var(--mono,monospace);cursor:pointer}
.wn-st.first{color:#64D2FF;border-color:rgba(100,210,255,.35)}
.wn-fb{margin:0;font-size:13px;line-height:1.5;color:var(--ink2)}
.wn-q{margin:2px 16px 8px;padding:10px 14px;border-radius:16px;background:rgba(255,159,10,.08);border:.5px solid rgba(255,159,10,.3)}
.wn-q summary{cursor:pointer;font:600 14px var(--sys);color:#FFB340}
.wn-q ol{margin:8px 0 2px;padding-left:20px;font-size:13px;line-height:1.5;color:var(--ink2)}.wn-q li{margin-bottom:6px}
`;
  document.head.appendChild(st);
})(window.Proto);
