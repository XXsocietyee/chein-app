# QA L, 26 December 2026: what the app promises against what it does

Read from the code of `ui/batch-1222-b34` at `c2c59fb381`; the server was read at chengyin `master`. No device, no live server. "Repaired in …" means: the repair is on that commit, not yet on this branch.

Reach of 1.0: `NativeSessionRoot` always registers the live data, so samples are never shown there, and `CheinData.samplesAllowed` is false in Release. The App Store build has `QUESTIFY_CITY_GAMES_PREVIEW = NO` (`Config/Release.xcconfig:15`).

P1 = App Review would probably refuse, or data goes where the text denies it. P2 = a reachable false promise or an entry that does the wrong thing. P3 = minor, or no tap path.

## Findings

### P1

| # | What | Where | Tap path | Smallest repair | Owner |
|---|---|---|---|---|---|
| 1 | "Never shown to other players" is not true for the phone number. The server gives the club host, the deputy, the operator of a session and a checker with the right to it the full sign-up number (`ClubCrmAppServiceImpl.phoneText`, `CUSTOMER_PHONE_READ`); the app shows it with a call button and copy. A club host is a player. | Text: `CheinUI/Sources/L01Frame/L01LoginForms.swift:85`, `CheinUI/Sources/L01Frame/L01Login.swift:398`, `CheinUI/Sources/L15Account/PrivacyScreen.swift:225`. Use: `CheinUI/Sources/L09ClubOffice/CheckinScreen.swift:456`, `:634`, `:642`; `App/CheinDataL09ClubOfficeCustomersLive.swift:48` | Text: 我的 → 登录 → 开始之前. Use: 俱乐部 → own club → 管理 → 客户, or a check-in → call | Say who sees it. 登录和活动当天联系。活动主办方可看到报名手机号，其他玩家看不到。 / Sign-in and contact on event day. The event host can see your sign-up number. Other players can't. In `PrivacyScreen`: 仅活动主办方可看到报名手机号 / Only the event host can see your sign-up number | ui-1 |
| 2 | The store description offers sharing with nearby players in a roam. 1.0 has no such switch (`nearbyPresenceOffered = false`, `App/CheinDataL03RoamWalkLive.swift:55`). The repair of 4221743717 changed `docs/release` only; these two files are what is uploaded, and they are still wrong on every newer branch. | `fastlane/metadata/en-US/description.txt:17`, `fastlane/metadata/zh-Hans/description.txt:17` | Store page; nothing in the app | Last sentence: 仅在组队活动中开启共享后，本队队友才会看到你的大致位置。 / Teammates see your approximate location only if you turn on sharing in a team activity. | lead (store) |
| 3 | The same promise in the iOS location question, the card before it and the review notes, and "teams in the same session" where only the own team sees an area of about 500 m. | `Resources/InfoPlist.xcstrings` (`NSLocationWhenInUseUsageDescription`), `Config/Base.xcconfig:82`, `App/DesignSystem/CYPermissionPrimer.swift:32-33`, `docs/release/app-review-notes.md:19`, `docs/release/app-store-pack.md:58`, `:78`, `:151`, `:200` | 漫游 → 开始漫游 → 同意并开始 | Repaired in #1590 (`f64740570f`) and `4221743717` | ui-1 |
| 4 | "A city orienteering run keeps counting with the screen locked" is said in five texts, to Apple as a reason for the background mode. The play page of 1.0 never does it: only `CityOrientationLocationObserver` takes a background hold for a run (`orient:`), and it belongs to the old `PlayExperienceView`. The new page (`L19LivePlay` → `PlayLiveStationPage`) takes `play:` holds with `foregroundOnly: true` (`App/SessionBackgroundLocationTracker.swift:237`). A reviewer who locks the phone during a run sees no blue indicator. Roaming does work as described. | `Resources/InfoPlist.xcstrings`, `Config/Base.xcconfig:82`, `App/DesignSystem/CYPermissionPrimer.swift:32-33`, `fastlane/metadata/*/description.txt:17`, `fastlane/metadata/review_information/notes.txt:14`, `docs/release/app-review-notes.md:17` (all still so after #1590) | 首页 → a theme → 开始游玩 | Take the sentence out of all of them. Location string: delete 你开始的城市定向赛进行中…比赛结束即停止。 / During a city orienteering run you started…until the run ends. Store: 你开始的漫游在锁屏后仍会继续记录，暂停或结束即停止。 / A roam you started keeps recording with the screen locked until you pause or finish. In the consent page (`PrivacyScreen.swift:223`): 漫游进行中，锁屏后仍会记录；暂停或结束后停止。 / A roam in progress keeps recording when the screen is locked. It stops when you pause or finish. | ui-1, games, lead (store) |
| 5 | The steps in the review notes cannot be followed. No "Browse as a guest" (home opens without a sign-in), no "Agree and turn on" or "Go" (the button is Agree and start), "End roam" has no 3-second hold (menu → End Roam, then a confirmation). "Start another way" and "Finish from home" exist only in the old run view (`App/NativeR2/CityOrientation/CityOrientationPunchSheet.swift:486`, `:916`), so a reviewer who is not near the start cannot start as told. | `fastlane/metadata/review_information/notes.txt:4`, `:9`, `:11` | The notes against 漫游 → 开始漫游 | Rewrite after a walk through the archived build. Sign-in: "The app opens on Home without an account. To play, sign in…" City Fog: Roam tab > "Start roaming" > "Agree and start" > allow location; end with the menu > "End Roam". Orienteering needs a way that works away from the start (demo route near a simulated location) | lead (store), games |
| 6 | Four of the ten planned store pictures show pages that the App Store build does not open: `city-fog` and `orienteering` (`L19Root.swift:180`, preview build only), `play-kit` (`L20Play/Catalog.swift:70`, preview only) and `stamp-earn` (`L04StampEarn.swift:35`, samples only). The older plan takes all ten from debug fixtures of the old screens. No picture is in the repository yet. | `docs/release/app-store-pack.md`, table "home … ticket-wallet" (`city-fog`, `orienteering`, `play-kit`, `stamp-earn`); `docs/release/screenshot-plan-20261210.md` | Store pictures | Take them from pages that open: `roam-session`, `play-session` (map and stop sheet), `p3-stamp-album` | lead (store) |
| 7 | On the US storefront the app has no privacy policy, no terms and no deletion notice: the page says 协议文本暂未提供 / This document isn't available yet, while sign-in asks the player to agree to them. `privacy_url.txt` and `support_url.txt` are TODO in both languages. The review notes name the United States as a market. | `Core/SettingsSourceLegalCatalog.swift:8`, `CheinUI/Sources/L15Account/LegalScreen.swift:65`, `CheinUI/Sources/L01Frame/L01Login.swift:597`, `fastlane/metadata/*/privacy_url.txt` | 我的 → 登录 → 隐私政策 (US storefront) | The owner supplies the English texts and the two addresses, or 1.0 is sold in China only | lead, ui-1 |

### P2

| # | What | Where | Tap path | Smallest repair | Owner |
|---|---|---|---|---|---|
| 8 | 发布主题 in a club asks 城市定向 or 自由探索 and says 发布后归属「club」. The editor gets neither: `L18RootParams` drops `clubId`, `id` and `mode`. It opens as 城市定向 and fills a club in only when the author owns exactly one (`L18TopicSend.club`, `L18TopicSend.swift:420`); with two clubs the theme belongs to none. | `CheinUI/Sources/L08Clubs/ClubDetail.swift:3569`, `CheinUI/Sources/L08Clubs/L08Roles.swift:224` (`L08PublishModes`), `CheinUI/Sources/CheinApp/CheinAppRoot.swift` (`L18RootParams`) | 俱乐部 → own club → 活动 → 发布主题 | Let `clubId` and `mode` through and start the draft with them. Until then drop the line 发布后归属… and the choice | ui-2 |
| 9 | 发布活动 in a club opens the plain event form. The club is dropped, and the form has no club field. | `CheinUI/Sources/L08Clubs/ClubDetail.swift:1557`, `CheinUI/Sources/L18Publish/PublishActivityScreen.swift` | 俱乐部 → own club → 活动 → 发布活动 (not in the US) | Leave the entry out of the club page until the form takes the club | ui-2 |
| 10 | 发起投票 on the round post button opens a plain post: nobody reads `poll`. | `CheinUI/Sources/L01Frame/Session.swift:875` | 帖文 → round button → 发起投票 | In repair; the item is gone on `ci/xcode-cloud` (`a447c67f35`) | ui-3 |
| 11 | The privacy guide sends the player to a control that does not exist: 在「设置 - 隐私与定位」中…清除本地漫游缓存. That sheet has the withdrawal, and no clearing; `clearRoamLocalHistory` is called by old screens only. | `Core/SettingsSourceLegalCatalog.swift:21` | 我的 → 设置 → 隐私与定位 → 查看《用户隐私保护指引》 → 二 | 你可以在「设置 - 隐私与定位」中随时撤回漫游位置授权，也可以在系统设置中关闭位置权限。 / You can withdraw roam location in Settings, Privacy & location, or turn location off in iPhone Settings. | lead (legal), ui-1 |
| 12 | The same guide names less than the app collects. Not named: photos, recordings, posts and messages, search terms, play records, use statistics (all declared in `Resources/PrivacyInfo.xcprivacy`), recording with the screen locked, the area shared with the own team, the ID number of a publisher. | `Core/SettingsSourceLegalCatalog.swift:20-21` | as 11 | Legal text, so for the owner. Section 1, add: 你主动上传的照片、录音和发布内容，搜索词、游玩记录和使用统计。 / Photos, recordings and content you upload, search terms, play records and usage statistics. Section 2, add: 漫游中锁屏后仍会记录；仅在你开启队伍共享后，本队队友可看到约 500 米范围的位置，30 分钟后自动结束。 / A roam keeps recording when the screen is locked. Teammates see an area of about 500 m only if you turn on team sharing. It ends after 30 minutes. | lead (legal) |
| 13 | In English the legal pages show the Chinese text (one source for both languages); the English text that exists in `LegalCopy.swift` is used by samples only. | `CheinUI/Sources/L15Account/LegalCopy.swift` (`init(live:)`), `App/CheinDataL15SettingsLive.swift:226` | 我的 → Settings (English) → Terms of Service | Give the live document its English text; the terms and the deletion notice are already there, the privacy guide is not | ui-1 |
| 14 | The privacy manifest and the privacy answers say "no crash or metric SDK, no `MXMetricManager`". The app has one: `App/MetricKitReporter.swift` keeps MetricKit reports and `App/PlatformTelemetryWiring.swift` sends them with the account's session when the server switch `appDiagnostics` is on. | `Resources/PrivacyInfo.xcprivacy`, `docs/release/app-privacy-answers.md:41`, `:99`, `docs/release/app-privacy-20261210.md:55`, `docs/release/PRIVACY-LABELS.md:43`, `docs/release/app-store-pack.md` (Tracking row) | None; runs when the app comes to the front | Declare Crash Data, Performance Data and Other Diagnostic Data (linked, app functionality), or keep the switch off for 1.0 and correct the documents | lead, ui-1 |
| 15 | Invitations promise a reward for a first purchase: 首购奖励积分, 首购待完成, 待解锁. 1.0 sells nothing, and the review notes say so. | `CheinUI/Sources/L16Growth/InvitePage.swift:214`, `:301-303`, `:307-308`; `CheinUI/Sources/L15Account/SettingsScreen.swift:67` | 我的 → 设置 → 邀请与收益 | 1.0 shows the invitations without the reward. Row: 邀请记录 / Invite history. Status: 已加入 / Joined | ui-1 |
| 17 | The camera and microphone questions name uses that no entry of 1.0 reaches. Camera: claiming a place (`CityClaimSheet` has no caller), a place in a story (no entry opens `studio2-…`), aftercare evidence of merchants (merchant side off in Release). Microphone: voice messages (`CheinUnservedFeature.voiceVideoFileMessages`) and a role's voice (old editor only). A recorded clip and the sound level at a stop are real. | `Resources/InfoPlist.xcstrings`, `Config/Base.xcconfig:35`, `:85`, `App/DesignSystem/CYPermissionPrimer.swift:63-64` | The question comes at 扫一扫, a photo stop or a sound stop | Camera: 仅在你扫码、为玩法任务、城市印章、动态或个人资料拍照，或查看 AR 场景时使用相机。相机不会在后台拍摄。 / Used only when you scan a code, take a photo for a play task, a city stamp, a post or your profile, or view an AR scene. Nothing is captured in the background. Microphone: 仅在声音玩法中使用麦克风。你提交的录音会上传；音量只在本机测量。麦克风不会在后台运行。 / Used only in sound games. A clip you submit is uploaded. Sound levels are measured on this iPhone. The microphone never runs in the background. | ui-1 |
| 18 | `app-review-notes.md` describes a contact and a state of the app that are not so: "live support chat" (`supportContact(…)` answers `chat: false`) and "other members' profiles are not available" (`member-profile` is live). | `docs/release/app-review-notes.md:32` (Contact), `:48`; `App/CheinDataLiveRegistry.swift:68` | 我的 → 设置 → 关于 → 联系我们 | Contact: support phone number. Take the profile item out | lead (store) |
| 19 | The release notes and the older store texts say 按住「走起」 / Hold Go. The button is 开始漫游 / Start roaming and needs no hold. The texts in `fastlane/metadata/*/release_notes.txt` are right. | `docs/release/release-notes-1.0.md:12`, `:18`, `:36`; `docs/release/release-notes.en.md:6`; `docs/release/release-notes.zh-Hans.md:6`; `docs/release/app-store-pack.md:52`, `:72`, `:106`, `:112`, `:196` | 漫游 → 开始漫游 | 点「开始漫游」，走一走，点亮这座城。 / Tap Start roaming, walk, and light up the city. | lead (store) |

### P3

| # | What | Where | Smallest repair | Owner |
|---|---|---|---|---|
| 16 | A switch for sharing with nearby players is still built in the privacy pages. Release refuses the read behind it (`App/ReviewedPlayerWriteLeases.swift:347` admits only the turning off), so the row does not appear. | `CheinUI/Sources/L15Account/PrivacyScreen.swift:340`, `CheinUI/Sources/L15Account/SettingsScreen.swift:1289` | Taken out in `1ac0be43f2` | ui-1 |
| 20 | 商家档案 › 门店地址 on `topic-pricing-partner` opens the place page with a name only, so it finds no place. Also with live data; no live entry leads to the page today. | `CheinUI/Sources/L18Publish/TopicPricingScreen.swift:738` | Open the address in Maps, or show it as text | ui-2 |
| 21 | 定价 names its theme, `L18RootParams` lets it through, and `L18PublishScreen` builds the page without it. Samples only. | `CheinUI/Sources/L18Publish/Catalog.swift:239` | Pass `params`, or take the page out | ui-2 |
| 22 | The first-run page says 始终 · 可选 · 开启后台漫游记录时才问. The app never asks for Always. No live entry opens the page (`SettingsScreen.swift:136` is samples only; hosted, it starts in `loc-denied`, which leaves the list out). | `CheinUI/Sources/L01Frame/Onboarding.swift:980` | Delete the row | ui-1 |
| 23 | The guide says 设置 - 营销信息授权; the row is called 营销消息与优惠券. | `Core/SettingsSourceLegalCatalog.swift:24` | Use the name of the row | lead (legal) |
| 24 | The card before a roam names recording and check-ins, not that recording goes on with the screen locked. | `CheinUI/Sources/L03RoamLive/RoamWalkLiveView.swift:14-17` | 漫游时会记录轨迹、点亮地块和到店打卡，锁屏后继续；暂停或结束即停止。 / While you roam, Chein records your route, lights up tiles and checks you in, also with the screen locked. It stops when you pause or end the roam. | ui-1 |
| 25 | Unused story pages promise that 结算 / payments happen in Chein and that a shop appears for nearby players. `L01HomeFeed` has no caller. | `CheinUI/Sources/L01Frame/L01HomeFeed.swift:32`, `:43` | Delete the file | ui-1 |

## 1. Permission and privacy texts

Chinese and English say the same in all six usage texts; differences to the code are the findings above. Background modes: `location` only (`Config/Info.plist`). The widget extension asks for nothing.

| Text | Claimed use | Code, reachable in 1.0 | Result |
|---|---|---|---|
| Location, when in use | Home city | `privacySetHomeCity`, city menu of 首页; matched on the phone | true |
| | Nearby places, teams, events | `L03RoamLiveLive`, `L02DiscoverLive`, 找队友 | true |
| | Check-in, I'm Here | `PlayArrivalControl`, one reading | true |
| | Roam route, also with the screen locked | `RoamSessionLocation` hold, `foregroundOnly: false` | true |
| | Orienteering in the background | old play view only | finding 4 |
| | Nearby players | switched off | findings 2, 3 |
| | Team in an activity | `TeamTrailHost`, area of about 500 m, ends by itself | wrong audience, finding 3 |
| | Not named: near-stop reminder on the play page | comes with #1590, which names it | fine |
| Camera | Code, play task, stamp, post, profile, AR | `QRScannerCamera`, `PlayNativeDeviceProvider`, `L05JourneyCamera`, `L04CityStampCamera`, `PlayKitSpatialRevealView` | true |
| | Claim, story place, aftercare | no entry | finding 17 |
| Microphone | Clip at a stop, sound level | `PlayAudioClipStreamView`, `PlayKitNativeSensorProvider` at a stop that asks for it | true |
| | Voice message, role voice | no entry | finding 17 |
| Motion | Steps in a walking activity | `IPhonePedometerProvider` behind a stop that asks for steps | true as far as read, see suspicions |
| Add to Photos | Stamp, walk card, medal, slip, club code, game picture | `L05Journey`, `L04RecordPictureSheet`, `L08Pictures`, `L19GamePicture` | true; a chat photo is saved too and is not named (`U3ChatPhotosViewer.swift:445`), P3 |
| Notifications card | Reminders, no marketing | team, event and roam notices | true |
| Consent page, sign-in card, privacy sheet | Location seen by others only after sharing | team sharing is off until the player turns it on | true |
| | Phone number | host and operator see it | finding 1 |
| | Withdraw agreement | `privacyDecline`, `UsageConsentLocationGate.stopSessions()` | true |
| Privacy guide | see findings 11, 12, 23 | | |
| `PrivacyInfo.xcprivacy` | 17 collected types, no tracking | all found in code or declared with caution; diagnostics missing | finding 14 |
| Entitlements | Push, Sign in with Apple, app group, app links | all used; app links only with `QUESTIFY_ASSOCIATED_DOMAINS` | true |

## 2. Store material

| Claim | In 1.0 | Result |
|---|---|---|
| Stories with chapters and small games | `topic-detail` → `play-session` | true |
| Quiz, photo, compass, scratch card | play kits at a stop, if the theme uses them | true, depends on content |
| Looks Stardust, Paper, Wasteland, City | drawn by the play page from the theme's own look | true, depends on content |
| City Fog in a roam | the walk map lifts the fog (`RoamLiveFogProjection`); the game of the same name is off | true |
| City orienteering, team, leaderboard | theme type 1 in `play-session`; the game of the same name is off | true, depends on content |
| Background recording of a run | no | finding 4 |
| Nearby sharing | no | finding 2 |
| Badges, stamps, passport, tickets | `p3-badge-wall`, `p3-stamp-album`, `roam-passport`, `ticket-wallet` | true |
| Club chat, club events, Square | `channel-chat`, `club-detail`, `post-feed` | true |
| Look around without an account | home, themes and events are open to guests | true |
| Sign in with Apple or phone | yes; password form compiled out | true |
| Review notes, steps | several buttons do not exist | finding 5 |
| Review notes, no purchases, report and block, deletion | agree with the code | true |
| Pictures | plan names closed pages | finding 6 |

## 3. Texts in the app

| Topic | What was found | Result |
|---|---|---|
| Nearby players | the walk page hides its switch; the privacy pages do not show theirs | clean, finding 16 |
| Passes, purchases | invitations | finding 15 |
| Polls | round post button | finding 10 |
| AI | 设置 → AI 对话记录 | repaired in `1ac0be43f2` |
| Stickers, GIF, music in posts | `L06UnservedGate` leaves photo, camera, place and route | clean |
| Voice messages | `L06UnservedGate.showsVoice` | clean |
| Discord | the lane says it is not available | clean |
| 加场提醒, 上新提醒, 下一期通知你 | samples only (`Topics.swift:859`, `L04SeasonPages.swift:47`, `OfficialDetailView.swift:413`) | clean |
| 队长同意后会通知你 | `PlayTeamServiceImpl` sends the notice | true |
| 活动开始提醒 | `INotifyService.notifyBeforeStart` exists | true as far as read |
| 不感兴趣 → 将减少此类内容 | samples only | clean |
| Night safety, live location | closed page in the live app (`L01Frame/Catalog.swift:258`) | clean |
| How to play (设置 → 城瘾玩法) | route, ticket, check-in, stamps | true |

## 4. Entries and their parameters

490 pushes with written parameters were read, plus the deep-link table (`App/MPParityDeepLinkEntry.swift`), whose parameters all reach their page and are read there. 56 pairs of file and page hand over something nobody reads. Four are open: findings 8, 9, 10 and 20. The other 52 are in `ALLOWED` of the new test, each with a reason, and the sample-only ones with the condition that proves it. The main groups:

| Group | Proof |
|---|---|
| Club page: report, ban appeal, channel, poster, quote, merchants | `live == nil`, `guard let live else`, `L08PostActRules.quoteShown` |
| Themes: 用这个模板, checkout, sold copies, route map | `guard liveMode`, `!L17Live.isLive`, `liveMode ? nil` |
| Teams and invitations: report, chat, profile | `guard sample else`, `.sample` data |
| Orders: chapter benefits, team of a ticket | `session.data == nil`; a live ticket has `team: nil` |
| Discord | `L07Discord.unavailableTitle` |
| Notes that change nothing: `via`, `back`, `host`, `scope`, `badgeCode`, `openOver` | the page opens as the entry says |

`Tests/ContractChecks/test_qa1226_unread_route_params.py` goes push by push. The older `test_page_params_reach_the_page.py` excuses a parameter for the whole page, which is how findings 8 and 9 passed.

## Suspicions (not proven)

- 24 小时内处理 (`L06Messages/PeopleKit.swift:478`, `L03PlaceSafety.swift:76`), 3 个工作日内 (`L09ClubOffice/GovernanceScreen.swift:586`) and "reviewed by our team" are promises of the operator; three different times are named and nothing in the code holds them.
- 步数不会解锁奖励: a stop that asks for steps may complete with them. Whether the server gives points for such a stop was not followed.
- 设置 → 成为商家 says that a shop appears on the maps of nearby players and leads to the mini-program. Merchant pages are off in 1.0; whether the entry should stay is the owner's decision.
- The old play, activity and club screens are still compiled and refer to each other. No tap path from the tab bar to `SessionPlayRuntimeView` was found, but a rare mini-program link that has no native page still opens an old screen.
- Whether `appDiagnostics` is on in production is not known.

## Not covered

- No build was run and no page was opened; `state:` values, computed page ids and computed parameter lists were checked only where the older test lists them.
- Texts that come from the server (themes, notices, reasons of a refusal).
- The mini-program's own texts. Dice story play, Monopoly, Mist and Orienteering (finished games).
- Which page of a lane reads a key: the test proves that the lane does, and for the publishing lane also that the page gets its parameters.

## Test results

| Run | Result |
|---|---|
| `test_qa1226_unread_route_params.py` | 6 tests, all pass |
| Planted fault: `tab` added to the three pushes of `topic-pricing` in `Projects.swift` | fails and names the three lines |
| With its neighbours (`test_page_params_reach_the_page`, `test_taps_and_params_1226`, `test_links_native_pages`, `test_links_ui1_1226`, `test_u3_allin_links_1226`, `test_session_and_links_allin_1226`) | 59 tests, all pass |
| `python3 tools/ci/contract_ratchet.py 236` before the test (`c2c59fb381`) | ran 8720, failures 186, errors 50, skipped 56; failing 236 of 236 |
| The same with the test (`0c96218fff`) | ran 8726, failures 186, errors 50, skipped 56; failing 236 of 236, the same tests as before |
