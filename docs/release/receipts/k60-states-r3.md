# k60-states r3 — screen × state matrix (takes over Cursor K60-A)

Branch `mp/r3-k60-states`, base `origin/ui/combined-r7`. Brief: `origin/design/handoff-r2:docs/briefs/round3-1127.md`
(K60-A, OWNER RULE 1–3) and `docs/briefs/design-principles.md` (P41 no-results, P42 skeleton loading).
Merchant-only screens are skipped (gated off in Release). No Swift compiler in the cloud: checks are static, in code.

**Area lanes: pick up the `→ <your area>` rows below.** This lane fixes only shared causes.

## Method

Per screen: the root view file plus the views it constructs one level down (shared `App/DesignSystem` kit excluded so
markers come from screen code), scanned for: page loaders (`ProgressView` vs `CYSkeleton` / `.redacted`), state views
(`ContentUnavailableView`, `CYEmptyState`, `CYContentState`, `CYStateLayout`, `*IssueView`), retry, sign-in actions,
fixed heights on text, raw colours, and literal text. Hits were then read in context. Shared facts that hold for every
screen under the tab bar:

- **Offline:** the root `TabView` applies `.sessionOfflineBanner(reachability:session:)` (`QuestifyApp.swift`), so every
  tab screen shows the offline banner; screens with their own `CYOfflineStrip`/`CYOfflineBanner` are noted.
- **Signed-out:** issue views route `unauthorized` to the root sign-in sheet (`rootSignIn` / `requestSignIn`, P-004).
- **Dark / Dynamic Type / strings:** `check_design_consistency` (raw colour 0, raw font 0, fixed surface 0),
  `check_a11y_lint` (0 new) and `check_en_strings` (blocking 0) pass on this branch; rows only list exceptions.

Legend: ✓ in code and on the shared kit · ✗ gap (→ owning lane) · fixed = fixed here (shared cause) · n/a.

## Shared fixes (batches 1–26)

| # | Cause | Screens affected | Fix |
|---|---|---|---|
| F1 | `CYSkeleton` rendered a centred `ProgressView` (11-27 mp-states choice), contrary to **P42** (11-28): "every list or feed page loads with `.redacted(reason: .placeholder)` on its real row shapes… not a spinner" | 164 call sites (search, nearby, roam hub, growth, tickets, play kits, rewards, owner drafts …) | `App/DesignSystem/CYSkeleton.swift`: each `CYSkeletonVariant` now draws its own geometry (rows with avatar circle; cover cards; 2×2 metric grid; timeline; detail hero + lines) in redacted system text styles + `tertiarySystemFill` shapes. Scales with Dynamic Type (no fixed text heights, avatar `@ScaledMetric`), semantic colours (dark ✓), no motion (Reduce Motion ✓), hit-testing off, and the page's loading words stay the VoiceOver label (`accessibilityLabel`, `.updatesFrequently`) so the 加载中… / Loading… announcement and existing identifiers keep working |
| F2 | `CYLoadingStateView` was the same spinner | 47 call sites | `App/DesignSystem/CYSharedStates.swift`: `rows` placeholder rows (avatar + title + subtitle), redacted, same a11y label contract |
| F3 | Shared profile read host `ProfileReadScreen.loadingView` was a full-page `ProgressView(label)` | badges, and the other 4 `ProfileReadScreen` pages | `CYSkeleton(variant: .row, label:)`, top-aligned, identifier `<prefix>.loading` unchanged |
| F4 | Shared social read host (`SocialAccountComponents` read screen) loaded with `ProgressView { social.loading }` | public profile, guides, invites (3 hosts) | `CYSkeleton(variant: .row, label: "social.loading")` |
| F5 | Shared club read host `ClubReadScreen` drew **`Color.clear`** (a blank page) on first load | club tab list, club members, and every `ClubReadScreen` page | `CYSkeleton(variant: .row, label: "club.loading")`; the in-place refresh capsule is unchanged |
| F6 | Shared official-event read host `OfficialReadScreen` drew `Color.clear` and overlaid a centred `ProgressView { official.loading }` on first load (batch-1 Not done) | 官方活动 list, 我发布的, 邀约 inbox, broadcast stats, and every `OfficialReadScreen` page (6 hosts) | `App/OfficialEventComponents.swift`: first load is `CYSkeleton(variant: .card, label: "official.loading")` in place, identifier `official.loading`; the overlay is gone. A pull on loaded cards already kept the cards and showed the 正在更新… line (PC-C-3-2), so no split was needed |
| F7 | "Page not available" for a route the app can't open was four copies of a bare `CYEmptyState("mp.route.unavailable")` / `ContentUnavailableView` with **no action** — a dead end after a deep link | every `MPReviewedPageScreen` / `MPParityRoute` fallback (bad id, unbound page), subscribe-message taps, Settings club-create without a context | new `RouteUnavailableState` (`App/MemberMissingLinkState.swift`) on `CYStateLayout`: same words, 返回 / Back (`action.back`) whenever the page was pushed or presented (`isPresented`), no dead button on a tab root; identifier `mp.route.unavailable` kept |
| F8 | Shared club governance read host `ClubGovernanceReadView` loaded with `CYLoadingState` (a spinner) | 44 call sites: club apply status, topic overview / story, governance cases + bans, roles, notify, enroll host, … | `CYSkeleton(variant: .row, label: "club.loading")`, identifier `club.gov.loading` kept (XCUI `ClubGovernanceFlowTests`) |
| F9 (batch 3) | Shared invoice state host `InvoiceLaunchStateSection` (`App/InvoiceLaunchPresentation.swift`) drew a centred `ProgressView { invoiceText("loading") }` on first read | 我的发票, 开票申请, 发票抬头 + editor, 发票详情 (5 pages, `subpackageMember/invoice*`) | `CYSkeleton(variant: .row, labelText: invoiceText("loading"))` with a clear row, identifier `invoice.loading`. New `CYSkeleton(variant:labelText:)` init in `App/DesignSystem/CYSkeleton.swift` so pages whose loading words live in their own string table (`InvoiceLaunchUI`) keep their words as the VoiceOver label |
| F10 (batch 4) | No gate caught a new page loader drawn as a labelled spinner (`ProgressView { Text(k) }` / `ProgressView("k")` / `CYLoadingState(...)` as the first-load row), so P42 regressions came back after each hand-off was closed | 222 current call sites (baselined per file) | `tools/check_design_consistency.py` kind **`page spinner`**: a labelled loader with `.frame(maxWidth: .infinity)` / `.listRowBackground(Color.clear)` on the same or next line, or after a `case .loading:` / `Section {` / `isLoading` line, outside App/DesignSystem; load-more / refresh / busy / submit / saving / checking words exempt (P10). Current hits baselined in `tools/design_consistency_baseline.json`, so any **new** one fails the gate and every area-lane fix ratchets down (`--update`). `python3 tools/check_design_consistency.py --list \| grep 'page spinner'` is the live hand-off list. |
| F11 (batch 5) | A pushed page whose flow / context isn't set up showed a bare `ContentUnavailableView("<page>.unavailable")` with **no action**, a dead end like F7, but with the page's own words, so it couldn't adopt `RouteUnavailableState` | club channel check-in / chain / welcome / privacy, workshop library, discovery home, follow list, ~12 sites (rows #141–#175) | `RouteUnavailableState` (`App/MemberMissingLinkState.swift`) takes an optional `title: Text` (default `mp.route.unavailable`), so each site becomes one line with its own words and gets 返回 / Back when pushed or presented: `RouteUnavailableState(identifier: "<id>", title: Text("d7.checkin.unavailable"))`. Area lanes swap their sites (rows below) |
| F12 (batch 6) | Chat / message-thread screens had no skeleton geometry of their own (rows with an avatar don't read as a thread), so their first-load loaders stayed spinners: channel chat entry + host, message context, pins, notification conversation, IM compose, NPC chat data | ~9 chat loaders (rows #183–#185, #189, #190, #193, and open #155) | `App/DesignSystem/CYSkeleton.swift`: new `CYSkeletonVariant.conversation`, four alternating bubbles (incoming with an `@ScaledMetric` avatar circle, outgoing on the trailing side) in redacted `.body` text on `secondarySystemFill` with `CYRadius.bubble`; Dynamic Type, dark mode and Reduce Motion as F1. Use `CYSkeleton(variant: .conversation, labelText: Text("source.required", tableName: "NativeChannelMessage"))` |
| F13 (batch 6) | `page spinner` gate (F10) flagged a busy *delete* row (`npcLogDelete.deleting`) as a page loader, so the hand-off list had a false row | NPC chat data delete | `tools/check_design_consistency.py` `PAGE_SPINNER_EXEMPT` adds `deleting` / `removing` (P10 busy words, like saving/submitting). `isBusy` was tried and **not** exempted: `NativeChannelNotificationConversationView:25` and `RoamPassportPrivateToolsViews:676` use `isBusy` as their first-load flag. Baseline ratcheted 222 → 221 (`NPCChatDataView` only) |
| F14 (batch 7) | Shared bundle-commerce status host `BundleCommerceStatus` (`App/BundleCommerceMount.swift`) drew a centred `ProgressView { cy.state.loading }` on first read | every `BundleCommerce*` screen that routes its phase through it: hub, order status, voucher, quote, cancel, review, appeal (7 screens, `subpackagePass/*`) | `CYSkeleton(variant: .row, label: "cy.state.loading")`, padded and top-aligned, identifier `bundle.commerce.loading` kept. Baseline ratcheted 221 → 220 |
| F15 (batch 8) | `page spinner` gate (F10) flagged busy actions and in-place loaders as page loaders, so 7 hand-off rows were false: AI draft `generating`, group code `generating`, order-map `.opening`, two map `pagination` footers, invite-history load-more, and the Square post image placeholder inside `AsyncImage` | `PublishingAIDraftSheet`, `ClubGovernanceCommandForm`, `ProfileOrderMeetingPointView`, `MapPublicLayerSectionView`, `SearchMapExplorerView`, `SocialInviteHistoryView`, `SquareComponents` | `tools/check_design_consistency.py` `PAGE_SPINNER_EXEMPT` adds `generating`, key form `.opening` (not prose "Opening", so `TicketPassSheet:93` first load stays flagged), `paginat…`, `AsyncImage`, `imageLoading`. Each dropped hit was read in context first. Baseline 220 → 213 |
| F16 (batch 8) | Shared public-profile host `ProfilePublicInfoHost` loaded with `ProgressView { social.loading }` | public profile from Account, friend session entry, follow list, public merchant home (4 hosts) | `CYSkeleton(variant: .detail, label: "social.loading")`, padded, top-aligned, identifier `profile.publicInfo.loading` kept. Baseline 213 → 212 |
| F17 (batch 10) | `page spinner` gate only read the line **before** a loader, so first-load guards on the same line (`if model.isLoading … { ProgressView(…) }`, `case .idle, .loading: ProgressView(…)`) were missed | 10 sites (rows #274, #331, #332 and the list under batch 10) | `tools/check_design_consistency.py` `PAGE_SPINNER_SAME_LINE` tests the code before the loader on the same line; 10 current hits baselined (+1 each in `tools/design_consistency_baseline.json`), so new ones fail the gate |
| F18 (batch 11) | `page spinner` gate (F10/F17) only matched **labelled** loaders, so an entry / host view whose whole loading branch is a bare `} else { ProgressView() }` (no words, no skeleton: the worst P42 + P10 case) passed. 7 channel / host entries load this way | `NativeChannelManagementEntry:49`, `NativeChannelNotificationEntry:45,60`, `NativeChannelNotificationChannelContextEntry:34`, `NativeChannelProgressEntry:102`, `ShopNPCSessionHost:51`, `NativeConditionAuthorProjectCatalogHost:130` | `tools/check_design_consistency.py` `PAGE_SPINNER_HOST`: an `else { ProgressView() }` line (optionally `.accessibilityLabel(…)`) is a `page spinner` hit unless a `Button` / `label:` sits in the 4 lines above (busy swap, P10) or an `AsyncImage` in the 12 lines above (image placeholder, e.g. `TemplatePhotoFrameEditor:142`). Read in context: `CityLiveOnMap:155` (`.tint`, pill label) does not match. 7 hits baselined (+1/+2 per file), so new ones fail and each fix ratchets down |
| F19 (batch 12) | Shared play issue view `PlayExperienceIssueView` (`App/PlayExperienceView.swift`) showed `.unauthorized` (session expired mid-journey, `PlayActionReceipt` 401, `PlayExperienceCoordinator.fail`) as the generic 暂时无法确认，请刷新查看 / "Refresh to check" text, so a signed-out player was told to refresh a page that can never load: a signed-out dead end | 34 call sites: 玩家视图, 导演台, 偏好, 预制件, 高级玩法 kits, 小游戏 host, 地点挑战 … (every `PlayExperienceIssueView(issue:)`) | `.unauthorized` now reads `playx.signInRequired` (en "Sign in again to continue this journey." / zh 请重新登录后继续旅程。, new catalog key) and shows the root 登录 / Sign in button (`rootSignIn`, P-004, `.borderedProminent`, identifier `playx.issue.signIn`); with no root sheet the text alone stays (no dead button). Other cases unchanged |
| F20 (batch 13) | The first-load loader spelled as a row, `HStack { ProgressView(); Text("k.loading") }`, escaped the `page spinner` gate (batch-12 gate candidate, #364): it came back in the club story host answer and the pass renewal / IM review record pages | 3 current sites (`ClubStoryHostAnswer:62`, `BundleRenewalIntentView:53`, `IMDriftEntries:205`), plus future ones | `tools/check_design_consistency.py`: `PAGE_SPINNER_HSTACK` — an `HStack` whose first child is `ProgressView()` with a `"…loading…"` key in the next 3 lines, right after a `case .loading:` / `Section {` / `isLoading` line, counts as `page spinner` (load-more / busy words stay exempt). The 3 sites are baselined (+1 each, no other baseline counts touched), so a new one fails the gate. A loader hidden behind a local helper (`BundleTransferSendView.progressRow`, #425) is still out of reach and is a hand-off row |
| F21 (batch 14) | Signed-out / session-expired states that say 请重新登录 / "sign in" with **no action** (a signed-out dead end): 4 open hand-offs in batch 13 (#398, #413, #417, #420) plus #437 this batch, and 3 private per-screen copies of the same view (`ProfileParticipantsSignInState`, `PlayRewardBadgeSignInState`, `CreatorStudioIssueView` `.unauthorized`) | 5 open sites + future ones | new `CYSignInRequiredState(identifier:title:detail:systemImage:)` (`App/DesignSystem/CYSignInRequiredState.swift`): system `ContentUnavailableView`, the page's own words (default `profile.signInRequired`), one `.borderedProminent` 登录 / Sign in (`mp.common.signIn`, identifier `<id>.action`) via `rootSignIn.signedOutAction(fallback: rootTabSwitch)` — sheet over the page (P-004), else the 我的 tab, else no button (no dead control). Dynamic Type / dark / en+zh via the system view and existing catalog keys. Area lanes swap each site in one line: `CYSignInRequiredState(identifier: "hostTip.signedOut", title: Text("hostTip.signedOut"))` |
| F22 (batch 15) | The #415 gate gap (batch-13 candidate, "apply if a third site appears"): a labelled loader as the **first row of a `List {`** (`List { if busy { ProgressView("topic.loading") }`) has no frame / before-line marker, so the `page spinner` gate missed it. Third + fourth sites found this batch | `ContextualPickers:17,87`, `PlayerJourneyViews:496` (+ #415, since fixed by club) | `tools/check_design_consistency.py` `PAGE_SPINNER_BEFORE` adds `^\s*List\s*\{\s*$`; 3 current hits baselined (`ContextualPickers` 2, `PlayerJourneyViews` 1), so new ones fail the gate. In-place loaders (IM media preview, object card image) are not first `List` rows and stay unflagged |
| F23 (batch 16) | F7 missed one copy of the route fallback: the gift-order deep link `MPParityRegistrationOrder` (`App/MPParityPassSession.swift:478`, MP `subpackageMember/orderinfo` from a claimed gift) showed a bare `CYEmptyState("mp.route.unavailable")` with no action when the registration id is missing or bad, a dead end after a deep link | gift-order deep link (the last bare `"mp.route.unavailable"` outside `RouteUnavailableState`; `grep` now finds none) | `RouteUnavailableState(identifier: "mp.order.missing")`: same 页面暂不可用 / Page not available words, 返回 / Back when pushed or presented, identifier kept (no test pins it) |
| F24 (batch 17) | Shared play issue view `PlayIssueView` (`App/PlayComponents.swift`) showed a signed-out / expired session (`APIError.unauthorized`, `PlayFailure.isUnauthorized`) as 请登录后继续 / "Return to the account screen to sign in again" with **no action** (retry is off for it): a signed-out dead end, the same cause as F19 in the older `PlayExperienceIssueView` | 8 call sites: 节点详情 (`PlayNodeDetailView:25,31`), 游戏会话 (`PlaySessionView:26,30,44`), 俱乐部帖子玩法预览 (`ClubPostPlayPreview:128`), answer review (`PlayNodeDetailView:220`), every `PlayLoadIssue(error)` | `PlayLoadIssue.isUnauthorized` (new, same test as the title); `PlayIssueView` shows one `.borderedProminent` 登录 / Sign in (`mp.common.signIn`, identifier `play.signIn`) via `rootSignIn.signedOutAction(fallback: rootTabSwitch)` (F21 pattern: sheet over the page, else the 我的 tab, else no button). Other issues unchanged; copy and `play.retry` identifier kept |
| F25 (batch 17) | Shared roam state `RoamStatusView` (`App/RoamComponents.swift`) offered 登录 only when the host passed `onSignIn`; 9 of 12 hosts don't, so `.unauthorized` was 请登录后继续 + "Sign in from your account screen" with no button | 地点详情 `RoamItemDetailView:99`, 附近队伍 sheet `NearbyTeamViews:186`, and any future `RoamStatusView(issue: .unauthorized)` | `signInAction = onSignIn ?? rootSignIn.signedOutAction(fallback: rootTabSwitch)`; hosts that pass `onSignIn` keep theirs (pinned by `test_roam_camera_context`), the rest get the root sheet. Same `roam.signIn` identifier, copy unchanged |
| F26 (batch 18) | Shared topic state `TopicIssueView` (`App/TopicComponents.swift`) showed `.unauthorized` (`APIError.unauthorized` on a topic read) as 请重新登录后继续 / "Sign in again to continue" with only a 重试 that reloads into the same 401: a signed-out dead end (F24 cause) | 主题列表 `TopicBrowserView:40`, 主题详情 `TopicDetailView:987,992`, 附近活动详情 `RoamNearbyEventsDetailHost:13` (always `.unauthorized`, no retry: no button at all before) | `.unauthorized` shows one `.borderedProminent` 登录 / Sign in (`mp.common.signIn`, identifier `topic.signIn`) via `rootSignIn.signedOutAction(fallback: rootTabSwitch)` (F21 pattern); other issues keep 重试, same copy and `topic.error` identifier |
| F27 (batch 18) | Shared search / map state `SearchMapIssue` (`App/SearchMapComponents.swift`) showed `searchMap.unauthorized` (登录后查看…) with a lock and only 重试 | 搜索 `GlobalSearchView:124`, 地图找 `SearchMapExplorerView:142`, 搜索详情 `SearchMapDetailViews:24,102`, map public layer `MapPublicLayerSectionView:31` | `SearchMapIssue.needsSignIn(key)` (`searchMap.unauthorized` only) shows one `.borderedProminent` 登录 (`searchMap.signIn` identifier) via the root sheet / 我的 tab, else 重试 as before. `searchMap.partialSignIn` is excluded: `SearchMapExplorerView:460` and `GlobalSearchView:461` draw their own host 登录 next to it, so adding one would double it |
| F28 (batch 18) | Shared social state `SocialIssueView` (`App/SocialAccountComponents.swift`) showed `APIError.unauthorized` / `SocialActionBlock.signIn` as 请登录后继续。 with only 重试 (or nothing): F21's cause in the social kit | 17 call sites: social read host (friends, public profile, guides, invites), action editor `SocialActionViews:43,90` (square comment / post compose), message media `SocialMessageMediaView:18`, … | signed-out errors show one `.borderedProminent` 登录 (`mp.common.signIn`, identifier `<identifierPrefix>signIn`) via `rootSignIn.signedOutAction(fallback: rootTabSwitch)`; other errors keep 重试 and the page's `identifierPrefix + "retry"` identifier |
| F29 (batch 23) | Shared square state `SquareIssueView` (`App/SquareComponents.swift`) showed `APIError.unauthorized` (square.unauthorized) and `SquareReadFailure.signInRequired` (square.signInRequired) with only 重试, which reloads into the same 401: a signed-out dead end (F24 cause) | 广场详情 + 评论 (`SquareDetailView:68,82,150`, every `SquareIssueView`) | signed-out errors show one `.borderedProminent` 登录 (`mp.common.signIn`, identifier `square.signIn`) via `rootSignIn.signedOutAction(fallback: rootTabSwitch)` (F21 pattern), also under a section title (评论加载失败); with neither root sheet nor tab switch, 重试 stays. Other errors unchanged, `square.error` / `square.retry` identifiers kept |
| F30 (batch 23) | Shared Me collection state `AccountCollectionIssueView` (`App/AccountCollectionComponents.swift`) offered 登录 only for favorites / coupon wallet with a host `profileReadSignIn`; every other `.login` (奖励 `NonCashRewardViews:31,51,127`, pledges) drew the sign-in text with **no action** (retry is off for `.login`) | 我的奖励, 奖励详情, 收藏 / 优惠券 hosts without `profileReadSignIn` | `.login` → 登录 (`auth.signIn`, `.primary`) via the host's `profileReadSignIn` first, else `rootSignIn.signedOutAction(fallback: rootTabSwitch)`, else nothing (no dead button). Copy, kind and `accountCollection.issue` identifier unchanged |
| F31 (batch 25) | Shared channel-management fallback `NativeChannelManagementUnavailableView` (`App/NativeChannelManagementViews.swift`) was a bare `ContentUnavailableView` (频道管理暂不可用) with **no action**, shown on pushed pages when the channel / guild context is gone: an F11 dead end in a view with 6 callers | 频道目录, 频道详情, 权限 (`NativeChannelManagementViews:191,453,583`), webhook (`NativeChannelManagementWebhookEntry:85`), team channel routes (`SessionTeamViews:73,77`) | same words and icon; `actions:` 返回 / Back (`action.back`, `CYStateActionButton(.secondary)`, identifier `ncm.unavailable.back`) when `isPresented`, nothing on a root (no dead button); container identifier `ncm.unavailable`. Unit test `NativeChannelManagementEntryTests` still constructs it with no arguments |

`CYLoadingState` stays a labelled `ProgressView`: its callers are busy/submitting states inside forms and sheets (P10),
not page loaders.

## Matrix — batch 1 (tab roots + first-level screens, 30)

Columns: Loaded · Loading (P42) · Empty (P41, with action) · Error + Retry · Offline · Signed-out · AX sizes · Dark · en/zh.

| # | Screen (route) | Native file | Ld | Loading | Empty | Err | Off | SO | AX | Dark | i18n | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | 首页 Home (tab 1) | `SessionHomeFeedView` → `HomeFeedView` | ✓ | ✗ whole page is `ProgressView("homeFeed.loading")` (`HomeFeedView.swift:73`, section `:182`) | ✓ | ✓ | ✓ | ✓ onSignIn | ✓ | ✓ | ✓ | **→ home**: replace with `CYSkeleton(variant: .feedCard, label: "homeFeed.loading")` under the live title |
| 2 | 漫游 Roam map home (tab 2) | `RoamMapHomeView` / `RoamMapHomeSheet` | ✓ | ✗ sheet loaders `RoamMapHomeSheet.swift:407,513` (`nativeR2.mapHome.loading`) | ✓ | ✓ | ✓ +offline example | ✓ signInToStart | ✓ | ✓ | ✓ | **→ roam**: sheet rows `CYSkeleton(.row)`; `:539` inline search spinner OK |
| 3 | 发布 Publish (tab 3) | `PublishTabRootView` → `CreatorContentViews` | ✓ | ✗ `CreatorContentViews.swift:141,271` `ProgressView("myProject.loading")` | ✓ | ✓ | ✓ | ✓ sign-in button | ✓ | ✓ | ✓ | **→ publish** |
| 4 | 俱乐部 Club tab (tab 4) | `ClubHomeView` → `ClubReadScreen` | ✓ | fixed (F5); ✗ `ClubHomeView.swift:206` locality, `ClubCommunityViews.swift:391,458,980,1360,1461` feed | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ (minor: `ClubComponents.swift:144` `Color.white.opacity(0.08)` stroke invisible in light) | ✓ | **→ club** |
| 5 | 我的 Me (tab 5, signed in) | `PassportView` | ✓ | ✗ stamps section `PassportView.swift:88` | ✓ | ✓ | ✓ | n/a → Welcome | ✓ | ✓ | ✓ | **→ mine** |
| 6 | 我的 Me (signed out) | `WelcomeView` | ✓ | n/a | n/a | ✓ | ✓ | ✓ sign-in is the page | ✓ | ✓ | ✓ | — |
| 7 | Sign in | `LoginView`, `AuthChannelView` | ✓ | busy labels only (P10 ✓) | n/a | ✓ | ✓ | n/a | ✓ | ✓ | ✓ | — |
| 8 | 搜索 Search + results | `GlobalSearchView` | ✓ | fixed (F1, was spinner) | ✓ P41 query + tip | ✓ | ✓ own strip | ✓ | ✓ | ✓ | ✓ | — |
| 9 | Search map / filter | `SearchMapExplorerView`, `SearchMapFilterSheet` | ✓ | ✗ `SearchMapFilterSheet.swift:50`; `:503,528` refresh/pagination inline OK | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ home** |
| 10 | 漫游护照 Roam browser (sheet) | `RoamBrowserView`, `RoamHomeTabsView` | ✓ | partial: F1 ✓; ✗ `RoamHomeTabsView.swift:156,197` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ⚠ `PlayAreaPopupCloseSurfaces.swift:363,530` inline `PlayCloseCopy.text(zh,en)` (not catalog) | **→ roam** |
| 11 | 活动详情 Activity detail | `ActivityDetailView` | ✓ | ✗ `ActivityDetailView.swift:380` | ✓ | ✓ 重新读取 | ✓ | ✓ | ✓ | ✓ (hero scrim black gradient is over art — OK) | ✓ | **→ activity**: `CYSkeleton(variant: .detail)` |
| 12 | 模板/主题详情 Template / topic detail | `DiscoveryTemplateDetailView` | ✓ | ✗ full-page `:69,378`, sections `:446,924` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ publish**: `.detail` skeleton |
| 13 | 节点详情 Roam place detail | `RoamItemDetailView` | ✓ | ✗ `:101` place, `:293` merchant block | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ roam** |
| 14 | 附近 Nearby teams | `NearbyTeamsView` | ✓ | ✓ F1; ✗ `NearbyMapDiscoveryView.swift:247` | ✓ | ✓ | ✓ | ✓ 去登录 | ✓ | ✓ | ✓ | **→ roam** |
| 15 | 个人主页 Public profile | `SocialPublicProfileView` | ✓ | fixed (F4); ✗ `ProfileAuthorPostsSection.swift:42` posts | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ (`:796` black backdrop is the media viewer — OK) | ✓ | **→ mine** |
| 16 | 漫游中 Live roam | `RoamLiveSessionView` | ✓ | F1 ✓; ✗ `RoamLiveTopicSheet.swift:60` | n/a | ✓ | ✓ own strip | n/a | ⚠ 29 fixed heights, all map/art frames (`:1305,1414`) — check AX5 HUD text | ✓ | ✓ | **→ roam** (level A page) |
| 17 | 集邮册 Stamp album | `RoamStampAlbumView`, `NativeStampAlbumView` | ✓ | ✗ `RoamStampViews.swift:702`, `NativeStampAlbumView.swift:211` | ✓ CTA inside | ✓ 重新载入 | ✓ | ✓ | ✓ | ✓ (perforation `Color.white` is stamp art) | ✓ | **→ roam** |
| 18 | 漫游记录 Roam history + session | `RoamHistoryViews` | ✓ | ✗ `:42` list, `:481` session | ✓ | ✓ | ✓ | ✓ | ✓ | ⚠ `RoamRouteThumbView.swift:65` `Color.white` dot fill (bright in dark) | ✓ | **→ roam** |
| 19 | 票夹 Ticket wallet | `TicketWalletView` | ✓ | ✗ `:45` page (`mpfresh.ticketWallet.loading`) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine**: `.ticket` skeleton |
| 20 | 票详情 Ticket detail | `TicketWalletDetailView` | ✓ | ✗ `:39` | n/a | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine** |
| 21 | 消息 Messages | `MessagingHomeView` | ✓ | ✗ `MessagingComponents.swift:277` | ✓ | ✓ | ✓ | ✓ picker/search hidden, 登录 | ✓ | ✓ | ✓ | **→ nav** |
| 22 | 广场 Square feed | `SquareBrowserView`, `SquareCloudFeedViews` | ✓ | ✗ `SquareBrowserView.swift:223`, `SquareCloudFeedViews.swift:56,373` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ⚠ `SquareCloudFeedViews.swift:56`, `SquareCloudComposerView.swift:248,340` inline `copy(zh,en)` | **→ activity** |
| 23 | 广场帖子 Square post detail | `SquareDetailView` | ✓ | ✗ `:67,70` page, `:158` comments | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ⚠ `:827` `locale.pick("读取中","Loading")` | **→ activity** |
| 24 | 设置 Settings | `SettingsView` + about / privacy / post governance | ✓ | ✗ `SettingsAboutView.swift:133`, `SettingsPrivacyLocationView.swift:189`, `SettingsPostGovernanceView.swift:143` (level C: a `.row` skeleton in the section) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine** |
| 25 | 俱乐部详情 Club detail | `ClubDetailView`, `ClubDetailR8Mounts` | ✓ | ✗ `ClubDetailR8Mounts.swift:438`, `ClubChatEntryView.swift:78`, `ClubPublicRosterView.swift:127`, `ClubStatsOverviewView.swift:101` | ✓ | ✓ | ✓ | ✓ | ⚠ `ClubComponents.swift:314` `.frame(height: 30)` row — check AX5 | ✓ | ✓ | **→ club** |
| 26 | 俱乐部成员 Club members | `ClubMembersView` → `ClubReadScreen` | ✓ | fixed (F5) | ✓ MP copy | ✓ 重新加载 | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 27 | 我的收藏 Favorites | `AccountCollectionFavoritesView` | ✓ | ✗ `:99,302` page (load-more `:144,365` inline OK) | ✓ | ✓ | ✓ | ✓ 登录 | ✓ | ✓ | ✓ | **→ mine** |
| 28 | 优惠券 Coupons + detail | `AccountCollectionCouponsView`, `…CouponDetailView` | ✓ | ✗ `Coupons:52`, `CouponDetail:22` | ✓ | ✓ | ✓ | ✓ 登录 | ✓ | ✓ | ✓ | **→ mine** |
| 29 | 钱包 Wallet / points / earnings | `WalletCommerceViews`, `WalletIncomeAnalysisView`, `SocialInviteHistoryView` | ✓ | ✗ 12 `ProgressView { wallet.loading }` (`WalletCommerceViews.swift:176,299,413,596,968,1042,1073,1108,1140,1208,1403`), `WalletIncomeAnalysisView.swift:35`, `SocialInviteHistoryView.swift:34` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine**: ledgers `.row`, earnings `.merchantMetric` |
| 30 | 订单 Orders + lifecycle | `ProfileOrdersView`, `OrderLifecycleView` | ✓ | ✗ `OrderLifecycleView.swift:79` (history load-more `ProfileOrdersView.swift:203` OK) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine** |
| 31 | 徽章 My badges | `ProfileBadgesView` → `ProfileReadScreen` | ✓ | fixed (F3) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |

## Matrix — batch 2 (deep links, official events, club admin, journey/play, roam tools, member pages; 30)

Same columns. Routes are the `MPReviewedPageScreen` / `MPParityRoute` page paths (deep links, notification `page`
payloads, universal links land here, P1-1). Merchant-only pages skipped.

| # | Screen (route) | Native file | Ld | Loading | Empty | Err | Off | SO | AX | Dark | i18n | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 32 | 官方活动 list `pages/activity/list/index` | `OfficialEventsBrowserView` → `OfficialReadScreen` | ✓ | fixed (F6) | ✓ | ✓ | ✓ | ✓ onLogin | ✓ | ✓ | ✓ | — |
| 33 | 官方活动详情 `pages/activity/official-detail/index` | `OfficialEventDetailView` | ✓ | fixed (F6; `:128` is the collective progress bar, OK) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 34 | 邀约 `pages/activity/official-inbox/index` | `OfficialInboxView` | ✓ | fixed (F6) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 35 | 我发布的 `pages/activity/official-mine/index` | `OfficialPublishedView` | ✓ | fixed (F6); stats line text-only OK | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 36 | 队伍详情 `pages/team/detail/index` | `TeamDetailView` (`TeamHomeView.swift`) | ✓ | ✗ `TeamHomeView.swift:31,132` `ProgressView { team.loading }` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ activity**: `CYSkeleton(.row, label:)` |
| 37 | 加入队伍 `pages/team/join/index` | `TeamInvitationEntryView` | ✓ | busy label only (`:112`, P10 ✓) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 38 | 游戏 `pages/play/index` (+ retired `play/circle`) | `SessionPlayRuntimeView` → `PlayExperienceView` | ✓ | ✓ `CYSkeleton` (`PlayExperienceView.swift:144,558`) | ✓ | ✓ `PlayExperienceIssueView` | ✓ | ✓ | ✓ | ✓ | ✓ | — (level A) |
| 39 | 玩法攻略 `subpackageA/pages/infomation` | `SocialPlayGuideView` → `SocialReadScreen` | ✓ | ✓ (F4) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 40 | 攻略详情 `…/infomationdetail` | `SocialInformationView` | ✓ | ✓ (F4) | n/a | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 41 | 成长中心 `subpackageP3/pages/growthcenter` | `GrowthCenterView` | ✓ | ✗ `:69` `ProgressView { growth.loading }` | ✓ | ✓ | ✓ | ✓ | ⚠ `:182,185,267,384` fixed heights (bars/art — check AX5 labels) | ✓ | ✓ | **→ mine**: `.merchantMetric` skeleton |
| 42 | 排行榜 `…/growthcenter/leaderboard` | `GrowthLeaderboardView` | ✓ | ✗ `:37` | ✓ | ✓ | ✓ | ✓ | ⚠ `:242` `.lineLimit(1)` name | ✓ | ✓ | **→ mine** |
| 43 | 徽章墙 `subpackageP3/pages/badge-wall` | `ObjectBadgeWallView` → `ProfileReadScreen` | ✓ | ✓ (F3) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 44 | 物件卡 `subpackageP3/pages/object-cards` | `SessionObjectCardsView` → `ObjectCardsView` | ✓ | ✗ `ObjectCardViews.swift:73` (`:322` detail busy OK) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine**: `.card` skeleton |
| 45 | 拍印章 `subpackageP3/pages/stamp-camera` / 城市贴纸 `subpackageRoam/citystamp` | `SessionRoamMediaViews` | ✓ | n/a (camera) | n/a | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — (level A) |
| 46 | 足迹分享 `subpackageRoam/session?shareToken` | `RoamSharedFootprintView` | ✓ | ✓ `CYSkeleton` (`RoamSubpageParityViews.swift:251`) | ✓ | ✓ | ✓ | n/a public | ✓ | ⚠ `:815` raw colour on the route art | ✓ | **→ roam** (check dark) |
| 47 | 城市券码 `subpackageRoam/citynode-code` | `RoamCityVoucherCodeView` | ✓ | ✓ `:837` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 48 | 官方路线 list + detail `subpackageRoam/official-routes`, `official-route` | `OfficialRouteViews` | ✓ | ✗ `:21` list, `:95` detail | ✓ | ✓ | ✓ own notice | ✓ | ✓ | ✓ | ✓ | **→ roam**: `.routeTimeline` / `.detail` |
| 49 | 点位详情 `subpackageRoam/poi-detail` | `RoamPOIDetailHost` → `RoamItemDetailView` | ✓ | ✗ same as #13 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ roam** (one fix covers #13 + #49) |
| 50 | 点位挑战 `pages/play/poi-challenge` | `ChallengePOIPageLink` | ✓ | ✓ `CYSkeleton` (`ChallengePOIView.swift:39,383`) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 51 | 我的队伍 `subpackageRoam/my-teams` (orient lobby) | `OrientLobbyTeamsView` | ✓ | ✓ `:31` | ✓ | ✓ | ✓ | ✗ `:33` `CYEmptyState("orientLobby.signIn")` has no 登录 action (dead end) | ✓ | ✓ | ✓ | **→ roam**: pass `actionTitle: "auth.signIn"` + the host's `openSignIn` |
| 52 | 漫游胶囊 / 探索目标 `subpackageTools/capsule`, `exploration-goals` | `RoamPassportPrivateToolsViews` | ✓ | capsule ✓ `CYSkeleton` (`RoamPassportPrivateToolsViews.swift:525`); ✗ goals `:676` `ProgressView { roam.private.loading }` | ✓ | ✓ `RoamPrivateIssueView` + retry | ✓ | ✓ `.signInRequired` | ✓ | ✓ | ✓ | **→ roam** (goals `:676` → `CYSkeleton(.row)`) |
| 53 | 聊天 `subpackageB/pages/im/chat` | `MessagingHistoryView` | ✓ | ✗ `ChatHistoryLoading` (`:908`) is `ProgressView` for the first page (`:166,183`); load-earlier `:321` OK | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ nav**: first page → `CYSkeleton(.row)`; keep the spinner for load-earlier |
| 54 | 定价 `pages/topic/pricing` (owner) | `PublisherPricingView` | ✓ | ✗ `PublisherLifecycleViews.swift:86,465` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ⚠ `Text(verbatim: text("publisherPricing…"))` lookup helper — fine if catalog-backed | **→ publish** |
| 55 | 俱乐部治理 / 角色 / 通知 / 申请状态 / 话题概览 `pages/club/{governance,roles,notify,apply,topic-detail}` | `ClubGovernanceReadView` (+ `ClubReadScreen`) | ✓ | fixed (F8, F5); ✗ `ClubGovernanceViews.swift:677` answer sheet, `:2608` topic story `CYLoadingState` | ✓ | ✓ | ✓ | ✓ `club.gov.signedOut` | ✓ | ✓ | ✓ | **→ club** (story `:2608` → `CYSkeleton(.detail)`) |
| 56 | 俱乐部报名管理 `pages/club/enroll` | `ClubEnrollmentView` | ✓ | ✗ `:109` list, `:350` detail (`:103` busy OK) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** |
| 57 | 活动运营 `pages/club/event-ops` | `ClubOpsEventView` | ✓ | ✗ `:55` `cy.state.loading` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** |
| 58 | 俱乐部徽章 `pages/club/badges` | `ClubBadgeManagementView` | ✓ | ✗ `:22,80,193` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** |
| 59 | 入会申请 `pages/club/join-requests` | `ClubManagementView(joinRequestsOnly:)` | ✓ | ✗ `:70` (`:200,426` busy OK) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** |
| 60 | 排行 / 结算 `subpackageJourney/pages/report`, `settle` | `JourneyReportHost`, `JourneySettleHost` | ✓ | ✓ `CYLoadingStateView` rows (F2) | ✓ | ✓ `CYStateLayout(.failure)` | ✓ | ✓ | ✓ | ✓ | ✓ | — (settle layout gap is the 02:15 sweep P48, journey lane) |
| 61 | 座位 / 落地页 `subpackageJourney/pages/seats`, `landing` | `JourneySeatsHost` (`JourneyLandingViews`) | ✓ | ✓ F2 | ✓ link expired + action | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 62 | 通行证商城 `subpackageMember/market/passes` | `PassMarketHost` | ✓ | ✗ `PassMarketViews.swift:239` `ProgressView { cy.state.loading }` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine**: `.card` skeleton |
| 63 | 会员 `subpackageMember/market/membership` | `PassMembershipHost` | ✓ | ✗ `:107` `CYLoadingState` as page loader | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine** |
| 64 | 我参与的 `subpackageMember/mycanyu` / 角色卡 | `SessionPlayerJourneyView` (`PlayerJourneyViews`) | ✓ | ✓ list `:329`; ✗ free-explore bundle `:201,261` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ journey** |
| 65 | 我的举报 / 申诉 `subpackageMember/report-mine`, `appeal-mine` | `SquareReportProgressView`, `MemberScoreAppealListView` | ✓ | ✗ `SquareReportProgressView.swift:105` `CYLoadingState`, `MemberScoreAppealListView.swift:130` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine** |
| 66 | 邀请记录 `subpackageMember/myinvite` | `SocialInviteHistoryView` | ✓ | ✗ `:34` (batch 1 #29 too); `:74` load-more OK | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine** |
| 67 | 提现记录 `subpackageMember/tixianjilu` | `WithdrawalHistoryView` | ✓ | ✓ `CYSkeleton` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — (payout stays off) |
| 68 | 漫游记录 `subpackageRoam/history` (signed out) | `MPReviewedPageScreen` | n/a | n/a | n/a | n/a | ✓ | ✓ 登录 action when a sign-in host exists | ✓ | ✓ | ✓ | — |
| 69 | Unknown / bad-id deep link (any page) | `RouteUnavailableState` | n/a | n/a | fixed (F7, 返回) | n/a | ✓ | n/a | ✓ | ✓ | ✓ | — |

## Matrix — batch 3 (publish wizard, invoices, points, orderinfo, coupons / redeem, member market, roam tools, Settings subpages; 36)

Same columns. `busy` = a submit/working indicator inside a form or button (P10, allowed).

| # | Screen (route) | Native file | Ld | Loading | Empty | Err | Off | SO | AX | Dark | i18n | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 70 | 发布活动 `pages/publish/activity` | `SessionActivityPublishingDestination` → `ActivityPublishingWizardView` | ✓ | n/a (form; busy only) | n/a | ✓ validation + retry | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 71 | 简单发布 / 协作 `pages/publish/simple` | `SessionPublishingModesView` → `PublishingModesViews` | ✓ | ✗ `PublishingModesViews.swift:1194` `ProgressView { publishModes.collaborator.loading }`, `:1196` `CYLoadingState()` as the list's page loader | ✓ | ✓ 重试 | ✓ | ✓ | ✓ | ✓ | ✓ | **→ publish**: both → `CYSkeleton(.row, label:)` |
| 72 | 快速发布 (simple page owner) | `QuickPublishSimplePageOwner` | ✓ | ✗ `:42` `HStack { ProgressView(); Text("wp06.publish.loading") }` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ publish**: `CYSkeleton(.formSection, labelText: Text("wp06.publish.loading", tableName:))` |
| 73 | 话题编辑 `pages/publish/fabu`, `topicadd` | `ProjectEditView` | ✓ | ✗ `:609` `ProgressView { cy.state.loading }` section | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ publish**: `.formSection` skeleton on first read only (keep save busy) |
| 74 | 模板引导 `pages/publish/template-intro` | `TemplateAuthoringIntroExperience` | ✓ | ✗ `:147` `ProgressView` with `minHeight: 150` (MP shows skeleton cards) | ✓ | ✓ `CYSectionFailure` + retry | ✓ | ✓ | ✓ | ✓ | ✓ | **→ publish**: `CYSkeleton(.card, labelText: Text("creatorIntro.loading", tableName: "CreatorIntroExamples"))` |
| 75 | 模板编辑 `pages/publish/temp?id` | `SessionOwnedTemplateConfigurationView` | ✓ | ✓ `CYSkeleton` (`:21`) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 76 | 我的发布管理 | `PublishingManagementViews` | ✓ | ✗ `:46` `Section { CYLoadingState() }` page loader; `:218` identity status row is in-section (P10 OK) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ publish** |
| 77 | 发布者身份 | `PublisherIdentityRegistrationView` | ✓ | busy `:136` OK | n/a | ✓ | ✓ | ✓ | ✓ | ✓ | ✗ `:137` `Text(verbatim: zh ? "正在处理，请稍候" : "Processing, please wait")` (not catalog, ignores in-app language) | **→ publish**: catalog key in `PublisherIdentityRegistration` table |
| 78 | 我的发票 `subpackageMember/invoice` | `InvoiceLaunchHistoryView` | ✓ | fixed (F9) | ✓ | ✓ | ✓ | ✓ 微信登录 → 登录 | ✓ | ✓ | ✓ | — |
| 79 | 开票申请 `subpackageMember/invoice-apply` | `InvoiceLaunchApplyView` | ✓ | fixed (F9) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 80 | 发票抬头 + 编辑 `subpackageMember/invoice-titles` | `InvoiceLaunchTitlesView`, `InvoiceLaunchTitleEditor` | ✓ | fixed (F9) | ✓ 暂无抬头 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 81 | 发票详情 | `InvoiceLaunchDetailView` | ✓ | ✓ (`:22` + F9) | n/a | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 82 | 积分明细 `subpackageMember/points-history` | `PassMarketPointsBridge` → `WalletLedgerView(.assetPoints)` | ✓ | ✓ (mine lane moved the wallet ledgers to `CYSkeleton`) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 83 | 订单详情 `subpackageMember/orderinfo` | `SessionOwnedOrderDetailView` → `OrderLifecycleView` | ✓ | ✓ (skeleton now; `:331` is the pay-attempt status) | ✓ | ✓ | ✓ | ✓ sign-in sheet | ✓ | ✓ | ✓ | — |
| 84 | 券码 `subpackageMember/coupon-qr` | `CouponCodeView` | ✓ | ✗ `:120` (review) and `:160` (loading) `ProgressView { couponCode.loading }` | ✓ 二维码未加载 | ✓ 刷新 | ✓ | ✓ | ✓ | ✓ (`:282,286` black logo on a white disc = QR card art, must stay scannable — OK) | ✓ | **→ mine**: `CYSkeleton(.ticket, label: "couponCode.loading")` |
| 85 | 优惠券包 `subpackageMember/coupon-wallet` | `AccountCollectionCouponsView` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — (batch 1 #28 closed) |
| 86 | 渠道兑换 (sheet) | `ChannelRedeemSheet` | ✓ | busy / result `CYLoadingState` (action result, P10 OK) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 87 | 套票兑换结果 `subpackagePass/*` redeem | `BundleRedeemResultView` | ✓ | ✗ `:38` `ProgressView { catalog("bundle.redeem.loading") }` | ✓ | ✓ 重试 | ✓ | ✓ | ✓ | ✓ | ✓ | **→ activity**: `CYSkeleton(.ticket, labelText: Text(verbatim: catalog(...)))` |
| 88 | 通行证详情 `subpackageMember/market/pass` | `PassMarketViews` (detail) | ✓ | ✗ `:683` full-page `ProgressView { cy.state.loading }`; `:801` quote busy OK | ✓ 商品不存在 + 返回 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine**: `.detail` skeleton |
| 89 | 通行证订单 `subpackageMember/market/pass-order` | `PassMarketViews` (order) | ✓ | ✗ `:1097` | ✓ missing-param + 返回 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine**: `.detail` |
| 90 | 礼物 / 兑换码 `subpackageMember/market/gift` | `PassMarketViews` (gift, platform code) | ✓ | busy `:1046,1404` OK | ✓ missing-link | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 91 | 卡库 `subpackageMember/market/library` | `PassMembershipViews` (library) | ✓ | ✗ `:449` `CYLoadingState(messageIdentifier: "passLibrary.loading")` page loader | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine**: `.card` |
| 92 | 纪念日 `subpackageTools/anniversary` | `RoamAnniversaryView` | ✓ | ✗ `RoamPassportToolsViews.swift:259` | ✓ | ✓ | ✓ | ✓ | ⚠ `:381` fixed height (art frame) | ✓ | ✓ | **→ roam**: `.detail` |
| 93 | 月度回顾 `subpackageTools/monthly-recap` | `RoamMonthlyRecapView` | ✓ | ✗ `RoamPassportToolsViews.swift:784` `ProgressView("roam.tools.recap.loading")` | ✓ all-zero month | ✓ | ✓ | ✓ | ⚠ `:758,771,833` fixed heights (share hero art) — check AX5 | ✓ | ✓ | **→ roam**: `.merchantMetric` |
| 94 | 探索导出 `subpackageTools/exploration-export` | `RoamExplorationExportView` | ✓ | ✓ determinate export progress + `CYSkeleton` (`:401`); `:344` preparing is an action | ✓ 无记录 | ✓ | ✓ | ✓ | ✓ AX stack | ✓ | ✓ | — |
| 95 | 参与人信息 `pages/address/address` | `ProfileParticipantsView` | ✓ | ✗ `:246` full-page `ProgressView("participant.form.loadingFirst")`, `:379` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine**: `.row` |
| 96 | 参与人表单 `pages/addressinfo/addressinfo` | `ParticipantFormView` | ✓ | ✗ `:406` first read; `:403,515,552` saving / read-back busy OK | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine**: `.formSection` |
| 97 | 营销消息与优惠券 `pages/shezhi/marketing` (+ 注销 / 隐私 compliance) | `AccountComplianceSheet` (`AccountComplianceViews`) | ✓ | ✗ `:296` first status read is a `ProgressView`; `:942` busy OK; `:1002` is the step indicator | ✓ | ✓ | ✓ own notice | ✓ | ✓ | ✓ | ✓ | **→ mine**: `.formSection` when `status == nil` |
| 98 | 关于 `pages/shezhi/about` | `SettingsAboutView` | ✓ | ✗ `:133` still a spinner (batch 1 #24 remainder) | ✓ | ✓ | ✓ | n/a | ✓ | ✓ | ✓ | **→ mine** |
| 99 | 个人资料 `pages/gerenziliao` | `ProfileEditView` | ✓ | ✗ `:666` first read `Label { profile.edit.loadingFirst } icon: { ProgressView() }`, `:780` `CYLoadingState`; `:754` saving OK | ✓ | ✓ 重新加载 | ✓ | ✓ | ⚠ `:806,935,977` fixed heights (avatar / cover art) | ✓ | ✓ | **→ mine**: `.formSection` on first read |
| 100 | 提示音设置 | `SettingsSupportSections` | ✓ | ✗ `:111` `ProgressView("settingsNative.loading")` | n/a | ✓ 重试 | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine**: `.row` |
| 101 | 协议 / 隐私政策 `pages/agreement` | `SettingsLegalDocumentView` | ✓ | ✗ `:32` `ProgressView("mpd.common.loading").padding(.vertical, 40)` | ✓ missing + unknown | ✓ | ✓ | n/a public | ✓ | ✓ | ✓ | **→ mine**: `.detail` |
| 102 | 订阅消息落地 (any subscribe-message `page`) | `SubscribeMessageTapScreens` | ✓ routes to the owning screen | (owner screen) | (owner) | (owner) | ✓ | ✓ | ✓ | ✓ | ✓ | — (no own states; F7 covers an unbound page) |
| 103 | 漫游护照记录 (server history) | `RoamPassportHistoryView` | ✓ | ✓ `:122,236` are refresh / load-more under the kept list | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 104 | 城市任务历史 | `CityTaskHistoryView` | ✓ | ✓ `CYSkeleton` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 105 | 私信列表 (IM inbox rows) | `IMInboxViews` | ✓ | (host #21) | ✓ | ✓ | ✓ | ✓ | ✓ name stacks at ≥ xxLarge, 44 pt avatar at AX | ✓ | ✓ | — |

## Matrix — batch 4 (deep-link remainder: topic templates, club admin, coop, member deep links, composer, notifications, language, onboarding; 35)

Same columns. `spin` = a `page spinner` gate hit (F10), i.e. a P42 gap the owning lane closes with `CYSkeleton(variant:label:)`.

| # | Screen (route) | Native file | Ld | Loading | Empty | Err | Off | SO | AX | Dark | i18n | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 106 | 话题模板预览 / 详情 `pages/templatedetail/topic-preview`, `topic-detail` | `DiscoveryTopicTemplateDeckHost`, `DiscoveryTopicTemplatePreview` (`DiscoveryTemplateDetailView`) | ✓ | ✓ skeleton (#12 closed) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 107 | 隐私保护 `pages/privacy` | `PrivacyProtectionView` → `SettingsLegalDocumentView` | ✓ | ✗ `SettingsLegalDocumentView.swift:32` (same as #101) | ✓ | ✓ | ✓ | n/a public | ✓ | ✓ | ✓ | **→ mine** (one fix closes #101 + #107) |
| 108 | 注销账号 `pages/deregister` | `AccountComplianceSheet` | ✓ | ✗ first status read `:296` (#97); `:942` is the confirm busy row (P10 OK, gate baselined) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine** (#97) |
| 109 | 报名 `pages/activity/baoming` | `ActivityDetailView` (registration) | ✓ | ✓ (#11 closed) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 110 | 主办方控制台 `pages/activity/official-organizer` | `OfficialOrganizerConsoleView` | ✓ | ✗ spin `:170` full-page `ProgressView` (MP cy-state-shell loading) | ✓ denied + 返回 | ✓ 重试 | ✓ | ⚠ signed-out lands in *denied* + 返回 (no 登录) | ✓ | ✓ | ⚠ `:188` `c.t("重试","Retry")` inline → `cy.state.retry` | **→ activity**: `CYSkeleton(variant: .detail, label:)`; route `unauthorized` to the root sign-in |
| 111 | 俱乐部工作台 `pages/club/workbench` | `clubDetail(tab: .manage)` / `ClubSingleOwnedEntry` → `ClubDirectoryView` (owned list) | ✓ | ✓ F5 (`ClubReadScreen`) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 112 | 创建 / 编辑俱乐部 `pages/club/create`, `edit` | `ClubOperationsWorkspaceView` (`ClubOperationsViews`) | ✓ | ✗ spin `:220` edit read (`:215` create *checking* = busy OK) | ✓ missing-id → `MemberMissingLinkState` 返回 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club**: `.formSection` skeleton |
| 113 | 俱乐部客户 / 客户详情 / 签到详情 `pages/club/customers`, `customer-detail`, `checkin-detail` | `clubRead` → `ClubReadScreen` + `ClubOpsCustomerViews` | ✓ | ✓ F5 | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ⚠ `ClubOpsCustomerViews.swift:32` `locale.pick(back, "Back")` | **→ club**: `Text("action.back")` |
| 114 | 群码 `pages/club/group-code` | `ClubGovernanceCommandForm(.issueGroupCode)` + `ClubGroupCodeSessionStep` | ✓ | ✗ spin `ClubGroupCodeSessionStep.swift:46` sessions list; `ClubGovernanceCommandForm.swift:466` 生成中 in the code slot is the MP placeholder (OK) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ⚠ `ClubGovernanceCommandForm.swift:520` `locale.pick("上一步","Back")` | **→ club** |
| 115 | 俱乐部资金 / 收款人 (owner funds, payout receiver) | `ClubPersonalFundsStagesSection`, `ClubOwnerFundsView`, `ClubPayoutReceiverView` | ✓ | ✗ spin `ClubPersonalFundsStagesSection.swift:17`, `ClubOwnerFundsView.swift:226`, `ClubPayoutReceiverView.swift:75` (`Section { CYLoadingState() }`) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** (money switches unchanged; states only) |
| 116 | 群投票 / 投票结果 (polls) | `GroupPollViews`, `GroupPollOriginalResultView` | ✓ | ✗ spin `GroupPollOriginalResultView.swift:179` `loadingBlock` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club**: `loadingBlock` → `CYSkeleton(variant: .row, label: key)` (one helper) |
| 117 | 话题目录 / 话题首页 `pages/topic/catalog`, `pages/topic/index` | `SessionTopicDetailView` → `TopicDetailView` | ✓ | ✓ skeleton | ✓ | ✓ | ✓ | ✓ guest login sheet | ✓ | ✓ | ✓ | ⚠ minor **→ publish**: `PlatformConsumerSessionOwner.swift:51` configuration-unavailable `ContentUnavailableView` has no action (only when the content endpoint is unconfigured) |
| 118 | 会员模板详情 `pages/templatedetail/templatedetail` | `SessionOwnedMemberTemplateDetailView` | ✓ | ✗ spin `MemberTemplateDetailView.swift:35` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ publish**: `.detail` |
| 119 | 合作分润 `pages/coop/finance` | `CoopFinanceProfitView` | ✓ | ✓ `CYSkeleton` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 120 | 合作列表 `pages/coop/list` | `CooperationBrowserView` | ✓ | ✗ spin `CooperationComponents.swift:97` (shared coop loader, list + detail) | ✓ | ✓ `CooperationIssueView` retry + sign-in | ✓ | ✓ | ✓ | ✓ | ✓ | **→ activity**: one line in `CooperationComponents` covers list + detail |
| 121 | 合作邀请详情 `pages/coop/invite-detail` | `CooperationInviteDetailView` | ✓ | ✓ (read via #120 loader; `:329` read-receipt status is in-row) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✗ `:324,330,334,339,341` five `locale.pick(zh, en)` strings (not catalog, ignore in-app language) | **→ activity** |
| 122 | 发起合作 `pages/coop/invite` | `CoopFlowNewInvitationView` (`CooperationContextualViews`) | ✓ | ✓ `CYSkeleton` `:200` | ✓ | ✓ 重试 | ✓ | ✓ | ✓ AX full-width retry | ✓ | ✗ `:177–240` eight `locale.pick` strings incl. the skeleton label | **→ activity** |
| 123 | 结算明细 `pages/coop/settlement-detail`, `pages/topic/settlement` | `CoopSettlementDetailRoute` | ✓ | ✓ `CYSkeleton` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — (hidden with the merchant center in Release) |
| 124 | 我的订单 `subpackageMember/order` | `SessionOwnedOrdersView` → `ProfileOrdersView` | ✓ | ✓ (#30) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 125 | 报名信息 `subpackageMember/signup*` | `SessionTicketWalletHost` → `TicketWalletView` | ✓ | ✓ (#19) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 126 | 参与详情 / 角色卡 `subpackageMember/mycanyuinfo`, `character` | `SessionParticipationDetailHost`, `CharacterCardReadbackView` | ✓ | ✗ spin `CharacterCardReadbackView.swift:19` `CYLoadingState` page loader | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ journey**: `.card` |
| 127 | 自由探索 `subpackageMember/free-explore` | `FreeExploreBundleLaunchView` | ✓ | ✗ spin `:62` (`CYLoadingState`), `:89` | ✓ stale + empty | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ journey** (= #64 free-explore bundle) |
| 128 | 投诉 `subpackageMember/complaint` | `ProfileComplaintDeepLinkScreen` | ✓ | ✗ spin `ProfileComplaintPreparationView.swift:109` | ✓ | ✓ | ✓ | ✓ 登录 | ✓ | ✓ | ✓ | **→ mine** |
| 129 | 定向赛成绩 `subpackageMember/orient-score` | `OrientScoreDeepLinkScreen` | ✓ | ✗ spin `OrientScoreView.swift:145` (`minHeight: 240`) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine** |
| 130 | 举报详情 `subpackageMember/report-detail` | `MemberReportProgressDeepLinkScreen` | ✓ | ✗ spin `MemberReportProgressDetailView.swift:299` page state; `:111` appeal busy section | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ (`copy("report.…")` is a catalog lookup) | **→ mine** |
| 131 | 优惠券 (player scope) `subpackageMember/coupon` | `SessionCouponManagementView` → `CouponManagementView` | ✓ | ✗ spin `CouponManagementView.swift:90,271,488` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine** (merchant scope stays gated) |
| 132 | 提现 `subpackageMember/tixian` | `WithdrawalSupportLandingView` | ✓ | ✓ `CYSkeleton` | n/a | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — (payout off) |
| 133 | 用户主页 `pages/userinfo` | `R9MerchantAwareProfileHost` → `SocialPublicProfileView` | ✓ | ✓ (#15, F4) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 134 | 附近队伍 `subpackageRoam/nearby` | `SessionRoamNearbyTeamsView` → `NearbyTeamsView` | ✓ | ✓ (#14) | ✓ | ✓ | ✓ | ✓ 去登录 | ✓ | ✓ | ✓ | — |
| 135 | 广场发帖 + 草稿 (composer) | `SquareCloudComposerView` | ✓ | ✗ spin `:249` drafts page | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ activity**: `.row` |
| 136 | 通知权限 (nudge) | `NativeNotificationPermissionNudgeView` | ✓ | n/a | n/a | ✓ issue line | ✓ | n/a | ✓ | ✓ | ✓ | — |
| 137 | 通知送达记录 (delivery log) | `NativeNotificationDeliveryLogView` | ✓ | ✗ spin `:53`, `:63` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ nav** |
| 138 | 语言 (Settings) | `LanguageSwitcher` | ✓ | n/a | n/a | n/a | ✓ | n/a | ✓ 44 pt globe | ✓ | ✓ (English / 简体中文 verbatim are endonyms, correct) | — |
| 139 | 频道引导 (club channel onboarding) | `NativeChannelOnboardingView` | ✓ | ✓ (flow-owned) | ✓ | ⚠ expired `ContentUnavailableView` `:119` has no action (dead end) | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club**: add 返回 / 刷新 action |
| 140 | 欢迎 / 首次引导 | `WelcomeView` | ✓ | n/a | ✓ | ✓ | ✓ | ✓ sign-in is the page | ✓ | ✓ | ✓ | — (level A) |

## Matrix — batch 5 (friends, club channels + team chat, workshop library, follow list, sheets, discovery, roam/journey tools, story, MPGap mounts; 35)

Same columns. `spin` = `page spinner` gate hit (F10). `dead` = state view with no action (→ F11 `RouteUnavailableState(title:)`
for "unavailable", or the real next step for "empty"). Channel and friend pages are reached only from a signed-in club / Me
context; a 401 there invalidates the session (`accessInvalidated` → Welcome), so SO is ✓ session-gated.

| # | Screen (route) | Native file | Ld | Loading | Empty | Err | Off | SO | AX | Dark | i18n | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 141 | 好友 Friends home | `NativeFriendHomeView` | ✓ | ✗ spin `:69` | ✓ | ✗ issue `ContentUnavailableView` `:76` has no 重试 (retry buttons only exist for a pending write) | ✓ | ✓ session-gated | ✓ AX stacks rows | ✓ | ✓ | **→ mine**: `CYSkeleton(variant: .row, label: "cloud31.loading.friends")`; add `actions: { Button("cy.state.retry") { Task { await flow.load() } } }` |
| 142 | 好友目录 / 搜索 | `NativeFriendDirectoryView` | ✓ | ✗ spin `:58` (`:309` load-more OK once rows exist) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine** |
| 143 | 选择好友 (picker sheet) | `NativeFriendPickerView` | ✓ | ✗ spin `:29` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine** |
| 144 | 待处理删除 (friend removal recovery) | `NativeFriendRemovalView` | ✓ | ✗ spin `:34` | ⚠ `:51` 没有待处理 — no action (acceptable: confirmation state; 返回 is the nav back) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine** |
| 145 | 好友备注 / 分组 (metadata) | `NativeFriendMetadataView` | ✓ | ✗ spin `:53` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine** |
| 146 | 好友进度卡 | `NativeFriendProgressCardView` | ✓ | ✗ spin `:15` (`case .loading` in a chip slot: use a redacted chip) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine** |
| 147 | 邀请好友入队 | `NativeFriendTeamInviteEntry` | ✓ | ✗ spin `:25` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ activity** (team) |
| 148 | 频道打卡 (channel check-in) | `NativeChannelCheckinView` | ✓ | ✗ spin `:14` (full page), `:162`, `:209` | ✓ | ✗ dead `:12`, `:32` *unavailable*; `:134,206,212` | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club**: F11 for `d7.checkin.unavailable`; `CYSkeleton(.row, label: "d7.channelActivity.loading")` |
| 149 | 频道历史 | `NativeChannelHistoryView` | ✓ | ✗ spin `:124`, `:128` | ✓ | ✓ (`:52` empty, fine) | ✓ | ✓ 401 → `accessInvalidated` | ✓ | ✓ | ✓ | **→ club** |
| 150 | 接龙 (channel chain) | `NativeChannelChainView` | ✓ | ✗ spin `:15`, `:199` | ✓ | ✗ dead `:13` *unavailable*; `:41,103,128` | ✓ | ✓ | ✓ (`:274` 40 pt avatar, not text) | ✓ | ✓ | **→ club**: F11 |
| 151 | 进度隐私 | `NativeChannelProgressPrivacyView` | ✓ | ✗ spin `:21`, `:208` | ✓ | ✗ dead `:17` *unavailable* | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club**: F11 |
| 152 | 频道欢迎 | `NativeChannelWelcomeView` | ✓ | ✗ spin `:141` (`NativeChannelWelcomeLoading`, one helper) | ✓ | ✗ dead `:17` *unavailable*, `:74` | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club**: F11; helper → `CYSkeleton(.row, label: "cy.state.loading")` |
| 153 | 进度榜 | `NativeChannelProgressBoardView` | ✓ | ✗ spin `:316` | ⚠ `:107,117` no action | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** |
| 154 | 消息搜索 | `NativeChannelMessageSearchView` | ✓ | ✗ spin `:111` | ⚠ `:107` no-results without the P41 query/tip | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club**: P41 (quote the query, "Search again") |
| 155 | 置顶消息 | `NativeChannelMessagePinsView` | ✓ | ✗ spin `:109` | ✓ (`:113` "no pins" needs no action) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** |
| 156 | 消息修订记录 | `NativeChannelMessageRevisionView` | ✓ | ✗ spin `:38` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** |
| 157 | 频道管理 / 权限 | `NativeChannelManagementViews`, `NativeChannelManagementPermissionsView` | ✓ | ✗ spin `:45` (`ncmLoading()`, 3 callers — one-line fix) | ⚠ `:95` no channels, no 创建 action; `:754` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** |
| 158 | 通知会话 | `NativeChannelNotificationConversationView` | ✓ | ✗ spin `:25` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** |
| 159 | 俱乐部频道 / 队伍聊天 (team chat) | `ClubChannelMessagingView` | ✓ | ✗ spin `:1324` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✗ 76 inline `copy("zh", "en")` strings (`:187…`), incl. the loading label; not in the catalog, ignore the in-app language | **→ club**: move to catalog keys when next touched |
| 160 | 已购工坊包 | `WorkshopPurchasedLibraryView` | ✓ | ✗ spin `:42`, `:104` | ⚠ `:209` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ publish** |
| 161 | 我的工坊包 | `WorkshopOwnedLibraryView` | ✓ | ✗ spin `:55`, `:134` | ✓ | ✗ dead `:34` `unavailable.title` (no action) | ✓ | ✓ | ✓ | ✓ | ✓ | **→ publish**: F11 with `Text("unavailable.title", tableName: …)` |
| 162 | 工坊商店 | `WorkshopCommerceView` | ✓ | ✗ spin `:243` | ✗ dead `:24` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ publish** (digital goods: Release state stays gated, states only) |
| 163 | 授权库 | `WorkshopLicenseLibraryView` | ✓ | ✗ spin `:65` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ publish** |
| 164 | 关注 / 粉丝 `pages/member/follow` | `ProfileFollowListView` | ✓ | ✗ spin `:67` | ✓ `:69` | ✗ dead `:29` not configured | ✓ | ✓ | ✓ (48 pt avatar) | ✓ | ⚠ `:58` `locale.pick("互相关注","Mutual")…` | **→ mine**: F11; catalog keys |
| 165 | 票夹 (pass sheet) | `TicketPassSheet` | ✓ | ✗ spin `:93` | ✓ | ✓ | ✓ | ✓ 登录 | ✓ | ✓ | ⚠ 19 `c.t(zh, en)` inline (`:55` nav title) | **→ mine** |
| 166 | 报名表单 (registration sheet) | `RegistrationSheetView` | ✓ | ✗ spin `:271` | ✓ `:595` no tickets (no action, acceptable: sheet has 关闭), `:899` | ✓ | ✓ | ✓ | ✓ (`:421` 72 pt cover slot) | ✓ | ⚠ 32 `copy.t(zh, en)` inline (`:451…`); `%lld 岁` is in the catalog (en "Age %lld") ✓ | **→ activity** |
| 167 | 创建队伍 | `TeamCreateView` | ✓ | ✗ spin `:20` (`team.loading`) | n/a form | ✓ `TeamNotice` | ✓ | ✓ | ✓ | ✓ | ✓ | **→ activity**: `.formSection` skeleton |
| 168 | 发现 Discovery home | `DiscoveryHomeView` | ✓ | ✗ spin `:40`, `:95` | ⚠ `:47` empty games, no action | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ home**: `:24` not configured → F11 |
| 169 | 搜索地图详情 | `SearchMapDetailViews` | ✓ | ✗ spin `:23` (full page `ProgressView("searchMap.loading")`), `:101` | ✓ | ✓ `SearchMapIssue` retry | ✓ | ✓ | ✓ | ✓ | ✓ | **→ home**: `.detail` |
| 170 | 官方路线 (roam map routes) | `RoamMapHomeRoutes` | ✓ | ✗ spin `:22`, `:106` | ✓ `:132` no stops (fine) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ roam**: `.routeTimeline` |
| 171 | 自由探索地图 | `NativeFreeExploreMapView` | ✓ | ✗ spin `:281`, `:527` | ⚠ `:285,291` | ✓ | ✓ | ✓ | ✓ | ✓ (`:215` white glyph on a tinted pin, OK both modes) | ✓ | **→ journey** (level A map) |
| 172 | 城市定向 队伍大厅 | `CityOrientationTeamLobbyView` | ✓ | ✗ spin `:67`, `:232` | ✓ | ✓ | ✓ | ✓ 登录 | ✓ | ✓ | ✓ | **→ journey** |
| 173 | NPC 对话 | `NPCChatDataView` | ✓ | ✗ spin `:146`, `:285` | ✓ | ✓ | ✓ | ✓ | ✓ (40 pt avatar) | ✓ | ✓ | **→ journey** |
| 174 | 话题浏览 | `TopicBrowserView` | ✓ | ✗ spin `:36` | ⚠ `:39` empty, no action | ✓ `TopicIssueView` | ✓ | ✓ | ✓ | ✓ | ✓ | **→ publish** |
| 175 | 我的帖子 / 收藏 `pages/mylike` | `SquareMineListView` (`CommunityTrustPlayerViews`) | ✓ | ✗ spin `:241` (`:83` merchant sheet, skipped) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ activity** |
| 176 | 官方活动 报名 / 队伍二维码 / 队伍轨迹 / 队长操作 | `PlayerGapViews` sections | ✓ | ✗ spin `:271`, `:651` (`:109` = signup busy, P10 OK) | ⚠ `:494` player code unavailable (MP cy-empty, OK), `:614` | ✓ | ✓ | ✓ | ✓ | ✓ | ⚠ `:120–160` six `copy.t(zh, en)` | **→ activity** |
| 177 | 漫游护照 intro / 队长验票 | `PlayerParityBViews` | ✓ | ✗ spin `:160`, `:268`, `:459` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ roam** (`:160` passport) / **→ journey** (`:459` ticket scan) |
| 178 | 创作者维护工单 | `CreatorMaintenanceViews` | ✓ | ✗ spin `:168`, `:195`, `:334` | ⚠ `:198` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ publish** |
| 179 | 章节剧情 (story) | `ChapterStoryView` | ✓ | ✗ spin `:438` (still open from #55) | ⚠ `:313` (story flow on hold) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ journey** (story flow on hold; loader only) |
| 180 | MPGap mounts: club / member / play-roam / account-publish | `App/MPGap/**` | ✓ | ✗ spin `ClubGapRemainingViews.swift:65`, `AccountPublishGapViews.swift:220`; rest ✓ | ⚠ no-action empties `ClubGapManageExtensions:83,86`, `ClubGapReferenceSettlementView:34`, `MemberRound4Views:42`, `OrientScoreGapViews:35`, `PlayRoamRound2Views:186`, `PlayToolsAndLeadSheetView:497`, `RoamSessionToolsSheetView:83` | ✓ | ✓ | ✓ | ✓ (fixed frames are image/avatar slots) | ⚠ `AccountPublishGapRemainingViews.swift:44,63` black scrim / white stroke over a photo (OK over art) | ✓ all 6 interpolated CJK keys have en (e.g. `队长 %@` → "Leader: %@") | **→ club / mine / roam / publish** by folder |

Account security (phone change, linked accounts) is Settings → `SettingsAccountEntries`, already row #97/#108; no new screen.

## Matrix — batch 6 (channel remainder, IM, NPC chat, games, Me sections, publish tools, workshop; 31)

Offline = root `.sessionOfflineBanner` (all pushed from a tab), signed-out = issue views → root sign-in, unless noted.
"changed" = the "页面内容已变化，请返回后重新打开 / Go back and reopen" state, see **H1 hand-off** below the table.

| # | Screen (route) | Native file | Ld | Loading | Empty | Err | Off | SO | AX | Dark | i18n | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 181 | 频道审计记录 | `NativeChannelAuditEntry` | ✓ | ✗ spin `:55` | ✓ info empty (`:53`, nothing to do) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** `CYSkeleton(.row, label: "cy.state.loading")` |
| 182 | 频道禁言 / 管理记录 | `NativeChannelModerationEntry` | ✓ | ✗ spin `:129` (full page) | ✓ `:110` history empty (info) | ✓ retry | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** |
| 183 | 消息上下文 (locate original) | `NativeChannelMessageContextView` | ✓ | ✗ spin `:83` | ✓ | ✓ `:63` | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** `.conversation` (F12) |
| 184 | 频道聊天 (entry) | `NativeChannelMessageEntry` | ✓ | ✗ spin `:21`, `:28` (`source.required` = 正在加载频道消息…) | ✗ `:32` `d7.channelChat.unavailable` no action | ✓ recovery view | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** `.conversation` (F12); `:32` → F11 `RouteUnavailableState(identifier:title:)` |
| 185 | 频道聊天 (host destination, mentions) | `NativeChannelMessageHostDestination` | ✓ | ✗ spin `:41` | ✗ `:55` `mentionsUnavailable` no action | ✓ `:47` 重试 | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** F12 + F11 |
| 186 | 我的频道状态 | `NativeChannelPersonalStateEntry` | ✓ | ✗ spin `:74` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** |
| 187 | 我的进度记录 | `NativeChannelProgressOwnHistoryView` | ✓ | ✗ spin `:67` | ⚠ `:28`, `:33` no action (unavailable → F11) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** |
| 188 | 好友频道来源 | `NativeFriendChannelSourceEntry` | ✓ | ✗ `CYLoadingState()` `:65` as the page loader (no words) | ✗ `:66` load failure and `:67` invite expired are plain `Text` rows, no action | ✓ `:105` | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine** (friends): skeleton + `CYStateLayout` with 重试 / 返回 |
| 189 | 频道通知会话 | `NativeChannelNotificationConversationView` | ✓ | ✗ spin `:25` (`isBusy` = first load) | ✓ `:90` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** `.conversation` (F12) |
| 190 | 私信撰写 / 语音 | `IMVoiceViews` | ✓ | ✗ spin `:271` | ✗ `:33`, `:85`, `:110`, `:268` `*.unavailable` no action | ✓ `:147` | ✓ | ✓ | ✓ | ✓ | ✓ | **→ nav** (Messages): F11 ×4, `.conversation` loader |
| 191 | 私信合作邀请条 | `IMCoopInviteStripView` | ✓ | ✗ spin `:70` | n/a (strip hides) | ✓ | ✓ | ✓ `:194` | ✓ | ✓ | ⚠ 18 inline `copy(zh, en)` (`ChannelCopy`) | **→ nav** |
| 192 | 举报成员 (sheet) | `CommunityMemberReportSheet` | ✓ | ✗ spin `:141` | ✓ result `ContentUnavailableView` | ✓ `:147` | ✓ | ✓ `:271` | ✓ | ✓ | ✓ | **→ activity** |
| 193 | NPC 聊天数据 | `NPCChatDataView` | ✓ | ✗ spin `:146`; `:285` = delete busy (P10, now exempt, F13) | ✓ `:179` inbox / `:181` search no-match (P41) | ✓ `:197–202` | ✓ | ✓ | ✓ | ✓ | ✓ | **→ journey** `.conversation` (F12) |
| 194 | 城市定向 提示 (sheet) | `CityOrientationHintSheet` | ✓ | ✗ spin `:33` | ✓ | ✓ `:51` | ✓ | ✓ | ✓ | ✓ | ✓ | **→ roam** |
| 195 | 隐藏场景 game kit | `NativeR2/Games/NativeGameKitsB` | ✓ | ✗ `:138` spinner `minHeight: 200` | ✗ `:144` `scenePending` no action | ✓ `:134` | ✓ | ✓ | ✓ | ✓ (white over the game's dark stage, level A) | ✓ | **→ journey** |
| 196 | 3D 徽章 | `ObjectBadgeWallParityViews` | ✓ | ✗ `:395` full-page spinner | ✓ | ✓ `:416` | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine** `CYSkeleton(.detail, label: "badge3d.loading")` |
| 197 | 订单中心 | `OrderCenterEntryView` | ✓ | ✗ `:91` | ✓ | ✓ 重试 `:94` | ✓ | ✓ `:35` | ✓ | ✓ | ✓ | **→ mine** |
| 198 | 成长 (Me section) | `ProfileSelfGrowthSection` | ✓ | ✗ `:40` spinner `minHeight: 88` | ✓ | ✓ | ✓ | ✓ | ✓ (`minHeight: 44` = tap targets) | ✓ | ✓ | **→ mine** |
| 199 | 每周积分 (Me section) | `ProfileWeeklyPointsSection` | ✓ | ✗ `:107` | ⚠ `:111` unavailable, `:126` changed: no action | ✓ `:135` | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine** |
| 200 | 项目编辑 NPC 节点 | `ProjectEditFlowParity` | ✓ | ✗ `:149` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ (`:174` white on brand symbol) | ✓ | **→ publish** |
| 201 | 已报名章节 | `RoamEnrolledChaptersView` | ✓ | ✗ `:179` | ✗ `:16`, `:26`, `:141` changed, no action | ✓ `:147` | ✓ | ✓ | ✓ | ✓ | ✓ | **→ roam** |
| 202 | 海报扫码 | `RoamPosterScanView` | ✓ | P10 ✓ (`:31` busy scan phase words; gate hit stays baselined) | n/a | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 203 | 广场治理 (my notices / enforcements) | `SquareGovernanceViews` | ✓ | ✗ `:39` | ✓ info empties `:105`, `:124` | ✓ `:52` | ✓ | ✓ | ✓ | ✓ | ✓ | **→ activity** |
| 204 | 广场举报 (sheet) | `SquareReportView` | ✓ | ✗ `:48` one `busy` flag for first read and submit | n/a | ✓ `:94` | ✓ | ✓ `:309` | ✓ (`:75` TextEditor `minHeight` OK) | ✓ | ✓ | **→ activity**: skeleton for the first read, `CYBusyLabel` on 提交 |
| 205 | 队伍定向排名 | `TeamOrientBoardView` | ✓ | ✗ `:41` | ⚠ `:90` `verbatimTitle` | ✓ `:56` | ✓ | ✓ | ✓ | ✓ | ⚠ 16 inline `c.t(zh, en)` | **→ activity** |
| 206 | 我的模板 shelf | `TemplateAuthoringMineView` | ✓ | ✗ `:266` | ✓ `:346–396` | ✓ `:268` | ✓ | ✓ | ✓ (`:433` cover slot 120) | ✓ | ✓ | **→ publish** |
| 207 | 模板热点放置 | `TemplateHotspotPlacementView` | ✓ | ✗ `:190` spinner `minHeight: 200` | n/a | ✓ `:161` | ✓ | ✓ | ✓ | ✓ (`:180` white pin over the image) | ✓ | **→ publish** |
| 208 | 票夹 队伍 | `TicketWalletTeamView` | ✓ | ✗ `:195` | ✗ `:70`, `:178` changed no action; ✓ `:234` members empty | ✓ `:187` | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine** |
| 209 | 收益概览 (wallet) | `WalletEarningsOverview` | ✓ | ✗ `:63` | n/a | ✓ `:75` | ✓ | ✓ `.signedOut` case | ✓ | ✓ | ✓ | **→ mine** `CYSkeleton(.merchantMetric, labelText: Text("wallet.earnings.stages.loading", tableName: "WalletEarningsOverview"))` |
| 210 | 工坊包 (owned package) | `WorkshopOwnedPackageView` | ✓ | ✗ `:22` | n/a | ✓ `:27` | ✓ | ✓ | ✓ | ✓ | ✓ | **→ publish** `labelText: packageText("loading")` |
| 211 | 工坊付费文本 | `WorkshopPaidInstalledTextView` | ✓ | ✗ `:57` `CYLoadingState()` | n/a | ✓ `:98` | ✓ | ✓ | ✓ | ✓ | ✓ | **→ publish** |

**H1 hand-off — "changed, go back and reopen" is a dead end (39 sites, 37 player).** The copy tells the player to go
back (`social.changed` 页面内容已变化，请返回后重新打开) but the state has no Back button. One-line fix per site, same
words and identifier: `RouteUnavailableState(identifier: "<id>", title: Text("<key>.changed"))` (F11: 返回 / Back when
pushed or presented). Sites by area:
- **→ roam:** `RoamOfficialTasksView:13,15,28,157`, `PlayerGapViews:234` (`roam.tasks.changed`), `RoamItemDetailView:117,126,134,142,150`,
  `RoamHomeTabsView:331,373`, `RoamBrowserView:229`, `SessionRoamCouponWalletView:38` (`roamEvent.changed`),
  `RoamBadgeWallDestination:16,26,49`, `RoamCreatedStampView:99`, `RoamStampCameraView:181`, `NativeStampCaptureView:63`, `RoamEnrolledChaptersView:16,26,141`.
- **→ mine:** `ProfileFollowListView:124`, `ProfileWeeklyPointsSection:126`, `SessionObjectCardsView:54`, `SessionWalletCommerceView:149,170`, `TicketWalletTeamView:70,178`.
- **→ activity:** `ActivityDetailView:293,310`. **→ club:** `ClubTerminalSessionView:272`. **→ journey:** `ExploreCompletionView:84,106`. **→ home:** `SearchMapExplorerView:198,227` (`mapLayers.changed`).
- Merchant (`MerchantAcceptedProjectView:103`, `MerchantProjectsView:189`): skipped.

## Matrix — batch 7 (`page spinner` files with no row: activity list, pass bundles, city rules, club tools, creator outcome, discovery; 30)

Offline = root `.sessionOfflineBanner`, signed-out = issue views → root sign-in, unless noted. "inline" = bilingual
`copy(zh, en)` / `W8Text.t` / `PlayerCapabilityCopy.text` strings (en/zh both present, outside the catalog; i18n lane).
`CloseW5dStateView` (`CloseW5dPageState.swift:57`) has a spinner loader but only merchant screens use it
(`MerchantOperationsViews`, `MerchantEngagementViews`): skipped.

| # | Screen (route) | Native file | Ld | Loading | Empty | Err | Off | SO | AX | Dark | i18n | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 212 | 活动列表 Activity browser | `ActivityBrowserView` | ✓ | ✗ `:28` `ProgressView("activity.loading")` | ✓ `:40` | ✓ `:35` retry | ✓ | ✓ | ✓ | ✓ | ✓ | **→ activity** `CYSkeleton(.card, label: "activity.loading")` |
| 213 | 活动模板选择 | `ActivityTemplateSelectionView` | ✓ | ✗ `:121` | ✓ `:136` | ✓ `:130` | ✓ | ✓ | ✓ | ✓ | ✓ | **→ activity** `labelText: Text("status.loading", tableName: "ActivityTemplateSelection")` |
| 214 | 提现到银行卡 | `BankWithdrawalView` | ✓ | ⚠ `:283` `busy` section after 准备提现 is a busy state with page words (`wallet.loading`) | n/a | ⚠ `issueLine` `:287`, no retry button | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine** `CYBusyLabel` on the 准备 button instead of the section, retry on the issue line |
| 215 | 套票取消 | `BundleCancelView` | ✓ | ✗ `:121` `loading(_:)` section spinner | n/a | ⚠ `:81` danger note + 返回, no retry | ✓ | ✓ | ✓ | ✓ | ⚠ inline `phrase(zh, en)` | **→ activity** |
| 216 | 套票中心 hub / order status / voucher / quote / cancel / review / appeal | `BundleCommerceMount` (`BundleCommerceStatus`) | ✓ | fixed (F14) | ✓ `:265` | ✓ retry on error/offline | ✓ `.offline` phase | ✓ `.permission` | ✓ | ✓ | ⚠ inline `ChannelCopy.text` | — |
| 217 | 套票换商家 | `BundleExitSwapView` | ✓ | ✗ `:120` | ✓ `:124` + 刷新 | ✓ `:151` + refreshable | ✓ | ✓ | ✓ | ✓ | ⚠ inline `PlayerCapabilityCopy.text` | **→ activity** |
| 218 | 套票支付结果 | `BundlePayResultView` | ✓ | P10 ✓ `:127` processing row (`CYLoadingState`, a state, not a page load; gate hit stays baselined) | n/a | ✓ 重试 + 返回套餐 | ✓ | ✓ | ✓ | ✓ | ⚠ inline `copy.t` | — |
| 219 | 套票评价 compose | `BundleReviewComposeView` | ✓ | ✗ `:20` | ✓ `:25` not open | ⚠ `:30` no action | ✓ | ✓ | ✓ | ✓ | ⚠ inline `W8Text.t` (`:20` loading words too) | **→ activity** |
| 220 | 套票评价列表 | `BundleReviewListView` | ✓ | ✗ `:12` `CYLoadingState()` as the page loader (no words) | ✓ `:33` | ✓ `:28` | ✓ | ✓ | ✓ | ✓ | ⚠ inline `W8Text.t` | **→ activity** `CYSkeleton(.row)` |
| 221 | 套票货架 Bundle shelf | `BundleShelfView` | ✓ | ✗ `:16` | ✓ `:42` | ✓ `:36` | ✓ | ✓ | ✓ | ✓ | ✓ (`:107,109` from/起 verbatim, ordered by language — OK) | **→ activity** `CYSkeleton(.card, labelText: text("shelf.loading"))` |
| 222 | 套票券码 Bundle voucher | `BundleVoucherView` | ✓ | ✗ `:17` | ✓ `:23` | ✓ `:41` | ✓ | ✓ | ✓ | ✓ | ✓ | **→ activity** `.ticket` skeleton |
| 223 | 城市公平性 | `CityFairnessView` | ✓ | ✗ `:99` `loadingBlock` | ✓ `:67–88` | ✗ `:63` `fairness.blocked` failure, no retry | ✓ | ✓ | ✓ | ✓ | ✓ | **→ journey** |
| 224 | 城市玩家规则 | `CityPlayerRulesView` | ✓ | ✗ `:66` | n/a | ✗ `:68` non-ready phase is a warning `CYNoteBanner`, no retry | ✓ | ✓ | ✓ | ✓ | ✓ | **→ journey** banner → `CYStateLayout` with 重试 |
| 225 | 俱乐部场次日历 | `ClubCalendarSessionRows` | ✓ | ✗ `:73` | ✓ | ⚠ `:75` failure is a plain `Text`, no retry in the row | ✓ | ✓ | ✓ (`:69` 44 pt targets) | ✓ | ✓ | **→ club** |
| 226 | 俱乐部规则 / 运营时间 | `ClubContextualViews` | ✓ | P10 ⚠ `:102` `busy` row while the preview is prepared, uses page words `club.loading` | n/a | ⚠ `:96` `context.ops.readFailed` label, no button | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** `CYBusyLabel` on 预览 |
| 227 | 俱乐部版本分享 | `ClubEditionsShareSection` | ✓ | ✗ `:26` (in a disclosure, level C) | ✓ `ClubEditionEmptyReasonView` + reload | ✓ `:29` 重新加载 | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** `CYSkeleton(.row)` |
| 228 | 俱乐部活动日历 | `ClubEventCalendarView` | ✓ | ✗ `:95` `CYLoadingState(messageIdentifier:)` as the page loader | ✓ `:259` | ✓ `:101` | ✓ | ✓ | ✓ | ✓ (`:220` white on the selected-day accent — OK) | ✓ | **→ club** |
| 229 | 分账收款人 (FE reference) | `ClubFEReferenceSettlementHost` | ✓ | ✗ `:89` `Section { CYLoadingState() }` | ✓ | ✓ `:96` | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** |
| 230 | 邀约反馈 + 详情 | `ClubInvitationFeedbackView` | ✓ | ✗ `:233`, `:355` `CYLoadingState("club.loading")` | ✓ `:237–244` | ✓ `:263`, `:360` | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** |
| 231 | 通知受众 (notify form section) | `ClubNotificationAudienceView` | ✓ | ✗ `:139` (form section, level C) | n/a | ✓ `:179` 重试 | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** `CYSkeleton(.row, label: "club.loading")` |
| 232 | 参与趋势 (section) | `ClubParticipationTrendSection` | ✓ | ✗ `:91` | ✓ | ✓ `:101` | ✓ | ✓ | ✓ (`:102` 44 pt) | ✓ | ✓ | **→ club** |
| 233 | 帖子讨论 panel | `ClubPostDiscussion` | ✓ | ✗ `:105` | ⚠ `:110` plain `Text("club.community.noComments")` (inline panel, OK) | ✓ `:108` | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** `.conversation` skeleton (F12) |
| 234 | 俱乐部发起项目 | `ClubProjectLaunchView` | ✓ | ✗ `:152` `launchLoading` | n/a | ✓ `:166` 重试 | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** |
| 235 | 俱乐部公开活动 | `ClubPublicActivityListView` | ✓ | ✗ `:256` `activityLoading` | ✓ `:108` | ✓ `:290` retry | ✓ | ✓ `:196`, `:285` 登录 | ✓ | ✓ | ✓ | **→ club** |
| 236 | 俱乐部快速开场 | `ClubSessionQuickStartView` | ✓ | ✗ `:198` | ✓ `:212` | ✓ `:204` | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** |
| 237 | 俱乐部编辑资料 facts | `ClubTabParityViews` (`ClubEditFactsSection`) | ✓ | ✗ `:182` | ✓ `ClubTabEmptyState` (MP shows title only; create action in the row above — OK) | ✓ 重新加载 | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** |
| 238 | 俱乐部终局场次 | `ClubTerminalSessionView` | ✓ | ✗ `:265` | ✓ `:276` (info) | ✗ `:269` failure `ContentUnavailableView` with no retry | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** add 重试 to `:269`; `:272` changed is H1 |
| 239 | 主题导演 (club topic director) | `ClubTopicDirectorMount` | ✓ | ✗ `:73` | ✓ `:84` | ✓ `:96`, `:106` | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** |
| 240 | 创作者 赛后结果 | `CreatorPostGameOutcomeView` | ✓ | ✗ `:39` (`social.loading`) | n/a | ✓ `CreatorStudioIssueView` + retry | ✓ | ✓ | ✓ | ✓ | ✓ | **→ publish** `CYSkeleton(.merchantMetric)` |
| 241 | 发现 模板浏览 | `DiscoveryTemplateBrowserView` + `+Port` (`DiscoveryTemplateSyncingRow`) | ✓ | ✗ `:348` and `+Port:72` (first load; the sync line on refresh is ✓) | ✓ `:261`, `:322` P41 no results; `:277`, `:338` + 刷新 | ✓ `:74` access retry | ✓ | ✓ | ✓ | ✓ | ⚠ `:263`, `:324` `locale.pick(tag.zh, tag.en)` (data tags, OK) | **→ publish** `DiscoveryTemplateSyncingRow` else-branch → `CYSkeleton(.card, label: "discovery.loading")` (one call site, so not shared) |

## Matrix — batch 8 (remaining `page spinner` files with no row: free play, publish keys / initial state, member sections, blacklist, attachments, coupons, guides, creator tools; 28)

Offline = root `.sessionOfflineBanner`, signed-out = issue views → root sign-in, unless noted. Fixed heights found were
image/banner heights or a numeric ring (`.lineLimit(1)` + `minimumScaleFactor` on a count) — AX ✓.

| # | Screen (route) | Native file | Ld | Loading | Empty | Err | Off | SO | AX | Dark | i18n | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 242 | 自由探索 结局信 | `FreeExplorationViews` | ✓ | ✗ `:309` ending section spinner | ✓ | ✓ `:304` 重新加载 | ✓ `:539` | ✓ | ✓ | ✓ | ⚠ 2 inline | **→ journey** `CYSkeleton(.row, label: "playx.freeEnding.loading")`, keep id |
| 243 | 项目 主题键 sheet | `MPGap/AccountPublish/ProjectEditTopicKeysRow` | ✓ | ✗ `:228` | ✓ groups always listed | ✓ `CYSectionFailure` + 重试 `:241` | ✓ | ✓ | ✓ | ✓ | ✓ | **→ publish** `CYSkeleton(.formSection)` |
| 244 | 项目 初始状态绑定 (section) | `MPGap/AccountPublish/ProjectInitialStateBindingSection` | ✓ | ✗ `:68` spinner with the "not ready" words | n/a (`saveFirst` note) | ✗ `.failed` is a danger label, no retry | ✓ | ✓ | ✓ | ✓ | ✓ | **→ publish** skeleton row + `CYSectionFailure` with 重试 |
| 245 | 同行者榜 board | `MPGap/PlayRoam/PlayCompanionBoardView` | ✓ | ✗ `:36` | ✓ entries empty | ✓ `CYEmptyState(.failure)` + 重试 | ✓ | ✓ | ✓ | ✓ | ✓ | **→ journey** `CYSkeleton(.row, label: "playx.board.loadingLabel")` |
| 246 | 地图 公共图层 (section) | `MapPublicLayerSectionView` | ✓ | ✓ `:254` is the next-page footer (F15 exempt) | ✓ | ✓ `CYSectionFailure` retained cursor | ✓ `:237` | ✓ | ✓ 44 pt | ✓ | ✓ | — |
| 247 | 合作邀请 popup (topic pick) | `MemberAreaPopupSurfaces` (coop invite sheet) | ✓ | ✗ `:701` | ✓ `:703` `ContentUnavailableView` (no action: choosing nothing closes the sheet — OK) | ✓ `:394` | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine** `CYSkeleton(.row)` |
| 248 | 城瘾六维 (Me section) | `MemberAttributesSection` | ✓ | ✗ `:37` | ✗ no empty row when attributes are absent and not loading (section shows only 刷新) | ⚠ issue is a warning `Label` + the always-on 刷新六维 button (acts as retry) | ✓ | ✓ | ✓ | ✓ | ⚠ 19 inline `copy(zh, en)` incl. header | **→ mine** skeleton rows; an "unavailable" line when nil |
| 249 | 我的 identity card | `MemberHomeHeader` | ✓ | ✗ `:248` identity spinner | ✓ | ✓ `CYInlineError` + 重新加载 | ✓ `CYSectionFailure(offline:)` `:251` | ✓ signed out = no error | ✓ (`:52` banner height, `:339` count scale) | ✓ | ⚠ 6 inline | **→ mine** `CYSkeleton(.row, labelText: Text("member.card.loading", tableName: "MemberProfile"))` |
| 250 | 积分申诉详情 | `MemberScoreAppealDetailView` | ✓ | ✗ `:42` `flow.busy` row | ✓ disabled `ContentUnavailableView` | ✗ failure is a `Label`, no retry | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine** add 重试 beside the failure |
| 251 | 属性作者 (attribute author) | `NativeAttributeAuthorViews` | ✓ | ✗ `:70` `coordinator.busy` | ✓ `:149` | ✓ `:285` | ✓ | ✓ `:147` | ✓ | ✓ | ⚠ `nativeAttributeText` table | **→ publish** first load → skeleton; busy confirm → `CYBusyLabel` |
| 252 | 黑名单 Blacklist | `NativeBlacklistView` | ✓ | ✗ `:21` | ✓ `:49` | ✓ `:32` + 重试 `:36` | ✓ | ✓ | ✓ | ✓ | ⚠ 3 inline | **→ mine** `CYSkeleton(.row, label: "cy.state.loading")` |
| 253 | 频道 附件预览 | `NativeChannelAttachmentPreviewEntry` | ✓ | ⚠ `:29` image fetch in the preview pane (one image, not a list; spinner acceptable, P42 is list/feed) | n/a | ⚠ each failure is a `status(…)` line, no retry | ✓ | ✓ | ✓ | ✓ | ✓ | **→ club** retry on `.unavailable` / `.unknown` |
| 254 | 自由探索 套票详情 | `NativeR2/FreeExplore/NativeFreeExploreBundleDetailView` | ✓ | ✗ `:40` | ✓ `:53` | ✓ `:62` 重试 | ✓ | ✓ `.signedOut` + 登录 `:47` | ✓ (`:82`, `:176` cover heights) | ✓ (`:176` `Color.secondary.opacity` placeholder) | ⚠ 6 inline | **→ journey** `CYSkeleton(.detail)` |
| 255 | 进阶组队 排行榜 | `PlayAdvancedTeamViews` | ✓ | ✗ `:100` | ✓ `CYEmptyState` | ✗ error is a `CYStatusChip`, no retry | ✓ | ✓ `:57` | ✓ | ✓ | ⚠ 2 inline | **→ journey** skeleton + 重试 |
| 256 | 订单 集合点地图 | `ProfileOrderMeetingPointView` | ✓ | ✓ `:54` opening Maps is a busy action (F15 exempt) | n/a | ✓ result line | ✓ | ✓ | ✓ | ✓ | ⚠ 1 inline | — |
| 257 | 公开主页 host (4 destinations) | `ProfilePublicInfoHost` | ✓ | fixed (F16) | via content | via content | ✓ | ✓ `SocialIssueView(.unauthorized)` | ✓ | ✓ | ✓ | — |
| 258 | 初始状态 继承选择 | `ProjectInitialStateCarryPicker` | ✓ | ✗ `:41` | ✓ `:92`, `:110` | ✓ `CYSectionFailure` + 重试 | ✓ | ✓ | ✓ (`:137` minHeight 44) | ✓ | ✓ | **→ publish** `CYSkeleton(.formSection)` |
| 259 | AI 草稿 sheet | `PublishingAIDraftSheet` | ✓ | ✓ `:68` generating + redacted placeholder card (F15 exempt) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ⚠ `:69`, `:72` placeholder strings are `redacted` + `accessibilityHidden` (never read — OK) | — |
| 260 | 优惠券选择 | `RewardCouponSelector` | ✓ | ✗ `:196` `CYLoadingState` as page loader | ✓ `:130` | ✓ `:202` 重试 | ✓ | ✓ | ✓ | ✓ | ✓ | **→ activity** `CYSkeleton(.ticket, label: "rewardCoupon.loading")` |
| 261 | 收到的印章 (section) | `RoamReceivedStampSectionView` | ✓ | ✗ `:152` shows on first load and next page alike | ✓ `:127` | ✓ `:123` | ✓ `:140` offline stamp | ✓ `:9` | ✓ | ✓ | ⚠ 1 inline | **→ roam** first page (`visibleStamps.isEmpty`) → `CYSkeleton(.card)`; keep spinner for next page |
| 262 | 路线预览 map | `SearchRoutePreviewView` | ✓ | ✗ `:69` | n/a | ✓ `SearchMapIssue` + retry | ✓ `:11` | ✓ | ✓ | ✓ | ⚠ 1 inline | **→ home** `CYSkeleton(.mapCard, label: "searchMap.loading")` |
| 263 | 城市玩家价值 | `SessionCityPlayerValueView` | ✓ | ✗ `:51` full-page spinner | ✓ `CYEmptyState` + 刷新 | ✓ same state | ✓ | ✓ | ✓ | ✓ | ✓ | **→ journey** `CYSkeleton(.merchantMetric)` |
| 264 | 攻略 模板 (section) | `SocialGuideTemplateSection` | ✓ | ✗ `:191` | ✓ `:131` | ✓ `:190` 重试 | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine** `CYSkeleton(.card, label: "guideXcx.templatesLoading")` |
| 265 | 广场 帖子图片 | `SquareComponents` (`SquareImage`) | ✓ | ✓ `:63` `AsyncImage` placeholder (F15 exempt) | n/a | ✓ `square.imageUnavailable` | ✓ | ✓ | ✓ (`maxHeight: 240` image) | ✓ | ✓ | — |
| 266 | 主题 创作者工具 draft | `TopicCreatorToolsView` | ✓ | ✗ `:241` draft section `model.busy` | ✓ `:196` | ✓ `:230` | ✓ | ✓ `:131` | ✓ | ✓ | ⚠ 2 inline | **→ publish** first read → skeleton; publish busy → `CYBusyLabel` |
| 267 | 提现 客服联系 | `WithdrawalSupportContactView` | ✓ | ✗ `:38` `busy` row with page words `wallet.loading` | ✓ `withdrawal.support.unconfigured` | ✓ `:51` 重试 | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine** `CYSkeleton(.row, label: "wallet.loading")` |
| 268 | 邀请记录 (re-check) | `SocialInviteHistoryView` | ✓ | ✓ first page skeleton `:74`; `:75` is load-more (F15 exempt) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 269 | 搜索地图 (re-check #9) | `SearchMapExplorerView` | ✓ | ✓ `:528` pagination footer (F15 exempt); `SearchMapFilterSheet:50` still open (#9) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | #9 stays **→ home** |

## Matrix — batch 9 (state-only audit: screens with no `page spinner` hit and no earlier row; 30)

Offline = root `.sessionOfflineBanner`, signed-out = issue views → root sign-in, unless noted. Files found unreferenced
(`HomeIndexEmptyStateView` in `HomeSearchTabParityViews`, `ExternalGameImportView`) are not reachable and get no row.

| # | Screen (route) | Native file | Ld | Loading | Empty | Err | Off | SO | AX | Dark | i18n | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 270 | 城市大富翁 City board home (Me → 城市) | `CityKit/CityRoamRootView` | ✓ | ✓ `:487,489` `CYSkeleton()` on idle / first load | ⚠ `:492` `CityEmptyLine` "no places in 3 km" has no action (MP: 换个街区 is advice only) | ✓ `:485` 重试 | ✓ offline write session | ✓ | ✓ (`:400` spacer height) | ✓ | ⚠ 22 inline `copy(zh, en)` | **→ journey** optional 刷新 on the no-places line |
| 271 | 城市 棋盘 / 收益 boards | `CityKit/CityBoardScreens` | ✓ | ✓ `:120` `.detail` | ✓ | ✓ `.refreshable` | ✓ | ✓ | ✓ (`:73` 220 pt map frame) | ⚠ `:67` `Color.white.opacity(0.4)` stroke on the board map (art over map tiles — OK) | ⚠ 37 inline | — |
| 272 | 漫游体验 hub | `RoamExperienceHubView` | ✓ | ✓ `:251,260` | ✓ `:235` `CYEmptyState` + hint | ✓ `RoamExperienceIssue` + retry | ✓ `:48,233` notice | ✓ `:258` unauthorized issue | ✓ | ✓ | ✓ | — |
| 273 | 回家打卡 Home return (section) | `HomeReturnSection` | ✓ | P10 ✓ `:31` busy spinner (action in flight) | ✓ `needHome` / `noReceiptYet` lines + 刷新 | ✓ `:43` 重试 exact + 读回 | ✓ | ✓ | ✓ | ✓ | ✓ `CityGame` table | — |
| 274 | 我的订单 (profile section) | `ProfileSelfOrdersSection` | ✓ | ✗ `:55` `if model.isLoading … { ProgressView("profile.loading") }` first load (same-line guard, the gate misses it — see F17 proposal) | ✓ `:88` | ✓ `:59` 重试 | ✓ | ✓ `:67` sign-in state | ✓ | ✓ | ✓ | **→ mine** `CYSkeleton(variant: .ticket, label: "profile.loading").listRowBackground(Color.clear)` |
| 275 | 俱乐部详情 活动 (section) | `ClubDetailEventsSection` | ✓ | ✓ `:40` | ✓ section hides | via host | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 276 | 平台报名 Native enrollment | `NativeEnrollmentView` | ✓ | P10 ✓ `:74` `working` busy | n/a | ✓ `:58` 重新报名 | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 277 | 核销码 / 城市券 QR | `VerificationCodeView` | ✓ | ✓ `:110` one code being issued, labelled (single object, not a list) | n/a | ✓ `:118`, `:142` 重试 | ✓ | ✓ `:142` 登录 → Me | ✓ | ✓ (`:187,193` white/black QR cut-out — QR needs fixed contrast, OK) | ✓ | — |
| 278 | 创作者申请 Creator application | `CreatorApplicationView` | ✓ | ✗ `:39` loading is a plain `Text("正在读取状态")` row, and once loaded an unknown status prints **`center?.status.rawValue`** (raw enum to the user — P0 wrong text) | n/a | ⚠ failures only in `message` text, no retry button (刷新状态 always on acts as one) | ✓ | ✓ host | ✓ | ✓ | ⚠ 10 inline `zh ? :` | **→ publish** skeleton row; map every status to a catalog string, never `rawValue` |
| 279 | 主题 记录 Theme records | `TopicThemeRecordsView` | ✓ | ✓ `:18`, `:132` | ✓ `:20,27` | ✓ `:23` 重新加载, `:48` | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 280 | 已完成章节 history (section) | `PlayCompletedHistorySection` | ✓ | n/a (rows from the loaded run) | ✓ hidden when empty | n/a | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 281 | 漫游记录 分享 Roam share | `RoamHistoryShareView` | ✓ | ⚠ `:321` saving-photos busy state drawn as a page `CYSkeleton` | n/a | ✓ `:399` retry save / settings | ✓ | ✓ | ✓ | ✓ | ✓ | **→ roam** `CYBusyLabel("roam.share.savingPhotos")` on the save button (P10) |
| 282 | 角色卡 Character sheet | `CharacterSheetDetailView` | ✓ | n/a (`:100,169` are value bars) | ✓ | via host `.refreshable` | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 283 | 旅程叙事 Journey narrative | `JourneyNarrativeView` | ✓ | ✓ `:14` | ✓ | ✓ `.refreshable` | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 284 | 投屏 Cast / chapter video | `CastViews` | ✓ | ✓ | n/a | ✓ | ✓ | n/a | ✓ | ✓ (`:238,308` black backdrop is the video stage — level A, OK) | ✓ | — |
| 285 | 非现金奖励 Rewards | `NonCashRewardViews` | ✓ | ✓ `:57,131`; `:73` load-more | ✓ `:63` | ✓ `:59` 重试 | ✓ `:26` own offline page | ✓ `:31,51` `AccountCollectionIssueView(.login)` | ✓ | ✓ | ✓ | — |
| 286 | 报名支付 Registration pay (section) | `RegistrationPaySection` | ✓ | P10 ✓ `:395,402` busy in the pay button | n/a | ✓ single-run pay, rebuild by re-confirming (MP) | ✓ | ✓ `:22` `.blocked(.signedOut)` | ✓ | ✓ | ⚠ inline `c.t` | — |
| 287 | 附近队伍 Nearby teams lists | `NearbyTeamViews` | ✓ | ✓ `CYLoadingStateView` rows (F2) | ✓ `:217,237,465` | ✓ `:517` + retry | ✓ | ✓ `:506` sign-in state | ✓ | ✓ | ✓ | — |
| 288 | 俱乐部详情 快捷入口 | `ClubDetailQuickActions` | ✓ | n/a (static links) | n/a | n/a | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 289 | 城市 占领任务 City acquisition | `CityAcquisitionView` | ✓ | ✓ `:143` hidden skeleton under the status banner (banner words are the label) | ⚠ `:177` "no tasks" `CYEmptyState` with no action (刷新 sits in `refreshControl` just above — OK) | ✓ banner + recover | ✓ | ✓ | ✓ | ✓ | ✓ table | — |
| 290 | 城市队伍参与 City participation | `CityParticipationFormView` | ✓ | ⚠ `:86` bare `ProgressView().frame(maxWidth: .infinity)` while reading **or** confirming (one flag) | ✓ `:96` "尚未加入" line | ✓ `:139` 重新读取 | ✓ | ✓ | ✓ | ✓ | ⚠ zh-key literals (all in `Localizable` with en ✓) + `ChannelCopy.text` | **→ journey** skeleton for the read, `CYBusyLabel` on 确认提交 |
| 291 | 城市参与 恢复 | `CityParticipationRecoveryView` | ✓ | ✓ `:30` | n/a | ✓ 查询原结果 | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 292 | 门店邀请 Door referral (deep link) | `DoorReferralViews` | ✓ | P10 ✓ `:79` `door.resolving` (deep-link resolve, exempt) | n/a | ✓ destination handler | ✓ `:113` offline fixture line | ✓ | ✓ | ✓ | ✓ | — |
| 293 | 主题详情 路线 sections | `TopicXcxSections` | ✓ | via host | ✓ `:628` 路线配置中 + 浏览其他主题 (MP cta) | via host | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 294 | 广场 帖子卡 | `SquareXcxPostCard` | ✓ | n/a (row) | n/a | n/a | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 295 | 收藏 / 券包 shared issue view | `AccountCollectionComponents` (`AccountCollectionIssueView`) | ✓ | n/a | n/a | ✓ `CYStateLayout` + 重试 | ✓ `.network` → `.offline` kind | ✓ 登录 via `profileReadSignIn` | ✓ | ✓ | ✓ | — |
| 296 | 项目编辑 host (owned project) | `ProjectOwnedContentViews` | ✓ | via `ProjectEditView` | n/a | ✗ `:146` `ContentUnavailableView("projectRemote.stale")` dead end (no action), F11 case | ✓ | ⚠ signed-out lands on the same stale view, no 登录 | ✓ | ✓ | ✓ | **→ publish** `RouteUnavailableState(identifier: "projectRemote.stale", title: Text("projectRemote.stale"))` |
| 297 | 通行证 explore card / checkout rows | `MPPassEntries` | ✓ | n/a (card; Release money switch keeps buy gated) | ✓ card hides | n/a | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 298 | 城市 中立任务 | `CityNeutralTaskView` | ✓ | ⚠ busy only changes the banner symbol to an hourglass; no skeleton on first read | ✓ `:95` + 重新读取 `:138` | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ table | **→ journey** `CYSkeleton(.row)` while `busy && snapshot == nil` |
| 299 | 城市玩家价值 panel | `CityPlayerValuePanel` | ✓ | ✓ `:26` | ✓ | ✓ `:66` retry exact | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 300 | 漫游 地点评价 extras | `RoamNearbyParityExtras` | ✓ | via host | ✓ `:290` | ✓ `:140` 重试 reviews | ✓ | ✓ | ✓ | ✓ | ✓ | — |

## Matrix — batch 10 (uncovered `.task` / `.refreshable` files: play/journey runtime, roam tools, Me sections, hosts; 32)

Selection: files under `App/` with `.task` / `.refreshable` and no earlier row (merchant / fixture / diagnostics excluded),
reachable screens first. Sections and hosts that only feed a parent read the parent's state (`via host`).

| # | Screen (route) | Native file | Ld | Loading | Empty | Err | Off | SO | AX | Dark | i18n | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 301 | 账户 section on Me | `AccountView` | ✓ | via host | ✓ known-empty vs unread kept apart (`:518`) | ✓ `:95` | ✓ `:250` | n/a (signed-in only) | ✓ | ✓ | ✓ | — |
| 302 | 游戏中 Play session | `PlaySessionView` | ✓ | ✓ `:28` skeleton; `:108` is a determinate progress bar | ✓ | ✓ retry `:30,:172` | ✓ root banner | ✓ `:26` | ✓ | ✓ | ✓ | — |
| 303 | 城市玩家 City player | `CityPlayerView` | ✓ | ✓ `:83,:89` | ✓ `:86,:91` | ✓ `:85,:156` | ✓ | ✓ | ✓ | ✓ | ⚠ inline `copy(zh,en)` `:241,:268` | — |
| 304 | 城市定向 run (level A) | `CityOrientationRunView` | ✓ | n/a (snapshot handed in) | n/a | via host | ✓ | n/a | ✓ | ✓ map style | ⚠ inline copy | — |
| 305 | 漫游结束 Roam finish report | `RoamFinishReportView` | ✓ | n/a (reveal only) | n/a | n/a | ✓ | n/a | ⚠ `:133` share + `:143` Done side by side with `.lineLimit(1)`: at AX5 "分享"/"Share route" truncates | ✓ | ⚠ inline copy | **→ roam**: stack the two buttons with `ViewThatFits` (HStack → VStack) and drop `lineLimit(1)` on the labels |
| 306 | 私域主页 Private home | `PrivateHomeView` | ✓ | ✗ first read shows only a phase text `privateHome.phase.loading` (`:13`) | ✓ `:9` | ✓ `:93` retryExact | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine**: `CYSkeleton(variant: .row, label: "privateHome.phase.loading")` while `phase == .loading && home == nil` |
| 307 | 消息详情 Message detail | `MessagingMessageDetailView` | ✓ | via host | ✓ `:105` (section, no action needed) | ✓ | ✓ | ✓ `:187` MessagingIssueView → 登录 (`rootSignIn`) | ✓ | ✓ | ✓ | — |
| 308 | 步行导航 Walking navigation | `WalkingNavigationView` | ✓ | ✓ map pending `:127` | n/a | ✓ `:48` retryRead; ✗ `:53` `walking.error.unavailable` has no action | ✓ `:119` own | n/a | ✓ | ✓ | ✓ | **→ journey**: `:53` → `RouteUnavailableState(identifier: "walking.unavailable", title: Text("walking.error.unavailable"))` (F11) |
| 309 | 旅程报告 Journey report + rank board | `JourneyReportViews` | ✓ | ✓ (`:713` is the `AsyncImage` placeholder) | ✓ `:482–490` | ✓ `:252,:493` | ✓ | ✓ `:387,:486` | ✓ numbers `.minimumScaleFactor` (`:1119–1139`); fixed frames are art (laurel `:284`, thumbs `:666`, timeline dot `:766`) | ✓ | ⚠ inline copy | — |
| 310 | 节点详情 Play node detail | `PlayNodeDetailView` | ✓ | ✓ `:27`; `:206` is the submit busy row (P10) | ✓ `:31` | ✓ `:38` | ✓ | ✓ `:25` | ✓ (`:44` is a 0×0 host) | ✓ | ✓ | — |
| 311 | 漫游领地 Roam territory | `RoamTerritoryView` | ✓ | ✓ `:143` | ✓ `:269,:283` | ✓ `:148,:464` | ✓ | ✗ `:125` signed-out / no region = `CYStateLayout(.empty, primaryVerbatim: nil)` whose detail says "Sign in…" but has no Sign in button (dead end) | ✓ | ✓ | ⚠ inline copy | **→ roam**: give `:125` a primary action: Sign in (`rootSignIn`) when signed out, otherwise Back |
| 312 | 漫游恢复 Roam recovery | `RoamRecoveryView` | ✓ | ✓ `:29` | n/a | ✓ | ✓ `:16` | ✓ `:25` | ✓ | ✓ | ✓ | — |
| 313 | 游戏恢复 Play recovery (pack / submit) | `PlayRecoveryViews` | ✓ | ✗ `:360` page loader `ProgressView { Text("cy.state.loading") }`; `:89` checking + `:331` download are in-row status (OK) | ✓ `:174,:356` | ✓ `:225,:338` | ✓ `:202–:269` | n/a | ✓ | ✓ | ⚠ inline copy | **→ journey**: `:360` → `CYSkeleton(variant: .row, label: "cy.state.loading")` |
| 314 | 路线地图 Play route map | `PlayRouteMapView` | ✓ | ✓ `:96` `CYLoadingStateView(rows:)` | ✓ `:81` | ⚠ `:95,:106,:137` plain `Text("playRoute.unavailable")` (retry only via `:211`) | ✓ | n/a | ✓ | ✓ | ✓ | **→ journey**: `:95` read failure → `CYStateLayout(kind: .failure, …)` with the retry button |
| 315 | 广场工作台 Square workspace | `SquareWorkspaceView` | ✓ | ✗ `:193` revisions section `ProgressView { cy.state.loading }.frame(maxWidth:)` (the gate exempts it only because the load-more row sits on the line above) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ⚠ inline copy `:150,:197` | **→ activity**: `:193` → `CYSkeleton(variant: .row, label: "cy.state.loading")` |
| 316 | 视频悬赏 Video bounty | `VideoBountyView` | ✓ | ✓ (`:224` submit busy) | ✓ `:138,:240,:299` | ✓ `:137,:238,:297` | ✓ | ✓ `:75–:140` | ✓ (`:258` URL `.truncationMode(.middle)` OK) | ✓ | ⚠ inline copy | — |
| 317 | 核销 Verification | `NativeVerificationView` | — | — | — | — | — | — | — | — | — | deferred-merchant (merchant staff verification) |
| 318 | 位置共享 Personal location share | `PersonalLocationShareView` | ✓ | ✓ `:37`; `:192,:211` are in-section status lines | ✓ `:79,:119,:143` | ✓ `:94` | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| 319 | 指南 Guides host (Me) | `ProfileGuideHost` | ✓ | ✗ `:22,:42` full-page `ProgressView("social.loading")` (no frame, so the gate misses it) | ✓ via `SocialInformationView` | ✓ `:43` | ✓ | ✓ `:23` SocialIssueView(unauthorized) | ✓ | ✓ | ✓ | **→ mine**: both → `CYSkeleton(variant: .row, label: "social.loading")` (same as F4) |
| 320 | 主题记录 Theme records | `PlayThemeRecordsView` | ✓ | ✗ `:21` first load `if model.busy, model.cardSessionID == nil { ProgressView("playx.themeRecords.loading") }`; `:117` card refresh (OK) | ✓ `:17` | ✓ `:25,:120` | ✓ | n/a | ✓ | ✓ | ⚠ inline copy | **→ journey**: `:21` → `CYSkeleton(variant: .row, label: "playx.themeRecords.loading")` |
| 321 | 队伍背包 Team backpack + hint sheet | `PlayTeamBackpackView` | ✓ | ✗ `:274` hint sheet first load `ProgressView("playTeam.help.loading")` | ✓ `:579` | ✓ `:23,:42` | ✓ `:207–:269` | n/a | ✓ | ✓ | ⚠ inline copy | **→ journey**: `:274` → `CYSkeleton(variant: .row, label: "playTeam.help.loading")` |
| 322 | 主题背包 Theme backpack | `PlayThemeBackpackView` | ✓ | ✗ `:53` `case .loading where model.backpack == nil: ProgressView("playx.loading")`, `:348` `ProgressView(copy("背包加载中", …))`; `:349` sending + `:462` progress are busy/determinate (OK) | ✓ `:45,:186` | ✓ `:52,:354` | ✓ | n/a | ✓ | ✓ | ⚠ inline copy `:348` | **→ journey**: `:53,:348` → `CYSkeleton(variant: .row, …)` |
| 323 | 我的队伍 Roam nearby teams | `RoamNearbyTeamsView` | ✓ | ✓ `:61` `CYLoadingStateView(rows: 1)` | ✓ via host | ✓ `:60` retryJoinedTeams | ✓ | ✓ `:44–:58` | ✓ | ✓ | ✓ | — |
| 324 | 俱乐部公开活动 Club public activities | `SessionClubPublicActivityListView` | ✓ | via `ClubReadScreen` (F5) | ✓ | ✓ | ✓ | ✓ `:7,:18` | ✓ | ✓ | ✓ | — |
| 325 | 城市漫游 City roam root (level A) | `CityRoamRootView` | ✓ | ✓ `:488` | ✓ `:533–:556` | ✓ `:100,:486` | ✓ `:78,:190` | ✓ | ✓ (`:401` 52 pt hold-button placeholder, `:443` grabber) | ✓ | ⚠ inline copy | — |
| 326 | Quest plan activity center | `QuestPlanActivityCenter` | n/a | n/a | n/a | n/a | n/a | n/a | n/a | n/a | n/a | — (modifier, no UI) |
| 327 | 重组队伍 Team reform | `TeamReformFlowViews` | ✓ | ✓ `:93,:205`; `:140` send busy (P10) | ✓ `:90,:202,:207` | ✓ `:98,:150` | ✓ | ✓ | ✓ | ✓ | ⚠ inline copy | — |
| 328 | 主题队伍卡 Topic teams card | `TopicTeamsCard` | ✓ | hidden until loaded (by design, `:5`) | hidden (by design) | hidden (by design) | ✓ | hidden | ✓ | ✓ | ⚠ inline copy | — |
| 329 | AI 创作 AI creation hub | `AICreationHubView` | ✓ | ✓ (`:306` working busy row) | ✓ `:17` | ✓ `:317` | ✓ | ✓ `:12–:25` | ✓ | ✓ | ✓ | — |
| 330 | 我的记录 Me records section | `MemberRecordsSection` | ✓ | unknown = row hidden (never a 0) | ✓ P44 `:176` with action `:183` | via host | ✓ | n/a | ✓ | ✓ | ⚠ inline copy `:143` | — |
| 331 | 我的勋章 Me medals section | `ProfileSelfMedalsSection` | ✓ | ✗ `:20,:22` `ProgressView("social.loading")` (F17 now flags `:22`) | ✓ `:37,:112` | ✓ `:67,:85` | ✓ | ✓ `:23,:69` | ✓ (`:46` 28 pt medal art) | ✓ | ✓ | **→ mine**: `CYSkeleton(variant: .row, label: "social.loading")` with `.listRowBackground(Color.clear)` |
| 332 | 我的项目 Me projects section | `ProfileSelfProjectsSection` | ✓ | ✗ `:66` (F17 flags it) | ✓ | ✓ `:71` | ✓ | ✓ | ✓ | ✓ | ✓ | **→ mine**: `:66` → `CYSkeleton(variant: .row, label: "creatorContent.loading")` |

F17 applied this run (see Shared fixes). New `page spinner` hits it found, all baselined (count +1 each) so the
gate passes and each area fix ratchets down: `ProfileSelfOrdersSection:55` (#274 → mine), `ProfileSelfMedalsSection:22`,
`ProfileSelfProjectsSection:66` (→ mine), `RewardPledgeViews:1366` (merchant), `FreeExplorationVisitConfigView:21`,
`ProjectCategoryPicker:158`, `TemplateAuthoringMetadataSelectors:171` (→ publish), `RoamLocationSettingsDestination:110` (→ roam),
`ProjectNodePlacePicker:196` (→ publish, search-in-progress row; keep if the results list stays visible) and
`OwnMediaApprovedLinkCopyButton:93` (false positive: the copy action's busy line, P10 — may stay baselined).

### F17 (applied in batch 10; was a proposal in batch 9)

The `page spinner` gate (F10) only looks at the line **before** a loader, so a first-load guard on the **same** line is
missed: `ProfileSelfOrdersSection.swift:55` `if model.isLoading || model.loadedScope == nil { ProgressView("profile.loading") }`
(and merchant-only `RewardPledgeViews.swift:1366` `if !model.awardsLoaded { ProgressView(…) }`). Proposed rule: also test
the code before the loader on the same line against `\bif\b[^{]*(isLoading|firstLoad|initialLoad|![\w.]*[Ll]oaded\b|loadedScope\s*==\s*nil)[^{]*\{\s*$`,
then baseline the new hits. Applied in batch 10 as `PAGE_SPINNER_SAME_LINE` (also `case .loading:` / `case .idle, .loading:`
with the loader on the same line), 10 hits baselined.

## Matrix — batch 11 (City kit + city orienteering, co-op, channel entries; 30)

Selection: uncovered `.task` / `.refreshable` files, reachable player screens first: City panels reached from 漫游 →
城市 (`SessionCityPlayerView`, `RoamTerritoryView:40`), city orienteering sheets, co-op (`pages/coop/*` player) and the
club channel entry hosts. Merchant-only views skipped (`CityArrivalEvidenceView` merchant section is staff-only; the
player section is rowed).

| # | Screen (route) | Native file | Ld | Loading | Empty | Err | Off | SO | AX | Dark | i18n | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 333 | 城市地图快照 City map snapshot | `CityCurrentSnapshotView` | ✓ | ✗ `:67` `ProgressView("正在读取地图")` page loader (no frame, gate misses it) | ✓ | ✓ `:69` CYStateLayout + 重新读取 | ✓ | via host | ✓ | ✓ | ✓ (zh keys in catalog with en) | **→ roam**: `:67` → `CYSkeleton(variant: .detail, label: "正在读取地图")`; `:14` 当前地图不可用 has no action on a pushed page → `RouteUnavailableState(identifier: "city.currentSnapshot.unavailable", title: Text("当前地图不可用"))` (F11) |
| 334 | 城市地图更新 City ordered map | `CityOrderedMapView` | ✓ | ✗ `:38` same loader | ✓ `:78` | ✓ `:40` | ✓ | via host | ✓ `@ScaledMetric` stop badge | ✓ | ✓ | **→ roam**: same two fixes as #333 (`:38`, `:13`) |
| 335 | 城市现场任务 City on-site tasks | `CityOnsiteTaskView` | ✓ | ✗ first read is only the status banner (`:110`, hourglass) above an empty page | ✓ `:119` | ✓ banner + 重新读取 `:180` | ✓ | ✓ `:117` join required | ✓ | ✓ | ✓ | **→ roam**: `CYSkeleton(variant: .card, labelText: Text("cityOnsite.loading", tableName: "CityOnsiteTask"))` while `snapshot == nil && busy` |
| 336 | 到场凭证 City arrival evidence (player) | `CityArrivalEvidenceView` | ✓ | ✗ same: banner only until `controller.player` arrives (`:22`) | n/a | ✓ banner + reload `:69` | ✓ | via host | ⚠ `:136` `.minimumScaleFactor(0.6).lineLimit(1)` on the code: OK for a code, check AX5 | ✓ | ✓ | **→ roam**: `.card` skeleton while `controller.player == nil && controller.busy` |
| 337 | 行动额度 City action budget | `CityActionBudgetView` | ✓ | ✓ `:82` | ✓ `:115` | ✓ `:66` CYStateLayout | ✓ | via host | ✓ | ✓ | ⚠ inline copy | — |
| 338 | 地盘卡 City property sheet | `CityPropertySheet` | ✓ | n/a (card handed in) | ✓ fog line `:278` | via flows | ✓ | via host | ✓ | ✓ | ⚠ inline copy (whole sheet) | — |
| 339 | 圈地 City claim flow | `CityClaimFlow` | ✓ | ✓ quote "正在报价…" in the action (busy, P10) | n/a | ✓ check rows + photo retry `:229` | ✓ | via host | ✓ | ✓ | ⚠ inline copy | — |
| 340 | 挑战 / 护盾 / 升级 City challenge, shield, upgrade | `CityChallengeFlow` | ✓ | ✓ busy result buttons | n/a | ✓ `CYResultButton` phases | ✓ | via host | ✓ | ✓ | ⚠ inline copy | — |
| 341 | 我的地盘 rail (Roam) | `CityHomeRail` | ✓ | hidden until read | ✓ `:45` with the rail tap → roam map | hidden | ✓ | hidden | ✓ | ✓ | ⚠ inline copy | — |
| 342 | 城市漫游 HUD (level A) | `CityLiveOnMap` | ✓ | ✓ 正在定位… pill | n/a | ✓ finish confirm | ✓ offline write opt-in `:223` | n/a | ⚠ `:156` pill title `.lineLimit(1)`: "Finishing…" / "Locating…" truncates at AX3+ | ✓ | ⚠ inline copy | **→ roam**: drop `lineLimit(1)` or let the pill grow (`fixedSize(horizontal: false, vertical: true)`) |
| 343 | 定向打卡 City orienteering punch sheet | `CityOrientationPunchSheet` | ✓ | ✓ locating / submitting are busy rows (P10) | ✓ locked `:128` | ✓ `PlayArrivalFailureSection` + refresh | ✓ | via host | ✓ | ✓ | ✓ | — (`:155` missing node has the sheet's close button) |
| 344 | 定向完成 City orienteering finish | `CityOrientationFinishSummaryView` | ✓ | ✓ board row spinner `:362` is in the load button (busy) | ✓ `:339` | ✓ quiet retry row (MP board `error`) | ✓ | n/a | ⚠ `:141` `lineLimit(1).minimumScaleFactor(0.7)` numbers OK; `:311` 180 pt map is art | ✓ | ✓ | — |
| 345 | 合作邀约 Co-op invite supply station | `CoopInviteSupplyStationSection` | ✓ | ✓ `:53` | ✓ `:60` + 刷新据点 | ✓ `:55` + retry | ✓ | via host | ✓ | ✓ | ⚠ `locale.pick` inline | — |
| 346 | 合作结算详情 Co-op settlement detail | `CoopSettlementDetailView` | ✓ | ✓ `:88,:271` `.detail` | ✓ | ✓ `:83,:171,:282` | ✓ | via host | ✓ | ✓ | ✓ | — |
| 347 | 合作发现 Co-op relation discovery | `CoopRelationDiscoveryView` | ✓ | ✓ `:189` | ✓ feed-owned | ✓ feed-owned | ✓ offline example | ✓ `:113` sign-in state | ✓ | ✓ | ✓ | — |
| 348 | 合作列表 Co-op list sections | `CoopListParitySections` | ✓ | via host | ✓ | ✓ `:27,:89` refresh | ✓ | via host | ✓ | ✓ | ✓ | — |
| 349 | 合作流程 Co-op flow workbench | `CooperationFlowWorkbench` | ✓ | ✓ `:112,:119,:334` | ✓ | ✓ | ✓ | via host | ✓ | ✓ | ✓ | — |
| 350 | 合作邀约操作 Co-op invite actions | `CooperationInviteActionSections` | ✓ | via host | via host | via host (confirm dialogs) | ✓ | via host | ✓ | ✓ | ✓ | — |
| 351 | 频道角色 Channel roles | `NativeChannelRoleEntry` | ✓ | via flow page | ✓ | ✓ `:189` 再试一次 | ✓ | via host | ✓ | ✓ | ✓ | — |
| 352 | 举报恢复 Channel report recovery | `NativeChannelReportRecoveryEntry` | ✓ | ✗ `:134` `case .reading: ProgressView { recovery.reading }` in a Section (first read) | ✓ `:80` | ✓ `:15` reopen | ✓ | via host | ✓ | ✓ | ✓ | **→ club**: `:134` → `CYSkeleton(variant: .row, labelText: Text("recovery.reading", tableName: "NativeChannelReport")).listRowBackground(Color.clear)` |
| 353 | 频道通知（频道） Channel notification context | `NativeChannelNotificationChannelContextEntry` | ✓ | ✗ `:34` bare `ProgressView()` (F18) | n/a | ✗ `:21,:33` 不可用 with no retry / back | ✓ | via host | ✓ | ✓ | ✓ | **→ club**: `:34` → `CYSkeleton(variant: .row, labelText: c("state.loading"))`; `:33` → `RouteUnavailableState(identifier: "channel.notify.unavailable", title: Text(c("entry.unavailable")))` |
| 354 | 频道管理 Channel management | `NativeChannelManagementEntry` | ✓ | ✗ `:49` bare `ProgressView()` (F18) | ✓ | ✓ `:41` refresh | ✓ | via host | ✓ | ✓ | ✓ | **→ club**: `:49` → `CYSkeleton(variant: .row, labelText: Text("loading", tableName: "NativeChannelManagement"))` (add the key if missing) |
| 355 | 频道申诉 Channel appeal | `NativeChannelAppealEntry` | ✓ | ✗ `:85` `ProgressView { progress.reading }` first read in the Form | n/a | ✓ retry confirm `:33`; ⚠ `:87` session.unavailable no action | ✓ | via host | ✓ | ✓ | ✓ | **→ club**: `:85` → `.row` skeleton with `.listRowBackground(Color.clear)`; `:87` → `RouteUnavailableState` (F11) |
| 356 | 频道进度 Channel progress | `NativeChannelProgressEntry` | ✓ | ✗ `:102` bare `ProgressView()` (F18); `:141` busy (OK) | ✓ | ✓ `NativeChannelProgressIssueView` | ✓ | via host | ✓ | ✓ | ✓ | **→ club**: `:102` → `CYSkeleton(variant: .row, labelText: Text("d7.channelProgress.loading", tableName: "NativeChannelProgress"))` (add the key if missing); `:101` closed has no action → `RouteUnavailableState(…, title: Text("d7.channelProgress.closed", tableName: "NativeChannelProgress"))` |
| 357 | 频道通知 Channel notifications | `NativeChannelNotificationEntry` | ✓ | ✗ `:45,:60` bare `ProgressView()` (F18) | n/a | ✗ `:44,:59` unavailable, no action | ✓ | via host | ✓ | ✓ | ✓ | **→ club**: as #353 |
| 358 | 前台未读 Foreground unread (Settings › notifications) | `NativeChannelForegroundUnreadEntry` | ✓ | ✗ `:16` `ProgressView { d7.channelUnread.loading }` in the section | n/a | ⚠ `:17` failed text, no retry | ✓ | via host | ✓ | ✓ | ✓ | **→ nav**: `:16` → `CYSkeleton(variant: .row, label: "d7.channelUnread.loading")`; `:17` add a Retry button (`action.retry`) |
| 359 | 频道 webhook Channel webhooks | `NativeChannelManagementWebhookEntry` | ✓ | via `NativeWebhookManagementView` | ✓ | ✓ unavailable view | ✓ | via host | ✓ | ✓ | ✓ | — (staff tool; `NativeWebhook*` rows next batch) |
| 360 | 邀请好友进频道 Friend channel invite | `NativeFriendChannelInviteEntry` | ✓ | via flow (`flow.busy`) | ✓ `:97` | ✓ `:16` 再试一次; ✗ `:50` conversation variant unavailable, no action; `:214` channel closed, no action | ✓ | via host | ✓ | ✓ | ✓ | **→ club**: `:50,:214` → `RouteUnavailableState` (F11) |
| 361 | 通知总览 Global notification settings | `NativeChannelNotificationGlobalView` | ✓ | via host | ✓ `:58` no overrides (informational, no action needed) | ✓ | ✓ | via host | ✓ | ✓ | ✓ | — |
| 362 | 俱乐部默认通知 Club notification default | `NativeClubNotificationDefaultView` | ✓ | via host | n/a | ✓ | ✓ | via host | ✓ | ✓ | ⚠ `locale.pick` inline (whole view) | — |

## Matrix — batch 12 (journey / play runtime extras, mini-game hosts, roam + city extras; 33)

Selection: uncovered `.task` / `.refreshable` files reachable from 旅程 (play runtime screens and sheets) and 漫游 (map
home cards, stamps, official arrival, city game). Hosts with no view of their own are noted as `via host`.
Signed-out column for every `PlayExperienceIssueView` user is now ✓ through F19.

| # | Screen (route) | Native file | Ld | Loading | Empty | Err | Off | SO | AX | Dark | i18n | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 363 | 玩家视图 Play player view | `PlayPlayerAndCircleViews` (`PlayPlayerView`) | ✓ | ✗ first read shows only the 状态 row + 刷新 until `projection` arrives (no skeleton for the role / submission sections) | n/a | ✓ issue view + 核对 / 重试原操作 `:31-35` | ✓ | fixed (F19) | ✓ | ✓ | ✓ | **→ journey**: `CYSkeleton(variant: .detail, label: "playx.loading").listRowBackground(Color.clear)` while `!model.hasCurrentProjection && model.phase == "loading"` |
| 364 | 同行圈 Play circle | `PlayPlayerAndCircleViews` (`PlayCircleView`) | ✓ | ✗ `:211` `HStack { ProgressView(); Text("playx.circle.loading") }` while `card == nil` (gate misses the HStack form); `:217` confirming = busy (OK) | ✓ offers | ✓ `:223` | ✓ | fixed (F19) | ✓ | ✓ | ✓ | **→ journey**: `:211` → `CYSkeleton(variant: .card, label: "playx.circle.loading")` |
| 365 | 导演台 Play director | `PlayDirectorView` | ✓ | ✗ same as #363: status section only until `projection` | n/a | ✓ `:21-25` | ✓ | fixed (F19) | ✓ | ✓ | ✓ | **→ journey**: `.detail` skeleton row while `model.projection == nil` and loading |
| 366 | 审核时间线 Creator audit timeline | `PlayCreatorTailViews` | ✓ | ✓ `:236,:256` `CYLoadingStateView(rows:)` (F2) | ✓ `:420-429` with reload | ✓ `:260` 重试 | ✓ | ✓ `.unauthorized` → failed note | ✓ | ✓ | ✓ | — (`:235` audit.unavailable in a row, sheet has close) |
| 367 | 检定 Play check sheet | `PlayRuntimeGapViews` (`PlayCheckSheet`) | ✓ | ✓ `:88` busy during perform (P10) | n/a | ✓ prep failed · 轻点重试 `:148` | ✓ | via host | ✓ | ✓ | ⚠ inline `CYKitCopy` | — |
| 368 | 玩法预览确认 Gameplay preview | `PlayRuntimeGapViews` (`PlayGameplayPreviewSection`) | ✓ | ✓ `:400` busy | n/a | ✓ `:406` 重试原操作 | ✓ | via host | ✓ | ✓ | ⚠ inline copy | — |
| 369 | 高级玩法 Play advanced (kits) | `PlayAdvancedView` | ✓ | via host | ✗ `:221,:236` `playkit.unavailable` inside a sheet with chrome close (OK), no reload | ✓ issue + retry `:55-77` | ✓ `CYScreenOfflineWriteSection` | fixed (F19) | ✓ | ✓ | ⚠ `PlayCloseCopy` inline | — |
| 370 | 限时挑战 Timed challenge kit | `PlayKitTimedChallengeView` | ✓ | n/a (local) | n/a | ✓ invalid config `:147` | ✓ | via host | ⚠ `:124,:306` big timer `minimumScaleFactor(0.5).lineLimit(1)` (numbers, OK) | ⚠ `:219,:223` `Color.white/black` on the "go" state (game art, OWNER RULE 3) | ✓ | — |
| 371 | 玩法偏好 Play preferences / OS summary | `PlayPreferenceViews` | ✓ | ✓ `:247` | ✓ `:256` informational | ✓ `:27-31` | ✓ | fixed (F19) | ✓ | ✓ | ✓ | — |
| 372 | 检定结果 Journey check | `PlayJourneyContentViews` (`PlayJourneyCheckView`) | ✓ | ✓ `:93` working = busy | n/a (probe errors render nothing by design) | ✓ `:70` | ✓ | via host | ✓ (`:205-209` DC track is art) | ✓ | ✓ | — |
| 373 | 共享方案 Shared plan lifecycle | `PlaySharedPlanLifecycleView` | ✓ | ✗ `:23` `Text("sharedPlan.loading")` + `:24` bare `ProgressView()` as the first read | ✓ `:69` | ✓ message + 刷新 `:26` | ✓ | via host | ✓ | ✓ | ✓ | **→ journey**: `.row` skeleton while `projection == nil && busy` |
| 374 | 共享方案任务 Shared plan task | `PlaySharedPlanLifecycleView` (task host) | ✓ | ⚠ unavailable view shows while `validateOperation` runs (no loading) | n/a | ✓ `:239` with toolbar 返回 | ✓ | via host | ✓ | ✓ | ✓ | **→ journey**: show `CYSkeleton(variant: .detail)` until the validation finishes, then the unavailable state |
| 375 | 空间揭示 Spatial reveal kit | `PlayKitSpatialRevealView` | ✓ | ✓ `:37` | n/a | ✓ | ✓ | via host | ✓ | ✓ | ✓ | — |
| 376 | 预制场景 Prefab runtime | `PlayPrefabRuntimeView` | ✓ | ✗ nothing between the notice and `loaded` (scene section absent) | n/a | ✓ `:27`, reconcile `:28` | ✓ | fixed (F19) | ✓ | ✓ | ✓ | **→ journey**: `.detail` skeleton while `!loaded` |
| 377 | 角色视角 Journey role view | `JourneyRoleViewSection` | ✓ | ✓ `:17` | ✓ `:72` | ✓ closed → reopen `:66` | ✓ | via host | ✓ | ✓ | ✓ | — |
| 378 | 原题组 Shared plan R5 host | `PlaySharedPlanR5HostView` | ✓ | ✗ `:41,:102` bare `ProgressView()` while busy, no skeleton on first read | n/a | ✓ retry original `:92` + confirm; ✗ `:14` 原题组暂不可用 has no action on a pushed page | ✓ offline banner `:98` | via host | ✓ | ✓ | ✓ (zh keys with en in catalog) | **→ journey**: `:14` → `RouteUnavailableState(identifier: "sharedPlan.r5.unavailable", title: Text("原题组暂不可用"))` (F11) |
| 379 | 勋章奖励 Play reward badges | `PlayRewardBadgeViews` | ✓ | ✓ `:64` | ✓ `:56` | ✓ `:94` failure + 重试 | ✓ | ✓ `:103` 登录 | ✓ (`:18` confetti is art) | ✓ | ✓ | — |
| 380 | 玩家动作审核 Player action review host | `PlayPlayerActionReviewHost` | via host | via host | via host | via host | ✓ | via host | ✓ | ✓ | ✓ | — (no view of its own) |
| 381 | 小游戏 Native game screen host | `NativeGameScreenHost` | ✓ | ✓ `:278` sending = busy | ✓ `:262,:270` | ✓ issue + retryExact `:255-285` | ✓ `:293` banner | fixed (F19) | ✓ | ✓ | ✓ | — |
| 382 | 计时小游戏 Native timed kit | `NativeGameTimedKit` | ✓ | n/a (local) | n/a | ✓ invalid config `:252` | ✓ | via host | ⚠ `:217` clock `lineLimit(1)` + 0.5 scale (digits, OK) | ✓ | ✓ | — |
| 383 | 漫游体验 Roam experience issue / sample marker | `RoamExperienceComponents` | ✓ | n/a | n/a | ✓ shared `RoamExperienceIssue` CUV + retry | ✓ sample marker `:204` | ✓ `:234` sign-in | ✓ | ✓ | ✓ | — (this is the roam shared state; already on the kit) |
| 384 | 地图首页地点卡 Map home place card | `RoamMapHomePlaceCard` | ✓ | via sheet (#2) | ✓ | via sheet | ✓ | via sheet | ✓ (`:77` 160 pt cover is art) | ✓ | ✓ | — |
| 385 | 收到的邮票 Received stamps | `RoamReceivedStampMetadataView` | ✓ | ✓ `:179,:255` | ✓ | ✓ `:228` page-own failure title + retry, `:267` | ✓ | ✓ `:118` signInRequired → ⚠ text only, no 登录 button | ✓ | ✓ | ✓ | **→ roam**: `:118` use `RoamExperienceIssue(error: APIError.unauthorized)` (has the sign-in action) instead of the meta text |
| 386 | 地址搜索 Roam live address search | `RoamLiveAddressSearch` | ✓ | ✗ `:185` searching = a lone magnifier `ContentUnavailableView` (P42: never a lone icon) | ⚠ `:191` none: no query quoted, no next step (P41) | via remote | ✓ | n/a | ✓ | ✓ | ✓ | **→ roam**: `:185` → `CYSkeleton(variant: .row, label: "search.r3.loading.results")`; `:191` → `ContentUnavailableView.search(text: query)` + "Try a different word" |
| 387 | 故事节点详情 Map public story node | `MapPublicStoryNodeDetailView` | ✓ | ✓ `:61` (⚠ default label) | ✓ `:77` CYStateLayout | ✓ `:68` CYErrorState + retry | ✓ `:52` | via host | ✓ | ✓ | ✓ | — |
| 388 | 官方任务到场 Roam official arrival | `RoamOfficialArrivalSection` | ✓ | ✗ `:127` `ProgressView("roam.official.loading")` first read | n/a | ⚠ `:125` loadFailed is a bare retry button with no failure text | ✓ | via host | ✓ | ✓ | ⚠ `:116` `.font(.footnote)` OK | **→ roam**: `:127` → `CYSkeleton(variant: .row, label: "roam.official.loading")`; `:125` → `RoamExperienceIssue(error:retry:)` |
| 389 | 迷雾地图 Roam fog map | `RoamFogMapView` | ✓ | n/a (local tiles) | n/a | n/a | ✓ | n/a | ✓ | ⚠ `:171` `Color.white` + black shadow puck (map art, OWNER RULE 3: maps keep character) | ✓ | — |
| 390 | 首次发现 Roam first discovery sheet | `RoamFirstDiscoverySheet` | ✓ | n/a | n/a | n/a | ✓ | n/a | ✓ (`:53` 160 pt art) | ✓ | ✓ | — |
| 391 | 天气图层 Map weather layer | `MapWeatherLayer` | ✓ | hidden until read | hidden | hidden (overlay, quiet) | ✓ | n/a | ✓ | ✓ | ✓ | — |
| 392 | 城市大富翁 City game panel | `CityGamePanel` | ✓ | ⚠ `:38` `CYLoadingState()` for first load, quote and send alike (first load should be the board skeleton) | ✓ | ✓ retryExact `:213` + refresh | ✓ | via host | ⚠ `:224` dice `lineLimit(1)` 0.7 (digits, OK) | ✓ | ✓ | **→ roam**: first load (`phase == .loading && snapshot == nil`) → `CYSkeleton(variant: .card, labelText: Text("cityGame.loading", tableName: "CityGame"))`; keep `CYLoadingState` for quoting / sending |
| 393 | 地盘收租 / 赛季 City monopoly territory | `CityMonopolyTerritorySection` | ✓ | ✓ `:410,:429` | ✓ `:407,:426` | ⚠ failure falls back to the skeleton (no error state) | ✓ | via host | ✓ | ✓ | ⚠ `copy(zh,en)` inline | **→ roam**: a failed read keeps `CYSkeleton()` forever; add `CYErrorState` + retry |
| 394 | 城市价值点 City player value node | `CityPlayerValueNodeView` | ✓ | ✓ `:118` | n/a | ✓ `:121` banner + refresh | ✓ | via host | ✓ | ✓ | ✓ | — |
| 395 | 搜索地图（社交） Social roam mounts | `SocialRoamMounts` | ✓ | ✓ `CYLoadMoreRow` | via host | ✓ `:317` retry page | ✓ offline example `:96` | via host | ✓ | ✓ | ✓ | — |

## Matrix — batch 13 (uncovered `.task` files: owner drafts, workshop / mods, club ops, passes, IM, H5, external games; 37)

Columns: loaded · loading · empty · error + retry · offline · signed-out · Dynamic Type · dark · en/zh.

| # | Screen | View | Loaded | Loading | Empty | Error | Offline | Signed-out | DT | Dark | Strings | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 396 | 草稿箱 Owner drafts (Me → creator) | `OwnerDraftBrowserView` | ✓ | ✓ `CYSkeleton` `:57`, `:116` | ✓ `:59` | ✓ `OwnerDraftFailureView` (`ContentUnavailableView` + 重试) `:158` | via root | ✓ `:38` sign-in pill; stale session → `ownerDraft.stale` | ✓ | ✓ | ✓ | — |
| 397 | 全局搜索 host | `SessionGlobalSearchView` | ✓ | via `GlobalSearch*` (batch 1) | via host | via host | via root | ✓ `onSignIn` passed through | ✓ | ✓ | ✓ | — |
| 398 | 入会欢迎语 Club welcome note editor | `ClubWelcomeNoteEditor` | ✓ | ⚠ `:80` bare `ProgressView()` for `.loading` and `.saving` alike | n/a | ⚠ `.notSent` / `.unavailable` are plain text; 刷新保存结果 `:96` is the retry | via root | ✗ `:89` `.revoked` says 请重新登录 but offers no Sign in action | ✓ (`:64` `minHeight` on the editor, OK) | ✓ | ⚠ all copy is inline `locale.pick(zh, en)` (bilingual, not catalog) | **→ club**: first load → `CYSkeleton(variant: .formSection, …)`, saving → `CYBusyLabel` on 保存; `.revoked` → add 登录 (`requestSignIn`) |
| 399 | 安装创作 Mod installation (Me → workshop) | `ModInstallationView` (`ModInstallationEntry`) | ✓ | ✓ `CYSkeleton` `:223`, `:282`, `:372` | ✓ `:37`, `:215` | ✓ `CYErrorState` + retry `:191` | via root | `:37` lock state | ✓ | ✓ | ⚠ `phrase(zh, en)` inline | — (merchant picker is the creator's install target, not merchant center) |
| 400 | H5 小游戏 shell | `H5PlatformShellView` | ✓ | ⚠ `:60` waiting is `CYEmptyState("h5.launchTicket")` (an empty state used as a loader) | n/a | ✗ a failed receipt read keeps the hourglass forever (no error, no retry); ✕ close `:52` is the only way out | via root | via host | ✓ | ✓ | ✓ | **→ journey**: waiting → `CYSkeleton(variant: .detail, label: "h5.launchTicket")`; failed read → `CYStateLayout(kind: .failure, …, primary: 重试)` |
| 401 | 主题通用运营 sheet (club director) | `ClubTopicGenericOpsSheet` | ✓ | n/a (form sheet) | n/a | ✓ notice `club.topic.genericOps.failed` + server line in `dangerText` | via root | via host | ✓ | ✓ | ✓ | — |
| 402 | 模板编辑 Template authoring | `TemplateAuthoringView` | ✓ | via `SessionOwnedTemplateConfigurationView` (#75) | n/a | ✓ | via root | ✓ `:331` `ContentUnavailableView` + 去登录 | ✓ | ✓ | ✗ `:366` `Text(verbatim: "Request: " + …)` English in zh; `:370`, `:376` zh/en picked by `languageCode` (ignores in-app language) | **→ publish**: catalog keys for the request line and the receipt note |
| 403 | 主理人主操作 Club lead primary action | `ClubLeadPrimaryActionView` | ✓ | `:123` checking = busy (P10 OK) | n/a | via `ClubLeadProgressView` | ✓ `allowsOfflineWrites` guard `:164` | via host | ✓ | ✓ | ✓ | — (merchant entries gated `:172`) |
| 404 | Webhook 入站日志 (channel admin) | `NativeWebhookInboundLogView` | ✓ | via entry | ✓ `:22` | ✓ `:50` | via root | via host | ✓ | ✓ | ✓ | — |
| 405 | Webhook 管理 (channel admin) | `NativeWebhookManagementEntry` | ✓ | ✗ `:298` `Section { ProgressView("d7.webhook.loading") }` whenever the coordinator is busy, first load included | ✓ `:366` | ✓ expired `:320` | via root | via host | ✓ | ✓ | ✓ | **→ club**: first load (no subscriptions yet) → `CYSkeleton(variant: .row, labelText: Text(nativeWebhookLocalized("d7.webhook.loading")))`; keep the row for in-place actions |
| 406 | 发布上下文 sheets (mode picker, status row, submission result) | `PublishingContextHandoffViews` | ✓ | n/a | n/a | via host | via root | via host | ✓ | ✓ | ⚠ `:84` `", required"` / `"，必填"` by `languageCode` | **→ publish**: VoiceOver "required" suffix → catalog key |
| 407 | 附近队伍 host | `SessionNearbyTeamView` | ✓ | ✓ `CYLoadingStateView` (F2 skeleton) `:37` | via `NearbyTeamsView` | ⚠ `:47` stale → `CYEmptyState(systemImage: "arrow.clockwise", "nearby.stale")` with no reload action | via root | ✓ `onSignIn` | ✓ | ✓ | ✓ | **→ activity**: stale → `CYStateLayout` with 刷新 primary |
| 408 | 收藏移除 / 恢复 (Me → favorites) | `ProfileFavoriteRemovalView` | ✓ | `:239` working = busy (OK) | n/a | ✓ `CYSectionFailure` + 重试 `:247`, `:160` | via root | via host | ✓ (`:230` `lineLimit(6)` preview) | ✓ | ✓ | — |
| 409 | 举报 / 屏蔽 UGC safety | `UGCSafetyComponents` | ✓ | ✓ `CYSkeleton` `:407` | ✓ `:385` | ✓ `:415` + `ugc.safety.retry` | via root | via host | ✓ (`minHeight: 44` targets) | ✓ | ✓ | — |
| 410 | 创作收入 Mod creator income | `ModCreatorIncomeViews` | ✓ | ✓ `CYSkeleton` `:35`, `:172`; load-more `:76` OK | ✓ `:38`, `:181` | ✓ `:207` + 重读 | via root | via host | ✓ | ✓ | ⚠ `text(zh, en)` inline throughout; `:130` "allocated minor units" is engineering copy | **→ publish**: player-readable amount line (`LocaleDisplay.yuanAmounts`), copy into the catalog |
| 411 | 章节补位邀请 Chapter replacement invitation | `ChapterReplacementInvitationView` | — | — | — | — | — | — | — | — | — | skipped: merchant-only (entries in `NearbyMerchantTopicSections`, `MerchantContentViews`) |
| 412 | 报名优惠 / 收入分配 G6 sections | `G6CapabilityViews` | ✓ | via host | ✓ hidden when empty | ✓ `CYSectionFailure` + 重试 `:199` | via root | ✓ signed-out draws nothing (`:293`) | ✓ | ✓ | ✓ | — |
| 413 | 卡券申诉 Pass appeal | `BundleAppealView` | ✓ | `:85` submitting = busy (OK) | n/a | ✓ `.failed` note + original retry `:185` | via root | ✗ `:110` `.loginRequired` is a warning note with no Sign in action | ✓ | ✓ | ⚠ `phrase(key)` | **→ activity**: `.loginRequired` → `CYStateLayout(kind: .generic, …, primary: (title: "mp.common.signIn", action: requestSignIn))` |
| 414 | 出行人详情 Participant detail | `ParticipantManagementDetailView` | ✓ | ✓ `CYLoadingStateView` (F2) `:27` | n/a | ✓ | ✓ `:25` `.offline` | ✓ `:17` `ProfileParticipantsSignInState` | ✓ | ✓ | ✓ | — |
| 415 | 结算明细 Club settlement detail | `ClubSettlementDetail` | ✓ | ✗ `:297` `ProgressView("club.loading")` page loader (gate misses it: no frame / before-line marker) | ✓ `:321` missing | ⚠ `:298` failure is a plain `Text`; 重试 `:330` is a separate row | via root | via host (forbidden hides retry) | ✓ | ✓ | ✓ | **→ club**: `CYSkeleton(variant: .row, label: "club.loading")` + failure in `CYSectionFailure { … } actions: { 重试 }` |
| 416 | 订单详情 source sections | `ProfileOrderSourceDetailSections` | ✓ | via `ProfileOrdersView` | hidden | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 417 | 审核通过后发布准备 Approved release preparation | `ApprovedReleasePreparationView` | ✓ | ✓ `CYSkeleton` `:59`, `:136` | n/a | ✓ `:67` + 重试 `:69`; exact retry `:162` | via root | ✗ `:65` `.unauthorized` is copy only (no Sign in action) | ✓ | ✓ | ✓ | **→ publish**: `.unauthorized` → add 登录 action |
| 418 | 自由探索目录 Free-explore topic catalog | `FreeExploreTopicCatalogScreen` | ✓ | ✓ `CYLoadingStateView(rows: 3)` (F2) | ✓ | ✓ `CYStateLayout(.failure)` + reload `:64` | via root | ✓ `:59` `CYStateLayout` + 登录 | ✓ | ✓ | ✓ | — |
| 419 | Mod 升级 Mod upgrade (Me → workshop licenses) | `ModUpgradeView` | ✓ | ✓ `CYSkeleton` `:73`, `:608` | ✓ `:147` | ✓ | via root | `:44` unavailable | ✓ | ✓ | ✗ recovery screen `:469`–`:473`, `:587`: `CYHeroHeader(verbatim: "原升级结果恢复")`, `LocalizedStringKey("原升级结果读取许可…")`, `CYPillButton(verbatim: "重新打开原读取范围")`, `DisclosureGroup("当前规则")` — Chinese-only, none in a catalog, so en shows Chinese | **→ publish**: move the four strings into the `ModUpgrade` table with en |
| 420 | 打赏设置 / 我的打赏 Host tips | `HostTipViews` (`HostTipConfigScreen`, `HostTipPlayerScreen`) | ✓ | ✓ `MPLoadSwitch` → `CYLoadingStateView` (F2) | ✓ `:63`, `:204` | ✓ `MPLoadSwitch` failure + 重试 | via root | ✗ `:32`, `:200` `CYEmptyState("hostTip.signedOut")` — a signed-out dead end with no Sign in action | ✓ | ✓ | ✓ | **→ mine**: signed-out → `CYStateLayout(kind: .generic, title: Text("hostTip.signedOut"), primary: (title: "mp.common.signIn", action: …))` |
| 421 | 主理人进度 Club lead progress | `ClubLeadProgressView` | ✓ | ✓ `CYSkeleton(.card)` `:158` | ✓ `:152` | ✓ `:162` + 重试 `:215` | via root | via host | ✓ | ✓ | ✓ | — |
| 422 | 取消活动并退款 Host cancel | `ActivityHostCancelView` | ✓ | ✓ `CYSkeleton(.formSection)` `:144` | n/a | ✓ `:154`, `:172` + 重新检查 | via root | via host | ✓ | ✓ | ⚠ every line is inline `c.t(zh, en)` / `PlayAreaPopupCopy.text` (bilingual, not catalog) | **→ activity** (catalog when next touched) |
| 423 | 频道会话 host Channel message conversation | `NativeChannelMessageConversationHost` | ✓ | via `NativeChannelMessageHostDestination` (F12) | n/a | ✓ image retry `:503` | via root | via host | ✓ | ✓ | ✓ | ⚠ `:261` `ContentUnavailableView("d7.channelChat.sessionUnavailable")` has no action → **→ club**: F11 `RouteUnavailableState(identifier: …, title: Text("d7.channelChat.sessionUnavailable"))` |
| 424 | 活动报告 Club activity report | `ClubActivityReportView` | ✓ | ✓ `CYSkeleton(.row)` `:154` | ✓ | ✓ `:158`, `:168` + 重试 | via root | via host | ✓ | ✓ | ✓ | — |
| 425 | 转赠卡券 Pass transfer | `BundleTransferSendView` | ✓ | ✗ `:48` first load is `progressRow("transfer.loading")` = `HStack { ProgressView(); Text }` behind a helper (F20 can't see through it); `:56` sending = busy OK | n/a | ✓ `:71` | via root | via host | ✓ | ✓ | ⚠ `Cloud05Copy` | **→ activity**: `:48` → `CYSkeleton(variant: .formSection, labelText: text("transfer.loading"))` |
| 426 | 自助开玩 Topic self-play sheet | `TopicSelfPlaySheet` | ✓ | `:90` creating = busy (OK) | n/a | ✓ | via root | via host | ✓ (`:46` 160 pt cover art) | ✓ | ✓ | — |
| 427 | HTML 小游戏目录 / 我的提交 External games | `ExternalGameReviewScreens` | ✓ | n/a (local catalog) | ⚠ `:54`, `:249` plain secondary text, no action | ✗ `:47` 目录没有加载出来 / `:242` 提交列表没有加载出来 are red text with **no retry** | via root | via host | ✓ | ✓ | ⚠ `W8Text.t(zh, en)` inline throughout | **→ journey**: errors → `CYSectionFailure { … } actions: { 重试 }`; empty → `CYEmptyState` |
| 428 | 步数 / 时间窗 hosts | `NativeMotionReminderViews` | ✓ | `:160` working = busy (OK) | n/a | ✓ exact retry `:152` | via root | via host | ✓ | ✓ | ✓ | — |
| 429 | 主题发布状态 Topic publication panels | `TopicPublicationViews` | ✓ | n/a | n/a | ✓ issue lines `:371` | via root | via host | ✓ | ✓ | ✓ | — |
| 430 | 主理人答复 Club story host answer | `ClubStoryHostAnswer` | ✓ | ✗ `:62` `case .loading: HStack { ProgressView(); Text("club.story.answer.loading") }` (now caught by F20) | n/a | ✓ `ContentUnavailableView` | via root | via host | ✓ | ✓ | ✓ | **→ club**: `CYSkeleton(variant: .row, label: "club.story.answer.loading")`, identifier kept |
| 431 | IM 审核记录 section | `IMDriftEntries` | ✓ | ⚠ `:205` section first load in the F20 row form (in-section, so low) | n/a | ✓ `CYSectionFailure` + 重试 | via root | via host | ✓ | ✓ | ✓ | **→ states**: `CYSkeleton(variant: .row, label: "mpd.review.loading")` |
| 432 | 续期意向 Pass renewal intent | `BundleRenewalIntentView` | ✓ | ✗ `:53` `Section { HStack { ProgressView(); text("renewal.loading") } }` while `busy` (first read included; F20 hit) | ✓ | ✓ | via root | via host | ✓ | ✓ | ⚠ `phrase` | **→ activity**: first read → `CYSkeleton(variant: .formSection, labelText: text("renewal.loading"))`; keep a busy label for later reads |


## Matrix — batch 14 (uncovered `.task` files: recovery pages, workshop / mods, club ops, creator, entry door, consent, motion; 33)

Columns: loaded · loading · empty · error + retry · offline · signed-out · Dynamic Type · dark · en/zh.

| # | Screen | View | Loaded | Loading | Empty | Error | Offline | Signed-out | DT | Dark | Strings | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 433 | 收藏券详情 Collection coupon detail (Me → coupons) | `AccountCollectionCouponDetailView` | ✓ | ✓ `CYSkeleton(.detail)` `:22` | via issue | ✓ `AccountCollectionIssueView` + retry `:24` | via root | ✓ `:19` `.login` issue | ✓ | ✓ | ✓ | — |
| 434 | 已领券 Owned coupon read | `OwnedCouponReadSupport` | ✓ | via host | via issue | ✓ | via root | ✓ `:173` `.login` | ✓ | ✓ | ✓ | — |
| 435 | 活动封面 Activity cover authoring | `ActivityCoverAuthoringView` | ✓ | n/a (local pick) | n/a | ✓ rejected → 重试上传 `:228` | via root | via host | ✓ (`:223` image `maxHeight: 240`, art) | ✓ | ✓ | — |
| 436 | 发布恢复 Approved release original recovery (sheet) | `ApprovedReleaseOriginalRecovery` | ✓ | ✗ `:207` `Section { ProgressView(text(.loading)) }` first read; `:239` checking = busy OK | n/a | ✓ storage issue + 重新读取 `:213` | via root | ⚠ `:205` `!isCurrent` → text only (stale session, no Close-and-reopen hint beyond the toolbar Close) | ✓ | ✓ | ⚠ own `ApprovedReleaseOriginalRecoveryText.value(locale:)` table (bilingual, not catalog) | **→ publish**: `:207` → `CYSkeleton(variant: .row, labelText: Text(verbatim: text(.loading)))`, identifier kept |
| 437 | 主题审核申请 Approved topic review request | `ApprovedTopicReviewRequestView` | ✓ | ✓ `CYSkeleton` `:174` | n/a | ✓ 重新读取 `:165`, exact retry `:198` | via root | ✗ `:171` `.unauthorized` → `stateCopy` text + art, **no Sign in** | ✓ (`:225` art 84/120 by AX size) | ✓ | ✓ | **→ publish**: `.unauthorized` → F21 `CYSignInRequiredState(identifier: "topicReview.unauthorized", title: Text("topicReview.unauthorized"))` |
| 438 | 城市任务结果恢复 City neutral task result recovery | `CityNeutralTaskResultRecoveryView` | ✓ | ✓ `CYSkeleton` `:15` | n/a | via host | via root | via host | ✓ | ✓ | ⚠ `:17` loading label `ChannelCopy.text("正在读取", …)` inline | **→ journey** (catalog when next touched) |
| 439 | 城市定向恢复 City orientation original recovery | `CityOrientationOriginalRecoveryView` | ✓ | ✓ `CYSkeleton` `:61` | n/a | ✓ `PlayExperienceIssueView` `:12` (F19: `.unauthorized` → 登录) | via root | ✓ via F19 | ✓ | ✓ | ✓ | — |
| 440 | 俱乐部运营治理 Club ops governance sections | `ClubOpsGovernanceSections` | ✓ | via host (`ClubReadScreen`, F5) | ✓ `ContentUnavailableView` `:135`, `:301`, `:379` | via host | via root | via host | ✓ | ✓ | ✓ (`—` → `growth.unknownValue` `:483`) | — |
| 441 | 创作工作室 Creator studio mount | `CreatorStudioMount` | ✓ | via host | ✓ `:98` no topics | ✓ `:111` + `creatorStudio.retry` | via root | ✓ `:86` 登录 via `signedOutAction` (private copy of F21) | ✓ | ✓ | ✓ | — (may adopt F21 when next touched) |
| 442 | 俱乐部帖子图集 Club post image gallery | `ClubPostImageGallery` | ✓ | ✓ per-image `ProgressView("square.imageLoading")` (in-place image placeholder, F15 exempt) | n/a | ✓ per-image 重试 `:55`, `:114`, `:169` (44 pt) | via root | via host | ✓ | ✓ | ⚠ `:224` VoiceOver "Image n of m" via `ChannelCopy.text(zh, en)` | — |
| 443 | 主题导演运营 Club topic director ops | `ClubTopicDirectorOpsSections` | ✓ | via host | n/a | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 444 | 自由探索套票读取 Free-explore bundle read entry | `FreeExploreBundleReadEntry` | ✓ | ✓ `FreeExploreBundleLoadingSkeleton` / `CYSkeleton(.detail)` `:91` | n/a | ✓ `:73` + 恢复 | via root | ✗ `:63` `.stale` (account changed) `CYEmptyState` with **no action** — dead end | ✓ | ✓ | ✓ | **→ activity**: `:63` → F11 `RouteUnavailableState(identifier: "freeExploreBundle.read.stale", title: Text("stale", tableName: "FreeExploreBundleLaunch"))` |
| 445 | 自由探索回执 Free-explore receipt resolve | `FreeExploreReceiptResolveScreen` | ✓ | ✓ `CYLoadingStateView(rows: 3)` (F2) `:39` | n/a | ✓ `:60` server msg + 刷新 | via root | ✓ `:43` `CYStateLayout` + 登录 | ✓ | ✓ | ✓ (`刷新` key has en "Refresh") | — |
| 446 | 成长中心 issue view (shared by growth pages) | `GrowthCenterComponents` | ✓ | via host | via host | ✓ `:49` + `growth.retry` | ✓ `:30` wifi.slash + retry | ✓ `:36` `auth.signIn` | ✓ | ✓ | ✓ | — |
| 447 | 首页 AI 展示卡 Home AI showcase card | `HomeAIShowcaseCard` | ✓ | n/a (local catalog / reviewed copy, refresh on scene phase `:232`) | hidden when nothing to show | n/a | via root | n/a | ✓ | ✓ | ✓ | — |
| 448 | 游戏内频道入口 In-game channel entry rows | `InGameChannelEntryViews` | ✓ | `:228` `ProgressView().controlSize(.small)` = opening busy in the row (OK) | n/a | via host | via root | via host | ✓ (`minHeight: 44`) | ✓ | ✓ | — |
| 449 | 账户发布 R9 mounts | `AccountPublishR9Mounts` | ✓ | via mounted screens | via mounted | via mounted | via root | via mounted | ✓ | ✓ | ✓ | — |
| 450 | 节点到达规则 Project node arrival page | `ProjectNodeArrivalPage` | ✓ | ⚠ `:227` `Label { "mpPublish.rules.mode.loading" } icon: { ProgressView() }` (section-level, in a form: acceptable) | n/a | ✓ `:233` + 重试 | via root | via host | ✓ | ✓ | ✓ | — |
| 451 | 评价撰写 Review star + photo composer | `PlayerContentRound2Views` | ✓ | n/a | ✓ `ContentUnavailableView` `:116`, `:201` | via host | via root | via host | ✓ (`:271` `frame(height: 0)` is a scroll anchor) | ✓ | ✓ (zh-literal keys `%lld 星`, `选择图片…`, `更多` all have en) | — |
| 452 | 地图内容搜索 Map search player view | `MapSearchPlayerViews` | ✓ | ⚠ no first-load placeholder (list stays empty while `loading`) | ⚠ no empty state for zero results | ✓ `:115` "Try this page again" text, **no retry button** (re-search only) | via root | ✓ `:113` account copy | ✓ | ✓ | ⚠ every line `PlayerCapabilityCopy.text(zh, en)` inline | **→ home**: first load → `CYSkeleton(variant: .row, …)`; zero results → P41 `ContentUnavailableView.search(text:)`; failure → `CYSectionFailure` + 重试 |
| 453 | 模组已安装正文 Mod installed text read | `ModInstalledTextReadView` | ✓ | ✓ `CYSkeleton` `:69` | ✓ `:67` | ✓ `:75` + 重读 | via root | via host | ✓ | ✓ | ✗ every line `zh ? "…" : "…"` by `languageCode` (ignores the in-app language), not catalog; copy is engineering-grade ("qmod", "原安装快照") | **→ publish**: catalog + player-readable copy |
| 454 | 模组版本举报 Mod owned content report | `ModOwnedContentReportView` | ✓ | ✓ `CYSkeleton` `:48` | ✓ `:60` | ✓ `:52` + 重读 `:56` | via root | via host | ✓ | ✓ | ✗ `text(zh, en)` by `languageCode`; **raw field names shown to players**: `:121` `AuditTask`, `:124` `AuditRecord`, `:127` `auditStatus` (P1 review risk: engineering text in Release) | **→ publish**: localized labels (审核任务 / Review task …) + catalog |
| 455 | 模组结算 Mod settlement | `ModSettlementViews` | ✓ | ✓ `CYSkeleton` `:54`, `:130`; load-more `:86` | ✓ | ✓ `ModSettlementIssueView` + 重试 `:197` | via root | via issue | ✓ | ✓ | ✗ `:47`, `:51`, `:82` zh/en by `languageCode`; `:74` amount as `currency + " " + amount + " minor units"` (raw minor units) | **→ publish**: `LocaleDisplay.yuanAmounts` for the amount; catalog |
| 456 | 场地运营 Mod venue operations | `ModVenueOperationsView` | ✓ | ✓ `CYSkeleton` `:54` | ✓ `:140` | ✓ exact retry `:116` | via root | ✓ `:66` session changed → reopen | ✓ | ✓ | ✗ ~60 inline `t(zh, en)` lines; engineering copy shown: `:112` "UNKNOWN：…", `:168` "POI <id>", `:178` ISO 8601 hint, `:199` "毫秒 / milliseconds" | **→ publish** (venue-owner tool reached from a mod install; if this is merchant-side in practice, gate it with `merchantCenterEnabled` instead) |
| 457 | AI 对话记录设置 NPC chat data settings entry | `NPCChatDataReadSettingsEntry` | ✓ | via `NPCChatDataView` (batch 6) | ✓ `:68` 还没有对话记录 | ✓ `:93` | via root | via host | ✓ | ✓ | ⚠ `MemberPopupCopy.text(zh, en)` inline | — |
| 458 | 入口落地 Entry door landing (deep link / poster code) | `NativeEntryLandingView` | ✓ | ⚠ `:156` `ProgressView("door.resolving")` full page while a door resolves (route resolution, short) | n/a | ✓ `:137` failure + 登录 for `door.signInDetail` | via root | ✓ `:47` team sign-in, `:146` | ✓ | ✓ | ✓ | **→ nav**: `:16` `ContentUnavailableView("door.disabled")` has no action → F11 `RouteUnavailableState(identifier: "door.disabled", title: Text("door.disabled"))`; `:156` → `CYSkeleton(variant: .detail, label: "door.resolving")` |
| 459 | 返回首页 Native home return section | `NativeHomeReturnSection` | ✓ | `:44` busy in section (OK) | n/a | ✓ `:56` exact retry | via root | via host | ✓ | ✓ | ✓ (`:99` `(\(seconds)s)` suffix is language-neutral) | — |
| 460 | 进度隐私 Native progress privacy | `NativeProgressPrivacyView` | ✓ | ✗ `:55` one bare `ProgressView()` for `.loading` and `.saving` alike (first load has no placeholder rows) | n/a | ✓ `:83` | via root | via host | ✓ | ✓ | ✓ | **→ mine**: `.loading` → `CYSkeleton(variant: .formSection, label: "objects.loading")`; keep the busy spinner for `.saving` |
| 461 | Webhook 投递日志 (channel admin) | `NativeWebhookDeliveryLogView` | ✓ | via entry (#405) | ✓ `:24` | ✓ `:72` + per-delivery 重试 `:51` | via root | via host | ✓ | ✓ | ✓ | — |
| 462 | 动效 r2 流程 / 奖励 / 路线回放 (level A) | `MotionR2Flows`, `MotionR2Rewards`, `NativeR2RouteReplay` | ✓ | n/a (local motion) | ✓ `RouteReplay:76` no route | n/a | n/a | n/a | ✓ | ✓ (`Flows:43` black scrim over art, `RouteReplay:299` white symbol on tint — both on art, OK) | ✓ (`Rewards:297` Chinese is `#Preview` only) | — |
| 463 | 个人头像 Profile current avatar | `ProfileCurrentAvatarView` | ✓ | `:64` 112 pt image placeholder spinner (image slot, OK) | n/a | ✓ `:60` 重试 | via root | via host | ✓ (`:49` 120 pt avatar art) | ✓ | ✓ | — |
| 464 | 作废分享链接 Roam player extras (revoke share links) | `RoamPlayerExtrasViews` | ✓ | n/a | n/a | via result | via root | via host | ✓ | ✓ | ⚠ `PlayerCapabilityCopy.text(zh, en)` inline | — |
| 465 | 发布者生命周期 Publisher lifecycle | `SessionPublisherLifecycleView` | ✓ | ✓ `CYSkeleton` `:35` | n/a | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 466 | 地点待办 Topic location to-dos (editor) | `TopicLocationTodosSection` | ✓ | n/a | ✓ summary | via result | via root | via host | ⚠ `:156` place `lineLimit(1)` (truncates long addresses at AX sizes) | ✓ | ⚠ `W8Text.t(zh, en)` inline; `:121` `MerchantAreaCopy` reused on a player editor | **→ publish**: `:156` drop `lineLimit(1)` (or `2` + full text in the a11y label) |
| 467 | 主题参与剧情 Topic story participation host | `TopicStoryParticipationHost` | ✓ | ✗ `:58` `CYLoadingState().frame(minHeight: 120)` as the page loader (spinner) | n/a | via host | via root | via host | ✓ | ✓ | ⚠ `W8Text.t` | **→ publish**: `CYSkeleton(variant: .detail, label: "cy.state.loading")` |
| 468 | 属性作者项目 Native attribute author project host + condition editor | `NativeAttributeAuthorProjectHost`, `NativeAttributeAuthorConditionEditor` | ✓ | ✗ `Host:300`, `Editor:54` `else if loading { ProgressView() }` — bare, no words (P42 + P10) | n/a | ✓ `Host:304` 重新读取 | via root | via host | ✓ | ✓ | ✓ | **→ publish**: `CYSkeleton(variant: .formSection, label: "cy.state.loading")` |
| 469 | 使用记录同意 Usage consent evidence read (Settings → privacy) | `UsageConsentReadView` | ✓ | ✗ `:38` bare `ProgressView()` row while the first read runs | ✓ `:44` | ⚠ `:39` failure text, no retry button (the read button above re-reads) | via root | via host | ✓ | ✓ | ✓ | **→ nav**: `:38` → `CYSkeleton(variant: .row, labelText: usageEvidenceText("usageEvidence.loading"))` (add the key if missing) |
| 470 | 俱乐部系列结果 / 角色分配 / 撤销恢复 sections | `ClubSeriesOriginalResultSection`, `ClubRoleAssignmentRecoverySection`, `ClubRoleRevocationRecoverySection` | ✓ | ⚠ `Series:39` bare `ProgressView()`; `RoleAssign:24`, `RoleRevoke:24` labelled spinner for the first read (in-section, low) | n/a | ✓ | via root | via host | ✓ | ✓ | ✓ | **→ club** (low): first read → `CYSkeleton(variant: .row, labelText: …)` |
| 471 | 群二维码 Club group code | `ClubGroupCodePresentation` | ✓ | via host | n/a | ✓ image 重试 `:57` | via root | via host | ✓ | ✓ (`:32` white behind the QR code is required for scanning) | ✓ | — |
| 472 | 票券卡 E1 ticket card (wallet / detail) | `E1TicketCard` | ✓ | via host | n/a | via host | via root | via host | ✓ `:73` art 96/196 by AX size | ✓ | ⚠ `c.t(zh, en)` inline | — |
| 473 | 使用模板 Topic template use section | `TopicTemplateUseSection` | ✓ | `:69` copying = busy (OK) | n/a | ✓ `:71` 查询复制结果 | via root | via host | ⚠ `:163` credit `lineLimit(1)` (caption, has a11y label) | ✓ | ⚠ `W8Text.t` | — |
| 474 | 报名收款就绪 Registration payment readiness | `RegistrationPaymentReadinessSection` | ✓ | `:36` checking = busy row (OK) | n/a | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 475 | 媒体图集 Native media gallery | `NativeMediaGallery` | ✓ | `:135` image placeholder (OK) | ✓ `:68` | ✓ `:133` 重试 | via root | via host | ✓ | ✓ | ✓ | — |

Gate candidate checked and **not applied**: `if <x>loading/busy { ProgressView() }` (bare, in-row) has 33 hits across App, but most are busy
or load-more rows (`loadingMore`, `busy` on a submit), so it can't be told apart from a page loader by pattern; the real
first-load ones (#460, #468, #469, #470) are hand-offs above.

## Matrix — batch 15 (uncovered `.task` files: publish editor sections, AccountPublish R8 mounts, media previews, IM cards, pickers, mod installation, consent rows; 34)

Columns: loaded · loading · empty · error + retry · offline · signed-out · Dynamic Type · dark · en/zh. Offline = root
`.sessionOfflineBanner`; signed-out = host / issue view → root sign-in, unless noted. Fixture hosts (`*Fixture*`,
`DesignFixtures/`), models, modifiers and artwork files from the uncovered list are not screens and have no row.

| # | Screen | View | Loaded | Loading | Empty | Error | Offline | Signed-out | DT | Dark | Strings | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 476 | 话题 / 路线选择器 Contextual topic + route pickers (IM chat 插入话题 / 路线) | `ContextualPickers` | ✓ | ✗ `:17`, `:87` `List { if busy { ProgressView("topic.loading") }` first-load row (now caught by F22) | ✓ `:20` `ContentUnavailableView` 没有找到路线 · 换个关键词试试 | ✓ `:20` 路线没有加载 · 重试; `:88` topic picker retry is a bare `Button("action.retry")` row | via root | via host | ✓ | ✓ | ✓ | **→ activity**: `CYSkeleton(variant: .row, label: "topic.loading")` at both sites; topic-picker failure → the same `ContentUnavailableView` + 重试 as the route picker |
| 477 | 参与详情 Participation detail (re-check #126) | `PlayerJourneyViews` `ParticipationDetail…` | ✓ | ✗ `:496` `List { if loading { ProgressView("playerJourney.parity.detailLoading") }` (F22) | ✓ via issue | ✓ `ParticipationIssueView` retry + back `:497` | via root | ✓ `signIn` `:497` | ✓ | ✓ | ✓ | **→ mine** `CYSkeleton(variant: .detail, label: "playerJourney.parity.detailLoading")` (MP `subpackageMember/mycanyuinfo`) |
| 478 | 玩法预设 Gameplay preset section (publish) | `GameplayPresetSection` | ✓ | ✗ `:34` labelled `ProgressView { 正在读取预设 }` section loader (`phase == .loading` guard on the line before: no gate marker) | ✓ `:36` + retry | ✓ `:39` + retry | via root | ⚠ `client == nil` → 预设列表还不能读取 `:32`, no action | ✓ | ✓ | ⚠ inline `W8Text.t` | **→ publish**: `CYSkeleton(variant: .row, labelText: …)`; `client == nil` while signed out → `CYSignInRequiredState` |
| 479 | 剧情规则 Chapter story rules editor | `ProjectEditChapterRulesSection` | ✓ | n/a `:45` bare spinner while a local model is built in `.task` (no read, one frame) | n/a | n/a | n/a (local) | via host | ⚠ `:46` `minHeight: 120` on the placeholder only | ✓ | ⚠ inline `W8Text.t` title | — |
| 480 | 玩法规则 进行方式 Theme rules mode card | `ProjectEditThemeRulesSection` | ✓ | ✓ `:218` footer label + small spinner beside the live rows (in-place) | n/a | ✓ `:224` matrixFailed + 重试 | via root | via host | ✓ | ✓ semantic `dangerText` | ✓ | — |
| 481 | 玩法设置 Play setup rows | `ProjectEditPlaySetupRows` | ✓ | n/a (draft rows) | ✓ `:4` empty-value rows | n/a | n/a | via host | ✓ | ✓ | ✓ | — |
| 482 | 申请人 Team detail applicants (R8 mount) | `AccountPublishR8Mounts` `TeamDetailApplicantsHost` | ✓ | ✓ `.loading` state handed to `TeamDetailGapApplicantsSection` | ✓ section | ✓ `onRetry` `:72` | via root | via host | ✓ | ✓ | ✓ | — |
| 483 | 角色 / 外观 Project edit cast + look (R8 mounts) | `AccountPublishR8Mounts` `ProjectEditCastHost`, `ProjectEditLookHost` | ✓ | n/a (draft data) | ✓ | n/a | n/a | via host | ✓ | ✓ | ✓ | — |
| 484 | 地点详情 Roam POI detail (R8 mount) | `AccountPublishR8Mounts` `RoamPOIDetailHost` | ✓ | n/a (seeded from the POI) | n/a | `:60` no seed → nil route | via root | via host | ✓ | ✓ | ✓ | — |
| 485 | 发布活动 主办方 Activity organizer read | `AccountPublishR8Mounts` `ActivityPublishOrganizerHost` | ✓ | n/a (section hidden until read) | n/a | ✓ `:747` `ContentUnavailableView` + 重试 | via root | via host | ✓ | ✓ | ✓ (`重试` key in `Localizable` with en) | — |
| 486 | 邀请卡 保存图片 Team invite image save | `AccountPublishR8Mounts` `TeamInviteImageSaveRow` | ✓ | ✓ `:777` busy (small) | n/a | ✓ `:862` 重试 | via root | via host | ✓ | ✓ | ✓ | — |
| 487 | 我的资料编辑 Own profile composer (R8 mount) | `AccountPublishR8Mounts` `OwnProfileComposerHost` | ✓ | `:838` row spinner beside its label (in-place) | ✓ | ✓ | via root | via host | ✓ | ✓ | ✓ | — |
| 488 | 路线卡预览 IM route card preview | `IMCardPreviewViews` `IMRouteCardPreview` | ✓ | ✓ `:75` row spinner inside the card (in-place) | n/a | ✓ `:59` `ContentUnavailableView` + `messaging.retry` | via root | via host | ✓ | ✓ | ✓ | — |
| 489 | 位置卡地图 IM location card map | `IMCardPreviewViews` `IMLocationCardMap` | ✓ | n/a (static map) | n/a | n/a | n/a | n/a | ✓ | ✓ system map | ✓ | — |
| 490 | 主题封面 Owned topic cover author | `OwnedTopicCoverAuthorView` | ✓ | ✓ `CYSkeleton` | n/a | ✓ retry (6) | via root | ✓ `signIn` | ✓ | ✓ | ✓ | — |
| 491 | 主题封面图 Owned topic cover image | `OwnedTopicCoverImageView` | ✓ | ✓ `CYSkeleton` | n/a | ✓ retry | via root | via host | ✓ | ✓ | ✓ | — |
| 492 | 节点图片 Project node image author | `ProjectNodeImageAuthorView` | ✓ | ✓ `:82` busy (upload / review) | n/a | ✓ unknown text `:83` | via root | via host | ✓ | ✓ | ✓ tabled | — |
| 493 | 节点总览 Project draft node overview | `ProjectDraftNodeOverview` | ✓ | n/a (local draft) | ✓ `:124` empty draft | n/a | n/a | via host | ✓ | ✓ | ✓ tabled | — |
| 494 | 主题媒体 Topic media picker / upload | `ProjectTopicMediaPresentation` | ✓ | n/a (picker) | n/a | ✓ `.failed` / `.unknown` states | via root | via host | ✓ | ✓ | ✓ | — |
| 495 | 我的媒体 图片 / 音频 / 模型预览 Own media previews | `OwnMediaImagePreviewView`, `OwnMediaAudioPreviewView`, `OwnMediaModelPreviewView` | ✓ | ✓ `CYSkeleton` | n/a | ✓ retry (2–3 each) | via root | via host | ⚠ `OwnMediaModelPreviewView:235` 3D viewport `height: 300` (art, text unfixed) | ✓ | ✓ | — |
| 496 | 当前媒体预览 Profile current media preview | `ProfileCurrentMediaPreview` | ✓ | ✓ `:369` image placeholder (in-place) | ✓ `:157` `ContentUnavailableView` | ✓ retry (11) | via root | via host | ✓ | ✓ | ✓ | — |
| 497 | 审核提示 Profile current review notice | `ProfileCurrentReviewNotice` | ✓ | n/a (local) | n/a | n/a | n/a | n/a | ✓ | ✓ | ✓ | — |
| 498 | 本地封面 Profile local cover | `ProfileLocalCoverSection` | ✓ | ✓ `:193` selecting (busy) | ✓ `:264` `ContentUnavailableView` | ✓ `:194` invalid + retry | via root | via host | ✓ (`:259` `minHeight: 360` on the cover art only) | ✓ | ✓ | — |
| 499 | 昵称建议 Nickname suggestions | `ProfileNicknameSuggestionsSection` | ✓ | ✓ `:48` suggesting (busy, in a form) | n/a | ✓ retry | via root | via host | ✓ | ✓ | ✓ tabled | — |
| 500 | 裁剪 Mini crop | `MiniCropView` | ✓ | ✓ `:88` MP 正在准备图片 wait (in-place until measured) | ✓ `ContentUnavailableView` | ✓ retry (7) | n/a (local) | n/a | ✓ | ✓ | ✓ | — |
| 501 | 模组安装 模板 / 问答 / 已存排练 Mod installation editors | `ModInstallationTemplateEditorView`, `ModInstallationQaEditorView`, `ModInstallationSavedRehearsalView` | ✓ | ✓ `CYSkeleton` `:140`, `:142` | ✓ `ContentUnavailableView` | ✓ `retryOriginal` | via root | via host | ✓ | ✓ | ✓ | — |
| 502 | qmod 导入 Qmod author import | `QmodAuthorImportView` | ✓ | n/a (local file read, cancel / replace) | ✓ | ✓ inspection issues + recheck | n/a (local) | n/a | ✓ | ✓ | ✓ | — |
| 503 | 预制件预览 Prefab preview | `PrefabPreviewView` | ✓ | n/a (local) | n/a | n/a | n/a | ✗ `:61` no session → `message = "templateAuthor.signIn"` text and a disabled form, no action | ✓ | ✓ | ✓ | **→ publish**: no session → `CYSignInRequiredState(identifier: "templateAuthor.prefab.signIn", …)` (F21) |
| 504 | 玩家预览 Template player preview pager | `TemplatePlayerPreviewPager` | ✓ | n/a (preview) | ✓ empty-step copy | ✓ `PlayerPreviewFailurePage` + retry `:68` | n/a | n/a | ✓ (`:37` `minHeight: 340`, grows) | ✓ | ✓ `ConfigR4Text` | — |
| 505 | 漫游 历史 远端状态 Roam history remote banner | `RoamHistoryRemoteStatusBanner` | ✓ | n/a (probe, silent) | n/a | ✓ `:16` tap-to-retry row, 44 pt | via root | ✓ `:39` unauthorized → hidden (host owns sign-in) | ✓ | ✓ | ✓ | — |
| 506 | 漫游 印章照片 / 保存 / 分享链接 Roam stamp photo strip, slip saver, share link | `RoamStampPhotoStrip`, `RoamStampSlipPhotoSaver`, `RoamShareLinkRow` | ✓ | ✓ busy rows `:86`, `:32` (saving / publishing, P10) | ✓ | ✓ retry | via root | via host | ✓ (`minHeight: 44` targets) | ✓ | ✓ | — |
| 507 | 营销授权 Marketing consent offer row | `MarketingConsentOfferRow` | ✓ | ✓ `:31` saving | n/a | ✓ `:38` 重试 | via root | ⚠ `:72` `.unauthorized` shows the network-failed text with 重试 (retry can't succeed signed out) | ✓ | ✓ | ✓ | **→ activity**: `.unauthorized` → `rootSignIn` action (or `CYSignInRequiredState` row) |
| 508 | 支付返回确认 Payment provider return sheet | `PaymentProviderReturnSheet` | ✓ | ✓ `:17` checking (busy, P10) | n/a | ✓ `.failed` + 完成 | via root | ✓ `.accessDenied` finishes the sheet `:37` (host routes) | ✓ | ✓ | ✓ | — |
| 509 | 报名 App 支付行 Registration app-pay rows | `RegistrationAppPayRows` | ✓ | ✓ `:86`, `:119` opening / checking rows (busy) | ✓ | ✓ | via root | via host | ✓ | ✓ | ⚠ inline `c.t(zh, en)` | — |
| 510 | 社团 成员操作卡 Club ops member action card | `ClubOpsMemberActionCard` | ✓ | n/a (hidden until read, MP `wx:if members.length`) | ✓ hidden when empty (MP) | ✓ `failed` → fallback section | via root | via host (`access.authorizationGeneration` re-reads) | ✓ | ✓ | ✓ | — |
| 511 | 奖励详情 Non-cash reward facts | `NonCashRewardDetailReadSupport` `NonCashRewardReadFactsView` | ✓ | via host | ✓ | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 512 | H5 启动 / 父壳 H5 launch producer + parent shell | `H5LaunchProducerView`, `H5ShellParentFlowView` | ✓ | ✓ `CYSkeleton` (shell) | n/a (shell presented only when the launch exists) | via shell | via root | via host | ✓ | ✓ | ✓ | — |
| 513 | 银行提现 Session bank withdrawal | `SessionBankWithdrawalView` | ✓ | via context (wallet kit) | via kit | via kit | via root | via host | ✓ | ✓ | ✓ | — |

Not screens (support / infra in the uncovered list, no row): `ChapterVideoCover` (`AsyncImage` placeholder), `PlayerFeedImage`,
`RetainedPublicReviewImages`, `CloudB3Production`, `CitySessionWiring`, `EditorKitFeedback`, `PlayThemePresentation`,
`USAppleSignInButton`, `PlayNavBubbleOverlay`, `WelcomeSampleRouteMap`, `ExternalGameSession` (modifier), `AICharacterPresence`.

## Matrix — batch 16 (re-check of batches 11–15 + uncovered views without `.task`: IM sheets, play kits, club panels, official, payment rows, scanner, mini bar; 30)

Columns as batch 15. Offline = root `.sessionOfflineBanner`; signed-out = host / issue view → root sign-in, unless noted.
Merchant-only `PlayerContentRound4Views` (`MerchantLocationMapPickerSheet`, merchant apply) is gated off and has no row.
`PlayerJourneyReadBindings` and `GlobalSearchLinksAndTemplates` are readers / routing, not screens.

| # | Screen | View | Loaded | Loading | Empty | Error | Offline | Signed-out | DT | Dark | Strings | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 514 | 礼物订单 Gift order deep link | `MPParityPassSession` `MPParityRegistrationOrder` | ✓ via `ProfileOrderDetailView` | via host | n/a | fixed `:478` bad id → `RouteUnavailableState` (F23) | via root | ✓ `PlayerJourneySignInSheet` `:465` | ✓ | ✓ | ✓ | — |
| 515 | 聊天信息 / 新聊天 / 发图 / 发位置 / 发路线 IM expanded sheets | `IMExpandedViews` | ✓ | ✓ busy rows `:325`, `:565`, `:668`, `:776`, `:877` (submitting / uploading / sending, P10) | ✓ | ✓ `:364` `CYSectionFailure` + `messaging.retry` | via root | via host | ✓ | ✓ | ✓ | — (`:314`, `:575`, `:678`, `:754`, `:856` unavailable states sit in sheets with a Cancel toolbar item, so not dead ends) |
| 516 | 合作 流程 / 权益 Cooperation flow editors | `CooperationFlowEditors` | ✓ | ✓ `CYSkeleton` `:686`; `:56`, `:394` busy | ✓ `:670` `ContentUnavailableView` | ✓ `:683` 重试 | via root | via host | ✓ | ✓ | ✓ | — |
| 517 | 侦探 / 猜词 Play kit Questo (suspects, hangman) | `PlayKitQuestoViews` | ✓ | via `PlayKitScreen` | n/a | ⚠ `:62`, `:422` `playkit.configurationInvalid` with no action (inside the kit screen, which keeps its back button) | via root | via host | ✓ (`:585`, `:680` fixed heights on art only) | ✓ | ✓ | — (low) |
| 518 | 玩法组件 Play kit screen | `PlayKitScreen` | ✓ | ✓ `:296` sending (busy) | ✓ `:192` `CYEmptyState` | ✓ `PlayExperienceIssueView` (F19 sign-in) `:189`; `:375` image retry | via root | ✓ F19 | ✓ | ✓ | ✓ | — |
| 519 | 个人 拍照 / 扫码 题 Play kit personal forms | `PlayKitPersonalForms` | ✓ | ✓ `:265`, `:351` working / judging (busy) | n/a | ✓ `PlayExperienceIssueView` `:293`, `:359` | via root | ✓ F19 | ✓ | ✓ | ✓ | — |
| 520 | 传感器挑战 Sensor challenge | `PlayKitSensorChallengeView` | ✓ | n/a (determinate progress `:169`, `:200`) | n/a | via kit | n/a (local sensor) | via host | ✓ | ✓ | ✓ | — |
| 521 | 提示阶梯 Play help ladder | `PlayHelpLadderPanel` | ✓ | ⚠ `:292` receipt read is a `CYLoadingState` spinner in the panel (in-panel, low); `:178` busy | n/a | ✓ `:285` receipt unavailable text | via root | via host | ✓ | ✓ | ✓ | **→ journey** (low): `:292` → `CYSkeleton(variant: .row, label: "playHelp.receipt.loading")` (add the key) |
| 522 | 系列赛 日程编辑 Club series schedule editor | `ClubSeriesScheduleEditor` | ✓ | n/a (local draft, host reads) | ✓ | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 523 | 剧情规则 Story rule editor | `StoryRuleEditorView` | ✓ | n/a (local) | ✓ `:397` `CYEmptyStateView` | n/a | n/a | via host | ✓ | ✓ | ✓ | — |
| 524 | 模板 配置 / 根编辑 Template creator configuration + root authoring | `TemplateCreatorConfigurationView`, `TemplateRootAuthoringView` | ✓ | n/a (draft forms) | ✓ | via host | n/a | via host | ✓ | ✓ | ✓ | — |
| 525 | 发布 R4 补齐 AccountPublish gap R4 views | `AccountPublishGapRound4Views` | ✓ | n/a (draft rows) | ✓ | n/a | n/a | via host | ✓ | ✓ | ✓ | — |
| 526 | 俱乐部 操作面板 Club action panel (join / leave / apply) | `ClubActionPanel` | ✓ | ✓ `:123`, `:314` working (busy) | n/a | ✓ | via root | ✓ `:79–81`, `:286` 登录 via `onSignIn ?? rootSignIn` | ✓ | ✓ | ✓ | — |
| 527 | 俱乐部 托管项目 Club managed projects | `ClubManagedProjectsSection` | ✓ | ✓ `CYSkeleton` `:140` | ✓ `:179` `ContentUnavailableView` | ✓ `:144`, `:171` + retry | via root | via host | ✓ | ✓ | ✓ | — |
| 528 | 地点 收藏 / 打卡 Roam POI actions | `RoamPOIActions` | ✓ | ✓ `:285`, `:300` working (busy) | n/a | ✓ `:411`, `:419`, `:435` 重试 44 pt | via root | ✓ `:420–426` 登录 → 我的 tab | ✓ | ✓ | ✓ | — |
| 529 | 扫一扫 QR scanner | `NativeQRScanner` | ✓ | ✓ `:42`, `:44`, `:99` checking / permission / finishing words (busy, P10) | n/a | ✓ `:82–87` failure + 重试; restricted / unsupported / denied states | n/a (camera) | n/a | ✓ | ✓ | ✓ | — |
| 530 | 官方活动 审核操作 Official action sheet | `OfficialActionViews` | ✓ | ✓ `:77` working (busy) | n/a | ✓ `:267` 重试 | via root | via host | ✓ | ✓ | ✓ | — (`:27` stale sits in a sheet with Cancel) |
| 531 | 官方 邀约 Official private inbox | `OfficialPrivateViews` | ✓ | ✓ F6 `OfficialReadScreen` skeleton | ✓ `:25` `ContentUnavailableView` | ✓ host issue copy + retry | via root | ✓ `onLogin` | ✓ | ✓ | ✓ | — |
| 532 | 进行中 迷你条 Active session mini bar (P21) | `ActiveSessionMiniBar` | ✓ | n/a | hidden when no session | n/a | n/a | n/a | ⚠ `:129`, `:133` `lineLimit(1)` (mini-bar pattern; full text in the row's a11y label) | ✓ | ✓ | — |
| 533 | NPC 商店对话 Shop NPC chat | `ShopNPCView` | ✓ | via host (`ShopNPCSessionHost`, #batch 11 → journey) | ✓ | ✓ `:289` 重试 | via root | via host | ✓ | ✓ | ✓ | — |
| 534 | 计时排练 Template timer rehearsal | `TemplateTimerRehearsalView` | ✓ | n/a (determinate `:143`) | n/a | n/a | n/a (local) | n/a | ✓ | ✓ | ✓ | — |
| 535 | 队伍卡片 / 成员行 Team card + member row | `TeamComponents` | ✓ | via host | via host | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 536 | 报名 Stripe 支付 Registration Stripe pay section | `RegistrationStripePaySection` | ✓ | ✓ `:174`, `:181`, `:209` preparing / checking rows (busy, P10) | n/a | ✓ notice + retry | via root | ✗ `:369` `.signedOut` / `.unauthorized` → text 登录已过期，请重新登录 with no 登录 action | ✓ | ✓ | ⚠ inline `c.t(zh, en)` | **→ activity**: signed-out failure → `rootSignIn` 登录 button (F21 pattern, `rootSignIn.signedOutAction(fallback: rootTabSwitch)`) |
| 537 | 徽章墙 Badge wall | `ObjectBadgeViews` | ✓ | ✓ F3 `ProfileReadScreen` skeleton | ✓ `:86` `CYEmptyState` | ✓ `:66–77` partial + 重试 | via root | ✓ `onSignIn` `:59` | ✓ (`:348` art height) | ✓ | ✓ | — |
| 538 | 条件编辑 Native condition author | `NativeConditionAuthorView` | ✓ | via host | n/a | ⚠ `:79`, `:177`, `:280`, `:359` `ContentUnavailableView("nativeCondition.unavailable")` with no action on a pushed editor | via root | via host | ✓ | ✓ | ✓ | **→ publish**: F11 one-liner `RouteUnavailableState(identifier: "nativeCondition.unavailable", title: Text("nativeCondition.unavailable"))` |
| 539 | 节点兑换 City node redeem | `CityNodeRedeemView` | ✓ | ✓ `CYSkeleton` `:148` | ✓ | ✓ | via root | via host | ✓ | ✓ | ✓ | — |
| 540 | 工坊 专业版 Workshop paid professional | `WorkshopPaidProfessionalView` | ✓ | ✗ `:65` `case .loading: ProgressView()` bare first-load spinner (a11y label only, no words on screen, P42 + P10) | ✓ | ✓ `:74` 重试 | via root | via host | ✓ | ✓ | ✓ tabled | **→ publish**: `:65` → `CYSkeleton(variant: .row, labelText: professionalText("loading"))`; `:67` submitting stays busy |
| 541 | 头像草稿 Profile avatar draft | `ProfileAvatarDraftSection` | ✓ | ✓ `:184` working (busy) | ✓ `:310` `ContentUnavailableView` | ✓ | via root | via host | ✓ | ✓ | ✓ | — |
| 542 | 话题 / 路线选择器 (re-check #476) | `ContextualPickers` | ✓ | ✗ still `:17`, `:87` | ✓ | ⚠ | via root | via host | ✓ | ✓ | ✓ | **→ activity** (open, see #476) |
| 543 | 预制件预览 (re-check #503), 营销授权 (re-check #507), 话题审核请求 (re-check #437) | `PrefabPreviewView`, `MarketingConsentOfferRow`, `ApprovedTopicReviewRequestView` | ✓ | ✓ | ✓ | ✓ | via root | ✗ still `:61`; `:72`; `:172` (no 登录 action) | ✓ | ✓ | ✓ | **→ publish** (#503, #437), **→ activity** (#507): unchanged |

## Matrix — batch 17 (uncovered view files: play / roam / club / IM state parts, team, discovery, wallet; 30)

Columns as batch 15. Offline = root `.sessionOfflineBanner`; signed-out = host / issue view → root sign-in, unless noted.
Unmounted views (no caller in `App/`, `grep -rn '<Type>('`): `TeamMeetingHandshakeSectionView` and
`AuthAndSessionAdmissionSectionView` (diagnostic sections with zh-only `Text(verbatim:)`), `ClubGapApplyCertImagesSection`
(`Text("凭证图片 …")`, `Button("重试")` literal keys), `NearbyTeamsMapSheetView` + `RoamMergedHistoryListView`
(`Text("队长 …")`): no player can reach them, so no row; **if any gets mounted, its zh literals must move to the catalog first**.
`NetworkReachabilityAndRetryBackoffSectionView` is a policy model, not a screen.

| # | Screen (route) | Native file | Ld | Loading | Empty | Err | Off | SO | AX | Dark | i18n | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 544 | 玩法加载问题 Play issue state (node detail, session, club post preview) | `PlayComponents` (`PlayIssueView`) | ✓ | via host | n/a | ✓ `play.retry` | via root | fixed F24 (was text-only 请登录后继续) | ✓ | ✓ theme accent | ✓ | — |
| 545 | 漫游状态 Roam status (place detail, nearby sheet, roam tabs) | `RoamComponents` (`RoamStatusView`) | ✓ | via host | ✓ `roam.areaRequired` | ✓ `action.retry` | via root | fixed F25 (9 hosts had no 登录) | ✓ | ✓ | ✓ | — |
| 546 | 消息行操作 IM row actions sheet | `IMConversationRowActionsView` | ✓ | ✓ `:223` submitting row (busy, P10) | n/a | ✓ `:190` retry same | via root | ✓ `:129–138` 登录 via `rootSignIn` | ✓ | ✓ | ✓ | — |
| 547 | 全部已读 IM read-all sheet | `IMConversationReadAllView` | ✓ | ✓ `:160` running row (busy) | n/a | ✓ | via root | ✓ `:106–115` | ✓ | ✓ | ✓ | — |
| 548 | 会话安全 IM safety (block / report) | `IMConversationSafetyViews` | ✓ | ✓ `:109` resolving / submitting / verifying rows (busy) | ✓ `:105` idle | ✓ `:173–246` retry same | via root | via host | ✓ | ✓ | ✓ | — |
| 549 | 消息发送 Message composer + retry | `MessageActionComposer` | ✓ | ✓ `:193` sending in bubble (busy) | n/a | ✓ `:128` 重发 with confirm | via root | via host (`canReply`) | ✓ `:127` 3 lines | ✓ `CYChat` | ✓ | — |
| 550 | 俱乐部 入会通知 Club ops join / notify states | `ClubOpsJoinNotifyViews` | ✓ | via read host | n/a | ✓ `:59` retry / retryStale, `:122` page retry | via root | ✓ no-permission without retry (`:73`, correct) | ✓ | ✓ | ⚠ `:118` 返回 via inline `locale.pick` | **→ club** (copy-only): `:118` → `Text("action.back")` |
| 551 | 附近组队 地图面板 Nearby teams map panel | `NearbyTeamMapViews` | ✓ | ✓ `:289` `CYLoadingStateView(rows:)` (F2 skeleton) | ✓ `:297` | ✓ `:291` failure + retry, `:294` no area + retry | via root | ✓ `:52–54` 去登录 | ✓ `:137` fixedSize | ✓ | ✓ | low: `:297` recruiting empty has no action (P41) **→ roam**: add 发起组队 / Start a team if the MP empty has it |
| 552 | 邀请记录 问题 Invite history issue | `ProfileInviteHistoryIssueView` | ✓ | via host | ✓ `:94` | ✓ `:41` | via root | ✓ `:16` `inviteHistorySignIn` | ✓ | ✓ | ✓ | — |
| 553 | 小游戏外壳 Native game shell + result sheet | `NativeR2/Games/NativeGameShell` | ✓ | ✓ `:236` sending (busy) | n/a | ✓ `:247` retry / `:421` permission try again | via root | via host | ✓ `:205` fixedSize | ✓ | ✓ | — |
| 554 | 恢复登录 Session restoration retry | `SessionRestorationRetrySection` | ✓ | ✓ `:22` in-button (busy) | n/a | ✓ `auth.restore.retry` | via root | ✓ (is the sign-in path) | ✓ | ✓ | ✓ tabled | — |
| 555 | 会话过期提示 Session expiry notice | `SessionExpiryNoticeModifier` | ✓ | n/a | n/a | n/a | via root | ✓ `:45` 登录 + sheet | ✓ | ✓ | ✓ tabled | — |
| 556 | 我的订单 入口 Owned orders host + ticket entry | `OwnedOrderComposition` | ✓ | via `ProfileOrdersView` | ✓ | via host | via root | ✓ `:10` `LoginView` sheet | ✓ | ✓ | ✓ | low: `:190` `orderTicketEntry.unavailable` has no action on a pushed page **→ mine** (F11 one-liner `RouteUnavailableState(identifier: "orderTicketEntry.unavailable", title: Text("orderTicketEntry.unavailable"))`) |
| 557 | 发现 问题 Discovery issue state | `DiscoveryComponents` | ✓ | via host | via host | ✓ `:70` retry when retryable | via root | ✓ `:64` root 登录 | ✓ | ✓ | ✓ | — |
| 558 | 票夹 状态 Ticket wallet issue | `TicketWalletModel` | ✓ | via host | via host | ✓ `:80` | via root | ✓ `:75` | ✓ `:119` fixedSize | ✓ | ✓ | — |
| 559 | 地图结果胶囊 + 全部结果 Search map results capsule / sheet | `SearchMapResultsCapsule` | ✓ | ✓ `:142–166` redacted rows (P42); `:13` capsule spinner in-place; `:78` refreshing (in-place) | ✓ `:70` | ✓ `:66`, `:84`, `:90` | via root | via host | ✓ | ✓ | ✓ (placeholder rows are redacted, never shown) | — |
| 560 | 任务进度 Play task summary | `PlayTaskSummaryView` | ✓ | n/a | n/a | ✓ `:122–145` retryable failure | via root | via host | ✓ | ✓ | ⚠ `:124`, `:131`, `:143` inline `copy.t(zh, en)` | i18n (bilingual, outside catalog) |
| 561 | 报名记录 / 参与 Participation parity issue | `ParticipationParityViews` | ✓ | via host | ✓ | ✓ `:128` | via root | ✓ `:129` `auth.signIn` primary | ✓ | ✓ | ✓ | — |
| 562 | 话题统计 重试 Club topic stats retry row | `ClubTopicStatsRetry` | ✓ | via host | n/a | ✓ `:45` (not offered for sign-out / forbidden, correct) | via root | via host | ✓ | ✓ | ✓ | — |
| 563 | 拍照 / 扫码 / 相册 Camera kits | `NativeR2/Games/CameraKits` | ✓ | ✓ `:102`, `:103`, `:242`, `:516` working / judging / processing (busy) | ✓ `:309` album | ✓ `:51` permission + retry | via root | via host | ✓ | ✓ | ✓ | — |
| 564 | 小组码 选择场次 Club group-code session picker | `MPGap/Club/ClubGapRound4Views` (`ClubGapGroupCodeSessionPickerView`, host `ClubGroupCodeSessionStep`) | ✓ | ✓ host `:46` `CYSkeleton` | ⚠ `:192` `gap.club.groupCode.empty` has no action (invalid / no-permission have 进入管理) | ✓ | via root | via host | ✓ | ✓ | ✓ | **→ club**: `:192` add the same `gap.club.groupCode.enterManage` `.bordered` action (P41) |
| 565 | 组队页 状态 Team page state | `TeamPageParityViews` (`TeamPageStateView`, host `TeamHomeView:141`) | ✓ | via host | via host | ✓ reload | via root | ✓ `onLogin` | ✓ | ✓ | ✓ | — |
| 566 | 玩法攻略 + 详情 Social guide + information detail | `SocialGuideViews` | ✓ | ✓ F4 `SocialReadScreen` skeleton | ✓ `:28`, `:115` | ✓ `guideXcx.docsFailed` | via root | via host | ✓ `:38` 2 lines | ✓ | ✓ | low: `:133` `.unknown` state has no action **→ home** (返回, same as `:126`) |
| 567 | 合作 提现方式已调整 Coop withdraw shell | `CoopWithdrawShellViews` | ✓ | n/a | ✓ `:13` notice | ✓ `:57` + 刷新 | via root | ✗ `:17` `cooperation.login` text only, no 登录 | ✓ | ✓ | ✓ | **→ activity**: F21 one-liner `CYSignInRequiredState(identifier: "cooperation.withdraw.login", title: Text("cooperation.login"))` |
| 568 | 离线胶囊 Offline capsule | `OfflineCapsule` | ✓ | n/a | n/a | ✓ `:99` recheck | ✓ (is the offline state) | n/a | ✓ | ✓ | ✓ | — |
| 569 | 玩法题型表单 Play kit question forms | `PlayKitQuestionForms` | ✓ | ✓ `:283` image placeholder (in-place) | ✓ `:56` branch waiting | ✓ `:148` image retry | via root | via host | ⚠ `:229` wheel ticks `.lineLimit(1).minimumScaleFactor(0.5)` (picker wheel, acceptable) | ✓ | ✓ | — |
| 570 | 故事地址行 Club story map address row | `MPGap/Club/ClubGapRound4Views` (`ClubGapStoryMapAddressRow`, `ClubStoryViews`) | ✓ | via host | n/a | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 571 | 结算参考区间 FE reference range bar | `MPGap/Club/ClubGapRound4Views` (`ClubGapFEReferenceRangeBar`, `ClubFEReferenceSettlementHost`) | ✓ | via host | n/a | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 572 | 节点详情 Play node detail (re-read for F24) | `PlayNodeDetailView` | ✓ | via host | ✓ | ✓ `:31` | via root | fixed F24 (`:25`) | ✓ | ✓ | ✓ | — |
| 573 | 游戏会话 Play session (re-read for F24) | `PlaySessionView` | ✓ | via host | ✓ `:22` missing | ✓ `:30`, `:44` | via root | fixed F24 (`:26`) | ✓ | ✓ | ✓ | — |

## Matrix — batch 18 (uncovered view files: topic / search / social shared states, workshop, team report, IM, games; 32)

Columns as batch 15. Offline = root `.sessionOfflineBanner`; signed-out = host / issue view → root sign-in, unless noted.
Unmounted (no caller in `App/`): `NearbyAndHistoryGapViews` (zh literals, noted in batch 17), `SearchMapExplorerGapView`
(`Text("附近共 … 个结果")` zh literal), `ClubGapTopicDirectorMoreMenu`, `WorldAndCityLifecycleSectionView` (English
diagnostic `Text(verbatim:)`), `ProjectEditExitReviewBar`, `ProjectStoryTemplatePreview`: no row (`WorkshopPaidInstallView` is reached through
`WorkshopPaidInstallEntry`, row #597). **If any gets mounted, its literals must move to the catalog first.** `ClubGapTopicDirectorEmbeddedSection` is
mounted by `ClubTopicDirectorMount` (zh only in comments).

| # | Screen (route) | Native file | Ld | Loading | Empty | Err | Off | SO | AX | Dark | i18n | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 574 | 主题状态 Topic issue (topic list, topic detail, nearby event detail) | `TopicComponents` (`TopicIssueView`) | ✓ | via host | n/a | ✓ `topic.retry` | via root | fixed F26 (retry only / no button) | ✓ | ✓ | ✓ | — |
| 575 | 搜索 / 地图状态 Search & map issue | `SearchMapComponents` (`SearchMapIssue`, `SearchMapCard`) | ✓ | via host | via host (`searchMap.emptyResults`) | ✓ `searchMap.retry` | via root + `SearchMapOfflineBanner` | fixed F27 | ✓ (card image `frame(height: 160)` is the cover, text unbounded) | ✓ | ✓ | — |
| 576 | 社交状态 Social issue (friends, profile, guides, invites, comments) | `SocialAccountComponents` (`SocialIssueView`) | ✓ | via host (F4) | via host | ✓ `action.retry` | ✓ `wifi.slash` | fixed F28 | ✓ | ✓ | ✓ | — |
| 577 | 我的图片审核 Own media status | `OwnMediaStatusButton` | ✓ | busy `ProgressView` in the button (P10) ✓ | n/a | ✓ `retry` + `retryFailed` | via root | ✓ hidden when signed out | ✓ | ✓ `CYColor.dangerText` | ✓ table | — |
| 578 | 拼团 / 激活通行证 / 优惠券 (activity checkout panels) | `WP07CommerceViews` | ✓ | via host | ✓ `ContentUnavailableView` coupon empty | ✓ `wp07.group.retry`, `wp07.coupon.retry` | via root | via host | ✓ | ✓ | ✓ table | — (player panels, not merchant) |
| 579 | 地点评价 Roam place extras | `RoamPlaceExtrasProduction` | ✓ | via `RoamPlaceExtrasSection` | via section | ✓ `onRetryReviews` | via root | ✓ 401 expires session → root sign-in | ✓ | ✓ | ✓ | — |
| 580 | 参与者原始提交恢复 Participant original-create retry | `ParticipantOriginalCreateRetrySection` | ✓ | n/a | hidden when none | ✓ `participant.form.retryOriginalCreate` | via root | via host | ✓ `LabeledContent` | ✓ | ✓ table | — |
| 581 | 传感器玩法 Sensor games (ball, compass) | `NativeGameSensorKit` | ✓ | n/a (local sensors) | n/a | ✓ permission state + retry | n/a (offline-capable) | via play host | ✓ | ✓ | ✓ | — |
| 582 | IM 发送回执恢复 Ordinary IM send receipt recovery | `OrdinaryIMSendReceiptRecoveryView` | ✓ | busy | n/a | ✓ `ordinary.receipt.reviewRetry` | via root | via host | ✓ | ✓ | ✓ table | — |
| 583 | 频道文字输入 Channel text composer | `NativeChannelTextComposer` | ✓ | `channelText.sending` / `.checking` busy rows (P10) ✓ | n/a | ✓ `channel.text.retryOriginal` | via root | via channel entry | ✓ `fixedSize` vertical | ✓ | ✓ table | — |
| 584 | 创作者待处理 Workshop creator pending | `WorkshopCreatorPendingView` | ✓ | ✗ `:44` labelled spinner with `.frame(maxWidth: .infinity)` for `.loading` (shared with `.submitting`) | n/a | ✓ `workshopPending.retry` | via root | ✓ `.unauthorized` → `workshopCreator.changed` + consent host | ✓ | ✓ | ✓ | → publish: split `.loading` → `CYSkeleton(variant: .row, labelText: Text(verbatim: creatorString("workshopCreator.loading")))`, keep the spinner for `.submitting` |
| 585 | 页面通用状态 MP parity load switch (`MPLoadSwitch`) | `MPParityKit` | ✓ | ✓ `CYLoadingStateView(rows: 3)` (F2) | via page | ✓ `CYStateLayout` + `action.retry` | via root | via page | ✓ | ✓ (`MPNightGround` glow is the night level-A ground) | ✓ | — |
| 586 | 俱乐部主题导演 Club topic director sections + 更多 | `MPGap/Club/ClubGapTopicDirectorViews` | ✓ | via mount | via mount | via mount | via root | via club host | ✓ | ✓ | ✓ | — |
| 587 | 俱乐部资料图片 Club profile media | `ClubProfileMediaEditor` (`ClubProfileMediaSection`) | ✓ | in-place upload `ProgressView()` (busy) ✓ | n/a | ✓ `media.retryReview` + state lines | via root | via club host | ✓ | ✓ | ✓ table | — |
| 588 | 队伍举报 Team report sheet | `TeamReportReasonSheet` | ✓ | `mpfresh.teamReport.busy` (submitting, P10) ✓ | n/a | ✓ `mpfresh.teamReport.retry` | via root | ✗ `.unauthorized` shows `fail.login` with 重试 only (`:55`, `:132`) | ✓ | ✓ `.green/.orange/.red` tints are semantic system colours | ✓ table | → activity: for `.unauthorized` make the primary 登录 via `rootSignIn.signedOutAction(fallback: rootTabSwitch)` (or `CYSignInRequiredState`) |
| 589 | 社交动作编辑 Social action editor / review / state | `SocialActionViews` | ✓ | `social.loading` busy for preparing / submitting (P10) ✓ | n/a | ✓ via `SocialIssueView` | via root | fixed F28 (`:43` signed-out now has 登录) | ✓ | ✓ | ✓ | — |
| 590 | 地图离线提示 Search map offline banner | `SearchMapOfflineBanner` | ✓ | n/a | n/a | ✓ `searchMap.w208.offline.retry` | ✓ own banner | n/a | ✓ | ✓ | ✓ | — |
| 591 | 漫游护照总览 Roam passport overview | `RoamPassportOverviewView` | ✓ | ✓ `CYSkeleton` | ✓ `CYEmptyState` `roam.experience.historyEmpty` | ✓ `RoamExperienceIssue` retry | via root | ✓ `RoamExperienceIssue` 登录 | ✓ | ✓ | ✓ | — |
| 592 | 故事模板 Project story template | `ProjectStoryTemplateView` | ✓ | ✓ `CYSkeleton(variant: .row)`; `:76` refresh spinner only with rows shown | ✓ `ContentUnavailableView` `projectStoryTemplate.empty` | ✓ `projectStoryTemplate.retry` | via root | via editor host | ✓ | ✓ | ✓ | — |
| 593 | 编辑项目入口 Project edit launch | `ProjectEditLaunchView` | ✓ | via host | n/a | via host | via root | ✓ `projectEdit.launch.signIn` (root sheet) | ✓ | ✓ | ✓ | — |
| 594 | 设备任务 Play device tasks (stopwatch, stillness, location) | `PlayDeviceTaskViews` | ✓ | ✓ `CYSkeleton(label: "playx.loading")` | n/a | ✓ `PlayExperienceIssueView` | via root | ✓ F19 | ✓ | ✓ | ✓ | — |
| 595 | IM 文件 IM file compose / preview | `IMFileViews` | ✓ | upload / send busy; preview `d7.imCompose.loading` in place (P10) ✓ | ✓ `messageUnavailable` | ✓ `previewFailed` + reload | via root | via IM host | ✓ | ✓ | ✓ | — |
| 596 | 评价发布 Contextual review composer | `ContextualReviewComposer` | ✓ | upload / submit busy ✓ | n/a | ✓ `ContentUnavailableView` + `context.review.retry` | via root | via owner (`canSubmit`) | ✓ | ✓ | ✓ | — |
| 597 | 付费安装 Workshop paid install | `WorkshopPaidInstallView` (entry) | ✓ | ✓ `CYSkeleton(variant: .row)`; `:90` load-more ✓ | via page | ✓ `workshopPaidInstall.retry` | via root | via host | ✓ | ✓ | ✓ table | — (money switch unchanged, `moneyOpen` gate) |
| 598 | 消息图片 Social message media | `SocialMessageMediaView` | ✓ | in-place `ProgressView` (`social.loading` label) ✓ | n/a | ✓ `action.retry` | via root | fixed F28 (`:18` now has 登录) | ✓ | ✓ | ✓ | — |
| 599 | 节点模板创建 Project node template field | `ProjectNodeTemplateCreationField` | ✓ | selector busy `ProgressView()` in row ✓ | n/a | via selector | via root | via editor host | ✓ | ✓ | ✓ | — |
| 600 | 编辑退出确认 Project edit exit guard | `ProjectEditExitGuard` | ✓ | n/a | n/a | ✓ `projectEditExit.retry` | via root | via editor host | ✓ | ✓ | ✓ table | — |
| 601 | 收款人 Payout receiver note | `PayoutReceiverBridge` | ✓ | n/a | n/a | ✓ issue text | via root | ✓ 401 expires session → root | ✓ | ✓ | ✓ table | — |
| 602 | 排序 / 静默排序玩法 Sort game kits | `NativeGameSortKits` | ✓ | `playkit.silent.generating` `ContentUnavailableView` (game step) | n/a | ✓ feedback `fb.retry` | n/a | via play host | ✓ | ✓ | ✓ | — |
| 603 | 拼图 / 刮刮卡 / 对比 / 指认玩法 Game kits C | `NativeGameKitsC` | ✓ | n/a | n/a | ✓ `PlayExperienceIssueView` | n/a | ✓ F19 | ✓ | ✓ (scratch cover `.white` / `.black` mask is game art, level A) | ✓ | — |
| 604 | 附近队伍 / 漫游历史 gap views | `MPGap/PlayRoam/NearbyAndHistoryGapViews` | unmounted | — | — | — | — | — | — | — | ✗ zh literals | — (no caller) |
| 605 | 地图找 gap view | `MPGap/PlayerContent/SearchMapExplorerGapView` | unmounted | — | — | — | — | — | — | — | ✗ `附近共 … 个结果` | — (no caller) |

## Matrix — batch 19 (uncovered view files: play kits / evidence, channel report, project editor media + audio, Me destinations, support, wallet, roam share; 30)

Columns as batch 15. Offline = root `.sessionOfflineBanner`; signed-out = host / issue view → root sign-in, unless noted.
Unmounted (only a unit test references them): `AppStoreSubmissionReadinessSectionView`, `HomeReturnAndCityDeltaSectionView`,
`UnifiedDecisionsU01ToU08SectionView` (English diagnostic `invariantSummary` literals): no row. `SessionOfflineRetrySupport`
is the shared offline kit (`CYScreenOfflineWriteBanner` / `Section`), catalog keys `cy.state.offline.*` ✓, no row.
No new shared cause this batch: the three signed-out dead ends below (#622 #623 #624) are separate screens and the shared
`CYSignInRequiredState` (F21) already exists, so they are one-line swaps for publish.

| # | Screen | View | Loaded | Loading | Empty | Error | Offline | Signed-out | DT | Dark | Strings | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 606 | 任务凭证 Player task evidence (play) | `PlayerTaskEvidenceView` | ✓ | ✓ `:34,89` `CYSkeleton` | n/a | ✓ `PlayExperienceIssueView` (F24 登录) | via root | ✓ F24 | ✓ | ✓ | ✓ | — |
| 607 | 骰子 / 抽卡 / 进度 play kits (`PlayKitScreen` ext.) | `PlayKitDecisionProgressViews` | ✓ | n/a (kit is in a loaded screen) | ✓ `:46,93` `ContentUnavailableView` waiting / no cards | via `PlayKitScreen` | via root + `CYScreenOfflineWriteBanner` | via host | ✓ (dice / card glyphs 72–100 pt are game art, level A) | ✓ | ✓ | — |
| 608 | 音频片段 Play audio clip | `PlayAudioClipView` `PlayAudioClipStreamView` | ✓ | ✓ `:163` `CYSkeleton` | n/a | ✓ `:138` retry hint + replay | via root | via host | ✓ | ✓ | ✓ | — |
| 609 | 游戏 HUD / 倒计时 / 奖章 Game shell parts | `NativeGameHUD` | ✓ | n/a | n/a | via `NativeGameShell` | via root | via host | ✓ (reward badge 96 pt frame holds a `.largeTitle` glyph, not text) | ✓ | ✓ | — |
| 610 | 城市定向 ETA / 队伍进度 / 到达卡 | `CityOrientationNavComponents` | ✓ | n/a (`ProgressView(value:)` is a progress bar) | n/a | via `CityOrientationRunView` | via root | via host | ✓ | ✓ | ✓ | — |
| 611 | 频道举报 Channel report sheet | `NativeChannelReportSheet` | ✓ | ✓ `:30` `.submitting/.reading` is submit + read-back busy, not a page load | n/a | ✓ `.unknown` 查询 + 重试 `:37–38` | via root | ✓ `:53` unavailable when no reporter (host gates on session) | ✓ | ✓ | ✓ | — |
| 612 | 活动编辑 My project activity editor | `MyProjectActivityEditorAdapter` | ✓ | ✓ `:52` `CYSkeleton(.formSection)` | ✓ `:30,45` | ✓ | via root | via host | ✓ | ✓ | ✓ | — |
| 613 | 举报申诉 Report appeal sheet | `ReportAppealAndCouponSummaryViews` `ReportAppealSheetView` | ✓ | ✓ `:79` submit busy row | n/a | ✓ `:101,112` 重试 (fail / unknown) | via root | via host | ✓ | ✓ | ✓ | — (`MerchantCouponSummaryTilesView`: merchant, skipped) |
| 614 | 俱乐部空态插画 Club MP empty art | `ClubMPArt` `ClubMPEmptyState` | ✓ | n/a | ✓ `:53` `ContentUnavailableView` + MP art | n/a | n/a | n/a | ✓ | ✓ | ✓ | — |
| 615 | 领取转赠 Bundle transfer claim | `BundleTransferClaimView` | ✓ | ✓ `:82` claim busy row | n/a | ⚠ `.failed` note `:94`, retry = the 领取 button above (no separate retry) | ✓ `.unavailable` `wifi.slash` | via host (`BundleCommerceMount`) | ✓ | ✓ | ⚠ title `ChannelCopy.text("领取转赠", …)` inline bilingual | — (copy → i18n) |
| 616 | 创作者授权 Workshop creator consent | `WorkshopCreatorConsentView` | ✓ | ✗ `:45` `ProgressView { Text("workshopCreator.loading") }.frame(maxWidth: .infinity)` also on first read (`.loading`), not the first `List` row so F22 misses it | ✓ `noTarget` | ⚠ issue text `:46`, no retry button | via root | ✗ `:164` `.unauthorized` → `workshopCreator.changed` text, no 登录 | ✓ | ✓ | ✓ | **→ publish**: `.loading` → `CYSkeleton(variant: .formSection, …)` (keep spinner for `.submitting`); `.unauthorized` → `CYSignInRequiredState` (F21) |
| 617 | 收益空态 Wallet earnings empty | `WalletEarningsParity` | ✓ | n/a | ✓ `:25` `ContentUnavailableView` (MP `cy-empty`) | via `WalletCommerceViews` | via root | via host | ✓ | ✓ | ✓ | — |
| 618 | 推理彩排 Template reasoning rehearsal | `TemplateReasoningRehearsalView` | ✓ | n/a (local) | n/a | ✓ `:95` 重试 | n/a | n/a | ✓ | ✓ | ✓ tabled | — |
| 619 | 客服工单 Support ticket read | `SupportTicketReadView` | ✓ | ✓ `:78` `CYLoadingStateView` (F2) | ⚠ `:41,74` `ContentUnavailableView` with no action (the 刷新 pill is below) | ✓ `:79` error + 刷新 `:80` | via root | ✗ `:81` no reader (signed out, or before the first `start()`) → `error.disabled` text only | ✓ | ✓ | ✓ tabled | **→ mine**: signed-out → `CYSignInRequiredState` (F21); empty → add `actions: { reloadList }` |
| 620 | 印章册 头部 / 无权限 Stamp album parts | `StampAlbumParityViews` | ✓ | n/a | n/a | ✓ `:35` 403 `ContentUnavailableView` (no retry by design) | via root | via `RoamStampViews` | ✓ | ✓ | ✓ | — |
| 621 | 广场关联话题 Square related topic | `SquareRelatedTopicView` | ✓ | via `SessionTopicDetailView` | n/a | ✓ `SocialIssueView` (F28 登录) | via root | ✓ F28 | ✓ | ✓ | ✓ | — |
| 622 | 故事音频 Project story audio | `ProjectStoryAudioAuthorView` | ✓ | ✓ `:129` `CYLoadingState` upload | n/a | ✓ failed / localFailed text + 重新选择 | via root | ✗ `:128` `projectStoryAudio.unauthorized` 请重新登录 text, no action | ✓ | ✓ | ⚠ `text(key, "English default")` inline defaults | **→ publish**: `CYSignInRequiredState` (F21) |
| 623 | 章节音频 Project chapter audio | `ProjectChapterAudioAuthorView` | ✓ | ✓ `:56` upload busy | n/a | ✓ text | via root | ✗ `:55` same text-only sign-in | ✓ | ✓ | ✓ | **→ publish**: as #622 |
| 624 | 章节 / 节点 / 票务 / 审核 详情表单 Project edit detail forms | `ProjectEditDetailForms` | ✓ | ✓ `:694` send busy | n/a | via `ProjectEditView` issue nav | via root | ✗ `:267` `Text("projectEdit.signIn")` dead end | ✓ | ✓ | ⚠ `OpsR3Text.string` | **→ publish**: `CYSignInRequiredState` (F21) |
| 625 | 话题封面 / 媒体 Project topic media | `ProjectTopicMediaHost` | ✓ | ✓ `:52,71` picking / upload busy (in place) | n/a | ✓ `:80` failed + 选择 again | via root | via `ProjectEditView` | ✓ | ✓ | ✓ | — |
| 626 | 项目编辑问题定位 Project edit issue nav | `ProjectEditIssueNavigation` | ✓ | n/a | n/a | ✓ located issue view | n/a | via host | ✓ | ✓ | ✓ | — |
| 627 | 偏好删除 Profile preference removal | `ProfilePreferenceRemovalEditor` | ✓ | n/a (edit of loaded profile) | ✓ `:19` `ContentUnavailableView` | via `ProfileEditView` | via root | via host | ✓ | ✓ | ✓ | — |
| 628 | 订单筛选 Profile order filter | `ProfileOrderFilterSection` | ✓ | via `ProfileOrdersView` | ✓ `:33` filtered-empty `ContentUnavailableView` + 清除筛选 `:42` (P41) | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 629 | 收藏话题详情 Favorite topic destination | `ProfileFavoriteTopicDestination` | ✓ | ✓ `:79` `CYSkeleton(.detail)` | n/a | via `SessionTopicDetailView` (F26) | via root | ✓ `:80` `AccountCollectionIssueView(.login)` → `profileReadSignIn` | ✓ | ✓ | ✓ | — |
| 630 | 漫游奖章分享 Roam medal share | `RoamMedalShareView` | ✓ | ✓ `:155` save busy | n/a | ✓ `:171` 重新保存 | via root | via `RoamFinishReportView` | ✓ | ✓ | ✓ | — |
| 631 | 漫游券 / 约玩 Roam voucher + hangout | `RoamVoucherHangoutViews` | ✓ | n/a | ✓ `:19,33` `CYEmptyState` | via `RoamExperienceHubView` | via root | via host (F25) | ✓ | ✓ | ✓ | — |
| 632 | 图片选择 Retained image selection | `RetainedImageSelectionView` | ✓ | ✓ `:66,82` `CYSkeleton` | n/a | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 633 | 支付宝支付行 Registration Alipay pay rows | `RegistrationAlipayPayRows` | ✓ | ✓ `:126,160` pay / checking busy rows (P10) | n/a | via `RegistrationPaySection` (`:38` unauthorized → sign-in) | via root | ✓ host | ✓ | ✓ | ✓ | — |
| 634 | 首页返程 / 城市变化 (diagnostic) | `HomeReturnAndCityDeltaSectionView` | unmounted | — | — | — | — | — | — | — | — | — (test only) |
| 635 | 创作者授权会话 Session workshop consent | `WorkshopCreatorConsentView` `SessionWorkshopCreatorConsentView` | same file as #616 (`TemplateAuthoringLaunchView`, `SessionPublishingModesView` mount it) | | | | | | | | | **→ publish** (with #616) |

## Matrix — batch 20 (re-check of batches 16–19 + next 30 uncovered view files)

Re-check on `combined-r7` @ `a0ed12c5c` (by file): **closed** #437 (`ApprovedTopicReviewRequestView:172` F21), #476 (`ContextualPickers:19,92`
skeletons), #503 (`PrefabPreviewView:20` F21), #521 (`PlayHelpLadderPanel:292` skeleton), #536 (`RegistrationStripePaySection:200` 登录),
#538 (`NativeConditionAuthorView` F11 ×4), #540 (`WorkshopPaidProfessionalView:60,67`), #550 (`ClubOpsJoinNotifyViews:117` `action.back`),
#556 (`OwnedOrderComposition:190` F11), #564 (`ClubGapRound4Views:195` 进入管理), #566 (`SocialGuideViews:133` back), #567
(`CoopWithdrawShellViews:18` F21), #584 (`WorkshopCreatorPendingView:45` skeleton, spinner only for `.submitting`), #588
(`TeamReportReasonSheet:56` 登录). **Partial:** #507 (`MarketingConsentOfferRow:41` false 重试 removed; `marketingConsent.sessionExpired`
label still has no 登录 button → activity, low). **Still open:** #616/#635, #622, #623, #624 → publish; #619 → mine; #551 → roam (low).

| # | Screen (route) | Native file | Ld | Loading | Empty | Err | Off | SO | AX | Dark | i18n | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 636 | 云草稿回执 Project cloud draft receipt parts | `ProjectCloudDraftReceiptPresentation` (in `ProjectEditDetailForms`) | ✓ | via host | ✓ `:102,129` empty audit / media lines | via host | via root | via host (#624) | ✓ | ✓ | ✓ | — |
| 637 | 天气事件 Play scene weather | `PlaySceneWeather` | ✓ | n/a (session snapshot) | ✓ `:128` `ContentUnavailableView` in the sheet | via play host | via root | via host | ✓ | ✓ | ✓ | — |
| 638 | 主题报名者 Club topic customers | `ClubTopicDetailRows` (in `ClubGovernanceViews:2167`) | ✓ | via `ClubGovernanceReadView` (F8) | ⚠ `:207` filtered empty says 换个筛选试试 but has no 清除筛选 action (P41); unfiltered `:214` ✓ | via host | via root | via host | ✓ | ✓ | ✓ | **→ club** (low): `actions: { Button("…clearFilter") { topicCustomerFilter = .all } }` on the filtered state |
| 639 | 系列场次 Club series occurrences | `ClubSeriesOccurrenceBrowser` | ✓ | ✓ `:264` `CYSkeleton` | ✓ `:267` empty line in picker | ✓ `:289` 重试 | via root | via governance host | ✓ | ✓ | ✓ tabled | — |
| 640 | 系列负责人 Club series lead picker | `ClubSeriesLeadPicker` | ✓ | ✓ `:101` `CYSkeleton` | ✓ `:112` | ✓ `:149` 重试 | via root | via host | ✓ | ✓ | ✓ | — |
| 641 | 角色分配 Club role assignment picker | `ClubRoleAssignmentPicker` | ✓ | ✓ `:127` `CYSkeleton` | ✓ `:136` | ✓ `:149` 重试 | via root | via host | ✓ | ✓ | ✓ | — |
| 642 | 退款面板 Club owner refund panel | `ClubOwnerRefundPanel` | ✓ | ✓ `:46,97` `club.refund.working` busy (P10) | n/a | ✓ status text | via root | via host | ✓ | ✓ | ✓ | — |
| 643 | 通知编辑 Club ops notify sections | `ClubOpsNotifySections` | ✓ | n/a (parts) | n/a | ✓ `:36` draft issue, `:102` retried outcome | via root | via host | ✓ | ✓ | ✓ | — |
| 644 | 俱乐部 AI 设计 Club AI design | `ClubAIDesignView` (`ClubDetailView:151`) | ✓ | ✓ `:42` generating busy + 取消 | n/a | ✓ `:56` failure label, 生成 stays as retry | via root | ✓ `:36` `context.ai.disabled` | ✓ `lineLimit(3...7)` | ✓ | ✓ | — |
| 645 | 套餐余额 Bundle wallet | `BundleWalletView` | ✓ | via `BundleCommerceStatus` (F14) | ✓ `:46,52` legacy / no detail (informational) | via host | via root | via host | ✓ | ✓ | ✓ `WalletCopy` | — |
| 646 | 套餐预约 Bundle reservations | `BundleReservationsView` | ✓ | via host (F14) | ✓ `:17,23` | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 647 | 套餐订单状态 Bundle order status | `BundleOrderStatusView` (`BundleCommerceMount`) | ✓ | ✓ `:90` confirming spinner in the banner (in place) + 重新查询 `:94` | ✗ `:106` 还没有可显示的订单 `ContentUnavailableView` with no action on a pushed page | ✓ recheck | via root | via host (F14) | ✓ | ✓ | ⚠ `:107` `Cloud03Copy.line(zh, en)` inline | **→ activity**: F11 one-liner `RouteUnavailableState(identifier: "bundle.order.empty", title: Text("…"))` (catalog key for the words) |
| 648 | 步行导航摘要 Active destination summary | `ActiveDestinationSummary` (`WalkingNavigationView`) | ✓ | ✓ `:15` preparing (in place, hidden from VO) | n/a | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 649 | 已购升级 Workshop purchased upgrade | `WorkshopPurchasedUpgradeEntry` | ✓ | ✓ `:157` compare busy + 取消 | ✓ `:164` 没有新版本 | ✓ | via root | via host | ✓ | ✓ | ✓ | — |
| 650 | 票务执行矩阵 (diagnostic) | `UnifiedTicketExecutionMatrixSectionView` | unmounted | — | — | — | — | — | — | — | English contract text, not mounted | — (test only) |
| 651 | 取消喜欢 Topic unlike | `TopicUnlikeControls` | ✓ | ✓ `:86` `member.unlike.working` busy (P10) | n/a | ✓ `:91` message | via root | via host | ✓ | ✓ | ✓ | — |
| 652 | 自备物资 Topic self supply sheet | `TopicSelfSupplySheet` | ✓ | ✓ `:63` submitting busy | n/a | ✓ `:92` error text, submit again | via root | via host | ✓ | ✓ | ✓ | — |
| 653 | 主题评价 Topic reviews | `TopicReviewsContent` | ✓ | via topic detail (F26) | ✓ `:52` confirmed no reviews | ✓ `:55` preview unavailable line | via root | via host | ✓ | ✓ | ✓ | — |
| 654 | 章节卡 Topic chapter cards | `TopicChapterCardsSection` | ✓ | image placeholder | n/a (hidden when empty) | ✓ image retry | via root | via host | ✓ | ✓ | ✓ | — |
| 655 | 传感器草稿预览 Template sensor draft preview | `TemplateSensorDraftConfigurationView` | ✓ | n/a (local draft) | n/a | ✗ `:66` `sensorDraft.unavailable` `ContentUnavailableView` with no action on a pushed page | n/a | via host | ✓ | ✓ | ✓ | **→ publish**: F11 one-liner `RouteUnavailableState(identifier: "sensorDraft.unavailable", title: Text("sensorDraft.unavailable"))` |
| 656 | 扫码响应编辑 Template scan response editor | `TemplateScanResponseEditor` | ✓ | ✓ `:162` image loader inside `AsyncImage` (in place) | n/a | ✓ `:161` failed | n/a | via host | ✓ | ⚠ `:156` `Color.gray.opacity(0.15)` backdrop (fixed grey, not semantic) | ✓ | **→ publish** (low): `Color(.tertiarySystemFill)` |
| 657 | 反应彩排 Template reaction rehearsal | `TemplateReactionRehearsalView` | ✓ | n/a (local) | n/a | ✓ `:198` retry hint | n/a | n/a | ✓ | ✓ | ✓ | — |
| 658 | 题目媒体 Template question media pickers | `TemplateQuestionMediaPickers` | ✓ | ✓ upload status tile | n/a | ✓ `:205` 重新上传 | via root | via host | ✓ | ✓ | ✓ `ConfigR4Text` | — |
| 659 | 偏好草稿 Template preference draft | `TemplatePreferenceDraftEditor` | ✓ | ✓ `:52` checking busy | n/a | ✓ `:64` unknown paths report | n/a | via host | ✓ | ✓ | ✓ | — |
| 660 | 模板详情头部 Template detail chrome | `TemplateDetailXbChrome` (`DiscoveryTemplateDetailView`) | ✓ | via host | ✓ `:135` capabilities empty | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 661 | 广场本地图片 Square post local media | `SquarePostLocalMediaPresentation` | ✓ | ✓ `:194` reading selected image (in place) | n/a | ✓ | n/a | via composer | ✓ | ✓ | ⚠ `:194` `text("正在读取所选图片", "Reading selected image")` inline | **→ activity** (copy-only): catalog key |
| 662 | 广场删除 Square deletion confirm / status | `SquareDeletionViews` | ✓ | ✓ `:81` deleting busy | n/a | ✓ `:127` message | via root | via host (F28) | ✓ | ✓ | ✓ | — |
| 663 | 攻略正文 Social article content | `SocialArticleContentView` (`SocialGuideViews`) | ✓ | via F4 host | ✓ `:9` no content (host shows back, #566) | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 664 | 广场 会话入口 Session square browser | `SessionSquareBrowserView` | ✓ | via `SquareBrowserView` (#22 closed) | via host | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 665 | 消息 会话入口 Session messaging home | `SessionMessagingEntry` → `MessagingHomeView` | ✓ | via host | ✓ `emptyFeedAction` | via host | via root | ✓ signed-out shows only 登录 (coordinator 03:12 confirmed) | ✓ | ✓ | ✓ | — |

Batch 20 shared-cause check: no new shared cause. The two dead ends (#647, #655) are F11 one-liners; the two copy rows are the standing
inline-`(zh, en)` candidate (i18n lane). Gates on this branch: design consistency PASS (page spinner 0 new, 216 allowed), a11y lint 0 new,
en strings blocking 0.

## Matrix — batch 21 (re-check of batch 20 hand-offs + next 30 uncovered view files: story audio, games, club parts, bundles, AI safety, location share)

Re-check on `combined-r7` @ `1748c70aa` (by file): **closed** #619 (`SupportTicketReadView:90` `CYSignInRequiredState`, empty states now have
actions), #623 (`ProjectChapterAudioAuthorView:59` 登录 button), #624 (`ProjectEditDetailForms:268` `CYSignInRequiredState`). **Still open:**
#616/#635 (`WorkshopCreatorConsentView:45` first-read spinner, `:164` signed-out → changed text), #622 (`ProjectStoryAudioAuthorView:128`),
#655 (`TemplateSensorDraftConfigurationView:66`), #656 (`TemplateScanResponseEditor:156`) → publish; #647 (`BundleOrderStatusView:106`),
#661 (`SquarePostLocalMediaPresentation:194`), #507 (`MarketingConsentOfferRow:43`) → activity; #638 (`ClubTopicDetailRows:207`) → club;
#551 (`NearbyTeamMapViews:297`) → roam.

| # | Screen (route) | Native file | Ld | Loading | Empty | Err | Off | SO | AX | Dark | i18n | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 666 | 步骤清单 Step checklist (shared NativeR2 component) | `CYStepChecklist` | ✓ | ✓ `:117` mini busy on the running step (P10) | n/a | ✓ result card | n/a | n/a | ⚠ `:343` `done/total` ring count `lineLimit(1)` + `minimumScaleFactor(0.5)` (numeric in a fixed ring; acceptable) | ✓ | ✓ | — |
| 667 | 位置共享 Personal location share (Settings, public profile) | `PersonalLocationShareHost` | ✓ | via `PersonalLocationShareView` | n/a | ✗ `:336` unavailable `ContentUnavailableView` with no action on a pushed page (Settings → 位置共享, profile → 共享位置) | via root | via host | ✓ | ✓ | ✓ tabled | **→ mine**: F11 one-liner `RouteUnavailableState(identifier: "personalLocationShare.unavailable", title: Text("personalLocationShare.unavailable.title", tableName: "PersonalLocationShare"))` (keep the nav title) |
| 668 | 故事音频播放 Story audio transport | `NR2StoryAudioTransport` | ✓ | ✓ `:164` determinate playback bar (not a loader) | n/a | via host | n/a | via host | ✓ | ✓ | ✓ | — |
| 669 | 故事阅读部件 Story reader parts (opener, narration, mini player) | `NR2StoryReaderParts` | ✓ | ✓ `:229` buffering in the 44 pt play button (busy) | n/a | via host | n/a | via host | ⚠ `:201,203,217` mini-player title/subtitle `lineLimit(1)` (mini bar, P21 pattern; acceptable) | ✓ | ✓ | — (story flow on hold) |
| 670 | 俱乐部打卡轨道 Club check-in rail | `ClubCheckinRailView` | ✓ | via host | ✓ `:21` missing state + 返回 | ✓ error + 重新加载 `:36` | via root | ✓ denied + 返回 | ✓ | ✓ | ✓ | — |
| 671 | 新游戏表单 Play kit new game forms (reveal, jigsaw) | `PlayKitNewGameForms` | ✓ | ✓ `:57` determinate reveal bar | n/a | via `PlayKitScreen` | via root | via host (F19) | ✓ | ✓ | ✓ | — |
| 672 | 游戏提示 Game hint sheet | `NativeGameHintSheet` | ✓ | ✓ `:123` sending busy (labelled) | n/a | ✓ message | via root | via host | ✓ | ✓ | ✓ | — |
| 673 | 频道入群审核 Channel admission governance | `ChannelAdmissionGovernanceView` | ✓ | ✓ `:79` `admission.sending` busy (P10) | n/a | ✓ `:83` message | via root | via host | ✓ `fixedSize` | ✓ | ✓ | — |
| 674 | 游戏中工具 Play in-play tools (help, chapter picker, menu) | `PlayInPlayTools` | ✓ | ✓ `:77` copying busy | ✓ chapter picker list | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 675 | 官方线路 Official route card / detail | `E1OfficialRouteParts` | ✓ | via `OfficialReadScreen` (F6) | ✓ `:148` 这条线路还没有节点 (MP cy-empty, informational inside a loaded detail) | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 676 | 渐进模糊插画 Progressive blur artwork | `QuestifyProgressiveBlurArtwork` | ✓ | ✓ placeholder until loaded | n/a | ✓ `:171` failure keeps the placeholder | n/a | n/a | ✓ | ✓ `:199` black tint over art (scrim on imagery, Reduce Transparency off) | ✓ | — |
| 677 | 骰子 Dice D20 (game) | `DiceD20View` | ✓ | n/a | n/a | via host | n/a | n/a | ✓ `:33` canvas height (graphic, not text) | ✓ `:118` gold / white face numerals (game art, Level A) | ✓ `DC` verbatim | — |
| 678 | 定向评分复核 Orienteering score review | `OrientScoreReviewSection` | ✓ | ✓ `:156` submitting busy | n/a | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 679 | 俱乐部名册卡 Club roster card | `ClubRosterCardKit` | ✓ | via host | via host | via host | via root | via host | ✓ | ✓ `statusColor` semantic | ✓ | — |
| 680 | AI 安全预检 AI safety precheck gate | `AISafetyPrecheckGate` | ✓ | ✓ `:85` running row (labelled, in a form section) | n/a | ✓ issue list + report sheet | via root | via host | ✓ | ✓ | ✓ | — |
| 681 | 旅程反馈 Journey feedback sheet | `JourneyFeedbackSheet` | ✓ | ✓ `:119` sending (labelled, 44 pt) | n/a | ✓ failure footer | via root | via host | ✓ | ✓ | ✓ | — |
| 682 | 主题线路地图与队伍 Topic route map + teams | `TopicRouteMapAndTeamsSection` (`TopicXcxSections:611`) | ✓ | via topic detail (F26) | ✓ teams hidden when none | via host | via root | via host | ✓ `:80` 220 pt map (not text) | ✓ | ✓ `%lld 人` / `还差 %lld 人` are catalog keys (en "Members: %lld" / "Needs %lld more") | — |
| 683 | 物件卡分类 / 重命名 Object card category + rename sheets | `ObjectCardCategoryAndRenameSheets` | ✓ | ✓ `:135` save busy in the toolbar | ✓ category list | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 684 | 平台音频 / 外部地图 Platform consumer views | `PlatformConsumerViews` | ✓ | ✓ `:13` `CYSkeleton` | n/a | ✓ state line `platform.audio.<state>` | via root | ✓ gated state | ✓ | ✓ | ✓ | — |
| 685 | 营销同意原始回执 Marketing consent original receipt | `MarketingConsentOriginalPresentation` | ✓ | via host | ✓ `:56` unconfirmed `CYEmptyState` (informational fact row) | via host | via root | via host (#507) | ✓ | ✓ | ✓ tabled | — |
| 686 | 找不同 Play compare | `PlayCompareView` | ✓ | via `PlayKitScreen` | ✓ `:54` invalid question line | ✓ `:52` `PlayExperienceIssueView` (F19 sign-in) | via root | ✓ F19 | ✓ | ✓ | ✓ | — |
| 687 | 套餐下单摘要 Bundle order summary sheet | `BundleOrderSummarySheet` | ✓ | ✓ `:30` paying busy in the Pay button (P10; payment moment → OWNER RULE 3) | n/a | via host | via root | via host (F14) | ✓ | ✓ | ⚠ `:31,33` `copy.t("处理中…", …)` / `copy.t("确认支付", …)` inline | **→ activity** (copy-only): catalog keys |
| 688 | 我的项目操作状态 My project mutation status | `MyProjectMutationViews` | ✓ | ✓ `:33` `CYSkeleton` while working | n/a | ✓ `:43` failed label | via root | via host | ✓ `fixedSize` | ✓ | ⚠ `W8Text.t("已完成", "Done")` inline | **→ mine** (copy-only): catalog key |
| 689 | 主理人资质图片 Club host cert images | `ClubHostCertImagesSection` | ✓ | ✓ `:51` uploading (labelled, in place) | ✓ add picker | ✓ `:64` failed count footer | via root | ⚠ `:68` `club.host.cert.signIn` footer text, add button disabled, no 登录 action | ✓ | ✓ | ✓ | **→ club** (low): footer → a `Button("mp.common.signIn")` via `rootSignIn.signedOutAction(fallback: rootTabSwitch)` (F21 pattern) |
| 690 | 游玩空状态卡 Play empty state card | `PlayEmptyStateCard` | ✓ | n/a | ✓ `:31` `ContentUnavailableView` + per-kind action (报名 / 返回 / 去购买) | n/a | via root | ✓ signup kind | ✓ | ✓ | ✓ | — |
| 691 | 发现模板 部件 Discovery template browser parts | `DiscoveryTemplateBrowserView+Port` | ✓ | ✓ `:72` `CYSkeleton(variant: .card)` | ✓ `:79` 刷新 action | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 692 | 套餐预约时段 Bundle reserve window | `BundleReserveWindowView` | ✓ | via host (F14) | ⚠ `:34` 暂无可预约时段 `ContentUnavailableView` with no action (P41) | via host | via root | via host | ✓ | ✓ | ✓ | **→ activity** (low): add 刷新 / 返回 if the MP empty has one |
| 693 | 俱乐部原始操作恢复 Club action original recovery | `ClubActionOriginalRecoveryView` | ✓ | ✓ `:53` working busy | n/a | ✓ status text | via root | via host | ✓ `fixedSize` | ✓ `.bar` material | ✓ tabled | — |
| 694 | 入场码 Play entry code destination | `PlayEntryCodeSection` `PlayEntryCodeDestination` | ✓ | via `VerificationCodeView` | n/a | ✗ `:53` no code factory → `verificationCode.phase.disabled` `ContentUnavailableView` with no action on a pushed page | via root | via host | ✓ | ✓ | ✓ | **→ journey**: F11 one-liner `RouteUnavailableState(identifier: "verificationCode.disabled", title: Text("verificationCode.ticket.title"))` |
| 695 | 物件卡揭晓 Play object card reveal | `PlayObjectCardRevealView` | ✓ | ✓ `:10` `CYSkeleton` while minting | ✓ `:14` no receipt + detail | ✓ degraded line | via root | via host (F19) | ✓ | ✓ | ✓ | — |

Batch 21 shared-cause check: no new shared cause. Two dead ends (#667 → mine, #694 → journey) are F11 one-liners; #689 is the F21 pattern
inside a form footer; #687 / #688 are the standing inline-`(zh, en)` candidate (i18n lane). Gates on this branch: design consistency PASS
(page spinner 0 new, 216 allowed), a11y lint 0 new, en strings blocking 0.

## Matrix — batch 22 (re-check of batch 21 hand-offs + next 30 uncovered view files: channel notification / webhook, city arrival, pass points, theme audio, activity detail parts, play HUD, games, city deed)

Re-check on `combined-r7` @ `02224f2da` (by file): **closed** #667 (`PersonalLocationShareHost:340` `RouteUnavailableState` + 返回), #694
(`PlayEntryCodeSection:61` `RouteUnavailableState`), #687 (`BundleOrderSummarySheet` pay-button copy now catalog), #616/#635
(`WorkshopCreatorConsentView:47` `CYSkeleton(.formSection)`, `:53` `CYSignInRequiredState`), #622 (`ProjectStoryAudioAuthorView:131`
登录 via `rootSignIn`), #655 (`TemplateSensorDraftConfigurationView:66` `RouteUnavailableState`), #647 (`BundleOrderStatusView:106`
`RouteUnavailableState`), #507 (`MarketingConsentOfferRow:41` session-expired row, no dead 重试). **Still open:** #689
(`ClubHostCertImagesSection:68`) → club; #692 (`BundleReserveWindowView:34`) → activity; #688 (`MyProjectMutationViews:36`) → mine
(copy); #656 (`TemplateScanResponseEditor`) → publish (low); #661 (`SquarePostLocalMediaPresentation:194`) → activity (low);
#638 (`ClubTopicDetailRows:207`) → club (low); #551 (`NearbyTeamMapViews:297`) → roam (low).

| # | Screen (route) | Native file | Ld | Loading | Empty | Err | Off | SO | AX | Dark | i18n | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 696 | 频道通知角标 Channel notification unread badge (channel → 通知) | `NativeChannelNotificationHostEntry` (`NativeOriginalUnreadBadgeView`) | ✓ | ✓ `:60` in-section busy beside the status row (refresh in place, P10) | n/a | ✓ status text | via root | via host | ✓ | ✓ | ✓ `NativeChannelNotificationCopy` | — |
| 697 | 作者工具加载行 Native author loading row (shared author part) | `NativeAuthorPresentation` (`NativeAuthorLoading`) | ✓ | ✓ `:45` in-row busy with words (section part, not a page loader) | n/a | via host | via root | via host | ✓ `fixedSize` | ✓ | ✓ | — |
| 698 | Webhook 一次性密钥 Webhook one-time credential sheet | `NativeWebhookOneTimeCredentialView` | ✓ | n/a | ✓ `:43` secret gone `ContentUnavailableView` + 关闭 | ✓ | via root | via host | ✓ | ✓ | ✓ | — (club admin tool) |
| 699 | 到达凭证 City arrival evidence (city → 到达核验, player) | `CityArrivalEvidenceRuntimeHostView` | ✓ | via `CityArrivalEvidenceView` | ⚠ `:56` disabled `CYEmptyState` with no action on a pushed page (system back only; shows only if the owner turns non-current while open) | via child | via root | via host | ✓ | ✓ | ✓ tabled | **→ roam** (low): F11 one-liner `RouteUnavailableState(identifier: "cityArrival.disabled", title: Text("cityArrival.status.disabled", tableName: "CityArrivalEvidence"))`; merchant audience skipped |
| 700 | 通行证积分 Pass market points destination | `PassMarketPointsDestination` | ✓ | via `WalletLedgerView` | via ledger | via ledger | via root | ✓ 401 → `expireIfMatching` (root sign-in) | ✓ | ✓ | ✓ | — |
| 701 | 主题音乐 Project theme audio field (publish → 主题音乐) | `ProjectThemeAudioField` | ✓ | ✓ `:240` uploading `CYLoadingState` (busy) | ✓ add picker | ✓ failed / localFailed text | via root | ✗ `:239` `projectStoryAudio.unauthorized` text with no 登录 (signed-out dead end, same cause as closed #622) | ⚠ `:145` filename `lineLimit(1)` middle-truncated (filename; acceptable) | ✓ | ✓ | **→ publish**: F21 one-liner, mirror `ProjectStoryAudioAuthorView:131` (`if rootSignIn.isAvailable { Button("mp.common.signIn") { rootSignIn.request() } }`) |
| 702 | 漫游探索对照 Roam & exploration parity audit section | `RoamAndExplorationParitySectionView` | n/a | n/a | n/a | n/a | n/a | n/a | n/a | n/a | ⚠ English verbatim audit text | — (not mounted anywhere: no caller in `App/`; dead source, not reachable in Release) |
| 703 | 订单履约状态 Commerce order lifecycle section | `CommerceOrderLifecycleSectionView` | n/a | n/a | n/a | n/a | n/a | n/a | n/a | n/a | ⚠ zh verbatim | — (not mounted; merchant-side wording; not reachable) |
| 704 | 位置共享 / 支线 Location share + side quest host sections | `LocationShareAndSideQuestSectionView` (`LocationShareHostSectionView`, `MerchantSideQuestHostSectionView`) | n/a | n/a | n/a | n/a | n/a | n/a | n/a | n/a | ⚠ English verbatim | — (no caller of either struct in `App/`; the player 位置共享 page is `PersonalLocationShareHost`, #667) |
| 705 | 定向成绩入口 Orient score entry on participation detail (Me → 参与详情) | `OrphanScreenMounts` (`OrientScoreParticipationSessionEntry`) | ✓ | via `OrientScoreEntryLink` | n/a | ✓ `:100` 角色卡与成绩入口暂不可用 + 重新加载 (MP cy-error) | via root | via host | ✓ 44 pt | ✓ | ⚠ `:100,102` `c.t(zh, en)` inline | **→ mine** (copy-only): catalog keys |
| 706 | 模板编辑退出确认 Template authoring exit guard | `TemplateAuthoringExitGuard` | ✓ | via host | n/a | ✓ retry action `:115` (tabled) | via root | via host | ✓ | ✓ | ✓ `CreatorExitGuard` | — |
| 707 | 广场已完成活动选择 Square completed-activity picker source | `CloudSquareStubProduction` | ✓ | via `SquareActivityPicker` | via picker | via picker | via root | ✓ no account → `unauthorized` (picker routes it) | n/a | n/a | n/a | — (modifier, no UI of its own) |
| 708 | 俱乐部客户备注 Club customer inline editor (club admin) | `ClubCustomerInlineEditor` | ✓ | ✓ `CYBusyLabel` save | n/a | ✓ `:56` failure label + retry hint | via root | via host (F8) | ✓ | ✓ semantic danger | ✓ | — |
| 709 | 发布原始结果 Approved release summary result | `ApprovedReleaseSummaryResultView` | ✓ | n/a (reads the captured original only) | n/a | via `ApprovedReleaseOriginalRecovery` | via root | via host | ✓ | ✓ | ✓ | — |
| 710 | 附近队伍指令恢复 Nearby team command recovery panel | `NearbyTeamCommandRecoveryPanel` | ✓ | via host | n/a | ✓ 重新读取 / 查询 actions | via root | via host (F25) | ✓ | ✓ | ✓ | — |
| 711 | 开场完成 Play opening completion section (play page) | `PlayOpeningCompletionSection` | ✓ | ✓ `:24` in-section loader for one section of a loaded play page (not a page loader) | n/a | via host | via root | via host (F19) | ✓ | ✓ | ✓ | — |
| 712 | 注销账号 Apple 重新验证 Deregistration Apple re-auth | `DeregistrationAppleReauthSection` | ✓ | via host | n/a | via host | via root | n/a (signed-in flow) | ✓ system button | ✓ `:24` button style follows colour scheme | ✓ | — |
| 713 | 徽章瓷砖插画 Object badge tile artwork | `ObjectBadgeTileArtwork` | ✓ | n/a | n/a | n/a | n/a | n/a | ✓ graphic | ✓ | n/a | — |
| 714 | 自由探索旧链接 Retired play-circle link (deep link `pages/play/circle/index`) | `PlayCircleRetiredLinkView` | ✓ | n/a | ✓ `CYEmptyState` + 返回首页 (MP cy-empty) | n/a | n/a | n/a | ✓ | ✓ | ✓ (`:46–48` verbatim are `#if DEBUG` fixture) | — |
| 715 | 套餐退款进度 Bundle refund progress | `BundleRefundProgressView` | ✓ | via `Cloud03Screen` host | n/a | ✓ not-refunded note | via root | via host (F14) | ✓ | ✓ | ⚠ `W8Text.t(zh, en)` inline labels | **→ activity** (copy-only): catalog keys |
| 716 | 频道消息附件 Channel message attachment | `NativeChannelMessageAttachmentView` | ✓ | via `SocialMessageMediaView` | ✗ `:24` `attachment.sourceRequired` `ContentUnavailableView` with no action on a pushed page (F11) | via media view | via root | via host | ✓ | ✓ | ✓ tabled | **→ club**: F11 one-liner `RouteUnavailableState(identifier: "ncm47.attachment.unavailable", title: Text("attachment.sourceRequired", tableName: "NativeChannelMessage"))` (keep the nav title) |
| 717 | 案例作品 Profile case portfolio section | `ProfileCasePortfolioSection` | ✓ | via host | ✓ `:12` informational empty inside a loaded profile section (no action needed) | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 718 | 物件卡空状态 Object cards empty title | `ObjectCardsParityViews` | ✓ | n/a | ✓ MP copy per category (host `ObjectCardViews:99` owns the action) | n/a | n/a | n/a | ✓ | ✓ | ✓ | — |
| 719 | 活动详情部件 Activity detail hero + stat row | `E1ActivityDetailParts` | ✓ | via `E1ActivityDetail` host | n/a | via host | via root | via host | ✓ | ✓ `:118–120` black gradient is a scrim on the hero image (text on art) | ⚠ `:77,152,162,167–171,219,221` `copy.t(zh, en)` inline (stat labels, 免费, 时长 units) | **→ activity** (copy-only): catalog keys; durations via `Duration.formatted(.units)` |
| 720 | 游戏 HUD Play HUD (game map) | `PlayHUD` | ✓ | n/a | n/a | via host | via root | via host | ✓ | ✓ `:222–225` white glyph on material / black under Reduce Transparency (Level A game surface, increased-contrast stroke) | ✓ | — |
| 721 | 俱乐部发帖图片 Club post image picker | `ClubPostImagePicker` | ✓ | ✓ upload busy disables add (`:423–442`) | ✓ add picker | via draft | via root | via host | ✓ (`:448` zero-height anchor, not text) | ✓ | ✓ (`:379` pixel size verbatim numbers + a11y label key) | — |
| 722 | 身份分享 Profile identity share section | `ProfileIdentityShareSection` | ✓ | via `ProfileIdentitySharePageHost` | n/a | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 723 | 城市地契卡 City deed card (city game) | `CityDeedCard` | ✓ | ✓ photo placeholder | n/a | n/a | n/a | n/a | ⚠ `:177,253` place name `lineLimit(1)` (+ `minimumScaleFactor(0.8)`) truncates long names at AX sizes; photo heights `:229,249,318` are images (fine) | ✓ `palette` | ✓ | **→ roam** (low): `lineLimit(2)` at `dynamicTypeSize.isAccessibilitySize` |
| 724 | 答题部件 Native game answer kits (QA, predict, estimate) | `NativeGameAnswerKits` | ✓ | n/a | n/a | via game shell | via root | via host (F19) | ✓ | ✓ | ✓ catalog keys with args | — |
| 725 | 玩法补充页 Play gap misc surfaces (device key, home, SMS, product) | `PlayGapMiscSurfaces` | n/a | n/a | n/a | ⚠ raw `String(describing: error)` | n/a | n/a | n/a | n/a | n/a | — (`PlayExperienceView:595` `#if DEBUG` only; not in Release) |

Batch 22 shared-cause check: no new shared cause. One new signed-out dead end (#701 → publish, the F21 one-liner its sibling #622
already took) and one F11 dead end (#716 → club). Three audit / diagnostic sections (#702–#704) have no caller and one (#725) is
`#if DEBUG`, so their verbatim text can't reach Release. Copy-only rows (#705, #715, #719) are the standing inline-`(zh, en)`
candidate. Gates on this branch: design consistency PASS (page spinner 0 new, 216 allowed), a11y lint 0 new, en strings blocking 0.

## Matrix — batch 23 (re-check of batch 22 hand-offs + next 30 uncovered view files: free-explore arrival, home return, IM video, co-op directory, content landing, My project, story preview, topic sessions, editor kit, games, channel mention)

Re-check on `combined-r7` @ `c1a3890ab` (by file): **closed** #699 (`CityArrivalEvidenceRuntimeHostView:56` `RouteUnavailableState`), #701
(`ProjectThemeAudioField:240–244` 登录 via `rootSignIn`), #705 (`OrphanScreenMounts:98,100` now `tableName: "OrphanMounts"`), #723
(`CityDeedCard:178` `lineLimit(typeSize.isAccessibilitySize ? 2 : 1)`). **Still open:** #716 (`NativeChannelMessageAttachmentView:24`) → club;
#689 (`ClubHostCertImagesSection:69` 登录 text, no action) → club; #692 (`BundleReserveWindowView:34`) → activity; #719 (`E1ActivityDetailParts`
23 × `copy.t`) and #715 → activity (copy); #688 → mine (copy); #656 → publish (low); #661 #638 #551 (low).

| # | Screen (route) | Native file | Ld | Loading | Empty | Err | Off | SO | AX | Dark | i18n | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 726 | 自由探索到店 Free-explore arrival sheet (play → 到店) | `NativeFreeExploreArrivalSheet` | ✓ | ✓ `:52` `CYSkeleton(.detail)`; `:94,96` locating / submitting busy (P10) | ✓ `:56` store unavailable inside a sheet with 关闭 (`:64`) | ✓ `:102` rejection reason + distance | via root | via host (F19) | ✓ | ✓ | ✓ (`Text(verbatim:)` = server address / hours) | — |
| 727 | 回家跑 Home return run section (Home private) | `NativeHomeReturnRunSection` | ✓ | ✓ `:11,33` `CYSkeleton(.row)` tabled words | n/a | ✓ `:19` 重试 | via root | via host | ✓ | ✓ | ✓ `NativeHomeReturn` (`#id` numbers verbatim) | — |
| 728 | IM 视频消息 IM video compose + playback | `IMVideoViews` | ✓ | ✓ `:61,91,177` upload / send / load busy in place (P10) | n/a | ✓ `:98` 再试一次, `:178` play failed | via root | via host | ✓ | ✓ | ✓ | — |
| 729 | 合作资源池 Co-op directory (pool, applications, registrations) | `CooperationDirectoryViews` | ✓ | via host | ✓ `:28,97,123` `CYEmptyState` (lists inside a loaded page) | via host | via root | via host (`CooperationComponents:183` 登录) | ✓ | ✓ | ✓ | **→ activity** (low): `:21` 需要先加入俱乐部 has no action; add a 找俱乐部 / Find clubs link (MP coop pool `club-required`) |
| 730 | 内容落地页 Content landing editor (Me → 账号 → 内容落地页) | `ContentLandingScreen` | ✓ | ✓ `:42` `CYLoadingStateView(rows:)` (F2 skeleton) | ✓ `:40` | ✓ `:44` 重试 | via root | ✗ `:47` `contentLanding.signedOut` `CYEmptyState` with no action (signed-out dead end) | ✓ | ✓ | ✓ | **→ mine**: F21 one-liner `CYSignInRequiredState(identifier: "contentLanding.signedOut", title: Text("contentLanding.signedOut"))` |
| 731 | 我的项目 tabs My project template shelf + empty (Me → 我的项目) | `MyProjectTabViews` | ✓ | via host | ✓ `:99` `ContentUnavailableView` + 去发布 CTA (MP cy-empty) | via host | via root | via host | ✓ | ✓ | ✓ (`:131,166,174` server notice / date / address) | — (`:82` template shelf unavailable is an informational row in a loaded list, low) |
| 732 | 传感器预演 Template sensor rehearsal (publish → 模板预演) | `TemplateSensorRehearsalView` | ✓ | n/a (`:83` hold progress bar) | n/a | ✓ `:89` 重试 | n/a | n/a | ✓ | ✓ | ✓ (`:85,117,119` numbers; a11y value via `Measurement`) | — |
| 733 | 草稿故事预览 Project draft story preview (publish → 预览) | `ProjectDraftStoryPreviewView` | ✓ | via controller | ✓ `:109` no chapters | ✓ `:115` stale preview (toolbar 关闭 `:123`) | n/a (local projection) | n/a | ✓ | ✓ | ✓ | — |
| 734 | 故事路线 Story route sections (story home) | `NR2StoryRouteSections` | ✓ | via host | via host | via host | via root | via host | ✓ (`:104` member name `caption` `lineLimit(1)` in a face row, fine) | ✓ | ✓ (titles server text) | — |
| 735 | 话题审核观察 Topic review observation section (publish → 审核) | `ApprovedTopicReviewObservationSection` | ✓ | ✓ `:14` in-section busy after a user tap (P10) | n/a | ✓ `:18` failed text + 检查 button always under it (`:30`) | via root | ✓ `:16` `CYSignInRequiredState` | ✓ | ✓ | ✓ `LocalizedStringResource` catalog keys | — |
| 736 | 选择场次 Topic session selection sheet (topic → 选择场次) | `TopicSessionSelectionView` | ✓ | via host | ✓ `:38,64` empty days / tickets (MP session-picker cy-empty) | ✓ `:35` missing data in a sheet with 关闭 (`:107`) | via root | via host (F26) | ✓ | ✓ | ✓ | — |
| 737 | 带领行进条 Play lead bar (play page top stack) | `PlayLeadBar` | ✓ | n/a | n/a | ✓ `:15` retry twin (MP `.leadbar-retry`) | via root | via host (F19) | ✓ | ✓ | ✓ | — |
| 738 | 采用模板 Template adoption (template detail → 采用为我的草稿) | `TemplateAdoptionViews` | ✓ | ✓ `:45` busy in the adopt button row (P10) | ✓ 没有待办 (`:71`) | ✓ `:47` server message | via root | via host | ✓ | ✓ | ✓ | — |
| 739 | 编辑器结果 / 状态 Editor kit result + state view (publish editors) | `EditorKitResults` (`EditorStateView`) | ✓ | ✓ `:114–124` own redacted placeholder shapes (not a spinner; geometry like `CYSkeleton`) | ✓ `:129` `ContentUnavailableView` + action | ✓ retry `:167` | via root | via host | ✓ (`:121` shape heights, not text) | ✓ `palette.skeletonBase` | ✓ | — (could adopt `CYSkeleton`; not a P42 gap) |
| 740 | 编辑器卡片 Editor kit cards | `EditorKitCards` | ✓ | n/a | n/a | n/a | n/a | n/a | ✓ (`:147,149,227` underline / progress bars) | ✓ | ✓ | — |
| 741 | 编辑器列表 Editor kit lists | `EditorKitLists` | ✓ | n/a | n/a | n/a | n/a | n/a | ✓ | ✓ | ✓ (`:135` count with a11y `ofTotal`) | — |
| 742 | 人群 / 邀请卡 People components (face pile, invite card) | `CYPeopleComponents` | ✓ | n/a | n/a | n/a | n/a | n/a | ✓ (`:40,192` short chips) | ✓ | ✓ (`:207–211` Chinese verbatim is inside `#if DEBUG #Preview`) | — |
| 743 | 使用协议门 Usage consent gate (first launch / sign-in) | `UsageConsentGateView` | ✓ | n/a | n/a | n/a | n/a | n/a (pre-account) | ✓ `:84` `ViewThatFits` → vertical buttons at AX sizes (`lineLimit(1)` + `fixedSize` never truncates) | ✓ | ✓ `AuthEntry` | — |
| 744 | 拍照玩法 Play kit camera | `PlayKitCameraPresentation` | ✓ | ✓ `:42` authorizing busy; `:125` image placeholder in `AsyncImage` | n/a | via kit | n/a | via host (F19) | ✓ | ✓ (`:127` material behind reply over a photo) | ✓ | — |
| 745 | 游戏舞台 Play game stage | `PlayGameStageViews` | ✓ | ✓ `:84` image loading in place | n/a | ✓ `:116` reference picture retry remount | n/a | via host | ✓ | ✓ | ✓ (chapter / lead = server text) | — |
| 746 | 分支选择 Choice kits (branch, vote, timer) | `ChoiceKits` | ✓ | n/a | ✓ `:35` 等待分支 (game state) | via game shell | via root | via host | ✓ | ✓ | ✓ (`:99` `m:ss` timer) | — |
| 747 | 骰子 / 抽卡 Chance kits | `ChanceKits` | ✓ | n/a | n/a | via game shell | n/a | via host | ✓ | ✓ | ✓ (faces / tasks = authored text) | — |
| 748 | 路由错误 Native route error (deep link can't open) | `NativeNavigationCompletionViews` (`NativeRouteErrorView`) | ✓ | ✓ `:112` join-code lookup busy | n/a | ✓ `:8` `ContentUnavailableView` + 首页 + 关闭 | via root | n/a | ✓ | ✓ | ✓ | — |
| 749 | 检定字段 Component author check fields (publish → 组件) | `NativeComponentAuthorCheckFields` | ✓ | n/a | n/a | n/a | n/a | n/a | ✓ | ✓ | ✓ (picker values are authored variable names) | — |
| 750 | 频道 @提及 Channel mention picker (channel → 写消息 → @) | `NativeChannelMentionEntry` | ✓ | ⚠ `:18` bare `ProgressView()` while members / roles load (form stays usable, no words) | n/a | ✓ `:20` failed text | via root | via host | ✓ | ✓ | ✓ | **→ club**: `:18` add the words (`ProgressView("d7.channelMention.loading")` or `CYSkeleton(variant: .row, …)`); `:58` F11 one-liner `RouteUnavailableState(identifier: "d7.channelMention.unavailable", title: Text("d7.channelMention.unavailable"))` (pushed form, no action) |
| 751 | 频道内联媒体 Channel inline media preview | `NativeChannelInlineMediaViews` | ✓ | ✓ `:38` in-place image loader on a tinted placeholder (`AsyncImage`-like) | n/a | ✓ fallback label | via root | via host | ✓ | ✓ | ✓ tabled | — |
| 752 | 成长 / 排行榜对照 Growth & leaderboard parity section | `GrowthAndLeaderboardParitySectionView` | n/a | n/a | n/a | n/a | n/a | n/a | n/a | n/a | ⚠ verbatim audit text | — (no caller in `App/`; not reachable) |
| 753 | 城市骰子 City dice kit (city game) | `CityDiceKit` | ✓ | n/a | n/a | n/a | n/a | n/a | ✓ (`:32` odds bar height is a shape) | ✓ | ⚠ `:24,35,42,43,138` `copy(zh, en)` inline | **→ roam** (copy-only): catalog keys with `%lld` args |
| 754 | 活动商品部件 E1 commerce components (cover art, chips, status) | `E1CommerceComponents` | ✓ | n/a | n/a | n/a | n/a | n/a | ✓ (`:106` chip `lineLimit(1)`, short) | ✓ | ⚠ `:151–153` status chip `copy.t(zh, en)`; `:91` DEBUG ART is behind `debugLabel` | **→ activity** (copy-only): status chip keys |
| 755 | 项目概览地图 Project edit overview kit (publish → 概览) | `ProjectEditOverviewKit` | ✓ | via host | ✓ `:212` map empty overlay (no pins yet) | via host | via root | via host | ✓ (`:207` map height, not text) | ✓ | ✓ `OpsR3Text` | — |
| 756 | 数据胶囊 CY stat pill (game HUD) | `CYStatPill` | ✓ | n/a | n/a | n/a | n/a | n/a | ✓ `fixedSize` pills; host `NativeGameHUD:48` wraps via `ViewThatFits` | ✓ | ✓ | — |
| 757 | 角色成员编辑 Project cast member editor (publish → 角色) | `ProjectEditCastMemberEditor` | ✓ | ✓ `:147,293` avatar / voice upload busy (P10) | ✓ add | via draft | via root | via host | ✓ | ✓ | ✓ (`:318` empty verbatim) | — |

Batch 23 shared causes: **F29** and **F30** (signed-out dead ends in two more shared issue views, found by the batch-19 grep for
`*IssueView` that map `.unauthorized` to text with only 重试). New hand-offs: #730 → mine (F21 one-liner), #750 → club (mention
loader words + F11), #729 → activity (low), #753 → roam / #754 → activity (copy). Gates on this branch: design consistency PASS
(page spinner 0 new, 216 allowed), a11y lint 0 new, en strings blocking 0, contract ratchet new 0 (46 = baseline).

## Matrix — batch 24 (re-check of batch 23 hand-offs + remaining shared issue views + next 30 uncovered view files: creator / owner drafts / workshop library, mod receipts, channel bubble, tickets, template samples, after-sale sections, author forms, maps)

Re-check on `combined-r7` @ `a55a84742` (by file): **closed** #730 (`ContentLandingScreen:47` now `CYSignInRequiredState`). **Still open:**
#750 (`NativeChannelMentionEntry:18` bare `ProgressView()`, `:58` bare `ContentUnavailableView` unavailable) → club; #729
(`CooperationDirectoryViews:21` club-required, no action) → activity (low); #753 (`CityDiceKit:24` `copy(zh, en)`) → roam (copy); #754
(`E1CommerceComponents:151–153`) → activity (copy); #716 (`NativeChannelMessageAttachmentView:24`) #689 (`ClubHostCertImagesSection:69`)
#638 → club; #692 (`BundleReserveWindowView:34`) #661 #715 #719 → activity; #688 → mine; #656 → publish; #551 → roam.

The batch-19 grep for the F24 cause found its last three copies. Each is a private view in one screen file, not shared kit,
so this lane hands them off instead of editing them (rows #758–#760). Every fix is one line, using the F30 pattern:
`if <signed-out>, let signIn = rootSignIn.signedOutAction(fallback: rootTabSwitch) { Button(action: signIn) { Text("auth.signIn") }.buttonStyle(.borderedProminent) }`
with `@Environment(\.rootSignIn)` + `@Environment(\.rootTabSwitch)`.

| # | Screen (route) | Native file | Ld | Loading | Empty | Err | Off | SO | AX | Dark | i18n | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 758 | 创作中心 Creator content center (Me → 创作中心) | `CreatorContentViews` (`CreatorContentCenterView`) | ✓ | ✓ `:271` `CYSkeleton(.card)` | ✓ | ✓ `:272` + 重试 | via root | ✗ `:269,315` `issue(.login)` → `CreatorContentIssueView` **without `onLogin`**: the reason text with no button (retry is hidden for `.login`), a signed-out dead end. 我的项目 (`:205`) passes `onLogin` and is fine | ✓ | ✓ | ✓ | **→ mine**: in `CreatorContentIssueView` use `onLogin ?? rootSignIn.signedOutAction(fallback: rootTabSwitch)` (fixes every host), or pass `onLogin:` at `:315` |
| 759 | 我的草稿 Owner draft browser + detail (Me → 账号 → 草稿) | `OwnerDraftBrowserView` | ✓ | ✓ `:57` `CYSkeleton()` | ✓ `:59` | ✓ `:63,130` `OwnerDraftFailureView` + 重试 | via root | ⚠ `:147` `.unauthorized` → `ownerDraft.stale` ("go back and reopen") with **重试**, which reloads into the same 401 | ✓ | ✓ | ✓ | **→ publish**: `.unauthorized` → 登录 (F30 pattern) instead of 重试; `.staleSession` keeps its words (pushed page, back works) |
| 760 | 我的创意工坊 Workshop owned library + detail (Me → 工坊 → 已获得) | `WorkshopOwnedLibraryView` | ✓ | ✓ `:70` `CYSkeleton(.row)` tabled | ✓ `:73` `ContentUnavailableView` | ✓ `:77` + 重试 `:79` | via root | ✗ `:235` `.unauthorized` / `.staleSession` → 账号已变化，请登录后重新打开此页面 / "Sign in and open this page again" as **plain text, no button**; the invalidated phase hides 重试 (`:78`, `:173`): a signed-out dead end | ✓ | ✓ | ✓ `WorkshopOwned` table | **→ publish**: add 登录 under `WorkshopOwnedFailureView` for those two issues (F30 pattern) |
| 761 | 模组动作回执 Mod native action receipt (play → 高级玩法) | `ModInstallationNativeActionReceiptView` | ✓ | n/a | n/a | n/a | n/a | via host (F19) | ✓ | ✓ | ⚠ `:12–70` private `copy(zh, en)` inline | **→ journey** (copy-only) |
| 762 | 模组组合安装回执 Mod composition installation receipt (工坊 → 安装) | `ModCompositionInstallationReceiptView` | ✓ | n/a | n/a | n/a | n/a | via host | ✓ (`:39` 44 pt icon tile) | ✓ | ⚠ `:8–47` `copy(zh, en)` inline | **→ publish** (copy-only) |
| 763 | 城市领地通知卡 City territory notice card | `CityTerritoryNoticeCard` | n/a | n/a | n/a | n/a | n/a | n/a | n/a | n/a | ⚠ `copy(zh, en)` | — (only `CityKitFixtures` calls it; not reachable) |
| 764 | 套餐详情 Bundle detail (E1 design) | `BundleDetailView` | n/a | n/a | n/a | n/a | n/a | n/a | n/a | n/a | ⚠ `copy.t` | — (`BundleDetailView` only from `E1BundleFixtures` / `E4PurchaseFixtures`; `BundleIncludedRow` is reused by the order summary sheet, a part) |
| 765 | 频道消息气泡 Channel message bubble (channel chat) | `NativeChannelMessageBubbleView` | ✓ | n/a | n/a | ✓ `:21–62` recalled / unavailable notes per kind (attachment, check-in, location, voice, file) | via root | via host | ✓ | ✓ (`tone: .orange` = `CYColor` tone enum) | ✓ `NativeChannelMessage` table (`:212` `copy(key)`) | — |
| 766 | 票种报名阵容 Activity ticket registrant rows (activity detail → 票种) | `ActivityTicketRegistrantRows` | ✓ | via host | ✓ `:62` 这个票种还没有人报名 | via host | via root | via host | ✓ (`:90` avatar size is scaled) | ✓ | ⚠ `:22,24,37,62,82` `copy.t(zh, en)` | **→ activity** (copy-only) |
| 767 | AI 设计反馈 Club AI design feedback chips (club → AI 设计) | `ClubAIDesignFeedbackViews` | ✓ | via host | n/a | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 768 | 模板配置 Owned template configuration (工坊 → 专业版 → 配置) | `OwnedTemplateConfigurationView` | ✓ | ✓ `:21` `CYLoadingStateView(rows:)` (F2 skeleton) | n/a | ✓ `:84` `CYEmptyState(.failure)` + 查看我的玩法 + 重新加载 `:98` | via root | via host | ✓ | ✓ | ✓ | — |
| 769 | 地点笔记 Roam place note (map home card, live roam) | `RoamMapHomePlaceNote` | ✓ | via host | ✓ `:58` sources only when present | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 770 | 请求编号行 Request reference row (pay, payout, form) | `RequestReferenceRow` | ✓ | n/a | n/a | n/a | n/a | n/a | ✓ | ✓ | ✓ | — |
| 771 | 订单号复制 Profile order number copy section | `ProfileOrderNumberCopySection` | ✓ | n/a | n/a | n/a | n/a | n/a | ✓ | ✓ | ✓ | — |
| 772 | 复制按钮 Native copy text button (Settings → 支持) | `NativeCopyTextButton` | ✓ | n/a | n/a | n/a | n/a | n/a | ✓ | ✓ | ✓ | — |
| 773 | NPC 聊天导出 NPC chat data export button | `NPCChatDataExport` | ✓ | n/a | n/a | via host | n/a | via host | ✓ | ✓ | ✓ | — |
| 774 | 票夹伴随卡 Ticket wallet companion card | `TicketWalletCompanionCard` | ✓ | n/a | ✓ `:27` "—" with a spoken label | n/a | n/a | n/a | ✓ | ✓ | ✓ | — |
| 775 | 出示票券 Ticket pass present mode (票夹 → 出示) | `TicketPassPresentView` | ✓ | n/a | ✓ optional date / place / number rows | n/a | n/a (offline pass) | n/a | ✓ (`:32` centred multiline) | ✓ black backdrop is intentional for scanning (full brightness, restored on close) | ⚠ `:25,30` `c.t(zh, en)` | **→ activity** (copy-only) |
| 776 | Apple 钱包票券 Ticket Apple Wallet pass button | `TicketAppleWalletPass` | ✓ | n/a | n/a | via host | n/a | n/a | ✓ | ✓ | ✓ | — |
| 777 | 模板示例 Template sample browser (publish → 模板 → 示例) | `TemplateSampleBrowserView` | ✓ | n/a (local samples) | n/a | ✓ `:113` templateSamples.unavailable notice above the still-usable list | n/a | n/a | ✓ | ✓ | ✓ | — |
| 778 | 模组升级 Workshop mod upgrade sheet (工坊 → 已购 → 升级) | `WorkshopModUpgradeSheetView` | ✓ | n/a | ✓ `:59` workshopUpgrade.noFeatureChange | n/a (presentation built by host) | via root | via host | ✓ | ✓ | ✓ (verbatim = server terms / capability ids) | — |
| 779 | 提现申请 Withdrawal apply section (Me → 钱包 → 提现) | `WithdrawalApplyParitySection` | ✓ | n/a | n/a | n/a | n/a | via host | ✓ | ✓ | ✓ | — (money switches unchanged) |
| 780 | 订单售后段 WP09 after-sale sections (订单详情: 交付, 支付返回, 部分退款, 来源, 收益) | `WP09AfterSaleSections` | ✓ | via host | ✓ `:97` unknown placeholder (`WP09Copy.unknown`) | via host | via root | via host | ✓ | ✓ | ⚠ `W8Text.t(zh, en)` inline throughout; `:196` `WorkshopPaidInstallAuthority.notice` shows the raw code `PAID_INSTALL_AUTHORITY_UNAVAILABLE` to the player (`WorkshopPaidInstallView:63`) | **→ mine** (copy-only, order sections); **→ publish**: drop the raw reason code from the paid-install notice (P1 visible internal code) |
| 781 | 话题主题徽章 Topic theme badge / stat row | `TopicXcxThemeBadge` | ✓ | n/a | n/a | n/a | n/a | n/a | ✓ | ✓ | ✓ | — |
| 782 | 模板货架封面 Template shelf art | `TemplateShelfArt` | ✓ | n/a | ✓ `:164` meta only when present | n/a | n/a | n/a | ✓ | ✓ | ✓ | — |
| 783 | D20 规则 Project edit D20 sheet (publish → 规则) | `ProjectEditD20Sheet` | ✓ | n/a | ✓ `:323,428` read-only empties | via draft | via root | via host | ✓ | ✓ | ✓ | — |
| 784 | 密度地图 Questify density map (search map, nearby teams) | `QuestifyDensityMap` | ✓ | via host | ✓ `:326` no pins | via host | via root | via host | ✓ | ✓ | ✓ (`Text("")` = empty a11y hint default) | — |
| 785 | 迷雾层 Fog overlay layer (roam fog map) | `FogOverlayLayer` | n/a | n/a | n/a | n/a | n/a | n/a | n/a | ✓ level-A map effect (white trail on the fog) | n/a | — |
| 786 | 静态位置卡 IM static location card | `IMStaticLocationCardView` | ✓ | n/a | ✓ `:56` address only when present | n/a | n/a | n/a | ✓ (`:33` map snapshot height, not text) | ✓ | ✓ | — |
| 787 | 今日集合点地图 Home today meeting point map (Home, activity detail) | `HomeTodayMeetingPointMap` | ✓ | n/a | ✓ marker title falls back | n/a | n/a | n/a | ✓ | ✓ | ⚠ `:42,51,52` `copy(en, zh)` inline | **→ home** (copy-only) |
| 788 | 月度回顾详情 Roam monthly recap detail (护照 → 周年) | `RoamMonthlyRecapDetailView` | ✓ | n/a | n/a | ✓ stale presentation shows nothing + 关闭 `:56` | n/a | via host | ✓ | ✓ | ✓ | — |
| 789 | 位置提示 Roam home location notice | `RoamHomeLocationNotice` | ✓ | n/a | n/a | ✓ `:22` blocked notice | n/a | n/a | ✓ | ✓ | ✓ | — |
| 790 | AI 额度 Publishing AI quota section (AI 草稿 sheet) | `PublishingAIQuotaSection` | ✓ | ✓ `:10` in-section loader after a read (labelled; the sheet stays usable) | ✓ `:40` not read yet | ✓ `:42` failed + 刷新 `:47`; `:45` unavailable | ✓ `:45` wifi.slash | via host | ✓ | ✓ | ✓ | — |
| 791 | 编辑资料入口 Profile self-edit access (public profile → 编辑) | `ProfileSelfEditAccess` | ✓ | n/a | n/a | ✓ `:35` changed + 关闭 `:37` | n/a | via host | ✓ | ✓ | ✓ (`:41` diagnostics are `#if DEBUG`) | — |
| 792 | 城市地图层 City map layer (city roam) | `CityMapLayer` | ✓ | via host | via host | via host | via root | via host | ✓ (`:219–235` 44 pt pin hit area, shapes only) | ✓ level-A map pins (white / black over the map tiles, both themes) | ✓ | — |
| 793 | 导演台事件 Play director incident form | `PlayDirectorIncidentForm` | ✓ | n/a | ✓ `:272,288` no plan caption | via host (F19) | via root | via host | ✓ | ✓ | ✓ | — |
| 794 | 零血作者 Native zero-HP author view (publish → 规则) | `NativeZeroHPAuthorView` | ✓ | n/a | n/a | ✓ `:204` validation issues section | via root | via host | ✓ | ✓ | ✓ (`copy.text("zeroHP.copy.*")` keys) | — |
| 795 | 富文本故事 Project edit rich story forms, initial state, template detail forms, editor fields | `ProjectEditRichStoryForms`, `ProjectInitialStateEditor`, `TemplateAuthoringDetailForms`, `EditorKitFields` | ✓ | n/a | ✓ optional rows | ✓ `TemplateAuthoringDetailForms:317` validation section | via root | via host | ✓ | ✓ (`EditorKitFields:22,336` `palette.danger`) | ✓ (`:137` before → after values verbatim) | — |

Batch 24: **no new shared fix.** The last three F24-cause issue views are private to one screen each, so they are hand-offs,
not edits (#758 → mine, #759 #760 → publish). Other new hand-offs: #780 → publish (raw reason code in the paid-install notice, P1) and
copy-only rows #761 → journey, #762 → publish, #766 #775 → activity, #780 → mine, #787 → home. Gates on this branch: see the commit.

## Matrix — batch 25 (re-check of batch 24 hand-offs + next 32 uncovered player parts: roam share / map / fog / city guide, session entries, registration pay, search map, square video, settings entries, team pool)

Re-check on `combined-r7` @ `fbdc2f827` (by file): **closed** #758 (`CreatorContentViews:206,319` pass `onLogin: rootSignIn.signedOutAction`),
#759 (`OwnerDraftBrowserView:147` `.unauthorized` → `ownerDraft.signIn.detail` + root 登录), #760 (`WorkshopOwnedLibraryView:247–253`
`workshopOwned.signIn`), #656 (`TemplateScanResponseEditor:156` now `CYColor.bgSurfaceSubtle`), #638 (`club.gov.customers.clearFilters`),
#729 (`CooperationDirectoryViews:30` club-required way forward). **Still open:** #780 (`WP09AfterSaleSections:194–198` raw
`PAID_INSTALL_AUTHORITY_UNAVAILABLE` in the notice) → publish; #750 (`NativeChannelMentionEntry:18` bare `ProgressView()`, `:58` bare
unavailable) #716 (`NativeChannelMessageAttachmentView:24`) #689 (`ClubHostCertImagesSection:68` sign-in footer text) → club; #692
(`BundleReserveWindowView:34` no action) → activity; #551 (`NearbyTeamMapViews:299` recruit empty, no action) → roam. Copy-only rows not re-checked.

Columns as batch 1.

| # | Screen (route) | Native file | Ld | Loading | Empty | Err | Off | SO | AX | Dark | i18n | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 796 | 漫游分享渠道 Roam share channel picker (漫游 → 分享) | `RoamShareChannelPicker` | ✓ | n/a | n/a | n/a | via root | via host | ✓ | ✓ | ✓ catalog keys | — |
| 797 | 漫游相册分享指引 Roam share album guide | `RoamShareAlbumGuideView` | ✓ | n/a | n/a | n/a | via root | via host | ✓ | ✓ | ✓ (`:45` `#城瘾CityFog` is the brand hashtag, both languages) | — |
| 798 | 漫游出发前规则 Roam preflight rules | `RoamPreflightRulesView` | ✓ | n/a | n/a | n/a | via root | via host | ✓ | ✓ | ✓ `LocalizedStringKey` rule keys | — |
| 799 | 漫游地点头部 Roam place header (地点 sheet) | `RoamPlaceHeaderView` | ✓ | via host | n/a | via host (F25) | via root | via host | ✓ | ✓ | ✓ | — |
| 800 | 护照格缩略图 Roam passport tile thumbnail | `RoamPassportTileThumbnail` | ✓ | n/a (empty value keeps the glyph) | ✓ | n/a | via root | via host | ✓ (`:22` 36 pt art) | ⚠ `:61` track drawn white on `Color.black` in both themes (map surface, OWNER RULE 3 distinctive) | ✓ | **→ roam** (low): keep if intended as the map look; else `CYColor.bgSurfaceSubtle` + `.primary` stroke |
| 801 | 漫游地图 Roam map view | `RoamMapView` | ✓ | via host | via host | via host | via root | via host | ✓ | ✓ system map | ✓ (`:29` empty `Text("")` is the no-pin a11y value) | — |
| 802 | 迷雾图层 Roam live fog host | `RoamLiveFogHost` | ✓ | n/a (no fog = nothing) | n/a | n/a | via root | via host | ✓ | ✓ | ✓ | — |
| 803 | 实时卡片条 Roam live cards strip (P-32 live peek) | `RoamLiveCardsStrip` | ✓ | via host | ✓ empty read = no section (MP) | via host | via root | via host | ✓ `:125,127` `lineLimit(2)` on title/meta | ✓ | ✓ | — |
| 804 | 本城推荐 Roam city guide | `RoamCityGuide` | ✓ | n/a static catalog | n/a | n/a | n/a (static) | n/a | ✓ `:89` card widens with Dynamic Type | ✓ | ✓ | — |
| 805 | 漫游区域选择 Roam area picker | `RoamAreaPicker` | ✓ | n/a | n/a | ✓ `:41,53` invalid coordinate lines (`dangerText`) | via root | via host | ✓ | ✓ | ✓ | — |
| 806 | 主题自玩入口 Session topic self-play | `SessionTopicSelfPlayView` | ✓ | via `TopicSelfPlaySheet` | n/a | ✓ `TopicSelfPlayUnavailableSheet` + 完成 | via root | via session | ✓ | ✓ | ✓ | — |
| 807 | 主题浏览入口 Session topic browser | `SessionTopicBrowserView` | ✓ | via `TopicBrowserView` (F26) | via host | via host | via root | ✓ F26 登录 | ✓ | ✓ | ✓ | — |
| 808 | 队伍入口 Session team views (team / channels) | `SessionTeamViews` | ✓ | via host | via host | fixed (F31) `:73,77` channel routes | via root | via session | ✓ | ✓ | ✓ | — |
| 809 | 报名 sheet Session registration sheet | `SessionRegistrationSheet` | ✓ | via host | n/a | via host | via root | via session | ✓ | ✓ | ✓ | — |
| 810 | 报名定位保留 Session location holds section | `SessionLocationHoldsSection` | ✓ | via host | n/a | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 811 | 候补订单 sheet Registration waitlist order | `RegistrationWaitlistOrderSheet` | ✓ | via host | n/a | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 812 | 支付成功时刻 Registration pay moment (OWNER RULE 3 payment) | `RegistrationPayMoment` | ✓ | n/a | n/a | n/a | n/a | n/a | ✓ (`:46,51` art frames only; Reduce Motion skips the burst) | ✓ | ✓ | — |
| 813 | 支付方式行 Registration pay method section | `RegistrationPayMethodSection` | ✓ | n/a | n/a | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 814 | 地图画布 Search map canvas | `SearchMapCanvas` | ✓ | via host | via host | via host (F27) | ✓ `:49` offline map label + ground token | via host | ✓ `:131` 44 pt pin hit area | ✓ | ✓ | — |
| 815 | 地图活动卡 Search map activity card | `SearchMapActivityCard` | ✓ | n/a | n/a | n/a | ✓ `:13` no image when offline | n/a | ✓ shared `QuestifyImageEntityCard` | ✓ | ✓ | — |
| 816 | 工单入口 Support ticket read entry (我的) | `SupportTicketReadEntry` | ✓ | n/a (link row) | n/a | n/a | via root | via destination | ✓ | ✓ | ✓ | — |
| 817 | 广场视频 Square post video (compose + player) | `SquarePostVideoViews` | ✓ | via composer | n/a | ✓ `SquarePostLocalMediaIssue` cases | via root | via composer (F29) | ✓ (`:179,215` media frames) | ✓ | ✓ (`:172` VoiceOver full duration units) | — |
| 818 | 攻略模式卡 Social guide mode row | `SocialGuideXcxParity` | ✓ | n/a | n/a | n/a | via root | via host (F28) | ✓ | ✓ | ✓ | — |
| 819 | 支线任务入口 Side-quest player entry (map) | `SideQuestPlayerEntry` | ✓ | n/a | ✓ pending-backend line + em dash count | n/a | via root | n/a | ✓ `fixedSize` + 44 pt min height | ✓ | ✓ tabled `MapCoreEntry` | — |
| 820 | 店铺 NPC 引导 Shop NPC scripted guide | `ShopNPCScriptedGuideView` | ✓ | n/a | ✓ `:25` no rules, `:30` no progress | ✓ `:31,32` unavailable / too large | via root | via host | ✓ | ✓ | ✓ | — |
| 821 | 支持与安全 Settings support & safety entry | `SettingsSupportSafetyEntry` | ✓ | n/a | n/a | n/a | via root | n/a | ✓ | ✓ | ⚠ `:10` clause is inline zh/en (documented draft pending owner legal text FP-O7) | — (legal copy, owner) |
| 822 | 我的发票入口 Settings invoice entry | `SettingsInvoiceEntry` | ✓ | via F9 host | via host | via host | via root | ✓ `:44` 登录 (FIN-11-7) | ✓ | ✓ | ✓ | — |
| 823 | 二次报名统计 Second registration stats | `SecondRegistrationStatsView` | ✓ | n/a (fixture-only until backend) | ✓ | n/a | ✓ `:45` offline example label | n/a | ✓ | ✓ | ✓ | — |
| 824 | 安全披露横幅 Safety disclosure banner | `SafetyDisclosureBanner` | ✓ | n/a | n/a | n/a | ✓ offline-node disclosure `:19` | n/a | ✓ | ✓ | ✓ | — |
| 825 | 队伍席位 Team seat facts + join seats | `TeamSeatFactsViews` | ✓ | n/a | ✓ unknown counts draw nothing | n/a | via root | via host | ✓ (`:81,150,163` seat circles `@ScaledMetric`-sized art) | ✓ | ✓ | — |
| 826 | 团队共享提示 Team pool hint section (play) | `TeamPoolHintSection` | ✓ | n/a | n/a | ✓ `:168` notices + request reference row | via root | ✓ `.notMember` notice | ✓ | ✓ | ⚠ `:25–143,174,178,179` `c.t(zh, en)` inline (hints, skip dialog, timer, 3 notices) | **→ journey** (copy-only): catalog keys; `:179` says 请刷新后重试 with no retry here (low) |
| 827 | 票券预览 Order pass preview (订单 → 票) | `OrderPassPreviewView` | ✓ | via `VerificationCodeView` | n/a | ⚠ `:14` disabled factory → `ContentUnavailableView` with no action on a pushed page (F11 cause) | via root | via host | ✓ | ✓ | ✓ | **→ activity** (low): `actions:` 返回 when `isPresented`, or `RouteUnavailableState(identifier: "verificationCode.disabled", title: Text("verificationCode.ticket.title"))` |

Batch 25: **F31 applied** (`NativeChannelManagementUnavailableView`, 6 call sites: channel directory / detail / permissions
`NativeChannelManagementViews:191,453,583`, webhook `NativeChannelManagementWebhookEntry:85`, team channel routes `SessionTeamViews:73,77`;
also the open part of #157 `:754`). New hand-offs: #826 → journey (copy), #827 → activity (low, F11), #800 → roam (low).

## Matrix — batch 26 (re-check of batch 25 hand-offs + next 33 uncovered player parts: club ops / governance returns, ClubKit, club create, director sheet, club posts)

Re-check on `combined-r7` @ `9c68ef743` (by file): **closed** #826 (`TeamPoolHintSection` now catalog keys `teamPool.*` via
`appLocalized`), #827 (`OrderPassPreviewView:22–25` 返回 when `isPresented`), #800 (`RoamPassportTileThumbnail:62` now
`CYColor.bgSurfaceSubtle` + `.primary`), #780 (`WP09AfterSaleSections:205` the notice is a plain sentence; the `reason` code is no longer shown).
**Still open:** #750 (`NativeChannelMentionEntry:18` bare `ProgressView()`, `:58` bare unavailable) #716 (`NativeChannelMessageAttachmentView:24`
no action) #689 (`ClubHostCertImagesSection:69` sign-in footer text, no button) → club; #692 (`BundleReserveWindowView:34` no action) → activity;
#551 (`NearbyTeamMapViews:299` recruit empty, no action) → roam.

Columns as batch 1. All 33 files are parts with no own read (0 page loaders, 0 state views); loading / error / offline /
signed-out come from the host (`ClubReadScreen` F5 skeleton, club governance coordinator, root offline banner, root sign-in).

| # | Screen (route) | Native file | Ld | Loading | Empty | Err | Off | SO | AX | Dark | i18n | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 828 | 俱乐部主题详情指标 Club topic detail metrics | `ClubTopicDetail+Port` | ✓ | via host | ✓ `:30` em dash for no value | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 829 | 帖子编辑退出确认 Club post edit exit control | `ClubPostEditExitControl` | ✓ | n/a | n/a | n/a | via root | via host | ✓ | ✓ | ✓ `appLocalized` keys | — |
| 830 | 活动表单字段 Club ops event form fields | `ClubOpsEventFormFields` | ✓ | n/a | n/a | ✓ `:100` reason validation | via root | via host | ✓ | ✓ | ✓ | — |
| 831 | 主理人申请材料 Club host application materials | `ClubHostApplicationMaterials` | ✓ | via host | n/a | ✓ `blocksSubmission` items | via root | via host | ✓ (`:117` 64 pt image thumbs; `:142` zero-size sheet anchor) | ✓ | ✓ | — |
| 832 | 项目俱乐部字段 Project club lead fields (publish) | `ProjectClubLeadFields` | ✓ | n/a | n/a | n/a | via root | via host | ✓ | ✓ | ✓ | — |
| 833 | 主题设置开关 Club topic settings inline toggles | `ClubTopicSettingsInlineToggles` | ✓ | n/a (busy `saving`) | n/a | ✓ `:66–70` roll back + server sentence or `club.topicSetting.saveFailed` | via root | via coordinator | ✓ | ✓ | ✓ | — |
| 834 | 帖子引用卡 Club post reference view | `ClubPostReferenceView` | ✓ | n/a | ✓ `:55` em dash | n/a | via root | n/a | ✓ (`:91` 40 pt thumb) | ✓ | ✓ | — |
| 835 | 签到更正回执 Club attendance correction return | `ClubAttendanceCorrectionReturn` | ✓ | via host | n/a | via sheet | via root | via coordinator | ✓ (`:133` zero-size sheet anchor) | ✓ | ✓ | — |
| 836 | 俱乐部骨架 Club read skeleton (F5 shape) | `ClubReadSkeleton` | ✓ | ✓ P42 `.redacted` rows / detail, label + `.updatesFrequently` | n/a | n/a | n/a | n/a | ✓ (`:49,65` art frames; text is system styles) | ✓ fills | ✓ (`:51–75` verbatim placeholders are redacted, a11y uses `label`) | — |
| 837 | 申诉提交回执 Club case submission return | `ClubCaseSubmissionReturn` | ✓ | via host | n/a | via sheet | via root | via coordinator | ✓ | ✓ | ✓ | — |
| 838 | 俱乐部类型 / 方向编辑 Club profile choice editor | `ClubProfileChoiceEditor` | ✓ | n/a | ✓ `:50,52` choose-type / no-directions lines | n/a | via root | via host | ✓ `:116` `fixedSize` | ✓ | ✓ | — |
| 839 | 节点答案 Club node answer content | `ClubNodeAnswerContent` | ✓ | n/a | ✓ empty value = no row | n/a | n/a | n/a | ✓ | ✓ | ✓ | — |
| 840 | 俱乐部接口板 Club gap board (`ClubGapBoardView`) | `ClubGapSurfaces` | n/a | n/a | n/a | n/a | n/a | n/a | n/a | n/a | (inline zh/en, method + path, fixed IDs) | — not mounted in App (tests only: `ClubGapClientTests`, `K60ClubGapContractTests`); diagnostic, not a player screen |
| 841 | 作者资料 Club post author profile (push) | `ClubPostAuthorProfile` | ✓ | via `SocialPublicProfileView` (F4) | n/a | via host (F28) | via root | ✓ F28 登录; stale identity dismisses | ✓ | ✓ | ✓ | — |
| 842 | 俱乐部频道管理入口 Channel management (club entry) | `NativeChannelManagementClubEntry` | ✓ | via entry | via entry | ✓ F31 返回 | via root | via session | ✓ | ✓ | ✓ | — |
| 843 | 申请主理人链接 Club create host application link | `ClubCreateHostApplicationLink` | ✓ | n/a | n/a | n/a | via root | via destination | ✓ | ✓ | ✓ | — |
| 844 | 解除封禁回执 Club ban removal return | `ClubBanRemovalReturn` | ✓ | via host | n/a | via sheet | via root | via coordinator | ✓ | ✓ | ✓ | — |
| 845 | 队伍进度 sheet Club director team sheet | `ClubDirectorTeamSheet` | ✓ | n/a (projection) | ✓ opened only when `hasTeams` (`ClubTopicDirectorMount:355`); empty broadcasts = no section | ✓ abnormal rows `warningText` + 待确认 | via root | via host | ✓ `.medium/.large` detents | ✓ | ✓ | — |
| 846 | 我的俱乐部链接 Club operations context / my-club link | `ClubOperationsContext` | ✓ | n/a | n/a | n/a | via root | via host | ✓ | ✓ | ✓ | — |
| 847 | 管理审核确认 Club management review owner | `ClubManagementReviewOwner` | ✓ | via coordinator | n/a | via sheet | via root | via coordinator | ✓ | ✓ | ✓ | — |
| 848 | 社区来源入口 Club community feed source entry | `ClubCommunityFeedSourceEntry` | ✓ | n/a | ✓ `:16` fallback `club.detail` | n/a | n/a | n/a | ✓ | ✓ | ✓ | — |
| 849 | 治理动态帖子 Club governance feed post | `ClubGovernanceFeedPostView` | ✓ | via host | ✓ `:33` unknown author, `:51` no images = no strip | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 850 | 创建页当前记录 Club create current record section | `ClubCreateCurrentRecordSection` | ✓ | via host | n/a | ✓ (the "do not resubmit" sentence is the recovery state) | via root | via host | ✓ | ✓ | ⚠ `:9,12–14` inline `locale … == "zh" ? … : …` label + sentence | **→ club** (copy-only): catalog keys |
| 851 | 创建俱乐部套件 ClubKit create (fields, city picker) | `ClubKit/ClubCreateKit` | ✓ | n/a | ✓ `:147` city search no-match | ⚠ `:170` missing-city error tint is `Color.red` (system red, adapts to dark, but not the token) | via root | via host | ✓ | ✓ (system red) | ⚠ `:139` hot-city list is Chinese names in both languages | **→ club** (low): `CYColor.dangerText`; city names via a localized display name if `en` should read "Shanghai" (stored value stays zh) |
| 852 | 俱乐部 R1 套件 ClubKit R1 rows | `ClubKit/ClubR1Kit` | ✓ | n/a | ✓ `:16` em dash | n/a | n/a | n/a | ✓ | ✓ | ✓ `clubR1` keys | — |
| 853 | 徽章图案 ClubKit badge art | `ClubKit/ClubBadgeArtKit` | ✓ | n/a | ✓ name-seeded fallback art | n/a | n/a | n/a | ✓ (`:166` 72 pt art) | ✓ | ✓ (`:13–35` zh/en words are icon-matching keywords, not shown) | — |
| 854 | 工作台套件 ClubKit workbench | `ClubKit/ClubWorkbenchKit` | ✓ | via host | ✓ no hint / no name = no row | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 855 | 成员操作套件 ClubKit member actions | `ClubKit/ClubMemberActionKit` | ✓ | n/a | ✓ no destructive = no section | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 856 | 徽章管理入口 Club badge management host | `ClubBadgeManagementHost` | ✓ | via `ClubBadgeManagementView` | via view | via view (stale flow retires) | via root | via host factory (nil = no entry) | ✓ | ✓ | ✓ | — |
| 857 | 活动名单（内联）Club ops event inline roster | `ClubOpsEventInlineRoster` | ✓ | via host | ✓ `:37` `clubOpsEvent.roster.emptyBucket` (a bucket filter; the other buckets are the way forward) | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 858 | 资料草稿恢复 Club profile draft recovery section | `ClubProfileDraftRecoverySection` | ✓ | n/a | n/a | ✓ restore / discard / read fresh actions | ✓ `localDraft.localOnly` | via host | ✓ | ✓ | ✓ tabled `ClubProfileLocalDraft` | — |
| 859 | 方向图标标签 Club MP asset views (direction label) | `ClubMPAssetViews` | ✓ | n/a | ✓ unknown value = no icon | n/a | n/a | n/a | ✓ `:43` `@ScaledMetric` icon | ✓ template | ✓ (`:25–34` zh are server values; label is `club.ops.value.*`) | — |
| 860 | 角色管理回执 Club role management return | `ClubRoleManagementReturn` | ✓ | via host | n/a | via sheet | via root | via coordinator | ✓ | ✓ | ✓ | — |

Batch 26: no new shared cause. New hand-offs: #850 → club (copy), #851 → club (low: token + city names).

## Matrix — batch 27 (re-check of batch 26 hand-offs + next 30 uncovered player parts: bundle refund, play team / submission / RPG / branch history / AI score / album, activity detail parts + editor, order cards, MPGap roam / registration / official parts)

Re-check on `combined-r7` @ `f7a25b543` (by file): **closed** #750 (`NativeChannelMentionEntry:18` now `CYSkeleton(.row)`, `:61`
`RouteUnavailableState`), #716 (`NativeChannelMessageAttachmentView:24` `RouteUnavailableState` with the page's words), #689
(`ClubHostCertImagesSection:56–62` 登录 via `rootSignIn.signedOutAction`). **Still open:** #850 (`ClubCreateCurrentRecordSection:9–14`
inline zh/en) #851 (`ClubKit/ClubCreateKit:170` `Color.red`, `:139` zh-only hot cities) → club; #692 (`BundleReserveWindowView:34`
no-window state, no action) → activity; #551 (`NearbyTeamMapViews:299` recruit empty, no action) → roam.

Columns as batch 1. All 30 files are parts or sheets with no own first read (0 page loaders); loading / error / offline /
signed-out come from the host (play coordinator + `PlayExperienceIssueView` F19, activity detail host, root offline banner,
root sign-in). Four views are not mounted in App (no caller outside their file) and get one row each, marked "not mounted".

| # | Screen (route) | Native file | Ld | Loading | Empty | Err | Off | SO | AX | Dark | i18n | Hand-off |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 861 | 退款申请 Bundle refund apply | `BundleRefundApplyView` | n/a | n/a | n/a | n/a | n/a | n/a | n/a | n/a | (inline `W8Text` zh/en) | — not mounted (file doc: "Unmounted"; money gate closed) |
| 862 | 退款报价 Bundle refund quote | `BundleRefundQuoteView` | ✓ | via `BundleCommerceStatus` (F14) | ✓ `Cloud03Copy.shown` em dash per value | ✓ `:78` server reason sentence | via root | via host | ✓ (`.dataXL` amount is a text style) | ✓ | ✓ tabled `catalog(_:)` keys | — |
| 863 | 队伍状态 Play player team status | `PlayPlayerTeamStatusView` | ✓ | via play host | ✓ `:24` unnamed teammate → `playerTeam.teammate` | via host (F19) | via root | via host | ✓ | ✓ | ✓ | — |
| 864 | 提交状态 Play player submission status | `PlayPlayerSubmissionStatusView` | ✓ | via play host | ✓ `:12` `playerSubmission.unconfirmed` | ✓ `:24` reason | via root | via host | ✓ | ✓ | ✓ | — |
| 865 | 玩法模板展示 Discovery play template presentation | `DiscoveryPlayTemplatePresentationView` | ✓ | via discovery host | ✓ `:42` no gallery = no section | via host | via root | n/a (public) | ✓ | ✓ | ✓ | — |
| 866 | 跑团组件 Play RPG components (checklist, dice roller sheet) | `PlayRPGComponents` | ✓ | n/a (local dice) | ✓ | n/a | n/a (on device, `:96` says so) | n/a | ✓ | ✓ | ⚠ `:63–165` 16 inline `W8Text.t(zh, en)` strings (bilingual, outside the catalog) | **→ journey** (copy-only): catalog keys when next touched |
| 867 | 活动编辑 Activity editing form (pushed from 简单发布 / 我的项目) | `ActivityEditingView` | ✓ | ⚠ no first read: `:176` the form opens on a 读取 / Load button (`activityEdit.load`); the adapter skeleton (#612) only covers the controller, so the player taps to load | ✓ fields hidden until a draft is read | ✓ `:144–147` conflict / unknown / rejected sentence | via root | via host (`MyProjectActivityEditorAdapter` revokes) | ✓ `fixedSize` values | ✓ | ⚠ `:186` `operationID.uuidString` and `:228` `review.id.uuidString` shown as body text (raw request ids on a player screen) | **→ publish**: run `owner.load()` in `.task` on first appear with `CYSkeleton(.formSection)` while `busy && draft == nil` (keep the button as 重新读取); move the two UUIDs into a disclosure / `accessibilityIdentifier` only |
| 868 | 补缴 Order repay section | `OrderRepaySection` | ✓ | via `RegistrationPaySection` | n/a | via pay section | via root | via host | ✓ | ✓ | ✓ | — (money switches unchanged) |
| 869 | 订单卡片 Order card components | `OrderCardComponents` | ✓ | n/a | ✓ `:114` em dash, `:129` `activity.priceUnknown` a11y | n/a | n/a | n/a | ✓ `.dataXL` | ✓ | ✓ | — |
| 870 | 活动评价 Activity reviews section | `ActivityReviewsSection` | ✓ | via detail host | ✓ `:46–51` confirmed-empty vs preview-unavailable lines; the write entry sits above them (the action) | ✓ `previewUnavailable` | via root | via host | ✓ `fixedSize` | ✓ | ✓ | — |
| 871 | 活动展示组件 Activity presentation components (row, meta) | `ActivityPresentationComponents` | ✓ | n/a | ✓ `nonempty` drops blank rows; `activity.untitled` | n/a | n/a | n/a | ✓ (`:55` 44 pt art) | ✓ | ✓ | — |
| 872 | 关联玩法 Activity associated plays | `ActivityAssociatedPlaysSection` | ✓ | via host | ✓ `:9` no plays = no section; unknown players / duration lines | n/a | n/a | n/a | ✓ | ✓ | ✓ | — |
| 873 | 参与者 Activity people section | `ActivityPeopleSection` | ✓ | via host | ✓ `:43` no participants = no strip | n/a | n/a | n/a | ✓ (`:132` scaled mark side) | ✓ | ✓ | — |
| 874 | 加入日历 Activity add to calendar | `ActivityAddToCalendar` | ✓ | n/a | ✓ no title / date = no button (`:16–19`) | ✓ system `EKEventEditViewController` handles calendar access | n/a | n/a | ✓ `.bordered` | ✓ | ✓ | — |
| 875 | 分支历史 Play branch history | `PlayBranchHistoryView` | ✓ | via host | ✓ `:19` `branchHistory.empty` (history grows as the player plays; no action needed) | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 876 | 自由探索套票回执 Free-explore bundle receipt | `MPGap/Member/FreeExploreBundleGapSections` (`FreeExploreBundleReceiptView`) | n/a | n/a | n/a | n/a | n/a | n/a | n/a | n/a | (`:44` `"有效期至 %@"` key not in the catalog) | — not mounted; if mounted, the key needs en |
| 877 | 自由探索结局信 Free exploration ending letter | `MPGap/PlayRoam/FreeExplorationEndingLetter` | ✓ | via `FreeExplorationViews` | ✓ `:10` shown only with content | via host | via root | via host | ✓ | ✓ | ✓ `playFree.ending.*` | — |
| 878 | 完成推荐卡 Journey finish offer card | `MPGap/PlayRoam/PlayRoamRound4Views` (`JourneyFinishOfferCardView`) | ✓ | n/a | n/a | n/a | n/a | n/a | ✓ (`:31` 28 pt icon) | ✓ | ✓ `finishOffer.*` | — |
| 879 | 城市条 / 卡堆 Roam city strip, object card pile | same file (`RoamCityStripTabView`, `ObjectCardPileAndGridView`) | n/a | n/a | n/a | n/a | n/a | n/a | (`:153` 96×120 tiles, `:195` 80 pt) | n/a | (`:81,86` zh-only keys `"附近活动 · %@"`, `"%lld 支队伍在线"` not in the catalog) | — not mounted; if mounted → roam: catalog keys + scaled tiles |
| 880 | 运行提示条 Play run notice banner | `MPGap/PlayRoam/PlayRunNoticeBanner` | ✓ | n/a | ✓ no notice = no banner | n/a | n/a | n/a | ✓ | ✓ `.secondary` | ✓ (`:11` `LocalizedStringKey(notice.key)` from known keys) | — |
| 881 | 跑者详情 Roam runner detail (session tools) | `MPGap/PlayRoam/RoamRunnerDetailView` | ✓ | n/a (projection) | ✓ `:55` no since-label, `:66` no stats = no row, `:82` no photos = no strip | n/a | via root | via host | ✓ (`:50` avatar `min(scaled, 96)`; `:90` 88 pt photo thumbs) | ✓ | ✓ | — |
| 882 | 官方活动排行 Official event leaderboard section | `MPGap/PlayerContent/TopicAndOfficialGapSections` (`OfficialEventLeaderboardSection`) | ✓ | via `OfficialReadScreen` (F6) | ✓ `:33` no rows and no chip = no section | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 883 | 主题定价 Topic pricing gap section | same file (`TopicPricingGapSection`) | ✓ | via publisher host | ✓ `:94` no ticket fields = no rows | via host | via root | via host | ✓ | ✓ | ✓ | — (`MerchantHostWorkbenchSection` in the same file: merchant, skipped) |
| 884 | 报名补充项 Activity registration gap sections | `MPGap/PlayerContent/RegistrationGapSections` | ✓ | via `RegistrationSheetView` | ✓ `:51` no age range = no picker | ✓ `:45` merchant-closed banner | via root | via sheet | ✓ | ✓ | ✓ `"%lld 岁"` en "Age %lld" | — |
| 885 | 任务证据审核 Player task evidence review | `PlayerTaskEvidenceReview` | ✓ | via play host | n/a | ✓ `:156` `PlayExperienceIssueView` (F19 登录 for 401) | via root | ✓ F19 | ✓ (`:145` photo `maxHeight: 200`, image only) | ✓ | ✓ tabled `localized(_:)` | — |
| 886 | 答案审核 Play answer review | `PlayAnswerReview` | ✓ | via host | n/a | via `PlayIssueView` (F24) | via root | ✓ F24 | ✓ (`:152` zero-size anchor) | ✓ | ✓ | — |
| 887 | 区域弹窗 Play area popups (end roam, abandon, seat / host cancel, non-refundable, waitlist, nearby range, team review) | `PlayAreaPopupSurfaces` | ✓ | n/a | n/a | via callers | n/a | n/a | ✓ | ✓ | ⚠ `:6` `PlayAreaPopupCopy.text(zh, en)` inline for every title / body / button (bilingual, outside the catalog) | **→ activity** (copy-only, roam for the end-roam modal): catalog keys when next touched |
| 888 | 完成路线卡 Play finish route card | `PlayFinishRouteCardView` | ✓ | n/a | ✓ | n/a | n/a | n/a | ✓ | ✓ | ✓ | — |
| 889 | AI 评分 Play AI score section | `PlayAIScoreSection` | ✓ | via host | ✓ `:49` no comment = no line; `playx.aiScore.note` fallback | via host | via root | via host | ✓ | ✓ | ✓ | — |
| 890 | 路线镜头 Play route map camera controls / 相册 Play kit album | `PlayRouteMapCameraControls`, `PlayKitAlbumView` | ✓ | n/a | ✓ `:39` no coordinate / `:40` use journey lines; album `:52` empty placeholder art | n/a | n/a | n/a | ✓ (`:44,63` `minHeight: 44`; album `:80` 380 pt carousel holds images only, a11y label per photo) | ✓ | ✓ | — |
| — | 个人订单记录 Profile order record section | `ProfileOrderRecordSection` | ✓ | via host | n/a | n/a | via root | via host | ✓ | ✓ | ✓ | — |

Batch 27: no new shared cause (every error / signed-out path here already runs through F19 / F24 / F14 / F6). New hand-offs:
#867 → publish (activity edit opens on a manual Load button, raw request UUIDs shown), #866 → journey (copy), #887 → activity (copy).
Not mounted: #861, #876, #879 (no caller in App).

## Re-check of earlier hand-offs (this run, by file)

Closed by the area lanes since batch 1–2 (page loader now `CYSkeleton` / a page skeleton, remaining `ProgressView`s are
load-more or busy): #1 Home (`HomeFeedPageSkeleton`), #3, #5, #10, #11, #12, #13 + #49, #14, #16, #17 (`RoamStampViews`),
#18, #19, #20, #21, #22 feed (`SquareBrowserView`), #23, #24 privacy + post governance, #25 R8 mounts, #27, #28, #29, #30, #36, #53, #54, #56.
Still open (batch 4 re-check against the `page spinner` list): #22 route card (`SquareCloudFeedViews.swift:56`), #24 about (= #98), #41, #42, #44, #48, #51 (sign-in
action), #52 goals (`:676`), #55 story, #57, #58, #59, #62, #63, #65, #71–#74, #76, #87, #88, #89, #91, #92, #95, #101.
Closed since batch 3: #64 (journey list; bundle remainder is #127), #84 loading (`:160`; `:120` review state remains), #93 recap, #96, #99 first read, #100.

Batch 16 re-check of batches 11–15 (by file, on `combined-r7` @ this merge): **closed** #333 #334 #335 #336 #342
#352 #353 #354 #355 #356 #357 #358 #360 #363 #365 #373 #374 #376 #378 #385 #386 #388 #392 #393 #398 #400 #405 #407
#413 #415 #417 #420 #423 #425 #430 #431 #432 #436 #444 #452 #458 #460 #466 #467 #468 #469 #470 #477 #478 (49 rows,
loaders now `CYSkeleton`, F11/F21 states in place). **Still open:** #437, #503 → publish; #476, #507 → activity.
Copy-only rows (#402 #406 #410 #419 #422 #438 #453 #454 #455 #456) were not re-checked (catalog moves, i18n lane).

## For the area lanes — recipe

Page loader → skeleton (one line, same words, same identifier):
`ProgressView { Text("k") }.frame(maxWidth: .infinity)` → `CYSkeleton(variant: <row|card|feedCard|ticket|detail|merchantMetric|routeTimeline|conversation>, label: "k")`
(tabled words: `labelText: Text("k", tableName: "T")`; chat / thread pages use `.conversation`, F12).
"Changed, go back and reopen" (H1) → `RouteUnavailableState(identifier: "<id>", title: Text("<key>.changed"))`.
"Unavailable" dead end → F11 (one line, same words): `ContentUnavailableView("k.unavailable", systemImage: …)` →
`RouteUnavailableState(identifier: "<id>", title: Text("k.unavailable"))` (adds 返回 / Back when pushed or presented).
Keep `ProgressView` only for in-place refresh, load-more rows and busy buttons (P10 `CYBusyLabel`). Inline `copy(zh, en)` /
`locale.pick` strings should move into the string catalog when the screen is next touched.

## Not done / next run

- Batch 27 done (#861–#890) plus the re-check of batch 26: #750 #716 #689 closed by the area lanes. No new shared cause. New:
  #867 → publish (activity edit: manual first read, raw UUIDs), #866 → journey (copy), #887 → activity (copy). Not mounted: #861 #876 #879.
  Still open: #850 #851 → club; #692 → activity; #551 → roam.
- Batch 28: re-check of batch 27 hand-offs, then the next ~30 uncovered player parts (~185 left by basename, all 0 state markers):
  `Template*` / `Project*` editor parts (`TemplateChoiceMemoryFields`, `ProjectEditTicketSummary`, `ProjectEndingConditionPicker`,
  `TemplateImageCropView`, `ProjectStoryVariablePicker` …), `Coop*` parts, `CollectionAlbumViews`, `MessagingComponents`,
  `NativeNotificationPermissionEntry`. Audit pages (`Unified*`, `Wave*`, `Master*`, `Ultimate*`, `*SectionView` diagnostics, ~95 files)
  still to be confirmed Release-gated in one row.
- Batch 26 done (#828–#860) plus the re-check of batch 25: #826 #827 #800 #780 closed by the area lanes. No new shared cause.
  #840 `ClubGapBoardView` is not mounted in App (tests only). New: #850 → club (copy), #851 → club (low). Still open: #750 #716 #689
  → club; #692 → activity; #551 → roam.
- Batch 27: re-check of batch 26 hand-offs, then the next ~30 uncovered player parts (~490 left by basename): remaining `Club*`
  (`ClubTopicMerchantContent` — check merchant gating, `ClubCreateKit` callers), `HomeCityLocationConsentCard`, `PrivateHomeMapPicker`,
  `RoamMapHomePanel`, then `Template*` / `Project*` editor parts. Audit pages (`Unified*`, `Wave*`, `*SectionView` diagnostics)
  still to be confirmed Release-gated in one row.
- Batch 25 done (#796–#827) plus the re-check of batch 24: #758 #759 #760 #656 #638 #729 closed by the area lanes. F31 applied
  (`NativeChannelManagementUnavailableView` 返回). New: #826 → journey (copy), #827 → activity (low, F11), #800 → roam (low).
  Still open: #780 → publish; #750 #716 #689 → club; #692 → activity; #551 → roam.
- Batch 26: re-check of batch 25 hand-offs, then the next ~30 uncovered player parts. ~290 left (`/tmp` scan: view files with `body`
  whose basename is not in this receipt, minus fixtures and audit pages). Next: `Club*` parts (`ClubTopicSettingsReturn`,
  `ClubRosterBucketContent`, `ClubOpsSettlementViews`, `ClubOpsJoinRequestSections`, `ClubOperationsReviewView`, `ClubNextActivityCard`,
  `ClubMemberWelcomeSheet`, `ClubMemberReportView`, `ClubKit/*`, `ClubJoinCelebration`, `ClubDetailTabBar`, `ClubActivityListContent` …),
  then `HomeCityLocationConsentCard`, `Template*` / `Project*` editor parts. Audit pages (`Unified*`, `Wave*`, `*SectionView`
  diagnostics, ~93 files) still to be confirmed Release-gated in one row.
- Batch 24 done (#758–#795) plus the re-check of batch 23: #730 closed by mine. No new shared fix. The F24-cause grep is done:
  the last three copies are private per-screen views, handed off as #758 → mine (creator center 登录), #759 #760 → publish
  (owner drafts / workshop library 登录). New: #780 → publish (raw `PAID_INSTALL_AUTHORITY_UNAVAILABLE` in a player notice, P1);
  copy-only #761 → journey, #762 → publish, #766 #775 → activity, #780 → mine, #787 → home. Still open: #750 #716 #689 #638 → club;
  #729 #692 #661 #715 #719 #754 → activity; #688 → mine; #656 → publish; #551 #753 → roam.
- Batch 25: re-check of batch 24 hand-offs, then the next 30 uncovered view files. About 420 are left, almost all with 0 state
  markers: player parts first (`TicketPassSheet` parts, `Roam*`, `Club*`, `Home*`), skipping the `Unified*` / `Wave*` /
  `*ReadinessSectionView` audit pages (check they're Release-gated, then mark them in one row).
- Batch 23 done (#726–#757) plus the re-check of batch 22: #699 #701 #705 #723 closed by the area lanes. F29 (`SquareIssueView`)
  and F30 (`AccountCollectionIssueView`) applied. New hand-offs: #730 → mine (F21), #750 → club (mention loader + F11), #729 → activity
  (low), #753 → roam / #754 → activity (copy). Still open: #716 #689 #638 → club; #692 #661 #715 #719 → activity; #688 → mine;
  #656 → publish; #551 → roam.
- Batch 24: re-check of batch 23 hand-offs, then the next 30 uncovered view files (~455 left; rank by state markers):
  `ProjectEditD20Sheet`, `ProjectEditRichStoryForms`, `EditorKitFields`, `QuestifyDensityMap`, `FogOverlayLayer`,
  `TemplateAuthoringDetailForms`, `ProjectInitialStateEditor`, `NativeZeroHPAuthorView`, `CityMapLayer`, `PlayDirectorIncidentForm`,
  `CYCountdown`, `CYLiveCounter`, `IMStaticLocationCardView`, `HomeTodayMeetingPointMap`, `RoamMonthlyRecapDetailView`,
  `RoamHomeLocationNotice`, `PublishingAIQuotaSection`, `ProfileSelfEditAccess` … Remaining shared issue views to read for
  the F24 cause: `OwnerDraftBrowserView`, `WorkshopOwnedLibraryView`, `CreatorContentViews`, `ParticipationParityViews`.
- Batch 22 done (#696–#725) plus the re-check of batch 21: #667 #694 #687 #616/#635 #622 #655 #647 #507 closed by the area lanes.
  No new shared cause. New hand-offs: #701 → publish (theme audio signed-out, F21), #716 → club (channel attachment F11),
  #699 #723 → roam (low), #705 → mine / #715 #719 → activity (copy). Still open: #689 #638 → club; #692 #661 → activity;
  #688 → mine; #656 → publish; #551 → roam.
- Batch 23: re-check of batch 22 hand-offs, then the next 30 uncovered view files (~470 left, all 0 state markers = parts):
  `ProjectEditD20Sheet`, `ProjectEditRichStoryForms`, `EditorKitFields`, `NPCAISceneGuardSectionView`, `QuestifyDensityMap`,
  `FogOverlayLayer`, `EditorKitLists`, `TemplateAuthoringDetailForms`, `ProjectInitialStateEditor`, `NativeZeroHPAuthorView`,
  `CityMapLayer`, `PlayDirectorIncidentForm`, `ProjectEditRuntimeCustomValues` … (skip unmounted `*SectionView` audit/diagnostic files after a caller grep).
- Batch 21 done (#666–#695) plus the re-check of batch 20: #619, #623, #624 closed by the area lanes. No new shared cause. New
  hand-offs: #667 → mine (location share unavailable, F11), #694 → journey (entry code disabled, F11), #689 → club (low, cert sign-in
  footer), #692 → activity (low), #687 → activity / #688 → mine (copy). Still open: #616/#635 #622 #655 #656 → publish; #647 #661 #507 →
  activity; #638 → club; #551 → roam.
- Batch 22: re-check of batch 21 hand-offs, then the next 30 uncovered view files (~503 left, nearly all 0–1 state markers = parts):
  `NativeChannelNotificationHostEntry`, `NativeAuthorPresentation`, `NativeWebhookOneTimeCredentialView`,
  `CityArrivalEvidenceRuntimeHostView` …
- Batch 20 done (#636–#665) plus the re-check of batches 16–19: 14 hand-offs closed by the area lanes, #507 partial. No new
  shared cause. New hand-offs: #647 → activity (bundle order empty dead end), #655 → publish (sensor draft F11), #638 → club (low),
  #656 → publish (low), #661 → activity (copy). Still open: #616/#635 #622 #623 #624 → publish; #619 → mine; #507 → activity (low);
  #551 → roam (low).
- Batch 21: next 30 of the uncovered list (all with ≤1 state marker now: `RunAuthorityHostSectionView`, `RoamMonthlyRecapDetailView`,
  `RoamHomeLocationNotice`, `PublishingAIQuotaSection`, `ProjectStoryImageAuthorView`, `ProjectEditOverviewKit`,
  `ProfileSettingsProfileRoute`, `ProfileSettingsFavoritesRoute`, `ProfileSelfEditAccess`, `ProfileContactQREditor`,
  `PlaySharedPlanLifecycleEntry`, `PlayPlayerLeaderboardView` …); ~506 files left, mostly parts.
- Batch 19 done (#606–#635). No new shared cause: the shared `*IssueView` / `*Issue` grep for `.unauthorized` → text with only a
  retry found no new shared view (F24–F28 cover play, roam, topic, search/map, social; `AccountCollectionIssueView` already signs in).
  New hand-offs: #616/#635 → publish (workshop creator consent first-read loader + signed-out), #622 #623 #624 → publish (three
  signed-out text-only dead ends in the project editor, F21 one-liners), #619 → mine (support tickets signed-out + empty action).
  Still open from earlier: #584 #437 #503 #538 #540 → publish; #564 #550 → club; #588 #567 #476 #507 #536 → activity; #556 → mine;
  #521 → journey; #551 → roam; #566 → home.
- Batch 20: re-check of open hand-offs from batches 16–19 against `combined-r7`, then the next uncovered view files (~555 left,
  most with 0 state markers = parts / models): `ProfileFavoriteDetailDestination`, `PlayTaskOutcomeSection`, `PlayKitCameraPresentation`,
  `PlayGameStageViews`, `NR2StoryRouteSections`, `ChoiceKits`, `ChanceKits`, `NativeComponentAuthorCheckFields`, `NativeChannelMentionEntry`,
  `NativeChannelInlineMediaViews`, `MapPublicLayerCallerView`, `ProjectEditCastMemberEditor`, `AccountPublishR11Mounts`, `AccountPublishR10Mounts`,
  `GrowthAndLeaderboardParitySectionView`, `EditorKitResults` …
- Batch 18 done (#574–#605). F26 (`TopicIssueView`), F27 (`SearchMapIssue`) and F28 (`SocialIssueView`) applied: the
  signed-out state in the topic, search/map and social kits now has 登录 instead of only 重试. New hand-offs: #584 → publish
  (workshop creator pending loader), #588 → activity (team report signed-out retry). Still open from earlier: #564 #550 →
  club; #567 #476 #507 #536 → activity; #556 → mine; #437 #503 #538 #540 → publish; #521 → journey; #551 → roam; #566 → home.
- Batch 19: next ~30 of the uncovered view files (lowest state-marker counts now: `NativeFreeExploreArrivalSheet`,
  `NativeNavigationCompletionViews`, `NativeHomeReturnRunSection`, `MyProjectTabViews`, `PlayLeadBar`, `IMVideoViews`,
  `CooperationDirectoryViews`, `ContentLandingScreen`, `ApprovedTopicReviewObservationSection`, `WeChatAppAuthSection`,
  `TopicSessionSelectionView`, `TemplateSensorRehearsalView`, `TemplateAdoptionViews`, `RoamNearbyEventsDetailHost` …).
  Also grep for other shared `*IssueView` / `*Issue` views that map `.unauthorized` to text with only a retry (F24–F28 cause).
- Batch 17 done (#544–#573). F24 (`PlayIssueView` signed-out 登录) and F25 (`RoamStatusView` root 登录 fallback) applied.
  New hand-offs: #564 → club (group-code empty action), #550 → club (copy), #567 → activity (F21 one-liner), #556 → mine
  (F11 one-liner), #551 → roam (low), #566 → home (low). Still open from earlier: #437 #503 #538 #540 → publish;
  #476 #507 #536 → activity; #521 → journey.
- Batch 18: next ~30 of the uncovered view files (basename not in this receipt; ~640 with a `body`), in order of state
  markers: `WP07CommerceViews` (check merchant gating first), `OwnMediaStatusButton`, `ParticipantOriginalCreateRetrySection`,
  `NativeChannelTextComposer`, `OrdinaryIMSendReceiptRecoveryView`, `WorldAndCityLifecycleSectionView`, `SearchMapComponents`,
  `ProjectEditLaunchView`, `NativeGameSensorKit`, `MPParityKit`, `IMFileViews`, `ContextualReviewComposer`,
  `ClubProfileMediaEditor`, `UsageConsentGateView`, `TopicComponents` …
- Batch 16 done (#514–#543): 49 of 53 open state hand-offs from batches 11–15 closed by the area lanes; F23 applied (last bare
  `mp.route.unavailable` → `RouteUnavailableState`). New hand-offs: #536 → activity; #538 #540 → publish; #521 → journey (low).
  Still open from earlier: #437 #503 → publish; #476 #507 → activity.
- Batch 15 done (#476–#513). F22 applied (gate: labelled loader as the first `List {` row). Open hand-offs this batch:
  #476 #507 → activity; #477 → mine; #478 #503 → publish. Uncovered `.task` list is now exhausted for screens (the rest
  are fixtures / models / modifiers).
- Batch 14 done (#433–#475). F21 applied (`CYSignInRequiredState`). Open hand-offs this batch: #436 #437 #453 #454
  #455 #456 #466 #467 #468 → publish; #444 → activity; #438 → journey; #452 → home; #458 #469 → nav; #460 → mine;
  #470 → club. F21 sites to swap (one line each): #398 → club, #413 → activity, #417 #437 → publish, #420 → mine.
- Batch 13 done (#396–#432). F20 applied (gate: `HStack { ProgressView(); Text("…loading") }` first-load row). Open
  hand-offs this batch: #398 #405 #415 #423 #430 → club; #407 #413 #422 #425 #432 → activity; #402 #406 #410 #417 #419
  → publish; #400 #427 → journey; #420 → mine; #431 → states.
- Batch 12 hand-offs still open: #363 #365 #373 #374 #376 #378 → journey (#364 closed: play circle now `CYSkeleton`);
  #385 #386 #388 #392 #393 → roam.
- Batch 11 hand-offs still open: #333 #334 #335 #336 #342 → roam, #352–#357 #360 → club, #358 → nav,
  `ShopNPCSessionHost:51` → journey, `NativeConditionAuthorProjectCatalogHost:130` → publish.
- Batch 16: re-check of open hand-offs from batches 11–15 against `combined-r7` (close rows the area lanes fixed), then
  views with no `.task` that read through a parent (`*Section`, `*Card` under club / journey) not yet in the matrix.
- Shared candidate (unchanged): inline `copy(zh, en)` / `locale.pick` strings are bilingual but outside the catalog;
  i18n lane.
