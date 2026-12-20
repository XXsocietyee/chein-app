# L-Z guest gap run — guest-feature-parity-testing

| Field | Value |
|---|---|
| Date | 2026-12-19 / 2026-12-20 PT |
| Chat slug | `guest-feature-parity-testing` |
| Agent | `bc-fc8cdb6a-6dbc-405e-bd10-6224e1e5fbee` |
| App SHA (run 1) | `aedbbe924ca431f905cdf30e3ef448bd9e06cf34` (`origin/qa/parity-1219`) |
| Plan | `handoff/FEATURE-WALKTHROUGH-PLAN.md` on `origin/native/launch-1217` |
| Backend | TEST only: `https://8120-agqyfqxs5vwolymtoibzq3fhde.instabox.tech` via `--e2e-test-host` |
| Device | iPhone 17 simulator, iOS 26.5, Debug, Xcode 26.6 |
| Role | Guest (CLOUD-G). No SMS login. |
| Shots | `QA/cloud/shots/guest-feature-parity-testing/` |

TEST `/api/config/features` at run start: `drops true`, `clubMembership false`, `shopNpcChat true`, `communityPostRead true`, `communityPostWrite false`, `userInvoice true`, `freeExploreBundle true`, `agePolicy adults`.

## Run 1 — guest rows

| ID | Result | Evidence | Shots |
|---|---|---|---|
| P07 city-picker | PASS | Home city chip opened 切换城市; 上海市 selected; hot cities 上海/北京/杭州/成都/广州/深圳. No `--debug-open-url` route id exists for city-picker. | `p07_city_picker.jpg` |
| P07 search-map | FAIL | `chein://mp/pages/searchmap/index` opened 地图, then stayed on 请先选择搜索中心. Pins never appeared. `POST /api/category/list -> 200`. | `p07_search_map.jpg`, `p07_search_map_center_form.jpg` |
| P09 story paywall 992001 | FAIL | `chein://topic/992001` loaded 外滩钟声 · 老城寻踪三章 (`POST /api/topic/info-to-user -> 200`). All 3 chapter titles showed. Chapter 3 showed real text 在江边的旧仓库里，用骰子决定最后的路线。 Story tab showed 已购？去票夹. | `p09_topic_992001.jpg`, `p09_all_three_chapters.jpg`, `p09_chapter3_real_description.jpg`, `p09_story_chapters_and_ticket_cta.jpg` |
| P10 activity list | FAIL | `chein://mp/pages/activity/list/index` opened 官方活动 with 官方活动暂不可用 on 进行中 / 即将上线 / 已结束. Home 附近活动 showed 活动列表没能打开; 重试 stayed failed. Log: `GET /prod-api/api/official/events: notConfigured`. TEST `GET /api/official/events` returned 11 rows. | `p10_activity_list_unavailable.jpg`, `p10_nearby_list_failed.jpg` |
| P10 activity detail 992031 | FAIL | `chein://activity/992031` showed 暂时无法查看此活动. | `p10_activity_detail_unavailable.jpg` |
| P10 official detail 993666 | FAIL | `chein://mp/pages/activity/official-detail/index?id=993666` showed 官方活动暂不可用. Log: `GET /prod-api/api/official/events/993666: notConfigured`. TEST detail returns 跨年外滩灯火倒计时定向赛. | `p10_official_detail_unavailable.jpg` |
| P50 Christmas journey | PASS | Guest home 圣诞颂歌 opened 选一座城 with live city counts, then 上海 routes. Deep link `chein://mp/subpackageJourney/pages/xmas/index` showed 无法打开此页面. | `p50_xmas_guest_home.jpg`, `p50_xmas_city_shanghai.jpg`, `p50_xmas_deeplink_failed.jpg` |
| P46 video bounty | FAIL | Guest deep link `chein://mp/subpackageA/pages/video-bounty/index` opened 视频悬赏 with 读取失败. Plan expects no entry. | `p46_video_bounty_opened.jpg` |
| P11 official inbox | LOCAL | Guest deep link opened 官方活动邀约 with 登录后查看我的官方活动记录. Feature itself needs a player session. | `p11_official_inbox_login_wall.jpg` |
| P39 notifications | LOCAL | Guest home 通知 opened 登录后查看. | `p39_notifications_login_wall.jpg` |
| Guest launch restore alert | FAIL | Fresh install + keychain reset still showed 暂时连不上服务器 / 你在这台设备上的登录仍然保留. | `guest_home_restore_alert.jpg` |
| Guest home feed | FAIL | After 稍后, 推荐主题 stayed empty. TEST `/api/topic/list` returned 14 rows. | `guest_home_empty_feed.jpg` |

## Run 1 — skipped / LOCAL

Logged-in rows stay with the local tester.

| ID | Result | Evidence |
|---|---|---|
| P14 refund | LOCAL | 我 → 我的订单; needs player 992105 |
| P16 submit | LOCAL | 设置 → 帮助与反馈; needs player |
| P17 invoices | LOCAL | flag `userInvoice`; needs player |
| P25 free explore | LOCAL | 票夹 ticket; needs N6/N7 |
| P26 story game | LOCAL | in-run; needs player ticket |
| P27 shop NPC | LOCAL | free-explore card → shop; needs paid registration |
| P30 roam tools | LOCAL | 漫游护照; needs finished roams |
| P31 nearby games | LOCAL | roam → 附近; needs player + N9 |
| P33 growth | LOCAL | 我 → 成长 |
| P36 likes | LOCAL | 我 → 收藏 |
| P38 group chats rest | LOCAL | 消息 / club channel |
| P41 profile edit | LOCAL | 设置 → 个人资料 |
| P45 points | LOCAL | 我 → 积分 |
| P52 widgets / Live Activity | LOCAL | device + active run |
| P53 monthly impact | LOCAL | 我 |
| C04–C06, C08, C10, C11, C14–C19, C21, C23 | LOCAL | club owner/admin/member |
| M03–M15, M18 | LOCAL | merchant |
| S06 token expiry | LOCAL | expired player token |
| S08 push | LOCAL | device push |
| S10 background location | LOCAL | roam + device |
| V09 216-page sweep | SKIPPED | method row; run 1 opened only the guest gap pages above |
| V39 / V40 51-group methods | SKIPPED | method rows spanning player/device |
| V37 club host changes | LOCAL | club owner |
| V71 late reply after switch | LOCAL | player account switch |

## New issues (run 1)

| Sev | Where | What | file:line |
|---|---|---|---|
| P0 | P10 activity detail | Live `chein://activity/992031` renders 暂时无法查看此活动 instead of sessions/price/nodes. | `CheinUI/Sources/L11Checkout/Catalog.swift:83` (`L11CheckoutRoot` live path returns `L11UnavailableCheckout`); message at `:108` |
| P0 | P10 activity list / official detail | Guest official list and detail fail closed. Console: `composition refused or failed GET /prod-api/api/official/events: notConfigured`. TEST API itself returns 11 events. | `App/AppCompositionRoot.swift:2597` (E2E refuse log); `:2610-2611` (`guard let deployment` else `notConfigured`) |
| P1 | P09 topic 992001 | Guest sees all 3 chapter titles and chapter 3 body text. Plan expects only chapter 1 plus skeleton later chapters. | `CheinUI/Sources/L17Topics/Topics.swift:1521-1526` (story pane lists every `L17Data.chapters` row); paywall helper `Core/TopicContracts.swift:578` |
| P1 | P09 story tab | Guest story pane shows 已购？去票夹. Plan expects no buy CTA on iOS v1. | `CheinUI/Sources/L17Topics/Topics.swift:1557` |
| P1 | P46 video bounty | Hidden-in-v1 page opens from a guest deep link. | `Core/MiniProgramPageLink.swift:27` (`subpackageA/pages/video-bounty/index` is a reviewed open page) |
| P1 | Guest cold launch | Fresh install shows session-restore alert 暂时连不上服务器 even after uninstall + keychain reset. | `App/AppSession.swift:7466-7467`; `App/SessionRestorationRetrySection.swift:73` |
| P2 | Guest home | 推荐主题 empty while TEST topic list has 14 rows. | home feed UI; no topic cards in `guest_home_empty_feed.jpg` |
| P2 | P07 search-map | Page opens, but guest never reaches pins; empty state asks for a search center and the pin list never loads. | `CheinUI/Sources/L02Discover/MapCity.swift` (search-map) |
| P3 | P50 Christmas deep link | Home entry works; `chein://mp/subpackageJourney/pages/xmas/index` shows 无法打开此页面. | `Core/MiniProgramPages.swift:207`; `CheinUI/Sources/CheinRoute/CheinRoute.swift:103` |
