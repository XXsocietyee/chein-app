# r17 port: compile rounds on ui/batch-r17-1222

The integrator compiles here; lane branches cannot use macOS runners (mac-gate). One section per round, newest first.
Each error lists file:line and the lane that owns it (A L01-L08, B L09-L14 + R3A, C L16-L27, D L30-L33 + tests/CI).

## Round 3: 1 compile error (lane C), fixed

- Commit: `bca6bcfa4` = round 2 + lane C `f9b441594` (one offline notice).
- Run: https://github.com/XXsocietyee/chein-app/actions/runs/51122713090, dispatched 17:26 UTC, ended 18:04 UTC (failure).
- Jobs: appunit 01 and 04 got Macs and failed at compile; cheinui, core, appunit 02 and 03 were cancelled before a runner.
- Errors (the same one in both jobs; the build stops at the first module that fails, so later modules were not reached):
  - **C** `CheinUI/Sources/L17Topics/ProjectsFidSheets.swift:226:31: cannot find type 'CheinLoad' in scope`.
    Fixed in `ed06557a7` (`import CheinRoute`; the target already depends on it).
- Found after the run by the owner's local type-check of `ed06557a7` (all 25 CheinUI source modules pass):
  - **C** `CheinUI/Tests/L19GamesTests/RunLayerTests.swift:12-20`: `#expect(!layer.tap())` calls a mutating member.
    Fixed in `e0ebfb312` (result taken first; same assertions, same order).
  - **launch line, no lane** (file unchanged since `d166e6fd5`, F11) `CheinUI/Tests/L08ClubsTests/L08ClubsFixtureDataTests.swift:155`: key-path `allSatisfy(\.owner)` inside `#expect`
    ("call can throw"). Fixed in `e0ebfb312` (`allSatisfy { $0.owner }`).
- Also on the branch since: `341af5620` adds a `core_runner` input (core can run on `macos-26-intel`; same tests).
- Next: App and AppUnit type-check results, then one run with `core_runner=macos-26-intel`.

## Round 2: no result (run cancelled before any job started)

- Commit: `aff85f7a3` = all four lanes: A `31b95753e`, B `8dc97eac9`, C `fc1a82d95`, D `c2ced6a44` (on top of round 1).
- Run: https://github.com/XXsocietyee/chein-app/actions/runs/51120119491 (cheinui + core + appunit 01-04), dispatched 17:14 UTC.
- Result: **cancelled at 17:23:17 UTC from outside**; gate and plan passed, no build job got a runner. Not re-dispatched.
- Errors: none reported, so nothing is proven to compile yet.
- Checks run here: `tools/generate_project.py`, `tools/check_test_shards.py` (919 classes, 0 errors),
  `tools/check_missing_string_keys.py` (0 missing): no diffs. `swiftc -parse` on all 110 lane-changed Swift files: OK.
- Merge decisions (both sides kept each time): `L19PlayStation` (L06 start/located + B answer costs, hints, lines);
  `L19PlayRead` (L33 offline + B playUntil/inGrace + C remainingMeters/hasStationCodes); offline = L33 `showsLastGoodRead`
  or L16 `offlineCached`; `PlayKitAccusationProjection` (L15 teamVote + B slots/closeHint); finish record (L12 grade/grid/
  endings + C flawless); refusal (L06 tooFar metres, then C `PlayerSafeMessage`); permission recovery (L06 start first +
  C no-code routes); `PlayExperienceView` (B opensHelp, #8 playRuntimeGap, C team help, L09 cooldown, D/L33 banner).
  Watch: L16 and L33 may both draw an offline banner on the old `PlayExperienceView`.

## Round 1: no result (run cancelled)

- Commit: `71d5f9879` = `4f6a45d91` (L15 team progress) + `ui/r17-port-A` `8e38f4391` + `ui/r17-port-D` `b37274c12`.
- Run: https://github.com/XXsocietyee/chein-app/actions/runs/51107733509 (cheinui + core + appunit 01-04).
- Result: **cancelled at 17:03 UTC from outside**, not by a failure. Only appunit 03 got a runner; it was still building
  (no `error:` line in 36 min) when the run was cancelled. core, cheinui and appunit 01, 02, 04 never got a runner.
- Errors: none reported, so nothing is proven to compile yet.
- Merge notes: A conflicted with L15 only in `CheinUI/Sources/L19Games/L19GamesData.swift` and
  `App/CheinUsageLive.swift` (L15 `l19TeamEntry` next to L06 `l19Distance` / `l19Directions`); both kept. D merged clean.
- Regenerated: `tools/generate_project.py`, `tools/check_test_shards.py` (918 classes, 0 errors),
  `tools/check_missing_string_keys.py` (0 missing): no changes.
