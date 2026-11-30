# ds-consistency · round 3 receipt (2026-11-27)

Branch `design/r3-consistency` from `origin/ui/combined-r7`. Scope: OWNER RULE 2 — it is an app, so native
navigation and **one** design system on every player surface. Merchant and the story-flow theme are out of scope;
nothing deployed. No Swift compiler in this environment: edits are type-simple and mirror existing patterns.

## New gate: `tools/check_design_consistency.py`

`python3 -B tools/check_design_consistency.py` (stdlib only). Scans player-facing `App/**/*.swift` — skips paths with
`Merchant`, `Fixture`, `DesignFixtures/`, `Diagnostics`, `#Preview { … }` blocks and comments — and counts per file:

| Kind | What it catches | Use instead |
|---|---|---|
| raw font | `.system(size:` (unless the size is an `@ScaledMetric`), `.font(.custom(`, `Font.custom(`, `UIFont.systemFont(ofSize:`, `UIFont(name:` | Dynamic Type text styles / `.cyText(_:)` |
| tracking | `.tracking(` / `.kerning(` | system letter spacing |
| root title | a tab-root file without `.cyRootHeader(` / `.navigationBarTitleDisplayMode(.large)` | `cyRootHeader(_:)` |
| pushed large | `.navigationBarTitleDisplayMode(.large)` outside the tab roots / design system | inline title (`cyPageTitle`) |
| title mode | a file that sets navigation titles but never a display mode — a pushed page then inherits the tab root's large title | `.navigationBarTitleDisplayMode(.inline)` / `cyPageTitle` |
| hidden nav | `.navigationBarHidden(true)`, `.toolbar(.hidden, for: .navigationBar)`, `.toolbarBackground(.hidden, for: .navigationBar)`, `.navigationBarBackButtonHidden(true)` | system bar + system back |
| custom back | `CYNavBar(` / `CYBareBackButton(` / `CYHeroBackButton(` outside `App/DesignSystem` | system back; `cyGuardedBack(when:onBack:)` for unsaved changes |
| button style | a page-level `struct …: ButtonStyle` outside `App/DesignSystem`, or `.buttonStyle(.questifyPrimary)` | `.borderedProminent` / `.bordered` / `.borderless` or the CY styles |
| popup scrim | `Color.black.opacity(0.2…0.8).ignoresSafeArea(` outside `App/DesignSystem` (MP popup copied as a dimmed overlay) | `.sheet` + `.presentationDetents` |
| raw colour | `Color(red:` / `UIColor(red:` / `Color(hex:` / `"#RRGGBB"` / `0xRRGGBB` outside `App/DesignSystem`, `App/Theme` | semantic system colours / CY palette |
| list style (continue) | `.listStyle(…)` other than `.insetGrouped` — 190 sibling list pages use `.insetGrouped`, so `.plain` / `.grouped` / `.inset` / `.sidebar` is a mix | `.listStyle(.insetGrouped)` |
| custom sheet (continue) | hand-made MP popup / half-screen outside `App/DesignSystem`: `.accessibilityAddTraits(.isModal)`, a `CYColor.bgOverlay` / `Color.black.opacity` scrim with `.ignoresSafeArea().onTapGesture`, a drawn grabber `Capsule()…frame(width: 3x–4x, height: 4–6)` | `.sheet` + `.presentationDetents` + `.presentationDragIndicator` |
| custom tabs (continue) | hand-made tab / segment row: `ForEach` over tabs / segments whose items are `Button`s compared with the selection; `CYNightTabBar(` / `CYDomainTabBar(` outside `QuestifyApp.swift` | `Picker` + `.cyAdaptiveSegmented()`, `CYTabs`, system `TabView` |

The checker now also fails on a **stale allowed entry** (an allowed kind with no hit left in its file), so the allowed
list can only shrink as chrome is fixed; `--update` drops stale entries.

Tab roots checked (`TAB_ROOTS`): `HomeFeedView` (首页), `DiscoveryTemplateBrowserView` (发布), `ClubHomeView` (俱乐部),
`AccountView` (我的, signed in), `WelcomeView` (我的, signed out). 漫游 is the full-screen map home (allowed chrome).

Baseline `tools/design_consistency_baseline.json`:
- `allowed` = intentional chrome with a reason per file+kind (game HUDs, full-screen maps, procedural art, exported share
  images, data colours). These never fail.
- `baseline` = remaining debt counts; a count above it fails, so a new violation fails. `--update` ratchets down only.

Start of round (combined-r7 984b1a529): **raw font 42, tracking 13, root title 1 (+ Home transparent bar), pushed
large 2, hidden nav 9, raw colour 14.** Now: **0 baselined debt**, 59 allowed hits (all with reasons). Wired into
`tools/check_scaffold.py` next to the design lint. Self-test: injecting `Text("a").font(.system(size: 12)).tracking(1)`
into `AccountView.swift` fails with both kinds at that line.

## Fixes (file → change)

| MP page | Native view | MP sections | Change (owner rule 2) |
|---|---|---|---|
| `pages/index/index` | `App/HomeFeedView.swift` (`HomeFeedHeroChrome`, `HomeFeedHeroEdge`) | unchanged, MP order kept (banner → greeting/city → location card → 编辑精选 → 附近活动 → 即将上线 → feed tabs) | Restored the standard large top-left title 首页: removed the transparent inline bar, the banner bleeding under the status bar/nav bar and the MP-style logo in the bar (brief: "lanes that moved a banner under a transparent nav bar must restore the standard large title"). The banner is the first row under the title. |
| `pages/member/index/index` (signed out: `cy-empty` 登录后查看我的主页 + 登录) | `App/WelcomeView.swift` | unchanged | The signed-out 我的 tab root was inline with no title; now `cyRootHeader(.mine)` like the signed-in root. The welcome flow (`onBrowse != nil`) keeps its inline bar. |
| `subpackageA/pages/myproject/index` (我的项目, pushed) | `App/PublishingManagementViews.swift:107` | unchanged | Pushed page forced `.large` → inline title. |
| — (design kit) | `App/DesignSystem/CYScreenStyle.swift` `cyHeroPushedChrome` | — | Hand-made back chevron + hidden system back → standard `cyPushedChrome` (system back). No call site used it. |
| — (design kit) | `CYCelebrationViews`, `CYChapterFlip`, `CYExploreKit` (`cyEyebrow`), `CYOnboarding`, `CYMedalStack`, `CYShareCard`, `CYTicketPass`, `PlayThemePresentation`, `RoamNearbyParityExtras` | — | Removed all custom `.tracking` / `.kerning` (10 sites). |
| IM / channel / template pushed pages | `IMVoiceViews` (2), `TemplateAuthoringLaunchView`, `NativeWebhookInboundLogView`, `NativeWebhookDeliveryLogView`, `NativeChannelMessageContextView`, `TemplateRootRehearsalView` (2), `NativeChannelProgressPrivacyView` (2), `NativeZeroHPAuthorView`, `NativeChannelMessagePinsView`, `NativeChannelCheckinView` (2), `NativeChannelMessageRevisionView`, `NativeChannelMessageAttachmentView`, `NativeChannelMessageSearchView`, `NativeChannelNotificationConversationView`, `NativeChannelManagementViews` (4), `NativeChannelOnboardingView` (2), `CityOrientationFinishSummaryView`, `ProjectEditLaunchView`, `NativeChannelChainView`, `NativeChannelProgressOwnHistoryView`, `TemplateSampleBrowserView`, `TemplateAdvancedGameConfigurationView`, `FreeExplorationVisitConfigView` | unchanged | 31 pushed titles had no display mode, so they inherited the tab root's large title; now `.inline` like every pushed page. |
| play / roam / NPC / registration actions | 20 files: `NativeFriendTeamInviteEntry`, `NativeFriendChannelInviteEntry`, `PlayDeviceTaskViews`, `PlayKitQuestionForms`, `PlayKitScreen` (2), `ShopNPCView` (2), `WithdrawalApplyParitySection`, `RoamPassportPrivateToolsViews`, `RoamSubpageParityViews` (3), `PlayExperienceView` (2), `MapPublicLayerSectionView`, `RoamStampViews`, `TemplateAuthoringPublishResultPresentation`, `PlayComponents`, `PlayOpeningCompletionSection`, … | unchanged | Parallel primary style `.questifyPrimary` (28 player sites) → system `.borderedProminent`. `NPCQuickPillStyle` → `.bordered` + `.buttonBorderShape(.capsule)`; `RegistrationRoundCloseStyle` → `.bordered` + `.buttonBorderShape(.circle)`; both page styles deleted. Merchant call site (`PublicMerchantReviewEditor`) left as is (out of scope). |
| MP settle `st-pop` (journey 谢谢 popup) | `App/JourneyReportViews.swift` `thanksCard` | unchanged (star · 谢谢 · 去分享; mask does not close it) | Hand-made dimmed overlay + floating card → native `.sheet` with `.medium` detent and `.interactiveDismissDisabled()`. |
| 漫游 history / run cards | `App/RoamSubpageParityViews.swift:23, 115` | unchanged | Rounded heavy *italic* stat numerals → `.title3.bold()` / `.headline` with monospaced digits, matching `CYRecordStatGrid`. |
| — (legacy type tokens) | `PlayComponents`, `PlaySharedPlanLifecycleView`, `PlayTaskOutcomeSection`, `CityAcquisitionPresentationStyle` (2) | — | `.font(Theme.Font.body)` → shared `.cyText(.body)` (one type system). |
| — (design kit) | `CYChromeBars` (back glyphs → `.body`/`.title3`), `CYBusinessComponents` (fallback cover `.largeTitle`, step node glyphs `.caption`, stepper `.footnote`), `CYSheetModal` (close `.footnote`), `CYGoHold` (`.title3`), `CYCelebrationViews` (name `.system(.largeTitle, design:weight:)`, empty glyph `.largeTitle`), `CYPassVerified` (`.title`) | — | Fixed-point glyph/text sizes → Dynamic Type text styles (11 sites). |

## Continue run (2026-11-27, after merging combined-r7 007558f9f)

Ratchet: allowed hits that were not game / map chrome were fixed, stale allowed entries removed
(`SquareBrowserView` pushed large, `RoamFinishReportView` hidden nav — no hit left on the merged tree).

| MP page | Native view | MP sections | Change (owner rule 2) |
|---|---|---|---|
| 城市 notice card (首页 / 漫游 territory notice) | `App/CityKit/CityTerritoryNoticeCard.swift:42` | unchanged | Page-level `CityNoticePressStyle` deleted; the card uses the shared `QuestifyCardButtonStyle` like every other tappable card (one press feedback). |
| — (DEBUG design fixtures) | `App/ClubComponents.swift` → `App/DesignFixtures/E3Fixtures.swift` | — | `E3PressStyle` moved into the DEBUG-only fixtures file that is its only user; shipped code has no page-level button style left. |
| `pages/playkit/components/playkit-accusation` `ac-cf` confirm / `ac-cl` clue popups | `App/PlayKitQuestoViews.swift` `PlayKitCenteredPanel`, `confirmPanel`, `cluePanel` | unchanged: confirm (initial · 你确定是 X 吗 · identity · final note · unavailable note · 确认 / 再想想), clue (label · image · name · text · 收起) | Dimmed `bgOverlay` scrim + floating card (`.isModal`) → native `.sheet` with `.medium` / `.large` detents and the system grabber; swipe down does what 再想想 / 收起 does (closes, no write; the MP mask itself is inert, the explicit buttons stay). |
| 收集册 `album-head` (勋章 / 邮票 / 藏品) | `App/CollectionAlbumViews.swift` `CollectionAlbumHead` | unchanged: same three segments in MP order, segments without a destination still hidden | Hand-drawn capsule chip row with a matched-geometry pill → system segmented `Picker` (`.cyAdaptiveSegmented()`: menu at accessibility sizes), selection haptic, ids kept. |
| — | `App/MPParityKit.swift` `MPChipTabs` | — | Unused hand-made chip tab bar deleted (0 call sites), so no page can pick it up again. |

New allowed (with reasons): 漫游 City board place sheet / nearby drawer (Maps-style persistent sheets over the live
map), 首页 shelf feed `.grouped` (edge-to-edge App Store-style rails), channel chat transcript `.plain`, 漫游 browser
map-mode results panel `.plain`, two unreferenced internal command hubs, merchant root mode switch (merchant out of
scope).

## Continue run 2 (2026-11-27, after merging combined-r7)

Receipt had no Not done rows. TASKS:

### Build-break guards in `tools/check_design_consistency.py`
App/ + Core/ compile into one Swift module, so these two kinds scan **every** `App/**` and `Core/**` Swift file
(merchant and fixtures included) and fail like any other new violation (baseline 0, nothing baselined):

| Kind | What it catches | Today's incident it would have stopped |
|---|---|---|
| duplicate type | the same top-level `struct` / `class` / `enum` / `protocol` / `actor` / `typealias` name in two places. `private` / `fileprivate` top-level types only clash inside their own file; declarations in different branches of one `#if … #else` are not a clash (an `#if DEBUG` copy next to an unconditional one is). | f17bc6663: a second `PlayRouteNotice` (Core/PlayExperienceContracts.swift vs Core/PlayCommandRefusal.swift) |
| undeclared state | in a SwiftUI `View` struct (its body + every `extension Name` in the module): a `$name` binding or an assignment `name = …` / `self.name = …` / `name += …` whose name is never declared (`var` / `let` incl. `let a = x, b = y` lists, `inout` params, enum cases, `{ $row in` bindings, `[x = y] in` capture lists, module globals). String literals are blanked first. | 73c6432b1: `governanceMemberCount = $0` with no `@State private var governanceMemberCount` |

Self-test: reverting f17bc6663 (rename back to `PlayRouteNotice`) fails with both files and lines; deleting the
`governanceMemberCount` declaration fails at `App/ClubGovernanceViews.swift:1596`; a `private struct HomeFeedView` in
another file and an `#if DEBUG struct Bar / #else struct Bar` pair pass. Merged tree: 0 hits for both kinds. Runtime
~12 s (fast paths for lines without quotes / slashes).

### New kind `font design` + fixes
`design: .rounded` / `.serif` or `.fontDesign(.rounded/.serif)` outside App/DesignSystem + App/Theme (a per-page
numeral face). `.monospaced` code editors (condition author, preference JSON) are fine.

| MP page | Native view | MP sections | Change (owner rule 2) |
|---|---|---|---|
| playkit games (dice / chance total, walk steps, silent timer, timed clock, compass, sensor value) | `App/NativeR2/Games/ChanceKits.swift:106, 240`, `NativeGameSortKits.swift:284, 290, 395`, `NativeGameTimedKit.swift:158`, `NativeGameSensorKit.swift:189, 224` | unchanged | Five ad-hoc variants of `.system(.largeTitle, design: .rounded).weight(.bold / .semibold)` → the one stat numeral token `.cyText(.dataXL)` (largeTitle, bold, rounded, monospaced digits). |
| motion metrics (run HUD value) | `App/NativeR2/Motion/MotionR2Metrics.swift:76` | unchanged | `.heavy` rounded largeTitle → `.cyText(.dataXL)`. |
| challenge value row | `App/NativeR2/Games/NativeGameTimedKit.swift:270` | unchanged | rounded `.title` → `.cyText(.pageTitle, weight: .semibold, monospacedDigit: true)`. |
| 城市 game panel stat tiles | `App/CityGamePanel.swift:203` | unchanged | rounded `.title3` → `.cyText(.sectionTitle, weight: .bold, monospacedDigit: true)` (matches `CYRecordStatGrid` / roam stats). |

Allowed (reasons in baseline): crossword grid letters (`PlayKitQuestoViews` puzzle face), coin sparkle glyph
(`CityTokens` procedural art).

### Not done (next run)
| Item | Why not now |
|---|---|
| `App/RoamOfficialTasksView.swift:131` 官方任务 keyword field is a `.roundedBorder` `TextField` in the first List section → should be `.searchable(text: $keyword, prompt:)` on the List (brief: custom search fields → `.searchable`). | `Tests/AppUITests/RoamOfficialTasksFlowTests.swift:37` drives it as `app.textFields["roam.tasks.search"]` and the test file is hash-pinned in `tools/current_ci_manifest.json`; change together with the test + manifest review. |
| 14 other player `.textFieldStyle(.roundedBorder)` fields inside List / Form rows (PlayKit forms, roam stamp / subpage notes, nearby team lat/lng, journey, channel composer) — native Form rows use the plain field. | Needs a per-screen look at whether each sits in a List row or on a card; not a safe text rewrite. |

## Continue run 3 (2026-11-27, after merging combined-r7 into 1a8f38d59)

Not done rows from run 2:

| MP page | Native view | MP sections | Change (owner rule 2) / status |
|---|---|---|---|
| `subpackageRoam/components/scene-roam-task-list` (官方任务: `task-search` → `task-tabs` → `task-summary` → stale/refreshing → list / `cy-empty`) | `App/RoamOfficialTasksView.swift` | all present, MP order (search first, always visible, then 进行中/即将/我的 segmented, summary, states, list) | Done. Hand-made `.roundedBorder` keyword `TextField` in the first List row → system `.searchable(text:placement: .navigationBarDrawer(displayMode: .always), prompt:)` on the List (same keyword binding, same filtering, cleared on owner change). UI test `RoamOfficialTasksFlowTests.testSourceKeywordHasRealNoResultsState` retargeted from `app.textFields["roam.tasks.search"]` to `app.searchFields.firstMatch`; its sha256 row in `tools/current_ci_manifest.json` updated (only that row; `current_ci.py check` already fails on the base for other lanes' unaudited test edits). Simulator run still needed. |
| 14 player `.textFieldStyle(.roundedBorder)` fields | `PlayKitPersonalForms` (2), `PlayKitNewGameForms`, `PlayKitDecisionProgressViews`, `PlayKitLegacyViews`, `PlayKitTimedChallengeView`, `JourneyReportViews`, `RoamSubpageParityViews`, `RoamStampViews`, `NearbyTeamViews` (DEBUG lat/lng), `CommunityTrustPlayerViews`, `ClubChannelMessagingView` composer, `AccountDeregistrationImpactSection`, `StoryRuleEditorView` (story-flow, out) | unchanged | Closed, no change: each sits on a card / VStack / ScrollView, not in a List or Form row, and `.roundedBorder` is exactly what the design-system field `CYField` draws — consistent already. |

Next scan (hand-made search fields → `.searchable` / one filter-row pattern):

| MP page | Native view | MP sections | Change |
|---|---|---|---|
| `pages/coop/invite` target filter | `App/CooperationContextualViews.swift:461` | unchanged (kind segmented → filter → loading / retry / empty + 刷新合作对象 → targets) | Bare `TextField` in a Form row → the same filter row the friend picker uses (`Label` with the `magnifyingglass` symbol, `.submitLabel(.search)`, no autocorrect/caps); `.searchable` not used because the Form is a row inside a host navigation container (same reason as `NativeFriendPickerView`). |
| 漫游 browser map-mode search | `App/RoamBrowserView.swift:350` | — | Kept: Maps-style pinned field inside the persistent results sheet; list mode already uses system `.searchable` (`RoamBrowserView.swift:720`). |
| — (design kit) | `App/DesignSystem/CYField.swift` `CYFormSearchRow` | — | New shared row for a search filter that is one row of a Form / List section (`.searchable` belongs to a whole page): `Label` with `magnifyingglass` + system `TextField`, `.submitLabel(.search)`, no autocorrect / caps, optional `onSubmit`, identifier on the field. |
| `pages/coop/invite`, friend picker (d7), activity template picker (`ActivityTemplateSelection`) | `CooperationContextualViews.swift`, `NativeFriendPickerView.swift:26`, `ActivityTemplateSelectionView.swift:111` | unchanged (fields, order, identifiers `context.coop.search` / `activityTemplate.search` kept; activity template still reads on submit) | Three hand-built Form search rows in two layouts (`Label` vs `HStack`, different keyboard options) → one `CYFormSearchRow`. |

New checker kind **custom search**: `Image(systemName: "magnifyingglass")` with a `TextField(` within 3 lines, outside
App/DesignSystem → use `.searchable` or `CYFormSearchRow`. Baseline 0; allowed: `RoamBrowserView` map-mode sheet field
(reason in the baseline). Self-test: the pre-fix `ActivityTemplateSelectionView.swift` fails at line 113.

## Continue run 4 (2026-11-27, after merging combined-r7 f043090ce)

Receipt had no Not done rows. Took the 16:37 sweep row addressed to mp-nav + ds-consistency (`d2-city`).

| MP page | Native view | MP sections | Change (owner rule 2) |
|---|---|---|---|
| 城市 board (`CityPlayerView`, reached from 漫游 → 城市 and 领地; not a tab root) | `App/CityPlayerView.swift:93` | unchanged (city title → season / membership chips → rules → arrival / onsite / neutral entries → game slot → points / empty) | The city name was drawn **on** the generated `CYCoverArt` gradient (`.background`), hard to read in both languages. Now the standard hero: `CYHeroHeader { Cloud07Cover(...) }` — 16:9 cover above, title in `.title.bold()` on the system background, same as `CityNeutralTaskRuntimeHostView`. |
| — | 16:37 "no large top-left title" on `d2-city` | — | Not a defect for this lane: `CityPlayerView` is a pushed page (inline title per owner rule 2); the fixture hosts it in its own `NavigationStack` so it looks like a root. The bar title is empty on purpose because the hero header carries the one visible title (`cyHeroScreen`). Tab roots are already enforced by the `root title` kind (0). |

New checker kind **text on art**: `.background` whose content (same or next line) is `CYCoverArt(` outside
App/DesignSystem → put the cover above the text as the hero illustration. Baseline 0, nothing allowed. Self-test: the
pre-fix `CityPlayerView.swift` fails at line 95.

## Continue run 5 (2026-11-27, after merging combined-r7)

Receipt had no Not done rows. Scan: one segmented-control pattern (85 pickers use `.cyAdaptiveSegmented()`, 8 used a
bare `.pickerStyle(.segmented)` that truncates in English / at accessibility sizes where the siblings switch to the
system menu).

| MP page | Native view | MP sections | Change (owner rule 2) |
|---|---|---|---|
| `subpackageRoam/components/scene-roam-task-list` `task-tabs` (进行中 / 即将 / 我的) | `App/RoamOfficialTasksView.swift:134` | unchanged | `.pickerStyle(.segmented)` → `.cyAdaptiveSegmented()` (identifier kept). |
| 漫游 home peek near / city strip tabs | `App/RoamHomeTabsView.swift:137` | unchanged | same (city name can be long in English). |
| 漫游 stamp album 我的 / 收到的 | `App/NativeR2/FreeExplore/NativeStampAlbumView.swift:40` | unchanged | same. |
| 漫游 领地 附近格子 / 我的领地 / 赛季排行 | `App/RoamTerritoryView.swift:174` | unchanged | same ("Leaderboard" is the long one). |
| workshop installed text 原文 / 已安装 | `App/WorkshopPaidInstalledTextView.swift:71` | unchanged | same; hash pin in `test_workshop_protected_text_lifecycle.py` updated with a one-line reason (presentation only). |
| — (DEBUG native gallery) | `App/NativeGallery/NativeGalleryScreens.swift:228, 392` | — | same. |
| 附近队伍 地图 / 列表 toolbar switch | `App/NearbyTeamMapViews.swift:33` | — | Kept (allowed, reason in baseline): a `.fixedSize()` toolbar control with two short titles; the adaptive swap is for in-content pickers. |

New checker kind **raw segmented**: `.pickerStyle(.segmented)` outside App/DesignSystem → `.cyAdaptiveSegmented()`.
Baseline 0; 1 allowed. Self-test: restoring the old `RoamOfficialTasksView.swift:134` line fails at that line.

Gates (merged tree + this batch): `generate_project` PASS, `check_scaffold` PASS (design consistency: 0 debt, 65
allowed, raw segmented 0), `check_a11y_lint` PASS (0 new), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.

## Continue run 6 (2026-11-27, after merging combined-r7 into 75f53bd9e)

Receipt had no Not done rows. Scan: legacy APIs (`NavigationView`, `ActionSheet`, `.foregroundColor`) — 0 real hits
on player screens. Scan: toolbar placement (owner rule 2 "toolbar items in the standard places"; P16 "share + save at
the top bar, one Done"). 17 leading toolbar items on player screens: Close / Cancel / back / `EditButton` / merchant
switch / the documented 消息 tab-root 全部已读 are standard; three result sheets put Share / Replay in the **leading**
slot (where every other sheet has Cancel / Close) while `SocialInviteHistoryView` and `ExternalGameImportView` share
trailing.

| MP page | Native view | MP sections | Change (owner rule 2) |
|---|---|---|---|
| city orientation finish (medal / 城市定向 完成) | `App/NativeR2/CityOrientation/CityOrientationFinishSummaryView.swift:162` | unchanged | `ShareLink` `.topBarLeading` → `.primaryAction` (trailing, next to 完成). Identifier `medalScreen.share` kept. |
| playkit game result sheet (passed) | `App/NativeR2/Games/NativeGameShell.swift:282` | unchanged | same; identifier `nativeGames.result.share` kept. |
| motion route replay result | `App/NativeR2/Motion/NativeR2RouteReplay.swift:242` | unchanged | 再看一遍 replay `.topBarLeading` → `.primaryAction`; identifier kept. |

New checker kind **leading action**: a `.topBarLeading` / `.navigationBarLeading` toolbar item whose content (same or
next 2 lines) is a `ShareLink(` or a share / replay glyph, outside App/DesignSystem → trailing `.primaryAction`.
Baseline 0, nothing allowed. Self-test: the pre-fix `NativeGameShell.swift` fails at line 282.

Gates: `generate_project` PASS, `check_scaffold` PASS (design consistency: 0 debt, 65 allowed, leading action 0),
`check_a11y_lint` PASS (0 new), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.

### Batch 2 — one place for Done
Sheets whose only dismiss is Done put it trailing in 30 places (`.confirmationAction`, Apple default) and leading in
15 (`.cancellationAction`, the Cancel slot). Cancel + Done pairs (`ContextualPickers`, `NativeConditionAuthorFieldForm`,
`PublishingModesViews`) and the keyboard Done in `CooperationContextualViews` are correct and unchanged.

| MP page | Native view | MP sections | Change (owner rule 2) |
|---|---|---|---|
| 漫游 bundle action / coupon detail / order lifecycle (sheets) | `FreeExploreBundleLaunchView.swift:142`, `CouponManagementView.swift:158`, `ProfileOrdersView.swift:217` | unchanged | Done `.cancellationAction` → `.confirmationAction` (trailing); identifiers kept. |
| channel message context / pins / revision / search | `NativeChannelMessageContextView.swift:76`, `NativeChannelMessagePinsView.swift:67`, `NativeChannelMessageRevisionView.swift:55`, `NativeChannelMessageSearchView.swift:135` | unchanged | same. |
| NPC chat data + read settings, avatar draft, club media editor | `NPCChatDataView.swift:232`, `NPCChatDataReadSettingsEntry.swift:120`, `ProfileAvatarDraftSection.swift:193`, `ClubProfileMediaEditor.swift:92` | unchanged | same (club media keeps `.disabled` while uploading). |
| topic self play (2 sheets), free exploration ending letter, play tools sheet | `TopicSelfPlaySheet.swift:143, 193`, `MPGap/PlayRoam/FreeExplorationEndingLetter.swift:45`, `MPGap/PlayRoam/PlayToolsAndLeadSheetView.swift:202` | unchanged | same. |

New checker kind **done leading**: a `Button("….done")` in a `.cancellationAction` / leading toolbar item (window cut
at the next `ToolbarItem`) with no `.confirmationAction` within 8 lines. Baseline 0, nothing allowed. Self-test: the
pre-fix `TopicSelfPlaySheet.swift` fails at lines 143 and 193.

Gates (batch 2): `generate_project` PASS, `check_scaffold` PASS (design consistency 0 debt, 65 allowed, done leading 0),
`check_a11y_lint` PASS (0 new), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.

## Continue run 7 (2026-11-27, after merging combined-r7 into 31ce3e369)

Receipt had no Not done rows. Scan: one card / radius pattern (OWNER RULE 2 "one list/card pattern"; native restyle r1
"one card radius 12, one hero radius 20"). 94 player call sites wrote a literal `cornerRadius:` — 13 different radii
(2, 3, 4, 6, 7, 8, 9, 10, 12, 12.5, 14, 16, 18, 20, 22, 24, 48) next to the `CYRadius` scale, so sibling cards,
thumbnails and icon tiles had different corners. Content, order and identifiers unchanged on every screen (MP decides
content; this is look only).

| Pattern | Native views (file:line on this branch) | Change |
|---|---|---|
| cards 12 / 14 / 16 / 10 (material, grouped fill, dice tile, placeholder) | `PlayExperienceView.swift:2302`, `CityOrientationRunView.swift:308`, `PlayGameStageViews.swift:79`, `PlayKitDecisionProgressViews.swift:42`, `PlayKitCameraPresentation.swift:127`, `ObjectBadgeViews.swift:240`, `ChapterStoryView.swift:754` (18), `RoamAndExplorationParitySectionView.swift:294` (10) + every literal 12 (CityKit deed / board / claim, ticket pass, route map stops, roam passport / stamps, map layer, playkit forms, welcome route map, motion games, route replay …) | → `CYRadius.card` (12) |
| thumbnails / covers inside a card 8 / 10 | `HomeFeedView.swift:545`, `TemplateShelfArt.swift:161, 183`, `ClubStoryViews.swift:139, 241, 303`, `ClubActivityListContent.swift:67`, `RoamRunnerDetailView.swift:87-88`, `DiscoveryTemplateDetailView.swift:498`, `RoamSubpageParityViews.swift:538, 720`, `BundleShelfView`, `TicketWalletView`, `ClubComponents`, `ClubBadgeManagementView`, `RoamCityGuide`, `RoamHomeTabsView`, `RoamMapHomeRoutes`, `RoamMapHomePlaceCard`, `SocialGuideTemplateSection`, `ProjectEditDetailForms`, `AccountComplianceViews:732` | → `CYRadius.inner` (8, concentric with the 12 card) |
| icon tiles / chips 7 / 9 / 10 / 6 | `SettingsSupportSections.swift:202` (Settings icon tile), `MessagingMessageDetailView.swift:293`, `CYPeopleComponents.swift:106, 135`, `CityBoardScreens.swift:153`, `MapPublicLayerSectionView.swift:148`, `AccountComplianceViews.swift:719` | → `CYRadius.sm` (8): every icon tile in a row now has the same corner |
| Messages-style bubbles 16 / 18 / 22 | `MessagingHistoryView.swift:660` (notice), `IMStaticLocationCardView.swift:21` (location bubble), `ClubPostDiscussion.swift:121` (comment bubble, was 16), `NativeChannelTextComposer.swift:82-83` (composer field, was 22) | → new token `CYRadius.bubble` (18) in `App/DesignSystem/CYDesignTokens.swift` |
| heroes 20 / 22, sheet frame 24 | `MotionR2Metrics.swift:87` (22), `CityDeedCard`, `CityBoardScreens:74, 203`, `MapPublicLayerSectionView:59`, `PlayKitDecisionProgressViews:90`, `MotionR2Rewards:194-200`; `MotionR2Flows.swift:157` (24) | → `CYRadius.hero` (20) / `CYRadius.sheet` (24) |

New checker kind **raw radius**: a literal non-zero `cornerRadius: N` outside App/DesignSystem and App/Theme. Baseline 0;
allowed with reasons (procedural art drawn to its own frame): `CityMomentView` coin ticket, `MotionR2Rewards` postage
stamp perforation, `ProfileBadgesView` holo sheen on the round medal, `RoamSubpageParityViews` MP stamp printer art and
scratch foil. Self-test: the pre-fix `SettingsSupportSections.swift` fails at line 202.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_typography_lint` PASS,
`check_design_consistency` PASS (0 debt, 74 allowed, raw radius 0), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.

Stale pin updated: `Tests/ContractChecks/test_object_badge_wall_layout.py` detail hash (artwork clip 16 →
`CYRadius.card`, look only; one-line reason in the test).

## Continue run 8 (2026-11-27, after merging combined-r7 into f3aeebd42)

Receipt had no Not done rows. Scan: one type system, line height (OWNER RULE 2 "fonts, letter spacing … consistent").
`.cyText(.body)` already applies the one reading leading (CYTypeSpec lineHeight 1.6, scaled with Dynamic Type), but 7
reading paragraphs set 4 / 5 / 6 / 8 pt by hand on top of it — fixed points that do not scale and differ page to page.
Content, order, identifiers and text selection unchanged (look only).

| MP page | Native view | MP sections | Change (owner rule 2) |
|---|---|---|---|
| 角色 / cast line | `App/CastViews.swift:76` | unchanged | `.font(italic ? .body.italic() : .body).lineSpacing(8)` → `.italic(italic).cyText(.body)` |
| chapter story text block | `App/ChapterStoryView.swift:369` | unchanged | `.cyText(.body)…lineSpacing(8)` → `.cyText(.body)` only |
| story reader narration | `App/NativeR2/Story/NR2StoryReaderParts.swift:39` | unchanged | `.font(.body).lineSpacing(6)` → `.cyText(.body)` |
| play theme intro line | `App/PlayThemePresentation.swift:101` | unchanged | dropped `.lineSpacing(6)` after `.cyText(.body)` |
| shop NPC guide rules / materials | `App/ShopNPCScriptedGuideView.swift:24, 28` | unchanged | dropped `.lineSpacing(4)` after `.cyText(.body)` |
| project edit story field | `App/ProjectStoryTextField.swift:93` | unchanged | dropped `.lineSpacing(5)` after `.cyText(.body)` |

New checker kind **line spacing**: a literal `.lineSpacing(N)` outside App/DesignSystem and App/Theme. Baseline 0,
nothing allowed. Self-test: the pre-fix tree fails in all six files (ShopNPC 2).

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_typography_lint` PASS,
`check_design_consistency` PASS (0 debt, 74 allowed, line spacing 0), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.

## Continue run 9 (2026-11-27, after merging combined-r7 3568fe51b)

Receipt had no Not done rows. Scan: one status-word pattern (OWNER RULE 2 "one list/card/empty/loading pattern").
Native r2 status words are `CYStatusChip` (footnote `Label`, system tone colour, **no capsule**; 249 call sites), but
player pages still drew their own soft-tint capsule chips (opacity 0.12–0.15, padding 6–8 / 1–2). Content, order,
keys and identifiers unchanged (look only).

| MP page | Native view | MP sections | Change (owner rule 2) |
|---|---|---|---|
| 漫游 passport private tools (tile 新 tag) | `App/RoamPassportPrivateToolsViews.swift:99` | unchanged | accent soft capsule → `CYStatusChip("roam.private.new", tone: .info).singleLine()` |
| 漫游 live topic sheet (免费 / 城市 tag above the title) | `App/RoamLiveTopicSheet.swift:104` | unchanged | `.tint` soft capsule → `CYStatusChip(…, tone: .info)` |
| map public layer row (marker state) | `App/MapPublicLayerSectionView.swift:196` (in 搜索 map explorer) | unchanged | secondary soft capsule → `CYStatusChip(…)` (neutral) |
| `pages/play` rank board 更多 scope button | `App/JourneyReportViews.swift:224` | unchanged (scope picker → 更多 → hero → period picker) | hand-drawn capsule (`CYNight.ink2` / selection 0.2 fill, `.plain`) → system `.bordered` + `.buttonBorderShape(.capsule)`, secondary tint until a more-scope is chosen; identifier `rankBoard.more` and 44 pt height kept |

New checker kind **status capsule**: a `Capsule` filled with a colour at opacity 0.05–0.29 (`.fill` or
`.background(…, in: Capsule())`; stroked rings are not counted) outside App/DesignSystem and App/Theme. Allowed:
`PlayJourneyContentViews` difficulty scale (three tiers, one lit; a read-only scale, not a status word). Baselined debt
29, all in internal `*SectionView` / release-ledger diagnostic screens (out of player scope; story-flow
`StoryWalkingAndFogSectionView` on hold). Self-test: the pre-fix tree fails in the four player files above.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_typography_lint` PASS,
`check_design_consistency` PASS (status capsule 29 baselined debt, 75 allowed), `contract_ratchet --check` 52 failing,
baseline 52, **new 0**.

Not done (run 9) → done in run 10 below.

## Continue run 10 (2026-11-27, after merging combined-r7 into eb141b5c1)

Run 9 Not done row: `.buttonStyle(.plain)` buttons whose label draws its own filled capsule / rounded background.
Scanned all player files (26 plain buttons with a drawn background in the 14 lines above). Per site: game cells
(hangman letters, jigsaw tiles, accusation clue pins, preference options, journey mode tiles), map controls on a
material (`CityRoamRootView`, `CityMapLayer`, `RoamFinishReportView`, `SearchMapCanvas`, `PlayRouteMapView`) and card
rows are not button looks and stay. `CityHoldButton` is hold-to-confirm (custom gesture, allowed). Two real primary
actions drew their own capsule; one unused helper did too. Content, order, copy and identifiers unchanged (look only).

| MP page | Native view | MP sections | Change (owner rule 2) |
|---|---|---|---|
| 城市地盘 live run (继续 / 正在定位… / 正在结束… bottom action) | `App/CityKit/CityLiveOnMap.swift:149` | unchanged | `.plain` + hand-drawn `actionPrimaryBg` capsule, 52 pt → `.borderedProminent` + `.buttonBorderShape(.capsule)` + `.controlSize(.large)`, palette tint kept; identifiers `city.live.*` kept |
| `subpackageP3/badge-3d` badge detail 分享徽章 | `App/ObjectBadgeViews.swift:274` | unchanged | ShareLink label drawn as a 56 pt capsule on a 96 % page-colour strip → `.borderedProminent` capsule `.large` on the standard `.bar` material; `.cardTitle` → `.button` text style (same as every primary button) |
| search map (dead code) | `App/SearchMapComponents.swift` `searchNightPill` | n/a | unused hand-drawn pill helper removed (0 call sites) |

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS
(status capsule 29 baselined debt, 75 allowed), `contract_ratchet --check` 52 failing, baseline 52, **new 0** (badge detail
hash pin in `test_object_badge_wall_layout` updated with a one-line reason).

### Not done (next run)
| Item | Why not now |
|---|---|
| — | Receipt empty; next run picks the next design-system scan (candidate: one empty-state pattern — hand-built `VStack { Image; Text }` empty states vs `ContentUnavailableView` / `CYStateView`). |

## Continue run 11 (2026-11-27, after merging combined-r7 into f8d340832)

Run 10 lead (empty states): scanned every player `VStack { Image(.largeTitle); Text }` and `Label … icon:` empty
block — all already sit inside `ContentUnavailableView` / `CYEmptyState`; the eight hand-built candidates are a
store tile, a friend header, a reward card, the gift-code hero, the stamp draft card and the player-code placeholder,
none an empty state. Closed, no change. Sweep sheets (a250afd77, mp-club / mp-mine zh-Hans) re-checked for
button / title mixes: club invite is system `.bordered`, passport actions are `.bordered`; the passport large title and
the dark badge wall are mp-mine fixture rows (already in the 20:25 sweep). Next scan: one loading pattern (P10 "never a
spinner alone"). 11 player loaders were a bare `ProgressView()` stretched full width (some with a VoiceOver-only
label), next to `CYLoadingState` (system `ProgressView` + the MP loading words 加载中… / Loading…). Content, order,
identifiers unchanged; the label that VoiceOver already heard is now also visible.

| MP page | Native view | MP sections | Change (owner rule 2 / P10) |
|---|---|---|---|
| 漫游 bundle launch (free-explore pass) | `App/FreeExploreBundleLaunchView.swift:66` | unchanged | silent spinner → `CYLoadingState(messageIdentifier: "freeBundle.loading")` |
| channel redeem sheet | `App/ChannelRedeemSheet.swift:61` | unchanged | → `CYLoadingState(messageIdentifier: "channelRedeem.loading")` |
| 俱乐部 calendar | `App/ClubEventCalendarView.swift:94` | unchanged | → `CYLoadingState(messageIdentifier: "club.calendar.loading")` |
| 俱乐部 governance / topic story | `App/ClubGovernanceViews.swift:654, 2441` | unchanged | VoiceOver-only `club.loading` / `club.story.loading` → visible `CYLoadingState(…)` (ids kept) |
| 俱乐部 invitation feedback list + detail | `App/ClubInvitationFeedbackView.swift:232, 357` | unchanged | → `CYLoadingState("club.loading")`; pin in `test_club_invitation_terms` updated (one-line reason) |
| 俱乐部 manage coop pool | `App/MPGap/Club/ClubGapManageExtensions.swift:77` | unchanged | → `CYLoadingState()` |
| 会员 membership / pass library | `App/PassMembershipViews.swift:98, 437` | unchanged | → `CYLoadingState(messageIdentifier:)` (`membership.loading` keeps the full-height frame) |
| bundle reviews (unmounted) | `App/BundleReviewListView.swift:10` | unchanged | → `CYLoadingState()` |

New checker kind **silent spinner**: a bare `ProgressView()` line followed by `.frame(maxWidth: .infinity` outside
App/DesignSystem. Baseline 0; allowed: merchant-only locality status in `ClubHomeView`, story-flow chapter rule editor
(`ProjectEditChapterRulesSection`). Self-test: the pre-fix `FreeExploreBundleLaunchView.swift` fails at line 67.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS
(silent spinner 0, status capsule 29 baselined debt, 77 allowed), `contract_ratchet --check` 52 failing, baseline 52, **new 0** (span hash in `test_club_leaderboard_member_navigation` updated with a one-line reason).

### Not done (next run)
| Item | Why not now |
|---|---|
| — | Next scan candidate: inline row spinners `ProgressView().controlSize(.small)` without words inside buttons that also change their title (one busy-button pattern). |

## Continue run 12 (2026-11-27, after merging combined-r7 bb76e327c)

Merge: five conflicts where combined-r7 (mp-states) wrote `ProgressView { Text("cy.state.loading") }.frame(maxWidth:)`
and this branch `CYLoadingState(…)` at the same lines (`BundleReviewListView`, `ChannelRedeemSheet`,
`ClubEventCalendarView`, `FreeExploreBundleLaunchView`, `ClubGapManageExtensions`) → kept `CYLoadingState` (same words,
one component). Stale allowed entry dropped: `ClubHomeView` silent spinner (combined-r7 gave it words).
No coordinator finding for this lane in the 20:55 sweep.

Run 11 lead (busy spinners): the run-11 checker only caught `ProgressView()` with `.frame(maxWidth: .infinity)` on
the **next** line; 36 player sites write both on **one** line — a wordless spinner stretched as the page / section
loader or the form "working" row (P10 "never a spinner alone"). All → `CYLoadingState()` (system `ProgressView` + 加载中… /
Loading…); identifiers that followed directly became `messageIdentifier:`; extra frames kept (`maxHeight: .infinity`,
`minHeight: 120`). Content, order, conditions and identifiers unchanged (look only).

| MP page / area | Native views (file) | Change |
|---|---|---|
| 广场 report / report progress / post video | `SquareReportView` (`squareReport.loading`), `SquareReportProgressView`, `SquarePostVideoViews` | → `CYLoadingState` |
| 我的 profile edit, wallet income, coupons, member report progress | `ProfileEditView` (`profile.edit.busy`), `WalletIncomeAnalysisView`, `CouponManagementView`, `MemberReportProgressDetailView` | same |
| 俱乐部 payout receiver (4), FE settlement | `ClubPayoutReceiverView`, `ClubFEReferenceSettlementHost` | same (`payoutReceiver.loading` stays on the Section) |
| channel role / moderation (2) / onboarding / audit / webhook / friend invite + source / notification log (2) + nudge | `NativeChannelRoleEntry`, `NativeChannelModerationEntry`, `NativeChannelOnboardingView`, `NativeChannelAuditEntry`, `NativeChannelManagementWebhookEntry`, `NativeFriendTeamInviteEntry`, `NativeFriendChannelInviteEntry`, `NativeFriendChannelSourceEntry`, `NativeNotificationDeliveryLogView`, `NativeNotificationPermissionNudgeView` | same |
| 发布 publishing management / modes (2), story image / audio upload | `PublishingManagementViews`, `PublishingModesViews`, `ProjectStoryImageAuthorView` (`projectStoryImage.busy`), `ProjectStoryAudioAuthorView` (`projectStoryAudio.uploading`) | same |
| play help ladder receipt, game hint sheet, sensor kit authorizing, city game panel, topic story participation, bundle pay result, workshop paid text | `PlayHelpLadderPanel`, `NativeR2/Games/NativeGameHintSheet`, `NativeR2/Games/NativeGameSensorKit`, `CityGamePanel`, `TopicStoryParticipationHost`, `BundlePayResultView`, `WorkshopPaidInstalledTextView` (VoiceOver label kept) | same |

Checker kind **silent spinner** widened: also `ProgressView().frame(maxWidth: .infinity…` on one line. Baseline 0.
Self-test: the pre-fix tree fails in all 30 files above.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS
(silent spinner 0, status capsule 29 baselined debt, 76 allowed), `contract_ratchet --check` 52 failing, baseline 52, **new 0** (look-only hash pins in `test_activity_publishing_wizard` / `test_workshop_protected_text_lifecycle` updated with one-line reasons; neither is pinned in `tools/current_ci_manifest.json`).

### Not done (next run)
| Item | Why not now |
|---|---|
| Inline busy indicators inside buttons / rows (`if busy { ProgressView() }` next to a title, ~40 sites) | Different pattern (a small spinner beside the action's own title is the system idiom); next run decides one busy-button pattern per site. |

## Continue run 13 (2026-11-27, after merging combined-r7 into 20b1cb37f)

Merge clean (57 files from mp-nav / mp-roam / mp-states / mp-publish). No sweep row for this lane in the 21:20 sweep
(no ds-consistency sheet in `docs/sweeps/latest`).

Run 12 Not done row (busy indicators in buttons): ~40 `ProgressView()` sites beside a title. Most already keep their
words (`HStack { ProgressView(); Text(busy words) }`, the system idiom). The inconsistent group: **10 button labels that
swap their title for a bare spinner** while the action runs, so the button shrinks and the words vanish (P10). New shared
`CYBusyLabel(busy:) { title }` in `App/DesignSystem/CYStates.swift` (small system `ProgressView` before the kept title).
Content, order, conditions, `.disabled`, identifiers and VoiceOver labels unchanged.

| MP page / area | Native view (file:line) | MP sections | Change |
|---|---|---|---|
| 发布 editor kit card primary | `App/EditorKitCards.swift:280` | unchanged | `if primaryBusy { ProgressView() } else { primaryTitle }` → `CYBusyLabel` |
| 漫游 nearby / history 加载更多 | `App/MPGap/PlayRoam/NearbyAndHistoryGapViews.swift:178` | unchanged | same |
| 俱乐部 customer tag/remark 保存 | `App/ClubCustomerInlineEditor.swift:50` | unchanged | same |
| 我的 privacy · media 更早 | `App/SettingsPrivacyLocationView.swift:231` | unchanged | same |
| play team help levels + trade preview | `App/PlayTeamBackpackView.swift:223, 343` | unchanged | same |
| journey seat transfer 确认 | `App/JourneySeatTransferSheet.swift:74` | unchanged | same |
| city orientation 到达打卡 | `App/NativeR2/CityOrientation/CityOrientationPunchSheet.swift:369` | unchanged | same |
| native game submit bar | `App/NativeR2/Games/NativeGameShell.swift:227` | unchanged | same (G-006 comment updated) |
| theme backpack zero-HP sync | `App/PlayThemeBackpackView.swift:494` | unchanged | same |

Kept (system idiom, checker exempts): toolbar confirmation item that becomes a spinner (`TopicDetailView`,
`TopicSelfSupplySheet`, `ObjectCardCategoryAndRenameSheets`); `LabeledContent` value spinner with the label kept
(`RoamMapHomeSheet` 搜索地图); a row's trailing join button replaced by a spinner (`ClubHomeView`); placeholder image
swap with its caption kept (`PlayGameStageViews`).

New checker kind **busy swap**: `ProgressView()` followed by `} else {` (or the one-line `{ ProgressView() } else {`)
with a `Button` / `label:` in the 4 lines above and no `ToolbarItem` / `LabeledContent`. Baseline 0. Self-test: the
pre-fix tree fails in exactly the 9 files / 10 sites above.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS (busy swap 0, silent spinner 0, status capsule 29 baselined debt, 76 allowed), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.

### Not done (next run)
| Item | Why not now |
|---|---|
| Busy-word verbs: the same state reads 正在提交… / 提交中… / 处理中 and Sending… / 正在提交… (en and zh name different verbs) across catalogs | Copy choice per screen (MP wording), shared with i18n-r3; next run maps each to its MP page before unifying. |

### Batch 2 — one ellipsis, sentence case in busy words
Player-visible busy / placeholder words used ASCII `...` next to the `…` used by 200+ strings, and one button said
lowercase "processing". → `…` and sentence case; wording unchanged.

| Area | File | Change |
|---|---|---|
| 套票 detail + order summary pay button | `App/BundleDetailView.swift:157`, `App/BundleOrderSummarySheet.swift:31` | 处理中 / processing → 处理中… / Processing… |
| external game submit / launch buttons | `App/ExternalGameImportView.swift:568`, `App/PlayNodeDetailView.swift:159` | `...` → `…` (zh + en) |
| play area join note placeholder | `App/PlayAreaPopupCloseSurfaces.swift:42` | en `...` → `…` |
| catalogs | `Resources/Localizable.xcstrings` (map layers loading, scratch reveal, audio clip recording / uploading, review placeholder), `MapPublicLayers`, `PayoutReceiver` (检查支付服务…), `ClubOpsCustomer` (加载中… / Loading…) | 10 values `...` → `…` |

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS,
`contract_ratchet --check` 52 failing, baseline 52, **new 0**.

## Continue run 14 (2026-11-27, after merging combined-r7 into 6cddf2d39)

Merge clean (63 files, pushed as 88481c43e). No new coordinator row for this lane after 21:20.

Run 13 Not done row (busy words). The verbs follow each screen's MP wording, so they stay; what was inconsistent is
the **form**: 21 player progress words had no `…` in one or both languages (正在加载 / Loading next to 正在加载… /
Loading… on 200+ strings), and one zh value named a different action than its en (处理中 vs Submitting…). Each key
was checked at its call site as a progress word (`ProgressView { Text }`, `CYResultButton(loading:)`, busy label);
status chips / filters / server states (`SUBMITTED`, `g6.ai.state.PROCESSING`, `score.*`, `report.filter.active`,
`cyTask.badge.submitting`, offline-write chip, webhook delivery status) keep no ellipsis on purpose.

| Area | Native view (call site) | Key(s) | Change |
|---|---|---|---|
| 套票 redeem result | `App/BundleRedeemResultView.swift:90` | `bundle.redeem.processing` | 处理中 / Processing → + `…` |
| 发布 editor kit results | `App/EditorKitResults.swift:147` | `editorKit.state.loading` | + `…` |
| 首页 glass carousel | `App/DesignSystem/CYGlassCarousel.swift:450` | `carousel.loading` | + `…` |
| 我的 项目 | `App/ProfileSelfProjectsSection.swift:60` | `creatorContent.loading` | + `…` |
| journey settle rating | `App/JourneyReportViews.swift:1243` | `mp.settle.rate.submitting` | + `…` |
| enrollment / motion reminder | `App/NativeEnrollmentView.swift:74` | `nativePlatform.working` | + `…` |
| object cards / progress privacy | `App/ObjectCardViews.swift:314` | `objects.loading` | + `…` |
| official action | `App/OfficialActionViews.swift:77` | `officialAction.working` | + `…` |
| crop | `Core/MiniCropSession.swift:151` | `pages.crop.busy` | + `…` |
| play help ladder / game hint | `App/PlayHelpLadderPanel.swift:159` | `playHelp.sending` | + `…` |
| play audio clip / POI photo | `App/PlayAudioClipView.swift:208`, `App/ChallengePOIPhotoCapture.swift:43` | `playx.audioClip.phase.uploading`, `playx.poi.photoUploading` | zh + `…` (en had it) |
| play review | `App/PlayExperienceView.swift:1528` | `playx.phase.submitting` | + `…` |
| complaint submit | `App/ProfileComplaintPreparationView.swift:312` | `profile.complaint.submit.sending` | zh 处理中 → 提交中… (matches en Submitting… and the 提交 button) |
| qmod import | `App/QmodAuthorImportView.swift:238` | `qmodImport.inspecting` | + `…` |
| wallet / bank withdrawal | `App/WalletCommerceViews.swift:413` | `wallet.loading` | + `…` |
| club group code | `App/ClubGovernanceCommandForm.swift:295` | `clubR8b.groupCode.generating` | + `…` |
| 漫游 map home | `App/NativeR2/MapHome/RoamMapHomeRoutes.swift:21` | `nativeR2.mapHome.loading` | + `…` |
| publish preview | `App/ProjectEditDetailForms.swift:688` | `publish.preview.sending` | + `…` |
| creator appeal attach | `App/PlayCreatorTailViews.swift:294` | `audit.attach.uploading` | + `…` |
| privacy page | `Core/UsageConsentPolicy.swift:178` | `privacy.page.state.loading` | + `…` |

String-manifest pins updated to the new values (stale copy pins, one-line reason: the progress word now ends in `…`):
14 JSON manifests / fragments (`Resources/NativePlatformLocalizations.fragment.json`, `ObjectCardLocalizations.fragment.json`,
`docs/*-localizations.json`, `docs/port/strings/*`, `docs/release/ui-strings-*.json`).

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS
(status capsule 29 baselined — all in internal release-checklist `*SectionView` screens, not player surfaces),
`contract_ratchet --check` 52 failing, baseline 52, **new 0**.

### Not done (next run)
| Item | Why not now |
|---|---|
| zh/en verb mismatches left (`playHelp.sending` 提交中… / Sending…, `audit.attach.uploading` key vs 提交中…) | Needs the MP page wording per screen; next run checks each against `mp-source`. |

## Continue run 15 (2026-11-27, after merging combined-r7 into f0affde33)

Merge clean. No new coordinator row for this lane after 21:20 (22:20 sweep rows are mp-activity / mp-roam).

Run 14 Not done row (zh/en verb mismatches) — checked each against `mp-source`:

| MP page | Native view (call site) | Key | Before | After |
|---|---|---|---|---|
| `pages/play/play-help.wxml` + `utils/play-help-panel.js:24` (busyLevel = 「正在解锁」的那一层) | `App/PlayHelpLadderPanel.swift:159`, `App/NativeR2/Games/NativeGameHintSheet.swift:123` (spinner a11y label) | `playHelp.sending` | 提交中… / Sending… (two different verbs) | 正在解锁… / Unlocking… |
| MP image upload (`pages/play/index.js:8487`, `poi-challenge/index.js:90`, `subpackageRoam/nearby/index.js:1012`: 正在上传) | `App/PlayCreatorTailViews.swift:294` (appeal attachments) | `audit.attach.uploading` | 提交中… / Submitting… (key says uploading) | 正在上传… / Uploading… (same as the 5 other 正在上传… / Uploading… keys) |

No string-manifest JSON pins these two keys (grep clean).

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS (status capsule 29 baselined, 76 allowed), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.

Sweep 22:11 checked (`mp-club/sheet-en.jpg`, `mp-mine/sheet-zh-Hans.jpg`): titles, toolbar buttons and segmented pickers
match the one pattern; no new design-system kind to add this run.

### For other lanes
| Lane | Item |
|---|---|
| mp-mine | `e4-wallet-balance` (余额流水): row dates show raw `2026-11-06 18:20:00` (seconds) while 订单查询 shows `2026-11-14 10:00` and 票夹 `2030年4月20日`. MP `subpackageA/components/scene-asset-income-detail/index.js:15` shows 今天 / 昨天 / M月D日. `LocaleDisplay.civil` passes zh through unchanged on purpose (pinned by `LocaleDisplayTests.swift:47`), so fix at the ledger row, not in the formatter. |

### Not done (next run)
None from this run.

## Continue run 16 (2026-11-27, after merging combined-r7 into 0e008c085)

Merge clean (54 files). Sweep in `docs/sweeps/latest` is still build 8fa84e4d3 (22:11, already checked in run 14); no
coordinator row for this lane since 16:37 (answered in run 4). Run 15 Not done: none; status capsule 29 is internal
`*SectionView` / ledger screens (out of player scope).

Scan: one separator and one text case (OWNER RULE 2 "one list/card pattern", "fonts, letter spacing … consistent").
Shadows (9 sites: map pins, map controls, reward motion, drag lift, persistent map sheet) and `.roundedBorder` fields
(15, all in card `VStack`s, none inside a `List` row) are already one pattern — no change.

| MP page / area | Native view (file:line) | MP sections | Change |
|---|---|---|---|
| 章节故事 divider block | `App/ChapterStoryView.swift:386` | unchanged | non-story-flow branch drew a 1 pt `Rectangle` in `borderSubtle`; the story-flow branch already used `Divider()` → one `case .divider: Divider()` |
| 发布 editor kit insert seam (+ / × circle on the line) | `App/EditorKitResults.swift:185` | unchanged | 0.5 pt `Rectangle` → `Divider()` behind the circle |
| 漫游 monthly recap share face (month eyebrow) | `App/RoamPassportToolsViews.swift:891` | unchanged | `.textCase(.uppercase)` removed: the only all-caps text on a player surface ("NOVEMBER 2026"); sentence case like every eyebrow (zh unaffected) |

New checker kind **hand divider**: `Rectangle()` (optionally `.fill(colour)`, not `.clear`) with `.frame(height: 0.5 / 1)`
outside App/DesignSystem and App/Theme. Vertical timeline connectors (`width: 2`) and clear spacers do not match.
Baseline 0. Self-test: the pre-fix tree fails in exactly the two files above.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS
(hand divider 0, status capsule 29 baselined debt, 76 allowed), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.

### Not done (next run)
None from this run.

## Continue run 17 (2026-11-27, after merging combined-r7 into 028eee08a)

Merge clean (46 files). Run 16 Not done: none. New sweep `docs/sweeps/latest` = build b3b03703a (23:07); sheets read:
`mp-journey/sheet-en.jpg`, `mp-home/sheet-zh-Hans.jpg`, `mp-nav/sheet-en.jpg`, `mp-activity/sheet-en.jpg`.

Scan: one text case (OWNER RULE 2 "fonts, letter spacing … consistent"). Run 16 made eyebrows sentence case outside the
design system, but `mp-nav/sheet-en.jpg` (`onboarding-1`) still shows an all-caps **WELCOME** above "The city is
waiting": the shared components in App/DesignSystem forced `.textCase(.uppercase)`. Every en string is already in
sentence case ("New badge", "This walk", …), so the capitals were styling only; zh is unaffected.

| MP page / area | Native view (file:line) | MP sections | Change |
|---|---|---|---|
| 引导页 eyebrow (`onboarding-1`) | `App/DesignSystem/CYOnboarding.swift:326` | unchanged | WELCOME → Welcome |
| 新徽章 / 这一趟 celebration titles | `App/DesignSystem/CYCelebrationViews.swift:552`, `:616` | unchanged | NEW BADGE / THIS WALK → sentence case |
| 已获得 n 枚 medal deck caption | `App/DesignSystem/CYMedalStack.swift:170` | unchanged | sentence case |
| 章节 n / 共 m, 序章, 第 n 章完成 | `App/DesignSystem/CYChapterFlip.swift:33`, `:115` | unchanged | sentence case |
| 收集册 NEW pulse badge | `App/DesignSystem/CYAlbum.swift:251` | unchanged | sentence case |
| 票夹 pass ribbon (已使用 / 已过期 …) | `App/DesignSystem/CYTicketPass.swift:126` | unchanged | sentence case |
| — | `App/DesignSystem/CYExploreKit.swift` `cyEyebrow(isChinese:)` | — | deleted: 0 call sites, and it documented the all-caps eyebrow as the pattern |

Not changed on purpose: italic bold numerals on the roam finish record, play-kit index numbers and the GO wordmark —
the MP marks them `ds-ok` owner P-34 (NRC 粗斜体, `pages/roam/index.wxss:657`, playkit wxss), an owner-approved style.
`.textCase(nil)` on `Section` headers (36 sites) keeps long header sentences as written; no change.

New checker kind **all caps**: `.textCase(.uppercase)` anywhere in player `App/` (design system included). Baseline 0.
Self-test: the pre-fix tree fails in exactly the seven files above.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS
(all caps 0, status capsule 29 baselined, 76 allowed), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.

### Not done (next run)
None from this run.

## Continue run 18 (2026-11-28, after merging combined-r7 into 230b6f219)

Merge clean (45 files). Run 17 Not done: none. No new coordinator row for this lane (latest sweep still build
793c3190b). Sheets read: `mp-mine/sheet-en.jpg`, `mp-club/sheet-zh-Hans.jpg`.

Scan: one grid pattern. `mp-club/sheet-zh-Hans.jpg` (`zh-Hans-d4-badges`, 我的徽章) shows a **stray `>` chevron beside
every badge tile** (示例城市勋章 › 示例成就 ›): each grid cell was a `NavigationLink` inside a `List` row, and List draws
its disclosure indicator next to every link in the row. The same wall in a `ScrollView` (stamps, 集邮册) has none.

| MP page | Native view (file:line) | MP sections | Change |
|---|---|---|---|
| `subpackageP3/badge-wall` (已点亮 → 未解锁 grid) | `App/ObjectBadgeViews.swift` `link(...)` / `destination(...)` | unchanged (header, partial, empty + 去探索, 已点亮, 未解锁; identifiers `profile.badge.*` kept, still buttons for UI tests) | cell `NavigationLink` → plain `Button` setting `openSlot`; one `.navigationDestination(item: $openSlot)` on the List opens the same `ObjectBadgeDetailView` (3D entry + hero zoom kept). No chevrons in the grid. |
| `subpackageP3/object-cards` (VoiceOver / Reduce Motion grid) | `App/ObjectCardViews.swift` collection grid | unchanged (pile, grid, empty title; `objects.card.<id>` kept) | same fix, reusing the existing `pileSelection` destination (`fromGrid: true` keeps the hero zoom). |

New checker kind **grid link**: a `NavigationLink` in a `LazyVGrid` / `LazyHGrid` / `Grid` cell (directly, or through a
same-file helper the cell calls) whose nearest container is a `List`. Grids in a `ScrollView` are fine. Baseline 0.
Self-test: the pre-fix tree fails in exactly the two files above.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS
(grid link 0, status capsule 29 baselined, 76 allowed), `contract_ratchet --check` 52 failing, baseline 52, **new 0**
(`test_object_badge_wall_layout` passes unchanged). Simulator check of d4-badges still needed (next sweep).

### Not done (next run)
None from this run.

## Continue run 19 (2026-11-28, after merging combined-r7 into 0ca14c667)

Merge clean (73 files). Run 18 Not done: none. No new coordinator row for this lane. New sweep `docs/sweeps/latest` =
build 283dd3b52 (00:10Z, light mode); sheets read: `mp-roam/sheet-en.jpg`, `mp-activity/sheet-zh-Hans.jpg`.

Scan: one appearance. `mp-roam/sheet-en.jpg` (`en-d2-roam`) shows the 漫游 map home in light mode with a **black panel**
under the "Nearby activities 2" peek line: `cyMapPanelColor` (the fill of every map scaffold panel) was `Color.black`,
so every map page drew a dark slab under a light map, while the 城市 nearby drawer and all system sheets follow the
system appearance. Contents already use semantic colours (the peek line even carried a comment working around the
black panel), so only the surface changes.

| MP page | Native view (file:line) | MP sections | Change |
|---|---|---|---|
| `pages/roam/index` map home panel (`en-d2-roam`) + nearby teams map, play map, play session (same scaffold) | `App/DesignSystem/CYMapChrome.swift:391` `cyMapPanelColor` (used by `CYMapScaffold`, `CYRoamKit` sheet, `RoamBrowserView:604`) | unchanged | fixed `Color.black` → `CYColor.bgElevated` (light: white elevated surface, dark: system elevated grey). |
| — (panel grabbers) | `CYMapChrome.swift:499`, `CYRoamKit.swift:365` | — | `Color.white.opacity(0.5 / 0.3)` (invisible on a light panel) → system `tertiaryLabel`, the sheet-grabber colour. |
| — | `App/RoamBrowserView.swift:380` | — | stale "black panel" comment updated. |

New checker kind **fixed surface**: a shared colour token `let x = Color.black` / `.white` (design system included).
Baseline 0, nothing allowed. Self-test: the pre-fix `CYMapChrome.swift` fails at line 391. Other `Color.black` fills
(image caption backing with `.colorScheme(.dark)`, Island overlay, route thumbnail art, a `#Preview`) are local art
surfaces, not shared tokens, and stay.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS
(fixed surface 0, status capsule 29 baselined, 76 allowed), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.
Simulator check of d2-roam / d6-roam panel in light and dark still needed (next sweep).

### Not done (next run)
None from this run.

## Continue run 20 (2026-11-28, after merging combined-r7 f8574edab)

Merge clean (61 files). Run 19 Not done: none. Coordinator 00:50 row (mp-roam / a11y-dt: "附近活动 sheet is solid black
over the light map", `a11y-dt/sheet-zh-Hans.jpg` tile `a11y-roam-ax5`): the sweep build f8574edab predates run 19
(ff2548a23 is not in it); that black panel is `cyMapPanelColor`, already `CYColor.bgElevated` on this branch — answered,
next sweep should show it light.

Scan: the same appearance bug one level smaller. Two map chips drew a fixed `Color.black.opacity(0.5)` layer under an
`.ultraThinMaterial`, then put semantic text on it: in light mode that is black text on a dark-grey capsule.

| MP page | Native view (file:line) | MP sections | Change |
|---|---|---|---|
| `pages/roam/index` fog coverage chip (已探索 37% · 4 待确认) | `App/DesignSystem/CYFogEngine.swift:43` `CYFogCoverageBadge` | unchanged | black layer removed; `.regularMaterial` capsule (follows light / dark) |
| `pages/roam/index` "new area revealed" toast | `App/DesignSystem/CYRoamKit.swift:288` `CYRevealToast` | unchanged | black layer removed; `.regularMaterial`; white 16 % hairline → `CYColor.borderSubtle` |

New checker kind **dark backing**: `.background(Color.black.opacity(…))` on the same or the line after a material
`.background` (design system included). Baseline 0, nothing allowed. Self-test: the pre-fix tree fails in exactly the
two files above.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS
(dark backing 0, status capsule 29 baselined, 76 allowed), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.
Simulator check of d6-roam chips in light and dark still needed (next sweep).

### Not done (next run)
None from this run.

## Continue run 21 (2026-11-28, after merging combined-r7 907570051)

Merge clean (59 files). Run 20 Not done: none. No new coordinator row for this lane since 00:50 (answered in run 20).
Sweep `docs/sweeps/latest` = build 907570051 (01:10Z, light); sheets read: `mp-mine/sheet-en.jpg`,
`mp-journey/sheet-en.jpg`.

Scan: one money label. `mp-mine/sheet-en.jpg` shows three ways to write the same CNY amount in English:
`en-d2-me` balance **CN¥0.00**, `en-t5-order-center` **CN¥168.00**, but `en-e4-wallet-balance` (余额流水) **¥128.50** /
**+¥58.00**. The shared rule (`LocaleDisplay.money`, used by Me balance, orders, coop, topic, E1 commerce) is `¥` in
Chinese and `CN¥` in other languages; the wallet screens had their own currency table (`WalletCurrencySymbol`) that
returned a bare `¥` in every language. zh is unchanged (`¥128.50`).

| MP page | Native view (file:line) | MP sections | Change |
|---|---|---|---|
| `subpackageA/components/scene-asset-income-detail` 余额流水 hero + rows (`e4-wallet-balance`) | `App/WalletCommerceViews.swift:668` hero glyph, `App/WalletNumberLocalization.swift:48` `symbolMoney` (row delta + after-balance) | unchanged | currency glyph through the new `WalletCurrencySymbol.symbol(_:locale:)` → `CN¥128.50` / `+CN¥58.00` in en; the one-character check became `isGlyph` (a drawn symbol, not an ISO code) so `CN¥` is still drawn before the number instead of falling back to `128.50 CNY`. |
| 我的资产 / 账户收益 hero, income rows, asset rows | `App/WalletCommerceViews.swift:182`, `:292`, `:343` | unchanged | same locale-aware symbol. |
| — | `App/WalletCommerceViews.swift` `WalletCurrencySymbol` | — | `symbol(_:locale:)` (CNY → `LocaleDisplay.currencySymbol`, other codes as before) + `isGlyph(_:)`. |

New checker kind **locale money**: `WalletCurrencySymbol.symbol(…)` without `locale:`, or a `Text("¥…")` literal.
Baseline 0; allowed: DEBUG native gallery sample prices (reason in the baseline). Self-test: the pre-fix
`WalletCommerceViews.swift` fails at lines 182, 292, 343, 668.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS
(locale money 0, status capsule 29 baselined, 79 allowed), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.
Simulator check of `en-e4-wallet-balance` / `en-d2-me` (CN¥ everywhere in English) still needed (next sweep).

### Not done (next run)
None from this run.

## Continue run 22 (2026-11-28, after merging combined-r7 a32387e9b)

Merge clean. Run 21 Not done: none. No new coordinator row for this lane (01:50 sweep row is mp-activity's 票种价格
dash). Sweep `docs/sweeps/latest` = build a32387e9b (01:40Z, light); sheets read: `mp-activity/sheet-zh-Hans.jpg`,
`mp-roam/sheet-en.jpg`.

Scan: the run-21 money rule, one level up. Price / amount strings built with a bare `¥` (server text or
`String(format: "¥%.2f")`) were drawn as-is, so English showed `¥` next to `CN¥` elsewhere. Each now goes through
`LocaleDisplay.yuanAmounts(in:locale:)` (idempotent: zh unchanged, an already `CN¥` string unchanged).

| MP page | Native view (file:line) | MP sections | Change |
|---|---|---|---|
| `pages/play/*` 完局优惠卡 (JSETTLE-r7-1) price + VoiceOver label | `App/MPGap/PlayRoam/PlayRoamRound4Views.swift:46`, `:61` | unchanged | `Text(offer.priceText)` → locale money; `@Environment(\.locale)` added |
| promo summary buckets (`mp.promo`) | `App/JourneyLandingViews.swift:1034` `JourneyPromoView` | unchanged | bucket `amountText` (`¥12.30`) → locale money |
| 视频悬赏 accrual rows | `App/VideoBountyView.swift:308` | unchanged | `amountText` (`¥12.30`, `USD 3.00` kept) → locale money |
| 通行证 explore card + checkout rows | `App/MPPassEntries.swift:75`, `:121` | unchanged | `priceText` / pass price → locale money |
| bundle detail / order summary / native free-explore bundle / launch paid amount | `App/BundleDetailView.swift:57`, `App/BundleOrderSummarySheet.swift:34,75`, `App/NativeR2/FreeExplore/NativeFreeExploreBundleDetailView.swift:156`, `App/FreeExploreBundleLaunchView.swift:217` | unchanged | same (no-op where the source was already `E1Money`) |

Checker kind **locale money** widened: `Text(verbatim: x.priceText / amountText)` shown bare. Baselined 9 (re-baseline
reviewed; only locale money rose): club / coop settlement + `CYBusinessComponents` order totals (host/business side,
source formatter not yet audited) and `RegistrationPaySection` (already `RegistrationUIMoney.display(locale:)`).

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS
(locale money 9 baselined, status capsule 29 baselined, 79 allowed), `contract_ratchet --check` 52 failing, baseline 52,
**new 0**. Simulator check of an en finish-offer / pass card (CN¥) still needed (next sweep).

### For other lanes
- en-layout: `Core/MPGap/PlayRoam/PlayRoamRound4Models.swift:141` builds the points price as `"\(pts) 积分"` — Chinese
  in English; use the `mp.pass.points.amount` key.

### Not done (next run)
- Audit the 9 baselined locale-money sites' source formatters (club settlement, coop settlement, `CYBusinessComponents`
  order totals); wrap or move to allowed with a reason.

## Continue run 23 (2026-11-28, after merging combined-r7 41374363f)

Merge clean (56 files). No new coordinator row for this lane (02:05 map-panel note and 02:20 sweep are other lanes;
this lane never edited `CYMapChrome.swift` / `RoamBrowserView.swift`). Run 22 Not done row worked:

Audit of the 9 baselined locale-money sites. Each source is server text (`¥…` from the club / coop settlement reads,
`FEReferenceSettlementItem.amountText`, the caller-supplied registration summary strings), none passes through the
shared money rule, so English showed a bare `¥` beside `CN¥` elsewhere. All now go through
`LocaleDisplay.yuanAmounts(in:locale:)` (idempotent; zh unchanged; non-¥ text such as `USD 3.00` or `—` unchanged).

| MP page | Native view (file:line) | MP sections | Change |
|---|---|---|---|
| `pages/club/*` 俱乐部分润 结算详情 (hero amount + 原始 / 调整 / 实得) | `App/ClubSettlementDetail.swift:304`, `:313-315` | unchanged | locale money on amount, original, adjustment, net; `@Environment(\.locale)` |
| `pages/coop/*` 合作结算详情 (club perspective) | `App/CoopSettlementDetailView.swift:286` hero, `:310` `line(_:_:)` rows | unchanged | hero + every breakdown line through locale money |
| `pages/activity/*` 报名确认 summary card (原价 / 优惠 / 合计) | `App/DesignSystem/CYBusinessComponents.swift:972`, `:984`, `:994` `CYRegistrationSummaryCard` | unchanged | original, discount, total through locale money |
| `pages/club/detail` 设置 · 俱乐部财务 | `App/MPGap/Club/ClubGapManageExtensions.swift:282` | unchanged | settled amount through locale money |
| 自由探索结算（参考） rows | `App/MPGap/Club/ClubGapReferenceSettlementView.swift:52` | unchanged | row amount through locale money |
| 报名支付 待支付金额 | `App/RegistrationPaySection.swift:157`, `:163` | unchanged | no change: already `RegistrationUIMoney.display(_:locale:currencyCode:)`; moved to **allowed** with that reason |

Checker: locale money **0** baselined (was 9), ratcheted with `--update` (baseline now 29 hits, all status capsule).

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS
(locale money 0, status capsule 29 baselined, 81 allowed), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.
Simulator check of an en club settlement detail / registration summary (CN¥) still needed (next sweep).

### Not done (next run)
None from this run.

## Continue run 24 (2026-11-28, after merging combined-r7 ad55acd94)

Merge clean (58 files). Run 23 Not done: none. No new coordinator row for this lane (latest sweep build 41374363f,
02:20 rows are other lanes). Status capsule 29 stays baselined (internal release-checklist `*SectionView` screens).

Scan: one sheet-dismiss placement (OWNER RULE 2 "toolbar items in the standard places"). The `done leading` kind only
matched `Button("….done")`; three Done-only sheets put their single Done in the leading (Cancel) slot through a label
closure or a helper, while 30+ sibling sheets put Done trailing (`.confirmationAction`). MP content unchanged (the MP
popups close with the same 完成 action).

| MP page | Native view (file:line) | MP sections | Change |
|---|---|---|---|
| channel progress boards (in-game channel 进度) | `App/NativeChannelProgressEntry.swift:177` | unchanged | Done `.topBarLeading` → `.confirmationAction` |
| club channel webhook management | `App/NativeWebhookManagementEntry.swift:246` | unchanged | Done `.cancellationAction` → `.confirmationAction` |
| `pages/topic/*` 地点待办 sheet | `App/TopicLocationTodosSection.swift:58` | unchanged | Done `.cancellationAction` → `.confirmationAction` (still disabled while a slot is busy) |

Checker `done leading` widened: also a Done label through a helper call (`Button(loc("x.done"))`), a label closure
(`Button { … } label: { Text("done", …) }`) and `W8Text.t("完成", "Done")`. Self-test: the pre-fix files fail at the
three lines above; baseline stays 0.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS
(done leading 0, status capsule 29 baselined), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.

### Not done (next run)
None from this run.

## Continue run 25 (2026-11-28, combined-r7 ad55acd94 already merged)

Merge: already up to date. Run 24 Not done: none. No new coordinator row for this lane (latest sweep still build
ad55acd94, 03:15 rows are mp-club / mp-home).

Scan: one refresh pattern (OWNER RULE 2 "consistent logic and patterns"). 22 player pages pair the toolbar
`arrow.clockwise` refresh with `.refreshable` (pull-to-refresh, the MP `onPullDownRefresh`); six had only the button.
Two of them are MP pages with `"enablePullDownRefresh": true` and `onPullDownRefresh` (re-reads overview + rank / the
board), so they could not be pulled down like the MP or their siblings. MP content unchanged.

| MP page | Native view (file:line) | MP sections | Change |
|---|---|---|---|
| `subpackageP3/pages/growthcenter/index` (成长中心; `onPullDownRefresh` index.js:215) | `App/GrowthCenterView.swift:96` | unchanged (score card → 足迹 → 我的徽章) | `.refreshable { await load() }` on the List (same read as the toolbar refresh and the lifecycle) |
| `subpackageP3/pages/growthcenter/leaderboard` (排行榜; `enablePullDownRefresh`) | `App/GrowthLeaderboardView.swift:107` | unchanged (周榜/总榜 → podium → 积分榜/成长榜 → rows → 我) | `.refreshable { await load() }` on the List |

New checker kind **refresh no pull**: a toolbar `"arrow.clockwise"` button (within 8 lines of `.toolbar` /
`ToolbarItem`) in a file with a `List` / `Form` / `ScrollView` and no `.refreshable`. Baseline 0. Allowed with reasons
(MP page has no pull-down refresh, or the button carries a guard a pull cannot): `CityPlayerView` (read-failure retry
that also cancels the place selection), `GroupPollViews` (refresh drops the unsent option and runs the poll command),
`GroupPollOriginalResultView` (in-chat poll result), `ParticipantManagementDetailView` (disabled while a delete awaits
confirmation). Self-test: the pre-fix growth files fail at `GrowthCenterView.swift:100` and
`GrowthLeaderboardView.swift:111`.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS
(refresh no pull 0, status capsule 29 baselined, 85 allowed), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.

### Not done (next run)
None from this run. Simulator check: pull down on growth center / leaderboard (no design fixture yet; next sweep).

## Continue run 26 (2026-11-28, after merging combined-r7 733bfb368)

Merge clean. Run 25 Not done: none. No new coordinator row for this lane (03:15 / 04:00 sweeps: no new findings).

Scan: one list rhythm (OWNER RULE 2 "one list/card pattern"). `CYScreenStyle` gives every player list 24 pt between
sections (`CYSpacing.xxl`); three player pages re-set the spacing by hand (20 / 20 / 16), so their sections sat closer
than every sibling list. MP content unchanged.

| MP page | Native view (file:line) | MP sections | Change |
|---|---|---|---|
| `subpackageActivity` 活动详情 | `App/ActivityDetailView.swift:518` | unchanged | dropped `.listSectionSpacing(CYSpacing.xl)` (inherits 24 pt) |
| `pages/signup/index` 票夹 | `App/TicketWalletView.swift:123` | unchanged | dropped `.listSectionSpacing(20)` (raw literal) |
| club co-op 收益 / 结算 | `App/CoopFinanceSummarySection.swift:46` (`CoopOperationListPresentation`) | unchanged | dropped `.listSectionSpacing(Theme.Space.s4)` |

New checker kind **section spacing**: a `.listSectionSpacing(…)` other than `.compact` / `.default` outside
App/DesignSystem and App/Theme. Baseline 0. Self-test: the pre-fix files fail at the three lines above. Contract pin
`test_activity_design_structure` updated (asserts no per-page spacing, reason in the test).

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS
(section spacing 0, status capsule 29 baselined), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.

### Not done (next run)
None from this run.

## Continue run 27 (2026-11-28, after merging combined-r7)

Merge: one conflict in `tools/check_design_consistency.py` (this lane's `section spacing` kind next to the
coordinator's new `untyped haptic` kind, 04:20); kept both. Run 26 Not done: none. No new coordinator row for this
lane (latest sweep build 733bfb368 has no ds-consistency fixtures; 04:00 sweep: no new findings).

Scan: one haptic pattern (coordinator 04:20 compile rule; OWNER RULE 2 "consistent logic and patterns"). The new
`untyped haptic` kind landed with 103 baselined hits. Shared typed transitions added to the motion tokens
(`App/DesignSystem/CYMotion.swift` `CYHapticTransition.turnedOn / isOn / turnedOff`, Bool) and 55 single-line Bool
closures across 38 files now pass a named function (`where:` for `cyHaptic`, `condition:` for `sensoryFeedback`);
`{ old, new in !old && new }` → `turnedOn`, `{ _, new in new }` → `isOn`, `{ _, now in !now }` → `turnedOff`. Same
transitions, same haptics; no view content touched, MP sections unchanged. `CYInPlaceResult.swift` (shared result
button, toast, streak row, moment seal) gets typed `private static func` conditions for its non-Bool triggers
(`CYResultPhase`, `CYResultToastState.Phase`, `Int`).

| Area | Files | Change |
|---|---|---|
| App/DesignSystem (result, ticket pass, signature, pass card, onboarding, collectible) | 7 files | closures → `CYHapticTransition` / `Self.becameDone` etc. |
| App/NativeR2 games, motion, city orientation, free explore | 17 files | closures → `CYHapticTransition` |
| other player views (roam subpages, login, editor results, bundles, club, publishing …) | 14 files | closures → `CYHapticTransition` |

Checker: untyped haptic **48** baselined (was 103), ratcheted with `--update`. The 48 left are multi-line or
non-Bool conditions (`new > old`, enum compares) that need a per-view typed func; next run.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS
(untyped haptic 48, status capsule 29 baselined), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.
No compiler in the cloud: every replaced trigger is a Bool expression (checked line by line); next integration build
confirms.

Batch 2 (same run): `CYHapticTransition` gains generic `isSet` (any change ending non-nil), `becameSet` (nil → value)
and `increased` (Int up). 11 more sites: `EditorKitLists:203`, `NativeStampCaptureView:58`, `CameraKits:264`,
`CityOrientationPunchSheet:110`, `NativeGameShell:446`, `ClubGovernanceViews:799`, `ClubLeadPrimaryActionView:115`
(isSet); `BankWithdrawalView:79`, `QuestifyApp:500` (becameSet); `ExternalGameImportView:121` (increased);
`CouponCodeView:64` (inline `where:` closure → turnedOn). Per-view typed statics: `ClubContextualViews:139-140`
(`ClubOpsTimeState` acknowledged / rejected), `CYScan:451` (`CYScanMarkKind.success`). Untyped haptic **34** baselined.
Gates as above, `contract_ratchet` new 0.

### Not done (next run)
- untyped haptic: the remaining 34 read view state inside the condition (`presentation`, `visible`, `kind`,
  `isEnabled`, `nodeID`) or span lines → move each into a small typed `ViewModifier` (pattern
  `RegistrationSelectionHaptics`), largest files first (`ChanceKits`, `NativeGameSensorKit`, `RoamFogMapView`).

## Continue run 28 (2026-11-28, after merging combined-r7, 38 commits)

Run 27 Not done row: the last 34 untyped haptic conditions → **0** (gate kind `untyped haptic` now baselines 0 hits).

| Pattern | Sites | Change |
|---|---|---|
| `{ _, new in new == .x }` / `old != .x && new == .x` / `old < 1 && new >= 1` | `ChallengePOIView:81`, `IMConversationReadAllView:101`, `PlayInPlayTools:99`, `TemplateQuestionMediaPickers:221`, `BundleTransferClaimView:43`, `NativeGameShell:447`, `ChoiceKits:148`, `ChanceKits:336-337`, `ClubManagementView:561` | Bool trigger (`state == .x`) + `CYHapticTransition.turnedOn` |
| condition mixes a constant (`let presentation`, `let kind`, `nodeID`, `isEnabled`) | `BundlePayResultView:117-118`, `NativeGameSensorKit:140-141`, `CityOrientationPunchSheet:109`, `CYPurchaseMotion:190`, `EditorKitResults:71` | constant folded into the Bool trigger + `turnedOn` |
| `if case .x = new` (associated-value enums) | `BundleReviewComposeView`, `BundleTransferSendView`, `BundleTransferClaimView`, `ChapterReplacementInvitationView`, `IMConversationRowActionsView`, `IMSafetyReviewView` | per-view typed `static func` in a `private extension` |
| `!next.isEmpty && old != next`, `old != nil && new != nil && old != new`, `new != nil && old != new` | `ChanceKits:61/153/231`, `CYGlassCarousel:129`, `PublishingAIDraftSheet:145` | new shared `CYHapticTransition.nonEmpty` / `bothSet`, existing `isSet` |
| condition reads view state, or returns the feedback | `RoamFogMapView:139-140`, `CYSegmentedContent` (`CYLoadingChoreography:173`), `NativeGameTimedKit:240`, `PlayKitTimedChallengeView:134`, `TeamInvitePreview` (`TeamComponents:379`) | named instance func in a `private extension` (`revealAdvanced`, `playsSelectionHaptic`, `measuredFeedback`, `copyFeedback`) |

Semantics: every Bool trigger fires on the same transitions as the closure it replaces (the folded terms are `let`
properties or stable for the view's life); `onChange` only fires on a change, so `old != new` terms were redundant.
No compiler in the cloud: the next integration build confirms.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS
(untyped haptic 0, status capsule 29 baselined), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.

### Not done (next run)
- status capsule (29 baselined): move per-page soft-tint capsules to `CYStatusChip`, largest files first.

## Continue run 29 (2026-11-28, after merging combined-r7)

Run 28 Not done row (status capsule, 29 baselined in 18 files). Checked every file before converting: **none is a player
surface.** Each is an internal release-checklist status page (`AssetPointsAndOrderCancellationSectionView`,
`CloudCIShardStatusSectionView`, `FinalReleaseSignoff…`, `ReleaseArchiveChecklistSectionView`, `Wave3HandoffStatus…`, …)
whose `struct …: View` has **no call site in `App/`** (one, `FinalThreeDocumentAndSevenDayGoalCompletionView`, is mounted
only by `DesignFixtures/CurFixtures8.swift`). Their copy is internal Chinese QA wording (`MASTER_OK`, `I04_OK`), so a
restyle changes nothing a player sees; the brief also scopes `*SectionView` internal screens out of the native lanes.

| Change | Where |
|---|---|
| 29 `status capsule` hits moved from `baseline` (debt) to `allowed` with reason `unmounted internal screen: …` | `tools/design_consistency_baseline.json` (18 files) |
| New guard: an allowed entry whose reason starts `unmounted internal screen` **fails** as soon as the file's `struct …: View` (any access level) is called from an `App/` file outside `DesignFixtures` / `*Fixture*` — mounting it for players means converting its capsules to `CYStatusChip` first | `tools/check_design_consistency.py` (`mounted_unmounted`, docstring) |

Self-test: appending `CloudCIShardStatusSectionView()` to `App/GrowthCenterView.swift` fails the gate with
"CloudCIShardStatusSectionView is now called from App/GrowthCenterView.swift"; reverted. All 18 files resolve a view name.

Result: **0 baselined debt in every kind** (status capsule 0), 114 allowed hits, each with a reason.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS
(0 debt), `contract_ratchet --check` 52 failing, baseline 52, **new 0** (both batches).

### Batch 2 — one section-header pattern (sweep build a4142df0d, `mp-home/en-rep3-activity-detail`)
The activity detail showed two header looks in one list: "About this activity" as the system section header
(footnote, secondary) and "Tickets" as a bold `.sectionTitle` heading with an icon. Same mix in the registration sheet
(Activity / Participant / Ticket / Price details bold; host reservation / waitlist system headers).

| MP page → native | Change |
|---|---|
| `pages/activity/detail` → `ActivityDetailView:459`; `pages/activity/baoming` → `RegistrationSheetView:453/763/865/1070` | shared `E1IconHeader` (`E1CommerceComponents.swift`) drops the custom `.cyText(.sectionTitle, .semibold)` + primary colour + secondary icon tint and inherits the List's system section-header style (`Label` with the SF Symbol kept, `.textCase(nil)`, `.isHeader`). Call sites, MP sections and order unchanged; contract pins on `E1IconHeader(systemImage: "ticket"` still hold. |

### Batch 3 — gate kind `header font`
Brace-balanced scan of every `header: { … }` closure on player files: 6 set a font; 5 are footnote/meta trailing
accessories (fine, header size), 1 was a heading: `NPCChatDataView:325` (AI chat records → delete section) used
`.cyText(.sectionTitle)` + primary colour → plain system header text. New checker kind **header font**
(`header_font_hits`): heading text styles / `.bold()` / `.fontWeight(.bold…)` inside a header closure fail; baseline 0.
Self-test: the pre-fix `NPCChatDataView` fails at line 327. Gates: `generate_project` PASS, `check_scaffold` PASS,
`check_a11y_lint` PASS (0 new), `check_design_consistency` PASS (header font 0), `contract_ratchet --check` 52 failing,
baseline 52, **new 0**.

### For other lanes
- mp-mine / debt-r3 (run 30): `test_object_badge_wall_layout` byte pin blocks matching the badge detail name weight
  (`.title2.weight(.semibold)`) to the other hero names (`.title2.bold()`).
- debt-r3: the 18 unmounted `*SectionView` release-checklist pages above (plus their unit tests) are dead code in the
  player target; deleting them would shrink the app and the allowed list.

### Not done (next run)
- Shared header components outside `header:` closures (`E1IconHeader`-like wrappers in page files) are not seen by
  `header font`; scan for `View` structs used only as section headers and fold them into the system header.

## Continue run 30 (2026-11-28, after merging combined-r7 135f87720)

Merge clean. No new coordinator row for this lane (05:35 / 05:50 sweeps: mp-mine, mp-club, mp-roam, mp-journey only).
Run 29 Not done row worked: header wrappers outside the `header:` closure.

| Page (MP → native) | Before | Change |
|---|---|---|
| AI chat record detail (`NPCChatDataView:358/367/379`) | private `NPCChatSectionTitle` set `.cyText(.sectionTitle)` + primary colour in three Form headers (问题 / 回复 / 来源时间) | plain system header text (`.textCase(nil)`, `.isHeader` kept) |
| AI chat records list (`NPCChatDataView:171/189`), co-op finance topics (`CoopFinanceProfitView:136`), MOD creator income (`ModCreatorIncomeViews:81/196/235`), MOD rehearsal (`ModInstallationSavedRehearsalView:137/159`), MOD action receipt (`ModInstallationNativeActionReceiptView:70`), H5 session (`H5DeclaredSessionView:22`) | `CYSectionHeader` (the `.headline` header meant for scroll pages) inside List/Form `header:` closures: 10 headers bigger and darker than every other list header | `Text(title).accessibilityAddTraits(.isHeader)`, same copy and keys; the list header now matches the rest of the app |

Gate `header font` extended (`tools/check_design_consistency.py`): (1) `header: { Wrapper(…) }` resolves `Wrapper`'s
`struct …: View` body (same file first, then any player file) and fails when it sets a heading font; (2)
`CYSectionHeader(` inside a `header:` closure fails. Baseline stays 0. Self-tests: the pre-fix `NPCChatDataView` fails
at 358/367/379 ("NPCChatSectionTitle (line 402): .cyText(.sectionTitle)"); the pre-fix `H5DeclaredSessionView` fails at 22.
Other wrappers checked and clean: `DiscoverySectionHeader`, `NativeChannelSectionTitle`, `TemplateXbSectionTitle`,
`ClubOpsCustomerHeading`, `ChannelNotifyHeading`, `ClubStoryChapterHeader`, `E1IconHeader`.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS
(0 debt, header font 0, 114 allowed), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.

### Batch 2 — scroll-page section titles
Scanned every player file that uses `CYSectionHeader` for a hand-built `.cyText(.sectionTitle)` title on the same page:
4 hits, none a section title (dice check result line `PlayRPGComponents:130`, MOD content title `ModInstallationView:540`,
role title `JourneyRoleViewSection:128`, pack art name `FreeExplorationViews:39`): no change. Header-named wrapper
structs with their own font: `MPSectionHeader` (`MPParityKit.swift`, `.meta` secondary + padding, a second list-header
look) had **0 call sites** → deleted. `E3SectionTitle` is used only by `DesignFixtures/E3Fixtures.swift` (left).
Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS,
`contract_ratchet --check` 52 failing, baseline 52, **new 0**.

### Batch 3 — one hero-name weight
Object/person hero names: 54 use `.title2.bold()` (activity, club, team, public profile, co-op invite …), 9 use
`.title2.weight(.semibold)`. Of the 9, five are numbers/codes/glyphs (ticket number, invite code, progress, stats, quiz
character: left), two are person names:

| MP page → native | Change |
|---|---|
| `subpackageMember/components/cy/profile` (Me card name) → `MemberHomeHeader:60` | `.title2.weight(.semibold)` → `.title2.bold()`, same as the public profile name (`SocialPublicProfileView:137`) |
| `pages/member/gerenziliao` `.rv-name` → `ProfileCurrentAvatarView:86` | same |

Kept: badge detail names (`ObjectBadgeViews:258`, `ProfileBadgesView:107`) stay semibold together —
`test_object_badge_wall_layout…byte_identical` pins the detail; changing one alone would split the two badge views.
Gates: `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS, `contract_ratchet --check`
52 failing, baseline 52, **new 0**.

### Not done (next run)
- Badge detail name weight (needs the byte pin re-pinned by mp-mine / debt-r3, then `.title2.bold()` in both views).
- Next scan: `.font(.title.bold())` (9) vs `.cyText(.pageTitle)` (38, same spec) — fold raw spellings into the token.

## Continue run 31 (2026-11-28, rebased onto run 30) — OWNER RULE 3 shared effect kit (ds-consistency goes first)

Took OWNER RULE 3 (11-28 06:10) before the run 29 Not done row: "ds-consistency goes first so the others call it".

| Component (`App/DesignSystem`) | Restored from `89e71d61d^` | Reduce Motion / Low Power gating |
|---|---|---|
| `CYBurst` (particles) | Canvas + TimelineView body | draws only when `!reduceMotion && CYLightBudget.particlesAllowed` (unchanged) |
| `CYConfettiBurst` (`CYSignature`) | Canvas confetti body | `fire()` now also requires `CYLightBudget.particlesAllowed` (was Reduce Motion only) |
| `CYStarBloom` | horizon / glow / silhouette / orbit | callers pass `phase: 1` under Reduce Motion and `cheap` under Low Power (`CYCelebrationViews:536`) |
| `CYFogLayer` (`CYRoamKit`) | drifting fog Canvas + reveal spring | drift now also requires `CYLightBudget.shadersAllowed`; static frame otherwise |
| `CYEdgeGlow` + `.cyEdgeGlow(trigger:)` | comet sweep + ring | Reduce Motion: ring fade only; Low Power: `cheap` (no blur layers); Reduce Transparency: solid ring |
| `CYFoil` / `.cyFoil` | live foil + tilt hold | live only with `!reduceMotion && gyroAllowed`; static highlight otherwise |

Not restored on purpose: `CYMapChrome` and the Roam panel (coordinator 02:05: settled, do not edit), `CYNightGlass`
(map buttons; part of the settled map chrome), `CYGlassCarousel` / `CYGlassSliver` / `CYGlassGroup` /
`CYCarouselBackdrop` (only mounted by `DesignFixtures/CarouselFixtures`; no distinctive surface uses it yet).

Clean-page calls removed (the effect would now be live there):

| MP page → native | Call removed | Why clean |
|---|---|---|
| `subpackageMember` ticket wallet → `App/E1TicketCard.swift:38` | `.cyFoilSheen(trigger: sheen + autoSheen)` | wallet list (OWNER RULE 3 clean list); tap keeps its selection haptic, the pass foil edge stays |
| roam stamp album → `App/RoamStampViews.swift:439` (`RoamStampAlbumPage`) | `.cyFoilSheen(trigger:)` on flip | album grid = collection list (P24); the stamp-collected moment keeps `cyStampSlam` / celebrations |

Gate: new kind **effect on clean page** (`tools/check_design_consistency.py`, `EFFECT_PATTERN`): any call to the kit
above outside the distinctive surfaces fails. Allowed: `EFFECT_SURFACE_DIRS` (`NativeR2/Games`, `Story`,
`FreeExplore`, `CityOrientation`, `MapHome`, `Motion`), `EFFECT_SURFACE_NAME` (play / game / chapter / story /
pay / checkout / journey report / roam live, finish, fog / city roam / stamp capture / celebration / reward files),
and `EFFECT_KIT_FILES` (the kit and its celebration / album / medal hosts). One allowed entry with reason:
`CYTicketPass` `cyCodeReveal` (pass reveal after payment, no clean call site). Celebration overlays
(`.cyCelebrations`, `.cyStampSlam`) are the allowed moments themselves and are not flagged on their host pages.
Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS (0 debt, 115 allowed), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.
Current hits: 0. Self-test: re-adding `.cyFoilSheen(trigger: sheen)` to `E1TicketCard` fails at line 39; reverted.

Callers for the other lanes (OWNER RULE 3 owners): mp-roam `CYFogLayer` (only a fixture mounts it today) and stamp
burst; mp-journey games / story / run finish; mp-activity payment moment; mp-mine badges / level (`CYStarBloom` via
`CYCelebrationViews`); mp-club `CYJoinReward`. All of them pass the gate when called from their surface files.

No compiler in the cloud: the restored bodies are the exact pre-11-26 code; helpers they call (`draw`, `CYFogCanvas`,
`CYFoilLive`, `cyTiltHold`, `horizon` …) were never removed. Next integration build confirms.

### Not done (next run)
- Page-hero headers (`ActivityDetailHeader`, `ClubDetailHeader`, `TeamPageHeader`: `.title2.bold()`) vs
  `cyPageTitle`: one hero title style (run 30 row).
- Effect kit: reduce-motion fallback for `CYBurst` / `CYConfettiBurst` is "draw nothing" (callers pair a haptic);
  check each celebration caller also shows the static state (opacity fade) per OWNER RULE 3.

### Run 30 batch 4 — `docs/design/levels.md` (OWNER RULE 3 clarified, 06:20)
The brief asks ds-consistency for a map of every screen to A · Signature / B · Crafted / C · Utility. Written from the
function audit's screen list (`origin/audit/1128-functions`, 5 tabs + cross-tab payment) plus the play/game/story
screens (not in that audit): each row = screen → native view → level → owner-lane note (P-principle where it applies).
Level rules and the "never" column per level match the brief; the gate kind `effect on clean page` (run 31) enforces A
effects off B/C files. Lanes add a row for any screen not listed, at its closest sibling's level.

## Continue run 32 (2026-11-28, rebased onto run 30 batch 4, merged combined-r7)

Merge clean. No new coordinator row for this lane. Run 31 / run 30 Not done rows:

- **Page-hero headers (run 31 row): closed, no change.** Run 30 batch 3 settled the in-content object/person name on
  `.title2.bold()` (54 sites, incl. `ActivityDetailHeader`, `ClubDetailHeader`, `TeamPageHeader`); `cyPageTitle` is
  the navigation-bar inline title, not an in-content style, so the two do not compete. (A draft of this run moved 7
  heroes to `.title`; dropped on rebase so the 54 stay one style.)
- **Effect kit Reduce Motion fallback (run 31 row): checked, no change.** Every celebration caller shows the static end
  state: stamp celebration (`CYCelebrationViews`: timeline jumps to the final frame, `play()` returns early),
  collectible result (`CYCollectible`: `landed = true`), club joined (`CYJoinReward`: status chip, no seal / burst),
  album unlock (`CYAlbum.cyUnlockCelebration`: content static + success haptic), play reward badge
  (`PlayRewardBadgeRows`: static medal, `cyStampSlam` gated).
- **`.font(.title.bold())` vs `.cyText(.pageTitle)` (run 30 row):** same spec, two spellings. Headings folded into the
  token (MP content and order unchanged):

| Page (MP → native) · level | Line | Change |
|---|---|---|
| shared hero (`CYHeroHeader`, city board / neutral task) · B | `App/DesignSystem/CYHeroHeader.swift:42` | `.font(.title.bold())` → `.cyText(.pageTitle)` |
| sign-in headline (`pages/login`) · C | `App/LoginView.swift:70` | same |
| cast start identity question · A | `App/CastViews.swift:260` | same |
| template timer / reaction rehearsal (publish preview) · C | `TemplateTimerRehearsalView:149`, `TemplateReactionRehearsalView:132` | same |

Kept raw on purpose (numbers / glyphs, not headings): wallet currency glyph (`WalletCommerceViews:675, 1318`), event
collective percent (`OfficialEventDetailView:118`, monospaced digit), dice face (`ChanceKits:47`).

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS
(0 debt), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.

### Not done (next run)
- Badge detail name weight (run 30 row; needs mp-mine / debt-r3 to re-pin `test_object_badge_wall_layout…byte_identical`).
- Number styles: big numbers outside the `.dataXL`/data tokens (`.font(.title.bold())` glyph/percent above, other
  `.largeTitle` counts) → one count style (ADA audit cross-screen section).

## Continue run 33 (2026-11-28, merged combined-r7)

Merge clean (1 file). No new coordinator row for this lane (07:05 sweep: mp-states, mp-activity). Run 32 Not done rows:
badge detail weight still waits for the byte re-pin (mp-mine / debt-r3); **one count style** worked here.

Big numbers drew in two faces: `.cyText(.dataXL)` / `CYLiveCounter(style: .dataXL)` (largeTitle, bold, rounded,
monospaced) on passport, balance, city board, medals; raw `.font(.largeTitle.bold|semibold)` + `.monospacedDigit()`
(default face, mixed weights) on 20 other count sites. All folded into `.cyText(.dataXL)` (copy, MP sections, order,
`contentTransition` and identifiers unchanged):

| Page (MP → native) · level | Lines |
|---|---|
| Me points (`subpackageMember/components/cy/profile`) · B | `MemberHomeHeader:393, 714` |
| passport stamp/badge placeholder "—" (now same face as the counter beside it) · B | `PassportView:189, 401` |
| order paid amount · C | `ProfileOrdersView:794`, `OrderCardComponents:126` |
| invite rewards total · C | `ProfileInviteRewardReviewSection:18` |
| pass points (`subpackagePass`) · B | `PassMarketViews:286` |
| bundle units / refund quote / transfer code · C | `BundleWalletView:75`, `BundleRefundQuoteView:66`, `BundleTransferSendView:139, 149` |
| income month amount · C | `WalletIncomeAnalysisView:123, 128` |
| template rating · B | `DiscoveryTemplateDetailParitySections:78` |
| publisher price floor · C | `PublisherLifecycleViews:120` |
| channel check-in streak · B | `NativeChannelCheckinView:103` |
| orienteering score · A (number only) | `OrientScoreView:225` |
| live-session mini HUD time · A (number only) | `ActiveSessionMiniBar:217` |
| team gathering "n/m" · A (number only) | `PlayExperienceView:1984` |
| motion reminder steps / walk left · B | `NativeMotionReminderViews:31, 106, 366` |
| template timer / dice sample preview · C | `TemplateTimerRehearsalView:214`, `TemplateAdditionalSampleBrowserView:197` |

Kept: game HUD numerals in `NativeR2/Games` (`ChanceKits:140`, `NativeGameKitsB:332`, level A, own look); headings
(`CastViews`, `WelcomeView`, story reader) are display text, not counts.

Gate: new kind **raw count** (`RAW_COUNT`): `.font(.largeTitle…)` with `.monospacedDigit()` on the same or next line,
outside `App/DesignSystem` and the OWNER RULE 3 effect surfaces; baseline 0. Self-test: before the second batch it
failed on `BundleTransferSendView`, `NativeMotionReminderViews:106`, `TemplateAdditionalSampleBrowserView:197`.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS
(0 debt, raw count 0), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.

### Batch 2 — mid-size counts: token `numericTitle`
No token sat between `numericBody` (row number) and `dataXL` (hero): 18 card prices / stats used `.title3` with three
weights (semibold 13, bold 4, regular 2). New token **`numericTitle`** = `.title3`, semibold, monospaced digits
(`CYDesignTokens.swift`, `tools/typography_scale.py`, rule card `docs/design/type-and-chrome.md`). Folded:

| Page (MP → native) · level | Lines |
|---|---|
| topic detail / self-play price (`pages/topic/*`) · B | `TopicDetailView:568`, `TopicXcxSections:159, 301, 314`, `TopicSelfPlaySheet:115` |
| workshop offer price · B | `WorkshopCommerceView:92` |
| pass plan price (`subpackagePass`) · B | `PassMembershipViews:268` (bold → semibold) |
| bundle order total · C | `BundleOrderSummarySheet:89` |
| Me card stats / balance · B | `MemberHomeHeader:338, 430` (balance regular → semibold) |
| order card amount · C | `ProfileOrdersView:465` |
| withdrawal application number · C | `BankWithdrawalView:186` |
| club customer paid total / day · C | `ClubOpsCustomerViews:261, 380` |
| roam runner / subpage stat · B | `RoamRunnerDetailView:121`, `RoamSubpageParityViews:23` (bold → semibold) |
| bingo step number · C | `ProjectEditBingoPage:84` |
| native gallery sample | `NativeGalleryScreens:453` |

Gate `raw count` now also covers `.font(.title3…)`, with `.monospacedDigit()` on the same chain (same line or a
following `.monospacedDigit()` line, so a title above a number is not flagged). Baseline 0. Kept: play surfaces
(`PlayExperienceView:1018`, `PlayAreaPopupCloseSurfaces:540`, CityOrientation `.title2` HUD) — level A.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_typography_lint` PASS, `check_a11y_lint` PASS (0 new),
`check_design_consistency` PASS (raw count 0), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.

### Not done (next run)
- Badge detail name weight (run 30 row; needs the `test_object_badge_wall_layout…byte_identical` re-pin).
- `.title2` counts (`BundleDetailView:58`, `OfficialEventDetailView:118` percent) — decide numericTitle vs dataXL.

## Continue run 34 (2026-11-28, merged combined-r7)

Merge clean. No new coordinator row for this lane (latest: 07:05 sweep, mp-states / mp-activity). Run 33 Not done:
badge detail weight still waits for the `test_object_badge_wall_layout…byte_identical` re-pin (mp-mine / debt-r3);
**`.title2` / `.title` counts: decided.** A stat or price inside a list row or metric tile is `numericTitle`; the one
section hero figure is `dataXL`. Folded (copy, MP sections, order, a11y labels and identifiers unchanged):

| Page (MP → native) · level | Line | Change |
|---|---|---|
| bundle detail price (`subpackagePass` bundle) · B | `App/BundleDetailView.swift:58` | `.title2` semibold digits → `.cyText(.numericTitle)` |
| official event collective "lit %" · B | `App/OfficialEventDetailView.swift:118` | `.title.bold()` digits → `.cyText(.dataXL)` (section hero) |
| channel progress "done/required" · B | `App/NativeChannelProgressBoardView.swift:328` | `.title2` semibold digits → `numericTitle` |
| club stats metric tiles (club admin) · C | `App/ClubStatsOverviewView.swift:218` | same |
| member score appeal total · C | `App/MemberScoreAppealDetailView.swift:35` | `.title2.bold()` digits → `numericTitle` |
| game shell record stats (shared `CYRecordStatGrid`) · A | `App/NativeR2/Components/CYRecordStatGrid.swift:40` | `.title2.bold()` digits → `numericTitle` |

Gate `raw count` now covers `.font(.title…)` and `.font(.title2…)` too (largeTitle / title / title2 / title3 with
`.monospacedDigit()` on the chain), outside `App/DesignSystem` and the effect surfaces. Self-test: with the font
widened it failed on `CYRecordStatGrid:40` before that fold. Kept: `TicketPassSheet:348` (`.monospaced()` pass code,
not a count), `PlayKitTimedChallengeView:100` (type-in prompt), CityOrientation / Games HUD numerals (level A).

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS
(0 debt, raw count 0, 115 allowed), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.

### Not done (next run)
- Badge detail name weight (needs the `test_object_badge_wall_layout…byte_identical` re-pin).

## Continue run 35 (2026-11-28, merged combined-r7 8952067e9)

Merge clean. No new coordinator row for this lane (07:45 sweep: mp-nav, mp-activity). Run 34 Not done: badge detail
weight still waits for the `test_object_badge_wall_layout…byte_identical` re-pin. Next cross-screen row from the ADA
audit §3 **Role / level** ("Lv.3 City explorer" vs "Level 3 · City explorer"): one player-level string, the MP's
`Lv.N` (`components/cy/level-progress/index.wxml:12`, `post-card/index.wxml:26`, `pages/club/detail/index.wxml:298`,
`subpackageMember/components/cy/profile/index.wxml:69`), in both languages.

| Page (MP → native) · level | Key / line | Before → after |
|---|---|---|
| growth centre (`level-progress`) → `GrowthCenterView:229` · B | `growth.level.value %lld` | en "Level %lld" → "Lv.%lld" (zh already Lv.) |
| settings account row → `SettingsView:422` · C | `settings.account.subtitle %lld` | en "Level %lld · City explorer" → "Lv.%lld · City explorer" |
| club members (`pages/club/detail` member-meta) → `ClubMembersView:279`, `ClubPublicRosterView:138` · B | `club.memberLevel %lld` | en "Level %lld" / zh "等级 %lld" → "Lv.%lld" both |

Already `Lv.N`: Me header (`MemberHomeHeader:239`), public profile (`SocialPublicProfileView:146`), square post badge.
Not touched (different concepts): territory property level (`CityMonopolyLevel`, game, level A), attribute levels
(`MemberAttributesSection`). Pins updated with the change: `test_club_member_display.py` (catalog values, UI-test
tokens) and `ModuleFlowTests.swift:137–143` ("Level 7/4/0" → "Lv.7/4/0"), string snapshots
`docs/release/ui-strings-e4.json:12`, `ui-strings-subpackageP3-pages-growthcenter-index-index.json:46`.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS,
`contract_ratchet --check` 52 failing, baseline 52, **new 0**.

### Batch 2 — one badge state pair (ADA audit §3 **State words**)
ZH badge "locked" had three words (未点亮 / 未解锁 / 尚未点亮) for one state. MP badge wall sections are
已点亮 / 未解锁 (`subpackageP3/pages/badge-wall/index/index.js:22–23`), so the pair is **已点亮 · 未解锁** / Unlocked · Locked.

| Page (MP → native) · level | Key | Before → after |
|---|---|---|
| badge wall cell state + detail label → `ObjectBadgeViews:182, 263`, `ProfileBadgesView:144` · B | `profile.badges.locked` | zh 未点亮 → 未解锁 |
| badge wall locked meta → `ObjectBadgeViews:213` · B | `objects.badge.meta.locked` | zh 尚未点亮 → 未解锁 |

Section titles (`profile.badges.unlocked` 已点亮, `profile.badges.notUnlocked` 未解锁) unchanged; EN already Unlocked ·
Locked. Snapshot `docs/release/ui-strings-subpackageP3-pages-badge-wall-index-index.json:111` follows. Gates: generate_project,
check_scaffold, check_design_consistency PASS; `contract_ratchet --check` 52 failing, baseline 52, **new 0**.

### Not done (next run)
- Badge detail name weight (needs the `test_object_badge_wall_layout…byte_identical` re-pin).

## Continue run 36 (2026-11-28, merged combined-r7)

Merge clean (22 files). No new coordinator row for this lane (latest: 07:45 sweep, mp-nav / mp-activity). Run 35 Not
done: badge detail weight still waits for the `test_object_badge_wall_layout…byte_identical` re-pin. Next cross-screen
row from the ADA audit §3 **Count format** ("3 of 12" EN passport vs "3 / 12" ZH vs "3 / 6" ring): the collection
ring denominator. MP badge wall ring = big number over **共 N** (`subpackageP3/pages/badge-wall/index/index.wxml:41`
`bw-ring__t`), same word as the stamp album total (`scene-roam-stamp-album/index.wxml:7` 共 N 枚).

| Page (MP → native) · level | Line / key | Before → after |
|---|---|---|
| badge wall ring + roam stamp album ring (shared `CYAlbumProgressRing`) · B | `App/DesignSystem/CYAlbum.swift:119` | verbatim "/ N" (no EN word) → new key `collection.ofTotal %lld` en "of N" / zh "共 N" |
| passport stamp / badge counters (number over denominator) · B | `passport.stamps.ofTotal %lld` (`PassportView:187, 398`) | zh "/ N" → "共 N" (en "of N" unchanged) |

So every number-over-denominator collection count now reads N · of M / N · 共 M. Inline sentences keep the existing
key `passport.stamps.count` (en "N of M", zh "N / M"). Kept compact "n/m" on purpose: per-badge progress
(`ClubBadgeArtKit:182`), HUD clues, character limits, team seats (counters, not collection totals). `CYCountRing` has
no call site. Snapshot `docs/release/ui-strings-ia.json:45` follows.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS (0 debt, 114 allowed), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.

### Not done (next run)
- Badge detail name weight (needs the `test_object_badge_wall_layout…byte_identical` re-pin).
- Roam stamp album ring passes `value: total ?? 0, total: total` (`RoamStampViews:358`), so it always reads full;
  ADA "3 stamps in total while showing 2" — for mp-roam (data), see For other lanes.

### For other lanes
- mp-roam: `RoamStampViews.swift:358` ring value = total (always full); pass the collected count once the album reader
  returns it (MP shows only 共 N 枚 there, so a plain total line may be the MP-faithful choice).

## Continue run 36 (2026-11-28, combined-r7 70917c058 already merged)

Merge: up to date. No new coordinator row for this lane (latest: 07:45 sweep mp-nav / mp-activity; 12:25 AI items go
to `fix/1128c-*`). Run 35 Not done row worked: **badge detail name weight.** The two badge detail heroes drew the
name in `.title2` semibold while the other 54 in-content object names use `.title2.bold()` (run 30 batch 3). The byte pin
`test_existing_detail_and_route_lifetimes_are_byte_identical` was re-pinned here with a one-line reason (this lane
re-pinned it in runs 9 and 10 the same way); detail content, MP sections and route lifetimes unchanged.

| Page (MP → native) · level | Line | Change |
|---|---|---|
| badge detail (`subpackageP3/pages/badge-3d`) → `ObjectBadgeDetailView` · B | `App/ObjectBadgeViews.swift:258` | `.title2.weight(.semibold)` → `.title2.bold()` |
| profile badge detail → `ProfileBadgesView` · B | `App/ProfileBadgesView.swift:107` | same |

Pin: `Tests/ContractChecks/test_object_badge_wall_layout.py` sha256 → `c2de7c1d…` (8 tests OK).
Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS
(0 debt, 114 allowed), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.

### Not done (next run)
- none. Scan of the other `.title2.weight(.semibold)` sites: `TicketPassSheet:348` pass code, `TeamComponents:344` invite
  code (monospaced codes) and `PlayKitQuestoViews:330` crossword letter (level A) are not names; kept.

## Continue run 37 (2026-11-28, merged combined-r7 0446d1c4f)

Merge clean. No new coordinator row for this lane (latest: 12:25 AI items → `fix/1128c-*`). Run 36 Not done: none.
Next cross-screen row from the ADA audit §3 **Dates** ("ZH raw `2026-11-06 18:20:00` on the wallet, order, chat and
free-explore screens"): the shared civil-date formatter. MP never shows seconds (`utils/datetime.js`
`formatMinuteDots`, ledger `scene-asset-income-detail/index.js:15` 今天 / 昨天 / M月d日); the app's own zh day-time
shape is `yyyy-MM-dd HH:mm` (`LocaleDisplay.dayTime`).

| Page (MP → native) · level | Line | Before → after |
|---|---|---|
| every `LocaleDisplay.civil` caller (~70: 余额流水 `WalletCommerceViews:641,736,1144` · C, withdrawal history · C, order lifecycle · C, club join / request times · B/C, free-explore visited-on · B, ticket participate date · B, topic sessions · B) | `Core/LocaleDisplay.swift` `civil` + `civilChineseMinutes` | zh `2026-11-06 18:20:00` / `…T18:20:00` → `2026-11-06 18:20`; date-only and other zh text unchanged; en unchanged |

Pin: `Tests/CoreTests/LocaleDisplayTests.swift:47` zh expectation follows (seconds dropped, `T` form, date-only kept).
Display only: every caller renders the result (checked: none feeds it back into a wire value). Call sites that trim
`prefix(16)` by hand (`ClubActivityListContent:132`, `ClubManagedProjectsSection:35`, `SettingsPostGovernanceView:53`)
keep working.

### Batch 2 — one avatar fallback (ADA audit §3 **Avatars**: memoji vs grey glyph vs "S"/"F" monograms)
`CYAvatarView`, `ClubMPAvatar`, `SquareAuthorAvatar` and `SettingsAccountAvatar` already fall back to the MP default
face `/images/d_profile.png` (`MPAsset.AvatarDefault.dProfile`; 38 MP wxml/js uses). `MPAvatar` was the last one
drawing a per-screen initial monogram on a grey disc.

| Page (MP → native) · level | Line | Before → after |
|---|---|---|
| journey landing inviter (72 pt) + circle cards (56 pt) → `JourneyLandingViews:407, 813` · B; journey leaderboard rows (32 pt) → `JourneyReportViews:339` · B | `App/MPParityKit.swift` `MPAvatar` | initial monogram on `.fill.secondary` → MP default face under the remote photo, clipped circle |

`initial:` kept on the API so the 3 callers are unchanged; VoiceOver stays hidden (the name is next to it in every
row). `CYAvatarView` labels `用户头像` / `%@的头像` are catalog keys with en values (checked). `E3Avatar` (seeded art, no
URL, club kit fixtures/cards) is a different object and stays.

### Not done (next run)
- ADA §3 Dates, second half (twin run 37 note): hand-built month-day rows `WalletPointsShortTime`
  (`WalletCommerceViews.swift:1336`) and `WalletIncomeDayText` (`WalletEarningsParity.swift:4`) print `11/6 18:20` / `11/6`
  in en instead of a localized form; route the en path through `LocaleDisplay.monthDayTime` (zh 11月6日 unchanged).

## Continue run 38 (2026-11-28, merged combined-r7 882fca768)

Merge clean. No new coordinator row for this lane (13:15 sweep: mp-mine / mp-activity / mp-club; K11–K16 to Cursor).
Run 37 Not done row worked: **ADA §3 Dates, second half** — hand-built English month-day text.

| Page (MP → native) · level | Line | Before → after |
|---|---|---|
| 积分明细 points rows (`rows.js shortTimeText`) → `App/WalletCommerceViews.swift` `WalletPointsShortTime` · C; invite history latest earn (`ir-earn`) → `App/ProfileInviteHistoryIssueView.swift` · B | `WalletPointsShortTime.text(_:locale:)` | en `11/6 18:20` → `Nov 6, 6:20 PM` (locale template `MMMdjmm`); zh `11月6日 18:20` unchanged; non-date text verbatim |
| 收益明细 income day header (`scene-asset-income-detail/index.js:15`) → `App/WalletEarningsParity.swift` `WalletIncomeDayText` · C | `.monthDay` case | en `11/6` → `Nov 6`; zh `11月6日` unchanged; 今天 / 昨天 unchanged |
| — (shared) | `Core/LocaleDisplay.swift` | new `monthDay(_:locale:)` (zh `M月d日` / en `MMMd`) and `monthDay(month:day:year:hour:minute:locale:)` for server wall-clock parts (fixed UTC, never shifted; nil for an invalid date) |

Test: `Tests/CoreTests/LocaleDisplayTests.swift` `testMonthDayPartsAreLocalizedWithoutShifting` (zh exact, en contains,
Feb 29, invalid date → nil). The `isEnglish:` parameter is gone (the one caller passes the locale); the second caller
(invite card) now reads `\.locale` instead of defaulting to Chinese in English.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency`
PASS (0 debt, 114 allowed), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.

### Not done (next run)
- ADA §3 Dates: 漫游 history run card date `RoamRunCardPresentation.dateShort` (`Core/RoamSubpagePresentation.swift:24`,
  shown by `App/RoamHistoryViews+Port.swift:8`) prints the MP `M/D/YY` (`10/19/25`) in both languages; zh elsewhere
  is `yyyy-MM-dd` / `M月d日`. Route through `LocaleDisplay.day` / `monthDay` and re-pin
  `Tests/CoreTests/RoamSubpageParityTests.swift:17` with a one-line reason (display only).

## Continue run 39 (2026-11-28, merged combined-r7)

Merge clean. No new coordinator row for this lane (latest: 13:15 sweep, K11–K16 to Cursor, B lanes for mp areas).
Run 38 Not done row worked: **漫游 history run card date.** Checked first: the visible card date
(`RoamRunCardDateText`, `RoamSubpageParityViews.swift:58`) is already `.dateTime.month().day().weekday()` in the
locale; `RoamRunCardPresentation.dateShort` (MP `M/D/YY`) only fed the VoiceOver label, so VoiceOver read `10/19/25`
in both languages while the card showed 10月19日 / Oct 19.

| Page (MP → native) · level | Line | Before → after |
|---|---|---|
| `subpackageRoam/history` RunCard aria-label → `App/RoamHistoryViews.swift:109` · B | `App/RoamHistoryViews+Port.swift` `portRunCardAccessibilityLabel(locale:)` | spoken `10/19/25 West Lake, 2.5 km` → zh `10月19日 …` / en `Oct 19 …` via `LocaleDisplay.monthDay` (view `\.locale`) |

`RoamRunCardPresentation.dateShort` stays as the pinned MP projection (`RoamSubpageParityTests:17`, no other caller),
so no test re-pin was needed.

### Batch 2 — one owner role word (ADA audit §3 **Role / level**: "Owner vs Creator")
MP club pages never say 创建者: the owner is 主理人 everywhere (`pages/club/detail/index.wxml:233` Facts 主理人,
`:222`, `:255`; `pages/club/apply`, `create`, `enroll`). The app had 主理人 / Owner on the strip and ops screens
(`club.strip.owner`, `club.ops.owner`) but 创建者 / Creator on the role pill and the roster card.

| Page (MP → native) · level | Line | Before → after |
|---|---|---|
| club detail role pill / members list / action panel / club card (`ClubDetailView:819`, `ClubMembersView:270`, `ClubActionPanel:253`, `ClubComponents:97`) · C | `Resources/Localizable.xcstrings` `club.role.creator` | 创建者 / Creator → 主理人 / Owner |
| club roster card (`ClubRosterCardKit:69,78`) · B | `Resources/DesignR1Club.xcstrings` `r1club.roster.members.roles` (+ generator `tools/build_design_r1_localizations.py:63`) | zh 创建者 %ld → 主理人 %ld (en was already Owner) |

Pin: `Tests/AppUnitTests/DesignR1ClubKitTests.swift:114` zh expectation follows (copy only). Level label: already one
shape (`Lv.N` on Me header `MemberHomeHeader:239` and public profile `SocialPublicProfileView:146`); no "Level 3 ·"
string remains in the catalogs (checked), so nothing to change there.

Gates (both batches): `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new),
`check_design_consistency` PASS (0 debt, 114 allowed), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.

### Not done (next run)
- ADA §3 **Background**: grouped grey on most pushes but white on the stamp album and channel chat. Check the stamp
  album root (`systemGroupedBackground` for a list/grid page) and keep `systemBackground` only for chat bodies;
  consider a checker kind if more than one page differs.

## Continue run 40 (2026-11-28, merged combined-r7)

Merge: one conflict, `r1club.roster.members.roles` (this lane: MP 主理人 / Owner; en-layout `721a8166c`: "Creator: 1 ·
Admins: 1 …" with colons). Kept both intents: zh 主理人 %ld · 管理员 %ld · 成员 %ld, en **Owner: %ld · Admins: %ld ·
Members: %ld**; generator re-run, pin `DesignR1ClubKitTests:114` follows.

Run 39 Not done row (**ADA §3 Background**, stamp album white): already fixed by mp-roam `4a8fd8fe2`
(`NativeStampAlbumView` `.cyGroupedBackground()`); channel chat keeps `systemBackground` (chat body, as the audit asks).
No checker kind: only one page differed. Done.

### ADA §3 **Refresh / paging** — one paging row (P1 fix #12 "replace load buttons with system behaviours")
The MP pages every list on `onReachBottom`; the app had 4 looks for "加载更多" (`.bordered` large capsule, plain list
row, `CYPillButton(.secondary)`, a row with a hand `HStack { Spacer … Spacer }`) and most needed a tap.

| Page (MP → native) · level | Line | Before → after |
|---|---|---|
| — (shared) | `App/DesignSystem/CYLoadMoreRow.swift` (new) | full-width `.borderless` row, `CYBusyLabel` while loading, 44 pt; loads on `.onAppear` when idle; caller keeps its identifier and shows it only while another page exists and no page error is shown (so a failed page never re-fires) |
| `subpackageMember` follow / fans list → `App/ProfileFollowListView.swift:76` · B | `profile.followList.more` | `.bordered` `.large` capsule, tap only → `CYLoadMoreRow("square.loadMore")` |
| `subpackageRoam/history` server records → `App/RoamPassportHistoryView.swift:102` · B | `roam.serverHistory.more` | plain button, tap only → `CYLoadMoreRow`; hidden while `pageError` shows its retry |
| `scene-member-withdraw-history` 提现记录 → `App/WithdrawalHistoryView.swift:44` · C | `withdrawal.history.loadMore` | plain button + `.frame(minHeight: 44)` → `CYLoadMoreRow("wallet.loadMore")` (MP 加载更多 kept as the VoiceOver button) |
| 漫游 history (MP gap) → `App/MPGap/PlayRoam/NearbyAndHistoryGapViews.swift:175` · B | `common.loadMore` | hand `HStack { Spacer; CYBusyLabel; Spacer }` button → `CYLoadMoreRow(isLoading:action:)` |

New checker kind **manual paging** (`tools/check_design_consistency.py`): a `Button` titled with a catalog key whose en
value starts "Load more" / "Load earlier" / "Show more" and no `.onAppear` / `.task` / `CYLoadMoreRow` within the
next lines. 39 existing hits baselined as debt (34 files; new ones fail). Self-test: each of the three pre-fix files
above fails the kind (`ProfileFollowListView`, `RoamPassportHistoryView`, `WithdrawalHistoryView`).

Left on purpose this run: `TopicBrowserView`, `ActivityBrowserView`, `NativeStampAlbumView` (UI tests
`TopicFlowTests:21,50,64`, `ActivityFlowTests:91`, `RoamExperienceFlowTests:63` tap the button and assert it then
disappears; auto-loading changes that contract, so those need the tests updated together).

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency`
PASS (0 debt besides 39 manual paging baselined, 114 allowed), `contract_ratchet --check` 46 failing, baseline 46, **new 0**.

### Not done (next run)
- manual paging debt (39): convert the player list pages next — `RoamCreatedStampView:137`, `RoamReceivedStampSectionView:140`,
  `NonCashRewardViews:77`, `SocialRoamMounts:310`, `RoamPassportPrivateToolsViews:548,694`, `RoamPassportToolsViews:281`;
  then Topic / Activity / stamp album with their UI tests (tap → wait for the next row instead).

## Continue run 41 (2026-11-28, merged combined-r7)

Merge: one conflict again on `r1club.roster.members.roles` en; combined-r7 settled on **Owner %ld · Admins %ld ·
Members %ld** (no colons). Took the integration side (catalog, generator, pin `DesignR1ClubKitTests:114`) so the two
lanes stop flipping it; zh 主理人 is unchanged on both sides. No new coordinator row for this lane (latest: 13:55 B lanes).

Run 40 Not done row worked: **manual paging debt**, player list pages without a host test on the tap.

| Page (MP → native) · level | Line | Before → after |
|---|---|---|
| `subpackageRoam` stamp album 收到的邮票 (`onReachBottom`) → `App/RoamReceivedStampSectionView.swift:139` · B | `roam.receivedStamp.loadMore` | `.bordered` button, tap only → `CYLoadMoreRow("roam.experience.loadMore")`; now also hidden while `model.error` shows its retry (no re-fire loop) |
| 我的奖励 non-cash rewards (`subpackageMember` reward list) → `App/NonCashRewardViews.swift:77` · C | `rewards.loadMore` | `CYPillButton(.secondary)` → `CYLoadMoreRow("accountCollection.loadMore")` (already hidden while `moreIssue` shows) |
| 地图搜索 unified results (`pages/roam` search, `onReachBottom`) → `App/SocialRoamMounts.swift:309` · C | `searchMap.unified.more` | plain list button + `.disabled(loading)` → `CYLoadMoreRow(isLoading: loading)`; hidden while `failed` shows 重试 |

Checker: manual paging 39 → **36** baselined (`--update`, ratchet down only).

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency`
PASS (manual paging 36 baselined, 114 allowed), `contract_ratchet --check` 46 failing, baseline 46, **new 0**.

Left on purpose: `RoamCreatedStampView:137` is a lookup for one stamp, not a list (copy "Read the next page or browse
your album" offers a choice), so the explicit button stays. Capsule / goals / anniversary
(`RoamPassportPrivateToolsViews:548,694`, `RoamPassportToolsViews:281`) have host tests that tap the button and assert
it then disappears (`RoamPrivateReadDenialHostTests:13,40`, `RoamAnniversaryReadIntentTests:98,110`); convert them with
those tests.

### Not done (next run)
- manual paging debt (36): capsule / goals / anniversary with their host tests (tap → the row's `.onAppear` loads; on
  a denied page the row must stay hidden); then Topic / Activity / stamp album with their UI tests.

## Continue run 42 (2026-11-28, merged combined-r7)

Merge clean (2 files). No new coordinator row for this lane (latest: 15:06 Cursor K20–K31).

Run 41 Not done row (capsule / goals / anniversary): **still deferred, not dropped.** Their host tests count the exact
read cursors after a tap (`RoamPrivateReadDenialHostTests:13,40-44` expects `[nil, "22", "22"]`,
`RoamAnniversaryReadIntentTests:98-111` expects 2 cursors); an auto-loading row fires a read as soon as the first page
renders, so the cursor arrays change and the 403 is injected too late. That rewrite needs a simulator run to check the
timing, and this lane cannot run Swift. Took the next player lists with **no** test pinned on the tap instead:

| Page (MP → native) · level | Line | Before → after |
|---|---|---|
| 地图搜索 city mode, activity results (`pages/roam` search, `onReachBottom`) → `App/SearchMapExplorerView.swift:525` · B | `mapPagination.more` | `.bordered` capsule, tap only → `CYLoadMoreRow("mapPagination.more")`, same `.disabled(loading || refresh.isLoading || !reader.isConfigured)` (pinned by `test_search_map_refresh`). `startLoadMore()` also guards mode / loading / refresh / configuration and the failure branch replaces the row with 重试, so a failed page never re-fires. Hash pin in `test_global_search_category_recovery.py` re-pinned with a one-line reason (presentation only). |
| 消息 inbox conversation list (`pages/message` list, client-side window of 30) → `App/MessagingHomeView.swift:117` · B | `messaging.list.more` | hand `.borderless` + `.frame(maxWidth:)` button → `CYLoadMoreRow("messaging.moreConversations")` (same 44 pt row, now grows the window when it scrolls into view). |

Checker: manual paging 36 → **34** baselined (`--update`, ratchet down only).

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency`
PASS (manual paging 34 baselined, 114 allowed), `contract_ratchet --check` 46 failing, baseline 46, **new 0**.

### Not done (next run)
- manual paging debt (34). No-test candidates next: `SquareWorkspaceView:172` (`squareWorkspace.more`, inside a
  `run {}` busy wrapper; check it cannot loop on error), `CreatorMaintenanceViews:175,208`. Then capsule / goals /
  anniversary and Topic / Activity / stamp album with their tests (needs a simulator run; leave for a lane that has one).

## Continue run 43 (2026-11-28, merged combined-r7)

Merge: one conflict in the hash pin `test_global_search_category_recovery.py` (this lane re-pinned
`SearchMapExplorerView` for `CYLoadMoreRow`; mp-home re-pinned `SearchMapService` for the guest club list). Kept both
reason lines and recomputed every digest from the merged files (test passes). No new coordinator row for this lane
(latest: 15:50 sweep, mp-roam / mp-home rows).

Run 42 Not done row worked (no-test candidates):

| Page (MP → native) · level | Line | Before → after |
|---|---|---|
| 广场 composer workspace, server drafts (`subpackageSquare` drafts list) → `App/SquareWorkspaceView.swift:172` · C | `squareWorkspace.more` | plain `Button` inside `run {}` → `CYLoadMoreRow("squareWorkspace.more", isLoading: coordinator.busy)`. Busy guard: the row skips its auto-load while any workspace write/read is running (the coordinator would throw `.pending` and raise the issue alert); a failed page raises the alert once, the row stays and only fires again on tap or re-appear. |
| Creator maintenance feedback + tickets (U08-03 workbench) → `App/CreatorMaintenanceViews.swift:174,207` · C | `creatorStudio.more` | plain `Button` → `CYLoadMoreRow("creatorStudio.more", isLoading: …)`; model gained `feedbackLoadingMore` / `ticketsLoadingMore` guards so the appear-load and a tap never fetch the same cursor twice. |

| Club channel audit log (club admin, `d7` governance) → `App/NativeChannelAuditEntry.swift:63` · C | `d7.channelAudit.loadMore` | plain `Button` → `CYLoadMoreRow`; also hidden while the `.unavailable` retry view shows (the flow clears `hasMore` on failure too, so no re-fire). `canLoadMore` is false while `busy`, so the row leaves during a read and can only fire once per page. |
| Club channel moderation history → `App/NativeChannelModerationEntry.swift:112` · C | `d7.channelModeration.loadMore` | plain `Button` → `CYLoadMoreRow`; `canReadMore` is false while `busy` and a failed read clears `more` (`NativeChannelModerationFlow.swift:121`), so a failed page never re-fires. |

Checker: manual paging → **29** baselined (`--update`, ratchet down only).

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency`
PASS (manual paging 29 baselined, 114 allowed), `contract_ratchet --check` 46 failing, baseline 46, **new 0**.

### Not done (next run)
- manual paging debt (29): capsule / goals / anniversary (`RoamPassportPrivateToolsViews`, `RoamPassportToolsViews`)
  and Topic / Activity / stamp album need their host/UI tests rewritten with a simulator run (tap → wait for the next
  row); leave for a lane that can run Swift. Also checked and left this run: favorites topics/posts
  (`AccountCollectionFavoritesView:144,356`, tapped by `AccountCollectionFlowTests:53,68`,
  `AccountSavedPostCollectionFlowTests:78`, `FavoritesEndOfListFlowTests:14`); post / square governance
  (`SettingsPostGovernanceView:150`, `SquareGovernanceViews:118,135`) grow `pages` and reload the whole snapshot through
  a loading phase, so an appear-load would reset scroll each page; they need an append-only page read first.
  Next no-test candidates: `NativeChannelMentionEntry:31`, `NativeChannelRoleEntry:83`, `NativeFriendChannel*` invite lists (check each flow clears its more-flag on failure). `TemplateAuthoringMineView:281` is pinned by ~10 contract tests (mp-publish); leave it.

## Continue run 44 (2026-11-28, merged combined-r7)

Merge clean. No new coordinator row for this lane (latest: 15:50 sweep, mp-roam / mp-home). No K50 `lane-layout`
rows posted yet (`docs/release/receipts/cursor-k50-p*.md` absent on every branch).

Run 43 Not done row worked (no-test candidates; each flow checked: the more-flag is false while busy and a failed
read clears it, so an appearing row can never re-fire):

| Page (MP → native) · level | Line | Before → after |
|---|---|---|
| Club channel @mention picker, members (`d7` channel) → `App/NativeChannelMentionEntry.swift:31` · C | `d7.channelMention.loadMore` | plain `Button` → `CYLoadMoreRow(isLoading: source.busy)`; `canReadMore` needs `!busy`, failure clears `more` (`Core/NativeChannelMentionTargets.swift:79`) |
| Club channel roles, member list → `App/NativeChannelRoleEntry.swift:83` · C | `d7.channelRoles.loadMore` | plain `Button` → `CYLoadMoreRow`; `canReadMoreMembers` needs `!memberBusy`, failure clears `memberMore` (`Core/NativeChannelRoleFlow.swift:62`) |
| Friend channel invites, mine → `App/NativeFriendChannelInviteEntry.swift:98` · C | `d7.friendInvite.loadMore` | plain `Button` → `CYLoadMoreRow(isLoading: flow.busy)`; failure resets `mineCursor` to "0" so `canMore` is false |
| Friend channel invite source list → `App/NativeFriendChannelSourceEntry.swift:105` · C | `d7.friendInvite.loadMore` | plain `Button` → `CYLoadMoreRow(isLoading: source.busy)`; failure clears `more` (`Core/NativeFriendChannelSourceFlow.swift:103`) |

Checker: manual paging 29 → **25** baselined (`--update`, ratchet down only).

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency`
PASS (manual paging 25 baselined, 114 allowed), `contract_ratchet --check` 46 failing, baseline 46, **new 0**.

### Not done (next run)
- manual paging debt (25): next no-test candidates `NativeChannelChainView`, `NativeChannelMessageContextView`,
  `MessagingHistoryView`, `NativeNotificationDeliveryLogView`, `CooperationContextualViews`,
  `MapPublicLayerSectionView`, `PlayThemeRecordsView` (check each for tests on the tap and that failure clears the
  more-flag). Capsule / goals / anniversary, Topic / Activity / stamp album, favorites, post / square governance and
  `TemplateAuthoringMineView` stay as listed in run 43 (tests or append-only reads first).

## Continue run 45 (2026-11-28, merged combined-r7)

Merge clean. No new coordinator row for this lane; no K50 `lane-layout` rows posted (`cursor-k50-p*.md` absent).

Run 44 Not done row worked:

| Page (MP → native) · level | Line | Before → after |
|---|---|---|
| Club channel 接龙 (chain) entries → `App/NativeChannelChainView.swift:107` · C | `d7.chain.showMore` | plain `Button` → `CYLoadMoreRow(isLoading: flow.busy)`, still disabled during a review; `read(more:)` guards `!busy` / `review == nil`, failure clears `page` so `hasMore` row goes away (`Core/NativeChannelChain.swift:318,344`) |
| Theme play records → `App/PlayThemeRecordsView.swift:23` · B | `playx.themeRecords.more` | plain `Button` → `CYLoadMoreRow(isLoading: model.busy)` while no error; on `.historyFailed` the explicit 重新加载 button stays (same identifier, so `PlayThemeRecordsFlowTests.testEmptyAndFailureStates` holds) — an error never auto-retries |
| Notification delivery log → `App/NativeNotificationDeliveryLogView.swift:48` · C | `d7.deliveryLog.next` | **kept**: "next" *replaces* the page (`read` resets `storedPage`, no append), so an auto-load on appear would chain through every page on a short list. Stays a manual "Next page" button; baselined on purpose |

Checker: manual paging 25 → **23** baselined (`--update`, ratchet down only).

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS (manual paging 23 baselined, 114 allowed), `contract_ratchet --check` 46 failing, baseline 46, **new 0**.

Further candidates checked (no code change; each stays a manual button on purpose):
- `App/NativeChannelMessageContextView.swift:44` 更早/更晚: re-anchors the context on a new message (no append), so an auto-load would jump the reader.
- `App/MapPublicLayerSectionView.swift:270` 下一页: rows do append, but the section is a non-lazy `VStack` inside `SearchMapExplorerView`, so `.onAppear` fires at once and would chain every page. Needs a lazy container first (search lane's page).
- `App/MessagingHistoryView.swift:330` 更早消息: three UI tests tap `messaging.history.earlier` (`ReferenceChatTaskFlowTests:105`, `ModuleFlowTests:291`, `IntegratedNativeAcceptanceFlowTests:378`); tests-first, like run 43's list.
- `App/CooperationContextualViews.swift` 215/386: merchant cooperation pages — out of scope.

### Not done (next run)
- manual paging debt (23): every remaining site is now either intentional (replace/re-anchor paging, non-lazy
  container, merchant) or has UI tests on the tap. Next run: move the intentional ones to `allowed` with reasons in the
  baseline, then pick the next design-system scan for player screens.

## Continue run 46 (2026-11-28, merged combined-r7 45264c9bf)

Merge: fast-forward. No new coordinator row for this lane (latest: 17:30 sweep, mp-states / mp-nav); no K50
`lane-layout` rows posted (`cursor-k50-p*.md` absent on combined-r7).

Run 45 Not done row worked: **intentional manual paging → `allowed` with reasons** (baseline only, no Swift change).

| Page · level | Site | Reason now in the baseline |
|---|---|---|
| Notification delivery log · C | `App/NativeNotificationDeliveryLogView.swift:48` | replace paging (Next page drops the previous rows) — auto-load would chain every page |
| Club channel message context · C | `App/NativeChannelMessageContextView.swift:44` | 更早/更晚 re-anchor the context on a new message — auto-load would jump the reader |
| Search map public layer · B | `App/MapPublicLayerSectionView.swift:270` | non-lazy `VStack` host in `SearchMapExplorerView` — the row would fire at once; until the host is lazy |
| Merchant cooperation lists | `App/CooperationContextualViews.swift:215,386` | merchant, out of scope |

Checker: manual paging 23 → **18** baselined (all remaining sites have UI/host tests on the tap or need an
append-only read first — the run 43 list), 119 allowed.

### Batch 2 — one rating / starred hue (ADA audit §3 **Accent colours**)

The same concept drew in two hues: the starred-friend mark was yellow on 好友主页 and orange in the friend directory;
review stars were orange (activity reviews, bundle reviews) but yellow on the 漫游 place card. New token
`CYColor.ratingStar` (system orange, the majority and readable on light grouped backgrounds, where yellow is not);
first-place / medal glyphs use the existing `CYColor.medalGold`.

| Page (MP → native) · level | Site | Before → after |
|---|---|---|
| activity 评价 list (`pages/activity` comments) → `App/ActivityReviewsSection.swift:86` · B | 5-star row | `.orange` → `CYColor.ratingStar` |
| bundle reviews → `App/BundleReviewListView.swift:42` · B | rating label | `.orange` → `CYColor.ratingStar` |
| 漫游 map place card → `App/NativeR2/MapHome/RoamMapHomePlaceCard.swift:44` · A | place rating | `.yellow` → `CYColor.ratingStar` |
| friend home (starred) → `App/NativeFriendHomeView.swift:386` · B | starred mark | `.yellow` → `CYColor.ratingStar` |
| friend directory (starred) → `App/NativeFriendDirectoryView.swift:90` · C | starred mark | `.orange` → `CYColor.ratingStar` |
| play companion board, first place → `App/MPGap/PlayRoam/PlayCompanionBoardView.swift:76` · B | leader star | `.yellow` → `CYColor.medalGold` |
| 漫游 finish report medals → `App/RoamFinishReportView.swift:231` · A | medal glyph | `Color.yellow` → `CYColor.medalGold` |

New checker kind **rating hue**: a `star.fill` image with a raw `.yellow` / `.orange` foreground or tint within 6
lines, outside App/DesignSystem. Baseline 0; allowed: the 谢谢 thanks-sheet celebration star
(`JourneyReportViews.swift:1029`). Self-test: the five pre-fix files each fail (`rating hue 1 > baseline 0`).

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency`
PASS (manual paging 18, rating hue 0, 120 allowed), `contract_ratchet --check` 46 failing, baseline 46, **new 0**.

### For the coordinator — two rules for a state's Retry
- Sweep 15:50 (mp-home, applied in `HomeFeedView.swift:479`): the offline page's Retry → `.borderedProminent`.
- ADA audit `d2-home-offline` row: Retry → `.bordered` `.controlSize(.regular)` "so it matches other empty states".
- The shared kit (`CYContentState` failed/offline, `CYErrorState`, `CYErrorStateView`) and ~175 page-level
  `ContentUnavailableView` actions use `.bordered`. Home is now the one prominent Retry. I left both as they are (no
  kit flip against the audit). Please pick one; if prominent wins, this lane flips the three kit sites in one commit
  and adds a checker kind for page-level `.bordered` retries.

### Not done (next run)
- manual paging debt (18): tests-first sites only (run 43 list); leave for a lane that can run Swift.
- Next ADA §3 rows in this lane's area: **Accent colours** beyond stars (role/PRO chips are mp-mine's Me header);
  **Section headers** for List pages outside the `header font` kind (icon + title3 headers in Form sections).

## Continue run 47 (2026-11-28, merged combined-r7)

Merge clean. No new coordinator row for this lane (latest: 17:30 sweep, mp-states / mp-nav); no K50 `lane-layout`
rows on combined-r7. The coordinator has not yet answered the run 46 Retry question (kept as is).

Run 46 Not done row (**Section headers** in Form sections): re-scanned. `Section(header: X)` argument headers (13) are
all plain `Text`; `header: { … }` closures with an icon (9 hits) are rows, not headers; the two `.title2/.title3` first
rows (club create intro, free-explore ending letter) are the MP page's intro text, not section headers. No change.

### Batch 1 — one status hue (ADA audit §3 **Accent colours**, beyond stars)

The same done / warning / failed glyph drew in two hues: raw system `.green` / `.orange` / `.red` on 35 player pages,
`CYColor.successText` / `warningText` / `dangerText` (≈700 sites) everywhere else. 55 glyph sites in 35 files now use
the semantic token: `checkmark…` green → `successText`, `exclamationmark…` orange → `warningText`, `exclamationmark…` /
`xmark…` red → `dangerText`. Pages (level): compliance status / review warning (C), activity cancelled + sold out (B),
host cancel done (C), bank withdrawal (C), bundle transfer claim (C), club AI design + feedback (B), club enrollment
(B), club tab parity (B), coupon code list (C), template browser (B), bundle launch (B), IM card / row actions (C),
invoice (C), member attributes / template detail (B), channel management + pins (C), official event missions (B), pass
market / membership (B), privacy consent (C), badges (B), follow list (C), invite history (C), participants (C),
project edit forms (C), square feed / delete / video (B), team orient board / reform (B), template preview pager (B),
ticket pass (B), workshop licences (C).

Not changed: games, story, maps (effect surfaces keep their HUD colours: `NativeFreeExploreMapView`,
`PlayExperienceView`, `NativeR2/Games`); the merchant cooperation invite (allowed with reason); toggle `.tint(.green)`
and destructive `.tint(.red)` buttons (system control colours, a separate row).

New checker kind **status hue**: a `checkmark…` / `exclamationmark…` / `xmark…` symbol with a raw green / orange / red
foreground on the same line, outside App/DesignSystem and the effect surfaces. Baseline 0; allowed 1 (merchant
cooperation invite). Before the fix `--list` reported every site above plus `OfficialEventDetailView:447`
(`Color.green`) and `PrivacyProtectionView:89-90`, fixed in the same commit.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency`
PASS (status hue 0, manual paging 18, 121 allowed), `contract_ratchet --check` 46 failing, baseline 46, **new 0**.

### Not done (next run)
- manual paging debt (18): tests-first sites only (run 43 list); leave for a lane that can run Swift.
- **Accent colours, next:** raw `.tint(.green)` on Toggles (roam share / live consent / poster consent / director
  leaderboard, 7 sites) vs the default tint elsewhere; raw `.foregroundStyle(.red)` footnote error text (≈15 sites:
  club governance form, team pool hint, account publish mounts) → `CYColor.dangerText`.

## Continue run 48 (2026-11-28, merged combined-r7)

Merge clean. No new coordinator row for this lane (latest: 18:30 sweep, mp-journey / mp-club); no K50 `lane-layout`
rows for this lane. Retry question from run 46 still open (kept as is).

### Batch 1 — one error-text hue (run 47 Not done row; ADA audit §3 **Accent colours**)

Inline save-failed / validation / upload-failure copy drew in raw system `.red` on 14 pages and in
`CYColor.dangerText` everywhere else. 17 sites now use the token (one warning-orange label on the same row of the
organizer console → `CYColor.warningText`).

| Page (MP → native) · level | Site | Before → after |
|---|---|---|
| club customer detail / governance forms → `App/ClubGovernanceCommandForm.swift:400,429,448,918` · C | save failed, reason required | `.red` → `dangerText` |
| club notify draft → `App/ClubOpsNotifySections.swift:37` · C | draft issue | `.red` → `dangerText` |
| account publish image upload → `App/MPGap/AccountPublish/AccountPublishR10Mounts.swift:81`, `R11Mounts.swift:38`, `AccountPublishGapViews.swift:240` · C | upload failed / command notice | `.red` → `dangerText` |
| workshop mod upgrade → `App/WorkshopModUpgradeSheetView.swift:31,139` · C | manifest / error notice | `.red` → `dangerText` |
| team pool hint → `App/TeamPoolHintSection.swift:119,178` · B | timer expired / failed | `.red` → `dangerText` |
| official inbox action → `App/OfficialActionViews.swift:260` · C | action failed | `.red` → `dangerText` |
| template authoring intro → `App/TemplateAuthoringIntroExperience.swift:152` · B | load failed | `.red` → `dangerText` |
| project schedule edit → `App/ProjectEditFlowParity.swift:36` · C | end before start | `.red` → `dangerText` |
| order lifecycle refund lock → `App/CommerceOrderLifecycleSectionView.swift:50` · C | lock glyph | `.red` → `dangerText` |
| organizer console result → `App/OfficialOrganizerConsoleView.swift:297,300` · C | pending / rejected | `.orange`/`.red` → `warningText`/`dangerText` |
| square deletion consequences → `App/SquareDeletionViews.swift:68` · C | consequence glyphs | `.red` → `dangerText` |

Not changed: destructive buttons (`NearbyTeamViews:739`, `TeamComponents:321`, club ban, invoice trash) keep the
system red of a destructive control; diagnostics screens; the 收藏 heart (`SearchMapDetailViews:32`).

New checker kind **error text hue**: a raw `.red` foreground on styled text (a `.font(` on the line or within 3 lines
above), outside App/DesignSystem and the effect surfaces. Baseline 0. Self-test: with the App changes stashed the
checker fails (`error text hue 4 > baseline 0` in ClubGovernanceCommandForm, 25 listed hits in all).

Re-pin (colour only): `Tests/ContractChecks/test_workshop_paid_reentry_closure.py` whole-file hash of
`WorkshopModUpgradeSheetView.swift`, reason line added.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency`
PASS (error text hue 0, manual paging 18, 121 allowed), `contract_ratchet --check` 46 failing, baseline 46, **new 0**.

### Batch 2 — one warning hue (ADA audit §3 **Accent colours**)

Pending / locked / offline / at-risk glyphs and notes drew in raw system `.orange` on 28 pages and in
`CYColor.warningText` everywhere else. 33 sites in 28 files → `CYColor.warningText`; the 广场 "已通关 / Cleared"
trophy (2 sites, `SquareCloudFeedViews.swift:119,166`) → `CYColor.medalGold`, the achievement hue used by medals.

Pages (level): orient score appeal pending (B), square report locked (C), search map offline banner (B), club topic
director unverified (C), discovery template access retry / staff read-only (B), club payout receiver notices (C),
friend metadata + removal glyphs (C), club gap window warning (C), invoice pending (C, 2 files), club roster window
closed + inline roster (C), club settlement unverified (C), workshop mod removed (C), channel management pending (C),
bundle wallet expired (B), official private paused (B), club channel messaging guards (B), ticket wallet refunding
tag (B), settings post governance notice + pending (C), order lifecycle notice + bind refusal (C), compliance pending
(C), club join-notify warning (C), account deregistration impact (C), organizer console risks (C), topic publication
sync (C), club public activity removed (B).

Not changed: effect surfaces (games, story, maps, pay, celebration files keep their HUD colours); merchant and
diagnostics screens (outside the player scan).

New checker kind **warning hue**: any raw `.orange` foreground outside App/DesignSystem and the effect surfaces (a line
already counted as `status hue` is not counted twice). Baseline 0, allowed 0. Self-test: with the App changes stashed
`--list` reports the sites above.

Re-pin (colour only, same test as batch 1): `test_workshop_paid_reentry_closure.py` whole-file hash, reason updated.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency`
PASS (warning hue 0, error text hue 0, manual paging 18, 121 allowed), `contract_ratchet --check` 46 failing,
baseline 46, **new 0**.

### Not done (next run)
- manual paging debt (18): tests-first sites only (run 43 list); leave for a lane that can run Swift.
- **Accent colours, next:** raw `.tint(.green)` on Toggles (roam share / live consent / poster consent / director
  leaderboard / club management, ~9 sites) vs the default tint elsewhere — check each MP switch colour first
  (`switch color=`) before choosing one rule; raw `.green` success foregrounds without a checkmark glyph.

## Continue run 49 (2026-11-28, merged combined-r7)

Merge clean. No new coordinator row for this lane (latest: 18:30 sweep, mp-club / mp-journey). The twin run's batch 2
(warning hue) landed first; this run's duplicate of it was dropped and only the non-overlapping work kept.

### Batch 1 — one success / info hue (run 48 Not done row: "raw `.green` success foregrounds without a checkmark")

| Page · level | Site | Before → after |
|---|---|---|
| workshop mod upgrade added / saved · C | `App/WorkshopModUpgradeSheetView.swift:68,132` | `.green` → `successText` |
| club original recovery restored · C | `App/ClubActionOriginalRecoveryView.swift:50` | `.green` → `successText` |
| coupon redeemed · C | `App/CouponCodeView.swift:198` | `.green` → `successText` |
| 漫游 POI check-in result · B | `App/RoamPOIActions.swift:316` | `.green` → `successText` |
| ticket wallet timer / starts on / upcoming tags · B | `App/TicketWalletView.swift:474,479,482` | `.blue` → `infoText` |
| team meeting time-zone note · B | `App/TeamMeetingHandshakeSectionView.swift:78` | `.blue` → `infoText` |

Not changed: `.teal` header glyphs on release-checklist section views (5 unmounted, 1 inside the internal
`ReformWorldHostWorkbenchView`; not player surfaces); effect surfaces (`PlayExperienceView`, `RoamStampCameraView`,
`JourneyReportViews`); merchant cooperation invite (allowed).

New checker kind **semantic hue**: a raw `.green` / `.blue` foreground outside App/DesignSystem and the effect surfaces
(a `status hue` line is not double counted). Baseline 0, nothing allowed. Self-test: with the App changes stashed the
checker fails at the sites above.

Re-pin (colour only): `test_workshop_paid_reentry_closure.py` whole-file hash, reason line added.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency`
PASS (semantic hue 0, warning hue 0, manual paging 18, 121 allowed), `contract_ratchet --check` 46 failing, baseline
46, **new 0**.

### Toggle colour — checked against the MP first (run 48 Not done row): **not changed, design decision needed**
MP `components/cy/switch/index.js:1-7` + `style/tokens.wxss:484-490`: one shared `cy-switch`, and since the owner's
2026-08-05 ruling (规范真源 §3.3) **every switch is green** (`--cy-comp-switch-on`, a track green darker than the
status-success text green). The MP gate `tests/unit/ds-规范真源-gate.test.js:42-44` bans raw `<switch>` because pages
had drifted to purple / ink-blue / iOS green. In the app, 7 Toggles set `.tint(.green)` (roam share ×2, roam reduce
motion, poster consent, live presence consent, director leaderboard, shared-plan accept) and the other ~217 inherit
the root `.tint(CYColor.brand)` (`QuestifyApp.swift:168`). So the 7 green ones match the MP and iOS Settings; the
majority do not. A first attempt this run removed the 7 overrides (brand everywhere); reverted before push because it
moves away from the MP rule.

### Not done (next run)
- manual paging debt (18): tests-first sites only (run 43 list); leave for a lane that can run Swift.
- **One switch colour = MP green:** add a design-system `CYSwitchToggleStyle` (or a `cySwitch()` modifier applying
  `.toggleStyle(.switch).tint(CYColor.switchOn)`, new token = MP `--cy-comp-switch-on` #0E9E73 (`tokens.wxss:498`), light + dark), apply it to all
  ~224 player Toggles, then add a checker kind for a Toggle without it. Needs a simulator look (track contrast in dark
  mode); coordinator / owner to confirm green over brand before the sweep.
- **Accent colours, next:** raw `.purple` / `.pink` / `.yellow` / `.teal` foregrounds on player pages (scan; map to
  tokens or allow with a reason when they are art).

## Continue run 50 (2026-11-28, merged combined-r7)

Merge clean. No new coordinator row for this lane (latest: 18:30 sweep, mp-journey / mp-club); no K50 `lane-layout`
rows for this lane. Run 49 Not done: the MP-green switch row waits for the coordinator / owner (unchanged); took the
"Accent colours, next" row.

### Batch 1 — hue kinds read ternaries; one brand accent (ADA audit §3 **Accent colours**, OWNER RULE 3)

The run 47–49 hue kinds only matched `.foregroundStyle(.green)`; the same raw hue inside a ternary
(`.foregroundStyle(ok ? Color.green : .red)`) slipped through. All hue kinds now read ternary branches, which surfaced
86 lines in 54 files (ready / not-ready rows, live / done marks, in / out amounts); each branch now uses the token
(`.green` → `successText`, `.red` → `dangerText`, `.orange` → `warningText`, `.blue` → `infoText`; `.secondary`
branches unchanged). Levels: release-readiness section views (C, internal), club action panel / settlement / payout /
badge management / director team / invitation feedback / activity list (C), wallet in/out amount (C), verification
code timer (C), ticket wallet cleared seal (B), team live mark (B), official event detail (B), member home header (B),
badges (B), friend directory (C), blacklist (C), channel management / check-in (C), order meeting point (C).

| Page · level | Site | Before → after |
|---|---|---|
| character sheet attribute stars · B | `App/CharacterSheetDetailView.swift:176` | `Color.yellow` → `CYColor.ratingStar` (one rating hue) |
| journey settle 评分 stars · B | `App/JourneyReportViews.swift:1196` | `Color.yellow` → `CYColor.ratingStar` (file is allowed for the 谢谢 celebration star only) |
| growth leaderboard podium ring + crown · B | `App/GrowthLeaderboardView.swift:308` | `.yellow / .gray / .brown` → `CYColor.medalGold / medalSilver / medalBronze` |
| member score status chip · C | `App/MemberScoreAppealListView.swift` `MemberScoreChipChrome` | private tone → colour switch (green / orange / red / blue / indigo) deleted; reads `CYStatusChip.systemStyle(for:)`, the same colours as every `CYStatusChip` |
| 8 release-readiness section headers · C (internal) | `*SectionView.swift` header glyphs, `RoamAndExplorationParitySectionView:260`, `MiniProgramVsNativeSupersetClassifierSectionView:234` | `.teal` → `CYColor.brand`; `.teal : .red` → `successText : dangerText` |

Not changed: Settings icon squares (`SettingsView` `.pink` / `.indigo` / `.teal`, the iOS Settings pattern); 漫游
intro row symbol spines (per-row Settings-style tint); cast colour palette swatches (user data); map / game / motion
palettes (effect surfaces).

New checker kind **accent hue**: a raw `.purple` / `.pink` / `.yellow` / `.teal` / `.indigo` / `.mint` / `.cyan` /
`.brown` foreground (incl. ternary branches) outside App/DesignSystem and the effect surfaces. Baseline 0, nothing
allowed. `rating hue` also reads ternaries now (the character-sheet star was missed). Self-test: before the App
changes the widened checker failed with the 120 hits fixed above.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency`
PASS (accent hue 0, semantic / warning / error / status / rating hue 0, manual paging 18, 121 allowed),
`contract_ratchet --check` 46 failing, baseline 46, **new 0**.

### For other lanes
- **a11y-dt:** club channel roster swipe action 举报 / Report uses `.tint(.yellow)` with a white label
  (`App/ClubChannelMessagingView.swift:1197`), about 1.5:1 contrast; 拉黑 uses `.orange`. Pick swipe tints with ≥ 3:1
  for the label (e.g. `.orange` for Report, `.gray` / `.indigo` for Block).

### Not done (next run)
- manual paging debt (18): tests-first sites only (run 43 list); leave for a lane that can run Swift.
- **One switch colour = MP green** (run 49 row): waiting on the coordinator / owner (green over brand).
- **`CYStatusChip.systemStyle`** renders system green / orange / red while the status tokens (`successText` …) render
  the palette hues: two sets of status colours inside the design system itself. Decide one (palette tokens match the
  MP) and update the chip + its token tests together.

## Continue run 51 (2026-11-28, merged combined-r7)

Merge clean. No new coordinator row for this lane (latest: 18:30 sweep, mp-journey / mp-club); no K50 `lane-layout`
rows for this lane. Took the run 50 Not done row **`CYStatusChip.systemStyle`** (two status palettes inside the design
system). Decision: the palette tokens win (they are the MP `--cy-color-success` … tokens and what every page now uses
since runs 47–50).

### Batch 1 — one status palette inside App/DesignSystem

| Component (used on) | Site | Before → after |
|---|---|---|
| `CYStatusChip` (every status word: orders, tickets, appeals, invoices, club roster …) | `App/DesignSystem/CYStatusChip.swift` `systemStyle(for:)` | system `green / orange / red / blue / indigo` → `CYColor.successText / warningText / dangerText / infoText / rareFg` (rare = readable amber `#96610A` light, matching the `.rare` badge family instead of indigo) |
| `MemberScoreChipChrome` (score appeals) | reads `CYStatusChip.systemStyle` | follows the chip automatically |
| `CYListRow` danger tone (sign out, delete rows) | `App/DesignSystem/CYListRow.swift:170` | `Color.red` → `CYColor.dangerText` |
| `CYField` error footer | `App/DesignSystem/CYField.swift:166` | `Color.red` → `CYColor.dangerText` |
| image load-failed caption | `App/DesignSystem/CYBusinessComponents.swift:851` | `Color.red` → `CYColor.dangerText` |
| destructive prominent button (`CYDesignComponents` role destructive, `CYConfirmSheet` destructive confirm) | `CYDesignComponents.swift:320`, `CYConfirmSheet.swift:88` | `.tint(.red)` → `.tint(CYColor.actionDangerBg)` (MP `--cy-color-action-danger-bg`) |

Kept: `CYCountBadge` system red (the iOS unread-badge look); `CYColor.ratingStar` = system orange (run 50 decision).

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency`
PASS (all hue kinds 0, manual paging 18, 121 allowed), `contract_ratchet --check` 46 failing, baseline 46, **new 0**.

### Not done (next run)
- manual paging debt (18): tests-first sites only (run 43 list); leave for a lane that can run Swift.
- **One switch colour = MP green** (run 49 row): waiting on the coordinator / owner (green over brand).
- Simulator look for the chip hues in dark mode (palette `success` / `warning` dark values) at the next sweep.

## Continue run 52 (2026-11-28, merged combined-r7 b7285f659)

Fast-forward merge. No new coordinator row for this lane (latest: 18:30 sweep; K60 posted 20:00, no
`cursor-k60-a*.md` receipts yet, so no `lane-layout` rows). Run 51 Not done rows are all blocked (manual paging needs
a Swift compiler; switch colour waits on the owner; chip hues wait on the next sweep). Next scan in the area:
**one card pattern, elevation** (OWNER RULE 2 "one list/card pattern"; OWNER RULE 3 "no decoration" on B/C pages).

### Batch 1 — cards carry no drop shadow (one card)

`CYDomainCardModifier` (`.cyCard`) dropped its shadow in native restyle r1 (spec §3.3), but two shared card
components still cast one, so home / club / POI feeds showed flat `.cyCard` rows next to lifted image cards.

| Component (used on) · level | Site | Before → after |
|---|---|---|
| `CYActivityFeedCard` (activity cards in feeds, P-states fixtures) · B | `App/DesignSystem/CYBusinessComponents.swift:92` | `.shadow(cardShadowColor, r10 y4)` → none; unused `Tokens.cardShadowColor` removed |
| `CYImageCard` (challenge POI, city acquisition, coop discovery, map story node, mod pages, club cards) · B | `App/DesignSystem/CYImageCard.swift:65` | `.shadow(cardShadowColor·0.4, r8 y3)` → none |
| `CYDomainCardModifier` (every `.cyCard`) · B/C | `App/DesignSystem/CYDomainPalette.swift:376` | dead zero-radius `.shadow` call and its constants removed; doc comment now says "no shadow" (was "light = soft shadow") |

MP sections / content / order / identifiers unchanged (look only). Clip shape, radius, cover and scrim unchanged.

New checker kind **card shadow**: any `.shadow(` outside the effect surfaces (games, story, pay, maps, celebrations).
Self-test: before the App change the kind reported the two card sites above. 17 files keep theirs as `allowed` with a
reason: floating chrome (CYSheetModal dialogs, CYInPlaceResult toast, map controls in CYMapChrome / CYGoHold /
RoamBrowserView / CityPropertySheet, the drag lift in ConfigR4Kit) and level-A art (dice, reward coin, city board,
onboarding, pass verified / pass reveal, stamp continuity, share card / composer export, theme look).

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_typography_lint` PASS,
`check_design_consistency` PASS (card shadow 0, all hue kinds 0, manual paging 18, 151 allowed),
`contract_ratchet --check` 46 failing, baseline 46, **new 0**.

### Not done (next run)
- manual paging debt (18): tests-first sites only (run 43 list); leave for a lane that can run Swift.
- **One switch colour = MP green** (run 49 row): waiting on the coordinator / owner (green over brand).
- Simulator look for the chip hues in dark mode and the flat image / activity cards (light) at the next sweep.

## Continue run 53 (2026-11-28, merged combined-r7 8dccab524)

Merge clean. No new coordinator row for this lane (latest: 20:40 sweep, mp-activity / mp-mine; Contract cleanup
table has no ds-consistency row). Run 52 Not done rows are all blocked (manual paging needs a Swift compiler; switch
colour waits on the owner; chip hues / flat cards wait on the next sweep). Next scan in the area: **status capsule
gate gap** (one status pattern, OWNER RULE 2).

### Batch 1 — status capsule split over lines

The `status capsule` kind matched only one-line forms, so `.background(` / `Capsule()` / `.fill(x.opacity(0.16))`
over three lines passed (28 sites, incl. a hard-coded zh "已解锁 / 未解锁" chip in the growth section).

| Site | Before → after |
|---|---|
| `tools/check_design_consistency.py` `status capsule` | also scans a bare `.background(` line plus the next two lines; self-test: 16 new hits in 6 files before the fixes below |
| `App/NPCAISceneGuardSectionView.swift:234` `statusPill` (the only hit with a call site: `ReformWorldHostWorkbenchView`) | soft-tint capsule → plain `.footnote` semibold tinted word, one line (the `CYStatusChip` look) |
| 5 unmounted readiness sections (AppStoreReviewRejectionPrevention, MiniProgramVsNativeSupersetClassifier, ProductionCanaryRollout, PushNotificationAndLiveActivity, RoamAndExplorationParity) | `allowed` with the existing "unmounted internal screen" reason; the gate fails if one gets mounted. The other 12 multi-line hits were already in files allowed for this kind |

MP sections / content / order unchanged (look only).

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_typography_lint` PASS,
`check_design_consistency` PASS (status capsule 0, 173 allowed), `contract_ratchet --check` 46 failing, baseline 46, **new 0**.

### Not done (next run)
- manual paging debt (18): tests-first sites only (run 43 list); leave for a lane that can run Swift.
- **One switch colour = MP green** (run 49 row): waiting on the coordinator / owner (green over brand).
- Simulator look for the chip hues in dark mode and the flat image / activity cards (light) at the next sweep.
- Unmounted readiness sections still carry zh-only / English-only verbatim status words (e.g.
  `GrowthAndLeaderboardParitySectionView` "已解锁"); delete or localize them if any gets mounted.

## Continue run 54 (2026-11-28, merged combined-r7)

Merge clean. No new coordinator row for this lane (latest sweep 21:30, mp-roam / mp-home; same build 8dccab524 as run
53, sheets already read). Run 53 Not done rows are all still blocked (see below). Next scan in the area: **shrink
words** — brief 01:40 "fix truncation by stacking, never by shrinking type" (OWNER RULE 2, one type system).

### Batch 1 — `shrink words` gate kind (level B / C pages)

72 `.minimumScaleFactor` sites in player `App/`. Numbers (counts, amounts, codes, percent), initials in a fixed avatar
and level-A surfaces (games, story, maps, payment, celebrations; `effect_surface`) may shrink; a word on a clean page
may not.

| Site | Level | Before → after |
|---|---|---|
| `tools/check_design_consistency.py` new kind `shrink words` | — | flags `.minimumScaleFactor(` when the 8 lines up to it carry no numeric marker (`numericTitle`, `.dataXL`, `monospacedDigit`, `prefix(1)`, `format:`, amount / count / value / price …), outside the effect surfaces. Self-test before fixes: 12 hits in 9 files |
| `App/ClubComponents.swift:202` `E3FollowButton` (friends / followers rows, club members) | B | 关注 / 已关注 / Following shrank to 0.8 → full size, `.fixedSize(horizontal: true)`; the name beside it already wraps, and at AX sizes the button drops under the name |
| `App/DesignSystem/CYStatusChip.swift:59` `.singleLine()` (roam private tools "New", play-kit chips) | B | status word shrank to 0.7 → keeps full Dynamic Type size and its own width (`.fixedSize(horizontal: forcesSingleLine)`); the row title wraps instead |
| 7 level-A / art files: `CityDeedCard` (City board game card), `CYInPlaceResult` (coin ticket), `CYMapChrome` (settled 02:05), `CYOnboarding` lantern line, `CYPassVerified` (payment moment), `CYShareCard` (export image), `CYTicketPass` ribbon (fixed 168×24 band) | A / art | `allowed` with a reason each in `tools/design_consistency_baseline.json` |

MP sections / content / order unchanged (look only). Sweep check: chips and follow buttons appear in d4-members /
e4-self-medals; look again at the next sweep (en, long "Following").

Gates: `generate_project` PASS, `check_scaffold` PASS (exit 0), `check_a11y_lint` PASS (0 new), `check_typography_lint`
PASS, `check_design_consistency` PASS (shrink words 0, 183 allowed), `contract_ratchet --check` 46 failing, baseline 46, **new 0**.

### Not done (next run)
- manual paging debt (18): tests-first sites only (run 43 list); leave for a lane that can run Swift.
- **One switch colour = MP green** (run 49 row): waiting on the coordinator / owner (green over brand).
- Simulator look for the chip hues in dark mode, the flat image / activity cards (light), and the full-size follow
  button / single-line chips in English at the next sweep.
- Unmounted readiness sections still carry zh-only / English-only verbatim status words; delete or localize if mounted.

## Continue run 55 (2026-11-28, merged combined-r7 f2154c521)

Merge clean. No new coordinator row for this lane (latest sweep 21:30, same build 8dccab524 as runs 53–54, sheets
already read; no `lane-layout` row for this lane in `cursor-k50-p*` / `cursor-k60-a*`). Run 54 Not done rows are all
still blocked. Next scan in the area: **one accent source** (OWNER RULE 3 "a single accent `CYColor.brand`").

### Batch 1 — `raw accent` gate kind (all levels)

106 player sites in 72 files drew in `.accentColor` / `Color.accentColor` beside `CYColor.brand`. Both are system
blue today (no AccentColor asset; `CYDomainPalette.systemAccent`), so nothing changes on screen, but `.accentColor`
resolves through the nearest `.tint` and would stay blue (or pick up a local tint) if the brand colour changes.

| Site | Level | Before → after |
|---|---|---|
| `tools/check_design_consistency.py` new kind `raw accent` | — | flags `.accentColor` / `Color.accentColor` (not the deprecated `.accentColor(` modifier) in every player file, comments stripped. Self-test: pre-fix tree fails in 72 files |
| 72 player files (ActiveSessionMiniBar, JourneyReportViews, CityOrientationRunView, RoamRouteThumbView, PlayExperienceView, NativeFreeExploreMapView, HomeSearchTabParityViews, … `git diff --stat` of this commit) | A / B / C | `.accentColor` → `CYColor.brand` (foreground, tint, fills, Canvas strokes, default `tint:` parameters, status mappings) |

Kept: `ObjectBadgeWallParityViews` local `accentColor` variable (badge art palette, not the system accent); the
`CYDomainPalette.swift` doc comment. Merchant files untouched (out of scope). MP sections / content / order unchanged.
Pin updated: `test_activity_publishing_wizard` `SUFFIX_SHA` (stale pin: the suffix's only change is three
`Color.accentColor` → `CYColor.brand` checkmark / selection foregrounds).

Gates: `generate_project` PASS, `check_scaffold` PASS (exit 0), `check_a11y_lint` PASS (0 new), `check_typography_lint`
PASS, `check_design_consistency` PASS (raw accent 0, 183 allowed), `contract_ratchet --check` 46 failing, baseline 46, **new 0**.

### Not done (next run)
- manual paging debt (18): tests-first sites only (run 43 list); leave for a lane that can run Swift.
- **One switch colour = MP green** (run 49 row): waiting on the coordinator / owner (green over brand).
- Simulator look for the chip hues in dark mode, the flat image / activity cards (light), and the full-size follow
  button / single-line chips in English at the next sweep; confirm accents unchanged (blue) after run 55.
- Unmounted readiness sections still carry zh-only / English-only verbatim status words; delete or localize if mounted.

## Continue run 56 (2026-11-28, merged combined-r7 73d203359)

Merge clean. No new coordinator row for this lane (22:30 sweep: mp-club P1 + closed rows). Run 55 Not done rows are
all blocked (manual paging needs a Swift compiler; switch colour waits on the owner; dark-mode / accent look waits on
the next sweep, build c6cb00e69 already contains run 55). Next scan in the area: **one locked look for collection
objects** (ADA audit "collections as one object"; OWNER RULE 3 level B "a badge looks the same everywhere").
Also scanned fixed `.black` foregrounds (20 sites): every one sits on a fixed white tile / foil / QR card, kept.

### Batch 1 — a locked badge / medal dims one way, once

Locked badge art was dimmed four different ways, and on the badge wall twice: `ObjectBadgeTileArtwork` already applies
`saturation(0)` + `opacity(0.55)`, and `ObjectBadgeWallBadgeLabel` wrapped it in another `grayscale` + `opacity(0.55)`,
so a locked wall badge rendered at ~0.30 opacity (near invisible in dark mode) while the same badge in the Me records
row rendered at 0.55. The badge detail showed the locked badge in full colour at 0.45; the roam medal grid and the foil
medal used their own pairs (0.55 / 0.45).

| MP page → native view | Level | Before → after |
|---|---|---|
| `subpackageP3/badge-wall` → `ObjectBadgeViews.swift` `ObjectBadgeWallBadgeLabel` | B | second grayscale + 0.55 removed (tile art dims once) |
| `subpackageP3/badge-wall` detail → `ObjectBadgeViews.swift` detail artwork | B | colour @ 0.45 → `.cyLockedArt(badge.isLocked)` (desaturated @ 0.55, same as the tile) |
| member records badges / wall tile → `ObjectBadgeTileArtwork.swift` | B | inline pair → `.cyLockedArt(locked)` |
| `subpackageRoam` medals → `MPGap/PlayRoam/PlayRoamRound2Views.swift` | B | inline pair → `.cyLockedArt(!item.isUnlocked)` |
| design system `CYFoilMedal` → `DesignSystem/CYCoverArt.swift` | A (celebration art) | 0.45 → `.cyLockedArt(!unlocked)`; dashed rim kept |
| new `CYLockedArtModifier` / `.cyLockedArt(_:)` → `DesignSystem/CYCollectible.swift` | — | the one locked look: `saturation(0)` + `opacity(0.55)` on the art only |

MP sections / content / order / identifiers / VoiceOver labels unchanged (look only). Kept: `CYAlbum` stamp card 0.78
(allowed: the locked stamp card carries its name and date, 0.78 keeps that text ≥ 4.5:1); `InvoiceLaunchApplyView`
blocked row 0.4 (a disabled row, not collection art).

New checker kind **locked look**: `.opacity(` / `.grayscale(` / `.saturation(` driven by a `locked` / `isLocked` /
`unlocked` flag anywhere in player App/ outside `CYCollectible.swift`. Self-test: the pre-fix App tree fails with 8
hits in 4 files (ObjectBadgeViews 3, ObjectBadgeTileArtwork 2, PlayRoamRound2Views 2, CYCoverArt 1).
Pin updated: `test_object_badge_wall_layout` (stale pin: asserted the wall's own `.grayscale(badge.isLocked …)`; now
asserts it is gone and the tile art carries `.cyLockedArt(locked)`), and its detail `SHA256` (stale pin: the detail's
only change is the locked artwork `.opacity(0.45)` → `.cyLockedArt(badge.isLocked)`).

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_typography_lint` PASS,
`check_design_consistency` PASS (locked look 0, manual paging 18, 185 allowed), `contract_ratchet --check` 46 failing,
baseline 46, **new 0**.

### Not done (next run)
- manual paging debt (18): tests-first sites only (run 43 list); leave for a lane that can run Swift.
- **One switch colour = MP green** (run 49 row): waiting on the coordinator / owner (green over brand).
- Simulator look at the next sweep: locked badges on `e5b-badge-wall` / `d4-badges` / `e4-self-medals` now one
  shade (0.55, grey) and visible in dark mode; chip hues in dark mode; accents unchanged (blue) after run 55.
- Unmounted readiness sections still carry zh-only / English-only verbatim status words; delete or localize if mounted.

## Continue run 57 (2026-11-28, merged combined-r7 c0c30b746)

Merge clean (fast-forward). No new coordinator row for this lane (latest sweep still build c6cb00e69, 22:30 notes:
mp-club P1 + closed rows). Run 56 Not done rows are all blocked (manual paging needs a Swift compiler; switch colour
waits on the owner; locked-badge / dark-mode look waits on the next sweep). Next scan in the area: **one avatar
fallback** (ADA "people visible", OWNER RULE 3 level B face piles).

### Batch 1 — a missing face is the MP default face everywhere

`MPAvatar`, `CYAvatarView`, `SquareAuthorAvatar` and the settings avatar show the MP default `/images/d_profile.png`
when a person has no photo; five other avatar slots drew a grey `person.crop.circle.fill` disc instead, so the same
person looked different in a ticket list, a face pile and a chat.

| MP page → native view | Level | Before → after |
|---|---|---|
| `pages/activity` registrants → `ActivityTicketRegistrantRows.swift` `registrantLabel` | B | grey glyph placeholder → `MPAsset.AvatarDefault.dProfile` (fill, circle) |
| channel check-in → `NativeChannelCheckinView.swift` avatar `placeholder` | C | grey glyph → d_profile |
| chat history → `NativeChannelHistoryView.swift` peer bubble avatar | C | grey glyph → d_profile clipped to a circle |
| explore face pile → `NativeR2/Explore/ExploreDesignPass.swift` `ExploreAvatar` | B | grey glyph (×2, tinted tertiary) → d_profile; ring kept |
| roam NPC / member row → `G6CapabilityViews.swift` avatar `placeholder` | B | tertiary glyph → d_profile |

MP sections / content / order / identifiers / VoiceOver (all avatars stay `accessibilityHidden`) unchanged. Kept: small
unsized Label icons in lists (friend picker, friend directory, blacklist, team rows, composer author): these are list
symbols beside a name, not a face slot; the City orientation team glyph carries the team colour.

New checker kind **avatar fallback**: `Image(systemName: "person.crop.circle.fill")` with `.resizable()` on it or the 2
lines after, anywhere in player App/. Allowed: `NR2StoryRouteSections` cast rail (story-flow, out of scope). Self-test:
the pre-fix App tree fails in the 5 files above.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_typography_lint` PASS,
`check_design_consistency` PASS (avatar fallback 0, locked look 0, manual paging 18, 186 allowed), `contract_ratchet
--check` 46 failing, baseline 46, **new 0**.

### Not done (next run)
- manual paging debt (18): tests-first sites only (run 43 list); leave for a lane that can run Swift.
- **One switch colour = MP green** (run 49 row): waiting on the coordinator / owner (green over brand).
- Simulator look at the next sweep: locked badges (`e5b-badge-wall` / `d4-badges` / `e4-self-medals`) one shade;
  d_profile faces in `rep3-activity-detail` registrants and the explore face pile; accents unchanged (blue).
- Unmounted readiness sections still carry zh-only / English-only verbatim status words; delete or localize if mounted.
- Friend directory / blacklist rows have no avatar at all (Label glyph); if the MP rows show faces, the owning lane
  (mp-mine / mp-nav) adds `MPAvatar` with the peer's avatar URL.

## Continue run 58 (2026-11-28, merged combined-r7)

Merge clean. New sweep build 6778563ac (23:19Z) contains run 56: **closed** the locked-badge look row:
`mp-mine/en-e5b-badge-wall.jpg` and `mp-club/en-d4-badges.jpg` show every locked badge in one grey shade, art and
name readable. No new coordinator row for this lane. Run 57 Not done rows otherwise still blocked (manual paging
needs a Swift compiler; switch colour waits on the owner; run 57 avatars are not in this build yet). Next scan in the
area, seen in `mp-mine/en-e4-self-medals.jpg`: **one badge identity** (ADA audit §3 "Badge identity: star medal
(wall, club) vs orange hexagon").

### Batch 1 — a medal is drawn by its own art, the same tile everywhere

The same `ProfileMedal` rendered three ways: the badge wall, Me records row and passport use
`ObjectBadgeTileArtwork` (server `medalImg` / `image`, MP default art, `cyLockedArt`); the public profile
"My earned medals" rows drew a procedural orange `ClubBadgeArt` hexagon and ignored `medalImage`; the profile badge
list / detail drew a brand-tinted SF Symbol (`trophy.fill` / `medal.fill` / `person.crop.circle.badge.checkmark`).

| MP page → native view | Level | Before → after |
|---|---|---|
| `subpackageMember/components/cy/profile` 成就 tab medals (wxml:336-338 `medals[i].medalImg`) → `ProfileSelfMedalsSection.swift` rows | B | `ClubBadgeArt` hexagon → `ObjectBadgeTileArtwork(url: medal.medalImage)` 28 pt (`e4-self-medals`) |
| profile badges list + detail → `ProfileBadgesView.swift` `ProfileBadgeMedal` | B | tinted SF Symbol → `ObjectBadgeTileArtwork(url: badge.image, locked: badge.isLocked)` at the same sizes (36 / 96) |

MP sections / order / copy / identifiers / VoiceOver (label = the row text, art hidden) unchanged; images go through
the bounded media loader (no `AsyncImage`, pin `test_profile_self_medals` line 67 still holds). Fallback art is the
badge wall's MP default (`badge-demo`), so a medal without uploaded art looks the same on the wall and the profile.

New checker kind **badge art**: a `ClubBadgeArt(` call in player App/ outside `App/ClubKit/`. Allowed:
`ClubBadgeManagementView` (club admin, level C: club-defined badge with no uploaded `iconUrl` keeps the crest art).
Self-test: the pre-fix `ProfileSelfMedalsSection` fails at line 48.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_typography_lint` PASS,
`check_design_consistency` PASS (badge art 0, avatar fallback 0, locked look 0, manual paging 18, 187 allowed),
`contract_ratchet --check` 46 failing, baseline 46, **new 0**.

### For other lanes
- mp-club: `ClubBadgeManagementView.swift:137` loads uploaded badge art with `AsyncImage` (unbounded); the member
  surfaces use the bounded `ObjectBadgeTileArtwork` / `BoundedMediaThumbnail`. Same art, one loader.
- mp-mine: `ProfileBadgesView` is not mounted anywhere (no caller); mount it or delete it.

### Not done (next run)
- manual paging debt (18): tests-first sites only (run 43 list); leave for a lane that can run Swift.
- **One switch colour = MP green** (run 49 row): waiting on the coordinator / owner (green over brand).
- Simulator look at the next sweep: profile medal rows (`e4-self-medals`) show the wall's medal art, not hexagons;
  d_profile faces in `rep3-activity-detail` registrants and the explore face pile (run 57); accents unchanged.
- Unmounted readiness sections still carry zh-only / English-only verbatim status words; delete or localize if mounted.
- Friend directory / blacklist rows have no avatar at all (Label glyph); owning lane adds `MPAvatar` if the MP shows faces.

## Continue run 59 (2026-11-29, merged combined-r7)

Merge clean. No new sweep since build 6778563ac (23:19Z) and no coordinator row for this lane in the 23:40 sweep.
Run 58 Not done rows still blocked (manual paging needs a Swift compiler; switch colour waits on the owner; run 57/58
faces and medal art wait for the next sweep). Next scan in the area: ADA audit §3 **Dates**, one level beyond run 37:
dates printed in the **device** locale instead of the app language.

### Batch 1 — every display date goes through the app language (`LocaleDisplay`)

`Date.formatted(date:time:)` / `.formatted(.dateTime)` without `.locale(` uses the device locale and its own shape, so
a zh UI on an en device read "6:20 PM" / "Nov 28, 2026 at 6:20 PM" next to `LocaleDisplay` rows that say "18:20" /
"2026-11-28 18:20" (and the other way round on an en UI).

| Page (MP → native) · level | Line | Before → after |
|---|---|---|
| 漫游 finish report date line (今天 · time) → `RoamFinishReportView.swift:176` · B | `u10.roamFinish.today %@` | device `.shortened` time → `LocaleDisplay.time` (zh `HH:mm`, en locale clock) |
| roam check-in sheet subtitle → `RoamLiveSessionView.swift` `RoamCheckinSheet` · B | `roam.checkin.sub %@` | device time → `LocaleDisplay.time`; `@Environment(\.locale)` added |
| channel progress board footer + privacy "updated" row → `NativeChannelProgressBoardView.swift` `NativeChannelProgressDateText`, `NativeChannelProgressPrivacyView.swift:110` · C | `d7.channelProgress.updated %@` | device abbreviated date-time → `LocaleDisplay.dayTime` (zh `yyyy-MM-dd HH:mm`); helper takes `locale:`; board gets `@Environment(\.locale)` |
| group poll original result deadline → `GroupPollOriginalResultView.swift:115` · C | `poll.deadline` | `.formatted(.dateTime)` (device, numeric) → `LocaleDisplay.dayTime` |
| offline play pack "synced" row → `PlayRecoveryViews.swift:252` · C | `pack.synced` | device date-time → `LocaleDisplay.dayTime` |

MP sections / order / copy keys / identifiers unchanged; display only (none of these strings is sent back).

New checker kind **device date**: `.formatted(date:` / `.formatted(.dateTime` / `.formatted(Date.FormatStyle(` with no
`locale` on the line, in player App/. Baseline 0, nothing allowed. Self-test: the pre-fix App tree fails in exactly
the 5 files above.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_typography_lint` PASS,
`check_design_consistency` PASS (device date 0, badge art 0, manual paging 18, 187 allowed), `contract_ratchet
--check` 46 failing, baseline 46, **new 0**.

### For other lanes
- i18n-r3 / en-layout: `GroupPollOriginalResultView.swift:61` header is a zh-only verbatim `原投票结果 · 只读`.

### Not done (next run)
- manual paging debt (18): tests-first sites only (run 43 list); leave for a lane that can run Swift.
- **One switch colour = MP green** (run 49 row): waiting on the coordinator / owner (green over brand).
- Simulator look at the next sweep: profile medal art (`e4-self-medals`, run 58), d_profile faces (run 57), roam
  finish / check-in times in the app language.
- Unmounted readiness sections still carry zh-only / English-only verbatim status words; delete or localize if mounted.
- Friend directory / blacklist rows have no avatar at all (Label glyph); owning lane adds `MPAvatar` if the MP shows faces.

## Continue run 60 (2026-11-29, rebased on the twin run 59)

Twin run 59 (device date) landed first; rebased onto it. Sweep is still build 6778563ac (23:19Z), so run 57 / 58 looks wait for the next sweep. No new
coordinator row for this lane (23:40 sweep: mp-journey, a11y-dt). Run 58 Not done rows still blocked (manual paging
needs a Swift compiler; switch colour waits on the owner). Checked the ADA §3 "Background" row: the stamp album
(`mp-roam/en-e2-stamp-album.jpg`) is now on the grouped grey page, nothing to do. Next scan in the area: ADA §3
**"Role / level: one LevelLabel"**.

### Batch 1 — one level string, `Lv.N`, in both languages

MP: `Lv.{{growthLevel}}` (cy/profile wxml:69), `Lv.{{item.levelId}}` (talent list), `Lv.{{post.memberLevelId}}`
(square), `Lv.{{nextLevel}}` (growth). The app printed "Lv.3" (Me, profile, square, club roster), "Lv3" (attributes,
city territory chip / upgrade row, level-up moment) and, in en only, "Level 3 → 4" on the level-up line.

| MP page → native view | Level | Before → after |
|---|---|---|
| member growth → `MemberAttributesSection.swift:60,82` | B | `Lv3` → `CYLevelText.text` (`Lv.3`) |
| cy/profile → `MemberHomeHeader.swift:242`, `SocialPublicProfileView.swift:146` | B | own `"Lv.\(n)"` → `CYLevelText.text` (same text) |
| city territory → `CityMonopolyTerritorySection.swift:171,183,262`, `RoamTerritoryView.swift:228`, `CityKit/CityTokens.swift:48` | B | `Lv3` → `Lv.3` |
| level-up moment → `CYPlayerKit.swift` `CYLevelUpView` | A | numeral `Lv3` → `Lv.3`; line en "Level 3 → 4" / zh "Lv3 → Lv4" → `Lv.3 → Lv.4` both (`DesignR1.xcstrings`) |

Catalog keys already `Lv.%lld` (club.memberLevel, growth.level.value, square.levelBadge, square.xcx.level) unchanged.
New checker kind **level text**: a string literal containing `Lv\(` / `Lv.\(` in player App/ outside
`CYLevelText` (`App/DesignSystem/CYPlayerKit.swift`). Self-test: pre-fix `MemberAttributesSection` (60, 82),
`MemberHomeHeader` (242) and `CityMonopolyTerritorySection` (171, 183, 262) fail. Server text such as the
attribute unlock name ("Lv30 地图剪影", `CityMonopolyTests`) is data and is not touched.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_typography_lint` PASS,
`check_design_consistency` PASS (level text 0, badge art 0, avatar fallback 0, manual paging 18), `contract_ratchet --check`
46 failing, baseline 46, **new 0**.

### Not done (next run)
- manual paging debt (18): tests-first sites only (run 43 list); leave for a lane that can run Swift.
- **One switch colour = MP green** (run 49 row): waiting on the coordinator / owner (green over brand).
- Simulator look at the next sweep: run 57 faces, run 58 medal art (`e4-self-medals`), run 60 `Lv.` on Me / profile.
- Roam finish / check-in times in the app language (twin run 59).
- Unmounted readiness sections still carry zh-only / English-only verbatim status words; delete or localize if mounted.

## Continue run 61 (2026-11-29, merged combined-r7)

Merge clean. New sweep build beb1e5567 (00:14Z) includes run 58: **profile medal art verified** — `mp-mine/en-e4-self-medals.jpg`
and `zh-Hans-e4-self-medals.jpg` draw both earned medals with the same navy-star `ObjectBadgeTileArtwork` tile as the
badge wall and Me records (run 58 row closed). Runs 59 / 60 (dates, `Lv.`) are not in this build yet. No coordinator
row for this lane in the 00:30 sweep (mp-club, mp-states). Run 60 Not done rows otherwise still blocked.

### Batch 1 — one size for a state's action (`ContentUnavailableView` actions = `.controlSize(.large)`)

Seen in `mp-states/sheet-en.jpg` (beb1e5567): on one sheet the state actions came in three sizes. "Search again"
(`d2-search-empty`), "Back to map" (`r3-roam-routes-empty`), "See activities" (`d2-home-empty`) and "Retry"
(`d2-home-failed` 编辑精选) were mini pills, while "Retry" / "Sign in" on `e4-tickets-error`, `e4-tickets-guest` and
`d4-badges-error` were large. Cause: the shared kit (`CYStateActionButton`, `CYEmptyState`, `TicketWalletIssueView`)
sets `.controlSize(.large)`; ~230 page-level `ContentUnavailableView`s left the default, which a List row renders as
the small capsule, and four set `.regular` explicitly.

| Where (MP → native) · level | Change |
|---|---|
| 233 page-level `ContentUnavailableView`s with a control in `actions:`, 157 player files (empty / error / offline / signed-out states across home, search, roam, club, mine, activity, journey, publish) · B/C | `.controlSize(.large)` on the state view itself (one modifier after its closing brace), so every action in it takes the kit size; prominence (`.borderedProminent` primary / `.bordered` retry) unchanged |
| 首页 feed empty "See activities" + feed failed/offline "Retry" → `HomeFeedView.swift:261,476` · B | explicit `.controlSize(.regular)` removed (state size applies). The 15:50 sweep asked for "prominent at normal size" against a *small* pill; large is the kit's state size, prominence kept |
| topic 路线配置中 / story empty "Browse other themes" → `TopicXcxSections.swift:628,870` · B | explicit `.regular` removed |

MP sections / copy keys / identifiers / actions unchanged; size only.

New checker kind **state action size**: a `ContentUnavailableView` (trailing `actions:` closure or `actions:` argument)
whose actions hold a control and that is not `.controlSize(.large)` on the view (within its modifier chain), on an
action, or through `CYStateActionButton`; or any action set to `.regular` / `.small` / `.mini`. Baseline 0, nothing
allowed. Self-test: the pre-fix App tree fails in all 157 files.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_typography_lint` PASS,
`check_design_consistency` PASS (state action size 0, manual paging 18, 187 allowed), `contract_ratchet --check` 46
failing, baseline 46, **new 0** after three byte-hash re-pins with a one-line reason each (only the added
`.controlSize(.large)` changed the span): `test_activity_publishing_wizard` SUFFIX_SHA, `test_club_leaderboard_member_navigation`
customers span, `test_global_search_category_recovery` CURRENT_VIEW_SHA256.

### Not done (next run)
- Simulator look at the next sweep: state actions at one size on `mp-states` (d2-search-empty, r3-roam-routes-empty,
  d2-home-empty, d2-home-failed); runs 59 / 60 dates and `Lv.` on Me / profile.
- Open for the coordinator (run 46 row, still unanswered): Retry prominence — `.bordered` (kit, ~all states) vs
  `.borderedProminent` (首页 offline only). Size is now one; prominence still two.
- manual paging debt (18): tests-first sites only (run 43 list); leave for a lane that can run Swift.
- **One switch colour = MP green** (run 49 row): waiting on the coordinator / owner (green over brand).
- Unmounted readiness sections still carry zh-only / English-only verbatim status words; delete or localize if mounted.

## Allowed (kept on purpose, reasons in the baseline)
- Procedural art sized from its own frame: `CYAlbum`, `CYBadgeCraft`, `CYCityBoard`, `CYCollectible`, `CYCoverArt`,
  `CYMedalStack`, `CYSignature`, `CYStarBloom`, celebration medal glyph, chapter numeral, verdict glyph, wordmark, map pin.
- `CYShareCard`: rendered to a fixed-size export image. `CYThemeLook`: per-theme game look (story-flow, out of scope).
- Full-screen maps / game HUD: `CityRoamRootView`, `NativeFreeExploreMapView`, `RoamLiveSessionView`,
  `RoamFinishReportView`, `ProjectEditOverviewKit` 地图 page; full-screen photo viewer in `SocialPublicProfileView`.
- `NativeStoryWalkingAuthorView` guarded exit (story-flow). `SquareBrowserView` large title: 广场 is a sheet root.
- Press feedback only (no button look): `QuestifyCardButtonStyle` (the shared card press);
  `PlayHUDCircleButtonStyle` (game HUD); `QuestifyPrimaryButtonStyle` definition (merchant call site only).
- Lists / sheets / tabs: see "Continue run" above.
- Data/art colours: dice faces, fog layer, map legend manifest, server `#RRGGBB` preview, camera filters, map route,
  `QuestifyPalette` (the palette definition).

## Gates (run on this branch)
- `python3 tools/generate_project.py` — PASS
- `python3 -B tools/check_scaffold.py` — PASS (now includes `check_design_consistency.py`)
- `python3 -B tools/check_a11y_lint.py` — PASS (0 new)
- `python3 -B tools/check_design_consistency.py` — PASS (0 debt, 54 allowed)
- `python3 -B tools/check_typography_lint.py` — PASS
- `python3 -B tools/contract_ratchet.py --check` — batch 1 (26bb8c423), batch 2 (32de0d542) and the merged tree after combined-r7 32e6d8ebd (batches 3–4 included): 52 failing, baseline 52, **new 0**
- Continue run (c14786a0f, merged combined-r7 007558f9f): `generate_project` PASS, `check_scaffold` PASS,
  `check_a11y_lint` PASS (0 new), `check_typography_lint` PASS, `check_design_consistency` PASS (0 debt, 64 allowed,
  list style / custom sheet / custom tabs 0), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.
  Self-test: the pre-fix `PlayKitQuestoViews` (scrim + `.isModal`), `CollectionAlbumViews` and `MPParityKit` (chip tab
  rows) and `CityTerritoryNoticeCard` (page button style) each fail the checker at the replaced lines.
- Continue run 2 (00867f18f, merged combined-r7): `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint`
  PASS (0 new), `check_design_consistency` PASS (0 debt, 63 allowed; duplicate type 0, undeclared state 0, font design
  0), `contract_ratchet --check` 52 failing, baseline 52, **new 0**.
- Continue run 3 (e0bd7724b, merged combined-r7): `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint`
  PASS (0 new), `check_design_consistency` PASS (0 debt, 63 allowed), `contract_ratchet --check` 52 failing, baseline
  52, **new 0**.
- Continue run 3, batch 2 (d8d04c09e): `generate_project` PASS, `check_scaffold` PASS (includes design consistency:
  0 debt, 64 allowed, custom search 0), `check_a11y_lint` PASS (0 new), `contract_ratchet --check` 52 failing,
  baseline 52, **new 0**.
- Continue run 4 (8576daddc, merged combined-r7 f043090ce): `generate_project` PASS, `check_scaffold` PASS (includes design
  consistency: 0 debt, 64 allowed, text on art 0), `check_a11y_lint` PASS (0 new), `contract_ratchet --check` 52 failing,
  baseline 52, **new 0**.

## Continue run 62 (2026-11-29, merged combined-r7 d499645d6)

Merge clean. Sweep build 7261f0bc4 (00:44Z) includes runs 59 / 60: **`Lv.3 City explorer`** on `mp-mine/en-d2-me.jpg`
(one level string, run 60 row closed). Run 61 (state action size) is not in this build yet. No coordinator row for this
lane in the 00:55 sweep (mp-home, mp-roam; the sticker date row is mp-roam's).

### Batch 1 — official route icons in the brand colour, one pending hue on the invite review

Seen in `mp-roam/sheet-en.jpg` (7261f0bc4, `r3-roam-routes`): the Official routes list drew each route glyph in raw
system green, a second accent next to the blue brand. The folder (`NativeR2/MapHome`) is a map surface and exempt from
`accent hue` / `semantic hue`, but this page is a plain list.

| Where (MP → native) · level | Change |
|---|---|
| `subpackageRoam/official-routes` `.orl-card` (no cover) → `RoamMapHomeRoutes.swift:68` · B | route glyph `.green` → `CYColor.brand` |
| `subpackageRoam/official-route` `.orr-node__no` (MP: `color: var(--cy-color-brand)`) → `RoamMapHomeRoutes.swift:199` · B | numbered stop circle `.green` → `CYColor.brand` (MP colour) |
| member invite rewards "partial" note → `ProfileInviteRewardReviewSection.swift:40` · C | pending `hourglass` raw `.orange` → `CYColor.warningText` (file is exempt only by its `*Reward*` name; it is a profile list) |

MP sections / copy / identifiers unchanged; colour only.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS,
`contract_ratchet --check` 46 failing, baseline 46, **new 0**.

### Not done (next run)
- Simulator look at the next sweep: Official routes glyphs in brand blue (`r3-roam-routes`); run 61 state actions at
  one size on `mp-states`.
- Open for the coordinator (run 46 row, still unanswered): Retry prominence — `.bordered` (kit) vs
  `.borderedProminent` (首页 offline only).
- Checker gap: `effect_surface` exempts whole folders / `*Reward*` names, so plain list pages inside them (official
  routes list, invite review) escape `accent hue` / `warning hue`. Narrow it per view once a Swift build can confirm.
- manual paging debt (18): tests-first sites only; leave for a lane that can run Swift.
- **One switch colour = MP green** (run 49 row): waiting on the coordinator / owner.

## Continue run 63 (2026-11-29, merged combined-r7 b787844f1 and the twin run 62)

Merge clean (fast-forward of the lane's run 61, now in combined-r7). Sweep is build 7261f0bc4 (00:44Z), which does
not yet include run 61 (state action size), so that look waits for the next sweep. No coordinator row for this lane in
the 00:55 sweep (mp-home, mp-roam). Run 61 Not done rows otherwise still blocked (manual paging needs Swift; switch
colour and Retry prominence wait on the coordinator / owner).

### Batch 1 — one look for a page-level state (no white row card)

Seen in `mp-states/sheet-en.jpg` (7261f0bc4): on one sheet the page-level states came in two looks. "Your badges
didn't load" (`d4-badges-error`), "Sign in to view messages" (`d2-inbox-signed-out`) and "No posts yet" (profile) sit
on the page, as Apple's own empty states do; "Couldn't open your ticket wallet" (`e4-tickets-error`), "Sign in to see
your tickets" (`e4-tickets-guest`) and "No official routes yet" (`r3-roam-routes-empty`) sit in a white inset-grouped
row card. Cause: a `ContentUnavailableView` that is a direct row of a `List` / `Form` gets the row card; 170 of them
across 90 player files had no `.listRowBackground`, while the plain look came from loader wrappers and 20 rows that
already clear the background.

| Where (MP → native) · level | Change |
|---|---|
| 170 page-level `ContentUnavailableView`s that are a direct `List` / `Form` row (not inside a `Section`, `ForEach`, stack or overlay), 90 player files (wallet, routes, club directory / members / ops, square, channels, publishing, passes, favourites, coupons, team, free explore, city orienteering lobby …) · B/C | `.listRowBackground(Color.clear)` appended to the state's modifier chain: the state is drawn on the grouped page like badges / messages / profile |
| 票夹 / 票详情 / 漫游章节 failure and signed-out → `TicketWalletIssueView` (`App/TicketWalletModel.swift`, used by `TicketWalletView`, `TicketWalletDetailView`, `RoamEnrolledChaptersView`) · B | `.listRowBackground(Color.clear)` inside the shared state view (all three call sites are direct List rows) |

States inside a `Section` (section-level: "No members yet" under a header, search "Nothing found" under the filters)
keep the row card. MP sections / copy keys / identifiers / actions unchanged; background only.

New checker kind **state card**: a `ContentUnavailableView` whose innermost container is `List` / `Form` with no
`Section` / `ForEach` / stack / overlay in between and no `.listRowBackground` in its modifier chain. Baseline 0,
nothing allowed. Self-test: the pre-fix App tree fails in all 90 files (e.g. `TicketWalletView` 1,
`RoamMapHomeRoutes` 4).

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_typography_lint` PASS,
`check_design_consistency` PASS (state card 0, state action size 0, manual paging 18, 187 allowed), `contract_ratchet --check`
46 failing, baseline 46, **new 0** after two byte-hash re-pins with a one-line reason each (only the added
`.listRowBackground(Color.clear)` changed the span): `test_activity_publishing_wizard` SUFFIX_SHA,
`test_club_leaderboard_member_navigation` customers span.

### Not done (next run)
- Simulator look at the next sweep: page states without the card on `mp-states` (e4-tickets-error, e4-tickets-guest,
  r3-roam-routes-empty) and run 61 state action size (d2-search-empty, d2-home-empty, d2-home-failed).
- Loading rows: `ProgressView` as a direct List row still draws a white card (ticket wallet loading, `TicketWalletView.swift:45`);
  same rule as states once the sweep confirms batch 1 reads right.
- Open for the coordinator (run 46 row): Retry prominence — `.bordered` (kit) vs `.borderedProminent` (首页 offline).
- manual paging debt (18): tests-first sites only (run 43 list); leave for a lane that can run Swift.
- **One switch colour = MP green** (run 49 row): waiting on the coordinator / owner (green over brand).
- Unmounted readiness sections still carry zh-only / English-only verbatim status words; delete or localize if mounted.

## Continue run 64 (2026-11-29, merged combined-r7 138b8572c)

Merge clean (31 files). No new coordinator row for this lane since the 01:30 sweep (build b787844f1, which predates
run 62/63, so the state-card look is not on a sheet yet). Run 63 Not done: the sweep-gated rows wait (loading rows
keep the card until the next sweep shows batch 1; Retry prominence and switch colour wait on the coordinator / owner).
Next cross-screen row from the ADA audit §3 **Avatars** ("S"/"F" monograms in settings and chat), seen again in
`mp-club/sheet-en.jpg` (b787844f1, `en-d4-channel-chat`): the announcement channel draws the creator as a grey "F"
disc, while Members on the same sheet shows the face.

### Batch 1 — a person with no photo gets the MP default face, not a letter disc

| MP page → native view · level | Before → after |
|---|---|
| `subpackageB/pages/im/chat` (`cy-avatar src="{{item.senderAvatar \|\| avatar \|\| '/images/d_profile.png'}}"`, wxml:68,160) → `ClubChannelMessagingView` `ChannelBurstGroupCard` sender · C | grey circle + first letter of `senderName` → `ClubMPAvatar(url: safeURL(group.senderAvatar), size: .sm)`: the sender's photo or d_profile (the model already carried `senderAvatar`, the view never used it). System notices (`isSystemGroup`) keep the orange warning disc: not a person |
| channel members / roles list → `ClubChannelMessagingView` members `Section`s · C | grey circle + first letter of `nickname` → `ClubMPAvatar(url: safeURL(member.avatar), size: .sm)` (the item already carried `avatar`); unused `@ScaledMetric initialSide` removed |
| `ClubR1Row` (`App/ClubKit/ClubR1Kit.swift`) · — | dead `initial:` letter-disc branch removed (no caller passes it; no caller of `ClubR1Row` at all) |

MP sections / copy / order / identifiers / actions unchanged; all avatars stay `accessibilityHidden`, the name text
beside them still speaks.

New checker kind **monogram avatar**: a `Text(` with `.prefix(1)` and a `Circle()` on the same line or within 6
lines, outside effect surfaces. Allowed with a reason: the channel system-notice disc, and the saved-participant
contact card (`ProfileParticipantsView`, not an app account, MP `pages/address` shows name + phone only). Self-test:
the pre-fix `ClubChannelMessagingView.swift` fails twice (lines 921, 1140). City deed holder initials (`CityKit`,
level A game art) are an effect surface and not flagged.

### For other lanes
- mp-mine: `ProfileParticipantsView.swift:75` draws a letter disc the MP participant list (`pages/address/address.wxml`)
  does not have (name + phone only). Dropping it is MP-faithful; the allowed entry goes stale and fails when it does.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_typography_lint` PASS,
`check_design_consistency` PASS (monogram avatar 0, state card 0, manual paging 18, 189 allowed), `contract_ratchet
--check` 46 failing, baseline 46, **new 0** (no re-pin needed).

### Not done (next run)
- Simulator look at the next sweep: channel chat sender face (`d4-channel-chat`), run 63 page states without the card
  (`mp-states`: e4-tickets-error, e4-tickets-guest, r3-roam-routes-empty), run 61 state action size.
- Loading rows: `ProgressView` as a direct List row still draws a white card (137 candidate sites, e.g.
  `TicketWalletView.swift:45`); same rule as states once the sweep confirms run 63 batch 1 reads right.
- Open for the coordinator (run 46 row): Retry prominence — `.bordered` (kit) vs `.borderedProminent` (首页 offline).
- manual paging debt (18): tests-first sites only (run 43 list); leave for a lane that can run Swift.
- **One switch colour = MP green** (run 49 row): waiting on the coordinator / owner (green over brand).

## Continue run 65 (2026-11-29, merged combined-r7)

Merge clean (50 files). No new coordinator row for this lane (latest sweep is still b787844f1, 01:17Z, so run 63/64
are not on a sheet yet; the sweep-gated rows wait). Next cross-screen row from the ADA audit §3 **Currency**
("EN: CN¥ (Me, wallet, order) vs ¥ (passes, registration)").

### Batch 1 — one currency glyph in English

US r2 (`b0b25e54e`) moved `LocaleDisplay.money` to the narrow symbol (`¥12.50` for CNY in every locale, never `CN¥`),
but `LocaleDisplay.currencySymbol` still asked `NumberFormatter.currencySymbol`, which is `CN¥` in en_US. So in
English the wallet hero / ledger rows (`WalletCurrencySymbol.symbol(_:locale:)` → `currencySymbol`) and the coop fee
prefix read `CN¥128.50` while passes, registration, Me balance and orders read `¥…`.

| MP page → native view · level | Before → after |
|---|---|
| `subpackageA/components/scene-asset-income-detail` 余额流水 hero + rows (`e4-wallet-balance`) → `WalletCommerceViews` `WalletCurrencySymbol.symbol(_:locale:)`, `WalletNumberLocalization.symbolMoney` · C | en `CN¥128.50` / `+CN¥58.00` → `¥128.50` / `+¥58.00`, same glyph as every other amount; zh unchanged |
| coop invite fee input prefix + fee line → `CooperationContextualViews.swift:408, :666` · C | en `CN¥` prefix → `¥` |
| — `Core/LocaleDisplay.swift` `currencySymbol(currencyCode:locale:)` | CNY → `¥` in every locale; other codes take the narrow symbol from `Decimal.FormatStyle.Currency(...).presentation(.narrow)` (the same style `money` uses), code as fallback |

Tests: `LocaleDisplayTests` adds `currencySymbol(locale: us) == "¥"` and USD → `$`; `LocaleDisplayR2Tests`
`testYuanAmountsRelabelsOnlyOutsideChineseAndNeverTwice` asserted `CN¥30.00` / `CN¥1.20`, which contradicted US r2's
own `testMoneyKeepsChineseLookAndNamesTheCurrencyInEnglish` (never `CN`); now `¥30.00` and no `CN`. Stale `CN¥` doc
comments updated (E1Money, ProfileOrderYuan, external game prices, coop summary, topic price, wallet, checker).
MP sections / copy / order / identifiers unchanged.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_typography_lint` PASS,
`check_design_consistency` PASS (locale money 0, manual paging 18, 189 allowed), `contract_ratchet --check` 46 failing,
baseline 46, **new 0**.

### Not done (next run)
- Simulator look at the next sweep: `en-e4-wallet-balance` hero / rows now `¥128.50` (was `CN¥`), channel chat sender
  face (`d4-channel-chat`), run 63 page states without the card (`mp-states`), run 61 state action size.
- Loading rows: `ProgressView` as a direct List row still draws a white card (137 candidate sites, e.g.
  `TicketWalletView.swift:45`); same rule as states once the sweep confirms run 63 batch 1 reads right.
- Open for the coordinator (run 46 row): Retry prominence — `.bordered` (kit) vs `.borderedProminent` (首页 offline).
- manual paging debt (18): tests-first sites only (run 43 list); leave for a lane that can run Swift.
- **One switch colour = MP green** (run 49 row): waiting on the coordinator / owner (green over brand).

## Continue run 66 (2026-11-29, merged combined-r7)

Merge clean (50 files). New sweep **d70797fe2** (01:51Z) includes runs 61–63. Read `mp-states/sheet-en.jpg`:

- **Run 63 page states without the card: verified.** `en-e4-tickets-error`, `en-e4-tickets-guest`,
  `en-r3-roam-routes-empty` and `en-d4-badges-error` sit on the plain grouped background, no white row card (row closed).
- **Run 61 state action size: NOT fixed on screen.** "Search again" (`en-d2-search-empty`), "Back to map"
  (`en-r3-roam-routes-empty`) and "See activities" (`en-d2-home-empty`) are still mini pills next to the kit's large
  Retry / Sign in on the same sheet. Cause: `ContentUnavailableView` sets its own control size on its `actions:`, so the
  run 61 `.controlSize(.large)` on the state view's chain never reaches the buttons; the kit sites that render large
  (`CYStateActionButton`, `TicketWalletIssueView`) put the size on the button itself.

### Batch 1 — the state size inside the actions (`CYStateActions`)

| Where (MP → native) · level | Change |
|---|---|
| — design kit `App/DesignSystem/CYStateKit.swift` | New `CYStateActions { … }`: the `actions:` content with `.controlSize(.large)` applied inside, where it wins over the system view's own size. Prominence stays per button |
| 236 page-level `ContentUnavailableView`s with a control in `actions:`, 158 player files (every run 61 site: home feed empty / failed, search empty, official routes empty / failed, club, mine, activity, journey, publish states) · B/C | `} actions: {` … `}.controlSize(.large)` → `} actions: { CYStateActions {` … `} }`; the ineffective chain modifier removed. Merchant states (19, no size set) left out of scope |

MP sections / copy keys / identifiers / actions / prominence unchanged; size only.

Checker: **state action size** no longer accepts `.controlSize(.large)` on the state view's chain — only inside
`actions:` (`CYStateActions`, `CYStateActionButton`, or on an action). Self-test: the pre-fix tree (run 61 shape) fails
at every one of the 236 wrapped sites.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS
(state action size 0, state card 0, manual paging 18, 189 allowed), `contract_ratchet --check` 46 failing, baseline 46,
**new 0** after the same three byte-hash re-pins run 61 needed, one-line reason each (only the `CYStateActions` wrap
changed the span): `test_activity_publishing_wizard` SUFFIX_SHA, `test_club_leaderboard_member_navigation` customers
span, `test_global_search_category_recovery` CURRENT_VIEW_SHA256.

### Not done (next run)
- Simulator look at the next sweep: state actions now large on `mp-states` (`d2-search-empty` "Search again",
  `r3-roam-routes-empty` "Back to map", `d2-home-empty` "See activities"); `en-e4-wallet-balance` `¥128.50` (run 65);
  channel chat sender face `d4-channel-chat` (run 64).
- 首页 `d2-home-failed` 编辑精选 inline "Retry" is a section-level row button (not a `ContentUnavailableView`); still a
  small pill — check against the kit once the page states read right.
- Loading rows: `ProgressView` as a direct List row still draws a white card (137 candidate sites, e.g.
  `TicketWalletView.swift:45`); run 63 page states are now verified, so this is next.
- Open for the coordinator (run 46 row): Retry prominence — `.bordered` (kit) vs `.borderedProminent` (首页 offline).
- manual paging debt (18): tests-first sites only (run 43 list); leave for a lane that can run Swift.
- **One switch colour = MP green** (run 49 row): waiting on the coordinator / owner (green over brand).

## Continue run 67 (2026-11-29, merged combined-r7)

Merge clean (42 files). Sweep is still **d70797fe2** (01:51Z), so the run 64–66 looks (state actions large, `¥128.50`,
channel sender face) wait for the next sweep. Run 63 page states were verified on that sweep (run 66), so the run 66
Not done row "Loading rows" is next.

### Batch 1 — one look for a page-level loading row (no white row card)

Seen in `mp-states/sheet-en.jpg` (d70797fe2) next to the verified states: the ticket wallet's error / guest states sit on
the grouped page, but its loading row (`TicketWalletView.swift:45`, a centred `ProgressView` as a direct `List` row)
still drew a white inset row card, so the same page switched look between loading and failed. Same cause as run 63:
a direct `List` / `Form` row gets the row card.

| Where (MP → native) · level | Change |
|---|---|
| 112 page-level loaders that are a direct `List` / `Form` row (not inside a `Section`, `ForEach`, stack or overlay), 82 player files: centred `ProgressView { MP loading words }.frame(maxWidth: .infinity)` (90), `CYLoadingState` (19), `CYLoadingStateView` (2) — ticket wallet, wallet ledgers / income analysis, workshop library / package / license, club enroll / ops / roster, growth, team, free-explore bundle, publishing collaborators, passes, coupons, favourites … · B/C | `.listRowBackground(Color.clear)` appended to the loader's modifier chain: the spinner and its MP loading words sit on the page like the page's empty / error / signed-out states |

Not changed: bare inline `ProgressView()` status rows among other Form rows (e.g. `WorkshopPaidInstallView` submitting
/ paging spinners, not centred, not the page's loader) and loaders inside a `Section` (section-level, keep the card,
same rule as states). MP sections / loading words / identifiers / order unchanged; background only.

New checker kind **loading card** (the `state card` parser, parameterised): `ProgressView` (not `ProgressView(value:`,
a meter) centred with `.frame(maxWidth: .infinity)`, or `CYLoadingState` / `CYLoadingStateView`, as a direct `List` /
`Form` row with no `.listRowBackground` in its chain. Baseline 0, nothing allowed. Self-test: the pre-fix tree fails at
112 sites in 82 files (e.g. `TicketWalletView.swift:45`).

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_typography_lint` PASS,
`check_design_consistency` PASS (loading card 0, state card 0, state action size 0, manual paging 18, 189 allowed),
`contract_ratchet --check` 46 failing, baseline 46, **new 0** after the same three byte-hash re-pins as run 66, one-line
reason each (only the appended `.listRowBackground(Color.clear)` changed the span): `test_activity_publishing_wizard`
SUFFIX_SHA, `test_club_leaderboard_member_navigation` customers span, `test_workshop_protected_text_lifecycle`
`WorkshopPaidInstalledTextView` hash.

### Not done (next run)
- Simulator look at the next sweep: ticket wallet loading on the page (no card); state actions large on `mp-states`
  (run 66); `en-e4-wallet-balance` `¥128.50` (run 65); channel chat sender face `d4-channel-chat` (run 64).
- 首页 `d2-home-failed` 编辑精选 inline "Retry" is a section-level row button (not a `ContentUnavailableView`); still a
  small pill — check against the kit once the page states read right.
- Open for the coordinator (run 46 row): Retry prominence — `.bordered` (kit) vs `.borderedProminent` (首页 offline).
- manual paging debt (18): tests-first sites only (run 43 list); leave for a lane that can run Swift.
- **One switch colour = MP green** (run 49 row): waiting on the coordinator / owner (green over brand).

## Continue run 68 (2026-11-29, merged combined-r7)

Merge clean. Sweep is still **d70797fe2** (01:51Z): no new coordinator row for this lane; the run 64–67 looks wait for the
next sweep. Took the run 67 Not done row "首页 `d2-home-failed` 编辑精选 inline Retry".

### Batch 1 — a failed rail is the kit's section error (`CYInlineError`)

Seen in `mp-states/en-d2-home-failed.jpg` (d70797fe2): 编辑精选 failure was a hand-rolled row (grey
`exclamationmark.triangle` subheadline + a `.bordered` pill "Retry"), while every other section failure (coop invite,
registration participants, nearby merchant, play meeting info, publishing modes) uses the kit's `CYInlineError`
(red `exclamationmark.circle` footnote + borderless Retry). Same page state, two looks.

| Where (MP → native) · level | Change |
|---|---|
| — design kit `App/DesignSystem/CYSharedStates.swift` | `CYInlineError(text:retryTitle:retryIdentifier:onRetry:)`: a message from another strings table (`Text`) and a stable id on the retry button. With a retry the element is `.contain` (label + Retry button stay separate for VoiceOver / UI tests); without one it stays `.combine` |
| `pages/index/index` cy-error (wxml:92) → `App/HomeFeedView.swift` `retry(_:id:action:)` · A | 编辑精选 / 附近活动 / 即将上线 rail failures and the feed stream failure render `CYInlineError`; MP copy (`mpfresh.home.sectionFailed.*` / `streamFailed.*`), "homeFeed.retry" title and `homeFeed.retry.<id>` button ids (UI test `homeFeed.retry.page`) unchanged |

MP sections / order / copy unchanged; look only.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS,
`contract_ratchet --check` 46 failing, baseline 46, **new 0** (no re-pins needed).

### Batch 2 — the other hand-rolled section failures

| Where (MP → native) · level | Change |
|---|---|
| — kit `CYInlineError(text:…)` | + `retryText: Text?` (retry title from another table, e.g. MemberProfile 重新加载 / Reload) |
| `pages/index/index` continuation read failed → `App/HomeSearchTabParityViews.swift` · A | failed branch = `CYInlineError` (ids `homeIndex.continuation.availability.failed` / `.retry` kept); the info / unavailable notes stay a secondary footnote |
| city favourites failed → `App/PlayerGapViews.swift` · B | `CYInlineError` with 重试; ids `playerGap.cityFavorites.failed` / `.retry` kept |
| `pages/member/index` card failed → `App/MemberHomeHeader.swift` · A | failed / unavailable = `CYInlineError` (MP 重新加载, id `member.card.retry`); signed-out stays a plain secondary line (not an error) |

Left on purpose: `ProfileEditView.swift:749` and `NativeChannelNotificationConversationView.swift:268` are form save /
validation errors with the page's own large retry or save button, not section load failures.

### Not done (next run)
- Simulator look at the next sweep: Home rail failure in the kit look (`d2-home-failed`); ticket wallet loading on the page
  (run 67); state actions large on `mp-states` (run 66); `en-e4-wallet-balance` `¥128.50` (run 65); `d4-channel-chat` (run 64).
- Checker kind "section error" (a `Label` with `exclamationmark.triangle` followed by a retry `Button` in a List row →
  `CYInlineError`), then sweep other glyphs (`exclamationmark.circle`, `wifi.exclamationmark`) for the same shape.
- Open for the coordinator (run 46 row): Retry prominence — `.bordered` (kit) vs `.borderedProminent` (首页 offline).
- manual paging debt (18): tests-first sites only (run 43 list); leave for a lane that can run Swift.
- **One switch colour = MP green** (run 49 row): waiting on the coordinator / owner (green over brand).

### Run 68b (twin run, rebased onto run 68 batches 1–2 above; 首页 rails, 城市 favourites and the 我的 card keep their `CYInlineError`)

Same Not done row "首页 `d2-home-failed` 编辑精选 inline Retry … check against the kit" (`mp-states/zh-Hans-d2-home-failed.jpg`: 编辑精选加载失败 as a grey
triangle line, then a small blue 重试 pill). Checking it against the kit showed the kit had no section-level failure
at all (`ContentUnavailableView` for a page, `CYInlineError` red footnote for a form error), so every page drew its own:
22 hand-made "label + retry" sites in six looks (triangle vs circle, secondary vs red vs orange, footnote / subheadline /
headline / body, `.bordered` / `.borderless` / plain / `.borderedProminent`, one row vs stacked, two List rows vs one).

### Batch 1 — one section-level load failure (`CYSectionFailure`)

New kit view `App/DesignSystem/CYSharedStates.swift` `CYSectionFailure { message } actions: { Button(...) }`: drawn
**exactly as `CYInlineError`** (run 68 above made that the section-error look; rebased onto it, so there is one look):
red `exclamationmark.circle` footnote, borderless footnote retry with a 44 pt row, side by side when it fits, stacked
otherwise. It is the variant for callers that own the retry `Button` (its action, identifier, disabled state or a
hidden retry); `CYInlineError(text:retryIdentifier:)` from run 68 covers the simple case (首页 rails keep it). UI test
ids (`member.card.retry`, `roam.home.peek.teamsRetry`, `club.topic.stats.retry` …) unchanged; container ids kept on the
wrapper (`.contain`).

| MP page → native view · level | Before | Now |
|---|---|---|
| club topic stats → `ClubTopicStatsRetryRow` · B | one HStack row, bordered regular | kit |
| club ops event series → `ClubOpsEventSeriesInlineRows` · C | body secondary, bordered regular | kit |
| 漫游 peek teams failed → `RoamHomeTabsView` · A chrome sheet | `.meta` secondary, plain button 44 pt | kit |
| creator intro examples → `TemplateAuthoringIntroExperience` · B | footnote **red**, bordered | kit |
| team orient board ranking / progress → `TeamOrientBoardView.failureRow` · B | **red filled** triangle, ViewThatFits row | kit |
| invoice stale list → `InvoiceLaunchPresentation` · C | **orange** triangle row + plain button row | kit (one row) |
| project carry picker → `ProjectInitialStateCarryPicker` · C | **red** circle row + borderless row | kit |
| public roster revoked → `ClubPublicRosterView` · B | **red** triangle row + plain row | kit |
| free-explore bundle load → `FreeExploreBundleLaunchView` · C | triangle row + plain row (hidden when ledger off) | kit (retry still hidden when ledger off) |
| wallet income analysis partial → `WalletIncomeAnalysisView` · C | circle + bordered | kit |
| wallet income analysis failed (page) → `WalletIncomeAnalysisView` · C | headline label row + large prominent row in white cards | page state: `ContentUnavailableView` + `CYStateActions`, `.listRowBackground(Color.clear)` (run 63 look) |

MP sections, copy keys, order, identifiers and actions unchanged; look only.

New checker kind **section failure**: a `Label` with the `exclamationmark.triangle` / `.circle` glyph followed within 7
lines by a retry `Button` (retry / 重试), not inside a `ContentUnavailableView`, outside App/DesignSystem. Baseline 0.
Allowed (reasons in the baseline): action / command failures that are not a section load — privacy revoke retry
(`AccountComplianceViews`), club governance save / submit / preview (`ClubGovernanceCommandForm` ×3), invite history
issue view, place-sheet command refusal (`RoamPOIActions` ×2), passport private-tool issue with retry + dismiss.
Self-test: the pre-fix `HomeFeedView.swift` fails at line 491.

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_typography_lint` PASS,
`check_design_consistency` PASS (section failure 0, loading card 0, state card 0, manual paging 18, 197 allowed),
`contract_ratchet --check` 46 failing, baseline 46, **new 0** (no re-pins needed).

### Not done (next run)
- Simulator look at the next sweep: 首页 `d2-home-failed` rails in the kit section-error look; club / 我的 / roam / wallet section failures in the same look; ticket
  wallet loading on the page (run 67); state actions large on `mp-states` (run 66); `en-e4-wallet-balance` `¥128.50`
  (run 65); channel chat sender face `d4-channel-chat` (run 64).
- The run 68 batch 2 Not done "checker kind section error" is this run's `section failure` kind (triangle and circle
  glyphs); `wifi.exclamationmark` / `wifi.slash` offline variants are next.
- Offline variant of the 我的 card (`MemberHomeHeader` `wifi.slash` + bordered regular 重试) still hand-made; fold into
  `CYSectionFailure` with an icon parameter once the section-failure look is seen on the sweep.
- Open for the coordinator (run 46 row): Retry prominence — `.bordered` (kit) vs `.borderedProminent` (首页 offline).
- manual paging debt (18): tests-first sites only (run 43 list); leave for a lane that can run Swift.
- **One switch colour = MP green** (run 49 row): waiting on the coordinator / owner (green over brand).

## Continue run 69 (2026-11-29, merged combined-r7)

Merge clean. New sweep **8b103a0d8** (02:51Z) does not yet contain runs 68 / 68b, so the section-failure look waits for
the next sweep. Confirmed on 8b103a0d8: run 65 `mp-mine/en-e4-wallet-balance.jpg` reads `¥128.50` / `+¥58.00` (one
currency glyph in English) — closed. Took the run 68b Not done rows "offline variants (`wifi.slash` /
`wifi.exclamationmark`)" and "offline variant of the 我的 card".

### Batch 1 — offline section failure in the kit look; checker sees `systemImage:` labels and the wifi glyphs

| Where (MP → native) · level | Before | Now |
|---|---|---|
| — kit `App/DesignSystem/CYSharedStates.swift` `CYSectionFailure` | error only | + `offline: Bool = false`: secondary `wifi.slash` footnote, same borderless retry — exactly the kit offline look (`CYOfflineBanner` / `CYOfflineStrip`); explicit init |
| `pages/member/index` card offline → `MemberHomeHeader` · B | secondary label, **bordered** 重试 stacked | `CYSectionFailure(offline: true)` (id `member.card.offline` kept) |
| passport stamps offline / failed → `PassportView` · B | two hand HStacks (secondary wifi / default circle) | kit offline / kit error (ids `passport.stamps.offline` / `.error` kept) |
| IM list refresh failed, rows kept → `MessagingComponents.MessagingRefreshKeptNotice` · B | subheadline `wifi.exclamationmark`, small bordered | kit offline (ids kept) |
| topic keys load failed → `ProjectEditTopicKeysRow` · C | red circle row + borderless row | kit (one row) |
| G6 revenue unavailable → `G6CapabilityViews` · C | secondary circle HStack + plain button | kit |
| IM review record failed → `IMDriftEntries` · C | **orange** triangle row + plain row | kit |
| roam local history unreadable → `RoamHistoryViews` · B | meta secondary circle + plain row | kit |
| `pages/topic/pricing/partner` cy-error → `PublisherLifecycleViews` · C | secondary triangle row + **large bordered** row | kit (ids `publisher.partner.error` / `.retry` kept) |
| map public layers next page failed → `MapPublicLayerSectionView` · A chrome | meta triangle + **borderedProminent** | kit (id kept) |
| `scene-roam-task-list` `task-stale` → `RoamOfficialTasksView.RoamTasksStaleLine` · B | hand ViewThatFits, secondary triangle, semibold retry | kit (retry label / id kept) |
| map sheet next page failed → `SearchMapResultsCapsule` · A chrome | headline circle + bordered | kit (id kept) |

MP sections, copy keys, order, identifiers and actions unchanged; look only.

Checker `section failure` now also matches `Label(…, systemImage: "…")` (the first scan only saw `Image(systemName:)`,
so `PassportView` slipped) and the glyphs `wifi.slash` / `wifi.exclamationmark`. New allowed (command failures, not a
section load): stamp exchange (`NativeStampCaptureView`), share-link publish (`RoamShareLinkRow`), workshop submission
(`WorkshopCreatorPendingView`). Baselined debt 4 (title + a detail line + retry; the kit has no detail slot yet):
`MessagingHistoryView` ChatEarlierFailure, `RoamLiveSessionView` nearby read, `SearchMapExplorerView` pagination (+
sign-in branch), `SearchMapResultsCapsule` refresh failed.

### Not done (next run)
- Section failure with a detail line (4 baselined): add a `detail` slot to `CYSectionFailure` (secondary footnote under the
  message) and fold the four sites in; then ratchet the baseline to 0.
- Simulator look at the next sweep: 首页 `d2-home-failed` rails, club / 我的 / roam / wallet / passport section failures,
  我的 card offline; ticket wallet loading (run 67); state actions large on `mp-states` (run 66); `d4-channel-chat` (run 64).
- Open for the coordinator (run 46 row): Retry prominence — `.bordered` (kit) vs `.borderedProminent` (首页 offline).
- manual paging debt (18): tests-first sites only (run 43 list); leave for a lane that can run Swift.
- **One switch colour = MP green** (run 49 row): waiting on the coordinator / owner (green over brand).

## Continue run 70 (2026-11-29, merged combined-r7)

Merge clean. No new sweep since **8b103a0d8** (02:51Z), so no new coordinator rows for this lane and the sweep-gated rows
still wait. Took the run 69 Not done row "section failure with a detail line".

### Batch 1 — `CYSectionFailure(detail:)`; the last 4 hand-made section failures folded in; baseline 0

| Where (MP → native) · level | Before | Now |
|---|---|---|
| — kit `App/DesignSystem/CYSharedStates.swift` `CYSectionFailure` | message + retry only | + `detail: Text? = nil`: secondary footnote under the message (MP cy-inline-error `sub`), both looks |
| `subpackageB/pages/im/chat/index.wxml:31` cy-inline-error 更早消息没有加载 · sub · 重试 → `MessagingHistoryView.ChatEarlierFailure` · B | headline `wifi.exclamationmark` + subheadline + **bordered** retry in a grey card | kit (detail = reason; ids `messaging.history.earlierError` / `.earlier` kept) |
| roam live nearby read failed → `RoamLiveSessionView` nearby section · A | per-read triangle Labels + body hint + plain retry | kit (which reads failed as the message, hint as detail; ids kept, `roam.liveRead.failed` now on the whole state) |
| map activity next page failed / partial sign-in → `SearchMapExplorerView` · A chrome | circle Label + footnote + 44pt buttons | kit (detail "rows kept"; sign-in branch kept; ids kept) |
| map sheet refresh failed → `SearchMapResultsCapsule` · A chrome | headline circle + subheadline + **bordered** retry | kit (detail kept; id kept) |

MP sections, copy keys, order and actions unchanged; look only. Baseline `section failure` 4 → **0** (`--update`).

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency` PASS (section failure 0, manual paging 18), `contract_ratchet --check` 46 failing, baseline 46, **new 0** after one re-pin of `SearchMapExplorerView` in `test_global_search_category_recovery` (this run touched it; reason line added).

### Not done (next run)
- Simulator look at the next sweep: 首页 `d2-home-failed` rails, club / 我的 / roam / wallet / passport section failures,
  我的 card offline, chat earlier-failed and map sheet refresh-failed in the kit look; ticket wallet loading (run 67);
  state actions large on `mp-states` (run 66); `d4-channel-chat` (run 64).
- Open for the coordinator (run 46 row): Retry prominence — `.bordered` (kit) vs `.borderedProminent` (首页 offline).
- manual paging debt (18): tests-first sites only (run 43 list); leave for a lane that can run Swift.
- **One switch colour = MP green** (run 49 row): waiting on the coordinator / owner (green over brand).

## Continue run 71 (2026-11-29, merged combined-r7)

Merge clean. No new sweep since **8b103a0d8** (02:51Z), so no new coordinator rows and the sweep-gated rows still wait.
Every gate kind is at 0 baselined debt except manual paging (18, needs Swift). Re-scanned for the next cross-screen
difference: **one action, two English words.** zh 重试 is "Retry" in the kit (`action.retry`) and 64 catalog keys, but
"Try again" in 54 keys and 6 verbatim `("重试", "Try again")` pairs, so a player meets both words for the same button
(wallet, friends, channels, roam capsule, badge wall, bundles …). zh is unchanged.

### Batch 1 — new kind `retry word`; first 5 catalogs (≤10 files per push, OWNER GOAL 11-29)

| Where · level | Before | Now |
|---|---|---|
| — gate `tools/check_design_consistency.py` kind **retry word** | — | a non-merchant `Resources/**/*.xcstrings` entry whose zh-Hans is exactly 重试 must read "Retry" in en; a player Swift line must not pair "重试" with "Try again" (再试一次 keeps "Try again"). Baselined 45 (the rest of this run's list) |
| `BundleCommerce` `bundle.redeem.retry`, `bundle.voucher.retry` · B | Try again | Retry |
| `NativeChannelNotification` `d7.channelNotify.recovery.retry` / `.checkAndRetry` · C | Try again | Retry |
| `NativeFriendRemoval` `friendRemoval.retryOriginal` / `.retryConfirm` · C | Try again | Retry |
| `WP07Commerce` `wp07.coupon.retry` / `wp07.group.retry` · B | Try again | Retry |
| `NativeFriend` `friend.retryOriginal` · B | Try again | Retry |

Keys, zh copy, identifiers and actions unchanged; English wording only.

### Batch 2a — `Localizable.xcstrings` 21 keys + their manifests

| Where · level | Before | Now |
|---|---|---|
| `Localizable` 21 keys: creatorContent / creatorStudio, closew5d.state, d7.channelActivity / Audit / Moderation (×2) / Personal (×2) / Roles (×2) / chatInfo / deliveryLog / friendInvite / rowActions, im.safety.retrySame, playkit / playx.retryExact, roam.capsule / roam.goals.retryOriginal, ticketWallet.focus.retry · B/C | Try again | Retry |
| manifests pinning them: `docs/creator-content-localizations.json`, `docs/release/ui-strings-subpackageA-pages-myproject-index.json`, `tools/build_roam_private_tools_localizations.py` (`--check` PASS) | Try again | Retry |

`retry word` baseline 45 → 24.

### Batch 2b — `Localizable.xcstrings` last 5 keys + their manifests + UI test

| Where · level | Before | Now |
|---|---|---|
| `wallet.retry` (earnings, income detail, withdrawals) · C | Try again | Retry (+ `docs/release/ui-strings-…-earnings-index.json`, `…-income-detail-income-detail.json`; `Tests/AppUITests/WalletCommerceFlowTests.swift` `buttons["Retry"]`) |
| `club.ops.retryRead` (club create / edit) · C | Try again | Retry (+ `ui-strings-pages-club-create-index.json`, `…-club-edit-index.json`) |
| `badgeWall.state.retry` · B | Try again | Retry (+ `ui-strings-subpackageP3-pages-badge-wall-index-index.json`) |
| `play.retry` · A | Try again | Retry (+ `docs/play-localizations.json`) |
| `rewardCoupon.retry` · B | Try again | Retry (+ `docs/port/strings/mp-r3-publish.json`) |

`retry word` baseline 24 → 19; `Localizable.xcstrings` clean.

### Batch 3a — 6 single-key catalogs

| Where · level | Before | Now |
|---|---|---|
| `ClubParticipationTrend` `club.trend.retry` · C | Try again | Retry |
| `CreatorIntroExamples` `creatorIntro.retry` · B | Try again | Retry (`test_template_intro_page_ready` OK; its manifest pins the Localizable twin 重试示例, unchanged) |
| `FreeExploreBundleLaunch` `retry`, `InvoiceLaunchUI` `retry` · C | Try again | Retry |
| `NativeBlacklist` `blacklist.retry` · C | Try again | Retry |
| `WalletEarningsOverview` `wallet.earnings.stages.retry` · C | Try again | Retry (+ `docs/release/ui-strings-…-earnings-index.json`) |

`retry word` baseline 19 → 13.

### Batch 3b — 7 single-key catalogs

| Where · level | Before | Now |
|---|---|---|
| `NativeChannelManagement` `retryOriginal`, `NativeChannelProgress` `d7.channelProgress.retryOriginal` · C | Try again | Retry |
| `NativeFriendDirectory` `friendDirectory.retryPage`, `NativeFriendMetadata` `friendMeta.retryCleanup` · B/C | Try again | Retry |
| `PlayFullStory` `chapterStory.image.retry`, `PlayRecovery` `pack.reload` · A | Try again | Retry |
| `ProjectNodeTemplateCreation` `projectNodeCreate.retryRead` · C | Try again | Retry |

No manifest pins these keys. `retry word` baseline 13 → 6 (catalogs clean).

### Not done (next run)
- **retry word** batch 3c: the 6 verbatim pairs (ActivityHostCancelView ×2, BundlePayResultView,
  CooperationContextualViews, CooperationInviteDetailView, GameplayPresetSection); then 0.
- Simulator look at the next sweep (run 70 list); Retry prominence (run 46, coordinator); manual paging 18 (Swift);
  switch colour (owner).

## Continue run 72 (2026-11-29, merged combined-r7; on top of the twin's run 71 batches 2a–3b)

No new sweep since **8b103a0d8** (02:51Z). The twin pushed 3a and 3b while this run worked the same rows, so this run
kept only batch 3c.

### Batch 3c: the 6 verbatim pairs (5 Swift files + baseline + receipt)

| Where · level | Before | Now |
|---|---|---|
| `ActivityHostCancelView.swift:308,312` (button + a11y label) · C | `("重试", "Try again")` | `("重试", "Retry")` |
| `BundlePayResultView.swift:66` failed action · B | Try again | Retry |
| `CooperationContextualViews.swift:215`, `CooperationInviteDetailView.swift:341` · C | Try again | Retry |
| `GameplayPresetSection.swift:86` · C | Try again | Retry |

No test or manifest pins these pairs (grep of `Tests/`, `tools/`, `docs/`). zh copy and actions are unchanged.
`retry word` 6 → **0 baselined**. Gates: design consistency PASS, a11y 0 new, contract ratchet new 0.

### Not done (next run)
- Every gate kind is at 0 except manual paging (18, needs Swift). Re-scan for the next cross-screen difference.
  Run 72 scan of common action words across non-merchant catalogs: 取消 Cancel 97/97, 完成 Done 39/39, 保存 Save,
  加载更多 Load more, 登录 Sign in, 分享 Share and 编辑 Edit are each one word. Small leftovers to look at next: 查看全部
  "View all" ×1 vs "See All" ×1 (system: "See All"), 返回 "Go back" ×3 / "Return" ×1 vs "Back" ×31, 提交 "Send" ×1.
- Simulator look at the next sweep (run 70 list); Retry prominence (run 46, coordinator); switch colour (owner).

## Continue run 73 (2026-11-29, merged combined-r7, no conflicts)

No new sweep since **8b103a0d8** (02:51Z). Took the run 72 leftovers from the action-word scan.

### Back word: 返回 reads "Back" everywhere (5 files + 2 manifests)

| Where · level | Before | Now |
|---|---|---|
| `compliance.back` (`AccountCompliance.xcstrings` + `Localizable.xcstrings`; `AccountComplianceViews.swift:628`) · C | Go back | Back |
| `userinfo.missing.back` (`MPReviewedPageScreen.swift:1448`; + `docs/port/strings/mp-settings-r3.json`) · C | Go back | Back |
| `cloud21.mapPublic.return` (`MapPublicLayerCallerView.swift:95,98` verbatim fallback; + `docs/release/ui-strings-cloud-21.json`) · C | Return | Back |

No test pins these words (grep of `Tests/`, `tools/`). zh copy and actions are unchanged. Non-merchant 返回 is now Back 35/35.

### Checked, left as is
- 查看全部: the only "View all" is `merchantInsight.pool.all` (merchant, out of scope); the player key reads "See All".
- 提交 "Send" ×1 is `mp.feedback.submit` (feedback form). "Send" is the system word for sending feedback; kept.

### Not done (next run)
- Re-scan for the next cross-screen word / style difference (e.g. 确定 OK/Confirm, 关闭 Close/Done, 删除 Delete/Remove).
- Simulator look at the next sweep (run 70 list); Retry prominence (run 46, coordinator); manual paging 18 (Swift);
  switch colour (owner).

## Continue run 74 (2026-11-29, merged combined-r7, already up to date)

No new sweep since **8b103a0d8** (02:51Z). Ran the run 73 word scan (确定 / 关闭 / 删除 / 确认): each already reads one
word in context (关闭 Close 52; "Dismiss" ×2 are banner/island a11y actions, the system word; 删除 "Remove" ×3 are
friend / search history / preference removal, the system word for those). Then scanned every short zh catalog value
with more than one English rendering, and took the feature names and status words that should read one way.

### Feature name: 城市定向 reads "City orienteering" everywhere (2 catalogs, 3 UI tests, 2 manifests)

| Where · level | Before | Now |
|---|---|---|
| `城市定向`, `projectEdit.city`, `club.activityList.category.orientation`, `club.ops.value.城市定向` (`Localizable.xcstrings`) · C | City orientation | City orienteering |
| `workshopPaidProfessional.mode.CITY_ORIENTATION` (`WorkshopPaidProfessional.xcstrings`) · C | City orientation | City orienteering |

Player keys (play title, home feed, roam, tickets, Live Activity) already said "City orienteering" ×14. UI tests that
pinned the old word (`ProjectOwnedModeCopyFlowTests`, `ProjectOwnedEditorFlowTests`, `PublishingModesFlowTests`) and
`docs/project-edit-localizations.json`, `docs/club-operations-localizations.json` follow. zh copy unchanged.
Gates: scaffold PASS, design consistency PASS, a11y 0 new, contract ratchet new 0.

### Status word: 审核中 reads "Under review" everywhere (6 catalogs/files + 2 manifests)

| Where · level | Before | Now |
|---|---|---|
| `club.topic.status.reviewing`, `square.xcx.lifecycle.CHECKING` (`Localizable.xcstrings`) · B | In review | Under review |
| `editorKit.review.pending` (`EditorKit.xcstrings`), `ExternalGameReviewScreens.swift:150` inline pair · C | In review | Under review |
| `mapCore.state.inReview` (`MapCoreEntry.xcstrings`), `mapPublicLayers.markerState.inReview` (`MapPublicLayers.xcstrings`) · C | In review / In Review | Under review |
| `d7.webhook.inbound.inReview` (`NativeWebhook.xcstrings`) · C | In review | Under review |

"Under review" was already the word on 11 player keys (friend requests, nearby posts, templates, topics, payout,
bundle redeem). `docs/square-localizations.json` and `docs/parity/w2-07-localizations.json` (pinned by `test_w2_07_guide_parity`) follow. Merchant keys and `storeCharacter.badge.reviewing` (merchant
UI test pins it) are out of scope and unchanged. zh copy unchanged.

### Checked, left as is
- 已完成 Completed/Done, 进行中 In progress/Live/Running, 已核销 Checked in/Redeemed: the words differ by object
  (task done vs order completed; live session vs open sign-up; ticket check-in vs coupon redemption). Not unified.
- `club.topic.genericOps.confirmTitle` "Confirm: " is a prefix joined to the action title; reads right.

### Feature names and dialog word (3 catalogs + 1 manifest)

| Where · level | Before | Now |
|---|---|---|
| 自由探索: `mp.library.kind.free`, `roam.w208.entry.tag.free`, `ticketWallet.type.explore`, `roam.live.topic.tagFree` (`Localizable`), `liveActivity.explore.title` (widget) · B | Free explore / Free roam | Free exploration |
| 继续编辑 (discard dialog keep): `club.postEditExit.keep`, `profile.complaint.continueEditing`, `walkingAuthor.discard.cancel` · C | Keep Editing / Continue editing | Keep editing |
| 开始漫游 control widget: `widget.control.roam` (app + widget catalogs) | Start roam | Start Roaming (matches the App Intent and widget titles, title case as Apple shortcut titles) |

"Free exploration" was already the word ×15, "Keep editing" ×21. `squareWorkspace.resume` "Resume editing" and
`templateAuthor.continue` "Continue to editor" mean something else and stay. `docs/port/strings/mp-r3-roam.json`
follows. No test pins these words. zh copy unchanged. Gates: scaffold PASS, design consistency PASS, a11y 0 new,
contract ratchet new 0.

### Roam history and phone label (1 catalog, 1 UI test, 5 manifests)

| Where · level | Before | Now |
|---|---|---|
| 漫游记录: `roam.experience.history`, `roam.w208.passport.tile.history`, `u10.roamFinish.history` · B | Roaming history / Roam records | Roam history |
| 手机号 field: `registration.form.phone`, `profile.participants.phone`, `mp.seats.transfer.phone` · C | Mobile number | Phone number (US English; matches `profile.phone.title`, `playGap.sms.phone`) |

"Roam history" was already the entry word on Passport and the live "More" menu. `roamHistory.title` "Roam History"
(nav title case) and `roam.serverHistory.recordTitle` "Session record" are different objects and stay; short "Phone"
labels in ticket rows stay. Pins updated: `AcceptRoamHistoryFlowTests` en marker, `docs/roam-experience-localizations.json`,
`docs/profile-localizations.json`, `docs/registration-ui-localizations.json`, `docs/port/strings/fix-r8-play-roam.json`,
`docs/release/ui-strings-pages-activity-baoming-baoming.json` (pinned by `test_pages_activity_baoming_baoming`).
zh copy unchanged. Gates: scaffold PASS, design consistency PASS, a11y 0 new, contract ratchet new 0.

### Not done (next run)
- Next scan candidates: 待审核 Pending review vs Awaiting approval / Pending; 已拒绝 Rejected / Declined / Refused;
  nav title case check (`roamHistory.title` "Roam History" vs sentence-case titles) across tab/pushed titles.
- Simulator look at the next sweep (run 70 list); Retry prominence (run 46, coordinator); manual paging 18 (Swift);
  switch colour (owner).

## Continue run 75 (2026-11-29, merged combined-r7, already up to date; rebased on the twin's run 74b)

No new sweep or brief change since run 74. The twin run (9a343ca27) already took 自由探索 / 继续编辑 / 开始漫游; this run
adds what that commit left out.

| Where · level | Before | Now |
|---|---|---|
| `club.postEditExit.keep` source fragment (`Resources/ClubPostEditExitLocalizations.fragment.json`) · B | Keep Editing | Keep editing (the catalog already said so; the fragment would have restored the old word on regeneration) |
| 待审核 `review.pending` (`PublishClarity.xcstrings`; `TopicPublicationViews.swift:231`) · C | Waiting for review | Pending review (the word on the other 6 待审核 keys) |

Not pinned in tests/tools. zh unchanged. Gates: scaffold PASS, design consistency PASS, a11y 0 new, ratchet new 0.

### Checked, left as is
- 待审核 "Awaiting approval" (`d7.friendInvite.state.pendingReview`) and "Pending" (`projectSubmission.pending`,
  `publishModes.filter.pending` filter chips) are context words; kept.
- Note for the twin's `profile.complaint.continueEditing` change: the old value "Continue editing" also appears verbatim in
  `tools/run138_editor_readiness_contract.json` and `tools/run_targeted_native.py` (historic run scripts, not gates;
  the ratchet still reads new 0). Left as is.

### Not done (next run)
- Next word scan: 已拒绝 Rejected / Declined / Refused (漫游记录 and 手机号 done by the twin, cfd6acfeb).
- Simulator look at the next sweep (run 70 list); Retry prominence (run 46, coordinator); manual paging 18 (Swift);
  switch colour (owner).

## Continue run 76 (2026-11-29, merged combined-r7, already up to date)

No new sweep since **8b103a0d8** (02:51Z). Took the run 75 Not done word scan (已拒绝 / 未通过 / 已通过).

### Review and invitation status words (3 catalogs + 1 fragment)

| Where · level | Before | Now |
|---|---|---|
| 已拒绝 invitation `club.inviteFeedback.status.2` (`Localizable.xcstrings` + `ClubInvitationFeedbackLocalizations.fragment.json`; `ClubInvitationFeedbackView`) · C | Rejected | Declined (the word on the other 4 invitation keys: club join, cooperation invite, friend invite) |
| 未通过 review `review.rejected` (`PublishClarity.xcstrings`; `TopicPublicationViews.swift:234`) · C | Not passed | Not approved (the word on the other 11 未通过 review keys) |
| 已通过 review `review.passed` (same switch, `:233`) · C | Passed | Approved (pair of the row above; 已通过 reads Approved ×8 elsewhere) |
| 未通过 redemption `bundle.redeem.rejected` (`BundleCommerce.xcstrings`; `BundleRedeemResultView.swift:88`, sibling of "Under review") · B | Not accepted | Not approved |

No test, gate or manifest pins these values (grep of `Tests/`, `tools/*.py`, `docs/**/*.json`; `ClubInvitationFeedbackTests`
checks status ids/keys only). zh copy unchanged.

### Checked, left as is
- `playkit.result.notPassed` "Not passed" and `verify.state.passed` "Passed" are game / check results, not review states.
- `im.preview.refused` "Refused": the server refused to issue a media preview grant (beside "Not issued"); not a review.
- Filter chips `creatorContent.filter.rejected`, `publishModes.filter.rejected` "Rejected" are short filter words; kept.
- 拒绝 actions: "Decline" for invitations/requests, "Reject" for applicant/moderation, "Deny" for channel permission; each in context.

Gates: scaffold PASS, design consistency PASS, a11y 0 new, contract ratchet new 0 (46/46).

### Not done (next run)
- Next word scan: nav title case (`roamHistory.title` "Roam History" vs sentence-case pushed titles) across tab/pushed titles.
- Simulator look at the next sweep (run 70 list); Retry prominence (run 46, coordinator); manual paging 18 (Swift);
  switch colour (owner).

## Continue run 77 (2026-11-29, merged combined-r7, already up to date)

No new sweep since **8b103a0d8** (02:51Z). Took the run 76 Not done word scan (nav title case).

### Title case → sentence case on title keys (3 catalogs + 3 fragments)

Scan of every en `*title` / `*Title` key with 2–5 words: 1228 sentence case, 35 Title Case. Sentence case is the
house style (Apple HIG for nav titles in this app, e.g. "Under review", "Keep editing"), so the player titles move to it.
zh copy unchanged.

| Key(s) | Before | Now |
|---|---|---|
| `roamHistory.title` | Roam History | Roam history |
| `mapPublicLayers.title` (Localizable + MapPublicLayers), `mapPublicLayers.storyNode.navigationTitle` | Public Map Layers / Story Node Detail | Public map layers / Story node detail |
| `config.gameplay.title` (ConfigR4) | Choose Gameplay | Choose gameplay |
| `bundle.exitCases.title`, `bundle.receipt.title` + `participation.freeExploreBundle` + 自由探索权益, `bundle.units.title` | After-Sales Records / Free-Explore Bundle / Bundle Units | After-sales records / Free-explore bundle / Bundle units |
| `citystamp.messageTitle`, `ingame.channel.errorTitle` | A Note for You / Channel Unavailable | A note for you / Channel unavailable |
| `official.leaderboard(.title)`, `officialRoute.title` | Event Leaderboard / Official Routes | Event leaderboard / Official routes |
| `passOrder.refund.reasonTitle`, `registration.childAge.title`, `registration.hostResv.title` | Refund Reason / Child Age / Host Reservation | Refund reason / Child age / Host reservation |
| `topicPreview.title`, `topicPricing.perTicket.title`, `projectRuntimeEndings.title`, `gap.club.director.rowTitle` | Topic Template Preview / Per-Ticket Pricing / Run Endings / Activity Director | sentence case |

Fragments `docs/port/strings/gap-g1-player.json`, `gap-g2-ops.json`, `mp-r3-publish-b.json` updated with the catalog so a
re-port does not revert them. No test or gate pins these values (only Swift `// MARK` comments mention them).

### Checked, left as is
- App Intent titles (`appIntent.*` "Start Roaming", "Continue Story", "Open City Passport"): Shortcuts/Siri action names use title case.
- Proper names: "Welcome to Chein", "City Passport" (widget), "Post to Square", "Create with AI", "Now Playing" (system term),
  story title "The Ark at Tilanqiao".
- Merchant keys (`merchant*`, `merchantHost.*`): merchant is out of scope.

### Not done (next run)
- Next word scan: section header case (`*.section*` / `*.header*` keys) with the same scanner.
- Simulator look at the next sweep (run 70 list); Retry prominence (run 46, coordinator); manual paging 18 (Swift);
  switch colour (owner).

## Continue run 78 (2026-11-29, merged combined-r7, already up to date)

No new sweep since **8b103a0d8** (02:51Z). Took the run 77 Not done word scan (section header case).

### Section headers → sentence case (2 catalogs + 1 fragment)

Scan of every en `*section*` / `*header*` key with 2–5 words (merchant keys skipped): 124 keys, 118 already sentence
case. The rest, plus the Title Case siblings on the same screen, move to sentence case. zh copy unchanged.

| Where · level | Before | Now |
|---|---|---|
| `mapPublicLayers.storyNode.narrativeSection` / `parentSection` / `templateSection` (`MapPublicStoryNodeDetailView`) · B | Node Narrative / Parent Theme & Chapter / Node Template | Node narrative / Parent theme & chapter / Node template |
| same screen: `merchantsSection`, `openParentTheme`, `unavailable` · B | Associated Shops / Open Parent Theme Detail / Story Node Unavailable | Associated shops / Open parent theme / Story node unavailable |
| `orientScore.board.allSection` / `mineSection` (`OrientScoreGapViews`; Localizable + `docs/port/strings/gap-g1-player.json`) · B | All Ranks / My Rank | All scores (zh 全部成绩) / My rank |

No test, gate or tool pins these values (grep of `Tests/`, `tools/`, `docs/port`).

### Checked, left as is
- `aiCreation.section` "Start with AI": already sentence case (AI is an acronym).

### Not done (next run)
- Next word scan: `ContentUnavailableView` / error titles (`*unavailable*`, `*errorTitle*`, `*emptyTitle*`) case.
- Simulator look at the next sweep (run 70 list); Retry prominence (run 46, coordinator); manual paging 18 (Swift);
  switch colour (owner).

## Continue run 79 (2026-11-29, merged combined-r7, already up to date)

No new sweep since **8b103a0d8** (02:51Z). Took the run 78 Not done word scan (`ContentUnavailableView` / error titles).

### Error / empty titles: already consistent
Scan of every en value on `*unavailable*` / `*errorTitle*` / `*emptyTitle*` / `*failed*` keys (1475 keys, merchant skipped):
0 Title Case values left. Nothing to change.

### Odd-one-out action labels → the house form (1 catalog + 5 fragments + 1 tool + 1 Swift literal)
Same scanner widened to all 2–6 word en values, then grouped by action. Where one label differed from the many, it
moves to the majority. Settings / Photos / Maps / Calendar / Apple Wallet stay capitalised (Apple app names).

| Key · file | Before | Now | Majority |
|---|---|---|---|
| `nativeGames.retry`, `nativeGames.tryAgain` (+ `native-r2-games-a.json`) | Try Again | Try again | 18 × Try again |
| `topicPreview.viewDetail` (+ `gap-g1-player.json`) | View Details | View details | 7 × View details |
| `aiSafety.blocked.keepEditing` (+ `tools/add_fix_1128c_ai_showcase_localizations.py`), `App/ProjectEditView.swift:847` | Keep Editing | Keep editing | 35 × Keep editing |
| `club.ops.recheck` (+ `fix-r3-club-a.json`) | Check Again | Check again | 25 × Check again |
| `clubR8.settings.open` (+ `fix-r8-club.json`) | Open settings | Open Settings | 9 × Open Settings (app name) |
| `passport.stamps.seeAll` 查看全部 (+ `native-r2-story-audio.json`) | See All | View all | same zh 查看全部 reads View all |

zh copy unchanged. No test or gate pins these values (grep of `Tests/`, `tools/`).

### Checked, left as is
- Proper names and Apple app names: Privacy Policy, Terms of Service, Save to Photos, Open in Maps, Add to Calendar.
- Merchant inline literals (`MerchantAreaPopupCloseSurfaces.swift` "Keep Editing"): merchant is out of scope.
- Many other 2–3 word Title Case buttons (`gap.club.director.*`, `registration.hostResv.*`, `reportAppeal.*`,
  `playkit.*`): no conflicting majority on the same action; left for one screen-by-screen pass.

### Not done (next run)
- Next word scan: Title Case buttons per screen (`reportAppeal.*` Back to Edit / Check Later / Confirm Submit,
  `registration.hostResv.*`, `playkit.*` Submit Arrangement / Reveal Directly) → sentence case.
- Simulator look at the next sweep (run 70 list); Retry prominence (run 46, coordinator); manual paging 18 (Swift);
  switch colour (owner).

## Continue run 80 (2026-11-29, merged combined-r7, already up to date)

No new sweep since **8b103a0d8** (02:51Z). Took the run 79 Not done word scan (Title Case buttons per screen).

### Title Case labels → sentence case (1 file: `Resources/Localizable.xcstrings`, en only)
Each family's other keys already read sentence case (e.g. 42 of 46 `playkit.kind.*`, `reportAppeal.title.*`,
`registration.hostResv.title` "Host reservation", `gap.club.director.rowTitle` "Activity director"); the odd ones move
to the house form.

| Keys | Before → now |
|---|---|
| `gap.club.director.*` (11) | Chapter Release, Live Events, Preparation Overview, Role Assignment, Targeted Broadcast, Team Progress, Session Tools, Assign Leader, Notify Session Members, Edit & Resubmit, Roster & Verification → sentence case |
| `playkit.kind.imageGuess / jigsaw / scratchCard / trueFalse` | Image Guess, Jigsaw Puzzle, Scratch Card, True or False → Image guess, Jigsaw puzzle, Scratch card, True or false |
| `playkit.jigsaw.submit`, `playkit.scratch.revealDirect` | Submit Arrangement, Reveal Directly → Submit arrangement, Reveal directly |
| `registration.hostResv.cancel / deadline / request` | Cancel Request, Payment Deadline, Request Host → Cancel request, Payment deadline, Request host |
| `reportAppeal.backToEdit / checkLater / confirmSubmit / reasonLabel` | Back to Edit, Check Later, Confirm Submit, Appeal Reason → Back to edit, Check later, Confirm and submit, Appeal reason |

zh-Hans unchanged (checked key by key). No fragment, tool, Swift literal or test holds these values (grep).
Kept: `playkit.media.openSettings` "Open Settings" (app name), `playkit.d20.roll` "Roll D20" (die name).

### Not done (next run)
- Next word scan: Title Case labels in the remaining player catalogs (`Resources/*.xcstrings` other than Localizable).
- Simulator look at the next sweep (run 70 list); Retry prominence (run 46, coordinator); manual paging 18 (Swift);
  switch colour (owner).

## Continue run 81 (2026-11-29, merged combined-r7, already up to date)

No new sweep since **8b103a0d8** (02:51Z). Took the run 80 Not done word scan (Title Case labels in the player
catalogs other than `Localizable`). Scan: en values of 2–5 words, every non-small word capitalized, merchant catalogs
skipped; 29 hits.

### Title Case labels → sentence case (4 files)
| File | Before → now | Siblings |
|---|---|---|
| `Resources/MapPublicLayers.xcstrings` | City Board, Side Quest, Story Nodes → City board, Side quest, Story nodes | Activities, Stores, Themes, Roam POI |
| `Resources/UGCSafety.xcstrings` | Block & Hide Content, Report & Safety → Block & hide content, Report & safety | Block user, Report content, Submit report |
| `Resources/ConfigR4.xcstrings` | Delete Option → Delete option | Option %@ |
| `Tests/AppUITests/UGCSafetyFixtureFlowTests.swift:39` | button lookup follows the new label | — |

zh-Hans unchanged. Kept (proper names / screen names): Terms of Service, Privacy Policy, Go to Friends, Reopen in My
Projects, Continue with Apple In-App Purchase, Allowed IPs, Webhook URLs. Left for the creator lane (author-only rule
events): `nativeAttribute.event.*` (Session Start … Level Up, 15 values); `storeCharacter.title.*` is merchant (out).

### Not done (next run)
- → creator/author lane: `nativeAttribute.event.*` Title Case event names (NativeAttributeAuthor.xcstrings).
- Simulator look at the next sweep (run 70 list); Retry prominence (run 46, coordinator); manual paging 18 (Swift);
  switch colour (owner).

## Continue run 82 (2026-11-29, combined-r7 already merged)

No new sweep since **8b103a0d8** (02:51Z). Took a new word scan: one-word acknowledge / close labels across the player
catalogs (en `OK` / `Done` / `Dismiss` / `Got it` / `Close` against their zh). The house pairs: **Got it ↔ 知道了** (9),
**Done ↔ 完成** (39), **Close ↔ 关闭** (53), system alert **OK ↔ 好**.

### Odd ones out → house pair (2 catalogs)
| Key (used at) | Before → now |
|---|---|
| `common.done` (sheet toolbar `.confirmationAction`, 5 player uses e.g. `SocialGuideViews:63`, `TopicXcxSections:467`) | zh 知道了 → **完成** (toolbar Done is 完成 everywhere else) |
| `cy.state.offline.write.dismiss` (`CYStatusOfflineBanner:195`) | en Dismiss → **Got it** (zh 知道了) |
| `club.scan.ok` (`ClubDetailQuickActions:72`, result alert) | en OK → **Got it** (zh 知道了) |
| `club.scan.gotIt` (`ClubDetailQuickActions:67`, same view's other alert) | zh 我知道了 → **知道了** |
| `mapPublicLayers.status.ok / empty / idle` (`MapPublicLayerSectionView:338`, layer status line) | en OK / OK (Empty) / Idle → **Loaded / Loaded (no places here) / Not loaded yet** (zh 已加载 / 成功（当前范围无点位）/ 待查询) |

No test or tool pins these values (grep Tests / tools). Kept: `playkit.estimate.result.hit` Got it ↔ 猜中了 (a guess
result, not an acknowledge), `playx.prefab.boss.0` Understood ↔ 收到 (story line).

Gates: `generate_project` PASS, `check_scaffold` PASS, `check_a11y_lint` PASS (0 new), `check_design_consistency`
PASS (manual paging 18 baselined), `contract_ratchet --check` 46 failing, baseline 46, **new 0**.

### Cancel / back scan (same run, second push)
House pairs: **Cancel ↔ 取消** (97), **Back ↔ 返回** (35), **Skip ↔ 跳过** (11), **Later ↔ 稍后**. Odd ones out:
| Key (used at) | Before → now |
|---|---|
| `projectRuntimeEndings.exit` (`ProjectRuntimeEndingsSheet:67`, sheet `.cancellationAction`) | zh 退出 → **取消** (en Cancel) |
| `mpPublish.values.custom.cancel` (`ProjectEditRuntimeCustomValues:262`, sheet `.cancellationAction`) | zh 退出 → **取消** (en Cancel) |

Kept: `Not now` ↔ 暂不… / 先不… variants (each names its own action in zh, reads well); `Go back` ↔ 返回上一页 on
full-page dead-end states (a page action, not toolbar chrome); `publishModes.wizard.back` Back ↔ 上一步 (wizard step);
`zeroHP.copy.031` (author copy, creator lane). Gates re-run: all PASS, ratchet 46 / 46, **new 0**.

### Close / Confirm scan (same run, third push)
| Key (used at) | Before → now |
|---|---|
| `projectInitialState.exit` (`ProjectInitialStateEditor:148`, sheet `.cancellationAction` beside Done) | Close / 退出 → **Cancel / 取消** (same sheet pattern as the two above) |

Kept: `Confirm` ↔ 确认处理 / 确认提交 / 确认启用 (zh names the action; en Confirm reads fine), `im.safety.title` /
`sharedPlan.review.title` (nav titles), `playkit.accusation.collapse` Close ↔ 收起 (closes a clue card),
`playStoreDay.mask.close` (merchant, out), `roam.w208.entry.close` (no Swift use). Gates re-run: all PASS, ratchet
46 / 46, **new 0**.

### Not done (next run)
- → creator/author lane: `nativeAttribute.event.*` Title Case event names (NativeAttributeAuthor.xcstrings).
- Next word scan: Save / Submit / Send labels (Save ↔ 保存 / 提交; Submit ↔ 提交 / 确认提交; Send ↔ 发送 / 发布).
- Simulator look at the next sweep (run 70 list); Retry prominence (run 46, coordinator); manual paging 18 (Swift);
  switch colour (owner).

## Run 83 (2026-11-29): Save / Submit / Send word scan
House pairs: **Save ↔ 保存** (28), **Submit ↔ 提交** (16, 确认提交 on confirm sheets), **Send ↔ 发送** (7), **Publish ↔ 发布**,
**Saved ↔ 已收藏** for favourites. Odd ones out (1 catalog, `Localizable.xcstrings`):
| Key (used at) | Before → now |
|---|---|
| `parityB.circle.save` (`PlayerParityBViews:532`, sheet `.confirmationAction` beside Cancel) | zh 保存供给角色 → **保存** (toolbar Save; the nav title already names the pick) |
| `mp.feedback.submit` (`JourneyFeedbackSheet:128`, form button) | en Send → **Submit** (zh 提交) |
| `orientScore.review.send` (`MemberAreaPopupSurfaces:359`, confirm sheet) | en Send → **Submit** (zh 确认提交, same as the other confirm sheets) |

Kept: `i18nR3.favorite` Save ↔ 收藏 (pairs with Saved ↔ 已收藏); `square.cloud.bookmark` Bookmark ↔ 收藏 (feed bookmark);
`myProject.cta.topic` Publish ↔ 去发布 (CTA); `mp.vb.form.submit` / `memberPopup.reportAppealConfirmSheet.3` (zh names the
action); merchant Send keys (out of scope). Reverse scan (zh 保存/提交/发送/发布 with another en): only nav title
`publishModes.title` and `topicXcx.publisher.posted`, both correct.

### Delete / Remove / Edit scan (same run): no change
Delete ↔ 删除 (17), Remove ↔ 移除 (12), Edit ↔ 编辑 (11), Clear ↔ 清空 / 清除 (both read well). Kept: Remove ↔ 删除 for
friends and search history (`friendRemoval.confirm`, `search.r3.history.remove`, the WeChat idiom); Edit ↔ 去修改 / 返回修改
(CTAs); `workshopUpgrade.added/removed` 新增 / 移除 (diff pair); `playerGap.card.rename` 改名 vs `creatorEditor.keys.rename`
重命名 (one use each, no house form).

### Not done (next run)
- → creator/author lane: `nativeAttribute.event.*` Title Case event names (NativeAttributeAuthor.xcstrings).
- Next word scan: Open / View / Go (打开 / 查看 / 前往) labels.
- Simulator look at the next sweep (run 70 list); Retry prominence (run 46, coordinator); manual paging 18 (Swift);
  switch colour (owner).

## Run 84 (2026-11-29): Open / View / Go word scan
Merged combined-r7 (already up to date). No new sweep since **8b103a0d8** (02:51Z). House pairs: **Open ↔ 打开**,
**View … ↔ 查看…** (sentence case), **Open Settings ↔ 打开设置** (5 of 10 uses), **Go back ↔ 返回上一页** on dead-end pages.
Odd ones out (`Resources/Localizable.xcstrings`):
| Key (used at) | Before → now |
|---|---|
| `widget.control.open` (Control Center widget, app catalog copy) | zh 打开**城因**页面 → **打开城瘾页面** (brand typo; widget catalog and CFBundleDisplayName are 城瘾) |
| `nativeR2.mapHome.location.openSettings` (`RoamMapHomeSheet:260`) | zh 去设置 → **打开设置** |
| `playkit.media.openSettings` (`PlayKitSensorChallengeView:45`, `PlayKitPersonalForms:295/361`) | zh 去设置 → **打开设置** |
| `searchMap.openSettings` (`SearchMapExplorerGapView:106`) | zh 去设置 → **打开设置** |
| `d7.notifyPermission.settings` (`IMDriftEntries:105`) | zh 前往设置 → **打开设置** |
| `u10.roam.permission.settings` (`RoamHomeLocationNotice:26`) | Go to Settings / 去设置 → **Open Settings / 打开设置** (generator `tools/add_u10_screens_localizations.py` too) |
| `bundle.catalog.openTopic` (`MemberRound4Views:64`) | en View Topic → **View topic** (same as `nativeR2.mapHome.card.viewTopic`) |

Kept: status words where en "Open" is a state (营业中 / 进行中 / 处理中 / 开放中 — each reads right in its own row);
`Go` ↔ 走起 (roam start, brand voice); 去… CTAs (去探索 / 去报名 / 去分享, MP idiom for "go do"); `View` ↔ 视图 (a view-mode
picker label). Gates: all PASS; `contract_ratchet --check` 46 failing, baseline 46, **new 0**. → mp-journey (story on hold): `play.nr2.reader.viewRole` View Character → View character. Unused keys
`gap.club.coopPool.viewApplication`, `gap.square.viewTemplate` (Title Case, no Swift use) left alone.

### Not done (next run)
- → creator/author lane: `nativeAttribute.event.*` Title Case event names (NativeAttributeAuthor.xcstrings).
- → mp-journey: `play.nr2.reader.viewRole` sentence case.
- Next word scan: Done / OK / Got it (完成 / 好 / 知道了) acknowledgements.
- Simulator look at the next sweep (run 70 list); Retry prominence (run 46, coordinator); manual paging 18 (Swift);
  switch colour (owner).

## Run 85 (2026-11-29): Sign in / Sign out word scan
Merged combined-r7 (be7df0d03). No new sweep since **8b103a0d8** (02:51Z). Done / OK / Got it was already covered in
run 82, so took Sign in / Sign out. House pairs: **Sign in ↔ 登录** (24 buttons; 去登录 kept as the MP CTA idiom, 6),
**Sign in to see/view … ↔ 登录后查看…**, **Sign in to continue ↔ 请登录后继续** (5 of 9), **Sign in with Apple ↔ 通过 Apple
登录** (Apple's zh name, already used by the backend error catalog). Odd ones out:
| Key (used at) | Before → now |
|---|---|
| `projectEdit.signIn` (`ProjectEditLaunchView:14`, `ProjectEditView:465`) | en "Sign in to save your draft." → **Sign in to create a topic** (zh is the MP copy 登录后创建主题; title, no period) |
| `templateAuthor.signIn` (`TemplateAuthoringView:332`) | en "Sign in to create and keep your drafts." → **Sign in to edit play templates** (zh MP 登录后编辑玩法模板) |
| `club.gov.signedOut` (+ `ClubGovernanceLocalizations.fragment.json`, pinned equal by a contract test), `roam.signInRequired` (`RoamPassportHistoryView:22`, `RoamReceivedStampSectionView:15`) | zh 请先登录 → **请登录后继续** |
| `hostTip.signedOut` (`HostTipViews:32`) | zh 登录后继续 → **请登录后继续** |
| `auth.channels.appleNotConfigured`, `usApple.unavailable` | zh Apple 登录 → **通过 Apple 登录** |
| `member.media.signedOut` (`SettingsPrivacyLocationView:196`, MemberProfile) | zh 登录查看本人媒体 → **登录后查看我的媒体** |

Kept: `settings.signOut` 退出账号 (MP `shezhi.wxml` copy; the other two Sign out keys read 退出登录 in their own
contexts); `accountCollection.signInRequired` "saved collections" (three UI tests pin it and it reads right).
→ en-layout / release-readiness: `usApple.unavailable` says "not available in the US pilot yet" — check that a
Release player never sees the word "pilot".
Gates: `generate_project`, `check_scaffold`, `check_a11y_lint` (0 new), `check_design_consistency` PASS; `contract_ratchet --check` 46 / 46, **new 0**.

### Not done (next run)
- → creator/author lane: `nativeAttribute.event.*` Title Case event names (NativeAttributeAuthor.xcstrings).
- → mp-journey: `play.nr2.reader.viewRole` sentence case.
- Next word scan: Join / Leave (加入 / 退出) and Follow / Unfollow (关注 / 取消关注) labels.
- Simulator look at the next sweep (run 70 list); Retry prominence (run 46, coordinator); manual paging 18 (Swift);
  switch colour (owner).

### Share / Copy scan (same run, second push)
House pairs: **Share ↔ 分享** (10), **Copy ↔ 复制**, **Copy link ↔ 复制链接**, **Copied ↔ 已复制**. Odd ones out:
| Key (used at) | Before → now |
|---|---|
| `channel.message.copy` (`NativeChannelHistoryView:228`, message context menu) | zh 拷贝 → **复制** |
| `publisherPricing.share` (`PublisherLifecycleViews:519`, LabeledContent with a % value) | en Share → **Share rate** (zh 分成比例; "Share" read as a verb) |

Kept: `share.send` Share ↔ 转发 (`CYSquareShareSheet:61`; MP `pages/square/detail/index.wxml:112` owner note uses 转发).
Merchant keys out of scope. Gates re-run: all PASS, ratchet 46 / 46, **new 0**.

## Run 86 (2026-11-29): Join / Leave and Follow / Unfollow word scan
Merged combined-r7 (e1e314682). No new sweep since **8b103a0d8** (02:51Z). House pairs: **Join ↔ 加入**, **Leave ↔ 退出**
(club / team / waitlist), **Apply to join / Request to join ↔ 申请加入**, **Join requests ↔ 入会申请 / 入队申请**,
**Join method ↔ 加入方式** (MP `team` join page `tj-fact` 加入方式), **Follow / Following / Followers ↔ 关注 / 已关注 / 粉丝**
(MP `profile/index.wxml:83-87` 好友 / 关注 / 粉丝). Odd ones out:
| Key (used at) | Before → now |
|---|---|
| `social.followingCount` (`SocialPublicProfileView:299`, next to 粉丝) | zh 关注人数 → **关注** (MP profile stat label; generator `tools/add_social_localizations.py` too) |
| `d7.channelInvite.join` / `.joinFirst` (`NativeFriendChannelInviteEntry:161`) | en Join / Join first → **Request to join / Request to join first** (zh is 申请加入; same as `d7.teamInvite.requestJoin`) |
| `gap.team.applicants` | en Join Applications → **Join requests** (= `fixr8.team.applicants.title`) |
| `clubOpsJoin.failed` / `.stale` (`ClubOpsJoinNotifyViews`) | en "join applications" → **join requests** (= `club.management.requests`) |
| `club.ops.joinPolicy` (`ClubOperationsViews`, `ClubOperationsReviewView`) | en Joining policy → **Join policy** (= `localDraft.field.joinPolicy`) |
| `team.done.joinMode` (`Core/TeamContracts`, + `TeamLocalizations.fragment.json`) | en Join mode updated → **Join method updated** (= `team.mode.title`); zh kept 组队方式已更新 (backend msg, pinned in `TeamMembershipWriteTests:79`) |

Kept (MP copy): `club.follow.failed` 关注没成功 (`pages/club/detail/index.js`), `squareWorkspace.policy.FOLLOWERS` 关注者
(`pages/square/utils/square-share.js:6` 仅关注者), the locked rows 加入后可看成员名单 / 贡献榜 (MP club detail),
`registration.waitlist.confirmCancel` 确认退出候补 (destructive confirm). Merchant keys out of scope.
Gates: `generate_project`, `check_scaffold`, `check_a11y_lint` (0 new), `check_design_consistency` PASS; `contract_ratchet --check` 46 / 46, **new 0**.

### Save / Submit / Send scan (same run, second push)
House pairs: **Save ↔ 保存**, **Submit ↔ 提交**, **Send ↔ 发送**, **Save on this device ↔ 保存到本机**, **Save to Photos ↔
保存到相册**, **Save to Files ↔ 保存到“文件”** (Apple's zh name for the Files app). Odd ones out:
| Key (used at) | Before → now |
|---|---|
| `playx.poi.submit` (`ChallengePOIView:219`) | en Submit Challenge → **Submit challenge** |
| `memberPopup.coopInviteSheet.6` (`MemberAreaPopupSurfaces:776`, nav title) | en Send Invitation → **Send invitation** (= `mpr3.coop.invite.send`) |
| `orientScore.review.confirmTitle` (`MemberAreaPopupSurfaces:357`) | en Send this? → **Submit this?** (zh 确认提交？; its button is Submit) |
| `nativePlatform.steps.send` (`NativeMotionReminderViews:139`) | en Send steps → **Submit steps** (zh 提交步数) |
| `roam.export.save` (`RoamExplorationExportView:382`, a `fileExporter`) | zh 保存到手机 → **保存到“文件”** (en Save to Files; generator `build_roam_private_tools_localizations.py` too) |
| `projectEdit.saveLocal` (`ProjectEditDetailForms:421`, `ProjectEditView:638`) | en Save draft / zh 存到本机 → **Save on this device / 保存到本机** (en and zh said different things) |
| `squareWorkspace.saveLocal` (`SquareWorkspaceView:138`), `templateAuthor.saveLocal` (`TemplateAuthoringView:423`, `PrefabPreviewView:51`) | zh 保存在本机 / 保存到此设备 → **保存到本机** (= `publishModes.saveLocal`) |
| `participant.recovery.title` (`ParticipantOriginalCreateRetrySection:25`) | zh 重试原新增请求 (request jargon) → **重新保存参与人** (en Save participant again) |

Kept: `square.bookmark.add` / `topic.favorite.add` / `i18nR3.favorite` en Save ↔ zh 收藏 (bookmark sense, Apple idiom);
`g6.promo.save` Save ¥%@ ↔ 省 (discount); confirm-dialog buttons 确认提交 / 确认保存. Merchant keys (`PublicMerchantHomeView`) out of scope.
Pin updated: `docs/square-journey-chat/packets/native-square-workspace-new/docs/square-workspace-localizations.json` `squareWorkspace.saveLocal` zh → 保存到本机 (packet mirrors the catalog; house pair).
Gates: all PASS, ratchet 46 / 46, **new 0**.

### Run 87 (2026-11-29): Saved / Sent / 收藏 follow-up to the scan above
Merged combined-r7 (626669f62); no new sweep. Disjoint keys from the push above. House pairs: **Save ↔ 保存**, **Saved ↔ 已保存**,
**Unsaved ↔ 未保存**, **Submit / Submitted ↔ 提交 / 已提交**, **Send / Sent ↔ 发送 / 已发送**; favourites **Save ↔ 收藏**,
**Saved ↔ 已收藏**, **Remove from saved ↔ 取消收藏** (3 keys already). Odd ones out:
| Key (used at) | Before → now |
|---|---|
| `editorKit.save.saved` / `.unsaved` (`EditorSaveState`, editor save chip) | zh 已存 / 未存 → **已保存 / 未保存** |
| `coopflow.submit.sent` (`CooperationFlowEditors:38`, `CooperationContextualViews:719`) | en Sent → **Submitted** (zh 已提交; submit flow) |
| `square.cloud.bookmark` / `.removeBookmark` (`SquareCloudFeedViews:308`) | en Bookmark / Remove bookmark → **Save / Remove from saved** (zh 收藏 / 取消收藏) |
| `roamSub.w208.poi.favorite` (`RoamSubpageParityViews:433`, state label next to 已收藏) | zh 收藏 → **未收藏** (en Not saved; it is a state, not the action) |
| `收藏` (`NativeGalleryScreens:118`, action row 点赞 · 评论 · 收藏 · 转发) | en Not saved → **Save** |
| `marketingOriginal.outcome.recorded` (`MarketingConsentOriginalPresentation:14`) | en Saved / zh 原请求事件已记载 → **Recorded / 已记录** (an audit outcome, not a save) |

Kept: `official.w206.broadcast.status.sent` 已发 (pinned as backend `sourceStatusText` in 3 Core tests), `club.welcome.save`
确认保存 (confirm dialog button), timestamp labels (Submitted ↔ 提交时间 / 申请时间), `roam.poi.action.*` Add to / Remove from
favorites (a consistent pair on its own screen). Merchant keys out of scope.
Gates: `generate_project`, `check_scaffold`, `check_a11y_lint` (0 new), `check_design_consistency` PASS; `contract_ratchet --check` **new 0**.

### Not done (next run)
- → creator/author lane: `nativeAttribute.event.*` Title Case event names (NativeAttributeAuthor.xcstrings).
- → mp-journey: `play.nr2.reader.viewRole` sentence case.
- → mp-roam: `roam.poi.action.favorite` 收藏此据点 / Add to favorites vs the house Save ↔ 收藏 pair (owner of the POI sheet decides).
- Next word scan: Delete / Remove / Cancel (删除 / 移除 / 取消) labels.
- Simulator look at the next sweep (run 70 list); Retry prominence (run 46, coordinator); manual paging 18 (Swift);
  switch colour (owner).

### Run 88 (2026-11-29): Delete / Remove / Discard / Cancel word scan
Merged combined-r7 (receipt conflicts → combined side; `ClubComponents` / `ClubDirectoryView` → combined side, a superset with the fixture art).
No new sweep (still build 8b103a0d8). Scan of every `Resources/*.xcstrings` label whose en is Delete / Remove / Clear / Discard / Cancel
or whose zh is 删除 / 移除 / 清空 / 清除 / 放弃 / 取消. House pairs: **Cancel ↔ 取消** (106), **Delete ↔ 删除** (17), **Remove ↔ 移除** (12),
**Clear ↔ 清空** (7), **Discard ↔ 放弃**, **Discard draft ↔ 放弃草稿**, **Discard this draft? ↔ 要放弃这份草稿吗？** (the UI-test-pinned title),
**Delete draft ↔ 删除草稿** (MP action-ledger wording). Odd ones out:
| Key (used at) | Before → now |
|---|---|
| `club.community.draftDelete` (`ClubCommunityViews:1218`, destructive button in the save-draft dialog) | zh 不保存 → **删除草稿** (en Delete draft) |
| `projectEdit.discardLocal` (`ProjectEditView`) | zh 丢弃草稿 → **放弃草稿** |
| `projectEdit.discardTitle` (`ProjectEditView:788`) | zh 丢弃这份草稿？ → **要放弃这份草稿吗？** |
| `templateAuthor.discard` | zh 丢弃草稿 → **放弃草稿** |
| `aiTemplate.discard` (`AICreationHubView:359`, destructive) | zh 不使用 → **放弃** (+ the add-script pin) |

Kept: `play.teamBackpack.discard` 丢弃 (dropping a game item), `workshopUpgrade.added/.removed` 新增 / 移除 (parallel headers),
`settings.deregister.row` 账号注销 (MP shezhi.wxml:34), Remove ↔ 删除 for friends / search history (WeChat / iOS idiom),
Remove role ↔ 撤销角色 / 撤销身份 (two club screens, each reads its own MP noun), `zeroHP.copy.031` Cancel ↔ 退出 (author tool, MP 退出).

### Not done (next run)
- → creator/author lane: `nativeAttribute.event.*` Title Case event names; `zeroHP.copy.031` en Cancel vs MP 退出 (cancellationAction).
- → mp-journey: `play.nr2.reader.viewRole` sentence case.
- → mp-roam: `roam.poi.action.favorite` 收藏此据点 / Add to favorites vs the house Save ↔ 收藏 pair.
- Next word scan: Done / Close / Back / OK (完成 / 关闭 / 返回 / 确定) labels.
- Simulator look at the next sweep; Retry prominence (run 46, coordinator); manual paging 18 (Swift); switch colour (owner).

### Run 89 (2026-11-29): Done / Close / Back / OK / Confirm word scan
Merged combined-r7 (receipt conflicts → combined side; `ClubComponents` / `ClubDirectoryView` → combined side, `clubID:` before `name:`).
No new sweep (still build 8b103a0d8). Scan of every non-merchant `Resources/*.xcstrings` label whose en is Done / Close / Back / OK /
Got it / Dismiss / Confirm or whose zh is 完成 / 关闭 / 返回 / 确定 / 好 / 知道了 / 确认. House pairs: **Close ↔ 关闭** (53), **Done ↔ 完成** (41),
**Back ↔ 返回** (35), **Confirm ↔ 确认** (30), **Got it ↔ 知道了** (12), **Go back ↔ 返回上一页** (5), **OK ↔ 好** (4), **Back to home ↔ 返回首页**;
status **Done ↔ 已完成** (15, all section headers / row states / a11y values, none a button). Odd ones out:
| Key (used at) | Before → now |
|---|---|
| `cityNeutral.confirmNow` / `cityOnsite.confirmNow` (`CityNeutralTaskView:55`, `CityOnsiteTaskView:65`, confirm button) | zh 确认这一次请求 → **确认** (en Confirm; request jargon) |
| `cityNeutral.confirmTitle` / `cityOnsite.confirmTitle` (`CityNeutralTaskView:57`, `CityOnsiteTaskView:67`, sheet nav title) | zh 确认无费用任务操作 → **确认** (en Confirm) |
| `official.broadcast.recover.confirm` (`OfficialPrivateViews:355`, dialog button under "Restore the original delivery") | zh 确定 → **恢复** (en Restore; + `docs/port/strings/fix-r9-player-content.json` mirror) |

Kept: `publishModes.wizard.back` Back ↔ 上一步 (wizard step idiom), `playkit.accusation.collapse` Close ↔ 收起 (collapses a clue),
`playkit.blind.ready` Done ↔ 好 (game countdown word), `square.gov.enabled/.disabled` 开启 / 关闭 (pair), `member.unlike.confirm` 确定
(MP `wx.showModal` default), `club.topic.genericOps.confirmTitle` 确认 + action name, statuses ↔ 已完成. Unused keys (`cityArrival.confirm*`,
`roam.w208.entry.close`) left alone. `playStoreDay.mask.close` 关闭面板 is in `PlayStoreDayMerchantView` (merchant, out of scope).
Gates: `generate_project`, `check_scaffold`, `check_a11y_lint` (0 new), `check_design_consistency` PASS; `contract_ratchet --check` 46 / 46, **new 0**.

### Not done (next run)
- → creator/author lane: `nativeAttribute.event.*` Title Case event names; `zeroHP.copy.031` en Cancel vs MP 退出 (cancellationAction).
- → mp-journey: `play.nr2.reader.viewRole` sentence case.
- → mp-roam: `roam.poi.action.favorite` 收藏此据点 / Add to favorites vs the house Save ↔ 收藏 pair.
- Next word scan: Edit / Retry / Refresh / Next (编辑 / 重试 / 刷新 / 下一步) labels.
- Simulator look at the next sweep; Retry prominence (run 46, coordinator); manual paging 18 (Swift); switch colour (owner).

### Run 89b (2026-11-29, twin run): one more state label
| Key (used at) | Before → now |
|---|---|
| `creatorStudio.flow.close` (`CreatorMaintenanceViews:383`, stage row beside 问题 / 修复草稿 / 新版本 / 本人复测) | zh 关闭 → **已关闭** (state, en Closed; 关闭 is the Close button) |

- → mp-club (Not done): `club.topic.genericOps.confirmTitle` builds "Confirm: " + title by Text concatenation (`ClubTopicGenericOpsSheet:208`); one format string would let each locale order it.
Gates: `check_a11y_lint` 0 new, `contract_ratchet --check` new 0, `check_design_consistency` PASS.

### Run 90 (2026-11-29): Edit / Retry / Refresh / Next word scan
Merged combined-r7 (clean). No new sweep (still build 8b103a0d8). Scan of every non-merchant `Resources/*.xcstrings` label whose en is
Edit / Retry / Try again / Refresh / Reload / Next / Continue or whose zh is 编辑 / 重试 / 再试一次 / 刷新 / 重新加载 / 下一步 / 继续.
House pairs: **Retry ↔ 重试** (111), **Refresh ↔ 刷新** (47), **Reload ↔ 重新加载** (25), **Next ↔ 下一步** (14), **Continue ↔ 继续** (14),
**Edit ↔ 编辑** (11); **Try again ↔ 重新加载** is the MP `cy-error` retry word (`growthcenter/leaderboard` wxml:40, `club/badges` wxml:12) and stays.
Odd ones out (request/cursor jargon on a plain refresh/retry button):
| Key (used at) | Before → now |
|---|---|
| `mapPublicLayers.retry` (`MapPublicLayerSectionView:139,261`; Localizable + MapPublicLayers) | zh 按原游标重试 → **重试**, en Try again → **Retry** (the gate pairs 重试 with Retry) |
| `cityArrival.reload` (`CityArrivalEvidenceView:72`) | zh 读取当前事实 → **刷新** (en Refresh) |
| `cityAcquire.refresh` (`CityAcquisitionView:147`) | zh 读取最新资格与本人归属 → **刷新** |
| `cityNeutralResult.refresh` (`CityNeutralTaskResultRecoveryView:25`) | zh 重新读取原请求 → **刷新** |
| `cityValue.refresh` (`CityPlayerValueNodeView:129`) | zh 重新读取 → **刷新** |
| `team.refresh` (`TeamHomeView:48,270`; + `TeamLocalizations.fragment.json`) | zh 重新加载 → **刷新** (en Refresh; MP team/detail says 请刷新后重试) |
| `orientScore.error.retry` (`OrientScoreView:166,171`, error-state action) | zh 重新读取 → **重试**, en Try again → **Retry** |

Kept: MP words `stampAlbum.reload` 重新载入 (stamp-album wxml:29), `team.recovery.retry` 按原输入重试 (MP team/detail copy), Edit ↔ 去修改 /
返回修改, Next ↔ 下一页 / 下一题 / 下一张 / 下一站 / 下一位 (each names what comes next), Resume ↔ 继续, Get a new code ↔ 重新获取.
Author tools (`templateTimerOutcome.reload` 重新载入, `creatorIntro.retry` 重试示例) left to their lanes.
Gates: `generate_project`, `check_scaffold`, `check_a11y_lint` (0 new), `check_design_consistency` PASS (retry word 0); `contract_ratchet --check` 46 / 46, **new 0**.

### Not done (next run)
- → creator/author lane: `nativeAttribute.event.*` Title Case event names; `zeroHP.copy.031` en Cancel vs MP 退出; `creatorIntro.retry` 重试示例.
- → mp-journey: `play.nr2.reader.viewRole` sentence case.
- → mp-roam: `roam.poi.action.favorite` 收藏此据点 / Add to favorites vs the house Save ↔ 收藏 pair.
- → mp-club: `club.topic.genericOps.confirmTitle` Text concatenation (`ClubTopicGenericOpsSheet:208`).
- Next word scan: Share / Copy / Send / Submit (分享 / 复制 / 发送 / 提交) labels.
- Simulator look at the next sweep; Retry prominence (run 46, coordinator); manual paging 18 (Swift); switch colour (owner).

### Run 91 (2026-11-29): Share / Copy / Send / Submit word scan
Merged combined-r7 (clean). No new sweep (still build 8b103a0d8). Scan of every non-merchant `Resources/*.xcstrings` label whose en starts
with Share / Copy / Send / Submit / Resend or whose zh starts with 分享 / 复制 / 发送 / 提交 / 转发. House pairs: **Submit ↔ 提交** (17),
**Share ↔ 分享** (10), **Send ↔ 发送** (7), **Copied ↔ 已复制** (5), **Publish ↔ 发布** (5), **Copy ↔ 复制** (4), **Copy link ↔ 复制链接**,
**Share link ↔ 分享链接**, **Repost ↔ 转发**, **Resend ↔ 重新发送**, **Submitting… ↔ 提交中…**. Odd ones out:
| Key (used at) | Before → now |
|---|---|
| `mp.feedback.sending` (`JourneyFeedbackSheet:120`, busy label of the Submit button) | en Sending… → **Submitting…** (zh 提交中…; button is Submit ↔ 提交) |
| `memberPopup.reportAppealConfirmSheet.3` (`MemberAreaPopupSurfaces:215`, confirm button) | en Submit → **Submit appeal** (zh 提交申诉 = MP report-detail wxml:55; + `native-r2-l8.json` mirror) |
| `topicShare.qrCode` (`PlayerContentRound4Views:480`, a11y label) | en Share QR Code → **Share QR code** (sentence case; + `gap-g1-player.json` mirror) |
| `cityValue.retryExact` (`CityPlayerValuePanel:66`, retry button) | zh 重试相同反馈 → **重新发送反馈** (en Send feedback again; request jargon) |

Kept: MP words `orientScore.review.send` 确认提交 (orient-score js:289 confirmText), `coopflow.submit.confirm` 确认提交 (coop wxml comment),
`mp.vb.form.submit` 提交投稿, `share.send` / `share.title` 转发 (WeChat forward idiom on the post share sheet), `playerGap.trail.start`
共享我的路线 (location sharing), `mp.pass.giftReady.send` 发给好友. Unused keys (`playerGap.signup.retry`, `orientScore.review.begin`,
`nativePlatform.steps.phase.review`, `club.refund.error.disabled`) left alone. Merchant keys out of scope.
Gates: `generate_project`, `check_scaffold`, `check_a11y_lint` (0 new), `check_design_consistency` PASS; `contract_ratchet --check` 46 / 46, **new 0**.

### Not done (next run)
- → creator/author lane: `nativeAttribute.event.*` Title Case event names; `zeroHP.copy.031` en Cancel vs MP 退出; `creatorIntro.retry` 重试示例.
- → mp-journey: `play.nr2.reader.viewRole` sentence case.
- → mp-roam: `roam.poi.action.favorite` 收藏此据点 / Add to favorites vs the house Save ↔ 收藏 pair.
- → mp-club: `club.topic.genericOps.confirmTitle` Text concatenation (`ClubTopicGenericOpsSheet:208`); its button `confirmSubmit` 确认提交 repeats the 确认 title.

### Run 91b (2026-11-29): Add / Create / New word scan
Scan of every non-merchant label whose en starts with Add / Create / New or whose zh starts with 添加 / 创建 / 新建 / 新增.
House pairs: **Add ↔ 添加** (the large majority), **Create ↔ 创建**, **New draft ↔ 新建草稿**, **Created ↔ 创建时间** (row labels),
**Create poll ↔ 发起投票** / **New chat ↔ 发起聊天** (WeChat 发起 idiom). Odd ones out (Title Case on player labels):
| Key (used at) | Before → now |
|---|---|
| `projectRuntimeEndings.add` (`ProjectRuntimeEndingsSheet:56`) | en Add Ending → **Add ending** (+ `mp-r3-publish-b.json` mirror) |
| `gap.publish.addPrologue` (pair of `fixr8.fabu.addPrologue` Add prologue) | en Add Prologue → **Add prologue** (+ `gap-g2-ops.json` mirror) |

Kept: `activity.calendar.add` Add to Calendar (the iOS system phrase), `d7.channelMembers.add` Add ↔ 加好友 (compact row button),
`club.player.createIntroTitle` 建一个俱乐部, `poll.create` 发起投票, `topicReveal.addToWallet` 放进票夹 (each reads its own screen).
Gates: `check_a11y_lint` 0 new, `contract_ratchet --check` new 0, `check_design_consistency` PASS.

### Not done (next run)
- → creator/author lane: `nativeAttribute.event.*` Title Case event names; `zeroHP.copy.031` en Cancel vs MP 退出; `creatorIntro.retry` 重试示例.
- → mp-journey: `play.nr2.reader.viewRole` sentence case.
- → mp-roam: `roam.poi.action.favorite` 收藏此据点 / Add to favorites vs the house Save ↔ 收藏 pair.
- → mp-club: `club.topic.genericOps.confirmTitle` Text concatenation (`ClubTopicGenericOpsSheet:208`); its button `confirmSubmit` 确认提交 repeats the 确认 title.
- Next word scan: Search / Filter / Sort (搜索 / 筛选 / 排序) labels.
- Simulator look at the next sweep; Retry prominence (run 46, coordinator); manual paging 18 (Swift); switch colour (owner).

### Run 92 (2026-11-29): Search / Filter / Sort word scan
Merged combined-r7 (clean). No new sweep (still build 8b103a0d8). Scan of every non-merchant `Resources/*.xcstrings` label whose en starts
with Search / Filter / Sort / Reset / Clear filters or whose zh starts with 搜索 / 筛选 / 排序 / 查找 / 重置. House pairs: **Search ↔ 搜索** (13 +
every "Search …" prompt), **Filter(s) ↔ 筛选**, **Sort ↔ 排序**, **Clear filters ↔ 清除筛选**, **Reset ↔ 重置**, **Search radius ↔ 搜索半径**
(`roam.radius`). Odd ones out:
| Key (used at) | Before → now |
|---|---|
| `search.clear` (`NativeChannelMessageSearchView:102`, empty-state action that clears keyword, author and dates) | zh 清除搜索条件 → **清除筛选** (en Clear filters) |
| `nearby.radius` (`NearbyAndHistoryGapViews:54,62`, `NearbyTeamViews:352`) | zh 查询范围 → **搜索半径** (pair of `roam.radius`; + `NearbyTeamLocalizations.fragment.json`) |
| `npcData.search` (`NPCChatDataView:232`, `.searchable` prompt) | en Search loaded questions and replies → **Search questions and replies**, zh 检索已读取的问题和回复 → **搜索问题和回复** (no "loaded" jargon) |
| `nativeR2.mapHome.searchMap` (`RoamMapHomeSheet:535`) | zh 在搜索地图中查找 → **在地图上搜索** (en Search on the map) |
| `nativeR2.mapHome.search.failed` (`RoamMapHomeSheet:496,508,521`) | zh 搜索失败,请重试 → **搜索失败，请重试** (full-width comma; + `native-r2-p1-map-explore.json`) |

Kept: `d7.deliveryLog.search` 查询 (log lookup by event code, club admin C level), `score.filter.title` 范围 (unused key), editor order fields
Order / Position ↔ 排序 (sort-order value), `playkit.kind.sort` Put in order ↔ 排序 (game kind), `search.r3.recent` Recent searches ↔ 搜索历史
(MP search2 wxml:24 heading), `club.gov.sort` Sort by ↔ 排序. Merchant keys out of scope.
Gates: `generate_project`, `check_scaffold`, `check_a11y_lint` (0 new), `check_design_consistency` PASS; `contract_ratchet --check` 46 / 46, **new 0**.

### Not done (next run)
- → creator/author lane: `nativeAttribute.event.*` Title Case event names; `zeroHP.copy.031` en Cancel vs MP 退出; `creatorIntro.retry` 重试示例.
- → mp-journey: `play.nr2.reader.viewRole` sentence case.
- → mp-roam: `roam.poi.action.favorite` 收藏此据点 / Add to favorites vs the house Save ↔ 收藏 pair.
- → mp-club: `club.topic.genericOps.confirmTitle` Text concatenation (`ClubTopicGenericOpsSheet:208`); its button `confirmSubmit` 确认提交 repeats the 确认 title.
- Next word scan: Delete / Remove / Leave / Cancel (删除 / 移除 / 退出 / 取消) labels.
- Simulator look at the next sweep; Retry prominence (run 46, coordinator); manual paging 18 (Swift); switch colour (owner).

### Run 93 (2026-11-29): Loading words scan (P10 house pair)
Merged combined-r7 (clean). No new sweep (still build 8b103a0d8). Run 92's "next" (Delete / Remove / Leave / Cancel) was already covered by
runs 86 and 88, so this run scanned the loading words instead. House pair = the shared loader `cy.state.loading` / `CYLoadingState`:
**Loading… ↔ 加载中…** (bare **Loading ↔ 加载中**; MP uses 加载中 142×). The generic label had three zh spellings (加载中… 22, 正在加载… 17,
正在读取… / 正在读取 / 读取中 8), so the same spinner read differently from page to page.

| Push | Files | Change |
|---|---|---|
| 1 | `Localizable` (17 keys: `carousel.loading`, `cloud06.loading`, `creatorContent.loading`, `d7.imCompose.loading`, `discovery.loading`, `homeFeed.loading`, `im.safety.resolving`, `mpd.common.loading`, `playTeam.help.loading`, `playx.loading`, `playx.phase.loading`, `searchMap.loading`, `social.loading`, `teamReform.loading`, `nativeR2.mapHome.loading`, `rewardCoupon.loading`, `coop.inviteRequests.loading`), `CityGame`, `ClubBadge`, `EditorKit`, `IMRecipientPreview`, `NativeAttributeAuthor`, `NativeChannelAppealDetails`, `NativeChannelNotification`, `NativeHomeReturn` | generic loading zh → 加载中… / 加载中 (en unchanged) |
| 2 | `PrivacyGuideSummary`, `WalletEarningsOverview`, `WalletIncomeAnalysis`, `WorkshopPaidProfessional` | same |
| 2 | `CityOnsiteTask` `cityOnsite.status.initial`, `CityNeutralTask` `cityNeutral.status.initial` | **wrong meaning fixed**: zh said 尚未读取任务。("tasks not read yet") while en says Loading tasks… / Loading quizzes… and the key is the controller's initial (loading) message → 正在加载任务… / 正在加载题目… |
| 2 | `App/PlayRuntimeGapViews.swift:144`, `App/PlayAreaPopupCloseSurfaces.swift:524`, `App/BundleCommerceMount.swift:114`, `App/CityNeutralTaskResultRecoveryView.swift:17` | inline generic loading copy 正在加载… / 正在读取 → 加载中… / 加载中 |

Kept: specific labels "Loading X…" ↔ 正在加载X… / 正在读取X… (they name the thing; both verbs are MP wording), "Load more" ↔ 加载更多,
merchant keys. MP sections / order / identifiers unchanged; copy only. Level: all pages B/C (shared loader words).

String fragments that pin these values were updated in the same push as their catalog (the 4 contract tests that read them —
`test_search_map_contracts`, `test_cb220_earnings_overview_page_ready`, `test_information_detail_page_ready`, `test_myproject_page_ready` —
pass again): `docs/search-map-localizations.json`, `creator-content`, `discovery`, `social-account`, `home-feed`, `play-experience`,
`docs/release/ui-strings-carousel.json`, `…myproject-index`, `…infomation-infomation`, `…infomationdetail-infomationdetail`,
`…assetcenter-earnings-index`, `…assetcenter-analysis-index`, `…pages-club-badges-index`. Pushed as 4 commits of ≤ 10 files each.
Gates: `generate_project`, `check_scaffold`, `check_a11y_lint` (0 new), `check_design_consistency` PASS; `contract_ratchet --check` 46 / 46, **new 0**.

### Not done (next run)
- Stale fragments (catalog already 加载中…, docs copy still 正在加载…): `docs/profile-localizations.json` `profile.loading`,
  `docs/account-collection-localizations.json` `accountCollection.loading`, `docs/release/ui-strings-pages-agreement-index.json`
  `settingsNative.loading` / `settingsNative.legal.loading` (no gate reads them; sync when a lane next touches those pages).
- Specific "Loading X…" labels mix 正在加载X / 正在读取X (both MP verbs); a later pass could prefer 正在加载 for player pages and keep 读取 for record/status reads.
- Carried: → creator lane `nativeAttribute.event.*` Title Case, `zeroHP.copy.031`, `creatorIntro.retry`; → mp-journey `play.nr2.reader.viewRole`;
  → mp-roam `roam.poi.action.favorite`; → mp-club `club.topic.genericOps.confirmTitle`.
- Next word scan: failure words "Couldn't load" ↔ 加载失败 (+ retry hint punctuation: 加载失败，请重试。 vs 加载失败，请刷新).
- Simulator look at the next sweep; Retry prominence (run 46, coordinator); manual paging 18 (Swift); switch colour (owner).

### Run 94 (2026-11-29): Failure words scan (P10 house pair "Couldn't load" ↔ 加载失败)
Merged combined-r7 (one conflict, `App/CityNeutralTaskResultRecoveryView.swift:15`: took combined's `CYSkeleton(variant: .detail, label: "cy.state.loading")`,
which already reads 加载中…). No new sweep (still build 8b103a0d8). Run 93 Not done row 1 closed: stale fragments synced to the catalog
(`docs/profile-localizations.json` `profile.loading`, `docs/account-collection-localizations.json` `accountCollection.loading`,
`docs/release/ui-strings-pages-agreement-index.json` `settingsNative.loading` + `settingsNative.legal.loading` → 加载中…).

Scan of every non-merchant catalog label whose en starts Couldn't load / Could not load / Failed to load / Unable to load / didn't load or whose zh
starts 加载失败 / 读取失败 / 无法加载 / 暂时没读到 / 没加载出来 (255 labels). House pair: **Couldn't load ↔ 加载失败**, with the hint
**Try again ↔ 请重试。** (most common), "Couldn't" with the straight apostrophe (278 vs 114). Odd ones out fixed (copy only, MP sections/order unchanged):
| Key (table) | Before → now |
|---|---|
| `loadFailed` (InvoiceLaunchUI) | en Unable to load → **Couldn't load** |
| `club.community.loadError` | Could not load. Please refresh. / 加载失败，请刷新 → **Couldn't load. Refresh to try again. / 加载失败，请刷新重试。** (pair of `coopflow.read.failed`) |
| `roam.experience.readFailed` | en This didn't load. Try again. → **Couldn't load. Try again.** (+ `docs/roam-experience-localizations.json`, stamp-album strings) |
| `projectInitialState.picker.loadFailed` (ProjectInitialState), `mpPublish.keys.loadFailed` | Couldn’t load. Please try again. / 没有读取成功，请再试一次。 → **Couldn't load. Try again. / 加载失败，请重试。** (+ `docs/port/strings/mp-r3-publish.json`) |
| `roam.private.readFailed` | Couldn't read this yet. Try again. / 暂时没读到，请重试 → **Couldn't load. Try again. / 加载失败，请重试。** (+ builder `tools/build_roam_private_tools_localizations.py`) |
| `roam.tools.recap.failed` | Couldn’t read this month. Try again. / 暂时没读到，请重试 → **Couldn't load this month. Try again. / 本月记录加载失败，请重试。** |
| `wallet.failed` | zh 没加载出来，记录未被更改 → **加载失败，记录未被更改** (+ income-detail / earnings strings) |
| `searchMap.w208.capsule.failed` | Couldn't load. Tap here to retry / 没能加载出来，点这里重试 → **Couldn't load. Tap to retry / 加载失败，点按重试** (pair of the team rows' 点按重试) |
| `notification.error.read`, `d7.channelNotify.error.read` (NativeChannelNotification) | Could not load the settings. / 读取失败 · 加载失败 (same screen, two wordings) → both **Couldn't load settings. Try again. / 设置加载失败，请重试。** |
| `activity.loadFailed`, `objects.failed` | en Could not … → **Couldn't …** (+ ObjectCard fragment + builder) |
| `Couldn't load this. Check your connection.`, `carousel.error` | zh 无法加载这个内容。请检查网络连接。 / 加载失败，请检查网络 → both **加载失败，请检查网络连接。** (+ `docs/release/ui-strings-carousel.json`) |

Kept: labels that name the thing ("Couldn't load members" ↔ 无法加载成员 / "X 加载失败" — both MP patterns), "read" wording for record/status
reads (`mp.common.readFailed`, usage evidence, report progress), `cityValue.issue.READ_FAILED` (explains why zero isn't shown), merchant keys,
`PlayStoreDay` "Tap here to retry" (merchant-side day store). Level: all pages B/C (shared state words).
Pushed in commits of ≤ 10 files (+ `docs/community-media-templates/catalogs/ClubCommunity.xcstrings` fragment and the zh pin in `NativeChannelNotificationBindingTests.swift:212`, one-line reason).
Gates: `generate_project`, `check_scaffold`, `check_a11y_lint` (0 new), `check_design_consistency` PASS; `contract_ratchet --check` 46 / 46, **new 0**.

### Not done (next run)
- Remaining "无法加载X" vs "X加载失败" mix for named things (both MP wording; prefer X加载失败 on player pages in a later pass, ≤ 10 files per push).
- Specific "Loading X…" labels mix 正在加载X / 正在读取X (run 93 row).
- Carried: → creator lane `nativeAttribute.event.*` Title Case, `zeroHP.copy.031`, `creatorIntro.retry`; → mp-journey `play.nr2.reader.viewRole`;
  → mp-roam `roam.poi.action.favorite`; → mp-club `club.topic.genericOps.confirmTitle`.
- Simulator look at the next sweep; Retry prominence (run 46, coordinator); manual paging 18 (Swift); switch colour (owner).

### Run 95 (2026-11-29): named-thing failure words "无法加载X" → "X加载失败"
Merged combined-r7 (clean). No new sweep (still build 8b103a0d8). Took run 94 Not done row 1: short named-thing failure labels used
无法加载X while the house pattern (run 94) and most labels read **X加载失败** ↔ **Couldn't load X**. Copy only; MP sections / order / identifiers unchanged.

| Key (catalog) | Before → now |
|---|---|
| `d7.channelAudit.loadFailed` (Localizable) | 无法加载日志 → **日志加载失败** |
| `d7.channelRoles.loadFailed` (Localizable) | 无法加载身份组 → **身份组加载失败** |
| `d7.chatInfo.membersFailed` (Localizable) | 无法加载成员。 → **成员加载失败。** |
| `objects.failed` (Localizable + `ObjectCardLocalizations.fragment.json` + `tools/build_object_cards_catalog.py`) | 无法加载物件卡 → **物件卡加载失败** |
| `ownerDraft.error` (Localizable) | 无法加载草稿，请检查网络后重试。 → **草稿加载失败，请检查网络后重试。** |
| `squareReport.failed` (Localizable + `SquareReportLocalizations.fragment.json`) | Unable to load reporting information. Try again. / 无法读取举报信息，请重试。 → **Couldn't load report details. Try again. / 举报信息加载失败，请重试。** |
| `d7.channelManage.channelLoadFailed` / `.loadFailed` / `.permissionsLoadFailed` (NativeChannelManagement) | 无法加载此频道 / 频道 / 权限 → **该频道加载失败 / 频道加载失败 / 权限加载失败** |
| `d7.channelNotify.entry.unavailable` (NativeChannelNotification) | 无法加载通知设置 → **通知设置加载失败** |
| `p31.unavailable` (NativeChannelProgress) | 无法加载当前设置，未做任何更改。 → **当前设置加载失败，未做任何更改。** |
| `friendMeta.loadFailure` (NativeFriendMetadata) | Could not load current settings… / 无法读取当前设置，请刷新重试。 → **Couldn't load current settings… / 当前设置加载失败，请刷新重试。** |

Kept: "无法读取X" where the thing is a local file / record / permission / size being *read* (qmod import, media, storage, location
status, system notification permission, webhook response) — a read, not a page load; long safety sentences ("…not cleared", "no purchase was started").
Tests only reference these keys as accessibility identifiers (no value pins).
Gates: `generate_project`, `check_scaffold`, `check_a11y_lint` (0 new), `check_design_consistency` PASS; `contract_ratchet --check` 46 / 46, **new 0**.

### Not done (next run)
- → mp-club: inline `copy("暂时无法加载频道", "Couldn't load channels")` at `App/ClubChannelMessagingView.swift:1347` → 频道加载失败 (same as `d7.channelManage.loadFailed`; area screen, not edited here).
- Long "could not be loaded/read" sentences in project editing (`projectEdit.loadFailed`, `templateOwnerConfig.failed`) could open with Couldn't load ↔ …加载失败 too (publish lane copy).
- Specific "Loading X…" labels mix 正在加载X / 正在读取X (run 93 row).
- Carried: → creator lane `nativeAttribute.event.*` Title Case, `zeroHP.copy.031`, `creatorIntro.retry`; → mp-journey `play.nr2.reader.viewRole`;
  → mp-roam `roam.poi.action.favorite`; → mp-club `club.topic.genericOps.confirmTitle`.
- Simulator look at the next sweep; Retry prominence (run 46, coordinator); manual paging 18 (Swift); switch colour (owner).

### Run 96 (2026-11-29): specific "Loading X…" labels → 正在加载X… where the MP has no 读取 wording
Merged combined-r7 (clean). No new sweep (still build 8b103a0d8). Took run 95 Not done row "Loading X…" (run 93 row). Rule (OWNER RULE: MP copy
wins): a player label whose en reads **Loading X…** and zh read 正在读取X now reads **正在加载X…** (… added where en has it) — **only when
`origin/mp-source` has no literal 正在读取X** (or has 正在加载X too). Copy only; MP sections / order / identifiers unchanged. Level: B/C (loading words).

Changed (45 catalog entries): `ActivityEditing` loading, `BundleCommerce` transfer.loading, `CityArrivalEvidence`, `CityFairness`, `CityGame`
cityGame.phase.loading (+ `tools/build_city_game_catalog.py`), `CityOnsiteTask`, `CityPlayerRules`, `ClubParticipationTrend`, `ClubRoleAssignment`,
`ClubRoleRevocation`, `FreeExploreBundleLaunch`, `MemberProfile` settings.home.loading, `NativeChannelNotification` notification.state.loading (+ zh pin
in `NativeChannelNotificationBindingTests.swift:185`, one-line reason), `NearbyMapDiscovery`, `OwnMediaImagePreview`, `ProfileCurrentMediaUI`,
`UsageConsentEvidence`; Localizable: advancedBoard, city.read, cooperation, feVisitConfig, freeExploreBundle, im.card.routeLoading, nearby.loading
(MP has both verbs), nearby.map.eventsLoading / poisLoading, nearby.w208.mine, roam.loading, square.commentsLoading / imageLoading / loading,
topic.loading, fixr8.settings.identityPicker, designR2Play.run.loading (MP has both), roam.place / stamps / live.topic / official, mpr3.square.detail,
playx.freeEnding, square.cloud.loadingTheRoute / loadingClearedActivities, activityR3.bundle.exit, club.badges.loading. Fragments synced:
`NativePresentationReuse`, `NearbyTeam`, `PlayAdvancedTeam` fragments; docs `cooperation`, `im-messaging`, `roam`, `square`, `topic` localizations,
`docs/port/strings/{design-r2-play,fix-r8-account-publish,mp-activity-r3-square,mp-journey-r3,mp-r3-roam,p2}.json`, stamp-album ui-strings.

Kept (MP literal 正在读取X, MP wins): club badges membersLoading ×2, club.ops.edit.loading, drafts.loading / square.compose.loadingDrafts,
fixr8.team.applicants, im.reportPeer, npcData, official.published.statsLoading, participant.form / profile.edit loadingFirst, roam.session,
roam.w208.entry, roamSub.w208.history, stampAlbum.loadingNext; "Reading X…" en labels (record/status reads); merchant / workshop / mod / creator keys.
Gates: `generate_project`, `check_scaffold`, `check_a11y_lint` (0 new), `check_design_consistency` PASS; `contract_ratchet --check` 46 / 46, **new 0**.

### Not done (next run)
- Kept-MP labels lack the trailing … the en has (正在读取个人资料 vs Loading your profile…): MP literal has none; leave unless i18n decides.
- → mp-club: inline `copy("暂时无法加载频道", "Couldn't load channels")` at `App/ClubChannelMessagingView.swift:1347` → 频道加载失败.
- → mp-publish: `projectEdit.loadFailed`, `templateOwnerConfig.failed` could open with Couldn't load ↔ …加载失败.
- Carried: → creator lane `nativeAttribute.event.*` Title Case, `zeroHP.copy.031`, `creatorIntro.retry`; → mp-journey `play.nr2.reader.viewRole`;
  → mp-roam `roam.poi.action.favorite`; → mp-club `club.topic.genericOps.confirmTitle`.
- Simulator look at the next sweep; Retry prominence (run 46, coordinator); manual paging 18 (Swift); switch colour (owner).

### Run 97 (2026-11-29): paging labels read 加载更多 ↔ Load more (no MP 读取/查看 wording)
Merged combined-r7 (clean). No new sweep (still build 8b103a0d8). Scanned all catalogs for one short en label with several zh. Rule (OWNER RULE: MP
copy wins): a list's next-page button reads **加载更多 / Load more** (app convention, 55 keys) unless the MP page has its own literal. No MP page for
these screens; copy only, MP sections / order / identifiers unchanged. Level: C (paging buttons).

| Screen | Key | Was | Now |
|---|---|---|---|
| `App/NativeFriendDirectoryView.swift` | `friendDirectory.more` | 查看更多 | 加载更多 |
| `App/NativeChannelProgressBoardView.swift`, `…OwnHistoryView.swift` | `NativeChannelProgress more` | 载入更多 | 加载更多 |
| `App/SupportTicketReadView.swift` | `listMore`, `messagesMore` | 读取更多工单 / Read more tickets; 读取更多公开消息 / Read more public messages | 加载更多工单 / Load more tickets; 加载更多公开消息 / Load more public messages ("Read more" in en means expand text) |

Kept (MP literal 读取更多 in `subpackageTools/anniversary`, `exploration-goals`): `roam.tools.loadMore`, `roam.goals.more.a11y`. Kept "Show more ↔ 查看更多"
(expand, not paging). Kept `report.target.UNKNOWN` 对象举报 (MP test `report-transparency-n1` pins it).
Gates: `generate_project`, `check_scaffold`, `check_a11y_lint` (0 new), `check_design_consistency` PASS; `contract_ratchet --check` 46 / 46, **new 0**.

### Not done (next run)
- Reviewed (closed): "Try again" zh forms are MP or context wording (MP `pages/club/badges` 重新加载; games 再来一次 / 再来一轮; report 重新提交; creator 重试示例); none changed.
- `modInstalledText.text.picker` en "Copy" ↔ zh 版本 looks like a mistranslation (creator/mod lane, out of scope) → creator lane.
- Kept-MP labels lack the trailing … the en has; leave unless i18n decides.
- → mp-club: `App/ClubChannelMessagingView.swift:1347` 暂时无法加载频道 → 频道加载失败. → mp-publish: `projectEdit.loadFailed`, `templateOwnerConfig.failed`.
- Carried: → creator lane `nativeAttribute.event.*` Title Case, `zeroHP.copy.031`, `creatorIntro.retry`; → mp-journey `play.nr2.reader.viewRole`;
  → mp-roam `roam.poi.action.favorite`; → mp-club `club.topic.genericOps.confirmTitle`.
- Simulator look at the next sweep; Retry prominence (run 46, coordinator); manual paging 18 (Swift); switch colour (owner).

### Run 98 (2026-11-29): `page spinner` gate reads the P42/P10 pair; baseline ratcheted
Merged combined-r7 (clean). No new sweep (still build 8b103a0d8). The baseline still carried 231 page-spinner / 18 manual-paging
counts while the tree had 47 / 12 (other lanes' skeleton fixes). Of the 47 hits, 22 were the **correct** pair the brief asks for
(`if firstLoad { CYSkeleton(...) } else if busy { ProgressView { Text(k) } }`: skeleton = page loader P42, `else` spinner = inline
reload over kept rows P10). Checker: a labelled loader whose nearest `CYSkeleton(` sits within 6 lines above with an `else`
between them is now exempt (help text updated). Checked all 22 by hand (Blacklist, FriendMetadata/Removal/Directory, MemberTemplate,
MemberReportProgress, NativeAttributeAuthor, ChannelHistory, FriendTeamInvite, NotificationDeliveryLog, StampAlbum, ProfileFollowList,
ProfileSelfOrders, SquareGovernance, TeamCreate, TeamHome, TicketWalletTeam, WalletCommerce, AccountCompliance, ProfileComplaintPreparation,
ProjectEdit, SquareDetail). `--update`: baseline **page spinner 231 → 25, manual paging 18 → 12** (37 hits). Tools only; no App/ file.
Gates: `generate_project`, `check_scaffold` PASS, `check_a11y_lint` (0 new), `check_design_consistency` PASS; `contract_ratchet --check` 46 / 46, **new 0**.

Second push (run 98): checker also reads the pair in reverse order (`if hasRows { spinner } else { CYSkeleton }`, NativeFriendHome:72).
Fixed 4 gate-flagged first loads (≤10 files; MP sections / copy / order unchanged; level C/B loading only):

| File | Was | Now |
|---|---|---|
| `App/NativeFriendDirectoryView.swift:321` (friend profile detail) | labelled spinner while the detail is nil | `CYSkeleton(.detail)` same label (P42) |
| `App/MemberScoreAppealDetailView.swift:42` (score appeal detail) | one spinner for first read and reread | skeleton while `detail == nil`, inline spinner on reread (P42/P10 pair) |
| `App/RewardPledgeViews.swift:1366` (store awards) | `ProgressView("accountCollection.loading")` before the first list | `CYSkeleton(.row)` same label |
| `App/SquareBrowserView.swift:237` | `loadingRow` (load-more row, flagged as a page loader) | renamed `loadMoreRow`; first page already uses `pageSkeleton` |

Baseline page spinner 25 → **20**. Reviewed and left as P10 status (not page loaders): `IMVoiceViews:301` (voice clip fetch),
`NativeChannelManagementPermissionsView:23` (busy over the shown form), `ParticipantFormView:555` (read-back after submit),
`CloseW5dPageState:57` (merchant-only users), `CommunityTrustPlayerViews` (merchant rating sheet).
Gates: `generate_project`, `check_scaffold` PASS, `check_a11y_lint` (0 new), `check_design_consistency` PASS; `contract_ratchet --check` 46 / 46, **new 0**.

### Not done (next run)
- 20 page spinners left: next `MPReviewedPageScreen:1383/1427` (club workbench / enroll entry `case nil` — whole-screen loader; slow body,
  extract a small view first), `ChannelRedeemSheet:63`, `BundlePayResultView:127` (processing = P10 status? check), `OwnMediaApprovedLinkCopyButton:93`,
  `NativeChannelAttachmentPreviewEntry:29`, `PlayerGapViews:109`, `RoamExplorationExportView:344`, `RoamPosterScanView:31` (phase words, likely P10 → exempt in gate),
  `PublishingModesViews:1240`, `ProfileEditView:791`, `ClubPayoutReceiverView:483`, `BundleRenewalIntentView:59`, `PlayerParityBViews:378`.
- 12 manual paging (Swift `CYLoadMoreRow`), carried.
- → mp-club: `App/ClubChannelMessagingView.swift:1347` 暂时无法加载频道 → 频道加载失败. → mp-publish: `projectEdit.loadFailed`, `templateOwnerConfig.failed`.
- Carried: → creator lane `nativeAttribute.event.*` Title Case, `zeroHP.copy.031`, `creatorIntro.retry`, `modInstalledText.text.picker`; → mp-journey
  `play.nr2.reader.viewRole`; → mp-roam `roam.poi.action.favorite`; → mp-club `club.topic.genericOps.confirmTitle`.
- Simulator look at the next sweep; Retry prominence (run 46, coordinator); switch colour (owner).

### Run 99 (2026-11-29): page spinners 20 → 14 (2 skeletons, 4 reviewed P10 statuses allowed)
Merged combined-r7 (one conflict, `MemberScoreAppealDetailView:42`: took mp-mine's `.row` skeleton + identifier over run 98's `.detail`; area lane owns the screen).
No new sweep (still build 8b103a0d8). Manual paging 12 → 10 from other lanes; ratcheted. Took run 98 Not done row 1 (≤10 files):

| File | Was | Now |
|---|---|---|
| `App/PlayerParityBViews.swift:378` (topic alternative rows section) | bare `ProgressView()` before the first read | `CYSkeleton(.row, "cy.state.loading")` + clear row background (P42) |
| `App/NativeChannelAttachmentPreviewEntry.swift:29` (attachment preview) | labelled spinner while the preview loads | `CYSkeleton(.detail)` same label + identifier (P42) |
| `App/PlayerGapViews.swift:109` | flagged | allowed: 报名 SIGNUP command status in place of the button (P10) |
| `App/OwnMediaApprovedLinkCopyButton.swift:93` | flagged | allowed: link fetch after Copy tap (P10) |
| `App/ChannelRedeemSheet.swift:63` | flagged | allowed: redeem command after submit, form stays (P10) |
| `App/PublishingModesViews.swift:1240` | flagged | allowed: place-search status over the map in the picker (P10) |

MP sections / copy / order unchanged. Gates: `generate_project`, `check_scaffold` PASS, `check_a11y_lint` (0 new), `check_design_consistency` PASS (page spinner 14); `contract_ratchet --check` 46 / 46, **new 0**.

### Not done (next run)
- 14 page spinners left: `MPReviewedPageScreen:1383/1427` (club workbench / enroll `case nil`, slow body — extract a small view first), `BundlePayResultView:127`
  (processing = P10?), `RoamExplorationExportView:344`, `RoamPosterScanView:31` (phase words, likely P10), `ProfileEditView:791`, `ClubPayoutReceiverView:483`,
  `BundleRenewalIntentView:59`; (second push) reviewed-and-left run 98 files IMVoice, ChannelManagementPermissions, ParticipantForm, CloseW5d (merchant), CommunityTrust ×2 (merchant) now have allow entries with reasons → **page spinner 8**.
- 10 manual paging, carried. Carried → lane rows from run 98 unchanged.

### Run 100 (2026-11-29): page spinners 8 → 0 (3 skeletons, 5 reviewed P10 statuses allowed)
Merged combined-r7 (clean). No new sweep (still build 8b103a0d8). Took run 99 Not done row 1 (3 App files + baseline):

| File | Level | Was | Now |
|---|---|---|---|
| `App/MPReviewedPageScreen.swift:1383` (`ClubWorkbenchEntry`, club workbench resolver) | C | full-screen labelled spinner while the owned-club read resolves | `CYSkeleton(.row, "cy.state.loading")` top-aligned (P42); MP enter-failed / back states unchanged |
| `App/MPReviewedPageScreen.swift:1427` (`ClubFirstOwnedEntry`, 报名名册 without clubId) | C | same | same skeleton; MP enroll/index.js 无俱乐部 / 失败 states unchanged |
| `App/ClubPayoutReceiverView.swift:483` (club settlement ledger section) | C | `CYLoadingState()` in the section | `CYSkeleton(.row)` + clear row background (P42) |
| `App/BundlePayResultView.swift:127` | A (payment) | flagged | allowed: payment processing status on the result page (P10) |
| `App/BundleRenewalIntentView.swift:59` | C | flagged | allowed: reload half of the skeleton→reload pair (8 lines apart, outside the gate's 6-line window) |
| `App/ProfileEditView.swift:791` | C | flagged | allowed: busy row under the loaded form (snapshot != nil) |
| `App/RoamExplorationExportView.swift:344` | C | flagged | allowed: export preparing after Prepare tap |
| `App/RoamPosterScanView.swift:31` | C | flagged | allowed: scan phase words as the status row |

MP sections / copy / order unchanged.
Baseline `--update`: **page spinner 0** (ratcheted). Gates: `generate_project`, `check_scaffold` PASS, `check_a11y_lint` (0 new), `check_design_consistency` PASS; `contract_ratchet --check` 46 / 46, **new 0**.

### Not done (next run)
- ~~10 manual paging~~ → second push below.

Second push (run 100): manual paging 10 → **3** (6 App files; MP `onReachBottom` paging, ADA 11-28 §3). Each "Load more" button → `CYLoadMoreRow(key, isLoading:)`
(loads when it scrolls in, button kept for VoiceOver; identifiers and a11y labels kept). MP sections / copy / order unchanged.

| File | Level | Change |
|---|---|---|
| `App/ActivityBrowserView.swift:60` | B | load-more and retry split: failed → `Button("action.retry")` (no auto-retry loop), else `CYLoadMoreRow("activity.loadMore")`; id `activity.list.loadMore` kept |
| `App/ProjectStoryTemplateView.swift:69` | C | `CYLoadMoreRow("projectStoryTemplate.more", isLoading: controller.busy)` |
| `App/RoamPassportToolsViews.swift:300` | C | `CYLoadMoreRow("roam.tools.loadMore")` (shown only when not loading / no error) |
| `App/SquareGovernanceViews.swift:122/141` | C | notifications + enforcements → `CYLoadMoreRow(…, isLoading: loading)` |
| `App/TemplateAuthoringMineView.swift:282` | C | `CYLoadMoreRow("templateOwnShelf.read.loadMore", isLoading: busy)`; moreFailed path keeps its retry |
| `App/TopicBrowserView.swift:72` | B | `CYLoadMoreRow("topic.loadMore", isLoading: loading)` (hidden while `issue != nil`) |

Baseline `--update`: manual paging 3. Gates: `generate_project`, `check_scaffold` PASS, `check_a11y_lint` (0 new), `check_design_consistency` PASS;
`contract_ratchet --check` 46 / 46, **new 0**; `test_template_own_shelf_read_state`, `test_activity_design_structure` OK.

### Not done (next run)
- 3 manual paging left: `MessagingHistoryView:334` (Label "messaging.earlier" — chat history loads upward; check whether an onAppear at the top fits),
  `RoamCreatedStampView:139`, `RoamExperienceHubView:253` (`CYPillButton` secondary load-more; the hub one doubles as "read tiles" first read).
  Reviewed this run, not changed (screen semantics belong to the area lanes): → mp-roam `RoamCreatedStampView:139` (`.more` case: hint + pill; auto-load on
  appear fits the MP `onReachBottom`, keep the hint as footer) and `RoamExperienceHubView:253` (first read "read tiles" is gated on identity, so only the
  `pager.loaded` half can become `CYLoadMoreRow`); → mp-nav `MessagingHistoryView:334` (earlier messages: MP loads on scroll to top; an `.onAppear`
  on a short thread would chain-load, needs a "user scrolled" guard).
- Carried → lane rows from run 98 unchanged. Simulator look at the next sweep; Retry prominence (run 46, coordinator); switch colour (owner).
- Carried → lane rows from run 98 unchanged (mp-club channel 频道加载失败, mp-publish load-failed keys, creator lane Title Case, mp-journey / mp-roam / mp-club keys).
- Simulator look at the next sweep; Retry prominence (run 46, coordinator); switch colour (owner).

### Run 101 (2026-11-29): merge + re-scan, no gate-flagged file left in the lane
Merged combined-r7: one conflict in `App/ClubPayoutReceiverView.swift:483` (ledger skeleton label) resolved toward the area lane's newer
`"wallet.loading"` label (same `CYSkeleton(.row)` + clear row background). No new sweep (still build 8b103a0d8), no new coordinator finding for this lane.
`check_design_consistency`: every kind 0 except **manual paging 3**, all three handed to mp-roam / mp-nav in run 100 (unchanged).
Re-scan for non-gated drift (no edit, per the 11-29 rule "only files a gate flags"): deprecated `.foregroundColor` 1 (`HomeFeedView:636`, Text concatenation,
→ mp-home: `.foregroundStyle` also returns `Text` on iOS 17); light weights 4 (`StampAlbumParityViews:17` is the MP `al-hd` light count — keep;
`E1CommerceComponents:82`, `QuestifyImageEntityCard:122`, `SocialGuideViews:177` are placeholder glyphs — fine); `.heavy`/`.black` only in reward / map / onboarding
moments (OWNER RULE 3 expressive levels) — fine.

### Not done (next run)
- 3 manual paging, handed (run 100 rows). Simulator look at the next sweep; Retry prominence (run 46, coordinator); switch colour (owner).

### Run 102 (2026-11-29): merge + re-scan, no gate-flagged file left in the lane
Merged combined-r7 (55 files): one conflict in `App/ClubPayoutReceiverView.swift:483` (ledger skeleton label) — combined now carries the run-100
`"cy.state.loading"` label against the area lane's `"wallet.loading"`; took combined (same `CYSkeleton(.row)` + clear row background, one shared loading word).
No new sweep (still build 8b103a0d8), no new coordinator finding for this lane. The merged App diff adds no raw font / tracking / raw colour /
`.foregroundColor` / `ProgressView()` / gradient / shadow / raw radius.
Gates: `check_scaffold` PASS, `check_a11y_lint` 0 new, `contract_ratchet --check` 46 / 46 new 0, `check_design_consistency` PASS (every kind 0 except
manual paging 3, handed to mp-roam / mp-nav in run 100). Non-gated drift unchanged: `HomeFeedView:636` `.foregroundColor` → mp-home (run 101 row).

### Not done (next run)
- 3 manual paging, handed (run 100 rows). Simulator look at the next sweep; Retry prominence (run 46, coordinator); switch colour (owner).

### Run 103 (2026-11-29): merge + re-scan, no gate-flagged file left in the lane
Merged combined-r7: the same `App/ClubPayoutReceiverView.swift:483` skeleton-label conflict a third time; took combined (area lane's
`"wallet.loading"`, same `CYSkeleton(.row)` + clear row background). This line belongs to mp-club; ds-consistency stops re-labelling it, so the
merge stops ping-ponging. No new sweep (still build 8b103a0d8), no new coordinator finding for this lane.
Gates: `check_scaffold` exit 0, `check_a11y_lint` 0 new, `contract_ratchet --check` 46 / 46 new 0, `check_design_consistency` PASS (every kind 0
except manual paging 3, handed to mp-roam / mp-nav in run 100).

### Not done (next run)
- 3 manual paging, handed (run 100 rows). Simulator look at the next sweep; Retry prominence (run 46, coordinator); switch colour (owner).

### Run 104 (2026-11-29): merge + re-scan, no gate-flagged file left in the lane
Merged combined-r7 (clean, 18 App files from mp-states / area lanes). No new sweep (still build 8b103a0d8), no new coordinator finding for this lane.
The merged App diff adds no raw font / tracking / raw colour / `.foregroundColor` / gradient / shadow / raw radius. It adds five `AsyncImage` failure
fallbacks (mp-states: `AccountPublishR8Mounts:976`, `ProjectNodeArrivalPage:84`, `PlayKitQuestionForms`, `SettingsAboutView:115`, `SquareXcxPostCard:337`):
the in-place `ProgressView()` while loading is fine (not a page spinner); the failed look is two variants (`photo` on `bgSurfaceSubtle` for covers, `qrcode`
glyph `.largeTitle` `.tertiary` for codes), one per concept, so consistent. Not gated, no edit (11-29 rule: only gate-flagged files).
Gates: `check_design_consistency` PASS (every kind 0 except manual paging 3, handed to mp-roam / mp-nav in run 100), `check_a11y_lint` 0 new,
`check_scaffold` exit 0, `contract_ratchet --check` 46 / 46 new 0.

### Not done (next run)
- 3 manual paging, handed (run 100 rows). Simulator look at the next sweep; Retry prominence (run 46, coordinator); switch colour (owner).

### Run 105 (2026-11-29): merge + re-scan, no gate-flagged file left in the lane
Merged combined-r7 (clean, 7 App files from area / mp-states lanes). No new sweep (still build 8b103a0d8), no new coordinator finding for this lane.
The merged App diff adds no raw font / tracking / raw colour / `.foregroundColor` / gradient / shadow / raw radius / bare `ProgressView()`.
Gates: `check_design_consistency` PASS (every kind 0 except manual paging 3, handed to mp-roam / mp-nav in run 100), `check_a11y_lint` 0 new,
`check_scaffold` exit 0, `contract_ratchet --check` 46 / 46 new 0.

### Not done (next run)
- 3 manual paging, handed (run 100 rows). Simulator look at the next sweep; Retry prominence (run 46, coordinator); switch colour (owner).

### Run 106 (2026-11-29): merge + re-scan, no gate-flagged file left in the lane
Merged combined-r7 (clean, 23 App files from area / mp-states / k60 lanes). No new sweep (still build 8b103a0d8), no new coordinator finding for
this lane. The merged App diff adds no raw font / tracking / raw colour / `.foregroundColor` / gradient / shadow / raw radius. One `ProgressView()`
in `PlaySharedPlanR5HostView` is the existing inline busy row (now behind the new `CYSkeleton(.row)` idle-loading branch), not a page spinner; gate 0.
Gates: `check_design_consistency` PASS (every kind 0 except manual paging 3, handed to mp-roam / mp-nav in run 100), `check_a11y_lint` 0 new, `check_scaffold` exit 0, `contract_ratchet --check` 46 / 46 new 0.

### Not done (next run)
- 3 manual paging, handed (run 100 rows). Simulator look at the next sweep; Retry prominence (run 46, coordinator); switch colour (owner).

### Run 107 (2026-11-29): merge + re-scan, no gate-flagged file left in the lane
Merged combined-r7 (clean, 11 App files from area lanes, incl. `SquareGovernanceViews`). No new sweep (still build 8b103a0d8), no new coordinator
finding for this lane. The merged App diff adds no raw font / tracking / raw colour / `.foregroundColor` / gradient / shadow / raw radius / bare `ProgressView()`.
Gates: `check_design_consistency` PASS (every kind 0 except manual paging 3, handed to mp-roam / mp-nav in run 100), `check_a11y_lint` 0 new,
`check_scaffold` exit 0, `contract_ratchet --check` 46 / 46 new 0.

### Not done (next run)
- 3 manual paging, handed (run 100 rows). Simulator look at the next sweep; Retry prominence (run 46, coordinator); switch colour (owner).

### Run 108 (2026-11-29): merge + re-scan, no gate-flagged file left in the lane
Merged combined-r7 (clean, 26 App files from area / mp-states lanes). No new sweep (still build 8b103a0d8), no new coordinator finding for this lane.
The merged App diff adds no raw font / tracking / raw colour / `.foregroundColor` / gradient / shadow / raw radius / bare `ProgressView()`.
Shared kit reviewed: mp-states changed `App/DesignSystem/CYSharedStates.swift` so `CYInlineError` (retryable) and `CYSectionFailure` take the offline
look (`wifi.slash`, secondary colour, `cy.error.offlineDetail`, key present in `Localizable.xcstrings`) when `SharedNetworkReachabilityState.shared.isOnline`
is false — the same rule `CYStates.swift:165` already uses, so one offline pattern across the three state views. Note: the flag is a plain locked Bool,
not observed, so the look updates on the next render (retry / phase change), not the instant the path changes; acceptable for a failure label, no edit.
Gates: `check_design_consistency` PASS (every kind 0 except manual paging 3, handed to mp-roam / mp-nav in run 100), `check_a11y_lint` 0 new,
`check_scaffold` exit 0, `contract_ratchet --check` 46 / 46 new 0.

### Not done (next run)
- 3 manual paging, handed (run 100 rows). Simulator look at the next sweep; Retry prominence (run 46, coordinator); switch colour (owner).

### Run 109 (2026-11-30): merge + re-scan, no gate-flagged file left in the lane
Merged combined-r7 (clean, 50 commits, 16 App files from area / k60 lanes plus new K60 Core contract tests). No new sweep (still build 8b103a0d8),
brief unchanged since 11-29 15:00, no new coordinator finding for this lane. The merged App diff adds no raw font / tracking / raw colour /
`.foregroundColor` / gradient / shadow / raw radius / bare `ProgressView()`.
Gates: `check_design_consistency` PASS (every kind 0 except manual paging 3, handed to mp-roam / mp-nav in run 100), `check_a11y_lint` 0 new,
`check_scaffold` exit 0, `contract_ratchet --check` 46 / 46 new 0.

### Not done (next run)
- 3 manual paging, handed (run 100 rows). Simulator look at the next sweep; Retry prominence (run 46, coordinator); switch colour (owner).

### Run 110 (2026-11-30): merge + re-scan, no gate-flagged file left in the lane
Merged combined-r7 (clean, 22 App files from area lanes, incl. `WorkshopPaid*`). No new sweep (still build 8b103a0d8), brief unchanged since
11-29 15:00, no new coordinator finding for this lane. The merged App diff adds no raw font / tracking / raw colour / `.foregroundColor` /
gradient / shadow / raw radius / bare `ProgressView()`.
Gates: `check_design_consistency` PASS (every kind 0 except manual paging 3, handed to mp-roam / mp-nav in run 100), self-test 51 PASS,
`check_a11y_lint` 0 new, `check_scaffold` exit 0, `contract_ratchet --check` 46 / 46 new 0.

### Not done (next run)
- 3 manual paging, handed (run 100 rows). Simulator look at the next sweep; Retry prominence (run 46, coordinator); switch colour (owner).

### Run 111 (2026-11-30): merge + re-scan, no gate-flagged file left in the lane
Merged combined-r7 (clean, 39 commits, App files from area lanes incl. `WorkshopPaid*`, plus new K60 Core contract tests). No new sweep
(still build 8b103a0d8), brief unchanged since 11-29 15:00, no new coordinator finding for this lane. The merged App diff adds no raw font /
tracking / raw colour / `.foregroundColor` / gradient / shadow / raw radius / bare `ProgressView()`.
Gates: `check_design_consistency` PASS (every kind 0 except manual paging 3, handed to mp-roam / mp-nav in run 100), self-test 51 PASS,
`check_a11y_lint` 0 new, `check_scaffold` exit 0, `contract_ratchet --check` 46 / 46 new 0.

### Not done (next run)
- 3 manual paging, handed (run 100 rows). Simulator look at the next sweep; Retry prominence (run 46, coordinator); switch colour (owner).

### Run 112 (2026-11-30): merge + re-scan, no gate-flagged file left in the lane
Merged combined-r7 (clean; 17 App files from club / pay / IM / square / play-kit lanes, plus K60 Core contract tests). No new sweep
(still build 8b103a0d8), brief unchanged since 11-29 15:00, no new coordinator finding for this lane. The merged App diff adds no raw font /
tracking / raw colour / `.foregroundColor` / gradient / shadow / raw radius / bare `ProgressView()`.
Candidate kind checked and not added: raw `.gray` / `Color.gray` on clean pages. Player hits are a Mail-style grey swipe action
(`NativeChannelRoleEntry:73`), a map cluster marker (`QuestifyDensityMap:104`), scratch-card / checkerboard art (`RoamSubpageParityViews:801`,
`TemplatePhotoFrameEditor:136`) and the unmounted `GrowthAndLeaderboardParitySectionView` (already allowed), so every hit would be an
allowed entry; a kind with no fixable hit only adds noise.
Gates: `check_design_consistency` PASS (every kind 0 except manual paging 3, handed to mp-roam / mp-nav in run 100), `check_a11y_lint` 0 new,
`check_scaffold` exit 0, `contract_ratchet --check` 46 / 46 new 0.

### Not done (next run)
- 3 manual paging, handed (run 100 rows). Simulator look at the next sweep; Retry prominence (run 46, coordinator); switch colour (owner).

### Run 113 (2026-11-30): merge + re-scan, no gate-flagged file left in the lane
Merged combined-r7 (clean; 12 App files from activity / official / club-topic / template / play-team lanes). No new sweep (still build
8b103a0d8), brief unchanged since 11-29 15:00, no new coordinator finding for this lane. The merged App diff adds no raw font / tracking /
raw colour / `.foregroundColor` / gradient / shadow / raw radius / bare `ProgressView()` / raw `.gray`.
Gates: `check_design_consistency` PASS (every kind 0 except manual paging 3, handed to mp-roam / mp-nav in run 100), self-test 51 PASS,
`check_a11y_lint` 0 new, `check_scaffold` exit 0, `contract_ratchet --check` 46 / 46 new 0.

### Not done (next run)
- 3 manual paging, handed (run 100 rows). Simulator look at the next sweep; Retry prominence (run 46, coordinator); switch colour (owner).

### Run 114 (2026-11-30): merge + re-scan, no gate-flagged file left in the lane
Merged combined-r7 (clean; 20 App files from states / search / template / club / activity lanes, plus K60 Core contract tests). No new
sweep (still build 8b103a0d8), brief unchanged since 11-29 15:00, no new coordinator finding for this lane. The merged App diff adds no raw
font / tracking / raw colour / `.foregroundColor` / gradient / shadow / raw radius / bare `ProgressView()` / raw `.gray`.
Gates: `check_design_consistency` PASS (every kind 0 except manual paging 3, handed to mp-roam / mp-nav in run 100), self-test 51 PASS,
`check_a11y_lint` 0 new, `check_scaffold` exit 0, `contract_ratchet --check` 46 / 46 new 0.

### Not done (next run)
- 3 manual paging, handed (run 100 rows). Simulator look at the next sweep; Retry prominence (run 46, coordinator); switch colour (owner).

### Run 115 (2026-11-30): merge + re-scan, no gate-flagged file left in the lane
Merged combined-r7 (clean; 14 App files from the activity / club / release-readiness lanes, plus a new activity contract check). No new
sweep (still build 8b103a0d8), brief unchanged since 11-29 15:00, no new coordinator finding for this lane. The merged App diff adds no raw
font / tracking / raw colour / `.foregroundColor` / gradient / shadow / raw radius / bare `ProgressView()` / raw `.gray`.
Gates: `check_design_consistency` PASS (every kind 0 except manual paging 3, handed to mp-roam / mp-nav in run 100), self-test 51 PASS,
`check_a11y_lint` 0 new, `check_scaffold` exit 0, `contract_ratchet --check` 46 / 46 new 0.

### Not done (next run)
- 3 manual paging, handed (run 100 rows). Simulator look at the next sweep; Retry prominence (run 46, coordinator); switch colour (owner).

### Run 116 (2026-11-30): merge + re-scan, no gate-flagged file left in the lane
Merged combined-r7 (clean; 12 App files from bundle / club channel / journey record / motion / after-sale / workshop lanes, plus K60 Core
contract tests). No new sweep (still build 8b103a0d8), brief unchanged since 11-29 15:00, no new coordinator finding for this lane. The
merged App diff adds no raw font / tracking / raw colour / `.foregroundColor` / gradient / shadow / raw radius / bare `ProgressView()` /
raw `.gray`; the new journey-record failure state uses `ContentUnavailableView` + `CYStateActions` + `.borderedProminent` Retry (matches the
shared state pattern).
Gates: `check_design_consistency` PASS (every kind 0 except manual paging 3, handed to mp-roam / mp-nav in run 100), self-test 51 PASS,
`check_a11y_lint` 0 new, `check_scaffold` exit 0, `contract_ratchet --check` 46 / 46 new 0.

### Not done (next run)
- 3 manual paging, handed (run 100 rows). Simulator look at the next sweep; Retry prominence (run 46, coordinator); switch colour (owner).

### Run 117 (2026-11-30): merge + re-scan, no gate-flagged file left in the lane
Merged combined-r7 (clean; 14 App files from club channel messaging / team pool / activity detail / order pass / play prefs / roam passport
lanes, plus an mp-nav chat-coupon contract check). No new sweep (still build 8b103a0d8), brief unchanged since 11-29 15:00, no new
coordinator finding for this lane. The merged App diff adds no raw font / tracking / raw colour / `.foregroundColor` / gradient / shadow /
raw radius / bare `ProgressView()` / raw `.gray`; the new club-channel report / delete / block dialogs use system `confirmationDialog`
buttons with `.destructive` / `.cancel` roles (standard pattern).
Gates: `check_design_consistency` PASS (every kind 0 except manual paging 3, handed to mp-roam / mp-nav in run 100), `check_a11y_lint`
0 new, `check_scaffold` exit 0, `contract_ratchet --check` 46 / 46 new 0.

### Not done (next run)
- 3 manual paging, handed (run 100 rows). Simulator look at the next sweep; Retry prominence (run 46, coordinator); switch colour (owner).

### Run 118 (2026-11-30): merge + re-scan, no gate-flagged file left in the lane
Merged combined-r7 (clean; 28 App files from club enrollment / channel report & mention / roam finish & stamps / passport / play session /
template authoring lanes, plus K60 coop/merchant-ledger Core contract tests). No new sweep (still build 8b103a0d8), brief unchanged since
11-29 15:00, no new coordinator finding for this lane. The merged App diff adds no raw font / tracking / raw colour / `.foregroundColor` /
gradient / shadow / raw radius / bare `ProgressView()` / raw `.gray` / untyped haptic closure.
Gates: `check_design_consistency` PASS (every kind 0 except manual paging 3, handed to mp-roam / mp-nav in run 100), self-test 51 PASS,
`check_a11y_lint` 0 new, `check_scaffold` exit 0, `contract_ratchet --check` 46 / 46 new 0.

### Not done (next run)
- 3 manual paging, handed (run 100 rows). Simulator look at the next sweep; Retry prominence (run 46, coordinator); switch colour (owner).

### Run 119 (2026-11-30): merge + re-scan, no gate-flagged file left in the lane
Merged combined-r7 (clean; 21 App files incl. workshop owned library / WP07 commerce, plus states / release-readiness receipts). No new
sweep (still build 8b103a0d8), brief unchanged since 11-29 15:00, no new coordinator finding for this lane. The merged App diff adds no
raw font / tracking / raw colour / `.foregroundColor` / gradient / shadow / raw radius / bare `ProgressView()` / raw `.gray`.
Gates: `check_design_consistency` PASS (every kind 0 except manual paging 3, handed to mp-roam / mp-nav in run 100), `check_a11y_lint`
0 new, `check_scaffold` exit 0, `contract_ratchet --check` 46 / 46 new 0.

### Not done (next run)
- 3 manual paging, handed (run 100 rows). Simulator look at the next sweep; Retry prominence (run 46, coordinator); switch colour (owner).

### Run 120 (2026-11-30): merge + re-scan, no gate-flagged file left in the lane
Merged combined-r7 (clean; 16 App files from club create / official detail / activity / order / template authoring / roam mounts lanes).
No new sweep (still build 8b103a0d8), brief unchanged since 11-29 15:00, no new coordinator finding for this lane. The merged App diff adds
no raw font / tracking / raw colour / `.foregroundColor` / gradient / shadow / raw radius / bare `ProgressView()` / raw `.gray` / untyped
haptic closure; club create's city error text moved from `Color.red` to `CYColor.dangerText` (shared semantic token), and the official
collective headline is now a named view using `.cyText(.dataXL)` (shared count style).
Gates: `check_design_consistency` PASS (every kind 0 except manual paging 3, handed to mp-roam / mp-nav in run 100), self-test 51 PASS,
`check_a11y_lint` 0 new, `check_scaffold` exit 0, `contract_ratchet --check` 46 / 46 new 0.

### Not done (next run)
- 3 manual paging, handed (run 100 rows). Simulator look at the next sweep; Retry prominence (run 46, coordinator); switch colour (owner).
