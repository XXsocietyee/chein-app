# Cloud QA summary — 12-20 (Grok macOS, guest only)

| Field | Value |
|---|---|
| Date | 2026-12-20 |
| Base | `origin/qa/parity-1219` @ `c1ea41e2f` |
| Plan | `handoff/FEATURE-WALKTHROUGH-PLAN.md` on `origin/native/launch-1217` (202 features: P01–P53, C01–C23, M01–M18, S01–S14, V01–V94). It is not on `qa/parity-1219`. |
| Inputs | 9 reports, `QA/cloud/<slug>.md` on `origin/qa/cloud-results-1220-<slug>`. Screenshots are referenced, not copied. |
| Builds tested | `7a8a0fbd7` (12-19 20:04 PT), `aedbbe924` (12-19 21:04 PT), `fdc7b6344` (12-20 02:38 PT, walkthrough retest UI), `7a9b51379` (did not compile; static and CoreTests only). All are ancestors of the base. None of the agents tested `c1ea41e2f`. |
| Host / role | TEST host only, guest only. No agent signed in. |

**Result key.** Pass / Partial / Fail / Blocked are what the agent saw. **LOCAL-only** means the agent marked the row for the logged-in (or device) local tester; it counts as not covered. **Not run** means the agent marked it SKIPPED (out of batch scope, device-only, or no UI driven). Rows with no plan feature id (Maestro flows, builds, sub-checks) appear in the per-agent tables but not in the merged table or the tally.

## 1. Per-agent results

### 1.1 `qa-feature-walkthrough-testing` — G-1 first launch + retest of all guest rows (walkthrough)

Branch `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing` · report `QA/cloud/qa-feature-walkthrough-testing.md` · build first run `7a8a0fbd7`; retest UI `fdc7b6344`; static/CoreTests `7a9b51379` (did not compile)

| Feature / row | Result | Build SHA | Evidence (branch:path) | Note |
|---|---|---|---|---|
| P01 (first run) | Fail | `7a8a0fbd7` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/p01_first_launch_no_consent_sheet.jpg` | No 隐私保护 sheet on consent-pending launch; superseded by retest. |
| P02 (first run) | Fail | `7a8a0fbd7` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/p02_g1_login_no_age_alert.jpg`<br>`origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/p02_decline_not_remembered.jpg` | No age alert on G-1 login; binary 18 gate; decline not remembered. |
| S01 (first run) | Fail | `7a8a0fbd7` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/s01_topic_push_dock_hidden.jpg` | Custom dock hides on 推荐主题 push. |
| S14 (first run) | Fail | `7a8a0fbd7` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/s14_under18_blocked.jpg` | Only under-18 block; no 14–17 guardian / unknown-age step. |
| r04 (first run) | Fail | `7a8a0fbd7` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/r04_restore_alert_blocks_home.jpg` | Restore alert 暂时连不上服务器 covered `tab.home`. |
| P01 (retest) | Pass | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p01_consent_sheet.jpg`<br>`origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p01_privacy_guide.jpg` | Consent sheet, privacy guide, decline and agree all reach guest home; `permissions.yaml` passed. |
| P02 (retest) | Fail | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p02_age_alert.jpg`<br>`origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p02_decline_asked_again.jpg` | Age alert now shows; still binary 18; decline not remembered (QA-010). |
| S01 (retest) | Fail | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_s01_topic_push_dock_hidden.jpg` | Dock still hides on every push. |
| S14 (retest) | Fail | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_s14_under18.jpg` | Under-18 → 暂时无法注册; no guardian band in `7a9b51379` sources. |
| r04 (retest) | Pass | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_r04_adult_form.jpg` | `r04-age-gate.yaml` completed. |
| P03–P04 | LOCAL-only | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/qa-feature-walkthrough-testing.md` | SMS login / Sign in with Apple. |
| P05 | Fail | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p05_clubs_login_wall.jpg`<br>`origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p05_roam_login_wall.jpg` | 俱乐部 / 漫游 / 帖文 are login walls; `guest-browse.yaml` failed on `home.menu.topic-list`. |
| P06 | Fail | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p06_home_blank_rail.jpg` | 推荐主题 rail image blank; no 附近活动 card. |
| P07 | Pass | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p07_search.jpg`<br>`origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p07_search_empty.jpg`<br>`origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p07_city.jpg` | 上海 search tabs/counts, empty state, city picker. Search-map pins not opened. |
| P08 | Pass | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p08_topic_detail.jpg`<br>`origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p08_nochapter.jpg` | 992001 live chapters; 993056 路线还在准备中. Report sheet LOCAL. |
| P09 | Fail | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p08_all_chapters.jpg` | No-ticket guest sees all 3 chapters. |
| P10 | Fail | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p10_activity_unavailable.jpg` | `chein://activity/992031` → 暂时无法查看此活动. |
| P11–P26 | LOCAL-only | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/qa-feature-walkthrough-testing.md` | Player session rows. |
| P27 | Pass | `7a9b51379` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/qa-feature-walkthrough-testing.md` | CoreTests only (`PublicMerchantHomeTests`); live play entry LOCAL. |
| P28–P33 | LOCAL-only | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p05_roam_login_wall.jpg` | Roam / stamps / growth need a player. |
| P34 | Blocked | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p34_seat_landing.jpg`<br>`origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p34_referral_invalid.jpg` | No TEST referral/seat token; fake seat token shows no inviter name. |
| P35 | Fail | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p44_posts_login_wall.jpg` | Guest 帖文 is 登录后查看; plan expects latest feed for guests. |
| P36–P43 | LOCAL-only | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/qa-feature-walkthrough-testing.md` | Player session rows. |
| P44 | Fail | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p44_posts_login_wall.jpg` | 帖文 login wall → `posts.pass` unreachable; `rewards-store.yaml` failed. |
| P45 | LOCAL-only | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/qa-feature-walkthrough-testing.md` |  |
| P46 | Fail | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p46_video_bounty.jpg` | Hidden-in-v1 视频悬赏 opens from deep link. |
| P47 | LOCAL-only | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/qa-feature-walkthrough-testing.md` |  |
| P48 | Pass | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p48_universal.jpg`<br>`origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p48_missing_zh.jpg`<br>`origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p48_unknown_zh.jpg` | Scheme + universal link, missing id, unknown link; CoreTests passed. |
| P49–P53 | LOCAL-only | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/qa-feature-walkthrough-testing.md` | Player / device rows. |
| C01 | Fail | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_c01_clubs_login_wall.jpg` | Guest 俱乐部 → 登录后查看我的俱乐部; `club.yaml` failed. |
| C02–C23 | LOCAL-only | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/qa-feature-walkthrough-testing.md` | Member / owner rows. |
| M01–M18 | LOCAL-only | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/qa-feature-walkthrough-testing.md` | Merchant / device rows. |
| S02 | Pass | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_s02_offline.jpg` | `offline-banner.yaml` passed. |
| S03 | Not run | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/qa-feature-walkthrough-testing.md` | Needs Release build. |
| S04–S06 | LOCAL-only | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/qa-feature-walkthrough-testing.md` | S06 CoreTests `SessionExpiryNoticeTests` passed. |
| S07 | Pass | `7a9b51379` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/qa-feature-walkthrough-testing.md` | Static only (`App/E2ETestHostOverride.swift:19`); Release not built. |
| S08 | LOCAL-only | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/qa-feature-walkthrough-testing.md` | Device. |
| S09 | Pass | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p01_permissions_settings.jpg` | Guest part only; camera/mic/motion first-use LOCAL. |
| S10 | LOCAL-only | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/qa-feature-walkthrough-testing.md` | Device. |
| S11 | Not run | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/qa-feature-walkthrough-testing.md` | AX sweep not run. |
| S12 | Pass | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_s12_en_home.jpg` | English home chrome; stamp glyphs stay Chinese. |
| S13 | Not run | `fdc7b6344` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/qa-feature-walkthrough-testing.md` | Needs device Instruments. |
| Build `7a9b51379` | Fail | `7a9b51379` | `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/qa-feature-walkthrough-testing.md` | Did not compile: `acceptsInboxRead` redeclared. Fixed on base by `c1ea41e2f`. |

### 1.2 `guest-route-sweep-qa-testing` — L-V0 guest route sweep (V09, V94, V44)

Branch `origin/qa/cloud-results-1220-guest-route-sweep-qa-testing` · report `QA/cloud/guest-route-sweep-qa-testing.md` · build `7a8a0fbd7`

| Feature / row | Result | Build SHA | Evidence (branch:path) | Note |
|---|---|---|---|---|
| V09 | Fail | `7a8a0fbd7` | `origin/qa/cloud-results-1220-guest-route-sweep-qa-testing:QA/cloud/shots/guest-route-sweep-qa-testing/v09_city_stamp_crash.jpg`<br>`origin/qa/cloud-results-1220-guest-route-sweep-qa-testing:QA/cloud/shots/guest-route-sweep-qa-testing/v09_guest_home.jpg` | 216/216 routes opened; 151 PASS, 65 FAIL, 1 crash (`city-stamp`), 0 blank, 0 sample markers. Per-route table is in the report. |
| V94 | Fail | `7a8a0fbd7` | `origin/qa/cloud-results-1220-guest-route-sweep-qa-testing:QA/cloud/shots/guest-route-sweep-qa-testing/v94_my_projects_offline.jpg`<br>`origin/qa/cloud-results-1220-guest-route-sweep-qa-testing:QA/cloud/shots/guest-route-sweep-qa-testing/v94_official_route_failed.jpg` | Failure/403/empty not separated on my-projects, nearby, club-enroll, post-detail, address-list, leaderboard, official-route. Real 403 LOCAL. |
| V44 | Fail | `7a8a0fbd7` | `origin/qa/cloud-results-1220-guest-route-sweep-qa-testing:QA/cloud/shots/guest-route-sweep-qa-testing/v44_restore_dialog_guest.jpg`<br>`origin/qa/cloud-results-1220-guest-route-sweep-qa-testing:QA/cloud/shots/guest-route-sweep-qa-testing/v44_topic_missing.jpg` | Guest restore dialog; topic 更多 opens nothing; clubs list fails. Missing/unsupported/offline sub-checks PASS. |
| r31-offline | Fail | `7a8a0fbd7` | `origin/qa/cloud-results-1220-guest-route-sweep-qa-testing:QA/cloud/shots/guest-route-sweep-qa-testing/v44_home_offline_banner.jpg` | Restore dialog covered home; dock id is not `tab.home`. |
| r33-popups | LOCAL-only | `7a8a0fbd7` | `origin/qa/cloud-results-1220-guest-route-sweep-qa-testing:QA/cloud/guest-route-sweep-qa-testing.md` | Needs sign-in. |
| S03 | Not run | `7a8a0fbd7` | `origin/qa/cloud-results-1220-guest-route-sweep-qa-testing:QA/cloud/guest-route-sweep-qa-testing.md` | Debug run; OCR found 0 sample markers in 216 shots. |
| 9.0.1-2/3/5/6 sample checks | Not run | `7a8a0fbd7` | `origin/qa/cloud-results-1220-guest-route-sweep-qa-testing:QA/cloud/guest-route-sweep-qa-testing.md` | Not reachable as guest; 0 OCR hits. |

### 1.3 `questify-ios-test-execution` — Automated suites pass 1 (AppUnit, Core, CheinUI); no UI driven

Branch `origin/qa/cloud-results-1220-questify-ios-test-execution` · report `QA/cloud/questify-ios-test-execution.md` · build `aedbbe924`

| Feature / row | Result | Build SHA | Evidence (branch:path) | Note |
|---|---|---|---|---|
| Checkout / TEST reachability / flags | Pass | `aedbbe924` | `origin/qa/cloud-results-1220-questify-ios-test-execution:QA/cloud/questify-ios-test-execution.md` | TEST `/api/config/features` 200; production not contacted. |
| QuestifyAppUnitTests (iPhone 17) | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-questify-ios-test-execution:QA/cloud/shots/questify-ios-test-execution/iphone17_booted.jpg` | 8072 tests: 45 failed, 11 skipped. |
| Core `swift test` | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-questify-ios-test-execution:QA/cloud/questify-ios-test-execution.md` | 20387 tests: 9 failed (6 stale money-format, 3 real ProjectEdit contract bugs). |
| Core tests on iPhone 17 | Blocked | `aedbbe924` | `origin/qa/cloud-results-1220-questify-ios-test-execution:QA/cloud/shots/questify-ios-test-execution/core_sim_host_hung.jpg` | Hosted XCTest could not load. |
| CheinUI `swift test` (macOS) | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-questify-ios-test-execution:QA/cloud/questify-ios-test-execution.md` | iOS 26 APIs compiled for macOS 14. |
| CheinUI-Package (iPhone 17) | Pass | `aedbbe924` | `origin/qa/cloud-results-1220-questify-ios-test-execution:QA/cloud/questify-ios-test-execution.md` | 163/163. |
| Guest / cloud rows: P01, P02, P05–P10, P34, P35, P44, P48, C01, S01–S04, S07, S11, S12, S14, V09, V39, V40, V44, V52, V72, V94 | Not run | `aedbbe924` | `origin/qa/cloud-results-1220-questify-ios-test-execution:QA/cloud/questify-ios-test-execution.md` | SKIPPED: pass 1 ran automated suites only, no UI. |
| Device-only rows: P04, P49, P52, M06, M17, S08, S10, S13 | Not run | `aedbbe924` | `origin/qa/cloud-results-1220-questify-ios-test-execution:QA/cloud/questify-ios-test-execution.md` | SKIPPED: device-only. |
| Logged-in P/C/M/S rows: P03, P11–P33, P36–P43, P45–P47, P50, P51, P53, C02–C23, M01–M05, M07–M16, M18, S05, S06, S09 | LOCAL-only | `aedbbe924` | `origin/qa/cloud-results-1220-questify-ios-test-execution:QA/cloud/questify-ios-test-execution.md` | Reserved for the local tester. |
| Logged-in V rows: V01–V08, V10–V38, V41–V43, V45–V51, V53–V71, V73–V93 | LOCAL-only | `aedbbe924` | `origin/qa/cloud-results-1220-questify-ios-test-execution:QA/cloud/questify-ios-test-execution.md` | Reserved for the local tester. |

### 1.4 `qa-matrix-feature-batch-testing` — G-3 links + offline

Branch `origin/qa/cloud-results-1220-qa-matrix-feature-batch-testing` · report `QA/cloud/qa-matrix-feature-batch-testing.md` · build `7a8a0fbd7`

| Feature / row | Result | Build SHA | Evidence (branch:path) | Note |
|---|---|---|---|---|
| P48 | Pass | `7a8a0fbd7` | `origin/qa/cloud-results-1220-qa-matrix-feature-batch-testing:QA/cloud/shots/qa-matrix-feature-batch-testing/p48_topic_992001.jpg`<br>`origin/qa/cloud-results-1220-qa-matrix-feature-batch-testing:QA/cloud/shots/qa-matrix-feature-batch-testing/p48_universal_992001.jpg`<br>`origin/qa/cloud-results-1220-qa-matrix-feature-batch-testing:QA/cloud/shots/qa-matrix-feature-batch-testing/p48_missing_id.jpg`<br>`origin/qa/cloud-results-1220-qa-matrix-feature-batch-testing:QA/cloud/shots/qa-matrix-feature-batch-testing/p48_unknown_link.jpg` | After 稍后: scheme + universal links, missing id, unknown link, back. |
| P48 club 7006 signed-in | LOCAL-only | `7a8a0fbd7` | `origin/qa/cloud-results-1220-qa-matrix-feature-batch-testing:QA/cloud/shots/qa-matrix-feature-batch-testing/p48_club_7006_guest.jpg` | Guest gate matches MP `loginRequired`. |
| S02 | Fail | `7a8a0fbd7` | `origin/qa/cloud-results-1220-qa-matrix-feature-batch-testing:QA/cloud/shots/qa-matrix-feature-batch-testing/s02_topics_banner_overlap.jpg`<br>`origin/qa/cloud-results-1220-qa-matrix-feature-batch-testing:QA/cloud/shots/qa-matrix-feature-batch-testing/s02_after_retry.jpg` | Banner covers header on 推荐主题 / topic detail; 重试连接 clears `--e2e-force-offline`. |
| r18 | Fail | `7a8a0fbd7` | `origin/qa/cloud-results-1220-qa-matrix-feature-batch-testing:QA/cloud/shots/qa-matrix-feature-batch-testing/r18_fail_restore_alert.jpg` | Stopped at `tab.home` under restore alert. |
| r31 | Fail | `7a8a0fbd7` | `origin/qa/cloud-results-1220-qa-matrix-feature-batch-testing:QA/cloud/shots/qa-matrix-feature-batch-testing/r31_fail_restore_alert.jpg` | Same restore alert. |

### 1.5 `qa-feature-test-execution` — G-2 discovery guest

Branch `origin/qa/cloud-results-1220-qa-feature-test-execution` · report `QA/cloud/qa-feature-test-execution.md` · build `7a8a0fbd7`

| Feature / row | Result | Build SHA | Evidence (branch:path) | Note |
|---|---|---|---|---|
| P05 | Fail | `7a8a0fbd7` | `origin/qa/cloud-results-1220-qa-feature-test-execution:QA/cloud/shots/qa-feature-test-execution/p05_roam_login_wall.jpg`<br>`origin/qa/cloud-results-1220-qa-feature-test-execution:QA/cloud/shots/qa-feature-test-execution/p05_signup_no_login_prompt.jpg` | Roam/clubs/posts/club 7006 login walls; 立即报名 → 场次暂未开放 with no login prompt. |
| P06 | Fail | `7a8a0fbd7` | `origin/qa/cloud-results-1220-qa-feature-test-execution:QA/cloud/shots/qa-feature-test-execution/p06_official_events_failed.jpg`<br>`origin/qa/cloud-results-1220-qa-feature-test-execution:QA/cloud/shots/qa-feature-test-execution/p06_topic_list_no_longterm.jpg` | 官方活动 fails; nearby copy 附近暂时没有主题; null-date topic has no 长期开放. |
| P07 | Fail | `7a8a0fbd7` | `origin/qa/cloud-results-1220-qa-feature-test-execution:QA/cloud/shots/qa-feature-test-execution/p07_search_map_zero_pins.jpg`<br>`origin/qa/cloud-results-1220-qa-feature-test-execution:QA/cloud/shots/qa-feature-test-execution/p07_pinyin_sh_empty.jpg` | Search works; search map 0 results; pinyin `sh` 没有找到. |
| P08 | Fail | `7a8a0fbd7` | `origin/qa/cloud-results-1220-qa-feature-test-execution:QA/cloud/shots/qa-feature-test-execution/p08_more_tap_no_sheet.jpg` | View checks pass; 更多 does not open the more sheet. |
| P09 | Fail | `7a8a0fbd7` | `origin/qa/cloud-results-1220-qa-feature-test-execution:QA/cloud/shots/qa-feature-test-execution/p09_story_all_chapters.jpg`<br>`origin/qa/cloud-results-1220-qa-feature-test-execution:QA/cloud/shots/qa-feature-test-execution/p09_chapter2_real_body.jpg` | All chapters with real body; 开始这一章 → 链接已失效. |
| P34 | Fail | `7a8a0fbd7` | `origin/qa/cloud-results-1220-qa-feature-test-execution:QA/cloud/shots/qa-feature-test-execution/p34_seat_landing.jpg`<br>`origin/qa/cloud-results-1220-qa-feature-test-execution:QA/cloud/shots/qa-feature-test-execution/p34_seat_login_gate.jpg` | No valid token; seat landing blank inviter; login gate shows 安全存储暂不可用. |
| P44 | Fail | `7a8a0fbd7` | `origin/qa/cloud-results-1220-qa-feature-test-execution:QA/cloud/shots/qa-feature-test-execution/p44_posts_login_wall.jpg`<br>`origin/qa/cloud-results-1220-qa-feature-test-execution:QA/cloud/shots/qa-feature-test-execution/p44_pass_load_failed.jpg` | 帖文 login wall; pass deep link → 加载失败. |
| C01 | Fail | `7a8a0fbd7` | `origin/qa/cloud-results-1220-qa-feature-test-execution:QA/cloud/shots/qa-feature-test-execution/c01_clubs_login_wall.jpg`<br>`origin/qa/cloud-results-1220-qa-feature-test-execution:QA/cloud/shots/qa-feature-test-execution/c01_club_7006_login_wall.jpg` | Guest directory never loads although `/api/club/list` 200. |

### 1.6 `s13-performance-profiling-and-metrics` — S13 performance (guest)

Branch `origin/qa/cloud-results-1220-s13-performance-profiling-and-metrics` · report `QA/cloud/s13-performance-profiling-and-metrics.md` · build `aedbbe924`

| Feature / row | Result | Build SHA | Evidence (branch:path) | Note |
|---|---|---|---|---|
| S13 | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-s13-performance-profiling-and-metrics:QA/cloud/shots/s13-performance-profiling-and-metrics/s13-cold-launch-restore-alert.jpg` | Cold launch 2.77–3.17 s with restore alert every time; Instruments hung; Release not launched. |
| S13.cold-launch.release | Blocked | `aedbbe924` | `origin/qa/cloud-results-1220-s13-performance-profiling-and-metrics:QA/cloud/s13-performance-profiling-and-metrics.md` | Release points at production. |
| S13.scroll.home / scroll.topics / map.memory | Pass | `aedbbe924` | `origin/qa/cloud-results-1220-s13-performance-profiling-and-metrics:QA/cloud/shots/s13-performance-profiling-and-metrics/s13-topics-after-scroll.jpg`<br>`origin/qa/cloud-results-1220-s13-performance-profiling-and-metrics:QA/cloud/shots/s13-performance-profiling-and-metrics/s13-roam-guest-map-after-pan.jpg` | No frozen frames; roam map 106 MB, peak 119.6 MB. |
| S13.instruments | Blocked | `aedbbe924` | `origin/qa/cloud-results-1220-s13-performance-profiling-and-metrics:QA/cloud/s13-performance-profiling-and-metrics.md` | xctrace attach hung; Hitches unsupported on simulator. |
| S07 | Pass | `aedbbe924` | `origin/qa/cloud-results-1220-s13-performance-profiling-and-metrics:QA/cloud/shots/s13-performance-profiling-and-metrics/s13-topics-list.jpg` | Debug loaded TEST data; Release plist is production (not launched). |
| P05 | Pass | `aedbbe924` | `origin/qa/cloud-results-1220-s13-performance-profiling-and-metrics:QA/cloud/shots/s13-performance-profiling-and-metrics/s13-home.jpg`<br>`origin/qa/cloud-results-1220-s13-performance-profiling-and-metrics:QA/cloud/shots/s13-performance-profiling-and-metrics/s13-roam-guest-map.jpg` | Home, 推荐主题, 漫游 opened as guest; treated the roam login gate as acceptable. |
| P06 | Pass | `aedbbe924` | `origin/qa/cloud-results-1220-s13-performance-profiling-and-metrics:QA/cloud/shots/s13-performance-profiling-and-metrics/s13-home.jpg` | Hero/推荐主题/附近活动 rendered; nearby empty copy not asserted. |
| P08 | Pass | `aedbbe924` | `origin/qa/cloud-results-1220-s13-performance-profiling-and-metrics:QA/cloud/shots/s13-performance-profiling-and-metrics/s13-topics-list.jpg` | List only; detail, chapters, report not opened. |
| S01 | Pass | `aedbbe924` | `origin/qa/cloud-results-1220-s13-performance-profiling-and-metrics:QA/cloud/shots/s13-performance-profiling-and-metrics/s13-home.jpg` | Dock + no presence dot; pushes not checked. |
| Rows not opened: P01, P02, P07, P09, P34, P44, P48, C01, S02, S11, S12, S14, S03, P04, S08, S09, S10, P49, P52, M06, M17 | Not run | `aedbbe924` | `origin/qa/cloud-results-1220-s13-performance-profiling-and-metrics:QA/cloud/s13-performance-profiling-and-metrics.md` | SKIPPED (not in S13 scope or device-only). |
| Logged-in rows: P03, P10–P27, P28–P33, P35–P43, P45–P47, P50, P51, P53, C02–C23, M01–M05, M07–M16, M18, S04–S06 | LOCAL-only | `aedbbe924` | `origin/qa/cloud-results-1220-s13-performance-profiling-and-metrics:QA/cloud/s13-performance-profiling-and-metrics.md` |  |

### 1.7 `release-gate-guest-testing` — L-K Release gate, guest part (Release build)

Branch `origin/qa/cloud-results-1220-release-gate-guest-testing` · report `QA/cloud/release-gate-guest-testing.md` · build `aedbbe924` (Release)

| Feature / row | Result | Build SHA | Evidence (branch:path) | Note |
|---|---|---|---|---|
| L-K | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-release-gate-guest-testing:QA/cloud/shots/release-gate-guest-testing/lk_home_xmas_sample.jpg`<br>`origin/qa/cloud-results-1220-release-gate-guest-testing:QA/cloud/shots/release-gate-guest-testing/lk_topic_993056_load_fail.jpg` | Sample data on live home; Release ignored `--e2e-test-host`. |
| S03 | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-release-gate-guest-testing:QA/cloud/shots/release-gate-guest-testing/lk_home_xmas_sample.jpg`<br>`origin/qa/cloud-results-1220-release-gate-guest-testing:QA/cloud/shots/release-gate-guest-testing/lk_xmas_intro_sample.jpg`<br>`origin/qa/cloud-results-1220-release-gate-guest-testing:QA/cloud/shots/release-gate-guest-testing/lk_guest_notifications.jpg` | Hard-coded Christmas copy, prototype counts, seeded bell badge 3. |
| S07 | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-release-gate-guest-testing:QA/cloud/shots/release-gate-guest-testing/lk_topic_993056_load_fail.jpg` | Plan rule 'Release never TEST' held; failed the extra requirement that the test build honour `--e2e-test-host`. |
| r32 | Blocked | `aedbbe924` | `origin/qa/cloud-results-1220-release-gate-guest-testing:QA/cloud/shots/release-gate-guest-testing/lk_r32_club_7001.jpg`<br>`origin/qa/cloud-results-1220-release-gate-guest-testing:QA/cloud/shots/release-gate-guest-testing/lk_r32_topic_993056.jpg` | Clubs gated and topic failed to load, so sample asserts pass vacuously. |
| L-K guest home / Me / Debug-only flags / merchant hidden / self-play hidden / dark only / Release build / TEST flags | Pass | `aedbbe924` | `origin/qa/cloud-results-1220-release-gate-guest-testing:QA/cloud/shots/release-gate-guest-testing/lk_guest_me.jpg`<br>`origin/qa/cloud-results-1220-release-gate-guest-testing:QA/cloud/shots/release-gate-guest-testing/lk_about.jpg`<br>`origin/qa/cloud-results-1220-release-gate-guest-testing:QA/cloud/shots/release-gate-guest-testing/lk_settings.jpg`<br>`origin/qa/cloud-results-1220-release-gate-guest-testing:QA/cloud/shots/release-gate-guest-testing/lk_appearance_dark_only.jpg` | Release-only guest checks. |
| C01 | Blocked | `aedbbe924` | `origin/qa/cloud-results-1220-release-gate-guest-testing:QA/cloud/shots/release-gate-guest-testing/lk_club_7001_guest.jpg` | Club 7001/7006 login gates. |
| P12 / topic detail | Blocked | `aedbbe924` | `origin/qa/cloud-results-1220-release-gate-guest-testing:QA/cloud/shots/release-gate-guest-testing/lk_topic_992001_load_fail.jpg` | 主题详情加载失败: Release talked to the blocked production host. |
| L-K logged-in test account; r32 composer / member price / 首发价 | LOCAL-only | `aedbbe924` | `origin/qa/cloud-results-1220-release-gate-guest-testing:QA/cloud/release-gate-guest-testing.md` | Needs sign-in. |

### 1.8 `guest-feature-parity-testing` — L-Z guest gap run

Branch `origin/qa/cloud-results-1220-guest-feature-parity-testing` · report `QA/cloud/guest-feature-parity-testing.md` · build `aedbbe924`

| Feature / row | Result | Build SHA | Evidence (branch:path) | Note |
|---|---|---|---|---|
| P07 city-picker | Pass | `aedbbe924` | `origin/qa/cloud-results-1220-guest-feature-parity-testing:QA/cloud/shots/guest-feature-parity-testing/p07_city_picker.jpg` | 切换城市 with hot cities. |
| P07 search-map | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-guest-feature-parity-testing:QA/cloud/shots/guest-feature-parity-testing/p07_search_map.jpg`<br>`origin/qa/cloud-results-1220-guest-feature-parity-testing:QA/cloud/shots/guest-feature-parity-testing/p07_search_map_center_form.jpg` | Stuck on 请先选择搜索中心; pins never load. |
| P09 | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-guest-feature-parity-testing:QA/cloud/shots/guest-feature-parity-testing/p09_all_three_chapters.jpg`<br>`origin/qa/cloud-results-1220-guest-feature-parity-testing:QA/cloud/shots/guest-feature-parity-testing/p09_story_chapters_and_ticket_cta.jpg` | All 3 chapters + chapter 3 body; 已购？去票夹 CTA. |
| P10 list / detail / official detail | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-guest-feature-parity-testing:QA/cloud/shots/guest-feature-parity-testing/p10_activity_list_unavailable.jpg`<br>`origin/qa/cloud-results-1220-guest-feature-parity-testing:QA/cloud/shots/guest-feature-parity-testing/p10_activity_detail_unavailable.jpg`<br>`origin/qa/cloud-results-1220-guest-feature-parity-testing:QA/cloud/shots/guest-feature-parity-testing/p10_official_detail_unavailable.jpg` | `/prod-api/api/official/events: notConfigured`; TEST returns 11 events. |
| P50 | Pass | `aedbbe924` | `origin/qa/cloud-results-1220-guest-feature-parity-testing:QA/cloud/shots/guest-feature-parity-testing/p50_xmas_guest_home.jpg`<br>`origin/qa/cloud-results-1220-guest-feature-parity-testing:QA/cloud/shots/guest-feature-parity-testing/p50_xmas_city_shanghai.jpg` | Guest home entry works; deep link shows 无法打开此页面. |
| P46 | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-guest-feature-parity-testing:QA/cloud/shots/guest-feature-parity-testing/p46_video_bounty_opened.jpg` | Hidden page opens from guest deep link. |
| P11 | LOCAL-only | `aedbbe924` | `origin/qa/cloud-results-1220-guest-feature-parity-testing:QA/cloud/shots/guest-feature-parity-testing/p11_official_inbox_login_wall.jpg` | Guest login wall. |
| P39 | LOCAL-only | `aedbbe924` | `origin/qa/cloud-results-1220-guest-feature-parity-testing:QA/cloud/shots/guest-feature-parity-testing/p39_notifications_login_wall.jpg` | Guest login wall. |
| Guest launch restore alert | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-guest-feature-parity-testing:QA/cloud/shots/guest-feature-parity-testing/guest_home_restore_alert.jpg` | Fresh install + keychain reset still shows 暂时连不上服务器. |
| Guest home feed | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-guest-feature-parity-testing:QA/cloud/shots/guest-feature-parity-testing/guest_home_empty_feed.jpg` | 推荐主题 empty; TEST list has 14 rows. |
| Logged-in / device rows: P14, P16, P17, P25, P26, P27, P30, P31, P33, P36, P38, P41, P45, P52, P53, C04–C06, C08, C10, C11, C14–C19, C21, C23, M03–M15, M18, S06, S08, S10, V37, V71 | LOCAL-only | `aedbbe924` | `origin/qa/cloud-results-1220-guest-feature-parity-testing:QA/cloud/guest-feature-parity-testing.md` |  |
| Method rows: V09, V39, V40 | Not run | `aedbbe924` | `origin/qa/cloud-results-1220-guest-feature-parity-testing:QA/cloud/guest-feature-parity-testing.md` | SKIPPED. |

### 1.9 `qa-accessibility-test-pass` — G-4 English + accessibility of G-1..G-3 screens

Branch `origin/qa/cloud-results-1220-qa-accessibility-test-pass` · report `QA/cloud/qa-accessibility-test-pass.md` · build `aedbbe924`

| Feature / row | Result | Build SHA | Evidence (branch:path) | Note |
|---|---|---|---|---|
| P01 | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/p01-consent.jpg`<br>`origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/p01-default-newbuild.jpg` | At AX XXXL buttons are below the fold and do not scroll; default size works; English Privacy Policy 'Document not yet provided'. |
| P02 | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/p02-age-alert.jpg`<br>`origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/p02-second-attempt.jpg` | Binary 18; decline not remembered; form clips at AX. r04 passed. |
| S14 | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/p02-under18.jpg` | Only under-18 block. |
| S01 | Pass | `aedbbe924` | `origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/s01-home.jpg`<br>`origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/s01-avatar.jpg` | Tabs visible; no presence dot. Pushes not checked. |
| P05 | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/s01-roam.jpg`<br>`origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/s01-clubs.jpg`<br>`origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/s01-posts.jpg` | Roam / Clubs / Posts sign-in walls. |
| P06 | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/p06-nearby.jpg`<br>`origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/p06-home.jpg` | Nearby events fail (`notConfigured`); AX wrap; Start exploring under the dock. |
| P07 | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/p07-search-submitted.jpg` | English 'Shanghai' → Not found; only All chip. |
| P08 | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/p08-topic-992001.jpg`<br>`origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/p08-topic-993056.jpg` | Content stays Chinese; placeholder cover; title / Sign up clip. |
| P09 | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/p09-chapters.jpg` | All 3 chapters; Play free covers chapter text. |
| P34 | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/p34-seat.jpg`<br>`origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/p34-referral.jpg` | No valid token; seat sheet has a grabber, title overlaps pin. |
| P44 | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/p44-posts.jpg` | Posts sign-in gated; r29 stopped on SMS. |
| C01 | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/c01-clubs.jpg`<br>`origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/c01-club-7006.jpg` | Directory not browsable as guest. |
| P48 | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/p48-topic.jpg`<br>`origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/p48-missing.jpg`<br>`origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/p48-unsupported.jpg` | Links route correctly; Home button clipped at AX; r18 failed on `tab.home`. |
| S02 | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/s02-offline-home.jpg` | Banner + Retry show; truncate at AX; r31 passed. |
| S11 | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/s11-home-xsmall.jpg`<br>`origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/p01-consent.jpg` | AX5 clips tasks; dock VoiceOver labels 'Safari' / 'Two People, Filled'. |
| S12 | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/p08-topic-list.jpg`<br>`origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/p09-chapters-scrolled.jpg` | Chrome English; topic content Chinese; truncation. |
| Maestro r04, r31 | Pass | `aedbbe924` | `origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/maestro-r04-age-alert.jpg`<br>`origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/maestro-r31-offline.jpg` |  |
| Maestro r05, r29 | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/qa-accessibility-test-pass.md` | `ensure-signed-in` needs the SMS bridge. |
| Maestro r08, r18 | Fail | `aedbbe924` | `origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/maestro-r08-topic.jpg`<br>`origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/maestro-r18-topic.jpg` | Assert `tab.home` after a topic push that hides the tab bar. |

## 2. Merged per-feature results (all agents)

**How the merged result is picked.** A Pass counts only when no agent saw a Fail on that feature. Any reproduced Fail makes the row a Fail. A row is **Partial** when the function works but part of it failed, or when only part of it could be checked (each case is explained in the note). ⚠ marks rows where agents reported different cloud results. Agents shown as LOCAL-only or Not run do not count as a conflict.

| ID | Feature (plan §3 / §9) | Merged | ⚠ | Agent results (agent: result @ build) | Note / new failure |
|---|---|---|---|---|---|
| P01 | Launch, consent, privacy sheet (F02) | **Partial** | ⚠ | a11y (G-4): Fail @`aedbbe924`; walkthrough: Pass @`fdc7b6344`; others: Not run | Default size passes on `fdc7b6344` (walkthrough retest; a11y default-size check agrees). At AX XXXL the sheet can't be finished (a11y Fail, QA-209). First-run Fail on `7a8a0fbd7` is superseded. |
| P02 | Age gate (F01) | **Fail** |  | walkthrough: Fail @`fdc7b6344`; a11y (G-4): Fail @`aedbbe924`; others: Not run | QA-208 |
| P03 | Phone/SMS login (F01) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| P04 | Sign in with Apple | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: Not run, S13 perf: Not run |  |
| P05 | Guest browsing, sign-in deferred to join/publish (NATIVE-RULES §3.20) | **Fail** | ⚠ | walkthrough: Fail @`fdc7b6344`; G-2 test-exec: Fail @`7a8a0fbd7`; a11y (G-4): Fail @`aedbbe924`; S13 perf: Pass @`aedbbe924`; others: Not run | S13 perf passed it because home, topics and the roam map opened; three agents fail it on the club / roam / posts login walls (QA-206). |
| P06 | Home feed + hero, menu (F06) | **Fail** | ⚠ | walkthrough: Fail @`fdc7b6344`; G-2 test-exec: Fail @`7a8a0fbd7`; a11y (G-4): Fail @`aedbbe924`; S13 perf: Pass @`aedbbe924`; others: Not run | S13 perf did not check nearby copy; others see a blank or empty 推荐主题 and failed official events (QA-201, QA-222). |
| P07 | Search, results, filters, search map, city picker (F07) | **Fail** | ⚠ | G-2 test-exec: Fail @`7a8a0fbd7`; parity (L-Z): Fail @`aedbbe924`; a11y (G-4): Fail @`aedbbe924`; walkthrough: Pass @`fdc7b6344`; others: Not run | Walkthrough retest did not open the search map; G-2, L-Z and a11y fail on map pins, pinyin and English (QA-223). |
| P08 | Topic list + topic detail, chapters, merchants, report (F36/F10) | **Fail** | ⚠ | G-2 test-exec: Fail @`7a8a0fbd7`; a11y (G-4): Fail @`aedbbe924`; walkthrough: Pass @`fdc7b6344`; S13 perf: Pass @`aedbbe924`; others: Not run | View checks pass in walkthrough / S13; G-2 fails on 更多 (QA-224); a11y on English/AX. |
| P09 | Story paywall for no-ticket viewers | **Fail** |  | walkthrough: Fail @`fdc7b6344`; G-2 test-exec: Fail @`7a8a0fbd7`; parity (L-Z): Fail @`aedbbe924`; a11y (G-4): Fail @`aedbbe924`; others: Not run | QA-207 |
| P10 | Activity list / activity detail / official detail (F10) | **Fail** |  | walkthrough: Fail @`fdc7b6344`; parity (L-Z): Fail @`aedbbe924`; others: LOCAL-only/Not run | QA-201 |
| P11 | Official events inbox/mine (F10; *35问 F21-4, 09-15*: players free sign-up + c… | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| P12 | Sign-up ¥0 / self-play, sessions, participants (F11) | **Blocked** |  | release-gate: Blocked @`aedbbe924`; others: LOCAL-only | Release build could not load topic (QA-203). |
| P13 | Ticket wallet, ticket detail, dynamic code (F12) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| P14 | Orders, order detail, cancel/refund request (F12; *35问 #1/#7, 09-15*) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| P15 | Coupons wallet / detail / QR (F13) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| P16 | Complaint, appeal, my reports, report detail (F12; L16) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| P17 | Invoices + titles (L14; flag `userInvoice`) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| P18 | Team create / join / leave / my teams (F16) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| P19 | Play: start / resume server run (F14) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| P20 | Play: arrive by location (F15) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| P21 | Play: node templates (19, see §3.5) (F15; *节点玩法模板, 09-09*) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| P22 | Play: in-run scan, AR overlay scan (F15/F18; *AR扫码显形kit, 09-22*) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| P23 | Play: unknown outcome (待提交确认) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| P24 | Finish → result / celebrate / leaderboard entry (F17) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| P25 | Free explore: card pack, card detail, 到店三步, shop perk redemption (F18; *自由探索游… | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| P26 | Story game (profile, D20, luck reroll) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| P27 | Shop NPC chat (flag `shopNpcChat`, default off) | **Partial** |  | walkthrough: Pass @`7a9b51379`; others: LOCAL-only | CoreTests only (`canOfferNPCChat` false when flag off); live play entry LOCAL. |
| P28 | Roam: start, map, fog, pause, end (F19; *漫游四模式, 09-09*) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| P29 | Roam POI detail, city-node code, stamp swap (F20) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| P30 | Roam history, passport, record, tools (monthly recap, goals, export; annivers… | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| P31 | Nearby games 组局 | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| P32 | Stamp camera / album / badge wall / 3D badge / object cards (F22) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| P33 | Growth center, leaderboard, character, orient score, collection book (F23 min… | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| P34 | Invite / referral / gift / seat landing (L05 journey) | **Fail** | ⚠ | G-2 test-exec: Fail @`7a8a0fbd7`; a11y (G-4): Fail @`aedbbe924`; walkthrough: Blocked @`fdc7b6344`; others: Not run | Main path needs a valid TEST invite token (Blocked); defects seen with a fake token (QA-226). |
| P35 | Square posts: feed, detail, compose, like, comment, report, block author (F08… | **Fail** |  | walkthrough: Fail @`fdc7b6344`; others: LOCAL-only/Not run | QA-206, QA-213 |
| P36 | My likes / favourites (F08) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| P37 | Messages: list, DM, report, block, blocklist (F24) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| P38 | Group chats / channels (L06 channel-*; *群聊系统, 09-10*) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| P39 | Notifications list + settings (L02) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| P40 | Me, user profile, follow/fans, other-member profile (F03) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| P41 | Profile edit, avatar crop/upload, addresses (F03; L15) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| P42 | Settings, language, about, legal, marketing, privacy, clear cache, logout (F04) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| P43 | Account deletion entry (F05) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| P44 | Pass market, participation list (L12; no sale) | **Fail** |  | walkthrough: Fail @`fdc7b6344`; G-2 test-exec: Fail @`7a8a0fbd7`; a11y (G-4): Fail @`aedbbe924`; others: Not run | QA-206, QA-218 |
| P45 | Points history (L14) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| P46 | Video bounty (L16) | **Fail** |  | walkthrough: Fail @`fdc7b6344`; parity (L-Z): Fail @`aedbbe924`; others: LOCAL-only | QA-217 |
| P47 | Share: posters, ShareLink, save to Photos | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| P48 | Deep links + universal links | **Partial** | ⚠ | a11y (G-4): Fail @`aedbbe924`; walkthrough: Pass @`fdc7b6344`; matrix-batch: Pass @`7a8a0fbd7`; others: Not run | Routing passes (walkthrough, matrix-batch; a11y agrees on routing). a11y Fail is AX clipping of the Home button only. |
| P49 | AR player 显形 (AR app-first) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: Not run, S13 perf: Not run |  |
| P50 | Christmas journey (journey-xmas, journey-xmas-city) | **Pass** |  | parity (L-Z): Pass @`aedbbe924`; others: LOCAL-only | Guest entry from home only; deep link fails (QA-233). |
| P51 | Home scanner 扫一扫 | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| P52 | Widgets, Live Activity, App Intents | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: Not run, S13 perf: Not run, parity (L-Z): LOCAL-only |  |
| P53 | Monthly impact / impact memory (L01 impact-month) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| C01 | Clubs tab, directory, my clubs (F27; F25 directory part) | **Fail** | ⚠ | walkthrough: Fail @`fdc7b6344`; G-2 test-exec: Fail @`7a8a0fbd7`; a11y (G-4): Fail @`aedbbe924`; release-gate: Blocked @`aedbbe924`; others: Not run | release-gate Blocked by the same login wall (QA-206). |
| C02 | Club detail tabs 帖文/活动/概览 (F27) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| C03 | Join public club, welcome, leave (F28) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| C04 | Approval join: apply, owner approve/reject, reapply (F28; doc 11) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| C05 | Club host application / create club (F26) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| C06 | Club edit (F27) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| C07 | Members, member report, member profile (F27) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| C08 | Roles: delegate, revoke, transfer owner (L08 club-roles / club-transfer) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| C09 | Join requests handling (F28) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| C10 | Group code (团码) and on-site check-in (L08 group-code, L09 club-checkin) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| C11 | Club notify (segmented in-app notice) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| C12 | Club posts: compose, comment, like, report, pin, long-post expand | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| C13 | Club channel (进入频道) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| C14 | Workbench, director desk 导演台, club topic detail/story (L09, L10; *俱乐部端重做, 09-… | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| C15 | Event ops: series, capacity, waitlist, cancel occurrence | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| C16 | Customers CRM list/detail | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| C17 | Club settlement / payout | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| C18 | Governance: ban/unban, reports, appeals | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| C19 | Dissolve club + blockers (F29) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| C20 | Club share poster | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| C21 | Club badges, AI plan | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| C22 | Report a club as non-member | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| C23 | Club enroll (报名管理) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| M01 | 成为商家 intro / apply; player→merchant upgrade (F30; doc 15 §2.2; *身份单值, 08-12*) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| M02 | Merchant workbench / home (F30, F32; doc 15 §5) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| M03 | Brand center, decor, gallery, perks, AI role, hours (F31; *商家装修, 09-12*) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| M04 | City node / shop node create (F31) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| M05 | Topic recruitment, merchant apply/info, hosting states (F36; *商家报名流程, 09-03*) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| M06 | Scan redemption 核销 (F18, F34; doc 08 P1-06, doc 09 L07-001) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: Not run, S13 perf: Not run, parity (L-Z): LOCAL-only |  |
| M07 | Ledger, order detail, batch detail (F34) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| M08 | Earnings, income, withdraw (F34; *收款模型, 09-15*) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| M09 | Coop center, list, invite, candidates, nearby, finance (F35) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| M10 | Marketing + AI advisor (F32; *AI店铺参谋, 08-20*) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| M11 | Customers, relation, discover CRM (F33) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| M12 | Published coupons (L13) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| M13 | Publish activity / topic / pricing (F36; L18) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| M14 | Node template editor (19 templates config) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| M15 | Game import 导入游戏 (owner 12-17: own entry) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| M16 | AR model import USDZ/GLB + Quick Look (template author) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| M17 | AR Object Capture | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: Not run, S13 perf: Not run |  |
| M18 | After-sale / refund handling, merchant staff RBAC (doc 14) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| S01 | Tab shell, dock, avatar expand (F01) | **Fail** | ⚠ | walkthrough: Fail @`fdc7b6344`; S13 perf: Pass @`aedbbe924`; a11y (G-4): Pass @`aedbbe924`; others: Not run | a11y / S13 checked the tab bar on the home root only; walkthrough reproduced the dock hiding on push twice (QA-221). |
| S02 | Offline / network states | **Fail** | ⚠ | matrix-batch: Fail @`7a8a0fbd7`; a11y (G-4): Fail @`aedbbe924`; walkthrough: Pass @`fdc7b6344`; others: Not run | Banner shows (walkthrough Pass on `fdc7b6344`); matrix-batch fails retry/overlap on `7a8a0fbd7` (QA-210, QA-227); a11y fails AX truncation. |
| S03 | Release sample-data gate | **Fail** |  | release-gate: Fail @`aedbbe924`; others: Not run | QA-211 |
| S04 | Pop-ups A–F | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: Not run, S13 perf: LOCAL-only |  |
| S05 | Account switch, no leak | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only |  |
| S06 | Token expiry → re-login with context (doc 08 P3-02) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: LOCAL-only, S13 perf: LOCAL-only, parity (L-Z): LOCAL-only |  |
| S07 | Host gating: Debug→TEST, Release never TEST | **Partial** | ⚠ | release-gate: Fail @`aedbbe924`; walkthrough: Pass @`7a9b51379`; S13 perf: Pass @`aedbbe924`; others: Not run | Debug→TEST holds (walkthrough static, S13 perf). Release never reached TEST (plan rule held), but release-gate marks Fail because Release ignores `--e2e-test-host` (QA-203); ios-test-exec found the override flips production gates (QA-202). |
| S08 | Push notifications + tap routing (`MPNotificationTapRouter`) | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: Not run, S13 perf: Not run, parity (L-Z): LOCAL-only |  |
| S09 | Permissions at first use: location, camera, photos, mic, motion, notifications | **Partial** |  | walkthrough: Pass @`fdc7b6344`; others: LOCAL-only/Not run | Guest consent + notification toggles only; camera / mic / motion first-use LOCAL. |
| S10 | Background location + footprint deletion | **LOCAL-only** |  | walkthrough: LOCAL-only, ios-test-exec: Not run, S13 perf: Not run, parity (L-Z): LOCAL-only |  |
| S11 | Accessibility sweep (VoiceOver, AX5, xSmall, Reduce Motion/Transparency, Incr… | **Fail** |  | a11y (G-4): Fail @`aedbbe924`; others: Not run | QA-209, QA-228 |
| S12 | Localization zh/en | **Fail** | ⚠ | a11y (G-4): Fail @`aedbbe924`; walkthrough: Pass @`fdc7b6344`; others: Not run | Walkthrough checked English home chrome only; a11y found Chinese content and truncation (QA-228). |
| S13 | Performance (cold launch, scroll, map) | **Fail** |  | S13 perf: Fail @`aedbbe924`; others: Not run | Restore alert on every cold launch (QA-205); Release blocked (QA-203). |
| S14 | Minor / guardian | **Fail** |  | walkthrough: Fail @`fdc7b6344`; a11y (G-4): Fail @`aedbbe924`; others: Not run | QA-208 |
| V01 | 主题世界 P0.5: node story projection | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V02 | 主题世界 P0.5: at-arrival screen is in-world, not a spec sheet | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V03 | 主题世界 P0.5: theme-specific outcome + fallback copy | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V04 | 主题世界 P0.5: clue-gated nodes + Echo | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V05 | 主题世界 client runtime contract | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V06 | 主题世界 World Home / Journal / Chronicle / Debrief | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V07 | 主题商业网络 player side | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V08 | VEX 通用模组库 plays → node templates | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V09 | 132-page route sweep → native 216-page sweep | **Fail** |  | route-sweep: Fail @`7a8a0fbd7`; others: Not run | QA-200 crash + 65 route FAILs |
| V10 | 有数据态 (worst-case data) walkthrough | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V11 | Pages, not pop-ups | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V12 | Player never sees merchant identity/errors; avatar & name sync | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V13 | Roam fixes | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V14 | Collections merged | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V15 | Play-run owner feedback v3 | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V16 | Club detail by role | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V17 | Unified post composer + UGC media | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V18 | Group-chat extras | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V19 | AI content label + legal copy | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V20 | Story game · character profile 建档 | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V21 | Story game · D20 check, advantage/disadvantage, luck reroll | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V22 | Story game · 精力/幸运 state, opening chapter 序章, non-location play blocks | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V23 | Story game authoring on phone | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V24 | Object card capture → cutout reveal | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V25 | Object album 藏品册 | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V26 | Advanced play runtime: timer, weighted draw, branch, leaderboard, multiplayer… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V27 | Roam exploration memory across sessions/devices | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V28 | Topic leaderboard rule | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V29 | IM unread badge after moderation | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V30 | Stranger DM gate + channels/friends are App-only | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V31 | City orienteering runtime | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V32 | RPG character card + check breakdown | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V33 | Minor mode + guardian authorisation | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V34 | Invoices: titles with masked tax ID, merged multi-order application | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V35 | Human-change scenarios, player run | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V36 | Human-change scenarios, team | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V37 | Human-change scenarios, club host | **LOCAL-only** |  | ios-test-exec: LOCAL-only, parity (L-Z): LOCAL-only |  |
| V38 | Human-change scenarios, content/social | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V39 | 51-group acceptance — groups that apply to the native app | **Not run** |  | ios-test-exec: Not run, parity (L-Z): Not run |  |
| V40 | 51-group cross-product acceptance scope (`修/全产品修复_51组验收对照.md`, 09-13; triage … | **Not run** |  | ios-test-exec: Not run, parity (L-Z): Not run |  |
| V41 | Real-money / device acceptance, iOS v1 form (`修/worktree收口_0915/真钱真机验收清单_5条.m… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V42 | Coop personal reception / club group-code redemption (`修/合作个人核销_真实事务验收.md`, 0… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V43 | Club ↔ merchant collaboration invitations (club side stays in app, OD #3) (`修… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V44 | Pop-up contract acceptance (`修/worktree收口_0915/弹窗合同_盘点.md` + `弹窗合同_验收记录.md`, … | **Fail** |  | route-sweep: Fail @`7a8a0fbd7`; others: Not run | QA-205, QA-224, QA-212 |
| V45 | Player change of plans — H001 refund before start, H002 reschedule, H003 wron… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V46 | Mid-run exits — H007 leave and re-enter, H008 refuse a task, H010 separated f… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V47 | Team edge cases — H011 captain leaves, H012 unpaid member, H013/H014 add/remo… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V48 | Host cannot serve — H019–H026 merchant cannot fulfil, H020/D-01 pause station… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V49 | On-site staff mistakes — H027 verifier removed, H038/H039 wrong redemption, H… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V50 | Support / dispute visibility — H061 support silent, H036 reward dispute, H018… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V51 | Follow / fans lists (0917 #18 "不做"; `问题状态总账_0917.md` A-16) | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V52 | Footprint share card opens that footprint (0917 #17; `修/拍板实施_0917/第二轮拍板_足迹直达跨… | **Not run** |  | ios-test-exec: Not run |  |
| V53 | Cross-device game resume (0917 #22, same report) | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V54 | Roam check-in has no failure state; discovered places per account (`修/拍板实施_09… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V55 | Photo nodes: machine review only (0917 #16; `修/拍板实施_0917/游玩_只机审恢复历史留言.md`, 09… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V56 | Coupon display rules (0917 #6–#8; `修/拍板实施_0917/券_删门槛停发婉拒日期.md`, 09-16) | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V57 | Opt-in to a merchant's messages after order/redemption (0917 #40; `修/拍板实施_091… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V58 | Sign-out failure is not faked (0917 #16; `第二轮拍板_首页搜索退出重试过期换单.md`, 09-17; `51组… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V59 | Game-code coupon goes to the scanning player (0917 #6; `第二轮拍板_俱乐部统计撤销冲回验票券.md… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V60 | Order shows 完成 at the first legal scan, not at finish; play continues (0930 §… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V61 | Opening the scanner, GPS arrival, cancel or bad code never count as first sca… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V62 | Wrong shop / no ticket / someone else's ticket / expired / cancelled / paused… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V63 | Club-led topic: merchant scanning a player ticket is refused → "请扫领队出示的团码"; l… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V64 | Director desk run control: prepare → start (no story roles for ordinary route… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V65 | Two-player team progress + leaderboard readback (68L ROLE03, ROUTE05; 0930 10… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V66 | Member leaves / absent / leader handover / team dissolve (68L EXIT09, ROUTE09) | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V67 | ¥0 unredeemed ticket exits directly (no manual-refund wait), seat released, t… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V68 | Free explore any order, any count (not fixed 4 shops / 4 chapters); progress … | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V69 | Required merchant exits → new sign-ups stop, held tickets stay valid; optiona… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V70 | Reschedule / closure / weather / unplayable on site → player learns where, wh… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V71 | Slow / failed / late responses: qualification 10 s timeout, 401/500, lost sub… | **LOCAL-only** |  | ios-test-exec: LOCAL-only, parity (L-Z): LOCAL-only |  |
| V72 | Dates and counts: China date/weekday across days (no "Los Angeles one day sho… | **Not run** |  | ios-test-exec: Not run |  |
| V73 | Value domains renamed (HP/Luck/action count/items) shown everywhere by the th… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V74 | Zero-value policy: block only / zero-challenge (team total across phones rest… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V75 | Shared-tool economics: pay one of two cost sets, no switch/double charge on r… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V76 | Player wiring defects F01–F07 (10-10): check via Advanced action; album compl… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V77 | Theme HP/Luck ↔ game (TA 09-21/22): first wrong per node free, then `mistakeT… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V78 | Generic backpack: badges (collect only) vs items (use one, negative effect co… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V79 | Replay + history isolation: 继续本局 / 查看结果 / 再玩一次 → new run resets values, inven… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V80 | Generic ending: normal, goal-not-met, failed midway, quit each give a fixed s… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V81 | Generic result card: screen and saved image read the same server result; badg… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V82 | Theme events / auto broadcast for single player (JH §4.6, T01–T06): server-tr… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V83 | 现场感 kits: photoCheck framing overlay (`frameUrl`), compass heading (no permis… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V84 | 预制人生 kits + editor features: profile 建档 (4 questions + avatar), note 留言 (read… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V85 | Story shell: ticket opens straight into story; radar toggles story ↔ map in o… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V86 | Chapter completion rules: ALL / any N / mutually exclusive / extra tasks adva… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V87 | 伏笔 / 思维阁 thoughts: obtain → fulfilled by real walking distance (server-side s… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V88 | Release-blocker regressions found 10-21 (MG): order cancel confirm after leav… | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V89 | Edit after sale: text/images/audio editable, time and place locked; delisted … | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V90 | Cross-surface closed loop: app player ↔ mini-program merchant | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V91 | Official-event missions on the roam map + collective progress | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V92 | Stamp minting rules | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V93 | Server role-boundary negative controls | **LOCAL-only** |  | ios-test-exec: LOCAL-only |  |
| V94 | "Failure shown as empty" sweep | **Fail** |  | route-sweep: Fail @`7a8a0fbd7`; others: Not run | QA-229, QA-216 |

## 3. New failures

Numbered from QA-200 so they do not collide with the QA-0xx/1xx ids already used on `qa/parity-1219`. Where an agent tied a symptom to an existing id, it is named under **Related**. Severity is the highest any agent gave. "Evidence" paths are `branch:path` on the `origin/qa/cloud-results-1220-*` branches.

1. **QA-200 — P0 — `city-stamp` route crashes the app.** (V09)
   - Symptom: opening the city-stamp route as a guest crashes to SpringBoard: `Fatal error: No ObservableObject of type AppSession found`.
   - Steps: Debug build on TEST host, guest → `--debug-open-url` for route id `city-stamp` (V09 sweep).
   - Expected: the stamp camera opens, or a sign-in gate shows. No crash.
   - Evidence: `origin/qa/cloud-results-1220-guest-route-sweep-qa-testing:QA/cloud/shots/guest-route-sweep-qa-testing/v09_city_stamp_crash.jpg`
   - Suspected: `App/SessionRoamMediaViews.swift:56` (`SessionRoamStampCameraView` is built without forwarding `AppSession`).

2. **QA-201 — P0 — Official events are never fetched: activity list, activity detail and official detail are unavailable.** (P10, P06, V09)
   - Symptom: 官方活动暂不可用 / 暂时无法查看此活动 / 活动列表没能打开. Console: `composition refused or failed GET /prod-api/api/official/events: notConfigured`. TEST `GET /api/official/events` returns 11 rows.
   - Steps: guest → `chein://activity/992031`; `chein://mp/pages/activity/list/index`; `chein://mp/pages/activity/official-detail/index?id=993666`; home 附近活动.
   - Expected: sessions, price and nodes for 992031; the official list and detail from TEST.
   - Evidence: `origin/qa/cloud-results-1220-guest-feature-parity-testing:QA/cloud/shots/guest-feature-parity-testing/p10_activity_detail_unavailable.jpg`, `origin/qa/cloud-results-1220-guest-feature-parity-testing:QA/cloud/shots/guest-feature-parity-testing/p10_activity_list_unavailable.jpg`, `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p10_activity_unavailable.jpg`, `origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/p06-nearby.jpg`
   - Suspected: `App/AppCompositionRoot.swift:2597`, `:2610-2611` (no deployment → `notConfigured`); `CheinUI/Sources/L11Checkout/Catalog.swift:83`, `:108` (live path returns `L11UnavailableCheckout`).

3. **QA-202 — P0 — DEBUG TEST-host override makes `ReviewedAreaSwitch.isProduction` false, opening production-only gates.** (S07)
   - Symptom: with the QA-001 default (DEBUG → TEST host), money / merchant / password gates that key off production open, and unconfigured composition is no longer nil. Seen through AppUnit failures.
   - Steps: run `QuestifyAppUnitTests` on iPhone 17 at `aedbbe924`.
   - Expected: the TEST override changes the host only. It does not change which production gates apply.
   - Evidence: `origin/qa/cloud-results-1220-questify-ios-test-execution:QA/cloud/questify-ios-test-execution.md` (New issues, P0)
   - Suspected: `App/ReviewedAreaSwitch.swift:14-18`, `App/E2ETestHostOverride.swift:22-26`.
   - Related: QA-001.

4. **QA-203 — P0 (test infra) — Release build ignores `--e2e-test-host`, so Release cannot be tested on TEST.** (S07, S03, S13, L-K)
   - Symptom: the Release launch with `--e2e-test-host` opens TLS to `www.chengyinhub.com`. Topic and club reads never reach TEST. S13 Release metrics and r32 were blocked for the same reason.
   - Steps: build Release, launch with `--e2e-test-host https://…instabox.tech`, open `chein://topic/992001`.
   - Expected: owner decision needed. Either a Release-config QA build that honours the TEST host, or an agreed way to run L-K / S13 Release without production. The plan rule "Release never TEST" itself held.
   - Evidence: `origin/qa/cloud-results-1220-release-gate-guest-testing:QA/cloud/shots/release-gate-guest-testing/lk_topic_993056_load_fail.jpg`
   - Suspected: `App/E2ETestHostOverride.swift:6`, `App/RegionalLaunchConfiguration.swift:12`, `Config/Release.xcconfig:8`.

5. **QA-204 — P0 — Newest `qa/parity-1219` (`7a9b51379`) did not compile.** (build) — **already fixed on the base by `c1ea41e2f`**
   - Symptom: `App/ReviewedProductionRoutes.swift:258:25: error: invalid redeclaration of 'acceptsInboxRead(_:baseURL:token:)'`.
   - Steps: Debug build of `7a9b51379` for iPhone 17.
   - Expected: build succeeds.
   - Evidence: `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/qa-feature-walkthrough-testing.md` (Retest)
   - Suspected: `App/ReviewedProductionRoutes.swift:183`, `:258`. `c1ea41e2f` drops the duplicate (QA-112). Rerun the walkthrough retest on a build at or after `c1ea41e2f`.

6. **QA-205 — P1 — A signed-out cold launch shows the session-restore alert.** (P05, S13, V44, r04/r18/r31)
   - Symptom: 暂时连不上服务器 / 你在这台设备上的登录仍然保留 appears on a fresh install, after a keychain reset and after a simulator reboot. It covers `tab.home` and stops Maestro r18, r31 and (first run) r04. TEST reads return 200.
   - Steps: uninstall, reset the keychain, launch Debug on the TEST host as a guest.
   - Expected: no restore alert when no session was stored.
   - Evidence: `origin/qa/cloud-results-1220-guest-feature-parity-testing:QA/cloud/shots/guest-feature-parity-testing/guest_home_restore_alert.jpg`, `origin/qa/cloud-results-1220-s13-performance-profiling-and-metrics:QA/cloud/shots/s13-performance-profiling-and-metrics/s13-cold-launch-restore-alert.jpg`, `origin/qa/cloud-results-1220-qa-matrix-feature-batch-testing:QA/cloud/shots/qa-matrix-feature-batch-testing/r18_fail_restore_alert.jpg`
   - Suspected: `App/AppSession.swift:7466-7467`, `App/SessionRestorationRetrySection.swift:66-73`, `App/QuestifyApp.swift:420`.
   - Note: the walkthrough retest on `fdc7b6344` says the alert did not cover home in r04. Recheck on the newest build.

7. **QA-206 — P1 — Guests cannot browse clubs, roam or posts.** (P05, C01, P35, P44)
   - Symptom: 俱乐部 → 登录后查看我的俱乐部; `chein://club/7006` → 登录后查看俱乐部; 漫游 → 登录后开始漫游; 帖文 → 登录后查看和发布帖文. `POST /api/club/list` returns 200. `posts.pass` is unreachable.
   - Steps: guest → each tab; `chein://club/7006`.
   - Expected (plan P05/C01/P35): guests can browse the club directory, roam and the latest posts. Sign-in is asked only at join or publish.
   - Evidence: `origin/qa/cloud-results-1220-qa-feature-test-execution:QA/cloud/shots/qa-feature-test-execution/c01_clubs_login_wall.jpg`, `origin/qa/cloud-results-1220-qa-feature-test-execution:QA/cloud/shots/qa-feature-test-execution/p05_roam_login_wall.jpg`, `origin/qa/cloud-results-1220-qa-feature-test-execution:QA/cloud/shots/qa-feature-test-execution/p44_posts_login_wall.jpg`
   - Suspected: `CheinUI/Sources/L01Frame/L01Clubs.swift:80-83`, `:100-103`; `CheinUI/Sources/L08Clubs/ClubDetail.swift:367`; `CheinUI/Sources/L01Frame/L01Roam.swift:107-112`; `CheinUI/Sources/L01Frame/L01PostFeed.swift:137`, `:193-194`.

8. **QA-207 — P1 — The story paywall leaks every chapter to a no-ticket guest.** (P09)
   - Symptom: on topic 992001 a guest sees all 3 chapter titles plus real chapter 2 and 3 body text, stations and game counts. No skeletons. The story tab shows 已购？去票夹. 开始这一章 on a locked chapter → 链接已失效.
   - Steps: guest → `chein://topic/992001` → 剧情.
   - Expected: chapter 1 plus skeleton later chapters. No buy CTA on iOS v1.
   - Evidence: `origin/qa/cloud-results-1220-guest-feature-parity-testing:QA/cloud/shots/guest-feature-parity-testing/p09_chapter3_real_description.jpg`, `origin/qa/cloud-results-1220-guest-feature-parity-testing:QA/cloud/shots/guest-feature-parity-testing/p09_story_chapters_and_ticket_cta.jpg`, `origin/qa/cloud-results-1220-qa-feature-test-execution:QA/cloud/shots/qa-feature-test-execution/p09_chapter2_start_invalid_link.jpg`
   - Suspected: `CheinUI/Sources/L17Topics/Topics.swift:1045`, `:1521-1526`, `:1557`; `App/TopicDetailView.swift:1111-1136`; `Core/TopicContracts.swift:573-578`; `CheinUI/Sources/L10Teams/TopicStoryView.swift:96`.

9. **QA-208 — P1 — The age gate has only two bands and does not remember a decline.** (P02, S14)
   - Symptom: 你已年满 18 周岁吗？ is a yes/no 18 check. 未满 18 周岁 → 暂时无法注册, and the next 登录 asks again.
   - Steps: guest → 登录城瘾 → 未满 18 周岁 → 返回 → 登录城瘾.
   - Expected (OD #22): under 14 blocked, 14–17 guardian authorisation, unknown age not treated as adult, and the decline remembered.
   - Evidence: `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p02_decline_asked_again.jpg`, `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_s14_under18.jpg`
   - Suspected: `CheinUI/Sources/L01Frame/L01Login.swift:67` (only adult is stored), `:84-86`.
   - Related: QA-010 (decline memory), OD #22.

10. **QA-209 — P1 — At Accessibility XXXL a guest cannot finish or decline the consent sheet.** (P01, S11)
    - Symptom: the consent body does not scroll. The title is off-screen and 同意 / 暂不 sit below the fold.
    - Steps: `QA_CTSIZE=AccessibilityXXXL`, `--uitesting-usage-consent-pending`, launch.
    - Expected: the sheet scrolls and both buttons can be reached.
    - Evidence: `origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/p01-consent.jpg`
    - Suspected: `App/UsageConsentGateView.swift:60` (non-scrolling `VStack`).

11. **QA-210 — P1 — 重试连接 clears `--e2e-force-offline`, and force-offline does not block requests.** (S02, V94)
    - Symptom: tapping 重试连接 on an online simulator hides the forced offline banner. While forced offline, topic reads (`info-to-user` 200) and `GET /api/v1/community/posts/1` still go through.
    - Steps: launch with `--e2e-force-offline` → home → 重试连接; open topic 992001 or post 1.
    - Expected: force-offline simulates offline for both the banner and the transport.
    - Evidence: `origin/qa/cloud-results-1220-qa-matrix-feature-batch-testing:QA/cloud/shots/qa-matrix-feature-batch-testing/s02_after_retry.jpg`
    - Suspected: `App/OfflineCapsule.swift:42` (`recheck()` ignores `simulateOffline`), `App/NativeSessionServices.swift:21`.

12. **QA-211 — P1 — Release guest home shows hard-coded sample data.** (S03)
    - Symptom: the Christmas rail shows `3 座城、28 棵树`, `上海 · 外滩到武康路`, `12 棵树`. The Christmas intro shows prototype counts and `已点亮 2`. The bell badge shows `3` from `L02Notice.seed`.
    - Steps: Release build, guest, cold launch (production reads blocked).
    - Expected: no sample data in Release. Show empty or failed states instead.
    - Evidence: `origin/qa/cloud-results-1220-release-gate-guest-testing:QA/cloud/shots/release-gate-guest-testing/lk_home_xmas_sample.jpg`, `origin/qa/cloud-results-1220-release-gate-guest-testing:QA/cloud/shots/release-gate-guest-testing/lk_xmas_intro_sample.jpg`, `origin/qa/cloud-results-1220-release-gate-guest-testing:QA/cloud/shots/release-gate-guest-testing/lk_guest_notifications.jpg`
    - Suspected: `CheinUI/Sources/L01Frame/L01HomeFeed.swift:384`, `:416`, `:927`; `CheinUI/Sources/L05Journey/JourneyXmas.swift:209-214`; `CheinUI/Sources/L02Discover/Session.swift:67`, `Fixtures.swift:365`.

13. **QA-212 — P1 — The clubs list fails for guests: `俱乐部列表加载失败`.** (V09, V44)
    - Symptom: routes `clubs` / `club-mine` → 俱乐部列表加载失败. Log: `POST /prod-api/api/club/home: notConfigured`.
    - Steps: guest → `--debug-open-url` route `clubs`.
    - Expected: the club directory from TEST (see QA-206), or a sign-in gate.
    - Evidence: `origin/qa/cloud-results-1220-guest-route-sweep-qa-testing:QA/cloud/shots/guest-route-sweep-qa-testing/v09_clubs_list_failed.jpg`
    - Suspected: `Core/ClubService.swift:19`, `CheinUI/Sources/L08Clubs/ClubRest.swift:561`.

14. **QA-213 — P1 — The square / post feed says 社区暂未开放 while `communityPostRead` is true.** (V09, P35)
    - Steps: guest → routes `square`, `post-feed`, `post-compose`.
    - Expected: the post feed is readable when the flag is on.
    - Evidence: `origin/qa/cloud-results-1220-guest-route-sweep-qa-testing:QA/cloud/guest-route-sweep-qa-testing.md` (V09 table)
    - Suspected: `CheinUI/Sources/L02Discover/Square.swift:370`, `CheinUI/Sources/L06Messages/PostViews.swift:117`.

15. **QA-214 — P1 — Guests can open publish and notify editors with no sign-in gate.** (V09)
    - Symptom: `publish-activity`, `publish-topic`, `project-edit`, `publish-map` and `club-notify` open their editors. `club-create` and `club-edit` stay on a skeleton.
    - Steps: guest → `--debug-open-url` for each route.
    - Expected: a sign-in gate before any editor.
    - Evidence: `origin/qa/cloud-results-1220-guest-route-sweep-qa-testing:QA/cloud/guest-route-sweep-qa-testing.md` (New issues)
    - Suspected: route destinations in `CheinUI/Sources/CheinRoute/CheinRoute.swift` (no file:line given).

16. **QA-215 — P1 — Mini-program member pages say 该页面暂未开放.** (V09)
    - Symptom: `me`, `login`, `onb-account` and `follow-list` (`pages/member/index/index` when not a root-tab switch) show 该页面暂未开放. `invoice-*` show the same while `userInvoice` is true (P2).
    - Steps: guest → `--debug-open-url` for each route.
    - Expected: the member page or a sign-in gate; invoices follow the flag.
    - Evidence: `origin/qa/cloud-results-1220-guest-route-sweep-qa-testing:QA/cloud/guest-route-sweep-qa-testing.md` (V09 table)
    - Suspected: `App/MPReviewedPageScreen.swift:227`.

17. **QA-216 — P1 — Official route always shows 线路加载失败 and sends no request.** (V94, V09)
    - Symptom: id `1` and `99999999`, online and offline, all show `线路加载失败` + `重试`, with no `[E2E]` request line.
    - Expected: three states (failure / no permission / real empty), and 重试 sends a new request.
    - Evidence: `origin/qa/cloud-results-1220-guest-route-sweep-qa-testing:QA/cloud/shots/guest-route-sweep-qa-testing/v94_official_route_failed.jpg`
    - Suspected: `CheinUI/Sources/L03RoamLive/L03Model.swift:652`, `App/OfficialRouteViews.swift:38`.

18. **QA-217 — P1 — Hidden-in-v1 video bounty opens from a deep link.** (P46)
    - Steps: guest → `chein://mp/subpackageA/pages/video-bounty/index`.
    - Expected: no entry from 我, search or a deep link (shows 无法打开此页面).
    - Evidence: `origin/qa/cloud-results-1220-guest-feature-parity-testing:QA/cloud/shots/guest-feature-parity-testing/p46_video_bounty_opened.jpg`, `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p46_video_bounty.jpg`
    - Suspected: `Core/MiniProgramPageLink.swift:27`, `CheinUI/Sources/CheinRoute/CheinRoute.swift:61`.

19. **QA-218 — P1 — The pass market fails with 加载失败 instead of 通行证暂未开放.** (P44)
    - Steps: guest → pass deep link (`market`, `market-membership`).
    - Expected: 通行证暂未开放, with no sale.
    - Evidence: `origin/qa/cloud-results-1220-qa-feature-test-execution:QA/cloud/shots/qa-feature-test-execution/p44_pass_load_failed.jpg`
    - Suspected: `App/PassMarketViews.swift:301-310`, `CheinUI/Sources/L12Passes/Copy.swift:153`.

20. **QA-219 — P1 — ProjectEdit chapter contract regressions (Core tests).** (M14, editor)
    - Symptom: chapter decode throws `invalidDraft`, `allowDiscard` is lost (nil, expected true), and the v2 story payload now carries `advancedConfigJson`.
    - Steps: `swift test --disable-sandbox` at `aedbbe924`.
    - Expected: the 3 tests pass.
    - Evidence: `origin/qa/cloud-results-1220-questify-ios-test-execution:QA/cloud/questify-ios-test-execution.md` (Core tests)
    - Suspected: `Tests/CoreTests/ProjectEditChapterAuthoringTests.swift:27`, `:84`; `Tests/CoreTests/ProjectStoryVariableInsertionTests.swift:141` (product code under `Core/` ProjectEdit).

21. **QA-220 — P1 — AppUnit failures: hosted navigation `InvalidTransition`, a hang, and the AR GLB upload name.**
    - Symptom: 45 of 8072 failed. Roam / friend-directory hosted pushes fail with `InvalidTransition` on iOS 27.2. `OwnMediaModelPreviewHostTests…ExplicitRetry` hangs past 2 min. GLB upload name is `UUID-cat.glb`, expected `cat.glb`. P2s: profile readers make 0 requests, roam received stamps make 2 requests (expected 1), design-token RGB drift, and the deregistration state is `freshLogin` (expected `pending`).
    - Steps: `QuestifyAppUnitTests` on iPhone 17 at `aedbbe924`.
    - Evidence: `origin/qa/cloud-results-1220-questify-ios-test-execution:QA/cloud/questify-ios-test-execution.md` (QuestifyAppUnitTests table)
    - Suspected: `Tests/AppUnitTests/TemplateScanModelPipelineTests.swift:37`, `RoamHomeResumeEntryRecoveryTests.swift`, `OwnMediaModelPreviewHostTests.swift`, `AssetPointsAndOrderCancellationSectionViewTests.swift:273`, `DesignSystemTokenMappingTests.swift:162-222`. Six Core money-format tests (`0` vs `0.00`, unknown → `0` not `—`) look stale, but unknown money rendering `0` may be a real bug: `Core/TopicPricingXcx.swift:113-122`.

22. **QA-221 — P2 — The tab dock hides on every push.** (S01)
    - Steps: guest home → 推荐主题.
    - Expected: the system TabView stays visible on pushes.
    - Evidence: `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_s01_topic_push_dock_hidden.jpg`
    - Suspected: `CheinUI/Sources/L01Frame/Session.swift:236`, `CheinUI/Sources/L01Frame/Shell.swift:55`.
    - Note: this also makes Maestro r08 and r18 fail on `tab.home` after a topic deep link.

23. **QA-222 — P2 — Home feed gaps: empty or blank 推荐主题, no nearby card, wrong copy, no 长期开放.** (P06)
    - Symptom: 推荐主题 is empty although TEST `/api/topic/list` has 14 rows (`aedbbe924`), or the rail image is blank (`fdc7b6344`). 附近活动 is absent. The nearby empty copy is 附近暂时没有主题. Null-date topics omit 长期开放.
    - Evidence: `origin/qa/cloud-results-1220-guest-feature-parity-testing:QA/cloud/shots/guest-feature-parity-testing/guest_home_empty_feed.jpg`, `origin/qa/cloud-results-1220-qa-feature-walkthrough-testing:QA/cloud/shots/qa-feature-walkthrough-testing/retest_p06_home_blank_rail.jpg`, `origin/qa/cloud-results-1220-qa-feature-test-execution:QA/cloud/shots/qa-feature-test-execution/p06_topic_list_no_longterm.jpg`
    - Suspected: `CheinUI/Sources/L02Discover/HomeFeed.swift:895`, `CheinUI/Sources/L01Frame/L01HomeFeed.swift:905`, `App/TopicBrowserView.swift:180`.

24. **QA-223 — P2 — Search gaps: search map has no pins, pinyin does not match, English 'Shanghai' finds nothing.** (P07)
    - Symptom: the map from search shows 查看全部 0 个结果, or stays on 请先选择搜索中心. `sh` → 没有找到. In English, 'Shanghai' → Not found with only the All chip.
    - Evidence: `origin/qa/cloud-results-1220-qa-feature-test-execution:QA/cloud/shots/qa-feature-test-execution/p07_search_map_zero_pins.jpg`, `origin/qa/cloud-results-1220-guest-feature-parity-testing:QA/cloud/shots/guest-feature-parity-testing/p07_search_map_center_form.jpg`, `origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/p07-search-submitted.jpg`
    - Suspected: `CheinUI/Sources/L02Discover/MapCity.swift`, `Core/MapAddressMatch.swift:7-13`, `CheinUI/Sources/L02Discover/Search.swift`.

25. **QA-224 — P2 — Topic 更多 does not open the more menu (no 举报).** (P08, V44)
    - Steps: guest → `chein://topic/992001` → tap 更多.
    - Evidence: `origin/qa/cloud-results-1220-qa-feature-test-execution:QA/cloud/shots/qa-feature-test-execution/p08_more_tap_no_sheet.jpg`
    - Suspected: `CheinUI/Sources/L17Topics/Topics.swift:350`, `:383-395`.

26. **QA-225 — P2 — Guest 立即报名 opens 场次暂未开放 and never asks to sign in.** (P05, P12)
    - Steps: guest → topic 993056 → 立即报名.
    - Evidence: `origin/qa/cloud-results-1220-qa-feature-test-execution:QA/cloud/shots/qa-feature-test-execution/p05_signup_no_login_prompt.jpg`
    - Suspected: `CheinUI/Sources/L17Topics/Topics.swift:2093`.

27. **QA-226 — P2 — Seat and referral landing issues.** (P34)
    - Symptom: an invalid seat token still shows 朋友邀请你同行 with a blank inviter. The seat sheet has a grabber and its title overlaps the pin at AX. The login gate from 领取席位 shows 安全存储暂不可用，请重试。
    - Steps: guest → `chein://seat/<token>` → 领取席位.
    - Evidence: `origin/qa/cloud-results-1220-qa-feature-test-execution:QA/cloud/shots/qa-feature-test-execution/p34_seat_login_gate.jpg`, `origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/p34-seat.jpg`
    - Suspected: `Resources/Localizable.xcstrings:190279`, `:16855`; `Core/JourneyLoopSource.swift:679`.
    - Note: a valid TEST invite token is still needed to check the inviter display.

28. **QA-227 — P2 — The offline banner covers header controls on 推荐主题 and topic detail.** (S02)
    - Evidence: `origin/qa/cloud-results-1220-qa-matrix-feature-batch-testing:QA/cloud/shots/qa-matrix-feature-batch-testing/s02_topics_banner_overlap.jpg`, `origin/qa/cloud-results-1220-qa-matrix-feature-batch-testing:QA/cloud/shots/qa-matrix-feature-batch-testing/s02_topic_offline_overlap.jpg`
    - Suspected: `App/OfflineCapsule.swift:106`, `CheinUI/Sources/L02Discover/TopicActivity.swift:116`, `CheinUI/Sources/L17Topics/Topics.swift:552`.
    - Related: QA-043.

29. **QA-228 — P2 — English and AX defects across guest screens.** (S11, S12)
    - Symptom: topic titles, chips and chapter rows stay Chinese under `-AppleLanguages (en)`. At AX the city chip, Filter, Sign up, Retry and tab labels clip, wrap mid-word or sit under the dock. VoiceOver reads the Roam dock icon as "Safari" and Clubs as "Two People, Filled". The English Privacy Policy shows "Document not yet provided".
    - Evidence: `origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/p08-topic-992001.jpg`, `origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/s02-offline-home.jpg`, `origin/qa/cloud-results-1220-qa-accessibility-test-pass:QA/cloud/shots/qa-accessibility-test-pass/p06-home.jpg`
    - Suspected: `CheinUI/Sources/L01Frame/L01Dock.swift:18`, `CheinUI/Sources/L10Teams/TopicDetailView.swift`, `Resources/Localizable.xcstrings`.

30. **QA-229 — P2 — No-permission and failure states are not separated on guest screens (V94).**
    - Symptom: my-projects, club-enroll, address-list and leaderboard show the same sign-in gate online and offline, with no 重试. Nearby has different offline copy. Post detail had one TLS `-1200` failure.
    - Evidence: `origin/qa/cloud-results-1220-guest-route-sweep-qa-testing:QA/cloud/shots/guest-route-sweep-qa-testing/v94_my_projects_offline.jpg`, `origin/qa/cloud-results-1220-guest-route-sweep-qa-testing:QA/cloud/shots/guest-route-sweep-qa-testing/v94_leaderboard_offline_signin.jpg`, `origin/qa/cloud-results-1220-guest-route-sweep-qa-testing:QA/cloud/shots/guest-route-sweep-qa-testing/v94_nearby_offline.jpg`
    - Suspected: L17 `Projects.swift`, L16 `L16GrowKit.swift` (per plan V94).

31. **QA-230 — P2 — Messages show 消息暂不可用 to guests.** (V09)
    - Symptom: `channel`, `im-*` and `channel-*` show 消息暂不可用 instead of a sign-in or closed-page result.
    - Evidence: `origin/qa/cloud-results-1220-guest-route-sweep-qa-testing:QA/cloud/guest-route-sweep-qa-testing.md` (V09 table)

32. **QA-231 — P2 — Club and home deep-link paths disagree.** (V09, V44)
    - Symptom: `chein://club/7006` shows 登录后查看俱乐部, while `chein://mp/pages/club/detail/index?id=7006` shows club 7006 with 加入. `chein://mp/pages/index/index` opens a different home (`你好` / `我的票夹`).
    - Evidence: `origin/qa/cloud-results-1220-guest-route-sweep-qa-testing:QA/cloud/shots/guest-route-sweep-qa-testing/v09_club_7006_mp.jpg`, `origin/qa/cloud-results-1220-guest-route-sweep-qa-testing:QA/cloud/shots/guest-route-sweep-qa-testing/v09_club_7006_chein_scheme.jpg`, `origin/qa/cloud-results-1220-guest-route-sweep-qa-testing:QA/cloud/shots/guest-route-sweep-qa-testing/v09_mp_home_guest_tickets.jpg`

33. **QA-232 — P2 — A hidden merchant deep link lands on the legacy home shell (Release).**
    - Evidence: `origin/qa/cloud-results-1220-release-gate-guest-testing:QA/cloud/shots/release-gate-guest-testing/lk_merchant_deeplink.jpg`
    - Suspected: `Core/PlayerLaunch.swift:19`.

34. **QA-233 — P3 — Deep-link misroutes.** (V09, P50)
    - Symptom: `coupon-detail` → 我发布的优惠券. `city-picker` → search. `notifications`, `scan-entry`, `xmas-intro`, `journey-xmas`, `journey-xmas-city`, `onb-hero`, `onb-location` and `widgets-gallery` → MP home. `chein://mp/subpackageJourney/pages/xmas/index` → 无法打开此页面. Guests see the `pass-reveal` 赢取你的钥匙 animation.
    - Evidence: `origin/qa/cloud-results-1220-guest-feature-parity-testing:QA/cloud/shots/guest-feature-parity-testing/p50_xmas_deeplink_failed.jpg`, `origin/qa/cloud-results-1220-guest-route-sweep-qa-testing:QA/cloud/guest-route-sweep-qa-testing.md`
    - Suspected: `Core/MiniProgramPages.swift:207`, `CheinUI/Sources/CheinRoute/CheinRoute.swift:103`.

35. **QA-234 — P3 — Test infrastructure and observability.**
    - Maestro r08 and r18 assert `tab.home` after a topic push that hides the tab bar. r05 and r29 need the SMS bridge, so they cannot run as guest (`e2e/maestro/qa-matrix` on `origin/qa/matrix-1219`).
    - r32 sample asserts pass vacuously when clubs are gated and topics fail to load.
    - The `launch.coldStart` signpost does not appear in the simulator log stream (`Core/JourneySignposts.swift:66`, `App/MetricKitReporter.swift:93`). Instruments attach hangs on the iPhone 17 simulator.
    - A missing topic id logs HTTP 200, with the 404 only in the body (`App/E2ETestHostOverride.swift:57`).
    - TEST `shopNpcChat=true`, while the plan says shop NPC is not in v1 (OD #34).
    - CheinUI `swift test` on macOS compiles iOS 26 APIs (`CheinUI/Sources/L17Topics/Chrome.swift:801-803`).

## 4. Tally (202 plan features)

**Overlapping counts.** A feature can have both a Pass and a Fail from different agents.

| Bucket | Count | Feature ids |
|---|---|---|
| ≥ 1 Pass from any agent | 13 | P01, P05, P06, P07, P08, P27, P48, P50, S01, S02, S07, S09, S12 |
| ≥ 1 Fail from any agent | 25 | P01, P02, P05, P06, P07, P08, P09, P10, P34, P35, P44, P46, P48, C01, S01, S02, S03, S07, S11, S12, S13, S14, V09, V44, V94 |
| ≥ 1 Blocked from any agent | 3 | P12, P34, C01 |
| Only LOCAL (no cloud result; a logged-in or device tester is needed) | 169 | P/C/M/S: P03, P04, P11, P13, P14, P15, P16, P17, P18, P19, P20, P21, P22, P23, P24, P25, P26, P28, P29, P30, P31, P32, P33, P36, P37, P38, P39, P40, P41, P42, P43, P45, P47, P49, P51, P52, P53, C02, C03, C04, C05, C06, C07, C08, C09, C10, C11, C12, C13, C14, C15, C16, C17, C18, C19, C20, C21, C22, C23, M01, M02, M03, M04, M05, M06, M07, M08, M09, M10, M11, M12, M13, M14, M15, M16, M17, M18, S04, S05, S06, S08, S10; V: 87 rows (V01, V02, V03, V04, V05, V06, V07, V08, V10, V11, V12, V13, V14, V15, V16, V17, V18, V19, V20, V21, V22, V23, V24, V25, V26, V27, V28, V29, V30, V31, V32, V33, V34, V35, V36, V37, V38, V41, V42, V43, V45, V46, V47, V48, V49, V50, V51, V53, V54, V55, V56, V57, V58, V59, V60, V61, V62, V63, V64, V65, V66, V67, V68, V69, V70, V71, V73, V74, V75, V76, V77, V78, V79, V80, V81, V82, V83, V84, V85, V86, V87, V88, V89, V90, V91, V92, V93) |
| Not covered (only SKIPPED / not run by every agent that listed it) | 4 | V39, V40, V52, V72 |
| **Cloud-covered** (≥ 1 Pass / Partial / Fail / Blocked) | **29** | |
| **Not covered by cloud** (only LOCAL + not covered) | **173** | |

**Exclusive counts by merged result (§2).** These add up to 202.

| Merged result | Count |
|---|---|
| Pass | 1 |
| Partial | 5 |
| Fail | 22 |
| Blocked | 1 |
| LOCAL-only | 169 |
| Not run | 4 |
| **Total** | **202** |

Conflicts between agents (⚠): 12 features: P01, P05, P06, P07, P08, P34, P48, C01, S01, S02, S07, S12.

**Follow-ups.** (1) Rerun the guest batches on a build at or after `c1ea41e2f`, since no agent tested it. (2) The local tester owns all 169 LOCAL-only rows, 87 of them V rows. (3) A valid TEST referral / seat token is needed to unblock P34. (4) An owner decision is needed on QA-203 before L-K / S03 / S13 Release can run on TEST.
