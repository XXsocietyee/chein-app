# QA-PLAY-1219: wallet play start (QA-060) and free self-play on topic detail (QA-059)

Lane `qa-play`, branch `qa/play-1219` (from `origin/qa/p0-1219`). Evidence: `~/Desktop/Questify-2026-v2/QA/TEST-STATUS.md` §2d,
shots `QA/shots/r3b-*`. One commit per item. No simulator or local xcodebuild; compile through `cheinui-compile.yml`, tests
through `ios-tests-hosted.yml` (GitHub-hosted). TEST backend only; DB reads on `cy_e2e_r2` were read-only.

| Item | Commit | What changed |
|---|---|---|
| QA-060 (P1) | `2ba77b7d4` | 票夹 → 开始游戏 starts the scoped play; 返回 pops to 票夹; one back chevron |
| QA-059 (P1) | `2fdb7f3a1` | Topic detail offers ¥0 self-play (免费开玩) and lists live sessions in 选择场次 |

## QA-060: 票夹 → 开始游戏

Root cause, three parts (the ticket row itself is valid: 992240, owner_type 1 / topic 992001, paid, not expired):

1. `CheinAppRoot` routed `.games` with empty params, so the wallet's `topicId` / `activityId` never reached `play-session`;
   `L19PlayScope.from(params:)` was nil and the page showed 链接已失效 with no `/api/play/*` call.
   Fix: `L19RootParams.filter` passes `topicId` / `activityId` to `play-session` only.
2. Back at the L19 lane's root called `CheinRoute.exitRoute()` (the outer frame → 首页).
   Fix: `L19Session.leave`, set by `L19Stage` while the lane is a pushed page (`isPresented`), dismisses that page.
3. The system back button showed next to the lane's own chevron. Fix: `navigationBarBackButtonHidden(isPresented)`.

Also: the L13 redeemed-result 开始游戏 now merges the ticket's `play` scope into its params.
Tests: `CheinAppTests/PlayTests` (scope reaches play-session; back at a pushed root leaves through the pushing lane),
`AppUnitTests/TicketWalletPlayEntryTests.testSelfPlayPassOpensItsTopic` (the 992240 row → `.topic(992001)`).

## QA-059: free self-play on topic detail

Topic 992001 on TEST: `self_play = 1`, `self_play_price = 0.00`, lifecycle 3. The L17 detail never read self-play, and the
App's self-play flow was hard-gated on `selfPlayExternalCheckoutApproved` (always false) with no route grants and no
consent document. Coordinator decision: option A plus the read side of C; no new UI, no backend change.

- Read side (`App/CheinDataL17TopicsLive.swift`, `L17TopicsData.swift`): `L17LiveTopic.selfPlayPrice` (nil unless
  `selfPlay == 1`) and `tickets` (`L17LiveTicket`); cached on a detail read only (list rows don't clear them).
- Topic detail CTA (`Topics.swift`): when the live detail's self-play price is ¥0 the existing CTA reads 免费开玩 / Play free
  and presents the App's `SessionTopicSelfPlayView` (TopicSelfPlaySheet: quote → consent → `registration/create`, no
  payment step for ¥0) as a real `.sheet` (its own NavigationStack, so no nesting). Signed out → login. The provider hook
  `l17SelfPlayPage(topicID:)` returns nil unless `AppSession.topicSelfPlayFlow` can be built.
- 选择场次 (live): lists the detail's sessions read-only (name, time, price, remaining / 已售罄); the 场次暂未开放 empty state
  stays for topics with none. v1 still sells no session in the app.
- Gate: `TopicSelfPlaySaleGate.flowApproved` — `selfPlay == 1` and (external checkout approved **or** price == 0). Paid
  self-play is unchanged (needs the approval, and its pay step stays behind `ReleaseMoneyWriteSwitch`).

### Lease change (for the owner)

`ReviewedProductionGateLeases.sessionDependencies` now, for **player / club only** (`socialRole`):

- issues `selfPlaySignupRoutes()`: `topicSelfPlayRead` (`api/topic/info-to-user`, `api/registration/info`),
  `topicSelfPlayCreate` (`api/registration/create`), `topicSelfPlayConsentRead` (`api/compliance/consents/latest`),
  `topicSelfPlayConsentWrite` (`api/compliance/consents`). **No `topicSelfPlayPay` / `registration/pay/app`.** All four
  paths are already `liveInProduction` in `ChinaReviewedRouteCapability`; none is a money route.
- passes `signupDocument: SignupNoticeDocumentProvider.configured()`.

`selfPlayExternalCheckoutApproved` and `selfPlayPayment` stay false; `externalCheckoutApproved: false` is untouched.
The create body is still pinned by `TopicSelfPlayRuntimeTransport` (`payChannel` "APP" is accepted by the backend for a ¥0
order; it only picks the SDK for paid ones).

### Consent document (coordinator answer B)

- Version: the server stamps `compliance.doc-versions.activity_host_data_sharing` (v2.1) on every AGREE and exposes it
  nowhere else. The provider pins `v2.1` and `LatestSignupNoticeDocument` raises it to a newer version on the user's latest
  AGREE (`consents/latest`). The flow still requires the AGREE readback to carry exactly that version, so a server bump
  fails closed (consent error), never a silent mismatch.
- URL: new Info.plist key `QuestifySignupNoticeURL` (`QUESTIFY_SIGNUP_NOTICE_URL`). Base (Debug / tests) =
  `api/agreement/get?type=activity_host_data_sharing`, resolved against the session's https API base (TEST host);
  Release.xcconfig = empty → no document → self-play hidden in production.
- **Owner TODO:** supply the official https notice URL for `activity_host_data_sharing` and set it in Release.xcconfig.

Tests: `AppUnitTests/ReleaseCommerceNoPurchaseTests` (¥0 enabled without checkout approval; paid / ¥0.5 stay closed;
selfPlay = 0 hidden; routes issue no payment and pass catalog validation; empty URL hides the flow; version pick),
`L17TopicsTests/SelfPlay.swift` (free offered, paid not, none hidden, a list row keeps the detail's self-play and sessions).

## Checks

- `check_no_nested_navigation_stack.py`: ok. `tools/check_test_shards.py`: 0 errors.
- Contract modules reading the touched files (192): same failing set as before the change (AppSession line cap held at 7977).
- CI: compile https://github.com/XXsocietyee/chein-app/actions/runs/50497540089 ; hosted tests (cheinui, appunit 02/04)
  https://github.com/XXsocietyee/chein-app/actions/runs/50497543733

## Left

- Owner: official signup-notice URL (above). On TEST the CTA appears for 992001 in Debug builds; Release hides it.
- Not verified on a device (no simulator in this lane).

## CI results

- Compile (`cheinui-compile.yml`, run 50497540089): success.
- Hosted (run 50497543733): cheinui success (PlayTests, L17 SelfPlay), appunit 01 / 03 success. 02 and 04 fail only in
  tests outside this change; `ReleaseCommerceNoPurchaseTests` (02) and `TicketWalletPlayEntryTests` (04) pass. The
  failures are production-host switch / grant assertions (`ReviewedAreaSwitchTests`, `PlayGapOwnerGrantTests`,
  `BeGapMerchantSwitchTests`, `ReviewedChinaLaunchCompositionTests`, …) — pure host functions this branch does not
  touch; the branch has no `Core/` or `ReviewedAreaSwitch` change over `qa/p0-1219`, whose
  `ChinaReviewedRouteCapability` differs from the last full appunit baseline (integrate/data-1219).

## Native rules (NATIVE-RULES.md, merged from origin/native/launch-1217)

R1 follow-up (`L19 pushed root`): the pushed L19 page from 票夹 now keeps the **system back** at top-leading (pops to 票夹,
edge-swipe works) and draws no hand-drawn chevron there: `CheinBackButton` reads the new `cheinSystemBack` environment
(CheinDesign) and renders nothing while L19Stage sets it (`isPresented && model.stack.isEmpty`). The system back is hidden
only on an in-lane step (`isPresented && !model.stack.isEmpty`), where the lane's existing back steps the lane — that
in-lane chrome is pre-existing R1 debt (L19 draws its own top bar everywhere), not new. The L19 live-stop and scanner sheets
reset the flag. The redeemed-result and L17 changes add no chrome.

`check_native_rules.py` on every touched UI file: all violation / adoption counts unchanged vs `qa/p0-1219` (no new
violations). Whole tree vs `native-rules-baseline.json` fails on counts this branch does not touch (geometry_reader,
tap_gesture_not_button, hardcoded_color from the base). `check_no_nested_navigation_stack.py`: ok.

§4 checklist, touched screens (L19 pushed root; L17 topic detail CTA + 选择场次 list; self-play opens the existing
TopicSelfPlaySheet unchanged):

| # | L19 pushed root | L17 topic detail / 选择场次 |
|---|---|---|
| 1 ★ system back, no chevron | Y at root (in-lane steps: pre-existing N) | n.a. (unchanged chrome) |
| 2 ★ sheet Close/Done | n.a. | self-play = existing TopicSelfPlaySheet (unchanged) |
| 3 ★ one sheet at a time | Y | Y (system `.sheet`, own presentation) |
| 7 ★ no custom header/chips/toast | pre-existing L19 top bar | pre-existing L17 chrome; new rows are static text |
| 8 ★ / 10 ★ glass, colours | Y (no change) | Y (CheinDesign tokens only) |
| 12 ★ fonts | Y | Y (`.chein` text styles) |
| 17 ★ tappables are Buttons | Y | Y (CTA unchanged; session rows not tappable) |
| 23 back returns to entry | Y (to 票夹) | Y |
| 24 ★ copy | Y | Y (免费开玩 / Play free, 免费 / Free) |
| 26 zh + en | Y | Y |
| 31 ★ VoiceOver | Y | Y (session row combined) |

Mini-program issues found: none.

## Round 2 (dispatch ctx_826ac6ed9ddd): QA-065, QA-061, R1 B+C on L19, QA-064

### QA-065: 首页 → 圣诞颂歌 showed 暂时无法查看圣诞路线 (`96e3c8f8e`)
The app gated the hunt on reading the first route topic (`topicReader.topicDetail(id: 9920001)`). TEST answers HTTP 200
with body `{"code":404,"msg":"主题活动不存在"}`, and `cms_topic` in `cy_e2e_r2` has no 9920000–9929999 rows, so
the gate always failed. MP `subpackageJourney/pages/xmas/index.js` makes no request ("数据全在分包里,不发请求"): the city
list is the bundled catalogue, and a route's topic is read only when it opens. Both gates now follow the MP:
`PlayerChristmasRoutes` (App/QuestifyApp.swift, the home-menu path in the QA shot) shows `XmasHuntHomeView` directly, and
`l05Xmas()` (App/CheinDataL05JourneyLive.swift) loads the catalogue without the topic read. On TEST, opening a route still
lands on 主题活动不存在 until the 992xxxx xmas topics are seeded. That is test data, not an app bug.

### QA-061: 票夹 → 开始游戏 → 链接已失效 → 返回 left 票夹 without a back
QA ran `qa/parity-1219 @ a0569f154`, which is before QA-060 (`2ba77b7d4`). In that build, 返回 on the empty L19 stack
called `CheinRoute.exitRoute()`, which exits the whole frame route instead of popping play-session. Since `2ba77b7d4`,
back at a pushed L19 root goes through `leave` (`dismiss`), which pops only play-session, and 票夹 keeps its L13 back.
The rework below keeps that path; the SwiftPM tests `backAtAPushedRootLeavesThroughThePushingLane` and
`anInLaneStepIsAPushWithItsOwnSession` cover it. No separate commit was needed.

### R1 B+C on L19 (coordinator msg_6744b0d701a8) (`832385e52`)
- In-lane steps are navigation pushes. `L19Session.go` appends an `L19Frame` to `pushes`, and `L19GamesRoot` is a
  `CheinLaneStack` over it.
  - An L19 page gets its own session copied from the page that pushed it (`child(_:)`: theme, look, progress, settings).
  - Another lane's page is pushed as that lane's own root (`CheinRoutedPage`), with its back popping that one step.
  - The system back pops one step; the custom stage edge swipe and `model.stack` are gone.
- On every pushed page `cheinSystemBack` = `isPresented`. `CheinBackButton` (inside `L19TopBar`, `L19Mask`, the HUDs
  and the pages) draws nothing there, and `L19SwipeBack` stands down for the system swipe.
- Running game and story:
  - `L19RunClose` puts the system Close (`Button(role: .close)` on iOS 26, a 关闭 / Close text button before that) at
    `ToolbarItem(placement: .cancellationAction)`.
  - Close asks with a system `.alert` (sheet kit A): 离开这一局？/ Leave this run?, 离开 / Leave (destructive),
    取消 / Cancel.
  - While the run is on, `.navigationBarBackButtonHidden(running)` turns off the back and its interactive swipe.
  - Applied to `L19GameShell` (Monopoly / 城市迷雾 / 城市定向 / local play-session; only while the game file is
    loaded) and the story screens: `L19HUD` with confirm, and the play-session leg header. Their hand-drawn
    leaveStory backs are removed.
  - The server live run (`L19LivePlay`) keeps the plain system back because its progress is saved on the server.
- `check_native_rules.py CheinUI/Sources/L19Games`:

  | rule | before | after |
  |---|---|---|
  | custom_back_button | 1 | 0 |
  | back_button_hidden | 0 | 0 |
  | hidden_nav_bar | 0 | 0 |
  | fixed_font_size | 15 | 14 |
  | everything else | unchanged | unchanged |

  Whole tree: custom_back_button went from 16 to 15 against the baseline, with no new regressions (geometry_reader,
  tap_gesture_not_button and hardcoded_color are over the baseline on the base branch).
  `check_no_nested_navigation_stack.py` is ok, and `check_test_shards.py` reports 0 errors.

§4 checklist (L19 pushed pages):

| # | Result |
|---|---|
| 1 ★ system back | Y: every pushed step, no chevron |
| 2 ★ Close | Y: `.cancellationAction` on running game/story |
| 3 ★ one sheet at a time | Y |
| 5 alert for a critical confirm | Y: leave-run `.alert` |
| 7 ★ custom header | pre-existing L19 top bar (title only now) |
| 8 ★ / 10 ★ glass, colours | Y |
| 12 ★ fonts | Y: one fixed size removed |
| 17 ★ tappables are Buttons | Y |
| 23 back returns to entry | Y: one step per back |
| 24 ★ copy | Y |
| 26 zh + en | Y |
| 31 ★ VoiceOver | Y: system Close label |

### QA-064: no entry to City Monopoly / 城市迷雾 / 城市定向 (not changed, needs a product call)
- In the MP, `pages/play/circle/index` with no `topicId` shows 探索链接不完整 · 返回首页, exactly what the app shows. It is
  a retired compatibility shell for old share cards ("站内已无入口").
- The MP home banner 揭开城市迷雾 opens 漫游 (`/pages/roam/index`), the same as the app's 开始探索.
- The MP 玩法 / 全部主题 shelf is on the 发布 (creator) tab (`pages/templatedetail/shelf`, `/api/template/list`). It lists
  game templates, not a player games hub. There is no player entry to Monopoly / Mist / orienteering anywhere in the MP.
- The coordinator answered (msg_336d6ac4a3d9). City Monopoly is on hold while the owner decides whether v1 gets an app-only
  entry; no theme-picker row was added.
- Verified by code and TEST reads (no simulator):
  - 城市迷雾 = 首页 开始探索 → `session.open("roam")` (the 漫游 fog). QA r4-206 already shows the fog map.
  - 城市定向 = 票夹 → 开始游戏. TEST topic 992001 is `product_type` 1 (城市定向), has 6 `cms_topic_node` rows, and player
    9004 holds registration 992240 for it. The ticket's `topicId` reaches play-session (`L19RootParams`, QA-060), which
    reads `api/play/nodes`.
  - Both parts close as matches-MP.
- QA-053 / QA-055 / QA-056 were already fixed on `origin/qa/p0-1219` (`2bf2c3594`), so they were not redone. A dry-run merge
  of that branch with this one (`git merge-tree`) has no conflicts, including `CheinLaneStack`, which L19 now uses.

CI at `832385e52` (includes `96e3c8f8e`; that commit's own compile run was cancelled when this one superseded it):
- compile [50524823025](https://github.com/XXsocietyee/chein-app/actions/runs/50524823025): success.
- hosted tests, suites=cheinui [50524826692](https://github.com/XXsocietyee/chein-app/actions/runs/50524826692): success.

Contract checks: the modules that read the touched files fail the same tests before and after the change (all pre-existing).

Mini-program issues found: none. The xmas topics 9920001… referenced by the MP and app catalogue are missing on TEST.

## Round 5 (dispatch ctx_15aae5ec81a1): QA-074, QA-075, QA-073, QA-077 on QA build 3263a7597

### QA-074 + QA-075: live-run stations (`c8438f499`)
- QA-074 root cause: every TEST station (templates 992101–992106) has `advanced_config_json`, so
  `PlayExperienceCoordinator.review()` threw `invalidAction` before any request went out (`hasAdvancedPrerequisite`, kit
  not ready). The banner from `report()` was drawn on the stage under the sheet, so the player saw nothing.
- A station now opens the full station page when the run is server-judged (`mode` 1) and the station has a kit or a
  non-answer task (`L19GamesLive.needsStationPage`). The page is the existing `PlayExperienceNodeView` (App), shown in a
  system sheet with a `.cancellationAction` Close. It does what MP `pages/play` `startGame` / `onAdvancedReady` do: the kit
  first (`PlayAdvancedView`: qa pick options, d20 / d6 dice, hint ladder, photo check), then the base task (arrive for
  vm 0/5/8/9/10, else the answer). Camera and library sheets are the same as the session play runtime.
- Plain answer / arrive / scan stations keep `L19LiveStopSheet`. Its result (accepted / rejected / pending /
  unavailable) now shows inside the sheet (`play.live.notice`) as well as in the toast.
- The raw seed label: TEST puts `E2E 站点：qa_pick` in `cms_topic_node.description` and the real title in `hook_text`.
  The station lead is now `storyText ?? hookText ?? description`, the order of MP `utils/game-shell.js`.
- This stays minimal so it fits the full type coverage on `feat/all-task-types-1219`: the only CheinUI contract is
  `L19PlayStation.kit` plus `L19GamesData.l19StationPage(scope:stationID:)` (defaults to nil). Every type renderer is
  the existing App one.
- Test: `TicketWalletPlayEntryTests.testPlaykitAndPhotoStationsOpenTheStationPage`.

### QA-073: 免费开玩 did nothing for a merchant account (`fa1b87316`)
- `AppSession.topicSelfPlayFlow` only builds the flow for roles player and club, so for merchant 9005 the topic page got
  no self-play page and only toasted 自助开玩暂未开放. Now `L17TopicsData.l17SelfPlayRefusal(topicID:)` gives the reason,
  and the topic page shows it as a system `.alert` (sheet kit A, 知道了 / Got it). For a merchant account the reason is
  商家不能报名俱乐部活动 / Merchant accounts can't sign up for club events, the server's own refusal.
- If the server refuses the create itself, `TopicSelfPlayHTTPClient.create` reads the `{code, msg}` envelope
  (code ≠ 200) and throws `TopicSelfPlayFailure.refused(msg)`. `TopicSelfPlayFlow.serverMessage` keeps the text, and
  `TopicSelfPlaySheet` shows it as an `.alert`. The pending lock and phase rules don't change.
- Test: `TopicSelfPlayFlowTests.testCreateRefusalKeepsTheServerMessage`.

### QA-077: club 7001 → 进入频道 showed two backs and the title over the first message (`64fb0e7ab`)
- The second ‹ was `CheinSessionDestination`'s `CheinBackButton`, drawn above every App session page even when that page
  sits under the L08 stack's system bar. `L08DtPushedPage` now sets `cheinSystemBack` for session-backed pages
  (club-chat and session paths), so only the system back shows. This doesn't depend on `cheinPushedPage` on
  `qa/parity-1219`, which `L08DtPushedPage` doesn't set.
- The 城瘾跑团 name band (`messaging.history.hero`, top safe-area inset) had no background, so scrolled messages
  showed through it. It now has the page background.

### Checks
- Contract checks, full `Tests/ContractChecks` before and after with `git stash`: the same 312 failures, all
  pre-existing, none new.
- `check_native_rules.py CheinUI/Sources App`: counts are identical before and after. The overall FAIL is the base
  branch's geometry_reader / tap_gesture_not_button / hardcoded_color.
- `check_no_nested_navigation_stack.py` is ok, and `check_test_shards.py` reports 0 errors.
- `App/AppSession.swift` is still 7977 lines.

§4 checklist (station sheet, topic refusal, club channel):

| # | Result |
|---|---|
| 1 ★ system back | Y: club channel has only the system back |
| 2 ★ Close | Y: station page Close at `.cancellationAction` |
| 3 ★ one sheet at a time | Y: kit stations open one sheet, not the stop sheet |
| 5 alert for a critical message | Y: self-play refusal `.alert` (topic page and self-play sheet) |
| 8 ★ / 10 ★ glass, colours | Y: tokens only (`CYDS.Tone.bg`, `L19Banner` tones) |
| 12 ★ fonts | Y: no fixed sizes added |
| 17 ★ tappables are Buttons | Y |
| 23 back returns to entry | Y |
| 26 zh + en | Y |

Mini-program issues found: none in the MP. TEST data notes:
- Station descriptions are seed labels (`E2E 站点：…`); the MP shows `hookText` first, as the app now does.
- Topic 992001 says 上海, but its stations are in Guangzhou.
- 13900000005 is the existing merchant account 商家二号 (QA-076).

CI at `d28320930`, after a follow-up commit adding the `import CheinDesign` that the first hosted run showed was missing:
- compile [50537866777](https://github.com/XXsocietyee/chein-app/actions/runs/50537866777): success.
- hosted tests, suites=cheinui,core,appunit [50537870401](https://github.com/XXsocietyee/chein-app/actions/runs/50537870401):
  - cheinui: success.
  - core: 9 failures (`ProjectEditChapterAuthoring`, `ProjectStoryVariableInsertion`, `TopicPricing*`). `qa/p0-1219`
    run 50532975803 fails exactly the same 9. The new `TopicSelfPlayFlowTests` test passes.
  - appunit: 45 failures. 36 also fail on `native/launch-1217` (run 50511412223) or on this branch before this round
    (run 50497543733).
  - The other 9 are release / production-host composition gates. They expect an unconfigured or closed deployment but
    get the China production `ReviewedAppDeployment`; examples are `NormalHomeRuntimeRecovery`, `ReleasePlayerServiceAudit`
    and `MerchantOpsWp03Gate`. This round touches no deployment, switch or composition code; the earlier play run predates
    the `native/launch-1217` merge `52c8620cd`.
  - `TicketWalletPlayEntryTests` (the new station test) passes.

## Round 7 (dispatch ctx_dcca15e8e6d5): QA-083, QA-084, QA-085 on QA build 4d16d35b4

### QA-083 (P0): tapping a live-run station froze the app (`1bffafcf5`)
- `PlatformExternalMaps.apps` was a computed property that called `opener.installedApps()`, which runs
  `UIApplication.canOpenURL` for `iosamap://` and `baidumap://`, on every read. The map review `.confirmationDialog` reads
  it in its title and labels, so every redraw of the station page (`PlayExperienceNodeView`, which redraws on
  sensor/location updates) probed twice: about 1,000 calls a second, blocking the main thread.
- The list is now cached in the model (`@ObservationIgnored installed`). It is probed on first read after `select` or
  `invalidate`, so once per presentation. It is refreshed when the scene becomes active: `PlatformExternalMapButton`
  already calls `select` then, and `CityOrientationNavigateRow` now does too. No view body calls `canOpenURL`. The fix
  covers every dialog site: `PlatformConsumerViews`, `CityOrientationRunView`, `RoamLiveAddressSearch` and
  `RoamMapHomePlaceCard`.
- Test: `PlatformConsumerTests.testInstalledMapAppsAreProbedOncePerPresentation` reads `apps` 1,000 times and gets
  1 probe; `select` and `invalidate` each add 1; a gated model makes 0.

### QA-084 (P2): self-play order from 主页 我的订单 showed 订单暂不可查看 · 网络异常 with no request (`b208d3d5e`)
- `CheinLane.screen` passed L13 only the `id` of `ticket-detail`, and every other L13 page got `[:]`. The 主页 card's
  `order-detail?id=<registration>` therefore lost its id, and `L13OrderDetailView` fell back to the sample `orderID`
  "o1". `Int("o1")` is nil, so `order(id:)` failed before any request.
- `L13RootParams` now passes `id` for `ticket-detail`, `order-detail` and `refund`.
- Test: `CheinAppTests.homeOrderCardReachesTheOrderDetail`.

### QA-085 (P3): blank covers on 主页 我的订单 cards (test data, no app change)
- Registration 992240 (topic 992001) has `img_url` / `img_arr` =
  `https://www.chengyinhub.com/prod-api/profile/covers/topic-templates/shanghai-solo/old-movie.jpg`, which returns 404 on
  production. The same path returns 200 on the TEST host. Activity registrations 992239 / 992238 / 992236 have no image
  at all.
- The app (`ProfileOrder.coverURL`: topic `imgArr[0]`, then `imgUrl`) and the MP (`cmsActivity || cmsTopic`) read the
  same fields, so the MP would show the same blank tiles. Fixing it needs reseeded TEST image URLs.

Checks: the contract modules that read the touched files fail the same tests before and after (none new), and
`check_test_shards.py` reports 0 errors.

## Round 8 (dispatch ctx_8f71f61fd2cc): QA-063, QA-067

### QA-063: a server run in 漫游记录 opened 找不到这次漫游 (`0366bad72`)
- `L04Entry.resolve("roam-record", hosted: true)` returned `.missingRecord`, and `L04Router` drew the not-found state
  for it unconditionally. Every row tap (`session.open("roam-record", params: ["ts": run.id])`) therefore failed,
  whatever the id was.
- The row id comes from `CheinDataL04PassportLive.l04History`. A server-only run (GET `api/roam/passport/history`) has
  `server:<sessionId>`, and a local walk has its `ts`. When hosted, `L04Router` now opens the session page
  `roam-record/<row id>`. `NativeSessionDestination` resolves that page from the same id: `server:<sessionId>` opens
  `RoamPassportRecordView`, which is the MP `subpackageRoam/session?sessionId=` detail and reads
  `api/roam/passport/record/<sessionId>`, with the local supplement. A numeric ts opens the local
  `RoamHistoryDetailView`. The not-found state remains only when the id is missing.
- Test: `L04PassportTests.l04Host` covers `L04Entry.recordPath`.

### QA-067: club 频道管理 opened nothing (`1b57f04d1`)
- The manager bar's 频道管理 pushed the frame root `channel`, which has no content in that slot.
- It now presents `L08ChannelAdminSheet`, a system sheet (`List`, medium/large detents, Close as
  `.cancellationAction`). Its rows follow the MP club 俱乐部设置 governance, with the same gates as the settings sheet:
  进入频道, 成员管理 (`club-members` in manage mode: per-member roles, temporary ban and remove), 角色与权限
  (`club-roles`), 禁言与移出 (`club-governance`), and 退出俱乐部 for anyone who is not the owner, using the existing
  leave confirmation. A row runs its action after the sheet has dismissed.

### §4 checklist
- System components only (sheet, `List`, `Button(role:)`, `Label`); no hand-drawn close or back buttons; Close is
  leading `.cancellationAction`, using `Button(role: .close)` on iOS 26.
- No fixed font sizes, no GeometryReader, no hidden navigation bars on new pages; CheinDesign tokens; zh + en copy.
- `check_native_rules.py`: the ratchet regressions are identical before and after; only the adoption count
  `toolbar_placements` rose, by 1. `check_no_nested_navigation_stack.py` passes; `check_test_shards.py` reports
  0 errors.
- The 39 contract modules that read the touched files fail the same set of tests before and after (none new).

Mini-program issues found: none.

### QA-083 follow-up (P0): station 1 still hung on 08e5fe4f6, with about 540 canOpenURL calls a second (`2be33c419`)
- `1bffafcf5` cached the probe per value, but `select` and `invalidate` cleared the cache and wrote the observed
  `generation` / `selected` / `state` on every call, even when nothing changed. The hosts call them from `onAppear`,
  `onChange` and `scenePhase`, and the dialog title and options read `apps` while rendering. So any appear/change churn
  re-rendered the host and probed again. `PlatformExternalMapHost` and `CityOrientationNavigateRow` also set their model
  to nil on disappear and built a new one on the next appear.
- `apps` is now a stored value filled only by `refreshApps()`, which the action that presents the review dialog calls
  (station button, CityOrientation 导航过去, map-home card, live address search). Rendering never probes.
  `select` / `invalidate` write only the values that change, and `generation` is `@ObservationIgnored`. Both hosts
  keep their model for the view's lifetime and only invalidate on disappear.
- Test: `PlatformConsumerTests.testInstalledMapAppsAreProbedOncePerPresentation`. 1,000 renders plus `select(same)`
  give 0 probes and 0 observation notifications, `refreshApps` gives 1 probe, a repeated `invalidate` notifies
  nothing, and a gated model never probes.
