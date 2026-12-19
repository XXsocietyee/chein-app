# Pop-up inventory (v4 · owner review 2026-12-19)

Branch `proto/integrated-1218`. Types follow `handoff/LANE-POPUPS-TALL.md` §1 (branch `proto/popups-tall`):
**A** centred alert (`P.openDialog`) · **B** action sheet (`P.openActionSheet`) · **C** medium sheet · **D** tall sheet
(large title, round × top right, parent scales back, pinned bottom dock, grey terms) · **E** full-screen cover · **F** push.

Owner, 12-19: *“pop-ups were standardized and must look the same everywhere”* — the club director page (活动导演台)
still had its own sheets (更多, 出示团码, 商家: content cut off at the bottom, old header / ×, parent not receding).
This version audits **every** pop-up in the prototype again, converts each one to the kit primitive (container only,
content unchanged) and removes the CSS / JS that bypassed the kit.

## 12-19 round 2 (owner review 2) — new / changed pop-ups

| id | page | type | note |
|---|---|---|---|
| `merchants` 商家 | club-director | C → **D** | owner: full height; 招商 summary, 站点, 收到的申请, 定向邀请 log, dock 邀请商家 |
| `merchantInvite` 邀请商家 | club-director | **D** (second card, stacked on 商家) | 选商家 → 选站点 → 邀约承接 → 发出邀约 |
| 撤回协作邀约？ | club-director | **A** | red 撤回 / 再想想; the 商家 sheet stays |
| `teams` 队伍进度 | club-director | C → D (auto rule) | one more row (现场看板) made it taller than the medium detent |
| `member` 成员答题记录 | club-live-board (new) | **D** | status + location + 答题记录 |
| `teamBc` 队伍广播 | play-session / orient-world (global sheet) | **D** | compose (textarea) → 已发出 view |
| `teamBcOff` 队伍广播（已关闭） | play-session | **C** | one info card + 知道了 |
| `sc-share` | sc-clip | — | **removed** with the page |
| `bp-share`, `bc-share` | stamps / diary, club event | C / D unchanged | 9:16 option removed, one 3:4 image |
| `station-legend` sheets (explainer, opt-out, perk) | station-legend | — | **removed** with the page |

Kit (`proto.js`): a D sheet with `sub` no longer shows title + subtitle run together in the collapsed inline title.
Checked at 402×874 zh + en (see `PROTO-INTEGRATED-1218-REPORT.md` § R2 checks).

## How this was checked (12-19)

- **Every page-defined sheet** (`sheets:` on all 133 page modules, plus every global `P.sheets[...]` a page opens with
  `data-sheet`) — **361 sheets** — was opened in headless Chromium at **402×874**, in **zh and en**. For each one the run
  records the container (C / D / E / A), the sheet's top / bottom / corner radius, whether the kit's header and × are
  there, whether the page behind scales back (D), and **scrolls the sheet to the bottom and checks that its last
  element is above the dock / screen edge**, plus horizontal overflow.
- Result after the changes: **0 clipped, 0 sideways scroll, every D sheet has the kit header and recedes the parent,
  every C / D sheet has the round ×, 0 page errors** (zh and en).
- **Alerts and action sheets** are inline configs; they always go through `openDialog()` / `openActionSheet()`
  (source scan per file below). The kit still decides their container when they open (informative alert → C card,
  long alert → D, action sheet > 6 rows → D).
- `roam-session` is skipped: it freezes headless Chromium on this and on the 12-18 commit (unchanged).

## What changed on 12-19 (kit level, `proto.js`)

- **Page-drawn sheet headers are adopted by the kit.** A tall sheet whose page drew its own header row
  (`P.ui.sheetHead`'s × / title / ✓, the publish flow's `fabu` / `pt-eh` header, `tto-hd`, `xm-pd-sh`, `gi-sh .hd`) now
  gets the one D header: its × (or 退出) becomes the round × top right with its action, a ‹ back becomes the round
  secondary button top left, its ✓ / 完成 becomes the primary pill in the pinned dock (or is dropped when the sheet
  already has one). On a medium sheet the same row takes the C look (round × left, centred title, blue ✓ right).
  Before, these sheets kept their own header, so tall sheets showed the small centred C header and no large title.
- **A sheet that is really a destructive confirm opens as A.** `openSheet()` opens `res.alert` with `P.openDialog`
  (`B.dangerSheet` in the clubs lanes returns it). `openDialog` takes an optional third button (`alt`).
- **Sheets never scroll sideways** (`proto.css`: `.sheet, .sheet > .dock-scroll { overflow-x: hidden }`) — the grabber
  made every medium sheet pannable by 8 px.

## Converted on 12-19 (id · page · before → after)

| page | sheet | before | after | what changed |
|---|---|---|---|---|
| channel | dc-server | D | D | lane glass background + own grabber button removed → kit sheet |
| channel | dc-invite | D | D | lane glass background + own grabber button removed → kit sheet |
| dc-channel-settings | dc-invite | D | D | lane glass background + own grabber button removed → kit sheet |
| club-enroll | clubs-a-enroll-search | D | D | autofocus scrolled the title above the sheet top → fixed (kit pick sheet) |
| club-director | members | D | D | own title row + thin ✕ + custom geometry (.sheet:has(.cdirect-sheet)) removed → kit D (large title, round ×, parent recedes) |
| club-checkin | refund | C | A | destructive confirm sheet → A alert |
| club-director | merchants | C | C | own header + geometry removed → kit C (centred title, round ×) |
| club-director | more | D | D | own header + geometry removed → kit D; 结束主题 row opens an A alert (was a custom centred confirm) |
| club-director | code | C | C | own header + geometry removed → kit C |
| club-payout | unbind | C | A | destructive confirm sheet → A alert |
| club-director | rules | D | D | own header (no ×) + geometry removed → kit D |
| club-director | broadcast | D | D | own header removed → kit D; 确认发送 + note in the pinned dock |
| club-director | broadcastLayer | D | D | own ‹ / ✕ layer header + fixed min-height removed → kit D as the 2nd card of the stack (opened from 成员); 发送 in the dock |
| club-director | chapter | C | C | own header removed → kit C; 确认解锁章节 + warning in the dock |
| club-director | teams | C | C | own header removed → kit C |
| club-director | roles | C | D | own header removed → kit (opens D: content taller than the medium detent); 确认分配 in the dock |
| club-director | incident | C | C | own header removed → kit C; 确认处理 + note in the dock |
| team-detail | quit | C | A | destructive confirm sheet → A alert (consequences as its message) |
| club-topic-detail | endSession | C | A | destructive confirm sheet → A alert |
| team-detail | disband | C | A | destructive confirm sheet → A alert with a 3rd button 改为退出队伍 |
| club-topic-detail | endTopic | C | A | destructive confirm sheet → A alert |
| team-detail | kick | C | A | destructive confirm sheet → A alert |
| team-detail | reject | C | A | destructive confirm sheet → A alert |
| search | hs-filter | D | D | C header kept on a tall sheet → kit D header |
| merchant-intro | mi-hours | D | D | C header kept on a tall sheet → kit D header (✓ dropped, 完成 pill docked) |
| search-map | hs-filter-map | D | D | C header kept on a tall sheet → kit D header |
| square | viewer | D | E | D with own × row → E cover (photo viewer) |
| journey-report | nodephoto | C | E | C with 关闭 pill → E cover (photo viewer) |
| p3-badge-wall | badge | D | D | own title row + glass × → kit D (large title) |
| poi-detail | photo | C | E | C with 关闭 pill → E cover (photo viewer) |
| participation-list | detail | C | D | C with own ‹ / title / × row → kit D (detail) |
| game-import | cat | C | C | 退出 / 完成 text header → kit C header |
| game-import | up | C | C | 退出 / 完成 text header → kit C header |
| template-editor | game | D | D | own 退出 / 完成 header → kit D header (× top right, 完成 → docked pill) |
| publish-activity | accats | C | C | own header → kit C header |
| template-editor | tools | C | C | own header → kit C header (round × / centred title / ✓) |
| template-editor | cats | D | D | own × / ✓ header → kit D header |
| publish-topic | covers | D | D | own ‹ header → kit D header (‹ as the round secondary button) |
| template-editor | mod | D | D | own × / ✓ header → kit D header |
| project-edit | covers | D | D | own ‹ header → kit D header |
| template-editor | addmod | C | C | own header → kit C header |
| publish-topic | cast | C | C | own header → kit C header |
| template-editor | preview | D | D | own × header → kit D header |
| project-edit | cast | C | C | own header → kit C header |
| publish-topic | role | C | C | own header → kit C header |
| template-detail | viewer | C | E | C → E cover (photo viewer) |
| publish-topic | games | D | D | own ‹ header → kit D header |
| topic-template-detail | viewer | C | E | C → E cover (photo viewer) |
| project-edit | games | D | D | own ‹ header → kit D header |
| publish-topic | preview | D | E | D with own × bar → E cover (player-view preview of a multistep publish flow; × is the cover's) |
| project-edit | preview | D | E | D with own × bar → E cover |
| project-edit | story | D | D | own × / ✓ header → kit D header |
| publish-topic | tto-cover | D | D | own × / ✓ header → kit D header |
| project-edit | read | C | C | own header → kit C header |
| publish-topic | tto-date | D | D | own × / ✓ header → kit D header |
| topic-detail | photo | C | E | C with 关闭 pill → E cover (photo viewer) |
| club-director | 结束主题 / 结束活动 / 取消本场 (`dirEndTheme`, `dirEnd`, `dirCancel`) | custom centred confirm (`t2`, own `.dialog.cdirect-t2` styles) | A | `P.openDialog` danger alert; the dialog MutationObserver and the `t2` CSS are removed |
| channel (im-chat, channel-chat, post-detail, compose) | image viewer `CH.viewer` → `ch-viewer` | custom overlay appended to `#phone` | E | kit cover (round × top left); swipe / save / forward / more unchanged |
| topic-template (主题详情 角色) | character card `tt.openChar` → `tt-char` | custom centred card with own scrim and × | D | kit tall sheet, 看他的路线 in the dock |
| channel · discord lane | `dc-server`, `dc-invite`, `dc-setup` | lane glass background + own grabber button (`.sheet:has(.dcx-…)`) | C / D | kit sheet look; the resize button is gone (drag the kit grabber) |

**Removed custom CSS / JS that bypassed the kit:** `.sheet:has(.cdirect-sheet)` geometry, `.cdirect-sh` / `.cdirect-x` /
`.cdirect-bk` header, `.cdirect-sheet.layer` fixed height, `.dialog.cdirect-t2` + `.cdirect-t2btn` and the `#dialog`
observer (`clubs-b/club-director.js`); `.sheet:has(.dcx-gs|.dcx-sh|[data-dcx-inviteSheet])` and `.dcx-size`
(`channel/discord2.js`); `.tt-cpop` container (`topic-template/native.js`); the `.channel-viewer` overlay container
(`channel/_shared.js`).

## Summary (after 12-19)

| type | sheets |
|---|---|
| A | 8 |
| C | 224 |
| C (centred card) | 1 |
| D | 118 |
| E | 10 |

Before (12-18 inventory) → after:

| before | after | sheets |
|---|---|---|
| C | C | 219 |
| D | D | 116 |
| C | A | 8 |
| D | C | 5 |
| C | E | 5 |
| D | E | 3 |
| E | E | 2 |
| C | D | 2 |
| C (centred card) | C (centred card) | 1 |

## Not pop-ups (kept, by design)

| where | what | why it is not one of A–F |
|---|---|---|
| `channel/_shared.js` | voice-record HUD (`channel-rec`) | press-and-hold indicator, not a modal |
| `channel/_shared.js` | long-press message menu + reactions | iOS context menu (HIG menus), not a sheet |
| `core/zz-ix.js` | long-press context menu (`.ctx`) | iOS context menu |
| `impact/safety.js` | live-route capsule | status capsule; tapping it opens the kit sheet `safety-share` |
| `roam-journey/passport.js`, `core/zz-flow.js` | tile → page zoom | transition into a push (F) |
| `topic-template/flip.js` | chapter card flip | card-zoom interaction on the topic page (owner-approved motion) |
| `gameplay/zz-fe-hero.js` | free-explore 3D shop card | approved free-explore hero card (AGENTS.md: “free explore + 3D shop card”) |
| `roam-journey/p3.js` | stamp album stamp zoom (`fly`) | card-zoom from the tile; tap anywhere returns |
| `widgets/widgets-gallery.js` | StandBy demo | device-mode demo, not app UI |
| `onboarding/onboarding.js` | 保存你的印章 sign-in card | uses the kit B element and markup (`#asheet .rv-card`), ≤ 6 buttons |

## Alerts / action sheets / covers per file (source scan)

| file | alerts | action sheets | cover calls |
|---|---|---|---|
| `pages/bets-passport/_shared.js` | 1 | 0 | 0 |
| `pages/bets-passport/passport.js` | 4 | 1 | 0 |
| `pages/channel/_shared.js` | 2 | 5 | 1 |
| `pages/channel/aa-poster.js` | 0 | 1 | 2 |
| `pages/channel/channel-admin.js` | 4 | 1 | 0 |
| `pages/channel/chat.js` | 3 | 2 | 0 |
| `pages/channel/discord.js` | 1 | 1 | 0 |
| `pages/channel/discord2.js` | 4 | 4 | 0 |
| `pages/channel/friend-profile.js` | 3 | 1 | 0 |
| `pages/channel/im-list.js` | 1 | 1 | 0 |
| `pages/channel/post.js` | 2 | 6 | 0 |
| `pages/channel/threads.js` | 0 | 5 | 0 |
| `pages/channel/zz-messages.js` | 1 | 3 | 0 |
| `pages/channel/zz-social.js` | 1 | 1 | 0 |
| `pages/clubs-a/00-shared.js` | 1 | 0 | 0 |
| `pages/clubs-a/detail.js` | 2 | 3 | 0 |
| `pages/clubs-a/forms.js` | 2 | 0 | 0 |
| `pages/clubs-a/zz-club3.js` | 1 | 0 | 0 |
| `pages/clubs-a/zz-fix.js` | 0 | 1 | 0 |
| `pages/clubs-b/club-director.js` | 1 | 0 | 0 |
| `pages/clubs-b/club-ops.js` | 1 | 1 | 0 |
| `pages/clubs-b/club-ops2.js` | 1 | 0 | 0 |
| `pages/clubs-b/club-topic.js` | 1 | 0 | 0 |
| `pages/clubs-b/team.js` | 2 | 0 | 0 |
| `pages/core/roots.js` | 0 | 5 | 0 |
| `pages/core/zz-bg.js` | 0 | 1 | 0 |
| `pages/core/zz-ix.js` | 2 | 0 | 0 |
| `pages/core/zz-popup-rules.js` | 2 | 1 | 0 |
| `pages/gameplay/city-fog.js` | 1 | 0 | 0 |
| `pages/gameplay/free-explore.js` | 2 | 1 | 0 |
| `pages/gameplay/monopoly.js` | 1 | 0 | 0 |
| `pages/gameplay/opt-play-team.js` | 1 | 0 | 0 |
| `pages/gameplay/orienteering.js` | 1 | 0 | 0 |
| `pages/gameplay/play-merchant.js` | 1 | 0 | 0 |
| `pages/gameplay/play-session.js` | 3 | 0 | 0 |
| `pages/gameplay/theme-picker.js` | 1 | 0 | 0 |
| `pages/gameplay/xmas.js` | 1 | 0 | 0 |
| `pages/gameplay/zz-platform.js` | 0 | 0 | 2 |
| `pages/home-search/feed.js` | 3 | 0 | 0 |
| `pages/home-search/merchant.js` | 2 | 1 | 0 |
| `pages/home-search/social.js` | 3 | 7 | 1 |
| `pages/home-search/zz-discover.js` | 2 | 2 | 0 |
| `pages/impact/impact.js` | 1 | 1 | 0 |
| `pages/member/account.js` | 6 | 6 | 0 |
| `pages/member/growth.js` | 1 | 0 | 0 |
| `pages/member/settings.js` | 6 | 2 | 0 |
| `pages/member/trust.js` | 0 | 1 | 0 |
| `pages/roam-journey/journey.js` | 0 | 1 | 1 |
| `pages/roam-journey/roam.js` | 5 | 2 | 1 |
| `pages/scan-collectible/merchant.js` | 1 | 4 | 0 |
| `pages/scan-collectible/player.js` | 1 | 2 | 0 |
| `pages/ticketing-a/activity.js` | 4 | 2 | 0 |
| `pages/ticketing-a/checkout.js` | 5 | 1 | 0 |
| `pages/ticketing-a/market.js` | 3 | 1 | 0 |
| `pages/ticketing-a/official-ops.js` | 3 | 0 | 1 |
| `pages/ticketing-a/zz-opt.js` | 3 | 0 | 0 |
| `pages/ticketing-b/invoice.js` | 1 | 0 | 0 |
| `pages/ticketing-b/orders.js` | 1 | 1 | 0 |
| `pages/ticketing-b/wallet.js` | 1 | 0 | 0 |
| `pages/ticketing-b/zz-published-coupons.js` | 1 | 0 | 0 |
| `pages/topic-template/ar-3d.js` | 1 | 1 | 0 |
| `pages/topic-template/game-import.js` | 1 | 1 | 0 |
| `pages/topic-template/my-templates.js` | 2 | 2 | 0 |
| `pages/topic-template/projects.js` | 13 | 4 | 0 |
| `pages/topic-template/publish-template.js` | 12 | 4 | 0 |
| `pages/topic-template/publish-topic.js` | 24 | 7 | 1 |
| `pages/topic-template/template.js` | 7 | 3 | 2 |
| `pages/topic-template/topic.js` | 5 | 6 | 1 |
| `pages/widgets/widgets-gallery.js` | 2 | 1 | 1 |
| `pages/zz-bets-clubs/00-shared.js` | 0 | 1 | 0 |
| `pages/zz-bets-clubs/event.js` | 2 | 0 | 1 |
| `pages/zz-bets-clubs/legend.js` | 1 | 1 | 0 |
| `pages/zz-bets-clubs/pickup.js` | 1 | 0 | 0 |

## Every page-defined sheet

*before* = the 12-18 inventory (`D` there was "D (old full)"); *after* = measured on 12-19; *check* = zh + en, 402×874:
last element visible after scrolling, no sideways scroll, D recedes the parent.

| page | sheet | title | before | after | check | action |
|---|---|---|---|---|---|---|
| me | myqr | 我的城瘾码 | C | C | ok | — |
| channel | invite | 合作邀请 | C | C | ok | — |
| me | player-code | 我的玩家码 | C | C | ok | — |
| channel | dc-server |  | D | D | ok | 12-19: lane glass background + own grabber button removed → kit sheet |
| popup-rules | pr-medium | 退改规则 | C | C | ok | — |
| me | share-profile | 分享我的主页 | C | C | ok | — |
| channel | dc-invite | 邀请好友加入 外滩夜行俱乐部 | D | D | ok | 12-19: lane glass background + own grabber button removed → kit sheet |
| popup-rules | act-detail | 外滩夜行计划 | D | D | ok | — |
| passport-sets | bp-rules | 公平规则 | C | C | ok | — |
| popup-rules | __glassVerify |  | E | E | ok | — |
| popup-rules | pr-compose | 申诉这次判定 | D | D | ok | — |
| stamp-set | stamp | 豫园 | D | D | ok | — |
| stamp-earn | bp-plate-help | 找不到站牌码 | C | C | ok | — |
| stamp-set | bp-share | 分享图片 | C | C | ok | — |
| stamp-set | bp-rules | 公平规则 | C | C | ok | — |
| crew-diary | bp-consent | 我的足迹分享 | C | C | ok | — |
| channel-create | clubPick | 关联俱乐部 | C | C | ok | — |
| channel-info | notice | 置顶公告 | C | C | ok | — |
| im-chat | chanPhotos | 选择图片 | C | C | ok | — |
| channel-info | rename | 修改频道名称 | C | C | ok | — |
| channel-chat | chanPhotos | 选择图片 | C | C | ok | — |
| im-chat | chanLocation | 发送位置 | D | D | ok | — |
| dc-events | share | 分享 | C | C | ok | — |
| channel-info | nick | 我在本频道的昵称 | C | C | ok | — |
| channel-chat | chanLocation | 发送位置 | D | D | ok | — |
| im-chat | chanRoutes | 选择路线 | D | D | ok | — |
| channel-info | history | 查找聊天记录 | D | D | ok | — |
| channel-chat | chanRoutes | 选择路线 | D | D | ok | — |
| im-chat | reviewLog | 生成时记录 | C | C | ok | — |
| channel-info | members | 全部成员 · 6 | D | D | ok | — |
| dc-event | share | 分享 | C | C | ok | — |
| channel-chat | reviewLog | 生成时记录 | C | C | ok | — |
| im-chat | chanEmoji | 表情 | C | C | ok | — |
| channel-info | invite | 邀请成员 | C | C | ok | — |
| channel-chat | chanEmoji | 表情 | C | C | ok | — |
| im-chat | chanForward | 转发给 | C | C | ok | — |
| channel-info | share | 分享 | C | C | ok | — |
| channel-chat | chanForward | 转发给 | C | C | ok | — |
| im-chat | chanSearch | 查找聊天记录 | D | D | ok | — |
| dc-calendar | share | 分享 | C | C | ok | — |
| channel-chat | chanNotice | 频道公告 | C | C | ok | — |
| channel-chat | chanMention | 选择提醒的人 | C | C | ok | — |
| channel-chat | dcRoster | 成员 · 6 | D | D | ok | — |
| channel-chat | chanSearch | 搜索 #闲聊 | D | D | ok | — |
| dc-channel-settings | dc-invite | 邀请好友加入 外滩夜行俱乐部 | D | D | ok | 12-19: lane glass background + own grabber button removed → kit sheet |
| friend-profile | avatar | 阿柚 | C | C | ok | — |
| im-list | invite | 合作邀请 | C | C | ok | — |
| post-detail | reply | 回复评论 | D | D | ok | — |
| post-compose | drafts | 草稿箱 | C | C | ok | — |
| friend-profile | badgesOther | TA 的徽章 | C | C | ok | — |
| post-compose | activity | 选择活动 | C | C | ok | — |
| post-compose | topic | 添加话题 | C | C | ok | — |
| post-compose | club | 发到俱乐部 | C | C | ok | — |
| club-detail | publish | 发布主题 | C | C | ok | — |
| club-enroll | clubs-a-enroll-search | 搜索报名人 | D | D | ok | 12-19: autofocus scrolled the title above the sheet top → fixed (kit pick sheet) |
| club-director | members | 成员 | D | D | ok | 12-19: own title row + thin ✕ + custom geometry (.sheet:has(.cdirect-sheet)) removed → kit D (large title, round ×, parent recedes) |
| club-checkin | refund |  | C | A | ok | 12-19: destructive confirm sheet → A alert |
| club-director | merchants | 商家 | C | C | ok | 12-19: own header + geometry removed → kit C (centred title, round ×) |
| club-director | more | 更多 | D | D | ok | 12-19: own header + geometry removed → kit D; 结束主题 row opens an A alert (was a custom centred confirm) |
| club-director | code | 出示团码 | C | C | ok | 12-19: own header + geometry removed → kit C |
| club-settlement | topic | 外滩建筑线索 · 主题结算 | C | C | ok | — |
| club-payout | unbind |  | C | A | ok | 12-19: destructive confirm sheet → A alert |
| club-event-ops | topic | 主题 | C | C | ok | — |
| club-director | rules | 退出与暂停规则 | D | D | ok | 12-19: own header (no ×) + geometry removed → kit D |
| club-settlement | session | 本场结算明细 | C | C | ok | — |
| club-event-ops | lead | 默认负责人 | C | C | ok | — |
| club-director | broadcast | 定向广播 | D | D | ok | 12-19: own header removed → kit D; 确认发送 + note in the pinned dock |
| club-settlement | ledger | 核销 #20831 | C | C | ok | — |
| club-event-ops | date | 选择日期 | C | C | ok | — |
| club-director | broadcastLayer | 定向广播 | D | D | ok | 12-19: own ‹ / ✕ layer header + fixed min-height removed → kit D as the 2nd card of the stack (opened from 成员); 发送 in the dock |
| club-governance | member | 选择成员 | C | C | ok | — |
| club-settlement | settleRef | 标记已线下结清？ | C | C | ok | — |
| club-event-ops | time | 集合时刻 | C | C | ok | — |
| club-director | chapter | 章节控制 | C | C | ok | 12-19: own header removed → kit C; 确认解锁章节 + warning in the dock |
| club-governance | transfer | 转让主理人给… | C | C | ok | — |
| club-settlement | stage | 资金阶段 | C | C | ok | — |
| club-event-ops | cancel | 取消本场活动 | D | D | ok | — |
| club-director | teams | 队伍进度 | C | C | ok | 12-19: own header removed → kit C |
| club-governance | dur | 选择期限 | C | C | ok | — |
| club-director | roles | 角色分配 | C | D | ok | 12-19: own header removed → kit (opens D: content taller than the medium detent); 确认分配 in the dock |
| club-governance | ban | 确认封禁 | D | D | ok | — |
| club-director | incident | 现场事件 | C | C | ok | 12-19: own header removed → kit C; 确认处理 + note in the dock |
| club-topic-detail | more | 更多 | D | D | ok | — |
| club-governance | unban | 解除  的封禁 | D | D | ok | — |
| club-topic-story | answer | 答案 | D | D | ok | — |
| club-topic-detail | merchants | 商家 | C | C | ok | — |
| club-governance | transferReason | 转让主理人给 | D | D | ok | — |
| club-topic-detail | customers | 报名参与者 | D | D | ok | — |
| club-governance | report | 举报这位成员 | D | D | ok | — |
| team-create | activity | 为哪一场组队 | C | C | ok | — |
| club-topic-detail | broadcast | 定向广播 | D | D | ok | — |
| club-governance | appeal | 提交封禁申诉 | D | D | ok | — |
| team-detail | qr | 队伍二维码 | C | C | ok | — |
| team-create | size | 叫上队友 | C | C | ok | — |
| club-topic-detail | rules | 退出与暂停规则 | D | D | ok | — |
| team-detail | quit | 队伍二维码 | C | A | ok | 12-19: destructive confirm sheet → A alert (consequences as its message) |
| club-topic-detail | endSession | 退出与暂停规则 | C | A | ok | 12-19: destructive confirm sheet → A alert |
| team-detail | disband | 队伍二维码 | C | A | ok | 12-19: destructive confirm sheet → A alert with a 3rd button 改为退出队伍 |
| club-topic-detail | endTopic | 退出与暂停规则 | C | A | ok | 12-19: destructive confirm sheet → A alert |
| team-detail | kick | 队伍二维码 | C | A | ok | 12-19: destructive confirm sheet → A alert |
| club-topic-detail | scan | 扫码核销 | C | C | ok | — |
| team-detail | reject | 队伍二维码 | C | A | ok | 12-19: destructive confirm sheet → A alert |
| city-fog | more | 更多 | C | C | ok | — |
| club-topic-detail | opsTime | 修改集合时间 | C | C | ok | — |
| team-detail | report | 举报队伍 | C | C | ok | — |
| free-explore | date | 选择日期和时间 | C | C | ok | — |
| city-fog | runners | 附近正在走的人 | C | C | ok | — |
| club-topic-detail | unlock | 手动放行章节 | D | D | ok | — |
| team-detail | teamInvite | 邀请队友 | C | C | ok | — |
| free-explore | swap | 更换商家 | C | C | ok | — |
| club-topic-detail | teams | 队伍进度 | C | C | ok | — |
| free-explore | review | 商家评价 | D | D | ok | — |
| club-topic-detail | roles | 角色分配 | D | C | ok | D → C |
| free-explore | refund | 查看可退金额 | C | C | ok | — |
| club-topic-detail | incidents | 现场事件 | C | C | ok | — |
| club-topic-detail | share | 分享 | C | C | ok | — |
| play-arrive | opAppeal | 申诉这次到达 | D | D | ok | — |
| play-proof | opAppealPhoto | 申诉这次判定 | D | D | ok | — |
| play-arrive | opWhy | 为什么还不能到达 | C | C | ok | — |
| play-lead | tlBroadcast | 广播给全队 | D | D | ok | — |
| play-lead | tlRelease | 放出站点 | C | C | ok | — |
| play-merchant | game |  | C | C | ok | — |
| orienteering | rules | 规则 | C | C | ok | — |
| play-merchant | task | 到店任务 | C | C | ok | — |
| orienteering | board | 本场榜单 | C | C | ok | — |
| play-merchant | more | 更多 | C | C | ok | — |
| play-kit | all | 玩法 · 25 种 | D | D | ok | — |
| play-session | tools | 一猫三主 | D | D | ok | — |
| play-merchant | code | 核销码 | C | C | ok | — |
| play-session | bag | 背包 | D | C | ok | D → C |
| play-merchant | rate | 评价这家店 | D | D | ok | — |
| play-session | stop | 第 undefined 站 · 就在前方 | C | C | ok | — |
| play-session | qr | 入场码 | D | D | ok | — |
| play-session | guide | 出发前 | C | C | ok | — |
| play-session | chapters | 跳到哪一章？ | C | C | ok | — |
| xmas-hunt | card | 我的圣诞卡 | C | C | ok | — |
| play-session | cast | 人物表 | C | C | ok | — |
| play-hub | orientPick | 选择定向玩法 | C | C | ok | — |
| fe-play | feTools | 游玩工具 | C | C | ok | — |
| play-session | hints | 提示 | C | C | ok | — |
| play-hub | pfRules | 城市定向 · 规则 | C | C | ok | — |
| fe-play | feRules | 自由探索 · 怎么玩 | C | C | ok | — |
| play-recap | share | 分享 | C | C | ok | — |
| play-session | clues | 本局线索 | C | C | ok | — |
| fe-play | feStation |  | D | D | ok | — |
| play-session | peers | 同路的人 | C | C | ok | — |
| fe-play | feCode | 出示给店员扫 | C | C | ok | — |
| play-session | record | 我的游玩记录 | C | C | ok | — |
| play-session | music | 背景音乐 | C | C | ok | — |
| play-session | evidence | 证据卡 | C | C | ok | — |
| merchant-intro | mi-industry | 行业类型 | C | C | ok | — |
| search | hs-filter | 筛选 | D | D | ok | 12-19: C header kept on a tall sheet → kit D header |
| play-session | lightbox |  | D | D | ok | — |
| merchant-intro | mi-hours | 设置经营时间 | D | D | ok | 12-19: C header kept on a tall sheet → kit D header (✓ dropped, 完成 pill docked) |
| play-session | share | 分享 | D | C | ok | D → C |
| merchant-intro | mi-place | 选择店铺位置 | D | D | ok | — |
| play-session | mappop |  | D | D | ok | — |
| merchant-intro | mi-claim | 认领已有门店 | D | D | ok | — |
| search-map | list | 全部 4 个结果 | D | D | ok | — |
| play-session | board | 同行者榜 | C | C | ok | — |
| search-map | sel | 外滩夜行 | D | D | ok | — |
| play-session | cluebook | 线索册 | C | C | ok | — |
| square | report | 选择举报原因 | D | D | ok | — |
| search-map | hs-filter-map | 筛选 | D | D | ok | 12-19: C header kept on a tall sheet → kit D header |
| my-likes | share | 分享 | C | C | ok | — |
| play-session | consent | 同场路线 | C | C | ok | — |
| square | reply | 回复评论 | D | D | ok | — |
| square | viewer |  | D | E | ok | 12-19: D with own × row → E cover (photo viewer) |
| square | edit | 编辑帖文 | D | D | ok | — |
| scan-entry | se-code | 输入城瘾码 | C | C | ok | — |
| square | share | 分享 | C | C | ok | — |
| impact-month | impact-card | 本月足迹卡 | D | D | ok | — |
| profile-edit | intro | 个人介绍 | D | D | ok | — |
| profile-edit | name | 昵称 | C | C | ok | — |
| user-profile | share | 分享 | C | C | ok | — |
| profile-edit | pics | 探索作品 | C | C | ok | — |
| profile-edit | wechat | 联系二维码 | C | C | ok | — |
| profile-edit | prefs | 路线偏好 | C | C | ok | — |
| character | charHelp | 角色卡是什么 | C | C | ok | — |
| orient-score | review | 计分申诉 | D | D | ok | — |
| character | attr | 体力 | C | C | ok | — |
| badges | badge |  | D | D | ok | — |
| badges | share | 分享 | C | C | ok | — |
| badge-3d | share | 分享 | C | C | ok | — |
| video-bounty | vbRules | 视频悬赏规则 | C | C | ok | — |
| settings | howto | 城瘾玩法 | C | C | ok | — |
| video-bounty | vbAppeal | 申诉 | D | D | ok | — |
| settings | ai | AI 对话记录 | D | D | ok | — |
| settings | governance | 帖文处置与申诉 | D | D | ok | — |
| privacy | mediaPreview | 本人预览 | C | C | ok | — |
| legal | share | 分享 | C | C | ok | — |
| settings | privacy | 隐私与定位 | D | C | ok | D → C |
| report-detail | appealForm | 提交申诉 | D | D | ok | — |
| complaint | topic | 选择投诉活动 | C | C | ok | — |
| report-detail | appealConfirm | 确认提交申诉 | C | C | ok | — |
| complaint | type | 选择投诉类型 | C | C | ok | — |
| appeal | rep | 账号信誉 | C | C | ok | — |
| report-detail | appealBusy | 提交申诉 | C | C | ok | — |
| report-detail | appealOk | 申诉已受理 | C | C | ok | — |
| report-detail | appealFail | 申诉没有提交成功 | C | C | ok | — |
| report-detail | appealUnknown | 还没确认申诉是否提交 | C | C | ok | — |
| journey-report | rank | 榜单 | D | D | ok | — |
| journey-report | memory | 本局回忆 | D | D | ok | — |
| journey-promo | share | 分享 | C | C | ok | — |
| journey-seats | invite | 邀请同行 | C | C | ok | — |
| journey-report | nodephoto |  | C | E | ok | 12-19: C with 关闭 pill → E cover (photo viewer) |
| journey-seats | transfer | 转赠第 4 席 | D | D | ok | — |
| journey-report | share | 分享 | C | C | ok | — |
| journey-seats | editme | 以谁的身份游玩 | C | C | ok | — |
| journey-xmas-city | book | 上海 · 圣诞树图鉴 | D | D | ok | — |
| p3-badge-wall | badge | 开始在场 | D | D | ok | 12-19: own title row + glass × → kit D (large title) |
| p3-badge-3d | share | 分享 | C | C | ok | — |
| p3-object-cards | cats | 分类 | C | C | ok | — |
| roam-start | safety | 安全提示 | C | C | ok | — |
| roam-map | layers | 地图图层 | C | C | ok | — |
| p3-object-cards | obj | 外滩夜行票根 | D | D | ok | — |
| roam-passport | share | 分享 | C | C | ok | — |
| roam-map | ro-list | 地图内容 | D | D | ok | — |
| p3-object-cards | rename | 改名 | C | C | ok | — |
| roam-map | poi | 河畔咖啡 | C | C | ok | — |
| roam-record | sharecard | 分享足迹卡 | D | D | ok | — |
| poi-detail | photo |  | C | E | ok | 12-19: C with 关闭 pill → E cover (photo viewer) |
| poi-detail | featured | 手冲 · 苏州河拼配 | C | C | ok | — |
| poi-detail | challenge | 河边的那杯咖啡 | D | C | ok | D → C |
| roam-nearby | apply | 申请加入这支队伍 | D | D | ok | — |
| poi-detail | review | 评价据点 | D | D | ok | — |
| roam-nearby | range | 范围 | C | C | ok | — |
| poi-detail | share | 分享 | C | C | ok | — |
| roam-nearby | style | 地图样式 | C | C | ok | — |
| tools-export | share | 分享完整文件 | C | C | ok | — |
| sc-make | scm-rules | 收藏品怎么运作 | D | D | ok | — |
| sc-find | scp-help | 怎么找到它 | C | C | ok | — |
| sc-collection | scp-about | 收藏品是什么 | C | C | ok | — |
| activity-detail | review | 评价场次 | D | D | ok | — |
| official-detail | share | 分享 | C | C | ok | — |
| activity-detail | share | 分享 | C | C | ok | — |
| checkout | participants | 选择参与人信息 | C | C | ok | — |
| checkout-success | share | 分享 | C | C | ok | — |
| checkout | tickets | 选择票种 | C | C | ok | — |
| checkout | coupons | 选择优惠券 | D | D | ok | — |
| participant-pick | pkform | 新增参与人 | D | D | ok | — |
| market-pass | giftDone | 礼品已买好 | C | C | ok | — |
| checkout | pay | 确认付款 | C | C | ok | — |
| checkout | result |  | C | C | ok | — |
| official-organizer | privacy | 隐私保护 | C | C | ok | — |
| participation-list | detail | 参与详情 | C | D | ok | 12-19: C with own ‹ / title / × row → kit D (detail) |
| participation-detail | pd-code | 出示核销码 | C | C | ok | — |
| participation-detail | pd-scan | 扫场地码签到 | C | C | ok | — |
| invoice-apply | pick | 选择发票抬头 | C | C | ok | — |
| participation-detail | pd-edit | 修改报名信息 | C | C | ok | — |
| participation-detail | cs | 联系客服 | C | C | ok | — |
| order-list | cs | 联系客服 | C | C | ok | — |
| withdraw-apply | card | 选择到账银行卡 | C | C | ok | — |
| station-reveal | ar3-mode | 东西怎么出来 | C | C | ok | — |
| published-coupons | detail | 优惠券详情 | C | C | ok | — |
| withdraw-apply | stages | 资金阶段说明 | C | C | ok | — |
| station-reveal | ar3-fromapp | 从扫描 App 导入 | C | C | ok | — |
| withdraw-apply | cs | 联系客服 | C | C | ok | — |
| station-reveal | ar3-howto | 导入 3D 模型 | D | D | ok | — |
| game-import | cat | 选择分类 | C | C | ok | 12-19: 退出 / 完成 text header → kit C header |
| withdraw-apply | wd-cs | 联系平台客服提现 | C | C | ok | — |
| game-import | up | 上传方式 | C | C | ok | 12-19: 退出 / 完成 text header → kit C header |
| my-projects | audit | 审核记录 | C | C | ok | — |
| project-detail | audit | 审核记录 | C | C | ok | — |
| my-projects | appeal | 申诉 | D | D | ok | — |
| project-detail | appeal | 申诉 | D | D | ok | — |
| info-detail | share | 分享 | C | C | ok | — |
| project-detail | clubs | 合作俱乐部 | D | D | ok | — |
| earnings | withdraw | 提现 | C | C | ok | — |
| project-detail | merchants | 招商 | D | D | ok | — |
| earnings | receiver | 个人收款 | C | C | ok | — |
| project-detail | customers | 客户 | C | C | ok | — |
| project-detail | broadcast | 定向广播 | D | D | ok | — |
| template-editor | choice |  | C | C | ok | — |
| publish-activity | choice |  | C | C | ok | — |
| project-detail | qr | 主题二维码 | C | C | ok | — |
| template-editor | game | 选择玩法 | D | D | ok | 12-19: own 退出 / 完成 header → kit D header (× top right, 完成 → docked pill) |
| publish-activity | accats |  | C | C | ok | 12-19: own header → kit C header |
| project-detail | share | 分享 | C | C | ok | — |
| template-editor | tools |  | C | C | ok | 12-19: own header → kit C header (round × / centred title / ✓) |
| publish-activity | actpl | 我的模板 | D | D | ok | — |
| template-editor | cats | 选择玩法类别 | D | D | ok | 12-19: own × / ✓ header → kit D header |
| publish-topic | detail | 主题详情 | D | D | ok | — |
| publish-activity | collab | 选择合作者 | D | D | ok | — |
| template-editor | collab | 选择合作者 | D | D | ok | — |
| project-edit | detail | 主题详情 | D | D | ok | — |
| publish-topic | covers | 选择竖版封面 | D | D | ok | 12-19: own ‹ header → kit D header (‹ as the round secondary button) |
| publish-activity | time | 设置活动时间 | C | C | ok | — |
| template-editor | mod | 玩法 | D | D | ok | 12-19: own × / ✓ header → kit D header |
| project-edit | covers | 选择竖版封面 | D | D | ok | 12-19: own ‹ header → kit D header |
| publish-topic | mode |  | C | C | ok | — |
| template-editor | addmod |  | C | C | ok | 12-19: own header → kit C header |
| project-edit | mode |  | C | C | ok | — |
| publish-topic | cast |  | C | C | ok | 12-19: own header → kit C header |
| template-editor | preview | 玩家视角预览 | D | D | ok | 12-19: own × header → kit D header |
| project-edit | cast |  | C | C | ok | 12-19: own header → kit C header |
| publish-topic | role | 角色 | C | C | ok | 12-19: own header → kit C header |
| project-edit | role | 角色 | C | C | ok | — |
| publish-topic | look | 画面风格 | D | D | ok | — |
| template-detail | preview | 节点交互预览 | C | C | ok | — |
| project-edit | look | 画面风格 | D | D | ok | — |
| publish-topic | chapter | 章节 | C | C | ok | — |
| template-detail | report | 选择举报原因 | C | C | ok | — |
| project-edit | chapter | 章节 | C | C | ok | — |
| publish-topic | node | 节点 | C | C | ok | — |
| template-detail | viewer |  | C | E | ok | 12-19: C → E cover (photo viewer) |
| project-edit | node | 节点 | C | C | ok | — |
| publish-topic | games | 玩法模板 | D | D | ok | 12-19: own ‹ header → kit D header |
| topic-template-detail | viewer |  | C | E | ok | 12-19: C → E cover (photo viewer) |
| template-detail | reviews | 评价 · 4.6 | C | C | ok | — |
| project-edit | games | 玩法模板 | D | D | ok | 12-19: own ‹ header → kit D header |
| publish-topic | loc | 选择地点 | D | D | ok | — |
| topic-template-detail | share | 分享 | C | C | ok | — |
| template-detail | share | 分享 | C | C | ok | — |
| project-edit | loc | 选择地点 | D | D | ok | — |
| publish-topic | ticket | 票种 | C | C | ok | — |
| project-edit | ticket | 票种 | C | C | ok | — |
| publish-topic | date | 选择日期 | C | C | ok | — |
| project-edit | date | 选择日期 | C | C | ok | — |
| publish-topic | preview |  | D | E | ok | 12-19: D with own × bar → E cover (player-view preview of a multistep publish flow; × is the cover's) |
| template-shelf | alltags | 全部分类 | D | D | ok | — |
| topic-detail | ev-guests | 谁会去 | D | D | ok | — |
| project-edit | preview |  | D | E | ok | 12-19: D with own × bar → E cover |
| publish-topic | story |  | D | D | ok | — |
| topic-detail | buy | 标准单人票 | D | D | ok | — |
| project-edit | story | 第一章 · 门牌上的年份 | D | D | ok | 12-19: own × / ✓ header → kit D header |
| publish-topic | imgpick | 选择图片 | D | D | ok | — |
| topic-detail | session | 选择场次 | D | D | ok | — |
| publish-topic | read | 剧情 | C | C | ok | — |
| project-edit | imgpick | 选择图片 | D | D | ok | — |
| topic-detail | checkout | 确认订单 | D | D | ok | — |
| publish-topic | tto-cover | 选择封面 | D | D | ok | 12-19: own × / ✓ header → kit D header |
| project-edit | read |  | C | C | ok | 12-19: own header → kit C header |
| topic-detail | vote | 评价路线 | D | D | ok | — |
| publish-topic | tto-date | 开始时间 | D | D | ok | 12-19: own × / ✓ header → kit D header |
| topic-detail | prep | 开局前准备 | C | C | ok | — |
| topic-detail | photo |  | C | E | ok | 12-19: C with 关闭 pill → E cover (photo viewer) |
| topic-pricing-partner | profile | 外滩夜行俱乐部 | C | C | ok | — |
| topic-merchant-info | pick | 申请承接章节 | D | D | ok | — |
| topic-detail | login-hint | 登录后解锁 | C | C | ok | — |
| topic-merchant-apply | poi | 选择承接地点 | C | C | ok | — |
| topic-merchant-info | rules | 玩法规则 | C | C | ok | — |
| topic-detail | tto-history |  | C | C | ok | — |
| topic-merchant-info | qr | 本站打卡码 | C | C | ok | — |
| topic-merchant-apply | cal | 选择可配合日期 | C | C | ok | — |
| widgets-gallery | wg-edit |  | C (centred card) | C (centred card) | ok | — |
| topic-detail | tto-textsize |  | C | C | ok | — |
| topic-merchant-info | progress | 承接进度 | C | C | ok | — |
| topic-merchant-apply | time | 可配合时间 | C | C | ok | — |
| topic-detail | share | 分享 | C | C | ok | — |
| topic-merchant-info | chapter | 第二章 · 消失的钟楼 | C | C | ok | — |
| club-event | ev-guests | 谁会去 | D | D | ok | — |
| club-calendar | cal-sub | 订阅俱乐部日历 | C | C | ok | — |
| club-event | ev-link-reply | 回复：我去 | D | D | ok | — |
| meetup-checkin | ck-stamp |  | E | E | ok | — |
| station-legend | lg-rule | 常客怎么算 | C | C | ok | — |
| station-legend | lg-card | 常客卡 | C | C | ok | — |
| pickup-teams | pk-create | 发起一队 | C | C | ok | — |
| station-legend | lg-perk | 常客福利 | D | D | ok | — |
| pickup-teams | pk-code | 输入加入码 | C | C | ok | — |
| pickup-teams | pk-share | 加入码 | C | C | ok | — |
