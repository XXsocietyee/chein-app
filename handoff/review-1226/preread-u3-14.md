# Pre-read u3 group 14 (1226)

First reader. Base for all PRs: merge base 69f322f0 (= origin/ui/u3-set13-1226 head, also reached from origin/ui/batch-1222-b34-app).
PRs above 1604 checked: 1605 (head ui/allin10-13-finish-1226) and 1606 (head ui/u2-1226e-pickup-scan) are not ui/u3-* and were skipped.


## PR 1594 — activity-detail: host row, reviews, cancel reason, ticket text, linked plays

- Head read: 0506a596853beedb4d9bb7f47130f4f20041b1a5 (branch ui/u3-allin14-event-1226)
- Base: 69f322f0 (merge base with origin/ui/u3-set13-1226 / origin/ui/batch-1222-b34-app)
- Size: 7 files, +853 / -25, 7 commits
- Verdict proposal: **FAULT**

Faults
1. CERTAIN, compile. `CheinUI/Sources/L11Checkout/L11LiveSample.swift:69-71` passes `hostMemberID:, plays:, reviews:` to `L11LiveActivity.init`, but the init declares `hostMemberID, reviews, cancelReason, hasOwnOrder, plays` (`L11CheckoutData.swift:186-187`). Swift requires labelled arguments in declaration order: "argument 'reviews' must precede argument 'plays'". The file is `#if DEBUG`, so every Debug build of CheinUI (CheinHost, package tests, previews) fails. Smallest repair: put `reviews: [...]` before `plays: [...]` in the sample call.
2. LIKELY, rule "times HH:mm in the place's zone". `App/CheinDataL11CheckoutLive.swift:350` hands the raw server `createTime` to the review row (`L11LiveReviews.swift:168-171` prints it as is). A full server time such as `2026-12-13 22:41:41` shows with seconds and unconverted. L17 topic reviews cut it to the day (`CheinDataL17TopicsLive.swift:831`). Smallest repair: the same `String(trimmed(row.createTime).prefix(10))`, or format it through `dateRange(..., .event, ...)`.
3. LIKELY, rule "editing sheets 取消". The review sheet (stars, text, photos) uses `.cheinSheetBar(..., close: tryClose)` (`L11LiveReviews.swift:237`), which draws the system Close. An editing sheet should take `.cheinSheetClose(t("取消", "Cancel"), action: tryClose)` (CheinPaperParts.swift:223) with `navigationTitle`.

Questions
- `deadline` (`CheinDataL11CheckoutLive.swift:319`) uses `.china` (always Beijing), while the session times on the same rows use `PlaceTimeLive.eventRange` (the place's zone). For an event outside China the two times on one row are in different zones.
- The new star picker is gold (`L11LiveReviews.swift:252`, `CheinPaper.gold` = palette warning). `CheinPaperStars` in base already uses gold, so the lead decides if the colour rule allows it.
- `reviewOpener` (L11LiveDetail.swift) reads `data.isSignedIn` once per render. If sign-in comes back without a re-render, the button still goes to login.

Checked, no finding: `.cancelled(canViewOwnOrders:)` exists in Core. `L11LivePhase.state` covers the new `.cancelledWithOrder`. The protocol's four new requirements have defaults (`L11LiveReviews.swift:45-50`), so test fakes still compile. Release: `api/comment/add` is in `contextualReviewPaths` (ReviewedPlayerWriteLeases.swift:1166), `api/common/uploadOSS` is admitted, and 写评价 and photos are hidden by `showsRoute` plus `writer.isConfigured`, as on L17. `/api/template/info` is `.liveInProduction`. `member-profile` is opened through `CheinRoute.canOpen`, and `template-detail` gets full params through the `.topics` root case. The account change during post is checked (`writer.session == expected`, and the account id is checked after upload). A second tap is stopped by `busy`.

Tests that must be green: QA201LiveEventDetailTests (testHostRowCarriesTheFirstCollaboratorsMemberID, testReviewRowsComeFromTheReadAndBlockedAuthorsStayOut, testCancelledEventCarriesReasonAndTheWayToTheOrder, testTicketDescriptionAndDeadline, testLinkedPlayTemplates, and the existing ones); Tests/ContractChecks/test_u3_allin14_event_1226.py; the L11 contract checks that read L11LiveDetail.swift (test_u3_l11_live_empty_states.py, test_u3_allin_events_1226.py, test_l11_look_events_1224.py, test_chein_switch_states.py).
Places to look: the CheinHost picture `activity-detail@live` changes (the sample now has reviews, plays and a host link); `L11LiveDetail.swift` cancelled branch (two L11Status variants).
Overlap: shares Tests/AppUnitTests/QA201LiveEventDetailTests.swift with 1597. git merge-tree is clean.

## PR 1597 — official-detail standings; official-organizer 扫描候选码

- Head read: 68e7f08b2f1890fb44a7aeeb84518ed32ec2ea04 (branch ui/u3-allin14-official-1226)
- Base: 69f322f0
- Size: 6 files, +557 / -2, 2 commits
- Verdict proposal: **FAULT**

Faults
1. CERTAIN, does not do what the commit says. `L11OfficialStandingsSection` (`CheinUI/Sources/L11Checkout/OfficialDetailView.swift:1249`) has no caller anywhere (git grep). `L11LiveOfficialBody` (`L11LiveDetail.swift:804-817`, the tasks, then 主办) does not place it, so 榜单, 奖励 and 全城点亮 never show, and `L11OfficialOpsLive.standings(eventID:)` (App/CheinDataLiveRegistry.swift) is App code with no caller except the test of its static mapping. Smallest repair: in `L11LiveOfficialBody.body`, after the `if !event.missions.isEmpty { ... }` block, add `L11OfficialStandingsSection(eventID: event.id)`. Then check that test_u3_allin14_official_1226.py asserts the placement.
2. LIKELY, layout. `ViewThatFits(in: .horizontal) { HStack { attendButtons } ; VStack { attendButtons } }` (`L11OfficialOps.swift:1943`): both CheinButtons are full width (`maxWidth: .infinity`, CheinComponents.swift:80), so the HStack always fits by squeezing and the VStack is never chosen. At large text the two labels truncate. `.fixedSize()` on them is forbidden. Smallest repair: always a `VStack(spacing: CheinRadius.s) { attendButtons }`.

Questions
- Colours: the rank-1 badge is gold, the 成长值 icon is coral, and the progress tint is coral (OfficialDetailView.swift new section). This is copied from the approved sample page (OfficialDetailView.swift:597-678 in base). The lead decides on the colour rule.
- `L11CodeScanCover` sets `missedLine` when it is closed without a code. This matches the MP fail line, but it also shows after a deliberate close.

Checked, no finding: VisionKit code is inside `#if canImport(VisionKit) && os(iOS)`, `.fullScreenCover` and `.navigationBarTitleDisplayMode` are inside `#if os(iOS)`, close is on the left (`.cancellationAction`), the scanner only fills the field and sends nothing, and the scanned code is ignored while `attendBusy`. NSCameraUsageDescription is in Config/Base.xcconfig. The standings read is the same public `officialEventReader.detail` as the page, with no new route.

Tests that must be green: QA201LiveEventDetailTests/testOfficialStandingsComeFromTheDecodedAnswer; Tests/ContractChecks/test_u3_allin14_official_1226.py.
Places to look: whether the section should also show for a guest (the comment says so, which needs the placement first).
Overlap: QA201LiveEventDetailTests.swift with 1594. Clean merge.

## PR 1598 — Orders: invoice request from the registration read, 叫上队友 by teamOpen, 票夹 我的队伍

- Head read: f41bbd981fed7a4cdcba498a7dbae465bb9136cd (branch ui/u3-allin14-orders-1226)
- Base: 69f322f0
- Size: 8 files, +258 / -13, 3 commits
- Verdict proposal: **FAULT**

Faults
1. CERTAIN, compile. `App/CheinDataL13OrdersLive.swift:663` sets `built.invoice = invoice.status` from the App target, but `L13Order.invoice` is `var invoice: L13InvoiceStatus?` with internal access in the L13Orders package (`CheinUI/Sources/L13Orders/Fixtures.swift:130`). Only the two new fields are `public`. The error is "'invoice' is inaccessible due to 'internal' protection level". Smallest repair: pass `invoice: inv?.status` to the existing public init parameter (Fixtures.swift:151), or make the property `public var invoice`.
2. LIKELY, Release rule "a button whose route is closed must be hidden". Once (1) is fixed, a server status sets `order.invoice`, and `invoiceMode` returns it before the `invoicesOpen` check (`OrderDetailView.swift:727`). `liveRequestRow` (`OrderDetailView.swift:827`) then shows 查看申请 → `invoice-detail` even where `invoicesOpen` is false (no reviewed invoice approval, or off the China market), and that opens 发票功能暂未开放. Smallest repair: draw `liveRequestRow` only when `session.data?.invoicesOpen == true`. The status line and 发票号 can stay.

Questions
- `walletTeams` (CheinDataL13OrdersLive.swift) awaits `coordinator.loadTeams()` and then checks only `Task.isCancelled`. If the account changes during that read, the teams of the read's account are attached to the next list. The owner check that follows covers only the kept list.

Checked, no finding: `ProfileOrder.teamOpen`, `invoiceState` (a 4-case enum, exhaustive), `invoiceApplicationID: Int64?` and `invoiceNo` exist in Core. `team-detail` `teamId` and `team-create` `size`/`inviteOnly` are listed in CheinAppRoot `L10RootParams`, and `invoice-detail` `id` in `L14RootParams`. `/api/team/create` and `/api/team/my` are `.liveInProduction`, and team create is in `teamCreatePaths`. A failed team read gives no row, not an empty state.

Tests that must be green: PlayerTimeZoneLiveTests/orderInvoiceStateComesFromTheRegistrationRead (it cannot build until fault 1 is fixed); TicketWalletTeamTests/testL13WalletTeamRowFollowsTheOwnerRule; Tests/ContractChecks/test_u3_allin14_orders_1226.py.
Places to look: OrderDetailView invoice block for an issued order with `invoicesOpen == false`.
Overlap: none with the listed PRs.

## PR 1599 — Posts: 试玩 and 改编 on a live post's theme card (feed and post-detail)

- Head read: d74877ff68d1eb422571f345ab34248048e530df (branch ui/u3-allin14-posts-1226)
- Base: 69f322f0
- Size: 6 files, +454 / -21, 2 commits
- Verdict proposal: **FAULT**

Faults
1. CERTAIN, 改编 never shows. The card offers 改编 only when `L01FeedRow.isTopicTemplate` / `L06LivePostExtras.isTopicTemplate` is true (`L01PostFeed.swift:1104`, `PostViews.swift` `offersRemix`). No live adapter sets it. `isTopicTemplate:` is passed only in the two CheinUI tests (git grep). `App/CheinDataL01FrameLive.swift:170` and `:245` and `App/CheinDataL06MessagesLive.swift:373` build the rows without it, so the default `false` stays. The new `CheinCommunityLive: L06PostTemplateRemix, L01PostTemplateRemix` extension is then reached by nothing. Smallest repair: pass `isTopicTemplate: post.isTopicTemplate` in those three places. Core has it on club posts (`ClubCommunityContracts.swift:19`), and the square post used by SquareDetailView has it too. Add an App test of the mapping.
2. CERTAIN, merge conflict. With 1592, 1596 and 1602, `CheinUI/Sources/L01Frame/L01PostFeed.swift` conflicts in `L01FeedRow.init`: 1599 adds `isTopicTemplate: Bool = false`, and those PRs add `reposter: String? = nil` with `self.reposter = reposter` on the same line. Repair: keep both parameters (`..., sortTime: String? = nil, reposter: String? = nil, isTopicTemplate: Bool = false`).

Questions
- On the feed, every live post with a theme now gets an action row with only 试玩, which opens the same `topic-detail` as the header above it. That is two ways to one page on one card.

Checked, no finding: guest (`asksSignIn` before any send), second tap (`remixing`), coming back on post-detail (`liveID == id` after the await), refusal (server sentence on the Chinese page only, via `CheinSafety.serverSentence`; English has our line; it is never shown as unknown), unconfirmed (one line, and the client keeps the request id). Release: 改编 is gated by `l17ThemeUseOpen` → `TopicTemplateUseFactory.isLive`. `publish-topic` `topicId` is listed in `L18RootParams`. `L17ThemeUseResult` has 5 cases, and the mapping is exhaustive. CheinCommunityLive is `@MainActor`, as the two protocols require.

Tests that must be green: CheinUI L01FrameTests/LivePostCardTests, L06MessagesTests/PostRepliesTests (new cases), Tests/ContractChecks/test_u3_allin14_posts_1226.py.
Places to look: the merge order with 1592/1596/1602.
Overlap: L01PostFeed.swift and LivePostCardTests.swift are also changed by 1586, 1590, 1592, 1596, 1602 and 1603. Real conflict only with 1592, 1596 and 1602 (L01PostFeed.swift). Clean with 1586, 1590 and 1603.

## PR 1600 — share links: topic-template-detail and a saved 据点

- Head read: e5524b730b104937ed9ddfc0e1c79eda7fbb0618 (branch ui/u3-allin14-templates-1226)
- Base: 69f322f0
- Size: 7 files, +156 / -13, 3 commits
- Verdict proposal: **QUESTION**

Faults: none verified.

Questions
- Rule "no sharing links in 1.0": the PR adds two link shares, 分享主题模板 (`L17TplShareLink.topicTemplate`, `pages/templatedetail/topic-detail/index?id=`) and 据点 (`L02SavedShare.node`, `subpackageRoam/poi-detail/index?poiId=`). Both are drawn only when `CheinShareLink.link` returns a link. `QUESTIFY_SHARE_BASE_URL` is empty in `Config/OwnerValues.xcconfig:24`, so Release 1.0 draws neither. They appear as soon as the owner sets that value. The lead decides if that is allowed in 1.0 (the same gate already holds the topic and game shares in base).
- `CheinUI/Sources/L17Topics/TemplatesFidKit.swift:36`: the new enum is placed under the old doc line "Sheet captions only carry a String…", which now documents `L17TplShareLink` instead of `L17TplCaption`.

Checked, no finding: both path forms match Core's inbound catalog (`InboundLinkCatalogPages.swift:101`, `:174`). The 据点 id is the poi id (`api/city/nodes/{poiId}/favorite` in CheinDataL02DiscoverSocialLive.swift). Without a server id or a share base there is no row, no ⋯ and no dock share (`showsShare`). `L17Share(text:link:)` and `.share(_, link:)` exist. The updated pin in test_u3_menus_pins_1224.py matches the new code.

Tests that must be green: CheinUI L02DiscoverTests/L02SavedShareTests (aSpotSharesItsPoiPage, aSpotWithoutLinkOrIdHasNoShare), L17TopicsTests/TopicTemplateShareLinkTests; Tests/ContractChecks/test_u3_allin14_templates_1226.py, test_u3_menus_pins_1224.py (ShareInOneStep).
Overlap: none.

## PR 1604 — market-gift 查看 / 去玩 open their page; participation-detail 本次定向成绩

- Head read: 43fbd93777dfc3fd91d8819cbe73d8a34afdb6c2 (branch ui/u3-allin14-records-1226)
- Base: 69f322f0
- Size: 8 files, +311 / -14, 2 commits
- Verdict proposal: **OK**

Faults: none verified.

Questions
- `liveScore` (`ParticipationDetailScreen.swift`) builds an `OrientScoreDeepLinkScreen` AnyView on every render only to test `canOpen`. `orientScorePage` returns a view whenever a session exists. If `regionalConfiguration?.apiConfiguration` is nil, the row still shows and opens the score page's empty state (`OrientScoreView.swift:840`). Lead: decide if the row should also require `session.orientScoreRoundsLoader(...) != nil`.

Checked, no finding: `PlatformPassGiftClaimOutcome.claimed(registrationID:)` already exists in Core. The new `L12LiveClaim.claimedOpening` is handled in the only switch (`GiftScreen.swift` `applyLive`). Ids pass only as plain positive digits (`L12Live.digits`). `order-detail` `id` is listed in `L13RootParams` and `topic-detail` goes to the topic cover. `participation-score` is drawn by `L12Page`, and without ids the routed `orient-score` handoff stays. `ParticipationOrientScoreEntry.request` gives the row only for the viewer's own record with `productType == 1`. Release: `/api/orient/scoring/session/{}` and `/leaderboard` are `.liveInProduction`. The protocol's new requirement has a default (fakes compile).

Tests that must be green: CheinUI L12PassesTests/AllIn1226Tests (scoreLinkNeedsBothIdsAndAScorePage, claimIdsArePlainDigitsOnly); AppUnitTests L12OwnedPassReadTests/testRedeemAnswerNamesATopicOnlyForOneTopic; Tests/ContractChecks/test_u3_allin14_records_1226.py.
Overlap: none.

## Contract checks run locally (python3 -m pytest, head vs base 69f322f0)

I ran, for each PR, the checks under Tests/ContractChecks that mention one of its changed files (file name grep), plus the PR's own new checks. Each set was run on the head and on the base.

| PR | checks | head | base | new red on head |
|----|--------|------|------|-----------------|
| 1594 | 18 files | 156 passed | 147 passed | none |
| 1597 | 10 files | 96 passed | 88 passed | none |
| 1598 | 170 files | 33 failed, 1520 passed | 33 failed, 1513 passed | none (same 33 fail on base) |
| 1599 | 24 files | 266 passed | 261 passed | none |
| 1600 | 32 files | 4 failed, 325 passed | 4 failed, 321 passed | none (test_global_chrome_domain_contract.py ×2 and test_template_authoring_contracts.py ×2 already fail on base) |
| 1604 | 49 files | 3 failed, 428 passed | 3 failed, 420 passed | none (test_cb50_error_catalog.py and test_native_presentation_reuse.py ×2 already fail on base) |

Swift was not built (no Swift toolchain here). The compile faults above come from reading the code. No PR adds a picture state, so host-states.txt and the pinned lists are not affected. None of the six PRs touches CheinDesign or the embedded HTML games, and none puts `.fixedSize()` on a full-width CheinButton.

## Conflicts (git merge-tree --write-tree)

- 1599 conflicts with 1592, 1596 and 1602 in `CheinUI/Sources/L01Frame/L01PostFeed.swift` (`L01FeedRow.init`: `isTopicTemplate:` against `reposter:`). These are the only real conflicts.
- 1594 and 1597 both change `Tests/AppUnitTests/QA201LiveEventDetailTests.swift`: clean merge.
- 1599 also shares L01PostFeed.swift and LivePostCardTests.swift with 1586, 1590 and 1603: clean merge.
- 1587 and 1591 are already in the base (1591's head is the base itself).

## Summary

| PR | head | verdict | main point |
|----|------|---------|------------|
| 1594 | 0506a596 | FAULT | CERTAIN compile: L11LiveSample.swift:69-71 argument order (`plays` before `reviews`). LIKELY: raw review `createTime`; the review sheet has Close, not 取消 |
| 1597 | 68e7f08b | FAULT | CERTAIN: L11OfficialStandingsSection has no caller (榜单/奖励/全城点亮 never show). LIKELY: ViewThatFits with two full-width buttons |
| 1598 | f41bbd98 | FAULT | CERTAIN compile: App writes internal `L13Order.invoice` (CheinDataL13OrdersLive.swift:663). LIKELY: 查看申请 not gated by invoicesOpen |
| 1599 | d74877ff | FAULT | CERTAIN: no live adapter sets `isTopicTemplate`, so 改编 never shows. CERTAIN conflict with 1592/1596/1602 |
| 1600 | e5524b73 | QUESTION | share links in 1.0, held off only by the empty QUESTIFY_SHARE_BASE_URL |
| 1604 | 43fbd937 | OK | one question on the score row without an API configuration |
