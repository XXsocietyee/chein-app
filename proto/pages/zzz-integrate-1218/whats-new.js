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
    'passport-sets': ['List of seasonal stamp books (limited / always on / ended); extends the stamp album and roam passport, new app page', 'p3-stamp-album · roam passport tab', 'roam passport → 季节印章 tile; card on top of the stamp album'],
    'stamp-set': ['One book of 12 stamps: progress, hidden stamp, merchant colour version; extends the stamp album, new app page', 'p3-stamp-album', 'passport-sets'],
    'stamp-earn': ['Earn a stamp with location + station plate code (free); colour version unlocked in store; extends the city-stamp flow', 'city-stamp (/subpackageRoam/citystamp)', 'stamp-set'],
    'set-reward': ['Completion reward: numbered pin / postcard and pickup code; app only', 'app only', 'stamp-set'],
    'game-recap': ['Story recap of one game, export 9:16 / 3:4; extends the game result page, new app page', 'play-recap', 'play-recap "story recap" button; monthly recap'],
    'crew-diary': ['Weekly city diary of a club / friend squad (footprints need separate consent); app only', 'app only', 'tools-monthly-recap "more recaps"'],
    'sc-merchant-home': ['New "signature collectible" row on the merchant home (invite / review / live / paused); extends the mini-program merchant home', '/pages/merchant/index (not in the prototype)', 'Publish · merchant view (template?state=merchant)'],
    'sc-make': ['Merchant turns a signature object into a collectible: scan or import → details → preview → review; app only', 'app only', 'sc-merchant-home'],
    'sc-find': ['Find and collect the collectible in AR in the shop; app only', 'app only', 'sc-collection / sc-item'],
    'sc-collection': ['My city collection: sticker grid, silhouettes for unfound items, district filter; app only (collection book vs profile row is open)', 'app only (next to collection-book)', '收集册 (collection-book) → row on top'],
    'sc-item': ['Collectible detail: shop, address, collector number, delete the find record; app only', 'app only', 'sc-collection'],
    'sc-clip': ['9:16 reveal clip and 3:4 card after collecting, system share sheet; app only', 'app only', 'sc-find after collecting'],
    'club-event': ['One-screen invite page opened from a shared link (the friend may not be a member): Going / open the club; app only, members keep topic detail', 'replaces nothing (members use the topic-detail 新增 block)', 'club-detail → shared invite page'],
    'club-calendar': ['Subscribe to the club calendar (webcal), upcoming / past, each opens the member topic detail; app only', 'app only', 'club-detail → club calendar; topic-detail 新增 block'],
    'meetup-checkin': ['Check in within 200 m of the meeting point → "Attended in person" stamp and medal; extends mini-program club check-in', 'mini-program club/checkin-detail', 'topic-detail 新增 block (club-session)'],
    'station-legend': ['Local Legend (most visits in 90 days) board and optional merchant perk; extends the station card (new row)', 'poi-detail', 'poi-detail Local Legend row'],
    'pickup-teams': ['Public pick-up teams of 2–4 for one game (backend max 4), verification to join strangers; teams themselves stay on the existing pages', 'team-detail / team-join (not replaced)', 'topic-detail 新增 block (club-session)'],
    'station-reveal': ['显形 station AR settings + 3D model import (GLB / USDZ); extends mini-program publish/temp scan · 显形', 'template-editor (/pages/publish/temp)', 'template-editor → below participation mode'],
    'ar-reveal': ['Player AR reveal: on the ground / on a picture, falls back to an overlay; replaces the playkit scan overlay', '/pages/playkit cy-scan-ar (ar-gate)', 'Scan → 显形 AR'],
    'popup-rules': ['Spec page for the six pop-up types (HIG) and tall-sheet state variants; prototype reference only', 'prototype only (spec page)', 'review list'],
  };

  // Open owner questions, copied from each lane report (handoff/*-REPORT.md, "Open questions for the owner")
  const Q = {
    passport: [
      'US city content: the sets and recaps use Shanghai data in both regions, and only the platform rules switch. Should ?region=us show a US city set (for example a New York winter set)?',
      'Footprint sharing default: the prototype defaults it to on so the diary has content. Given PIPL and the consent rule, the lane recommends opt-in (off until the member turns it on). Please confirm.',
      'Merchant colour version: it is unlocked by "any purchase". Should there be a minimum amount, or a cap (for example one colour version per merchant per season), so it can\'t feel like paying for stamps?',
      'Physical rewards: 500 numbered pins per set, a 14-day hold, and pickup at 3 partner merchants. Who funds and stocks them? Is gifting allowed for the physical item, or only before pickup?',
      'Hidden stamp trigger: "下雪的夜里" needs weather plus time-of-day rules on the server. Is that acceptable, or should hidden stamps use fixed time windows only?',
    ],
    recaps: [
      'Recap copy: the city personality labels (弄堂考古家, 夜行收藏家) need a full label set with rules. Please confirm.',
      'Share sheet height: the share sheet opens at the medium detent, so its last row is below the fold, as on iOS. The native build should use the system UIActivityViewController with our 9:16 / 3:4 preview as its header.',
    ],
    collectible: [
      'Align the older station how-to: station-reveal\'s how-to sheet still says GLB only and 10 MB. Switch it to the native numbers used here (USDZ, warn at 10 万 / 2048, block at 30 万 / 4096 / 50 MB)?',
      'Merchant price: is making a collectible free for merchants in v1, or part of a paid merchant plan? Nothing is charged in the prototype.',
      'Gifting: should players be able to gift a duplicate or the item itself to a friend? If so, does the recipient count as having found it? Currently there is no gift at all.',
      'Hidden-variant conditions: the prototype uses fixed conditions (after 8 p.m., rainy days, Fridays, shop events). Is any free randomness acceptable (e.g. 1-in-10 per visit)? Left out to stay clear of loot-box rules.',
      '"In the shop" check: one-time GPS geofence, a QR or NFC tag at the counter, or both? A counter code would be fairer indoors, where GPS drifts.',
      'Multiple items per shop and other locations: v1 is "只在本店" with one signature item. Should chains get one item across all branches, or one per branch?',
      'Entry points: should the player collection be a fifth deck in the existing 收藏册 (collection-book), or a row on 我的? (Integration puts a row on top of 收集册 for review; 我的 keeps its pre-12-18 layout.)',
      'Clip export: rendered on the device (ReplayKit / AVFoundation from the AR session), or assembled from the model and a shop photo? Should the clip carry the "城瘾 Chein" end-card wordmark (it does now)?',
      'The 收 seal in English: keep the 收 glyph in English mode, or should US users see an English stamp?',
      'Review SLA wording: "通常 1 个工作日" is a placeholder.',
    ],
    clubs: [
      'Team size (fixed): team-create now caps teams at 4, the backend default. Should the bet-3 pick-up teams also stay at 4, or should the backend allow 5 for them?',
      'Medium-sheet checkmark: medium sheets with an <h4> title get the framework\'s blue ✓ next to the ×, so some sheets show both ✓ and a white primary pill. Keep it, or hide ✓ when the sheet already has a primary pill?',
      'Local Legend perk: is the merchant perk in v1? If so, who approves perks, and can a legend redeem only once a month (as drawn)?',
      'Verification provider: which provider per region (cn 实名, us ID check), and is one check enough for all pick-up teams?',
      'Entry points: the member path reaches the 新增 block on topic-detail through via=session. Should club-detail also get a marked entry to club-calendar,? (The integration branch adds it, dashed — confirm.)',
      'Station card change: the Local Legend row on poi-detail is inserted before the 店铺相册 block. If poi-detail changes upstream, that hook string has to match.',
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
    states: ['normal', 'owner-1219', 'passport', 'recaps', 'collectible', 'clubs', 'ar', 'popups', 'questions'],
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
      if (state === 'owner-1219') return `${fb}<div style="height:60px"></div>`;
      return `${intro}${fb}${chips}${body}<div style="height:60px"></div>`;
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
