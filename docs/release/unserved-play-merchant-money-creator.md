# 1.0: entries to unserved play, merchant, money and creator features

Server source compared: chengyin `origin/master` at `ebff74be80efde11523f51e900a09b373ed8b0a8` (class-level plus
method-level Spring mapping, same HTTP method). The switch is `CheinUnservedFeature.<case>.isShown`
(`CheinUI/Sources/CheinRoute/CheinUnservedFeature.swift`). The pages themselves stay in the code.

"Reachable" says whether a 1.0 Release build can open the entry today. Entries that cannot be reached are still gated
when the gate is one line, so a Debug build without `--show-unserved-features` looks like Release and deleting a case
later lists every place.

## Hidden (unserved on master)

| # | Entry | File | Case | Routes the opened page calls | On master | Hidden | Reachable |
|---|---|---|---|---|---|---|---|
| T1 | Roam ··· menu "城市大富翁" (native territory page, not the HTML game) and its fallback "城市经营" | `App/MPReviewedPageScreen.swift` (`RoamBrowserView` destinations) | territoryGame | `api/roam/territory/{nearby,my,leaderboard,claim,checkin}`, `api/city-game/dice/*`, `api/city-game/territory/*`, `api/city-game/season/*`, `api/city-game/state/*` … | no | yes | only the old MP roam page (native roam opens when signed in) |
| T2 | "城市经营" in the territory page ··· menu | `App/RoamTerritoryView.swift` (unreachable once T1 is hidden; its services need the T3 lease) | territoryGame | `api/city-game/{state,team-participation,action-budget,acquisition,onsite-tasks,neutral-tasks,arrival-evidence,task-history,player-rules,fairness}/*` | no | yes (only behind T1) | no |
| T3 | Theme play page: city board panel and the read it sends on opening | `App/SessionPlayRuntimeView.swift`, choke point `App/ReviewedCityGameLease.swift` (`cityGameLease`) | territoryGame | on open: GET `api/city-game/{current,points,participation}`; then `api/city-game/game/*` | no | yes (lease nil, no request) | page yes (served); panel only in Debug today |
| T4 | Play page: city-orientation recovery banner | `App/SessionPlayRuntimeView.swift` | territoryGame | GET `api/city-game/{view}/request/{id}` | no | yes | only with a pending city journal |
| T5 | Own profile: attributes, title equip, season delta | `App/AccountView.swift` (`memberAttributesService` comes from `makeCityMonopolyService`, nil without the lease of T3) | territoryGame | GET `api/member/attributes`, `attributes/ledger`; POST `api/member/titles/equip` | no | yes | old 我的 page only |
| T6 | Notification tap / foreground island with `territoryId` (protection notice, 开护盾) | `App/MPParityDeepLinkEntry.swift` (`MPNotificationTapRouter`) | territoryGame | none; opened the territory property | — | yes: territory id dropped, the tap lands on the roam tab (served) | only from a server push |
| T7 | Merchant workbench "城市经营" (city game merchant operations) | `App/MerchantOperationsViews.swift` | merchantAuthoring | `api/city-game/merchant/operations/*` | no | yes | merchant side is Debug only |
| H1 | Private home "回家" section and its load on opening | `App/PrivateHomeView.swift` | returningHome | `api/native/home/return{,/policy,/account,/runs,/verify,/restore,/receipt}` | no | yes | no (private home link never passed) |
| H2 | Debug "Play gap" › 回家 row | `App/PlayGapMiscSurfaces.swift` | returningHome | GET `api/native/home/return/policy` | no | yes | Debug only |
| L1 | Settings row "位置共享" (personal sharing) | `App/SettingsView.swift` | personalLocation | `api/location-share/personal/*` | no | yes | old settings page only; no approval installed |
| P1 | Team pool section in a stop's help (hint / skip / timer), team pool run status, and GET `api/team/pool` sent when the L19 station page or the old play page opens | `App/TeamPoolHintSection.swift` (`AppSession.teamPoolHint`, one gate for every site) | teamPool | GET `api/team/pool`, POST `pool/{hint,skip,timer/start}`, GET `pool/requests/{id}` | no | yes (no model, no request) | station page yes |
| X1 | Team social layer: follow-the-leader pill, 队伍 chip, panel, pause cover, team vote; polls every 6 s | `App/TeamSocialViews.swift` | playExtras | GET `api/team/social/state`, POST `sync`, `vote/{open,cast,close}`, `imposter` | no (granted, so it did reach the wire) | yes | old play page (deep link `pages/play/index`) |
| X2 | Festival narration strip on the play header, loaded on opening | `App/PlayRetentionLayer.swift` | playExtras | GET `api/festival/overlay` | no | yes (served `api/play/rpg/status` clocks stay) | old play page |
| X3 | Account row "城市日课" (daily question, streak, festival calendar) | `App/CityDailyLessonView.swift` | playExtras | `api/retention/{daily-question,streak,daily-question/grid,daily-question/answer}`, `api/festival/calendar` | no | yes | old 我的 page |
| X4 | Theme weather on the play scene (topic environment read on opening) | `App/NativeR2/MapHome/MapWeatherLayer.swift` | playExtras | GET `api/play/environment` | no | yes (served `api/map/weather` fallback stays) | old play page |
| M1 | Merchant workbench › 其他工具 › merchant authoring row (and the section when it is the only row) | `App/MerchantHomeView.swift` | merchantAuthoring | gap page standing for `api/merchant/authoring/*` | no | yes | Debug only (merchant side) |
| M2 | Merchant business home › 城市价值 | `App/MerchantBusinessViews.swift` | merchantAuthoring | `api/merchant/city-value/{report,result/{id},events,event/{id}/benefit}` | no | yes | Debug only |
| M3 | Merchant content › 原供给撤回结果 | `App/MerchantContentViews.swift` | merchantAuthoring | GET `api/merchant/offer-withdrawal/request/{current,result}` | no | yes (C8 withdrawal rows stay, served) | Debug only |
| M4 | Public merchant home › 门店游戏 / 游戏说明 row | `App/PublicMerchantHomeView.swift` | merchantAuthoring | GET `api/merchant/authoring/player/{id}/game`, `…/requests/{rid}` | no | yes | **yes** (public merchant page) |
| M5 | Theme editor › node › 玩法 "选择商家草稿" field and its 玩法 header | `App/ProjectEditDetailForms.swift` | merchantAuthoring | POST `api/merchant/authoring/draft-selection/{list,resolve}` | no | yes | **yes** (old project editor from publishing) |
| R1 | Old 我的 › 奖励 (non-cash rewards and pledge claims) | `App/AccountCollectionFavoritesView.swift` | moneyExtras | `api/rewards/noncash/*`, `api/reward-pledge/*` | no | yes | likely (registration › 查看我的报名 opens old 我的) |
| R2 | Verification page › pledge rows (核销奖励, 奖励草稿, 统计/管理, 冻结, unavailable text) | `App/NativeVerificationView.swift` | moneyExtras | `api/reward-pledge/{fulfilment/*,drafts,versions/{id}/hold,versions/{id}/withdraw,review,ops}` | no | yes (refresh and records stay) | merchant side / old participation detail |
| R3 | Order detail › 套餐 hub rows 套餐, 核销码, 转赠, 续期意向, 申诉 | `App/BundleCommerceMount.swift` (`BundleCommerceCatalog.shows`) | moneyExtras | GET `api/free-explore/bundle/{shelf,voucher}`, `/transfer/*`, `/renewal-intent`, `/voucher/appeal` | no | yes (served rows stay) | no today (bundle read approval nil) |
| C1 | "专业服务" button in the install sheet (result and each installed row) | `App/WorkshopPaidInstallView.swift` | creatorWork | POST `api/workshop/purchased/professional-{targets,operations}/*` | no | yes (install itself stays, served `api/workshop/v2/purchased/install/*`) | old 我的 › 已购 |
| C2 | Creator content center: maintenance workbench and post-game outcome rows, and their probes on opening | `App/CreatorStudioMount.swift` (`AppSession.creatorStudioService`) | creatorWork | on open: GET `api/creator/maintenance/tickets?limit=1`, GET `api/creator/analytics/post-game-outcome`; on tap `api/creator/feedback`, `api/creator/maintenance/*` | no | yes (no service, no probe) | old 我的 |
| C3 | "声明素材包使用许可" on each own template row | `App/TemplateAuthoringMineView.swift` | creatorWork | POST `api/workshop/creator/pending-packages/*`, `api/workshop/creator/public-theme-use/*` | no | yes | **yes** (my templates from publishing) |
| C4 | "升级" / "恢复升级" links on a licence | `App/ModUpgradeView.swift` (`ModUpgradeLicenseLink`, `ModUpgradeOriginalRecoveryLink`) | creatorWork | `api/mod-upgrade/*` | no | yes | old 我的 › 许可 |
| C5 | Old 我的 › creator section: 已拥有 (owned packages) | `App/AccountView.swift` (`WorkshopOwnedAccountLink`) | creatorWork | POST `api/workshop/owned/{list,detail,package}` | no | yes (已购 stays, served `api/workshop/v2/purchased/*`) | old 我的 |
| C6 | Old 我的 › creator section: module store and 许可 (licences, with their install links) | `App/AccountView.swift` (`WorkshopCommerceAccountLink`, `account.workshopLicenses`) | creatorWork | `api/mod-commerce/*` (GET licences on opening), `api/mod-installation/*` | no | yes | old 我的 |
| C7 | Upgrade page › 继续原安装 link | `App/ModUpgradeView.swift` | creatorWork | `api/mod-installation/*` | no | yes | only inside the hidden upgrade page |

## Checked and left visible

| Entry | File | Routes | On master | Why visible |
|---|---|---|---|---|
| Video bounty page and rows | `Core/VideoBountySource.swift`, `App/MPParityAccountLinks.swift` | all 8 `api/video-bounty/*` | yes | served (already hidden in v1 by QA-217, untouched) |
| Host tip rows | `Core/HostTipSource.swift` | `api/host-tip/{config,config/mine,prepare,intent/mine,intent/{id}/cancel}` | yes | served (already off through `ReleaseMoneyWriteSwitch`, untouched) |
| Cooperation deposit | `Core/CooperationFlowContracts.swift` | POST `api/coop/deposit/{create/app,status,refund/retry}` | yes | served |
| Wallet bank withdrawal preflight | `Core` fund preflight | POST `api/fund/preflight/bank-withdrawal`, `{id}/confirm`, `{id}/reject` | yes | served |
| Supply withdrawal (C8) | `App/MerchantOfferWithdrawalHostView.swift` | POST `api/coop/offer/withdraw`, `chapter-application/mine` | yes | served |
| Bundle catalog, order, receipt, refund quote, reservation, cancel, exit, merchant reservations | `App/FreeExplore*`, `App/MerchantBundleReservationsView.swift` | `api/free-explore/bundle/*` (served list) | yes | served |
| Play check, game session, orienteering scoring, seat invitation claim | `Core` | `api/play/check/*`, `api/game/session/*`, `api/orient/scoring/session/*`, POST `api/play/seat-invitations/claim-phone` | yes | served |
| Workshop purchased list, detail, install, installed text | `App/WorkshopPurchased*`, `App/WorkshopPaidInstallView.swift` | `api/workshop/v2/purchased/*` | yes | served |
| HTML games Monopoly, Mist, Orienteering and their channel/lobby (`api/play/crew`, `presence`, `invites`, `people`) | `CheinUI/Sources/L19Games`, `App/CheinDataL19CityPlayLive.swift` | — | partly no | own App Store switch, not touched |
| Team area sharing | `Core/PlayerGapRoutes.swift` | `api/team/area/*` | no | team location has its own server switch, not touched |
| Template author requests | template authoring editor (`TemplateAuthoringCoordinator` with `TemplateAuthoringRequestHTTPService`, built in `App/AppCompositionRoot.swift`; opened from 模板创作 `TemplateAuthoringLaunchView` and my templates) | POST `api/template/author-requests/submit`, `read` | **no** | owner 12-22: templates stay as they are; named here so it is not forgotten |

## Not gated (cannot be reached and has no single entry to gate)

`CityRoamRootView` / `SessionCityRoamRoot` / `CitySessionHomeRail` (mounted only in design fixtures), City Monopoly
Live Activity (fed only by the unmounted board), `PublishTabRootView` creator toolbar (fixtures only),
`WorkshopPurchasedLibraryView` upgrade (`makeUpgrade` never passed), player city value panels (unmounted), L17 找队友
row (sample data only), `api/play/route-action`, `api/play/advanced/time-window`, `api/play/egg/collect`,
`api/play/reactive/line` (services never configured), `api/play/city-orientation/*` (no approval).
