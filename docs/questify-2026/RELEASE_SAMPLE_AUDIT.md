# Release sample-data audit (B02 / L12)

Branch `crit/release-sample` (from `origin/native/launch-1217`). Lane: crit-sample.

## Rule

A Release build never shows prototype samples. `CheinData` (CheinUI/Sources/CheinRoute/CheinData.swift) now has:

- `CheinData.samplesAllowed`: `false` in every non-DEBUG build; in DEBUG only while no live provider is registered (previews, CheinHost, unit tests).
- `CheinData.releaseSamplePages`: pages allowed to show samples in Release. **Empty**, enforced by `Tests/ContractChecks/test_release_sample_pages.py`.
- `CheinData.showsSample(_ page:)`: the gate for content that has no live provider at all.
- `CheinData.source(_:page:)` → `CheinSource.live(provider) / .sample / .unavailable`: the resolve-or-unavailable form for pages that fall back when nothing is registered. In Release the result is never `.sample`.
- `CheinUnavailable` (CheinDesign): the shared "暂未开放 / Not available yet" and "需要更新 App / Update the app" state.

## Part A: `CheinData.resolve` fallback sites

Every protocol a page resolves has a provider registered by `CheinDataLiveRegistry.register(session)` (App/CheinDataLiveRegistry.swift; L19 is registered from `L20PlayLiveRegistration`). In Release `AppSessionContainer` always builds a session (the only `session = nil` path is the DEBUG screenshot harness), and `NativeSessionRoot.init` registers all providers before any native page renders. So the `resolve(...) == nil → sample` branch is unreachable in Release at every site below. Decision for all rows: **keep live wiring; nil branch is DEBUG-only** (new code should use `CheinData.source(_:page:)`).

| Protocol | Resolve sites (CheinUI/Sources) | Release provider |
|---|---|---|
| L01FrameData | L01Frame/L01FrameData.swift (2) | App/CheinDataL01FrameLive.swift |
| L02DiscoverData | L02Discover/L02DiscoverData.swift (2) | App/CheinDataL02DiscoverLive.swift |
| L02DiscoverSocialData | L02Discover/L02DiscoverSocialData.swift | App/CheinDataL02DiscoverSocialLive.swift |
| L03RoamLiveData / L03RoamWalkData | L03RoamLive/L03RoamLiveData.swift, L03RoamWalkData.swift | App/CheinDataL03RoamLiveLive.swift |
| L04PassportData | L04Passport/CityStampPage, HistoryPage (2), PassportPage (2), ToolsPages (4) | App/CheinDataL04PassportLive.swift |
| L05JourneyData | L05Journey/Flow.swift, L05JourneyData.swift | App/CheinDataL05JourneyLive.swift |
| L06MessagesData | L06Messages/L06MessagesData.swift | App/CheinDataL06MessagesLive.swift |
| L08ClubsData / L08ClubAdminData | L08Clubs/Chrome (4), ClubDetail, ClubForms (2), ClubRest (10), L08AdminBData (2), L08ClubsData (2), L08OpPages (5) | App/CheinDataL08ClubsLive.swift, CheinDataL08ClubAdminLive.swift |
| L09 (ClubOffice, Customers, Checkin, Governance, EventOps, Payout) | L09ClubOffice/Catalog, L09*Live.swift, L09ClubOfficeData | App/CheinDataL09ClubOfficeLive.swift |
| L10TeamsData | L10Teams/Catalog.swift | App/CheinDataL10TeamsLive.swift |
| L12PassesData | L12Passes/L12PassesData.swift | App/CheinDataL12PassesLive.swift |
| L13OrdersData | L13Orders/Session.swift | App/CheinDataL13OrdersLive.swift |
| L14WalletData | L14Wallet/L14Model.swift | App/CheinDataL14WalletLive.swift |
| L15AccountProfileData / L15SettingsData | L15Account/L15AccountProfileData, L15SettingsData | App/CheinDataL15AccountProfileLive.swift, CheinDataL15SettingsLive.swift |
| L16GrowthData | L16Growth/L16GrowthData.swift | App/CheinDataL16GrowthLive.swift |
| L17TopicsData | L17Topics/L17TopicsData.swift | App/CheinDataL17TopicsLive.swift |
| L18PublishData | L18Publish/Catalog, GameImportScreen, L18PublishData, PublishActivityScreen, PublishTemplateScreen (2), TemplateEditorScreen (2), TopicEditorScreen (4), TopicMerchantApplyScreen, TopicMerchantScreen (3), TopicPricingScreen (3) | App/CheinDataL18PublishLive.swift |
| L19GamesData | L19Games/L19Model.swift | App/CheinDataL19GamesLive.swift |
| L20PlayData | L20Play/Catalog, Fid5Circle, Poi | App/CheinDataL20PlayLive.swift |

Lanes with **no** provider: L07Discord and L11Checkout. Both are gated without `resolve`: L07 shows "频道功能暂不可用" whenever hosted (`L07Discord.unavailableTitle`), and L11 refuses to open the pay sheet when live (`acceptsPayment = !CheinData.liveFlag`).

## Part B: sample content that bypasses `resolve` (the real Release leaks)

These pages are hosted live but render fixtures or fake "success" timers without consulting a provider.

| # | Page / surface | File | What leaked | Decision | Status |
|---|---|---|---|---|---|
| 1 | 模板编辑 save / publish (`template-editor`, `publish-template`) | L18Publish/Catalog.swift, TemplateEditorScreen.swift | Fake 草稿已保存 / 已提交 timers | **Wire**: live hosts the app's template authoring flow (`pages/publish/template-intro/index` → /api/template/draft, /api/template/publish). Native editor backstop refuses to fake a save. | Done (crit-sample) |
| 2 | 导入游戏 (`game-import`, publish menu, My Templates footer) | L18Publish/GameImportScreen.swift, L01Frame/Session.swift, L17Topics/MyTemplates.swift | Fixture import list and fake import | **Hide**: no import endpoint. Entry points removed in Release; page shows `CheinUnavailable`. | Done (crit-sample) |
| 3 | 我的模板 收藏 / 导入的 tabs | L17Topics/MyTemplates.swift | Fixture rows under a live provider | **Hide**: no favorites/imported read. Only 我创建的 shows. | Done (crit-sample) |
| 4 | 活动导演台 (club event detail) | L08Clubs/ClubDetail.swift | Live capsule opened a dead link | **Hide** in live (no director endpoint; L09 `club-director` already shows 此功能暂不可用). | Done (crit-sample) |
| 5 | Team create (`team-create`) | L10Teams/TeamCreateView.swift, Catalog.swift | Hardcoded tickets, sizes 2…6, 1.1 s fake success | **Wire**: `TeamCreateLiveView` → owned team-open registrations, `TeamCoordinator.loadCreation` sizes (≤ 4), /api/team/create. Sample sizes capped to `L10TeamLimits.sizes` (2…4). | Done (crit-sample) |
| 6 | Team detail leave / ready (`team-detail`) | L10Teams/TeamDetailView.swift, MyTeamsView.swift | Prototype detail with fake timers | **Wire** leave: `TeamDetailLiveView` → /api/team/info (membership required), /api/team/quit. **Hide** ready: no endpoint. | Done (crit-sample) |
| 7 | Order team sheet sizes | L13Orders/Screen.swift | Offered 6-person teams | **Cap** at backend max 4. | Done (crit-sample) |
| 8 | Mini player | L01Frame/Session.swift | Fixture "now playing" bar | **Hide** in Release (`showsSample("mini-player")`). | Done (crit-sample) |
| 9 | Unknown play-kit id | L20Play/Kits.swift, Models.swift | Fell through to QuizKit | **Update-app state** (`CheinUnavailable(.updateApp)`); `qa` is an explicit case. Minimal touch in a crit-play file. | Done (crit-sample) |
| 10 | Order detail payment method | L13Orders/OrderDetailView.swift, App/CheinDataL13OrdersLive.swift | Always "微信支付" | **Wire**: server `paymentTypeLabel`; row hidden when absent; neutral 实付 / 交易单号 labels. | Done (crit-sample) |
| 11 | Play session, 25 practice kits, Arrive fake scan | L20Play/* (e.g. Arrive.swift `recognize()` 0.9 s timer) | Fake recognition and kit results | Wire or hide — **crit-play** (L19/L20 owner). | Open, other lane |
| 12 | Report / block across CheinUI | various | Toast-only reports | Wire to report endpoints — **crit-safety**. | Open, other lane |
| 13 | Play result share sheet, deep links | L11Checkout/Chrome.swift share, L20 result | Sample share targets | **crit-result**. | Open, other lane |
| 14 | L11 checkout / activity detail when routed natively | L11Checkout/* | Fixture activity; free tickets reach `showSuccessPreview` | **Hide or route to the app's activity flow** — L11 owner. Pay sheet is already blocked live. | Open, other lane |

## Contract

`Tests/ContractChecks/test_release_sample_pages.py` asserts: `releaseSamplePages` is empty; `samplesAllowed` is false outside `#if DEBUG`; KitHost's `default:` is not QuizKit; and the mini-player, game-import, template-editor and My Templates gates stay in place.
