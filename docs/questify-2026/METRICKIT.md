# MetricKit crash, hang and journey reporting (L09)

Status 2026-12-19: **client wired to `POST /api/app/diagnostics` (chengyin #423, draft), gated by the server flag
`appDiagnostics`.** Backend contract: chengyin `docs/api/diagnostics.md` on `feature/platform-diagnostics`.

No third-party SDK. The app subscribes to Apple MetricKit and buffers diagnostic payloads on the device. The old
Info.plist switch `QuestifyMetricKitUpload` and the anonymous `api/app/diagnostics/metrickit` route are gone.

## Client

| Piece | File |
|---|---|
| Subscriber, on-disk buffer, upload passes | `App/MetricKitReporter.swift` (started in `QuestifyApp.init`) |
| Flags, app facts, upload trigger (foreground and member change), analytics attribution | `App/PlatformTelemetryWiring.swift` |
| Normalization, batching, request, reply rule, buffer bounds | `Core/MetricKitDiagnosticsUpload.swift` |
| Analytics batch attribution body | `Core/AnalyticsEventClient.swift`, `Core/PlayerParityBRoutes.swift` |
| Journey signposts | `Core/JourneySignposts.swift` |
| Tests | `Tests/CoreTests/MetricKitDiagnosticsUploadTests.swift`, `Tests/CoreTests/JourneySignpostsTests.swift` |

Behaviour:

- `MXDiagnosticPayload.jsonRepresentation()` becomes one `payloads[]` **object** (never base64). Only the keys the
  server keeps leave the device: `timeStampBegin`, `timeStampEnd`, `crashDiagnostics`, `hangDiagnostics`,
  `cpuExceptionDiagnostics`, `diskWriteExceptionDiagnostics`, `appLaunchDiagnostics`. A payload the server would refuse
  (no non-empty diagnostic array, a non-object element, a non-array diagnostic key, over 256 KB) is not buffered.
- App-composed text is removed at any depth before buffering: an Objective-C exception's `composedMessage` and
  `arguments` (they can echo a name or typed text). Exception `name`, `type`, `className`, `formatString` and the call
  stacks stay.
- `MXMetricPayload` (daily aggregates) is no longer uploaded: the contract has no place for it. Signposts still reach
  Instruments and Xcode Organizer.
- Buffer: `Caches/MetricKitPending/*.json`, one normalized payload per file, newest **20 payloads and at most 2 MB**.
- Upload pass: on foreground and whenever the signed-in member changes, only when all hold:
  the privacy agreement accepted (`UsageConsentEnvironment.policy.granted`), a member token, `ChinaReviewedRouteCapability.offersFeature("/api/app/diagnostics")` (China production refuses it
  until the route is catalogued live), and `POST /api/config/features` → `data.appDiagnostics == true` (cached 10 min
  per account and host). Oldest first, batches of at most 5 payloads and 512 KB.
- Batch fields: `platform: "ios"`, `appVersion` (`CFBundleShortVersionString+CFBundleVersion`), `osVersion`
  (`iOS x.y.z`), `deviceModel` (hardware id such as `iPhone16,1`, never the device name), `region` (market `CN`/`US`),
  `testBuild` (debug or TestFlight sandbox receipt). A value that fails the server pattern is left out.
- Replies (body `code`, HTTP 200): 200 removes the batch, duplicates included. 503 (flag off), 500 login required,
  500 rate limit, 401/404/5xx and network errors keep everything for the next pass. 413 or 400 on a batch retries its
  payloads one at a time; a single payload refused with 413 or 400 is dropped.

## Analytics batch attribution (chengyin #416)

When `data.platformMetrics == true`, `POST /api/analytics/events/batch` also carries `platform`, `appVersion`, `region`
and `testBuild` at batch level (platform-metrics.md §1). Flag off or unreadable: the body is the old `{events}`.
`entryChannel` and per-event `revisionNo` are not sent; the app has no source for them yet.

## Signposts

Each journey interval goes to Instruments (subsystem `Questify.Journey`, Points of Interest) and to
MetricKit (`mxSignpost`, category `journey`). Names are static; no ids or content are attached.

| Name | Begins | Ends |
|---|---|---|
| `launch.coldStart` | `QuestifyApp.init` | first root `onAppear` |
| `play.enter` | `PlayService.nodes` request | response decoded (or error) |
| `play.submitAction` | `PlayService.answer` and `ChallengePOISubmitModel.submit` write | writer result |

Budget (internal pilot gate from L09): core action p95 < 1.5 s, excluding network outages. The p50/p95 values
are UNKNOWN until a signed TestFlight build with this code has run for a day (MetricKit delivers daily)
or a device Instruments trace is recorded.

## Also

- Xcode Organizer → Crashes shows TestFlight crashes for build 23 today, with no code change.
- When `appDiagnostics` is turned on, App Store privacy answers must add "Crash Data" and "Performance Data"
  (not linked to identity, not used for tracking). `docs/release/app-privacy-answers.md` is owned by the
  release lane; update it in the same change that flips the flag.
- A US-only Sentry or CN Bugly integration is a separate owner decision (new dependency); not done.
