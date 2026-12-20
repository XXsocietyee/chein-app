# Cloud QA results — G-2 discovery guest

- Chat slug: `qa-feature-test-execution`
- Date: 2026-12-19, America/Los_Angeles
- App: Questify iOS, `origin/qa/parity-1219` at `7a8a0fbd7`
- Device: iPhone 17 simulator, iOS 27.2, Debug arm64
- Backend: TEST only, `--e2e-test-host https://8120-agqyfqxs5vwolymtoibzq3fhde.instabox.tech`
- Plan: `handoff/FEATURE-WALKTHROUGH-PLAN.md` on `origin/native/launch-1217`, batch G-2
- Session: guest only. Matrix flows `r05`, `r08`, and `r29` require sign-in, so those view checks were run as a guest.
- Screenshots: `QA/cloud/shots/qa-feature-test-execution/`

## Results

| ID | Result | Evidence | Screenshots |
|---|---|---|---|
| P05 | FAIL | Guest can browse home and topics. Roam, clubs, posts, and club 7006 show login walls. 立即报名 opened 场次暂未开放 with no login prompt. 免费开玩 showed the age gate and returned with no login. Seat claim asked 登录后继续 and 暂不登录 returned to the landing. Guest launch also showed 暂时连不上服务器. | `p05_roam_login_wall.jpg`, `p05_signup_no_login_prompt.jpg`, `p05_free_play_age_gate.jpg`, `p05_guest_restore_alert.jpg` |
| P06 | FAIL | Hero and 推荐主题 load. Nearby empty card reads 附近暂时没有主题. 官方活动 shows 活动列表没能打开. Null-date topic 黄浦江风味补给夜行 shows 黄浦区 / 免费 and no 长期开放. | `p06_home_hero.jpg`, `p06_nearby_empty_card.jpg`, `p06_topic_list_no_longterm.jpg`, `p06_official_events_failed.jpg` |
| P07 | FAIL | 上海 search shows 全部 / 主题 12 / 俱乐部 1, chip switch, 筛选, empty 没有找到 + 换个关键词, and the city picker. Search map shows 查看全部 0 个结果. Pinyin `sh` shows 没有找到. | `p07_search_shanghai.jpg`, `p07_chip_club.jpg`, `p07_filter_sheet.jpg`, `p07_empty_results.jpg`, `p07_search_map_zero_pins.jpg`, `p07_pinyin_sh_empty.jpg` |
| P08 | FAIL | View: 992001 shows 3 chapters and description; 993056 has no empty 剧情/路线 headings; sticky CTA clears back. Top-right 更多 did not open the more sheet. Report submit is SIM-L and was not run. | `p08_topic_chapters_and_report.jpg`, `p08_nochapter_no_empty_tabs.jpg`, `p08_more_tap_no_sheet.jpg` |
| P09 | FAIL | Guest 剧情 on 992001 lists chapter 1 and chapter 2. Chapter 2 opens with real story text, characters, and stations. No skeleton placeholders. No buy CTA. 开始这一章 shows 链接已失效. | `p09_story_all_chapters.jpg`, `p09_chapter2_real_body.jpg`, `p09_chapter2_start_invalid_link.jpg` |
| P34 | FAIL | No valid TEST invite token was available. `chein://referral/qa-g2-token` shows 邀请链接无效. `chein://seat/qa-g2-token` shows 朋友邀请你同行 with a blank inviter. 领取席位 asks login and also shows 安全存储暂不可用. No purchase. | `p34_referral_invalid.jpg`, `p34_seat_landing.jpg`, `p34_seat_login_gate.jpg` |
| P44 | FAIL | Guest 帖文 is a login wall, so `posts.pass` is unreachable. Pass deeplink opens 通行证 with 加载失败. No 首发价 and no 通行证暂未开放. Signed-in pass market stays LOCAL. | `p44_posts_login_wall.jpg`, `p44_pass_load_failed.jpg` |
| C01 | FAIL | Guest 俱乐部 tab shows only 登录后查看我的俱乐部. Club 7006 deeplink shows 登录后查看俱乐部. Search can still show 夜上海滨江夜行队 after `POST /api/club/list` 200. | `c01_clubs_login_wall.jpg`, `c01_club_7006_login_wall.jpg` |

Rows outside G-2 were not in this batch. Logged-in rows stay LOCAL for the local tester.

## New issues

| Severity | Where | What | File:line |
|---|---|---|---|
| P1 | Guest 俱乐部 tab | Signed-out live clubs return early and show 登录后查看我的俱乐部, so the guest directory never loads even though `POST /api/club/list` returns 200. | `CheinUI/Sources/L01Frame/L01Clubs.swift:80-83`, `CheinUI/Sources/L01Frame/L01Clubs.swift:100-103` |
| P1 | Club 7006 deeplink | Guest club detail shows 登录后查看俱乐部. | `CheinUI/Sources/L08Clubs/ClubDetail.swift:367` |
| P1 | Topic 992001 剧情 | Guest story tab renders every chapter card. Paywall is appended after that list, and later chapters are not skeleton placeholders. | `App/TopicDetailView.swift:1111-1136`, `Core/TopicContracts.swift:573-578` |
| P1 | Pass deeplink | Guest pass market fails with 加载失败 instead of 通行证暂未开放. | `App/PassMarketViews.swift:301-310`, `CheinUI/Sources/L12Passes/Copy.swift:153` |
| P1 | Guest 帖文 | Signed-out posts tab stops at 登录后查看和发布帖文, so the pass entry is unreachable. | `CheinUI/Sources/L01Frame/L01PostFeed.swift:137`, `CheinUI/Sources/L01Frame/L01PostFeed.swift:193-194`, `CheinUI/Sources/L01Frame/L01PostFeed.swift:336` |
| P2 | Guest roam | Roam tab is a login wall: 登录后查看 / 登录后开始漫游. | `CheinUI/Sources/L01Frame/L01Roam.swift:107-112` |
| P2 | Topic 993056 立即报名 | Guest signup opens 场次暂未开放 and does not ask to sign in. | `CheinUI/Sources/L17Topics/Topics.swift:2093` |
| P2 | Home nearby / 官方活动 | Nearby empty copy is 附近暂时没有主题. Official events request fails as `GET /prod-api/api/official/events: notConfigured`. | `CheinUI/Sources/L02Discover/HomeFeed.swift:895`, `App/AppCompositionRoot.swift:2597` |
| P2 | Topic list dates | Null-date topic cards omit 长期开放. The copy exists in the topic browser and home feed. | `CheinUI/Sources/L01Frame/L01HomeFeed.swift:905`, `App/TopicBrowserView.swift:180` |
| P2 | Search map | Map opened from search shows 查看全部 0 个结果 while the 上海 list has results. | — |
| P2 | Search pinyin | Query `sh` shows 没有找到. Client pinyin match exists for map places, and this search did not match 上海. | `Core/MapAddressMatch.swift:7-13` |
| P2 | Topic 更多 | Live topic detail shows the 更多 ellipsis, and the tap did not present the more menu with 举报. | `CheinUI/Sources/L17Topics/Topics.swift:350`, `CheinUI/Sources/L17Topics/Topics.swift:383-395` |
| P2 | Guest launch | Guest launch shows the restore alert 暂时连不上服务器. | `App/SessionRestorationRetrySection.swift:66-73`, `Resources/SessionRestorationRetry.xcstrings:36-48` |
| P2 | Login gate | Seat claim login screen shows 安全存储暂不可用，请重试。 | `Resources/Localizable.xcstrings:16855` |
| P3 | Referral landing | Invalid TEST token `qa-g2-token` shows 邀请链接无效 after `POST /api/referral/landing/referral` 200. A valid TEST token was not available, so inviter display was not verified. | `Resources/Localizable.xcstrings:190432`, `Core/JourneyLoopSource.swift:679` |
| P3 | Seat landing | Invalid seat token still shows 朋友邀请你同行 with a blank inviter. | `Resources/Localizable.xcstrings:190279` |
| P3 | Chapter 2 start | Guest 开始这一章 on locked chapter 2 shows 链接已失效. | `CheinUI/Sources/L10Teams/TopicStoryView.swift:96` |
