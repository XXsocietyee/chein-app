# IOS-FOLLOWUPS-1219: MetricKit upload (branch `crit/metrickit-upload`)

Base: `origin/crit/ci-baseline` (`a9a956655`). Draft PR into `native/launch-1217`. Backend: chengyin PR #423
(`feature/platform-diagnostics`, `docs/api/diagnostics.md`) and #416 (`feature/platform-analytics-metrics`,
`docs/api/platform-metrics.md` §1, `docs/questify-2026/BE-PLATFORM-REPORT.md` item 7).

**Evidence levels.** SOURCE_EXISTS: on the branch. COMPILED: `cheinui-compile.yml` passed with it (app target only;
CoreTests/AppUnitTests are not built by it). Nothing is RUNTIME_VERIFIED: the TEST backend is refused by this cloud
session's network policy (proxy 403), and MetricKit delivers only on a device.

## What changed

| # | Item | Evidence | Where |
|---|---|---|---|
| 1 | `MXDiagnosticPayload.jsonRepresentation()` → one `payloads[]` JSON object with only the server-kept keys (two timestamps + crash/hang/CPU/disk-write/launch arrays). Payloads the server would 400 (no diagnostics, non-object element, non-array key, >256 KB) are never buffered. | COMPILED | `Core/MetricKitDiagnosticsUpload.swift` `payload(_:)` |
| 2 | Request `POST api/app/diagnostics`, member token in `Authorization`, JSON, no cookies; body `{platform:"ios", appVersion, osVersion, deviceModel, region, testBuild, payloads}`; each fact checked against the server pattern and omitted if it fails. Batches of ≤5 payloads and ≤512 KB. | COMPILED | `body`, `request`, `nextBatch`, `AppFacts` |
| 3 | Reply rule per the contract table (code in body, HTTP 200): 200 removes (duplicates too); 503 flag-off, 500 login-required, 500 rate-limit, 401/404/5xx, network → **keep**; 413/400 on a batch → retry one by one; single 413/400 → drop. | COMPILED | `outcome(status:body:)`, `App/MetricKitReporter.swift` |
| 4 | Bounded buffer: `Caches/MetricKitPending`, one payload per file, max **20 payloads / 2 MB**, oldest dropped. | COMPILED | `MetricKitPendingStore` |
| 5 | Gate: upload pass only with a signed-in member token, `ChinaReviewedRouteCapability.offersFeature("/api/app/diagnostics")` (China production refuses: route not catalogued), and `/api/config/features` `appDiagnostics == true` (literal true; cached 10 min per account/host). Trigger: foreground and member change, so pre-login crashes go after login. | COMPILED | `App/PlatformTelemetryWiring.swift`, `App/QuestifyApp.swift` (`PlatformDiagnosticsUploadTrigger`) |
| 6 | Analytics batch attribution: when `platformMetrics == true`, `api/analytics/events/batch` adds `platform`, `appVersion`, `region`, `testBuild`; otherwise body unchanged (`{events}`). Only whitelisted keys can merge and `events` cannot be overwritten. No `entryChannel`/`revisionNo` (no source in the app). | COMPILED | `Core/AnalyticsEventClient.swift`, `Core/PlayerParityBRoutes.swift`, `App/PlayerParityBViews.swift` |
| 7 | `LaunchFeatureFlags.knownKeys` += `appDiagnostics`, `platformMetrics` (unknown keys are otherwise dropped). | COMPILED | `Core/LaunchFeatureFlags.swift` |
| 8 | Removed: Info.plist switch `QuestifyMetricKitUpload`, anonymous `api/app/diagnostics/metrickit`, and the `MXMetricPayload` upload (no place in the contract). | COMPILED | |
| 9 | Unit tests: key filter, refusals, fact patterns, body/request, batch limits, contract reply table, buffer count+byte bounds, analytics attribution body. | SOURCE_EXISTS | `Tests/CoreTests/MetricKitDiagnosticsUploadTests.swift` |
| 10 | Docs: `docs/questify-2026/METRICKIT.md` client section; `docs/ops-safety/client-data-catalog.json` entry (`tools/audit_client_ops_surfaces.py` exit 0). | Done | |

## Checks

- Contract checks over the 85 ContractChecks files that mention the touched code: 39 failed / 307 passed, **identical
  failure list** to `origin/crit/ci-baseline` (all pre-existing).
- `tools/check_appsession_ratchet.py`: PASS (AppSession.swift untouched).

## Open

- Privacy labels: turning `appDiagnostics` on needs "Crash Data" / "Performance Data" in the App Store answers (release lane).
- `testBuild` for TestFlight uses the sandbox receipt name (`appStoreReceiptURL`, deprecated API; a warning, not an error).
- Production: add `/api/app/diagnostics` to the capability catalog once #423 ships.

## CI

`gh` worked from this session (`gh workflow run` + `gh run view --log-failed`).

- Run 50427006964 at `7d880ff88`: **failure**, `Core/MetricKitDiagnosticsUpload.swift:58: cannot assign to value: 'osVersion' is a 'let' constant`.
- Fixed in `b50152d7c`. Run https://github.com/XXsocietyee/chein-app/actions/runs/50430975019 at `b50152d7c`: **success**. Items 1–8 are COMPILED there.
- The PR then conflicted with `native/launch-1217` in `App/QuestifyApp.swift` (both sides added a root modifier). Merged
  the base in `a4bfd0ec6`, keeping both `NativeSessionLinkIntake` and `PlatformDiagnosticsUploadTrigger`. Compile re-run
  on the merge: https://github.com/XXsocietyee/chein-app/actions/runs/50439878294 (result in the PR checks).
