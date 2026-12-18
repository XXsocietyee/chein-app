# Baseline (B01) — 2026-12-18

Read-only snapshot taken 2026-12-18 12:20 PST (20:20 UTC) with `git ls-remote` / `gh`. Anything without
evidence is **UNKNOWN**. A document, a simulator run or a compile is not a production delivery.

## Repositories

| Repo | Branch | SHA | Commit date | Role |
|---|---|---|---|---|
| [XXsocietyee/chein-app](https://github.com/XXsocietyee/chein-app) | `native/launch-1217` | `24e160208f52385913d9c952e52fc7515f1f5776` | 2026-12-18 10:39 PST | iOS release branch (1.0.0) |
| XXsocietyee/chein-app | `swift/cheinui-only` | `686af8ef0` | 2026-12-18 01:10 PST | CheinUI integration; launch-1217 is 50 ahead / 86 behind it |
| XXsocietyee/chein-app | `main` (default) | `daad6105dddc3e9f8ab77b0466d820fe5cca1827` | 2026-12-10 | Stale; nightly `schedule` workflows only run here |
| XXsocietyee/chein-app | `crit/ci-baseline` | see `git log` | 2026-12-18 | This lane (CI + MetricKit), based on launch-1217 `24e160208` |
| [XXsocietyee/chengyin](https://github.com/XXsocietyee/chengyin) | `master` | `ce4fdadddc474172c6e524d53508896059a6860c` | 2026-12-18 11:57 PST | Backend + mini-program |

Retired, do not use: `liboyang42-cpu/hengyin`, `liboyang42-cpu/chengyin-ios` (last push November, account
disabled); branch `migration/native-ios` does not exist. The README now points at `XXsocietyee/chein-app`.

## iOS build configuration (launch-1217 `24e160208`)

| Item | Value | Source |
|---|---|---|
| Version | 1.0.0 (`MARKETING_VERSION`) | `Config/Base.xcconfig` |
| Build number in source | 24 (`CURRENT_PROJECT_VERSION`) | `Config/Base.xcconfig` |
| xcconfig hash | `0ac8c71bbcd6500d` = first 16 hex of `cat Config/*.xcconfig \| sha256sum` | same command runs in `ios-tests-hosted.yml` provenance step |
| Release API | `https://www.chengyinhub.com/prod-api/` | `Config/Release.xcconfig` |
| TEST API (lanes) | `https://8120-agqyfqxs5vwolymtoibzq3fhde.instabox.tech` | lane brief |
| Bundle id (Release) | `com.chengyinhub.chengyinApp`; Live Activity `com.chengyinhub.chengyinApp.LiveActivity` | `docs/release/LAUNCH-STATUS.md` |

## TestFlight

Source: `docs/release/LAUNCH-STATUS.md` on launch-1217 (commits `41cf72fd3`, `eda06fb3f`, `de3d9abf2`, `24e160208`).

| Build | State |
|---|---|
| 1.0.0 (23) | Uploaded, App Store Connect `processingState = VALID`, build id `481214ee-6803-4201-8a3c-0860f4ab3dd4`. The TestFlight binary today. |
| 1.0.0 (24) | **Not produced.** Archive rejected: the App Store profiles lack app group `group.com.chengyinhub.chengyinApp`. Needs the developer portal to assign the group to App IDs `88M768NMZT` and `3BU9X4X7HB`, then new profiles (cert `RHM355T6GM`). Number 24 is still unused. |
| 1.0.0 (22) and older | `VALID` (22 uploaded 2026-11-29). |

Which git SHA build 23 was archived from: the commit that bumped to 23 is `ac628800c`, with the sandbox-flag
merge `d422158c1`; the exact archived SHA is not recorded in the IPA. **UNKNOWN** beyond "between `ac628800c`
and `41cf72fd3`". From now on `ios-tests-hosted.yml` prints SHA + xcconfig hash + build number per run.

## iOS CI (chein-app)

| Workflow | Runner | Last result relevant to launch-1217 |
|---|---|---|
| `cheinui-compile.yml` | GitHub-hosted `macos-26` | No run on `native/launch-1217` itself. launch-1217 `24e160208` + this lane's MetricKit code: **success** [50381047310](https://github.com/XXsocietyee/chein-app/actions/runs/50381047310) (`f57fe2834`). |
| `ios-tests-hosted.yml` | GitHub-hosted `macos-26` | Never completed before today (2 cancelled runs on `parity/g11-integrated`, 2026-12-10). First full signal on `crit/ci-baseline`: [50380313350](https://github.com/XXsocietyee/chein-app/actions/runs/50380313350) + [50402469401](https://github.com/XXsocietyee/chein-app/actions/runs/50402469401). CheinUI 132/132, CoreTests 20,348/20,357, AppUnit 8,020/8,055 (24 failed, 11 skipped). Details: [TEST-TRIAGE.md](TEST-TRIAGE.md). |
| `ios-ci.yml` | self-hosted `xcode-27` | Never run on this branch. |
| `native-ios.yml`, `native-targeted.yml`, `parity-shots.yml` | hosted | Last runs on `cloud/w7-review-1214` (2026-12-15), failure/cancelled. Not on launch-1217. |
| Xcode Cloud | Apple | **UNKNOWN** (no run evidence readable with `gh`). |

Contract checks (`Tests/ContractChecks`, 863 files): `python3 -m unittest discover -s Tests/ContractChecks -p 'test_*.py'`
on launch-1217 `24e160208` ran 6,083 tests: 253 failures + 58 errors = **311**, the tolerated count; 56 skipped.

## Backend CI (chengyin `master` `ce4fdaddd`)

| Workflow | Result |
|---|---|
| Master health | success [50377264279](https://github.com/XXsocietyee/chengyin/actions/runs/50377264279) |
| Remote asset links | success [50376785599](https://github.com/XXsocietyee/chengyin/actions/runs/50376785599) |
| GitHub CI | failure [50376785608](https://github.com/XXsocietyee/chengyin/actions/runs/50376785608) |
| Funds MySQL IT | failure [50376785546](https://github.com/XXsocietyee/chengyin/actions/runs/50376785546) |
| Isolated authenticated Redis recovery | failure [50376785349](https://github.com/XXsocietyee/chengyin/actions/runs/50376785349) |
| Mini followup focused regression | failure [50376786264](https://github.com/XXsocietyee/chengyin/actions/runs/50376786264) |

Deploy workflow is disabled per the backend `AGENTS.md`; deploys are manual by the owner.

## Production (owner to fill)

| Item | Value |
|---|---|
| Deployed backend jar commit | **UNKNOWN** — owner runs the read-only query on production |
| `cy_migration_history` max migration | **UNKNOWN** — production migrations are not auto-recorded |
| App Store release | none (TestFlight only) |

## Not done here

- A `BASELINE.md` in `XXsocietyee/chengyin`: that repo belongs to the backend lane (feature branches from
  `master` only). The backend SHAs and CI links above are the content to copy there.
- A fresh read-only backend audit on a clean `origin/master` worktree (B01 next step 2): backend lane.
