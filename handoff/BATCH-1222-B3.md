# Batch 1222 B3: 11 reviewed PRs on top of batch 1 + batch 2

- **Branch:** `ui/batch-1222-b3`
- **BASE:** `origin/ui/batch-1222-b2` @ `ad5c255bdf0981a175038acc0884c9fe843bb8ef` (batch 1 + batch 2 + B2 top-up). `origin/ui/batch-1222-b2` had no new commits when this branch was pushed.
- **Method:** `git merge --no-ff` of each reviewed commit, in the order given. Every PR head was still at the listed commit (none had moved on).
- **Not merged or cherry-picked:** `origin/ui/games-b3-ready-1222` (only the two L19 files of its merge `9ae372497` were taken, see #631), `origin/ui/batch-1222` (trial), `origin/ui/batch-drafts-1222`.
- **Never included:** 571 572 605 612 625 632 647 648. Check: `BASE..HEAD` shares no commit with `BASE..<head>` of 571 572 605 612 647 648. Two notes:
  - **#625** shares 9 commits with this branch. All 9 are #626's own commits (`6b980b677` … `dd58c87e6`), which #625 merged into itself. None of #625's own commits (`73c3d5675`, `367a52de0`, `fd15ff074`, `eafd1d639`) are here.
  - **#632** shares 1 commit: `0e1fa8ad3`, its reviewed code commit. It comes in through #655, which is the PR that replaces #632 (see #655's body). #632's bad tip `7ea367cfc` (merged the trial branch by mistake) is **not** here.
- **#613** is handled separately on `ui/batch-1222-b3-613` (its own handoff section is only on that branch).
- **Nothing was compiled.** This container has no Swift toolchain.

## Merges

| PR | Merged commit | Merge commit | Conflicts | Resolution |
|---|---|---|---|---|
| #619 V2 parity L06–L10 | `742763e26` | `797004fbb` | none | |
| #599 O6 | `3999d7f49` | `4a66943a9` | none | BASE already had `d1b812d8f` (signposts); this adds the review commit (map equality, perf workflow dispatch-only). |
| #579 release hygiene | `a0c410242` | `7e51ce906` | none | BASE had `213f6cd25`; this adds the wording commit, which equals BASE's text. |
| #655 QA-290 fixture world | `8f729f96f` | `65c544f02` | none | Carries #632's reviewed `0e1fa8ad3` (see above). |
| #649 MetricKit / attribution | `cafabc389` | `0138983ac` | none | `project.pbxproj` auto-merged; the generator later confirmed it. |
| #616 English texts, block failures | `743ed3acb` | `d56e4b1a0` | none | No CheinDesign change (see "Colours" below). |
| #634 U10 text colours | `1073c1644` | `e3264913a` | none | The only CheinDesign change in the batch: four values in `CheinTokens.swift`, byte-identical to #634. |
| #615 expired sign-in, US phone | `33e4ea369` | `9dfa35ad4` | none | Test plans and `project.pbxproj` auto-merged; the generator later confirmed them. |
| #614 usage events | `0955e0407` | `9d7aac362` | `Questify.xcodeproj/project.pbxproj` | Took ours, then ran `python3 tools/generate_project.py` (adds #614's App/Core sources and tests). The test plans auto-merged; `check_test_shards.py` passes. |
| #626 PERF-1224 | `dd58c87e6` | `9c97b2fa9` | `CheinUI/Sources/CheinApp/CheinAppRoot.swift` (`CheinApp.install`, with #599 in BASE) | Kept BASE's `previewHost`, and #599's `CheinPerf.launchBegan()` as the first line of `install`. It is idempotent (`guard launch == nil, !launchDone`), so it stays before #626's early return. Then come #626's `installedLang` guard and the one-time detached font warm-up. Nothing from either side was dropped. |
| #631 owner games web view | `141e043a7` | `7b307acd5` | `L19Games/L19GameShell.swift`, `L19Games/L19Root.swift` | Took both files from `9ae372497` (games lead's resolution). The only difference from `9ae372497` is #616's English text in `openNav` (`en: "Directions"`), which this batch adds; checked with `git diff 9ae372497 HEAD -- <both files>`. That branch's `OrderDetailView.swift` was not taken. There is one `WKNavigationDelegate` method of each kind per class (`L19GameHapticRelay` in GameShell, `L19GameGuard` in #631's new `L19GameGuard.swift`). |

No PR was left out.

## My fix commits

1. `f9cc97b98` `fix(batch): keep #626's off-main serif warm-up without a CheinDesign change (#626, #634)`. #626 added a public `CheinFontWarmup` enum to `CheinDesign/CheinSerifFace.swift`, but in this batch only #634 may change CheinDesign. That file is back to BASE. `CheinApp.install` now starts the same one-time `static let` registration through the existing public `Font.cheinSerif(12, relativeTo: .body)` (which evaluates `CheinSerifFace.display` → `blackAvailable`) in the same `Task.detached(priority: .userInitiated)`. The behaviour is the same and CheinDesign gets no new API. Row L2 of `handoff/PERF-1224.md` now says so. Result: `git diff BASE HEAD -- CheinUI/Sources/CheinDesign` is only #634's `CheinTokens.swift`.
2. `8de54cf61` `fix(batch): L19GamesUsage forwards #593's play-session members (#614, #593)`. #614 wraps `L19GamesLive` in `L19GamesUsage` (`App/CheinUsageLive.swift`), and it was written before #593 (in BASE) added `l19AccountKey`, `l19RetryPending`, `l19SaveAndExit` and `l19SkipClosed` to `L19GamesData`. All four have protocol-extension defaults, so the wrapper compiled but hid the live versions. The effect in live play would be no account-switch detection, retry always `.unavailable(.notOpen)`, and save-and-exit always `true`. The wrapper now passes all four through to the base (plain forwarding, no usage moments added).

`python3 tools/generate_project.py` left `project.pbxproj` unchanged after the #614 merge commit, so there is no separate project commit.

## Checks run here (Linux), on the final head

| Check | Result |
|---|---|
| `python3 tools/generate_project.py` | no change (4283 native sources, 910 app-unit classes) |
| `python3 tools/check_test_shards.py` | 910 classes in 822 files; 218 / 230 / 232 / 230; 0 errors, 0 warnings |
| `check_native_rules.py CheinUI/Sources App --baseline …native-rules-baseline.json --text` | `ratchet: PASS` |
| `check_default_styling.py CheinUI/Sources App --baseline …default-styling-baseline.json --text` | `ratchet: PASS` |
| `python3 -B tools/check_privacy_manifest.py` | PASS: tracking off, 17 collected types, 3 required-reason categories match source |
| `python3 -B tools/check_info_plist_usage.py` | PASS |
| `python3 -B tools/check_release_excludes.py` | PASS |
| `python3 -B tools/check_release_sample_data.py` | PASS: 103 known findings in 18 files, none new |
| `python3 -B -m unittest tools/tests/test_release_hygiene_checkers.py` | OK |
| `tools/ci/contract_ratchet.py` | ran 6107; 316 failing (255 failures + 61 errors). BASE: ran 6089, 316 failing. The failing sets are identical (`comm -3` empty), so there is no new failure. The workflow `RATCHET` is 309; BASE is already above it on Linux, as noted in B2. |
| `test_owner_games_untouched.py` + `test_city_games_channel.py` | 9 passed |

No baseline file was changed and no check or test was touched.

- **Parsing:** all 156 added or changed files were checked. Every `.json`, `.xcstrings` and `.xctestplan` parses with no duplicate keys, every workflow YAML parses, and `PrivacyInfo.xcprivacy` parses as a plist. `#if` / `#endif` is balanced in every changed Swift file, and there are no conflict markers.
- **Duplicates:** I compared declarations per module (top-level types; members per enclosing type, split by `#if` branch) between BASE and HEAD. No type is duplicated. The member hits are all false positives: protocol requirement + default (`L13OrdersData.ticketAccess`), multi-line `webView(` signatures, private nested test helpers in different files, and two different `AuthChannelView` inits. CheinPageSpec ids: 101 at BASE and 101 at HEAD, with no duplicates; no listed PR adds one. No new string-catalog key is duplicated (`UGCSafety.xcstrings` parses with no duplicates).
- **Protocols / signatures:** `L19GamesData` conformers are `L19GamesLive`, `L19GamesUsage` (fix 2) and two test fakes, which rely on the defaults. `L13OrdersData.ticketAccess` (#655) has a default. #614's test fake builds `L19PlayRead` / `L19PlayStation` with the leading parameters; #593's added parameters are all defaulted. #614's roam hooks use `confirmedPOIIDs`, `confirmedShops`, `settlement?.result?.sessionShops` and `actionConfirmed`, which all exist at HEAD.
- **#608's deleted types:** 176 names (the PR body's list plus every type declaration removed in `f4f1cdf77`), grepped as whole words in the added Swift lines. The only hit is the generic `P`, which is still declared in 7 files and is unrelated. None of the 11 PRs revives a deleted type.
- **Consent gates:**
  - **#614:** every usage moment goes through `AppSession.recordUsage` → `UsageMomentRecorder.record`, whose first line is `guard consented()` with `consented = UsageConsentEnvironment.policy.granted`. `analyticsEventClient`'s `isCurrent` also requires `policy.granted`, so nothing is queued or flushed before the agreement or after it is withdrawn.
  - **#649:** `uploadPendingDiagnostics()` requires `policy.granted`, a signed-in context with a token (member), the route offered on the host, and the server flag `appDiagnostics` (`platformTelemetryFlags`, `.allOff` on any failure). The trigger also requires `session.account != nil`. Batch attribution is empty unless `platformMetrics` is on. No other caller of `MetricKitReporter.shared.upload` exists.
- **Games:** `git diff BASE HEAD -- proto/games` is empty, so Monopoly, Mist (city-fog) and Orienteering are byte-identical. #631 adds only `CheinAssets/assets/vendor/three/*` (offline three.js + licence), `L19GameGuard.swift`, the manifest and its test. The L19 sources have no `L19Monopoly` / `L19CityFog` / `L19Orienteering` / `L19GameModeKit`, so no game is rebuilt natively.
- **OrderDetailView.swift:** unchanged from BASE (`git diff BASE HEAD -- CheinUI/Sources/L13Orders/OrderDetailView.swift` is empty).
- **Public repo:** no keys, tokens, certificates or personal data, and no images added. The only phone-like strings are test placeholders (`13800138000`, `+86 138 0000 0000`, `(415) 555-01xx`) and the only email is `a@example.com` in a test. #619's live-board map centre is a public Shanghai landmark area used as sample route data.

## Colours (#616 vs #634)

#616's tip has no CheinDesign change; its palette values went into #634. Three lane-level token *uses* remain in #616, all described in its PR body:
- `L18Publish/TopicPricingKit` segmented thumb: `textTertiary` → `surface` (owner accepted on 2026-12-22).
- `L01RoamMapScreen` address prompt on the white pill: `CheinPalette.merchant.placeholder`.
- `L02Discover/MapCity` search prompt on glass: `textSecondary`.

They don't conflict with #634's token values, so I left them in. #634's values are the ones in CheinDesign.

## Not sure it compiles / worth a look

- **Nothing was compiled.** Treat the first macOS compile as the real check.
- **#626 concurrency (new, never compiled):**
  - `HTTPGetCoalescer` is an actor. `response(for:)` installs the continuation inside `withCheckedThrowingContinuation` on the actor, and the `onCancel` hops back with `Task { await self.leave(...) }`. The ordering argument in its comment holds, because a cancel before installation runs `leave` after the install job.
  - `aroundWrite` uses `isolation: isolated (any Actor)? = #isolation` (SE-0420). That needs a Swift 6 compiler, even in Swift 5 language mode. The runner is `macos-26`, so this should be fine, but the SwiftPM `Package.swift` for QuestifyCore says tools 5.9.
  - `URLSessionTransport.sendWithHeaders` passes a `@Sendable` closure that captures the non-Sendable `URLSessionTransport`. App/Core are `SWIFT_VERSION = 5.0` with no strict-concurrency setting, so expect at most a warning.
  - `CheinImagePipeline` is `@unchecked Sendable` with an `NSLock` (`NSLock.withLock`, iOS 16+). `Task.detached` captures a `CGImageSource`, which is non-Sendable; that gives a warning in v5 mode.
  - `ResumeOnce` handles cancel-before-install by storing `pending`.
  - `CheinAsyncImage` uses `.onGeometryChange(for:of:action:)`, which is back-deployed and already used in BASE (`CheinFormKit`, `CheinPresentation`, `L01Roam`).
- **Fix 1:** `Task.detached { _ = Font.cheinSerif(12, relativeTo: .body) }` creates a `Font` off the main actor. `Font` is Sendable, and `Font.custom(_:size:relativeTo:)` evaluates its name argument at once, so the registration runs in that task. If a reviewer prefers #626's original `CheinFontWarmup`, that needs an explicit CheinDesign exception for #626.
- **Fix 2:** `L19GamesUsage` now forwards `l19SkipClosed`, but `L19GamesLive` itself does not implement it (it uses the default `.unavailable(.notOpen)`), so behaviour there is unchanged.
- **#634:** `PaletteContrastTests.swift` does `import CheinDesign` in `CheinRouteTests`, which declares only `CheinRoute` (it depends on CheinDesign transitively). #634's body flags this. If the compiler rejects it, add `"CheinDesign"` to that test target in `CheinUI/Package.swift`. I did not change `Package.swift`.
- **#626 + #599 `install`:** `launchBegan()` now runs on every `CheinAppRoot.init`. That is harmless (it guards itself), but after the first install the rest of `install` returns early for the same language. A language switch re-installs the routes as before.
- **#615, #649 and #655** merged without conflicts but were written on older bases. Their new tests (`ExpiredSessionCooperationTests`, `MetricKitDiagnosticsUploadTests`, `L13TicketAccessTests`, fixture-page tests) have only been read here, never run.
- **#579's `check_release_sample_data.py`** still reports baselines that could be lowered. They were left as they are; lowering them is for #579's author.

## #613 (this branch only: `ui/batch-1222-b3-613`)

- **Base:** the pushed `ui/batch-1222-b3` head `6fcdbb980abe7a6852fa700902e038c98d8c2d01`.
- **Merged:** #613 @ `110f4a935`, merge commit `457aec648`. Another lead reads this merge before it can land.
- `origin/ui/batch-drafts-1222` merge `ebfd181d7` was read for the PlayerParityBViews resolution and was not cherry-picked.

### Conflicts

| File | With | Resolution |
|---|---|---|
| `App/TeamTrailForegroundRecorder.swift` | #592 | #613's agreement check is inside #592's `static var access`: `guard UsageConsentLocationGate.allows else { return .notDetermined }`, then #592's `LocationAccess.make(...)` unchanged. `isAuthorized` stays #592's `access.isGranted`, so the recorder and `TeamTrailModel` (`access: { TeamTrailForegroundRecorder.access }`) both see it. Without the agreement nothing starts, and a running share ends through #592's `endReason` (not granted). `.notDetermined` matches #613's other providers ("not asked" until agreement). #613's `didUpdateLocations` guard auto-merged. |
| `App/PlayerParityBViews.swift` | #614 | The agreement is asked once. The `policy.granted` guard in `analyticsEventClient`'s `isCurrent` closure appears once (#614's comment), plus #613's outer guard, as in `ebfd181d7`. `test_location_purpose_text.py` counts exactly two and passes. |
| `App/UsageConsentGateView.swift` | #608 (BASE) | #608 deleted `UsageConsentSignInRequirement` (it is in #608's list). #613 only carried it as unchanged context, so it stays deleted. #613's new `UsageConsentLocationGate`, `UsageConsentLocationWindow` and `UsageConsentLocationSheet` are kept. The launch gate's `refused` handling auto-merged. No code references `UsageConsentSignInRequirement` (only old docs). |
| `App/MetricKitReporter.swift` | #649 | #649 replaced `flush()` with `upload(_:)`, which `uploadPendingDiagnostics` calls after its own agreement + member + flag checks. #613's guard now sits inside `upload`'s queue block: `guard !self.flushing, UsageConsentEnvironment.policy.granted else { return }`. `UsageConsentEnvironment.policy` is not actor-isolated (it reads UserDefaults), so reading it on the reporter's queue is fine. |

### My fix commits on this branch

1. `4e39d5907` `fix(batch): walk kit's distance path waits for the usage agreement (#613, #628)`. `KitDistance` in `CheinUI/Sources/L20Play/KitNative.swift` was re-added by #628 (BASE) after #613 branched. It creates a `CLLocationManager`, asks for When-In-Use and starts updates without the agreement. #613's `test_every_location_read_waits_for_the_agreement` failed on that file. CheinUI cannot see App's gate, so:
   - L20Play gets a `@MainActor public enum L20LocationAgreement { static var ensure: @MainActor () async -> Bool = { true } }`. The default is for CheinHost, previews and package tests.
   - `L20PlayLiveRegistration.register` sets it to `UsageConsentLocationGate.ensure()`.
   - `KitDistance.start()` awaits it before creating the manager. A refusal leaves the kit as it was (the next tap asks again), and `stop()` cancels a pending start.
   - **Note:** the test checks for the text `UsageConsentLocationGate.` in the file. In a CheinUI file it can only appear in the doc comment that names what the app sets. The real gate is the hook.
2. `496437dab` `fix(batch): #613's diagnostics check reads #649's upload(_:) (#613, #649)`. `test_diagnostics_and_analytics_wait_for_the_agreement` split on `private func flush()`, which #649 removed. It now reads `func upload(_ upload: Upload)`. The assertion (`UsageConsentEnvironment.policy.granted` in that body) is unchanged.

### Checks on this branch

| Check | Result |
|---|---|
| `generate_project.py` | no change (#613 adds no App/Core source) |
| `check_test_shards.py` | 910 classes, 0 errors, 0 warnings |
| native-rules / default-styling with baselines | both `ratchet: PASS` |
| `check_privacy_manifest.py`, `check_info_plist_usage.py`, `check_release_excludes.py`, `check_release_sample_data.py` | all PASS (`NSLocationWhenInUse` text changed by #613 in `Config/Base.xcconfig` + `InfoPlist.xcstrings`) |
| `test_release_hygiene_checkers.py` | OK |
| `test_location_purpose_text.py`, `test_wp11_session_location.py`, `test_o9_location_privacy.py`, `test_owner_games_untouched.py`, `test_city_games_channel.py` | all pass |
| contract ratchet | ran 6116; 315 failing. That is the 316 of `ui/batch-1222-b3` minus `test_home_city_location_consent…test_card_primes_honestly_with_one_primary_and_a_quiet_not_now`, which #613 fixes. No new failure (after the two fixes; on the bare merge commit there were exactly the two failures they fix). |

- **Parsing:** the 41 changed files parse (`.xcstrings` with no duplicate keys), and `#if` is balanced.
- **Duplicates:** no new duplicate type or member compared with `ui/batch-1222-b3`. No #608 type in the added lines (`UsageConsentSignInRequirement` stays deleted).
- **APIs that #613 uses:** `SessionLocationHoldLedger.activePurposes` / `revoke(_ purpose:)`, `CYPermissionSystemPrompt.notePrimed`, `RegionalLaunchConfiguration.market`, `cySheet(isPresented:onDismiss:content:)`, `UsageConsentGateDecision.showAtLaunch(granted:signedIn:refused:)`, and `L15SettingsData.privacyConsentGranted` / `privacyDecline()` (`CheinDataL15SettingsLive`). All exist here.
- **Consent:** #614 and #649 are still gated as on `ui/batch-1222-b3`. #613 adds the agreement to diagnostics (`upload`), analytics (outer guard) and every location read.
- **Games:** `proto/games` is untouched.

### Worth a look

- **Fix 1 is a new seam** in L20Play, made by the batch builder: a public static closure on a `@MainActor` enum, set once at registration. The walk kit's distance path can now show the usage agreement on the tap that starts it (and on the automatic fallback right after Motion & Fitness is refused at its prompt, which follows the same tap).
- **TeamTrail `.notDetermined` without the agreement:** `PlayerGapViews` shows its not-authorized state (`!TeamTrailForegroundRecorder.isAuthorized`) until the person agrees, the same as #613's own `isAuthorized` did.
- **`App/MetricKitReporter.swift`:** two gates now, `uploadPendingDiagnostics` (main actor) and `upload` (queue). A withdrawal between them keeps the buffer on disk.
