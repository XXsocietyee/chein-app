STATUS: ready to compile 34a0e610f

## Action for the integrator: `ui/batch-r17-launch-1222` (read at `c8560c6af`)

**Bug (row 19, 遇到问题).** Choosing 卡住了 now queues `stage_issue_report` with `issueKind: "STUCK"`. The backend master the contract fixture is copied from (`8026a0c9`, `ApiAnalyticsController.STAGE_ISSUE_KINDS`) accepts only `ALT_MATERIAL`, `NOT_FOUND`, `UNREADABLE`, `LOGIC_ERROR` and refuses the batch with 问题分类不合法. The event-name gate (`awaitingServerEvents`) does not catch it, because the name itself is allowed.
Fix, in `Core/PlayFeedbackLoop.swift` `issueEvent`: `guard let kind = choice.issueKind, kind != "STUCK" else { return nil }` until r17 is on production. The written feedback (`play/feedback/submit`) still goes. Lane C's version and its test are in `PlayFeedbackLoop.awaitingIssueKinds` and `PlayFeedbackLoopTests`.

Checked on that commit and present: run layer, text copy when offline, both offline guards, no-code routes, team hint rows, flawless, keepGoing, deadline stop, safe messages.
Not there yet: 城市日课 card (row 12), 节点漏斗 (row 13), score from 3 reviews up with the count (row 21), 难度 on `topic-detail` (part of L17; no row lists it). Rows 12 and 13 use `CityRetentionClient.opens(_:)`, which b19's `CityRetentionBridge` does not have. Carry it over: the 节点漏斗 menu row needs it to stay hidden in production, where its route is closed.

# r17 port, lane C (L18, L22, L23, L16, L17, L21, L24, L27)

Branch `ui/r17-port-C`, cut from `ef699b748`. Sources: `feat/r17-L16/17/18/21/22/23/24/27` at their current heads; contracts from chengyin `b6a9e3999`.

## How a player reaches the play code

| Name | Path from the app root |
|---|---|
| **P1 run page** (normal) | `App/QuestifyApp.swift` `NativeSessionRoot` → `CheinAppRoot` → `CheinLane.games` page `play-session` (票夹 开始游戏 `L13Orders/TicketViews.swift:1084,1800`, params `topicId`/`activityId`) → `L19Root` → `L19LivePlay`, data `App/CheinDataL19GamesLive.swift` |
| **P2 station page** (normal) | P1 → a story station with a playkit / photo / preference task (`needsStationPage`) → `L19LiveKitSheet` → `L19GamesLive.l19StationPage` → `PlayLiveStationPage` (`App/PlayExperienceView.swift`) → `PlayExperienceNodeView` → `PlayAdvancedView` → `PlayKitScreen` → `NativeGameShell` |
| **P3 finish page** (normal) | P1 → completed / ended → `L19LivePlayGate` → `L19FinishRecordView`, data `App/CheinDataL19FinishLive.swift` |
| **P4 old play page** (door code, link, push) | `chein://mp/pages/play/index` from a link or push → `MPParityDestination` → `MPReviewedPageScreen`; the play target in 广场; L02 `scan-entry` (`App/CheinDataL02DiscoverSocialLive.swift:398`), `NativeSessionLinkIntake`, or `NativeSessionDestination` `PlayerCodeEntry` → `NativeEntryLandingView` `.activityPlay` / `.topicSelfPlay` → `SessionPlayRuntimeView` → `PlayExperienceView` |

Correction to the brief: `PlayKit*` and `NativeGameKits*` are **not** only behind `SessionPlayRuntimeView`. P2 mounts them from the normal run page, so a playkit change there reaches players. `PlayExperienceView` itself (map, HUD, tools menu, punch sheet, team backpack) is P4 only.

## Plan per item

| Item | What the player gets | Mounted screen (path) | Result |
|---|---|---|---|
| L18 shared hint cooldown | 全队冷却 N 秒 counts down in the team hint sheet | sheet was only in P4's team backpack | **moved**: team hint rows added to P2; the sheet itself is ported, so P4 has it too |
| L18 keepGoing answer | an intermediate answer is neutral, no red, no error haptic | P2 (`NativeGameShell`, `PlayKitQuestionForms`) | **ported** |
| L18 flawless clear | 零提示 · 全站满分 on the result | P3 | **moved** (was `JourneySettleView`) |
| L22 feedback loop | 遇到问题: five choices, sent with the run id | P1 (one row on the run page, system dialog; no new page) | **moved** |
| L22 analytics keys | same event names and per-occurrence keys as the mini program | P1 through `L19GamesUsage` | **moved**; only events the app really sends are allow-listed |
| L23 timed stations | a timed station reads the server at its deadline until the end state; countdown on the server clock | P2 (`PlayAdvancedView`) | **ported** |
| L23 safe messages, unknown result, stale location | no English infrastructure text; 确认中 wording; no frozen distance | P1/P2 messages, `poi-challenge` (`CheinDataL20PlayLive`), location observer | **ported / moved** |
| L16 seasonal layer | festival narration strip on the run | P1, P3 | **moved** |
| L16 daily city lesson | question, result, weekly streak, festival days | `CheinLane.passport` page `tools-goals` (护照 → 探索目标), a section, no new page (same decision as the mini program round 2) | **moved** |
| L16 author funnel | per-stop reached / passed / hints / drop | `CheinLane.topics` page `my-projects`, project card menu → existing sheet host | **moved** |
| L16 heads-up safety | walking reminder once; over 25 km/h arrival pauses and asks 你是乘客吗 | P1 | **moved** |
| L16 targeted offline cache | the last read of a route opens read-only offline (3 newest) | P1 | **moved** (Core ported, L19 shows it) |
| L16 progress clock | route progress clocks as small rings | P1 | **moved** |
| L16 report a problem | same row as L22 | P1 | **moved**, no support ticket: see gaps |
| L17 | difficulty (topic-detail), about-distance left (P1), no scan wording where there are no codes (P1), badge wall from the result (P3) | `topic-detail`, P1, P3 | **moved**; 城市路线目录 not ported |
| L17 empty wallet → routes | already there: `ticket-wallet` empty → 去发现 → home | `L13Orders/TicketViews.swift:602` | **nothing to do** |
| L21 offline copy, option thumbnails | text copy when no route copy exists; smaller option pictures | P1, P2 | **moved / ported** |
| L24 social proof | ratings only from 3 reviews up, with the count | `CheinLane.topics` page `topic-detail` | **moved** |
| L24 pass saving line, from-price value line, gift resend | prices to pay, a tagline, a closed gift flow | — | **dropped** (rules 2 and 3) |
| L27 | privacy manifest, purpose string, data catalogue | `Resources/PrivacyInfo.xcprivacy`, `docs/ops-safety/client-data-catalog.json` | **ported**, limited to what is really collected |

## Merging into `ui/batch-r17-1222`

Tried against `71d5f9879` (A and D in): eight files conflict. Every one is "keep both sides" except these:

| File | Resolution |
|---|---|
| `Core/PlayExperienceCoordinator.swift` `load()` | keep both resets: `showsLastGoodRead = false; storyArchive = nil; storyArchiveSource = nil; offlineCached = false`. The offline branch is already merged right: C's stored copy first, then the text copy, then A's last good read (it only runs while the phase is `.failed`). |
| `App/CheinDataL19GamesLive.swift` `read` | `canSubmit: … && !$0.offlineCached && !$0.showsLastGoodRead`, `offline: runtime.map { $0.offlineCached \|\| $0.showsLastGoodRead } ?? false`, plus C's `remainingMeters` and `hasStationCodes`. Keep both `return .pending` guards after a submit. |
| same file, `refusal(_:)` | A's `tooFar` line first, then C's `PlayerSafeMessage.display(rejection.message)`; drop A's raw `rejection.message` line. |
| `CheinUI/…/L19GamesData.swift` | one `offline` property and argument, then C's two; both sides' protocol members and defaults. |
| `CheinUI/…/L19LivePlay.swift` | take A's offline banner (it has the retry) and remove the `if read.offline { … }` block in `L19RunLayer.body` (`L19RunLayer.swift`), otherwise it shows twice; keep `.modifier(L19RunLayerTasks())` and A's `.task` / `.onChange`. Stop sheet: A's `offline` branch, then C's plain read-only banner. Arrival: A's directions line, then `if model.livePlay?.hasStationCodes != false { codeEntry(station) }`. |
| `CheinUI/…/L19LivePlayGate.swift` | A's three helpers, then C's `refusal(_:fallback:codes:)` signature. |
| `CheinUI/…/L19PlayResilience.swift` `.permission` | A's order (settings first at the start stop); draw `useCode` only while `hasStationCodes != false`, and settings as primary when there are no codes; keep C's 查看站点 button for that case. |
| `App/PlayExperienceView.swift` station page | C's `teamHelpGap:` argument and A's `.environment(\.playRuntimeGap, …)` after the call. |
| generated files | re-run `python3 tools/add_r17_port_c_localizations.py` and `python3 tools/generate_project.py`. |

## Corrections to `LAUNCH-DELTA.md` (`76317e7af`)

Three rows say lane C has nothing. It does, on screens players normally reach:

| Row | What lane C has | Where |
|---|---|---|
| 18 (L21) | the kept text copy opens read-only when a route has no offline copy; option pictures decoded at 540 px | P1 `CheinDataL19GamesLive.l19Play` → `read(_ archive:)` in `CheinDataL19RunLayerLive.swift`; P2 `NativeGameAnswerKits`, `PlayKitScreen` |
| 21 (L24) | score shown only from 3 reviews up, with the count | CheinUI `topic-detail`: `CheinDataL17TopicsLive.rating`, `L17Topics/Topics.swift` |
| 24 (L27) | data catalogue entries for the two new local stores, and a test that diagnostics events stay off until the privacy manifest declares them | `client-data-catalog.json`, `test_privacy_manifest_contract.py` |

If b18 has these only on the old play page, the choice for rows 18 and 21 is **both**. Row 24's entries are needed wherever `PlayNodesOfflineCache` and the L19 run layer are carried over.

## Checks

| Check | Result |
|---|---|
| `tools/check_test_shards.py` | pass: 917 classes, 0 errors |
| `tools/check_scaffold.py` | only the known base failure (`team.network`, `team.stale`) |
| `Tests/ContractChecks` | same failures as `ef699b748` (its fixtures need the backend checkout); none new |
| Round 3, run 51122713090 | one compile error in C (`ProjectsFidSheets.swift`, missing import): fixed |
| Round 5, run 51134464431, `core` | ran to the end. One C failure, `R17L23DeadlineSettleTests.testRunningReadInsideGraceIsReadAgainUntilTheEndState`: the code waited 2 s more after the end state; fixed in the code, not the test. The other failure (`WP04OwnerDecisionGuardTests`, `Core/AgePolicy.swift`) is in a file C did not touch |
| Round 5, `appunit (04)` | `CheinRunLayerLiveTests` (lane C) passed. The shard failed on 17 tests in 7 classes C did not touch (design tokens, friend directory, profile favorites and avatar, roam hosts); six of the seven are in `TEST-TRIAGE.md`, `ProfileFavoritesReadTests` is not |
| Round 5, `appunit (02)`, `(03)` | failed on 14 and 22 tests; no lane C test and no code C changed. 02: profile favorites, roam. 03: favorite detail, roam history, branch history fixture host, and `ReleasePlayerServiceAuditTests` (the signup document provider for `activity_host_data_sharing` is on; the provider is already in `ef699b748`) |
| Round 5, `cheinui` | failed on `RoutingTests` (three `official-*` pages owned by L02 and L11, same as at `ef699b748`). Its Swift Testing results are only in the artifact, which this session cannot download |

Tests to run there: `cheinui`, `core`, and AppUnit shards 01, 03 and 04 (`CheinRunLayerLiveTests` is in 04, `CheinUsageLiveTests` in 01).

## Contracts used (chengyin `b6a9e3999`)

- `GET api/festival/calendar`, `GET api/festival/overlay`, `GET api/retention/streak`, `GET/POST api/retention/daily-question…`, `GET api/author/topic/{id}/funnel`, `GET api/play/rpg/status` (clocks). All new fields are optional; a failed read draws nothing.
- `POST api/play/feedback/submit` for 遇到问题, with the run id. A lost answer is checked again under the same request id.
- `merchantId` on a station decides if a route has codes. When the server does not send it, the page stays as it is today.

## Known gaps

1. **Hidden in production until the owner decides**: the festival, retention and author-funnel routes are not in the China production route list (`ChinaReviewedRouteCapability`). 节日旁白, 城市日课 and 节点漏斗 stay hidden in Release. I did not add them.
2. `play_hide`, `verdict_wait`, `client_error` and the problem kind `STUCK` are built but not sent: the production backend contract fixture does not accept them. To switch on: move the names from `PlayFeedbackLoop.awaitingServer` / `awaitingIssueKinds` to the allow list, refresh the fixture, and declare diagnostic data in `PrivacyInfo.xcprivacy` (a contract test enforces that last step). `flow_dead_end` and `route_survey` have no native screen.
3. 遇到问题 does not open a support ticket; the launch line keeps that closed (`L19GameReportLiveRegistration.backendReady = false`).
4. Clocks need an activity: the read route requires `activityId`, so a self-play theme run shows none.
5. `xmasRetired` is decoded but does not hide the launch line's Christmas entries (L01/L02/L03/L07, other lanes' pages; the calendar route is closed in production too).
6. `AUTHOR_CLEAR_REQUIRED` (server gate, off by default) shows the server's sentence only.
7. L27: product interaction was already declared on the launch line. Purpose strings already cover on-site play and stay unchanged. The privacy guide summary of r17 lived on the old privacy page, which is not mounted: dropped.
8. L17 城市路线目录: not ported, as the brief says. L24 prices, value line and gift resend: dropped (no in-app purchase in v1).
