# Batch 1222 R2: 21 reviewed PRs on one branch

- **Branch:** `ui/batch-1222-r2`
- **BASE:** `origin/ui/preview-1220` @ `afc0a425ba11fe8f45f1647671d9860240ba721e`
- **Merge method:** `git merge --no-ff`, in the order below, using the reviewed commit for each PR.
- **Trial batch:** `origin/ui/batch-1222` does not exist on the remote, so there were no hints to reuse and nothing was taken from it.
- **Held PRs:** none of 565 568 571 572 579 587 589 592 593 605 612 613 614 615 616 625 626 is included. Before merging, I checked that no reviewed commit's history (`BASE..commit`) shares a commit with the held branches (147 commits). The overlap is zero.

## Merges

| # | PR | Merged commit | Conflicts | Resolution |
|---|---|---|---|---|
| 1 | #574 O1 roam start prefetch | `a92ea53fc` | none | The branch has moved on to `353fdfdbf` ("drop the warm roam-start route list when the account changes (review note)"). That commit is **not** included, because only `a92ea53fc` was reviewed. |
| 2 | #575 O3 my runs dedupe | `8fda46a81` | none | |
| 3 | #580 O2 story-game rules | `627981bc8` | none | |
| 4 | #591 O8 trading/social safety | `727a2eaf0` | none | |
| 5 | #599 O6 performance | `d1b812d8f` | none | |
| 6 | #600 K2 contract fixes | `14cd779a8` | none | |
| 7 | #601 QA F9 | `4c4f78d55` | none | |
| 8 | #602 F11 DEBUG fixture world | `d166e6fd5` | none | |
| 9 | #604 T1 journey suite | `8f5f0f228` | none | |
| 10 | #609 S2 role audit | `7ea886fd5` | none | |
| 11 | #606 S1 English strings | `bc1325d3a` | `Questify.xcodeproj/project.pbxproj` (with #604); `.github/workflows/host-parity-shots.yml` (with #609) | pbxproj: regenerated with `python3 tools/generate_project.py`, no hand merge. Workflow: kept both lines, light appearance → `-light` (#609) and `lang=en` → `-en` (#606). YAML parses. |
| 12 | #610 AgePolicy | `8ecb9a835` | none | |
| 13 | #618 R16 fixes + DEBUG entry | `e4d949d82` | none | |
| 14 | #619 V2 L06–L10 sweep | `dde226e54` | none | |
| 15 | #622 V1 L01–L05 sweep | `89f60b057` | none | |
| 16 | #620 V3 L11–L16 sweep | `1f78df77e` | none | |
| 17 | #621 V4 L17–L21 sweep | `6c05af2c2` | none | |
| 18 | #623 X5 QA-244 / QA-256 | `09af6d25b` | none | |
| 19 | #624 T2 units | `946aa830f` | none | |
| 20 | #607 F10 no invented data | `3d5c20ea0` | `CheinUI/Sources/L08Clubs/ClubDetail.swift` (with #618) | Same behaviour on both sides. Kept #618's `L08PostAuthor.showsFollowBadge(post, live: live != nil)` (= `!post.mine && !live`) and #607's explanatory comment. |
| 21 | #608 L2 legacy delete | `f4f1cdf77` | none | |

No PR was left out.

## My fix commits

1. `fix(batch): regenerate project.pbxproj for files added by #610 and #618 (#610, #618)`
   - Four new sources were missing from the generated project: `App/CheinAgeGateLive.swift` and `Core/AgePolicy.swift` (#610), and `App/CheinDataL13OrdersFixture.swift` and `Core/CheinDebugPageLink.swift` (#618).
   - The commit is generator output only. CI regenerates the project too.
2. `fix(batch): keep #618 fixture tickets over #602 orders fixture under --fixture-world (#602, #618)`
   - The problem: #602's `CheinDataFixtureWorldRegistration.install()` runs after `L13OrdersLiveRegistration`. It re-registered `L13OrdersData` with `L13OrdersFixtureData`, which silently replaced #618's `L13FixtureOrders`. As a result the k1–k3 tickets were missing from 票夹, and so was the QA-290 ticket → 开始游戏 path.
   - The fix: when `L19FixtureWorld.active`, the orders fixture is now wrapped in `L13FixtureOrders`.
   - It is DEBUG only, in `App/CheinDataFixtureWorld.swift`, plus `import L19Games`.

## Checks run on Linux

- **#608's 156 deleted types:** I searched for each name with `git grep -w` across all Swift, tools, Tests and `.github`. There are 0 hits outside docs and handoff notes. Three names still appear in the historical ledger `tools/current_ci_manifest.json`, which also names them at BASE and is not compiled. The only file deleted is `App/BundleMerchantStallView.swift`. No other PR edited a file whose content #608 removed, because every merge was clean.
- **QuestifyApp.swift / NativeSessionLinkIntake.swift (#604, #610, #618, #608):** every symbol they use exists:
  - `DebugOpenURLLaunchArgument(openPage:)`, `DebugOpenPageLaunchArgument` and `DebugPageEntry`
  - `CheinAgeGateLive.install`, `CheinPreviewLaunch` / `CheinPreviewLaunchRoot` (DEBUG) and `CheinBlocked.shared.replace`
  - `CheinDebugPageLink` and `L19FixtureWorld`

  `RewardMomentsRootHost` and `CYGlobalDynamicIslandToastHost` were removed, and nothing references them any more.
- **Duplicate top-level types per module:** there are no new duplicates compared with BASE. I also checked declarations that two PRs added to the same module (`install`, `run`, `tickets`, `body`, test helpers). They are all in different types.
- **Enum cases:** `L13EntryCode.alreadyUsed` (#591) is handled in every switch (`TicketViews.swift` ×2 and `CheinDataL13OrdersLive`). `L16ReportRoute.member` is handled.
- **CheinPageSpec ids:** no duplicates, and no Catalog changes.
- **Initialisers:** `L16Screen(memberID:)` and `CheinSessionDestination(path:content:)` match their callers.
- **Imports:** every new import between CheinUI modules matches `Package.swift` dependencies.
- **Newer APIs:** `AgeRangeService` is behind `canImport(DeclaredAgeRange)` and `#available(iOS 26)`. `onGeometryChange` was already in use at BASE.
- **DEBUG-only fixture types:** none is referenced outside `#if DEBUG` in non-test sources. I scanned with a script that tracks `#if` nesting.
- **Two reviewers** (read-only sub-agents) went through the ~40 files that two or more PRs touched, line by line. The only issue they found is fix 2 above.
- **Parsing:** every changed `.json` / `.xcstrings` parses, with no duplicate keys in `Localizable.xcstrings`. Every changed workflow and Maestro YAML parses.
- **Project and shards:** after the fix commit, `tools/generate_project.py` leaves the project unchanged, and `tools/check_test_shards.py` reports 0 errors.
- **Ratchets:** `check_native_rules.py` and `check_default_styling.py` both PASS on `CheinUI/Sources App` with the workflow's baselines. No baseline count went up; only `files_scanned` changed, which is not a ratchet count.
- **Protected areas:** compared with BASE, there are no changes under `CheinUI/Sources/CheinDesign` or `proto/games`, and no native rebuild of Monopoly, city-fog or Orienteering. The only matches are a WebKit warm-up that reads the game files and the journey test names.

## Not sure it compiles

- **`App/CheinDataFixtureWorld.swift`:** `let tickets: L13OrdersData = cond ? L13FixtureOrders(...) : orders`. The two branches are different classes, joined through an annotated existential. This should type-check. If it doesn't, an `if/else` is the fallback.
- **`CheinUI/Sources/CheinApp/CheinAppRoot.swift`:** six PRs merged cleanly here: `CheinApp.previewHost` (a main-actor static used inside the `@MainActor` resolver), `CheinSessionChrome`, and the new `CheinSessionDestination`. I reviewed it, but it has the most combined edits.
- **`L19GameWarmup.schedule`:** it builds `L19GameFile.url` inside a `DispatchQueue.main.asyncAfter` closure, outside `MainActor.assumeIsolated` (#599). Every CheinUI target is in Swift 5 mode, so at worst this gives warnings.
- **#607:** its title is still "[WIP]". Only the reviewed commit `3d5c20ea0` is merged.
