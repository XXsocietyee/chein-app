# G8-shots — screenshot evidence for the MP vs app comparison

Lane G8-shots, branch `parity/g8-shots` (base `origin/parity/g1-integration`).
Purpose: one reproducible set of app screenshots, zh-Hans, light and dark, for the screens the G8 comparison lanes
(play, kits, journey, pages) compare against the mini-program. The screenshots are evidence for those lanes and for
the Apple Design Award bar (`docs/parity-g6/ADA-BAR.md`: dark mode, contrast, safe areas, clipped text, look tokens).
They do not change any product screen.

## What was added

| File | What it is |
|---|---|
| `.github/workflows/parity-shots.yml` | `workflow_dispatch` only. GitHub-hosted `macos-26`. Matrix `appearance: [light, dark]` with `max-parallel: 20`. Builds `Questify` for the iOS Simulator (Debug, `CODE_SIGNING_ALLOWED=NO`), sets the simulator appearance with `xcrun simctl ui … appearance`, runs one UI test, uploads `parity-shots-light` / `parity-shots-dark`, then merges both into one artifact **`parity-shots`** (7-day retention). No secrets, no signing, no production host: every screen is a DEBUG fixture on a synthetic in-memory transport. |
| `Tests/AppUITests/ParityShotsUITests.swift` | `ParityShotsUITests/testCaptureParityShots`. Launches each fixture with `-AppleLanguages (zh-Hans) -AppleLocale zh_Hans --appstore-screenshot-language zh-Hans --design-fixture <id>` (plus `--uitesting-dark` / `--uitesting-light`), waits for the first frame, saves `<appearance>/<NN-id>.png`, attaches the same image to the result bundle (`keepAlways`), and writes `<appearance>/manifest.json` (fixture, step taken, saved, unknown-fixture flag). It **skips** unless `PARITY_SHOTS_DIR` is set, so the daily UI shards are unchanged. It never taps a write, pay or submit control. |
| `App/DesignFixtures/ParityShotsFixtures.swift` | New synthetic fixtures for screens that had none (below). `#if DEBUG`, in `App/DesignFixtures` (Release `EXCLUDED_SOURCE_FILE_NAMES`), symbols added to `DesignFixtureReleaseExclusionAudit` by `tools/check_design_fixture_release_exclusion.py --write`. Registered in `DesignFixtureRegistry` next to `GParityFixtures` (`shots-<screen>`). |
| `tools/current_ci_manifest.json` | Ledger refresh for the one new UI method (`refresh --base 24bc3b29… --required-since 2c2b9d74…`, the same base as the integrator's last refresh). |

## Screen list and fixture per screen

All PNGs are taken in zh-Hans. Each row is captured twice (light, dark). Fixtures marked **new** are in
`ParityShotsFixtures.swift`; every other fixture already existed and is reused unchanged.

| # / file | Screen | Fixture (`--design-fixture`) | Real view mounted | Notes |
|---|---|---|---|---|
| 01-home | Home | `d2-home` | `D2Fixture(.home)` (App Store screenshot `home`) | existing |
| 02-route-detail | Route detail | `e1-route-detail` | `OfficialRouteDetailView` on `E1Fixture.routeReader` | existing |
| 03-play-map-hud | Play map + HUD (run map, next-stop banner, run sheet at the peek detent) | `shots-play-map` **G10** | `PlayExperienceFixtureHostView(designLocalized: true, teamGathering: false)` → `PlayExperienceView` → `CityOrientationRunView` | G10-fixtures: team progress answers no team, so the gathering curtain (r1) no longer covers the map |
| 04-play-hud | Play HUD close-up (下一站 card, 线索 3 / 6, run primary, 提示 / 队伍 / 背包 dock) | `shots-play-hud` **G10** | `PlayHUDNextStopCard` + `PlayHUDBar` over the map scaffold, station list in the panel | G10-fixtures: no FIXTURE title or debug turn rows (r1 used `r4-play-hud`) |
| 05-station-half-sheet | Station card / half-sheet | `shots-station` **G10** | `CityOrientationPunchSheet` (medium detent) on stop 2 of a synthetic 3-stop route, over the map scaffold | cover 第 2 站, meta line, description, game title + story lede, 要求 / 去完成任务, 到达 section; no tap step |
| 06-story-stardust | Story reader, STARDUST look | `shots-story-stardust` **new** | `ChapterStoryView` on a `PlayExperienceCoordinator` with one synthetic chapter (cap open/end, text, divider, node gate); look injected through `\.playThemePresentationReader` | look = `CYThemeLook(style: .stardust)` (default palette) |
| 07-story-paper | Story reader, PAPER look | `shots-story-paper` **new** | same | `.paper` |
| 08-story-survival | Story reader, SURVIVAL look | `shots-story-survival` **new** | same | `.survival` |
| 09-story-cyber | Story reader, CYBER look | `shots-story-cyber` **new** | same | `.cyber` |
| 10-dock-clue-drawer | Dock + clue drawer | `shots-dock-clue` **new** | `PlayHUDNextStopCard` + `PlayHUDBar` (dock) over `CYMapScaffold`, with `PlayHelpLadderPanel` (要点提示 ladder: 2 free, TEXT / IMAGE / LOCATION layers, skip) open in `cySheet`, as `PlayExperienceView` presents it | synthetic `PlayHelpClient`; use/skip/receipt answer `.unknown`, nothing is written |
| 11-game-qa | Mini-game: qa (单选) | `shots-game-qa` **new** | `PlayKitScreen(kind: .qa)` on `PlayAdvancedCoordinator`, `playKit.qa` mode PICK, 4 options | every `/action` is refused by the fixture transport |
| 11b-game-qa-result | Mini-game: qa result | `shots-game-qa-result` **G10** | same, `finished` + `passed`, `answerId` b, server feedback | result state |
| 12-game-sort | Mini-game: sort | `shots-game-sort` **new** | `PlayKitScreen(kind: .sort)`, 4 items | |
| 13-game-hangman | Mini-game: hangman (UG-01 逐字猜词, 字池) | `shots-game-hangman` **new** | `PlayKitHangmanView` on `playKit.hangman` (4 slots, 1 prefilled, `inputMode` pool, 8 candidates), qadark stage, as `PlayAdvancedView` mounts it | G10-fixtures: r1 used a qa letter pool; this is the real hangman kit |
| 14-game-compass | Mini-game: compass | `shots-game-compass` **new** | `PlayKitScreen(kind: .compass)`, `bearing` 250, `tolerance` 15, `holdSeconds` 3 | the simulator has no heading sensor: the idle/how-to state is what renders |
| 15-game-photo-check | Mini-game: photo check | `shots-game-photo` **new** | `PlayKitScreen(kind: .photoCheck)`, `shotNote` + 0 / 3 tries, synthetic camera seam (`PlaySyntheticDeviceProvider`, photo) | camera is not opened |
| 16-game-scratch | Mini-game: scratch card | `shots-game-scratch` **new** | `PlayKitScreen(kind: .scratchCard)`, unrevealed | same shape as `hfeat-playkit-scratchcard` |
| 17-finish-settle | Finish / settle (战报 + 结算) | `t5-settle` | `JourneyReport` settle page | existing |
| 18-finish-report | Finish report, unscored run | `r4-report-unscored` | `JourneyReportView` | existing; forces dark |
| 19-ticket-wallet | Ticket wallet | `e4-tickets` | `TicketWalletFixtureHostView` | existing |
| 20-roam-home | Roam home | `d2-roam` | `RoamMapHomeFixture` (App Store screenshot `roam`) | existing |
| 21-passport | Passport | `ia-passport` | `IAPassportFixture` (3 badges) | existing |
| 22-badges | Badges | `d4-badges` | `D4MeFixture(.badges)` | existing |
| 23-club-detail | Club detail | `d4-detail` | `D4ClubFixture(.detail(owner: false))` | existing |

Light vs dark: the workflow sets the simulator appearance and passes `--uitesting-dark` / `--uitesting-light`.
Fixtures that apply the approved player theme rule (player domain is dark) or force `.preferredColorScheme(.dark)`
render the same in both passes; that is the shipped behaviour, not a capture fault. Route looks set their own scheme
inside the story reader, as on the real play page.

## How to run

1. GitHub → Actions → **Parity screenshots (MP vs app)** → *Run workflow*, branch `parity/g8-shots`
   (or any branch that contains these files).
   Optional input `only`: comma list of shot ids, e.g. `06-story-stardust,10-dock-clue-drawer`; empty renders all 24.
   API equivalent: `gh api -X POST repos/XXsocietyee/chein-app/actions/workflows/parity-shots.yml/dispatches -f ref=parity/g8-shots`.
2. Wait for both matrix jobs (`shots (light)`, `shots (dark)`) and `merge`. Each job's summary prints its `manifest.json`.
3. Download the artifact **`parity-shots`**: `light/NN-id.png`, `dark/NN-id.png`, `*/manifest.json`.
   If the test runner could not write files, the job exports the result-bundle attachments to `*/attachments/`
   instead (`xcrun xcresulttool export attachments`).
4. A screen whose `manifest.json` row says `unknownFixture: yes` or `saved: no…` is a capture failure to fix,
   not evidence. A test failure does not stop the upload.

Locally (macOS with Xcode): build for testing as in the workflow, then
`TEST_RUNNER_PARITY_SHOTS_DIR=/tmp/shots TEST_RUNNER_PARITY_SHOTS_APPEARANCE=dark xcodebuild -xctestrun … -only-testing:QuestifyUITests/ParityShotsUITests/testCaptureParityShots test-without-building`.

## Checks run here (Linux, no Swift toolchain)

| Check | Result |
|---|---|
| `python3 tools/check_design_fixture_release_exclusion.py` (after `--write`) | PASS: Release excludes 79 design-fixture sources; no audited symbol in the Release projection |
| `python3 tools/generate_project.py` | regenerated; new fixture and UI test registered |
| `python3 tools/check_scaffold.py` | PASS (exit 0) |
| `python3 -B tools/current_ci.py check` (after refresh) | PASS_CURRENT_SOURCE_LEDGER, native methods 29 809 → 29 810 |
| `python3 -B -m unittest tools.tests.test_current_ci tools.tests.test_current_native tools.tests.test_export_current_ui_audit` | 101 tests OK |
| `python3 tools/check_l10n.py` | 17 failures, all pre-existing on the base (none in the files of this lane) |

Compile safety: the new Swift uses only declarations read in this tree, with initialisers copied from
existing fixtures (`HFeatPlayKitHost`, `R4PlayHUDFixture`, `PlayExperienceFixtureHostView`, `PlayHelpLadderTests`).
It has not been compiled here; the first workflow run is the compile check.

## Limits and follow-ups

- The workflow was not run from this session (no macOS runner here); the lead dispatches it.
- 05-station-half-sheet is a navigation step on the real play page, not a dedicated fixture; if the step misses,
  the PNG shows the medium-detent station sheet of 03 swiped up. A dedicated station-card fixture belongs to G8-play
  if the comparison needs the tapped-marker state.
- Mini-program screenshots are not produced by this lane: the MP side of each comparison is read from source by the
  G8 lanes.

STATUS: DONE - workflow, gated UI test and 11 synthetic fixtures added for 23 screens × light/dark (zh-Hans); not yet dispatched, first run is the compile check

## G10-fixtures update (2026-12-01)

Run r1 (contact sheets `docs/parity-g10/shots-r1/` on `parity/g1-briefs`) showed fixture faults, fixed on `parity/g10-fixtures`;
see `docs/parity-g10/fixtures.md`. Rows 03, 04, 05, 11b, 13, 14 and 15 above are the current fixtures.
