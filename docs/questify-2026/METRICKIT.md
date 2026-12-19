# MetricKit crash, hang and journey reporting (L09)

Status 2026-12-18: **client SOURCE_EXISTS, upload OFF, backend route MISSING.**

No third-party SDK. The app subscribes to Apple MetricKit and queues payloads on the device. Upload is
behind the Info.plist boolean `QuestifyMetricKitUpload`. The key is absent, so upload is off in every
build. Turn it on only after the backend below is deployed to TEST, and only in a TEST build first.

## Client

| Piece | File |
|---|---|
| Subscriber, on-disk queue, upload | `App/MetricKitReporter.swift` (started in `QuestifyApp.init`) |
| Flag, filtering, envelope, request, retry rule | `Core/MetricKitDiagnosticsUpload.swift` |
| Journey signposts | `Core/JourneySignposts.swift` |
| Tests | `Tests/CoreTests/MetricKitDiagnosticsUploadTests.swift`, `Tests/CoreTests/JourneySignpostsTests.swift` |

Behaviour:

- `MXDiagnosticPayload`: only `crashDiagnostics` and `hangDiagnostics` (plus the two timestamps) are kept.
  A payload with neither is not queued. CPU, disk-write and launch exceptions stay on the device.
- `MXMetricPayload` (about once a day): only `metaData`, `applicationLaunchMetrics`,
  `applicationResponsivenessMetrics`, `signpostMetrics` and the timestamps are kept. Location, network,
  cellular, disk and memory metrics are dropped.
- Queue: `Caches/MetricKitPending/*.json`, newest 20 kept. Sent oldest first, one at a time, at launch
  and after each new payload.
- Retry: 2xx removes the file. 4xx other than 408/429 drops it (it will never succeed). Anything else,
  including no response, keeps it for the next launch.
- The endpoint must be `https`. `QuestifyAPIBaseURL` supplies the host and gateway prefix.

To enable in a TEST build, add to `Config/Info.plist`:

```xml
<key>QuestifyMetricKitUpload</key><true/>
```

## Endpoint contract (backend work, not built)

`POST {QuestifyAPIBaseURL}api/app/diagnostics/metrickit`
(e.g. `https://www.chengyinhub.com/prod-api/api/app/diagnostics/metrickit`)

- Anonymous. No `Authorization` header: crashes happen before sign-in and after sign-out. The path has to
  be added to the gateway's no-auth allowlist (same list that today lacks `api/device/push-token`).
- `Content-Type: application/json`, body ≤ 1 MB (answer 413 above that; the client drops it).
- Rate-limit per IP (suggest 60/hour); answer 429 when exceeded (the client keeps it).
- Answer `204` on accept. The body is ignored.

Request body:

```json
{
  "schema": 1,
  "kind": "diagnostic",
  "app": { "version": "1.0.0", "build": "24", "market": "CN", "os": "Version 26.2 (Build 23C55)", "model": "iPhone17,1" },
  "payload": {
    "timeStampBegin": "2026-12-18 00:00:00",
    "timeStampEnd": "2026-12-19 00:00:00",
    "crashDiagnostics": [ { "callStackTree": {}, "diagnosticMetaData": {} } ],
    "hangDiagnostics": [ { "callStackTree": {}, "diagnosticMetaData": { "hangDuration": "3 sec" } } ]
  }
}
```

`kind` is `diagnostic` or `metric`. `payload` is Apple's `jsonRepresentation()` filtered as above; store it
verbatim (JSON column) with `kind`, the `app` fields and the receive time. Suggested table:
`cy_app_diagnostic(id, kind, app_version, app_build, market, os, model, payload_json, received_at)` as a new
`sql/migration_*.sql`. Symbolication is offline (dSYMs from the archive), not in the request path.

What the backend should compute from it:

- Crash-free denominator: MetricKit gives crash counts but not sessions. Pair `metric` payload days
  (one per active device-day) with `diagnostic` crash counts for a crash-free device-day rate, until a
  session count exists.
- Hang rate: `applicationResponsivenessMetrics.histogrammedApplicationHangTime`.
- Journey p50/p95: `signpostMetrics[]` where `signpostCategory == "journey"`; histogram
  `signpostIntervalData.histogrammedSignpostDurations` for names `launch.coldStart`, `play.enter`,
  `play.submitAction`.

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
- When upload is turned on, App Store privacy answers must add "Crash Data" and "Performance Data"
  (not linked to identity, not used for tracking). `docs/release/app-privacy-answers.md` is owned by the
  release lane; update it in the same change that flips the flag.
- A US-only Sentry or CN Bugly integration is a separate owner decision (new dependency); not done.
