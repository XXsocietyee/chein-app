# G10-polish — screenshot round 2 visual defects

- **Lane:** G10-polish · branch `parity/g10-polish` (from `origin/parity/g1-integration` @ `8ffa2586e`). Never merged.
- **Brief:** `docs/parity-g10/briefs/polish.md` on `origin/parity/g1-briefs`.
- **Evidence:** contact sheets `docs/parity-g10/shots-r2/` on `origin/parity/g1-briefs` (shots 06-09, 17, 18).
- **MP truth:** `XXsocietyee/chengyin` `origin/feature/wave2-integrated-1130`: `chengyinhub-xcx/pages/play/index.wxss:442, 2273-2274`, `index.wxml:2067`, `subpackageJourney/pages/report/index.wxml:61-67`.
- **No Swift toolchain here.** Nothing was compiled or run on a simulator. The dispatched CI and the next parity-shots run are the compile and render check.

## 1. Story reader: dock over the footer (shots 06-09)

**Finding.** The dock already reserved its height: `PlayWave2DockHost` mounts it with `safeAreaInset(edge: .bottom)`, so at the end of the scroll the last control stops above the dock, and the inset follows the dock's real height at every Dynamic Type size. The shots are taken at the top of a chapter that is a little taller than the screen, so the footer is mid-scroll there. The defect seen is that the reserved band was transparent: text scrolled through it and showed around the floating capsule, which cut the caption and the 「回到路线」 button.

| MP | App before | App now |
|---|---|---|
| `.play-dock`: fixed pill, 20rpx above the home indicator, opaque elevated fill (`index.wxss:2273`) | Same pill in a bottom safe-area inset, material fill | Unchanged |
| `.chfull__pad`: 440rpx + safe area of empty space after the last paragraph (`index.wxss:442`), so the end of the story is always clear of the dock | Inset = dock height; the band was see-through | The band is the story ground colour, opaque, down through the home-indicator area, with a 16 pt fade above it. Nothing is visible under or beside the dock at any scroll position |
| Three titled buttons, `white-space:nowrap` | Three titled buttons in one row; at accessibility sizes the row was wider than the screen | `ViewThatFits`: when the titled row does not fit, the same row shows the symbols only (44 pt targets; titles stay as VoiceOver labels) |

Changes:

| Change | File |
|---|---|
| `PlayWave2DockHost.ground`: the page colour under the dock. `dockGround` draws it behind the dock (`ignoresSafeArea(edges: .bottom)`) plus the fade; hit testing off, hidden from VoiceOver. 4 pt added above the capsule. | `App/PlayInPlayTools.swift` |
| `dockRow(titled:)` + `ViewThatFits(in: .horizontal)` for accessibility type sizes. | `App/PlayInPlayTools.swift` |
| `storyGround`: one value for the page background and the dock band (look ground → native r2 system ground → r1 chapter atmosphere → page colour). `chapterStoryBackground` now reads it; the unused `ChapterAtmosphereFill` was removed. | `App/ChapterStoryView.swift` |

The MP's 220 pt empty tail was not copied: the native inset already ends the content above the dock, and a tall blank tail would be dead space on iPhone.

Limit: with no route look, the story-scene particles do not draw inside the dock band (the band is flat ground). The dock keeps its material, stroke and shadow.

## 2. Finish report: 「结算」 contrast (shot 18, dark)

Cause: `CYPillButton(style: .secondary)` is the system `.bordered` button. Its label takes the tint (brand blue) on a low-opacity fill of the same blue, which on the near-black report ground is dark blue on dark blue.

MP footer (`report/index.wxml:61-63`): 结算 `variant="secondary"`, 分享 `variant="primary"`.

| State | Now |
|---|---|
| 结算 alone (no share link, as in shot 18) | Primary (`.borderedProminent`), the same style as the settle page footer in shot 17 |
| 结算 beside 分享 | Secondary with `.tint(.primary)`: primary ink on a neutral fill (the MP secondary colours). 分享 stays the one primary |
| 刷新结果 (run in progress; same style, same defect) | Secondary with `.tint(.primary)` |

`JourneyReportView.settleStyle(hasShare:)` holds the rule. File: `App/JourneyReportViews.swift`. Contrast was not measured here (no render); system prominent and primary-ink-on-neutral are the standard AA-safe pairs. Check in the next dark shot 18.

## 3. "FIXTURE" in Release code paths

Searched `App/`, `Core/`, `LiveActivityWidget/`, `Resources/` (all files, including string catalogs) for `FIXTURE`.

| Where | Gate | Release |
|---|---|---|
| `App/DesignFixtures/*` (`In-place kit · FIXTURE`, `老洋房的门牌 · FIXTURE`) | File `#if DEBUG`, directory in Release `EXCLUDED_SOURCE_FILE_NAMES` | Not built |
| `App/MessagingFixtureSupport.swift` `FIXTURE-TASK` | Whole file `#if DEBUG` | Not built |
| `App/ProfileFixtureSupport.swift` `FIXTURE-901`, `FIXTURE-ID` | Whole file `#if DEBUG` | Not built |
| `App/MerchantOnboardingFixtureSupport.swift` diagnostic line | Whole file `#if DEBUG` | Not built |
| `Core/ClubBadgeManagementModels.swift` `CLUB7_FIXTURE` | `#if DEBUG` block (277-315) | Not built |
| `Core/ObjectBadgeWallOrdering.swift` `FIXTURE-LOCKED / -LIT / -CITY / -ACH` | `#if DEBUG` block (164-184) | Not built |
| `App/LoginView.swift`, `App/SocialActionViews.swift` `print("…_FIXTURE …")` | `#if DEBUG` blocks; console only | Not built |
| `App/DesignSystem/CYCityPalette.swift` | Comment only | — |
| **`App/FinalReleaseSignoffAndZeroGapCertificateView.swift`** `RC-FIXTURE-PREVIEW` (certificate id, drawn in the view's header) and `PREVIEW_FIXTURE_NOT_FORMAL` (pillar status, drawn in the row) | **None** | **Was compiled into Release** |

Fix for the last row: `previewReadyFixture` and `previewFixturePillars` are now `#if DEBUG` (only tests use them), and the status a production view can draw is `PREVIEW_NOT_FORMAL`. The view is not mounted anywhere in the app, so no player saw either string; they are now also absent from the Release binary. No string catalog contains `FIXTURE`.

Shot 18 still shows 「老洋房的门牌 · FIXTURE」: that is the DEBUG design fixture `r4-report-unscored`, not product code (already noted in `docs/parity-g10/fixtures.md`).

## 4. Tests

`Tests/AppUnitTests/G10PolishTests.swift` (3 tests): the 结算 style rule; the preview pillar status has no fixture wording; the dock fade height token.

## 5. Checks run here

| Check | Result |
|---|---|
| `python3 tools/generate_project.py` | Regenerated; `G10PolishTests.swift` registered (890 app-unit sources). |
| `python3 -B tools/check_scaffold.py` | PASS |
| `python3 -B tools/check_design_lint.py`, `check_a11y.py`, `check_design_consistency.py`, `check_typography_lint.py` | PASS (all four) |
| `python3 -B tools/check_design_fixture_release_exclusion.py` | **Failed on the untouched base** (`8ffa2586e`): the audit symbol list was stale after the two G10 lanes were merged. Re-ran with `--write` (`App/DesignFixtures/DesignFixtureReleaseExclusionAudit.swift` updated); now PASS: Release excludes 79 design-fixture sources, no audited fixture symbol in the Release projection. Source check only. |
| `python3 -B tools/current_ci.py refresh --base 24bc3b29… --required-since 2c2b9d74…`, then `check` | `CURRENT_LEDGER_WRITTEN`, then `PASS_CURRENT_SOURCE_LEDGER` (the base commits were fetched by sha; the clone is shallow). |
| `python3 -B -m unittest tools.tests.test_current_ci tools.tests.test_current_native tools.tests.test_export_current_ui_audit` | 101 tests OK |
| `Tests/ContractChecks` files that read the four edited sources (66 tests) | 65 pass. `test_chapter_audio_current_selection…test_source_content_and_original_disabled_host_are_preserved` fails; it fails the same way on the base (the string it expects left `ChapterStoryView.swift` in G10-looks). Not in CI. Not touched. |
| `python3 -B tools/check_player_journey_screens.py` | Fails with the same assertion on the base (`!snapshot.isLocked(node) else { return result }`). Not in CI. Not touched. |
| Swift build, `G10PolishTests`, screenshots | **Not run** (no macOS / Xcode here). |

## 6. For the lead / owner

| Item | Note |
|---|---|
| Dock band look | The band under the dock is new visible chrome (flat ground + fade). If the owner prefers the fully floating dock, set `ground: nil` at the one call site; the height reservation stays. |
| Two stale source checks | `check_player_journey_screens.py` and one `ContractChecks` test fail on `parity/g1-integration` itself. They need their expected strings updated by the lane that owns them. |
| No Release-wide `FIXTURE` gate | The search in section 3 was manual. A CI step could grep the Release projection for the literal; not added here (CI wiring is outside this brief). |

STATUS: DONE, NOT COMPILED - all 3 items are fixed in code. (1) The story dock's reserved band is now opaque story ground with a fade, so no text shows under or beside the dock at any scroll position, and the dock drops to symbols when its titles do not fit at accessibility sizes. (2) 「结算」 on the finish report is the primary button when alone, and primary ink on a neutral fill beside 分享; 刷新结果 got the same ink fix. (3) The only non-DEBUG `FIXTURE` literals (a certificate id and a status label in an unmounted sign-off view) are now DEBUG-only or reworded; every other hit is DEBUG-gated. Ledger refreshed and `check` passes; scaffold, design, a11y, typography and fixture-exclusion gates pass. Unverified: Swift compile, the 3 new unit tests and the re-shot screens 06-09 and 18 need CI and a parity-shots run.
