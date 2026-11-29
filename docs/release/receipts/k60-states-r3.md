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

## For the area lanes — recipe

Page loader → skeleton (one line, same words, same identifier):
`ProgressView { Text("k") }.frame(maxWidth: .infinity)` → `CYSkeleton(variant: <row|card|feedCard|ticket|detail|merchantMetric|routeTimeline>, label: "k")`.
Keep `ProgressView` only for in-place refresh, load-more rows and busy buttons (P10 `CYBusyLabel`). Inline `copy(zh, en)` /
`locale.pick` strings should move into the string catalog when the screen is next touched.

## Not done / next run

- `OfficialEventComponents.swift:151` (official events read host) overlays a spinner for both first load and refresh;
  needs splitting before it can take the skeleton → **activity** (or next k60-states run if still open).
- Batch 2: deep links (`mp-nav` route table), club subpages, journey/play screens, roam tools, publish wizard, inbox/notices.
