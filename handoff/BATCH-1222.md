# Batch build 1222 (`ui/batch-1222`)

One branch that merges 26 open PRs into `ui/preview-1220` so the macOS runners compile once instead of 26 times.
Nothing here was compiled or run: this container has no Swift toolchain. The compile and the tests are the two runs dispatched on this branch.

- **BASE:** `origin/ui/preview-1220` @ `afc0a425ba11fe8f45f1647671d9860240ba721e`
- **Method:** `git merge --no-ff` of each PR's head SHA, in the order below. Every head is an ancestor of this branch.
- **Never included:** #565, #571, #572, #579, #605, #612, #613, #614, #615, #616, #625, #626.
- **Left out:** none. Every PR body and comment was read. "WIP" in the bodies means "waiting for a green compile". No PR lists unfinished code in its own diff, asks not to merge, or has a HOLD. The open items they list are backend, owner or follow-up work.

## PRs

| PR | branch | head SHA merged | result | conflicts and resolution |
|---|---|---|---|---|
| #568 | `ui/st-sc3-1221` | `5fdf8ab95165c5477f9cd8a8bb1332b067f3f3bf` | merged | clean |
| #574 | `ui/pg-o1-1224` | `a92ea53fcfb6e8465df3f931dba2dfb871cf7917` | merged | clean |
| #575 | `ui/pg-o3-1224` | `8fda46a8129a4130a89949d81956c99306b58325` | merged | clean |
| #580 | `ui/gp-o2-1224` | `627981bc822e4edcb1bb90058c6aff3cead3867d` | merged | clean |
| #587 | `ui/gp-o4-1224` | `76961973a12bc6c3e7fc12feeed9772617f036b4` | merged | clean |
| #589 | `ui/pg-o10-1224` | `462daa17c1fed7dbc80bf2678645915fd3900007` | merged | clean |
| #591 | `qa/fix-o8-1224` | `727a2eaf0b73c14e3ec6910443ed08b7b90d5242` | merged | clean |
| #592 | `qa/fix-o9-1224` | `f221343415fa88c073f89a7f174ae8a382082665` | merged | clean |
| #593 | `qa/fix-o5-1224` | `ce1036d89477d555c3f2911a4905d4fbce166f29` | merged | Conflicts with #592 in `App/PlayerGapViews.swift` (TeamTrailSection tick guard) and with #580 in `CheinUI/Sources/L19Games/L19GamesData.swift` (`L19PlayRead` fields). Guard: kept #592's `trail.wantsTick` with no `isAuthorized` check (revoke reaches `tick`), added #593's `!left`; #592's `stopSharing(.permissionRevoked)` on return from Settings and #593's `.cheinTeamLeft` stop (`recorder.stop()` + `finish()`) are both kept. `L19PlayRead`: kept both sides (`rollSeed`, then `retryAllowed`, `contentVersion`; all defaulted init params). |
| #599 | `qa/fix-o6-1224` | `d1b812d8fad64ca870a31e23a7f8e97f47d26a43` | merged | Conflict with #593 in `CheinUI/Sources/L19Games/L19GameShell.swift`: `.cheinFrameMeter(.web)` (#599) added before #593's `.id(... webReloadTick)`; relay properties from both kept (`failed`/`reported` and `started`). The auto-merged part left duplicate `WKNavigationDelegate` methods: fixed in 4420132dd. |
| #600 | `qa/fix-k2-contract-1224` | `14cd779a8bf2c7d6c87446e4aea66271391d48c3` | merged | clean |
| #601 | `qa/fix-f9-1224` | `4c4f78d554b80c452c760d07a524c191ec214618` | merged | clean |
| #602 | `qa/fix-f11-1224` | `d166e6fd5adf207d9b927fdbb1add663ab9f0d3a` | merged | clean |
| #604 | `qa/fix-t1-journeys-1224` | `8f5f0f22832beab771971a033e738049811c333a` | merged | Conflict with #568 in `CheinUI/Sources/L17Topics/Topics.swift` (L17PrepSheet start button): kept #568's `CheinCapsuleButton(isLoading:)` + `.disabled(!ready || checking)` and the refusal note, added #604's `.accessibilityIdentifier("topic.prep.start")` to it (used by `JourneyUITests` and `maestro/journeys/02-home-topic-play.yaml`). |
| #609 | `ui/pg-s2-1224` | `7ea886fd5e10ca77912da9bf2f5c03f9cea90b19` | merged | clean |
| #606 | `ui/pg-s1-1224` | `bc1325d3aa5e64f290247fc9963cf86123179524` | merged | Conflicts: #609 in `.github/workflows/host-parity-shots.yml` (kept both dest suffixes: `-light` then `-en`); #587 in `CheinUI/Sources/L20Play/Kits.swift` CompassKit (kept #587's label + `accessibilityValue(reading)` + adjustable dial + manual turn buttons; #606's English label is covered by `reading`, which is already bilingual; removed the duplicate `@Environment(\.cheinLang) lang` the auto-merge produced); #604 in `Questify.xcodeproj/project.pbxproj` (regenerated with `python3 tools/generate_project.py`, not hand-merged). |
| #610 | `qa/fix-a1-age-policy-1224` | `8ecb9a835611c2224f5436bdada7e57cdb36d209` | merged | clean |
| #618 | `qa/fix-x4-r16-1224` | `e4d949d820efd660fb79fd9a409f19d1fe590fb6` | merged | clean |
| #619 | `ui/pg-v2-1224` | `dde226e5438988982e020276d110af96b80fb26a` | merged | clean |
| #622 | `ui/pg-v1-1224` | `89f60b0574f316ef80f17709b79aae25a1741ac0` | merged | clean |
| #620 | `ui/pg-v3-1224` | `1f78df77e4e761e595f3c7dab2da66becf90a2ff` | merged | clean |
| #621 | `ui/gp-v4-1224` | `6c05af2c2b6ba208e28a2ddc4980833b861503a9` | merged | clean |
| #623 | `qa/fix-x5-p1-1224` | `09af6d25b70a1f4126288c53e4d109a172caa01e` | merged | clean |
| #624 | `qa/fix-t2-units-1224` | `946aa830f098176fd0a457088abd4312c90d6a3a` | merged | clean |
| #607 | `qa/fix-f10-1224` | `3d5c20ea04243b1e05970c5565ac75860eabc51e` | merged | Conflicts with #568 (and #618): `CheinUI/Sources/L08Clubs/ClubDetail.swift` follow badge: kept #618's `L08PostAuthor.showsFollowBadge(post, live:)` (same rule as #607: `!post.mine && !live`). `CheinUI/Sources/L13Orders/OrderDetailView.swift` consent + invoice blocks: kept #568's prototype layout and applied #607's live rules inside it: the 接收活动消息 block shows only when `session.data == nil` (live `setEventMessages` defaults to nil, which `saveConsent` reports as saved); invoice live shows only the server's `order.invoice` status, else 申请开票 → `invoice-apply` with the real order id, hidden while refunding; the sample invoice number and the demo `invoice-detail` ids i1/i2/i5 are preview-only. |
| #608 | `ui/pg-l2-legacy-1224` | `f4f1cdf77411dc33b2f485fd766f93c126b1c630` | merged | clean |

## Own fixes (separate commits)

- `4420132dd` fix(batch): #593 x #599. Both PRs added `webView(_:didFinish:)`, `didFail` and `didFailProvisionalNavigation` to `L19GameHapticRelay`, which made duplicate definitions. Merged into one set: each method ends #599's `started` perf interval and runs #593's failure report (`reported` reset / `fail(error)`).
- `1c44cfa09` chore(batch): regenerated `Questify.xcodeproj/project.pbxproj` after all merges. It was missing `App/CheinAgeGateLive.swift` (#610), `App/CheinDataL13OrdersFixture.swift` (#602), `Core/AgePolicy.swift` (#610) and `Core/CheinDebugPageLink.swift` (#618).
- Conflict resolutions are inside the merge commits for #593, #599, #604, #606 and #607 (see the table).

## Checks run here (Linux)

- **#608 deletes:** all 156 deleted types were grepped across the merged tree (`*.swift`, `*.py`, `*.yml`, `*.json`, `*.txt`). There are no Swift uses left. No other PR in the batch changed a file that #608 deletes from (the only overlaps are `App/QuestifyApp.swift` and `App/NativeSessionLinkIntake.swift`, and none of the 156 types is used there). `tools/current_ci_manifest.json` still lists sha256 entries for 3 files that #608 deleted (`App/MerchantPredictionWorkbenchAlert.swift`, `App/PlayStoreDayMerchantEntry.swift`, `App/USAppleSignInButton.swift`). This is a file-hash snapshot, not a Swift reference, so it was left unchanged.
- **Duplicates:** no new duplicate type names per module or across App / Core / CheinUI. No new duplicate members (only `#if DEBUG/#else` pairs and overloads). CheinPageSpec ids and states: same as BASE (3 pre-existing duplicate ids: `official-inbox`, `official-mine`, `official-organizer`). No duplicate keys in the changed `.json` / `.xcstrings` / YAML.
- **Enums / protocols / signatures:** new cases (`L13EntryCode.alreadyUsed`, `L13CouponCodePhase.revoked`, `L13Consent.failed`, `L16ReportRoute.member`, `L17Presented.guests`, `L19Refusal.cameraOff/modelUnavailable/placeClosed`, `ChannelMoreAction` rows) are handled in every switch found. New protocol requirements (`L13OrdersData.setEventMessages`, four `L19GamesData` members) all have default implementations. Changed signatures (`TeamTrailModel.finish(_:)` with a default, `officialRoutes(token: String?)`) still accept existing callers.
- **iOS 17 / imports:** no post-iOS-17 SwiftUI API in the added CheinUI lines. Every added UIKit use in CheinUI is under `#if os(iOS)` / `canImport(UIKit)`. No missing imports found.
- **Parsing:** all changed `.json`, `.xcstrings`, workflow and maestro YAML files parse (with a duplicate-key check).
- `python3 tools/generate_project.py`: project file up to date (committed). `python3 tools/check_test_shards.py`: 0 errors, 0 warnings.
- `check_native_rules.py` and `check_default_styling.py` on `CheinUI/Sources App` with the baselines, as in `cheinui-compile.yml`: both **PASS**. Only #608 changed a baseline (`default-styling-baseline.json`), and only lowered it. `native-rules-baseline.json` is unchanged.
- **Contract suite** (`tools/ci/contract_ratchet.py`): 316 failing on BASE and 316 on this branch, the identical set. Nothing new.
- **Hard rules vs BASE:** no change under `CheinUI/Sources/CheinDesign`. No change under `proto/games` (the bundled Monopoly `monopoly.html`, Mist `mist.html` and Orienteering/theme-world `world/` web builds). No native rebuild of them: the L19 shell only gains web reload/recover states and a frame meter. New fixture/sample sources (`App/CheinDataFixtureWorld.swift`, `App/CheinDataL13OrdersFixture.swift`, `App/CheinPreviewLaunch.swift`, `CheinRoute/CheinFixtureWorld.swift`, `CheinRoute/CheinCommunityFixtureData.swift`, the twelve `*FixtureData.swift`, `L13FixtureTickets.swift`, `Core/CheinDebugPageLink.swift`) are wrapped whole in `#if DEBUG`. The #580 additions to `L19FixtureWorld` are DEBUG-gated. `handoff/fixtures/*.json` are not bundled.
- **Public repo:** no keys, tokens, certificates, or personal email addresses or phone numbers in the added lines. The only phone numbers are sample numbers already in use (138 0000 0000 …), a masking-test number, and the published operator line already in CheinDesign. The one new image (`CheinAssets/assets/empty/empty_state_figure.png`, #622) is an illustration.

## Not sure it compiles

- **Nothing was compiled.** Most of these PRs never got a green compile on their own branch either. Their CI was still queued (only #568, #575, #599 and #604 report a green app compile). Treat the first compile run as the real check.
- **#593 × #599 `L19GameShell.swift`:** a hand-merged delegate (fix commit above). `CheinPerfInterval.end(record:)` is called from the `@MainActor` relay, as in #599.
- **#568 × #607 `OrderDetailView.swift`:** hand-combined logic (`invoiceMode` live branch, `if session.data == nil` inside `switch mode` cases in a `@ViewBuilder`).
- **#592 × #593 `TeamTrailSection`:** with `!left` in the tick guard, a revoke still pending when the player leaves the team is not retried by the tick. Leaving calls `finish()` instead.
- **#602** adds fixture conformers for many lane data protocols, and other PRs in this batch also change those lanes. The new requirements found have defaults, but a protocol this scan missed would surface as a conformance error.
- **#604 journeys:** `topic.prep.start` is now on #568's `CheinCapsuleButton`, which is disabled until every prep item is checked (the journey checks all three first).
- **#580:** the author mentions one more local commit (warning tidy-up) that was held back. It is not on the PR head, so it is not in this batch.
