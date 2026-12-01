# G8-journey sub-lane J: journey landing / seats / settle / report / promo, team detail / join

MP truth: `chengyinhub-xcx` `feature/wave2-integrated-1130` (route paths below are relative to it). App files: worktree branch
`parity/g8-journey`. Copy for new rows lives in `Resources/ParityG8JourneyJ.xcstrings`
(`tools/add_parity_g8_journey_j_localizations.py`, `G8JJ`). Tests: `Tests/AppUnitTests/G8JourneyJTests.swift`
(+ the updated `PostGameProjectionTests.testRatingOwnerPrefersTopic`). Earlier lanes' work (G1 `docs/parity-g1/team-journey.md`,
G5 `docs/parity-g5/journey.md`) was re-checked, not redone; a copy-coverage script over the team pages found every MP literal
in the app catalogs except the rows marked below.

Theme note: every page in this lane is a fixed dark (`theme-dark`) player page in the MP, not a route-look page
(STARDUST/PAPER/SURVIVAL/CYBER do not apply). The app draws them in the player domain chrome (`cyDomainScreen(.player)`)
with DesignSystem tokens; that is the approved native rendering and is not re-styled here.

## Journey landing (subpackageJourney/pages/landing/index)

App: `App/JourneyLandingViews.swift` (`JourneyLandingView`, `JourneyDuoView`, `JourneyModeTilesView`),
`App/PlayerJourneyReadBindings.swift` (`PlayerJourneyLandingModel`, `PlayerJourneyProjection.landing`), `Core/JourneyLoopSource.swift`.

| MP | App | verdict |
|---|---|---|
| Loading `cy-empty kind=loading` 加载中 (index.wxml:4, js:86) | skeleton `CYLoadingStateView` (JourneyLandingViews.swift:341) | NATIVE-EQUIVALENT (skeleton instead of a spinner page; ADA bar 5) |
| Bad link (no `k`/`t`): 链接已失效 + 返回 (js:30) | `CYEmptyState` mp.common.linkExpired + action.back (:345-346) | SAME |
| Read refused (any non-200): 链接暂未读取 + 重试 (js:57) | was: a 404 showed 链接已失效 (no retry); now every refused read is `.failed` → `CYErrorState` mp.landing.error 链接暂未读取 + retry (:348; PlayerJourneyReadBindings `landing`) | FIX → fixed in 3de7ec477 |
| Invalid referral / gift state sentences 邀请链接无效 / 邀请链接已过期 / 邀请已撤销 / 这个主题暂不可见 / 邀请人已不可见 / 礼物链接无效 / 礼物链接已过期 / 礼物已被领取 / 礼物已过期 / 礼物已撤回 / 礼物商品暂不可用 (journey-view.js:314-328) | `landingStateText` (PlayerJourneyReadBindings) → `CYStateLayout` (:349-351) | SAME |
| 礼物已被领取 uses the calm `success` art (js:107) | `.invalid(success: true)` → `.notices` layout (:350) | SAME |
| Page title = headline 朋友邀请你一起玩 / 朋友送你一局 / 朋友邀请你同行 / 已领取同行席位 / 礼物已领取 (cy-page-title centred, wxml:3) | `content.headline.text` pageTitle centred (:364) | SAME |
| Duo: inviter avatar / initial / club icon ↔ three travelling dots ↔ “+” or seat number; rings 2.4 s, dots 1.8 s; reduced motion static (wxml:7-24, js:66-84, wxss) | `JourneyDuoView` (:437-498): TimelineView rings + dots, Reduce Motion still; seat number springs in | NATIVE-EQUIVALENT (TimelineView animation of the same beats) |
| Inviter name under the duo (wxml:25) | `Text(verbatim: name)` label/secondary (:368) | SAME |
| Inviter record without nickname → name 朋友 (journey-view.js:337) | was: no inviter drawn at all; now `JourneyPerson(name: nickname ?? 朋友)` (PlayerJourneyReadBindings `landing`) | FIX → fixed in 3de7ec477 |
| Title pill `jn-pill jl-pill` (wxml:26) | headline text in a `Capsule` fill (:369-376) | SAME |
| 怎么玩 header + mode tiles 一起玩 / 各自比 / 各自玩, sub 全队一个分数 / 结束后排名 or the unavailable reason 本主题未开启组队 / 本局规则读取不到 / 暂不可选 / 当前版本暂不支持本主题玩法，请更新后再试 (wxml:28-41, join-view.js) | `JourneyModeTilesView` (:78-172), tiles from `PlayerJourneyProjection.tiles` | SAME |
| Tiles are a radio group when >1, single full-width when 1; tap only switches the rules, light haptic (wxml:31-33, js:134-141) | Button + `.isSelected`, matchedGeometry dot, `cyHaptic(.impactLight)`; one tile is not a button (:130-146) | NATIVE-EQUIVALENT (one tile keeps the card shape instead of the MP row shape; same content) |
| Rules rows 提示 / 进度 / 计分 / 队伍 with on-dot and value 各自 / 全队共享 / 全场共享 / n/m (wxml:42-48) | `GroupBox` + `LabeledContent` with check / circle glyph and VoiceOver on/off value (:100-123) | NATIVE-EQUIVALENT (system GroupBox rows; on/off also spoken) |
| Facts group 邀请 · X 前有效 / 报名 · 已关闭 / 领取 · X 前领取 (wxml:51-55, js:98-111) | `GroupBox` + `LabeledContent` (:380-389) | SAME |
| Seat claimed: facts 席位 · 第 N 席 (js:192) | was: no fact; now `seatClaimedFacts` → 席位 第 N 席 (g8jj.landing.seatNo) | FIX → fixed in 3de7ec477 |
| Primary 去看看 / 领取 / 领取席位 / 查询领取结果 / 自己购买 / 进入本局, busy spinner, success check (wxml:58, morph) | `.borderedProminent` with ProgressView / checkmark, success + warning haptics (:403-419) | NATIVE-EQUIVALENT (system button states) |
| Seat link with a saved, unanswered claim → primary 查询领取结果 on open (js:116-119) | was: always 领取席位; now `JourneyLoopSource.hasPendingSeatClaim` picks `.checkClaimResult` | FIX → fixed in 3de7ec477 |
| Unconfirmed claim → 查询领取结果 + inline 结果还没确认，请稍后查询 (js:175, :204) | was: no message; now mp.seats.unconfirmed under the button | FIX → fixed in 3de7ec477 |
| Refused claim → `res.msg` or 领取失败, seat may offer 自己购买 (js:178-183, :207) | `applyClaim(.refused)` (G1 d4098ad42) | SAME |
| Seat claimed → 进入本局 only when the link has aid / tid (js:193) | was: always 进入本局; now nil without aid/tid | FIX → fixed in 3de7ec477 |
| Gift claimed → headline 礼物已领取, 去看看 only with a target id (js:210-211) | `.giftClaimed(canView:)` | SAME |
| Signed-out claim → requireLogin 登录后领取礼物 / 登录后领取席位, then the claim runs (js:150-155) | sign-in sheet with the reason (G1), and now the claim runs after the sheet closes with a session (`claimAfterSignIn`) | FIX → fixed in 3de7ec477 |
| Gift claims gated in the app | `MPGatedNote` mp.gate.claim App 内暂未开放领取。 when `journeyGiftClaimsEnabled` is off (:400-401) | FIX-BLOCKED (capability gate; owner/commerce decision, brief forbids flipping gates) |
| Inline error `cy-inline-error` under the primary (wxml:59) | `MPInlineError` (:421) | SAME |
| 先逛逛 text link → switchTab home (wxml:60, js:93) | `Button("mp.landing.browse")` → dismiss + root tab home (:422-425, host) | SAME |
| Account switch on show re-reads (js:42-45) | host re-loads when the sign-in sheet closes (`JourneyLandingHost`) | SAME |

## Opening lobby / seats (subpackageJourney/pages/seats/index)

App: `App/JourneyLandingViews.swift` (`JourneySeatsView`, `JourneyInviteSheet`), `App/JourneySeatTransferSheet.swift`,
`App/PlayerJourneyReadBindings.swift` (`PlayerJourneySeatsModel`, `PlayerJourneyProjection.seats`).

| MP | App | verdict |
|---|---|---|
| Title 开局大厅 (wxml:4) | `.navigationTitle(mp.seats.title)` inline (:672) | NATIVE-EQUIVALENT (navigation title, JSEAT-8) |
| No registrationId → 链接已失效 + 返回 (js:29) | `.missing` `CYEmptyState` (:653-655) | SAME |
| Loading 加载中 | skeleton (:650-652) | NATIVE-EQUIVALENT |
| Read failure 席位暂未加载 + 重新加载 (js:65) | `CYErrorState` mp.seats.error + mp.common.reload (:663-665) | SAME |
| 403 → `res.msg` or 席位管理仅购票人可看, no CTA (js:63-65) | `.denied(message)` / mp.seats.denied (:660-662) | SAME |
| (MP sendRequest logs in silently) | signed out → 登录后管理席位 + 登录 (:656-659) | NATIVE-EQUIVALENT (explicit sign-in state instead of the silent login) |
| Topic head: cover then name (wxml:8-11) | `CYCachedAsyncImage` cover strip + headline name (:692-705) | SAME |
| 以 X 身份游玩 · 编辑 row → profile, a11y 以 X 身份游玩，编辑 (wxml:12-17) | GroupBox button row with chevron, G1 a11y label (:706-724) | SAME |
| 一起玩的人 N/M + 邀请 link (when canInvite or invited) (wxml:20-25) | `party()` header, count, 邀请 button (disabled without canInvite) (:820-836) | SAME |
| Party extra tag 等队友加入 (not in MP) | `CYStatusTag("mp.seats.waiting")` when open seats (:828-830) | FIX-BLOCKED (owner: Figma 204:15032 hand-off addition on an approved screen; MP has no such tag) |
| Seat circles: buyer avatar + 房主 badge, taken number, invited dashed number, open “+”, labels 我 / 已核销 / 已占用 / 可邀请 / 已过期 / 等待领取 / 已领取; open seat tappable when canInvite; a11y 第N席 label (wxml:26-38, lobby-view.js) | `seatCircle` (:863-897), tappable Button only for open seats, a11y mp.seats.seatLabel + label (:840-855) | SAME |
| 怎么玩 tiles (≥2 seats, no radio) (wxml:42-51) | `JourneyModeTilesView(selectable: false, showsRules: false)` (:729-731) | SAME |
| (no route facts card in MP) | `JourneyLobbyHowToCard` (:728) — never drawn today because the seats read has no stop/minute facts | NATIVE-EQUIVALENT (hidden; renders nothing without server facts) |
| 去起点 primary (wxml:53-55) | bottom `.borderedProminent` 去起点 + a system confirmation dialog (:790-806) | NATIVE-EQUIVALENT (N-JOURNEY-2 r10 approved native confirm in place of the hold gesture) |
| Inline error above the invited list; kept across re-reads; cleared when a new invite / cancel starts (wxml:59, js:141, :166) | was: every re-read cleared it and a new invite did not; now `render(actionError: phase.content?.actionError)` + `clearActionError()` | FIX → fixed in 360ca415d |
| Invited / taken rows: seat no, `who` or label, expiry `X 前有效`, 撤回 (a11y 撤回第N席邀请) (wxml:60-66) | GroupBox rows; 撤回 in a ⋯ menu (:734-765) | NATIVE-EQUIVALENT (row menu, MC-20 decision) |
| 撤回 confirm: 撤销第 N 席的邀请？ + 2 consequences + 撤销邀请 (danger-actions.js:619-629) | `PlayAreaSeatCancelModal` (:676; PlayAreaPopupSurfaces.swift:85-101) | FIX-BLOCKED (other lane: App/Play* file prints the title with an ASCII “?” instead of “？”) |
| Cancel refused → `res.msg` or 撤销失败; network failure → no message; re-read always (js:167-171) | was: network → 网络异常，请重试, 5xx → 结果还没确认, no re-read; now `applyCancel` | FIX → fixed in 360ca415d |
| Invite refused → `res.msg` or 邀请失败, then re-read (js:149) | was: no re-read; now `load()` after the message | FIX → fixed in 360ca415d |
| Invite unknown → 结果还没确认，请稍后查询 (js:145) | mp.seats.unconfirmed (`applyWrite`) | SAME |
| 可转赠 rows + 转赠给同伴 (a11y 第N席转赠给同伴) → sheet 转赠第 N 席, 称呼 / 手机号, 确认转赠, errors 请填写称呼 / 最多 20 个字 / 手机号格式不对 / 结果还没确认，请再点一次 / 转赠失败 (wxml:67-83, js:177-205) | rows (:766-781) + `JourneySeatTransferSheet` | SAME |
| Invite share layer heading 邀请好友 (share-card js:98) | was: none; now header text (:953) | FIX → fixed in 360ca415d |
| Invite card: darkened cover, eyebrow 邀请 · 和我一起走这条路, title (fallback 一起来玩), `X 邀请你 · 还有 N 个席位`, 城瘾 + mini-program code (share-card wxml:13-24, js:41-53) | was: envelope + title + 来自 X + 还有 N 个席位; now eyebrow, title, inviter line (g8jj.invite.inviterSeats / mp.seats.invite.left), 城瘾 mark (:1012-1030) | FIX → fixed in 360ca415d |
| Card cover image / mini-program code (share-card wxml:14, 23) | envelope symbol art; no mini-program code | NATIVE-EQUIVALENT for the code (iOS shares a universal link, not a WeChat code); cover image FIX-BLOCKED (approved r10 seats-save card art; owner decision) |
| 4 background-colour swatches 换第 N 种底色 (share-card wxml:48-51) | none | FIX-BLOCKED (owner: adds a control to the approved invite card) |
| Primary 发给微信好友 (open-type share, one token per seat) / 正在准备下一席 while no unused token (share-card wxml:54-55, seats js:207-279) | 发给好友 system share with completion (G5 8a006800d); now the wait reads 正在准备下一席 (:967) | NATIVE-EQUIVALENT for 发给好友 (system share sheet, not WeChat only); wait copy FIX → fixed in 360ca415d |
| Channel row (保存图片 etc.) (share-card wxml:56-60) | `ShareLink` 保存图片 of the rendered card + the system share sheet (:972-977) | NATIVE-EQUIVALENT (system share sheet carries the channels) |
| Reload on show, `_loadMe` after the first read (js:36-41) | `reloadOnShow` (host `onAppear` / scenePhase) (G5) | SAME |

## Settle / finish (subpackageJourney/pages/settle/index, utils/share-card.js)

App: `App/JourneyReportViews.swift` (`JourneySettleView`, `JourneyShareCard`), `App/JourneySettlePoster.swift`,
`App/PlayerJourneyReadBindings.swift` (`PlayerJourneySettleModel`), `Core/JourneySettleReview.swift`.

| MP | App | verdict |
|---|---|---|
| Nav title 结算, custom back = previous step (wxml:6, js:259-262) | navigationTitle mp.settle.title; system back leaves; an earlier dot steps back, VoiceOver adjustable (:970-1002) | NATIVE-EQUIVALENT (system back kept, consist-1; step-back via dots) |
| Step dots, a11y 第 N 步，共 4 步 (wxml:8-10) | capsule dots + the same line as a caption (:978-1001) | SAME |
| Missing ids → 链接已失效 + 返回 (js:67-69) | `.missing` (:953-955) | SAME |
| 401 → 登录后查看结算 + 登录 → requireLogin(reason 登录后查看结算) (js:122, :240) | `.auth` state (:956); sign-in now carries the reason | FIX → fixed in d749c0eb9 |
| RUN_NOT_FOUND / run mismatch → 这一局不存在或无权查看, no CTA; other → 结算暂未加载 + 重新加载; not finished → 这一局还没结束 (js:123-136) | `.failed(gone:)` / `.notFinished` (:957-967) | SAME |
| Overview hero: finish medal image or trophy, glow, sparkles (wxml:16-22) | medal image or `checkmark.seal.fill`, radial gold glow, bounce + confetti, Reduce Motion still (:1115-1145) | NATIVE-EQUIVALENT (SF Symbol seal for the trophy art, N-JOURNEY-3) |
| Kicker result 已通关 / 辅助完成 / 已结束 (wxml:23) | `result.label` (:1147) | SAME |
| Title topic name or 本局 (wxml:24) | (:1150) | SAME |
| 本关第 N 名 only with a rank basis (wxml:25) | mp.settle.rank when `rankBasisCount` (:1152-1155) | SAME |
| Cells 分数 (scored, counts up), 节点, 辅助完成 (>0), 开局 桌面完成 / 替代站开局 (wxml:26-31) | (:1156-1196), count-up via `cyNumericRoll` | SAME |
| Ticket mini thumbnail 点击放大 / 保存纪念票根, a11y 查看并保存纪念票根海报 (wxml:33-36) | (:1197-1212) | SAME |
| Finish offer card name + price → navigate (wxml:38-43) | `JourneyFinishOfferCardView` (:1214-1223) with a purchase-gated note | SAME (gated note is the existing commerce gate) |
| Rank step: panel with topic name or 本关 + rank board preset settle (全体 / 队内) (wxml:47-55) | GroupBox with headline + `JourneyRankBoardView` (:1007-1021) | NATIVE-EQUIVALENT (system GroupBox for the drawn sheet) |
| Rate: 这一局怎么样？, five stars (a11y N 星), dims 故事氛围 / 互动玩法 / 路线实景 with 1–5 dots (a11y X N 分), tags 故事好 / 地点选得好 / 谜题有意思 / 路太远 / 提示不够 / 太难了, spoiler checkbox 含剧透内容（标记 [剧透] 折叠防误看）, field 喜欢哪一站？ with N / 500 (wxml:58-84) | rate step (:1261-1316) | SAME |
| Rate errors 先选星级 / 写一句再提交 / 这一局暂时不能评价 / 网络异常，星级和文字已保留，请重试 / 评价暂时无法提交 / server text (js:324-346) | `localError` + `.error` (:1312-1313; `sendRating`) | SAME |
| Rating owner: topic first (type 1), else activity (type 2) (wave2 js:327-332) | was: activity first; now topic first (`ratingOwner`) | FIX → fixed in d749c0eb9 |
| `/api/comment/add` also carries `topicId` / `activityId` (rateWithMeta, js:336-341) | `JourneyLoopSource.rate` sends the six fixed form fields only | FIX-BLOCKED (Core wire contract with a fixed field order and production-lease tests; needs the Core owner) |
| Footer overview 5 秒评价与分享 + 看排行榜 / 完成; rank 评价与分享 + 完成; rate 提交 / 正在提交 + 跳过; share 分享 + 完成 (wxml:105-125) | (:1371-1407) | SAME |
| Submit busy copy 正在提交 (no ellipsis) (wxml:118) | `CYResultButton` loading mp.settle.rate.submitting 正在提交… and done 已提交 | FIX-BLOCKED (shared Localizable key; CYResultButton has no table parameter) |
| 谢谢 pop with star + 去分享, mask does not close (wxml:128-135) | medium-detent sheet, interactive dismiss off (:1053-1092) | NATIVE-EQUIVALENT (owner rule 2 sheet) |
| Share: 帖文 / 故事 segmented, card preview = sent image (wxml:89-93) | `Picker` segmented + `JourneyShareCard` (:1321-1331) | SAME |
| 保存纪念海报 / 正在保存…, toasts 海报生成中，请稍候 / 已保存到相册 / 保存失败，请重试, album alert 需要相册权限 … 去设置 / 暂不 (wxml:94-96, js:426-475) | `JourneySettlePosterSaver` (:1332-1341, :1036-1052) | SAME |
| 推荐下一程 + offer name row, a11y 推荐下一程：X (wxml:97-100) | was: missing on the share step; now a row that opens the offer and tracks the click | FIX → fixed in d749c0eb9 |
| Share card (share-card.js `cardLines`/`draw`): badge medal or 已通关 / result, title ≤24, quote ≤44, 节点 · 分 · 第 N 名, 城瘾 | `JourneyShareCard` (:1582-…) (G5 38a46fc7d) | SAME |
| Share title 主题 · 我通关了，一起来玩 / 一起来玩, referral link issued on tap (js:497-512) | `JourneyIssuedShareButton` + `JourneyShareTitle` (:1399-1404) | SAME |
| Timeline share 城瘾探索纪念 (js:479-495) | none | NATIVE-EQUIVALENT (iOS has no timeline share; noted by G5) |

## Battle report (subpackageJourney/pages/report/index) and rank board (components/rank-board)

App: `App/JourneyReportViews.swift` (`JourneyReportView`, `JourneyMemoryTimeline`, `JourneyRankBoardView`), `App/JourneyFeedbackSheet.swift`,
`App/PlayerJourneyReadBindings.swift` (`PlayerJourneyReportModel`, `rank`, `teams`, `teamMembers`).

| MP | App | verdict |
|---|---|---|
| Title 本局战报 / 主题记录 (legacy) (wxml:3) | navigationTitle (:480-483) | SAME |
| Loading 加载中 (wxml:5) | skeleton (:489) | NATIVE-EQUIVALENT |
| States 链接已失效 + 返回 / 登录后查看战报 + 登录 / 这一局不存在或无权查看 / 403 msg or 暂时不能查看 / 战报暂未加载 + 重新加载 (js:38, 59-67) | (:491-504) | SAME |
| Auth CTA → requireLogin(reason 登录后查看战报) (js:72) | sign-in now carries the reason | FIX → fixed in d749c0eb9 |
| Head: eyebrow `date · topic`, result pill (win style) (wxml:13-16) | eyebrow + result Label with trophy / flag (:559-566) | SAME |
| Grid 完成节点 · 用时 · 解谜分, muted — / 本局不计分 (wxml:17-21) | three tiles (:567-574, :683-708) | SAME |
| 名次 row: rankSub 完成节点数 N, value 第 N 名 / 暂无名次, opens 榜单 sheet (wxml:25-29) | chevron row, hint 打开榜单 (:579-585) | SAME |
| 提示扣减 / 主题背包 N 件 / 本局回忆 / 同行席位 rows (wxml:30-45) | (:586-600) | SAME |
| (no feedback row in MP) | 反馈问题 row → `JourneyFeedbackSheet` (:601-604) | FIX-BLOCKED (owner: U08-02 run feedback is an app-only approved feature) |
| 节点 section: photo thumb (a11y 查看X的照片) → previewImage over all photos, name, mode 已跳过 / 看过答案, score / 不计分 (wxml:49-59) | List section + `JourneyNodePhotoPages` pager (:606-680, :714-746) | NATIVE-EQUIVALENT (paged TabView viewer for wx.previewImage) |
| Footer finished 结算 + 分享 (a11y 分享本局); in progress 刷新结果 (wxml:61-67) | (:616-634) | SAME |
| 榜单 half sheet (wxml:70-75) | `cySheet` NavigationStack titled 榜单 with close (:512-522) | NATIVE-EQUIVALENT |
| 本局回忆 sheet: loading / `res.msg` or 回忆暂未加载 + 重试 / 这一局还没有回忆 / N 人同行 + day-once timeline (wxml:77-100) | `JourneyMemoryTimeline` (:748-…) | SAME |
| (MP memoryView has no privacy / consent lines, L09-153) | was: 照片默认仅自己可见，公开分享需要单独操作 and 同行未授权，不展示他们的照片 drawn; now removed | FIX → fixed in d749c0eb9 |
| Rank board scope segmented (队内 / 全体 / 队伍) + 更多 → 更多榜单 sheet (城市榜 / 国家榜 / 世界榜 / 俱乐部榜) (rank-board wxml:2-7, 49) | Picker + 更多 capsule → List sheet (:221-283) | NATIVE-EQUIVALENT (system sheet for cy-option-sheet) |
| Laurel hero: rank rolls up, 前 N%, team stats 全队完成 / 在岗队员 (wxml:10-26) | (:287-325), numericText roll + light impact | SAME |
| Period 累计 / 本周 hidden for 队内 / 队伍 (wxml:28-30) | (:245-253) | SAME |
| States skeleton / error msg or 榜单暂未加载 / 队伍榜暂未加载 / 队内榜暂未加载 / 队内榜仅本队成员可看 + 重试 / 队内还没有名次 / 这张榜还没有人上榜 (wxml:32-34, js:210-234) | (:255-263; projection) | SAME |
| Basis header 完成节点数 / 完成任务数 / 全队完成任务 + week window (wxml:36-38) | (:330-338) | SAME |
| Rows: rank or —, top-3 tint, avatar or initial (fallback 玩), name (玩家 / 队员 / 队伍), score, mine highlight (wxml:39-44) | rows (:340-357); avatar initial was empty for a nameless row, now first character of 玩家 | FIX → fixed in d749c0eb9 |
| Note `N 局缺少冻结地理，未计入` (wxml:45) | (:358-362) | SAME |
| (no unverified-runs note in MP) | `N 局没有有效报名，未计入排名` (:363-368) | FIX-BLOCKED (owner: K60 contract field shown only by the app) |

## Invites & earnings (subpackageJourney/pages/promo/index)

App: `App/JourneyLandingViews.swift` (`JourneyPromoView`), `App/PlayerJourneyPromoBinding.swift`.

| MP | App | verdict |
|---|---|---|
| Title 邀请与收益 (wxml:3) | `cyPageTitle(mp.promo.title)` (:1122) | SAME |
| Loading / 登录后查看 + 登录 / 收益暂未加载 + 重新加载 (js:47-56) | (:1105-1115) | SAME |
| Sign-in reason 登录后查看收益 (js:63) | was: no reason; now g8jj.promo.signInReason | FIX → fixed in 3a6254b67 |
| Buckets 待确认 / 已确认 / 已标记付款 / 已冲销 with `N 笔` and amount ¥x.xx / 多币种暂不合计 / 未知 (wxml:6-11, journey-view.js:365-387) | `LabeledContent` rows (:1132-1144); an unreadable amount was “—”, now 未知 | FIX → fixed in 3a6254b67 |
| 待核算 · N 笔待核算 (wxml:12) | (:1145-1147) | SAME |
| 成交 section: title (fallback 主题), 来源 N · 已付 N · 退款 N with 未知 (wxml:15-22) | (:1150-1161) | SAME |
| 我的邀请链接: title, `YYYY.MM.DD 到期`, 有效 / 已失效 (wxml:23-31) | (:1163-1174); the date now uses the Beijing day of the timestamp (`expiryDay`), raw prefix only as fallback | FIX → fixed in 3a6254b67 |
| 暂无可核实记录 empty (wxml:32) | (:1175-1177) | SAME |
| Pull-down refresh (js:45) | `.refreshable` | SAME |
| No withdraw button (js:39-40) | none (JPROMO-r11-1) | SAME |

## Team detail (pages/team/detail/index)

App: `App/TeamHomeView.swift` (`TeamDetailView`), `App/TeamPageParityViews.swift`, `App/TeamComponents.swift`,
`App/TeamSeatFactsViews.swift`, `App/TeamOrientBoardView.swift`, `App/TeamReformFlowViews.swift`,
`App/MPGap/AccountPublish/AccountPublishR8Mounts.swift` (applicants), `Core/TeamPagePresentation.swift`, `Core/TeamCoordinator.swift`.

| MP | App | verdict |
|---|---|---|
| Recovery card: label, message, 查询原请求 / 按原输入重试 / 终止尚未执行的请求 + note (wxml:6-15) | `team.checkOutcome` + `teamRecoveryButtons` (TeamHomeView.swift:133-142, :391-427) | SAME |
| Title 队伍详情 (wxml:17) | `appNavigationTitle("team.detail")` | NATIVE-EQUIVALENT |
| Skeleton 正在加载队伍详情 (wxml:18) | `CYSkeleton(.detail)` with the same label (:144-150) | SAME |
| State shell: 当前队伍无法查看 / 队伍暂时不可用 · 请稍后重新加载 / 网络没连上 · 检查网络连接后重试 / 账号状态已变化 + 重新加载 (js:154, 225-258) | `TeamPageStateView` via `blockingState` (:152-158) | SAME |
| Refused read (TEAM_INFO_REFUSED): server text or 无法查看这支队伍, no sub, 返回上一页 (js:228-240) | was: 队伍暂时不可用 + 重新加载; now `blockingState(refused:)` → g8jj.team.refused + 返回上一页 (fallback copy; the app does not keep the read's server sentence) | FIX → fixed in ee35c5662 |
| Refreshing note 正在确认队伍状态… (wxml:24) | inline ProgressView with the loading key (:146-150) | SAME |
| Stale snapshot banner 队伍状态暂未更新 · 已保留上次确认的队伍信息 | `TeamStaleBanner` (:168-170) | SAME |
| Head: status (live), title / X的队伍 / 一起出发的玩家队伍, 公开招募 / 仅邀请 (hidden for a recruiting captain), 当前成员 (member-count.wxs) / 场次开始 or 待定 (wxml:27-35) | `TeamPageHeader` + `TeamPageFacts` (TeamPageParityViews.swift:5-98) | SAME |
| 当前成员 cell only when a count is known (member-count.wxs) | the view still passed the now-optional count to `Text(verbatim:)` (compile error after G5); now the cell is drawn only with a count | FIX → fixed in fd8700ec5 |
| Seats strip: member avatars + 队长 crown, open dashed seats; chips 持有效票 / 票已失效 / 待审申请, invite deadline (wxml:39-53, team-seats.js) | `TeamDetailSeatStrip` + `TeamSeatFactsCard` (:199-202) | SAME |
| Actions (recruiting): 邀请队友, 二维码 (members) / 加入队伍 (non-members) (wxml:55-62) | (:203-219) | SAME |
| Invite share layer (cy-share-card invite: team name, seats left) | `TeamInvitePreview` sheet | SAME (G1) |
| QR sheet 队伍二维码: code image (a11y 队伍小程序码), 正在加载…, error, 加入码 + 复制 (a11y 复制加入码 X), 加入码已复制 (wxml:171-182) | `TeamInviteQRSheetButton` → `TeamInviteQRSection` (:519-536) | SAME |
| Captain 公开招募 switch; flip sends the join-mode command at once (wxml:66-75, js:436-450) | was: flip opened a review sheet first; now `submitDirectly` (review sheet only without a submit authority) (:222-238) | FIX → fixed in 0e86c3d65 |
| (no caption under the switch) | was: footer 陌生人可在附近队伍里申请加入 / 只有拿到邀请链接的人能加入; removed (no helper captions under controls) | FIX → fixed in 0e86c3d65 |
| Join-mode reject line (wxml:74) | `TeamNotice` | SAME |
| 入队申请 · N, skeleton 正在读取入队申请, 入队申请没读到 + 重试, 暂无申请, rows avatar / name / 持本场票 · N 分钟前申请 · X 后失效 / “message”, 拒绝 / 同意 (a11y 拒绝 X / 同意 X) (wxml:77-97) | `TeamDetailApplicantsHost` (:239) | SAME (G1) |
| 队伍成员: 还没有队员, avatar, name or 城瘾玩家, 队长 / 队员, 移出 (a11y 移出队员 X) (wxml:99-112) | (:241-252, TeamComponents `TeamMemberRow`) | SAME |
| 队伍进度: skeleton, 队伍进度加载失败 + 重试 / 请重新登录后查看定向进度 + 登录, 全队已完成 X / Y 个节点, 暂无节点, member × node matrix with 已完成 / 未完成, 全队 row 完成 or n/required (wxml:116-134) | `TeamOrientBoardSection` (TeamOrientBoardView.swift:16-200) | SAME |
| 本场队伍排名: skeleton, 队伍排名加载失败 + 重试, 暂无队伍排名, rank / title · 我的队伍 / done / total (wxml:135-145) | (TeamOrientBoardView.swift:190-235) | SAME |
| 退出并移交队长 / 退出队伍, 解散队伍 (danger) (wxml:149-154) with danger confirms (danger-actions) | `actionButton(.leave/.disband)` + review sheet (:257-263) | NATIVE-EQUIVALENT (review sheet for cy-danger-confirm) |
| (no caption under 退出 / 解散) | was: footer 退队不会退款；如需退票，请在订单中单独处理。; removed (the refund facts are in the confirm consequences) | FIX → fixed in 0e86c3d65 |
| 举报队伍 for non-captains (wxml:155-156) | `TeamReportEntryButton` (:264-266) | SAME |
| Share title team title or 来和我一起组队出发; 队伍邀请已失效 without a code (js:545-553) | invite preview shares with the team title (G1) | NATIVE-EQUIVALENT (share sheet only opens with a valid code, so the 失效 title has no reachable state) |
| (app-only extensions) role / shared-outcome section, team chat management entry | rendered only when the server sends those facts / chat hooks are installed (:267-278) | FIX-BLOCKED (owner: approved app extensions after every MP section) |

## Join team (pages/team/join/index)

App: `App/TeamHomeView.swift` (`TeamDetailView` with `.invitation`), `App/TeamPageParityViews.swift`,
`App/MPGap/AccountPublish/AccountPublishGapViews.swift` (`TeamJoinGapManualCodeSection`), `Core/TeamPagePresentation.swift`.

| MP | App | verdict |
|---|---|---|
| Recovery card (wxml:3-12) | same card (:133-142) | SAME |
| Title 加入队伍 (wxml:17) | `appNavigationTitle("team.invitation")` | NATIVE-EQUIVALENT |
| Skeleton 正在读取队伍邀请 (wxml:18) | `CYSkeleton` with the invitation loading key | SAME |
| Bad links 邀请链接已升级 · 请让队长重新分享新的邀请链接 / 邀请链接不完整 · 请从队长分享的邀请重新进入 + 返回上一页 (js:108-111) | `blockingState` legacy / invalid link (TeamPagePresentation.swift:140-143) | SAME |
| Refused read: server text or 邀请已失效 · 请让队长重新分享 + 返回上一页 (js:161-168) | was: 邀请暂时不可用 · 请让队长重新分享后再试 + 重新加载; now 邀请已失效 · 请让队长重新分享 + 返回上一页 (fallback copy) | FIX → fixed in ee35c5662 |
| Other failures 当前邀请无法查看 / 邀请暂时不可用 / 网络没连上 · 检查网络连接后重试 / 邀请状态暂未更新 · 已保留上次确认的邀请信息 (js:165-182) | `blockingState` / `staleBanner` | SAME |
| Refreshing 正在确认邀请状态… (wxml:24) | inline progress | SAME |
| Code entry: 加入码 field, 粘贴队长给的加入码, 下一步 (a11y 用加入码查找队伍), 加入码不对，检查一下再输 (wxml:26-33, js:210) | `TeamJoinGapManualCodeSection` (G1) | SAME |
| Head: title or 一起出发的玩家队伍 (wxml:35-37) | `TeamPageHeader(.invitation)` (:181-185) | SAME |
| Card: joined seats + open seats, 当前成员 / 加入方式 (公开招募 / 仅邀请), invite deadline (wxml:39-49) | `TeamJoinSeatRow`, `TeamPageFacts(.invitation)`, `TeamSeatFactsCard(invitation:)` (:186-190) | SAME |
| Join error 暂时无法加入 (inline) or join hint (wxml:51-52) | `TeamJoinRetryNotice` / blocker label (:333-345) | SAME |
| Join hint codes incl. INVITE_REVOKED 邀请已失效 and INVITE_EXPIRED 邀请已过期, first code with copy in server order (team-seats.js:5-16, 48-51) | was: only Core's known codes (the two invite codes fell through to later codes or nothing); now `TeamJoinBlockerCopy.first` | FIX → fixed in ee35c5662 |
| Bottom bar: 查看队伍 (a11y 查看已加入的队伍) / 去买这一场的票 / 接受邀请并加入 → 加入中… / 队伍已满 / 队伍已结束 (wxml:53-62) | `invitationActions` (:346-386, :430-445) | SAME |
| Back button (custom goBack) | system back | NATIVE-EQUIVALENT |

## Summary

| screen | SAME | NATIVE-EQUIVALENT | FIX fixed | FIX blocked |
|---|---|---|---|---|
| Journey landing | 13 | 5 | 7 | 1 |
| Seats / opening lobby | 11 | 9 | 6 | 4 |
| Settle (+ share card) | 16 | 5 | 3 | 2 |
| Report + rank board | 13 | 4 | 3 | 2 |
| Promo | 7 | 0 | 3 | 0 |
| Team detail | 16 | 3 | 5 | 1 |
| Team join | 10 | 2 | 2 | 0 |

PART-STATUS: DONE - all 7 screens (+ rank board, share card, team utils) compared row by row; 29 FIX rows fixed, 10 FIX-BLOCKED (owner / other lane / Core contract / capability gate); Swift not compiled here
