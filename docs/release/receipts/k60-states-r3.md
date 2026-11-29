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

## Shared fixes this run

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

## For the area lanes — recipe

Page loader → skeleton (one line, same words, same identifier):
`ProgressView { Text("k") }.frame(maxWidth: .infinity)` → `CYSkeleton(variant: <row|card|feedCard|ticket|detail|merchantMetric|routeTimeline>, label: "k")`.
Keep `ProgressView` only for in-place refresh, load-more rows and busy buttons (P10 `CYBusyLabel`). Inline `copy(zh, en)` /
`locale.pick` strings should move into the string catalog when the screen is next touched.

## Not done / next run

- ~~`OfficialEventComponents.swift:151`~~ fixed this run (F6).
- `MessagingReadScreen` (`MessagingComponents.swift:277`) has a single caller (messages home), so it stays a screen
  row (#21 → nav), not a shared fix.
- `CYLoadingState` is still used as a *page* loader in a few screens (#55 story, #63, #65); those are screen rows. If
  the count grows, next run can add a `check_design_consistency` kind for `CYLoadingState` at a page's top level.
- Batch 3: publish wizard (`pages/publish/{fabu,simple,activity,template-intro,temp}`), invoice pages, points history,
  orderinfo, coupons wallet / redeem, roam tools (anniversary, exploration export), subscribe-message tap screens,
  notifications inbox, Settings subpages (marketing, profile edit, address).
