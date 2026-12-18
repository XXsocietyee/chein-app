# Pop-up inventory (Pop-ups v3, 2026-12-18)

Branch `proto/popups-tall`. Types follow `handoff/LANE-POPUPS-TALL.md` §1: **A** centred alert · **B** action sheet · **C** medium sheet · **D** tall sheet · **E** full-screen cover · **F** push.

## How this was built

- **Sheets:** every page-defined `sheets:` entry (all pages, 306 sheets) was opened in headless Chromium at 390×844, once on the pre-change commit and once on this branch. The run recorded its class (medium / full / tall / pick / cover), its text fields, its list rows (`.cell` / `.lrow` / `.opt`) and its rendered height. The *before* column is the old framework; *after* is the result of the single rule `presentAs()` in `proto.js`.
- **Alerts and action sheets** are inline configs, so they were scanned in the source; the counts per file are below. The container for each one is now decided when it opens, by `openDialog()` / `openActionSheet()`:
  - an alert that only informs (one button, not destructive, not a warning or error, no follow-up action) becomes a C 知道了 card;
  - an informative alert with text over 120 characters, or any alert that would scroll or fill more than 60% of the screen, becomes a D tall sheet;
  - an action sheet with more than 6 rows becomes a D tall list;
  - in an action sheet, the destructive row moves to the top.
- **Covers (E)** are opened by callers that pass `data-cover` / `cover: true`. They were left as they are: they are scan, viewer, result and in-game screens, and §1 keeps those as E.
- **Content inside pages that copy the mini-program was not changed.** Only the container changed.

## Summary

| | count |
|---|---|
| sheets now C | 190 |
| sheets now D | 109 |
| sheets now C (centred card) | 1 |
| sheets now — | 6 |

Before → after:

| before | after | sheets |
|---|---|---|
| C | C | 180 |
| D (old full) | D | 107 |
| D (old full) | C | 10 |
| — | — | 6 |
| C (pick) | D | 2 |
| C (centred card) | C (centred card) | 1 |

Notes:
- **D (old full) → D (107 sheets):** same height as before, now in the tall look (large title, × top right, card stack, docked pills). No per-page change.
- **D (old full) → C (10 sheets):** each has one short input (rename, nickname, code entry, withdraw amount…), which §1 lists as C. Before, any input forced full height.
- **C (pick) → D (2 sheets):** search + list pickers are D.
- **`roam-session` (6 sheets, marked —):** the page freezes headless Chromium on both the old and the new commit, so these could not be measured. This predates this lane.

## Alerts that only inform (→ C card or D)

| file:line | page | title | now |
|---|---|---|---|
| `pages/clubs-a/detail.js:450` | club-detail | 申请已提交 | C 知道了 card (D if text > 120 chars) |
| `pages/clubs-a/detail.js:466` | club-detail | 已退出俱乐部 | C 知道了 card (D if text > 120 chars) |
| `pages/clubs-a/forms.js:275` | club-edit | 暂时不能解散 | A (kept: warning) |
| `pages/gameplay/monopoly.js:214` | monopoly | 城市大富翁怎么玩 | C 知道了 card (D if text > 120 chars) |
| `pages/home-search/feed.js:198` | merchant-intro | (dynamic) | C 知道了 card (D if text > 120 chars) |
| `pages/home-search/social.js:123` | my-likes | 收藏与推荐 | C 知道了 card (D if text > 120 chars) |
| `pages/member/settings.js:155` | privacy | (dynamic) | C 知道了 card (D if text > 120 chars) |
| `pages/ticketing-a/activity.js:252` | official-detail | (dynamic) | C 知道了 card (D if text > 120 chars) |
| `pages/topic-template/projects.js:675` | earnings | 联系平台客服提现 | C 知道了 card (D if text > 120 chars) |
| `pages/topic-template/projects.js:684` | earnings | 待结算 | C 知道了 card (D if text > 120 chars) |
| `pages/topic-template/projects.js:694` | earnings | (dynamic) | C 知道了 card (D if text > 120 chars) |
| `pages/topic-template/projects.js:697` | earnings | 联系平台客服提现 | C 知道了 card (D if text > 120 chars) |
| `pages/topic-template/publish-template.js:1102` | publish-template | (dynamic) | A (kept: follow-up action) |
| `pages/topic-template/publish-template.js:1143` | publish-template | 先给玩法起个名字 | A (kept: follow-up action) |
| `pages/topic-template/publish-template.js:1171` | publish-template | 还有 ${keys.length} 项没填好 | A (kept: follow-up action) |
| `pages/topic-template/publish-template.js:1476` | template-editor | 还有必填项没填好 | A (kept: follow-up action) |
| `pages/topic-template/topic.js:751` | topic-detail | 购买须知与退款规则 | C 知道了 card (D if text > 120 chars) |

All other alerts stay **A**: they confirm a destructive or payment step, or they block the task. The runtime still turns any of them into D if it would scroll.

## Alerts / action sheets / covers per file (source scan)

| file | alerts | action sheets | cover calls |
|---|---|---|---|
| `pages/channel/_shared.js` | 2 | 5 | 0 |
| `pages/channel/aa-poster.js` | 0 | 1 | 2 |
| `pages/channel/channel-admin.js` | 4 | 1 | 0 |
| `pages/channel/chat.js` | 3 | 2 | 0 |
| `pages/channel/discord.js` | 1 | 1 | 0 |
| `pages/channel/discord2.js` | 4 | 4 | 0 |
| `pages/channel/friend-profile.js` | 4 | 1 | 0 |
| `pages/channel/im-list.js` | 1 | 1 | 0 |
| `pages/channel/post.js` | 2 | 6 | 0 |
| `pages/channel/threads.js` | 0 | 5 | 0 |
| `pages/channel/zz-messages.js` | 1 | 3 | 0 |
| `pages/channel/zz-social.js` | 2 | 1 | 0 |
| `pages/clubs-a/00-shared.js` | 1 | 0 | 0 |
| `pages/clubs-a/detail.js` | 2 | 3 | 0 |
| `pages/clubs-a/forms.js` | 2 | 0 | 0 |
| `pages/clubs-a/zz-club3.js` | 3 | 1 | 0 |
| `pages/clubs-a/zz-fix.js` | 0 | 1 | 0 |
| `pages/clubs-b/club-ops.js` | 4 | 1 | 0 |
| `pages/clubs-b/club-ops2.js` | 2 | 0 | 0 |
| `pages/clubs-b/club-topic.js` | 1 | 1 | 0 |
| `pages/clubs-b/team.js` | 3 | 0 | 0 |
| `pages/core/roots.js` | 0 | 5 | 0 |
| `pages/core/zz-bg.js` | 0 | 1 | 0 |
| `pages/core/zz-ix.js` | 2 | 0 | 0 |
| `pages/core/zz-popup-rules.js` | 2 | 1 | 0 |
| `pages/gameplay/city-fog.js` | 2 | 0 | 0 |
| `pages/gameplay/free-explore.js` | 4 | 1 | 0 |
| `pages/gameplay/monopoly.js` | 2 | 0 | 0 |
| `pages/gameplay/opt-play-team.js` | 2 | 0 | 0 |
| `pages/gameplay/orienteering.js` | 3 | 0 | 0 |
| `pages/gameplay/play-merchant.js` | 5 | 0 | 0 |
| `pages/gameplay/play-session.js` | 6 | 2 | 0 |
| `pages/gameplay/theme-picker.js` | 1 | 0 | 0 |
| `pages/gameplay/xmas.js` | 2 | 0 | 0 |
| `pages/gameplay/zz-platform.js` | 0 | 0 | 2 |
| `pages/home-search/feed.js` | 4 | 1 | 0 |
| `pages/home-search/merchant.js` | 3 | 1 | 0 |
| `pages/home-search/search.js` | 3 | 0 | 0 |
| `pages/home-search/social.js` | 4 | 7 | 0 |
| `pages/home-search/zz-discover.js` | 3 | 2 | 0 |
| `pages/impact/impact.js` | 1 | 1 | 0 |
| `pages/impact/safety.js` | 2 | 0 | 0 |
| `pages/member/account.js` | 6 | 8 | 0 |
| `pages/member/growth.js` | 6 | 0 | 0 |
| `pages/member/settings.js` | 10 | 3 | 0 |
| `pages/member/trust.js` | 0 | 1 | 0 |
| `pages/roam-journey/journey.js` | 2 | 1 | 0 |
| `pages/roam-journey/p3.js` | 2 | 0 | 0 |
| `pages/roam-journey/roam.js` | 11 | 6 | 0 |
| `pages/roam-journey/tools.js` | 1 | 0 | 0 |
| `pages/roam-journey/zz-roam-opt.js` | 3 | 0 | 0 |
| `pages/ticketing-a/activity.js` | 4 | 2 | 0 |
| `pages/ticketing-a/checkout.js` | 5 | 1 | 0 |
| `pages/ticketing-a/market.js` | 4 | 1 | 0 |
| `pages/ticketing-a/official-ops.js` | 3 | 0 | 1 |
| `pages/ticketing-a/zz-opt.js` | 3 | 0 | 0 |
| `pages/ticketing-b/00-shared.js` | 1 | 0 | 0 |
| `pages/ticketing-b/invoice.js` | 1 | 0 | 0 |
| `pages/ticketing-b/orders.js` | 1 | 1 | 0 |
| `pages/ticketing-b/wallet.js` | 2 | 0 | 0 |
| `pages/ticketing-b/zz-published-coupons.js` | 1 | 0 | 0 |
| `pages/topic-template/game-import.js` | 1 | 1 | 0 |
| `pages/topic-template/my-templates.js` | 2 | 2 | 0 |
| `pages/topic-template/projects.js` | 14 | 4 | 0 |
| `pages/topic-template/publish-template.js` | 12 | 4 | 0 |
| `pages/topic-template/publish-topic.js` | 24 | 7 | 0 |
| `pages/topic-template/template.js` | 8 | 3 | 1 |
| `pages/topic-template/topic.js` | 5 | 6 | 0 |
| `pages/widgets/widgets-gallery.js` | 2 | 1 | 1 |

## Every page-defined sheet

Size: text fields / list rows / rendered height in px. The *action* column says what changed for that sheet.

| page | sheet | title | before | after | size | action |
|---|---|---|---|---|---|---|
| me | myqr | 我的城瘾码 | C | C | 0 / 0 / 440 | — |
| channel | invite | 合作邀请 | C | C | 0 / 0 / 471 | — |
| channel-create | clubPick | 关联俱乐部 | C | C | 0 / 0 / 372 | — |
| channel-info | notice | 置顶公告 | C | C | 0 / 0 / 288 | — |
| channel-info | rename | 修改频道名称 | D (old full) | C | 1 / 0 / 272 | → C (one short input) |
| channel-info | nick | 我在本频道的昵称 | D (old full) | C | 1 / 0 / 297 | → C (one short input) |
| channel-info | history | 查找聊天记录 | D (old full) | D | 1 / 0 / 781 | tall look |
| channel-info | members | 全部成员 · 6 | D (old full) | D | 1 / 0 / 781 | tall look |
| channel-info | invite | 邀请成员 | C | C | 0 / 0 / 258 | — |
| im-chat | chanPhotos | 选择图片 | C | C | 0 / 0 / 443 | — |
| im-chat | chanLocation | 发送位置 | D (old full) | D | 1 / 0 / 781 | tall look |
| im-chat | chanRoutes | 选择路线 | D (old full) | D | 1 / 0 / 781 | tall look |
| im-chat | reviewLog | 生成时记录 | C | C | 0 / 0 / 412 | — |
| im-chat | chanEmoji | 表情 | C | C | 0 / 0 / 338 | — |
| im-chat | chanForward | 转发给 | C | C | 0 / 0 / 484 | — |
| im-chat | chanSearch | 查找聊天记录 | D (old full) | D | 1 / 0 / 781 | tall look |
| channel-chat | chanPhotos | 选择图片 | C | C | 0 / 0 / 443 | — |
| channel-chat | chanLocation | 发送位置 | D (old full) | D | 1 / 0 / 781 | tall look |
| channel-chat | chanRoutes | 选择路线 | D (old full) | D | 1 / 0 / 781 | tall look |
| channel-chat | reviewLog | 生成时记录 | C | C | 0 / 0 / 388 | — |
| channel-chat | chanEmoji | 表情 | C | C | 0 / 0 / 338 | — |
| channel-chat | chanForward | 转发给 | C | C | 0 / 0 / 484 | — |
| channel-chat | chanNotice | 频道公告 | C | C | 0 / 0 / 288 | — |
| channel-chat | chanMention | 选择提醒的人 | C | C | 0 / 0 / 484 | — |
| channel-chat | dcRoster | 成员 · 6 | D (old full) | D | 1 / 0 / 781 | tall look |
| channel-chat | chanSearch | 搜索 #闲聊 | D (old full) | D | 1 / 0 / 781 | tall look |
| friend-profile | avatar | 阿柚 | C | C | 0 / 0 / 356 | — |
| friend-profile | badgesOther | TA 的徽章 | C | C | 0 / 0 / 215 | — |
| im-list | invite | 合作邀请 | C | C | 0 / 0 / 447 | — |
| post-detail | reply | 回复评论 | D (old full) | D | 1 / 0 / 781 | tall look |
| post-compose | drafts | 草稿箱 | C | C | 0 / 0 / 271 | — |
| post-compose | activity | 选择活动 | C | C | 0 / 0 / 354 | — |
| post-compose | topic | 添加话题 | D (old full) | C | 1 / 0 / 412 | → C (one short input) |
| post-compose | club | 发到俱乐部 | C | C | 0 / 0 / 316 | — |
| club-detail | publish | 发布主题 | C | C | 0 / 2 / 306 | — |
| club-director | members | 成员 | D (old full) | D | 0 / 0 / 781 | tall look |
| club-director | merchants | 商家 | C | C | 0 / 0 / 339 | — |
| club-director | more | 更多 | D (old full) | D | 0 / 0 / 871 | tall look |
| club-director | code | 出示团码 | C | C | 0 / 0 / 476 | — |
| club-director | rules | 退出与暂停规则 | D (old full) | D | 0 / 0 / 1879 | tall look |
| club-director | broadcast | 定向广播 | D (old full) | D | 1 / 0 / 781 | tall look |
| club-director | broadcastLayer | 定向广播 | D (old full) | D | 1 / 0 / 796 | tall look |
| club-director | chapter | 章节控制 | C | C | 0 / 0 / 402 | — |
| club-director | teams | 队伍进度 | C | C | 0 / 0 / 509 | — |
| club-director | roles | 角色分配 | C | C | 0 / 0 / 586 | — |
| club-director | incident | 现场事件 | C | C | 0 / 0 / 480 | — |
| club-checkin | refund | 取消「林夏」的报名？ | C | C | 0 / 0 / 322 | — |
| club-settlement | topic | 外滩建筑线索 · 主题结算 | C | C | 0 / 0 / 485 | — |
| club-settlement | session | 本场结算明细 | C | C | 0 / 0 / 449 | — |
| club-settlement | ledger | 核销 #20831 | C | C | 0 / 0 / 377 | — |
| club-settlement | settleRef | 标记已线下结清？ | D (old full) | C | 1 / 0 / 276 | → C (one short input) |
| club-settlement | stage | 资金阶段 | C | C | 0 / 0 / 305 | — |
| club-payout | unbind | 解除个人收款？ | C | C | 0 / 0 / 306 | — |
| club-event-ops | topic | 主题 | C | C | 0 / 0 / 272 | — |
| club-event-ops | lead | 默认负责人 | C | C | 0 / 0 / 256 | — |
| club-event-ops | date | 选择日期 | C | C | 0 / 0 / 412 | — |
| club-event-ops | time | 集合时刻 | C | C | 0 / 0 / 412 | — |
| club-event-ops | cancel | 取消本场活动 | D (old full) | D | 1 / 0 / 781 | tall look |
| club-governance | member | 选择成员 | C | C | 0 / 0 / 434 | — |
| club-governance | transfer | 转让主理人给… | C | C | 0 / 0 / 434 | — |
| club-governance | dur | 选择期限 | C | C | 0 / 0 / 256 | — |
| club-governance | ban | 确认封禁 | D (old full) | D | 1 / 0 / 781 | tall look |
| club-governance | unban | 解除  的封禁 | D (old full) | D | 1 / 0 / 781 | tall look |
| club-governance | transferReason | 转让主理人给 | D (old full) | D | 1 / 0 / 781 | tall look |
| club-governance | report | 举报这位成员 | D (old full) | D | 1 / 0 / 781 | tall look |
| club-governance | appeal | 提交封禁申诉 | D (old full) | D | 1 / 0 / 781 | tall look |
| club-topic-detail | more | 更多 | D (old full) | D | 0 / 0 / 1287 | tall look |
| club-topic-detail | merchants | 商家 | C | C | 0 / 0 / 259 | — |
| club-topic-detail | customers | 报名参与者 | D (old full) | D | 0 / 0 / 883 | tall look |
| club-topic-detail | broadcast | 定向广播 | D (old full) | D | 1 / 0 / 781 | tall look |
| club-topic-detail | rules | 退出与暂停规则 | D (old full) | D | 0 / 0 / 1513 | tall look |
| club-topic-detail | endSession | 结束这场活动？ | C | C | 0 / 0 / 348 | — |
| club-topic-detail | endTopic | 结束「外滩夜行 · 霓虹拾光」？ | C | C | 0 / 0 / 363 | — |
| club-topic-detail | scan | 扫码核销 | C | C | 0 / 0 / 524 | — |
| club-topic-detail | opsTime | 修改集合时间 | C | C | 0 / 0 / 412 | — |
| club-topic-detail | unlock | 手动放行章节 | D (old full) | D | 1 / 0 / 781 | tall look |
| club-topic-detail | teams | 队伍进度 | C | C | 0 / 0 / 450 | — |
| club-topic-detail | roles | 角色分配 | D (old full) | D | 0 / 0 / 781 | tall look |
| club-topic-detail | incidents | 现场事件 | C | C | 0 / 0 / 532 | — |
| club-topic-story | answer | 答案 | D (old full) | D | 0 / 0 / 781 | tall look |
| team-create | activity | 为哪一场组队 | C | C | 0 / 0 / 228 | — |
| team-create | size | 叫上队友 | C | C | 0 / 0 / 371 | — |
| team-detail | qr | 队伍二维码 | C | C | 0 / 0 / 412 | — |
| team-detail | quit | 退出并移交队长？ | C | C | 0 / 0 / 423 | — |
| team-detail | disband | 解散这支队伍？ | C | C | 0 / 0 / 440 | — |
| team-detail | kick | 把「这名队员」移出队伍？ | C | C | 0 / 0 / 379 | — |
| team-detail | reject | 拒绝「这位玩家」的申请？ | C | C | 0 / 0 / 334 | — |
| team-detail | report | 举报队伍 | C | C | 0 / 0 / 358 | — |
| city-fog | more | 更多 | C | C | 0 / 4 / 531 | — |
| city-fog | runners | 附近正在走的人 | C | C | 0 / 0 / 300 | — |
| free-explore | date | 选择日期和时间 | C | C | 0 / 0 / 316 | — |
| free-explore | swap | 更换商家 | C | C | 0 / 0 / 268 | — |
| free-explore | review | 商家评价 | D (old full) | D | 2 / 0 / 781 | tall look |
| free-explore | refund | 查看可退金额 | C | C | 0 / 0 / 287 | — |
| play-arrive | opAppeal | 申诉这次到达 | D (old full) | D | 1 / 0 / 781 | tall look |
| play-arrive | opWhy | 为什么还不能到达 | C | C | 0 / 0 / 392 | — |
| play-proof | opAppealPhoto | 申诉这次判定 | D (old full) | D | 1 / 0 / 781 | tall look |
| play-lead | tlBroadcast | 广播给全队 | D (old full) | D | 1 / 0 / 781 | tall look |
| play-lead | tlRelease | 放出站点 | C | C | 0 / 5 / 473 | — |
| orienteering | rules | 规则 | C | C | 0 / 0 / 422 | — |
| orienteering | board | 本场榜单 | C | C | 0 / 0 / 276 | — |
| play-merchant | game |  | C | C | 0 / 0 / 451 | — |
| play-merchant | task | 到店任务 | C | C | 0 / 0 / 322 | — |
| play-merchant | more | 更多 | C | C | 0 / 1 / 314 | — |
| play-merchant | code | 核销码 | C | C | 0 / 0 / 483 | — |
| play-merchant | rate | 评价这家店 | D (old full) | D | 1 / 0 / 781 | tall look |
| play-session | tools | 一猫三主 | D (old full) | D | 0 / 22 / 1915 | tall look |
| play-session | bag | 背包 | D (old full) | D | 0 / 0 / 781 | tall look |
| play-session | stop | 第 undefined 站 · 就在前方 | C | C | 0 / 0 / 230 | — |
| play-session | qr | 入场码 | D (old full) | D | 0 / 0 / 781 | tall look |
| play-session | guide | 出发前 | D (old full) | C | 1 / 0 / 405 | → C (one short input) |
| play-session | chapters | 跳到哪一章？ | C | C | 0 / 0 / 346 | — |
| play-session | cast | 人物表 | C | C | 0 / 0 / 392 | — |
| play-session | hints | 提示 | C | C | 0 / 0 / 177 | — |
| play-session | clues | 本局线索 | C | C | 0 / 0 / 278 | — |
| play-session | peers | 同路的人 | C | C | 0 / 0 / 268 | — |
| play-session | record | 我的游玩记录 | C | C | 0 / 0 / 343 | — |
| play-session | music | 背景音乐 | C | C | 0 / 2 / 394 | — |
| play-session | evidence | 证据卡 | C | C | 0 / 0 / 524 | — |
| play-session | lightbox |  | D (old full) | D | 0 / 0 / 781 | tall look |
| play-session | share | 分享 | D (old full) | D | 0 / 0 / 781 | tall look |
| play-session | mappop |  | D (old full) | D | 0 / 0 / 781 | tall look |
| play-session | board | 同行者榜 | C | C | 0 / 0 / 211 | — |
| play-session | cluebook | 线索册 | C | C | 0 / 0 / 249 | — |
| play-session | consent | 同场路线 | C | C | 0 / 0 / 264 | — |
| play-kit | all | 玩法 · 25 种 | D (old full) | D | 0 / 0 / 781 | tall look |
| xmas-hunt | card | 我的圣诞卡 | C | C | 0 / 0 / 468 | — |
| play-hub | orientPick | 选择定向玩法 | C | C | 0 / 3 / 420 | — |
| play-hub | pfRules | 城市定向 · 规则 | C | C | 0 / 0 / 393 | — |
| fe-play | feTools | 游玩工具 | C | C | 0 / 5 / 468 | — |
| fe-play | feRules | 自由探索 · 怎么玩 | C | C | 0 / 0 / 388 | — |
| fe-play | feStation | 店猫观察 | D (old full) | D | 0 / 0 / 781 | tall look |
| fe-play | feCode | 出示给店员扫 | C | C | 0 / 0 / 502 | — |
| merchant-intro | mi-industry | 行业类型 | C | C | 0 / 0 / 408 | — |
| merchant-intro | mi-hours | 设置经营时间 | D (old full) | D | 2 / 0 / 781 | tall look |
| merchant-intro | mi-place | 选择店铺位置 | C (pick) | D | 1 / 3 / 781 | → D |
| merchant-intro | mi-claim | 认领已有门店 | C (pick) | D | 1 / 2 / 781 | → D |
| search-map | list | 全部 4 个结果 | D (old full) | D | 0 / 0 / 781 | tall look |
| search-map | sel | 外滩夜行 | D (old full) | D | 0 / 0 / 781 | tall look |
| square | report | 选择举报原因 | D (old full) | D | 0 / 7 / 781 | tall look |
| square | reply | 回复评论 | D (old full) | D | 1 / 0 / 781 | tall look |
| square | viewer |  | D (old full) | D | 0 / 0 / 781 | tall look |
| square | edit | 编辑帖文 | D (old full) | D | 1 / 0 / 781 | tall look |
| scan-entry | se-code | 输入城瘾码 | D (old full) | C | 1 / 0 / 273 | → C (one short input) |
| impact-month | impact-card | 本月足迹卡 | D (old full) | D | 0 / 0 / 781 | tall look |
| profile-edit | intro | 个人介绍 | D (old full) | D | 1 / 0 / 781 | tall look |
| profile-edit | name | 昵称 | D (old full) | C | 1 / 0 / 261 | → C (one short input) |
| profile-edit | pics | 探索作品 | C | C | 0 / 0 / 317 | — |
| profile-edit | wechat | 联系二维码 | C | C | 0 / 0 / 317 | — |
| profile-edit | prefs | 路线偏好 | C | C | 0 / 0 / 341 | — |
| character | charHelp | 角色卡是什么 | C | C | 0 / 0 / 231 | — |
| character | attr | 体力 | C | C | 0 / 0 / 326 | — |
| orient-score | review | 计分申诉 | D (old full) | D | 1 / 0 / 781 | tall look |
| badges | badge | 开始在场 | D (old full) | D | 0 / 2 / 781 | tall look |
| video-bounty | vbRules | 视频悬赏规则 | C | C | 0 / 0 / 273 | — |
| video-bounty | vbAppeal | 申诉 | D (old full) | D | 1 / 0 / 781 | tall look |
| settings | howto | 城瘾玩法 | C | C | 0 / 4 / 542 | — |
| settings | ai | AI 对话记录 | D (old full) | D | 0 / 3 / 781 | tall look |
| settings | governance | 帖文处置与申诉 | D (old full) | D | 0 / 5 / 781 | tall look |
| settings | privacy | 隐私与定位 | D (old full) | D | 0 / 0 / 781 | tall look |
| privacy | mediaPreview | 本人预览 | C | C | 0 / 0 / 425 | — |
| report-detail | appealForm | 提交申诉 | D (old full) | D | 1 / 0 / 781 | tall look |
| report-detail | appealConfirm | 确认提交申诉 | C | C | 0 / 0 / 246 | — |
| report-detail | appealBusy | 提交申诉 | C | C | 0 / 0 / 287 | — |
| report-detail | appealOk | 申诉已受理 | C | C | 0 / 0 / 351 | — |
| report-detail | appealFail | 申诉没有提交成功 | C | C | 0 / 0 / 210 | — |
| report-detail | appealUnknown | 还没确认申诉是否提交 | C | C | 0 / 0 / 231 | — |
| complaint | topic | 选择投诉活动 | C | C | 0 / 0 / 263 | — |
| complaint | type | 选择投诉类型 | C | C | 0 / 0 / 389 | — |
| appeal | rep | 账号信誉 | C | C | 0 / 2 / 395 | — |
| journey-report | rank | 榜单 | D (old full) | D | 0 / 8 / 802 | tall look |
| journey-report | memory | 本局回忆 | D (old full) | D | 0 / 0 / 781 | tall look |
| journey-report | nodephoto |  | C | C | 0 / 0 / 360 | — |
| journey-seats | invite | 邀请同行 | C | C | 0 / 0 / 454 | — |
| journey-seats | transfer | 转赠第 4 席 | D (old full) | D | 2 / 0 / 781 | tall look |
| journey-seats | editme | 以谁的身份游玩 | D (old full) | C | 1 / 0 / 252 | → C (one short input) |
| journey-xmas-city | book | 上海 · 圣诞树图鉴 | D (old full) | D | 0 / 0 / 781 | tall look |
| p3-badge-wall | badge | 开始在场 | D (old full) | D | 0 / 0 / 781 | tall look |
| p3-object-cards | cats | 分类 | C | C | 0 / 0 / 384 | — |
| p3-object-cards | obj | 外滩夜行票根 | D (old full) | D | 0 / 0 / 781 | tall look |
| p3-object-cards | rename | 改名 | D (old full) | C | 1 / 0 / 277 | → C (one short input) |
| roam-start | safety | 安全提示 | C | C | 0 / 0 / 265 | — |
| roam-session | poi |  | — | — | — | not measured (page freezes headless, pre-existing) |
| roam-session | layers |  | — | — | — | not measured (page freezes headless, pre-existing) |
| roam-session | sharecard |  | — | — | — | not measured (page freezes headless, pre-existing) |
| roam-session | ro-runner |  | — | — | — | not measured (page freezes headless, pre-existing) |
| roam-session | ro-nearby |  | — | — | — | not measured (page freezes headless, pre-existing) |
| roam-session | ro-list |  | — | — | — | not measured (page freezes headless, pre-existing) |
| roam-map | layers | 地图图层 | C | C | 0 / 0 / 402 | — |
| roam-map | ro-list | 地图内容 | D (old full) | D | 0 / 0 / 781 | tall look |
| roam-map | poi | 河畔咖啡 | C | C | 0 / 0 / 300 | — |
| roam-record | sharecard | 分享足迹卡 | D (old full) | D | 0 / 0 / 781 | tall look |
| poi-detail | photo |  | C | C | 0 / 0 / 382 | — |
| poi-detail | featured | 手冲 · 苏州河拼配 | C | C | 0 / 0 / 450 | — |
| poi-detail | challenge | 河边的那杯咖啡 | D (old full) | D | 0 / 0 / 781 | tall look |
| poi-detail | review | 评价据点 | D (old full) | D | 1 / 0 / 781 | tall look |
| roam-nearby | apply | 申请加入这支队伍 | D (old full) | D | 1 / 0 / 781 | tall look |
| roam-nearby | range | 范围 | C | C | 0 / 5 / 536 | — |
| roam-nearby | style | 地图样式 | C | C | 0 / 4 / 474 | — |
| tools-export | share | 分享完整文件 | C | C | 0 / 0 / 310 | — |
| activity-detail | review | 评价场次 | D (old full) | D | 1 / 0 / 781 | tall look |
| checkout | participants | 选择参与人信息 | C | C | 0 / 0 / 514 | — |
| checkout | tickets | 选择票种 | C | C | 0 / 0 / 451 | — |
| checkout | coupons | 选择优惠券 | D (old full) | D | 0 / 0 / 840 | tall look |
| checkout | pay | 确认付款 | C | C | 0 / 0 / 432 | — |
| checkout | result | 确认支付结果 | C | C | 0 / 0 / 254 | — |
| participant-pick | pkform | 新增参与人 | D (old full) | D | 2 / 0 / 781 | tall look |
| market-pass | giftDone | 礼品已买好 | C | C | 0 / 0 / 460 | — |
| official-organizer | privacy | 隐私保护 | C | C | 0 / 0 / 324 | — |
| participation-list | detail | 参与详情 | C | C | 0 / 0 / 536 | — |
| participation-detail | pd-code | 出示核销码 | C | C | 0 / 0 / 494 | — |
| participation-detail | pd-scan | 扫场地码签到 | C | C | 0 / 0 / 434 | — |
| participation-detail | pd-edit | 修改报名信息 | C | C | 0 / 3 / 438 | — |
| participation-detail | cs | 联系客服 | C | C | 0 / 2 / 293 | — |
| invoice-apply | pick | 选择发票抬头 | C | C | 0 / 0 / 357 | — |
| order-list | cs | 联系客服 | C | C | 0 / 3 / 330 | — |
| withdraw-apply | card | 选择到账银行卡 | C | C | 0 / 0 / 348 | — |
| withdraw-apply | stages | 资金阶段说明 | C | C | 0 / 0 / 319 | — |
| withdraw-apply | cs | 联系客服 | C | C | 0 / 3 / 330 | — |
| withdraw-apply | wd-cs | 联系平台客服提现 | C | C | 0 / 0 / 321 | — |
| published-coupons | detail | 优惠券详情 | C | C | 0 / 0 / 498 | — |
| game-import | cat | 选择分类 | C | C | 0 / 0 / 379 | — |
| game-import | up | 上传方式 | C | C | 0 / 0 / 312 | — |
| my-projects | audit | 审核记录 | C | C | 0 / 0 / 376 | — |
| my-projects | appeal | 申诉 | D (old full) | D | 1 / 0 / 781 | tall look |
| project-detail | audit | 审核记录 | C | C | 0 / 0 / 376 | — |
| project-detail | appeal | 申诉 | D (old full) | D | 1 / 0 / 781 | tall look |
| project-detail | clubs | 合作俱乐部 | D (old full) | D | 0 / 4 / 781 | tall look |
| project-detail | merchants | 招商 | D (old full) | D | 0 / 6 / 781 | tall look |
| project-detail | customers | 客户 | C | C | 0 / 3 / 434 | — |
| project-detail | broadcast | 定向广播 | D (old full) | D | 1 / 0 / 781 | tall look |
| project-detail | qr | 主题二维码 | C | C | 0 / 0 / 416 | — |
| earnings | withdraw | 提现 | D (old full) | C | 1 / 0 / 407 | → C (one short input) |
| earnings | receiver | 个人收款 | C | C | 0 / 2 / 330 | — |
| template-editor | choice |  | C | C | 0 / 0 / 67 | — |
| template-editor | game | 选择玩法 | D (old full) | D | 0 / 0 / 978 | tall look |
| template-editor | tools | 互动工具 | C | C | 0 / 0 / 292 | — |
| template-editor | cats | 选择玩法类别 | D (old full) | D | 0 / 0 / 781 | tall look |
| template-editor | collab | 选择合作者 | D (old full) | D | 1 / 0 / 781 | tall look |
| template-editor | mod | 玩法 | D (old full) | D | 0 / 0 / 781 | tall look |
| template-editor | addmod | 添加模块 | C | C | 0 / 0 / 251 | — |
| template-editor | preview | 玩家视角预览 | D (old full) | D | 0 / 0 / 786 | tall look |
| publish-activity | choice |  | C | C | 0 / 0 / 67 | — |
| publish-activity | accats | 选择活动类型 | C | C | 0 / 0 / 279 | — |
| publish-activity | actpl | 我的模板 | D (old full) | D | 1 / 0 / 781 | tall look |
| publish-activity | collab | 选择合作者 | D (old full) | D | 1 / 0 / 781 | tall look |
| publish-activity | time | 设置活动时间 | C | C | 0 / 0 / 483 | — |
| publish-topic | detail | 主题详情 | D (old full) | D | 3 / 0 / 1667 | tall look |
| publish-topic | covers | 选择竖版封面 | D (old full) | D | 0 / 0 / 781 | tall look |
| publish-topic | mode | 主题模式 | C | C | 0 / 0 / 414 | — |
| publish-topic | cast | 角色 | C | C | 0 / 0 / 400 | — |
| publish-topic | role | 角色 | C | C | 0 / 0 / 100 | — |
| publish-topic | look | 画面风格 | D (old full) | D | 0 / 0 / 781 | tall look |
| publish-topic | chapter | 章节 | C | C | 0 / 0 / 100 | — |
| publish-topic | node | 节点 | C | C | 0 / 0 / 100 | — |
| publish-topic | games | 玩法模板 | D (old full) | D | 1 / 0 / 873 | tall look |
| publish-topic | loc | 选择地点 | D (old full) | D | 1 / 0 / 938 | tall look |
| publish-topic | ticket | 票种 | C | C | 0 / 0 / 100 | — |
| publish-topic | date | 选择日期 | C | C | 0 / 0 / 124 | — |
| publish-topic | preview | 未命名主题 | D (old full) | D | 0 / 0 / 781 | tall look |
| publish-topic | story |  | D (old full) | D | 0 / 0 / 781 | tall look |
| publish-topic | imgpick | 选择图片 | D (old full) | D | 0 / 0 / 781 | tall look |
| publish-topic | read | 剧情 | C | C | 0 / 0 / 100 | — |
| publish-topic | tto-cover | 选择封面 | D (old full) | D | 0 / 0 / 781 | tall look |
| publish-topic | tto-date | 开始时间 | D (old full) | D | 0 / 0 / 781 | tall look |
| project-edit | detail | 主题详情 | D (old full) | D | 3 / 0 / 1667 | tall look |
| project-edit | covers | 选择竖版封面 | D (old full) | D | 0 / 0 / 781 | tall look |
| project-edit | mode | 主题模式 | C | C | 0 / 0 / 414 | — |
| project-edit | cast | 角色 | C | C | 0 / 0 / 400 | — |
| project-edit | role | 角色 | C | C | 0 / 0 / 100 | — |
| project-edit | look | 画面风格 | D (old full) | D | 0 / 0 / 781 | tall look |
| project-edit | chapter | 章节 | C | C | 0 / 0 / 100 | — |
| project-edit | node | 节点 | C | C | 0 / 0 / 124 | — |
| project-edit | games | 玩法模板 | D (old full) | D | 1 / 0 / 873 | tall look |
| project-edit | loc | 选择地点 | D (old full) | D | 1 / 0 / 938 | tall look |
| project-edit | ticket | 票种 | C | C | 0 / 0 / 100 | — |
| project-edit | date | 选择日期 | C | C | 0 / 0 / 100 | — |
| project-edit | preview | 城市线索路线 | D (old full) | D | 0 / 0 / 781 | tall look |
| project-edit | story | 第一章 · 门牌上的年份 | D (old full) | D | 4 / 0 / 1237 | tall look |
| project-edit | imgpick | 选择图片 | D (old full) | D | 0 / 0 / 781 | tall look |
| project-edit | read | 剧情 | C | C | 0 / 0 / 354 | — |
| template-detail | preview | 节点交互预览 | C | C | 0 / 0 / 472 | — |
| template-detail | report | 选择举报原因 | C | C | 0 / 0 / 550 | — |
| template-detail | viewer |  | C | C | 0 / 0 / 147 | — |
| template-detail | reviews | 评价 · 4.6 | C | C | 0 / 0 / 447 | — |
| topic-template-detail | viewer |  | C | C | 0 / 0 / 147 | — |
| template-shelf | alltags | 全部分类 | D (old full) | D | 0 / 0 / 781 | tall look |
| topic-detail | buy | 标准单人票 | D (old full) | D | 0 / 0 / 781 | tall look |
| topic-detail | session | 选择场次 | D (old full) | D | 0 / 0 / 781 | tall look |
| topic-detail | checkout | 确认订单 | D (old full) | D | 2 / 0 / 781 | tall look |
| topic-detail | vote | 评价路线 | D (old full) | D | 1 / 0 / 781 | tall look |
| topic-detail | prep | 开局前准备 | C | C | 0 / 0 / 362 | — |
| topic-detail | photo | 评价图片 | C | C | 0 / 0 / 377 | — |
| topic-detail | login-hint | 登录后解锁 | C | C | 0 / 0 / 186 | — |
| topic-detail | tto-history | 游玩记录 | C | C | 0 / 0 / 337 | — |
| topic-detail | tto-textsize | 文字大小 | C | C | 0 / 0 / 221 | — |
| topic-pricing-partner | profile | 外滩夜行俱乐部 | C | C | 0 / 0 / 397 | — |
| topic-merchant-info | pick | 申请承接章节 | D (old full) | D | 0 / 0 / 781 | tall look |
| topic-merchant-info | rules | 玩法规则 | C | C | 0 / 0 / 365 | — |
| topic-merchant-info | qr | 本站打卡码 | C | C | 0 / 0 / 394 | — |
| topic-merchant-info | progress | 承接进度 | C | C | 0 / 0 / 300 | — |
| topic-merchant-info | chapter | 第二章 · 消失的钟楼 | C | C | 0 / 0 / 405 | — |
| topic-merchant-apply | poi | 选择承接地点 | C | C | 0 / 3 / 314 | — |
| topic-merchant-apply | cal | 选择可配合日期 | C | C | 0 / 0 / 442 | — |
| topic-merchant-apply | time | 可配合时间 | C | C | 0 / 4 / 383 | — |
| widgets-gallery | wg-edit | 城市进度 | C (centred card) | C (centred card) | 0 / 0 / 346 | — |
