# Batch 1222 B2 top-up: #568 (newer), #592, #630, #579

- **Branch:** `ui/batch-1222-b2`
- **BASE:** `origin/ui/batch-1222-b2` @ `0a94590649eef1c68b3bdf7f72031465eeb17c6a` (B2 builder's handoff commit; contains `origin/ui/batch-1222-r2` @ `a4765b4eb`).
- **Method:** `git merge --no-ff` of each reviewed commit, in the order given. Nothing was merged or cherry-picked from `origin/ui/batch-1222` (trial); only its handoff was read.
- **Never included:** 571 572 605 612 613 614 615 616 625 626. Check: `BASE..HEAD` (12 commits) shares no commit with `BASE..<head>` of those 10 branches (119 commits).
- **Nothing was compiled.** This container has no Swift toolchain.

## Merges

| PR | Merged commit | Conflicts | Resolution |
|---|---|---|---|
| #568 SC3 (newer) | `aa44e2bdc` | `L13Orders/OrderDetailView.swift` (with #607, as resolved in BASE) | `invoiceMode`: BASE's live branch (`order.invoice ?? .can`, `nil` while refunding) already gives #568's new live rule, so #568's new `if session.data != nil` line below it is unreachable and was dropped. `statusKnown` became `session.data == nil \|\| order.invoice != nil`: #568's extra `live == "invoice-ing"/"invoice-blocked"` terms would claim a status on a live order, but in live those seeds are ignored by `invoiceMode`. Result: a paid live order keeps 申请发票 · 去申请 (`first: !statusKnown`) and claims no invoice status; sample rows stay preview-only. |
| #592 O9 | `8dbee42be` | `App/PlayerGapViews.swift` TeamTrailSection tick guard (with #593) | Guard is `!Task.isCancelled, !left, trail.wantsTick, !trail.needsConsent, scenePhase == .active`: #592's `wantsTick` with no `isAuthorized` check (revoke/expiry reach `tick`) plus #593's `!left`. #592's `stopSharing(.permissionRevoked)` on return from Settings and #593's `.cheinTeamLeft` stop (`recorder.stop()` + `finish()`) are both kept (both auto-merged). |
| #630 city games TestFlight | `286e47a99` | `L19Games/L19Root.swift` monopoly / city-fog / orienteering (with #593) | Took #593's `recover-web` branch, then `model.cityGameAllowed` on that branch only: `if model.state == L19Recovery.web.rawValue { L19PlayRecoveryView(recovery: .web) } else if model.cityGameAllowed { L19GameShell() } else { CheinUnavailable … }`. `play-session` keeps `localGameAllowed` (and `livePlayGated` / local scoring still use it). `test_city_games_channel.py`: 7 passed. |
| #579 release hygiene | `213f6cd25` | `Core/AppStoreSubmissionReadinessAudit.swift` (with #607) | Same `release-sample-ok` opt-out on the `"lorem ipsum"` token, different wording. Kept BASE's (#607) wording, which is exactly what #579's newer head `a0c410242` ("Match #607's opt-out wording") switches to. **The branch has moved on to `a0c410242`; only `213f6cd25` is merged**, and the result is the same text. |

No PR was left out.

## My fix commits

1. `fix(batch): keep L15 address-edit form samples DEBUG-only (#568, #579)`. #568 (already in BASE) fills a sample phone `138 0000 8001` in `AddressScreens.swift` `seed()` for the `f-*` prototype states. It was runtime-gated (`CheinData.showsSample` is always false in Release), but the literal compiled into Release, and #579's `check_release_sample_data.py` rejects it (baseline 0). The `f-*` fill is now inside `#if DEBUG`; in Release the `guard sample` returned anyway, so behaviour is unchanged.
2. `fix(batch): regenerate project.pbxproj for Core/LocationPrivacyControl.swift (#592)`. Generator output only. After it, `tools/generate_project.py` leaves the project unchanged.

Conflict resolutions are in the four merge commits (see their messages).

## #579 release hygiene scripts (as `ios-ci.yml` `release-hygiene` runs them)

| Command | Before fix 1 | Final |
|---|---|---|
| `python3 -B tools/check_privacy_manifest.py` | PASS: tracking off, 17 collected types, 3 required-reason categories match source | same |
| `python3 -B tools/check_info_plist_usage.py` | PASS: NSCamera, NSLocationWhenInUse, NSMicrophone, NSMotion, NSPhotoLibraryAdd each used, specific and localised en + zh-Hans; no ATS exceptions | same |
| `python3 -B tools/check_release_excludes.py` | PASS: no DEBUG fixture, test-host switch or CheinHost-only code in Release source projection | same |
| `python3 -B tools/check_release_sample_data.py` | **FAIL**: `CheinUI/Sources/L15Account/AddressScreens.swift: 1 phone finding(s), baseline allows 0` (`:557: 138 0000 8001`) | PASS: 103 known finding(s) in 18 file(s), none new |
| `python3 -B -m unittest tools/tests/test_release_hygiene_checkers.py` | FAILED (1): `test_repository_matches_baseline`, same finding | OK, 15 tests |

The `--skip-source --product …Questify.app` calls in `native-ios.yml` need a macOS Release build and were not run here.

Findings worth knowing:
- The one real finding was the sample phone above (fixed). No new privacy-declaration or usage-string problem; #592's new location paths are covered by the existing NSLocationWhenInUse string.
- `check_release_sample_data.py` reports its baseline **could be lowered** for 19 entries (e.g. `L11Checkout/Fixtures.swift` phone 3 → 0, `L15Account/AccountSupport.swift` phone 3 → 0, `L17Topics/MyTemplates.swift` container 3 → 0). I left `tools/release_sample_data_baseline.json` as #579 wrote it; lowering is a follow-up for #579's author (`--write`).
- #592 adds `TeamShareLatencyFixture` and `SplitMix64` as public types in `Core/LocationPrivacyControl.swift`, compiled in Release. They are a deterministic test harness (no shown data) and pass #579's gates, but they are not `#if DEBUG`.

## Checks run here (Linux)

- **#608's deleted types:** 176 names (PR body list plus every type declaration removed in `f4f1cdf77`), `git grep -w` over `*.swift`, `*.py`, `*.yml` on BASE and HEAD. Only two new hits, both unrelated generic names: `P` in `tools/tests/test_release_hygiene_checkers.py` (#579 test text) and `Phase` (nested `TeamAreaShareSession.Phase`, #592). None of the 4 PRs touches a deleted file.
- **Duplicates:** no new duplicate top-level type per module compared with BASE. In changed Swift files, the only repeated `func` names (`load`, `liveLoad`, `make`, a test `send`) have the same counts as BASE or sit in different types.
- **Signatures:** `TeamTrailModel.init(service:activityID:ttl:now:access:)` (all new params defaulted); the only caller (`PlayerGapViews`) passes `access:`. `finish(_ reason: = .runEnded)` keeps the `finish()` callers. `TeamTrailModel` members used by the merged view (`wantsTick`, `canRun`, `stopSharing`, `purgeGeneration`) exist. `AccountRow` / `AccountGroup(rise:)` / `AccountSectionTitle` / `hub.go(_:)` match #630's `AboutScreen` use; `L15Account` already depends on `CheinRoute` (`CheinCityGames`).
- **Concurrency / API level:** `L03RoamLiveLive.promptGate` is a static var on a `@MainActor` class; App/Core are Swift 5 mode (`SWIFT_VERSION = 5.0`), CheinUI targets `.v5`. No post-iOS-17 API in the added lines; `UIApplication.open(_:) async` is iOS 10+.
- **Parsing:** `ios-ci.yml`, `native-ios.yml` (YAML), `Resources/Localizable.xcstrings` and `tools/release_sample_data_baseline.json` parse, with no duplicate keys.
- `python3 tools/generate_project.py`: up to date after fix 2. `python3 tools/check_test_shards.py`: 906 classes, 0 errors, 0 warnings.
- `check_native_rules.py` and `check_default_styling.py` on `CheinUI/Sources App` with the baselines and `--text`, as in `cheinui-compile.yml`: both `ratchet: PASS`. No baseline file changed.
- **Contract suite** (`tools/ci/contract_ratchet.py`): 316 failing on `ui/batch-1222-r2` and 316 on this branch, the identical set (checked again after the fix commits). `test_o9_location_privacy.py` and `test_city_games_channel.py`: 15 passed.
- **Games:** `git diff BASE HEAD` touches nothing under `proto/games` and no Monopoly / Mist / Orienteering file; no native game rebuild (#630 only changes the gate that opens `L19GameShell`).
- **CheinDesign:** `git diff BASE HEAD -- CheinUI/Sources/CheinDesign` is empty.
- **Public repo:** no keys, certificates, personal data or location data in the added lines; no images added.

## Not sure it compiles / worth a look

- **`OrderDetailView.swift`:** third hand-touch of `invoiceMode` / `statusKnown`. `kv(..., first: !statusKnown)` relies on `kv` having a `first:` parameter (it is used that way elsewhere in the same file).
- **`AddressScreens.swift` fix:** `#if DEBUG` / `#endif` inside a function body around `guard … else { return }` and an `if/else`; in Release the `f-*` branch is empty and falls through to the end of `seed()` (no sample filled, same as before).
- **#592 `PlayerGapViews` + #593:** with `!left`, a revoke still pending when the player leaves is not retried by the tick; leaving calls `finish()`, which itself revokes (`revoke()` → `serverStop()`), once.
- **#630:** `AboutScreen` uses switch expressions with implicit returns (Swift 5.9+). `QUESTIFY_CITY_GAMES_PREVIEW[config=Debug] = YES` means Debug builds signed in open the games.
- **#579 `native-ios.yml`:** the new `check_release_excludes.py --product` step runs only on macOS after a Release build; first real run will be the compile.
