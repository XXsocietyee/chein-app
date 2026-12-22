# r17 port: compile rounds on ui/batch-r17-1222

The integrator compiles here; lane branches cannot use macOS runners (mac-gate). One section per round, newest first.
Each error lists file:line and the lane that owns it (A L01-L08, B L09-L14 + R3A, C L16-L27, D L30-L33 + tests/CI).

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
