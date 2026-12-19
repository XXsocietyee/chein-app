# Lane data-creators: report

**Branch:** `data/creators-collectibles`. It is cut from `origin/native/launch-1217` (`24e160208`), with `origin/cursor/ar-creator` (`f378dcd31`) merged in.

**Why the merge:** `cursor/ar-creator` was **not** merged into `native/launch-1217` when this lane started. The AR creator work in this lane needs that code, so I merged it here. When the integrate lane merges `cursor/ar-creator`, git sees the same commits and nothing conflicts.

**Scope:** data layer, wiring and infrastructure only. There are no new screens; the prototype pages still need the owner's HTML review. Everything is behind the server flags from `POST /api/config/features` (the backend uses POST, not GET), and every flag is off by default. Only the TEST backend was used. There are no UI sounds, and all strings are in zh and en.

## Backend contracts read (not cloned)

| PR / branch | Contract | Flag key |
|---|---|---|
| chengyin #421 `feature/mini-template-builder` | `docs/api/mini-template.md` §1–§2 (mini template, walk-to-record) | `miniTemplate` |
| chengyin #427 `feature/mini-template-fork-stats` | same doc §3–§4 (fork with credit, running cities, creator stats) | `miniTemplate` |
| chengyin #425 `feature/collectible-items` | `docs/api/collectibles.md` | `collectibles` |
| chengyin #412 `feature/collectible-usdz-upload` | USDZ in `uploadOSS` and in `advanced.scan.modelUrl` | (none) |
| chengyin #435 `feature/ar-reveal-fields` | `docs/api/station-reveal.md` (`.reality`, `markerWidthCm` / `modelSizeCm`) | (none, see backend follow-up 1) |

## What was built

| Item | Files | Evidence |
|---|---|---|
| Shared flag-gated client: auth, China-production allowlist gate, RuoYi `AjaxResult` decoding, error kinds, request ids | `Core/FeatureAPIClient.swift` | UNIT_RUN_ISOLATED, COMPILED (pending CI) |
| Flag keys `miniTemplate`, `collectibles`, `arRevealFields` added to `LaunchFeatureFlags.knownKeys` | `Core/LaunchFeatureFlags.swift` (1 line) | UNIT_RUN_ISOLATED |
| Mini template / walk / fork / stats DTOs, client, device-side rules using the same codes as the server's `validate` issue codes, `MiniTemplateFailure` mapping | `Core/CreatorMiniTemplateContracts.swift` | UNIT_RUN_ISOLATED |
| Walk polyline: Douglas–Peucker 8 m, ≤ 500 points (tolerance doubles until it fits), bad fixes dropped. An in-memory `WalkTrackRecorder` drops fixes worse than 50 m or under 3 m from the last. The raw track is never written to disk or sent; `walk/save` only gets the simplified line. | `Core/WalkTrackSimplifier.swift` | UNIT_RUN_ISOLATED |
| Collectibles DTOs (merchant and player), client, `errorCode` → `CollectibleFailure`, `availability` reason, collect body that refuses to build without proof (a shop code or a fix of 100 m or better; a dropped fix is never recorded) | `Core/CollectibleContracts.swift` | UNIT_RUN_ISOLATED |
| CheinData protocols with lane value types only (no Core types in CheinUI), plus sample providers | `CheinUI/Sources/L18Publish/L18CreatorStudioData.swift`, `CheinUI/Sources/L18Publish/L18MerchantCollectiblesData.swift`, `CheinUI/Sources/L04Passport/L04CollectiblesData.swift`, `CheinUI/Sources/CheinRoute/CheinFeatureResult.swift` | SOURCE_EXISTS, COMPILED (pending CI) |
| Live providers and registration; flag cache (60 s per account); zh/en error copy | `App/CheinDataL18CreatorStudioLive.swift`, `App/CheinDataL04CollectiblesLive.swift`, `App/AppSession+CreatorsCollectibles.swift`, `App/CheinDataLiveRegistry.swift` (+2 lines) | SOURCE_EXISTS, COMPILED (pending CI) |
| Idempotency: one `requestId` per draft / fork target / collect / create. It is kept only while the outcome is unknown (network failure, `原请求结果待确认`, `COLLECTIBLE_IN_FLIGHT`), so a retry replays instead of duplicating. | the live providers | SOURCE_EXISTS |
| Consent: walk location history has its own consent (`walk/consent` AGREE / REVOKE; REVOKE purges on the server). Collect sends `recordLocation` only with a usable fix ("只收下，不记地点" = false). `location-history/clear` and `find/delete` are wired. | the live providers | SOURCE_EXISTS |
| Collectible model and thumbnail upload through the existing `TemplateScanMediaUploader` (`api/common/uploadOSS`). `parseReceipt` keeps the `assetId` for `create`. `.usdz` / `.glb` only, and only when the server takes the format. | `Core/TemplateScanAR.swift`, `App/CheinDataL04CollectiblesLive.swift` | UNIT_RUN_ISOLATED (request + receipt) |
| 52 zh/en strings (error codes, issue codes, availability, upload too-large, collectible model type) | `tools/creators_collectibles_localizations.json` → `Resources/Localizable.xcstrings` (merged with the AR lane's script, which now takes the JSON path as an argument) | SOURCE_EXISTS |
| Unit tests from the contract JSON examples (20 tests) | `Tests/CoreTests/CreatorsCollectiblesContractTests.swift`, plus the updated oversize test in `Tests/CoreTests/TemplateScanARTests.swift` | UNIT_RUN_ISOLATED |

## AR creator wiring (cursor/ar-creator code)

- **Size check matching the backend:** every `uploadOSS` file, models included, is refused on the device above 10 MB (`spring.servlet.multipart.max-file-size`). Before this, models were allowed up to 50 MB, which the server would have rejected. The creator sees the existing too-large path (`Failure.oversize`), now with a 10 MB message (`scanAR.upload.oversize`). The owner's 50 MB budget still applies to local import and to trying the model in AR.
- **Server formats come from the flags:** `TemplateScanAR.serverModelExtensions(flags:)` returns GLB always. It adds USDZ when `collectibles` (which needs #412) or `arRevealFields` is on, and `.reality` when `arRevealFields` is on. The editor reads this once per appearance through `TemplateScanMediaSource.serverModelFormats`. With every flag off, behaviour is exactly the same as before: GLB uploads, and USDZ / .reality stay on the device with the "server pending" note.
- A converted GLB uploads as USDZ only when the server takes USDZ and the file fits in 10 MB. Otherwise the original GLB is uploaded. `.reality` is sent as `model/vnd.reality`.
- **`markerWidthCm` / `modelSizeCm`:** the AR creator code already normalizes and sends them, and master saves them. #435 validates them (3–300 cm and 1–800 cm, the same ranges as the client) and passes them to players. No extra gate was needed. A test pins the #435 player example (`21.5` / `40`) through `normalize` / `issue`.

## Evidence levels

- **UNIT_RUN_ISOLATED:** the new Core files plus `TemplateScanAR.swift` and the real `LaunchFeatureFlags` struct were compiled with `swiftc` against small stubs (transport, auth token check, China allowlist, `TemplateAdvancedDraft`) and a minimal XCTest shim. All 20 tests in `CreatorsCollectiblesContractTests.swift` passed, and a deliberate failure was caught, so the shim works. This was not `swift test`: `ios-ci.yml` runs on the self-hosted `xcode-27` runner, so I did not dispatch it, per the no-heavy-local-tooling rule.
- **COMPILED:** `cheinui-compile.yml` on `data/creators-collectibles`, results below.
- No device or TEST-backend run: every flag is off on the backend and the endpoints are draft PRs.

## Compile

See the end of this file.

## Backend follow-ups (for the backend lane / owner)

1. #435 has no flag, so the app cannot tell when `.reality` uploads are live. Please add `"arRevealFields"` to `ApiConfigController.FLAG_KEYS` (`sys_config feature.flag.arRevealFields`, default off) when #435 deploys. Until then the app never uploads `.reality`, and uploads USDZ only when `collectibles` is on.
2. The effective upload limit is still 10 MB per file. If the owner raises `max-file-size`, change `TemplateScanAR.maximumUploadBytes` at the same time.
3. None of the new routes are in `ChinaReviewedRouteCapability`'s wired catalog, so production refuses them on the device (`notAdmitted`). Opening them in Release needs the reviewed allowlist change once the backend ships.

## Left / blocked

- Native screens for mini-template, walk-record, template-fork, creator-page, sc-find, sc-collection, sc-item, sc-merchant-home and sc-make are **not built**. They wait for the owner's HTML review; the providers are ready for them.
- The location recorder (CoreLocation → `WalkTrackRecorder`) belongs to the walk-record screen and is not wired.
- The backend PRs are still drafts, so there was no end-to-end run against TEST.
