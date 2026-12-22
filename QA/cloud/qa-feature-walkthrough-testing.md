# Cloud QA results — qa-feature-walkthrough-testing

| Field | Value |
|---|---|
| Date | 2026-12-19 / 2026-12-20 (PT) |
| Chat | Qa feature walkthrough testing |
| First-run app | `qa/parity-1219` @ `7a8a0fbd7` |
| Retest app (installed) | `qa/parity-1219` @ `fdc7b6344` |
| Newest parity HEAD | `7a9b51379` — Debug iPhone 17 build **failed** (see New issues) |
| Plan | `handoff/FEATURE-WALKTHROUGH-PLAN.md` on `origin/native/launch-1217` §3 / §5.3 |
| Device | iPhone 17 simulator, iOS 26.5, Debug arm64 |
| Backend | TEST only `--e2e-test-host https://8120-agqyfqxs5vwolymtoibzq3fhde.instabox.tech` |
| Screenshots | `QA/cloud/shots/qa-feature-walkthrough-testing/` |

Logged-in, merchant, owner, and device-only rows are **LOCAL** for the local tester.

## Results (G-1, first run @ `7a8a0fbd7`)

| ID | Result | Evidence | Screenshots |
|---|---|---|---|
| P01 | FAIL | Fresh launch opened guest home with no 隐私保护 sheet; `permissions.yaml` failed on `authEntry.gate.privacyGuide`. | `p01_first_launch_no_consent_sheet.jpg` |
| P02 | FAIL | G-1 login showed the form with no age alert and a locked phone field; r04 path showed a binary 18 alert; decline was not remembered. | `p02_g1_login_no_age_alert.jpg`, `p02_g1_unknown_age_form_locked.jpg`, `p02_r04_binary_18_alert.jpg`, `p02_decline_not_remembered.jpg`, `p02_adult_form_unlocked.jpg` |
| S01 | FAIL | Home uses a custom dock; 推荐主题 push hides the dock. Guest avatar has no presence dot (that part matches). | `s01_topic_push_dock_hidden.jpg`, `s01_guest_avatar_no_presence_dot.jpg` |
| S14 | FAIL | Under-18 → 暂时无法注册. No under-14 / 14–17 guardian bands and no unknown-age step. | `s14_under18_blocked.jpg` |
| r04 | FAIL | `r04-age-gate.yaml` stopped at `tab.home` because 暂时连不上服务器 covered home after a fresh launch. | `r04_restore_alert_blocks_home.jpg` |

## New issues (first run)

| Sev | Where | What | File:line |
|---|---|---|---|
| P0 | Launch consent (P01) | `--uitesting-usage-consent-pending` never shows the 隐私保护 sheet; guest home is usable immediately. Mini-program privacy-gate is mask-locked on first open. | `App/UsageConsentGateView.swift:226` (`cySheet` launch gate); `App/NativeSessionServices.swift:34` |
| P0 | Age gate on G-1 login (P02/S14) | After the G-1 consent-pending launch, 登录城瘾 shows the form with no 你已年满 18 周岁吗？ alert; taps on the phone field do nothing. | `CheinUI/Sources/L01Frame/L01Login.swift:80` |
| P1 | Age gate bands (P02/S14) | Live gate is binary 18. Plan target is under 14 blocked, 14–17 guardian, unknown ≠ adult. | `CheinUI/Sources/L01Frame/L01Login.swift:84` |
| P1 | Decline memory (P02, QA-010) | After 未满 18 周岁 → 返回, the next 登录城瘾 asks age again. | `CheinUI/Sources/L01Frame/L01Login.swift:67` (`questify.ageGate.adult.v1` stores adult only) |
| P1 | Session restore (r04) | Fresh launch + clearKeychain still shows 暂时连不上服务器 / 你在这台设备上的登录仍然保留, covering `tab.home`. TEST features POST returned 200. | `App/QuestifyApp.swift:420` (`SessionRestorationRetryAlert`) |
| P2 | Tab shell (S01) | Plan expects system TabView visible on pushes. Live UI hides the custom dock whenever the nav stack is non-empty. | `CheinUI/Sources/L01Frame/Session.swift:236`; `CheinUI/Sources/L01Frame/Shell.swift:55` |
| P2 | Presentation collision (P01/P02) | Consent-pending launches log `Attempt to present PlatformAlertController` while a `PresentationHostingController` is already presenting; restore/age alerts then fail to appear. | `App/UsageConsentGateView.swift:226` |

## Retest (12-20)

Rebuild of newest `origin/qa/parity-1219` @ `7a9b51379` failed:

```
App/ReviewedProductionRoutes.swift:258:25: error: invalid redeclaration of 'acceptsInboxRead(_:baseURL:token:)'
```

UI below is the last compiling Debug install, `fdc7b6344`, still on the TEST host. Static and CoreTests ran on `7a9b51379` sources. Home on `7a9b51379` reverts the seal-book 首页 (`be84d032f`); that UI was not installed because the build failed.

### FAIL rows re-run

| ID | Result | Evidence | Screenshots |
|---|---|---|---|
| P01 | PASS | Consent-pending launch shows 隐私保护, no grabber; 隐私保护指引 opens; 暂不同意 and 同意并继续 both reach guest home; `permissions.yaml` passed. | `retest_p01_consent_sheet.jpg`, `retest_p01_privacy_guide.jpg`, `retest_p01_after_decline.jpg`, `retest_p01_after_agree.jpg`, `retest_p01_permissions_settings.jpg` |
| P02 | FAIL | Age alert now appears after 登录. Gate is still binary 18; 未满 18 周岁 is not remembered on the next 登录. | `retest_p02_age_alert.jpg`, `retest_p02_decline_asked_again.jpg`, `retest_p02_adult_form.jpg` |
| S01 | FAIL | Guest 主页 has no presence dot. Pushing 推荐主题 still hides the dock (`Session.hidesDock` when `stack` is non-empty). | `retest_s01_guest_me.jpg`, `retest_s01_topic_push_dock_hidden.jpg` |
| S14 | FAIL | Under-18 still lands on 暂时无法注册. Static scan of `7a9b51379` finds no under-14 / 14–17 guardian flow. | `retest_s14_under18.jpg` |
| r04 | PASS | `r04-age-gate.yaml` completed: alert, under-18, second 登录, 已满 18 周岁, `auth.phone`. Restore alert did not cover home. | `retest_r04_adult_form.jpg` |

### Guest / unit / static rows

| ID | Result | Evidence | Screenshots |
|---|---|---|---|
| P03 | LOCAL | Phone/SMS login needs a TEST account. | — |
| P04 | LOCAL | Sign in with Apple is device / sandbox. | — |
| P05 | FAIL | Guest can browse home, search, and topics. 俱乐部, 漫游, and 帖文 are login walls. `guest-browse.yaml` failed on missing `home.menu.topic-list` after the seal-book home. | `retest_p05_home_scrolled.jpg`, `retest_p05_clubs_login_wall.jpg`, `retest_p05_roam_login_wall.jpg` |
| P06 | FAIL | Seal-book home shows 推荐主题, but the rail image stays blank, 附近活动 / 附近暂无 is absent, and 全部 opens 上海 · 14 个主题. | `retest_p06_home_blank_rail.jpg`, `retest_p06_home_scrolled.jpg`, `retest_p06_topic_list.jpg` |
| P07 | PASS | 上海 → 全部 / 主题 12 / 俱乐部 1; empty query → 没有找到 + 换个关键词; city chip opens 切换城市. Search-map pins were not opened. | `retest_p07_search.jpg`, `retest_p07_search_empty.jpg`, `retest_p07_city.jpg` |
| P08 | PASS | Guest `chein://topic/992001` loads live title and 3 chapters; `993056` shows 路线还在准备中 with no sample chapter copy. Report sheet is LOCAL. | `retest_p08_topic_detail.jpg`, `retest_p08_all_chapters.jpg`, `retest_p08_nochapter.jpg`, `retest_p08_nochapter_scrolled.jpg` |
| P09 | FAIL | No-ticket guest on 992001 sees all 3 chapters (第一章–第三章), not chapter 1 plus skeletons. CTA is 免费开玩 (no buy price). | `retest_p08_all_chapters.jpg` |
| P10 | FAIL | Guest `chein://activity/992031` shows 暂时无法查看此活动. Plan: no 暂时无法… page outside previews. | `retest_p10_activity_unavailable.jpg` |
| P11 | LOCAL | Official events inbox is a player row. | — |
| P12 | LOCAL | Sign-up / ticket path needs a player session. | — |
| P13 | LOCAL | Ticket wallet needs a player session. | — |
| P14 | LOCAL | Orders need a player session. | — |
| P15 | LOCAL | Coupons need a player session. | — |
| P16 | LOCAL | Complaints need a player session. | — |
| P17 | LOCAL | Checkout needs a player session. | — |
| P18 | LOCAL | Team play needs a player session. | — |
| P19 | LOCAL | Play entry needs a player session. | — |
| P20 | LOCAL | Node tasks need a player session. | — |
| P21 | LOCAL | Play templates need a player session. | — |
| P22 | LOCAL | Hints need a player session. | — |
| P23 | LOCAL | Play answers need a player session. | — |
| P24 | LOCAL | Celebrate / leaderboard needs a player session. | — |
| P25 | LOCAL | Merchant node play needs a signed-in session. | — |
| P26 | LOCAL | Free-explore play needs a player session. | — |
| P27 | PASS | CoreTests `PublicMerchantHomeTests.testProfileListsCooperationAndNPCGate`: `canOfferNPCChat` is false when `shopNpcChat` is false. Live play entry is LOCAL. | — |
| P28 | LOCAL | Roam start/map needs a player session. Guest 漫游 is a login wall (see P05). | `retest_p05_roam_login_wall.jpg` |
| P29 | LOCAL | Roam POI needs a player session. | — |
| P30 | LOCAL | Roam history needs a player session. | — |
| P31 | LOCAL | Nearby games need a player session. | — |
| P32 | LOCAL | Stamp camera / album needs a player session. | — |
| P33 | LOCAL | Growth center needs a player session. | — |
| P34 | BLOCKED | No TEST referral/seat token in this run. Fake `chein://referral/qa-token` → 邀请链接无效. Fake `chein://seat/qa-token` opens 朋友邀请你同行 with no inviter name; 领取席位 asks guest to sign in. | `retest_p34_referral_invalid.jpg`, `retest_p34_seat_landing.jpg`, `retest_p34_seat_signin.jpg` |
| P35 | FAIL | Guest 帖文 is 登录后查看 / 登录后查看和发布帖文. Plan expects the latest feed for guests. | `retest_p44_posts_login_wall.jpg` |
| P36 | LOCAL | Likes / favourites need a player session. | — |
| P37 | LOCAL | Messages need a player session. | — |
| P38 | LOCAL | Group chats need a player session. | — |
| P39 | LOCAL | Notifications list needs a player session. Guest settings did show 活动提醒 toggles (`permissions.yaml`). | `retest_p01_permissions_settings.jpg` |
| P40 | LOCAL | Me / profile needs a player session. Guest 主页 is a login wall. | `retest_s01_guest_me.jpg` |
| P41 | LOCAL | Profile edit needs a player session. | — |
| P42 | LOCAL | Settings language/logout persistence needs a player session. Guest English home is under S12. | — |
| P43 | LOCAL | Account deletion needs a player session. | — |
| P44 | FAIL | Guest cannot reach 上海通票: 帖文 is login-gated, so `posts.pass` never appears. `rewards-store.yaml` failed on that id. | `retest_p44_posts_login_wall.jpg` |
| P45 | LOCAL | Points history needs a player session. | — |
| P46 | FAIL | Plan: video bounty hidden in v1, no entry from 我, search, or deep link. Guest `chein://mp/subpackageA/pages/video-bounty/index` opens 视频悬赏 (读取失败). Live 我 (`L01MeLive`) has no 视频悬赏 cell. | `retest_p46_video_bounty.jpg` |
| P47 | LOCAL | Share sheet needs a player session. | — |
| P48 | PASS | `chein://topic/992001` opens the topic; missing id → 链接已失效 + 返回; unknown → 无法打开此页面; `https://www.chengyinhub.com/app/topic/992001` opens the same topic. CoreTests `MiniProgramPageLinkTests` and `WeChatLaunchAndAppLinkTests` passed. | `retest_p08_topic_detail.jpg`, `retest_p48_missing_zh.jpg`, `retest_p48_unknown_zh.jpg`, `retest_p48_universal.jpg` |
| P49 | LOCAL | AR player is device-only. | — |
| P50 | LOCAL | Christmas journey is a player row. | — |
| P51 | LOCAL | Home scanner needs a player session. Static: live 我 still has 扫一扫 (`L01MeLive.swift:210`). | — |
| P52 | LOCAL | Widgets / Live Activity are device-only. | — |
| P53 | LOCAL | Monthly impact needs a player session. | — |
| C01 | FAIL | Guest 俱乐部 shows 登录后查看我的俱乐部, not `/api/club/list` directory cards. `club.yaml` failed waiting for 推荐. | `retest_c01_clubs_login_wall.jpg` |
| C02 | LOCAL | Club detail tabs need a member / non-member session. | — |
| C03 | LOCAL | Join / leave needs a player session. | — |
| C04 | LOCAL | Approval join needs player + owner. | — |
| C05 | LOCAL | Host application needs a player session. | — |
| C06 | LOCAL | Club edit needs owner/admin. | — |
| C07 | LOCAL | Members / report needs a member session. | — |
| C08 | LOCAL | Roles need owner. | — |
| C09 | LOCAL | Join requests need owner/admin. | — |
| C10 | LOCAL | Group code / check-in needs owner/admin. | — |
| C11 | LOCAL | Club notify needs owner/admin. | — |
| C12 | LOCAL | Club posts need a member session. | — |
| C13 | LOCAL | Club channel needs a member session. | — |
| C14 | LOCAL | Workbench / 导演台 needs owner/admin. | — |
| C15 | LOCAL | Event ops needs owner. | — |
| C16 | LOCAL | Customers CRM needs owner/admin. | — |
| C17 | LOCAL | Settlement / payout needs owner. | — |
| C18 | LOCAL | Governance needs owner/admin. | — |
| C19 | LOCAL | Dissolve needs owner. | — |
| C20 | LOCAL | Club share poster needs a member session. | — |
| C21 | LOCAL | Club badges / AI plan needs a member session. | — |
| C22 | LOCAL | Report club as non-member needs a player session. | — |
| C23 | LOCAL | Club enroll needs owner. | — |
| M01 | LOCAL | Merchant apply needs a player session. | — |
| M02 | LOCAL | Merchant workbench needs a merchant account. | — |
| M03 | LOCAL | Brand center needs a merchant account. | — |
| M04 | LOCAL | City node create needs a merchant account. | — |
| M05 | LOCAL | Topic recruitment needs a merchant account. | — |
| M06 | LOCAL | Scan redemption is device-only. | — |
| M07 | LOCAL | Ledger needs a merchant account. | — |
| M08 | LOCAL | Earnings / withdraw needs a merchant account. | — |
| M09 | LOCAL | Coop center needs a merchant account. | — |
| M10 | LOCAL | Marketing / AI advisor needs a merchant account. | — |
| M11 | LOCAL | Merchant customers need a merchant account. | — |
| M12 | LOCAL | Published coupons need a merchant account. | — |
| M13 | LOCAL | Publish activity needs merchant/club. | — |
| M14 | LOCAL | Node template editor needs merchant/club. | — |
| M15 | LOCAL | Game import needs merchant/club. | — |
| M16 | LOCAL | AR model import is a SIM-L authoring row. | — |
| M17 | LOCAL | AR Object Capture is device-only. | — |
| M18 | LOCAL | After-sale / staff RBAC needs a merchant account. | — |
| S02 | PASS | `offline-banner.yaml`: online has no capsule; `--e2e-force-offline` shows 当前离线，内容可能不是最新的, 缓存更新于, 重试连接. | `retest_s02_offline.jpg` |
| S03 | SKIPPED | Release sample-data gate needs a Release build. | — |
| S04 | LOCAL | Pop-up kit sweep is SIM-L. | — |
| S05 | LOCAL | Account switch needs player/merchant sessions. | — |
| S06 | LOCAL | Token expiry needs a player session. CoreTests `SessionExpiryNoticeTests` passed. | — |
| S07 | PASS | Static: DEBUG defaults to the TEST host; production needs `--debug-use-production` (`App/E2ETestHostOverride.swift:19`). Release was not built. | — |
| S08 | LOCAL | Push tap routing is device-only. | — |
| S09 | PASS | Guest `permissions.yaml` covered consent, privacy guide, and notification toggles. Camera / mic / motion first-use is LOCAL. | `retest_p01_permissions_settings.jpg` |
| S10 | LOCAL | Background location is device-only. | — |
| S11 | SKIPPED | Accessibility sweep (VoiceOver, AX5) was not run in this cloud pass. | — |
| S12 | PASS | English launch shows Home, Sign in, Featured themes, Roam, Clubs, Posts. Stamp glyphs stay Chinese. | `retest_s12_en_home.jpg` |
| S13 | SKIPPED | Performance needs a device Instruments run. | — |
| P01 unit | PASS | CoreTests `UsageConsentPolicyTests` (5) passed on `7a9b51379`. | — |

## New issues (retest)

| Sev | Where | What | File:line |
|---|---|---|---|
| P0 | Build `7a9b51379` | Newest `qa/parity-1219` does not compile: `acceptsInboxRead` is declared twice. UI retest stayed on `fdc7b6344`. | `App/ReviewedProductionRoutes.swift:183`; `App/ReviewedProductionRoutes.swift:258` |
| P1 | Age gate bands (P02/S14) | Still binary 18 after the alert returned. OD #22 wants under 14 blocked, 14–17 guardian, unknown ≠ adult. | `CheinUI/Sources/L01Frame/L01Login.swift:84` |
| P1 | Decline memory (P02, QA-010) | After 未满 18 周岁 → 返回, the next 登录 asks age again. | `CheinUI/Sources/L01Frame/L01Login.swift:67` |
| P1 | Guest browse (P05/C01/P35/P44) | 俱乐部, 漫游, and 帖文 are login walls, so club directory, guest posts, and the pass card are unreachable signed out. | `CheinUI/Sources/L01Frame/L01Clubs.swift:102`; `CheinUI/Sources/L01Frame/L01Roam.swift:110`; `CheinUI/Sources/L01Frame/L01PostFeed.swift:194` |
| P1 | Story paywall (P09) | No-ticket guest on topic 992001 sees all 3 chapters. | `CheinUI/Sources/L17Topics/Topics.swift:1045` |
| P1 | Activity detail (P10) | Guest `chein://activity/992031` shows 暂时无法查看此活动. | `CheinUI/Sources/L11Checkout/Catalog.swift:108` |
| P2 | Home feed (P06) | Seal-book home (`fdc7b6344`) has no 附近活动 card; 推荐主题 rail image stays blank. Newest HEAD reverts this home but does not compile. | screenshot `retest_p06_home_blank_rail.jpg` |
| P2 | Tab shell (S01) | Dock still hides on every push. | `CheinUI/Sources/L01Frame/Session.swift:236`; `CheinUI/Sources/L01Frame/Shell.swift:55` |
| P2 | Video bounty (P46) | Deep link still opens 视频悬赏 while v1 should hide the entry. | `CheinUI/Sources/CheinRoute/CheinRoute.swift:61` |
| P3 | First-run P0 consent / G-1 age alert | Both reproduce as fixed on `fdc7b6344`: consent sheet and age alert appear. | `App/UsageConsentGateView.swift:226`; `CheinUI/Sources/L01Frame/L01Login.swift:80` |
