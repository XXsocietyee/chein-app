# Batch 1222 B2: 8 reviewed PRs on top of batch 1

- **Branch:** `ui/batch-1222-b2`
- **BASE:** `origin/ui/batch-1222-r2` @ `a4765b4ebd4c3291db94ac47d479c510f129b4c4`. This is batch 1 (21 PRs), plus #627 and #629, which the batch-1 builder merged after writing its handoff.
- **Method:** `git merge --no-ff` of each reviewed commit, in the order given. Nothing was taken from `origin/ui/batch-1222` (the trial). Its notes and its fix commit `4420132dd` were read and redone by hand where they apply.
- **Never included:** 571 572 579 592 605 612 613 614 615 616 625 626. Check: `BASE..HEAD` (37 commits) shares no commit with `BASE..<head>` of those 12 branches (122 commits).
- **Nothing was compiled.** This container has no Swift toolchain.

## Merges

| PR | Merged commit | Conflicts | Resolution |
|---|---|---|---|
| #574 O1 | `353fdfdbf` | none | BASE already had the older reviewed `a92ea53fc`. This adds the review-note commit (`resetStartPrefetch` on account change). |
| #568 SC3 | `a7fd0d686` | `L17Topics/Topics.swift`, `L13Orders/OrderDetailView.swift` | **Topics:** BASE's `L17Commit` (preview-1220) against #568's button. Kept #568's `CheinCapsuleButton(isLoading:)` with `.disabled(!ready \|\| checking)`, and added #604's `.accessibilityIdentifier("topic.prep.start")`, which `JourneyUITests` and maestro journey 02 use. **OrderDetailView** (with #607): kept #568's layout with #607's live rules. The consent block shows only when `session.data == nil`. In `invoiceMode`, live returns `order.invoice ?? .can` (去申请 → `invoice-apply` with the real order id), and `nil` while refunding. #568's `sampleRows` keeps the sample invoice number and the i1/i2/i5 rows preview-only. #568's own newer rule (live with no server status → no section) would have dropped #607's live 申请开票, so #607's rule wins in live. The result matches the trial's resolution apart from #568's newer `sampleRows`. `ClubDetail.swift` merged cleanly and still uses `L08PostAuthor.showsFollowBadge(post, live:)`. Head `aa44e2bdc` was **not** taken. |
| #565 GP-C | `5f151a248` | none | |
| #587 O4 | `dfa3f3a8f` | `L20Play/Kits.swift` CompassKit (with #606) | Kept #587's label, `accessibilityValue(reading)`, adjustable dial and 向左转/向右转 buttons. #606's English is covered by the bilingual `reading`. Removed the duplicate `@Environment(\.cheinLang) lang` that the auto-merge produced. The struct is the same as the trial's. |
| #628 O4b | `da62fd3f3` | none | Stacked on #587. |
| #589 O10 | `20c645538` | none | |
| #593 O5 | `3d48b111d` | `L19Games/L19GamesData.swift` (with #580), `L19Games/L19GameShell.swift` (with #599), `L19Games/Catalog.swift` (with #565) | **GamesData:** `L19PlayRead` keeps both sides: `rollSeed`, then `retryAllowed` and `contentVersion`. All init params are defaulted, and the single live caller (`App/CheinDataL19GamesLive.swift`) and the tests match. **GameShell:** `.cheinFrameMeter(.web)` goes before #593's `.id(... webReloadTick)`. Relay properties from both sides are kept. Duplicate delegate methods are fixed in the next commit. **Catalog:** new vs the trial. Kept #565's trimmed state lists for the embedded monopoly / city-fog / orienteering and added #593's `recover-web` to each. #593's test `everyRecoveryScreenIsAHostState` requires it, and `L19Stage` routes it to `L19PlayRecoveryView(.web)`. |
| #629 core pricing | `7b88c13ab` | — | Already in BASE (batch 1 merged it), so `git merge` reported "Already up to date" and made no commit. |

No PR was left out.

## My fix commits

- `fix(batch): one set of WKNavigationDelegate methods in L19GameHapticRelay (#593, #599)`. Both PRs added `webView(_:didFinish:)`, `didFail` and `didFailProvisionalNavigation` to the same class. There is now one set: each method ends #599's `started` perf interval and runs #593's failure report. This redoes the trial's `4420132dd`.

No project-file commit was needed: `tools/generate_project.py` leaves `project.pbxproj` unchanged, because none of the 8 PRs adds App/Core sources.

## Checks run here (Linux)

- **#608's deleted types:** I took 176 names (the PR body's list plus every type declaration removed in `f4f1cdf77`) and ran `git grep -w` on each across `*.swift`, `*.py`, `*.yml`, `*.json` and `*.txt`, on BASE and on HEAD. The only new hits are the generic nested names `Kind`, `Merchant` and `Phase` in #589's `L09DirectorDesk.swift` and in `OfficialDetailView.swift`, and they are unrelated types. None of the 8 PRs touches a file #608 deleted, and no fix sits in a deleted view.
- **Duplicates:** compared with BASE, there are no new duplicate type names per module. There are no new duplicate members in changed files, apart from protocol + default-extension pairs and `#if os(iOS)` / `#elseif os(macOS)` twins. CheinPageSpec ids are the same as BASE (239; the pre-existing duplicates are `official-inbox`, `official-mine` and `official-organizer`), and no spec has duplicate states. There are no duplicate keys in changed dictionary literals; the L20 English tables merge by assignment.
- **Enums:** the new cases `L13CouponCodePhase.revoked`, `L13Consent.failed`, `L17Presented.guests` and `L19Refusal.cameraOff/modelUnavailable/placeClosed` are handled in every switch found (`CouponViews`, `OrderDetailView`, `L17Topics` Session and Sheets, `L19LivePlayGate`). The App-side switches map *from* other enums.
- **Protocols:** the new requirements are `L13OrdersData.setEventMessages` and `L19GamesData.l19AccountKey/l19RetryPending/l19SaveAndExit/l19SkipClosed`. All of them have default implementations. The conformers are `L13OrdersLive`, `L13OrdersFixtureData`, `L13FixtureOrders` (#618 wrapper), `L19GamesLive` and the test fake.
- **#592 (not in batch):** none of the identifiers #592 adds is used in this tree.
- **iOS 17 / imports:** no post-iOS-17 SwiftUI API in the added CheinUI lines. The new UIKit / CoreLocation / AVFoundation uses are under `#if os(iOS)` or `canImport(UIKit)`, and the compile is iOS Simulator only.
- **Parsing:** the only changed non-Swift data file is `.github/workflows/host-parity-shots.yml`, and it parses. No `.json` or `.xcstrings` file changed.
- `python3 tools/generate_project.py`: no change. `python3 tools/check_test_shards.py`: 0 errors, 0 warnings.
- `check_native_rules.py` and `check_default_styling.py` on `CheinUI/Sources App`, with the baselines as in `cheinui-compile.yml`: both **PASS**. No baseline file changed.
- **Contract suite** (`Tests/ContractChecks`): 316 failing on BASE and 316 on this branch, the identical set. Note that the workflow's `RATCHET` is 309, so BASE is already above it on Linux.
- **Games:** all 90 files under `proto/games` (Monopoly `monopoly.html`, Mist `mist.html`, Orienteering `world/`) have the same blob SHAs as at `5f151a248`. No native rebuild: the L19 sources have no `L19Monopoly` / `L19CityFog` / `L19Orienteering` / `L19GameModeKit`, and `L19Stage` routes the three pages to `L19GameShell` (or to the `recover-web` screen).
- **CheinDesign:** `git diff BASE HEAD -- CheinUI/Sources/CheinDesign` is empty.
- **Public repo:** the added lines contain no keys, tokens, certificates or personal data, and no binary or image files were added. The only email is the sample company invoice address `finance@chein.cn` in #568's L14 prototype state. The only phone number is the sample `138 0000 8001`.

## Not sure it compiles / worth a look

- **Nothing was compiled.** Treat the first macOS compile as the real check.
- **`OrderDetailView.swift` `invoiceMode`:** this is hand-combined logic, a live branch placed first. In live, #568's seeded `invoice-ing` / `invoice-blocked` states are ignored, as they were in the trial.
- **`L19GameShell.swift`:** a hand-merged delegate. `CheinPerfInterval.end(record:)` is called from the `@MainActor` relay, as in #599. The macOS `L19WebBox` twin does not set `started`; it is an optional, so this is harmless.
- **Sample data:** #568 adds sample rows to the lane's prototype-sample files `L13Orders/Fixtures.swift` and `L12Passes/Previews.swift`. These files were already not `#if DEBUG` at BASE; the CheinHost and preview path uses them when `session.data == nil`. No `#if DEBUG` was removed, and #568's review commit keeps sample data out of live screens. If the review lead reads "DEBUG only" to cover these existing lane fixture files, they were already outside it at BASE.
- **#593 without #592:** #593's `TeamTrailSection` leaves location-revoke handling to #592 (commit `5a325b9aa`). Without #592, a revoke still only stops ticks through `TeamTrailForegroundRecorder.isAuthorized`; there is no immediate `stopSharing(.permissionRevoked)`. This is a behaviour gap, not a compile issue.
- **#628:** its PR body says "merge only after #585 is approved". #585 (proto review-o4-access) is still open. The batch instructions clear #628, so it is in, but the owner decision is still pending.
- **#565:** a `L20Play` Poi / Explore parity change based on an older preview-1220. It merged cleanly with #606 and #621, but nobody has looked at it side by side with them.
