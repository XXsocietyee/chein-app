# Batch drafts 1222: four draft PRs, compile only

- **Branch:** `ui/batch-drafts-1222`. It is **compile only**: never merge it anywhere. These PRs still wait for the owner's review.
- **BASE:** `origin/ui/batch-1222-r2` @ `a4765b4ebd4c3291db94ac47d479c510f129b4c4` (21 reviewed PRs, see `handoff/BATCH-1222-R2.md`).
- **Merge method:** `git merge --no-ff`, in the order below, using each branch head at fetch time (about 09:52 UTC). None of the heads had moved from the 09:43 UTC list.

## Merges

| # | PR | Merged commit | Conflicts | Resolution |
|---|---|---|---|---|
| 1 | #613 `qa/fix-consent-text-1222` | `110f4a935` | `App/UsageConsentGateView.swift` (with #608) | #608 deleted the unreferenced `UsageConsentSignInRequirement`. #613 did not change that struct; it only appends the new `UsageConsentLocationGate` / `UsageConsentLocationWindow` / `UsageConsentLocationSheet` after it. Kept #608's deletion and all of #613's new code. There are no Swift references to `UsageConsentSignInRequirement` left (only docs). |
| 2 | #614 `qa/fix-analytics-1222` | `0955e0407` | `App/PlayerParityBViews.swift` (with #613); `Questify.xcodeproj/project.pbxproj` | PlayerParityBViews: #613 and #614 add the same `guard UsageConsentEnvironment.policy.granted, …` to the `isCurrent` closure of `analyticsEventClient`. Kept it **once**, together with #613's outer guard and both comments. `Tests/ContractChecks/test_location_purpose_text.py` (counts exactly 2 in the block) passes unedited. pbxproj: regenerated with `python3 tools/generate_project.py`, no hand merge. |
| 3 | #615 `qa/fix-signin-profile-1222` | `33e4ea369` | none | The project file merged cleanly, and `generate_project.py` leaves it unchanged. |
| 4 | #625 `ui/pg-audit-screens-1222` | `367a52de0` | `CheinUI/Sources/L02Discover/L02DiscoverData.swift` (with #618) | `L02LivePicture`: #618 (QA-272) added `L02LivePicture.link()` (http → https, `//host`, empty host rejected) and a fallback to the prototype picture when a load **fails**. #625 moved the load onto the shared `CheinRemotePicture`. The result keeps `link()`, loads through `CheinRemotePicture`, shows #625's `CheinPicturePlaceholder` while loading, and keeps QA-272's `CheinPicture(fallback)` on `.failed`. That keeps both the #625 look and the #618 behaviour. `check_plain_async_image.py` passes. |

No PR was left out.

## My fix commits

There are none. Every resolution is inside its merge commit (see the table), so there is nothing to carry back to a PR branch. The two hand resolutions only matter in this combination:

- **#613 × #608:** this only matters when #613 lands on top of #608.
- **#625 × #618:** it only matters on top of #618. When #625 is rebased onto a base that has #618, it needs the same `L02LivePicture` resolution, or it will drop QA-272's failure fallback.

## Checks run on Linux (nothing compiles here)

- **Types #608 deleted:** I took the 165 type names that #608 removes or extends and searched the lines the four PRs add. There are no hits, apart from a generic parameter named `P`. No PR edits a file that #608 deleted.
- **Duplicate definitions:** I checked all 50 types the PRs add. The only names that also exist elsewhere are nested or private helpers (`Harness`, `Key`, `Memory`, `Rig`, `Writer`, `Once`, `Play`, `Loader`). None is a top-level clash.
- **Protocols:** no existing protocol gains a requirement. The only new protocol is `CheinUsageData`, with one live conformer and one test conformer. `L19GamesUsage` (#614) wraps `L19GamesData` and implements all 7 requirements as BASE has them. It is `@MainActor`, matching the `@MainActor` protocol.
- **Enums:** no PR adds a case to an existing enum. #614's switches over `L19CommandOutcome` (4 cases) and `L19PlayScope` (2 cases) are exhaustive against BASE.
- **Initialisers:** the changed inits all add defaulted parameters: `AuthChannelView`, `L01LivePicture(local:url:mode:title:symbol:)`, `L03 picture init(_:title:)`, `locate(recenter:asks:)` and `runSearch(submitted:)`. `L01LiveHomeCard(...)` in #625's `coverMissing` matches BASE's init. `UsageConsentGateDecision.showAtLaunch(…refused:)` has no caller left with the old `declinedThisLaunch:` label.
- **Imports:** new CheinUI imports match `Package.swift`:
  - `CheinRoute` → `CheinDesign`, for `CheinSignInResume`.
  - `L01FrameTests` → `CheinAssets`, added by #625. `PictureStateTests` imports it.
  - App files that use `CheinPaper` import `CheinDesign`.
- **iOS 17:** `scrollEdgeEffectStyle` (#625, `App/UGCSafetyComponents.swift`) sits behind `#available(iOS 26.0, *)`. `@Entry` (`cheinPicturesImmediate`) is already used in CheinUI at BASE. I found no other iOS 18+ API in the added lines.
- **Swift 6 concurrency:** the app has `SWIFT_VERSION = 5.0`, and the CheinUI targets use `.swiftLanguageMode(.v5)`. The new classes are `@MainActor`, like the existing conformers they wrap.
- **Parsing:** all changed `.xcstrings`, `.json`, `.xctestplan`, YAML and `PrivacyInfo.xcprivacy` files parse.
- **Generated files:** `python3 tools/generate_project.py` leaves the tree unchanged. `python3 tools/check_test_shards.py` reports 909 classes, shards 218/230/231/230, 0 errors.
- **Style ratchets:** `check_native_rules.py` and `check_default_styling.py` pass with their baselines, using the flags from `cheinui-compile.yml`. `check_plain_async_image.py` passes, with 0 plain `AsyncImage`. No baseline file was changed.
- **Contract suite** (`tools/ci/contract_ratchet.py 309`):
  - BASE has 316 failing and fails the ratchet already. This branch has 315.
  - This branch adds **no new failure**.
  - One BASE failure now passes: `test_home_city_location_consent…test_card_primes_honestly_with_one_primary_and_a_quiet_not_now`.
  - There is one more skip. It is #614's `test_usage_events_server_contract`, which skips when there is no backend checkout.
- **Tests from the PRs:** `test_location_purpose_text`, `test_check_plain_async_image`, `test_privacy_manifest_contract`, `test_usage_events_server_contract` and `test_wp11_session_location` give 36 passed and 1 skipped.

## Unsure it compiles / worth a look

1. **`L02LivePicture`** (my merge resolution): it uses `CheinRemotePicture`'s generic `placeholder:` init with an `if state == .failed { CheinPicture } else { CheinPicturePlaceholder }` builder. It should type-check (`_ConditionalContent`), but it has never been compiled.
2. **`App/UsageConsentGateView.swift`:** after the #608 deletion, the new `#if canImport(UIKit)` window code (`UIHostingController`, `UIWindow`) relies on the `import UIKit` at the top of the file, which is still there. Low risk.
3. **#614 under `--fixture-world` (DEBUG):** `L19GamesLiveRegistration` returns early for the fixture world before the `L19GamesUsage` wrapper, so fixture runs record no L19 usage. This is behaviour, not a compile issue, and it looks intended.
4. **#615 `L01Login` / `CheinAppRoot`** (phone region) and the batch-1 V1 sweep (#622) both edit these files. They merged cleanly but were not reviewed together on a compiler.
