# S13 performance profiling and metrics

Cloud guest tester. Chat slug: `s13-performance-profiling-and-metrics`.

- Branch under test (round 1): `qa/parity-1219` at `aedbbe924`
- Device: iPhone 17 simulator, iOS 26.5, UDID `2EA12659-3F62-4C69-871E-E94C679B582C`
- Xcode: 26.6
- Backend: TEST only, `https://8120-agqyfqxs5vwolymtoibzq3fhde.instabox.tech` via `--e2e-test-host`
- Plan: `handoff/FEATURE-WALKTHROUGH-PLAN.md` on `origin/native/launch-1217`, row S13
- Plan note: S13 is a device pass; simulator numbers are rough
- Role: guest. Logged-in rows are LOCAL
- App code: unchanged

Shots live in `QA/cloud/shots/s13-performance-profiling-and-metrics/`.

## Round 1 results (`aedbbe924`, 2026-12-19 PT)

| ID | Result | Evidence | Shots |
|---|---|---|---|
| S13 | FAIL | Debug cold launch reached 首页 in 2.77–2.82 s (3-run recheck) and 2.85–3.17 s (earlier 5-run batch), but every launch showed the session-restore alert `暂时连不上服务器`. Instruments Time Profiler hung on attach; Animation Hitches is unsupported on this simulator. 推荐主题 scrolled to `没有更多了`. Guest 漫游 map footprint 106 MB, peak 119.6 MB while panning. Release runtime not launched. | `s13-cold-launch-restore-alert.jpg`, `s13-home.jpg`, `s13-home-after-scroll.jpg`, `s13-topics-list.jpg`, `s13-topics-after-scroll.jpg`, `s13-roam-guest-map.jpg`, `s13-roam-guest-map-after-pan.jpg` |
| S13.cold-launch.debug | FAIL | `simctl launch` 0.270–0.315 s; home + restore alert 2.765–2.824 s. `launch.coldStart` signpost did not appear in the simulator log stream. | `s13-cold-launch-restore-alert.jpg` |
| S13.cold-launch.release | BLOCKED | Release `QuestifyAPIBaseURL` is production `https://www.chengyinhub.com/prod-api/`. Release was built and left unlaunched. | — |
| S13.scroll.home | PASS | 首页 content fits one page (`垂直滚动条, 1页`); swipes rubber-banded and returned. No frozen frames. | `s13-home.jpg`, `s13-home-after-scroll.jpg` |
| S13.scroll.topics | PASS | 推荐主题 loaded TEST list `上海 · 14 个主题` and scrolled to the end with thumbnails present. | `s13-topics-list.jpg`, `s13-topics-after-scroll.jpg` |
| S13.map.memory | PASS | Guest 漫游 showed a pannable dark map under `登录后查看`. Footprint 106 MB open and after pan; sample peak 119.6 MB. Signed-in live roam is LOCAL. | `s13-roam-guest-map.jpg`, `s13-roam-guest-map-after-pan.jpg` |
| S13.instruments | BLOCKED | `xctrace` Time Profiler attach stayed hung past 20 s. Animation Hitches: `Hitches is not supported on this platform.` CPU paths taken from `sample` at 1 ms. | — |
| S07 | PASS | Debug launched with `--e2e-test-host` and loaded TEST topic data. Release plist host is production; Release was not launched. | `s13-topics-list.jpg` |
| P05 | PASS | Guest opened 首页, 推荐主题, and 漫游 without sign-in. 漫游 showed the login gate over the map. | `s13-home.jpg`, `s13-topics-list.jpg`, `s13-roam-guest-map.jpg` |
| P06 | PASS | Guest 首页 rendered CHEIN hero, 推荐主题, 附近活动, 创建俱乐部, 开始探索, 登录城瘾. Nearby empty-card copy was not separately asserted. | `s13-home.jpg` |
| P08 | PASS | Guest 推荐主题 list showed live TEST topics. Topic detail, chapters, and report were not opened in round 1. | `s13-topics-list.jpg`, `s13-topics-after-scroll.jpg` |
| S01 | PASS | Dock showed 首页 / 漫游 / 俱乐部 / 帖文; guest avatar had no presence dot. | `s13-home.jpg` |
| P01 | SKIPPED | Consent / privacy sheet was not exercised in the S13 pass. | — |
| P02 | SKIPPED | Age gate was not opened. | — |
| P07 | SKIPPED | Search, filters, search map, and city picker were not opened. | — |
| P09 | SKIPPED | Story paywall on topic detail was not opened. | — |
| P34 | SKIPPED | Invite / referral landing was not opened. | — |
| P44 | SKIPPED | Guest row from cloud batch G-2 was not run. | — |
| P48 | SKIPPED | Deep links were not opened. | — |
| C01 | SKIPPED | Clubs tab was not opened. | — |
| S02 | SKIPPED | Offline banner (`--e2e-force-offline`) was not run. | — |
| S11 | SKIPPED | Accessibility sweep was not run. | — |
| S12 | SKIPPED | English localization pass was not run. | — |
| S14 | SKIPPED | Minor / guardian gate was not run. | — |
| P03 | LOCAL | Phone/SMS login stays with the local tester. | — |
| P04 | SKIPPED | Sign in with Apple is device-only. | — |
| P10–P27 | LOCAL | Logged-in play, wallet, orders, and related rows stay with the local tester. | — |
| P28–P33 | LOCAL | Signed-in roam, passport, growth, and related rows stay with the local tester. Guest map memory is under S13. | — |
| P35–P52 | LOCAL | Remaining logged-in player rows stay with the local tester. Device-only rows (P49, P52) are SKIPPED for this simulator. | — |
| C02–C23 | LOCAL | Club member/owner rows stay with the local tester. | — |
| M01–M18 | LOCAL | Merchant rows stay with the local tester. Device-only M06/M17 are SKIPPED. | — |
| S03 | SKIPPED | Release sample-data gate needs a Release launch; Release points at production, so it was not launched. Static Release host check is under S07. | — |
| S04–S06 | LOCAL | Logged-in pop-up, account-switch, and token-expiry rows stay with the local tester. | — |
| S08–S10 | SKIPPED | Push, first-use permissions, and background location are device-only. | — |

### Round 1 top 10 slowest code paths

Debug cold launch, `sample` 1 ms, main-thread inclusive, started ~0.87 s after launch:

| Rank | Path | Samples |
|---|---|---|
| 1 | `AG::Graph::UpdateStack::update()` | 2665 |
| 2 | `AG::Graph::update_attribute` | 2362 |
| 3 | `AG::Graph::input_value_ref_slow` | 2300 |
| 4 | `AGGraphGetValue` | 2275 |
| 5 | SwiftUICore `Attribute.init` update closure | 1674 |
| 6 | `ChildEnvironment.updateValue()` | 890 |
| 7 | `dyld4::APIs::findImageMappedAt` | 876 |
| 8 | `_os_unfair_lock_lock_slow` / `__ulock_wait2` | 821 |
| 9 | `dyld4::RuntimeLocks::withLoadersReadLock` | 816 |
| 10 | `ModifiedContent<>._makeViewList` | 779 |

Heaviest app frames in that sample: `NativeR2Flags.sheetBackdrop` (70), `CYItemPresentationModifier.body` (46), `CYBoolPresentationModifier.body` (30), `L01Scroll.body` (23), `CheinPicture` / `CheinAssets.uiImage` (19), `HomePage.body` (17).

### Round 1 builds

- Debug arm64: BUILD SUCCEEDED
- Release arm64: BUILD SUCCEEDED
- Dual-arch simulator builds failed on the unsupported x86_64 slice; rebuilds used `ARCHS=arm64 ONLY_ACTIVE_ARCH=YES`

## New issues

| Severity | Where | What | File:line |
|---|---|---|---|
| P1 | Debug cold launch, guest, TEST host | Every cold launch showed `暂时连不上服务器` / `你在这台设备上的登录仍然保留…` even though later 推荐主题 loaded live TEST data. Keychain reset and simulator reboot did not clear it. | `App/SessionRestorationRetrySection.swift:73`, `Resources/SessionRestorationRetry.xcstrings:47` |
| P2 | S13 Instruments on iPhone 17 simulator | Time Profiler, Allocations, Leaks, and App Launch attach hung after `Starting recording`. Animation Hitches failed immediately: hitches not supported on this platform. | — |
| P3 | S13 cold-start signpost | `launch.coldStart` (`Questify.Journey`) did not appear in `simctl spawn log stream` during Debug cold launch, so MetricKit/Instruments duration was unavailable. | `Core/JourneySignposts.swift:66`, `App/MetricKitReporter.swift:93` |
| P3 | Release S13 | Release simulator binary is compiled to production, so Release cold launch, scroll, and memory cannot be measured under the TEST-only rule. | `Config/Release.xcconfig:8` |
