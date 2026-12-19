# IOS-FOLLOWUPS-1219: server blocked list (branch `crit/safety-blocklist-server`)

Base: `origin/crit/safety` (`799fac6bc`). Draft PR into `native/launch-1217`. Backend: chengyin PR #385
(`feature/native-im-blacklist-1215`, `ApiAuthorWriteReceiptController` + `ApiNativeBlacklistControllerTest`; that branch
has no `docs/api` file, so the controller and the MockMvc test are the contract).

**Evidence levels.** SOURCE_EXISTS: on the branch. COMPILED: `cheinui-compile.yml` passed with it (app target only;
test targets are not built by that workflow). Nothing here is RUNTIME_VERIFIED: the TEST backend
(`8120-agqyfqxs5vwolymtoibzq3fhde.instabox.tech`) is refused by this cloud session's network policy (proxy 403), and
there is no simulator.

## What changed

| # | Item | Evidence | Where |
|---|---|---|---|
| 1 | Blocked list reads the server's own paged list (`GET api/native/blacklist/list?cursor=`, 50 per page, up to 20 pages per visit) through the existing Core `NativeBlacklistFlow`/`NativeBlacklistService` and the session's blacklist approval. Shows server rows with `deviceOnly: false`, so the "这里只列出在这台设备上拉黑的人。" footnote is dropped. Blank nicknames fall back to the name this device remembered, then to the view's 城瘾玩家 label. | COMPILED | `App/CheinDataSafetyLive.swift` `serverBlockedMembers()` |
| 2 | Capability gate. The server list is used only when `ChinaReviewedRouteCapability.offersFeature("/api/native/blacklist/list", baseURL:)` is true **and** the session holds a `NativeBlacklistApproval` (`ReviewedPlayerWriteLeases.blacklist`). China production marks the five routes `.missing` today, so it keeps the device list until the catalog flips. A 404/405/501 or `{"code":404}` reply also falls back. | COMPILED | `CheinServerBlocklist.routeOffered`, `isRouteAbsent` |
| 3 | Fallback = today's behaviour: device-local IDs + remembered names + footnote. | COMPILED | `deviceBlockedMembers()` |
| 4 | Unblock by version: a server row unblocks via `current` re-read → `POST api/native/blacklist/unblock {peer_id, expected_block_id, request_id}` with `X-Audit-Log-Reason: SELF_CONFIRMED_UNBLOCK`. `APPLIED/UNBLOCKED` and `REJECTED/BLOCK_ABSENT` remove the row; `BLOCK_CHANGED` / `FINALIZED_WITHOUT_CHANGE` keep it and toast the generic failure. Rows not on the server list keep the old `api/im/unblock` path. | COMPILED | `serverUnblock` |
| 5 | Receipt recovery: an unblock whose reply never arrived stays in the operation journal; the next list load calls `GET api/native/blacklist/receipt` before showing rows. | COMPILED | `serverBlockedMembers()` (`flow.recover()`) |
| 6 | Feeds: after a full server read the local blocked store is reconciled to the server set (hides exactly those people). | COMPILED | same |
| 7 | `makeNativeBlacklistFlow(observeResponse:)` gets an optional raw-reply observer (to tell 404 from other failures). `AppSession.swift` stays under its line ratchet (`tools/check_appsession_ratchet.py` PASS). | COMPILED | `App/AppSession.swift` |
| 8 | Contract tests from #385's MockMvc samples: list page (incl. `""` nicknames, no `next_cursor`), 50-row page with exclusive cursor 10, `current` blocked/clear, receipt with the backend-pinned `payload_hash` `59c9ab0d…32d4`, REJECTED/UNKNOWN reasons, error envelopes 400/401/409/500 are not "absent", 404 is, capability gate, row mapping. | SOURCE_EXISTS (AppUnitTests not built by the compile workflow) | `Tests/AppUnitTests/CheinServerBlocklistContractTests.swift` |

No CheinUI behaviour change: `BlockedUsersView` already switched the footnote on `CheinBlockedList.deviceOnly`; only its
doc comment changed. No new pages, no sounds, no Core types in CheinUI.

## Checks

- Contract checks (`python3 -m pytest` over the 179 ContractChecks files that mention the touched files): 88 failed /
  1401 passed, **identical failure list** to `origin/crit/safety` (all pre-existing).
- CI: see below.

## Not done / open

- Runtime check on TEST: blocked by this session's network policy.
- Production: flip `/api/native/blacklist/*` from `.missing` in `ChinaReviewedRouteCapability` only once #385 is
  deployed; until then Release keeps the device list (intended).
- A `BLOCK_CHANGED` result has only the generic bilingual failure toast (`CheinSafetyResult.failed` carries one string);
  a specific "已重新拉黑" message would need a CheinUI enum change.

## CI

`gh` worked from this session (`gh workflow run` + `gh run view --log-failed`).

- Run 50426560860 at `312bf775e`: **failure**, `App/CheinDataSafetyLive.swift:125/131: 'nil' is not compatible with expected argument type 'String'` (`CheinLoad.failed(message:)` is non-optional).
- Fixed in `767307823`. Run https://github.com/XXsocietyee/chein-app/actions/runs/50430959527 at `767307823`: **success**. Items 1–7 are COMPILED there; the later commits only add this report.

---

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
