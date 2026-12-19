# CRIT-CI report — B01, B04, L09 (2026-12-18)

Branch `crit/ci-baseline` from `origin/native/launch-1217` `24e160208`. No product behaviour changed.
Last compile: `cheinui-compile` **green** [50381047310](https://github.com/XXsocietyee/chein-app/actions/runs/50381047310)
at `f57fe2834` (the last commit touching App/Core/CheinUI). Later commits touch only Tests/, docs, workflows.

## Items

| Item | Evidence level | Where |
|---|---|---|
| B01 baseline: SHAs, branches, CI links, TestFlight status (23 VALID, 24 not produced), xcconfig hash, prod UNKNOWNs | SOURCE_EXISTS (facts read from git/gh/ASC notes) | `docs/questify-2026/BASELINE.md` |
| B01 README points at `XXsocietyee/chein-app` + CheinUI architecture; old repos marked retired | SOURCE_EXISTS | `README.md` |
| B04 hosted test workflow: manual + nightly, `macos-26`, CheinUI tests, CoreTests, AppUnit 4 shards, Debug, no signing, per-test timeouts, provenance | CI_RUN (2 runs) | `.github/workflows/ios-tests-hosted.yml`, `tools/ci/*` |
| B04 first real pass/fail counts | CI_RUN | CheinUI 132/132 · CoreTests 20,348/20,357 · AppUnit 8,020/8,055 (24 fail, 11 skip) — `docs/questify-2026/TEST-TRIAGE.md` |
| B04 failures triaged by cause (6 buckets, owners named) | SOURCE_EXISTS | `TEST-TRIAGE.md` |
| B04 test-infra fixes: WP04 guard false positive; hung test no longer eats a 90-min shard | CI_RUN (WP04 green in 50402469401; shard 04 completes) | `Tests/CoreTests/WP04OwnerDecisionGuardTests.swift`, workflow |
| B04 cheinui-compile on pushes to `crit/**`, `native/launch-*` (+ PRs into `native/launch-*`) | CI_RUN (push-triggered runs 50380305745, 50381047310) | `.github/workflows/cheinui-compile.yml` |
| B04 contract checks stay at 311 | LOCAL_RUN (base 311 = branch 311 after cataloguing the new store) | `docs/ops-safety/client-data-catalog.json` |
| L09 MetricKit subscriber: crash + hang diagnostics and daily aggregates, on-disk queue (20), upload flag **off** | COMPILED; Core half UNIT_TESTED (7 tests green in CI) | `App/MetricKitReporter.swift`, `Core/MetricKitDiagnosticsUpload.swift` |
| L09 endpoint contract `POST api/app/diagnostics/metrickit` | SOURCE_EXISTS (backend MISSING) | `docs/questify-2026/METRICKIT.md` |
| L09 signposts: `launch.coldStart`, `play.enter`, `play.submitAction` (Instruments + MetricKit `signpostMetrics`) | COMPILED; catalog UNIT_TESTED (3 tests) | `Core/JourneySignposts.swift`; hooks in `Core/PlayService.swift`, `Core/ChallengePOISubmission.swift`, `App/QuestifyApp.swift` |
| L09 p50/p95 numbers | NOT_RUN — need a signed device build running ≥ 1 day, or an Instruments trace | — |

Files outside the ci lane, each a minimal edit: `App/QuestifyApp.swift` (2 lines: start reporter, cold-start
signpost), `Core/PlayService.swift` and `Core/ChallengePOISubmission.swift` (signpost wrap only),
`docs/ops-safety/client-data-catalog.json` (one entry). No CheinUI file and no `App/CheinDataL*` file touched.
No new page, so no HTML prototype.

## Blocked / for others

- **Backend lane**: build `POST api/app/diagnostics/metrickit` (anonymous, allowlisted, ≤1 MB, 204) per
  METRICKIT.md, plus a new `sql/migration_*.sql` table. Then flip `QuestifyMetricKitUpload` in a TEST build first,
  and add Crash/Performance Data to the App Privacy answers in the same change.
- **Owner**: deployed backend jar commit and `cy_migration_history` max → BASELINE.md (UNKNOWN now). Developer portal
  app group for build 24 (from LAUNCH-STATUS.md). Branch protection / required checks. Whether nightly should
  target `native/launch-1217` (schedule only runs on default branch `main`, stale since 12-10).
- **crit-sample**: 3 ProjectEdit CoreTests (contract drift). **Topic pricing owner**: 6 stale TopicPricing tests
  after `456a797f9`. **Design system**: 2 token tests. **Release/crit-safety**: G1 account-deletion e2e.
  **Roam/social**: 13 hosted-navigation `InvalidTransition` failures, NearbyMap AttributeGraph hang.
- `BASELINE.md` in `XXsocietyee/chengyin` and the fresh backend audit: backend lane (content is in our BASELINE.md).
- Not done: a Linux contract-check ratchet job (fail above 311).
