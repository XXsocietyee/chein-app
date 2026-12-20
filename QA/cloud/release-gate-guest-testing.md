# Release gate guest testing

Cloud tester run `bc-1ee61b13-b87d-4980-80f9-3a0fbd2d477d`.  
Role: guest. Plan L-K originally names account `13900000004`; that logged-in pass stays LOCAL.  
Build under test: `origin/qa/parity-1219` at `aedbbe924`.  
Plan: `handoff/FEATURE-WALKTHROUGH-PLAN.md` on `origin/native/launch-1217`.  
r32 source: `e2e/maestro/qa-matrix/r32-sample-gate.yaml` on `origin/qa/matrix-1219`.  
Simulator: iPhone 17, iOS 26.5. Configuration: Release.  
Host rule: TEST backend only. Production was blocked locally during the run and was not used as a successful API.

Times below are America/Los_Angeles.

## First pass — 2026-12-19 evening PT

| ID | Result | Evidence | Screenshots |
|---|---|---|---|
| L-K | FAIL | Release guest gate failed: sample data on live home, and `--e2e-test-host` did not keep the build on TEST. | `lk_home_xmas_sample.jpg`, `lk_topic_993056_load_fail.jpg` |
| S03 | FAIL | Live Release guest home showed hardcoded Christmas sample copy; Christmas intro showed prototype counts and `已点亮 2`; feed bell badge `3` matched seeded unread notices. | `lk_home_xmas_sample.jpg`, `lk_xmas_intro_sample.jpg`, `lk_guest_notifications.jpg` |
| S07 | FAIL | Plan S07 says Release never TEST, which held. The requested check also required this test build to honor `--e2e-test-host` and not use production. Release ignored the TEST host and opened TLS to `www.chengyinhub.com`. | `lk_topic_993056_load_fail.jpg`, `lk_topic_992001_load_fail.jpg` |
| r32 | BLOCKED | Adapted Maestro asserts found none of 探索者, 成员价 ¥58, 游玩记录 · 2 次, 沿着城市年轮, 首发价. Club 7001/7006 were guest login gates; topic 993056 failed to load, so composer, 帖文, and 通行证 were not shown. | `lk_r32_club_7001.jpg`, `lk_r32_club_7006.jpg`, `lk_r32_topic_993056.jpg` |
| L-K guest home | PASS | Release guest home rendered 登录城瘾 and load-failure states for live topic lists. | `lk_appearance_light_arg.jpg` |
| L-K guest Me | PASS | Me showed 登录后查看; no previous-account rows. | `lk_guest_me.jpg` |
| L-K Debug-only pages/flags | PASS | `--appearance light`, `--design-fixture native-gallery`, and `--debug-open-url chein://topic/992001` stayed on the normal player home. About showed version 1.0.0 (24) and no Debug page. | `lk_appearance_light_arg.jpg`, `lk_design_fixture_ignored.jpg`, `lk_debug_open_url_ignored.jpg`, `lk_about.jpg` |
| L-K merchant back-office hidden | PASS | Settings had no 成为商家. Merchant deep link did not open the merchant desk. | `lk_settings.jpg`, `lk_merchant_deeplink.jpg` |
| L-K self-play hidden | PASS | Release `QuestifySignupNoticeURL` was empty. Topics 992001 and 993056 showed load failure and no 免费开玩. A loaded free topic was not observed because TEST data did not load. | `lk_topic_992001_load_fail.jpg`, `lk_topic_993056_load_fail.jpg` |
| L-K player side dark | PASS | Simulator appearance was light. Player UI stayed dark. Appearance row showed 深色 and toast 城瘾玩家端仅提供深色外观. | `lk_settings_appearance_dark.jpg`, `lk_appearance_dark_only.jpg` |
| L-K Release build | PASS | Release simulator build succeeded. Bundle `com.chengyinhub.chengyinApp`. Plist API `https://www.chengyinhub.com/prod-api/`, realm `cn-prod`. | — |
| L-K TEST features snapshot | PASS | Tester POST to TEST `/api/config/features` returned `agePolicy=adults`, `clubMembership=false`, `communityPostWrite=false`. The app itself did not reach TEST. | — |
| C01 club view as guest | BLOCKED | `chein://club/7001` and `chein://club/7006` showed 登录后查看俱乐部. | `lk_club_7001_guest.jpg` |
| P12 / topic detail as guest | BLOCKED | `chein://topic/993056` and `chein://topic/992001` showed 主题详情加载失败 after the Release build talked to the blocked production host. | `lk_topic_993056_load_fail.jpg`, `lk_topic_992001_load_fail.jpg` |
| L-K logged-in account 13900000004 | LOCAL | Plan L-K is a logged-in Release pass. Cloud guest run has no SMS bridge. | — |
| r32 club composer QA-028 | LOCAL | Composer identity check needs a signed-in club member. | — |
| r32 joinable club member price | LOCAL | 成员价 on a loaded club needs a signed-in viewer if the guest gate stays closed. | — |
| r32 topic pass 首发价 | LOCAL | 通行证 / 首发价 needs a loaded topic; signed-in pass purchase stays LOCAL. | — |

## New issues

| Severity | Where | What | File:line |
|---|---|---|---|
| P0 | Release launch with `--e2e-test-host` | Release ignored the TEST host argument and attempted `www.chengyinhub.com`. Live TEST topic/club reads never ran. | `App/E2ETestHostOverride.swift:6`, `App/RegionalLaunchConfiguration.swift:12` |
| P1 | L01 home Christmas rail, Release guest | Live home showed hardcoded sample copy: `3 座城、28 棵树`, `上海 · 外滩到武康路`, `12 棵树`. | `CheinUI/Sources/L01Frame/L01HomeFeed.swift:384`, `CheinUI/Sources/L01Frame/L01HomeFeed.swift:416`, `CheinUI/Sources/L01Frame/L01HomeFeed.swift:927` |
| P1 | Christmas intro, Release guest | City picker showed prototype tree/route counts and `已点亮 2` on Shanghai while production reads were blocked. | `CheinUI/Sources/L05Journey/JourneyXmas.swift:209`, `CheinUI/Sources/L05Journey/JourneyXmas.swift:214` |
| P2 | Home feed notification bell, Release guest | Bell badge showed `3` from `L02Notice.seed` while the notifications page required login and listed no notices. | `CheinUI/Sources/L02Discover/Session.swift:67`, `CheinUI/Sources/L02Discover/Fixtures.swift:365`, `CheinUI/Sources/L02Discover/HomeFeed.swift:218`, `CheinUI/Sources/L02Discover/SavedNotify.swift:878` |
| P2 | Merchant deep link fallback | Hidden merchant route did not open back-office, but landed on the legacy home shell instead of the Chein player home. | `Core/PlayerLaunch.swift:19` |
| P3 | r32 guest Release | Sample-string asserts passed only because club pages were login-gated and topic detail failed to load. | `e2e/maestro/qa-matrix/r32-sample-gate.yaml` on `origin/qa/matrix-1219` |
