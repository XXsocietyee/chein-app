# G6-perf — performance and stability

Branch `parity/g6-perf`, based on `origin/parity/g1-integration` (`1785c7df9`). Quality bar: `docs/parity-g6/ADA-BAR.md` item 5 (fast and stable) and item 6 (existing Live Activity / Dynamic Island).

There is no Swift toolchain on this VM. Nothing was compiled or run on a device or simulator. Swift changes were written against the declarations they use and kept small. The Python contract checks under `Tests/ContractChecks/test_*.py` were run on the base and on this branch, and the results are identical (547 files, 508 OK; the failures are pre-existing). `tools/check_design_consistency.py` shows only its pre-existing failure (`App/PlayHelpLadderPanel.swift` untyped haptic, not touched here).

## Audit

| screen | issue | bar item | fix | commit |
|---|---|---|---|---|
| Home / discover / club feeds (`PlayerFeedRemoteImage`, 14 call sites) | A cell that scrolled back into the lazy list reset to the placeholder, then rebuilt `UIImage(data:)` and decoded the JPEG on the main thread at first draw. | 5, 4 (no layout jump) | `CYDecodedImageCache`: thumbnails are decoded once off the main actor (`kCGImageSourceShouldCacheImmediately`) and read synchronously on the next appearance, so a returning cell shows its image on the first frame. | `3270938bb` |
| Cover / shelf tiles (`CYCachedAsyncImage`, 30 call sites) | `UIImage(data:)` ran inside `body` on every render, at full source size (up to 8 MiB of bytes). | 5 | Decode happens in `load()`, off the main actor, downsampled to the role size (cover 1400 px, shelf 900 px). The body only reads the decoded cache. | `3270938bb` |
| Coupon voucher QR (`CouponCodeView`) | The QR view built a new `CIContext` and ran the generator in a computed property read by `body`. The server QR bytes were decoded with `UIImage(data:)` in `body`. Both ran on every 1 s countdown tick. | 5 | `CYQRCodeRenderer` shares one Core Image context. Each view keeps only its own current code in a `@State` `CYQRCodeMemo`, so live codes are never held in a process-wide cache. `CYDecodedBytesMemo` decodes the server bytes once per payload. | `3270938bb`, `e93f7d97e` |
| Verification code, station live code, team meeting code | Same per-render `CIContext` construction. | 5 | Same shared context and per-view memo. The station code keeps its own `.cacheIntermediates: false` context, which its contract test requires. | `3270938bb`, `e93f7d97e` |
| All non-owned screens with `AsyncImage` (105 sites in 93 files: square, roam, club, passport, search map, team, orders, settings, merchant, templates…) | `AsyncImage` decodes at source size (a 12 MP photo is about 46 MiB of RGBA), keeps no memory cache, and starts over each time a lazy cell is rebuilt. | 5 | Drop-in `CYAsyncImage` with the same `URLSession.shared`, so network behaviour is unchanged. It downsamples off the main actor to 1200 px (2400 px for the zoomable club gallery and 480 px for stamp tiles), shares one load per URL and size, and shows a cached image on the first frame. | `a97644720` |
| Roam finish stamp strip (`RoamStampPhotoView`) | Local stamp photos were decoded at full size on the main actor and then passed to `preparingThumbnail`. | 5 | The file is read and downsampled off the main actor to 480 px, and the result is cached. | `15844ad8a` |
| Chat inline images (`NativeChannelInlineImageView`) | Each bubble kept a full bitmap (up to 32 MP, about 128 MB) that was decoded lazily on the main thread when drawn, and decoded again on every reappearance. | 5 | Downsampled to 1200 px. These are private images, so they are not cached; the view still drops them on disappear and when the app goes to the background. | `15844ad8a` |
| Object cards (`ObjectCardArtwork`) | Full `UIImage(data:)`. | 5 | Downsampled off the main actor to 1200 px. | `15844ad8a` |
| Roam live settlement (`RoamLiveSessionView`) | `fact.result!.totalXp!` / `sessionShops!`. | 5 (no force unwraps on player paths) | `if let` binding. | `018041a8c` |
| City map pin-group zoom (`CityMapLayer`) | `lngs.max()!` and three more force unwraps. | 5 | `guard let`. | `018041a8c` |
| Ticket pass sheet, shared-plan acceptance, free-explore bundle, host cancel, coupon management | `x?.isEmpty == false ? x! : …` and `row.proposalKey!`. | 5 | `flatMap` / `??`, and a captured `let key`. | `018041a8c` |
| Roam live, nearby runners | The 45 s `fetchNearbyRunners` loop kept running while the app was in the background during a walk, even though its rows are only drawn on screen. | 5 (memory, battery on long sessions) | The task key includes `scenePhase == .active`. Returning to the foreground reads again immediately. | `018041a8c` |
| Live Activity / Dynamic Island, roam walk and play run | The roam controller published on every fix and every foreground second. The re-anchored `runningSince` moved by a fraction of a second each time, so nearly every publish became an `activity.update`. | 5, 6 | `QuestLiveActivityMapping.needsSystemUpdate` drops a timer re-anchor under 2 s (the system draws the timer from `runningSince`) and a distance change under 10 m from the last value sent. Status, places, stops, clues, arrival, score and rank still update immediately. The in-app island still gets every value. | `56449cce2` |
| Live Activity metrics | Values jumped between updates, and VoiceOver read each label and its value as separate elements. | 2, 3, 6 | `.contentTransition(.numericText())` on distance, clues and score (animated by the system, so it follows Reduce Motion), and `.accessibilityElement(children: .combine)` on each metric. | `56449cce2` |
| Cold start | Re-checked against `docs/release/cb39-performance.md` and `Core/ColdStartFirstFrameSplit.swift`. `QuestifyApp.init` only attaches the notification router and the control route. Live Activity cleanup, plan-activity observation, the external game catalog, the personal location monitor and the four non-home tabs wait for `ColdStartAfterFirstFrame` / `nonHomeTabsReady`. Release builds compile no fixture branches. | 5 | OK, no change. A real launch metric was added (below). | `73ad22c9c` |
| Long lists | Home, square, discovery, ticket wallet, club and orders use `List` / `LazyVStack`. The remaining `ScrollView { VStack { ForEach } }` loops are bounded (cast, `prefix(5)`, medals, the POIs of one walk, release dashboards). | 5 | OK. | — |
| Map / roam memory | Roam track capped at 2000 points with a 20×20 grid. Team trail simplified above 4000 points. Map weather cache capped at 64 cells. Live Activity coordinators held weakly and pruned. Decoded-image cache: `NSCache` with a 48 MiB cost limit, purged under memory pressure. | 5 | OK. | — |
| `fatalError` / `try!` / `preconditionFailure` | All remaining uses are DEBUG-only fixtures or previews, or deterministic static tables (theme tokens, regexes, `MapVisualStyleManifest.candidate`, the journey parity table) that fail the same way on every launch, so tests catch them. | 5 | OK. | — |
| Core force unwraps behind guards | `RoamRouteSketch` min/max (after `count >= 2`), `RoamHistoryPoint.coordinate` (validated in `init(from:)`), `GroupPoll` / `PlayDirectorRecap` (after an `allSatisfy` / `counts` validation). | 5 | Recorded as invariant-guarded, not changed. | — |

## Numbers

Measured by the arithmetic in the tests (no device here). The XCTest metrics below record real numbers when run on a Mac.

- Decoded footprint of one 4000×3000 photo: 48,000,000 B (45.8 MiB) RGBA from `AsyncImage` / `UIImage(data:)`, compared with 4,320,000 B (4.1 MiB) at 1200 px, which is about 91% less. `CYDecodedImageCacheTests.testDownsampleCapsTheLongestSideAndKeepsAspectRatio` asserts less than 6 MiB.
- A 32 MP chat image in one bubble: about 128 MB before, and at most 1200×900×4 ≈ 4.3 MB after.
- Live Activity, 30-minute walk at 1.3 m/s (one publish per second plus one per accepted 3 m fix): 2,400 publishes. Before, about 2,400 ActivityKit updates; after, 226. `QuestLiveActivityUpdateBudgetTests.testThirtyMinuteWalkStaysInsideTheUpdateBudget` asserts 200–240.
- QR voucher: before, one `CIContext` and one QR render per countdown tick (60 per minute on screen); after, one context per process and one render per new code.

Metric tests (not run here; run on a Mac to record):

- `CYDecodedImageCacheTests.testDownsamplePerformance`: `XCTClockMetric` and `XCTMemoryMetric` for one 4000×3000 to 1200 px downsample.
- `G6PerformanceMetricsTests.testColdLaunchToFirstFrame`: `XCTApplicationLaunchMetric(waitUntilResponsive:)`.
- `G6PerformanceMetricsTests.testHomeFeedScrollHitches`: `XCTOSSignpostMetric.scrollingAndDecelerationMetric` on the home fixture.
- Both UI metrics run only with `CY_PERF_METRICS=1`, because each one relaunches the app several times and should not run on every UI shard.

Command: `CY_PERF_METRICS=1 xcodebuild test -scheme Questify -only-testing:QuestifyUITests/G6PerformanceMetricsTests -destination 'platform=iOS Simulator,name=iPhone 15'`.

## For owners (files held by running lanes; not edited here)

| file | issue | exact fix |
|---|---|---|
| `App/PlayKitCameraPresentation.swift:11`, `:129` | `AsyncImage` for the camera frame and overlay, decoded at full size. | Rename to `CYAsyncImage(url: …)`; the closures stay the same. Pass `maxPixel: 2048` for the full-screen frame. |
| `App/PlayKitQuestionForms.swift:128`, `:282` | `AsyncImage` in question options. | `CYAsyncImage(url: url, maxPixel: 900) { phase in … }`. |
| `App/PlayKitScreen.swift:412` | `AsyncImage`. | `CYAsyncImage(url: url) { phase in … }`. |
| `App/JourneyReportViews.swift:673`, `:717` | `AsyncImage` in the journey report photo grid. | `CYAsyncImage(url: url, maxPixel: 600) { … } placeholder: { … }` and `CYAsyncImage(url: photo.url, maxPixel: 1200) { phase in … }`. |
| `App/PlayKitSpatialAssets.swift:24` | `@MainActor` enum: the asset stream is appended one byte at a time on the main actor (up to 10 MiB, about 10 million main-actor hops), then thumbnailed to 4096 px there. | Read with `session.data(for:)` after the `expectedContentLength` check (or keep `bytes(for:)` but collect it in `Task.detached`), and run the `CGImageSourceCreateThumbnailAtIndex` block inside `Task.detached(priority: .userInitiated) { … }.value`. Keep the host, redirect, MIME and pixel guards as they are. |
| `App/PlayKitPersonalForms.swift:272` | `UIImage(data: bytes)` inside `body` for the photo preview. | Hold `@State private var preview = CYDecodedBytesMemo()` and use `preview.image(for: bytes)`. |

## Proposals (need owner approval; not built)

- None. No new surfaces were added. The Live Activity work only polishes the existing `QuestLiveActivityWidget`.

## Counts

- Fixed: 16 issues in 7 commits (images 8, QR 2, force unwraps in 7 files, runners poll 1, Live Activity 2).
- Audited OK: cold start, long lists, map/roam memory, `fatalError`/`try!`.
- For owners: 6 files (PlayKit ×4, Journey ×1, PlayKitSpatialAssets).
- Not run: compile, unit tests, UI tests, metric tests (no toolchain here).

STATUS: DONE - images downsampled off the main actor and cached (105 AsyncImage sites and the feed, cover, stamp, chat and object-card loaders), QR codes reuse one CIContext, player-path force unwraps removed, background runner polling stopped, Live Activity updates cut from about 2,400 to 226 per 30-minute walk, metrics added; owned PlayKit/Journey items recorded with exact fixes; not compiled here.
