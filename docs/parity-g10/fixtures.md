# Lane G10-fixtures — parity screenshot fixtures, round 2

Branch `parity/g10-fixtures` (from `origin/parity/g1-integration` @ `0b430fae9`). Brief: `docs/parity-g10/briefs/fixtures.md`
on `parity/g1-briefs`. Evidence: run r1 contact sheets `docs/parity-g10/shots-r1/` on the same branch.
Every change is in DEBUG-only fixture code (`App/DesignFixtures/*`, `App/PlayExperienceFixtureSupport.swift`), the
DEBUG-gated UI test and docs. No product view, contract or Release source changed.

## 1. What r1 got wrong and why

| Shot | r1 showed | Cause (fixture, not product) | Fix |
|---|---|---|---|
| 11–16 games | 「暂时无法确认，请刷新查看。」 + 「当前任务已不可用」 | `ParityShotsGameHost` built `PlayAdvancedCoordinator` without `recovery:`. For any transport other than `PlayRecoveryRecordingTransport` the coordinator then uses `PlayUnavailableAdvancedRecovery` (`Core/PlayAdvancedRuntime.swift:343-345`), so `start()` → `startDurably()` → `recovery.read()` throws `persistenceUnavailable` (`Core/PlayAdvancedRecovery.swift:192-199`). `state` stayed nil, so `PlayKitScreen` drew `playx.error` + `playkit.unavailable` (`App/PlayKitScreen.swift:201-203`). The payloads were never read. | Pass `PlayMemoryAdvancedRecovery()`, the same synthetic journal `PlayCompareTests` / `ChapterInlineKitSelectionTests` use. The durable start then prepares → `/advanced/start` → transitions → clears → `accept`, and the kit renders. |
| 13 hangman | (same) and, once fixed, a qa letter pool | r1 mounted `PlayKitScreen(kind: .qa)` with `letterPool`. The real UG-01 hangman is a separate kit: `playKit.hangman` → `PlayKitHangmanView` (`App/PlayAdvancedView.swift:219-229`; MP `pages/playkit/components/playkit-hangman`). | New `ParityShotsHangmanHost`: `PlayKitHangmanView` on `playKit.hangman`, qadark stage, mounted the way `PlayAdvancedView` does. Write closure is a no-op. |
| 14 compass, 15 photo | — | Field names did not match the decoders: compass read only `bearing` (also needs `tolerance`, `holdSeconds`, `done`); photo check reads `shotNote`, `tries`, `maxTries`, `passed`, not `requirement` / `minConfidence` / `finished`. Photo check without a device seam shows only 「相机暂不可用」. | Payloads use the decoder fields (`App/PlayKitSensorChallengeView.swift:244`, `App/PlayKitPersonalForms.swift:179-198`). Photo check gets a `PlayDeviceCaptureCoordinator` over `PlaySyntheticDeviceProvider(supported: [.photo])` with no upload; the camera is never opened (no tap). |
| 03 play map + HUD | Team gathering curtain 「队伍集合中」 | `d2-play` answers `/club/lead/team-progress` with `PlayExperienceSyntheticFixtures.lead` (`status 1`, gathering). In city orientation `gatherCurtainShown` then covers the run (`App/PlayExperienceView.swift:994-996, 1030`). | New fixture `shots-play-map` = `PlayExperienceFixtureHostView(designLocalized: true, teamGathering: false)`: team progress answers `null`, so `CityOrientationRunView` (map, next-stop banner, run sheet) shows. `d2-play` is unchanged (other UI tests use it). |
| 05 station half-sheet | Same curtain (tap/swipe step missed) | The step tapped `referenceTask.open` / `playHUD.nextStop`, which do not exist under the curtain; the station card is `CityOrientationPunchSheet`, opened from a map marker. | New fixture `shots-station`: `CityOrientationPunchSheet` presented at its medium detent on stop 2 of a synthetic three-stop route (stop 1 done). Shows cover (第 2 站), meta line (灯笼巷 9 号（示例） · 09:00-21:00), description, game title + story lede, 要求 回答问题 / 去完成任务, and the 到达 section. No tap step. |
| 04 HUD | 「Play HUD · FIXTURE」 title, 「转向 ±15° · FIXTURE」 rows | `r4-play-hud` is a design-review fixture with debug controls. | New fixture `shots-play-hud`: same HUD components (`PlayHUDNextStopCard`, run primary, `PlayHUDBar`) with the station list in the panel and no debug text. `r4-play-hud` itself is left to lane G10-looks (its brief item 3) to avoid a conflicting edit. |
| 02 route detail | English sample names (Lantern Square, Beijing …) | `E1Fixture.routeReader` was English-only. | Names, cities and addresses go through `mpJourneyFixtureText(en, zh)`: zh-Hans runs read 老城灯笼夜行（离线示例）, 灯笼广场 / 灯笼路 1 号, 庭院茶馆, 钟鼓台阶, 夜市终点; other languages keep the English text. All synthetic. |
| 11b qa result (new) | — | Brief asks for one result state. | `shots-game-qa-result`: the same question with `finished`, `passed`, `attempts 1`, `answerId b`, server `feedback`. Renders 已揭晓答案 两只, 通过 and the feedback line. |

## 2. Shot list checked against the declarations it uses

`ParityShotsUITests.shots` now has 24 rows. For each fixture, the declarations it touches were read in this tree:

| Shot | Fixture | Declarations checked |
|---|---|---|
| 01-home | `d2-home` | registry `DesignFixtureRegistry.swift`; unchanged |
| 02-route-detail | `e1-route-detail` | `OfficialRoute(id:name:city:previewImage:distanceKm:totalMinutes:)`, `OfficialRouteNode(key:order:name:address:imageURL:stayMinutes:latitude:longitude:)` (labels unchanged), `mpJourneyFixtureText` (`DesignFixtureRegistry.swift:1154`, DEBUG) |
| 03-play-map-hud | `shots-play-map` | `PlayExperienceFixtureHostView.init(designLocalized:teamGathering:)` (new defaulted parameter; all existing call sites keep the old behaviour) |
| 04-play-hud | `shots-play-hud` | `CYMapScaffold(detent:map:controls:floating:panel:)`, `PlayHUDNextStop`, `PlayHUDNextStopCard`, `CYPillButton(_:systemImage:)`, `PlayHUDBar(onHint:onBackpack:team:)` — same calls as `R4PlayHUDFixture` |
| 05-station-half-sheet | `shots-station` | `CityOrientationPunchSheet(model:nodeID:location:onOpenTask:onNext:)` (as `PlayExperienceView.swift:1081`), `CityOrientationLocationObserver()` (never started), `PlayExperienceCoordinator(scope:service:recovery:pausedStorage:currentSession:)` + `load()` (as the story host), `PlayNode` keys `nodeId name sortId done arrived validationMethod latitude longitude address businessTime description gameTitle storyText question xp` (`Core/PlayContracts.swift` CodingKeys) |
| 06–09 story looks | `shots-story-*` | unchanged here (lane G10-looks owns the look fix) |
| 10-dock-clue-drawer | `shots-dock-clue` | unchanged |
| 11, 11b, 12, 14, 15, 16 | `shots-game-*` | `PlayAdvancedCoordinator(activityID:topicID:nodeID:service:recovery:currentSession:)`, `PlayMemoryAdvancedRecovery()`, `PlayAdvancedState.init` required fields (`sessionId nodeId version activityId topicId status`), `ChapterInlineKitSelection.segment` (key = `kind.rawValue`), `PlayKitScreen(model:kind:device:)` (labels as `PlayAdvancedView.swift:216`); per kit: qa `mode options multi answerId feedback finished passed attempts`, sort `items title finished passed attempts`, compass `bearing tolerance holdSeconds done`, photo `shotNote tries maxTries passed`, scratch `coverLabel prizeText threshold revealed finished` |
| 13-game-hangman | `shots-game-hangman` | `PlayKitHangmanView(projection:enabled:submit:segment:nodeID:)`, `PlayKitHangmanProjection(segment:)` (`slots[i kind ch]`, `length`, `solved`, `inputMode pool`, `pool`, `poolRemoved`), `nativeGameStageSurface(.qadark)`, `playkit.kind.hangman` (逐字猜词) |
| 17–23 | `t5-settle`, `r4-report-unscored`, `e4-tickets`, `d2-roam`, `ia-passport`, `d4-badges`, `d4-detail` | registered; unchanged |

## 3. Checks run here (Linux, no Swift toolchain)

| Check | Result |
|---|---|
| `python3 tools/check_design_fixture_release_exclusion.py --write`, then the check | PASS: 4 new symbols audited (`ParityShotsAdvanced`, `ParityShotsHUDHost`, `ParityShotsHangmanHost`, `ParityShotsStationHost`); Release excludes 79 design-fixture sources; none of the audited symbols is in the Release projection |
| `python3 -B tools/current_ci.py refresh --base 24bc3b29… --required-since 2c2b9d74…` (same base as `docs/parity-g3/ci.md`), then `check` | `PASS_CURRENT_SOURCE_LEDGER` (13 750 sources, 29 877 native methods, 7 755 portable). No new or removed test methods. |
| `python3 -B -m unittest tools.tests.test_current_ci tools.tests.test_current_native tools.tests.test_export_current_ui_audit` | 101 tests OK |
| `python3 tools/check_scaffold.py` | PASS (no new files, so the project was not regenerated) |

Not compiled here (no macOS). The first parity-shots run on this branch is the compile check.

## 4. Limits

- 03 reads the classic fixture's run session (`PAUSED`, 12 s), so the run sheet shows the paused header; a running
  clock needs a local start, which the capture never taps.
- 14 compass: the simulator has no heading, so the idle state (目标方位, 开始) is what renders.
- 18 finish report still shows 「老洋房的门牌 · FIXTURE」 (`r4-report-unscored`); not in this brief.

STATUS: DONE - all brief items fixed in DEBUG fixtures only: games 11-16 now start (in-memory recovery journal; field sets match the kit decoders; hangman is the real UG-01 kit; photo check has a synthetic camera seam), qa result shot 11b added, 03 shows the run map + HUD (no gathering team), 05 is a dedicated station half-sheet fixture (story lede, task, arrival section), 04 uses a HUD fixture without FIXTURE text, 02 reads Chinese sample names in zh-Hans. Release exclusion, ledger check, controls tests and scaffold pass locally. Not compiled here (no macOS): the next parity-shots run on this branch is the compile and render check.
