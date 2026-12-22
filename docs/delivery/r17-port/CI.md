# r17 port: compile rounds on ui/batch-r17-1222

The integrator compiles here; lane branches cannot use macOS runners (mac-gate). One section per round, newest first.
Each error lists file:line and the lane that owns it (A L01-L08, B L09-L14 + R3A, C L16-L27, D L30-L33 + tests/CI).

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
