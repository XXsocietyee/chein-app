# G11-play: play chrome on the design system

- **Lane:** G11-play · branch `parity/g11-play` (from `origin/parity/g11-ds` at `74c868fba`, which has `feat(ds): G11 设计系统 API v1`). Never merged.
- **Brief:** `docs/parity-g11/briefs/play.md` on `origin/parity/g1-briefs`. Spec `docs/design-ref/DESIGN-SYSTEM.md`, guide `docs/design-system.md`.
- **Scope:** play map + HUD, station half-sheet, dock + clue drawer, tools sheet, hint sheet, in-play pop-ups, story reader + chapter transitions, characters and dialogue.
- **Rule kept:** content, copy, order, flows and accessibility identifiers are the MP-parity ones. This lane changed the system (buttons, surfaces, pop-ups, look scope) and no string.
- **No Swift toolchain here.** Nothing was compiled or run on a simulator. Every declaration used was read. See Checks.

## 1. What changed

| # | Change | Where |
|---|---|---|
| 1 | Every system-styled button (`.borderedProminent` / `.bordered` / `.borderless`, `.controlSize`, `.buttonBorderShape`) in the play files is a design-system button: `.buttonStyle(.cy(kind, size))`, sizes L 52 / M 44 / S 32 only, kinds primary / secondary / destructive / text. L for the page primary, M in sheets, cards and state actions, S in rows and chips. | 32 files, table in §2 |
| 2 | The one page-level `ButtonStyle` of the scope (`PlayHUDCircleButtonStyle`) is deleted. | `App/PlayHUD.swift` |
| 3 | Round glass icon buttons over the map: the HUD's 队伍 and 背包, the legacy run header's route map and end, and the native run's enable-location / channel / route map / end controls. Their separate material circle (`CityMapControlMaterial`) is deleted. | `PlayHUD.swift`, `PlayExperienceView.swift`, `CityOrientationRunView.swift` |
| 4 | **Theme play scope.** The play page (native city-orientation run and the legacy map stage), the title card and the story reader enter theme play with `.cyThemePlay(look)` (was `.cyThemeLook`, or nothing at all on the native run). Inside it every DS button, card, glass icon button and pop-up takes the route look. A route without a look stays plain player black. | `PlayExperienceView.swift`, `ChapterStoryView.swift` |
| 5 | **In-play pop-ups take the look's pop-up surface** (STARDUST transparent jelly glass, PAPER paper, SURVIVAL plate, CYBER cut panel): the persistent station panel over the map, the station half-sheet, the hint sheet, the tools sheet, 紧急求助, 切换章节 and the clue drawer. The three sheets presented from outside the look scope are handed the look explicitly. | `CityOrientationRunView.swift`, `CityOrientationPunchSheet.swift`, `CityOrientationHintSheet.swift`, `PlayInPlayTools.swift`, `PlayExperienceView.swift` |
| 6 | **Confirms are sheets with pinned buttons** (were system action sheets): end run, 放弃未保存的作答 in the reader, 切换玩法 in the reader. Same title, message and button copy. | `PlayExperienceView.swift`, `ChapterStoryView.swift`, `PlayComponents.swift` (`PlayConfirmSheet`) |
| 7 | The role card (你的身份) is a `CYSheet`: grab bar, title + ✕, the role in the body, its actions pinned at the bottom. | `PlayInPlayTools.swift` |
| 8 | The 下一站 HUD card is the DS card (16 pt; the look's card, radius and cut in theme play) with surface tokens instead of the domain palette. The reader dock (地图 / 线索 / 提示) is a raised pill of the surface with a hairline; its shadow is gone. | `PlayHUD.swift`, `PlayInPlayTools.swift` |
| 9 | Player screens dark only: the forced light scheme on the operating-summary anchor map is removed. | `PlayPreferenceOriginalSummaryContent.swift` |
| 10 | Screenshot fixtures `shots-play-hud`, `shots-dock-clue` and `shots-station` now render inside STARDUST theme play, so the next screenshot round shows the glass controls and the jelly-glass pop-ups. No fixture id was added or removed. | `App/DesignFixtures/ParityShotsFixtures.swift` |

### Added to `App/DesignSystem` (two small additions, no new file)

| Addition | File | Why |
|---|---|---|
| `CYGlassIconButtonStyle` / `.buttonStyle(.cyGlassIcon)` | `CYDSButton.swift` | The 44 pt glass circle for a control whose label another view owns (the team channel button with its unread badge, a `Menu`, an icon-only `Label`). `CYGlassIconButton` only takes a symbol name. Same artwork and tokens as `CYGlassIconLabel`. |
| `.cyLookSheetSurface(material:)` | `CYDSPopups.swift` | The look pop-up surface for a sheet root that keeps its own layout (a `List`, a `NavigationStack`, the persistent map panel). It does nothing outside theme play. A sheet with a title and pinned buttons uses `CYSheet`. |

Both are additive. Another lane that adds the same name will conflict on merge; keep one.

## 2. Screens

Lint count = hits of `tools/check_design_lint.py` G11 rules in the file, before → after.

| Screen | File | Before | After | Lint |
|---|---|---|---|---|
| Play page: run primary, run header, station list, issue view, random-task card | `App/PlayExperienceView.swift` | system bordered buttons in 4 sizes, bordered circles for route map / end, look only on the legacy branch, end run as an action sheet | DS M / L buttons, glass icon buttons, `cyThemePlay` on both branches and the title card, end run as a `CYSheet` with pinned 结束 / 取消 | 15 → 0 |
| Play HUD: 下一站 card, 提示 / 队伍 / 背包 dock | `App/PlayHUD.swift` | two dock variants (system bordered, and a hand-made glass circle style), card on the domain palette with radius `lg` | one dock: secondary L + two glass icon buttons; DS card on surface tokens | 9 → 0 |
| Native run: map controls, paused header | `App/NativeR2/CityOrientation/CityOrientationRunView.swift` | bordered circles on an extra material disc, bordered 结束; panel always on regular material | glass icon buttons, destructive S; the panel takes the look surface in theme play | 4 → 0 |
| Station half-sheet | `App/NativeR2/CityOrientation/CityOrientationPunchSheet.swift` | prominent / bordered large buttons | M primary / secondary pinned at the bottom; look surface | 5 → 0 |
| Hint sheet | `App/NativeR2/CityOrientation/CityOrientationHintSheet.swift` | prominent state action | M primary; look surface | 1 → 0 |
| Hint ladder | `App/PlayHelpLadderPanel.swift` | bordered large 跳过 | destructive M | 2 → 0 |
| Team hint pool | `App/TeamPoolHintSection.swift` | bordered | secondary S | 4 → 0 |
| Tools: 紧急求助, 切换章节, dock, clue drawer, face-down ritual, role card | `App/PlayInPlayTools.swift` | prominent / bordered with `.controlSize(.large)`, white-tinted bordered skip, role card as a plain stack | L in the full-screen ritual, M in the role card (`CYSheet`); look surface on the three sheets; dock on surface tokens | 11 → 0 |
| Shared play pieces: action style, issue view, confirm sheet | `App/PlayComponents.swift` | prominent / bordered capsules | DS L / M; new `PlayConfirmSheet` | 8 → 0 |
| Story reader | `App/ChapterStoryView.swift` | bordered / prominent large, two action sheets | L primary / secondary, M for choices and retry, two `PlayConfirmSheet`s, `cyThemePlay` | 8 → 0 |
| Reader parts: chapter footer, mini player | `App/NativeR2/Story/NR2StoryReaderParts.swift` | prominent large; borderless icon buttons | L primary; plain icon buttons (the look's ink) | 4 → 0 |
| Audio transport | `App/NativeR2/Story/NR2StoryAudioTransport.swift` | borderless icons, bordered speed | plain icons, secondary S | 5 → 0 |
| Route page sections | `App/NativeR2/Story/NR2StoryRouteSections.swift` | prominent large | L primary | 2 → 0 |
| Stage result sheet | `App/NativeR2/Story/NR2StageResultSheet.swift` | prominent large | M primary | 2 → 0 |
| Chapter video cover | `App/ChapterVideoCover.swift` | prominent 跳过, white bordered mute | secondary S, glass icon button | 2 → 0 |
| Cast: name, identity, playbill, voice | `App/CastViews.swift` | prominent large, borderless / bordered voice | L primary, text S / secondary S | 8 → 0 |
| Character card | `App/CharacterCardReadbackView.swift` | bordered | secondary M | 1 → 0 |
| Backpack | `App/PlayThemeBackpackView.swift` | borderless 使用 / 丢弃, prominent retry | secondary S / destructive S, primary M | 2 → 0 |
| Circle keywords | `App/PlayPlayerAndCircleViews.swift` | bordered capsule with brand tint | primary S when chosen, secondary S otherwise (the checkmark stays) | 2 → 0 |
| Route-map camera controls | `App/PlayRouteMapCameraControls.swift` | bordered, borderless group | secondary S, plain | 2 → 0 |
| Empty / blocked play states | `App/MPGap/PlayRoam/PlayEmptyStateCard.swift` | prominent / bordered large | M primary / secondary | 8 → 0 |
| Companion board error | `App/MPGap/PlayRoam/PlayCompanionBoardView.swift` | bordered large | `CYStateActionButton` (M secondary) | 2 → 0 |
| Lead bar retry | `App/MPGap/PlayRoam/PlayLeadBar.swift` | borderless | plain row button | 1 → 0 |
| Badge sign-in state | `App/PlayRewardBadgeViews.swift` | prominent large | `CYStateActionButton` (M primary) | 2 → 0 |
| Task outcome | `App/PlayTaskOutcomeSection.swift` | two borderless full-width rows | secondary M, text M | 2 → 0 |
| Opening completion | `App/PlayOpeningCompletionSection.swift` | prominent | M primary | 2 → 0 |
| Answer review | `App/PlayAnswerReview.swift` | prominent | M primary | 1 → 0 |
| Stopwatch task | `App/PlayDeviceTaskViews.swift` | prominent | M primary | 1 → 0 |
| Fill note / reference image links | `App/PlayGameStageViews.swift` | borderless | text S | 2 → 0 |
| Attendance code | `App/PlayAreaPopupCloseSurfaces.swift` | borderless | text S | 1 → 0 |
| Play preferences retry | `App/PlayPreferenceViews.swift` | bordered | secondary M | 1 → 0 |
| Operating-summary anchor map | `App/PlayPreferenceOriginalSummaryContent.swift` | forced light scheme | follows the dark player | 1 → 0 |
| **Total, 32 files** | | | | **121 → 0** |

Whole tree after this lane: system button style 2041 → 1922, custom button style 4 → 3, light background 19 → 18 (551 → 519 files). `tools/design_lint_baseline.json` is lowered to the current tree for these files.

## 3. Not done / open

| Item | Why |
|---|---|
| Swift compile, unit tests, UI tests, screenshots | No macOS / Xcode here and no CI workflow triggers on this branch. Needs the lead's CI or a parity-shots run. |
| Stop / task page (`nodeDestination`, `PlayNodeDetailView`) not put in the look scope | It hosts the mini-games, which are lane G11-kits ("look-scoped like play"). Scoping it here as well would be harmless, but the page's lists were not adapted to a look in this lane. |
| Review confirm of the station sheet (`playx.review`), start-mode dialog and desk alert, team-pool skip confirm, lead confirm alert, the external-maps chooser | Left as system dialogs. The review confirm consumes its pending review before the dialog dismisses, and three UI tests wait for `playx.confirm`; changing it without a build is not safe. |
| Legacy run confirm (`PlaySystemConfirm`, only with `NativeR2Flags.cityOrientation` off) | Still a system alert; the legacy path is off by default. |
| Lists inside the look-surfaced sheets | Row backgrounds are the system grouped rows in the look's scheme. They sit on the jelly glass; a per-row look card was not added. Needs a screenshot to judge. |
| Finish / settlement cover shown from play | Lane G11-profile (plain player black). It is presented outside the look scope, so it does not inherit a look. |
| `App/PlaySharedPlanLifecycleView.swift` (1 hit), `PlayKit*` (kits), `PlayDirector*` (operator), `PlayerGapViews` / `PlayerJourneyViews`, roam POI views in `MPGap/PlayRoam` | Not play chrome; other lanes. |
| Ad-hoc surfaces the lint does not see (some `.regularMaterial` capsules, e.g. the legacy run clock; `CYColor` text colours inside sheets) | Kept. In a light look the `CYColor` text follows the look's scheme, not its ink. |
| A swipe down on the 切换玩法 confirm sheet | Closes without confirming; the pending kind is reset on the next request, not at once as the dialog's cancel did. No visible effect. |

## 4. Checks

| Check | Result |
|---|---|
| `python3 tools/check_design_lint.py` | PASS. Part 1: 0. G11: 121 hits removed in the 32 files of §2, baseline lowered with `--update`. Typography ratchet PASS. |
| `python3 tools/check_design_consistency.py` | PASS after two fixes: the two state actions now use `CYStateActionButton`, and the stale `App/PlayHUD.swift: button style` allowance was removed from `tools/design_consistency_baseline.json`. |
| `python3 tools/check_scaffold.py` | PASS (structural checks, bilingual keys, project equivalence). No source file added, so the project file is unchanged. |
| `python3 -m unittest discover -s Tests/ContractChecks` (6,280 source contracts), base `74c868fba` against this branch | Base: 42 failures, 31 errors. Branch: the same 42 and 31, none new. Six went red on the first run and were handled: five pinned the old system styles in two files of this lane (`test_play_route_map_camera.py`, `test_play_task_outcome_journey.py`) and now pin the DS styles; one is the sha256 manifest line for `App/CharacterCardReadbackView.swift` in `docs/issue5-hunks/C02-ios-pbx.rnhunk.md`, updated to the new hash. |
| `tools/check_player_journey_screens.py` | It already fails on the base at an earlier assertion (`Core/ChapterStoryContracts.swift`). Its `confirmationDialog(` pin for the reader now reads `PlayConfirmSheet(`, so this lane adds no second failure. |
| The 7 other `tools/check_*.py` / `tools/tests/*.py` that name a changed file | Same exit code on the base and on this branch. |
| `python3 tools/check_design_fixture_release_exclusion.py` | **FAIL** on this branch ("audit symbols differ from App/DesignFixtures declarations"). This lane added no fixture type (one `static let` inside the existing `ParityShotsData`). The base `74c868fba` fails with the same message, so the failure predates this lane. |
| `python3 -B tools/current_ci.py refresh --base 24bc3b29… --required-since 2c2b9d74…`, then `check` | `CURRENT_LEDGER_WRITTEN`, then `PASS_CURRENT_SOURCE_LEDGER` (13,771 sources, 29,901 native methods, 7,755 portable). No test method added or removed. |
| `python3 -B -m unittest tools.tests.test_current_ci tools.tests.test_current_native tools.tests.test_export_current_ui_audit` | 101 tests OK. |
| Swift build, unit tests, UI tests, screenshots | **Not run.** |

## 5. Things a first build should look at

| Risk | Where |
|---|---|
| UI tests that tapped the end-run or the reader's discard button through the system action sheet. The buttons now live in a sheet with identifiers `playx.run.end.confirm` / `.cancel`, `chapterStory.discard.confirm` / `.cancel`, `chapterStory.switch.confirm` / `.cancel`. No UI test in the tree taps the old dialog buttons by identifier; one asserts `playx.run.end` (the map control) is absent, which still holds. | `Tests/AppUITests` |
| The whole native city run is now inside the look scope: ink as the foreground, the look's accent as the tint and the look's scheme reach the panel's `List`. A light look (PAPER · 黄, any 白 palette) makes the panel light. | `PlayExperienceView.swift` `navigationLayer` |
| `team()` in the HUD dock and `channel()` on the map are drawn by `.cyGlassIcon` around a label that has its own 44 pt frame and an unread badge offset outside the circle. | `PlayHUD.swift`, `CityOrientationRunView.swift`, `InGameChannelEntryViews.swift` |
| `CYSheet` hug height opens at the medium detent for one frame (known from ds-core); the end-run, discard and role-card sheets use it. | `CYDSPopups.swift` |

STATUS: DONE, NOT COMPILED - every play-chrome file of the scope is at zero in `tools/check_design_lint.py` (121 hits removed in 32 files; the lane's one custom button style and one forced light scheme are gone), the play page, title card and story reader are inside `cyThemePlay`, the station panel, station half-sheet, hint, tools, 紧急求助, 切换章节 and clue-drawer sheets take the look's pop-up surface (STARDUST jelly glass), and end run, the reader's two discards and the role card are sheets with pinned buttons. Copy, order, flows and identifiers of the MP-parity work are unchanged. The design lint, design consistency and scaffold gates pass (the fixture release-exclusion check fails on the base as well, see §4) and the source contracts show no new failure against the base; the CI ledger is refreshed and checks. Unverified: Swift compile, unit and UI tests, and how the look surfaces actually render (no macOS here, no CI on this branch). Open for the owner or the lead: the stop / task page is not look-scoped (left to G11-kits), and five system dialogs in play remain (§3).

